#!/usr/bin/env bash
set -euo pipefail

DESIGN="tree_encoder"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SYN_DIR="$ROOT_DIR/syn"
PNR_DIR="$ROOT_DIR/pnr"
DC_CMD="${DC_SHELL:-dc_shell}"
INNOVUS_CMD="${INNOVUS:-innovus}"

print_section() {
  printf '\n==== %s ====\n' "$1"
}

require_file() {
  if [[ ! -f "$1" ]]; then
    echo "ERROR: missing expected file: $1" >&2
    exit 1
  fi
}

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "ERROR: command not found: $1" >&2
    echo "Load the required EDA tool module or set the command with DC_SHELL/INNOVUS." >&2
    exit 1
  fi
}

run_synthesis() {
  print_section "Running synthesis"
  require_cmd "$DC_CMD"
  (
    cd "$SYN_DIR"
    "$DC_CMD" -f run_dc.tcl | tee "log/${DESIGN}_dc_shell.log"
  )

  require_file "$SYN_DIR/${DESIGN}.out.v"
  cp "$SYN_DIR/${DESIGN}.out.v" "$PNR_DIR/netlist/${DESIGN}.v"
}

run_pnr() {
  print_section "Running PNR"
  require_cmd "$INNOVUS_CMD"
  (
    cd "$PNR_DIR"
    rm -f innovus.cmd* innovus.log*
    "$INNOVUS_CMD" -no_gui -files innovus.tcl | tee "${DESIGN}_innovus.log"
  )
}

print_area_summary() {
  local area_report="$SYN_DIR/log/${DESIGN}_area.rep"
  require_file "$area_report"

  print_section "Synthesis area"
  awk '
    /^Reference[[:space:]]+Library[[:space:]]+Unit Area/ { in_refs = 1; next }
    in_refs && /^-+$/ { next }
    in_refs && /^Total[[:space:]]+[0-9]+[[:space:]]+references/ {
      printf "Total area: %s\n", $NF
      next
    }
    in_refs && NF >= 5 && $1 !~ /^\*/ {
      attrs = ""
      if (NF > 5) {
        for (i = 6; i <= NF; i++) attrs = attrs (i == 6 ? "" : " ") $i
      }
      printf "  %-32s count=%-6s unit=%-12s total=%-12s %s\n", $1, $(NF-2), $(NF-3), $(NF-1), attrs
    }
  ' "$area_report"
}

print_power_summary() {
  local power_report="$SYN_DIR/log/${DESIGN}_power.rep"
  require_file "$power_report"

  print_section "Synthesis power"
  awk '
    /Total Dynamic Power/ {
      printf "Total dynamic power: %s %s\n", $(NF-2), $(NF-1)
    }
    /Cell Leakage Power/ {
      printf "Cell leakage power: %s %s\n", $(NF-1), $NF
    }
    /^Power Group[[:space:]]+Power/ { in_groups = 1; next }
    in_groups && /^-+$/ { next }
    in_groups && /^Total[[:space:]]/ { in_groups = 0; next }
    in_groups && NF >= 5 {
      printf "  %-15s internal=%-14s switching=%-14s leakage=%-14s total=%s\n", $1, $2, $3, $4, $5
    }
  ' "$power_report"
}

print_post_route_summary() {
  local timing_report="$PNR_DIR/${DESIGN}.post_route.timing.rpt"
  local power_report="$PNR_DIR/${DESIGN}.post_route.power.rpt"
  local summary_report="$PNR_DIR/${DESIGN}.post_route.summary.rpt"

  print_section "Post-route reports"
  if [[ -f "$summary_report" ]]; then
    echo "Summary report: $summary_report"
    awk '
      BEGIN { printed = 0 }
      tolower($0) ~ /(^|[[:space:]])(core|standard|std|cell|design|total).*area/ {
        print "  " $0
        printed = 1
      }
      END {
        if (!printed) print "  Area details: see summary report"
      }
    ' "$summary_report"
  else
    echo "Summary report not found: $summary_report"
  fi

  if [[ -f "$power_report" ]]; then
    echo "Power report: $power_report"
    awk '
      /Total.*Power|Internal.*Power|Switching.*Power|Leakage.*Power|Net.*Power/ {
        print "  " $0
      }
    ' "$power_report"
  else
    echo "Power report not found: $power_report"
  fi

  require_file "$timing_report"
  if grep -Eiq 'VIOLATED|slack[[:space:]]*\([^)]*VIOLATED|slack.*-[0-9]' "$timing_report"; then
    echo "Timing: NOT MET"
  else
    echo "Timing: MET"
  fi
}

main() {
  run_synthesis
  run_pnr
  print_area_summary
  print_power_summary
  print_post_route_summary
}

main "$@"
