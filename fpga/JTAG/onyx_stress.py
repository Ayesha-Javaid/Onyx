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

ROUNDS=512
EV=0x203
ECHO=(0xa800,0x9980,0x5000)
def check(label,got,want):
    if got!=want:
        raise ValueError("%s got %x expected %x"%(label,got,want))

def stop():
    access(RUN,0)
    access(EV,255)
    expect(access(EV),0)

def fifo(n):
    stop()
    tx=0x210+16*n
    rx=tx+1
    st=tx+2
    load(n*256,ECHO)
    access(RUN,1<<n)
    # Empty TX, RX invalid, no fault or halt. PC points past PULL.
    check("initial PULL",access(st)&0xf10ff,0x41001)
    words=[0xabcdef00+16*n+i for i in range(9)]
    for w in words[:4]:
        access(tx,w)
    check("RX full",access(st)&0xf2000,0xc2000)
    access(tx,words[4])
    check("blocked PUSH",access(st)&0xf30ff,0xc3002)
    for w in words[5:]:
        access(tx,w)
    check("TX full",access(st)&0xf30ff,0x82002)
    access(tx,0xdeadbeef,True)
    for i,w in enumerate(words):
        check("FIFO %d item %d"%(n,i),access(rx),w)
        if i==0:
            check("TX space restored",access(st)&0xf2000,0xc2000)
    access(rx,None,True)
    check("empty again",access(st)&0xf10ff,0x41001)
    print("PASS FIFO",n,"9 ordered words, overflow and underflow rejected")

def events():
    stop()
    # Engine 0 waits for a host token, sets bit 0, consumes bit 1, echoes.
    load(0,(0xa800,0xb000,0xbc80,0x9980,0xf000))
    # Engine 1 consumes bit 0, sets bit 1, drives P4 and halts.
    load(256,(0xbc00,0xb080,0x8840,0xf000))
    access(RUN,3)
    for st in (0x212,0x222):
        check("waiting",access(st)&0xb00ff,1)
    expect(access(EV),0)
    expect(access(0x205)&0x101000,0)
    access(0x210,0xcafef00d)
    check("ack echoed",access(0x211),0xcafef00d)
    for st in (0x212,0x222):
        check("halted",access(st)&0x30000,0x10000)
    expect(access(EV),0)
    expect(access(0x205)&0x101000,0x101000)
    print("PASS event 0 request and event 1 acknowledgement")

def stress():
    stop()
    load(0,ECHO)
    load(256,ECHO)
    access(RUN,3)
    for i in range(ROUNDS):
        w=(0x13579bdf+i*0x9e3779b1)&0xffffffff
        access(0x210,w)
        access(0x220,w^0xffffffff)
        check("RX1 round %d"%i,access(0x221),w^0xffffffff)
        check("RX0 round %d"%i,access(0x211),w)
        if (i+1)%64==0:
            print(i+1,"of",ROUNDS)
    for st in (0x212,0x222):
        check("final status",access(st)&0xf10ff,0x41001)
    print("PASS stress",4*ROUNDS,"payload accesses,",2*ROUNDS,"echoes")

try:
    for _ in range(6):
        tick(1)
    tick(0)
    expect(scan(4,2),1)
    expect(access(0x201),0xf0)
    fifo(0)
    fifo(1)
    events()
    stress()
    stop()
    print("DONE both engines stopped")
finally:
    for i in range(3):
        Pin(i,Pin.IN)
