; retrocore: style=strict
;; Floating point: the real arithmetic handlers, the conversions from integers and to them, the powers of ten, and
;; `CompareReals`.
;;
;; A real is a single of the IEEE's Task P754, which had not finished its standard then (A3PTRM). It is 4 bytes, pushed
;; high word first: the high word holds the sign (bit 15), an 8-bit exponent biased by `REAL_BIAS` (bits 14-7), and the
;; mantissa's top 7 bits; the low word holds its low 16 bits. The mantissa's top bit is not stored: it is 1, but for
;; exponent 0, which is 0 or a number too small to normalize. Exponent $FF is an infinity, or with a mantissa other
;; than 0 a NaN, not a number: a signaling one when `NAN_SIGNALING` is set.
;;
;; The routines unpack reals into 6 bytes of zero page (see <REAL_SIGN>) to work on them. An exception sets its bit in
;; <SyscomRecord::REAL_EXCEPTIONS>, and is an execution error when that bit is set in <SyscomRecord::REAL_TRAPS> too.

.if SYSTEM_UTILITIES
;; What the dispatch tables have for the real opcodes and standard procedures in the later System Utilities'
;; interpreter: reports <ERROR_UNIMPLEMENTED>.
.if VERSION < 110
NoRealMath:
    jmp ExecutionError::Unimplemented
.else
NoRealMath = ExecutionError::Unimplemented
.endif
.else

; Reals.

;; The exponent of 1.0, which every exponent is biased by.
REAL_BIAS = $7F

;; The exponent of an infinity or a NaN.
REAL_NOT_FINITE = $FF

;; The guard byte's bit 0, which a right shift of the mantissa sets when it shifts out a 1, so the result is known
;; to be inexact.
GUARD_STICKY = $01

;; The bits of a mantissa, with its hidden 1.
MANTISSA_BITS = 24

;; The quotient bits <RealMath::DivideMantissas> works out: the mantissa's and the guard byte's.
QUOTIENT_BITS = 32

;; At how many places <RealMath::Denormalize> makes a result 0 instead of shifting it. 1.0's is one less.
.if VERSION >= 110
DENORMAL_SHIFTS = MANTISSA_BITS + 2
.else
DENORMAL_SHIFTS = MANTISSA_BITS + 1
.endif

;; The exponent of 2 to the 15th, which <RealMath::PopIntegerAsReal> counts down from.
INTEGER_EXPONENT = REAL_BIAS + 15

;; With X = S, as TSX leaves it, the offset from <Stack> of the real on top of the stack's high byte: its sign and
;; the exponent's top 7 bits.
TOP_REAL_SIGN = 4

; NaNs.

;; An unpacked NaN's bit, in its mantissa's high byte, for one that signals: from 1.1, using it is <EXCEPTION_INVALID>.
NAN_SIGNALING = $40

;; The middle byte of the mantissa of the NaN from adding infinities with no sum.
NAN_ADD = 2

;; The same, from dividing 0 by 0 or an infinity by an infinity.
NAN_DIVIDE = 4

;; The same, from multiplying 0 by an infinity.
NAN_MULTIPLY = 8

;; The same, from a warning mode result that lost none of the places its denormalized operand had, or
;; from 1.1 fewer than it had: its low bits mean nothing.
NAN_UNNORMALIZED = $0C

; How SyscomRecord::REAL_ROUNDING says to round: 0 is toward 0.

;; Rounds to the nearest real, or to the even one of two as near.
ROUND_TO_NEAREST = $80

;; Rounds toward plus infinity.
ROUND_UP = $40

;; Rounds toward minus infinity.
ROUND_DOWN = $20

; SyscomRecord::REAL_MODE's bits.

;; Set for the warning mode: a denormalized number is used as it is, and dividing by one is invalid. Clear for the
;; normalizing mode.
MODE_WARNING = $80

;; Set for the affine mode: minus infinity is less than every number and plus infinity greater. Clear for the
;; projective mode, whose one infinity has no order.
MODE_AFFINE = $40

;; The powers of ten <POT at StandardProcedures::PowerOfTen> has, 1.0E0 to 1.0E38.
POWERS_OF_TEN = 39

;; One entry of <RealMath::PowersOfTen>: a real, its high word first, as <POT at StandardProcedures::PowerOfTen> pushes
;; it.
;; Parameters:
;;   power = the power of ten it is; the entries go in order from 0
;;   high = the real's high word: the sign, the exponent and the mantissa's top 7 bits
;;   low = its low word: the mantissa's low 16 bits
.macro PowerOfTen power, high, low
    .assert * = PowersOfTen + REAL_SIZE * power, "PowersOfTen's entries are in order of their powers."
    .word high, low
.endmacro

;; The floating-point routines, which pop reals into the unpacked reals <RealMath::Right> and <RealMath::Left>, work on
;; them into <Result>, and push it.
.scope RealMath

;; The top operand, popped first. Its bytes are also <Pointer>, <Pointer2> and <ProcedureNumber>.
Right = Pointer

;; The operand below it. Its bytes are also <Buffer>, <Procedure> and <Mark>.
Left = Buffer

;; How many places a result must be shifted right to be denormalized, or 0.
ShiftsNeeded = Work3

;; In the warning mode, how many places the denormalized operands were shifted left to normalize them. <NormalizeResult>
;; takes one off, which makes 0 into $FF, for a result it finds no room in the exponent to normalize.
OperandShifts = Work3 + 1

;; Pops a real into an unpacked real, and clears its guard byte. It gives a denormalized real the exponent 1, its
;; mantissa's top bit clear.
;; In: X = where to: <Right> or <Left>; Stack = under the return address, the real
;; Keeps: X, Y
.proc PopReal

    ;; The return address, less one.
    Caller = Work2

    pla
    sta Caller
    pla
    sta Caller+1
    lda #0
    sta REAL_GUARD,x
    sta REAL_SIGN,x
    sta REAL_EXPONENT,x

    ; The low word is the mantissa's two low bytes.
    pla
    sta REAL_MANTISSA+2,x
    pla
    sta REAL_MANTISSA+1,x

    ; The high word's low byte: its bit 7 is the exponent's low bit, and the rest the mantissa's top bits, under
    ; the hidden 1.
    pla
    rol a
    rol REAL_EXPONENT,x
    sec
    ror a
    sta REAL_MANTISSA,x

    ; Its high byte: the sign, then the exponent's top 7 bits.
    pla
    clc
    rol a
    ror REAL_SIGN,x
    ora REAL_EXPONENT,x
    sta REAL_EXPONENT,x

    ; An infinity, a NaN, 0 or a denormalized real has no hidden 1.
    cmp #REAL_NOT_FINITE
    beq ClearHidden
    cmp #0
    bne Return
    lda REAL_MANTISSA+2,x
    bne Denormalized
    lda REAL_MANTISSA+1,x
    bne Denormalized
    lda REAL_MANTISSA,x
    cmp #$80
    beq ClearHidden
    Denormalized:
    lda #1
    sta REAL_EXPONENT,x
    ClearHidden:
    rol REAL_MANTISSA,x
    clc
    ror REAL_MANTISSA,x

    ; Return past the JSR, whose address is one less than the return's.
    Return:
    inc Caller
    bne Go
    inc Caller+1
    Go:
    jmp (Caller)
.endproc

;; Packs an unpacked real and pushes it, changing the unpacked real's exponent. Its guard byte is dropped, so it
;; must already be rounded.
;; In: X = the unpacked real: <Right>, <Left> or <Result>
;; Keeps: X, Y
.proc PushReal

    ;; The return address, less one.
    Caller = Work2

    pla
    sta Caller
    pla
    sta Caller+1

    ; A denormalized real's exponent goes back to 0.
    lda REAL_EXPONENT,x
    cmp #1
    bne Pack
    lda REAL_MANTISSA,x
    bmi Pack
    lda #0
    sta REAL_EXPONENT,x

    ; The high word's high byte: the sign, then the exponent's top 7 bits.
    Pack:
    lda REAL_EXPONENT,x
    clc
    ror a
    ora REAL_SIGN,x
    pha

    ; Its low byte: the exponent's low bit in place of the hidden 1.
    lda REAL_MANTISSA,x
    rol a
    ror REAL_EXPONENT,x
    ror a
    pha

    ; The low word: the mantissa's two low bytes.
    lda REAL_MANTISSA+1,x
    pha
    lda REAL_MANTISSA+2,x
    pha

    ; Return past the JSR, whose address is one less than the return's.
    inc Caller
    bne Return
    inc Caller+1
    Return:
    jmp (Caller)
