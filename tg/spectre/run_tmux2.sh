#!/usr/bin/env bash
#
# Step 3: standalone characterisation of the custom TMUX2 cell.
#
#   ./run_tmux2.sh                      # tt, 0.8 V
#   ./run_tmux2.sh --vdd 0.72 --section ssg_pre
#   ./run_tmux2.sh --measure-only       # re-read the last raw file, no re-sim
#
# PREREQUISITE: export your TMUX2 schematic to CDL and put it at
#   tg/cells/TMUX2.cdl
# (Virtuoso CIW: File -> Export -> CDL; switch view list "auCdl schematic",
#  stop view list "auCdl".)
#
# The model section here is a PRE-layout one (tt_pre) because the cell has no
# extracted parasitics yet. There is no bare "tt" section in the wrapper: the
# _pre / _post suffix states whether the netlist already carries parasitics.
# Once you have run PEX on the layout, re-run with --section tt_post against
# the extracted subcircuit.
#
set -euo pipefail
self="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$0")"

vdd="0.8"
section="tt_pre"
measure_only=0
cdl="../cells/TMUX2.cdl"
liblvs="/tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/netlists/lvs/gf22nsdllogl20hdl116a.lvs"
modelsdir="/tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1/Models/Spectre/models"

while [ $# -gt 0 ]; do
  case "$1" in
    --vdd)          vdd="$2";       shift 2 ;;
    --section)      section="$2";   shift 2 ;;
    --cdl)          cdl="$2";       shift 2 ;;
    --lib)          liblvs="$2";    shift 2 ;;
    --models-dir)   modelsdir="$2"; shift 2 ;;
    --measure-only) measure_only=1; shift ;;
    -h|--help)      sed -n '2,20p' "$self"; exit 0 ;;
    *)              echo "unknown option: $1" >&2; exit 1 ;;
  esac
done

mkdir -p logs psf
raw="./psf/tmux2.raw"
py() { ./py "$@"; }

if [ "$measure_only" = 1 ]; then
  [ -f "$raw" ] || { echo "error: no raw file at $raw" >&2; exit 1; }
  # NOT `exec py ...`: exec bypasses shell functions and would look for an
  # executable named "py" on PATH, which is not where it lives.
  exec ./py ./measure_tg.py "$raw" --vdd "$vdd"
fi

[ -f "$cdl" ] || {
  echo "error: no TMUX2 netlist at $cdl" >&2
  echo "       Export it from Virtuoso: File -> Export -> CDL" >&2
  exit 1
}

# The port order in tmux2_tb.scs is positional. Print the real one every run so
# a re-export that reorders the pins is visible rather than silently wrong.
echo "== TMUX2 interface =="
grep -i "^\.subckt" "$cdl" || { echo "error: no .SUBCKT line in $cdl" >&2; exit 1; }
echo "   tmux2_tb.scs assumes:  A B Q S SN VDD VNW_N VPW_P VSS"
echo "   If the line above differs, fix section 5 of the testbench."
echo

# Same prep step as dwa/spectre: strip the device subcircuits the PDK models
# already define, or Spectre dies with a fatal SFE-3 on the redefinition.
if [ ! -f cells.prepped.lvs ] || [ "$liblvs" -nt cells.prepped.lvs ]; then
  echo "== preparing library cell netlist =="
  [ -f "$liblvs" ] || { echo "error: no library netlist at $liblvs" >&2; exit 1; }
  py ../../dwa/spectre/prep_cell_netlist.py "$liblvs" cells.prepped.lvs \
     --models-dir "$modelsdir"
  echo
fi

# A _post section with no extracted netlist loses the parasitics entirely.
case "$section" in
  *_post) echo "warning: '$section' is a POST-extraction section, but this" >&2
          echo "         testbench has no extracted netlist. Use tt_pre," >&2
          echo "         ssg_pre or ffg_pre until the cell has been through" >&2
          echo "         PEX." >&2 ;;
esac

perl -pi -e "s/^(parameters vdd_val=).*/\${1}${vdd}/" tmux2_tb.scs
perl -pi -e "s/(design_wrapper\.lib\.scs\" section=)\S+/\${1}${section}/" tmux2_tb.scs
echo "== running spectre (vdd=${vdd}, section=${section}) =="
spectre tmux2_tb.scs -format nutascii -raw "$raw" +log ./logs/tmux2.log

echo
echo "== results =="
py ./measure_tg.py "$raw" --vdd "$vdd"
echo
echo "raw : $raw"
echo "log : ./logs/tmux2.log"
