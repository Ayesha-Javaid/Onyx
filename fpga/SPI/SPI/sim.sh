#!/bin/bash
set -eu
cd "$(dirname "$0")"
out=$(mktemp)
trap 'rm -f "$out"' EXIT
iverilog -g2012 -DSIM -DONYX_GENERIC -s tb_board -o "$out" onyx_{pkg,decoder,io,engine,dual,top}.sv arty.sv tb_board.sv
vvp "$out"
vvp "$out" +broken
