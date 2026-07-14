set script_dir [file dirname [file normalize [info script]]]
set proj_dir   [file normalize [file join $script_dir ..]]
set build_dir  [file join $proj_dir vivado_fpga_project]

if {![info exists ::env(FPGA_PART)]} {
    set part_name "xc7a35tcpg236-1"
} else {
    set part_name $::env(FPGA_PART)
}

file mkdir $build_dir
create_project icrc_fpga_demo $build_dir -part $part_name -force

set_property target_language Verilog [current_project]

add_files -fileset sources_1 [file join $proj_dir rtl icrc_rx_checker_512.sv]
add_files -fileset sources_1 [file join $proj_dir rtl icrc_fpga_demo_top.sv]
set_property top icrc_fpga_demo_top [current_fileset]

set xdc_file [file join $proj_dir constraints icrc_fpga_demo_top.xdc]
if {[file exists $xdc_file]} {
    add_files -fileset constrs_1 $xdc_file
} else {
    puts "WARNING: constraints/icrc_fpga_demo_top.xdc not found."
    puts "Copy constraints/icrc_fpga_demo_top.xdc.template to .xdc and fill in board pins before bitstream generation."
}

update_compile_order -fileset sources_1

puts "Created FPGA Vivado project at $build_dir"
puts "Top module: icrc_fpga_demo_top"
puts "Part: $part_name"
