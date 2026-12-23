; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: THE FLOPPY DRIVES
;;
;; The floppy driver: moving a drive's head, reading sectors through the DMA chip, and watching the drives between
;; reads. In these routines A1 has the address of the drive's <DriveState>, D7 a value for the floppy controller or from
;; it, and D6 a command. BootRom.asm describes the program as a whole.

;; Moves a drive's head to track 0, and so finds out whether there is a drive.
;; In: A7 = the stack, which after the return address has <FloprdFrame>'s arguments, of which only the state and the
;;   drive matter
;; Out: D0 = 0, or the error's code
.proc ResetDrive
    movea.l [FloprdFrame::STATE,a7],a1
    st [DriveState::READY,a1]
    move.w [seekrate],[DriveState::STEP_RATE,a1]
    moveq #ERROR_GENERAL,d0
    bsr.w StartFloppy
    bsr.w SelectDrive

    ; If track 0 isn't found, the head is moved in and tried once more.
    bsr.w GoToTrack0
    beq Tried
    moveq #RESET_TRACK,d7
    bsr.w SeekTrack
    bne Tried
    bsr.w GoToTrack0
    Tried:
    seq [DriveState::READY,a1]
    bne.w EndWithError
    clr.w [DriveState::TRACK,a1]
    bra.w EndFloppy
.endproc

;; The XBIOS call `Floprd`, which reads sectors of one track.
;; In: A7 = the stack, which after the return address has <FloprdFrame>'s arguments
;; Out: D0 = 0, or the error's code
.proc ReadFloppy
    bsr.w ChooseDisk
    moveq #ERROR_READ,d0
    bsr.w StartFloppy
    Retry:
    bsr.w SelectDrive
    bsr.w GoToTrack
    bne.w TryAgain

    ; The DMA chip: changing the direction and back empties it, and then it gets the number of sectors.
    move.w #ERROR_GENERAL,[FloppyError]
    move.w #DMA_COUNT,[DmaMode]
    move.w #DMA_WRITE | DMA_COUNT,[DmaMode]
    move.w #DMA_COUNT,[DmaMode]
    move.w [FloppyCount],[DmaData]
    move.w #DMA_COMMAND,[DmaMode]
    move.w #FDC_READ_SECTORS,d7
    bsr.w WriteFdc

    ; The command reads sector after sector, and is stopped once the DMA chip has come to the end.
    move.l #FDC_PATIENCE,d7
    movea.l [FloppyEnd],a2
    Wait:
    btst #DISK_DONE_BIT,[MfpInputs]
    beq CommandDone
    subq.l #1,d7
    beq TimedOut
    move.b [DmaHigh],[DmaPlace + 1]
    move.b [DmaMiddle],[DmaPlace + 2]
    move.b [DmaLow],[DmaPlace + 3]
    cmpa.l [DmaPlace],a2
    bgt Wait
    bsr.w StopFdc
    bra CommandDone

    ; The drive doesn't answer.
    TimedOut:
    move.w #ERROR_NOT_READY,[FloppyError]
    bsr.w StopFdc
    bra TryAgain

    ; How did it go?
    CommandDone:
    move.w #DMA_COUNT,[DmaMode]
    move.w [DmaMode],d0
    btst #DMA_OK_BIT,d0
    beq TryAgain
    move.w #DMA_COMMAND,[DmaMode]
    bsr.w ReadStatus
    and.b #READ_ERRORS,d0
    beq.w EndFloppy
    bsr SetFloppyError

    ; Before the last try, the head finds its track anew.
    TryAgain:
    cmpi.w #1,[RetriesLeft]
    bne CountRetry
    bsr.w ReseekTrack
    CountRetry:
    subq.w #1,[RetriesLeft]
    bpl.w Retry
    bra.w EndWithError
.endproc

;; Makes an error's code of the floppy controller's status. The last test is the wrong way round: data that is wrong by
;; its check bytes gives <UsualError>, and a byte that was lost gives <ERROR_CHECK>. The first test never finds
;; anything, as the bit isn't one of <READ_ERRORS>.
;; In: D0 = the status's <READ_ERRORS>
;; Out: FloppyError = the code
;; Out: D1 = the code
.proc SetFloppyError
    move.w #ERROR_PROTECTED,d1
    btst #PROTECTED_BIT,d0
    bne HasError
    move.w #ERROR_NO_SECTOR,d1
    btst #NO_SECTOR_BIT,d0
    bne HasError
    move.w #ERROR_CHECK,d1
    btst #CHECK_BIT,d0
    beq HasError
    move.w [UsualError],d1
    HasError:
    move.w d1,[FloppyError]
    rts
.endproc

