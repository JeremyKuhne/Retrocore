; retrocore: style=strict

;; Disk BASIC's statements and functions for files as a whole ($6E70-$718A): `FILES`, `KILL`, `NAME`, `COPY`, `EOF`,
;; `LOC`, `LOF` and `DSKF`.

;; Gives `EOF`, for <HookEofFunction>: -1 at the end of a file, or 0.
;; In: HL = the file's block
;; Errors: Bad file mode
.proc EndOfFileHook
    CALL SkipBasic
    PUSH HL
    CALL ReadFileByte
    LD HL,0
    JR NC,GiveResult
    DEC HL
    GiveResult:
    PUSH AF
    CALL Basic::StoreInteger
    POP AF

    ; The byte that was read goes back.
    POP HL
    INC HL
    INC HL
    INC HL
    LD [HL],A
    RET
.endproc

;; Runs `FILES` and `LFILES`, for <HookFilesStatement>: lists the names of files.
;; Errors: Bad file name, File not found
.proc FilesHook
    CALL SkipBasic
    LD D,0                              ; the current drive
    JR Z,AllFiles
    CALL NameOrAll
    PUSH HL
    JR List
    AllFiles:
    PUSH HL
    CALL AnyFile
    List:
    CALL SetStatementBlock
    LD A,[PrinterOutput]
    AND A
    PUSH AF
    CALL FindFirstFile
    JP Z,FileNotFoundError
    LD IX,Basic::StartNewLine
    CALL CallBasicIx
    NextFile:
    LD HL,FoundBlock+1+DirectoryEntry::NAME
    LD B,NAME_LENGTH
    NextCharacter:
    LD A,[HL]
    INC HL
    RST $18
    LD A,B
    CP EXTENSION_LENGTH+1
    JR NZ,CheckEnd
    LD A,[HL]
    CP ' '
    JR Z,Separator
    LD A,'.'
    Separator:
    RST $18
    CheckEnd:
    DJNZ NextCharacter
    CALL Bios::CheckBreakRunning
    POP AF

    ; Start a new line if the next name doesn't fit.
    PUSH AF
    LD A,[LineLength]
    LD B,A
    LD A,[ScreenColumn]
    JR Z,CheckColumn
    LD B,80
    LD A,[PrinterColumn]
    CheckColumn:
    AND A
    JR Z,Search
    .if DRIVER = DRIVER_FSA1WX
    ADD A,NAME_LENGTH+2
    .else
    ADD A,NAME_LENGTH+1
    .endif
    CP B
    JR NC,NewLine
    LD A,' '
    RST $18
    NewLine:
    LD IX,Basic::PrintNewLine
    CALL NC,CallBasicIx
    Search:
    LD DE,StatementBlock
    XOR A
    LD [StatementBlock+ControlBlock::EXTENT],A
    CALL SearchNext
    INC A
    JR NZ,NextFile
    POP AF
.endproc

;; Sends BASIC's output to the screen again, and goes on with the text on the stack.
;; Out: HL = the text
.proc FinishStatement
    POP HL
    LD IX,Basic::EndPrint
    JP CallBasicIx
.endproc

;; Runs `KILL`, for <HookKillStatement>.
;; Errors: File not found, File still open
.proc KillHook
    CALL SkipBasic
    CALL NameWithWildcards
    CALL GetCharacter
    RET NZ
    CALL IsFileOpen
    JP Z,FileStillOpenError
    CALL SetStatementBlock
    PUSH HL
    LD DE,StatementBlock
    CALL DeleteFiles
    AND A
    JP NZ,FileNotFoundError
    POP HL
    RET
.endproc

