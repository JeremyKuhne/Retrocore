; retrocore: style=strict

;; Prints numbers, for PRINT and STR$: up to 8 digits, and an exponent if the number is 1E13 or more, or below 1E-5.
;;
;; The digits go to <DigitBuffer>, one to a byte, the lowest first.

;; Prints a number.
;; In: CalculatorStack = the number
;; Also: PRINT_FP (ZX81ROM)
.proc PrintNumber
    RST $28
    .byte CalcOp::DUPLICATE
    .byte CalcOp::LESS_ZERO
    CalcJumpTrue Negative
    .byte CalcOp::DUPLICATE
    .byte CalcOp::GREATER_ZERO
    CalcJumpTrue Positive
    .byte CalcOp::DELETE
    .byte CalcOp::END
    LD A,'0'
    RST $10
    RET
    ;; Also: P_NEG (ZX81ROM)
    Negative:
    .byte CalcOp::ABS
    .byte CalcOp::END
    LD A,'-'
    RST $10
    RST $28
    ;; Also: P_POS (ZX81ROM)
    Positive:
    .byte CalcOp::END
    LD A,[HL]                           ; its exponent
    CALL PushDigit::PushA
    RST $28

    ; k = int(log10(2)*(e-128.5)): the number's exponent of 10, or one off.
    .byte CalcOp::NUMBER,$78,$00,$80    ; 128.5
    .byte CalcOp::SUBTRACT
    .byte CalcOp::NUMBER,$EF,$1A,$20,$9A,$85 ; 0.3010299957
    .byte CalcOp::MULTIPLY
    .byte CalcOp::INT
    .byte CalcOp::STORE+1               ; memory 1 = k
    .byte CalcOp::NUMBER,$34,$00        ; 8
    .byte CalcOp::SUBTRACT
    .byte CalcOp::NEGATE
    .byte CalcOp::SCALE                 ; the number times 10^(8-k): 8 to 10 digits
    .byte CalcOp::HALF
    .byte CalcOp::ADD
    .byte CalcOp::INT                   ; and rounded
    .byte CalcOp::END
    LD HL,DigitBuffer
    LD [HL],ZERO_DIGIT
    LD B,10
    ;; Also: NXT_DGT_3 (ZX81ROM)
    NextDigit:
    INC HL
    PUSH HL
    PUSH BC
    RST $28
    .byte CalcOp::TEN
    .byte CalcOp::MODULUS
    .byte CalcOp::EXCHANGE              ; the rest, the last digit
    .byte CalcOp::END
    CALL PopByte
    OR ZERO_DIGIT
    POP BC
    POP HL
    LD [HL],A
    DJNZ NextDigit

    INC HL                              ; the byte after the highest digit
    LD BC,8
    PUSH HL
    ;; Also: GET_FIRST (ZX81ROM)
    FindFirst:
    DEC HL
    LD A,[HL]
    CP ZERO_DIGIT
    JR Z,FindFirst
    SBC HL,BC
    PUSH HL                             ; the ninth digit from there
    LD A,[HL]
    ADD A,$100-(ZERO_DIGIT+5)           ; carry = set for 5 and more
    PUSH AF
    ;; Also: ROUNDUP (ZX81ROM)
    RoundUp:
    POP AF
    INC HL
    LD A,[HL]
    ADC A,0
    DAA
    PUSH AF
    AND $0F
    LD [HL],A
    SET 7,[HL]
    JR Z,RoundUp                        ; a 0, or 10 that became one: it is <END_OF_DIGITS>
    POP AF
    POP HL
    LD B,6
    ;; Also: MARKERS (ZX81ROM)
    NextEnd:
    LD [HL],END_OF_DIGITS
    DEC HL
    DJNZ NextEnd
    RST $28
    .byte CalcOp::DELETE
    .byte CalcOp::RECALL+1
    .byte CalcOp::END
    CALL PopByte
    JR Z,HaveExponent
    NEG
    ;; Also: SIGND_EXP (ZX81ROM)
    HaveExponent:
    LD E,A
    INC E
    INC E
    POP HL
    ;; Also: GET_FST_2 (ZX81ROM)
    SkipZeros:
    DEC HL
    DEC E
    LD A,[HL]
    AND $0F
    JR Z,SkipZeros

    ; E = the exponent of 10 of the first digit.
    LD A,E
    SUB 5
    CP 8
    JP P,WithExponent                   ; it is 13 or more
    CP <-10
    JP M,WithExponent                   ; it is less than -5
    ADD A,6                             ; the digits before the point
    JR Z,ZeroFirst                      ; none, but the first is right after it
    JP M,SmallNumber
    LD B,A
    ;; Also: OUT_B_CHS (ZX81ROM)
    NextWhole:
    CALL PrintNextDigit
    DJNZ NextWhole
    JR PrintPoint
    ;; Also: E_NEEDED (ZX81ROM)
    WithExponent:
    LD B,E
    CALL PrintNextDigit
    CALL PrintPoint
    LD A,'E'
    RST $10
    LD A,B
    AND A
    JP P,PositiveExponent
    NEG
    LD B,A
    LD A,'-'
    JR PrintExponent
    ;; Also: PLUS_SIGN (ZX81ROM)
    PositiveExponent:
    LD A,'+'
    ;; Also: OUT_SIGN (ZX81ROM)
    PrintExponent:
    RST $10
    LD A,B
    LD B,$FF
    ;; Also: TEN_MORE (ZX81ROM)
    NextTen:
    INC B
    SUB 10
    JR NC,NextTen
    ADD A,10
    LD C,A
    LD A,B
    AND A
    JR Z,Ones
    CALL PrintDigit
    ;; Also: BYTE_TWO (ZX81ROM)
    Ones:
    LD A,C
    CALL PrintDigit
    RET
    ;; Also: EXP_MINUS (ZX81ROM)
    SmallNumber:
    NEG
    LD B,A
    LD A,'.'
    RST $10
    .if VERSION != VERSION_TS1500
    LD A,'0'
    ;; Also: OUT_ZEROS (ZX81ROM)
    NextZero:
    RST $10
    .else
    ;; Also: OUT_ZEROS (ZX81ROM)
    NextZero:
    LD A,'0'                            ; for the printer, which doesn't keep it
    RST $10
    .endif
    DJNZ NextZero
    JR NextAfterPoint
    ;; Also: OUT_ZERO (ZX81ROM)
    ZeroFirst:
    LD A,'0'
    RST $10

    ; Overflow is set only for <END_OF_DIGITS>.
    ;; Also: TEST_INT (ZX81ROM)
    PrintPoint:
    DEC [HL]
    INC [HL]
    RET PE                              ; no digits after the point
    LD A,'.'
    RST $10
    ;; Also: TEST_DONE (ZX81ROM)
    NextAfterPoint:
    DEC [HL]
    INC [HL]
    RET PE
    CALL PrintNextDigit
    JR NextAfterPoint
.endproc

;; Prints a digit, and goes to the next lower one.
;; In: HL = the digit
;; Out: HL = the next
;; Also: OUT_NEXT (ZX81ROM)
.proc PrintNextDigit
    LD A,[HL]
    AND $0F
    CALL PrintDigit
    DEC HL
    RET
.endproc
