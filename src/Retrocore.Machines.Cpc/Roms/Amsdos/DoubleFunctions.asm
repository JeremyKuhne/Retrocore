; retrocore: style=strict

;; The C library's numbers in floating point: from text, and the sine and cosine.

.scope Doubles continued

;; Reads a number from text. A sign, digits with a point and an exponent with a sign are possible.
;; In: SP = the stack, which after the return address has the address of the text
;; Out: First = the number. If the exponent is too large or small, only the digits count, without the sign.
;;   For the exponent -256 the digits are divided by the largest number.
.proc FromText
    PUSH BC
    XOR A
    LD [IsNegative],A
    LD [IsExponentNegative],A
    LD [HasPoint],A
    LD L,A
    LD H,A
    LD [TextExponent],HL
    CALL FromUnsigned
    LD HL,4
    ADD HL,SP
    LD C,[HL]
    INC HL
    LD B,[HL]                           ; BC = the text
    LD A,[BC]
    CP '-'
    JP NZ,TestPlus
    LD [IsNegative],A
    JP NextDigit
    TestPlus:
    CP '+'
    JP NZ,Digit
    NextDigit:
    INC BC
    Digit:
    LD A,[BC]
    CP '0'
    JP C,TestPoint
    CP '9'+1
    JP NC,TestPoint

    ; The number times 10, and the digit.
    PUSH AF
    CALL TimesTen
    CALL Swap
    POP AF
    SUB '0'
    LD L,A
    LD H,0
    CALL FromUnsigned
    CALL Add
    LD A,[HasPoint]
    OR A
    JP Z,NextDigit
    LD HL,[TextExponent]
    DEC HL                              ; a digit after the point
    LD [TextExponent],HL
    JP NextDigit
    TestPoint:
    CP '.'
    JP NZ,TestExponent
    LD HL,HasPoint
    LD A,[HL]
    OR A
    JP NZ,TestExponent                  ; the second point ends the number
    LD [HL],1
    JP NextDigit
    TestExponent:
    LD HL,0
    OR 'a'-'A'
    CP 'e'
    JP NZ,Scale
    INC BC
    LD A,[BC]
    CP '-'
    JP NZ,TestExponentPlus
    LD [IsExponentNegative],A
    JP NextExponentDigit
    TestExponentPlus:
    CP '+'
    JP NZ,ExponentDigit
    NextExponentDigit:
    INC BC
    ExponentDigit:
    LD A,[BC]
    CP '0'
    JP C,EndExponent
    CP '9'+1
    JP NC,EndExponent
    SUB '0'
    ADD HL,HL
    LD D,H
    LD E,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    LD E,A
    LD D,0
    ADD HL,DE
    JP NextExponentDigit
    EndExponent:
    LD A,[IsExponentNegative]
    OR A
    JP Z,AddExponent
    LD A,H
    CPL
    LD H,A
    LD A,L
    CPL
    LD L,A
    INC HL
    AddExponent:
    EX DE,HL
    LD HL,[TextExponent]
    ADD HL,DE
    LD [TextExponent],HL
    Scale:
    LD HL,[TextExponent]
    LD A,H
    OR A
    JP P,Positive
    CP $FF
    JP NZ,Done
    LD A,L
    CPL
    INC A
    LD C,A
    CP 166
    JP NC,Done                          ; less than 1E-165
    CP 150
    JP C,DivideByPower
    CALL LoadSecondNext
    .byte $47, $23, $86, $F2, $6F, $C1, $00, $00 ; 1e+16
    CALL Divide
    LD A,C
    SUB 16
    LD C,A
    DivideByPower:
    CALL Swap
    LD HL,1
    CALL FromUnsigned
    NextPower:
    CALL TimesTen
    DEC C
    JP NZ,NextPower
    CALL Swap
    CALL Divide
    JP SetSign
    Positive:
    JP NZ,Done                          ; more than 255
    LD A,L
    OR A
    JP Z,SetSign
    LD C,A
    NextTimes:
    CALL TimesTen
    DEC C
    JP NZ,NextTimes
    SetSign:
    LD A,[IsNegative]
    OR A
    JP Z,Done
    CALL Negate
    Done:
    POP BC
    RET
.endproc

;; Gives the cosine of an angle.
;; In: SP = the stack, which after the return address has the angle in degrees, a double
;; Out: First = the cosine
.proc Cosine
    CALL CLibrary::Enter

    ; The sine of the angle and 90 degrees. The argument on the stack is changed.
    LD HL,8
    ADD HL,SP
    PUSH HL
    LD HL,$0A                           ; the argument, under what was pushed
    ADD HL,SP
    CALL LoadFirst
    CALL LoadSecondNext
    .byte $41, $5A, $00, $00, $00, $00, $00, $00 ; 90
    CALL Add
    POP HL
    CALL Store
    LD HL,8
    ADD HL,SP
    CALL LoadFirst
    CALL Push
    CALL Sine
    CALL CLibrary::DropDouble
    RET
