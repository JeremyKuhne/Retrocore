; retrocore: style=strict
;; TOS 1.00 AND 1.02: GEMDOS'S CHARACTERS
;;
;; The calls for the console, the printer and the serial port, the keys that were typed ahead, and Control-C.
;; Tos.Console.asm has the later versions'. Tos.asm describes the system as a whole.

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
    move.w [Frame::DEVICE,a6],[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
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

;; Takes a character that has come from a device, if there is one, and acts on the control characters: Control-C ends
;; the program, Control-S holds the output until Control-Q, and Control-X forgets what was typed ahead. Control-C,
;; Control-S and Control-Q aren't kept for the program, but Control-X and all others are, up to <TYPED_LONGS> of them;
;; for more the bell sounds. While the output is held, more characters are waited for.
.proc WatchKeys
    .enum Frame
        DEVICE = 8
    .endenum
    ; D5: the character. D6: 1 while the output is held. D7: the key.
    link a6,#0
    movem.l d4-d7,-[a7]
    clr.w d6
    move.w [Frame::DEVICE,a6],[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    tst.l d0
    beq.w Return
    NextKey:
    move.w [Frame::DEVICE,a6],[a7]
    move.w #BIOS_INPUT,-[a7]
    jsr [CallBios]
    addq.l #2,a7
    move.l d0,d7
    move.l d7,d0
    and.l #$FF,d0
    move.w d0,d5
    cmp.w #CONTROL_C,d5
    bne TestHold
    move.w [Frame::DEVICE,a6],[a7]
    bsr.w ForgetKeys
    move.w #-32,[a7]
    jsr [Terminate]
    bra.w Return
    TestHold:
    cmp.w #CONTROL_S,d5
    bne TestRelease
    moveq #1,d6
    bra.w TestIfHeld
    TestRelease:
    cmp.w #CONTROL_Q,d5
    bne TestForget
    clr.w d6
    bra.w TestIfHeld
    TestForget:
    cmp.w #CONTROL_X,d5
    bne Keep
    move.w [Frame::DEVICE,a6],[a7]
    bsr.w ForgetKeys
    movea.w [Frame::DEVICE,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #TypedEnds,a1
    movea.l [0,a0,a1.l],a0
    move.l d7,[a0]
    movea.w [Frame::DEVICE,a6],a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedEnds,a1
    addq.l #4,[a1]
    movea.w [Frame::DEVICE,a6],a0
    movea.l #TypedCounts,a1
    move.b [0,a0,a1.l],d0
    ext.w d0
    movea.l #TypedCounts,a1
    movea.w [Frame::DEVICE,a6],a2
    adda.l a2,a1
    addq.b #1,[a1]
    bra TestIfHeld
    Keep:
    movea.l #TypedCounts,a0
    movea.w [Frame::DEVICE,a6],a1
    adda.l a1,a0
    cmpi.b #TYPED_LONGS,[a0]
    bge IsFull
    movea.w [Frame::DEVICE,a6],a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #TypedEnds,a1
    movea.l [0,a0,a1.l],a0
    move.l d7,[a0]
    movea.w [Frame::DEVICE,a6],a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedEnds,a1
    addq.l #4,[a1]
    movea.w [Frame::DEVICE,a6],a0
    movea.l #TypedCounts,a1
    move.b [0,a0,a1.l],d0
    ext.w d0
    movea.l #TypedCounts,a1
    movea.w [Frame::DEVICE,a6],a2
    adda.l a2,a1
    addq.b #1,[a1]
    bra TestIfHeld
    IsFull:
    move.w #BELL,[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    jsr [CallBios]
    addq.l #4,a7
    TestIfHeld:
    tst.w d6
    bne.w NextKey
    Return:
    tst.l [a7]+
    movem.l [a7]+,d5-d7
    unlk a6
    rts
.endproc

;; Forgets the characters typed ahead at a device.
.proc ForgetKeys
    .enum Frame
        DEVICE = 8
    .endenum
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::DEVICE,a6],d7
    movea.w d7,a0
    adda.l #TypedCounts,a0
    clr.b [a0]
    move.w d7,d0
    muls #320,d0
    add.l #TypedKeys,d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedEnds,a1
    move.l d0,[a1]
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedStarts,a1
    move.l d0,[a1]
    tst.l [a7]+
    movem.l [a7]+,d7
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
    move.w d7,[a7]
    bsr.w WatchKeys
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
    or.w #'@',d6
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
    beq AskBios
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
    movea.w d7,a0
    adda.l #TypedCounts,a0
    subq.b #1,[a0]
    bne Taken
    move.w d7,d0
    muls #TYPED_BYTES,d0
    add.l #TypedKeys,d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedEnds,a1
    move.l d0,[a1]
    movea.w d7,a1
    adda.l a1,a1
    adda.l a1,a1
    adda.l #TypedStarts,a1
    move.l d0,[a1]
    Taken:
    move.l d6,d0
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

;; The GEMDOS call `Cnecin`: reads a character from the standard input and doesn't show it. A fault: it acts on the
;; control characters only after that, so on the next key and not on the one that it returns.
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
    move.w d7,[a7]
    bsr.w TakeCharacter
    move.l d0,d6
    move.w d7,[a7]
    bsr.w WatchKeys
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
    ; D7: the character, or <RAW_INPUT>. D6: the device.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w [Frame::CHARACTER,a6],d7
    cmp.w #$FF,d7
    bne WriteIt
    movea.l [CurrentProgram],a0
    move.b [BasePage::HANDLES,a0],d0
    ext.w d0
    move.w d0,d6
    addq.w #3,d6
    move.w d6,[a7]
    bsr.w HasInput
    tst.l d0
    beq HasNone
    move.w d6,[a7]
    bsr.w TakeCharacter
    bra HasRead
    HasNone:
    clr.l d0
    HasRead:
    bra Return
    WriteIt:
    move.w d7,[a7]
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
    movem.l [a7]+,d6-d7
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
    link a6,#-4
    bra TestText
    RepeatDoWriteExpanded:
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    move.w [Frame::DEVICE,a6],-[a7]
    bsr.w WriteExpanded
    addq.l #2,a7
    addq.l #1,[Frame::TEXT,a6]
    TestText:
    movea.l [Frame::TEXT,a6],a0
    tst.b [a0]
    bne RepeatDoWriteExpanded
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
    cmp.b #' ',d7
    bge IsPlain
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
    move.l a5,[a7]
    addq.l #2,[a7]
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
    addq.l #4,a7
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

    ; Control-C ends the program, with the code -32.
    Break:
    move.w #-32,[a7]
    jsr [Terminate]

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
    moveq #8,d1
    NextLineKey:
    cmp.l [a0]+,d0
    dbeq d1,NextLineKey
    movea.l [8 * 4,a0],a0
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
