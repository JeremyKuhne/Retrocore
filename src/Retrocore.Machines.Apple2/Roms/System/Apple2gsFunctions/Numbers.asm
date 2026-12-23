; retrocore: style=strict
;; Numbers, $B147-$B254: reading them from the input line, and storing them in memory.

;; The code that <ReadNumber> gives an apostrophe.
APOSTROPHE_CODE = <(($A7 ^ '0') + KEY_CODE_OFFSET)

;; The code that <ReadNumber> gives a blank.
BLANK_CODE = <((' ' ^ '0') + KEY_CODE_OFFSET)

;; The code that <ReadNumber> gives a slash.
SLASH_CODE = <(('/' ^ '0') + KEY_CODE_OFFSET)

;; The code that <ReadNumber> gives an "A". The ones from it up are digits.
LETTER_CODE = <(('A' ^ '0') + KEY_CODE_OFFSET)

;; Goes on with <ReadNumber> after a character that is not a decimal digit: A to F are digits, and an apostrophe begins
;; characters that are the number's next bytes, up to another one. Any other character ends the number.
;; In: A = the character's code, carry = set for a digit, overflow = set between apostrophes
.proc ReadNumberCharacter
    bvs ReadText
    bcs ShiftNumberDigit
    cmp #APOSTROPHE_CODE
    bne ReturnCode
    sep #%01000000

    ;; Reads a character between apostrophes. A carriage return ends the number too.
    ReadText:
    lda InputBuffer,y
    cmp #$A7
    beq EndText
    cmp #KEY_RETURN
    bne ShiftCharacter
    clv
    beq ReadNumber::NextCharacter

    ;; Shifts the character's 8 bits in. It counts as two digits: here, and after it.
    ShiftCharacter:
    ldx #7
    jsr CountDigit
    and TextFilter
    iny
    bne ShiftNumberDigit::Bits
    rts

    ;; The second apostrophe ends the number, as a blank does.
    EndText:
    lda #BLANK_CODE
    iny

    ;; Returns with the character's code.
    ReturnCode:
    rts
.endproc

;; Shifts a hexadecimal digit into the number, for <ReadNumber>, and goes on with the next character.
;;
;; While no command is waiting, the number is also copied to <Address1>, <Address3> and <FirstNumberHigh>.
;; In: A = the digit, in bits 0-3
;; Entry:
;;   Bits = shifts X + 1 bits in, from the top of A
.proc ShiftNumberDigit
    ldx #3
    asl a
    asl a
    asl a
    asl a

    ;; Shifts X + 1 bits in, from the top of A.
    ;; In: A = the bits, X = the count less one
    Bits:
    phb
    jsr SetFirmwareDataBank

    ;; Shifts a bit in.
    NextBit:
    asl a
    rep #%00110000
    .a16
    .i16
    rol Address2
    rol a:NumberHigh
    sep #%00110000
    .a8
    .i8
    dex
    bpl NextBit
    plb
    lda CommandMode
    bne CountX
    ldx #1

    ;; Copies a byte of each word.
    CopyByte:
    lda Address2,x
    sta Address1,x
    sta Address3,x
    lda NumberHigh,x
    sta FirstNumberHigh,x
    dex
    beq CopyByte

    ;; Makes X 1, from $FF.
    CountX:
    inx
    beq CountX
    jsr CountDigit
    bvs ReadNumberCharacter::ReadText
    bra ReadNumber::NextCharacter
.endproc

;; Reads a number of up to eight hexadecimal digits from the input line, and returns the character after it as a code.
;;
;; With more digits, the last eight count. The code is (character EOR "0") + $89, as
;; <Apple2gsMonitor:Commands::Keys> holds them. Between apostrophes, characters are the number's bytes, the first one
;; the highest.
;; In: Y = the index in <InputBuffer>
;; Out: A = the code, Y = the index after the character, Address2 = the number's low word, NumberHigh = its high word,
;;     NumberDigits = its digits, X = 1, or 0 when there were none
;; Entry:
;;   NextCharacter = goes on with the number
.proc ReadNumber
    clv
    rep #%00110000
    .a16
    .i16
    lda #0
    sta Address2
    sta NumberHigh
    sep #%00110000
    .a8
    .i8
    sta NumberDigits
    tax

    ;; Goes on with the number.
    NextCharacter:
    jsr NextInputCharacter
    eor #'0'
    cmp #10
    bcc ShiftNumberDigit

    ; The code, with the carry as it is set here and overflow as it was.
    php
    adc #KEY_CODE_OFFSET - 1
    plp
    cmp #LETTER_CODE
    jmp ReadNumberCharacter
.endproc

;; Reads the number and the character after it for the Monitor (function $94), from <CommandPosition>. A number before a
;; slash is the bank of the one after it, but the bank of a waiting command's number is dropped. ROM 03
;; keeps it after a period or a colon, as the bank of the range's end.
;; Inherit: <ReadNumber> Out
;; Entry:
;;   At = reads from Y
.proc ReadCommandNumber
    ldy CommandPosition

    ;; Reads from Y.
    ;; In: Y = the index in <InputBuffer>
    ;; Inherit: <ReadNumber> Out
    At:
    jsr ReadNumber
    cmp #SLASH_CODE
    bne ReadNumberCharacter::ReturnCode
    lda CommandMode
