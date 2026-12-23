; retrocore: style=strict
;; Macintosh Plus and SE ROMs: calculation with fixed point numbers ($4157B2-$415BDF and $40FDF4-$41021B)
;;
;; A *fixed point number* is a long with 16 bits after the point. A *fraction* is a long with 30 bits after the point,
;; so it goes from -2 to nearly 2. Most routines give the largest number for a result that is too large, and the
;; smallest for one that is too small, but <FracMul> of -2 by -2 gives 0.
;;
;; *Inside Macintosh*, Volume IV (INSIDEMAC4), lists the calls for fractions. The routines of the first part keep all
;; registers but A0, and take their parameters off the stack with <EnterMath> and <GiveShortResult::LeaveMath>.

;; Half of a right angle as a fixed point number: the angle for <FracSin> and <FracCos> is divided by it.
HALF_RIGHT_ANGLE = $C910

;; A right angle as a fixed point number.
RIGHT_ANGLE = $19220

;; The bits for the eighths of a turn in which a sine is found with the cosine's terms: 1, 2, 5 and 6.
COSINE_EIGHTHS = $66

;; The bits for the eighths of a turn in which a sine is less than 0: 4 to 7.
NEGATIVE_EIGHTHS = $F0

;; What <FracDiv> starts to count the quotient's bits from.
FRACTION_QUOTIENT_BITS = 31

;; What <FixDiv> starts to count them from.
FIXED_QUOTIENT_BITS = 17

;; The bits of <FixAtan2>'s case.
.enum ArctangentCase
    ;; The point's y is less than 0.
    Y_NEGATIVE_BIT = 0
    ;; Its x is less than 0.
    X_NEGATIVE_BIT = 1
    ;; Its y is larger than its x without their signs, so that x was divided by y.
    TURNED_BIT = 2
.endenum

;; The exponent for a 1 bit at the left of a long, as a 10-byte floating point number has it, for a fixed point number.
FIXED_EXPONENT = $400E

;; The same for a fraction.
FRACTION_EXPONENT = $4000

;; The bit of a floating point number's sign, in its first word.
FLOAT_SIGN = $8000

;; Its number.
FLOAT_SIGN_BIT = 15

;; A 10-byte floating point number.
.enum FloatingNumber
    ;; The sign, and the exponent plus $3FFF: a word.
    EXPONENT = 0
    ;; The digits, 8 bytes that start with a 1 bit, unless the number is 0.
    DIGITS = 2
    ;; The second half of those.
    LOW_DIGITS = 6
.endenum

;; The frame of the calls with fixed point numbers, from A6. While <GiveShortResult::LeaveMath> ends the call, the first
;; word of the parameters has how many bytes they are.
.enum MathCall
    LOCALS = 0
    ;; The last parameter, and for a call with one the only one.
    LAST = 8
    ;; The one before it, or for a call with 4 bytes of parameters the result.
    FIRST = 12
    ;; The result of a call with 8 bytes of parameters.
    RESULT = 16
.endenum

;; Multiplies two longs to 8 bytes: the LongMul trap.
;; In: 4(a7) = where to put the product, 8 bytes, 8(a7) = a long, 12(a7) = another long
;; Out: a7 = without the parameters, a0 = changed
;; Keeps: d0-d7, a1-a6
.proc LongMulRoutine
    bsr.w EnterMath
    moveq #1,d5
    movem.l [MathCall::FIRST,a6],d1-d2
    bsr.w GetSizes::Split
    bra FixMulRoutine::SignsKnown
    Store:
    tst.b d6
    bpl Positive
    neg.l d4
    negx.l d0
    Positive:
    movea.l [MathCall::LAST,a6],a0
    move.l d0,[a0]+
    move.l d4,[a0]
    move.w #3 * 4,[MathCall::LAST,a6]
    bra.w GiveShortResult::LeaveMath
.endproc

;; Multiplies two fractions, or a fraction and another number, whose kind the product has: the FracMul trap.
;; In: 4(a7) = the one, 8(a7) = the other
;; Out: a7 = without the parameters, (a7) = the product, a long that the caller has made room for, a0 = changed
;; Keeps: d0-d7, a1-a6
.proc FracMul
    bsr.w EnterMath
    moveq #-1,d5
    bra FixMulRoutine::Multiply
