; retrocore: style=strict
;; TOS: THE FLOPPY DRIVES
;;
;; The floppy driver: moving a drive's head, reading, writing, checking and formatting sectors through the DMA chip, and
;; watching the drives between calls. In these routines A1 has the address of the drive's <DriveState>, A5 is 0, A6 has
;; the address of <DmaMode>, D7 a value for the floppy controller or from it, and D6 a command. Tos.asm describes the
;; system as a whole.

;; Finds out whether there is a drive, by moving its head to track 0.
;; In: a7 = the stack, which after the return address has <FloppyFrame>'s arguments, of which only the drive matters
;; Out: d0 = 0, or the error's code
.proc ResetDrive
    lea [DriveStates],a1
    tst.w [FloppyFrame::DRIVE,a7]
    beq IsDriveA
    lea [DriveStates + DriveState::SIZE + DriveState::TRACK],a1
    IsDriveA:
    move.w [seekrate],[DriveState::STEP_RATE,a1]

    ; A drive that hasn't its head at track 0 after the first command gets a move to track 10 before the second.
    moveq #ERROR_GENERAL,d0
    clr.w [DriveState::TRACK,a1]
    bsr.w StartFloppy
    bsr.w SelectDrive
    move.w #TRACK_UNKNOWN,[DriveState::TRACK,a1]
    bsr.w GoToTrack0
    beq Tried
    moveq #RESET_TRACK,d7
    bsr.w SeekTrack
    bne Fails
    bsr.w GoToTrack0
    Tried:
    beq.w EndFloppy
    Fails:
    bra.w EndWithError
.endproc

.if TOS_VERSION < $102

;; The XBIOS call `Floprd`, which reads sectors of one track.
;; In: a7 = the stack, which after the return address has <FloppyFrame>'s arguments
;; Out: d0 = 0, or the error's code
.proc ReadFloppy
    bsr.w ChooseDisk
    moveq #ERROR_READ,d0
    bsr.w StartFloppy
    Retry:
    bsr.w SelectDrive
    bsr.w GoToTrack
    bne.w TryAgain
    move.w #ERROR_GENERAL & $FFFF,[FloppyError]

    ; The change of the direction clears the DMA chip, which then gets the number of sectors.
    move.w #DMA_COUNT,[a6]
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    move.w #DMA_COUNT,[a6]
    move.w [FloppyCount,a5],[DmaData]
    move.w #DMA_COMMAND,[a6]
    move.w #FDC_READ_SECTORS,d7
    bsr.w WriteFdc

    ; Waits for the end.
    move.l #FDC_PATIENCE,d7
    movea.l [FloppyBufferEnd,a5],a2
    Wait:
    btst #DISK_DONE_BIT,[Mfp]
    beq CommandDone
    subq.l #1,d7
    beq DoStopFdc
    move.b [DmaHigh],[$9DB,a5]
    move.b [DmaMiddle],[$9DC,a5]
    move.b [DmaLow],[$9DD,a5]
    cmpa.l [$9DA,a5],a2
    bgt Wait
    bsr.w StopFdc
    bra CommandDone
    DoStopFdc:
    move.w #ERROR_NOT_READY & $FFFF,[$9E0,a5]
    bsr.w StopFdc
    bra TryAgain

    ; First the DMA chip's state, and then the floppy controller's.
    CommandDone:
    move.w #DMA_COUNT,[a6]
    move.w [a6],d0
    btst #DMA_OK_BIT,d0
    beq TryAgain
    move.w #DMA_COMMAND,[a6]
    bsr.w ReadStatus
    and.b #1 << CHECK_BIT | 1 << NO_SECTOR_BIT,d0
    beq.w EndFloppy
    bsr SetFloppyError
    ; Before the third and last try the head moves to track 0 and back.
    TryAgain:
    cmpi.w #LAST_RETRY,[$9B0,a5]
    bne CountRetry
    bsr.w ReseekTrack
    CountRetry:
    subq.w #1,[$9B0,a5]
    bpl.w Retry
    bra.w EndWithError
.endproc

.else

