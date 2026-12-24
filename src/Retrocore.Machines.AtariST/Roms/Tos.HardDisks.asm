; retrocore: style=strict
;; TOS: THE HARD DISKS
;;
;; The checksum of the ROM, and the XBIOS calls that read and write sectors of a hard disk on the DMA port or, in TOS
;; 2.06, on an IDE port. A disk's driver, which the start loads from its first sector, takes over later. Tos.asm
;; describes the system as a whole.

.if TOS_VERSION >= $206
;; Works out the checksum (CRC-16) of every second or every byte of a block. <ChecksumTable> has what a high byte comes
;; to.
;; In: 4,a7 = the first byte, 8,a7 = the number of bytes, $C,a7 = the distance from each byte to the next
;; Out: d0 = the checksum
.proc Checksum
    .enum Frame
        PLACE = 4
        COUNT = 8
        STEP = $C
    .endenum
    movea.l [Frame::PLACE,a7],a0
    move.l [Frame::COUNT,a7],d2
    movea.w [Frame::STEP,a7],a1
    clr.w d0
    clr.w d1
    clr.w d3
    lea [ChecksumTable],a2
    NextByte:
    move.w d0,d1
    lsl.w #8,d0
    lsr.w #8,d1
    move.b [a0],d3
    adda.l a1,a0
    eor.b d3,d1
    add.w d1,d1
    move.w [0,a2,d1.w],d4
    eor.w d4,d0
    subq.l #1,d2
    bne NextByte
    rts
.endproc
.endif

;; The XBIOS call `DMAread`: reads sectors of a hard disk: device 0 to 7 of the DMA port, or in TOS 2.06 device 16, the
;; IDE port's. In 2.06, 8 to 15 stand for 0 to 7 too.
;; Out: d0 = 0, or an error's code: <ERROR_READ_FAULT> for a device's own status, <ERROR_NO_DEVICE>, or -1 when the time
;;   is over
.proc ReadHardDisk
    .enum Frame
        SECTOR = 4
        COUNT = 8
        BUFFER = $A
        DEVICE = $E
    .endenum
    move.b #0,[DiskWrites]
    move.w #HARD_DISK_READ,d1
    bra WriteHardDisk::HasCommand
.endproc

