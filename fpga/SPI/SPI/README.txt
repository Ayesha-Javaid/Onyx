Arty A7-100T only. Leave Pmods empty. Set SW0 to 0. Use a fresh directory.
Close any Vivado project and source arty100.tcl from that directory.
Program Onyx100.bit through Hardware Manager. Press and release RESET.
LD4 steady, LD5 blinking, LD6 pass, LD7 sticky error.
The startup JTAG sequencer checks SPI 0x96 internally, then reprograms both
engines for 1 Mbaud UART and reads the received text back through JTAG.
D10 mirrors the UART TX line to the onboard USB serial bridge.
From Windows PowerShell in this folder, substitute your actual COM number:
powershell -NoProfile -ExecutionPolicy Bypass -File .\monitor.ps1 -Port COM5
Or use a serial terminal at 1000000 baud 8N1 no flow control.
Set SW0 to 1 to break the internal loop. LD7 should light; USB text continues.
Return SW0 to 0 and reset. Pmod input signals and the MMCM are not modeled
in the internal loopback check. This does not test native USB signaling.
