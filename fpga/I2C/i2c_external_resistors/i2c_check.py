"""Onyx single-byte write checker. Python 3.8+, Vivado HEX probes, continuous 60 MHz ILA."""
import csv, sys, re
from statistics import mean

def check(condition, message):
    if not condition:
        sys.exit("FAIL: "+message)

with open(sys.argv[1], encoding="utf-8-sig", newline="") as f:
    reader=csv.reader(f)
    header=next(reader)
    radix=next(reader)
    rows=list(reader)
check(all(int(r[0])==i and int(r[1])==i for i,r in enumerate(rows)), "need one continuous capture")
def sig(name, bits=""):
    pattern=r".*/"+name+r"(?:_\d+)?"+re.escape(bits)
    idx=[i for i,h in enumerate(header) if re.fullmatch(pattern,h)]
    check(len(idx)==1, "missing or ambiguous "+name+bits)
    j=idx[0]
    check(radix[j].strip()=="HEX","export probes as HEX")
    return [int(r[j],16) for r in rows]

a,b,c=(sig("synced",f"[{i}:{i}]") for i in range(3))
m,t,k=(sig("gpio_oe",f"[{i}:{i}]") for i in range(3))
tx,pop=sig("tx0"),sig("pop1")
data,rx=sig("wdata","[23:16]"),sig("rx1","[15:0]")
starts=[i for i,x in enumerate(tx) if x]
passed=0
for u,v in zip(starts,starts[1:]+[len(rows)]):
    pops=[i for i in range(u,v) if pop[i]]
    if not pops and v==len(rows):
        print("Incomplete trailing TX",u,"excluded")
        break
    check(len(pops)==1,f"TX {u} needs exactly one target POP")
    p=pops[0]
    changes=[i for i in range(u+1,p) if c[i] and c[i-1] and a[i]!=a[i-1]]
    check(len(changes)==2 and a[changes[0]]==0,f"TX {u} START/STOP")
    s,e=changes
    rise=[i for i in range(s,e) if c[i]>c[i-1]]
    fall=[i for i in range(s,e) if c[i]<c[i-1]]
    check(len(rise)==len(fall)==19 and fall[0]<rise[0],"expected 18 clocks plus STOP setup")
    def byte(j):
        return int("".join(str(a[i]) for i in rise[j:j+8]),2)
    addr,val=byte(0),byte(9)
    print(f"TX {u}  START {s}  STOP {e}  POP {p}")
    print(f"Address byte {addr:02X}  payload {val:02X}  TX {data[u]:02X}  RX {rx[p]:04X}")
    for n,(i,j) in enumerate(zip(rise,fall[1:]),1):
        ack=n in (9,18)
        if ack:
            print(f"ACK {n} sample {i} SDA={a[i]} controller_OE={m[i]} target_OE={t[i]}")
        for q in range(i,j):
            check(a[q]==b[q]==a[i] and not k[i], f"bus mismatch at {q}")
            check((m[q],t[q],a[q])==(0,1,0) if ack else t[q]==0 and m[q]==1-a[q],f"drive or ACK error at {q}")
    check(addr==0xA0 and val==data[u] and rx[p]==(addr<<8|val),"address or payload mismatch")
    periods=[y-x for x,y in zip(rise[:17],rise[1:18])]
    print(f"SCL {60000/mean(periods):.3f} kHz, periods {min(periods)}..{max(periods)} cycles")
    print(f"START to STOP {(e-s)/60:.3f} us, simultaneous low drive {sum(m[q]&t[q] for q in range(s,e))} samples")
    passed+=1
check(passed,"no complete TX through POP")
print("PASS",passed,"complete write(s)")
