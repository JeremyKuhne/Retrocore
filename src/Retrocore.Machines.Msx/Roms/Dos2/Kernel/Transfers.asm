; retrocore: style=strict

;; Transfers between memory and disks or devices: whole sectors go straight to their place, and parts of sectors go
;; through the sector buffers.
;;
;; An address of the program may be in any of its 16K pages. The kernel puts the page's segment into page 2 and uses it
;; there, so that a transfer is done page by page.

;; Reads sectors of a disk. Function <DOS_RDABS>.
;; In: L = the drive from 0, H = the number of sectors, DE = the first one
;; Out: A = 0 or the error
.proc ReadDiskSectors
    LD A,1 << TRANSFER_READ_BIT
    .byte $FE                          ; `cp`, which skips the next instruction
.endproc

;; Writes sectors of a disk. Function <DOS_WRABS>.
;; In: L = the drive from 0, H = the number of sectors, DE = the first one
;; Out: A = 0 or the error
.proc WriteDiskSectors
    XOR A
    LD [TransferFlags],A
    LD [TransferSector],DE
    LD BC,[TransferAddress]
    LD [TransferPlace],BC
    LD A,B                              ; each sector has two times 256 bytes
    ADD A,H
    JR C,Checked
    ADD A,H
    Checked:
    LD A,DOSERR_OV64K
    RET C
    PUSH HL
    LD IX,OwnFileInfo                   ; a place for the disk's number
    LD B,CHECK_NOTHING
    LD C,L
    INC C
    CALL CheckDisk
    POP BC
    OR A
    RET NZ
    CALL FlushUnit
    CALL ForgetUnit
    CALL TransferSectors
    CALL FlushUnit
    CALL ForgetUnit
    LD DE,DriveUnit::STATE              ; the disk may be another one now
    ADD HL,DE
    LD [HL],DISK_UNSURE
    XOR A
    RET
.endproc

;; Reads or writes whole sectors in one go, as far as the memory's segments allow.
;; In: B = the number of sectors, TransferSector = the first one, TransferPlace = the address, HL = the address of the
;; <DriveUnit>
;; Keeps: HL
.proc TransferSectors
    XOR A
    CP B
    RET Z
    LD A,[TransferFlags]
    AND 1 << TRANSFER_OWN_BIT
    LD DE,[TransferPlace]
    CALL GetSegment
    SET 7,D                             ; it goes to page 2
    EX AF,AF'
    PUSH HL
    LD HL,$C000 - SECTOR_SIZE
    OR A
    SBC HL,DE
    JR C,InTwoPages                     ; the next sector is in two pages
    LD A,H
    SRL A                               ; how many fit into the page
    INC A
    CP B
    JR C,HaveCount
    LD A,B
    HaveCount:
    LD C,A
    POP HL
    SUB B
    NEG
    LD B,A
    PUSH BC
    LD B,C
    EX AF,AF'
    LD C,A
    PUSH BC
    XOR A
    Again:
    PUSH BC
    PUSH DE
    PUSH DE
    EX [SP],IX
    LD DE,[TransferSector]
    PUSH DE
    DEC A                               ; 1 for a sector whose error is ignored
    JR Z,Ignore
    LD A,DRIVER_READ
    BIT TRANSFER_READ_BIT,[IY+TransferFlags-KernelState]
    JR NZ,Call
    LD A,DRIVER_WRITE
    Call:
    CALL CallDriverSafely
    JR Advance
    Ignore:
    LD B,1
    Advance:
    EX AF,AF'
    POP DE
    POP IX
    PUSH HL
    LD L,B
    LD H,0
    ADD HL,DE
    LD [TransferSector],HL
    POP HL
    POP DE
    LD A,D
    ADD A,B
    ADD A,B
    LD D,A
    LD A,B
    POP BC
    SUB B
    NEG
    LD B,A
    EX AF,AF'
    PUSH DE
    LD DE,[TransferSector]
    CALL NZ,ReportFileError             ; A = 0 to try again, 1 to go on
    POP DE
    INC B
    DEC B
    JR NZ,Again
    POP BC
    CALL MatchBuffers
    POP BC
    LD A,[IY+TransferPlace+1-KernelState]
    ADD A,C
    ADD A,C
    LD [IY+TransferPlace+1-KernelState],A
    JP TransferSectors
    InTwoPages:
    POP HL
    DEC B
    PUSH BC
    LD DE,SECTOR_SIZE
    LD B,E                              ; from its start
    LD C,E
    CALL TransferPart
    POP BC
    INC [IY+TransferSector-KernelState]
    JR NZ,Next
    INC [IY+TransferSector+1-KernelState]
    Next:
    JP TransferSectors
