; retrocore: style=strict

;; The directory's sums, the map of a disk's blocks, and new entries.

;; Adds up a sector of the directory, if it is one with a sum.
;; In: DE = the sector's number, B = the page, HL = the address, IX = the <DriveBlock>
;; Out: carry = clear if it has a sum, with A = the sum, HL = the place of the one that it had; carry = set if it has
;; none
;; Keeps: BC, DE, IX
.proc SumDirectorySector
    PUSH HL
    PUSH DE

    ; Is the sector before the last one with a sum?
    EX DE,HL
    LD E,[IX+DriveBlock::CHECKSUM_SIZE]
    LD A,[IX+DriveBlock::CHECKSUM_SIZE+1]
    AND ~(1<<FIXED_DISK) & $FF
    LD D,A
    CALL GetRecordSector
    SBC HL,DE
    CCF
    POP DE
    POP HL
    RET C
    PUSH BC
    LD A,B
    CALL SelectPage
    PUSH AF
    XOR A
    LD BC,2                             ; B = 0: 2 times 256 bytes
    Next:
    ADD A,[HL]
    INC HL
    DJNZ Next
    DEC C
    JR NZ,Next
    LD B,A
    POP AF
    CALL SelectPage

    ; The sums start with the directory's first sector.
    LD L,[IX+DriveBlock::CHECKSUMS]
    LD H,[IX+DriveBlock::CHECKSUMS+1]
    ADD HL,DE
    PUSH DE
    LD DE,DosRomStart
    CALL GetRecordSector
    OR A
    SBC HL,DE
    POP DE
    LD A,B
    OR A
    POP BC
    RET
.endproc

;; Tests whether a file can be changed.
;; In: HL = its entry
;; Out: carry = set if it can; or else A = the error
;; Keeps: BC, DE, HL, IX
;; Errors: <DosError::READ_ONLY_FILE>
.proc TestReadOnly
    PUSH DE
    EX DE,HL
    LD HL,FileBlock::TYPE
    ADD HL,DE
    LD A,[HL]
    ADD A,A                             ; the attribute `P`
    EX DE,HL
    POP DE
    CCF
    LD A,DosError::READ_ONLY_FILE
    RET
.endproc

;; Makes all blocks free but the directory's.
;; In: IX = the <DriveBlock>
;; Keeps: BC, IX
.proc ClearBlockMap
    CALL GetBlockMap
    LD A,3
    CALL ShiftRight
    INC DE
    PUSH HL
    Next:
    LD [HL],0
    INC HL
    DEC DE
    LD A,D
    OR E
    JR NZ,Next
    POP HL
    LD A,[IX+DriveBlock::DIRECTORY_BLOCKS]
    LD [HL],A
    INC HL
    LD A,[IX+DriveBlock::DIRECTORY_BLOCKS+1]
    LD [HL],A
    RET
.endproc

;; Makes a block free or used.
;; In: DE = the block, C = 0 for free, $FF for used, IX = the <DriveBlock>
;; Keeps: BC, DE, HL, IX
.proc MarkBlock
    PUSH BC
    PUSH HL
    PUSH DE
    LD A,3
    CALL ShiftRight
    PUSH DE
    CALL GetBlockMap
    POP DE
    ADD HL,DE
    POP DE
    LD A,E
    AND 7
    LD B,A
    LD A,1
    INC B
    Shift:
    RRCA
    DJNZ Shift
    LD B,A
    AND C                               ; the bit as it is to be
    LD C,A
    LD A,B
    CPL
    AND [HL]                            ; without the old one
    OR C
    LD [HL],A
    POP HL
    POP BC
    RET
.endproc

;; Finds a free block, and uses it.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if there is one, with DE = its number; or else A = the error
;; Keeps: BC, HL, IX
;; Errors: <DosError::DISK_FULL>
.proc GetFreeBlock
    PUSH HL
    PUSH BC
    CALL GetBlockMap
    NextByte:
    LD BC,8<<8|$80
    NextBit:
    LD A,[HL]
    AND C
    JR Z,Found
    RRC C
    LD A,D
    OR E
    LD A,DosError::DISK_FULL
    JR Z,Done
    DEC DE
    DJNZ NextBit
    INC HL
    JR NextByte
    Found:
    LD A,[HL]
    OR C
    LD [HL],A
    LD A,[IX+DriveBlock::LAST_BLOCK]
    SUB E                               ; the last block's number, less those that are left
    LD E,A
    LD A,[IX+DriveBlock::LAST_BLOCK+1]
    SBC A,D
    LD D,A
    POP BC
    PUSH BC
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    SET ENTRY_CHANGED,[HL]
    SCF
    Done:
    POP BC
    POP HL
    RET
