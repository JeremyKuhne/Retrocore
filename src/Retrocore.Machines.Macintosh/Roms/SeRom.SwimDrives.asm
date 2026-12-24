; retrocore: style=strict
;; Macintosh SE FDHD ROM: the disk's driver, the SWIM and its drives ($435A18-$435D93)
;;
;; The Macintosh SE FDHD has a SWIM in the place of the IWM. It is an IWM until <ChooseDiskChip> writes four modes to it
;; in a row, and then an ISM, with other registers at the same addresses (<Ism>). The driver uses the ISM for disks in
;; MFM, those of 720 KB and 1.4 MB, and the IWM for those of 400 and 800 KB. <DiskVariable::IS_ISM> says which one the
;; chip is, and the routines of PlusRom.SonyDrives.asm go on here while it is the ISM.
;;
;; The same ROM works with an IWM: <FindSwim> looks which chip there is.

;; The registers of the SWIM as the ISM, as offsets from <IwmBase>: the first eight are for writing, the others for
;; reading.
.enum Ism
    ;; The next byte to write to the disk.
    WRITE_DATA = $0000
    ;; The next byte to write to the disk, as a mark: without the clock pulse that a byte in MFM would have.
    WRITE_MARK = $0200
    ;; Writes the two bytes of the CRC to the disk. While there is no read or write, sets up the IWM (<IWM_SETUP>).
    WRITE_CRC = $0400
    ;; The next of the 16 parameters. An access to <Ism::CLEAR_MODE> starts again with the first.
    WRITE_PARAMETER = $0600
    ;; The lines CA0, CA1, CA2 and LSTRB, and which of them are outputs: <IsmPhase>.
    WRITE_PHASE = $0800
    ;; The setup, <ISM_SETUP>.
    WRITE_SETUP = $0A00
    ;; Clears the bits of the mode, <IsmMode>, that are set in the byte.
    CLEAR_MODE = $0C00
    ;; Sets the bits of the mode that are set in the byte.
    SET_MODE = $0E00
    ;; The next byte from the disk.
    READ_DATA = $1000
    ;; The next byte from the disk, which may be a mark.
    READ_MARK = $1200
    ;; What went wrong since this was read last. Reading clears it.
    READ_ERROR = $1400
    ;; The next of the 16 parameters.
    READ_PARAMETER = $1600
    ;; What <Ism::WRITE_PHASE> has.
    READ_PHASE = $1800
    ;; What <Ism::WRITE_SETUP> has.
    READ_SETUP = $1A00
    ;; The mode, <IsmMode>.
    READ_MODE = $1C00
    ;; How the bytes come along, and the drive's answer: <IsmHandshake>.
    HANDSHAKE = $1E00
.endenum

;; The bits of the ISM's mode.
.enum IsmMode
    CLEAR_FIFO = $01 ;; Forgets the bytes that wait, and starts the CRC again. It is set and then cleared.
    DRIVE_1 = $02 ;; Turns on the drives inside.
    DRIVE_2 = $04 ;; Turns on the drives at the connector.
    ACTION = $08 ;; Reads or writes.
    WRITE = $10 ;; Writes rather than reads.
    HEAD_SELECT = $20 ;; A line that the Macintosh SE FDHD doesn't use for the head.
    ISM = $40 ;; The chip is the ISM. Cleared, it is the IWM.
    MOTOR_ON = $80 ;; Has <IsmMode::DRIVE_1> and <IsmMode::DRIVE_2> count.
.endenum

;; The bits of the ISM's lines to the drive.
.enum IsmPhase
    CA0 = $01 ;; The line CA0.
    CA1 = $02 ;; The line CA1.
    CA2 = $04 ;; The line CA2.
    ALL_LINES = $07 ;; All three.
    STROBE = $08 ;; The line LSTRB.
    DIRECTIONS = $F0 ;; All four are outputs.
.endenum