.endproc

;; Puts right what the drive's buffers and the sectors transferred don't share.
;;
;; After a read the memory gets the sectors whose buffers aren't on the disk yet. After a write the buffers with these
;; sectors are dropped.
;; In: B = the number of sectors, C = the segment, DE = the address after them, TransferSector = the sector after them,
;; HL = the address of the <DriveUnit>
.proc MatchBuffers
    CALL MarkUnitBuffers
    Next:
    PUSH BC
    EXX
    CALL NextMarked
    JR Z,Done
    LD BC,Buffer::SECTOR
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD BC,[TransferSector]
    SBC HL,BC
    POP BC
    LD A,H                              ; its distance from the sector after them is from -B to -1
    INC A
    JR NZ,Skip
    LD A,L
    ADD A,B
    JR NC,Skip
    DEC DE
    DEC DE
    EX DE,HL                            ; the buffer's flags
    BIT TRANSFER_READ_BIT,[IY+TransferFlags-KernelState]
    JR NZ,Read
    DEC HL
    LD [HL],0
    DEC HL
    DEC HL
    CALL MakeFirst                      ; it is the next to be used
    Skip:
    EXX
    JR Next
    Read:
    BIT BUFFER_CHANGED_BIT,[HL]
    JR Z,Skip
    LD A,C
    EXX
    PUSH DE
    EXX
    LD BC,Buffer::DATA - Buffer::FLAGS
    ADD HL,BC
    EX [SP],HL
    LD D,E                              ; 512 bytes for each sector; B is 0 here
    LD E,B
    ADD HL,DE
    ADD HL,DE
    EX DE,HL
    RES 7,D
    POP HL
    LD BC,SECTOR_SIZE
    CALL CopyWithSegment
    JR Skip
    Done:
    EXX
    POP BC
    RET
.endproc

;; Transfers a part of a sector through a buffer.
;; In: BC = the place in the sector, DE = the number of bytes, TransferSector = the sector, TransferPlace = the
;; address, HL = the address of the <DriveUnit>
;; Out: BC = the number of bytes
;; Keeps: HL
.proc TransferPart
    PUSH HL
    EX [SP],IX
    PUSH DE
    PUSH BC

    ; A write needs the sector's old bytes only if some of them stay: the ones before, and those after if the file
    ; had them.
    BIT TRANSFER_READ_BIT,[IY+TransferFlags-KernelState]
    JR NZ,WithRead
    BIT 1,D                             ; the whole sector
    JR NZ,WithoutRead
    BIT TRANSFER_CLEAR_BIT,[IY+TransferFlags-KernelState]
    JR NZ,WithRead
    PUSH DE
    LD HL,[BytesLeft]
    LD DE,[BytesPastEnd]
    OR A
    SBC HL,DE                           ; the bytes left that the file had, minus 1, or all if it goes on
    POP DE
    JR C,PastEnd
    LD A,B
    OR C
    JR NZ,WithRead
    SBC HL,DE
    JR C,WithoutRead                    ; all of those in this sector are replaced
    JR WithRead
    PastEnd:
    ADD HL,BC
    JR NC,WithoutRead                   ; the file ended before this sector
    WithRead:
    LD B,1 << SECTOR_READ_BIT | 1 << BUFFER_DATA_BIT
    .byte $21                          ; `ld hl`, which skips the next instruction
    WithoutRead:
    LD B,1 << BUFFER_DATA_BIT
    LD DE,[TransferSector]
    CALL GetSector
    POP DE
    ADD HL,DE
    LD BC,Buffer::DATA
    ADD HL,BC
    POP BC
    PUSH DE
    PUSH BC
    LD DE,[TransferPlace]
    PUSH DE
    LD A,[TransferFlags]
    CALL CopyBytes
    POP HL
    POP BC
    ADD HL,BC
    LD [TransferPlace],HL
    BIT TRANSFER_READ_BIT,[IY+TransferFlags-KernelState]
    CALL Z,MarkChanged
    POP HL
    ADD HL,BC
    BIT 1,H                             ; at the sector's end the buffer won't be used soon
    LD HL,[CurrentBuffer]
    CALL NZ,WriteAndMakeFirst
    EX [SP],IX
    POP HL
    RET
