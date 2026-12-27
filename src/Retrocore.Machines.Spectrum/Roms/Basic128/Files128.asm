; retrocore: style=strict

;; SAVE, LOAD, VERIFY and MERGE. A `!` after the word is for the RAM disk; without it the other ROM's tape routines do
;; the work, once the operands are read here.

;; SAVE: notes the statement in <MachineFlags>, and goes on.
.proc SaveFlagged
    LD HL,MachineFlags
    SET IS_SAVE,[HL]
    JR MergeFlagged::TestDisk
.endproc

;; LOAD.
.proc LoadFlagged
    LD HL,MachineFlags
    SET IS_LOAD,[HL]
    JR MergeFlagged::TestDisk
.endproc

;; VERIFY.
.proc VerifyFlagged
    LD HL,MachineFlags
    SET IS_VERIFY,[HL]
    JR MergeFlagged::TestDisk
.endproc

;; MERGE.
.proc MergeFlagged
    LD HL,MachineFlags
    SET IS_MERGE,[HL]
    TestDisk:
    LD HL,MachineFlags
    RES ON_RAM_DISK,[HL]
    RST $18
    CP '!'
    JP NZ,FileStatement
    LD HL,MachineFlags
    SET ON_RAM_DISK,[HL]
    RST $20
    JP FileStatement
.endproc

;; Reports the error Nonsense in BASIC.
.proc FileNonsense
    CALL RaiseError
    .byte ErrorCode::NONSENSE
.endproc

;; Does a statement with the RAM disk.
;; In: HL = where the data is, or is to go; IX = the header, as a <TapeHeader>
;; Errors: CODE error, File already exists, File does not exist, MERGE error, Out of memory, Wrong file type
.proc DoDiskStatement
    LD [FileStart],HL
    LD A,[IX+TapeHeader::TYPE]
    LD [FileType],A
    LD L,[IX+TapeHeader::LENGTH]
    LD H,[IX+TapeHeader::LENGTH+1]
    LD [FileLength],HL
    LD L,[IX+TapeHeader::START]
    LD H,[IX+TapeHeader::START+1]
    LD [FileLine],HL
    LD L,[IX+TapeHeader::PROGRAM_LENGTH]
    LD H,[IX+TapeHeader::PROGRAM_LENGTH+1]
    LD [FileProgramLength],HL
    OR A
    JR Z,TypeDone                       ; TapeType::PROGRAM
    CP TapeType::BYTES
    JR Z,TypeDone
    LD A,[IX+TapeHeader::START+1]       ; an array: its name
    LD [FileProgramLength],A
    TypeDone:
    PUSH IX
    POP HL
    INC HL
    LD DE,FileName
    LD BC,TAPE_NAME_LENGTH
    LDIR
    LD HL,MachineFlags
    BIT IS_SAVE,[HL]
    JP NZ,SaveToDisk
    LD HL,FileType
    LD DE,WantedType
    LD BC,.sizeof(FileHeader)-.sizeof(FileHeader::LINE)
    LDIR
    CALL OpenDiskFile                   ; reads the file's own header
    LD A,[WantedType]
    LD B,A
    LD A,[FileType]
    CP B
    JR NZ,WrongType
    CP TapeType::BYTES
    JR Z,Bytes
    JR C,ProgramOrArray
    WrongType:
    CALL RaiseError
    .byte EditorError::WRONG_FILE_TYPE
    ProgramOrArray:
    LD A,[MachineFlags]
    BIT IS_MERGE,A
    JR NZ,MergeDiskProgram
    BIT IS_VERIFY,A
    JP Z,LoadDiskProgramOrArray

    ; The bytes go into the same place. VERIFY doesn't compare anything: it loads the file again.
    Bytes:
    LD A,[MachineFlags]
    BIT IS_MERGE,A
    JR Z,NotMerge
    CALL RaiseError
    .byte EditorError::MERGE
    NotMerge:
    LD HL,[WantedLength]
    LD DE,[FileLength]
    LD A,H
    OR L
    JR Z,LengthDone                     ; any length
    SBC HL,DE
    JR NC,LengthDone
    CALL RaiseError                     ; the file is longer
    .byte EditorError::CODE_ERROR
    LengthDone:
    LD HL,[WantedStart]
    LD A,H
    OR L
    JR NZ,HaveAddress                   ; an address was given
    LD HL,[FileStart]
    HaveAddress:
    LD A,[FileType]
    AND A
    JR NZ,Read
    LD HL,[ProgramStart]                ; a program, for VERIFY
    Read:
    CALL ReadDiskData
    RET
