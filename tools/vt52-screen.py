#!/usr/bin/env python3
"""AI copilot tool: get the vt52 screen snapshot (screen port, default 3458).

Connects to the screen port, receives one dump, then the server closes.
The dump is 24 lines of 80 characters (fixed width, trailing spaces
included, vt52 graphics glyphs shown as '.') followed by one line with
the cursor position "curx cury".
"""
import argparse
import socket
import sys

def main():
    ap = argparse.ArgumentParser(description='get the vt52 screen dump')
    ap.add_argument('--host', default='127.0.0.1', help='vt52 host (default 127.0.0.1)')
    ap.add_argument('--port', type=int, default=3458, help='screen port (default 3458)')
    args = ap.parse_args()

    data = b''
    with socket.create_connection((args.host, args.port), timeout=5) as s:
        while True:
            b = s.recv(65536)
            if not b:
                break
            data += b
    sys.stdout.write(data.decode('latin-1'))

if __name__ == '__main__':
    main()
