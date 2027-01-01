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

# ASCII frames over MicroPython USB CDC. No automatic write retries.
def handle(line):
    fields=line.split()
    if len(fields)<2 or fields[0]!="OL1":return None
    prefix="OL1 "+fields[1]+" "
    try:
        if fields[2:]==["HELLO"]:return prefix+"PICO"
        if fields[2:]==["INIT"]:
            for _ in range(6):tick(1)
            tick(0)
            return prefix+("READY" if scan(4,2)==1 else "TAP_ERROR")
        if len(fields)!=4 or fields[2]!="X":return prefix+"BAD"
        word=int(fields[3],16)
        if not (1<<43)<=word<(1<<44):return prefix+"BAD"
        scan(44,word)
        return prefix+"R %x"%scan(44,0)
    except Exception:
        return prefix+"BAD"

def serve():
    try:
        while True:
            import sys
            line=sys.stdin.readline()
            if not line:break
            answer=handle(line)
            if answer:print(answer)
    finally:
        for i in range(3):Pin(i,Pin.IN)

if __name__=="__main__":serve()
