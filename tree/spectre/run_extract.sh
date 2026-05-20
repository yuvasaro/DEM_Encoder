#!/usr/bin/env bash

cd "$(dirname "$0")"
mkdir -p extracted logs

cd ../pnr
innovus \
-no_gui \
-files ../spectre/extract.tcl \
-log ../spectre/logs/tree_encoder_extract.log

cd ../spectre
spefIn \
-spef extracted/tree_encoder.spef \
-cdl extracted/tree_encoder.pnr.v \
-output extracted/tree_encoder.spf
