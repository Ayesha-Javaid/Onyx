"""Independent Onyx execution model with ideal OnyxAll jumper wiring."""

from collections import deque
from functools import lru_cache
from denyx import decode

MASK = 0xFFFFFFFF


@lru_cache(None)
def illegal(w):
    return decode(w)[0] == "illegal"


class Engine:
    def __init__(self):
        self.mem = [0xF000] * 256
        self.reset()

    def reset(self):
        self.tx, self.rx = deque(), deque()
        self.x = self.y = self.isr = self.osr = self.limit = self.pins = self.oe = 0
        self.iw = self.ow = 1
        self.pull = self.push = self.tc = self.rc = self.reload = 0
        self.pc = self.valid = self.delay = self.halt = self.fault = 0
        self.z = self.c = self.timeout = self.late = self.fail = 0
        self.timer = self.age = self.width = self.prev = 0

    def flags(self):
        return sum(
            int(x) << i
            for i, x in enumerate(
                (
                    self.z,
                    self.c,
                    self.timeout,
                    self.late,
                    not self.tx,
                    len(self.rx) == 4,
                    self.fail,
                    self.fault,
                )
            )
        )

    def tick(self, gpio, events, side):
        if self.halt:
            return 0, 0
        prev, self.prev = self.prev, gpio
        self.timer = min(65535, self.timer + 1)
        if self.delay:
            self.delay -= 1
            return 0, 0
        if not self.valid:
            self.valid = True
            self.pc = (self.pc + 1) & 255
            return 0, 0
        w = self.mem[(self.pc - 1) & 255]
        op = w >> 12
        sub = (w >> 8) & 15
        p = sub >> 1
        mode = sub >> 2
        sel = (w >> 7) & 7
        imm = w & 255
        left = sub & 1
        action = imm >> 6
        n = self.iw if op == 3 else self.ow
        lanes = ((1 << n) - 1) << p
        if illegal(w) or (
            op in (3, 4) and (lanes > 255 or (action and lanes & (1 << side)))
        ):
            self.halt = self.fault = 1
            self.oe = 0
            self.pc = (self.pc + 1) & 255
            return 0, 0
        full = len(self.rx) == 4
        auto = bool(self.push and self.rc + n >= self.push)
        hit = bool(gpio & (1 << sel))
        changed = bool((prev ^ gpio) & (1 << sel))
        wait = (not hit, hit, hit and changed, not hit and changed)[mode]
        level = (gpio >> p) & 1
        finished = self.width > 0 and level != left
        expired = w & 64 and self.age >= self.limit
        deadline = w & 1023 if mode == 1 else self.limit
        if (
            (op == 3 and auto and full)
            or (op == 4 and self.reload and not self.tx)
            or (op == 6 and not wait and not expired)
            or (op == 9 and sub & 8 and full)
            or (op == 10 and sub & 8 and not self.tx)
            or (op == 11 and mode >= 2 and not events & (1 << sel))
            or (op == 12 and mode in (1, 2) and self.timer < deadline)
            or (op == 14 and not finished and not expired and self.width < 65535)
        ):
            self.age = min(65535, self.age + 1)
            if op == 14 and (
                self.width or (level == left and (prev ^ gpio) & (1 << p))
            ):
                self.width += 1
            return 0, 0
        width, self.width, self.age = self.width, 0, 0
        self.pc = (self.pc + 1) & 255
        x, y = self.x, self.y

        def branch():
            self.pc = imm
            self.valid = False

        if op == 0:
            self.delay = w
        elif op == 1:
            if sub <= 1:
                setattr(self, "xy"[sub], imm)
            elif sub <= 3:
                setattr(self, "xy"[sub - 2], ((x, y)[sub - 2] & 255) | (imm << 8))
            elif sub == 4:
                self.pins = imm
            elif sub == 5:
                self.oe = imm
            elif sub == 6:
                self.limit = (self.limit & 0xFF00) | imm
            elif sub == 7:
                self.limit = (self.limit & 255) | (imm << 8)
            elif sub == 8:
                self.osr, self.tc, self.reload = imm, 0, False
            elif sub == 9:
                self.iw = imm
            elif sub == 10:
                self.ow = imm
            elif sub == 11:
                self.pull, self.tc, self.reload = imm, 0, bool(imm)
            elif sub == 12:
                self.push, self.rc = imm, 0
                if imm:
                    self.isr = 0
        elif op == 2:
            value = (
                x,
                y,
                self.isr,
                self.osr,
                self.pins,
                self.oe,
                self.limit,
                gpio,
                self.isr >> 24,
            )[imm >> 4]
            setattr(
                self,
                ("x", "y", "isr", "osr", "pins", "oe", "limit")[sub],
                value & (65535, 65535, MASK, MASK, 255, 255, 65535)[sub],
            )
            if sub == 2:
                self.rc = 0
            if sub == 3:
                self.tc = self.reload = 0
        elif op in (3, 4):
            self.delay = w & 63
            if op == 3:
                bits = (gpio & lanes) >> p
                self.isr = (
                    ((self.isr << n) | bits) & MASK
                    if left
                    else (bits << (32 - n)) | (self.isr >> n)
                )
                if auto:
                    self.rx.append(self.isr)
                    self.rc = self.isr = self.fail = 0
                elif self.push:
                    self.rc += n
            else:
                if self.reload:
                    self.osr = self.tx.popleft()
                    self.fail = 0
                bits = self.osr >> (32 - n) if left else self.osr
                self.pins = (self.pins & ~lanes) | ((bits << p) & lanes)
                self.osr = (self.osr << n) & MASK if left else self.osr >> n
                if self.pull:
                    self.tc += n
                    self.reload = self.tc >= self.pull
                    if self.reload:
                        self.tc = 0
            bit = 1 << side
            self.pins = (self.pins, self.pins & ~bit, self.pins | bit, self.pins ^ bit)[
                action
            ]
        elif op == 5:
            if (
                True,
                x == 0,
                x != 0,
                y == 0,
                y != 0,
                x == y,
                x != y,
                self.z,
                not self.z,
                self.c,
                not self.c,
                self.timeout,
                self.late,
                not self.tx,
                full,
                self.fail,
            )[sub]:
                branch()
        elif op == 6:
            self.timeout = not wait
        elif op == 7:
            v = y if sub else x
            setattr(self, "y" if sub else "x", max(0, v - 1))
            if v > 1:
                branch()
        elif op == 8:
            self.delay = w & 63
            m = (w >> 6) & 7
            bit = 1 << p
            if m in (0, 1, 6):
                self.oe |= bit
            if m in (0, 4):
                self.pins &= ~bit
            if m in (1, 5):
                self.pins |= bit
            if m == 2:
                self.pins ^= bit
            if m == 3:
                self.oe &= ~bit
        elif op == 9:
            self.fail = full
            if not full:
                self.rx.append((self.isr, x, y, self.osr)[sel & 3])
        elif op == 10:
            self.fail = not self.tx
            if self.tx:
                k = sel & 3
                setattr(
                    self,
                    ("osr", "x", "y", "isr")[k],
                    self.tx.popleft() & (65535 if k in (1, 2) else MASK),
                )
                if k == 0:
                    self.tc = self.reload = 0
                if k == 3:
                    self.rc = 0
        elif op == 11:
            return (1 << sel if mode == 0 else 0, 1 << sel if mode in (1, 3) else 0)
        elif op == 12:
            if mode == 0:
                self.timer = self.late = 0
            elif mode == 3:
                self.x = self.timer
            else:
                self.late = self.timer > deadline
        elif op == 13:
            v = y if left else x
            if p == 5:
                self.z, self.c = v == imm, v >= imm
            else:
                setattr(
                    self,
                    "xy"[left],
                    (
                        v + imm,
                        v - imm,
                        v & imm,
                        v | imm,
                        v ^ imm,
                        v,
                        v << (imm & 15),
                        v >> (imm & 15),
                    )[p]
                    & 65535,
                )
        elif op == 14:
            self.timeout = not finished
            if finished:
                setattr(self, "y" if w & 128 else "x", width)
        elif op == 15:
            if imm == 0:
                self.halt = 1
            elif imm == 1:
                self.isr = self.rc = 0
            elif imm == 2:
                self.osr, self.tc, self.reload = 0, 0, bool(self.pull)
            elif imm == 3:
                self.z = self.c = self.late = self.timeout = self.fail = 0
            else:
                self.z, self.c = x == y, x >= y
        return 0, 0


