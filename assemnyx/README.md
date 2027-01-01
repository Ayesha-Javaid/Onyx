# Assemnyx - The Onyx assembler • v0.1.1

A two-pass Python assembler for the Onyx dual-engine design in Ayesha-Javaid/Onyx, commit f821b36, fpga/JTAG/All_protocol_testing_from_jtag. Assemble one bank at a time. Each bank contains up to 256 unsigned 16-bit instructions.

## Start on Windows

Extract the onyxasm folder into D:\onyx\Onyx. Use desktop Python 3.10 or later. No packages or FPGA required.

```powershell
cd D:\onyx\Onyx\assemnyx
python -m unittest -v
python onyxasm.py examples/uart_tx.onyx -o uart_tx.hex --list
python onyxasm.py examples/uart_tx.onyx -o uart_tx.bin
Get-Content uart_tx.hex
```

The listing columns are local address, machine word, source line and expanded instruction. The CLI defaults to a .hex file next to the source. HEX is one four-digit word per line with LF endings on all platforms, suitable for $readmemh. BIN is raw little-endian, two bytes per word. Neither includes padding, a bank number or host configuration. Existing output files are replaced on success.

If you have the Onyx repository, compare with the Pico runner from the same directory.

```powershell
python verify_runner.py ../fpga/JTAG/All_protocol_testing_from_jtag/run_all.py
```

This reads the reference source through Python's syntax tree without executing Pico code. It expects the runner layout used in f821b36 and applies the known SPI timing formula and stretch constant. The standalone unit tests use golden.json instead.

## Read your first listing

```text
00  807B    PIN P0, HIGH [59]
01  A800    PULL OSR
02  803B    PIN P0, LOW [59]
03  403B    OUT P0 [59]
...         seven further OUT words
0B  8078    PIN P0, HIGH [56]
0C  5001    JMP NEXT
```

The first pass expands .repeat and locates NEXT at address 1. The second pass resolves the jump. A word of 0x5001 therefore returns to PULL, skipping the initial idle instruction.

At 60 MHz one bit at 1 Mbaud lasts 60 clocks. The 59 in brackets adds 59 cycles to one execution cycle. The stop instruction uses 56 extra cycles so the loop has time to branch, refill the fetch pipeline and pull another queued byte. Blocking on an empty FIFO extends idle high.

For OUT P0 [59], bits 15..12 select OUT (4), 11..9 select P0 (0), bit 8 selects right shift (0), 7..6 keep the side pin unchanged (0), and 5..0 contain 59 (0x3B). Together these give 0x403B.

## Source rules

- Case insensitive. Use commas between operands. Comments begin with #, // or a semicolon.
- Decimal, 0x hexadecimal and 0b binary literals work. Use labels such as next: for forward or backward branches. Numeric destinations are local word addresses 0..255.
- .program name is optional metadata at the top. .repeat N through .endrepeat expands 1..256 times. Keep labels outside repeated blocks. Nesting is unsupported.
- .word 0xABCD emits an unchecked raw instruction. Use only for deliberate low-level experiments.
- Brackets in examples are literal delay syntax. A value of zero still executes for one cycle. NOP and DELAY use 12 delay bits. PIN, IN and OUT use six.

## Instruction reference

| Family | Example | Operands and behavior |
|---|---|---|
| DELAY | DELAY 599 | Extra clocks 0..4095. NOP and NOP [n] are aliases |
| SET | SET X, 42 | Byte destinations X Y XH YH PINS OE LIMITL LIMITH OSR. X and Y clear the upper byte, XH and YH replace just the upper byte |
| SET widths | SET OUT_WIDTH, 4 | IN_WIDTH or OUT_WIDTH accepts 1, 2, 4 or 8. PULL_BITS or PUSH_BITS accepts 0, 8, 16 or 32 |
| MOV | MOV ISR, ISR_TOP | Destination X Y ISR OSR PINS OE LIMIT. Sources also include GPIO and ISR_TOP (top ISR byte) |
| IN / OUT | IN P1, LEFT SIDE HIGH [5] | P0..P7, optional comma then LEFT or RIGHT (default RIGHT), optional SIDE KEEP/LOW/HIGH/TOGGLE, optional delay |
| JMP | JMP XNZ, next | Omit condition and comma for unconditional. See conditions below |
| WAIT | WAIT FALL, P1 | LOW HIGH RISE FALL, pin, optional TIMEOUT or FOREVER (default) |
| LOOP | LOOP X, next | X or Y. Decrement toward zero and jump if previous value exceeded one |
| PIN | PIN P0, LOW [59] | LOW HIGH TOGGLE RELEASE LATCH_LOW LATCH_HIGH ENABLE. LOW and HIGH set output enable. LATCH modes preserve it |
| PUSH | PUSH ISR | ISR X Y OSR to RX. Optional second operand BLOCK (default) or NOWAIT |
| PULL | PULL OSR | TX to OSR X Y ISR. Same blocking choices |
| EVENT | EVENT TAKE, 1 | SET CLEAR WAIT TAKE and event 0..7. TAKE waits then clears |
| TIME | TIME WAIT, 300 | RESET resets timer, WAIT uses deadline 0..1023, LIMIT waits against LIMIT, READ copies elapsed time to X |
| ALU | ADD X, 1 | ADD SUB AND OR XOR CMP SHL SHR on X or Y. Unsigned byte immediate, shifts 0..15. CMP updates flags |
| MEASURE | MEASURE P0, HIGH, Y, TIMEOUT | Pin, LOW or HIGH, X or Y, optional TIMEOUT or FOREVER. Timeout uses LIMIT |
| CTRL | HALT | HALT CLR_ISR CLR_OSR CLR_FLAGS CMP_XY |

Jump conditions in encoding order are ALWAYS, XZ, XNZ, YZ, YNZ, EQ, NE, Z, NZ, C, NC, TIMEOUT, LATE, TX_EMPTY, RX_FULL and IO_FAIL. EQ and NE compare X and Y directly. Z and C use stored flags.

## Using the programs

| Task | Bank 0 | Bank 1 | GPIO config at 0x201 |
|---|---|---|---|
| UART | uart_tx | uart_rx | 0x00F2 |
| SPI | spi_1mhz, spi_2mhz, spi_3mhz or spi_5mhz | stopped | 0x00F0 |
| I²C write | i2c_write_controller | i2c_write_target | 0x0702 |
| I²C read | i2c_read_controller | i2c_read_target or i2c_stretch_target | 0x1712 |
| Events | request | ack | 0x00F0 |

Use the existing runner's stop, configuration, load, readback and start sequence. Its side selection register 0x202 is 0x32. Host bank bases are 0x000 and 0x100. Both engines use local PC zero. Blink and echo are standalone examples.

The assembler produces files only. It does not communicate with the Pico or modify run_all.py. For Python integration use the function below.

```python
from pathlib import Path
from onyxasm import assemble
words = assemble(Path("examples/echo.onyx").read_text())
assert words == [0xA800, 0x9980, 0x5000]
```

Pin ownership, open-drain mode, side pin assignment and physical wiring remain host responsibilities. Avoid overlapping a side action with the active lane group or extending a group past P7. The engine detects these runtime conflicts. The assembler cannot infer them from a single instruction.

## Validation

The supplied 15 examples total 645 words across separate programs. All matched the reference vectors and passed the illegal-instruction check in onyx_decoder.sv using Icarus Verilog. This checks encoding and decoder legality. It does not measure waveforms or run a new hardware regression.