;; The XBIOS call `DMAwrite`: writes sectors of a hard disk, which are numbered as in <ReadHardDisk>.
;; Out: d0 = as in <ReadHardDisk>, with <ERROR_WRITE_FAULT> for the status
.proc WriteHardDisk
    .enum Frame
        SECTOR = 4
        COUNT = 8
        BUFFER = $A
        DEVICE = $E
    .endenum
    move.b #1,[DiskWrites]
    move.w #HARD_DISK_WRITE,d1
    HasCommand:
    .if TOS_VERSION >= $206
    cmpi.w #IDE_DEVICE,[Frame::DEVICE,a7]
    bhi.w NoDevice
    cmpi.w #IDE_DEVICE - 1,[Frame::DEVICE,a7]
    bhi IsIde
    .else
    moveq #ERROR_NO_DEVICE,d0
    cmpi.w #LAST_DMA_DEVICE,[Frame::DEVICE,a7]
    bhi Done
    .endif

    ; The command for the DMA port: its code, the sector's number, the count and 0. <SendDiskCommand> adds the device to
    ; the first byte.
    lea [DiskCommand],a0
    move.b d1,[a0]+
    move.b [5,a7],[a0]+
    move.b [6,a7],[a0]+
    move.b [7,a7],[a0]+
    move.b [9,a7],[a0]+
    clr.b [a0]
    move.w [Frame::DEVICE,a7],d0
    .if TOS_VERSION < $206
    ; D1: the bytes, which <SetDmaCount> makes sectors again.
    moveq #0,d1
    move.w [Frame::COUNT,a7],d1
    lsl.l #8,d1
    add.l d1,d1
    .endif
    moveq #DISK_COMMAND_BYTES,d2
    movea.l [Frame::BUFFER,a7],a0
    tst.b [DiskWrites]
    bne WritesSectors
    .if TOS_VERSION >= $206
    bsr.w ReadDmaPort
    bra.w TestStatus
    WritesSectors:
    bsr.w WriteDmaPort
    bra.w TestStatus

    ; No IDE port.
    NoIdePort:
    movea.l a1,a7
    move.l a0,[BusErrorVector].w
    bra.w NoDevice

    ; The IDE port gives a bus error where there is none.
    IsIde:
    movea.l [BusErrorVector].w,a0
    movea.l a7,a1
    move.l #NoIdePort,[BusErrorVector].w
    tst.b [IdeControl]
    movea.l a1,a7
    move.l a0,[BusErrorVector].w
    move.b [$F,a7],d0
    bsr.w SelectIdeDisk
    beq NoDevice

    ; The disk is there: it says what it is, and from that come its heads and the sectors of a track, which its driver
    ; would otherwise know.
    moveq #2,d0
    add.l [_hz_200].w,d0
    Wait:
    cmp.l [_hz_200].w,d0
    bcc Wait
    pea [DiskIdentity]
    move.w [$12,a7],-[a7]
    bsr.w IdentifyIdeDisk
    addq.w #6,a7
    tst.w d0
    bmi Done
    bne HasFailed
    moveq #2,d0
    add.l [_hz_200].w,d0
    Wait2:
    cmp.l [_hz_200].w,d0
    bcc Wait2
    pea [DiskIdentity]
    bsr.w GetIdeShape
    addq.w #4,a7

    ; The call's arguments go on with the heads and the sectors.
    move.w [Frame::DEVICE,a7],-[a7]
    move.l [$C,a7],-[a7]
    move.w [Frame::COUNT + 6,a7],-[a7]
    move.l [$C,a7],-[a7]
    move.w d2,-[a7]
    move.w d1,-[a7]
    tst.b [DiskWrites]
    bne WritesIde
    bsr.w ReadIdeDisk
    bra HasStatus
    WritesIde:
    bsr.w WriteIdeDisk
    HasStatus:
    adda.w #16,a7
    TestStatus:
    tst.w d0
    ble Done
    .else
    bsr ReadDmaPort
    bra TestStatus
    WritesSectors:
    bsr WriteDmaPort
    TestStatus:
    tst.w d0
    beq Done
    bmi Done
    .endif
    HasFailed:
    moveq #ERROR_READ_FAULT,d0
    tst.b [DiskWrites]
    beq Done
    moveq #ERROR_WRITE_FAULT,d0
    Done:
    rts
    .if TOS_VERSION >= $206
    NoDevice:
    moveq #ERROR_NO_DEVICE,d0
    bra Done
    .endif
.endproc

;; Reads sectors from the DMA port, for <ReadHardDisk>.
.proc ReadDmaPort
    bsr StartDmaRead
    rts
.endproc

;; Writes sectors to the DMA port, for <WriteHardDisk>.
.proc WriteDmaPort
    bsr.w StartDmaWrite
    rts
.endproc

;; Waits up to three seconds for a device's answer to a whole command.
;; Out: d0 = 0, or -1 when the time is over; negative = set when it is
.proc WaitForLastAnswer
    move.l #DISK_STATUS_PATIENCE,d0
    bra WaitForDiskAnswer::Wait
.endproc

;; Waits up to a tenth of a second for a device's answer to a byte of a command, in TOS 2.06 after a pause of more than
;; two of <_hz_200>'s ticks.
;; Out: d0 = 0, or -1 when the time is over; negative = set when it is
.proc WaitForDiskAnswer
    moveq #DISK_BYTE_PATIENCE,d0
    Wait:
    .if TOS_VERSION >= $206
    move.l d0,-[a7]
    moveq #2,d0
    add.l [_hz_200].w,d0
    Pause:
    cmp.l [_hz_200].w,d0
    bge Pause
    move.l [a7]+,d0
    .endif
    add.l [_hz_200].w,d0
    NextTest:
    cmp.l [_hz_200].w,d0
    bcs IsLate
    btst #DISK_DONE_BIT,[Mfp].w
    bne NextTest
    moveq #0,d0
    rts
    IsLate:
    moveq #-1,d0
    rts
