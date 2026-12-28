; retrocore: style=strict

;; Numbers: from text, from registers, and back to registers.
;;
;; A number has five bytes: an exponent, 128 more than the power of 2, and a mantissa from 1/2 to 1, high byte first,
;; with the sign in place of its first bit, which is always 1. The number 0 has five bytes of 0.

;; Reads a number in the text: digits with a point and an exponent.
;; In: A = its first character
;; Out: CalculatorStack = the number
;; Errors: Number too big
;; Also: DEC_TO_FP (ZX81ROM)
.proc ReadNumber
    CALL ReadDigits
    CP '.'
    JR NZ,TestExponent
    RST $28
    .byte CalcOp::ONE                   ; memory 0 = the digit's place, 1 to start with
    .byte CalcOp::STORE+0
    .byte CalcOp::DELETE
    .byte CalcOp::END
    ;; Also: NXTDGT_1 (ZX81ROM)
    NextDigit:
    RST $20
    CALL PushDigit
    JR C,TestExponent
    RST $28
    .byte CalcOp::RECALL+0
    .byte CalcOp::TEN
    .byte CalcOp::DIVIDE                ; the next place is a tenth
    .byte CalcOp::STORE+0
    .byte CalcOp::MULTIPLY
    .byte CalcOp::ADD
    .byte CalcOp::END
    JR NextDigit
    ;; Also: E_FORMAT (ZX81ROM)
    TestExponent:
    CP 'E'
    RET NZ

    ; A first byte that isn't 0 makes memory 0 count as true below: a positive exponent.
    LD [IY+CalculatorCells-ErrorNumber],$FF
    RST $20
    CP '+'
    JR Z,AfterSign
    CP '-'
    JR NZ,ExponentDigits
    INC [IY+CalculatorCells-ErrorNumber] ; 0: negative
    ;; Also: SIGN_DONE (ZX81ROM)
    AfterSign:
    RST $20
    ;; Also: ST_E_PART (ZX81ROM)
    ExponentDigits:
    CALL ReadDigits
    RST $28
    .byte CalcOp::RECALL+0
    CalcJumpTrue Scale
    .byte CalcOp::NEGATE
    Scale:
    .byte CalcOp::SCALE
    .byte CalcOp::END
    RET
.endproc

;; Puts a digit's value on the calculator's stack.
;; In: A = the character
;; Out: carry = set if it is no digit
;; Also: STK_DIGIT (ZX81ROM)
.proc PushDigit
    CP '0'
    RET C
    CP '9'+1
    CCF
    RET C
    SUB '0'
    ;; Puts the byte in A on the calculator's stack.
    ;; Also: STACK_A (ZX81ROM)
    PushA:
    LD C,A
    LD B,0
    ;; Puts the word in BC on the calculator's stack.
    ;; Also: STACK_BC (ZX81ROM)
    PushBc:
    LD IY,ErrorNumber                   ; for the return from USR
    PUSH BC
    RST $28
    .byte CalcOp::ZERO
    .byte CalcOp::END
    POP BC
    LD [HL],EXPONENT_OF_1+16
    LD A,B
    AND A
    JR NZ,Normalize
    LD [HL],A
    OR C
    RET Z                               ; it is 0
    LD B,C
    LD C,[HL]
    LD [HL],EXPONENT_OF_1+8             ; one byte is enough
    ;; Also: NORML_FP (ZX81ROM)
    Normalize:
    DEC [HL]
    SLA C
    RL B
    JR NC,Normalize
    SRL B                               ; the sign goes in place of the first 1
    RR C
    INC HL
    LD [HL],B
    INC HL
    LD [HL],C
    DEC HL
    DEC HL
    RET
.endproc

;; Reads digits as a whole number.
;; In: A = the first character
;; Out: CalculatorStack = the number, 0 if there are none; A = the character after them
;; Also: INT_TO_FP (ZX81ROM)
.proc ReadDigits
    PUSH AF
    RST $28
    .byte CalcOp::ZERO
    .byte CalcOp::END
    POP AF
    ;; Also: NXT_DGT_2 (ZX81ROM)
    NextDigit:
    CALL PushDigit
    RET C
    RST $28
    .byte CalcOp::EXCHANGE
    .byte CalcOp::TEN
    .byte CalcOp::MULTIPLY
    .byte CalcOp::ADD
    .byte CalcOp::END
    RST $20
    JR NextDigit
.endproc