.endproc

;; Copies bytes between a buffer and the memory of a transfer.
;; In: HL = the address in the buffer, DE = the other address, BC = the number of bytes, A = TRANSFER_ bits
.proc CopyBytes
    PUSH DE
    PUSH BC
    PUSH AF
    PUSH HL
    AND 1 << TRANSFER_OWN_BIT
    CALL GetSegment
    LD HL,$4000                         ; what fits into the page
    OR A
    SBC HL,DE
    SBC HL,BC
    JR NC,HaveCount
    ADD HL,BC
    LD C,L
    LD B,H
    HaveCount:
    POP HL
    EX [SP],HL                          ; the flags
    BIT TRANSFER_READ_BIT,H
    EX [SP],HL
    PUSH BC
    JR NZ,Copy
    EX DE,HL
    Copy:
    CALL CopyWithSegment
    JR NZ,Copied
    EX DE,HL
    Copied:
    POP BC
    POP AF
    EX [SP],HL
    OR A
    SBC HL,BC                           ; the bytes left
    LD B,H
    LD C,L
    POP HL
    JR Z,Done
    LD E,A
    POP AF
    AND $C0                             ; the next page
    ADD A,$40
    LD D,A
    LD A,E
    LD E,0
    JR CopyBytes
    Done:
    POP DE
    RET
.endproc

;; Finds the segment for an address.
;; In: DE = the address, A = 0 for the program's segments, else for those of now
;; Out: A = the segment, DE = the place in it
;; Keeps: BC, HL
.proc GetSegment
    PUSH DE
    PUSH HL
    LD HL,ProgramSegments
    OR A
    JR Z,HaveTable
    LD HL,Segments
    HaveTable:
    LD A,D
    AND $C0
    RLCA
    RLCA
    LD E,A
    LD D,0
    ADD HL,DE
    LD A,[HL]
    POP HL
    POP DE
    RES 6,D
    RES 7,D
    RET
.endproc

;; Writes to a file, and fills new clusters with zeros. It returns what <TransferFile> does.
;; In: A = TRANSFER_ bits, BC = the number of bytes, DE = the address, IX = the address of the <OpenFile>
.proc WriteFilledFile
    AND 1 << TRANSFER_OWN_BIT
    OR 1 << TRANSFER_CLEAR_BIT
    JR TransferFile
.endproc

;; Writes to a file or device. It returns what <TransferFile> does.
;; In: A = TRANSFER_ bits, BC = the number of bytes, DE = the address, IX = the address of the <OpenFile>
.proc WriteFile
    AND 1 << TRANSFER_OWN_BIT
    JR TransferFile
.endproc

;; Reads from a file or device. It returns what <TransferFile> does.
;; In: A = TRANSFER_ bits, BC = the number of bytes, DE = the address, IX = the address of the <OpenFile>
.proc ReadFile
    AND 1 << TRANSFER_OWN_BIT
    OR 1 << TRANSFER_READ_BIT
.endproc

