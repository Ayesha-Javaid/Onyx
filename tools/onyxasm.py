"""Assemnyx v0.1.1 - Two-pass assembler for one 256-word Onyx engine bank."""

import argparse
import re
import struct
from pathlib import Path

SET = "X Y XH YH PINS OE LIMITL LIMITH OSR IN_WIDTH OUT_WIDTH PULL_BITS PUSH_BITS"
REG = "X Y ISR OSR PINS OE LIMIT"
COND = "ALWAYS XZ XNZ YZ YNZ EQ NE Z NZ C NC TIMEOUT LATE TX_EMPTY RX_FULL IO_FAIL"
ALU = "ADD SUB AND OR XOR CMP SHL SHR"
CTRL = "HALT CLR_ISR CLR_OSR CLR_FLAGS CMP_XY"
ID = r"[A-Z_][A-Z_0-9]*"


def choice(value, names):
    if value not in names.split():
        raise ValueError(f"expected one of {names}, got {value}")
    return names.split().index(value)


def number(token, maximum):
    try:
        n = int(token, 10 if token.isdecimal() else 0)
    except ValueError:
        raise ValueError(f"expected integer, got {token}") from None
    if not 0 <= n <= maximum:
        raise ValueError(f"{token} outside 0..{maximum}")
    return n


def pin(token):
    return choice(token, "P0 P1 P2 P3 P4 P5 P6 P7")


def encode(line, labels):
    suffix = re.search(r"\[\s*(\w+)\s*\]$", line)
    if suffix:
        line = line[: suffix.start()].strip()
    if not line:
        raise ValueError("missing instruction")
    op, *rest = line.split(None, 1)
    if suffix and op not in ("NOP", "PIN", "IN", "OUT"):
        raise ValueError("delay suffix requires NOP, PIN, IN or OUT")
    delay = number(suffix[1], 4095 if op == "NOP" else 63) if suffix else 0
    side = re.search(r"\s+SIDE\s+(\w+)$", line)
    if side:
        if op not in ("IN", "OUT"):
            raise ValueError("SIDE requires IN or OUT")
        rest = [line[: side.start()].split(None, 1)[-1]]
    args = [v.strip() for v in rest[0].split(",")] if rest else []

    def count(*sizes):
        if len(args) not in sizes or "" in args:
            raise ValueError(
                f"wrong operands for {op}, expected {sizes} comma-separated"
            )

    def addr(t):
        if t in labels:
            return labels[t]
        if re.fullmatch(ID, t):
            raise ValueError(f"undefined label {t}")
        return number(t, 255)

    a, b, c = (args + [""] * 3)[:3]
    if op == "NOP":
        count(0)
        return delay
    if op in ("DELAY", ".WORD"):
        count(1)
        return number(a, 4095 if op == "DELAY" else 65535)
    if op == "SET":
        count(2)
        i, v = choice(a, SET), number(b, 255)
        if i in (9, 10) and v not in (1, 2, 4, 8):
            raise ValueError("width must be 1, 2, 4 or 8")
        if i >= 11 and v not in (0, 8, 16, 32):
            raise ValueError("threshold must be 0, 8, 16 or 32")
        return 0x1000 | i << 8 | v
    if op == "MOV":
        count(2)
        return 0x2000 | choice(a, REG) << 8 | choice(b, REG + " GPIO ISR_TOP") << 4
    if op in ("IN", "OUT"):
        count(1, 2)
        direction = choice(b or "RIGHT", "RIGHT LEFT")
        action = choice(side[1] if side else "KEEP", "KEEP LOW HIGH TOGGLE")
        return (
            (0x3000 if op == "IN" else 0x4000)
            | pin(a) << 9
            | direction << 8
            | action << 6
            | delay
        )
    if op == "JMP":
        count(1, 2)
        return 0x5000 | (choice(a, COND) << 8 if b else 0) | addr(b or a)
    if op == "WAIT":
        count(2, 3)
        return (
            0x6000
            | choice(a, "LOW HIGH RISE FALL") << 10
            | pin(b) << 7
            | choice(c or "FOREVER", "FOREVER TIMEOUT") << 6
        )
    if op == "LOOP":
        count(2)
        return 0x7000 | choice(a, "X Y") << 11 | addr(b)
    if op == "PIN":
        count(2)
        return (
            0x8000
            | pin(a) << 9
            | choice(b, "LOW HIGH TOGGLE RELEASE LATCH_LOW LATCH_HIGH ENABLE") << 6
            | delay
        )
    if op in ("PUSH", "PULL"):
        count(1, 2)
        base, regs = (
            (0x9000, "ISR X Y OSR") if op == "PUSH" else (0xA000, "OSR X Y ISR")
        )
        return base | choice(b or "BLOCK", "NOWAIT BLOCK") << 11 | choice(a, regs) << 7
    if op == "EVENT":
        count(2)
        return 0xB000 | choice(a, "SET CLEAR WAIT TAKE") << 10 | number(b, 7) << 7
    if op == "TIME":
        if a == "WAIT":
            count(2)
            return 0xC400 | number(b, 1023)
        count(1)
        modes = {"RESET": 0xC000, "LIMIT": 0xC800, "READ": 0xCC00}
        if a not in modes:
            raise ValueError("expected TIME RESET, WAIT, LIMIT or READ")
        return modes[a]
    if op in ALU.split():
        count(2)
        return (
            0xD000
            | choice(op, ALU) << 9
            | choice(a, "X Y") << 8
            | number(b, 15 if op in ("SHL", "SHR") else 255)
        )
    if op == "MEASURE":
        count(3, 4)
        timeout = choice(args[3] if len(args) == 4 else "FOREVER", "FOREVER TIMEOUT")
        return (
            0xE000
            | pin(a) << 9
            | choice(b, "LOW HIGH") << 8
            | choice(c, "X Y") << 7
            | timeout << 6
        )
    if op in CTRL.split():
        count(0)
        return 0xF000 | choice(op, CTRL)
    raise ValueError(f"unknown instruction {op}")