;; Runs `NAME`, for <HookNameStatement>.
;; Errors: File already exists, File not found, File still open, Rename across disk, Syntax error
.proc NameHook
    CALL SkipBasic
    CALL NameWithWildcards
    CALL IsFileOpen
    JP Z,FileStillOpenError
    CALL SetStatementBlock
    PUSH HL
    CALL FindFirstFile
    JP Z,FileNotFoundError
    POP HL
    CALL ExpectCharacter
    .byte $41
    CALL ExpectCharacter
    .byte $53
    CALL NameWithWildcards
    LD A,D
    LD [StatementBlock+RENAME_DRIVE],A
    PUSH HL

    ; The new name can't be on another drive.
    LD HL,[StatementBlock]
    AND A
    JR Z,SameDrive
    CP L
    JP NZ,RenameAcrossDiskError
    SameDrive:
    LD DE,StatementBlock+RENAME_NAME
    CALL CopyFileName::CopyTo
    LD DE,StatementBlock
    CALL RenameFiles
    AND A
    JP NZ,FileAlreadyExistsError
    POP HL
    RET
.endproc

;; Puts a drive and <FileName> into <StatementBlock>.
;; In: D = 0 for the current drive, or the drive from 1
;; Keeps: DE, HL
.proc SetStatementBlock
    CALL GetDrive
    INC A
    LD [StatementBlock],A
    PUSH HL
    PUSH DE
    CALL CopyFileName
    POP DE
    POP HL
    RET
.endproc

;; Takes a file's name on a disk.
;; In: HL = the text
;; Out: D = the drive, 0 for the current one, FileName = the name, HL = the text after it
;; Errors: Bad drive name for a device that isn't a drive
.proc ParseDriveAndName
    LD IX,Basic::ParseFileName
    CALL CallBasicIx
    LD A,D
    CP DRIVE_LIMIT
    RET C
    JP BadDriveNameError
.endproc

;; Takes a file's name. A drive alone means all its files. It gives what <ParseDriveAndName> gives.
;; Errors: Bad drive name, Bad file name
.proc NameOrAll
    CALL ParseDriveAndName
    PUSH HL
    LD HL,FileName
    LD B,NAME_LENGTH
    NextCharacter:
    LD A,[HL]
    INC HL
    CP ' '
    JR NZ,NameWithWildcards::Expand
    DJNZ NextCharacter
    CALL AnyFile
    JR NameWithWildcards::Expand
.endproc

;; Takes a file's name, in which `?` matches any character and `*` the rest. It gives what <ParseDriveAndName> gives.
;; Errors: Bad drive name, Bad file name
.proc NameWithWildcards
    CALL ParseDriveAndName
    PUSH HL
    ;; Changes `*` to question marks in the name.
    Expand:
    LD HL,FileName
    LD B,NAME_LENGTH-EXTENSION_LENGTH
    CALL ExpandStar
    LD B,EXTENSION_LENGTH
    CALL ExpandStar
    POP HL
    .byte $F6                           ; OR n, which clears carry: skips the next byte
.endproc

;; Checks <FileName> for characters that a name can't have, and for spaces inside it. No wildcards are allowed.
;; Keeps: DE, HL
;; Errors: Bad file name
.proc CheckFileName
    SCF
    ;; Does so, and with carry clear it allows question marks.
    Check:
    PUSH DE
    PUSH HL
    LD DE,FileName
    PUSH DE
    LD B,NAME_LENGTH
    NextCharacter:
    PUSH BC
    LD A,[DE]
    LD HL,ForbiddenCharacters
    LD BC,FORBIDDEN_CHARACTERS
    JR C,Search
    DEC BC
    Search:
    CPIR
    JR Z,CheckSpaces::BadName
    POP BC
    INC DE
    DJNZ NextCharacter
    POP HL
    CALL CheckSpaces
    POP HL
    POP DE
    RET
.endproc

;; The characters that a name can't have. The last is the wildcard.
ForbiddenCharacters:
    .byte "."
    .byte $22                           ; a quotation mark
    .byte "/\[]:+=;,*?"

;; How many <ForbiddenCharacters> there are.
FORBIDDEN_CHARACTERS = * - ForbiddenCharacters

;; Checks that no spaces are at the start of a name or inside it.
;; In: HL = the name
;; Errors: Bad file name
.proc CheckSpaces
    LD A,' '
    CP [HL]
    JR Z,BadName
    LD B,NAME_LENGTH-EXTENSION_LENGTH-1
    CALL CheckPart
    LD B,EXTENSION_LENGTH
    ;; Checks one part: after a space there can only be more.
    CheckPart:
    INC HL
    CP [HL]
    JR Z,AfterSpace
    DJNZ CheckPart
    RET
    AfterSpace:
    DEC B
    RET Z
    INC HL
    CP [HL]
    JR Z,AfterSpace
    BadName:
    JP BadFileNameError
