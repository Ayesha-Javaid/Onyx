# Onyx | Physical JTAG programming with an RP2040

A Raspberry Pi Pico programmed both Onyx instruction banks over five wires on an Arty A7-100T. With the FPGA configuration unchanged, Engine 0 drove LD6 high, drove it low and then blinked it autonomously.

## Objective

Verify the custom TAP, memory-mapped host interface, firmware replacement and independent FIFO paths. Separate FPGA configuration from processor programming.

## Hardware setup

The Arty runs PicoTap.bit with a 60 MHz system clock. The Pico runs MicroPython at a reported 125 MHz CPU clock. TCK is software-generated and its frequency was not measured.

| Pico physical pin | Function | Arty Pmod | Direction |
|---|---|---|---|
| 1 / GP0 | TCK | JB1 | Pico to Arty |
| 2 / GP1 | TMS | JB2 | Pico to Arty |
| 3 / GND | Ground | JB5 | Common |
| 4 / GP2 | TDI | JB3 | Pico to Arty |
| 5 / GP3 | TDO | JB4 | Arty to Pico |

Power off before rewiring. Remove all earlier loopback wires and pull-ups. Use separate USB supplies and a common ground. Leave JB6 and supply rails disconnected. Keep the Pico outputs inactive until PicoTap.bit is programmed.

## Architecture

    Vivado -> onboard USB JTAG -> Artix-7 FPGA configuration
    Thonny -> Pico GPIO -> Onyx TAP -> host bus -> instruction RAM and FIFOs

The Pico resets the TAP, checks the four-bit IR capture and selects instruction 2. It shifts a 44-bit request least significant bit first. Bits 43 and 42 select valid and write, bits 41 through 32 select the word address and bits 31 through 0 carry data. A second scan with valid clear collects the response. Response bits 33 and 32 indicate valid and error.


Disconnect the old I2C wiring and remove pull-up resistors with power off.
Use five separate rows. Pico physical pins 1,2,3,4,5 (GP0, GP1, GND, GP2, GP3)
go to JB1, JB2, JB5, JB3, JB4 respectively. Check the square pin 1 marker.
JB5 is ground. Leave JB6 (3.3 V) disconnected. Power both via USB.
Use a blank MicroPython Pico with no auto-running GPIO script. Keep Pico
outputs inactive until the FPGA has been programmed. Do not use the SPI bitstream.

In a new Vivado Tcl Console, cd to the extracted directory and source build.tcl.
Check timing.rpt and drc.rpt. This is a slow asynchronous bench using a 60 MHz
sampling clock. External GPIO timing is not fully constrained. Program PicoTap.bit
via Hardware Manager with the probes file empty. No ILA in this build.
Press and release red RESET (not PROG), wait for LD4 and blinking LD5.
Run pico_test.py from the PC in Thonny with Pico interpreter. Do not save as main.py.
The script expects reset defaults and overwrites engine 0 words 0..3 in volatile RAM.
On pass LD6 and LD7 light (P0 and output enable). Reset before repeating.
IR failure: check ground, headers, GP numbering and TDO direction. Reset-register
failure: confirm correct image and RESET. Power down before changing any wire.
Optional Linux simulation with Icarus on PATH: python3 simulate.py
The shim accelerates each waiting interval to 20 system clocks and omits MMCM.


| Word address | Function |
|---|---|
| 0x000–0x0FF and 0x100–0x1FF | Engine 0 and 1 programs, 256 x 16 bits each |
| 0x200 | Run mask, 0 stops both, 1 runs Engine 0, 2 runs Engine 1, 3 runs both |
| 0x201 and 0x202 | Pin ownership/open drain and side-set selection |
| 0x203 and 0x205 | Shared events and GPIO snapshot |
| 0x210–0x212 and 0x220–0x222 | TX write, RX pop and status for each engine |

## Firmware and procedure

Run each script separately from the PC in Thonny using the Pico interpreter. These tests overwrite volatile instruction memory. Stopping an engine clears its FIFO pointers. Save any firmware you need before testing.

1. For a fresh build, source build.tcl from the bench folder in Vivado. Check timing and DRC. Program PicoTap.bit with no probe file. Reuse this image across tests.
2. Press and release Arty RESET. Run pico_test.py. The host loads A800 9980 8040 F000 into Engine 0. PULL takes a TX word into OSR, PUSH copies it to RX, PIN asserts P0 and HALT retains the output.
3. Reset the Arty and run onyx_next.py. It stops the selected engine before replacing its program. It writes distinct values across both banks before reading in reverse order. It also checks that Engine 1 can be loaded while Engine 0 runs.
4. Observe LD4 ready, LD5 heartbeat, LD6 P0 and LD7 P0 output enable. Save the Thonny transcript.

| Program | Hexadecimal words | Effect |
|---|---|---|
| High | 8040 F000 | Enable P0 high and halt |
| Low | 8000 F000 | Enable P0 low and halt |
| Echo | A800 9980 5000 | Pull, push and jump back |
| Blink | 8000 109C 121C 0FFF 7003 8080 5001 | Start low, load X with 7324, delay and loop, toggle, repeat |

