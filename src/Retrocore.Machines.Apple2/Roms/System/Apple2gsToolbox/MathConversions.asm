; retrocore: style=strict
;; The Integer Math Tool Set's calls that convert numbers, and those for square roots, sines and angles ($CA8A-$CF1A).

;; Fix2X: makes a SANE extended number of a Fixed.
;; Out: A = 0, carry = clear
.proc Fix2X
    ldx #FIXED_EXPONENT
    bra Frac2X::MakeExtended
.endproc

;; Frac2X: makes a SANE extended number of a Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   MakeExtended = X has the exponent of a number with bit 31 set
.proc Frac2X
    ;; The address of the extended number: 8 bytes of a fraction with its one, and then the exponent with the sign.
    Extended = $09

    ;; The Fixed or the Frac.
    Number = $0D

    ldx #FRAC_EXPONENT

    ;; Clears the low 4 bytes of the fraction.
    MakeExtended:
    phd
    tsc
    tcd
    lda #0
    tay
    sta [Extended],y
    iny
    iny
    sta [Extended],y
    iny
    iny
    lda Number + 2
    pha
    bpl CheckZero
    lda #0
    sec
    sbc Number
    sta Number
    lda #0
    sbc Number + 2
    sta Number + 2
    bra CheckTop

    ;; A zero has an exponent of 0.
    CheckZero:
    bne CheckTop
    lda Number
    bne ShiftUp
    sta [Extended],y
    iny
    iny
    sta [Extended],y
    iny
    iny
    sta [Extended],y
    pla
    bra Finish

    ;; Shifts the number up until bit 31 is set.
    ShiftUp:
    dex
    asl Number
    rol Number + 2

    ;; Looks at bit 31.
    CheckTop:
    bpl ShiftUp
    lda Number
    sta [Extended],y
    iny
    iny
    lda Number + 2
    sta [Extended],y
    iny
    iny
    pla
    sta Number + 2

    ; The sign goes to the top of the exponent.
    txa
    asl a
    asl Number + 2
    ror a
    sta [Extended],y

    ;; Ends without an error.
    Finish:
    jmp Return8::PullPage
.endproc

;; FixRound: rounds a Fixed to an integer, and puts it in the caller's result. The highest integer stays.
;; Out: A = 0, carry = clear
.proc FixRound
    ;; The Fixed.
    Number = $09

    ;; The caller's result.
    Result = $0D

    phd
    tsc
    tcd
    ldx Number + 2
    stx Result
    lda Number
    bpl Finish
    inx
    cpx #$8000
    beq Finish
    stx Result

    ;; Ends without an error.
    Finish:
    jmp Return4::PullPage
.endproc

;; FracSqrt: puts the rounded square root of a Frac, which it takes as a number from 0 to 4, in the caller's result.
;; Out: A = 0, carry = clear
.proc FracSqrt
    ;; The Frac, and then what is left of it, less the root's square. Its low word is half of the bit that is tried
    ;; for the root's low word.
    Number = $09

    ;; The caller's result. While the high word is made, the low word has the bit that is tried.
    Root = $0D

    phd
    tsc
    tcd
    stz Root + 2
    sec
    lda Number + 2
    sbc #$4000
    bcc StartHigh
    sta Number + 2
    lda #$4000
    sta Root + 2

    ;; The bits of the root's high word, one by one.
    StartHigh:
    lda #$1000
    sta Root

    ;; Tries whether the root has the bit.
    NextHighBit:
    sec
    lda Number + 2
    sbc Root + 2
    bcc ShiftHigh
    sbc Root
    bcc ShiftHigh
    sta Number + 2
    clc
    lda Root + 2
    adc Root
    adc Root
    sta Root + 2

    ;; Shifts the rest up.
    ShiftHigh:
    asl Number
    rol Number + 2
    lsr Root
    bcc NextHighBit
    lda Number
    tax
    stz Number
    ror Number

    ;; The same for the root's low word. X has the low word of the rest, and Y what it would be.
    NextLowBit:
    sec
    sbc Root
    tay
    lda Number + 2
    sbc Root + 2
    bcc ShiftLow
    pha
    tya
    sbc Number
    tay
    pla
    sbc #0
    bcc ShiftLow
    sta Number + 2
    tyx
    clc
    lda Root
    adc Number
    adc Number
    sta Root
    bcc ShiftLow
    inc Root + 2

    ;; Shifts the rest up.
    ShiftLow:
    txa
    asl a
    tax
    rol Number + 2
    lsr Number
    bcc NextLowBit

    ; The last bit.
    sec
    sbc Root
    tay
    lda Number + 2
    sbc Root + 2
    bcc RoundIt
    pha
    lda Number
    sbc #$8000
    tya
    sbc Number
    tay
    pla
    sbc Number
    bcc RoundIt
    sta Number + 2
    tyx
    inc Root
    bne RoundIt
    inc Root + 2

    ;; One bit more, for the rounding.
    RoundIt:
    txa
    rol a
    rol Number + 2
    sec
    sbc Root
    tay
    lda Number + 2
    sbc Root + 2
    bcc Finish
    pha
    lda Number
    sbc #$4000
    tya
    sbc Number
    pla
    sbc Number
    bcc Finish
    inc Root
    bne Finish
    inc Root + 2

    ;; Ends without an error.
    Finish:
    jmp Return4::PullPage
