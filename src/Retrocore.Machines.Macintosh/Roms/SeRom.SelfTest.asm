; retrocore: style=strict
;; Macintosh SE ROM: the startup's wait, the sad Macintosh and the exceptions' vectors ($400FE2-$4012C5)
;;
;; What <DoInternalWait> does, how a failure at the startup is shown, the icons that the startup draws without
;; QuickDraw, and the exceptions' vectors. As the failure's and the icons' routines run before memory can be relied on,
;; they take where to return to in A6.

;; Where the extended settings have the startup's wait for a SCSI disk: a byte.
WAIT_SETTING = 1

;; Of the wait's setting, how many seconds: 0 stands for <USUAL_SCSI_WAIT>.
WAIT_SECONDS_MASK = $1F

;; Of the wait's flags, whether the startup waits now. Nothing in the ROM looks at it.
NOW_WAITING_BIT = 6

;; Where <ShowFailure> takes the screen to be: with any less than 4 MB of memory, the same memory answers here too.
FAILURE_SCREEN = $400000 - SCREEN_FROM_TOP

;; Where <ShowFailure> keeps the registers, under the sound buffer.
FAILURE_REGISTERS = $400000 - $0380

;; The bits of <Debugger>'s high byte.
.enum DebuggerFlag
    ;; Set at the startup in the Macintosh Plus, with the ROM's own debugger. This ROM neither sets it nor looks at it.
    ROM_DEBUGGER_BIT = 5
    ;; Has every system error go to the debugger, and not only the interrupts that the ROM doesn't expect.
    ALL_ERRORS_BIT = 6
    ;; Set while a system error is shown, for an exception then not to change the registers that were kept.
    SHOWING_BIT = 7
.endenum

;; The exceptions of the 68000's that have a handler each: vectors 2 to 11.
OWN_EXCEPTIONS = 10

;; The vectors after those that share the next handler, 12 to 24.
SHARED_EXCEPTIONS = 13

;; The interrupts' levels.
INTERRUPT_LEVELS = 7

;; The vectors of the TRAP instruction and the 16 after them.
TRAP_EXCEPTIONS = 32

;; Gets how many seconds the startup waits for a SCSI disk: <WaitCode::GET_SECONDS>.
;; Out: d0 = the seconds, 0 for the usual, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc GetWaitSeconds
    jsr [ReadWaitSetting,pc]
    andi.b #WAIT_SECONDS_MASK,d0
    rts
.endproc

;; Sets how many seconds the startup waits for a SCSI disk, at most 31: <WaitCode::SET_SECONDS>.
;; In: d0 = the seconds, a byte
;; Out: d0-d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc SetWaitSeconds
    move.b d0,-[a7]
    jsr [ReadWaitSetting,pc]
    move.b [a7]+,d1
    cmpi.b #WAIT_SECONDS_MASK,d1
    bls Limited
    move.b #WAIT_SECONDS_MASK,d1
    Limited:
    andi.b #~WAIT_SECONDS_MASK & $FF,d0
    or.b d1,d0
    jmp [WriteWaitSetting,pc]
.endproc

;; Gets the wait's flags: <WaitCode::GET_FLAGS>.
;; Out: d0 = the flags, with <SKIP_WAIT_BIT> and <NOW_WAITING_BIT>, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc GetWaitFlags
    jsr [ReadWaitSetting,pc]
    andi.b #~WAIT_SECONDS_MASK & $FF,d0
    rts
.endproc

;; Sets the wait's flags: <WaitCode::SET_FLAGS>.
;; In: d0 = the flags, a byte
;; Out: d0-d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc SetWaitFlags
    move.b d0,-[a7]
    jsr [ReadWaitSetting,pc]
    move.b [a7]+,d1
    andi.b #~WAIT_SECONDS_MASK & $FF,d1
    andi.b #$1F,d0
    or.b d1,d0
    jmp [WriteWaitSetting,pc]
.endproc

;; Has the next startup leave the wait out: <WaitCode::SET_SKIP>.
;; Out: d0-d1, a0-a1 = changed
.proc SetSkipWait
    movea.w #WaitCode::GET_FLAGS,a0
    Trap InternalWait
    bset #SKIP_WAIT_BIT,d0
    movea.w #WaitCode::SET_FLAGS,a0
    Trap InternalWait
    rts
