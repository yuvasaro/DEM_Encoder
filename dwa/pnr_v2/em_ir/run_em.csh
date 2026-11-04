#!/bin/csh -f
# Power + signal EM via Voltus (report-only).
# Run from em_ir/ after make ir (or at least signoff + pex). Requires setup.cshrc.
set root = `pwd`
cd $root
source ./setup.csh

mkdir -p logs results_em

which voltus >& /dev/null
if ($status != 0) then
  echo "ERROR: voltus not on PATH; source setup.cshrc (SSV231)"
  exit 1
endif

echo "INFO: running voltus -files scripts/run_voltus_em.tcl"
voltus -no_gui -files scripts/run_voltus_em.tcl -log logs/voltus_em.log
exit $status
