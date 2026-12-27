; retrocore: style=strict

;; MSX-DOS's reads and writes of records, for files and devices ($4AA8-$4E47).

;; Reads from `CON`: hands out a line that the user edits, piece by piece as the program asks for it.
;; In: HL = the rest of the line, DE = where the bytes go, BC = their number, IY = the control block
.proc ReadConsoleText
    LD A,[HL]
    LDI
    CP $0D
    JR NZ,Copied

    ; After the return comes a line feed.
    LD [HL],$0A
    Copied:
    CP $0A
    JR Z,LineEnd
    LD A,B
    OR C
    JR NZ,ReadConsoleText
    PutNext:
    LD [ConsoleNext],HL

    ; End the read, and after a control Z mark the file as at its end. When the program's bytes run out before the line
    ; does, zero is set too: this control block gives nothing more then either, though some of the line is left.
    EndDevice:
    LD [NextAddress],DE
    JP NZ,ReadRecords::Finish
    RES CONTROL_CLEAN_BIT,[IY+ControlBlock::DEVICE]
    JP ReadRecords::Finish
    LineEnd:
    CALL ShowFunction::ConsoleOut
    LD HL,0
    LD A,C
    OR B
    JR NZ,NewLine
    INC A
    JR PutNext

    ; `CON` and `AUX` can be read. The others give nothing.
    ;; Reads from a device: BC bytes, A = the device.
    ReadDevice:
    LD DE,[NextAddress]
    INC A
    JR Z,ReadConsole
    INC A
    JR NZ,EndDevice
    FromAuxiliary:
    CALL ReadAuxiliary
    LD [DE],A
    INC DE
    CP $1A
    JR Z,EndDevice
    DEC BC
    LD A,B
    OR C
    JR NZ,FromAuxiliary
    INC A
    JR EndDevice
    ReadConsole:
    LD HL,[ConsoleNext]
    LD A,H
    OR L
    JR NZ,ReadConsoleText

    ; Read a line of up to 127 characters, or 128 for National's ROM, with the last one to edit.
    NewLine:
    .if DRIVER = DRIVER_FSCF351
    LD HL,128
    .else
    LD HL,127
    .endif
    LD A,[ConsoleLine]
    CP L
    JR Z,ReadLine
    LD [ConsoleLine],HL
    ReadLine:
    PUSH BC
    PUSH DE
    LD DE,ConsoleLine
    CALL ReadConsoleLine
    POP DE
    POP BC
    LD HL,ConsoleLine+2
    LD A,[HL]
    CP $1A
    JR NZ,ReadConsoleText
    LD [DE],A
    INC DE
    LD A,$0A
    CALL ShowFunction::ConsoleOut
    XOR A
    LD H,A
    LD L,A
    JR PutNext
.endproc