;; Watches the floppy drives while nothing is read, at each vertical blanking: it looks at the write protection of a
;; drive every eighth time, and deselects the drives once the motor has stopped.
.proc WatchDrives
    st [MotorOn]
    tst.w [FloppyBusy]
    bne.w Done
    move.l [_frclock],d0
    move.b d0,d1

    ; One drive's sensor, in turn. With a single drive, that drive is looked at both times.
    and.b #PROTECTION_TICKS,d1
    bne LatchProtection
    move.w #DMA_COMMAND,[DmaMode]
    lsr.b #PROTECTION_SHIFT,d0
    and.w #1,d0
    lea [ProtectedNow],a0
    adda.w d0,a0
    cmp.w [_nflops],d0
    bne HasDrive
    clr.w d0
    HasDrive:
    addq.b #1,d0
    lsl.b #DRIVE_SHIFT,d0
    eori.b #DRIVE_LINES,d0
    bsr.w SetDriveLines
    move.w [DmaData],d0
    btst #PROTECTED_BIT,d0
    sne [a0]

    ; The drives that were selected are again.
    move.b d2,d0
    bsr.w SetDriveLines

    ; A disk that was protected at any time may have been another.
    LatchProtection:
    move.w [ProtectedNow],d0
    or.w d0,[ProtectedSince]
    tst.w [DrivesOff]
    bne AreOff

    ; Does the motor still run?
    bsr.w ReadStatus
    btst #MOTOR_BIT,d0
    bne Done
    move.b #DRIVE_LINES,d0
    bsr.w SetDriveLines
    move.w #1,[DrivesOff]
    AreOff:
    clr.w [MotorOn]
    Done:
    rts
.endproc

;; Begins a call of the floppy driver: keeps the registers, takes the arguments, and moves the head to track 0 if the
;; drive's track isn't known.
;; In: D0 = the code for an error that nothing better is known of; A7 = the stack, which after two return addresses has
;;   <FloprdFrame>'s arguments
;; Out: A1 = the address of the drive's <DriveState>
.proc StartFloppy
    movem.l d3-d7/a3-a6,[FloppyRegisters]
    move.w d0,[UsualError]
    move.w d0,[FloppyError]
    move.w #1,[FloppyBusy]
    move.l [FloprdFrame::BUFFER + NESTED,a7],[FloppyBuffer]
    movea.l [FloprdFrame::STATE + NESTED,a7],a1
    move.w [FloprdFrame::DRIVE + NESTED,a7],[FloppyDrive]
    move.w [FloprdFrame::SECTOR + NESTED,a7],[FloppySector]
    move.w [FloprdFrame::TRACK + NESTED,a7],[FloppyTrack]
    move.w [FloprdFrame::SIDE + NESTED,a7],[FloppySide]
    move.w [FloprdFrame::COUNT + NESTED,a7],[FloppyCount]
    move.w #FLOPPY_RETRIES,[RetriesLeft]

    ; Where the sectors end.
    moveq #0,d7
    move.w [FloppyCount],d7
    lsl.w #SECTOR_SHIFT - 1,d7
    lsl.w #1,d7
    movea.l [FloppyBuffer],a0
    adda.l d7,a0
    move.l a0,[FloppyEnd]

    ; Is the head's place known?
    tst.w [DriveState::READY,a1]
    bne Done
    bsr.w SelectDrive
    bsr.w GoToTrack0
    bne Done
    clr.w [DriveState::TRACK,a1]
    move.w #1,[DriveState::READY,a1]
    Done:
    rts
.endproc

;; Ends a call of the floppy driver that failed.
;; Out: D0 = the error's code
.proc EndWithError
    move.w [FloppyError],d0
    ext.l d0
    bra RestoreRegisters
.endproc

;; Ends a call of the floppy driver that went well. A last move to the track that the head is on already has the motor
;; stop after a while.
;; Out: D0 = 0
.proc EndFloppy
    move.w #DMA_VALUE,[DmaMode]
    move.w [DriveState::TRACK,a1],d7
    bsr.w WriteFdc
    move.w #FDC_SEEK,d6
    bsr.w RunFdcCommand
    clr.l d0
    ; Falls into RestoreRegisters.
.endproc

;; Gives the caller of the floppy driver its registers back.
;; In: D0 = the answer
.proc RestoreRegisters
    movem.l [FloppyRegisters],d3-d7/a3-a6
    clr.w [FloppyBusy]
    tst.w d0
    rts
.endproc

;; Moves the head to the read's track. Nothing calls this.
.proc SeekWithoutCheck
    move.w [FloppyTrack],d7
    ; Falls into SeekTrack.
.endproc

