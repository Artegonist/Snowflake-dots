import os
import socket
import struct
import threading
import time

BTN_LEFT = 0x110
BTN_RIGHT = 0x111
KEY_LEFTMETA = 125
SUPER_MASK = 64
KEYMAP = """xkb_keymap {
xkb_keycodes { minimum = 8; maximum = 255; <LWIN> = 133; };
xkb_types { include "complete" };
xkb_compatibility { include "complete" };
xkb_symbols { key <LWIN> { [ Super_L ] }; modifier_map Mod4 { <LWIN> }; };
};
"""


def text(value):
    data = value.encode() + b"\0"
    return struct.pack("=I", len(data)) + data + b"\0" * (-len(data) % 4)


def stamp():
    return int(time.monotonic() * 1000) & 0xFFFFFFFF


class Pointer:
    def __init__(self):
        name = os.environ.get("WAYLAND_DISPLAY", "wayland-0")
        self.link = socket.socket(socket.AF_UNIX)
        self.link.settimeout(2.0)
        self.link.connect(os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), name))
        self.lock = threading.RLock()
        self.buffer = b""
        self.last = 1
        self.found = {}
        self.registry = self.new()
        self.send(1, 1, struct.pack("=I", self.registry))
        self.sync()
        seat = self.bind("wl_seat")
        mouse_manager = self.bind("zwlr_virtual_pointer_manager_v1")
        keys_manager = self.bind("zwp_virtual_keyboard_manager_v1")
        self.mouse = self.new()
        self.send(mouse_manager, 0, struct.pack("=II", seat, self.mouse))
        self.keys = self.new()
        self.send(keys_manager, 0, struct.pack("=II", seat, self.keys))
        self.keymap()
        self.sync()

    def new(self):
        self.last += 1
        return self.last

    def send(self, target, opcode, body=b"", fd=None):
        data = struct.pack("=II", target, (8 + len(body)) << 16 | opcode) + body
        with self.lock:
            if fd is None:
                self.link.sendall(data)
            else:
                socket.send_fds(self.link, [data], [fd])

    def bind(self, interface):
        if interface not in self.found:
            raise OSError(f"compositor lacks {interface}")
        number = self.new()
        self.send(self.registry, 0, struct.pack("=I", self.found[interface]) + text(interface) + struct.pack("=II", 1, number))
        return number

    def messages(self):
        while len(self.buffer) >= 8:
            target, word = struct.unpack_from("=II", self.buffer)
            size = word >> 16
            if len(self.buffer) < size:
                return
            body, self.buffer = self.buffer[8:size], self.buffer[size:]
            yield target, word & 0xFFFF, body

    def handle(self, target, opcode, body):
        if target == 1 and opcode == 0:
            length = struct.unpack_from("=I", body, 8)[0]
            raise OSError(body[12:11 + length].decode(errors="replace"))
        if target == self.registry and opcode == 0:
            number, length = struct.unpack_from("=II", body)
            self.found[body[8:7 + length].decode()] = number

    def read(self):
        chunk = self.link.recv(65536)
        if not chunk:
            raise OSError("wayland closed")
        self.buffer += chunk

    def sync(self):
        done = self.new()
        self.send(1, 0, struct.pack("=I", done))
        while True:
            for target, opcode, body in self.messages():
                if target == done:
                    return
                self.handle(target, opcode, body)
            self.read()

    def drain(self):
        with self.lock:
            self.link.setblocking(False)
            try:
                while True:
                    self.read()
            except BlockingIOError:
                pass
            finally:
                self.link.settimeout(2.0)
            for message in self.messages():
                self.handle(*message)

    def keymap(self):
        data = KEYMAP.encode() + b"\0"
        fd = os.memfd_create("keymap")
        try:
            os.write(fd, data)
            self.send(self.keys, 0, struct.pack("=II", 1, len(data)), fd)
        finally:
            os.close(fd)

    def move(self, x, y, width, height):
        with self.lock:
            self.send(self.mouse, 1, struct.pack("=IIIII", stamp(), x, y, width, height))
            self.send(self.mouse, 4)

    def button(self, code, down):
        with self.lock:
            self.send(self.mouse, 2, struct.pack("=III", stamp(), code, int(down)))
            self.send(self.mouse, 4)

    def click(self, code):
        self.button(code, True)
        time.sleep(0.04)
        self.button(code, False)

    def super_key(self, down):
        with self.lock:
            self.send(self.keys, 1, struct.pack("=III", stamp(), KEY_LEFTMETA, int(down)))
            self.send(self.keys, 2, struct.pack("=IIII", SUPER_MASK if down else 0, 0, 0, 0))
