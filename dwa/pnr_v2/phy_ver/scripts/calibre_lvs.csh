#!/bin/tcsh
# assuming $PDK_HOME is set properly
# assuming $BEOL_STACK is set properly
# example: setenv BEOL_STACK 8U1x_2T16x_LB

source ./lvsenv_sourceme

## The -turbo and -hype requires more licenses
calibre -64 -turbo ${CPU_COUNT} -hyper -spice $LAYOUT_PRIMARY.extracted.net -lvs ../scripts/GF_top.tvf -hier -hcell $HCELL_LIST 
