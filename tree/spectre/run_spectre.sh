#!/usr/bin/env bash
#
# Post-layout Spectre run for tree_encoder.
#
#   ./run_spectre.sh                                     # 200 samples, 0.8 V
#   ./run_spectre.sh --vectors ../../testvectors/dsm_outvec_test_250_1.txt
#   ./run_spectre.sh --start 10000 --count 500           # a slice further in
#   ./run_spectre.sh --vdd 0.72 --section ssg_post       # SSG corner
#   ./run_spectre.sh --cycles-per-vector 2               # gate_tb's old
#                                                        # 2-clock rate
#   ./run_spectre.sh --clock-ns 1                        # the 1 ns clock the
#                                                        # design is built for
#   ./run_spectre.sh --extracted                         # cell interiors with
#                                                        # parasitics too
#   ./run_spectre.sh --sample-only                       # re-read the last
#                                                        # raw file, no re-sim:
#                                                        # checks AND power, free
#
# --clock-ns sets the stimulus clock (default 10). The design is constrained
# at 1 ns in ../pnr/constraints/tree_encoder.sdc, so --clock-ns 1 is the only way
# to MEASURE it at its real rate rather than project to it -- and the
# transient is ten times shorter, so it is also the cheaper run. Everything
# downstream follows: the stimulus, the sampling instant and the power window.
#
# Power is reported twice: as measured at the stimulus clock, and projected
# to the 1 ns clock the design is constrained at in
# ../pnr/constraints/tree_encoder.sdc. --target-clock-ns changes that, 0 skips it.
#
# The testvectors/ files hold 1,000,000 samples each. Simulating all of one is
# 10 ms of transient at one clock per sample: not feasible post-layout.
# --count takes a window; the gate-level run covers the full stream.
#
# This is dwa/spectre/run_spectre.sh with the tree_encoder names, the
# tree_encoder timing contract (reset released at 30 ns, two idle clocks, first
# vector at 60 ns) and one extra step: check_tb_ports.py, which compares the
# DSPF's .SUBCKT port order against the testbench's positional XDUT line. The
# dwa flow verified that order by hand; here it has never been seen, so it is
# checked on every run.
#
set -euo pipefail
# resolved before the cd, so --help can still read this file
self="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$0")"

vectors="../../testvectors/dsm_outvec_test_250_1.txt"
vdd="0.8"
dspf="../extraction/tree_encoder.dspf"
start=0
count=200
cpv=1
clockns=10
targetclk=1.0   # the SDC period; measure_power.py projects to it
sample_only=0
section="tt_post"
liblvs="/tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/netlists/lvs/gf22nsdllogl20hdl116a.lvs"
modelsdir="/tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1/Models/Spectre/models"
# The library ships StarRC-extracted per-cell netlists, one .spx per cell per
# corner. --extracted uses them instead of the ideal LVS cells, which is the
# only way the cell interiors get any parasitics at all: the design DSPF has
# none, because Quantus was handed a LEF abstract that has no geometry inside
# a cell. See the Power section of README.md.
extracted=0
extdir=""
extroot="/tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/netlists/extracted"

while [ $# -gt 0 ]; do
  case "$1" in
    --vectors)            vectors="$2"; shift 2 ;;
    --vdd)                vdd="$2";     shift 2 ;;
    --dspf)               dspf="$2";    shift 2 ;;
    --start)              start="$2";   shift 2 ;;
    --count)              count="$2";   shift 2 ;;
    --cycles-per-vector)  cpv="$2";     shift 2 ;;
    --clock-ns)           clockns="$2";  shift 2 ;;
    --target-clock-ns)    targetclk="$2"; shift 2 ;;
    --section)            section="$2"; shift 2 ;;
    --lib)                liblvs="$2";  shift 2 ;;
    --models-dir)         modelsdir="$2"; shift 2 ;;
    --extracted)          extracted=1;  shift ;;
    --extracted-dir)      extdir="$2"; extracted=1; shift 2 ;;
    --extracted-root)     extroot="$2"; shift 2 ;;
    --sample-only)        sample_only=1; shift ;;
    -h|--help)            sed -n '2,39p' "$self"; exit 0 ;;
    --)                   shift; break ;;
    *)                    echo "unknown option: $1" >&2; exit 1 ;;
  esac
done

# measure_power.py only prints a different caveat; the cells themselves
# are swapped further down.
extractedflag=""
[ "$extracted" = 1 ] && extractedflag="--extracted"

