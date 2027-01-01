"""Serial scan integration and cycle comparison with Icarus."""

import subprocess, tempfile
from pathlib import Path
from test_all import suite, Onyx
from transport import Link
from compare import compare

ROOT = Path(__file__).resolve().parent


class VirtualUSB:
    def __init__(self, scan):
        self.bridge = {"scan": scan, "tick": lambda *args: None}
        code = (ROOT / "pico_bridge.py").read_text()
        exec(code[code.index("def handle") : code.index("def serve")], self.bridge)

    def write(self, data):
        self.reply = (self.bridge["handle"](data.decode()) + "\n").encode()
        return len(data)

    def readline(self, n):
        return self.reply

    def close(self):
        pass


def run(tmp):
    out = Path(tmp) / "tb.vvp"
    files = [
        "onyx_pkg",
        "onyx_decoder",
        "onyx_io",
        "onyx_engine",
        "onyx_dual",
        "onyx_top",
        "arty",
        "tb",
    ]
    subprocess.run(
        ["iverilog", "-g2012", "-DSIM", "-DONYX_GENERIC", "-s", "tb", "-o", out]
        + [ROOT / "rtl" / (x + ".sv") for x in files],
        check=True,
    )
    p = subprocess.Popen(
        ["vvp", out], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True
    )

    def scan(n, w):
        print(n, hex(w)[2:], file=p.stdin, flush=True)
        return int(p.stdout.readline(), 16)

    try:
        with Onyx(bus=Link(None, VirtualUSB(scan))) as c:
            suite(c, [0x55])
    finally:
        p.terminate()
        p.wait()


if __name__ == "__main__":
    compare()
    with tempfile.TemporaryDirectory() as t:
        run(t)