.endproc

;; Multiplies two fixed point numbers, or such a number and another one, whose kind the product has: the FixMul trap.
;; In: 4(a7) = the one, 8(a7) = the other
;; Out: a7 = without the parameters, (a7) = the product, a long that the caller has made room for, a0 = changed
;; Keeps: d0-d7, a1-a6
.proc FixMulRoutine
    bsr.w EnterMath
    moveq #0,d5
    Multiply:
    bsr.w GetSizes

    ; A factor of $10000 only moves the other one.
    SignsKnown:
    moveq #1,d4
    swap d4
    cmp.l d4,d1
    bne NotFirst
    move.l d2,d1
    bra OnlyMove
    NotFirst:
    cmp.l d4,d2
    bne MultiplyAll
    OnlyMove:
    moveq #0,d0
    moveq #0,d4
    move.w d1,d4
    swap d4
    swap d1
    move.w d1,d0
    bra HavePart

    ; Four products of 16 bits each, to 64 bits in D0 and D4.
    MultiplyAll:
    move.w d2,d4
    mulu d1,d4
    swap d2
    move.w d2,d3
    mulu d1,d3
    swap d1
    move.w d2,d0
    mulu d1,d0
    swap d2
    mulu d1,d2
    add.l d3,d2
    moveq #0,d3
    move.w d2,d3
    swap d3
    move.w d3,d2
    swap d2
    add.l d3,d4
    addx.l d2,d0

    ; D5 says which of the bits are the result.
    HavePart:
    tst.l d5
    beq TakeMiddle
    bpl LongMulRoutine::Store
    add.l d4,d4
    addx.l d0,d0
    add.l d4,d4
    addx.l d0,d0
    bra Round
    TakeMiddle:
    swap d0
    tst.w d0
    bne GiveLargest
    swap d4
    move.w d4,d0
    Round:
    tst.l d4
    bpl CheckSize
    addq.l #1,d0
    bcs GiveLargest
    CheckSize:
    tst.l d0
    bmi GiveLargest
    tst.b d6
    beq GiveResult
    neg.l d0

    ;; Ends a call with 8 bytes of parameters.
    ;; In: d0 = the result
    GiveResult:
    move.w #2 * 4,[MathCall::LAST,a6]
    move.l d0,[MathCall::RESULT,a6]
    bra GiveShortResult::LeaveMath
.endproc

;; Ends a call with 4 bytes of parameters.
;; In: d0 = the result, a6 = <MathCall>'s frame
.proc GiveShortResult
    move.w #4,[MathCall::LAST,a6]
    move.l d0,[MathCall::FIRST,a6]

    ;; Ends a call that <EnterMath> began, and returns to its caller. The first word of the parameters says how many
    ;; bytes to drop.
    LeaveMath:
    movem.l [a7]+,d0-d6/a1
    unlk a6
    movea.l [a7]+,a0
    adda.w [a7],a7
    jmp [a0]
.endproc

;; Begins a call: makes its <MathCall> frame, and saves the registers.
;; In: 4(a7) = the return address of the call itself
;; Out: a6 = the frame, a0 = changed
;; Keeps: d0-d7, a1-a5
.proc EnterMath
    movea.l [a7]+,a0
    link a6,#0
    movem.l d0-d6/a1,-[a7]
    jmp [a0]
.endproc

;; Gets the last two parameters without their signs.
;; In: a6 = <MathCall>'s frame
;; Out: d1 = the last one's size, d2 = the size of the one before it, d6 = -1 if the result is less than 0, or else 0, a
;;   byte
;; Keeps: d0, d3-d5, d7, a0-a7
.proc GetSizes
    movem.l [MathCall::LAST,a6],d1-d2

    ;; Does it for D1 and D2.
    Split:
    tst.l d1
    smi d6
    bpl FirstDone
    neg.l d1
    FirstDone:
    tst.l d2
    bpl Done
    neg.l d2
    not.b d6
    Done:
    rts
.endproc

