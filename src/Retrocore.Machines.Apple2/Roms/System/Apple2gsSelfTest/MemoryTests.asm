; retrocore: style=strict
;; The RAM's test ($74AC-$7641).

;; Test 2: the RAM of banks $00, $01, $E0 and $E1, but not the added memory. The screen shows the high-resolution page
;; of banks $00 and $E0, and the Super Hi-Res one of $01 and $E1.
;; Out: TestCode = the bank, TestDetail = the bits that are wrong
.proc MemoryTest
    bit TextOff
    bit MixedOff
    bit HiResOn

    ; Bank $00.
    jsr TestLowMemory
    bcs Return
    rep #%00010000
    .i16
    sep #%00100000
    inc ClockControl
    lda #$00
    jsr TestBank
    bcs Done

    ; Bank $01, seen as the auxiliary memory.
    inc ClockControl
    lda #VIDEO_SUPER_HI_RES | VIDEO_LINEAR | VIDEO_BANK_LATCH
    sta VideoMode
    lda #$01
    jsr TestBank
    bcs Done
    jsr TestLowMemoryOfBank
    bcs Done

    ; Bank $E0.
    inc ClockControl
    lda #VIDEO_BANK_LATCH
    sta VideoMode
    lda #$E0
    jsr TestBank
    bcs Done
    jsr TestLowMemoryOfBank
    bcs Done

    ; Bank $E1.
    inc ClockControl
    lda #VIDEO_SUPER_HI_RES | VIDEO_LINEAR | VIDEO_BANK_LATCH
    sta VideoMode
    lda #$E1
    jsr TestBank
    bcs Done
    jsr TestLowMemoryOfBank

    ;; The bank is <TestCode> for bad RAM.
    Done:
    sep #%00110000
    .i8
    bcs Bad
    rtl

    ;; Gives the bank.
    Bad:
    lda TestedBank
    sta TestCode

    ;; The carry is set for bad RAM.
    Return:
    rtl
.endproc

;; Tests a bank from $0400 to $BFFE, and both banks of its language card.
;; In: A = the bank
;; Out: carry = set for bad RAM, with TestDetail = the bits
;; Out: A = 8 bits, X, Y = 16 bits wide
.proc TestBank
    sta TestedBank
    rep #%00010000
    .i16
    sep #%00100000
    ldx #$0400
    ldy #$BFFF
    jsr TestRange
    bcs Return

    ; The language card's first bank at $D000.
    lda LanguageCardBank1ReadWrite
    lda LanguageCardBank1ReadWrite
    ldx #$D000
    ldy #$DFFF
    jsr TestRange
    bcs Return

    ; The second one, and the rest.
    lda LanguageCardBank2ReadWrite
    lda LanguageCardBank2ReadWrite
    ldx #$D000
    ldy #$FFFF
    jsr TestRange

    ;; The carry is set for bad RAM.
    Return:
    rts
.endproc
.i8

;; Tests a range of memory with 0 and $FF: all of it gets one value and every third byte the other, and then all of it
;; is read. That happens three times, once for each place of the third byte, and again with the values changed over, but
;; for the last time, which is not read.
;; In: X = the first byte, Y = the byte after the last, TestedBank = the bank, A = 8 bits, X, Y = 16 bits wide
;; Out: carry = set for bad RAM, with TestDetail = the bits
.proc TestRange
    .i16
    sty RangeEnd
    stx RangeStart
    ldx #0
    stx CellPointer
    lda TestedBank
    sta CellPointer + 2
    lda #0

    ;; The value for every third byte: 0 first, and then $FF.
    SetPattern:
    sta TestPattern
    ldx #2
    stx ThirdPlace

    ;; Fills the range with the other value.
    NextPhase:
    ldy RangeStart
    lda TestPattern
    eor #$FF
    sta OtherPattern

    ;; The next byte.
    FillNext:
    sta [CellPointer],y
    iny
    cpy RangeEnd
    bcc FillNext
    ldx ThirdPlace
    ldy RangeStart
    lda TestPattern

    ;; X counts to the third byte.
    CountThird:
    dex
    bpl FillThird
    ldx #2
    sta [CellPointer],y

    ;; The next byte.
    FillThird:
    iny
    cpy RangeEnd
    bcc CountThird

    ; The third byte's last place with $FF ends the test.
    lda ThirdPlace
    bne Compare
    lda TestPattern
    cmp #$FF
    bne Compare
    clc
    rts

    ;; Reads the range, with X as before.
    Compare:
    ldx ThirdPlace
    ldy RangeStart

    ;; The next byte.
    CompareNext:
    lda OtherPattern
    dex
    bpl CompareByte
    ldx #2
    lda TestPattern

    ;; Compares it.
    CompareByte:
    cmp [CellPointer],y
    bne Bad
    iny
    cpy RangeEnd
    bcc CompareNext
    dec ThirdPlace
    bpl NextPhase
    lda TestPattern
    eor #$FF
    bra SetPattern

    ;; The bits that are wrong.
    Bad:
    eor [CellPointer],y
    sta TestDetail
    sec
    rts
