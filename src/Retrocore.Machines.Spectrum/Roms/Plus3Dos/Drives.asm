; retrocore: style=strict

;; The drives: A and B with disks, and M in the RAM.

;; Sets the drives A and B up. B is unit 1, if there is one.
;; Out: carry = set
.proc InitializeDrives
    LD A,'A'
    LD [DiskInUnit0],A
    LD HL,DriveAState
    LD DE,DriveA+DriveBlock::STATE
    LD BC,DRIVE_STATE_SIZE
    LDIR
    LD HL,DriveA
    LD [DriveTable],HL
    LD HL,DriveBState
    LD DE,DriveB+DriveBlock::STATE
    LD BC,DRIVE_STATE_SIZE
    LDIR
    LD C,1
    JP MapDriveB
.endproc

;; The end of A's <DriveBlock>, from <DriveBlock::STATE> on.
DriveAState:
    .byte 1<<HAS_FLOPPY,"A",0
    .res 8
    .word DriveAChecksums,DriveABlockMap,LogInFloppy,ReadFloppySector,WriteFloppySector

;; The end of B's <DriveBlock>, from <DriveBlock::STATE> on.
DriveBState:
    .byte 1<<HAS_FLOPPY,"B",1
    .res 8
    .word DriveBChecksums,DriveBBlockMap,LogInFloppy,ReadFloppySector,WriteFloppySector

;; Sets drive M up, empty.
;; In: H = its first buffer, L = how many it has
;; Out: carry = set if there are enough buffers
.proc InitializeDriveM
    PUSH HL
    LD HL,DriveMState
    LD DE,DriveM+DriveBlock::STATE
    LD BC,DRIVE_STATE_SIZE
    LDIR
    POP HL
    JP MakeDriveM
.endproc

;; The end of M's <DriveBlock>, from <DriveBlock::STATE> on.
DriveMState:
    .byte 1<<IN_MEMORY,"M",$FF
    .res 10
    .word DriveMBlockMap,DoNothing,DoNothing,DoNothing

;; The routines of drive M, which needs none.
;; Out: carry = set
.proc DoNothing
    SCF
    RET
.endproc

;; Gives a drive's <DriveBlock>.
;; In: A = the drive's letter
;; Out: carry = set if there is one, with IX = its address; or else A = the error
;; Keeps: BC, DE
;; Errors: <DosError::BAD_PARAMETER>, <DosError::NO_DRIVE>
.proc GetDriveBlock
    CALL MakeCapital
    LD HL,DriveTable                    ; not used
.endproc

;; Gives a drive's <DriveBlock>.
;; In: A = the drive's letter, as a capital
;; Out: carry = set if there is one, with IX = its address; or else A = the error
;; Keeps: BC, DE, HL
;; Errors: <DosError::BAD_PARAMETER>, <DosError::NO_DRIVE>
.proc FindDriveBlock
    SUB 'A'
    JR C,BadLetter
    CP DRIVES
    JR NC,BadLetter
    PUSH HL
    ADD A,A
    ADD A,<DriveTable
    LD L,A
    ADC A,>DriveTable
    SUB L
    LD H,A
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    PUSH HL
    POP IX
    LD A,H
    OR L
    ADD A,$FF                           ; carry = clear if there is none
    POP HL
    LD A,DosError::NO_DRIVE
    RET
    BadLetter:
    LD A,DosError::BAD_PARAMETER
    OR A
    RET
.endproc

;; Gives a drive's <DriveBlock>, and finds out the disk's format if the drive isn't logged in.
;; In: A = the drive's letter
;; Out: carry = set if it worked, with IX = the <DriveBlock>; or else A = the error
;; Keeps: BC, DE, HL
.proc CheckDrive
    CALL FindDriveBlock
    RET NC
    PUSH HL
    PUSH DE
    PUSH BC
    CALL LogOutOld
    BIT LOGGED_IN,[IX+DriveBlock::STATE]
    SCF
    CALL Z,LogInFormat
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Finds out a disk's format, if it isn't fixed.
;; In: IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc LogInFormat
    LD A,[IX+DriveBlock::FIXED_FORMAT]
    RLA
    RET C
    JP LogInWithRetry
