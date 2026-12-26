; retrocore: style=strict
;; The IIc video firmware's screen, $CB30-$CCBF: scrolling, clearing, the character at the cursor, the cursor itself
;; with its blinking and the key that ends it, and the cursor's column in 40 and 80 columns.
;;
;; In 80 columns, a line's even columns are in auxiliary memory and its odd ones in main memory, two columns for each
;; byte of the address. With 80STORE on, PAGE2 picks the half. <TextBase> has half the window's left edge in it, so with
;; an odd left edge the window's even columns are in main memory, and its odd ones in auxiliary memory, a byte further.

;; The columns of a 40-column line.
COLUMNS_40 = 40

;; The lines of the text screen.
SCREEN_LINES = 24

;; The first of the four text lines below mixed graphics.
MIXED_TEXT_TOP = 20

;; <Scroll>'s direction in X: down, toward the bottom of the window.
SCROLL_DOWN = 0

;; <Scroll>'s direction in X: up, toward the top of the window.
SCROLL_UP = 1

;; Control-V: scrolls the text window down a line and clears its top line.
;; Keeps: X
;; Also: SCROLLDN (IICREF84)
.proc ScrollWindowDown
    phx
    ldx #SCROLL_DOWN
    bra Scroll
.endproc

;; Control-W, and the Monitor's scroll: scrolls the text window up a line and clears its bottom line.
;; Keeps: X
;; Also: SCROLLUP (IICREF84)
.proc ScrollWindowUp
    phx
    ldx #SCROLL_UP
    ; Falls into Scroll.
.endproc

;; Scrolls the window a line, clears the line it leaves, and sets <TextBase> for the cursor's line again.
;;
;; Each line is copied from its neighbor. In 80 columns the auxiliary and the main halves are copied apart: how many
;; bytes each has depends on whether the window's left edge and its width are odd.
;; In: X = <SCROLL_UP> or <SCROLL_DOWN>, and the caller's X pushed
;; Out: X = as it was pushed
;; Entry:
;;   Overflow = an rts, whose opcode $60 makes bit set overflow
;; Also: SCROLLIT (IICREF84)
.proc Scroll
    ldy WindowWidth
    bit Columns80State
    bpl SaveWidth

    ; Half the width. Overflow is set for an odd left edge.
    sta Store80On
    tya
    lsr a
    tay
    lda WindowLeft
    lsr a
    clv
    bcc CheckRightEdge
    bit Overflow

    ;; The carry is set when just one of the left edge and the width is odd. With both even, the last byte is one less.
    ;; Also: CHKRT (IICREF84)
    CheckRightEdge:
    rol a
    eor WindowWidth
    lsr a
    bvs SaveWidth
    bcs SaveWidth
    dey

    ;; Also: GETST (IICREF84)
    SaveWidth:
    sty ScrollWidth
    lda Columns80State
    php

    ; The first line copied into: the window's top going up, its last line going down.
    lda WindowTop
    cpx #SCROLL_DOWN
    bne FirstLine
    lda WindowBottom
    dec a

    ;; Also: SETDBAS (IICREF84)
    FirstLine:
    sta ScrollLine
    jsr SetLineBase

    ;; The line that was copied from, or the first, is copied into next.
    ;; Also: SCRLIN (IICREF84)
    NextLine:
    lda TextBase
    sta ScrollBase
    lda TextBaseHigh
    sta ScrollBaseHigh
    lda ScrollLine
    cpx #SCROLL_DOWN
    bne LineBelow
    cmp WindowTop
    beq Finish
    dec a
    bra CopyLine

    ;; Also: SETUP2 (IICREF84)
    LineBelow:
    inc a
    cmp WindowBottom
    bcs Finish

    ;; Copies line A. The flags saved are negative for 80 columns, overflow for an odd left edge, and carry when the
    ;; left edge and the width add up to an odd number.
    ;; Also: SETSRC (IICREF84)
    CopyLine:
    sta ScrollLine
    jsr SetLineBase
    ldy ScrollWidth
    plp
    php
    bpl NextMain

    ; 80 columns: the auxiliary half first.
    lda Page2On
    tya
    beq FirstAuxiliary

    ;; Also: SCRLEVEN (IICREF84)
    CopyAuxiliary:
    lda (TextBase),y
    sta (ScrollBase),y
    dey
    bne CopyAuxiliary

    ;; The first byte is outside the window when its left edge is odd.
    ;; Also: SCRLFT (IICREF84)
    FirstAuxiliary:
    bvs MainHalf
    lda (TextBase),y
    sta (ScrollBase),y

    ;; The main half has no last byte with the carry set.
    ;; Also: SKPLFT (IICREF84)
    MainHalf:
    lda Page2Off
    ldy ScrollWidth
    bcs NextMain

    ;; Also: SCRLODD (IICREF84)
    CopyMain:
    lda (TextBase),y
    sta (ScrollBase),y

    ;; Also: SKPRT (IICREF84)
    NextMain:
    dey
    bpl CopyMain
    bra NextLine

    ;; Also: SCRL3 (IICREF84)
    Finish:
    jsr ClearLineFrom::Whole
    jsr VerticalTab
    plp
    plx

    ;; Also: SEV1 (IICREF84)
    Overflow:
    rts
