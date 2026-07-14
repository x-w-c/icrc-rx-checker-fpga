set script_dir [file dirname [file normalize [info script]]]
set proj_dir   [file normalize [file join $script_dir ..]]
set project_xpr [file join $proj_dir vivado_fpga_project icrc_fpga_demo.xpr]

if {![file exists $project_xpr]} {
    source [file join $script_dir create_fpga_project.tcl]
} else {
    open_project $project_xpr
}

if {[llength [get_files -quiet *icrc_fpga_demo_top.xdc]] == 0} {
    error "No real XDC constraint file found. Copy constraints/icrc_fpga_demo_top.xdc.template to constraints/icrc_fpga_demo_top.xdc and fill in the board pins first."
}

reset_run synth_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1

reset_run impl_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

puts "Bitstream build finished."