;; The XBIOS call `Floprd`, which reads sectors of one track.
;; In: a7 = the stack, which after the return address has <FloppyFrame>'s arguments
;; Out: d0 = 0, or the error's code
.proc ReadFloppy
    bsr.w ChooseDisk
    moveq #ERROR_READ,d0
    bsr.w StartFloppy
    Retry:
    bsr.w SelectDrive
    bsr.w GoToTrack
    bne.w TryAgain
    NextSector:
    move.w #ERROR_GENERAL & $FFFF,[FloppyError]

    ; The change of the direction clears the DMA chip, which then gets the number of sectors.
    move.w #DMA_COUNT,[a6]
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    move.w #DMA_COUNT,[a6]
    move.w #1,[DmaData]
    move.w #DMA_COMMAND,[a6]
    move.w #FDC_READ_SECTOR,d7
    bsr.w WriteFdc

    ; Waits for the end.
    .if TOS_VERSION >= $106
    move.l [_hz_200],d7
    add.l #FDC_TICKS,d7
    .else
    move.l #FDC_PATIENCE,d7
    .endif
    Wait:
    .if TOS_VERSION < $104
    btst #DISK_DONE_BIT,[Mfp]
    .else
    btst #DISK_DONE_BIT,[Mfp - ADDRESSES,a5]
    .endif
    beq CommandDone
    .if TOS_VERSION >= $106
    cmp.l [_hz_200],d7
    bhi Wait
    .else
    subq.l #1,d7
    bne Wait
    .endif
    move.w #ERROR_NOT_READY & $FFFF,[FloppyError,a5]
    bsr.w StopFdc
    bra TryAgain

    ; First the DMA chip's state, and then the floppy controller's.
    CommandDone:
    move.w #DMA_COUNT,[a6]
    move.w [a6],d0
    btst #DMA_OK_BIT,d0
    beq TryAgain
    move.w #DMA_COMMAND,[a6]
    bsr.w ReadStatus
    and.b #READ_ERRORS,d0
    bne HasError

    ; On to the next sector.
    move.w #FLOPPY_RETRIES,[RetriesLeft,a5]
    addq.w #1,[FloppySector,a5]
    addi.l #SECTOR_BYTES,[FloppyBuffer,a5]
    subq.w #1,[FloppyCount,a5]
    beq.w EndFloppy
    bsr.w SetSectorAndAddress
    .if TOS_VERSION < $104
    bra.w NextSector
    .else
    BranchOver bra, NextSector
    .endif
    HasError:
    bsr SetFloppyError
    ; Before the third and last try the head moves to track 0 and back.
    TryAgain:
    cmpi.w #LAST_RETRY,[RetriesLeft,a5]
    bne CountRetry
    bsr.w ReseekTrack
    CountRetry:
    subq.w #1,[RetriesLeft,a5]
    bpl.w Retry
    bra.w EndWithError
.endproc

.endif

;; Makes an error's code of the floppy controller's status. A fault of TOS 1.00: the test for a check error is the wrong
;; way round, so <ERROR_CHECK> stands for the other errors, and a check error gives <UsualError>.
;; In: d0 = the status
;; Out: FloppyError = the code
;; Out: d1 = the code
.proc SetFloppyError
    moveq #ERROR_PROTECTED,d1
    btst #PROTECTED_BIT,d0
    bne HasCode
    moveq #ERROR_NO_SECTOR,d1
    btst #NO_SECTOR_BIT,d0
    bne HasCode
    moveq #ERROR_CHECK,d1
    btst #CHECK_BIT,d0
    .if TOS_VERSION < $102
    beq HasCode
    .else
    bne HasCode
    .endif
    move.w [UsualError,a5],d1
    HasCode:
    move.w d1,[FloppyError,a5]
    rts
.endproc

;; The XBIOS call `Flopwr`, which writes sectors of one track.
;; In: a7 = the stack, which after the return address has <FloppyFrame>'s arguments
;; Out: d0 = 0, or the error's code
.proc WriteFloppy
    bsr.w ChooseDisk
    moveq #ERROR_WRITE,d0
    bsr.w StartFloppy

    ; A write of the first sector can make another disk of this one.
    move.w [FloppySector,a5],d0
    subq.w #1,d0
    or.w [FloppyTrack,a5],d0
    or.w [FloppySide,a5],d0
    bne Retry
    moveq #SURELY_CHANGED,d0
    bsr.w MarkDisk
    Retry:
    bsr.w SelectDrive
    bsr.w GoToTrack
    bne.w Reseek
    NextSector:
    move.w #ERROR_GENERAL & $FFFF,[FloppyError,a5]

    ; The change of the direction clears the DMA chip.
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    move.w #DMA_COUNT,[a6]
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    move.w #1,d7
    bsr.w WriteFdc
    move.w #DMA_WRITE | DMA_COMMAND,[a6]
    move.w #FDC_WRITE_SECTOR,d7
    bsr.w WriteFdc
    .if TOS_VERSION >= $106
    move.l [_hz_200],d7
    add.l #FDC_TICKS,d7
    .else
    move.l #FDC_PATIENCE,d7
    .endif
    Wait:
    .if TOS_VERSION < $104
    btst #DISK_DONE_BIT,[Mfp]
    .else
    btst #DISK_DONE_BIT,[Mfp - ADDRESSES,a5]
    .endif
    beq CommandDone
    .if TOS_VERSION >= $106
    cmp.l [_hz_200],d7
    bhi Wait
    .else
    subq.l #1,d7
    bne Wait
    .endif
    bsr.w StopFdc
    bra HasError
    CommandDone:
    move.w #DMA_WRITE | DMA_COMMAND,[a6]
    bsr.w ReadStatus

    ; A write protected disk isn't tried again.
    bsr.w SetFloppyError
    btst #PROTECTED_BIT,d0
    bne.w EndWithError
    and.b #WRITE_ERRORS,d0
    bne HasError
    .if TOS_VERSION >= $102

    ; On to the next sector.
    move.w #FLOPPY_RETRIES,[RetriesLeft,a5]
    .endif
    addq.w #1,[FloppySector,a5]
    addi.l #SECTOR_BYTES,[FloppyBuffer,a5]
    subq.w #1,[FloppyCount,a5]
    beq.w EndFloppy
    bsr.w SetSectorAndAddress
    BranchOver bra, NextSector
    HasError:
    cmpi.w #LAST_RETRY,[RetriesLeft,a5]
    bne CountRetry
    Reseek:
    bsr.w ReseekTrack
    CountRetry:
    subq.w #1,[RetriesLeft,a5]
    bpl.w Retry
    bra.w EndWithError
