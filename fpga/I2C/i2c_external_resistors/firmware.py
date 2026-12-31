# Generate two Onyx programs. P0 controller SDA, P1 target SDA, P2 shared SCL.
D=599
lo,hi=0x8400,0x8440
waitlow,waithigh=0x6100,0x6500
m=[0x8040,hi,0xa800,D,0x8000,D] # release, pull, START
t=[0x8240,0x6480,0x6080] # release SDA, wait idle then low
for byte in range(2):
    for i in range(8):
        m += [lo,20,0x4100,D,hi,waithigh,D]
        t += [waitlow,waithigh,0x3300]
    m += [lo,20,0x8040,D,hi,waithigh,299,0x3100,299]
    t += [waitlow,0x8200,waithigh,waitlow,0x8240]
m += [lo,20,0x8000,D,hi,waithigh,D,0x8040,D,0x9800,0x5002]
t += [waithigh,0x6480,0x9800,0x5001]
assert max(len(m),len(t))<=256
with open('program.vh','w') as f:
    for i,a in enumerate((m,t)):
        for j,x in enumerate(a):
            print(f"9'd{256*i+j}: wdata=16'h{x:04x};", file=f)
    print("default: wdata=0;",file=f)