;; The bits of the ISM's handshake.
.enum IsmHandshake
    CRC_WRONG = $02 ;; The CRC up to here isn't 0.
    SENSE_BIT = 3 ;; The drive's answer, as <DriveLine> chooses it: a bit number.
    ERROR_BIT = 5 ;; Something is in <Ism::READ_ERROR>: a bit number.
    ERROR = $20 ;; The same as a mask.
    READY = $80 ;; There is a byte to read, or room for one to write.
.endenum

;; The IWM's mode that makes the SWIM an ISM, if it is written, then <SE_IWM_MODE>, and then this again twice.
ISM_SWITCH_MODE = SE_IWM_MODE | $40

;; What <Ism::WRITE_CRC> gets, the IWM's setup: its motor timer lasts twice as long, but can be ended before.
IWM_SETUP = $C0

;; The ISM's setup for a SuperDrive: it gives and takes a pulse for each transition.
ISM_SETUP = $20

;; What <Ism::CLEAR_MODE> gets to have the ISM neither read nor write. The parameters start from the first again then.
ISM_AT_REST = IsmMode::ACTION | IsmMode::WRITE | IsmMode::HEAD_SELECT

;; What <Ism::CLEAR_MODE> gets to make the chip an IWM again.
ISM_OFF = ISM_AT_REST | IsmMode::ISM | IsmMode::MOTOR_ON

;; How often <SetIsmParameters> writes the parameters, less 1, and how many there are.
PARAMETER_TRIES = 4
ISM_PARAMETERS = 16

;; How many sectors a side of a track has on a disk of 720 KB, and on one of 1.4 MB.
MFM_SECTORS = 9
HIGH_DENSITY_SECTORS = 18

;; The result when a disk of high density was written as one of 400 or 800 KB: the driver takes it, but can't use it.
ERROR_WRONG_DENSITY = -400

;; How often <FindDiskFormat> looks for an address, less 1.
FORMAT_TRIES = 5

;; What <FindMfmAddress> gives for the format of sectors of 512 bytes: the address's fourth byte, 2, with bit 5 set.
MFM_FORMAT = $22

;; Writes the four modes that make the SWIM an ISM. The motor must be off and Q6 on, with Q7 off before.
;; In: a0 = the IWM
;; Out: d0 = <ISM_SWITCH_MODE>
;; Keeps: d1-d7, a0-a7
.macro SwitchToIsm
    moveq #ISM_SWITCH_MODE,d0
    move.b d0,[Iwm::Q7_ON,a0]
    move.b #SE_IWM_MODE,[Iwm::Q7_ON,a0]
    move.b d0,[Iwm::Q7_ON,a0]
    move.b d0,[Iwm::Q7_ON,a0]
.endmacro

;; Checks if the ISM's phase register keeps a value, as it does only while the chip is the ISM.
;; Parameters:
;;   lines = the value
;;   other = where to go if it doesn't
.macro CheckPhase lines, other
    moveq #(lines) - $100,d0
    move.b d0,[Ism::WRITE_PHASE,a0]
    cmp.b [Ism::READ_PHASE,a0],d0
    bne other
.endmacro

;; Checks if the disk controller is a SWIM: tries to make it an ISM, looks whether the ISM's registers are there, and
;; makes it an IWM again.
;; Out: DiskVariable::HAS_SWIM = $FF if it is, a1 = <DiskVariables>, a0 = the IWM, d0 = changed
;; Keeps: d1-d7, a2-a7
.proc FindSwim
    movea.l [DiskVariables].w,a1
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    movea.l [IwmAddress].w,a0
    tst.b [Iwm::INTERNAL,a0]
    tst.b [Iwm::Q7_OFF,a0]
    tst.b [Iwm::MOTOR_OFF,a0]
    tst.b [Iwm::Q6_ON,a0]
    SwitchToIsm
    CheckPhase IsmPhase::DIRECTIONS | IsmPhase::CA2 | IsmPhase::CA0, NoSwim
    CheckPhase IsmPhase::DIRECTIONS | IsmPhase::CA2 | IsmPhase::CA1, NoSwim
    CheckPhase IsmPhase::DIRECTIONS | IsmPhase::ALL_LINES, NoSwim
    st [DiskVariable::HAS_SWIM,a1]
    move.b #ISM_OFF,[Ism::CLEAR_MODE,a0]
    NoSwim:
    tst.b [Iwm::Q7_OFF,a0]
    tst.b [Iwm::Q6_OFF,a0]
    tst.b [Iwm::DRIVE_ON,a0]
    move [a7]+,sr
    rts
