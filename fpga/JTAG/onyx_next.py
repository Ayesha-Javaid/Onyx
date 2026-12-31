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

def access(addr, value=None, reject=False):
    word = (1 << 43) | (addr << 32)
    if value is not None:
        word |= (1 << 42) | value
    scan(44, word)
    reply = scan(44, 0)
    expect(reply >> 32, 3 if reject else 2)
    return reply & 0xffffffff

from time import sleep
# Destructive bench test: replaces BOTH volatile programs and clears FIFOs.
RUN=0x200
def load(bank, words):
    for i,w in enumerate(words):
        access(bank+i,w)
        expect(access(bank+i),w)

def test():
    for _ in range(6):
        tick(1)
    tick(0)
    expect(scan(4,2),1)
    access(RUN,0)
    expect(access(0x201),0xf0)
    for high in (1,0):
        access(RUN,0)
        load(0,[0x8000+(high<<6),0xf000])
        access(RUN,1)
        expect(access(0x205)&0x10100,0x10000+(high<<8))
        expect((access(0x212)>>16)&3,1)
        print("PASS LD6", "ON" if high else "OFF")
        sleep(2)
    access(RUN,0)
    print("Checking 512 words...")
    for i in range(512):
        access(i,(i*40503+0x5a5a)&65535)
    for i in range(511,-1,-1):
        v=access(i)
        if v!=((i*40503+0x5a5a)&65535):
            raise ValueError("Memory mismatch at %x got %x"%(i,v))
    print("PASS 512 words across two banks")
    echo=[0xa800,0x9980,0x5000]
    load(0,echo)
    access(RUN,1)
    access(0,0xf000,True)
    access(0x211,None,True)
    load(256,echo)
    expect(access(RUN),1)
    access(RUN,3)
    for i in range(8):
        a=0x12340000+i
        b=0xabcd0000+i
        access(0x210,a)
        access(0x220,b)
        expect(access(0x221),b)
        expect(access(0x211),a)
    access(RUN,0)
    expect(access(0),echo[0])
    print("PASS protected write, empty RX and dual FIFO echoes")
    # P0 low, X=0x1c9c, delay 4096 clocks per iteration, toggle and repeat
    load(0,[0x8000,0x109c,0x121c,0x0fff,0x7003,0x8080,0x5001])
    access(RUN,1)
    last=None
    edges=0
    for _ in range(40):
        state=access(0x205)
        expect(state&0x10000,0x10000)
        level=(state>>8)&1
        if last is not None and last!=level:
            edges+=1
        last=level
        sleep(0.08)
    if edges<3:
        raise ValueError("Too few P0 transitions: %d"%edges)
    print("PASS autonomous blink, transitions",edges)
    print("DONE - Engine 0 left running")

try:
    test()
finally:
    for i in range(3):
        Pin(i,Pin.IN)
