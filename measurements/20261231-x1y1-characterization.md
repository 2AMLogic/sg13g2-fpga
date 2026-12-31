# X1Y1 tile characterization at 20 ns

The routed X1Y1 `logic_tile_routed` tile meets setup and hold at all three
1.2 V-class claim corners. The smallest setup margin is 17.6333 ns (slow)
and the smallest hold margin is 0.02489 ns (fast). Its die measures
102.315 × 102.315 µm, or 10,468.4 µm² rounded. This is the T1 item 8
digital characterization for one tile position. The December 25 report
records the earlier per-spec-row assessment and the separate fabric and
bench results. [December 25 characterization](20261225-characterization.md)

## Corner results

Both STA runs used the same routed DEF and extracted SPEF, a propagated
`clk` at 20.0 ns, and 0.0 ns input and output delays. All 365 design nets
were annotated at each corner. Die and core area are common to all six rows.

| Corner | Scope | Worst setup slack (ns) | Worst hold slack (ns) | Fmax estimate (MHz) | Estimated power (mW) |
|---|---|---:|---:|---:|---:|
| `slow_1p08V_125C` | Claim | 17.6333 | 0.05228 | 422.534 | 0.0642 |
| `typ_1p20V_25C` | Claim | 18.5151 | 0.03317 | 673.453 | 0.082 |
| `fast_1p32V_m40C` | Claim | 19.0307 | 0.02489 | 1031.65 | 0.1006 |
| `slow_1p35V_125C` | Information only | 18.4985 | 0.03488 | 666.006 | 0.1024 |
| `typ_1p50V_25C` | Information only | 19.0176 | 0.02423 | 1017.91 | 0.1302 |
| `fast_1p65V_m40C` | Information only | 19.324 | 0.01903 | 1479.3 | 0.1638 |

The columns reproduce `corners[].worst_slack_ns`, `worst_hold_slack_ns`,
`fmax_mhz` and `estimated_power_mw`. Every corner has zero setup and hold
violations. Fmax is OpenROAD's single-cycle clock estimate under the stated
constraints. The timing-period decision fixed 20 ns before analysis. Its
exclusion of Fmax from the timing target still applies. The estimates here
are unratified tool output for item 8. Power uses engine-default switching
activity at 20 ns. [Claim STA][sta] · [Information STA][info] ·
[Timing constraints](../layout/timing-period.md)

## Spec rows for X1Y1

| Spec row | X1Y1 result and evidence |
|---|---|
| Logic tile, routing architecture, bitstream | Four LUT4 slices with one flip-flop each, four tracks per edge and the FABulous configuration encoding. The earlier report identifies the single-tile functional, switch-matrix and bitstream benches and their limits. [Architectural evidence](20261225-characterization.md#architectural-rows-inherited-from-sky130-fpga) |
| 1. Library, voltage and corners | The table covers all six `sg13g2_stdcell` Liberty corners. Only the first three enter the timing claim. [Claim STA][sta] · [Information STA][info] |
| 2. Routing layers | All 359 signal nets routed. Global routing used Metal2 through Metal5 for signals. Detailed routing reported zero DRC violations. [Place-and-route][pnr] |
| 3. Area and aspect ratio | The square die occupies 10,468.4 µm². Core area is 8,491.39 µm² with 43.8462% utilization. [Place-and-route][pnr] · [Measured tile footprint](../spec/decisions/0007-measured-tile-area.md) |
| 4. Demonstration fabric size | A fabric-level row outside this single-tile measurement. [Fabric evidence in the earlier report](20261225-characterization.md#parameter-rows) |
| 5. Timing | Pass at 20 ns at each claim corner. Setup and hold come from STA. The earlier gate simulations used partial SDF annotation. [Claim STA][sta] · [SDF coverage](20261225-characterization.md#timing) |
| 6. Signoff | Tile DRC reported zero violations under the curated deck and listed seven unchecked rules. Gate-level LVS matched with abstracted standard cells. [DRC][drc] · [LVS][lvs] |

## Reproducing the route binding

One place-and-route invocation from the committed X1Y1 synthesis netlist and
pin plan (seed 1, one OpenROAD thread) reproduced **both** signed artifacts
byte for byte. Extraction from that pair reproduced the SPEF digest. Replaying
both STA requests reproduced the six rows above. The replay used klt 0.10.9,
KLayout 0.30.12, OpenROAD 26Q3-1510-g6cb3f2b704 and IHP-Open-PDK v0.3.0.
[Toolchain pins](../flow/toolchain.json) · [PDK pin](../flow/pdk.json)

| Artifact | SHA-256 | Independent reference |
|---|---|---|
| P&R input netlist | `0ce67b670de22ff545140ccc4de7a4513731b80f015b6f5efc09071c6a29429c` | [Original P&R input hash][pnr] |
| Output DEF | `2edf776d4adc98dde92b26fcd5ea426aeac8ea5e235e69b755460e599dabfcc7` | `provenance.input.content_hash` in [claim STA][sta] and [information STA][info] |
| Output GDS | `515463e48a3019b630c935b4c444280f5f9b4ea47b9ab9fac040d73c2d1a4c8b` | [Item 2 stream attestation](../manifests/item-2.attestation.json) and [extraction input][extract] |
| Extracted SPEF | `b5b99be755edf810495533150e65de93932fc8681ff9135fc4ddf6d0cf97cebf` | [Extraction output][extract] and `spef_content_hash` in both STA envelopes |

From a clean checkout, `layout/check-x1y1-route.sh` checks the committed
replay DEF and signed GDS against those envelopes with Bash, jq and sha256sum.
The DEF is in the [December 31 replay record][def]. Appending one newline to a
copy changes its SHA-256 to `97c8392fb9ab94812461c1aa57c96a8e39b14fa81ad311e00d27211ad1e50187`.
Passing that copy as the first argument exits 1 at the claim STA check.

To reproduce the two outputs together, run the following from the repository
root with the pinned klt, KLayout and OpenROAD on PATH and `PDK_ROOT` pointing
at the SG13G2 install. The temporary request directory starts empty.

```sh
set -eu
record=layout/records/20261224-83b43eb/x1y1
mkdir -p flow/build
build=$(mktemp -d "$PWD/flow/build/replay-x1y1.XXXXXXXX")
jq --arg n "$PWD/$record/logic_tile_routed_synth.v" '.netlist = $n' \
  layout/requests/positions/x1y1/place-and-route.json > "$build/request.json"
klt place-and-route "$build/request.json" --pdk ihp-sg13g2 --format json > "$build/result.json"
jq -e '.status == "ok" and .stage_reached == "route"' "$build/result.json"
layout/check-x1y1-route.sh "$(jq -er .def_path "$build/result.json")" \
  "$(jq -er .gds_path "$build/result.json")"
```

[sta]: ../layout/records/20261224-83b43eb/x1y1/sta.json
[info]: ../layout/records/20261224-83b43eb/x1y1/sta-info.json
[pnr]: ../layout/records/20261224-83b43eb/x1y1/place-and-route.json
[extract]: ../layout/records/20261224-83b43eb/x1y1/extract-parasitics.json
[drc]: ../layout/records/20261224-83b43eb/x1y1/drc.json
[lvs]: ../layout/records/20261224-83b43eb/x1y1/lvs.json
[def]: ../layout/records/20261231-b5bccb6/x1y1/logic_tile_routed.def