.endproc

;; Changes `*` in a part of a name to question marks up to its end.
;; In: HL = the part, B = its length
;; Out: HL = past the part, B = 0
.proc ExpandStar
    LD A,[HL]
    CP '*'
    JR Z,AnyFile::FillWildcards
    INC HL
    DJNZ ExpandStar
    RET
.endproc

;; Sets <FileName> to match all files.
.proc AnyFile
    LD HL,FileName
    LD B,NAME_LENGTH
    ;; Writes B question marks at HL.
    FillWildcards:
    LD [HL],'?'
    INC HL
    DJNZ FillWildcards
    RET
.endproc

;; Gives `LOF`, for <HookLofFunction>: a file's length.
.proc LengthHook
    LD BC,ControlBlock::SIZE
    .byte $11                           ; LD DE,nn: skips the next two bytes
.endproc

;; Gives `LOC`, for <HookLocFunction>: the number of the last record, or of the next one counted from 0.
;; Errors: File not open, Illegal function call
.proc PositionHook
    LD BC,$0021
    ;; Gives a number of 32 bits from a file's control block: 65536 times the high word, and the low word.
    ;; In: BC = the number's offset
    GiveNumber:
    CALL SkipBasic
    PUSH BC
    LD IX,Basic::ConvertToByte
    CALL CallBasicIx
    LD IX,Basic::FindFile
    CALL CallBasicIx
    JP C,IllegalFunctionCallError
    JP Z,FileNotOpenError
    POP BC
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    PUSH BC
    LD IX,Basic::FloatLine
    CALL CallBasicIx
    LD BC,$6545                         ; BC and DE have 65536
    LD DE,$6053
    CALL Basic::MultiplySingle
    LD HL,Accumulator
    LD DE,Argument
    LD BC,TYPE_DOUBLE
    LDIR
    POP HL
    LD IX,Basic::FloatLine
    CALL CallBasicIx
    CALL Basic::SingleToDouble
    JP Basic::AddDouble
.endproc

;; Gives `DSKF`, for <HookDskfFunction>: the number of free clusters on a disk.
;; Errors: Bad drive name
.proc FreeSpaceHook
    CALL SkipBasic
    LD IX,Basic::ConvertToByte
    CALL CallBasicIx
    LD HL,DriveCount
    CP [HL]
    JR Z,GetSpace
    JP NC,BadDriveNameError
    GetSpace:
    LD E,A
    CALL GetDiskSpace
    JP Basic::StoreInteger
.endproc

