# TMS, TDI, optional expected TDO for each JTAG cycle
v=[(1,0,None)]*5+[(0,0,None)]
def scan(n,data,expected=None):
    v.extend([(1,0,None)]*(1+(n==4))+[(0,0,None)]*2)
    for i in range(n):
        v.append((int(i==n-1),data>>i&1,None if expected is None else expected>>i&1))
    v.extend([(1,0,None),(0,0,None)])
scan(4,2,1)
def bus(a,d,write=True):
    scan(44,(1<<43)|(write<<42)|(a<<32)|(d if write else 0))
    if not write: scan(44,0,(1<<33)|d)
# SPI mode 0. Send 96 LSB first and capture its echo.
for i,x in enumerate([0x1896,0x1408,0x150d,0x8605]+[0x4045,0x3285]*8+[0x8405,0x8640,0x2280,0x9800,0xf000]): bus(i,x)
bus(0x200,1)
bus(0x211,0x96,False)
bus(0x200,0)
uart_start=len(v)
bus(0x201,0xf2)
for i,x in enumerate([0x807b,0xa800,0x803b]+[0x403b]*8+[0x807b,0x5001]): bus(i,x)
for i,x in enumerate([0x6c80,0x58]+[0x323b]*8+[0x2280,0x9800,0x5000]): bus(256+i,x)
bus(0x200,3)
loop=len(v)
for x in b"ONYX\r\n":
    bus(0x210,x)
    bus(0x221,x,False)
with open('demo_rom.svh','w') as f:
    assert len(v)<=4096
    print('localparam integer UART_START = %d;'%uart_start,file=f)
    print('localparam integer AGAIN = %d, LAST = %d;'%(loop,len(v)-1),file=f)
    print("always @* begin\n  case (idx)",file=f)
    for i,(m,d,e) in enumerate(v):
        if m or d or e!=None: print("    %d: vector = 4'b%d%d%d%d;"%(i,m,d,e!=None,e or 0),file=f)
    print("    default: vector = 0;\n  endcase\nend",file=f)
