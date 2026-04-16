# Dynamic Element Matching (DEM) Encoder

This repository implements a Tree-Structure DEM encoder as well as a Data Weighted Averaging (DWA) DEM encoder in order to compare area, power, and timing between the two.


# RTL Simulation

### Requirements

Icarus Verilog (`iverilog` and `vvp` commands) and GTKWave (`gtkwave` command) are necessary to run the RTL simulations and view the waveforms.

### Steps

In the synthesis folder of either encoder (`tree/syn/` or `dwa/syn/`), run `sh compile_and_run.sh`. This will compile the verilog source code, run the testbench (`verilog/encoder_tb`), and open the resulting waveform in GTKWave.


# Synthesis

### Requirements

Synopsys DC Compiler is required to synthesize the RTL.

### Steps

In the synthesis folder of either encoder (`tree/syn/` or `dwa/syn/`), run `<insert cmd here>` to open the Synopsys DC Compiler shell and then `source run_dc.tcl` to run synthesis.


# Place and Route

### Requirements

Cadence Innovus is required to run the full backend flow.

### Steps

In the place and route folder of either encoder (`tree/pnr/` or `dwa/pnr/`), run `<insert cmd here>` to open Innovus and then `source innovus.tcl` to run all TCL scripts that represent each step of the backend flow.