;; Reads records of a file or a device to memory.
;; In: HL = the number of records, DE and BC = the first one's number, IY = the control block
;; Out: BC = the number of records read, DE and HL = the last one's number, zero = set for none, and <TransferResult>
.proc ReadRecords
    CALL StartTransfer
    JP M,ReadConsoleText::ReadDevice

    ; Read no more than the file has from there on.
    LD L,[IY+ControlBlock::SIZE]
    LD H,[IY+ControlBlock::SIZE+1]
    LD DE,[BytePosition]
    OR A
    SBC HL,DE
    PUSH HL
    LD L,[IY+ControlBlock::SIZE+2]
    LD H,[IY+ControlBlock::SIZE+3]
    LD DE,[$F2F6]
    SBC HL,DE
    POP HL
    JP C,DiskFull                       ; it starts past the end
    JR NZ,HasLength
    LD A,H
    OR L
    JP Z,DiskFull
    PUSH HL
    SBC HL,BC
    POP HL
    JR NC,HasLength
    LD B,H
    LD C,L
    HasLength:
    CALL HookReadRecords
    CALL SplitTransfer
    LD BC,[Cluster]
    CALL FindCluster
    LD A,B
    OR C
    JP NZ,DiskFull
    LD [Cluster],HL
    LD [ClusterPosition],DE
    CALL ReadPart
    LD HL,[WholeSectors]
    LD A,H
    OR L
    JP Z,ReadLast
    CALL AdvanceSector
    JR C,Finish

    ; Then as many whole sectors as follow each other at once.
    LD A,1
    LD [TransferStarted],A
    LD A,[SectorInCluster]
    LD BC,[WholeSectors]
    LD HL,[Cluster]
    ReadRun:
    PUSH BC
    CALL FindRun
    PUSH BC
    PUSH AF
    LD B,A
    CALL ReadDiskSectors
    POP AF
    LD C,A
    LD B,0
    JR C,CountRun

    ; If the sector in the buffer is among them and has changes, take those from there.
    LD A,[BufferChanged]
    OR A
    JR Z,CountRun
    PUSH BC
    LD C,[IX+DriveTable::SECTOR_SIZE]
    LD B,[IX+DriveTable::SECTOR_SIZE+1]
    PUSH BC
    PUSH HL
    LD HL,[BufferSector]
    SBC HL,DE
    EX DE,HL
    CALL Multiply
    POP HL
    ADD HL,BC
    POP BC
    EX DE,HL
    LD HL,[DataBuffer]
    CALL CopyInRam
    POP BC
    CountRun:
    POP DE
    POP HL
    OR A
    SBC HL,BC
    JR Z,ReadLast
    LD C,L
    LD B,H
    LD HL,CLUSTER_BAD
    SBC HL,DE
    JR C,Finish
    LD HL,[ClusterPosition]
    INC HL
    LD [ClusterPosition],HL
    XOR A
    EX DE,HL
    JR ReadRun
    ReadLast:
    CALL PrepareLastPart
    CALL NC,ReadPart

    ; Count the records, and fill the last one up with zeros.
    Finish:
    CALL HookReadDone
    LD HL,[NextAddress]
    LD DE,[TransferAddress]
    OR A
    SBC HL,DE
    LD C,L
    LD B,H
    LD DE,$0080
    LD A,[ResultGoesToHl]
    OR A
    JR NZ,CountRecords
    LD E,[IY+ControlBlock::RECORD_SIZE]
    LD D,[IY+ControlBlock::RECORD_SIZE+1]
    CountRecords:
    CALL Divide
    LD A,H
    OR L
    JR Z,CompareCount
    INC BC
    EX DE,HL
    SBC HL,DE
    LD DE,[NextAddress]
    ClearNext:
    XOR A
    LD [DE],A
    INC DE
    DEC HL
    LD A,H
    OR L
    JR NZ,ClearNext
    CompareCount:
    LD HL,[RecordCount]
    SBC HL,BC
    JR Z,FinishTransfer
    INC A
    LD [TransferResult],A
    ;; Notes the last cluster used in the control block, and works out what to return. In: BC = the records transferred.
    FinishTransfer:
    CALL HookFinishTransfer
    LD HL,[Cluster]
    LD [IY+ControlBlock::LAST_CLUSTER],L
    LD [IY+ControlBlock::LAST_CLUSTER+1],H
    LD HL,[ClusterPosition]
    LD [IY+ControlBlock::LAST_POSITION],L
    LD [IY+ControlBlock::LAST_POSITION+1],H
    LastRecord:
    LD HL,[RecordNumber]
    LD DE,[$F2E6]
    LD A,B
    OR C
    RET Z
    DEC BC
    ADD HL,BC
    INC BC
    RET NC
    INC DE
    RET
.endproc

;; Writes to a device: all but `NUL`, up to a control Z.
;; In: A = the device, BC = the number of bytes
.proc WriteDevice
    LD HL,[TransferAddress]
    OR $40                              ; the bit that a read's end clears
    INC A
    JR Z,ToConsole
    INC A
    JR Z,ToAuxiliary
    INC A
    ToPrinter:
    JR Z,Done
    LD A,[HL]
    INC HL
    CP $1A
    JR Z,Done
    CALL PrintFunction::Print
    DEC BC
    LD A,B
    OR C
    JR ToPrinter
    ToAuxiliary:
    LD A,[HL]
    INC HL
    CALL WriteAuxiliary::Write
    CP $1A
    JR Z,Done
    DEC BC
    LD A,B
    OR C
    JR NZ,ToAuxiliary
    JR Done
    ToConsole:
    LD A,[HL]
    INC HL
    CP $1A
    JR Z,Done
    CALL ShowFunction::ConsoleOut
    DEC BC
    LD A,B
    OR C
    JR NZ,ToConsole
    Done:
    LD BC,[RecordCount]
    JR ReadRecords::LastRecord
