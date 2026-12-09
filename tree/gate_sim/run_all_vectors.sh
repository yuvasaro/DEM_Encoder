#!/usr/bin/env bash
#
# Run the DSM test vector streams through the post-route netlist, one Xcelium
# run per vector file.
#
#   ./run_all_vectors.sh                        # every file in ../../testvectors
#   ./run_all_vectors.sh ../../testvectors/dsm_outvec_test_250_1.txt
#   ./run_all_vectors.sh -- --cycles 100000 --max-errors 0
#
# This exists so the loop does not have to be typed at a shell prompt: it runs
# the same whether your login shell is bash, zsh, csh or tcsh, because the
# kernel reads the #! line above and none of the syntax below is yours to get
# right.
#
# Vector files are positional. Anything after `--` is handed to
# run_xcelium.sh, and since it takes the last value of a repeated option, a
# `--cycles N` there overrides the default below. --vectors and --out are set
# per file and cannot be overridden.
#
# The simulation netlist is derived once, up front, rather than once per file.
#
# A failing run does not stop the others. The exit status is the number of
# vector files that failed, so an overnight run of four files tells you how
# many need looking at.
#
set -uo pipefail
self="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$0")"

design="tree_encoder"
cycles=1000000

vectors=()
extra=()
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) sed -n '2,25p' "$self"; exit 0 ;;
    --)        shift; extra=("$@"); break ;;
    -*)        echo "error: put run_xcelium.sh options after --, e.g." >&2
               echo "       $0 -- $1 ..." >&2
               exit 1 ;;
    *)         vectors+=("$1"); shift ;;
  esac
done

if [ ${#vectors[@]} -eq 0 ]; then
  for v in ../../testvectors/dsm_outvec_test_*.txt; do
    [ -f "$v" ] && vectors+=("$v")
  done
fi
if [ ${#vectors[@]} -eq 0 ]; then
  echo "error: no vector files found in ../../testvectors" >&2
  exit 1
fi

mkdir -p outputs logs sim_netlist

netlist="./sim_netlist/${design}.sim.v"
echo "== deriving a simulation netlist from ../pnr/${design}.pnr.v =="
./py ./make_sim_netlist.py "../pnr/${design}.pnr.v" -o "$netlist" || exit 1
echo

failed=0
for v in "${vectors[@]}"; do
  n="$(basename "$v" .txt)"
  echo "=============================================================="
  echo "== $n  ($(wc -l < "$v" | tr -d ' ') lines)"
  echo "=============================================================="
  if ./run_xcelium.sh --batch --no-waves --netlist "$netlist" \
                      --cycles "$cycles" "${extra[@]+"${extra[@]}"}" \
                      --vectors "$v" --out "./outputs/${n}_gate.txt"; then
    echo "== $n: PASS"
  else
    echo "== $n: FAILED -- see ./logs/${n}_gate_xrun.log" >&2
    failed=$((failed + 1))
  fi
  echo
done

total=${#vectors[@]}
echo "=============================================================="
echo "$((total - failed))/$total vector file(s) passed"
echo "outputs in ./outputs, logs in ./logs"
exit "$failed"
