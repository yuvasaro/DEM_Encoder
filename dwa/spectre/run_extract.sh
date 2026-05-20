#!/usr/bin/env bash

cd "$(dirname "$0")"
mkdir -p extracted logs

cd ../pnr
innovus \
-no_gui \
-files ../spectre/extract.tcl \
-log ../spectre/logs/dwa_encoder_extract.log

cd ../spectre
spefIn \
-spef extracted/dwa_encoder.spef \
-cdl extracted/dwa_encoder.pnr.v \
-output extracted/dwa_encoder.spf
