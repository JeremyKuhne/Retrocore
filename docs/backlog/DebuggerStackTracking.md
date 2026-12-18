# Backlog: debugger stepping through waits, holds and stack changes

Status: **designed 2026-12-05; all five PRs merged: 1 (waits, #485), 2 (holds, #491), 3 (fetched bytes, #502), 4 (frame
contract, #504) and 5 (SoftCard handoffs and data-breakpoint ownership, #506). The two follow-ups they left are done
([Follow-ups](#follow-ups)).**
Closed PR #465 ("debugger: stop stepping when a CPU waits", branch `agents/debug-idle-stepping`, 7,120 added lines in 40
files) began as one fix and grew, Copilot round by round, into caller tracking for every CPU. This plan separates what
it fixed into real bugs, each with its smallest fix on main, and replaces its step-out heuristics with a stated
contract.

#465's tests are the evidence. Its 79 added test methods were run against main `c8df533` with its test files copied
in and no product code: 46 fail on main, 20 pass, 13 need APIs #465 added and could not be compiled, none was skipped,
and 15 ended in main's "Source stepping exceeded its explicit instruction budget" exception. Two fail only because
the test reflects on a `Watch` overload main does not have (`NmiResetKeepsAnInterruptedWatch`,
`AppleThreeEmulationResetKeepsAnInterruptedWatch`), so they prove nothing either way. "Fails" below means on main.

## What #465 tried to solve

`DebugSession.Step` runs `Execute` (one instruction, one idle cycle or one held cycle) up to 1,000,000 times and
ends at a boundary of the stepped CPU where the call depth says the step is done. Each tracker
(`DebugCallStack` for the 6502, `Z80CallStack`, `I8080CallStack`, `M6809CallStack`, and `M6800CallStack` for the
Model 400) keeps a list of frames,
prunes a frame once SP is above its slot or its return word changes, and forgets everything when SP is loaded.

| # | Problem | Kind | Evidence (fails on main) |
| --- | --- | --- | --- |
| 1 | A step over or into a wait (6809 `SYNC`/`CWAI`, 8080 `HLT`, `DI; HALT`) spins on idle cycles until the budget throws | Bug | `SteppingWaitingSixtyEightOhNineStops`, `SteppingHaltedEightyEightyStops` (budget) |
| 2 | Stepping from a breakpoint where the CPU waits hits that breakpoint again, and a wake-up skips the next one | Bug | `SteppingHaltedZ80KeepsItsBreakpointBoundary`, `HaltedZ80MeetsTheNextBreakpointAfterItsInterrupt`, `MaskedInterruptWakingSyncMeetsTheNextBreakpoint` |
| 3 | A device hold (6510 RDY at an opcode fetch, CoCo disk HALT) ends the step before the held instruction runs, skips the breakpoint where the hold ends, or uses up the budget | Bug | `SteppingAHeldOpcodeFetchExecutesTheInstruction` (C64; PC one short), `SteppingThroughCocoDiskHoldReturnsToTheCaller`, `SteppingFromCocoDiskHoldExecutesThePendingInstruction`, `IndefiniteCocoDiskHoldPausesTheStep` |
| 4 | The trackers judge an instruction by peeking memory at the old PC afterwards, so an interrupt taken before `PUSH`, `LD SP` or `LDS` is mistaken for that instruction, IM 0's device-supplied opcode is ignored, and prefixed opcodes are misread | Bug | `Z80InterruptBeforeInstructionKeepsItsFrame`, `Z80InterruptAcknowledgeIsNotAStackLoad`, `Z80ModeZeroDistinguishesPushFromRestart`, `Z80ModeZeroPrefixedInstructionsKeepTheirCallFrames`, `Z80PrefixedInstructionsKeepTheirCallFrames`, `Z80FetchedStackLoadForgetsItsCallerAfterMemoryChanges`, `SoftCardTracksInterruptDuringEitherCpuStep`, `SoftCardDistinguishesModeZeroOpcodes`, `DeviceSuppliedCallAndPushUseTheirExecutedReturnAddress` (8080); not compiled: `InterruptBeforePushHasItsOwnFrame`, `InterruptBeforeLdsKeepsTheCaller` |
| 5 | 6809 `CWAI` stacks the frame itself, so the IRQ that wakes it adds none and step out from the handler runs past `RTI` | Bug | `InterruptWakingSixtyEightOhNineKeepsTheCaller`, `RepeatedWaitStepsKeepTheCaller` |
| 6 | Step out whose caller is forgotten (stack load, 6809 `LDS`, recursion past the 256-frame cap) runs on to the next breakpoint or the budget | Bug | `SteppingOutStopsWhenTheStackIsReplaced`, `SteppingOutStopsWhen6809MovesTheStack`, `SteppingOutStopsWhenRecursionEvictsTheCaller` |
| 7 | Any SP load forgets every caller, so locals allocated through SP (6502 `TSX`...`TXS`, Z80 `ADD HL,SP`/`LD SP,HL`, 8085 `SPHL`, `LD SP,IX` epilogues) and CP/M BDOS's save-switch-restore lose step out and step over | Limitation of main's rule; #465 answered with heuristics | `StepOutRecognizesSavedStackRegister`, `StepOutRecognizesExchangedStackRegister`, `StepOutRecognizes6502SavedStackIndex`, `StepOutRecognizes6502AccumulatorStackArithmetic`, `Model100RestoredStackKeepsTheCaller`, `SteppingOutKeepsLargeArithmeticStackAllocations`, `SteppingOutAcrossAnInnerFrameKeepsTheOuterCaller`, `SteppingOutFollowsARewrittenReturnAfterStackRestore`, `SteppingOutStopsWhenTheSavedStackRegisterIsReplaced` |
| 8 | The SoftCard's two CPUs: an Apple step during a Z80 `LDIR` handoff runs an extra instruction; data breakpoints are reported on the wrong thread, too early, or after a card replacement or reset discarded their instruction | Bug | `SteppingHeldAppleStopsAfterItsFirstInstruction`, `SoftCardStepResumesAnInterruptedHandoff`, `SoftCardStepDoesNotRepeatAnOldFetchWhileTheAppleFinishes`, `InterruptedAppleHandoffReportsItsWatchpoint`, `SoftCardWatchWaitsForInstructionCompletion`, `InterruptedHostWatchFollowsUpdatesAndReset`, `PendingSoftCardWatchSurvivesOnlyAResumedInstruction`, `ReplacingSoftCardDiscardsPendingWatch`, `ContinuingBeamStopReportsPendingSoftCardWatch`, `ResumingSoftCardWatchChecksTheHostBreakpoint`; stepping a CPU while the other has the bus: `SteppingYieldedHaltedSoftCardStopsBeforeTheHostRuns`, `SteppingAppleWaitsForItsBus` and `SteppingSoftCardWaitsForItsBus` |
| 9 | Hitting the 1,000,000 budget throws, which the adapter reports as a failed request | Limitation | the 15 budget failures above |
| 10 | 6502 stack-page rollover and 8-bit SP arithmetic (which of two depths a byte means) | Heuristic; dropped by the contract | `RestoredInterruptStackRetainsNestedCallerAcrossWrap`; not compiled: `AccumulatorArithmetic*` |

Several rows of the step-out tests in 6, 7 and 10 fail only on #465's new "call stack" message; those assert the
new wording, not a wrong stop.

## The real bugs and their smallest fixes

1. **Waits (1, 2, 9).** Add `IsWaiting` to `IDebugTarget` (default `IsIdle`) and `IStepper`: a CPU waiting for an
   interrupt or power, not one held by a device. The steppers take it from their cores (the 6809's `IM6809Core` gains
   it for the CoCo); the Apple and SoftCard targets keep the default. In `Step`, a step that puts its CPU into a wait
   stops at the wait, without passing or checking the breakpoint on the instruction it has not run; one that starts
   in a wait runs until the wait ends. `Continue` and `Step` skip `Hit` while the CPU waits, and `Execute` returns
   when a wait ends at a boundary without an interrupt, so the next breakpoint is checked. Reaching the budget pauses
   instead of throwing. Files: `DebugSession.cs`, `IDebugTarget.cs`, `IStepper.cs`, `MachineDebugTarget.cs`, the
   steppers, `IM6809Core.cs`, `CocoDebugTarget.Core.cs`, `docs/Breakpoints.md`, and the Model 400's docs.
2. **Holds (3).** A CPU is held when a device holds it (`IsHeld`, or idle without waiting, as the CoCo's and the
   6800's HALT line). Cycles the stepped CPU spends held do not count toward the budget; a hold that lasts five
   seconds of machine time pauses the step with "The CPU is still held by a device". A step that starts held goes on
   into the held instruction, so one held at an opcode fetch completes only after that instruction ends; one that
   meets a hold is judged where the hold ends. `Execute` returns when a hold ends at a boundary, so stepping and
   continuing check the breakpoint there, as for a wait. A SoftCard CPU waiting for the other to give back the bus is
   not `IsHeld` on main, so it is left to PR 5. Files: `DebugSession.cs`, `docs/Breakpoints.md`.
3. **Fetched bytes and interrupt responses (4).** Each stepper records what ran from the cycles it already sees: the
   opcode, with the Z80's index or `ED` prefix and the 6809's page byte, and whether the core was taking an interrupt
   (`IsTakingInterrupt`, ORed over the instruction; the 8080 keeps its INTR acknowledge and no-fetch response flags).
   The trackers classify from those instead of `Peek(pc)`. In mode 0 a Z80 device supplies the bytes of its
   acknowledges and the CPU reads the rest at PC, so a supplied `RST` or `CALL` pushes PC past what was read from
   memory; the 8080's INTR `CALL` reads its address at PC the same way, and a supplied `PUSH` is no frame. An index
   prefix before `CALL`, `RST` or `LD SP` is spent, a byte longer. A halted Z80's refresh fetches between boundaries
   are not followed. The cores already have `IsTakingInterrupt`; the Z80's, 6809's and 6800's debugger core
   interfaces gain it and `LastCycle`, the 8080's `LastCycle`, and the SoftCard's `Z80Card` calls a `TStateStepped`
   hook after each T-state so its target can follow the fetches. Files: the Z80, 8080, 6809 and 6800 steppers and
   trackers, a `Z80Instruction` struct, `IZ80Core.cs`, `II8080Core.cs`, `IM6809Core.cs`, `IM6800Core.cs`, the
   `*DebugTarget.Core.cs` forwarding, `SoftCardDebugProcessor.cs` and `Z80Card.cs`.
4. **CWAI (5).** `CWAI` stacks the whole set, E set, and waits; the interrupt that wakes it stacks nothing, so
   `M6809CallStack` takes that response's frame from the one `CWAI` left, with the caller's S above it, as the 6800's
   tracker does for `WAI`. Files: `M6809CallStack.cs`, `M6809Stepper.cs`.
5. **Lost callers (6).** Part of the contract below: step out stops with an explicit message when its frame is lost.
6. **SoftCard handoffs (8).** `Execute` tracks the requested CPU leaving and reaching its boundary even when it
   began held there; a data hit belongs to the CPU whose cycle made it, waits for that CPU's instruction to finish,
   and is discarded if that instruction is abandoned (Z80 restart, card replaced, a CPU reset). A step that ends
   beside the other CPU meets the stepped CPU's breakpoint once; a halted Z80 without the bus and with no restart
   queued stops a step at once. Files: `DebugSession.cs`, `DebugSession.Breakpoints.cs`, `SoftCardDebugProcessor.cs`
   (`Instructions`, the Z80's count of finished instructions), `Z80Card.cs` (`Restarts`, its count of resets that
   start the Z80 over, and `RestartPending`), `SoftCard.cs`, `SoftCard3.cs`, the Apple II and III targets
   (`IsHeld`), and, so a reset reads as one, `Z80Stepper.cs`, `M6809Stepper.cs` and `CocoDebugTarget.cs`. Tests
   beyond row 8's: `SteppingHaltedZ80WithAQueuedRestartWaitsForItsBus`, `SteppingAppleRunsOnceTheZ80GivesTheBusBack`,
   `SteppingZ80BesideTheAppleMeetsItsBreakpointOnce` and `ResetInstructionTests`.

## Step-out caller tracking: a contract instead of heuristics

### Why the heuristics grew

Main forgets every frame when SP is *loaded* (`TXS`, `LD SP`, `LXI SP`/`SPHL`, `LDS`, `TFR`/`EXG` to S), because a
load may switch stacks. Code also loads SP to allocate and free locals, and CP/M's BDOS saves SP, runs on its own
stack and restores it. #465 kept callers through those by guessing where the loaded value came from: TSX-derived X,
accumulator arithmetic with an 8-bit ambiguity resolved toward the active call, saved and restored stack registers,
register exchanges. Each guess opened another case. The mistake is deciding *at the load* whether frames died; a
load says nothing about that.

### The rule: loads never end a frame

A frame is **(identity, stack, slot, return address, kind)**: a sequence number unique for the session's life; the
stack the machine names (Apple II main or auxiliary page one, the Apple III's, or the CPU's one address space); the
address its return word was written to; the word; and call, software interrupt or interrupt. A frame ends in exactly
one of four ways, each observed, never inferred:

1. **Returned**: an instruction that is not an SP load moves SP from a value at which the frame's return word's last
   byte to be pulled is still on the stack up to one at which it is not, so it popped the return word (`RTS`, `RTI`,
   `RET`, `RETI`/`RETN`, `PULS PC`, `POP`, two `INC SP`, `LEAS n,S`). A pull of what was stacked below the word ends
   nothing: the BBC Micro's MOS pulls an interrupt's stacked P to test for `BRK` and pushes it back, and the interrupt's
   frame stays. Calls are nested in time, so the frames pushed after it on that stack that are still tracked, suspended
   by a load that left them, were abandoned (a `longjmp` out of them) and are lost with it.
2. **Overwritten**: while the frame is suspended, the word at the slot no longer matches, as of the instruction that
   changed it (even a push that brings SP back to the frame), checked through the CPU's side-effect-free view of its
   stack, as main does. An active frame is on the stack, where no push reaches it unless its routine pulled the word's
   first byte, so a change to its word is its routine rewriting where it returns, and step out follows it.
3. **Replaced**: a new call or interrupt pushes its return word over the same slot of the same stack, wholly or in
   part.
4. **Forgotten**: reset, `RunCycles` (which follows no calls), a 6502 stack page that wraps, or the cap on frames.

An SP load ends nothing (`TXS`; `LD SP`, `LXI SP`, `SPHL`; `LDS`, `TFR`/`EXG` into S, `PULU` of S, `LEAS` from another
register, PC-relative, from an address or indirect; the 6800's `LDS` and `TXS`). A frame whose return word's last byte
to be pulled is off the stack after a load, or on a stack not in use, is *suspended*: kept, shown in the stack trace
marked "(suspended)", and active again once SP is back where that byte is on the stack. A frame that ends by 2, 3 or 4
is **lost**.

### What steps do with it

- **Step out** records the innermost frame's identity, suspended or not. It completes at the first boundary after that
  frame *returned*, wherever execution went: the return address, past it (BASIC's `RST $08` skipping its inline byte) or
  a rewritten address; no SP or address comparison is needed. If the frame is lost, it stops there with "The tracked
  caller was lost", naming the ways (a run that follows no calls counts as a reset, the cap as an overflow). With no
  caller, the request fails, as now.
- **Step over** completes at a boundary where every frame created during the step has ended; stepping over a return
  ends the start frame too, and completes. A suspended frame has not ended, so stepping over
  `CALL 5` waits for BDOS to restore SP and return instead of stopping inside it.
- **The budget** stops as a pause, as does a five-second device hold (fix 1 and 2).

### Its limits, as the contract

- Frames come from the bytes the CPU fetched and the core's interrupt-response state, never from memory read after
  the instruction. A call made any other way (`PUSH` then `JP`, 6502 `PHA PHA RTS` dispatch) is not a frame.
- A routine that pops its own return address to read inline data (`POP HL ... JP (HL)`) returns, by rule 1, at that
  pop, and step out stops there. Main stops there too.
- A 6502 stack wrap (S crossing `$00`/`$FF` by a push or pull) loses every frame on that page: it has overflowed. A
  16-bit SP compares within half its range, so a stack that crosses `$0000`, as CP/M's from SP = 0, keeps its frames.
  #465's 6502 depth counter, page-rollover identity and accumulator tracking go.
- A switch to another stack that never comes back (a task switch, `longjmp` past the caller) leaves the caller
  suspended. Step out, and step over of the call that switched, then run until the old slot is reused (lost) or the
  budget pauses; neither stops at the switch, as #465 did, because a load cannot tell a switch from BDOS's
  save-switch-restore. A switch to a stack below the caller looks like an allocation and leaves it active.
- Coroutines that switch stacks within a call break rule 1's nesting: another coroutine's suspended frames pushed
  during the call are lost when it returns.
- Writes by DMA or another CPU are seen only through rule 2, when the tracker next looks; a bank switch that maps
  a suspended frame's stack away makes it look overwritten.
- At most 4,096 frames per CPU (main: 256); the oldest beyond that is lost, which step out reports.
- Across SoftCard handoffs each CPU's tracker sees only its own instructions; a CPU off the bus keeps its frames.

### Interrupt frames

- Z80: NMI, IM 1 and IM 2 push PC; IM 0 runs the opcode the device supplied, and `RST` and `CALL` there are frames
  with the return address they push (past what the CPU read from memory), `PUSH` and others are not.
- 6809: IRQ, NMI and `SWI`s stack twelve bytes, FIRQ three; `CWAI` stacks first (fix 4).
- 8080/8085: `RST` from INTR, and TRAP/RST n.5 without a fetch, as main does; a vector opcode never run is no fetch.
- 6800: `SWI`, IRQ and NMI push seven bytes; `WAI` stacks first and the waking interrupt uses that frame, which
  main's `M6800CallStack` already did from the wait it started in; PR 3 takes the other interrupts from
  `IsTakingInterrupt` rather than the stepper's no-fetch flag, and instructions from the fetched opcode.
- 6502: unchanged; it already reads its cycles.

### #465 tests to keep

Keep, adapting messages and, where noted, expectations: every test cited for rows 1-5 and 8;
`SteppingOutStopsWhenRecursionEvictsTheCaller` (recursion past 4,096); `SteppingOutStopsWhenTheStackIsReplaced` and
`SteppingOutStopsWhen6809MovesTheStack` (expect the stop when the old slot is reused, not at the load); all row-7
scenarios, which the contract must pass without special cases; the passing controls
`SteppingOutKeepsTheCallerWhenTheStackIsRestored`, `SteppingOutKeepsTheCallerWhenTheStackPointerIsUnchanged`,
`SteppingOutFollowsARewrittenReturn`, the `*SelfModifyingOpcode*` tests, `Z80PrefixedStackLoadsForgetOldCalls` and
`Z80ModeZeroStackLoadForgetsTheOldCalls` (rewritten: the old calls are suspended, not forgotten);
`Model100StackPushCanOverwriteItsOwnOpcode`, `M6809StackPushCanOverwriteItsOwnOpcode`, `Model100TracksExchangedStackRegister`,
`Model100RestoresTheStackAfterRewritingTheReturn`, `RestoringLargeLocalStackKeepsTheCaller`.

Drop, as tests of heuristics the contract replaces: `AccumulatorArithmeticRetainsStackDepth`,
`AccumulatorArithmeticCanDiscardTheActiveCaller`, `RestoredInterruptStackRetainsNestedCallerAcrossWrap` (becomes a
wrap-loses-frames test), `InnerAllocationUsesOuterBaseAcrossStackWrap`, `InterruptRestoresAStackDerivedRegister`,
`FirqDoesNotRestoreAStackDerivedRegister`, `InterruptRestoresStackDerivedRegisterForStepOut`,
`DeviceSuppliedExchangeKeepsStackProvenance`, `M6809InnerAllocationCanUseAnOuterStackBase` and
`M6809DerivedRegisterAllocationsKeepTheCaller` (fold their scenarios into the row-7 set).

## Pull requests

They follow the Model 400 PRs, which do not depend on them (neither OSI monitor runs `WAI`).
Each is independently mergeable on main, under about 3,000 changed lines, and in this order. Sizes are estimates
from #465's diff, tests included.

1. **Stop instruction steps at CPU waits** (fixes 1; rows 1, 2, 9; about 900 lines). PGO: `DebugSession` and target
   properties only; no profiled method changes, no retraining.
2. **Let device holds finish the held instruction** (fix 2; row 3; about 900 lines). PGO: `DebugSession.Step` and
   `Execute` only, which the Desktop does not run; no retraining.
3. **Classify instructions by their fetched bytes and the core's interrupt response** (fixes 3, 4; rows 4, 5; about
   2,000 lines). PGO: the Z80, 6809, 6800 and 8080 steppers' `Step`, which is the debug host's per-cycle path but not
   the Desktop's (`Run` is untouched); cores unchanged. `Z80Card.StepTState` gains a null-checked hook, run only with
   a SoftCard, which no training workload has. No retraining; measure the debug path's speed.
4. **Frame lifecycle contract** (rows 6, 7, 10; about 2,500 lines): frame identity and the four endings in all five
   trackers, suspension, step out and over by identity, the lost-caller stop, the 4,096 cap, and `Breakpoints.md`.
   If it runs over, split the 6502 tracker into its own PR after the other four. PGO: trackers and `Step` only;
   `Run` keeps calling `Reset`. No retraining; measure.
5. **SoftCard handoffs and data-breakpoint ownership** (fix 6; row 8; about 2,500 lines). Last, because it reworks
   `Execute` after 1 and 2. PGO: `Z80Card` gains counters on its handoff path, which the IIe training workloads do
   not exercise (no SoftCard). Check `Z80Card`'s per-cycle methods for generated-code change; retrain only if they
   are in the profile.

### Follow-ups

What the PRs noted and left, both done:

- **The Model III's NMI reset** (#506 claimed it but tested only the Model I's): `ResetInstructionTests` checks
  that a Model III reset, an NMI, keeps the instruction in flight and then reaches its handler.
- **A stale "(suspended)" mark** (#504): the stack trace marked callers by the SP after the last instruction followed,
  so an SP changed while stopped would leave the mark stale until the next step. No request writes SP today (every
  path that sets it also forgets the calls), but the trace now uses the SP it shows when its CPU is at an
  instruction boundary, for every tracker, so the mark stays right if one does. Partway through an instruction, as
  when the 64's 6510 is held by RDY in an RTS, it keeps the SP of the last instruction followed. `SuspendedFrameTests`
  moves SP while stopped on each CPU, the SoftCard's Z80 thread among them, and checks the trace, and checks a 64
  held partway through an RTS.

### Native AOT PGO

The bundled profile trains the Desktop, which runs machines through each stepper's `Run` (`RunCycles`) and never
`Step`, `DebugSession.Execute` or the trackers. None of these PRs changes a CPU core or `Run`, so none is expected
to need a refresh. Each states that assessment under the
[checklist](../../.claude/skills/performance-testing/overlay.md#native-aot-pgo-maintenance), and PRs 3-5 compare
`retrocore-desktop --benchmark`'s "debug target StepCycle" before and after, because that per-cycle path is hot and
unprofiled.

## Decisions

The owner answered the design's questions on 2026-12-05:

1. **Waits.** A step over `HALT`, `WAI`, `CWAI` or `SYNC` stops at the wait, as PR 1 does; the next step goes on
   once an interrupt wakes the CPU.
2. **Stack switches.** Across a stack switch the caller stays on the call stack, marked suspended. Step out does not
   stop at the switch; it runs until the caller returns, is lost, or the budget pauses it.
3. **The budget.** Steps stay bounded and synchronous; a step that exceeds its budget pauses where it is, with a
   message, rather than throwing.
4. **Inline-data routines.** Step out stops at the instruction that pops the caller's return address, including a
   routine's pop to read inline data.
5. **Overwrite checks.** Keep main's lazy peek of the return word; a bank switch that maps the stack away can make
   its frames look lost, and that stays a stated limit.
6. **SoftCard data hits.** A data watchpoint hit is reported on the thread of the CPU that made the access, once
   that CPU's instruction finishes, and is discarded if that instruction is abandoned.