.endproc

;; Makes <Result> a quiet NaN.
;; In: A = what went wrong, <NAN_ADD> or another
;; Keeps: X, Y
.proc MakeNan
    sta Result+REAL_MANTISSA+1
    lda #0
    sta Result+REAL_MANTISSA+2
    sta Result+REAL_MANTISSA
    sta Result+REAL_SIGN
    lda #REAL_NOT_FINITE
    sta Result+REAL_EXPONENT
    rts
.endproc

;; Clears <Result> and the shift counts, and looks for a NaN among the operands. From 1.1 a
;; signaling one is <EXCEPTION_INVALID>, which ends the handler when it is trapped, and is made quiet.
;; Out: Carry = set when there is a NaN; X = it, or of two the one with the greater middle byte
.proc CheckNans
    lda #0
    sta ShiftsNeeded
    sta OperandShifts
    sta Result+REAL_SIGN
    sta Result+REAL_EXPONENT
    sta Result+REAL_MANTISSA
    sta Result+REAL_MANTISSA+1
    sta Result+REAL_MANTISSA+2
    sta Result+REAL_GUARD

    ; Is Right one? With A = $FF, BIT tests for 0.
    lda #REAL_NOT_FINITE
    cmp Right+REAL_EXPONENT
    bne RightIsNumber
    bit Right+REAL_MANTISSA
    bne RightIsNan
    bit Right+REAL_MANTISSA+1
    bne RightIsNan
    bit Right+REAL_MANTISSA+2
    bne RightIsNan
    RightIsNumber:
    cmp Left+REAL_EXPONENT
    beq CheckLeft
    clc
    rts

    ; Is Left one too?
    RightIsNan:
    cmp Left+REAL_EXPONENT
    bne TakeRight
    bit Left+REAL_MANTISSA
    bne Both
    bit Left+REAL_MANTISSA+1
    bne Both
    bit Left+REAL_MANTISSA+2
    bne Both
    TakeRight:
    ldx #Right
    jmp Found

    ; Both: does either signal? 1.0 tests bit 7, which PopReal has cleared, so there none does.
    Both:
    bit Right+REAL_MANTISSA
.if VERSION >= 110
    bvs Signal
.else
    bmi Signal
.endif
    bit Left+REAL_MANTISSA
.if VERSION >= 110
    bvc TakeGreater
.else
    bpl TakeGreater
.endif
    Signal:
    RaiseException EXCEPTION_INVALID
    beq QuietBoth
    Trap:
    pla
    pla
    jmp ExecutionError::FloatingPoint
    QuietBoth:
.if VERSION >= 110
    lda Right+REAL_MANTISSA
    and #<~NAN_SIGNALING
    sta Right+REAL_MANTISSA
    lda Left+REAL_MANTISSA
    and #<~NAN_SIGNALING
    sta Left+REAL_MANTISSA
.else
    asl Right+REAL_MANTISSA
    lsr Right+REAL_MANTISSA
    asl Left+REAL_MANTISSA
    lsr Left+REAL_MANTISSA
.endif

    ; Take the one with the greater middle byte.
    TakeGreater:
    lda Right+REAL_MANTISSA+1
    cmp Left+REAL_MANTISSA+1
    bcs TakeRight
    ldx #Left
    sec
    rts

    ; Right is not one. Is Left?
    CheckLeft:
    bit Left+REAL_MANTISSA
    bne TakeLeft
    bit Left+REAL_MANTISSA+1
    bne TakeLeft
    bit Left+REAL_MANTISSA+2
    bne TakeLeft
    clc
    rts
    TakeLeft:
    ldx #Left

    ; One: does it signal? 1.0 tests bit 7 here too.
    Found:
    lda REAL_MANTISSA,x
.if VERSION >= 110
    and #NAN_SIGNALING
    beq Quiet
.else
    bpl Quiet
.endif
    RaiseException EXCEPTION_INVALID
    bne Trap
    Quiet:
.if VERSION >= 110
    lda REAL_MANTISSA,x
    and #<~NAN_SIGNALING
.else
    asl a
    lsr a
.endif
    sta REAL_MANTISSA,x
    sec
    rts
.endproc

;; Normalizes a denormalized operand, leaving its exponent 1 and counting the shifts. Any other it leaves alone.
;; In: X = the unpacked real: <Right> or <Left>
;; Out: ShiftsNeeded = the shifts, added to what it had; OperandShifts = the same in the warning mode
;; Keeps: X
.proc NormalizeOperand
    lda #1
    cmp REAL_EXPONENT,x
    bne Done
    lda REAL_MANTISSA,x
    bmi Done
    ShiftLeft:
    inc ShiftsNeeded
    asl REAL_MANTISSA+2,x
    rol REAL_MANTISSA+1,x
    rol REAL_MANTISSA,x
    bpl ShiftLeft
    ldy #SyscomRecord::REAL_MODE
    lda (SyscomPointer),y
    .assert MODE_WARNING = $80, "BPL tests for the warning mode."
    bpl Done
    lda ShiftsNeeded
    sta OperandShifts
    Done:
    rts
.endproc

;; Makes <Result> the largest real there is, keeping its sign.
;; Keeps: X, Y
.proc MakeLargest
    lda #REAL_NOT_FINITE - 1
    sta Result+REAL_EXPONENT
    lda #$FF
    sta Result+REAL_MANTISSA
    sta Result+REAL_MANTISSA+1
    sta Result+REAL_MANTISSA+2
    lda #0
    sta Result+REAL_GUARD
    rts
.endproc

;; Shifts <Result> right <ShiftsNeeded> places, or lowers its exponent instead while it is above 1. A result that ends
;; up denormalized is <EXCEPTION_UNDERFLOW>. In the warning mode it is not when it lost no more places than its
;; operand had. When it lost none, or from 1.1 fewer, it is <EXCEPTION_INVALID> and a NaN instead. A trapped exception
;; ends the handler.
;; Out: Carry = clear
.proc Denormalize
    ; Did NormalizeResult find no room?
    lda #$FF
    cmp OperandShifts
    bne CheckShifts
    lda #0
    sta OperandShifts
    RaiseException EXCEPTION_UNDERFLOW
    bne Trap

    CheckShifts:
    lda ShiftsNeeded
    beq CheckOperands
    tax

    ; All of it shifts out: leave 0, inexact.
    cmp #DENORMAL_SHIFTS
    bcc LowerExponent
    lda #0
    sta Result+REAL_MANTISSA
    sta Result+REAL_MANTISSA+1
    sta Result+REAL_MANTISSA+2
    sta Result+REAL_EXPONENT
    lda #GUARD_STICKY
    sta Result+REAL_GUARD
    bne Underflow

    ; Lower the exponent as far as 1.
    LowerExponent:
    lda #1
    cmp Result+REAL_EXPONENT
    beq ShiftRight
    dec Result+REAL_EXPONENT
    dec ShiftsNeeded
    dex
    bne LowerExponent
    beq CheckOperands

    ; Then shift the mantissa.
    ShiftRight:
    lsr Result+REAL_MANTISSA
    ror Result+REAL_MANTISSA+1
    ror Result+REAL_MANTISSA+2
    ror Result+REAL_GUARD
    bcc CountShift
    lda Result+REAL_GUARD
    ora #GUARD_STICKY
    sta Result+REAL_GUARD
    CountShift:
    dex
    bne ShiftRight

    ; In the warning mode, compare what it lost with what the operand had.
    ldy #SyscomRecord::REAL_MODE
    lda (SyscomPointer),y
    bpl Underflow
    lda OperandShifts
    cmp ShiftsNeeded
.if VERSION >= 110
    beq Done
    bcc Underflow
.else
    bcs Done
    Underflow:
    RaiseException EXCEPTION_UNDERFLOW
    bne Trap
    jmp Done
.endif

    ; Nothing lost, or from 1.1 less than the operand had: that is not valid when an operand was denormalized.
    CheckOperands:
    lda OperandShifts
    beq Done
    ldy #SyscomRecord::REAL_EXCEPTIONS
    lda (SyscomPointer),y
    ora #EXCEPTION_INVALID
    sta (SyscomPointer),y
    lda #NAN_UNNORMALIZED
    jsr MakeNan
    ldy #SyscomRecord::REAL_TRAPS
    lda (SyscomPointer),y
    and #EXCEPTION_INVALID
    beq Done
    Trap:
    pla
    pla
    jmp ExecutionError::FloatingPoint

