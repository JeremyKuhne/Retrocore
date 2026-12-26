; retrocore: style=strict
;; The IIc video firmware's routines for Pascal, $CEB1-$CF85, which port 3's Pascal entries go to: the screen in 80
;; columns with GOTOXY, the keyboard, and the status.
;;
;; Pascal has RAM at $D000-$FFFF, so the Monitor's ROM is switched in only around the calls to it (<SwitchRomIn>).
.scope Pascal

;; Tells whether the screen can take a character, which it always can, or whether there is a key.
;; In: A = 0 to ask about writing, 1 about reading
;; Out: carry = set when ready, X = 0, or <PASCAL_BAD_REQUEST> for any other request
;; Also: PSTATUS (IICREF84)
.proc Status
    tax
    beq Ready
    dex
    bne BadRequest
    jsr TestKeyboard
    bpl NotReady

    ;; Also: PIORDY (IICREF84)
    Ready:
    sec
    rts

    ;; Also: PSTERR (IICREF84)
    BadRequest:
    ldx #PASCAL_BAD_REQUEST

    ;; Also: PNOTRDY (IICREF84)
    NotReady:
    clc
    rts
.endproc

;; Writes the character in A: prints it, performs a control character, or takes it as a GOTOXY's column or line.
;;
;; In a GOTOXY, <CONTROL_CARET>, the column and the line each come as a character, 32 more than the number.
;; In: A = the character
;; Out: X = 0, for no error
;; Entry:
;;   RestoreMemory = brings the language card's RAM back, then shows the cursor
;;   ShowCursor = shows the cursor and returns
;;   NoError = sets X and returns
;; Also: PWRITE (IICREF84)
.proc Write
    ora #NORMAL_BIT
    tax
    jsr SetWindow::RomIn
    lda #MODE_GOTOXY
    bit EightyColumns::Mode
    bne GotoXY
    txa
    bit #CONTROL_TEST_BITS
    beq Control
    ldy EightyColumns::CursorColumn
    bit InverseMask
    bmi Store
    and #ASCII_BITS

    ;; Also: PWR1 (IICREF84)
    Store:
    jsr StoreInColumn
    iny
    sty EightyColumns::CursorColumn
    cpy WindowWidth
    bcc ShowCursor
    jsr SwitchRomIn
    jsr CursorPosition::Start
    jsr LineFeed

    ;; Also: PWRITERET (IICREF84)
    RestoreMemory:
    jsr RestoreLanguageCard

    ;; Also: PWRET (IICREF84)
    ShowCursor:
    jsr InvertPascalCursor

    ;; Also: PRET (IICREF84)
    NoError:
    ldx #0
    rts

    ;; A GOTOXY's character, in X: the column first, while <EightyColumns::GotoXYColumn> is still $FF.
    ;; Also: GETX (IICREF84)
    GotoXY:
    jsr InvertPascalCursor
    txa
    sec
    sbc #' '
    bit EightyColumns::GotoXYColumn
    bmi StoreGotoXYColumn

    ;; Also: GETY (IICREF84)
    Line:
    sta EightyColumns::CursorLine
    jsr SetLineAddress
    ldy EightyColumns::GotoXYColumn
    jsr SetCursorColumnToY
    lda #MODE_GOTOXY
    trb EightyColumns::Mode
    bra ShowCursor

    ;; Also: PCTL (IICREF84)
    Control:
    jsr InvertPascalCursor
    txa
    cmp #CONTROL_CARET | $80
    beq StartGotoXY
    jsr SwitchRomIn
    jsr PerformAnyControl
    bra RestoreMemory

    ;; Also: STARTXY (IICREF84)
    StartGotoXY:
    lda #MODE_GOTOXY
    tsb EightyColumns::Mode
    lda #$FF

    ;; Also: PSETX (IICREF84)
    StoreGotoXYColumn:
    sta EightyColumns::GotoXYColumn
    bra ShowCursor
.endproc

;; The bits that a control character has clear.
CONTROL_TEST_BITS = %01100000

;; Waits for a key.
;; Out: A = the key without bit 7, X = 0, for no error
;; Also: PASREAD (IICREF84)
.proc Read
    jsr SetWindow::RomIn

    ;; Also: GKEY (IICREF84)
    Wait:
    jsr ReadKeyIfAny
    bpl Wait
    and #ASCII_BITS
    bra Write::NoError
.endproc

;; Starts the screen for Pascal: the mode, 80 columns, and a clear screen.
;; Out: X = 0, for no error
;; Also: PINIT (IICREF84)
.proc Initialize
    lda #MODE_MOUSETEXT_OFF
    jsr StartMode
    jsr SetWindow
    jsr UseEightyColumns
    jsr Home
    bra Write::RestoreMemory
.endproc

;; Switches the ROM in, and sets the page-zero bytes that Pascal may have used: the whole screen as the window, normal
;; or inverse text by <MODE_INVERSE>, and the cursor's place.
;; Keeps: X
;; Entry:
;;   RomIn = the same without the ROM, for calls that may not need it
;; Also: PSETUP (IICREF84)
.proc SetWindow
    jsr SwitchRomIn

    ;; The same without the ROM, for calls that may not need it.
    ;; Keeps: X
    ;; Also: PSETUP2 (IICREF84)
    RomIn:
    stz WindowTop
    jsr ResetWindow
    lda #$FF
    sta InverseMask
    lda #MODE_INVERSE
    bit EightyColumns::Mode
    beq SetPlace
    lsr InverseMask

    ;; Also: PS1 (IICREF84)
    SetPlace:
    ldy EightyColumns::CursorColumn
    jsr SetCursorColumnToY
    lda EightyColumns::CursorLine
    sta CV
    ; Falls into SetLineAddress.
.endproc

;; Sets <TextBase>/<TextBaseHigh> to line A's address, as the Monitor's <BaseAddress> does: the line's bits 000abcde
;; become the address 0000 01cd e000 0000 plus 40 times ab.
;; In: A = the line, 0-23
;; Keeps: X
;; Also: PASCALC (IICREF84)
.proc SetLineAddress
    asl a
    tay
    lsr a
    lsr a
    and #%00000011
    ora #>TextPage1
    sta TextBaseHigh
    tya
    ror a
    and #%10011000

    ;; Also: PASCLC2 (IICREF84)
    AddLines:
    sta TextBase
    asl a
    asl a
    tsb TextBase
    rts
.endproc

.endscope
