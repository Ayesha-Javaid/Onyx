"""PyOnyx host API. One owner per connection."""

import time
from pathlib import Path
from onyxasm import assemble
from denyx import read_bank, decode


def firmware(source):
    if isinstance(source, (str, Path)):
        p = Path(source)
        words = (
            assemble(p.read_text(encoding="utf-8-sig"))
            if p.suffix.lower() == ".onyx"
            else read_bank(p)
        )
    else:
        words = list(source)
    if not 1 <= len(words) <= 256:
        raise ValueError("expected 1..256 words")
    for i, w in enumerate(words):
        if not isinstance(w, int) or decode(w)[0] == "illegal":
            raise ValueError(f"invalid instruction at {i}")
    return words


class Port:
    def __init__(self, chip, n):
        self.chip, self.index, self.base = chip, n, 528 + n * 16

    def status(self):
        s = self.chip.access(self.base + 2)
        return dict(
            pc=s & 255,
            flags=s >> 8 & 255,
            halted=bool(s & 65536),
            fault=bool(s & 131072),
            tx_ready=bool(s & 262144),
            rx_valid=bool(s & 524288),
        )

    def load(self, source):
        words = firmware(source)
        if self.chip.access(512) & (1 << self.index):
            raise RuntimeError("stop engine before loading")
        for i, w in enumerate(words):
            a = self.index * 256 + i
            self.chip.access(a, w)
            if self.chip.access(a) != w:
                raise RuntimeError(f"readback failed at {a:03X}")
        return len(words)

    def dump(self, count=256):
        if not 1 <= count <= 256:
            raise ValueError("count must be 1..256")
        return [self.chip.access(self.index * 256 + i) for i in range(count)]

    def start(self):
        self.chip.run(self.chip.access(512) | (1 << self.index))

    def stop(self):
        self.chip.run(self.chip.access(512) & ~(1 << self.index))

    def write(self, value):
        self.chip.access(self.base, value)

    def read(self, timeout=3):
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            s = self.status()
            if s["fault"]:
                raise RuntimeError(str(s))
            if s["rx_valid"]:
                return self.chip.access(self.base + 1)
            if hasattr(self.chip.bus, "advance"):
                self.chip.bus.advance(64)
        raise TimeoutError(f"engine {self.index} RX timeout")


class Onyx:
    def __init__(self, port=None, bus=None):
        if bus is None:
            if port is None:
                from onyxsim import Sim

                bus = Sim()
            else:
                from transport import Link

                bus = Link(port)
        self.bus = bus
        self.engine0, self.engine1 = self.engines = Port(self, 0), Port(self, 1)

    def __enter__(self):
        return self

    def __exit__(self, *args):
        self.close()

    def close(self):
        if hasattr(self.bus, "close"):
            self.bus.close()

    def access(self, a, v=None):
        return self.bus.access(a, v)

    def run(self, mask=3):
        if mask not in range(4):
            raise ValueError("invalid run mask")
        self.access(512, mask)

    def stop(self):
        self.run(0)

    def configure(self, cfg=0xF0, side=0x32):
        if not 0 <= cfg <= 65535 or not 0 <= side <= 63:
            raise ValueError("configuration out of range")
        self.access(513, cfg)
        self.access(514, side)

    def boot(self, a, b=None, cfg=0xF0, side=0x32):
        first = firmware(a)
        second = firmware(b) if b is not None else None
        self.stop()
        self.access(515, 255)
        self.configure(cfg, side)
        self.engine0.load(first)
        if second:
            self.engine1.load(second)
        self.run(3 if second else 1)

    def gpio(self):
        v = self.access(517)
        return dict(inputs=v & 255, outputs=v >> 8 & 255, enable=v >> 16 & 255)