;; Gives the largest number, or with a sign the smallest, as the result of a call with 8 bytes of parameters.
;; In: d6 = the sign, as from <GetSizes>, a6 = <MathCall>'s frame
.proc GiveLargest
    moveq #1,d0
    ror.l #1,d0
    tst.b d6
    bne FixMulRoutine::GiveResult
    subq.l #1,d0
    bra FixMulRoutine::GiveResult
.endproc

;; Divides to a fraction: the FracDiv trap.
;; In: 4(a7) = what to divide by, 8(a7) = what to divide, a number of the same kind
;; Out: a7 = without the parameters, (a7) = the quotient, a long that the caller has made room for, a0 = changed
;; Keeps: d0-d7, a1-a6
.proc FracDiv
    bsr EnterMath
    moveq #FRACTION_QUOTIENT_BITS,d3
    bra FixDiv::Divide
.endproc

;; Divides to a fixed point number: the FixDiv trap.
;; In: 4(a7) = what to divide by, 8(a7) = what to divide, a number of the same kind
;; Out: a7 = without the parameters, (a7) = the quotient, a long that the caller has made room for, a0 = changed
;; Keeps: d0-d7, a1-a6
.proc FixDiv
    bsr EnterMath
    moveq #FIXED_QUOTIENT_BITS,d3
    Divide:
    bsr GetSizes
    moveq #0,d0
    tst.l d1
    bne CheckDivisor

    ; Something divided by 0 is the largest number.
    bra GiveLargest

    ; Moves both to the left as far as they go, and counts the quotient's bits.
    ShiftDivisor:
    addq.w #1,d3
    add.l d1,d1
    CheckDivisor:
    bpl ShiftDivisor
    tst.l d2
    beq FixMulRoutine::GiveResult
    bra CheckDividend
    ShiftDividend:
    subq.w #1,d3
    add.l d2,d2
    CheckDividend:
    bpl ShiftDividend
    tst.w d3
    ble FixMulRoutine::GiveResult
    .if SE_ROM
    cmpi.w #32,d3
    blt TryBit
    bgt GiveLargest
    cmp.l d1,d2
    bcs BitDone
    .else
    cmpi.w #FRACTION_QUOTIENT_BITS,d3
    ble TryBit
    .endif
    bra GiveLargest
    NextBit:
    add.l d0,d0
    add.l d2,d2
    bcs SetBit
    TryBit:
    cmp.l d1,d2
    bcs BitDone
    SetBit:
    sub.l d1,d2
    addq.w #1,d0
    BitDone:
    dbf d3,NextBit

    ; The last bit is for rounding.
    lsr.l #1,d0
    bcc.w FixMulRoutine::CheckSize
    addq.l #1,d0
    bra.w FixMulRoutine::CheckSize
.endproc

;; Finds a square root: the FracSqrt trap. Its parameter is a fraction from 0 to nearly 4, without a sign.
;; In: 4(a7) = the fraction
;; Out: a7 = without the parameter, (a7) = the root, a long that the caller has made room for, a0 = changed
;; Keeps: d0-d7, a1-a6
.proc FracSqrt
    bsr.w EnterMath
    move.l [MathCall::LAST,a6],d3
    moveq #0,d0
    moveq #1,d1
    ror.l #2,d1
    moveq #0,d2
    moveq #32 - 1,d4
    NextBit:
    sub.l d1,d3
    subx.l d0,d2
    bcc BitFound
    add.l d1,d3
    addx.l d0,d2

    ; The carry flag was set if the bit is 0. It is the bit turned round.
    BitFound:
    eori #$10,ccr
    addx.l d0,d0
    add.l d3,d3
    addx.l d2,d2
    add.l d3,d3
    addx.l d2,d2
    dbf d4,NextBit

    ; The last bit is for rounding.
    lsr.l #1,d0
    bcc.w GiveShortResult
    addq.l #1,d0
    bra.w GiveShortResult
.endproc

