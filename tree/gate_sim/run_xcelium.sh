#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
DESIGN="tree_encoder"
XRUN_BIN="${XRUN:-xrun}"
STD_CELL_ROOT_DEFAULT="/tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a"

VECTOR_FILE=""
CYCLES=""
CYCLES_SET=0
SDF_FILE="$REPO_ROOT/tree/pnr/${DESIGN}_WC.sdf"
USE_SDF="auto"
REQUIRE_SDF=0
WAVES=0
CLEAN=0
OUT_FILE="$SCRIPT_DIR/outputs/${DESIGN}_gate_outputs.txt"
if [[ "${TREE_XRUN_INIT_OPTS+x}" == "x" ]]; then
  TREE_INIT_OPTS="$TREE_XRUN_INIT_OPTS"
else
  TREE_INIT_OPTS="-initreg 0"
fi

usage() {
  cat <<'USAGE'
Usage: ./run_xcelium.sh [options]

Options:
  --vectors FILE   Read decimal input levels, one per line, from FILE.
  --cycles N       Limit the run to N vectors. With --vectors omitted, default is 128.
                   With --vectors supplied, default is all vectors.
  --sdf FILE       Annotate FILE with $sdf_annotate.
  --no-sdf         Run zero-delay post-PnR netlist simulation.
  --require-sdf    Fail if the selected/default SDF file is missing.
  --waves          Write VCD waves under waves/.
  --clean          Ask Xcelium to clean before elaboration.
  --out FILE       Write sampled output vectors to FILE.
  -h, --help       Show this help.

Environment:
  STD_CELL_VERILOG       Space-separated GF22 standard-cell Verilog model files.
  STD_CELL_VERILOG_FILES Alias for STD_CELL_VERILOG.
  STD_CELL_ROOT          Library root to auto-search if STD_CELL_VERILOG is unset.
  TREE_XRUN_INIT_OPTS    Register initialization options. Default: "-initreg 0".
                         Set to an empty string to disable.
  XRUN                  Xcelium executable name/path. Default: xrun.
  XRUN_OPTS             Extra xrun options, space-separated.

Note:
  tree_encoder has no reset port. The default TREE_XRUN_INIT_OPTS initializes
  library-model registers to 0 so the no-reset post-PnR netlist can run
  deterministically.
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --vectors)
      VECTOR_FILE="$2"
      shift 2
      ;;
    --cycles)
      CYCLES="$2"
      CYCLES_SET=1
      shift 2
      ;;
    --sdf)
      SDF_FILE="$2"
      USE_SDF="yes"
      shift 2
      ;;
    --no-sdf)
      USE_SDF="no"
      shift
      ;;
    --require-sdf)
      REQUIRE_SDF=1
      shift
      ;;
    --waves)
      WAVES=1
      shift
      ;;
    --clean)
      CLEAN=1
      shift
      ;;
    --out)
      OUT_FILE="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ -z "$CYCLES" ]]; then
  if [[ -n "$VECTOR_FILE" && "$CYCLES_SET" -eq 0 ]]; then
    CYCLES=0
  else
    CYCLES=128
  fi
fi

