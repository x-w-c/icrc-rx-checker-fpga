set script_dir [file dirname [file normalize [info script]]]
set proj_dir   [file normalize [file join $script_dir ..]]
set build_dir  [file join $proj_dir vivado_rx_project]

file mkdir $build_dir
create_project icrc_vivado_rx_sim $build_dir -part xc7a35tcpg236-1 -force

set_property target_language Verilog [current_project]

add_files -fileset sources_1 [file join $proj_dir rtl icrc_rx_checker_512.sv]
add_files -fileset sim_1     [file join $proj_dir sim tb_icrc_rx_checker_512.sv]

set_property top tb_icrc_rx_checker_512 [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Created RX Vivado project at $build_dir"
puts "Launching behavioral simulation for tb_icrc_rx_checker_512..."

launch_simulation
run all