class Sim:
    def __init__(self, jumper=True):
        self.eng = [Engine(), Engine()]
        self.cfg = 0xF0
        self.side = 0x32
        self.jumper = jumper
        self.run = self.events = self.denied = self.cycles = self.held = self.marker = 0
        self.meta = self.synced = 15
        self.external = 15

    def pads(self):
        a, b = self.eng
        owner = self.cfg & 255
        od = self.cfg >> 8
        latch = a.pins & ~owner | b.pins & owner
        oe = (a.oe & ~owner | b.oe & owner) & ~(latch & od)
        return latch & ~od, oe

    def advance(self, count):
        for _ in range(count):
            out, oe = self.pads()
            sample = ((out & oe) | (~oe & self.external)) & 15
            if self.jumper:
                if oe & 3 == 3 and out & 3 in (1, 2):
                    raise RuntimeError("JA1/JA2 drive conflict")
                if sample & 3 != 3:
                    sample &= ~3
            if oe & 16:
                sample &= ~4
            sample |= self.marker
            self.held = self.held + 1 if oe & 16 and not oe & 4 else 0
            if self.held == 900:
                self.marker ^= 128
            add = clear = 0
            for i, e in enumerate(self.eng):
                if self.run & (1 << i):
                    self.denied |= e.oe & (~self.cfg if i else self.cfg)
                    s, c = e.tick(self.synced, self.events, (self.side >> (3 * i)) & 7)
                    add |= s
                    clear |= c
                else:
                    e.prev = self.synced
            self.events = self.events & ~clear | add
            self.synced, self.meta = self.meta, sample
            self.cycles += 1

    def access(self, a, v=None):
        if not 0 <= a <= 0x3FF or v is not None and not 0 <= v <= MASK:
            raise ValueError("bus range")
        if a < 512:
            bank = a >> 8
            if not self.run & (1 << bank):
                m = self.eng[bank].mem
                if v is None:
                    return m[a & 255]
                m[a & 255] = v & 65535
                return 0
        elif a == 512:
            if v is None:
                return self.run
            self.run = v & 3
            for i, e in enumerate(self.eng):
                if not self.run & (1 << i):
                    e.reset()
            return 0
        elif a in (513, 514, 515, 516):
            name = ("cfg", "side", "events", "denied")[a - 513]
            old = getattr(self, name)
            if v is None:
                return old
            if a >= 515 or not self.run:
                setattr(
                    self,
                    name,
                    old & ~v if a >= 515 else v & (65535 if a == 513 else 63),
                )
                return 0
        elif a == 517 and v is None:
            out, oe = self.pads()
            return oe << 16 | out << 8 | self.synced
        elif a in (528, 529, 530, 544, 545, 546):
            i = int(a >= 544)
            e = self.eng[i]
            running = self.run >> i & 1
            if a % 16 == 2 and v is None:
                return (
                    e.pc
                    | e.flags() << 8
                    | e.halt << 16
                    | e.fault << 17
                    | int(running and len(e.tx) < 4) << 18
                    | int(running and bool(e.rx)) << 19
                )
            if running and a % 16 == 0 and v is not None and len(e.tx) < 4:
                e.tx.append(v)
                return 0
            if running and a % 16 == 1 and v is None and e.rx:
                return e.rx.popleft()
        raise RuntimeError(f"rejected address {a:03X}")


