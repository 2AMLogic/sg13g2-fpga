# A FABulous frame stream loaded into the assembled 2x2 fabric through a mapped loader (issue #229)

Question: the assembled fabric exposes its 632 configuration bits as raw
`cfg` ports and has no in-tile configuration memory (ADR-0006), and the #219
test drove the decoded configuration straight onto them. Does a loader
outside the tiles — mapped onto SG13G2 cells — take a FABulous frame stream
and hold those 632 bits so the cross-tile design behaves, and what does that
loader cost in mapped cell area next to the four tiles?

**Functional only. No timing:** the loader's netlist is simulated with
zero-delay cell models, no SDF is annotated, and nothing here supports an
Fmax or delay claim. **The loader is not laid out:** its area is mapped
standard cells only, with no wiring, power grid, pins or die.

Command:
`KLT="uvx --from klayout-tools==0.10.9 klt" verification/fabric-2x2-loader.sh --out measurements/20261228-fabric-2x2-loader`.
Tool versions and the base commit are in `env.txt`; input hashes are in
`inputs.sha256`.

## What was built

- `rtl/fabric-2x2/cfg_loader.v` with `logic4_cfg_regs.v` (new here, not
  stamped material). The loader takes the stream one 32-bit big-endian word
  per transfer strobe: it finds the 5-word sync header anywhere in the word
  stream, decodes each select word into a column and a one-hot frame, takes
  the two data words per frame as Y2 then Y1, and writes each into the frame
  register of its tile. The frame-to-bit map is the committed
  `logic4_configmem.map`, which reads the same for every tile: tile
  `cfg[157:0]` is `{f0, f1, f2, f3, f4[31:2]}` for the tile's column and
  row. Four protocol checks raise sticky error bits — malformed select or
  desync word, a frame selected twice, fewer than all 80 frames at desync, a
  word after desync — and on any of them the stream is abandoned and
  `loaded` stays low. `loaded` is high from a clean desync until reset.
- `verification/gatelevel/tb_fabric_loader.v` with
  `fabric_2x2_harness.vh`. The bench supplies only the stream: the words of
  the `+bin` file and a strobe per word, with idle strobe-free cycles
  between words. The decoded fixture (`+cfg`) is an assertion oracle only:
  with `loaded` high and strobes idle, every one of the 632 held bits is
  compared with it, then the #219 parity test runs on the configured fabric.
  The harness that #219's bench listed inline (three loopbacks, 19 forced
  LUT input pins, the 96-check parity test) moved into
  `fabric_2x2_harness.vh`, included by both benches;
  `verification/fabric-2x2-gatelevel.sh` reproduces its three committed
  verdict lines with it.
- `verification/fabric-2x2-loader.sh`: `klt synthesize` at the tile
  records' corner and 20 ns constraint, the area accounting, the stream
  mutants, and nine replays.

The fabric is `layout/fabric-2x2/records/20261224-d445c14/fabric_2x2.lvs.v`
(sha256 `c7f6521e…`), the LVS-matched netlist of #219, checked by hash
before anything runs.

## Results

| Run | Stream | Oracle | Held bits vs oracle | Parity test | Log |
|---|---|---|---|---|---|
| clean | `cross_tile.bin`, unmodified (sha256 `e4a0ff12…`) | `cross_tile.cfg` | 632 compared, **0 mismatches, 0 unknowns** | **PASS, 96 checks, 0 failures**, 0 unknowns | `cross_tile.sim.log` |
| negative control: one bit | `perturbed.bin` | `cross_tile.cfg` | 1 mismatch, 0 unknowns | FAIL, 32 failures, 0 unknowns | `perturbed.sim.log` |
| negative control: swapped frames | `swapped.bin` | `cross_tile.cfg` | 10 mismatches, 0 unknowns | FAIL, 48 failures, 48 unknowns | `swapped.sim.log` |
| one bit, loader fidelity | `perturbed.bin` | `perturbed.cfg` | 0 mismatches, 0 unknowns | FAIL, 32 failures | `perturbed_decode.sim.log` |
| swapped frames, loader fidelity | `swapped.bin` | `swapped.cfg` | 0 mismatches, 0 unknowns | FAIL, 48 failures, 48 unknowns | `swapped_decode.sim.log` |

Every run reported `loader: loaded=1 error=0000`. Verdicts, verbatim:
`PASS: tb_fabric_loader (96 checks, 0 failures)` and
`FAIL: tb_fabric_loader (96 checks, 32 failures)` / `(96 checks, 48 failures)`.