.endproc

;; MERGE: reads the program into the workspace, and puts its lines and variables among those in memory.
.proc MergeDiskProgram
    LD BC,[FileLength]
    PUSH BC
    INC BC
    CallBasic Basic48::Restart30        ; DE = the room
    LD [HL],VARIABLES_END               ; an end for the variables
    EX DE,HL
    POP DE
    PUSH HL
    CALL ReadDiskData
    POP HL
    CallBasic Basic48::MergeProgramMerge
    RET
.endproc

;; LOAD with a program or an array. The old one is taken out first, if there is room for the new one.
.proc LoadDiskProgramOrArray
    LD DE,[FileLength]
    LD HL,[WantedStart]                 ; an array's data in memory, or 0 if there isn't one
    PUSH HL
    LD A,H
    OR L
    JR NZ,OldLength
    INC DE                              ; the array's name and length
    INC DE
    INC DE
    EX DE,HL
    JR TestRoom
    OldLength:
    LD HL,[WantedLength]
    EX DE,HL
    SCF
    SBC HL,DE                           ; one less than what the new one needs more
    JR C,Fits
    TestRoom:
    LD DE,5
    ADD HL,DE
    LD B,H
    LD C,L
    CallBasic Basic48::TestRoom
    Fits:
    POP HL
    LD A,[FileType]
    AND A
    JR Z,LoadDiskProgram                ; TapeType::PROGRAM
    LD A,H
    OR L
    JR Z,AddArray                       ; there is no array with this name

    ; The old array goes: its data, its length, and its name.
    DEC HL
    LD B,[HL]
    DEC HL
    LD C,[HL]
    DEC HL
    INC BC
    INC BC
    INC BC
    CallBasic Basic48::Reclaim
    AddArray:
    LD HL,[EditLine]
    DEC HL
    LD BC,[FileLength]
    PUSH BC
    INC BC
    INC BC
    INC BC
    LD A,[WantedProgramLength]          ; its name
    PUSH AF
    CallBasic Basic48::MakeRoom
    INC HL
    POP AF
    LD [HL],A
    POP DE
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    ReadData:
    CALL ReadDiskData
    RET
.endproc

;; Loads a program and its variables, in the place of the old ones.
.proc LoadDiskProgram
    LD HL,MachineFlags
    RES STARTS_ITSELF,[HL]
    LD DE,[ProgramStart]
    LD HL,[EditLine]
    DEC HL
    CallBasic Basic48::ReclaimUpTo
    LD BC,[FileLength]
    LD HL,[ProgramStart]
    CallBasic Basic48::MakeRoom
    INC HL
    LD BC,[FileProgramLength]
    ADD HL,BC
    LD [VariablesStart],HL
    LD A,[FileLine+1]
    LD H,A
    AND $C0
    JR NZ,SetPointers                   ; it was saved without LINE
    LD A,[FileLine]
    LD L,A
    LD [NewLineNumber],HL
    LD [IY+NewStatement-ErrorNumber],0
    LD HL,MachineFlags
    SET STARTS_ITSELF,[HL]
    SetPointers:
    LD HL,[ProgramStart]
    LD DE,[FileLength]
    DEC HL
    LD [DataPointer],HL                 ; the byte before the program
    INC HL
    JR LoadDiskProgramOrArray::ReadData
.endproc

;; Reads the file's data, after its header.
;; In: DE = how many bytes; HL = where they go; IX = the file's entry, from <OpenDiskFile>
.proc ReadDiskData
    LD A,D
    OR E
    RET Z
    CALL ReadAndCloseFile
    RET
.endproc

