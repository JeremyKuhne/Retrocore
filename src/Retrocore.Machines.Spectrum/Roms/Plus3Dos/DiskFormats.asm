; retrocore: style=strict

;; The disks' formats: how +3DOS finds out which one a disk has, and what the drive can have.

;; The specifications of the formats that +3DOS knows: that of the +3 and the PCW, the CPC's system and data disks, and
;; the PCW's with two sides of 80 tracks.
;;
;; The bytes are the number of the format, the sides as in <DriveBlock::SIDES>, the tracks of a side, the sectors of a
;; track, the sectors' size as in <DriveBlock::SECTOR_SHIFT>, the tracks before the directory,
;; <DriveBlock::BLOCK_SHIFT>, the blocks of the directory, and the two gaps' lengths. A disk of the +3 has them at the
;; start of its first sector.
DiskFormats:
    .byte 0,0,40,9,2,1,3,2,42,82
    .byte 1,0,40,9,2,2,3,2,42,82
    .byte 2,0,40,9,2,0,3,2,42,82
    .byte 3,1<<DOUBLE_TRACK|1,80,9,2,1,4,4,42,82

;; Finds out the format of a disk.
;;
;; The number of a sector tells a CPC's disks. The others have the specification in the first sector, or its first bytes
;; are all the same for the +3's own.
;; In: C = the unit, IX = the <DriveBlock>
;; Out: carry = set if it worked, with A = the format's number, DE = twice the length of a map with one bit for a block,
;; HL = 4 bytes for each entry of the directory; or else A = the error
;; Errors: <DosError::UNKNOWN_FORMAT>, <DosError::UNSUITABLE_MEDIA>, or a disk's error
.proc LogIn
    ; It has the +3's format, to begin with.
    XOR A
    CALL SelectFormat
    LD D,0
    PUSH BC
    CALL C,ReadSectorId
    POP BC
    RET NC
    AND SECTOR_KIND_MASK
    LD E,1
    CP CPC_SYSTEM_SECTOR & SECTOR_KIND_MASK
    JR Z,IsCpc
    INC E
    CP CPC_DATA_SECTOR & SECTOR_KIND_MASK
    JR NZ,ReadSpecification
    IsCpc:
    LD A,E
    CALL SelectFormat
    JR Test
    ReadSpecification:
    PUSH BC
    LD HL,FormatBuffer
    LD DE,DosRomStart
    LD B,7
    LD A,DISK_FORMAT_SIZE
    PUSH HL
    CALL ReadSectorStart
    POP HL
    POP BC
    JR C,HaveStart
    CP DosError::DISK_CHANGED           ; the sectors have other numbers
    SCF
    CCF
    RET NZ
    LD A,DosError::UNKNOWN_FORMAT
    RET
    HaveStart:
    PUSH BC
    LD D,H
    LD E,L
    LD C,[HL]
    LD B,DISK_FORMAT_SIZE
    Compare:
    LD A,[DE]
    INC DE
    CP C
    JR NZ,HaveSpecification
    DJNZ Compare
    LD HL,DiskFormats                   ; all the same
    HaveSpecification:
    POP BC
    LD A,[HL]
    CP DISK_FORMATS
    LD A,DosError::UNKNOWN_FORMAT
    CALL C,MakeDriveBlock
    Test:
    PUSH HL
    PUSH BC
    CALL C,TestDriveFits
    POP BC
    POP HL
    RET
.endproc

;; Sets one of the formats that +3DOS knows.
;; In: A = its number, IX = the <DriveBlock>
;; Out: carry = set if it worked, as <MakeDriveBlock>; or else A = the error
;; Errors: <DosError::UNKNOWN_FORMAT>
.proc SelectFormat
    LD E,A
    CP DISK_FORMATS
    LD A,DosError::UNKNOWN_FORMAT
    RET NC
    LD A,E
    ADD A,A                             ; times <DISK_FORMAT_SIZE>
    LD E,A
    ADD A,A
    ADD A,A
    ADD A,E
    ADC A,<DiskFormats
    LD L,A
    ADC A,>DiskFormats
    SUB L
    LD H,A
.endproc

