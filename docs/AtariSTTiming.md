# Atari ST timing evidence

These are 8 MHz **board clocks**, even when a Mega STE runs its CPU at twice that
rate. A CPU bus-cycle start, a chip comparison, an output pin edge and a CPU
sample are different events. A guest or a second emulator can constrain their
combined effect without measuring any one of them.

For the STE, [Atari ST-4081 Rev A][gst-drawing] is the maker's GST MCU drawing.
Its restored revision is not confirmed against a production chip; gate and pad
delays are not specified. Sheets 7 and 48 place the 2 MHz counter edge 3.5 clocks
into a four-clock slot; sheet 10 shows mode writes latching at the end of the data
strobe. The comparison edge and the last CPU write that can reach it are not
interchangeable. The classic ST, Mega ST and STacy have separate GLUE logic.

| Code | Model | Bounds and evidence | Dependencies and the measurement still needed |
|---|---|---|---|
| `StBus.TimerBDisplayDelay` | 17 board clocks on both DE edges, all five models | On GST MCU, sheet 29 puts DE 3.5 clocks into the modeled slot; the MK68901 specifies four crystal periods of input qualification (about 13.02 clocks), giving 16.5 rounded to 17. The four periods are **not** a documented DE-to-count latency. If the count occurs on the fourth sample, crystal phase gives about 13.3–16.5 on STE, or about 13.8–17 with the illustrative four-clock classic ST compare-to-DE gap. Cuddly Demos has dashes at 16 but not at 17–24 in 381 sampled frames; 24 is not an upper bound. Older comparison reads favored 19–20, but do not supersede the drawing and MFP bound. | A fixed delay omits crystal-phase jitter and can suppress short DE pulses; it is not an IRQ or acknowledge delay. Cuddly and seven bottom-border pulse positions constrain the combined path. Capture DE/TBI, the MFP crystal, `TBDR` read strobes and `/IRQ` on classic ST and GST MCU boards with CPU admission and E phase accounted for. |
| `StGlue` frame standard, GST MCU | 263/313 lines chosen in slot 56 of line 1, the slot containing the 59.5 comparison | ST-4081 sheets 26–27 put this load alongside the line's length load; sheet 10 latches mode writes at the end of the data strobe. The last write start that counts in the model is 52 of line 1; a start at 56 is too late. Gate and pad delays at the physical boundary are not specified. The old line-0 slot 76 is a classic compatibility rule, contradicted here by the drawing. | Separate from VBL, the DE gate and every other line's width decision. Bottom-border frequency pulses can change the next frame's line count, sync and picture origin through line 1. Count HSYNCs between VSYNCs while sweeping `$FF820A` around line 1 slots 52 and 56 on both GST MCU models. |
| `StGlue.ClassicFrameLengthSlot` | 76 on line 0, classic ST, Mega ST and STacy | In the field-count compatibility probe, slot 76 matched all 3,946 observations, while 72 and 80 each missed three. No measurement of this latch on a classic board, and no reason to carry over the GST MCU drawing. | The bottom-border probe constrains which frame length follows restoration of `$FF820A`. Sweep aligned and off-slot writes on real classic boards and count HSYNCs between VSYNCs. |
| `StShifter.DelaySlots` | 7 slots, 28 clocks from modeled fetch | Spectrum 512 palette columns and More Or Less Zero constrain relative raster output. Dio's WS1 trace measures 6 DE→LOAD and 18 LOAD→RGB; an assumed four-clock compare→DE gives 28, while mixing the Wiki's compare→LOAD origin gives 26. No independently measured range for this model clock. | Compare CPU palette strobes, LOAD and RGB on each Shifter and wake phase. Do not treat either sum as an absolute measured origin. |
| `StShifter.AdvanceSlot` (ST, Mega ST, STacy) | LOAD starts 8 clocks after the modeled fetch; the word counts at its end one clock later, when a waiting pixel counter starts at 4. A mode write counts 4 clocks after its bus cycle starts. | [Jorge Cwik's reading of the chip][decap] describes the four-word reload at a 16-pixel wrap; [#293102][load-edge] identifies the ending edge. LoSTE and ULM's medium stabilizer constrain the additional clock (S20). Alien's measured 13/9/5/1-pixel shifts constrain the counter start against the write, which this choice does not move. | Other wake states may lose a LOAD near a reload; that race is not modeled. The seven clocks from the shift registers to the picture are what `DelaySlots` leaves, not a measurement. Medium starts two clocks after low in the model; the physical offset varies with wake state. The STE's lines still start afresh. See S9 and S19 for the classic left opening. |
| `StBus.CounterDelay` | 8 | Cuddly, More Or Less Zero, Spectrum viewers and WSDETECT constrain the modeled read lag. The WS4/STE detector arithmetic does not give the right answers with 4 or 12. Dio's 3–6 DE→LOAD is not a counter-read measurement. | Depends on fetch and write coordinates. Sweep aligned and off-slot `$FF8209` reads against LOAD and `/DS`; the off-slot sampling aperture remains unknown and currently uses the bus start. |
| `StBus.Acknowledge` | 8 for level 6 | Not a hardware lower bound. Mostek MK68901 Fig. 23 with `/IEI` low and the Motorola 68000 waveform give an illustrative 11–13 electrical clocks and 12 or 16 to a following aligned RAM slot. The MFP's 4 MHz bus clock, not the timer crystal, determines that figure. | The exact recognition phase and DTACK propagation are unknown. Measure `/IACK`, FC, `/LDS`, DTACK and the next CPU slot. Ordinary MFP reads are a different timing path. |
| `StBus.DelayRequestClocks` | Keep 8, delay-mode timer requests only | Mostek's start-to-interrupt error permits about 4–14 board clocks, not a count-to-IRQ measurement. With the old VBL, MPPView needed 8–14 and did not open at 4–7; with corrected VBL it also opens at zero on STE and Mega STE. That program no longer selects 8. Keep the existing in-range value: no better delay has been measured, and removing it would change other interrupt schedules to an unsubstantiated zero. | CPU admission, acknowledge, oscillator and VBL phase can hide an error here. No change to event counts, pulse width, readback or serial/GPIP. Observe the timer output, pending-bit read and `/IRQ` at known crystal and board phases. |
| `StGlue.EnhancedColorVblSlot` | Line 0, clock 59.5, first observed in slot 60 on STE and Mega STE; monochrome remains at slot 0 | ST-4081 sheets 26–28 derive the request from the end of VSYNC; gate and pad delays leave about half a clock of uncertainty in the edge placement. The old slot 52 extrapolated from an ST sync interval, not from GST MCU logic. Slot 56 would precede the drawn color edge. The monochrome edge is drawn at −4.5 from line zero. The Mega STE schematic (Rev 2, PDF pp. 5, 8) sends VSYNC into the SCU; its extra propagation time is unknown. | BLT_VERT and MPPView use the changed color VBL-to-handler phase. Measure HSYNC, VSYNC and IPL together in 50 Hz, 60 Hz and mono, including both sides of the Mega STE's SCU. |
| `StGlue.ClassicColorVblSlot` | Line 0, inferred clock 54, observed in slot 56; mono stays at 0 | Dio measured ST VSYNC +104 after HSYNC assertion ([#235959][dio]); the published ST HSYNC comparison at 462 gives 54 after subtracting 512. This does not measure the interrupt pin. No independent bound for 60 Hz, mono or the classic siblings; do not substitute the STE edge. | Scope sync and IPL together, including wake states and the Mega ST and STacy. BLT_VERT's relative deadline is not a measurement of these pins. |
| `StGlue` HBL request (open) | Keep slot 0 on all models | ST-4081 sheets 26, 28 and 30 put GST MCU HBL on the **same edge** as the next line's vertical-display check: 503.5 on a 512-clock PAL line, 8.5 clocks before the line ends. Moving HBL to slot 504 stopped {Closure}'s border calibration on STE (0/5 instead of 5/5). An additional 8–10 CPU clocks in diagnosis restored 5/5; 6 restored 4/5. Not implemented: the data do not place the missing time in STOP exit, interrupt recognition or autovector acknowledge, and Motorola's acknowledge waveform supports the existing model. The drawings do not cover the classic GLUE's HBL. | Preserves current border admission; retaining slot 0 is not a claim about the pin. Scope HSYNC, IPL, `/AS` with FC, E and `/VPA` through STOP and acknowledge to locate the missing time. |
| `StGlue.MonochromeVerticalDecision` (open) | Keep slot 220 for the monochrome vertical-display check | ST-4081 sheets 26 and 30 put the check at the end of HSYNC: 215.5 of the 224-clock line, giving slot 216 if rounded up. This drawing covers the GST MCU, not the classic GLUE. | A different comparison would change which late mode writes affect the next line. Sweep mode writes around slots 212–220 and capture HSYNC and DE on a production GST MCU board before changing it. |
| {Closure} on Mega STE (open) | No SCU offset or CPU response adjustment | The schematic routes HSYNC/VSYNC to the SCU, not GST MCU IPL to the CPU. With the drawn request positions, an extra 8 CPU clocks recovered 5/5 calibration phases on STE but only 1/5 on Mega STE; adding another 8 to both sync requests recovered 5/5 on Mega STE. This constrains the combined phase, not its distribution or a hardware range. The SCU delay is undocumented; neither adjustment is supported as a model change. | Scope SCU HSYNC/VSYNC inputs and IPL outputs along with CPU recognition, E and acknowledge at both CPU speeds. This is separate from the STE picture's Shifter behavior. |
| `StGlue` / `StBus.AlignVideoWrite` classic phase | WS4 (DL4) | Troed documents four physical wake states. Simões' three pulses are 204/160/204 for WS4; WSDETECT yields 204 classic and 180 enhanced. These constrain comparative ordering, not a universal boot phase. | Other classic wake states are real. Measure mode-write strobes and DE/LOAD after cold boots; keep GST MCU distinct. |
| `StBus.SetDisplay` short pulse handling | Opposite edge cancels a pending DE input change; 13–16-clock pulses can be lost | Mostek guarantees reliable counting with both input states stable for about 13.02 board clocks. It does not specify a rejection threshold. A malformed approximately 28-clock DE pulse was observed without a count probe. | Do not use the 17-clock compatibility delay as a measured filter. Sweep TBI pulse width, polarity and MFP crystal phase, and read the count after the pulse. |
| `StBus.BlitterTakeSlots` / `BlitterReleaseSlots` | Acquisition: 1 STE, 2 Mega STE slots; release: 1 on each. Mega ST keeps 0/0. | Atari's Blitter manual documents sharing, not all exchange clocks. MPPView mode 2 reads `$90` on STE and `$92` on Mega STE with the modeled exchanges; omitting or interchanging them failed the board tests, and the two image phases matched the format decoder (2026-12-30). These bound the combination on the tested paths, not all arbitration windows. | Exact separation of acquisition vs. release and subsequent shared-mode grants needs `/BR`, `/BG`, `/BGACK`, `/AS` and the Shifter latch traced on both boards. |
| `StShifter.WriteScroll` / `StGlue.FetchesAhead` | Lower lane (`$FF8265`) controls fetch lead and displacement; upper (`$FF8264`) changes displacement only. | Shifter Inside's word `$0001` followed 20 clocks later by upper-byte `$00` retains eight extra low-resolution bytes / 16 pixels. Genuine STE expands low to 336 but does not expand medium. Atari's STE addendum describes the extra group and displacement. The 20 clocks are a guest interval, not a threshold. | Nonzero even-byte writes without prefetch and exact mid-line latch timing lack independent data. Scope LOAD and RGB while independently varying both lanes and resolution. |
| `StBus.RegisterResponse`: PSG on GST MCU | One board clock per read or write, byte or word, mirrors included; the next RAM access still aligns normally | ST-4081 sheets 3, 7 and 8 give DTACK after two CPU clocks of the select sequence, one wait in the board's bus model. The old four clocks on each of the first two consecutive word writes contradict that decode. At an aligned start, one or two accesses each leave four additional clocks total including the next RAM slot; six leave eight. | Changes CPU phase and the spacing of PSG updates, including sample playback. Check the DTACK-to-strobe relation and read/write setup on a production STE and on Mega STE at both CPU speeds. |
| `StBus.RegisterResponse`: PSG on classic ST, Mega ST and STacy | Apply the same one-board-clock rule as a compatibility inference | Sommarhack needs exactly eight extra clocks over six writes and the next RAM slot: six waits plus two alignment clocks. Four clocks per word would give 24; four each on the first two words fits the total but has no hardware evidence for this distribution. The 520ST schematic (U12/U19/U40) shows selection but not wait timing. TNT's *Death of the Left Border* and the Dark Side of the Spoon menu also open their borders on the intended lines, which the earlier rule missed. Neither was used to choose this timing. TNT still has the wrong Shifter word phase (S9), and Spoon still has black frames. No measured per-access range on classic GLUE. | Changes shorter sequences, TOS's boot checkpoints and PSG sample cadence; Sommarhack's raster constrains only the six-write group. Scope `/AS`, `/UDS`, `/LDS`, `/DTACK`, BDIR and BC1 for isolated and burst reads and writes at both widths, including mirrors and DMA interruptions. |
| `StBus.BlitterWrite`: PSG (open) | Blitter writes reach the PSG without a PSG-specific wait in the model | They bypass the CPU's `RegisterResponse`; the one-clock CPU result does not establish how a Blitter transfer to the PSG is acknowledged. No guest requirement or hardware range is established here. | A wait would affect the Blitter's next bus slot. Compare `/AS`, `/DTACK`, BDIR and BC1 for a Blitter transfer and a CPU write on the same board. |
| WD1772 spin-up | Six index edges after motor-on when spin-up is enabled; an already asserted index is not counted. | The Western Digital WD1770/1772 data sheet, “Type I Commands” and its flow chart, specify six index pulses but do not say whether an index already at the head counts. Excluding it is an inference. Sommarhack's original 1 MiB disk needs the extra revolution to avoid the VBL interrupt that otherwise corrupts TOS's saved stack pointer. | This does not model the spindle's acceleration or fix the initial angular position of a physical disk. |
| WD1772 forced index interrupt | `$D4` starts a stopped motor and enables IRQ on index without the six-pulse spin-up wait. | Western Digital's Type IV command table specifies an interrupt on every index, but does not state when `$D4` asserts MO. Antiques starts each batch of reads with `$D4`; the second request is more than ten turns after the previous read ends. A physical 1040STE advances past it. | The guest constrains motor startup and IRQ delivery, not the delay to the first pulse or the motor's exact cutoff with the index interrupt still enabled. |
| `StGlue.StartSlot` / early enhanced fetches | A high-resolution pulse at slot 0 of a color line can start fetching there with prefetch requested and displacement zero. PAL right-open fetches still stop at 464 (exclusive). | Sheet 29 models early DE through a phase chain, not a read ahead that bypasses the video counter. The [GST MCU scanline table][gst] calls the four-word low-resolution group preload; the STE addendum describes fetching an extra group for scroll. Fullast Vinner 2 and Soul Surfer retain that request with a word `$0001` then even-byte `$00`, hold high over clock 0, and have intact planar buffers at a 232-byte stride with no line offset. Fetching the four early words gives 232 bytes without changing the existing right cutoff. | The guests constrain the combined fetch range, not the LOAD pin phase. Start 4 / end 468 also totals 232, but moves the visible picture by four modeled clocks and moves the independently checked right cutoff. Starting at 16 and ending at 480 would similarly move the right edge; a line offset would skip rather than draw the missing words and reads zero in both guests. The model also fetches 188 bytes on a PAL medium-resolution line with the zero-displacement request; this has not been tested on hardware. Nonzero displacement still excludes the clock-zero fetch, and there is no NTSC or Mega STE hardware capture for this stimulus. |

[dio]: https://web.archive.org/web/20240506025733/https://www.atari-forum.com/viewtopic.php?t=24855&start=175#p235959
[decap]: https://web.archive.org/web/20240504174306/https://www.atari-forum.com/viewtopic.php?t=29658&start=25
[gst]: https://temlib.org/AtariForumWiki2018/index.php/ST_STE_Scanlines#Horizontal_GST_MCU_state_machine.2C_STE
[gst-drawing]: https://www.chzsoft.de/asic-web/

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
`BottomBorderFieldCountDependsOnTheLineZeroRestore` preserves the classic
field-count probe's 72/76 restore cases in both directions;
`SteFrameStandardDependsOnTheLineOneRestore` checks line 1 CPU write starts at
48, 52 and 56. `SteWakesForVblAfterLineOneShortensTheFrame` leaves HBL pending
and checks the newly advanced VBL deadline; `GstMonochromeVblStaysAtSlotZero`
checks monochrome separately.
`SommarhackRasterTemplateFitsOnePalLine` runs an authored 512-clock line on
the eager and on-demand boards, including an uncached 16 MHz Mega STE.
`PsgWaitsOneClockBeforeTheNextAlignedRamAccess` checks reads, writes and both
byte strobes, with ordinary RAM alignment after the PSG.

## Classic Shifter line groups

Tracked lines use the same video fetch batches as ordinary slots when the GLUE reports a quiet run. Words still
reach LOAD on their original clocks, including when a mode or palette write ends a run.

These are group phases (start word modulo four), not guarantees about either picture edge. A low-resolution pixel
is two output dots. The `DelaySlots` and `AdvanceSlot` rows above specify the timing.

| Choice | Evidence, limits and alternatives |
|---|---|
| **S1. Scope and fast path** | Track special reloads on ST, Mega ST and STacy color output at the modeled wake state. Keep ordinary low-resolution lines grouped when there is no carry; regular medium follows reloads. Native monochrome and GST MCU paths are unchanged. On the STE, {Closure} needs word 2 and MPPView needs word 0 despite the same early mode and fetch sequence; its early frequency write or carried state may distinguish them. Scope DE, LOAD, mode strobes and RGB on both families before extending the model. |
| **S2. Pipeline and S8. Mode write** | The rows above retain the seven-slot low-resolution fetch-to-RGB phase, with LOAD beginning eight clocks after fetch and counting at its end, one clock later (S20). A mode write acts four clocks after its bus-cycle start. These are not measured pin delays. Moving LOAD's count does not move the counter start or mode write, so Alien's measured 13/9/5/1-pixel shifts still hold. Spectrum 512 and More Or Less Zero constrain relative raster alignment. Capture palette and mode strobes, LOAD and RGB together to separate the offsets. |
| **S3. Four words and S4. Reload** | Keep the latest four words, shifting an older word out on another LOAD. Reload at the next 16-pixel boundary with at least four completed LOADs; the first four would misgroup {Closure}. [Alien 2b][alien-2b] and [Ijor #292507][reload] describe the registers and the boundary. LOAD endings at the boundary count before reload; a LOAD still in progress at the wrap does not. This does not model the race that may lose a LOAD entirely. Scope tagged words at a mode write and reload. |
| **S5. Pixel rates and S7. Routing** | Low/medium/high ordinarily count 1/2/4 pixels per board clock. Medium feeds planes 0/1 from 2/3; high chains all four and has no color picture. `$FF8260` mode 3 stops the pixel clock, as described by Cwik and what.if.game; using the high rate can reproduce sampled pulse phases but is not evidence that the hardware counts. The palette stays separate from the shift registers. Scope RGB and the first reload after mode-3 and high-to-low pulses with marked planes. |
| **S6. Idle counter and stopping** | Start at 4, as [Ijor #292573][idle] describes. A reload after the last LOAD stops the counter; a partial group can keep it running. Stopping at every DE fall erases observed carry. The left opening can stop it earlier (S19). Capture first LOAD/first RGB after blanking and the final reload. |
| **S10. Medium origin** | Medium starts four dots after low in this model, including undisturbed lines. The delay follows from the same boundary rule on every line. The precise wake-state offset is not measured; switch between pure low and medium lines on a board. |
| **S11. Palette latch** | The first two output dots of a slot can still use the old palette after repeated writes. Spectrum 512 constrains the palette phase; a mode change acts on subsequent output rather than reselecting already-shifted bits. Scope palette and mode strobes with RGB. |
| **S12. Carry and S13. Persistent mode changes** | Line and frame boundaries alone do not clear held words or phase. [Alien 2c/2d][alien-2c] and [Ijor #294554][frame-carry] describe cross-frame carry; reinitializing at VSYNC would erase it. The model's reset clears the LOAD count and stops the pixel counter outside display. None of 2,547 ordinary desktop switches, launch/returns and warm resets left a persistent shift. A 1 MiB floppy launch of what.if.game retains two words through its static introduction with or without the left-opening rules; this is not a verified hardware photo or a claim about the native ACSI launch. Trace a single pulse over VSYNC and RESET. |

### S9. First LOAD in high resolution

When counting starts with the first LOAD in high resolution, count and shift at one pixel per board clock while still
high until the first reload. This departs from [Ijor's chip reading][pixel-rate], in which high uses the 32 MHz pixel
clock. The exception is inferred from **MPPView mode 3 alone**. In [MPPView][mpp-view], the 416-pixel image starts
at the first word of each 230-byte display row; the author's [slides][mpp-slides] qualify palette positions by wake
state. The high pulse overlaps LOAD. At the `AdvanceSlot` timings already in use, full-rate counting misses the
first group. The low rate restores MPPView's body without any clock adjustment, but leaves a black strip without S19.

The rule is not limited to overscan. On 160-byte lines with high at clocks 60–68 (mode write takes effect at the
named slot), first reloads are always at clock 77, word 0. With LOAD counted at its ending edge but without S9,
they alternate between 84, word 1, and 66, the third word from the end of the preceding line. The slower shifts
can affect a few dots if a preceding mode-3 stop left pixels in the shift registers.

With LOAD counted at its ending edge, H1 (hold the counter in high) and H1b (start counting four clocks after
the modeled beginning of LOAD) pass the MPPView first-group test. Both still put `DAHLIA2.MPP`'s body three
low-resolution pixels to the right of its established position while leaving the palette timing unchanged. Moving
the body six dots left brings the shapes into line but leaves wrong colors where it met the palette writes.
That rejects both alternatives for this picture. The medium rate, three pixels per clock, full high, H1b at two
or three clocks, and H2 (start at count 12 on time) all fail the first-group test.
The one-pixel-per-clock rule keeps the group and its placement without changing when the counter starts.
Trace LOAD, the `$FF8260` strobe and RGB with returns at 8 and 12; photograph `DAHLIA2.MPP` on the same board.

TNT's *Death of the Left Border* is a counterexample to treating S9 as a general hardware rule. Its high
pulse from −4 to 12 starts from an empty Shifter like MPPView's, but TNT needs word 2 and MPPView needs word 0.
With the ending edge modeled, disabling S9 gives word 1 instead of the needed word 2. That changes the
picture but does not restore its colors and tiles. S9, H1 and H1b at four clocks also leave it wrong; neither
alternative preserves MPPView's palette placement. TNT warns that its left opening fails on some computers and
recommends a cold restart; MPPView's published ST support does not carry that warning for opening the border.
Keep S9 for now. Photographs of both programs from the **same power-up** would test whether that choice is right.

### S14. Stabilizers

[Alien 2d][alien-2d] and [Troed's slide 8][troed-slides] describe a 12-clock high stabilizer; Troed separately shows a
16-clock medium stabilizer at 440/456 in the slides (bus-cycle starts 436/452 here). ULM's repeated 230-byte
lines stay at word 0 because the word at the first medium wrap does not count until LOAD ends (S20).
Neither source claims a 16-clock high stabilizer as a general rule. Late pulses work through
normal counting and reload, not a forced word-zero phase (Dyno changes word phase with the same late pulse).
Alien describes four further clocks of high-resolution **shift-register rotation** after the return; he does not
say that the pixel counter stays at the high rate. Extending the modeled counter's high rate by four clocks was
tested and broke MPPView, SHFORSTV or several of the 440/452 programs. Forcing the count to complete on return
also broke {Closure}, what.if.game and Dyno. Some stabilizer-edge colors remain uncertain; scope the last reloads
and RGB on both edges.

| Line or program | Choice, remaining limit and check |
|---|---|
| **S15. 186 bytes** | Use [Alien 2c][alien-2c]'s usual steady left-opened case (S19). The rare four-line cycle reported for about one power-up in twenty is not modeled as a separate wake state. Scope tagged LOADs and RGB on several cold starts. |
| **S16. 204 bytes at 60 Hz** | The model cycles through three phases: first reload at 73/77/81 for words 0/1/2. [Alien 2c][alien-2c] reports an eight-pixel shift every second line. No program selects a correction, and the 50 Hz case is distinct. Leave this open and photograph a tagged 60 Hz field. |
| **S17. SHFORSTV** | Keep carry through the 186/186/186/184-byte warm-up and lose a word only on a left opening. This keeps the first visible group in phase without forcing a fresh frame; the stabilizer edge still needs a hardware photo and LOAD/RGB trace. |
| **S18. Bottom 18** | Its single 162-byte line can leave the following 160-byte picture four low-resolution pixels left. Do not lose that held word at an ordinary opening. Photograph a vertical reference edge over the transition; the exact hardware picture is unverified. |

### S19. One held word at the left opening

Drop one held word before the first LOAD of a classic line fetched from clock 4. If the count empties, stop the
counter so the first LOAD starts it again. This is a departure from [Ijor #292573][idle]: his chip reading clears
the LOAD count by reload or hardware reset, not at a border, and stops the pixel counter after a reload.
[Alien 2c][alien-2c] describes the lost word, but the stop is inferred from **SHFORSTV**. Dropping the word four
or eight clocks before LOAD passed the line tests; dropping it after LOAD failed SHFORSTV and the 186-byte case.
The chosen slot is four clocks before LOAD, not a measured pin edge. No additional
delay is needed. MPPView's left strip disappears, an independent check not used to select the rule. The word
loss alone does not repair MPPView's grouping. Dropping every held word makes unstabilized 230-byte lines steady instead of alternating; applying the rule
to every line breaks what.if.game and erases Bottom 18. Ignoring the first *new* LOAD, rather than a held word,
either fails SHFORSTV or shifts the group in the 440/452 programs. Scope DE, LOAD and RGB across the opening
and photograph the right and left edges of the affected pictures on a known wake state.

On unstabilized 230-byte lines, the first reload alternates between clocks 25 and 21: the picture moves four
low-resolution pixels on every second line, not the eight [Alien 2d][alien-2d] reports. That disagreement remains open.

### S20. Count the word at the end of LOAD

Count a word **one board clock after the modeled beginning of LOAD**, at the same clock that starts a waiting
pixel counter. [Cwik #293102][load-edge] says LOAD is one 8 MHz clock wide and that the ending edge matters.
This supports the one-clock width, not the location of our modeled start. **The LoSTE Screens** and **ULM's
16-clock medium stabilizer** pass at 0.75 and 1 clock and fail at 0.25 and 0.5. More than one misses the
fourth word of an ordinary group. At two clocks the LoSTE and ULM tests still pass, but the MPPView first-group,
what.if.game four-phase, and palette-write-then-resolution-change tests fail. The counter start, mode-write
phase, and ordinary fetch-to-RGB phase are unchanged.

LoSTE's 204/80/230/0-byte warm-up must leave the following 160-byte logo line at word 0. With ULM's medium
pulse on the 230-byte line, the first medium wrap sees three completed LOADs, not four. The later reload takes
the newest four and drops an older word, and the final reload ends the line without carry. The earlier LOAD
count took a word at the first wrap, then left three words after the last group and scrambled the ordinary logo.
Steady ULM lines are a choice for the modeled WS4 state, not a general hardware guarantee: [Flix][flix-stabilizer]
reports medium stabilizer failures on some STs, and [Simões #236607][simoes-stabilizer] found a failing sequence
on a banded WS2/DL3 that worked with the high-resolution stabilizer.

Clearing the count when leaving medium near the line end also fits the sampled captures, but would introduce a
mode-dependent clear without a reload or reset, contrary to Cwik's count rule; Alien describes forcing the count
to four instead, which fails both cases. Clearing at every line end breaks what.if.game and the alternating
54- and 230-byte lines, and erases Bottom 18's shift. Counting
mode writes two clocks earlier fixes LoSTE and ULM but misgroups {Closure} and several Dyno phases and moves
Alien's measured shifts two pixels. Scope LOAD and RGB on a known WS4 board for a 230-byte line with the
436/452 medium pulse: the decisive question is whether the reload at the first medium wrap happens.

[alien-2b]: https://alive.atari.org/alive11/oscan2b.php
[alien-2c]: https://alive.atari.org/alive11/oscan2c.php
[alien-2d]: https://alive.atari.org/alive11/oscan2d.php
[reload]: https://web.archive.org/web/20171017175544/http://atari-forum.com/viewtopic.php?f=16&t=29658#p292507
[idle]: https://web.archive.org/web/20171017175544/http://atari-forum.com/viewtopic.php?f=16&t=29658#p292573
[pixel-rate]: https://web.archive.org/web/20240504174306/https://www.atari-forum.com/viewtopic.php?t=29658&start=25#p293070
[load-edge]: https://web.archive.org/web/20240504174306/https://www.atari-forum.com/viewtopic.php?t=29658&start=25#p293102
[flix-stabilizer]: https://temlib.org/AtariForumWiki2018/index.php/Fullscreen_programming_on_the_Atari_ST
[simoes-stabilizer]: https://web.archive.org/web/20240506133308/https://www.atari-forum.com/viewtopic.php?t=24855&start=275#p236607
[frame-carry]: https://web.archive.org/web/20240504174306/https://www.atari-forum.com/viewtopic.php?t=29658&start=25#p294554
[troed-slides]: https://www.stniccc.com/html/down2015/sync.pptx
[mpp-view]: https://zerkman.sector1.fr/index.php?post/2012/10/08/Atari-ST-Multipalette-Picture-file-format
[mpp-slides]: https://zerkman.sector1.fr/public/mpp/mpp_sv16.pdf

## Open cases

- The Dark Side of the Spoon menu needs word 0 and gets it, with or without the LOAD correction. Its black
  frames are still open: those frames fetch 32,000 bytes without mode writes, so there is no evidence that the
  black frames come from the Shifter's grouping.

- HWS_FULL stayed at 200 fetched lines in one cold start of a 1 MB Mega STE,
  without an extra reset. The same setup also stayed closed on main
  (`a6dd32bd9`, sampled at 100–190 s); this is not a regression in the timing change.
- See the last column of the table for unresolved pin timing and phase questions.

Other sources: [Troed's ST STE Scanlines](https://temlib.org/AtariForumWiki2018/index.php/ST_STE_Scanlines),
[Mostek MK68901 Rev C](https://archive.org/details/United_Technologies_Mostek_MK68901_REV_C_Dec_1982),
[Motorola M68000 User's Manual](https://www.nxp.com/docs/en/reference-manual/MC68000UM.pdf),
Atari's *520STE Field Service Manual* (§2.5), and Atari's *ST MCU / GLUE COMBO*,
ST-4081 Rev A, October–November 1988 (`ST4081S.PDF`).