.endproc

;; The XBIOS call `Flopfmt`, which formats a track and reads its sectors back. A fault: with a wrong magic number it
;; ends the call without having begun it. The DMA chip's modes go to where the caller's A6 points, and the caller gets
;; the error of the call before, and the registers that <FloppyRegisters> still has from it.
;; In: a7 = the stack, which after the return address has <FloppyFrame>'s arguments
;; Out: d0 = 0, or the error's code. With 0 or <ERROR_BAD_SECTORS>, <FloppyFrame::BUFFER>'s words are the numbers of the
;;   bad sectors, and a 0.
.proc FormatFloppy
    cmpi.l #FORMAT_MAGIC,[FloppyFrame::MAGIC,a7]
    bne.w EndWithError
    bsr.w ChooseDisk
    moveq #ERROR_GENERAL,d0
    bsr.w StartFloppy
    bsr.w SelectDrive
    move.w [FloppyFrame::SECTOR,a7],[FormatSectors,a5]
    move.w [FloppyFrame::COUNT,a7],[FormatInterleave,a5]
    move.w [FloppyFrame::FILL,a7],[FormatFill,a5]
    .if TOS_VERSION >= $102
    move.l [FloppyFrame::UNUSED,a7],[FormatOrder,a5]
    .endif
    moveq #SURELY_CHANGED,d0
    bsr.w MarkDisk

    ; The head goes there without a look at a sector's header, as the track may have none.
    bsr.w SeekWithoutCheck
    bne.w EndWithError
    move.w [FloppyTrack,a5],[DriveState::TRACK,a1]
    move.w #ERROR_GENERAL & $FFFF,[FloppyError,a5]
    bsr WriteTrack
    bne.w EndWithError

    ; Reads the new sectors.
    move.w [FormatSectors,a5],[FloppyCount,a5]
    move.w #1,[FloppySector,a5]
    bsr.w ReadBack

    ; The first word in the buffer is the first bad sector's number.
    movea.l [FloppyBuffer,a5],a2
    tst.w [a2]
    beq.w EndFloppy
    move.w #ERROR_BAD_SECTORS & $FFFF,[FloppyError,a5]
    bra.w EndWithError
.endproc

