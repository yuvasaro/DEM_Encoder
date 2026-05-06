/////////////////////////////////////////////////////////////
// Created by: Synopsys DC Ultra(TM) in wire load mode
// Version   : V-2023.12-SP5
// Date      : Mon Apr 27 16:29:01 2026
/////////////////////////////////////////////////////////////


module dwa_encoder ( clk, reset, therm_in, therm_out );
  input [7:0] therm_in;
  output [7:0] therm_out;
  input clk, reset;
  wire   N27, N44, N45, N46, n76, n77, n78, n79, n80, n81, n82, n83, n84, n85,
         n86, n87, n88, n89, n90, n91, n92, n93, n94, n95, n96, n97, n98, n99,
         n100, n101, n102, n103, n104, n105, n106, n107, n108, n109, n110,
         n111, n112, n113, n114, n115, n116, n117, n118, n119, n120, n121,
         n122, n123, n124, n125, n126, n127, n128, n129, n130, n131, n132,
         n133, n134, n135, n136, n137, n138, n139, n140, n141, n142, n143,
         n144, n145, n146, n147, n148, n149, n150, n151, n152;
  wire   [2:1] shift;

  HDBLVT20_FDPQ_V2_1 shift_reg_2_ ( .D(N46), .CK(clk), .Q(shift[2]) );
  HDBLVT20_FDPQ_V2_1 shift_reg_0_ ( .D(N44), .CK(clk), .Q(N27) );
  HDBLVT20_FDPQ_V2_1 shift_reg_1_ ( .D(N45), .CK(clk), .Q(shift[1]) );
  HDBLVT20_NR2_1 U85 ( .A1(n119), .A2(n87), .X(n144) );
  HDBLVT20_ND2_MM_0P5 U86 ( .A1(n119), .A2(n118), .X(n146) );
  HDBLVT20_AOI22_0P75 U87 ( .A1(N27), .A2(n116), .B1(n110), .B2(n105), .X(n121) );
  HDBLVT20_OAI211_0P5 U88 ( .A1(N27), .A2(n110), .B1(shift[1]), .B2(n109), .X(
        n111) );
  HDBLVT20_AOI211_0P75 U89 ( .A1(n137), .A2(n136), .B1(reset), .B2(n135), .X(
        N46) );
  HDBLVT20_AOI22_0P75 U90 ( .A1(n144), .A2(n121), .B1(n141), .B2(n120), .X(
        n126) );
  HDBLVT20_AOI22_MM_0P5 U91 ( .A1(shift[2]), .A2(n120), .B1(n144), .B2(n123), 
        .X(n89) );
  HDBLVT20_NR2_MM_0P75 U92 ( .A1(n137), .A2(n136), .X(n135) );
  HDBLVT20_AOI21_0P75 U93 ( .A1(n144), .A2(n143), .B(n142), .X(n145) );
  HDBLVT20_AOI22_MM_0P5 U94 ( .A1(n118), .A2(n92), .B1(n91), .B2(n124), .X(n93) );
  HDBLVT20_ND3_MM_0P5 U95 ( .A1(n124), .A2(n123), .A3(n122), .X(n125) );
  HDBLVT20_AOI211_0P75 U96 ( .A1(n130), .A2(n102), .B1(reset), .B2(n101), .X(
        N45) );
  HDBLVT20_EO2_V2_0P5 U97 ( .A1(n141), .A2(n134), .X(n136) );
  HDBLVT20_AOI22_MM_0P5 U98 ( .A1(n124), .A2(n112), .B1(n76), .B2(n141), .X(
        n77) );
  HDBLVT20_OAI221_0P5 U99 ( .A1(n113), .A2(n112), .B1(n139), .B2(therm_in[0]), 
        .C(shift[2]), .X(n114) );
  HDBLVT20_AOI21_0P75 U100 ( .A1(n118), .A2(n91), .B(n82), .X(n83) );
  HDBLVT20_AOI21_0P75 U101 ( .A1(n113), .A2(n141), .B(n118), .X(n124) );
  HDBLVT20_AOI22_0P75 U102 ( .A1(n119), .A2(n88), .B1(n127), .B2(n122), .X(
        n112) );
  HDBLVT20_NR2_MM_0P75 U103 ( .A1(n130), .A2(n102), .X(n101) );
  HDBLVT20_INV_0P75 U104 ( .A(n118), .X(n87) );
  HDBLVT20_EO2_V2_0P5 U105 ( .A1(n133), .A2(n132), .X(n134) );
  HDBLVT20_OAI22_MM_0P5 U106 ( .A1(therm_in[1]), .A2(n84), .B1(n121), .B2(n122), .X(n78) );
  HDBLVT20_AO2BB2_0P75 U107 ( .A1(shift[1]), .A2(n107), .B1(shift[1]), .B2(
        n106), .X(n108) );
  HDBLVT20_AOI22_0P75 U108 ( .A1(therm_in[1]), .A2(n113), .B1(therm_in[0]), 
        .B2(n117), .X(n94) );
  HDBLVT20_AOI2222_V2_0P5 U109 ( .A1(therm_in[5]), .A2(n117), .B1(therm_in[3]), 
        .B2(n103), .C1(n113), .C2(therm_in[6]), .D1(n104), .D2(therm_in[4]), 
        .X(n90) );
  HDBLVT20_INV_0P75 U110 ( .A(n122), .X(n119) );
  HDBLVT20_NR2_1 U111 ( .A1(n141), .A2(n113), .X(n118) );
  HDBLVT20_OA2BB2_0P5 U112 ( .A1(n103), .A2(n110), .B1(n143), .B2(n122), .X(
        n92) );
  HDBLVT20_EO2_V2_0P5 U113 ( .A1(n151), .A2(n131), .X(n102) );
  HDBLVT20_OAI222_0P75 U114 ( .A1(n86), .A2(n85), .B1(n109), .B2(shift[1]), 
        .C1(n110), .C2(n139), .X(n120) );
  HDBLVT20_INV_0P75 U115 ( .A(n88), .X(n123) );
  HDBLVT20_ND2_MM_1 U116 ( .A1(n139), .A2(n84), .X(n122) );
  HDBLVT20_INV_0P75 U117 ( .A(n85), .X(n104) );
  HDBLVT20_NR2_MM_0P75 U118 ( .A1(n86), .A2(n139), .X(n76) );
  HDBLVT20_OAI211_0P75 U119 ( .A1(therm_in[4]), .A2(n139), .B1(n111), .B2(n141), .X(n115) );
  HDBLVT20_AOI21_0P75 U120 ( .A1(n105), .A2(n140), .B(n147), .X(n107) );
  HDBLVT20_NR2_MM_0P75 U121 ( .A1(n150), .A2(n149), .X(n152) );
  HDBLVT20_AOAI211_0P75 U122 ( .A1(n100), .A2(n99), .B(n137), .C(n98), .X(n131) );
  HDBLVT20_NR2_MM_0P75 U123 ( .A1(therm_in[6]), .A2(n105), .X(n147) );
  HDBLVT20_INV_0P75 U124 ( .A(n84), .X(n103) );
  HDBLVT20_AOI22_MM_0P5 U125 ( .A1(N27), .A2(therm_in[4]), .B1(therm_in[5]), 
        .B2(n105), .X(n106) );
  HDBLVT20_OA2BB2_0P5 U126 ( .A1(n116), .A2(n105), .B1(n105), .B2(therm_in[4]), 
        .X(n143) );
  HDBLVT20_ND2_MM_0P5 U127 ( .A1(n105), .A2(shift[1]), .X(n85) );
  HDBLVT20_AOI22_MM_0P5 U128 ( .A1(N27), .A2(therm_in[5]), .B1(therm_in[4]), 
        .B2(n105), .X(n127) );
  HDBLVT20_AOI21_0P75 U129 ( .A1(shift[1]), .A2(therm_in[6]), .B(n105), .X(n79) );
  HDBLVT20_NR2_MM_0P75 U130 ( .A1(shift[1]), .A2(n105), .X(n117) );
  HDBLVT20_OAI22_MM_0P5 U131 ( .A1(n105), .A2(therm_in[7]), .B1(therm_in[6]), 
        .B2(N27), .X(n88) );
  HDBLVT20_EN2_V2_0P5 U132 ( .A1(n97), .A2(n96), .X(n150) );
  HDBLVT20_ND2B_0P5 U133 ( .A(n97), .B(n96), .X(n98) );
  HDBLVT20_ND2_MM_1 U134 ( .A1(shift[1]), .A2(N27), .X(n84) );
  HDBLVT20_NR2_MM_0P75 U135 ( .A1(therm_in[5]), .A2(N27), .X(n148) );
  HDBLVT20_ND2_MM_0P5 U136 ( .A1(N27), .A2(therm_in[1]), .X(n109) );
  HDBLVT20_NR2_MM_0P75 U137 ( .A1(n100), .A2(n99), .X(n137) );
  HDBLVT20_OAI22_MM_0P5 U138 ( .A1(n116), .A2(n110), .B1(therm_in[2]), .B2(
        therm_in[3]), .X(n97) );
  HDBLVT20_INV_0P75 U139 ( .A(therm_in[0]), .X(n86) );
  HDBLVT20_INV_0P75 U140 ( .A(therm_in[7]), .X(n140) );
  HDBLVT20_OA2BB2_0P5 U141 ( .A1(therm_in[5]), .A2(therm_in[4]), .B1(
        therm_in[4]), .B2(therm_in[5]), .X(n96) );
  HDBLVT20_INV_0P75 U142 ( .A(therm_in[3]), .X(n116) );
  HDBLVT20_INV_0P75 U143 ( .A(therm_in[2]), .X(n110) );
  HDBLVT20_ND2_MM_1 U144 ( .A1(therm_in[5]), .A2(therm_in[4]), .X(n100) );
  HDBLVT20_ND2_MM_1 U145 ( .A1(therm_in[3]), .A2(therm_in[2]), .X(n99) );
  HDBLVT20_INV_1 U146 ( .A(shift[2]), .X(n141) );
  HDBLVT20_INV_1 U147 ( .A(shift[1]), .X(n80) );
  HDBLVT20_INV_1 U148 ( .A(N27), .X(n105) );
  HDBLVT20_ND2_1 U149 ( .A1(n80), .A2(n105), .X(n139) );
  HDBLVT20_INV_1 U150 ( .A(n139), .X(n113) );
  HDBLVT20_OAI21_0P5 U151 ( .A1(n87), .A2(n78), .B(n77), .X(therm_out[0]) );
  HDBLVT20_AOI221_0P5 U152 ( .A1(n148), .A2(n122), .B1(n140), .B2(n119), .C(
        n79), .X(n91) );
  HDBLVT20_AOI22_MM_0P5 U153 ( .A1(N27), .A2(therm_in[2]), .B1(therm_in[3]), 
        .B2(n105), .X(n81) );
  HDBLVT20_AOI221_0P5 U154 ( .A1(shift[1]), .A2(n81), .B1(n80), .B2(n106), .C(
        shift[2]), .X(n82) );
  HDBLVT20_OAI21_0P5 U155 ( .A1(n94), .A2(n141), .B(n83), .X(therm_out[5]) );
  HDBLVT20_OAI21_0P5 U156 ( .A1(shift[2]), .A2(n90), .B(n89), .X(therm_out[6])
         );
  HDBLVT20_OAI21_0P5 U157 ( .A1(shift[2]), .A2(n94), .B(n93), .X(therm_out[1])
         );
  HDBLVT20_ADDF_V1_0P5 U158 ( .A(therm_in[1]), .B(therm_in[0]), .CI(N27), .CO(
        n129), .S(n95) );
  HDBLVT20_ADDF_V1_0P5 U159 ( .A(therm_in[7]), .B(therm_in[6]), .CI(n95), .CO(
        n128), .S(n149) );
  HDBLVT20_AN2_1 U160 ( .A1(n150), .A2(n149), .X(n151) );
  HDBLVT20_AOI2222_V2_1 U161 ( .A1(therm_in[3]), .A2(n113), .B1(therm_in[1]), 
        .B2(n104), .C1(therm_in[0]), .C2(n103), .D1(n117), .D2(therm_in[2]), 
        .X(n138) );
  HDBLVT20_AOI22_0P75 U162 ( .A1(shift[2]), .A2(n138), .B1(n108), .B2(n141), 
        .X(therm_out[7]) );
  HDBLVT20_AOAI211_0P75 U163 ( .A1(n117), .A2(n116), .B(n115), .C(n114), .X(
        therm_out[4]) );
  HDBLVT20_OAI211_0P5 U164 ( .A1(n127), .A2(n146), .B1(n126), .B2(n125), .X(
        therm_out[2]) );
  HDBLVT20_ADDF_V1_0P5 U165 ( .A(shift[1]), .B(n129), .CI(n128), .CO(n133), 
        .S(n130) );
  HDBLVT20_MAJI3_1 U166 ( .A1(n131), .A2(n130), .A3(n151), .X(n132) );
  HDBLVT20_OAI32_1 U167 ( .A1(n141), .A2(n140), .A3(n139), .B1(shift[2]), .B2(
        n138), .X(n142) );
  HDBLVT20_OAI31_1 U168 ( .A1(n148), .A2(n147), .A3(n146), .B(n145), .X(
        therm_out[3]) );
  HDBLVT20_NR3_0P75 U169 ( .A1(n152), .A2(reset), .A3(n151), .X(N44) );
endmodule

