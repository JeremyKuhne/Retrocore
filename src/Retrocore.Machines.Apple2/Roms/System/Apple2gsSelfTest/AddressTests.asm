; retrocore: style=strict
;; The test of the RAM's address lines ($7C86-$7D34).

.if ROM_VERSION = 0
;; Test 4: the RAM's address lines. Every word of the four banks from $0400 to $BFFC and from $D000 to $FFFC gets its
;; own address plus the word at <TestedBank> before the first is read. Shadowing is off, and stays off until <NextTest>
;; or <TestPassed> puts it back. The language card shows its first bank.
;; Out: carry = set for bad RAM
.proc AddressTest
    lda #SHADOW_ALL_OFF
    sta ShadowRegister
    ldx #BANK_COUNT - 1

    ;; The next bank.
    FillNext:
    lda l:FIRMWARE_BANK + AddressTestBanks,x
    jsr FillBank
    dex
    bpl FillNext
    ldx #BANK_COUNT - 1

    ;; The next bank again.
    CheckNext:
    lda l:FIRMWARE_BANK + AddressTestBanks,x
    jsr CheckBank
    bcs Finish
    dex
    bpl CheckNext

    ;; Puts the language card back.
    Finish:
    bit LanguageCardRomWriteBank2
    rtl

    ;; Fills the bank in A. X stays.
    FillBank:
    sta TestedBank
    sta CellPointer + 2
    stx BankIndex
    rep #%00110000
    .a16
    .i16
    stz CellPointer
    ldy #$0400
    ldx #$BFFE
    jsr FillAddresses
    sep #%00100000
    .a8
    lda LanguageCardBank1ReadWrite
    lda LanguageCardBank1ReadWrite
    rep #%00100000
    .a16
    ldy #$D000
    ldx #$FFFE
    jsr FillAddresses
    sep #%00110000
    .a8
    .i8
    ldx BankIndex
    rts

    ;; Checks the bank in A. X stays, and the carry is set for bad RAM.
    CheckBank:
    sta TestedBank
    sta CellPointer + 2
    stx BankIndex
    rep #%00110000
    .a16
    .i16
    stz CellPointer
    ldy #$0400
    ldx #$BFFE
    jsr CheckAddresses
    bcs CheckDone
    sep #%00100000
    .a8
    lda LanguageCardBank1ReadWrite
    lda LanguageCardBank1ReadWrite
    rep #%00100000
    .a16
    ldy #$D000
    ldx #$FFFE
    jsr CheckAddresses

    ;; The bank is done.
    CheckDone:
    sep #%00110000
    .a8
    .i8
    ldx BankIndex
    rts
.endproc
.else
;; Test 4: the RAM's address lines. Every word of the four banks from $0400 to $BFFC and from $D000 to $FFFC gets its
;; own address plus the word at <TestedBank> before the first is read. Shadowing is off, and the language card shows its
;; first bank. On the 1 MB logic board ROM 03 tests banks $02 to $0F too, from $0000 to $FFFC.
;;
;; When the microcontroller does not answer, ROM 03 pulls <ShadowRegister>'s value without having pushed it: a byte of
;; the return address, so that RTL goes elsewhere.
;; Out: carry = set for bad RAM. In ROM 01 the codes go to bank $E1, where <ShowTestNumber> does not look.
.proc AddressTest
.if ROM_VERSION = 3
    sep #%00110000
    jsr ReadMicroVersion
    bcs NoAnswer
.else
    pea $00E1
    plb
.endif
    lda ShadowRegister
    pha
    lda #SHADOW_ALL_OFF
    sta ShadowRegister
    ldx #BANK_COUNT - 1

    ;; The next bank.
    FillNext:
    lda l:FIRMWARE_BANK + AddressTestBanks,x
    sta TestedBank
    sta CellPointer + 2
    phx
    rep #%00110000
    .a16
    .i16
    stz CellPointer
    ldy #$0400
    ldx #$BFFE
    jsr FillAddresses
    sep #%00100000
    .a8
    lda LanguageCardBank1ReadWrite
    lda LanguageCardBank1ReadWrite
    rep #%00100000
    .a16
    ldy #$D000
    ldx #$FFFE
    jsr FillAddresses
    sep #%00110000
    .a8
    .i8
    plx
    dex
    bpl FillNext