# --sample-only re-reads an existing raw file, so it needs neither of these.
if [ "$sample_only" != 1 ]; then
  [ -f "$vectors" ] || { echo "error: no vector file at $vectors" >&2; exit 1; }
  if [ ! -f "$dspf" ]; then
    echo "error: no DSPF at $dspf" >&2
    echo "       run tree/extraction/run_quantus.sh first, or pass --dspf" >&2
    exit 1
  fi
fi

mkdir -p logs psf outputs

# -raw means different things per format: psfascii / psfbin write a DIRECTORY
# of per-analysis files, nutascii writes a single FILE. Handing nutascii a path
# that is already a directory gives
#   ERROR (CMI-2011): Unable to open the raw file `./psf'.
raw="./psf/tree_encoder.raw"

# Cadence tool setup puts its own bundled libpython on LD_LIBRARY_PATH, which
# makes the system python3 link against a mismatched libpython:
#   python3: symbol lookup error: python3: undefined symbol: _Py_LegacyLocaleDetected
# Spectre still needs that variable, so drop it only for the Python steps.
# Override the interpreter with PYTHON=... if the default is not the one you want.
py() { ./py "$@"; }

if ! py -c 'import sys; sys.exit(0)' 2>/dev/null; then
  echo "error: '${PYTHON:-python3}' does not run even with LD_LIBRARY_PATH cleared." >&2
  echo "       Set PYTHON to a working interpreter, e.g." >&2
  echo "         PYTHON=/usr/bin/python3 ./run_spectre.sh ..." >&2
  exit 1
fi

# Re-read the raw file from a previous run. Nothing is rebuilt and spectre is
# not started, so a sampling bug costs nothing to retry.
if [ "$sample_only" = 1 ]; then
  [ -f "$raw" ] || { echo "error: no raw file at $raw to sample" >&2; exit 1; }
  [ -f outputs/slice.txt ] || { echo "error: no outputs/slice.txt from a previous run" >&2; exit 1; }
  echo "== sampling therm_out (no re-simulation) =="
  rc=0
  py ./sample_outputs.py "$raw" --vectors outputs/slice.txt --vdd "$vdd" \
    --cycles-per-vector "$cpv" --clk-period-ns "$clockns" \
    --out outputs/tree_encoder_spectre_outputs.txt || rc=$?
  echo
  echo "== measuring power =="
  py ./measure_power.py "$raw" --vectors outputs/slice.txt --vdd "$vdd" \
    --cycles-per-vector "$cpv" --clk-period-ns "$clockns" \
  --target-clock-ns "$targetclk" $extractedflag \
    --per-sample outputs/power_per_sample.txt || true
  exit "$rc"
fi

# The cell netlist redefines device subcircuits the PDK models own, which is
# fatal to Spectre. Strip them once; the result only changes when the library
# or this script does.
if [ ! -f cells.prepped.lvs ] \
   || [ "$liblvs" -nt cells.prepped.lvs ] \
   || [ prep_cell_netlist.py -nt cells.prepped.lvs ]; then
  echo "== preparing cell netlist =="
  [ -f "$liblvs" ] || { echo "error: no library netlist at $liblvs" >&2; exit 1; }
  py ./prep_cell_netlist.py "$liblvs" cells.prepped.lvs --models-dir "$modelsdir"
  echo
else
  echo "== cell netlist up to date (cells.prepped.lvs) =="
  echo
fi

# The RC corner of the extracted cells follows the device corner from
# --section, so the two cannot be mixed by accident.
if [ "$extracted" = 1 ] && [ -z "$extdir" ]; then
  case "$section" in
    ss*) extdir="$extroot/fdsoiss" ;;
    ff*) extdir="$extroot/fdsoiff" ;;
    tt*) extdir="$extroot/fdsoitt" ;;
    *)   echo "error: cannot map section '$section' to an extracted corner." >&2
         echo "       Pass --extracted-dir explicitly." >&2
         exit 1 ;;
  esac
fi

# --lib is what lets the patcher reorder each instance's pins into the
# library's .subckt order. Quantus writes LEF order, which does not match, and
# a positional bind then puts the well node on the cell's VDD port.
echo "== patching DSPF (pin order + well pins) =="
py ./patch_dspf.py "$dspf" tree_encoder.sim.dspf --lib "$liblvs"

