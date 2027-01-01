"""Compare a deterministic 128-cycle program with the Verilog engine."""

from pathlib import Path
import tempfile, subprocess
from onyxsim import Engine
from onyxasm import assemble

program = """SET X, 5
SET OE, 7
SET OSR, 165
SET LIMITL, 3
loop: OUT P0 SIDE HIGH [2]
IN P1 SIDE LOW [1]
ADD Y, 3
LOOP X, loop
MOV OSR, Y
XOR Y, 1
CMP Y, 14
JMP Z, ok
HALT
ok: WAIT LOW, P0, TIMEOUT
MEASURE P1, LOW, X, TIMEOUT
TIME RESET
TIME WAIT, 7
TIME READ
PULL X, NOWAIT
PUSH OSR
PIN P1, TOGGLE [3]
EVENT SET, 3
CLR_FLAGS
HALT"""


def compare():
    rtl = Path(__file__).resolve().parent / "rtl"
    e = Engine()
    words = assemble(program)
    e.mem[: len(words)] = words
    with tempfile.TemporaryDirectory() as tmp:
        Path(tmp, "program.hex").write_text("".join(f"{w:04X}\n" for w in e.mem))
        subprocess.run(
            ["iverilog", "-g2012", "-s", "compare", "-o", "diff.vvp"]
            + [
                rtl / (name + ".sv")
                for name in [
                    "onyx_pkg",
                    "onyx_decoder",
                    "onyx_io",
                    "onyx_engine",
                    "compare",
                ]
            ],
            cwd=tmp,
            check=True,
        )
        rows = subprocess.check_output(
            ["vvp", "diff.vvp"], cwd=tmp, text=True
        ).splitlines()
    if len(rows) != 128:
        raise RuntimeError("short trace")
    e.prev = 5
    for i, row in enumerate(rows, 1):
        e.tick(5, 0, 2)
        got = [
            e.pc,
            e.x,
            e.y,
            e.isr,
            e.osr,
            e.pins,
            e.oe,
            e.flags(),
            e.delay,
            e.valid,
            e.halt,
            e.limit,
        ]
        if got != list(map(int, row.split())):
            raise AssertionError((i, got, row))
    print("PASS 128 cycles x 12 fields vs onyx_engine.sv")


if __name__ == "__main__":
    compare()
