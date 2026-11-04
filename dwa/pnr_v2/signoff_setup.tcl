# GF22FDX-EXT signoff variables for the flat v15 flow.
# Distilled from EXT templates/project_setup.tcl.9T.116cpp.fbb_zb.automotive
# with STACK forced to 9M_2Mx_5Cx_1Jx_1Ox_LB and flat Synopsys lib paths.
# Requires setup.tcl (logic_lib_path, pdk_path, rtl_top, flow_root, cpu_usage_num).

if {![info exists flow_root]} {
	source [file join [file dirname [info script]] setup.tcl]
}

set GFVAR_PRJ_HOME             $flow_root
set GFVAR_DESIGN(name)         $rtl_top
set GFVAR_DBS_FORMAT           "fe"

set GFVAR_NUM_CPUS(genus)      $cpu_usage_num
set GFVAR_NUM_CPUS(innovus)    $cpu_usage_num
set GFVAR_NUM_CPUS(quantus)    $cpu_usage_num
set GFVAR_NUM_CPUS(tempus)     $cpu_usage_num
set GFVAR_NUM_CPUS(pegasus)    $cpu_usage_num
set GFVAR_NUM_CPUS(calibre)    4
set GFVAR_NUM_CPUS(voltus)     $cpu_usage_num
set GFVAR_NUM_CPUS(lpa)        $cpu_usage_num
set GFVAR_NUM_CPUS(lec)        $cpu_usage_num

set GFVAR_PDK_HOME             $pdk_path
set GFVAR_PEGASUS_HOME         $pdk_path
set GFVAR_SAPR_HOME            "${GFVAR_PDK_HOME}/PlaceRoute"

set GFVAR_STACK                "9M_2Mx_5Cx_1Jx_1Ox_LB"
set GFVAR_TECH_NODE            "22nm"
set GFVAR_TECH_PROCESS         "22FDSOI"
set GFVAR_STDCELL_LIB_TYPE     "9T"
set libCPP                     "116"
set libPrefix                  "gf22nsd"

set GFVAR_STDCELL_LIBS         [list BASE_20SL]
set GFVAR_STDCELL_LIB_VERSION  "6.01a"
set GFVAR_LIB_NAME(BASE_20SL)  "${libPrefix}vlogl20hdl${libCPP}a"
# Flat Synopsys install (not template $HOME/$libName/$ver layout).
set GFVAR_LIB_DIR(BASE_20SL)   $logic_lib_path

set GFVAR_TECH_LEF \
	"${GFVAR_SAPR_HOME}/Innovus/Techfiles/${GFVAR_STACK}/${GFVAR_TECH_PROCESS}_${GFVAR_STACK}_${libCPP}cpp_ATVG1_tech.lef"
set GFVAR_CTS_NDR_LEF \
	[file join $GFVAR_PRJ_HOME 9M_2Mx_5Cx_1Jx_1Ox_LB_cts_NDR.lef]
set GFVAR_PNR_STREAMOUT_LAYERMAP \
	"${GFVAR_SAPR_HOME}/Innovus/Techfiles/${GFVAR_STACK}/${GFVAR_TECH_PROCESS}_${GFVAR_STACK}_edi2gds_colored.layermap"

set GFVAR_QRC_HOME             "${GFVAR_PDK_HOME}/PEX/QRC/${GFVAR_STACK}thick"
set GFVAR_PEX_LEF2ICT_LAYERMAP \
	"${GFVAR_SAPR_HOME}/Innovus/Techfiles/${GFVAR_STACK}/${GFVAR_TECH_PROCESS}_${GFVAR_STACK}_qrc_leftech.map"
set GFVAR_PEX_STREAM_LAYERMAP \
	"${GFVAR_SAPR_HOME}/Innovus/Techfiles/${GFVAR_STACK}/${GFVAR_TECH_PROCESS}_${GFVAR_STACK}_qrc_stream.map"
set GFVAR_PEX_GDSFILL_LAYERMAP \
	[file join $GFVAR_PRJ_HOME pex_sta design_data fill_map ${GFVAR_STACK}_qrc_gdsfill.map]

