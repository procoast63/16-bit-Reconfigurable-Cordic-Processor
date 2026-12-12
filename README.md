# 16-bit Reconfigurable CORDIC Processor — B.Tech FYP (NIT Silchar)

Jitamanyu Phukan, Kasish Sahu · Supervisor: Dr. S. K. Tripathy

One CORDIC datapath that computes cos, sin, atan, magnitude, multiply, divide, cosh, sinh,
exp, tanh, sigmoid, ReLU and leaky ReLU in 16-bit fixed point (Q2.14). Built twice, from the
same angle table: an **iterative** version (small, one result every 20–38 clocks) and a
**pipelined** version (large, one result every clock). Both are checked bit-for-bit against
a Python golden model.

## Results

| | Iterative | Pipelined |
|---|---|---|
| Verification (bit-exact vs. Python golden model) | 10,200 / 10,200 | 10,200 / 10,200 |
| Latency / throughput | 20–38 cycles per result | 39 cycles, **1 result per clock** |
| **FPGA** Artix-7 xc7a100t @ 100 MHz | 515 LUTs, 326 FFs, 0 DSP, WNS +1.99 ns | 1,994 LUTs, 1,769 FFs, 0 DSP, WNS +3.77 ns |
| **ASIC** SCL 180 nm, 100 MHz, SS corner (Genus + Innovus) | 1,629 cells, 0.057 mm², 5.1 mW | 10,679 cells, 0.37 mm², 41.1 mW |
| Post-route setup WNS | +52 ps | +35 ps (hold fixed with ECO) |
| Clock tree | 7 buffers, 326 sinks, skew 23 ps | 49 buffers, 2,127 sinks, skew 49 ps |
| Physical checks (Innovus) | 0 DRC, 0 antenna, connectivity clean | 0 DRC, 0 antenna, connectivity clean |
| Energy per result (@100 MHz) | ~1.0–2.0 nJ | ~0.41 nJ (**2.5–4.7× lower**) |

Report files: `03_fpga_vivado/reports/`, `04_asic_cadence/results/reports*`, `04_asic_cadence/pipelined/results/reports*`.
Layout snapshots for each stage: `05_docs/snapshots*/`.

> The SCL 180 nm PDK is under a foundry agreement, so layout outputs (GDS, DEF, SDF, gate-level netlists) are not published here. The scripts and reports are.

## Folder map (read top to bottom)

| Folder | What is inside | Status |
|---|---|---|
| `01_rtl/` | The hardware itself. **Only these files go to Vivado and Cadence.** | Done, verified |
| `01_rtl/common/cordic_rom.vh` | Shift amounts + angle table + constants, shared by every design. Auto-generated — never edit by hand | Generated |
| `01_rtl/iterative/` | `unified_cordic.v` (engine), `cordic_processor.v` (engine + activation FSM) | Done |
| `01_rtl/pipelined/` | `pipelined_cordic.v` (engine), `cordic_processor_pipelined.v` (2 engines in series) | Done |
| `01_rtl/chip/cordic_chip.v` | **Tapeout top**: wraps `cordic_processor` behind 42 pins (16-bit in/out buses), reset synchronizer, registered I/O | Done, verified through its pins |
| `02_verification/` | Everything that proves the RTL is right. Never synthesized | Done |
| `02_verification/golden_model/` | `cordic_golden.py` (bit-true reference), `fixedpoint.py` (Q-format rounding) | Done |
| `02_verification/generators/` | Scripts that write the ROM and the test-vector files from the golden model | Done |
| `02_verification/testbenches/` | One self-checking testbench per design, split iterative / pipelined | Done |
| `02_verification/run_all_sims.bat` | Double-click: regenerates everything and runs all 4 testbenches | Done |
| `02_verification/sim_work/` | Created by the script: vector files, logs, `.vcd` waveforms (safe to delete) | Generated |
| `03_fpga_vivado/` | Vivado scripts (`vivado_iterative.tcl`, `vivado_pipelined.tcl`) and reports for Artix-7 (Nexys 4 DDR) | Done, timing met at 100 MHz |
| `04_asic_cadence/` | Genus synthesis + Innovus place-and-route scripts and reports (SCL 180 nm), iterative and pipelined | Done, timing met at 100 MHz (SS corner) |
| `05_docs/` | Layout snapshots per flow stage, literature review | Reference |
| `99_archive/` | Old 12-bit prototype and earlier experiments. Kept for history; not used | Frozen |

## Side-by-side: iterative vs pipelined

| | Iterative | Pipelined |
|---|---|---|
| Engine file | `unified_cordic.v` | `pipelined_cordic.v` |
| Processor file | `cordic_processor.v` | `cordic_processor_pipelined.v` |
| Hardware | 1 shift-add stage, reused every clock | 18 stages, one per micro-rotation |
| Shifters | Variable (barrel shifter, up to 16 places) | Fixed per stage (just wiring) |
| Control | `start` / `busy` / `done` handshake + FSM | `in_valid` / `out_valid`, no FSM, no stalls |
| Engine latency | 17 clocks (19 hyperbolic) incl. load | 19 clocks for every mode |
| Processor latency | 20 clk (cosh/sinh/exp/RAW), 38 clk (tanh/sigmoid), 1 clk (ReLU) | 39 clk for every op |
| Throughput | 1 result per latency | 1 result per clock |
| Generic gates (Yosys, tech-independent) | engine 1,231 · processor 2,132 | engine 12,149 · processor 25,195 |
| Verification | 10,200/10,200 bit-exact (engine), 10,200/10,200 (processor) | same vector files, same result |

## Operations

Engine (`coord`, `vectoring`): 0 linear (multiply / divide), 1 circular (cos·sin / atan·magnitude),
2 hyperbolic (cosh·sinh / atanh·ln); rotation drives z→0, vectoring drives y→0.
Pipelined engine only: `coord = 3` is a pass-through lane.

Processor (`op`): 0 RAW engine access, 1 cosh, 2 sinh, 3 exp, 4 tanh, 5 sigmoid, 6 ReLU, 7 leaky ReLU (slope 1/16).
Valid input range: |x| ≤ 1.118 for hyperbolic functions (clamped), exp saturates above ≈0.69,
sigmoid accepts the full ±2 range.

## How to run

1. Simulation: double-click `02_verification\run_all_sims.bat` (needs python + numpy, iverilog, vvp).
   Every block must end in `RESULT: ALL PASS`.
2. Vivado (GUI Tcl Console, or Vivado Tcl Shell) → `cd E:/cordic_fyp/03_fpga_vivado` → `source vivado_iterative.tcl` (or `vivado_pipelined.tcl`).
3. If you change width or iterations, edit the numbers in step [1/7] and [2/7] of the .bat, re-run,
   and change `localparam WIDTH` in the testbenches to match.