.if VERSION >= 110
    Underflow:
    RaiseException EXCEPTION_UNDERFLOW
    bne Trap
.endif
    Done:
    clc
    rts
.endproc

;; Finishes a sum, a product or a rounding that may have carried out of the mantissa: shifts <Result> right a place for
;; the carry, and deals with one that is too large. That is <EXCEPTION_INEXACT>, and gives an infinity and
;; <EXCEPTION_OVERFLOW>, or the largest real when the result is rounded the other way. A trapped exception ends the
;; handler.
;; In: Carry = the carry out of the mantissa
;; Out: Carry = clear
.proc CheckOverflow
    ldx #0
    bcc HaveCarry
    ldx #1

    ; An exponent of $FF already is an overflow, unless the result is a NaN.
    HaveCarry:
    lda #REAL_NOT_FINITE
    cmp Result+REAL_EXPONENT
    bne TakeCarry
    lda Result+REAL_MANTISSA
    bmi Overflow
    lda Result+REAL_MANTISSA+1
    beq Overflow
    bne Done

    ; Shift the carry in. CMP has set carry again.
    TakeCarry:
    cpx #0
    beq Done
    ror Result+REAL_MANTISSA
    ror Result+REAL_MANTISSA+1
    ror Result+REAL_MANTISSA+2
    ror Result+REAL_GUARD
    bcc RaiseExponent
    lda #GUARD_STICKY
    ora Result+REAL_GUARD
    sta Result+REAL_GUARD
    RaiseExponent:
    inc Result+REAL_EXPONENT
    lda #REAL_NOT_FINITE
    cmp Result+REAL_EXPONENT
    bne Done

    ; Too large. A negative one rounded up, or a positive one rounded down, is the largest real.
    Overflow:
    RaiseException EXCEPTION_INEXACT
    bne Trap
    lda Result+REAL_SIGN
    beq Positive
    ldy #SyscomRecord::REAL_ROUNDING
    lda (SyscomPointer),y
    and #ROUND_UP
    beq Infinity
    jsr MakeLargest
    jmp Done
    Positive:
    ldy #SyscomRecord::REAL_ROUNDING
    lda (SyscomPointer),y
    and #ROUND_DOWN
    beq Infinity
    jsr MakeLargest
    jmp Done

    ; Any other is an infinity.
    Infinity:
    lda #0
    sta Result+REAL_MANTISSA
    sta Result+REAL_MANTISSA+1
    sta Result+REAL_MANTISSA+2
    sta Result+REAL_GUARD
    RaiseException EXCEPTION_OVERFLOW
    beq Done
    Trap:
    pla
    pla
    jmp ExecutionError::FloatingPoint

    Done:
    clc
    rts
.endproc

;; Shifts <Result> left until its mantissa's top bit is 1, lowering its exponent, which must stay at 1 or above.
;; Out: OperandShifts = one less, $FF from 0, when the exponent is too low to begin with
.proc NormalizeResult
    lda Result+REAL_MANTISSA
    bmi Done
    lda Result+REAL_EXPONENT
    cmp #2
    bcs ShiftLeft
    dec OperandShifts
    jmp Done

    ShiftLeft:
    asl Result+REAL_GUARD
    rol Result+REAL_MANTISSA+2
    rol Result+REAL_MANTISSA+1
    rol Result+REAL_MANTISSA
    bmi Normalized
    dec Result+REAL_EXPONENT
    lda Result+REAL_EXPONENT
    cmp #1
    bne ShiftLeft
    beq Done
    Normalized:
    dec Result+REAL_EXPONENT
    Done:
    rts
.endproc

;; Rounds <Result> by its guard byte, as <SyscomRecord::REAL_ROUNDING> says. A guard byte other than 0 is
;; <EXCEPTION_INEXACT>, which ends the handler when it is trapped, dropping two words: return
;; addresses, or for a handler that calls this itself, its own and a word of the program's.
;; Out: Carry = set when the mantissa went over to 0
.proc RoundResult
    clc
    lda Result+REAL_GUARD
    beq Done
    RaiseException EXCEPTION_INEXACT
    beq Round
    pla
    pla
    pla
    pla
    jmp ExecutionError::FloatingPoint

    ; Which way? 0 is toward 0, which leaves the mantissa as it is.
    Round:
    ldy #SyscomRecord::REAL_ROUNDING
    lda (SyscomPointer),y
    .assert ROUND_TO_NEAREST = $80, "BMI tests for rounding to the nearest."
    bmi Nearest
    ldy #SyscomRecord::REAL_ROUNDING
    lda (SyscomPointer),y
    beq Done
    ldy #SyscomRecord::REAL_ROUNDING
    lda (SyscomPointer),y
    and #ROUND_DOWN
    bne Down

    ; Up: a positive one goes up.
    lda Result+REAL_SIGN
    bmi Done
    lda Result+REAL_GUARD
    bne Increment
    jmp Done

    ; Down: a negative one goes further from 0.
    Down:
    lda Result+REAL_SIGN
    bpl Done
    lda Result+REAL_GUARD
    bne Increment
    jmp Done

    ; To the nearest: up when the guard byte is over half, or when it is half and the mantissa is odd.
    Nearest:
    clc
    rol Result+REAL_GUARD
    bcc Done
    clc
    bne Increment
    lda #1
    and Result+REAL_MANTISSA+2
    beq Done

    Increment:
    inc Result+REAL_MANTISSA+2
    bne Done
    inc Result+REAL_MANTISSA+1
    bne Done
    inc Result+REAL_MANTISSA
    bne Done
    sec
    Done:
    rts
.endproc

;; Shifts an unpacked real's mantissa right, with its guard byte.
;; In: X = the unpacked real, Y = how many places
;; Keeps: X
.proc ShiftMantissa
    tya
    beq Done

    ; Past the guard byte, only that it was not 0 is left.
    cmp #MANTISSA_BITS + 8
    bcc ShiftRight
    lda #0
    sta REAL_MANTISSA,x
    sta REAL_MANTISSA+1,x
    sta REAL_MANTISSA+2,x
    lda #GUARD_STICKY
    sta REAL_GUARD,x
    rts

    ShiftRight:
    lsr REAL_MANTISSA,x
    ror REAL_MANTISSA+1,x
    ror REAL_MANTISSA+2,x
    ror REAL_GUARD,x
    bcc CountShift
    lda #GUARD_STICKY
    ora REAL_GUARD,x
    sta REAL_GUARD,x
    CountShift:
    dey
    bne ShiftRight
    Done:
    rts
.endproc

;; Shifts the mantissa of the operand with the lesser exponent right until both have the greater exponent, <Result>'s.
.proc AlignReals
    lda Right+REAL_EXPONENT
    sta Result+REAL_EXPONENT
    sec
    sbc Left+REAL_EXPONENT
    bcs ShiftLeftOperand
    eor #$FF
    tay
    iny
    lda Left+REAL_EXPONENT
    sta Result+REAL_EXPONENT
    ldx #Right
    jsr ShiftMantissa
    rts
    ShiftLeftOperand:
    tay
    ldx #Left
    jsr ShiftMantissa
    rts
.endproc

;; Gives the sum of two zeros its sign: theirs when they have the same, or else plus, but minus when rounding down.
.proc SignZeroSum
    lda Right+REAL_SIGN
    cmp Left+REAL_SIGN
    bne Differ
    sta Result+REAL_SIGN
    rts
    Differ:
    ldy #SyscomRecord::REAL_ROUNDING
    lda (SyscomPointer),y
    and #ROUND_DOWN
    beq Plus
    lda #REAL_NEGATIVE
    sta Result+REAL_SIGN
    rts
    Plus:
    lda #0
    sta Result+REAL_SIGN
    rts
.endproc

