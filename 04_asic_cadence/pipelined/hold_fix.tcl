# ============================================================================
# hold_fix.tcl -- pipelined design: diagnose + fix hold violations and antennas, re-signoff, GDS
# WHAT: (1) saves worst hold paths + clock skew for diagnosis, (2) re-runs post-route
#       hold fixing allowing a small setup trade-off and using delay/buffer cells,
#       (3) fixes process-antenna violations (layer hopping + SCL 'adiode' diodes),
#       (4) re-inserts fillers, re-verifies everything, rewrites GDS.
# WHY : pipeline = many short flop-to-flop paths + 2127-flop clock tree -> hold risk.
#       finish.tcl forbade any setup degradation, which blocked most hold fixes.
# RUN : innovus -log logs/holdfix ; then at the prompt:  source hold_fix.tcl
# ============================================================================
set SCL /home/install/SCLPDK_V3.0_KIT/scl180/stdcell/fs120/6M1L
catch {freeDesign}
restoreDesign saves/07_signoff.enc.dat cordic_processor_pipelined
catch {win}

set ALL_CELLS  [dbGet head.libCells.name]
set FILL_CELLS [lsearch -all -inline -regexp $ALL_CELLS {(?i)^(feed|fill)}]
set DLY_CELLS  [lsearch -all -inline -regexp $ALL_CELLS {(?i)^(dl|del)}]
set BUF_CELLS  [lsearch -all -inline -regexp $ALL_CELLS {(?i)^buff?d}]
set HOLD_CELLS [concat $DLY_CELLS $BUF_CELLS]
puts "Delay cells found: $DLY_CELLS"
puts "Hold-fix cell list: $HOLD_CELLS"

puts "\n########## HOLDFIX 1: DIAGNOSE ##########\n"
setAnalysisMode -analysisType onChipVariation
report_timing -early -max_paths 5 -path_type full_clock > reports_pnr/hold_worst_before.rpt
report_ccopt_skew_groups -file reports_pnr/clock_skew_pipe.rpt

puts "\n########## HOLDFIX 2: FIX HOLD ##########\n"
deleteFiller -prefix FILLER
setOptMode -holdFixingCells $HOLD_CELLS \
           -holdTargetSlack 0.03 -setupTargetSlack 0.0 \
           -fixHoldAllowSetupTnsDegrade true
optDesign -postRoute -hold
optDesign -postRoute -hold

puts "\n########## HOLDFIX 3: FIX ANTENNA ##########\n"
setNanoRouteMode -drouteFixAntenna true -routeInsertAntennaDiode true \
                 -routeAntennaCellName adiode
routeDesign
optDesign -postRoute -hold

puts "\n########## HOLDFIX 4: FILLERS + RE-VERIFY ##########\n"
addFiller -cell $FILL_CELLS -prefix FILLER
ecoRoute
verifyConnectivity -type all -report reports_pnr/connectivity_final.rpt
verify_drc -report reports_pnr/drc_final.rpt -limit 1000
verifyProcessAntenna -report reports_pnr/antenna_final.rpt
timeDesign -postRoute       -outDir reports_pnr/signoff_setup
timeDesign -postRoute -hold -outDir reports_pnr/signoff_hold
report_timing -early -max_paths 5 -path_type full_clock > reports_pnr/hold_worst_after.rpt
report_power -outfile reports_pnr/power_final.rpt
summaryReport -noHtml -outfile reports_pnr/summary_final.rpt

puts "\n########## HOLDFIX 5: OUTPUTS + GDS ##########\n"
saveNetlist outputs/cordic_processor_pipelined_pnr.v
saveNetlist -includePowerGround -excludeLeafCell outputs/cordic_processor_pipelined_pnr_pg.v
write_sdf outputs/cordic_processor_pipelined_pnr.sdf
defOut -floorplan -netlist -routing outputs/cordic_processor_pipelined.def
saveDesign saves/07_signoff.enc
streamOut outputs/cordic_processor_pipelined.gds -mapFile gds_layers.map \
          -merge [list $SCL/gds/scl18fs120.gds] \
          -libName CORDIC_LIB -structureName cordic_processor_pipelined -units 1000 -mode ALL
puts "\n================= HOLDFIX DONE ================="
