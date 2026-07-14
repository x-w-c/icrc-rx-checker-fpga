set script_dir [file dirname [file normalize [info script]]]
set proj_dir   [file normalize [file join $script_dir ..]]

if {![info exists ::env(FPGA_PART)]} {
    set part_name "xc7a35tcpg236-1"
} else {
    set part_name $::env(FPGA_PART)
}

read_verilog -sv [file join $proj_dir rtl icrc_rx_checker_512.sv]
read_verilog -sv [file join $proj_dir rtl icrc_fpga_demo_top.sv]

synth_design -top icrc_fpga_demo_top -part $part_name

report_utilization
report_timing_summary

puts "Synthesis check passed for icrc_fpga_demo_top."