;; Adds two infinities: in the affine mode two of the same sign give themselves. Any others are <EXCEPTION_INVALID> and
;; give a NaN; trapped, that ends the handler.
.proc AddInfinities
    ldy #SyscomRecord::REAL_MODE
    lda (SyscomPointer),y
    and #MODE_AFFINE
    beq Invalid
    lda Right+REAL_SIGN
    cmp Left+REAL_SIGN
    bne Invalid
    lda Right+REAL_SIGN
    sta Result+REAL_SIGN
    lda #REAL_NOT_FINITE
    sta Result+REAL_EXPONENT
    lda #0
    sta Result+REAL_MANTISSA
    sta Result+REAL_MANTISSA+1
    sta Result+REAL_MANTISSA+2
    rts

    Invalid:
    ldy #SyscomRecord::REAL_EXCEPTIONS
    lda (SyscomPointer),y
    ora #EXCEPTION_INVALID
    sta (SyscomPointer),y
    lda #NAN_ADD
    jsr MakeNan
    ldy #SyscomRecord::REAL_TRAPS
    lda (SyscomPointer),y
    and #EXCEPTION_INVALID
    beq Done
    pla
    pla
    jmp ExecutionError::FloatingPoint
    Done:
    rts
.endproc

;; Adds the operands' magnitudes into <Result>, and rounds the sum.
.proc AddMantissas
    jsr AlignReals
    clc
    lda Right+REAL_GUARD
    adc Left+REAL_GUARD
    sta Result+REAL_GUARD
    lda Right+REAL_MANTISSA+2
    adc Left+REAL_MANTISSA+2
    sta Result+REAL_MANTISSA+2
    lda Right+REAL_MANTISSA+1
    adc Left+REAL_MANTISSA+1
    sta Result+REAL_MANTISSA+1
    lda Right+REAL_MANTISSA
    adc Left+REAL_MANTISSA
    sta Result+REAL_MANTISSA
    jsr CheckOverflow
    jsr RoundResult
    jsr CheckOverflow
    rts
.endproc

;; Subtracts <Right>'s magnitude from <Left>'s, which must be no less, into <Result>, and rounds the difference. A
;; difference of 0 is plus 0, but minus 0 when rounding down.
.proc SubtractMantissas
    jsr AlignReals
    sec
    lda Left+REAL_GUARD
    sbc Right+REAL_GUARD
    sta Result+REAL_GUARD
    lda Left+REAL_MANTISSA+2
    sbc Right+REAL_MANTISSA+2
    sta Result+REAL_MANTISSA+2
    lda Left+REAL_MANTISSA+1
    sbc Right+REAL_MANTISSA+1
    sta Result+REAL_MANTISSA+1
    lda Left+REAL_MANTISSA
    sbc Right+REAL_MANTISSA
    sta Result+REAL_MANTISSA
    ora Result+REAL_MANTISSA+1
    ora Result+REAL_MANTISSA+2
    ora Result+REAL_GUARD
    bne NotZero
    lda #0
    sta Result+REAL_EXPONENT
    sta Result+REAL_SIGN
    ldy #SyscomRecord::REAL_ROUNDING
    lda (SyscomPointer),y
    and #ROUND_DOWN
    beq Done
    lda #REAL_NEGATIVE
    sta Result+REAL_SIGN
    Done:
    rts

    NotZero:
    jsr NormalizeResult
    jsr RoundResult
    jsr CheckOverflow
    rts
.endproc

;; Puts the operand with the greater magnitude in <Left>, moving everything but the signs and the
;; guard bytes, which are 0.
;; Out: A = that operand's sign, for the difference
.proc OrderOperands
    lda Right+REAL_EXPONENT
    cmp Left+REAL_EXPONENT
    bcc InOrder
    bne Swap
    lda Right+REAL_MANTISSA
    cmp Left+REAL_MANTISSA
    bcc InOrder
    bne Swap
    lda Right+REAL_MANTISSA+1
    cmp Left+REAL_MANTISSA+1
    bcc InOrder
    bne Swap
    lda Right+REAL_MANTISSA+2
    cmp Left+REAL_MANTISSA+2
    bcc InOrder
    bne Swap
    lda Right+REAL_GUARD
    cmp Left+REAL_GUARD
    bcc InOrder
    bne Swap
    InOrder:
    lda Left+REAL_SIGN
    sec
    rts

    Swap:
    ldx Right+REAL_EXPONENT
    ldy Left+REAL_EXPONENT
    sty Right+REAL_EXPONENT
    stx Left+REAL_EXPONENT
    ldx Right+REAL_MANTISSA
    ldy Left+REAL_MANTISSA
    sty Right+REAL_MANTISSA
    stx Left+REAL_MANTISSA
    ldx Right+REAL_MANTISSA+1
    ldy Left+REAL_MANTISSA+1
    sty Right+REAL_MANTISSA+1
    stx Left+REAL_MANTISSA+1
    ldx Right+REAL_MANTISSA+2
    ldy Left+REAL_MANTISSA+2
    sty Right+REAL_MANTISSA+2
    stx Left+REAL_MANTISSA+2
    lda Right+REAL_SIGN
    clc
    rts
.endproc
.endscope

; Pcodes: SubtractReals and AddReals.
.scope Pcodes continued

;; <SBR at Pcodes::SubtractReals>: pops a real, and subtracts it from the one below.
;; Also: SBR (A3PTRM, UCSD20)
.proc SubtractReals
    ldx #RealMath::Right
    jsr RealMath::PopReal
    ldx #RealMath::Left
    jsr RealMath::PopReal

    ; Change the top one's sign, and add.
    lda RealMath::Right+REAL_SIGN
    eor #REAL_NEGATIVE
    sta RealMath::Right+REAL_SIGN
    jmp AddReals::Add
.endproc

;; <ADR at Pcodes::AddReals>: adds the two reals on top of the stack.
;; Also: ADR (A3PTRM, UCSD20)
.proc AddReals
    ldx #RealMath::Right
    jsr RealMath::PopReal
    ldx #RealMath::Left
    jsr RealMath::PopReal

    ;; Where <SBR at Pcodes::SubtractReals> goes on: adds <RealMath::Right> and <RealMath::Left>.
    Add:
    jsr RealMath::CheckNans
    bcc CheckZeros
    jmp Push

    ; Is either 0?
    CheckZeros:
    lda RealMath::Right+REAL_EXPONENT
    bne CheckLeftZero
    lda RealMath::Left+REAL_EXPONENT
    bne ResultIsLeft
    jsr RealMath::SignZeroSum
    jmp PushResult
    ResultIsLeft:
    ldx #RealMath::Left
    jmp CheckDenormalized
    CheckLeftZero:
    lda RealMath::Left+REAL_EXPONENT
    bne CheckInfinities
    ResultIsRight:
    ldx #RealMath::Right

    ; The result is an operand. A denormalized one is an underflow, but not in the warning mode.
    CheckDenormalized:
    lda REAL_MANTISSA,x
    bmi Push
    lda REAL_EXPONENT,x
    cmp #1
    bne Push
    ldy #SyscomRecord::REAL_MODE
    lda (SyscomPointer),y
    bmi Push
    RaiseException EXCEPTION_UNDERFLOW
    beq Push
    jmp ExecutionError::FloatingPoint

    ; Is either an infinity?
    CheckInfinities:
    lda #REAL_NOT_FINITE
    cmp RealMath::Right+REAL_EXPONENT
    bne CheckLeftInfinity
    cmp RealMath::Left+REAL_EXPONENT
    bne ResultIsRight
    jsr RealMath::AddInfinities
    jmp PushResult
    CheckLeftInfinity:
    cmp RealMath::Left+REAL_EXPONENT
    beq ResultIsLeft

    ; Two numbers: with the same sign add them, or else subtract the lesser from the greater.
    lda RealMath::Right+REAL_SIGN
    cmp RealMath::Left+REAL_SIGN
    beq SameSign
    jsr RealMath::OrderOperands
    sta Result+REAL_SIGN
    jsr RealMath::SubtractMantissas
    jmp CheckResult
    SameSign:
    sta Result+REAL_SIGN
    jsr RealMath::AddMantissas

    ; A denormalized result is an underflow, but not in the warning mode when Left was denormalized too.
    CheckResult:
    lda Result+REAL_EXPONENT
    beq PushResult
    cmp #REAL_NOT_FINITE
    beq PushResult
    lda Result+REAL_MANTISSA
    bmi PushResult
    lda RealMath::Left+REAL_MANTISSA
    bmi Underflow
    ldy #SyscomRecord::REAL_MODE
    lda (SyscomPointer),y
    bmi PushResult
    Underflow:
    RaiseException EXCEPTION_UNDERFLOW
    beq PushResult
    jmp ExecutionError::FloatingPoint

    PushResult:
    ldx #Result
    Push:
    jsr RealMath::PushReal
    jmp Fetch::Skip1
.endproc
.endscope

