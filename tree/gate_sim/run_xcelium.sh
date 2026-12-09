#!/usr/bin/env bash
#
# Gate-level simulation of the post-route netlist.
#
#   ./run_xcelium.sh                                   # vectors_smoke.txt, GUI
#   ./run_xcelium.sh --vectors ../spectre/outputs/slice.txt --cycles 200 --batch
#   ./run_xcelium.sh --vectors ../../testvectors/dsm_outvec_test_250_1.txt \
#                    --cycles 1000000 --batch --no-waves
#
# NOTE on --cycles: gate_tb.sv defaults max_cycles to 128 even when a vector
# file is given, so without --cycles only the first 128 samples are simulated.
# Always pass it when the vector file is longer than that.
#
# --max-errors caps how many mismatches the testbench reports before it gives
# up (default 20, 0 for no cap). On a 1 M-sample stream an unbounded run would
# print a million $display lines, which costs hours and buries the first
# failure -- the one you actually want.
#
# The Xcelium log is named after --out, so a loop over several vector files
# leaves one log per run instead of overwriting a single one. --log overrides.
#
# --clock-ns sets the clock period (default 1, the SDC rate). The design is
# constrained at 1 ns in ../pnr/constraints/tree_encoder.sdc, so the default
# runs it at the rate it was built for; pass the same value to
# ../spectre/run_spectre.sh if you mean to diff the two output files.
#
# --cycles-per-vector is how many clock periods each sample is held. 1 (the
# default) is the rate the encoder is designed for and matches tree/spectre's
# default, so the two output files are diffable. 2 reproduces this testbench's
# pre-plusarg behaviour, which freezes the top-layer sequencing flop -- see the
# note in gate_tb.sv's apply_and_sample.
#
# THE NETLIST. ../pnr/tree_encoder.pnr.v is not simulatable. Innovus writes it
# with `saveNetlist -phys`, so it instantiates the physical-only cells --
# HDBLVT20_TAPSS, the FILLs, the DCAPs, the boundary CAPs -- whose Verilog
# model is an empty module; and ../run_flow.sh then adds VDD/VSS/VNW_N/VPW_P
# to every instance for LVS. xmelab rejects all of that:
#
#   xmelab: *E,CUVPOM (.../tree_encoder.pnr.v,NNNN|4): Port name 'VDD' of
#   instance 'gate_tb.dut.TAPSS_2' is invalid or has multiple connections
#
# So this script derives a logical netlist into ./sim_netlist/ first and
# elaborates that. --netlist <file> uses one you supply instead, e.g.
# ../pnr/tree_encoder.sim.v, which outputGen.tcl now writes directly with
# `saveNetlist -excludeLeafCell` on the next P&R run.
#
set -euo pipefail
# resolved before the cd, so --help can still read this file
self="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$0")"
mkdir -p outputs waves logs sim_netlist

design="tree_encoder"
vectors="./vectors_smoke.txt"
out="./outputs/${design}_gate_outputs.txt"
sdf="../pnr/${design}_WC.sdf"
netlist=""
log=""
cycles=""
cpv=""
maxerr=""
clockns=""
gui="+gui"
waves="+waves"

while [ $# -gt 0 ]; do
  case "$1" in
    --vectors)  vectors="$2"; shift 2 ;;
    --out)      out="$2";     shift 2 ;;
    --cycles)   cycles="$2";  shift 2 ;;
    --cycles-per-vector) cpv="$2"; shift 2 ;;
    --max-errors) maxerr="$2"; shift 2 ;;
    --clock-ns) clockns="$2"; shift 2 ;;
    --netlist)  netlist="$2"; shift 2 ;;
    --log)      log="$2";     shift 2 ;;
    --sdf)      sdf="$2";     shift 2 ;;
    --no-sdf)   sdf="";       shift ;;
    --batch)    gui="";       shift ;;
    --no-waves) waves="";     shift ;;
    -h|--help)  sed -n '2,46p' "$self"; exit 0 ;;
    --)         shift; break ;;
    *)          echo "unknown option: $1" >&2; exit 1 ;;
  esac
done

[ -f "$vectors" ] || { echo "error: no vector file at $vectors" >&2; exit 1; }

# One log per output file, so a loop over several vector files does not leave
# only the last run's log behind.
if [ -z "$log" ]; then
  log="./logs/$(basename "${out%.*}")_xrun.log"
fi

if [ -z "$netlist" ]; then
  netlist="./sim_netlist/${design}.sim.v"
  echo "== deriving a simulation netlist from ../pnr/${design}.pnr.v =="
  ./py ./make_sim_netlist.py "../pnr/${design}.pnr.v" -o "$netlist"
  echo
fi
[ -f "$netlist" ] || { echo "error: no netlist at $netlist" >&2; exit 1; }

args=(
  +access+rwc
  +xm64bit
  +xmstatus
  +xmtimescale+1ns/1ps
  +xmseq_udp_delay+20ps
  +xmoverride_timescale
  -v "$netlist"
  -v /tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/verilog/3.0/gf22nsdllogl20hdl116a.v
  -v /tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/verilog/rtl_primitives.v
  ./gate_tb.sv
  "+vectors=$vectors"
  "+out=$out"
  -xminitialize 0
  -log "$log"
)
[ -n "$gui" ]    && args+=("$gui")
[ -n "$waves" ]  && args+=("$waves")
[ -n "$sdf" ]    && args+=("+sdf=$sdf")
[ -n "$cycles" ] && args+=("+cycles=$cycles")
[ -n "$cpv" ]    && args+=("+cycles_per_vector=$cpv")
[ -n "$maxerr" ] && args+=("+max_errors=$maxerr")
if [ -n "$clockns" ]; then
  # the plusarg is in integer picoseconds; gate_tb.sv turns it back into time
  clkps="$(awk -v ns="$clockns" 'BEGIN { printf "%d", ns * 1000 + 0.5 }')"
  [ "$clkps" -gt 0 ] 2>/dev/null || { echo "error: --clock-ns $clockns is not a positive number of ns" >&2; exit 1; }
  args+=("+clk_period_ps=$clkps")
fi

echo "netlist : $netlist"
echo "vectors : $vectors"
echo "output  : $out"
echo "cycles  : ${cycles:-128 (gate_tb default)}"
echo "cyc/vec : ${cpv:-1 (gate_tb default)}"
echo "max err : ${maxerr:-20 (gate_tb default)}"
echo "clock   : ${clockns:-10} ns"
echo "log     : $log"
exec xrun "${args[@]}"
