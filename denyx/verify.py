"""Check Denyx against the Onyx decoder and Assemnyx."""

from pathlib import Path
from collections import Counter
import argparse, json, subprocess, tempfile
from denyx import decode, disassemble
from reference.onyxasm import assemble

ROOT = Path(__file__).resolve().parent
REF = ROOT / "reference"


def rtl(folder):
    with tempfile.TemporaryDirectory() as tmp:
        target = Path(tmp) / "sweep.vvp"
        subprocess.run(
            [
                "iverilog",
                "-g2012",
                "-s",
                "sweep",
                "-o",
                target,
                folder / "onyx_pkg.sv",
                folder / "onyx_decoder.sv",
                ROOT / "sweep.sv",
            ],
            check=True,
        )
        lines = subprocess.check_output(["vvp", target], text=True).splitlines()
    if len(lines) != 65536:
        raise ValueError("incomplete decoder sweep")
    for i, line in enumerate(lines):
        if line.lower() not in (f"{i:04x} 0", f"{i:04x} 1"):
            raise ValueError(line)
    return bytes(int(line[-1]) for line in lines)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument(
        "--rtl",
        nargs="?",
        type=Path,
        const=REF,
        help="simulate bundled RTL or specify path to RTL folder",
    )
    args = p.parse_args()
    flags = rtl(args.rtl) if args.rtl else (REF / "illegal.bin").read_bytes()
    print("Decoder reference:", args.rtl or "saved Icarus sweep")
    if len(flags) != 65536:
        raise ValueError("wrong reference size")
    counts = Counter()
    for w, flag in enumerate(flags):
        kind, s = decode(w)
        if int(kind == "illegal") != flag or assemble(s) != [w]:
            raise ValueError(f"{w:04X} illegal={flag} {kind} {s}")
        if kind == "alias" and assemble(s.split("alias of ")[1]) != [w & 0xFF0F]:
            raise ValueError(s)
        counts[kind] += 1
    print("PASS 65536 classifications and exact word round trips", dict(counts))
    programs = json.loads((REF / "golden.json").read_text())
    total = 0
    for name, hexwords in programs.items():
        words = [int(x, 16) for x in hexwords.split()]
        if assemble(disassemble(words, strict=True)) != words:
            raise ValueError(name)
        total += len(words)
    print(
        "PASS",
        len(programs),
        "firmware images,",
        total,
        "words with label reconstruction",
    )


if __name__ == "__main__":
    main()