;; Fills a <DriveBlock> from the specification of a format, but not what +3DOS adds to it.
;; In: HL = the specification, IX = the <DriveBlock>
;; Out: carry = set, A = the format's number, DE = twice the length of a map with one bit for a block, HL = 4 bytes for
;; each entry of the directory
;; Keeps: BC, IX
.proc MakeDriveBlock
    PUSH HL
    PUSH BC
    LD A,[HL]
    LD B,CPC_SYSTEM_SECTOR
    DEC A
    JR Z,HaveSector
    LD B,CPC_DATA_SECTOR
    DEC A
    JR Z,HaveSector
    LD B,1
    HaveSector:
    LD [IX+DriveBlock::FIRST_SECTOR],B
    INC HL
    LD A,[HL]
    LD [IX+DriveBlock::SIDES],A
    INC HL
    LD A,[HL]
    LD [IX+DriveBlock::TRACKS],A
    INC HL
    LD A,[HL]
    LD [IX+DriveBlock::SECTORS],A
    INC HL
    LD B,[HL]
    INC HL                              ; the gaps come after the next four
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    LD [IX+DriveBlock::GAP],A
    INC HL
    LD A,[HL]
    LD [IX+DriveBlock::FORMAT_GAP],A
    LD HL,RECORD_SIZE
    CALL ShiftHlLeft
    LD [IX+DriveBlock::SECTOR_SIZE],L
    LD [IX+DriveBlock::SECTOR_SIZE+1],H
    LD [IX+DriveBlock::COMMAND_BITS],COMMAND_USUAL_BITS
    POP BC
    POP HL
.endproc

;; Fills the part of a <DriveBlock> that CP/M has too, from the specification of a format.
;; In: HL = the specification, IX = the <DriveBlock>
;; Out: carry = set, A = the format's number, DE = twice the length of a map with one bit for a block, HL = 4 bytes for
;; each entry of the directory
;; Keeps: BC, IX
.proc MakeShortDriveBlock
    PUSH BC
    PUSH HL
    EX DE,HL

    ; The sectors.
    LD HL,4
    ADD HL,DE
    LD A,[HL]
    LD [IX+DriveBlock::SECTOR_SHIFT],A
    PUSH AF
    CALL GetMask
    LD [IX+DriveBlock::SECTOR_MASK],A
    DEC HL
    LD L,[HL]                           ; the sectors of a track
    LD H,0
    POP BC                              ; B = the size's shift
    CALL ShiftHlLeft
    LD [IX+DriveBlock::TRACK_RECORDS],L
    LD [IX+DriveBlock::TRACK_RECORDS+1],H

    ; The blocks.
    LD HL,6
    ADD HL,DE
    LD A,[HL]
    LD [IX+DriveBlock::BLOCK_SHIFT],A
    LD C,A
    PUSH HL
    CALL GetMask
    LD [IX+DriveBlock::BLOCK_MASK],A
    DEC HL
    LD E,[HL]
    LD [IX+DriveBlock::RESERVED_TRACKS],E
    LD [IX+DriveBlock::RESERVED_TRACKS+1],0
    DEC HL
    DEC HL

    ; How many sectors are there after the reserved tracks?
    LD B,[HL]
    DEC HL
    LD D,[HL]
    DEC HL
    LD A,[HL]
    LD L,D
    LD H,0
    LD D,H
    AND ~(1<<DOUBLE_TRACK) & $FF
    JR Z,HaveTracks
    ADD HL,HL                           ; the tracks of two sides
    HaveTracks:
    SBC HL,DE
    EX DE,HL
    LD HL,DosRomStart
    AddSectors:
    ADD HL,DE
    DJNZ AddSectors

    ; How many blocks are that?
    LD A,C
    SUB [IX+DriveBlock::SECTOR_SHIFT]
    LD B,A
    CALL ShiftHlRight
    DEC HL
    LD [IX+DriveBlock::LAST_BLOCK],L
    LD [IX+DriveBlock::LAST_BLOCK+1],H

    ; An entry has 16 blocks, or 8 if there are more than 256.
    LD B,3
    LD A,H
    OR A
    JR Z,HaveEntryShift
    INC B
    HaveEntryShift:
    LD A,C
    SUB B
    CALL GetMask
    LD [IX+DriveBlock::EXTENT_MASK],A
    POP DE                              ; DE = the place of <DriveBlock::BLOCK_SHIFT> in the specification
    PUSH HL
    LD B,2
    CALL ShiftHlRight
    INC HL
    INC HL                              ; a quarter of the blocks, rounded up, and 1
    EX [SP],HL

    ; How many blocks has the directory? If that is 0, one for each 128 on the disk, and at least two.
    INC DE
    LD A,[DE]
    OR A
    JR NZ,HaveBlocks
    ADD HL,HL
    LD A,H
    INC A
    CP 2
    JR NC,HaveBlocks
    INC A
    HaveBlocks:
    LD B,A
    LD HL,DosRomStart
    SetBit:
    SCF
    RR H
    RR L
    DJNZ SetBit
    LD [IX+DriveBlock::DIRECTORY_BLOCKS],H
    LD [IX+DriveBlock::DIRECTORY_BLOCKS+1],L

    ; How many entries are that?
    LD H,0
    LD L,A
    LD B,C
    INC B
    INC B
    CALL ShiftHlLeft
    PUSH HL
    DEC HL
    LD [IX+DriveBlock::LAST_ENTRY],L
    LD [IX+DriveBlock::LAST_ENTRY+1],H
    LD B,2                              ; a record has four
    CALL ShiftHlRight
    INC HL
    LD [IX+DriveBlock::CHECKSUM_SIZE],L
    LD [IX+DriveBlock::CHECKSUM_SIZE+1],H
    POP HL
    ADD HL,HL
    ADD HL,HL
    POP DE
    POP BC
    LD A,[BC]
    SCF
    POP BC
    RET
