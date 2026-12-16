"""An invented Mac for screenshots and manual tests: a small VNC server on this computer only.

    python3 demo_mac.py desktop.png [port]

It shows one picture, asks for no password and listens on 127.0.0.1. Needs Pillow.
"""
import socket, struct, sys, threading, zlib
from PIL import Image

picture = Image.open(sys.argv[1]).convert("RGB")
port = int(sys.argv[2]) if len(sys.argv) > 2 else 5999
W, H = picture.size
r, g, b = picture.split()
PIXELS = Image.merge("RGBA", (b, g, r, Image.new("L", (W, H), 255))).tobytes()


def serve(client):
    buffer = b""

    def read(count):
        nonlocal buffer
        while len(buffer) < count:
            data = client.recv(65536)
            if not data:
                raise ConnectionError
            buffer += data
        result, buffer = buffer[:count], buffer[count:]
        return result

    try:
        client.sendall(b"RFB 003.008\n"); read(12)
        client.sendall(b"\x01\x01"); read(1)            # one security type: none
        client.sendall(struct.pack(">I", 0)); read(1)
        pixel_format = struct.pack(">BBBBHHHBBBxxx", 32, 24, 0, 1, 255, 255, 255, 16, 8, 0)
        client.sendall(struct.pack(">HH", W, H) + pixel_format + struct.pack(">I", 4) + b"Demo")
        deflate, sent = zlib.compressobj(1), False
        while True:
            kind = read(1)[0]
            if kind == 0: read(19)
            elif kind == 2: read(4 * struct.unpack(">xH", read(3))[0])
            elif kind == 3:
                incremental = read(9)[0]
                if sent and incremental:
                    continue
                data = deflate.compress(PIXELS) + deflate.flush(zlib.Z_SYNC_FLUSH)
                client.sendall(struct.pack(">BxHHHHHiI", 0, 1, 0, 0, W, H, 6, len(data)) + data)
                sent = True
            elif kind == 4: read(7)
            elif kind == 5: read(5)
            elif kind == 6: read(struct.unpack(">xxxI", read(7))[0])
            else: return
    except (ConnectionError, OSError):
        pass
    finally:
        client.close()


server = socket.socket()
server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
server.bind(("127.0.0.1", port))
server.listen()
print(f"Demo Mac on 127.0.0.1:{port}, {W}x{H}", flush=True)
while True:
    threading.Thread(target=serve, args=(server.accept()[0],), daemon=True).start()