.endproc

;; FracCos: puts the cosine of a Fixed, an angle in radians, as a Frac in the caller's result.
;; Out: A = 0, carry = clear
.proc FracCos
    phd
    tsc
    tcd

    ; A quarter of a turn more than the sine, in eighths. The sign does not count.
    ldx #2
    bit FracSin::Angle + 2
    bmi FracSin::MakePositive
    bpl FracSin::Reduce
.endproc

;; FracSin: puts the sine of a Fixed, an angle in radians, as a Frac in the caller's result.
;; Out: A = 0, carry = clear
;; Entry:
;;   MakePositive = X has the eighths of a turn to add
;;   Reduce = the same, for a positive angle
.proc FracSin
    ;; The angle, and then half of what is left in its eighth of a turn, as a Frac.
    Angle = $09

    ;; The square of that, and then the caller's result.
    Square = $0D

    phd
    tsc
    tcd
    ldx #0
    bit Angle + 2
    bpl Reduce
    ldx #4

    ;; Makes the angle positive.
    MakePositive:
    sec
    lda #0
    sbc Angle
    sta Angle
    lda #0
    sbc Angle + 2
    sta Angle + 2

    ;; Divides it by an eighth of a turn.
    Reduce:
    ldy #16

    ;; Takes the next bit of the quotient.
    NextBit:
    sec
    lda Angle + 2
    sbc #EIGHTH_OF_TURN >> 1
    bmi ShiftIt
    sta Angle + 2

    ;; Shifts the rest up, and the quotient's bit in.
    ShiftIt:
    rol Angle
    rol Angle + 2
    dey
    bne NextBit

    ; Bits 0 to 2 are now the eighth of the turn. In the odd ones the angle goes from the eighth's end.
    clc
    txa
    adc Angle
    pha
    lsr a
    bcc HaveRest
    lda #EIGHTH_OF_TURN
    sbc Angle + 2
    sta Angle + 2

    ;; Divides the rest by 8.
    HaveRest:
    stz Angle
    lsr Angle + 2
    ror Angle
    lsr Angle + 2
    ror Angle
    lsr Angle + 2
    ror Angle

    ; The room for the square.
    pha
    pha
    pei (Angle + 2)
    pei (Angle)
    pei (Angle + 2)
    pei (Angle)
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    ply
    sty Square
    plx
    stx Square + 2
    pla
    pha
    inc a
    and #%10
    bne Cosine

    ; The sine of the rest is <Angle> times 2 less a term with its cube and so on.
    pha
    pha
    phx
    phy
    pea SINE_TERM_3 >> 16
    pea SINE_TERM_3 & $FFFF
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    clc
    pla
    adc #SINE_TERM_2 & $FFFF
    tay
    pla
    adc #SINE_TERM_2 >> 16
    pha
    pha
    pha
    phy
    pei (Square + 2)
    pei (Square)
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    clc
    pla
    adc #SINE_TERM_1 & $FFFF
    tay
    pla
    adc #SINE_TERM_1 >> 16
    pha
    pha
    pha
    phy
    pei (Angle + 2)
    pei (Angle)
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    ply
    sty Square
    plx
    stx Square + 2
    bra SetSign

    ;; The eighths next to the vertical: the cosine of the rest is 1 - 2 * <Angle> squared and so on.
    Cosine:
    pha
    pha
    phx
    phy
    pea COSINE_TERM_3 >> 16
    pea COSINE_TERM_3 & $FFFF
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    clc
    pla
    adc #COSINE_TERM_2 & $FFFF
    tay
    pla
    adc #COSINE_TERM_2 >> 16
    pha
    pha
    pha
    phy
    pei (Square + 2)
    pei (Square)
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    clc
    pla
    adc #COSINE_TERM_1 & $FFFF
    tay
    pla
    adc #COSINE_TERM_1 >> 16
    pha
    pha
    pha
    phy
    pei (Square + 2)
    pei (Square)
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    clc
    pla
    sta Square
    pla
    adc #FRAC_ONE >> 16
    sta Square + 2

    ;; The half of the turn that has negative results.
    SetSign:
    pla
    and #%100
    beq Finish
    sec
    lda #0
    sbc Square
    sta Square
    lda #0
    sbc Square + 2
    sta Square + 2

    ;; Ends without an error.
    Finish:
    jmp Return4::PullPage