.endproc

;; Makes the blocks of a file's entry free.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set
;; Keeps: BC, IX
.proc FreeFileBlocks
    LD H,B
    LD L,C
    XOR A
.endproc

;; Makes the blocks of an entry free or used. Only a file's entry has blocks.
;; In: A = 0 for free, $FF for used, HL = the entry, IX = the <DriveBlock>
;; Out: carry = set
;; Keeps: BC, IX
.proc MarkEntryBlocks
    PUSH BC
    LD C,A
    LD A,15                             ; the highest user area
    CP [HL]
    JR C,Done
    LD DE,FileBlock::BLOCKS
    ADD HL,DE
    LD B,16
    INC B
    JR Count
    NextBlock:
    LD E,[HL]
    INC HL
    LD A,[IX+DriveBlock::LAST_BLOCK+1]  ; more than 256 blocks have numbers of two bytes
    OR A
    LD D,A
    JR Z,HaveNumber
    DEC B
    LD D,[HL]
    INC HL
    HaveNumber:
    LD A,D
    OR E
    JR Z,Count
    PUSH HL
    LD A,[IX+DriveBlock::LAST_BLOCK]
    SUB E
    LD A,[IX+DriveBlock::LAST_BLOCK+1]
    SBC A,D
    CALL NC,MarkBlock                   ; if the disk has that block
    POP HL
    Count:
    DJNZ NextBlock
    Done:
    POP BC
    SCF
    RET
.endproc

;; Works out the size of an entry's blocks.
;; In: HL = the entry, IX = the <DriveBlock>
;; Out: HL = the size in K, carry = set
;; Keeps: BC, DE, IX
.proc GetEntrySize
    PUSH DE
    EX DE,HL
    LD A,[DE]
    CP 16
    LD HL,DosRomStart
    JR NC,HaveCount                     ; it isn't a file's
    LD HL,FileBlock::BLOCKS
    ADD HL,DE
    LD DE,16<<8
    NextBlock:
    LD A,[IX+DriveBlock::LAST_BLOCK+1]
    OR A
    LD A,[HL]
    INC HL
    JR Z,HaveNumber
    OR [HL]
    DEC D
    INC HL
    HaveNumber:
    OR A
    JR Z,Count
    INC E
    Count:
    DEC D
    JR NZ,NextBlock
    EX DE,HL                            ; HL = how many
    HaveCount:
    POP DE
.endproc

;; Works out the size of some blocks.
;; In: HL = how many, IX = the <DriveBlock>
;; Out: HL = the size in K, zero = set for 0, carry = set
;; Keeps: BC, DE, IX
.proc GetBlocksSize
    LD A,[IX+DriveBlock::BLOCK_SHIFT]
    DEC A                               ; a block of 1K has the shift 3
    DEC A
    Double:
    DEC A
    JR Z,Done
    ADD HL,HL
    JR Double
    Done:
    LD A,H
    OR L
    SCF
    RET
.endproc

;; Works out how much room a disk has left.
;; In: IX = the <DriveBlock>
;; Out: HL = the room in K, carry = set
.proc CountFreeSpace
    LD HL,DosRomStart
    PUSH HL
    CALL GetBlockMap
    NextByte:
    LD BC,8<<8|$80
    NextBit:
    LD A,[HL]
    AND C
    JR NZ,IsUsed
    EX [SP],HL
    INC HL
    EX [SP],HL
    IsUsed:
    RRC C
    LD A,D
    OR E
    JR Z,Done
    DEC DE
    DJNZ NextBit
    INC HL
    JR NextByte
    Done:
    POP HL
    JR GetBlocksSize
.endproc

;; Gives where the map of blocks is.
;; In: IX = the <DriveBlock>
;; Out: HL = the map, DE = the last block's number
;; Keeps: AF, BC, IX
.proc GetBlockMap
    LD L,[IX+DriveBlock::BLOCK_MAP]
    LD H,[IX+DriveBlock::BLOCK_MAP+1]
    LD E,[IX+DriveBlock::LAST_BLOCK]
    LD D,[IX+DriveBlock::LAST_BLOCK+1]
    RET
