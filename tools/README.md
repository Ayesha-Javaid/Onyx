# Onyx developer kit v0.1

One host API for a local software model and the Arty A7-100T with the OnyxAll design. OnyxLink sends commands to a MicroPython Pico over USB. PyOnyx handles the memory map, bank loading and FIFO traffic. OnyxSim models both programmable engines in Python. Copies of Assemnyx and Denyx are included so the kit runs independently of your other folders.

## 1. First run on Windows

Extract this folder into D:\onyx\Onyx\onyxkit. Use desktop Python 3.10 or newer. Keep the Pico unplugged for this section. The offline tests use only the standard library.

```powershell
cd D:\onyx\Onyx\onyxkit
python test_all.py
python test_all.py --full
```

Quick runs eight unit tests followed by a dual echo, event handshake and nine protocol sweeps using 00, 55, AA and FF. Full uses 00 through FF for each sweep. Look for PASS ALL 36 or PASS ALL 2304. A failing check stops the run. The full sweep may take several minutes.

| Firmware | What is checked |
|---|---|
| Dual echo | Two different 32-bit words per round, read in reverse engine order |
| Events | Request and acknowledgement return the original token and clear both flags |
| UART | Engine 0 transmits to engine 1, including another sweep after I²C |
| SPI | Engine 0 loopback with firmware delays for 1, 2, 3 and 5 MHz |
| I²C | Write ACKs, read data, address and NACK, target-only clock hold marker in stretch mode |

The eight offline unit tests exercise the USB framing with a mock transport, rejected replies, FIFO saturation and ordering, both memory windows, auto-push, lane faults, electrical contention and pulse measurement. The hardware sequence runs the firmware sweeps separately from these unit tests.

## 2. Inspect execution

```powershell
python onyxsim.py examples/uart_tx.onyx --bank1 examples/uart_rx.onyx --cfg 0xf2 --tx 0x55 --cycles 800 --trace uart.csv
```

Expect engine 1 to have RX ['0x55']. Open uart.csv in Excel. Each row records one engine after a rising edge. The fetch PC can be one word ahead of the instruction executing. Watch delay count down, the OSR shift right and the ISR fill. The simulator refuses to overwrite an existing trace. Pick a new filename for another run.

### Use the SDK

```python
from pyonyx import Onyx

with Onyx() as chip:
    chip.boot("examples/uart_tx.onyx", "examples/uart_rx.onyx", cfg=0xF2)
    chip.engine0.write(0x55)
    print(hex(chip.engine1.read()))
    print(chip.gpio())
    chip.stop()
```

Onyx() creates a fresh model. Onyx(port="COM7") connects to hardware. Replace COM7 with the Pico's actual port. boot stops both engines, clears events, sets ownership and side pins, writes and reads back the supplied words, then starts the requested banks. It leaves any unused memory tail unchanged. Stop the engine before load or dump. Inputs may be .onyx source, plain .hex, little-endian .bin or a list of words. Closing a connection leaves the current run mask unchanged.

| API | Behavior |
|---|---|
| chip.engine0.load(source) | Load and verify bank zero, return length |
| chip.engine1.dump(count) | Read count words from stopped bank one |
| engine.start(), engine.stop() | Change one run bit |
| engine.status() | PC, flags, halt, fault and queue readiness |
| engine.write(value), engine.read(timeout=3) | Write one 32-bit TX word or poll for an RX word |
| chip.run(mask), chip.stop() | Mask 1 runs engine 0, 2 runs engine 1, 3 runs both |
| chip.configure(cfg, side=0x32) | Set open-drain mask and ownership, then side pins, while stopped |
| chip.access(address, value=None) | Raw register access. Omit value for reads |
| chip.bus.advance(n) | Simulator only. Advance n clocks |

The simulator advances explicitly or in 64-clock chunks while waiting for RX. Host accesses are instantaneous and serialized. It models 16 opcode families, pipeline refill, counters, delays, flags, events, FIFO stalls, input synchronization and ideal Arty JA1–JA2 wiring. Set chip.bus.external to the desired four-bit input value for undriven JA pins. Use --no-jumper for isolated pins. Uninitialized model memory starts with HALT. Physical SRAM power-up contents can differ. The model does not predict analog rise times, metastability, simultaneous host/engine edge races or USB throughput.

