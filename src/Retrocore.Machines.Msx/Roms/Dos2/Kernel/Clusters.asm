; retrocore: style=strict

;; The file allocation table (FAT), which tells for each cluster of 1 to 128 sectors which one follows it in its file.
;; Its entries have 12 bits.

;; Gives the cluster that follows a cluster.
;; In: DE = the cluster, HL = the address of the <DriveUnit>
;; Out: DE = the next one, $FFFF if there is none, or 0 for a free cluster
;; Keeps: BC, HL
.proc ReadFatEntry
    CALL FindFatEntry
    JR Z,Found

    ; The disk has no such cluster. The user can only stop the program, or let the file end here.
    NoCluster:
    XOR A
    LD [DriverWrites],A
    LD A,DOSERR_IFAT
    LD DE,$FFFF
    CALL ReportFileError
    JR Z,NoCluster
    JR NoNext
    Found:
    PUSH HL
    LD A,[DE]
    LD L,A
    INC DE
    LD A,[DE]
    JR NC,HaveLow
    LD H,A
    CALL ShiftHalfByte                  ; an odd cluster's entry starts in the middle of a byte
    LD L,H
    HaveLow:
    AND %00001111
    LD H,A
    EX DE,HL
    LD HL,LAST_CLUSTER_NUMBER
    SBC HL,DE
    POP HL
    RET NC
    NoNext:
    LD DE,$FFFF
    RET
.endproc

;; Gives the sector number of a sector in a cluster.
;; In: DE = the cluster, A = the sector's number in it, HL = the address of the <DriveUnit>
;; Out: DE = the sector
;; Keeps: BC, HL
.proc FindClusterSector
    PUSH HL
    PUSH BC
    LD BC,DriveUnit::SECTOR_SHIFT
    ADD HL,BC
    LD B,[HL]
    EX DE,HL
    DEC HL                              ; the first cluster is 2
    DEC HL

    ; The shift is one more than needed, so that the loop starts by skipping its instruction as an operand.
    .byte $0E                          ; `ld c`, which skips the next instruction
    Double:
    ADD HL,HL
    DJNZ Double
    ADD A,L
    LD L,A
    EX DE,HL
    LD C,DriveUnit::FIRST_DATA - DriveUnit::SECTOR_SHIFT
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ADD HL,DE
    EX DE,HL
    POP BC
    POP HL
    RET
.endproc

;; Writes a cluster's entry in all FATs, so that deleted files can't be brought back any more.
;; In: DE = the cluster, BC = the entry, which becomes <FAT_END> if it is above, HL = the address of the <DriveUnit>
;; Keeps: DE, HL
.proc WriteLastingFatEntry
    CALL EndUndelete
.endproc

;; Writes a cluster's entry.
;; In: DE = the cluster, BC = the entry, which becomes <FAT_END> if it is above, HL = the address of the <DriveUnit>
;; Keeps: DE, HL
.proc WriteFatEntry
    PUSH DE
    LD A,B
    CP (FAT_END + 1) >> 8
    JR C,HaveValue
    LD BC,FAT_END
    HaveValue:
    CALL FindFatEntry
    JR Z,Found
    NoCluster:
    LD A,$FF
    LD [DriverWrites],A
    LD A,DOSERR_IFAT
    LD DE,$FFFF
    CALL ReportFileError
    JR Z,NoCluster
    JR Return
    Found:
    PUSH HL
    JR C,Odd
    LD A,C
    LD [DE],A
    INC DE
    LD A,[DE]
    AND %11110000
    OR B
    LD [DE],A
    JR Changed
    Odd:
    LD H,B
    LD L,C
    CALL ShiftHalfByte
    LD A,[DE]
    AND %00001111
    OR L
    LD [DE],A
    INC DE
    LD A,H
    LD [DE],A
    Changed:
    CALL MarkChanged
    BIT FAT_ENTRY_SPLIT_BIT,[IY+SectorFlags-KernelState]
    JR Z,Finish

    ; The entry is in two sectors. The second is in the buffer used last, and gets its first byte.
    LD BC,Buffer::DATA - Buffer::FLAGS
    ADD HL,BC
    LD [HL],A
    DEC DE
    LD A,[DE]
    LD DE,[SplitSector]
    EX [SP],IX
    PUSH AF
    CALL GetFatSector
    CALL MarkChanged
    LD BC,Buffer::DATA + SECTOR_SIZE - 1 - Buffer::FLAGS
    ADD HL,BC
    POP AF
    LD [HL],A
    EX [SP],IX
    Finish:
    POP HL
    Return:
    POP DE
    RET
.endproc