;; Divides two words to a fixed point number: the FixRatio trap. It isn't rounded. 0 by 0 gives 1, another number by 0
;; $7FFFFFFF or $80000001, and -32768 by -1 $80000000.
;; In: 4(a7) = what to divide by, a word, 6(a7) = what to divide, a word
;; Out: a7 = without the parameters, (a7) = the quotient, a long that the caller has made room for, a0 = changed
;; Keeps: d0-d7, a1-a6
.proc FixRatioRoutine
    bsr.w EnterMath
    movem.w [MathCall::LAST,a6],d1-d2
    cmp.w d1,d2
    beq AreEqual
    bsr.w GetSizes::Split
    tst.l d1
    bne Divide
    moveq #-1,d0
    lsr.l #1,d0
    bra SetSign
    Divide:
    divs d1,d2
    move.w d2,d0
    swap d0
    clr.w d2
    divu d1,d2
    move.w d2,d0
    SetSign:
    tst.b d6
    beq Give
    neg.l d0
    Give:
    bra.w GiveShortResult
    AreEqual:
    moveq #1,d0
    swap d0
    bra.w GiveShortResult
.endproc

;; Gets a long's low word: the LoWord trap.
;; In: 4(a7) = the long
;; Out: a7 = without the parameter, (a7) = the word, that the caller has made room for
;; Keeps: d0-d7, a0-a6
.proc LoWord
    move.w [6,a7],[8,a7]
    bra HiWord::DropLong
.endproc

;; Gets a long's high word: the HiWord trap.
;; In: 4(a7) = the long
;; Out: a7 = without the parameter, (a7) = the word, that the caller has made room for
;; Keeps: d0-d7, a0-a6
.proc HiWord
    move.w [4,a7],[8,a7]

    ; The return address goes over the parameter.
    DropLong:
    move.l [a7]+,[a7]
    rts
.endproc

;; Rounds a fixed point number to a whole number: the FixRound trap. For a number less than 0 the result isn't the
;; nearest one: it takes away a half and then rounds down, so that -1 gives -2. In the Macintosh SE it is the nearest
;; one.
;; In: 4(a7) = the number
;; Out: a7 = without the parameter, (a7) = the whole number, a word that the caller has made room for, d0-d1 = changed,
;;   and a0 in the SE
;; Keeps: d2-d7, a1-a6
.proc FixRound
    .if SE_ROM
    movea.l [a7]+,a0
    .endif
    moveq #1,d1
    ror.w #1,d1
    .if SE_ROM
    move.l [a7]+,d0
    .else
    move.l [4,a7],d0
    .endif
    bpl AddHalf
    .if SE_ROM
    not.w d1
    .else
    neg.l d1
    .endif
    AddHalf:
    add.l d1,d0
    bvc Give
    .if SE_ROM
    moveq #-2,d0
    ror.l #1,d0
    .else
    bpl TooLarge
    subq.w #1,d1
    TooLarge:
    swap d1
    move.l d1,d0
    .endif
    Give:
    swap d0
    .if SE_ROM
    move.w d0,[a7]
    jmp [a0]
    .else
    move.w d0,[8,a7]
    bra HiWord::DropLong
    .endif
.endproc

;; Finds a cosine: the FracCos trap.
;; In: 4(a7) = the angle in radians, a fixed point number
;; Out: a7 = without the parameter, (a7) = the cosine, a fraction, a long that the caller has made room for,
;;   a0 = changed
;; Keeps: d0-d7, a1-a6
.proc FracCos
    bsr.w EnterMath

    ; A cosine is the sine two eighths of a turn further.
    moveq #2,d6
    bra FracSin::Find
.endproc