.endproc

;; Goes on with a write that starts in a cluster the file has and ends in a later one.
.proc ExtendFile
    ; Go on to it, and add the clusters that are lacking.
    LD C,E
    LD B,D
    CALL SkipClusters
    LD A,B
    OR C
    JP Z,WriteRecords::WriteFirst
    CALL AllocateClusters
    JP NC,WriteRecords::WriteFirst
.endproc

;; Ends a write for which the disk has no room.
.proc DiskFull
    CALL HookDiskFull
    XOR A
    LD C,A
    LD B,A
    INC A
    LD [TransferResult],A
    JR ReadRecords::LastRecord
.endproc

;; Writes records to a file or a device from memory.
;; In: HL = the number of records, DE and BC = the first one's number, IY = the control block
;; Out: BC = the number of records written, DE and HL = the last one's number, zero = set for none, and <TransferResult>
.proc WriteRecords
    CALL StartTransfer
    PUSH AF
    PUSH BC

    ; The file changes now.
    CALL PackDate
    LD [IY+ControlBlock::DATE],C
    LD [IY+ControlBlock::DATE+1],B
    LD [IY+ControlBlock::TIME],E
    LD [IY+ControlBlock::TIME+1],D
    POP BC
    POP AF
    JP M,WriteDevice
    RES CONTROL_CLEAN_BIT,[IY+ControlBlock::DEVICE]
    PUSH BC
    CALL SplitTransfer
    POP BC
    LD HL,[BytePosition]
    LD DE,[$F2F6]
    LD A,B
    OR C
    JP Z,SetFileSize                    ; no records: it sets the file's size

    ; Find the cluster that the last byte is in, by its place.
    DEC BC
    ADD HL,BC
    JR NC,HasEnd
    INC DE
    HasEnd:
    LD B,H
    LD C,L
    EX DE,HL
    LD E,[IX+DriveTable::SECTOR_SIZE]
    LD D,[IX+DriveTable::SECTOR_SIZE+1]
    CALL Divide::DivideLong
    LD H,B
    LD L,C
    LD B,[IX+DriveTable::CLUSTER_SHIFT]
    DEC B
    JR Z,HasLastPlace
    NextShift:
    SRL H
    RR L
    DJNZ NextShift
    HasLastPlace:
    PUSH HL

    ; The file's sectors now.
    LD C,[IY+ControlBlock::SIZE]
    LD B,[IY+ControlBlock::SIZE+1]
    LD L,[IY+ControlBlock::SIZE+2]
    LD H,[IY+ControlBlock::SIZE+3]
    CALL Divide::DivideLong
    LD A,H
    OR L
    JR Z,PutFirstNew
    INC BC
    PutFirstNew:
    CALL HookWriteRecords
    LD [FirstNewSector],BC

    ; Find the first cluster, and see how many the write needs after it.
    LD BC,[Cluster]
    CALL FindCluster
    LD [Cluster],HL
    LD [ClusterPosition],DE
    EX [SP],HL
    OR A
    SBC HL,DE
    EX DE,HL
    POP HL
    JR Z,WriteFirst

    ; Add those to the file.
    LD A,B
    OR C
    JP Z,ExtendFile
    PUSH BC
    LD C,E
    LD B,D
    CALL AllocateClusters
    POP BC
    JP C,DiskFull

    ; The first cluster is one of the new ones.
    LD DE,[ClusterPosition]
    INC DE
    DEC BC
    CALL SkipClusters
    LD [Cluster],HL
    LD [ClusterPosition],DE
    WriteFirst:
    CALL WritePart
    LD HL,[WholeSectors]
    LD A,H
    OR L
    JR Z,WriteLast
    LD DE,[SectorPosition]
    ADD HL,DE
    LD [SectorPosition],HL

    ; Then whole sectors, as many as follow each other at once.
    CALL AdvanceSector
    LD A,1
    LD [TransferStarted],A
    LD A,[SectorInCluster]
    LD HL,[Cluster]
    LD BC,[WholeSectors]
    WriteRun:
    PUSH BC
    CALL FindRun
    PUSH BC
    PUSH AF
    LD B,A
    JR C,WriteWhole
    LD A,$FF                            ; they replace the buffer's sector
    LD [BufferDrive],A
    WriteWhole:
    CALL WriteDiskSectors
    POP AF
    POP DE
    POP HL
    LD C,A
    XOR A
    LD B,A
    SBC HL,BC
    JR Z,WriteLast
    LD C,L
    LD B,H
    LD HL,[ClusterPosition]
    INC HL
    LD [ClusterPosition],HL
    EX DE,HL
    JR WriteRun
    WriteLast:
    CALL HookWriteDone
    CALL PrepareLastPart
    CALL NC,WritePart

    ; The file is longer if the write ended after its end.
    LD HL,[NextAddress]
    LD DE,[TransferAddress]
    OR A
    SBC HL,DE
    LD DE,[BytePosition]
    ADD HL,DE
    LD DE,[$F2F6]
    JR NC,HasEndPlace
    INC DE
    HasEndPlace:
    LD [BytePosition],HL
    LD [$F2F6],DE
    LD C,[IY+ControlBlock::SIZE]
    LD B,[IY+ControlBlock::SIZE+1]
    OR A
    SBC HL,BC
    LD C,[IY+ControlBlock::SIZE+2]
    LD B,[IY+ControlBlock::SIZE+3]
    EX DE,HL
    SBC HL,BC
    JR C,Finish
    PutSize:
    PUSH IY
    POP HL
    LD DE,$0010
    ADD HL,DE
    EX DE,HL
    LD HL,BytePosition
    LD BC,4
    LDIR
    Finish:
    LD BC,[RecordCount]
    JP ReadRecords::FinishTransfer
