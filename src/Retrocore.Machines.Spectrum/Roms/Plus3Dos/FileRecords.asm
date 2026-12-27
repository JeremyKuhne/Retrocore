; retrocore: style=strict

;; From a record of a file to its sector in the cache.

;; Has a file use no record any more. If it has changed the sector, the cache notes that.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
.proc ReturnFileRecord
    PUSH HL
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    BIT HAS_RECORD,[HL]
    JR Z,Clear
    BIT SECTOR_CHANGED,[HL]
    JR Z,Clear
    PUSH HL
    PUSH DE
    LD HL,FileBlock::SECTOR
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    CALL NoteSectorChanged
    POP DE
    POP HL
    JR NC,Done
    Clear:
    LD A,[HL]
    AND ~(1<<HAS_RECORD|1<<SECTOR_CHANGED|1<<RECORD_IS_THERE) & $FF
    LD [HL],A
    SCF
    Done:
    POP HL
    RET
.endproc

;; Gets the record at the place in a file, which can be a new one.
;; In: BC = the <FileBlock>
;; Out: carry = set if it worked, with <FileBlock::ADDRESS> and <FileBlock::PAGE> = where it is; or else A = the error
;; Keeps: BC
.proc GetRecordToWrite
    LD A,[BC]
    CP WHOLE_DRIVE
    LD HL,SelectRecordToWrite
    JR NZ,GetRecordToRead::Get
    LD HL,GetDriveSector
    JR GetRecordToRead::Get
.endproc

;; Finds a record of a file to be written, for <GetRecordToRead>.
;; In: BC = the <FileBlock>, DE = the record's number, IX = the <DriveBlock>
;; Out: carry = set if it worked, with DE = the sector, A = the page, HL = the address; or else A = the error
.proc SelectRecordToWrite
    PUSH DE
    CALL SelectEntryToWrite
    POP DE
    CALL C,GetSectorToWrite
    RET NC
    PUSH HL
    PUSH DE
    PUSH AF
    CALL GetFileRecord
    CALL TestRecord
    CALL NC,SetLastRecord               ; it is after the entry's last one
    POP AF
    POP DE
    POP HL
    RET
.endproc

;; Finds a record of a file to be read, for <GetRecordToRead>.
;; In: BC = the <FileBlock>, DE = the record's number, IX = the <DriveBlock>
;; Out: carry = set if it worked, with DE = the sector, A = the page, HL = the address; or else A = the error
.proc SelectRecordToRead
    PUSH DE
    CALL SelectEntry
    POP DE
    CALL C,GetSectorToRead
    RET
.endproc

;; Gets the record at the place in a file.
;; In: BC = the <FileBlock>
;; Out: carry = set if it worked, with <FileBlock::ADDRESS> and <FileBlock::PAGE> = where it is; or else A = the error
;; Keeps: BC
;; Errors: <DosError::END_OF_FILE>, <DosError::FILE_TOO_BIG>, <DosError::MISSING_EXTENT>, or a disk's error
.proc GetRecordToRead
    LD A,[BC]
    CP WHOLE_DRIVE
    LD HL,SelectRecordToRead
    JR NZ,Get
    LD HL,GetDriveSector

    ; HL is the routine that finds the record.
    Get:
    CALL GetPositionRecord
    RET NC
    PUSH HL
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    BIT HAS_RECORD,[HL]
    POP HL
    JR Z,Change
    PUSH HL
    EX DE,HL
    CALL GetFileRecord
    EX DE,HL
    OR A
    SBC HL,DE
    POP HL
    JR Z,Done                           ; it has that one already
    Change:
    CALL LogInFile
    CALL C,ReturnFileRecord
    RET NC
    PUSH HL
    LD HL,FileBlock::RECORD
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    CALL GetFileRecord
    CALL CallRoutine
    RET NC
    PUSH HL
    LD HL,FileBlock::SECTOR
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    POP DE
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],A
    Done:
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    LD A,[HL]
    OR 1<<RECORD_IS_THERE|1<<HAS_RECORD
    LD [HL],A
    SCF
    RET
.endproc

