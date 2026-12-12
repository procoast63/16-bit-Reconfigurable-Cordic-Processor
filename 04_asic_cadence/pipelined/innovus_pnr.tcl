# ============================================================================
# innovus_pnr.tcl -- Innovus 20.1 place & route for cordic_processor_pipelined (SCL 180nm)
# WHAT: netlist -> floorplan -> power grid -> placement -> clock tree -> routing
#       -> hold/setup fix -> fillers -> DRC/connectivity checks -> reports.
# WHY : step 2 of RTL-to-GDS. Each stage is saved (saves/*.enc) so a failure
#       can be resumed with restoreDesign instead of re-running everything.
# RUN : (csh, in VNC terminal) source ~/CADENCE/cshrc ; cd ~/cordic_pd_pipe ;
#       innovus -init innovus_pnr.tcl -log logs/innovus
# ============================================================================
set SCL      /home/install/SCLPDK_V3.0_KIT/scl180/stdcell/fs120/6M1L
set LEF_TECH $SCL/lef/scl18fs120_tech.lef
set LEF_STD  $SCL/lef/scl18fs120_std.lef
file mkdir reports_pnr saves outputs

proc stage {name} { puts "\n########## STAGE: $name ##########\n" }

# ---------------------------------------------------------------- 1. import
stage "1 IMPORT"
set init_verilog   outputs/cordic_processor_pipelined_netlist.v
set init_top_cell  cordic_processor_pipelined
set init_lef_file  [list $LEF_TECH $LEF_STD]
set init_mmmc_file mmmc.tcl
set init_pwr_net   VDD
set init_gnd_net   VSS
init_design
setDesignMode -process 180

# Connect every cell's power/ground pins to the VDD/VSS nets, whatever the
# library calls them (auto-detected from the LEF).
set PG_PINS [dbGet -u head.libCells.pgTerms.name]
puts "Library power/ground pin names: $PG_PINS"
foreach p $PG_PINS {
  if {[regexp -nocase {^(vss|gnd|vssd|vss!)} $p]} {
    globalNetConnect VSS -type pgpin -pin $p -inst * -override
  } else {
    globalNetConnect VDD -type pgpin -pin $p -inst * -override
  }
}
globalNetConnect VDD -type tiehi -inst *
globalNetConnect VSS -type tielo -inst *

# Routing-layer directions (auto-detected) -> choose ring/stripe/pin layers
proc ldir {l} { return [dbGet [dbGet -p head.layers.name $l].direction] }
set H_LAYER ""; set V_LAYER ""
foreach l {M5 M4 M3 M2} {
  if {[ldir $l] eq "Horizontal" && $H_LAYER eq ""} { set H_LAYER $l }
  if {[ldir $l] eq "Vertical"   && $V_LAYER eq ""} { set V_LAYER $l }
}
set PIN_H ""; set PIN_V ""
foreach l {M2 M3 M4} {
  if {[ldir $l] eq "Horizontal" && $PIN_H eq ""} { set PIN_H $l }
  if {[ldir $l] eq "Vertical"   && $PIN_V eq ""} { set PIN_V $l }
}
puts "Power layers: H=$H_LAYER V=$V_LAYER   Pin layers: H=$PIN_H V=$PIN_V"

# ---------------------------------------------------------------- 2. floorplan
stage "2 FLOORPLAN"
# aspect ratio 1.0, 60% core utilisation, 25um core-to-die margin for power rings
floorPlan -r 1.0 0.60 25 25 25 25

# Pins: inputs on the left edge, outputs on the right edge, evenly spread
set IN_PINS  [dbGet [dbGet -p top.terms.direction input].name]
set OUT_PINS [dbGet [dbGet -p top.terms.direction output].name]
setPinAssignMode -pinEditInBatch true
editPin -side Left  -layer $PIN_H -spreadType center -spacing 5 -pin $IN_PINS  -fixOverlap 1
editPin -side Right -layer $PIN_H -spreadType center -spacing 5 -pin $OUT_PINS -fixOverlap 1
setPinAssignMode -pinEditInBatch false
checkPinAssignment -outFile reports_pnr/pins.rpt
saveDesign saves/01_floorplan.enc

