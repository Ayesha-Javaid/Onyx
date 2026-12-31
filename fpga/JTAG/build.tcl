set dir [file dirname [file normalize [info script]]]
cd $dir
create_project -in_memory -part xc7a100tcsg324-1
read_verilog -sv {onyx_pkg.sv onyx_decoder.sv onyx_engine.sv onyx_io.sv onyx_dual.sv onyx_top.sv arty.sv}
read_xdc arty.xdc
synth_design -top arty -verilog_define ONYX_GENERIC
opt_design
place_design
route_design
report_timing_summary -report_unconstrained -file timing.rpt
report_drc -file drc.rpt
foreach d {max min} {
 set p [get_timing_paths -delay_type $d -max_paths 1]
 if {![llength $p] || [get_property SLACK $p]<0} {error "Inspect timing.rpt"}
}
write_bitstream -force PicoTap.bit