;; Moves the head, without looking whether it is the right track.
;; In: D7 = the track
;; Out: zero = clear if the drive doesn't answer
.proc SeekTrack
    move.w #DMA_VALUE,[DmaMode]
    bsr.w WriteFdc
    move.w #FDC_SEEK,d6
    move.w #ERROR_SEEK,[FloppyError]
    bra.w RunFdcCommand
.endproc

;; Moves the head to the read's track by way of track 0 and <RESEEK_TRACK>, for when the head isn't where it should be.
;; Out: zero = clear if it failed
.proc ReseekTrack
    move.w #ERROR_SEEK,[FloppyError]
    bsr GoToTrack0
    bne GoToTrack::Done
    clr.w [DriveState::TRACK,a1]
    move.w #DMA_TRACK,[DmaMode]
    clr.w d7
    bsr.w WriteFdc
    move.w #DMA_VALUE,[DmaMode]
    move.w #RESEEK_TRACK,d7
    bsr.w WriteFdc
    move.w #FDC_SEEK,d6
    bsr RunFdcCommand
    bne GoToTrack::Done
    move.w #RESEEK_TRACK,[DriveState::TRACK,a1]
    ; Falls into GoToTrack.
.endproc

;; Moves the head to the read's track, and sees by a sector's header that it is there.
;; Out: zero = clear if it failed
.proc GoToTrack
    move.w #ERROR_SEEK,[FloppyError]
    move.w #DMA_VALUE,[DmaMode]
    move.w [FloppyTrack],d7
    bsr.w WriteFdc
    moveq #FDC_SEEK_VERIFY,d6
    bsr RunFdcCommand
    bne Done
    move.w [FloppyTrack],[DriveState::TRACK,a1]
    and.b #SEEK_ERRORS,d7
    Done:
    rts
.endproc

;; Moves the head to track 0.
;; Out: zero = clear if it failed
.proc GoToTrack0
    clr.w d6 ; FDC_RESTORE
    bsr RunFdcCommand
    bne Done
    btst #TRACK_0_BIT,d7
    eori #ZERO_FLAG,ccr
    Done:
    rts
.endproc

;; Runs a command that moves the head, at the drive's step rate, and waits for its end.
;; In: D6 = the command
;; Out: D7 = the floppy controller's status; D6 = 0, or 1 if the drive didn't answer; zero = set if it did
.proc RunFdcCommand
    move.w [DriveState::STEP_RATE,a1],d0
    and.b #STEP_RATE_BITS,d0
    or.b d0,d6

    ; A motor that stands still needs more time.
    move.l #FDC_PATIENCE,d7
    move.w #DMA_COMMAND,[DmaMode]
    bsr.w ReadStatus
    btst #MOTOR_BIT,d0
    bne HasPatience
    move.l #FDC_PATIENCE_MOTOR,d7
    HasPatience:
    bsr.w WriteCommand
    Wait:
    subq.l #1,d7
    beq TimedOut
    btst #DISK_DONE_BIT,[MfpInputs]
    bne Wait
    bsr.w ReadFdc
    clr.w d6
    rts
    TimedOut:
    bsr StopFdc
    move.w #1,d6
    rts
.endproc

;; Stops the floppy controller's command.
;; Out: D7 = the status
.proc StopFdc
    move.w #DMA_COMMAND,[DmaMode]
    move.w #FDC_STOP,d7
    bsr.w WriteFdc
    move.w #FDC_STOP_WAIT,d7
    Wait:
    dbf d7,Wait
    bsr.w ReadFdc
    rts
.endproc

;; Selects the read's drive and side, and gives the floppy controller its track and sector, and the DMA chip the
;; address.
.proc SelectDrive
    clr.w [DrivesOff]
    move.w [FloppyDrive],d0
    addq.b #1,d0
    lsl.b #DRIVE_SHIFT,d0
    or.w [FloppySide],d0
    eori.b #DRIVE_LINES,d0
    and.b #DRIVE_LINES,d0
    bsr SetDriveLines
    move.w #DMA_TRACK,[DmaMode]
    move.w [DriveState::TRACK,a1],d7
    bsr WriteFdc
    clr.b [DmaPlace]
    move.w #DMA_SECTOR,[DmaMode]
    move.w [FloppySector],d7
    bsr WriteFdc
    move.b [FloppyBuffer + 3],[DmaLow]
    move.b [FloppyBuffer + 2],[DmaMiddle]
    move.b [FloppyBuffer + 1],[DmaHigh]
    rts
.endproc

;; Sets port A's <DRIVE_LINES>, and leaves its other lines as they are.
;; In: D0 = the lines
;; Out: D2 = port A's value before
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
;; In: D6 = the command
.proc WriteCommand
    bsr WaitForFdc
    move.w d6,[DmaData]
    bra WaitForFdc
