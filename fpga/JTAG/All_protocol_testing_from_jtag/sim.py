import subprocess
subprocess.run('iverilog -g2012 -DSIM -DONYX_GENERIC -s tb -o sim.out onyx_pkg.sv onyx_decoder.sv onyx_io.sv onyx_engine.sv onyx_dual.sv onyx_top.sv arty.sv tb.sv'.split(),check=True)
p=subprocess.Popen(['vvp','sim.out'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
def scan(n,w):
    print(n,hex(w)[2:],file=p.stdin,flush=True)
    return int(p.stdout.readline(),16)
def tick(*args):pass
s=open('run_all.py').read()
try:
    exec(s[s.index('def expect'):s.index('try:\n    main()')].replace('from time import sleep','sleep=lambda x:None').replace('0x109c,0x121c','0x1001,0x1200'))
    main()
finally:p.terminate()