set GFVAR_CALIBRE_DRC_TECHDIR  "${GFVAR_PDK_HOME}/DRC/Calibre"
set GFVAR_CALIBRE_DRC_DECK     "${GFVAR_CALIBRE_DRC_TECHDIR}/cmos22fdsoi.drc.cal"
set GFVAR_CALIBRE_FILL_TECHDIR "${GFVAR_PDK_HOME}/FILLGEN/Calibre"
set GFVAR_CALIBRE_LVS_TECHDIR  "${GFVAR_PDK_HOME}/LVS/Calibre"
set GFVAR_CALIBRE_LVS_DECK     "${GFVAR_CALIBRE_LVS_TECHDIR}/cmos22fdsoi.lvs.cal"

set GFVAR_PEGASUS_FILL_TECHDIR "${GFVAR_PEGASUS_HOME}/FILLGEN/Pegasus"
set GFVAR_PEGASUS_FILL_DECK    "${GFVAR_PEGASUS_FILL_TECHDIR}/fill_fdsoi22.enc.pvl"
set GFVAR_PEGASUS_DRC_TECHDIR  "${GFVAR_PEGASUS_HOME}/DRC/Pegasus"
set GFVAR_PEGASUS_DRC_DECK     "${GFVAR_PEGASUS_DRC_TECHDIR}/cmos22fdsoi.drc.pvl"

# Stdcell collateral from flat lib install.
set GFVAR_STDCELL_LEF(BASE_20SL) \
	"$logic_lib_path/lef/5.8/gf22nsdvlogl20hdl116a.lef"
set GFVAR_STDCELL_GDS(BASE_20SL) \
	"$logic_lib_path/gds/gf22nsdvlogl20hdl116a.gds"
set GFVAR_STDCELL_SPICE(BASE_20SL) \
	"$logic_lib_path/netlists/lvs/gf22nsdvlogl20hdl116a.lvs"
set GFVAR_STDCELL_HCELL(BASE_20SL) \
	"$logic_lib_path/netlists/lvs/gf22nsdvlogl20hdl116a.hcell"

set GFVAR_PNR_FILLER_CELLS(BASE_20SL) "\
HDBSLT20_FILL128 \
HDBSLT20_FILL64 \
HDBSLT20_FILL32 \
HDBSLT20_FILL16 \
HDBSLT20_FILL12 \
HDBSLT20_FILL8 \
HDBSLT20_FILL6 \
HDBSLT20_FILL5 \
HDBSLT20_FILL4 \
HDBSLT20_FILL3 \
HDBSLT20_FILL2 \
HDBSLT20_FILL1 \
"
# Cap values match script_innovus_pnr.tcl (working characterization).
set GFVAR_PNR_DECAP_CELLS(HDBSLT20_DCAP_V4_5)  2.484859
set GFVAR_PNR_DECAP_CELLS(HDBSLT20_DCAP_V4_8)  3.320826
set GFVAR_PNR_DECAP_CELLS(HDBSLT20_DCAP_V4_16) 5.530273
set GFVAR_PNR_DECAP_CELLS(HDBSLT20_DCAP_V4_32) 9.891576
set GFVAR_PNR_DECAP_CELLS(HDBSLT20_DCAP_V4_64) 18.65915
set GFVAR_PNR_DECAP_REQUIREMENT 6000000

set GFVAR_PNR_GDS_MERGE            "true"
set GFVAR_PNR_USE_SIGNOFFOPT       "false"
set GFVAR_PNR_EM_FIX               "false"
set GFVAR_MVS_DFM                  "false"
set GFVAR_UPF_FLOW                 "false"
set GFVAR_AOCV_DERATING            "false"
set GFVAR_SOCV_DERATING            "true"
set GFVAR_TEMPUS_ECO_ENABLE        "false"
set GFVAR_STA_PBA                  "true"

