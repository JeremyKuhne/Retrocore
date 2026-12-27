; retrocore: style=strict

;; SAVE, LOAD, VERIFY and MERGE of +3 BASIC, for disks and the tape. The part for the tape is that of 48 BASIC
;; (`Files.asm`), which this ROM has again with changes.
;;
;; <PassedError> has the letter of the file's drive meanwhile, and `T` for the tape. A disk's file is +3DOS's file 0.

;; Writes a block to the tape, with the end of `Basic48::SaveBlock` called from this ROM.
;; In: A = the block's first byte: <HEADER_BLOCK> or <DATA_BLOCK>; IX = the data; DE = its length
;; Errors: BREAK - CONT repeats
.proc SaveTapeBlock
    LD HL,Done
    PUSH HL
    CallBasic Basic48::SaveBlockWithReturn
    RET
    Done:
    CallBasic Basic48::TapeDone
    RET
.endproc

;; Reads a file's data, from the disk or the tape, or compares the tape's.
;; In: A = <DATA_BLOCK>; IX = where to; DE = its length; carry = set to read, clear to compare
;; Out: carry = set if all is well
;; Errors: for a disk End of file found, or an error of +3DOS; for the tape BREAK - CONT repeats
.proc LoadFileBlock
    PUSH AF
    LD A,[PassedError]
    CP 'T'
    JP Z,FromTape
    POP AF
    JR NC,Good                          ; a disk's file isn't compared
    PUSH HL
    PUSH DE
    PUSH BC
    LD B,0                              ; file 0
    LD C,0                              ; page 0
    PUSH IX
    POP HL
    CALL UseEditorStack
    CALL UseDosStack
    CallDos Dos::ReadFile
    CALL LeaveDosStack
    CALL UseBasicStack
    JR C,CloseIt
    CP DOS_END_OF_FILE
    JR NZ,Error
    CALL RaiseDiskError
    .byte DiskError::END_OF_FILE
    CloseIt:
    LD B,0
    CALL UseEditorStack
    CALL UseDosStack
    CallDos Dos::CloseFile
    CALL LeaveDosStack
    CALL UseBasicStack
    JR NC,Error
    Good:
    SCF
    POP BC
    POP DE
    POP HL
    RET
    Error:
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    FromTape:
    POP AF
.endproc

;; Reads a block from the tape, or compares it.
;; In: A = the block's first byte; IX = where to; DE = its length; carry = set to read, clear to compare
;; Out: carry = set if all is well
;; Errors: BREAK - CONT repeats
.proc LoadTapeBlock
    CallBasic Basic48::LoadBlock
    RET
.endproc