;; Gives the number of the record that a file has in the cache.
;; In: BC = the <FileBlock>
;; Out: DE = the number
;; Keeps: A, BC, HL, IX
.proc GetFileRecord
    PUSH HL
    LD HL,FileBlock::RECORD
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    RET
.endproc

;; Gives the number of the record at the place in a file.
;; In: BC = the <FileBlock>
;; Out: carry = set if there can be one, with DE = the number; or else A = the error
;; Keeps: BC, HL, IX
;; Errors: <DosError::FILE_TOO_BIG>
.proc GetPositionRecord
    PUSH HL
    LD HL,FileBlock::POSITION
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    ADD A,A
    ADC HL,HL                           ; the place divided by 128
    EX DE,HL
    CCF
    LD A,DosError::FILE_TOO_BIG
    POP HL
    RET
.endproc

;; Gets a record's sector for writing, with a new block if the entry has none there.
;; In: BC = the <FileBlock>, DE = the record's number, IX = the <DriveBlock>
;; Out: carry = set if it worked, with DE = the sector, A = the page, HL = the record's address; or else A = the error
.proc GetSectorToWrite
    PUSH DE
    CALL GetBlock

    ; The place in the block goes on the stack; HL is the block, or the place for it.
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    JR C,HasBlock
    CALL GetFreeBlock
    JR NC,GetSector
    LD [HL],E
    LD A,[IX+DriveBlock::LAST_BLOCK+1]
    OR A
    JR Z,NewBlock
    INC HL
    LD [HL],D
    NewBlock:
    EX DE,HL
    JR HaveBlock
    HasBlock:
    LD A,E
    AND 3
    SCF
    CALL Z,TestRecord                   ; the first record of a sector: is it after the file's end?
    HaveBlock:
    SBC A,A                             ; zero = set if there is nothing to read
    SCF
    GetSector:
    POP DE
    CALL C,GetBlockSector
    PUSH HL
    CALL C,ReadOrMakeSector
    JR GetSectorToRead::AddPlace
.endproc

;; Reads a sector, or makes a new one in the cache.
;; In: zero = set for a new one, DE = the sector's number, IX = the <DriveBlock>
;; Out: carry = set if it worked, with A = the page, HL = the address; or else A = the error
.proc ReadOrMakeSector
    JP Z,MakeCachedSector
    JP ReadCachedSector
.endproc

;; Gets a record's sector for reading.
;; In: BC = the <FileBlock>, DE = the record's number, IX = the <DriveBlock>
;; Out: carry = set if it worked, with DE = the sector, A = the page, HL = the record's address; or else A = the error
.proc GetSectorToRead
    PUSH DE
    CALL GetBlock

    ; The place in the block goes on the stack; HL is the block.
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    CALL C,TestRecord
    POP DE
    CALL C,GetBlockSector
    Read:
    PUSH HL
    CALL C,ReadCachedSector
    AddPlace:
    EX DE,HL
    EX [SP],HL
    PUSH AF
    ADD HL,DE
    POP AF
    POP DE
    RET
.endproc

;; Works out which sector has a place in a block.
;; In: HL = the block, DE = the place in it, IX = the <DriveBlock>
;; Out: DE = the sector's number, HL = the place in the sector
;; Keeps: AF, BC, IX
.proc GetBlockSector
    PUSH BC
    PUSH AF
    EX DE,HL
    LD A,[IX+DriveBlock::BLOCK_SHIFT]
    CALL ShiftLeft                      ; the block's first record
    CALL GetRecordSector
    EX DE,HL
    LD B,D
    LD A,D
    AND 1
    LD D,A
    EX DE,HL
    XOR B
    RRCA                                ; the place divided by 512
    ADD A,E
    LD E,A
    ADC A,D
    SUB E
    LD D,A
    POP AF
    POP BC
    RET
.endproc