.endproc
.i8

;; Tests bank 0 from $0000 to $03FF, one byte at a time and with its contents kept: a 0 that moves through eight ones,
;; and a 1 that moves through zeros. The stack is in it.
;;
;; Bad RAM does not come back to the caller: the byte's old value is still on the stack, and RTS takes it as part of the
;; address. The bits in <TestDetail> are right only below $0100, since Y loses its high byte before they are taken.
;; Out: carry = clear
;; Out: X, Y = 8 bits wide
.proc TestLowMemory
    stz TestCode
    stz TestDetail
    rep #%00010000
    .i16
    ldy #0

    ;; The next byte, whose value waits on the stack.
    NextByte:
    lda a:0,y
    pha
    lda #%11111110
    ldx #0

    ;; The 0 moves to the left.
    NextZero:
    sta a:0,y
    cmp a:0,y
    bne Bad
    sec
    rol a
    inx
    cpx #8
    bne NextZero
    dex
    lda #%10000000

    ;; The 1 moves to the right.
    NextOne:
    sta a:0,y
    cmp a:0,y
    bne Bad
    lsr a
    dex
    bpl NextOne
    pla
    sta a:0,y
    iny
    cpy #$0400
    bne NextByte
    sep #%00010000
    .i8
    clc
    rts

    ;; The bits that are wrong.
    Bad:
    sep #%00010000
    eor a:0,y
    sta TestDetail
    stz TestCode
    sec
    rts
.endproc

;; Ends <TestLowMemoryOfBank> for bad RAM, but does not come back to its caller, as in <TestLowMemory>.
;; Out: carry = set, TestCode = the bank, TestDetail = the bits, right only below $0100
;; Out: X, Y = 8 bits wide
.proc LowMemoryFailed
    sep #%00010000
    eor [CellPointer],y
    sta TestDetail
    lda TestedBank
    sta TestCode
    sec
    rts
.endproc

;; Tests the first 1 KB of another bank as <TestLowMemory> does.
;; In: TestedBank = the bank, X = the first byte: <TestBank> leaves 1
;; Out: carry = clear, or see <LowMemoryFailed>
;; Out: X, Y = 8 bits wide
.proc TestLowMemoryOfBank
    rep #%00010000
    .i16
    ldy #0
    stx CellPointer
    lda TestedBank
    sta CellPointer + 2

    ;; The next byte, whose value waits on the stack.
    NextByte:
    lda [CellPointer],y
    pha
    lda #%11111110
    ldx #0

    ;; The 0 moves to the left.
    NextZero:
    sta [CellPointer],y
    cmp [CellPointer],y
    bne LowMemoryFailed
    sec
    rol a
    inx
    cpx #8
    bne NextZero
    dex
    lda #%10000000

    ;; The 1 moves to the right.
    NextOne:
    sta [CellPointer],y
    cmp [CellPointer],y
    bne LowMemoryFailed
    lsr a
    dex
    bpl NextOne
    pla
    sta [CellPointer],y
    iny
    cpy #$0400
    bne NextByte
    sep #%00010000
    .i8
    clc
    rts
.endproc