.endproc

;; Waits for the answer to a whole command, and reads its status. The next command may follow after more than two ticks.
;; In: d1 = the DMA chip's mode for the status
;; Out: d0 = the status, or -1 when the time is over
.proc ReadDiskStatus
    bsr WaitForLastAnswer
    bmi HasStatus
    move.w d1,[DmaMode].w
    move.w [DmaData].w,d0
    and.w #$FF,d0
    HasStatus:
    move.l [_hz_200].w,[NextCommandTime]
    addq.l #2,[NextCommandTime]
    rts
.endproc

;; Gives the DMA chip back to the floppy controller.
.proc LeaveDmaPort
    move.w #DMA_COMMAND,[DmaMode].w
    .if TOS_VERSION >= $206
    sf [flock].w
    .else
    clr.w [flock].w
    .endif
    rts
.endproc

;; Waits until <NextCommandTime> is over.
;; Keeps: d0-d7, a0-a6
.proc WaitForPause
    move.l d0,-[a7]
    move.l [NextCommandTime],d0
    Wait:
    cmp.l [_hz_200].w,d0
    bcc Wait
    move.l [a7]+,d0
    rts
.endproc

;; Reads sectors from the DMA port, with the command in <DiskCommand>. The change of the direction clears the DMA chip.
;; In TOS 2.06, a look at <DmaMode> gives a bus error on a machine without the chip.
;; In: a0 = the buffer, d0 = the device, d2 = the command's bytes
;; Out: d0 = the status, -1 when the time is over, or in TOS 2.06 <ERROR_NO_DEVICE>
.proc StartDmaRead
    .if TOS_VERSION >= $206
    movea.l [BusErrorVector].w,a1
    movea.l a7,a2
    move.l #NoDmaChip,[BusErrorVector].w
    tst.w [DmaMode].w
    move.l a1,[BusErrorVector].w
    movea.l a2,a7
    .endif
    st [flock].w
    bsr WaitForPause
    movea.w #DmaData & $FFFF,a1
    bsr.w SetDmaAddress
    move.w #DMA_WRITE | DMA_COUNT,[DmaMode - DmaData,a1]
    bsr.w DmaPause
    move.w #DMA_COUNT,[DmaMode - DmaData,a1]
    bsr.w DmaPause
    bsr.w SetDmaCount
    lea [DiskCommand],a0
    moveq #0,d1
    bsr SendDiskCommand
    bra LeaveDmaPort
.endproc

;; Writes sectors to the DMA port, with the command in <DiskCommand>.
;; In: a0 = the buffer, d0 = the device, d2 = the command's bytes
;; Out: d0 = the status, -1 when the time is over, or in TOS 2.06 <ERROR_NO_DEVICE>
.proc StartDmaWrite
    .if TOS_VERSION >= $206
    movea.l [BusErrorVector].w,a1
    movea.l a7,a2
    move.l #NoDmaChip,[BusErrorVector].w
    tst.w [DmaData].w
    move.l a1,[BusErrorVector].w
    movea.l a2,a7
    .endif
    st [flock].w
    bsr WaitForPause
    movea.w #DmaData & $FFFF,a1
    bsr SetDmaAddress
    move.w #DMA_COUNT,[DmaMode - DmaData,a1]
    .if TOS_VERSION >= $206
    bsr.w DmaPause
    .else
    bsr DmaPause
    .endif
    move.w #DMA_WRITE | DMA_COUNT,[DmaMode - DmaData,a1]
    bsr DmaPause
    bsr SetDmaCount
    move.l #DMA_WRITE,d1
    bsr SendDiskCommand
    .if TOS_VERSION >= $206
    bra.w LeaveDmaPort
    .else
    bra LeaveDmaPort
    .endif
