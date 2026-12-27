; retrocore: style=strict

;; MSX-DOS's functions that search the directory, and those about drives ($4FB8-$50DF).

;; Function $11: looks for the first file that a name matches.
;; In: DE = the control block
;; Out: A = 0, with the drive and the file's entry at the <TransferAddress>, or $FF if there is none, or if the file
;;   doesn't reach the extent asked for
.proc SearchFirst
    CALL FindFile

    ; A search for the next one starts from here, but not after a device.
    GiveEntry:
    JR C,NotFound
    LD A,[EntryNumber]
    JR Z,PutPlace
    LD A,$FF
    PutPlace:
    LD [SearchEntry],A
    LD [SearchDrive],IX

    ; Give the drive, and then the entry. A first character of $E5 is 5 on the disk.
    LD DE,[TransferAddress]
    LD A,[Drive]
    INC A
    LD [DE],A
    INC DE
    LD A,[HL]
    CP ENTRY_STARTS_E5
    JR NZ,CopyEntry
    LD [HL],ENTRY_DELETED
    CopyEntry:
    LD BC,$0020
    CALL CopyInRam

    ; Give the extent asked for and the records in it, and move the attributes to the byte after the extent.
    CALL CountRecords
    LD A,[SearchExtent]
    CP B
    JR Z,PutExtent
    JR NC,NotFound
    LD C,RECORDS_PER_EXTENT
    PutExtent:
    LD HL,[TransferAddress]
    LD DE,$000C
    ADD HL,DE
    LD B,[HL]
    LD [HL],A
    INC HL
    LD [HL],B
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C
    XOR A
    RET
    NotFound:
    LD A,$FF
    LD [SearchEntry],A
    RET
.endproc

;; Function $12: looks for the next file after <SearchFirst> or this found one. It gives what <SearchFirst> gives.
;; In: DE = the control block
.proc SearchNext
    CALL ParseControlBlock
    JR C,SearchFirst::NotFound
    LD A,[SearchEntry]
    CP $FF
    JR Z,SearchFirst::NotFound
    LD [EntryNumber],A
    LD IX,[SearchDrive]
    CALL FindNextEntry
    JR SearchFirst::GiveEntry
.endproc

;; Function $23: puts a file's length in records of 128 bytes in the control block's random record number.
;; In: DE = the control block
;; Out: A = 0, or $FF if there is no such file
.proc GetFileSize
    CALL FindFile
    LD A,$FF
    RET C
    PUSH DE
    POP IX
    LD A,[IY+DirectoryEntry::SIZE]
    LD C,[IY+DirectoryEntry::SIZE+1]

    ; Divide the size by 128, and round it up.
    LD B,[IY+DirectoryEntry::SIZE+2]
    LD E,[IY+DirectoryEntry::SIZE+3]
    ADD A,A
    RL C
    RL B
    RL E
    OR A
    JR Z,PutSize
    INC BC
    LD A,B
    OR C
    JR NZ,PutSize
    INC E
    PutSize:
    LD [IX+ControlBlock::RANDOM],C
    LD [IX+ControlBlock::RANDOM+1],B
    LD [IX+ControlBlock::RANDOM+2],E
    XOR A
    RET
.endproc

;; Function $18: tells which drives there are.
;; Out: A = a bit for each, bit 0 for drive A
.proc GetDrives
    LD A,[DriveCount]
    LD B,A                              ; at least one
    XOR A
    NextDrive:
    SCF
    RLA
    DJNZ NextDrive
    RET
.endproc

;; Function $1A: sets the address for the disk's data.
;; In: DE = the address
.proc SetTransferAddress
    LD [TransferAddress],DE
    RET
.endproc

;; Function $1B: tells how large a disk is and how much is free.
;; In: E = 0 for the current drive, or the drive from 1
;; Out: A = the sectors in a cluster, BC = a sector's size, DE = the disk's clusters, HL = the free ones, IX = the
;;   <DriveTable>, IY = the FAT; or A = $FF for a drive that isn't there
.proc GetDiskSpace
    XOR A
    LD [ResultGoesToHl],A
    LD A,E
    CALL ChooseDrive
    LD A,$FF
    RET C
    CALL StartSearch::CheckDisk
    LD E,[IX+DriveTable::FAT]
    LD D,[IX+DriveTable::FAT+1]
    PUSH DE
    POP IY

    ; Count the free ones, from cluster 2.
    LD HL,2
    LD B,H
    LD C,H
    LD E,[IX+DriveTable::CLUSTER_LIMIT]
    LD D,[IX+DriveTable::CLUSTER_LIMIT+1]
    DEC DE
    PUSH DE
    NextCluster:
    PUSH DE
    PUSH HL
    CALL ReadFatEntry
    POP HL
    POP DE
    JR NZ,Counted
    INC BC
    Counted:
    INC HL
    DEC DE
    LD A,E
    OR D
    JR NZ,NextCluster
    LD H,B
    LD L,C
    POP DE
    LD A,[IX+DriveTable::CLUSTER_MASK]
    INC A
    LD C,[IX+DriveTable::SECTOR_SIZE]
    LD B,[IX+DriveTable::SECTOR_SIZE+1]
    RET
.endproc

;; Function $0D: writes all changes to the disks, and sets the first drive and the transfer address of a program's
;; start.
.proc ResetDisks
    LD HL,$0080
    LD [TransferAddress],HL
    XOR A
    LD [CurrentDrive],A
    CALL WriteChangedBuffer

    ; Write each drive's FAT.
    LD HL,DriveTables
    LD A,[DriveCount]
    NextDrive:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    PUSH AF
    PUSH DE
    POP IX
    CALL WriteChangedFats
    POP AF
    POP HL
    DEC A
    JR NZ,NextDrive
    RET
.endproc

;; Function $19: tells the current drive.
;; Out: A = the drive from 0
.proc GetCurrentDrive
    LD A,[CurrentDrive]
    RET
.endproc

;; Function $24: is to make a control block's random record that of its extent and record.
;;
;; It takes the wrong registers for the lower two bytes: <GetSequentialRecord> leaves the number in DE and BC and 1 in
;; HL, so they become 1 and 0, and only the third byte is part of the number.
;; In: DE = the control block
.proc SetRandomRecord
    CALL GetSequentialRecord
    LD [IY+ControlBlock::RANDOM],L
    LD [IY+ControlBlock::RANDOM+1],H
    LD [IY+ControlBlock::RANDOM+2],E
    RET
.endproc

;; Function $0E: sets the current drive, if there is such a one.
;; In: E = the drive from 0
;; Out: A = the number of drives
.proc SelectCurrentDrive
    LD A,[DriveCount]
    CP E
    RET C
    RET Z
    LD HL,CurrentDrive
    LD [HL],E
    RET
.endproc