- **The swap** is the one the issue names: the 8-byte payloads at zero-based
  offsets 264 and 276 of `cross_tile.bin` (column X1, frames 0 and 1)
  exchanged, each select word in place. Built by the driver (sha256
  `34d68e76…`); the vendored assembler's `decode` reads it to a
  configuration 10 bits from `cross_tile.cfg` — all in X1Y1, 5 set and 5
  cleared — so the stream structure survives and the payloads land in the
  wrong frames. Frames 0 and 1 of X1Y1 carry its switch-matrix selects, and
  the 48 failing checks are **all unknown values**: with the selects
  exchanged, the driven LUT inputs of u3..u5 come from nets nothing drives.
  The same 48 failures and 48 unknowns come from the decoded configuration
  on the #219 direct-drive bench (checked on the build base before this
  work), so the failure is the configuration's, not the load path's.
- **Loader fidelity.** The clean stream sets only 64 of the 632 bits, so a
  loader that could not set a bit the clean design leaves clear would still
  pass the clean comparison. The two fidelity rows widen that by six
  positions: the perturbed bit is a 0 → 1 change and the swap moves five 1s
  into positions the clean design leaves at 0, and in both the held bits
  equal the assembler's own decode of the mutant stream exactly. Together the
  three oracles set 70 distinct bits; the other 562 are expected 0 in all
  three, so these runs do not show that the loader can set them. The parity failures
  are unchanged from the rows above, as they must be: same bits, same
  fabric.
- **Protocol checks** (`+expect_reject`, stream cut short after the fault,
  no oracle comparison): each malformed stream built from `cross_tile.bin`
  is refused with `loaded=0` and the one error bit naming its fault.

| Malformed stream | Fault | `error` | Log |
|---|---|---|---|
| `bad_select.bin` | frame 0's select word with two frame bits set | `0001` malformed | `bad_select.sim.log` |
| `dup_frame.bin` | the last frame's select word replaced by frame 0's: (X0, frame 0) twice | `0010` duplicate | `dup_frame.sim.log` |
| `incomplete.bin` | the last frame dropped: 79 of 80 at desync | `0100` incomplete | `incomplete.sim.log` |
| `trailing.bin` | a word after the desync word | `1000` trailing | `trailing.sim.log` |

## Area

`klt synthesize` on `sg13g2_stdcell_typ_1p20V_25C` — the deck of the four
tile records of `layout/records/20261224-83b43eb/` — with Yosys 0.67+post
under klt 0.10.9, the engine and release those records were made with. The
envelope is `synthesize.json`; the per-module split is Yosys's own `stat`
(`area.txt`).

| | Cells | Mapped cell area |
|---|---:|---:|
| loader, `cfg_loader` + 4 × `logic4_cfg_regs` | 2,115 | **60,802.5474 µm²** |
| — configuration storage, 4 × `logic4_cfg_regs` (158 bits each) | 4 × 335 | 4 × 10,744.8768 = **42,979.5072 µm²** |
| — frame handling, `cfg_loader` (sync window, frame-set tracker, sequence) | 755 | **17,823.0402 µm²** |
| four-tile baseline, 4 × a tile's `synthesize.json` `area_um2` | | 4 × 3,557.4336 = **14,229.7344 µm²** |

**Ratio, loader to the four tiles: 4.273** (storage alone 3.020, frame
handling alone 1.253).

- 866 of the cells are `sg13g2_dfrbpq_1` flip-flops (48.9888 µm² each):
  632 in the storage and 234 in the frame handling — the 128-bit sync
  window, the 80-bit frame-set tracker and the control state. The 234 is
  after Yosys dropped bits nothing reads; the RTL was written to match.
- Storage costs 68.0 µm² per configuration bit: a flip-flop at 48.99, a
  `sg13g2_mux2_1` write mux at 18.14 because the library's flip-flops have
  no enable, and a share of 19 buffers per tile. Every flip-flop
  `sg13g2_stdcell` offers without `dont_use` has an async active-low reset,
  which is the reset the loader uses; no logic was added for it.
- The envelope's `timing.critical_path_ps` (1,892.67 ps for `cfg_loader`) is
  ABC's estimate against the request's 20 ns constraint, as in the tile
  records; it is not a characterized timing claim.

## Claim boundary — what this record does NOT establish

- **No timing.** Zero-delay gate-level simulation; no SDF, no STA on the
  loader, no characterized number.
- **No layout for the loader.** The area is mapped cells only. The loader is
  not in any layout record: where it would sit against the fabric, and how
  its 632 outputs would reach the tiles' `cfg` pins (80 on one exterior edge
  and 78 beside `clk` on another, per tile, ADR-0006), is not studied. The
  ratio is an area comparison, not a placement.