;; Finds a sine: the FracSin trap.
;; In: 4(a7) = the angle in radians, a fixed point number
;; Out: a7 = without the parameter, (a7) = the sine, a fraction, a long that the caller has made room for, a0 = changed
;; Keeps: d0-d7, a1-a6
.proc FracSin
    bsr.w EnterMath
    moveq #0,d6
    Find:
    move.l [MathCall::LAST,a6],d3
    bpl AngleKnown
    tst.l d6
    bne MakePositive

    ; The sine for an angle less than 0 is that of the opposite angle half a turn further. The cosine is the same for
    ; both.
    addq.w #4,d6
    MakePositive:
    neg.l d3
    AngleKnown:
    move.l #HALF_RIGHT_ANGLE,d5

    ; D6 becomes which eighth of a turn it is, and D3 the rest, which counts back from the end in every second one.
    divu d5,d3
    add.l d3,d6
    clr.w d3
    swap d3
    btst #0,d6
    beq RestKnown
    sub.w d5,d3
    neg.w d3

    ; Half of the rest as a fraction, and its square in D5.
    RestKnown:
    swap d3
    lsr.l #3,d3
    move.l a2,-[a7]

    ; Room for the results of the four calls.
    .if SE_ROM
    suba.w #4 * 4,a7
    .else
    suba.l #4 * 4,a7
    .endif
    move.l d3,-[a7]
    move.l d3,-[a7]
    bsr.w FracMul
    move.l [a7]+,d5
    move.b #COSINE_EIGHTHS,-[a7]
    btst d6,[a7]+
    bne TakeCosine
    lea [SineTerms,pc],a2
    moveq #4,d4
    bra Sum
    TakeCosine:
    lea [CosineTerms,pc],a2
    moveq #8,d4

    ; Each step multiplies by the square and adds the next number of the table. The last result is the next factor.
    Sum:
    move.l [4,a2,d4.w],-[a7]
    NextTerm:
    move.l d5,-[a7]
    bsr.w FracMul
    move.l [0,a2,d4.w],d0
    add.l d0,[a7]
    subq.w #4,d4
    bpl NextTerm
    move.b #COSINE_EIGHTHS,-[a7]
    btst d6,[a7]+
    bne HaveSize
    move.l d3,-[a7]
    jsr [FracMul,pc]
    HaveSize:
    move.l [a7]+,d0
    movea.l [a7]+,a2
    move.b #NEGATIVE_EIGHTHS,-[a7]
    btst d6,[a7]+
    beq Give
    neg.l d0
    Give:
    bra.w GiveShortResult
.endproc

;; What to multiply the powers of half an angle by to get its sine: the first, third and fifth power. Fractions.
SineTerms:
    .byte $7F, $FF, $D6, $09
    .byte $AA, $B3, $31, $4D
    .byte $10, $A2, $08, $E5

;; What to multiply the powers of half an angle by to get its cosine: for 1, the second, fourth and sixth power.
;; Fractions.
CosineTerms:
    .byte $40, $00, $00, $00
    .byte $80, $00, $11, $A7
    .byte $2A, $A7, $F2, $9A
    .byte $FA, $6E, $2A, $42

;; Finds the angle to a point: the FixAtan2 trap. For $80000000 as one of the two it can give a wrong one, as only the
;; low word of what is to be the largest number is corrected.
;; In: 4(a7) = the point's y, 8(a7) = its x, a number of the same kind
;; Out: a7 = without the parameters, (a7) = the angle in radians, a fixed point number from -3.14 to 3.14, a long that
;;   the caller has made room for, a0 = changed
;; Keeps: d0-d7, a1-a6
.proc FixAtan2
    bsr.w EnterMath
    moveq #0,d6
    move.l [MathCall::FIRST,a6],d3
    bpl XKnown
    addq.w #1 << ArctangentCase::X_NEGATIVE_BIT,d6
    neg.l d3
    bpl XKnown
    subq.w #1,d3
    XKnown:
    move.l [MathCall::LAST,a6],d0
    bpl YKnown
    addq.w #1 << ArctangentCase::Y_NEGATIVE_BIT,d6
    neg.l d0
    bpl YKnown
    subq.w #1,d0
    YKnown:
    move.l a2,-[a7]

    ; Room for the results of the eight calls.
    .if SE_ROM
    suba.w #8 * 4,a7
    .else
    suba.l #8 * 4,a7
    .endif

    ; Divides the smaller one by the other. If it is 0, so is the angle.
    cmp.l d3,d0
    ble NotTurned
    addq.w #1 << ArctangentCase::TURNED_BIT,d6
    move.l d3,-[a7]
    beq NoX
    move.l d0,-[a7]
    bra Divide
    NoX:
    move.l d3,d0
    IsZero:
    .if SE_ROM
    adda.w #8 * 4 + 4,a7
    .else
    adda.l #8 * 4 + 4,a7
    .endif
    bra AngleKnown
    NotTurned:
    move.l d0,-[a7]
    beq IsZero
    move.l d3,-[a7]
    Divide:
    bsr.w FracDiv
    move.l [a7],d3
    move.l [a7],-[a7]
    bsr.w FracMul
    move.l [a7]+,d5
    lea [ArctangentTerms,pc],a2
    move.l [5 * 4,a2],-[a7]
    moveq #4 * 4,d4
    NextTerm:
    move.l d5,-[a7]
    bsr.w FracMul
    move.l [0,a2,d4.w],d0
    add.l d0,[a7]
    subq.w #4,d4
    bpl NextTerm

    ; The rest is a multiple of the quotient itself. From a fraction to a fixed point number it loses 14 bits.
    move.l d3,-[a7]
    jsr [FracMul,pc]
    move.l [a7]+,d0
    moveq #14,d2
    lsr.l d2,d0
    bcc AngleKnown
    addq.l #1,d0
    AngleKnown:
    movea.l [a7]+,a2
    move.l #RIGHT_ANGLE,d5
    btst #ArctangentCase::TURNED_BIT,d6
    beq NotTurnedBack
    sub.l d5,d0
    neg.l d0
    NotTurnedBack:
    btst #ArctangentCase::X_NEGATIVE_BIT,d6
    beq SideKnown
    lsl.l #1,d5
    sub.l d5,d0
    neg.l d0
    SideKnown:
    btst #ArctangentCase::Y_NEGATIVE_BIT,d6
    beq Give
    neg.l d0
    Give:
    bra.w FixMulRoutine::GiveResult
