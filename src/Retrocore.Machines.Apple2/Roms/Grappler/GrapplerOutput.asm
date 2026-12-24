; retrocore: style=strict
;; Printing text: BASIC's and Pascal's calls, lines, margins, pages and the screen

;; BASIC's first call and every one after it.
;;
;; The first sets the card up, and moves the output hook on to <WarmEntry>. `IN#n` makes the input hook call instead:
;; the keyboard goes back in it, since a printer has nothing to read.
;; In: carry = set from <WarmEntry>, X = $Cn, Y = $n0, stack: what <FindSlot> saved
.proc BasicOutput
    bcs Write
    cpx InputHookHigh
    bne SetUp
    lda InputHook
    bne SetUp
    cpx OutputHookHigh
    bne Read
    lda OutputHook
    beq SetUp
    ; Falls into Read.

    ; The input hook is at this card, and the output hook is not waiting to be set up.
    Read:
    lda #<KeyboardIn
    sta InputHook
    lda #>KeyboardIn
    sta InputHookHigh
    pla
    tay
    pla
    tax
    pla
    plp
    jmp KeyboardIn

    SetUp:
    lda #FLAG_SCREEN | FLAG_ADD_FEED
    jsr SetUpText
    cpx OutputHookHigh
    bne Write
    lda #<WarmEntry
    sta OutputHook

    Write:
    lda #CALLER_BASIC
    sta Caller
    tsx
    lda StackPage + 3,x
    ldx ExpansionRomSlot
    jsr WriteCharacter
    ; Falls into LeaveFirmware.
.endproc

;; Returns to the caller with the registers and flags <FindSlot> saved.
;; Out: A, X, Y = the caller's
.proc LeaveFirmware
    pla
    tay
    pla
    tax
    pla
    plp
    rts
.endproc

;; Sets the card's variables: no margins, line length or pages. The switches can choose to pass everything on.
;; In: A = the text flags, X = $Cn, Y = $n0
;; Keeps: X, Y
.proc SetUpText
    sta TextFlags,x

    ; The flags for BASIC show the output on the screen.
    and #FLAG_SCREEN
    beq ForPascal
    lda #BASIC_COMMAND
    bne StoreCommand
    ForPascal:
    lda #PASCAL_COMMAND
    StoreCommand:
    sta CommandStart,x
    lda #0
    sta LeftMargin,x
    sta RightMargin,x
    sta LineLength,x
    sta PageLength,x
    sta PrintColumn,x
    sta PrintedLines,x
    lda PrinterStatus,y
    and #STATUS_PRINTER
    cmp #PRINTER_NONE << 4
    bne Done
    lda #NEXT_TRANSPARENT
    sta TextFlags,x
    Done:
    rts
.endproc

;; Pascal 1.1's initialize, from <PascalInitialize>: nothing on the screen, and no line feeds, which Pascal sends.
;; In: X = $Cn, Y = $n0
;; Out: X = 0
.proc StartPascal
    lda #0
    jsr SetUpText
    ldx #0
    rts
.endproc

;; Pascal 1.0's and CP/M's initialize, from <FindSlot>, which saved the registers.
;; In: X = $Cn
;; Out: A, X, Y = the caller's
.proc PascalInitializeOld
    stx ExpansionRomSlot
    txa
    asl a
    asl a
    asl a
    asl a
    tay
    lda #0
    jsr SetUpText
    jmp LeaveFirmware
.endproc

;; Pascal 1.1's write, from <PascalWrite>.
;; In: A = the character, X = $Cn, Y = $n0
;; Out: X = 0
.proc WriteFromPascal
    pha
    lda #CALLER_PASCAL
    sta Caller
    pla
    jsr WriteCharacter
    ldx #0
    rts
.endproc

.assert * <= $C9AA, "Pascal 1.0's write must stay at $C9AA."
    .res $C9AA - *, $FF