.endproc

;; Clears the line at <TextBase> with the character in A, from column Y to the window's right edge, in 40 or 80 columns.
;; In: A = the character, Y = the column
;; Keeps: A, X
;; Also: DOCLR (IICREF84)
.proc ClearLineWith
    bit Columns80State
    bmi Fill80

    ;; Also: CLR40 (IICREF84)
    Fill40:
    sta (TextBase),y
    iny
    cpy WindowWidth
    bcc Fill40
    rts
.endproc

;; Clears columns 40-79 of the line at <TextBase> with a blank, inverse when text is, for the change to 80 columns.
;; Keeps: X
;; Also: CLRHALF (IICREF84)
.proc ClearRightHalf
    phx
    ldx #<-COLUMNS_40
    ldy #COLUMNS_40 / 2
    lda InverseMask
    and #' '
    bra Fill80::Auxiliary
.endproc

;; Fills an 80-column line with the character in A, from column Y to the window's right edge, a column at a time.
;; In: A = the character, Y = the column
;; Keeps: A, X
;; Entry:
;;   Auxiliary = goes on from an even column of the screen, with X = minus the columns to fill, Y = the byte, and the
;;     caller's X pushed
;; Also: CLR80 (IICREF84)
.proc Fill80
    phx
    pha
    tya
    pha
    sec
    sbc WindowWidth
    tax
    tya
    lsr a
    tay

    ; The carry is set for a column in main memory: an odd one, or with an odd left edge an even one. An odd one in
    ; auxiliary memory is a byte further.
    pla
    eor WindowLeft
    ror a
    bcs Start
    bpl Start
    iny

    ;; Also: CLR0 (IICREF84)
    Start:
    pla
    bcs Main

    ;; Goes on from an even column of the screen.
    ;; Also: CLR2 (IICREF84)
    Auxiliary:
    bit Page2On
    sta (TextBase),y
    bit Page2Off
    inx
    beq Done

    ;; Also: CLR1 (IICREF84)
    Main:
    sta (TextBase),y
    iny
    inx
    bne Auxiliary

    ;; Also: CLR3 (IICREF84)
    Done:
    plx
    rts
.endproc

;; Clears the flags of the keyboard and serial interrupts, for a reset: keys are no longer buffered.
;; Keeps: A, X, Y
;; Also: CLRPORT (IICREF84)
.proc ClearPortFlags
    stz Serial::KeyInterruptMode
    stz Serial::Port1InterruptMode
    rts
.endproc

;; Turns Pascal's cursor on or off, unless a program has hidden it: the character under the cursor changes between
;; normal and inverse.
;; Keeps: X
;; Also: PASINVERT (IICREF84)
.proc InvertPascalCursor
    lda EightyColumns::Mode
    and #MODE_CURSOR_OFF
    bne InvertUnderCursor::Done
    ; Falls into InvertUnderCursor.
.endproc

;; Changes the character under the cursor between normal and inverse.
;; Out: A = the character as it was
;; Keeps: X
;; Entry:
;;   Done = the return, which <InvertPascalCursor> shares
;; Also: INVERT (IICREF84)
.proc InvertUnderCursor
    jsr ReadUnderCursor
    pha
    eor #NORMAL_BIT
    jsr StoreAtCursorDirect
    pla

    ;; Also: INVX (IICREF84)
    Done:
    rts
.endproc

;; Reads the character under the cursor, in 40 or 80 columns.
;;
;; In the alternate character set, an inverse capital at $00-$1F comes as $40-$5F, which <StoreInColumn> turns back
;; while <MODE_MOUSETEXT_OFF> is set.
;; Out: A = the character
;; Keeps: X, Y
;; Also: PICKY (IICREF84)
.proc ReadUnderCursor
    phy
    jsr GetCursorColumn
    lda Columns80State
    bpl Read40
    sta Store80On
    tya
    eor WindowLeft
    ror a
    bcs HalveColumn
    lda Page2On
    iny

    ;; Also: PICK2 (IICREF84)
    HalveColumn:
    tya
    lsr a
    tay
    lda (TextBase),y
    sta Page2Off
    bra CheckCapital

    ;; Also: PICK1 (IICREF84)
    Read40:
    lda (TextBase),y

    ;; Also: PICK3 (IICREF84)
    CheckCapital:
    bit AlternateCharactersState
    bpl Done
    cmp #' ' & ASCII_BITS
    bcs Done
    ora #MOUSETEXT_BIT

    ;; Also: PICK4 (IICREF84)
    Done:
    ply
    rts
