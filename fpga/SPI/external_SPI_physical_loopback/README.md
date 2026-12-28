# Onyx SPI loopback · Arty A7-100T

With power off connect JB pin 1 (MOSI E15) to JB pin 2 (MISO E16). These are neighboring signal positions on the pin 1 row. Verify the silkscreen. Leave everything else on JB disconnected. JB3 (D15) is SCLK and JB4 (C15) is active-low CS. Avoid supply and ground. This image drives JB1/3/4. Use only this image with the jumper installed.

Extract to a new folder and close the previous project. From Vivado Tcl run
    cd D:/onyx/OnyxSPI
    set skip_ila 0
    source arty100.tcl

Check timing.rpt and drc.rpt. Program OnyxSPI.bit with OnyxSPI.ltx. No COM port or UART terminal is involved. If debugging without ILA, set skip_ila 1 in a separate fresh build directory and program the bitstream alone.

Select SW1 SW0 then press and release RESET. 00 = 1 MHz, 01 = 2 MHz, 10 = 3 MHz, 11 = 5 MHz. LD4 indicates firmware loaded, LD5 heartbeat, LD6 all 256 matched, LD7 sticky error until reset. Test a missing jumper by powering down, disconnecting it and reprogramming. JB2 has a weak pull-up. The rainbow continues on failure.

Engine 0 runs a 25-word SPI mode 0 program. The FPGA host loads it directly, feeds TX0 with counter XOR 0x96, polls RX0 and compares each byte. Engine 1 remains stopped. The program repeats after JMP 2. A low phase OUT and high phase IN use side-set P2. The extra delay on each is half-period minus one. MISO passes through a two-stage synchronizer so the physical signal must settle before the sample instruction. A loopback does not validate external slave timing.

ILA at 60 MHz, depth 4096, trigger position 512. Trigger on probe9 (tx0) == 1. Read probe11 at that event and probe10 when probe8 (pop0) is high. Use hex for buses.
0 synchronized MISO, 1 MOSI, 2 SCLK, 3 CS_n, 4 PC0, 5 instruction0, 6 ISR0, 7 OSR0, 8 pop0, 9 tx0, 10 RX0 low byte, 11 host write low byte.
Expect eight rises under CS low. LSB first. First byte after reset is 96 hex, but a free-running capture can catch any byte. SCLK periods are 60, 30, 20 or 12 samples. Pressing RESET can stop the MMCM and ILA temporarily. Arm after reset.
Run bash sim.sh with Icarus Verilog. Simulation supplies the internal clock and uses a 3 ns loopback delay. Keep this folder separate from ASIC sources.
