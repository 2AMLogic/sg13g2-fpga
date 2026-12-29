# jq -es --arg control NAME -f check-control.jq ENVELOPE
# Slurp so that empty output (or more than one response) fails the check.
length == 1 and (.[0] |
  if $control == "drc" then
    .status == "violations" and any(.violations[]; .rule == "metal3.width.1")
  elif $control == "lvs" then
    .status == "mismatch" and
    ([.mismatches[] | select(.category == "topology" and .severity == "error") | .instance.reference] |
     sort == ["X2Y1_U_STORE__000_", "X2Y1_U_STORE__001_"])
  elif $control == "supply" then
    .status == "violations" and .erc_status == "violations" and
    ([.erc_findings[] | select(.rule == "erc.expected_short_missing" and .net == "x1y1_VDD") | .other_net] |
     sort == ["x2y1_VDD", "x2y2_VDD"])
  elif $control == "lanes" then
    .status == "mismatch" and .latches == 632 and (.mismatches | length == 32) and
    all(.mismatches[]; .pin == "D" and
      (.q[2:4] as $row | [.layout, .reference] | sort ==
       ["x1" + $row + "_FrameData[0]", "x1" + $row + "_FrameData[1]"]))
  else error("unknown control: " + $control)
  end)
