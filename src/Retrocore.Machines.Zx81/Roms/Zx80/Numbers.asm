; retrocore: style=strict

;; Reading and printing numbers, which are from -32768 to 32767.

;; Reads the digits of a number.
;; In: HL = <TextPointer>, the first character
;; Out: HL' = Value = the number, 0 if there are no digits; carry = set if it is above 32767; <TextPointer> = after it
.proc ReadNumber
    LD A,[HL]
    EXX
    LD HL,0
    LD B,H                              ; BC, for a digit
    Next:
    SUB '0'
    JR C,Done
    CP 10
    JR NC,Done
    LD C,A
    LD A,13                             ; so that a number above 32767 stays above it, though its value is lost
    CP H
    JR NC,Add
    LD H,A

    ; HL = 10*HL + the digit
    Add:
    LD D,H
    LD E,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    ADD HL,HL
    ADD HL,BC
    EXX
    RST $18
    EXX
    JR Next
    Done:
    LD A,H
    LD [Value],HL
    EXX
    RLA                                 ; carry = bit 15
    RET
.endproc

;; Prints a number, with nothing before it but a minus.
;; In: BC = the number
;; Out: carry = set if there was room
;; Keeps: DE, HL
.proc PrintNumber
    PUSH DE
    PUSH HL
    LD H,B
    LD L,C
    BIT 7,B
    JR Z,Positive
    LD A,'-'
    CALL PrintCharacter
    JR NC,PrintLineNumber::Done
    LD HL,1
    SBC HL,BC                           ; HL = -BC, as carry is set
    Positive:
    LD E,$FF                            ; nothing for the zeros before it
    LD BC,-10000 & $FFFF
    CALL PrintPlace
    JR PrintLineNumber::Thousands
.endproc

;; Prints a line's number, with spaces before it, up to four characters.
;; In: HL = the line
;; Out: HL = the address of its number's low byte; carry = set if there was room
;; Keeps: DE
.proc PrintLineNumber
    PUSH DE
    LD D,[HL]
    INC HL
    LD E,[HL]
    PUSH HL
    EX DE,HL
    LD E,' '
    SCF
    Thousands:
    LD BC,-1000 & $FFFF
    CALL C,PrintPlace
    LD BC,-100 & $FFFF
    CALL C,PrintPlace
    LD C,<-10
    CALL C,PrintPlace
    LD A,L
    CALL C,PrintPlace::PrintDigit
    Done:
    POP HL
    POP DE
    RET
.endproc
