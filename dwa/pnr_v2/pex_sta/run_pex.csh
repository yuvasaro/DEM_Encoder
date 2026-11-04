#!/bin/csh -f
# Slim Quantus extract for flat signoff kit.
# Run from pex_sta/ after Innovus export2signoff (and optional phy_ver fill).
# Requires: source <repo>/setup.cshrc
set root = `pwd`
cd $root
source ./setup.csh

mkdir -p design_data/def design_data/lef design_data/verilog design_data/gds \
         design_data/spef design_data/reports logs/quantus FF/QUANTUS

# Stage DEF / verilog from export2signoff
if (-d ../export2signoff/def) then
  foreach f (../export2signoff/def/*)
    if (-f "$f") cp -f "$f" design_data/def/
  end
else
  echo "WARNING: ../export2signoff/def missing — stage DEF before extract"
endif
if (-d ../export2signoff/verilog) then
  foreach f (../export2signoff/verilog/*)
    if (-f "$f") cp -f "$f" design_data/verilog/
  end
endif

# Generate quantus.cmd (+ techlib/corner defs) via tclsh
tclsh scripts/gen_quantus_cmd.tcl
if ($status != 0) then
  echo "ERROR: gen_quantus_cmd.tcl failed"
  exit 1
endif

# Quantus 23.1: quantus -cmd <file>  (qrc is also OK; PLUS used qrc -cmd)
# Prefer `quantus` when on PATH (setup.cshrc QRCHOME).
which quantus >& /dev/null
if ($status == 0) then
  set QTOOL = quantus
else
  set QTOOL = qrc
endif

echo "INFO: running $QTOOL -lic_queue 3600 -cmd FF/QUANTUS/quantus.cmd"
$QTOOL -lic_queue 3600 -cmd FF/QUANTUS/quantus.cmd
set rc = $status

# Collect SPEF into design_data/spef if written under FF or outputs
set nonomatch
if (-d outputs/quantus) then
  foreach f (outputs/quantus/*.spef outputs/quantus/*.spef.gz)
    if (-f "$f") cp -f "$f" design_data/spef/
  end
endif
if (-d FF/QUANTUS) then
  foreach f (FF/QUANTUS/*.spef FF/QUANTUS/*.spef.gz)
    if (-f "$f") cp -f "$f" design_data/spef/
  end
endif
unset nonomatch

# SPEF may already be under design_data/spef from quantus.cmd output_setup
ls design_data/spef/*.spef >& /dev/null
if ($status != 0) then
  echo "ERROR: no SPEF under design_data/spef"
  exit 1
endif

exit $rc
