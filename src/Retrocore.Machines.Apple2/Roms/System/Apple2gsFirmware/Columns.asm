; retrocore: style=strict
;; The Apple IIgs's 80-column firmware, $CC61-$CDAC: the 80-column line fill, 40 and 80 columns, MouseText on and off,
;; leaving the firmware with its hooks, the full windows, the screen converted between 40 and 80 columns, and the
;; cursor line's base.

; The cursor.

;; <CursorCharacter> for the 40-column firmware's own cursor, the checkerboard: Delete's place in the character sets.
CHECKERBOARD = $FF

; The text screen's size.

;; The first of the four text lines that mixed graphics leave showing below the graphics.
MIXED_TEXT_TOP = 20

;; Stores a character in an 80-column line's columns from Y to the window's right edge, alternating between the
;; auxiliary memory's even columns and the main memory's odd ones.
;;
;; The columns are the window's, from <WindowLeft>; an odd left edge starts the line in main memory.
;; In: A = the character, Y = the column
;; Out: carry = set
;; Keeps: A, X
;; Entry:
;;   Aux = stores from an auxiliary byte: Y = the byte, X = minus the columns to store, and the caller's X
;;     on the stack; keeps A
;; Also: CLR80 (IIETRM85)
.proc Fill80
    phx

    ; X counts the columns up to 0, and Y is the first column's byte.
    pha
    tya
    pha
    sec
    sbc WindowWidth
    tax
    tya
    lsr a
    tay

    ; The carry: the first column is odd on the screen, so in main memory. An odd left edge and an odd column put
    ; the first column's auxiliary byte one on.
    pla
    eor WindowLeft
    ror a
    bcs Start
    bpl Start
    iny

    ;; Also: CLR0 (IIETRM85)
    Start:
    pla
    bcs Main

    ;; Stores in an auxiliary byte, then in the main byte after it.
    ;; In: A = the character, Y = the byte, X = minus the columns to store, and the caller's X on
    ;;     the stack
    ;; Also: CLR2 (IIETRM85)
    Aux:
    bit Page2On
    sta (TextBase),y
    bit Page2Off
    inx
    beq Done

    ;; Also: CLR1 (IIETRM85)
    Main:
    sta (TextBase),y
    iny
    inx
    bne Aux

    ;; X back.
    Done:
    plx
    sec
    rts
.endproc

; Control: 40 and 80 columns, MouseText, and leaving the firmware.
.scope Control continued

;; Control-Q, unless the Pascal protocol is active: converts the screen to 40 columns if 80 columns are on, then
;; goes to <FinishColumns>.
;; Keeps: X
;; Entry:
;;   Convert = the same without the Pascal check: <QuitFirmware> enters here
;; Also: X_DC1 (IIEROM82, IIETRM85)
.proc Columns40
    lda EightyColumns::Mode
    bmi SetWindowTop::Done

    ;; Converts the screen to 40 columns if 80 columns are on, whether or not the Pascal protocol is active.
    ;; Also: X_DC1A (IIETRM85)
    Convert:
    jsr SetWindowTop
    bit Columns80State
    bpl FinishColumns
    jsr Columns::To40
    bcc FinishColumns               ; always: with the left edge on the screen, To40's line base adds no carry
.endproc

;; Control-R: when 80 columns are off, converts the screen to 80 columns, then goes to <FinishColumns>.
;; Keeps: X
;; Also: X_DC2 (IIEROM82, IIETRM85)
.proc Columns80
    bit Columns80State
    bmi FinishColumns
    jsr Columns::To80
    ; Falls into FinishColumns.
.endproc

;; Finishes 40 or 80 columns: the window's left edge added into the cursor's column, which 40 columns keep at 39
;; at most, the Monitor's <::CursorColumn> to match, the line's base, and the full window and its top.
;; Keeps: X
;; Also: X_DC1B (IIETRM85)
.proc FinishColumns
    lda EightyColumns::CursorColumn
    clc
    adc WindowLeft
    bit Columns80State
    bmi StoreColumn
    cmp #COLUMNS_40
    bcc StoreColumn
    lda #COLUMNS_40 - 1

    ;; The column, for the firmware and the Monitor.
    ;; Also: X_DC1C (IIETRM85)
    StoreColumn:
    sta EightyColumns::CursorColumn
    sta CursorColumn
    lda CV
    jsr RowBase
    bit Columns80State
    bpl Window40
    jsr FullWindow80                ; DO80 in Apple's listing
    bra SetWindowTop
.endproc

