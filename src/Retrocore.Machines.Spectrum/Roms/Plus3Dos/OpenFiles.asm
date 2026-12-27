; retrocore: style=strict

;; Files: how they are opened, closed and kept apart. A file's <FileBlock> is at BC here, and its drive's <DriveBlock>
;; at IX.

;; Makes the first drive there is the one for names without one, or A if there is none.
;; Out: carry = set if there is one
.proc FindFirstDrive
    LD BC,DRIVES<<8|'A'
    NextDrive:
    LD A,C
    LD [DefaultDrive],A
    CALL FindDriveBlock
    RET C
    INC C
    DJNZ NextDrive
    LD A,'A'
    LD [DefaultDrive],A
    RET
.endproc

;; Finds a file that is open for reading.
;; In: B = its number
;; Out: carry = set for one, with BC = its <FileBlock>; or else A = the error
;; Errors: <DosError::NOT_OPEN>, <DosError::BAD_PARAMETER>
.proc GetFileToRead
    CALL GetOpenFile
    RET NC
    RRA                                 ; bit 0, <READS>
    LD A,DosError::NOT_OPEN
    RET
.endproc

;; Finds a file that is open for writing.
;; In: B = its number
;; Out: carry = set for one, with BC = its <FileBlock>; or else A = the error
;; Errors: <DosError::NOT_OPEN>, <DosError::BAD_PARAMETER>
.proc GetFileToWrite
    CALL GetOpenFile
    RET NC
    RRA
    RRA                                 ; bit 1, <WRITES>
    LD A,DosError::NOT_OPEN
    RET
.endproc

;; Finds an open file.
;; In: B = its number
;; Out: carry = set for one, with BC = its <FileBlock> and A = its <FileBlock::ACCESS>; or else A = the error
;; Errors: <DosError::NOT_OPEN>, <DosError::BAD_PARAMETER>
.proc GetOpenFile
    CALL GetFileBlock
    RET NC
    RLCA                                ; carry = <IS_OPEN>
    RRA                                 ; A as it was, and carry too
    RET C
    LD A,DosError::NOT_OPEN
    RET
.endproc

;; Finds the <FileBlock> for a file that isn't open yet, and clears it. One byte more is cleared: the next one's
;; <FileBlock::USER>.
;; In: B = its number
;; Out: carry = set if it worked, with BC = the <FileBlock>; or else A = the error
;; Keeps: DE, HL, IX
;; Errors: <DosError::NOT_OPEN> if it is open, <DosError::BAD_PARAMETER>
.proc GetNewFile
    CALL GetFileBlock
    RET NC
    RLA
    CCF
    LD A,DosError::NOT_OPEN
    RET NC
    PUSH HL
    PUSH DE
    PUSH BC
    LD H,B
    LD L,C
    LD [HL],0
    LD D,B
    LD E,C
    INC DE
    LD BC,FILE_BLOCK_SIZE
    LDIR
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Finds a file's <FileBlock>.
;; In: B = its number
;; Out: carry = set if there is such a number, with BC = the <FileBlock> and A = its <FileBlock::ACCESS>; or else A =
;; the error
;; Keeps: DE, HL, IX
;; Errors: <DosError::BAD_PARAMETER>
.proc GetFileBlock
    PUSH HL
    PUSH DE
    LD A,B
    CP FILES
    LD A,DosError::BAD_PARAMETER
    JR NC,Done
    LD HL,FileBlocks-FILE_BLOCK_SIZE
    LD DE,FILE_BLOCK_SIZE
    INC B
    Next:
    ADD HL,DE
    DJNZ Next
    LD B,H
    LD C,L
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    LD A,[HL]
    SCF
    Done:
    POP DE
    POP HL
    RET
.endproc

;; Tests that no file with this name is open.
;; In: BC = the <FileBlock> with the name
;; Out: carry = set if none is; or else A = the error
;; Errors: <DosError::FILE_IN_USE>
.proc TestNotOpen
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    LD E,[HL]
    LD [HL],0                           ; for others to do nothing
    PUSH HL
    PUSH DE
    CALL TestAccess
    POP DE
    POP HL
    LD [HL],E
    RET
.endproc

