#!/usr/bin/env bash
# Report what the Quantus DSPF actually contains, so the testbench can be
# wired correctly. Run this BEFORE the first Spectre run.
set -euo pipefail
dspf="${1:-../extraction/tree_encoder.dspf}"
[ -f "$dspf" ] || { echo "error: no DSPF at $dspf" >&2; exit 1; }

echo "file            : $dspf  ($(wc -l < "$dspf") lines)"
echo
echo "--- header ---"
grep -m12 '^\*' "$dspf" || true
echo
echo "--- top subckt definition (ports, in order) ---"
grep -m1 -i '^\.subckt' "$dspf" || echo "  NONE -- parasitics only, use dspf_include to back-annotate"
echo
echo "--- bus delimiter ---"
grep -m1 -i 'BUSBIT' "$dspf" || echo "  not declared"
echo
echo "--- does it carry cell instances? ---"
n=$(grep -c '^[Xx]' "$dspf" || true)
echo "  X lines: $n"
if [ "$n" -gt 0 ]; then
  echo "  -> standalone netlist: .include it, instantiate tree_encoder, and"
  echo "     .include the library .lvs for the HDBLVT20_* subcircuits"
  echo "  cell types referenced:"
  grep '^[Xx]' "$dspf" | awk '{print $NF}' | sort | uniq -c | sort -rn | head
else
  echo "  -> parasitics only: keep your schematic netlist and back-annotate with"
  echo "     dspf_include \"$dspf\""
fi
echo
echo "--- parasitic element counts ---"
printf "  R: %s\n  C: %s\n" \
  "$(grep -c '^[Rr]' "$dspf" || true)" "$(grep -c '^[Cc]' "$dspf" || true)"