.endproc

;; Makes the SWIM what the drive's disk needs, an ISM for one in MFM and otherwise an IWM, and sets it up. Without a
;; SWIM it only sets the IWM's mode, as <SetIwmMode> does.
;; In: a0 = the IWM, if there is no SWIM
;; Out: d0 = 0, or <ERROR_IWM>, a word, zero = set for 0, a0 = the IWM, a1 = <DiskVariables>, d1 = the drive's record in
;;   them, a word, DiskVariable::IS_ISM = $FF for the ISM, 0 for the IWM, d2, a2 = changed
;; Keeps: d3-d7, a3-a7
.proc ChooseDiskChip
    bsr.w PointToDrive::Record
    tst.b [DiskVariable::HAS_SWIM,a1]
    bpl.w SetIwmMode
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    moveq #1,d2

    ; Which one is it now?
    TryAgain:
    movea.l [IwmAddress].w,a0
    move.b #ISM_AT_REST,[Ism::CLEAR_MODE,a0]
    CheckPhase IsmPhase::DIRECTIONS | IsmPhase::CA2 | IsmPhase::CA0, IsIwm
    CheckPhase IsmPhase::DIRECTIONS | IsmPhase::CA2 | IsmPhase::CA1, IsIwm
    CheckPhase IsmPhase::DIRECTIONS | IsmPhase::ALL_LINES, IsIwm
    tst.b [DriveRecord::MFM,a1,d1.w]
    bmi UseIsm
    move.b #ISM_OFF,[Ism::CLEAR_MODE,a0]
    tst.b [Iwm::Q7_OFF,a0]

    ; Sets the IWM's mode, also if it is to be an ISM next.
    IsIwm:
    clr.b [DiskVariable::IS_ISM,a1]
    move.l d2,-[a7]
    bsr.w SetIwmMode
    move.l [a7]+,d2
    tst.w d0
    bne Done
    tst.b [DriveRecord::MFM,a1,d1.w]
    bpl Done
    tst.b [Iwm::Q7_OFF,a0]
    tst.b [Iwm::MOTOR_OFF,a0]
    tst.b [Iwm::Q6_ON,a0]
    SwitchToIsm
    dbf d2,TryAgain
    bra Failed
    UseIsm:
    move.b #ISM_AT_REST,[Ism::CLEAR_MODE,a0]
    move.b #IWM_SETUP,[Ism::WRITE_CRC,a0]
    moveq #ISM_SETUP,d0
    move.b d0,[Ism::WRITE_SETUP,a0]
    cmp.b [Ism::READ_SETUP,a0],d0
    bne NotSetUp
    bsr SetIsmParameters
    beq Chosen
    NotSetUp:
    move.b #ISM_OFF,[Ism::CLEAR_MODE,a0]
    Failed:
    tst.b [Iwm::Q7_OFF,a0]
    moveq #ERROR_IWM,d0
    Chosen:
    seq [DiskVariable::IS_ISM,a1]
    Done:
    move [a7]+,sr
    tst.w d0
    rts
.endproc