# The DUT is bound POSITIONALLY in tree_encoder_tb.scs, so a re-extraction that
# reorders the top-level ports gives a transient that runs to completion with
# silently wrong outputs. Nothing in Spectre catches that; this does.
echo
echo "== checking DUT port order =="
py ./check_tb_ports.py tree_encoder.sim.dspf tree_encoder_tb.scs || {
  echo "   refusing to simulate against a mismatched port order." >&2
  exit 1
}


# Needs the patched DSPF, to include only the cell types actually instantiated
# -- 18 files rather than the library's 1463. Refuses to write if any .spx
# port order differs from the .lvs order patch_dspf.py just bound against.
cellfile="cells.prepped.lvs"
if [ "$extracted" = 1 ]; then
  echo
  echo "== building extracted cell netlist =="
  py ./gen_extracted_cells.py tree_encoder.sim.dspf cells.extracted.lvs \
    --dir "$extdir" --lib "$liblvs" --models-dir "$modelsdir"
  cellfile="cells.extracted.lvs"
fi
perl -pi -e "s/^(\.include \")cells\.[A-Za-z]+\.lvs/\${1}${cellfile}/" tree_encoder_tb.scs
echo "   cell netlist: ${cellfile}"

echo
echo "== generating stimulus =="
py ./gen_stimulus.py "$vectors" stimulus.scs \
  --vdd "$vdd" --start "$start" --count "$count" \
  --cycles-per-vector "$cpv" --clk-period-ns "$clockns" \
  --emit-vectors "outputs/slice.txt"

# gen_stimulus.py records the stop time it needs; keep the netlist in step.
stop_ns="$(sed -n 's#^// stop_ns = ##p' stimulus.scs)"
[ -n "$stop_ns" ] || { echo "error: no stop_ns marker in stimulus.scs" >&2; exit 1; }
perl -pi -e "s/\bstop=[0-9.]+n\b/stop=${stop_ns}n/" tree_encoder_tb.scs
echo "   tran stop set to ${stop_ns} ns"

# Supplies follow --vdd; the stimulus levels already do.
perl -pi -e "s/^(parameters vdd_val=).*/\${1}${vdd}/" tree_encoder_tb.scs

# Model corner. The _post suffix matters as much as the process letters: it
# tells the models the netlist already carries extracted parasitics.
case "$section" in
  *_post) ;;
  *) echo "warning: section '$section' is not a _post section. With a DSPF" >&2
     echo "         that double-counts parasitics -- did you mean ${section}_post?" >&2 ;;
esac
perl -pi -e "s/(design_wrapper\.lib\.scs\" section=)\S+/\${1}${section}/" tree_encoder_tb.scs
echo "   model section: ${section}"

echo
echo "== running spectre =="
spectre tree_encoder_tb.scs \
  -format nutascii \
  -raw "$raw" \
  +log ./logs/tree_encoder_spectre.log \
  "$@"

echo
echo "== sampling therm_out =="
py ./sample_outputs.py "$raw" --vectors outputs/slice.txt --vdd "$vdd" \
  --cycles-per-vector "$cpv" --clk-period-ns "$clockns" \
    --out outputs/tree_encoder_spectre_outputs.txt || {
    echo "   sampling failed -- raw data is still at $raw" >&2
  }

echo
echo "== measuring power =="
# The supply current has been saved all along (`save Vvdd:p` in the testbench);
# this reads it. Does not re-simulate, so it costs nothing to re-run.
py ./measure_power.py "$raw" --vectors outputs/slice.txt --vdd "$vdd" \
  --cycles-per-vector "$cpv" --clk-period-ns "$clockns" \
  --target-clock-ns "$targetclk" $extractedflag \
  --per-sample outputs/power_per_sample.txt || {
    echo "   power measurement failed -- raw data is still at $raw" >&2
  }

echo
echo "raw data : $raw"
echo "log      : ./logs/tree_encoder_spectre.log"
echo "sampled  : outputs/tree_encoder_spectre_outputs.txt"
echo "power    : outputs/power_per_sample.txt"
echo
echo "Compare against the gate-level run on the identical slice:"
echo "  ../gate_sim/run_xcelium.sh --batch --no-waves --clock-ns $clockns \\"
echo "      --vectors $PWD/outputs/slice.txt --cycles $count \\"
echo "      --cycles-per-vector $cpv \\"
echo "      --out $PWD/outputs/slice_gate.txt"
echo "  diff outputs/slice_gate.txt outputs/tree_encoder_spectre_outputs.txt"