;; The statements SAVE, LOAD, VERIFY and MERGE.
;;
;; <SyntaxPointer>'s low byte says which: from here on it is the statement's number, from <SAVE_STATEMENT> to
;; <MERGE_STATEMENT>. The header that is wanted is made in the workspace, at IX, with room for the file's own after it.
;;
;; `LOAD "*"` starts the program on the disk's first sector. `SAVE "a:"` and `LOAD "a:"` change <SaveDrive> and
;; <LoadDrive>.
;; Errors: Nonsense in BASIC, Integer out of range, Invalid file name, Variable not found, Invalid drive, Disk is not
;; bootable, Wrong file type, Code length error, End of file found, Tape loading error, Out of memory, BREAK - CONT
;; repeats, or an error of +3DOS
.proc FileStatement
    POP AF                              ; the return to <ReadOperands>
    LD A,[SyntaxPointer]
    SUB <(SaveSyntax+1)
    LD [SyntaxPointer],A
    CALL GetString                      ; the name
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JP Z,GetKind                        ; only the syntax
    LD BC,.sizeof(TapeHeader)
    LD A,[SyntaxPointer]
    AND A
    JR Z,AddRoom
    LD C,2*.sizeof(TapeHeader)
    AddRoom:
    CallBasic Basic48::Restart30
    PUSH DE
    POP IX
    LD B,TAPE_NAME_LENGTH+1             ; the type too
    LD A,' '
    ClearName:
    LD [DE],A
    INC DE
    DJNZ ClearName
    LD [IX+TapeHeader::NAME],$FF        ; any name, unless one is given
    CallBasic Basic48::PopFive
    PUSH DE
    PUSH BC
    LD A,C
    DEC A
    OR B
    JR NZ,NotStar
    LD A,[DE]
    CP '*'
    JR NZ,NotStar
    CALL UseEditorStack
    CALL UseDosStack
    CallDos Dos::StartDisk              ; it comes back only if it can't
    CALL LeaveDosStack
    CALL UseBasicStack
    CP DOS_NOT_BOOTABLE
    JR NZ,BootError
    CALL RaiseDiskError
    .byte DiskError::NOT_BOOTABLE
    BootError:
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS

    ; Is there a drive before the name?
    NotStar:
    INC DE
    LD A,[DE]
    DEC DE
    CP ':'
    JR NZ,UsualDrive
    LD A,[DE]
    AND ~(1<<CASE_BIT) & $FF
    CP 'A'
    JR Z,HasDrive
    CP 'B'
    JR Z,HasDrive
    CP 'M'
    JR Z,HasDrive
    CP 'T'
    JR Z,HasDrive
    UsualDrive:
    LD A,[SyntaxPointer]
    OR A
    LD A,[SaveDrive]
    JR Z,SetDrive
    LD A,[LoadDrive]
    SetDrive:
    LD [PassedError],A
    JR HaveDrive
    HasDrive:
    LD L,A
    LD A,C
    DEC A
    DEC A
    OR B
    JR NZ,DriveBeforeName               ; a name follows
    LD A,[SyntaxPointer]
    OR A
    JR Z,NewSaveDrive
    CP LOAD_STATEMENT
    JR Z,NewLoadDrive
    LD A,L
    JR HaveDrive

    ; SAVE with only a drive.
    NewSaveDrive:
    LD A,L
    CP 'M'
    JR Z,TakeSaveDrive
    CP 'T'
    JR Z,TakeSaveDrive
    LD HL,MachineFlags
    BIT HAS_DISK,[HL]
    JR Z,BadDrive                       ; a +2A
    CP 'A'
    JR Z,TakeSaveDrive
    BIT HAS_DRIVE_B,[HL]
    JR NZ,TakeSaveDrive
    BadDrive:
    CALL RaiseError
    .byte DiskError::BAD_DRIVE
    TakeSaveDrive:
    LD [SaveDrive],A
    TellDos:
    CP 'T'
    JR Z,Done
    CALL UseEditorStack
    CALL UseDosStack
    CallDos Dos::SetDrive
    CALL LeaveDosStack
    CALL UseBasicStack
    JR C,Done
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    Done:
    POP BC
    POP DE
    RET
    NewLoadDrive:
    LD A,L
    LD [LoadDrive],A
    JR TellDos
    DriveBeforeName:
    LD A,[DE]
    AND ~(1<<CASE_BIT) & $FF
    LD [PassedError],A
    HaveDrive:
    CP 'T'
    JR Z,ForTape
    LD A,[SyntaxPointer]
    CP VERIFY_STATEMENT
    JR NZ,ForDisk

    ; VERIFY does nothing for a disk.
    POP HL                              ; the name's length and address
    POP HL
    RET
    ForDisk:
    LD A,B
    OR C
    JR NZ,CopyDiskName
    CALL RaiseDiskError
    .byte ErrorCode::INVALID_FILE_NAME
    CopyDiskName:
    LD HL,NameBuffer
    EX DE,HL
    CALL CopyToPage7
    POP BC                              ; the length, which isn't used: ten bytes go to the header
    LD BC,TAPE_NAME_LENGTH
    CALL UseEditorStack
    LD A,DOS_NAME_END
    LD [DE],A
    CALL UseBasicStack
    JR GetAddress
    ForTape:
    POP BC
    GetAddress:
    POP DE
    LD HL,-TAPE_NAME_LENGTH & $FFFF
    DEC BC
    ADD HL,BC
    INC BC
    JR NC,CopyName                      ; it isn't longer
    LD A,[SyntaxPointer]
    AND A
    JR NZ,LimitName                     ; only to SAVE is that an error
    CALL RaiseDiskError
    .byte ErrorCode::INVALID_FILE_NAME
    LimitName:
    LD A,B
    OR C
    JR Z,GetKind                        ; no name
    LD BC,TAPE_NAME_LENGTH
    CopyName:
    PUSH IX
    POP HL
    INC HL
    EX DE,HL
    LDIR

    ; DATA: an array.
    GetKind:
    CallBasic Basic48::Restart18
    CP Token::DATA
    JR NZ,TryScreen
    LD A,[SyntaxPointer]
    CP MERGE_STATEMENT
    JP Z,GetNumber::Nonsense
    CallBasic Basic48::Restart20
    CallBasic Basic48::LookUpVariable   ; C = the variable's name byte
    SET 7,C                             ; as it is in the variables' area
    JR NC,ArrayFound
    LD HL,0                             ; there is no array to replace
    LD A,[SyntaxPointer]
    DEC A
    JR Z,StoreArray                     ; only to LOAD
    CALL RaiseDiskError
    .byte ErrorCode::NO_VARIABLE
    ArrayFound:
    JP NZ,GetNumber::Nonsense           ; it isn't an array
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR Z,EndArray
    INC HL                              ; its length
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
    CallBasic Basic48::Restart20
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
    JP Z,GetNumber::Nonsense
    CallBasic Basic48::Restart20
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
    JP Z,GetNumber::Nonsense
    CallBasic Basic48::Restart20
    CALL IsStatementEnd
    JR NZ,GetStart                      ; an address follows
    LD A,[SyntaxPointer]
    AND A
    JP Z,GetNumber::Nonsense            ; to SAVE both are needed
    CallBasic Basic48::GetNumberOrZeroZero ; an address of 0
    JR NoLength
    GetStart:
    CALL GetNumber
    CallBasic Basic48::Restart18
    CP ','
    JR Z,GetLength
    LD A,[SyntaxPointer]
    AND A
    JP Z,GetNumber::Nonsense
    NoLength:
    CallBasic Basic48::GetNumberOrZeroZero
    JR StoreCode
    GetLength:
    CallBasic Basic48::Restart20
    CALL GetNumber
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
    JP NZ,GetNumber::Nonsense           ; only to SAVE
    CallBasic Basic48::Restart20
    CALL GetNumber
    CALL EndOfStatement
    CallBasic Basic48::GetWord
    LD [IX+TapeHeader::START],C
    LD [IX+TapeHeader::START+1],B
    StoreProgram:
    LD [IX+TapeHeader::TYPE],TapeType::PROGRAM
    LD HL,[EditLine]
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
    LD A,[SyntaxPointer]
    AND A
    JP Z,SaveFile
    PUSH HL
    LD BC,.sizeof(TapeHeader)
    ADD IX,BC                           ; the file's header goes after it
    LD A,[PassedError]
    CP 'T'
    JR NZ,OpenDiskFile
    NextHeader:
    PUSH IX
    LD DE,.sizeof(TapeHeader)
    XOR A                               ; <HEADER_BLOCK>
    SCF
    CALL LoadTapeBlock
    POP IX
    JR NC,NextHeader
    LD A,UPPER_STREAM
    CallBasic Basic48::OpenChannel
    LD [IY+ScrollCount-ErrorNumber],3   ; no question while the names scroll
    LD C,$80                            ; minus, unless the header fits
    LD A,[IX+TapeHeader::TYPE]
    CP [IX+TapeHeader::TYPE-.sizeof(TapeHeader)]
    JR NZ,ShowType
    LD C,<-TAPE_NAME_LENGTH             ; comes to 0 with ten characters that match
    ShowType:
    CP TapeType::BYTES+1
    JR NC,NextHeader
    LD DE,BASIC_TAPE_FILE_TYPES
    PUSH BC
    CallBasic Basic48::PrintMessage
    POP BC
    PUSH IX
    POP DE
    LD HL,(TapeHeader::NAME-.sizeof(TapeHeader)) & $FFFF
    ADD HL,DE                           ; HL = the name that is wanted; DE = the byte before the tape's
    LD B,TAPE_NAME_LENGTH
    LD A,[HL]
    INC A
    JR NZ,NextCharacter
    LD A,C                              ; any name matches
    ADD A,B
    LD C,A
    NextCharacter:
    INC DE
    LD A,[DE]
    CP [HL]
    INC HL
    JR NZ,ShowCharacter
    INC C
    ShowCharacter:
    CallBasic Basic48::Restart10
    DJNZ NextCharacter
    BIT 7,C
    JR NZ,NextHeader                    ; it isn't the one
    LD A,Control::ENTER
    CallBasic Basic48::Restart10
    POP HL
    JP FileFound

    ; A file on a disk. +3DOS keeps the end of the header after the type as BASIC wants it.
    OpenDiskFile:
    LD A,[SyntaxPointer]
    CP VERIFY_STATEMENT
    JR Z,FileFound
    PUSH IX
    LD B,0                              ; file 0
    LD C,1                              ; only this one reads it
    LD D,0                              ; an error if it isn't there
    LD E,1                              ; after its header
    LD HL,NameBuffer
    CALL UseEditorStack
    CALL UseDosStack
    CallDos Dos::OpenFile
    CALL LeaveDosStack
    CALL UseBasicStack
    JR C,Opened
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    Opened:
    LD B,0                              ; IX = the seven bytes of BASIC in the file's header
    CALL UseEditorStack
    CALL UseDosStack
    CallDos Dos::GetHeader
    CALL LeaveDosStack
    CALL UseBasicStack
    EX [SP],IX                          ; HL = those bytes, and IX = the header after the one that is wanted
    POP HL
    CALL UseEditorStack
    LD A,[HL]
    CALL UseBasicStack
    CP [IX+TapeHeader::TYPE-.sizeof(TapeHeader)]
    JR Z,SameType
    CALL RaiseDiskError
    .byte EditorError::WRONG_FILE_TYPE
    SameType:
    LD [IX+TapeHeader::TYPE],A
    PUSH IX
    POP DE
    EX DE,HL
    LD BC,TapeHeader::LENGTH
    ADD HL,BC
    EX DE,HL
    INC HL
    LD BC,TapeHeader::PROGRAM_LENGTH+2-TapeHeader::LENGTH
    CALL CopyFromPage7
    POP HL

    ; The file is there.
    FileFound:
    LD A,[IX+TapeHeader::TYPE]
    CP TapeType::BYTES
    JR Z,LoadBytes
    LD A,[SyntaxPointer]
    DEC A                               ; <LOAD_STATEMENT>
    JP Z,LoadProgramOrArray
    CP MERGE_STATEMENT-1
    JP Z,MergeProgram
    LoadBytes:
    PUSH HL
    LD L,[IX+TapeHeader::LENGTH-.sizeof(TapeHeader)] ; the length that is wanted
    LD H,[IX+TapeHeader::LENGTH+1-.sizeof(TapeHeader)]
    LD E,[IX+TapeHeader::LENGTH]        ; DE = the file's
    LD D,[IX+TapeHeader::LENGTH+1]
    LD A,H
    OR L
    JR Z,GetPlace                       ; any
    SBC HL,DE
    JR C,LengthError                    ; the file's is longer
    JR Z,GetPlace
    LD A,[IX+TapeHeader::TYPE]          ; a shorter one is allowed for bytes alone
    CP TapeType::BYTES
    JR NZ,LoadOrError::Error
    GetPlace:
    POP HL
    LD A,H
    OR L
    JR NZ,HavePlace                     ; an address was given, or it isn't CODE
    LD L,[IX+TapeHeader::START]
    LD H,[IX+TapeHeader::START+1]
    HavePlace:
    PUSH HL
    POP IX
    LD A,[SyntaxPointer]
    CP VERIFY_STATEMENT
    SCF                                 ; carry = set to read
    JR NZ,LoadData
    AND A
    LD A,[PassedError]
    CP 'T'
    JR Z,LoadData
    RET                                 ; a disk's file isn't compared
    LoadData:
    LD A,DATA_BLOCK
