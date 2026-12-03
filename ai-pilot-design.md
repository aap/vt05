# AI copilot feature — design notes

This document describes the "AI copilot" feature added to the vt52
terminal: a small TCP interface that lets an AI agent (or any helper
program) share the terminal with a human user — reading what is
displayed, seeing what the user types, and typing itself — without
interfering with the user's operation.

All code changes are delimited by comment lines:

    /* AI copilot feature: begin */
    ...
    /* AI copilot feature: end */

`grep -n "AI copilot"` finds every touchpoint.

## Files touched

| File | Change |
|------|--------|
| `remote.c` | new file (~260 lines): all socket code, three listeners, client management, protocol. |
| `terminal.c` | two added calls: `remote_keyboard(c)` in `keydown()` after the pty write; `remote_output(c)` in `readthread()` after `recvchar()`. |
| `terminal.h` | three extern declarations. |
| `vt52.c` | `-t`/`-o`/`-s` flags, `fblock` mutex around `recvchar()`, `snapscreen()` snapshot function, `remote_init()` call in `main()`. |
| `Makefile` | `remote.c` added to all six build rules. |

The feature is wired into the vt52 build only: every binary links
`remote.c` (so the shared `terminal.c` hooks resolve everywhere), but
only vt52 calls `remote_init()`. The other terminals are unaffected —
`remote_keyboard()`/`remote_output()` are no-ops with an empty client
list. Activating the channel on another terminal is just a
`remote_init()` call plus a snapshot function for its `fb` buffer.

## The three ports

All bound to `INADDR_ANY`, no authentication (hobby, home network —
deliberate decision). Defaults and flags:

| Port | Default | Flag | Purpose |
|------|---------|------|---------|
| TX | 3456 | `-t` | the shared keyboard |
| RX | 3457 | `-o` | the terminal's input stream (PDP-11 output) |
| screen | 3458 | `-s` | one-shot screen snapshot |

A port value of 0 disables that channel. If a bind fails (port in
use), a warning is printed and the terminal runs normally without
that channel — the terminal must behave identically with no clients
ever connected.

## Design decisions and rationale

### 1. Keystroke injection at character granularity

Client bytes from the TX port are written to the pty master one byte
at a time, each in its own `write(pty, &c, 1)` call. The pty layer
serializes master writes and each `write()` is atomic, so AI
characters and user characters (which `keydown()` also writes
single-byte) interleave in arrival order — the pty input queue *is*
the shared keystroke stream, and the host cannot tell the sources
apart. A dedicated input queue or writer thread was considered and
rejected: it would change the shared keyboard path of every terminal
and adds a failure mode for no functional gain at typing rates.

### 2. TX echo: the full keystroke stream comes back

Every keystroke that enters the pty — user keys from `keydown()`,
and the client's own bytes (echoed *after* the pty write, so the
stream reflects pty-arrival order) — is broadcast to all TX clients.
The client attributes bytes by subtraction: bytes it sent are its
own; everything else is the user's. This is what makes "AI sees what
the user types" work even on no-echo prompts.

### 3. RX: output only, raw, baud-paced

The RX port receives every byte the terminal gets from the PDP-11,
forwarded after `recvchar()` has processed it — inside `readthread`,
so the stream is paced by the simulated baud rate exactly like the
display. Bytes are forwarded raw: escape sequences are included and
must NOT be interpreted by the client. The screen snapshot is the
decoded truth; the RX stream is for responsiveness.

### 4. Screen snapshot: the decoded buffer, one-shot

The screen port serves the terminal's character buffer `fb[24][80]`
directly — cursor addressing, scrolling and erase already applied by
`recvchar()`. Format: 24 lines of exactly 80 characters, each
newline-terminated, followed by one line `curx cury` with the cursor
position. Printable ASCII passes through; vt52 graphics glyphs
(stored in `fb` as values 0..27) render as `.`.

The client connects, receives one dump, the server closes. No
per-connection state, no per-client threads.

### 5. The `fblock` mutex — torn snapshots

`fb` is written by `recvchar()` (readthread) and read by `draw()`
(main thread) with no lock — a benign race for pixels. A snapshot
taken mid-update would be torn (half-scrolled screen), so a mutex
(`fblock`, in vt52.c) is held by `recvchar()` and by `snapscreen()`.
`draw()` is deliberately left unlocked — its race is unchanged and
harmless. Cost at 9600 baud: negligible.

### 6. Threading model

One listener thread per port (three total), plus one thread per TX
client (reads the socket, writes the pty, exits on disconnect and
clears its slot). RX clients need no threads — they only receive;
the broadcast loop detects dead ones. The screen port handles each
connection inline in its accept loop. This matches the codebase's
existing thread-per-job style (`readthread`, `timethread`).

Client caps: 4 TX, 4 RX, 8 concurrent screen connections. A client
over the cap is closed immediately.

### 7. Non-blocking policy

The terminal must never block on client I/O. All outbound sends use
`send(..., MSG_DONTWAIT|MSG_NOSIGNAL)`; a client that cannot keep up
(or has disconnected) is dropped. No ring buffers — a dropped client
reconnects and re-syncs via a screen dump. `MSG_NOSIGNAL` is
essential: without it, a client disconnecting mid-send would kill the
emulator with SIGPIPE. Client socket reads stay blocking (dedicated
threads), so no busy-spinning.

### 8. Why raw bytes, not JSON

The original design proposed newline-delimited JSON on one socket.
Rejected for simplicity: three ports, each with a single unambiguous
role (keyboard / output / screen photo), need no framing, no parser,
no escaping rules. The entire protocol fits in the comment block at
the top of `remote.c`.

## Pitfall found in testing

The client fd arrays were initially zero-initialized (`static int
txfd[MAXTX];`), and slots were searched with `fd < 0`. Zero is not
less than zero, and fd 0 is a *valid* fd in this process (stdin can
be closed at start), so the first client connection was always
accepted and immediately closed without being read — the client saw
an RST. Fix: initialize the arrays to `{-1, -1, -1, -1}`. If you
ever change the caps, keep the explicit -1 initialization.

Also: `remote.c` must `#include <SDL.h>` because `terminal.h` uses
SDL types without including it.

## Verification

Tested headless with the SDL dummy video driver
(`SDL_VIDEODRIVER=dummy`) and a local shell (`./vt52 sh`) on
isolated ports, plus `nc`/python probes. The regression list:
screen dump shape (25 lines, 80 chars, cursor line), TX inject +
echo, RX concurrent read, screen reflects typed command, two
simultaneous TX clients, 5th client refused, slow client dropped
with terminal surviving, client killed mid-stream (SIGPIPE) with
terminal surviving, `-t 0` disabling ports. The user-keystroke path
(`keydown()` -> TX) cannot be exercised with synthetic X events (SDL
ignores them) and was verified by physical typing on a real session.

## Client tools

`tools/vt52-type.py`, `tools/vt52-rx.py`, `tools/vt52-screen.py` —
Python 3 stdlib only, no dependencies. See `ai-pilot-use.md` for
usage and examples.