;; Finds a cluster's entry in the FAT.
;;
;; An entry that goes on in the next sector is put together in <SplitEntry>, and <FAT_ENTRY_SPLIT_BIT> is set.
;; In: DE = the cluster, HL = the address of the <DriveUnit>
;; Out: zero = set with DE = the address of the entry's two bytes, or zero = clear if the disk has no such cluster,
;; carry = set for an odd cluster
;; Keeps: BC, HL, IX
.proc FindFatEntry
    PUSH IX
    PUSH BC
    PUSH HL
    PUSH HL
    POP IX
    RES FAT_ENTRY_SPLIT_BIT,[IY+SectorFlags-KernelState]
    LD L,[IX+DriveUnit::LAST_CLUSTER]
    LD H,[IX+DriveUnit::LAST_CLUSTER+1]
    XOR A
    SBC HL,DE
    JR C,Finish
    LD H,D
    LD L,E
    ADD HL,HL                           ; three bytes for two clusters
    ADD HL,DE
    SRL H
    RR L
    PUSH AF
    PUSH HL
    LD E,H                              ; the sector
    SRL E
    LD D,A
    LD L,[IX+DriveUnit::FIRST_FAT]
    LD H,[IX+DriveUnit::FIRST_FAT+1]
    ADD HL,DE
    EX DE,HL
    CALL GetFatSector
    LD BC,Buffer::DATA
    ADD HL,BC
    POP BC
    LD A,B
    AND 1                               ; the place in the sector
    LD B,A
    ADD HL,BC
    ADD A,C                             ; A is 1 or 0, and C is 255 only at the sector's end
    JR NC,HaveAddress
    LD A,[HL]
    SET FAT_ENTRY_SPLIT_BIT,[IY+SectorFlags-KernelState]
    LD [SplitSector],DE
    LD [SplitEntry],A
    INC DE
    CALL GetFatSector
    LD BC,Buffer::DATA
    ADD HL,BC
    LD A,[HL]
    LD [SplitEntry+1],A
    LD HL,SplitEntry
    HaveAddress:
    EX DE,HL
    POP AF
    SBC A,A                             ; carry again, with zero set
    CP A
    RRCA
    Finish:
    POP HL
    POP BC
    POP IX
    RET
.endproc

;; Shifts by 4 bits to the left.
;; In: HL = the number
;; Out: HL = its low 12 bits, shifted, A = the high 4
;; Keeps: BC, DE
.proc ShiftHalfByte
    XOR A
    ADD HL,HL
    RLA
    ADD HL,HL
    RLA
    ADD HL,HL
    RLA
    ADD HL,HL
    RLA
    RET
.endproc

;; Gives up bringing deleted files back, since their clusters may be used now: the last FAT becomes a copy of the
;; others.
;; In: HL = the address of the <DriveUnit>
;; Keeps: BC, DE, HL
.proc EndUndelete
    PUSH HL
    EX [SP],IX
    BIT UNDELETE_BIT,[IX+DriveUnit::UNDELETE]
    JR Z,SetUndelete::Return
    XOR A
    JR SetUndelete
.endproc

;; Keeps the last FAT as it is from here on, so that deleted files can be brought back. This takes a disk with a number
;; and at least two FATs.
;; In: HL = the address of the <DriveUnit>
;; Keeps: BC, DE, HL
.proc BeginUndelete
    PUSH HL
    EX [SP],IX
    BIT 7,[IX+DriveUnit::VOLUME]
    JR NZ,SetUndelete::Return
    BIT UNDELETE_BIT,[IX+DriveUnit::UNDELETE]
    JR NZ,SetUndelete::Return
    LD A,1 << UNDELETE_BIT
.endproc

;; Changes <DriveUnit::UNDELETE>, also on the disk.
;; In: A = 0 or 1 << <UNDELETE_BIT>, IX = the address of the <DriveUnit>, on the stack IX for HL
.proc SetUndelete
    PUSH BC
    PUSH DE
    LD B,[IX+DriveUnit::FAT_COUNT]
    DEC B
    JR Z,SetFlag
    LD E,[IX+DriveUnit::FIRST_FAT]
    LD D,[IX+DriveUnit::FIRST_FAT+1]
    LD B,[IX+DriveUnit::FAT_SECTORS]

    ; The buffers with the FAT are written and dropped, so that they get the other number of copies.
    NextSector:
    PUSH BC
    PUSH AF
    DEC A
    LD B,0
    JR NZ,CopyToLast
    CALL GetSector
    JR Drop
    CopyToLast:
    CALL GetFatSector
    CALL WriteDiskBuffer
    PUSH HL
    CALL MarkChanged
    SET BUFFER_LAST_FAT_BIT,[HL]
    POP HL
    Drop:
    CALL WriteAndMakeFirst
    INC HL
    INC HL
    LD [HL],0                           ; no drive
    POP AF
    POP BC
    INC DE
    DJNZ NextSector
    LD B,A
    SetFlag:
    LD A,B
    CP [IX+DriveUnit::UNDELETE]
    JR Z,Finish
    PUSH BC
    LD DE,0                             ; the boot sector
    LD B,1 << SECTOR_READ_BIT
    CALL GetSector
    CALL MakeFirst
    CALL MarkChanged
    LD DE,Buffer::DATA + DiskHeader::UNDELETE - Buffer::FLAGS
    ADD HL,DE
    POP BC
    LD [HL],B
    LD [IX+DriveUnit::UNDELETE],B
    Finish:
    POP DE
    POP BC
    Return:
    EX [SP],IX
    POP HL
    RET
