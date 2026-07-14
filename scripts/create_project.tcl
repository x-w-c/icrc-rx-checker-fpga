set script_dir [file dirname [file normalize [info script]]]
set proj_dir   [file normalize [file join $script_dir ..]]
set build_dir  [file join $proj_dir vivado_project]

file mkdir $build_dir
create_project icrc_vivado_sim $build_dir -part xc7a35tcpg236-1 -force

set_property target_language Verilog [current_project]
add_files -fileset sources_1 [file join $proj_dir rtl icrc_crc32_byte.sv]
add_files -fileset sim_1     [file join $proj_dir sim tb_icrc_crc32.sv]
set_property top tb_icrc_crc32 [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Created Vivado project at $build_dir"
puts "Run simulation from GUI, or use: vivado -mode batch -source scripts/run_xsim.tcl"
