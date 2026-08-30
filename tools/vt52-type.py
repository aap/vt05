#!/usr/bin/env python3
"""AI copilot tool: type keystrokes into the vt52 (TX port, default 3456).

Bytes are sent as-is; the server injects them one character at a time,
interleaved with the user's keystrokes. With --echo, the tool stays
connected and prints the keystroke stream live as it arrives (the
complete stream: user keys plus the echoed copy of what was sent);
Ctrl-C ends the watch early, the timeout ends it otherwise.

Escapes in the text argument: \\r \\n \\t \\e (escape) \\0 \\\\
"""
import argparse
import socket
import sys

def unescape(s):
    out = []
    i = 0
    m = {'r': '\r', 'n': '\n', 't': '\t', 'e': '\x1b', '0': '\0', '\\': '\\'}
    while i < len(s):
        if s[i] == '\\' and i + 1 < len(s) and s[i + 1] in m:
            out.append(m[s[i + 1]])
            i += 2
        else:
            out.append(s[i])
            i += 1
    return ''.join(out)

def show(b):
    out = []
    for c in b:
        if c in (9, 10, 13) or 32 <= c < 127:
            out.append(chr(c))
        else:
            out.append('\\x%02x' % c)
    return ''.join(out)

def main():
    ap = argparse.ArgumentParser(description='send keystrokes to the vt52 (TX port)')
    ap.add_argument('text', help='keystrokes to send; \\r \\n \\t \\e \\0 \\\\ escapes supported')
    ap.add_argument('--host', default='127.0.0.1', help='vt52 host (default 127.0.0.1)')
    ap.add_argument('--port', type=int, default=3456, help='TX port (default 3456)')
    ap.add_argument('--echo', type=float, default=0.0, metavar='SECONDS',
                    help='after sending, listen for the TX echo this many seconds, '
                         'printing keystrokes as they arrive (Ctrl-C ends the watch early)')
    args = ap.parse_args()

    data = unescape(args.text).encode('latin-1')
    with socket.create_connection((args.host, args.port), timeout=5) as s:
        s.sendall(data)
        if args.echo > 0:
            s.settimeout(args.echo)
            try:
                while True:
                    b = s.recv(4096)
                    if not b:
                        break
                    sys.stdout.write(show(b))
                    sys.stdout.flush()
            except socket.timeout:
                pass
            except KeyboardInterrupt:
                pass
            sys.stdout.write('\n')
            sys.stdout.flush()

if __name__ == '__main__':
    main()