;; Checks the ISM's parameters for the track that the heads are over, and writes them if they are others.
;; In: a0 = the IWM, a1 = <DiskVariables>, d1 = the drive's record in them, a word
;; Out: d0 = 0, or <ERROR_IWM>, a word, zero = set for 0, d2, a2 = changed
;; Keeps: d1, d3-d7, a0-a1, a3-a7
.proc SetIsmParameters
    move.w [DriveRecord::TRACK,a1,d1.w],d0
    lea [ParameterZones - 2,pc],a2
    NextZone:
    addq.w #2,a2
    cmp.w [a2]+,d0
    bge NextZone
    move.w [a2],d0
    lea [ParameterZones,pc,d0.w],a2
    moveq #PARAMETER_TRIES,d2

    ; The low word of D2 is the byte that is read, and the high one the tries, half of the time.
    TryAgain:
    move.b #ISM_AT_REST,[Ism::CLEAR_MODE,a0]
    swap d2
    moveq #ISM_PARAMETERS - 1,d0
    NextCheck:
    move.w [a7],[a7] ; Only takes time, as does the one below.
    move.b [Ism::READ_PARAMETER,a0],d2
    cmp.b [0,a2,d0.w],d2
    dbne d0,NextCheck
    bne WriteThem
    moveq #0,d0
    rts
    WriteThem:
    move.b #ISM_AT_REST,[Ism::CLEAR_MODE,a0]
    moveq #ISM_PARAMETERS - 1,d0
    NextWrite:
    move.w [a7],[a7]
    move.b [0,a2,d0.w],[Ism::WRITE_PARAMETER,a0]
    dbf d0,NextWrite
    swap d2
    dbf d2,TryAgain
    moveq #ERROR_IWM,d0
    rts
.endproc

;; The ISM's parameters by the track: for each zone the track after its last one, and where from here its parameters
;; are. The first zone has all 80 tracks, so the others are never reached.
ParameterZones:
    .dbyt TRACKS, IsmTimes - ParameterZones
    .dbyt TRACKS, OtherIsmTimes - ParameterZones
    .dbyt TRACKS, IsmTimes - ParameterZones
    .dbyt TRACKS, IsmTimes - ParameterZones

;; The parameters, the last one first: how long the chip makes the time between two transitions that it writes, and
;; between which limits it takes one that it reads for 2, 3 or 4 microseconds.
IsmTimes:
    .byte $3B, $57, $1B, $97, $19, $19, $2F, $2F, $1B, $1B, $18, $18, $2E, $2E, $41, $18

;; The same once more, for a zone of its own.
OtherIsmTimes:
    .byte $3B, $57, $1B, $97, $19, $19, $2F, $2F, $1B, $1B, $18, $18, $2E, $2E, $41, $18

    ; A joke of the ROM's makers.
    .byte "SO...WHAT ARE YOU STARING AT?   "

;; Goes on with <TransferDisk> for a disk that hasn't been used yet: finds out whether it is written in MFM. The drive
;; says if it is a disk of high density, which has to be. The other disks can be either.
;;
;; <DriveRecord::DISK> is one more than <DISK_USED> for a disk of high density with the addresses of a disk of 400 or
;; 800 KB on it, so that the next request comes here again.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc FindDiskFormat
    move.b [DiskVariable::HAS_SWIM,a1],d0
    and.b [DriveRecord::SUPER_DRIVE,a1,d1.w],d0
    bpl Found
    moveq #DriveLine::OWN_SPEED,d0
    bsr.w ReadDriveLine
    spl [DriveRecord::HIGH_DENSITY,a1,d1.w]

    ; The drive is set for GCR so far.
    bsr LookForAddress
    tst.w d0
    bmi TryMfm
    move.b [DriveRecord::HIGH_DENSITY,a1,d1.w],[DriveRecord::MFM,a1,d1.w]
    bpl Found
    addq.b #1,[DriveRecord::DISK,a1,d1.w]
    move.w #ERROR_WRONG_DENSITY,d0
    bra.w TransferDisk::EndCall

    ; <GoToTrack0> makes the chip an ISM. If there is no address in MFM either, the disk isn't formatted.
    TryMfm:
    st [DriveRecord::MFM,a1,d1.w]
    bsr.w GoToTrack0
    bne Unknown
    tst.b [DriveRecord::HIGH_DENSITY,a1,d1.w]
    bmi Found
    bsr LookForAddress
    subi.b #MFM_FORMAT,d3
    or.w d3,d0
    beq Found
    Unknown:
    move.b [DriveRecord::HIGH_DENSITY,a1,d1.w],[DriveRecord::MFM,a1,d1.w]
    Found:
    bra.w TransferDisk::CheckWrite

    ;; Looks for a sector's address on the disk's lower side, up to 6 times.
    ;; Out: d0 = the result of <ReadAddress>, a word, d3 = the address's format, a1 = <DiskVariables>, d1 = the drive's
    ;;   record in them, a word
    LookForAddress:
    moveq #FORMAT_TRIES,d1
    LookAgain:
    move.w d1,-[a7]
    move sr,-[a7]
    clr.w [DiskVariable::TRACK,a1]
    bsr.w Far::ReadAddress
    bsr.w FinishPolling
    move [a7]+,sr
    move.w [a7]+,d1
    tst.w d0
    dbpl d1,LookAgain
    bra.w PointToDrive::Record
