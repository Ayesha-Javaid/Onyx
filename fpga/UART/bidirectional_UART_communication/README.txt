ONYX / RAINBOW   Arty A7-100T
Extract in a fresh short path. In Vivado close any existing project.
cd C:/OnyxRainbow
source arty100.tcl
Program Rainbow.bit and select Rainbow.ltx as the probes file.
If ILA generation fails, extract another fresh copy and set skip_ila 1
before sourcing arty100.tcl for echo and RGB only. Set skip_ila 0 to restore.

Use only the USB data cable. No jumper, Pmods or switches needed.
LD0..3 show four phases of a 3.36 second hue sweep, max duty 63/256.
LD4 boot complete, LD5 heartbeat, LD6 echo queued for TX (100 ms flash),
LD7 sticky host or RX engine error. RESET restarts both engines.
UART 1000000 8N1, flow control none. Disable Tera Term local echo.
No automatic greeting. Type U or HELLO AYESHA.
For binary testing close Tera Term and run in PowerShell:
powershell -File .\echo.ps1 -Port COM3

Vivado Hardware Manager: select onyx_ila, trigger position 512,
trigger probe0 falling edge, arm then type uppercase U (0x55).
4096 samples at 60 MHz cover 68.27 us. Each bit is 60 clocks.
Probe numbers in order:
0 synchronized RX (A9, P1)
1 TX data (P0 to D10 when enabled)
2 RX fetch address  3 TX fetch address
4 RX instruction    5 TX instruction
6 RX ISR           7 TX OSR
8 host pops RX1    9 host writes TX0
10 RX FIFO head (valid at probe8)  11 host write byte (sample at probe9)
PC is the fetch address. Synchronous RAM returns data one clock later.
A high probe8 or probe9 is a convenient alternative trigger.
Boot controller uses the dual-engine host bus directly, polling 222 hex,
reading 221 and writing 210. This experiment bypasses the Onyx JTAG TAP.
Debug ports added to this local dual wrapper only. Keep separate from ASIC.
The FTDI USB serial connection is independent of Vivado hardware debug.
bash sim.sh runs an Icarus test with a 60 MHz clock, no MMCM or ILA.