## 3. Optional RTL cross-check

With Icarus Verilog and vvp on PATH, run python verify_rtl.py. The first check compares 12 state fields after every clock of one 128-cycle program. The second sends SDK requests through the bridge command parser and simulated JTAG TAP to the RTL using one byte per protocol case. The Python USB stream and physical Pico pin toggles are replaced by a scan adapter. The included RTL is based on Ayesha-Javaid/Onyx f821b36, fpga/JTAG/All_protocol_testing_from_jtag, with the updated reset wrapper. It is a simulation snapshot. The results files document the development runs. These checks do not establish equivalence for every program or state.

## 4. Connect real hardware when ready

Power down before wiring. Use separate USB data cables, common ground, 3.3 V logic and no connection between power rails. Remove earlier I²C breadboard connections. Use only the compatible OnyxAll design. Avoid any startup image that drives JA1 and JA2 against each other.

| Pico | Arty | Signal |
|---|---|---|
| GP0 | JB1 | TCK |
| GP1 | JB2 | TMS |
| GP2 | JB3 | TDI |
| GP3 | JB4 | TDO |
| GND | JB5 | Ground |

Leave JB6 open. For the supplied hardware regression use one short JA1 to JA2 jumper and leave JA3 and JA4 open. The bridge drives GP0–2. Do not use the Pico GPIO loopback jumpers. Program your compatible OnyxAll.bit in Vivado and press RESET before starting the bridge.

1. In Thonny choose MicroPython on the Pico. Open pico_bridge.py from the kit and save a copy on the Pico as pico_bridge.py. Back up any existing file of the same name first. Leave main.py unchanged. Do not press F5.
2. Close Thonny so it releases the serial port. The Pico must be at the idle MicroPython prompt. Install the PC dependency and identify the Pico USB port. The Arty UART port is a different device.
3. Use the real Pico port in place of COM7 below. start_bridge.py imports the saved module at the idle prompt. It runs until the Pico is reset or interrupted. Run it once after each Pico reboot.

```powershell
python -m pip install -r requirements.txt
python -m serial.tools.list_ports -v
python start_bridge.py --port COM7
python onyxlink.py --port COM7 connect
```

These checks reset the TAP, check IR capture and read registers. They do not write program memory. If the bridge is already running skip start_bridge.py. To exit, reconnect Thonny and press Stop or power down. If IR capture fails check the loaded image, ground, TDI and TDO. If a response times out, inspect the current state before retrying. The transport does not resend a potentially completed FIFO operation.

### Run the hardware regression

**These commands replace firmware in both volatile banks and clear the queues.** Use only the loopback wiring above. Keep both boards powered. Start with quick.

```powershell
python test_all.py --port COM7 --overwrite-banks
python test_all.py --port COM7 --overwrite-banks --full
```

A successful regression leaves both engines stopped. After a failure capture the traceback and issue the stop command or reset the Arty. The hardware path has not been bench-tested for this kit release.

### Load, inspect and run a single program

```powershell
python onyxlink.py --port COM7 stop
python onyxlink.py --port COM7 config 0xf0
python onyxlink.py --port COM7 load examples/echo.onyx --engine 0
python onyxlink.py --port COM7 dump saved.hex --engine 0 --count 3
python denyx.py saved.hex
python onyxlink.py --port COM7 run 1
python onyxlink.py --port COM7 write 0x1234ABCD --engine 0
python onyxlink.py --port COM7 read --engine 0
python onyxlink.py --port COM7 status
python onyxlink.py --port COM7 stop
```

Expect 0x1234ABCD. Dump creates a new HEX file and refuses overwrites. The serial protocol uses tagged ASCII lines, a HELLO and INIT exchange and a 44-bit request plus a dummy response scan per X command. Only one application should own the port. This is a development bridge for a trusted USB cable.