;; Transfers bytes of a file or device, and moves the file's place on.
;; In: A = TRANSFER_ bits, BC = the number of bytes, DE = the address, IX = the address of the <OpenFile>
;; Out: A = 0 or the error, zero = set for 0, BC = the number of bytes transferred
.proc TransferFile
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR NZ,WithDevice
    LD [TransferFlags],A
    AND 1 << TRANSFER_SIZE_BIT
    OR B
    OR C
    RET Z
    XOR A
    LD [BytesDone],A
    LD [BytesDone+1],A
    LD [BytesLeft],BC
    LD [TransferPlace],DE
    CALL TransferDiskFile
    LD BC,[BytesDone]
    LD DE,[TransferPlace]
    Advance:
    LD L,[IX+OpenFile::POSITION]
    LD H,[IX+OpenFile::POSITION+1]
    ADD HL,BC
    LD [IX+OpenFile::POSITION],L
    LD [IX+OpenFile::POSITION+1],H
    JR NC,Finish
    INC [IX+OpenFile::POSITION+2]
    JR NZ,Finish
    INC [IX+OpenFile::POSITION+3]
    Finish:
    OR A
    RET NZ
    BIT TRANSFER_SIZE_BIT,[IY+TransferFlags-KernelState]
    JR NZ,Good
    LD A,B
    OR C
    LD A,DOSERR_EOF
    JR Z,Finish
    Good:
    XOR A
    RET
    WithDevice:
    LD H,A
    AND 1 << TRANSFER_OWN_BIT
    LD [IX+OpenFile::OWN_MEMORY],A
    LD A,B
    OR C
    RET Z
    BIT TRANSFER_READ_BIT,H
    JR NZ,FromDevice
    LD L,[IX+FileInfo::VOLUME+2]
    LD H,[IX+FileInfo::VOLUME+3]
    INC HL                              ; write is the second jump of a driver
    INC HL
    INC HL
    PUSH BC
    NextToDevice:
    PUSH DE
    LD A,[IX+OpenFile::OWN_MEMORY]
    CALL GetSegment
    EX DE,HL
    CALL ReadSegment
    EI
    EX DE,HL
    POP DE
    BIT DEVICE_ASCII_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR Z,Send
    CP 'Z' - $40                        ; Ctrl+Z ends a text
    JR Z,EndOfText
    Send:
    PUSH IX
    PUSH BC
    PUSH DE
    PUSH HL
    CALL CallDeviceDriver
    POP HL
    POP DE
    POP BC
    POP IX
    OR A
    JR NZ,Count
    INC DE
    DEC BC
    LD A,B
    OR C
    JR NZ,NextToDevice
    JR Count
    EndOfText:
    XOR A
    INC DE
    DEC BC
    Count:
    POP HL
    OR A                                ; the bytes wanted without those left
    SBC HL,BC
    LD B,H
    LD C,L
    ToAdvance:
    JR Advance
    FromDevice:
    LD L,[IX+FileInfo::VOLUME+2]
    LD H,[IX+FileInfo::VOLUME+3]
    PUSH BC
    RES DEVICE_END_BIT,[IX+FileInfo::DEVICE_FLAGS]
    NextFromDevice:
    PUSH BC
    PUSH IX
    PUSH DE
    PUSH HL
    CALL CallDeviceDriver
    POP HL
    POP DE
    POP IX
    LD C,0                              ; 0 to go on, 1 at the end of the file, 2 at the end of a line
    OR A
    JR Z,Store
    CP DOSERR_EOF
    JR Z,Ended
    CP DOSERR_EOL
    JR NZ,Failed
    BIT DEVICE_BLOCK_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR NZ,Store
    INC C
    Ended:
    INC C
    BIT DEVICE_ASCII_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR NZ,Store
    LD C,0
    Store:
    PUSH DE
    PUSH HL
    LD A,[IX+OpenFile::OWN_MEMORY]
    CALL GetSegment
    EX DE,HL
    LD E,B
    CALL WriteSegment
    EI
    POP HL
    POP DE
    LD A,C
    POP BC
    DEC A
    JR Z,EndOfFile
    INC DE
    DEC BC
    DEC A
    JR Z,Counted
    LD A,B
    OR C
    JR NZ,NextFromDevice
    JR Counted
    Failed:
    POP BC
    JR Counted
    EndOfFile:
    SET DEVICE_END_BIT,[IX+FileInfo::DEVICE_FLAGS]
    Counted:
    POP HL
    OR A
    SBC HL,BC
    LD B,H
    LD C,L
    JR ToAdvance