.endproc

;; Has the next startup wait: <WaitCode::CLEAR_SKIP>.
;; Out: d0-d1, a0-a1 = changed
.proc ClearSkipWait
    movea.w #WaitCode::GET_FLAGS,a0
    Trap InternalWait
    bclr #SKIP_WAIT_BIT,d0
    movea.w #WaitCode::SET_FLAGS,a0
    Trap InternalWait
    rts
.endproc

;; Notes that the startup waits: <WaitCode::SET_WAITING>.
;; Out: d0-d1, a0-a1 = changed
.proc SetWaiting
    movea.w #WaitCode::GET_FLAGS,a0
    Trap InternalWait
    bset #NOW_WAITING_BIT,d0
    movea.w #WaitCode::SET_FLAGS,a0
    Trap InternalWait
    rts
.endproc

;; Notes that the wait is over: <WaitCode::CLEAR_WAITING>.
;; Out: d0-d1, a0-a1 = changed
.proc ClearWaiting
    movea.w #WaitCode::GET_FLAGS,a0
    Trap InternalWait
    bclr #NOW_WAITING_BIT,d0
    movea.w #WaitCode::SET_FLAGS,a0
    Trap InternalWait
    rts
.endproc

;; Reads the setting that has the wait's seconds and flags.
;; Out: d0 = the setting, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc ReadWaitSetting
    clr.b -[a7]
    movea.l a7,a0
    move.l #1 << 16 | WAIT_SETTING,d0
    Trap ReadMoreSettings
    moveq #0,d0
    move.b [a7]+,d0
    rts
.endproc

;; Writes the setting that has the wait's seconds and flags.
;; In: d0 = the setting, a byte
;; Out: d0 = the setting in its low byte, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc WriteWaitSetting
    move.b d0,-[a7]
    movea.l a7,a0
    move.l #1 << 16 | WAIT_SETTING,d0
    Trap WriteMoreSettings
    move.b [a7]+,d0
    rts
.endproc

;; Shows the sad Macintosh and two lines of eight digits, and goes on into the testers' monitor. The code outside of the
;; ROM finds this through <FailureEntry>.
;; In: d7 = the first line, d6 = the second
.proc ShowFailure
    movem.l d0-d7/a0-a7,[FAILURE_REGISTERS].l

    ; Turns the disk drives off, and makes the screen black. It finds the middle of the screen from its size.
    tst.b [IwmBase + Iwm::MOTOR_OFF].l
    lea [FAILURE_SCREEN].l,a2
    move.w #SCREEN_HEIGHT,d0
    move.w #SCREEN_ROW_BYTES * 8,d1
    move.w #SCREEN_ROW_BYTES,d2
    move.l #SCREEN_HEIGHT * SCREEN_ROW_BYTES,d3
    movea.l a2,a3
    lsr.w #1,d0
    mulu d2,d0
    adda.l d0,a3
    lsr.w #4,d1
    adda.w d1,a3
    moveq #-1,d0
    lsr.l #2,d3
    NextBlack:
    move.l d0,[a2]+
    subq.l #1,d3
    bhi NextBlack

    ; D7 goes 24 lines under the middle, and D6 12 lines under that.
    movea.l a3,a2
    move.l d2,d0
    mulu #24,d0
    adda.l d0,a2
    subq.w #4,a2
    move.l d7,d0
    moveq #8 - 1,d4
    lea [FirstLineDrawn,pc],a6
    jmp [DrawDigits,pc]
    FirstLineDrawn:
    movea.l a3,a2
    move.l d2,d0
    mulu #36,d0
    adda.l d0,a2
    subq.w #4,a2
    move.l d6,d0
    moveq #8 - 1,d4
    lea [SecondLineDrawn,pc],a6
    jmp [DrawDigits,pc]
    SecondLineDrawn:
    lea [FaceDrawn,pc],a6
    jmp [DrawSadMac,pc]
    FaceDrawn:
    jmp [TestMonitor,pc]
.endproc

