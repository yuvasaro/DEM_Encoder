#!/bin/sh
set -e

iverilog -o compiled -c filelist
vvp compiled
