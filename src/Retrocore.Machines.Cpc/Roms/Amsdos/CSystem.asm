; retrocore: style=strict

;; The C library: long numbers, the frame of functions, and calls of CP/M.

.scope CLibrary continued

;; Copies a long number to the one at <Doubles::LongPointer>.
;; In: HL = its address
;; Keeps: BC
.proc LoadLong
    EX DE,HL
    LD HL,[Doubles::LongPointer]
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    LD A,[DE]
    LD [HL],A
    RET
.endproc

;; Copies the long number at <Doubles::LongPointer>.
;; In: HL = where it goes
;; Keeps: BC
.proc StoreLong
    EX DE,HL
    LD HL,[Doubles::LongPointer]
    LD A,[HL]
    LD [DE],A
    INC DE
    INC HL
    LD A,[HL]
    LD [DE],A
    INC DE
    INC HL
    LD A,[HL]
    LD [DE],A
    INC DE
    INC HL
    LD A,[HL]
    LD [DE],A
    RET
.endproc

;; Takes a double off the stack.
;; In: SP = the stack, with the return address and the 8 bytes
;; Out: HL = the return address
;; Keeps: A, BC, DE
.proc DropDouble
    POP HL
    EXX                                 ; HL' has the return address
    LD HL,8
    ADD HL,SP
    LD SP,HL
    EXX
    JP [HL]
.endproc

;; Begins a C function without variables. The rest of the function runs as a routine, and what follows is its end.
;; Out: SP = the stack for the rest of the function: a return address, BC, HL, the caller's return address and the
;;   arguments, from the 8th byte on; zero = for the caller, set if HL is 0
;; Keeps: BC
.proc Enter
    EX [SP],HL                          ; HL = the rest of the function
    PUSH BC
    CALL CallHl
    POP BC
    POP DE                              ; what HL was
    LD A,H
    OR L
    RET
.endproc

;; Starts LOGO: sets the stack under the <BDOS>, and calls the main program.
.proc RunProgram
    LD HL,[BDOS_JUMP+1]
    LD SP,HL
    CALL RunMain
    ; Falls into EndProgram.
.endproc

;; Ends the program with CP/M's function 0.
.proc EndProgram
    LD BC,0
    CALL BDOS
    JP EndProgram
.endproc

;; Calls the <BDOS>, for a result of 16 bits.
;; In: SP = the stack, which after the return address has the function, DE for it
;; Out: HL = the <BDOS>'s result; zero = set for 0
.proc CallBdosForWord
    CALL TakeArguments
    CALL DoBdos
    EX DE,HL
    RET
.endproc

;; Calls the <BDOS>.
;; In: SP = the stack, which after the return address has the function, DE for it
;; Out: HL = the <BDOS>'s result in A; zero = set for 0
.proc CallBdos
    CALL TakeArguments
    ; Falls into DoBdos.
.endproc

;; Calls the <BDOS> for <CallBdos>.
;; In: Arguments = the function and DE
;; Out: HL = A of the <BDOS>; DE = HL of the <BDOS>
.proc DoBdos
    LD HL,[Arguments]
    LD B,H
    LD C,L
    LD HL,[Arguments+2]
    EX DE,HL
    CALL BDOS
    EX DE,HL
    LD L,A
    LD H,0
    RET
.endproc

;; Calls the BIOS, for a result in A.
;; In: SP = the stack, which after the return address has the jump's number, BC and DE for it
;; Out: HL = the BIOS's result in A; zero = set for 0
.proc CallBiosForByte
    CALL TakeArguments
    CALL DoBios
    LD L,A
    LD H,0
    RET
.endproc

;; Calls the BIOS, for a result in HL.
;; In: SP = the stack, which after the return address has the jump's number, BC and DE for it
;; Out: HL = the BIOS's result; zero = set for 0
.proc CallBiosForWord
    CALL TakeArguments
    ; Falls into DoBios.
.endproc

;; Goes to one of the BIOS's jumps.
;; In: Arguments = the jump's number, BC and DE
;; Out: A, F, BC, DE, HL = the BIOS's
.proc DoBios
    LD HL,[Arguments]
    EX DE,HL
    LD HL,[WARM_START_JUMP+1]
    DEC HL
    DEC HL
    DEC HL                              ; the first jump
    ADD HL,DE
    ADD HL,DE
    ADD HL,DE                           ; and 3 times the number
    EX DE,HL
    LD HL,[Arguments+2]
    LD B,H
    LD C,L
    LD HL,[Arguments+4]
    EX DE,HL
    JP [HL]
.endproc

;; Goes to LOGO's main program.
.proc RunMain
    JP LOGO_MAIN
.endproc

    .res 2, $1A                         ; not used

    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]
    LD A,[DE]

.endscope
