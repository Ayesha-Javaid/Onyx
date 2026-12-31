#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
out=$(mktemp)
trap 'rm -f "$out"' EXIT
iverilog -g2012 -DONYX_GENERIC -DSIM -s tb_i2c -o "$out" onyx_{pkg,decoder,io,engine,dual}.sv arty.sv tb_i2c.sv
vvp "$out"

python3 read_check.py sim_base.csv base
python3 read_check.py sim_stretch.csv stretch
