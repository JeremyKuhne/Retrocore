; retrocore: style=strict
;; The memory expansion card's test in the IIc's ROMs 3 and 4, $DC00-$DF3C, and in the IIc Plus's, $F800-$FB3C, which
;; the call at $C40A copies to <MemoryCardTest::PROGRAM> and runs there in the first bank.

;; The memory expansion card's test. It shows the card's size and how long a pass takes, and tests the card until it
;; fails or ESC is pressed. The card's contents are lost.
.scope MemoryCardTest

;; Where the test runs.
PROGRAM = $2000

; Its bytes in page zero.

;; The step of the test: 1 for the address registers' bits, 2 for the count past the last address, 3 for the address
;; lines, 4 for a card full of zeros, 5 for one full of $FF, and 6 for one with a sequence.
Step = SlotPointer

;; The first step whose failure is an error of the data, and not of the address.
FIRST_DATA_STEP = 3

;; The address of one of the card's three address registers (2 bytes).
Register = Address4

;; The byte to write, or that has to come back.
Expected = Address5High

;; The card's size in banks of 64K, or 0 for 1 megabyte.
Banks = SavedX

;; The bit of an address, and then what <MemoryCardTest::MixAddress> gives.
Mixed = SavedY

;; The passes done, in decimal, low byte first.
Passes = SavedStackPointer

;; The line of the count of passes, less one.
PASSES_LINE = 5

;; The first value of the sequence.
SEQUENCE_START = $55

; The messages, by their place in <MemoryCardTest::MessageOffsets>. The sizes start at 0.

;; The first message of how long a pass takes, for 1 megabyte; the others are for 256K, 512K and 768K.
MESSAGE_TIMES = 4

;; What the test is, and the start of how long a pass takes.
MESSAGE_TITLE = 8

;; The end of that, and the start of the card's size.
MESSAGE_SECONDS = 9

;; The card failed.
MESSAGE_FAILED = 10

;; The card passed.
MESSAGE_OK = 11

;; It was the address.
MESSAGE_ADDRESS = 12

;; It was the data.
MESSAGE_DATA = 13

;; Between the address and the bits.
MESSAGE_DASH = 14

;; What to do about it.
MESSAGE_DEALER = 15

;; The start of the count of passes.
MESSAGE_PASSES = 16

.assert * = MemoryCard::TestProgram, "The test must be where MemoryCard::StartTest copies it from."
.logicalorg PROGRAM

;; Runs the test.
;;
;; It doesn't go back to its caller. At its end it returns to <MemoryCard::CallFromFirst>, but the first bank is in, and
;; the jump there goes into the middle of that bank's `HandleInterrupt`, which ends at a BRK, in the Monitor.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Also: STATTEST (IICMEM87)
.proc Run
    lda #0
    sta Passes
    sta Passes + 1
    sta MemoryCard::ClearedByTest,y
    sta MemoryCard::AlsoClearedByTest,y
    lda MemoryCard::CardBanks,y
    and #MemoryCard::HIGH_BITS
    sta Banks
    jsr Home
    lda #MESSAGE_TITLE
    jsr PrintMessage

    ; The time and the size, by the size in 256K.
    lda Banks
    lsr a
    lsr a
    pha
    ora #MESSAGE_TIMES
    jsr PrintMessage
    lda #MESSAGE_SECONDS
    jsr PrintMessage
    pla
    jsr PrintMessage
    jsr PrintReturn

    ;; The next pass.
    NextPass:
    lda #PASSES_LINE
    sta CV
    jsr PrintReturn
    lda #MESSAGE_PASSES
    jsr PrintMessage
    lda Passes + 1
    jsr PrintHexByte
    lda Passes
    jsr PrintHexByte
    jsr StartLine
    ; Falls into TestRegisters.
.endproc

;; Step 1: six values that each address register must hold, the last of them $FF.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: ADDRESSTEST (IICMEM87)
.proc TestRegisters
    lda #1
    sta Step
    ldy #REGISTER_VALUES - 1

    ;; The next value, from the last.
    Next:
    lda RegisterValues,y
    jsr SetAddress
    cmp MemoryCard::CardAddress,x
    bne Bad
    cmp MemoryCard::CardAddressMiddle,x
    bne Bad
    ora #MemoryCard::HIGH_ONES
    cmp MemoryCard::CardAddressHigh,x
    bne Bad
    dey
    bpl Next

    ; Always taken.
    bmi TestCarry

    ;; A register had something else.
    Bad:
    jmp Fail
