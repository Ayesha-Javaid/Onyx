import unittest
from pyonyx import Onyx
from transport import Link
from verify_rtl import VirtualUSB
from onyxasm import assemble
from denyx import disassemble


class Tests(unittest.TestCase):
    def test_bridge(self):
        frames = []

        def scan(n, w):
            frames.append((n, w))
            return 1 if n == 4 else (2 << 32) | 0xCAFEBABE

        link = Link(None, VirtualUSB(scan))
        self.assertEqual(link.access(0x210, 0xFFFFFFFF), 0xCAFEBABE)
        self.assertEqual(
            frames, [(4, 2), (44, (3 << 42) | (0x210 << 32) | 0xFFFFFFFF), (44, 0)]
        )
        link.access(0x211)
        self.assertEqual(frames[-2], (44, (1 << 43) | (0x211 << 32)))
        with self.assertRaises(ValueError):
            link.access(1024)

    def test_invalid_reply(self):
        for code in (0, 3):
            link = Link(None, VirtualUSB(lambda n, w: 1 if n == 4 else code << 32))
            with self.assertRaises((OSError, RuntimeError)):
                link.access(0)
        with self.assertRaises(RuntimeError):
            Link(None, VirtualUSB(lambda n, w: 0))

    def test_fifo(self):
        c = Onyx()
        e = c.engine0
        c.boot(assemble("loop: PULL OSR\nPUSH OSR\nJMP loop"))
        for i in range(9):
            e.write(i)
            c.bus.advance(10)
        with self.assertRaises(RuntimeError):
            e.write(9)
        self.assertEqual([e.read() for i in range(9)], list(range(9)))
        with self.assertRaises(RuntimeError):
            c.access(0x211)

    def test_memory(self):
        c = Onyx()
        for e in c.engines:
            words = [i for i in range(256)]
            e.load(words)
            self.assertEqual(e.dump(), words)
            e.start()
            with self.assertRaises(RuntimeError):
                e.dump()
            with self.assertRaises(RuntimeError):
                e.load(words)
            with self.assertRaises(RuntimeError):
                c.configure()
            e.stop()
        self.assertEqual(assemble(disassemble(c.engine1.dump())), words)

    def test_streaming(self):
        c = Onyx()
        c.boot(assemble("SET IN_WIDTH, 8\nSET PUSH_BITS, 8\nIN P0, LEFT\nHALT"))
        self.assertEqual(c.engine0.read(), 15)

    def test_fault(self):
        c = Onyx()
        c.boot(assemble("SET OUT_WIDTH, 4\nOUT P6"))
        c.bus.advance(4)
        self.assertTrue(c.engine0.status()["fault"])
        with self.assertRaises(ValueError):
            c.boot([65535])

    def test_contention(self):
        c = Onyx()
        c.boot(assemble("SET PINS, 1\nSET OE, 3\nHALT"))
        with self.assertRaises(RuntimeError):
            c.bus.advance(5)

    def test_pulse(self):
        c = Onyx()
        c.boot(assemble("MEASURE P0, LOW, X\nHALT"))
        c.bus.advance(4)
        c.bus.external = 12
        c.bus.advance(11)
        c.bus.external = 15
        c.bus.advance(4)
        self.assertEqual(c.bus.eng[0].x, 11)
