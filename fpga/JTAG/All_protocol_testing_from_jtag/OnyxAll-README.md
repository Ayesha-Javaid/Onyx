# Onyx | Programming two I/O engines over physical JTAG

**Hardware regression passed · Arty A7-100T · Raspberry Pi Pico · 60 MHz Onyx clock**

[Onyx](https://github.com/Ayesha-Javaid/Onyx) is a dual-engine programmable I/O processor. In this experiment, a Raspberry Pi Pico loaded programs into both instruction memories over four JTAG signals. With **one FPGA bitstream and one fixed loopback jumper**, the board ran UART, four SPI clock settings, I²C writes, I²C reads, clock stretching, and then UART again.

The most revealing result is the **second UART pass**. The same two pins had just shared an open-drain I²C data line. The Pico stopped both engines, restored the UART pin configuration, loaded the two UART programs again, and verified every byte from `0x00` through `0xFF` a second time. The FPGA stayed configured throughout.

[Results](#results) · [Architecture](#architecture) · [Test sequence](#test-sequence) · [Protocol firmware](#protocol-firmware) · [Reproduce the run](#reproduce-the-run) · [Hardware log](#hardware-log)

## Results

| Check | Hardware evidence |
|---|---|
| Instruction storage | All 512 addresses written in ascending order and read back in reverse |
| GPIO and write protection | P0 high and low verified with output enabled. A rejected instruction write left the original word intact |
| FIFO boundaries | Nine ordered words recovered per engine, with full-TX writes and empty-RX reads rejected on both |
| Inter-engine synchronization | Event 0 request, event 1 acknowledgement, token returned, both flags consumed |
| Dual-engine stress | 512 rounds, 2,048 payload accesses, 1,024 checked 32-bit echoes |
| UART at 1 Mbaud | 256 bytes before SPI and 256 after I²C |
| SPI mode 0 | 256 bytes at each of 1, 2, 3 and 5 MHz |
| I²C address `0x50` | 256 writes, 256 baseline reads, 256 stretched reads |
| Autonomous execution | Both P0 levels observed during the final blink program. Engine 0 left running |

**2,304 checked protocol cases** = 512 UART + 1,024 SPI + 768 I²C. Each of the nine sweeps covered all 256 possible byte values. The 1,024 stress echoes are counted separately. The runner stops on the first unexpected response or data mismatch.

## Architecture

```mermaid
flowchart TB
    PC["Vivado on Windows"] -->|USB configuration| FPGA["Arty A7-100T"]
    T["Thonny"] -->|USB| P["Pico running MicroPython"]
    P <-->|TCK, TMS, TDI, TDO via JB| TAP
    subgraph FPGAlogic["Onyx inside the FPGA"]
        TAP["Onyx TAP"] <--> BUS["Memory-mapped registers"]
        BUS <--> A["Bank 0 and TX0 / RX0"]
        BUS <--> B["Bank 1 and TX1 / RX1"]
        A <--> E0["Engine 0"]
        B <--> E1["Engine 1"]
        E0 <--> EV["Shared events"]
        EV <--> E1
        E0 <--> IO["GPIO ownership and output enables"]
        E1 <--> IO
    end
    FPGA -.->|loads once| FPGAlogic
    IO <--> JA["JA1 linked to JA2"]
```

Vivado loads the SystemVerilog design through the Arty's onboard programmer. The Pico then talks to a **second interface**, the Onyx test access port implemented in that design. It can replace instruction words, start engines, feed transmit queues and inspect results without another synthesis or place-and-route run.

The Arty's 100 MHz oscillator feeds an MMCM configured for `100 × 9 / 15 = 60 MHz`. One Onyx cycle is approximately 16.67 ns. MicroPython controls the pace of host transactions. Once an engine starts, its instructions determine the timing inside each serial frame. The Pico can pause between bytes without having to generate a 5 MHz SPI waveform itself.

### What happens during a JTAG access

1. The Pico clocks TMS high six times to reset the TAP, enters idle and checks the four-bit instruction-register capture against `0x1`.
2. It shifts a 44-bit request least-significant bit first. Bit 43 marks a valid request, bit 42 selects a write, bits 41–32 select a word address, and bits 31–0 carry data.
3. A second scan shifts in zero and collects the response. The runner expects the upper response field to be `2` for success or `3` for an intentional rejection. A missing response also fails the test.

This distinction matters for negative tests. A disconnected TDO line cannot pass the protected-write check merely by returning zero.
             FPGA Configuration
                     │
                     ▼
              JTAG Programming
                     │
              LED Control
                     ↓
              FIFO Testing
                     ↓
                  UART
                     ↓
                   SPI
                     ↓
                   I²C
                     ↓
          I²C Clock Stretching
                     ↓
                  UART
                     ↓
             Autonomous Blink

| Word address | Function used by the runner |
|---|---|
| `0x000–0x0FF` | Engine 0 program, 256 × 16 bits |
| `0x100–0x1FF` | Engine 1 program, 256 × 16 bits |
| `0x200` | Run mask. Zero stops both engines and clears their queues |
| `0x201` | GPIO ownership and open-drain configuration |
| `0x202` | Side-set selection, programmed to `0x32` by `start()` |
| `0x203` | Shared event flags. Writing `0xFF` clears all eight |
| `0x205` | GPIO inputs, output latches and enables, including the P7 test marker |
| `0x210 / 0x211 / 0x212` | Engine 0 TX write, RX read and status |
| `0x220 / 0x221 / 0x222` | Engine 1 TX write, RX read and status |

Each FIFO has one host address because every access advances the queue internally. Four writes to `0x210` enqueue four words when space is available. Incrementing the address would select a different register.

## Test sequence

### 1. Verify both instruction banks and guard the active program

The full run writes `(40503 × address + 23130) & 0xFFFF` across all 512 locations. The odd multiplier produces distinct values over this range. Reading backwards after all writes makes aliasing visible, including a bank-select fault where writing bank 1 overwrites bank 0.

Two small programs drive P0 high and low. The Pico checks both the output latch and enable through `0x205`. With the run bit still set after the low program halts, the host tries to overwrite address zero with `0xF000`. It requires an error response, stops the engine, then reads back `0x8000`. This checks both the rejection and its effect on memory.

### 2. Fill the entire data path and recover in order

Both engines run the same three-word echo loop, `A800 9980 5000`. It pulls a word, pushes it to RX and jumps back. The host deliberately stops draining RX.

```text
Host writes       TX FIFO         Engine blocked on PUSH       RX FIFO       Host reads
                 [6 7 8 9]  ──►   [5 in shift register]  ──►   [1 2 3 4]  ──►  1 first
                  4 queued             1 in flight              4 queued
```

That explains the **nine-word test**. The fifth word is held inside the stalled engine. Four more words fill TX. A tenth write of `0xDEADBEEF` must be rejected. Reading the first RX word lets the blocked push complete and frees TX space. The test verifies restored space, checks all nine words in order, attempts an empty read and confirms the engine returned to its waiting state. It repeats the sequence on the other engine.

### 3. Make completion depend on the other engine

```mermaid
sequenceDiagram
    participant H as Pico
    participant A as Engine 0
    participant B as Engine 1
    H->>A: Write 0xCAFEF00D to TX0
    A->>B: Set event 0
    B->>B: Consume event 0
    B->>A: Set event 1
    B->>B: Drive logical P4 high and halt
    A->>A: Consume event 1 and push token
    A->>H: RX0 returns 0xCAFEF00D
```

The Pico first checks that both engines are waiting. After the exchange it checks the returned token, both halt states, cleared event flags and P4's output latch and enable. P4 is an internal observation in this wrapper.

### 4. Stress both engines with distinguishable traffic

For round `i`, engine 0 receives `(0x13579BDF + i × 0x9E3779B1) & 0xFFFFFFFF` and engine 1 receives its bitwise complement. The Pico writes TX0 then TX1 and reads RX1 before RX0. Different patterns make swapped responses visible.

Each round costs two payload writes and two payload reads. The progress lines every 64 rounds cover 512 rounds in total. The count of 2,048 excludes status checks, firmware uploads and the extra JTAG scans used to fetch replies.

## Protocol firmware

For every change, `start()` stops both engines, clears events, writes the GPIO configuration, loads and reads back every supplied instruction, then starts the selected engines. The jumper stays in place.

| Program | GPIO config | Engine 0 | Engine 1 | JA1 ↔ JA2 |
|---|---|---|---|---|
| UART | `0x00F2` | Transmit | Receive | TX → RX |
| SPI | `0x00F0` | Generate clock, transmit and sample | Stopped | MOSI → MISO |
| I²C write | `0x0702` | Controller | Scripted target | Shared open-drain SDA |
| I²C read and stretch | `0x1712` | Controller | Target with clock control | Shared open-drain SDA |

### UART • Two engines, one physical wire

Engine 0 idles high, pulls a byte and sends a low start bit, eight data bits LSB first and a high stop bit. Engine 1 waits for the start, samples the bits and pushes the assembled byte into RX1. The Pico compares RX1 against the value it wrote to TX0.

The start instruction `0x803B` and data instruction `0x403B` encode 59 extra cycles. Including the execution cycle gives 60 clocks per bit, or 1 µs at 60 MHz. An 8N1 frame occupies ten bit periods. Host polling and JTAG transfers add gaps between frames.

### SPI • Four rates from one timing expression

P0 drives MOSI, P1 samples MISO, P2 supplies SCLK through side-set and P3 provides active-low chip select. Engine 0 alternates output and input instructions for eight LSB-first bits. The clock idles low and data is sampled on the rising phase.

| Nominal SCLK | Cycles per half-period | Encoded delay | Bytes checked |
|---|---:|---:|---:|
| 1 MHz | 30 | 29 | 256 |
| 2 MHz | 15 | 14 | 256 |
| 3 MHz | 10 | 9 | 256 |
| 5 MHz | 6 | 5 | 256 |

The runner computes `d = 30 // rate_MHz - 1` and adds it to `0x4040` and `0x3280`. At 5 MHz, each half takes six cycles. Twelve clocks make a full period. The same logic and wiring serve all four rates.

### I²C • Ownership changes within a transaction

In open-drain mode either engine can pull SDA low. A high level comes from releasing the line and allowing the pull-up to raise it. That lets the transmitter release SDA for the receiver's acknowledgement.

```text
Write    START | 0xA0 | ACK by target | payload from controller | ACK by target    | STOP
Read     START | 0xA1 | ACK by target | payload from target     | NACK by controller | STOP
```

The seven-bit address is `0x50`. Shifting it left and appending the direction bit gives `0xA0` for write and `0xA1` for read.

- **Write** — The controller must sample two low ACK bits. The target must receive `0xA000 | payload`. For payload `0x49`, that is `0xA049`.
- **Read** — The Pico preloads TX1 with the target byte. RX0 must contain a low ACK followed by that byte. RX1 must contain `(0xA1 << 1) | 1 = 0x143`, recording the address and final NACK.
- **Stretch** — The same read must return the correct byte while the target delays the clock. A separate marker checks that the delay actually occurred.

#### How the test distinguishes a stretched read from a normal read

The two target images differ at **zero-based index 35 of bank 1**, absolute address `0x123`. The baseline uses zero and the stretched program uses 1,799 extra delay cycles. The Pico selects the program directly, eliminating dependence on a slide switch.

In `arty.sv`, logical P4 can hold JA3 low after the controller releases P2. A counter advances only while `oe[4] && !oe[2]`. At 900 continuous cycles, or 15 µs, the wrapper toggles the P7 marker once. The Pico compares P7 before and after every transaction.

| Case | Expected P7 change | Data requirement |
|---|---|---|
| Write | Unchanged | Both ACKs and correct address plus byte |
| Baseline read | Unchanged | Correct ACK, byte, address and NACK |
| Stretched read | Toggled | Same checks as baseline |

This extra check grew out of an earlier capture where the file labelled baseline also passed the stretch checker. Correct payloads alone could hide that mistake. In separate ILA captures, the corrected baseline showed **630 cycles low and zero target-only cycles**. The stretched case showed **1,810 cycles low, including 1,184 target-only cycles** (19.73 µs). Those measurements explain why a 900-cycle threshold separates the two cases. The unified runner records toggle parity, so it cannot reconstruct exact pulse widths or distinguish an even number of toggles from none.

### Finish • Restore UART, then leave Onyx running

After the second 256-byte UART sweep, the Pico installs `8000 109C 121C 0FFF 7003 8080 5001` in bank 0. It samples P0 24 times at roughly 100 ms intervals and requires both logic levels. The script then releases the Pico's three output pins. Engine 0 continues executing the blink loop.

| Indicator | Meaning |
|---|---|
| LD4 | Clock locked and reset released |
| LD5 | Independent wrapper heartbeat |
| LD6 | P0 output latch, blinking under Onyx firmware at the end |
| LD7 | P0 output enable |
| RGB LEDs | Independent rainbow PWM animation |

LD6 is the useful visual check here. The heartbeat and rainbow can continue even when an engine is stopped.

## Reproduce the run

**Equipment** — Arty A7-100T, RP2040 Pico with MicroPython and soldered headers, two USB data cables, six jumper wires, Vivado with Artix-7 support and Thonny.

> Power down before wiring. Use 3.3 V logic and a common ground. Power each board through its own USB cable. Leave JB6 disconnected and keep the power rails separate. Remove previous breadboard connections. Use the JA jumper only with a known compatible startup design so two push-pull outputs cannot fight each other.

| Pico | Physical pin | Arty | FPGA pin | Direction |
|---|---:|---|---|---|
| GP0 | 1 | JB1 | E15 | Pico → TCK |
| GP1 | 2 | JB2 | E16 | Pico → TMS |
| GND | 3 | JB5 | GND | Common reference |
| GP2 | 4 | JB3 | D15 | Pico → TDI |
| GP3 | 5 | JB4 | C15 | Pico ← TDO |

Connect **JA1 (G13) to JA2 (B11)** with the sixth jumper. Leave JA3 (A11) and JA4 (D12) externally open. This build uses FPGA weak pull-ups. Check the connector markings and `arty.xdc` before applying power.

1. Extract the package together. Keep the Pico GPIOs as inputs until the FPGA is configured.
2. In a fresh Vivado Tcl console, change the example path to the extracted directory and run the following commands.

```tcl
cd D:/onyx/fpga/OnyxAll
source build.tcl
```

3. Review `timing.rpt` and `drc.rpt`. Program `OnyxAll.bit` on `xc7a100tcsg324-1` through Hardware Manager. Leave the probes field empty. This build does not require an ILA.
4. Press and release RESET on the Arty. In Thonny select the Pico MicroPython interpreter and open `run_all.py` on the PC.
5. **Change `FULL=False` to `FULL=True` to reproduce the recorded run.** Press F5 once. Keep both boards powered through the final blink. Avoid installing this destructive test as `main.py`.

| Mode | Memory sweep | Stress rounds | Payloads per protocol setting |
|---|---|---:|---|
| Quick, shipped default | Firmware readback only | 8 | `00 55 AA FF` |
| Full, recorded below | All 512 words plus firmware readback | 512 | `00` through `FF` |

Both modes replace the two volatile programs and clear the FIFOs. A change to `FULL` requires only a script rerun. No Vivado rebuild is needed.

### Diagnosing a failure

| Last symptom | First check |
|---|---|
| IR capture fails | Confirm the OnyxAll image is loaded, the boards share ground and JB3/JB4 have the correct directions |
| Memory or response mismatch | Save the traceback, reset the Arty and check TCK, TMS and TDO wiring |
| FIFO rejection fails | Check the expected status and run mask before proceeding to protocol tests |
| UART or SPI data mismatch | Check JA1–JA2 continuity and remove other drivers |
| I²C data passes but marker fails | Check target word `0x123`, the P4 override and the P7 marker in the loaded wrapper |
| LD5 blinks but LD6 stays fixed | Check the last PASS line and Engine 0 status at `0x212` |

### Source guide and simulation

| File | Where to look |
|---|---|
| `run_all.py` | Pico GPIO scans, firmware arrays, expected responses and test order |
| `onyx_top.sv` | Onyx TAP and host access |
| `onyx_dual.sv` | Host register map, instruction banks and engine integration |
| `onyx_engine.sv`, `onyx_decoder.sv`, `onyx_pkg.sv` | Execution, decoding and ISA definitions |
| `onyx_io.sv` | FIFO and event logic |
| `arty.sv`, `arty.xdc` | Clock generation, pads, marker, LEDs and board constraints |
| `build.tcl` | In-memory Vivado implementation and bitstream generation |
| `sim.py`, `tb.sv`, `simlog.txt` | Simulation driver, bench and quick simulation evidence |

With Icarus Verilog and `vvp` on PATH, run `python3 sim.py` from the extracted folder. The simulation drives the serial TAP, models the jumper and ideal pull-ups, bypasses the MMCM and accelerates the blink test. The hardware transcript below comes from the Pico and Arty run.

## Hardware log

<details>
<summary>Full Thonny transcript · PASS ALL</summary>

```text
MPY: soft reboot
PASS 512 words
PASS LED high and low
PASS running-bank protection
PASS FIFO 0 9 ordered words, overflow and underflow rejected
PASS FIFO 1 9 ordered words, overflow and underflow rejected
PASS event 0 request and event 1 acknowledgement
64 of 512
128 of 512
192 of 512
256 of 512
320 of 512
384 of 512
448 of 512
512 of 512
PASS stress 2048 payload accesses, 1024 echoes
PASS UART 1 Mbaud loopback 256
PASS SPI MHz 1 256
PASS SPI MHz 2 256
PASS SPI MHz 3 256
PASS SPI MHz 5 256
PASS I2C write 256
PASS I2C read 256
PASS I2C stretch 256
PASS UART 1 Mbaud loopback 256
PASS ALL - LD6 blinking
```

</details>

## Scope of the evidence

The run demonstrates program loading through a physical Onyx TAP, controlled rejection of illegal accesses, two-engine coordination and repeated reuse of the same FPGA pins. The UART and SPI tests use physical loopback. The I²C target runs on the second Onyx engine, and the wrapper combines both clock-drive requests on JA3.

The rates above are programmed settings. This regression checks returned data and internal status. Independent peripheral interoperability, analog rise times, sustained throughput, maximum operating frequency and formal protocol compliance require separate measurements. The FPGA result also leaves ASIC timing and physical signoff as separate engineering work.
