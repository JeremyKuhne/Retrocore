; retrocore: style=strict

;; The words for integers.

    Header "ABS", PortOut

;; `ABS` ( n -- n ). Drops a number's sign.
.proc Absolute
    .word ListCode
    .word Dup, ApplySign, Exit
.endproc

    Header "0=", Absolute

;; `0=` ( n -- flag ). 1 if the number is 0, and 0 otherwise.
.proc ZeroEquals
    .word Code
    Code:
    RST $18
    LD A,D
    OR E
    CP 1                                ; carry = set only for 0
    ;; Puts carry on the stack, as 1 or 0.
    PushCarry:
    LD A,0                              ; with carry as it is
    LD D,A
    RLA
    LD E,A
    RST $10
    JP [IY]
.endproc

    Header "0<", ZeroEquals

;; `0<` ( n -- flag ). 1 if the number is negative.
.proc ZeroLess
    .word Code
    Code:
    RST $18
    RL D
    JR ZeroEquals::PushCarry
.endproc

    Header "0>", ZeroLess

;; `0>` ( n -- flag ). 1 if the number is above 0.
.proc ZeroGreater
    .word Code
    Code:
    RST $18
    LD A,D
    OR E
    JR Z,ZeroEquals::PushCarry          ; carry = clear for 0
    RL D
    CCF
    JR ZeroEquals::PushCarry
.endproc

    Header "=", ZeroGreater

;; `=` ( n1 n2 -- flag ). 1 if the numbers are equal.
.proc Equals
    .word ListCode
    .word Subtract, ZeroEquals, Exit
.endproc

    Header ">", Equals

;; `>` ( n1 n2 -- flag ). 1 if n1 is above n2.
.proc Greater
    .word Code
    Code:
    RST $18
    PUSH DE
    RST $18
    POP HL                              ; HL = n2, and DE = n1
    CALL IsLess
    JR ZeroEquals::PushCarry
.endproc

    Header "<", Greater

;; `<` ( n1 n2 -- flag ). 1 if n1 is below n2.
.proc Less
    .word ListCode
    .word Swap, Greater, Exit
.endproc

    Header "U<", Less

;; `U<` ( n1 n2 -- flag ). 1 if n1 is below n2, as numbers without a sign.
.proc UnsignedLess
    .word Code
    Code:
    CALL PopToBC
    Compare:
    RST $18
    EX DE,HL
    AND A
    SBC HL,BC
    JR ZeroEquals::PushCarry
.endproc

    Header "D<", UnsignedLess

;; `D<` ( double1 double2 -- flag ). 1 if double1 is below double2.
.proc DoubleLess
    .word Code
    Code:
    RST $18                             ; the high cell of the second
    PUSH DE
    CALL PopToBC                        ; its low one
    RST $18                             ; the first's high cell
    POP HL
    AND A
    SBC HL,DE
    JR Z,UnsignedLess::Compare          ; they are equal, so the low cells tell
    ADD HL,DE
    EX DE,HL
    CALL IsLess
    RST $18                             ; the first's low cell; carry stays
    JR ZeroEquals::PushCarry
.endproc

;; Compares two signed numbers.
;; In: HL = the first; DE = the second
;; Out: carry = set if the first is below the second
;; Keeps: BC, DE
.proc IsLess
    LD A,H
    XOR D
    JP M,SignToCarry                    ; with different signs, the first one's tells
    SBC HL,DE
    SignToCarry:
    RL H
    RET
.endproc

    Header "U*", DoubleLess

;; `U*` ( n1 n2 -- double ). Multiplies two numbers without signs.
.proc UnsignedMultiply
    .word Code
    Code:
    RST $18
    CALL PopToBC
    LD HL,0
    LD A,16
    NextBit:
    ADD HL,HL
    EX DE,HL
    ADC HL,HL
    EX DE,HL
    JR NC,CheckLast
    ADD HL,BC
    JR NC,CheckLast
    INC DE
    CheckLast:
    DEC A
    JR NZ,NextBit
    EX DE,HL                            ; HL = the high cell, and DE = the low one
    JR DivideDouble::PushDouble
.endproc

