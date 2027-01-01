import time


class Link:
    def __init__(self, port, stream=None):
        if stream is None:
            import serial

            stream = serial.Serial(port, 115200, timeout=0.2, write_timeout=2)
        self.stream = stream
        self.seq = time.monotonic_ns() & 0xFFFFFFFF
        try:
            if self.ask("HELLO") != "PICO" or self.ask("INIT") != "READY":
                raise RuntimeError("bridge or IR capture failed")
        except BaseException:
            self.close()
            raise

    def close(self):
        self.stream.close()

    def ask(self, body):
        self.seq += 1
        prefix = f"OL1 {self.seq:x} "
        message = (prefix + body + "\n").encode()
        if self.stream.write(message) != len(message):
            raise IOError("short USB write")
        deadline = time.monotonic() + 3
        buf = b""
        while time.monotonic() < deadline:
            buf += self.stream.readline(256)
            if buf.endswith(b"\n"):
                line = buf.decode("ascii", "replace").strip()
                buf = b""
                if line.startswith(prefix):
                    return line[len(prefix) :]
            if len(buf) > 1024:
                raise IOError("oversized bridge response")
        raise TimeoutError(
            "Pico response missing. Check port and bridge. Write state unknown."
        )

    def access(self, a, v=None):
        if not 0 <= a < 1024 or v is not None and not 0 <= v < 1 << 32:
            raise ValueError("bus range")
        word = (1 << 43) | (a << 32) | ((1 << 42) | v if v is not None else 0)
        r = self.ask(f"X {word:011x}")
        if not r.startswith("R "):
            raise IOError(r)
        reply = int(r[2:], 16)
        if reply >> 32 == 3:
            raise RuntimeError(f"rejected address {a:03X}")
        if reply >> 32 != 2:
            raise IOError("invalid TAP response")
        return reply & 0xFFFFFFFF
