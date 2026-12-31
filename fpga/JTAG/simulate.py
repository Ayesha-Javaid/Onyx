import subprocess,sys,time,types,runpy
subprocess.run('iverilog -g2012 -DSIM -DONYX_GENERIC -s bench -o bench.out onyx_pkg.sv onyx_decoder.sv onyx_io.sv onyx_engine.sv onyx_dual.sv onyx_top.sv arty.sv bench.sv'.split(),check=True)
p=subprocess.Popen(['vvp','bench.out'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
class Pin:
    IN,OUT,PULL_DOWN=range(3)
    values=[0,1,0,0]
    def __init__(self,i,mode,pull=None,value=None):
        self.i=i
        if value!=None:self.values[i]=value
    def value(self,x=None):
        if x is not None:self.values[self.i]=x
        return self.values[self.i]
def advance(us):
    print(sum(x<<i for i,x in enumerate(Pin.values[:3])),file=p.stdin,flush=True)
    Pin.values[3]=int(p.stdout.readline())
time.sleep_us=advance
sys.modules['machine']=types.SimpleNamespace(Pin=Pin)
try:runpy.run_path('pico_test.py')
finally:p.terminate()
