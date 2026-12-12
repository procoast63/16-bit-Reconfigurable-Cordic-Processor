// ============================================================================
// lec_chip.do -- formal equivalence check RTL vs routed netlist (Cadence Conformal LEC)
// WHAT: proves mathematically that the post-layout netlist implements exactly the
//       same logic as the verified RTL for ALL inputs (not just the 10,200 vectors).
// WHY : synthesis, CTS buffering, hold-fix delay cells and post-route resizing all
//       rewrite the netlist; LEC shows none of them changed the function.
// RUN : cd ~/cordic_pd/lec ; lec -xl -nogui -dofile lec_chip.do
// ============================================================================
set log file lec_chip.log -replace
read library -liberty -both /home/install/SCLPDK_V3.0_KIT/scl180/stdcell/fs120/6M1L/liberty/lib_flow_ss/tsl18fs120_scl_ss.lib
read design  -verilog2k -golden  ../cordic_chip_flat.v
read design  -verilog2k -revised ../outputs/cordic_chip_gls.v
set root module cordic_chip -golden
set root module cordic_chip -revised
set flatten model -seq_constant
set system mode lec
add compared points -all
compare
report verification               > lec_verification.rpt
report statistics                 > lec_statistics.rpt
report compare data -class nonequivalent -class abort -class notcompared > lec_problems.rpt
usage
exit -force
