#!/usr/bin/env python3
"""CI test: ARD-auth (RFB sec type 30) to macOS Screen Sharing and
capture a frame; fail if auth fails or the frame is all black.
Usage: ard_capture.py USERNAME  (password from env MAC_PASSWORD)"""
import hashlib
import os
import secrets
import socket
import struct
import subprocess
import sys
import time


def recvn(s, n):
    buf = b""
    while len(buf) < n:
        chunk = s.recv(n - len(buf))
        if not chunk:
            raise EOFError(f"connection closed, wanted {n} got {len(buf)}")
        buf += chunk
    return buf


def aes_ecb_encrypt(key, data):
    p = subprocess.run(
        ["openssl", "enc", "-aes-128-ecb", "-K", key.hex(), "-nopad"],
        input=data, capture_output=True, check=True)
    return p.stdout


def attempt(user, password):
    s = socket.create_connection(("127.0.0.1", 5900), timeout=30)
    s.settimeout(60)
    version = recvn(s, 12)
    print("server version:", version)
    s.sendall(b"RFB 003.008\n")
    count = recvn(s, 1)[0]
    if count == 0:
        raise RuntimeError("server refused: " + recvn(s, struct.unpack(">I", recvn(s, 4))[0]).decode(errors="replace"))
    types = list(recvn(s, count))
    print("security types:", types)
    if 30 not in types:
        raise RuntimeError("ARD security type 30 not offered")
    s.sendall(bytes([30]))
    generator = int.from_bytes(recvn(s, 2), "big")
    key_len = int.from_bytes(recvn(s, 2), "big")
    print("ARD generator", generator, "key_len", key_len)
    prime = int.from_bytes(recvn(s, key_len), "big")
    server_pub = int.from_bytes(recvn(s, key_len), "big")
    priv = secrets.randbits(key_len * 8 - 1) + 2
    client_pub = pow(generator, priv, prime)
    shared = pow(server_pub, priv, prime).to_bytes(key_len, "big")
    creds = bytearray(secrets.token_bytes(128))
    u = user.encode()[:63]
    p = password.encode()[:63]
    creds[0:len(u)] = u
    creds[len(u)] = 0
    creds[64:64 + len(p)] = p
    creds[64 + len(p)] = 0
    encrypted = aes_ecb_encrypt(hashlib.md5(shared).digest(), bytes(creds))
    s.sendall(encrypted + client_pub.to_bytes(key_len, "big"))
    result = struct.unpack(">I", recvn(s, 4))[0]
    if result != 0:
        reason = ""
        try:
            reason = recvn(s, struct.unpack(">I", recvn(s, 4))[0]).decode(errors="replace")
        except Exception:
            pass
        raise RuntimeError(f"ARD auth failed result={result} {reason}")
    print("ARD AUTH OK")
    s.sendall(bytes([1]))  # shared
    width, height = struct.unpack(">HH", recvn(s, 4))
    recvn(s, 16)  # pixel format
    name = recvn(s, struct.unpack(">I", recvn(s, 4))[0])
    print(f"desktop {width}x{height} name={name!r}")
    # SetPixelFormat 32bpp depth24 BGRX
    pf = struct.pack(">BBBBHHHBBBxxx", 32, 24, 0, 1, 255, 255, 255, 16, 8, 0)
    s.sendall(bytes([0]) + b"\x00\x00\x00" + pf)
    # SetEncodings Raw, CopyRect, DesktopSize
    encs = [0, 1, -223]
    s.sendall(bytes([2, 0]) + struct.pack(">H", len(encs)) +
              b"".join(struct.pack(">i", e) for e in encs))
    # FramebufferUpdateRequest non-incremental full
    s.sendall(bytes([3, 0]) + struct.pack(">HHHH", 0, 0, width, height))
    pixels = bytearray(width * height * 4)
    got_rects = 0
    deadline = time.time() + 90
    while time.time() < deadline:
        msg = recvn(s, 1)[0]
        if msg == 0:
            recvn(s, 1)
            nrects = struct.unpack(">H", recvn(s, 2))[0]
            for _ in range(nrects):
                x, y, w, h, enc = struct.unpack(">HHHHi", recvn(s, 12))
                got_rects += 1
                if enc == 0:
                    data = recvn(s, w * h * 4)
                    for row in range(h):
                        dst = ((y + row) * width + x) * 4
                        pixels[dst:dst + w * 4] = data[row * w * 4:(row + 1) * w * 4]
                elif enc == 1:
                    recvn(s, 4)
                elif enc == -223:
                    width, height = w, h
                    pixels = bytearray(width * height * 4)
                else:
                    raise RuntimeError(f"unexpected encoding {enc}")
            if got_rects > 0:
                break
        elif msg == 1:
            recvn(s, 1)
            first, count2 = struct.unpack(">HH", recvn(s, 4))
            recvn(s, count2 * 6)
        elif msg == 2:
            pass
        elif msg == 3:
            recvn(s, 3)
            recvn(s, struct.unpack(">I", recvn(s, 4))[0])
        else:
            raise RuntimeError(f"unexpected server message {msg}")
    s.close()
    nonzero = sum(1 for i in range(0, len(pixels), 4 * 97)
                  if pixels[i] or pixels[i + 1] or pixels[i + 2])
    sampled = len(range(0, len(pixels), 4 * 97))
    print(f"rects={got_rects} sampled_nonblack={nonzero}/{sampled}")
    if got_rects == 0 or nonzero < sampled * 0.05:
        raise RuntimeError("frame is black/empty (TCC ScreenCapture missing?)")
    print("DESKTOP FRAME OK (non-black)")


def main():
    user = sys.argv[1]
    password = os.environ["MAC_PASSWORD"]
    last = None
    for i in range(5):
        try:
            attempt(user, password)
            return
        except Exception as e:
            last = e
            print(f"attempt {i + 1} failed: {e}")
            time.sleep(5)
    raise SystemExit(f"ARD capture failed: {last}")


if __name__ == "__main__":
    main()
