# Backlog: the 65C816 and the Apple IIgs

Status: **in progress (Phase 2 ISA schema and table)**. Phase 1's shared bus and trace representation and
filtered fixture fetcher/parser are in place. The ISA schema now supports explicit E/M/X decode state, and
`W65C816Isa.txt` defines all 256 opcodes. Tests compare all opcode forms and lengths with WDC's matrix across
five distinct CPU states. Shared ISA and disassembly metadata fixes are still being validated; no 65C816 CPU
execution, stateful assembler/disassembler integration, or machine support is implemented. This plan covers the
WDC W65C816S and the Apple IIgs as its first machine.
The W65C802 is a later candidate, gated on finding a primary source for its pinout and bus behavior.

## Why the 65C816 and the IIgs

The 65C816 is the 6502 family's 16-bit member. It runs 6502 code in emulation mode and switches to native mode with
`XCE`. Native mode has 16-bit registers, a 24-bit address space of 256 banks, a movable direct page, a stack
anywhere in bank 0, and the M and X flags, which set the accumulator's and index registers' widths. Supporting it
tests things the 8-bit cores never needed: an instruction's length depends on processor state, so the assembler,
disassembler, analysis and debugger must all track M, X and E.

The IIgs fits Retrocore's Apple II work. Its Mega II is an Apple IIe on a chip, so the IIe's video, soft switches,
slots and cards are a starting point. [Disk35Host.asm](../../src/Retrocore.Machines.Apple2/Roms/Disk35/Disk35Host.asm)
already has 65816 paths that can't run anywhere yet ([Disk35Hardware.md](Disk35Hardware.md)). Its references are
public: the IIgs Hardware Reference and Firmware Reference ([IIGSFR87](../Bibliography.md)), and WDC's data sheet.

## Decisions

- **A separate core, not another `ProcessorVariant`.** [`Processor<TBus>`](../../src/Retrocore.Cpu.M6502/Processor.cs)
  works on `IBus<ushort, byte>`, keeps 8-bit registers and 16-bit latches in
  [`ProcessorExecutionState`](../../src/Retrocore.Cpu.M6502/ProcessorExecutionState.cs), and runs the hot path that
  the Desktop's PGO profile was trained on. The proposed 65C816 core is
  `W65C816Processor<TBus> where TBus : ISignaledBus<uint, byte, W65C816BusAccess>` in a new
  `Retrocore.Cpu.W65C816` project, so the 6502 core and its profile stay as they are. The two cores share the
  family's ideas but no runtime code.
- **Its own instruction-set description.** The family's
  [OpcodeTables.txt](../../src/Retrocore.Cpu.M6502/OpcodeTables.txt) sets `address-bits 16` and 8-bit registers for
  every section, so the 65C816 gets `W65C816Isa.txt`, generated into
  `W65C816Isa` the same way. It reuses the family's form names and syntax where the meaning is the same.
- **The W65C802 is deferred.** It is reported as a 65C816-compatible, 16-bit-address sibling, but the W65C816S data
  sheet does not establish its pinout or bus behavior. Find a W65C802 primary source before deciding whether it can
  share the core, which signals it exposes, or how its internal cycles reach the bus.
- **The 6502 family's operand syntax.** Parentheses for indirect, brackets for indirect long (`[dp]`, `[dp],Y`,
  `JML [a]`), `e,S` and `(e,S),Y` for stack relative, and `MVN src,dst` as WDC writes it (source bank first, though
  the bytes are destination first). It follows WDC's operand forms rather than the bracketed memory syntax the Z80
  and 68000 use.

## The shared contracts

Most of the shared work is already done for the 68000 ([M68000-Lisa.md](M68000-Lisa.md)):
generic buses, `ProcessorCycle`'s `uint` address, `ICpuDebugView`'s `uint` reads and writes, the ISA's
`address-bits` and `uint` vectors, and the disassembler's `uint` addresses. What is left:

