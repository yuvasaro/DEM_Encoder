#!/usr/bin/env bash

cd "$(dirname "$0")"
mkdir -p extracted logs

export GF_PDK_HOME=/tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1

quantus \
-cmd quantus.cmd \
-log_file logs/tree_encoder_quantus.log \
extracted/tree_encoder.def
