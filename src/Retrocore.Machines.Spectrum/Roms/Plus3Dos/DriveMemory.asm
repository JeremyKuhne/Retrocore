; retrocore: style=strict

;; Drive M, which is in the RAM, and the start of a program from a disk.

;; Gives drive M's buffers.
;; Out: H = the first one, L = how many
;; Keeps: BC, DE, IX
.proc GetDriveMSize
    LD A,[DriveMStart]
    LD H,A
    LD A,[DriveMEnd]
    SUB H
    LD L,A
    RET
.endproc

;; Changes drive M's buffers. Its files are gone.
;; In: H = the first one, L = how many
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::DRIVE_IN_USE>
.proc SetDriveMSize
    LD A,'M'
    CALL FindDriveBlock
    JR NC,MakeDriveM
    CALL LogOut
    RET NC
.endproc

;; Makes drive M anew. With fewer than four buffers there is none.
;; In: H = the first one, L = how many
;; Out: carry = set
.proc MakeDriveM
    PUSH HL
    LD HL,DriveMFormatStart
    LD DE,DriveMFormat
    LD BC,DRIVE_M_FORMAT_SIZE
    LDIR
    POP DE
    LD HL,0
    LD [DriveTable+2*('M'-'A')],HL      ; it isn't there yet
    LD A,E
    CP DRIVE_M_LEAST
    RET C
    ADD A,D
    LD [DriveMEnd],A
    LD A,D
    LD [DriveMStart],A
    NextBuffer:
    LD A,D
    PUSH DE
    CALL GetBufferAddress
    CALL SelectPage
    LD D,H
    LD E,L
    INC DE
    LD [HL],NO_ENTRY_USER
    LD BC,SECTOR_SIZE-1
    LDIR
    CALL SelectPage
    POP DE
    INC D
    DEC E
    JR NZ,NextBuffer
    LD IX,DriveM
    LD HL,DriveMFormat
    CALL MakeShortDriveBlock
    LD [IX+DriveBlock::CHECKSUM_SIZE],0
    LD [IX+DriveBlock::CHECKSUM_SIZE+1],1<<FIXED_DISK
    LD [DriveTable+2*('M'-'A')],IX
    SCF
    RET
.endproc

;; The specification of drive M's format, as in <DiskFormats>: tracks of one sector, and blocks of 1K. <MakeDriveM> puts
;; the tracks in.
DriveMFormatStart:
    .byte 0,0,0,1,2,0,3,0

;; Gives where a sector of drive M is.
;; In: DE = the sector's number, IX = the <DriveBlock>
;; Out: carry = set if there is one, with A = the page, HL = the address; or else A = the error
;; Keeps: BC, DE, IX
;; Errors: <DosError::SEEK_FAIL>
.proc GetDriveMSector
    PUSH DE
    CALL GetTrackSector
    LD A,E
    OR A
    JR NZ,Done
    LD A,D
    LD HL,DriveMEnd
    CP [HL]
    JR NC,Done
    CALL GetBufferAddress
    SCF
    Done:
    POP DE
    RET C
    LD A,DosError::SEEK_FAIL
    RET
.endproc

;; Loads the first sector of the disk in drive A to $FE00, and starts it at $FE10, if the sum of its bytes is 3.
;;
;; It has RAM everywhere: the pages 4, 7, 6 and 3. Interrupts are off, and the stack is below $FE00.
;; Out: only if it didn't work: carry = clear, A = the error
;; Errors: <DosError::NOT_BOOTABLE>, <DosError::DRIVE_IN_USE> if a file on it is open, <DosError::NO_DRIVE>, or a
;; disk's error
.proc StartDisk
    LD A,'A'
    CALL CheckDrive
    CALL C,LogOut
    LD DE,0
    CALL C,ReadCachedSector
    RET NC
    LD C,A
    PUSH HL
    CALL SelectPage
    PUSH AF
    XOR A
    LD B,A
    LD E,2                              ; B = 0: 2 times 256 bytes
    NextByte:
    ADD A,[HL]
    INC HL
    DJNZ NextByte
    DEC E
    JR NZ,NextByte
    LD E,A
    POP AF
    CALL SelectPage
    POP HL
    LD A,E
    XOR BOOT_SUM
    LD A,DosError::NOT_BOOTABLE
    RET NZ

    ; The sector goes to page 3.
    DI
    LD B,BOOT_PAGE
    LD DE,BootAddress
    LD IX,SECTOR_SIZE
    CALL CopyBetweenPages
    LD A,BOOT_PAGE
    CALL SelectPage
    LD HL,BootSwitch
    LD DE,BootAddress-BOOT_SWITCH_SIZE
    LD BC,BOOT_SWITCH_SIZE
    LDIR
    LD BC,PlusPort
    LD A,RAM_ONLY|%110
    LD SP,BootAddress
    JP BootAddress-BOOT_SWITCH_SIZE
.endproc

;; What runs below the sector, in page 3: takes the ROMs away, and starts the program.
;; In: BC = <PlusPort>, A = the bits for it
.proc BootSwitch
    OUT [C],A
    JP BootAddress+BOOT_START
    .res 9                              ; not used
.endproc