;; Makes a track's bytes in the buffer, with everything between the sectors, and has the floppy controller write them.
;; Out: zero = set after no error
.proc WriteTrack
    ; A2: the next byte. D3: the first sector of a round through the track, or from TOS 1.02 on the place in the table.
    ; D4: the sector.
    move.w #ERROR_WRITE & $FFFF,[UsualError,a5]
    .if TOS_VERSION < $102
    move.w #1,d3
    .endif

    ; The gap before the first sector.
    movea.l [FloppyBuffer,a5],a2
    .if TOS_VERSION >= $102
    movea.l [FormatOrder,a5],a3
    .endif
    move.w #TRACK_START_GAP - 1,d1
    move.b #GAP_BYTE,d0
    bsr.w FillBytes
    .if TOS_VERSION >= $102
    clr.w d3
    tst.w [FormatInterleave,a5]
    bmi.w NextInTable
    move.w #1,d3
    .endif
    NextSector:
    move.w d3,d4

    ; A sector's header: a gap of zeros, the marks, the track, the side, the sector and its size, and the check bytes.
    WriteSector:
    move.w #ZERO_GAP - 1,d1
    clr.b d0
    bsr.w FillBytes
    move.w #MARKS - 1,d1
    move.b #SYNC_MARK,d0
    bsr.w FillBytes
    move.b #HEADER_MARK,[a2]+
    .if TOS_VERSION < $104
    move.b [FloppyTrack + 1],[a2]+
    move.b [FloppySide + 1],[a2]+
    .else
    move.b [FloppyTrack + 1,a5],[a2]+
    move.b [FloppySide + 1,a5],[a2]+
    .endif
    move.b d4,[a2]+
    move.b #SECTOR_SIZE_512,[a2]+
    move.b #CHECK_BYTES,[a2]+

    ; The gap to its data, which has marks of its own.
    move.w #HEADER_GAP - 1,d1
    move.b #GAP_BYTE,d0
    bsr.w FillBytes
    move.w #ZERO_GAP - 1,d1
    clr.b d0
    bsr.w FillBytes
    move.w #MARKS - 1,d1
    move.b #SYNC_MARK,d0
    bsr.w FillBytes
    move.b #DATA_MARK,[a2]+

    ; The data, a word at a time.
    move.w #SECTOR_WORDS - 1,d1
    NextWord:
    move.b [FormatFill,a5],[a2]+
    move.b [FormatFill + 1,a5],[a2]+
    dbf d1,NextWord
    move.b #CHECK_BYTES,[a2]+
    move.w #SECTOR_GAP - 1,d1
    move.b #GAP_BYTE,d0
    bsr.w FillBytes
    .if TOS_VERSION >= $102

    ; The next sector: the next in the table, or the interleave's number on, and at the end of a round the next first
    ; one.
    tst.w [FormatInterleave,a5]
    bmi NextInTable
    .endif
    add.w [FormatInterleave,a5],d4
    cmp.w [FormatSectors,a5],d4
    .if TOS_VERSION < $102
    ble WriteSector
    .else
    ble.w WriteSector
    .endif
    addq.w #1,d3
    cmp.w [FormatInterleave,a5],d3
    ble.w NextSector

    ; The rest of the track.
    SectorsDone:
    move.w #TRACK_END_GAP - 1,d1
    move.b #GAP_BYTE,d0
    .if TOS_VERSION < $102
    bsr FillBytes
    .else
    bsr.w FillBytes
    .endif

    ; Writes the track.
    .if TOS_VERSION < $104
    move.b [FloppyBuffer + 3,a5],[DmaLow]
    move.b [FloppyBuffer + 2,a5],[DmaMiddle]
    move.b [FloppyBuffer + 1,a5],[DmaHigh]
    .else
    move.b [FloppyBuffer + 3,a5],[DmaLow - ADDRESSES,a5]
    move.b [FloppyBuffer + 2,a5],[DmaMiddle - ADDRESSES,a5]
    move.b [FloppyBuffer + 1,a5],[DmaHigh - ADDRESSES,a5]
    .endif
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    move.w #DMA_COUNT,[a6]
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    move.w #TRACK_BUFFER_SECTORS,d7
    bsr.w WriteFdc
    move.w #DMA_WRITE | DMA_COMMAND,[a6]
    move.w #FDC_WRITE_TRACK,d7
    bsr.w WriteFdc
    .if TOS_VERSION >= $106
    move.l [_hz_200],d7
    add.l #FDC_TICKS,d7
    .else
    move.l #FDC_PATIENCE,d7
    .endif
    Wait:
    .if TOS_VERSION < $104
    btst #DISK_DONE_BIT,[Mfp]
    .else
    btst #DISK_DONE_BIT,[Mfp - ADDRESSES,a5]
    .endif
    beq CommandDone
    .if TOS_VERSION >= $106
    cmp.l [_hz_200],d7
    bhi Wait
    .else
    subq.l #1,d7
    bne Wait
    .endif
    bsr.w StopFdc
    Fail:
    moveq #1,d7
    rts
    .if TOS_VERSION >= $102
    NextInTable:
    cmp.w [FormatSectors,a5],d3
    beq SectorsDone
    move.w d3,d6
    add.w d6,d6
    move.w [0,a3,d6.w],d4
    addq.w #1,d3
    bra.w WriteSector
    .endif
    CommandDone:
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    move.w [a6],d0
    btst #DMA_OK_BIT,d0
    beq Fail
    move.w #DMA_WRITE | DMA_COMMAND,[a6]
    bsr.w ReadStatus
    bsr.w SetFloppyError
    and.b #TRACK_WRITE_ERRORS,d0
    rts
.endproc

;; Writes a byte several times.
;; In: d0 = the byte, d1 = how many, less 1, a2 = where
;; Out: a2 = the address after the last
.proc FillBytes
    move.b d0,[a2]+
    dbf d1,FillBytes
    rts
.endproc

;; The XBIOS call `Flopver`, which reads sectors and lists the bad ones.
;; In: a7 = the stack, which after the return address has <FloppyFrame>'s arguments
;; Out: d0 = 0, also with bad sectors, whose numbers and a 0 are then <FloppyFrame::BUFFER>'s words; or the error's code
;;   if the track wasn't found
.proc VerifyFloppy
    bsr.w ChooseDisk
    moveq #ERROR_READ,d0
    bsr.w StartFloppy
    bsr.w SelectDrive
    bsr.w GoToTrack
    bne.w EndWithError
    bsr ReadBack
    bra.w EndFloppy
.endproc