1. **Cycle and bus contract, before the core.** Use `ISignaledBus<uint, byte, W65C816BusAccess>`. The
   [sideband](../../src/Retrocore.Core/Cpu/W65C816BusAccess.cs) carries asserted VDA and VPA (high), VPB and MLB
   (low). VDA alone marks data, VPA alone marks program, and both high mark an opcode fetch. MLB marks the locked
   part of a read-modify-write sequence even on its internal modify cycle. WDC §§2.19, 2.26, 2.28 and 7.5 describe
   these signals; Table 5-7 shows vector reads with VDA high, VPA low and VPB low. Only VDA or VPA qualifies a
   normal memory access in this contract. VPB identifies a vector pull but is not a standalone memory enable;
   the fixture model's RAM rule is broader (see [Evidence](#evidence)).

   The core never calls normal `Read` or `Write` on an unqualified cycle. The 16-byte
   [ProcessorCycle](../../src/Retrocore.Core/Cpu/ProcessorCycle.cs) reports `BusOperation.None`, retaining the raw
   24-bit address, sideband and RWB when driven. RWB low does not make the cycle a write. Data watchpoints and
   other memory consumers use `Operation`, not the pins or the raw address. E/M/X for fixture comparisons must
   come from per-cycle CPU state, not the trace flags. Preserve raw pins for display; compare address/data only
   when qualified or independently established. If IIgs evidence requires an external effect on an unqualified
   cycle, use a separate machine-level raw-cycle hook, not a fake memory write.

   Leave `BusResponse` unchanged: a qualified access may return 0–255 additional W65C816 PHI2 input-clock periods
   in `WaitClocks`. The machine owns conversion to master ticks, including fractional phase across fast/slow
   transitions. RDY low holds the current CPU state (not limited to reads or valid addresses), with execution
   resuming after the next falling PHI2 edge once released. WAI drives RDY low; STP does not affect it (WDC §2.24).
   WDC §7.17 explicitly confirms write holds, §2.25 excludes reset while RESB is low, and §7.6 describes the held
   data-transfer bus state. Model externally held internal cycles through RDY, without a bus call or a
   `BusResponse`. Held clocks are traced as `None` and `IsStalled` without repeating memory side effects.
   Exact RDY sampling on internal cycles and the IIgs's physical stretch and I/O behavior still need independent
   validation.
2. **Width that depends on state.** An immediate operand is one or two bytes depending on M (accumulator
   instructions) or X (index-register instructions). Extend `IsaParser` and `InstructionSet` with state-dependent
   field lengths and an explicit decode state. Stateless `Size`, `TryDecode`, and first-byte-map paths must reject
   an encoding whose length depends on unknown state; they must never guess 8-bit. Existing 8-bit sets retain their
   current behavior.
3. **Effects that depend on state.** `push 1` and `pull 1` become `push m`, `push x`, `pull m` and `pull x` for
   `PHA`, `PHX`, `PLA` and peers. `RTI` pulls three or four bytes depending on E; frame analysis records the size
   when pushed, not by inspecting E later at `RTI`.
4. **Address and bank semantics.** Keep the 24-bit address width separate from a 16-bit PC-wrap width. Sequential
   PC, relative branches and absolute `JMP`/`JSR` targets wrap within PBR; data accesses and 16-bit operands can
   carry across bank boundaries. Track which bank supplies each address: DBR for absolute data and the final address
   of standard indirect data modes; bank 0 for direct/stack-relative addresses and pointer reads such as `(a)`,
   `[dp]` and `PEI`; PBR for `(a,X)` pointer reads and program flow; the encoded bank for long accesses. This also
   applies to cross-references and analysis.
5. **A third address width.** Today the family has narrow (zero page, called direct page here) and wide (absolute).
   The 65C816 adds long (24-bit). Extend operand selection to direct, absolute and long; `a:`, `z:` and `f:` force
   widths, with `.w` and `.l` mnemonic suffixes. Do not infer D or DBR from an address or silently assume they are
   zero.
