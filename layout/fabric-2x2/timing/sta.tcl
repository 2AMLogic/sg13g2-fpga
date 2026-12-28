# Run by run.py, once to correlate pins and resolve constant propagation, then
# again on the same linked netlist with the extracted wires and timing views.
proc one {objects pattern} {
    if {[llength $objects] != 1} {error "expected one object for $pattern, got [llength $objects]"}
    return [lindex $objects 0]
}
proc net {name} {one [get_nets -quiet $name] $name}
proc port {name} {one [get_ports -quiet $name] $name}
proc driver {name} {
    one [get_pins -of_objects [net $name] -filter "direction == output"] $name
}

proc configure {} {
    global forces loops mode
    set f [open $::env(CFG_FILE)]
    set hex [string trim [read $f]]
    close $f
    if {![regexp {^[[:xdigit:]]{158}$} $hex]} {error "expected 632 known configuration bits"}
    set bits [expr 0x$hex]
    foreach tile {x1y1 x2y1 x1y2 x2y2} {
        for {set i 0} {$i < 158} {incr i} {
            set_case_analysis [expr {$bits & 1}] [port [format {%s_cfg[%d]} $tile $i]]
            set bits [expr {$bits >> 1}]
        }
        set_case_analysis 0 [port ${tile}_clk]
    }

    foreach {pin_name value} $forces {
        set pin [one [get_pins $pin_name] $pin_name]
        if {$value eq "0"} {
            set_case_analysis 0 $pin
        } else {
            set n [one [get_nets -of_objects $pin] $pin_name]
            make_port $value input
            if {![disconnect_pin $n $pin] || ![connect_pin $n [port $value]]} {
                error "cannot apply the harness stimulus at $pin_name"
            }
        }
    }
    if {$mode eq "joined"} {
        foreach {receiver source} $loops {
            foreach pin [get_pins -of_objects [net $receiver]] {
                if {![disconnect_pin [net $receiver] $pin] || ![connect_pin [net $source] $pin]} {
                    error "cannot attach [get_full_name $pin] to $source"
                }
            }
        }
    }
}

proc inspect {} {
    global mode
    foreach n [get_nets *] {
        set it [$n connected_pin_iterator]
        while {[$it has_next]} {
            set p [$it next]
            puts [join [list PIN [get_full_name $n] [get_full_name $p] \
                            [$p is_top_level_port] [get_property $p direction]] "\t"]
        }
        $it finish
    }
    if {$mode eq "tile"} {return}

    # Ask the engine to propagate the case values before inspecting the edges.
    sta::pin_sim_logic_value [sta::get_port_pin [port x1y1_clk]]
    foreach cell [get_cells *u_sm__*] {
        set edges [concat {*}[get_timing_edges -of_objects $cell]]
        set pins [dict create]
        foreach edge $edges {
            set input [get_name [$edge from_pin]]
            dict lappend pins $input [$edge is_disabled_constant]
        }
        set cut {}
        dict for {input disabled} $pins {
            # All Liberty timing groups from this input must be case-disabled.
            if {0 ni $disabled} {lappend cut $input}
        }
        if {[llength $cut]} {
            puts [join [list CUT [get_full_name $cell] [get_property $cell ref_name] \
                        [join [lsort $cut] ,]] "\t"]
        }
    }
}

proc check_path {source target side from to} {
    set filters {}
    if {[llength $from]} {lappend filters -from $from}
    if {[llength $to]} {lappend filters -to $to}
    foreach pe [find_timing_paths {*}$filters -path_delay $side -sort_by_slack -group_path_count 1] {
        set fields [list PATH $source $target $side [expr {[$pe slack] * 1e9}]]
        foreach pt [get_property $pe points] {
            set pin [$pt pin]
            lappend fields "[get_full_name $pin],[$pt edge],[expr {[$pt arrival] * 1e9}]"
        }
        puts [join $fields "\t"]
    }
}

proc measure {} {
    global mode stages loops period
    puts ANNOTATION
    read_spef design.spef
    report_parasitic_annotation -report_unannotated
    if {$mode eq "tile"} {
        create_clock -name clk -period $period [port clk]
        set_propagated_clock [get_clocks clk]
        set_input_delay 0 -clock clk [lsearch -inline -all -not -exact [all_inputs] [port clk]]
        set_output_delay 0 -clock clk [all_outputs]
        check_setup -loops -unconstrained_endpoints -no_clock
        foreach side {max min} {check_path all all $side {} {}}
        return
    }

    create_clock -name budget -period $period
    set sources [dict create stimulus [get_ports stimulus*]]
    set targets [dict create]
    dict for {stage n} $stages {
        set p [driver $n]
        dict set targets $stage $p
        if {$mode eq "core"} {dict set sources $stage $p}
    }
    if {$mode eq "core"} {
        dict set targets turn [driver {x2y2_n_out[0]}]
        dict set sources turn [dict get $targets turn]
        foreach {receiver source} $loops {
            dict set sources $receiver [port $receiver]
            dict set targets $source [port $source]
        }
    }
    set_input_delay 0 -clock budget [get_ports stimulus*]
    if {$mode eq "core"} {
        foreach receiver [dict keys $loops] {set_input_delay 0 -clock budget [port $receiver]}
    }
    dict for {name p} $targets {set_output_delay 0 -clock budget $p}
    check_setup -verbose -loops -unconstrained_endpoints -no_clock
    if {$mode eq "joined"} {
        foreach pin [get_ports stimulus*] {
            dict for {stage target} $targets {
                foreach side {min max} {
                    if {![llength [find_timing_paths -from $pin -to $target -path_delay $side]]} {
                        error "[get_full_name $pin] cannot reach $stage ($side)"
                    }
                }
            }
        }
        puts "Verified min and max paths from all four stimulus pins to all six BEL outputs."
    }
    dict for {source from} $sources {
        # An internal launch gives the segment its own 20/0 ns IO budget.
        # The graph delay calculator still uses the physical driver slew.
        set internal [expr {[dict exists $stages $source] || $source eq "turn"}]
        if {$internal} {set_input_delay 0 -clock budget $from}
        dict for {target to} $targets {
            if {$source eq $target} {continue}
            foreach side {max min} {check_path $source $target $side $from $to}
        }
        if {$internal} {unset_input_delay -clock budget $from}
    }
}

proc run {} {
    global mode
    # Variables are shared with configure/measure via a generated Tcl list.
    uplevel #0 {source harness.tcl}
    read_liberty $::env(LIBERTY)
    read_verilog $::env(NETLIST)
    if {![link_design $::env(TOP)]} {error "could not link $::env(TOP)"}
    set_cmd_units -time ns -capacitance pF
    if {$::env(PHASE) eq "measure" && $mode ne "tile"} {source views.tcl}
    if {$mode ne "tile"} {configure}
    if {$::env(PHASE) eq "inspect"} {inspect} else {measure}
}
if {[catch run msg opts]} {
    puts stderr [dict get $opts -errorinfo]
    exit 1
}
puts "TIMING RUN COMPLETE"