;; Tests that the open files with the same name, or on the same drive if either is <WHOLE_DRIVE>, only do what this one
;; lets others do.
;; In: BC = the <FileBlock>
;; Out: carry = set if so; or else A = the error
;; Keeps: BC
;; Errors: <DosError::FILE_IN_USE>
.proc TestAccess
    LD HL,FileBlocks
    LD E,FILE_BLOCKS
    NextBlock:
    PUSH HL
    PUSH BC
    LD BC,FileBlock::ACCESS
    ADD HL,BC
    LD D,[HL]                           ; D = its access, A = its drive
    INC HL
    LD A,[HL]
    POP BC
    POP HL
    BIT IS_OPEN,D
    JR Z,Skip
    PUSH HL
    LD HL,FileBlock::DRIVE
    ADD HL,BC
    CP [HL]
    POP HL
    JR NZ,Skip
    LD A,[BC]
    CP WHOLE_DRIVE
    JR Z,Compare
    LD A,[HL]
    CP WHOLE_DRIVE
    CALL NZ,IsSameFile
    JR NZ,Skip
    Compare:
    PUSH HL
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    LD A,[HL]
    RRCA
    RRCA
    AND ACCESS_MASK                     ; what others may do
    LD H,A
    LD A,D
    AND ACCESS_MASK
    OR H                                ; what the open one does, and others may not
    XOR H
    LD A,DosError::FILE_IN_USE
    POP HL
    RET NZ
    Skip:
    PUSH DE
    LD DE,FILE_BLOCK_SIZE
    ADD HL,DE
    POP DE
    DEC E
    JR NZ,NextBlock
    SCF
    RET
.endproc

;; Writes what isn't on a drive's disk yet.
;; In: A = the drive's letter
;; Out: carry = set if it worked; or else A = the error
.proc FlushDrive
    CALL MakeCapital
    CALL LogInDrive
    RET NC
.endproc

;; Writes what the open files of a drive have that isn't on its disk yet.
;; In: IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, IX
.proc WriteOpenFiles
    PUSH BC
    LD BC,FileBlocks
    LD E,FILE_BLOCKS
    NextFile:
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    BIT IS_OPEN,[HL]
    JR Z,Skip
    INC HL
    LD A,[HL]
    CP [IX+DriveBlock::LETTER]
    SCF
    PUSH DE
    CALL Z,WriteFileOut
    POP DE
    JR NC,Done
    Skip:
    LD HL,FILE_BLOCK_SIZE
    ADD HL,BC
    LD B,H
    LD C,L
    DEC E
    JR NZ,NextFile
    SCF
    Done:
    POP BC
    RET
.endproc

;; Takes the record in a sector back from the files that use it, before the sector's buffer gets another one.
;; In: D = the drive's letter, HL = the sector's number
;; Out: carry = set if it worked; or else A = the error
.proc ReturnRecord
    LD BC,FileBlocks
    LD E,FILE_BLOCKS
    NextFile:
    PUSH HL
    PUSH DE
    LD A,D
    EX DE,HL
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    BIT IS_OPEN,[HL]
    JR Z,Skip
    INC HL
    CP [HL]
    JR NZ,Skip
    INC HL
    BIT HAS_RECORD,[HL]
    JR Z,Skip
    LD HL,FileBlock::SECTOR
    ADD HL,BC
    LD A,E
    CP [HL]
    JR NZ,Skip
    INC HL
    LD A,D
    CP [HL]
    JR NZ,Skip
    CALL LogInFile
    CALL C,ReturnFileRecord
    JR NC,Done
    Skip:
    LD HL,FILE_BLOCK_SIZE
    ADD HL,BC
    LD B,H
    LD C,L
    SCF
    Done:
    POP DE
    POP HL
    RET NC
    DEC E
    JR NZ,NextFile
    RET
.endproc

;; Opens a file, or makes a new one.
;;
;; E says what to do with a file of that name: 0 for an error, 1 to open it and read its header, 2 to open it without, 3
;; to rename it to `.BAK` and do what D says, 4 to delete it and do that. D is for a name without a file: 0 for an
;; error, 1 for a new file with a header, 2 for one without.
;; In: B = the file's number, C = <FileBlock::ACCESS>, D and E as above, HL = the name
;; Out: carry = set if it worked, with zero = set for a new file; or else A = the error
.proc OpenFile
    PUSH DE
    PUSH BC
    CALL GetNewFile
    CALL C,ReadFileName
    CALL C,LogInFile
    POP HL
    POP DE
    RET NC
    PUSH DE
    LD A,L
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    LD [HL],A
    CALL TestAccess
    LD HL,IsSameFile
    CALL C,ScanDirectory
    POP DE
    RET NC
    JR NZ,TestCreate                    ; there is none

    ; There is one.
    LD A,E
    OR A
    LD A,DosError::FILE_EXISTS
    RET Z
    DEC E
    JR NZ,TestOpen
    CALL FindFirstEntry
    CALL C,ReadHeader
    JR Opened
    TestOpen:
    DEC E
    JR NZ,TestRename
    CALL FindFirstEntry
    CALL C,FindFileEnd
    JR Opened
    TestRename:
    PUSH DE
    DEC E
    JR NZ,TestDelete
    CALL PrepareBackup
    CALL C,RenameNamed
    JR Replaced
    TestDelete:
    OR A
    LD A,DosError::BAD_PARAMETER
    DEC E
    CALL Z,DeleteNamed
    Replaced:
    POP DE
    RET NC
    TestCreate:
    LD A,D
    OR A
    LD A,DosError::NO_FILE
    RET Z
    DEC D
    JR NZ,TestNoHeader
    CALL CreateFile
    CALL C,MakeHeader
    JR Created
    TestNoHeader:
    OR A
    LD A,DosError::BAD_PARAMETER
    DEC D
    CALL Z,CreateFile
    Created:
    RET NC
    XOR A                               ; zero = set
    SCF
    JR MarkOpen
    Opened:
    RET NC
    SBC A,A                             ; zero = clear, carry = set