.endproc

;; Makes the FAT that of an empty disk.
;; In: A = the media descriptor, HL = the address of the <DriveUnit>
;; Keeps: HL
.proc ClearFat
    LD DE,0
    LD C,A
    LD B,FAT_END >> 8                   ; cluster 0 has the media descriptor
    CALL WriteLastingFatEntry
    INC DE
    LD BC,$FFFF
    CALL WriteLastingFatEntry
    Next:
    INC DE
    LD BC,0
    CALL WriteLastingFatEntry
    PUSH HL
    LD BC,DriveUnit::LAST_CLUSTER
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    SBC HL,DE
    POP HL
    JR NZ,Next
    RET
.endproc

;; Takes free clusters and chains them.
;; In: BC = their number, A = 0, or another value to fill them with zeros, HL = the address of the <DriveUnit>
;; Out: A = 0 or <DOSERR_DKFUL>, zero = set for 0, BC = the first cluster
;; Keeps: DE, HL
.proc AllocateClusters
    LD [ClearsClusters],A
    PUSH DE
    PUSH BC
    LD DE,$FFFF
    LD [FirstNewCluster],DE
    PUSH DE
    LD DE,1                             ; the first cluster is 2
    JR Look
    Next:
    PUSH BC
    PUSH DE
    Look:
    INC DE
    PUSH HL
    LD BC,DriveUnit::LAST_CLUSTER
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    SBC HL,DE
    POP HL
    JR C,Full
    PUSH DE
    CALL ReadFatEntry
    LD A,D
    OR E
    POP DE
    JR NZ,Look
    LD B,D
    LD C,E
    POP DE
    PUSH BC
    BIT 7,D
    JR Z,Chain
    LD [FirstNewCluster],BC
    Chain:
    CALL Z,WriteFatEntry                ; the one before points to it
    POP DE
    LD A,[ClearsClusters]
    OR A
    CALL NZ,ClearCluster
    POP BC
    DEC BC
    LD A,B
    OR C
    JR NZ,Next
    LD BC,$FFFF
    CALL WriteFatEntry
    CALL EndUndelete
    LD BC,[FirstNewCluster]
    POP DE
    XOR A
    RET
    Full:
    POP DE
    POP DE
    LD DE,[FirstNewCluster]
    BIT 7,D
    CALL Z,FreeClusters                 ; give back those that were taken
    POP DE
    LD A,DOSERR_DKFUL
    OR A
    RET
.endproc

;; Fills a cluster or the root directory with zeros.
;; In: DE = the cluster, 0 for the root directory, HL = the address of the <DriveUnit>
;; Keeps: DE, HL
.proc ClearCluster
    PUSH DE
    LD A,D
    OR E
    JR NZ,InData
    PUSH HL
    LD BC,DriveUnit::FIRST_ROOT
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD H,D
    LD L,E
    SBC HL,BC
    LD B,L
    DEC B
    DEC DE                              ; the root's last sector
    POP HL
    JR Clear
    InData:
    PUSH HL
    LD BC,DriveUnit::SECTOR_MASK
    ADD HL,BC
    LD B,[HL]
    POP HL
    LD A,B
    CALL FindClusterSector
    Clear:
    LD A,B
    INC A
    POP BC
    PUSH HL
    EX [SP],IX
    PUSH BC
    LD B,A
    Next:
    PUSH BC
    JR NZ,Get
    CALL MakeFirst                      ; the buffer is used again, from the last sector to the first
    Get:
    LD B,0
    CALL GetSector
    PUSH HL
    LD BC,Buffer::DATA
    ADD HL,BC
    XOR A
    ClearBytes:
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    DJNZ ClearBytes                     ; 256 times 2 bytes
    CALL MarkChanged
    POP HL
    POP BC
    DEC DE
    XOR A
    DJNZ Next
    POP DE
    EX [SP],IX
    POP HL
    RET
.endproc

;; Frees a chain of clusters.
;; In: DE = the first one, HL = the address of the <DriveUnit>
;; Keeps: HL
.proc FreeClusters
    PUSH DE
    CALL ReadFatEntry
    POP BC
    PUSH DE
    LD D,B
    LD E,C
    LD BC,0
    CALL WriteFatEntry
    POP DE
    LD A,D
    OR E
    RET Z
    BIT 7,D
    JR Z,FreeClusters
    RET
.endproc