.endproc

;; Calls a routine of a device's driver.
;; In: HL = its address, A = the character for a write
;; Out: A = 0 or the error, B = the character of a read
.proc CallDeviceDriver
    LD C,[IX+FileInfo::DEVICE_FLAGS]
    JP [HL]
.endproc

;; Transfers bytes of a file on a disk.
;; In: IX = the address of the <OpenFile>, BC = the number of bytes, <TransferFlags>, <TransferPlace> and <BytesLeft>
;;   are set
;; Out: A = 0 or the error, zero = set for 0, BytesDone = the number of bytes
.proc TransferDiskFile
    LD A,DOSERR_HDEAD
    BIT FILE_DELETED_BIT,[IX+OpenFile::MODE]
    RET NZ
    LD A,DOSERR_ACCV
    BIT TRANSFER_READ_BIT,[IY+TransferFlags-KernelState]
    JR Z,CheckWrite
    BIT NO_READING_BIT,[IX+OpenFile::MODE]
    RET NZ
    JR Allowed
    CheckWrite:
    BIT NO_WRITING_BIT,[IX+OpenFile::MODE]
    RET NZ
    LD A,DOSERR_FILRO
    BIT READ_ONLY_BIT,[IX+FileInfo::ATTRIBUTES]
    RET NZ
    Allowed:
    BIT 0,[IY+ChecksWrap-KernelState]
    JR Z,Start
    LD HL,[TransferPlace]
    ADD HL,BC
    LD A,DOSERR_OV64K
    RET C
    Start:
    LD C,[IX+FileInfo::DRIVE]
    LD B,CHECK_SAME_DISK
    CALL CheckDisk
    OR A
    RET NZ
    CALL PrepareTransfer
    RET NZ
    LD BC,[BytesLeft]
    LD A,B
    OR C
    RET Z
    LD DE,[ClusterIndex]
    CALL FollowClusters
    LD [TransferCluster],DE
    RET NZ
    LD BC,[SectorOffset]
    LD A,B
    OR C
    CALL NZ,TransferRest
    RET NZ
    NextRun:
    LD C,[IY+BytesLeft+1-KernelState]
    SRL C                               ; two times 256 bytes for each sector
    JR Z,LastPart
    CALL GoToNextSector
    RET NZ
    SUB [IY+SectorInCluster-KernelState] ; A is 0 here
    LD B,A
    LD DE,[TransferCluster]
    CALL FindFileSector

    ; Clusters that follow each other on the disk are transferred together.
    NextCluster:
    LD A,B
    ADD A,[IY+ClusterSectors-KernelState]
    LD B,A
    CP C
    JR NC,Enough
    PUSH DE
    CALL ReadFatEntry
    EX [SP],HL
    OR A
    INC HL
    SBC HL,DE
    JR NZ,OtherPlace
    INC [IY+ClusterIndex-KernelState]
    JR NZ,Follows
    INC [IY+ClusterIndex+1-KernelState]
    Follows:
    POP HL
    JR NextCluster
    OtherPlace:
    ADD HL,DE
    EX DE,HL
    DEC DE
    POP HL
    LD A,[ClusterSectors]
    JR HaveCount                        ; up to the cluster's end
    Enough:
    LD A,[ClusterSectors]
    SUB B
    ADD A,C
    LD B,C
    HaveCount:
    DEC A                               ; the last sector of this run in its cluster
    LD [SectorInCluster],A
    LD [TransferCluster],DE
    PUSH BC
    CALL TransferSectors
    POP BC
    SLA B                               ; sectors to bytes
    LD C,0
    CALL CountBytes
    SET TRANSFER_NEXT_BIT,[IY+TransferFlags-KernelState]
    JR NextRun
    LastPart:
    LD BC,0
    CALL TransferRest
    RET NZ
    LD DE,[TransferCluster]
    LD [IX+OpenFile::CLUSTER],E
    LD [IX+OpenFile::CLUSTER+1],D
    LD DE,[ClusterIndex]
    LD [IX+OpenFile::INDEX],E
    LD [IX+OpenFile::INDEX+1],D
    RET