.endproc

;; Writes to the floppy controller's or the DMA chip's register that <DmaMode> has selected.
;; In: D7 = the value
.proc WriteFdc
    bsr WaitForFdc
    move.w d7,[DmaData]
    bra WaitForFdc
.endproc

;; Reads the register that <DmaMode> has selected.
;; Out: D7 = the value
.proc ReadFdc
    bsr WaitForFdc
    move.w [DmaData],d7
    bra WaitForFdc
.endproc

;; Reads the register that <DmaMode> has selected, the status in every place that calls this.
;; Out: D0 = the value
.proc ReadStatus
    bsr WaitForFdc
    move.w [DmaData],d0
    ; Falls into WaitForFdc.
.endproc

;; Waits a moment, as the floppy controller needs between two uses.
;; Keeps: D7
.proc WaitForFdc
    move sr,-[a7]
    move.w d7,-[a7]
    move.w #FDC_WAIT,d7
    Wait:
    dbf d7,Wait
    move.w [a7]+,d7
    move [a7]+,sr
    rts
.endproc

;; Has the only drive stand for both: when a read is for the drive that it doesn't stand for now, <etv_critic>'s routine
;; gets <ERROR_OTHER_DISK>, to ask for the other disk. The read's drive then becomes A.
;; In: A7 = the stack, which after two return addresses has <FloprdFrame>'s arguments
.proc ChooseDisk
    cmpi.w #1,[_nflops]
    bne Done
    move.w [FloprdFrame::DRIVE + NESTED,a7],d0
    cmp.w [SharedDrive],d0
    beq IsDriveA
    move.w d0,-[a7]
    move.w #ERROR_OTHER_DISK,-[a7]
    bsr.w ReportDiskError
    addq.w #4,a7

    ; Either disk may be another now.
    move.w #$FFFF,[ProtectedSince]
    move.w [FloprdFrame::DRIVE + NESTED,a7],[SharedDrive]
    IsDriveA:
    clr.w [FloprdFrame::DRIVE + NESTED,a7]
    Done:
    rts
.endproc

;; Notes for the read's drive whether its disk may have been changed. Nothing calls this.
;; In: D0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>
.proc MarkDisk
    lea [DiskChanged],a0
    move.b d0,-[a7]
    move.w [FloppyDrive],d0
    move.b [a7]+,[0,a0,d0.w]
    rts
.endproc

;; Ten bytes that nothing uses, and that aren't a program.
LeftOver:
    .dbyt $AED6, $8C17, $FB80, $6A2B, $A600

;; Calls <hdv_init>'s routine.
;; Out: D0 = the routine's answer, or <ERROR_NO_DEVICE> if the vector is 0
.proc InitializeDrives
    move.l [hdv_init],-[a7]
    ; Falls into CallOrFail.
.endproc

;; Goes to a vector's routine, for a drive that isn't a floppy drive.
;; In: A7 = the stack, which has the vector, a long, over the caller's return address
;; Out: D0 = the routine's answer, or <ERROR_NO_DEVICE> if the vector is 0
.proc CallOrFail
    moveq #ERROR_NO_DEVICE,d0
    ; Falls into CallVector.
.endproc

;; Goes to a vector's routine, or returns if the vector is 0.
;; In: A7 = the stack, which has the vector, a long, over the caller's return address; D0 = the answer if the vector is
;;   0
;; Out: D0 = the routine's answer
.proc CallVector
    tst.l [a7]
    bne Go
    tst.l [a7]+
    Go:
    rts
.endproc

;; Calls <swv_vec>'s routine, for <GetDriveState>.
;; Out: D0 = the routine's answer, or 0
.proc CallSwitchVector
    clr.l d0
    move.l [swv_vec],-[a7]
    bra CallVector
.endproc

;; Calls <hdv_bpb>'s routine.
;; Out: D0 = the routine's answer, or 0
.proc CallParameters
    clr.l d0
    move.l [hdv_bpb],-[a7]
    bra CallVector
.endproc

;; Calls <hdv_rw>'s routine.
;; Out: D0 = the routine's answer, or <ERROR_NO_DEVICE>
.proc CallReadWrite
    move.l [hdv_rw],-[a7]
    bra CallOrFail
.endproc

;; Calls <hdv_boot>'s routine.
;; Out: D0 = the routine's answer, or <ERROR_NO_DEVICE>
.proc CallBoot
    move.l [hdv_boot],-[a7]
    bra CallOrFail
.endproc

;; Calls <hdv_mediach>'s routine.
;; Out: D0 = the routine's answer, or 0
.proc CallMediaChange
    clr.l d0
    move.l [hdv_mediach],-[a7]
    bra CallVector
.endproc
