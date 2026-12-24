; retrocore: style=strict
;; BASIC's input and output, and Pascal's writes
;;
;; <BasicEntry> comes here with the caller's X and Y on the stack. The flags are those of <Modes> and
;; <MODE_COMMUNICATIONS>: zero is clear in communications mode. For input they are on the stack too, above X and Y.

;; Ends a BASIC call in communications mode, in terminal mode first if a character has just turned it on.
;; In: X = $Cn, with the caller's X and then its Y on the stack
;; Out: A = the character
;; Also: CICEXIT (SSCM81)
.proc ExitCommunications
    jsr RunTerminal
    ; Falls into ExitBasic.
.endproc

;; Returns to BASIC.
;; In: Y = on the stack, over X, both the caller's
;; Out: A = the character, X, Y = the caller's
;; Also: BASICEXIT (SSCM81)
.proc ExitBasic
    pla
    tay
    pla
    tax
    lda Character
    rts
.endproc

;; Waits for a character for BASIC, from the serial line or the keyboard.
;; In: zero = not communications mode, X = $Cn, with the flags on the stack over what <ExitBasic> takes
;; Also: BINPUT (SSCM81)
.proc ReadForBasic
    beq CheckLine

    ; In communications mode, a character may be held from the search for Control-S.
    lda HeldCharacter,x
    bpl CheckKeys
    lsr HeldCharacter,x
    bne Take                        ; Always. The character lost its bit 7 above, but A still has it.

    ;; Also: BINKBD (SSCM81)
    CheckKeys:
    jsr ReadKeyboard
    bcc CheckLine

    ;; Also: BINEND (SSCM81)
    NoteLowercase:
    ; If lowercase is to stay lowercase, remember it: the Monitor makes a line's letters uppercase as it stores them,
    ; and the next output puts this one right in the input buffer.
    lda Options,x
    and #OPTIONS_LETTERS
    beq Exit
    lda Character
    cmp #LOWERCASE
    bcc Exit
    lda CommandState,x
    ora #FLAG_LOWERCASE_READ
    sta CommandState,x

    ;; Also: BINEND1 (SSCM81)
    Exit:
    ; A command from the keyboard may have turned terminal mode on.
    plp
    beq ExitBasic
    bne ExitCommunications          ; Always.

    ;; Also: BINACIA (SSCM81)
    CheckLine:
    jsr ReceiveCharacter
    bcc CheckKeys

    ;; Also: BINACIA1 (SSCM81)
    Take:
    ; Put back what was under the cursor, and in communications mode look for Control-T and Control-R.
    jsr RestoreCursor
    plp
    php
    beq NoteLowercase
    jsr CheckRemoteControl
    jmp NoteLowercase
.endproc

;; Sends BASIC's character to a printer, with tabs, the column and the line width.
;;
;; BASIC makes a tab by moving <CursorColumn>, so the firmware sends spaces, or backspaces when tabs are on, until the
;; printer's column agrees. With the screen on, the cursor's column is the screen's and is left alone.
;; In: X = $Cn, with what <ExitBasic> takes on the stack
;; Entry:
;;   FinishTab = sends the tab's character and goes on
;; Also: SEROUT (SSCM81)
.proc WriteForBasic
    jsr CheckCommand
    bcs ExitBasic
    lda Character
    pha
    lda Modes,x
    and #MODE_ECHO | MODE_TABS
    bne CheckColumn

    ; With the screen and tabs off, a comma is known by the column BASIC leaves: 8 in Integer BASIC, 16 in AppleSoft.
    lda CursorColumn
    beq SendIt
    cmp #COMMA_INTEGER
    beq Comma
    cmp #COMMA_APPLESOFT
    bne CheckColumn

    ;; Also: COMMA (SSCM81)
    Comma:
    ; Move on by that much from the last tab stop the printer passed.
    ora #TAB_STOP
    and PrinterColumn,x
    clc
    adc CursorColumn
    sta CursorColumn

    ;; Also: TABCHECK (SSCM81)
    CheckColumn:
    lda PrinterColumn,x
    cmp CursorColumn
    beq SendIt
    lda #SPACE
    bcc SendTab

    ; Back only when tabs are on.
    lda Modes,x
    asl a
    bpl SendIt
    lda #BACKSPACE

    ;; Also: TAB1 (SSCM81)
    SendTab:
    sta Character
    bit SaveRegisters::Return
    php                             ; Overflow set: tabbing.
    bvs FinishTab                   ; Always, over the batch entries.
    nop

    .assert * = $C93D, "The P8 card's block move is at $C93D."

    ;; Receives a block of memory: <MoveBatch>, with the Monitor's <Address1> to <Monitor:Address2> as the block.
    ;; Also: BATCHIN (SSCM81)
    BatchReceive:
    bit SaveRegisters::Return
    .byte OPCODE_BVC                ; Never taken: it hides the CLV.

    ;; Sends a block of memory: <MoveBatch>, with the Monitor's <Address1> to <Monitor:Address2> as the block.
    ;; Also: BATCHOUT (SSCM81)
    BatchSend:
    clv
    ldx ExpansionRomSlot
    jmp MoveBatch

    ;; Also: TAB2 (SSCM81)
    FinishTab:
    ; A tab doesn't show on the screen.
    jsr AdjustColumn
    jsr SendCharacter::Send
    jmp CheckWidth

    ;; Also: NOTAB (SSCM81)
    SendIt:
    pla
    clv
    php                             ; Overflow clear: no tab.

    ;; Also: NOTAB1 (SSCM81)
    SendWithEcho:
    sta Character
    pha
    jsr SendCharacter::Echo
    jsr AdjustColumn

    ; A carriage return, with bit 7 or without, starts the next line.
    pla
    eor #RETURN
    asl a
    bne CheckWidth
    sta PrinterColumn,x
    sta CursorColumn

    ;; Also: FORCECR (SSCM81)
    CheckWidth:
    ; At the line's width, send a carriage return, if that is on.
    lda CommandState,x
    bpl Finish
    lda PrinterWidth,x
    beq Finish
    clc
    sbc PrinterColumn,x
    lda #RETURN
    bcc SendWithEcho

    ;; Also: SEREND (SSCM81)
    Finish:
    ; After a tab's character, look again whether the character itself can go.
    plp
    bvs CheckColumn

    ; With the screen on, the cursor's column is right.
    lda Modes,x
    bmi Exit
    ldy PrinterColumn,x
    asl a
    bmi StoreColumn

    ; With the screen and tabs off, BASIC sees column 0 until the last 8 columns of the line, which look like the last
    ; 8 of 40, so that Integer BASIC and AppleSoft end the line there.
    tya
    ldy #0
    sec
    sbc PrinterWidth,x
    cmp #.lobyte(-LAST_COLUMNS)
    bcc StoreColumn
    adc #SCREEN_COLUMNS - 1         ; The carry adds the 1.
    tay

    ;; Also: SETCH (SSCM81)
    StoreColumn:
    sty CursorColumn

    ;; Also: SEREND2 (SSCM81)
    Exit:
    jmp ExitBasic