.endproc

;; Transfers from a place in the sector at hand to its end, or as many bytes as are left.
;; In: BC = the place in the sector, HL = the address of the <DriveUnit>
;; Out: A = 0 or the error, zero = set for 0
;; Keeps: HL
.proc TransferRest
    PUSH HL
    LD HL,SECTOR_SIZE
    OR A
    SBC HL,BC
    EX DE,HL
    LD HL,[BytesLeft]
    SBC HL,DE
    JR NC,HaveCount
    ADD HL,DE
    LD E,L
    LD D,H
    HaveCount:
    LD A,D
    OR E
    POP HL
    RET Z
    CALL GoToNextSector
    RET NZ
    CALL FindFileSector
    CALL TransferPart
    SET TRANSFER_NEXT_BIT,[IY+TransferFlags-KernelState]
    CALL CountBytes
    XOR A
    RET
.endproc

;; Goes on to the next sector of the file, if the one at hand is done.
;; In: HL = the address of the <DriveUnit>
;; Out: A = 0 or <DOSERR_FILE>, zero = set for 0
;; Keeps: BC, DE, HL
.proc GoToNextSector
    XOR A
    BIT TRANSFER_NEXT_BIT,[IY+TransferFlags-KernelState]
    RET Z
    RES TRANSFER_NEXT_BIT,[IY+TransferFlags-KernelState]
    LD A,[SectorInCluster]
    INC A
    CP [IY+ClusterSectors-KernelState]
    JR NZ,InCluster
    PUSH DE
    LD DE,[ClusterIndex]
    INC DE
    LD [ClusterIndex],DE
    LD DE,[TransferCluster]
    CALL ReadFatEntry
    LD [TransferCluster],DE
    BIT 7,D
    POP DE
    LD A,DOSERR_FILE
    RET NZ
    XOR A
    InCluster:
    LD [SectorInCluster],A
    XOR A
    RET
.endproc

;; Sets <TransferSector> to the sector at hand of the file.
;; In: HL = the address of the <DriveUnit>
;; Keeps: BC, DE, HL
.proc FindFileSector
    PUSH DE
    LD A,[SectorInCluster]
    LD DE,[TransferCluster]
    CALL FindClusterSector
    LD [TransferSector],DE
    POP DE
    RET
.endproc

;; Counts bytes as transferred.
;; In: BC = their number
;; Keeps: A, BC, DE, HL
.proc CountBytes
    PUSH HL
    LD HL,[BytesDone]
    ADD HL,BC
    LD [BytesDone],HL
    LD HL,[BytesLeft]
    SBC HL,BC
    LD [BytesLeft],HL
    POP HL
    RET
.endproc