.endproc

;; FixATan2: puts the angle of a point from the horizontal, in radians, as a Fixed in the caller's result. With a
;; coordinate of 0 the quotient is 0, so the coordinates 0 and 0 give an angle too.
;; Out: A = 0, carry = clear
.proc FixATan2
    ;; The vertical coordinate, and then the quotient of the smaller coordinate and the larger one.
    Vertical = $09

    ;; The horizontal coordinate, then the quotient's square, and then the flags at <AddUp>.
    Horizontal = $0D

    ;; The caller's result. The first word has the flags at first.
    Result = $11

    phd
    tsc
    tcd
    stz Result
    lda Vertical + 2
    asl a
    ror Result
    bpl CheckHorizontal
    lda #0
    sec
    sbc Vertical
    sta Vertical
    lda #0
    sbc Vertical + 2
    sta Vertical + 2

    ;; Makes the horizontal coordinate positive.
    CheckHorizontal:
    lda Horizontal + 2
    asl a
    ror Result
    bpl Compare
    lda #0
    sec
    sbc Horizontal
    sta Horizontal
    lda #0
    sbc Horizontal + 2
    sta Horizontal + 2

    ;; Both are positive.
    Compare:
    sec
    lda Horizontal
    sbc Vertical
    lda Horizontal + 2
    sbc Vertical + 2
    ror Result
    pei (Result)
    stz Result + 2
    lda Horizontal + 2
    ora Horizontal
    bne CheckVertical

    ;; One of them is 0.
    ZeroAngle:
    stz Result
    brl AddUp

    ;; Looks whether the vertical one is 0.
    CheckVertical:
    lda Vertical + 2
    ora Vertical
    beq ZeroAngle
    pha
    pha
    lda Result
    bmi DivideVertical
    pei (Horizontal + 2)
    pei (Horizontal)
    pei (Vertical + 2)
    pei (Vertical)
    bra HaveQuotient

    ;; The horizontal one is at least the vertical one.
    DivideVertical:
    pei (Vertical + 2)
    pei (Vertical)
    pei (Horizontal + 2)
    pei (Horizontal)

    ;; The quotient, at most 1.
    HaveQuotient:
    ldx #TOOL_FRAC_DIV
    jsl ToolDispatcher
    ply
    sty Vertical
    plx
    stx Vertical + 2
    pha
    pha
    phx
    phy
    phx
    phy
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    ply
    sty Horizontal
    plx
    stx Horizontal + 2
    pha
    pha
    phx
    phy
    pea ARC_TERM_6 >> 16
    pea ARC_TERM_6 & $FFFF
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    clc
    pla
    adc #ARC_TERM_5 & $FFFF
    tay
    pla
    adc #ARC_TERM_5 >> 16
    pha
    pha
    pha
    phy
    pei (Horizontal + 2)
    pei (Horizontal)
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    clc
    pla
    adc #ARC_TERM_4 & $FFFF
    tay
    pla
    adc #ARC_TERM_4 >> 16
    pha
    pha
    pha
    phy
    pei (Horizontal + 2)
    pei (Horizontal)
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    clc
    pla
    adc #ARC_TERM_3 & $FFFF
    tay
    pla
    adc #ARC_TERM_3 >> 16
    pha
    pha
    pha
    phy
    pei (Horizontal + 2)
    pei (Horizontal)
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    clc
    pla
    adc #ARC_TERM_2 & $FFFF
    tay
    pla
    adc #ARC_TERM_2 >> 16
    pha
    pha
    pha
    phy
    pei (Horizontal + 2)
    pei (Horizontal)
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher
    clc
    pla
    adc #ARC_TERM_1 & $FFFF
    tay
    pla
    adc #ARC_TERM_1 >> 16
    pha
    pha
    pha
    phy
    pei (Vertical + 2)
    pei (Vertical)
    ldx #TOOL_FRAC_MUL
    jsl ToolDispatcher

    ; Makes a Fixed of the Frac, with rounding.
    pla
    ply
    sty Result
    asl a
    rol Result
    rol Result + 2
    asl a
    rol Result
    rol Result + 2
    asl a
    bcc AddUp
    inc Result
    bne AddUp
    inc Result + 2

    ;; Bit 15 is set for a horizontal coordinate that is at least the vertical one, bit 14 when it was negative, and
    ;; bit 13 when the vertical one was.
    AddUp:
    pla
    asl a
    sta Horizontal
    bcs CheckLeft

    ; Takes the angle from a quarter of a turn.
    lda #QUARTER_TURN & $FFFF
    sbc Result
    sta Result
    lda #QUARTER_TURN >> 16
    sbc Result + 2
    sta Result + 2

    ;; A point on the left: takes the angle from half a turn.
    CheckLeft:
    asl Horizontal
    bcc CheckBelow
    lda #HALF_TURN & $FFFF
    sbc Result
    sta Result
    lda #HALF_TURN >> 16
    sbc Result + 2
    sta Result + 2

    ;; A point below: the angle is negative.
    CheckBelow:
    asl Horizontal
    bcc Finish
    lda #0
    sbc Result
    sta Result
    lda #0
    sbc Result + 2
    sta Result + 2

    ;; Ends without an error.
    Finish:
    jmp Return8::PullPage
