; retrocore: style=strict

;; Numbers: from text, from registers, and back to registers.
;;
;; A number has five bytes. A whole number from -65535 to 65535 usually has 0, its sign as 0 or $FF, its low and its
;; high byte, and 0; a negative one is a two's complement. Others have an exponent, 128 more than the power of 2, and a
;; mantissa from 1/2 to 1, high byte first, with the sign in place of its first bit, which is always 1.

;; Reads a number in the text: digits with a point and an exponent, or BIN and binary digits.
;; In: A = its first character
;; Out: CalculatorStack = the number
;; Errors: Nonsense in BASIC, Number too big
;; Also: DEC_TO_FP (SPECROM)
.proc ReadNumber
    CP Token::BIN
    JR NZ,Decimal
    LD DE,0
    ;; Also: BIN_DIGIT (SPECROM)
    NextBit:
    RST $20
    SUB '1'
    ADC A,0                             ; 0 for both digits, and carry = set for 0
    JR NZ,BinaryDone
    EX DE,HL
    CCF
    ADC HL,HL
    JP C,Multiply::NumberTooBig
    EX DE,HL
    JR NextBit
    ;; Also: BIN_END (SPECROM)
    BinaryDone:
    LD B,D
    LD C,E
    JP PushDigit::PushBc
    ;; Also: NOT_BIN (SPECROM)
    Decimal:
    CP '.'
    JR Z,Point
    CALL ReadDigits
    CP '.'
    JR NZ,TestExponent
    RST $20
    CALL IsNotDigit
    JR C,TestExponent                   ; no digits follow
    JR Fraction
    ;; Also: DECIMAL (SPECROM)
    Point:
    RST $20                             ; a point first: there have to be digits
    CALL IsNotDigit
    ;; Also: DEC_RPT_C (SPECROM)
    Error:
    JP C,GetNumber::Nonsense
    RST $28
    .byte CalcOp::ZERO
    .byte CalcOp::END
    ;; Also: DEC_STO_1 (SPECROM)
    Fraction:
    RST $28
    .byte CalcOp::ONE
    .byte CalcOp::STORE+0               ; memory 0 = the digit's place, 1 to start with
    .byte CalcOp::DELETE
    .byte CalcOp::END
    ;; Also: NXT_DGT_1 (SPECROM)
    NextDigit:
    RST $18
    CALL PushDigit
    JR C,TestExponent
    RST $28
    .byte CalcOp::RECALL+0
    .byte CalcOp::TEN
    .byte CalcOp::DIVIDE
    .byte CalcOp::STORE+0               ; the next place is a tenth
    .byte CalcOp::MULTIPLY
    .byte CalcOp::ADD
    .byte CalcOp::END
    RST $20
    JR NextDigit
    ;; Also: E_FORMAT (SPECROM)
    TestExponent:
    CP 'E'
    JR Z,Exponent
    CP 'e'
    RET NZ
    ;; Also: SIGN_FLAG (SPECROM)
    Exponent:
    LD B,$FF                            ; positive
    RST $20
    CP '+'
    JR Z,AfterSign
    CP '-'
    JR NZ,ExponentDigits
    INC B                               ; B = 0: negative
    ;; Also: SIGN_DONE (SPECROM)
    AfterSign:
    RST $20
    ;; Also: ST_E_PART (SPECROM)
    ExponentDigits:
    CALL IsNotDigit
    JR C,Error
    PUSH BC
    CALL ReadDigits
    CALL GetDigitsOfPower::PopByte
    POP BC
    JP C,Multiply::NumberTooBig
    AND A
    JP M,Multiply::NumberTooBig         ; more than 127
    INC B                               ; zero = set for a positive one
    JR Z,Scale
    NEG
    ;; Also: E_FP_JUMP (SPECROM)
    Scale:
    JP ScaleByTen
.endproc

;; Tests whether a character is no digit.
;; In: A = the character
;; Out: carry = set if it isn't one
;; Keeps: A, BC, DE, HL
;; Also: NUMERIC (SPECROM)
.proc IsNotDigit
    CP '0'
    RET C
    CP '9'+1
    CCF
    RET
.endproc

;; Puts a digit's value on the calculator's stack.
;; In: A = the character
;; Out: carry = set if it is no digit
;; Also: STK_DIGIT (SPECROM)
.proc PushDigit
    CALL IsNotDigit
    RET C
    SUB '0'
    ;; Puts the byte in A on the calculator's stack.
    ;; Also: STACK_A (SPECROM)
    PushA:
    LD C,A
    LD B,0
    ;; Puts the word in BC on the calculator's stack.
    ;; Also: STACK_BC (SPECROM)
    PushBc:
    LD IY,ErrorNumber                   ; for the return from USR
    XOR A
    LD E,A
    LD D,C
    LD C,B
    LD B,A
    CALL PushPart::PushFive
    RST $28
    .byte CalcOp::END
    AND A
    RET
.endproc

;; Reads digits as a whole number.
;; In: A = the first character
;; Out: CalculatorStack = the number, 0 if there are none; A = the character after them
;; Also: INT_TO_FP (SPECROM)
.proc ReadDigits
    PUSH AF
    RST $28
    .byte CalcOp::ZERO
    .byte CalcOp::END
    POP AF
    ;; Also: NXT_DGT_2 (SPECROM)
    NextDigit:
    CALL PushDigit
    RET C
    RST $28
    .byte CalcOp::EXCHANGE
    .byte CalcOp::TEN
    .byte CalcOp::MULTIPLY
    .byte CalcOp::ADD
    .byte CalcOp::END
    CALL AdvanceText
    JR NextDigit