;; Works out where in the file a transfer starts. A read is cut off at the file's end. For a write the file gets the
;; clusters it needs and its new size, and with <TRANSFER_SIZE_BIT> the clusters after its new end are freed.
;; In: IX = the address of the <OpenFile>, HL = the address of the <DriveUnit>, BytesLeft = the number of bytes
;; Out: A = 0 or the error, zero = set for 0
;; Keeps: HL
.proc PrepareTransfer
    PUSH HL
    LD C,[IX+OpenFile::POSITION]
    LD B,[IX+OpenFile::POSITION+1]
    LD E,[IX+OpenFile::POSITION+2]
    LD D,[IX+OpenFile::POSITION+3]
    PUSH DE
    PUSH BC
    CALL SplitPosition
    JR NZ,Checked
    LD [ClusterIndex],DE
    LD [SectorInCluster],A
    LD [SectorOffset],BC
    POP HL                              ; now the place of the last byte, in DE and BC
    LD DE,[BytesLeft]
    DEC DE
    ADD HL,DE
    EX [SP],HL
    POP BC
    EX DE,HL
    EX [SP],HL
    PUSH HL
    LD HL,0
    BIT TRANSFER_SIZE_BIT,[IY+TransferFlags-KernelState]
    JR Z,HaveLast
    DEC HL                              ; for the size alone the last byte is the one before the place
    HaveLast:
    ADC HL,DE
    EX DE,HL
    BIT 7,D
    JR NZ,FreeAll                       ; nothing is left of the file
    POP HL
    PUSH DE
    PUSH BC
    CALL SplitPosition
    JR NZ,Checked
    PUSH DE
    LD C,[IX+FileInfo::SIZE]            ; the place of the file's last byte now
    LD B,[IX+FileInfo::SIZE+1]
    LD E,[IX+FileInfo::SIZE+2]
    LD D,[IX+FileInfo::SIZE+3]
    LD A,B
    OR C
    DEC BC
    JR NZ,HaveOldLast                   ; BC and DE have it, or the index is $FFFF for an empty file
    OR D
    OR E
    DEC DE
    HaveOldLast:
    PUSH DE
    PUSH BC
    CALL NZ,SplitPosition
    EXX                                 ; the difference of the two places goes into the other registers
    POP HL
    POP DE
    EXX
    POP BC
    Checked:
    JR NZ,Failed3
    EXX
    POP BC
    XOR A
    SBC HL,BC
    EX [SP],HL
    EX DE,HL
    SBC HL,DE
    EXX

    ; The flags kept: zero is clear for an empty file, and carry is set if the last byte is past the file's end.
    BIT 7,D
    EX AF,AF'
    BIT TRANSFER_READ_BIT,[IY+TransferFlags-KernelState]
    JP NZ,CutRead
    PUSH HL
    LD H,B                              ; the clusters to add, minus 1
    LD L,C
    INC DE
    OR A
    SBC HL,DE
    LD C,L
    LD B,H
    INC BC
    JR NC,MoreClusters                  ; there are some
    ADD HL,DE
    EX DE,HL
    POP HL
    BIT TRANSFER_SIZE_BIT,[IY+TransferFlags-KernelState]
    JR Z,SetSize
    CALL FollowClusters
    JR NZ,Failed1                       ; a slip: two words are on the stack, as for <Failed2>
    PUSH DE
    CALL ReadFatEntry
    BIT 7,D
    CALL Z,FreeClusters
    POP DE
    LD B,$FF                            ; the file's last cluster
    CALL WriteLastingFatEntry
    LD C,[IX+OpenFile::FIRST]
    LD B,[IX+OpenFile::FIRST+1]
    SCF                                 ; the size changes
    EX AF,AF'
    JR NewFirst
    FreeAll:
    EXX
    EX AF,AF'
    POP HL
    LD E,[IX+OpenFile::FIRST]
    LD D,[IX+OpenFile::FIRST+1]
    LD A,D
    OR E
    CALL NZ,FreeClusters
    PUSH DE
    LD BC,0
    JR NewFirst
    MoreClusters:
    POP HL
    LD A,[IY+TransferFlags-KernelState]
    AND 1 << TRANSFER_CLEAR_BIT
    CALL AllocateClusters
    JR NZ,Failed2
    DEC DE
    BIT 7,D                             ; the file was empty
    JR NZ,NewFirst
    PUSH BC
    CALL FollowClusters
    POP BC
    JR NZ,Failed2
    CALL WriteFatEntry
    JR SetSize
    Failed3:
    POP DE
    Failed2:
    POP DE
    Failed1:
    POP DE
    RET
    NewFirst:
    LD [IX+OpenFile::FIRST],C
    LD [IX+OpenFile::FIRST+1],B
    XOR A
    LD [IX+OpenFile::CLUSTER],C
    LD [IX+OpenFile::CLUSTER+1],B
    LD [IX+OpenFile::INDEX],A
    LD [IX+OpenFile::INDEX+1],A
    SetSize:
    SET FILE_CHANGED_BIT,[IX+OpenFile::MODE]
    EXX
    EX AF,AF'
    JR NZ,Longer
    JR NC,SetPastEnd
    Longer:
    INC BC                              ; the size is the place of the last byte, plus 1
    LD A,B
    OR C
    JR NZ,StoreSize
    INC DE
    StoreSize:
    LD [IX+FileInfo::SIZE],C
    LD [IX+FileInfo::SIZE+1],B
    LD [IX+FileInfo::SIZE+2],E
    LD [IX+FileInfo::SIZE+3],D
    SetPastEnd:
    POP BC                              ; how far the last byte is before the old one, minus 1
    POP DE
    LD A,B
    OR C
    DEC BC
    JR NZ,Different
    DEC HL
    Different:
    BIT 7,H
    JR Z,Within
    LD A,H
    AND L
    INC A
    LD HL,$FFFF
    JR NZ,StorePastEnd
    INC HL
    SBC HL,BC
    JR NZ,StorePastEnd
    DEC HL
    JR StorePastEnd
    Within:
    LD HL,0
    StorePastEnd:
    LD [BytesPastEnd],HL
    EXX
    XOR A
    RET

    ; A read: the bytes up to the file's end.
    CutRead:
    EX AF,AF'
    POP DE
    EX [SP],HL
    JR NZ,NothingLeft
    JR NC,Good
    EXX
    LD A,H
    AND L
    INC A
    EXX
    JR NZ,NothingLeft
    ADD HL,DE
    JR C,StoreLeft
    NothingLeft:
    LD HL,$FFFF
    StoreLeft:
    INC HL
    LD [BytesLeft],HL
    Good:
    XOR A
    POP HL
    RET
