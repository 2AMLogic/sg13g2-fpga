# The supply check on a severed power grid (issue #238)

Append-only. Corrections go in a new record, not an edit to this one. It
closes the finding of
[`20261228-loader-layout.md`](20261228-loader-layout.md) ("A finding about the
check itself"): the tile and loader supply checks read `clean` after a full
cut through the power grid, because each supply carries one pin label and
`erc.unconnected_net` counts *labelled* islands. No layout, pin plan or
tool pin changed; only the ERC spec and the control runner did.

## Result

**With `VDD` and `VSS` owning the two strap layers, `klt erc` reports the
severed grid on every tile position and on the loader, with no label added,
and stays clean on every uncut stream.**

| Item | X1Y1 tile | Configuration loader |
|---|---|---|
| Uncut stream | exit 0, `erc_status: clean`, 0 findings; `VDD` and `VSS` 1 matched island, **0 unlabelled islands** on `TopMetal1` + `TopMetal2` | the same |
| `klt erc --check` on the uncut envelope | exit 0 (layout, spec and deck hashes match) | the same |
| Line cut, the stream's own labels (x = 21.02 µm) | **exit 3, `violations`**: `erc.unlabelled_conductor` on `VDD` and on `VSS`, 2 unlabelled islands each (360.525 µm²), west of the cut | **exit 3, `violations`**: the same rule on both supplies, 2 islands each (4781.04 µm²), west of the cut (x = 134.42 µm) |
| The same cut, each supply also labelled at the west end | exit 3, `violations`: `erc.unconnected_net` on `VDD` and on `VSS`, 2 labelled islands each; unlabelled islands 0 | the same |
| One TopMetal1 `VDD` strap removed | exit 0, `clean` | exit 0, `clean` |
| Antenna (unchanged from the cited records) | `pass` on 629/629 gates, worst 69.48 (`gate547`) | `pass` on 10,311/10,311 gates, worst 199.36 (`gate2588`) |

The other three tile positions of `20261224-83b43eb` (`x2y1`, `x1y2`, `x2y2`)
read the same on every row: uncut clean with 0 unlabelled islands, the cut at
x = 21.02 µm reported as `erc.unlabelled_conductor` on both supplies (2
islands each, 360.525 µm²), the west-labelled cut as `erc.unconnected_net`,
the removed strap clean (`layout/records/20261228-fb0eefa/<pos>/`).

## What changed

**The spec.** `layout/requests/erc-spec.json` and
`layout/loader/requests/erc-spec.json` (byte-identical before and after) now
declare `roles: ["TopMetal1", "TopMetal2"]` on `VDD` and on `VSS`: the
caller's assertion that every conductor drawn on those two layers belongs to
one of the two supplies. That is what `klt erc` needs to measure the
remainder it could not see before — conductor reachable from *no* label —
and since klayout-tools#2524 a non-empty remainder is a finding,
`erc.unlabelled_conductor`, that fails the run (exit 3). Both supplies own
both layers because both draw straps on both; an unlabelled island on a
layer several nets claim is reported under each claimant, since without a
label it cannot be attributed to one of them. So the cut reads as one
finding per supply, each naming both stranded halves.

**Why not `Metal1`.** The followpin rails are supply conductors too, but
Metal1 also carries every signal net of the placed cells and their routing.
Declaring `Metal1` as an owned role on the uncut X1Y1 stream reports 803
unlabelled islands per supply; with `unlabelled_allow_device_connected` set
(the nets that drive a gate are excused, 629) 174 remain floating — signal
nets that end on a pin and drive no gate. Metal1 is therefore not a role
either supply owns outright, and a rail is covered through the straps it
reaches, not on its own (below). To reproduce, on the committed stream with
the pinned klt:

```sh
jq '.nets |= map(.roles = ["Metal1", "TopMetal1", "TopMetal2"])' layout/requests/erc-spec.json > /tmp/m1.json
$KLT erc layout/records/20261224-83b43eb/x1y1/logic_tile_routed.gds /tmp/m1.json \
  --top logic_tile_routed --deck sg13g2 --pdk ihp-sg13g2 --format json | jq '.nets[] | {name, unlabelled_islands}'
# 803 each; add `| .nets |= map(.unlabelled_allow_device_connected = true)` to the jq
# and read unlabelled_islands minus unlabelled_allowed_islands for the 174 that remain
```

**The runner.** `layout/loader/erc-control.sh` (the loader-only control
runner of #234) is `layout/erc-control.sh` for either design: it takes the
stream, the top, the spec and a new output directory, writes the uncut
envelope with its `--check` pass, then the three controls, and binds them in
`supply-check.json` (stream and spec hashes, tool versions, each exit code,
finding and per-net island count, what each copy had removed). It exits
non-zero and writes `verdict: fail` when the uncut stream is not clean, when
either cut copy is not reported, or when the removed strap is not bridged. On
the pre-#238 spec, with no `roles`, the same script fails on the tile: the
cut copy reads `clean` with `unlabelled_islands: null` (not measured).

## Inputs

| Item | Value |
|---|---|
| Tile record | `layout/records/20261228-fb0eefa/{x1y1,x2y1,x1y2,x2y2}/`, written by `layout/erc-control.sh` at revision `fb0eefa`: `erc.json`, `erc.rc`, `erc.check.{txt,rc}`, `supply-check.json`, `control/` |
| Tile streams | `layout/records/20261224-83b43eb/<pos>/logic_tile_routed.gds`, the committed streams the tile's DRC, LVS and STA envelopes were made on: x1y1 `515463e48a30…`, x2y1 `c6299871e414…`, x1y2 `1db4342db63c…`, x2y2 `b7a1d4420677…` |
| Loader record | `layout/loader/records/20261228-fb0eefa/`, the same files |
| Loader stream | `layout/loader/records/20261228-8e42088/cfg_loader.gds`, sha256 `78a20858ff97…`, the stream of the #234 record |
| Spec | `layout/requests/erc-spec.json` and `layout/loader/requests/erc-spec.json`, both sha256 `7ba8a21a92a8…`, the streams' own flows' spec (`flow/klt-flow.sh` passes it by repo-relative path) |
| Tool | klt `0.10.9` (`af4268097dde…`, the `signoff.yml` pin), KLayout `0.30.12`, deck `sg13g2` (`bcfa8067d9f7…`), built-in `ihp-sg13g2` antenna table (`Ant_b`, 200.0) |

The X1Y1 `erc.json` differs from `20261224-83b43eb/x1y1/erc.json` only in
`nets[].roles`, the four `nets[].unlabelled_*` values (`0` for `null`) and
`provenance.spec.content_hash`: same input hash, same antenna tables, same
coverage. The signoff manifest cites it for item 11 (below).

## The controls (`control/`)

`layout/loader/erc-negative-control.py` writes each copy (scratch; the
sha256 of every copy is in `control/streams.sha256`), and the same `klt erc`
command runs on it.

| Control | What was removed | X1Y1 tile | Loader |
|---|---|---|---|
| cut, x = 21.02 / 134.42 µm | within a 1 µm strip between two TopMetal1 straps: the strip's part of every Metal1 rail (and of the cell supply pins and PDN pads on them) and of every TopMetal2 strap crossing. No label added | 50 Metal1 pieces (15.05 µm²), 6 TopMetal2 pieces (6.6 µm²) over 25 rails and 6 straps; copy `421ea534be8b…` | 141 Metal1 pieces (43.19 µm²), 16 TopMetal2 pieces (17.6 µm²) over 70 rails and 16 straps; copy `f80e974a84a0…` |
| cut, west-labelled | as above, and first a `VDD` and a `VSS` label on each supply's straps at the west end | 3 labels on `134/25`; copy `87f9b0786057…` | 8 labels; copy `f498bf0995fe…` |
| one strap, `VDD` | the K-th `VDD` TopMetal1 strap from the west with its via cuts | K = 0 (the tile's only `VDD` strap), x = 24.12 µm, 225.09 µm², 1 TopVia2 and 24 TopVia1 cuts; copy `0da1956a9624…` | K = 1, x = 99.72 µm, 606.01 µm², 4 TopVia2 and 70 TopVia1 cuts; copy `5923c33d15b3…` |

- **The cut with the stream's own labels is reported** on both designs:
  `erc.unlabelled_conductor` on `VDD` and on `VSS`, exit 3. The labels sit
  east of the cut on both designs, so the stranded side is the west one; the
  finding does not depend on that, since it asks what no label reaches, not
  which side the label is on. On the tile the two stranded islands are the
  west `VSS` half — its TopMetal1 strap at x = 17.92 µm, the only strap west
  of the line, with the west pieces of its TopMetal2 straps (3 shapes over
  x 0–20.52 µm and the full height) — and the west piece of the `VDD`
  TopMetal2 strap at y = 27.36 µm (one shape, y 26.26–28.46 µm), which
  reaches no `VDD` strap west of the cut. On the loader both stranded halves
  carry TopMetal1 straps (6 shapes each, x 0–133.92 µm). The 360.525 µm²
  (tile) and 4781.04 µm² (loader) per supply are the unlabelled area summed
  per owned role over both stranded halves.
- **The west-labelled cut moves the same defect to the labelled count**: with
  both halves named, `erc.unconnected_net` reports 2 islands per supply and
  the unlabelled remainder is 0. The two rules cover the two cases — a
  severed grid whose orphan carries no name, and one whose halves both do —
  and the controls show each rule firing on its own case.
- **One removed strap is still hidden** by the mesh on both designs: the
  rails and the remaining straps keep every piece reachable. That is the
  redundancy case, not a severed grid, and a connectivity check has nothing
  to report on it (below).

## Signoff

`manifests/sg13g2-fpga.json` cites `layout/records/20261228-fb0eefa/x1y1/erc.json`
for item 11 (with the record's own `lvs.json` and `place-and-route.json`, as
before). Its `provenance.input.content_hash` is `sha256:515463e4…`, the hash
of the same routed X1Y1 stream that items 2, 3, 4, 5, 7 and the other two
parts of item 11 rest on; `spec` is the committed repo-relative path. The
regenerated `manifests/sg13g2-fpga.signoff.json` (pinned grader, klt 0.10.9)
grades item 11 `met` as before, and its `power_delivery` block now carries
`supply_unlabelled_islands: {"VDD": 0, "VSS": 0}` where it read `{}` (roles
declared, measured, none); nothing else in the report changed.

## What this record does NOT establish

- **Connectivity, not delivery.** A supply with one labelled island and no
  unlabelled conductor on its owned roles is one connected conductor. That
  says nothing about IR drop, electromigration or current density on any
  strap, rail or via stack (`klt power` was not run), nor about the
  physical signoff of the grid, which is the DRC deck's business and is
  graded by item 3 within its disclosed coverage.
- **A bridged missing strap is invisible, by construction.** Removing one
  strap leaves every piece reachable from a label, so neither rule fires.
  Whether a grid missing a strap still carries its current is an IR/EM
  question, not a connectivity one.
- **The owned roles are the two strap layers.** A Metal1 rail piece orphaned
  from every strap with no TopMetal1 or TopMetal2 geometry of its own is
  not on an owned role and is not reported. The cut control removes the
  rails together with the TopMetal2 straps, which is what strands the
  TopMetal1 straps and the strap pieces the finding names.
- **Unchanged disclosures.** The n-well tap remains disclosed as
  unexpressible (`ties_disclosed`), the label layers `8/25`, `10/25`,
  `30/25` and `126/25` remain drawn but undeclared, and the antenna margin
  on the loader remains 0.32 % as recorded in
  [`20261228-loader-layout.md`](20261228-loader-layout.md).
- **The fabric spec is not changed.** `layout/fabric-2x2/requests/erc-spec.json`
  declares no roles; each fabric copy carries its own prefixed supply label,
  which is how its split was seen before (#220).

## Commands

Against the pinned toolchain, from the repo root, at revision `fb0eefa`
with a fresh record directory per run:

```sh
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt"
export KLT
REC="layout/records/$(date -u +%Y%m%d)-$(git rev-parse --short HEAD)"
for pos in x1y1 x2y1 x1y2 x2y2; do
  layout/erc-control.sh "layout/records/20261224-83b43eb/$pos/logic_tile_routed.gds" \
    logic_tile_routed layout/requests/erc-spec.json "$REC/$pos" --strap-index 0
done
layout/erc-control.sh layout/loader/records/20261228-8e42088/cfg_loader.gds \
  cfg_loader layout/loader/requests/erc-spec.json "layout/loader/records/${REC#layout/records/}"
```