;; Sets the full 40-column window, below the graphics when graphics are shown.
;; Keeps: X, Y
;; Also: DO40 (IIETRM85)
.proc Window40
    jsr FullWindow40
    ; Falls into SetWindowTop.
.endproc

;; Sets the window's top line: line 0, or line 20 when graphics are shown.
;; Keeps: X, Y
;; Entry:
;;   Done = the return <Columns40> and <Columns80> share
;; Also: SETTOP (IIETRM85)
.proc SetWindowTop
    lda #0
    bit TextState
    bmi StoreTop
    lda #MIXED_TEXT_TOP

    ;; Stores the top line.
    ;; Also: DO40A (IIETRM85)
    StoreTop:
    sta WindowTop

    ;; The return <Columns40> and <Columns80> share.
    ;; Also: X_DC1RTS (IIEROM82, IIETRM85)
    Done:
    rts
.endproc

;; Control-X: MouseText off, <MODE_MOUSETEXT_OFF>.
;; Keeps: X, Y
;; Also: MOUSEOFF (IIETRM85)
.proc MouseTextOff
    lda #MODE_MOUSETEXT_OFF
    tsb EightyColumns::Mode
    rts
.endproc

;; The escape key's code as a control character, Control-[: MouseText on, <MODE_MOUSETEXT_OFF> clear.
;; Keeps: X, Y
;; Also: MOUSEON (IIETRM85)
.proc MouseTextOn
    lda #MODE_MOUSETEXT_OFF
    trb EightyColumns::Mode
    rts
.endproc

;; Control-U, unless the Pascal protocol is active: the full 40-column window, <QuitFirmware>, and the Monitor's
;; screen and keyboard hooks.
;; Keeps: X
;; Entry:
;;   SetInputHook = sets the input hook to the Monitor's <KeyboardIn>: <CharacterIo::Enter> calls it
;; Also: X_NAK (IIEROM82, IIETRM85)
.proc Quit
    lda EightyColumns::Mode
    bmi SetOutputHook::Done
    jsr Window40
    jsr QuitFirmware
    jsr SetOutputHook

    ;; Sets the input hook to the Monitor's <KeyboardIn>.
    ;; Keeps: X, Y
    ;; Also: SETKEYIN (IIETRM85)
    SetInputHook:
    lda #>KeyboardIn
    sta InputHookHigh
    lda #<KeyboardIn
    sta InputHook
    rts
.endproc

;; Sets the output hook to the Monitor's <ScreenOut>.
;; Keeps: X, Y
;; Entry:
;;   Done = the return <Quit> branches to in the Pascal protocol
;; Also: SETCOUT1 (IIETRM85)
.proc SetOutputHook
    lda #>ScreenOut
    sta OutputHookHigh
    lda #<ScreenOut
    sta OutputHook

    ;; The return <Quit> branches to in the Pascal protocol.
    ;; Also: SKRTS (IIETRM85)
    Done:
    rts
.endproc

.endscope

;; Sets the window to the whole 40-column screen: 40 columns by 24 lines from the top left.
;;
;; Out: A = 0, zero = set
;; Keeps: X, Y
;; Also: FULL40 (IIETRM85)
.proc FullWindow40
    lda #COLUMNS_40
    bne FullWindow80::Store         ; always
.endproc

;; Sets the window to the whole 80-column screen: 80 columns by 24 lines from the top left.
;;
;; Out: A = 0, zero = set
;; Keeps: X, Y
;; Entry:
;;   Store = sets the window A columns wide: <FullWindow40> enters here
;; Also: FULL80 (IIEROM82, IIETRM85)
.proc FullWindow80
    lda #COLUMNS_80

    ;; Sets the window A columns wide, 24 lines, from the top left.
    ;; In: A = the width
    ;; Also: SAVWDTH (IIETRM85)
    Store:
    sta WindowWidth
    lda #SCREEN_LINES
    sta WindowBottom
    stz WindowTop
    stz WindowLeft
    lda #0
    rts
.endproc

;; Leaves the 80-column firmware: the screen converted to 40 columns if 80 columns are on, the primary character set,
;; <MODE_INACTIVE> and the 40-column firmware's checkerboard cursor.
;;
;; Keeps: X
;; Also: QUIT (IIEROM82, IIETRM85)
.proc QuitFirmware
    bit Columns80State
    bpl Off
    jsr Control::Columns40::Convert

    ;; The primary character set, and the firmware off.
    ;; Also: QUIT2 (IIETRM85)
    Off:
    sta AlternateCharactersOff
    lda #MODE_INACTIVE
    sta EightyColumns::Mode
    .assert MODE_INACTIVE = CHECKERBOARD, "The mode and the cursor are the same byte."
    sta CursorCharacter
    rts
