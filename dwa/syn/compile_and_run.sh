#!/bin/sh
set -e

iverilog -o compiled -c filelist
vvp compiled
gtkwave encoder_tb.vcd encoder_tb.gtkw
