; retrocore: style=strict

;; `CALL FORMAT`.

;; Formats a disk, with BASIC's free memory for the work.
.proc FormatWithFreeMemory
    OR A
.endproc

;; Asks for a drive and a kind of disk, and formats the disk. Programs call it through <FormatDiskEntry>.
;; In: F = carry for memory of the caller's, HL = its address, BC = its size, or no carry for BASIC's free memory
.proc AskAndFormat
    EI
    JR C,HaveMemory
    LD HL,-256 & $FFFF                  ; leave the stack 256 bytes
    ADD HL,SP
    LD DE,[ArraysEnd]
    XOR A
    SBC HL,DE
    LD C,L
    LD B,H
    EX DE,HL
    JR NC,HaveMemory
    LD C,A                              ; there is none
    LD B,A

    ; Which drives can format? Bit 0 of L is for drive A.
    HaveMemory:
    PUSH HL
    PUSH BC
    LD L,0
    LD BC,8 * 256 + DOS_FORMAT
    NextDrive:
    ADD HL,HL
    PUSH HL
    PUSH BC
    XOR A                               ; 0 to ask for the choices
    CALL FunctionsJump
    POP BC
    POP HL
    JR NZ,NotThis
    INC HL
    NotThis:
    DJNZ NextDrive
    LD A,L
    OR A
    JP Z,Stop
    DEC A
    AND L
    LD A,L
    JR Z,FindBit                        ; only one drive can
    PUSH HL
    LD A,MESSAGE_DRIVE
    CALL ShowMessage
    POP HL
    PUSH HL
    LD A,'A' - 1
    NextLetter:
    INC A
    SRL L
    JR NC,SkipLetter
    CALL ShowCharacter
    PUSH AF
    LD A,','
    CALL NZ,ShowCharacter
    POP AF
    SkipLetter:
    JR NZ,NextLetter
    LD A,MESSAGE_DRIVES_END
    CALL ShowMessage
    POP HL
    AskForDrive:
    CALL ReadKey
    JP Z,Stop
    AND $DF                             ; a capital letter
    LD C,A
    SUB 'A'
    CP 8
    JR NC,AskForDrive
    LD B,A
    INC B
    XOR A
    SCF
    ShiftBit:
    RLA
    DJNZ ShiftBit
    AND L
    JR Z,AskForDrive                    ; it isn't one of the drives
    PUSH AF
    LD A,C
    CALL ShowCharacter
    CALL StartNewLine
    POP AF
    FindBit:
    INC B
    RRCA
    JR NC,FindBit
    LD C,DOS_FORMAT
    PUSH BC
    XOR A
    CALL FunctionsJump
    LD A,L
    OR H
    JR Z,HaveKind                       ; there is only one kind of disk
    LD A,B                              ; the text is in the slot in B
    NextCharacter:
    PUSH AF
    CALL Bios::ReadSlot
    OR A
    JR Z,AskForKind
    CALL ShowCharacter
    POP AF
    INC HL
    JR NextCharacter
    AskForKind:
    POP AF
    LD A,'?'
    CALL ShowCharacter
    LD A,' '
    CALL ShowCharacter
    ReadKind:
    CALL ReadKey
    JR Z,StopWithDrive
    SUB '1'
    CP 9
    JR NC,ReadKind
    ADD A,'1'
    CALL ShowCharacter
    CALL StartNewLine
    SUB '1'
    HaveKind:
    INC A
    PUSH AF
    LD A,MESSAGE_FORMAT_READY
    CALL ShowMessage
    CALL ReadKey
    JR Z,StopWithKind
    CALL StartNewLine
    POP AF
    POP BC
    POP DE                              ; the size of the memory
    POP HL                              ; the memory
    CALL FunctionsJump
    JR Z,Formatted
    LD B,A
    LD DE,[SectorBuffer]
    LD C,DOS_EXPLAIN
    CALL FunctionsJump
    JP ShowText
    Formatted:
    LD A,MESSAGE_FORMATTED
    JR Show
    StopWithKind:
    POP AF
    StopWithDrive:
    POP AF
    Stop:
    POP AF
    POP AF
    CALL StartNewLine
    LD A,MESSAGE_ABORTED
    Show:
    CALL ShowMessage
    JP StartNewLine
.endproc
