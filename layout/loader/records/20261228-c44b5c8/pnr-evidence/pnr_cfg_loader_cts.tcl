read_db /home/ubuntu/GitHub/sg13g2-fpga/.loom/worktrees/issue-237/flow/build/loader/.klt/place-and-route/cfg_loader_place.odb
read_liberty /home/ubuntu/share/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lib/sg13g2_stdcell_typ_1p20V_25C.lib
set_dont_use {sg13g2_lgcp_1}
set_dont_use {sg13g2_sighold}
set_dont_use {sg13g2_slgcp_1}
set_dont_use {sg13g2_sdfbbp_1}
set_dont_use {sg13g2_dfrbp_2}
set_cmd_units -time ns -capacitance pF
set klt_root [get_ports -quiet clk]
if {[llength $klt_root] != 1 || ![string equal [get_full_name $klt_root] clk]} {
    error [format {cannot resolve clock port '%s'} clk]
}
create_clock -name clk -period 20.0 $klt_root
set_max_fanout 32.0 [current_design]
set klt_clock_port [get_ports clk]
set klt_non_clock_inputs [lsearch -inline -all -not -exact [all_inputs] $klt_clock_port]
set_input_delay 0.0 -clock clk $klt_non_clock_inputs
set_output_delay 0.0 -clock clk [all_outputs]
set_wire_rc -layer Metal2
estimate_parasitics -placement
set klt_cts_nets {}
foreach clk [all_clocks] {
    if {[llength [all_registers -clock $clk]] > 0} {
        set name [get_name $clk]
        if {$name in {}} {
            foreach pin [get_property $clk sources] {
                lappend klt_cts_nets [get_full_name [get_nets -of_objects $pin]]
            }
        } else {
            set term [[ord::get_db_block] findBTerm $name]
            lappend klt_cts_nets [[$term getNet] getName]
        }
    }
}
if {[llength $klt_cts_nets] > 0} {
clock_tree_synthesis -root_buf sg13g2_buf_16 -buf_list sg13g2_buf_16 -sink_clustering_enable -obstruction_aware
estimate_parasitics -placement
repair_timing -hold -hold_margin 0.1
} else {
puts "klt place-and-route: declared clocks have no sequential (registered) fanout -- skipping clock_tree_synthesis (see issue #1506)"
}
detailed_placement
write_def /home/ubuntu/GitHub/sg13g2-fpga/.loom/worktrees/issue-237/flow/build/loader/.klt/place-and-route/cfg_loader.cts.def
report_worst_slack_metric -setup
report_tns_metric -setup
report_worst_slack_metric -hold
report_design_area_metrics
report_fmax_metric
report_power_metric
report_clock_skew_metric -setup
set klt_roots [dict create]
foreach clk [all_clocks] {dict set klt_roots [get_name $clk] $clk}
foreach port [list clk] {
    set clk [dict get $klt_roots $port]
    set key [binary encode hex [encoding convertto utf-8 $port]]
    utl::metric_float clock__period_ns__$key [get_property $clk period]
    utl::metric_integer clock__registers__$key [llength [all_registers -clock $clk]]
}
utl::metric_integer timing__unclocked__registers [expr {[llength [all_registers]] - [llength [all_registers -clock [all_clocks]]]}]
puts "===KLT_SETUP_VIOLATIONS_BEGIN==="
report_check_types -max_delay -recovery -clock_gating_setup -violators -format end
puts "===KLT_SETUP_VIOLATIONS_END==="
puts "===KLT_HOLD_VIOLATIONS_BEGIN==="
report_check_types -min_delay -removal -clock_gating_hold -violators -format end
puts "===KLT_HOLD_VIOLATIONS_END==="
write_db /home/ubuntu/GitHub/sg13g2-fpga/.loom/worktrees/issue-237/flow/build/loader/.klt/place-and-route/cfg_loader_cts.odb
