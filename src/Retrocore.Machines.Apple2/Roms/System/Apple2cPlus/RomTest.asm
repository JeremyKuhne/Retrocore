; retrocore: style=strict
;; The parts of the self-test that only the IIc Plus has, $D249-$D3B3: the test of the ROM, and the results on the disk
;; port.

.scope SelfTest continued

;; Tests the ROM: adds up the bytes of both banks and compares with <RomChecksum>. The code runs in page zero, where a
;; swap of the banks doesn't take it away.
;;
;; The sum has 16 bits. A carry out of its low byte counts for the next byte too, and the low byte is exclusive-ORed
;; into a third byte each time.
;; Out: carry = set when the ROM is wrong
;; Keeps: A, X, Y
.proc TestRom
    phy
    phx
    pha
    ldx #0
    ldy #ROM_TEST_SIZE

    ;; The next byte of the code.
    NextByte:
    lda RomTestCode,x
    sta a:ROM_TEST_AREA,x
    inx
    dey
    bne NextByte
    pla
    plx
    ply
    jmp ROM_TEST_AREA
.endproc

;; Where <SelfTest::RomTestCode> runs.
ROM_TEST_AREA = $08

;; Where <SelfTest::RomTestCode> is.
RomTestCode:

; The code's addresses are those in page zero.
.logicalorg ROM_TEST_AREA

;; The sum of the ROM's bytes, and the exclusive OR of its low bytes as it grew.
RomSum = $04

;; The exclusive OR in <SelfTest::RomSum>.
RomSumMix = RomSum + 2

;; Not 0 while the second bank is in.
SecondBankIn = $07

;; The address of the next byte, or a part's first, low byte first, then the size of the part.
RomPointer = $00

;; The bytes left of the part.
RomSize = $02

;; The test in page zero.
;; Out: carry = set when the ROM is wrong
;; Keeps: A, X, Y
.proc CompareRomSum
    bit RomBankToggle
    pha
    phx
    phy
    php
    sei
    bit LanguageCardRomWriteBank2
    clc

    ; Takes away an expansion ROM, as an Apple II has it.
    bit $CFFF
    bit $C300
    stz RomSum
    stz RomSum + 1
    stz RomSumMix
    jsr SumRom
    bit RomBankToggle
    lda RomSum
    cmp RomChecksum
    bne Wrong
    lda RomSum + 1
    cmp RomChecksum + 1
    bne Wrong
    lda RomChecksum + 2
    eor RomSumMix
    bne Wrong
    plp
    clc
    bcc Done

    ;; The sum is wrong.
    Wrong:
    plp
    sec

    ;; Brings the registers back.
    Done:
    ply
    plx
    pla
    rts
.endproc

;; Adds up the parts of <SelfTest::RomParts>.
;; Out: RomSum, RomSumMix = the sums
.proc SumRom
    ldx #0

    ;; The next part. Its first byte says which bank it is in, or ends the list.
    NextPart:
    stz SecondBankIn
    lda a:RomParts,x
    bmi Done
    beq GetPart
    bit RomBankToggle
    dec SecondBankIn

    ;; The part's address and size.
    GetPart:
    inx
    lda a:RomParts,x
    sta RomPointer
    inx
    lda a:RomParts,x
    sta RomPointer + 1
    inx
    lda a:RomParts,x
    sta RomSize
    inx
    lda a:RomParts,x
    sta RomSize + 1
    inx
    ldy RomPointer
    stz RomPointer
    clc

    ;; The next byte.
    NextByte:
    lda (RomPointer),y
    adc RomSum
    sta RomSum
    bcc Mix
    inc RomSum + 1

    ;; Mixes the sum's low byte in.
    Mix:
    eor RomSumMix
    sta RomSumMix
    iny
    bne Count
    inc RomPointer + 1

    ;; Counts the byte.
    Count:
    dec RomSize
    bne NextByte
    lda RomSize + 1
    beq PartDone
    dec RomSize + 1
    bne NextByte

    ;; The part is done: brings the first bank back.
    PartDone:
    lda SecondBankIn
    beq ToNextPart
    bit RomBankToggle

    ;; Goes on with the next part.
    ToNextPart:
    bra NextPart

    ;; The list is done.
    Done:
    rts
.endproc

;; Zero in <SelfTest::RomParts> for a part in the first bank.
IN_FIRST_BANK = 0

;; What <SelfTest::RomParts> has for a part in this bank.
IN_SECOND_BANK = $7F

;; Ends <SelfTest::RomParts>.
PARTS_END = $80

;; A part of the ROM to add up.
;; Parameters:
;;   bank = <SelfTest::IN_FIRST_BANK> or <SelfTest::IN_SECOND_BANK>
;;   first = its first byte
;;   last = its last byte
.macro RomPart bank, first, last
    .byte bank
    .word first

    ; The loop first counts the low byte down to 0, 256 times for a 0, and then the high byte, whose last count ends it.
    ; So a part of more than a page has one more there.
    .byte <(last - first + 1), >(last - first) + (last - first >= $100)
