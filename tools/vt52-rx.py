#!/usr/bin/env python3
"""AI copilot tool: read the vt52's input stream (RX port, default 3457).

Connects to the RX port and prints everything the terminal receives
from the PDP-11 until the timeout expires or EOF. Output prints live
as it arrives; Ctrl-C ends the watch early. Printable bytes are shown
as-is, control bytes as \\xNN, so the escape sequences stay visible
but are never interpreted (use the screen dump for decoded state).

The client never sends anything on RX; the server ignores input.
"""
import argparse
import socket
import sys

def show(b):
    out = []
    for c in b:
        if c in (9, 10, 13) or 32 <= c < 127:
            out.append(chr(c))
        else:
            out.append('\\x%02x' % c)
    return ''.join(out)

def main():
    ap = argparse.ArgumentParser(description='read host output from the vt52 (RX port)')
    ap.add_argument('--host', default='127.0.0.1', help='vt52 host (default 127.0.0.1)')
    ap.add_argument('--port', type=int, default=3457, help='RX port (default 3457)')
    ap.add_argument('--timeout', type=float, default=2.0,
                    help='seconds to listen before returning (default 2.0)')
    ap.add_argument('--bytes', type=int, default=0,
                    help='stop after this many bytes (0 = no limit, default 0)')
    args = ap.parse_args()

    with socket.create_connection((args.host, args.port), timeout=5) as s:
        s.settimeout(args.timeout)
        got = 0
        try:
            while args.bytes == 0 or got < args.bytes:
                want = 65536 if args.bytes == 0 else min(65536, args.bytes - got)
                b = s.recv(want)
                if not b:
                    break
                got += len(b)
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