;; Draws digits, 8 pixels wide.
;; In: d0 = the digits, the first one highest, d2 = how far apart the screen's lines are, d4 = how many digits less
;;   one, a2 = where on the screen, a6 = where to return to
;; Out: d0 = turned, with the first digit that wasn't drawn highest, d1, d3, d5, a1 = changed, d4 = -1, a word, a2 = the
;;   address after the last digit
;; Keeps: d2, d6-d7, a0, a3-a7
.proc DrawDigits
    ; A digit's three bytes are its six lines, four pixels each, which go in the middle of a black byte.
    NextDigit:
    rol.l #4,d0
    move.w d0,d5
    andi.w #$000F,d5
    mulu #3,d5
    lea [HexDigits,pc,d5.w],a1
    moveq #%11000011 - $100,d1
    moveq #6 / 2 - 1,d3
    NextLines:
    move.b [a1],d5
    lsr.w #2,d5
    or.w d1,d5
    move.b d5,[a2]
    adda.w d2,a2
    move.b [a1]+,d5
    lsl.w #2,d5
    or.w d1,d5
    move.b d5,[a2]
    adda.w d2,a2
    dbf d3,NextLines
    move.w d2,d1
    mulu #6,d1
    suba.l d1,a2
    addq.w #1,a2
    dbf d4,NextDigit
    jmp [a6]
.endproc

HexDigits:
    .byte $96, $42, $69, $B3, $BB, $B1, $96, $ED, $B0, $0E, $9E, $69, $66, $60, $EE, $07
    .byte $1E, $69, $87, $16, $69, $0E, $DD, $BB, $96, $96, $69, $96, $68, $E1, $96, $60
    .byte $66, $16, $16, $61, $87, $77, $78, $16, $66, $61, $07, $17, $70, $07, $17, $77

;; Draws the happy Macintosh.
;; In: a6 = where to return to
;; Out: d2-d5, a0-a2, a4-a6 = changed
;; Keeps: d0-d1, d6-d7, a3, a7
.proc DrawHappyMac
    lea [HappyFace,pc],a0
    bra DrawMac
.endproc

;; Draws the sad Macintosh, as <DrawHappyMac> does the happy one.
.proc DrawSadMac
    lea [SadFace,pc],a0
.endproc

;; Draws the Macintosh with a face.
;; In: a0 = the face, a6 = where to return to
.proc DrawMac
    movea.l a6,a5
    lea [MacIcon,pc],a4
    move.l a0,d5
    movea.l #FAILURE_SCREEN + ICON_LINE * SCREEN_ROW_BYTES + ICON_COLUMN,a2
    lea [IconDrawn,pc],a6
    jmp [DrawIcon,pc]
    IconDrawn:
    movea.l #FAILURE_SCREEN + (ICON_LINE + 6) * SCREEN_ROW_BYTES + ICON_COLUMN + 1,a2
    movea.l d5,a4
    moveq #10 - 1,d2
    lea [MacDrawn,pc],a6
    jmp [DrawFace,pc]
    MacDrawn:
    jmp [a5]
.endproc

;; Draws a face or a mark, 16 pixels wide.
;; In: a4 = the lines, 2 bytes each, a2 = where on the screen, d2 = how many lines less one, a6 = where to return to
;; Keeps: d0-d1, d3-d7, a0-a1, a3, a5-a7
.proc DrawFace
    move.b [a4]+,[a2]+
    move.b [a4]+,[a2]+
    adda.w #SCREEN_ROW_BYTES,a2
    subq.w #2,a2
    dbf d2,DrawFace
    jmp [a6]
.endproc

