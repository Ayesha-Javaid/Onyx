#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
out=$(mktemp)
trap 'rm -f "$out"' EXIT
iverilog -g2012 -DONYX_GENERIC -DSIM -s tb_echo -o "$out" onyx_{pkg,decoder,io,engine,dual}.sv arty.sv tb_echo.sv
vvp "$out"
