# Atari ST timing evidence

These are 8 MHz **board clocks**, even when a Mega STE runs its CPU at twice that
rate. A CPU bus-cycle start, a chip comparison, an output pin edge and a CPU
sample are different events. A guest or a second emulator can constrain their
combined effect without measuring any one of them.

| Code | Model | Bounds and evidence | Dependencies and the measurement still needed |
|---|---|---|---|
| `StBus.TimerBDisplayDelay` | 17, both display edges | Cuddly Demos: 16 shows dashes, 17–24 did not in 381 sampled frames (2026-12-29). The upper endpoint is the last successful sample, not the failure threshold. Masked Hatari 2.6.1 binary reads favor 19–20. Mostek's four crystal periods specify input qualification, not latency. | Hold MFP request delay, acknowledge, E phase and CPU admission fixed. Capture DE/TBI, MFP crystal, `TBDR` read and IRQ on one board. Bottom probes constrain the combined path at seven pulse positions. |
| `StGlue.ColorFrameLengthDecision` | 76, slot of line zero | Hatari binary field-count probes: 0 wrong of 3,946 at 76, three wrong at each of 72 and 80 (2026-12-29). This bounds the model at that slot resolution, not silicon. Troed's start-of-frame latch is explicitly untested. | Count HSYNCs between VSYNCs while varying `$FF820A` around the first line at both CPU write phases. Do not infer this latch from the horizontal width or the vertical gate. |
| `StShifter.DelaySlots` | 7 slots, 28 clocks from modeled fetch | Spectrum 512 palette columns and More Or Less Zero constrain relative raster output. Dio's WS1 trace measures 6 DE→LOAD and 18 LOAD→RGB; an assumed four-clock compare→DE gives 28, while mixing the Wiki's compare→LOAD origin gives 26. No independently measured range for this model clock. | Compare CPU palette strobes, LOAD and RGB on each Shifter and wake phase. Do not treat either sum as an absolute measured origin. |
| `StBus.CounterDelay` | 8 | Cuddly, More Or Less Zero, Spectrum viewers and WSDETECT constrain the modeled read lag. The WS4/STE detector arithmetic does not give the right answers with 4 or 12. Dio's 3–6 DE→LOAD is not a counter-read measurement. | Depends on fetch and write coordinates. Sweep aligned and off-slot `$FF8209` reads against LOAD and `/DS`; the off-slot sampling aperture remains unknown and currently uses the bus start. |
| `StBus.Acknowledge` | 8 for level 6 | Not a hardware lower bound. Mostek MK68901 Fig. 23 with `/IEI` low and the Motorola 68000 waveform give an illustrative 11–13 electrical clocks and 12 or 16 to a following aligned RAM slot. The MFP's 4 MHz bus clock, not the timer crystal, determines that figure. | The exact recognition phase and DTACK propagation are unknown. Measure `/IACK`, FC, `/LDS`, DTACK and the next CPU slot. Ordinary MFP reads are a different timing path. |
| `StBus.DelayRequestClocks` | 8, delay-mode timers only | Mostek's delay-mode start-to-interrupt error allows about 4–14 board clocks, not a measured count-to-IRQ delay. On 2026-12-30, both 8- and 16-clock acknowledge let MPPView open with 8–14; 4–7 did not, so 8 has no margin. 14 is the last tested value, not an upper guest failure. | Depends on VBL/Timer A phase, the PAL oscillator, acknowledge and CPU admission. Event counting, pulse width, timer readback and serial/GPIP requests are not delayed. Observe the timer output, pending read and `/IRQ` at known crystal and board phases. |
| `StGlue.ClassicColorVblClock` / `EnhancedColorVblClock` | 54 / 52; observed on slots 56 / 52. Mono stays at 0. | Dio measured ST VSYNC at +104 from HSYNC assertion ([#235959][dio]); published HSYNC comparisons are 462/460, so subtract 512 to express the result on line zero. Atari names the VSYNC interrupt but does not state when IPL asserts. BLT_VERT constrains the guest phase; it does not measure IPL. | Assumes VSYNC and IRQ coincide and the STE keeps the measured interval. Round up to the first slot no earlier than the inferred edge. No equivalent mono trace. Scope HSYNC/VSYNC and IPL together, including the 60 Hz and mono cases. |
| `StGlue` HBL request | Slot 0 | Cwik's E-phase discussion and scope observation support a fixed phase on one board, not an absolute clock. STOP-from-HBL matches the binary oracle at the current phase; the alternate −4 HBL / revised STOP sampling proposal also matches that case. No hardware bounds. | Requires distinguishing IPL assertion, CPU admission, E-clock acknowledge and first handler fetch. Capture IPL, HSYNC, E and `/VPA` in running code and STOP. |
| `StGlue` / `StBus.AlignVideoWrite` classic phase | WS4 (DL4) | Troed documents four physical wake states. Simões' three pulses are 204/160/204 for WS4; WSDETECT yields 204 classic and 180 enhanced. These constrain comparative ordering, not a universal boot phase. | Other classic wake states are real. Measure mode-write strobes and DE/LOAD after cold boots; keep GST MCU distinct. |
| `StBus.SetDisplay` short pulse handling | Opposite edge cancels a pending DE input change; 13–16-clock pulses can be lost | Mostek guarantees reliable counting with both input states stable for about 13.02 board clocks. It does not specify a rejection threshold. A malformed approximately 28-clock DE pulse was observed without a count probe. | Do not use the 17-clock compatibility delay as a measured filter. Sweep TBI pulse width, polarity and MFP crystal phase, and read the count after the pulse. |
| `StBus.BlitterTakeSlots` / `BlitterReleaseSlots` | Acquisition: 1 STE, 2 Mega STE slots; release: 1 on each. Mega ST keeps 0/0. | Atari's Blitter manual documents sharing, not all exchange clocks. MPPView mode 2 reads `$90` on STE and `$92` on Mega STE with the modeled exchanges; omitting or interchanging them failed the board tests, and the two image phases matched the format decoder (2026-12-30). These bound the combination on the tested paths, not all arbitration windows. | Exact separation of acquisition vs. release and subsequent shared-mode grants needs `/BR`, `/BG`, `/BGACK`, `/AS` and the Shifter latch traced on both boards. |
| `StShifter.WriteScroll` / `StGlue.FetchesAhead` | Lower lane (`$FF8265`) controls fetch lead and displacement; upper (`$FF8264`) changes displacement only. | Shifter Inside's word `$0001` followed 20 clocks later by upper-byte `$00` retains eight extra low-resolution bytes / 16 pixels. Genuine STE expands low to 336 but does not expand medium. Atari's STE addendum describes the extra group and displacement. The 20 clocks are a guest interval, not a threshold. | Nonzero even-byte writes without prefetch and exact mid-line latch timing lack independent data. Scope LOAD and RGB while independently varying both lanes and resolution. |
| `StBus.SoundWordWriteResponse` | The first two contiguous PSG word writes wait four clocks each; later writes in that burst do not. Reads, byte writes and isolated word writes retain the old wait. | Sommarhack's six-word `MOVEM.L` needs eight additional clocks in its 512-clock PAL raster loop, not 24. That fixes the total, not the placement. Keeping both initial waits leaves the isolated longword writes in STNICCC, Darwin's Dilemma and BMP Cracktro unchanged. Putting the second wait later also fits the six-word total, but changes those shorter transfers. Cuddly's loop finishes before the next frame more often: it repeats 70 of 500 sampled frames with this rule, versus 84 with a wait on every word. | Atari's 520ST schematic (U12/U19/U40) and STE field service manual (§2.5) show chip-select generation, not latch or `/DTACK` timings. The compatibility rule is shared by the Mega ST and GST MCU machines; Mega STE counts board clocks at either CPU speed. Disk DMA between writes breaks contiguity and restarts the two waits in the model; whether it does so on hardware is open. Scope `/AS`, `/UDS`, `/LDS`, `/DTACK`, BDIR and BC1 for isolated and repeated writes, reads, both widths and the mirrors. The distribution and timing of longer bursts are not measured. |
| WD1772 spin-up | Six index edges after motor-on when spin-up is enabled; an already asserted index is not counted. | The Western Digital WD1770/1772 data sheet, “Type I Commands” and its flow chart, specify six index pulses but do not say whether an index already at the head counts. Excluding it is an inference. Sommarhack's original 1 MiB disk needs the extra revolution to avoid the VBL interrupt that otherwise corrupts TOS's saved stack pointer. | This does not model the spindle's acceleration or fix the initial angular position of a physical disk. |
| `StGlue.StartSlot` / enhanced left preload | A high-resolution pulse at slot 0 of a color line can start fetching there with prefetch requested and displacement zero. PAL right-open fetches still stop at 464 (exclusive). | [Troed's GST MCU table][gst] arms preload at clock 0 and normally completes its four-word low-resolution group at 16; the STE addendum describes fetching an extra group for scroll. Fullast Vinner 2 and Soul Surfer retain that request with a word `$0001` then even-byte `$00`, hold high over clock 0, and have intact planar buffers at a 232-byte stride with no line offset. Fetching the four early words gives 232 bytes without changing the existing right cutoff. | The guests constrain the combined fetch range, not the LOAD pin phase. Start 4 / end 468 also totals 232, but moves the visible picture by four modeled clocks and moves the independently checked right cutoff. Starting at 16 and ending at 480 would similarly move the right edge; a line offset would skip rather than draw the missing words and reads zero in both guests. The model also fetches 188 bytes on a PAL medium-resolution line with the zero-displacement preload; this has not been tested on hardware. Nonzero displacement still excludes the clock-zero preload, and there is no NTSC or Mega STE hardware capture for this stimulus. |

[dio]: https://web.archive.org/web/20240506025733/https://www.atari-forum.com/viewtopic.php?t=24855&start=175#p235959
[gst]: https://temlib.org/AtariForumWiki2018/index.php/ST_STE_Scanlines#Horizontal_GST_MCU_state_machine.2C_STE

The tests use authored stimuli, not distributed guest code or reference pictures:
`CuddlyTimerBPaletteMissesTheOldRightEdge` and `BottomProbeKeepsPalDisplayOpen`
follow the event-count path; `BltVertVblDeadlineIsSeparateFromHbl`,
`MppViewTimerAReloadPrecedesInterruptAdmission` and
`MppViewAndBltVertTopPulseNeedsLineThirtyThree` isolate the three phases of the
upper-border path. The whole-guest sweep is still needed to bound the combined
interrupt sequence. `ShifterInsideExposesAnExtraLowResolutionGroup`,
`MppViewHogTransferIncludesArbitration`,
`MoreOrLessZeroPreloadsTheLeftBorderAtLineStart`,
`FullastVinner2AndSoulSurferFetchFromClockZero`,
`PaletteWritesLandWhereSpectrumPicturesNeedThem`, and the WSDETECT, Troed and
Simões rows check the horizontal timing independently.

`SpectrumAndWsDetectReadTheVideoCounterAfterFetches` exercises the counter lag
behind the timing reads in Cuddly, Spectrum 512 and WSDETECT: both 4 and 12 clocks
move a read past the expected fetch boundary.
`BottomBorderFieldCountDependsOnTheLineZeroRestore` preserves the field-count
probe's 72/76 restore cases in both directions. A decision at 72 or 80 changes
the field standard for one of the restores.
`SommarhackRasterTemplateFitsOnePalLine` runs an authored 512-clock line on
the eager and on-demand boards, including an uncached 16 MHz Mega STE.

## Open cases

- HWS_FULL stayed at 200 fetched lines in one cold start of a 1 MB Mega STE,
  without an extra reset. The same setup also stayed closed on main
  (`a6dd32bd9`, sampled at 100–190 s); this is not a regression in the timing change.
- See the last column of the table for unresolved pin timing and phase questions.

Other sources: [Troed's ST STE Scanlines](https://temlib.org/AtariForumWiki2018/index.php/ST_STE_Scanlines),
[Mostek MK68901 Rev C](https://archive.org/details/United_Technologies_Mostek_MK68901_REV_C_Dec_1982),
[Motorola M68000 User's Manual](https://www.nxp.com/docs/en/reference-manual/MC68000UM.pdf),
and Atari's *520STE Field Service Manual* (§2.5). Hatari was used only as a binary comparison.
