#!/usr/bin/env bash

cd "$(dirname "$0")"
mkdir -p outputs waves logs

xrun \
+gui \
+access+rwc \
+xm64bit \
+xmstatus \
+xmtimescale+1ns/1ps \
+xmseq_udp_delay+20ps \
+xmoverride_timescale \
-v ../pnr/tree_encoder.pnr.v \
-v /tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/verilog/3.0/gf22nsdllogl20hdl116a.v \
-v /tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/verilog/rtl_primitives.v \
./gate_tb.sv \
+vectors=./vectors_smoke.txt \
+out=./outputs/tree_encoder_gate_outputs.txt \
+sdf=../pnr/tree_encoder_WC.sdf \
+waves \
-xminitialize 0 \
-log ./logs/tree_encoder_xrun.log
