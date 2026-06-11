#!/bin/sh
set -e

iverilog -o compiled -c filelist
vvp compiled
gtkwave combined_encoder_random_tb.vcd
