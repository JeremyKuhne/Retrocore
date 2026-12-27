; retrocore: style=strict

;; Disk BASIC's statements for `CALL`, and what its hooks share ($6576-$66A3).
;;
;; Disk BASIC is MSX BASIC with the routines that its hooks lead to. A hook's routine starts with BASIC's stack below
;; the frames of the call between slots. <SkipBasic> makes that call return to the caller of BASIC's routine, so that
;; its own code, an error for the most part, doesn't run.

;; Runs a statement of `CALL`, called through <DiskHeader>: `SYSTEM`, `FORMAT`, or one of the driver's own.
;; In: StatementName = the name, HL = the text after it
;; Out: carry = set for any other name, HL = the text after the statement
.proc HandleStatement
    .if DRIVER = DRIVER_FSA1WX
    EI
    .endif
    LD A,[HookFileBlock]
    CP $C9
    SCF                                 ; Disk BASIC doesn't run
    RET Z

    ; Only the first interface knows the statements.
    PUSH HL
    CALL GetPageSlot
    LD HL,DiskRomSlot
    CP [HL]
    JR NZ,NotOurs
    LD HL,StatementTable
    NextName:
    LD DE,StatementName
    NextCharacter:
    LD A,[DE]
    CP [HL]
    .if DRIVER = DRIVER_FSA1WX
    JR NZ,SkipName
    INC DE
    INC HL
    .else
    INC DE
    INC HL
    JR NZ,CheckEnd
    .endif
    AND A
    JR NZ,NextCharacter
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX [SP],HL
    CALL GetCharacter
    SCF
    CCF
    RET
    SkipName:
    .if DRIVER = DRIVER_FSA1WX
    LD A,[HL]
    AND A
    INC HL
    JR NZ,SkipName
    .else
    INC HL
    LD A,[HL]
    CheckEnd:
    AND A
    JR NZ,SkipName
    INC HL
    .endif
    INC HL
    INC HL
    LD A,[HL]
    AND A
    JR NZ,NextName
    NotOurs:
    POP HL
    JP DriverStatement
.endproc

;; The names of the statements and their routines, and then 0.
StatementTable:
    .byte "SYSTEM", 0
    .word SystemStatement
    .byte "FORMAT", 0
    .word FormatStatement
    .byte 0

;; `CALL SYSTEM`: goes back to MSX-DOS.
;; Errors: Illegal function call if it can't run
.proc SystemStatement
    RET NZ
    LD A,[DosPresent]
    AND A
    JP Z,IllegalFunctionCallError
    LD IX,Basic::CloseAllFiles
    CALL CallBasicIx
    CALL Bios::TextScreen
    CALL Bios::HideFunctionKeys
    JP StartSystem::StartDos
.endproc

;; `CALL FORMAT`: formats a disk.
.proc FormatStatement
    PUSH HL
    CALL Z,FormatForBasic::FormatDisk
    POP HL
    AND A
    RET
.endproc

;; Gives the number of a drive from a file's name.
;; In: D = 0 for the current drive, or the drive from 1
;; Out: A = the drive from 0
.proc GetDrive
    LD A,D
    ;; Does so for the drive in A.
    FromA:
    DEC A
    RET P
    LD A,[CurrentDrive]
    RET
.endproc

;; Checks if one of BASIC's files has a name and drive.
;; In: FileName = the name, in which a question mark matches all, D = the drive
;; Out: zero = set if a file has them
;; Keeps: BC, DE, HL
.proc IsFileOpen
    PUSH HL
    PUSH DE
    PUSH BC
    CALL GetDrive
    LD C,A
    LD HL,[FileTable]
    LD A,[LastFile]
    NextFile:
    PUSH AF
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    EX DE,HL
    LD A,[HL]
    AND A
    JR Z,Different
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    CP DRIVE_LIMIT
    JR NC,Different
    DEC HL
    DEC HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    LD A,[DE]
    CALL GetDrive::FromA
    CP C
    JR NZ,Different
    INC DE
    EX DE,HL
    LD DE,FileName
    LD B,$0B
    NextCharacter:
    LD A,[DE]
    CP '?'
    JR Z,SameCharacter
    CP [HL]
    JR NZ,Different
    SameCharacter:
    INC DE
    INC HL
    DJNZ NextCharacter
    POP HL
    POP HL
    JR TakeBasicStack::PopRegisters
    Different:
    POP HL
    POP AF
    DEC A
    JP P,NextFile
    JR TakeBasicStack::PopRegisters
.endproc

;; Looks for a file on a disk.
;; In: FileName = the name, D = the drive
;; Out: zero = set if there is none, FoundBlock = the drive and the directory entry
;; Keeps: BC, DE, HL
.proc FindInDirectory
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,D
    LD [StatementBlock],A
    CALL CopyFileName
    CALL FindFirstFile
    JR TakeBasicStack::PopRegisters
.endproc

;; Looks for the first file that <StatementBlock> matches. It gives what <FindInDirectory> gives.
.proc FindFirstFile
    LD HL,FoundBlock
    LD [TransferAddress],HL
    LD DE,StatementBlock
    XOR A
    LD [$F574],A
    CALL SearchFirst
    INC A
    RET
.endproc

;; Copies <FileName> to the <StatementBlock>.
.proc CopyFileName
    LD DE,StatementBlock+ControlBlock::NAME
    ;; Copies it to DE.
    CopyTo:
    LD HL,FileName
    LD BC,$000B
    LDIR
    RET
.endproc

;; Lets a hook's routine take what BASIC's routine has on the stack.
;;
;; It moves the frames of the call between slots, 6 bytes, or 14 when the ROM's slot is expanded, up past those bytes.
;; The call will return to IX in place of BASIC's routine.
;; In: IX = where to return, B in IY = the number of bytes, a high byte
;; Keeps: AF, BC, DE, HL
.proc TakeBasicStack
    EI
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD A,[DiskRomSlot]
    ADD A,A
    LD HL,$10
    JR NC,PutReturn
    LD L,$18
    PutReturn:
    ADD HL,SP
    PUSH IX
    POP BC
    LD [HL],C
    INC HL
    LD [HL],B
    LD HL,$000A
    ADD HL,SP
    EX DE,HL
    JR CheckEnd
    MoveFrames:
    PUSH IY
    POP BC
    NextByte:
    LD C,[HL]
    LD A,[DE]
    LD [HL],A
    LD A,C
    LD [DE],A
    INC HL
    INC DE
    DJNZ NextByte
    CheckEnd:
    LD A,[DiskRomSlot]
    ADD A,A
    LD HL,$12
    JR NC,Compare
    LD L,$1A
    Compare:
    ADD HL,SP
    LD A,E
    SUB L
    LD A,D
    SBC A,H
    JR C,MoveFrames
    PopAll:
    POP AF
    PopRegisters:
    POP BC
    POP DE
    POP HL
    RET
.endproc
