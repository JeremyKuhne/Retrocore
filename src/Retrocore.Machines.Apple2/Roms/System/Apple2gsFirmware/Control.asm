; retrocore: style=strict
;; The Apple IIgs's 80-column firmware, $CA7C-$CC60: the control characters: performing one, the handlers and their
;; tables, scrolling and clearing.

; The video.

;; <InverseMask> for normal text.
TEXT_NORMAL = $FF

;; <InverseMask> for inverse text in 80 columns: the alternate characters' inverse codes have bit 7 clear.
TEXT_INVERSE = $7F

; The macros that build the control characters' handler tables.

;; One control code's handler, for <Control::HandlersLow> and <Control::HandlersHigh>: its address minus one, split
;; into a low byte and a page whose bit 7 is replaced by the flags.
;; Parameters:
;;   code = the control code
;;   handler = the routine, in a page from $80 up
;;   flags = <Control::RUNS_WHEN_DISABLED>, or 0
.macro ControlHandler code, handler, flags
    .assert >(handler - 1) >= $80, "A control handler's page must have bit 7 set."
    .ident(.sprintf("CONTROL_LOW_%d", code)) = <(handler - 1)
    .ident(.sprintf("CONTROL_HIGH_%d", code)) = (>(handler - 1) & $7F) | flags
.endmacro

;; A control code without a handler.
;; Parameters:
;;   code = the control code
.macro NoControlHandler code
    .ident(.sprintf("CONTROL_LOW_%d", code)) = 0
    .ident(.sprintf("CONTROL_HIGH_%d", code)) = 0
.endmacro

