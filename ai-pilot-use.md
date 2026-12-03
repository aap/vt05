# AI copilot — usage

The AI copilot lets an AI agent (or any helper program) share the
vt52 terminal with a human: see what is on the display, see what the
user types, and type itself — all concurrently, without blocking the
user.

The terminal exposes three TCP ports (defaults; see
`ai-pilot-design.md` for the protocol details):

| Port | What it is | You send | You receive |
|------|-----------|----------|-------------|
| 3456 (TX) | the shared keyboard | keystrokes (one char at a time is how they are injected) | every keystroke that enters the terminal: user keys + your own, in order |
| 3457 (RX) | the terminal's input stream | nothing | everything the PDP-11 sends to the display, raw and baud-paced |
| 3458 (screen) | a photo of the display | nothing | one 24x80 ASCII dump + cursor line, then the connection closes |

The helper programs live in `tools/`. Python 3, standard library
only. Start the terminal first (`./vt52 bash pdp11` or whatever your
command is), then use the tools against `--host 127.0.0.1` (default)
or the vt52 machine's IP from another computer on the network.

## Helper program examples

### See the screen

    ./vt52-screen.py

Prints 24 lines of 80 characters — exactly what the display shows
right now — plus a last line with the cursor position, e.g.:

    $ echo hello
    hello
    ...
    2 2

The connection closes after the dump. This is the authoritative
state; use it after every action to see the result.

### Type a command

    ./vt52-type.py 'dir\r'

The `\r` becomes a carriage return. Escape table: `\r` CR, `\n` LF,
`\t` TAB, `\e` ESC, `\0` NUL, `\\` backslash. The command executes
exactly as if typed on the keyboard.

### Type and see the keystroke stream

    ./vt52-type.py --echo 2 'dir\r'

Prints `dir\r` — your own keystrokes echoed back on the TX
connection. This confirms the input was accepted.

### Watch the user type (no-echo prompts included)

    ./vt52-type.py --echo 30 ''

Send nothing, just listen: every keystroke the human types on the
physical keyboard appears live. Ctrl-C ends the watch. This is how
the AI sees the user's hands — including input the host never echoes
back (e.g. passwords).

### Watch the PDP-11 output

    ./vt52-rx.py --timeout 30

Prints everything the terminal receives from the PDP-11, live,
paced by the baud simulation. Escape sequences appear as `\x1b...`
— raw, deliberately uninterpreted. Ctrl-C ends the watch. Use
`--bytes N` to stop after N bytes instead.

### Different machine / ports

    ./vt52-type.py --host 192.168.1.50 --port 4001 'dir\r'

The tools accept `--host` and `--port` on all three. The vt52 binds
all interfaces; there is no authentication — anything on your
network can type into the terminal and read the screen.

## Use cases

### 1. The agent's basic loop

The recommended pattern for an agent operating the terminal:

1. `vt52-screen.py` — see where things stand.
2. `vt52-type.py 'command\r'` — act.
3. `vt52-rx.py --timeout 1` (or watch live with a longer timeout) —
   follow the output as it arrives.
4. `vt52-screen.py` again — confirm the result on the display.

The screen dump is the source of truth; the RX stream is for
responsiveness. If output can scroll fast, just re-snapshot after a
short pause rather than replaying the raw stream.

### 2. AI-assisted work on the PiDP-11

Boot diagnostics, ODT sessions, file listings, program output — the
AI can drive the console exactly like a human: type commands, watch
the machine respond, read the display. Because the injection is
character-by-character, this also works with programs that read the
console character-by-character (menus, single-key prompts,
diagnostic front panels).

### 3. Shared keyboard: human + AI at once

Run `vt52-type.py --echo 30 ''` in a watcher terminal, then type on
the physical keyboard: the AI sees every key live. Both can type at
the same time — keystrokes interleave in arrival order, and the
machine sees a single stream. Typical use: the human drives, the AI
watches and steps in when asked (or the AI types the long commands
while the human handles interactive bits).

### 4. Automated smoke tests

A scripted session needs no display at all: start the terminal
headless (`SDL_VIDEODRIVER=dummy ./vt52 ...`), then drive it with
the tools: type, wait, snapshot, assert on the dump text, and report.
Useful for regression-testing console software on the PiDP-11.

### 5. Screen capture for docs and records

`vt52-screen.py` output is plain text: paste the exact display state
into bug reports, documentation, or session logs.

### 6. Remote AI on the LAN

The vt52 machine's IP + `--host` gives an agent on another computer
the same three senses. Useful when the AI runs on a laptop while the
PiDP-11 sits on the bench.

## Notes and limitations

- The TX echo includes the AI's own bytes (that is how attribution
  works: your bytes minus what you sent = what the user typed).
- The type tool cannot yet express arbitrary control bytes (e.g.
  `^C`). Only the escapes listed above are supported. Planned:
  `\cX` for control characters.
- RX is output-only; the server ignores anything a client sends
  there.
- A client that cannot keep up with the output is disconnected — the
  terminal never slows down for a client. Reconnect and re-snapshot.
- Max 4 simultaneous TX or RX clients; the 5th connection is closed
  immediately. Screen connections are stateless and capped at 8.