;; Pascal 1.0's and CP/M's write ($C9AA). The character is in the slot's <OldCharacter>.
;; In: X = $Cn
.proc PascalWriteOld
    stx ExpansionRomSlot
    jsr FindPort
    lda #CALLER_OLD
    sta Caller
    lda OldCharacter,x
    ; Falls into WriteCharacter.
.endproc

;; Does what a character asks for: prints it, or takes it as part of a command.
;; In: A = the character, <Caller>, X = $Cn, Y = $n0
.proc WriteCharacter
    sta GivenCharacter
    lda TextFlags,x
    and #NEXT_MASK
    beq WriteText
    cmp #NEXT_TRANSPARENT
    beq PassOn
    jmp ContinueCommand

    PassOn:
    lda GivenCharacter
    jmp SendByte
.endproc

;; Prints <GivenCharacter> as text, or starts a command.
;; In: X = $Cn, Y = $n0
.proc WriteText
    lda GivenCharacter
    ora #$80
    cmp CommandStart,x
    bne NotCommand
    inc TextFlags,x
    lda #0
    sta CommandNumber
    rts

    NotCommand:
    and #$7F
    cmp #Ascii::SP
    bcs Printable
    cmp #Ascii::CR
    beq EndLine
    cmp #Ascii::BEL
    beq Bell
    cmp #Ascii::BS
    beq Backspace
    cmp #Ascii::FF
    bne Pass

    ; A form feed starts a page.
    lda #0
    sta PrintedLines,x
    Pass:
    jsr SendText
    jmp ShowOnScreen

    Backspace:
    lda PrintColumn,x
    beq Pass
    dec PrintColumn,x
    bcs Pass

    Bell:
    lda TextFlags,x
    and #FLAG_BELL
    bne Pass
    jmp ShowOnScreen

    Printable:
    jsr SpaceToCursor
    jsr SendText
    jsr CountColumn
    jsr ShowOnScreen
    lda GivenCharacter
    and #$7F
    cmp #Ascii::SP
    bne NotSpace
    jsr PastRightMargin
    bcs EndLine
    NotSpace:
    lda LineLength,x
    beq Done
    cmp PrintColumn,x
    beq EndLine
    bcc EndLine
    Done:
    rts
.endproc

;; Ends the line, on the printer and on the screen, and the page after its last line, then moves to the left margin.
;; In: X = $Cn, Y = $n0
.proc EndLine
    lda #Ascii::CR
    jsr SendByte
    lda TextFlags,x
    and #FLAG_ADD_FEED
    beq CountLine
    lda #Ascii::LF
    jsr SendByte
    CountLine:
    lda #0
    sta PrintColumn,x
    lda PageLength,x
    beq Show
    inc PrintedLines,x
    cmp PrintedLines,x
    bne Show
    lda #0
    sta PrintedLines,x
    lda #PAGE_GAP
    sta WantedColumn
    Gap:
    lda #Ascii::LF
    jsr SendByte
    dec WantedColumn
    bne Gap

    Show:
    lda #Ascii::CR | $80
    sta GivenCharacter
    jsr ShowOnScreen
    ; Falls into SpaceToMargin.
.endproc

;; Prints spaces up to the left margin.
;; In: X = $Cn, Y = $n0
;; Keeps: X, Y
.proc SpaceToMargin
    lda PrintColumn,x
    cmp LeftMargin,x
    bcs Done
    jsr SendSpace
    bne SpaceToMargin
    Done:
    rts
.endproc

;; Tells whether the space just printed ends the line, having come to the right margin.
;; In: X = $Cn
;; Out: carry = set if it does
;; Keeps: X, Y
.proc PastRightMargin
    ; Pascal 1.0 and CP/M pass the character in the margin's place.
    clc
    bit Caller
    bvs Done
    lda RightMargin,x
    beq Done
    lda PrintColumn,x
    cmp RightMargin,x
    Done:
    rts
.endproc

