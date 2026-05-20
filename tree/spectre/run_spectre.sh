#!/usr/bin/env bash

cd "$(dirname "$0")"
mkdir -p logs outputs psf

spectre \
+escchars \
-format psfascii \
-raw psf \
+log logs/tree_encoder_spectre.log \
spectre.scs