.if ROM_VERSION = 3

    ; The 1 MB logic board's other banks.
    lda MicroVersion
    cmp #MICRO_VERSION_1_MB
    bcc CheckBanks
    lda #1
    sta TestedBank

    ;; The next of them.
    FillAdded:
    inc TestedBank
    lda TestedBank
    cmp #ADDED_BANKS_END
    bcs CheckBanks
    sta CellPointer + 2
    rep #%00110000
    .a16
    .i16
    stz CellPointer
    ldy #0
    ldx #$FFFE
    jsr FillAddresses
    sep #%00100000
    .a8
    .i8
    bra FillAdded

    ;; The microcontroller did not answer.
    NoAnswer:
    lda #$FF
    sta TestCode
    sec
    bra Finish

    ;; Checks the four banks.
    CheckBanks:
    sep #%00010000
.endif
    ldx #BANK_COUNT - 1

    ;; The next bank again.
    CheckNext:
    lda l:FIRMWARE_BANK + AddressTestBanks,x
    sta TestedBank
    sta CellPointer + 2
    phx
    rep #%00110000
    .a16
    .i16
    stz CellPointer
    ldy #$0400
    ldx #$BFFE
    jsr CheckAddresses
    bcs CheckDone
    sep #%00100000
    .a8
    lda LanguageCardBank1ReadWrite
    lda LanguageCardBank1ReadWrite
    rep #%00100000
    .a16
    ldy #$D000
    ldx #$FFFE
    jsr CheckAddresses

    ;; The carry is set for bad RAM.
    CheckDone:
    sep #%00110000
    .a8
    .i8
    plx
    bcs Finish
    dex
    bpl CheckNext
.if ROM_VERSION = 3

    ; The 1 MB logic board's other banks again.
    lda MicroVersion
    cmp #MICRO_VERSION_1_MB
    bcc Finish
    lda #1
    sta TestedBank

    ;; The next of them.
    CheckAdded:
    sep #%00110000
    inc TestedBank
    lda #ADDED_BANKS_END - 1
    cmp TestedBank
    bcc Finish
    lda TestedBank
    sta CellPointer + 2
    rep #%00110000
    .a16
    .i16
    stz CellPointer
    ldy #0
    ldx #$FFFE
    jsr CheckAddresses
    bcc CheckAdded
    sep #%00110000
    .a8
    .i8

    ;; Puts the switches back.
    Finish:
    pla
    sta $E00000 + ShadowRegister
    bit LanguageCardRomWriteBank2
.else

    ;; Puts the switches back.
    Finish:
    bit LanguageCardRomWriteBank2
    pla
    sta ShadowRegister
    plb
.endif
    rtl
.endproc
.endif
.a16
.i16

;; Writes to each word its address plus the bank.
;; In: Y = the first word, X = the word after the last, CellPointer = 0 in the bank, TestedBank = the bank
;; In: A, X, Y = 16 bits wide
.proc FillAddresses
    stx RangeEnd

    ;; The next word.
    NextWord:
    tyx
    tya
    clc
    adc TestedBank
    txy
    sta [CellPointer],y
    iny
    iny
    cpy RangeEnd
    bcc NextWord
    rts
.endproc

;; Compares what <FillAddresses> wrote.
;; In: Y = the first word, X = the word after the last, CellPointer = 0 in the bank, TestedBank = the bank
;; In: A, X, Y = 16 bits wide
;; Out: carry = set for bad RAM, with TestCode = the right value's low byte
;; Out: TestDetail, TestDetail2 = the address
.proc CheckAddresses
    stx RangeEnd

    ;; The next word.
    NextWord:
    tyx
    tya
    clc
    adc TestedBank
    txy
    cmp [CellPointer],y
    bne Bad
    iny
    iny
    cpy RangeEnd
    bcc NextWord
    clc
    rts

    ;; The word is another.
    Bad:
    sta TestCode
.if ROM_VERSION = 0
    sty TestDetail
.else
    tya
    xba
    sta TestDetail
.endif
    sec
    rts
.endproc

;; The banks that <AddressTest> tests, from the last.
AddressTestBanks:
    .byte $00, $01, $E0, $E1

;; The count of <AddressTestBanks>.
BANK_COUNT = * - AddressTestBanks