def main():
    import argparse, csv
    from pyonyx import Onyx

    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("bank0")
    p.add_argument("--bank1")
    p.add_argument("--cycles", type=int, default=64)
    p.add_argument("--tx", type=lambda x: int(x, 0))
    p.add_argument("--cfg", type=lambda x: int(x, 0), default=0xF0)
    p.add_argument("--trace", default="trace.csv")
    p.add_argument("--no-jumper", action="store_true")
    args = p.parse_args()
    if args.cycles < 1:
        p.error("positive cycle count required")
    sim = Sim(not args.no_jumper)
    chip = Onyx(bus=sim)
    chip.boot(args.bank0, args.bank1, args.cfg)
    if args.tx is not None:
        chip.engine0.write(args.tx)
    with open(args.trace, "x", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(
            [
                "cycle",
                "engine",
                "fetch_pc",
                "valid",
                "delay",
                "x",
                "y",
                "isr",
                "osr",
                "pins",
                "oe",
                "inputs",
                "events",
                "tx_depth",
                "rx_depth",
                "flags",
                "halted",
            ]
        )
        for _ in range(args.cycles):
            sim.advance(1)
            for i, e in enumerate(sim.eng):
                if sim.run >> i & 1:
                    writer.writerow(
                        [
                            sim.cycles,
                            i,
                            e.pc,
                            int(e.valid),
                            e.delay,
                            e.x,
                            e.y,
                            e.isr,
                            e.osr,
                            e.pins,
                            e.oe,
                            sim.synced,
                            sim.events,
                            len(e.tx),
                            len(e.rx),
                            e.flags(),
                            e.halt,
                        ]
                    )
                    if e.fault:
                        raise SystemExit(f"fault on engine {i} cycle {sim.cycles}")
    for i, e in enumerate(sim.eng):
        print(i, chip.engines[i].status(), "RX", [hex(w) for w in e.rx])
    print("Trace saved", args.trace)


if __name__ == "__main__":
    main()
