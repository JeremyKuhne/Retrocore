; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE FLOPPY DRIVES
;;
;; The floppy driver of TOS 2.05 and 2.06, which reads and formats high density disks too. That of TOS 2.06 also reaches
;; memory that the DMA chip doesn't, by way of a buffer. Tos.Floppies.asm has that of the versions before. In these
;; routines A1 has the address of the drive's <DriveState>, A6 the address of <DmaMode>, D7 a value for the floppy
;; controller or from it, and D6 a command. Tos.asm describes the system as a whole.

;; Does an instruction with the drive's <DriveState::TRACK>. That is the first word of the record in TOS 2.05, whose
;; code has no offset for it.
;; Parameters:
;; - instruction = the instruction, `clr` or `tst`
.macro WithDriveTrack instruction
    .if TOS_VERSION >= $206
        instruction.w [DriveState::TRACK,a1]
    .else
        instruction.w [a1]
    .endif
.endmacro

;; Sets the drive's <DriveState::TRACK>, as <WithDriveTrack> does.
;; Parameters:
;; - value = the operand for the value
.macro SetDriveTrack value
    .if TOS_VERSION >= $206
        move.w value,[DriveState::TRACK,a1]
    .else
        move.w value,[a1]
    .endif
.endmacro

;; Gives the drive's <DriveState::TRACK>, as <WithDriveTrack> does.
;; Parameters:
;; - register = the data register for it
.macro TakeDriveTrack register
    .if TOS_VERSION >= $206
        move.w [DriveState::TRACK,a1],register
    .else
        move.w [a1],register
    .endif
.endmacro

;; Finds out whether there is a drive, by moving its head to track 0.
;; In: a7 = the stack, which after the return address has <FloppyFrame>'s arguments, of which only the drive matters
;; Out: d0 = 0, or the error's code
.proc ResetDrive
    clr.l [LowBuffer]
    lea [DriveStates],a1
    tst.w [FloppyFrame::DRIVE,a7]
    beq IsDriveA
    lea [DriveStates + DriveState::SIZE],a1
    IsDriveA:
    move.w [seekrate],[DriveState::STEP_RATE,a1]
    move.w #HIGH_DENSITY,[DriveState::DENSITY,a1]

    ; A drive that hasn't its head at track 0 after the first command gets a move to track 10 before the second.
    moveq #ERROR_GENERAL,d0
    WithDriveTrack clr
    .if TOS_VERSION >= $206
    clr.w [CopyCount]
    SetDriveTrack #TRACK_UNKNOWN
    .endif
    bsr.w StartFloppy
    bsr.w SelectDrive
    .if TOS_VERSION < $206
    SetDriveTrack #TRACK_UNKNOWN & $FFFF
    .endif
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

;; The XBIOS call `Floprd`, which reads sectors of one track.
;; In: a7 = the stack, which after the return address has <FloppyFrame>'s arguments
;; Out: d0 = 0, or the error's code
.proc ReadFloppy
    bsr.w ChooseDisk
    moveq #ERROR_READ,d0
    .if TOS_VERSION >= $206
    bsr.w ReadToLowBuffer
    .endif
    bsr.w StartFloppy
    Retry:
    bsr.w SelectDrive
    bsr.w GoToTrack
    .if TOS_VERSION >= $206
    bcs.w EndWithError
    .endif
    bne.w TryAgain
    NextSector:
    move.w #ERROR_GENERAL & $FFFF,[FloppyError]
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    PauseDma

    ; The change of the direction clears the DMA chip, which then gets the number of sectors.
    move.w #DMA_COUNT,[a6]
    PauseDma
    move.w #1,[DmaData].w
    move.w #DMA_COMMAND,[a6]
    move.w #FDC_READ_SECTOR,d7
    bsr.w WriteFdc

    ; Waits for the end.
    move.l [_hz_200].w,d7
    add.l #MEGA_STE_FDC_TICKS,d7
    Wait:
    btst #DISK_DONE_BIT,[Mfp].w
    beq CommandDone
    cmp.l [_hz_200].w,d7
    bhi Wait
    move.w #ERROR_NOT_READY & $FFFF,[FloppyError].w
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
    move.w #FLOPPY_RETRIES,[RetriesLeft].w
    addq.w #1,[FloppySector].w
    addi.l #SECTOR_BYTES,[FloppyBuffer].w
    subq.w #1,[FloppyCount].w
    beq.w EndFloppy
    bsr.w SetSectorAndAddress
    BranchOver bra, NextSector
    HasError:
    bsr SetFloppyError
    ; Before the third and last try the head moves to track 0 and back.
    TryAgain:
    cmpi.w #LAST_RETRY,[RetriesLeft].w
    bne CountRetry
    bsr.w ReseekTrack
    CountRetry:
    subq.w #1,[RetriesLeft].w
    bpl.w Retry
    bra.w EndWithError