.endproc

;; Logs a drive out if its disk can be another one: when no file is open, and it wasn't used for two seconds.
;; In: IX = the <DriveBlock>
.proc LogOutOld
    BIT LOGGED_IN,[IX+DriveBlock::STATE]
    RET Z
    LD A,[IX+DriveBlock::OPEN_FILES]
    OR A
    RET NZ
    CALL IsSameDisk
    RET C
.endproc

;; Logs a drive out, and takes its sectors out of the cache.
;; In: IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Keeps: BC, DE, HL, IX
;; Errors: <DosError::DRIVE_IN_USE> if a file is open
.proc LogOut
    LD A,[IX+DriveBlock::OPEN_FILES]
    OR A
    LD A,DosError::DRIVE_IN_USE
    RET NZ
    RES LOGGED_IN,[IX+DriveBlock::STATE]
    JP DropDrive
.endproc

;; Tests whether a drive was used in the last two seconds, and notes the time. A disk can't be changed that fast.
;; In: IX = the <DriveBlock>
;; Out: carry = set if it was, or if the disk can't be changed
;; Keeps: BC, DE, HL, IX
.proc IsSameDisk
    BIT FIXED_DISK,[IX+DriveBlock::CHECKSUM_SIZE+1]
    SCF
    RET NZ
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,R                              ; parity = set if interrupts are on
    DI
    LD A,[FrameCounter]
    LD HL,[FrameCounter+1]
    JP PO,HaveTime
    EI
    HaveTime:
    LD B,A
    LD A,[IX+DriveBlock::LAST_USED]
    LD E,[IX+DriveBlock::LAST_USED+1]
    LD D,[IX+DriveBlock::LAST_USED+2]
    ADD A,SAME_DISK_FRAMES
    JR NC,HaveEnd
    INC DE
    HaveEnd:
    LD C,A
    LD A,B
    SUB C
    SBC HL,DE
    PUSH AF
    LD HL,FrameCounter
    LD A,R                              ; parity = set if interrupts are on
    DI
    LD A,[HL]
    LD [IX+DriveBlock::LAST_USED],A
    INC HL
    LD A,[HL]
    LD [IX+DriveBlock::LAST_USED+1],A
    INC HL
    LD A,[HL]
    LD [IX+DriveBlock::LAST_USED+2],A
    JP PO,HaveNew
    EI
    HaveNew:
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Tests whether a disk can be written.
;; In: IX = the <DriveBlock>
;; Out: carry = set if it can; or else A = the error
;; Keeps: BC, DE, HL, IX
;; Errors: <DosError::WRITE_PROTECTED>, <DosError::NOT_READY>, <DosError::UNSUITABLE_MEDIA>
.proc TestWritable
    PUSH HL
    PUSH DE
    PUSH BC
    CALL TestFloppyWritable
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Tests whether a disk can be written.
;; In: IX = the <DriveBlock>
;; Out: carry = set if it can; or else A = the error
.proc TestFloppyWritable
    BIT HAS_FLOPPY,[IX+DriveBlock::STATE]
    SCF
    RET Z
    CALL SelectDisk
    CALL TestUnsuitable
    RET NC
    CALL GetDriveStatus
    LD C,A
    AND STATUS3_READY
    RET Z                               ; A = 0, <DosError::NOT_READY>
    BIT STATUS3_WRITE_PROTECTED,C
    LD A,DosError::WRITE_PROTECTED
    RET NZ
    SCF
    RET
.endproc