.endproc

; Columns: the 40/80-column conversion.
.scope Columns continued

;; The column the conversions are at: <ScrollBase>, which they borrow.
Column = ScrollBase

;; Converts the screen from 80 to 40 columns, keeping columns 0-39 of each line, then turns 80STORE and 80 columns
;; off.
;;
;; It converts from the last line up to the window's top line, then computes the cursor line's base.
;; Keeps: X
;; Also: SCRN84 (IIEROM82, IIETRM85)
.proc To40
    phx
    ldx #LAST_LINE
    sta Store80On

    ;; Also: SCR40 (IIEROM82), SCR1 (IIETRM85)
    NextLine:
    txa
    jsr RowBase
    ldy #COLUMNS_40 - 1

    ;; Column Y's byte is at Y/2: an even column's in auxiliary memory.
    ;; Also: SCR2 (IIETRM85)
    NextColumn:
    sty Column
    tya
    lsr a
    bcs Main
    bit Page2On

    ;; Also: SCR3 (IIETRM85)
    Main:
    tay
    lda (TextBase),y
    bit Page2Off
    ldy Column
    sta (TextBase),y
    dey
    bpl NextColumn
    dex
    bmi Done
    cpx WindowTop
    bcs NextLine

    ;; Turns 80STORE and 80 columns off, then goes to <Finish>.
    ;; Also: SCR40RET (IIEROM82), SCR4 (IIETRM85)
    Done:
    sta Store80Off
    sta Columns80Off
    bra Finish
.endproc

;; Converts the screen from 40 to 80 columns, spreading columns 0-39 of each line over both halves and blanking
;; columns 40-79 with <ClearRightHalf>, then turns 80 columns on.
;;
;; It converts from the last line up to the window's top line, then computes the cursor line's base.
;; Keeps: X
;; Also: SCRN48 (IIEROM82, IIETRM85)
.proc To80
    phx
    ldx #LAST_LINE

    ;; Also: SCR80 (IIEROM82), SCR5 (IIETRM85)
    NextLine:
    txa
    jsr RowBase
    ldy #0
    sta Store80On

    ;; Column Y goes to byte Y/2: an even column's in auxiliary memory.
    ;; Also: SCR6 (IIETRM85)
    NextColumn:
    lda (TextBase),y
    sty Column                      ; SCR8 in Apple's listing
    pha
    tya
    lsr a
    bcs Main
    sta Page2On

    ;; Also: SCR7 (IIETRM85)
    Main:
    tay
    pla
    sta (TextBase),y
    sta Page2Off
    ldy Column
    iny
    cpy #COLUMNS_40
    bcc NextColumn
    jsr ClearRightHalf
    dex
    bmi Done
    cpx WindowTop
    bcs NextLine

    ;; Turns 80 columns on.
    ;; Also: SCR80RET (IIEROM82), SCR9 (IIETRM85)
    Done:
    sta Columns80On
    ; Falls into Finish.
.endproc

;; Finishes a conversion: computes the cursor line's base and takes X back from the stack, where <To40> and <To80>
;; push it.
;; Keeps: Y
;; Also: SCRNRET (IIEROM82, IIETRM85)
.proc Finish
    jsr LineBase
    plx
    rts
.endproc

.endscope

;; Computes the base of the cursor's line, the Monitor's <CV>, which it copies to <EightyColumns::CursorLine>.
;;
;; It adds the window's left edge, halved in 80 columns, where each byte of a half holds two columns.
;; Apple calls it VTAB, and the entry VTABZ: names left out of Also: because they are the Monitor's
;; <VerticalTab> and <SetLineBase>.
;; In: CV = the line
;; Out: TextBase/TextBaseHigh = the line's base, A = its low byte
;; Keeps: X, Y
;; Entry:
;;   Row = computes the base of line A
.proc LineBase
    lda CV
    sta EightyColumns::CursorLine

    ;; Computes the base of line A, with the window's left edge.
    ;; In: A = the line
    ;; Also: BASCALC2 (IIEROM82)
    Row:
    jsr RowBase
    lda WindowLeft
    bit Columns80State
    bpl AddLeft
    lsr a

    ;; Also: BASCLC3 (IIEROM82), VTAB40 (IIETRM85)
    AddLeft:
    clc
    adc TextBase
    sta TextBase
    rts                             ; VTABX in Apple's listing
.endproc
