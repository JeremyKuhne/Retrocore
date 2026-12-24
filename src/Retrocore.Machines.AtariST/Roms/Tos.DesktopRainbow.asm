; retrocore: style=strict
;; TOS 1.04: THE RAINBOW IN `DESKTOP INFO`
;;
;; While the dialog about the Desktop is shown on a color monitor, a rainbow runs through Atari's emblem. Timer B
;; interrupts at each of the emblem's lines and changes the palette's color 1, black. Tos.asm describes the system as a
;; whole.

;; Starts the rainbow, unless the monitor is a monochrome one. Timer C stops meanwhile, as its interrupt would come
;; between those of the lines.
;; Uses: d0
.proc StartRainbow
    cmpi.b #2,[sshiftmd].w
    bge Return
    moveq #0,d0
    move.l d0,[RainbowLines].w
    moveq #16,d0
    move.w d0,[RainbowStart].w
    move.w d0,[RainbowColor].w
    move.w [Palette + 2].w,[SavedColor].w
    move sr,-[a7]
    move #$2700,sr
    move.l [BlankVector].w,[SavedVerticalBlank].w
    move.l #PrepareRainbow,[BlankVector].w
    move.l [KeyboardVector].w,[SavedKeyboardVector].w
    move.l #LetTimerBIn,[KeyboardVector].w
    move.l [TimerBVector].w,[SavedTimerB].w
    move.l #ColorLine,[TimerBVector].w
    bclr #TIMER_C_BIT,[MfpEnableB].w
    move [a7]+,sr
    Return:
    rts
.endproc

;; Ends the rainbow, and gives the vectors, the color and timer C back.
;; Uses: d0, a0
.proc StopRainbow
    cmpi.b #2,[sshiftmd].w
    bge Return
    move sr,-[a7]
    move #$2700,sr
    bclr #TIMER_B_BIT,[MfpEnableA].w
    bclr #TIMER_B_BIT,[MfpMaskA].w
    bset #TIMER_C_BIT,[MfpEnableB].w
    move.l [SavedVerticalBlank].w,[BlankVector].w
    move.l [SavedKeyboardVector].w,[KeyboardVector].w
    move.l [SavedTimerB].w,[TimerBVector].w
    move [a7]+,sr
    move.w [SavedColor].w,[Palette + 2].w

    ; The memory it has used is cleared, and <RainbowStart> a second time.
    lea [SavedVerticalBlank].w,a0
    moveq #5,d0
    Next:
    clr.l [a0]+
    dbf d0,Next
    clr.w [RainbowStart].w
    Return:
    rts
.endproc

;; The keyboard's and the MIDI's interrupt while the rainbow runs: goes on with the routine from before, but lets the
;; MFP interrupt it.
.proc LetTimerBIn
    move #$2500,sr
    move.l [SavedKeyboardVector].w,-[a7]
    rts
.endproc

;; The vertical blanking's interrupt while the rainbow runs: has timer B interrupt at the emblem's first line, and goes
;; on with the routine from before. As timer C is stopped, it calls that timer's routine three times itself, which keeps
;; the clock going.
.proc PrepareRainbow
    move.l d0,-[a7]
    move sr,-[a7]
    move #$2600,sr
    moveq #2,d0

    ; What an interrupt puts on the stack: the return address and the status.
    MakeTick:
    .if TOS_VERSION >= $106
    tst.w [longframe].w
    beq.w HasFrame
    move.w #0,-[a7]
    HasFrame:
    .endif
    pea [NextTick,pc]
    move sr,-[a7]
    move.l [TimerCVector].w,-[a7]
    rts
    NextTick:
    dbf d0,MakeTick
    move [a7]+,sr
    moveq #78,d0
    bsr SetTimerB
    move.l [a7]+,d0
    move.l [SavedVerticalBlank].w,-[a7]
    rts
.endproc

;; Has timer B interrupt after some lines of the picture, and from then on each time after as many.
;; In: d0 = the number of lines, a byte
.proc SetTimerB
    clr.b [TimerBControl].w

    ; It writes the count until it reads it back.
    RepeatTestIt:
    move.b d0,[TimerBData].w
    cmp.b [TimerBData].w,d0
    bne RepeatTestIt
    move.b #COUNT_LINES,[TimerBControl].w
    bset #TIMER_B_BIT,[MfpEnableA].w
    bset #TIMER_B_BIT,[MfpMaskA].w
    rts
.endproc

;; Timer B's interrupt while the rainbow runs: gives a line its color. Of its 36 interrupts the first 23 give colors of
;; the rainbow, the next 10 grays, and 2 more the end of the table's rainbow. The last one gives back the color from
;; before.
.proc ColorLine
    move.l d0,-[a7]
    move.w [RainbowColor].w,d0
    move.w [RainbowColors,pc,d0.w],[Palette + 2].w
    tst.w [RainbowLines].w
    bne TestGrays

    ; The first line. After each fifth picture the rainbow moves on by a color.
    move.w #36,[RainbowLines].w
    subq.w #1,[RainbowDelay].w
    bge StartLines
    move.w #4,[RainbowDelay].w
    subq.w #2,[RainbowStart].w
    bpl StartLines
    move.w #GRAY_COLORS - 2,[RainbowStart].w
    StartLines:
    move.w [RainbowStart].w,[RainbowColor].w
    moveq #1,d0
    bsr SetTimerB

    ; The grays, from the line after this one on.
    TestGrays:
    cmpi.w #14,[RainbowLines].w
    bne StepRainbowColor
    move.w #RAINBOW_BYTES,[RainbowColor].w
    StepRainbowColor:
    subq.w #2,[RainbowColor].w
    bpl StepRainbowLines
    move.w #GRAY_COLORS - 2,[RainbowColor].w
    StepRainbowLines:
    subq.w #1,[RainbowLines].w
    bne Answer

    ; After the last line the timer rests until the next picture.
    bclr #TIMER_B_BIT,[MfpEnableA].w
    move.w [SavedColor].w,[Palette + 2].w
    Answer:
    bclr #TIMER_B_BIT,[MfpInServiceA].w
    move.l [a7]+,d0
    rte
.endproc

;; The colors, from the last to the first: 48 that go through the rainbow, and 10 grays.
RainbowColors:
    .dbyt $0701, $0702, $0703, $0704, $0705, $0706, $0707, $0717
    .dbyt $0707, $0607, $0507, $0407, $0307, $0207, $0107, $0007
    .dbyt $0017, $0027, $0037, $0047, $0057, $0067, $0077, $0177
    .dbyt $0077, $0076, $0075, $0074, $0073, $0072, $0071, $0070
    .dbyt $0170, $0270, $0370, $0470, $0570, $0670, $0770, $0771
    .dbyt $0770, $0760, $0750, $0740, $0730, $0720, $0710, $0700
    .dbyt $0222, $0223, $0233, $0333, $0334, $0344, $0444, $0445
    .dbyt $0455, $0555
