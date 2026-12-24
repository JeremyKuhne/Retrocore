; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the package for numbers as text ($41C9D8-$41CF25 and $41D340-$41D88D)
;;
;; The resource 'PACK' 7, version 1. <Pack7> goes to <DecimalPackage> with the number of a routine on the stack. Two of
;; them are for whole numbers. The other three are for <Decimal> records, which the package for floating-point numbers
;; converts to and from its own numbers: they read one from a text, and write one as a text.

;; The routines of <DecimalPackage>.
.enum DecimalCall
    ;; A number as text: <DecimalPackage> does it.
    ;; Also: NumToString (INSIDEMAC2)
    NUMBER_TO_TEXT = 0
    ;; A text as a number: <DecimalPackage::TextToNumber>.
    ;; Also: StringToNum (INSIDEMAC2)
    TEXT_TO_NUMBER = 1
    ;; <PStr2Dec>.
    READ_TEXT = 2
    ;; <Dec2Str>.
    WRITE_TEXT = 3
    ;; <CStr2Dec>.
    READ_C_TEXT = 4
.endenum

;; The parameters of <ReadDecimal>, as offsets from A6.
.enum ReadDecimalCall
    ;; Where the caller goes on.
    RETURN = 4
    ;; The address of a byte that gets 1 when the characters up to the text's end could be the start of a number, else
    ;; 0.
    VALID_PREFIX = 8
    ;; The address of the <Decimal> to fill.
    DECIMAL = 12
    ;; The address of the index in the text, a word: where to start, and then the first character after the number.
    INDEX = 16
    ;; The text's address.
    TEXT = 20
.endenum

;; The parameters of <Dec2Str>, as offsets from A6.
.enum WriteDecimalCall
    ;; The address of the string to write.
    TEXT = 24
    ;; The <Decimal>'s address.
    DECIMAL = 28
    ;; The <DecimalForm>'s address.
    FORM = 32
.endenum

;; How many bytes the parameters of <ReadDecimal> and <Dec2Str> have.
READ_DECIMAL_PARAMETERS = 16
WRITE_DECIMAL_PARAMETERS = 12

;; The bits of <ReadDecimal>'s D4: the text has a zero at its start, all of the text was read, and it is one that ends
;; with a 0 byte.
ZERO_READ_BIT = 15
ALL_READ_BIT = 16
C_TEXT_BIT = 31

;; The bit of <ReadDecimal>'s D2 for an exponent with a minus.
EXPONENT_MINUS_BIT = 31

;; The largest exponent that <ReadDecimal> takes. Any above becomes this one.
HIGHEST_EXPONENT = $2000

;; The digits that count of a <Decimal>. One more says only whether a digit that isn't zero was left out.
DIGITS_KEPT = 19

;; The length of the longest text that <Dec2Str> writes.
;; Also: DECSTRLEN (INSIDEMAC2)
LONGEST_DECIMAL_TEXT = 80

;; The characters that a <Decimal> starts with when it isn't a number: for infinity, for what is not a number, and for
;; one that doesn't fit its form.
INFINITY_LETTER = 'I'
NOT_A_NUMBER_LETTER = 'N'
NO_ROOM_LETTER = '?'

;; The Macintosh's character for infinity, and for a space that keeps a line together.
INFINITY_SIGN = $B0
FIXED_SPACE = $CA

;; The bit of a <Decimal>'s or a <DecimalForm>'s first long for its first byte's 1.
FIRST_BYTE_BIT = 24

    .if SE_ROM
    RomBlock 2, DecimalPackage, MakersShow
    .else
    RomBlock 8, DecimalPackage, ElementaryPackage
    .endif

