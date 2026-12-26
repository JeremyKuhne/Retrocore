; retrocore: style=strict

;; Prints numbers, for PRINT and STR$: up to 8 digits, and an exponent if the number is 1E8 or more, or below 1E-5.
;;
;; The digits go to <DigitBuffer>, one to a byte. <DigitCount> counts them, and <PointPlace> has how many are before the
;; point, or as a negative number the zeros after it.

;; Prints a number.
;;
;; Of a number between -1 and 1, but for 0, a 0 stays on the calculator's stack. So `"2"+STR$ 0.5` isn't right.
;; In: CalculatorStack = the number
;; Also: PRINT_FP (SPECROM)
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
    ;; Also: PF_NEGTVE (SPECROM)
    Negative:
    .byte CalcOp::ABS
    .byte CalcOp::END
    LD A,'-'
    RST $10
    RST $28
    ;; Also: PF_POSTVE (SPECROM)
    Positive:
    .byte CalcOp::ZERO
    .byte CalcOp::STORE+3
    .byte CalcOp::STORE+4
    .byte CalcOp::STORE+5               ; no digits, no point's place
    .byte CalcOp::DELETE
    .byte CalcOp::END
    EXX
    PUSH HL                             ; the literals' address: DE' and HL' are used below
    EXX
    ;; Also: PF_LOOP (SPECROM)
    Split:
    RST $28
    .byte CalcOp::DUPLICATE
    .byte CalcOp::INT
    .byte CalcOp::STORE+2
    .byte CalcOp::SUBTRACT
    .byte CalcOp::RECALL+2
    .byte CalcOp::EXCHANGE              ; its whole part, its fraction
    .byte CalcOp::STORE+2
    .byte CalcOp::DELETE                ; the whole part, i; memory 2 = the fraction
    .byte CalcOp::END
    LD A,[HL]
    AND A
    JR NZ,Large                         ; i isn't small enough for two bytes
    CALL GetWholeNumber
    LD B,16                             ; bits
    LD A,D
    AND A
    JR NZ,HaveWhole
    OR E
    JR Z,Fraction                       ; i is 0
    LD D,E
    LD B,8
    ;; Also: PF_SAVE (SPECROM)
    HaveWhole:
    PUSH DE
    EXX
    POP DE                              ; DE' = the bits, highest first
    EXX
    JR NextBit
    ;; The number is below 1. It is multiplied by a power of 10, to start with its first digit.
    ;; Also: PF_SMALL (SPECROM)
    Fraction:
    RST $28
    .byte CalcOp::RECALL+2              ; i = 0 stays below it
    .byte CalcOp::END
    LD A,[HL]
    SUB $7E                             ; 1/8's exponent: from there on there are no zeros
    CALL GetDigitsOfPower
    LD D,A
    LD A,[PointPlace]
    SUB D
    LD [PointPlace],A
    LD A,D
    CALL ScaleByTen
    RST $28
    .byte CalcOp::DUPLICATE
    .byte CalcOp::INT
    .byte CalcOp::STORE+1               ; memory 1 = the first digit
    .byte CalcOp::SUBTRACT
    .byte CalcOp::RECALL+1
    .byte CalcOp::END
    CALL GetDigitsOfPower::PopByte
    PUSH HL
    LD [DigitBuffer],A
    DEC A
    RLA
    SBC A,A
    INC A                               ; 1, or 0 if the digit is 0
    LD HL,DigitCount
    LD [HL],A
    INC HL
    ADD A,[HL]
    LD [HL],A                           ; the point's place, too
    POP HL
    JP Digits
    ;; The number has an exponent. If it has more than 27 bits, it is first divided to about 8 digits.
    ;; Also: PF_LARGE (SPECROM)
    Large:
    SUB $80
    CP 28
    JR C,Medium
    CALL GetDigitsOfPower
    SUB 7
    LD B,A
    LD HL,PointPlace
    ADD A,[HL]
    LD [HL],A
    LD A,B
    NEG
    CALL ScaleByTen
    JR Split
    ;; Also: PF_MEDIUM (SPECROM)
    Medium:
    EX DE,HL
    CALL FetchTwo
    EXX
    SET 7,D                             ; the first bit is always 1
    LD A,L                              ; L' = the exponent
    EXX
    SUB $80
    LD B,A
    ;; Moves the whole part's B bits, highest first, into five bytes of decimal digits.
    ;; Also: PF_BITS (SPECROM)
    NextBit:
    SLA E
    RL D
    EXX
    RL E
    RL D
    EXX
    LD HL,DigitBuffer+9
    LD C,5
    ;; Also: PF_BYTES (SPECROM)
    NextPair:
    LD A,[HL]
    ADC A,A                             ; twice as much, and the bit
    DAA
    LD [HL],A
    DEC HL
    DEC C
    JR NZ,NextPair
    DJNZ NextBit
    XOR A
    LD HL,DigitBuffer+5
    LD DE,DigitBuffer
    LD B,9                              ; digits; a tenth is always 0
    RLD                                 ; A = the first pair's low digit next
    LD C,$FF                            ; no digit so far
    ;; Also: PF_DIGITS (SPECROM)
    NextDigit:
    RLD
    JR NZ,StoreDigit                    ; not 0
    DEC C
    INC C
    JR NZ,NextNibble                    ; a 0 before the first digit
    ;; Also: PF_INSERT (SPECROM)
    StoreDigit:
    LD [DE],A
    INC DE
    INC [IY+DigitCount-ErrorNumber]
    INC [IY+PointPlace-ErrorNumber]
    LD C,0
    ;; Also: PF_TEST_2 (SPECROM)
    NextNibble:
    BIT 0,B
    JR Z,CountDigit
    INC HL
    ;; Also: PF_ALL_9 (SPECROM)
    CountDigit:
    DJNZ NextDigit
    LD A,[DigitCount]
    SUB 9
    JR C,AddFraction
    DEC [IY+DigitCount-ErrorNumber]     ; 8 digits are enough
    LD A,4
    CP [IY+DigitBuffer+8-ErrorNumber]   ; carry = set to round up
    JR Round
    ;; Also: PF_MORE (SPECROM)
    AddFraction:
    RST $28
    .byte CalcOp::DELETE
    .byte CalcOp::RECALL+2              ; the fraction
    .byte CalcOp::END
    ;; Also: PF_FRACTN (SPECROM)
    Digits:
    EX DE,HL

    ; DE' DE = the fraction as four bytes.
    CALL FetchTwo
    EXX
    LD A,$80
    SUB L
    LD L,0
    SET 7,D
    EXX
    CALL ShiftRight
    ;; Also: PF_FRN_LP (SPECROM)
    NextDecimal:
    LD A,[IY+DigitCount-ErrorNumber]
    CP 8
    JR C,MakeDecimal
    EXX
    RL D                                ; carry = set to round up
    EXX
    JR Round

    ; Multiplies the fraction by 10. What goes over is the digit.
    ;; Also: PF_FR_DGT (SPECROM)
    MakeDecimal:
    LD BC,2<<8                          ; two words
    ;; Also: PF_FR_EXX (SPECROM)
    NextWord:
    LD A,E
    CALL MultiplyByTen
    LD E,A
    LD A,D
    CALL MultiplyByTen
    LD D,A
    PUSH BC
    EXX
    POP BC
    DJNZ NextWord
    LD HL,DigitBuffer
    LD A,C
    LD C,[IY+DigitCount-ErrorNumber]
    ADD HL,BC
    LD [HL],A
    INC [IY+DigitCount-ErrorNumber]
    JR NextDecimal
    ;; Rounds the digits up, if carry is set, and leaves out the zeros at their end.
    ;; Also: PF_ROUND (SPECROM)
    Round:
    PUSH AF
    LD HL,DigitBuffer
    LD C,[IY+DigitCount-ErrorNumber]
    LD B,0
    ADD HL,BC
    LD B,C
    POP AF
    ;; Also: PF_RND_LP (SPECROM)
    NextBack:
    DEC HL
    LD A,[HL]
    ADC A,0
    LD [HL],A
    AND A
    JR Z,GoOn                           ; a 0 at the end
    CP 10
    CCF
    JR NC,Print                         ; no carry to the next digit
    ;; Also: PF_R_BACK (SPECROM)
    GoOn:
    DJNZ NextBack
    LD [HL],1                           ; all were 9: 1 and one more place
    INC B
    INC [IY+PointPlace-ErrorNumber]
    ;; Also: PF_COUNT (SPECROM)
    Print:
    LD [IY+DigitCount-ErrorNumber],B
    RST $28
    .byte CalcOp::DELETE
    .byte CalcOp::END
    EXX
    POP HL
    EXX
    LD BC,[DigitCount]                  ; B = the point's place
    LD HL,DigitBuffer
    LD A,B
    CP 9
    JR C,NoExponent
    CP <-4
    JR C,WithExponent
    ;; Also: PF_NOT_E (SPECROM)
    NoExponent:
    AND A
    CALL Z,PrintDigit                   ; 0 before the point
    ;; Prints C digits from HL, with the point after B of them.
    ;; Also: PF_E_SBRN (SPECROM)
    PrintDigits:
    XOR A
    SUB B
    JP M,NextWhole
    LD B,A                              ; B = the zeros after the point
    JR PrintPoint
    ;; Also: PF_OUT_LP (SPECROM)
    NextWhole:
    LD A,C
    AND A
    JR Z,PrintWhole                     ; A = 0 when there are no more
    LD A,[HL]
    INC HL
    DEC C
    ;; Also: PF_OUT_DT (SPECROM)
    PrintWhole:
    CALL PrintDigit
    DJNZ NextWhole
    ;; Also: PF_DC_OUT (SPECROM)
    PrintPoint:
    LD A,C
    AND A
    RET Z
    INC B
    LD A,'.'
    ;; Also: PF_DEC_0S (SPECROM)
    NextZero:
    RST $10
    LD A,'0'
    DJNZ NextZero
    LD B,C
    JR NextWhole
    ;; Also: PF_E_FRMT (SPECROM)
    WithExponent:
    LD D,B
    DEC D
    LD B,1                              ; one digit before the point
    CALL PrintDigits
    LD A,'E'
    RST $10
    LD C,D
    LD A,C
    AND A
    JP P,PositiveExponent
    NEG
    LD C,A
    LD A,'-'
    JR PrintExponent
    ;; Also: PF_E_POS (SPECROM)
    PositiveExponent:
    LD A,'+'
    ;; Also: PF_E_SIGN (SPECROM)
    PrintExponent:
    RST $10
    LD B,0
    JP PrintLineNumber
.endproc

;; Multiplies a byte by 10 and adds one.
;; In: A = the byte; C = the one to add
;; Out: A = the result's low byte; C = its high byte
.proc MultiplyByTen
    PUSH DE
    LD L,A
    LD H,0
    LD E,L
    LD D,H
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    ADD HL,HL
    LD E,C
    ADD HL,DE
    LD C,H
    LD A,L
    POP DE
    RET
.endproc