.endproc

;; Step 2: from the last address but one, two accesses to the data must bring the address to 0.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: ROLLOVERTEST (IICMEM87)
.proc TestCarry
    inc Step
    dec MemoryCard::CardAddress,x
    lda MemoryCard::CardData,x
    sta MemoryCard::CardData,x
    lda MemoryCard::CardAddressHigh,x
    and #MemoryCard::HIGH_BITS
    ora MemoryCard::CardAddressMiddle,x
    ora MemoryCard::CardAddress,x
    beq TestLines
    jmp Fail
.endproc

;; Step 3: a different byte at each address with a single 1 bit. All of them must come back.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: ADDBUSTEST (IICMEM87)
.proc TestLines
    inc Step
    lda #1
    sta Expected
    txa
    clc
    adc #<MemoryCard::CardAddress
    sta Register
    lda #>(MemoryCard::CardAddress + MemoryCard::CARD_SWITCHES)
    sta Register + 1

    ; The highest bit: 3 for 1 megabyte and for 768K, 2 for 512K and 1 for 256K.
    lda Banks
    beq Largest
    cmp #12
    bne Half

    ;; A card with addresses in the last quarter of the megabyte or the one before.
    Largest:
    lda #16

    ;; The highest bit is half the size.
    Half:
    lsr a
    pha
    ldy #2

    ;; Writes to the address with the next bit, from the highest. Y picks its register.
    NextWrite:
    pha
    jsr ClearAddress
    pla
    sta (Register),y
    pha
    lda Expected
    sta MemoryCard::CardData,x
    inc Expected
    pla
    lsr a
    bne NextWrite

    ; The bit has gone into the carry, and comes back in bit 7 for the register below.
    sta (Register),y
    ror a
    dey
    bpl NextWrite
    lda #1
    sta Expected
    pla
    ldy #2

    ;; Reads from the address with the next bit.
    NextRead:
    pha
    jsr ClearAddress
    pla
    sta (Register),y
    sta Mixed
    lda MemoryCard::CardData,x
    cmp Expected
    bne BadData
    inc Expected
    lda Mixed
    lsr a
    bne NextRead
    sta (Register),y
    ror a
    dey
    bpl NextRead

    ; Always taken.
    bmi TestFilled

    ;; A byte isn't what was written. Steps 4 and 5 jump here too.
    BadData:
    jmp Fail
.endproc

;; Steps 4 and 5: the whole card filled with zeros, and then with $FF.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: CLEARTEST (IICMEM87)
.proc TestFilled
    jsr ClearAddress

    ;; Fills the card with A.
    Fill:
    inc Step
    sta Expected

    ;; The next 4 bytes, until the end of a bank and of the card.
    NextWrites:
    lda Expected
    sta MemoryCard::CardData,x
    sta MemoryCard::CardData,x
    sta MemoryCard::CardData,x
    sta MemoryCard::CardData,x
    lda MemoryCard::CardAddress,x
    bne NextWrites
    ora MemoryCard::CardAddressMiddle,x
    bne NextWrites
    jsr EndBank
    bne NextWrites
    jsr StartLine

    ;; The next 2 bytes.
    NextReads:
    lda MemoryCard::CardData,x
    cmp Expected
    bne TestLines::BadData
    lda MemoryCard::CardData,x
    cmp Expected
    bne TestLines::BadData
    lda MemoryCard::CardAddress,x
    bne NextReads
    ora MemoryCard::CardAddressMiddle,x
    bne NextReads
    jsr EndBank
    bne NextReads
    jsr StartLine

    ; The other value, until that is 0 again.
    lda Expected
    eor #$FF
    bne Fill
    ; Falls into TestSequence.
.endproc