.endproc

;; Splits a place in a file into cluster, sector and byte.
;; In: DE and BC = the place's high and low half, HL = the address of the <DriveUnit>
;; Out: zero = set, DE = the cluster's number in the file, A = the sector in it, BC = the byte in the sector, or zero =
;; clear and A = <DOSERR_FILE> for a place that no cluster can have
;; Keeps: HL
.proc SplitPosition
    PUSH HL
    LD A,B
    SRL D                               ; divided by 512
    RR E
    RRA
    LD B,0
    RL B
    PUSH BC
    LD BC,DriveUnit::SECTOR_MASK
    ADD HL,BC
    PUSH AF
    AND [HL]
    LD C,A
    LD A,[HL]
    INC A
    LD [ClusterSectors],A
    POP AF
    INC HL
    LD B,[HL]
    JR NextShift
    Shift:
    SRL D
    RR E
    RRA
    NextShift:
    DJNZ Shift
    INC D
    DEC D
    JR NZ,TooFar
    BIT 7,E
    JR NZ,TooFar
    LD D,E
    LD E,A
    LD A,C
    .byte $21                          ; `ld hl`, which skips the next instruction
    TooFar:
    LD A,DOSERR_FILE
    POP BC
    POP HL
    RET
.endproc

;; Finds a cluster of a file by its number. It starts from the cluster of the last transfer, if that one comes before.
;; In: DE = the number, IX = the address of the <OpenFile>, HL = the address of the <DriveUnit>
;; Out: A = 0 or <DOSERR_FILE>, zero = set for 0, DE = the cluster
;; Keeps: HL
.proc FollowClusters
    PUSH HL
    EX DE,HL
    LD E,[IX+OpenFile::CLUSTER]
    LD D,[IX+OpenFile::CLUSTER+1]
    LD A,D
    OR E
    JR Z,NoClusters
    LD C,[IX+OpenFile::INDEX]
    LD B,[IX+OpenFile::INDEX+1]
    SBC HL,BC
    JR NC,FromHere
    ADD HL,BC
    LD E,[IX+OpenFile::FIRST]
    LD D,[IX+OpenFile::FIRST+1]
    FromHere:
    EX [SP],HL
    POP BC
    Next:
    LD A,B
    OR C
    RET Z
    DEC BC
    CALL ReadFatEntry
    BIT 7,D
    JR Z,Next
    .byte $3E                          ; `ld a`, which skips the next instruction
    NoClusters:
    POP HL
    LD A,DOSERR_FILE
    OR A
    RET
.endproc
