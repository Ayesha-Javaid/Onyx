from pyonyx import Onyx
from pathlib import Path
import argparse

E = Path(__file__).resolve().parent / "examples"


def ex(name):
    return E / (name + ".onyx")


def check(actual, expected):
    if actual != expected:
        raise AssertionError(f"got {actual!r}, expected {expected!r}")


def suite(c, data):
    a, b = c.engines
    c.boot(ex("echo"), ex("echo"))
    for i in data:
        w = (i * 0x9E3779B1 + 0x13579BDF) & 0xFFFFFFFF
        a.write(w)
        b.write(w ^ 0xFFFFFFFF)
        check(b.read(), w ^ 0xFFFFFFFF)
        check(a.read(), w)
    print("PASS dual FIFO echo")
    c.boot(ex("request"), ex("ack"))
    a.write(0xCAFEF00D)
    check(a.read(), 0xCAFEF00D)
    check(c.access(515), 0)
    print("PASS events")
    for mode in [
        "uart",
        "spi_1mhz",
        "spi_2mhz",
        "spi_3mhz",
        "spi_5mhz",
        "write",
        "read",
        "stretch",
        "uart",
    ]:
        if mode == "uart":
            c.boot(ex("uart_tx"), ex("uart_rx"), 0xF2)
        elif mode.startswith("spi"):
            c.boot(ex(mode))
        elif mode == "write":
            c.boot(ex("i2c_write_controller"), ex("i2c_write_target"), 0x702)
        else:
            c.boot(ex("i2c_read_controller"), ex("i2c_" + mode + "_target"), 0x1712)
        for i in data:
            if mode == "uart" or mode.startswith("spi"):
                a.write(i)
                check((b if mode == "uart" else a).read(), i)
            else:
                before = c.access(517) & 128
                if mode == "write":
                    a.write(0xA0000000 | (i << 16))
                    check(a.read() & 3, 0)
                    check(b.read() & 65535, 0xA000 | i)
                else:
                    b.write(i << 24)
                    a.write(0xA1000000)
                    check(a.read() & 511, i)
                    check(b.read() & 511, 0x143)
                check(before ^ (c.access(517) & 128), 128 if mode == "stretch" else 0)
        print("PASS", mode, len(data))
    c.stop()
    print("PASS ALL", 9 * len(data), "protocol cases")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--port")
    p.add_argument("--full", action="store_true")
    p.add_argument("--overwrite-banks", action="store_true")
    args = p.parse_args()
    if args.port and not args.overwrite_banks:
        p.error("hardware test replaces both banks, add --overwrite-banks")
    if not args.port:
        import unittest

        result = unittest.TextTestRunner().run(
            unittest.defaultTestLoader.loadTestsFromName("test_tools")
        )
        if not result.wasSuccessful():
            raise SystemExit(1)
    print("Hardware " + args.port if args.port else "OnyxSim")
    with Onyx(args.port) as c:
        suite(c, range(256) if args.full else (0, 85, 170, 255))