.endproc

.if TOS_VERSION >= $206
;; The bus error of <StartDmaRead> and <StartDmaWrite>.
;; In: a1 = the vector of the bus error before, a2 = the stack before
;; Out: d0 = <ERROR_NO_DEVICE>
.proc NoDmaChip
    moveq #ERROR_NO_DEVICE,d0
    movea.l a2,a7
    move.l a1,[BusErrorVector].w
    rts
.endproc
.endif

;; Sends a command to a device of the DMA port and waits for its status.
;; In: d0 = the device, d1 = <DMA_WRITE>'s bit to write or 0 to read, d2 = the command's bytes, a1 = <DmaData>'s address
;; Out: d0 = the status, or -1 when the time is over
.proc SendDiskCommand
    ; The first byte goes with the line low that tells it from the others, and has the device in its high three bits.
    move.b #DMA_DISK,d1
    move.w d1,[DmaMode - DmaData,a1]
    move.b #DMA_DISK | DMA_NOT_FIRST,d1
    lea [DiskCommand],a2
    lsl.b #5,d0
    or.b d0,[a2]
    subq.w #2,d2
    NextByte:
    swap d1
    move.b [a2]+,d1
    swap d1
    move.l d1,[a1]
    bsr.w WaitForDiskAnswer
    bmi Done
    dbf d2,NextByte

    ; The last byte, after which the DMA chip is let go.
    move.w d1,[DmaMode - DmaData,a1]
    move.b #0,d1
    swap d1
    move.b [a2],d1
    swap d1
    move.l d1,[a1]
    move.b #DMA_DISK | DMA_NOT_FIRST,d1
    bsr.w ReadDiskStatus
    Done:
    rts
.endproc

;; Sets the DMA chip's address, the low byte first.
;; In: a0 = the buffer
;; Keeps: d0-d7, a0-a6
.proc SetDmaAddress
    move.l a0,-[a7]
    move.b [3,a7],[DmaLow].w
    move.b [2,a7],[DmaMiddle].w
    move.b [1,a7],[DmaHigh].w
    addq.l #4,a7
    rts
.endproc

.if TOS_VERSION >= $206
;; Lets the DMA chip move up to 255 sectors.
;; In: a1 = <DmaData>'s address
;; Keeps: d0-d7, a0-a6
.proc SetDmaCount
    move.w #255,[a1]
    rts
.endproc
.else
;; Allows the DMA chip a number of sectors, by their bytes. It is four times as many, as the second shift goes the wrong
;; way, but the disk stops when it has moved its own.
;; In: a1 = <DmaData>'s address, d1 = the bytes
;; Keeps: d0-d7, a0-a6
.proc SetDmaCount
    move.l d1,-[a7]
    lsr.l #8,d1
    add.l d1,d1
    move.w d1,[a1]
    move.l [a7]+,d1
    rts
.endproc
.endif

;; Gives the DMA chip time for a change of its mode.
;; Keeps: d0-d7, a0-a6
.proc DmaPause
    tst.b [Mfp].w
    tst.b [Mfp].w
    tst.b [Mfp].w
    tst.b [Mfp].w
    rts
.endproc

.if TOS_VERSION >= $206
;; Waits up to ten seconds for the IDE disk's interrupt, and reads its status.
;; Out: d0 = -1 when the time is over, the disk's error, its status when it has or wants data, and otherwise 0
.proc WaitForIdeDisk
    move.l #IDE_PATIENCE,d0
    add.l [_hz_200].w,d0
    Wait:
    btst #DISK_DONE_BIT,[Mfp].w
    beq HasAnswer
    cmp.l [_hz_200].w,d0
    bhi Wait
    moveq #-1,d0
    bra Done
    HasAnswer:
    moveq #0,d0
    move.b [IdeCommand],d0
    btst #IdeStatus::ERROR,d0
    bne HasFailed
    btst #IdeStatus::DATA,d0
    bne Done
    moveq #0,d0
    bra Done
    HasFailed:
    move.b [IdeError],d0
    Done:
    rts
