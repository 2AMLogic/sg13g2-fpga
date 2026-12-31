# Work Log

Chronological record of merged PRs and closed issues, newest first. Maintained by the Guide role.

## Archives

- [2026-10](work_log/WORK_LOG_2026-10.md)

## Entries

### 2026-12-31

- **PR #268**: fix: bind X1Y1 timing and characterization to the signed route
- **Issue #266** (closed): Bind X1Y1 timing to its routed DEF and complete the tile characterization
- **PR #264**: Measure 2x2 fabric workload power from simulated switching activity
- **Issue #262** (closed): Measure workload power of the 2x2 fabric from simulated switching activity on the G3 cross-tile design
- **PR #261**: Validate the pinned Python KLayout binding across layout runners
- **Issue #257** (closed): Reuse the pinned Python KLayout gate across layout runners
- **PR #259**: refactor: reuse the tile pin plan in the loader
- **Issue #252** (closed): Reuse the tile pin plan’s supply recipe and bus dimensions in the loader

### 2026-12-30

- **PR #256**: Give the loader bench its own synthesis scratch and reuse the committed request
- **Issue #243** (closed): Isolate functional loader synthesis scratch and reuse the committed synthesis request
- **PR #253**: Assemble an experimental 2x2 fabric from the latch-configured tile (#248)
- **Issue #248** (closed): Assemble a 2x2 fabric from the tile that stores its own configuration

### 2026-12-29

- **PR #255**: Timing constraints and three-corner report for the latch-based trial tile
- **Issue #249** (closed): Add timing constraints and a timing report for the latch-based tile
- **PR #254**: layout: join the configuration loader to the 2x2 fabric in one checked layout (issue #250)
- **PR #247**: layout: loader record from one uninterrupted ECO run, klt erc clean (issue #237)
- **PR #246**: layout: loader with klt erc clean after a post-route ECO
- **Issue #237** (closed): Fix the hold failures on the loader inputs and prove register hold with extracted wires

### 2026-12-28

- **PR #245**: layout: close loader input and reset timing under a stated source model (ERC antenna still open)
- **PR #244**: study: configuration storage inside the LOGIC4 tile (latch and flip-flop), with the latch tile laid out
- **PR #242**: layout: make the supply check detect a severed power grid on the tile and the loader (issue #238)
- **PR #241**: feat(spec): record and verify the measured LOGIC4 tile footprint
- **PR #236**: Lay out the configuration loader as one macro and check it (issue #234)
- **PR #235**: feat: measure configured fabric timing across tile boundaries
- **Issue #239** (closed): Measure the size of configuration storage placed inside the tile, compared with the external loader
- **Issue #238** (closed): Make the supply check on the tile and the loader detect a severed power grid
- **Issue #240** (closed): Write the decision record that fixes the measured tile area and shape (spec row 3)
- **Issue #234** (closed): Lay out the configuration loader and check it
- **Issue #233** (closed): Time the assembled 2x2 fabric across tile boundaries
- **PR #231**: Load a FABulous frame stream into the assembled 2x2 fabric through cfg_loader (#229)
- **Issue #229** (closed): Load a real bitstream into the assembled 2x2 fabric through configuration frames

### 2026-12-25

- **PR #227**: Run klt erc on the assembled 2x2 fabric, covering antenna on the inter-tile nets
- **PR #226**: measurements: new characterization report on the 20261224 records; re-cite items 1, 8 and 9
- **PR #223**: refactor(flow): derive the klt tag in the engine gate hint from toolchain.json
- **Issue #220** (closed): Run klt erc on the assembled 2x2 fabric, covering antenna on the inter-tile nets
- **Issue #218** (closed): Write a new characterization report on the 20261224 records and re-cite items 1, 8 and 9
- **Issue #222** (closed): Derive the klayout-tools tag in the engine gate's recovery hint from flow/toolchain.json
- **PR #224**: verification: run the cross-tile configuration test on the assembled 2x2 fabric netlist
- **Issue #219** (closed): Run the cross-tile configuration test on the assembled 2x2 fabric netlist

### 2026-12-24

- **PR #216**: feat(signoff): re-cite the manifest on the position-specific X1Y1 tile (#215)
- **PR #209**: feat(layout): draw the tile PDN to the die boundary and abut the 2×2 fabric with no stitch (klt v0.10.9)
- **Issue #215** (closed): Signoff report cites stale and unverifiable DRC/LVS evidence; repoint the manifest at current records
- **Issue #190** (closed): Extend standalone routed tile VDD/VSS to shared die edges for direct 2×2 abutment
- **PR #212**: fix(verification): bound librelane below 3.1 so the cold start imports FABulous 2.2.0
- **Issue #210** (closed): verification cold start: FABulous 2.2.0 no longer imports since librelane 3.1.0 (2026-12-23); the benches job fails at setup
- **Issue #213** (closed): Consider an exact librelane pin instead of the `<3.1` range for cold-start reproducibility

