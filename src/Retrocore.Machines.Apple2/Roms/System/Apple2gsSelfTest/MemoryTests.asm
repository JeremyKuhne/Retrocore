; retrocore: style=strict
;; The RAM's test ($74AC-$7641).

.if ROM_VERSION = 3
;; Test 2: the RAM of banks $00, $01, $E0 and $E1, and of banks $02 to $0F when the microcontroller's ROM says that it
;; is the 1 MB logic board. The screen shows the high-resolution page of bank $E0.
;; Out: TestCode = the bank, or $FF when the microcontroller does not answer; TestDetail = the bits that are
;;   wrong, but 0 when they are in the first 1 KB of a bank
.proc MemoryTest
    sep #%00110000
    bit TextOff
    bit MixedOff
    bit HiResOn
    ldx #0
    phx

    ;; The next bank of <AddressTestBanks>.
    NextBank:
    plx
    cpx #BANK_COUNT
    beq AddedBanks
    inc ClockControl
    lda l:FIRMWARE_BANK + AddressTestBanks,x
    inx
    phx
    jsr TestBank
    bcs PullIndex
    jsr TestLowMemoryOfBank
    bcc NextBank

    ;; Bad RAM: the carry stays set.
    PullIndex:
    plx
    bra Done

    ;; Banks $02 to $0F, on the 1 MB logic board.
    AddedBanks:
    jsr ReadMicroVersion
    bcs NoAnswer
    cmp #MICRO_VERSION_1_MB
    bcc Good
    lda #1
    sta TestedBank

    ;; The next bank.
    NextAdded:
    inc TestedBank
    lda TestedBank
    cmp #ADDED_BANKS_END
    bcs Good
    jsr TestWholeBank
    bcc NextAdded
    bra Done

    ;; The RAM is good.
    Good:
    clc

    ;; The carry is set for bad RAM.
    Done:
    sep #%00110000
    rtl

    ;; The microcontroller does not answer.
    NoAnswer:
    lda #$FF
    sta TestCode
    sec
    rtl
.endproc
.else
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
.endif

;; Tests a bank from $0400 to $BFFE, and both banks of its language card.
;; In: A = the bank
;; Out: carry = set for bad RAM, with TestDetail = the bits
;; Out: A = 8 bits wide; X, Y = 16 bits wide, but 8 in ROM 03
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
.if ROM_VERSION = 3
    sep #%00010000
.endif
    rts
.endproc
.i8
.if ROM_VERSION = 3

;; Tests a bank from $0000 to $FFFE: one of those on the 1 MB logic board that shadow nothing.
;; In: TestedBank = the bank
;; Out: carry = set for bad RAM, with TestCode = the bank, TestDetail = the bits
;; Out: X, Y = 8 bits wide
.proc TestWholeBank
    rep #%00010000
    .i16
    inc ClockControl
    ldx #0
    txy
    dey
    jsr TestRange
    sep #%00010000
    rts
.endproc
.i8
.endif

;; Tests a range of memory with 0 and $FF: all of it gets one value and every third byte the other, and then all of it
;; is read. That happens three times, once for each place of the third byte, and again with the values changed over, but
;; for the last time, which is not read.
;; In: X = the first byte, Y = the byte after the last, TestedBank = the bank, A = 8 bits, X, Y = 16 bits wide
;; Out: carry = set for bad RAM, with TestDetail = the bits; ROM 03 also has TestCode = the bank then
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
.if ROM_VERSION = 3

    ;; Ends <TestLowMemoryOfBank> for bad RAM, with the byte's old value on the stack. The 0 that puts D back takes the
    ;; place of the bits that are wrong, so <TestDetail> gets 0.
    LowMemoryFailed:
    pla
    eor [CellPointer],y
    sep #%00010000
    lda #0
    pha
    pha
    pld
    bra SetDetail
.endif

    ;; The bits that are wrong.
    Bad:
    eor [CellPointer],y
.if ROM_VERSION = 3

    ;; Gives the bits, and the bank.
    SetDetail:
    sta TestDetail
    lda TestedBank
    sta TestCode
.else
    sta TestDetail
.endif
    sec
    rts
.endproc
.i8

.if ROM_VERSION != 3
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
.endif

;; Tests the first 1 KB of a bank, one byte at a time and with its contents kept: a 0 that moves through eight ones, and
;; a 1 that moves through zeros. In ROM 03 that can be bank 0, which has the stack and page zero there, so
;; <CellPointer> is in page $10 meanwhile. ROM 00 and ROM 01 have the first byte in X, and get 1 from <TestBank>.
;;
;; Bad RAM does not come back to the caller in ROM 00 and ROM 01: see `LowMemoryFailed`.
;; In: TestedBank = the bank
;; Out: carry = clear, or set for bad RAM in ROM 03 with TestCode = the bank and TestDetail = 0
;; Out: X, Y = 8 bits wide
.proc TestLowMemoryOfBank
    rep #%00010000
    .i16
.if ROM_VERSION = 3
    lda TestedBank
    pea TEST_DIRECT_PAGE
    pld
    sta CellPointer + 2
    ldy #0
    sty CellPointer
.else
    ldy #0
    stx CellPointer
    lda TestedBank
    sta CellPointer + 2
.endif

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
.if ROM_VERSION = 3
    bne TestRange::LowMemoryFailed
.else
    bne LowMemoryFailed
.endif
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
.if ROM_VERSION = 3
    bne TestRange::LowMemoryFailed
.else
    bne LowMemoryFailed
.endif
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
.if ROM_VERSION = 3
    lda #0
    pha
    pha
    pld
.endif
    clc
    rts
.endproc
