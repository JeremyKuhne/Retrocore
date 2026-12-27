; retrocore: style=strict

;; The directory of a disk, which is that of CP/M: entries of 32 bytes, each with the blocks of 16K of a file or more.

;; Has the directory of a file's drive read, if it isn't yet.
;; In: BC = the <FileBlock>
;; Out: carry = set if it worked, with IX = the <DriveBlock>; or else A = the error
;; Keeps: BC, DE, HL
.proc LogInFile
    PUSH HL
    LD HL,FileBlock::DRIVE
    ADD HL,BC
    LD A,[HL]
    POP HL
.endproc

;; Has the directory of a drive read, if it isn't yet, and works out which blocks and entries are free.
;; In: A = the drive's letter
;; Out: carry = set if it worked, with IX = the <DriveBlock>; or else A = the error
;; Keeps: BC, DE, HL
.proc LogInDrive
    CALL CheckDrive
    RET NC
    BIT LOGGED_IN,[IX+DriveBlock::STATE]
    SCF
    RET NZ
    PUSH HL
    PUSH DE
    PUSH BC
    CALL ClearBlockMap
    SET LOGGING_IN,[IX+DriveBlock::STATE]
    XOR A
    LD [IX+DriveBlock::FREE_ENTRIES],A
    LD [IX+DriveBlock::FREE_ENTRIES+1],A
    CALL UseWholeDirectory
    LD BC,0
    LD HL,CountEntry
    CALL ScanDirectory
    LD [IX+DriveBlock::TOP_ENTRY],C     ; the highest entry in use
    LD [IX+DriveBlock::TOP_ENTRY+1],B
    POP BC
    POP DE
    POP HL
    RET NC
    SET LOGGED_IN,[IX+DriveBlock::STATE]
    RES LOGGING_IN,[IX+DriveBlock::STATE]
    RET
.endproc

;; Counts an entry of the directory, for <ScanDirectory>.
;; In: HL = the entry, DE = its number, BC = the highest entry in use before it
;; Out: BC = the highest entry in use, carry = set and zero = clear to go on
.proc CountEntry
    CALL CountOrMark
    SCF
    SBC A,A
    RET
.endproc

;; Counts a free entry, or marks the blocks of one that is in use.
;; In: HL = the entry, DE = its number, BC = the highest entry in use before it
;; Out: BC = the highest entry in use
.proc CountOrMark
    LD A,[HL]
    CP NO_ENTRY_USER
    JP Z,AddFreeEntry
    LD B,D
    LD C,E
    LD A,$FF
    JP MarkEntryBlocks
.endproc

;; Makes the directory's last entry the last one that is looked at.
;; In: IX = the <DriveBlock>
;; Keeps: BC, DE, HL, IX
.proc UseWholeDirectory
    LD A,[IX+DriveBlock::LAST_ENTRY]
    LD [IX+DriveBlock::TOP_ENTRY],A
    LD A,[IX+DriveBlock::LAST_ENTRY+1]
    LD [IX+DriveBlock::TOP_ENTRY+1],A
    RET
.endproc

;; Gets the entry for a record that is there.
;; In: BC = the <FileBlock>, DE = the record's number, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::END_OF_FILE>, <DosError::MISSING_EXTENT>, or a disk's error
.proc SelectEntry
    CALL GetExtent
    RET C
    PUSH HL
    CALL WriteEntry
    POP HL
    RET NC
.endproc

;; Gets an entry from the directory.
;; In: BC = the <FileBlock>, H = <FileBlock::EXTENT>, L = <FileBlock::MODULE>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error, with <NO_ENTRY> set
;; Errors: <DosError::END_OF_FILE> if there is none, or a disk's error
.proc ReadEntry
    EX DE,HL
    LD HL,FileBlock::EXTENT
    ADD HL,BC
    LD [HL],D
    INC HL
    INC HL
    LD [HL],E
    LD E,17
    XOR A
    Clear:
    INC HL
    LD [HL],A
    DEC E
    JR NZ,Clear
    CALL FindEntry
    RET C
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    SET NO_ENTRY,[HL]
    OR A
    RET