### 2026-12-21

- **PR #205**: feat(flow): pin klt v0.10.0, pass --pdk to ERC, re-record the tile
- **Issue #79** (closed): Re-run the tile flow on klt v0.10.0 and measure the five upstream gaps

### 2026-12-19

- **Issue #94** (closed): fabric-2x2: generated-files.sha256 is not reproducible across hosts or checkout paths

### 2026-12-17

- **PR #201**: Bump Repo Skills 0.26.1 -> 0.29.20

### 2026-12-16

- **PR #200**: fix(layout): check each tile pin against the plan once
- **PR #198**: refactor(flow): share one KLayout engine gate across the runners
- **PR #197**: fix(flow): quote wrapper argv in the engine-gate self-check
- **Issue #199** (closed): Use the pin plan as the single source for tile pin validation
- **Issue #195** (closed): Share the KLayout engine gate across the tile, smoke, and 2×2 fabric runners
- **Issue #194** (closed): flow/check-engine-gate.sh fails in a checkout path containing a space (unquoted wrapper expansion)
- **PR #193**: feat(layout): position-specific tiles and supply stitch for fabric LVS

### 2026-12-15

- **PR #191**: feat(layout): assemble the 2x2 fabric and record klt drc/lvs on it
- **Issue #189** (closed): Spec row 6 Target (2x2 fabric layout): assemble four abutted copies of the routed LOGIC4 tile and record klt drc + klt lvs envelopes

### 2026-12-07

- **Issue #185** (closed): Use one request template for the routed-tile SDF checks
- **PR #187**: refactor: use one request template for the routed-tile SDF checks
- **Issue #183** (closed): Share FABulous generator log normalization across G1 and G2
- **PR #184**: refactor(verification): share the FABulous generator-log normalization between G1 and G2
- **Issue #180** (closed): Remove the three private iverilog pin gates: one predicate in toolchain-pins.sh (the #169 remainder)
- **PR #182**: refactor(verification): share the iverilog pin gate through toolchain-pins.sh across the three drivers
- **Issue #179** (closed): ROADMAP.md and README.md still describe #65 as parked; it closed 2026-11-23 with the G3 record on main
- **PR #181**: docs: re-pin ROADMAP to main 742533f and cite the G3 fabric test

### 2026-11-29

- **PR #175**: chore: resync installed Loom surfaces

### 2026-11-26

- **Issue #171** (closed): Register the shared toolchain pin helper and its regression test in item 9's attestation inventory
- **PR #173**: fix(manifests): attest both toolchain pin scripts under item 9
- **Issue #169** (closed): Share the FABulous and nextpnr version checks between blinky and the bench runner
- **PR #172**: refactor(verification): share the FABulous and nextpnr pin checks between blinky and the bench runner
- **Issue #166** (closed): Reuse the shared frame parser in the blinky testbench
- **PR #168**: refactor: load blinky frames with the shared FABulous parser

### 2026-11-23

- **Issue #65** (closed): Generate a 2×2 LOGIC4 fabric with the pinned FABulous and run an inter-tile bitstream test
- **PR #163**: feat(verification): bitstream-level test of the 2x2 fabric (multi-tile assembler re-stamp + G3 record)

### 2026-11-19