;; Draws a packed icon, 32 lines of 32 pixels: a trap calls it too, $A9CA. Every eight bytes have a byte before them,
;; whose bits, the lowest first, say which are zero and left out. Each line after the first is then the exclusive or of
;; itself and the line above.
;; In: a4 = the packed icon, a2 = where on the screen, a6 = where to return to
;; Out: a4 = the address after the packed icon
;; Keeps: d0, d1, d5-d7, a3, a5-a7
.proc DrawIcon
    moveq #32 / 2 - 1,d3
    movea.l a2,a0
    moveq #4 - 1,d2

    ; Bit 8 tells when the eight are done.
    NextLines:
    move.w #$0100,d4
    move.b [a4]+,d4
    NextByte:
    lsr.w #1,d4
    beq Unpacked
    bcc Copy
    clr.b [a2]+
    bra Stored
    Copy:
    move.b [a4]+,[a2]+
    Stored:
    dbf d2,NextByte
    adda.w #SCREEN_ROW_BYTES,a2
    subq.w #4,a2
    moveq #4 - 1,d2
    bra NextByte

    ; The bits' end is at a line's end, where the count and the address are as at the start.
    Unpacked:
    dbf d3,NextLines
    movea.l a0,a1
    moveq #32 - 2,d3
    NextLine:
    adda.w #SCREEN_ROW_BYTES,a1
    move.l [a0],d4
    eor.l d4,[a1]
    movea.l a1,a0
    dbf d3,NextLine
    jmp [a6]
.endproc

;; The Macintosh without a face, packed as <DrawIcon> takes it.
MacIcon:
    .byte $00, $57, $FF, $FF, $D5, $FF, $FF, $FF, $FF, $06, $F8, $3F, $E1, $FF, $FF, $0F
    .byte $60, $E3, $FF, $FF, $8F, $E0, $0F, $66, $E0, $0F, $E0, $0F, $66, $E0, $0F, $E0
    .byte $0F, $66, $E0, $0F, $E0, $0F, $66, $E0, $0F, $E0, $0F, $66, $E0, $0F, $E0, $0F
    .byte $06, $E0, $0F, $E3, $FF, $FF, $8F, $60, $E1, $FF, $FF, $0F, $E0, $0F, $66, $E0
    .byte $0F, $E0, $0F, $22, $E3, $3F, $0F, $E3, $3F, $0F, $66, $E0, $0F, $E0, $0F, $06
    .byte $E0, $0F, $FF, $FF, $FF, $FF, $60, $F7, $FF, $FF, $DF, $F0, $1F, $06, $F0, $1F
    .byte $F7, $FF, $FF, $DF

;; The happy Macintosh's face, 10 lines of 16 pixels.
HappyFace:
    .byte %00000000, %00000000
    .byte %00010001, %00010000
    .byte %00010001, %00010000
    .byte %00000001, %00000000
    .byte %00000001, %00000000
    .byte %00000011, %00000000
    .byte %00000000, %00000000
    .byte %00001000, %01000000
    .byte %00000111, %10000000
    .byte %00000000, %00000000

;; The sad Macintosh's face, 10 lines of 16 pixels.
SadFace:
    .byte %00101000, %00101000
    .byte %00010000, %00010000
    .byte %00101000, %00101000
    .byte %00000000, %00000000
    .byte %00000100, %10000000
    .byte %00000011, %00000000
    .byte %00000000, %00000000
    .byte %00001111, %11000000
    .byte %00010000, %00110000
    .byte %00000000, %00001000

;; Points the 68000's vectors at the system error handler, and clears <Debugger> and the registers that an error saves.
;; In: a6 = where to return to
;; Keeps: d1-d7, a3-a7
.proc SetErrorVectors
    ; From the bus error's vector on, address 8.
    suba.l a0,a0
    addq.l #8,a0
    lea [Exceptions,pc],a1
    moveq #OWN_EXCEPTIONS - 1,d0
    NextOwn:
    move.l a1,[a0]+
    addq.l #2,a1
    dbf d0,NextOwn
    moveq #SHARED_EXCEPTIONS - 1,d0
    NextShared:
    move.l a1,[a0]+
    dbf d0,NextShared
    lea [UnexpectedInterrupt,pc],a2
    moveq #INTERRUPT_LEVELS - 1,d0
    NextLevel:
    move.l a2,[a0]+
    dbf d0,NextLevel
    moveq #TRAP_EXCEPTIONS - 1,d0
    NextTrap:
    move.l a1,[a0]+
    dbf d0,NextTrap

    ; Clears the registers that an error saves.
    lea [ErrorRegisters],a0
    moveq #32 - 1,d0
    Clear:
    clr.l [a0]+
    dbf d0,Clear
    clr.l [Debugger].w
    jmp [a6]
.endproc