;; Reads a string.
;; Out: with <RUNNING>, zero = clear, DE = the string, BC = its length
.proc GetStringOperand
    CallBasic Basic48::GetString
    BIT RUNNING,[IY+Flags-ErrorNumber]
    RET Z
    PUSH AF
    CallBasic Basic48::PopFive
    POP AF
    RET
.endproc

;; Reads a file's name, and puts it in <FileName>, for ERASE.
;; Errors: Invalid name
.proc GetFileName
    RST $20                             ; past the `!`
    CALL GetStringOperand
    RET Z
    PUSH AF
    LD A,C
    OR B
    JR Z,Invalid
    LD HL,TAPE_NAME_LENGTH
    SBC HL,BC
    JR C,Invalid
    PUSH DE
    PUSH BC
    LD HL,FileName
    LD B,TAPE_NAME_LENGTH
    LD A,' '
    Pad:
    LD [HL],A
    INC HL
    DJNZ Pad
    POP BC
    POP HL
    LD DE,FileName
    LDIR
    POP AF
    RET
    Invalid:
    CALL RaiseError
    .byte EditorError::INVALID_NAME
.endproc

;; Reads the operands of SAVE, LOAD, VERIFY and MERGE, as the other ROM does it, and makes the header.
;; In: MachineFlags = the statement, and whether it is for the RAM disk; SyntaxPointer = the statement as a number:
;; <SAVE_STATEMENT>, <LOAD_STATEMENT>, <VERIFY_STATEMENT> or <MERGE_STATEMENT>
;; Errors: Invalid file name, Nonsense in BASIC, Variable not found
.proc FileStatement
    CallBasic Basic48::GetString
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR Z,NameDone
    LD BC,.sizeof(TapeHeader)
    LD A,[SyntaxPointer]
    AND A
    JR Z,MakeHeader                     ; SAVE_STATEMENT
    LD C,2*.sizeof(TapeHeader)          ; and one for what the tape has
    MakeHeader:
    CallBasic Basic48::Restart30
    PUSH DE
    POP IX
    LD B,TAPE_NAME_LENGTH+1
    LD A,' '
    ClearName:
    LD [DE],A
    INC DE
    DJNZ ClearName
    LD [IX+TapeHeader::NAME],$FF        ; no name yet: any will do
    CallBasic Basic48::PopFive
    LD HL,-TAPE_NAME_LENGTH & $FFFF
    DEC BC
    ADD HL,BC
    INC BC
    JR NC,CopyName                      ; it has ten characters or fewer
    LD A,[SyntaxPointer]
    AND A                               ; SAVE_STATEMENT
    JR NZ,NoError
    CALL RaiseError
    .byte ErrorCode::INVALID_FILE_NAME
    NoError:
    LD A,B
    OR C
    JR Z,NameDone                       ; any name
    LD BC,TAPE_NAME_LENGTH
    CopyName:
    PUSH IX
    POP HL
    INC HL
    EX DE,HL
    LDIR
    NameDone:
    RST $18
    CP Token::DATA
    JR NZ,TryScreen
    LD A,[SyntaxPointer]
    CP MERGE_STATEMENT
    JP Z,FileNonsense
    RST $20
    CallBasic Basic48::LookUpVariable
    JR NC,ArrayFound
    LD HL,0                         ; no old array
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR Z,NoVariable
    SET 7,C                             ; the name of an array that there isn't
    NoVariable:
    LD A,[SyntaxPointer]
    DEC A                               ; LOAD_STATEMENT
    JR Z,StoreArray
    CALL RaiseError
    .byte ErrorCode::NO_VARIABLE
    ArrayFound:
    JP NZ,FileNonsense                  ; it isn't an array
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR Z,EndArray
    LD C,[HL]
    INC HL
    LD A,[HL]
    LD [IX+TapeHeader::LENGTH],A
    INC HL
    LD A,[HL]
    LD [IX+TapeHeader::LENGTH+1],A
    INC HL                              ; HL = the array's data
    StoreArray:
    LD [IX+TapeHeader::START+1],C
    LD A,TapeType::NUMBERS
    BIT 6,C                             ; bit 6 is set for characters
    JR Z,StoreType
    INC A
    StoreType:
    LD [IX+TapeHeader::TYPE],A
    EndArray:
    EX DE,HL
    RST $20
    CP ')'
    JR NZ,ArrayFound
    RST $20
    CALL EndOfStatement
    EX DE,HL
    JP HeaderMade

    ; SCREEN$: the screen.
    TryScreen:
    CP Token::SCREEN_STRING
    JR NZ,TryCode
    LD A,[SyntaxPointer]
    CP MERGE_STATEMENT
    JP Z,FileNonsense
    RST $20
    CALL EndOfStatement
    LD [IX+TapeHeader::LENGTH],<SCREEN_SIZE
    LD [IX+TapeHeader::LENGTH+1],>SCREEN_SIZE
    LD HL,Screen
    LD [IX+TapeHeader::START],L
    LD [IX+TapeHeader::START+1],H
    JR BytesType

    ; CODE: bytes from any address.
    TryCode:
    CP Token::CODE
    JR NZ,TryLine
    LD A,[SyntaxPointer]
    CP MERGE_STATEMENT
    JP Z,FileNonsense
    RST $20
    CallBasic Basic48::TestPrintEndOrStatementEnd
    JR NZ,GetStart                      ; an address follows
    LD A,[SyntaxPointer]
    AND A
    JP Z,FileNonsense                   ; to SAVE both are needed
    CallBasic Basic48::GetNumberOrZeroZero ; an address of 0
    JR NoLength
    GetStart:
    CallBasic Basic48::GetNumber
    RST $18
    CP ','
    JR Z,GetLength
    LD A,[SyntaxPointer]
    AND A
    JP Z,FileNonsense
    NoLength:
    CallBasic Basic48::GetNumberOrZeroZero
    JR StoreCode
    GetLength:
    RST $20
    CallBasic Basic48::GetNumber
    StoreCode:
    CALL EndOfStatement
    CallBasic Basic48::GetWord          ; the length
    LD [IX+TapeHeader::LENGTH],C
    LD [IX+TapeHeader::LENGTH+1],B
    CallBasic Basic48::GetWord          ; the address
    LD [IX+TapeHeader::START],C
    LD [IX+TapeHeader::START+1],B
    LD H,B
    LD L,C
    BytesType:
    LD [IX+TapeHeader::TYPE],TapeType::BYTES
    JR HeaderMade

    ; Nothing, or LINE: the program and its variables.
    TryLine:
    CP Token::LINE
    JR Z,GetLine
    CALL EndOfStatement
    LD [IX+TapeHeader::START+1],NO_LINE
    JR StoreProgram
    GetLine:
    LD A,[SyntaxPointer]
    AND A
    JP NZ,FileNonsense                  ; only to SAVE
    RST $20
    CallBasic Basic48::GetNumber
    CALL EndOfStatement
    CallBasic Basic48::GetWord
    LD [IX+TapeHeader::START],C
    LD [IX+TapeHeader::START+1],B
    StoreProgram:
    LD [IX+TapeHeader::TYPE],TapeType::PROGRAM
    LD HL,[EditLine]
    FromHl:
    LD DE,[ProgramStart]
    SCF                                 ; without the byte at the end of the variables
    SBC HL,DE
    LD [IX+TapeHeader::LENGTH],L
    LD [IX+TapeHeader::LENGTH+1],H
    LD HL,[VariablesStart]
    SBC HL,DE
    LD [IX+TapeHeader::PROGRAM_LENGTH],L
    LD [IX+TapeHeader::PROGRAM_LENGTH+1],H
    EX DE,HL                            ; HL = the program

    ; The header is made; HL is where the data is, or is to go.
    HeaderMade:
    LD A,[MachineFlags]
    BIT ON_RAM_DISK,A
    JP NZ,DoDiskStatement
    LD A,[SyntaxPointer]
    AND A
    JR NZ,FromTape
    CallBasic Basic48::SaveFile
    RET
    FromTape:
    CallBasic Basic48::TapeStatementFromTape
    RET
.endproc
