# UART echo at 1 Mbaud

The Arty A7-100T returned **all 256 byte values in order** over its onboard USB serial connection. A separate Vivado Integrated Logic Analyzer (ILA) capture traced one byte, `0x55`, through both Onyx engines.

## How the echo works

```text
PC → USB serial → P1 → Engine 1 → RX1 FIFO
                                     ↓
                              FPGA test wrapper
                                     ↓
PC ← USB serial ← P0 ← Engine 0 ← TX0 FIFO
```

The FPGA wrapper loads two programs through the host bus at reset. Engine 1 waits for the falling edge of the start bit and samples the eight data bits near their centers. The wrapper polls status at `0x222`, reads the received byte at `0x221` and writes it to `0x210`. Engine 0 pulls the byte into its output shift register and sends it least significant bit first. The PC supplies payload bytes over the serial port.

At 60 MHz, one engine cycle takes about 16.67 ns. Each transmit bit occupies one instruction cycle plus 59 delay cycles, giving 60 cycles per bit or 1 µs. The link uses 8 data bits, no parity and one stop bit (8N1).

## Bench procedure

1. Connect the Arty by USB. No Pmod jumper is needed. The board routes RX to A9 and TX to D10, viewed from the FPGA.
2. In the UART bench project, build with `source arty100.tcl` in Vivado and program `Rainbow.bit` with its matching `Rainbow.ltx`.
3. Close Tera Term so the PowerShell test can open the serial port. From the bench directory, run the following command with the port assigned by Windows.

```powershell
powershell -ExecutionPolicy Bypass -File .\echo.ps1 -Port COM3
```

The script sent `0x00` through `0xFF` and compared each returned byte with the next expected value. It reported `PASS 256 bytes echoed on COM3`.

## Following one byte through the FPGA

Trigger on `core/pop1` and retain at least 600 pre-trigger samples. Sending `0x55` produces alternating bits that make each bit boundary visible.

| ILA sample | Observation |
| ---: | --- |
| 449 | Synchronized RX falls at the start of the incoming frame |
| 540–960 | Engine 1 samples eight bits at 60-cycle intervals |
| 1024 | RX1 FIFO read returns `0x55` |
| 1026 | TX0 FIFO accepts `0x55` |
| 1029 | P0 falls at the start of the echoed frame |
| 1569 | P0 rises for the stop bit |

Both streams decoded to `0x55`. The RX-to-TX FIFO transfer took **2 cycles** and transmission began **3 cycles** later. The two start edges were 580 cycles apart (9.667 µs at the configured 60 MHz). This measures latency inside the FPGA and excludes USB and Windows scheduling. The test covers valid 8N1 traffic. Framing errors and baud-rate tolerance remain uncharacterized.