.endproc

;; Gets the entry for a record that is to be written, or a new one.
;; In: BC = the <FileBlock>, DE = the record's number, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::DIRECTORY_FULL>, <DosError::MISSING_EXTENT>, or a disk's error
.proc SelectEntryToWrite
    CALL GetExtent
    JR NC,Other
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    BIT NO_ENTRY,[HL]
    JP NZ,KeepEntry
    SCF
    RET
    Other:
    PUSH HL
    CALL WriteEntry
    POP HL
    RET NC
.endproc

;; Gets an entry from the directory, or makes a new one.
;; In: BC = the <FileBlock>, H = <FileBlock::EXTENT>, L = <FileBlock::MODULE>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::DIRECTORY_FULL>, or a disk's error
.proc ReadOrMakeEntry
    CALL ReadEntry
    RET C
    CP DosError::END_OF_FILE
    SCF
    CCF
    RET NZ
    JP KeepEntry
.endproc

;; Writes a file's entry to the directory if it has changed.
;;
;; An error of <StoreEntry> or <WriteDriveSectors> isn't passed on: carry is set all the same, and the entry counts as
;; written.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC
;; Errors: <DosError::MISSING_EXTENT>, or a disk's error in the search
.proc WriteEntry
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    LD A,[HL]
    AND ENTRY_STATE_MASK
    SCF
    RET Z
    CP 1<<ENTRY_IS_NEW                  ; new, and not used
    JP Z,ReleaseEntry
    AND 1<<ENTRY_IS_NEW
    JR NZ,NewEntry

    ; An old one.
    LD HL,IsSameEntry
    CALL ScanDirectory
    RET NC
    LD A,DosError::MISSING_EXTENT
    CCF
    RET NZ
    JR Store
    NewEntry:
    CALL FindFreeEntry
    RET NC
    PUSH HL
    PUSH DE
    PUSH BC
    CALL FindTimes
    JR NZ,HaveEntry                     ; there are no times on this disk
    LD B,10
    ClearTimes:
    LD [HL],0
    INC HL
    DJNZ ClearTimes
    HaveEntry:
    POP BC
    POP DE
    POP HL
    Store:
    PUSH DE
    PUSH BC
    EX DE,HL
    LD H,B
    LD L,C
    LD BC,ENTRY_SIZE
    LDIR
    POP BC
    POP DE
    CALL StoreEntry
    CALL C,WriteDriveSectors
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    RES ENTRY_CHANGED,[HL]
    SCF
    RET
.endproc

;; Works out which entry has a record, and whether it is the one that the file has now.
;; In: BC = the <FileBlock>, DE = the record's number, IX = the <DriveBlock>
;; Out: H = <FileBlock::EXTENT>, L = <FileBlock::MODULE>, carry = set if it is that one
;; Keeps: BC, DE, IX
.proc GetExtent
    PUSH BC
    LD A,[IX+DriveBlock::EXTENT_MASK]
    CPL
    AND EXTENT_BITS
    LD B,A
    LD A,D
    RRA
    RRA
    RRA
    RRA
    AND $0F
    LD L,A                              ; the number divided by 4096
    LD A,E
    ADD A,A                             ; 128 records are an extent, 32 extents a module
    LD A,D
    ADC A,A
    AND B                               ; without those that the entry has too
    LD H,A
    LD A,B                              ; the same mask for the comparison
    POP BC
    PUSH HL
    PUSH DE
    PUSH BC
    EX DE,HL
    LD HL,FileBlock::MODULE
    ADD HL,BC
    LD B,A
    LD A,[HL]
    XOR E
    JR NZ,Done
    DEC HL
    DEC HL
    LD A,[HL]
    XOR D
    AND B
    JR NZ,Done
    SCF
    Done:
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Copies a file's entry from the directory.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC
;; Errors: <DosError::END_OF_FILE> if there is none, or a disk's error
.proc FindEntry
    LD HL,IsSameEntry
    CALL ScanDirectory
    RET NC
    CCF
    LD A,DosError::END_OF_FILE
    RET NZ
    PUSH BC
    LD D,B
    LD E,C
    LD BC,ENTRY_SIZE
    LDIR
    POP BC
    SCF
    RET
