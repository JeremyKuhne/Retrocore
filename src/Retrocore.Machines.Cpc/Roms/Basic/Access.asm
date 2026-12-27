; retrocore: style=strict

;; PEEK, POKE, INP, OUT and WAIT, and CALL and the commands after `|`.

.scope Access continued

;; PEEK: gives a byte of the memory, the RAM where a ROM is.
;; Keeps: C, DE, IY
.proc Peek
    CALL Values::GetAddress
    RST $20
    JP Values::SetByte
.endproc

;; POKE: changes a byte of the memory.
.proc PokeStatement
    CALL Arguments::GetAddress
    PUSH DE
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
    CALL Arguments::GetByte
.else
    CALL GetSecondByte
.endif
    POP DE
    LD [DE],A
    RET
.endproc

;; INP: reads a port.
;; Keeps: DE, IY
.proc Inp
    CALL Values::GetInteger
    LD B,H
    LD C,L
    IN A,[C]
    JP Values::SetByte
.endproc

;; `OUT`: writes to a port.
.proc OutStatement
    CALL GetPortAndByte
    OUT [C],A
    RET
.endproc

;; WAIT: waits until one of some bits of a port is 1, or 0 for the bits of the third number.
.proc WaitStatement
    CALL GetPortAndByte
    LD D,A
.if MODEL = 464
    LD E,0
    JR Z,Again
    CALL Statements::Expect
    .byte ','
    CALL Arguments::GetByte
.else
    LD A,0
    CALL NZ,GetSecondByte
.endif
    LD E,A
    Again:
    IN A,[C]
    XOR E
    AND D
    JR Z,Again
    RET
.endproc

;; Reads a port's address, a comma and a byte.
;; Out: BC = the port; A = the byte
.proc GetPortAndByte
    CALL Arguments::GetAddress
    LD B,D
    LD C,E
    ; Falls into GetSecondByte.
.endproc

;; Reads a comma and a byte.
;; Out: A = the byte
.proc GetSecondByte
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
.endif
    JP Arguments::GetByte
.endproc

;; Runs a command of a ROM or of a program in the RAM.
;; In: HL = the `|` in the program's line
.proc BarCommand
    INC HL                              ; a 0 has to follow it
    LD A,[HL]
    OR A
.if MODEL = 464
    JR NZ,RaiseUnknownCommand
    INC HL
    PUSH HL
    CALL Kernel::FindCommand
.else
    INC HL
    PUSH HL
    CALL Z,Kernel::FindCommand
.endif
    EX DE,HL                            ; the command's address, and C = its ROM
    POP HL
    JR NC,RaiseUnknownCommand
    SkipName:
    LD A,[HL]
    INC HL
    RLA
    JR NC,SkipName
    JR CallFar
    RaiseUnknownCommand:
.if MODEL = 464
    LD E,Error::UNKNOWN_COMMAND
    JP Errors::Raise
.else
    CALL Errors::RaiseInline
    .byte Error::UNKNOWN_COMMAND
.endif
.endproc

;; CALL: calls a program in machine language. It gets A = how many parameters there are, and IX = the last one; each has
;; two bytes, and the first one is the highest.
.proc CallStatement
    CALL Arguments::GetAddress
    LD C,ROM_NONE
    ; Falls into CallFar.
.endproc

;; Calls a program with parameters.
;; In: DE = its address; C = the ROM; HL = the text of the parameters
.proc CallFar
    LD [Address],DE
    LD A,C
    LD [Rom],A
    LD [Stack],SP
    LD B,MOST_PARAMETERS
    Next:
    CALL Statements::SkipComma
    JR NC,HasAll
.if MODEL = 464
    CALL Arguments::GetAddress
.else
    PUSH BC
    CALL Arguments::GetIntegerOrString
    POP BC
.endif
    PUSH DE
    DJNZ Next
    HasAll:
    CALL Statements::ExpectEnd
    LD [Text],HL
    LD A,MOST_PARAMETERS
    SUB B
    LD IX,0
    ADD IX,SP
    RST $18
    .word Address
    LD SP,[Stack]                       ; takes the parameters away
.if MODEL != 464
    CALL Strings::ForgetTemporaries
.endif
    LD HL,[Text]
    RET
.endproc

.endscope
