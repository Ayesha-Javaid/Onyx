"""Start a previously saved pico_bridge.py on an idle MicroPython Pico."""
import argparse
import time
import serial
from transport import Link

p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--port',required=True)
a=p.parse_args()
with serial.Serial(a.port,115200,timeout=.2,write_timeout=2) as s:
    s.reset_input_buffer()
    s.write(b'\r')
    deadline=time.monotonic()+3
    data=b''
    while time.monotonic()<deadline:
        data+=s.read(128)
        if data.endswith(b'>>> '):break
    else:raise SystemExit('No idle MicroPython prompt. If bridge is already running use onyxlink.py connect.')
    s.write(b'import pico_bridge; pico_bridge.serve()\r')
    time.sleep(.5)
    s.reset_input_buffer()
    link=Link(a.port,s)
    print('PASS bridge, IR capture and run register',link.access(512))