.endproc

;; Reads or compares a file's data, as <LoadFileBlock> does, and reports an error if it isn't right.
;; Errors: Tape loading error, or what <LoadFileBlock> gives
.proc LoadOrError
    CALL LoadFileBlock
    RET C
    Error:
    CALL RaiseDiskError
    .byte ErrorCode::TAPE_LOADING_ERROR
.endproc

;; Makes the error for bytes that are longer than what was asked for.
;; Errors: Code length error
.proc LengthError
    CALL RaiseDiskError
    .byte DiskError::CODE_LENGTH
.endproc

;; LOAD of a program or an array: makes room for it, and reads it.
;; In: HL = the old data, or 0 if there is no array; IX = the file's header
;; Errors: Out of memory, or what <LoadOrError> gives
.proc LoadProgramOrArray
    LD E,[IX+TapeHeader::LENGTH]
    LD D,[IX+TapeHeader::LENGTH+1]
    PUSH HL
    LD A,H
    OR L
    JR NZ,CompareLengths
    INC DE                              ; its name and its length
    INC DE
    INC DE
    EX DE,HL
    JR CheckRoom
    CompareLengths:
    LD L,[IX+TapeHeader::LENGTH-.sizeof(TapeHeader)] ; the old one's length
    LD H,[IX+TapeHeader::LENGTH+1-.sizeof(TapeHeader)]
    EX DE,HL
    SCF
    SBC HL,DE
    JR C,Load                           ; the new one isn't longer
    CheckRoom:
    LD DE,5
    ADD HL,DE
    LD B,H
    LD C,L
    CallBasic Basic48::TestRoom
    Load:
    POP HL
    LD A,[IX+TapeHeader::TYPE]
    AND A
    JR Z,Program

    ; An array: the old one goes, and the new one comes at the variables' end.
    LD A,H
    OR L
    JR Z,MakeArray
    DEC HL                              ; back to its name
    LD B,[HL]
    DEC HL
    LD C,[HL]
    DEC HL
    INC BC
    INC BC
    INC BC
    LD [ErrorPosition],IX               ; IX is lost if the workspace moves
    CallBasic Basic48::Reclaim
    LD IX,[ErrorPosition]
    MakeArray:
    LD HL,[EditLine]
    DEC HL
    LD C,[IX+TapeHeader::LENGTH]
    LD B,[IX+TapeHeader::LENGTH+1]
    PUSH BC
    INC BC
    INC BC
    INC BC
    LD A,[IX+TapeHeader::START+1-.sizeof(TapeHeader)] ; its name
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
    PUSH HL
    POP IX
    SCF
    LD A,DATA_BLOCK
    JP LoadOrError

    ; A program: the old one goes, with the variables.
    Program:
    EX DE,HL
    LD HL,[EditLine]
    DEC HL
    LD [ErrorPosition],IX               ; which <Basic48::Reclaim> changes as it moves the areas
    LD C,[IX+TapeHeader::LENGTH]
    LD B,[IX+TapeHeader::LENGTH+1]
    PUSH BC
    CallBasic Basic48::ReclaimUpTo
    POP BC
    PUSH HL
    PUSH BC
    CallBasic Basic48::MakeRoom
    LD IX,[ErrorPosition]
    INC HL
    LD C,[IX+TapeHeader::PROGRAM_LENGTH]
    LD B,[IX+TapeHeader::PROGRAM_LENGTH+1]
    ADD HL,BC
    LD [VariablesStart],HL
    LD H,[IX+TapeHeader::START+1]
    LD A,H
    AND $C0
    JR NZ,ReadProgram                   ; it doesn't run by itself
    LD L,[IX+TapeHeader::START]
    LD [NewLineNumber],HL
    LD [IY+NewStatement-ErrorNumber],0
    ReadProgram:
    POP DE
    POP IX
    SCF
    LD A,DATA_BLOCK
    JP LoadOrError
