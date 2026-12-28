# I²C write between two Onyx engines

Engine 0 sent single-byte writes to Engine 1 on an Arty A7-100T. The board self-test passed a sweep of **256 payload values**. One complete write in a 32,768-sample Vivado ILA capture independently verified the address, payload and both acknowledgements.

## One-jumper setup

```text
Engine 0 controller SDA (P0, JB1) ── jumper ── (JB2, P1) target SDA Engine 1
Engine 0 controller SCL (P2, JB3) ── shared synchronized input to both engines
```

Power off before connecting **JB1 to JB2**. Leave JB3 unconnected externally. P0, P1 and P2 use open-drain outputs with FPGA weak pull-ups. An enabled output pulls the line low. Releasing the output allows the pull-up to raise the line.

The bench wrapper loads the two firmware programs through the host bus. It writes `0x0702` to `0x201` to assign P1 to Engine 1 and configure open-drain operation on P0–P2. It then writes `3` to `0x200` to start both engines. In the bench project, `firmware.py` generates the instruction words in `program.vh`.

## What the board checked

Program `OnyxI2C.bit` with the matching `OnyxI2C.ltx`. The controller sends address byte `0xA0` (7-bit address `0x50`, write) followed by an incrementing payload. The target acknowledges both bytes and pushes the received pair to RX1. The wrapper checks the controller's two ACK bits and compares the received pair with the expected address and payload.

LD4 and LD6 lit, LD5 blinked and LD7 stayed off. With the jumper removed and the board reprogrammed, the error indicator lit and the pass indicator stayed off. This negative test was observed on the board.

## Captured write

Trigger on `core/tx0` with 512 pre-trigger samples. Export the ILA data as CSV with hexadecimal probes. The bench command `python i2c_check.py i2c_write.csv` decoded the following transaction.

```text
START → 0xA0 → ACK → 0x49 → ACK → STOP
```

| Sample | Event | Evidence |
| ---: | --- | --- |
| 512 | TX0 write | Payload `0x49` |
| 1117 | START | SDA falls while SCL is high |
| 12265 | Address ACK | Controller OE = 0, target OE = 1, SDA = 0 |
| 23417 | Data ACK | Controller OE = 0, target OE = 1, SDA = 0 |
| 24657 | STOP preparation | SCL rises with SDA low |
| 25273 | STOP | SDA rises while SCL is high |
| 25866 | RX1 pop | Received word `0xA049` |

The 18 transfer clocks carried two bytes and two ACKs. The final SCL rise prepared STOP. SCL periods of 1,239–1,240 samples gave **48.424 kHz** using the configured 60 MHz reference. START to STOP took **402.6 µs**. The next TX write at sample 25868 began a partial transaction and was excluded.

The output enables show why the ACKs matter. At each ACK sampling edge, the controller released SDA and the target pulled it low. During the first handover both engines briefly pulled low together for 18 samples while SCL was low. Neither drove the line high.

## Scope

The target firmware acknowledges the expected two-byte sequence unconditionally. The wrapper verifies the received address afterward. Address filtering, reads, repeated START, deliberate clock stretching, external pull-ups and analog rise times remain untested on this setup.