.endproc

;; Makes an error's code of the floppy controller's status.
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
    bne HasCode
    move.w [UsualError].w,d1
    HasCode:
    move.w d1,[FloppyError].w
    rts
.endproc

;; The XBIOS call `Flopwr`, which writes sectors of one track.
;; In: a7 = the stack, which after the return address has <FloppyFrame>'s arguments
;; Out: d0 = 0, or the error's code
.proc WriteFloppy
    bsr.w ChooseDisk
    moveq #ERROR_WRITE,d0
    .if TOS_VERSION >= $206
    bsr.w WriteFromLowBuffer
    .endif
    bsr.w StartFloppy

    ; A write of the first sector can make another disk of this one.
    move.w [FloppySector].w,d0
    subq.w #1,d0
    or.w [FloppyTrack].w,d0
    or.w [FloppySide].w,d0
    bne Retry
    moveq #SURELY_CHANGED,d0
    bsr.w MarkDisk
    Retry:
    bsr.w SelectDrive
    bsr.w GoToTrack
    .if TOS_VERSION >= $206
    bcs.w EndWithError
    .endif
    bne.w Reseek
    NextSector:
    move.w #ERROR_GENERAL & $FFFF,[FloppyError].w

    ; The change of the direction clears the DMA chip.
    move.w #DMA_COUNT,[a6]
    PauseDma
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    PauseDma
    move.w #1,d7
    bsr.w WriteFdc
    move.w #DMA_WRITE | DMA_COMMAND,[a6]
    move.w #FDC_WRITE_SECTOR,d7
    bsr.w WriteFdc
    move.l [_hz_200].w,d7
    add.l #MEGA_STE_FDC_TICKS,d7
    Wait:
    btst #DISK_DONE_BIT,[Mfp].w
    beq CommandDone
    cmp.l [_hz_200].w,d7
    bhi Wait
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

    ; On to the next sector.
    move.w #FLOPPY_RETRIES,[RetriesLeft].w
    addq.w #1,[FloppySector].w
    addi.l #SECTOR_BYTES,[FloppyBuffer].w
    subq.w #1,[FloppyCount].w
    beq.w EndFloppy
    bsr.w SetSectorAndAddress
    BranchOver bra, NextSector
    HasError:
    cmpi.w #LAST_RETRY,[RetriesLeft].w
    bne CountRetry
    Reseek:
    bsr.w ReseekTrack
    CountRetry:
    subq.w #1,[RetriesLeft].w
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
    .if TOS_VERSION >= $206
    bsr.w CheckInLowBuffer
    .endif
    bsr.w StartFloppy
    bsr.w SelectDrive
    move.w [FloppyFrame::SECTOR,a7],[FormatSectors].w
    move.w [FloppyFrame::COUNT,a7],[FormatInterleave].w
    move.w [FloppyFrame::FILL,a7],[FormatFill].w
    move.l [FloppyFrame::UNUSED,a7],[FormatOrder].w
    moveq #SURELY_CHANGED,d0
    bsr.w MarkDisk

    ; The density comes from the number of sectors.
    moveq #HIGH_DENSITY,d0
    cmpi.w #HIGH_DENSITY_SECTORS,[FormatSectors].w
    bcc HasDensity
    moveq #0,d0
    HasDensity:
    .if TOS_VERSION >= $206
    tst.b [IsPlainSt]
    bne NoSwitch
    .endif
    move.w d0,[FloppyDensity].w
    NoSwitch:
    move.w d0,[DriveState::DENSITY,a1]

    ; The head goes there without a look at a sector's header, as the track may have none.
    bsr.w SeekWithoutCheck
    bne.w EndWithError
    SetDriveTrack [FloppyTrack].w
    move.w #ERROR_GENERAL & $FFFF,[FloppyError].w
    bsr WriteTrack
    bne.w EndWithError

    ; Reads the new sectors.
    move.w [FormatSectors].w,[FloppyCount].w
    move.w #1,[FloppySector].w
    bsr.w ReadBack

    ; The first word in the buffer is the first bad sector's number.
    movea.l [FloppyBuffer].w,a2
    tst.w [a2]
    beq.w EndFloppy
    move.w #ERROR_BAD_SECTORS & $FFFF,[FloppyError].w
    bra.w EndWithError