.endproc

;; MERGE: reads a program into the workspace, and puts its lines and variables among those in memory.
;; In: IX = the file's header
;; Errors: Out of memory, or what <LoadOrError> gives
.proc MergeProgram
    LD C,[IX+TapeHeader::LENGTH]
    LD B,[IX+TapeHeader::LENGTH+1]
    PUSH BC
    INC BC
    CallBasic Basic48::Restart30
    LD [HL],VARIABLES_END               ; an end for the variables
    EX DE,HL
    POP DE
    PUSH HL
    PUSH HL
    POP IX
    SCF
    LD A,DATA_BLOCK
    CALL LoadOrError
    POP HL
    LD DE,[ProgramStart]
    NextLine:
    LD A,[HL]
    AND $C0
    JR NZ,NextVariable                  ; the lines are at an end
    FindLine:
    LD A,[DE]
    INC DE
    CP [HL]
    INC HL
    JR NZ,Compared
    LD A,[DE]
    CP [HL]
    Compared:
    DEC DE
    DEC HL
    JR NC,LineFound                     ; this line is to go before, or in its place
    PUSH HL
    EX DE,HL
    CallBasic Basic48::FindNext
    POP HL
    JR FindLine
    LineFound:
    CALL MergeOne                       ; zero = set if the old line has the same number
    JR NextLine
    NextVariable:
    LD A,[HL]
    LD C,A
    CP VARIABLES_END
    RET Z
    PUSH HL
    LD HL,[VariablesStart]
    FindVariable:
    LD A,[HL]
    CP VARIABLES_END
    JR Z,AddVariable
    CP C
    JR Z,NameFound
    SkipVariable:
    PUSH BC
    CallBasic Basic48::FindNext
    POP BC
    EX DE,HL
    JR FindVariable
    NameFound:
    AND VARIABLE_KIND
    CP LONG_NAME                        ; only that kind has more letters
    JR NZ,Replace
    POP DE
    PUSH DE
    PUSH HL
    CompareLetters:
    INC HL
    INC DE
    LD A,[DE]
    CP [HL]
    JR NZ,Different
    RLA                                 ; the last letter has bit 7 set
    JR NC,CompareLetters
    POP HL
    JR Replace
    Different:
    POP HL
    JR SkipVariable
    Replace:
    LD A,$FF                            ; the INC below takes it to 0: zero = set
    AddVariable:
    POP DE                              ; A = <VARIABLES_END>, if it is a new one
    EX DE,HL
    INC A
    SCF                                 ; carry = set for a variable
    CALL MergeOne
    JR NextVariable