.endproc

;; The column Integer BASIC's comma leaves in <CursorColumn>.
COMMA_INTEGER = 8

;; The column AppleSoft's comma leaves in <CursorColumn>.
COMMA_APPLESOFT = 16

;; Added to a comma's size, a mask of the bits of the column that count its tab stops: 8 becomes $F8.
;;
;; AppleSoft's 16 becomes $F0.
TAB_STOP = $F0

;; How many columns at the end of a printed line show in <CursorColumn>.
LAST_COLUMNS = 8

;; The width of the Apple's screen.
SCREEN_COLUMNS = 40

;; The opcode of BVC.
OPCODE_BVC = $50

;; Notes the slot, and that there is no error, for a call from Pascal.
;; In: X = $Cn, Y = $n0
;; Keeps: X, Y, carry
;; Also: PENTRY (SSCM81)
.proc EnterFromPascal
    stx ExpansionRomSlot
    sty SlotOffset
    lda #0
    sta ErrorStatus,x
    rts
.endproc

;; The line widths SW2-3 and SW2-4 choose, both on first.
;;
;; The first is 41, not 40: a full line of the Apple's screen then needs no carriage return of its own.
;; Also: PWDTBL (SSCM81)
PrinterWidths:
    .byte SCREEN_COLUMNS + 1, 72, 80, 132

.assert * = $C9AA, "Pascal 1.0 calls $C9AA to write."

;; Sends a character for Pascal 1.1, and for Pascal 1.0, which calls it here at $C9AA.
;; In: A = the character, X = $Cn, Y = $n0
;; Out: X = the errors
;; Also: PASCALWRITE (SSCM81)
.proc PascalWrite
    sta Character
    jsr EnterFromPascal
    jsr SendCharacter
    jmp PascalRead::Exit
.endproc

;; Counts a character sent in the printer's column.
;;
;; A backspace or a delete takes one off, a control character changes nothing and any other adds one. A column that
;; is still 128 or more after taking one off counts as below 0 and becomes 0.
;; In: X = $Cn
;; Keeps: X, Y
;; Also: ADJUST (SSCM81)
.proc AdjustColumn
    ; Bit 7 doesn't count: after the shift, a backspace is 0, and a delete DELETE_CODE.
    lda Character
    eor #BACKSPACE_CODE
    asl a
    beq Back
    eor #DELETE_CODE
    bne Forward

    ;; Also: DECRCOL (SSCM81)
    Back:
    dec PrinterColumn,x
    bpl Done
    sta PrinterColumn,x             ; A is 0.

    ;; Also: ADJRTS (SSCM81)
    Done:
    rts

    ;; Also: CTRLTST (SSCM81)
    Forward:
    ; What the two steps above make of a control character is $D0 or more, and of the others at most $BE.
    cmp #CONTROL_CODES
    bcs Done
    inc PrinterColumn,x
    rts
.endproc

;; A backspace, without bit 7.
BACKSPACE_CODE = $08

;; What a delete is after <AdjustColumn>'s first two steps.
DELETE_CODE = (($7F ^ BACKSPACE_CODE) << 1) & $FF

;; What control characters are at or above, after <AdjustColumn>'s steps.
CONTROL_CODES = $C0

;; Turns terminal mode on for a Control-T received, and off for a Control-R, if Control-S is being looked for.
;; In: X = $Cn, Character = the character received
;; Keeps: X
;; Also: CKINPUT (SSCM81)
.proc CheckRemoteControl
    lda Modes,x
    and #MODE_XOFF
    beq Done
    lda CommandState,x
    ldy Character
    cpy #REMOTE_ON
    bne CheckOff
    ora #FLAG_TERMINAL
    bne Store                       ; Always.

    ;; Also: CKINPUT1 (SSCM81)
    CheckOff:
    cpy #REMOTE_OFF
    bne Done
    and #.lobyte(~FLAG_TERMINAL)

    ;; Also: CKINPUT2 (SSCM81)
    Store:
    sta CommandState,x

    ;; Also: CIEND (SSCM81)
    Done:
    rts
.endproc
