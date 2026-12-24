#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp)
trap 'rm -f "$out"' EXIT
for tb in tb_decoder tb_engine tb_extended tb_lanes tb_stream tb_dual tb_uart_loopback tb_serial tb_audit; do
  model=(-DONYX_GENERIC)
  if [[ -n ${SRAM_VERILOG:-} ]]; then
    [[ -f "$SRAM_VERILOG/core_behavioral_bm_bist.v" ]] || { echo "Missing core_behavioral_bm_bist.v in $SRAM_VERILOG" >&2; exit 1; }
    model=(-DFUNCTIONAL "$SRAM_VERILOG"/{core_behavioral_bm_bist,RM_IHPSG13_1P_256x16_c2_bm_bist}.v)
  fi
  iverilog -g2012 -DSIM -s "$tb" -o "$out" "${model[@]}" src/onyx_{pkg,decoder,io,engine,core,dual,top}.sv "test/$tb.sv"
  vvp "$out" "$@"
done