.endproc

;; Puts a line or a variable of MERGE's in its place, and takes it out of the workspace.
;; In: HL = the new one; DE = where it goes; zero = set if one there is to go; carry = set for a variable
;; Out: HL = the next new one
.proc MergeOne
    JR NZ,AddRoom
    EX AF,AF'
    LD [ErrorPosition],HL               ; HL can move with the workspace
    EX DE,HL
    CallBasic Basic48::FindNext
    CallBasic Basic48::Reclaim
    EX DE,HL
    LD HL,[ErrorPosition]
    EX AF,AF'
    AddRoom:
    EX AF,AF'
    PUSH DE
    CallBasic Basic48::FindNext
    LD [ErrorPosition],HL               ; the new one: it moves on with the room that is made
    LD HL,[ProgramStart]
    EX [SP],HL
    PUSH BC
    EX AF,AF'
    JR C,Variable
    DEC HL
    CallBasic Basic48::MakeRoom
    INC HL
    JR Copy
    Variable:
    CallBasic Basic48::MakeRoom
    Copy:
    INC HL
    POP BC
    POP DE
    LD [ProgramStart],DE                ; it is still where it was
    LD DE,[ErrorPosition]
    PUSH BC
    PUSH DE
    EX DE,HL
    LDIR
    POP HL
    POP BC
    PUSH DE
    CallBasic Basic48::Reclaim
    POP DE
    RET
