; retrocore: style=strict

;; MSX-DOS's functions that read and write a file's records, and the same for devices ($4775-$4AA7).
;;
;; A transfer of any number of bytes from any place has up to three parts: the end of a first sector, through the
;; <DataBuffer>; whole sectors, straight to or from memory, as many at once as follow each other on the disk; and the
;; start of a last sector, through the buffer again.

;; Function $14: reads the record that a control block's extent and record tell, and goes to the next one.
;; In: DE = the control block
;; Out: A = 0, or 1 if the file ended
.proc ReadNextRecord
    CALL GetSequentialRecord
    CALL ReadRecords
    JR WriteNextRecord::Advance
.endproc

;; Function $15: writes the record that a control block's extent and record tell, and goes to the next one.
;; In: DE = the control block
;; Out: A = 0, or 1 if the disk is full
.proc WriteNextRecord
    CALL GetSequentialRecord
    CALL WriteRecords
    Advance:
    CALL IncrementRecord
    JR WriteRandom::PutExtent
.endproc

;; Function $21: reads the record with a random record number.
;; In: DE = the control block
;; Out: A = 0, or 1 past the file's end
.proc ReadRandomRecord
    CALL GetRandomRecord
    CALL ReadRecords
    JR WriteRandom::PutRecord
.endproc

;; Writes the record with a random record number.
;; In: IY = the control block
.proc WriteRandom
    PUSH IY
    POP DE
    ;; Function $22: does so for the control block at DE, and returns A = 0, or 1 if the disk is full.
    WriteRandomRecord:
    CALL GetRandomRecord
    CALL WriteRecords
    ;; Puts the number of the record in the control block, as the random one and as the extent and the record.
    PutRecord:
    CALL PutRandomRecord
    PutExtent:
    LD A,L
    AND RECORDS_PER_EXTENT - 1
    LD [IY+ControlBlock::RECORD],A
    SLA L
    RL H
    LD [IY+ControlBlock::EXTENT],H
    RL E
    LD [IY+ControlBlock::RECORD_SIZE],E
    LD A,[TransferResult]
    RET
.endproc

;; Function $27: reads records of any size, from the random record number on, and moves that on.
;; In: DE = the control block, with the record's size, HL = the number of records
;; Out: A = 0, or 1 if the file ended; HL = the number of records read, the last perhaps with zeros after the file's end
.proc ReadRecordBlock
    XOR A
    LD [ResultGoesToHl],A
    CALL GetRandomRecord::GetNumber
    CALL ReadRecords
    JR WriteRecordBlock::Finish
.endproc

;; Function $26: writes records of any size, from the random record number on, and moves that on.
;;
;; For no records it only makes the file as long as the random record number tells.
;; In: DE = the control block, with the record's size, HL = the number of records
;; Out: A = 0, or 1 if the disk is full; HL = the number of records written
.proc WriteRecordBlock
    XOR A
    LD [ResultGoesToHl],A
    CALL GetRandomRecord::GetNumber
    CALL WriteRecords
    Finish:
    CALL IncrementRecord
    CALL PutRandomRecord
    LD L,C
    LD H,B
    RET
.endproc

;; Function $28: writes the record with a random record number, and zeros into all records between the file's end and
;; it.
;; In: DE = the control block
;; Out: A = 0, or 1 if the disk is full
.proc WriteRandomFilled
    PUSH DE
    POP IY

    ; Divide the file's size by 128, and round it up.
    LD A,[IY+ControlBlock::SIZE]
    LD C,[IY+ControlBlock::SIZE+1]
    LD B,[IY+ControlBlock::SIZE+2]
    LD E,[IY+ControlBlock::SIZE+3]
    ADD A,A
    RL C
    RL B
    RL E
    OR A
    JR Z,CompareSize
    INC BC
    LD A,B
    OR C
    JR NZ,CompareSize
    INC E

    ; Without a gap it is an ordinary write.
    CompareSize:
    LD L,[IY+ControlBlock::RANDOM]
    LD H,[IY+ControlBlock::RANDOM+1]
    SBC HL,BC
    JR Z,WriteRandom
    LD A,[IY+ControlBlock::RANDOM+2]
    SBC A,E
    JR C,WriteRandom

    ; Write the record itself.
    PUSH HL
    CALL WriteRandom
    POP DE
    OR A
    RET NZ

    ; Then fill the gap: make 128 zeros in the <DirectoryBuffer>.
    LD HL,[TransferAddress]
    PUSH HL
    LD HL,[DirectoryBuffer]
    LD [TransferAddress],HL
    LD B,$80
    ClearNext:
    LD [HL],A
    INC HL
    DJNZ ClearNext
    DEC A
    LD [DirectoryDrive],A               ; the buffer no longer has a directory

    ; From the first record of the gap on.
    LD L,[IY+ControlBlock::RANDOM]
    LD H,[IY+ControlBlock::RANDOM+1]
    SBC HL,DE
    LD C,L
    LD B,H
    EX DE,HL
    LD D,0
    LD A,[IY+ControlBlock::RANDOM+2]
    SBC A,D
    LD E,A
    FillRecord:
    PUSH HL
    LD HL,1
    CALL WriteRecords
    CALL IncrementRecord
    LD C,L
    LD B,H
    POP HL
    DEC HL
    LD A,H
    OR L
    JR NZ,FillRecord
    POP HL
    LD [TransferAddress],HL
    RET
