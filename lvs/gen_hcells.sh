#!/usr/bin/env bash
#
# Generate Calibre hierarchical-LVS helper files from a post-route netlist.
#
#   ./gen_hcells.sh ../dwa/pnr/dwa_encoder.pnr.v dwa_encoder [library.lvs]
#
# Pass the library LVS netlist as the third argument to classify cells from
# their actual contents. Without it the script falls back to a static pattern
# list, verified against gf22nsdllogl20hdl116a.lvs but not updated if the
# library changes.
#
# Produces, next to this script:
#   <top>.hcells      - hcell list: every standard cell compared hierarchically
#   <top>.boxes.cal   - LVS BOX statements for the pure physical cells
#   <top>.cells.txt   - plain list of every cell used, for reference
#
# Why this matters: running this design flat makes Calibre smash the abutted
# DCAP cells together, so adjacent decaps share diffusion in the layout and
# their internal nets (net21/net22) collapse into one. That alone accounted for
# 52 of the 70 net discrepancies, every property error and every unmatched
# instance in the October flat run. Comparing cell-by-cell removes all of it.

set -euo pipefail

if [ $# -lt 2 ]; then
  echo "usage: $0 <post_route_netlist.v> <top_cell_name> [library.lvs]" >&2
  exit 1
fi

netlist="$1"
top="$2"
liblvs="${3:-}"
outdir="$(cd "$(dirname "$0")" && pwd)"

if [ ! -f "$netlist" ]; then
  echo "error: netlist not found: $netlist" >&2
  exit 1
fi

# Cell names in this library all start with the HDBLVT20_ prefix.
grep -oE '\bHDBLVT20_[A-Za-z0-9_]+' "$netlist" | sort -u > "$outdir/$top.cells.txt"

total=$(wc -l < "$outdir/$top.cells.txt" | tr -d ' ')
if [ "$total" -eq 0 ]; then
  echo "error: no HDBLVT20_* cells found in $netlist" >&2
  exit 1
fi

# hcell file: layout cell and source cell share the same name here.
{
  # NO header comments here. Calibre's hcell file parser has no comment
  # syntax -- it reads every line as "<layout cell> <source cell>" and a
  # "// ..." line aborts the run with
  #   ERROR: Three names "//", "hcell", "list" on line 1 of hcell file ...
  # and exit code 4. (This is unlike the .cal box file below, which is SVRF
  # and does take // comments.)
  while read -r cell; do
    printf '%s %s\n' "$cell" "$cell"
  done < "$outdir/$top.cells.txt"
} > "$outdir/$top.hcells"

# Cells to box. Two causes, and only two -- boxing anything else throws away
# a comparison that works:
#
#   1. CONTENTLESS cells: no transistor, no subcircuit instance, no *.CONNECT.
#      Layout extraction keeps no instance of them, so the source instances
#      have nothing to pair with and come out as "** missing instance **".
#
#   2. DECAPS: placed abutted, so diffusion is shared across cell boundaries.
#      Calibre cannot balance them as hcells; with LVS EXPAND UNBALANCED CELLS
#      set to YES they get expanded and their net21/net22 leak to the parent.
#
# Deliberately NOT boxed:
#   HDBLVT20_TAPSS   -- carries "*.CONNECT VSS VPW_P" and "*.CONNECT VSS VNW_N",
#                       the strap that puts both wells on VSS. Boxing it risks
#                       losing that short. It compares correctly as an hcell.
#   CAPL9_*, CAPR9_*, CAPBOUC*
#                    -- these hold a tdndsx diode, so they have real content
#                       and match as hcells. Boxing would discard a device.
#
# With $liblvs the split is read from the library; otherwise the static
# patterns below are used (verified exact against gf22nsdllogl20hdl116a.lvs:
# 62 contentless HDBLVT20 cells and 14 decaps, no overlap, nothing else).
classify_from_library() {
  awk '
    /^[.]([sS])[uU][bB][cC][kK][tT]/ { cell=$2; content[cell]=0; next }
    cell != "" && /^[*][.][Cc][Oo][Nn][Nn][Ee][Cc][Tt]/ { content[cell]=1; next }
    cell != "" && /^[MmXx]/ { content[cell]=1; next }
    /^[.]([eE])[nN][dD][sS]/ { cell="" ; next }
    END { for (c in content) if (!content[c]) print c }
  ' "$1"
}

contentless_list="$(mktemp)"
trap 'rm -f "$contentless_list"' EXIT

if [ -n "$liblvs" ] && [ -f "$liblvs" ]; then
  classify_from_library "$liblvs" | grep '^HDBLVT20_' | sort > "$contentless_list"
  box_source="library $(basename "$liblvs")"
else
  grep -E '^HDBLVT20_(CAPB1$|CAPBL|CAPBM|CAPBR|CAPT|FILL[1-6]|FILL8|FILL_S|TAPP)' \
    "$outdir/$top.cells.txt" | sort > "$contentless_list" || true
  box_source="static patterns"
fi

{
  echo "// LVS BOX statements for $top   (classification: $box_source)"
  echo "// Include this from the runset ALONGSIDE the hcell list."
  echo "//"
  echo "// Abutted decaps: diffusion shared across cell boundaries, so they"
  echo "// cannot balance as hcells and get expanded into the parent."
  grep -E '^HDBLVT20_DCAP' "$outdir/$top.cells.txt" | sed 's/^/LVS BOX /' || true
  echo "//"
  echo "// Contentless cells: no device, no subckt, no *.CONNECT, so layout"
  echo "// extraction keeps no instance for the source instances to match."
  comm -12 "$contentless_list" "$outdir/$top.cells.txt" | sed 's/^/LVS BOX /' || true
} > "$outdir/$top.boxes.cal"

boxes=$(grep -c '^LVS BOX' "$outdir/$top.boxes.cal" || true)

echo "top cell        : $top"
echo "cells found     : $total  -> $top.cells.txt"
echo "hcell list      : $top.hcells"
echo "physical cells  : $boxes  -> $top.boxes.cal"
