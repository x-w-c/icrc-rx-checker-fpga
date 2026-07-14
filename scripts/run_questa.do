transcript file questa_transcript.log

if {[file exists work]} {
    vdel -lib work -all
}

vlib work
vmap work work

vlog -sv +acc=rn rtl/icrc_crc32_byte.sv
vlog -sv +acc=rn sim/tb_icrc_crc32.sv

vsim -voptargs=+acc work.tb_icrc_crc32

add wave -r sim:/tb_icrc_crc32/*
add wave -r sim:/tb_icrc_crc32/dut/*

run -all
quit -f