.endproc

;; Reads sectors of the IDE disk.
;; Out: d0 = 0, or what <WaitForIdeDisk> found wrong
.proc ReadIdeDisk
    .enum Frame
        HEADS = 4
        TRACK_SECTORS = 6
        SECTOR = 8
        COUNT = $C
        BUFFER = $E
        DEVICE = $12
    .endenum
    bsr.w SetIdeSector
    movea.l [Frame::BUFFER,a7],a0
    move.b [$D,a7],[IdeCount]
    move.w [Frame::COUNT,a7],d1
    subq.w #1,d1
    move.b #0,[IdeControl]
    move.b #IDE_READ,[IdeCommand]
    NextSector:
    bsr WaitForIdeDisk
    tst.w d0
    bmi Done
    btst #IdeStatus::DATA,d0
    beq Done
    bsr.w ReadIdeWords
    dbf d1,NextSector
    moveq #0,d0
    Done:
    rts
.endproc

;; Writes sectors of the IDE disk.
;; Out: d0 = 0, or what <WaitForIdeDisk> found wrong
.proc WriteIdeDisk
    .enum Frame
        HEADS = 4
        TRACK_SECTORS = 6
        SECTOR = 8
        COUNT = $C
        BUFFER = $E
        DEVICE = $12
    .endenum
    bsr SetIdeSector
    movea.l [Frame::BUFFER,a7],a0
    move.b [$D,a7],[IdeCount]
    move.w [Frame::COUNT,a7],d1
    subq.w #1,d1
    move.b #0,[IdeControl]
    move.b #IDE_WRITE,[IdeCommand]

    ; The disk takes the first sector as soon as it can, without an interrupt.
    WaitForData:
    btst #IdeStatus::DATA,[IdeControl]
    beq WaitForData
    NextSector:
    bsr.w WriteIdeWords
    bsr.w WaitForIdeDisk
    tst.w d0
    bmi Done
    btst #IdeStatus::DATA,d0
    beq Done
    dbf d1,NextSector
    moveq #0,d0
    Done:
    rts
.endproc

;; Gives the IDE disk the cylinder, the head and the sector of a sector's number, for <ReadIdeDisk> and <WriteIdeDisk>.
.proc SetIdeSector
    .enum Frame
        HEADS = 8
        TRACK_SECTORS = $A
        SECTOR = $C
        DEVICE = $16
    .endenum
    move.l [Frame::SECTOR,a7],d1
    move.w [Frame::HEADS,a7],d2
    move.w [Frame::TRACK_SECTORS,a7],d0
    mulu d0,d2
    divu d2,d1
    move.b d1,[IdeCylinderLow]
    lsr.l #8,d1
    move.b d1,[IdeCylinderHigh]
    lsr.l #8,d1
    divu d0,d1
    move.w [Frame::DEVICE,a7],d0
    andi.b #7,d0
    lsl.b #4,d0
    or.b d0,d1
    move.b d1,[IdeHead]
    swap d1
    addq.w #1,d1
    move.b d1,[IdeSector]
    rts
.endproc

;; Reads the block in which the IDE disk says what it is.
;; Out: d0 = 0, or what <WaitForIdeDisk> found wrong
.proc IdentifyIdeDisk
    .enum Frame
        DEVICE = 4
        BUFFER = 6
    .endenum
    move.w [Frame::DEVICE,a7],d0
    andi.b #7,d0
    lsl.b #4,d0
    move.b d0,[IdeHead]
    movea.l [Frame::BUFFER,a7],a0
    move.b #0,[IdeControl]
    move.b #IDE_IDENTIFY,[IdeCommand]
    bsr.w WaitForIdeDisk
    tst.w d0
    bmi Done
    btst #IdeStatus::DATA,d0
    beq Done
    bsr ReadIdeWords
    moveq #0,d0
    Done:
    rts
.endproc