.endproc

;; Puts a record's number in a control block, as the random record.
;;
;; The number has 24 bits, and 32 when records are shorter than 64 bytes.
;; In: DE = the high word, HL = the low word, IY = the control block
;; Keeps: HL, IY
.proc PutRandomRecord
    LD A,[TransferResult]
    LD [IY+ControlBlock::RANDOM],L
    LD [IY+ControlBlock::RANDOM+1],H
    LD [IY+ControlBlock::RANDOM+2],E
    INC D
    DEC D
    RET Z
    LD [IY+ControlBlock::RANDOM+3],D
    RET
.endproc

;; Takes the random record's number from a control block, for one record.
;; In: DE = the control block
;; Out: DE and BC = the number, HL = 1, IY = the control block
.proc GetRandomRecord
    LD HL,1
    ;; Takes only the number.
    GetNumber:
    PUSH DE
    POP IY
    LD C,[IY+ControlBlock::RANDOM]
    LD B,[IY+ControlBlock::RANDOM+1]
    LD E,[IY+ControlBlock::RANDOM+2]
    LD D,[IY+ControlBlock::RANDOM+3]
    RET
.endproc

;; Goes to the next record, unless nothing was transferred.
;; In: DE = the high word of the record's number, HL = the low word, zero = set for no transfer
;; Out: DE = the high word of the next one's number, HL = the low word
.proc IncrementRecord
    RET Z
    INC HL
    LD A,H
    OR L
    RET NZ
    INC DE
    RET
.endproc

;; Ends a transfer for a drive that isn't there.
;; Out: BC = 0, TransferResult = 1
.proc BadDrive
    POP HL                              ; drop the return to <StartTransfer>'s caller
    LD L,C
    LD H,B
    LD A,1
    LD [TransferResult],A
    XOR A
    LD C,A
    LD B,A
    RET
.endproc

;; Works out where in a file a transfer of records starts and how long it is.
;; In: HL = the number of records, DE and BC = the first one's number, IY = the control block
;; Out: BC = the number of bytes, negative = set for a device. For a file <BytePosition>, <SectorPosition>,
;;   <ByteInSector>, <SectorInCluster> and <Cluster> are set, the last to the cluster's place in the file, and IX = the
;;   <DriveTable>
.proc StartTransfer
    LD [RecordCount],HL
    LD [RecordNumber],BC
    LD [$F2E6],DE
    LD A,[IY+ControlBlock::DRIVE]
    CALL ChooseDrive
    JR C,BadDrive

    ; Records are of 128 bytes, but for functions $26 and $27, for which the control block has their size, 0 for 128.
    LD DE,$0080
    LD A,[ResultGoesToHl]
    OR A
    JR NZ,HasSize
    LD A,[IY+ControlBlock::RECORD_SIZE]
    LD D,[IY+ControlBlock::RECORD_SIZE+1]
    LD E,A
    OR D
    JR NZ,HasSize
    LD E,$80
    LD [IY+ControlBlock::RECORD_SIZE],E
    HasSize:
    INC D
    DEC D
    JR NZ,ShortNumber
    LD A,E
    CP RECORD_SIZE_LONG_NUMBER
    JR C,PutStart

    ; Unless they are shorter than 64 bytes, their number has only 24 bits.
    ShortNumber:
    XOR A
    LD [$F2E7],A
    PutStart:
    LD HL,[TransferAddress]
    LD [NextAddress],HL
    XOR A
    LD [TransferResult],A
    LD [TransferStarted],A

    ; The length in bytes.
    LD BC,[RecordCount]
    CALL Multiply
    LD A,[IY+ControlBlock::DEVICE]
    OR A
    RET M                               ; a device

    ; The place in bytes: the record's number, 32 bits, by the size.
    PUSH BC
    CALL FindDriveTable
    LD BC,[RecordNumber]
    CALL Multiply
    LD [BytePosition],BC
    PUSH BC
    LD BC,[$F2E6]
    CALL Multiply::AddTo
    LD [$F2F6],BC

    ; From that the sector, and the byte in it.
    LD H,B
    LD L,C
    POP BC
    LD E,[IX+DriveTable::SECTOR_SIZE]
    LD D,[IX+DriveTable::SECTOR_SIZE+1]
    CALL Divide::DivideLong
    LD [ByteInSector],HL
    LD [SectorPosition],BC

    ; The sector in the cluster, and the cluster.
    LD A,[IX+DriveTable::CLUSTER_MASK]
    AND C
    LD [SectorInCluster],A
    LD A,[IX+DriveTable::CLUSTER_SHIFT]
    NextShift:
    DEC A
    JR Z,PutCluster
    SRL B
    RR C
    JR NextShift
    PutCluster:
    LD [Cluster],BC
    POP BC
    XOR A
    RET