- **Nothing in the tiles changed.** The loader is outside them and drives
  the same `cfg` ports #219 drove; the in-tile configuration memory ADR-0006
  deferred stays open.
- **Bench coverage is the cross-tile design's.** The parity test covers the
  six-LUT chain under all 16 LUT-input vectors; tiles X1Y2 and X2Y2 are
  checked through their held bits only. The stream arrives at the bench's
  pace — one strobe per word with two idle cycles — which is not a load-rate
  claim.
- **Protocol checks are the four above.** A stream that never carries the
  sync header leaves the loader searching (`loaded=0`, no error bit); that
  case was checked on the RTL only and is not a gate-level run here.
- The harness supplies three loopbacks and forces 19 LUT input pins, as in
  #219 (`fabric_2x2_harness.vh`); every fabric `clk` is held low.

## Pins (also in `flow/toolchain.json`, `env.txt`)

| Tool | Version | Role here |
|---|---|---|
| klt | 0.10.9 (`af4268097dde…`, the `signoff.yml` pin) | `synthesize` request → Yosys script, netlist, envelope. The driver refuses another release; the host's `klt` is ahead of the pin, so the record was made through `uvx --from klayout-tools==0.10.9 klt` |
| yosys | 0.67+post (`b8e7da6f40ae`) | mapping; the same engine as the tile records |
| Icarus Verilog | 13.0 (stable) (host) | bench compile + nine `vvp` replays |
| PDK | ihp-sg13g2 `fetched:0.3.0`, `sg13g2_stdcell_typ_1p20V_25C` (sha256 `7677a891…`) | Liberty for the area, Verilog models for the replay |
| assembler | `verification/common/flow/fasm_to_bitstream.py` @ `reuse.lock.json` `ad55b3b4` | `decode` of the two mutant streams, the fidelity oracles |

## Commands

```sh
verification/fabric-2x2-loader.sh                                   # with klt at the pin on PATH
KLT="uvx --from klayout-tools==0.10.9 klt" verification/fabric-2x2-loader.sh --out measurements/<new-id>
```

Stages: check the fabric netlist and the fixtures against their committed
hashes; gate iverilog and klt on the pins; stage the two RTL files and a
request (the tile request's corner and 20 ns constraint) under
`flow/build/loader/` and run `klt synthesize`; split the envelope's area by
module from Yosys's `stat` and put it beside the four tile records; build
`swapped.bin`, decode both mutants with the vendored assembler and count
their bits against `cross_tile.cfg`; compile the mapped loader, the fabric
netlist, the cell models and the bench; replay five streams and refuse four.

## Files

- `synthesize.json` — the `klt synthesize` envelope (area, cell types,
  structural checks, provenance).
- `cfg_loader_synth.v` — the mapped loader netlist that was simulated.
- `area.txt` — the area accounting, as the driver printed it.
- `swapped.bin`, `swapped.cfg` — the swapped stream and the assembler's
  decode of it. `bad_select.bin`, `dup_frame.bin`, `incomplete.bin`,
  `trailing.bin` — the malformed streams.
- `logs/bench.compile.log` — the bench compile (Icarus reports four
  unsupported `ifnone` edge-sensitive paths in the PDK models, as in #219).
- `logs/*.sim.log` — the nine replays.
- `env.txt`, `inputs.sha256` — versions, commit, and hashes of every input.

## Findings

- **No tool defect found.** klt 0.10.9 `synthesize`, Yosys, Icarus and the
  vendored assembler behaved as pinned; nothing needed working around, and no
  klayout-tools friction surfaced.
- **Holding the configuration costs more than the fabric it configures.**
  The four tiles map to 14,229.7 µm²; merely storing their 632 configuration
  bits maps to 42,979.5 µm², 3.0× as much, before any frame handling. That is
  a property of `sg13g2_stdcell`: its smallest usable flip-flop is 49 µm²
  and has no enable, so every stored bit also pays an 18 µm² write mux. An
  in-tile `FrameData`/`FrameStrobe` memory (ADR-0006's deferred option)
  would hold the same 632 bits and is not cheaper by construction; the
  saving, if any, is in sharing the frame handling across the fabric, which
  this loader already does with one `cfg_loader` for all four tiles.
- **Yosys drops what nothing reads.** A sync window first written as a
  160-bit shift register lost its top 32 bits in mapping — the comparison
  reads the 128-bit history and the live word — and a 20-bit latched frame
  select kept 5. The RTL now says 128 and 5.
