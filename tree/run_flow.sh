#!/usr/bin/env bash
set -euo pipefail

DESIGN="tree_encoder"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SYN_DIR="$ROOT_DIR/syn"
PNR_DIR="$ROOT_DIR/pnr"
DC_CMD="${DC_SHELL:-dc_shell}"
INNOVUS_CMD="${INNOVUS:-innovus}"
RESULTS_FILE="$ROOT_DIR/flow_results.txt"
FLOW_COMPLETE=0

print_section() {
  printf '\n==== %s ====\n' "$1"
}

print_result_section() {
  printf '\n==== %s ====\n' "$1" | tee -a "$RESULTS_FILE"
}

init_results_file() {
  printf 'Results file: %s\n' "$RESULTS_FILE" | tee "$RESULTS_FILE"
}

record_failure() {
  local status=$?
  if [[ $status -ne 0 && $FLOW_COMPLETE -eq 0 ]]; then
    {
      printf '\n==== Flow status ====\n'
      printf 'FAILED: flow stopped before all summaries completed (exit code %d)\n' "$status"
    } | tee -a "$RESULTS_FILE"
  fi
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

  print_result_section "Synthesis area"
  awk '
    /Combinational area:/ { comb = $3 }
    /Noncombinational area:/ { seq = $3 }
    /Total cell area:/ { area_total = $4 }
    /^Total[[:space:]]+[0-9]+[[:space:]]+references/ { ref_total = $NF }
    END {
      total = (area_total != "" ? area_total : ref_total)
      if (total != "") printf "Total: %s\n", total
      if (seq != "") printf "  Sequential: %s\n", seq
      if (comb != "") printf "  Combinational: %s\n", comb
      if (seq == "" && comb == "") print "  Sequential/combinational split unavailable in area report"
    }
  ' "$area_report" | tee -a "$RESULTS_FILE"
}

print_power_summary() {
  local power_report="$SYN_DIR/log/${DESIGN}_power.rep"
  require_file "$power_report"

  print_result_section "Synthesis power"
  awk '
    /Total Dynamic Power/ {
      dyn = $(NF-2) " " $(NF-1)
    }
    /Cell Leakage Power/ {
      leak = $(NF-1) " " $NF
    }
    /^Power Group[[:space:]]+Power/ { in_groups = 1; next }
    in_groups && /^-+$/ { next }
    in_groups && /^Total[[:space:]]/ { in_groups = 0; next }
    in_groups && ($1 == "register" || $1 == "sequential") {
      seq += $5
    }
    in_groups && $1 == "combinational" {
      comb = $5
    }
    END {
      if (dyn != "") printf "Dynamic: %s\n", dyn
      if (leak != "") printf "Leakage: %s\n", leak
      printf "  Sequential: %.6g mW\n", seq
      if (comb != "") printf "  Combinational: %s mW\n", comb
    }
  ' "$power_report" | tee -a "$RESULTS_FILE"
}

print_post_route_summary() {
  local timing_report="$PNR_DIR/${DESIGN}.post_route.timing.rpt"
  local power_report="$PNR_DIR/${DESIGN}.post_route.power.rpt"
  local summary_report="$PNR_DIR/${DESIGN}.post_route.summary.rpt"

  print_result_section "Post-route"
  if [[ -f "$summary_report" ]]; then
    awk '
      function last_number(    i, token, value) {
        value = ""
        for (i = 1; i <= NF; i++) {
          token = $i
          gsub(/,/, "", token)
          gsub(/[^0-9.eE+-]/, "", token)
          if (token ~ /^[-+]?[0-9]*\.?[0-9]+([eE][-+]?[0-9]+)?$/) value = token
        }
        return value
      }
      {
        line = tolower($0)
        value = last_number()
      }
      line ~ /cell[[:space:]]+type/ && line ~ /instance[[:space:]]+count/ && line ~ /area/ {
        in_area_table = 1
        next
      }
      in_area_table && NF == 0 {
        in_area_table = 0
      }
      in_area_table && value != "" {
        if (line ~ /^total/) total_area = value
        else table_area += value
      }
      value != "" && line ~ /area/ && line !~ /cell[[:space:]]+type/ {
        if (line ~ /total/) total_area = value
        else if (line ~ /(standard|std).*cell/) std_area = value
        else if (line ~ /core/) core_area = value
        else if (area == "") area = value
      }
      END {
        if (total_area != "") print "Area: " total_area " um^2"
        else if (table_area > 0) print "Area: " table_area " um^2"
        else if (std_area != "") print "Area: " std_area " um^2"
        else if (core_area != "") print "Area: " core_area " um^2"
        else if (area != "") print "Area: " area " um^2"
        else print "Area: see " ARGV[1]
      }
    ' "$summary_report" | tee -a "$RESULTS_FILE"
  else
    echo "Area: summary report not found" | tee -a "$RESULTS_FILE"
  fi

  if [[ -f "$power_report" ]]; then
    awk '
      function last_number(    i, token, value) {
        value = ""
        for (i = 1; i <= NF; i++) {
          token = $i
          gsub(/,/, "", token)
          gsub(/[^0-9.eE+-]/, "", token)
          if (token ~ /^[-+]?[0-9]*\.?[0-9]+([eE][-+]?[0-9]+)?$/) value = token
        }
        return value
      }
      function trimmed(text) {
        sub(/^[[:space:]]+/, "", text)
        sub(/[[:space:]]+$/, "", text)
        return text
      }
      {
        line = tolower($0)
        value = last_number()
      }
      line ~ /total[[:space:]]+power/ && value == "" {
        in_power_table = 1
        next
      }
      in_power_table && NF == 0 {
        in_power_table = 0
      }
      in_power_table && value != "" && total == "" {
        total = trimmed($0)
      }
      value != "" && line ~ /total/ && line ~ /power/ {
        total = trimmed($0)
      }
      value != "" && $1 == "Total" {
        total = trimmed($0)
      }
      END {
        if (total != "") print "Power: " total
        else print "Power: see " ARGV[1]
      }
    ' "$power_report" | tee -a "$RESULTS_FILE"
  else
    echo "Power: report not found" | tee -a "$RESULTS_FILE"
  fi

  require_file "$timing_report"
  if grep -Eiq 'VIOLATED|slack[[:space:]]*\([^)]*VIOLATED|slack.*-[0-9]' "$timing_report"; then
    echo "Timing: NOT MET" | tee -a "$RESULTS_FILE"
  else
    echo "Timing: MET" | tee -a "$RESULTS_FILE"
  fi
}

main() {
  init_results_file
  trap record_failure EXIT
  run_synthesis
  run_pnr
  print_area_summary
  print_power_summary
  print_post_route_summary
  FLOW_COMPLETE=1
}

main "$@"