;; The control characters the 80-column firmware performs, $00-$1F with bit 7 clear: <Control::Perform> runs a
;; code's handler through the tables <Control::HandlersLow> and <Control::HandlersHigh> (the handler's address minus
;; one, split into its low byte and its page), and the handlers move the cursor, ring the bell, clear, scroll, set the
;; video, the cursor and the 40 or 80 columns, and quit the firmware.
;;
;; BASIC's output, Pascal's write and escape mode perform their codes here. Other code calls many handlers directly,
;; as the firmware's 80-column functions call <Control::ScrollUp> and <Control::ClearToEndOfLine>.
;; <Control::PerformUnlessDisabled> skips the codes without <Control::RUNS_WHEN_DISABLED> while escape mode or
;; escape Control-D turns them off, and Control-E, Control-F, Control-X and Control-[ show and hide Pascal's cursor
;; and turn MouseText off and on.
.scope Control

;; The first control code with a handler, Control-E: <Control::HandlersLow> starts there.
FIRST_CODE = CONTROL_E

;; How many control codes there are, $00-$1F.
CODE_COUNT = 32

;; In <Control::HandlersHigh>: the handler runs even while <MODE_CONTROLS_OFF> or <MODE_ESCAPES> turns the control
;; characters off. It takes the place of the handler's page's bit 7.
RUNS_WHEN_DISABLED = $80

;; Performs a control character for BASIC's output: as <Control::Perform>, but while <MODE_CONTROLS_OFF> or
;; <MODE_ESCAPES> is set only the codes with <Control::RUNS_WHEN_DISABLED>.
;; In: A = the code, $00-$1F
;; Out: carry = clear when a handler ran, set when the code has none or is off
;; Keeps: A, Y
;; Also: CTLCHAR0 (IIETRM85)
.proc PerformUnlessDisabled
    ; Overflow set: the mode decides.
    sep #%01000000
    ; A bvc, never taken: it skips Perform's clv.
    .byte $50
    ; Falls into Perform.
.endproc

;; Performs a control character at the firmware's cursor, through its handler in <Control::HandlersLow> and
;; <Control::HandlersHigh>; a 0 in <Control::HandlersHigh> means no handler.
;; In: A = the code, $00-$1F
;; Out: carry = clear when a handler ran, set when the code has none
;; Keeps: A, Y
;; Also: CTLCHAR (IIEROM82, IIETRM85)
.proc Perform

    ;; The code, then the handler's page while the mode is checked: <EightyColumns::SavedTextBase>, borrowed.
    Code = EightyColumns::SavedTextBase

    clv
    sta Code
    pha
    phy
    ldy Code
    cpy #FIRST_CODE
    bcc NotHandled
    lda a:HandlersHigh,y
    beq NotHandled

    ; Overflow clear, or a code that always runs: the handler; otherwise only when the mode allows.
    bvc Handle
    bmi Handle
    sta Code
    lda EightyColumns::Mode
    and #MODE_ESCAPES | MODE_CONTROLS_OFF
    beq Reload

    ;; No handler, or the control characters are off: the carry set.
    ;; Also: CTLCHARX (IIEROM82, IIETRM85)
    NotHandled:
    sec
    bcs Done

    ; The page back.
    ;; Also: CTLGO (IIETRM85)
    Reload:
    lda Code

    ;; Runs the handler, with its page's bit 7 back, then the carry clear.
    ;; Also: CTLGO0 (IIETRM85)
    Handle:
    ora #RUNS_WHEN_DISABLED
    jsr Jump
    clc

    ;; Y and A back.
    ;; Also: CTLRET (IIEROM82, IIETRM85)
    Done:
    ply
    pla
    rts
.endproc

;; Goes to the handler of control code Y: pushes its page from A and its low byte minus one from
;; <Control::HandlersLow>, and returns into it.
;; In: A = the handler's page, Y = the code, <Control::FIRST_CODE> or above
;; Also: CTLXFER (IIEROM82, IIETRM85)
.proc Jump
    pha
    lda a:HandlersLow - FIRST_CODE,y
    pha
    rts
.endproc

;; Control-E: shows Pascal's cursor, clearing <MODE_CURSOR_OFF>; outside Pascal it does nothing.
;; Keeps: X, Y
;; Entry:
;;   StoreMode = stores A as the mode; <Control::CursorOff> branches here
;;   Done = returns; <Control::CursorOff> branches here
;; Also: X_CUR_ON (IIETRM85)
.proc CursorOn
    lda EightyColumns::Mode
    bpl Done
    and #<~MODE_CURSOR_OFF

    ;; Stores A as the mode.
    StoreMode:
    sta EightyColumns::Mode

    ;; Returns.
    ;; Also: CURON_X (IIETRM85)
    Done:
    rts
.endproc

;; Control-F: hides Pascal's cursor, setting <MODE_CURSOR_OFF>; outside Pascal it does nothing.
;; Keeps: X, Y
;; Also: X_CUR_OFF (IIETRM85)
.proc CursorOff
    lda EightyColumns::Mode
    bpl CursorOn::Done
    ora #MODE_CURSOR_OFF
    ; Always: the mode is not 0 now.
    bne CursorOn::StoreMode
.endproc

;; Control-G: rings the bell, with ROM in the language card area for the Monitor's <Apple2gsMonitor:RingBell::Always>.
;; Keeps: X
;; Also: X_BELL (IIEROM82, IIETRM85)
.proc Bell
    lda StateRegister
    pha
    ora #STATE_LANGUAGE_CARD_ROM
    sta StateRegister
    jsr RingBell
    pla
    sta StateRegister
    rts
.endproc

;; Control-H: moves the cursor left; from the first column, to the last of the line above, or of the same line on
;; the window's top line.
;; Also: X_BS (IIEROM82, IIETRM85)
.proc Left
    dec EightyColumns::CursorColumn
    bpl Done
    lda WindowWidth
    sta EightyColumns::CursorColumn
    dec EightyColumns::CursorColumn
    jsr Up

    ;; Returns.
    ;; Also: BSDONE (IIEROM82, IIETRM85)
    Done:
    rts
.endproc

;; Control-M: a carriage return: the cursor to the first column and, outside Pascal, down a line.
;; Also: X_CR (IIEROM82, IIETRM85)
.proc CarriageReturn
    stz EightyColumns::CursorColumn
    lda EightyColumns::Mode
    bpl LineFeed

    ; Returns.
    ;; Also: X_CRRET (IIEROM82, IIETRM85)
    Done:
    rts
.endproc

;; Control-Y: homes the cursor, to the window's top line and the first column.
;; Also: X_EM (IIEROM82, IIETRM85)
.proc Home
    lda WindowTop
    sta CV
    stz EightyColumns::CursorColumn
    jmp LineBase
.endproc

;; Control-\: moves the cursor right, to the next line's start at the window's right edge, or in Pascal to its own
;; line's start.
;; Also: X_FS (IIEROM82, IIETRM85)
.proc Right
    inc EightyColumns::CursorColumn
    lda EightyColumns::CursorColumn
    cmp WindowWidth
    bcc Done
    jsr CarriageReturn

    ; Returns.
    ;; Also: X_FSRET (IIEROM82, IIETRM85)
    Done:
    rts
.endproc

;; Control-_: moves the cursor up a line, unless it is on the window's top line.
;; Also: X_US (IIEROM82, IIETRM85)
.proc Up
    lda WindowTop
    cmp CV
    bcs StoreVideo::Done
    dec CV
    jmp LineBase
.endproc

;; Control-N: normal text, and in Pascal <MODE_INVERSE> cleared.
;; Keeps: X
;; Also: X_SO (IIEROM82, IIETRM85)
.proc Normal
    lda EightyColumns::Mode
    bpl SetNormal
    and #<~MODE_INVERSE

    ;; The normal mask.
    ;; Also: X_SO1 (IIETRM85)
    SetNormal:
    ldy #TEXT_NORMAL
    ; Always: the mask is not 0.
    bne StoreVideo
.endproc

;; Control-O: inverse text, and in Pascal <MODE_INVERSE> set.
;; Keeps: X
;; Also: X_SI (IIEROM82, IIETRM85)
.proc Inverse
    lda EightyColumns::Mode
    bpl SetInverse
    ora #MODE_INVERSE

    ;; The inverse mask.
    ;; Also: X_SI1 (IIETRM85)
    SetInverse:
    ldy #TEXT_INVERSE
    ; Falls into StoreVideo.
.endproc

;; Stores the mode and <InverseMask>.
;; In: A = the mode, Y = the mask
;; Keeps: X
;; Entry:
;;   Done = returns; <Control::Up> branches here
;; Also: STUFFINV (IIEROM82, IIETRM85)
.proc StoreVideo
    sta EightyColumns::Mode
    sty InverseMask

    ;; Returns.
    ;; Also: X_USRET (IIETRM85)
    Done:
    rts
.endproc

;; Control-^: makes the next character printed the cursor.
;; Out: OutputState = <TAKE_CURSOR>
;; Keeps: X, Y
.proc TakeCursor
    lda #TAKE_CURSOR
    sta OutputState
    rts
.endproc

; The handler tables.

    ControlHandler CONTROL_E, CursorOn, 0                           ; Pascal: show the cursor
    ControlHandler CONTROL_F, CursorOff, 0                          ; Pascal: hide the cursor
    ControlHandler CONTROL_G, Bell, RUNS_WHEN_DISABLED              ; bell
    ControlHandler CONTROL_H, Left, RUNS_WHEN_DISABLED              ; left
    NoControlHandler $09
    ControlHandler CONTROL_J, LineFeed, RUNS_WHEN_DISABLED          ; down (line feed)
    ControlHandler CONTROL_K, ClearToEndOfWindow, 0                           ; clear to the end of the window
    ControlHandler CONTROL_L, HomeAndClear, 0                          ; home and clear the window
    ControlHandler CONTROL_M, CarriageReturn, RUNS_WHEN_DISABLED    ; return
    ControlHandler CONTROL_N, Normal, 0                             ; normal text
    ControlHandler CONTROL_O, Inverse, 0                            ; inverse text
    NoControlHandler $10
    ControlHandler CONTROL_Q, Columns40, 0                           ; 40 columns
    ControlHandler CONTROL_R, Columns80, 0                           ; 80 columns
    NoControlHandler $13
    NoControlHandler $14
    ControlHandler CONTROL_U, Quit, 0                             ; quit the 80-column firmware
    ControlHandler CONTROL_V, ScrollDown, 0                         ; scroll down
    ControlHandler CONTROL_W, ScrollUp, 0                         ; scroll up
    ControlHandler CONTROL_X, MouseTextOff, 0                           ; MouseText off
    ControlHandler CONTROL_Y, Home, 0                               ; home the cursor
    ControlHandler CONTROL_Z, ClearLine, 0                          ; clear the line
    ControlHandler CONTROL_ESCAPE, MouseTextOn, 0                       ; MouseText on
    ControlHandler CONTROL_BACKSLASH, Right, 0                      ; right
    ControlHandler CONTROL_RIGHT_BRACKET, ClearToEndOfLine, 0               ; clear to the end of the line
    ControlHandler CONTROL_CARET, TakeCursor, RUNS_WHEN_DISABLED    ; the next character becomes the cursor
    ControlHandler CONTROL_UNDERSCORE, Up, 0                        ; up

;; The handlers' low bytes, less one, from <Control::FIRST_CODE>. The last five of them, the low bytes for
;; Control-[ to Control-_, are <Control::HandlersHigh>' first bytes.
;; Also: CTLADL (IIEROM82, IIETRM85)
HandlersLow:
.repeat CODE_COUNT - 2 * FIRST_CODE, index
    .byte .ident(.sprintf("CONTROL_LOW_%d", FIRST_CODE + index))
.endrepeat

;; The handlers' pages, with <Control::RUNS_WHEN_DISABLED> for bit 7, for codes $00-$1F; 0 means no handler. The
;; first <Control::FIRST_CODE> bytes, for codes without handlers, are never read as pages: they end
;; <Control::HandlersLow>.
;; Also: CTLADH (IIEROM82, IIETRM85)
HandlersHigh:
.repeat FIRST_CODE, index
    .byte .ident(.sprintf("CONTROL_LOW_%d", CODE_COUNT - FIRST_CODE + index))
.endrepeat
.repeat CODE_COUNT - FIRST_CODE, index
    .byte .ident(.sprintf("CONTROL_HIGH_%d", FIRST_CODE + index))
.endrepeat

;; Control-V: scrolls the window down a line.
;; Also: SCROLLDN (IIEROM82, IIETRM85)
.proc ScrollDown
    ; Y = 0: down. Always: Y is 0.
    ldy #0
    beq Scroll
.endproc

;; Control-J: moves the cursor down a line, scrolling the window up from its bottom line.
;; Also: X_LF (IIEROM82, IIETRM85)
.proc LineFeed
    inc CV
    lda CV
    sta EightyColumns::CursorLine
    cmp WindowBottom
    bcs AtBottom
    jmp LineBase::Row

    ;; Below the window: back to its bottom line, then the window scrolled up.
    ;; Also: X_LF2 (IIEROM82, IIETRM85)
    AtBottom:
    dec EightyColumns::CursorLine
    dec CV
    ; Falls into ScrollUp.
.endproc

;; <Scroll>'s direction in Y: down, toward the bottom of the window.
SCROLL_DOWN = 0

;; <Scroll>'s direction in Y: up, toward the top of the window.
SCROLL_UP = 1

;; Control-W: scrolls the window up a line and clears its bottom line.
;; Keeps: X
;; Also: SCROLLUP (IIEROM82, IIETRM85)
.proc ScrollUp
    ldy #SCROLL_UP
    ; Falls into Scroll.
.endproc

;; Scrolls the window a line at the fast speed (<ScrollLines>).
;; In: Y = <SCROLL_UP> or <SCROLL_DOWN>
;; Keeps: X
.proc Scroll
    lda SpeedRegister
    pha
    ora #SPEED_FAST
    sta SpeedRegister
    jsr ScrollLines
    pla
    sta SpeedRegister
    rts
.endproc

;; Scrolls the window a line, clears the line it leaves empty, and computes the cursor line's base.
;;
;; Each line is copied from its neighbor. In 80 columns the auxiliary and main halves of each line are copied
;; apart, with <WindowWidth> set for the while to the bytes of a half, which depend on whether <WindowLeft> and the
;; width are odd.
;; In: Y = <SCROLL_UP> or <SCROLL_DOWN>
;; Keeps: X
;; Also: SCROLL1 (IIEROM82), SCROLLIT (IIETRM85)
.proc ScrollLines

    ;; The direction, kept in <EightyColumns::SavedTextBase>, which the scroll borrows.
    ScrollDirection = EightyColumns::SavedTextBase

    phx
    sty ScrollDirection
    lda WindowWidth
    pha
    bit Columns80State
    bpl Direction

    ; 80 columns: 80STORE on, and the half width. Overflow is set when the window's left edge is odd.
    sta Store80On
    lsr a
    tax
    lda WindowLeft
    lsr a
    clv
    bcc OddLeft
    sep #%01000000

    ;; The half width is one less when the left edge and the width are both even.
    ;; Also: CHKRT (IIETRM85)
    OddLeft:
    rol a
    eor WindowWidth
    lsr a
    bvs SetWidth
    bcs SetWidth
    dex

    ;; Also: GETST (IIETRM85)
    SetWidth:
    stx WindowWidth
    lda Columns80State

    ;; Keeps the flags for each line: negative = 80 columns, and in 80 columns overflow = an odd left edge and carry =
    ;; an odd left edge plus width. Then the first line copied into: the window's top going up, its bottom line going
    ;; down.
    ;; Also: GETST1 (IIETRM85)
    Direction:
    php
    ldx WindowTop
    tya
    bne FirstLine
    ldx WindowBottom
    dex

    ;; Also: SETDBAS (IIETRM85)
    FirstLine:
    txa
    jsr LineBase::Row

    ;; The line just computed is the next one copied into.
    ;; Also: SCRLIN (IIETRM85)
    NextLine:
    lda TextBase
    sta ScrollBase
    lda TextBaseHigh
    sta ScrollBaseHigh
    lda ScrollDirection
    beq Down

    ; Up: the line below, until the window's bottom.
    inx
    cpx WindowBottom
    bcs Finish

    ;; The line copied from.
    ;; Also: SETSRC (IIETRM85)
    SourceLine:
    txa
    jsr LineBase::Row
    ldy WindowWidth
    plp
    php
    bpl NextMain

    ; 80 columns: the auxiliary half first.
    lda Page2On
    tya
    beq AuxColumn0

    ;; Also: SCRLEVEN (IIETRM85)
    CopyAux:
    lda (TextBase),y
    sta (ScrollBase),y
    dey
    bne CopyAux

    ;; Byte 0 of the auxiliary half, which is outside the window when its left edge is odd.
    ;; Also: SCRLFT (IIETRM85)
    AuxColumn0:
    bvs MainHalf
    lda (TextBase),y
    sta (ScrollBase),y

    ;; Then the main half, one byte shorter when the left edge plus the width is odd.
    ;; Also: SKPLFT (IIETRM85)
    MainHalf:
    lda Page2Off
    ldy WindowWidth
    bcs NextMain

    ;; The main half's bytes.
    ;; Also: SCRLODD (IIETRM85)
    CopyMain:
    lda (TextBase),y
    sta (ScrollBase),y

    ;; The next byte of the main half.
    ;; Also: SKPRT (IIETRM85)
    NextMain:
    dey
    bpl CopyMain
    bmi NextLine                    ; always

    ;; Down: the line above, until the window's top.
    ;; Also: SCRLDN (IIETRM85)
    Down:
    dex
    cpx WindowTop
    bpl SourceLine

    ;; The width back, the empty line cleared, the cursor line's base, and X back.
    ;; Also: SCRLL3 (IIETRM85)
    Finish:
    plp
    pla
    sta WindowWidth
    jsr ClearLine
    jsr LineBase
    plx
    rts
.endproc

;; Control-K: clears from the cursor to the end of its line, then each line below it in the window.
;; Keeps: X
;; Also: X_VT (IIEROM82, IIETRM85)
.proc ClearToEndOfWindow
    jsr ClearToEndOfLine
    lda CV
    pha
    bpl CheckLine                   ; always: the line is 0-23

    ;; One line below.
    ;; Also: X_VTLOOP (IIEROM82, IIETRM85)
    NextLine:
    jsr LineBase::Row
    jsr ClearLine

    ;; Also: X_VTNEXT (IIEROM82, IIETRM85)
    CheckLine:
    inc CV
    lda CV
    cmp WindowBottom
    bcc NextLine

    ; The cursor's line back.
    pla
    sta CV
    jmp LineBase
.endproc

;; Control-L: homes the cursor and clears the window.
;; Keeps: X
;; Also: X_FF (IIEROM82, IIETRM85)
.proc HomeAndClear
    jsr Home
    bra ClearToEndOfWindow
.endproc

;; Control-Z: clears the cursor's line across the window.
;; Out: carry = set
;; Keeps: X
;; Also: X_SUB (IIEROM82, IIETRM85)
.proc ClearLine
    ldy #0
    beq ClearLineFrom               ; always
.endproc

;; Control-]: clears from the cursor to the end of its line.
;; Out: carry = set
;; Keeps: X
;; Also: X_GS (IIEROM82, IIETRM85)
.proc ClearToEndOfLine
    ldy EightyColumns::CursorColumn
    ; Falls into ClearLineFrom.
.endproc

;; Stores blanks from column Y to the window's right edge: $A0, or $20 when <InverseMask> says inverse. In 80
;; columns <Fill80> stores them.
;;
;; In 40 columns it stores the first blank before it compares, so it stores one at Y even when Y is at the edge
;; or past it.
;; In: Y = the column
;; Out: carry = set
;; Keeps: X
;; Entry:
;;   Store40 = the 40-column loop, with A = the blank: the firmware's 40-column clearing jumps here
;; Also: X_GSEOLZ (IIEROM82, IIETRM85)
.proc ClearLineFrom
    lda InverseMask
    and #NORMAL_BIT
    ora #' ' ^ NORMAL_BIT
    bit Columns80State
    bmi Fill80

    ;; Stores the blank in A from column Y to the window's right edge, in 40 columns.
    ;; In: A = the blank, Y = the column
    ;; Also: CLR40 (IIETRM85)
    Store40:
    sta (TextBase),y
    iny
    cpy WindowWidth
    bcc Store40
    rts
.endproc

.endscope

;; The 80-column firmware's 40/80-column conversion: the screen converted between 40 and 80 columns, a line at a
;; time, when Control-Q or Control-R changes the width or the firmware quits.
;;
;; In 80 columns a line's even columns are in auxiliary memory and its odd ones in main memory, each half at byte
;; column/2, so <Columns::To80> spreads each 40-column line over both halves and blanks columns 40-79 with
;; <Columns::ClearRightHalf>, and <Columns::To40> gathers columns 0-39 back into main memory. Both end in
;; <Columns::Finish>, which computes the cursor line's base.
.scope Columns

;; Blanks columns 40-79 of the 80-column line at <TextBase>, through <Fill80>: normal blanks, or inverse ones when
;; <InverseMask> says so.
;; Out: carry = set
;; Keeps: X
;; Also: CLRHALF (IIEROM82, IIETRM85)
.proc ClearRightHalf
    phx
    ldx #<-COLUMNS_40
    ldy #COLUMNS_40 / 2
    lda InverseMask
    and #NORMAL_BIT | (' ' ^ NORMAL_BIT)
    bra Fill80::Aux
.endproc

.endscope