def compile_source(source):
    rows, labels = [], {}
    block = None
    for n, raw in enumerate(source.splitlines(), 1):
        s = re.split(r";|#|//", raw)[0].strip().upper()
        if not s:
            continue
        try:
            if re.fullmatch(r"\.PROGRAM\s+" + ID, s):
                if rows or labels or block is not None:
                    raise ValueError(".program belongs at the start")
                continue
            if s.startswith(".REPEAT "):
                if block is not None:
                    raise ValueError("nested repeats unsupported")
                times = number(s.split()[1], 256) if len(s.split()) == 2 else 0
                if not times:
                    raise ValueError("expected .repeat 1..256")
                block = []
                continue
            if s == ".ENDREPEAT":
                if not block:
                    raise ValueError("empty or unmatched .endrepeat")
                rows.extend(block * times)
                block = None
            else:
                if ":" in s:
                    name, s = map(str.strip, s.split(":", 1))
                    if (
                        block is not None
                        or not re.fullmatch(ID, name)
                        or name in labels
                        or len(rows) >= 256
                    ):
                        raise ValueError(f"invalid, repeated or misplaced label {name}")
                    labels[name] = len(rows)
                if s:
                    (rows if block is None else block).append((n, s))
            if len(rows) + len(block or []) > 256:
                raise ValueError("program exceeds 256 words")
        except ValueError as e:
            raise ValueError(f"line {n}: {e}") from None
    if block is not None:
        raise ValueError("missing .endrepeat")
    if not rows:
        raise ValueError("empty program")
    words = []
    for n, s in rows:
        try:
            words.append(encode(s, labels))
        except ValueError as e:
            raise ValueError(f"line {n}: {e}") from None
    return words, rows


def assemble(source):
    return compile_source(source)[0]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path)
    p.add_argument("-o", "--output", type=Path, help=".hex or little-endian .bin")
    p.add_argument(
        "--list",
        action="store_true",
        help="show address, word, source line and instruction",
    )
    a = p.parse_args()
    dest = a.output or a.source.with_suffix(".hex")
    try:
        if dest.resolve() == a.source.resolve() or dest.suffix.lower() not in (
            ".hex",
            ".bin",
        ):
            raise ValueError("choose a separate .hex or .bin output")
        words, rows = compile_source(a.source.read_text(encoding="utf-8-sig"))
        if dest.suffix.lower() == ".bin":
            dest.write_bytes(struct.pack(f"<{len(words)}H", *words))
        else:
            dest.write_bytes("".join(f"{w:04X}\n" for w in words).encode("ascii"))
        if a.list:
            for i, (w, (n, s)) in enumerate(zip(words, rows)):
                print(f"{i:02X}  {w:04X}  {n:4}  {s}")
        print(f"{len(words)}/256 words -> {dest}")
    except (ValueError, OSError) as e:
        p.error(f"{a.source}: {e}")


if __name__ == "__main__":
    main()
