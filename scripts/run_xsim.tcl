set script_dir [file dirname [file normalize [info script]]]
set proj_dir   [file normalize [file join $script_dir ..]]

cd $proj_dir

if {[file exists xsim.dir]} {
    file delete -force xsim.dir
}
foreach f [glob -nocomplain *.jou *.log *.pb *.wdb] {
    file delete -force $f
}

xvlog -sv rtl/icrc_crc32_byte.sv sim/tb_icrc_crc32.sv
xelab tb_icrc_crc32 -debug typical -s tb_icrc_crc32_sim
xsim tb_icrc_crc32_sim -runall