;; Runs `COPY`, for <HookCopyStatement>.
;; Errors: Bad file name, Disk full, File not found, File still open, Illegal function call for a copy to itself, Syntax
;;   error, Too many files
.proc CopyHook
    CALL SkipBasic
    CALL NameOrAll
    CALL IsFileOpen
    JP Z,FileStillOpenError
    CALL SetStatementBlock
    PUSH HL

    ; Without a second name, the copy has the same one and goes to the current drive.
    LD A,[CurrentDrive]
    INC A
    LD [SecondBlock],A
    LD HL,StatementBlock+ControlBlock::NAME
    LD DE,SecondBlock+ControlBlock::NAME
    LD BC,.sizeof(ControlBlock)-1
    LDIR
    POP HL

    ; Is there a second name, after `TO`?
    CALL GetCharacter
    JR Z,Copy
    CALL ExpectCharacter
    .byte $D9
    CALL NameOrAll
    CALL IsFileOpen
    JP Z,FileStillOpenError
    CALL GetDrive
    INC A
    LD [SecondBlock],A
    PUSH HL
    LD DE,SecondBlock+ControlBlock::NAME
    CALL CopyFileName::CopyTo
    POP HL
    CALL GetCharacter
    RET NZ
    Copy:
    PUSH HL
    CALL FindFirstFile
    JP Z,FileNotFoundError
    NextFile:
    CALL Bios::CheckBreakRunning

    ; Make the copy's name. A question mark takes the character of the file that was found.
    LD BC,$F58D
    LD DE,TargetBlock
    LD HL,FoundBlock
    LD A,1+NAME_LENGTH
    NextCharacter:
    PUSH AF
    LD A,[BC]
    CP '?'
    JR NZ,PutCharacter
    LD A,[HL]
    PutCharacter:
    LD [DE],A
    INC BC
    INC DE
    INC HL
    POP AF
    DEC A
    JR NZ,NextCharacter

    ; A file can't be copied to itself.
    LD HL,FoundBlock
    LD DE,TargetBlock
    LD B,1+NAME_LENGTH
    Compare:
    LD A,[DE]
    CP [HL]
    JR NZ,Open
    INC HL
    INC DE
    DJNZ Compare
    JP IllegalFunctionCallError
    Open:
    CALL FindBuffer
    PUSH HL
    XOR A
    LD [FoundBlock+ControlBlock::EXTENT],A
    LD DE,FoundBlock
    CALL OpenFile
    LD DE,TargetBlock
    CALL CreateFile
    AND A
    JP NZ,TooManyFilesError

    ; Both are read and written from the start, as records of 1 byte.
    LD L,A
    LD H,A
    LD [FoundBlock+ControlBlock::RANDOM],HL
    LD [FoundBlock+ControlBlock::RANDOM+2],HL
    LD [TargetBlock+ControlBlock::RANDOM],HL
    LD [TargetBlock+ControlBlock::RANDOM+2],HL
    INC HL
    LD [FoundBlock+ControlBlock::RECORD_SIZE],HL
    LD [TargetBlock+ControlBlock::RECORD_SIZE],HL
    POP HL
    NextBuffer:
    PUSH HL
    LD DE,FoundBlock
    CALL ReadRecordBlock
    LD A,L
    OR H
    JR Z,Close
    LD DE,TargetBlock
    CALL WriteFile0::WriteTo
    POP HL
    JR NextBuffer
    Close:
    POP HL

    ; The copy keeps the date and time.
    LD HL,[FoundBlock+ControlBlock::DATE]
    LD [TargetBlock+ControlBlock::DATE],HL
    LD HL,[FoundBlock+ControlBlock::TIME]
    LD [TargetBlock+ControlBlock::TIME],HL
    LD DE,TargetBlock
    CALL CloseFile

    ; The next name goes to <FoundBlock> again.
    LD HL,FoundBlock
    LD [TransferAddress],HL
    LD DE,StatementBlock
    XOR A
    LD [StatementBlock+ControlBlock::EXTENT],A
    CALL SearchNext
    INC A
    JP NZ,NextFile
    POP HL
    RET
.endproc

;; Keeps the length and first address for a transfer of the screen's memory, and finds a buffer. It gives what
;; <FindBuffer> gives.
;; In: HL = the number of bytes, BC = the first address
.proc StartScreenTransfer
    LD [SaveEntry],HL
    LD [SaveEnd],BC
.endproc

;; Finds memory for a buffer: all that is free but 512 bytes, or file 0's buffer if that is less than 256 bytes.
;; Out: HL = its size, TransferAddress = its address
.proc FindBuffer
    LD HL,$10000 - 512
    ADD HL,SP
    JR NC,UseFile0
    LD DE,[ArraysEnd]
    AND A
    SBC HL,DE
    JR C,UseFile0
    LD A,H
    AND A
    JR NZ,SetAddress
    UseFile0:
    LD DE,[File0Buffer]
    LD HL,256
    SetAddress:
    LD [TransferAddress],DE
    RET
.endproc

;; Writes to file 0.
;; In: HL = the number of records
;; Errors: Disk full
.proc WriteFile0
    LD DE,[ControlBlocks]
    ;; Writes to the file with the control block DE.
    WriteTo:
    CALL WriteRecordBlock
    AND A
    RET Z
    JR DiskFullError
.endproc
