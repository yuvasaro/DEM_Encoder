#!/usr/bin/env bash

cd "$(dirname "$0")"
mkdir -p logs

cp ../pnr/tree_encoder.def tree_encoder.def

export GF_PDK_HOME=/tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1

quantus \
-cmd quantus.cmd \
-log_file logs/tree_encoder_quantus.log \
tree_encoder.def

# Convert DSPF bus delimiters from [] to <> for Spectre netlist compatibility.
dspf_file="tree_encoder.dspf"

perl -pi -e 's/\[(\d+)\]/<$1>/g; s/^\*\|BUSBIT\s+\[\]/*|BUSBIT <>/;' "$dspf_file"

echo "Patched DSPF bus delimiters in place: $dspf_file"
