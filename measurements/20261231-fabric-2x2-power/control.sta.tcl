read_lef /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lef/sg13g2_tech.lef
read_lef /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lef/sg13g2_stdcell.lef
read_def /home/ubuntu/GitHub/sg13g2-fpga/.loom/worktrees/issue-262/flow/build/fabric-power/control/fabric_2x2.def
read_liberty /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lib/sg13g2_stdcell_typ_1p20V_25C.lib
set_cmd_units -time ns -capacitance pF
create_clock -name power_period_ref -period 20.0 [get_ports power_period_ref]
set klt_spef_nets [list {x1y1_bel_en[0]} {x1y1_bel_en[1]} {x1y1_bel_en[2]} {x1y1_bel_en[3]} {x1y1_bel_o[0]} {x1y1_bel_o[1]} {x1y1_bel_o[2]} {x1y1_bel_o[3]} {x1y1_bel_sr[0]} {x1y1_cfg[0]} {x1y1_cfg[100]} {x1y1_cfg[101]} {x1y1_cfg[102]} {x1y1_cfg[103]} {x1y1_cfg[104]} {x1y1_cfg[105]} {x1y1_cfg[106]} {x1y1_cfg[107]} {x1y1_cfg[108]} {x1y1_cfg[109]} {x1y1_cfg[10]} {x1y1_cfg[110]} {x1y1_cfg[111]} {x1y1_cfg[112]} {x1y1_cfg[113]} {x1y1_cfg[114]} {x1y1_cfg[115]} {x1y1_cfg[116]} {x1y1_cfg[117]} {x1y1_cfg[118]} {x1y1_cfg[119]} {x1y1_cfg[11]} {x1y1_cfg[120]} {x1y1_cfg[121]} {x1y1_cfg[122]} {x1y1_cfg[123]} {x1y1_cfg[124]} {x1y1_cfg[125]} {x1y1_cfg[126]} {x1y1_cfg[127]} {x1y1_cfg[128]} {x1y1_cfg[129]} {x1y1_cfg[12]} {x1y1_cfg[130]} {x1y1_cfg[131]} {x1y1_cfg[132]} {x1y1_cfg[133]} {x1y1_cfg[134]} {x1y1_cfg[135]} {x1y1_cfg[136]} {x1y1_cfg[137]} {x1y1_cfg[138]} {x1y1_cfg[139]} {x1y1_cfg[13]} {x1y1_cfg[140]} {x1y1_cfg[141]} {x1y1_cfg[142]} {x1y1_cfg[143]} {x1y1_cfg[144]} {x1y1_cfg[145]} {x1y1_cfg[146]} {x1y1_cfg[147]} {x1y1_cfg[148]} {x1y1_cfg[149]} {x1y1_cfg[14]} {x1y1_cfg[150]} {x1y1_cfg[151]} {x1y1_cfg[152]} {x1y1_cfg[153]} {x1y1_cfg[154]} {x1y1_cfg[155]} {x1y1_cfg[156]} {x1y1_cfg[157]} {x1y1_cfg[15]} {x1y1_cfg[16]} {x1y1_cfg[17]} {x1y1_cfg[18]} {x1y1_cfg[19]} {x1y1_cfg[1]} {x1y1_cfg[20]} {x1y1_cfg[21]} {x1y1_cfg[22]} {x1y1_cfg[23]} {x1y1_cfg[24]} {x1y1_cfg[25]} {x1y1_cfg[26]} {x1y1_cfg[27]} {x1y1_cfg[28]} {x1y1_cfg[29]} {x1y1_cfg[2]} {x1y1_cfg[30]} {x1y1_cfg[31]} {x1y1_cfg[32]} {x1y1_cfg[33]} {x1y1_cfg[34]} {x1y1_cfg[35]} {x1y1_cfg[36]} {x1y1_cfg[37]} {x1y1_cfg[38]} {x1y1_cfg[39]} {x1y1_cfg[3]} {x1y1_cfg[40]} {x1y1_cfg[41]} {x1y1_cfg[42]} {x1y1_cfg[43]} {x1y1_cfg[44]} {x1y1_cfg[45]} {x1y1_cfg[46]} {x1y1_cfg[47]} {x1y1_cfg[48]} {x1y1_cfg[49]} {x1y1_cfg[4]} {x1y1_cfg[50]} {x1y1_cfg[51]} {x1y1_cfg[52]} {x1y1_cfg[53]} {x1y1_cfg[54]} {x1y1_cfg[55]} {x1y1_cfg[56]} {x1y1_cfg[57]} {x1y1_cfg[58]} {x1y1_cfg[59]} {x1y1_cfg[5]} {x1y1_cfg[60]} {x1y1_cfg[61]} {x1y1_cfg[62]} {x1y1_cfg[63]} {x1y1_cfg[64]} {x1y1_cfg[65]} {x1y1_cfg[66]} {x1y1_cfg[67]} {x1y1_cfg[68]} {x1y1_cfg[69]} {x1y1_cfg[6]} {x1y1_cfg[70]} {x1y1_cfg[71]} {x1y1_cfg[72]} {x1y1_cfg[73]} {x1y1_cfg[74]} {x1y1_cfg[75]} {x1y1_cfg[76]} {x1y1_cfg[77]} {x1y1_cfg[78]} {x1y1_cfg[79]} {x1y1_cfg[7]} {x1y1_cfg[80]} {x1y1_cfg[81]} {x1y1_cfg[82]} {x1y1_cfg[83]} {x1y1_cfg[84]} {x1y1_cfg[85]} {x1y1_cfg[86]} {x1y1_cfg[87]} {x1y1_cfg[88]} {x1y1_cfg[89]} {x1y1_cfg[8]} {x1y1_cfg[90]} {x1y1_cfg[91]} {x1y1_cfg[92]} {x1y1_cfg[93]} {x1y1_cfg[94]} {x1y1_cfg[95]} {x1y1_cfg[96]} {x1y1_cfg[97]} {x1y1_cfg[98]} {x1y1_cfg[99]} {x1y1_cfg[9]} {x1y1_clk} {x1y1_clknet_0_clk} {x1y1_clknet_1_0__leaf_clk} {x1y1_clknet_1_1__leaf_clk} {x1y1_e_in[1]} {x1y1_e_in[2]} {x1y1_e_in[3]} {x1y1_e_out[0]} {x1y1_e_out[1]} {x1y1_e_out[2]} {x1y1_e_out[3]} {x1y1_g_slice_0__u_slice__00_} {x1y1_g_slice_0__u_slice__01_} {x1y1_g_slice_0__u_slice__02_} {x1y1_g_slice_0__u_slice__03_} {x1y1_g_slice_0__u_slice__04_} {x1y1_g_slice_0__u_slice__05_} {x1y1_g_slice_0__u_slice__06_} {x1y1_g_slice_0__u_slice__07_} {x1y1_g_slice_0__u_slice__08_} {x1y1_g_slice_0__u_slice_ff_q} {x1y1_g_slice_1__u_slice__00_} {x1y1_g_slice_1__u_slice__01_} {x1y1_g_slice_1__u_slice__02_} {x1y1_g_slice_1__u_slice__03_} {x1y1_g_slice_1__u_slice__04_} {x1y1_g_slice_1__u_slice__05_} {x1y1_g_slice_1__u_slice__06_} {x1y1_g_slice_1__u_slice__07_} {x1y1_g_slice_1__u_slice__08_} {x1y1_g_slice_1__u_slice_ff_q} {x1y1_g_slice_2__u_slice__00_} {x1y1_g_slice_2__u_slice__01_} {x1y1_g_slice_2__u_slice__02_} {x1y1_g_slice_2__u_slice__03_} {x1y1_g_slice_2__u_slice__04_} {x1y1_g_slice_2__u_slice__05_} {x1y1_g_slice_2__u_slice__06_} {x1y1_g_slice_2__u_slice__07_} {x1y1_g_slice_2__u_slice__08_} {x1y1_g_slice_2__u_slice_ff_q} {x1y1_g_slice_3__u_slice__00_} {x1y1_g_slice_3__u_slice__01_} {x1y1_g_slice_3__u_slice__02_} {x1y1_g_slice_3__u_slice__03_} {x1y1_g_slice_3__u_slice__04_} {x1y1_g_slice_3__u_slice__05_} {x1y1_g_slice_3__u_slice__06_} {x1y1_g_slice_3__u_slice__07_} {x1y1_g_slice_3__u_slice__08_} {x1y1_g_slice_3__u_slice_ff_q} {x1y1_lut_in[0]} {x1y1_lut_in[10]} {x1y1_lut_in[11]} {x1y1_lut_in[12]} {x1y1_lut_in[13]} {x1y1_lut_in[14]} {x1y1_lut_in[15]} {x1y1_lut_in[1]} {x1y1_lut_in[2]} {x1y1_lut_in[3]} {x1y1_lut_in[4]} {x1y1_lut_in[5]} {x1y1_lut_in[6]} {x1y1_lut_in[7]} {x1y1_lut_in[8]} {x1y1_lut_in[9]} {x1y1_n_out[0]} {x1y1_n_out[1]} {x1y1_n_out[2]} {x1y1_n_out[3]} {x1y1_s_in[1]} {x1y1_s_in[2]} {x1y1_s_in[3]} {x1y1_s_out[0]} {x1y1_s_out[1]} {x1y1_s_out[2]} {x1y1_s_out[3]} {x1y1_u_sm__000_} {x1y1_u_sm__002_} {x1y1_u_sm__003_} {x1y1_u_sm__005_} {x1y1_u_sm__008_} {x1y1_u_sm__009_} {x1y1_u_sm__010_} {x1y1_u_sm__011_} {x1y1_u_sm__012_} {x1y1_u_sm__013_} {x1y1_u_sm__014_} {x1y1_u_sm__015_} {x1y1_u_sm__016_} {x1y1_u_sm__017_} {x1y1_u_sm__018_} {x1y1_u_sm__019_} {x1y1_u_sm__020_} {x1y1_u_sm__021_} {x1y1_u_sm__022_} {x1y1_u_sm__023_} {x1y1_u_sm__024_} {x1y1_u_sm__025_} {x1y1_u_sm__026_} {x1y1_u_sm__027_} {x1y1_u_sm__028_} {x1y1_u_sm__029_} {x1y1_u_sm__030_} {x1y1_u_sm__031_} {x1y1_u_sm__032_} {x1y1_u_sm__033_} {x1y1_u_sm__034_} {x1y1_u_sm__035_} {x1y1_u_sm__036_} {x1y1_u_sm__037_} {x1y1_u_sm__038_} {x1y1_u_sm__039_} {x1y1_u_sm__040_} {x1y1_u_sm__041_} {x1y1_u_sm__042_} {x1y1_u_sm__043_} {x1y1_u_sm__044_} {x1y1_u_sm__045_} {x1y1_u_sm__046_} {x1y1_u_sm__047_} {x1y1_u_sm__048_} {x1y1_u_sm__049_} {x1y1_u_sm__050_} {x1y1_u_sm__051_} {x1y1_u_sm__052_} {x1y1_u_sm__053_} {x1y1_u_sm__054_} {x1y1_u_sm__055_} {x1y1_u_sm__056_} {x1y1_u_sm__057_} {x1y1_u_sm__058_} {x1y1_u_sm__059_} {x1y1_u_sm__060_} {x1y1_u_sm__061_} {x1y1_u_sm__062_} {x1y1_u_sm__063_} {x1y1_u_sm__064_} {x1y1_u_sm__065_} {x1y1_u_sm__066_} {x1y1_u_sm__067_} {x1y1_u_sm__068_} {x1y1_u_sm__069_} {x1y1_u_sm__070_} {x1y1_u_sm__071_} {x1y1_u_sm__072_} {x1y1_u_sm__073_} {x1y1_u_sm__074_} {x1y1_u_sm__075_} {x1y1_u_sm__076_} {x1y1_u_sm__077_} {x1y1_u_sm__078_} {x1y1_u_sm__079_} {x1y1_u_sm__080_} {x1y1_u_sm__081_} {x1y1_u_sm__082_} {x1y1_u_sm__083_} {x1y1_u_sm__084_} {x1y1_u_sm__085_} {x1y1_u_sm__086_} {x1y1_u_sm__087_} {x1y1_u_sm__088_} {x1y1_u_sm__089_} {x1y1_u_sm__090_} {x1y1_u_sm__091_} {x1y1_u_sm__092_} {x1y1_u_sm__093_} {x1y1_u_sm__094_} {x1y1_u_sm__095_} {x1y1_u_sm__096_} {x1y1_u_sm__097_} {x1y1_u_sm__098_} {x1y1_u_sm__099_} {x1y1_u_sm_net13} {x1y1_u_sm_net14} {x1y1_u_sm_net15} {x1y1_u_sm_net16} {x1y1_u_sm_net17} {x1y1_u_sm_net18} {x1y1_u_sm_net19} {x1y1_u_sm_net20} {x1y1_w_out[0]} {x1y1_w_out[1]} {x1y1_w_out[2]} {x1y1_w_out[3]} {x1y2_bel_en[0]} {x1y2_bel_en[1]} {x1y2_bel_en[2]} {x1y2_bel_en[3]} {x1y2_bel_o[0]} {x1y2_bel_o[1]} {x1y2_bel_o[2]} {x1y2_bel_o[3]} {x1y2_bel_sr[0]} {x1y2_cfg[0]} {x1y2_cfg[100]} {x1y2_cfg[101]} {x1y2_cfg[102]} {x1y2_cfg[103]} {x1y2_cfg[104]} {x1y2_cfg[105]} {x1y2_cfg[106]} {x1y2_cfg[107]} {x1y2_cfg[108]} {x1y2_cfg[109]} {x1y2_cfg[10]} {x1y2_cfg[110]} {x1y2_cfg[111]} {x1y2_cfg[112]} {x1y2_cfg[113]} {x1y2_cfg[114]} {x1y2_cfg[115]} {x1y2_cfg[116]} {x1y2_cfg[117]} {x1y2_cfg[118]} {x1y2_cfg[119]} {x1y2_cfg[11]} {x1y2_cfg[120]} {x1y2_cfg[121]} {x1y2_cfg[122]} {x1y2_cfg[123]} {x1y2_cfg[124]} {x1y2_cfg[125]} {x1y2_cfg[126]} {x1y2_cfg[127]} {x1y2_cfg[128]} {x1y2_cfg[129]} {x1y2_cfg[12]} {x1y2_cfg[130]} {x1y2_cfg[131]} {x1y2_cfg[132]} {x1y2_cfg[133]} {x1y2_cfg[134]} {x1y2_cfg[135]} {x1y2_cfg[136]} {x1y2_cfg[137]} {x1y2_cfg[138]} {x1y2_cfg[139]} {x1y2_cfg[13]} {x1y2_cfg[140]} {x1y2_cfg[141]} {x1y2_cfg[142]} {x1y2_cfg[143]} {x1y2_cfg[144]} {x1y2_cfg[145]} {x1y2_cfg[146]} {x1y2_cfg[147]} {x1y2_cfg[148]} {x1y2_cfg[149]} {x1y2_cfg[14]} {x1y2_cfg[150]} {x1y2_cfg[151]} {x1y2_cfg[152]} {x1y2_cfg[153]} {x1y2_cfg[154]} {x1y2_cfg[155]} {x1y2_cfg[156]} {x1y2_cfg[157]} {x1y2_cfg[15]} {x1y2_cfg[16]} {x1y2_cfg[17]} {x1y2_cfg[18]} {x1y2_cfg[19]} {x1y2_cfg[1]} {x1y2_cfg[20]} {x1y2_cfg[21]} {x1y2_cfg[22]} {x1y2_cfg[23]} {x1y2_cfg[24]} {x1y2_cfg[25]} {x1y2_cfg[26]} {x1y2_cfg[27]} {x1y2_cfg[28]} {x1y2_cfg[29]} {x1y2_cfg[2]} {x1y2_cfg[30]} {x1y2_cfg[31]} {x1y2_cfg[32]} {x1y2_cfg[33]} {x1y2_cfg[34]} {x1y2_cfg[35]} {x1y2_cfg[36]} {x1y2_cfg[37]} {x1y2_cfg[38]} {x1y2_cfg[39]} {x1y2_cfg[3]} {x1y2_cfg[40]} {x1y2_cfg[41]} {x1y2_cfg[42]} {x1y2_cfg[43]} {x1y2_cfg[44]} {x1y2_cfg[45]} {x1y2_cfg[46]} {x1y2_cfg[47]} {x1y2_cfg[48]} {x1y2_cfg[49]} {x1y2_cfg[4]} {x1y2_cfg[50]} {x1y2_cfg[51]} {x1y2_cfg[52]} {x1y2_cfg[53]} {x1y2_cfg[54]} {x1y2_cfg[55]} {x1y2_cfg[56]} {x1y2_cfg[57]} {x1y2_cfg[58]} {x1y2_cfg[59]} {x1y2_cfg[5]} {x1y2_cfg[60]} {x1y2_cfg[61]} {x1y2_cfg[62]} {x1y2_cfg[63]} {x1y2_cfg[64]} {x1y2_cfg[65]} {x1y2_cfg[66]} {x1y2_cfg[67]} {x1y2_cfg[68]} {x1y2_cfg[69]} {x1y2_cfg[6]} {x1y2_cfg[70]} {x1y2_cfg[71]} {x1y2_cfg[72]} {x1y2_cfg[73]} {x1y2_cfg[74]} {x1y2_cfg[75]} {x1y2_cfg[76]} {x1y2_cfg[77]} {x1y2_cfg[78]} {x1y2_cfg[79]} {x1y2_cfg[7]} {x1y2_cfg[80]} {x1y2_cfg[81]} {x1y2_cfg[82]} {x1y2_cfg[83]} {x1y2_cfg[84]} {x1y2_cfg[85]} {x1y2_cfg[86]} {x1y2_cfg[87]} {x1y2_cfg[88]} {x1y2_cfg[89]} {x1y2_cfg[8]} {x1y2_cfg[90]} {x1y2_cfg[91]} {x1y2_cfg[92]} {x1y2_cfg[93]} {x1y2_cfg[94]} {x1y2_cfg[95]} {x1y2_cfg[96]} {x1y2_cfg[97]} {x1y2_cfg[98]} {x1y2_cfg[99]} {x1y2_cfg[9]} {x1y2_clk} {x1y2_clknet_0_clk} {x1y2_clknet_1_0__leaf_clk} {x1y2_clknet_1_1__leaf_clk} {x1y2_e_in[0]} {x1y2_e_in[1]} {x1y2_e_in[2]} {x1y2_e_in[3]} {x1y2_e_out[0]} {x1y2_e_out[1]} {x1y2_e_out[2]} {x1y2_e_out[3]} {x1y2_g_slice_0__u_slice__00_} {x1y2_g_slice_0__u_slice__01_} {x1y2_g_slice_0__u_slice__02_} {x1y2_g_slice_0__u_slice__03_} {x1y2_g_slice_0__u_slice__04_} {x1y2_g_slice_0__u_slice__05_} {x1y2_g_slice_0__u_slice__06_} {x1y2_g_slice_0__u_slice__07_} {x1y2_g_slice_0__u_slice__08_} {x1y2_g_slice_0__u_slice_ff_q} {x1y2_g_slice_1__u_slice__00_} {x1y2_g_slice_1__u_slice__01_} {x1y2_g_slice_1__u_slice__02_} {x1y2_g_slice_1__u_slice__03_} {x1y2_g_slice_1__u_slice__04_} {x1y2_g_slice_1__u_slice__05_} {x1y2_g_slice_1__u_slice__06_} {x1y2_g_slice_1__u_slice__07_} {x1y2_g_slice_1__u_slice__08_} {x1y2_g_slice_1__u_slice_ff_q} {x1y2_g_slice_2__u_slice__00_} {x1y2_g_slice_2__u_slice__01_} {x1y2_g_slice_2__u_slice__02_} {x1y2_g_slice_2__u_slice__03_} {x1y2_g_slice_2__u_slice__04_} {x1y2_g_slice_2__u_slice__05_} {x1y2_g_slice_2__u_slice__06_} {x1y2_g_slice_2__u_slice__07_} {x1y2_g_slice_2__u_slice__08_} {x1y2_g_slice_2__u_slice_ff_q} {x1y2_g_slice_3__u_slice__00_} {x1y2_g_slice_3__u_slice__01_} {x1y2_g_slice_3__u_slice__02_} {x1y2_g_slice_3__u_slice__03_} {x1y2_g_slice_3__u_slice__04_} {x1y2_g_slice_3__u_slice__05_} {x1y2_g_slice_3__u_slice__06_} {x1y2_g_slice_3__u_slice__07_} {x1y2_g_slice_3__u_slice__08_} {x1y2_g_slice_3__u_slice_ff_q} {x1y2_lut_in[0]} {x1y2_lut_in[10]} {x1y2_lut_in[11]} {x1y2_lut_in[12]} {x1y2_lut_in[13]} {x1y2_lut_in[14]} {x1y2_lut_in[15]} {x1y2_lut_in[1]} {x1y2_lut_in[2]} {x1y2_lut_in[3]} {x1y2_lut_in[4]} {x1y2_lut_in[5]} {x1y2_lut_in[6]} {x1y2_lut_in[7]} {x1y2_lut_in[8]} {x1y2_lut_in[9]} {x1y2_n_in[0]} {x1y2_n_in[1]} {x1y2_n_in[2]} {x1y2_n_in[3]} {x1y2_n_out[0]} {x1y2_n_out[1]} {x1y2_n_out[2]} {x1y2_n_out[3]} {x1y2_s_out[0]} {x1y2_s_out[1]} {x1y2_s_out[2]} {x1y2_s_out[3]} {x1y2_u_sm__000_} {x1y2_u_sm__002_} {x1y2_u_sm__003_} {x1y2_u_sm__005_} {x1y2_u_sm__008_} {x1y2_u_sm__009_} {x1y2_u_sm__010_} {x1y2_u_sm__011_} {x1y2_u_sm__012_} {x1y2_u_sm__013_} {x1y2_u_sm__014_} {x1y2_u_sm__015_} {x1y2_u_sm__016_} {x1y2_u_sm__017_} {x1y2_u_sm__018_} {x1y2_u_sm__019_} {x1y2_u_sm__020_} {x1y2_u_sm__021_} {x1y2_u_sm__022_} {x1y2_u_sm__023_} {x1y2_u_sm__024_} {x1y2_u_sm__025_} {x1y2_u_sm__026_} {x1y2_u_sm__027_} {x1y2_u_sm__028_} {x1y2_u_sm__029_} {x1y2_u_sm__030_} {x1y2_u_sm__031_} {x1y2_u_sm__032_} {x1y2_u_sm__033_} {x1y2_u_sm__034_} {x1y2_u_sm__035_} {x1y2_u_sm__036_} {x1y2_u_sm__037_} {x1y2_u_sm__038_} {x1y2_u_sm__039_} {x1y2_u_sm__040_} {x1y2_u_sm__041_} {x1y2_u_sm__042_} {x1y2_u_sm__043_} {x1y2_u_sm__044_} {x1y2_u_sm__045_} {x1y2_u_sm__046_} {x1y2_u_sm__047_} {x1y2_u_sm__048_} {x1y2_u_sm__049_} {x1y2_u_sm__050_} {x1y2_u_sm__051_} {x1y2_u_sm__052_} {x1y2_u_sm__053_} {x1y2_u_sm__054_} {x1y2_u_sm__055_} {x1y2_u_sm__056_} {x1y2_u_sm__057_} {x1y2_u_sm__058_} {x1y2_u_sm__059_} {x1y2_u_sm__060_} {x1y2_u_sm__061_} {x1y2_u_sm__062_} {x1y2_u_sm__063_} {x1y2_u_sm__064_} {x1y2_u_sm__065_} {x1y2_u_sm__066_} {x1y2_u_sm__067_} {x1y2_u_sm__068_} {x1y2_u_sm__069_} {x1y2_u_sm__070_} {x1y2_u_sm__071_} {x1y2_u_sm__072_} {x1y2_u_sm__073_} {x1y2_u_sm__074_} {x1y2_u_sm__075_} {x1y2_u_sm__076_} {x1y2_u_sm__077_} {x1y2_u_sm__078_} {x1y2_u_sm__079_} {x1y2_u_sm__080_} {x1y2_u_sm__081_} {x1y2_u_sm__082_} {x1y2_u_sm__083_} {x1y2_u_sm__084_} {x1y2_u_sm__085_} {x1y2_u_sm__086_} {x1y2_u_sm__087_} {x1y2_u_sm__088_} {x1y2_u_sm__089_} {x1y2_u_sm__090_} {x1y2_u_sm__091_} {x1y2_u_sm__092_} {x1y2_u_sm__093_} {x1y2_u_sm__094_} {x1y2_u_sm__095_} {x1y2_u_sm__096_} {x1y2_u_sm__097_} {x1y2_u_sm__098_} {x1y2_u_sm__099_} {x1y2_u_sm_net13} {x1y2_u_sm_net14} {x1y2_u_sm_net15} {x1y2_u_sm_net16} {x1y2_u_sm_net17} {x1y2_u_sm_net18} {x1y2_u_sm_net19} {x1y2_u_sm_net20} {x1y2_w_out[0]} {x1y2_w_out[1]} {x1y2_w_out[2]} {x1y2_w_out[3]} {x2y1_bel_en[0]} {x2y1_bel_en[1]} {x2y1_bel_en[2]} {x2y1_bel_en[3]} {x2y1_bel_o[0]} {x2y1_bel_o[1]} {x2y1_bel_o[2]} {x2y1_bel_o[3]} {x2y1_bel_sr[0]} {x2y1_cfg[0]} {x2y1_cfg[100]} {x2y1_cfg[101]} {x2y1_cfg[102]} {x2y1_cfg[103]} {x2y1_cfg[104]} {x2y1_cfg[105]} {x2y1_cfg[106]} {x2y1_cfg[107]} {x2y1_cfg[108]} {x2y1_cfg[109]} {x2y1_cfg[10]} {x2y1_cfg[110]} {x2y1_cfg[111]} {x2y1_cfg[112]} {x2y1_cfg[113]} {x2y1_cfg[114]} {x2y1_cfg[115]} {x2y1_cfg[116]} {x2y1_cfg[117]} {x2y1_cfg[118]} {x2y1_cfg[119]} {x2y1_cfg[11]} {x2y1_cfg[120]} {x2y1_cfg[121]} {x2y1_cfg[122]} {x2y1_cfg[123]} {x2y1_cfg[124]} {x2y1_cfg[125]} {x2y1_cfg[126]} {x2y1_cfg[127]} {x2y1_cfg[128]} {x2y1_cfg[129]} {x2y1_cfg[12]} {x2y1_cfg[130]} {x2y1_cfg[131]} {x2y1_cfg[132]} {x2y1_cfg[133]} {x2y1_cfg[134]} {x2y1_cfg[135]} {x2y1_cfg[136]} {x2y1_cfg[137]} {x2y1_cfg[138]} {x2y1_cfg[139]} {x2y1_cfg[13]} {x2y1_cfg[140]} {x2y1_cfg[141]} {x2y1_cfg[142]} {x2y1_cfg[143]} {x2y1_cfg[144]} {x2y1_cfg[145]} {x2y1_cfg[146]} {x2y1_cfg[147]} {x2y1_cfg[148]} {x2y1_cfg[149]} {x2y1_cfg[14]} {x2y1_cfg[150]} {x2y1_cfg[151]} {x2y1_cfg[152]} {x2y1_cfg[153]} {x2y1_cfg[154]} {x2y1_cfg[155]} {x2y1_cfg[156]} {x2y1_cfg[157]} {x2y1_cfg[15]} {x2y1_cfg[16]} {x2y1_cfg[17]} {x2y1_cfg[18]} {x2y1_cfg[19]} {x2y1_cfg[1]} {x2y1_cfg[20]} {x2y1_cfg[21]} {x2y1_cfg[22]} {x2y1_cfg[23]} {x2y1_cfg[24]} {x2y1_cfg[25]} {x2y1_cfg[26]} {x2y1_cfg[27]} {x2y1_cfg[28]} {x2y1_cfg[29]} {x2y1_cfg[2]} {x2y1_cfg[30]} {x2y1_cfg[31]} {x2y1_cfg[32]} {x2y1_cfg[33]} {x2y1_cfg[34]} {x2y1_cfg[35]} {x2y1_cfg[36]} {x2y1_cfg[37]} {x2y1_cfg[38]} {x2y1_cfg[39]} {x2y1_cfg[3]} {x2y1_cfg[40]} {x2y1_cfg[41]} {x2y1_cfg[42]} {x2y1_cfg[43]} {x2y1_cfg[44]} {x2y1_cfg[45]} {x2y1_cfg[46]} {x2y1_cfg[47]} {x2y1_cfg[48]} {x2y1_cfg[49]} {x2y1_cfg[4]} {x2y1_cfg[50]} {x2y1_cfg[51]} {x2y1_cfg[52]} {x2y1_cfg[53]} {x2y1_cfg[54]} {x2y1_cfg[55]} {x2y1_cfg[56]} {x2y1_cfg[57]} {x2y1_cfg[58]} {x2y1_cfg[59]} {x2y1_cfg[5]} {x2y1_cfg[60]} {x2y1_cfg[61]} {x2y1_cfg[62]} {x2y1_cfg[63]} {x2y1_cfg[64]} {x2y1_cfg[65]} {x2y1_cfg[66]} {x2y1_cfg[67]} {x2y1_cfg[68]} {x2y1_cfg[69]} {x2y1_cfg[6]} {x2y1_cfg[70]} {x2y1_cfg[71]} {x2y1_cfg[72]} {x2y1_cfg[73]} {x2y1_cfg[74]} {x2y1_cfg[75]} {x2y1_cfg[76]} {x2y1_cfg[77]} {x2y1_cfg[78]} {x2y1_cfg[79]} {x2y1_cfg[7]} {x2y1_cfg[80]} {x2y1_cfg[81]} {x2y1_cfg[82]} {x2y1_cfg[83]} {x2y1_cfg[84]} {x2y1_cfg[85]} {x2y1_cfg[86]} {x2y1_cfg[87]} {x2y1_cfg[88]} {x2y1_cfg[89]} {x2y1_cfg[8]} {x2y1_cfg[90]} {x2y1_cfg[91]} {x2y1_cfg[92]} {x2y1_cfg[93]} {x2y1_cfg[94]} {x2y1_cfg[95]} {x2y1_cfg[96]} {x2y1_cfg[97]} {x2y1_cfg[98]} {x2y1_cfg[99]} {x2y1_cfg[9]} {x2y1_clk} {x2y1_clknet_0_clk} {x2y1_clknet_1_0__leaf_clk} {x2y1_clknet_1_1__leaf_clk} {x2y1_e_out[0]} {x2y1_e_out[1]} {x2y1_e_out[2]} {x2y1_e_out[3]} {x2y1_g_slice_0__u_slice__00_} {x2y1_g_slice_0__u_slice__01_} {x2y1_g_slice_0__u_slice__02_} {x2y1_g_slice_0__u_slice__03_} {x2y1_g_slice_0__u_slice__04_} {x2y1_g_slice_0__u_slice__05_} {x2y1_g_slice_0__u_slice__06_} {x2y1_g_slice_0__u_slice__07_} {x2y1_g_slice_0__u_slice__08_} {x2y1_g_slice_0__u_slice_ff_q} {x2y1_g_slice_1__u_slice__00_} {x2y1_g_slice_1__u_slice__01_} {x2y1_g_slice_1__u_slice__02_} {x2y1_g_slice_1__u_slice__03_} {x2y1_g_slice_1__u_slice__04_} {x2y1_g_slice_1__u_slice__05_} {x2y1_g_slice_1__u_slice__06_} {x2y1_g_slice_1__u_slice__07_} {x2y1_g_slice_1__u_slice__08_} {x2y1_g_slice_1__u_slice_ff_q} {x2y1_g_slice_2__u_slice__00_} {x2y1_g_slice_2__u_slice__01_} {x2y1_g_slice_2__u_slice__02_} {x2y1_g_slice_2__u_slice__03_} {x2y1_g_slice_2__u_slice__04_} {x2y1_g_slice_2__u_slice__05_} {x2y1_g_slice_2__u_slice__06_} {x2y1_g_slice_2__u_slice__07_} {x2y1_g_slice_2__u_slice__08_} {x2y1_g_slice_2__u_slice_ff_q} {x2y1_g_slice_3__u_slice__00_} {x2y1_g_slice_3__u_slice__01_} {x2y1_g_slice_3__u_slice__02_} {x2y1_g_slice_3__u_slice__03_} {x2y1_g_slice_3__u_slice__04_} {x2y1_g_slice_3__u_slice__05_} {x2y1_g_slice_3__u_slice__06_} {x2y1_g_slice_3__u_slice__07_} {x2y1_g_slice_3__u_slice__08_} {x2y1_g_slice_3__u_slice_ff_q} {x2y1_lut_in[0]} {x2y1_lut_in[10]} {x2y1_lut_in[11]} {x2y1_lut_in[12]} {x2y1_lut_in[13]} {x2y1_lut_in[14]} {x2y1_lut_in[15]} {x2y1_lut_in[1]} {x2y1_lut_in[2]} {x2y1_lut_in[3]} {x2y1_lut_in[4]} {x2y1_lut_in[5]} {x2y1_lut_in[6]} {x2y1_lut_in[7]} {x2y1_lut_in[8]} {x2y1_lut_in[9]} {x2y1_n_out[0]} {x2y1_n_out[1]} {x2y1_n_out[2]} {x2y1_n_out[3]} {x2y1_s_in[0]} {x2y1_s_in[1]} {x2y1_s_in[2]} {x2y1_s_in[3]} {x2y1_s_out[0]} {x2y1_s_out[1]} {x2y1_s_out[2]} {x2y1_s_out[3]} {x2y1_u_sm__000_} {x2y1_u_sm__002_} {x2y1_u_sm__003_} {x2y1_u_sm__005_} {x2y1_u_sm__008_} {x2y1_u_sm__009_} {x2y1_u_sm__010_} {x2y1_u_sm__011_} {x2y1_u_sm__012_} {x2y1_u_sm__013_} {x2y1_u_sm__014_} {x2y1_u_sm__015_} {x2y1_u_sm__016_} {x2y1_u_sm__017_} {x2y1_u_sm__018_} {x2y1_u_sm__019_} {x2y1_u_sm__020_} {x2y1_u_sm__021_} {x2y1_u_sm__022_} {x2y1_u_sm__023_} {x2y1_u_sm__024_} {x2y1_u_sm__025_} {x2y1_u_sm__026_} {x2y1_u_sm__027_} {x2y1_u_sm__028_} {x2y1_u_sm__029_} {x2y1_u_sm__030_} {x2y1_u_sm__031_} {x2y1_u_sm__032_} {x2y1_u_sm__033_} {x2y1_u_sm__034_} {x2y1_u_sm__035_} {x2y1_u_sm__036_} {x2y1_u_sm__037_} {x2y1_u_sm__038_} {x2y1_u_sm__039_} {x2y1_u_sm__040_} {x2y1_u_sm__041_} {x2y1_u_sm__042_} {x2y1_u_sm__043_} {x2y1_u_sm__044_} {x2y1_u_sm__045_} {x2y1_u_sm__046_} {x2y1_u_sm__047_} {x2y1_u_sm__048_} {x2y1_u_sm__049_} {x2y1_u_sm__050_} {x2y1_u_sm__051_} {x2y1_u_sm__052_} {x2y1_u_sm__053_} {x2y1_u_sm__054_} {x2y1_u_sm__055_} {x2y1_u_sm__056_} {x2y1_u_sm__057_} {x2y1_u_sm__058_} {x2y1_u_sm__059_} {x2y1_u_sm__060_} {x2y1_u_sm__061_} {x2y1_u_sm__062_} {x2y1_u_sm__063_} {x2y1_u_sm__064_} {x2y1_u_sm__065_} {x2y1_u_sm__066_} {x2y1_u_sm__067_} {x2y1_u_sm__068_} {x2y1_u_sm__069_} {x2y1_u_sm__070_} {x2y1_u_sm__071_} {x2y1_u_sm__072_} {x2y1_u_sm__073_} {x2y1_u_sm__074_} {x2y1_u_sm__075_} {x2y1_u_sm__076_} {x2y1_u_sm__077_} {x2y1_u_sm__078_} {x2y1_u_sm__079_} {x2y1_u_sm__080_} {x2y1_u_sm__081_} {x2y1_u_sm__082_} {x2y1_u_sm__083_} {x2y1_u_sm__084_} {x2y1_u_sm__085_} {x2y1_u_sm__086_} {x2y1_u_sm__087_} {x2y1_u_sm__088_} {x2y1_u_sm__089_} {x2y1_u_sm__090_} {x2y1_u_sm__091_} {x2y1_u_sm__092_} {x2y1_u_sm__093_} {x2y1_u_sm__094_} {x2y1_u_sm__095_} {x2y1_u_sm__096_} {x2y1_u_sm__097_} {x2y1_u_sm__098_} {x2y1_u_sm__099_} {x2y1_u_sm_net13} {x2y1_u_sm_net14} {x2y1_u_sm_net15} {x2y1_u_sm_net16} {x2y1_u_sm_net17} {x2y1_u_sm_net18} {x2y1_u_sm_net19} {x2y1_u_sm_net20} {x2y1_w_in[1]} {x2y1_w_in[2]} {x2y1_w_in[3]} {x2y1_w_out[0]} {x2y1_w_out[1]} {x2y1_w_out[2]} {x2y1_w_out[3]} {x2y2_bel_en[0]} {x2y2_bel_en[1]} {x2y2_bel_en[2]} {x2y2_bel_en[3]} {x2y2_bel_o[0]} {x2y2_bel_o[1]} {x2y2_bel_o[2]} {x2y2_bel_o[3]} {x2y2_bel_sr[0]} {x2y2_cfg[0]} {x2y2_cfg[100]} {x2y2_cfg[101]} {x2y2_cfg[102]} {x2y2_cfg[103]} {x2y2_cfg[104]} {x2y2_cfg[105]} {x2y2_cfg[106]} {x2y2_cfg[107]} {x2y2_cfg[108]} {x2y2_cfg[109]} {x2y2_cfg[10]} {x2y2_cfg[110]} {x2y2_cfg[111]} {x2y2_cfg[112]} {x2y2_cfg[113]} {x2y2_cfg[114]} {x2y2_cfg[115]} {x2y2_cfg[116]} {x2y2_cfg[117]} {x2y2_cfg[118]} {x2y2_cfg[119]} {x2y2_cfg[11]} {x2y2_cfg[120]} {x2y2_cfg[121]} {x2y2_cfg[122]} {x2y2_cfg[123]} {x2y2_cfg[124]} {x2y2_cfg[125]} {x2y2_cfg[126]} {x2y2_cfg[127]} {x2y2_cfg[128]} {x2y2_cfg[129]} {x2y2_cfg[12]} {x2y2_cfg[130]} {x2y2_cfg[131]} {x2y2_cfg[132]} {x2y2_cfg[133]} {x2y2_cfg[134]} {x2y2_cfg[135]} {x2y2_cfg[136]} {x2y2_cfg[137]} {x2y2_cfg[138]} {x2y2_cfg[139]} {x2y2_cfg[13]} {x2y2_cfg[140]} {x2y2_cfg[141]} {x2y2_cfg[142]} {x2y2_cfg[143]} {x2y2_cfg[144]} {x2y2_cfg[145]} {x2y2_cfg[146]} {x2y2_cfg[147]} {x2y2_cfg[148]} {x2y2_cfg[149]} {x2y2_cfg[14]} {x2y2_cfg[150]} {x2y2_cfg[151]} {x2y2_cfg[152]} {x2y2_cfg[153]} {x2y2_cfg[154]} {x2y2_cfg[155]} {x2y2_cfg[156]} {x2y2_cfg[157]} {x2y2_cfg[15]} {x2y2_cfg[16]} {x2y2_cfg[17]} {x2y2_cfg[18]} {x2y2_cfg[19]} {x2y2_cfg[1]} {x2y2_cfg[20]} {x2y2_cfg[21]} {x2y2_cfg[22]} {x2y2_cfg[23]} {x2y2_cfg[24]} {x2y2_cfg[25]} {x2y2_cfg[26]} {x2y2_cfg[27]} {x2y2_cfg[28]} {x2y2_cfg[29]} {x2y2_cfg[2]} {x2y2_cfg[30]} {x2y2_cfg[31]} {x2y2_cfg[32]} {x2y2_cfg[33]} {x2y2_cfg[34]} {x2y2_cfg[35]} {x2y2_cfg[36]} {x2y2_cfg[37]} {x2y2_cfg[38]} {x2y2_cfg[39]} {x2y2_cfg[3]} {x2y2_cfg[40]} {x2y2_cfg[41]} {x2y2_cfg[42]} {x2y2_cfg[43]} {x2y2_cfg[44]} {x2y2_cfg[45]} {x2y2_cfg[46]} {x2y2_cfg[47]} {x2y2_cfg[48]} {x2y2_cfg[49]} {x2y2_cfg[4]} {x2y2_cfg[50]} {x2y2_cfg[51]} {x2y2_cfg[52]} {x2y2_cfg[53]} {x2y2_cfg[54]} {x2y2_cfg[55]} {x2y2_cfg[56]} {x2y2_cfg[57]} {x2y2_cfg[58]} {x2y2_cfg[59]} {x2y2_cfg[5]} {x2y2_cfg[60]} {x2y2_cfg[61]} {x2y2_cfg[62]} {x2y2_cfg[63]} {x2y2_cfg[64]} {x2y2_cfg[65]} {x2y2_cfg[66]} {x2y2_cfg[67]} {x2y2_cfg[68]} {x2y2_cfg[69]} {x2y2_cfg[6]} {x2y2_cfg[70]} {x2y2_cfg[71]} {x2y2_cfg[72]} {x2y2_cfg[73]} {x2y2_cfg[74]} {x2y2_cfg[75]} {x2y2_cfg[76]} {x2y2_cfg[77]} {x2y2_cfg[78]} {x2y2_cfg[79]} {x2y2_cfg[7]} {x2y2_cfg[80]} {x2y2_cfg[81]} {x2y2_cfg[82]} {x2y2_cfg[83]} {x2y2_cfg[84]} {x2y2_cfg[85]} {x2y2_cfg[86]} {x2y2_cfg[87]} {x2y2_cfg[88]} {x2y2_cfg[89]} {x2y2_cfg[8]} {x2y2_cfg[90]} {x2y2_cfg[91]} {x2y2_cfg[92]} {x2y2_cfg[93]} {x2y2_cfg[94]} {x2y2_cfg[95]} {x2y2_cfg[96]} {x2y2_cfg[97]} {x2y2_cfg[98]} {x2y2_cfg[99]} {x2y2_cfg[9]} {x2y2_clk} {x2y2_clknet_0_clk} {x2y2_clknet_1_0__leaf_clk} {x2y2_clknet_1_1__leaf_clk} {x2y2_e_out[0]} {x2y2_e_out[1]} {x2y2_e_out[2]} {x2y2_e_out[3]} {x2y2_g_slice_0__u_slice__00_} {x2y2_g_slice_0__u_slice__01_} {x2y2_g_slice_0__u_slice__02_} {x2y2_g_slice_0__u_slice__03_} {x2y2_g_slice_0__u_slice__04_} {x2y2_g_slice_0__u_slice__05_} {x2y2_g_slice_0__u_slice__06_} {x2y2_g_slice_0__u_slice__07_} {x2y2_g_slice_0__u_slice__08_} {x2y2_g_slice_0__u_slice_ff_q} {x2y2_g_slice_1__u_slice__00_} {x2y2_g_slice_1__u_slice__01_} {x2y2_g_slice_1__u_slice__02_} {x2y2_g_slice_1__u_slice__03_} {x2y2_g_slice_1__u_slice__04_} {x2y2_g_slice_1__u_slice__05_} {x2y2_g_slice_1__u_slice__06_} {x2y2_g_slice_1__u_slice__07_} {x2y2_g_slice_1__u_slice__08_} {x2y2_g_slice_1__u_slice_ff_q} {x2y2_g_slice_2__u_slice__00_} {x2y2_g_slice_2__u_slice__01_} {x2y2_g_slice_2__u_slice__02_} {x2y2_g_slice_2__u_slice__03_} {x2y2_g_slice_2__u_slice__04_} {x2y2_g_slice_2__u_slice__05_} {x2y2_g_slice_2__u_slice__06_} {x2y2_g_slice_2__u_slice__07_} {x2y2_g_slice_2__u_slice__08_} {x2y2_g_slice_2__u_slice_ff_q} {x2y2_g_slice_3__u_slice__00_} {x2y2_g_slice_3__u_slice__01_} {x2y2_g_slice_3__u_slice__02_} {x2y2_g_slice_3__u_slice__03_} {x2y2_g_slice_3__u_slice__04_} {x2y2_g_slice_3__u_slice__05_} {x2y2_g_slice_3__u_slice__06_} {x2y2_g_slice_3__u_slice__07_} {x2y2_g_slice_3__u_slice__08_} {x2y2_g_slice_3__u_slice_ff_q} {x2y2_lut_in[0]} {x2y2_lut_in[10]} {x2y2_lut_in[11]} {x2y2_lut_in[12]} {x2y2_lut_in[13]} {x2y2_lut_in[14]} {x2y2_lut_in[15]} {x2y2_lut_in[1]} {x2y2_lut_in[2]} {x2y2_lut_in[3]} {x2y2_lut_in[4]} {x2y2_lut_in[5]} {x2y2_lut_in[6]} {x2y2_lut_in[7]} {x2y2_lut_in[8]} {x2y2_lut_in[9]} {x2y2_n_in[0]} {x2y2_n_in[1]} {x2y2_n_in[2]} {x2y2_n_in[3]} {x2y2_n_out[0]} {x2y2_n_out[1]} {x2y2_n_out[2]} {x2y2_n_out[3]} {x2y2_s_out[0]} {x2y2_s_out[1]} {x2y2_s_out[2]} {x2y2_s_out[3]} {x2y2_u_sm__000_} {x2y2_u_sm__002_} {x2y2_u_sm__003_} {x2y2_u_sm__005_} {x2y2_u_sm__008_} {x2y2_u_sm__009_} {x2y2_u_sm__010_} {x2y2_u_sm__011_} {x2y2_u_sm__012_} {x2y2_u_sm__013_} {x2y2_u_sm__014_} {x2y2_u_sm__015_} {x2y2_u_sm__016_} {x2y2_u_sm__017_} {x2y2_u_sm__018_} {x2y2_u_sm__019_} {x2y2_u_sm__020_} {x2y2_u_sm__021_} {x2y2_u_sm__022_} {x2y2_u_sm__023_} {x2y2_u_sm__024_} {x2y2_u_sm__025_} {x2y2_u_sm__026_} {x2y2_u_sm__027_} {x2y2_u_sm__028_} {x2y2_u_sm__029_} {x2y2_u_sm__030_} {x2y2_u_sm__031_} {x2y2_u_sm__032_} {x2y2_u_sm__033_} {x2y2_u_sm__034_} {x2y2_u_sm__035_} {x2y2_u_sm__036_} {x2y2_u_sm__037_} {x2y2_u_sm__038_} {x2y2_u_sm__039_} {x2y2_u_sm__040_} {x2y2_u_sm__041_} {x2y2_u_sm__042_} {x2y2_u_sm__043_} {x2y2_u_sm__044_} {x2y2_u_sm__045_} {x2y2_u_sm__046_} {x2y2_u_sm__047_} {x2y2_u_sm__048_} {x2y2_u_sm__049_} {x2y2_u_sm__050_} {x2y2_u_sm__051_} {x2y2_u_sm__052_} {x2y2_u_sm__053_} {x2y2_u_sm__054_} {x2y2_u_sm__055_} {x2y2_u_sm__056_} {x2y2_u_sm__057_} {x2y2_u_sm__058_} {x2y2_u_sm__059_} {x2y2_u_sm__060_} {x2y2_u_sm__061_} {x2y2_u_sm__062_} {x2y2_u_sm__063_} {x2y2_u_sm__064_} {x2y2_u_sm__065_} {x2y2_u_sm__066_} {x2y2_u_sm__067_} {x2y2_u_sm__068_} {x2y2_u_sm__069_} {x2y2_u_sm__070_} {x2y2_u_sm__071_} {x2y2_u_sm__072_} {x2y2_u_sm__073_} {x2y2_u_sm__074_} {x2y2_u_sm__075_} {x2y2_u_sm__076_} {x2y2_u_sm__077_} {x2y2_u_sm__078_} {x2y2_u_sm__079_} {x2y2_u_sm__080_} {x2y2_u_sm__081_} {x2y2_u_sm__082_} {x2y2_u_sm__083_} {x2y2_u_sm__084_} {x2y2_u_sm__085_} {x2y2_u_sm__086_} {x2y2_u_sm__087_} {x2y2_u_sm__088_} {x2y2_u_sm__089_} {x2y2_u_sm__090_} {x2y2_u_sm__091_} {x2y2_u_sm__092_} {x2y2_u_sm__093_} {x2y2_u_sm__094_} {x2y2_u_sm__095_} {x2y2_u_sm__096_} {x2y2_u_sm__097_} {x2y2_u_sm__098_} {x2y2_u_sm__099_} {x2y2_u_sm_net13} {x2y2_u_sm_net14} {x2y2_u_sm_net15} {x2y2_u_sm_net16} {x2y2_u_sm_net17} {x2y2_u_sm_net18} {x2y2_u_sm_net19} {x2y2_u_sm_net20} {x2y2_w_in[0]} {x2y2_w_in[1]} {x2y2_w_in[2]} {x2y2_w_in[3]} {x2y2_w_out[0]} {x2y2_w_out[1]} {x2y2_w_out[2]} {x2y2_w_out[3]}]
set klt_spef_annotated 0
foreach klt_spef_net $klt_spef_nets {
    set klt_spef_have($klt_spef_net) 1
    if {[llength [get_nets -quiet $klt_spef_net]] > 0} {
        incr klt_spef_annotated
    }
}
set klt_design_total 0
set klt_design_annotated 0
set klt_design_missing {}
set klt_design_missing_limit 20
foreach klt_design_net [get_nets -quiet *] {
    if {![catch {
        set klt_pins [get_pins -quiet -of_objects $klt_design_net]
        expr {(([llength $klt_pins] == 0
                && [[sta::sta_to_db_net $klt_design_net] getTermCount] == 0)
            || ([llength $klt_pins] == 1
            && [get_property [lindex $klt_pins 0] direction] eq "output"))
            && [llength [get_ports -quiet -of_objects $klt_design_net]] == 0}
    } klt_no_load] && $klt_no_load} {continue}
    incr klt_design_total
    if {[info exists klt_spef_have([get_full_name $klt_design_net])]} {
        incr klt_design_annotated
    } elseif {[llength $klt_design_missing] < $klt_design_missing_limit} {
        lappend klt_design_missing [get_full_name $klt_design_net]
    }
}
puts "===KLT_STA_SPEF_NET_CHECK_BEGIN==="
puts "$klt_spef_annotated [llength $klt_spef_nets]"
puts "$klt_design_annotated $klt_design_total"
puts "===KLT_STA_SPEF_NET_CHECK_END==="
puts "===KLT_STA_SPEF_MISSING_NETS_BEGIN==="
foreach klt_missing_net $klt_design_missing {
    puts $klt_missing_net
}
puts "===KLT_STA_SPEF_MISSING_NETS_END==="
puts "===KLT_STA_DELAY_PRE_BEGIN==="
report_checks -path_delay min_max -digits 6 -unconstrained
puts "===KLT_STA_DELAY_PRE_END==="
puts "===KLT_STA_SPEF_READ_BEGIN==="
read_spef /home/ubuntu/GitHub/sg13g2-fpga/.loom/worktrees/issue-262/flow/build/fabric-power/control/fabric_2x2.spef
puts "===KLT_STA_SPEF_READ_END==="
puts "===KLT_STA_DELAY_POST_BEGIN==="
report_checks -path_delay min_max -digits 6 -unconstrained
puts "===KLT_STA_DELAY_POST_END==="
puts "===KLT_STA_PARASITIC_ANNOTATION_BEGIN==="
if {[catch {report_parasitic_annotation -report_unannotated} klt_parasitic_annotation_msg]} {
  catch {report_parasitic_annotation} klt_parasitic_annotation_msg
}
puts "===KLT_STA_PARASITIC_ANNOTATION_END==="
puts "===KLT_STA_FLOATING_DRIVERS_BEGIN==="
catch {
  foreach klt_pin [get_pins -hierarchical *] {
    if {[get_property $klt_pin direction] ne "output"} {continue}
    set klt_nets [get_nets -quiet -of_objects $klt_pin]
    set klt_floating [expr {[llength $klt_nets] == 0}]
    if {!$klt_floating} {
      set klt_net [lindex $klt_nets 0]
      set klt_floating [expr {[llength [get_pins -quiet -of_objects $klt_net]] <= 1 && [llength [get_ports -quiet -of_objects $klt_net]] == 0}]
    }
    if {$klt_floating} {
      puts "KLT_FLOATING_DRIVER [get_full_name $klt_pin]"
    }
  }
} klt_floating_drivers_msg
puts "===KLT_STA_FLOATING_DRIVERS_END==="
puts "===KLT_STA_DRIVER_NETS_BEGIN==="
foreach klt_pin [get_pins -hierarchical *] {
  catch {
    if {[get_property $klt_pin direction] eq "output"} {
      set klt_nets [get_nets -quiet -of_objects $klt_pin]
      if {[llength $klt_nets] == 1} {
        set klt_n [llength [get_pins -quiet -of_objects $klt_nets]]
        if {$klt_n <= 1} {
          puts "KLT_DRIVER_NET [get_full_name $klt_pin] $klt_n [get_full_name $klt_nets]"
        }
      }
    }
  } klt_driver_nets_msg
}
puts "===KLT_STA_DRIVER_NETS_END==="
report_worst_slack_metric -setup
report_worst_slack_metric -hold
report_tns_metric -setup
report_tns_metric -hold
report_fmax_metric
report_power_metric
report_clock_skew_metric -setup
puts "===KLT_STA_SETUP_VIOLATIONS_BEGIN==="
report_check_types -max_delay -recovery -clock_gating_setup -violators -format end
puts "===KLT_STA_SETUP_VIOLATIONS_END==="
puts "===KLT_STA_HOLD_VIOLATIONS_BEGIN==="
report_check_types -min_delay -removal -clock_gating_hold -violators -format end
puts "===KLT_STA_HOLD_VIOLATIONS_END==="
puts "===KLT_STA_WORST_PATHS_BEGIN==="
if {[catch {
    foreach klt_path_side {max min} {
        foreach klt_pe [find_timing_paths -path_delay $klt_path_side -group_path_count 1 -endpoint_path_count 1] {
            puts "PATH\t$klt_path_side\t[$klt_pe check_role]\t[$klt_pe slack]\t[get_full_name [get_property $klt_pe startpoint]]\t[get_full_name [get_property $klt_pe endpoint]]"
        }
    }
} klt_worst_path_error]} {
    puts "ERROR\t[string map [list \n { } \t { }] $klt_worst_path_error]"
}
puts "===KLT_STA_WORST_PATHS_END==="
set_cmd_units -time ns -capacitance pF
puts "===KLT_STA_MAX_SLEW_BEGIN==="
set klt_elec_rep {}
if {[catch {
  sta::redirect_string_begin
  report_check_types -max_slew -violators -digits 5
  set klt_elec_rep [sta::redirect_string_end]
} klt_elec_msg]} {
  catch {sta::redirect_string_end}
  puts "KLT_ELECTRICAL_UNSUPPORTED"
} else {
  foreach klt_elec_line [split $klt_elec_rep "\n"] {
    puts $klt_elec_line
    if {[string match "*(VIOLATED)*" $klt_elec_line]} {
      if {[catch {lindex $klt_elec_line 0} klt_elec_pin]} {
        set klt_elec_pin [lindex [split [string trim $klt_elec_line]] 0]
      }
      set klt_elec_obj [get_pins -quiet $klt_elec_pin]
      if {[llength $klt_elec_obj]} {
        set klt_elec_net [get_nets -quiet -of_objects $klt_elec_obj]
        set klt_elec_net_name [expr {[llength $klt_elec_net] ? [get_full_name $klt_elec_net] : $klt_elec_pin}]
      } else {
        set klt_elec_net_name $klt_elec_pin
      }
      puts "KLT_ELECTRICAL_NET $klt_elec_pin $klt_elec_net_name"
    }
  }
  puts "KLT_ELECTRICAL_OK"
}
puts "===KLT_STA_MAX_SLEW_END==="
puts "===KLT_STA_MAX_CAP_BEGIN==="
set klt_elec_rep {}
if {[catch {
  sta::redirect_string_begin
  report_check_types -max_capacitance -violators -digits 5
  set klt_elec_rep [sta::redirect_string_end]
} klt_elec_msg]} {
  catch {sta::redirect_string_end}
  puts "KLT_ELECTRICAL_UNSUPPORTED"
} else {
  foreach klt_elec_line [split $klt_elec_rep "\n"] {
    puts $klt_elec_line
    if {[string match "*(VIOLATED)*" $klt_elec_line]} {
      if {[catch {lindex $klt_elec_line 0} klt_elec_pin]} {
        set klt_elec_pin [lindex [split [string trim $klt_elec_line]] 0]
      }
      set klt_elec_obj [get_pins -quiet $klt_elec_pin]
      if {[llength $klt_elec_obj]} {
        set klt_elec_net [get_nets -quiet -of_objects $klt_elec_obj]
        set klt_elec_net_name [expr {[llength $klt_elec_net] ? [get_full_name $klt_elec_net] : $klt_elec_pin}]
      } else {
        set klt_elec_net_name $klt_elec_pin
      }
      puts "KLT_ELECTRICAL_NET $klt_elec_pin $klt_elec_net_name"
    }
  }
  puts "KLT_ELECTRICAL_OK"
}
puts "===KLT_STA_MAX_CAP_END==="
puts "===KLT_STA_MIN_PULSE_BEGIN==="
set klt_elec_rep {}
if {[catch {
  sta::redirect_string_begin
  report_check_types -min_pulse_width -violators -digits 5
  set klt_elec_rep [sta::redirect_string_end]
} klt_elec_msg]} {
  catch {sta::redirect_string_end}
  puts "KLT_ELECTRICAL_UNSUPPORTED"
} else {
  foreach klt_elec_line [split $klt_elec_rep "\n"] {
    puts $klt_elec_line
    if {[string match "*(VIOLATED)*" $klt_elec_line]} {
      if {[catch {lindex $klt_elec_line 0} klt_elec_pin]} {
        set klt_elec_pin [lindex [split [string trim $klt_elec_line]] 0]
      }
      set klt_elec_obj [get_pins -quiet $klt_elec_pin]
      if {[llength $klt_elec_obj]} {
        set klt_elec_net [get_nets -quiet -of_objects $klt_elec_obj]
        set klt_elec_net_name [expr {[llength $klt_elec_net] ? [get_full_name $klt_elec_net] : $klt_elec_pin}]
      } else {
        set klt_elec_net_name $klt_elec_pin
      }
      puts "KLT_ELECTRICAL_NET $klt_elec_pin $klt_elec_net_name"
    }
  }
  puts "KLT_ELECTRICAL_OK"
}
puts "===KLT_STA_MIN_PULSE_END==="
puts "===KLT_STA_MIN_PERIOD_BEGIN==="
set klt_elec_rep {}
if {[catch {
  sta::redirect_string_begin
  report_check_types -min_period -violators -digits 5
  set klt_elec_rep [sta::redirect_string_end]
} klt_elec_msg]} {
  catch {sta::redirect_string_end}
  puts "KLT_ELECTRICAL_UNSUPPORTED"
} else {
  foreach klt_elec_line [split $klt_elec_rep "\n"] {
    puts $klt_elec_line
    if {[string match "*(VIOLATED)*" $klt_elec_line]} {
      if {[catch {lindex $klt_elec_line 0} klt_elec_pin]} {
        set klt_elec_pin [lindex [split [string trim $klt_elec_line]] 0]
      }
      set klt_elec_obj [get_pins -quiet $klt_elec_pin]
      if {[llength $klt_elec_obj]} {
        set klt_elec_net [get_nets -quiet -of_objects $klt_elec_obj]
        set klt_elec_net_name [expr {[llength $klt_elec_net] ? [get_full_name $klt_elec_net] : $klt_elec_pin}]
      } else {
        set klt_elec_net_name $klt_elec_pin
      }
      puts "KLT_ELECTRICAL_NET $klt_elec_pin $klt_elec_net_name"
    }
  }
  puts "KLT_ELECTRICAL_OK"
}
puts "===KLT_STA_MIN_PERIOD_END==="
puts "===KLT_STA_CONSTRAINT_COMPLETENESS_BEGIN==="
foreach {klt_cc_check klt_cc_flags} {unconstrained_endpoints {0 0 0 0 1 0 0} unclocked_registers {0 0 0 1 0 0 0}} {
    if {[catch {
        set klt_cc_pins {}
        foreach klt_cc_record [sta::check_timing_cmd {*}$klt_cc_flags] {
            lappend klt_cc_pins {*}[lrange $klt_cc_record 1 end]
        }
        puts "CHECK\t$klt_cc_check\t[llength $klt_cc_pins]"
        foreach klt_cc_pin [lrange $klt_cc_pins 0 19] {
            puts "ITEM\t$klt_cc_check\t[string map [list \n { } \t { }] $klt_cc_pin]"
        }
    } klt_cc_error]} {
        puts "ERROR\t$klt_cc_check\t[string map [list \n { } \t { }] $klt_cc_error]"
    }
}
puts "===KLT_STA_CONSTRAINT_COMPLETENESS_END==="
