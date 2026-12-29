read_lef /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lef/sg13g2_tech.lef
read_lef /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lef/sg13g2_stdcell.lef
read_def /home/ubuntu/GitHub/sg13g2-fpga/.loom/worktrees/issue-237/flow/build/loader/.klt/place-and-route/cfg_loader_eco.def
read_liberty /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lib/sg13g2_stdcell_slow_1p08V_125C.lib
set_cmd_units -time ns -capacitance pF
create_clock -name clk -period 20.0 [get_ports clk]
set_propagated_clock [get_clocks clk]
set klt_ports_by_name [dict create]
foreach klt_port [concat [all_inputs] [all_outputs]] {
    dict set klt_ports_by_name [get_full_name $klt_port] $klt_port
}
proc klt_port_problem {klt_name klt_allowed} {
    global klt_ports_by_name
    if {![dict exists $klt_ports_by_name $klt_name]} { return not_found }
    set klt_port [dict get $klt_ports_by_name $klt_name]
    set klt_dir [get_property $klt_port direction]
    if {[lsearch -exact $klt_allowed $klt_dir] < 0} {
        return "direction_$klt_dir"
    }
    return ""
}
set klt_port_errors {}
foreach {klt_side klt_name klt_allowed} [list input rst_n {input inout bidirect} input word_valid {input inout bidirect} input word\[0\] {input inout bidirect} input word\[1\] {input inout bidirect} input word\[2\] {input inout bidirect} input word\[3\] {input inout bidirect} input word\[4\] {input inout bidirect} input word\[5\] {input inout bidirect} input word\[6\] {input inout bidirect} input word\[7\] {input inout bidirect} input word\[8\] {input inout bidirect} input word\[9\] {input inout bidirect} input word\[10\] {input inout bidirect} input word\[11\] {input inout bidirect} input word\[12\] {input inout bidirect} input word\[13\] {input inout bidirect} input word\[14\] {input inout bidirect} input word\[15\] {input inout bidirect} input word\[16\] {input inout bidirect} input word\[17\] {input inout bidirect} input word\[18\] {input inout bidirect} input word\[19\] {input inout bidirect} input word\[20\] {input inout bidirect} input word\[21\] {input inout bidirect} input word\[22\] {input inout bidirect} input word\[23\] {input inout bidirect} input word\[24\] {input inout bidirect} input word\[25\] {input inout bidirect} input word\[26\] {input inout bidirect} input word\[27\] {input inout bidirect} input word\[28\] {input inout bidirect} input word\[29\] {input inout bidirect} input word\[30\] {input inout bidirect} input word\[31\] {input inout bidirect}] {
    set klt_problem [klt_port_problem $klt_name $klt_allowed]
    if {$klt_problem ne ""} {
        lappend klt_port_errors [list $klt_side $klt_name $klt_problem]
    }
}
puts "===KLT_STA_PORT_CHECK_BEGIN==="
foreach klt_err $klt_port_errors {
    puts "[lindex $klt_err 0]\t[lindex $klt_err 1]\t[lindex $klt_err 2]"
}
puts "===KLT_STA_PORT_CHECK_END==="
if {[llength $klt_port_errors] > 0} {
    exit 3
}
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name rst_n]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name rst_n]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word_valid]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word_valid]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[0\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[0\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[1\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[1\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[2\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[2\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[3\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[3\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[4\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[4\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[5\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[5\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[6\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[6\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[7\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[7\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[8\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[8\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[9\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[9\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[10\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[10\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[11\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[11\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[12\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[12\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[13\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[13\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[14\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[14\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[15\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[15\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[16\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[16\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[17\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[17\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[18\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[18\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[19\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[19\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[20\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[20\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[21\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[21\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[22\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[22\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[23\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[23\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[24\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[24\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[25\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[25\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[26\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[26\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[27\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[27\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[28\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[28\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[29\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[29\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[30\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[30\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name word\[31\]]
set_input_delay -max 10.0 -clock clk [dict get $klt_ports_by_name word\[31\]]
set klt_output_mapped [list ]
set klt_output_default_ports {}
foreach klt_port [all_outputs] {
    if {[lsearch -exact $klt_output_mapped [get_full_name $klt_port]] < 0} {
        lappend klt_output_default_ports $klt_port
    }
}
if {[llength $klt_output_default_ports] > 0} {
    set_output_delay 0.0 -clock clk $klt_output_default_ports
}
set klt_spef_nets [list {VDD} {VSS} {_0000_} {_0001_} {_0002_} {_0003_} {_0004_} {_0005_} {_0006_} {_0007_} {_0008_} {_0009_} {_0010_} {_0011_} {_0012_} {_0013_} {_0014_} {_0015_} {_0016_} {_0017_} {_0018_} {_0019_} {_0020_} {_0021_} {_0022_} {_0023_} {_0024_} {_0025_} {_0026_} {_0027_} {_0028_} {_0029_} {_0030_} {_0031_} {_0032_} {_0033_} {_0034_} {_0035_} {_0036_} {_0037_} {_0038_} {_0039_} {_0040_} {_0041_} {_0042_} {_0043_} {_0044_} {_0045_} {_0046_} {_0047_} {_0048_} {_0049_} {_0050_} {_0051_} {_0052_} {_0053_} {_0054_} {_0055_} {_0056_} {_0057_} {_0058_} {_0059_} {_0060_} {_0061_} {_0062_} {_0063_} {_0064_} {_0065_} {_0066_} {_0067_} {_0068_} {_0069_} {_0070_} {_0071_} {_0072_} {_0073_} {_0074_} {_0075_} {_0076_} {_0077_} {_0078_} {_0079_} {_0080_} {_0081_} {_0082_} {_0083_} {_0084_} {_0085_} {_0086_} {_0087_} {_0088_} {_0089_} {_0090_} {_0091_} {_0092_} {_0093_} {_0094_} {_0095_} {_0096_} {_0097_} {_0098_} {_0099_} {_0100_} {_0101_} {_0102_} {_0103_} {_0104_} {_0105_} {_0106_} {_0107_} {_0108_} {_0109_} {_0110_} {_0111_} {_0112_} {_0113_} {_0114_} {_0115_} {_0116_} {_0117_} {_0118_} {_0119_} {_0120_} {_0121_} {_0122_} {_0123_} {_0124_} {_0125_} {_0126_} {_0127_} {_0128_} {_0129_} {_0130_} {_0131_} {_0132_} {_0133_} {_0134_} {_0135_} {_0136_} {_0137_} {_0138_} {_0139_} {_0140_} {_0141_} {_0142_} {_0143_} {_0144_} {_0145_} {_0146_} {_0147_} {_0148_} {_0149_} {_0150_} {_0151_} {_0152_} {_0153_} {_0154_} {_0155_} {_0156_} {_0157_} {_0158_} {_0159_} {_0160_} {_0161_} {_0162_} {_0163_} {_0164_} {_0165_} {_0166_} {_0167_} {_0168_} {_0169_} {_0170_} {_0171_} {_0172_} {_0173_} {_0174_} {_0175_} {_0176_} {_0177_} {_0178_} {_0179_} {_0180_} {_0181_} {_0182_} {_0183_} {_0184_} {_0185_} {_0186_} {_0187_} {_0188_} {_0189_} {_0190_} {_0191_} {_0192_} {_0193_} {_0194_} {_0195_} {_0196_} {_0197_} {_0198_} {_0199_} {_0200_} {_0201_} {_0202_} {_0203_} {_0204_} {_0205_} {_0206_} {_0207_} {_0208_} {_0209_} {_0210_} {_0211_} {_0212_} {_0213_} {_0214_} {_0215_} {_0216_} {_0217_} {_0218_} {_0219_} {_0220_} {_0221_} {_0222_} {_0223_} {_0224_} {_0225_} {_0226_} {_0227_} {_0228_} {_0229_} {_0230_} {_0231_} {_0232_} {_0233_} {_0234_} {_0235_} {_0236_} {_0237_} {_0238_} {_0239_} {_0240_} {_0241_} {_0242_} {_0243_} {_0244_} {_0245_} {_0246_} {_0247_} {_0248_} {_0249_} {_0250_} {_0251_} {_0252_} {_0253_} {_0254_} {_0257_} {_0258_} {_0259_} {_0260_} {_0261_} {_0262_} {_0263_} {_0264_} {_0265_} {_0266_} {_0267_} {_0268_} {_0269_} {_0270_} {_0271_} {_0272_} {_0273_} {_0274_} {_0275_} {_0276_} {_0277_} {_0278_} {_0279_} {_0280_} {_0281_} {_0282_} {_0283_} {_0284_} {_0285_} {_0286_} {_0287_} {_0288_} {_0289_} {_0290_} {_0291_} {_0292_} {_0293_} {_0294_} {_0295_} {_0296_} {_0297_} {_0298_} {_0299_} {_0300_} {_0301_} {_0302_} {_0303_} {_0304_} {_0305_} {_0306_} {_0307_} {_0308_} {_0309_} {_0310_} {_0311_} {_0312_} {_0313_} {_0314_} {_0315_} {_0316_} {_0317_} {_0318_} {_0319_} {_0320_} {_0321_} {_0322_} {_0323_} {_0324_} {_0325_} {_0326_} {_0327_} {_0328_} {_0329_} {_0330_} {_0331_} {_0332_} {_0333_} {_0334_} {_0335_} {_0336_} {_0337_} {_0338_} {_0339_} {_0340_} {_0341_} {_0342_} {_0343_} {_0344_} {_0345_} {_0346_} {_0347_} {_0348_} {_0349_} {_0350_} {_0351_} {_0352_} {_0353_} {_0354_} {_0355_} {_0356_} {_0357_} {_0358_} {_0359_} {_0360_} {_0361_} {_0362_} {_0363_} {_0364_} {_0365_} {_0366_} {_0367_} {_0368_} {_0369_} {_0370_} {_0371_} {_0372_} {_0373_} {_0374_} {_0375_} {_0376_} {_0377_} {_0378_} {_0379_} {_0380_} {_0381_} {_0382_} {_0383_} {_0384_} {_0385_} {_0386_} {_0387_} {_0388_} {_0389_} {_0390_} {_0391_} {_0392_} {_0393_} {_0394_} {_0395_} {_0396_} {_0397_} {_0398_} {_0399_} {_0400_} {_0401_} {_0402_} {_0403_} {_0404_} {_0405_} {_0406_} {_0407_} {_0408_} {_0409_} {_0410_} {_0411_} {_0412_} {_0413_} {_0414_} {_0415_} {_0416_} {_0417_} {_0418_} {_0419_} {_0420_} {_0421_} {_0422_} {_0423_} {_0424_} {_0425_} {_0426_} {_0427_} {_0428_} {_0429_} {_0430_} {_0431_} {_0432_} {_0433_} {_0434_} {_0435_} {_0436_} {_0437_} {_0438_} {_0439_} {_0440_} {_0441_} {_0442_} {_0443_} {_0444_} {_0445_} {_0446_} {_0447_} {_0448_} {_0449_} {_0450_} {_0451_} {_0452_} {_0453_} {_0454_} {_0455_} {_0456_} {_0457_} {_0458_} {_0459_} {_0460_} {_0461_} {_0462_} {_0463_} {_0464_} {_0465_} {_0466_} {_0467_} {_0468_} {_0469_} {_0470_} {_0471_} {_0472_} {_0473_} {_0474_} {_0475_} {_0476_} {_0477_} {_0478_} {_0479_} {_0480_} {_0481_} {_0482_} {_0483_} {_0484_} {_0486_} {_0489_} {_0490_} {_0491_} {_0496_} {_0498_} {_0499_} {_0500_} {_0501_} {_0502_} {_0503_} {_0506_} {_0508_} {_0509_} {_0510_} {_0511_} {_0512_} {_0513_} {_0514_} {_0515_} {_0516_} {_0517_} {_0518_} {_0520_} {_0521_} {_0522_} {_0525_} {_0527_} {_0529_} {_0531_} {_0532_} {_0535_} {_0536_} {_0537_} {_0540_} {clk} {clknet_0_clk} {clknet_4_0_0_clk} {clknet_4_10_0_clk} {clknet_4_11_0_clk} {clknet_4_12_0_clk} {clknet_4_13_0_clk} {clknet_4_14_0_clk} {clknet_4_15_0_clk} {clknet_4_1_0_clk} {clknet_4_2_0_clk} {clknet_4_3_0_clk} {clknet_4_4_0_clk} {clknet_4_5_0_clk} {clknet_4_6_0_clk} {clknet_4_7_0_clk} {clknet_4_8_0_clk} {clknet_4_9_0_clk} {clknet_leaf_0_clk} {clknet_leaf_100_clk} {clknet_leaf_101_clk} {clknet_leaf_102_clk} {clknet_leaf_103_clk} {clknet_leaf_104_clk} {clknet_leaf_105_clk} {clknet_leaf_106_clk} {clknet_leaf_107_clk} {clknet_leaf_108_clk} {clknet_leaf_10_clk} {clknet_leaf_11_clk} {clknet_leaf_12_clk} {clknet_leaf_13_clk} {clknet_leaf_14_clk} {clknet_leaf_15_clk} {clknet_leaf_16_clk} {clknet_leaf_17_clk} {clknet_leaf_18_clk} {clknet_leaf_19_clk} {clknet_leaf_1_clk} {clknet_leaf_20_clk} {clknet_leaf_21_clk} {clknet_leaf_22_clk} {clknet_leaf_23_clk} {clknet_leaf_24_clk} {clknet_leaf_25_clk} {clknet_leaf_26_clk} {clknet_leaf_27_clk} {clknet_leaf_28_clk} {clknet_leaf_29_clk} {clknet_leaf_2_clk} {clknet_leaf_30_clk} {clknet_leaf_31_clk} {clknet_leaf_32_clk} {clknet_leaf_33_clk} {clknet_leaf_34_clk} {clknet_leaf_35_clk} {clknet_leaf_36_clk} {clknet_leaf_37_clk} {clknet_leaf_38_clk} {clknet_leaf_39_clk} {clknet_leaf_3_clk} {clknet_leaf_40_clk} {clknet_leaf_41_clk} {clknet_leaf_42_clk} {clknet_leaf_43_clk} {clknet_leaf_44_clk} {clknet_leaf_45_clk} {clknet_leaf_46_clk} {clknet_leaf_47_clk} {clknet_leaf_48_clk} {clknet_leaf_49_clk} {clknet_leaf_4_clk} {clknet_leaf_50_clk} {clknet_leaf_51_clk} {clknet_leaf_52_clk} {clknet_leaf_53_clk} {clknet_leaf_54_clk} {clknet_leaf_55_clk} {clknet_leaf_56_clk} {clknet_leaf_57_clk} {clknet_leaf_58_clk} {clknet_leaf_59_clk} {clknet_leaf_5_clk} {clknet_leaf_60_clk} {clknet_leaf_61_clk} {clknet_leaf_62_clk} {clknet_leaf_63_clk} {clknet_leaf_64_clk} {clknet_leaf_65_clk} {clknet_leaf_66_clk} {clknet_leaf_67_clk} {clknet_leaf_68_clk} {clknet_leaf_69_clk} {clknet_leaf_6_clk} {clknet_leaf_70_clk} {clknet_leaf_71_clk} {clknet_leaf_72_clk} {clknet_leaf_73_clk} {clknet_leaf_74_clk} {clknet_leaf_75_clk} {clknet_leaf_76_clk} {clknet_leaf_77_clk} {clknet_leaf_78_clk} {clknet_leaf_79_clk} {clknet_leaf_7_clk} {clknet_leaf_80_clk} {clknet_leaf_81_clk} {clknet_leaf_82_clk} {clknet_leaf_83_clk} {clknet_leaf_84_clk} {clknet_leaf_85_clk} {clknet_leaf_86_clk} {clknet_leaf_87_clk} {clknet_leaf_88_clk} {clknet_leaf_89_clk} {clknet_leaf_8_clk} {clknet_leaf_90_clk} {clknet_leaf_91_clk} {clknet_leaf_92_clk} {clknet_leaf_93_clk} {clknet_leaf_94_clk} {clknet_leaf_95_clk} {clknet_leaf_96_clk} {clknet_leaf_97_clk} {clknet_leaf_98_clk} {clknet_leaf_99_clk} {clknet_leaf_9_clk} {col[0]} {col[1]} {col[2]} {col[3]} {col[4]} {error_q[0]} {error_q[1]} {error_q[2]} {error_q[3]} {fs[0]} {fs[1]} {fs[2]} {fs[3]} {fs[4]} {klt_eco_buf_0_net519} {klt_eco_buf_10_net529} {klt_eco_buf_1_net520} {klt_eco_buf_2_net521} {klt_eco_buf_3_net522} {klt_eco_buf_4_net523} {klt_eco_buf_5_net524} {klt_eco_buf_6_net525} {klt_eco_buf_7_net526} {klt_eco_buf_8_net527} {klt_eco_buf_9_net528} {loaded} {net105} {net106} {net107} {net108} {net109} {net110} {net115} {net239} {net240} {net241} {net242} {net243} {net244} {net245} {net246} {net247} {net248} {net249} {net270} {net271} {net273} {net274} {net275} {net276} {net277} {net278} {net281} {net283} {net286} {net289} {net290} {net291} {net292} {net293} {net294} {net295} {net296} {net297} {net339} {net340} {net341} {net342} {net343} {net347} {net348} {net349} {net350} {net351} {net354} {net355} {net357} {net358} {net359} {net363} {net365} {net366} {net367} {net368} {net369} {net370} {net371} {net372} {net373} {net374} {net375} {net376} {net377} {net378} {net379} {net380} {net381} {net382} {net383} {net384} {net465} {net466} {net467} {net468} {net469} {net470} {net471} {net472} {net473} {net474} {net475} {net476} {net477} {net478} {net479} {net480} {net481} {net482} {net483} {net484} {net485} {net486} {net487} {net488} {net489} {net490} {net491} {net492} {net493} {net494} {net495} {net496} {net497} {net498} {net499} {net500} {net501} {net502} {net503} {net504} {net505} {net506} {net507} {net508} {net509} {net510} {net511} {net512} {net513} {net514} {net515} {net516} {net517} {net518} {net65} {net66} {net67} {net68} {net69} {net70} {net71} {net72} {net73} {net74} {net75} {net76} {net77} {net78} {net79} {net80} {net81} {net82} {net83} {net84} {net85} {net88} {net89} {net90} {net91} {net94} {net95} {net96} {net99} {nsel[0]} {nsel[1]} {nsel[2]} {nsel[3]} {nsel[4]} {nsel[5]} {nsel[6]} {row_c[0]} {rst_n} {seen[0]} {seen[10]} {seen[11]} {seen[12]} {seen[13]} {seen[14]} {seen[15]} {seen[16]} {seen[17]} {seen[18]} {seen[19]} {seen[1]} {seen[20]} {seen[21]} {seen[22]} {seen[23]} {seen[24]} {seen[25]} {seen[26]} {seen[27]} {seen[28]} {seen[29]} {seen[2]} {seen[30]} {seen[31]} {seen[32]} {seen[33]} {seen[34]} {seen[35]} {seen[36]} {seen[37]} {seen[38]} {seen[39]} {seen[3]} {seen[40]} {seen[41]} {seen[42]} {seen[43]} {seen[44]} {seen[45]} {seen[46]} {seen[47]} {seen[48]} {seen[49]} {seen[4]} {seen[50]} {seen[51]} {seen[52]} {seen[53]} {seen[54]} {seen[55]} {seen[56]} {seen[57]} {seen[58]} {seen[59]} {seen[5]} {seen[60]} {seen[61]} {seen[62]} {seen[63]} {seen[64]} {seen[65]} {seen[66]} {seen[67]} {seen[68]} {seen[69]} {seen[6]} {seen[70]} {seen[71]} {seen[72]} {seen[73]} {seen[74]} {seen[75]} {seen[76]} {seen[77]} {seen[78]} {seen[79]} {seen[7]} {seen[8]} {seen[9]} {state[2]} {state[3]} {sync_sr[0]} {sync_sr[100]} {sync_sr[101]} {sync_sr[102]} {sync_sr[103]} {sync_sr[104]} {sync_sr[105]} {sync_sr[106]} {sync_sr[107]} {sync_sr[108]} {sync_sr[109]} {sync_sr[10]} {sync_sr[110]} {sync_sr[111]} {sync_sr[112]} {sync_sr[113]} {sync_sr[114]} {sync_sr[115]} {sync_sr[116]} {sync_sr[117]} {sync_sr[118]} {sync_sr[119]} {sync_sr[11]} {sync_sr[120]} {sync_sr[121]} {sync_sr[122]} {sync_sr[123]} {sync_sr[124]} {sync_sr[125]} {sync_sr[126]} {sync_sr[127]} {sync_sr[12]} {sync_sr[13]} {sync_sr[14]} {sync_sr[15]} {sync_sr[16]} {sync_sr[17]} {sync_sr[18]} {sync_sr[19]} {sync_sr[1]} {sync_sr[20]} {sync_sr[21]} {sync_sr[22]} {sync_sr[23]} {sync_sr[24]} {sync_sr[25]} {sync_sr[26]} {sync_sr[27]} {sync_sr[28]} {sync_sr[29]} {sync_sr[2]} {sync_sr[30]} {sync_sr[31]} {sync_sr[32]} {sync_sr[33]} {sync_sr[34]} {sync_sr[35]} {sync_sr[36]} {sync_sr[37]} {sync_sr[38]} {sync_sr[39]} {sync_sr[3]} {sync_sr[40]} {sync_sr[41]} {sync_sr[42]} {sync_sr[43]} {sync_sr[44]} {sync_sr[45]} {sync_sr[46]} {sync_sr[47]} {sync_sr[48]} {sync_sr[49]} {sync_sr[4]} {sync_sr[50]} {sync_sr[51]} {sync_sr[52]} {sync_sr[53]} {sync_sr[54]} {sync_sr[55]} {sync_sr[56]} {sync_sr[57]} {sync_sr[58]} {sync_sr[59]} {sync_sr[5]} {sync_sr[60]} {sync_sr[61]} {sync_sr[62]} {sync_sr[63]} {sync_sr[64]} {sync_sr[65]} {sync_sr[66]} {sync_sr[67]} {sync_sr[68]} {sync_sr[69]} {sync_sr[6]} {sync_sr[70]} {sync_sr[71]} {sync_sr[72]} {sync_sr[73]} {sync_sr[74]} {sync_sr[75]} {sync_sr[76]} {sync_sr[77]} {sync_sr[78]} {sync_sr[79]} {sync_sr[7]} {sync_sr[80]} {sync_sr[81]} {sync_sr[82]} {sync_sr[83]} {sync_sr[84]} {sync_sr[85]} {sync_sr[86]} {sync_sr[87]} {sync_sr[88]} {sync_sr[89]} {sync_sr[8]} {sync_sr[90]} {sync_sr[91]} {sync_sr[92]} {sync_sr[93]} {sync_sr[94]} {sync_sr[95]} {sync_sr[96]} {sync_sr[97]} {sync_sr[98]} {sync_sr[99]} {sync_sr[9]} {u_x1y1/_000_} {u_x1y1/_001_} {u_x1y1/_002_} {u_x1y1/_003_} {u_x1y1/_004_} {u_x1y1/_005_} {u_x1y1/_006_} {u_x1y1/_007_} {u_x1y1/_008_} {u_x1y1/_009_} {u_x1y1/_010_} {u_x1y1/_011_} {u_x1y1/_012_} {u_x1y1/_013_} {u_x1y1/_014_} {u_x1y1/_015_} {u_x1y1/_016_} {u_x1y1/_017_} {u_x1y1/_018_} {u_x1y1/_019_} {u_x1y1/_020_} {u_x1y1/_021_} {u_x1y1/_022_} {u_x1y1/_023_} {u_x1y1/_024_} {u_x1y1/_025_} {u_x1y1/_026_} {u_x1y1/_027_} {u_x1y1/_028_} {u_x1y1/_029_} {u_x1y1/_030_} {u_x1y1/_031_} {u_x1y1/_032_} {u_x1y1/_033_} {u_x1y1/_034_} {u_x1y1/_035_} {u_x1y1/_036_} {u_x1y1/_037_} {u_x1y1/_038_} {u_x1y1/_039_} {u_x1y1/_040_} {u_x1y1/_041_} {u_x1y1/_042_} {u_x1y1/_043_} {u_x1y1/_044_} {u_x1y1/_045_} {u_x1y1/_046_} {u_x1y1/_047_} {u_x1y1/_048_} {u_x1y1/_049_} {u_x1y1/_050_} {u_x1y1/_051_} {u_x1y1/_052_} {u_x1y1/_053_} {u_x1y1/_054_} {u_x1y1/_055_} {u_x1y1/_056_} {u_x1y1/_057_} {u_x1y1/_058_} {u_x1y1/_059_} {u_x1y1/_060_} {u_x1y1/_061_} {u_x1y1/_062_} {u_x1y1/_063_} {u_x1y1/_064_} {u_x1y1/_065_} {u_x1y1/_066_} {u_x1y1/_067_} {u_x1y1/_068_} {u_x1y1/_069_} {u_x1y1/_070_} {u_x1y1/_071_} {u_x1y1/_072_} {u_x1y1/_073_} {u_x1y1/_074_} {u_x1y1/_075_} {u_x1y1/_076_} {u_x1y1/_077_} {u_x1y1/_078_} {u_x1y1/_079_} {u_x1y1/_080_} {u_x1y1/_081_} {u_x1y1/_082_} {u_x1y1/_083_} {u_x1y1/_084_} {u_x1y1/_085_} {u_x1y1/_086_} {u_x1y1/_087_} {u_x1y1/_088_} {u_x1y1/_089_} {u_x1y1/_090_} {u_x1y1/_091_} {u_x1y1/_092_} {u_x1y1/_093_} {u_x1y1/_094_} {u_x1y1/_095_} {u_x1y1/_096_} {u_x1y1/_097_} {u_x1y1/_098_} {u_x1y1/_099_} {u_x1y1/_100_} {u_x1y1/_101_} {u_x1y1/_102_} {u_x1y1/_103_} {u_x1y1/_104_} {u_x1y1/_105_} {u_x1y1/_106_} {u_x1y1/_107_} {u_x1y1/_108_} {u_x1y1/_109_} {u_x1y1/_110_} {u_x1y1/_111_} {u_x1y1/_112_} {u_x1y1/_113_} {u_x1y1/_114_} {u_x1y1/_115_} {u_x1y1/_116_} {u_x1y1/_117_} {u_x1y1/_118_} {u_x1y1/_119_} {u_x1y1/_120_} {u_x1y1/_121_} {u_x1y1/_122_} {u_x1y1/_123_} {u_x1y1/_124_} {u_x1y1/_125_} {u_x1y1/_126_} {u_x1y1/_127_} {u_x1y1/_128_} {u_x1y1/_129_} {u_x1y1/_130_} {u_x1y1/_131_} {u_x1y1/_132_} {u_x1y1/_133_} {u_x1y1/_134_} {u_x1y1/_135_} {u_x1y1/_136_} {u_x1y1/_137_} {u_x1y1/_138_} {u_x1y1/_139_} {u_x1y1/_140_} {u_x1y1/_141_} {u_x1y1/_142_} {u_x1y1/_143_} {u_x1y1/_144_} {u_x1y1/_145_} {u_x1y1/_146_} {u_x1y1/_147_} {u_x1y1/_148_} {u_x1y1/_149_} {u_x1y1/_150_} {u_x1y1/_151_} {u_x1y1/_152_} {u_x1y1/_153_} {u_x1y1/_154_} {u_x1y1/_155_} {u_x1y1/_156_} {u_x1y1/_157_} {u_x1y1/net229} {u_x1y1/net230} {u_x1y1/net231} {u_x1y1/net232} {u_x1y1/net233} {u_x1y1/net234} {u_x1y1/net235} {u_x1y1/net236} {u_x1y1/net237} {u_x1y1/net238} {u_x1y1/net279} {u_x1y1/net280} {u_x1y1/net282} {u_x1y1/net284} {u_x1y1/net285} {u_x1y1/net287} {u_x1y1/net288} {u_x1y1/net344} {u_x1y1/net345} {u_x1y1/net346} {u_x1y1/net352} {u_x1y1/net353} {u_x1y1/net389} {u_x1y1/net390} {u_x1y1/net391} {u_x1y1/net392} {u_x1y1/net409} {u_x1y1/net410} {u_x1y1/net411} {u_x1y1/net412} {u_x1y1/net413} {u_x1y1/net414} {u_x1y1/net415} {u_x1y1/net416} {u_x1y1/net417} {u_x1y1/net418} {u_x1y1/net419} {u_x1y1/net420} {u_x1y1/net421} {u_x1y1/net422} {u_x1y1/net423} {u_x1y1/net424} {u_x1y1/net92} {u_x1y1/net93} {u_x1y2/_000_} {u_x1y2/_001_} {u_x1y2/_002_} {u_x1y2/_003_} {u_x1y2/_004_} {u_x1y2/_005_} {u_x1y2/_006_} {u_x1y2/_007_} {u_x1y2/_008_} {u_x1y2/_009_} {u_x1y2/_010_} {u_x1y2/_011_} {u_x1y2/_012_} {u_x1y2/_013_} {u_x1y2/_014_} {u_x1y2/_015_} {u_x1y2/_016_} {u_x1y2/_017_} {u_x1y2/_018_} {u_x1y2/_019_} {u_x1y2/_020_} {u_x1y2/_021_} {u_x1y2/_022_} {u_x1y2/_023_} {u_x1y2/_024_} {u_x1y2/_025_} {u_x1y2/_026_} {u_x1y2/_027_} {u_x1y2/_028_} {u_x1y2/_029_} {u_x1y2/_030_} {u_x1y2/_031_} {u_x1y2/_032_} {u_x1y2/_033_} {u_x1y2/_034_} {u_x1y2/_035_} {u_x1y2/_036_} {u_x1y2/_037_} {u_x1y2/_038_} {u_x1y2/_039_} {u_x1y2/_040_} {u_x1y2/_041_} {u_x1y2/_042_} {u_x1y2/_043_} {u_x1y2/_044_} {u_x1y2/_045_} {u_x1y2/_046_} {u_x1y2/_047_} {u_x1y2/_048_} {u_x1y2/_049_} {u_x1y2/_050_} {u_x1y2/_051_} {u_x1y2/_052_} {u_x1y2/_053_} {u_x1y2/_054_} {u_x1y2/_055_} {u_x1y2/_056_} {u_x1y2/_057_} {u_x1y2/_058_} {u_x1y2/_059_} {u_x1y2/_060_} {u_x1y2/_061_} {u_x1y2/_062_} {u_x1y2/_063_} {u_x1y2/_064_} {u_x1y2/_065_} {u_x1y2/_066_} {u_x1y2/_067_} {u_x1y2/_068_} {u_x1y2/_069_} {u_x1y2/_070_} {u_x1y2/_071_} {u_x1y2/_072_} {u_x1y2/_073_} {u_x1y2/_074_} {u_x1y2/_075_} {u_x1y2/_076_} {u_x1y2/_077_} {u_x1y2/_078_} {u_x1y2/_079_} {u_x1y2/_080_} {u_x1y2/_081_} {u_x1y2/_082_} {u_x1y2/_083_} {u_x1y2/_084_} {u_x1y2/_085_} {u_x1y2/_086_} {u_x1y2/_087_} {u_x1y2/_088_} {u_x1y2/_089_} {u_x1y2/_090_} {u_x1y2/_091_} {u_x1y2/_092_} {u_x1y2/_093_} {u_x1y2/_094_} {u_x1y2/_095_} {u_x1y2/_096_} {u_x1y2/_097_} {u_x1y2/_098_} {u_x1y2/_099_} {u_x1y2/_100_} {u_x1y2/_101_} {u_x1y2/_102_} {u_x1y2/_103_} {u_x1y2/_104_} {u_x1y2/_105_} {u_x1y2/_106_} {u_x1y2/_107_} {u_x1y2/_108_} {u_x1y2/_109_} {u_x1y2/_110_} {u_x1y2/_111_} {u_x1y2/_112_} {u_x1y2/_113_} {u_x1y2/_114_} {u_x1y2/_115_} {u_x1y2/_116_} {u_x1y2/_117_} {u_x1y2/_118_} {u_x1y2/_119_} {u_x1y2/_120_} {u_x1y2/_121_} {u_x1y2/_122_} {u_x1y2/_123_} {u_x1y2/_124_} {u_x1y2/_125_} {u_x1y2/_126_} {u_x1y2/_127_} {u_x1y2/_128_} {u_x1y2/_129_} {u_x1y2/_130_} {u_x1y2/_131_} {u_x1y2/_132_} {u_x1y2/_133_} {u_x1y2/_134_} {u_x1y2/_135_} {u_x1y2/_136_} {u_x1y2/_137_} {u_x1y2/_138_} {u_x1y2/_139_} {u_x1y2/_140_} {u_x1y2/_141_} {u_x1y2/_142_} {u_x1y2/_143_} {u_x1y2/_144_} {u_x1y2/_145_} {u_x1y2/_146_} {u_x1y2/_147_} {u_x1y2/_148_} {u_x1y2/_149_} {u_x1y2/_150_} {u_x1y2/_151_} {u_x1y2/_152_} {u_x1y2/_153_} {u_x1y2/_154_} {u_x1y2/_155_} {u_x1y2/_156_} {u_x1y2/_157_} {u_x1y2/net265} {u_x1y2/net266} {u_x1y2/net267} {u_x1y2/net268} {u_x1y2/net269} {u_x1y2/net272} {u_x1y2/net325} {u_x1y2/net326} {u_x1y2/net327} {u_x1y2/net328} {u_x1y2/net329} {u_x1y2/net330} {u_x1y2/net331} {u_x1y2/net332} {u_x1y2/net333} {u_x1y2/net334} {u_x1y2/net335} {u_x1y2/net336} {u_x1y2/net337} {u_x1y2/net338} {u_x1y2/net356} {u_x1y2/net401} {u_x1y2/net402} {u_x1y2/net403} {u_x1y2/net404} {u_x1y2/net441} {u_x1y2/net442} {u_x1y2/net443} {u_x1y2/net444} {u_x1y2/net445} {u_x1y2/net446} {u_x1y2/net447} {u_x1y2/net448} {u_x1y2/net449} {u_x1y2/net450} {u_x1y2/net451} {u_x1y2/net452} {u_x1y2/net453} {u_x1y2/net454} {u_x1y2/net455} {u_x1y2/net456} {u_x1y2/net86} {u_x1y2/net87} {u_x1y2/net97} {u_x1y2/net98} {u_x2y1/_000_} {u_x2y1/_001_} {u_x2y1/_002_} {u_x2y1/_003_} {u_x2y1/_004_} {u_x2y1/_005_} {u_x2y1/_006_} {u_x2y1/_007_} {u_x2y1/_008_} {u_x2y1/_009_} {u_x2y1/_010_} {u_x2y1/_011_} {u_x2y1/_012_} {u_x2y1/_013_} {u_x2y1/_014_} {u_x2y1/_015_} {u_x2y1/_016_} {u_x2y1/_017_} {u_x2y1/_018_} {u_x2y1/_019_} {u_x2y1/_020_} {u_x2y1/_021_} {u_x2y1/_022_} {u_x2y1/_023_} {u_x2y1/_024_} {u_x2y1/_025_} {u_x2y1/_026_} {u_x2y1/_027_} {u_x2y1/_028_} {u_x2y1/_029_} {u_x2y1/_030_} {u_x2y1/_031_} {u_x2y1/_032_} {u_x2y1/_033_} {u_x2y1/_034_} {u_x2y1/_035_} {u_x2y1/_036_} {u_x2y1/_037_} {u_x2y1/_038_} {u_x2y1/_039_} {u_x2y1/_040_} {u_x2y1/_041_} {u_x2y1/_042_} {u_x2y1/_043_} {u_x2y1/_044_} {u_x2y1/_045_} {u_x2y1/_046_} {u_x2y1/_047_} {u_x2y1/_048_} {u_x2y1/_049_} {u_x2y1/_050_} {u_x2y1/_051_} {u_x2y1/_052_} {u_x2y1/_053_} {u_x2y1/_054_} {u_x2y1/_055_} {u_x2y1/_056_} {u_x2y1/_057_} {u_x2y1/_058_} {u_x2y1/_059_} {u_x2y1/_060_} {u_x2y1/_061_} {u_x2y1/_062_} {u_x2y1/_063_} {u_x2y1/_064_} {u_x2y1/_065_} {u_x2y1/_066_} {u_x2y1/_067_} {u_x2y1/_068_} {u_x2y1/_069_} {u_x2y1/_070_} {u_x2y1/_071_} {u_x2y1/_072_} {u_x2y1/_073_} {u_x2y1/_074_} {u_x2y1/_075_} {u_x2y1/_076_} {u_x2y1/_077_} {u_x2y1/_078_} {u_x2y1/_079_} {u_x2y1/_080_} {u_x2y1/_081_} {u_x2y1/_082_} {u_x2y1/_083_} {u_x2y1/_084_} {u_x2y1/_085_} {u_x2y1/_086_} {u_x2y1/_087_} {u_x2y1/_088_} {u_x2y1/_089_} {u_x2y1/_090_} {u_x2y1/_091_} {u_x2y1/_092_} {u_x2y1/_093_} {u_x2y1/_094_} {u_x2y1/_095_} {u_x2y1/_096_} {u_x2y1/_097_} {u_x2y1/_098_} {u_x2y1/_099_} {u_x2y1/_100_} {u_x2y1/_101_} {u_x2y1/_102_} {u_x2y1/_103_} {u_x2y1/_104_} {u_x2y1/_105_} {u_x2y1/_106_} {u_x2y1/_107_} {u_x2y1/_108_} {u_x2y1/_109_} {u_x2y1/_110_} {u_x2y1/_111_} {u_x2y1/_112_} {u_x2y1/_113_} {u_x2y1/_114_} {u_x2y1/_115_} {u_x2y1/_116_} {u_x2y1/_117_} {u_x2y1/_118_} {u_x2y1/_119_} {u_x2y1/_120_} {u_x2y1/_121_} {u_x2y1/_122_} {u_x2y1/_123_} {u_x2y1/_124_} {u_x2y1/_125_} {u_x2y1/_126_} {u_x2y1/_127_} {u_x2y1/_128_} {u_x2y1/_129_} {u_x2y1/_130_} {u_x2y1/_131_} {u_x2y1/_132_} {u_x2y1/_133_} {u_x2y1/_134_} {u_x2y1/_135_} {u_x2y1/_136_} {u_x2y1/_137_} {u_x2y1/_138_} {u_x2y1/_139_} {u_x2y1/_140_} {u_x2y1/_141_} {u_x2y1/_142_} {u_x2y1/_143_} {u_x2y1/_144_} {u_x2y1/_145_} {u_x2y1/_146_} {u_x2y1/_147_} {u_x2y1/_148_} {u_x2y1/_149_} {u_x2y1/_150_} {u_x2y1/_151_} {u_x2y1/_152_} {u_x2y1/_153_} {u_x2y1/_154_} {u_x2y1/_155_} {u_x2y1/_156_} {u_x2y1/_157_} {u_x2y1/net100} {u_x2y1/net101} {u_x2y1/net104} {u_x2y1/net111} {u_x2y1/net112} {u_x2y1/net260} {u_x2y1/net261} {u_x2y1/net262} {u_x2y1/net263} {u_x2y1/net264} {u_x2y1/net307} {u_x2y1/net308} {u_x2y1/net309} {u_x2y1/net310} {u_x2y1/net311} {u_x2y1/net312} {u_x2y1/net313} {u_x2y1/net314} {u_x2y1/net315} {u_x2y1/net316} {u_x2y1/net317} {u_x2y1/net318} {u_x2y1/net319} {u_x2y1/net320} {u_x2y1/net321} {u_x2y1/net322} {u_x2y1/net323} {u_x2y1/net324} {u_x2y1/net364} {u_x2y1/net385} {u_x2y1/net386} {u_x2y1/net387} {u_x2y1/net388} {u_x2y1/net425} {u_x2y1/net426} {u_x2y1/net427} {u_x2y1/net428} {u_x2y1/net429} {u_x2y1/net430} {u_x2y1/net431} {u_x2y1/net432} {u_x2y1/net433} {u_x2y1/net434} {u_x2y1/net435} {u_x2y1/net436} {u_x2y1/net437} {u_x2y1/net438} {u_x2y1/net439} {u_x2y1/net440} {u_x2y2/_000_} {u_x2y2/_001_} {u_x2y2/_002_} {u_x2y2/_003_} {u_x2y2/_004_} {u_x2y2/_005_} {u_x2y2/_006_} {u_x2y2/_007_} {u_x2y2/_008_} {u_x2y2/_009_} {u_x2y2/_010_} {u_x2y2/_011_} {u_x2y2/_012_} {u_x2y2/_013_} {u_x2y2/_014_} {u_x2y2/_015_} {u_x2y2/_016_} {u_x2y2/_017_} {u_x2y2/_018_} {u_x2y2/_019_} {u_x2y2/_020_} {u_x2y2/_021_} {u_x2y2/_022_} {u_x2y2/_023_} {u_x2y2/_024_} {u_x2y2/_025_} {u_x2y2/_026_} {u_x2y2/_027_} {u_x2y2/_028_} {u_x2y2/_029_} {u_x2y2/_030_} {u_x2y2/_031_} {u_x2y2/_032_} {u_x2y2/_033_} {u_x2y2/_034_} {u_x2y2/_035_} {u_x2y2/_036_} {u_x2y2/_037_} {u_x2y2/_038_} {u_x2y2/_039_} {u_x2y2/_040_} {u_x2y2/_041_} {u_x2y2/_042_} {u_x2y2/_043_} {u_x2y2/_044_} {u_x2y2/_045_} {u_x2y2/_046_} {u_x2y2/_047_} {u_x2y2/_048_} {u_x2y2/_049_} {u_x2y2/_050_} {u_x2y2/_051_} {u_x2y2/_052_} {u_x2y2/_053_} {u_x2y2/_054_} {u_x2y2/_055_} {u_x2y2/_056_} {u_x2y2/_057_} {u_x2y2/_058_} {u_x2y2/_059_} {u_x2y2/_060_} {u_x2y2/_061_} {u_x2y2/_062_} {u_x2y2/_063_} {u_x2y2/_064_} {u_x2y2/_065_} {u_x2y2/_066_} {u_x2y2/_067_} {u_x2y2/_068_} {u_x2y2/_069_} {u_x2y2/_070_} {u_x2y2/_071_} {u_x2y2/_072_} {u_x2y2/_073_} {u_x2y2/_074_} {u_x2y2/_075_} {u_x2y2/_076_} {u_x2y2/_077_} {u_x2y2/_078_} {u_x2y2/_079_} {u_x2y2/_080_} {u_x2y2/_081_} {u_x2y2/_082_} {u_x2y2/_083_} {u_x2y2/_084_} {u_x2y2/_085_} {u_x2y2/_086_} {u_x2y2/_087_} {u_x2y2/_088_} {u_x2y2/_089_} {u_x2y2/_090_} {u_x2y2/_091_} {u_x2y2/_092_} {u_x2y2/_093_} {u_x2y2/_094_} {u_x2y2/_095_} {u_x2y2/_096_} {u_x2y2/_097_} {u_x2y2/_098_} {u_x2y2/_099_} {u_x2y2/_100_} {u_x2y2/_101_} {u_x2y2/_102_} {u_x2y2/_103_} {u_x2y2/_104_} {u_x2y2/_105_} {u_x2y2/_106_} {u_x2y2/_107_} {u_x2y2/_108_} {u_x2y2/_109_} {u_x2y2/_110_} {u_x2y2/_111_} {u_x2y2/_112_} {u_x2y2/_113_} {u_x2y2/_114_} {u_x2y2/_115_} {u_x2y2/_116_} {u_x2y2/_117_} {u_x2y2/_118_} {u_x2y2/_119_} {u_x2y2/_120_} {u_x2y2/_121_} {u_x2y2/_122_} {u_x2y2/_123_} {u_x2y2/_124_} {u_x2y2/_125_} {u_x2y2/_126_} {u_x2y2/_127_} {u_x2y2/_128_} {u_x2y2/_129_} {u_x2y2/_130_} {u_x2y2/_131_} {u_x2y2/_132_} {u_x2y2/_133_} {u_x2y2/_134_} {u_x2y2/_135_} {u_x2y2/_136_} {u_x2y2/_137_} {u_x2y2/_138_} {u_x2y2/_139_} {u_x2y2/_140_} {u_x2y2/_141_} {u_x2y2/_142_} {u_x2y2/_143_} {u_x2y2/_144_} {u_x2y2/_145_} {u_x2y2/_146_} {u_x2y2/_147_} {u_x2y2/_148_} {u_x2y2/_149_} {u_x2y2/_150_} {u_x2y2/_151_} {u_x2y2/_152_} {u_x2y2/_153_} {u_x2y2/_154_} {u_x2y2/_155_} {u_x2y2/_156_} {u_x2y2/_157_} {u_x2y2/net102} {u_x2y2/net103} {u_x2y2/net113} {u_x2y2/net114} {u_x2y2/net250} {u_x2y2/net251} {u_x2y2/net252} {u_x2y2/net253} {u_x2y2/net254} {u_x2y2/net255} {u_x2y2/net256} {u_x2y2/net257} {u_x2y2/net258} {u_x2y2/net259} {u_x2y2/net298} {u_x2y2/net299} {u_x2y2/net300} {u_x2y2/net301} {u_x2y2/net302} {u_x2y2/net303} {u_x2y2/net304} {u_x2y2/net305} {u_x2y2/net306} {u_x2y2/net360} {u_x2y2/net361} {u_x2y2/net362} {u_x2y2/net393} {u_x2y2/net394} {u_x2y2/net395} {u_x2y2/net396} {u_x2y2/net397} {u_x2y2/net398} {u_x2y2/net399} {u_x2y2/net400} {u_x2y2/net405} {u_x2y2/net406} {u_x2y2/net407} {u_x2y2/net408} {u_x2y2/net457} {u_x2y2/net458} {u_x2y2/net459} {u_x2y2/net460} {u_x2y2/net461} {u_x2y2/net462} {u_x2y2/net463} {u_x2y2/net464} {word[0]} {word[10]} {word[11]} {word[12]} {word[13]} {word[14]} {word[15]} {word[16]} {word[17]} {word[18]} {word[19]} {word[1]} {word[20]} {word[21]} {word[22]} {word[23]} {word[24]} {word[25]} {word[26]} {word[27]} {word[28]} {word[29]} {word[2]} {word[30]} {word[31]} {word[3]} {word[4]} {word[5]} {word[6]} {word[7]} {word[8]} {word[9]} {word_valid} {x1y1_cfg[0]} {x1y1_cfg[100]} {x1y1_cfg[101]} {x1y1_cfg[102]} {x1y1_cfg[103]} {x1y1_cfg[104]} {x1y1_cfg[105]} {x1y1_cfg[106]} {x1y1_cfg[107]} {x1y1_cfg[108]} {x1y1_cfg[109]} {x1y1_cfg[10]} {x1y1_cfg[110]} {x1y1_cfg[111]} {x1y1_cfg[112]} {x1y1_cfg[113]} {x1y1_cfg[114]} {x1y1_cfg[115]} {x1y1_cfg[116]} {x1y1_cfg[117]} {x1y1_cfg[118]} {x1y1_cfg[119]} {x1y1_cfg[11]} {x1y1_cfg[120]} {x1y1_cfg[121]} {x1y1_cfg[122]} {x1y1_cfg[123]} {x1y1_cfg[124]} {x1y1_cfg[125]} {x1y1_cfg[126]} {x1y1_cfg[127]} {x1y1_cfg[128]} {x1y1_cfg[129]} {x1y1_cfg[12]} {x1y1_cfg[130]} {x1y1_cfg[131]} {x1y1_cfg[132]} {x1y1_cfg[133]} {x1y1_cfg[134]} {x1y1_cfg[135]} {x1y1_cfg[136]} {x1y1_cfg[137]} {x1y1_cfg[138]} {x1y1_cfg[139]} {x1y1_cfg[13]} {x1y1_cfg[140]} {x1y1_cfg[141]} {x1y1_cfg[142]} {x1y1_cfg[143]} {x1y1_cfg[144]} {x1y1_cfg[145]} {x1y1_cfg[146]} {x1y1_cfg[147]} {x1y1_cfg[148]} {x1y1_cfg[149]} {x1y1_cfg[14]} {x1y1_cfg[150]} {x1y1_cfg[151]} {x1y1_cfg[152]} {x1y1_cfg[153]} {x1y1_cfg[154]} {x1y1_cfg[155]} {x1y1_cfg[156]} {x1y1_cfg[157]} {x1y1_cfg[15]} {x1y1_cfg[16]} {x1y1_cfg[17]} {x1y1_cfg[18]} {x1y1_cfg[19]} {x1y1_cfg[1]} {x1y1_cfg[20]} {x1y1_cfg[21]} {x1y1_cfg[22]} {x1y1_cfg[23]} {x1y1_cfg[24]} {x1y1_cfg[25]} {x1y1_cfg[26]} {x1y1_cfg[27]} {x1y1_cfg[28]} {x1y1_cfg[29]} {x1y1_cfg[2]} {x1y1_cfg[30]} {x1y1_cfg[31]} {x1y1_cfg[32]} {x1y1_cfg[33]} {x1y1_cfg[34]} {x1y1_cfg[35]} {x1y1_cfg[36]} {x1y1_cfg[37]} {x1y1_cfg[38]} {x1y1_cfg[39]} {x1y1_cfg[3]} {x1y1_cfg[40]} {x1y1_cfg[41]} {x1y1_cfg[42]} {x1y1_cfg[43]} {x1y1_cfg[44]} {x1y1_cfg[45]} {x1y1_cfg[46]} {x1y1_cfg[47]} {x1y1_cfg[48]} {x1y1_cfg[49]} {x1y1_cfg[4]} {x1y1_cfg[50]} {x1y1_cfg[51]} {x1y1_cfg[52]} {x1y1_cfg[53]} {x1y1_cfg[54]} {x1y1_cfg[55]} {x1y1_cfg[56]} {x1y1_cfg[57]} {x1y1_cfg[58]} {x1y1_cfg[59]} {x1y1_cfg[5]} {x1y1_cfg[60]} {x1y1_cfg[61]} {x1y1_cfg[62]} {x1y1_cfg[63]} {x1y1_cfg[64]} {x1y1_cfg[65]} {x1y1_cfg[66]} {x1y1_cfg[67]} {x1y1_cfg[68]} {x1y1_cfg[69]} {x1y1_cfg[6]} {x1y1_cfg[70]} {x1y1_cfg[71]} {x1y1_cfg[72]} {x1y1_cfg[73]} {x1y1_cfg[74]} {x1y1_cfg[75]} {x1y1_cfg[76]} {x1y1_cfg[77]} {x1y1_cfg[78]} {x1y1_cfg[79]} {x1y1_cfg[7]} {x1y1_cfg[80]} {x1y1_cfg[81]} {x1y1_cfg[82]} {x1y1_cfg[83]} {x1y1_cfg[84]} {x1y1_cfg[85]} {x1y1_cfg[86]} {x1y1_cfg[87]} {x1y1_cfg[88]} {x1y1_cfg[89]} {x1y1_cfg[8]} {x1y1_cfg[90]} {x1y1_cfg[91]} {x1y1_cfg[92]} {x1y1_cfg[93]} {x1y1_cfg[94]} {x1y1_cfg[95]} {x1y1_cfg[96]} {x1y1_cfg[97]} {x1y1_cfg[98]} {x1y1_cfg[99]} {x1y1_cfg[9]} {x1y2_cfg[0]} {x1y2_cfg[100]} {x1y2_cfg[101]} {x1y2_cfg[102]} {x1y2_cfg[103]} {x1y2_cfg[104]} {x1y2_cfg[105]} {x1y2_cfg[106]} {x1y2_cfg[107]} {x1y2_cfg[108]} {x1y2_cfg[109]} {x1y2_cfg[10]} {x1y2_cfg[110]} {x1y2_cfg[111]} {x1y2_cfg[112]} {x1y2_cfg[113]} {x1y2_cfg[114]} {x1y2_cfg[115]} {x1y2_cfg[116]} {x1y2_cfg[117]} {x1y2_cfg[118]} {x1y2_cfg[119]} {x1y2_cfg[11]} {x1y2_cfg[120]} {x1y2_cfg[121]} {x1y2_cfg[122]} {x1y2_cfg[123]} {x1y2_cfg[124]} {x1y2_cfg[125]} {x1y2_cfg[126]} {x1y2_cfg[127]} {x1y2_cfg[128]} {x1y2_cfg[129]} {x1y2_cfg[12]} {x1y2_cfg[130]} {x1y2_cfg[131]} {x1y2_cfg[132]} {x1y2_cfg[133]} {x1y2_cfg[134]} {x1y2_cfg[135]} {x1y2_cfg[136]} {x1y2_cfg[137]} {x1y2_cfg[138]} {x1y2_cfg[139]} {x1y2_cfg[13]} {x1y2_cfg[140]} {x1y2_cfg[141]} {x1y2_cfg[142]} {x1y2_cfg[143]} {x1y2_cfg[144]} {x1y2_cfg[145]} {x1y2_cfg[146]} {x1y2_cfg[147]} {x1y2_cfg[148]} {x1y2_cfg[149]} {x1y2_cfg[14]} {x1y2_cfg[150]} {x1y2_cfg[151]} {x1y2_cfg[152]} {x1y2_cfg[153]} {x1y2_cfg[154]} {x1y2_cfg[155]} {x1y2_cfg[156]} {x1y2_cfg[157]} {x1y2_cfg[15]} {x1y2_cfg[16]} {x1y2_cfg[17]} {x1y2_cfg[18]} {x1y2_cfg[19]} {x1y2_cfg[1]} {x1y2_cfg[20]} {x1y2_cfg[21]} {x1y2_cfg[22]} {x1y2_cfg[23]} {x1y2_cfg[24]} {x1y2_cfg[25]} {x1y2_cfg[26]} {x1y2_cfg[27]} {x1y2_cfg[28]} {x1y2_cfg[29]} {x1y2_cfg[2]} {x1y2_cfg[30]} {x1y2_cfg[31]} {x1y2_cfg[32]} {x1y2_cfg[33]} {x1y2_cfg[34]} {x1y2_cfg[35]} {x1y2_cfg[36]} {x1y2_cfg[37]} {x1y2_cfg[38]} {x1y2_cfg[39]} {x1y2_cfg[3]} {x1y2_cfg[40]} {x1y2_cfg[41]} {x1y2_cfg[42]} {x1y2_cfg[43]} {x1y2_cfg[44]} {x1y2_cfg[45]} {x1y2_cfg[46]} {x1y2_cfg[47]} {x1y2_cfg[48]} {x1y2_cfg[49]} {x1y2_cfg[4]} {x1y2_cfg[50]} {x1y2_cfg[51]} {x1y2_cfg[52]} {x1y2_cfg[53]} {x1y2_cfg[54]} {x1y2_cfg[55]} {x1y2_cfg[56]} {x1y2_cfg[57]} {x1y2_cfg[58]} {x1y2_cfg[59]} {x1y2_cfg[5]} {x1y2_cfg[60]} {x1y2_cfg[61]} {x1y2_cfg[62]} {x1y2_cfg[63]} {x1y2_cfg[64]} {x1y2_cfg[65]} {x1y2_cfg[66]} {x1y2_cfg[67]} {x1y2_cfg[68]} {x1y2_cfg[69]} {x1y2_cfg[6]} {x1y2_cfg[70]} {x1y2_cfg[71]} {x1y2_cfg[72]} {x1y2_cfg[73]} {x1y2_cfg[74]} {x1y2_cfg[75]} {x1y2_cfg[76]} {x1y2_cfg[77]} {x1y2_cfg[78]} {x1y2_cfg[79]} {x1y2_cfg[7]} {x1y2_cfg[80]} {x1y2_cfg[81]} {x1y2_cfg[82]} {x1y2_cfg[83]} {x1y2_cfg[84]} {x1y2_cfg[85]} {x1y2_cfg[86]} {x1y2_cfg[87]} {x1y2_cfg[88]} {x1y2_cfg[89]} {x1y2_cfg[8]} {x1y2_cfg[90]} {x1y2_cfg[91]} {x1y2_cfg[92]} {x1y2_cfg[93]} {x1y2_cfg[94]} {x1y2_cfg[95]} {x1y2_cfg[96]} {x1y2_cfg[97]} {x1y2_cfg[98]} {x1y2_cfg[99]} {x1y2_cfg[9]} {x2y1_cfg[0]} {x2y1_cfg[100]} {x2y1_cfg[101]} {x2y1_cfg[102]} {x2y1_cfg[103]} {x2y1_cfg[104]} {x2y1_cfg[105]} {x2y1_cfg[106]} {x2y1_cfg[107]} {x2y1_cfg[108]} {x2y1_cfg[109]} {x2y1_cfg[10]} {x2y1_cfg[110]} {x2y1_cfg[111]} {x2y1_cfg[112]} {x2y1_cfg[113]} {x2y1_cfg[114]} {x2y1_cfg[115]} {x2y1_cfg[116]} {x2y1_cfg[117]} {x2y1_cfg[118]} {x2y1_cfg[119]} {x2y1_cfg[11]} {x2y1_cfg[120]} {x2y1_cfg[121]} {x2y1_cfg[122]} {x2y1_cfg[123]} {x2y1_cfg[124]} {x2y1_cfg[125]} {x2y1_cfg[126]} {x2y1_cfg[127]} {x2y1_cfg[128]} {x2y1_cfg[129]} {x2y1_cfg[12]} {x2y1_cfg[130]} {x2y1_cfg[131]} {x2y1_cfg[132]} {x2y1_cfg[133]} {x2y1_cfg[134]} {x2y1_cfg[135]} {x2y1_cfg[136]} {x2y1_cfg[137]} {x2y1_cfg[138]} {x2y1_cfg[139]} {x2y1_cfg[13]} {x2y1_cfg[140]} {x2y1_cfg[141]} {x2y1_cfg[142]} {x2y1_cfg[143]} {x2y1_cfg[144]} {x2y1_cfg[145]} {x2y1_cfg[146]} {x2y1_cfg[147]} {x2y1_cfg[148]} {x2y1_cfg[149]} {x2y1_cfg[14]} {x2y1_cfg[150]} {x2y1_cfg[151]} {x2y1_cfg[152]} {x2y1_cfg[153]} {x2y1_cfg[154]} {x2y1_cfg[155]} {x2y1_cfg[156]} {x2y1_cfg[157]} {x2y1_cfg[15]} {x2y1_cfg[16]} {x2y1_cfg[17]} {x2y1_cfg[18]} {x2y1_cfg[19]} {x2y1_cfg[1]} {x2y1_cfg[20]} {x2y1_cfg[21]} {x2y1_cfg[22]} {x2y1_cfg[23]} {x2y1_cfg[24]} {x2y1_cfg[25]} {x2y1_cfg[26]} {x2y1_cfg[27]} {x2y1_cfg[28]} {x2y1_cfg[29]} {x2y1_cfg[2]} {x2y1_cfg[30]} {x2y1_cfg[31]} {x2y1_cfg[32]} {x2y1_cfg[33]} {x2y1_cfg[34]} {x2y1_cfg[35]} {x2y1_cfg[36]} {x2y1_cfg[37]} {x2y1_cfg[38]} {x2y1_cfg[39]} {x2y1_cfg[3]} {x2y1_cfg[40]} {x2y1_cfg[41]} {x2y1_cfg[42]} {x2y1_cfg[43]} {x2y1_cfg[44]} {x2y1_cfg[45]} {x2y1_cfg[46]} {x2y1_cfg[47]} {x2y1_cfg[48]} {x2y1_cfg[49]} {x2y1_cfg[4]} {x2y1_cfg[50]} {x2y1_cfg[51]} {x2y1_cfg[52]} {x2y1_cfg[53]} {x2y1_cfg[54]} {x2y1_cfg[55]} {x2y1_cfg[56]} {x2y1_cfg[57]} {x2y1_cfg[58]} {x2y1_cfg[59]} {x2y1_cfg[5]} {x2y1_cfg[60]} {x2y1_cfg[61]} {x2y1_cfg[62]} {x2y1_cfg[63]} {x2y1_cfg[64]} {x2y1_cfg[65]} {x2y1_cfg[66]} {x2y1_cfg[67]} {x2y1_cfg[68]} {x2y1_cfg[69]} {x2y1_cfg[6]} {x2y1_cfg[70]} {x2y1_cfg[71]} {x2y1_cfg[72]} {x2y1_cfg[73]} {x2y1_cfg[74]} {x2y1_cfg[75]} {x2y1_cfg[76]} {x2y1_cfg[77]} {x2y1_cfg[78]} {x2y1_cfg[79]} {x2y1_cfg[7]} {x2y1_cfg[80]} {x2y1_cfg[81]} {x2y1_cfg[82]} {x2y1_cfg[83]} {x2y1_cfg[84]} {x2y1_cfg[85]} {x2y1_cfg[86]} {x2y1_cfg[87]} {x2y1_cfg[88]} {x2y1_cfg[89]} {x2y1_cfg[8]} {x2y1_cfg[90]} {x2y1_cfg[91]} {x2y1_cfg[92]} {x2y1_cfg[93]} {x2y1_cfg[94]} {x2y1_cfg[95]} {x2y1_cfg[96]} {x2y1_cfg[97]} {x2y1_cfg[98]} {x2y1_cfg[99]} {x2y1_cfg[9]} {x2y2_cfg[0]} {x2y2_cfg[100]} {x2y2_cfg[101]} {x2y2_cfg[102]} {x2y2_cfg[103]} {x2y2_cfg[104]} {x2y2_cfg[105]} {x2y2_cfg[106]} {x2y2_cfg[107]} {x2y2_cfg[108]} {x2y2_cfg[109]} {x2y2_cfg[10]} {x2y2_cfg[110]} {x2y2_cfg[111]} {x2y2_cfg[112]} {x2y2_cfg[113]} {x2y2_cfg[114]} {x2y2_cfg[115]} {x2y2_cfg[116]} {x2y2_cfg[117]} {x2y2_cfg[118]} {x2y2_cfg[119]} {x2y2_cfg[11]} {x2y2_cfg[120]} {x2y2_cfg[121]} {x2y2_cfg[122]} {x2y2_cfg[123]} {x2y2_cfg[124]} {x2y2_cfg[125]} {x2y2_cfg[126]} {x2y2_cfg[127]} {x2y2_cfg[128]} {x2y2_cfg[129]} {x2y2_cfg[12]} {x2y2_cfg[130]} {x2y2_cfg[131]} {x2y2_cfg[132]} {x2y2_cfg[133]} {x2y2_cfg[134]} {x2y2_cfg[135]} {x2y2_cfg[136]} {x2y2_cfg[137]} {x2y2_cfg[138]} {x2y2_cfg[139]} {x2y2_cfg[13]} {x2y2_cfg[140]} {x2y2_cfg[141]} {x2y2_cfg[142]} {x2y2_cfg[143]} {x2y2_cfg[144]} {x2y2_cfg[145]} {x2y2_cfg[146]} {x2y2_cfg[147]} {x2y2_cfg[148]} {x2y2_cfg[149]} {x2y2_cfg[14]} {x2y2_cfg[150]} {x2y2_cfg[151]} {x2y2_cfg[152]} {x2y2_cfg[153]} {x2y2_cfg[154]} {x2y2_cfg[155]} {x2y2_cfg[156]} {x2y2_cfg[157]} {x2y2_cfg[15]} {x2y2_cfg[16]} {x2y2_cfg[17]} {x2y2_cfg[18]} {x2y2_cfg[19]} {x2y2_cfg[1]} {x2y2_cfg[20]} {x2y2_cfg[21]} {x2y2_cfg[22]} {x2y2_cfg[23]} {x2y2_cfg[24]} {x2y2_cfg[25]} {x2y2_cfg[26]} {x2y2_cfg[27]} {x2y2_cfg[28]} {x2y2_cfg[29]} {x2y2_cfg[2]} {x2y2_cfg[30]} {x2y2_cfg[31]} {x2y2_cfg[32]} {x2y2_cfg[33]} {x2y2_cfg[34]} {x2y2_cfg[35]} {x2y2_cfg[36]} {x2y2_cfg[37]} {x2y2_cfg[38]} {x2y2_cfg[39]} {x2y2_cfg[3]} {x2y2_cfg[40]} {x2y2_cfg[41]} {x2y2_cfg[42]} {x2y2_cfg[43]} {x2y2_cfg[44]} {x2y2_cfg[45]} {x2y2_cfg[46]} {x2y2_cfg[47]} {x2y2_cfg[48]} {x2y2_cfg[49]} {x2y2_cfg[4]} {x2y2_cfg[50]} {x2y2_cfg[51]} {x2y2_cfg[52]} {x2y2_cfg[53]} {x2y2_cfg[54]} {x2y2_cfg[55]} {x2y2_cfg[56]} {x2y2_cfg[57]} {x2y2_cfg[58]} {x2y2_cfg[59]} {x2y2_cfg[5]} {x2y2_cfg[60]} {x2y2_cfg[61]} {x2y2_cfg[62]} {x2y2_cfg[63]} {x2y2_cfg[64]} {x2y2_cfg[65]} {x2y2_cfg[66]} {x2y2_cfg[67]} {x2y2_cfg[68]} {x2y2_cfg[69]} {x2y2_cfg[6]} {x2y2_cfg[70]} {x2y2_cfg[71]} {x2y2_cfg[72]} {x2y2_cfg[73]} {x2y2_cfg[74]} {x2y2_cfg[75]} {x2y2_cfg[76]} {x2y2_cfg[77]} {x2y2_cfg[78]} {x2y2_cfg[79]} {x2y2_cfg[7]} {x2y2_cfg[80]} {x2y2_cfg[81]} {x2y2_cfg[82]} {x2y2_cfg[83]} {x2y2_cfg[84]} {x2y2_cfg[85]} {x2y2_cfg[86]} {x2y2_cfg[87]} {x2y2_cfg[88]} {x2y2_cfg[89]} {x2y2_cfg[8]} {x2y2_cfg[90]} {x2y2_cfg[91]} {x2y2_cfg[92]} {x2y2_cfg[93]} {x2y2_cfg[94]} {x2y2_cfg[95]} {x2y2_cfg[96]} {x2y2_cfg[97]} {x2y2_cfg[98]} {x2y2_cfg[99]} {x2y2_cfg[9]}]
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
read_spef /home/ubuntu/GitHub/sg13g2-fpga/.loom/worktrees/issue-237/flow/build/loader/cfg_loader.spef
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
puts "===KLT_STA_CLOCK_LATENCY_BEGIN==="
catch {report_clock_latency -digits 6} klt_clock_latency_msg
puts "===KLT_STA_CLOCK_LATENCY_END==="
puts "===KLT_STA_CLOCK_SINK_COUNT_BEGIN==="
if {[catch {
        set klt_sink_clks [get_clocks clk]
        if {[llength $klt_sink_clks] != 1} {
            error "get_clocks did not name exactly one clock"
        }
        llength [all_registers -clock $klt_sink_clks -clock_pins]
    } klt_sink_msg]} {
        puts "KLT_STA_CLOCK_SINK_COUNT_ERROR [string map [list \n { } \t { }] $klt_sink_msg]"
    } else {
        puts "KLT_STA_CLOCK_SINK_COUNT $klt_sink_msg"
    }
puts "===KLT_STA_CLOCK_SINK_COUNT_END==="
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
puts "===KLT_STA_VIOLATING_ENDPOINTS_BEGIN==="
if {[catch {
    foreach klt_ve_side {max min} {
        set klt_ve_seen {}
        foreach klt_ve_group [sta::path_group_names] {
            if {[lsearch -exact $klt_ve_seen $klt_ve_group] >= 0} {
                continue
            }
            lappend klt_ve_seen $klt_ve_group
            foreach klt_pe [find_timing_paths -path_delay $klt_ve_side -path_group [list $klt_ve_group] -group_path_count 101 -endpoint_path_count 1 -slack_max 0 -sort_by_slack] {
                set klt_ve_s [$klt_pe slack]
                if {$klt_ve_s < 0} {
                    puts "VPATH\t$klt_ve_side\t[$klt_pe check_role]\t$klt_ve_s\t[get_full_name [get_property $klt_pe startpoint]]\t[get_full_name [get_property $klt_pe endpoint]]\t$klt_ve_group"
                }
            }
        }
    }
} klt_ve_error]} {
    puts "ERROR\t[string map [list \n { } \t { }] $klt_ve_error]"
}
puts "===KLT_STA_VIOLATING_ENDPOINTS_END==="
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
