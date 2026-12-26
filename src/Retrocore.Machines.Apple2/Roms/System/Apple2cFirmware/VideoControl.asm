; retrocore: style=strict
;; The IIc video firmware's escape sequences and control characters, $CCC0-$CDBD: escape mode, the tables of what the
;; keys and characters do, and the shorter of their routines.

;; Performs an escape sequence that <EscapeMode> found. After one of the first <CURSOR_ESCAPES>, escape mode goes on.
;; In: Y = its index in <EscapeKeys>
;; Also: ESC3 (IICREF84)
.proc RunEscape
    lda EscapeControls,y
    phy
    jsr PerformAnyControl
    ply
    cpy #CURSOR_ESCAPES
    bcs ReadKeyWithEscapes
    ; Falls into EscapeMode.
.endproc

;; Escape mode: shows a "+" for the cursor and performs the escape sequences typed, then reads the next key.
;;
;; The "+" is inverse on a normal character, and normal on an inverse one.
;; Out: A = the key after the last sequence, or after a key that is none
;; Also: NEWESC (IICREF84)
.proc EscapeMode
    jsr ReadUnderCursor
    pha
    and #NORMAL_BIT
    eor #ESCAPE_CURSOR
    jsr StoreAtCursorDirect

    ;; Also: ESC0 (IICREF84)
    Wait:
    jsr TestKeyboard
    bpl Wait
    pla
    jsr TakeKeyAtCursor
    jsr MakeUppercase::Letter

    ;; Also: ESC1 (IICREF84)
    Find:
    ldy #ESCAPE_COUNT - 1

    ;; Also: ESC2 (IICREF84)
    Next:
    cmp EscapeKeys,y
    beq RunEscape
    dey
    bpl Next
    ; Falls into ReadKeyWithEscapes.
.endproc

;; The cursor in escape mode.
ESCAPE_CURSOR = '+'

;; Reads a key through <ReadKey>, taking escape sequences: the Monitor's RDCHAR.
;; Out: A = the key
;; Also: ESCRDKEY (IICREF84)
.proc ReadKeyWithEscapes
    lda #MODE_NO_ESCAPES
    trb EightyColumns::Mode
    jsr ReadKey
    jmp EndEscapes
.endproc

;; How many escape sequences there are.
ESCAPE_COUNT = 20

;; How many of <EscapeKeys>, the first ones, move the cursor and keep escape mode on.
CURSOR_ESCAPES = 8

;; The keys after the escape key.
;;
;; First the ones that move the cursor and stay in escape mode: J and left arrow, M, up arrow, right arrow, down arrow,
;; I and K. Then B, C, D and A move it a column or a line and end the mode; @ clears
;; the window; E clears to the end of the line and F to the end of the window; 4 and 8 pick the columns; Control-Q turns
;; the firmware off; and Control-D and Control-E turn the control characters off and on.
;; Also: ESCTAB (IICREF84)
EscapeKeys:
    .byte 'J', KEY_BACKSPACE, 'M', KEY_CONTROL_K, KEY_RIGHT_ARROW, KEY_LINE_FEED, 'I', 'K'
    .byte 'B', 'C', 'D', 'A', '@', 'E', 'F', '4', '8'
    .byte CONTROL_Q | $80, CONTROL_D | $80, CONTROL_E | $80
.assert * - EscapeKeys = ESCAPE_COUNT, "ESCAPE_COUNT keys."

;; The control character that does what each of <EscapeKeys> says. The last eleven are also <ControlCharacters>' first,
;; so <CONTROL_D> and <CONTROL_E> are there without bit 7, by which no program can print them.
;; Also: ESCCHAR (IICREF84)
EscapeControls:
    .byte KEY_BACKSPACE, KEY_BACKSPACE, KEY_LINE_FEED, CONTROL_UNDERSCORE | $80, CONTROL_BACKSLASH | $80
    .byte KEY_LINE_FEED, CONTROL_UNDERSCORE | $80, CONTROL_BACKSLASH | $80, KEY_BACKSPACE

;; The control characters that the firmware performs, each with its routine in <ControlRoutines>. The Monitor's Return,
;; line feed, backspace and bell come before these; the line feed is here for <EscapeControls>.
;; Also: CTLTAB (IICREF84)
ControlCharacters:
    .byte KEY_LINE_FEED, CONTROL_UNDERSCORE | $80, CONTROL_BACKSLASH | $80, CONTROL_L | $80
    .byte CONTROL_RIGHT_BRACKET | $80, KEY_CONTROL_K, CONTROL_Q | $80, CONTROL_R | $80, CONTROL_U | $80
    .byte CONTROL_D, CONTROL_E, KEY_CONTROL_E, CONTROL_F | $80, CONTROL_N | $80, CONTROL_O | $80
    .byte CONTROL_V | $80, CONTROL_W | $80, KEY_CONTROL_X, KEY_CONTROL_Y, CONTROL_Z | $80, KEY_ESCAPE

;; How many <ControlCharacters> there are.
CONTROL_COUNT = * - ControlCharacters
.assert * - EscapeControls >= ESCAPE_COUNT, "EscapeControls goes on in ControlCharacters."