.endproc

;; Makes a track's bytes in the buffer, with everything between the sectors, and has the floppy controller write them.
;; Out: zero = set after no error
.proc WriteTrack
    ; A2: the next byte. D3: the first sector of a round through the track, or the place in the table. D4: the sector.
    move.w #ERROR_WRITE & $FFFF,[UsualError].w

    ; The gap before the first sector.
    movea.l [FloppyBuffer].w,a2
    movea.l [FormatOrder].w,a3
    moveq #HIGH_DENSITY_START_GAP - 1,d1
    cmpi.w #HIGH_DENSITY_SECTORS,[FormatSectors].w
    bcc HasGap
    moveq #TRACK_START_GAP - 1,d1
    HasGap:
    moveq #GAP_BYTE,d0
    bsr.w FillBytes
    clr.w d3
    tst.w [FormatInterleave].w
    bmi.w NextInTable
    moveq #1,d3
    NextSector:
    move.w d3,d4

    ; A sector's header: a gap of zeros, the marks, the track, the side, the sector and its size, and the check bytes.
    WriteSector:
    moveq #ZERO_GAP - 1,d1
    clr.b d0
    bsr.w FillBytes
    moveq #MARKS - 1,d1
    moveq #SYNC_MARK - $100,d0
    bsr.w FillBytes
    move.b #HEADER_MARK,[a2]+
    move.b [FloppyTrack + 1].w,[a2]+
    move.b [FloppySide + 1].w,[a2]+
    move.b d4,[a2]+
    move.b #SECTOR_SIZE_512,[a2]+
    move.b #CHECK_BYTES,[a2]+

    ; The gap to its data, which has marks of its own.
    moveq #HEADER_GAP - 1,d1
    moveq #GAP_BYTE,d0
    bsr.w FillBytes
    moveq #ZERO_GAP - 1,d1
    clr.b d0
    bsr.w FillBytes
    moveq #MARKS - 1,d1
    moveq #SYNC_MARK - $100,d0
    bsr.w FillBytes
    move.b #DATA_MARK,[a2]+

    ; The data, a word at a time.
    move.w #SECTOR_WORDS - 1,d1
    NextWord:
    move.b [FormatFill].w,[a2]+
    move.b [FormatFill + 1].w,[a2]+
    dbf d1,NextWord
    move.b #CHECK_BYTES,[a2]+
    moveq #SECTOR_GAP - 1,d1
    moveq #GAP_BYTE,d0
    bsr.w FillBytes

    ; The next sector: the next in the table, or the interleave's number on, and at the end of a round the next first
    ; one.
    tst.w [FormatInterleave].w
    bmi.w NextInTable
    add.w [FormatInterleave].w,d4
    cmp.w [FormatSectors].w,d4
    ble WriteSector
    addq.w #1,d3
    cmp.w [FormatInterleave].w,d3
    ble NextSector

    ; The rest of the track.
    SectorsDone:
    move.w #HIGH_DENSITY_END_GAP - 1,d1
    cmpi.w #HIGH_DENSITY_SECTORS,[FormatSectors].w
    bcc HasEndGap
    move.w #TRACK_END_GAP - 1,d1
    HasEndGap:
    moveq #GAP_BYTE,d0
    bsr.w FillBytes

    ; Writes the track.
    move.b [FloppyBuffer + 3].w,[DmaLow].w
    move.b [FloppyBuffer + 2].w,[DmaMiddle].w
    move.b [FloppyBuffer + 1].w,[DmaHigh].w
    move.w #DMA_COUNT,[a6]
    PauseDma
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    PauseDma
    moveq #HIGH_DENSITY_BUFFER_SECTORS,d7
    bsr.w WriteFdc
    move.w #DMA_WRITE | DMA_COMMAND,[a6]
    move.w #FDC_WRITE_TRACK,d7
    bsr.w WriteFdc
    move.l [_hz_200].w,d7
    add.l #MEGA_STE_FDC_TICKS,d7
    Wait:
    btst #DISK_DONE_BIT,[Mfp].w
    beq CommandDone
    cmp.l [_hz_200].w,d7
    bhi Wait
    bsr.w StopFdc
    Fail:
    moveq #1,d7
    rts
    NextInTable:
    cmp.w [FormatSectors].w,d3
    beq.w SectorsDone
    move.w d3,d6
    add.w d6,d6
    move.w [0,a3,d6.w],d4
    addq.w #1,d3
    bra.w WriteSector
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
    .if TOS_VERSION >= $206
    bsr.w CheckInLowBuffer
    .endif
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
    move.w #ERROR_READ & $FFFF,[UsualError].w
    movea.l [FloppyBuffer].w,a2
    addi.l #SECTOR_BYTES,[FloppyBuffer].w
    NextSector:
    move.w #FLOPPY_RETRIES,[RetriesLeft].w
    move.w #DMA_SECTOR,[a6]
    move.w [FloppySector].w,d7
    bsr.w WriteFdc
    Retry:
    move.b [FloppyBuffer + 3].w,[DmaLow].w
    move.b [FloppyBuffer + 2].w,[DmaMiddle].w
    move.b [FloppyBuffer + 1].w,[DmaHigh].w
    move.w #DMA_WRITE | DMA_COUNT,[a6]
    PauseDma
    move.w #DMA_COUNT,[a6]
    PauseDma
    move.w #1,d7
    bsr.w WriteFdc
    move.w #DMA_COMMAND,[a6]
    move.w #FDC_READ_SECTOR,d7
    bsr.w WriteFdc
    move.l [_hz_200].w,d7
    add.l #MEGA_STE_FDC_TICKS,d7
    Wait:
    btst #DISK_DONE_BIT,[Mfp].w
    beq CommandDone
    cmp.l [_hz_200].w,d7
    bhi Wait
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
    addq.w #1,[FloppySector].w
    subq.w #1,[FloppyCount].w
    bne.w NextSector
    subi.l #SECTOR_BYTES,[FloppyBuffer].w
    clr.w [a2]
    rts
    HasError:
    cmpi.w #LAST_RETRY,[RetriesLeft].w
    bne CountRetry
    bsr.w ReseekTrack
    CountRetry:
    subq.w #1,[RetriesLeft].w
    bpl.w Retry

    ; The sector is bad.
    move.w [FloppySector].w,[a2]+
    bra SectorDone
