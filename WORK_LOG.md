# Work Log

Chronological record of merged PRs and closed issues, newest first. Maintained by the Guide role.

## Archives

- [2026-10](work_log/WORK_LOG_2026-10.md)

## Entries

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

### 2026-10-27

- **PR #43**: feat(erc): declare VDD/VSS supplies and substrate tie in ERC spec, re-cite item 11
- **Issue #42** (closed): T1 item 11 (power delivery): add nets[]/ties[] to the ERC supply spec and resolve tapcell_master null

### 2026-10-24

- **PR #34**: feat(layout): constrain tile track pins to facing edges for abutment
- **Issue #28** (closed): Remove five stamped benches this repo cannot drive (permanent NOT-RUN)
- **Issue #14** (closed): Tile pin placement for grid abutment once klt can constrain I/O pins

### 2026-10-23

- **PR #30**: feat: SDF-annotated gate-level re-simulation of the routed tile at slow and fast corners
- **Issue #27** (closed): SDF-annotated gate-level re-simulation of the routed tile at the claim corners (T1 item 7)
- **PR #29**: feat(signoff): cite committed tile envelopes in the klt signoff manifest
- **Issue #26** (closed): Cite the committed tile envelopes in the klt signoff manifest and regenerate the verdict record

### 2026-10-21

- **PR #23**: Bump Repo Skills 0.24.3 -> 0.24.7

### 2026-10-20

- **PR #6**: ci: grade a committed klt signoff manifest and byte-diff it on every push
- **Issue #4** (closed): T1 item 10: commit a klt signoff block manifest and a CI job that keeps it graded

### 2026-10-18

- **PR #19**: refactor(flow): share one klt step runner between smoke and tile flows
- **PR #18**: feat(layout): three-corner tile STA with extracted SPEF and timing record
- **PR #16**: feat(verification): run stamped benches and regenerated bitstream fixtures under the pinned flow
- **PR #15**: feat(layout): place and route the stamped tile and record routing, DRC/LVS and abutment gap
- **PR #13**: feat(flow): pin FABulous and nextpnr, record G1 generation of the stamped fabric
- **Issue #17** (closed): Consolidate flow/smoke/run.sh and layout/run.sh into one klt step runner
- **Issue #11** (closed): Bitstream-level verification of the stamped tile on the simulated fabric
- **Issue #10** (closed): Timing characterization of the tile at the SG13G2 core corners
- **Issue #9** (closed): Tile physical design on SG13G2: place and route the stamped tile and decide the switch-matrix routing pitch
- **Issue #8** (closed): Check that the pinned FABulous generates an SG13G2 fabric from the stamped description
