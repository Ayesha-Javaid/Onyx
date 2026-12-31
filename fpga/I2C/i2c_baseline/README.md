# Onyx fixed I2C baseline
Use the same external pullups as OnyxRead. The delay at host address 291 is fixed at zero. SW0 drives LD5 through a synchronizer and has no influence on firmware. LD4 loaded, LD6 sweep passed, LD7 error.
Extract in a new directory. Close the current project and source arty100.tcl in Vivado from that directory. Check timing and DRC. Program OnyxBase.bit with OnyxBase.ltx. Source capture.tcl in Hardware Manager and run capture_fixed. Check the timestamped file with python read_check.py fixed_NUMBER.csv base.
bash sim.sh exercises four reads at each switch setting and a disconnected SDA test with ideal pullups.
