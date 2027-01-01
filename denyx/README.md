# Denyx • Onyx disassembler v0.1

Denyx converts a dump of one Onyx instruction bank to assembly compatible with Assemnyx v0.1.1. Python 3.10+ is sufficient. There are no pip dependencies.

## Try it in PowerShell

Extract the contents directly into D:\onyx\Onyx\denyx. Keep your existing assemnyx folder beside denyx.

```powershell
cd D:\onyx\Onyx\denyx
python verify.py
python denyx.py uart_tx.hex
python denyx.py ../assemnyx/uart_tx.bin -o recovered.onyx --strict
python ../assemnyx/onyxasm.py recovered.onyx -o rebuilt.bin
fc.exe /b ../assemnyx/uart_tx.bin rebuilt.bin
```

The last command should report no differences. If you only have the download, use the included HEX sample and reference assembler.

```powershell
python denyx.py uart_tx.hex -o recovered.onyx
python reference/onyxasm.py recovered.onyx -o rebuilt.hex
fc.exe /b uart_tx.hex rebuilt.hex
```

For HEX comparisons, line endings and letter case can change even when all instruction words agree. The included sample uses LF and uppercase. Use BIN for direct byte comparisons.

## Reading a listing

Each output line ends with a comment showing the local address and original word in hexadecimal. The sample ends with JMP L_01. Denyx sees 5001, extracts address 01 and puts the generated label on PULL OSR. This returns the transmitter to the FIFO wait after sending a frame. An address outside the supplied image stays numeric. Original names, comments and repeat directives are absent from machine code.

The input begins at PC zero, contains 1–256 words and represents a single bank. HEX accepts four hex digits per line with optional 0x prefix, blank lines and trailing comments. BIN uses little-endian byte order. Output defaults to the terminal. An explicit -o overwrites the named .onyx file, so choose a new filename.

## Why some words stay raw

| Word | Denyx output | Meaning |
|---|---|---|
| 403B | OUT P0 [59] | Ordinary instruction |
| DC03 | SHL X, 3 | Canonical left shift |
| DCF3 | .word 0xDCF3 | Valid alias of SHL X, 3. The engine shifts by imm[3:0] |
| FFFF | .word 0xFFFF | Illegal control instruction |

Both raw forms carry explanatory comments and a diagnostic on stderr. --strict rejects decoder-illegal words before writing. It accepts legal aliases. Raw words preserve all bits, including illegal patterns. Never assume that a losslessly recovered image is safe to execute.

## Reproduce the sweep

The reference directory includes onyx_pkg.sv and onyx_decoder.sv from Ayesha-Javaid/Onyx at f821b36 under fpga/JTAG/All_protocol_testing_from_jtag, an Assemnyx v0.1.1 snapshot, its firmware vectors and a cached decoder result (illegal.bin, one byte per word index). The default verify.py run uses this cache. With Icarus Verilog and vvp on PATH, rerun the actual SystemVerilog simulation using either command.

```powershell
python verify.py --rtl
python verify.py --rtl ../fpga/JTAG/All_protocol_testing_from_jtag
```

The sweep drives every 16-bit value into the decoder and checks its illegal output. The Python test compares that result to Denyx and reassembles each line. It also checks the effective shift count for aliases and reconstructs branches across 15 complete firmware images. The included results.txt records a live RTL run.

| Classification | Count |
|---|---:|
| Legal, emitted as mnemonics | 27,207 |
| Legal shift aliases, emitted as raw words | 960 |
| Illegal, emitted as raw words | 37,369 |
| Total | 65,536 |

These tests cover decoder legality and bit preservation. They do not prove instruction execution semantics, runtime GPIO conflicts or timing. Denyx reads local files. It does not connect to JTAG.
