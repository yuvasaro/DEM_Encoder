#!/bin/csh -f
source setup.csh
make -f ./scripts/Makefile_signoff clean_all
make -f ./scripts/Makefile_signoff calibre_stdcell_merge calibre_fill calibre_decomp_dp_merge calibre_v2lvs calibre_drc calibre_lvs