.endproc

;; Watches the floppy drives while nothing is read, at each vertical blanking: it looks at the write protection of a
;; drive every eighth time, and deselects the drives once the motor has stopped.
.proc WatchDrives
    .if TOS_VERSION < $206
    suba.l a5,a5
    .endif
    lea [DmaMode].w,a6
    st [MotorOn].w
    tst.w [flock].w
    bne Done

    ; The drive to look at. With one drive that is A.
    move.l [_frclock].w,d0
    move.b d0,d1
    and.b #PROTECTION_TICKS,d1
    bne LatchProtection
    move.w #DMA_COMMAND,[a6]
    lsr.b #PROTECTION_SHIFT,d0
    and.w #1,d0
    lea [ProtectedNow].w,a0
    adda.w d0,a0
    cmp.w [_nflops].w,d0
    bne HasDrive
    clr.w d0
    HasDrive:
    addq.b #1,d0
    lsl.b #DRIVE_SHIFT,d0
    eori.b #DRIVE_LINES,d0
    bsr.w SetDriveLines
    bsr.w ReadStatus
    move.w d0,d1
    btst #PROTECTED_BIT,d1
    sne [a0]
    move.b d2,d0
    bsr.w SetDriveLines

    ; Both bytes at once.
    LatchProtection:
    move.w [ProtectedNow].w,d0
    or.w d0,[ProtectedSince].w

    ; The motor, which in TOS 2.06 <DeselectTime> leaves only a while to stop.
    tst.w [DrivesOff].w
    bne AreOff
    .if TOS_VERSION >= $206
    move.l [_hz_200].w,d0
    cmp.l [DeselectTime],d0
    bcc DeselectNow
    .endif
    bsr.w ReadStatus
    btst #MOTOR_BIT,d0
    bne Done
    DeselectNow:
    move.b #DRIVE_LINES,d0
    bsr.w SetDriveLines
    move.w #1,[DrivesOff].w
    AreOff:
    clr.w [MotorOn].w
    Done:
    rts
.endproc

