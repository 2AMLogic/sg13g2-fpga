# Fabric ERC reduction (issue #220): from a klt erc report (input) and the
# record's assemble.json ($asm[0]), the gate count, antenna verdicts, worst
# ratio, per-supply island results and the antenna coverage of every inter-tile
# link. A link is covered only if some gate's net label set carries BOTH of its
# port names (the driver's and the receiver's: the joined net) and every such
# gate was graded (pass or violate).
def labels: (.net // "") | if type == "array" then . else split(",") end;
def graded: .antenna_verdict == "pass" or .antenna_verdict == "violate";
def worst: [.levels[] | select(.antenna_ratio_max != null and .antenna_ratio != null)] | max_by(.antenna_ratio);
. as $erc
| [.gates[] | . + {labels: labels, worst: worst}] as $g
| {
    status, erc_status, gate_count, erc_finding_count,
    antenna_verdicts: (reduce $g[] as $x ({}; .[$x.antenna_verdict] += 1)),
    worst: ([$g[] | select(.worst != null)] | max_by(.worst.antenna_ratio)
            | {gate_id, net, layer: .worst.layer, antenna_ratio: .worst.antenna_ratio,
               antenna_ratio_max: .worst.antenna_ratio_max}),
    # per supply: each declared label's matched_islands and the findings naming
    # one of them. one_net: four labels, one island each, and no finding (a
    # missing declared short is a finding), so the four islands are one net and
    # the supply has 1 island; otherwise the count is left null, not guessed.
    supplies: ([("VDD", "VSS") as $s
      | [$erc.nets[] | select(.name | endswith("_" + $s))] as $n
      | [$erc.erc_findings[] | select([.net, .other_net] | any(. != null and (tostring | contains("_" + $s))))] as $f
      | (($n | length) == 4 and ($n | all(.matched_islands == 1)) and ($f | length) == 0) as $one
      | {key: $s, value: {labels: ($n | map({key: .name, value: .matched_islands}) | from_entries),
                          findings: ($f | map({rule, net, other_net})),
                          one_net: $one, islands: (if $one then 1 else null end)}}]
      | from_entries),
    links: [$asm[0].check.fabric_link_detail[] as $l
      | [$g[] | select(.labels | index($l.from) != null and index($l.to) != null)] as $m
      | {from: $l.from, to: $l.to, gates: ($m | length),
         verdicts: ($m | map(.antenna_verdict) | unique),
         worst_ratio: ([$m[].worst.antenna_ratio // empty] | max),
         covered: (($m | length) > 0 and ($m | all(graded)))}]
  }
| .links_covered = ([.links[] | select(.covered)] | length)