;; ( double n -- remainder double ). Divides without signs, with a quotient of two cells.
.proc DivideDouble
    .word Code
    Code:
    RST $18                             ; the divisor, for the other set
    EXX
    RST $18                             ; the high cell
    PUSH DE
    RST $18                             ; the low one
    POP HL
    LD A,H
    OR L
    LD A,33                             ; the bits and one more, as each comes out a turn later
    JR NZ,HaveCount
    EX DE,HL                            ; the high cell is 0, so 16 bits are enough
    LD A,17
    HaveCount:
    EXX                                 ; DE = the divisor; the other set has the dividend in HL and DE

    ; HL is the remainder so far, in which the dividend's bits go from the right.
    LD B,A
    XOR A
    LD H,A
    LD L,A
    LD C,A
    NextBit:
    ADC HL,HL
    SBC A,A                             ; $FF if the remainder needs a bit 16
    AND A
    SBC HL,DE
    SBC A,C                             ; no carry if the divisor fits
    JR NC,HaveBit
    ADD HL,DE
    HaveBit:
    CCF                                 ; the quotient's bit
    EXX
    EX DE,HL
    ADC HL,HL                           ; it goes in as a bit of the dividend comes out
    EX DE,HL
    ADC HL,HL
    EXX
    DJNZ NextBit
    EX DE,HL                            ; the remainder
    RST $10
    EXX                                 ; HL = the quotient's high cell, and DE = its low one
    PushDouble:
    PUSH HL
    RST $10
    POP DE
    RST $10
    JP [IY]
.endproc

    Header "/MOD", UnsignedMultiply

;; `/MOD` ( n1 n2 -- remainder quotient ). Divides; the remainder has the sign of n1.
.proc DivideWithRemainder
    .word ListCode
    .word Swap, ToReturn
    .word LoopCounter                   ; the return stack has n1
    .word Absolute
    Byte 0                              ; |n1| as a double
    Divide:
    .word Rotate, Dup
    .word LoopCounter                   ; the sign of the dividend
    .word BitwiseXor                    ; the sign of the quotient
    .word ToReturn, Absolute, UnsignedDivide, FromReturn, ApplySign, Swap
    .word FromReturn                    ; the sign of the dividend
    .word ApplySign, Swap, Exit
.endproc

    Header "*/MOD", DivideWithRemainder

;; `*/MOD` ( n1 n2 n3 -- remainder quotient ). Divides n1 * n2, which has two cells here, by n3.
.proc ScaleWithRemainder
    .word ListCode
    .word Rotate, ToReturn, LoopCounter, Absolute, Rotate, Dup, FromReturn
    .word BitwiseXor                    ; the sign of the product
    .word ToReturn, Absolute, UnsignedMultiply
    Jump RepeatJump, DivideWithRemainder::Divide
.endproc

    Header "/", ScaleWithRemainder

;; `/` ( n1 n2 -- quotient ). Divides.
.proc Divide
    .word ListCode
    .word DivideWithRemainder, Swap, Drop, Exit
.endproc

    Header "MOD", Divide

;; `MOD` ( n1 n2 -- remainder ). The remainder of a division, with the sign of n1.
.proc Modulo
    .word ListCode
    .word DivideWithRemainder, Drop, Exit
.endproc

    Header "*", Modulo

;; `*` ( n1 n2 -- product ). Multiplies.
.proc Multiply
    .word ListCode
    .word UnsignedMultiply, Drop, Exit
.endproc

    Header "*/", Multiply

;; `*/` ( n1 n2 n3 -- quotient ). Divides n1 * n2, which has two cells here, by n3.
.proc Scale
    .word ListCode
    .word ScaleWithRemainder, Swap, Drop, Exit
.endproc

    Header "U/MOD", Scale

;; `U/MOD` ( double n -- remainder quotient ). Divides without signs.
.proc UnsignedDivide
    .word ListCode
    .word DivideDouble, Drop, Exit
.endproc

;; ( n1 n2 -- n ). Negates n1 if n2 is negative.
.proc ApplySign
    .word ListCode
    .word ZeroLess
    Jump IfJump, Done
    .word Negate
    Done:
    .word Exit
.endproc

    Header "NEGATE", UnsignedDivide

;; `NEGATE` ( n -- -n ). Changes a number's sign.
.proc Negate
    .word Code
    Code:
    LD BC,2                             ; one cell
    JR DoubleNegate::Negate
.endproc

    Header "DNEGATE", Negate

