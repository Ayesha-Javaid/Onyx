# Run on a Pico with MicroPython via Thonny. Reset the Arty before each test.
from machine import Pin
from time import sleep_us
do = Pin(3, Pin.IN, Pin.PULL_DOWN)
ms = Pin(1, Pin.OUT, value=1)
di = Pin(2, Pin.OUT, value=0)
ck = Pin(0, Pin.OUT, value=0)

def tick(m, d=0):
    ms.value(m)
    di.value(d)
    sleep_us(10)
    bit = do.value()
    ck.value(1)
    sleep_us(10)
    ck.value(0)
    sleep_us(10)
    return bit

def scan(n, word):
    tick(1)
    if n == 4:
        tick(1)
    tick(0)
    tick(0)
    out = 0
    for i in range(n):
        out |= tick(int(i == n-1), (word >> i) & 1) << i
    tick(1)
    tick(0)
    return out

def expect(got, target):
    if got != target:
        raise ValueError("Got %x expected %x" % (got, target))

def access(addr, value=None):
    word = (1 << 43) | (addr << 32)
    if value is not None:
        word |= (1 << 42) | value
    scan(44, word)
    reply = scan(44, 0)
    expect(reply >> 32, 2)
    return reply & 0xffffffff

def test():
    for _ in range(6):
        tick(1)
    tick(0)
    expect(scan(4, 2), 1)
    print("PASS IR capture 01")
    expect(access(0x200), 0)
    expect(access(0x201), 0xf0)
    expect(access(0x202), 0x32)
    print("PASS reset registers 00 F0 32")
    # PULL OSR, PUSH OSR, PIN P0 high, HALT
    for i, word in enumerate((0xa800, 0x9980, 0x8040, 0xf000)):
        access(i, word)
        expect(access(i), word)
    print("PASS firmware readback")
    access(0x200, 1)
    access(0x210, 0x1234abcd)
    expect((access(0x212) >> 16) & 11, 9)
    expect(access(0x211), 0x1234abcd)
    expect(access(0x205) & 0x10100, 0x10100)
    print("PASS FIFO echo 1234ABCD and P0 high")

try:
    test()
finally:
    for i in range(3):
        Pin(i, Pin.IN)