; RealMath: DivideMantissas.
.scope RealMath continued

;; Divides <Left>'s mantissa by <Right>'s into <Result>, and rounds the quotient.
;; In: A = the quotient's exponent
.proc DivideMantissas

    ;; The low half of what is left after a round's subtraction, while its high half is in A and Y.
    Difference = Work1

    sta Result+REAL_EXPONENT
    ldx #QUOTIENT_BITS

    ; When the whole quotient would be shifted out, leave it 0.
    lda ShiftsNeeded
    cmp #MANTISSA_BITS + 1
    bcs Finish

    ; Halve both, for the dividend to have room to be doubled.
    lsr Right+REAL_MANTISSA
    ror Right+REAL_MANTISSA+1
    ror Right+REAL_MANTISSA+2
    ror Right+REAL_GUARD
    lsr Left+REAL_MANTISSA
    ror Left+REAL_MANTISSA+1
    ror Left+REAL_MANTISSA+2
    ror Left+REAL_GUARD

    ; Each round subtracts the divisor if it fits, puts that bit in the quotient, and doubles the dividend.
    Round:
    sec
    lda Left+REAL_GUARD
    sbc Right+REAL_GUARD
    sta Difference+1
    lda Left+REAL_MANTISSA+2
    sbc Right+REAL_MANTISSA+2
    sta Difference
    lda Left+REAL_MANTISSA+1
    sbc Right+REAL_MANTISSA+1
    tay
    lda Left+REAL_MANTISSA
    sbc Right+REAL_MANTISSA
    bcc QuotientBit
    sta Left+REAL_MANTISSA
    sty Left+REAL_MANTISSA+1
    lda Difference
    sta Left+REAL_MANTISSA+2
    lda Difference+1
    sta Left+REAL_GUARD
    sec
    QuotientBit:
    rol Result+REAL_GUARD
    rol Result+REAL_MANTISSA+2
    rol Result+REAL_MANTISSA+1
    rol Result+REAL_MANTISSA
    asl Left+REAL_GUARD
    rol Left+REAL_MANTISSA+2
    rol Left+REAL_MANTISSA+1
    rol Left+REAL_MANTISSA
    dex
    bne Round

    ; A remainder makes it inexact.
    lda Left+REAL_MANTISSA
    ora Left+REAL_MANTISSA+1
    ora Left+REAL_MANTISSA+2
    ora Left+REAL_GUARD
    beq Normalize
    lda #GUARD_STICKY
    ora Result+REAL_GUARD
    sta Result+REAL_GUARD
    Normalize:
    jsr NormalizeResult
    Finish:
    jsr Denormalize
    jsr RoundResult
    jsr CheckOverflow
    rts
.endproc
.endscope

; Pcodes: DivideReals.
.scope Pcodes continued

;; <DVR at Pcodes::DivideReals>: pops a real, and divides the one below by it.
;; Also: DVR (A3PTRM, UCSD20)
.proc DivideReals

    ;; The places the divisor was shifted left to normalize it.
    DivisorShifts = Work1

    ;; The quotient's exponent, 0 or below.
    LowExponent = Work1 + 1

    ldx #RealMath::Right
    jsr RealMath::PopReal
    ldx #RealMath::Left
    jsr RealMath::PopReal
    jsr RealMath::CheckNans
    bcc SetSign
    jsr RealMath::PushReal
    jmp Fetch::Skip1

    ; The sign is minus when the operands' signs differ.
    SetSign:
    lda RealMath::Right+REAL_SIGN
    eor RealMath::Left+REAL_SIGN
    sta RealMath::Right+REAL_SIGN
    sta RealMath::Left+REAL_SIGN
    sta Result+REAL_SIGN

    ; An infinity by an infinity, or 0 by 0, is invalid.
    lda #REAL_NOT_FINITE
    cmp RealMath::Right+REAL_EXPONENT
    bne CheckLeftInfinity
    cmp RealMath::Left+REAL_EXPONENT
    bne PushQuotient
    Invalid:
    RaiseException EXCEPTION_INVALID
    beq NotTrapped
    jmp ExecutionError::FloatingPoint
    NotTrapped:
    lda #NAN_DIVIDE
    jsr RealMath::MakeNan
    jmp PushResult

    ; An infinity by a number is itself.
    CheckLeftInfinity:
    cmp RealMath::Left+REAL_EXPONENT
    bne CheckZeros
    ldx #RealMath::Left
    jsr RealMath::PushReal
    jmp Fetch::Skip1

    ; 0 by a number is 0.
    CheckZeros:
    lda RealMath::Left+REAL_EXPONENT
    bne CheckDivisor
    lda RealMath::Right+REAL_EXPONENT
    beq Invalid
    jmp PushResult

    ; A number by 0 is an infinity.
    CheckDivisor:
    lda RealMath::Right+REAL_EXPONENT
    bne Divide
    lda #REAL_NOT_FINITE
    sta Result+REAL_EXPONENT
    RaiseException EXCEPTION_DIVIDE_BY_ZERO
    beq PushQuotient
    jmp ExecutionError::FloatingPoint

    ; A number by an infinity is 0, which Result still is. One by 0 comes here with its infinity.
    PushQuotient:
    jmp PushResult

    ; Two numbers. In the warning mode, a denormalized divisor is invalid.
    Divide:
    ldx #RealMath::Right
    jsr RealMath::NormalizeOperand
    lda RealMath::ShiftsNeeded
    beq NormalizeDividend
    ldy #SyscomRecord::REAL_MODE
    lda (SyscomPointer),y
    bpl NormalizeDividend
    jmp Invalid
    NormalizeDividend:
    lda RealMath::ShiftsNeeded
    sta DivisorShifts
    lda #0
    sta RealMath::ShiftsNeeded
    ldx #RealMath::Left
    jsr RealMath::NormalizeOperand

    ; Subtract the exponents.
    lda RealMath::Left+REAL_EXPONENT
    sec
    sbc RealMath::Right+REAL_EXPONENT
    bcc Below
    clc
    adc DivisorShifts
    bcs Overflow
    adc #REAL_BIAS
    bcc DivideThem
    Overflow:
    lda #REAL_NOT_FINITE
    sta Result+REAL_EXPONENT
    jsr RealMath::CheckOverflow
    jmp PushResult

    ; Below 1, the exponent stays at 1 and the mantissa is shifted instead.
    Below:
    adc #REAL_BIAS
    beq TooLow
    bpl DivideThem
    TooLow:
    sta LowExponent
    lda RealMath::ShiftsNeeded
    sec
    sbc LowExponent
    clc
    adc #1
    sta RealMath::ShiftsNeeded
    lda #1
    DivideThem:
    jsr RealMath::DivideMantissas

    PushResult:
    ldx #Result
    jsr RealMath::PushReal
    jmp Fetch::Skip1
.endproc
.endscope

; RealMath: MultiplyMantissas.
.scope RealMath continued