;; Step 6: the whole card filled with a sequence, each byte the sum of the one before, of its address's low byte and of
;; what <MemoryCardTest::MixAddress> makes of the rest of the address, and of the carry from adding these.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: FULLTEST (IICMEM87)
.proc TestSequence
    inc Step
    lda #SEQUENCE_START
    sta Expected

    ;; Writes the next page.
    NextPageWrite:
    jsr MixAddress

    ;; Writes the next byte. A is 0 at the start of a page.
    NextWrite:
    clc
    adc Mixed
    adc Expected
    sta MemoryCard::CardData,x
    sta Expected
    lda MemoryCard::CardAddress,x
    bne NextWrite
    lda MemoryCard::CardAddressMiddle,x
    bne NextPageWrite
    jsr EndBank
    bne NextPageWrite
    jsr StartLine
    lda #SEQUENCE_START
    sta Expected

    ;; Reads the next page.
    NextPageRead:
    jsr MixAddress

    ;; Reads the next byte.
    NextRead:
    clc
    adc Mixed
    adc Expected
    sta Expected
    lda MemoryCard::CardData,x
    cmp Expected
    bne Fail
    lda MemoryCard::CardAddress,x
    bne NextRead
    lda MemoryCard::CardAddressMiddle,x
    bne NextPageRead
    jsr EndBank
    bne NextPageRead

    ; The card passed.
    lda #MESSAGE_OK
    jsr PrintMessage
    sed
    lda Passes
    clc
    adc #1
    sta Passes
    lda Passes + 1
    adc #0
    sta Passes + 1
    cld
    jmp Run::NextPass
.endproc

;; Reports a failure: before <MemoryCardTest::FIRST_DATA_STEP> only that the address is bad, and from there the address
;; and which bits of the byte are wrong.
;; In: A = the byte read, X = <MemoryCard::CARD_SWITCHES>
.proc Fail
    pha
    jsr ClearToEndOfWindow
    lda #MESSAGE_FAILED
    jsr PrintMessage
    lda Step
    cmp #FIRST_DATA_STEP
    bcs Data
    pla
    lda #MESSAGE_ADDRESS
    jsr PrintMessage
    jmp Dealer

    ;; The address of the byte before the one that comes next.
    Data:
    lda #MESSAGE_DATA
    jsr PrintMessage
    sec
    lda MemoryCard::CardAddress,x
    sbc #1
    pha
    lda MemoryCard::CardAddressMiddle,x
    sbc #0
    pha
    lda MemoryCard::CardAddressHigh,x
    and #MemoryCard::HIGH_BITS
    sbc #0
    jsr PrintHexByte
    pla
    jsr PrintHexByte
    pla
    jsr PrintHexByte
    lda #MESSAGE_DASH
    jsr PrintMessage
    pla
    eor Expected
    jsr PrintHexByte

    ;; What to do about it.
    Dealer:
    lda #MESSAGE_DEALER
    jsr PrintMessage
    rts
.endproc

;; Prints a period at the end of each bank of 64K, and ends the test for ESC.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Out: zero = set at the card's end
.proc EndBank
    lda #'.'
    jsr CharacterOut
    lda Keyboard
    cmp #KEY_ESCAPE
    bne CompareSize

    ; Returns to <MemoryCardTest::Run>'s caller.
    pla
    pla
    sta KeyboardStrobe

    ;; Whether the address is the card's size.
    CompareSize:
    lda MemoryCard::CardAddressHigh,x
    and #MemoryCard::HIGH_BITS
    cmp Banks
    rts
.endproc

;; Makes a number of the page of the card's address, for the sequence.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Out: A = 0, MemoryCardTest::Mixed = the number
;; Also: COMPUTED (IICMEM87)
.proc MixAddress
    clc
    lda MemoryCard::CardAddressMiddle,x
    adc MemoryCard::CardAddressHigh,x
    adc #SEQUENCE_START
    sta Mixed
    lda #0
    rts
.endproc

;; Starts a line, clears it, and makes the card's address 0.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Out: A = 0
.proc StartLine
    jsr PrintReturn
    jsr ClearToEndOfLine
    ; Falls into ClearAddress.
.endproc

;; Makes the card's address 0.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Out: A = 0
;; Keeps: X, Y
.proc ClearAddress
    lda #0
    ; Falls into SetAddress.
.endproc