;; Begins a call of the floppy driver: keeps the registers, takes the arguments, and moves the head to track 0 if the
;; drive's track isn't known.
;; In: d0 = the code for an error that nothing better is known of, a7 = the stack, which after two return addresses has
;;   <FloppyFrame>'s arguments
;; Out: a1 = the address of the drive's <DriveState>, a6 = <DmaMode>'s address, and in TOS 2.05 a5 = 0
.proc StartFloppy
    movem.l d3-d7/a3-a6,[FloppyRegisters]
    .if TOS_VERSION < $206
    suba.l a5,a5
    .endif
    lea [DmaMode].w,a6
    st [MotorOn].w
    move.w d0,[UsualError].w
    move.w d0,[FloppyError].w
    move.w #1,[flock].w
    move.l [FloppyFrame::BUFFER - -4,a7],[FloppyBuffer].w
    move.w [FloppyFrame::DRIVE - -4,a7],[FloppyDrive].w
    move.w [FloppyFrame::SECTOR - -4,a7],[FloppySector].w
    move.w [FloppyFrame::TRACK - -4,a7],[FloppyTrack].w
    move.w [FloppyFrame::SIDE - -4,a7],[FloppySide].w
    move.w [FloppyFrame::COUNT - -4,a7],[FloppyCount].w
    move.w #FLOPPY_RETRIES,[RetriesLeft].w
    lea [DriveStates].w,a1
    tst.w [FloppyDrive].w
    beq IsDriveA
    lea [DriveStates + DriveState::SIZE].w,a1
    IsDriveA:
    WithDriveTrack tst
    bpl Done
    bsr.w SelectDrive
    WithDriveTrack clr
    bsr.w GoToTrack0
    beq Done
    moveq #RESET_TRACK,d7
    .if TOS_VERSION >= $206
    bsr.w SeekTrack
    .else
    bsr SeekTrack
    .endif
    bne NotReady
    bsr.w GoToTrack0
    beq Done
    NotReady:
    SetDriveTrack #TRACK_UNKNOWN & $FFFF
    Done:
    rts
.endproc

;; Ends a call of the floppy driver that failed.
;; Out: d0 = the error's code
.proc EndWithError
    moveq #MAYBE_CHANGED,d0
    bsr.w MarkDisk
    move.w [FloppyError].w,d0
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
    TakeDriveTrack d7
    bsr.w WriteFdc
    move.w #FDC_SEEK,d6
    bsr.w RunFdcCommand
    .if TOS_VERSION >= $206

    ; The time when the drives are deselected at the latest.
    move.l [_hz_200],d0
    add.l #TICKS_TO_DESELECT,d0
    move.l d0,[DeselectTime]
    .endif

    ; The time of the drive's last use. One drive that stands for two has been used as both.
    move.w [FloppyDrive].w,d0
    lsl.w #2,d0
    lea [LastUses].w,a0
    move.l [_frclock].w,[0,a0,d0.w]
    cmpi.w #1,[_nflops].w
    bne ClearFlock
    move.l [_frclock].w,[4,a0]
    ClearFlock:
    move.l [a7]+,d0
    movem.l [FloppyRegisters].w,d3-d7/a3-a6
    clr.w [flock]
    .if TOS_VERSION >= $206
    bsr.w CopyFromLowBuffer
    .endif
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
    .if TOS_VERSION >= $206
    bsr.w GoToTrack0
    bne.w GoToTrack::Done
    .else
    bsr GoToTrack0
    bne GoToTrack::Done
    .endif
    WithDriveTrack clr
    move.w #DMA_TRACK,[a6]
    clr.w d7
    bsr.w WriteFdc
    move.w #DMA_VALUE,[a6]
    move.w #RESEEK_TRACK,d7
    bsr.w WriteFdc
    move.w #FDC_SEEK,d6
    bsr RunFdcCommand
    bne GoToTrack::Done
    SetDriveTrack #RESEEK_TRACK
    ; Falls into GoToTrack.
.endproc

