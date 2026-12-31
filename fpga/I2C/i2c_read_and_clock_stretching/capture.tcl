# Source once in Hardware Manager after programming.
set onyx_dir [file dirname [file normalize [info script]]]
proc onyx_capture {mode} {
    global onyx_dir
    if {$mode ni {base stretch}} {return -code error "Choose base or stretch"}
    set ila [get_hw_ilas -quiet]
    if {[llength $ila]!=1} {return -code error "Select one OnyxRead device"}
    set tr [get_hw_probes -quiet -of_objects $ila -filter {NAME =~ "*tx0"}]
    if {[llength $tr]!=1} {return -code error "Check matching OnyxRead.ltx and tx0"}
    set_property CONTROL.TRIGGER_POSITION 512 $ila
    set_property TRIGGER_COMPARE_VALUE {eq1'b1} $tr
    run_hw_ila $ila
    wait_on_hw_ila $ila
    set cap [upload_hw_ila_data $ila]
    display_hw_ila_data $cap
    set file [file join $onyx_dir read_${mode}.csv]
    write_hw_ila_data -force -csv_file $file $cap
    puts "Saved $file"
}