;; Finds the block of a record in a file's entry.
;; In: BC = the <FileBlock>, DE = the record's number, IX = the <DriveBlock>
;; Out: carry = set if there is one, with HL = its number; or else A = <DosError::END_OF_FILE>, HL = the place for the
;; number; DE = the record's place in the block
;; Keeps: BC, IX
.proc GetBlock
    PUSH BC
    LD H,B
    LD L,C
    LD A,[IX+DriveBlock::BLOCK_MASK]
    AND E
    RRA
    LD B,A
    LD A,0
    RRA
    LD C,A                              ; BC = the place in the block: the record in it, times 128
    LD A,[IX+DriveBlock::BLOCK_SHIFT]
    CALL ShiftRight

    ; Which of the entry's blocks is it? Those of more than 256 blocks have eight numbers of two bytes.
    LD D,0
    LD A,[IX+DriveBlock::LAST_BLOCK+1]
    OR A
    LD A,E
    JR Z,OneByte
    AND 7
    ADD A,A
    ADD A,FileBlock::BLOCKS+1
    LD E,A
    ADD HL,DE
    LD D,[HL]
    DEC HL
    JR HaveNumber
    OneByte:
    AND 15
    ADD A,FileBlock::BLOCKS
    LD E,A
    ADD HL,DE
    HaveNumber:
    LD E,[HL]
    LD A,D
    OR E
    LD A,DosError::END_OF_FILE
    JR Z,Done
    EX DE,HL
    SCF
    Done:
    LD D,B
    LD E,C
    POP BC
    RET
.endproc

;; Makes a record the last one of a file's entry.
;; In: BC = the <FileBlock>, DE = the record's number
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
.proc SetLastRecord
    PUSH HL
    LD A,E
    AND RECORD_SIZE-1
    INC A
    LD HL,FileBlock::RECORDS
    ADD HL,BC
    LD [HL],A
    LD A,E
    RLA
    LD A,D
    RLA
    AND EXTENT_BITS
    DEC HL
    DEC HL
    DEC HL
    LD [HL],A
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    SET ENTRY_CHANGED,[HL]
    SCF
    POP HL
    RET
.endproc

;; Tests whether a record is before the end of a file's entry.
;; In: BC = the <FileBlock>, DE = the record's number
;; Out: carry = set if it is; or else A = the error
;; Keeps: BC, DE, HL, IX
;; Errors: <DosError::END_OF_FILE>, or <DosError::FILE_TOO_BIG> if the entry ends after 65536 records
.proc TestRecord
    PUSH DE
    PUSH HL
    CALL GetEntryEnd
    OR A
    LD A,DosError::FILE_TOO_BIG
    JR NZ,Done
    EX DE,HL
    SBC HL,DE
    LD A,DosError::END_OF_FILE
    Done:
    POP HL
    POP DE
    RET
.endproc

;; Works out the number of the record after an entry's last one.
;; In: BC = the entry
;; Out: A, HL = the number
;; Keeps: BC, DE, IX
.proc GetEntryEnd
    PUSH DE
    LD HL,FileBlock::EXTENT
    ADD HL,BC
    LD D,[HL]
    LD E,0
    SRL D
    RR E                                ; the extent times 128
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    OR A
    JP P,HaveRecords
    LD A,RECORD_SIZE
    HaveRecords:
    ADD A,E
    LD E,A
    ADC A,D
    SUB E
    DEC HL
    LD L,[HL]
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL                           ; the module times 4096
    ADD A,L
    LD D,A
    ADC A,H
    SUB D
    EX DE,HL
    POP DE
    RET
.endproc

;; Finds a record of a drive that is open as one file, for <GetRecordToRead>.
;; In: BC = the <FileBlock>, DE = the record's number, IX = the <DriveBlock>
;; Out: carry = set if it worked, with DE = the sector, A = the page, HL = the address; or else A = the error
.proc GetDriveSector
    LD A,E
    AND 3
    LD H,A
    LD L,0
    SRL H
    RR L                                ; HL = the record's place in the sector
    LD A,2
    CALL ShiftRight
    PUSH HL
    PUSH DE

    ; Is it before the sector after the last block?
    EX DE,HL
    LD A,[IX+DriveBlock::BLOCK_SHIFT]
    LD E,[IX+DriveBlock::LAST_BLOCK]
    LD D,[IX+DriveBlock::LAST_BLOCK+1]
    INC DE
    CALL ShiftLeft
    CALL GetRecordSector
    OR A
    SBC HL,DE
    POP DE
    POP HL
    LD A,DosError::END_OF_FILE
    JP GetSectorToRead::Read
    .res $1530 - *                      ; not used
.endproc