.endproc

;; Gives the sine of an angle.
;; In: SP = the stack, which after the return address has the angle in degrees, a double
;; Out: First = the sine
.proc Sine
    CALL CLibrary::EnterWithLocals
    .word -8 & $FFFF                    ; a variable for the square of the angle
    LD HL,$10                           ; the argument
    ADD HL,SP
    CALL LoadFirst
    LD HL,Turtle::Zero
    CALL LoadSecond
    CALL IsLower
    JR Z,TestLarge

    ; A negative angle: 180 degrees less the angle has the same sine.
    LD HL,$10
    ADD HL,SP
    PUSH HL
    CALL LoadFirstNext
    .byte $41, $B4, $00, $00, $00, $00, $00, $00 ; 180
    LD HL,$12
    ADD HL,SP
    CALL LoadSecond
    CALL Subtract
    POP HL
    CALL Store
    TestLarge:
    LD HL,$10
    ADD HL,SP
    CALL LoadFirst
    CALL LoadSecondNext
    .byte $44, $3B, $9A, $CA, $00, $00, $00, $00 ; 1000000000
    CALL IsHigher
    JR Z,Reduce
    CALL LoadFirstNext                  ; too large to have a sine that means anything
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; 0
    RET
    Reduce:
    LD HL,$10
    ADD HL,SP
    PUSH HL
    LD HL,$12
    ADD HL,SP
    CALL LoadFirst
    CALL Push
    CALL Turtle::NormalizeAngle         ; from 0 up to 360
    CALL CLibrary::DropDouble
    POP HL
    CALL Store
    LD HL,$10
    ADD HL,SP
    CALL LoadFirst
    CALL LoadSecondNext
    .byte $42, $01, $0E, $00, $00, $00, $00, $00 ; 270
    CALL IsHigher
    JR Z,TestQuarter

    ; Above 270 degrees: 540 less the angle has the same sine.
    LD HL,$10
    ADD HL,SP
    PUSH HL
    CALL LoadFirstNext
    .byte $42, $02, $1C, $00, $00, $00, $00, $00 ; 540
    LD HL,$12
    ADD HL,SP
    CALL LoadSecond
    CALL Subtract
    POP HL
    CALL Store
    TestQuarter:
    LD HL,$10
    ADD HL,SP
    CALL LoadFirst
    CALL LoadSecondNext
    .byte $41, $5A, $00, $00, $00, $00, $00, $00 ; 90
    CALL IsHigher
    JR Z,Calculate

    ; Above 90 degrees: 180 less the angle.
    LD HL,$10
    ADD HL,SP
    PUSH HL
    CALL LoadFirstNext
    .byte $41, $B4, $00, $00, $00, $00, $00, $00 ; 180
    LD HL,$12
    ADD HL,SP
    CALL LoadSecond
    CALL Subtract
    POP HL
    CALL Store

    ; Now it is from -90 to 90 degrees. In radians:
    Calculate:
    LD HL,$10
    ADD HL,SP
    PUSH HL
    LD HL,Turtle::DegreesPerRadian
    CALL LoadFirst
    CALL Swap
    POP HL
    PUSH HL
    CALL LoadFirst
    CALL Divide
    POP HL
    CALL Store
    LD HL,4
    ADD HL,SP
    PUSH HL
    LD HL,$12
    ADD HL,SP
    CALL LoadFirst
    LD HL,$12
    ADD HL,SP
    CALL LoadSecond
    CALL Multiply
    POP HL

    ; The sum of x, and odd powers of x times constants, as one product.
    CALL Store                          ; the square
    LD HL,4
    ADD HL,SP
    CALL LoadFirst
    CALL LoadSecondNext
    .byte $3E, $2E, $2E, $53, $B4, $E4, $CC, $E9 ; 2.7526e-06
    CALL Multiply
    CALL LoadSecondNext
    .byte $BF, $0D, $00, $C0, $2A, $8E, $2F, $3E ; -0.000198409
    CALL Add
    LD HL,4
    ADD HL,SP
    CALL LoadSecond
    CALL Multiply
    CALL LoadSecondNext
    .byte $40, $02, $22, $22, $1A, $42, $5C, $AD ; 0.0083333315
    CALL Add
    LD HL,4
    ADD HL,SP
    CALL LoadSecond
    CALL Multiply
    CALL LoadSecondNext
    .byte $C0, $2A, $AA, $AA, $A9, $85, $76, $AC ; -0.1666666664
    CALL Add
    LD HL,4
    ADD HL,SP
    CALL LoadSecond
    CALL Multiply
    LD HL,Turtle::One
    CALL LoadSecond
    CALL Add                            ; 1
    LD HL,$10
    ADD HL,SP
    CALL LoadSecond
    JP Multiply                         ; times the angle
.endproc

.endscope