.endproc

;; HiWord: puts the high word of a 32-bit number in the caller's result.
;; Out: A = 0, carry = clear
.proc HiWord
    phd
    tsc
    tcd
    lda LoWord::Number + 2
    bra LoWord::SetResult
.endproc

;; LoWord: puts the low word of a 32-bit number in the caller's result.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetResult = A is the word
.proc LoWord
    ;; The number.
    Number = $09

    ;; The caller's result.
    Result = $0D

    phd
    tsc
    tcd
    lda Number

    ;; Sets the result.
    SetResult:
    sta Result
    jmp Return4::PullPage
.endproc

;; Long2Fix: makes a Fixed of a 32-bit integer. One that does not fit gives the highest or the lowest Fixed.
;; Out: A = 0, carry = clear
.proc Long2Fix
    ldx #FIXED_FRACTION_BITS - 1
    bra Fix2Frac::ShiftUp
.endproc

;; Fix2Frac: makes a Frac of a Fixed. One that does not fit gives the highest or the lowest Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   ShiftUp = X has the bits to shift the number up, less one
.proc Fix2Frac
    ldx #FRAC_FRACTION_BITS - FIXED_FRACTION_BITS - 1

    ;; Takes the sign off the number.
    ShiftUp:
    phd
    tsc
    tcd
    lda Frac2Fix::Number
    sta Frac2Fix::Result
    lda Frac2Fix::Number + 2
    sta Frac2Fix::Result + 2
    pha
    bpl NextBit
    lda #0
    sec
    sbc Frac2Fix::Result
    sta Frac2Fix::Result
    lda #0
    sbc Frac2Fix::Result + 2
    sta Frac2Fix::Result + 2
    bmi Frac2Fix::Overflow

    ;; Shifts it up by a bit.
    NextBit:
    asl Frac2Fix::Result
    rol Frac2Fix::Result + 2
    bmi Frac2Fix::Overflow
    dex
    bpl NextBit
    bra X2Frac::SetSign