;; Has the user change the disk if unit 0 is the drives A and B, and has the other one's.
;; In: IX = the <DriveBlock>
;; Out: C = the unit
;; Keeps: B, DE, HL, IX
.proc SelectDisk
    PUSH HL
    LD C,[IX+DriveBlock::UNIT]
    LD A,C
    OR A
    JR NZ,Done
    LD HL,DiskInUnit0
    LD A,[IX+DriveBlock::LETTER]
    CP [HL]
    JR Z,Done
    LD [HL],A
    PUSH IX
    PUSH DE
    PUSH BC
    CALL AskForOtherDisk
    POP BC
    POP DE
    POP IX
    Done:
    POP HL
    RET
.endproc

;; Calls <ChangeDiskRoutine>.
;; In: A = the drive's letter
;; Out: HL = the text, for the routine; C = the letter
.proc AskForOtherDisk
    PUSH AF
    LD C,A
    CALL MakeDiskText
    POP AF
    PUSH HL
    LD HL,[ChangeDiskRoutine]           ; the address to go to
    EX [SP],HL
    RET
.endproc

;; Makes drive B unit 0 or 1.
;; In: C = the unit, HL = the routine that asks for a disk to be changed, for unit 0
;; Out: carry = set if it worked, with HL = the routine before, or 0; or else A = the error
;; Errors: <DosError::DRIVE_IN_USE>
.proc MapDriveB
    LD A,'B'
    CALL FindDriveBlock
    CCF
    CALL NC,LogOut
    RET NC
    LD A,C
    OR A
    JR Z,HaveRoutine
    LD HL,DosRomStart
    HaveRoutine:
    LD DE,[ChangeDiskRoutine]
    LD [ChangeDiskRoutine],HL
    LD HL,DosRomStart
    LD [DriveTable+2],HL
    LD IX,DriveB
    LD [IX+DriveBlock::UNIT],C
    CALL TestInterface
    JR NC,Done
    LD A,C
    OR A                                ; unit 0 is always there
    SCF
    CALL NZ,TestDriveB
    JR NC,Done
    LD [DriveTable+2],IX
    Done:
    SCF
    EX DE,HL
    RET
.endproc

;; Reads a sector of drive A or B.
;; In: B = the page, HL = the address, D = the track, E = the sector, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc ReadFloppySector
    CALL SelectDisk
    JP ReadSector
.endproc

;; Writes a sector of drive A or B.
;; In: B = the page, HL = the address, D = the track, E = the sector, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc WriteFloppySector
    CALL SelectDisk
    JP WriteSector
.endproc

;; Finds out the format of the disk in drive A or B, and tests that +3DOS can use it.
;; In: IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::UNKNOWN_FORMAT>, or a disk's error
.proc LogInFloppy
    CALL SelectDisk
    CALL LogIn
    RET NC
    LD A,[IX+DriveBlock::SECTOR_SHIFT]
    XOR 2                               ; sectors of <SECTOR_SIZE>
    LD A,DosError::UNKNOWN_FORMAT
    RET NZ
    RR D                                ; the length of a map with one bit for a block
    RR E
    LD HL,-(BLOCK_MAP_SIZE+1) & $FFFF
    ADD HL,DE
    CCF
    RET NC
    LD E,[IX+DriveBlock::CHECKSUM_SIZE]
    LD A,[IX+DriveBlock::CHECKSUM_SIZE+1]
    AND ~(1<<FIXED_DISK) & $FF
    LD D,A
    LD HL,-(CHECKSUM_RECORDS+1) & $FFFF
    ADD HL,DE
    CCF
    RET C
    LD [IX+DriveBlock::CHECKSUM_SIZE],CHECKSUM_RECORDS ; the others have no sum
    LD A,[IX+DriveBlock::CHECKSUM_SIZE+1]
    AND 1<<FIXED_DISK
    OR 0
    LD [IX+DriveBlock::CHECKSUM_SIZE+1],A
    SCF
    RET
.endproc