;; Multiplies the operands into <Result>, and rounds the product.
.proc MultiplyMantissas

    ;; <Right>'s exponent, and then the sum of both, while they are added.
    ExponentSum = Work1

    ; Add the exponents, without their bias.
    lda Right+REAL_EXPONENT
    sec
    sbc #REAL_BIAS
    sta ExponentSum
    lda Left+REAL_EXPONENT
    sec
    sbc #REAL_BIAS
    clc
    adc ExponentSum
    bvc InRange
    bit ExponentSum
    bmi FarTooLow

    ; Too high.
    lda #REAL_NOT_FINITE
    sta Result+REAL_EXPONENT
    jmp Overflow

    ; Nothing comes here: it would end the handler with a floating point error.
    pla
    pla
    jmp ExecutionError::FloatingPoint

    ; Below -128: the exponent stays at 1 and the mantissa is shifted instead.
    FarTooLow:
    lda Right+REAL_EXPONENT
    clc
    adc Left+REAL_EXPONENT
    sta ExponentSum
    lda #REAL_BIAS + 1
    sec
    sbc ExponentSum
    clc
    adc ShiftsNeeded
    sta ShiftsNeeded
    lda #1
    jmp SetExponent

    ; Put the bias back. 0 and -1 are too low as well.
    InRange:
    clc
    adc #REAL_BIAS
    bne CheckMinusOne
    lda #1
    inc ShiftsNeeded
    jmp SetExponent
    CheckMinusOne:
    cmp #$FF
    bne SetExponent
    lda #1
    inc ShiftsNeeded
    inc ShiftsNeeded

    ; When the whole product would be shifted out, don't work it out: Denormalize makes it 0.
    SetExponent:
    sta Result+REAL_EXPONENT
    lda ShiftsNeeded
    cmp #DENORMAL_SHIFTS + 1
    bcs Finish

    ; Start the product at 0.
    lda #0
    sta Result+REAL_MANTISSA
    sta Result+REAL_MANTISSA+1
    sta Result+REAL_MANTISSA+2
    sta Result+REAL_GUARD

    ; Each round adds Left when Right's next bit, from the low end, is 1, and halves the sum but after the last.
    ldx #MANTISSA_BITS
    Round:
    lsr Right+REAL_MANTISSA
    ror Right+REAL_MANTISSA+1
    ror Right+REAL_MANTISSA+2
    bcc CountRound
    clc
    lda Result+REAL_MANTISSA+2
    adc Left+REAL_MANTISSA+2
    sta Result+REAL_MANTISSA+2
    lda Result+REAL_MANTISSA+1
    adc Left+REAL_MANTISSA+1
    sta Result+REAL_MANTISSA+1
    lda Result+REAL_MANTISSA
    adc Left+REAL_MANTISSA
    sta Result+REAL_MANTISSA
    CountRound:
    dex
    beq Overflow
    ror Result+REAL_MANTISSA
    ror Result+REAL_MANTISSA+1
    ror Result+REAL_MANTISSA+2
    ror Result+REAL_GUARD
    bcc Round
    lda Result+REAL_GUARD
    ora #GUARD_STICKY
    sta Result+REAL_GUARD
    jmp Round

    ; Take the last round's carry.
    Overflow:
    jsr CheckOverflow
    Finish:
    jsr Denormalize
    jsr RoundResult
    jsr CheckOverflow
    rts
.endproc
.endscope

; Pcodes: MultiplyReals, SquareReal, AbsoluteReal and NegateReal.
.scope Pcodes continued

;; <MPR at Pcodes::MultiplyReals>: multiplies the two reals on top of the stack.
;; Also: MPR (A3PTRM, UCSD20)
.proc MultiplyReals
    ldx #RealMath::Right
    jsr RealMath::PopReal
    ldx #RealMath::Left
    jsr RealMath::PopReal

    ;; Where <SQR at Pcodes::SquareReal> goes on: multiplies <RealMath::Right> and <RealMath::Left>.
    MultiplyThem:
    jsr RealMath::CheckNans
    bcc SetSign
    jsr RealMath::PushReal
    jmp Fetch::Skip1

    ; The sign is minus when the operands' signs differ.
    SetSign:
    lda RealMath::Right+REAL_SIGN
    eor RealMath::Left+REAL_SIGN
    sta RealMath::Right+REAL_SIGN
    sta RealMath::Left+REAL_SIGN
    sta Result+REAL_SIGN

    ; An infinity by 0 is invalid, and by anything else is itself.
    lda #REAL_NOT_FINITE
    cmp RealMath::Right+REAL_EXPONENT
    bne CheckLeftInfinity
    lda #0
    cmp RealMath::Left+REAL_EXPONENT
    bne ResultIsRight
    Invalid:
    ldy #SyscomRecord::REAL_EXCEPTIONS
    lda (SyscomPointer),y
    ora #EXCEPTION_INVALID
    sta (SyscomPointer),y
    lda #NAN_MULTIPLY
    jsr RealMath::MakeNan
    ldy #SyscomRecord::REAL_TRAPS
    lda (SyscomPointer),y
    and #EXCEPTION_INVALID
    beq PushResult
    jmp ExecutionError::FloatingPoint
    ResultIsRight:
    ldx #RealMath::Right
    jsr RealMath::PushReal
    jmp Fetch::Skip1
    CheckLeftInfinity:
    cmp RealMath::Left+REAL_EXPONENT
    bne CheckZeros
    lda #0
    cmp RealMath::Right+REAL_EXPONENT
    beq Invalid
    ResultIsLeft:
    ldx #RealMath::Left
    jsr RealMath::PushReal
    jmp Fetch::Skip1

    ; 0 by a number is 0.
    CheckZeros:
    lda RealMath::Right+REAL_EXPONENT
    beq ResultIsRight
    lda RealMath::Left+REAL_EXPONENT
    beq ResultIsLeft

    ; Two numbers.
    ldx #RealMath::Right
    jsr RealMath::NormalizeOperand
    ldx #RealMath::Left
    jsr RealMath::NormalizeOperand
    jsr RealMath::MultiplyMantissas

    PushResult:
    ldx #Result
    jsr RealMath::PushReal
    jmp Fetch::Skip1
.endproc

;; <SQR at Pcodes::SquareReal>: squares the real on top of the stack.
;; Also: SQR (A3PTRM, UCSD20)
.proc SquareReal
    ldx #RealMath::Right
    jsr RealMath::PopReal
    ldx #REAL_GUARD
    CopyByte:
    lda RealMath::Right,x
    sta RealMath::Left,x
    dex
    bpl CopyByte
    jmp MultiplyReals::MultiplyThem
.endproc

;; <ABR at Pcodes::AbsoluteReal>: clears the sign of the real on top of the stack.
;; Also: ABR (A3PTRM, UCSD20)
.proc AbsoluteReal
    tsx
    .repeat TOP_REAL_SIGN
    inx
    .endrepeat
    asl Stack,x
    lsr Stack,x
    jmp Fetch::Skip1
.endproc

;; <NGR at Pcodes::NegateReal>: changes the sign of the real on top of the stack.
;; Also: NGR (A3PTRM, UCSD20)
.proc NegateReal
    tsx
    .repeat TOP_REAL_SIGN
    inx
    .endrepeat
    lda Stack,x
    eor #REAL_NEGATIVE
    sta Stack,x
    jmp Fetch::Skip1
.endproc
.endscope

; RealMath: PopIntegerAsReal.
.scope RealMath continued

;; Pops an integer, and makes <Result> the real with its value. 1.0 can't convert -32768: it loops for ever.
;; In: Stack = under the return address, the integer
;; Keeps: Y
.proc PopIntegerAsReal

    ;; The return address, less one.
    Caller = Work2

    ;; The integer, and then its magnitude, shifted left.
    Integer = Work1

    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta Integer
    pla
    sta Integer+1
.if VERSION >= 110
    ; 0 is 0.
    lda #0
    sta Result+REAL_SIGN
    sta Result+REAL_EXPONENT
    sta Result+REAL_MANTISSA
    sta Result+REAL_MANTISSA+1
    sta Result+REAL_MANTISSA+2
    lda Integer
    bne NotSpecial
    lda Integer+1
    beq Return

    ; -32768's magnitude has its top bit set, which the shifting below would lose: it is minus 2 to the 15th.
    cmp #REAL_NEGATIVE
    bne NotSpecial
    sta Result+REAL_SIGN
    sta Result+REAL_MANTISSA
    lda #INTEGER_EXPONENT
    sta Result+REAL_EXPONENT
    bne Return

    NotSpecial:
.else
    ; 0 is 0.
    lda Integer+1
    bne NotZero
    lda Integer
    bne NotZero
    lda #0
    sta Result+REAL_SIGN
    sta Result+REAL_EXPONENT
    sta Result+REAL_MANTISSA
    sta Result+REAL_MANTISSA+1
    sta Result+REAL_MANTISSA+2
    beq Return

    NotZero:
    lda #0
    sta Result+REAL_SIGN
.endif

    ; Take the sign off.
    lda Integer+1
    bpl Normalize
    clc
    lda Integer
    eor #$FF
    adc #1
    sta Integer
    lda Integer+1
    eor #$FF
    adc #0
    sta Integer+1
    lda #REAL_NEGATIVE
    sta Result+REAL_SIGN

    ; Shift it left until its top bit is 1.
    Normalize:
    ldx #INTEGER_EXPONENT
    ShiftLeft:
    dex
    asl Integer
    rol Integer+1
    bpl ShiftLeft
    stx Result+REAL_EXPONENT
    lda Integer+1
    sta Result+REAL_MANTISSA
    lda Integer
    sta Result+REAL_MANTISSA+1
.if VERSION < 110
    lda #0
    sta Result+REAL_MANTISSA+2
.endif

    ; Return past the JSR, whose address is one less than the return's.
    Return:
    inc Caller
    bne Go
    inc Caller+1
    Go:
    jmp (Caller)
.endproc
.endscope

