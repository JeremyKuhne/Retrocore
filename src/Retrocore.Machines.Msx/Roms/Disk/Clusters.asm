; retrocore: style=strict

;; MSX-DOS's runs of clusters on the disk, and how files get and lose clusters ($4E48-$4FB7).

;; Finds how many of a file's sectors follow each other on the disk, for one transfer.
;;
;; It moves <NextAddress> past them, and <Cluster>, <ClusterPosition> and <SectorInCluster> to the last one.
;; In: HL = the first sector's cluster, A = the sector in it, BC = the number of sectors wanted, IX = the <DriveTable>
;; Out: A = the number of sectors in the run, DE = the first one, HL = their place in memory, BC = the cluster after the
;;   run's last one, carry = clear if the <DataBuffer>'s sector is in the run
.proc FindRun
    CALL HookFindRun
    LD D,A
    PUSH HL
    INC B                               ; up to 255 at once
    DEC B
    JR Z,HasCount
    LD C,$FF
    HasCount:
    LD E,C
    PUSH DE
    LD A,[IX+DriveTable::CLUSTER_MASK]
    LD [SectorInCluster],A
    INC A
    SUB D
    LD B,A

    ; Go on while the next cluster is the next one on the disk too, and more is wanted.
    NextCluster:
    LD [Cluster],HL
    PUSH HL
    CALL ReadFatEntry
    POP DE
    LD A,C
    SUB B
    LD C,A
    JR Z,EndRun
    LD B,[IX+DriveTable::CLUSTER_MASK]
    JR C,PartOfLast
    INC B
    INC DE
    EX DE,HL
    SBC HL,DE
    EX DE,HL
    JR Z,NextCluster

    ; The number of sectors, and what they take of memory.
    EndRun:
    POP DE
    EX [SP],HL
    PUSH HL
    PUSH DE
    LD A,E
    SUB C
    LD E,A
    LD D,0
    LD C,[IX+DriveTable::SECTOR_SIZE]
    LD B,[IX+DriveTable::SECTOR_SIZE+1]
    CALL Multiply
    POP AF
    LD HL,[NextAddress]
    PUSH HL
    ADD HL,BC
    LD [NextAddress],HL
    POP BC

    ; The clusters passed, and the first sector.
    POP HL
    PUSH BC
    PUSH DE
    EX DE,HL
    LD HL,[Cluster]
    SBC HL,DE
    LD BC,[ClusterPosition]
    ADD HL,BC
    LD [ClusterPosition],HL
    EX DE,HL
    CALL SectorOfCluster
    EX DE,HL

    ; Is the buffer's sector one of them?
    POP BC
    LD A,[BufferDrive]
    CP [IX+DriveTable::DRIVE]
    LD A,C
    SCF
    JR NZ,Done
    LD HL,[BufferSector]
    OR A
    SBC HL,DE
    JR C,Done
    LD H,B
    LD L,C
    ADD HL,DE
    DEC HL
    LD BC,[BufferSector]
    SBC HL,BC
    Done:
    POP HL
    POP BC
    RET
    PartOfLast:
    ADD A,B
    LD [SectorInCluster],A
    LD C,0
    JR EndRun
.endproc

;; Reads two characters of <HiddenMessage>, packed like entries of a FAT. See <ReadConsoleLine>.
;; In: DE = the message, HL = the pair's number
;; Out: A = the first character less a space, H = the second one less a space
.proc ReadHiddenLetters
    CALL ReadFatEntry::FromTable
    LD A,L
    ADD HL,HL
    ADD HL,HL
    AND $3F
    RET
.endproc

;; Finds a sector's place on the disk.
;; In: HL = the cluster, A = the sector in it, IX = the <DriveTable>
;; Out: HL = the sector
;; Keeps: BC, DE, IX, IY
.proc SectorOfCluster
    CALL HookClusterSector
    PUSH BC
    LD B,[IX+DriveTable::CLUSTER_SHIFT]
    DEC HL                              ; the first cluster is number 2
    DEC HL
    DEC B
    JR Z,AddStart
    NextShift:
    SLA L
    RL H
    DJNZ NextShift
    AddStart:
    OR L
    LD L,A
    LD C,[IX+DriveTable::FIRST_DATA]
    LD B,[IX+DriveTable::FIRST_DATA+1]
    ADD HL,BC
    POP BC
    RET
.endproc