;; The calculator's `SCALE`: multiplies a number by a power of 10.
;; In: CalculatorStack = the number and the power
;; Out: CalculatorStack = the product
;; Errors: Number too big
;; Also: E_TO_FP (ZX81ROM)
.proc ScaleByTen
    RST $28
    .byte CalcOp::DUPLICATE
    .byte CalcOp::LESS_ZERO
    .byte CalcOp::STORE+0               ; memory 0 = 1 for a negative power
    .byte CalcOp::DELETE
    .byte CalcOp::ABS                   ; n, the power without its sign, m
    ;; Also: E_YET (ZX81ROM)
    Next:
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT              ; n, m-1
    .byte CalcOp::DUPLICATE
    .byte CalcOp::LESS_ZERO
    CalcJumpTrue Done                   ; all is done
    .byte CalcOp::DUPLICATE             ; n, m, m
    .byte CalcOp::NUMBER,$33,$40        ; 6
    .byte CalcOp::SUBTRACT              ; n, m, m-6
    .byte CalcOp::DUPLICATE
    .byte CalcOp::LESS_ZERO
    CalcJumpTrue One
    .byte CalcOp::EXCHANGE              ; n, m-6, m
    .byte CalcOp::DELETE
    .byte CalcOp::EXCHANGE              ; m-6, n
    .byte CalcOp::NUMBER,$80,$48,$18,$96,$80 ; m-6, n, 10^7
    CalcJump HaveFactor
    ;; Also: E_ONE (ZX81ROM)
    One:
    .byte CalcOp::DELETE
    .byte CalcOp::EXCHANGE              ; m, n
    .byte CalcOp::TEN                   ; m, n, 10
    ;; Also: E_M_D (ZX81ROM)
    HaveFactor:
    .byte CalcOp::RECALL+0
    CalcJumpTrue Divide
    .byte CalcOp::MULTIPLY
    CalcJump GoOn
    ;; Also: E_DIV (ZX81ROM)
    Divide:
    .byte CalcOp::DIVIDE
    ;; Also: E_EXC (ZX81ROM)
    GoOn:
    .byte CalcOp::EXCHANGE
    CalcJump Next
    ;; Also: END_E (ZX81ROM)
    Done:
    .byte CalcOp::DELETE
    .byte CalcOp::END
    RET
.endproc

;; Takes a number off the calculator's stack, and rounds it.
;; Out: BC = its absolute value; A = the low byte; carry = set if it is too large; zero = set unless it is negative
;; Also: FP_TO_BC (ZX81ROM)
.proc PopWord
    CALL PopFive
    AND A
    JR NZ,NotZero
    LD B,A                              ; 0
    LD C,A
    PUSH AF
    JR Done
    ;; Also: NOT_ZERO (ZX81ROM)
    NotZero:
    LD B,E                              ; B, C, E = the mantissa's first three bytes
    LD E,C
    LD C,D
    SUB EXPONENT_OF_1+16
    CCF                                 ; carry = set for 65536 and more
    BIT 7,B
    PUSH AF
    SET 7,B
    JR C,Done
    INC A
    NEG                                 ; the bits to shift out
    CP 8
    JR C,TestBits
    LD E,C
    LD C,B
    LD B,0
    SUB 8
    ;; Also: SHIFT_TST (ZX81ROM)
    TestBits:
    AND A
    LD D,A
    LD A,E
    RLCA                                ; carry = the highest bit after BC, if no more are shifted
    JR Z,Round
    ;; Also: SHIFT_BC (ZX81ROM)
    NextShift:
    SRL B
    RR C
    DEC D
    JR NZ,NextShift
    ;; Also: IN_PLACE (ZX81ROM)
    Round:
    JR NC,Done
    INC BC
    LD A,B
    OR C
    JR NZ,Done                          ; it didn't go over
    POP AF
    SCF
    PUSH AF
    ;; Also: FBC_END (ZX81ROM)
    Done:
    PUSH BC

    ; Gets HL and DE for the calculator's stack.
    RST $28
    .byte CalcOp::END
    POP BC
    POP AF
    LD A,C
    RET
.endproc

;; Takes a number off the calculator's stack, and rounds it.
;; Out: A = its absolute value; carry = set if it is above 255; zero = set unless it is negative
;; Also: FP_TO_A (ZX81ROM)
.proc PopByte
    CALL PopWord
    RET C
    PUSH AF
    DEC B
    INC B
    JR Z,Fits
    POP AF
    SCF
    RET
    ;; Also: FP_A_END (ZX81ROM)
    Fits:
    POP AF
    RET
.endproc
