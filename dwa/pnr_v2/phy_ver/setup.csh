#!/bin/csh -f
# Calibre comes from repo setup.cshrc (calibre_2023.4). No module load required.
if (! $?MGC_HOME) then
  if (-f ../../setup.cshrc) then
    source ../../setup.cshrc
  endif
endif
if (! $?MGC_HOME) then
  echo "WARNING: MGC_HOME unset; ensure setup.cshrc was sourced"
endif