;; Reads a sector's words from the IDE disk.
;; In: a0 = the buffer
;; Out: a0 = the buffer's end
;; Keeps: d1-d7, a2-a6
.proc ReadIdeWords
    moveq #SECTOR_WORDS / 8 - 1,d0
    lea [IdeData],a1
    NextWords:
    move.w [a1],[a0]+
    move.w [a1],[a0]+
    move.w [a1],[a0]+
    move.w [a1],[a0]+
    move.w [a1],[a0]+
    move.w [a1],[a0]+
    move.w [a1],[a0]+
    move.w [a1],[a0]+
    dbf d0,NextWords
    rts
.endproc

;; Writes a sector's words to the IDE disk.
;; In: a0 = the buffer
;; Out: a0 = the buffer's end
;; Keeps: d1-d7, a2-a6
.proc WriteIdeWords
    moveq #SECTOR_WORDS / 8 - 1,d0
    lea [IdeData],a1
    NextWords:
    move.w [a0]+,[a1]
    move.w [a0]+,[a1]
    move.w [a0]+,[a1]
    move.w [a0]+,[a1]
    move.w [a0]+,[a1]
    move.w [a0]+,[a1]
    move.w [a0]+,[a1]
    move.w [a0]+,[a1]
    dbf d0,NextWords
    rts
.endproc

;; Chooses the IDE disk, and waits up to five seconds until it is ready.
;; In: d0 = the device
;; Out: d0 = 1 when it is, and otherwise 0; zero = set for 0
.proc SelectIdeDisk
    andi.b #7,d0
    lsl.b #4,d0
    move.b d0,[IdeHead]
    move.b #IDE_READY,d1
    move.l #5 * 200,d0
    add.l [_hz_200].w,d0
    Wait:
    cmp.b [IdeControl],d1
    beq IsReady
    cmp.l [_hz_200].w,d0
    bcc Wait
    moveq #0,d0
    rts
    IsReady:
    moveq #1,d0
    rts
.endproc

;; Finds the shape of the IDE disk from its block. A Conner CP2024 gets its own, as it doesn't say.
;; Out: d0 = the cylinders, d1 = the heads, d2 = the sectors of a track
.proc GetIdeShape
    .enum Frame
        IDENTITY = 4
    .endenum
    movea.l [Frame::IDENTITY,a7],a0
    adda.w #IDE_MODEL,a0
    move.l a0,-[a7]
    pea [ConnerCp2024]
    move.w #6,-[a7]
    bsr AreSame
    adda.w #10,a7
    tst.w d0
    bne IsOther
    move.w #615,d0
    move.w #4,d1
    move.w #17,d2
    bra Done
    IsOther:
    movea.l [Frame::IDENTITY,a7],a0
    move.w [IDE_CYLINDERS,a0],d0
    move.w [IDE_HEADS,a0],d1
    move.w [IDE_TRACK_SECTORS,a0],d2
    Done:
    rts
.endproc

;; The name of the model that <GetIdeShape> knows: it only looks for the second part, <ConnerCp2024>, and nothing uses
;; the first.
ConnerModel:
    .byte "Conner", 0, 0
ConnerCp2024:
    .byte "CP2024", 0, 0

.if TOS_VERSION >= $206
;; Compares two texts.
;; Out: d0 = 0 when they are the same; zero = set when they are
;; Keeps: d1-d7, a0-a6
.proc AreSame
    .enum Frame
        BYTES = $10
        FIRST = $12
        SECOND = $16
    .endenum
    movem.l d1/a0-a1,-[a7]
    move.w [Frame::BYTES,a7],d1
    subq.w #1,d1
    movea.l [Frame::FIRST,a7],a0
    movea.l [Frame::SECOND,a7],a1
    moveq #1,d0
    NextByte:
    cmpm.b [a0]+,[a1]+
    bne Done
    dbf d1,NextByte
    moveq #0,d0
    Done:
    movem.l [a7]+,d1/a0-a1
    rts
.endproc
.endif
.endif