;; Moves the head to the call's track, and sees by a sector's header that it is there. When it finds none it tries once
;; more with the other density.
;; Out: zero = clear if it failed. A fault: in TOS 2.06 the carry is meant to be set only if the drive didn't answer,
;;   but the count of <SeekTries> below 0 sets it too when no header was found, so that <ReadFloppy> and <WriteFloppy>
;;   don't try again.
.proc GoToTrack
    move.w #1,[SeekTries]
    Retry:
    move.w #ERROR_SEEK & $FFFF,[FloppyError]
    move.w #DMA_VALUE,[a6]
    move.w [FloppyTrack].w,d7
    bsr.w WriteFdc
    moveq #FDC_SEEK_VERIFY,d6
    bsr RunFdcCommand
    .if TOS_VERSION >= $206
    bcs Done
    .endif
    bne OtherDensity
    and.b #SEEK_ERRORS,d7
    beq IsThere

    ; No header there: the disk may have the other density.
    OtherDensity:
    move.w [DriveState::DENSITY,a1],d0
    and.w #HIGH_DENSITY,d0
    eori.w #HIGH_DENSITY,d0
    .if TOS_VERSION >= $206
    move.w d0,[DriveState::DENSITY,a1]
    tst.b [IsPlainSt]
    bne HasDensity
    move.w d0,[FloppyDensity].w
    .else
    move.w d0,[FloppyDensity].w
    move.w d0,[DriveState::DENSITY,a1]
    .endif
    HasDensity:
    subq.w #1,[SeekTries]
    bne Done
    bsr GoToTrack0
    bra Retry
    IsThere:
    SetDriveTrack [FloppyTrack].w
    clr.w d7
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
    WithDriveTrack clr
    Done:
    rts
.endproc

;; The step rates for high density disks, by those of <DriveState::STEP_RATE>: as the clock runs at twice the speed, 6
;; and 3 ms take another code, 12 ms becomes 6 and 2 ms becomes 3.
HighDensityStepRates:
    .byte 1, 1, 0, 0

;; Runs a command that moves the head, at the drive's step rate, and waits for its end.
;; In: d6 = the command, a1 = the drive's <DriveState>
;; Out: d7 = the floppy controller's status, d6 = 0, or if the drive didn't answer $FFFF, in TOS 2.05 1, zero = set if
;;   it did, carry = in TOS 2.06 set if it didn't
.proc RunFdcCommand
    move.w [DriveState::STEP_RATE,a1],d0
    .if TOS_VERSION >= $206
    and.w #STEP_RATE_BITS,d0
    .else
    and.b #STEP_RATE_BITS,d0
    .endif
    tst.w [DriveState::DENSITY,a1]
    beq HasRate
    lea [HighDensityStepRates],a0
    move.b [0,a0,d0.w],d0
    HasRate:
    or.b d0,d6
    .if TOS_VERSION >= $206
    or.b [a1],d6
    tst.b [IsPlainSt]
    bne HasDensity
    .endif
    move.w [DriveState::DENSITY,a1],[FloppyDensity].w
    HasDensity:
    move.l [_hz_200].w,d7
    add.l #MEGA_STE_FDC_TICKS,d7
    move.w #DMA_COMMAND,[a6]
    bsr.w ReadStatus
    btst #MOTOR_BIT,d0
    bne HasPatience
    move.l [_hz_200].w,d7
    add.l #MEGA_STE_FDC_TICKS_MOTOR,d7
    HasPatience:
    bsr.w WriteCommand
    Wait:
    cmp.l [_hz_200].w,d7
    bcs TimedOut
    btst #DISK_DONE_BIT,[Mfp].w
    bne Wait
    bsr.w ReadFdc
    clr.w d6
    rts
    TimedOut:
    bsr StopFdc
    .if TOS_VERSION >= $206
    moveq #0,d6
    subq.w #1,d6
    .else
    moveq #1,d6
    .endif
    rts
.endproc

;; Stops the floppy controller's command.
;; Out: d7 = the status
.proc StopFdc
    move.w #DMA_COMMAND,[a6]
    move.w #FDC_STOP,d7
    bsr.w WriteFdc
    move.w #3 - 1,d0
    NextTick:
    move.b [Mfp + MfpRegister::COUNT_C].w,d1
    WaitForTick:
    cmp.b [Mfp + MfpRegister::COUNT_C].w,d1
    beq WaitForTick
    dbf d0,NextTick
    bsr ReadFdc
    rts
.endproc

;; Selects the call's drive and side, and gives the floppy controller the head's track and the call's sector, and the
;; DMA chip the address.
.proc SelectDrive
    clr.w [DrivesOff].w
    move.w [FloppyDrive].w,d0
    addq.b #1,d0
    lsl.b #DRIVE_SHIFT,d0
    or.w [FloppySide].w,d0
    eori.b #DRIVE_LINES,d0
    and.b #DRIVE_LINES,d0
    bsr SetDriveLines
    move.w #DMA_TRACK,[a6]
    TakeDriveTrack d7
    bsr WriteFdc
    .if TOS_VERSION < $206
    clr.b [DmaHighCleared].w
    .endif
.endproc

