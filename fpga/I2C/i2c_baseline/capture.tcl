# Source once in Hardware Manager after programming.
set onyx_dir [file dirname [file normalize [info script]]]
proc capture_fixed {} {
    global onyx_dir
    set ila [get_hw_ilas -quiet]
    if {[llength $ila]!=1} {return -code error "Select one OnyxBase device"}
    set tr [get_hw_probes -quiet -of_objects $ila -filter {NAME =~ "*tx0"}]
    if {[llength $tr]!=1} {return -code error "Check matching OnyxBase.ltx and tx0"}
    set_property CONTROL.TRIGGER_POSITION 512 $ila
    set_property TRIGGER_COMPARE_VALUE {eq1'b1} $tr
    run_hw_ila $ila
    wait_on_hw_ila $ila
    set cap [upload_hw_ila_data $ila]
    display_hw_ila_data $cap
    set file [file join $onyx_dir fixed_[clock seconds].csv]
    write_hw_ila_data -csv_file $file $cap
    puts "Saved $file"
}
