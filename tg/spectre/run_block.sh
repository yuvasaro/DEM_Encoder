#!/usr/bin/env bash
#
# Step A7: schematic-level Spectre on rotator_hs / splitter_hs.
#
#   ./run_block.sh rotator_hs
#   ./run_block.sh splitter_hs --vdd 0.72 --section ssg_pre
#   ./run_block.sh rotator_hs --measure-only    # re-read the raw, no re-sim
#
# PREREQUISITE: export the block from Virtuoso to tg/cells/<block>.cdl.
# Let auCdl descend into TMUX2, so the file is self-contained -- the bench
# then must NOT also include TMUX2.cdl, or Spectre dies on the duplicate
# .SUBCKT with a fatal SFE-3.
#
# The bench is GENERATED from that export every run, so the instantiation is
# bound to the port order auCdl actually wrote. A re-export that reorders the
# bus bits cannot silently produce a wrong netlist.
#
# Pre-layout, so a _pre model section. The _pre / _post suffix in
# design_wrapper.lib.scs describes the EXTRACTION state, not the process
# corner, and there is no bare "tt". After PEX, re-run with --section tt_post
# against the extracted netlist.
#
set -euo pipefail
self="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$0")"

[ $# -ge 1 ] || { sed -n '2,24p' "$self"; exit 1; }
case "$1" in
  rotator_hs|splitter_hs) block="$1"; shift ;;
  -h|--help)              sed -n '2,24p' "$self"; exit 0 ;;
  *) echo "error: first argument must be rotator_hs or splitter_hs" >&2; exit 1 ;;
esac

vdd="0.8"
section="tt_pre"
measure_only=0
cdl="../cells/${block}.cdl"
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
    -h|--help)      sed -n '2,24p' "$self"; exit 0 ;;
    *)              echo "unknown option: $1" >&2; exit 1 ;;
  esac
done

mkdir -p logs psf
raw="./psf/${block}.raw"
tb="${block}_tb.scs"
py() { ./py "$@"; }

if [ "$measure_only" = 1 ]; then
  [ -f "$raw" ] || { echo "error: no raw file at $raw" >&2; exit 1; }
  # NOT `exec py ...`: exec bypasses shell functions.
  exec ./py ./measure_block.py "$raw" --vdd "$vdd"
fi

[ -f "$cdl" ] || {
  echo "error: no netlist at $cdl" >&2
  echo "       Export it from Virtuoso: File -> Export -> CDL" >&2
  exit 1
}

echo "== ${block} interface =="
grep -i "^\.subckt[[:space:]]\+${block}\b" "$cdl" \
  || { echo "error: no '.SUBCKT ${block}' line in $cdl" >&2; exit 1; }
if ! grep -qi "^\.subckt[[:space:]]\+TMUX2\b" "$cdl"; then
  echo "warning: $cdl does not define TMUX2. The export stopped at the" >&2
  echo "         cell instead of descending into it, so the bench will be" >&2
  echo "         missing it. Re-export with TMUX2 off the stop list." >&2
fi
echo

# Same prep as dwa/spectre: strip the device subcircuits the PDK models
# already define, or Spectre dies with a fatal SFE-3 on the redefinition.
if [ ! -f cells.prepped.lvs ] || [ "$liblvs" -nt cells.prepped.lvs ]; then
  echo "== preparing library cell netlist =="
  [ -f "$liblvs" ] || { echo "error: no library netlist at $liblvs" >&2; exit 1; }
  py ../../dwa/spectre/prep_cell_netlist.py "$liblvs" cells.prepped.lvs \
     --models-dir "$modelsdir"
  echo
fi

case "$section" in
  *_post) echo "warning: '$section' is a POST-extraction section, but this" >&2
          echo "         bench has no extracted netlist. Use tt_pre until" >&2
          echo "         the cell has been through PEX." >&2 ;;
esac

echo "== generating $tb from $cdl =="
py ./gen_block_tb.py "$block" --cdl "$cdl" --out "$tb" --models-dir "$modelsdir"
echo

perl -pi -e "s/^(parameters vdd_val=).*/\${1}${vdd}/" "$tb"
perl -pi -e "s/(design_wrapper\.lib\.scs\" section=)\S+/\${1}${section}/" "$tb"

echo "== running spectre (vdd=${vdd}, section=${section}) =="
spectre "$tb" -format nutascii -raw "$raw" +log "./logs/${block}.log"

echo
echo "== results =="
py ./measure_block.py "$raw" --vdd "$vdd"
echo
echo "raw : $raw"
echo "log : ./logs/${block}.log"
