read_lef /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lef/sg13g2_tech.lef
read_lef /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lef/sg13g2_stdcell.lef
read_def /home/ubuntu/GitHub/sg13g2-fpga/.loom/worktrees/issue-249/flow/build/tile-cfgmem/.klt/place-and-route/logic_tile_cfg_latch.def
read_liberty /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lib/sg13g2_stdcell_slow_1p08V_125C.lib
set_cmd_units -time ns -capacitance pF
create_clock -name clk -period 20.0 [get_ports clk]
create_clock -name FrameStrobe\[0\] -period 20.0 [get_ports FrameStrobe\[0\]]
create_clock -name FrameStrobe\[1\] -period 20.0 [get_ports FrameStrobe\[1\]]
create_clock -name FrameStrobe\[2\] -period 20.0 [get_ports FrameStrobe\[2\]]
create_clock -name FrameStrobe\[3\] -period 20.0 [get_ports FrameStrobe\[3\]]
create_clock -name FrameStrobe\[4\] -period 20.0 [get_ports FrameStrobe\[4\]]
set_clock_groups -asynchronous -group [get_clocks {clk}] -group [get_clocks {FrameStrobe[0] FrameStrobe[1] FrameStrobe[2] FrameStrobe[3] FrameStrobe[4]}]
set_propagated_clock [get_clocks clk]
set_propagated_clock [get_clocks FrameStrobe\[0\]]
set_propagated_clock [get_clocks FrameStrobe\[1\]]
set_propagated_clock [get_clocks FrameStrobe\[2\]]
set_propagated_clock [get_clocks FrameStrobe\[3\]]
set_propagated_clock [get_clocks FrameStrobe\[4\]]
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
foreach {klt_side klt_name klt_allowed} [list input FrameData\[0\] {input inout bidirect} input FrameData\[1\] {input inout bidirect} input FrameData\[2\] {input inout bidirect} input FrameData\[3\] {input inout bidirect} input FrameData\[4\] {input inout bidirect} input FrameData\[5\] {input inout bidirect} input FrameData\[6\] {input inout bidirect} input FrameData\[7\] {input inout bidirect} input FrameData\[8\] {input inout bidirect} input FrameData\[9\] {input inout bidirect} input FrameData\[10\] {input inout bidirect} input FrameData\[11\] {input inout bidirect} input FrameData\[12\] {input inout bidirect} input FrameData\[13\] {input inout bidirect} input FrameData\[14\] {input inout bidirect} input FrameData\[15\] {input inout bidirect} input FrameData\[16\] {input inout bidirect} input FrameData\[17\] {input inout bidirect} input FrameData\[18\] {input inout bidirect} input FrameData\[19\] {input inout bidirect} input FrameData\[20\] {input inout bidirect} input FrameData\[21\] {input inout bidirect} input FrameData\[22\] {input inout bidirect} input FrameData\[23\] {input inout bidirect} input FrameData\[24\] {input inout bidirect} input FrameData\[25\] {input inout bidirect} input FrameData\[26\] {input inout bidirect} input FrameData\[27\] {input inout bidirect} input FrameData\[28\] {input inout bidirect} input FrameData\[29\] {input inout bidirect} input FrameData\[30\] {input inout bidirect} input FrameData\[31\] {input inout bidirect} input n_in\[0\] {input inout bidirect} input n_in\[1\] {input inout bidirect} input n_in\[2\] {input inout bidirect} input n_in\[3\] {input inout bidirect} input e_in\[0\] {input inout bidirect} input e_in\[1\] {input inout bidirect} input e_in\[2\] {input inout bidirect} input e_in\[3\] {input inout bidirect} input s_in\[0\] {input inout bidirect} input s_in\[1\] {input inout bidirect} input s_in\[2\] {input inout bidirect} input s_in\[3\] {input inout bidirect} input w_in\[0\] {input inout bidirect} input w_in\[1\] {input inout bidirect} input w_in\[2\] {input inout bidirect} input w_in\[3\] {input inout bidirect} input FrameStrobe\[5\] {input inout bidirect} input FrameStrobe\[6\] {input inout bidirect} input FrameStrobe\[7\] {input inout bidirect} input FrameStrobe\[8\] {input inout bidirect} input FrameStrobe\[9\] {input inout bidirect} input FrameStrobe\[10\] {input inout bidirect} input FrameStrobe\[11\] {input inout bidirect} input FrameStrobe\[12\] {input inout bidirect} input FrameStrobe\[13\] {input inout bidirect} input FrameStrobe\[14\] {input inout bidirect} input FrameStrobe\[15\] {input inout bidirect} input FrameStrobe\[16\] {input inout bidirect} input FrameStrobe\[17\] {input inout bidirect} input FrameStrobe\[18\] {input inout bidirect} input FrameStrobe\[19\] {input inout bidirect} output n_out\[0\] {output inout bidirect} output n_out\[1\] {output inout bidirect} output n_out\[2\] {output inout bidirect} output n_out\[3\] {output inout bidirect} output e_out\[0\] {output inout bidirect} output e_out\[1\] {output inout bidirect} output e_out\[2\] {output inout bidirect} output e_out\[3\] {output inout bidirect} output s_out\[0\] {output inout bidirect} output s_out\[1\] {output inout bidirect} output s_out\[2\] {output inout bidirect} output s_out\[3\] {output inout bidirect} output w_out\[0\] {output inout bidirect} output w_out\[1\] {output inout bidirect} output w_out\[2\] {output inout bidirect} output w_out\[3\] {output inout bidirect} output FrameData_O\[0\] {output inout bidirect} output FrameData_O\[1\] {output inout bidirect} output FrameData_O\[2\] {output inout bidirect} output FrameData_O\[3\] {output inout bidirect} output FrameData_O\[4\] {output inout bidirect} output FrameData_O\[5\] {output inout bidirect} output FrameData_O\[6\] {output inout bidirect} output FrameData_O\[7\] {output inout bidirect} output FrameData_O\[8\] {output inout bidirect} output FrameData_O\[9\] {output inout bidirect} output FrameData_O\[10\] {output inout bidirect} output FrameData_O\[11\] {output inout bidirect} output FrameData_O\[12\] {output inout bidirect} output FrameData_O\[13\] {output inout bidirect} output FrameData_O\[14\] {output inout bidirect} output FrameData_O\[15\] {output inout bidirect} output FrameData_O\[16\] {output inout bidirect} output FrameData_O\[17\] {output inout bidirect} output FrameData_O\[18\] {output inout bidirect} output FrameData_O\[19\] {output inout bidirect} output FrameData_O\[20\] {output inout bidirect} output FrameData_O\[21\] {output inout bidirect} output FrameData_O\[22\] {output inout bidirect} output FrameData_O\[23\] {output inout bidirect} output FrameData_O\[24\] {output inout bidirect} output FrameData_O\[25\] {output inout bidirect} output FrameData_O\[26\] {output inout bidirect} output FrameData_O\[27\] {output inout bidirect} output FrameData_O\[28\] {output inout bidirect} output FrameData_O\[29\] {output inout bidirect} output FrameData_O\[30\] {output inout bidirect} output FrameData_O\[31\] {output inout bidirect} output FrameStrobe_O\[0\] {output inout bidirect} output FrameStrobe_O\[1\] {output inout bidirect} output FrameStrobe_O\[2\] {output inout bidirect} output FrameStrobe_O\[3\] {output inout bidirect} output FrameStrobe_O\[4\] {output inout bidirect} output FrameStrobe_O\[5\] {output inout bidirect} output FrameStrobe_O\[6\] {output inout bidirect} output FrameStrobe_O\[7\] {output inout bidirect} output FrameStrobe_O\[8\] {output inout bidirect} output FrameStrobe_O\[9\] {output inout bidirect} output FrameStrobe_O\[10\] {output inout bidirect} output FrameStrobe_O\[11\] {output inout bidirect} output FrameStrobe_O\[12\] {output inout bidirect} output FrameStrobe_O\[13\] {output inout bidirect} output FrameStrobe_O\[14\] {output inout bidirect} output FrameStrobe_O\[15\] {output inout bidirect} output FrameStrobe_O\[16\] {output inout bidirect} output FrameStrobe_O\[17\] {output inout bidirect} output FrameStrobe_O\[18\] {output inout bidirect} output FrameStrobe_O\[19\] {output inout bidirect} report FrameData\[0\] {input output inout bidirect} report FrameData\[1\] {input output inout bidirect} report FrameData\[2\] {input output inout bidirect} report FrameData\[3\] {input output inout bidirect} report FrameData\[4\] {input output inout bidirect} report FrameData\[5\] {input output inout bidirect} report FrameData\[6\] {input output inout bidirect} report FrameData\[7\] {input output inout bidirect} report FrameData\[8\] {input output inout bidirect} report FrameData\[9\] {input output inout bidirect} report FrameData\[10\] {input output inout bidirect} report FrameData\[11\] {input output inout bidirect} report FrameData\[12\] {input output inout bidirect} report FrameData\[13\] {input output inout bidirect} report FrameData\[14\] {input output inout bidirect} report FrameData\[15\] {input output inout bidirect} report FrameData\[16\] {input output inout bidirect} report FrameData\[17\] {input output inout bidirect} report FrameData\[18\] {input output inout bidirect} report FrameData\[19\] {input output inout bidirect} report FrameData\[20\] {input output inout bidirect} report FrameData\[21\] {input output inout bidirect} report FrameData\[22\] {input output inout bidirect} report FrameData\[23\] {input output inout bidirect} report FrameData\[24\] {input output inout bidirect} report FrameData\[25\] {input output inout bidirect} report FrameData\[26\] {input output inout bidirect} report FrameData\[27\] {input output inout bidirect} report FrameData\[28\] {input output inout bidirect} report FrameData\[29\] {input output inout bidirect} report FrameData\[30\] {input output inout bidirect} report FrameData\[31\] {input output inout bidirect} report n_in\[0\] {input output inout bidirect} report n_in\[1\] {input output inout bidirect} report n_in\[2\] {input output inout bidirect} report n_in\[3\] {input output inout bidirect} report e_in\[0\] {input output inout bidirect} report e_in\[1\] {input output inout bidirect} report e_in\[2\] {input output inout bidirect} report e_in\[3\] {input output inout bidirect} report s_in\[0\] {input output inout bidirect} report s_in\[1\] {input output inout bidirect} report s_in\[2\] {input output inout bidirect} report s_in\[3\] {input output inout bidirect} report w_in\[0\] {input output inout bidirect} report w_in\[1\] {input output inout bidirect} report w_in\[2\] {input output inout bidirect} report w_in\[3\] {input output inout bidirect} report n_out\[0\] {input output inout bidirect} report n_out\[1\] {input output inout bidirect} report n_out\[2\] {input output inout bidirect} report n_out\[3\] {input output inout bidirect} report e_out\[0\] {input output inout bidirect} report e_out\[1\] {input output inout bidirect} report e_out\[2\] {input output inout bidirect} report e_out\[3\] {input output inout bidirect} report s_out\[0\] {input output inout bidirect} report s_out\[1\] {input output inout bidirect} report s_out\[2\] {input output inout bidirect} report s_out\[3\] {input output inout bidirect} report w_out\[0\] {input output inout bidirect} report w_out\[1\] {input output inout bidirect} report w_out\[2\] {input output inout bidirect} report w_out\[3\] {input output inout bidirect}] {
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
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[0\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[0\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[1\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[1\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[2\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[2\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[3\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[3\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[4\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[4\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[5\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[5\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[6\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[6\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[7\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[7\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[8\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[8\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[9\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[9\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[10\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[10\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[11\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[11\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[12\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[12\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[13\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[13\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[14\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[14\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[15\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[15\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[16\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[16\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[17\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[17\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[18\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[18\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[19\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[19\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[20\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[20\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[21\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[21\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[22\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[22\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[23\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[23\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[24\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[24\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[25\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[25\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[26\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[26\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[27\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[27\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[28\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[28\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[29\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[29\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[30\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[30\]]
set_input_delay -min -10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[31\]]
set_input_delay -max 10.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData\[31\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name n_in\[0\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name n_in\[0\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name n_in\[1\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name n_in\[1\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name n_in\[2\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name n_in\[2\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name n_in\[3\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name n_in\[3\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name e_in\[0\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name e_in\[0\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name e_in\[1\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name e_in\[1\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name e_in\[2\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name e_in\[2\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name e_in\[3\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name e_in\[3\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name s_in\[0\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name s_in\[0\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name s_in\[1\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name s_in\[1\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name s_in\[2\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name s_in\[2\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name s_in\[3\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name s_in\[3\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name w_in\[0\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name w_in\[0\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name w_in\[1\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name w_in\[1\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name w_in\[2\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name w_in\[2\]]
set_input_delay -min 0.0 -clock clk [dict get $klt_ports_by_name w_in\[3\]]
set_input_delay -max 0.0 -clock clk [dict get $klt_ports_by_name w_in\[3\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[5\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[5\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[6\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[6\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[7\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[7\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[8\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[8\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[9\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[9\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[10\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[10\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[11\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[11\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[12\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[12\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[13\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[13\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[14\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[14\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[15\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[15\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[16\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[16\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[17\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[17\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[18\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[18\]]
set_input_delay -min 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[19\]]
set_input_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe\[19\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name n_out\[0\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name n_out\[0\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name n_out\[1\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name n_out\[1\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name n_out\[2\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name n_out\[2\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name n_out\[3\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name n_out\[3\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name e_out\[0\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name e_out\[0\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name e_out\[1\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name e_out\[1\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name e_out\[2\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name e_out\[2\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name e_out\[3\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name e_out\[3\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name s_out\[0\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name s_out\[0\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name s_out\[1\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name s_out\[1\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name s_out\[2\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name s_out\[2\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name s_out\[3\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name s_out\[3\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name w_out\[0\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name w_out\[0\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name w_out\[1\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name w_out\[1\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name w_out\[2\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name w_out\[2\]]
set_output_delay -min 0.0 -clock clk [dict get $klt_ports_by_name w_out\[3\]]
set_output_delay -max 0.0 -clock clk [dict get $klt_ports_by_name w_out\[3\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[0\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[1\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[2\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[3\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[4\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[5\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[6\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[7\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[8\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[9\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[10\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[11\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[12\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[13\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[14\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[15\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[16\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[17\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[18\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[19\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[20\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[21\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[22\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[23\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[24\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[25\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[26\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[27\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[28\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[29\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[30\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameData_O\[31\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[0\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[1\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[2\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[3\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[4\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[5\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[6\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[7\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[8\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[9\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[10\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[11\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[12\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[13\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[14\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[15\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[16\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[17\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[18\]]
set_output_delay -max 0.0 -clock FrameStrobe\[0\] [dict get $klt_ports_by_name FrameStrobe_O\[19\]]
set klt_spef_nets [list {FrameData[0]} {FrameData[10]} {FrameData[11]} {FrameData[12]} {FrameData[13]} {FrameData[14]} {FrameData[15]} {FrameData[16]} {FrameData[17]} {FrameData[18]} {FrameData[19]} {FrameData[1]} {FrameData[20]} {FrameData[21]} {FrameData[22]} {FrameData[23]} {FrameData[24]} {FrameData[25]} {FrameData[26]} {FrameData[27]} {FrameData[28]} {FrameData[29]} {FrameData[2]} {FrameData[30]} {FrameData[31]} {FrameData[3]} {FrameData[4]} {FrameData[5]} {FrameData[6]} {FrameData[7]} {FrameData[8]} {FrameData[9]} {FrameStrobe[0]} {FrameStrobe[10]} {FrameStrobe[11]} {FrameStrobe[12]} {FrameStrobe[13]} {FrameStrobe[14]} {FrameStrobe[15]} {FrameStrobe[16]} {FrameStrobe[17]} {FrameStrobe[18]} {FrameStrobe[19]} {FrameStrobe[1]} {FrameStrobe[2]} {FrameStrobe[3]} {FrameStrobe[4]} {FrameStrobe[5]} {FrameStrobe[6]} {FrameStrobe[7]} {FrameStrobe[8]} {FrameStrobe[9]} {VDD} {VSS} {cfg[0]} {cfg[100]} {cfg[101]} {cfg[102]} {cfg[103]} {cfg[104]} {cfg[105]} {cfg[106]} {cfg[107]} {cfg[108]} {cfg[109]} {cfg[10]} {cfg[110]} {cfg[111]} {cfg[112]} {cfg[113]} {cfg[114]} {cfg[115]} {cfg[116]} {cfg[117]} {cfg[118]} {cfg[119]} {cfg[11]} {cfg[120]} {cfg[121]} {cfg[122]} {cfg[123]} {cfg[124]} {cfg[125]} {cfg[126]} {cfg[127]} {cfg[128]} {cfg[129]} {cfg[12]} {cfg[130]} {cfg[131]} {cfg[132]} {cfg[133]} {cfg[134]} {cfg[135]} {cfg[136]} {cfg[137]} {cfg[138]} {cfg[139]} {cfg[13]} {cfg[140]} {cfg[141]} {cfg[142]} {cfg[143]} {cfg[144]} {cfg[145]} {cfg[146]} {cfg[147]} {cfg[148]} {cfg[149]} {cfg[14]} {cfg[150]} {cfg[151]} {cfg[152]} {cfg[153]} {cfg[154]} {cfg[155]} {cfg[156]} {cfg[157]} {cfg[15]} {cfg[16]} {cfg[17]} {cfg[18]} {cfg[19]} {cfg[1]} {cfg[20]} {cfg[21]} {cfg[22]} {cfg[23]} {cfg[24]} {cfg[25]} {cfg[26]} {cfg[27]} {cfg[28]} {cfg[29]} {cfg[2]} {cfg[30]} {cfg[31]} {cfg[32]} {cfg[33]} {cfg[34]} {cfg[35]} {cfg[36]} {cfg[37]} {cfg[38]} {cfg[39]} {cfg[3]} {cfg[40]} {cfg[41]} {cfg[42]} {cfg[43]} {cfg[44]} {cfg[45]} {cfg[46]} {cfg[47]} {cfg[48]} {cfg[49]} {cfg[4]} {cfg[50]} {cfg[51]} {cfg[52]} {cfg[53]} {cfg[54]} {cfg[55]} {cfg[56]} {cfg[57]} {cfg[58]} {cfg[59]} {cfg[5]} {cfg[60]} {cfg[61]} {cfg[62]} {cfg[63]} {cfg[64]} {cfg[65]} {cfg[66]} {cfg[67]} {cfg[68]} {cfg[69]} {cfg[6]} {cfg[70]} {cfg[71]} {cfg[72]} {cfg[73]} {cfg[74]} {cfg[75]} {cfg[76]} {cfg[77]} {cfg[78]} {cfg[79]} {cfg[7]} {cfg[80]} {cfg[81]} {cfg[82]} {cfg[83]} {cfg[84]} {cfg[85]} {cfg[86]} {cfg[87]} {cfg[88]} {cfg[89]} {cfg[8]} {cfg[90]} {cfg[91]} {cfg[92]} {cfg[93]} {cfg[94]} {cfg[95]} {cfg[96]} {cfg[97]} {cfg[98]} {cfg[99]} {cfg[9]} {clk} {clknet_0_clk} {clknet_1_0__leaf_clk} {clknet_1_1__leaf_clk} {e_in[0]} {e_in[1]} {e_in[2]} {e_in[3]} {e_out[0]} {e_out[1]} {e_out[2]} {e_out[3]} {n_in[0]} {n_in[1]} {n_in[2]} {n_in[3]} {n_out[0]} {n_out[1]} {n_out[2]} {n_out[3]} {s_in[0]} {s_in[1]} {s_in[2]} {s_in[3]} {s_out[0]} {s_out[1]} {s_out[2]} {s_out[3]} {u_tile/bel_en[0]} {u_tile/bel_en[1]} {u_tile/bel_en[2]} {u_tile/bel_en[3]} {u_tile/bel_o[0]} {u_tile/bel_o[1]} {u_tile/bel_o[2]} {u_tile/bel_o[3]} {u_tile/bel_sr[0]} {u_tile/g_slice[0].u_slice/_00_} {u_tile/g_slice[0].u_slice/_01_} {u_tile/g_slice[0].u_slice/_02_} {u_tile/g_slice[0].u_slice/_03_} {u_tile/g_slice[0].u_slice/_04_} {u_tile/g_slice[0].u_slice/_05_} {u_tile/g_slice[0].u_slice/_06_} {u_tile/g_slice[0].u_slice/_07_} {u_tile/g_slice[0].u_slice/_08_} {u_tile/g_slice[0].u_slice/ff_q} {u_tile/g_slice[1].u_slice/_00_} {u_tile/g_slice[1].u_slice/_01_} {u_tile/g_slice[1].u_slice/_02_} {u_tile/g_slice[1].u_slice/_03_} {u_tile/g_slice[1].u_slice/_04_} {u_tile/g_slice[1].u_slice/_05_} {u_tile/g_slice[1].u_slice/_06_} {u_tile/g_slice[1].u_slice/_07_} {u_tile/g_slice[1].u_slice/_08_} {u_tile/g_slice[1].u_slice/ff_q} {u_tile/g_slice[2].u_slice/_00_} {u_tile/g_slice[2].u_slice/_01_} {u_tile/g_slice[2].u_slice/_02_} {u_tile/g_slice[2].u_slice/_03_} {u_tile/g_slice[2].u_slice/_04_} {u_tile/g_slice[2].u_slice/_05_} {u_tile/g_slice[2].u_slice/_06_} {u_tile/g_slice[2].u_slice/_07_} {u_tile/g_slice[2].u_slice/_08_} {u_tile/g_slice[2].u_slice/ff_q} {u_tile/g_slice[3].u_slice/_00_} {u_tile/g_slice[3].u_slice/_01_} {u_tile/g_slice[3].u_slice/_02_} {u_tile/g_slice[3].u_slice/_03_} {u_tile/g_slice[3].u_slice/_04_} {u_tile/g_slice[3].u_slice/_05_} {u_tile/g_slice[3].u_slice/_06_} {u_tile/g_slice[3].u_slice/_07_} {u_tile/g_slice[3].u_slice/_08_} {u_tile/g_slice[3].u_slice/ff_q} {u_tile/lut_in[0]} {u_tile/lut_in[10]} {u_tile/lut_in[11]} {u_tile/lut_in[12]} {u_tile/lut_in[13]} {u_tile/lut_in[14]} {u_tile/lut_in[15]} {u_tile/lut_in[1]} {u_tile/lut_in[2]} {u_tile/lut_in[3]} {u_tile/lut_in[4]} {u_tile/lut_in[5]} {u_tile/lut_in[6]} {u_tile/lut_in[7]} {u_tile/lut_in[8]} {u_tile/lut_in[9]} {u_tile/u_sm/_000_} {u_tile/u_sm/_002_} {u_tile/u_sm/_003_} {u_tile/u_sm/_005_} {u_tile/u_sm/_008_} {u_tile/u_sm/_009_} {u_tile/u_sm/_010_} {u_tile/u_sm/_011_} {u_tile/u_sm/_012_} {u_tile/u_sm/_013_} {u_tile/u_sm/_014_} {u_tile/u_sm/_015_} {u_tile/u_sm/_016_} {u_tile/u_sm/_017_} {u_tile/u_sm/_018_} {u_tile/u_sm/_019_} {u_tile/u_sm/_020_} {u_tile/u_sm/_021_} {u_tile/u_sm/_022_} {u_tile/u_sm/_023_} {u_tile/u_sm/_024_} {u_tile/u_sm/_025_} {u_tile/u_sm/_026_} {u_tile/u_sm/_027_} {u_tile/u_sm/_028_} {u_tile/u_sm/_029_} {u_tile/u_sm/_030_} {u_tile/u_sm/_031_} {u_tile/u_sm/_032_} {u_tile/u_sm/_033_} {u_tile/u_sm/_034_} {u_tile/u_sm/_035_} {u_tile/u_sm/_036_} {u_tile/u_sm/_037_} {u_tile/u_sm/_038_} {u_tile/u_sm/_039_} {u_tile/u_sm/_040_} {u_tile/u_sm/_041_} {u_tile/u_sm/_042_} {u_tile/u_sm/_043_} {u_tile/u_sm/_044_} {u_tile/u_sm/_045_} {u_tile/u_sm/_046_} {u_tile/u_sm/_047_} {u_tile/u_sm/_048_} {u_tile/u_sm/_049_} {u_tile/u_sm/_050_} {u_tile/u_sm/_051_} {u_tile/u_sm/_052_} {u_tile/u_sm/_053_} {u_tile/u_sm/_054_} {u_tile/u_sm/_055_} {u_tile/u_sm/_056_} {u_tile/u_sm/_057_} {u_tile/u_sm/_058_} {u_tile/u_sm/_059_} {u_tile/u_sm/_060_} {u_tile/u_sm/_061_} {u_tile/u_sm/_062_} {u_tile/u_sm/_063_} {u_tile/u_sm/_064_} {u_tile/u_sm/_065_} {u_tile/u_sm/_066_} {u_tile/u_sm/_067_} {u_tile/u_sm/_068_} {u_tile/u_sm/_069_} {u_tile/u_sm/_070_} {u_tile/u_sm/_071_} {u_tile/u_sm/_072_} {u_tile/u_sm/_073_} {u_tile/u_sm/_074_} {u_tile/u_sm/_075_} {u_tile/u_sm/_076_} {u_tile/u_sm/_077_} {u_tile/u_sm/_078_} {u_tile/u_sm/_079_} {u_tile/u_sm/_080_} {u_tile/u_sm/_081_} {u_tile/u_sm/_082_} {u_tile/u_sm/_083_} {u_tile/u_sm/_084_} {u_tile/u_sm/_085_} {u_tile/u_sm/_086_} {u_tile/u_sm/_087_} {u_tile/u_sm/_088_} {u_tile/u_sm/_089_} {u_tile/u_sm/_090_} {u_tile/u_sm/_091_} {u_tile/u_sm/_092_} {u_tile/u_sm/_093_} {u_tile/u_sm/_094_} {u_tile/u_sm/_095_} {u_tile/u_sm/_096_} {u_tile/u_sm/_097_} {u_tile/u_sm/_098_} {u_tile/u_sm/_099_} {u_tile/u_sm/net13} {u_tile/u_sm/net14} {u_tile/u_sm/net15} {u_tile/u_sm/net16} {u_tile/u_sm/net17} {u_tile/u_sm/net18} {u_tile/u_sm/net19} {u_tile/u_sm/net20} {w_in[0]} {w_in[1]} {w_in[2]} {w_in[3]} {w_out[0]} {w_out[1]} {w_out[2]} {w_out[3]}]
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
read_spef /home/ubuntu/GitHub/sg13g2-fpga/.loom/worktrees/issue-249/flow/build/tile-cfgmem/logic_tile_cfg_latch.spef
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
foreach klt_rp_name [list FrameData\[0\] FrameData\[1\] FrameData\[2\] FrameData\[3\] FrameData\[4\] FrameData\[5\] FrameData\[6\] FrameData\[7\] FrameData\[8\] FrameData\[9\] FrameData\[10\] FrameData\[11\] FrameData\[12\] FrameData\[13\] FrameData\[14\] FrameData\[15\] FrameData\[16\] FrameData\[17\] FrameData\[18\] FrameData\[19\] FrameData\[20\] FrameData\[21\] FrameData\[22\] FrameData\[23\] FrameData\[24\] FrameData\[25\] FrameData\[26\] FrameData\[27\] FrameData\[28\] FrameData\[29\] FrameData\[30\] FrameData\[31\] n_in\[0\] n_in\[1\] n_in\[2\] n_in\[3\] e_in\[0\] e_in\[1\] e_in\[2\] e_in\[3\] s_in\[0\] s_in\[1\] s_in\[2\] s_in\[3\] w_in\[0\] w_in\[1\] w_in\[2\] w_in\[3\] n_out\[0\] n_out\[1\] n_out\[2\] n_out\[3\] e_out\[0\] e_out\[1\] e_out\[2\] e_out\[3\] s_out\[0\] s_out\[1\] s_out\[2\] s_out\[3\] w_out\[0\] w_out\[1\] w_out\[2\] w_out\[3\]] {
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
