; retrocore: style=strict

;; Small routines for the others.

;; Divides DE by a power of 2.
;; In: DE = the number, A = the power
;; Out: DE = the result, A = 0
;; Keeps: BC, HL, IX
.proc ShiftRight
    OR A
    RET Z
    Shift:
    SRL D
    RR E
    DEC A
    JR NZ,Shift
    RET
.endproc

;; Multiplies DE by a power of 2.
;; In: DE = the number, A = the power
;; Out: DE = the result, A = 0
;; Keeps: BC, HL, IX
.proc ShiftLeft
    OR A
    RET Z
    EX DE,HL
    Shift:
    ADD HL,HL
    DEC A
    JR NZ,Shift
    EX DE,HL
    RET
.endproc

;; Calls the routine at HL, as a CALL of this one.
;; In: HL = the routine
.proc CallRoutine
    JP [HL]
.endproc

;; Makes a letter a capital.
;; In: A = a character
;; Out: A = the capital, or the character
;; Keeps: BC, DE, HL, IX
.proc MakeCapital
    CP 'a'
    RET C
    CP 'z'+1
    RET NC
    ADD A,('A'-'a') & $FF
    RET
    .res 10                             ; not used
.endproc