find_stdcell_models() {
  if [[ -n "${STD_CELL_VERILOG:-}" ]]; then
    printf '%s\n' $STD_CELL_VERILOG
    return
  fi

  if [[ -n "${STD_CELL_VERILOG_FILES:-}" ]]; then
    printf '%s\n' $STD_CELL_VERILOG_FILES
    return
  fi

  local root="${STD_CELL_ROOT:-$STD_CELL_ROOT_DEFAULT}"
  local candidates=(
    "$root/verilog/3.0/gf22nsdllogl20hdl116a.v"
    "$root/verilog/3.0/gf22nsdllogl20hdl116a.v.gz"
    "$root/verilog/gf22nsdllogl20hdl116a.v"
    "$root/verilog/gf22nsdllogl20hdl116a.v.gz"
    "$root/verilog/5.8/gf22nsdllogl20hdl116a.v"
    "$root/verilog/5.8/gf22nsdllogl20hdl116a.v.gz"
    "$root/gf22nsdllogl20hdl116a.v"
    "$root/gf22nsdllogl20hdl116a.v.gz"
  )

  local candidate
  for candidate in "${candidates[@]}"; do
    if [[ -f "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return
    fi
  done

  if [[ -d "$root" ]]; then
    find "$root" -type f \( \
      -name '*hdl116a*.v' -o \
      -name '*hdl116a*.v.gz' -o \
      -name '*HDBLVT20*.v' -o \
      -name '*HDBLVT20*.v.gz' \
    \) 2>/dev/null | head -1
  fi
}

stdcell_files=()
while IFS= read -r model_file; do
  [[ -n "$model_file" ]] && stdcell_files+=("$model_file")
done < <(find_stdcell_models)

if [[ "${#stdcell_files[@]}" -eq 0 ]]; then
  cat >&2 <<EOF
ERROR: Could not find GF22 standard-cell Verilog models.

The default checked path is:
  $STD_CELL_ROOT_DEFAULT/verilog/3.0/gf22nsdllogl20hdl116a.v

If this server uses a different install location, set STD_CELL_VERILOG, for example:
  export STD_CELL_VERILOG=/path/to/gf22nsdllogl20hdl116a.v

The post-PnR netlist instantiates HDBLVT20_* cells, so Xcelium needs
the corresponding functional/timing Verilog model file from the PDK.
EOF
  exit 1
fi

for model_file in "${stdcell_files[@]}"; do
  if [[ ! -f "$model_file" ]]; then
    echo "ERROR: standard-cell model file does not exist: $model_file" >&2
    exit 1
  fi
done

if [[ -n "$VECTOR_FILE" && ! -f "$VECTOR_FILE" ]]; then
  echo "ERROR: vector file does not exist: $VECTOR_FILE" >&2
  exit 1
fi

sdf_plusarg=()
case "$USE_SDF" in
  no)
    echo "INFO: SDF disabled; running zero-delay gate simulation."
    ;;
  yes|auto)
    if [[ -f "$SDF_FILE" ]]; then
      sdf_plusarg=("+sdf=$SDF_FILE")
      echo "INFO: using SDF $SDF_FILE"
    elif [[ "$REQUIRE_SDF" -eq 1 || "$USE_SDF" == "yes" ]]; then
      echo "ERROR: SDF file not found: $SDF_FILE" >&2
      echo "Run Innovus output generation or pass --no-sdf for zero-delay sim." >&2
      exit 1
    else
      echo "WARNING: SDF file not found: $SDF_FILE" >&2
      echo "WARNING: continuing with zero-delay post-PnR netlist simulation." >&2
    fi
    ;;
esac

mkdir -p "$SCRIPT_DIR/logs" "$SCRIPT_DIR/outputs" "$SCRIPT_DIR/waves"

xrun_args=(
  -64bit
  -access +rwc
  -timescale 1ns/1ps
  -top gate_tb
  -log "logs/${DESIGN}_xrun.log"
)

if [[ "$CLEAN" -eq 1 ]]; then
  xrun_args+=(-clean)
fi

if [[ -n "$TREE_INIT_OPTS" ]]; then
  # shellcheck disable=SC2206
  tree_init_opts=($TREE_INIT_OPTS)
  xrun_args+=("${tree_init_opts[@]}")
fi

if [[ -n "${XRUN_OPTS:-}" ]]; then
  # shellcheck disable=SC2206
  extra_opts=($XRUN_OPTS)
  xrun_args+=("${extra_opts[@]}")
fi

run_plusargs=(
  "+cycles=$CYCLES"
  "+out=$OUT_FILE"
)

if [[ -n "$VECTOR_FILE" ]]; then
  run_plusargs+=("+vectors=$VECTOR_FILE")
fi

if [[ "$WAVES" -eq 1 ]]; then
  run_plusargs+=("+waves")
fi

run_plusargs+=("${sdf_plusarg[@]}")

cd "$SCRIPT_DIR"
echo "INFO: standard-cell model files:"
printf '  %s\n' "${stdcell_files[@]}"
echo "INFO: tree init options: ${TREE_INIT_OPTS:-<disabled>}"
echo "INFO: launching $XRUN_BIN"

"$XRUN_BIN" \
  "${xrun_args[@]}" \
  "${stdcell_files[@]}" \
  -f filelist.f \
  -R \
  "${run_plusargs[@]}"
