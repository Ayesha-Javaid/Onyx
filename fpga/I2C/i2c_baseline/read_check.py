"""Onyx read bench, 60 MHz ILA, Vivado CSV exported in probe order."""
import csv, sys

def check(ok,msg):
    if not ok: sys.exit("FAIL "+msg)

check(len(sys.argv)==3 and sys.argv[2] in ('base','stretch'),
      "usage: python read_check.py file.csv base|stretch")
with open(sys.argv[1],encoding='utf-8-sig',newline='') as f:
    reader=csv.reader(f)
    header,radix=next(reader),next(reader)
    rows=list(reader)
off=len(header)-16
check(all(len(r)==len(header) for r in rows),"incomplete CSV row")
check(off in (2,3) and all(int(r[0])==i==int(r[1]) for i,r in enumerate(rows)),
      "need one complete ILA window with 16 probes")
check(all(x.strip()=='HEX' for x in radix[off:]),"use HEX radix")
check('tx0' in header[off+9] and 'pop1' in header[off+13],"use original probe order")
def sig(i):
    return [int(r[off+i],16) if 'x' not in r[off+i].lower() else None for r in rows]
a,b,c,m,pc,_,t,k,h,tx,r0,r1,p0,p1,pre,w=map(sig,range(16))
starts=[i for i,x in enumerate(tx) if x]
count=0
for u,v in zip(starts, starts[1:]+[len(rows)]):
    ends=[i for i in range(u,v) if p1[i]]
    if not ends and v==len(rows): break
    check(len(ends)==1,"target FIFO pop")
    end=ends[0]
    rx=[i for i in range(u,end) if p0[i]]
    check(len(rx)==1,"controller FIFO pop")
    prep=[i for i in range(max(0,u-8),u) if pre[i]]
    check(len(prep)==1 and w[u]==0xa1,"target preload or read address")
    expected=w[prep[0]]
    edges=[i for i in range(u+1,end) if c[i] and c[i-1] and a[i]!=a[i-1]]
    check(len(edges)==2 and a[edges[0]]==0,"START/STOP")
    s,e=edges
    rise=[i for i in range(s,e) if c[i] and not c[i-1]]
    fall=[i for i in range(s,e) if not c[i] and c[i-1]]
    check(len(rise)==len(fall)==19 and fall[0]<rise[0],"18 clocks plus STOP setup")
    for n,i in enumerate(rise[:18]):
        owner=(1-a[i],0) if n<8 else (0,1-a[i])
        check(a[i]==b[i] and (m[i],t[i])==owner,f"SDA ownership at {i}")
    addr,data=[sum(a[rise[j+n]]<<(7-n) for n in range(8)) for j in (0,9)]
    check(addr==0xa1 and a[rise[8]]==0 and a[rise[17]]==1,"address ACK or final NACK")
    check(data==expected==r0[rx[0]] and r1[end]==0x143,"TX1 / wire / RX0 / RX1 mismatch")
    held=[i for i in range(s,e) if h[i] and not k[i]]
    check(all(fall[9]<=i<rise[9] and not c[i] for i in held),"unexpected stretch")
    if sys.argv[2]=='stretch':
        check(len(held)>1000 and len(set(pc[i] for i in held[10:]))==1,"missing hold or controller advanced")
    else: check(not held,"stretch in baseline")
    print(f"TX {u} START {s} A1 ACK {data:02X} NACK STOP {e} RX0 {rx[0]} RX1 {end}")
    print(f"First data SCL low {rise[9]-fall[9]} cycles, target alone held {len(held)} cycles ({len(held)/60:.3f} us)")
    count+=1
check(count,"no complete transaction")
print("PASS",count,"complete read(s)")
