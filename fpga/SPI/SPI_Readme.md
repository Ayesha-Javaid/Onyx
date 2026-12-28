# SPI Mode 0 external loopback

Onyx transmitted and received **72 complete captured bytes with zero mismatches** across four clock settings on the Arty A7-100T. Removing the jumper produced a detectable error.

## Data path and wiring

Engine 0 runs a 25-word program. Engine 1 stays stopped. The FPGA test wrapper loads the program, writes a counter XOR `0x96` to TX0 and checks each RX0 result. The counter exercises all 256 byte values per sweep.

| Pmod pin | FPGA pin | Signal |
| --- | --- | --- |
| JB1 | E15 | P0 MOSI output |
| JB2 | E16 | P1 MISO input with weak pull-up |
| JB3 | D15 | P2 SCLK output |
| JB4 | C15 | P3 active-low chip select |

With power off, connect **JB1 to JB2**. Leave JB3 and JB4 open. Program the SPI bench image `OnyxSPI.bit` and its matching `OnyxSPI.ltx`. Set SW1 and SW0, then press and release RESET for each speed. LD6 indicates a completed 256-byte sweep without a recorded failure. LD7 latches an error until reset.

The program pulls a byte, asserts chip select and shifts out the least significant bit first. Each OUT instruction sets SCLK low through side-set. Each IN instruction raises SCLK and samples the synchronized input. The program then returns SCLK low, releases chip select and pushes the received byte to RX0.

## Results

| SW1 SW0 | SCLK | Cycles/bit | Complete frames | Cycles between TX writes | Payload Mbit/s |
| --- | ---: | ---: | ---: | ---: | ---: |
| 00 | 1 MHz | 60 | 6 | 578 | 0.830 |
| 01 | 2 MHz | 30 | 13 | 294 | 1.633 |
| 10 | 3 MHz | 20 | 20 | 198 | 2.424 |
| 11 | 5 MHz | 12 | 33 | 122 | 3.934 |

The captures showed eight rising edges per selected byte and 50% SCLK duty cycle at each setting. Rates use the configured 60 MHz ILA clock. Effective payload rate is `8 × 60 MHz / cycles between TX writes`, including firmware and wrapper overhead.

## How the captures were checked

Trigger on `core/tx0` with 512 pre-trigger samples. Export the 4,096-sample window as CSV. The bench decoder (`python spi_check.py spi_1MHz.csv`, for example) pairs each TX write with the following RX pop, decodes MOSI and synchronized MISO on rising SCLK edges, and compares both bytes with the FIFO values. Partial transactions at capture boundaries are excluded.

At 1 MHz the wrapper wrote `0x6B` at sample 512. Chip select went low at 515. The eight rising edges from 575 through 995 carried `1 1 0 1 0 1 1 0`, which decodes to `0x6B` LSB first. Chip select rose at 1055 and RX0 returned `0x6B` at 1088. The synchronized MISO trace followed MOSI by two engine cycles.

## Disconnected-wire test

With power off, remove the jumper and reprogram the board. At 2 MHz the TX FIFO and MOSI both showed `0xF9`. The weak pull-up held MISO high, so MISO and RX0 both decoded to `0xFF`. The checker rejected the mismatch. This verifies the external return path. An independent SPI peripheral would add its own response delay, which this loopback does not measure.
