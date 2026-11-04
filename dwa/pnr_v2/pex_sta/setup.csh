#!/bin/csh -f
# QUANTUS/TEMPUS come from repo setup.cshrc (QUANTUS231 / SSV231). No module load.
if (! $?QRCHOME || ! $?SSVHOME) then
  if (-f ../../setup.cshrc) then
    source ../../setup.cshrc
  endif
endif
if (! $?QRCHOME) then
  echo "WARNING: QRCHOME unset; ensure setup.cshrc was sourced"
endif
if (! $?SSVHOME) then
  echo "WARNING: SSVHOME unset; ensure setup.cshrc was sourced"
endif