;; Prints the spaces of BASIC's tabs, which move the cursor without printing anything.
;;
;; While the output is on the screen, the cursor is where the printer is, or that less some whole screen lines; if it
;; is further on, the difference is spaces. Otherwise <ShowOnScreen> keeps it at column 0, and wherever a program
;; has moved it is the column to space to, but for 8 and 16: those are where a comma moves it from 0, in Integer BASIC
;; and AppleSoft, so they are the next multiple of 8 or 16.
;; In: <Caller>, X = $Cn, Y = $n0
;; Out: Y = $n0
;; Keeps: X
.proc SpaceToCursor
    ;; The distance between AppleSoft's commas.
    APPLESOFT_STOPS = 16

    ;; The distance between Integer BASIC's.
    INTEGER_STOPS = 8

    bit Caller
    bpl Done
    lda PrintColumn,x
    cmp #255
    beq Done
    sec
    sbc LeftMargin,x
    bcc Done
    sta TextColumn
    lda TextFlags,x
    and #FLAG_SCREEN
    bne OnScreen

    lda CursorColumn
    beq Done
    cmp #APPLESOFT_STOPS
    beq NextStop
    cmp #INTEGER_STOPS
    bne SpaceTo
    ; The cursor's column less 1 is what the bits below the next stop hold, so a column with them all set is just
    ; before it.
    NextStop:
    sbc #1
    ora TextColumn
    clc
    adc #1
    jmp SpaceTo

    OnScreen:
    jsr CheckColumns80
    lda CursorColumn
    bcc ScreenLines
    cmp Columns80LastCursor
    bne ScreenLines
    lda Columns80Cursor
    ScreenLines:
    sta WantedColumn
    lda TextColumn
    ScreenLine:
    cmp WindowWidth
    bcc OnLine
    sbc WindowWidth
    ; A window with no width has no lines to take off.
    ldy WindowWidth
    bne ScreenLine
    OnLine:
    sta TextColumn
    jsr FindPort
    lda WantedColumn

    SpaceTo:
    sta WantedColumn
    Next:
    lda TextColumn
    cmp WantedColumn
    bcs Done
    jsr SendSpace
    inc TextColumn
    bne Next
    Done:
    rts
.endproc

;; Gets the slot's port offset.
;; In: X = $Cn
;; Out: Y = $n0
;; Keeps: X
.proc FindPort
    txa
    asl a
    asl a
    asl a
    asl a
    tay
    rts
.endproc

;; Shows <GivenCharacter> on BASIC's screen, or, when the output is not shown, leaves the cursor at column 0, where
;; <SpaceToCursor> expects it and `LIST` finds room for a line of any length.
;; In: <Caller>, X = $Cn, Y = $n0
;; Keeps: X, Y
.proc ShowOnScreen
    bit Caller
    bpl Done
    lda TextFlags,x
    and #FLAG_SCREEN
    beq Hidden

    ; An RTS goes on in the card's page: the low byte of the routine's address less 1 goes to the stack.
    txa
    pha
    jsr CheckColumns80
    lda #<ShowIn40 - 1
    bcc Go
    lda #<ShowIn80 - 1
    Go:
    pha
    rts

    Hidden:
    sta CursorColumn
    Done:
    rts
.endproc

;; Tells whether the 80-column firmware is showing the screen. An Apple II or II Plus has no such switch to read, and
;; reading there would take a key away.
;; Out: carry = set if it is
;; Keeps: X, Y
.proc CheckColumns80
    lda ModelId
    cmp #MODEL_IIE
    clc
    bne Done
    lda Columns80State
    asl a
    Done:
    rts
.endproc

;; Prints a space and counts it.
;; In: X = $Cn, Y = $n0
;; Out: zero = clear
;; Keeps: X, Y
.proc SendSpace
    lda #Ascii::SP
    jsr SendByte
    ; Falls into CountColumn.
.endproc

;; Counts a column printed, up to 255.
;; In: X = $Cn
;; Out: zero = clear
;; Keeps: X, Y
.proc CountColumn
    inc PrintColumn,x
    bne Done
    dec PrintColumn,x
    Done:
    rts
.endproc

