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
# --cycles-per-vector is how many clock periods each sample is held. 1 (the
# default) is the rate the encoder is designed for and matches tree/spectre's
# default, so the two output files are diffable. 2 reproduces this testbench's
# pre-plusarg behaviour, which freezes the top-layer sequencing flop -- see the
# note in gate_tb.sv's apply_and_sample.
#
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p outputs waves logs

vectors="./vectors_smoke.txt"
out="./outputs/tree_encoder_gate_outputs.txt"
sdf="../pnr/tree_encoder_WC.sdf"
cycles=""
cpv=""
gui="+gui"
waves="+waves"

while [ $# -gt 0 ]; do
  case "$1" in
    --vectors)  vectors="$2"; shift 2 ;;
    --out)      out="$2";     shift 2 ;;
    --cycles)   cycles="$2";  shift 2 ;;
    --cycles-per-vector) cpv="$2"; shift 2 ;;
    --sdf)      sdf="$2";     shift 2 ;;
    --no-sdf)   sdf="";       shift ;;
    --batch)    gui="";       shift ;;
    --no-waves) waves="";     shift ;;
    -h|--help)  sed -n '2,19p' "$0"; exit 0 ;;
    --)         shift; break ;;
    *)          echo "unknown option: $1" >&2; exit 1 ;;
  esac
done

[ -f "$vectors" ] || { echo "error: no vector file at $vectors" >&2; exit 1; }

args=(
  +access+rwc
  +xm64bit
  +xmstatus
  +xmtimescale+1ns/1ps
  +xmseq_udp_delay+20ps
  +xmoverride_timescale
  -v ../pnr/tree_encoder.pnr.v
  -v /tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/verilog/3.0/gf22nsdllogl20hdl116a.v
  -v /tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/verilog/rtl_primitives.v
  ./gate_tb.sv
  "+vectors=$vectors"
  "+out=$out"
  -xminitialize 0
  -log ./logs/tree_encoder_xrun.log
)
[ -n "$gui" ]    && args+=("$gui")
[ -n "$waves" ]  && args+=("$waves")
[ -n "$sdf" ]    && args+=("+sdf=$sdf")
[ -n "$cycles" ] && args+=("+cycles=$cycles")
[ -n "$cpv" ]    && args+=("+cycles_per_vector=$cpv")

echo "vectors : $vectors"
echo "output  : $out"
echo "cycles  : ${cycles:-128 (gate_tb default)}"
echo "cyc/vec : ${cpv:-1 (gate_tb default)}"
exec xrun "${args[@]}"