;; Reads the call's sectors into the memory after the list of the bad ones.
.proc ReadBack
    ; A2: the next place in the list.
    move.w #ERROR_READ & $FFFF,[UsualError,a5]
    movea.l [FloppyBuffer,a5],a2
    addi.l #SECTOR_BYTES,[FloppyBuffer,a5]
    NextSector:
    move.w #FLOPPY_RETRIES,[RetriesLeft,a5]
    move.w #DMA_SECTOR,[a6]
    move.w [FloppySector,a5],d7
    bsr.w WriteFdc
    Retry:
    .if TOS_VERSION < $104
    move.b [FloppyBuffer + 3,a5],[DmaLow]
    move.b [FloppyBuffer + 2,a5],[DmaMiddle]
    move.b [FloppyBuffer + 1,a5],[DmaHigh]
    .else
    move.b [FloppyBuffer + 3,a5],[DmaLow - ADDRESSES,a5]
    move.b [FloppyBuffer + 2,a5],[DmaMiddle - ADDRESSES,a5]
    move.b [FloppyBuffer + 1,a5],[DmaHigh - ADDRESSES,a5]
    .endif
    move.w #DMA_COUNT,[a6]
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    move.w #DMA_COUNT,[a6]
    move.w #1,d7
    bsr.w WriteFdc
    move.w #DMA_COMMAND,[a6]
    move.w #FDC_READ_SECTOR,d7
    bsr.w WriteFdc
    .if TOS_VERSION >= $106
    move.l [_hz_200],d7
    add.l #FDC_TICKS,d7
    .else
    move.l #FDC_PATIENCE,d7
    .endif
    Wait:
    .if TOS_VERSION < $104
    btst #DISK_DONE_BIT,[Mfp]
    .else
    btst #DISK_DONE_BIT,[Mfp - ADDRESSES,a5]
    .endif
    beq CommandDone
    .if TOS_VERSION >= $106
    cmp.l [_hz_200],d7
    bhi Wait
    .else
    subq.l #1,d7
    bne Wait
    .endif
    bsr.w StopFdc
    bra HasError
    CommandDone:
    move.w #DMA_COUNT,[a6]
    move.w [a6],d0
    btst #DMA_OK_BIT,d0
    beq HasError
    move.w #DMA_COMMAND,[a6]
    bsr.w ReadStatus
    bsr.w SetFloppyError
    and.b #READ_ERRORS,d0
    bne HasError
    SectorDone:
    addq.w #1,[FloppySector,a5]
    subq.w #1,[FloppyCount,a5]
    bne.w NextSector
    subi.l #SECTOR_BYTES,[FloppyBuffer,a5]
    clr.w [a2]
    rts
    HasError:
    cmpi.w #LAST_RETRY,[RetriesLeft,a5]
    bne CountRetry
    bsr.w ReseekTrack
    CountRetry:
    subq.w #1,[RetriesLeft,a5]
    bpl.w Retry

    ; The sector is bad.
    move.w [FloppySector,a5],[a2]+
    bra SectorDone
.endproc

;; Watches the floppy drives while nothing is read, at each vertical blanking: it looks at the write protection of a
;; drive every eighth time, and deselects the drives once the motor has stopped.
.proc WatchDrives
    suba.l a5,a5
    .if TOS_VERSION < $104
    lea [DmaMode],a6
    .else
    lea [DmaMode - ADDRESSES,a5],a6
    .endif
    st [MotorOn,a5]
    tst.w [flock,a5]
    bne Done

    ; The drive to look at. With one drive that is A.
    .if TOS_VERSION < $104
    move.l [_frclock],d0
    .else
    move.l [_frclock,a5],d0
    .endif
    move.b d0,d1
    and.b #PROTECTION_TICKS,d1
    bne LatchProtection
    move.w #DMA_COMMAND,[a6]
    lsr.b #PROTECTION_SHIFT,d0
    and.w #1,d0
    lea [ProtectedNow,a5],a0
    adda.w d0,a0
    .if TOS_VERSION < $104
    cmp.w [_nflops],d0
    .else
    cmp.w [_nflops,a5],d0
    .endif
    bne HasDrive
    clr.w d0
    HasDrive:
    addq.b #1,d0
    lsl.b #DRIVE_SHIFT,d0
    eori.b #DRIVE_LINES,d0
    bsr.w SetDriveLines
    .if TOS_VERSION < $104
    move.w [DmaData],d0
    .else
    move.w [DmaData - ADDRESSES,a5],d0
    .endif
    btst #PROTECTED_BIT,d0
    sne [a0]
    move.b d2,d0
    bsr.w SetDriveLines

    ; Both bytes at once.
    LatchProtection:
    move.w [ProtectedNow,a5],d0
    or.w d0,[ProtectedSince,a5]

    ; The motor.
    tst.w [DrivesOff,a5]
    bne AreOff
    bsr.w ReadStatus
    btst #MOTOR_BIT,d0
    bne Done
    move.b #DRIVE_LINES,d0
    bsr.w SetDriveLines
    move.w #1,[DrivesOff,a5]
    AreOff:
    clr.w [MotorOn,a5]
    Done:
    rts