- **Issue #157** (closed): Should verification/test-fixtures-regenerate-fail.sh be registered in item-9's attestation inventory?
- **PR #160**: manifests: pin test-fixtures-regenerate-fail.sh in item 9's attestation inventory
- **Issue #156** (closed): Document why FABulous must stay last in blinky stage 2
- **PR #159**: docs: explain stage 2 exit status in the blinky runner
- **Issue #149** (closed): Run measurements/cost-per-lut/estimate.py --self-test in CI
- **PR #158**: ci: run the cost-per-LUT estimator self-test in CI
- **Issue #153** (closed): No committed test covers the fixture-stage FAIL path (mismatch -> FAIL, no fixture update)
- **PR #155**: test: cover the fixtures-regenerate FAIL path with a stubbed-toolchain harness
- **Issue #152** (closed): verification/blinky.sh: subshell as left operand of || suppresses its own set -e (same class as #140)
- **PR #154**: fix: run blinky mapping stage as a standalone subshell with captured status
- **Issue #147** (closed): run.sh warm-cache version greps match by substring (same trap PR #146 fixed in blinky.sh)
- **PR #151**: fix: enforce exact tool versions before verification benches
- **Issue #140** (closed): Isolate fixture regeneration so a byte mismatch fails verification
- **PR #150**: fix: extract fixture regeneration into a strict-mode script so a byte mismatch fails verification
- **Issue #137** (closed): Publish a cost-per-LUT estimate for the fabric
- **PR #143**: measurements: derive area and cost per LUT4 from the committed layout record
- **Issue #148** (closed): verification/run.sh: warm-cache pin checks use substring matches (follow-on from PR #146)
- **Issue #144** (closed): verification/blinky.sh: two gates are weaker than verification/run.sh's equivalents
- **PR #146**: verification: blinky.sh gates match run.sh strength
- **PR #142**: docs: ADR-0005 — standalone-FPGA configuration out of scope until the tile area is ratified and the fabric is verified
- **PR #141**: verification: one-command timed blinky from RTL to a simulated bitstream
- **Issue #139** (closed): Spec question: a small standalone-FPGA configuration
- **Issue #138** (closed): A timed blinky from a clean checkout with the open flow
- **PR #136**: ci: run the flow self-check scripts; replay klt's stderr on a failed gate probe
- **Issue #134** (closed): flow: run the shell self-check scripts in CI, and keep klt's own stderr on a failed probe
- **PR #133**: flow: enforce the pinned KLayout engine before any record/build write
- **Issue #130** (closed): Reconcile the KLayout engine version: toolchain.json pins 0.30.12, new records resolve 0.30.13 (klayout_version_mismatch: true)
- **PR #129**: feat(layout): implement the tile at 20.0 ns and record the re-run
- **Issue #91** (closed): Implement the tile at 20.0 ns and measure the area and utilization change

### 2026-11-15

- **PR #123**: docs: correct stale below-T1 grade prose in manifests README and signoff.yml header
- **Issue #121** (closed): manifests/README.md's item-5 row still states `tier` is `null` while the committed report grades `tier: T1`
- **PR #125**: refactor: share the mask rule and duplicate guard between generation drivers
- **Issue #122** (closed): Consolidate the checkout-path masking rule shared by fabric-2x2.sh and fabulous-generation.sh
- **PR #120**: refactor: single-source the G2 manifest masked set and assert its consistency
- **PR #119**: fix(manifests): cite item 7/item 5 SDF evidence from the record the committed bench reproduces
- **PR #118**: ci: check the klt tag in flow/toolchain.json dereferences to the signoff.yml pin
- **PR #111**: fix: record bitstream bench step failures as per-bench FAILs instead of aborting verification/run.sh mid-suite
- **PR #110**: verification: add the G1 generation driver, re-record its manifest path-masked
- **PR #103**: docs: re-snapshot ROADMAP.md status against main at e1fcfef
- **Issue #115** (closed): item 7 cites an SDF record whose routed_registered duration no longer reproduces from the committed bench
- **Issue #113** (closed): flow/toolchain.json names a mutable tag (v0.9.0) for the klt pin, and nothing checks it still dereferences to the signoff.yml commit
- **Issue #107** (closed): fabric-2x2.sh: the masked-file allowlist and the find exclusion list can drift silently
- **Issue #105** (closed): G1 record: generated-files.sha256 has the same path-dependent entries #94 fixed in G2
- **Issue #97** (closed): Annotate ROADMAP.md Now 1 and Now 2 for main as merged after 2026-11-14 20:14Z
- **Issue #95** (closed): verification/run.sh dies mid-suite on a failing command substitution: the remaining benches get no verdict and summary.txt is never written
- **PR #109**: fix: scope SDF bench rise-to-rise period state per test, not per module
- **Issue #101** (closed): SDF bench: the rise-to-rise period assert leaks state across cocotb tests (_last_rise_ns is never reset)
- **PR #104**: ci: correct the OSS cache-key rationale and key the iverilog cache on its build recipe
- **Issue #96** (closed): verification.yml:120-122 states a reason for the OSS cache key that #88 removed
- **PR #112**: fix(flow): pin klayout-tools to the v0.9.0 release tag, matching signoff.yml
- **Issue #99** (closed): Bump the klayout-tools pin: the pinned klt (bf24d463) refuses every routed-tile SDF that layout/sdf-verify.sh needs to annotate
- **PR #106**: fix: pin generation-stage yosys and mask checkout paths in the G2 manifest
- **PR #102**: docs: correct four stale status passages and regenerate the item-10 attestation
- **PR #93**: chore: delete the no-op npm scaffolding manifest, pin it against resync
- **Issue #90** (closed): Remove root package.json: a no-op npm test/check entry point in a repo with no JS
- **Issue #82** (closed): Correct four stale status passages in measurements/README.md, rtl/README.md, README.md and layout/README.md
- **PR #100**: fix: give FABulous the suite's yosys explicitly; drop the CI PATH workaround
- **PR #98**: fix: SDF bench clock_edge drives one full PERIOD_NS period, asserted at every rise
- **Issue #86** (closed): verification/cold-start.sh is not self-contained: fabulous_generate needs a host-wide yosys
- **Issue #84** (closed): Fix the SDF gate-level bench clock: the split half-waveform realizes a 25 ns period, not the 20 ns PERIOD_NS claims