6. **The debugger's 16-bit internals.** `IDebugTarget`, `IDebugMemory` and `MemoryMap` take `ushort` addresses.
   The Lisa plan also needs them widened, but no Lisa debug target exists yet; whichever change lands first owns the
   shared widening, with the other coordinating rather than repeating it. `PeekFar` (the Apple III's) may fold into
   flat 24-bit addresses at the same time.

## The instruction set

`W65C816Isa.txt`, with:

- `address-bits 24` and a separate PC-wrap width of 16. Add a per-set address-width override or a separate
  description if the W65C802 is eventually supported; the current `address-bits` is per description.
- `registers A:16 X:16 Y:16 S:16 D:16 DBR:8 PBR:8 P:8 PC:16`, with debugger-visible AL/B/C aliases (AL is the
  accumulator's low byte, B its high byte, C its full 16-bit value). Extend the ISA metadata for E, which is not a
  bit in P, and for M/X's mode-dependent role in P.
- `flags P N=7 V=6 M=5 X=4 D=3 I=2 Z=1 C=0`; in emulation mode P's bits 5 and 4 have the unused/break meanings.
- Every opcode $00-$FF, checked against WDC's opcode matrix independently of the generated table and any assembler
  round trip. The W65C02S's defined opcodes keep their meaning, `WAI` and `STP` included. Its unused encodings gain
  stack relative and stack-relative-indirect indexed-Y forms; the $x7/$xF opcode pairs provide direct-indirect-long
  and direct-indirect-long-indexed-Y, and absolute-long and absolute-long-indexed-X. Rockwell's `RMB`, `SMB`, `BBR`
  and `BBS` encodings are among these. The new instructions are `BRL`, `COP`, `JML`, `JSL`, `RTL`, `MVN`, `MVP`,
  `PEA`, `PEI`, `PER`, `PHB`, `PHD`, `PHK`, `PLB`, `PLD`, `REP`, `SEP`, `TCD`, `TCS`, `TDC`, `TSC`, `TXY`, `TYX`,
  `WDM`, `XBA` and `XCE`. Add WDC's alternate mnemonics (`TAD`, `TDA`, `TAS`, `TSA`, `SWA`) as `alias` lines.
- The new forms: absolute long, absolute long indexed X, direct indirect long, direct indirect long indexed Y, stack
  relative, stack relative indirect indexed Y, block move (two bank bytes), relative long, absolute indirect long
  (`JML [a]`) and absolute indexed indirect for `JSR (a,X)`.
- Define how signature bytes are represented for `BRK`, `COP` and `WDM`; `PEA`, `PER` and `PEI` have distinct
  operand and memory-reference behavior. Specify WDC's alternate spellings for long `JMP`/`JSR` forms rather than
  treating them as ordinary aliases unless their encodings match.
- Native vectors ($FFE4 `COP`, $FFE6 `BRK`, $FFE8 ABORT, $FFEA NMI, $FFEE IRQ) and emulation vectors ($FFF4 `COP`,
  $FFF8 ABORT, $FFFA NMI, $FFFC reset, $FFFE IRQ and `BRK`), all in bank 0.
- `flow` lines for `BRL`, `JML`, `JSL`, `RTL`, `COP`, and `MVN` and `MVP`, which repeat themselves.
- Operand references annotated with the bank source from the shared-contract section, so disassembly and analysis
  don't fabricate flat 24-bit targets for bank-relative pointers.

Checks: independently compare opcode assignments to WDC's table. Test decoding and length for every opcode in
emulation and native modes, with M/X set and clear. Once assembler support lands, round-trip every documented
encoding and each supported width; round trips supplement, not replace, the independent opcode check.

## The assembler and disassembler

1. **Native assembler.** `.cpu W65C816` (also `65816`); add `.cpu W65C802` only after its contract is verified.
   The assembler needs M and X to size immediates. Support explicit width declarations (`.a8`, `.a16`, `.i8`,
   `.i16`, matching ca65, or a native equivalent chosen in [NativeAssembly.md](../NativeAssembly.md)). A native
   assembler section starts with the documented 8-bit M/X assumption, but `.cpu` selects an ISA; it does not change
   runtime state. Unknown width at an immediate is an error, including after an untracked `PLP`, at a control-flow
   join, or in a macro/conditional. Tracking `REP`/`SEP` is useful, but never silently chooses 8-bit. Address width
   is selected from the expression value or an explicit `z:`, `a:` or `f:` prefix; do not assume D=0 or DBR=0 from
   the address. `.dpage`/`.dbank` may be explicit analysis assertions, not implicit shrink rules. Unresolved
   operands use a stable wide encoding or require an explicit width.
2. **Foreign dialects.** ca65 `.p816`, `.a16`, `.i16`, `.smart`, and the `z:`, `a:` and `f:` prefixes, which its
   [preprocessor](../../src/Retrocore.Assembler/Assembler/AssemblyPreprocessor.Ca65Functions.cs) already names.
   Merlin's `XC XC`, `MX` and `IF MX`, which
   [AssemblyPreprocessor.Merlin.cs](../../src/Retrocore.Assembler/Assembler/AssemblyPreprocessor.Merlin.cs) rejects
   today with "65816 ... unsupported". Update [Dialects.md](Dialects.md) to match.
3. **Disassembler.** Stateful decode takes M, X and E explicitly; a stateless call reports state-dependent length as
   unknown instead of guessing. Flow follows `REP`, `SEP`, `XCE` and `PLP`; `DisassemblyHints` can set M/X/E, D and
   DBR at an external entry point. Apply 16-bit PC wrap inside PBR to sequential decode, relative branches and
   absolute `JMP`/`JSR`. Render bank-qualified addresses consistently (choose `$E1/2000` or `$E12000`); reject
   assembler branches whose target is in a different program bank.
4. **The Disk35Host sweep.** Once the assembler takes 65816 instructions, rewrite Disk35Host.asm's byte macros
   (`STATUS_MEMORY_8` and the others) as instructions under a `.cpu` change. It must still assemble
   byte-identically (`Test-SystemRomRoundTrip.ps1`), and its conversion log needs a dated note.
5. **Extension.** Regenerate the grammar for the new mnemonics, forms and directives (edit
   `extension/scripts/generate-grammar.mjs`, then run `npm run compile`). Add `.cpu` completions and hovers.

## The core

`W65C816Processor<TBus>` is cycle-exact, with one bus cycle or internal cycle per step. Build each instruction's step
list when it starts, from its mode and current state, as
[`M68000Processor`](../../src/Retrocore.Cpu.M68000/M68000Processor.cs) builds its micro-program; measure it in the
first core slice before relying on that design. Keep bus pin activity and internal cycles exact under the
[shared contract](#the-shared-contracts). Apply WDC's qualification rule rather than substituting the fixture
model's RAM rule. Do not assume that the IIgs suppresses unqualified RMW side effects. Apply conditional cycles
from the data sheet per opcode and addressing mode, including the direct-page low-byte penalty,
16-bit operands, write- and index-width-dependent cycles, page crossings and taken branches. Do not use a generic
"page crossed" rule. Pass
each slice of the [evidence](#evidence) before the next:

1. **Emulation mode.** Run the `*.e.json` cases, in bounded opcode subsets. In addition to 6502 behavior, cover the
   65C816's emulation-mode differences from the 65C02: no decimal-mode extra cycle; direct-page pointer wrapping
   only when D's low byte is zero (with `[dp]`, `[dp],Y` and `PEI` exceptions); stack-pointer wrap exceptions;
   emulation RMW's locked modify cycle (RWB and MLB low but VDA/VPA/VPB inactive); its IIgs I/O side effect is an
   unresolved conformance question, not an assumed suppression; invalid-address dummy reads
   on indexed page crossings; and seven-cycle absolute-X shifts and rotates. In emulation mode, ordinary pushes,
   pulls and interrupts wrap in page 1; `JSL`, `JSR (a,X)`, `PEA`, `PEI`, `PER`, `PHD`, `PLD` and `RTL` are the
   documented exceptions that can leave it.
2. **Native mode.** Run `*.n.json` for each M/X combination. Cover 8- and 16-bit read-modify-write order, direct-page
   wrap by mode, stack-relative addressing, DBR data accesses that carry into the next bank, PBR-local PC/branch
   wrap, `XBA`, and `TCS`/`TXS`. `MVN`/`MVP` fixtures execute the whole block-move instruction to completion; don't
   model them as a one-iteration instruction that backs PC up between iterations. Add separate interrupt/RDY tests
   for interruption between iterations and source/destination boundary cases not covered by the corpus.
3. **Signals and system sequences.** The fixtures include single-instruction `BRK`, `COP`, `WDM`, `WAI` and `STP`
   cases; use them. Add independent tests for reset and asynchronous IRQ/NMI (seven cycles in emulation mode, eight
   in native mode), their sampling points, RDY, and ABORT, which the corpus does not cover. Reset sets E=1, M=X=1,
   D (direct-page register)=0, decimal clear, I=1, DBR=PBR=0 and S high byte `$01`, with no stack writes; A and the
   low bytes of X, Y and S are not initialized by reset. ABORT is not a rollback: it returns to the aborted opcode
   but can preserve register changes made before the abort point. Defer it unless a documented IIgs use requires it;
   otherwise specify exact partial-state behavior from the data sheet. Validate interrupt sampling against boot
   behavior and an independent implementation; cycle tables alone do not establish the exact sampling point.
4. **W65C802, if sourced.** First establish the chip's instruction, timing, pins and internal-cycle contract from a
   W65C802-specific primary source. Only then decide whether it uses this core with a 16-bit bus or needs distinct
   behavior and tests.

Add `ICpuDebugView` over `uint` addresses, snapshots and `Registers` as the 6502 core has them. Benchmark in the
first core slice, set a cycles-per-second goal and compare it with the IIgs's fast path. Test RDY holds on a read,
a write and an unqualified internal cycle, including release and one-time side effects. Keep open whether any
supported per-access wait exceeds the current `BusResponse.WaitClocks` byte range (0–255); a small maximum
estimated from MAME's model is not hardware evidence.

## Analysis

Analysis refuses sets wider than 16 bits today, and `AnalysisProject` is dense/16-bit-addressed. Widen it for sparse
multi-bank images. Carry M, X, E, D and DBR in `AnalysisRoutineState`; model per-vector entry state (emulation vectors
start E/M/X known set; native vectors start E clear with M/X not assumed), call/return state and joins. Track
`XCE` only as far as carry is known; track `PHP`/`PLP` pairs within a routine to avoid making every post-`PLP` width
unknown. `PHK; PLB` and `MVN`/`MVP` set DBR to a known bank. Then lint an immediate assembled at one width and run
at another, unasserted widths after unknown control flow, and `RTS`/`RTL` mismatches across `JSR`/`JSL`. Survey
prior art in [StaticAnalysis.md](StaticAnalysis.md).

## The debugger

1. **Stepper.** A `W65C816Stepper` alongside [`Mos6502Stepper`](../../src/Retrocore.Debug/Mos6502Stepper.cs), with
   an `IW65C816Core` like [`IMos6502Core`](../../src/Retrocore.Debug/IMos6502Core.cs).
2. **Frames.** `JSR`/`RTS` (2-byte return) and `JSL`/`RTL` (3-byte return), 24-bit return addresses, and interrupt
   frames whose byte count is recorded at entry (3 bytes in emulation mode, 4 in native mode), not inferred from E
   at `RTI`. Loads into S (`TCS`, `TXS`) do not end a frame; account for stack tracking limits and common `PEA`/`RTS`
   tricks. Step over `MVN`/`MVP` as one instruction. Share or generalize `DebugCallStack` rather than assuming a
   page-1 8-bit stack.
3. **Registers.** C (with A and B), X, Y, S, D, DBR, PBR, P with M and X, and E, at their current widths.
4. **Addresses.** 24-bit breakpoints, watchpoints and memory view, once the shared widening above is done. The
   disassembly view at PC uses live M/X/E/D/DBR; elsewhere it uses hints and analysis, marking unknowns rather than
   guessing.

## Evidence

- **[SingleStepTests/65816](https://github.com/SingleStepTests/65816)** (MIT): 512 opcode fixtures,
  `v1/NN.e.json` and `v1/NN.n.json`, about 2.57 GiB. Pin
  `307c63f5673c8c6b861c52f71ddb89212a227480`, which includes fixes to direct/indirect wrapping, `JSR (a,X)`, block
  moves and a license file named `LICENCE`. This is a software reference model, not hardware capture; the data
  sheet is authoritative where they differ. Updating the pin requires a reviewed manifest change.
  **Repo-verifiable Phase 1:** [Fetch-W65C816Tests.ps1](../../tools/Fetch-W65C816Tests.ps1) requires an explicit
  opcode or `-All`, filters by opcode and mode, verifies Git blob hashes, and caches outside the workspace (like
  [Fetch-ProcessorTests.ps1](../../tools/Fetch-ProcessorTests.ps1)). It and
  [W65C816SingleStepFile](../../tests/Retrocore.Tests/W65C816SingleStepFile.cs) share
  [W65C816Corpus.pin](../../tests/Retrocore.Tests/W65C816Corpus.pin). The fetcher records the pin in the manifest;
  the loader rejects a missing or mismatched manifest pin. The fetcher deletes a cached file on a hash mismatch
  and downloads it once; if that download fails verification, it fails explicitly. Recovery was exercised by
  corrupting a cached emulation INC absolute fixture. Offline tests cover missing or corrupt cache entries and
  manifest validation.
  The representative fixture tests check every initial E state, BRK vector pulls, null data and address only on
  unqualified cycles, and that the emulation INC absolute RWB-low modify cycle is not counted as a memory write.
  No selected fixture contains a VPB-only cycle; that fixture-model rule has synthetic coverage only.
  **Future CPU harness:** model the fixtures' flat 16 MiB RAM, normalize emulation-mode S high byte to `$01`, and
  compare pins every cycle. The [pinned README](https://github.com/SingleStepTests/65816/blob/307c63f5673c8c6b861c52f71ddb89212a227480/README.md)
  documents a model that enables RAM on VDA, VPA **or** VPB, and records null data on unqualified reads.
  Keep that rule in the fixture parser, not the CPU bus. Preserve nullable fixture address/data through comparison:
  null is not address or data zero. Compare known values only when the cycle is qualified under the shared contract
  or WDC documentation establishes their validity; a trace address alone proves neither.
  EA NOP fixtures do not exercise unqualified writes or VPB-only cycles. `MVN`/`MVP` tests run to completion, with
  a sufficient bounded cycle limit.
  Missing fixtures mean Inconclusive, not pass.
- **[WDC W65C816S data sheet](https://www.westerndesigncenter.com/wdc/documentation/w65c816s.pdf)** (March 13, 2024):
  §§2.23–2.28 and 7.5 define the pin roles and address qualification. VDA=VPA=0 is an internal operation and
  may drive an invalid address; §7.5 also describes valid address pins during writes, which is not the same as
  qualifying an access. Table 5-7 notes 4 and 17 distinguish invalid indexed cycles and the RWB-low emulation
  modify cycle, respectively. The interrupt/reset and BRK/COP rows show VDA asserted during both vector reads.
  It does not specify the W65C802; find a separate primary source before planning that sibling.
- **Eyes and Lichty, *Programming the 65816*** (WDC's programming manual): instruction behavior and the emulation
  mode's edge cases.
- **The Apple IIgs Hardware Reference, the Firmware Reference (IIGSFR87) and the Toolbox References**: the machine.
  IIGSFR87's 1987 printing predates ROM 01; cross-check its revision-specific facts against ROM 01 Technical Notes.
  Add bibliography keys for the sources the SDK cites.
- **Emulator-model evidence (not hardware validation).** MAME's
  [`apple2gsr1`](https://github.com/mamedev/mame/blob/dcb34d7dbfd91fcaa8520fe805cc96fb4338415a/src/mame/apple/apple2gs.cpp)
  (ROM 01) driver, pinned at `dcb34d7dbfd91fcaa8520fe805cc96fb4338415a`, can be driven through a Lua script, as the
  other `tools/*Oracle.lua` scripts are, for traces, I/O accesses, frames and master-clock timing. Keep the revision
  and ROM identity pinned in oracle tests. KEGS and GSplus may be consulted (they're GPL), but never copied.
- **Hardware questions.** Check exact RDY and interrupt sampling on internal cycles against WDC timing evidence
  or a chip trace. Use IIgs references or a physical capture for unqualified RMW I/O side effects and timing;
  an emulator oracle can guide those checks but does not establish hardware behavior.
- **ISA schema and table.** [W65C816Isa.txt](../../src/Retrocore.Cpu.W65C816/W65C816Isa.txt) defines all 256
  encodings. [W65C816IsaTests](../../tests/Retrocore.Tests/W65C816IsaTests.cs) compares their mnemonics, forms and
  lengths against a separately transcribed WDC opcode matrix in emulation mode and all four native M/X states.
  The shared ISA change preserves the existing 68000 opcode-pattern/extension-word decode behavior and `uint`
  vector API; assembler/disassembler support remains step 3.

## Machines

- **Apple IIgs** first, ROM 01 (FPI; 256 KiB onboard RAM mapped in banks `$00/$01/$E0/$E1`) as the initial target.
  Use the ROM 01 firmware identity `342-0077-B` and SHA-1
  `e4fc7560b69d062cb2da5b1ffbe11cd1ca03cc37` for the MAME oracle. Treat ROM 3 as a distinct board
  revision (CYA in place of FPI, 1 MiB onboard RAM, different firmware and ADB microcontroller ROM), not merely a
  larger-memory ROM option. MAME's `apple2gs` is ROM 03; ROM 01's oracle is `apple2gsr1`. Track memory size and
  expansion RAM as explicit configuration. Apple's copyrighted ROMs are supplied by the user
  (`RETROCORE_IIGS_ROMS`), identified by ROM set and hash; missing or mismatched ROMs report Inconclusive. Keep
  FPI/CYA behavior behind a revision seam if ROM 3 is added. Decide whether the machine goes in
  `Retrocore.Machines.Apple2` or a project that reuses selected IIe components. Implement in this order:
  1. **Master time and test harness.** Use the 14.31818 MHz clock as machine time (`IMachineClock`). Pinned MAME
     revision `dcb34d7dbfd91fcaa8520fe805cc96fb4338415a` asserts 64*14+16=912 14M ticks per line and models slow
     cycles with a fractional 16.16 accumulator (`update_slow_step`/`slow_cycle`); the fast CPU cycle is 5 ticks.
     These are facts about that MAME model, not hardware validation. Reproduce its phase accounting as a comparison
     model only. Verify the line-period discrepancy, synchronization, I/O waits and refresh timing against IIgs
     primary references; do not treat the source comment's older 22,800-tick resynchronization description as
     settled contract. Schedule CPU, Mega II, VGC, IWM, DOC and ADB on master time rather than equating a CPU cycle
     with a video cycle.
  2. **Memory and FPI.** Banked fast/slow/on-board and expansion RAM, ROM mapping, shadowing ($C035), speed register
     ($C036), state register ($C068), language-card behavior and refresh. Split the Mega II scan/soft-switch behavior
     from the IIe's `Apple2Bus`/`Apple2Video` before claiming the IIe video implementation is reusable. Add ROM-free
     synthetic-program tests for mapping, shadowing, language card and per-access wait ticks.
  3. **Mega II and VGC video.** Reuse rendering modes only where the bus/scan timing contract matches. Add the IIgs
     border/text colors, VBL and quarter-second interrupts, VGC super-hi-res (320/640, palettes and fill mode),
     scan-line and one-second interrupts, and `$C019`, `$C02E/$C02F` vertical/horizontal counters. Keep `$C034`
     shared where the border-color and clock/battery functions overlap.
  4. **ADB and clock.** Model the power-on ADB handshake and microcontroller behavior needed by firmware before
     attempting a ROM boot; add the keyboard/mouse protocol and clock/battery RAM. Use an input transcript checked
     against MAME's real microcontroller ROM, not only command-level guesses. Ensure the initial key-status response
     does not falsely report Command-Option held and enter startup self-test.
  5. **Boot dependencies.** Run MAME with an I/O tap to record every device/register the ROM probes through the
     "check startup device" screen. Implement the minimal required behavior for those devices first (including
     stubs where appropriate), then make boot to that screen and the Control Panel a reproducible milestone.
  6. **Storage.** Implement the IWM and 5.25/3.5-inch drive mechanisms as new hardware; the Disk II state-sequencer
     controller is not an IWM. Share drive/media code only where its contracts match. Add SmartPort through firmware
     and GS/OS from a 2IMG or ProDOS-order image. Check the Disk 3.5 card's IIgs paths with slot-card support, not
     as built-in storage.
  7. **Sound.** Ensoniq 5503 DOC with 64 KiB sound RAM and Sound GLU.
  8. **Later:** SCC 8530, AppleTalk and IIe cards in slots 1-7. Keep this separately scoped from initial boot.

  Every machine slice has a ROM-free test and a reference-oracle test. Pin the ROM SHA-1, initialize RAM, battery RAM,
  RTC and ADB input deterministically, and compare MAME at stated master ticks: PC/state trace, qualified I/O access
  log and frame hash. State which oracle outputs are unavailable rather than calling an unrun comparison a pass.

  Desktop: as each slice lands, check the [PGO maintenance
  checklist](../../.claude/skills/performance-testing/overlay.md#native-aot-pgo-maintenance).
  A new machine doesn't touch the trained hot paths, but sharing the IIe's video or memory code does.
- **A W65C802 in an Apple II.** If a W65C802-specific primary source confirms its socket compatibility and bus
  contract, supporting it means the Apple II machine can hold a CPU other than `Processor<TBus>`, which affects the
  hot path and the PGO profile. Do this later, and measure it.
- **Later:** the SNES's 5A22 (a 65C816 with its own DMA and multiply-divide registers) and the WDC W65C265 and
  W65C134 boards are possible, but they're not planned.

## Order and pull requests

Each step is one or more PRs, within copilot-review-loop's limits (about 3,000 changed lines, stacks at most two
deep):

1. **Evidence and bus contract.** The filtered fetcher/parser, shared pin, and corrupt-cache recovery are in
   place. The representative fixture and offline loader checks in [Evidence](#evidence) do not exercise CPU
   execution or establish hardware conformance.
   The sideband and 16-byte trace representation are implemented; the debugger test checks that an unqualified
   RWB-low clock does not hit a data watchpoint but the qualified write does. No bus-facing core is implemented:
   apply the settled qualification and wait contract in step 4, and separately verify IIgs forwarding, master-clock
   timing and the 0–255 per-access wait budget in step 7.
2. **ISA schema and table.** Implemented: state-dependent lengths/effects, E metadata, per-set address width,
   PC-wrap width, bank-qualified references, signatures and register aliases. Shared direct-target calculation and
   formatting support bank-qualified and PC-wrap-aware targets. `W65C816Isa.txt` defines all
   opcodes, independently checked against WDC's matrix across emulation/native M/X states; existing 68000
   pattern-decoding behavior is covered by regression tests. No assembler round-trip requirement in this step.
3. **Assembler and disassembler.** Implement explicit width state, address widths and long forms; resolve direct-page
   selection from D/DBR semantics rather than value-only shrinking; then ca65 and Merlin support, followed by the
   Disk35Host byte-identical conversion and log entry. Put assembler round trips here. Add stateful disassembly and
   bank/PC-wrap behavior. Regenerate and test the extension grammar.
4. **Core.** Implement emulation mode in opcode groups, then native mode, then system sequences/signals, measuring
   performance in the first core slice. Keep ABORT and 65C802 gated on their explicit evidence/source contracts.
5. **Debugger.** Coordinate the shared address widening with the Lisa work (whoever lands first owns it), then add
   stepper, 24-bit frames, width-aware disassembly and memory access.
6. **Analysis.** Widen to sparse multi-bank images; add vector entry state, mode/register propagation, joins and
   call/return checking.
7. **IIgs.** Bring up the master clock, FPI/memory and ROM-free tests first, then video, ADB/clock, minimal boot
   dependencies, storage and sound. Add ROM 3 only as a distinct later board revision.

Steps 3 and 4 can proceed in parallel after step 2; step 4 also needs step 1. Step 5 can proceed once the core
register and cycle interfaces stabilize. Step 7 boot needs steps 4 and 5 plus the minimal devices identified by the
MAME I/O trace.

## Open questions

- The native width directive: ca65's `.a16`/`.i16`, Merlin's `MX`, or one `.mx`?
- How to write a bank-qualified address: `$E1/2000` (as IIgs tools often do) or `$E12000`?
- Does the verified IIgs per-access stretch fit `BusResponse.WaitClocks`'s 0–255 W65C816 input-clock periods?
  Which stretches need variable PHI2 periods at machine level rather than extra whole input clocks? If the verified
  maximum does not fit, extend the contract rather than silently quantizing waits.
- Does the IIgs get its own machine project?
- What are the exact RDY setup/release and IRQ sampling points, including RDY holds on unqualified internal
  cycles and interrupt entry? Check against WDC timing evidence and targeted chip tests.
- Does the IIgs forward or suppress unqualified RMW I/O side effects? Resolve with IIgs references or a hardware
  trace (for example, an RMW at a soft switch) before asserting either behavior.
- Which IIgs timing details in MAME's model (including the line-period discrepancy, I/O waits and refresh timing)
  are confirmed by hardware references and should be treated as contract?
- Does ROM 3 follow only after ROM 01 works, or is there a specific requirement to support it sooner?
- What primary source establishes the W65C802 pinout and internal-cycle behavior? Until then it remains deferred.

## Not part of this

- The IIgs Toolbox and GS/OS as SDK sources with historical names. This is a large conversion that needs its own
  plan once the machine boots.
- The 65C816's undocumented behavior beyond what the fixtures cover; there's very little.
- Accelerator cards (TransWarp GS, ZipGS).