.endproc

;; Multiplies two numbers of 16 bits.
;; In: BC = one, DE = the other
;; Out: HL = the product's high word, BC = its low word
;; Keeps: DE, IX, IY
.proc Multiply
    CALL HookMultiply
    LD HL,0
    ;; Multiplies, and adds HL to the product.
    AddTo:
    LD A,B
    LD B,$11
    JR ShiftNumber
    NextBit:
    JR NC,ShiftProduct
    ADD HL,DE
    ShiftProduct:
    RR H
    RR L
    ShiftNumber:
    RRA
    RR C
    DJNZ NextBit
    LD B,A
    RET
.endproc

;; Divides two numbers of 16 bits.
;; In: BC = the number, DE = the divisor
;; Out: BC = the quotient, HL = the remainder
;; Keeps: DE, IX, IY
;; Also: DIV16 (MSXTDB)
.proc Divide
    LD HL,0
    ;; Divides the 32 bits of HL and BC, of which HL is less than DE.
    DivideLong:
    CALL HookDivide
    LD A,B
    LD B,$10
    RL C
    RLA
    NextBit:
    RL L
    RL H
    JR C,Subtract
    SBC HL,DE
    JR NC,ComplementBit
    ADD HL,DE
    ComplementBit:
    CCF
    PutBit:
    RL C
    RLA
    DJNZ NextBit
    LD B,A
    RET

    ; The dividend has 17 bits now, so the divisor fits.
    Subtract:
    OR A
    SBC HL,DE
    JR PutBit
.endproc

;; Splits a transfer's length into <FirstBytes>, <WholeSectors> and <LastBytes>.
;; In: BC = the number of bytes, IX = the <DriveTable>
;; Keeps: IX, IY
.proc SplitTransfer
    LD H,B
    LD L,C
    LD BC,[ByteInSector]
    LD A,B
    OR C
    LD E,A
    LD D,A
    JR Z,PutFirst

    ; The first sector's rest, or less if the transfer ends in it.
    LD E,[IX+DriveTable::SECTOR_SIZE]
    LD D,[IX+DriveTable::SECTOR_SIZE+1]
    EX DE,HL
    SBC HL,BC
    EX DE,HL
    SBC HL,DE
    JR NC,PutFirst
    ADD HL,DE
    EX DE,HL
    LD HL,0
    PutFirst:
    LD [FirstBytes],DE
    LD C,L
    LD B,H
    LD E,[IX+DriveTable::SECTOR_SIZE]
    LD D,[IX+DriveTable::SECTOR_SIZE+1]
    CALL Divide
    LD [LastBytes],HL
    LD [WholeSectors],BC
    RET
.endproc

;; Finds the cluster at a place in a file, from the last one used if that isn't behind it.
;; In: BC = the cluster's place, IY = the control block, IX = the <DriveTable>
;; Out: BC = 0 if it was found. Otherwise the number of clusters that the file lacks. HL = the cluster, or the file's
;;   last one, or 0 without any; DE = its place, -1 without any
.proc FindCluster
    CALL HookFindCluster
    LD L,[IY+ControlBlock::LAST_CLUSTER]
    LD H,[IY+ControlBlock::LAST_CLUSTER+1]
    LD E,[IY+ControlBlock::LAST_POSITION]
    LD D,[IY+ControlBlock::LAST_POSITION+1]
    LD A,L
    OR H
    JR Z,NoClusters
    PUSH BC
    LD A,C
    SUB E
    LD C,A
    LD A,B
    SBC A,D
    LD B,A
    JR NC,GoOn
    POP BC
    LD DE,0
    LD L,[IY+ControlBlock::FIRST_CLUSTER]
    LD H,[IY+ControlBlock::FIRST_CLUSTER+1]
    PUSH AF
    GoOn:
    POP AF
.endproc

