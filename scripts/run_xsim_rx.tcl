set script_dir [file dirname [file normalize [info script]]]
set proj_dir   [file normalize [file join $script_dir ..]]

cd $proj_dir

if {[file exists xsim_rx.dir]} {
    file delete -force xsim_rx.dir
}
foreach f [glob -nocomplain rx_*.jou rx_*.log rx_*.pb rx_*.wdb] {
    file delete -force $f
}

xvlog -sv rtl/icrc_rx_checker_512.sv sim/tb_icrc_rx_checker_512.sv -log rx_xvlog.log
xelab tb_icrc_rx_checker_512 -debug typical -s tb_icrc_rx_checker_512_sim -log rx_xelab.log
xsim tb_icrc_rx_checker_512_sim -runall -log rx_xsim.log
