read_lef /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lef/sg13g2_tech.lef
read_lef /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lef/sg13g2_stdcell.lef
read_def /home/ubuntu/GitHub/sg13g2-fpga/.loom/worktrees/issue-249/flow/build/tile-cfgmem-baseline/.klt/place-and-route/logic_tile_routed.def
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
foreach {klt_side klt_name klt_allowed} [list report n_in\[0\] {input output inout bidirect} report n_in\[1\] {input output inout bidirect} report n_in\[2\] {input output inout bidirect} report n_in\[3\] {input output inout bidirect} report e_in\[0\] {input output inout bidirect} report e_in\[1\] {input output inout bidirect} report e_in\[2\] {input output inout bidirect} report e_in\[3\] {input output inout bidirect} report s_in\[0\] {input output inout bidirect} report s_in\[1\] {input output inout bidirect} report s_in\[2\] {input output inout bidirect} report s_in\[3\] {input output inout bidirect} report w_in\[0\] {input output inout bidirect} report w_in\[1\] {input output inout bidirect} report w_in\[2\] {input output inout bidirect} report w_in\[3\] {input output inout bidirect} report n_out\[0\] {input output inout bidirect} report n_out\[1\] {input output inout bidirect} report n_out\[2\] {input output inout bidirect} report n_out\[3\] {input output inout bidirect} report e_out\[0\] {input output inout bidirect} report e_out\[1\] {input output inout bidirect} report e_out\[2\] {input output inout bidirect} report e_out\[3\] {input output inout bidirect} report s_out\[0\] {input output inout bidirect} report s_out\[1\] {input output inout bidirect} report s_out\[2\] {input output inout bidirect} report s_out\[3\] {input output inout bidirect} report w_out\[0\] {input output inout bidirect} report w_out\[1\] {input output inout bidirect} report w_out\[2\] {input output inout bidirect} report w_out\[3\] {input output inout bidirect} false_path cfg\[0\] {input inout bidirect} false_path cfg\[1\] {input inout bidirect} false_path cfg\[2\] {input inout bidirect} false_path cfg\[3\] {input inout bidirect} false_path cfg\[4\] {input inout bidirect} false_path cfg\[5\] {input inout bidirect} false_path cfg\[6\] {input inout bidirect} false_path cfg\[7\] {input inout bidirect} false_path cfg\[8\] {input inout bidirect} false_path cfg\[9\] {input inout bidirect} false_path cfg\[10\] {input inout bidirect} false_path cfg\[11\] {input inout bidirect} false_path cfg\[12\] {input inout bidirect} false_path cfg\[13\] {input inout bidirect} false_path cfg\[14\] {input inout bidirect} false_path cfg\[15\] {input inout bidirect} false_path cfg\[16\] {input inout bidirect} false_path cfg\[17\] {input inout bidirect} false_path cfg\[18\] {input inout bidirect} false_path cfg\[19\] {input inout bidirect} false_path cfg\[20\] {input inout bidirect} false_path cfg\[21\] {input inout bidirect} false_path cfg\[22\] {input inout bidirect} false_path cfg\[23\] {input inout bidirect} false_path cfg\[24\] {input inout bidirect} false_path cfg\[25\] {input inout bidirect} false_path cfg\[26\] {input inout bidirect} false_path cfg\[27\] {input inout bidirect} false_path cfg\[28\] {input inout bidirect} false_path cfg\[29\] {input inout bidirect} false_path cfg\[30\] {input inout bidirect} false_path cfg\[31\] {input inout bidirect} false_path cfg\[32\] {input inout bidirect} false_path cfg\[33\] {input inout bidirect} false_path cfg\[34\] {input inout bidirect} false_path cfg\[35\] {input inout bidirect} false_path cfg\[36\] {input inout bidirect} false_path cfg\[37\] {input inout bidirect} false_path cfg\[38\] {input inout bidirect} false_path cfg\[39\] {input inout bidirect} false_path cfg\[40\] {input inout bidirect} false_path cfg\[41\] {input inout bidirect} false_path cfg\[42\] {input inout bidirect} false_path cfg\[43\] {input inout bidirect} false_path cfg\[44\] {input inout bidirect} false_path cfg\[45\] {input inout bidirect} false_path cfg\[46\] {input inout bidirect} false_path cfg\[47\] {input inout bidirect} false_path cfg\[48\] {input inout bidirect} false_path cfg\[49\] {input inout bidirect} false_path cfg\[50\] {input inout bidirect} false_path cfg\[51\] {input inout bidirect} false_path cfg\[52\] {input inout bidirect} false_path cfg\[53\] {input inout bidirect} false_path cfg\[54\] {input inout bidirect} false_path cfg\[55\] {input inout bidirect} false_path cfg\[56\] {input inout bidirect} false_path cfg\[57\] {input inout bidirect} false_path cfg\[58\] {input inout bidirect} false_path cfg\[59\] {input inout bidirect} false_path cfg\[60\] {input inout bidirect} false_path cfg\[61\] {input inout bidirect} false_path cfg\[62\] {input inout bidirect} false_path cfg\[63\] {input inout bidirect} false_path cfg\[64\] {input inout bidirect} false_path cfg\[65\] {input inout bidirect} false_path cfg\[66\] {input inout bidirect} false_path cfg\[67\] {input inout bidirect} false_path cfg\[68\] {input inout bidirect} false_path cfg\[69\] {input inout bidirect} false_path cfg\[70\] {input inout bidirect} false_path cfg\[71\] {input inout bidirect} false_path cfg\[72\] {input inout bidirect} false_path cfg\[73\] {input inout bidirect} false_path cfg\[74\] {input inout bidirect} false_path cfg\[75\] {input inout bidirect} false_path cfg\[76\] {input inout bidirect} false_path cfg\[77\] {input inout bidirect} false_path cfg\[78\] {input inout bidirect} false_path cfg\[79\] {input inout bidirect} false_path cfg\[80\] {input inout bidirect} false_path cfg\[81\] {input inout bidirect} false_path cfg\[82\] {input inout bidirect} false_path cfg\[83\] {input inout bidirect} false_path cfg\[84\] {input inout bidirect} false_path cfg\[85\] {input inout bidirect} false_path cfg\[86\] {input inout bidirect} false_path cfg\[87\] {input inout bidirect} false_path cfg\[88\] {input inout bidirect} false_path cfg\[89\] {input inout bidirect} false_path cfg\[90\] {input inout bidirect} false_path cfg\[91\] {input inout bidirect} false_path cfg\[92\] {input inout bidirect} false_path cfg\[93\] {input inout bidirect} false_path cfg\[94\] {input inout bidirect} false_path cfg\[95\] {input inout bidirect} false_path cfg\[96\] {input inout bidirect} false_path cfg\[97\] {input inout bidirect} false_path cfg\[98\] {input inout bidirect} false_path cfg\[99\] {input inout bidirect} false_path cfg\[100\] {input inout bidirect} false_path cfg\[101\] {input inout bidirect} false_path cfg\[102\] {input inout bidirect} false_path cfg\[103\] {input inout bidirect} false_path cfg\[104\] {input inout bidirect} false_path cfg\[105\] {input inout bidirect} false_path cfg\[106\] {input inout bidirect} false_path cfg\[107\] {input inout bidirect} false_path cfg\[108\] {input inout bidirect} false_path cfg\[109\] {input inout bidirect} false_path cfg\[110\] {input inout bidirect} false_path cfg\[111\] {input inout bidirect} false_path cfg\[112\] {input inout bidirect} false_path cfg\[113\] {input inout bidirect} false_path cfg\[114\] {input inout bidirect} false_path cfg\[115\] {input inout bidirect} false_path cfg\[116\] {input inout bidirect} false_path cfg\[117\] {input inout bidirect} false_path cfg\[118\] {input inout bidirect} false_path cfg\[119\] {input inout bidirect} false_path cfg\[120\] {input inout bidirect} false_path cfg\[121\] {input inout bidirect} false_path cfg\[122\] {input inout bidirect} false_path cfg\[123\] {input inout bidirect} false_path cfg\[124\] {input inout bidirect} false_path cfg\[125\] {input inout bidirect} false_path cfg\[126\] {input inout bidirect} false_path cfg\[127\] {input inout bidirect} false_path cfg\[128\] {input inout bidirect} false_path cfg\[129\] {input inout bidirect} false_path cfg\[130\] {input inout bidirect} false_path cfg\[131\] {input inout bidirect} false_path cfg\[132\] {input inout bidirect} false_path cfg\[133\] {input inout bidirect} false_path cfg\[134\] {input inout bidirect} false_path cfg\[135\] {input inout bidirect} false_path cfg\[136\] {input inout bidirect} false_path cfg\[137\] {input inout bidirect} false_path cfg\[138\] {input inout bidirect} false_path cfg\[139\] {input inout bidirect} false_path cfg\[140\] {input inout bidirect} false_path cfg\[141\] {input inout bidirect} false_path cfg\[142\] {input inout bidirect} false_path cfg\[143\] {input inout bidirect} false_path cfg\[144\] {input inout bidirect} false_path cfg\[145\] {input inout bidirect} false_path cfg\[146\] {input inout bidirect} false_path cfg\[147\] {input inout bidirect} false_path cfg\[148\] {input inout bidirect} false_path cfg\[149\] {input inout bidirect} false_path cfg\[150\] {input inout bidirect} false_path cfg\[151\] {input inout bidirect} false_path cfg\[152\] {input inout bidirect} false_path cfg\[153\] {input inout bidirect} false_path cfg\[154\] {input inout bidirect} false_path cfg\[155\] {input inout bidirect} false_path cfg\[156\] {input inout bidirect} false_path cfg\[157\] {input inout bidirect}] {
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
set klt_clock_port [get_ports clk]
set klt_non_clock_inputs [lsearch -inline -all -not -exact [all_inputs] $klt_clock_port]
set_input_delay 0.0 -clock clk $klt_non_clock_inputs
set_output_delay 0.0 -clock clk [all_outputs]
set_false_path -from [get_ports cfg\[0\]]
set_false_path -from [get_ports cfg\[1\]]
set_false_path -from [get_ports cfg\[2\]]
set_false_path -from [get_ports cfg\[3\]]
set_false_path -from [get_ports cfg\[4\]]
set_false_path -from [get_ports cfg\[5\]]
set_false_path -from [get_ports cfg\[6\]]
set_false_path -from [get_ports cfg\[7\]]
set_false_path -from [get_ports cfg\[8\]]
set_false_path -from [get_ports cfg\[9\]]
set_false_path -from [get_ports cfg\[10\]]
set_false_path -from [get_ports cfg\[11\]]
set_false_path -from [get_ports cfg\[12\]]
set_false_path -from [get_ports cfg\[13\]]
set_false_path -from [get_ports cfg\[14\]]
set_false_path -from [get_ports cfg\[15\]]
set_false_path -from [get_ports cfg\[16\]]
set_false_path -from [get_ports cfg\[17\]]
set_false_path -from [get_ports cfg\[18\]]
set_false_path -from [get_ports cfg\[19\]]
set_false_path -from [get_ports cfg\[20\]]
set_false_path -from [get_ports cfg\[21\]]
set_false_path -from [get_ports cfg\[22\]]
set_false_path -from [get_ports cfg\[23\]]
set_false_path -from [get_ports cfg\[24\]]
set_false_path -from [get_ports cfg\[25\]]
set_false_path -from [get_ports cfg\[26\]]
set_false_path -from [get_ports cfg\[27\]]
set_false_path -from [get_ports cfg\[28\]]
set_false_path -from [get_ports cfg\[29\]]
set_false_path -from [get_ports cfg\[30\]]
set_false_path -from [get_ports cfg\[31\]]
set_false_path -from [get_ports cfg\[32\]]
set_false_path -from [get_ports cfg\[33\]]
set_false_path -from [get_ports cfg\[34\]]
set_false_path -from [get_ports cfg\[35\]]
set_false_path -from [get_ports cfg\[36\]]
set_false_path -from [get_ports cfg\[37\]]
set_false_path -from [get_ports cfg\[38\]]
set_false_path -from [get_ports cfg\[39\]]
set_false_path -from [get_ports cfg\[40\]]
set_false_path -from [get_ports cfg\[41\]]
set_false_path -from [get_ports cfg\[42\]]
set_false_path -from [get_ports cfg\[43\]]
set_false_path -from [get_ports cfg\[44\]]
set_false_path -from [get_ports cfg\[45\]]
set_false_path -from [get_ports cfg\[46\]]
set_false_path -from [get_ports cfg\[47\]]
set_false_path -from [get_ports cfg\[48\]]
set_false_path -from [get_ports cfg\[49\]]
set_false_path -from [get_ports cfg\[50\]]
set_false_path -from [get_ports cfg\[51\]]
set_false_path -from [get_ports cfg\[52\]]
set_false_path -from [get_ports cfg\[53\]]
set_false_path -from [get_ports cfg\[54\]]
set_false_path -from [get_ports cfg\[55\]]
set_false_path -from [get_ports cfg\[56\]]
set_false_path -from [get_ports cfg\[57\]]
set_false_path -from [get_ports cfg\[58\]]
set_false_path -from [get_ports cfg\[59\]]
set_false_path -from [get_ports cfg\[60\]]
set_false_path -from [get_ports cfg\[61\]]
set_false_path -from [get_ports cfg\[62\]]
set_false_path -from [get_ports cfg\[63\]]
set_false_path -from [get_ports cfg\[64\]]
set_false_path -from [get_ports cfg\[65\]]
set_false_path -from [get_ports cfg\[66\]]
set_false_path -from [get_ports cfg\[67\]]
set_false_path -from [get_ports cfg\[68\]]
set_false_path -from [get_ports cfg\[69\]]
set_false_path -from [get_ports cfg\[70\]]
set_false_path -from [get_ports cfg\[71\]]
set_false_path -from [get_ports cfg\[72\]]
set_false_path -from [get_ports cfg\[73\]]
set_false_path -from [get_ports cfg\[74\]]
set_false_path -from [get_ports cfg\[75\]]
set_false_path -from [get_ports cfg\[76\]]
set_false_path -from [get_ports cfg\[77\]]
set_false_path -from [get_ports cfg\[78\]]
set_false_path -from [get_ports cfg\[79\]]
set_false_path -from [get_ports cfg\[80\]]
set_false_path -from [get_ports cfg\[81\]]
set_false_path -from [get_ports cfg\[82\]]
set_false_path -from [get_ports cfg\[83\]]
set_false_path -from [get_ports cfg\[84\]]
set_false_path -from [get_ports cfg\[85\]]
set_false_path -from [get_ports cfg\[86\]]
set_false_path -from [get_ports cfg\[87\]]
set_false_path -from [get_ports cfg\[88\]]
set_false_path -from [get_ports cfg\[89\]]
set_false_path -from [get_ports cfg\[90\]]
set_false_path -from [get_ports cfg\[91\]]
set_false_path -from [get_ports cfg\[92\]]
set_false_path -from [get_ports cfg\[93\]]
set_false_path -from [get_ports cfg\[94\]]
set_false_path -from [get_ports cfg\[95\]]
set_false_path -from [get_ports cfg\[96\]]
set_false_path -from [get_ports cfg\[97\]]
set_false_path -from [get_ports cfg\[98\]]
set_false_path -from [get_ports cfg\[99\]]
set_false_path -from [get_ports cfg\[100\]]
set_false_path -from [get_ports cfg\[101\]]
set_false_path -from [get_ports cfg\[102\]]
set_false_path -from [get_ports cfg\[103\]]
set_false_path -from [get_ports cfg\[104\]]
set_false_path -from [get_ports cfg\[105\]]
set_false_path -from [get_ports cfg\[106\]]
set_false_path -from [get_ports cfg\[107\]]
set_false_path -from [get_ports cfg\[108\]]
set_false_path -from [get_ports cfg\[109\]]
set_false_path -from [get_ports cfg\[110\]]
set_false_path -from [get_ports cfg\[111\]]
set_false_path -from [get_ports cfg\[112\]]
set_false_path -from [get_ports cfg\[113\]]
set_false_path -from [get_ports cfg\[114\]]
set_false_path -from [get_ports cfg\[115\]]
set_false_path -from [get_ports cfg\[116\]]
set_false_path -from [get_ports cfg\[117\]]
set_false_path -from [get_ports cfg\[118\]]
set_false_path -from [get_ports cfg\[119\]]
set_false_path -from [get_ports cfg\[120\]]
set_false_path -from [get_ports cfg\[121\]]
set_false_path -from [get_ports cfg\[122\]]
set_false_path -from [get_ports cfg\[123\]]
set_false_path -from [get_ports cfg\[124\]]
set_false_path -from [get_ports cfg\[125\]]
set_false_path -from [get_ports cfg\[126\]]
set_false_path -from [get_ports cfg\[127\]]
set_false_path -from [get_ports cfg\[128\]]
set_false_path -from [get_ports cfg\[129\]]
set_false_path -from [get_ports cfg\[130\]]
set_false_path -from [get_ports cfg\[131\]]
set_false_path -from [get_ports cfg\[132\]]
set_false_path -from [get_ports cfg\[133\]]
set_false_path -from [get_ports cfg\[134\]]
set_false_path -from [get_ports cfg\[135\]]
set_false_path -from [get_ports cfg\[136\]]
set_false_path -from [get_ports cfg\[137\]]
set_false_path -from [get_ports cfg\[138\]]
set_false_path -from [get_ports cfg\[139\]]
set_false_path -from [get_ports cfg\[140\]]
set_false_path -from [get_ports cfg\[141\]]
set_false_path -from [get_ports cfg\[142\]]
set_false_path -from [get_ports cfg\[143\]]
set_false_path -from [get_ports cfg\[144\]]
set_false_path -from [get_ports cfg\[145\]]
set_false_path -from [get_ports cfg\[146\]]
set_false_path -from [get_ports cfg\[147\]]
set_false_path -from [get_ports cfg\[148\]]
set_false_path -from [get_ports cfg\[149\]]
set_false_path -from [get_ports cfg\[150\]]
set_false_path -from [get_ports cfg\[151\]]
set_false_path -from [get_ports cfg\[152\]]
set_false_path -from [get_ports cfg\[153\]]
set_false_path -from [get_ports cfg\[154\]]
set_false_path -from [get_ports cfg\[155\]]
set_false_path -from [get_ports cfg\[156\]]
set_false_path -from [get_ports cfg\[157\]]
set klt_spef_nets [list {VDD} {VSS} {bel_en[0]} {bel_en[1]} {bel_en[2]} {bel_en[3]} {bel_o[0]} {bel_o[1]} {bel_o[2]} {bel_o[3]} {bel_sr[0]} {cfg[0]} {cfg[100]} {cfg[101]} {cfg[102]} {cfg[103]} {cfg[104]} {cfg[105]} {cfg[106]} {cfg[107]} {cfg[108]} {cfg[109]} {cfg[10]} {cfg[110]} {cfg[111]} {cfg[112]} {cfg[113]} {cfg[114]} {cfg[115]} {cfg[116]} {cfg[117]} {cfg[118]} {cfg[119]} {cfg[11]} {cfg[120]} {cfg[121]} {cfg[122]} {cfg[123]} {cfg[124]} {cfg[125]} {cfg[126]} {cfg[127]} {cfg[128]} {cfg[129]} {cfg[12]} {cfg[130]} {cfg[131]} {cfg[132]} {cfg[133]} {cfg[134]} {cfg[135]} {cfg[136]} {cfg[137]} {cfg[138]} {cfg[139]} {cfg[13]} {cfg[140]} {cfg[141]} {cfg[142]} {cfg[143]} {cfg[144]} {cfg[145]} {cfg[146]} {cfg[147]} {cfg[148]} {cfg[149]} {cfg[14]} {cfg[150]} {cfg[151]} {cfg[152]} {cfg[153]} {cfg[154]} {cfg[155]} {cfg[156]} {cfg[157]} {cfg[15]} {cfg[16]} {cfg[17]} {cfg[18]} {cfg[19]} {cfg[1]} {cfg[20]} {cfg[21]} {cfg[22]} {cfg[23]} {cfg[24]} {cfg[25]} {cfg[26]} {cfg[27]} {cfg[28]} {cfg[29]} {cfg[2]} {cfg[30]} {cfg[31]} {cfg[32]} {cfg[33]} {cfg[34]} {cfg[35]} {cfg[36]} {cfg[37]} {cfg[38]} {cfg[39]} {cfg[3]} {cfg[40]} {cfg[41]} {cfg[42]} {cfg[43]} {cfg[44]} {cfg[45]} {cfg[46]} {cfg[47]} {cfg[48]} {cfg[49]} {cfg[4]} {cfg[50]} {cfg[51]} {cfg[52]} {cfg[53]} {cfg[54]} {cfg[55]} {cfg[56]} {cfg[57]} {cfg[58]} {cfg[59]} {cfg[5]} {cfg[60]} {cfg[61]} {cfg[62]} {cfg[63]} {cfg[64]} {cfg[65]} {cfg[66]} {cfg[67]} {cfg[68]} {cfg[69]} {cfg[6]} {cfg[70]} {cfg[71]} {cfg[72]} {cfg[73]} {cfg[74]} {cfg[75]} {cfg[76]} {cfg[77]} {cfg[78]} {cfg[79]} {cfg[7]} {cfg[80]} {cfg[81]} {cfg[82]} {cfg[83]} {cfg[84]} {cfg[85]} {cfg[86]} {cfg[87]} {cfg[88]} {cfg[89]} {cfg[8]} {cfg[90]} {cfg[91]} {cfg[92]} {cfg[93]} {cfg[94]} {cfg[95]} {cfg[96]} {cfg[97]} {cfg[98]} {cfg[99]} {cfg[9]} {clk} {clknet_0_clk} {clknet_1_0__leaf_clk} {clknet_1_1__leaf_clk} {e_in[0]} {e_in[1]} {e_in[2]} {e_in[3]} {e_out[0]} {e_out[1]} {e_out[2]} {e_out[3]} {g_slice[0].u_slice/_00_} {g_slice[0].u_slice/_01_} {g_slice[0].u_slice/_02_} {g_slice[0].u_slice/_03_} {g_slice[0].u_slice/_04_} {g_slice[0].u_slice/_05_} {g_slice[0].u_slice/_06_} {g_slice[0].u_slice/_07_} {g_slice[0].u_slice/_08_} {g_slice[0].u_slice/ff_q} {g_slice[1].u_slice/_00_} {g_slice[1].u_slice/_01_} {g_slice[1].u_slice/_02_} {g_slice[1].u_slice/_03_} {g_slice[1].u_slice/_04_} {g_slice[1].u_slice/_05_} {g_slice[1].u_slice/_06_} {g_slice[1].u_slice/_07_} {g_slice[1].u_slice/_08_} {g_slice[1].u_slice/ff_q} {g_slice[2].u_slice/_00_} {g_slice[2].u_slice/_01_} {g_slice[2].u_slice/_02_} {g_slice[2].u_slice/_03_} {g_slice[2].u_slice/_04_} {g_slice[2].u_slice/_05_} {g_slice[2].u_slice/_06_} {g_slice[2].u_slice/_07_} {g_slice[2].u_slice/_08_} {g_slice[2].u_slice/ff_q} {g_slice[3].u_slice/_00_} {g_slice[3].u_slice/_01_} {g_slice[3].u_slice/_02_} {g_slice[3].u_slice/_03_} {g_slice[3].u_slice/_04_} {g_slice[3].u_slice/_05_} {g_slice[3].u_slice/_06_} {g_slice[3].u_slice/_07_} {g_slice[3].u_slice/_08_} {g_slice[3].u_slice/ff_q} {lut_in[0]} {lut_in[10]} {lut_in[11]} {lut_in[12]} {lut_in[13]} {lut_in[14]} {lut_in[15]} {lut_in[1]} {lut_in[2]} {lut_in[3]} {lut_in[4]} {lut_in[5]} {lut_in[6]} {lut_in[7]} {lut_in[8]} {lut_in[9]} {n_in[0]} {n_in[1]} {n_in[2]} {n_in[3]} {n_out[0]} {n_out[1]} {n_out[2]} {n_out[3]} {s_in[0]} {s_in[1]} {s_in[2]} {s_in[3]} {s_out[0]} {s_out[1]} {s_out[2]} {s_out[3]} {u_sm/_000_} {u_sm/_002_} {u_sm/_003_} {u_sm/_005_} {u_sm/_008_} {u_sm/_009_} {u_sm/_010_} {u_sm/_011_} {u_sm/_012_} {u_sm/_013_} {u_sm/_014_} {u_sm/_015_} {u_sm/_016_} {u_sm/_017_} {u_sm/_018_} {u_sm/_019_} {u_sm/_020_} {u_sm/_021_} {u_sm/_022_} {u_sm/_023_} {u_sm/_024_} {u_sm/_025_} {u_sm/_026_} {u_sm/_027_} {u_sm/_028_} {u_sm/_029_} {u_sm/_030_} {u_sm/_031_} {u_sm/_032_} {u_sm/_033_} {u_sm/_034_} {u_sm/_035_} {u_sm/_036_} {u_sm/_037_} {u_sm/_038_} {u_sm/_039_} {u_sm/_040_} {u_sm/_041_} {u_sm/_042_} {u_sm/_043_} {u_sm/_044_} {u_sm/_045_} {u_sm/_046_} {u_sm/_047_} {u_sm/_048_} {u_sm/_049_} {u_sm/_050_} {u_sm/_051_} {u_sm/_052_} {u_sm/_053_} {u_sm/_054_} {u_sm/_055_} {u_sm/_056_} {u_sm/_057_} {u_sm/_058_} {u_sm/_059_} {u_sm/_060_} {u_sm/_061_} {u_sm/_062_} {u_sm/_063_} {u_sm/_064_} {u_sm/_065_} {u_sm/_066_} {u_sm/_067_} {u_sm/_068_} {u_sm/_069_} {u_sm/_070_} {u_sm/_071_} {u_sm/_072_} {u_sm/_073_} {u_sm/_074_} {u_sm/_075_} {u_sm/_076_} {u_sm/_077_} {u_sm/_078_} {u_sm/_079_} {u_sm/_080_} {u_sm/_081_} {u_sm/_082_} {u_sm/_083_} {u_sm/_084_} {u_sm/_085_} {u_sm/_086_} {u_sm/_087_} {u_sm/_088_} {u_sm/_089_} {u_sm/_090_} {u_sm/_091_} {u_sm/_092_} {u_sm/_093_} {u_sm/_094_} {u_sm/_095_} {u_sm/_096_} {u_sm/_097_} {u_sm/_098_} {u_sm/_099_} {u_sm/net13} {u_sm/net14} {u_sm/net15} {u_sm/net16} {u_sm/net17} {u_sm/net18} {u_sm/net19} {u_sm/net20} {w_in[0]} {w_in[1]} {w_in[2]} {w_in[3]} {w_out[0]} {w_out[1]} {w_out[2]} {w_out[3]}]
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
read_spef /home/ubuntu/GitHub/sg13g2-fpga/.loom/worktrees/issue-249/flow/build/tile-cfgmem-baseline/logic_tile_routed.spef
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
puts "===KLT_STA_PORT_PATHS_BEGIN==="
foreach klt_rp_name [list n_in\[0\] n_in\[1\] n_in\[2\] n_in\[3\] e_in\[0\] e_in\[1\] e_in\[2\] e_in\[3\] s_in\[0\] s_in\[1\] s_in\[2\] s_in\[3\] w_in\[0\] w_in\[1\] w_in\[2\] w_in\[3\] n_out\[0\] n_out\[1\] n_out\[2\] n_out\[3\] e_out\[0\] e_out\[1\] e_out\[2\] e_out\[3\] s_out\[0\] s_out\[1\] s_out\[2\] s_out\[3\] w_out\[0\] w_out\[1\] w_out\[2\] w_out\[3\]] {
    if {[catch {
        set klt_rp_port [get_ports $klt_rp_name]
        set klt_rp_dir [get_property $klt_rp_port direction]
        puts "DIR\t$klt_rp_name\t$klt_rp_dir"
        foreach klt_rp_side {max min} {
            if {$klt_rp_dir ne "output"} {
                foreach klt_pe [find_timing_paths -from $klt_rp_port -path_delay $klt_rp_side -group_path_count 1 -endpoint_path_count 1] {
                    puts "PATH\t$klt_rp_name\t$klt_rp_side\t[$klt_pe check_role]\t[$klt_pe slack]\t[get_full_name [get_property $klt_pe startpoint]]\t[get_full_name [get_property $klt_pe endpoint]]"
                }
            }
            if {$klt_rp_dir ne "input"} {
                foreach klt_pe [find_timing_paths -to $klt_rp_port -path_delay $klt_rp_side -group_path_count 1 -endpoint_path_count 1] {
                    puts "PATH\t$klt_rp_name\t$klt_rp_side\t[$klt_pe check_role]\t[$klt_pe slack]\t[get_full_name [get_property $klt_pe startpoint]]\t[get_full_name [get_property $klt_pe endpoint]]"
                }
            }
        }
    } klt_rp_error]} {
        puts "ERROR\t$klt_rp_name\t[string map [list \n { } \t { }] $klt_rp_error]"
    }
}
puts "===KLT_STA_PORT_PATHS_END==="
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
