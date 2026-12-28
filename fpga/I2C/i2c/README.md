Onyx dual-engine I2C write demonstration | Arty A7-100T
Power off before linking JB1 to JB2. Leave JB3 floating externally. No other peripherals.
Extract here, close previous projects, run source arty100.tcl from this directory in Vivado.
Use OnyxI2C.bit and OnyxI2C.ltx together. Check timing.rpt and drc.rpt.
LD4 running after load, LD5 heartbeat, LD6 all 256 writes matched, LD7 sticky failure.
Rainbow independent of pass. Remove jumper with power off and reprogram to test LD7.
Controller P0 and target P1 share SDA by jumper. Both monitor P2 SCL via its pad.
Weak internal pullups are for short unloaded bench use only. SCL below 50 kHz due to
600-cycle delays plus instructions and waiting for SCL to rise. Measure actual period in ILA.
Engine 0 sends A0 (7-bit 50 hex, write) then one incrementing byte. Engine 1 ACKs both
unconditionally and reports both bytes. Host compares address/data and checks ACKs.
This scripted target expects this sequence. No address filtering, reads or stretch test.
Firmware source firmware.py generates program.vh (already included). No dedicated I2C engine.
Run bash sim.sh with Icarus for four connected writes and a disconnected negative test.
Simulation models ideal pullups. Vivado ILA probes 0..11 in order:
SDA0 SDA1 SCL OE0 PC0 PC1 OE1 OE2 POP1 TX0 WDATA[23:16] RX1[15:0].
Trigger on TX0 high. Expect 9 clocks for A0+ACK then 9 for data+ACK, followed by STOP.
Vivado Tcl after programming:
set ila [get_hw_ilas hw_ila_1]
set_property CONTROL.TRIGGER_POSITION 512 $ila
set_property TRIGGER_COMPARE_VALUE {eq1'b1} [get_hw_probes core/tx0]
run_hw_ila $ila
wait_on_hw_ila $ila
set cap [upload_hw_ila_data $ila]
display_hw_ila_data $cap
write_hw_ila_data -csv_file i2c.csv $cap
