# Backlog: debugger stepping through waits, holds and stack changes

Status: **designed 2026-12-05; nothing built.** Closed PR #465 ("debugger: stop stepping when a CPU waits", branch
`agents/debug-idle-stepping`, 7,120 added lines in 40 files) began as one fix and grew, Copilot round by round, into
caller tracking for every CPU. This plan separates what it fixed into real bugs, each with its smallest fix on main,
and replaces its step-out heuristics with a stated contract. #465's tests are the evidence: where one is cited as
failing, it was run against main (2026-12-05, `{{MAIN}}`) with its file copied in.

## What #465 tried to solve

`DebugSession.Step` runs `Execute` (one instruction, one idle cycle or one held cycle) up to 1,000,000 times and
ends at a boundary of the stepped CPU where the call depth says the step is done. Each tracker
(`DebugCallStack` for the 6502, `Z80CallStack`, `I8080CallStack`, `M6809CallStack`) keeps a list of frames,
prunes a frame once SP is above its slot or its return word changes, and forgets everything when SP is loaded.

| # | Problem | Kind | Evidence |
| --- | --- | --- | --- |
{{TABLE}}

## The real bugs and their smallest fixes

{{FIXES}}

## Step-out caller tracking: a contract instead of heuristics

### Why the heuristics grew

Main forgets every frame when SP is *loaded* (`TXS`, `LD SP`, `LXI SP`/`SPHL`, `LDS`), because a load may switch
stacks. Compilers and runtimes also load SP to allocate locals (6502 `TSX`/`TXA`/`SBC`/`TAX`/`TXS`, Z80
`ADD HL,SP`/`LD SP,HL`, 8085 `SPHL`), and CP/M's BDOS saves SP and runs on its own stack before restoring it. #465
kept the caller through those by guessing where the loaded value came from: TSX-derived X, accumulator arithmetic
with an 8-bit ambiguity resolved toward the active call, saved-and-restored stack registers, register exchanges.
Each guess opened another case. The root mistake is deciding, *at the load*, whether frames died; a load says
nothing about that.

### The rule: loads never end a frame

A frame is **(identity, stack, slot, return address, kind)**: a sequence number unique for the session's life; the
stack the machine names (Apple II main or auxiliary page one, the Apple III's, or the CPU's one address space); the
address its return word was written to; the word; and call, software interrupt or interrupt. A frame ends in exactly
one of four ways, each observed, never inferred:

1. **Returned**: an instruction other than an SP load leaves SP above the slot on that stack, so it read the return
   word as a pop (`RTS`, `RTI`, `RET`, `RETI`/`RETN`, `PULS PC`, `POP`, `PLA` pairs, `INC SP`, `LEAS n,S`).
2. **Overwritten**: the word at the slot no longer matches. Checked lazily through the CPU's side-effect-free view
   of its stack, as main does.
3. **Replaced**: a new call or interrupt pushes its return word at the same slot of the same stack.
4. **Forgotten**: reset, `RunCycles` (which follows no calls), a stack wrap (below), or the cap on frames.

An SP load ends nothing. Frames whose slot is below SP after a load are *suspended*: kept, hidden from the stack
trace, and visible again once SP is back below their slot. 1-3 are "returned" only for 1; 2-4 are **lost**.

### What steps do with it

- **Step out** records the innermost visible frame's identity. It completes at the first boundary after that frame
  *returned*, wherever execution went: the return address, past it (BASIC's `RST $08` skipping its inline byte) or a
  rewritten address, so no SP or address comparison is needed. If the frame is *lost*, it stops there with "The
  tracked caller was lost (stack overwritten, reset or overflowed)". No caller: the request fails, as now.
- **Step over** records the innermost frame at its start (or none). It completes at a boundary where every frame
  created during the step has ended and the start frame has not. A suspended frame has not ended, so stepping over
  `CALL 5` waits for BDOS to restore SP and return instead of stopping inside it, and a `longjmp` to an outer frame
  that leaves inner frames suspended is caught when their slots are reused (2, 3) or by the budget below.
- **The budget** no longer throws: reaching it stops as a pause, "The step did not finish in N instructions; step
  or continue to go on", and so does a device hold that lasts five seconds of machine time (#465's hold stop).

### Its limits, as the contract

- Frames are recognised from the bytes the CPU fetched and the core's interrupt-response state, never from memory
  read after the instruction. A call made by any other means (`PUSH` a return address then `JP`, 6502 `PHA PHA RTS`
  dispatch) is not a frame.
- A routine that pops its own return address to read inline data (`POP HL ... JP (HL)`) returns, by rule 1, at that
  pop: step out stops there. Main stops there too.
- A stack wrap (6502 S crossing `$00`/`$FF` by a push or pop, a 16-bit SP crossing `$0000`) loses every frame on
  that stack: the stack has overflowed. #465's 6502 page-rollover depth counter and its identity work go.
- Writes by DMA or another CPU are seen only through rule 2, when the trackers next look.
- At most 4,096 frames per CPU (main: 256); the oldest beyond that is lost, which step out reports.
- Stacks are told apart only where the machine names them. Two stacks in one address space are one stack to the
  tracker; the suspend rule makes that safe for save-switch-restore code, and a switch that never returns is
  reported by the budget or rule 2, not guessed.
- Across CPU handoffs (SoftCard), each CPU's tracker observes only its own instructions; a CPU held off the bus
  keeps its frames unchanged.

### Interrupt frames, from the core

The trackers stop inferring interrupts from the opcode at PC (main mistakes an interrupt before `PUSH` or `LDS` for
that instruction). `IZ80Core` and `IM6809Core` expose `IsTakingInterrupt`, as `II8080Core.Acknowledged` already
does, and the stepper accumulates it over the instruction:

- Z80: NMI, IM 1 and IM 2 push PC; IM 0 executes the opcode the device supplied (`RST` and `CALL` are frames, with
  the return address they push; `PUSH` and others are not).
- 6809: `CWAI` stacks the whole set itself, so its completion records an interrupt frame (return `pc + 2`) that the
  waking IRQ then uses; `SWI`s are software-interrupt frames; FIRQ stacks three bytes.
- 8080/8085: `RST` from INTR, and TRAP/RST n.5 without a fetch, as main does; a vector opcode never executed is not
  a fetch.

### #465 tests to keep

Keep and adapt, as the contract's acceptance tests: {{KEEP}}

Drop, as tests of heuristics the contract replaces: {{DROP}}

## Pull requests

Each is independently mergeable on main, under about 3,000 changed lines, and in this order.

{{PRS}}

### Native AOT PGO

The bundled profile trains the Desktop, which runs machines through each stepper's `Run` (`RunCycles`) and never
`Step`, `DebugSession.Execute` or the call trackers. PRs that touch only `Step`, `Execute`, the trackers or
`DebugSession` therefore change no profiled method; each still states that assessment, and measures the debug host's
continue speed (`Retrocore.Desktop --benchmark`'s "debug target StepCycle", before and after) because the per-cycle
stepping path is unprofiled and hot. A PR that changes a core (`IsTakingInterrupt` on the Z80 or 6809, or `Run`)
must assess the profile under the checklist in
[overlay.md](../../.claude/skills/performance-testing/overlay.md#native-aot-pgo-maintenance).

## Open questions for the owner

{{QUESTIONS}}
