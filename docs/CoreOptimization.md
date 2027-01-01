# CPU core and machine loop speed

This page is the ledger of performance work on the CPU cores, the machine loops, Retrocore Desktop, the editor and media:
where the time goes, the headroom left, and every candidate measured, kept or rejected, so a later round starts from
evidence instead of repeating experiments. Dated sections are in about the order they were done, the latest last. The cores still match their per-cycle references exactly, as every change must keep them.

How to measure, the exactness gate a change must pass, and the traps on this machine are in the
performance-testing skill's [Retrocore overlay](../.claude/skills/performance-testing/overlay.md). Unless noted
otherwise, timings are from Release builds on the Ryzen 9 9950X3D, pinned to two physical cores, and report
the median of interleaved runs. A difference under about 3% is noise.

## Original 2026-11-09 baseline snapshot

| Core or loop | Workload | Before | Now | Host cycles per cycle | Floor with this design |
| --- | --- | --- | --- | --- | --- |
| Z80 `StepCycle` | ZEXDOC | ≈150 M T-states/s | 372 M | ≈15 | 676 M on predictable code |
| 6502 `StepCycle`, NMOS | Klaus functional test | 148 M cycles/s | 163 M | ≈34 | ≈190 M on NOPs |
| 6502 `StepCycle`, Rockwell 65C02 | Klaus functional test | 152 M cycles/s | 161 M | ≈35 | |
| IIe `StepCycle` (Enhanced) | AppleSoft `FOR` loop with `SIN` and `STR$` | 23.2 M cycles/s | 37.6 M | ≈150 | |

For scale: a real Model I runs at 1.774 MHz and a IIe at 1.02 MHz, so the Z80 is about 210 times real time and
the IIe loop about 37 times. The best published cycle-stepped Z80, floooh's chips `z80.h`, takes about 5 host
cycles per T-state; an instruction-stepped one about 2.

"Floor with this design" is the same core on code it predicts perfectly (NOPs, HALT refetches). The gap between the
floor and the real workload is dispatch the branch predictor misses; the floor itself is fixed per-cycle work. The Z80
split about evenly between the two in this baseline, on ZEXDOC; a different workload, a mixed loop on the core as it was
on 2026-11-29, put dispatch at no more than ~17% (under the Z80, below). The 6502 is nearly all fixed cost: NOPs run
barely faster than Klaus.

## Exact machine-loop housekeeping (2026-11-28)

The emulator-core review's P-L1, P-L3, P-L4, P-L7, P-L8 and P-L9 remove repeated work without
changing when devices run, CPU pins are sampled, memory is accessed or frames are latched:

- WD rotation uses increment-and-wrap for positive revolution periods. The period is constructor-only:
  density changes alter byte timing, not revolution length. Tests cover different clock/RPM periods,
  motor pauses and density changes across the index boundary. The existing signed remainder and
  divide-by-zero behavior is retained for nonpositive periods accepted by the internal constructor.
  The shared users are Model I, III/4/4P, II, CoCo, Kaypro and Atari 810.
- CoCo physical and CoCo 3 MMU offsets use the immutable RAM mask. All supported allocations
  (4, 16, 32, 64, 128 and 512 KB) are powers of two dividing 2^32, so masking also preserves the
  old unsigned remainder for negative physical addresses. MMU, constant-page and graphics/text
  wrap tests include both CoCo 3 RAM sizes.
- Apple III extended bank pairs are precomputed for all sixteen X-byte nibbles. Their only inputs
  are the immutable installed RAM size and bank mask, not the VIA bank register or extended latch.
  Bank writes, reset and power-on therefore do not invalidate the table. All three RAM sizes,
  all bank nibbles and both partner-bank boundaries are checked against the original equations.
  There is no bus snapshot restore API to refresh; restoring a CPU does not change these inputs.
- Model I compares the combined pins with the processor's current signals before assigning them.
  There is no separate cache to become stale after direct pin edits, processor reset or CPU restore.
  IRQ/NMI ownership and caller-owned WAIT/RESET are unchanged.
- VIC-II and VIC snapshot rendering expands one indexed row directly into caller-owned RGBA storage.
  Separate legacy-renderer oracles check complete frames, borders and supported display modes;
  scanned rendering retains its existing latches.
- Model II copies all eighteen CRTC registers into its existing snapshot array at vertical sync
  and construction. Tests check snapshot independence after live register/RAM/flag changes and
  refresh at the following sync.

Release .NET 11 allocation measurements use warmed calls and the tests' no-GC-region helper.
The VIC baselines are the retained legacy renderer, excluding the caller's RGBA buffer; Model II's
baseline was measured by temporarily restoring the old per-sync clone in the same test.

| Operation | Before, bytes/frame | After, bytes/frame |
| --- | ---: | ---: |
| VIC-II MOS6569 snapshot render | 104,664 | 0 |
| VIC PAL snapshot render | 66,328 | 0 |
| VIC NTSC snapshot render | 49,624 | 0 |
| Model II CRTC snapshot at vertical sync | 48 | 0 |

No timing benchmark exists for the four arithmetic/signal changes in this round. Their cycle
throughput, latency and effect on complete application workloads were not measured; no speedup
is claimed for them. The allocation results do not establish faster rendering.