;; Converts numbers to text and back. This is the entry for the routines of <DecimalCall>.
;;
;; The first writes a whole number as text, without zeros at its start, and with a minus if it is below 0.
;; In: 4(a7) = one of <DecimalCall>, a word, which it takes off the stack; for <DecimalCall::NUMBER_TO_TEXT>, d0 = the
;;   number, a0 = where to put the string; for <DecimalCall::TEXT_TO_NUMBER>, a0 = a string; the others have more on the
;;   stack
;; Out: d0 = for <DecimalCall::TEXT_TO_NUMBER> the number, for <DecimalCall::NUMBER_TO_TEXT> unchanged; the others give
;;   what <PStr2Dec>, <CStr2Dec> and <Dec2Str> say, and change d1, a0-a1
;; Keeps: d2-d7, a2-a6
.proc DecimalPackage
    bra Begin
    .dbyt 0
    .byte "PACK"
    .dbyt 7, 1
    Begin:
    subq.w #1,[4,a7]
    bpl OtherRoutines
    move.l [a7],[2,a7]
    addq.w #2,a7
    movem.l d0-d6/a1,-[a7]

    ; Doubles ten digits in D1-D5 for each of the number's 32 bits, and adds the bit.
    moveq #0,d1
    moveq #0,d2
    moveq #0,d3
    moveq #0,d4
    moveq #0,d5
    moveq #31,d6
    lea [1,a0],a1
    tst.l d0
    bgt NextBit
    bmi Negative
    move.b #'0',[a1]+
    bra End
    Negative:
    move.b #'-',[a1]+
    neg.l d0
    NextBit:
    add.l d0,d0
    abcd d5,d5
    abcd d4,d4
    abcd d3,d3
    abcd d2,d2
    abcd d1,d1
    dbf d6,NextBit

    ; Writes the digits. D6 is negative until there is one that isn't zero.
    bsr WriteTwoDigits
    move.b d2,d1
    bsr WriteTwoDigits
    move.b d3,d1
    bsr WriteTwoDigits
    move.b d4,d1
    bsr WriteTwoDigits
    move.b d5,d1
    bsr WriteTwoDigits

    ; The string's length.
    End:
    move.w a1,d0
    sub.w a0,d0
    subq.b #1,d0
    move.b d0,[a0]
    movem.l [a7]+,d0-d6/a1
    rts

    ; Writes the two digits in D1.
    WriteTwoDigits:
    ror.w #4,d1
    bsr WriteDigit
    rol.w #4,d1
    WriteDigit:
    tst.w d6
    bpl AddDigit
    tst.b d1
    beq NoDigit
    moveq #0,d6
    AddDigit:
    ori.b #'0',d1
    move.b d1,[a1]+
    sub.b d1,d1
    NoDigit:
    rts
    OtherRoutines:
    move.w [4,a7],d0
    move.l [a7],[2,a7]
    addq.w #2,a7
    subq.w #1,d0
    bpl DecimalRoutines

    ; The text as a number. Any character counts as a digit, by its low four bits.
    TextToNumber:
    movem.l d1-d3/a0,-[a7]
    moveq #0,d0
    moveq #0,d1
    moveq #0,d3
    move.b [a0]+,d2
    beq NumberDone
    cmpi.b #'+',[a0]
    beq AfterSign
    cmpi.b #'-',[a0]
    bne NextDigit
    moveq #1,d3
    AfterSign:
    addq.l #1,a0
    subq.b #1,d2
    beq NumberDone
    NextDigit:
    moveq #$F,d1
    and.b [a0]+,d1
    add.l d0,d0
    add.l d0,d1
    lsl.l #2,d0
    add.l d1,d0 ; Ten times what there was, and the digit.
    subq.b #1,d2
    bne NextDigit
    tst.b d3
    beq NumberDone
    neg.l d0
    NumberDone:
    movem.l [a7]+,d1-d3/a0
    rts
    DecimalRoutines:
    subq.w #1,d0
    bmi ReadText
    beq WriteText
    cmpi.w #DecimalCall::READ_C_TEXT - DecimalCall::WRITE_TEXT,d0
    beq ReadCText
    rts ; The parameters stay on the stack.
    ReadText:
    jmp [PStr2Dec,pc]
    WriteText:
    jmp [Dec2Str,pc]
    ReadCText:
    jmp [CStr2Dec,pc]
.endproc

;; Reads a <Decimal> from a text that ends with a 0 byte, as <PStr2Dec> does from a string.
;; In: 4(a7) = the address of the byte that says if the text so far could go on as a number, 8(a7) = the <Decimal>'s
;;   address, 12(a7) = the address of the index of the first character to read, a word, from 0; 16(a7) = the text's
;;   address
;; Out: d0-d1, a0-a1 = changed, the parameters are off the stack
;; Keeps: d2-d7, a2-a6
.proc CStr2Dec
    moveq #1,d1
    ror.l #1,d1
    bra ReadDecimal
.endproc

