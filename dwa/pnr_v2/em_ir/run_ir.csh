#!/bin/csh -f
# Static IR (voltage drop) via Voltus.
# Run from em_ir/ after signoff + pex (DEF/DB + SPEF). Requires setup.cshrc sourced.
set root = `pwd`
cd $root
source ./setup.csh

mkdir -p logs results_ir

which voltus >& /dev/null
if ($status != 0) then
  echo "ERROR: voltus not on PATH; source setup.cshrc (SSV231)"
  exit 1
endif

echo "INFO: running voltus -files scripts/run_voltus_ir.tcl"
voltus -no_gui -files scripts/run_voltus_ir.tcl -log logs/voltus_ir.log
exit $status