.endproc

;; Sets a drive's lines by the ISM, for a register or a command: the rest of <SetDriveLine>.
;; In: d0 = one of <DriveLine> or <DriveCommand>, a word, a0 = the IWM, a2 = the VIA
;; Keeps: d0-d7, a0-a7
.proc SetIsmDriveLine
    move.b #IsmPhase::DIRECTIONS | IsmPhase::CA1 | IsmPhase::CA0,[Ism::WRITE_PHASE,a0]
    btst #1,d0
    beq SelOff
    bset #PortA::HEAD_SELECT_BIT,[Via::BUFFER_A,a2]
    bra SetLines
    SelOff:
    bclr #PortA::HEAD_SELECT_BIT,[Via::BUFFER_A,a2]
    SetLines:
    move.b [PhasesByLine,pc,d0.w],[Ism::WRITE_PHASE,a0]
    rts
.endproc

;; What <Ism::WRITE_PHASE> gets for each <DriveLine>.
PhasesByLine:
    .byte $F0, $F4, $F0, $F4, $F1, $F5, $F1, $F5, $F2, $F6, $F2, $F6, $F3, $F7, $F3, $F7
    .byte "SWC!" ; one of the ROM's makers

;; Reads the register that the lines are set for by the ISM: the rest of <ReadDriveLine::Again>.
;; In: a0 = the IWM
;; Out: d0 = its value in all bits, a byte, negative = set for 1
;; Keeps: d1-d7, a0-a7
.proc ReadIsmDriveLine
    btst #IsmHandshake::SENSE_BIT,[Ism::HANDSHAKE,a0]
    sne d0
    tst.b d0
    rts
.endproc

;; Has a drive do what the lines are set for by the ISM, with a pulse on LSTRB: the rest of <CommandDrive::Again>.
;; In: a0 = the IWM
;; Keeps: d0-d7, a0-a7
.proc PulseIsmDriveLine
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    move.l d0,-[a7]
    moveq #(IsmPhase::DIRECTIONS | IsmPhase::STROBE) - $100,d0
    or.b [Ism::READ_PHASE,a0],d0
    move.b d0,[Ism::WRITE_PHASE,a0]
    nop
    subq.b #IsmPhase::STROBE,d0
    move.b d0,[Ism::WRITE_PHASE,a0]
    move.l [a7]+,d0
    move [a7]+,sr
    rts
.endproc