; Pcodes: FloatNextToTop and FloatTop.
.scope Pcodes continued

;; <FLO at Pcodes::FloatNextToTop>: converts the integer below the real on top of the stack to a real.
;; Also: FLO (A3PTRM, UCSD20)
.proc FloatNextToTop

    ;; The real on top, as it was on the stack, its last byte first.
    TopReal = RealMath::Right + REAL_MANTISSA

    pla
    sta TopReal+3
    pla
    sta TopReal+2
    pla
    sta TopReal+1
    pla
    sta TopReal
    jsr RealMath::PopIntegerAsReal
    ldx #Result
    jsr RealMath::PushReal
    lda TopReal
    pha
    lda TopReal+1
    pha
    lda TopReal+2
    pha
    lda TopReal+3
    pha
    jmp Fetch::Skip1
.endproc

;; <FLT at Pcodes::FloatTop>: converts the integer on top of the stack to a real.
;; Also: FLT (A3PTRM, UCSD20)
.proc FloatTop
    jsr RealMath::PopIntegerAsReal
    ldx #Result
    jsr RealMath::PushReal
    jmp Fetch::Skip1
.endproc
.endscope

.if VERSION < 110
; RealMath: ToInteger.
.scope RealMath continued

;; Converts <Right> to an integer, by dropping its fraction or by rounding it as <SyscomRecord::REAL_ROUNDING> says. One
;; that is too large is <EXCEPTION_INTEGER_OVERFLOW>, and gives 0 when that is not trapped, or 1 or -1 when rounding
;; takes that 0 up or down.
;; In: Right = the real, ToInteger::Rounds = 0 to drop its fraction
;; Out: ToInteger::Integer = the integer, its high byte first
.proc ToInteger

    ;; Not 0 to round, or 0 to drop the fraction.
    Rounds = Work1

    ;; The integer, its high byte first.
    Integer = Right + REAL_MANTISSA

    ;; The fraction, for rounding.
    IntegerGuard = Integer + 2

    ; 0 is 0 already.
    lda Right+REAL_EXPONENT
    bne CheckExponent
    rts

    ; How far is its last bit from an integer's?
    CheckExponent:
    sec
    lda #INTEGER_EXPONENT - 1
    sbc Right+REAL_EXPONENT
    bcs InRange
    Overflow:
    RaiseException EXCEPTION_INTEGER_OVERFLOW
    beq MakeZero
    pla
    pla
    jmp ExecutionError::FloatingPoint
    InRange:
    tax
    cpx #MANTISSA_BITS
    bmi ShiftRight

    ; All of it is fraction.
    MakeZero:
    lda #0
    sta Integer
    sta Integer+1
    lda #GUARD_STICKY
    sta IntegerGuard
    jmp Round

    ShiftRight:
    lsr Integer
    ror Integer+1
    ror IntegerGuard
    bcc CountShift
    lda #GUARD_STICKY
    ora IntegerGuard
    sta IntegerGuard
    CountShift:
    dex
    bpl ShiftRight

    ; Round it, as a mantissa under a high byte of 0.
    Round:
    lda Rounds
    beq TakeSign
    lda IntegerGuard
    beq TakeSign
    lda Right+REAL_SIGN
    sta Result+REAL_SIGN
    lda #0
    sta Result+REAL_MANTISSA
    lda Integer
    sta Result+REAL_MANTISSA+1
    lda Integer+1
    sta Result+REAL_MANTISSA+2
    lda IntegerGuard
    sta Result+REAL_GUARD
    jsr RoundResult
    lda Result+REAL_MANTISSA+1
    bmi Overflow
    sta Integer
    lda Result+REAL_MANTISSA+2
    sta Integer+1

    TakeSign:
    lda Right+REAL_SIGN
    bpl Done
    lda Integer
    eor #$FF
    sta Integer
    lda Integer+1
    eor #$FF
    clc
    adc #1
    sta Integer+1
    bcc Done
    inc Integer
    Done:
    rts
.endproc
.endscope
.endif

; StandardProcedures: Round, Truncate and PowerOfTen.
.scope StandardProcedures continued

.if VERSION < 110
;; <RND at StandardProcedures::Round>: converts the real on top of the stack to an integer, rounding it as
;; <SyscomRecord::REAL_ROUNDING> says: see <RealMath::ToInteger>.
;; Also: RND (A3PTRM), ROUND (UCSD20)
.proc Round
    lda #1
    sta RealMath::ToInteger::Rounds
    ldx #RealMath::Right
    jsr RealMath::PopReal
    jsr RealMath::ToInteger
    lda RealMath::ToInteger::Integer
    pha
    lda RealMath::ToInteger::Integer+1
    pha
    jmp Fetch::Skip2
.endproc

;; <TNC at StandardProcedures::Truncate>: converts the real on top of the stack to an integer, dropping its fraction:
;; see <RealMath::ToInteger>.
;; Also: TNC (A3PTRM), TRUNC (UCSD20)
.proc Truncate
    lda #0
    sta RealMath::ToInteger::Rounds
    ldx #RealMath::Right
    jsr RealMath::PopReal
    jsr RealMath::ToInteger
    lda RealMath::ToInteger::Integer
    pha
    lda RealMath::ToInteger::Integer+1
    pha
    jmp Fetch::Skip2
.endproc
.else
;; <RND at StandardProcedures::Round>: converts the real on top of the stack to an integer, rounding it as
;; <SyscomRecord::REAL_ROUNDING> says.
;; Also: RND (A3PTRM), ROUND (UCSD20)
.proc Round
    lda #1
    sta Truncate::Rounds
    jmp Truncate::Convert
.endproc

;; <TNC at StandardProcedures::Truncate>: converts the real on top of the stack to an integer, dropping its fraction.
;;
;; One that is too large, an infinity or a NaN is <EXCEPTION_INTEGER_OVERFLOW> and <EXCEPTION_INEXACT>, and gives -32768
;; when they are not trapped.
;; Also: TNC (A3PTRM), TRUNC (UCSD20)
.proc Truncate

    ;; Not 0 to round, for <RND at StandardProcedures::Round>, or 0 to drop the fraction.
    Rounds = Work1

    ;; The integer, its high byte first.
    Integer = RealMath::Right + REAL_MANTISSA

    ;; The fraction, for rounding.
    IntegerGuard = Integer + 2

    lda #0
    sta Rounds

    ;; Where <RND at StandardProcedures::Round> goes on.
    Convert:
    ldx #RealMath::Right
    jsr RealMath::PopReal

    ; 0 is 0 already.
    lda RealMath::Right+REAL_EXPONENT
    bne CheckInfinity
    jmp Push
    CheckInfinity:
    cmp #REAL_NOT_FINITE
    bne CheckExponent

    Overflow:
    RaiseException EXCEPTION_INTEGER_OVERFLOW
    beq SetInexact
    Trap:
    jmp ExecutionError::FloatingPoint
    SetInexact:
    RaiseException EXCEPTION_INEXACT
    bne Trap

    ; Push -32768.
    PushLeast:
    lda #$80
    pha
    lda #0
    pha
    jmp Fetch::Skip2

    ; How far is its last bit from an integer's?
    CheckExponent:
    sec
    lda #INTEGER_EXPONENT
    sbc RealMath::Right+REAL_EXPONENT
    bcc Overflow
    beq RoundIt
    tax
    cpx #WORD_BITS + 1
    bmi ShiftRight

    ; All of it is fraction.
    lda #0
    sta Integer
    sta Integer+1
    lda #GUARD_STICKY
    sta IntegerGuard
    jmp RoundIt

    ShiftRight:
    lsr Integer
    ror Integer+1
    ror IntegerGuard
    bcc CountShift
    lda #GUARD_STICKY
    ora IntegerGuard
    sta IntegerGuard
    CountShift:
    dex
    bne ShiftRight

    ; Round it, as a mantissa under a high byte of 0.
    RoundIt:
    lda RealMath::Right+REAL_SIGN
    sta Result+REAL_SIGN
    lda #0
    sta Result+REAL_MANTISSA
    lda Integer
    sta Result+REAL_MANTISSA+1
    lda Integer+1
    sta Result+REAL_MANTISSA+2
    lda IntegerGuard
    sta Result+REAL_GUARD
    lda Rounds
    beq CheckRange
    lda IntegerGuard
    beq CheckRange
    jsr RealMath::RoundResult

    ; It must be less than 32768, or be -32768.
    CheckRange:
    lda Result+REAL_MANTISSA
    beq CheckSign
    TooLarge:
    jmp Overflow
    CheckSign:
    lda Result+REAL_MANTISSA+1
    bpl TakeSign
    lda RealMath::Right+REAL_SIGN
    bpl TooLarge
    lda Result+REAL_MANTISSA+1
    cmp #$80
    bne TooLarge
    lda Result+REAL_MANTISSA+2
    bne TooLarge
    jmp PushLeast

    TakeSign:
    sta Integer
    lda Result+REAL_MANTISSA+2
    sta Integer+1
    lda RealMath::Right+REAL_SIGN
    bpl Push
    lda Integer
    eor #$FF
    sta Integer
    lda Integer+1
    eor #$FF
    clc
    adc #1
    sta Integer+1
    bcc Push
    inc Integer
    Push:
    lda Integer
    pha
    lda Integer+1
    pha
    jmp Fetch::Skip2