;; Gives the floppy controller the call's sector, and the DMA chip the address.
.proc SetSectorAndAddress
    move.w #DMA_SECTOR,[a6]
    move.w [FloppySector].w,d7
    bsr WriteFdc
    move.b [FloppyBuffer + 3].w,[DmaLow].w
    move.b [FloppyBuffer + 2].w,[DmaMiddle].w
    move.b [FloppyBuffer + 1].w,[DmaHigh].w
    rts
.endproc

;; Sets port A's <DRIVE_LINES>, and leaves its other lines as they are.
;; In: d0 = the lines
;; Out: d2 = port A's value before
.proc SetDriveLines
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    move.b #PORT_A,[SoundSelect].w
    move.b [SoundSelect].w,d1
    move.b d1,d2
    and.b #OTHER_LINES,d1
    or.b d0,d1
    move.b d1,[SoundWrite].w
    move [a7]+,sr
    rts
.endproc

;; Writes a command to the floppy controller.
;; In: d6 = the command
.proc WriteCommand
    bsr WaitForFdc
    move.w d6,[DmaData].w
    rts
.endproc

;; Writes to the floppy controller's or the DMA chip's register that <DmaMode> has selected.
;; In: d7 = the value
.proc WriteFdc
    bsr WaitForFdc
    move.w d7,[DmaData].w
    rts
.endproc

;; Reads the register that <DmaMode> has selected.
;; Out: d7 = the value
.proc ReadFdc
    bsr WaitForFdc
    move.w [DmaData].w,d7
    rts
.endproc

;; Reads the register that <DmaMode> has selected, the status in every place that calls this.
;; Out: d0 = the value
.proc ReadStatus
    bsr WaitForFdc
    move.w [DmaData].w,d0
    rts
.endproc

;; Waits a moment, as the floppy controller needs between two uses: for three changes of timer C's count, up to 78
;; microseconds, however fast the processor is.
;; Keeps: d0-d7, a0-a6
.proc WaitForFdc
    movem.l d0-d1,-[a7]
    move.w #3 - 1,d0
    NextTick:
    move.b [Mfp + MfpRegister::COUNT_C].w,d1
    Wait:
    cmp.b [Mfp + MfpRegister::COUNT_C].w,d1
    beq Wait
    dbf d0,NextTick
    movem.l [a7]+,d0-d1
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
    lea [LastUses],a0
    clr.l [a0]+
    clr.l [a0]
    move.w [FloppyFrame::DRIVE - -4,a7],[DriveInUse]
    IsInDrive:
    clr.w [FloppyFrame::DRIVE - -4,a7]
    Done:
    rts
.endproc

;; Notes for the call's drive whether its disk may have been changed.
;; In: d0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>
.proc MarkDisk
    lea [DiskStates].w,a0
    move.b d0,-[a7]
    move.w [FloppyDrive].w,d0
    cmpi.w #1,[_nflops]
    bne HasDrive
    move.w [DriveInUse],d0
    HasDrive:
    move.b [a7]+,[0,a0,d0.w]
    rts
.endproc

;; The XBIOS call `Floprate`: the step rate of a drive, which it changes unless the new one is -1 or, in TOS 2.06, one
;; of the codes -2 to -4. In TOS 2.06, <RATE_WITHOUT_SPIN_UP> and <RATE_WITH_SPIN_UP> set whether the commands that move
;; the head wait for the motor, and <RATE_GET_SPIN_UP> asks for that.
;; Out: d0 = the rate that was there, in the floppy controller's code; or with one of the special codes 0, or -1 when
;;   they were asked for and don't wait
.proc SetStepRate
    .enum Frame
        DRIVE = 4
        STEP_RATE = 6
    .endenum
    lea [DriveStates],a1
    tst.w [Frame::DRIVE,a7]
    beq HasDrive
    lea [DriveStates + DriveState::SIZE],a1
    HasDrive:
    move.w [DriveState::STEP_RATE,a1],d0
    move.w [Frame::STEP_RATE,a7],d1
    cmp.w #-1 & $FFFF,d1
    beq Done
    .if TOS_VERSION >= $206
    cmp.w #RATE_WITHOUT_SPIN_UP & $FFFF,d1
    beq WithoutSpinUp
    cmp.w #RATE_WITH_SPIN_UP & $FFFF,d1
    beq WithSpinUp
    cmp.w #RATE_GET_SPIN_UP & $FFFF,d1
    beq GetSpinUp
    .endif
    move.w d1,[DriveState::STEP_RATE,a1]
    Done:
    ext.l d0
    rts
    .if TOS_VERSION >= $206

    ; Codes below -1 set and give how the drive's motor comes up to speed.
    WithoutSpinUp:
    move.b #FDC_NO_SPIN_UP,[a1]
    moveq #0,d0
    rts
    WithSpinUp:
    clr.b [a1]
    moveq #0,d0
    rts
    GetSpinUp:
    tst.b [a1]
    sne d0
    ext.w d0
    ext.l d0
    rts
    .endif
