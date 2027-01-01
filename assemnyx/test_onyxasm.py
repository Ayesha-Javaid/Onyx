import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from onyxasm import assemble

ROOT = Path(__file__).resolve().parent
GOLD = json.loads((ROOT / "golden.json").read_text())


class TestOnyx(unittest.TestCase):
    def test_firmware(self):
        for name, expected in GOLD.items():
            with self.subTest(program=name):
                src = (ROOT / "examples" / (name + ".onyx")).read_text()
                self.assertEqual(assemble(src), [int(w, 16) for w in expected.split()])

    def test_branches(self):
        self.assertEqual(
            assemble("JMP end\nloop: NOP\nend: JMP XNZ, loop"), [0x5002, 0, 0x5201]
        )
        self.assertEqual(
            assemble(".repeat 255\nNOP\n.endrepeat\nlast: JMP last")[-1], 0x50FF
        )

    def test_opcodes(self):
        for op, word in [
            ("NOP [4095]", 0xFFF),
            ("SET PUSH_BITS,32", 0x1C20),
            ("MOV LIMIT, GPIO", 0x2670),
            ("IN P7, LEFT SIDE TOGGLE [63]", 0x3FFF),
            ("OUT P1 SIDE HIGH", 0x4280),
            ("JMP IO_FAIL,255", 0x5FFF),
            ("WAIT RISE,P3,TIMEOUT", 0x69C0),
            ("LOOP Y,0", 0x7800),
            ("PIN P7, ENABLE", 0x8F80),
            ("PUSH Y,NOWAIT", 0x9100),
            ("PULL ISR", 0xA980),
            ("EVENT TAKE,7", 0xBF80),
            ("TIME WAIT,1023", 0xC7FF),
            ("CMP Y,0xff", 0xDBFF),
            ("MEASURE P7,HIGH,Y,TIMEOUT", 0xEFC0),
            ("CMP_XY", 0xF004),
        ]:
            with self.subTest(op=op):
                self.assertEqual(assemble(op), [word])

    def test_rejections(self):
        for s in [
            "NOP [4096]",
            "SET IN_WIDTH,3",
            "PIN P8,LOW",
            "PUSH GPIO",
            "SET PULL_BITS,4",
            "JMP nowhere",
            "JMP 256",
            "a: NOP\na: HALT",
            "OUT P0 [64]",
            "OUT P0,1",
            "WAIT RISE,P3 [2]",
            ".repeat 256\nNOP\n.endrepeat\nHALT",
            ".word -1",
            "SHL X,16",
            "TIME WAIT,1024",
            "EVENT SET,8",
            "MOV GPIO,X",
            "HALT SIDE LOW",
        ]:
            with self.subTest(source=s), self.assertRaises(ValueError):
                assemble(s)

    def test_files(self):
        with tempfile.TemporaryDirectory() as tmp:
            for ext, expected in [
                ("hex", b"A800\n9980\n5000\n"),
                ("bin", bytes.fromhex("00a880990050")),
            ]:
                out = Path(tmp) / ("echo." + ext)
                subprocess.run(
                    [
                        sys.executable,
                        str(ROOT / "onyxasm.py"),
                        str(ROOT / "examples/echo.onyx"),
                        "-o",
                        str(out),
                    ],
                    check=True,
                )
                self.assertEqual(out.read_bytes(), expected)


if __name__ == "__main__":
    unittest.main()