;; Works out which sector of a disk has a record. Records are counted from the directory's start.
;; In: DE = the record's number, IX = the <DriveBlock>
;; Out: DE = the sector's number, from the disk's start
;; Keeps: BC, HL, IX
.proc GetRecordSector
    PUSH HL
    PUSH BC
    LD C,[IX+DriveBlock::RESERVED_TRACKS]
    LD B,[IX+DriveBlock::RESERVED_TRACKS+1]
    EX DE,HL
    LD E,[IX+DriveBlock::TRACK_RECORDS]
    LD D,[IX+DriveBlock::TRACK_RECORDS+1]
    JR Count
    AddTrack:
    ADD HL,DE
    DEC BC
    Count:
    LD A,B
    OR C
    JR NZ,AddTrack
    EX DE,HL
    POP BC
    POP HL
    LD A,2                              ; four records are a sector
    JP ShiftRight
.endproc

;; Works out the track of a sector.
;; In: DE = the sector's number, IX = the <DriveBlock>
;; Out: D = the track, E = the sector on it
;; Keeps: BC, HL, IX
.proc GetTrackSector
    PUSH HL
    PUSH BC
    EX DE,HL
    ADD HL,HL
    ADD HL,HL
    LD E,[IX+DriveBlock::TRACK_RECORDS]
    LD D,[IX+DriveBlock::TRACK_RECORDS+1]
    LD BC,$FFFF
    OR A
    NextTrack:
    INC BC
    SBC HL,DE
    JR NC,NextTrack
    ADD HL,DE
    EX DE,HL
    LD A,2
    CALL ShiftRight
    LD D,C
    POP BC
    POP HL
    RET
.endproc

;; Calls <DriveBlock::LOG_IN>, and asks what to do about an error.
;; In: IX = the <DriveBlock>
;; Out: carry = set if it worked, or if the user ignores the error; or else A = the error
.proc LogInWithRetry
    PUSH HL
    LD L,[IX+DriveBlock::LOG_IN]
    LD H,[IX+DriveBlock::LOG_IN+1]
    LD DE,DosRomStart
    JR WriteWithRetry::Start
.endproc

;; Calls <DriveBlock::READ>, and asks what to do about an error.
;; In: B = the page, HL = the address, D = the track, E = the sector, IX = the <DriveBlock>
;; Out: carry = set if it worked, or if the user ignores the error; or else A = the error
.proc ReadWithRetry
    PUSH HL
    LD L,[IX+DriveBlock::READ]
    LD H,[IX+DriveBlock::READ+1]
    JR WriteWithRetry::Start
.endproc

;; Calls <DriveBlock::WRITE>, and asks what to do about an error.
;; In: B = the page, HL = the address, D = the track, E = the sector, IX = the <DriveBlock>
;; Out: carry = set if it worked, or if the user ignores the error; or else A = the error
.proc WriteWithRetry
    PUSH HL
    LD L,[IX+DriveBlock::WRITE]
    LD H,[IX+DriveBlock::WRITE+1]
    Start:
    LD [SectorRoutine],HL
    POP HL
    Try:
    PUSH HL
    PUSH DE
    PUSH BC
    CALL CallSectorRoutine
    POP BC
    POP DE
    POP HL
    RET C
    CALL AskToRetry
    JR Z,Try
    RET
.endproc

;; Goes to <SectorRoutine>.
.proc CallSectorRoutine
    PUSH HL
    LD HL,[SectorRoutine]
    EX [SP],HL
    RET
.endproc

;; Turns the motor off, and asks what to do about an error.
;; In: A = the error, D = the track, E = the sector, IX = the <DriveBlock>
;; Out: AF = what <AskAfterError> gives
;; Keeps: BC, DE, HL, IX
.proc AskToRetry
    PUSH IX
    PUSH HL
    PUSH DE
    PUSH BC
    CALL MotorOff
    LD C,[IX+DriveBlock::LETTER]
    CALL AskAfterError
    POP BC
    POP DE
    POP HL
    POP IX
    RET
.endproc