.endproc

;; Fix2Long: makes a rounded 32-bit integer of a Fixed.
;; Out: A = 0, carry = clear
.proc Fix2Long
    ldx #FIXED_FRACTION_BITS - 1
    bra Frac2Fix::ShiftDown
.endproc

;; Frac2Fix: makes a rounded Fixed of a Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   ShiftDown = X has the bits to shift the number down, less one
;;   Overflow = gives the highest or the lowest number, by the sign on the stack
;;   Zero = gives 0, with the sign on the stack
.proc Frac2Fix
    ;; The number.
    Number = $09

    ;; The caller's result.
    Result = $0D

    ldx #FRAC_FRACTION_BITS - FIXED_FRACTION_BITS - 1

    ;; Takes the sign off the number.
    ShiftDown:
    phd
    tsc
    tcd
    lda Number
    sta Result
    lda Number + 2
    sta Result + 2
    pha
    bpl HaveNumber
    lda #0
    sec
    sbc Result
    sta Result
    lda #0
    sbc Result + 2
    sta Result + 2

    ;; The number is positive.
    HaveNumber:
    txa
    bra X2Frac::ShiftResult

    ;; The number does not fit.
    Overflow:
    stz Result
    lda #$8000
    sta Result + 2
    pla
    bmi X2Frac::Finish
    dec Result
    dec Result + 2
    bra X2Frac::Finish

    ;; The number is too small.
    Zero:
    stz Result
    stz Result + 2
    pla
    bra X2Frac::Finish
.endproc

;; X2Fix: makes a rounded Fixed of a SANE extended number. One that does not fit gives the highest or the lowest
;; Fixed.
;; Out: A = 0, carry = clear
.proc X2Fix
    ldx #FIXED_EXPONENT
    bra X2Frac::MakeNumber
.endproc

;; X2Frac: makes a rounded Frac of a SANE extended number. One that does not fit gives the highest or the lowest Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   MakeNumber = X has the exponent of a number with bit 31 set
;;   ShiftResult = A has the bits to shift the result down, less one, and the sign is on the stack
;;   SetSign = gives the result the sign on the stack
;;   Finish = ends without an error
.proc X2Frac
    ;; The address of the extended number, and then its exponent.
    Extended = $09

    ;; The caller's result.
    Result = $0D

    ldx #FRAC_EXPONENT

    ;; Takes the high 4 bytes of the fraction, and the exponent. The low 4 bytes do not count.
    MakeNumber:
    phd
    tsc
    tcd
    ldy #4
    lda [Extended],y
    sta Result
    iny
    iny
    lda [Extended],y
    sta Result + 2
    iny
    iny
    lda [Extended],y
    pha
    and #$7FFF
    sta Extended

    ; Carry is clear, so that this is one less.
    txa
    clc
    sbc Extended
    bmi Frac2Fix::Overflow
    cmp #33
    bpl Frac2Fix::Zero

    ;; Shifts the result down by a bit.
    ShiftResult:
    lsr Result + 2
    ror Result
    dec a
    bpl ShiftResult

    ; Rounds by the last bit that went out.
    bcc CheckResult
    inc Result
    bne CheckResult
    inc Result + 2

    ;; A number with bit 31 set does not fit.
    CheckResult:
    bit Result + 2
    bmi Frac2Fix::Overflow

    ;; Gives the result its sign.
    SetSign:
    pla
    bpl Finish
    lda #0
    sec
    sbc Result
    sta Result
    lda #0
    sbc Result + 2
    sta Result + 2

    ;; Ends without an error.
    Finish:
    jmp Return4::PullPage
.endproc
