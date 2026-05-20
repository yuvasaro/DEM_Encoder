#!/usr/bin/env bash

cd "$(dirname "$0")"
mkdir -p extracted logs

quantus \
-cmd quantus.cmd \
-log_file logs/tree_encoder_quantus.log \
extracted/tree_encoder.def