.endproc

.if TOS_VERSION >= $206
;; Copies the sectors that a call has read into <LowBuffer> to where the call wants them.
.proc CopyFromLowBuffer
    move.w [CopyCount],d1
    beq Done
    clr.w [CopyCount]
    movea.l [CopyPlace],a0
    movea.l [LowBuffer],a1

    ; 16 bytes at a time.
    CopySectors:
    asl.w #SECTOR_LINES_SHIFT,d1
    subq.w #1,d1
    NextLongs:
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    dbf d1,NextLongs
    Done:
    rts
.endproc

;; Has a call that reads use <LowBuffer> when its own buffer is in memory that the DMA chip doesn't reach, and
;; <CopyFromLowBuffer> copy the sectors at the end. If there is no such buffer the call ends.
;; In: a7 = the stack, which after two return addresses has <FloppyFrame>'s arguments
;; Out: d0 = <ERROR_NO_BUFFER>, if the call ends
.proc ReadToLowBuffer
    cmpi.l #LOW_MEMORY_END,[FloppyFrame::BUFFER - -4,a7]
    bcs CopyFromLowBuffer::Done
    bsr FindLowBuffer
    move.l [FloppyFrame::BUFFER - -4,a7],[CopyPlace]
    move.l [LowBuffer],[FloppyFrame::BUFFER - -4,a7]
    move.w [FloppyFrame::COUNT - -4,a7],[CopyCount]
    rts
.endproc

;; Copies the sectors that a call writes to <LowBuffer>, and has the call use that, when its own buffer is in memory
;; that the DMA chip doesn't reach. If there is no such buffer the call ends.
;; In: a7 = the stack, which after two return addresses has <FloppyFrame>'s arguments
;; Out: d0 = <ERROR_NO_BUFFER>, if the call ends
.proc WriteFromLowBuffer
    cmpi.l #LOW_MEMORY_END,[FloppyFrame::BUFFER - -4,a7]
    bcs CopyFromLowBuffer::Done
    bsr FindLowBuffer
    movea.l [FloppyFrame::BUFFER - -4,a7],a1
    movea.l [LowBuffer],a0
    move.l a0,[FloppyFrame::BUFFER - -4,a7]
    move.w [FloppyFrame::COUNT - -4,a7],d1
    bra CopyFromLowBuffer::CopySectors
.endproc

;; Has a call that formats or checks a track use <LowBuffer> as <ReadToLowBuffer> does, where only the first sector, the
;; list of the bad ones, is copied at the end.
;; In: a7 = the stack, which after two return addresses has <FloppyFrame>'s arguments
;; Out: d0 = <ERROR_NO_BUFFER>, if the call ends
.proc CheckInLowBuffer
    cmpi.l #LOW_MEMORY_END,[FloppyFrame::BUFFER - -4,a7]
    bcs CopyFromLowBuffer::Done
    bsr FindLowBuffer
    move.l [FloppyFrame::BUFFER - -4,a7],[CopyPlace]
    move.l [LowBuffer],[FloppyFrame::BUFFER - -4,a7]
    move.w #1,[CopyCount]
    rts
.endproc

;; Finds the buffer that a machine with memory beyond the DMA chip's reach has for it, by its cookie. Without one it
;; ends the call that needs it, and drops the return addresses of the two routines in between.
;; Out: LowBuffer = its address
.proc FindLowBuffer
    tst.l [LowBuffer]
    bne Done
    movea.l [p_cookies].w,a0
    cmpa.w #0,a0
    beq NoBuffer
    NextCookie:
    tst.l [a0]
    beq NoBuffer
    cmpi.l #COOKIE_LOW_BUFFER,[a0]+
    beq IsFound
    addq.l #4,a0
    bra NextCookie
    IsFound:
    move.l [a0]+,[LowBuffer]
    Done:
    rts
    NoBuffer:
    addq.l #8,a7
    moveq #ERROR_NO_BUFFER,d0
    rts
.endproc
.endif
