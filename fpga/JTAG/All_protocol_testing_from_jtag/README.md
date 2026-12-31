# Onyx | One image, multiple protocols

Arty A7-100T (xc7a100tcsg324-1), Vivado, RP2040 Pico with MicroPython, two USB data cables, six jumpers. One FPGA build. The Pico loads each program into Onyx through the same custom TAP. Running the script replaces both volatile programs and clears queues. No external peripheral or ILA required.

## Setup

1. Power down before wiring. Keep GP0, GP1, GND, GP2, GP3 connected to JB1, JB2, JB5, JB3, JB4 respectively. Leave JB6 open. Remove earlier I2C breadboard connections.
2. Add one short jumper between JA1 and JA2, the two signals starting at the pin-one end of JA. Verify connector and numbering. Leave JA3 and JA4 open. Do not connect the two boards' power rails. Only use this jumper with the supplied programs and a known compatible FPGA startup image. Keep Pico pins as inputs until the FPGA is programmed.
3. Extract all files together. In a fresh Vivado Tcl console change to the extracted folder and run source build.tcl. Review timing.rpt and drc.rpt. Program OnyxAll.bit with the probes field empty. Keep the Arty powered across all tests.
4. Press and release RESET. In Thonny select the Pico interpreter, open run_all.py on the PC and press F5. Do not save as main.py. Wait through the firmware uploads. On failure save the traceback and last PASS line. Reset before retrying.
5. Success ends with PASS ALL and continuing LD6 blink. LD4 is ready, LD5 is the wrapper heartbeat, LD6 follows P0 and LD7 follows P0 enable. The rainbow animation operates independently.



Every protocol change happens through JTAG-loaded firmware. The Pico performs the programming, automated checking and sequencing.

These are loopback and inter-engine experiments. Independent external peripheral interoperability will be a subsequent validation step.

## Coverage

Quick is the default. Set FULL=True in run_all.py for a 512-word address sweep, 512 dual-engine stress rounds and all 256 byte values per protocol test. No rebuild required. Both modes check IR capture, firmware readback, LED states, running-bank protection, queue stalls and ordering, illegal FIFO accesses, event handshake, dual-engine echo and live firmware switching. A failed check stops the sequence.

| Firmware | Electrical path | Acceptance check |
|---|---|---|
| UART, nominal 1 Mbaud, 8N1 | JA1 TX to JA2 RX | Engine 1 returns each Engine 0 byte |
| SPI mode 0, LSB first, nominal 1/2/3/5 MHz | JA1 MOSI to JA2 MISO, JA3 SCLK, JA4 CS | Engine 0 receives the byte sent at each setting |
| I2C write to 0x50 | JA1 and JA2 shared SDA, JA3 SCL | Both ACK bits low and target received A0 plus payload |
| I2C read, baseline and stretch | Same, logical P4 can also pull JA3 low | Controller receives ACK and expected byte, target receives A1 and final NACK, marker matches mode |
| UART again, then blink | Same jumper | Restore UART after I2C, observe both P0 states |

The I2C target is an Onyx engine with a scripted response. JA uses FPGA weak pull-ups. The read test replaces one delay word via JTAG, independent of SW0. The P7 input marker toggles once per continuous target-only clock drive reaching 900 cycles (15 us at 60 MHz). The script compares marker parity before and after each transfer. This checks the internal drive request, not exact pad timing. Clock rates are nominal firmware settings. Use an independent analyzer for measured rates and electrical conformance. No SPI peripheral, USB or Ethernet interoperability is tested.

## Reproduction

Run python3 sim.py with Icarus Verilog and vvp on PATH. The simulator replaces the Pico GPIO transport with a serial TAP driver, ideal pull-ups and a JA1 to JA2 connection. It bypasses the MMCM, omits host sleep and shortens the blink loop. simlog.txt records the quick simulation only. The physical board run and Vivado timing checks remain to be performed.