;; Works out a record's number from a control block's extent and record.
;; In: DE = the control block
;; Out: DE and BC = the number, HL = 1, IY = the control block
.proc GetSequentialRecord
    PUSH DE
    POP IY
    LD C,[IY+ControlBlock::RECORD]
    LD B,[IY+ControlBlock::EXTENT]
    LD E,[IY+ControlBlock::RECORD_SIZE]
    LD D,0
    SLA C
    SRL E
    RR B
    RR C
    LD HL,1
    RET
.endproc

;; Adds clusters to a file.
;;
;; It looks for free ones around the file's last cluster, in both directions at once, so that they are near. Entry 0 of
;; the FAT, which isn't a cluster's, stands in for the last cluster of a file that has none.
;; In: HL = the file's last cluster, 0 for none, BC = the number to add, IY = the control block, IX = the <DriveTable>
;; Out: carry = set if the disk has too few, and nothing changes. Otherwise HL = the first new cluster
.proc AllocateClusters
    CALL HookAllocate

    ; Keep the FAT's first two bytes.
    LD E,[IX+DriveTable::FAT]
    LD D,[IX+DriveTable::FAT+1]
    EX DE,HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    PUSH HL
    EX DE,HL
    LD E,[IX+DriveTable::CLUSTER_LIMIT]
    LD D,[IX+DriveTable::CLUSTER_LIMIT+1]
    LD [ClusterLimit],DE
    PUSH HL
    NextWanted:
    PUSH BC
    PUSH HL
    LD D,H
    LD E,L
    LookFurther:
    PUSH DE
    EX DE,HL
    LD HL,[ClusterLimit]
    DEC HL
    OR A
    SBC HL,DE
    EX DE,HL
    POP DE
    JR NC,LookAfter
    LD A,E                              ; out of clusters in both directions?
    OR D
    JR NZ,LookBefore

    ; The disk is full: give back what the file got.
    POP HL
    POP HL
    POP HL
    LD BC,CLUSTER_LAST
    CALL FreeClusters::FreeAfter
    SCF
    JR TryCluster::RestoreStart
    LookAfter:
    INC HL
    CALL TryCluster
    LD A,E
    OR D
    JR Z,LookFurther
    LookBefore:
    DEC DE
    EX DE,HL
    CALL TryCluster
    EX DE,HL
    JR LookFurther
.endproc

;; Takes a cluster if it is free, and then goes on in <AllocateClusters> in place of a return.
;; In: HL = the cluster, IX = the <DriveTable>, IY = the control block
;; Keeps: DE, HL
.proc TryCluster
    PUSH HL
    PUSH DE
    CALL ReadFatEntry
    POP DE
    POP HL
    RET NZ
    POP BC                              ; drop the return

    ; Make it the entry of the file's last cluster, and the last one itself.
    LD C,L
    LD B,H
    EX [SP],HL
    LD E,[IX+DriveTable::FAT]
    LD D,[IX+DriveTable::FAT+1]
    CALL WriteFatEntry
    POP HL
    POP BC
    DEC BC
    LD A,B
    OR C
    JR NZ,AllocateClusters::NextWanted
    LD BC,CLUSTER_LAST
    CALL WriteFatEntry
    DEC DE
    LD A,FAT_CHANGED
    LD [DE],A

    ; The first cluster of a file without any goes to its control block.
    POP HL
    PUSH HL
    CALL ReadFatEntry
    POP BC
    LD A,C
    OR B
    JR NZ,RestoreStart
    LD [IY+ControlBlock::FIRST_CLUSTER],L
    LD [IY+ControlBlock::FIRST_CLUSTER+1],H
    RestoreStart:
    EX DE,HL
    POP BC
    LD [HL],C
    INC HL
    LD [HL],B
    EX DE,HL
    RET
.endproc

;; Frees a file's clusters.
;; In: HL = the first one, IX = the <DriveTable>
.proc FreeClusters
    LD BC,0
    ;; Frees those after the one in HL, whose entry becomes BC.
    FreeAfter:
    CALL HookFreeClusters
    PUSH HL
    CALL ReadFatEntry
    EX [SP],HL
    CALL WriteFatEntry
    POP HL
    LD A,H
    OR L
    RET Z
    LD A,H
    CP >CLUSTER_END
    JR C,FreeClusters
    LD A,L
    CP <CLUSTER_END
    JR C,FreeClusters
    RET
.endproc
