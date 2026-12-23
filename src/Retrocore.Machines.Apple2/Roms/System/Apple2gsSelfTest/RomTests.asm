; retrocore: style=strict
;; The tests of the ROM, of the clock and of the shadowing ($79E7-$7B0A).

;; Test 1: the sum of banks $FE and $FF, 16 bits at a time and with each carry added, is <ROM_SUM>. Tests the low memory
;; first, since the test needs it.
;; Out: carry = set for a wrong sum
;; Out: TestCode, TestDetail = the sum
.proc RomTest
    jsr TestLowMemory
    rep #%00110000
    .a16
    .i16
    bcs BadRam
    stz SumPointer
    pea $FEFE
    plb
    plb
    ldy #$FFFF
    jsr SumWords
    phk
    plb
    ldy #$FFFF
    jsr SumWords::Continue
    cmp #ROM_SUM
    bne BadRom
    clc
    rtl

    ;; Gives the sum, and puts "RM" on the third line, which <ClearTextPage> clears again at once.
    BadRom:
    sta l:TestCode
    lda #('R' | $80) | ('M' | $80) << 8
    sta l:RomMessage
    sec
    rtl

    ;; The low memory is bad. <TestLowMemory> never comes back with that.
    BadRam:
    lda #1
    sta TestDetail2
    sta TestCode
    sec
    rtl
.endproc
.a8
.i8

;; Adds up words from the last to the first, with each carry in the next sum.
;; In: Y = the last byte's offset, SumPointer = the first byte's address, DBR = its bank
;; In: A, X, Y = 16 bits wide
;; Out: A = the sum
;; Entry: SumWords::Continue
.proc SumWords
    .a16
    .i16
    lda #0
    clc

    ;; Goes on with a sum in A, and the carry.
    Continue:
    dey

    ;; The next word.
    NextWord:
    adc (SumPointer),y
    dey
    beq Last
    dey
    bne NextWord

    ;; The word at the start.
    Last:
    adc (SumPointer),y
    rts
.endproc
.a8
.i8

;; Test 7: sets the clock to 32 times, each with only one bit set, and reads each back. When all are right the true time
;; comes back, without the time that the test took.
;; Out: carry = set for an error, without a code
.proc ClockTest
    pea .bankbyte(ClockTime) * $0101
    plb
    plb
    jsl ReadTimeVector
    rep #%00110000
    .a16
    .i16
    lda a:ClockTime
    sta a:SavedTime
    lda a:ClockTime + 2
    sta a:SavedTime + 2
    lda #1
    sta a:ClockNewTime
    stz a:ClockNewTime + 2

    ;; The next time. A second try is for a clock that went on between the two.
    NextTime:
    jsr SetAndReadClock
    beq CheckHigh
    jsr SetAndReadClock
    bne Bad

    ;; The high word.
    CheckHigh:
    lda ClockTime + 2
    cmp a:ClockNewTime + 2
    bne Bad
    clc
    rol a:ClockNewTime
    rol a:ClockNewTime + 2
    bcc NextTime
    lda a:SavedTime
    sta a:ClockNewTime
    lda a:SavedTime + 2
    sta a:ClockNewTime + 2
    sep #%00110000
    .a8
    .i8
    jsl WriteTimeVector
    clc
    rtl

    ;; The clock gave another time.
    Bad:
    sec
    rtl
.endproc

;; Sets the clock to <ClockNewTime> and reads it.
;; Out: A, X, Y = 16 bits wide, zero flag = set when the low word is right
.proc SetAndReadClock
    sep #%00110000
    jsl WriteTimeVector
    jsl ReadTimeVector
    rep #%00110000
    .a16
    .i16
    lda a:ClockTime
    cmp a:ClockNewTime
    rts
.endproc
.a8
.i8

;; Test 10: writes to text page 1 in banks $00 and $01 go to banks $E0 and $E1 too, until <SHADOW_TEXT_PAGE_1_OFF> stops
;; them.
;;
;; It ends with RTS, though <RunTest> calls it from bank $FF with a JSL: the bank stays on the stack, which <NextTest>
;; empties.
;; Out: carry = set for an error, without a code
.proc ShadowTest
    stz ShadowRegister
    rep #%00110000
    .a16
    .i16
    lda #TextPage1
    sta TextPointer
    stz TextPointer + 2

    ; Both banks get $5A, and so do banks $E0 and $E1.
    lda #$5A5A
    jsr FillTextPage
    inc TextPointer + 2
    jsr FillTextPage
    sep #%00100000
    .a8
    lda #SHADOW_TEXT_PAGE_1_OFF
    sta ShadowRegister
    rep #%00010000

    ; Then they get $A5 alone.
    lda #$A5
    sta ShadowValue
    jsr FillTextPage
    dec TextPointer + 2
    jsr FillTextPage
    jsr CheckTextPage
    bcs Finish
    inc TextPointer + 2
    jsr CheckTextPage
    bcs Finish

    ; Banks $E0 and $E1 still have $5A.
    lda #$5A
    sta ShadowValue
    lda #$E0
    sta TextPointer + 2
    jsr CheckTextPage
    bcs Finish
    inc TextPointer + 2
    jsr CheckTextPage

    ;; Has the shadowing on again. The carry is set for an error.
    Finish:
    sep #%00110000
    .i8
    stz ShadowRegister
    rts
.endproc

;; Fills text page 1 of a bank, or the even bytes of it when A is 8 bits wide.
;; In: A = the value, TextPointer = the page, X, Y = 16 bits wide
.proc FillTextPage
    .i16
    ldy #0

    ;; The next word.
    NextWord:
    sta [TextPointer],y
    iny
    iny
    cpy #TEXT_PAGE_SIZE
    bne NextWord
    rts
.endproc
.i8

;; Compares the even bytes of text page 1 of a bank.
;; In: ShadowValue = the value, TextPointer = the page, A = 8 bits, X, Y = 16 bits wide
;; Out: carry = set when one is another
.proc CheckTextPage
    .i16
    ldy #0

    ;; The next even byte.
    NextByte:
    lda [TextPointer],y
    cmp ShadowValue
    bne Bad
    iny
    iny
    cpy #TEXT_PAGE_SIZE
    bne NextByte
    clc
    rts

    ;; The byte is another.
    Bad:
    sec
    rts
.endproc
.i8