.endproc

;; Multiplies a number by a power of 10.
;; In: CalculatorStack = the number; A = the power, with a sign
;; Out: CalculatorStack = the product
;; Errors: Number too big
;; Also: E_TO_FP (SPECROM)
.proc ScaleByTen
    RLCA
    RRCA
    JR NC,Start
    CPL                                 ; its absolute value
    INC A
    ;; Also: E_SAVE (SPECROM)
    Start:
    PUSH AF
    LD HL,CalculatorCells
    CALL LessThanZero::StoreTruth       ; memory 0 = 1 for a negative power
    RST $28
    .byte CalcOp::TEN                   ; n, 10
    .byte CalcOp::END
    POP AF
    ;; Also: E_LOOP (SPECROM)
    NextBit:
    SRL A
    JR NC,TestEnd
    PUSH AF
    RST $28
    .byte CalcOp::STORE+1               ; memory 1 = the 10's power for this bit
    .byte CalcOp::RECALL+0
    CalcJumpTrue Divide                 ; a negative power
    .byte CalcOp::MULTIPLY
    CalcJump Next
    ;; Also: E_DIVSN (SPECROM)
    Divide:
    .byte CalcOp::DIVIDE
    ;; Also: E_FETCH (SPECROM)
    Next:
    .byte CalcOp::RECALL+1
    .byte CalcOp::END
    POP AF
    ;; Also: E_TST_END (SPECROM)
    TestEnd:
    JR Z,Done                           ; no more bits are set
    PUSH AF
    RST $28
    .byte CalcOp::DUPLICATE
    .byte CalcOp::MULTIPLY              ; the power for the next bit
    .byte CalcOp::END
    POP AF
    JR NextBit
    ;; Also: E_END (SPECROM)
    Done:
    RST $28
    .byte CalcOp::DELETE
    .byte CalcOp::END
    RET
.endproc

;; Gets a whole number from its five bytes.
;; In: HL = the number
;; Out: DE = its absolute value; C = its sign, 0 or $FF; HL = its fourth byte
;; Also: INT_FETCH (SPECROM)
.proc GetWholeNumber
    INC HL
    LD C,[HL]
    INC HL
    LD A,[HL]
    XOR C
    SUB C
    LD E,A
    INC HL
    LD A,[HL]
    ADC A,C
    XOR C
    LD D,A
    RET
.endproc

;; Stores DE as a whole number at HL.
;; Keeps: HL
;; Also: P_INT_STO (SPECROM)
.proc StorePositive
    LD C,0
    ;; Stores a whole number: DE = its absolute value; C = its sign.
    ;; Also: INT_STORE (SPECROM)
    Store:
    PUSH HL
    LD [HL],0
    INC HL
    LD [HL],C
    INC HL
    LD A,E
    XOR C
    SUB C
    LD [HL],A
    INC HL
    LD A,D
    ADC A,C
    XOR C
    LD [HL],A
    INC HL
    LD [HL],0
    POP HL
    RET
.endproc

;; Takes a number off the calculator's stack, and rounds it.
;; Out: BC = its absolute value; A = the low byte; carry = set if it is too large; zero = set unless it is negative
;; Also: FP_TO_BC (SPECROM)
.proc PopWord
    RST $28
    .byte CalcOp::END
    LD A,[HL]
    AND A
    JR Z,Pop                            ; a whole number
    RST $28
    .byte CalcOp::HALF
    .byte CalcOp::ADD
    .byte CalcOp::INT
    .byte CalcOp::END
    ;; Also: FP_DELETE (SPECROM)
    Pop:
    RST $28
    .byte CalcOp::DELETE
    .byte CalcOp::END
    PUSH HL
    PUSH DE
    EX DE,HL
    LD B,[HL]
    CALL GetWholeNumber
    XOR A
    SUB B                               ; carry = set if there is an exponent
    BIT 7,C
    LD B,D
    LD C,E
    LD A,E
    POP DE
    POP HL
    RET
.endproc

;; Gets how many decimal digits a power of 2 has: the whole part of n times log10(2).
;; In: A = the power, with a sign
;; Out: A = the whole part, without its sign
.proc GetDigitsOfPower
    LD D,A
    RLA
    SBC A,A
    LD E,A                              ; its sign
    LD C,A
    XOR A
    LD B,A
    CALL PushPart::PushFive
    RST $28
    .byte CalcOp::NUMBER,$EF,$1A,$20,$9A,$85 ; 0.3010299957 is log10(2)
    .byte CalcOp::MULTIPLY
    .byte CalcOp::INT
    .byte CalcOp::END
    ;; Takes a number off the calculator's stack, and rounds it.
    ;; Out: A = its absolute value; carry = set if it is above 255; zero = set unless it is negative
    ;; Also: FP_TO_A (SPECROM)
    PopByte:
    CALL PopWord
    RET C
    PUSH AF
    DEC B
    INC B
    JR Z,Fits
    POP AF
    SCF
    RET
    ;; Also: FP_A_END (SPECROM)
    Fits:
    POP AF
    RET
.endproc