.endproc

;; What to multiply the odd powers of a number up to 1 by to get the angle whose tangent it is, from the first power to
;; the eleventh. Fractions.
ArctangentTerms:
    .byte $3F, $FF, $A0, $73
    .byte $EA, $B6, $4E, $BE
    .byte $0C, $62, $F7, $2C
    .byte $F8, $8C, $77, $F2
    .byte $03, $5E, $92, $FE
    .byte $FF, $3F, $FE, $62

;; Makes a floating point number from a fixed point number: the Fix2X trap.
;; In: 4(a7) = the number, 8(a7) = where to put the <FloatingNumber>, which stays on the stack as the result
;; Out: a7 = without the number, d0-d1 = changed, a0-a1 = changed
;; Keeps: d2-d7, a2-a6
.proc Fix2X
    move.w #FIXED_EXPONENT,d1
    bra Frac2X::Make
.endproc

;; Makes a floating point number from a fraction: the Frac2X trap.
;; In: 4(a7) = the number, 8(a7) = where to put the <FloatingNumber>, which stays on the stack as the result
;; Out: a7 = without the number, d0-d1 = changed, a0-a1 = changed
;; Keeps: d2-d7, a2-a6
.proc Frac2X
    move.w #FRACTION_EXPONENT,d1
    Make:
    movea.l [a7]+,a0
    move.l [a7]+,d0
    bne NotZero
    moveq #0,d1
    bra Store
    NotZero:
    bpl Shift
    addi.w #FLOAT_SIGN,d1
    neg.l d0
    bmi Store

    ; Moves the digits left until they start with a 1 bit.
    Shift:
    subq.w #1,d1
    lsl.l #1,d0
    bpl Shift
    Store:
    movea.l [a7],a1
    move.w d1,[a1]
    move.l d0,[FloatingNumber::DIGITS,a1]
    clr.l [FloatingNumber::LOW_DIGITS,a1]
    jmp [a0]
.endproc

;; Makes a fixed point number from a floating point number: the X2Fix trap.
;; In: 4(a7) = the address of the <FloatingNumber>
;; Out: a7 = without the parameter, (a7) = the number, a long that the caller has made room for, d0-d1 = changed, a0-a1
;;   = changed
;; Keeps: d2-d7, a2-a6
.proc X2Fix
    move.w #FIXED_EXPONENT,d1
    bra X2Frac::Make
.endproc

