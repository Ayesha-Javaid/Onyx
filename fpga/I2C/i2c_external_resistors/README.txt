Arty A7-100T external pull-up experiment based on Onyx c6cd2cb.
Unplug power. No direct JB1-JB2 jumper. Use the A-E side of an ordinary breadboard.
JB6 (3.3 V) to A5, JB1 to A10, JB2 to B10, JB3 to A15.
4.7k resistor C5 to C10. 10k resistor D5 to D15. Keep bare leads apart.
No other power or devices. Confirm 3.3 V reaches each signal only via its resistor.
Build from a fresh directory with Vivado Tcl: set skip_ila 0
Then run: source arty100.tcl
Use OnyxExternal.bit and OnyxExternal.ltx together. Check timing and DRC.
LD6 pass, LD7 sticky failure. Trigger on core/tx0 high at sample 512.
Export HEX probes to i2c_external.csv and run python i2c_check.py i2c_external.csv.
The simulation uses ideal pull-ups and does not model the physical RC network.
