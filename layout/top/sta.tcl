# Run by timing.py: PHASE=inspect dumps every net's pins of the joined netlist;
# PHASE=measure reads the composed SPEF and reports, at each end pin listed in
# $::env(ENDS), the latest and earliest arrival from a loader register clock.
read_liberty $::env(LIBERTY)
read_lef $::env(TECH_LEF)
read_lef $::env(CELL_LEF)
read_verilog $::env(NETLIST)
link_design demo_2x2
set_cmd_units -time ns -capacitance pF
if {$::env(PHASE) eq "inspect"} {
    foreach n [get_nets *] {
        set it [$n connected_pin_iterator]
        while {[$it has_next]} {
            set p [$it next]
            puts [join [list PIN [get_full_name $n] [get_full_name $p] \
                            [$p is_top_level_port] [get_property $p direction]] "\t"]
        }
        $it finish
    }
    puts "TIMING RUN COMPLETE"
    exit
}
create_clock -name clk -period $::env(PERIOD) [get_ports clk]
set_propagated_clock [get_clocks clk]
puts "ANNOTATION"
read_spef $::env(SPEF)
report_parasitic_annotation -report_unannotated

set f [open $::env(ENDS)]
set ends [split [string trim [read $f]] "\n"]
close $f
set pins {}
foreach row $ends {lappend pins [get_pins [lindex [split $row "\t"] 1]]}
set launch [all_registers -clock_pins]
# cfg is static while the fabric runs and has no capturing element: the bound is
# one loader period after the launching edge (setup) and that edge (hold).
set_max_delay $::env(PERIOD) -from $launch -to $pins
set_min_delay 0 -from $launch -to $pins
# One path in full, so the record shows what an arrival includes.
puts "EXAMPLE_PATH_BEGIN"
report_checks -to [lindex $pins 0] -path_delay max -format full_clock_expanded -digits 4
puts "EXAMPLE_PATH_END"
foreach row $ends pin $pins {
    set net [lindex [split $row "\t"] 0]
    foreach side {max min} {
        set paths [find_timing_paths -to $pin -path_delay $side -sort_by_slack -group_path_count 1]
        if {![llength $paths]} {
            puts [join [list PATH $net [get_full_name $pin] $side none] "\t"]
            continue
        }
        set pe [lindex $paths 0]
        set points [get_property $pe points]
        set start [get_full_name [[lindex $points 0] pin]]
        set arrival [expr {[[lindex $points end] arrival] * 1e9}]
        puts [join [list PATH $net [get_full_name $pin] $side $arrival [expr {[$pe slack] * 1e9}] $start] "\t"]
    }
}
puts "TIMING RUN COMPLETE"
exit
