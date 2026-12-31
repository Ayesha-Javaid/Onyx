# Onyx single-byte read. All pin HIGH instructions below mean release.
D=599
lo,hi=0x8400,0x8440
low,high=0x6100,0x6500
m=[0x8040,hi,0xa800,D,0x8000,D]
t=[0x8240,0x8640,0xa800,0x6480,0x6080]
for i in range(8):
    m += [lo,20,0x4100,D,hi,high,D]
    t += [low,high,0x3300]
# Address ACK. Target then holds SCL low during first data bit setup.
m += [lo,20,0x8040,D,hi,high,299,0x3100,299]
t += [low,0x8200,high,low,0x8600,0x4300]
stretch=len(t)
t += [0,0x8640,high]
for i in range(8):
    m += [lo,20,D,hi,high,299,0x3100,299]
    if i: t += [low,0x4300,high]
# Controller leaves SDA released for final NACK, then STOP.
m += [lo,20,D,hi,high,D,lo,20,0x8000,D,hi,high,D,0x8040,D,0x9800,0x5002]
t += [low,0x8240,high,0x3300,low,high,0x6480,0x9800,0x5002]
assert max(len(m),len(t))<=256
with open('program.vh','w') as f:
    for i,a in enumerate((m,t)):
        for j,x in enumerate(a):
            code="stretch_en ? 16'd1799 : 16'd0" if i and j==stretch else f"16'h{x:04x}"
            print(f"9'd{256*i+j}: wdata={code};", file=f)
    print("default: wdata=0;",file=f)