# ---------------------------------------------------------------- 3. power
stage "3 POWER PLAN"
addRing -nets {VDD VSS} -type core_rings -follow core \
        -layer [list top $H_LAYER bottom $H_LAYER left $V_LAYER right $V_LAYER] \
        -width 5 -spacing 2 -offset 3
addStripe -nets {VDD VSS} -layer $V_LAYER -direction vertical \
        -width 2 -spacing 2 -set_to_set_distance 60 -start_from left -start_offset 30
sroute -connect {corePin} -nets {VDD VSS} -corePinTarget {ring stripe}
saveDesign saves/02_power.enc

# ---------------------------------------------------------------- 4. placement
stage "4 PLACEMENT"
set ALL_CELLS [dbGet head.libCells.name]
set TIE_CELLS [lsearch -all -inline -regexp $ALL_CELLS {(?i)^tie}]
if {[llength $TIE_CELLS] > 0} {
  puts "Tie cells: $TIE_CELLS"
  setTieHiLoMode -cell $TIE_CELLS -maxFanout 8
}
setPlaceMode -place_global_place_io_pins false
place_opt_design
if {[llength $TIE_CELLS] > 0} { addTieHiLo }
timeDesign -preCTS -outDir reports_pnr/timing_preCTS
saveDesign saves/03_place.enc

# ---------------------------------------------------------------- 5. clock tree
stage "5 CTS"
create_ccopt_clock_tree_spec
ccopt_design
timeDesign -postCTS        -outDir reports_pnr/timing_postCTS
timeDesign -postCTS -hold  -outDir reports_pnr/timing_postCTS_hold
optDesign  -postCTS -hold
report_ccopt_clock_trees -file reports_pnr/clock_tree.rpt
report_ccopt_skew_groups -file reports_pnr/clock_skew.rpt
saveDesign saves/04_cts.enc

# ---------------------------------------------------------------- 6. routing
stage "6 ROUTING"
setNanoRouteMode -routeWithTimingDriven true -routeWithSiDriven true
routeDesign
setExtractRCMode -engine postRoute
setAnalysisMode -analysisType onChipVariation
optDesign -postRoute
optDesign -postRoute -hold
saveDesign saves/05_route.enc

# ---------------------------------------------------------------- 7. fillers
stage "7 FILLERS"
set FILL_CELLS [lsearch -all -inline -regexp $ALL_CELLS {(?i)^(feed|fill)}]
puts "Filler cells: $FILL_CELLS"
if {[llength $FILL_CELLS] > 0} { addFiller -cell $FILL_CELLS -prefix FILLER }
ecoRoute

# ---------------------------------------------------------------- 8. sign-off checks
stage "8 CHECKS + REPORTS"
verifyConnectivity -type all -report reports_pnr/connectivity.rpt
verify_drc -report reports_pnr/drc.rpt -limit 1000
verifyProcessAntenna -report reports_pnr/antenna.rpt
checkPlace reports_pnr/place_check.rpt

timeDesign -postRoute       -outDir reports_pnr/timing_final
timeDesign -postRoute -hold -outDir reports_pnr/timing_final_hold
report_timing -max_paths 5 > reports_pnr/critical_paths.rpt
report_power -outfile reports_pnr/power.rpt
reportGateCount -outfile reports_pnr/gate_count.rpt
summaryReport -noHtml -outfile reports_pnr/summary.rpt
report_area > reports_pnr/area.rpt

saveNetlist outputs/cordic_processor_pipelined_pnr.v
saveNetlist -includePowerGround -excludeLeafCell outputs/cordic_processor_pipelined_pnr_pg.v
write_sdf outputs/cordic_processor_pipelined_pnr.sdf
defOut -floorplan -netlist -routing outputs/cordic_processor_pipelined.def
saveDesign saves/06_final.enc

puts "\n================= INNOVUS DONE ================="
puts "Die box (um): [dbGet top.fPlan.box]"
puts "Core box (um): [dbGet top.fPlan.coreBox]"
