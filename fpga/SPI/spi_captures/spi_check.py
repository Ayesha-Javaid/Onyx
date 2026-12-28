import csv
import sys

with open(sys.argv[1], encoding="utf-8-sig") as f:
    reader = csv.reader(f)
    header = next(reader)
    next(reader)  # Vivado radix row
    rows = list(reader)


def signal(name):
    j = header.index("core/" + name)
    return [int(row[j], 16) for row in rows]


mi = signal("synced[1:1]")
mo = signal("gpio_out_1[0:0]")
clk = signal("gpio_out_2[2:2]")
cs = signal("gpio_out[3:3]")

tx = signal("tx0")
pop = signal("pop0")
w = signal("wdata[7:0]")
rx = signal("rx0[7:0]")

starts = [i for i, v in enumerate(tx) if v]

passed = 0

print("TX CS_LOW CS_HIGH POP TX_DATA MOSI MISO RX_DATA RATE DUTY")

for a, b in zip(starts, starts[1:] + [len(rows)]):

    pops = [i for i in range(a, b) if pop[i]]

    if not pops and b == len(rows):
        print("Incomplete final TX at", a)
        break

    if len(pops) != 1:
        sys.exit(f"FAIL at {a}: expected one RX pop")

    p = pops[0]

    edges = [
        i for i in range(a + 1, p)
        if cs[i] != cs[i-1]
    ]

    if len(edges) != 2 or cs[a] != 1:
        sys.exit(f"FAIL at {a}: check CS")

    s, e = edges

    rises = [
        i for i in range(s, e)
        if clk[i] > clk[i-1]
    ]

    falls = [
        i for i in range(s, e)
        if clk[i] < clk[i-1]
    ]

    if len(rises) != 8 or len(falls) != 8 or clk[s] != 0:
        sys.exit(f"FAIL at {a}: check SCLK")

    periods = {
        y - x for x, y in zip(rises, rises[1:])
    }

    highs = {
        y - x for x, y in zip(rises, falls)
    }

    if len(periods) != 1 or highs != {next(iter(periods))/2}:
        sys.exit(f"FAIL at {a}: irregular clock")

    period = periods.pop()

    def decode(line):
        return sum(
            line[i] << k
            for k, i in enumerate(rises)
        )

    data = [w[a], decode(mo), decode(mi), rx[p]]

    print(
        a, s, e, p,
        *(f"{v:02X}" for v in data),
        f"{60/period:g} MHz 50%"
    )

    if len(set(data)) != 1 or period not in (60, 30, 20, 12):
        sys.exit("FAIL: data or speed")

    passed += 1

if not passed:
    sys.exit("No complete frames")

print("PASS", passed, "complete frames")