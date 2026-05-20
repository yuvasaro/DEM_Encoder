capacitance \
  -decoupling_factor 1.0 \
  -ground_net "VSS" \
  -ground_substrate_floating_nets true

extraction_setup \
  -array_vias_spacing auto \
  -max_fracture_length infinite \
  -max_fracture_length_unit "MICRONS" \
  -max_via_array_size "auto" \
  -net_name_space "LAYOUT"

input_db -type def \
  -lef_file_list { \
    /tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/lef/5.8/gf22nsdllogl20hdl116a_9M_2Mx_5Cx_1Jx_1Ox_LB.lef \
    /tools/tools2/pdk/globalfoundry/logic_synopsys/DesignWare_logic_libs/globalfoundaries22nhsda/20hd/hdl/lvt/6.01a/lef/5.8/gf22nsdllogl20hdl116a.lef \
  }

process_technology \
  -technology_name "9M_2Mx_5Cx_1Jx_1Ox_LBthick" \
  -technology_corner "nominal" \
  -technology_library_file "/tools/tools2/pdk/globalfoundry/22FDX-EXT/V1.0_4.1/PEX/QRC/template/pvtech.lib" \
  -temperature 25.0

extract \
  -selection "all" \
  -type "rc_coupled"

output_setup \
  -directory_name "extracted" \
  -file_name "tree_encoder.dspf" \
  -net_name_space "LAYOUT" \
  -temporary_directory_name "tree_encoder_quantus"

output_db -type dspf \
  -add_explicit_vias true \
  -busbit_delimiter "\[\]" \
  -disable_instances false \
  -hierarchy_delimiter "/" \
  -include_cap_model "false" \
  -include_parasitic_cap_model "false" \
  -include_res_model "false" \
  -include_parasitic_res_model "comment" \
  -add_bulk_terminal false \
  -sub_node_char "#"