.endproc

;; Begins a call of the floppy driver: keeps the registers, takes the arguments, and moves the head to track 0 if the
;; drive's track isn't known.
;; In: d0 = the code for an error that nothing better is known of, a7 = the stack, which after two return addresses has
;;   <FloppyFrame>'s arguments
;; Out: a1 = the address of the drive's <DriveState>, a5 = 0, a6 = <DmaMode>'s address
.proc StartFloppy
    movem.l d3-d7/a3-a6,[FloppyRegisters]
    suba.l a5,a5
    .if TOS_VERSION < $104
    lea [DmaMode],a6
    st [MotorOn]
    .else
    lea [DmaMode - ADDRESSES,a5],a6
    st [MotorOn,a5]
    .endif
    move.w d0,[UsualError,a5]
    move.w d0,[FloppyError,a5]
    move.w #1,[flock,a5]
    move.l [FloppyFrame::BUFFER - -4,a7],[FloppyBuffer,a5]
    move.w [FloppyFrame::DRIVE - -4,a7],[FloppyDrive,a5]
    move.w [FloppyFrame::SECTOR - -4,a7],[FloppySector,a5]
    move.w [FloppyFrame::TRACK - -4,a7],[FloppyTrack,a5]
    move.w [FloppyFrame::SIDE - -4,a7],[FloppySide,a5]
    move.w [FloppyFrame::COUNT - -4,a7],[FloppyCount,a5]
    move.w #FLOPPY_RETRIES,[RetriesLeft,a5]
    lea [DriveStates,a5],a1
    tst.w [FloppyDrive,a5]
    beq IsDriveA
    lea [DriveStates + DriveState::SIZE + DriveState::TRACK,a5],a1
    IsDriveA:
    .if TOS_VERSION < $102
    moveq #0,d7
    move.w [FloppyCount,a5],d7
    lsl.w #8,d7
    lsl.w #1,d7
    movea.l [FloppyBuffer,a5],a0
    adda.l d7,a0
    move.l a0,[FloppyBufferEnd,a5]
    .endif
    tst.w [DriveState::TRACK,a1]
    bpl Done
    bsr.w SelectDrive
    clr.w [DriveState::TRACK,a1]
    bsr.w GoToTrack0
    beq Done
    moveq #RESET_TRACK,d7
    bsr SeekTrack
    bne NotReady
    bsr.w GoToTrack0
    beq Done
    NotReady:
    move.w #TRACK_UNKNOWN & $FFFF,[DriveState::TRACK,a1]
    Done:
    rts
.endproc

;; Ends a call of the floppy driver that failed.
;; Out: d0 = the error's code
.proc EndWithError
    moveq #MAYBE_CHANGED,d0
    bsr.w MarkDisk
    move.w [FloppyError,a5],d0
    ext.l d0
    bra EndFloppy::RestoreRegisters
.endproc

;; Ends a call of the floppy driver that went well. A last move to the track that the head is on already has the motor
;; stop after a while.
;; Out: d0 = 0
.proc EndFloppy
    clr.l d0
    RestoreRegisters:
    move.l d0,-[a7]
    move.w #DMA_VALUE,[a6]
    move.w [DriveState::TRACK,a1],d7
    bsr.w WriteFdc
    move.w #FDC_SEEK,d6
    bsr.w RunFdcCommand

    ; The time of the drive's last use. One drive that stands for two has been used as both.
    .if TOS_VERSION < $104
    move.w [FloppyDrive],d0
    .else
    move.w [FloppyDrive,a5],d0
    .endif
    lsl.w #2,d0
    .if TOS_VERSION < $104
    lea [LastUses],a0
    move.l [_hz_200,a5],[0,a0,d0.w]
    cmpi.w #1,[_nflops]
    .else
    lea [LastUses,a5],a0
    move.l [_frclock,a5],[0,a0,d0.w]
    cmpi.w #1,[_nflops,a5]
    .endif
    bne ClearFlock
    .if TOS_VERSION < $104
    move.l [_hz_200,a5],[4,a0]
    .else
    move.l [_frclock,a5],[4,a0]
    .endif
    ClearFlock:
    move.l [a7]+,d0
    .if TOS_VERSION < $104
    movem.l [FloppyRegisters],d3-d7/a3-a6
    .else
    movem.l [FloppyRegisters,a5],d3-d7/a3-a6
    .endif
    clr.w [flock]
    rts
.endproc

;; Moves the head to the call's track, without looking whether it is the right one.
;; Out: zero = clear if the drive doesn't answer
.proc SeekWithoutCheck
    move.w [FloppyTrack],d7
    ; Falls into SeekTrack.
.endproc