.endproc

;; Compares an entry's user area, name, extent and module, for <ScanDirectory>. $FF for the extent or the module is any.
;; In: BC = the <FileBlock>, HL = the entry, IX = the <DriveBlock>
;; Out: carry = set, zero = set if they are the same
;; Keeps: BC, DE, HL, IX
.proc IsSameEntry
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,[BC]
    XOR [HL]
    CALL Z,CompareNames                 ; DE and HL go to the extent
    JR NZ,Done
    LD A,[DE]
    INC A
    JR Z,SameExtent
    LD A,[IX+DriveBlock::EXTENT_MASK]
    CPL                                 ; without the bits that one entry has together
    LD B,A
    LD A,[DE]
    XOR [HL]
    AND B
    JR NZ,Done
    SameExtent:
    INC DE
    INC HL
    INC DE
    INC HL
    LD A,[DE]
    CP $FF
    JR Z,Done
    XOR [HL]
    Done:
    JR IsSameFile::Done
.endproc

;; Compares an entry's user area and name, for <ScanDirectory>. An entry with the file's password counts too.
;; In: BC = the <FileBlock>, HL = the entry
;; Out: carry = set, zero = set if they are the same
;; Keeps: BC, DE, HL, IX
.proc IsSameFileOrPassword
    LD A,[BC]
    XOR [HL]
    AND ~PASSWORD_BIT & $FF
    JR IsSameFile::CompareRest
.endproc

;; Compares an entry's user area and name, for <ScanDirectory>.
;; In: BC = the <FileBlock>, HL = the entry
;; Out: carry = set, zero = set if they are the same
;; Keeps: BC, DE, HL, IX
.proc IsSameFile
    LD A,[BC]
    XOR [HL]
    CompareRest:
    PUSH HL
    PUSH DE
    PUSH BC
    CALL Z,CompareNames
    Done:
    POP BC
    POP DE
    POP HL
    SCF
    RET
.endproc

;; Compares two names, without their attributes. `?` in the first one is any character.
;; In: BC = the first one's <FileBlock>, HL = the second's entry
;; Out: zero = set if they are the same, with DE and HL = their extents
;; Keeps: BC, IX
.proc CompareNames
    PUSH BC
    LD D,B
    LD E,C
    INC DE
    INC HL
    LD B,NAME_SIZE
    NextLetter:
    LD A,[DE]
    CP '?'
    JR Z,Same
    XOR [HL]
    AND $7F
    JR NZ,Done
    Same:
    INC DE
    INC HL
    DJNZ NextLetter
    Done:
    POP BC
    RET
.endproc

;; Calls a routine for each entry of a directory, up to the last one in use.
;;
;; The routine gets the entry at HL, <EntryBuffer>, its number in DE, the <DriveBlock> in IX, and in BC what it had
;; there the time before. It returns carry = set and zero = clear to go on. What it returns otherwise ends the scan.
;; In: HL = the routine, BC = what it gets, IX = the <DriveBlock>
;; Out: carry = set and zero = clear at the directory's end, or what the routine returned, with HL = <EntryBuffer>; or
;; carry = clear and A = the error if a sector can't be read; DE = the entry's number, BC = what the routine had
.proc ScanDirectory
    LD [EntryRoutine],HL
    CALL DropOldDirectory
    LD DE,0
    PUSH AF
    NextEntry:
    LD A,E
    AND DIRECTORY_SECTOR_MASK
    JR NZ,HaveSector
    POP AF
    CALL ReadDirectorySector
    RET NC                              ; A = the page, HL = the address
    PUSH AF
    HaveSector:
    POP AF
    PUSH AF
    PUSH HL
    PUSH IX
    PUSH DE
    PUSH BC
    LD C,A
    LD B,7
    LD A,E
    CALL GetEntryAddress
    CALL CopyBetweenPages
    POP BC
    POP DE
    POP IX
    PUSH DE
    CALL CallEntryRoutine
    POP DE
    POP HL
    JR NC,Done
    JR Z,Done
    CALL GoToNextEntry
    JR NC,NextEntry
    Done:
    LD HL,EntryBuffer
    INC SP
    INC SP
    RET