;; Selects the drive by the ISM: the rest of <ChooseDrive>.
;; In: a0 = the IWM, a1 = <DiskVariables>, a2 = the VIA, d1 = the drive's record in A1's variables, a word
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc ChooseIsmDrive
    cmpi.w #DiskVariable::SECOND_DRIVE,d1
    bgt External
    .if CLASSIC_ROM
    bsr.w ClassicFar::ChooseInternal
    .repeat 8
    nop
    .endrepeat
    .else
    cmpi.w #DiskVariable::FIRST_DRIVE,d1
    bne Upper
    bset #SePortA::DRIVE_SELECT_BIT,[Via::BUFFER_A,a2]
    bra Inside
    Upper:
    bclr #SePortA::DRIVE_SELECT_BIT,[Via::BUFFER_A,a2]
    .endif
    Inside:
    move.b #IsmMode::DRIVE_2,[Ism::CLEAR_MODE,a0]
    move.b #IsmMode::MOTOR_ON | IsmMode::DRIVE_1,[Ism::SET_MODE,a0]
    rts

    ; The lines for <DriveLine::NO_DRIVE>.
    External:
    move.b #IsmPhase::DIRECTIONS | IsmPhase::ALL_LINES,[Ism::WRITE_PHASE,a0]
    bclr #PortA::HEAD_SELECT_BIT,[Via::BUFFER_A,a2]
    tst.b [DiskVariable::SINGLE_HARD_DISK,a1]
    beq Several
    move.b #IsmMode::DRIVE_1,[Ism::CLEAR_MODE,a0]
    move.b #IsmMode::MOTOR_ON | IsmMode::DRIVE_2,[Ism::SET_MODE,a0]
    rts
    Several:
    cmpi.w #DiskVariable::THIRD_DRIVE,d1
    bne HardDisk
    move.b #IsmMode::DRIVE_1,[Ism::CLEAR_MODE,a0]
    move.b #IsmMode::MOTOR_ON | IsmMode::DRIVE_2,[Ism::SET_MODE,a0]

    ; The disk drive is after the last hard disk.
    moveq #LAST_DRIVE_NUMBER - LAST_DISK_DRIVE,d0
    PassOn:
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    bra CheckNext
    ToNext:
    move.b #IsmPhase::DIRECTIONS | IsmPhase::STROBE | IsmPhase::ALL_LINES,[Ism::WRITE_PHASE,a0]
    move.l [a7],[a7] ; Only takes time, as do the ones below.
    move.b #IsmPhase::DIRECTIONS | IsmPhase::ALL_LINES,[Ism::WRITE_PHASE,a0]
    move.l [a7],[a7]
    move.b #IsmPhase::DIRECTIONS | IsmPhase::CA2 | IsmPhase::CA0,[Ism::WRITE_PHASE,a0]
    move.l [a7],[a7]
    move.b #IsmPhase::DIRECTIONS | IsmPhase::ALL_LINES,[Ism::WRITE_PHASE,a0]
    move.l [a7],[a7]
    CheckNext:
    btst #IsmHandshake::SENSE_BIT,[Ism::HANDSHAKE,a0]
    dbeq d0,ToNext
    move [a7]+,sr
    rts

    ; The drives go off and on, so that the first device answers again.
    HardDisk:
    move.b #IsmMode::DRIVE_2,[Ism::SET_MODE,a0]
    move.b #IsmMode::MOTOR_ON,[Ism::CLEAR_MODE,a0]
    move.w [DiskVariable::DRIVE,a1],d0
    move.l [a7],[a7]
    move.b #IsmMode::MOTOR_ON,[Ism::SET_MODE,a0]
    subq.w #FIRST_HARD_DISK,d0
    bra PassOn
.endproc

;; Goes on with <TransferDisk> for a disk in MFM: finds the track, the side and the sector of a block. Every track has
;; the same number of sectors, and they count from 1.
;; In: d0 = the block, a long, a1 = <DiskVariables>, d1 = the drive's record in them, a word
;; Out: d0 = the sector less 1, d2 = -1, d3 = how many sectors a side has, and 1, d5 = the track, d6 = other than 0 for
;;   the upper side, a byte, as <TransferDisk::SideFound> takes them: words
.proc FindMfmSector
    moveq #TRACKS * 2 * MFM_SECTORS / 16,d2
    lsl.w #4,d2
    moveq #MFM_SECTORS,d3
    tst.b [DriveRecord::HIGH_DENSITY,a1,d1.w]
    bpl CheckBlock
    add.w d2,d2
    moveq #HIGH_DENSITY_SECTORS,d3
    CheckBlock:
    cmp.l d2,d0
    bge.w TransferDisk::BadParameters
    divu d3,d0
    lsr.w #1,d0
    scs d6
    move.w d0,d5
    swap d0
    moveq #-1,d2
    addq.w #1,d3
    bra.w TransferDisk::SideFound
.endproc
