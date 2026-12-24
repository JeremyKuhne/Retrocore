; retrocore: style=strict
;; The time that the Control Panel shows each second, and the screen holes that it saves.

;; Prints the time on the screens that show it: <SecondVector> comes here for the clock's interrupt while the Control
;; Panel runs.
;; Out: carry = clear, as the interrupt is dealt with
.proc ShowTimeEachSecond
.if ROM_VERSION = 0
    sep #%01000000
    jsr RestoreScreenHoles::Copy
    rep #%00110000
    .a16
    .i16
    lda TextBase
    pha
    lda CursorColumn
    pha
    sep #%00110000
    .a8
    .i8
.else
    jsr SaveScreenHoles
    pei (TextBase)
    pei (CursorColumn)
.endif
    ldx Panel::Screen
.if ROM_VERSION = 3
    bmi RestoreCursor
.endif
    lda l:FIRMWARE_BANK + ScreenFlags,x
    asl a
    asl a
    bpl RestoreCursor
    stz EightyColumns::LastCursorColumn
    lda InverseMask
    pha
    jsr SetNormalText
    jsr PrintTimeAndFrame
    pla
    bmi RestoreCursor
    jsr SetInverse

    ;; Puts the cursor and the screen holes back.
    RestoreCursor:
    rep #%00110000
    .a16
    .i16
    pla
    sta CursorColumn
    pla
    sta TextBase
    sep #%00110000
    .a8
    .i8
.if ROM_VERSION = 0
    clv
    jsr RestoreScreenHoles::Copy
.else
    jsr RestoreScreenHoles
.endif
    stz VgcInterruptsOff
    clc
    rtl
.endproc

.if ROM_VERSION != 0
;; Saves sixteen of text page one's screen holes in page zero, slot 0's and slot 3's: $0478, $04F8 and the same in the
;; pages up to $07F8, and the four pairs that start at $047B.
;;
;; The branch before <RestoreScreenHoles> is never taken, and takes its clv as an operand.
.proc SaveScreenHoles
    sep #%01000000
    .byte BVC_OPCODE
    ; Falls into RestoreScreenHoles.
.endproc
.endif

;; Puts back the saved screen holes: sixteen of text page one's, slot 0's and slot 3's. They are at $0478, $04F8 and the
;; same places in the pages up to $07F8, and in the four pairs that start at $047B. ROM 00 always comes in at `Copy`.
;; Entry:
;;   Copy = saves them with the overflow flag set, and puts them back with it clear
.proc RestoreScreenHoles
.if ROM_VERSION != 0
    clv
.endif

    ;; Saves them with the overflow flag set, and puts them back with it clear.
    Copy:
    ldx #0
    ldy #<HOLES_SLOT_0

    ;; Copies the holes of a slot.
    NextSlot:
    lda #>HOLES_SLOT_0
    sty Panel::HolePointer

    ;; Copies the two of a page.
    NextPage:
    sta Panel::HolePointer + 1
    ldy #0
    bvc PutBackFirst
    lda (Panel::HolePointer),y
    sta Panel::SavedHoles,x
    bra Second

    ;; Puts the first one back.
    PutBackFirst:
    lda Panel::SavedHoles,x
    sta (Panel::HolePointer),y

    ;; Goes on to the second.
    Second:
    inx
    ldy #$80
    bvc PutBackSecond
    lda (Panel::HolePointer),y
    sta Panel::SavedHoles,x
    bra Next

    ;; Puts the second one back.
    PutBackSecond:
    lda Panel::SavedHoles,x
    sta (Panel::HolePointer),y

    ;; Goes on to the next page.
    Next:
    inx
    lda Panel::HolePointer + 1
    inc a
    cmp #$08
    bcc NextPage
    ldy #<EightyColumns::LastCursorColumn
    cpy Panel::HolePointer
    bne NextSlot
    rts
.endproc

;; The first screen hole, slot 0's in page four.
HOLES_SLOT_0 = $0478