.endproc

;; SAVE: writes the file to the disk, or asks for the tape and writes the header and the data.
;; In: IX = the header; HL = the data
;; Errors: BREAK - CONT repeats, or an error of +3DOS
.proc SaveFile
    LD A,[PassedError]
    CP 'T'
    JP Z,ToTape
    CALL UseEditorStack
    PUSH HL
    LD B,0                              ; file 0
    LD C,3                              ; only this one uses it
    LD D,1                              ; a new one gets a header
    LD E,3                              ; an old one gets the type `BAK`
    LD HL,NameBuffer
    PUSH IX
    CALL UseDosStack
    CallDos Dos::OpenFile
    CALL LeaveDosStack
    JR C,Opened
    CALL UseBasicStack
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    Opened:
    LD B,0
    CALL UseDosStack
    CallDos Dos::GetHeader
    CALL LeaveDosStack
    JR C,HaveHeader
    CALL UseBasicStack
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    HaveHeader:
    EX [SP],IX                          ; IX = BASIC's header, and HL = the seven bytes in the file's
    POP HL
    CALL UseBasicStack
    LD A,[IX+TapeHeader::TYPE]
    CALL UseEditorStack
    LD [HL],A
    INC HL
    PUSH IX
    POP DE
    EX DE,HL
    LD BC,TapeHeader::LENGTH
    ADD HL,BC
    LD BC,TapeHeader::PROGRAM_LENGTH+2-TapeHeader::LENGTH
    CALL UseBasicStack
    CALL CopyToPage7
    LD B,0                              ; file 0
    LD C,0                              ; page 0
    LD E,[IX+TapeHeader::LENGTH]
    LD D,[IX+TapeHeader::LENGTH+1]
    LD A,D
    OR E
    CALL UseEditorStack
    JR Z,CloseIt                        ; there is no data
    POP HL                              ; the data
    CALL UseDosStack
    CallDos Dos::WriteFile
    CALL LeaveDosStack
    JR C,CloseIt
    CALL UseBasicStack
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    CloseIt:
    LD B,0
    CALL UseDosStack
    CallDos Dos::CloseFile
    CALL LeaveDosStack
    JR C,Closed
    CALL UseBasicStack
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    Closed:
    CALL UseBasicStack
    RET

    ; The tape.
    ToTape:
    PUSH HL
    LD A,LOWER_STREAM
    CallBasic Basic48::OpenChannel
    XOR A
    LD DE,BASIC_TAPE_MESSAGES
    CallBasic Basic48::PrintMessage
    SET CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]
    CallBasic Basic48::WaitForKey
    PUSH IX
    LD DE,.sizeof(TapeHeader)
    XOR A                               ; <HEADER_BLOCK>
    CALL SaveTapeBlock
    POP IX
    LD B,50                             ; a second
    Wait:
    HALT
    DJNZ Wait
    LD E,[IX+TapeHeader::LENGTH]
    LD D,[IX+TapeHeader::LENGTH+1]
    LD A,DATA_BLOCK
    POP IX
    JP SaveTapeBlock
