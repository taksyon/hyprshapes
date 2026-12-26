# tests/editor/vptr.py
"""A mouse for a headless sway: speaks just enough Wayland to make one
zwlr_virtual_pointer_v1 and keep it, so the seat has a pointer for as long as
the test runs. Standard library only."""

import socket
import struct
import time


class Pointer:
    def __init__(self, path, width, height):
        self.size = (width, height)
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.settimeout(10)
        self.sock.connect(path)
        self.next = 2
        self.buf = b""
        registry = self._id()
        self._send(1, 1, struct.pack("=I", registry))  # wl_display.get_registry
        names = {}
        for obj, op, body in self._sync():
            if obj == registry and op == 0:  # global(name, interface, version)
                name, n = struct.unpack_from("=II", body)
                names[body[8:8 + n - 1].decode()] = name
        self.manager = self._id()
        iface = b"zwlr_virtual_pointer_manager_v1\0"
        iface_arg = struct.pack("=I", len(iface)) + iface + b"\0" * (-len(iface) % 4)
        self._send(registry, 0, struct.pack("=I", names["zwlr_virtual_pointer_manager_v1"]) + iface_arg + struct.pack("=II", 1, self.manager))
        self.ptr = self._id()
        self._send(self.manager, 0, struct.pack("=II", 0, self.ptr))
        self._sync()

    def _id(self):
        self.next += 1
        return self.next - 1

    def _send(self, obj, op, body=b""):
        self.sock.sendall(struct.pack("=II", obj, (len(body) + 8) << 16 | op) + body)

    def _sync(self):
        """Everything the compositor says up to its answer to a sync."""
        cb = self._id()
        self._send(1, 0, struct.pack("=I", cb))
        seen = []
        while True:
            while len(self.buf) < 8 or len(self.buf) < struct.unpack_from("=I", self.buf, 4)[0] >> 16:
                got = self.sock.recv(65536)
                if not got:
                    raise RuntimeError("the compositor hung up")
                self.buf += got
            obj, head = struct.unpack_from("=II", self.buf)
            body, self.buf = self.buf[8:head >> 16], self.buf[head >> 16:]
            if obj == cb:
                return seen
            if obj == 1 and head & 0xFFFF == 0:
                raise RuntimeError("Wayland error: %r" % body)
            seen.append((obj, head & 0xFFFF, body))

    def _now(self):
        return int(time.monotonic() * 1000) & 0xFFFFFFFF

    def move(self, x, y):
        self._send(self.ptr, 1, struct.pack("=IIIII", self._now(), round(x * 16), round(y * 16), self.size[0] * 16, self.size[1] * 16))
        self._send(self.ptr, 4)
        self._sync()

    def button(self, down, which=0x110):
        self._send(self.ptr, 2, struct.pack("=III", self._now(), which, 1 if down else 0))
        self._send(self.ptr, 4)
        self._sync()
