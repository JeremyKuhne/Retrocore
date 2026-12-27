; retrocore: style=strict

;; MSX-DOS's transfers of sectors, with their buffers and errors ($46A4-$4774).

;; Reads a sector of the directory into the <DirectoryBuffer>, after it writes the one there if that has changes.
;; In: C = the sector within the directory, IX = the <DriveTable>
;; Keeps: C, IX, IY
.proc ReadDirectorySector
    PUSH BC
    CALL WriteChangedDirectory
    POP BC
    LD B,[IX+DriveTable::DRIVE]
    LD [DirectorySector],BC             ; <DirectorySector>, and <DirectoryDrive> after it
    PUSH BC
    LD A,C
    CALL DirectorySectorPlace
    CALL ReadDiskSectors
    POP BC
    RET
.endproc

;; Function $2F: reads sectors by their numbers, to the <TransferAddress>.
;; In: DE = the first sector, H = the number of sectors, L = the drive from 0
.proc ReadAbsolute
    LD B,H
    LD A,L
    LD [Drive],A
    CALL FindDriveTable
    LD HL,[TransferAddress]
.endproc

;; Reads sectors, and lets the user choose what to do about an error.
;; In: HL = the address, DE = the first sector, B = the number of sectors, IX = the <DriveTable>
;; Keeps: IX, IY
.proc ReadDiskSectors
    CALL HookReadSectors
    XOR A
    LD [DiskOperation],A
    CALL TryRead
    RET NC
    CALL DiskError
    DEC A
    JR Z,ReadDiskSectors
    RET
.endproc

;; Reads sectors. It takes what <ReadDiskSectors> takes.
;; Out: carry = set for an error, with A = its code and B = the sectors not done. C = the number of sectors
;; Keeps: DE, HL, IX, IY
.proc TryRead
    LD A,[IX+DriveTable::DRIVE]
    LD C,[IX+DriveTable::MEDIA]
    PUSH HL
    PUSH DE
    PUSH BC
    CALL CallRead
    POP DE
    LD C,D
    POP DE
    POP HL
    RET
.endproc

;; Goes past the sectors that were transferred, and hands an error to the program's routine for them.
;; In: A = the error's code, B = the sectors not done, C = the sectors asked for, HL = the address, DE = the first
;;   sector, IX = the <DriveTable>
;; Out: A = 0 to go on without the sectors, 1 to try again; HL, DE and B = what is left to do
.proc DiskError
    PUSH AF
    LD A,C
    SUB B
    LD C,A
    PUSH BC
    LD B,0

    ; Move the address and the sector on.
    EX DE,HL
    ADD HL,BC
    PUSH HL
    PUSH DE
    LD E,[IX+DriveTable::SECTOR_SIZE]
    LD D,[IX+DriveTable::SECTOR_SIZE+1]
    CALL Multiply
    POP HL
    POP DE
    ADD HL,BC
    Report:
    POP BC
    POP AF
    LD C,A

    ; C is the error's code, with bit 0 set for a write.
    LD A,[DiskOperation]
    OR C
    LD C,A
    LD A,[IX+DriveTable::DRIVE]
    ;; Calls the routine whose address <DiskErrorEntry> leads to, with A = the drive and C = the error.
    CallRoutine:
    CALL HookDiskError
    PUSH BC
    PUSH DE
    PUSH HL
    LD HL,[DiskErrorEntry]
    CALL JumpThroughInRam
    LD A,C
    POP HL
    POP DE
    POP BC
    CP DISK_ERROR_STOP
    RET NZ
    JP EndProgramInRam
.endproc

;; Function $30: writes sectors by their numbers, from the <TransferAddress>.
;; In: DE = the first sector, H = the number of sectors, L = the drive from 0
.proc WriteAbsolute
    LD B,H
    LD A,L
    LD [Drive],A
    CALL FindDriveTable
    LD HL,[TransferAddress]
    JR WriteDiskSectors
.endproc

;; Writes the <DataBuffer> to the disk, if it has changes.
.proc WriteChangedBuffer
    LD HL,BufferChanged
    XOR A
    CP [HL]
    LD [HL],A
    RET Z
    LD IX,[BufferParameters]            ; the drive's table is the buffer's
    LD HL,[DataBuffer]
    LD B,1
    LD DE,[BufferSector]
    JR WriteDiskSectors
.endproc

;; Writes the <DirectoryBuffer> to the disk, if it has changes.
;; In: IX = the <DriveTable>
.proc WriteChangedDirectory
    LD A,[DirectoryChanged]
    OR A
    RET Z
    ;; Writes it in any case.
    WriteDirectory:
    CALL HookWriteDirectory
    XOR A
    LD [DirectoryChanged],A
    LD A,[DirectorySector]
    CALL DirectorySectorPlace
.endproc

;; Writes sectors, and lets the user choose what to do about an error.
;; In: HL = the address, DE = the first sector, B = the number of sectors, IX = the <DriveTable>
;; Keeps: IX, IY
.proc WriteDiskSectors
    CALL HookWriteSectors
    LD A,1                              ; it is a write, for <DiskError>
    LD [DiskOperation],A
    LD A,[IX+DriveTable::DRIVE]
    LD C,[IX+DriveTable::MEDIA]
    PUSH HL
    PUSH DE
    PUSH BC
    CALL CallRead::Write
    POP DE
    LD C,D
    POP DE
    POP HL
    RET NC
    CALL DiskError
    DEC A
    JR Z,WriteDiskSectors
    RET
.endproc
