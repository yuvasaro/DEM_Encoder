#!/bin/csh -f
# Build design-scoped Voltus PGV (needed by make ir / make em).
set root = `pwd`
cd $root
source ./setup.csh

mkdir -p logs pgv_ssg_0p81_125

which voltus >& /dev/null
if ($status != 0) then
  echo "ERROR: voltus not on PATH; source setup.cshrc (SSV231)"
  exit 1
endif

echo "INFO: running voltus -files scripts/gen_pgv.tcl"
voltus -no_gui -files scripts/gen_pgv.tcl -log logs/voltus_pgv.log
exit $status
