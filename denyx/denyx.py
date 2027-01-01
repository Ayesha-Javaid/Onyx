"""Denyx 0.1 | Lossless Onyx bank disassembler."""

import argparse
import re
import struct
import sys
from pathlib import Path

REG = "X Y ISR OSR PINS OE LIMIT".split()
SET = (
    "X Y XH YH PINS OE LIMITL LIMITH OSR IN_WIDTH OUT_WIDTH PULL_BITS PUSH_BITS".split()
)
COND = (
    "ALWAYS XZ XNZ YZ YNZ EQ NE Z NZ C NC TIMEOUT LATE TX_EMPTY RX_FULL IO_FAIL".split()
)
CTRL = "HALT CLR_ISR CLR_OSR CLR_FLAGS CMP_XY".split()


def decode(w, labels=None):
    """Return classification and reassemblable source for one word."""
    if not 0 <= w <= 65535:
        raise ValueError("expected a 16-bit word")
    op = w >> 12
    sub = (w >> 8) & 15
    imm = w & 255
    pin = sub >> 1
    mode = sub >> 2
    sel = (w >> 7) & 7
    delay = f" [{w&63}]" if w & 63 else ""
    timeout = ", TIMEOUT" if w & 64 else ""
    target = (labels or {}).get(imm, f"0x{imm:02X}")
    text = None
    if op == 0:
        text = f"DELAY {w}" if w else "NOP"
    elif op == 1:
        if (
            sub < 9
            or (sub in (9, 10) and imm in (1, 2, 4, 8))
            or (sub in (11, 12) and imm in (0, 8, 16, 32))
        ):
            text = f"SET {SET[sub]}, {imm}"
    elif op == 2 and sub < 7 and imm >> 4 <= 8 and not w & 15:
        src = (REG + ["GPIO", "ISR_TOP"])[imm >> 4]
        text = f"MOV {REG[sub]}, {src}"
    elif op in (3, 4):
        shift = ", LEFT" if sub & 1 else ""
        side = ["", " SIDE LOW", " SIDE HIGH", " SIDE TOGGLE"][imm >> 6]
        text = ("IN" if op == 3 else "OUT") + f" P{pin}{shift}{side}{delay}"
    elif op == 5:
        text = "JMP " + (COND[sub] + ", " if sub else "") + target
    elif op == 6 and not w & 63:
        condition = ["LOW", "HIGH", "RISE", "FALL"][mode]
        text = f"WAIT {condition}, P{sel}{timeout}"
    elif op == 7 and sub in (0, 8):
        text = "LOOP " + ("Y" if sub else "X") + ", " + target
    elif op == 8:
        action = (w >> 6) & 7
        if action != 7:
            name = "LOW HIGH TOGGLE RELEASE LATCH_LOW LATCH_HIGH ENABLE".split()[action]
            text = f"PIN P{pin}, {name}{delay}"
    elif op in (9, 10) and not w & 0x67F:
        cmd, regs = ("PUSH", "ISR X Y OSR") if op == 9 else ("PULL", "OSR X Y ISR")
        text = cmd + " " + regs.split()[sel & 3] + ("" if sub & 8 else ", NOWAIT")
    elif op == 11 and not w & 127:
        text = "EVENT " + ["SET", "CLEAR", "WAIT", "TAKE"][mode] + f", {sel}"
    elif op == 12 and (mode == 1 or not w & 1023):
        text = "TIME " + ["RESET", f"WAIT, {w&1023}", "LIMIT", "READ"][mode]
    elif op == 13:
        cmd = "ADD SUB AND OR XOR CMP SHL SHR".split()[pin]
        reg = "Y" if sub & 1 else "X"
        if pin >= 6 and imm > 15:
            return "alias", f".word 0x{w:04X} ; legal alias of {cmd} {reg}, {imm&15}"
        text = f"{cmd} {reg}, {imm}"
    elif op == 14 and not w & 63:
        level = "HIGH" if sub & 1 else "LOW"
        dest = "Y" if w & 128 else "X"
        text = f"MEASURE P{pin}, {level}, {dest}{timeout}"
    elif op == 15 and (w & 4095) < 5:
        text = CTRL[imm]
    if text is None:
        return "illegal", f".word 0x{w:04X} ; illegal in onyx_decoder"
    return "canonical", text


def disassemble(words, strict=False):
    if not 1 <= len(words) <= 256:
        raise ValueError("expected 1..256 words starting at address zero")
    labels = {
        w & 255: f"L_{w&255:02X}"
        for w in words
        if (w >> 12 == 5 or w >> 8 in (0x70, 0x78)) and (w & 255) < len(words)
    }
    lines = []
    for pc, w in enumerate(words):
        kind, text = decode(w, labels)
        if strict and kind == "illegal":
            raise ValueError(f"illegal word 0x{w:04X} at PC 0x{pc:02X}")
        if pc in labels:
            lines.append(labels[pc] + ":")
        lines.append(f"    {text}  ; {pc:02X} {w:04X}")
    return "\n".join(lines) + "\n"


def read_bank(path):
    ext = path.suffix.lower()
    if ext == ".bin":
        data = path.read_bytes()
        if len(data) % 2:
            raise ValueError("odd binary length")
        return [w for w, in struct.iter_unpack("<H", data)]
    if ext != ".hex":
        raise ValueError("input must be .hex or .bin")
    words = []
    for i, line in enumerate(path.read_text(encoding="utf-8-sig").splitlines(), 1):
        s = re.split(r"//|#|;", line)[0].strip()
        if s:
            if not re.fullmatch(r"(?:0[xX])?[a-fA-F0-9]{4}", s):
                raise ValueError(f"line {i}: expected one four-digit hex word")
            words.append(int(s, 16))
    return words


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path)
    p.add_argument("-o", "--output", type=Path)
    p.add_argument(
        "--strict", action="store_true", help="stop on decoder-illegal words"
    )
    a = p.parse_args()
    try:
        words = read_bank(a.source)
        result = disassemble(words, a.strict)
        if a.output:
            if (
                a.output.suffix.lower() != ".onyx"
                or a.output.resolve() == a.source.resolve()
            ):
                raise ValueError("choose a separate .onyx output")
            a.output.write_bytes(result.encode("ascii"))
        else:
            print(result, end="")
        for kind in ("illegal", "alias"):
            pcs = [f"{i:02X}" for i, w in enumerate(words) if decode(w)[0] == kind]
            if pcs:
                print(kind, "at PC", ", ".join(pcs), file=sys.stderr)
    except (ValueError, OSError) as e:
        p.error(str(e))


if __name__ == "__main__":
    main()
