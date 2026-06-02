#!/usr/bin/env bash

cd "$(dirname "$0")"
mkdir -p extracted logs

export GF_PDK_HOME=/tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1

quantus \
-cmd quantus.cmd \
-log_file logs/dwa_encoder_quantus.log \
extracted/dwa_encoder.def

# Convert DSPF bus delimiters from [] to <> for Spectre netlist compatibility.
in_dspf="extracted/dwa_encoder.dspf"
out_dspf="extracted/dwa_encoder_angle.dspf"

cp "$in_dspf" "$out_dspf"

perl -pi -e 's/\[(\d+)\]/<$1>/g; s/^\*\|BUSBIT\s+\[\]/*|BUSBIT <>/;' extracted/dwa_encoder_angle.dspf

echo "Wrote patched DSPF: $out_dspf"