.endproc

;; Keeps a free entry of the directory for a file. Which one is worked out when it is written.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if there is one; or else A = the error
;; Keeps: BC, DE, IX
;; Errors: <DosError::DIRECTORY_FULL>
.proc KeepEntry
    LD A,[IX+DriveBlock::FREE_ENTRIES]
    OR [IX+DriveBlock::FREE_ENTRIES+1]
    LD A,DosError::DIRECTORY_FULL
    RET Z
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    SET ENTRY_IS_NEW,[HL]
    RES NO_ENTRY,[HL]
    LD A,[IX+DriveBlock::FREE_ENTRIES]
    SUB 1
    LD [IX+DriveBlock::FREE_ENTRIES],A
    JR NC,Done
    DEC [IX+DriveBlock::FREE_ENTRIES+1]
    Done:
    SCF
    RET
.endproc

;; Finds a free entry of the directory for one that was kept.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked, with HL = <EntryBuffer>, DE = the entry's number; or else A = the error
;; Keeps: BC, IX
;; Errors: <DosError::MISSING_EXTENT>, or a disk's error
.proc FindFreeEntry
    PUSH BC
    LD C,[IX+DriveBlock::TOP_ENTRY]
    LD B,[IX+DriveBlock::TOP_ENTRY+1]
    CALL UseWholeDirectory
    LD HL,IsFreeEntry
    CALL ScanDirectory
    JR NC,Done

    ; The entry isn't one that is only kept any more.
    EX [SP],HL                          ; HL = the <FileBlock>
    PUSH HL
    PUSH DE
    PUSH AF
    LD DE,$0022
    ADD HL,DE
    RES ENTRY_IS_NEW,[HL]
    POP AF
    POP DE
    POP HL
    EX [SP],HL
    JR NZ,NotFound
    EX DE,HL
    OR A
    SBC HL,BC
    ADD HL,BC
    EX DE,HL
    JR C,HaveTop
    LD B,D
    LD C,E
    HaveTop:
    LD [IX+DriveBlock::TOP_ENTRY],C
    LD [IX+DriveBlock::TOP_ENTRY+1],B
    SCF
    JR Done
    NotFound:
    CALL AddFreeEntry
    LD A,DosError::MISSING_EXTENT
    OR A
    Done:
    POP BC
    RET
.endproc

;; Tests whether an entry is free, for <ScanDirectory>.
;; In: HL = the entry
;; Out: carry = set, zero = set if it is
;; Keeps: BC, DE, HL, IX
.proc IsFreeEntry
    LD A,[HL]
    XOR NO_ENTRY_USER
    SCF
    RET
.endproc

;; Gives back an entry that was kept for a file.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set
;; Keeps: BC, DE, HL, IX
.proc ReleaseEntry
    PUSH HL
    LD HL,FileBlock::FLAGS
    ADD HL,BC
    RES ENTRY_IS_NEW,[HL]
    POP HL
.endproc

;; Counts one more free entry.
;; In: IX = the <DriveBlock>
;; Out: carry = set
;; Keeps: A, BC, DE, HL, IX
.proc AddFreeEntry
    SCF
    INC [IX+DriveBlock::FREE_ENTRIES]
    RET NZ
    INC [IX+DriveBlock::FREE_ENTRIES+1]
    RET
.endproc

;; Looks for an entry's times, which are in the last of its sector's four entries on some disks of CP/M.
;;
;; It looks from the entry on, but only the entry itself is at <EntryBuffer>, not those after it. So it finds none.
;; In: DE = the entry's number, HL = <EntryBuffer>
;; Out: zero = set if there are times, with HL = their place
.proc FindTimes
    LD A,E
    AND 3
    CPL
    ADD A,4                             ; 3, less the entry's place
    JR Z,HaveLast
    LD BC,ENTRY_SIZE
    NextEntry:
    ADD HL,BC
    DEC A
    JR NZ,NextEntry
    HaveLast:
    LD A,[HL]
    CP TIMES_USER
    RET NZ
    LD A,E
    AND 3
    JR Z,Found
    LD BC,10
    NextTimes:
    ADD HL,BC
    DEC A
    JR NZ,NextTimes
    Found:
    INC HL
    RET
    .res 6                              ; not used
.endproc
