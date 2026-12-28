; retrocore: style=strict

;; The operators. Each gets the value before it in HL and the one after it in DE, and returns its value in HL.
;;
;; True is -1 and false is 0.

;; The operators' routines, from <Token::MINUS> on, and then those for strings.
OperatorRoutines:
    .word Subtract                      ; -
    .word Add                           ; +
    .word Multiply                      ; *
    .word Divide                        ; /
    .word AndOperator                   ; AND
    .word OrOperator                    ; OR
    .word Power                         ; **
    .word Equal                         ; =
    .word Greater                       ; >
    .word Less                          ; <
    .word StringEqual                   ; = for strings
    .word StringGreater                 ; > for strings
    .word StringLess                    ; < for strings

;; HL - DE.
;; Errors: Number too big
.proc Subtract
    AND A
    SBC HL,DE
    JR Add::TestOverflow
.endproc

;; HL + DE.
;; Errors: Number too big
.proc Add
    AND A
    ADC HL,DE
    TestOverflow:
    RET PO
    TooBig:
    RST $08
    .byte ErrorCode::NUMBER_TOO_BIG
.endproc

;; HL * DE.
;; Errors: Number too big
.proc Multiply
    CALL TakeSigns
    PUSH BC
    EX AF,AF'                           ; keeps the signs
    CALL MultiplyUnsigned
    JR NZ,Power::Overflow
    ;; Gives the result its sign, bit 0 of A', and takes a word off the stack.
    SetSign:
    POP BC
    EX AF,AF'
    RRA
    RET NC
    JP Negate
.endproc

;; Multiplies two numbers without signs.
;; In: HL, DE = the numbers
;; Out: BC = the product's high word; HL = its low word; zero = set if it is below 32768
;; Keeps: DE
.proc MultiplyUnsigned
    LD B,H
    LD C,L
    LD A,$10
    LD HL,0
    NextBit:
    ADD HL,HL
    RL C
    RL B
    JR NC,Count
    ADD HL,DE
    JR NC,Count
    INC BC
    Count:
    DEC A
    JR NZ,NextBit
    LD A,H
    AND $80
    OR B
    OR C
    RET
.endproc

;; HL ** DE.
;; Errors: Number too big, for a negative DE too
.proc Power
    BIT 7,D
    JR NZ,Add::TooBig
    XOR A
    CALL TakeSigns::TakeSign            ; HL without its sign, and A = 1 if it was negative
    AND E                               ; bit 0 = the result's sign, if the power is odd
    EX AF,AF'
    PUSH BC
    LD B,D
    LD C,E
    EX DE,HL
    LD HL,1
    Next:
    DEC BC
    BIT 7,B
    JR NZ,Multiply::SetSign
    PUSH BC
    CALL MultiplyUnsigned
    POP BC
    JR Z,Next
    Overflow:
    POP BC
    JR Add::TooBig
.endproc

;; HL / DE, without the rest.
;; Errors: Number too big, for a DE of 0 too
.proc Divide
    LD A,D
    OR E
    JR Z,Add::TooBig
    CALL TakeSigns
    PUSH BC
    RRA                                 ; carry = the result's sign, which goes through HL to the end
    ADC HL,HL
    LD A,H
    LD C,L
    LD HL,0
    LD B,$10
    NextBit:
    ADC HL,HL
    SBC HL,DE
    JR NC,StoreBit                      ; it goes into it: carry = clear for a 1
    ADD HL,DE
    StoreBit:
    RL C
    RLA
    DJNZ NextBit
    LD H,A
    LD L,C
    INC HL                              ; the bits are the opposite ones, so this is minus the result
    POP BC
    RET C                               ; and the result is negative
    JR Negate
.endproc

;; HL AND DE, bit by bit.
.proc AndOperator
    LD A,H
    AND D
    LD H,A
    LD A,L
    AND E
    LD L,A
    RET
.endproc

;; HL OR DE, bit by bit.
.proc OrOperator
    LD A,H
    OR D
    LD H,A
    LD A,L
    OR E
    LD L,A
    RET
.endproc

;; HL = DE.
.proc Equal
    AND A
    SBC HL,DE
    ;; Out: HL = -1 if zero is set, and otherwise 0
    FromZero:
    LD HL,$FFFF
    RET Z
    INC HL
    RET
.endproc

;; HL > DE.
.proc Greater
    EX DE,HL
.endproc

;; HL < DE.
;; Out: HL = -1 or 0; carry = set if it is less
.proc Less
    AND A
    SBC HL,DE
    LD A,H
    RLA                                 ; carry = the difference's sign
    JP PO,FromCarry
    CCF                                 ; which is wrong after an overflow
    ;; Out: HL = -1 if carry is set, and otherwise 0
    FromCarry:
    SBC HL,HL
    RET
.endproc

;; Whether the strings at HL and DE are the same.
.proc StringEqual
    CALL CompareStrings
    JR Equal::FromZero
.endproc

;; Whether the string at HL comes before the one at DE.
.proc StringLess
    EX DE,HL
.endproc

;; Whether the string at HL comes after the one at DE.
.proc StringGreater
    CALL CompareStrings
    JR Less::FromCarry
.endproc

;; Compares two strings.
;; In: HL, DE = the strings
;; Out: zero = set if they are the same; carry = set if DE's comes before HL's
.proc CompareStrings
    LD A,[DE]
    CP [HL]
    RET NZ
    DEC A
    RET Z                               ; both end here
    INC DE
    INC HL
    JR CompareStrings
.endproc

;; Takes the signs off HL and DE. It exchanges them twice, so each stays in its place.
;; Out: A = how many were negative
;; Keeps: BC
.proc TakeSigns
    XOR A
    CALL Exchange
    Exchange:
    EX DE,HL
    ;; Takes the sign off HL.
    ;; In: A = a count
    ;; Out: HL = the number without its sign; A = 1 more if it was negative
    TakeSign:
    BIT 7,H
    RET Z
    INC A
.endproc

;; Negates HL. A and the flags are as before.
;; Keeps: BC, DE
.proc Negate
    EX AF,AF'
    LD A,H
    CPL
    LD H,A
    LD A,L
    CPL
    LD L,A
    INC HL
    EX AF,AF'
    RET
.endproc