.endproc

;; Makes the file open.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Keeps: AF, BC, DE, IX
.proc MarkOpen
    PUSH AF
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    SET IS_OPEN,[HL]
    INC [IX+DriveBlock::OPEN_FILES]
    POP AF
    RET
.endproc

;; Makes the first entry of a new file.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::FILE_IN_USE> if it isn't open for writing, <DosError::DIRECTORY_FULL>, or a disk's error
.proc CreateFile
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    LD A,[HL]
    RRA
    RRA                                 ; bit 1, <WRITES>
    LD A,DosError::FILE_IN_USE
    CALL C,TestWritable
    LD HL,0
    CALL C,ReadOrMakeEntry
    RET NC
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    SET ENTRY_CHANGED,[HL]
    SCF
    RET
.endproc

;; Reads the first entry of a file, and tests that the disk can be written if the file is open for that.
;;
;; The file's attribute `P` should count too, but <TestReadOnly> gets the address of <FileBlock::ACCESS> here, not the
;; entry's. So it looks at <FileBlock::RECORD>, which is 0, and a read-only file can be opened for writing.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::NO_FILE>, or a disk's error
.proc FindFirstEntry
    CALL FindEntry
    JR NC,NotFound
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    BIT WRITES,[HL]
    SCF
    RET Z
    CALL TestReadOnly
    CALL C,TestWritable
    RET
    NotFound:
    CP DosError::END_OF_FILE
    SCF
    CCF
    RET NZ
    LD A,DosError::NO_FILE
    RET
.endproc

;; Makes the name with `.BAK` in <NameBlock>, and deletes the file that has it.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC
.proc PrepareBackup
    PUSH BC
    LD H,B
    LD L,C
    LD DE,NameBlock
    LD BC,FILE_BLOCK_SIZE
    LDIR
    POP BC
    LD A,'B'
    LD [NameBlock+FileBlock::TYPE],A
    LD HL,'K'<<8|'A'
    LD [NameBlock+FileBlock::TYPE+1],HL
    PUSH BC
    LD BC,NameBlock
    CALL DeleteNamed
    POP BC
    RET C
    CP DosError::NO_FILE
    SCF
    RET Z
    OR A
    RET
.endproc

;; Opens a drive as one file, which has its sectors from the first one to the end of the last block.
;; In: A = the drive's letter, B = the file's number, C = <FileBlock::ACCESS>
;; Out: carry = set if it worked; or else A = the error
.proc OpenDrive
    CALL MakeCapital
    LD D,A
    LD E,C
    CALL GetNewFile
    RET NC
    LD A,WHOLE_DRIVE
    LD [BC],A
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    LD A,D
    CALL FindDriveBlock
    CALL C,TestAccess
    RET NC

    ; The end is after the last block.
    LD E,[IX+DriveBlock::LAST_BLOCK]
    LD D,[IX+DriveBlock::LAST_BLOCK+1]
    INC DE
    LD A,[IX+DriveBlock::BLOCK_SHIFT]
    CALL ShiftLeft
    CALL GetRecordSector                ; DE = the sector's number
    SLA E                               ; times 2, for its bytes divided by 256
    RL D
    LD HL,FileBlock::END+1
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    SCF
    JP MarkOpen
.endproc

;; Closes a file.
;; In: B = the file's number
;; Out: carry = set if it worked; or else A = the error, and the file is still open
.proc CloseFile
    CALL GetOpenFile
    CALL C,LogInFile
    CALL C,WriteFileOut
    RET NC
    JR AbandonFile::MarkClosed
.endproc

;; Writes what a file has that isn't on the disk yet: its header, its data and its entry in the directory.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, IX
.proc WriteFileOut
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    BIT WRITES,[HL]
    SCF
    RET Z
    CALL WriteHeader
    CALL C,ReturnFileRecord
    CALL C,WriteDriveSectors
    CALL C,WriteEntry
    RET
.endproc

;; Closes a file without writing what isn't on the disk yet.
;; In: B = the file's number
;; Out: carry = set if it worked; or else A = the error
.proc AbandonFile
    CALL GetOpenFile
    CALL C,LogInFile
    RET NC
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    BIT WRITES,[HL]
    JR Z,MarkClosed
    INC HL
    INC HL
    BIT ENTRY_IS_NEW,[HL]
    JR Z,DropBuffers
    CALL ReleaseEntry
    CALL FreeFileBlocks
    DropBuffers:
    CALL DropFile
    MarkClosed:
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    LD [HL],0
    DEC [IX+DriveBlock::OPEN_FILES]
    CALL Z,LogOut                       ; no file is open on the drive
    SCF
    RET
.endproc