.endproc

;; Makes a file as long as <BytePosition> tells: longer with new clusters, or shorter by freeing some.
.proc SetFileSize
    LD A,H
    OR L                                ; HL and DE = the size
    OR D
    OR E
    JR Z,Empty

    ; Find the cluster of the last byte.
    LD BC,1
    SBC HL,BC
    EX DE,HL
    DEC BC
    SBC HL,BC
    LD B,D
    LD C,E
    LD E,[IX+DriveTable::SECTOR_SIZE]
    LD D,[IX+DriveTable::SECTOR_SIZE+1]
    CALL Divide::DivideLong
    LD A,[IX+DriveTable::CLUSTER_SHIFT]
    NextShift:
    DEC A
    JR Z,FindLast
    SRL B
    RR C
    JR NextShift
    FindLast:
    CALL FindCluster
    LD A,B
    OR C

    ; There are not enough: add some.
    JR Z,Shorten
    CALL AllocateClusters
    JP C,DiskFull

    ; Nothing counts as transferred, and the next use starts from the first cluster.
    Finish:
    LD BC,0
    LD [RecordCount],BC
    LD [ClusterPosition],BC
    LD L,[IY+ControlBlock::FIRST_CLUSTER]
    LD H,[IY+ControlBlock::FIRST_CLUSTER+1]
    LD [Cluster],HL
    JR WriteRecords::PutSize
    Shorten:
    LD BC,CLUSTER_LAST
    CALL FreeClusters::FreeAfter
    MarkFat:
    DEC DE
    .if DRIVER = DRIVER_FSCF351
    LD A,FAT_UNKNOWN                    ; an error: the FAT will be read again, and the change is lost
    .else
    LD A,FAT_CHANGED
    .endif
    LD [DE],A
    JR Finish
    Empty:
    LD L,[IY+ControlBlock::FIRST_CLUSTER]
    LD H,[IY+ControlBlock::FIRST_CLUSTER+1]
    LD A,H
    OR L
    JR Z,Finish
    XOR A
    LD [IY+ControlBlock::FIRST_CLUSTER],A
    LD [IY+ControlBlock::FIRST_CLUSTER+1],A
    CALL FreeClusters
    JR MarkFat
.endproc