.if ROM_VERSION = 3
    bne CheckRange
    lda Address2
    sta TypedBank
    sta EndBank
    bra At

    ;; After a period or a colon, it is the bank of the range's end.
    CheckRange:
    cmp #'.'
    beq SetEndBank
    cmp #':'
    bne At

    ;; Sets it.
    SetEndBank:
    lda Address2
    sta EndBank
.else
    bne At
    lda Address2
    sta TypedBank
.endif
    bra At
.endproc

;; Stores up to four bytes at PC: the one in <Address1High>, the two in <Address3>, and the low byte of <NumberHigh>.
;; In: OperandLength = the bytes less one, Address1High = the first, Address3/Address3High = the next two, NumberHigh =
;;     the fourth
;; Out: OperandLength = $FF, Address2/Address2High = the two that were in <Address3>
.proc StoreBytes
    lda Address3
    sta Address2
    lda Address3High
    sta Address2High

    ;; Stores the byte at PC and Y more, the last first.
    NextByte:
    ldy OperandLength
    cpy #3
    beq FourthByte
    lda a:Address1High,y
    bra Store

    ;; The fourth is in bank $E1.
    FourthByte:
    lda NumberHigh

    ;; Stores it.
    Store:
    pha
    jsr AddToAddress3
    pla
    jsr ReadMemory::Write
    dec OperandLength
    bpl NextByte
    rts
.endproc

;; Counts a digit in <NumberDigits>.
;; Keeps: A, X, Y, carry, overflow
.proc CountDigit
    phb
    jsr SetFirmwareDataBank
    inc a:NumberDigits
    plb
    rts
.endproc

;; Stores the number typed after ":" in memory (function $85), its low byte first: a byte for two digits, up to four.
;; In: Address3/Address3High = the address, Address2/Address2High = the number's low word, NumberHigh = its high word,
;;     NumberDigits = its digits
;; Out: ProgramCounter/ProgramCounterHigh = the address after it, Address3/Address3High = the same
;; Entry:
;;   AtPc = stores it at PC
.proc StoreNumber
    ldx #':'
    stx CommandMode
    ldx Address3
    stx ProgramCounter
    ldx Address3High
    stx ProgramCounterHigh

    ;; Stores it at PC.
    ;; In: A = the code that <ReadNumber> ended with, ProgramCounter = the address
    ;; Out: zero = set when the code is a carriage return's
    AtPc:
    xba
    lda NumberDigits
    lsr a
    bcc CheckCount
    inc a

    ;; At most four bytes.
    CheckCount:
    cmp #5
    bcc StoreCount
    lda #4

    ;; The bytes less one.
    StoreCount:
    dec a
    tax
    sta OperandLength
    xba
    cmp #RETURN_CODE
    php
    phx

    ; The number, where StoreBytes takes it: a byte lower than an instruction's operand.
    lda Address2
    sta Address1High
    lda Address2High
    sta Address3
    lda NumberHigh
    sta Address3High
    lda NumberHigh + 1
    sta NumberHigh
.if ROM_VERSION = 3

    ; Bytes that go past the end of the bank take a way of their own.
    rep #%00100000
    .a16
    lda Address3
    sta Address2
    lda OperandLength
    and #$00FF
    clc
    adc ProgramCounter
    bcs StoreAcross
    sep #%00100000
    .a8
.endif
    jsr StoreBytes
.if ROM_VERSION = 3

    ;; Takes the count back, and goes to the address after them.
    HaveCount:
.endif
    pla
    sta OperandLength
.if ROM_VERSION = 3
    lda ProgramCounterHigh
    eor #$FF
    bne Advance

    ; In the bank's last page: with the next address in page 0, it is the next bank's.
    lda ProgramCounter
    pha
    jsr AdvancePc
    pla
    cmp ProgramCounter
    bcc Done
    jsr NextTypedBank
    bra Done

    ;; Goes to the next address.
    Advance:
    jsr AdvancePc

    ;; Returns.
    Done:
    plp
    rts

    ;; Stores the bytes over the end of the bank, the last first.
    StoreAcross:
    sep #%00100000
    lda TypedBank
    pha

    ;; Stores one.
    NextByte:
    pla
    pha
    sta TypedBank
    ldy OperandLength
    cpy #3
    beq FourthByte
    lda a:Address1High,y
    bra StoreByte

    ;; The fourth is in bank $E1.
    FourthByte:
    lda NumberHigh

    ;; An address below $10 in its low byte is taken to be in the next bank.
    StoreByte:
    pha
    jsr AddToAddress3
    lda Address3
    and #$F0
    bne WriteByte
    jsr NextTypedBank

    ;; Writes it.
    WriteByte:
    pla
    jsr ReadMemory::Write
    dec OperandLength
    bpl NextByte
    pla
    sta TypedBank
    bra HaveCount
.else
    jsr AdvancePc
    plp
    rts
.endif
.endproc
.if ROM_VERSION = 3

;; Adds 1 to <TypedBank>.
;; Out: A = the bank
;; Keeps: X, Y, carry, overflow
.proc NextTypedBank
    lda TypedBank
    inc a
    sta TypedBank
    rts
.endproc
.endif