;; Moves the head, without looking whether it is the right track.
;; In: d7 = the track
;; Out: zero = clear if the drive doesn't answer
.proc SeekTrack
    move.w #ERROR_SEEK & $FFFF,[FloppyError]
    move.w #DMA_VALUE,[a6]
    bsr.w WriteFdc
    move.w #FDC_SEEK,d6
    bra.w RunFdcCommand
.endproc

;; Moves the head to the call's track by way of track 0 and <RESEEK_TRACK>, for when the head isn't where it should be.
;; Out: zero = clear if it failed
.proc ReseekTrack
    move.w #ERROR_SEEK & $FFFF,[FloppyError]
    bsr GoToTrack0
    bne GoToTrack::Done
    clr.w [DriveState::TRACK,a1]
    move.w #DMA_TRACK,[a6]
    clr.w d7
    bsr.w WriteFdc
    move.w #DMA_VALUE,[a6]
    move.w #RESEEK_TRACK,d7
    bsr.w WriteFdc
    move.w #FDC_SEEK,d6
    bsr RunFdcCommand
    bne GoToTrack::Done
    move.w #RESEEK_TRACK,[DriveState::TRACK,a1]
.endproc

;; Moves the head to the call's track, and sees by a sector's header that it is there.
;; Out: zero = clear if it failed
.proc GoToTrack
    move.w #ERROR_SEEK & $FFFF,[FloppyError]
    move.w #DMA_VALUE,[a6]
    move.w [FloppyTrack,a5],d7
    bsr.w WriteFdc
    moveq #FDC_SEEK_VERIFY,d6
    bsr RunFdcCommand
    bne Done
    move.w [FloppyTrack,a5],[DriveState::TRACK,a1]
    and.b #SEEK_ERRORS,d7
    Done:
    rts
.endproc

;; Moves the head to track 0.
;; Out: zero = clear if it failed
.proc GoToTrack0
    clr.w d6
    bsr RunFdcCommand
    bne Done
    btst #TRACK_0_BIT,d7
    eori #ZERO_FLAG,ccr
    bne Done
    clr.w [DriveState::TRACK,a1]
    Done:
    rts
.endproc

;; Runs a command that moves the head, at the drive's step rate, and waits for its end.
;; In: d6 = the command, a1 = the drive's <DriveState>
;; Out: d7 = the floppy controller's status, d6 = 0, or 1 if the drive didn't answer, zero = set if it did
.proc RunFdcCommand
    move.w [DriveState::STEP_RATE,a1],d0
    and.b #STEP_RATE_BITS,d0
    or.b d0,d6
    .if TOS_VERSION >= $106
    move.l [_hz_200],d7
    add.l #FDC_TICKS,d7
    .else
    move.l #FDC_PATIENCE,d7
    .endif
    move.w #DMA_COMMAND,[a6]
    bsr.w ReadStatus
    btst #MOTOR_BIT,d0
    bne HasPatience
    .if TOS_VERSION >= $106
    move.l [_hz_200],d7
    add.l #FDC_TICKS_MOTOR,d7
    .else
    move.l #FDC_PATIENCE_MOTOR,d7
    .endif
    HasPatience:
    bsr.w WriteCommand
    Wait:
    .if TOS_VERSION >= $106
    cmp.l [_hz_200],d7
    bcs TimedOut
    .else
    subq.l #1,d7
    beq TimedOut
    .endif
    btst #DISK_DONE_BIT,[Mfp]
    bne Wait
    bsr.w ReadFdc
    clr.w d6
    rts
    TimedOut:
    bsr StopFdc
    moveq #1,d6
    rts
.endproc

;; Stops the floppy controller's command.
;; Out: d7 = the status
.proc StopFdc
    move.w #DMA_COMMAND,[a6]
    move.w #FDC_STOP,d7
    bsr.w WriteFdc
    move.w #FDC_STOP_WAIT,d7
    Wait:
    dbf d7,Wait
    bsr.w ReadFdc
    rts
.endproc

;; Selects the call's drive and side, and gives the floppy controller the head's track and the call's sector, and the
;; DMA chip the address.
.proc SelectDrive
    clr.w [DrivesOff,a5]
    move.w [FloppyDrive,a5],d0
    addq.b #1,d0
    lsl.b #DRIVE_SHIFT,d0
    or.w [FloppySide,a5],d0
    eori.b #DRIVE_LINES,d0
    and.b #DRIVE_LINES,d0
    bsr SetDriveLines
    move.w #DMA_TRACK,[a6]
    move.w [DriveState::TRACK,a1],d7
    bsr WriteFdc
    clr.b [DmaHighCleared,a5]
.endproc