.endproc
.endif

;; <POT at StandardProcedures::PowerOfTen>: pops an integer, and pushes 10 to its power, from <RealMath::PowersOfTen>.
;; One below 0 or above 38 is <EXCEPTION_OVERFLOW>, and gives an infinity.
;; Also: POT (A3PTRM), PWROFTEN (UCSD20)
.proc PowerOfTen
    pla
    tax
    pla
    bne Overflow
    cpx #POWERS_OF_TEN
    bcs Overflow

    ; Push its entry, the high word first, high byte first.
    txa
    asl a
    asl a
    tax
    lda RealMath::PowersOfTen+1,x
    pha
    lda RealMath::PowersOfTen,x
    pha
    lda RealMath::PowersOfTen+3,x
    pha
    lda RealMath::PowersOfTen+2,x
    pha
    Done:
    jmp Fetch::Skip2

    Overflow:
    lda #>(REAL_NOT_FINITE << 7)
    pha
    lda #<(REAL_NOT_FINITE << 7)
    pha
    lda #0
    pha
    pha
    RaiseException EXCEPTION_OVERFLOW
    beq Done
    jmp ExecutionError::FloatingPoint
.endproc
.endscope

; RealMath: PowersOfTen and IsNan.
.scope RealMath continued

;; The reals 1.0E0 to 1.0E38, for <POT at StandardProcedures::PowerOfTen>, each with its high word first.
PowersOfTen:
    PowerOfTen 0, $3F80, $0000
    PowerOfTen 1, $4120, $0000
    PowerOfTen 2, $42C8, $0000
    PowerOfTen 3, $447A, $0000
    PowerOfTen 4, $461C, $4000
    PowerOfTen 5, $47C3, $5000
    PowerOfTen 6, $4974, $2400
    PowerOfTen 7, $4B18, $9680
    PowerOfTen 8, $4CBE, $BC20
    PowerOfTen 9, $4E6E, $6B28
    PowerOfTen 10, $5015, $02F9
    PowerOfTen 11, $51BA, $43B7
    PowerOfTen 12, $5368, $D4A5
    PowerOfTen 13, $5511, $84E7
    PowerOfTen 14, $56B5, $E621
    PowerOfTen 15, $5863, $5FA9
    PowerOfTen 16, $5A0E, $1BCA
    PowerOfTen 17, $5BB1, $A2BC
    PowerOfTen 18, $5D5E, $0B6B
    PowerOfTen 19, $5F0A, $C723
    PowerOfTen 20, $60AD, $78EC
    PowerOfTen 21, $6258, $D727
    PowerOfTen 22, $6407, $8678
    PowerOfTen 23, $65A9, $6816
    PowerOfTen 24, $6753, $C21C
    PowerOfTen 25, $6904, $5951
    PowerOfTen 26, $6AA5, $6FA6
    PowerOfTen 27, $6C4E, $CB8F
    PowerOfTen 28, $6E01, $3F39
    PowerOfTen 29, $6FA1, $8F08
    PowerOfTen 30, $7149, $F2CA
    PowerOfTen 31, $72FC, $6F7C
    PowerOfTen 32, $749D, $C5AE
    PowerOfTen 33, $7645, $3719
    PowerOfTen 34, $77F6, $84DF
    PowerOfTen 35, $799A, $130C
    PowerOfTen 36, $7B40, $97CE
    PowerOfTen 37, $7CF0, $BDC2
    PowerOfTen 38, $7E96, $7699

;; Finds whether an unpacked real is a NaN.
;; In: X = the unpacked real
;; Out: Carry = set for a NaN
;; Keeps: X
.proc IsNan
    ldy REAL_EXPONENT,x
    iny
    beq CheckMantissa
    clc
    rts
    CheckMantissa:
.if VERSION >= 110
    lda REAL_MANTISSA,x
    ora REAL_MANTISSA+1,x
    ora REAL_MANTISSA+2,x
.else
    ; 1.0 looks at only the middle byte, which its own NaNs have something in.
    lda REAL_MANTISSA+1,x
.endif
    cmp #1
    rts
.endproc
.endscope

;; The reals' comparison: pops two, and goes to the test for the lower one's being less than, equal to or greater than
;; the top one, or <Pcodes::Equal::Unordered>, from 1.1, when one is a NaN. 1.0 takes a NaN for an infinity.
;;
;; In the projective mode an infinity equals any infinity, and is unordered with a number. In the affine mode they are
;; in order.
.proc CompareReals

    ;; The top real.
    Top = RealMath::Left

    ;; The one below it.
    Lower = RealMath::Right

    ldx #Top
    jsr RealMath::PopReal
    ldx #Lower
    jsr RealMath::PopReal

    ; Is either not a number, or an infinity?
    ldy Lower+REAL_EXPONENT
    iny
    beq NotFinite
    ldy Top+REAL_EXPONENT
    iny
    beq NotFinite

    ; Two zeros are equal, whatever their signs.
    lda Lower+REAL_EXPONENT
    ora Top+REAL_EXPONENT
    beq IsEqual

    ; Turn the signs over, so that minus is the less, and compare the bytes. Two negative numbers go the other way.
    ldy #0
    lda #REAL_NEGATIVE
    eor Top+REAL_SIGN
    sta Top+REAL_SIGN
    bmi TurnLower
    lda Lower+REAL_SIGN
    bpl TurnLower
    ldy #REAL_NEGATIVE
    TurnLower:
    lda #REAL_NEGATIVE
    eor Lower+REAL_SIGN
    sta Lower+REAL_SIGN
    ldx #0
    CompareByte:
    lda Lower,x
    cmp Top,x
    bne Differ
    inx
    cpx #REAL_GUARD
    bne CompareByte
    beq IsEqual
    Differ:
    tya
    bmi BothNegative
    bcs IsGreater
    bcc IsLess
    BothNegative:
    bcc IsGreater
    IsLess:
    jmp Pcodes::Equal::Less
    IsGreater:
    jmp Pcodes::Equal::Greater

    ; A NaN is unordered.
    NotFinite:
.if VERSION >= 110
    ldx #Lower
.else
    ; 1.0 takes the reals' signs as their addresses, so it looks for NaNs in the wrong place.
    ldx Lower
.endif
    jsr RealMath::IsNan
    bcs IsUnordered
.if VERSION >= 110
    ldx #Top
.else
    ldx Top
.endif
    jsr RealMath::IsNan
    bcs IsUnordered

    ; The same infinity twice is equal.
    lda Lower+REAL_SIGN
    cmp Top+REAL_SIGN
    bne CheckMode
    lda Lower+REAL_EXPONENT
    cmp Top+REAL_EXPONENT
    bne CheckMode
    IsEqual:
    jmp Pcodes::Equal::Equal

    ; In the projective mode, so are two infinities of either sign.
    CheckMode:
    ldy #SyscomRecord::REAL_MODE
    lda (SyscomPointer),y
    and #MODE_AFFINE
    bne Affine
    lda Lower+REAL_EXPONENT
    cmp Top+REAL_EXPONENT
    beq IsEqual
    IsUnordered:
    jmp Pcodes::Equal::Unordered

    ; In the affine mode, the infinity's sign says which is less.
    Affine:
    ldy Lower+REAL_EXPONENT
    iny
    bne TopIsInfinity
    lda Lower+REAL_SIGN
    bpl IsGreater
    bmi IsLess
    TopIsInfinity:
    lda Top+REAL_SIGN
    bpl IsLess
    bmi IsGreater
.endproc
.endif
