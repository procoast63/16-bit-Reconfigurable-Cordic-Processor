# ============================================================================
# snapshots.tcl -- auto-capture layout pictures of every PnR stage (Innovus GUI)
# WHAT: restores each saved stage (floorplan -> signoff) and dumps images:
#       floorplan, power plan, placement, clock tree, routing, each metal layer
#       separately, zoomed cell detail and I/O pin close-up -> snapshots/*.gif
# WHY : standard figures for the report/PPT, reproducible, no manual clicking.
# RUN : inside VNC:  innovus -log logs/shots   then at prompt:  source snapshots.tcl
# ============================================================================
file mkdir snapshots
set LAYERS {GC M1 V2 M2 V3 M3 V4 M4 V5 M5 TOP_V TOP_M}
set METALS {M1 M2 M3 M4 M5 TOP_M}

proc shot {name} {
  catch {redraw}
  if {[catch {dumpToGIF snapshots/$name.gif} err]} {
    puts "!! could not save $name : $err"
  } else { puts ">> saved snapshots/$name.gif" }
}
proc show_layers {list} {
  global LAYERS
  foreach l $LAYERS { catch {setLayerPreference $l -isVisible 0} }
  foreach l $list   { catch {setLayerPreference $l -isVisible 1} }
}
proc load_stage {enc} {
  catch {freeDesign}
  restoreDesign saves/$enc.dat cordic_processor_pipelined
  catch {win}
  show_layers $::LAYERS
  deselectAll
  fit
}

# ---- 1. floorplan: die, core rows, I/O pins --------------------------------
load_stage 01_floorplan.enc
setDrawView fplan;  fit;  shot 01_floorplan
set BOX [dbGet top.fPlan.box]
set W [lindex $BOX 0 2]; set H [lindex $BOX 0 3]
zoomBox 0 [expr $H*0.30] [expr $W*0.25] [expr $H*0.70]; shot 01b_io_pins_closeup

# ---- 2. power plan: rings, stripes, followpin rails -----------------------
load_stage 02_power.enc
setDrawView place;  fit;  shot 02_powerplan
zoomBox 0 0 [expr $W*0.25] [expr $H*0.25]; shot 02b_powerring_corner

# ---- 3. placement: standard cells -----------------------------------------
load_stage 03_place.enc
setDrawView place;  fit;  shot 03_placement_with_power
show_layers {};  fit;  shot 03b_placement_cells_only
setDrawView amoeba; fit; shot 03c_placement_amoeba

# ---- 4. clock tree: highlight all clock nets -------------------------------
load_stage 04_cts.enc
setDrawView place
show_layers {}
foreach n [dbGet [dbGet -p top.nets.isClock 1].name] { catch {selectNet $n} }
fit;  shot 04_clock_tree
deselectAll

# ---- 5. detailed routing ---------------------------------------------------
load_stage 05_route.enc
setDrawView place;  fit;  shot 05_routed

# ---- 6. final signoff layout + per-layer views ----------------------------
load_stage 07_signoff.enc
setDrawView place;  fit;  shot 06_final_layout
foreach m $METALS {
  show_layers [list $m]
  fit;  shot 07_layer_$m
}
show_layers $LAYERS
zoomBox [expr $W*0.45] [expr $H*0.45] [expr $W*0.55] [expr $H*0.55]; shot 08_zoom_cells_routing
show_layers {}
zoomBox [expr $W*0.45] [expr $H*0.45] [expr $W*0.55] [expr $H*0.55]; shot 08b_zoom_cells_only
show_layers $LAYERS
fit

puts "\n================= SNAPSHOTS DONE ================="
puts [glob -nocomplain snapshots/*.gif]