;; Writes a byte to each of the card's address registers.
;; In: A = the byte, X = <MemoryCard::CARD_SWITCHES>
;; Keeps: A, X, Y
.proc SetAddress
    sta MemoryCard::CardAddress,x
    sta MemoryCard::CardAddressMiddle,x
    sta MemoryCard::CardAddressHigh,x
    rts
.endproc

;; Prints a message. Its last byte has bit 7 set.
;; In: A = its number
.proc PrintMessage
    tay
    lda MessageOffsets,y
    tay

    ;; The next character.
    Next:
    lda Messages,y
    pha
    ora #$80
    jsr CharacterOut
    iny
    pla
    bpl Next
    rts
.endproc

;; Where each message starts in <MemoryCardTest::Messages>, by its number.
MessageOffsets:
    .byte OneMegabyte - Messages, Size256K - Messages, Size512K - Messages, Size768K - Messages
    .byte Time180 - Messages, Time45 - Messages, Time90 - Messages, Time135 - Messages
.assert * - MessageOffsets = MESSAGE_TITLE, "MESSAGE_TITLE comes after the sizes and the times."
    .byte Title - Messages, Seconds - Messages, Failed - Messages, Passed - Messages
    .byte BadAddress - Messages, BadData - Messages, Dash - Messages, Dealer - Messages, PassCount - Messages
.assert * - MessageOffsets = MESSAGE_PASSES + 1, "MESSAGE_PASSES must be the last message."

; The messages have bit 7 set in their last byte only.
.repeat 128, character
.charmap character, character
.endrepeat

;; The messages.
Messages:

;; The size for <MemoryCardTest::Banks> 0.
OneMegabyte:
    .byte "1 ME", 'G' | $80

;; The size of one of the card's four rows of chips.
Size256K:
    .byte "256", 'K' | $80

;; The size of two rows.
Size512K:
    .byte "512", 'K' | $80

;; The size of three rows.
Size768K:
    .byte "768", 'K' | $80

;; The seconds of a pass for 1 megabyte.
Time180:
    .byte "18", '0' | $80

;; The seconds of a pass for 256K.
Time45:
    .byte "4", '5' | $80

;; The seconds of a pass for 512K.
Time90:
    .byte "9", '0' | $80

;; The seconds of a pass for 768K.
Time135:
    .byte "13", '5' | $80

;; <MemoryCardTest::MESSAGE_TITLE>.
Title:
    .byte "MEMORY CARD TEST", Ascii::CR, "ESC TO EXIT", Ascii::CR, "TEST WILL TAKE", ' ' | $80

;; <MemoryCardTest::MESSAGE_SECONDS>.
Seconds:
    .byte " SECONDS", Ascii::CR, "CARD SIZE =", ' ' | $80

;; <MemoryCardTest::MESSAGE_FAILED>, with three bells.
Failed:
    .byte Ascii::CR, Ascii::CR, "CARD FAILED", Ascii::CR, Ascii::BEL, Ascii::BEL, Ascii::BEL | $80

;; <MemoryCardTest::MESSAGE_OK>.
Passed:
    .byte Ascii::CR, Ascii::CR, "CARD OK", Ascii::CR | $80

;; <MemoryCardTest::MESSAGE_ADDRESS>.
BadAddress:
    .byte "ADDRESS ERRO", 'R' | $80

;; <MemoryCardTest::MESSAGE_DATA>.
BadData:
    .byte "DATA ERROR", ' ' | $80

;; <MemoryCardTest::MESSAGE_DASH>.
Dash:
    .byte " -", ' ' | $80

;; <MemoryCardTest::MESSAGE_DEALER>.
Dealer:
    .byte Ascii::CR, "SEE DEALER FOR SERVICE", Ascii::CR | $80

;; <MemoryCardTest::MESSAGE_PASSES>.
PassCount:
    .byte "PASSES =", ' ' | $80

;; What <MemoryCardTest::TestRegisters> writes, from the last to the first.
RegisterValues:
    .byte $FF, $CC, $AA, $55, $33, $00

;; How many values that is.
REGISTER_VALUES = * - RegisterValues

    ; Whose work the firmware for the card is. Nothing shows it.
    .byte "Rich Williamscopyright 1986 Apple Computer Inc.all rights reserved", 0
.logicalorg

; Text has bit 7 set again.
.repeat 128, character
.charmap character, character | $80
.endrepeat

.endscope