;; Goes on in a file by a number of clusters. It gives what <FindCluster> gives.
;; In: HL = a cluster, DE = its place, BC = the number to go on by, IX = the <DriveTable>
.proc SkipClusters
    CALL HookSkipClusters
    LD A,B
    OR C
    RET Z
    PUSH DE
    PUSH HL
    CALL ReadFatEntry
    POP DE
    LD A,H
    CP >CLUSTER_END
    JR C,Next
    LD A,L
    CP <CLUSTER_END
    JR NC,AtEnd
    Next:
    POP DE
    INC DE
    DEC BC
    JR SkipClusters
    AtEnd:
    EX DE,HL
    POP DE
    RET
.endproc

;; Counts the first cluster among those that are lacking.
.proc NoClusters
    INC BC
    DEC DE
    RET
.endproc

;; Gets a sector into the <DataBuffer>, for a transfer of a part of it.
;;
;; It moves <NextAddress> past that part.
;; In: <Cluster> and SectorInCluster = the sector, A = not 0 if it doesn't have to be read, IX = the <DriveTable>
;; Out: HL = the part in the buffer, DE = its place in memory, BC = its length
.proc PrepareBuffer
    LD [SkipRead],A
    LD HL,[Cluster]
    LD A,[SectorInCluster]
    CALL SectorOfCluster
    EX DE,HL
    LD HL,[BufferSector]
    SBC HL,DE
    JR NZ,Replace
    LD A,[Drive]
    LD L,A
    LD A,[BufferDrive]
    CP L
    JR Z,HasSector
    Replace:
    PUSH DE
    PUSH IX
    CALL WriteChangedBuffer
    POP IX
    POP DE
    LD A,[SkipRead]
    OR A
    JR NZ,PutSector
    DEC A

    ; No drive, in case the read is given up.
    LD [BufferDrive],A
    LD HL,[DataBuffer]
    LD B,1
    PUSH DE
    CALL ReadDiskSectors
    POP DE
    PutSector:
    LD [BufferSector],DE
    LD A,[Drive]
    LD [BufferDrive],A
    LD [BufferParameters],IX
    HasSector:
    LD A,1
    LD [TransferStarted],A
    LD HL,[NextAddress]
    PUSH HL
    LD BC,[FirstBytes]
    ADD HL,BC
    LD [NextAddress],HL
    LD HL,[DataBuffer]
    LD DE,[ByteInSector]
    ADD HL,DE
    POP DE
    RET
.endproc

;; Reads a part of a sector, if there is one.
;; In: IX = the <DriveTable>
.proc ReadPart
    CALL HookReadPart
    LD HL,[FirstBytes]
    LD A,H
    OR L
    RET Z
    XOR A
    CALL PrepareBuffer
    JP CopyInRam
.endproc

;; Writes a part of a sector, if there is one, into the <DataBuffer>.
;; In: IX = the <DriveTable>
.proc WritePart
    CALL HookWritePart
    LD HL,[FirstBytes]
    LD A,H
    OR L
    RET Z
    LD HL,[SectorPosition]
    INC HL
    LD [SectorPosition],HL

    ; A sector that is new to the file doesn't have to be read: A = $80 if the next one is past <FirstNewSector>.
    XOR A
    EX DE,HL
    LD HL,[FirstNewSector]
    SBC HL,DE
    RRA
    CALL PrepareBuffer
    EX DE,HL
    CALL CopyInRam
    LD A,1
    LD [BufferChanged],A
    RET
.endproc

;; Makes the last sector's part the next one to transfer.
;; In: IX = the <DriveTable>
;; Out: carry = set if there is none, or the file ends before it
.proc PrepareLastPart
    LD HL,0
    LD [ByteInSector],HL
    LD HL,[LastBytes]
    LD [FirstBytes],HL
    LD A,H
    OR L
    SCF
    RET Z
.endproc

;; Goes to the next sector of a file, unless the transfer hasn't touched any yet.
;; In: IX = the <DriveTable>
;; Out: carry = set if it was past the file's last cluster already
;; Keeps: IX, IY
.proc AdvanceSector
    LD A,[TransferStarted]
    OR A
    RET Z
    LD A,[SectorInCluster]
    CP [IX+DriveTable::CLUSTER_MASK]
    JR C,PutSector
    LD DE,[Cluster]
    LD HL,CLUSTER_BAD
    SBC HL,DE
    RET C
    EX DE,HL
    CALL ReadFatEntry
    LD [Cluster],HL
    LD HL,[ClusterPosition]
    INC HL
    LD [ClusterPosition],HL
    LD A,$FF                            ; becomes 0, the cluster's first sector
    PutSector:
    INC A
    LD [SectorInCluster],A
    OR A
    RET
.endproc