;; Reads a <Decimal> from a string. Spaces and tabs before the number don't count.
;; In: 4(a7) = the address of the byte that says if the text so far could go on as a number, 8(a7) = the <Decimal>'s
;;   address, 12(a7) = the address of the index of the first character to read, a word, from 1; 16(a7) = the string's
;;   address
;; Out: d0-d1, a0-a1 = changed, the parameters are off the stack
;; Keeps: d2-d7, a2-a6
.proc PStr2Dec
    moveq #0,d1
.endproc

;; Reads a <Decimal> from a text: a number, which can have a sign, a point and an exponent, or 'INF' or the sign for
;; infinity, or 'NAN' with or without a number in parentheses. If there is none, it is "N0011", which is not a number.
;;
;; D6 says how far the text is a number: it is negative while all that was read is one, else the address of the last
;; place where it was. A3 is the last character of a string.
;; In: d1 = 0 for a string, $80000000 for a text that ends with a 0 byte; 4(a7) and up = as <PStr2Dec> says
;; Out: d0-d1, a0-a1 = changed, the parameters are off the stack
;; Keeps: d2-d7, a2-a6
.proc ReadDecimal
    link a6,#0
    movem.l d2-d7/a2-a3,-[a7]
    movem.l [ReadDecimalCall::DECIMAL,a6],d4-d6 ; The record, the index's address, and the text.
    and.l [Lo3Bytes].w,d6
    movea.l d6,a0
    movea.l d5,a1
    moveq #0,d6
    move.b [a0],d6
    lea [0,a0,d6.w],a3
    adda.w [a1],a0
    move.l a0,d6 ; With nothing read, the number ends where it started.
    movea.l d4,a1
    lea [Decimal::DIGITS,a1],a2
    move.l d1,d4
    addi.b #'0',d4
    moveq #'9',d7
    moveq #0,d0
    moveq #0,d1
    moveq #0,d2
    moveq #0,d3
    moveq #0,d5
    clr.l [a1]

    ; Not a number, for a text that isn't one.
    move.l #5 << 24 | NOT_A_NUMBER_LETTER << 16 | '0' << 8 | '0',[a2]
    move.w #'1' << 8 | '1',[4,a2]
    SkipSpace:
    bsr.w NextCharacter
    cmpi.b #' ',d0
    beq SkipSpace
    cmpi.b #FIXED_SPACE,d0
    beq SkipSpace
    cmpi.b #TAB_CHARACTER,d0
    beq SkipSpace
    cmpi.b #'+',d0
    beq AfterSign
    cmpi.b #'-',d0
    bne SkipZero
    addq.b #1,[a1]
    AfterSign:
    bsr NextCharacter
    SkipZero:
    cmpi.b #'0',d0
    bcs NotDigit
    bhi NotZero
    bset #ZERO_READ_BIT,d4
    moveq #-1,d6
    bsr NextCharacter
    bra SkipZero
    NotDigit:
    cmpi.b #'.',d0
    beq.w PointFirst
    tst.w d4
    bpl.w NotComplete
    bra.w BackOne
    NotZero:
    cmpi.b #'9',d0
    bls FirstDigit
    tst.w d4
    bpl.w Letters
    bra.w CheckExponent
    FirstDigit:
    moveq #-1,d6
    NextDigit:
    bsr AddDigit
    bcs EndOfDigits
    cmpi.b #'9',d0
    bls NextDigit
    EndOfDigits:
    cmpi.b #'.',d0
    bne.w CheckExponent
    bsr NextCharacter
    bcs.w BackOne
    bra NextFraction

    ; Adds the digit in D0, and gets the next character. After <DIGITS_KEPT>, all go together in one more, which is 0
    ; only if they are.
    AddDigit:
    cmpi.b #DIGITS_KEPT,d2
    blt KeepDigit
    bgt MixDigit
    addq.w #1,d1
    KeepDigit:
    addq.l #1,a2
    move.b d0,[a2]
    addq.b #1,d2
    bra NextCharacter
    MixDigit:
    or.b d0,[a2]
    addq.w #1,d1

    ; Gets the next character in D0, and compares it with '0'. It doesn't come back at the text's end.
    NextCharacter:
    tst.l d4
    bpl NextOfString
    move.b [a0]+,d0
    beq EndOfText
    bra CompareCharacter
    NextOfString:
    cmpa.l a0,a3
    blt EndOfString
    move.b [a0]+,d0
    CompareCharacter:
    cmpi.b #'0',d0
    rts
    EndOfString:
    addq.l #1,a0
    EndOfText:
    bset #ALL_READ_BIT,d4
    tst.l d6
    bpl.w NotComplete
    bra.w BackOne
    PointFirst:
    bsr NextCharacter
    beq ZeroAfterPoint
    bcs PointNotDigit
    cmpi.b #'9',d0
    bls AddFraction
    PointNotDigit:
    tst.w d4
    bpl.w NotComplete
    bra CheckExponent
    ZeroAfterPoint:
    bset #ZERO_READ_BIT,d4
    moveq #-1,d6
    subq.w #1,d1
    bra PointFirst
    AddFraction:
    moveq #-1,d6
    subq.w #1,d1
    bsr AddDigit
    bcs BackOne
    NextFraction:
    cmpi.b #'9',d0
    bls AddFraction
    CheckExponent:
    move.l a0,d6 ; The number is complete up to here.
    subq.l #1,d6
    cmpi.b #'E',d0
    beq ReadExponent
    cmpi.b #'e',d0
    bne BackOne
    ReadExponent:
    bsr NextCharacter
    cmpi.b #'+',d0
    beq NextExponentDigit
    cmpi.b #'-',d0
    bne ExponentDigit
    bset #EXPONENT_MINUS_BIT,d2
    NextExponentDigit:
    bsr NextCharacter
    ExponentDigit:
    cmpi.b #'0',d0
    bcs AfterExponent
    cmpi.b #'9',d0
    bhi AfterExponent
    moveq #-1,d6
    andi.w #$000F,d0
    mulu #10,d5
    add.w d0,d5

    ; Only the low word counts: 6554 to 7372 times ten goes past it, and gives a small exponent.
    cmpi.w #HIGHEST_EXPONENT,d5
    bcs ExponentTaken
    move.w #HIGHEST_EXPONENT,d5
    ExponentTaken:
    bra NextExponentDigit
    AfterExponent:
    tst.l d6
    bpl.w NotComplete
    BackOne:
    subq.l #1,a0
    Finish:
    tst.b d2
    bne HasDigits
    tst.w d4
    bpl Return
    move.w #1 << 8 | '0',[a2]
    bra Return
    HasDigits:
    tst.l d2
    bpl DropZeros
    neg.w d5
    DropZeros:
    cmpi.b #'0',[Decimal::DIGITS,a1,d2.w]
    bne SetExponent
    subq.b #1,d2
    cmpi.b #DIGITS_KEPT,d2
    beq DropMore
    addq.w #1,d5
    DropMore:
    bra DropZeros
    SetExponent:
    move.b d2,[Decimal::DIGITS,a1]
    add.w d1,d5
    move.w d5,[Decimal::EXPONENT,a1]
    Return:
    suba.l [ReadDecimalCall::TEXT,a6],a0
    movea.l [ReadDecimalCall::INDEX,a6],a1
    move.w a0,[a1]
    movea.l [ReadDecimalCall::RETURN,a6],a0
    movea.l [ReadDecimalCall::VALID_PREFIX,a6],a1
    swap d4
    move.b d4,[a1]
    movem.l [-32,a6],d2-d7/a2-a3
    unlk a6
    adda.w #READ_DECIMAL_PARAMETERS + 4,a7
    jmp [a0]
    Letters:
    cmpi.b #INFINITY_SIGN,d0
    beq.w Infinity
    subq.l #1,a0
    moveq #'I',d3
    bsr.w NextLetter
    beq.w ReadInfinity
    cmpi.b #'N',d0
    bne NotComplete
    moveq #'A',d3
    bsr.w NextLetter
    bne NotComplete
    moveq #'N',d3
    bsr.w NextLetter
    bne.w NotComplete
    move.l #5 << 24 | NOT_A_NUMBER_LETTER << 16 | '4' << 8 | '0',[a2]+
    move.w #'0' << 8 | '0',[a2]
    move.l a0,d6 ; 'NAN' alone is complete.
    bsr.w NextCharacter
    cmpi.b #'(',d0
    bne NotComplete
    moveq #0,d3
    NextCodeDigit:
    bsr.w NextCharacter
    bcs EndOfCode
    cmpi.b #'9',d0
    bhi NotComplete
    mulu #10,d3
    andi.w #$000F,d0
    add.w d0,d3
    bra NextCodeDigit

    ; The code's low byte, as two hexadecimal digits.
    EndOfCode:
    cmpi.b #')',d0
    bne NotComplete
    bsr HexadecimalDigit
    ror.w #8,d0
    ror.b #4,d3
    bsr HexadecimalDigit
    ror.w #8,d0
    move.w d0,[a2]
    bra AfterName
    NotComplete:
    movea.l d6,a0
    bra.w Finish
    ReadInfinity:
    moveq #'N',d3
    bsr NextLetter
    bne NotComplete
    moveq #'F',d3
    bsr NextLetter
    bne NotComplete
    Infinity:
    move.w #1 << 8 | INFINITY_LETTER,[a2]
    AfterName:
    moveq #-1,d6
    tst.l d4
    bpl AfterNameInString
    move.b [a0],d0
    bne.w Return
    bra AllRead
    AfterNameInString:
    cmpa.l a0,a3
    bge.w Return
    AllRead:
    bset #ALL_READ_BIT,d4
    bra.w Return

    ; Gets the next character as a capital, and compares it with D3.
    NextLetter:
    bsr.w NextCharacter
    cmpi.b #'a',d0
    bcs CompareLetter
    cmpi.b #'z',d0
    bhi CompareLetter
    subi.b #'a' - 'A',d0
    CompareLetter:
    cmp.b d3,d0
    rts

    ; Gives the low four bits of D3 as a character in D0.
    HexadecimalDigit:
    move.b #$0F,d0
    and.b d3,d0
    cmpi.b #9,d0
    bls DigitDone
    addq.b #'A' - '9' - 1,d0
    DigitDone:
    addi.b #'0',d0
    rts