All 39 focused cases passed. Deliberately wrapping WD one cycle early, masking away CoCo's upper
RAM half, selecting Apple III's lower partner twice, suppressing changed Model I pins, shifting
VIC-II rows, changing VIC borders and omitting the Model II register copy each failed its focused
oracle, after which the mutations were removed. Reinstating Model II's clone also failed the zero
allocation assertion. The broad machine/core gate initially passed 788 cases and skipped 451
unavailable/opt-in fixtures; its only failure was the pre-existing Model 4 fast-HALT unit mismatch
tracked in [#324](https://github.com/jeremykuhne/retrocore/issues/324). Missing external ROMs, disks,
MAME and CPU fixtures are not passes.

No Apple II PGO refresh is required: these changes do not alter the profiled Apple II CPU, bus,
Disk II, audio/video, Desktop/debug-host paths, method identities, SDK or workload corpus. The
WD controller is not the Apple II's Disk II controller. JIT/R2R/AOT throughput and shipping
application-profile effectiveness were not measured for this round.

## The stepping convention

Every core and machine steps with `void StepCycle()` and builds its `ProcessorCycle` record only when asked,
through `LastCycle`; `FetchedOpcode` answers the debugger's per-cycle question without the record. Returning
and storing a record every cycle cost the Z80 about 30%. Keep new cores and loops on this shape.

## Z80

### Kept

| Change | Effect |
| --- | --- |
| `StepCycle` returns nothing; one activity byte per T-state, `LastCycle` built on request | 210 → 278 M (+32%) |
| Sample the input lines only when they change | +8% |
| `Tick` as one switch on (machine cycle kind << 3 \| T), each case one T-state's work | 275 → 372 M (+35%) |
| Unprefixed decode through a 256-entry group table (`Z80Decoding`) and one switch | +2.6%; kept as simpler than the x/y/z tree |
| `Run` loops `StepCycle` | simpler; see the rejected fast path |
| One dispatch per machine cycle for the common operations: a `Z80Continuation` byte carries LD r,n, ALU n, LD/ALU/stores on [HL] and [IX+d], LD rr,nn, JP, JR, DJNZ, CALL, RET, RET cc, PUSH and POP; the other families still go by step (P-H4, #368) | `Z80Benchmarks.StepCycles` 1.854 → 1.711 ns/T-state (7.7%); the Model I and III loops flat (below). Kept by the user's decision, 2026-11-30: a CPU gain, and the Model I and III loops not slower (the other Z80 machines not measured). |

### Rejected

| Candidate | Measured | Why rejected |
| --- | --- | --- |
| `Run` runs a whole machine cycle per step | 2.8× while records were built per T-state; equal (≈370) once `Tick` was a switch, +7% on predictable code | Its 40 lines, five tables and mid-cycle suspend logic no longer paid for themselves. |
| `Tick` driven by per-kind lookup tables (access, refresh, length) | +8–12% over the nested switch, still building records | Superseded by the single switch. |
| Inline `Tick` and `Refresh` | +3.6% | Below the threshold on its own; the single switch inlines anyway. |
| Fold decode into `Execute`'s switch | 0% | |
| Build the record with two 8-byte writes (`Unsafe.BitCast`) | +5% | Depends on the struct's layout; moot once records went. |
| Struct bus instead of class bus | 0% (150 vs 148) | |

### Headroom

| Candidate | Exact? | Estimate | Cost |
| --- | --- | --- | --- |
| Carry the remaining families (block, bit, I/O, exchange and the prefixed ones) on the continuation too | Yes | About 10% at most on the mixed loop, derived: the whole per-machine-cycle dispatch was at most ~17% of it (below), and the common operations took 7–8%; a workload heavy in these families is not measured | Mechanical, family by family; the per-cycle SingleStep, FUSE and ZEXALL tests are the safety net. |
| Instruction at once, then replay its bus activity per T-state | **No**: reads land up to 20 T-states early, WAIT cannot stretch an access already made, RESET and NMI cannot land mid-instruction | Over 1 G T-states/s | Breaks the core's exactness promise and the per-cycle tests. Not recommended. |

### Packed cycle phase (2026-11-28, not kept)

The Tier 1 ZEXALL loop combines the machine-cycle kind and T-state offset before each dispatch.
Storing that key directly in one byte removes the shift and OR from the hot path. The first prototype
treated only zero as an idle cycle and could miss the next opcode fetch when an I/O callback reset the
CPU during an access. The corrected version checks the cycle-kind bits, as the original core did.

Release .NET 11.0.0 on a Core Ultra 7 270K Plus, pinned to two P-cores (`0xC00`):

| Workload | Control | Packed phase |
| --- | ---: | ---: |
| `Z80Benchmarks.StepCycles`, median of three short jobs | 1.789 ns/T-state | 1.640 ns/T-state |
| ZEXALL row 5, median of seven interleaved pairs | 38.61 s (38.27-39.51) | 36.53 s (36.11-51.67) |

The candidate was faster in four of seven ZEXALL pairs but took over 51 seconds in the other three.
One matched 1 ms ETW capture per arm recorded 52,468 vs. 51,481 scoped CPU samples, not enough to
establish a steady-state win on the exerciser. Moving instruction-boundary handling into the phase
switch or executing the first fetch T-state at that boundary did not improve on packing alone.
All timed runs produced the same CRC result and 20,006,916,096 rounded T-states. The corrected prototype
passed the full Z80 exactness gate, including opt-in ZEXDOC. The unstable exerciser latency did not
justify a full-suite comparison or a change to the core.

### One dispatch per machine cycle, Z80 and 6809 (P-H4 and P-M6, 2026-11-29/30)

Harness rows: a scratch console app over the Perf project's workload sources, affinity `0x50`, five 1 s samples after
2 s of warm-up, median, three interleaved rounds. BDN rows: BenchmarkDotNet default job, affinity `0x50`. Release
.NET 11 JIT.

| Change | Workload | Before | After | Gain | Decision |
| --- | --- | ---: | ---: | ---: | --- |
| Z80: one `Z80Continuation` byte for LD r,n, ALU n, LD/ALU/stores on [HL] and [IX+d], LD rr,nn, JP, JR, DJNZ, CALL, RET, RET cc, PUSH, POP | `Z80Benchmarks` (harness, ns/T-state, median of 3) | 2.257 | 2.093 | 7.3% | Kept by the user's decision, 2026-11-30 (#368): a CPU gain, the Model I and III loops not slower. |
| | `Z80Benchmarks.StepCycles` (BDN, ns/T-state) | 1.854 ± 0.019 | 1.711 ± 0.008 | 7.7% | |
| | trs80-model1 (BDN, ns/cycle, two clean rounds) | 6.945 ± 0.067, 6.942 ± 0.088 | 6.893 ± 0.104, 6.799 ± 0.081 | ~1.4%, overlapping | |
| | trs80-model3 (BDN, ns/cycle, two clean rounds) | 7.533 ± 0.108, 7.435 ± 0.091 | 7.485 ± 0.074, 7.379 ± 0.108 | ~0.7%, overlapping | The harness's 3.6% (on f971a4fa) did not hold under BDN. |
| 6809 v1: one continuation byte for the address phases and the common loads, stores, ALU immediates, short branches and inherents; other operations through its default | M6809 CPU loop (harness, ns/cycle) | 3.991, 3.999 | 4.406, 4.348 | −9.5% | Rejected: synthesized PGO made the default the likely case, so stack, call and return cycles took two frames instead of one. |
| | coco2 (ns/cycle) | 20.167, 19.930 | 20.721, 20.419 | −2.6% | |
| | coco3 (ns/cycle) | 21.629, 21.586 | 22.267, 22.300 | −3.1% | |
| 6809 v2: as v1, with `StepCycle` sending operations without a continuation straight to `AdvanceOperation` | M6809 CPU loop (harness, median of 3) | 4.044 | 4.089 | −1.1% | Rejected: no gain. The CPU is ~15% of the CoCo loop (`CocoBus.Tick` and `CocoAudio.Flush` dominate), and the CoCo runs shared generic code over a class bus. |
| | coco2 | 19.976 | 20.220 | −1.2% | |
| | coco3 | 21.809 | 22.188 | −1.7% | |

**The Z80's headroom, measured** (harness, base build, ns/T-state, three runs): the mixed loop 2.235, 2.286, 2.255;
all NOPs 1.865, 1.878, 1.808.

- The mixed workload costs only ~20% more per T-state than all NOPs, so the per-machine-cycle dispatch is at most
  ~17% of the CPU loop; the merge removed 7–8% of the loop.
- EventPipe: the inlined per-T-state `StepCycle`/`Tick` is ~65% of the CPU loop, already one jump table and ~15
  instructions (~9 host cycles) per T-state.
- Step programs (each opcode a generated sequence of per-T-state steps) offer no 2–3× here, as this page once estimated:
  they would need a new generated core (`IsaDescriptionGenerator` emits only the assembler's ISA tables), and one huge
  switch risks MinOpts. The realistic ceiling was ~17% before #368, less whatever dispatch step programs would still
  pay; #368 has since taken 7–8%.

Exactness: the full gates passed for both cores, and deliberate breaks were caught (`CycleProgramPasses`; 2 of 18 Z80
conformance, FUSE and core tests). The 6809 branch, `claude/m6809-continuation`, is kept local. The Z80's dispatch
change was measured on machine loops only at the TRS-80s' idle prompts; a CPU-heavier Z80 machine loop, such as the
Kaypro under CP/M, which is not measured yet, is worth measuring.

## 8080/8085 machine-cycle dispatch (2026-11-27)

**Kept:** Dispatch on the machine-cycle kind and T-state together, as the Z80 does. This removes the separate
`Transfer` dispatch without batching states: T1 still drives the address, T2 still samples READY, T3 still moves
the byte, and M1 still decodes on T4. Signal sampling and instruction execution are unchanged.

Release .NET 11.0.0 JIT on a Core Ultra 7 270K Plus, affinity `0x50`. Both arms used the same test DLL;
the control core was built from `c57ef9a9`. The child-only Kaypro `bootStart` rename unblocked both builds and is
not part of the optimization. Each row below is the median of three fresh-process interleaved runs per arm.

| Workload | States | Control | One dispatch | Elapsed reduction |
| --- | ---: | ---: | ---: | ---: |
| 8080EXM ALU register/memory excerpt | 1,073,741,824 | 4.030 s | 3.233 s | 19.8% |
| CPUTEST, complete | 255,655,936 (rounded) | 0.904 s | 0.749 s | 17.2% |
| 8080EXM `Exm8080TestPasses (2)`, complete | 20,156,960,768 (rounded) | 70.478 s | 54.205 s | 23.1% |

Full test throughput rose from 286.0 to 371.9 million states/s. All six full test runs reported CRC `cf762c86`,
`PASS!`, and `Tests complete`, with identical stdout. A separate run stepped the final chunk and found the first
HALT at exactly 20,156,960,148 states in both arms. Registers, RAM and console hashes matched there and in both
screening workloads.

Matched 1 ms ETW captures scoped to the exerciser recorded 74,149 → 55,987 CPU samples. `Transfer` accounted for
17.1% of control self-time; its opcode bus read and transfer bookkeeping dominated its source-line samples.
Tier 1 code showed that the test wrapper's apparent self-time included the inlined stepping loop. The new
loop jumps directly to the transfer work, with guarded bus inlining in both arms.

All 181 focused I8080 tests passed, including all 30 exerciser cases. The revised I/O trace test caught a
deliberate READY regression on both CPUs. Another 54 machine/debugger tests passed; 15 were inconclusive for
missing optional Altair and Model 100 fixtures. Both library TFMs built. The bundled Desktop PGO profile was
left unchanged: its Apple II workloads do not exercise this dispatch. JIT measurements do not establish
Native AOT performance.

## 6502

### Kept

| Change | Effect |
| --- | --- |
| `StepCycle` returns nothing, with `LastCycle` and `FetchedOpcode` | API only; the record was still built inside until #364 (below) |
| Sample the input lines only when they change | +11% NMOS, +9% 65C02 |
| Resolve the variant's opcode table once, in the constructor | +10% on NOPs, +7% 65C02, flat on NMOS Klaus |
| Keep the last cycle's operation, address, value, fetch and held flags as plain fields, and build `LastCycle` only on request, with no per-cycle or per-access record (P-M5 step 1, #364) | +12% on the CPU loop, +8.4% on Klaus; the PET, IIe and Atari loops flat (below). Kept by the user's decision, 2026-11-30. Measured earlier, this was rejected twice: dropping the per-cycle placeholder record alone gave 0 to −5%, and plain fields with `LastCycle` on request +1.5–3%, below the threshold; the reason given then was that the 6502 built one record per access, not per call (where the Z80 gained 32%). |

### Rejected

| Candidate | Measured | Why rejected |
| --- | --- | --- |
| Move RDY's whole-state `before` copy into a separate stall path | 0% | The JIT already avoided it. |
| Repeat a cycle RDY holds after another, signals unchanged, as its last access, in place of copying the ~56-byte state, running the microstep and rolling it back (P-M3, 2026-11-29) | Quiet-window rerun, 4 ABBA rounds, load 1–6%, medians: atari800 80.08 → 81.11 ns/cycle (−1.3%), c64 23.87 → 23.37 ns (+2.1%), IIe headless 53.94 → 53.37 MHz (−1.1%); base-to-base spread 2.6–3.5% | No gain: every difference is under the bar and inside the spread. Exact (the per-cycle suites and seven new held-cycle tests pass). A WSYNC-heavy Atari workload, not measured, might show one. Branch `perf/6502-held-cycle-fast-path`, local. |
| The opcode fetch as a continuation value, on top of step 1 (P-M5 step 2, 2026-11-30) | Nothing over step 1 (a disturbed screen) | Not kept. Branch `claude/m6502-dispatch`, local. |
| Split `Complete` into a poll and an end, for the NMOS taken branch's early poll, writing `NmiPolled` on every instruction (2026-12-02, the interrupt quirks) | `ProcessorBenchmarks`: NMOS 4.7 → 9.8 ns/cycle, 65C02s about +10%; machine loops flat | The split was not kept: `Complete` polls in its own body again and then calls `Finish`, the end; the NMOS taken branch that stays on its page keeps its early poll as a small `PollBranch` and ends with `Finish`. `Complete` and `PollBranch` write `NmiPolled` only while an NMI edge waits (reset clears it, and the wake from WAI assigns it directly), and the boundary tests `PendingNmi` first: within 1–2% of main (ABBA, NMOS 4.92 → 4.92 ns, WDC 4.88 → 4.97, Rockwell 4.98 → 4.93). |
| Tell `IOpcodeFetchBus` buses their fetches through a `static readonly` flag per bus type (2026-11-12, the Apple III) | −8% on a class bus in every read, −3.5% in the fetch alone | Class buses share one copy of the generic code, where the static is a lookup. Kept instead: an instance field holding the bus as `IOpcodeFetchBus`, checked only at the fetch, −0.6% (noise). |

### Headroom

The NOP floor is barely above Klaus, so dispatch misprediction is not the cost: each cycle runs about 34 host
cycles of fixed work through `StepCycle`, `Advance` (status, sequence and interrupt checks) and
`AdvanceInstruction` (mode and instruction tests to pick a handler).

| Candidate | Exact? | Estimate | Cost |
| --- | --- | --- | --- |
| Pick each instruction's handler once at the fetch, then one switch on (handler, phase) per cycle, as the Z80's `Tick` does | Yes | Uncertain; the Z80's equivalent gave +35%, but the opcode fetch as a continuation value (P-M5 step 2, below) gave nothing | A rewrite of `Advance`, `AdvanceInstruction` and `AdvanceMemory`. |
| Fold `StepCycle`, `Advance` and the instruction step into one method with the status and sequence checks hoisted | Yes | 10–20% | Medium; the per-cycle and Klaus tests cover it. |

### `LastCycle` on request (P-M5, 2026-11-30)

A scratch harness, affinity `0x50`, the median of five 1 s samples after 2 s of warm-up (Klaus: five 80 M-cycle
runs), three interleaved rounds, load checked (12%, 3%, 0%). Base `main` 15bd037c. Release .NET 11 JIT, ns/cycle.

| Change | Workload | Before | After | Gain | Decision |
| --- | --- | --- | --- | ---: | --- |
| Step 1: `LastCycle` built on request from five plain bus fields, in place of a `ProcessorCycle` record each cycle | `CpuWorkload` loop, NMOS | 4.650, 4.496, 4.473 | 3.941, 3.954, 4.135 | 12% | Kept by the user's decision (#364): a CPU gain, machines flat. |
| | Klaus, 80 M cycles | 4.906, 4.881, 4.868 | 4.488, 4.469, 4.446 | 8.4% | |
| | pet | 18.248, 17.591, 17.507 | 17.497, 17.593, 17.832 | 0% | |
| | iie (idling at `]`) | 18.286, 18.247, 18.288 | 23.303 (disturbed), 17.859, 18.080 | ~1% | |
| | atari800 | 70.544, 70.694, 70.658 | 70.257, 69.385, 70.596 | ~0.6% | |
| Step 2, on step 1: the opcode fetch as a continuation value | all the above (a disturbed screen) | | | none over step 1 | Not kept. |

The machine loops stay flat because the 6502 is ~20–30% of the PET's loop (`PetBus.Tick` 35%) and ~20% of the IIe's, and
runs there as shared generic code over a class bus; the bare core, as AppleSharp and the CPU benchmark run it, gets the
whole gain. Exactness: 193 6502 conformance, Klaus, core and signal tests and the full suite pass (7,207 on #364).

## IIe machine loop

The machine's per-cycle devices cost far more than its 6502: at the start the loop ran at 23 M cycles/s while
the core alone ran at 150 M.

### Kept

| Change | Effect |
| --- | --- |
| Read the Mockingboard's AY levels only when an audio sink is attached and `MixMockingboard` is on | 22.8 → 30.8 M (+35%) |
| Work out the beam once per video scan, not twice | +5% |
| Synchronize the AYs with their VIAs only on a VIA access or reset, not every cycle (port B's control bits change only then) | +11.5% |

Sound in the debugger (the `sound` launch option) defaults to `speaker`: speaker-only mixing costs about 2%
(34.8 → 34.2 M), and `off` attaches no sink and costs nothing. Mixing the Mockingboard (`mockingboard`) costs
about 28% (24.9 M), almost all of it the two AYs' output worked out every cycle. Caching that output (below) is
the way to make Mockingboard sound cheaper.

### Rejected

| Candidate | Measured | Why rejected |
| --- | --- | --- |
| Run the 6502 over a struct wrapper of `Apple2Bus`, so the JIT specializes it | 0% | The shared generic code is not the cost; it would have changed a public type. |
| Count the beam's column and scanline incrementally instead of dividing `CycleCount` | 0% | Division by a constant is already a cheap multiply. |

### Headroom

The last profile: the inlined `Apple2Machine.Run` (device ticks, IRQ wiring) 57%, `Apple2Video.ScanCycle` 13%,
`Ay38910.Tick` 6%, the 6502 about 20%.

| Candidate | Exact? | Estimate | Cost |
| --- | --- | --- | --- |
| Lazy catch-up for the AYs: advance them in bulk when read or written | Yes, if each catch-up reproduces the per-cycle counters | Done (P-H5, #375): +19.3% host and +25.3% `RunCycles` with a Mockingboard, in the lazy-chip changes below | Medium: each AY's tone, noise and envelope counters need a closed form, though an AY raises no interrupt. The VIAs' part is done (P-H1, #366: +6.0% with a Mockingboard, in the machine-loop changes below). |
| Cache the AY output, recomputing it only when a tone, noise or envelope state or a register changes | Yes | Done (2026-11-15, kept in the [overnight results](#overnight-results-2026-11-15)); it pays only with a sink attached | Small. |
| Video scan: skip the per-cycle capture in blanking, or batch a scanline | Yes, if the floating bus stays per cycle | Done, in [the Apple II's video, speaker and empty slots](#the-apple-iis-video-speaker-and-empty-slots) | Medium. |

## Debug session at max speed

Measured 2026-11-09 with `speed: "max"` from the SDK ROM sources, reading the speed the frames report after a few
seconds, interleaved three times; Release, unpinned. The bare machines, stepping in a tight loop outside the
session, run the IIe at 32x its clock (32.7 M cycles/s) and the Model I at 35x (62.7 M cycles/s).

| Change | IIe at max | Model I at max | Notes |
| --- | --- | --- | --- |
| Before | 3.4-4.0x | 3.2-3.9x | |
| Sleep only when ahead of the clock | 5.0-5.9x | 4.7-5.7x | Each 10 ms slice slept `Task.Delay(1)`, which Windows rounds up to its 15.6 ms timer tick, so running idled about 60% of the time. |
| Count a line's cycles once per instruction, not per cycle | 12.2-14.4x | 18.9-21.2x | `Execute` hashed the line's path into `_lineCycles` twice a cycle. The same as an experiment with line counting removed. |
| Waiting requests end the slice | unchanged | unchanged | Without the sleep, running retook the lock before requests: a key went from 12 ms to 35 ms, pause from 6 ms to 20 ms. With requests counted and the slice ending for them, a key takes 0.4 ms and pause 3-6 ms. |

### Headroom

The session still runs the IIe at under half of the bare machine's speed. Per instruction it checks breakpoints,
BASIC stops and BRK (a set lookup by filter name), and observes the instruction: its source position, the call
stack, contracts. Per cycle it checks the beam breakpoints and data watches through the target interface. Profile
these before choosing.

| Candidate | Exact? | Estimate | Cost |
| --- | --- | --- | --- |
| Answer "is there a breakpoint here?" from a 64K-bit map (8 KB per address space), falling back to the set only on a hit | Yes | Unknown; likely more than any runtime upgrade | Small; the map must follow every breakpoint, BASIC stop and filter change. |

### A 64 demo with nothing configured (2026-12-03): nothing exact pays

The question was whether the 64 runs faster under the debugger, with no breakpoints, watches or hooks, if the 6502
stepper follows calls only on the cycles that can change the call stack. Measured on main 59bd7f5b, Native AOT
win-x64 Release, affinity `0x50`, Ryzen 7 9700X, in a scratch harness that drives a real `DebugSession` over pipes,
as the tests' `DapTestClient` does: a PAL 64 with *Edge of Disgrace* (`speed: "max"`, `textOnly`, sound off), timed
from 200 to 220 seconds of machine time after power-on, by polling `retro/cycles`, while the demo runs disk 1A.

**The run must be the same every time.** With media skipping on, and still with it off while keys were typed and
the disk swapped as it ran, main measured 4.15-4.19 or 4.42-4.48 MHz from run to run, as the demo was at a
different place by second 200. The harness launches with `diskSpeed: "normal"` and `stopOnEntry`, types
`LOAD"*",8,1` while stopped, inserts disk 1A and types `RUN` at a function breakpoint on `basic:$A480` (BASIC's
main loop, after the load), then clears it. Main then measured 4.04-4.14 MHz across batches, and up to 1.5% apart
within one, so each figure below is three or four interleaved runs against main in the same batch, min-max; a row
measured in two batches gives both batches' runs together.

**A probe must delete the code it removes.** The first probes switched code off behind an `Environment.TickCount` test,
which costs a call of its own; per cycle, it hid 3-4%. Every ceiling below deletes the code outright, except
the last two, gated once per instruction, which therefore understate theirs by an amount not measured.

| Removed (a ceiling, not exact; the last two understate theirs) | Against main |
| --- | --- |
| The stepper's call tracking: `DebugCallStack.Observe` is never called | +4.2% (4.29-4.30 against 4.11-4.12) |
| The stepper's register snapshots and call tracking: `Step` steps, runs the core's `Stepped` with no registers, checks for a stop and returns the opcode fetch | +5% (4.32-4.33 against 4.12) |
| `Prune` alone, which reads each tracked call's return from the stack at every boundary | +1% (4.15-4.18 against 4.11-4.12) |
| `Execute` asking the target for a beam break each cycle (`CycleBreak`), on top of the boundary-once candidate below | +1.3% (4.17-4.20 against 4.12; that candidate alone 4.09-4.12) |
| `Execute` returning to `Continue` on each cycle the VIC-II holds the 6502, likewise (its cycle budget raised to fit) | +3% (4.21-4.25 against 4.12) |
| All of `DebugSession.Observe` per instruction (gated) | +6% (4.28-4.31 against 4.04-4.07) |
| Its source position and line cycles (gated likewise) | +2% (4.13-4.15 against 4.04-4.07) |

Exact candidates, each against main as above. Each is exact by the argument given or by inspection; the
call-stack test below was not run for the first, as it measured slower:

| Candidate | Result |
| --- | --- |
| The stepper observes only cycles that start or end at a boundary, or that fall in an interrupt's pushes, and reads the registers before a cycle only at a boundary (an opcode fetch always starts at one: a cycle RDY holds restores the 6502's state) | 1% slower (4.04-4.08 against 4.11-4.14). |
| `Execute` asks for a beam break only when the target `HasBeam` (the Apple II and the SoftCard through it; the rest keep the default null) | Level (4.12-4.13 against 4.11-4.14). |
| Both | 1% slower (4.07-4.10 against 4.11-4.14). |
| `Execute` reads the boundary once per cycle, resolves the SoftCard view once per call, and counts the Z80's tail only while there is one | Level (4.09-4.12 and one run of 3.90, against 4.05-4.12). |
| Each statement keeps its `DebugPosition` at its first byte, rather than allocating one per instruction | 1% slower (4.08-4.10 against 4.12-4.13). |
| That, and the 64's `ReadArea` returning kept boxes rather than boxing the area per lookup | Level (4.10-4.12 against 4.12-4.13). |

Leaving the held cycles in `Execute`, +3%, is not exact as it stands: `Continue` observes
scripted input and console capture at every return from `Execute`, held cycles included, so they would be seen at
other cycles.

Why nothing exact pays: at this size the work removed is not what moves the speed. `DebugCallStack.Observe` still
called but returning at once measured 3.3% *slower* than main by medians (3.95-3.98 against 4.11-4.12), where removing
the call measured 4.2% faster. The likeliest cause is how Native AOT compiles and places the code around the inlined
machine step, which a change of a few percent in this loop moves; it is not isolated. Either way, the ceilings
above are not budgets that an exact change can claim piece by piece, and a 1-2% result from one build may not hold
across builds. An EventPipe profile of the same run under JIT pointed at contracts and the list of pending contract
calls; contracts off (`checkContracts: "off"`) measured level, so trust only interleaved AOT runs.

What could pay is a different shape rather than less work per cycle: running more than one instruction per
`Execute`, or the held cycles within it, with the checks `Continue` makes at every return hoisted, which changes
when scripted input, console capture and requests are seen and needs its own exactness case. For any change to the
stepper, the exactness check is a test that compares the call stack at every boundary with a tracker observing
every cycle, over each 6502 machine's boot; one was written for the stepper candidate above but not run, as the
candidate measured slower.

### Debug targets on `MachineDebugTarget` and per-CPU steppers (D1, 2026-11-30)

D1 moved the machines' debug targets onto one base, `MachineDebugTarget<TStepper>`, with a stepper struct per kind of
CPU (#351 the Z80s, #355 the 6502s, #360 the 6809 and 8080s). Everything is generic only over structs, each machine
reaching its CPU through a per-machine `Core` struct: a first version generic over the machine classes halved the
Model I's `RunCycles` under JIT (105 → 57 MHz), as .NET shares code across reference-type arguments.

Desktop `--benchmark` (MHz, higher is better), Native AOT win-x64 Release with the checked-in
`Apple2-win-x64-net11.mibc` profile, two runs per side, the mean of each; `StepCycle` is the debugger's traced
stepping, `RunCycles` the untraced run and host the run at max speed.

The Z80 targets (#351), `--benchmark 0.5`, origin/main 3c5f4a5b → the branch, both runs shown:

| Machine | StepCycle | RunCycles | host at max speed |
| --- | --- | --- | --- |
| TRS-80 Model I | 47.3, 47.4 → 55.4, 55.9 | 75.9, 75.4 → 76.2, 76.1 | 75.1, 70.8 → 72.4, 71.0 |
| TRS-80 Model II | 19.2, 19.2 → 20.5, 20.5 | 21.6, 21.8 → 23.0, 22.8 | 21.4, 21.3 → 22.4, 22.4 |
| TRS-80 Model III | 44.2, 44.2 → 48.9, 48.7 | 63.1, 61.9 → 61.0, 61.1 | 60.7, 60.1 → 59.8, 59.6 |
| Kaypro II | 28.0, 28.5 → 30.0, 30.4 | 33.0, 32.9 → 32.8, 32.8 | 32.3, 32.5 → 32.0, 32.4 |

Under JIT the Model III's `RunCycles` measured 42–54 MHz against 108: in a 0.5 s run main's loop never left its
Tier1-OSR build, while the stepper's was promoted to a full Tier1 build whose profile-guided inlining of the bus was
slower. With `DOTNET_TieredPGO=0` both measure about 60 MHz, and AOT is at parity apart from the Model III's `RunCycles`
and host rows, 1–2% slower.

The 6502, 6809 and 8080 targets (#355 and #360 together), `--benchmark 1`, origin/main 4947e760 → the branch, load 3%,
with the shipped profile and with none (`-p:RetrocorePgoProfile=`):

| Machine | StepCycle, profile | StepCycle, none | RunCycles, profile | host, profile |
| --- | --- | --- | --- | --- |
| Apple-1 | 64.0 → 57.4 (−10%) | 56.3 → 51.2 (−9%) | 86.3 → 82.5 | 81.2 → 79.9 |
| PET | 36.5 → 33.8 (−7%) | 33.5 → 31.8 (−5%) | 44.1 → 44.2 | 43.3 → 43.0 |
| VIC-20 | 18.7 → 18.0 (−4%) | 17.2 → 16.3 (−5%) | 23.9 → 23.8 | 23.1 → 23.1 |
| BBC Micro | 14.2 → 13.6 (−4%) | 13.9 → 13.7 (−2%) | 17.6 → 17.2 | 17.4 → 17.3 |
| Atari 800 | 7.9 → 7.7 (−2.5%) | 7.8 → 7.7 (−1%) | 9.1 → 9.1 | 9.1 → 9.1 |
| CoCo | 23.3 → 23.2 | 23.8 → 23.1 (−3%) | 30.6 → 31.7 (+4%) | 30.1 → 31.3 |
| Altair | 43.4 → 42.4 (−2%) | 43.8 → 42.1 (−4%) | 76.5 → 76.3 | 74.1 → 74.3 |
| TRS-80 Model 100 | 36.5 → 33.6 (−8%) | 36.4 → 33.3 (−9%) | 60.6 → 59.1 (−2%) | 58.4 → 58.0 |

Traced stepping was 2–10% slower, as much with no profile as with the shipped one, so it is the steppers' code and not
the profile's; the run paths were at parity. One attempt, a single local copy of the core in `Step` and `Run`, made the
PET 13% slower and was reverted. #363 then removed the three real calls JIT disassembly showed in each traced cycle: the
stepper's `Step` and the 6502's stop check now inline, and the 6502's `FetchedOpcode` comes from the `LastCycle` already
read. Traced `StepCycle`, `--benchmark`, load 5%: before the steppers (4947e760) → main (15bd037c) → #363:

| Machine | before the steppers | main | #363 | dip recovered |
| --- | --- | --- | --- | --- |
| Apple-1 | 64.5 | 58.1 | 62.4 | 67% |
| PET | 36.0 | 33.8 | 34.9 | 50% |
| VIC-20 | 19.0 | 18.2 | 18.8 | 75% |
| Altair | 43.6 | 42.2 | 44.4 | all, +2% over before |
| CoCo | 23.7 | 22.5 | 23.0 | 40% |
| TRS-80 Model 100 | 36.6 | 33.9 | 34.7 | ~32% (its "before" predates #359's screen drawing, so approximate) |

The BBC Micro (+1%) and Atari 800 (level) compare with main only, as #356 sped both up after 4947e760. What remains on
the CoCo and Model 100 (a 6809 and an 8085), 2–3% on the debugger's path only, is one processor call per cycle (their
`FetchedOpcode`, not inlined) and building the call frames when an instruction completes. The Desktop PGO profile was
not refreshed for any of these: the refresh is the last item of the D1 rollout.

## .NET 11

Migration and initial measurements completed 2026-11-14. Runtime libraries target `net10.0;net11.0`;
executables and tests target only `net11.0`, using the .NET 11 SDK and C# 15. The build-only generator remains
`netstandard2.0`. Release AOT favors speed and requires x86-64-v3 on x64. The candidates below began as the
2026-11-12 investigation proposal; measured results follow.

### .NET 11 baseline, 2026-11-14

These are pre-emulator-optimization measurements on the 9950X3D, normal priority, affinity `0x50`.
Desktop uses its real host and visible window at Max; the AppleSoft program loops over `SIN` and `STR$`
and prints a progress dot after each 1,000 iterations. Sound and fast disk are off for this workload.

| Workload, millions of emulated cycles/s | JIT | ReadyToRun | Native AOT |
| --- | --- | --- | --- |
| Desktop host, idle BASIC, no window | 44.79 (44.17-45.13) | 43.87 (43.79-45.33) | 37.32 (36.84-37.41) |
| Desktop visible window, AppleSoft | 34.51 (34.39-34.69) | 36.87 (36.43-37.53) | 33.29 (31.92-33.56) |
| CPU only, original 76-cycle RAM mix, NMOS | 170.64 | 170.82 | 152.11 |
| CPU only, original 76-cycle RAM mix, WDC 65C02 | 165.28 | 166.05 | 151.01 |
| CPU only, original 76-cycle RAM mix, Rockwell 65C02 | 164.05 | 165.46 | 151.03 |

Values are medians of three samples, with observed min/max for Desktop. Each headless path runs
204,096,768 cycles after 500,000 settling cycles. Visible-window samples measure all cycles over the
actual settled interval (at least 15 seconds), rather than the old smoke runner's final one-second
speed snapshot. CPU samples execute 760,000,000 cycles, validating the exact end state outside timing.
JIT and R2R retain normal tiering/dynamic PGO; hot R2R methods may therefore be replaced by JIT code.
All publishes are self-contained win-x64. Startup is reported separately in the raw window logs.

`tools/Measure-IIePerformance.ps1` measures already-published builds without building alongside a timing.
Raw baseline results and isolated binaries are under `artifacts/iie-overnight`; the preserved .NET 10
reference is under its `baseline10` directory. The old .NET 10 visible-window figures were final-second
snapshots, so they are not interchangeable with these whole-interval measurements.

The migrated solution builds both library TFMs with no warnings. The .NET 11 tests initially pass
41 AppleSharp and 2,227 main-suite cases, with 187 optional/external cases skipped. Missing external
cases are not counted as correctness certification for changes to those subsystems.

### Overnight results, 2026-11-15

The final Windows x64 Desktop publish uses `OptimizationPreference=Speed`, x86-64-v3, and an instrumented
application profile collected from equal-cycle math/string, graphics, and active stereo Mockingboard
workloads. Its profile and provenance are in `src/Retrocore.Desktop/Profiles`. The profile converter is
built from pinned runtime v11.0.0 sources, not an unavailable NuGet tool. Reproduce with
`tools/Build-PgoTool.ps1` and `tools/Update-DesktopPgoCorpus.ps1`.

| Final emulated MHz, median of three processes | JIT | ReadyToRun | Native AOT |
| --- | --- | --- | --- |
| Desktop host, idle BASIC, no window | 50.46 (49.47-50.72) | 50.13 (49.79-50.53) | 51.63 (50.86-52.27) |
| Visible Desktop, AppleSoft math/string loop | 40.56 (38.77-40.72) | 40.76 (39.12-41.18) | 47.49 (45.71-47.76) |
| First visible frame, median milliseconds | 1,194 | 598 | 275 |

R2R retains normal tiering/dynamic PGO; hot methods can become JIT code. Its startup improvement is
clearer than its steady-state difference. The display's behavior changed during the session: early
callbacks were about 135 Hz; late callbacks were about 75-90 Hz with roughly 33 ms p99. The preserved
.NET 10 app shows the same late behavior. Do not attribute the entire early-to-late visible-window delta
to optimizations. Paired pilots below and matched headless work establish the individual wins.

Isolated headless controls, unchanged emulator algorithm, normal priority/affinity `0x50`:
.NET 10 original AOT 34.50 MHz; .NET 11 blended/base 35.53; .NET 11 speed/base 37.41
(one 34.70 outlier); .NET 11 speed/v3 37.36. Runtime migration alone is a small part of the final result.
Explicit host-native ISA gives no repeatable advantage over v3.

#### Kept

| Change | Evidence |
| --- | --- |
| Precompute immutable per-frame scan offsets, visible-cell indices, mixed-text regions | Three paired AOT product runs: 33.15/32.13/28.99 -> 36.75/36.16/35.65 MHz. No scan or floating-bus fetch skipped. Existing mixed-mode test rejects a deliberately wrong boundary. |
| Inline the 6502 public per-cycle wrapper | Paired actual Desktop gain about 5%. Full Native AOT BDN: 6.642 -> 5.784 ns NMOS, 6.652 -> 6.135 WDC, 6.649 -> 6.168 Rockwell; no allocation. BDN uses host-native ISA; shipping application pilots separately use v3. |
| Instrumented application PGO | Paired AOT product 37.29/38.13/37.26 -> 47.38/46.16/45.60 MHz. Graphics, speaker, and Mockingboard holdouts improve. Compiler input, nonempty edge/type data, and native execution verified. |
| Cache AY output, invalidate only on amplitude-relevant changes | Active stereo tone workload: about 17 -> 24 MHz, then about 23 -> 25 MHz after dependency-aware invalidation. Every counter/LFSR still advances at its original clock. 50 chip/audio tests, including long recordings, pass. New test rejects deliberately stale output. |
| Broaden PGO to graphics and active audio | No target regression; active audio improves further to about 26-27 MHz. Shipping profile generation uses the same reproducible corpus. |

#### Rejected

| Candidate | Why rejected |
| --- | --- |
| Cache the scanned flash phase by absolute clock block | -4.3%/-0.2% product results; reverted. |
| Cache exact rendered rows | -1.4%/+0.7%, no gain for about 0.5 MB extra state per machine; reverted. |
| Inline a separate already-captured-cycle guard | +2.2%/+1.4%/-0.7%, overlapping ranges; reverted. |
| Pack scan-position entries into uint | Consistently about 0.7% slower; keep named tuple mapping. |
| Outline complex Cxxx dispatch to inline RAM/ROM reads | Fresh-profile product +5.1%/+3.9%/-0.3%, below gate with overlap; reverted. |
| Cache opcode execution groups/store/modify flags | All vectors pass, but promising short results do not survive full BDN: NMOS about 3% slower, CMOS only 2-3% faster; product neutral/slightly worse. Reverted including private snapshot fields. |
| Value-type Apple II bus adapter | Fresh AOT+PGO product has no gain; reverted all public generic/API changes. |
| Ryzen-native ISA | -1.4%/+0.4%/-0.5%, no repeatable gain over v3. |

#### AppleWin: matched work, not the screenshot's score

An external, licensed AppleWin v1.32.0.0 harness uses its real CPU, paging, soft switches, and NTSC renderer.
It has no UI presentation or outer disk/audio scheduler. It remains under ignored artifacts, never copied
into MIT production sources.

For 256 finite pairs of genuine AppleSoft ROM expression evaluations (25,396,270 cycles), every implementation
produces the same completion count, result bytes, DONE marker, PC/registers, and full-memory hash. The CPU
status B bit is normalized because AppleWin synthesizes it as set. Six warm samples across three processes:

| Headless finite work | Emulated MHz |
| --- | --- |
| AppleWin CPU + NTSC | 49.70 |
| Retrocore JIT, complete IIe step/device path | 49.88 |
| Retrocore R2R, complete IIe step/device path | 50.82 |
| Retrocore AOT, complete IIe step/device path | 56.68 |

This is about a 14% AOT win for this workload, **not a blanket claim over AppleWin's stock UI or games**.
Our lookup/raster-history renderer and AppleWin's continuously generated composite NTSC pixels do different
video work. Existing Retrocore functionality and per-cycle observability are preserved.

The CPU-only synthetic program remains much faster in AppleWin: 1,300.78 MHz against Retrocore AOT 167.16,
JIT 161.96, R2R 160.88. Both run the same initial RAM and actual warmup/work cycles and end at the same state.
AppleWin dispatches complete instructions and adds their cycle costs; Retrocore executes each cycle, dummy
access, signal check, resumable phase, and observable bus record. Closing that gap requires a substantially
different exact core, not retargeting or dropping accuracy. This investigation explains the current gap;
it does not prove a future exact implementation cannot improve it.

Final validation: both library TFMs build with zero warnings; .NET 11 has 41 AppleSharp and 2,229 main tests
passed, 187 optional/external skips; all 7,660,000 6502 bus-vector cases and functional/signal gates pass.
Native validation across all cores/machines, 14 DAP scripts, extension compilation, and 111 extension tests
pass. Both old and new AOT keep 1.000x, type 42, and play idle speaker audio without underruns in a matched
late normal-speed check. ARM64's evaluated configuration has neither the x64 ISA nor the Windows profile;
other-OS runtime execution was not available locally.

### MAME follow-up, 2026-11-15 evening

Stock Windows x64 MAME 0.289 (`mame0289`), enhanced IIe (`apple2ee`, WDC W65C02), normal priority,
affinity `0x50`, no debugger, empty peripheral slots for the finite/synthetic tests, extended 80-column
auxiliary RAM. All four motherboard/keyboard/character ROM hashes match MAME's expected set. The same
preserved Retrocore and external AppleWin benchmark binaries above were rerun, not rebuilt or optimized.

| Same validated work, emulated MHz | MAME | Retrocore AOT | Retrocore R2R | Retrocore JIT | AppleWin CPU + NTSC |
| --- | --- | --- | --- | --- | --- |
| Finite AppleSoft, headless | 72.18 | 56.62 | 50.14 | 48.98 | 49.28 |
| Synthetic mix, complete machine path | 81.43 | 57.28 | 53.23 | 51.17 | 51.15 |

The finite input completes 256 pairs / 512 genuine ROM expression evaluations. MAME's fixed-duration
timer advances exactly 25,396,270 CPU cycles; its PC, A/X/Y/SP/P (normalizing only the status B convention)
and complete RAM/ROM-image hash match the prior reference. The synthetic input uses exactly 10,000,001
warmup and 1,000,000,001 measured cycles and also matches registers and RAM. The MAME driver uses WDC
rather than Retrocore's enhanced-IIe Rockwell variant; these workloads exercise their common instructions.

Five finite MAME processes were interleaved with five processes per Retrocore deployment mode (three
samples each) and five AppleWin samples. One initial MAME sample was 48.89 MHz; the other four were
71.95-73.61 MHz. Three separate confirmation runs were 70.21-71.79 MHz. The table retains the original
five-sample median, not a selectively trimmed result. Retrocore AOT's 15 samples range 53.05-57.83 MHz.
The synthetic MAME range is 81.31-81.68 MHz; AOT is 57.07-57.37 MHz. These are observed ranges, not
confidence intervals. MAME is about 25-27% faster on the finite program and 42% on the synthetic full-machine
path. No isolated MAME CPU-only result was measured; `-video none` is not a CPU-only core benchmark.

For MAME, a Lua driver installs the original image, resets CPU state outside timing, and uses the stock
`emu.osd_ticks` monotonic host clock. A completion-address tap discovers and validates finite completion
during an untimed warmup; it is removed before the retained fixed-cycle measurement. There are no Lua
per-instruction callbacks or debugger hooks in the timed work. The exact CPU counter is read only after
the timeslice ends, avoiding stale in-slice counters. Host-process startup and completion-loop tails are
not the performance denominator.

Headless MAME disables host presentation/audio, not emulated video: runtime render metadata confirms a
non-hidden target with one visible screen and no frameskipping, consistent with the tagged screen-update
source. Pixel-generation models still differ among the three emulators.

#### The actual DOS-booted Desktop scenario

The original SDK DOS disk and looping `SIN`/`STR$` program were also run unchanged. MAME settles for 15
emulated seconds, validates the title, then measures 600 emulated seconds and verifies progress dots.
Retrocore Desktop uses its full settled wall-clock measurement and the same disk, sound off and fast disk
off. Three runs were interleaved, with MAME's normal accelerated Windows D3D renderer, windowed 1120x768,
no vsync wait, and frameskip zero.

| Same running AppleSoft program | Median MHz | Observed range |
| --- | --- | --- |
| MAME, no host presentation | 76.79 | 76.25-76.83 |
| MAME, visible D3D window | 47.39 | 46.83-47.96 |
| Retrocore Desktop AOT, visible window | 47.87 | 47.68-48.02 |

The visible ranges overlap: **no demonstrated Desktop throughput winner**. The presentation policies are
not identical: MAME processes emulated screen frames while Retrocore publishes at the display's request
rate (about 120 callbacks/s here). A separate MAME GDI finite-work control reaches only 13.09 MHz; it is
not used as the primary UI comparison because it is not the normal accelerated renderer.

All commands, original Lua/PowerShell measurement drivers, binary/input identities, raw logs, expected
state exports, render checks, and aggregate JSON are retained under `artifacts/mame-performance`.
Third-party firmware and downloaded MAME source excerpts stay outside tracked source. No emulator code,
publish settings, or training workloads were changed, so the bundled PGO profile was not refreshed.

### Independent exact optimizations, 2026-11-15/16

These are original changes derived from Retrocore's existing implementations and tests. **No MAME
implementation, tables, templates, translations, or GPL dependencies were copied or introduced.** The stock
MAME executable was used again only as an external measurement subject.

The investigation retained four changes:

| Change | Mechanism and acceptance evidence |
| --- | --- |
| Direct 6502 continuations | Select a handler at opcode fetch and retain the next memory microstep in the CPU execution state, instead of repeatedly classifying the instruction and addressing phase. Branches, jumps, stack operations and data tails use their existing semantics. Full native CPU throughput improves 14-16%; snapshots, RDY, RESET, interrupts and every bus cycle remain observable. |
| Exact stopped Disk II fixed points | When two sequencer half clocks leave the complete sequencer state and latch unchanged, with the motor stopped, no pulse pending and no write-protection dependency, reuse that proven result. Controls, input changes, resets and half clocks invalidate it. Motor-off countdowns still advance every cycle. AOT Desktop pilot: 47.39 -> 53.96 MHz. |
| Deferred muted audio clock | With no sink, count discarded cycles modulo the CPU clock period. Reconcile the exact fractional sample phase before changing sinks; reset clears the debt. Both public tick overloads retain identical PCM after attachment. AOT Desktop pilot: 52.95 -> 58.14 MHz. |
| Small active-drive clock wrapper | Inline the fractional accumulator and enter the unchanged bit-cell loop only when at least one cell is due. Multiple cells per half clock, weak bits, writes, rotation and live media lookups remain unchanged. Active-disk Desktop pilot: 26.75 -> 28.84 MHz. |

No public API was removed or changed. There is no approximate mode, instruction-at-once bus replay,
skipped video scan or omitted device counter.

#### Final product measurements

Release, .NET 11.0.100, Windows x64, Ryzen 9 9950X3D, normal priority, affinity `0x50`.
Original and final executables are isolated and interleaved, with three processes per row. Original-source
controls are verified against the `cac72e8` Git blobs; original/final AOT each use freshly trained corpus PGO.
The visible math/string workload is the same DOS-booted AppleSoft program, Max speed, sound and fast drives
off. Each visible sample measures the complete settled interval, not a final-second snapshot.

| Emulated MHz, median (observed min-max) | Original | Final | Gain |
| --- | --- | --- | --- |
| Visible math/string, JIT | 39.17 (35.67-40.42) | 45.24 (44.06-48.61) | 15.5% |
| Visible math/string, R2R | 40.32 (36.50-40.65) | 49.70 (43.61-49.80) | 23.3% |
| Visible math/string, AOT | 45.26 (45.22-46.52) | 56.92 (56.88-57.64) | 25.7% |
| Visible graphics, AOT | 44.35 (42.92-44.64) | 55.03 (54.69-56.89) | 24.1% |
| Active stereo Mockingboard, AOT | 25.73 (25.56-25.93) | 29.40 (28.95-29.54) | 14.3% |
| Continuously rotating/read disk, AOT | 25.93 (25.88-26.08) | 29.53 (28.56-29.88) | 13.9% |
| Headless idle BASIC, JIT | 49.45 (49.30-50.36) | 50.78 (47.49-51.34) | inconclusive |
| Headless idle BASIC, R2R | 48.91 (48.64-50.18) | 50.76 (50.71-51.41) | 3.8% |
| Headless idle BASIC, AOT | 52.21 (51.87-52.36) | 55.26 (55.06-55.60) | 5.8% |

The active-disk scenario is a separate original AppleSoft program that continually enables the motor and
reads its latch; it cannot benefit from the stopped-controller shortcut. Graphics and Mockingboard are
broader product checks, not unseen training inputs. R2R retains normal tiering and dynamic PGO.

First-frame startup has no demonstrated improvement: JIT medians 1,314 -> 1,352 ms, R2R 628 -> 683 ms,
AOT 333 -> 341 ms. Ranges overlap substantially, including a 618 ms final AOT sample. These startup
measurements are separate from steady-state throughput and are not an optimization claim.

#### Core and exact-work controls

Full BenchmarkDotNet jobs, zero managed allocation per cycle:

| CPU variant | Original native ns/cycle | Final native ns/cycle | Original JIT ns/cycle | Final JIT ns/cycle |
| --- | --- | --- | --- | --- |
| NMOS 6502 | 5.757 | 4.966 | 4.934 | 4.213 |
| WDC 65C02 | 5.708 | 4.994 | 4.757 | 4.068 |
| Rockwell 65C02 | 5.681 | 4.991 | 4.777 | 4.141 |

The native core reaches about 200-201 million cycles/s instead of 174-176 million. At the reported
4.29 GHz nominal host clock, that is approximately 21.3-21.4 rather than 24.4-24.7 host cycles per
emulated cycle; actual turbo clock was not measured. BDN uses host-native x86-64-v4, while the shipping
Desktop remains x86-64-v3. These are separate measurements.

A mixed-toolchain BDN run encountered a concurrent assembly-weaver file lock; its incomplete rows are not
accepted. It also contained an original Rockwell native result of 9.129 ns that did not reproduce.
Complete serial jobs produced the table above. All initial and confirmation logs remain available.

The finite 512-expression AppleSoft image still executes exactly 25,396,270 cycles and produces the
same registers and complete memory hash
`3172094CE1F0539B318C99CE41806672AC3CE985A36F8E366F3C929853A5C50E`.
With application PGO explicitly wired to the native validation host, nine samples across three
interleaved processes improve from 56.51 to 59.91 MHz (ranges 55.05-57.49 and 57.63-60.89).
The ordinary validation host does not automatically consume Desktop PGO; its separate unprofiled
control improves 44.66 -> 48.39 MHz and must not be mixed with profiled figures.

An original ROM-resident bank-switch stress image also matches its complete 59,000,000-cycle budget,
PC/registers and memory hash. Final unprofiled throughput is 51.29 MHz against 47.02, avoiding the
page-cache regression described below.

#### Fresh visible MAME check

Three more paired processes use the same unchanged stock MAME 0.289 executable and original Lua
measurement driver, same disk, D3D window and presentation settings as the previous comparison.
MAME measures 613,080,000 actual CPU cycles per run after boot; Retrocore measures its full settled
15-second window interval. Both programs verify title and continued progress.

| Same DOS-booted math/string program | Median MHz | Observed range |
| --- | --- | --- |
| MAME, visible D3D | 53.76 | 53.63-53.88 |
| Final Retrocore Desktop AOT | 57.83 | 57.45-59.04 |

Retrocore is about 7.6% faster in this paired visible scenario. This is **not a blanket CPU, headless,
game or video-accuracy win**: rendering models and presentation policies still differ. The newly measured
MAME rate also differs from the earlier evening's 47.39 MHz, illustrating why fresh paired controls matter.
This round does not establish a headless win over MAME.

#### Rejected alternatives

| Experiment | Why not retained |
| --- | --- |
| Flatten only the existing addressing-mode/phase switch | All 98 original CPU gates pass, but only 1-3% core improvement. |
| Memory-only continuations and redundant-phase removal | Marginal product gain; superseded by complete direct handlers, not retained as parallel implementations. |
| Put fetch/system sequences through the continuation jump table too | All expanded CPU tests pass, but the core becomes 2-3% slower than the better continuation structure. |
| Combine opcode metadata and continuation into one tuple table | Correct, but native throughput regresses; retain separate arrays. |
| Cache every low-RAM page's read/write bank | Promising normal Desktop pilot, but rapid bank switching falls from about 47 to 11 MHz because each switch refreshes hundreds of references. Rejected despite the favorable primary workload. |
| Compact bank bitmaps or selectively updated bank references | Avoid the severe switch regression but add no repeatable >=5% product benefit; compact references finish only 2.2% ahead with overlapping ranges. Original bus restored. |
| Resolve video fetch bases/masks when switches change | Video/banking tests pass, but fresh-PGO Desktop drops roughly 47-49 -> 40-41 MHz. Reverted exactly. |
| Cache drive bit intervals, reuse track length and avoid common-case modulo/no-op write stores | Final five-pair active-disk gain is only 4.2%, with overlap. Reverted all arithmetic/state changes; only the separately validated small clock wrapper remains. |
| Resolve the immutable high-ROM view at card/switch changes | Banking tests and exact finite output pass; cheap native screen gains only about 1.3%. Reverted before expensive profiling or product confirmation. |

Stop here for this round: additional changes would revisit rejected mechanisms or need a larger
opcode-specific/generated-core or event-driven-device redesign. Those remain research directions,
not measured gains or claims that exact emulation has reached a fundamental limit.

#### Correctness, PGO and reproduction

The solution builds both library TFMs with zero warnings. .NET 11 has **2,313 main-suite plus 41 AppleSharp
tests passed**, with 187 optional/external cases skipped, not certified. All 7,660,000 processor bus vectors
and functional/signal gates pass. Native validation passes for all cores/machines supported by its host.
The expanded CPU/audio/controller gate has 154 passing cases and no skips. New tests reject deliberate
faults in RESET continuation clearing, unlatched write protection, muted sample phase and multi-cell
disk-clock handling.

Fourteen live DAP drivers complete; optional Altair BASIC images are absent. The Pascal driver has no
available disk fixture and is not certified. Normal-speed original/final speaker checks preserve typing
`PRINT 6*7`, approximately 1.000x clock rate and open audio. All three final runs have zero underruns;
two original checks report one startup underrun, so no universal zero-underrun baseline is claimed.

The shipping binary profile **and its generated provenance were refreshed together** with the existing
math/graphics/Mockingboard corpus scripts. Instrumented-method counts are 777/783/801. Actual compiler
arguments contain the shipping `--mibc`, `--Ot` and `--instruction-set:x86-64-v3`. The same final source
with old/new profiles measures 54.93 -> 59.15 MHz in three separate paired Desktop runs, supporting
the refresh rather than merely assuming the old data remains effective.

Raw logs, blob-verified original-source controls, isolated publishes, native compiler response files,
instrumented profiles, negative controls and machine-readable final measurements are under
`artifacts/independent-iie`. The temporary MSBuild control imports substitute preserved original
sources only when explicitly requested; ordinary builds use the final source tree. No shipping build
settings or training workloads were changed. No commits or pull requests were created in this round.

### Active devices at Max speed, 2026-11-28

Visible Windows x64 Desktop Native AOT, Release .NET 11.0.100, Intel Core Ultra 7 270K Plus,
affinity `0x50`, Fast Drives off, base `473544ce`. The disk workload keeps the motor running and
polls the Disk II latch; the two controls are active stereo Mockingboard and AppleSoft math/string.
The retention gate was at least 5% on the target without a greater than 3% control regression.

| Candidate | Outcome |
| --- | --- |
| Cache the AY periods on register writes | Rejected: the two Mockingboard pairs were 26.856 → 26.664 and 26.920 → 25.683 MHz. |
| Separate spinning Disk II from stopped-state bookkeeping | Rejected: 25.810 → 26.579 MHz (3.0%) in three pairs. |
| Precompute the two Disk II read half-clocks when neither reaches a bit-cell boundary | Real disk win, not retained: the initial layout slowed the math control. Keeping the stopped path small fixed math, but the Mockingboard regression persisted even with freshly trained application PGO. |

Final medians across three interleaved runs per build:

| Workload | Main with bundled PGO | Paired Disk II with bundled PGO | Same change with fresh PGO |
| --- | ---: | ---: | ---: |
| Disk II motor on / latch reads | 26.641 MHz | 31.706 MHz | 32.085 MHz (+20.4% vs main) |
| Active stereo Mockingboard | 26.983 MHz | 25.499 MHz | 25.948 MHz (−3.8%) |
| Math/string | 54.932 MHz | 56.077 MHz | 56.567 MHz (+3.0%) |

The paired path was limited to read clocks with neither an incoming pulse nor a cell due. Commands that
sample live write protection or the input latch and all write clocks still ran the original sequencer.
Native ETW captured the workloads but did not resolve AOT method names on this host. The separately
profiled JIT run pointed to disk sequencing on the disk workload and the audio mixer and AY tick when
Mockingboard was active. Investigate the mixer next, preserving exact stereo PCM and its sample phase;
don't treat the disk-only gain as an overall emulator gain. Production code and the bundled profile
were left unchanged in this round.

A follow-up booted the same ten-line stereo program into ROM BASIC via slot 7, with no Disk II firmware,
and repeated the DOS control using the same three saved AOT binaries. The diskless median was
26.868 MHz on main, 26.927 MHz with the change and bundled PGO, and 25.694 MHz with refreshed PGO;
the DOS control was 26.779, 26.364, and 25.865 MHz respectively. The refreshed build slows down
without Disk II installed, ruling out the stopped sequencer as a necessary cause of that slowdown.
The same-profile difference was smaller in this follow-up than in earlier runs, and the evidence
does not identify the responsible native code site.

#### Retained active-device optimization and PGO follow-up

A four-way crossover on `473544ce` separated the code interaction from a refresh alone. Diskless stereo ran
at 26.894 MHz on the bundled main build and 26.639 MHz on main with fresh PGO from the same three workloads.
The disk patch alone ran at 26.923 MHz with bundled PGO, but 25.873 MHz with its own freshly trained profile.
A refresh alone therefore does not account for the regression. Native ETW decoded with local matching PDBs
showed cost moving among hot methods, not a steady-state call into a spinning or stopped sequencer.

The retained source keeps the Disk II read-pair fast path and also inlines the AY's small input-clock divider.
Only every eighth clock calls the unchanged tone, noise, and envelope code. Reset, IRQ timing, register writes,
and PCM production are unchanged. The Disk II path advances two clocks together only when no pulse is pending,
neither clock can reach a bit cell, and the PROM reads no live input. The original half-clock path still handles
all other cases. Both 13- and 16-sector SDK sequencers produce identical latches, rotation and written media
against individual clocks; stereo PCM is bit-identical against the old build at three rates.

The three-workload refresh still missed the math control (−3.15%). Adding a fourth equal-cycle workload with
genuine sustained Disk II activity to the existing math/graphics/stereo corpus passed the product gate.
The shipping profile and provenance were refreshed together. Medians from three interleaved pairs in visible
Windows x64 Native AOT Desktop at Max, Fast Drives off, affinity `0x50`:

| Workload | Main | Retained build | Change |
| --- | ---: | ---: | ---: |
| Disk II motor on / latch reads | 26.609 MHz | 31.093 MHz | **+16.85%** |
| Active stereo Mockingboard | 26.902 MHz | 26.547 MHz | −1.32% |
| Stereo with no Disk II firmware | 27.035 MHz | 26.633 MHz | −1.49% |
| Math/string | 55.018 MHz | 55.959 MHz | +1.71% |
| Graphics | 51.452 MHz | 52.256 MHz | +1.56% |

The controls are within the 3% limit; the result is a disk workload gain, not an overall speedup claim.
Future profile refreshes should be staged first and evaluated independently from the source patch, with
sustained active-device controls rather than idle BASIC alone.

#### Media-speed change: staged PGO refresh

The media-speed and Desktop execution changes triggered a refresh assessment. An initial 13.17/13.78 MHz
comparison is **invalid**: a compiler response file was overwritten, so both builds' profile inputs cannot
be established. Do not use it as evidence.

With isolated compiler output, verified `--mibc`, `--Ot` and `x86-64-v3` arguments, and affinity `0x50`,
three interleaved visible AppleSoft runs on an intermediate source revision gave these rates:

| Source / profile | Median MHz | Observed range |
| --- | --- | --- |
| Baseline / bundled | 20.689 | 18.034–20.911 |
| Changed / bundled | 19.820 | 18.936–20.409 |
| Changed / staged candidate | 19.677 | 19.225–21.096 |

After the PET pulse-view guard, three fresh interleaved pairs measured 24.893 MHz (23.833–26.577) for the
baseline and 26.156 MHz (15.938–26.492) for changed source with the bundled profile. These runs precede the
final media-default validation change. All ranges overlap on a contended shared machine, so neither
comparison establishes a source or profile effect.

The final source was then trained with all four workloads, producing 956/927/972/922 instrumented methods
for math, graphics, Mockingboard and active disk. The staged merged profile's SHA-256 is
`94CFE55844E748C0B44BAE31E4F66F352334D9B658040CEE0D198E7E79BBE9A4`. With compiler inputs verified
separately, three interleaved final-source AppleSoft pairs gave 27.297 MHz (22.677–27.334) with the bundled
profile and 22.630 MHz (22.243–27.426) with the candidate. The rates drifted during the run and overlap;
they do not establish a profile effect.

Single early graphics, active-disk and Mockingboard runs reached their workload's title and progress, but
do not establish profile performance, correct rendered pixels or audible sound. Normal-speed checks opened
speaker and Mockingboard audio and typed `42`; one speaker run had no reported underruns, while the others
reported 2–8. The bundled profile and provenance remain unchanged: repeat the complete product matrix on
a quiet machine before accepting a staged refresh.

On PR #327's head (`45916df2`), on a quiet Windows 11 Ryzen 7 9700X, the four-workload corpus trained 929/957/957/936
instrumented methods (math, graphics, Mockingboard, active disk). The staged merged profile's SHA-256 is
`978781943C34E3095C9D3CB648044779F25F7262E0499929EAAF4BCCB7E3CF38`. Both Native AOT Desktop builds of the same
source were checked for `--mibc` (the bundled `76714CE9…` and the candidate), `--Ot` and `x86-64-v3`. Three
interleaved `--benchmark 5` runs per build and workload at affinity `0x50` all reported that RunCycles ends where
stepping does. Medians, bundled → candidate:

| Workload | Host at max | Debug RunCycles | Debug StepCycle |
| --- | ---: | ---: | ---: |
| Math/string | 64.25 → 65.67 MHz (+2.2%) | 65.43 → 66.58 (+1.8%) | 35.85 → 35.61 (−0.7%) |
| Graphics | 61.52 → 62.71 (+1.9%) | 63.23 → 62.90 (−0.5%) | 37.95 → 38.46 (+1.3%) |
| Active stereo Mockingboard | 34.07 → 34.23 (+0.5%) | 34.05 → 34.51 (+1.4%) | 23.56 → 23.68 (+0.5%) |
| Disk II motor on | 40.21 → 39.94 (−0.7%) | 40.17 → 40.47 (+0.7%) | 25.65 → 25.78 (+0.5%) |
| PET 4032 at BASIC | 42.70 → 42.24 (−1.1%) | 43.11 → 41.38 (**−4.0%**) | 31.22 → 31.13 (−0.3%) |

No Apple II gain reaches the 3% gate, and the PET's debug RunCycles path regresses 4.0%, with ranges that don't
overlap. The PET lies outside the corpus. **The candidate was rejected**, and the bundled profile and provenance are
unchanged. These are headless benchmark paths. Visible-window rendering, audio underruns and normal-speed input were not
measured for this decision.

### Candidates

| Candidate | Exact? | Estimate | Cost |
| --- | --- | --- | --- |
| Video: write whole 32-bit pixels and look up the 16-colour palette with `Vector128.Shuffle` | Yes | Several times faster rendering, but rendering is once per displayed frame (about 107K pixels at 60 Hz), a rounding error today | Small. Worth it only if a frame is rendered per emulated frame (recording, fast-forward previews). |
| Disk: find sync marks and address fields in nibble tracks with `SearchValues` and `IndexOf` (already vectorized) | Yes | Unknown | Start from the [profile with the motor on](#active-devices-at-max-speed-2026-11-28). |

Done since they were listed: the retarget to .NET 11, and Native AOT against the JIT, settled for Retrocore Desktop's publish,
which uses a bundled PGO profile, as the [overnight results](#overnight-results-2026-11-15) record.
`Directory.Build.targets` sets x86-64-v3 for every Release build for an x64 runtime, the native debug host's included.

### Ruled out

| Candidate | Why |
| --- | --- |
| `System.Numerics.Tensors` (`Tensor<T>`, `TensorPrimitives`) | Both pay off only when one operation runs over many independent values. The cores and the machine loop are a chain of cycles, each depending on the last. Audio is built up per cycle through a recursive high-pass filter, leaving only the final conversion of a 512-sample buffer, which costs nothing. Video is covered by the hand-written SIMD row above. The package would also grow the AOT binaries for no gain. |

None of these replace the design changes under each core's Headroom (the 6502's per-fetch handler, the IIe's lazy AY
catch-up, the Z80's remaining families on its continuation): each is estimated there.

## Apple III Pascal compiler self-rebuilds

Release .NET 11 JIT, Windows x64, Ryzen 9 9950X3D, affinity `0x50`. Control: `08f0d221`, with tools-disk Skip
already enabled. Each run executes the full rebuild and compares its segments. All prototype outputs matched the
unaccelerated compiler and intrinsic-unit files byte for byte.

The SOS interpreter accounted for at least 72% of sampled guest cycles in the main compile. ETW placed 40% of
sampled host CPU in the inlined stepping loop and 18% in Apple III bus advancement. The stepping bucket includes
inlined machine code; it is not the cost of checking Skip.

| Candidate | Standalone Release result | Decision |
| --- | --- | --- |
| Bypass SoftCard bookkeeping for stock machine cycles | One screen saved 3.14 s of command wall time, another 0.66 s; a separate pilot was slower than both controls. | No repeatable win; reverted. |
| Update beam and blanking signals only at transition points | 66.89 s vs 64.51 s control. | Reverted. |
| Fetch opcodes directly from ordinary RAM, bypassing the general bus read | 65.18 s vs 63.87 s control. | Reverted. |
| Handle zero-page reads before checking the X-byte latch | 63.26 s vs 63.20 s with the other changes already applied. | Reverted. |
| Allow verified low-address banked RAM for decoder Skip | Median test 62.91 -> 60.82 s; median command 63.87 -> 61.65 s. The three pairs ran the same 1.2 test and skipped 15,484 rather than 10,726 decodes. | Kept for the private harness. |

The larger test-group opportunity was to extend the same shortcut to the 1.0 and 1.1 rebuilds. The 1.0 fixture has a
different kernel hash but the same Disk III driver instructions. Standalone paired screens put whole-command wall
time at 80.45 -> 60.53 s for 1.0 and 81.76 -> 59.49 s for 1.1, before the banked-decoder change was combined with
them. Three interleaved commands selecting all three rebuilds with affinity `0x5555` measured 89.60 s median
(88.84-89.68 s) before and 71.75 s median (70.42-72.12 s) after. This is a compiler-group measurement, not a
solution-wide timing. The emulator cycle and PGO paths are unchanged.

## Machine-loop baselines (2026-11-29)

`MachineLoopBenchmarks` and `I8080Benchmarks` in `tests/Retrocore.Perf` (raw rows in `MachineLoopResults.csv`). Each
machine is built as a launch builds it, its ROMs assembled from the SDK's sources (the Model 100's from its dump),
booted from power-on and left idling at its prompt; the timed path is the debug target's untracked `RunCycles`,
200,000 cycles a call. A launch's ROM variable (such as `RETROCORE_PET_ROMS`) would put dumps in place of the SDK's;
none was set, and setup writes any that is. Setup checks the prompt is on the screen and that running ends where
debugger stepping ends (cycle count, all 64K, picture); cleanup checks every cycle asked for ran. The workload is
the ROM's idle loop (keyboard scan, cursor and timer interrupts, video), not a BASIC program, so it weighs devices
more than the CPU. The Model 100's auto power-off is cleared ($F931 and $F657 set to 0), as its CPU otherwise stops
after ten idle minutes.

Two BenchmarkDotNet runs, default job (every row in the first, the Model 100's in a second after its power-off fix),
Release .NET 11.0.0 JIT, x86-64-v4, AMD Ryzen 7 9700X (3.79 GHz nominal), affinity `0x50` (BDN `--affinity 80`).
Host cycles per cycle are at the nominal clock. No allocations in any case.

| Machine | Workload | ns/cycle | M cycles/s | × real time | Host cycles/cycle |
| --- | --- | ---: | ---: | ---: | ---: |
| TRS-80 Model I | Level II 1.3 at READY | 6.99 | 143.1 | 80.7 | 26 |
| TRS-80 Model III | Model III BASIC at READY | 7.81 | 128.0 | 63.1 | 30 |
| PET 2001 (BASIC 2) | READY. | 15.86 | 63.1 | 63.1 | 60 |
| VIC-20 with a 1541 on unit 8 | READY. | 75.28 | 13.3 | 13.0 | 285 |
| Atari 800 | Atari BASIC at READY | 118.72 | 8.4 | 4.7 | 450 |
| CoCo 2 | Extended Color BASIC 1.1 at OK | 18.14 | 55.1 | 61.6 | 69 |
| CoCo 3 | Extended Color BASIC 2.0 at OK | 19.85 | 50.4 | 56.3 | 75 |
| BBC Micro Model B | BASIC at > (DFS) | 54.22 | 18.4 | 9.2 | 205 |
| TRS-80 Model 100 | menu at Select: | 10.23 | 97.8 | 39.8 | 39 |
| Altair 8800 | CP/M 2.2b at A> | 6.05 | 165.2 | 82.6 | 23 |
| 8080 core, `StepCycle` | RAM loop (loads, stores, ALU, stack, calls) | 2.34 | 427.9 (states) | | 9 |

Not measured: the C64, whose ROM dumps (MAME's `c64` set) are not on this machine; it runs once a `c64` folder
holding them is in `RETROCORE_C64_ROMS`, or in `c64-roms\extract` of the external test data. The BBC's steps count
the stretched 1 MHz-bus cycles, so it ran 0.14% more cycles than asked and its rate is understated by that much. The
Atari, VIC-20 with its 1541 (a second 6502 and VIAs) and BBC are the slowest loops by far, 7.8–17 times the Model
I's cost per cycle. One run each, with no A/B; use these as the before numbers for an optimization only after
re-measuring on the same machine.

## Exact machine-loop changes (2026-11-29 and 30)

Each measured with `MachineLoopBenchmarks` (above), or the benchmark a row names, on the same machine, BenchmarkDotNet
default job, Release .NET 11 JIT, affinity `0x50`: two interleaved rounds, base then change, built from the same `main`
(for a PR in a stack, the previous PR's branch). Gains are from the means of the two rounds. Ranges are each run's mean
± its error (99.9% confidence half-width). Exactness: the change's own old-against-new test and the gate's tests.

| Change | Machine | Before, ns/cycle | After, ns/cycle | Gain | Decision |
| --- | --- | --- | --- | ---: | --- |
| GTIA: skip the player/missile shifters on a colour clock where none holds bits and none starts, and skip an empty shifter | atari800 | 113.6 ± 0.6, 115.9 ± 0.9 | 92.26 ± 1.07, 92.22 ± 0.38 | 19.6% | Kept. `GtiaShifterTests` matches frame and collision hashes recorded from the old shifters. The small arrays were not packed: not needed for this gain, and left untried. |
| Model III/4 bus: 1K page table rebuilt on ports `$84`/`$9C`, in place of decoding Area, RamArea and Physical on each access | trs80-model3 | 7.813 ± 0.059, 7.921 ± 0.065 | 7.455 ± 0.067, 7.440 ± 0.035 | 5.3% | Kept. `Trs80Model3PageTableTests` compares every address, map, paging and boot ROM state with the decoded map. The benchmark runs map 0; the Model 4's maps share the path. |
| C64: the PLA's 16-page read and write maps precomputed for all 32 line states, the bus keeping the current pair | c64 | 25.41 ± 0.48, 25.98 ± 0.50 | 23.00 ± 0.23, 23.27 ± 0.46 | 10.0% | Kept. `C64PlaTests.BankMapsMatchTheDecodedLines` checks every address and state; the fuse-map and oracle tests pass. The machine loop ran on MAME's `c64` set in the default external folder. |
| | `C64PlaBenchmarks` (bus banking, per access) | 2.903 ± 0.033, 2.876 ± 0.055 ns | 1.099 ± 0.018, 1.110 ± 0.005 ns | 62% | Kept. |
| CoCo: the bus notes a slow access as it decodes, in place of building `LastCycle` each cycle for `CycleUnits`, and the CPU's lines are written only on a change | coco2 | 17.96 ± 0.12, 17.75 ± 0.07 | 17.21 ± 0.15, 17.43 ± 0.29 | 3.0% | Kept. `CocoTimingTests.EveryCycleTakesItsAccessTime` checks every cycle's units against the old rule at the slow, address-dependent and fast rates and in the all-RAM map. |
| | coco3 | 20.32 ± 0.36, 19.93 ± 0.38 | 19.01 ± 0.13, 18.92 ± 0.17 | 5.8% | Kept. The CoCo 3 times every cycle by the rate alone; its gain is the signals and `LastCycle` no longer built. The CoCo tests pass. |
| POKEY: keep the mix until a channel's level, volume or control changes; hold its channel arrays inline (P-L11, #356) | atari800 | 81.07 ± 0.77, 79.50 ± 0.86 | 68.64 ± 0.44, 70.94 ± 0.23 | 13.1% | Kept. `SoundMixExactnessTests.PokeyLevelsAreUnchanged` matches a hash of every cycle's level from the old mixer. |
| SN76489: keep the mix until a channel's output or attenuation changes (P-L11, #356) | bbc | 51.96 ± 0.33, 51.95 ± 0.29 | 46.44 ± 0.47, 46.41 ± 0.46 | 10.6% | Kept. `Sn76489LevelsAreUnchanged` matches the old mixer's levels. |
| VIC 6560: keep the voices' mix until a reload or register write (P-L11) | vic20-1541 | 79.86 ± 0.31, 80.83 ± 0.39 | 77.52 ± 0.50, 82.18 ± 0.80 | none | Rejected: no gain (+2.9%, −1.7%). Its PCM pin, `VicSamplesAreUnchanged`, stays. |
| SoftCard: the Z80's bus translates through a 256-page table and reaches the Apple II's bus directly, in place of two virtual calls an access (P-L12, #358) | `SoftCardBenchmarks` (an Apple II whose Z80 copies; per Apple cycle) | 18.66 ± 0.15, 18.07 ± 0.21 | 17.39 ± 0.23, 17.29 ± 0.15 | 5.6% | Kept. `Z80CardBusTraceTests` matches hashes of every T-state's access, translation on and off, from the old bus. |
| A shared exact `PcmIntegrator` in Core, `Apple2Audio` a speaker and Mockingboard mixer over it (P-H3 1/3, #362) | `Apple2AudioBenchmarks.Muted` (per CPU cycle) | 0.786 ± 0.006, 0.789 ± 0.005 | 0.763 ± 0.004, 0.768 ± 0.004 | 2.8% | Kept. `Apple2AudioGoldenTests` pins the old mixer's PCM, bit for bit, on the IIe's and Apple III's clocks. A first version that reached the phase through a separate clock and divided in every run measured muted −7%. |
| | `Speaker` | 2.879 ± 0.009, 2.488 ± 0.014 | 1.798 ± 0.019, 1.674 ± 0.011 | 35% | Kept. |
| | `WithMockingboard` | 3.782 ± 0.031, 3.853 ± 0.075 | 3.861 ± 0.020, 3.924 ± 0.021 | −2% | Kept, within the noise of the AYs' own cost. |
| The PET, Model 100, Atari, BBC and VIC-20 sound on the integrator, mono sources through its one-level overloads (P-H3 2/3, #365) | pet | 15.113 ± 0.218, 15.131 ± 0.139 | 15.130 ± 0.121, 15.436 ± 0.160 | −1.1% | Kept, within the ~2% bar. `PcmIdealResamplerTests` checks every machine's clock against a decimal-exact box filter within 1e-6, and `AudioFrameRateTests` exact frames a second. |
| | trs80-model100 | 9.648 ± 0.065, 9.625 ± 0.049 | 9.623 ± 0.041, 9.627 ± 0.069 | 0.1% | Kept. On stereo calls it measured −5.9%; the mono overloads removed it. |
| | atari800 | 69.296 ± 0.461, 70.883 ± 0.500 | 69.70 ± 0.48, 68.14 ± 0.37 | 1.7% | Kept. Timed on the stereo calls; the mono path does less work and gives the same PCM. |
| | bbc | 45.836 ± 0.349, 46.545 ± 0.555 | 46.31 ± 0.54, 46.29 ± 0.57 | −0.2% | Kept, as for the Atari. |
| | vic20-1541 | 75.509 ± 0.586, 75.319 ± 0.542 | 74.68 ± 0.53, 75.52 ± 0.53 | 0.4% | Kept, as for the Atari. The VIC's PCM pin was retaken on the integrator. |
| The CoCo's sound on the integrator's mono runs (P-H3 3/3, #367) | coco2 | 17.40 ± 0.13, 17.78 ± 0.09 | 17.82 ± 0.10, 17.68 ± 0.07 | −0.9% | Kept, within the ~2% bar. On the stereo calls it measured −5.2%, then −3.1% once runs ended without a division. |
| | coco3 | 19.69 ± 0.23, 19.97 ± 0.30 | 20.16 ± 0.13, 20.05 ± 0.18 | −1.4% | Kept; −4.1% and −2.6% in the same earlier steps. |
| The VIC-20's voices fall behind while muted and catch up in closed form when next heard (P-H3 3/3, #367) | `Vic6560SoundBenchmarks.Muted` (per chip cycle) | 3.354 ± 0.036, 3.312 ± 0.031 | 3.480 ± 0.022, 3.475 ± 0.015 | −4.3% | Kept: before, the muted chip froze its voices. Running them every muted cycle instead cost 49%. `VicMutedVoicesTests` matches a chip that ran every cycle. |
| | `Heard` | 8.126 ± 0.026, 8.290 ± 0.045 | 8.275 ± 0.061, 8.252 ± 0.060 | −0.7% | Kept. |

Measured differently, with four interleaved ABBA rounds against `main` fb8bc626, load 2–13%, medians; the loops are
`MachineLoopBenchmarks` and the IIe is the Desktop headless benchmark (`--benchmark 5`, MHz, higher is better):

| Change | Machine | Before | After | Gain | Decision |
| --- | --- | --- | --- | ---: | --- |
| VIA 6522: timers kept lazily, crossed to their next event in closed form, and the Mockingboard, VIC-20 and 1541 looking at their VIAs only at the next event or after an access or pin change (P-H1 stage 2, #366) | IIe + Mockingboard, `RunCycles` | 42.63 MHz | 45.19 MHz | 6.0% | Kept. `Via6522LazyTimerTests` checks the VIA every cycle against a frozen copy of the per-cycle one; `ViaEventPollingTests` the kept IRQ, NMI and lines on the VIC-20 and Mockingboard. Every change run beat every base run on the two targets. |
| | IIe + Mockingboard, host | 42.79 MHz | 45.17 MHz | 5.6% | Kept. |
| | vic20-1541 | 57.22 ns | 54.19 ns | 5.3% | Kept. |
| | bbc | 45.99 ns | 45.50 ns | 1.1% | Self-clocked VIA, unchanged path; within noise. |
| | pet | 15.14 ns | 15.46 ns | −2.1% | Self-clocked VIA, unchanged path; within noise. |
| | pet-4040 | 61.60 ns | 61.20 ns | 0.6% | Self-clocked VIA; within noise. |
| The lazy timers alone, the machines still polling every VIA every cycle (P-H1 attempt 1) | IIe + Mockingboard, `RunCycles` | 42.71 MHz | 43.90 MHz | 2.8% | Not kept on its own: under the bar, and the bbc, pet, pet-4040 and vic20-1541 within 1%. The polling is what pays. |

### Render costs (2026-11-30)

`Trs80RenderBenchmarks` draws one frame for the host: the Model I showing every code over a pseudo-random character
generator, at 64 and 32 characters a line, and the Model 100's LCD with pseudo-random dots. BenchmarkDotNet default
job, Release .NET 11 JIT, affinity `0x50`, two interleaved rounds, base then change, both from `main` 4947e760. Means;
each run's error was under 1.4% of its mean. These are render costs, not emulated cycles.

| Change | Benchmark | Before, µs/frame | After, µs/frame | Gain | Decision |
| --- | --- | --- | --- | ---: | --- |
| Model I video: draw by character cell, each cell's line of dots once (P-L13, #359) | `Trs80RenderBenchmarks.Model1` | 95.58, 96.36 | 37.33, 35.59 | 62% | Kept. `Trs80RenderExactnessTests.Model1FramesAreUnchanged` matches the old renderer's frame hashes. |
| | `Model1Wide` (32 characters) | 109.93, 109.85 | 25.71, 25.65 | 77% | Kept. |
| Model 100 LCD: draw by driver column, its page and bit once a line (P-L13, #359) | `Model100` | 26.61, 26.48 | 6.10, 4.66 | 80% | Kept. `Model100FramesAreUnchanged` matches the old renderer's. |

## Lazy chips, a register split and an idle count (2026-11-30)

Each change was measured on the same machine with interleaved rounds, AB/BA or ABBA; each section names its base and
rounds, and its load where the run recorded it. Medians unless a section says otherwise. As elsewhere in this ledger, a gain is positive when faster:
for `MachineLoopBenchmarks` rows in ns per emulated cycle, a gain is the drop in time; for Desktop rows in MHz from
`--benchmark 5`, the rise in rate.

### Mockingboard: the AYs run only when heard or changed (P-H5, #375)

Four ABBA rounds against `main` 107b3f2d with the new benchmark cherry-picked, load 1–29%. The busier rounds were the
change's, so these understate the gain.

| Workload | Before | After | Gain | Decision |
| --- | ---: | ---: | ---: | --- |
| IIe + Mockingboard Desktop benchmark, host (no sink) | 45.47 MHz | 54.23 MHz | 19.3% | Kept. |
| IIe + Mockingboard, `RunCycles` | 42.27 MHz | 52.97 MHz | 25.3% | Kept. |
| `Apple2AudioBenchmarks.PlayingMockingboard` | 5.11 ns | 5.34 ns | −0.23 ns | Kept: about 1% of a 21 ns IIe cycle. |
| `WithMockingboard` (reads, no ticks; artificial) | | | −0.28 ns | Kept. |
| `Muted`, `Speaker` | | | none | Kept. |

- The first version caught up on every read, at +2 ns a cycle while listening. Not kept.
- The kept design ticks the AYs eagerly while their output was read the cycle before, and keeps an at-the-clock flag.
- Run-equals-step parity held on every IIe run.
- Feeding the integrator in runs is held back: `Advance` is not bit-identical to `Tick`.

### Registers apart from internal latches (A4, #383)

A refactor, accepted as neutral. Four ABBA rounds against `main` 301130a6, BenchmarkDotNet short job, affinity `0x50`,
load 9–16%, no disturbed rounds:

| Workload | `main` | A4 | Gain |
| --- | ---: | ---: | ---: |
| Z80 `StepCycles` | 1.747 ns | 1.760 ns | −0.7% |
| 8080 `StepCycles` | 2.418 ns | 2.321 ns | 4.0% |
| 6809 `StepCycles` | 3.438 ns | 3.456 ns | −0.5% |
| trs80-model1 | 6.776 ns | 6.874 ns | −1.5% |
| trs80-model3 | 7.462 ns | 7.445 ns | 0.2% |
| coco2 | 17.969 ns | 17.984 ns | −0.1% |
| coco3 | 19.803 ns | 19.651 ns | 0.8% |
| trs80-model100 | 9.651 ns | 9.668 ns | −0.2% |
| Fast Model I CLOAD (a 212 s tape) | 7.96 s | 8.05 s | −1.2% |

Kept. Every range overlaps. altair-cpm is bimodal, 5.6–9.0 ns a round on both sides, so it tells nothing.

### The WD controller's idle T-states counted, and the Apple III's Disk II idle on half clocks (P-H2a, #388)

The first A/B, on the PR's first commit against f2eb1796, two AB/BA rounds, each side starting at load 12% or less:

| Workload | Unit | Gain |
| --- | --- | ---: |
| Desktop boot, Model I | host MHz | 9.7% |
| Desktop boot, Model III | host MHz | 14.1% |
| Desktop boot, Model II | host MHz | 8.1% |
| Desktop boot, Kaypro | host MHz | 5.1% |
| trs80-model1-fdc | ns/cycle | 20.2% |
| trs80-model1-fdc-active | ns/cycle | 6.8% |
| kaypro2 | ns/cycle | 3.5% |
| kaypro2-active | ns/cycle | 7.5% |
| coco2-fdc | ns/cycle | 4.2% |
| coco2-fdc-active | ns/cycle | 6.1% |
| trs80-model2 | ns/cycle | 4.3% |
| trs80-model3-fdc | ns/cycle | 2.0% |
| atari800-810-active | ns/cycle | −8.4%: 91.9 → 99.6 ns, no overlap |

The Atari 810 regressed: it settled the controller's idle ticks by division, on every cycle through `IndexPulse`. Two
fixes followed: a division-free path for short settles, and an `IndexPulse` setter that leaves an unchanged level
alone. The rerun, with both arms on #385's branch (`main` 89bb55b8 with #385), two AB/BA rounds, load 0–4%, no
disturbed rounds:

| Workload | Unit | Gain |
| --- | --- | ---: |
| atari800-810-active | ns/cycle | 0.4%: 92.53 → 92.20 ns |
| atari800-810 | ns/cycle | 0.3% |
| trs80-model3-fdc-active | ns/cycle | −0.2% |
| trs80-model2 | ns/cycle | 5.1% |
| trs80-model2-active | ns/cycle | 1.9% |
| apple3 | ns/cycle | 2.5% |
| apple3-active | ns/cycle | −1.1%, ranges overlap |
| Desktop boot, Apple III | host MHz | 2.8% |
| Desktop boot, Atari 810 | host MHz | −0.4% |

Kept, with both fixes. The other rows stand from the first A/B. The BBC's 8271 was left alone: its idle tick is
already minimal once the head unloads.

### P-H2b: the 4040's and 810's RIOT and MIOT kept lazily, not shipped

Branch `perf/lazy-riot` 98d392f5 against 8ff766f3, two AB/BA rounds:

| Workload | Before | After | Gain |
| --- | ---: | ---: | ---: |
| pet-4040 | 61.05 ns | 60.52 ns | 0.9% |
| pet-4040-active | 86.51 ns | 87.34 ns | −1.0% |
| atari800-810 | | | −0.9% |
| atari800-810-active | | | −1.4% |
| Desktop boot, PET + 4040 | 14.64 MHz | 14.91 MHz | 1.8% |
| Desktop boot, Atari 810 | 11.00 MHz | 10.62 MHz | −3.5%, with one outlier run (10.07 against 11.17) |

Not shipped: no gain. Parked, with the branch, for P-H2d, where sleeping drives need the lazy timers.

### PGO refreshed after the chips moved (D4, #384)

Moving the chips into `Retrocore.Machines.Chips` (#376, #380) orphaned the profile's VIA and AY entries. The profile
was retrained on 89bb55b8 with the existing four workloads, and now keys 26 `Via6522` and 12 `Ay38910` methods to
`Machines.Chips`. Old and new profiles on the same source, AOT, four ABBA rounds, `--benchmark 5`, affinity `0x50`,
load 0–12%, except two runs: a base run of the silent IIe in round 1 (37%) and a candidate run of the playing IIe in
round 4 (16%). Medians, old profile then new:

| Workload | Host | `RunCycles` | `StepCycle` |
| --- | --- | --- | --- |
| IIe + Mockingboard, playing | 34.82 → 36.31 MHz (4.3%) | 34.70 → 36.25 MHz (4.5%) | 23.44 → 25.24 MHz (7.7%) |
| IIe + Mockingboard, silent | 38.74 → 40.39 MHz (4.3%) | 38.84 → 40.48 MHz (4.2%) | 32.34 → 35.98 MHz (11.3%) |
| PET | 37.03 → 37.41 MHz (1.0%) | 0.8% | 0.0% |

Kept. Parity passed on all 48 runs.

### PIA 6821: one-cycle C2 pulses, ended lazily (D4, #386)

AB/BA against `main` 58773253, load 1–11%, ns per emulated cycle:

| Version | pet | coco2 | atari800 | Decision |
| --- | ---: | ---: | ---: | --- |
| The pulse ended each cycle | −2.5% (−2.4% guarded) | | | Rejected. |
| The pulse ended lazily | −1.4%: 18.88 → 19.14 | −1.0%: 20.27 → 20.48 | 1.7%, keeping its `Tick` | Kept: the user accepted the cost for the fix. |

### One Z80 interrupt daisy chain for the Kaypro and the Model II (D4, #390)

Against `main` 8ff766f3, load 0–12% but for runs disturbed at 20–25%. Means of the two runs a side. The first run,
without inlining:

| Workload | Before | After | Gain |
| --- | ---: | ---: | ---: |
| kaypro2 | 19.32 ns | 17.77 ns | 8.0% |
| kaypro2-active | 22.76 ns | 21.36 ns | 6.2% |
| trs80-model2 | 36.74 ns | 34.76 ns | 5.4% |
| trs80-model2-active | 42.67 ns | 41.02 ns | 3.9% |

The kept code inlines the chain's `Request`, `Observe`, `PendingVector` and `Find`. With it:

| Workload | Before | After | Gain |
| --- | ---: | ---: | ---: |
| trs80-model2 | 37.15 ns | 36.77 ns | 1% |
| kaypro2 | 20.10 ns | 21.80 ns | none: bimodal, about 18 or 22 ns either side from run to run |
| Kaypro boot, host | | | 18% |
| Kaypro boot, `StepCycle` | | | −12% |
| Model II boot, host | | | 4.5% |
| Model II boot, `StepCycle` | | | 3% |

Kept. Inlining fixed the Model II's `StepCycle`, which had measured −6%. The Kaypro's `StepCycle` at −12% costs only
the debugger, and the user accepted it.

### Postponed

On 2026-12-01 these steps of the review that numbered them were put off: P-H2c; P-H2d, drives that sleep, since done
[for the 1541](#kept-machines) and in the Atari drives (`AtariDriveIdleLoop`), but not the PET's 4040; feeding the P-H5
integrator in runs; the crystal-ratio clocks; and A5.3, A5.4, A9, D4's PRs 6–8, after #395 had merged, and D5's
capture for the remaining families. Except where a later section says so, this ledger doesn't record what became of
them. P-E2, which waited with them, was [done on
2026-12-21](#the-desktops-profile-trained-on-the-other-machines-2026-12-21).

## The 64 at Max speed (2026-12-02)

The workload is *Edge of Disgrace*'s second disk on a PAL 64 with an emulated 1541 and the Speaker attached: `LOAD"*",8,1`
at cycle 4,000,000, `RUN` at 89,000,000, side 1a inserted at 103,778,720 without a reset, and the Booze Design logo
at cycle 130,748,984. Two windows from there are timed, each checked by the hashes of its first and last frames:

| Window | Cycles from the logo | Scenes |
| --- | --- | --- |
| A | 0-30 emulated seconds | logo, checkerboard, star; also the C64 PGO training window |
| B | 90-150 emulated seconds | plasma, then the eyes; held out of training |

A session-only harness replaces Desktop's `--benchmark` with that script and runs the Release Native AOT build
headless on its run thread (no window or SDL playback; the SID still renders into the Speaker's sink), pinned to
`0x50`. Timings are on a Ryzen 7 9700X, with builds alternating
round by round; medians, with each build's range.

Stock: A 5.99 MHz, B 6.51 MHz (6.08x and 6.61x PAL). VICE 3.10's x64sc ran the same scene at 26-27 MHz with Sound
Off; it catches the 1541 up in batches where Retrocore steps it every cycle. An ETW profile of the stock build put
37% of samples under the VIC-II, 23% under 1541 stepping and 16% under the SID (inclusive, overlapping).

### Kept

| Change | A | B | Gain |
| --- | ---: | ---: | ---: |
| SID: envelopes count through the cycles between rate-counter events; sync and combined-noise passes skipped when no voice needs them | 5.99 → 6.46 MHz | 6.51 → 6.97 MHz | 7.9%, 7.1% |
| IEC: the serial bus keeps its ports' combined lines, made again when one changes | 6.40 → 6.47 MHz | 6.98 → 7.04 MHz | 1.0%, 0.9% |
| VIC-II: the colours of the four pixel values kept for the current mode, matrix byte and colour byte | 6.47 → 6.64 MHz | 7.04 → 7.25 MHz | 2.7%, 3.0% |

Each row is against the build before it, and its gain is from the unrounded medians. The SID row is three rounds against main:

| Build | A | B |
| --- | --- | --- |
| main | 5.99 (5.88-6.01) | 6.51 (6.50-6.52) |
| SID | 6.46 (6.43-6.48) | 6.97 (6.94-6.99) |

The IEC and VIC-II rows are one batch of four rounds rotating three builds, so the SID build's figures there differ
from its own batch's; with four runs, the median given is the upper middle one:

| Build | A | B |
| --- | --- | --- |
| SID | 6.40 (6.39-6.42) | 6.98 (6.89-6.98) |
| SID and IEC | 6.47 (6.42-6.48) | 7.04 (7.00-7.04) |
| SID, IEC and VIC-II | 6.64 (6.50-6.66) | 7.25 (7.22-7.27) |

Rounded, the IEC change's ranges meet in A (6.4224 and 6.4246 MHz), and an earlier three-round batch of the SID and
IEC builds alone gave A 6.38 (6.29-6.45) against 6.37 (6.35-6.43) and B 6.95 (6.93-6.99) against 7.03 (6.99-7.04): a
small gain in B, none shown in A.

`SidTests.SkippedEnvelopeCyclesMatchFullSteps` compares a skipping voice with one forced through every cycle for
4,000,000 cycles of random writes; the netlist traces and the existing sync and combined-noise tests still pass.
`SerialBusTests` compares the bus with its ports combined afresh over 200,000 random attaches, detaches and line
changes. The VIC-II change is checked by the frames of `C64TestProgramTests.ScreenshotMatchesVice`, `VicIITests` and
`VicIISpriteTests`, and by the demo's frame hashes; no test targets the cache itself.

### The Desktop's profile trained on the 64 and the other cores (2026-12-03)

The corpus adds a 64 workload, a cartridge that starts itself (`tools/PgoWorkloads/C64/Training.asm`: raster splits
through each graphics mode, eight sprites shown between loads, three SID voices, and repeated loads from a 1541), and
the PET, VIC-20, Atari 800, BBC Micro, Model I and CoCo 2 idling at their prompts. The demo is not in the training,
so both windows are held out. Same code (the VIC-II row's build), shipped profile against the new one, Release Native
AOT, `x86-64-v3`, alternating rounds:

| Workload | Shipped | New | Change |
| --- | ---: | ---: | ---: |
| 64, window A (4 rounds) | 6.63 (6.63-6.64) | 7.20 (7.18-7.22) | +8.6% |
| 64, window B (4 rounds) | 7.28 (7.25-7.28) | 8.18 (8.18-8.19) | +12.4% |
| IIe math (3 rounds) | 65.09 (64.55-65.24) | 65.35 (65.12-65.44) | +0.4% |
| IIe Graphics | 62.46 (61.79-62.67) | 62.30 (61.76-62.51) | -0.3% |
| IIe ActiveDisk | 37.86 (37.83-37.96) | 38.00 (35.05-38.06) | +0.4% |
| IIe Mockingboard | 36.35 (36.19-36.35) | 36.54 (36.04-36.55) | +0.5% |
| PET, idle | 36.79 (36.61-37.25) | 56.41 (54.38-57.21) | +53% |
| VIC-20, idle | 24.98 (24.88-25.09) | 38.04 (37.85-38.36) | +52% |
| Atari 800, idle | 10.54 (10.50-10.54) | 13.65 (13.46-13.65) | +30% |
| BBC Micro, idle | 18.04 (17.99-18.04) | 26.91 (26.89-26.92) | +49% |
| Model I, idle | 73.84 (72.81-73.93) | 162.24 (161.16-162.42) | +120% |
| CoCo 2, idle | 31.27 (31.23-31.40) | 57.55 (56.92-57.72) | +84% |

The IIe and idle rows are the Desktop's own `--benchmark` host figure (MHz); the IIe disks are the corpus's. The IIe's
ranges all overlap; ActiveDisk's new range includes one slow run. Two earlier corpora, each measured in its own batch
against the shipped profile (whose 64 medians there were 6.57-6.62 and 7.24-7.27), show what each part does. With the
64 but not the other cores, the 64 gained 12.0% and 14.3% but the PET lost 3.7% and the BBC Micro and Atari 1.6% each.
With the other cores too, but the cartridge's sprites showing only for a few lines between loads, the 64 gained 11.3%
and 15.8% and IIe Mockingboard lost 3.7%. Showing the sprites for 200 frames between loads cost the 64 about 3 points
of that gain, and Mockingboard's loss went; that the sprites made the difference is inferred from one batch each. With
the sprites on through its loads, the kernal's serial transfer misses bits and waits for the drive forever, in VICE
3.10 as here, so the cartridge turns them off while loading.

### VIC-II spans (2026-12-03)

A cycle inside the frame with no sprite active, waiting or about to start, no border edge among its dots and the mode
bits as the last cycle left them now runs the graphics sequencer's per-dot step alone (`VicII.DrawSpan`), skipping the
dot loop's sprite, border, bounds and mode-event checks. In VICE's mode, border, scroll and bad-line test programs
about one drawn cycle in five qualifies. `C64TestProgramTests.SpansDrawAsTheDotLoopDoes` runs 14 of them with and
without spans and compares every scanned frame for 250 frames; drawing a span's last dot wrong fails all 14.

Against main (all of the above and the refreshed profile), four rounds, medians the upper middle run:

| Window (as above) | Main, MHz | Spans, MHz | Gain |
| --- | ---: | ---: | ---: |
| A | 7.20 (7.11-7.22) | 7.83 (7.81-7.83) | +8.8% |
| B | 8.16 (8.10-8.22) | 8.79 (8.75-8.82) | +7.7% |

Identical end frames. The shipped profile was trained before `DrawSpan` existed.

### Screened in an earlier session

Measured on the visible Desktop at Max against adjacent controls, mostly one pair each, where noise is about ±2%:
VIC-II sprite-free interior cycle (−1.1%), forced `GraphicsDot` inlining (−4.2%), deferred colour resolution (−0.2%),
four-dot batching (−1.3%), late-dot packing (+0.3%), direct RAM fetch (−4.6%); SID rate-counter wrap without modulo
(−1.3%), mixer specialization (+0.9%), exact-zero filter shortcut (−0.9%); 1541 CPU bus as a value type (+0.7%),
separate CPU read path (+2.4%), IEC output masks (no gain against fresh stock), single-drive scheduler (+0.2%); 6510
bus as a value type (−1.5%); idle Datasette skip (+2.8%, one pair); the Desktop built without the bundled PGO profile
(−0.1%). Disconnecting the 1541 at the logo ran 40% faster but changed the demo, so it is no bound. Two screens there
are kept above, where the rows, from a different harness, are the figures to use: the VIC-II packed palette, the
VIC-II row, at +2.6% over stock, and the cached IEC line state at +2.4% with Sound Off and +3.4% with the Speaker over
the SID change.

### Against VICE, and the headroom left (2026-12-03)

Main (with the SID, IEC, VIC-II colour cache, profile and spans above) against VICE x64sc 3.10 at Warp, both on the
demo's two windows, 3-4 runs a cell, medians in MHz:

| Window, sound | Retrocore | VICE | VICE / Retrocore |
| --- | ---: | ---: | ---: |
| A, on | 7.83 (7.82-7.88) | 15.56 (15.54-15.57) | 1.99 |
| B, on | 8.79 (8.78-8.81) | 16.82 (16.76-16.84) | 1.91 |
| A, off | 8.45 (8.44-8.47) | 26.57 (26.50-26.62) | 3.14 |
| B, off | 9.59 (9.51-9.60) | 30.00 (29.85-30.19) | 3.13 |

Retrocore ran the harness above, with sound on the Speaker or off. VICE ran from its own snapshots at the logo and
about 90 guest seconds later, through its remote monitor, for 29.4-29.7 and 57.5-59.3 guest seconds: the same scenes
but not cycle-identical windows. VICE had its window up; Retrocore ran headless. Turning sound off speeds Retrocore up
8-9% and VICE about 75%: VICE's sound costs it far more than Retrocore's does, so the 3.1x with sound off is the gap
in the processors, the VIC-II, the 1541, the CIAs and the rest of the SID, with the mixer removed. Like Retrocore,
x64sc clocks its processor and VIC-II every cycle; it catches the 1541 up in batches and runs the CIAs from alarms.
x64sc 3.10 crashed (access violation) restoring a snapshot saved with sound off after sound was switched on at run
time, and at times restoring the +90 s snapshot, so each sound setting had snapshots of its own, window B ran in fresh
processes, and only finished runs count.

A WPR CPU profile of main over the demo after the logo (17,424 samples on the emulation thread, Speaker on) gives
these shares; inclusive ones nest, so they don't add. The VIC-II's tick is 42% inclusive and its own code 7%; within
it the cycle's drawing (`DrawCycle`, which takes its shortcuts, among them the span, where it can and otherwise runs
the per-dot loop) is 21.5% inclusive, with `DrawSpan` 8% of all samples inside it, and the sprite sequencer's methods
about 8% self. The SID's tick is 25% inclusive and its mixer 15.5% self, against the 8-9% that sound off, which skips
only the mixer, saves, so sampling likely charges the mixer more than it costs. `C64Machine.StepCycle`, with the
1541's step apparently inlined, is 7% self and the bus's tick 2%. The processors' shared generic body has its largest
entry, `AdvanceContinuation`, at 5.8% inclusive. Interface dispatch is 2.3% self, from the processors' calls to their
buses and the VIC-II's fetches, both through interfaces. The 1541's gate array is 3.8% inclusive and its bus's reads
1.9%. A profile needs WPR (`wpr -start CPU`, elevated) and a filtrace build that applies local native PDBs to the
Native AOT image; `filtrace collect` and the 0.6.3 tool left its frames unnamed.

Parked, each exact unless marked, with rough estimates on this workload:

| Work | Estimate | Notes |
| --- | ---: | --- |
| VIC-II spans through cycles with sprites | 3-6% | Cycles whose sprites only wait for their X could split a span at the sequencer's events; the estimate is for those; while sprites shift out each dot still needs priority and collisions, and that case is unestimated. `SpansDrawAsTheDotLoopDoes` would need sprite programs (spritegap, spritevssprite) and to compare collision registers and interrupt flags too. |
| The VIC-II's tick from tables | 2-4% | It already tables sprite fetch cycles; a bad line can start or end within a line by a write to $D011, so any table must follow those writes. |
| SID mixer | 2-5% | Skip voices that cannot be heard and work that changes only on writes; the PCM must stay bit-identical. |
| The processors' buses specialized | 2-4% | Earlier screens were single noisy pairs; measure over rounds. |
| 1541 caught up in batches | 2-5%, unmeasured | Before each CIA 2 access, media change and debugger look; the profile cannot split its processor's share from the 64's. |
| Stepping by events | 20-50% | Run the processor to the next chip event instead of ticking every chip; touches every timing contract. |
| Skipping the 1541's idle loop, not exact | 20-30% | As VICE's trap idle; it would have to be an option a user turns on. |

### The Desktop's profile retrained after the CoCo's serial ports (2026-12-05)

The profile from #437 (2026-12-03) predates the CoCo's GIME timer (#459), its serial ports' per-cycle work in `Tick`
(#466), the GIME's video changes (#460, #467, #468, #473), the 64's serial bus timing (#481), the 1541's read noise
(#484) and the VIC-II's `DrawSpan`. It was retrained on fed79cba with the unchanged corpus
(`tools/Update-DesktopPgoCorpus.ps1`). Same source, Release Native AOT, `--Ot`, `x86-64-v3`, the shipped profile
against the new one, five alternating rounds of `--benchmark 0.5`, affinity `0x50`; the Desktop's host figure (MHz),
medians with the runs:

| Workload | Shipped | New | Change |
| --- | ---: | ---: | ---: |
| CoCo 2, idle | 37.96 (37.55-38.31) | 48.17 (46.33-49.36) | +26.9% |
| CoCo 2 with the RS-232 Pak, idle | 35.57 (35.08-35.80) | 41.21 (40.10-42.62) | +15.9% |
| CoCo 3, idle, on the ROM dumps | 30.52 (29.44-31.20) | 32.02 (30.23-32.72) | +4.9% |
| PET, idle | 50.97 (49.22-53.07) | 51.52 (50.75-54.22) | +1.1% |
| VIC-20, idle | 34.22 (34.15-35.48) | 36.48 (36.11-37.54) | +6.6% |
| Atari 800, idle | 13.02 (12.95-13.15) | 12.90 (11.98-13.17) | -0.9% |
| BBC Micro, idle | 25.29 (25.18-26.04) | 25.44 (25.28-26.12) | +0.6% |
| Model I, idle | 139.69 (136.16-154.83) | 140.94 (135.29-153.09) | +0.9% |
| IIe math | 48.05 (47.18-48.27) | 48.12 (46.21-48.95) | +0.1% |
| IIe Graphics | 45.92 (45.77-47.46) | 46.71 (45.68-47.76) | +1.7% |
| IIe ActiveDisk | 37.63 (37.25-38.43) | 37.66 (35.98-38.94) | +0.1% |
| IIe Mockingboard | 28.06 (27.20-28.88) | 27.90 (27.29-27.93) | -0.6% |
| 64, idle | 14.92 (14.55-15.26) | 16.52 (16.21-16.53) | +10.7% |

The CoCo 2's, with and without the pak, the VIC-20's and the 64's ranges do not overlap; the rest overlap. The IIe
rows are the corpus's own disks, so they are not held out; the 64 row is the idle machine, not the training cartridge.
Kept. Stepping and batching end alike on each workload with the new build, and `--smoke-seconds 4` runs the CoCo 3,
the CoCo 2 with the pak, the IIe with a Mockingboard and the 64 at full speed.

### The CoCo's pak called through its own type, and the profile retrained (2026-12-07)

The Multi-Pak (#492) made the pak in the cartridge port a `CocoPak` and called its `Tick`, `Cart`,
`DrivesNonMaskableInterrupt` and `DrivesHalt` virtually: `Tick` once a cycle, and NMI and HALT twice, when
`CocoMachine.UpdateSignals` looks at them. Native AOT calls them through the vtable. Each build was trained on its own
source with the CoCo 2 idle alone (`tools/Update-DesktopPgo.ps1`, 5 s) and run in five alternating rounds of
`--benchmark 0.5` at affinity `0x50`, giving the medians in MHz below. The builds before #501 have no `multiPak` launch
option, so the table has no Multi-Pak column; e93a571e's Multi-Pak figure is with the fixes below.

| Build | With the RS-232 Pak | With the disk controller | Idle |
| --- | ---: | ---: | ---: |
| Before #492 (a564208a) | 39.4 | 38.4 | 48.2 |
| #492 (79e53fd0) | 31.1 | 33.7 | 45.5 |
| #500 (f700bfab) | 31.2 | 31.8 | 44.3 |
| e93a571e | 28.8 | 30.3 | 40.1 |

#492 cost the CoCo 2 with the pak a fifth of its speed. A CPU profile put that in the calls themselves rather than in
the work behind them, so paks of known types called non-virtually through a type switch gained nothing. The bus now
keeps the pak in the port typed as its sealed class beside it, so `Tick` calls it directly. NMI and HALT are read from
the one disk controller, in the port or a Multi-Pak's slot (`CocoMultiPak.DiskController`, set by `Fit`), and the
`Drives*` virtuals are gone. Same setup, one run, against e93a571e at 28.30, 29.26, 39.85 and a Multi-Pak at 17.57:

| Fix | With the RS-232 Pak | With the disk controller | Idle | With a Multi-Pak (pak, disk) |
| --- | ---: | ---: | ---: | ---: |
| NMI and HALT cached in fields | 33.78 (24.57-35.65) | 35.50 (33.29-35.62) | 40.35 (38.48-40.99) | 22.17 (21.67-22.51) |
| Read from the disk controller, kept | 33.24 (32.36-34.49) | 32.74 (31.56-34.23) | 38.71 (38.40-41.10) | 26.51 (25.85-26.61) |

Caching NMI and HALT in fields was rejected. They went stale until the next cycle's `Tick` whenever a public call
outside the bus changed them, such as `CocoMultiPak.Fit` or a read of the WD1793's status; the kept version reads them
live, which `ScsGoesToTheSelectedSlotAndNmiAndHaltFromAny` now checks. The pak is still a sixth below before #492, and
a Multi-Pak still clocks its slots virtually. Idle is also lower at e93a571e than before #492 in this setup; this
change, with the full corpus below, runs it at 45.

The profile from 2026-12-05 predates #492, #500, #502 and #506, so it was retrained on this change with the unchanged
corpus (`tools/Update-DesktopPgoCorpus.ps1`). Same source, Release Native AOT, `--Ot`, `x86-64-v3`, the shipped
profile against the new one, as above:

| Workload | Shipped | New | Change |
| --- | ---: | ---: | ---: |
| CoCo 2, idle | 38.95 (38.23-40.19) | 45.32 (44.25-48.68) | +16.4% |
| CoCo 2 with the RS-232 Pak, idle | 34.75 (33.70-35.66) | 37.30 (35.16-37.91) | +7.3% |
| CoCo 2 with the disk controller, idle | 36.04 (35.19-36.56) | 37.53 (36.06-38.88) | +4.1% |
| CoCo 2 with a Multi-Pak (pak, disk), idle | 28.59 (27.71-29.16) | 29.35 (29.03-30.03) | +2.7% |
| CoCo 3, idle, on the ROM dumps | 22.57 (22.41-28.33) | 30.86 (29.73-31.50) | +36.7% |
| PET, idle | 52.02 (50.60-53.83) | 52.82 (51.70-53.98) | +1.5% |
| VIC-20, idle | 36.44 (33.89-36.90) | 35.21 (33.20-35.91) | -3.4% |
| Atari 800, idle | 12.94 (12.66-13.04) | 12.94 (12.87-13.10) | 0.0% |
| BBC Micro, idle | 24.75 (23.78-25.35) | 25.46 (25.35-25.79) | +2.9% |
| Model I, idle | 138.11 (118.62-154.76) | 142.30 (138.11-147.31) | +3.0% |
| IIe, idle | 53.45 (53.24-55.70) | 55.79 (52.49-58.12) | +4.4% |
| 64, idle | 15.74 (15.52-16.08) | 16.47 (16.13-16.61) | +4.6% |

The ranges of the CoCo 2 idle, the CoCo 3 and the 64 do not overlap, and the BBC Micro's only touch at 25.35; the rest overlap. The VIC-20 was also a
few percent lower in a candidate trained on e93a571e alone, within its range both times. Adding a CoCo with the pak to
the corpus helped the pak 6% but cost the idle CoCo 12%, so the corpus is unchanged. Kept. Stepping and batching end
alike on each workload with the new build. `--smoke-seconds 4` runs the CoCo 3, the CoCo 2 with the pak, the CoCo 2
with a Multi-Pak, the IIe with a Mockingboard and the 64 at full speed.

### The Desktop's profile retrained after the shared host library (2026-12-13)

Retrocore Desktop's first phase moved the machines behind `IDebugTarget`,
their steppers and the code Desktop's `MachineHost` loop calls from `Retrocore.Debug.dll` into `Retrocore.Hosting.dll`.
The profile names methods by their assembly: the shipped one names `Retrocore.Debug` and never `Retrocore.Hosting`, so
its entries for the moved methods no longer matched. It was retrained on the change with the unchanged corpus
(`tools/Update-DesktopPgoCorpus.ps1`). Same source, Release Native AOT, `--Ot`, `x86-64-v3` (each build's `--mibc`
checked in its `.ilc.rsp`), the shipped profile against the new one and a build without one, three alternating rounds
at affinity `0x50`, medians in MHz:

| Workload | Shipped | New | None |
| --- | ---: | ---: | ---: |
| IIe, `--benchmark 10`, host at max speed | 60.47 (59.48-60.61) | 61.06 (60.24-61.75) | 47.16 (39.95-48.35) |
| IIe, its `StepCycle` | 35.20 (34.81-35.56) | 45.68 (45.52-46.31) | 31.58 (30.01-32.00) |
| IIe, its `RunCycles` | 60.54 (60.32-61.00) | 61.36 (61.16-61.70) | 48.34 (47.95-48.51) |
| IIe, graphics disk, in the window | 59.88 (59.12-60.20) | 60.50 (60.29-60.54) | 46.52 (46.41-46.69) |

Two more alternating rounds in the window, shipped against new: the IIe with an active stereo Mockingboard 33.70
(33.66-33.74) against 35.01 (34.75-35.26), and with the Disk II's motor on 36.55 (36.47-36.62) against 36.31
(36.30-36.32). The other cores idle, `--benchmark 3`, three alternating rounds:

| Workload | Shipped | New | Change |
| --- | ---: | ---: | ---: |
| PET | 56.62 (56.39-56.70) | 55.60 (55.09-55.90) | -1.8% |
| VIC-20 | 39.74 (38.18-39.79) | 40.36 (39.05-40.44) | +1.6% |
| Atari 800 | 13.58 (13.54-13.66) | 13.69 (13.61-13.76) | +0.8% |
| BBC Micro | 26.77 (26.56-26.79) | 26.67 (26.49-26.81) | -0.4% |
| Model I | 107.30 (106.14-107.53) | 159.68 (159.24-159.99) | +48.8% |
| CoCo 2 | 43.65 (43.52-43.68) | 50.16 (50.13-51.00) | +14.9% |
| 64 | 17.20 (16.79-17.28) | 17.22 (17.20-17.22) | +0.1% |

`StepCycle`, the Model I and the CoCo lost most of what the profile gave them when their code moved; the new profile
gives it back. The PET's ranges do not overlap, a loss under 2%; the rest overlap. Kept. Stepping and batching end
alike on every IIe workload with the new build. The Lisa was not measured: its ROM dumps are not on this machine.

### The Desktop's profile retrained after the shared host library's namespace (2026-12-13)

The code that moved into `Retrocore.Hosting` kept the `Retrocore.Debug` namespace, and the profile above was trained
on it. A follow-up gave it the library's own namespace, `Retrocore.Hosting`; the profile names methods by their type's
namespace too, so its entries for that code stopped matching. It was retrained on the renamed source with the
unchanged corpus. Same source, Release Native AOT, `--Ot`, `x86-64-v3` (each build's `--mibc` checked in its
`.ilc.rsp`), the profile above against the new one, three alternating rounds at affinity `0x50`, medians in MHz:

| Workload | Above | New | Change |
| --- | ---: | ---: | ---: |
| IIe, `--benchmark 10`, host at max speed | 61.09 (60.72-61.16) | 61.75 (60.52-62.16) | +1.1% |
| IIe, its `StepCycle` | 35.92 (35.66-36.43) | 46.61 (46.45-46.65) | +29.8% |
| IIe, its `RunCycles` | 61.34 (59.15-61.44) | 62.34 (60.32-62.45) | +1.6% |
| IIe, graphics disk, in the window | 60.88 (60.72-61.27) | 61.10 (61.08-61.15) | +0.4% |
| IIe, active stereo Mockingboard, in the window | 34.12 (33.84-34.14) | 33.42 (33.38-33.42) | -2.1% |
| PET, `--benchmark 3` | 57.13 (56.92-57.16) | 56.69 (56.22-57.07) | -0.8% |
| VIC-20 | 40.18 (39.48-40.40) | 39.66 (39.08-40.17) | -1.3% |
| Atari 800 | 13.69 (13.69-13.91) | 14.43 (14.40-14.56) | +5.4% |
| BBC Micro | 26.76 (26.06-26.79) | 27.04 (26.78-27.07) | +1.0% |
| Model I | 107.76 (106.59-107.90) | 160.34 (158.27-160.91) | +48.8% |
| CoCo 2 | 43.65 (42.24-43.76) | 50.40 (50.31-50.60) | +15.5% |
| 64 | 17.23 (17.16-17.24) | 17.45 (17.44-17.50) | +1.3% |

The rename cost `StepCycle`, the Model I and the CoCo what the retrain above had given back, as the move had; the new
profile gives it back again. The Mockingboard's ranges do not overlap, a loss of 2%; the rest overlap or gain. Kept.
Stepping and batching end alike on the IIe with the new build. The Lisa was not measured: its ROM dumps are not on
this machine.

## The Desktop's profile trained on the other machines (2026-12-21)

P-E2. The Desktop's profile, last trained on 2026-12-13, covered the IIe, the 64 and six idle machines. The Altair,
Kaypro II, Models II, III, 4 and 100, ColecoVision and Apple III ran natively at 43-71% of their JIT speed. Six of them,
tried under the JIT without dynamic PGO, slowed as much or more, so the missing profile was the cost.
The corpus now also trains the Apple-1, Apple III, C128, OSI 400, Models II, III, 4 and 100, Altair, Kaypro II,
ColecoVision, Adam, Lisa and Alto, idle at their prompts: 25 workloads.

Both sides are Native AOT publishes of `fb418574`, with the bundled profile and with the new one, the new one also with
the compiler switch below. Each figure is the change in `--benchmark`'s `RunCycles` rate in two passes, the builds side
by side on a core each and then swapped. The MHz are the first pass's.

| Workload | Before, MHz | After, MHz | Change |
| --- | ---: | ---: | ---: |
| Altair | 69.0 | 193.4 | +180%, +205% |
| Altair, disk | 60.5 | 157.9 | +161%, +159% |
| Kaypro II | 67.3 | 169.5 | +152%, +153% |
| Kaypro II, CP/M | 56.7 | 128.9 | +127%, +125% |
| Model II | 46.8 | 95.6 | +104%, +101% |
| Model 100 | 46.0 | 88.5 | +92%, +102% |
| ColecoVision | 59.0 | 111.9 | +89%, +92% |
| Model 4 | 71.6 | 110.5 | +54%, +56% |
| Apple III | 37.9 | 58.1 | +54%, +54% |
| Apple-1 | 87.8 | 130.1 | +48%, +51% |
| OSI 400 | 99.3 | 142.2 | +43%, +42% |
| Model III | 73.1 | 93.8 | +28%, +55% |
| Adam | 9.4 | 12.5 | +33%, +35% |
| C128 | 12.6 | 16.1 | +28%, +31% |
| Lisa | 40.9 | 48.8 | +19%, +19% |
| Atari 800 | 15.6 | 18.2 | +17%, +16% |
| C64 | 16.9 | 18.9 | +12%, +12% |
| Atari 800, DOS 2.0S disk in an 810 | 11.4 | 12.6 | +11%, +11% |
| Apple IIe, Mockingboard | 31.1 | 34.2 | +10%, +11% |
| Apple IIe, math | 53.2 | 58.2 | +9%, +11% |
| C64, 1541 | 10.9 | 12.0 | +10%, +10% |
| Apple IIe, graphics | 51.7 | 55.8 | +8%, +10% |
| Alto | 44.7 | 48.8 | +9%, +9% |
| Apple IIe, active disk | 36.0 | 38.5 | +7%, +6% |
| C64, the training cartridge | 6.7 | 7.1 | +6%, +7% |
| VIC-20 | 41.1 | 43.5 | +6%, 0% |
| CoCo 3 | 32.5 | 32.9 | +1%, +2% |
| Model I | 165.6 | 165.0 | 0%, +2% |
| Model I, disk | 111.6 | 114.2 | +2%, 0% |
| BBC Micro | 32.5 | 32.5 | 0%, +2% |
| CoCo 2 | 49.0 | 49.0 | 0%, -1% |
| PET | 56.3 | 55.9 | -1%, -1% |
| PET, 4040 | 11.4 | 11.3 | -1%, -1% |
| VIC-20, 1541 | 18.9 | 18.5 | -2%, -1% |
| Apple IIe, idle | 54.4 | 53.4 | -2%, -3% |

Correctness: with the new profile and the switch, a native build of the same code and a JIT build ran 35
configurations, these among them, for 12 seconds of the machine's clock (4 for the Adam, Lisa and Alto). The program
counter and picture along the way and the 64K the processor sees at the end were the same in each,
leaving out the Apple III's $C000-$CFFF, where its clock reads the host's time.

Kept. No loss is over 3%; the idle IIe, which the corpus does not train, comes nearest. The TI-99/4A is not measured:
its ROMs were not on this machine. The Macintosh joined the Desktop later and is neither trained nor measured.

Merged with `f27095b4`, whose later changes the profile was not trained on, the same comparison still gained, and no
`RunCycles` rate fell by more than 4%. The Kaypro II gained less, 57% idle and 53-55% in CP/M (52.9 to 83.1 MHz idle):
its serial input, keyboard sound and second model came after the training, so the next refresh should regain some.

What training taught, the first point from two trainings of this corpus and the rest from throwaway profiles of an idle
console harness:

- Trainings differ. One on `2e5b9ea3` left the 64 at its old speed on `fb418574`, though only comments had changed in
  the 64's code between them; the retraining on `fb418574`, kept here, gave it 12%. The idle IIe went the other way,
  from 10-12% faster to 2-3% slower, but its bus had changed, so that may not be chance. Measure every machine after
  each training, and don't put a change of that size on one machine down to its code alone.
- Training the CoCo 3 as well took 13% from the CoCo 2, whose code it shares over another bus, for 11% on the CoCo 3.
  It is left out.
- Merging new training into the old profile kept the old one's stale entries: the Atari 800 ran at 16.0 MHz with them
  and 19.5-20.0 without. Train the corpus afresh.
- .NET 11.0.0 miscompiled `AssemblyAlsoNames.Collect` with one of these profiles: a `foreach` over a collection it
  doesn't change threw "Collection was modified", so the Apple-1, IIe and C128 didn't start. The profile kept here
  does not trigger it, but another could, so the Desktop is compiled with
  `JitObjectStackAllocationConditionalEscape=0`, which cured it. On eight machines it cost nothing: every rate was
  within 3%, but for the Altair, up to 6% faster.
- A copy of the 6502 of its own for the Atari, 64 and BBC, through a struct over each bus, gave 1-2% natively with a
  profile trained on it. Rejected again.

## Renderers, the 410 and the VIC's sound (2026-12-21)

What was left of a review of the whole code base, on base `e1dc97cd`. `RenderAndDeviceBenchmarks` draws one frame for
the host, and `Vic6560SoundBenchmarks` runs the VIC's sound. BenchmarkDotNet in process, 5 warm-up and 10 measured
iterations of 200 ms, Release .NET 11 JIT, affinity `80` (`0x50`), three interleaved rounds, base then change; the
medians of the rounds' means. The renderers' costs are per frame, not per emulated cycle.

| Change | Benchmark | Before | After | Gain | Decision |
| --- | --- | ---: | ---: | ---: | --- |
| Apple II lines: a column's 14 dots worked out as one pattern and written as whole pixels, in place of dividing each pixel's place by 7 and 14 | `Apple2Text` | 326 µs | 153 µs | 53% | Kept. `RenderExactnessTests` matches the old renderers' hashes here and below. |
| | `Apple2Hires` | 623 µs | 295 µs | 53% | Kept. |
| | `Apple2RgbHires` | 750 µs | 221 µs | 71% | Kept. |
| | `Apple2DoubleHires` | 955 µs | 92.8 µs | 90% | Kept. |
| | `Apple2GreenHires` | 436 µs | 159 µs | 63% | Kept. |
| PET, VIC, VIC-II and serial terminal: each pixel written as one value, not four bytes | `Pet` | 67.1 µs | 24.6 µs | 63% | Kept. |
| | `Vic` | 31.9 µs | 11.4 µs | 64% | Kept. |
| | `Vic2` | 48.3 µs | 17.8 µs | 63% | Kept. |
| | `Terminal` | 85.8 µs | 69.8 µs | 19% | Kept. |
| VDC: a character's pixels as one 16-bit pattern, clipped once | `Vdc` | 604 µs | 470 µs | 22% | Kept. Clipping alone went from 579-586 µs to 512-581, which was not enough. |
| 410: a playing tape's level looked up again only near its next change | `AtariTapePlaying` | 6.50 ns/cycle | 2.23 ns/cycle | 66% | Kept. `AtariTapeTests.EveryCyclePlaysTheTapesLevel` compares every cycle with the old formula. |
| VIC sound: one count for the four prescalers, and the mix worked out again only on a change | `Heard` | 8.83 ns/cycle | 7.35 ns/cycle | 17% | Kept. `Muted` is level: 3.80 and 3.90, overlapping. |
| The language server's analyses: each source path made full once | `AnalysisLintBenchmarks.AnalysesUnchanged`, AppleSoft | 5.60 ms | 5.00 ms | 11% | Kept. Two rounds; the MOS root gave 12% and 7%, Business BASIC's second round was too noisy, and `EditPath` is level. |

Tried and dropped, for no gain:

- `Sn76489`'s channels as inline arrays: 3.09 ns a clock before and after in a ColecoVision with a Super Game Module.
- `ColecoAudio` keeping its last mix: 3.14 ns before, 3.24 after, slower.
- `Queue.Count` in place of `TryDequeue` in the Model I, Model 100 and Kaypro keyboards, an early return in an idle
  `SerialSender`, and a table for the CoCo's DAC. In `MachineLoopBenchmarks` the best of three rounds were level:
  trs80-model1 6.82 ns before and 6.80 after, and in that order trs80-model100 12.67 and 12.44, coco2 27.55 and 27.56. The Kaypro was not measured.
- A compare in place of `VicII`'s remainder for the cycle its next graphics load falls in: c64 55.5 ns before, 57.3 after.

Native AOT, both trees published with the bundled profile, `--benchmark`, affinity `0x50`, medians of the host at max
speed in MHz:

| Machine | Base | Change | Rate change |
| --- | ---: | ---: | ---: |
| VIC-20 | 36.0 | 41.2 | +14% |
| Atari 800, BASIC | 14.9 | 15.8 | +6% |
| Commodore 64 | 14.9 | 16.6 | no gain claimed: two of the base runs and one of the others were disturbed, and the best runs were 16.6 and 16.8 |
| Apple IIe | 60.9 (60.2-61.3) | 60.0 (58.1-60.5) | -1.5%, overlap |

The IIe ran eight alternating pairs at `--benchmark 4`, each kept only if the machine was idle before and after it.
The others ran five pairs at `--benchmark 2` while the machine was at times in use, so take them as rough. The bundled
profile was not retrained: its entries for the line renderer's removed methods no longer match, but the renderer runs
once a frame and the IIe's loss is under the 3% that counts here. Retrain with the next change to the IIe's paths.

## Atari GTIA playfield without objects (2026-12-19)

In the ordinary video modes, a colour clock with no lit player or missile bits selects one playfield colour or the
background. After applying delayed writes and shifting the objects, take that colour directly instead of evaluating
the priority gates. High-resolution pixels still use PF2's hue and PF1's luminance on the lit half-clocks. Special
GTIA modes and clocks with lit objects still run the gates and latch collisions as before.

Windows x64, Ryzen 7 9700X, Release .NET 11.0.0, base `f03b9809`. Desktop `--benchmark 2`, pinned to `0x50`,
three paired runs in alternating order. Each Atari run advances 71,590,912 machine cycles from the settled state;
each IIe run advances 40,819,200. The benchmark checks stepped and batched state and frame parity before timing.
Max-speed host throughput in MHz, median (range):

| Runtime | Workload | Base | Fast path | Rate change |
| --- | --- | ---: | ---: | ---: |
| JIT | Atari 800, BASIC | 11.72 (11.50-11.92) | 14.58 (14.19-15.10) | +24.4% |
| JIT | Atari 800, DOS 2.0S disk in 810 | 10.96 (10.93-11.02) | 13.14 (13.13-13.17) | +19.9% |
| JIT | IIe | 54.44 (54.17-55.82) | 55.61 (55.08-55.66) | +2.1%, overlap |
| Diagnostic AOT | Atari 800, BASIC | 13.99 (13.53-14.08) | 16.84 (16.60-16.99) | +20.4% |
| Diagnostic AOT | Atari 800, DOS 2.0S disk in 810 | 10.88 (10.59-10.90) | 12.28 (11.93-12.40) | +12.9% |
| Diagnostic AOT | IIe | 61.19 (60.20-62.29) | 59.08 (58.69-60.93) | -3.4%, overlap |

A five-pair recheck of the IIe AOT guardrail at `--benchmark 4` gave 60.79 (59.88-61.79) versus
59.96 (56.62-61.30), -1.4% with overlapping ranges.

A synthetic JIT guardrail set up a 192-line display list with four players and four missiles active. It advanced
56,000,000 machine cycles per run after 28,000,000 warm-up cycles, with the same affinity and pair order.
The ordinary-mode median rose from 22.35 (22.20-22.51) to 23.75 (23.08-24.12) MHz. GTIA mode 10, which
always uses the priority gates, was 19.79 (19.30-19.97) versus 20.09 (19.85-20.12) MHz, within noise.
Both arms in each mode produced identical frame hashes and collision registers and allocated zero bytes during the
timed calls. This guardrail tests the graphics-heavy loop, not Desktop presentation or game throughput.

BenchmarkDotNet 0.16.0-preview.2, short job, .NET 11 JIT, `MachineLoopBenchmarks.RunCycles`, affinity 80
(`0x50`), verified the prompt and the expected cycle work. The active 810 case also verified that the program kept
the drive busy. The arms matched on settled memory and frame hashes and allocated the same amount: zero at the
prompt, and 3,952 bytes per 6,400,000 cycles with the drive active (rounds below the displayed per-cycle precision).
The short job's intervals are wide; the paired Desktop runs above establish the host gain.

| Workload | Base mean / error / SD, ns/cycle | Fast path mean / error / SD, ns/cycle |
| --- | ---: | ---: |
| `atari800` | 66.56 / 19.84 / 1.088 | 64.69 / 55.93 / 3.066 |
| `atari800-810-active` | 96.15 / 29.96 / 1.642 | 81.91 / 42.61 / 2.335 |

Two 1 ms ETW captures of equal 286,363,648-cycle runs (`--benchmark 8`, JIT, filtrace 0.6.3) scoped to the
host thread's `MachineHost.Run` found 25,798 versus 16,302 samples. `Gtia.Resolve` was 3,327 samples (12.9%) before
and had no samples under the host after. `Gtia.Clock` also ceased to appear as a standalone frame there; caller
attribution can change with inlining, so absence of that frame is not absence of rendering work. Matching portable
PDBs mapped nearly all sampled managed frames to source, but only 25-26% of all frames resolved to a method.
Use the uninstrumented pairs, not this trace delta, for the throughput estimate.

The Atari library built on .NET 10 and 11. All 293 selected Atari, GTIA, POKEY and sound-exactness tests passed,
including the MAME boot comparisons. The new playfield test caught a deliberate one-register colour error and
passed after it was restored; the seeded GTIA and CTIA frame and collision oracles remained unchanged.

Native publishes with the stock settings failed on the unchanged branch at `LaunchMedia.Cartridges` (IL2026 and
IL3050). The diagnostic builds downgraded only those two warnings, used the same bundled profile, and verified
`--Ot` and `x86-64-v3` in both compiler responses. These figures are not a clean shipping-publish result. The
corpus includes Atari 800 and the change moves profiled rendering work, so the full 11-workload corpus was
retrained outside the shipping path. All workloads passed stepped/batched parity and produced instrumented
profiles; Atari 800 contributed 746 instrumented methods. The actual compiler response used the staged
profile with the same `--Ot`, ISA and warning demotions. On the same GTIA source, five interleaved diagnostic
AOT pairs (`--benchmark 4`, affinity `0x50`) gave:

| Workload | Bundled PGO, MHz (range) | Fresh PGO, MHz (range) | Host rate change |
| --- | ---: | ---: | ---: |
| Atari 800, BASIC | 16.94 (16.33-17.08) | 16.40 (16.17-16.42) | -3.2% |
| Atari 800, DOS 2.0S disk in 810 | 12.25 (11.57-12.43) | 11.92 (11.86-12.08) | -2.7% |
| Apple IIe control | 60.88 (59.91-62.27) | 60.98 (60.05-61.39) | +0.2% |

Keep the bundled profile and provenance unchanged. The fresh profile did not improve the target workloads
and has not passed a clean native publish. Retraining the unchanged `f03b9809` source with the same corpus
likewise slowed BASIC: 14.24 (14.15-14.35) to 13.41 (13.37-13.50) MHz, -5.8%, over five interleaved pairs
at `--benchmark 2`. The slowdown is not specific to GTIA. Compare the fresh and bundled profiles within each
source revision; the two experiments used different timing windows.

### External throughput check

MAME 0.289, `a800 -ramsize 48K -sio "" -cart1 <Atari BASIC rev. C> -bench 40`, pinned to the same cores:
37.86-41.24x real time, median 40.91x. MAME reports its usual two `ROM NEEDS REDUMP` notices for the OS chips;
the existing boot oracle compares these chips' behavior against Retrocore. Retrocore's diagnostic AOT result above
is 9.41x for the BASIC workload. Treat this as a headless throughput gap, not an equal-fidelity comparison:
the boot oracle documents MAME taking ANTIC DMA a scan line at a time, whereas Retrocore uses the actual bus
cycles. How much of the gap that accounts for has not been measured. In the post-change JIT trace, `Pokey.Tick`,
`AtariBus.Tick` and `AtariMachine.MachineCycle` make up 61.5% of the scoped host's self samples; the headless
host and the raw `RunCycles` rates are close. Investigate these device and cycle costs before blaming the host.

Desktop's headless benchmark disables playback but the default Atari sound configuration still attaches the
PCM sink. Five same-binary diagnostic AOT pairs on the GTIA build with bundled PGO (`--benchmark 4`, affinity
`0x50`) isolated detaching it via `sound: "off"`. BASIC went from 16.93 (16.85-17.11) to 17.38 (17.25-17.52)
MHz, +2.7%; DOS/810 went from 12.25 (12.07-12.35) to 12.76 (12.67-12.78) MHz, +4.2%. The 9.71x muted
BASIC result remains well short of MAME's 40.91x; PCM is not the main explanation. This comparison does not
change the default or the max-speed audio policy.

## Every machine, startup, the editor and media (2026-12-25)

Measured on a Ryzen 7 9700X, so don't compare these figures with the 9950X3D's above. Unless noted they are Native AOT,
the bundled profile, `--benchmark` pinned to `0x50`, host at max speed in MHz, median [range] of interleaved runs.

### Where the branch stands against main

Main `0894c63d3` against the branch at `447b03162`, five rounds on an idle machine. Machines not listed were within 3% or
had overlapping ranges, apart from the Desktop's hold delay described under Traps, which is since fixed.

| Machine | Main | Branch | Change |
| --- | ---: | ---: | ---: |
| Adam | 10.13 [10.08-10.14] | 17.29 [17.26-17.43] | +71% |
| IBM PC | 16.38 [16.23-16.57] | 24.50 [24.37-24.59] | +50% |
| VIC-20 with a 1541, idle | 18.70 [18.17-18.78] | 26.79 [25.37-27.05] | +43% |
| Tandy 1000 | 20.93 [20.66-20.98] | 27.57 [27.34-27.92] | +32% |
| Atari 800 | 13.16 [13.03-13.27] | 16.63 [16.58-16.72] | +26% |
| C64 with a 1541, idle | 11.68 [11.64-11.92] | 14.45 [14.42-14.67] | +24% |
| Atari ST | 29.07 [27.83-29.20] | 35.89 [35.19-36.05] | +23% |
| Alto | 34.87 [34.79-35.10] | 40.42 [40.16-40.74] | +16% |
| Macintosh Plus | 106.87 [103.29-107.91] | 122.37 [121.23-124.45] | +15% |
| Apple IIgs | 15.41 [15.26-15.43] | 16.63 [15.99-16.72] | +8% |

### Kept: machines

| Change | Measured alone | Notes |
| --- | --- | --- |
| Adam, ST: the 6801s' call tracking detached while running freely | Adam 9.57 → 14.26, ST 27.63 → 28.58 | It took 29.5% of the Adam's time. Stepping still tracks. |
| Alto and Mesa, IMSAI's FIF: the same | Alto 34.29 → 37.88, IMSAI with FIF 29.84 → 38.96 | |
| 6801: no capture polling on a constant pin, ROM read directly | Adam 14.11 → 15.36, ranges touch | Chip benchmark 14.54 → 12.81 ns. |
| POKEY: the fast path covers the states the Atari's OS leaves the chip in | 12.34 → 13.52 | It was taken 0 times in 4.7 M ticks before. |
| Atari: SIO, 410 and printer only with work to do; GTIA draws in runs | 13.24 → 16.31, the pair | |
| 1541: sleeps through proven repeats of its idle loop, motor off | C64 11.10 → 13.93 | Asleep 88.7% of the time. A repeat is proven by equal registers, RAM and inputs. The busy drive is level. |
| IBM PC, Tandy: idle DMA, sound in runs, idle devices, 8253 to its next event | PC 25.18 → 29.16, Tandy 19.19 → 26.99 | |
| IBM PC: cards called directly, idle serial and unplugged inputs skipped | PC 18.97 → 24.02 | The PC's new devices had cost main about 40%. |
| Apple IIgs: devices at due clocks, fast reads by page | 15.69 → 17.62 | 256 KiB a bus. |
| ST: RAM and ROM read directly, MFP timers deferred to their next event | 29.32 → 32.05 | |
| 68000: decoded micro-programs cached | Mac Plus 101.0 → 107.6, ST +3% | About 300 KiB a CPU. |
| Macintosh Plus: devices other than the VIA on deadlines | 107.6 → 116.0 | The SE and Classic take the full path. |
| TMS9918: scan-line deadlines, eight dots at a time | MSX 44.43 → 47.44 | No gain claimed elsewhere. |
| BBC: a ring for the character pipeline, fixed pixel writes | JIT loop 30.95 → 29.62 ns, direct Mode 7 −45% | AOT is level. |

### Kept: what a user feels

| Change | Before | After |
| --- | ---: | ---: |
| Edit to diagnostics, AppleSoft (`EditToDiagnostics`, JIT) | 513 ms, 425 MiB | about 62 ms, 64 MiB |
| ROMs on a restart or changed setting (JIT): IIe, IIgs, Atari ST | 290, 750, 718 ms | 8, 13, 14 ms |
| Window waiting for a machine at max speed, p99 | 4.02 ms | 0.29 ms |
| Window blocked while sound opens at Start | 35 ms | 0.36 ms at worst; the machine waits instead, so its first sound is kept |
| Sound queued | 111-190 ms | 42 ms |
| Debug host's frames | 21.7 a second | 30.0 |
| Wake-up while muted, p99 | 25 ms | 2 ms |
| First history checkpoint of a 32 MiB disk | 14.8 s | 2.1 s |
| Later checkpoint of a 32 MiB disk | 400 ms, 492 MB | 64 ms, 11 MB |
| Stop with 5,000 versions kept | 442 ms | 0.4 ms; 565 ms at worst, behind a running clean-up |
| Paste 5,000 characters (opt-in) | 201 s | 4.1 s |
| Print a page (opt-in) | 72 s | 2.0 s |

### Rejected

| Candidate | Measured | Why |
| --- | --- | --- |
| ST: all devices run at events | host 28.00 → 27.29, `RunCycles` +4.1% | Video slots and the 6301's cycles still ran one at a time inside. |
| ST: Shifter slots in runs | −6.2% | |
| ST: idle floppy controller returns early | +2.3%, overlap | |
| Alto: idle disk bit cells counted | overlap | ROM0 leaves WFFO set, so idle cells still advance the word counter and can change KDATA. |
| BBC: VIAs on a shared clock | +2.3%, overlap | |
| Adam: 6801 nodes sleep when idle | not built | Repeats are half of all cycles, but only about 7% make no peripheral access. |
| IIgs: sound level reused | +2.3%, overlap | |
| PC: display card called directly, on its own | +0.9%, overlap | |
| C128 Z80: call tracking detached | CP/M +8%, default `RunCycles` −7% | |
| Fast disks held through short gaps | Model III boot 2.94 → 2.46 s, overlap | Changes default behavior; the gaps come to about 0.54 s. |
| Copy-on-write pages for block disks | not built | The lock is held 0.06-2.6 ms. |
| Save outside the machine's lock | not built | It holds the guest 7.5-24 ms for a floppy, 77-83 ms for 32 MiB, but splitting it races with checkpoints, eject and shutdown. |

### Not finished then

The two `wip` branches are local to the owner's PC.

- `perf/wip-asmhot`: ca65 preprocessing on spans and fewer substitution allocations. Its output matches and its tests
  pass; its speed isn't measured. `PrepareCa65` led the self samples of a IIe or IIgs build.
- `perf/wip-lsp2`: the SDK index built on several threads, since [tried and measured](#the-slowest-machines-and-the-profile-trained-on-the-pcs-the-st-the-iigs-and-the-msx2s)
  as not worth its CPU time.
- The Lisa's floppy state machine is 19% of its host time.

### Traps

- A checkpoint taken while other work ran showed the C64 9% slower. Five rounds on an idle machine showed it level. Make
  the deciding run on an idle machine.
- A run that starts from `HoldAt` includes the time the run thread takes to notice. When the 1 ms timer was released for a
  held machine, that delay read as 3-8% off the host path while `RunCycles` was level. The thread is now woken.
- SDL's resampler keeps seven frames, so once the playback ratio isn't 1 a dry stream never reports an empty queue. Count
  underruns with `SDL_GetAudioStreamAvailable`.
- `filtrace` 0.10.0 names Native AOT frames from the published PDB (`--symbols`); 0.6.3 doesn't.

The bundled profile was retrained once these were on main, below.

### The Desktop's profile retrained, on five more machines

Trained afresh on `65285c812`, with .NET SDK 11.0.101 and the SDK's own ROMs. The corpus gains the Mac Plus, TI-99/4A,
SVI-728, IMSAI and Spectrum 48K, whose ROMs can be built here now. Same source, three profiles, five interleaved rounds
on an idle Ryzen 7 9700X, host at max speed in MHz, medians. "Same" is the retrained profile without the five.

| Machine | Old | Same | With the five | Change |
| --- | ---: | ---: | ---: | ---: |
| IMSAI | 100.1 | 99.7 | 218.0 | +118% |
| SVI-728 | 50.9 | 51.5 | 81.2 | +60% |
| Spectrum 48K | 53.9 | 53.8 | 84.1 | +56% |
| Model 100 | 60.1 | 87.5 | 87.2 | +45% |
| TI-99/4A | 189.0 | 189.3 | 263.8 | +40% |
| Alto | 40.3 | 51.3 | 51.3 | +27% |
| Mac Plus | 126.6 | 129.5 | 157.8 | +25% |
| CoCo 2 | 38.9 | 49.0 | 48.3 | +24% |
| Kaypro II | 71.9 | 87.4 | 87.1 | +21% |
| Atari 800 | 16.9 | 20.0 | 19.7 | +16% |
| BBC | 29.5 | 33.6 | 33.8 | +15% |
| C128 | 14.3 | 15.6 | 16.0 | +12% |
| C64 with a 1541 | 14.7 | 15.6 | 16.0 | +9% |
| Adam | 17.0 | 18.2 | 18.1 | +7% |
| IIe | 52.9 | 59.3 | 55.0 | +4% |
| Model III | 104.0 | 110.0 | 102.2 | -2% |
| Tandy 1000 | 23.8 | 24.0 | 23.0 | -3% |

| Workload trained on, so not held out | Old | Same | With the five |
| --- | ---: | ---: | ---: |
| IIe math | 51.6 | 57.6 | 54.4 |
| IIe graphics | 50.6 | 55.6 | 52.3 |
| IIe Mockingboard | 32.4 | 35.7 | 34.6 |
| IIe active Disk II | 36.0 | 39.7 | 37.8 |
| C64 cartridge, PAL | 7.05 | 7.74 | 7.85 |

Kept, with the five. The Altair gained 8%, and the other machines measured were within 5% of the old profile. Only the
Tandy and the Model III were slower with ranges apart, the Model III's barely. The price is the IIe's: 4% faster, where the old corpus would have given it 12%. All 93 machines in
the Desktop's catalog start, and their batched runs end where stepping does. The PCs, the ST and the MSX2s are still not
trained, as their ROMs can't be built here.

## 2026-12-26: machines slowed by features for others, and idle PC devices

Two features had slowed machines that don't use them, and no test could see it. Native AOT Desktop on a Ryzen 7 9700X,
pinned, host at max speed in MHz, medians of three interleaved rounds of 34 machines. "Before" is main at `c83cf23bf`.

| Machine | Before | After | Change | Why |
| --- | ---: | ---: | ---: | --- |
| IBM PC | 22.0 | 32.5 | +48% | Idle devices sleep |
| Tandy 1000 | 22.6 | 28.8 | +28% | Idle devices sleep, before the drawing change below |
| Apple IIe | 50.4 | 57.8 | +15% | The IIc Plus's work (#1431) is off the shared path, which had cost 11% |
| TRS-80 Model I | 138.2 | 156.3 | +13% | The R800's cycles (#1385) are out of the Z80's dispatch |
| Model III | 101.7 | 109.3 | +8% | The same |
| Model 4, Model II | 101.9, 87.9 | 107.3, 92.3 | +5% | The same |
| ColecoVision | 114.0 | 118.2 | +4% | The same |

- **IBM PC and Tandy.** The printer, game and serial adapters, cassette, keyboard and typist were asked every clock whether
  they had work. One flag now takes them off the clocked path until a port access or host input wakes them. The PC's default
  cards sleep for 99.8% of the time. Old and new matched through 1.9 billion clocks of random input and real BIOS runs.
- **Tandy text drawn eight dots at a time:** a further +5.0% and +5.8%, from two build folders. No repeatable gain on the PC.
- The bundled profile isn't retrained. The IIe is back to its speed with the present one, and the PC's and the Tandy's code
  isn't in the corpus. Retraining may still help the Z80, whose `Tick` changed shape.

| Tried | Result | Note |
| --- | --- | --- |
| The 8237's idle state kept in a field | PC +5.6% and +3.7%, Tandy -1.4% and -0.9% | Not kept. A form for the PC alone isn't measured. |
| A short path for PC clocks with no wait, DMA or command edge | +1.5% and -0.7% | Didn't repeat. |

**Trap:** one copy of an executable ran the CoCo 2 at 33 MHz, and an identical copy at 48. The slow one missed the L1
instruction cache 40 times as often, and was fast again once Windows reloaded its image, so the likely cause is which
physical pages held the code. More rounds of one copy can't show this. Confirm a surprising result with a second copy of
the executable.

### The slowest machines, and the profile trained on the PCs, the ST, the IIgs and the MSX2s

Host at max speed in MHz, Native AOT on a Ryzen 7 9700X, pinned, medians of three interleaved rounds, each machine idling
as a launch builds it. "Main" is `b2b8d3536`; "Code" is #1498, #1499 and #1506 with the old profile, timed against it. "Old
profile", "Same" (retrained without the nine new configurations) and "With" are another run, which also has the Adam's change
(#1500).

| Machine | Main | Code | Old profile | Same | With |
| --- | ---: | ---: | ---: | ---: | ---: |
| PCjr | 20.7 | 34.9 | 35.1 | 35.7 | 51.4 |
| IBM PC, EGA | 18.6 | 30.7 | 31.4 | 31.1 | 41.0 |
| IBM PC, MDA | 18.9 | 27.8 | 28.5 | 28.5 | 34.3 |
| IBM PC, CGA | 32.6 | 33.0 | 33.6 | 34.3 | 47.4 |
| PC AT, CGA | 16.6 | 26.6 | 26.5 | 26.7 | 36.4 |
| PC AT, EGA | 16.0 | 25.7 | 25.9 | 25.8 | 33.0 |
| Tandy 1000 | 29.6 | 29.4 | 30.0 | 29.7 | 49.2 |
| FS-A1ST | 44.3 | 71.6 | 72.3 | 72.2 | 85.4 |
| FS-A1WX | 37.2 | 54.9 | 55.4 | 58.7 | 62.4 |
| NMS 8250 | 47.8 | 53.0 | 53.4 | 56.4 | 60.6 |
| SVI-728 | 79.6 | 76.1 | 75.6 | 85.9 | 80.3 |
| Atari ST | 34.7 | 38.5 | 38.9 | 38.9 | 49.3 |
| Apple IIgs | 18.5 | 18.9 | 18.8 | 18.8 | 24.8 |
| Lisa | 48.5 | 57.8 | 58.1 | 57.9 | 57.8 |
| TI-99/4A | 215.9 | 242.6 | 241.7 | 271.9 | 270.5 |
| Mac Plus | 151.0 | 161.1 | 159.1 | 163.9 | 157.7 |
| Adam | 18.0 | 18.0 | 20.4 | 21.2 | 20.7 |
| IIe | 57.7 | 57.5 | 57.4 | 59.9 | 59.1 |
| Model II | 114.9 | 113.7 | 113.6 | 99.2 | 99.9 |
| Apple-1 | 123.8 | 124.7 | 124.7 | 104.8 | 118.1 |
| OSI 400 | 146.0 | 147.9 | 149.8 | 138.2 | 142.1 |

The profile with the nine is kept. The owner accepted the Model II's loss, which comes from retraining and not from the nine.
All 97 machines in the Desktop's catalog start with it, and their batched runs end where stepping does. An FS-A1ST's short
run counts its Z80 start; over three seconds the code took it from 25.4 to about 46.

| Tried | Result | Note |
| --- | --- | --- |
| Matching load and store widths in the 8088's and 80286's `Transfer` | No difference | The disassembly changed as meant. A line's samples don't prove a stall. |
| The timer's quiet run on the PCjr | 32.4 to 31.2 | It gains 4% on the AT, where it is kept. |
| Counting the WD1772's spin-up with no disk in bulk | ST +9%, +4% over a longer run | Only while the ST looks for a missing disk. |
| Sleeping the ST's keyboard processor | not built | 0.25% of its cycles can be skipped. |
| A table of the 6801's opcode shapes | Adam +4%, ST -3% | |
| The SDK index on several threads | 9.9 to 7.0 s, CPU +70% | One runtime setting gives 7.4 s with less CPU (#1502). |

**Traps**

- A sleeping device must stay asleep in the product, not only in the benchmark. The PCjr's floppy batching was turned off
  by Desktop's first check of a busy drive, which `--benchmark` never makes.
- A change to a machine that the profile was trained on loses its tuning. The SVI-728 read 5% slower, and was level when
  both sides were built without a profile (`-p:RetrocorePgoProfile=`).
- Many experiments timing themselves starve each other. Build and test each apart, and time all the builds in one run.

## 2026-12-27: the 80286, the PC AT and the monochrome adapter

From the owner's review of the 80286 and the PC AT, judged against a profile first. Much of it was in already. Native AOT on a
Ryzen 7 9700X, pinned, host at max speed in MHz, medians of three interleaved rounds. "Main" is `4572dd39f` with its
profile, and "New" is the two changes with a profile trained on them.

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| PC AT, CGA | 35.6 | 39.1 | +10% |
| PC AT, EGA | 32.4 | 35.2 | +9% |
| PC AT, MDA | 30.0 | 36.0 | +20% |
| IBM PC, CGA | 46.1 | 48.1 | +5% |
| IBM PC, EGA | 39.4 | 42.3 | +7% |
| IBM PC, MDA | 34.0 | 41.9 | +23% |
| FS-A1ST | 84.4 | 92.8 | +10% |
| VIC-20 with a 1541 | 27.8 | 30.5 | +9% |
| Model II | 99.6 | 105.1 | +5% |
| IIe | 59.6 | 58.0 | -3% |
| Atari ST | 49.5 | 48.2 | -3% |
| NMS 8250 | 62.1 | 60.2 | -3% |
| Adam | 21.1 | 20.3 | -4% |

Machines other than the PCs changed only by the training. With each version trained on itself, the 80286's changes alone gave
the AT 4-5%. All 97 machines in the Desktop's catalog start with the profile.

| Tried | Result | Note |
| --- | --- | --- |
| A direct path for the AT's RAM and ROM, a word at a time | +0.2% and +1.0%, overlap | Not kept: a second way to read and write memory. |
| The EGA's and MDA's division on every clock as an add and a compare | 2-13% slower | A division by a constant is a multiplication. The compare is taken 40% of the time, without a pattern, and mispredicts. |
| The profile trained on an MDA too | overlap | |
| Two training runs merged | no steadier than one | |
| Pausing before the 80286's arithmetic | not built | A late divide error would let extra prefetches run. |

**Traps**

- Training varies from run to run. Retraining main unchanged took 3-4% from the IBM PC with a CGA. Compare a change with main
  retrained the same way before blaming the code.
- The register copy, at 112 bytes twice an instruction, looked like the largest waste, and had 0.3-0.5% of the time. It was
  removed because it was wrong, and simpler without.

### The VGA and the Ad Lib

The VGA took 37-51% of the AT's time: it ran its dot clock and drew each character on every channel clock. It now counts the
clocks it owes and catches up when something reads or changes it, or when its retrace interrupt is due, and draws a line's
unbroken characters together. Host at max speed in MHz, medians of three interleaved rounds. "Main" is `09d9d99b6` with its
profile, and "New" has the changes and a profile trained on them.

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| PC AT, VGA | 21.7 | 43.9 | +103% |
| PC AT, VGA and Ad Lib | 21.6 | 43.4 | +101% |
| IBM PC, VGA | 24.1 | 53.8 | +123% |
| Tandy 1000 | 36.3 | 47.5 | +31% |
| MSX | 83.3 | 79.2 | -5% |
| IBM PC, EGA | 37.2 | 36.0 | -3% |

The last three changed only by the training, and are from seven rounds. The Tandy's gain is a loss undone: #1534 changed code
that its profile covered.

On programs of our own on an AT, with both versions trained on the PCs alone, before the last simplification:

| Program | Main | New | Change |
| --- | ---: | ---: | ---: |
| A game's picture and nine voices of music | 23.3 | 38.8 | +67% |
| Filling 256-color memory | 25.0 | 40.6 | +62% |
| Planar drawing | 23.1 | 37.2 | +61% |
| Text scrolling | 24.4 | 37.5 | +54% |
| Scrolling a dot at a time | 24.0 | 35.3 | +47% |

| Tried | Result | Note |
| --- | --- | --- |
| The YM3812's envelope speeds and vibrato steps kept | 41% less for a sample with vibrato, none without | Kept. 1-2% of an AT with music. |
| The AT's channel only counting while its cards sleep | not kept | A display is always clocked, so it never happens. |
| The profile trained on the programs too | no gain over the prompts | |

**Trap**: a VGA's dot clock can change during a memory wait, which changes when the wait ends.

### The CGA, the EGA and the monochrome adapter

The other PC cards now run on demand too, as the VGA does. Medians of three interleaved rounds, host at max speed in MHz.
"Main" is `49d012bb2` with its profile, and "New" has the changes and a profile trained on them, with a PC with an MDA added.

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| PC AT, CGA | 35.1 | 46.4 | +32% |
| PC AT, EGA | 32.0 | 43.8 | +37% |
| PC AT, MDA | 33.0 | 45.6 | +38% |
| IBM PC, CGA | 46.1 | 58.4 | +27% |
| IBM PC, EGA | 35.7 | 50.4 | +41% |
| IBM PC, MDA | 39.3 | 55.9 | +42% |

No other machine's median changed by more than 5%. On an AT, with programs of our own:

| Program | Main | New | Change |
| --- | ---: | ---: | ---: |
| CGA, a picture copied each frame | 38.5 | 47.8 | +24% |
| CGA, the card reprogrammed on each line | 35.9 | 46.3 | +29% |
| CGA, text scrolling | 39.0 | 45.9 | +18% |
| EGA, planar drawing | 31.0 | 42.0 | +36% |
| EGA, the retrace interrupt | 34.9 | 46.6 | +34% |
| EGA, text scrolling | 32.3 | 42.3 | +31% |
| MDA, text scrolling | 35.5 | 45.8 | +29% |

| Tried | Result | Note |
| --- | --- | --- |
| The bus counting the CGA's clocks, without a call | no gain on the AT, 8% slower on the PC | Not kept. |

**Traps**

- The CGA's snow is known when the processor's access is granted, so a run can stop before the character that it spoils.
- A register write or a reset can move a sync before the beam has seen it, so a run starts only when both agree.
- An EGA's reset during a memory wait changes when the wait ends.
- A corpus run leaves about 14 GB of traces and published applications. Delete them, and keep the `.mibc` and `.json` files.

## 2026-12-28: the Atari ST on demand

The ST ran every chip on every slice of clocks. Its board now runs them when something can tell, as
[Running devices on demand](OnDemandDevices.md) describes. Host at max speed in MHz, medians of three interleaved rounds. "Main"
is `7df8adedb` with its profile, and "New" has the changes and a full run of training on them.

| On the desktop | Main | New | Change |
| --- | ---: | ---: | ---: |
| ST | 50.4 | 138.6 | +175% |
| STE | 45.5 | 133.8 | +194% |
| Mega ST | 49.8 | 137.5 | +176% |
| STacy | 49.1 | 118.3 | +141% |
| Mega STE | 35.0 | 108.6 | +211% |

| Program on an ST | Main | New | Change |
| --- | ---: | ---: | ---: |
| Scrolling | 54.7 | 143.1 | +162% |
| A color change on each line | 71.3 | 179.6 | +152% |
| The palette written without a stop | 52.8 | 106.6 | +102% |
| Borders | 57.1 | 114.3 | +100% |
| Music | 57.9 | 151.8 | +162% |
| Reading tracks | 20.1 | 148.2 | +638% |
| `STOP` until each interrupt | 79.2 | 311.2 | +293% |
| The blitter against the 68000, on a Mega ST | 56.4 | 67.9 | +20% |

The refresh alone gave the ZX Spectrum 37% and the Spectrum 128 24%: #1560 to #1562 had edited code that their profile covered.
Debugger stepping didn't change much, as it still runs every chip.

**The profile is put together from three runs.** A full run cost the IIe 10%, though none of its code had changed, and training
main unchanged cost it 4%. So its four recordings are from the run before, `952a86518`. Those of the ST, Mega STE, Lisa and
Macintosh Plus were made again after #1572 edited the 68000. Five rounds:

| Machine | Main | The full run | As shipped |
| --- | ---: | ---: | ---: |
| Apple IIe | 58.8 | 53.2 | 58.7 |
| Atari ST, desktop | 49.8 | 140.2 | 136.5 |

The columns are from two sessions. In the second the ST ran at 140.1 before #1572, 133.2 after it with the old recordings, and
136.5 with new ones.

| Tried | Result | Note |
| --- | --- | --- |
| Settling every chip at each register access (earlier) | nothing | TOS polls the 68901 |
| The 68000's read word in a field and not an `out` local | level | |
| Letting the 6301 sleep | not built | It idles for 0.25% of its cycles |
| The real-time clock run only when it is read | not kept | Others could see the wrong time |

**Traps**

- The standard `atarist` benchmark is TOS looking for a missing disk. Time the desktop, with a disk in the drive.
- A full disk stopped two training runs with unrelated messages.

## 2026-12-29: the Atari ST profile after the video fixes

After #1595 and #1597, two runs on `9f868fd1b` independently recorded the ST desktop, diskless ST, and Mega STE.
Both kept the other 41 recordings: the four IIe workloads from `952a86518`, Lisa and Macintosh Plus from
`f63346219`, and the rest from `8bd749e14`. The first run is kept. With the same source, ST spectrum went from
95.13 [93.50–97.68] to 101.57 [101.23–105.75] MHz, against 107.08 MHz before the video fixes. The second run
reached 107.02 MHz on ST spectrum but had a lower, noisy STE spectrum median. All 102 catalog machines started
and agreed between stepping and batched runs. Longer checks did not reproduce the catalog screen's losses on
Apple III, CoCo 2, ZX80 or Macintosh Plus. The IIe's original and enhanced models were within 1.5% in the longer
checks. The Disk II changes in #1583 still warrant a separate look at the active-disk recording.

#1611 then changed the ST again, after these recordings. With this profile no ST, STE or Mega STE workload was more than
5% below main as it was before #1611: ST raster was closest, at 167.00 to 159.45 MHz, against 155.20 MHz with the old
profile. It wasn't recorded again for that.

## 2026-12-29: more devices on demand

Host at max speed in MHz, Native AOT on a Ryzen 9 9950X3D, pinned, medians of interleaved rounds with the profile
of `aca4d8b6d`, the base. The numbers aren't comparable with the 9700X's above.

### The PCjr's and the Tandy 1000's video

The two drew each character as its clock came. They now count the clocks, and draw a line's unbroken characters together
when something looks at the video or changes it, as the PC's cards do. Three rounds.

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| PCjr | 47.8 | 63.2 | +32% |
| Tandy 1000 | 41.6 | 50.7 | +22% |
| Tandy 1000 SX | 45.9 | 51.1 | +11% |

A program that sets random video modes and registers, and writes the picture's RAM without a stop, gained 28% on the PCjr
(five rounds, on a busy PC). Old and new machines matched through 280 million cycles of it on each of the three. The profile
isn't retrained yet, and the new methods aren't in it.

### The Amstrad CPC's video and sound

The gate array and the 6845 count their microseconds until the interrupt could come, and draw in runs. The sound chip counts
until a block of samples is full, and runs from one step of its generators to the next, or all at once when nothing that is
heard can change. The printer port isn't clocked while it is idle. Three rounds.

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| CPC 464 | 51.5 | 76.3 | +48% |
| CPC 6128 | 50.4 | 73.1 | +45% |
| MSX, which shares the sound chip | 66.2 | 66.7 | +1% |

The trace test first passed with no catch-up before a write to RAM, and with the interrupt too late by a microsecond.
The first showed that random writes seldom reach what the beam has just shown: the test now writes thousands of bytes at
once and compares the picture before the beam comes round again. The second matters when a horizontal sync ends as its
line does, in the line in which the vertical sync starts, which none of the test's registers did; one set now does. The
review also found that a line whose end is moved back to before the beam runs on for up to 256 more characters, so the
row's start can be far from the address being shown. The video asks the 6845 for it.

### Drive controllers that sleep: the 1571's and the Lisa's

The 1571 now sleeps through its DOS's idle loop with the motor off, as the 1541 does, and shares the code that proves the
repeat. Its CIA stood in the way: the DOS leaves timer A running out every seven cycles with no one to see it, so an event was
always near. A timer whose flag is already set, and whose underflows go nowhere else, no longer has events, and goes round in
one step. The Lisa's 6504 sleeps through whole turns of the 19-cycle loop in which it waits for a command. Three rounds, but
five for the 64.

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| C128 with a 1571 | 5.92 | 8.47 | +43% |
| Lisa | 57.2 | 71.0 | +24% |
| C64 with a 1541, which shares the loop's proof and the CIA | 13.71 | 13.40 | -2%, within the spread |
| C64 | 16.44 | 16.29 | -1%, within the spread |

The debugger and tests that ask a drive for its processor, a chip or its RAM keep it awake from then on, as with the 1541,
because they can keep what they were given.

### The BBC Micro's devices

The video alone took about 45% of the time, by what the machine ran at without it, but running it on demand gave only 7-10%:
the other devices, clocked every cycle, were as much again. So the sound now counts until a block is full, the VIAs share a
clock and are looked at when one has an event, and the keyboard and the ACIA's transmit clock rest while nothing is typed or
sent. Three rounds.

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| BBC Micro, Model B | 30.8 | 50.0 | +62% |
| BBC Micro, Model A | 31.0 | 54.6 | +77% |

Planted faults showed what the tests missed. A test that compared the machine with one made to catch up on every cycle could
not see a fault in the drawing of a run, because the other draws runs too, of one character: only the traces recorded from
the old code can. They now have displays wider than the line. Three checks that no test could fail turned out not to be
needed, because the 6845's deadline never goes past the frame's last line outside the vertical sync, and were taken out.
The review found the exception: a sync long enough to go on into the next frame. It also found that asking for the interrupt
sampled the light pen's strobe between ticks. The tests now have both. Two margins stay without a
test that fails without them: the last characters of a frame still in the skew's pipeline, and a display whose end is moved
to before the beam in a line that goes round.

The Model B is behind the Model A by its user VIA, ADC and 8271. A deadline for the 8271, which only counts cycles while it is
idle, gave 1.5% on the Model B, within the spread, and wasn't kept.

### The Adam's network

Every machine was timed against its real speed, to see where a gain would matter most. The slowest were the Adam (5 times its
real speed), the IIgs and the Alto (7), and the Atari 800 (11). The Alto is nearly all processor. Leaving the Adam's network out
made it seven times as fast: six 6801s, run every cycle, were 85% of the time.

Five of them now sleep in the loops their firmware waits in. A turn is proven as the 1541's is, and `DEX`, `BNE` delays in
an internal ROM are worked out. An earlier idea of this, above, was not built because few turns make no peripheral
access. These do make them: they look at the ports, whose pins are compared in every cycle asleep, and at the status of
the timer, the serial interface and a disk controller with no drive selected, which stay as they are until the next
event. Five rounds.

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| Adam | 16.4 | 26.2 | +60% |
| Atari ST, whose keyboard has the same processor, which does not sleep | 131.9 | 130.8 | -1%, within the spread |

Idle in SmartWriter, the disk drives and the Data Pack drive sleep for about 90% of the cycles, the printer for 58% and the
master for 48%. The keyboard can't: a scan of its matrix takes about 1,500 cycles, and the timer's interrupt changes its RAM
every 946, so no turn is like another.

What it took:

- The window runs the machine 256 cycles at a time, and the debugger's observers were put back after each batch, which woke
  all six. A sleeping 6801 now calls its observer when it wakes.
- Any look first started the search for a loop again, so a loop longer than a batch was never found. Looks at one
  that is awake no longer affect the search.
- The first proof missed that a timer or serial event in the middle of the turn can change what the next turn does.

Tried and not kept:

| Tried | Result |
| --- | --- |
| Structs for the 6801s' pins, so that they don't share generic code | 0% with the JIT, and slower with a profile that doesn't know them |
| Twice the audio sink's buffer | -3% to +5%, within the spread. The sampling profiler overstates its loop |

The Color Computer would gain about 50% if its video, sound, keyboard, cassette and serial cost nothing. It runs at 45 times
its real speed, so this wasn't built.

### The Apple IIgs's keyboard microcontroller

The sound chip and the video looked like the candidates, but leaving the sound chip out changed nothing (-3% to 0%), and
the video's scan gave 3.5%. Leaving out the keyboard's microcontroller gave 82%. It runs one cycle for about three of
the 65C816's, and two interpreters taking turns spoil each other's branch prediction: the sampling profiler showed only
16% in it.

Its firmware reads a timer in every turn of its waiting loop, so it can't sleep as the 1541 does. Running it late would
settle it at every look at the keyboard, and it can start an interrupt or a reset by itself. So it runs ahead instead,
up to 1,024 cycles, and stops at the first thing that the machine could see, which waits for its time. A command, a key
or whatever else its firmware could see brings it back to a copy of its state, from which it runs to now. A program that
polls the keyboard costs nothing. It doesn't run ahead while a key is down or waits to be typed. Five rounds.

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| Apple IIgs | 21.6 | 26.7 | +24%, and +38% with the JIT |
| Macintosh SE, which shares the Apple Desktop Bus | 101.4 | 101.0 | 0% |

The bus itself also rests now until the host moves its line or a device's time comes. That alone gave 4%.

The first traces passed with two thirds of the planted faults. A backlog of typed keys kept the microcontroller from
ever running ahead, which only counting showed. Three margins stay without a test that fails without them: the stop
before vertical blanking changes, which this firmware doesn't notice, and going back for a reset of the registers or a
mouse that is stopped.

A struct for the microcontroller's pins, so that it doesn't share generic code, gave nothing here either.

### The Atari 800

Leaving POKEY's clock out gave 25%, and all of the board's work for each cycle 66%. POKEY had a quick path for quiet
cycles, but the board still asked it, the serial bus, the recorder, the printer, the PIA and the sound in each.

The board now has one deadline. POKEY says how many cycles only count, up to the next pulse of its 64 or 15 kHz clock, a
timer firing or a timer on the 1.79 MHz clock passing 0. The serial bus gives its next event. While a tape plays, a
printer is connected or a light pen points at the picture, all of it runs on every cycle. With BASIC waiting one cycle
in 11 or 12 still does work, at a pulse and as a timer that ended there fires; taking the two cycles between those as
quiet gave 6 points with the JIT. Medians of five to seven rounds, and the best of three with the JIT.

| Machine | Main | New | Change | JIT |
| --- | ---: | ---: | ---: | ---: |
| Atari 800 | 18.3 | 22.6 | +23% | +33% |
| 800XL | 18.7 | 22.4 | +20% | +42% |
| 800 with an 810 | 13.4 | 14.1 | +6% | +18% |
| 800 with a 1050 | 9.4 | 9.1 | -4% | +1% |

The first version ran every device whenever a drive with its own processor was there, and was 7% slower with an 810. Now
only the drives run on such a cycle, and POKEY is woken when they move the data line. These two time a drive kept busy:
the OS tries an empty drive again and again. One that waits sleeps.

Running POKEY's pulses late too, in a run, could give perhaps 10% more while no timer interrupt is on, but a key pressed
by the window's thread would then have to bring POKEY to now. It wasn't tried.

### The Commodore 64's and 128's SID

Leaving the SID out made a Commodore 64 about a quarter faster in a first look, and that was with no sound playing. The
chip raises no interrupt, so nothing needs it before a register is read or written, the sound is wanted or the paddles
are read, every 512 cycles. It now takes its cycles then.

A voice's envelope counts for long stretches, and one that is silent with its gate off only goes around. In a stretch
where no voice changes, and none syncs another or writes its noise, a silent chip's oscillators and noise move in one
step. Voices that sound are still mixed on every cycle. Five rounds, at the BASIC prompt.

| Machine | Main | New | Change | JIT |
| --- | ---: | ---: | ---: | ---: |
| Commodore 64 | 16.5 | 20.8 | +26% | +30% |
| Commodore 128 | 14.1 | 17.2 | +22% | +25% |

The chip alone, in `ChipThroughputBenchmarks`, went from 11.0 to 0.6 ns a cycle while silent, and from 15.2 to 13.8 ns
with three voices playing, which is within that run's noise.

The first test compared the chip with one that was looked at on every cycle, and missed half of the faults planted, as
both took the same shortcuts. It compares with a chip that clocks every part on each cycle.

The cycle that fills a block of samples is run in full, last, so that a sink that calls the chip or throws finds it
whole. Filling a block within a stretch left the oscillators ahead of the envelopes for such a sink.

On the 128, leaving out the 80-column chip gave nothing measurable to 5%, and its keyboard and tape together less than
8%, so they stay as they are.

### The MSX's sound and the CX5M's FM unit

The mixer ran the AY-3-8910 on every other clock and added up every source on each. It now counts clocks until a source
changes or a block of samples is full, as the Amstrad CPC's does, and runs from one step of a chip's to the next. The
first version left a cartridge's SCC on every clock, which made a machine with one 15% slower with the JIT. It now has its
steps worked out too, and tells the mixer before a write.

The CX5M's FM unit ran both its chips on every clock. It is now on the board's deadline: a sample of the YM2151's, a clock
at a time only while MIDI passes. A YM2151 whose slots have all faded out with their keys up does nothing in a sample but
count its timers, noise and slow oscillator, since a key going down starts a slot's wave again. With its timers off
too, nothing needs it until a write, and it is run every 65,537 clocks. Five rounds, at the BASIC prompt.

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| MSX | 68.2 | 88.2 | +29% |
| MSX with an SCC cartridge, silent | 55.9 | 87.9 | +57% |
| CX5M | 34.3 | 61.7 | +80% |
| NMS 8250 | 52.3 | 65.3 | +25% |
| FS-A1WX | 56.8 | 74.9 | +32% |
| FS-A1ST | 97.6 | 108.0 | +11% |

The FM unit's trace first let three late deadlines pass: MIDI characters that waited for a receiver kept the unit on every
clock through nearly all of it. It now has stretches without any.

What else there is to win: the V9938 and V9958 took a third of the time on the later models, but that is drawing lines.
Between a line's few events they only add to a count. The NMS 8250's WD2793 costs perhaps 10%, though it has an idle path
too, as the bus asks it on every clock. Its drives hold the chip themselves, so there is more than the ports to catch it
up from, and it wasn't tried.

### The Macintosh SE, not worth it

The SE doesn't use the deadline that the Macintosh Plus's devices share, and steps its Apple Desktop Bus transceiver, a
PIC, every 17 clocks. Giving it that deadline, with the PIC's next step in it, gave about 2% with the JIT, and leaving
the PIC out altogether 12%. That is the most that running the PIC ahead, as the Apple IIgs's microcontroller does, could
give, so neither was kept.

### The Color Computer's video, not worth it

The video of the Color Computers and the Dragons counts the units of each cycle one by one. Going to its next event in one
step made no difference beyond the noise. With the JIT at the BASIC prompt, three runs each:

| Machine | Main | Tried |
| --- | ---: | ---: |
| Color Computer | 42.8-46.0 | 41.8-44.6 |
| Color Computer 3 | 38.8-40.6 | 36.9-38.9 |
| Dragon 64 | 37.8-39.3 | 37.1-39.7 |

What the bus does on each cycle for the keyboard, cassette, PIAs and sound was left as it is: a Color Computer already runs
about 45 times faster than a real one.

### The Apple II's video, speaker and empty slots

A IIe spent about 40% of its time on video that nobody saw. Its cells are now captured only before a switch or the
display's memory changes, or when the picture or a snapshot is wanted, and the speaker's clocks are added up at one level, as
[Video and sound on demand](Apple2.md#video-and-sound-on-demand) says. Asking each kind of card on every cycle, with none
in, cost more than half as much again. Five rounds,
against `802b9f3c4`; the first four rows have seven, and their new build is `a6dd32bd9`, which has the same Apple II code
but the profile of #1640:

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| Apple II | 54.9 | 113.8 | +107% |
| Apple II Plus | 53.8 | 115.1 | +114% |
| Apple IIe | 48.9 | 105.4 | +116% |
| Enhanced Apple IIe | 49.2 | 106.7 | +117% |
| Enhanced Apple IIe with a mouse card | 47.5 | 79.5 | +67% |
| Apple IIc | 32.5 | 42.0 | +29% |
| Enhanced Apple IIe with a Mockingboard | 35.4 | 40.6 | +15% |
| Apple IIc Plus | 14.4 | 16.1 | +12% |
| Apple III | 49.6 | 49.6 | 0% |

The video and speaker alone took the IIe to 74.6. The profile wasn't trained again for these. The build of December 28,
`a50e0cc2e`, ran as fast as main on this PC, so the 58.8 above isn't a slowdown since.

### The VIC-II's window and spans

A span ([above](#vic-ii-spans-2026-12-03)) shifted its dots out one at a time. The dots between two loads of the shift
register are now taken from tables, up to eight at a time, and the border's eight are written at once. In
cycles 19-54 of most lines, with no sprite on or about to be, the mode settled and no register written or read since the
last cycle, a shorter path leaves out what can't happen there. Seven rounds, against
`802b9f3c4`:

| Machine | Main | New | Change |
| --- | ---: | ---: | ---: |
| Commodore 64 | 21.7 | 25.7 | +18% |
| Commodore 128 | 17.5 | 20.5 | +17% |

`VicIITests.SpansMatchTheDotLoopCycleByCycle` compares the chip with one that draws a dot at a time, its pins and
control registers on every cycle and its dots on every line, under random registers, memory and light pen. The profile
wasn't trained again for this. Leaving out the VIC-II's tick took a 64 to 58 MHz in a trial build, so running it on demand,
a line at a time, is the next large step for the 64, and a larger change: the bus, the interrupts, the sprites' collisions
and every write to its 16K would have to settle it.

### The TRS-80's idle keyboard

The keyboard types queued keys, and was asked on every clock. #1626 made its queue's entries bigger, which cost a Model I 15%.
Now it returns at once with nothing to type, and the rest is in a method of its own. Seven rounds, with the profile below:

| Machine | Before #1626 | With it | New | Change from before |
| --- | ---: | ---: | ---: | ---: |
| Model I | 146.7 | 124.1 | 173.9 | +19% |
| Model III | 103.4 | 91.2 | 122.3 | +18% |
| Model 4 | 103.3 | 88.5 | 110.7 | +7% |

"Before" has the old profile, which made no difference to these machines.

### The profile for all of them

#1614 and #1616 to #1623 edited code that the profile covers, and the Amstrad CPC wasn't in it. A full run on `519b4f90c`,
with a CPC 6128 added, gave the CPC 61%, the BBC 25-26% and the Lisa 14-21%. It also cost machines whose code hadn't
changed: 5-9% of an IBM PC, 3-15% of a PC AT, 6-9% of a TI-99/4A and 5-7% of an Apple IIe, over three rounds or more.
Recording those again gave the PC back most of it and cost the IIe up to 11%. The recordings that the shipped profile was
merged from are gone, so it couldn't be put together from runs as before.

What ships is the old profile, without its counts for the BBC's, the Lisa's and the IIgs's assemblies, merged with the full
run's recordings of the 13 workloads whose code changed (`-Keep`, `-KeepWithout`). Host at max speed in MHz, Native AOT,
medians of three interleaved rounds, both with the same source:

| Machine | Old profile | New | Change |
| --- | ---: | ---: | ---: |
| Amstrad CPC 6128 (timed twice) | 80.2, 80.8 | 135.3, 129.3 | +69%, +60% |
| BBC Micro B | 53.8 | 66.2 | +23% |
| Apple Lisa | 78.5 | 88.9 | +13% |
| FS-A1ST | 72.8 | 76.8 | +5% |
| Apple IIgs | 29.6 | 30.2 | +2% |
| Apple IIe | 49.1 | 49.5 | +1% |
| Atari ST, looking for a disk | 142.3 | 141.4 | -1% |
| TI-99/4A | 241.6 | 228.6 | -5% (nine rounds) |

The other 40 configurations timed were from 5% slower to 4% faster, but for a PET and an OSI 400, which first read 6-7% slower,
and 2% slower over nine rounds. All 102 configurations in the catalog start and agree between stepping and batched runs.

| Tried | Result |
| --- | --- |
| The whole old profile with the new recordings | the BBC and the Lisa lost their gains (+1% and +4%): stale counts for edited methods |
| Without the counts for all the edited machines' assemblies, and the PET, VIC-20 and ColecoVision recorded again | the TI-99/4A 4-13% and the IIe 2-5% slower |
| As that, and without the shared chips' | no better, and the IBM PC 4% slower |
| Without the BBC's and Lisa's only | the IIgs 5% slower |

### The Atari's profile after its timing fixes

#1627 and #1629 to #1632 fixed POKEY, GTIA, ANTIC and the PIA for Acid800, and edited methods that run on every cycle. The code
costs little: published without a profile, #1627 left the Atari 800's speed as it was, and #1629 to #1631 took up to 2.5%.
#1632 wasn't timed that way. But the shipped profile's counts for those methods were stale, and with them the Atari lost up
to 15%. So the Atari 800 was recorded again on `ae695d53a`, with SDK 11.0.100 (the kept recordings have 11.0.101), and added
to the shipped profile without its old counts for `Retrocore.Machines.Atari` (`-Keep`, `-KeepWithout`). `RunCycles` in MHz,
Native AOT, medians of three interleaved rounds:

| Machine | Before #1627, profile of then | #1632, #1628's profile | #1632, new profile |
| --- | ---: | ---: | ---: |
| Atari 800 | 27.6 | 23.8 | 27.7 |
| Atari 800XL | 27.3 | 23.3 | 27.1 |
| Atari 400 | 27.9 | 24.0 | 27.9 |
| Atari 130XE | 27.2 | 23.5 | 27.2 |

Keeping the Atari's old counts beside the new ones was rejected: tried after #1631, it won back only 2-3%.

23 other machines were timed the same way with the old profile and the new one, the Apple IIe, IBM PC and AT, TI-99/4A and
Commodore 64 among them. Their `RunCycles` was from 1.0% slower to 2.1% faster. Three rounds had the Apple-1's and IIgs's
`StepCycle` 8% and 5% slower and the 128's `RunCycles` 3%, but nine rounds, which count here for six of the machines, had
every one of the six within 1% on both. All 102 configurations in the catalog start and agree between stepping and batched runs.

### 2026-12-30: the ST access-phase profile on top of the Atari refresh

The access-phase fixes initially lost up to about 6% with the shipped profile. On `fd1f2e237`, `r11` put all 11 ST-family
workloads within 5% of main. Its 102-machine screen prompted a 12-round Model II check: the shipped, `r11`, and `r11b`
medians were 105.260, 103.785, and 104.605 MHz, respectively. `r11` was 1.40% below shipped.

`r12` records just the three ST workloads again on `c973ee9b6`, keeping the #1634 profile except for the ST assembly's
old counts. In three interleaved rounds against `6544ad749` with its shipped profile, every ST-family median was within
5% (−1.77% to +3.68%). The Atari 800, 130XE, enhanced IIe, C64 and Model II medians changed by +0.30%, −0.73%, +0.22%,
−0.92% and −1.08%, respectively. The Model II was 106.09 [104.61–106.35] versus 104.94 [71.68–106.29] MHz; the low
sample was retained. `r12` is kept; the broader catalog check was not repeated for it.

### The Apple II's and 64's profile after their faster video

#1633 and #1635 rewrote much of what an Apple II's bus and a VIC-II run on every cycle. The IIe's, 64's and 128's workloads
were recorded again on `538563cab` and added to the Atari ST's profile (#1640) without its old counts for
`Retrocore.Machines.Commodore` (`-Keep`, `-KeepWithout`). The PET and VIC-20, which use that assembly too, came from the
recordings of `519b4f90c`. Host at max speed in MHz, Native AOT, medians of eleven interleaved rounds, with #1640's profile on
`a6dd32bd9` and the new one on `429a082a9`, between which none of these machines changed:

| Machine | #1640's profile | New profile | Change |
| --- | ---: | ---: | ---: |
| Commodore 64 | 25.5 | 29.5 | +16% |
| Commodore 128 | 20.6 | 23.7 | +15% |
| Enhanced Apple IIe with a Mockingboard | 41.5 | 48.9 | +18% |
| Apple II | 117.4 | 121.6 | +4% |
| Apple II Plus | 120.5 | 118.8 | -1% |
| Apple IIe | 103.5 | 99.3 | -4% |
| Enhanced Apple IIe | 104.7 | 103.0 | -2% |
| Apple IIc | 42.6 | 42.3 | -1% |

Beside the table's machines and the CPCs, 43 machines and models were timed. They were from 3.3% slower to 5.3% faster, over
three rounds or, for five that read further off or varied while the PC was busy, seven. The Amstrad CPC and CPC 6128 were timed on `429a082a9` with both
profiles, and were level (+1%). On `a6dd32bd9` the CPC had run at 132 MHz, against 107 since, which is the cost of #1641's
exact video timing and not the profile's. All 102 configurations in the catalog start and agree between stepping and batched runs.

| Rejected | Why |
| --- | --- |
| Without the old counts for `Retrocore.Machines.Apple2` too, and with the Apple-1, Apple III and IIgs added | the IIes 4-5% slower, and nothing faster than with this one by more than the noise |

### 2026-12-30: the ST and STE vertical timing profile

The three ST recordings were made twice on `4f75e8dbe`. Against `429a082a9`, `r13` left ST music 5.10% slower;
`r13b` brought all eleven ST-family workloads within 3%. Its Atari 800 result was 2.04% below main but only 1.05%
below the same source with the shipped profile, with overlapping ranges.

On `b68ffe3ce`, the corpus script reused those three `r13b` recordings, keeping the #1643 profile except for the ST
assembly's old data. Over three interleaved rounds against `c80467ccb`, the ST-family medians were −2.70% to +1.66%.
The STE and Mega STE comparisons use multiples of real time: their board clock changed from 8,010,600 to 8,021,247 Hz.
The enhanced IIe, C64, Atari 800 and Macintosh Plus were +0.10%, −0.78%, −0.59% and −0.63%. The merged profile is kept;
the catalog was not rerun.

### The Amstrad CPC's profile after its exact video timing

#1641, #1642 and #1644 rewrote the CPC's video and gave it a 6845 of its own, for programs that change the registers within a
line, and the profile's counts for it were stale. The CPC 6128's workload was recorded again on `14cf3c423`, whose sources
are those of `1b2049ea0`, and the ZX Spectrum's on `1f3276b45`. Both were added to #1646's profile without its old counts for
`Retrocore.Machines.Cpc` (`-Keep`, `-KeepWithout`). They were made with SDK 11.0.100, the newest on the PC that made them.
Host at max speed in MHz, Native AOT, medians of seven interleaved rounds:

| Machine | `a6dd32bd9` (before #1641), #1640's profile | `1f3276b45`, its own profile | `1f3276b45`, new profile | Change |
| --- | ---: | ---: | ---: | ---: |
| Amstrad CPC 464 | 120.1 | 92.7 | 109.3 | +18% |
| Amstrad CPC 664 | 117.3 | 88.8 | 105.9 | +19% |
| Amstrad CPC 6128 | 115.8 | 88.9 | 105.2 | +18% |

At max speed the CPCs are still 9-10% slower than on `a6dd32bd9`. That is probably the exact timing's extra work, but it
wasn't separated from the profile's part. The section on #1643 put the CPC's whole loss down to the timing, as two profiles
were level on `429a082a9`; but neither had a recording of the new video, so that didn't clear them. Its 132 MHz for
`a6dd32bd9` comes from other runs, so compare only within this table. A CPC still runs 26 times as fast as a real one.

39 other machines were timed too, the two Spectrums over nine rounds and the rest over three. With the new profile they were
from 1.3% slower to 5.9% faster at max speed than with #1646's. All 102 configurations in the catalog start and agree
between stepping and batched runs.

The rejected ones were timed over five rounds, against #1646's profile:

| Rejected | Why |
| --- | --- |
| The CPC's recording alone, without the Spectrum's | the Spectrum and Spectrum 128 5-6% slower, also over nine rounds. The same recording on #1643's profile had left them level |
| The CPC's alone, with the old counts for `Retrocore.Machines.Cpc` kept | the CPC 6128 won 14% instead of 19%, and the Spectrums were 2-3% slower |
| Both, without the old counts for `Retrocore.Machines.Spectrum` too | the CPC 6128 won 17%, and the Spectrum's `RunCycles` was 5% slower, though it was level at max speed |

### 2026-12-31: the profile after the emulation tests' fixes

The fixes that came from running test programs and demos (#1652 to #1676) rewrote per-cycle code of the Commodores, the
Spectrums, the BBC Micro, the IIgs and the IBM PC's CGA, of the 6502 and 65816, and of the CIA, SID, VIA and 6845. The
profile's counts for it were stale, and `main` had lost 7-25% on those machines, but only 1% on the PET. The shipped profile
was kept without its counts for `Retrocore.Machines.Acorn`, `.Commodore`, `.Spectrum`, `.Pc` and `.Apple2gs`,
`Retrocore.Cpu.M6502` and `Retrocore.Cpu.W65C816` (`-Keep`, `-KeepWithout`), and 26 workloads were added: 24 recorded on
`eff2d1e75`, and the MSX and TRS-80 Model II on `02c0e9e48`, all with SDK 11.0.100, the newest on the PC that made them. The
BBC's, 128's, IIgs's and Spectrum's are second recordings, which timed the same as the first. Host at max speed in MHz,
Native AOT, medians of five interleaved rounds. "Before" is `b7dbc6386` with its own profile, which is the one kept here;
the other two are `02c0e9e48`:

| Machine | Before the fixes | Main, old profile | New profile | Change to main | Change to before |
| --- | ---: | ---: | ---: | ---: | ---: |
| VIC-20 | 37.0 | 29.7 | 38.5 | +30% | +4% |
| Commodore 64 | 28.0 | 23.6 | 28.2 | +20% | +1% |
| Commodore 128 | 21.6 | 17.4 | 20.5 | +18% | -5% |
| ZX Spectrum 128 | 56.0 | 47.7 | 55.9 | +17% | 0% |
| ZX Spectrum | 68.3 | 59.0 | 65.3 | +11% | -4% |
| ZX Spectrum +3 | 52.8 | 46.8 | 48.3 | +3% | -9% |
| IBM PC with CGA | 54.8 | 47.1 | 54.4 | +15% | -1% |
| IBM PC with MDA | 48.6 | 42.1 | 47.6 | +13% | -2% |
| BBC Micro B | 60.1 | 44.9 | 51.4 | +14% | -14% |
| Apple IIgs | 23.9 | 22.2 | 23.1 | +4% | -3% |
| Amstrad CPC 6128 | 104.5 | 104.4 | 104.2 | 0% | 0% |
| Enhanced Apple IIe | 64.0 | 63.2 | 64.2 | +2% | 0% |
| TRS-80 Model II | 76.5 | 74.1 | 79.4 | +7% | +4% |
| Atari 800XL | 23.1 | 22.6 | 23.0 | +2% | 0% |
| Macintosh Plus | 63.8 | 63.5 | 63.4 | 0% | -1% |
| Color Computer 2 | 36.5 | 36.9 | 36.5 | -1% | 0% |
| MSX2 (NMS 8250) | 60.9 | 61.4 | 60.3 | -2% | -1% |
| Yamaha CX5M | 57.9 | 57.9 | 58.2 | +1% | +1% |

The BBC is what's left. Published without a profile, medians of three rounds, the fixes cost the BBC 6%, the 128 and the
Spectrum +3 3%, the IBM PC 2% and the others timed at most 2%. So more than half of the BBC's loss is how the compiler uses
the profile, and not the exact timing's work.

The 97 configurations in the catalog of `02c0e9e48` other than the Atari STs start, and agree between stepping and batched
runs. So do the Sol-20 and Sol-10, added since. Over three rounds the 97 were from 5% slower to 29% faster than with the old
profile. The one 5% slower, a Kaypro II, was level over seven. The STs weren't timed or started with this profile, as other
work was changing them. No ST workload is in the additions, and all the kept profile's counts for
`Retrocore.Machines.AtariST` are unchanged. Those for chips that it shares aren't.

| Rejected | Why |
| --- | --- |
| Keeping the counts for the 6502 and 65816 | the BBC 3-5%, and the C64 and PET up to 3%, slower |
| Without the shared chips' counts too (`Retrocore.Machines.Chips`) | the MSX2 4% and Atari 800XL 3% slower, and nothing faster by more than 5% |
| Without recording the MSX and the Model II | the CX5M 8-10% and the Model II 7% slower, though their own code hadn't changed |

### 2026-12-31: the ST's medium-resolution desktop in the profile

The ST's three recordings plus a desktop in medium resolution were recorded after the Shifter changes and
reused on #1682's shipped profile, replacing the old ST assembly data. In the first screen the medium desktop
and text recovered their pre-#1671 rates; ST borders still ran about 9% below that baseline but beat current main.

A three-round comparison showed the enhanced IIe 4.36% slower. On the same source (`1734b368b`), nine interleaved
rounds did not reproduce that loss: the full merge was +0.15% by the median of paired changes. The CX5M, C64 and
Macintosh Plus were +1.99%, +1.48% and −0.34%. The warm medium desktop, ST spectrum and ST borders gained 4.89%,
6.19% and 6.72%.

The full merge changes instrumentation for 328 methods observed in a managed IIe benchmark and adds two method
records. A control filtered each new recording with `dotnet-pgo merge --include-reference Retrocore.Machines.AtariST`
before the final merge. It left all observed IIe method records unchanged, but improved the three ST workloads by
only 0.92%, 3.35% and 2.75%. Keep the full merge; these runs did not identify a persistent IIe slowdown.