.endproc

;; Tests whether a drive can have the disk's format.
;; In: A = the format's number, C = the unit, IX = the <DriveBlock>
;; Out: carry = set if so, with A as it was; or else A = the error
;; Errors: <DosError::UNSUITABLE_MEDIA>, or a disk's error
.proc TestDriveFits
    LD B,A
    PUSH DE
    PUSH BC
    CALL FindOutDrive
    POP BC
    POP DE
    RET NC
    LD A,[IX+DriveBlock::SIDES]
    AND SIDES_MASK
    JR Z,SidesFit
    BIT HAS_TWO_SIDES,[HL]
    JR Z,DoesNotFit
    SidesFit:
    LD A,B
    SCF
    BIT DOUBLE_TRACK,[IX+DriveBlock::SIDES]
    RET Z
    BIT HAS_80_TRACKS,[HL]
    RET NZ
    DoesNotFit:
    LD A,DosError::UNSUITABLE_MEDIA
    OR A
    RET
.endproc

;; Finds out from a disk what a drive is, if that isn't known yet: how many tracks it has, and how many sides.
;; In: C = the unit, IX = the <DriveBlock>
;; Out: carry = set if it worked, with HL = the unit's bytes at <UnitStates>; or else A = the error
.proc FindOutDrive
    CALL GetUnitState
    LD A,[HL]
    AND UNIT_TRACKS
    JR Z,FindOut
    LD A,[HL]
    AND UNIT_SIDES
    SCF
    RET NZ
    LD A,[IX+DriveBlock::SIDES]
    AND SIDES_MASK                      ; for a disk with one side, the sides don't matter
    SCF
    RET Z

    ; Which track has the drive's track 2, on the second side if there is one?
    FindOut:
    LD A,[IX+DriveBlock::SIDES]
    AND SIDES_MASK
    LD D,2
    JR Z,HaveTrack
    DEC A
    LD D,5
    JR Z,HaveTrack
    LD A,[IX+DriveBlock::TRACKS]
    ADD A,A
    SUB 3
    LD D,A
    HaveTrack:
    PUSH HL
    CALL ReadSectorId
    POP HL
    RET NC
    LD DE,[ResultTrack]                 ; E = the track that the disk says, D = the head
    LD A,[IX+DriveBlock::SIDES]
    AND SIDES_MASK
    JR Z,TestTracks
    DEC D
    JR Z,TwoSides
    SET HAS_ONE_SIDE,[HL]               ; a drive with one side finds head 0 there
    JR TestTracks
    TwoSides:
    SET HAS_TWO_SIDES,[HL]

    ; If it is 2, the drive's tracks are like the disk's. If not, it has the other number of tracks.
    TestTracks:
    LD A,[IX+DriveBlock::SIDES]
    DEC E
    DEC E
    JR Z,HaveTracks
    CPL
    HaveTracks:
    RLA
    JR NC,Has40
    SET HAS_80_TRACKS,[HL]
    RET
    Has40:
    SET HAS_40_TRACKS,[HL]
    SCF
    RET
.endproc

;; Tests that a disk can be written in a drive: not one of 40 tracks in a drive of 80.
;; In: C = the unit, IX = the <DriveBlock>
;; Out: carry = set if it can; or else A = the error
;; Keeps: BC, DE, HL, IX
;; Errors: <DosError::UNSUITABLE_MEDIA>
.proc TestUnsuitable
    PUSH HL
    CALL GetUnitState
    BIT HAS_80_TRACKS,[HL]
    POP HL
    SCF
    RET Z
    LD A,[IX+DriveBlock::SIDES]
    RLA
    LD A,DosError::UNSUITABLE_MEDIA
    RET
.endproc

;; Gives what is known of a unit.
;; In: C = the unit
;; Out: A = the bits <HAS_ONE_SIDE> to <HAS_80_TRACKS>
;; Keeps: BC, DE, IX
.proc GetEquipment
    CALL GetUnitState
    LD A,[HL]
    AND UNIT_SIDES|UNIT_TRACKS
    RET
.endproc