.endproc

;; Writes a <Decimal> as a string: with an exponent, as in " 1.50e+3", or with a point, as in "1500.00". One with an
;; exponent has a space in place of a minus. The string is "?" if it would be longer than <LONGEST_DECIMAL_TEXT>, or if
;; the <Decimal> has no digits.
;; In: 4(a7) = the string's address, 8(a7) = the <Decimal>'s address, 12(a7) = the <DecimalForm>'s address
;; Out: d0-d1, a0-a1 = changed, the parameters are off the stack
;; Keeps: d2-d7, a2-a6
.proc Dec2Str
    movem.l d2-d5,-[a7]
    link a6,#0
    movea.l [WriteDecimalCall::FORM,a6],a0
    move.l [a0],d5
    movea.l [WriteDecimalCall::TEXT,a6],a0
    movea.l [WriteDecimalCall::DECIMAL,a6],a1
    move.l [a1]+,d4
    addq.w #1,a0
    moveq #-LONGEST_DECIMAL_TEXT,d2 ; How many characters there are, less the most.
    moveq #0,d1
    move.b [a1]+,d1
    beq NoDigits
    btst #FIRST_BYTE_BIT,d4
    beq Positive
    move.b #'-',[a0]+
    bra SignWritten
    Positive:
    btst #FIRST_BYTE_BIT,d5
    bne CheckKind
    move.b #' ',[a0]+
    SignWritten:
    addq.w #1,d2
    CheckKind:
    move.b [a1],d0
    cmpi.b #NO_ROOM_LETTER,d0
    NoDigits:
    beq.w NoRoom
    ori.b #'a' - 'A',d0
    cmpi.b #'i',d0
    beq.w WriteInfinity
    cmpi.b #'n',d0
    bne Number

    ; Not a number: its code's low byte, in three digits.
    move.b #'N',[a0]+
    move.b #'A',[a0]+
    move.b #'N',[a0]+
    move.b #'(',[a0]+
    move.b #')',[3,a0]
    addq.w #5,d2
    moveq #0,d3
    cmpi.b #5,d1
    ble ReadCode
    moveq #5,d1
    ReadCode:
    bsr CodeDigit
    move.l d3,d0
    bsr CodeDigit
    asl.b #4,d3
    or.l d0,d3
    WriteCode:
    moveq #4,d0
    bra WriteNumber

    ; Takes the code's last hexadecimal digit. Without one, it goes on to write the code, and doesn't come back.
    CodeDigit:
    subq.w #1,d1
    ble WriteCode
    move.b [0,a1,d1.w],d3
    cmpi.b #'9',d3
    ble CodeDigitDone
    subq.b #'A' - '9' - 1,d3
    CodeDigitDone:
    andi.b #$0F,d3
    rts
    Number:
    cmpi.b #'0',[a1]
    bne CheckStyle
    moveq #1,d1
    moveq #0,d4
    CheckStyle:
    btst #FIRST_BYTE_BIT,d5
    bne.w WithPoint
    tst.w d5
    bgt WithExponent
    moveq #1,d5
    WithExponent:
    moveq #1,d0
    bsr CopyDigits
    move.w d1,d3
    ext.l d3
    subq.l #1,d3
    bgt WriteFraction
    cmpi.w #1,d5
    ble WriteExponent
    WriteFraction:
    bsr WritePoint
    move.w d3,d0
    bsr CopyDigits
    move.w d5,d0
    sub.w d1,d0
    bsr WriteZeros
    WriteExponent:
    addq.w #2,d2
    bgt NoRoom
    move.b #'e',[a0]+
    ext.l d4
    add.l d4,d3 ; The exponent of the first digit.
    blt NegativeExponent
    move.b #'+',[a0]+
    bra ExponentDigits
    NegativeExponent:
    move.b #'-',[a0]+
    neg.l d3
    ExponentDigits:
    moveq #0,d0

    ; Writes the number in D3, with at least one digit more than D0 has words.
    WriteNumber:
    lea [PowersOfTen,pc],a1
    FindPower:
    addq.w #2,d0
    cmp.w [-2,a1,d0.w],d3
    bcs SmallerPower
    cmpi.b #8,d0
    blt FindPower
    NextPower:
    divu [-2,a1,d0.w],d3
    WriteDigit:
    addq.w #1,d2
    bgt NoRoom
    addi.w #'0',d3
    move.b d3,[a0]+
    swap d3
    ext.l d3
    SmallerPower:
    subq.w #2,d0
    bgt NextPower
    beq WriteDigit
    bra SetLength

    ; Copies D0 digits. The flags are for D0. If there isn't room, it goes on at <NoRoom>.
    CopyDigits:
    ble CopyDone
    add.w d0,d2
    bgt NoRoom
    CopyDigit:
    move.b [a1]+,[a0]+
    subq.w #1,d0
    bgt CopyDigit
    CopyDone:
    rts
    WritePoint:
    addq.w #1,d2
    bgt NoRoom
    move.b #'.',[a0]+
    rts
    WriteZero:
    addq.w #1,d2
    bgt NoRoom
    move.b #'0',[a0]+

    ; Writes D0 zeros.
    WriteZeros:
    subq.w #1,d0
    bge WriteZero
    rts
    NoRoom:
    movea.l [WriteDecimalCall::TEXT,a6],a0
    move.w #1 << 8 | NO_ROOM_LETTER,[a0]
    bra Return
    WithPoint:
    move.w d1,d3
    add.w d4,d3 ; The digits before the point.
    ble BelowOne
    tst.w d4
    bge WholeNumber
    move.w d3,d0
    bsr CopyDigits
    bsr WritePoint
    moveq #0,d0
    sub.w d4,d0
    bra LastDigits
    WholeNumber:
    move.w d1,d0
    bsr CopyDigits
    move.w d4,d0
    bsr WriteZeros
    move.w d5,d0
    ble SetLength
    bsr WritePoint
    bsr WriteZeros
    bra SetLength
    BelowOne:
    moveq #1,d0
    bsr WriteZeros
    bsr WritePoint
    moveq #0,d0
    sub.w d3,d0
    bsr WriteZeros
    move.w d1,d0
    LastDigits:
    bsr CopyDigits
    move.w d4,d0
    add.w d5,d0
    bsr WriteZeros
    SetLength:
    movea.l [WriteDecimalCall::TEXT,a6],a0
    addi.w #LONGEST_DECIMAL_TEXT,d2
    move.b d2,[a0]
    Return:
    unlk a6
    movem.l [a7]+,d2-d5/a0
    adda.w #WRITE_DECIMAL_PARAMETERS,a7
    jmp [a0]
    WriteInfinity:
    move.b #'I',[a0]+
    move.b #'N',[a0]+
    move.b #'F',[a0]
    addq.w #3,d2
    bra SetLength
.endproc

;; The powers of ten that <Dec2Str> divides by.
PowersOfTen:
    .dbyt 10, 100, 1000, 10000