.endproc

;; SAVE's message, and then the kinds of files, as 48 BASIC has them. This ROM uses that ROM's.
TapeMessagesNotUsed:
    .byte LAST_CHARACTER
    .byte "Press REC & PLAY, then any key"
    .byte '.' | LAST_CHARACTER
    .byte Control::ENTER
    Word "Program: "
    .byte Control::ENTER
    Word "Number array: "
    .byte Control::ENTER
    Word "Character array: "
    .byte Control::ENTER
    Word "Bytes: "

;; Tests whether a character ends a statement.
;; In: A = the character
;; Out: zero = set if it does
.proc IsStatementEnd
    CP Control::ENTER
    RET Z
    CP ':'
    RET
.endproc

;; Closes file 0, if a disk is in use, and makes an error. The error's code comes after the call. For
;; <DiskError::FROM_DOS> it is that of +3DOS's error in A.
;;
;; Instead of a jump to <RaiseError>, it calls it from the stack, where it puts the code after the call.
;; In: A = +3DOS's error; PassedError = the drive
.proc RaiseDiskError
    PUSH AF
    LD A,[PassedError]
    CP 'T'
    JR Z,Closed
    LD B,0
    CALL UseEditorStack
    CALL UseDosStack
    CallDos Dos::CloseFile
    CALL LeaveDosStack
    CALL UseBasicStack
    JR C,Closed                         ; it is closed
    LD B,0
    CALL UseEditorStack
    CALL UseDosStack
    CallDos Dos::AbandonFile
    CALL LeaveDosStack
    CALL UseBasicStack
    Closed:
    POP AF
    POP HL                              ; HL = the code's address
    LD E,[HL]
    BIT 7,E
    JR Z,MakeCall
    CP 10                               ; those before can go away again
    JR NC,NoRetry
    ADD A,DiskError::NOT_READY
    JR HaveCode
    NoRetry:
    ADD A,DiskError::BAD_NAME-20
    HaveCode:
    LD E,A

    ; `CALL RaiseError`, and the code.
    MakeCall:
    LD H,E
    LD L,>RaiseError
    PUSH HL
    LD L,$CD                            ; the code of CALL
    LD H,<RaiseError
    PUSH HL
    XOR A
    LD HL,0
    ADD HL,SP
    JP [HL]
.endproc