### 2026-11-14

- **PR #89**: refactor(verification): read the suite tarball URL and sha256 from flow/toolchain.json
- **PR #87**: feat: generate a 2x2 LOGIC4 fabric and map a cross-tile design to FASM
- **PR #85**: ci: run the bench suite on changes to rtl/ and verification/
- **PR #78**: docs: roadmap as of 2026-11-13
- **Issue #92** (closed): verification.yml: the iverilog cache key omits the build recipe
- **Issue #88** (closed): Collapse the duplicated OSS CAD Suite pin: the tarball URL and sha256 live in both flow/toolchain.json and verification/run.sh
- **Issue #81** (closed): Run verification/cold-start.sh in CI so the bench suite is re-checked on every pull request
- **Issue #80** (closed): Generate a 2x2 LOGIC4 fabric with the pinned FABulous and map a cross-tile design to FASM
- **Issue #3** (closed): Track the gap to T1 (klayout-tools design-evidence-tiers.md)

### 2026-11-12

- **PR #75**: Bump Repo Skills 0.25.10 -> 0.26.1

### 2026-11-10

- **PR #71**: test: vendor bench stimulus generators and run the five stream benches
- **Issue #68** (closed): Five vendored testbenches (~1,900 LOC) are permanently NOT-RUN: vendor their generators or drop them

### 2026-11-07

- **PR #67**: Bump Repo Skills 0.25.1 -> 0.25.10

### 2026-11-05

- **PR #61**: chore(signoff): pin klt to v0.9.0 so item 11 grades the tapless PDN
- **PR #62**: feat(signoff): cite SDF functional-verification runs under T1 item 5
- **Issue #60** (closed): Cite a klt functional-verification run under item 5 (all evidence from record 20261030-09fa1bd)
- **Issue #59** (closed): Bump the signoff klt pin past klayout-tools#4250 so item 11 grades the tapless PDN

### 2026-11-02

- **Issue #55** (closed): main red: committed signoff report stale after #50 (t1_met_count 4 vs 5)

### 2026-11-01

- **PR #57**: Bump Repo Skills 0.24.7 -> 0.25.1

### 2026-10-31

- **PR #53**: docs(measurements): add tile characterization report and cite it as T1 item 8
- **PR #51**: feat(manifests): attest T1 item 9 with a testbench inventory
- **Issue #52** (closed): manifests/README.md still lists T1 item 1 as uncited
- **Issue #41** (closed): T1 item 9 (testbenches shipped): testbench inventory and klt signoff --attest 9
- **Issue #40** (closed): T1 item 8 (characterization): aggregated characterization report with area, timing and power per corner

### 2026-10-30

- **PR #49**: feat(layout): commit routed tile GDS and attest T1 item 2
- **Issue #38** (closed): T1 item 2 (layout): commit the routed logic_tile GDS (it is only in flow/build today) and attest it
- **PR #50**: feat(signoff): attest T1 item 1 with committed synthesized netlist and freshness check
- **PR #48**: feat(signoff): cite SDF-annotated gate-level re-run as T1 item 7
- **Issue #39** (closed): T1 item 7 (post-layout): cite the SDF-annotated klt functional-verification runs, all items from one record
- **Issue #37** (closed): T1 item 1 (design sources): commit the tile's synthesized netlist in the cited record and klt signoff --attest 1
- **PR #46**: ci(signoff): bump klt pin to v0.8.0, attest T1 item 10, refresh README status
- **Issue #36** (closed): T1 item 10 (repo hygiene): bump the signoff klt pin (attest and SDF support), fix README status, attest item 10

