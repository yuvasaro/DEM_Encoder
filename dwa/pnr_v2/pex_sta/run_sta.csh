#!/bin/csh -f
# Slim Tempus STA with extracted SPEF.
# Run from pex_sta/ after run_pex.csh. Requires setup.cshrc sourced.
set root = `pwd`
cd $root
source ./setup.csh

mkdir -p design_data/reports design_data/verilog design_data/spef

# Stage netlist if not already present
if (-d ../export2signoff/verilog) then
  foreach f (../export2signoff/verilog/*)
    if (-f "$f") cp -f "$f" design_data/verilog/
  end
endif

which tempus >& /dev/null
if ($status != 0) then
  echo "ERROR: tempus not on PATH; source setup.cshrc"
  exit 1
endif

echo "INFO: running tempus -files scripts/run_tempus.tcl"
tempus -no_gui -files scripts/run_tempus.tcl -log logs/tempus_sta.log
exit $status