.endmacro

;; The parts of the ROM. $CFFF is left out, as reading it means something to an expansion ROM, and so are the second
;; bank's pages of the MIG, its checksum, and its $DD00-$DFFF.
RomParts:
    RomPart IN_FIRST_BANK, $C100, $CFFE
    RomPart IN_FIRST_BANK, $D000, $FFFF
    RomPart IN_SECOND_BANK, $C100, $CDFF
    RomPart IN_SECOND_BANK, $D000, $DCFF
    RomPart IN_SECOND_BANK, $E000, $FFF6
    RomPart IN_SECOND_BANK, $FFFA, $FFFF
    .byte PARTS_END

; The code's addresses are the ROM's again.
.logicalorg RomTestCode + * - ROM_TEST_AREA

;; "ROM", which <SelfTest::ShowRomFailed> shows.
RomText:
    .byte "ROM"

;; The length of <SelfTest::RomText>.
ROM_TEXT_LENGTH = * - RomText

;; How many bytes go to page zero: <SelfTest::RomTestCode>, and <SelfTest::RomText> without need.
ROM_TEST_SIZE = * - RomTestCode

;; Ends the self-test when the ROM is wrong: shows "ROM", and gives the result on the disk port. The Apple keys can
;; still start the self-test again.
.proc ShowRomFailed
    bit TextOn
    ldy #ROM_TEXT_LENGTH - 1

    ;; The next letter.
    NextLetter:
    lda RomText,y
    sta MessageLine + RESULT_COLUMN,y
    dey
    bpl NextLetter
    lda #RESULT_ROM
    jsr SendResult
    jmp ShowOk::WaitKeys
.endproc

;; Gives a result of the self-test on two lines of the disk port, for a machine that watches it: phase 0 high for a
;; failure or low for none, then both low, and the result as a byte, bit 7 first.
;; In: A = the result: 0 for a pass, 10 for the main RAM, 11 for the auxiliary RAM, or <SelfTest::RESULT_ROM>. A bad
;;     switch gives 0 too: <SelfTest::Failed> means to count, but its count ends there.
;; Keeps: A, X, Y, carry
.proc SendResult
    php
    sei
    pha
    phx
    phy
    cmp #0
    bne Failed
    bit Iwm::Phase1Off
    bit Iwm::Phase0Off
    bra Hold

    ;; The test failed.
    Failed:
    bit Iwm::Phase1Off
    bit Iwm::Phase0On

    ;; Phase 0 says so until here.
    Hold:
    jsr WaitLong
    bit Iwm::Phase0Off
    bit Iwm::Phase1Off
    jsr WaitShort
    jsr SendResultByte
    ply
    plx
    pla
    plp
    rts
.endproc

;; Sends a byte, bit 7 first.
;; In: A = the byte
;; Out: A = 0
;; Keeps: X, Y
.proc SendResultByte
    phx
    ldx #BYTE_BITS

    ;; The next bit: phase 0 has it.
    NextBit:
    asl a
    bcs One
    bit Iwm::Phase0Off
    jsr ClockResultBit
    bra BitDone

    ;; The bit is 1.
    One:
    bit Iwm::Phase0On
    jsr ClockResultBit

    ;; The bit is out.
    BitDone:
    dex
    bne NextBit
    plx
    rts
.endproc

;; Gives a bit's clock on phase 1: low, high and low, for about 10 ms each.
;; Keeps: A, X, Y, carry
.proc ClockResultBit
    bit Iwm::Phase1Off
    jsr WaitResultClock
    bit Iwm::Phase1On
    jsr WaitResultClock
    bit Iwm::Phase1Off
    jsr WaitResultClock
    rts
.endproc

;; Waits 100 times <SelfTest::WaitResultClock>.
;; Keeps: A, X, Y, carry
.proc WaitShort
    php
    sei
    phx
    phy
    ldx #100
    ldy #0
    bra WaitLong::Wait
.endproc

;; Waits 1,000 times <SelfTest::WaitResultClock>.
;; Keeps: A, X, Y, carry
;; Entry:
;;   Wait = waits for the count in X and Y, and pulls Y, X and the flags
.proc WaitLong
    php
    sei
    phx
    phy
    ldx #<1000
    ldy #>1000

    ;; The next one.
    Wait:
    jsr WaitResultClock
    dex
    bne Wait
    dey
    bpl Wait
    ply
    plx
    plp
    rts
.endproc

;; Waits for about 10,000 cycles.
;; Keeps: A, X, Y, carry
.proc WaitResultClock
    php
    sei
    phx
    phy
    ldx #$EB
    ldy #8

    ;; Counts down.
    Turn:
    dex
    bne Turn
    dey
    bne Turn
    ply
    plx
    plp
    rts
.endproc

;; <SelfTest::SendResult>'s number for the ROM.
RESULT_ROM = 12

.endscope
