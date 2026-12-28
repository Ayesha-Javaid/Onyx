# Source from a fresh Vivado Tcl Console
set root [file dirname [file normalize [info script]]]
set part xc7a100tcsg324-1
if {![llength [get_parts -quiet $part]]} {error "Install Vivado Artix-7 device support for $part"}
if {[current_project -quiet] ne ""} {error "Close the current Vivado project first."}
set out [file join $root vivado100]
if {[file exists $out]} {error "Existing vivado100 directory. Open vivado100/Onyx.xpr to resume."}
create_project Onyx $out -part $part
foreach f {onyx_pkg.sv onyx_decoder.sv onyx_io.sv onyx_engine.sv onyx_dual.sv onyx_top.sv arty.sv demo_rom.svh} {
    add_files -norecurse -fileset sources_1 [file join $root $f]
}
set_property include_dirs [list $root] [get_filesets sources_1]
set_property verilog_define {ONYX_GENERIC} [get_filesets sources_1]
set_property top arty [get_filesets sources_1]
add_files -fileset constrs_1 -norecurse [file join $root arty.xdc]
update_compile_order -fileset sources_1
launch_runs impl_1 -to_step route_design -jobs 2
wait_on_run impl_1
if {![string match "*Complete*" [get_property STATUS [get_runs impl_1]]]}  {error "Check synth_1 and impl_1 logs"}
open_run impl_1
report_timing_summary -report_unconstrained -file [file join $root timing.rpt]
report_utilization -file [file join $root area.rpt]
report_drc -file [file join $root drc.rpt]
foreach d {max min} {
    set p [get_timing_paths -delay_type $d -max_paths 1]
    if {![llength $p] || [get_property SLACK $p]<0} {error "See timing.rpt before generating bitstream"}
}
write_bitstream -force [file join $root Onyx100.bit]
puts "Ready: [file join $root Onyx100.bit]"
