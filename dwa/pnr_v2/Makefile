.PHONY: syn pnr drc_eco_if_needed signoff fill drc lvs pex sta pgv ir em final_gds all clean

syn:
	genus -files script_genus.tcl

pnr: syn
	innovus -files script_innovus.tcl

# Does not depend on pnr so production can restore an existing DB.
signoff:
	innovus -files script_innovus_signoff.tcl

fill: signoff
	cd phy_ver && csh -f scripts/run_fill.csh

drc: fill
	cd phy_ver && csh -f scripts/run_drc.csh

lvs: fill
	cd phy_ver && csh -f scripts/run_lvs.csh

pex: fill
	cd pex_sta && csh -f run_pex.csh

sta: pex
	cd pex_sta && csh -f run_sta.csh

# Design-scoped Voltus PGV (required by ir/em on SSV231).
pgv: signoff
	cd em_ir && csh -f run_pgv.csh

# Voltus static IR + EM (report-only). Needs signoff DB + Quantus SPEF + PGV.
ir: signoff pex pgv
	cd em_ir && csh -f run_ir.csh

em: ir
	cd em_ir && csh -f run_em.csh

# fill + decomp + DRC + LVS only (skip MAS/PM).
final_gds: fill
	cd phy_ver && csh -f scripts/run_final_gds_lite.csh

all: syn pnr signoff fill drc lvs pex sta ir em final_gds

clean:
	rm -rf checkDesign chkpoint* extLogDir fv timingReports reports export2signoff
	rm -f *.cmd *.log *.logv *.rpt *.rpt.gz
	rm -f fp.def.gz genus.* innovus.* netlist_genus.v output_innovus*
	rm -f rc_model.bin
	rm -rf phy_ver/run_* pex_sta/design_data/spef pex_sta/design_data/reports \
		pex_sta/FF pex_sta/logs pex_sta/outputs \
		em_ir/results_ir em_ir/results_em em_ir/logs \
		em_ir/pgv_ssg_0p81_125 em_ir/pgv_ready.tcl em_ir/cells.list \
		em_ir/cells_fdsoiss.spx em_ir/libgen.inc
	# Keep gf22nsdvlogl20hdl116a_AG2_Derate_Values.csv (do not rm *.csv).
