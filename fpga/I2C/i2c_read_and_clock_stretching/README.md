# Onyx single-byte I²C read and clock stretching

Use the Arty A7-100T and the same passive breadboard as the external write test.
With power off, check JB1 and JB2 share SDA, with 10 kΩ to JB6 (3.3 V).
JB3 is SCL, with 4.7 kΩ to JB6. No other devices. Never connect either signal directly to power.
Internal pull-ups are disabled. Use only the matching image for this wiring.

## Vivado on Windows

Extract all files to a new directory. Close the current Vivado project. In Tcl run

    cd D:/onyx/fpga/i2c_read
    set skip_ila 0
    source arty100.tcl

Inspect timing.rpt and drc.rpt. Set SW0 off. Program OnyxRead.bit with OnyxRead.ltx from this directory.
LD4 indicates firmware loaded, LD5 heartbeat, LD6 a sweep passed, LD7 latched failure.
RGB effects run independently. Capture after LD6 lights. If LD7 lights, check the wiring with power off.
The firmware stops issuing new requests on error, so stop a waiting ILA trigger before resetting.

In Hardware Manager run

    source D:/onyx/fpga/i2c_read/capture.tcl
    onyx_capture base

Turn SW0 on and press and release RESET (not PROG). Wait for LD6. Then run

    onyx_capture stretch

The helper replaces read_base.csv or read_stretch.csv in this directory. For manual capture use tx0 high,
trigger position 512, depth 32768, original probe order, HEX radix. Run from PowerShell in the same folder

    python read_check.py read_base.csv base
    python read_check.py read_stretch.csv stretch

## What to look for

Engine 1 gets a payload through TX1 before Engine 0 gets 0xA1 through TX0.
Engine 0 transmits 0x50 with R/W=1 and samples the target ACK followed by eight data bits.
Engine 1 transmits MSB first. The controller ends the read by leaving SDA released for NACK,
then generates STOP. RX0 low nine bits contain ACK=0 and data. RX1 low nine bits contain
0xA1 followed by NACK=1 (0x143). The wrapper checks both for 0x00 through 0xFF and repeats.
The scripted target accepts the known sequence. No address filtering, repeated START or multi-byte reads.

The wrapper maps the controller's P2 and target's P3 open-drain enables to one physical pad, JB3.
Both engines read the synchronized JB3 voltage through P2. There is no independent second SCL pad.
SW0 selects the delay word loaded at reset. Engine 1 holds P3 low during setup of the first data bit.
Its 1800-cycle delay overlaps the controller's normal low time. Compare the extra low duration with
the number of samples where P3 alone requests low. The controller fetch PC should remain stable during WAIT.
Physical RC delays may change the measurements. The checker assumes a 60 MHz ILA clock.

ILA probes 0–15 in order

    SDA0 SDA1 SCL OE0 PC0 PC1 OE1 OE2 OE3 TX0 RX0[8:0] RX1[8:0] POP0 POP1 TX1 WDATA[31:24]

## Simulation

Run bash sim.sh with Icarus Verilog and Python 3. The testbench uses ideal pull-ups and a 60 MHz clock,
checks both sweeps and disconnects SDA for a negative test. Generated CSVs contain simulated data only.
The included program.vh can be regenerated with python firmware.py. Keep these FPGA bench files separate
from the ASIC source tree. No Vivado implementation or hardware measurements are included.
