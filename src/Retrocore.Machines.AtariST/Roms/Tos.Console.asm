; retrocore: style=strict
;; TOS: GEMDOS'S CHARACTER DEVICES
;;
;; GEMDOS's calls for the keyboard, the screen, the serial port and the printer, through a program's standard handles,
;; and the characters typed ahead. A handle here is a negative number, which with <CHARACTER_DEVICES> makes the BIOS's
;; number of a device. GEMDOS is compiled C: the arguments are on the stack, D0 has the answer, and a routine keeps the
;; registers from D3 and A3 on. Tos.asm describes the system as a whole.

;; Whether a device has something to read, typed ahead or not.
;; Out: d0 = -1 when it has, or else 0
.proc HasInput
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        DEVICE = 8
    .endenum
    link a6,#Frame::LOCALS
    movea.w [Frame::DEVICE,a6],a0
    movea.l #TypedCounts,a1
    tst.b [0,a0,a1.l]
    beq AskBios
    moveq #-1,d0
    bra Return
    AskBios:
    tst.w [Frame::DEVICE,a6]
    beq IsPrinter
    move.w [Frame::DEVICE,a6],[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    bra Return
    IsPrinter:
    clr.l d0
    Return:
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cconis`: whether the standard input has a character.
;; Out: d0 = -1 when it has, or else 0
.proc HasStandardInput
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.b [BasePage::HANDLES,a0],d0
    ext.w d0
    move.w d0,[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    bsr HasInput
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cconos`: whether the standard output can take a character.
;; Out: d0 = -1 when it can, or else 0
.proc CanWriteOutput
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.b [BasePage::OUTPUT_HANDLE,a0],d0
    ext.w d0
    move.w d0,[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    move.w #BIOS_OUTPUT_STATUS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cprnos`: whether the printer can take a character.
;; Out: d0 = -1 when it can, or else 0
.proc CanPrint
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.b [BasePage::PRINTER_HANDLE,a0],d0
    ext.w d0
    move.w d0,[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    move.w #BIOS_OUTPUT_STATUS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cauxis`: whether the serial port has a character.
;; Out: d0 = -1 when it has, or else 0
.proc HasSerialInput
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.b [BasePage::SERIAL_HANDLE,a0],d0
    ext.w d0
    move.w d0,[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    bsr.w HasInput
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cauxos`: whether the serial port can take a character.
;; Out: d0 = -1 when it can, or else 0
.proc CanWriteSerial
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.b [BasePage::SERIAL_HANDLE,a0],d0
    ext.w d0
    move.w d0,[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    move.w #BIOS_OUTPUT_STATUS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    unlk a6
    rts
.endproc

;; Takes what has come from a device, at most <KEYS_AT_ONCE> characters up to TOS 1.04, and acts on the control
;; characters: Control-C ends the program, Control-S holds the output until Control-Q, and Control-X forgets what was
;; typed ahead. The first three keys aren't kept for the program; Control-X itself is, and so are all others. More
;; characters are taken while the output is held. The printer has no input. Up to TOS 1.04 it is never
;; asked, so a program that waits for it waits for ever; later it is asked only when a program waits.
.proc WatchKeys
    .enum Frame
        LOCALS = -2
        KEYS = -2
        DEVICE = 8
        WAITS = $A
    .endenum
    ; D3: the character. D4: whether it is held. D5: the key. D6: whether to wait. D7: the device.
    link a6,#Frame::LOCALS
    movem.l d2-d7,-[a7]
    move.w [Frame::DEVICE,a6],d7
    move.w [Frame::WAITS,a6],d6
    clr.w d4

    .if TOS_VERSION >= $106
    bra.w TestWait
    .else
    ; A program that waits for a key stays here until one is kept.
    NextWait:
    clr.w [Frame::KEYS,a6]
    bra.w CountTurn
    .endif
    NextKey:
    move.w d7,[a7]
    move.w #BIOS_INPUT,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    move.l d0,d5
    move.l d5,d0
    and.l #$FF,d0
    move.w d0,d3
    cmp.w #CONTROL_C,d3
    bne TestHold
    move.w d7,[a7]
    bsr.w ForgetKeys
    move.w #INTERRUPTED,[a7]
    jsr [Terminate]
    TestHold:
    cmp.w #CONTROL_S,d3
    bne TestGo
    moveq #1,d4
    bra TestHeld
    TestGo:
    cmp.w #CONTROL_Q,d3
    bne TestForget
    clr.w d4
    bra TestHeld
    TestForget:
    cmp.w #CONTROL_X,d3
    bne KeepKey
    move.w d7,[a7]
    bsr ForgetKeys
    move.l d5,[a7]
    move.w d7,-[a7]
    bsr.w KeepTyped
    addq.l #2,a7
    bra TestHeld
    KeepKey:
    move.l d5,[a7]
    move.w d7,-[a7]
    bsr.w KeepTyped
    addq.l #2,a7
    TestHeld:
    tst.w d4
    bne NextKey

    .if TOS_VERSION >= $106
    ; A program that waits for a key stays here until one is kept.
    TestWait:
    tst.w d6
    beq TestNext
    movea.w d7,a0
    adda.l #TypedCounts,a0
    tst.b [a0]
    beq NextKey

    ; The next character, if there is one.
    TestNext:
    tst.w d7
    beq Return
    move.w d7,[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    tst.l d0
    bne.w NextKey
    .else
    ; The next character, if there is one.
    CountTurn:
    cmpi.w #KEYS_AT_ONCE,[Frame::KEYS,a6]
    move sr,d0
    addq.w #1,[Frame::KEYS,a6]
    move d0,ccr
    bge TestWait
    tst.w d7
    beq TestWait
    move.w d7,[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    tst.l d0
    bne.w NextKey
    TestWait:
    tst.w d6
    beq Return
    movea.w d7,a0
    adda.l #TypedCounts,a0
    tst.b [a0]
    beq.w NextWait
    .endif
    Return:
    tst.l [a7]+
    movem.l [a7]+,d3-d7
    unlk a6
    rts
.endproc

;; Forgets the characters typed ahead at a device.
.proc ForgetKeys
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        DEVICE = 8
    .endenum
    link a6,#Frame::LOCALS
    movea.l #TypedCounts,a0
    movea.w [Frame::DEVICE,a6],a1
    adda.l a1,a0
    clr.b [a0]
    move.w [Frame::DEVICE,a6],d0
    muls #TYPED_BYTES,d0
    add.l #TypedKeys,d0
    movea.w [Frame::DEVICE,a6],a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedEnds,a1
    move.l d0,[a1]
    movea.w [Frame::DEVICE,a6],a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedStarts,a1
    move.l d0,[a1]
    unlk a6
    rts
.endproc

;; Keeps a character that was typed ahead, or rings the bell when there is no more room.
.proc KeepTyped
    .enum Frame
        DEVICE = 8
        KEY = $A
    .endenum
    ; D6: the index. D7: the device.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::DEVICE,a6],d7
    move.w d7,d6
    movea.w d6,a0
    adda.l #TypedCounts,a0
    cmpi.b #TYPED_LONGS,[a0]
    bge.w IsFull
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #TypedEnds,a1
    movea.l [0,a0,a1.l],a0
    move.l [Frame::KEY,a6],[a0]
    movea.w d6,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedEnds,a1
    addq.l #4,[a1]
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #TypedEnds,a1
    move.l [0,a0,a1.l],d0
    move.w d6,d1
    muls #TYPED_BYTES,d1
    add.l #TypedKeys,d1
    add.l #TYPED_BYTES,d1
    cmp.l d1,d0
    bne CountKey
    move.w d6,d0
    muls #TYPED_BYTES,d0
    add.l #TypedKeys,d0
    movea.w d6,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedEnds,a1
    move.l d0,[a1]
    CountKey:
    movea.l #TypedCounts,a0
    move.b [0,a0,d6.w],d0
    ext.w d0
    movea.w d6,a1
    adda.l #TypedCounts,a1
    addq.b #1,[a1]
    bra Return

    ; No room.
    IsFull:
    move.w #BELL,[a7]
    move.w d6,-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    jsr [CallBios]
    addq.l #4,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; Writes a character to a device, and keeps track of the cursor's column.
.proc WriteCharacter
    .enum Frame
        DEVICE = 8
        CHARACTER = $A
    .endenum
    ; D6: the character. D7: the device.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::DEVICE,a6],d7
    move.w [Frame::CHARACTER,a6],d6
    clr.w [a7]
    move.w d7,-[a7]
    bsr.w WatchKeys
    addq.l #2,a7
    move.w d6,[a7]
    move.w d7,-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    jsr [CallBios]
    addq.l #4,a7
    cmp.w #' ',d6
    blt TestReturn
    movea.w d7,a0
    adda.l a0,a0
    movea.l #Columns,a1
    move.w [0,a0,a1.l],d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #Columns,a1
    addq.w #1,[a1]
    bra Return
    TestReturn:
    cmp.w #RETURN,d6
    bne TestBackspace
    movea.w d7,a0
    adda.l a0,a0
    adda.l #Columns,a0
    clr.w [a0]
    bra Return
    TestBackspace:
    cmp.w #BACKSPACE,d6
    bne Return
    movea.w d7,a0
    adda.l a0,a0
    movea.l #Columns,a1
    move.w [0,a0,a1.l],d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #Columns,a1
    subq.w #1,[a1]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cconout`: writes a character to the standard output.
.proc WriteOutput
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        CHARACTER = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::CHARACTER,a6],[a7]
    andi.w #$FF,[a7]
    movea.l [CurrentProgram],a0
    move.b [BasePage::OUTPUT_HANDLE,a0],d0
    ext.w d0
    move.w d0,-[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    bsr WriteExpanded
    addq.l #2,a7
    unlk a6
    rts
.endproc

;; Writes a character to a device, and a tabulator as the blanks up to the next column that divides by eight.
.proc WriteExpanded
    .enum Frame
        DEVICE = 8
        CHARACTER = $A
    .endenum
    ; D6: the character. D7: the device.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::DEVICE,a6],d7
    move.w [Frame::CHARACTER,a6],d6
    and.w #$FF,d6
    cmp.w #TAB,d6
    bne IsNoTab
    NextBlank:
    move.w #' ',[a7]
    move.w d7,-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    movea.w d7,a0
    adda.l a0,a0
    movea.l #Columns,a1
    move.w [0,a0,a1.l],d0
    and.w #7,d0
    bne NextBlank
    bra Return
    IsNoTab:
    move.w d6,[a7]
    move.w d7,-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; Writes a character that was typed: a control character as `^` and a letter.
.proc EchoCharacter
    .enum Frame
        DEVICE = 8
        CHARACTER = $A
    .endenum
    ; D6: the character. D7: the device.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::DEVICE,a6],d7
    move.w [Frame::CHARACTER,a6],d6
    and.w #$FF,d6
    cmp.w #TAB,d6
    bne TestControl
    move.w d6,[a7]
    move.w d7,-[a7]
    bsr WriteExpanded
    addq.l #2,a7
    bra Return
    TestControl:
    cmp.w #' ',d6
    bge Write
    move.w #'^',[a7]
    move.w d7,-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    or.w #$40,d6
    Write:
    move.w d6,[a7]
    move.w d7,-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cauxout`: writes a character to the serial port.
.proc WriteSerial
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        CHARACTER = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::CHARACTER,a6],[a7]
    movea.l [CurrentProgram],a0
    move.b [BasePage::SERIAL_HANDLE,a0],d0
    ext.w d0
    move.w d0,-[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    move.w #BIOS_OUTPUT,-[a7]
    jsr [CallBios]
    addq.l #4,a7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cprnout`: writes a character to the printer.
;; Out: d0 = 0 when the printer didn't take it
.proc WritePrinter
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        CHARACTER = 8
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::CHARACTER,a6],[a7]
    movea.l [CurrentProgram],a0
    move.b [BasePage::PRINTER_HANDLE,a0],d0
    ext.w d0
    move.w d0,-[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    move.w #BIOS_OUTPUT,-[a7]
    jsr [CallBios]
    addq.l #4,a7
    unlk a6
    rts
.endproc

;; Reads a character from a device: the first typed ahead, or the next from the BIOS.
;; Out: d0 = the character, with the key's number in the upper word
.proc TakeCharacter
    .enum Frame
        DEVICE = 8
    .endenum
    ; D6: the key. D7: the device.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::DEVICE,a6],d7
    movea.l #TypedCounts,a0
    tst.b [0,a0,d7.w]
    beq.w AskBios
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #TypedStarts,a1
    movea.l [0,a0,a1.l],a0
    move.l [a0],d6
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedStarts,a1
    addq.l #4,[a1]
    movea.l #TypedCounts,a0
    move.b [0,a0,d7.w],d0
    ext.w d0
    movea.w d7,a1
    adda.l #TypedCounts,a1
    subq.b #1,[a1]
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #TypedStarts,a1
    move.l [0,a0,a1.l],d0
    move.w d7,d1
    muls #TYPED_BYTES,d1
    add.l #TypedKeys,d1
    add.l #TYPED_BYTES,d1
    cmp.l d1,d0
    bne Taken
    move.w d7,d0
    muls #TYPED_BYTES,d0
    add.l #TypedKeys,d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedStarts,a1
    move.l d0,[a1]
    Taken:
    move.l d6,d0
    bra Return
    Unreached:
    bra Return
    AskBios:
    move.w d7,[a7]
    move.w #BIOS_INPUT,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Crawcin`: reads a character from the standard input, and neither shows it nor acts on it.
;; Out: d0 = the character, with the key's number in the upper word
.proc ReadRaw
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.b [BasePage::HANDLES,a0],d0
    ext.w d0
    move.w d0,[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    bsr.w TakeCharacter
    unlk a6
    rts
.endproc

;; Reads a character from a device and writes it there too.
;; Out: d0 = the character, with the key's number in the upper word
.proc ReadAndShow
    .enum Frame
        DEVICE = 8
    .endenum
    ; D6: the key. D7: the device.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::DEVICE,a6],d7
    move.w #1,[a7]
    move.w d7,-[a7]
    bsr.w WatchKeys
    addq.l #2,a7
    move.w d7,[a7]
    bsr.w TakeCharacter
    move.l d0,d6
    move.l d6,d0
    move.w d0,[a7]
    move.w d7,-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    move.l d6,d0
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cconin`: reads a character from the standard input and shows it.
;; Out: d0 = the character, with the key's number in the upper word
.proc ReadInput
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.b [BasePage::HANDLES,a0],d0
    ext.w d0
    move.w d0,[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    bsr ReadAndShow
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cnecin`: reads a character from the standard input, acts on the control characters, and doesn't show
;; it.
;; Out: d0 = the character, with the key's number in the upper word
.proc ReadUnseen
    ; D6: the key. D7: the device.
    link a6,#0
    movem.l d5-d7,-[a7]
    movea.l [CurrentProgram],a0
    move.b [BasePage::HANDLES,a0],d0
    ext.w d0
    move.w d0,d7
    addq.w #CHARACTER_DEVICES,d7
    move.w #1,[a7]
    move.w d7,-[a7]
    bsr.w WatchKeys
    addq.l #2,a7
    move.w d7,[a7]
    bsr.w TakeCharacter
    move.l d0,d6
    move.l d6,d0
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cauxin`: reads a character from the serial port.
;; Out: d0 = the character
.proc ReadSerial
    .enum Frame
        LOCALS = -4
        UNUSED = -4
    .endenum
    link a6,#Frame::LOCALS
    movea.l [CurrentProgram],a0
    move.b [BasePage::SERIAL_HANDLE,a0],d0
    ext.w d0
    move.w d0,[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    move.w #BIOS_INPUT,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Crawio`: with <RAW_INPUT> reads a character that is there, or else writes the character.
;; Out: d0 = with <RAW_INPUT> the character, or 0 when there was none
.proc ReadOrWriteRaw
    .enum Frame
        CHARACTER = 8
    .endenum
    ; D7: the device.
    link a6,#0
    movem.l d6-d7,-[a7]
    cmpi.w #RAW_INPUT,[Frame::CHARACTER,a6]
    bne Write
    movea.l [CurrentProgram],a0
    move.b [BasePage::HANDLES,a0],d0
    ext.w d0
    move.w d0,d7
    addq.w #CHARACTER_DEVICES,d7
    move.w d7,[a7]
    bsr.w HasInput
    tst.l d0
    beq HasNone
    move.w d7,[a7]
    bsr.w TakeCharacter
    bra ReadDone
    HasNone:
    clr.l d0
    ReadDone:
    bra Return
    Write:
    move.w [Frame::CHARACTER,a6],[a7]
    movea.l [CurrentProgram],a0
    move.b [BasePage::OUTPUT_HANDLE,a0],d0
    ext.w d0
    move.w d0,-[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    move.w #BIOS_OUTPUT,-[a7]
    jsr [CallBios]
    addq.l #4,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cconws`: writes a text to the standard output.
.proc WriteLine
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        TEXT = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::TEXT,a6],[a7]
    movea.l [CurrentProgram],a0
    move.b [BasePage::OUTPUT_HANDLE,a0],d0
    ext.w d0
    move.w d0,-[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    bsr WriteText
    addq.l #2,a7
    unlk a6
    rts
.endproc

;; Writes a text to a device, up to its 0.
.proc WriteText
    .enum Frame
        DEVICE = 8
        TEXT = $A
    .endenum
    ; D7: the device.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    move.w [Frame::DEVICE,a6],d7
    movea.l [Frame::TEXT,a6],a5
    bra TestEnd
    NextCharacter:
    move.b [a5]+,d0
    ext.w d0
    move.w d0,[a7]
    move.w d7,-[a7]
    bsr.w WriteExpanded
    addq.l #2,a7
    TestEnd:
    tst.b [a5]
    bne NextCharacter
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; Goes to a new line, and to the column that the input started in.
.proc StartLineAgain
    .enum Frame
        DEVICE = 8
        COLUMN = $A
    .endenum
    ; D6: the device. D7: the column.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::DEVICE,a6],d6
    move.w [Frame::COLUMN,a6],d7
    move.w #RETURN,[a7]
    move.w d6,-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    move.w #LINE_FEED,[a7]
    move.w d6,-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    bra TestColumn
    NextBlank:
    move.w #' ',[a7]
    move.w d6,-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    subq.w #1,d7
    TestColumn:
    tst.w d7
    bne NextBlank
    tst.l [a7]+
    movem.l [a7]+,d6-d7
    unlk a6
    rts
.endproc

;; Takes back the last character of the line, and wipes it from the screen: a tabulator or a control character is more
;; than one column wide, so the rest of the line gives the column to go back to.
;; Out: d0 = the characters that are left
.proc RemoveCharacter
    .enum Frame
        DEVICE = 8
        LINE = $A
        COUNT = $E
        COLUMN = $10
    .endenum
    ; D6: the left. D7: the character.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    tst.w [Frame::COUNT,a6]
    beq WasEmpty
    subq.w #1,[Frame::COUNT,a6]
    WasEmpty:
    move.w [Frame::COUNT,a6],d6

    ; The column after what is left.
    movea.l [Frame::LINE,a6],a5
    bra TestLeft
    NextCharacter:
    move.b [a5]+,d7
    cmp.b #TAB,d7
    bne TestControl
    addq.w #8,[Frame::COLUMN,a6]
    andi.w #$FFF8,[Frame::COLUMN,a6]
    bra TestLeft
    TestControl:
    move.b d7,d0
    ext.w d0
    and.w #$FFE0,d0
    bne IsPlain
    addq.w #2,[Frame::COLUMN,a6]
    bra TestLeft
    IsPlain:
    addq.w #1,[Frame::COLUMN,a6]
    TestLeft:
    move.w d6,d0
    subq.w #1,d6
    tst.w d0
    bne NextCharacter
    bra TestColumn

    ; Backspace, a blank and backspace again.
    WipeColumn:
    move.w #BACKSPACE,[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    move.w #' ',[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    move.w #BACKSPACE,[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    TestColumn:
    movea.w [Frame::DEVICE,a6],a0
    adda.l a0,a0
    movea.l #Columns,a1
    move.w [0,a0,a1.l],d0
    cmp.w [Frame::COLUMN,a6],d0
    bgt WipeColumn
    move.w [Frame::COUNT,a6],d0
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a5
    unlk a6
    rts
.endproc

;; The GEMDOS call `Cconrs`: reads a line from the standard input, which can be corrected while it is typed.
.proc ReadLine
    .enum Frame
        LINE = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::LINE,a6],a5
    pea [LineInput::TEXT,a5]
    move.b [a5],d0
    ext.w d0
    move.w d0,-[a7]
    andi.w #$FF,[a7]
    movea.l [CurrentProgram],a0
    move.b [BasePage::HANDLES,a0],d0
    ext.w d0
    move.w d0,-[a7]
    addq.w #CHARACTER_DEVICES,[a7]
    bsr EditLine
    addq.l #8,a7
    move.b d0,[LineInput::LENGTH,a5]
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; Reads a line from a device, up to Return or to as many characters as there is room for.
;; Out: d0 = the number of characters
.proc EditLine
    .enum Frame
        LOCALS = -4
        INDEX = -4
        KEY = -2
        DEVICE = 8
        MOST = $A
        TEXT = $C
    .endenum
    ; D5: the length. D6: the column. D7: the device.
    link a6,#Frame::LOCALS
    movem.l d4-d7,-[a7]
    move.w [Frame::DEVICE,a6],d7
    movea.w d7,a0
    adda.l a0,a0
    adda.l #Columns,a0
    move.w [a0],d6
    clr.w d5
    bra.w TestLength
    NextKey:
    move.w #1,[a7]
    move.w d7,-[a7]
    bsr.w WatchKeys
    addq.l #2,a7
    move.w d7,[a7]
    bsr.w TakeCharacter
    move.b d0,[Frame::KEY,a6]
    bra.w FindKey

    ; Return and Control-J end the line.
    EndLine:
    move.w #RETURN,[a7]
    move.w d7,-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    bra.w Return

    ; Backspace and Delete.
    RemoveOne:
    move.w d6,[a7]
    move.w d5,-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.w d7,-[a7]
    bsr.w RemoveCharacter
    addq.l #8,a7
    move.w d0,d5
    bra.w TestLength

    ; Control-X takes everything back.
    RemoveAll:
    move.w d6,[a7]
    move.w d5,-[a7]
    move.l [Frame::TEXT,a6],-[a7]
    move.w d7,-[a7]
    bsr.w RemoveCharacter
    addq.l #8,a7
    move.w d0,d5
    tst.w d5
    bne RemoveAll
    bra.w TestLength

    ; Control-U starts the line again on the screen's next line.
    StartAgain:
    move.w #'#',[a7]
    move.w d7,-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    move.w d6,[a7]
    move.w d7,-[a7]
    bsr.w StartLineAgain
    addq.l #2,a7
    clr.w d5
    bra.w TestLength

    ; Control-R shows the line again on the screen's next line.
    ShowAgain:
    move.w #'#',[a7]
    move.w d7,-[a7]
    bsr.w WriteCharacter
    addq.l #2,a7
    move.w d6,[a7]
    move.w d7,-[a7]
    bsr.w StartLineAgain
    addq.l #2,a7
    clr.w [Frame::INDEX,a6]
    bra TestShown
    NextShown:
    movea.w [Frame::INDEX,a6],a0
    movea.l [Frame::TEXT,a6],a1
    move.b [0,a0,a1.l],d0
    ext.w d0
    move.w d0,[a7]
    move.w d7,-[a7]
    bsr.w EchoCharacter
    addq.l #2,a7
    addq.w #1,[Frame::INDEX,a6]
    TestShown:
    cmp.w [Frame::INDEX,a6],d5
    bgt NextShown
    bra TestLength

    ; Any other character.
    AddCharacter:
    move.b [Frame::KEY,a6],d0
    ext.w d0
    movea.w d5,a1
    adda.l [Frame::TEXT,a6],a1
    move.b d0,[a1]
    move.w d0,[a7]
    move.w d7,-[a7]
    bsr.w EchoCharacter
    addq.l #2,a7
    addq.w #1,d5
    bra TestLength

    ; The routine for the key. <LineKeys> has the keys, 0 as the last, and <LineKeyRoutines> after it the addresses.
    FindKey:
    ext.l d0
    movea.l #LineKeys,a0
    moveq #7,d1
    NextLineKey:
    cmp.l [a0]+,d0
    dbeq d1,NextLineKey
    movea.l [$1C,a0],a0
    jmp [a0]
    TestLength:
    cmp.w [Frame::MOST,a6],d5
    blt.w NextKey
    Return:
    move.w d5,d0
    tst.l [a7]+
    movem.l [a7]+,d5-d7
    unlk a6
    rts
.endproc
