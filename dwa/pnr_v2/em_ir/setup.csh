#!/bin/csh -f
# Voltus comes from repo setup.cshrc (SSV231 → bin/voltus).
if (! $?SSVHOME) then
  echo "WARNING: SSVHOME unset; ensure setup.cshrc was sourced"
endif
if (! $?GF_PDK_HOME) then
  echo "WARNING: GF_PDK_HOME unset; ensure setup.cshrc was sourced"
endif