;; Gives the floppy controller the call's sector, and the DMA chip the address.
.proc SetSectorAndAddress
    move.w #DMA_SECTOR,[a6]
    move.w [FloppySector,a5],d7
    bsr WriteFdc
    .if TOS_VERSION < $104
    move.b [FloppyBuffer + 3,a5],[DmaLow]
    move.b [FloppyBuffer + 2,a5],[DmaMiddle]
    move.b [FloppyBuffer + 1,a5],[DmaHigh]
    .else
    move.b [FloppyBuffer + 3,a5],[DmaLow - ADDRESSES,a5]
    move.b [FloppyBuffer + 2,a5],[DmaMiddle - ADDRESSES,a5]
    move.b [FloppyBuffer + 1,a5],[DmaHigh - ADDRESSES,a5]
    .endif
    rts
.endproc

;; Sets port A's <DRIVE_LINES>, and leaves its other lines as they are.
;; In: d0 = the lines
;; Out: d2 = port A's value before
.proc SetDriveLines
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    move.b #PORT_A,[SoundSelect]
    move.b [SoundSelect],d1
    move.b d1,d2
    and.b #OTHER_LINES,d1
    or.b d0,d1
    move.b d1,[SoundWrite]
    move [a7]+,sr
    rts
.endproc

;; Writes a command to the floppy controller.
;; In: d6 = the command
.proc WriteCommand
    bsr WaitForFdc
    move.w d6,[DmaData]
    bra WaitForFdc
.endproc

;; Writes to the floppy controller's or the DMA chip's register that <DmaMode> has selected.
;; In: d7 = the value
.proc WriteFdc
    bsr WaitForFdc
    move.w d7,[DmaData]
    bra WaitForFdc
.endproc

;; Reads the register that <DmaMode> has selected.
;; Out: d7 = the value
.proc ReadFdc
    bsr WaitForFdc
    move.w [DmaData],d7
    bra WaitForFdc
.endproc

;; Reads the register that <DmaMode> has selected, the status in every place that calls this.
;; Out: d0 = the value
.proc ReadStatus
    bsr WaitForFdc
    move.w [DmaData],d0
    ; Falls into WaitForFdc.
.endproc

;; Waits a moment, as the floppy controller needs between two uses.
;; Keeps: d7
.proc WaitForFdc
    move sr,-[a7]
    .if TOS_VERSION >= $106
    move.w d0,-[a7]
    move.w #FDC_WAIT,d0
    Wait:
    dbf d0,Wait
    move.w [a7]+,d0
    .else
    move.w d7,-[a7]
    move.w #FDC_WAIT,d7
    Wait:
    dbf d7,Wait
    move.w [a7]+,d7
    .endif
    move [a7]+,sr
    rts
.endproc

;; Has the only drive stand for both: when a call is for the drive that it doesn't stand for now, <etv_critic>'s routine
;; gets <ERROR_OTHER_DISK>, to ask for the other disk. The call's drive then becomes A.
;; In: a7 = the stack, which after two return addresses has <FloppyFrame>'s arguments
.proc ChooseDisk
    cmpi.w #1,[_nflops]
    bne Done
    move.w [FloppyFrame::DRIVE - -4,a7],d0
    cmp.w [DriveInUse],d0
    beq IsInDrive
    move.w d0,-[a7]
    move.w #ERROR_OTHER_DISK & $FFFF,-[a7]
    bsr.w CallCritic

    ; The other disk may be another than when it was last here.
    addq.w #4,a7
    move.w #$FFFF,[ProtectedSince]
    .if TOS_VERSION >= $104
    lea [LastUses],a0
    clr.l [a0]+
    clr.l [a0]
    .endif
    move.w [FloppyFrame::DRIVE - -4,a7],[DriveInUse]
    IsInDrive:
    clr.w [FloppyFrame::DRIVE - -4,a7]
    Done:
    rts
.endproc

;; Notes for the call's drive whether its disk may have been changed.
;; In: d0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>, a5 = 0
.proc MarkDisk
    .if TOS_VERSION < $104
    lea [DiskStates],a0
    .else
    lea [DiskStates,a5],a0
    .endif
    move.b d0,-[a7]
    move.w [FloppyDrive,a5],d0
    move.b [a7]+,[0,a0,d0.w]
    rts
.endproc

.if TOS_VERSION >= $104
;; The XBIOS call `Floprate`: the step rate of a drive, which it changes unless the new one is -1.
;; Out: d0 = the rate that was there, in the floppy controller's code
.proc SetStepRate
    .enum Frame
        DRIVE = 4
        STEP_RATE = 6
    .endenum
    lea [DriveStates],a0
    tst.w [Frame::DRIVE,a7]
    beq HasDrive
    lea [DriveStates + DriveState::SIZE + DriveState::TRACK],a0
    HasDrive:
    move.w [DriveState::STEP_RATE,a0],d0
    move.w [Frame::STEP_RATE,a7],d1
    cmp.w #$FFFF,d1
    beq Done
    move.w d1,[DriveState::STEP_RATE,a0]
    Done:
    ext.l d0
    rts
.endproc
.endif
