; retrocore: style=strict
;; Macintosh SE ROM: the bell ($4029EC-$402AB5)
;;
;; The sound of the startup and of <SysBeep>. It is made as in the ROM of the Macintosh Plus.

;; Sounds the bell: a square wave that each frame smooths, so that it softens as it fades.
;; In: d3 = how many frames, a word
;; Keeps: d6-d7, a2-a3, a6-a7
.proc SoundBell
    lea [ViaBase],a5
    lea [TopSound],a0
    movea.l a0,a4

    ; Starts at a frame's start: by the ticks, or while interrupts are off by the VIA's flag.
    move sr,d5
    andi.w #INTERRUPT_MASK,d5
    bne NoInterrupts
    move.l [Ticks].w,d0
    WaitTick:
    cmp.l [Ticks].w,d0
    beq WaitTick
    bra FrameStarted
    NoInterrupts:
    moveq #-1,d0
    WaitBlanking:
    btst #VERTICAL_BLANKING_BIT,[Via::INTERRUPT_FLAGS,a5]
    dbne d0,WaitBlanking
    move.b #1 << VERTICAL_BLANKING_BIT,[Via::INTERRUPT_FLAGS,a5]

    ; Then waits about 4 milliseconds.
    FrameStarted:
    move.w #$0D00,d0
    Delay:
    dbf d0,Delay

    ; Fills the buffer with the wave: five times four levels of 19 samples, which is ten samples more than it has.
    moveq #5 - 1,d0
    NextWave:
    move.l #$C006FA40,d1
    NextLevel:
    moveq #19,d2
    NextSample:
    move.b d1,[a0]
    addq.w #2,a0
    subq.w #1,d2
    bne NextSample
    lsr.l #8,d1
    bne NextLevel
    dbf d0,NextWave
    bclr #PortB::SOUND_OFF_BIT,[a5]
    addq.w #1,d3
    bra WaitFrame

    ; The first samples become the means of those from 73 on, each a quarter of a sample, twice the next and the one
    ; after. The rest of the buffer repeats the last of them.
    SmoothFrame:
    movea.l a4,a0
    lea [2 * 73,a0],a1
    moveq #SMOOTHED_SAMPLES - 1,d0
    NextMean:
    move.b [a1],d2
    addq.w #4,a1
    move.b [a1],d1
    add.w d1,d2
    subq.w #2,a1
    move.b [a1],d1
    add.w d1,d2
    add.w d1,d2
    addq.w #3,d2
    asr.w #2,d2
    move.b d2,[a0]
    addq.w #2,a0
    dbf d0,NextMean
    move.w #SOUND_WORDS - SMOOTHED_SAMPLES - 1,d0
    Repeat:
    move.b [-2 * REPEATED_SAMPLES,a0],[a0]
    addq.w #2,a0
    dbf d0,Repeat
    WaitFrame:
    moveq #-1,d0
    tst.w d5
    bne WaitNextBlanking
    move.l [Ticks].w,d0
    WaitNextTick:
    cmp.l [Ticks].w,d0
    beq WaitNextTick
    bra CountFrame
    WaitNextBlanking:
    btst #VERTICAL_BLANKING_BIT,[Via::INTERRUPT_FLAGS,a5]
    dbne d0,WaitNextBlanking
    move.b #1 << VERTICAL_BLANKING_BIT,[Via::INTERRUPT_FLAGS,a5]
    CountFrame:
    dbf d3,SmoothFrame

    ; Leaves the buffer silent, with every sample in the middle.
    movea.l a4,a0
    moveq #$80 - $100,d0
    move.w #SOUND_WORDS - 1,d1
    Silence:
    move.b d0,[a0]
    addq.w #2,a0
    dbf d1,Silence
    rts

    ; An instruction that is left from the ROM of the Macintosh Plus, where A6 has the return address.
    jmp [a6]
.endproc