set GFVAR_CALIBRE_LAYOUT_SYSTEM    GDS
set GFVAR_CALIBRE_LAYOUT_EXT       gds.gz
set GFVAR_CALIBRE_LAYOUT_FILL_EXT  gds
set GFVAR_CALIBRE_USE_FILL_GDS     "TRUE"
set GFVAR_CALIBRE_AUTO_RULES       "NO"
set GFVAR_CALIBRE_FILL_OPTION      "OPTION11_9M_2Mx_5Cx_1Jx_1Ox_LB_SELECT"
set GFVAR_METAL_FILL_FILE \
	"${GFVAR_PRJ_HOME}/phy_ver/run_fill/${GFVAR_DESIGN(name)}.fill.${GFVAR_CALIBRE_LAYOUT_FILL_EXT}"
set GFVAR_LVS_INCLUDE_LIST \
	"${GFVAR_PRJ_HOME}/phy_ver/design_data/include/${GFVAR_STDCELL_LIB_TYPE}/lvs.include"
set GFVAR_V2LVS_USER_CMD_OPTIONS   ""

# Skip in-design Pegasus fill/DRC by default; Calibre fill is the signoff path.
# Set true once Pegasus licenses are confirmed.
set GFVAR_PEGASUS_FILL             "false"
set GFVAR_PEGASUS_HMF              "false"
set GFVAR_PEGASUS_DRC              "false"
set GFVAR_PEGASUS_FILL_GDS2DEF_MAP \
	"${GFVAR_SAPR_HOME}/Innovus/Techfiles/${GFVAR_STACK}/${GFVAR_TECH_PROCESS}_${GFVAR_STACK}_gds2def.layermap"
set GFVAR_PEGASUS_FILL_OPTION      "OPTION11_9M_2Mx_5Cx_1Jx_1Ox_LB_SELECT"

# Voltus EM/IR (report-only). Stack maps use LBthick PDK EMIR collateral.
set GFVAR_EMIR_STACK_THICK         "${GFVAR_STACK}thick"
set GFVAR_EMIR_LEFDEF_MAP \
	"${GFVAR_PDK_HOME}/EMIR/Voltus_VoltusFI/Voltus/${GFVAR_EMIR_STACK_THICK}/22fdsoi_${GFVAR_EMIR_STACK_THICK}_lefdef.map"
set GFVAR_EMIR_ICT \
	"${GFVAR_PDK_HOME}/EMIR/Voltus_VoltusFI/EM_ICT/${GFVAR_EMIR_STACK_THICK}/cmos22fdsoi_${GFVAR_EMIR_STACK_THICK}_T100_L11.4_CDF1e-9.emir.ict"
set GFVAR_EMIR_TEMPERATURE         100
set GFVAR_EMIR_LIFETIME            100000
set GFVAR_EMIR_CDF                 1e-9

# Checkpoint restored by script_innovus_signoff.tcl.
# Prefer chkpoint_innovus_manual_drc_fix when manual DRC fix ran after dirty PnR DRC.
# Otherwise, use chkpoint_innovus.

if {![info exists signoff_restore_db]} {
	if {[file isdirectory [file join $GFVAR_PRJ_HOME chkpoint_innovus_manual_drc_fix.dat]] \
			|| [file isdirectory chkpoint_innovus_manual_drc_fix.dat]} {
		set signoff_restore_db chkpoint_innovus_manual_drc_fix
	} else {
		set signoff_restore_db chkpoint_innovus
	}
}

# Foundation-flow shims used by adapted plugs / exports.
set vars(design)         $GFVAR_DESIGN(name)
set vars(gds_layer_map)  $GFVAR_PNR_STREAMOUT_LAYERMAP
set vars(gds_files)      [list $GFVAR_STDCELL_GDS(BASE_20SL)]
set vars(filler_cells)   $GFVAR_PNR_FILLER_CELLS(BASE_20SL)
set vars(rpt_dir)        [file join $reports_root signoff]
set vars(step)           signoff
set vars(export_dir)     [file join $GFVAR_PRJ_HOME export2signoff]
