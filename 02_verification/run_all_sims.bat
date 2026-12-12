@echo off
REM run_all_sims.bat — regenerates the ROM + golden vectors and runs ALL FOUR testbenches.
REM WHAT: (1) writes 01_rtl\common\cordic_rom.vh from the Python model, (2) writes the vector
REM       files, (3) compiles + runs iterative engine, iterative processor, pipelined engine,
REM       pipelined processor, plus the demo waveform. All outputs/VCDs go into sim_work\.
REM WHY : one double-click reproduces every verification number in the report. Needs python
REM       (with numpy), iverilog and vvp on PATH. Run from anywhere: paths are script-relative.
setlocal
set "VER=%~dp0"
set "ROOT=%VER%.."
set "RTL=%ROOT%\01_rtl"
set "TB=%VER%testbenches"
set "PYTHONPATH=%VER%golden_model;%VER%generators"
if not exist "%VER%sim_work" mkdir "%VER%sim_work"
pushd "%VER%sim_work"

echo.
echo ===== [1/8] Generating cordic_rom.vh (WIDTH=16, Q2.14, 16 iterations) =====
python "%VER%generators\gen_cordic_rom.py" --width 16 --frac 14 --iters 16 --out "%RTL%\common\cordic_rom.vh"
if errorlevel 1 goto :fail

echo ===== [2/8] Generating golden test vectors =====
python "%VER%generators\gen_engine_vectors.py" --width 16 --frac 14 --iters 16 --per-config 1700
if errorlevel 1 goto :fail
python "%VER%generators\gen_processor_vectors.py" --width 16 --frac 14 --iters 16
if errorlevel 1 goto :fail

echo ===== [3/8] ITERATIVE engine  (unified_cordic.v) =====
iverilog -g2001 -I "%RTL%\common" -o sim_iter_engine.vvp "%TB%\iterative\tb_unified_cordic.v" "%RTL%\iterative\unified_cordic.v"
if errorlevel 1 goto :fail
vvp sim_iter_engine.vvp

echo ===== [4/8] ITERATIVE processor  (cordic_processor.v) =====
iverilog -g2001 -I "%RTL%\common" -o sim_iter_proc.vvp "%TB%\iterative\tb_cordic_processor.v" "%RTL%\iterative\cordic_processor.v" "%RTL%\iterative\unified_cordic.v"
if errorlevel 1 goto :fail
vvp sim_iter_proc.vvp

echo ===== [5/8] PIPELINED engine  (pipelined_cordic.v) =====
iverilog -g2001 -I "%RTL%\common" -o sim_pipe_engine.vvp "%TB%\pipelined\tb_pipelined_cordic.v" "%RTL%\pipelined\pipelined_cordic.v"
if errorlevel 1 goto :fail
vvp sim_pipe_engine.vvp

echo ===== [6/8] PIPELINED processor  (cordic_processor_pipelined.v) =====
iverilog -g2001 -I "%RTL%\common" -o sim_pipe_proc.vvp "%TB%\pipelined\tb_cordic_processor_pipelined.v" "%RTL%\pipelined\cordic_processor_pipelined.v" "%RTL%\pipelined\pipelined_cordic.v"
if errorlevel 1 goto :fail
vvp sim_pipe_proc.vvp

echo ===== [7/8] CHIP top for tapeout  (cordic_chip.v, driven through its pins) =====
iverilog -g2001 -I "%RTL%\common" -o sim_chip.vvp "%TB%\chip\tb_cordic_chip.v" "%RTL%\chip\cordic_chip.v" "%RTL%\iterative\cordic_processor.v" "%RTL%\iterative\unified_cordic.v"
if errorlevel 1 goto :fail
vvp sim_chip.vvp

echo ===== [8/8] Demo waveform for slides  (4 hand-picked runs) =====
iverilog -g2001 -I "%RTL%\common" -o sim_demo.vvp "%TB%\iterative\tb_demo_waveform.v" "%RTL%\iterative\unified_cordic.v"
if errorlevel 1 goto :fail
vvp sim_demo.vvp

echo.
echo DONE. Waveforms (.vcd) are in %VER%sim_work
echo Open the demo one with:  gtkwave sim_work\wave_demo.vcd testbenches\iterative\demo_view.gtkw
popd
endlocal
pause
exit /b 0

:fail
echo.
echo *** STOPPED: the step above failed. Copy the error text and paste it back. ***
popd
endlocal
pause
exit /b 1