## Results observed on hardware

| Check | Observation |
|---|---|
| Preliminary Pico loopback | Zero errors over 4,000 samples in four directions |
| TAP and host defaults | IR 01, control 00, ownership F0, side-set 32 |
| First firmware | Four words read back, 0x1234ABCD echoed, LD6 and LD7 lit |
| Replacement | LD6 high then low without FPGA reconfiguration |
| Memory | All 512 words matched the address-dependent pattern |
| Error handling | Running-bank write and empty RX read rejected |
| Dual echo | Eight distinct words per engine, 16 correct returns |
| Autonomous loop | Seven sampled P0 transitions, LD6 continued blinking |

## Findings

- The same FPGA image executed three different LED programs. The Pico changed instructions through the host interface while the selected engine was stopped.
- LD5 is driven by a hardware counter. LD6 follows firmware. The blink loop spends 7,324 x 4,096 clocks in delay instructions per half-cycle plus loop and branch overhead. This predicts roughly 1 Hz at 60 MHz. The sampled transition count confirms activity only.
- Access protection preserved the tested word after a rejected write. The two echo paths returned distinct payloads without cross-mixing in the observed transfers.

## Backpressure, synchronization and stress | Hardware PASS
Reset the Arty once and run onyx_stress.py using the same wiring and bitstream. Let it finish without pressing reset. Both engines stop on success. LD4 remains lit, LD5 blinks, LD6 and LD7 are off. If interrupted, reset the Arty before repeating.
1. Backpressure on both engines. For each engine, fill RX with four echoes. A fifth word stalls at PUSH in OSR. Four additional words fill TX. Require rejection of a tenth write, restored TX space after the first pop, nine ordered results and rejection of an extra pop.
2. Shared events. Engine 0 blocks on PULL and Engine 1 waits for event 0. A host token releases Engine 0 to set event 0. Engine 1 consumes it, sets event 1 and drives P4. Engine 0 consumes the acknowledgement and echoes 0xCAFEF00D. Check both halt flags, P4 latch and enable via the GPIO register, and an empty event mask. The bench exposes only P0 on LEDs.
3. Traffic stress. Run 512 rounds of two writes and two reads with complementary 32-bit patterns. Check 1,024 echoes from 2,048 payload accesses, excluding configuration and status transactions. Progress prints every 64 rounds.
The RTL simulation passed both FIFO tests, the event handshake and a shortened four-round traffic check. The physical Arty A7-100T and Pico test completed all 512 rounds. Each engine returned 512 correct 32-bit words. Across both engines the host wrote 4,096 bytes and read 4,096 bytes back with zero observed mismatches. Both engines stopped at the end.
Hardware findings
Both engines preserved word order under backpressure. After the host freed one RX slot, the blocked PUSH completed and TX space became available again. Each engine rejected an extra write while full and an extra read while empty. The event handshake returned the expected token and left both event bits clear. These checks establish correct behavior for the tested sequences. The script did not measure JTAG throughput or maximum clock speed.

## Limitations and future work

This bench uses inferred FPGA RAM. The address sweep covers one pattern per location. ASIC SRAM timing, maximum TCK, long-duration reliability, simultaneous event collisions and external protocol interoperability require additional experiments.

RESULTS:
- Successfully established physical JTAG communication between a Raspberry Pi Pico (RP2040) acting as an external JTAG controller and the Onyx custom TAP controller implemented on an Arty A7-100T FPGA.
- Verified the JTAG instruction register capture pattern (0x1), confirming correct instruction scanning and TAP state transitions exercised by the test.
- Verified the default configuration of Onyx through memory-mapped register readback.

| Register | Address | Expected | Observed |
|---|---|---|---|
| Engine control | `0x200` | `0x00` | `0x00` |
| GPIO ownership and open-drain configuration | `0x201` | `0xF0` | `0xF0` |
| Side-set configuration | `0x202` | `0x32` | `0x32` |
- Successfully programmed and read back a four-instruction firmware sequence through the custom 44-bit JTAG data register.
- Verified end-to-end data integrity by injecting a 32-bit test pattern (0x1234ABCD) into the TX FIFO and retrieving the identical value from the RX FIFO following processor execution.
- Confirmed firmware-controlled GPIO operation through physical LED indicators representing the GPIO output value and output enable.
- Demonstrated that Onyx firmware can be loaded externally without repeating FPGA synthesis, implementation or bitstream generation.


| Parameter | Result |
|---|---|
| FPGA platform                   | Digilent Arty A7-100T |     
| External JTAG controller        | Raspberry Pi Pico RP2040 |
| Onyx system clock               | 60 MHz |
| Pico processor clock            | 125 MHz |
| JTAG instruction register width | 4 bits |
| JTAG data register width        | 44 bits |
| Firmware instruction width      | 16 bits |
| Instructions programmed         | 4 |
| Transmitted data                | `0x1234ABCD` |
| Received data                   | `0x1234ABCD` |
| Data mismatches                 | 0 |
| Overall result                  | **PASS** |

