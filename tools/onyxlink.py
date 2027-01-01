"""OnyxLink USB commands for the MicroPython bridge."""

import argparse
from pathlib import Path
from pyonyx import Onyx


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--port", required=True)
    commands = p.add_subparsers(dest="cmd", required=True)
    for cmd in (
        "connect",
        "status",
        "stop",
        "run",
        "load",
        "dump",
        "read",
        "write",
        "config",
    ):
        s = commands.add_parser(cmd)
        if cmd in ("load", "dump", "read", "write"):
            s.add_argument("--engine", type=int, choices=(0, 1), required=True)
        if cmd in ("load", "dump"):
            s.add_argument("file", type=Path)
        if cmd == "dump":
            s.add_argument("--count", type=int, default=256)
        if cmd in ("run", "write", "config"):
            s.add_argument("value", type=lambda x: int(x, 0))
    a = p.parse_args()
    with Onyx(a.port) as c:
        e = c.engines[getattr(a, "engine", 0)]
        if a.cmd in ("connect", "status"):
            print("PASS Pico and Onyx IR capture. Run mask", c.access(512))
            print("GPIO", c.gpio(), "events", c.access(515), "denied", c.access(516))
            for i, x in enumerate(c.engines):
                print(i, x.status())
        elif a.cmd == "stop":
            c.stop()
        elif a.cmd == "run":
            c.run(a.value)
        elif a.cmd == "config":
            c.configure(a.value)
        elif a.cmd == "load":
            print(e.load(a.file), "words verified")
        elif a.cmd == "read":
            print(f"0x{e.read():08X}")
        elif a.cmd == "write":
            e.write(a.value)
        elif a.cmd == "dump":
            if a.file.suffix.lower() != ".hex":
                p.error("dump destination must be .hex")
            data = e.dump(a.count)
            with a.file.open("xb") as f:
                f.write("".join(f"{w:04X}\n" for w in data).encode())
        print("OK", a.cmd)


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, ValueError, ImportError) as err:
        raise SystemExit(str(err))