;; The routine of each of <ControlCharacters>, which <RunControl> jumps through.
;; Also: CTLADR (IICREF84)
ControlRoutines:
    .word LineFeed, CursorUp, AdvanceColumns, Home, ClearToEndOfLine, ClearToEndOfWindow
    .word SetFortyColumns, SetEightyColumns, QuitVideo, TurnControlsOff, TurnControlsOn
    .word ShowPascalCursor, HidePascalCursor, SetNormalText, SetInverseText, ScrollWindowDown, ScrollWindowUp
    .word TurnMouseTextOff, HomeCursor, ClearLineFrom::Whole, TurnMouseTextOn
.assert * - ControlRoutines = 2 * CONTROL_COUNT, "A routine for each character."

;; Performs the control character in A if it is one the firmware knows, and the mode allows it: a program's, with
;; <MODE_NO_ESCAPES> set, while <MODE_CONTROLS_OFF> is clear.
;;
;; Return, line feed, backspace and the bell are the Monitor's, and performed always. X stays as it was.
;; In: A = the character
;; Also: CTLCHAR0 (IICREF84)
.proc PerformControl
    ; Overflow set asks for the mode's check.
    bit Scroll::Overflow

    ; A bvc that is not taken, which skips PerformAnyControl's clv.
    .byte OPCODE_BVC
.endproc

;; The opcode of bvc: with overflow set it is not taken, so that it skips the next byte.
OPCODE_BVC = $50

;; Performs the control character in A, whatever the mode is, for an escape sequence and for Pascal.
;; In: A = the character
;; Keeps: X
;; Also: CTLCHAR (IICREF84)
.proc PerformAnyControl
    clv
    phx
    sta ControlCharacter
    jsr ScreenOutDirect::Control

    ; The Monitor leaves a character it does not perform in A.
    cmp ControlCharacter
    bne Done
    ldx #CONTROL_COUNT - 1

    ;; Also: FNDCTL (IICREF84)
    Next:
    cmp ControlCharacters,x
    beq Found
    dex
    bpl Next

    ;; Also: CTLDONE (IICREF84)
    Done:
    plx
    rts

    ;; Also: CTLGO (IICREF84)
    Found:
    pha
    bvc Run
    lda EightyColumns::Mode
    and #MODE_CONTROLS_OFF | MODE_NO_ESCAPES
    eor #MODE_NO_ESCAPES
    beq Run

    ;; Also: CGO (IICREF84)
    Skip:
    pla
    plx
    rts

    ;; Also: CTLGO1 (IICREF84)
    Run:
    txa
    asl a
    tax
    pla
    jsr RunControl
    plx
    rts
.endproc

;; Control-E: shows Pascal's cursor.
;; Also: X_CUR_ON (IICREF84)
.proc ShowPascalCursor
    lda #MODE_CURSOR_OFF
    bra ClearVideoModeBits
.endproc

;; Control-F: hides Pascal's cursor.
;; Also: X_CUR_OFF (IICREF84)
.proc HidePascalCursor
    lda #MODE_CURSOR_OFF
    bra SetVideoModeBits
.endproc

;; Escape Control-D: turns the control characters off.
;; Also: CTLOFF (IICREF84)
.proc TurnControlsOff
    lda #MODE_CONTROLS_OFF
    bra SetVideoModeBits
.endproc

;; Escape Control-E: turns the control characters on again.
;; Also: CTLON (IICREF84)
.proc TurnControlsOn
    lda #MODE_CONTROLS_OFF
    bra ClearVideoModeBits
.endproc

;; Control-[: lets $40-$5F show as MouseText.
;; Also: MOUSON (IICREF84)
.proc TurnMouseTextOn
    lda #MODE_MOUSETEXT_OFF
    ; Falls into ClearVideoModeBits.
.endproc

;; Clears bits of <EightyColumns::Mode>.
;; In: A = the bits
;; Keeps: A, X, Y
;; Also: CLRIT (IICREF84)
.proc ClearVideoModeBits
    trb EightyColumns::Mode
    rts
.endproc

;; Control-X: shows $40-$5F as inverse capitals.
;; Also: MOUSOFF (IICREF84)
.proc TurnMouseTextOff
    lda #MODE_MOUSETEXT_OFF
    ; Falls into SetVideoModeBits.
.endproc

;; Sets bits of <EightyColumns::Mode>.
;; In: A = the bits
;; Keeps: A, X, Y
;; Also: SETIT (IICREF84)
.proc SetVideoModeBits
    tsb EightyColumns::Mode
    rts
.endproc

;; Control-Y: puts the cursor at the window's top left. The Monitor's <Home> does it too, and then clears the window.
;; Out: Y = 0
;; Also: HOMECUR (IICREF84)
.proc HomeCursor
    jsr CursorPosition::Start
    tay
    lda WindowTop
    sta CV
    jmp SetCursorLine::ToA
.endproc

;; Control-N: normal text.
;; Also: X_SO (IICREF84)
.proc SetNormalText
    jsr SetNormal
    lda #MODE_INVERSE
    bra ClearVideoModeBits
.endproc

;; Control-O: inverse text.
;; Also: X_SI (IICREF84)
.proc SetInverseText
    jsr SetInverse
    lda #MODE_INVERSE
    bra SetVideoModeBits
.endproc
