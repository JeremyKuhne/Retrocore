; retrocore: style=strict

;; The restarts of the ROMs without 48 BASIC in them. Most do what those of 48 BASIC do, by calling them. `RST $28` is
;; the way to every other routine there; the macro <CallBasic> has it with the routine's address.

;; Prints a character, as in 48 BASIC.
;; In: A = the character
.proc Restart10
    CallBasic Basic48::Restart10
    RET
    .res 4,0                            ; not used
.endproc

;; Gets the character at <TextPointer>, past spaces.
;; Out: A = the character; HL = its address
.proc Restart18
    CallBasic Basic48::Restart18
    RET
    .res 4,0                            ; not used
.endproc

;; Gets the next character, past spaces.
;; Out: A = the character; HL = its address
.proc Restart20
    CallBasic Basic48::Restart20
    RET
    .res 4,0                            ; not used
.endproc

;; Calls a routine of the ROM with 48 BASIC in it. The routine's address follows the restart, as <CallBasic> writes it.
;; In: AF, BC, DE, HL = what the routine takes
;; Out: AF, BC, DE, HL = what it gives
.proc Restart28
    EX [SP],HL
    PUSH AF                             ; the stack has the caller's HL below it
    LD A,[HL]
    INC HL
    INC HL
    LD [ReturnAddress],HL               ; where to go on
    DEC HL
    LD H,[HL]
    LD L,A
    POP AF
    JP CallBasicRoutine
    .byte 0                             ; not used
.endproc
