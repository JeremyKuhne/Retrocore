; retrocore: style=strict

;; The start of BASIC.

;; The statement NEW: clears the memory up to <MemoryEnd>, and starts BASIC again.
;; Also: NEW (ZX81ROM)
.proc NewStatement
    CALL SetFast
    .if VERSION != VERSION_TS1500
    LD BC,[MemoryEnd]
    DEC BC
    ;; Looks for the end of RAM.
    ;; In: BC = the last address to try
    ;; Also: RAM_CHECK (ZX81ROM)
    TestRam:
    LD H,B
    LD L,C
    LD A,>(ErrorNumber - 1)
    ;; Also: RAM_FILL (ZX81ROM)
    Fill:
    LD [HL],2
    DEC HL
    CP H
    JR NZ,Fill
    ;; Also: RAM_READ (ZX81ROM)
    NextByte:
    AND A
    SBC HL,BC
    ADD HL,BC
    INC HL
    JR NC,SetTop                        ; BC was the last one
    DEC [HL]                            ; 2 becomes 1, where there is RAM
    JR Z,SetTop
    DEC [HL]                            ; and 0
    JR Z,NextByte
    ;; Also: SET_TOP (ZX81ROM)
    SetTop:
    LD [MemoryEnd],HL

    .else
    LD HL,[MemoryEnd]
    ;; Clears the RAM, and starts the ROM at <ExtraRom> if there is one.
    ;; In: HL = the byte after the last one to clear
    ClearRam:
    DEC HL
    LD A,>(ErrorNumber - 1)
    LD B,H
    LD C,L
    Fill:
    LD [HL],0
    DEC HL
    CP H
    JR NZ,Fill
    LD H,B
    LD L,C
    INC HL
    LD [MemoryEnd],HL
    LD HL,ExtraRom
    DEC [HL]                            ; a ROM there starts with 1
    JR NZ,StartBasic
    JP [HL]
    NOP                                 ; not used
    .endif
    ;; Starts BASIC with no program.
    ;; Also: INITIAL_ (ZX81ROM)
    StartBasic:
    LD HL,[MemoryEnd]
    DEC HL
    LD [HL],END_OF_STACK                ; what RETURN finds when there is no GOSUB
    DEC HL
    LD SP,HL
    DEC HL
    DEC HL
    LD [ErrorStack],HL
    LD A,>Font                          ; the picture's characters
    LD I,A
    IM 1
    LD IY,ErrorNumber
    LD [IY+DisplayFlags-ErrorNumber],1<<SLOW_WANTED
    LD HL,ProgramStart                  ; the screen is after the program, here no line
    .if VERSION = VERSION_TS1500
    LD [Unused2],HL
    .endif
    LD [DisplayFile],HL
    LD B,TEXT_LINES+1                   ; each line is empty
    ;; Also: LINE (ZX81ROM)
    NextLine:
    LD [HL],NEWLINE
    INC HL
    DJNZ NextLine
    LD [VariablesStart],HL
    CALL ClearStatement
.endproc
