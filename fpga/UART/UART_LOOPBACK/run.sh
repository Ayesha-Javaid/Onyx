#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
out=$(mktemp)
trap 'rm -f "$out"' EXIT
for tb in tb_board tb_uart_loopback tb_serial; do
  model=(-DONYX_GENERIC)
  if [[ -n ${SRAM_VERILOG:-} ]]; then
    model=(-DFUNCTIONAL "$SRAM_VERILOG"/{core_behavioral_bm_bist,RM_IHPSG13_1P_256x16_c2_bm_bist}.v)
  fi
  iverilog -g2012 -DSIM -s "$tb" -o "$out" "${model[@]}" onyx_{pkg,decoder,io,engine,dual,top}.sv arty.sv "$tb.sv"
  vvp "$out" "$@"
  if [[ $tb == tb_board ]]; then vvp "$out" +broken; fi
done