.endproc

;; Goes to <EntryRoutine> with <EntryBuffer>.
;; Out: HL = the entry
.proc CallEntryRoutine
    LD HL,[EntryRoutine]
    PUSH HL
    LD HL,EntryBuffer
    RET
.endproc

;; Goes to the next entry of the directory.
;; In: DE = the number, IX = the <DriveBlock>
;; Out: DE = the next one, carry = set, with zero = clear, if it is after the last one in use
;; Keeps: BC, HL, IX
.proc GoToNextEntry
    INC DE
    LD A,[IX+DriveBlock::TOP_ENTRY]
    SUB E
    LD A,[IX+DriveBlock::TOP_ENTRY+1]
    SBC A,D
    RET
.endproc

;; Reads a sector of the directory. If its sum has changed, the disk is another one.
;; In: DE = an entry's number, IX = the <DriveBlock>
;; Out: carry = set if it worked, with A = the page, HL = the address; or else A = the error
;; Keeps: BC, DE, IX
;; Errors: <DosError::DISK_CHANGED>, or another of the disk's
.proc ReadDirectorySector
    PUSH BC
    PUSH DE
    LD A,2                              ; four entries are a record
    CALL ShiftRight
    CALL GetRecordSector
    Read:
    CALL ReadCachedSector
    JR NC,Done
    LD B,A
    PUSH HL
    CALL SumDirectorySector
    JR C,HaveAnswer
    BIT LOGGING_IN,[IX+DriveBlock::STATE]
    JR Z,CompareSum
    LD [HL],A
    CompareSum:
    CP [HL]
    SCF
    JR Z,HaveAnswer
    CALL DropUnchanged
    LD A,DosError::DISK_CHANGED
    CALL AskToRetry
    JR NZ,HaveAnswer
    POP HL
    JR Read
    HaveAnswer:
    POP HL
    JR NC,Done
    LD A,B
    Done:
    POP DE
    POP BC
    RET
.endproc

;; Writes <EntryBuffer> to the directory's sector in the cache.
;; In: DE = the entry's number, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
.proc StoreEntry
    PUSH HL
    PUSH DE
    PUSH BC
    LD C,E
    LD A,2
    CALL ShiftRight
    CALL GetRecordSector
    PUSH BC
    LD BC,DIRECTORY_OWNER
    CALL NoteSectorChanged
    POP BC
    JR NC,Done
    LD B,A
    PUSH IX
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,C
    CALL GetEntryAddress
    EX DE,HL
    LD C,7
    CALL CopyBetweenPages
    POP BC
    POP DE
    POP HL
    POP IX
    CALL SumDirectorySector
    JR C,Done
    LD [HL],A                           ; the new sum
    SCF
    Done:
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Gives an entry's address in its sector, and the buffer for it.
;; In: A = the entry's number, HL = the sector
;; Out: HL = the entry, DE = <EntryBuffer>, IX = <ENTRY_SIZE>
;; Keeps: BC
.proc GetEntryAddress
    AND DIRECTORY_SECTOR_MASK
    JR Z,HaveEntry
    LD DE,ENTRY_SIZE
    Next:
    ADD HL,DE
    DEC A
    JR NZ,Next
    HaveEntry:
    LD DE,EntryBuffer
    LD IX,ENTRY_SIZE
    RET
.endproc