;; Makes a fraction from a floating point number: the X2Frac trap.
;; In: 4(a7) = the address of the <FloatingNumber>
;; Out: a7 = without the parameter, (a7) = the number, a long that the caller has made room for, d0-d1 = changed, a0-a1
;;   = changed
;; Keeps: d2-d7, a2-a6
.proc X2Frac
    move.w #FRACTION_EXPONENT,d1

    ; D1 becomes how far to move the digits right.
    Make:
    movem.l [a7]+,a0-a1
    move.w [a1],d0
    bclr #FLOAT_SIGN_BIT,d0
    sub.w d0,d1
    blt TooLarge
    move.l [FloatingNumber::DIGITS,a1],d0
    tst.w d1
    bne NotLargest
    tst.w [FloatingNumber::LOW_DIGITS,a1]
    bra RoundBySign
    NotLargest:
    cmpi.w #32,d1
    blt Shift
    bne IsZero
    moveq #0,d0
    tst.w [FloatingNumber::DIGITS,a1]
    RoundBySign:
    bmi RoundUp
    bra SetSign
    Shift:
    lsr.l d1,d0
    bcc SetSign
    RoundUp:
    addq.l #1,d0
    bcs TooLarge
    SetSign:
    tst.w [a1]
    bmi Negate
    tst.l d0
    bmi TooLarge

    ;; Gives the result, and returns.
    ;; In: d0 = the result, a0 = the return address, a7 = the result's place
    Give:
    move.l d0,[a7]
    jmp [a0]
    IsZero:
    moveq #0,d0
    Negate:
    neg.l d0
    ble Give
    TooLarge:
    tst.w [a1]

    ;; Gives the largest number, or the smallest.
    ;; In: negative = set for the smallest, a0 = the return address, a7 = the result's place
    Limit:
    bpl Largest
    moveq #1,d0
    bra Turn
    Largest:
    .if SE_ROM
    moveq #0,d0
    .else
    clr.l d0
    .endif
    subq.l #2,d0
    Turn:
    ror.l #1,d0
    bra Give
.endproc

;; Rounds a fixed point number to a long: the Fix2Long trap.
;; In: 4(a7) = the number
;; Out: a7 = without the parameter, (a7) = the whole number, a long that the caller has made room for, d0-d1 = changed,
;;   a0 = changed
;; Keeps: d2-d7, a1-a6
.proc Fix2Long
    moveq #16,d1
    bra Frac2Fix::Shift
.endproc

;; Rounds a fraction to a fixed point number: the Frac2Fix trap. In the Macintosh Plus rounding only adds to the low
;; word, so what is nearly 1 gives 0.
;; In: 4(a7) = the fraction
;; Out: a7 = without the parameter, (a7) = the fixed point number, a long that the caller has made room for, d0-d1 =
;;   changed, a0 = changed
;; Keeps: d2-d7, a1-a6
.proc Frac2Fix
    moveq #30 - 16,d1
    Shift:
    movea.l [a7]+,a0
    move.l [a7]+,d0
    bpl Positive
    neg.l d0
    lsr.l d1,d0
    bcc Negate
    .if SE_ROM
    addq.l #1,d0
    .else
    addq.w #1,d0
    .endif
    Negate:
    neg.l d0
    bra X2Frac::Give
    Positive:
    lsr.l d1,d0
    bcc X2Frac::Give
    .if SE_ROM
    addq.l #1,d0
    .else
    addq.w #1,d0
    .endif
    bra X2Frac::Give
.endproc

;; Makes a fixed point number from a long: the Long2Fix trap.
;; In: 4(a7) = the long
;; Out: a7 = without the parameter, (a7) = the fixed point number, a long that the caller has made room for, d0-d1 =
;;   changed, a0 = changed
;; Keeps: d2-d7, a1-a6
.proc Long2Fix
    moveq #16,d1
    bra Fix2Frac::Shift
.endproc

;; Makes a fraction from a fixed point number: the Fix2Frac trap.
;; In: 4(a7) = the fixed point number
;; Out: a7 = without the parameter, (a7) = the fraction, a long that the caller has made room for, d0-d1 = changed, a0 =
;;   changed
;; Keeps: d2-d7, a1-a6
.proc Fix2Frac
    moveq #30 - 16,d1
    Shift:
    movea.l [a7]+,a0
    move.l [a7]+,[a7]
    move.l [a7],d0
    asl.l d1,d0
    bvc X2Frac::Give
    move.l [a7],d1
    bra X2Frac::Limit
.endproc