;; `DNEGATE` ( double -- -double ). Changes the sign of a double.
.proc DoubleNegate
    .word Code
    Code:
    LD BC,4                             ; two cells
    Negate:
    LD HL,[StackEnd]
    AND A
    SBC HL,BC
    NextByte:
    LD A,B                              ; 0, with carry as it is
    SBC A,[HL]
    LD [HL],A
    INC HL
    DEC C
    JR NZ,NextByte
    JP [IY]
.endproc

    Header "+", DoubleNegate

;; `+` ( n1 n2 -- sum ). Adds.
.proc Add
    .word Code
    Code:
    RST $18
    PUSH DE
    RST $18
    POP HL
    ADD HL,DE
    EX DE,HL
    RST $10
    JP [IY]
.endproc

    Header "-", Add

;; `-` ( n1 n2 -- difference ). Subtracts.
.proc Subtract
    .word ListCode
    .word Negate, Add, Exit
.endproc

    Header "D+", Subtract

;; `D+` ( double1 double2 -- sum ). Adds doubles.
.proc DoubleAdd
    .word Code
    Code:
    RST $18
    PUSH DE
    CALL PopToBC                        ; the second's low cell
    RST $18                             ; the first's high cell
    PUSH DE
    RST $18                             ; its low cell
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    RST $10
    POP BC                              ; the first's high cell
    POP HL                              ; the second's
    ADC HL,BC
    EX DE,HL
    RST $10
    JP [IY]
.endproc

    Header "1+", DoubleAdd

;; `1+` ( n -- n+1 ). Adds 1.
.proc AddOne
    .word Code
    Code:
    RST $18
    JR AddTwo::Increment
.endproc

    Header "2+", AddOne

;; `2+` ( n -- n+2 ). Adds 2.
.proc AddTwo
    .word Code
    Code:
    RST $18
    INC DE
    Increment:
    INC DE
    JR SubtractTwo::Push
.endproc

    Header "1-", AddTwo

;; `1-` ( n -- n-1 ). Subtracts 1.
.proc SubtractOne
    .word Code
    Code:
    RST $18
    JR SubtractTwo::Decrement
.endproc

    Header "2-", SubtractOne

;; `2-` ( n -- n-2 ). Subtracts 2.
.proc SubtractTwo
    .word Code
    Code:
    RST $18
    DEC DE
    Decrement:
    DEC DE
    Push:
    RST $10
    JP [IY]
.endproc

    Header "OR", SubtractTwo

;; `OR` ( n1 n2 -- n ). Combines the bits by OR.
.proc BitwiseOr
    .word Code
    Code:
    RST $18
    CALL PopToBC
    LD A,E
    OR C
    LD E,A
    LD A,D
    OR B
    LD D,A
    RST $10
    JP [IY]
.endproc

    Header "AND", BitwiseOr

;; `AND` ( n1 n2 -- n ). Combines the bits by AND.
.proc BitwiseAnd
    .word Code
    Code:
    RST $18
    CALL PopToBC
    LD A,E
    AND C
    LD E,A
    LD A,D
    AND B
    LD D,A
    RST $10
    JP [IY]
.endproc

    Header "XOR", BitwiseAnd

;; `XOR` ( n1 n2 -- n ). Combines the bits by exclusive OR.
.proc BitwiseXor
    .word Code
    Code:
    RST $18
    CALL PopToBC
    LD A,E
    XOR C
    LD E,A
    LD A,D
    XOR B
    LD D,A
    RST $10
    JP [IY]
.endproc

    Header "MAX", BitwiseXor

;; `MAX` ( n1 n2 -- n ). The larger number.
.proc Maximum
    .word ListCode
    .word Over, Over, Less
    Jump ElseJump, Minimum::Choose      ; the rest is the same
.endproc

    Header "MIN", Maximum

;; `MIN` ( n1 n2 -- n ). The smaller number.
.proc Minimum
    .word ListCode
    .word Over, Over, Greater
    Choose:
    Jump IfJump, DropTop
    .word Swap
    DropTop:
    .word Drop, Exit
.endproc

    Header "DECIMAL", Minimum

;; `DECIMAL` ( -- ). Sets the number base to ten.
.proc Decimal
    .word Code
    Code:
    LD [IX+NumberBase-SystemVariables],10
    JP [IY]
.endproc
