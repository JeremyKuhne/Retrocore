; retrocore: style=strict

;; Routines that print a byte, or 10 of them, in hexadecimal, on the screen. Nothing calls them.

;; Prints a byte as two digits.
;; In: A = the byte
.proc PrintByte
    PUSH AF
    RRA
    RRA
    RRA
    RRA
    CALL PrintNibble
    POP AF
.endproc

;; Prints a digit.
;; In: A = its value in bits 0 to 3
.proc PrintNibble
    AND $0F
    CP 10
    JR C,IsDigit
    ADD A,'A'-'9'-1
    IsDigit:
    ADD A,'0'
    CALL PrintOnScreen
    RET
.endproc

;; Prints a byte as two digits, and a space.
;; In: A = the byte
;; Keeps: A
.proc PrintByteAndSpace
    PUSH AF
    CALL PrintByte
    LD A,' '
    CALL PrintOnScreen
    POP AF
    RET
.endproc

;; Prints a character on the upper screen, whatever the current channel is.
;; In: A = the character
;; Keeps: AF, BC, DE, HL
.proc PrintOnScreen
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    EXX
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD HL,[CurrentChannel]
    PUSH HL
    PUSH AF
    LD A,SCREEN_STREAM
    CallMain MainRom::OpenChannel
    POP AF
    CallMain MainRom::Restart10
    POP HL
    LD [CurrentChannel],HL
    POP AF
    POP BC
    POP DE
    POP HL
    EXX
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Prints 10 bytes, and goes to the next line.
;; In: HL = the bytes
;; Keeps: AF, BC, HL
.proc PrintTenBytes
    PUSH HL
    PUSH BC
    PUSH AF
    LD B,10
    Next:
    LD A,[HL]
    CALL PrintByteAndSpace
    INC HL
    DJNZ Next
    LD A,Control::ENTER
    CALL PrintOnScreen
    POP AF
    POP BC
    POP HL
    RET
.endproc