.endproc

;; Shows the cursor: <EightyColumns::CursorCharacter>, or when that is 0 the character under it in inverse.
;;
;; For a character of its own, <EightyColumns::NextCursorCharacter> gets the one that was there, for <UpdateCursor> to
;; blink with. On an inverse character the cursor is inverse, but for $FF, the older Apples' cursor.
;; Out: A = the character that was there
;; Keeps: X
;; Also: SHOWCUR (IICREF84)
.proc ShowCursor
    ldy EightyColumns::CursorCharacter
    bne Character
    bra InvertUnderCursor

    ;; Also: NOTINV (IICREF84)
    Character:
    jsr ReadUnderCursor
    pha
    sta EightyColumns::NextCursorCharacter
    tya
    iny
    beq Store
    ply
    phy
    bmi Store

    ; Inverse: bit 7 of the cursor's character goes, and without the alternate character set bit 6 too.
    lda AlternateCharactersState
    ora #ASCII_BITS
    lsr a

    ;; Also: NOTINV1 (IICREF84)
    Mask:
    and EightyColumns::CursorCharacter

    ;; Also: NOTINV2 (IICREF84)
    Store:
    jsr StoreAtCursorDirect
    pla
    rts
.endproc

;; Blinks the cursor, and looks for a key: with one it takes the cursor off the screen.
;;
;; It counts <RandomSeed> up, and changes the character at the cursor with <EightyColumns::NextCursorCharacter> each
;; time bit 4 of <RandomSeedHigh> changes. The cursor that is the character in inverse does not blink.
;;
;; From the second ROM ($00) on it keeps Y too.
;; In: A = the character under the cursor
;; Out: negative = set when there is a key, A = the key, or the character
;; Keeps: X
;; Also: UPDATE (IICREF84)
.proc UpdateCursor
    pha
    inc RandomSeed
    bne CheckKey
    lda RandomSeedHigh
    inc RandomSeedHigh
    eor RandomSeedHigh
    and #BLINK_BIT
    beq CheckKey
    lda EightyColumns::CursorCharacter
    beq CheckKey
    .if ROM_VERSION != $FF
    phy
    .endif
    jsr ReadUnderCursor
    ldy EightyColumns::NextCursorCharacter
    sta EightyColumns::NextCursorCharacter
    tya
    jsr StoreAtCursorDirect
    .if ROM_VERSION != $FF
    ply
    .endif

    ;; Also: UD2 (IICREF84)
    CheckKey:
    pla
    jsr TestKeyboard
    bpl SetCursorColumnToY::Done
    ; Falls into TakeKeyAtCursor.
.endproc

;; The bit of <RandomSeedHigh> at whose changes the cursor blinks: every 4,096th call of <UpdateCursor>.
BLINK_BIT = %00010000

;; Puts the character back that the cursor covered, and takes the key.
;;
;; From the second ROM ($00) on it keeps Y too, for which it had to move (`RestoreAndReadKey`).
;; In: A = the character
;; Out: negative = set, A = the key
;; Keeps: X
;; Also: CLRKBD (IICREF84)
.proc TakeKeyAtCursor
    .if ROM_VERSION = $FF
    jsr StoreAtCursorDirect
    jmp ReadKeyIfAny
    .else
    jmp RestoreAndReadKey

    ; Unused.
    nop
    .endif
.endproc

;; Loads the cursor's column into Y, for 40 or 80 columns, after a program may have changed it.
;;
;; A <CursorColumn> that is not the one the firmware last stored is a program's, and counts; otherwise the column is
;; <EightyColumns::CursorColumn>. One at the window's right edge or past it becomes 0.
;; Out: Y = the column
;; Keeps: A, X
;; Also: GETCUR (IICREF84)
.proc GetCursorColumn
    ldy CursorColumn
    cpy EightyColumns::LastCursorColumn
    bne CheckWindow
    ldy EightyColumns::CursorColumn

    ;; Also: GETCUR1 (IICREF84)
    CheckWindow:
    cpy WindowWidth
    bcc SetCursorColumnToY
    ldy #0
    ; Falls into SetCursorColumnToY.
.endproc

;; Sets the cursor's column to Y. In 80 columns <CursorColumn> becomes 0, so that a column a program stores there is
;; always seen as new, but for 0.
;; In: Y = the column
;; Out: Y = the column
;; Keeps: A, X
;; Entry:
;;   Done = the return, which <UpdateCursor> shares
;; Also: GETCUR2 (IICREF84)
.proc SetCursorColumnToY
    sty EightyColumns::CursorColumn
    bit Columns80State
    bpl Store
    ldy #0

    ;; Also: GETCUR3 (IICREF84)
    Store:
    sty CursorColumn
    sty EightyColumns::LastCursorColumn
    ldy EightyColumns::CursorColumn

    ;; Also: GETCURX (IICREF84)
    Done:
    rts
.endproc
