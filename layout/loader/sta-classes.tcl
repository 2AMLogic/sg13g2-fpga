# Appended by layout/loader/sta-classes.py to the OpenSTA script `klt sta`
# generated for one corner (same DEF, SPEF, clock and I/O delays): one row per
# path class, with coverage against the structural fan-out of its startpoints.
set klt237_ck [all_registers -clock_pins]
set klt237_async [all_registers -async_pins]
# `-data_pins` also returns the asynchronous pins here; keep the D pins.
set klt237_d {}
set klt237_async_names {}
foreach p $klt237_async {dict set klt237_async_names [get_full_name $p] 1}
foreach p [all_registers -data_pins] {
    if {![dict exists $klt237_async_names [get_full_name $p]]} {lappend klt237_d $p}
}
set klt237_q [all_registers -output_pins]
set klt237_data [get_ports {word[*] word_valid}]
set klt237_rst [get_ports rst_n]
set klt237_out [all_outputs]

proc klt237_names {objs} {
    set names {}
    foreach o $objs {dict set names [get_full_name $o] 1}
    return $names
}

# name, max|min, startpoints, endpoint pins, fan-out roots (the startpoints,
# or the Q pins for paths a register launches from its clock pin)
proc klt237_class {name delay from to roots} {
    set want [klt237_names $to]
    set reach {}
    foreach pin [get_fanout -from $roots -flat -endpoints_only] {
        set n [get_full_name $pin]
        if {[dict exists $want $n]} {dict set reach $n 1}
    }
    set seen {}
    set bad 0
    set worst {}
    foreach pe [find_timing_paths -path_delay $delay -from $from -to $to \
                    -endpoint_path_count 1 -group_path_count 100000 -sort_by_slack] {
        set end [get_full_name [get_property $pe endpoint]]
        set slack [$pe slack]
        set start [get_full_name [get_property $pe startpoint]]
        set row "[$pe check_role]\t$start\t$end\t$slack"
        if {[dict exists $seen $end]} {continue}
        dict set seen $end 1
        if {$worst eq {} || $slack < [lindex $worst 0]} {set worst [list $slack $row]}
        if {$slack < 0} {
            incr bad
            puts "KLT237_VIOLATION\t$name\t$row"
        }
    }
    set missing 0
    dict for {n _} $reach {
        if {![dict exists $seen $n]} {
            incr missing
            puts "KLT237_MISSING\t$name\t$n"
        }
    }
    puts "KLT237_CLASS\t$name\t[dict size $want]\t[dict size $reach]\t[dict size $seen]\t$missing\t$bad\t[lindex $worst 1]"
}

klt237_class register_to_register_hold  min $klt237_ck $klt237_d $klt237_q
klt237_class register_to_register_setup max $klt237_ck $klt237_d $klt237_q
klt237_class data_input_hold            min $klt237_data $klt237_d $klt237_data
klt237_class data_input_setup           max $klt237_data $klt237_d $klt237_data
klt237_class reset_removal              min $klt237_rst $klt237_async $klt237_rst
klt237_class reset_recovery             max $klt237_rst $klt237_async $klt237_rst
klt237_class output_hold                min $klt237_ck $klt237_out $klt237_q
klt237_class output_setup               max $klt237_ck $klt237_out $klt237_q
puts "KLT237_DONE"
