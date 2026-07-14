transcript file questa_rx_transcript.log

if {[file exists work]} {
    vdel -lib work -all
}

vlib work
vmap work work

vlog -sv +acc=rn rtl/icrc_rx_checker_512.sv
vlog -sv +acc=rn sim/tb_icrc_rx_checker_512.sv

vsim -voptargs=+acc work.tb_icrc_rx_checker_512

add wave sim:/tb_icrc_rx_checker_512/clk
add wave sim:/tb_icrc_rx_checker_512/rst_n
add wave sim:/tb_icrc_rx_checker_512/s_axis_tvalid
add wave sim:/tb_icrc_rx_checker_512/s_axis_tready
add wave -radix hex sim:/tb_icrc_rx_checker_512/s_axis_tdata
add wave -radix hex sim:/tb_icrc_rx_checker_512/s_axis_tkeep
add wave sim:/tb_icrc_rx_checker_512/s_axis_tlast
add wave -radix hex sim:/tb_icrc_rx_checker_512/o_crc_out
add wave sim:/tb_icrc_rx_checker_512/o_crc_calc_done
add wave sim:/tb_icrc_rx_checker_512/o_crc_err

run -all
quit -f
