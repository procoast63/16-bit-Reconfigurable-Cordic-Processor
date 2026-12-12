# CORDIC FYP: final status (Dec 2026) and PD learning hand-off

Note: the Project instructions above describe the older Sky130/OpenLane plan. The project actually finished on Cadence + SCL 180 nm, as below.

## What was built and verified
- 16-bit (Q2.14) six-mode CORDIC engine (Walther unified form: linear/circular/hyperbolic x rotation/vectoring), hyperbolic repeats i=4,13; function layer: cosh, sinh, exp, tanh, sigmoid=(1+tanh(a/2))/2, ReLU, leaky ReLU (1/16); input clamp |x|<=1.118.
- Python bit-true golden model generates the ROM (cordic_rom.vh) and test vectors; run_all_sims.bat reruns everything.
- Iterative processor (FSM IDLE/PASS1/PASS2; latency 20/38/1 core, 23/41/3 at chip pins) inside 42-pin cordic_chip wrapper (registered I/O, 2-flop reset sync).
- Pipelined processor: engine A (18 stages, hyperbolic/RAW) + engine B (18 stages, linear vectoring divide); latency 39, 1 op/clock.
- All levels 10,200/10,200 bit-exact vs golden model (1,800 RAW + 1,200 per function x 7). Arithmetic accuracy 4–9 LSB max vs exact.

## FPGA (Vivado, xc7a100tcsg324-1, 100 MHz constraint, no board)
- Iterative: 515 LUT, 326 FF, WNS +1.985 ns (~125 MHz), 0.106 W. Pipelined: 1,994 LUT, 1,769 FF (56 SRL primitives), WNS +3.766 ns (~160 MHz), 0.213 W.

## ASIC (Genus 20.1 + Innovus 20.1, SCL 180 nm fs120 6M1L, setup SS 1.62 V 125 C, hold FF, 100 MHz)
- Synthesis: iterative core 38,168 um2 / 229 FF; iterative chip 46,523 um2 / 326 FF; pipelined 267,291 um2 / 2,127 FF.
- Layout: iterative die 333.2 x 324.8 um (0.108 mm2), 5.14 mW, setup +41 ps, hold +30 ps. Pipelined die 719.0 x 716.8 um (0.515 mm2), 41.13 mW, setup +35 ps, hold +15 ps. Both: 0 routing DRC / connectivity / antenna; GDSII written.
- Pipelined hold closure: 1,766 hold paths after CTS -> 420 after route -> 97 -> 83 -> targeted ECO (delay cells) -> 0. Cause: engine A->B direct reg-to-reg paths, 0.3 ns uncertainty applied to hold, plus a -0.32 ns source insertion delay on the launch clock in the report (not investigated).
- Comparison: pipelined = 4.8x die, 8x power, 23–41x throughput, 0.41 nJ/op vs 1.18–2.11 nJ/op.

## Not done (stated as limitations)
- Gate-level simulation with SDF: scripts ready (04_asic_cadence/gls), but Xcelium 20.09 and Incisive 15.2 both crash at time 0 on the lab machine (Rocky 8.10). Conformal LEC not found on PATH.
- Foundry DRC/LVS, pad ring, QRC extraction + Tempus sign-off, IR/EM, 65 nm synthesis, FPGA board test.

## Files
- Everything in E:\cordic_fyp (01_rtl, 02_verification, 03_fpga_vivado, 04_asic_cadence, 05_docs). Final report FYP_Final_Report_CORDIC.docx and slides FYP_Final_PPT_CORDIC.pptx in 05_docs.
- Lab: cad5@vlsi32 (192.168.138.250), ~/cordic_pd and ~/cordic_pd_pipe; tools need `csh; source ~/CADENCE/cshrc`.
