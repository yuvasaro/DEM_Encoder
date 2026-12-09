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

strip_empty_standard_cell_defs() {
  local netlist="$PNR_DIR/${DESIGN}.pnr.v"
  local cleaned_netlist="${netlist}.tmp"
  require_file "$netlist"

  print_section "Removing empty standard-cell definitions"
  awk '
    BEGIN { inmod=0; remove=0; buf="" }

    /^[ \t]*module[ \t]+/ {
      inmod=1
      buf=$0 ORS

      line=$0
      sub(/^[ \t]*module[ \t]+/, "", line)
      split(line, a, /[ \t(]/)
      name=a[1]

      remove = (name ~ /^HDBLVT20_/)
      next
    }

    inmod {
      buf = buf $0 ORS

      if ($0 ~ /^[ \t]*endmodule/) {
        if (!remove) {
          printf "%s", buf
        }
        inmod=0
        remove=0
        buf=""
      }
      next
    }

    { print }
  ' "$netlist" \
  | perl -0777 -pe "s#(\\*/)\\s*(module[ \\t]+(?:${DESIGN}|SNPS_CLOCK_GATE_HIGH_${DESIGN})\\b)#\$1\n\n\$2#s" \
  > "$cleaned_netlist"
  mv "$cleaned_netlist" "$netlist"
}

tie_well_pins_to_vss() {
  local netlist="$PNR_DIR/${DESIGN}.pnr.v"
  require_file "$netlist"

  print_section "Tying VNW_N/VPW_P to VSS on standard-cell instances"
  # Innovus writes only the pins it put a net on, and the well pins are
  # "physical_connection : device_layer" in the .lib -- no routable pin, so
  # they never get a net.  Calibre extracts them anyway, straight from the
  # GDS: HDBLVT20_TAPSS straps both wells to VSS through the well region, so
  # every transistor bulk comes out on layout net VSS.  Without these pins in
  # the Verilog, v2lvs emits no VNW_N=/VPW_P= and LVS reports one bulk
  # connection missing per device (792 on the Nov 23 run, all tagged ":b").
  #
  # VNW_N exists on every cell in the library.  VPW_P does not: the top
  # boundary caps HDBLVT20_CAPT1, CAPTM*, CAPTOUCL9*, CAPTOUCR9* have no
  # P-well pin, so naming it on those would be an error.  CAPTLINC9*/CAPTRINC9*
  # DO have it and must not be caught by that exception.
  perl -0pi -e '
    my ($n_both, $n_nwell, $skipped) = (0, 0, 0);
    s{
      ^([ \t]*)(HDBLVT20_\w+)([ \t]+)(\S+)[ \t]*\(([^;]*?)\)[ \t]*;
    }{
      my ($indent, $cell, $gap, $inst, $ports) = ($1, $2, $3, $4, $5);
      my $no_pwell = ($cell =~ /^HDBLVT20_CAPT(?:1$|M|OUC[LR]9)/);
      my $add = "";
      $add .= "\n\t.VNW_N(VSS)" unless $ports =~ /\.[ \t]*VNW_N[ \t]*\(/;
      $add .= "\n\t.VPW_P(VSS)" unless $no_pwell || $ports =~ /\.[ \t]*VPW_P[ \t]*\(/;
      if ($add eq "") {
        $skipped++;
        "$indent$cell$gap$inst ($ports);";
      } else {
        $no_pwell ? $n_nwell++ : $n_both++;
        $ports =~ s/[ \t\r\n]+\z//;
        $add =~ s/^\n/,\n/ if $ports =~ /\S/;
        $add =~ s/\n\t\.VPW_P/,\n\t.VPW_P/ if $add =~ /VNW_N.*VPW_P/s;
        "$indent$cell$gap$inst ($ports$add);";
      }
    }gmsex;
    warn sprintf("well pins tied to VSS: %d instances got VNW_N+VPW_P, %d got VNW_N only, %d already had them\n",
                 $n_both, $n_nwell, $skipped);
  ' "$netlist"
}

expose_power_ports() {
  local netlist="$PNR_DIR/${DESIGN}.pnr.v"
  require_file "$netlist"

  print_section "Exposing VDD/VSS top-level ports"
  DESIGN_NAME="$DESIGN" perl -0pi -e '
    my $design = $ENV{"DESIGN_NAME"};
    s{
      module[ \t]+\Q$design\E[ \t]*\((.*?)\);(.*?)endmodule
    }{
      my ($ports, $body) = ($1, $2);

      if ($ports !~ /(^|[,\s])VDD([,\s]|$)/) {
        $ports =~ s/[ \t\r\n]+\z//;
        $ports .= ",\n\tVDD,\n\tVSS";
      }

      $body =~ s/^[ \t]*wire[ \t]+VDD[ \t]*;[ \t]*\n//mg;
      $body =~ s/^[ \t]*wire[ \t]+VSS[ \t]*;[ \t]*\n//mg;

      if ($body !~ /^[ \t]*inout[ \t]+VDD[ \t]*;/m) {
        $body =~ s{((?:^[ \t]*(?:input|output)[^;]*;[ \t]*\n)+)}{$1   inout VDD;\n   inout VSS;\n}m;
      }

      "module $design ($ports);$body" . "endmodule";
    }sex
  ' "$netlist"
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
      function value_after_colon(text,    value) {
        value = text
        sub(/^.*:[[:space:]]*/, "", value)
        sub(/[[:space:]].*$/, "", value)
        return value
      }
      /Total area of Standard cells:/ && $0 !~ /Subtracting/ { std = value_after_colon($0) }
      /Total area of Standard cells\(Subtracting Physical Cells\):/ { std_no_phys = value_after_colon($0) }
      /Total area of Core:/ { core = value_after_colon($0) }
      /Total area of Chip:/ { chip = value_after_colon($0) }
      /Effective Utilization:/ { util = value_after_colon($0) }
      END {
        if (std != "") print "Area:"
        if (std != "") print "  Standard cells: " std " um^2"
        if (std_no_phys != "") print "  Standard cells (no physical): " std_no_phys " um^2"
        if (core != "") print "  Core: " core " um^2"
        if (chip != "") print "  Chip: " chip " um^2"
        if (util != "") print "  Utilization: " util
        if (std == "" && core == "" && chip == "") print "Area: see " ARGV[1]
      }
    ' "$summary_report" | tee -a "$RESULTS_FILE"
  else
    echo "Area: summary report not found" | tee -a "$RESULTS_FILE"
  fi

  if [[ -f "$power_report" ]]; then
    awk '
      function value_after_colon(text,    value) {
        value = text
        sub(/^.*:[[:space:]]*/, "", value)
        sub(/[[:space:]].*$/, "", value)
        return value
      }
      /^Total Internal Power:/ { internal = value_after_colon($0) }
      /^Total Switching Power:/ { switching = value_after_colon($0) }
      /^Total Leakage Power:/ { leakage = value_after_colon($0) }
      /^Total Power:/ { total = value_after_colon($0) }
      END {
        if (total != "") print "Power:"
        if (internal != "") print "  Internal: " internal
        if (switching != "") print "  Switching: " switching
        if (leakage != "") print "  Leakage: " leakage
        if (total != "") print "  Total: " total
        if (total == "") print "Power: see " ARGV[1]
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
  # init_results_file
  # trap record_failure EXIT
  # run_synthesis
  # run_pnr
  strip_empty_standard_cell_defs
  tie_well_pins_to_vss
  # expose_power_ports
  print_area_summary
  print_power_summary
  print_post_route_summary
  FLOW_COMPLETE=1
}

main "$@"
