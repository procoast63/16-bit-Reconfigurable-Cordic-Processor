#!/bin/bash
# ============================================================================
# run_gls.sh -- gate-level simulation of the ROUTED iterative chip (Cadence Xcelium)
# WHAT: runs the same 10,200-vector, pins-only, bit-exact testbench used for the RTL on
#       the post-layout netlist three times: (1) zero delay, (2) SS delays from SDF,
#       (3) FF delays from SDF, with all cell timing checks (setup/hold) enabled.
# WHY : proves the layout netlist (with clock buffers, hold-fix cells, resizing) still
#       computes exactly what the RTL did, at both timing corners, with no timing-check
#       violations -- closing "how do you know the routed design works?".
# RUN : (after source ~/CADENCE/cshrc) cd ~/cordic_pd/gls ; bash run_gls.sh
# ============================================================================
SCL=/home/install/SCLPDK_V3.0_KIT/scl180/stdcell/fs120/6M1L
LIBV=$SCL/verilog/vcs_sim_model/tsl18fs120_scl.v
[ -f "$LIBV" ] || { echo "ERROR: $LIBV not found"; exit 1; }
CELLS="-v $LIBV"
echo "Cell library: $LIBV"
# --- simulator: Incisive 15.2 (irun) by default; Xcelium 20.09 crashes on this OS ---
#     to try Xcelium instead:  SIMTOOL=xrun bash run_gls.sh
SIMTOOL=${SIMTOOL:-irun}
if [ "$SIMTOOL" = "irun" ]; then
  XRUN=$(command -v irun)
  [ -z "$XRUN" ] && [ -x /home/install/INCISIVE152/tools/bin/irun ] && XRUN=/home/install/INCISIVE152/tools/bin/irun
else
  XC=/home/install/XCELIUM2009; unset CDS_AUTO_64BIT; unset LD_LIBRARY_PATH
  XRUN=$XC/tools/bin/64bit/xrun
fi
[ -n "$XRUN" ] && [ -x "$XRUN" ] || { echo "ERROR: $SIMTOOL not found. Paste: ls /home/install/INCISIVE152/tools/bin | head"; exit 1; }
echo "simulator: $XRUN"
NET=../outputs/cordic_chip_gls.v
# testbench copy without the waveform dump (a full gate-level VCD would be several GB)
# tb_cordic_chip_gls.v is a prepared gate-level copy of the RTL testbench (same checks)
[ -f tb_cordic_chip_gls.v ] || { echo 'ERROR: copy tb_cordic_chip_gls.v here'; exit 1; }
grep -n 'cordic_chip.*dut' tb_cordic_chip_gls.v
COMMON="-clean -timescale 1ns/1ps -access +r -nowarn CUVWSP -nowarn SDFNEP tb_cordic_chip_gls.v $NET $CELLS -top tb_cordic_chip"

echo "### 1/3 zero-delay (functional) ###"
$XRUN $COMMON -nospecify -notimingchecks -l gls_zero.log > gls_zero.out 2>&1 || { echo "sim FAILED (zero). Last lines:"; tail -25 gls_zero.out; exit 1; }
echo "### 2/3 SS corner (slow, setup) ###"
$XRUN $COMMON -sdf_cmd_file sdf_ss.cmd -sdf_verbose -l gls_ss.log > gls_ss.out 2>&1 || { echo "sim FAILED (ss). Last lines:"; tail -25 gls_ss.out; exit 1; }
echo "### 3/3 FF corner (fast, hold) ###"
$XRUN $COMMON -sdf_cmd_file sdf_ff.cmd -sdf_verbose -l gls_ff.log > gls_ff.out 2>&1 || { echo "sim FAILED (ff). Last lines:"; tail -25 gls_ff.out; exit 1; }

echo; echo "================= GLS SUMMARY ================="
for m in zero ss ff; do
  echo "--- $m ---"
  grep -E "RESULT|PASS|FAIL|mismatch|timeouts" gls_$m.log | tail -4
  echo "timing-check violations: $(grep -c -i 'Timing violation' gls_$m.log)"
  echo "SDF annotation: $(grep -i -E 'Annotation completed|annotated' gls_$m.log | tail -1)"
done
