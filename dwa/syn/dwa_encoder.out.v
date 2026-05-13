/////////////////////////////////////////////////////////////
// Created by: Synopsys DC Ultra(TM) in wire load mode
// Version   : V-2023.12-SP5
// Date      : Wed May 13 11:21:52 2026
/////////////////////////////////////////////////////////////


module SNPS_CLOCK_GATE_HIGH_dwa_encoder ( CLK, EN, ENCLK, TE );
  input CLK, EN, TE;
  output ENCLK;


  HDBLVT20_CKGTPLT_V5_0P5 latch ( .CK(CLK), .EN(EN), .SE(TE), .Q(ENCLK) );
endmodule


module dwa_encoder ( clk, reset, therm_in, therm_out );
  input [7:0] therm_in;
  output [7:0] therm_out;
  input clk, reset;
  wire   n_Logic0_, N41, N42, N43, N44, net40, n58, n59, n60, n61, n62, n63,
         n64, n65, n66, n67, n68, n69, n70, n71, n72, n73, n74, n75, n76, n77,
         n78, n79, n80, n81, n82, n83, n84, n85, n86, n87, n88, n89, n90, n91,
         n92, n93, n94, n95, n96, n97, n98, n99, n100, n101, n102, n103, n104,
         n105, n106, n107, n108, n109, n110, n111, n112, n113;
  wire   [2:0] shift;

  SNPS_CLOCK_GATE_HIGH_dwa_encoder clk_gate_shift_reg ( .CLK(clk), .EN(N41), 
        .ENCLK(net40), .TE(n_Logic0_) );
  HDBLVT20_FDPQ_V2_1 shift_reg_0_ ( .D(N42), .CK(net40), .Q(shift[0]) );
  HDBLVT20_FDPQ_V2_1 shift_reg_1_ ( .D(N43), .CK(net40), .Q(shift[1]) );
  HDBLVT20_FDPQ_V2_1 shift_reg_2_ ( .D(N44), .CK(net40), .Q(shift[2]) );
  HDBLVT20_TIE0_1 U71 ( .X(n_Logic0_) );
  HDBLVT20_AOI211_0P5 U72 ( .A1(n113), .A2(n112), .B1(n111), .B2(n110), .X(N44) );
  HDBLVT20_AOI211_0P5 U73 ( .A1(n79), .A2(n90), .B1(n106), .B2(n111), .X(N42)
         );
  HDBLVT20_NR2B_0P5 U74 ( .A(n78), .B(n111), .X(N43) );
  HDBLVT20_NR2_MM_0P75 U75 ( .A1(n113), .A2(n112), .X(n110) );
  HDBLVT20_EO2_V2_0P5 U76 ( .A1(n109), .A2(n108), .X(n112) );
  HDBLVT20_AOI21_0P75 U77 ( .A1(n73), .A2(n72), .B(n71), .X(n113) );
  HDBLVT20_INV_0P75 U78 ( .A(n77), .X(n107) );
  HDBLVT20_NR2_1 U79 ( .A1(n79), .A2(n90), .X(n106) );
  HDBLVT20_AOI22_0P75 U80 ( .A1(shift[1]), .A2(n83), .B1(n82), .B2(n95), .X(
        n105) );
  HDBLVT20_AOI22_0P75 U81 ( .A1(shift[1]), .A2(n97), .B1(n96), .B2(n95), .X(
        n103) );
  HDBLVT20_AOI22_0P75 U82 ( .A1(shift[1]), .A2(n94), .B1(n93), .B2(n95), .X(
        n102) );
  HDBLVT20_AOI22_0P75 U83 ( .A1(shift[1]), .A2(n96), .B1(n94), .B2(n95), .X(
        n101) );
  HDBLVT20_AOI22_0P75 U84 ( .A1(shift[1]), .A2(n82), .B1(n81), .B2(n95), .X(
        n99) );
  HDBLVT20_AOI22_0P75 U85 ( .A1(shift[1]), .A2(n81), .B1(n80), .B2(n95), .X(
        n104) );
  HDBLVT20_AOI22_0P75 U86 ( .A1(shift[1]), .A2(n93), .B1(n97), .B2(n95), .X(
        n100) );
  HDBLVT20_AOI22_0P75 U87 ( .A1(shift[1]), .A2(n80), .B1(n83), .B2(n95), .X(
        n98) );
  HDBLVT20_ADDF_V1_1 U88 ( .A(n74), .B(n69), .CI(n68), .CO(n70), .S(n77) );
  HDBLVT20_AOI22_0P75 U89 ( .A1(shift[0]), .A2(n89), .B1(n88), .B2(n90), .X(
        n96) );
  HDBLVT20_AOI22_0P75 U90 ( .A1(shift[0]), .A2(n84), .B1(n87), .B2(n90), .X(
        n80) );
  HDBLVT20_AOI22_0P75 U91 ( .A1(shift[0]), .A2(n92), .B1(n91), .B2(n90), .X(
        n94) );
  HDBLVT20_AOI22_0P75 U92 ( .A1(shift[0]), .A2(n85), .B1(n84), .B2(n90), .X(
        n93) );
  HDBLVT20_AOI22_0P75 U93 ( .A1(shift[0]), .A2(n86), .B1(n89), .B2(n90), .X(
        n83) );
  HDBLVT20_AOI22_0P75 U94 ( .A1(shift[0]), .A2(n88), .B1(n92), .B2(n90), .X(
        n82) );
  HDBLVT20_AOI22_0P75 U95 ( .A1(shift[0]), .A2(n91), .B1(n85), .B2(n90), .X(
        n81) );
  HDBLVT20_AOI22_0P75 U96 ( .A1(shift[0]), .A2(n87), .B1(n86), .B2(n90), .X(
        n97) );
  HDBLVT20_ND2_MM_1 U97 ( .A1(n76), .A2(n75), .X(n74) );
  HDBLVT20_OA21B_0P5 U98 ( .A1(n62), .A2(n61), .B(n60), .X(n69) );
  HDBLVT20_EO2_V2_0P5 U99 ( .A1(n66), .A2(n65), .X(n76) );
  HDBLVT20_OA2BB2_0P5 U100 ( .A1(n72), .A2(n67), .B1(n66), .B2(n65), .X(n68)
         );
  HDBLVT20_AOI21_0P75 U101 ( .A1(n59), .A2(n58), .B(n73), .X(n60) );
  HDBLVT20_EO2_V2_0P5 U102 ( .A1(n61), .A2(n62), .X(n75) );
  HDBLVT20_ND2_MM_0P5 U103 ( .A1(n64), .A2(n63), .X(n67) );
  HDBLVT20_NR2_MM_0P75 U104 ( .A1(n59), .A2(n58), .X(n73) );
  HDBLVT20_OR2_0P75 U105 ( .A1(n64), .A2(n63), .X(n72) );
  HDBLVT20_INV_0P75 U106 ( .A(therm_in[6]), .X(n85) );
  HDBLVT20_INV_0P75 U107 ( .A(therm_in[3]), .X(n88) );
  HDBLVT20_ND2_MM_1 U108 ( .A1(therm_in[6]), .A2(therm_in[7]), .X(n64) );
  HDBLVT20_INV_0P75 U109 ( .A(therm_in[1]), .X(n86) );
  HDBLVT20_INV_0P75 U110 ( .A(therm_in[7]), .X(n84) );
  HDBLVT20_ND2_MM_1 U111 ( .A1(therm_in[2]), .A2(therm_in[3]), .X(n59) );
  HDBLVT20_INV_0P75 U112 ( .A(therm_in[0]), .X(n87) );
  HDBLVT20_INV_0P75 U113 ( .A(therm_in[4]), .X(n92) );
  HDBLVT20_ND2_MM_1 U114 ( .A1(therm_in[4]), .A2(therm_in[5]), .X(n63) );
  HDBLVT20_INV_0P75 U115 ( .A(therm_in[5]), .X(n91) );
  HDBLVT20_ND2_MM_1 U116 ( .A1(therm_in[0]), .A2(therm_in[1]), .X(n58) );
  HDBLVT20_INV_0P75 U117 ( .A(therm_in[2]), .X(n89) );
  HDBLVT20_OAI21_MM_0P5 U118 ( .A1(therm_in[6]), .A2(therm_in[7]), .B(n64), 
        .X(n66) );
  HDBLVT20_OAI21_MM_0P5 U119 ( .A1(therm_in[4]), .A2(therm_in[5]), .B(n63), 
        .X(n65) );
  HDBLVT20_OAI21_MM_0P5 U120 ( .A1(therm_in[2]), .A2(therm_in[3]), .B(n59), 
        .X(n61) );
  HDBLVT20_OAI21_MM_0P5 U121 ( .A1(therm_in[0]), .A2(therm_in[1]), .B(n58), 
        .X(n62) );
  HDBLVT20_OAI21_MM_0P5 U122 ( .A1(n73), .A2(n72), .B(n70), .X(n71) );
  HDBLVT20_OAI21_MM_0P5 U123 ( .A1(n76), .A2(n75), .B(n74), .X(n79) );
  HDBLVT20_AO31_1 U124 ( .A1(n77), .A2(n113), .A3(n79), .B(reset), .X(n111) );
  HDBLVT20_ND2B_1 U125 ( .A(reset), .B(n111), .X(N41) );
  HDBLVT20_INV_1 U126 ( .A(shift[0]), .X(n90) );
  HDBLVT20_INV_1 U127 ( .A(shift[1]), .X(n95) );
  HDBLVT20_INV_1 U128 ( .A(shift[2]), .X(n109) );
  HDBLVT20_AOI22_0P75 U129 ( .A1(shift[2]), .A2(n98), .B1(n99), .B2(n109), .X(
        therm_out[6]) );
  HDBLVT20_AOI22_0P75 U130 ( .A1(shift[2]), .A2(n104), .B1(n105), .B2(n109), 
        .X(therm_out[4]) );
  HDBLVT20_AOI22_0P75 U131 ( .A1(shift[2]), .A2(n100), .B1(n101), .B2(n109), 
        .X(therm_out[5]) );
  HDBLVT20_AOI22_0P75 U132 ( .A1(shift[2]), .A2(n102), .B1(n103), .B2(n109), 
        .X(therm_out[3]) );
  HDBLVT20_AOI22_0P75 U133 ( .A1(shift[2]), .A2(n99), .B1(n98), .B2(n109), .X(
        therm_out[2]) );
  HDBLVT20_AOI22_0P75 U134 ( .A1(shift[2]), .A2(n101), .B1(n100), .B2(n109), 
        .X(therm_out[1]) );
  HDBLVT20_AOI22_0P75 U135 ( .A1(shift[2]), .A2(n103), .B1(n102), .B2(n109), 
        .X(therm_out[7]) );
  HDBLVT20_AOI22_0P75 U136 ( .A1(shift[2]), .A2(n105), .B1(n104), .B2(n109), 
        .X(therm_out[0]) );
  HDBLVT20_ADDF_V1_0P5 U137 ( .A(shift[1]), .B(n107), .CI(n106), .CO(n108), 
        .S(n78) );
endmodule

