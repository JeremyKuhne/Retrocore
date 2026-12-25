; retrocore: style=strict
;; Macintosh SCSI disk driver: control and status calls ($13E4-$1935)

;; The stack of <ControlDisk>, from A6.
.enum ControlFrame
    ;; Where the registers are kept.
    SAVED = -232
    ;; The text that tells where the disk is.
    PLACE = -216
    ;; The request about the bus.
    BUS = -212
    ;; The request that asks for the disk with the SCSI ID.
    FIND = -40
    ;; The <DeviceEntry>.
    DEVICE = 8
    ;; The <IoParam>.
    REQUEST = 12
.endenum

;; Does what a control call asks for.
;;
;; <ControlCode::TIME> comes once, when the system runs: the driver asks for it with its flags. The SCSI Manager 4.3 may
;; have been loaded since the driver started, and then the driver changes to it. The volumes are mounted now, in case
;; the system didn't take the events at the start.
;; In: 4(a7) = the <DeviceEntry>, 8(a7) = the <IoParam>
;; Out: d0 = 0 or an error, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc ControlDisk
    link a6,#ControlFrame::PLACE
    movem.l d6-d7/a3-a4,-[a7]
    clr.w d6
    movea.l [ControlFrame::REQUEST,a6],a0
    moveq #ControlCode::TIME,d0
    cmp.w [IoParam::CODE,a0],d0
    bne.w FindDrive

    ; The driver's first time. Is there a SCSI Manager 4.3 now that has the disk?
    tst.b [Global::USES_NEW_MANAGER,a5]
    bne.w ManagerKnown
    subq.l #4,a7
    move.w #Traps::SCSIAction & TRAP_NUMBER_BITS,-[a7]
    moveq #0,d0
    move.b d0,-[a7]
    jsr [FindTrap,pc]
    subq.l #4,a7
    move.w #UNIMPLEMENTED_TRAP & TRAP_NUMBER_BITS,-[a7]
    moveq #1,d0
    move.b d0,-[a7]
    jsr [FindTrap,pc]
    move.l [a7]+,d0
    cmp.l [a7]+,d0
    beq.w ManagerKnown
    moveq #OldNumberBlock::SIZE,d0
    move.l d0,-[a7]
    pea [ControlFrame::FIND,a6]
    jsr [ClearBytes,pc]
    move.w [Global::NUMBER + 2,a5],[ControlFrame::FIND + OldNumberBlock::NUMBER,a6]
    move.b #ScsiFunction::FIND_BY_NUMBER,[ControlFrame::FIND + ActionBlock::FUNCTION,a6]
    moveq #0,d0
    move.l d0,[ControlFrame::FIND + ActionBlock::COMPLETION,a6]
    move.w #OldNumberBlock::SIZE,[ControlFrame::FIND + ActionBlock::LENGTH,a6]
    lea [ControlFrame::FIND,a6],a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction
    tst.b [ControlFrame::FIND + OldNumberBlock::EXISTS,a6]
    addq.w #8,a7
    beq.w ManagerKnown
    pea [BusBlock::SIZE].w
    pea [ControlFrame::BUS,a6]
    jsr [ClearBytes,pc]
    move.l [ControlFrame::FIND + ActionBlock::DEVICE,a6],[Global::DEVICE,a5]
    move.l [Global::DEVICE,a5],[ControlFrame::BUS + ActionBlock::DEVICE,a6]
    moveq #0,d0
    move.l d0,[ControlFrame::BUS + ActionBlock::FLAGS,a6]
    move.b #ScsiFunction::GET_BUS,[ControlFrame::BUS + ActionBlock::FUNCTION,a6]
    move.l d0,[ControlFrame::BUS + ActionBlock::COMPLETION,a6]
    move.w #BusBlock::SIZE,[ControlFrame::BUS + ActionBlock::LENGTH,a6]
    lea [ControlFrame::BUS,a6],a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction
    tst.w [ControlFrame::BUS + ActionBlock::RESULT,a6]
    addq.w #8,a7
    bne ManagerKnown
    moveq #0,d0
    move.b [ControlFrame::BUS + BusBlock::VERSION,a6],d0
    cmpi.w #SCSI_MANAGER_VERSION,d0
    bne ManagerKnown
    moveq #0,d0
    move.w [ControlFrame::BUS + BusBlock::TRANSFER_BLOCK_BYTES,a6],d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,[Global::BLOCK,a5]
    move.l a0,d0
    beq ManagerKnown
    move.b #1,[Global::USES_NEW_MANAGER,a5]
    move.l [Global::NUMBER,a5],d0
    moveq #FIRST_SCSI_UNIT,d1
    add.l d1,d0
    not.l d0
    move.l d0,-[a7]
    move.l [Global::DEVICE,a5],-[a7]
    jsr [NoteDriver,pc]
    moveq #0,d0
    move.w [ControlFrame::BUS + BusBlock::TRANSFER_BLOCK_BYTES,a6],d0
    move.l d0,-[a7]
    jsr [ClearTransferBlock,pc]
    lea [12,a7],a7

    ManagerKnown:
    tst.b [Global::USES_NEW_MANAGER,a5]
    beq MountVolumes
    jsr [ChooseFlags,pc]

    MountVolumes:
    ; Has the volumes with <DriveRecord::MOUNTS> mounted.
    clr.w d7

    NextVolume:
    move.l d7,d0
    asl.w #DRIVE_SHIFT,d0
    lea [Global::DRIVES,a5],a0
    lea [0,a0,d0.w],a4
    moveq #0,d0
    move.w [DriveRecord::NUMBER,a4],d0
    cmpi.l #NO_DRIVE,d0
    beq IsMounted
    tst.w [DriveRecord::MOUNTS,a4]
    beq IsMounted
    movea.w #EVENT_DISK_INSERTED,a0
    moveq #0,d0
    move.w [DriveRecord::NUMBER,a4],d0
    tst.l d0
    Trap PostEvent

    IsMounted:
    move.w d7,d0
    addq.w #1,d7
    cmpi.w #DRIVES,d7
    blt NextVolume

    ; On the Macintosh Plus the driver transfers blindly after all when the system has put another SCSI Manager in the
    ; place of the ROM's.
    moveq #0,d0
    move.b [Global::MAY_BE_BLIND,a5],d0
    tst.l d0
    bne StopTime
    move.l #ADDRESS_BITS,d0
    and.l [ScsiDispatchVector].w,d0
    cmp.l [ROMBase].w,d0
    bcc StopTime
    move.b #1,[Global::MAY_BE_BLIND,a5]
    move.b #1,[Global::REMAKES_INSTRUCTIONS,a5]

    StopTime:
    movea.l [ControlFrame::DEVICE,a6],a0
    andi.w #TIMELESS_FLAGS,[DeviceEntry::FLAGS,a0]
    bra.w Return

    FindDrive:
    ; The other calls are for one of the drives.
    clr.w d7

    NextDrive:
    move.l d7,d0
    asl.w #DRIVE_SHIFT,d0
    lea [Global::DRIVES,a5],a0
    lea [0,a0,d0.w],a4
    moveq #0,d0
    move.w [DriveRecord::NUMBER,a4],d0
    tst.l d0
    movea.l [ControlFrame::REQUEST,a6],a0
    move.w [IoParam::DRIVE,a0],d1
    ext.l d1
    cmp.l d0,d1
    beq CheckFound
    move.w d7,d0
    addq.w #1,d7
    cmpi.w #DRIVES,d7
    blt NextDrive

    CheckFound:
    cmpi.w #DRIVES,d7
    bne ChooseCall
    moveq #ERROR_NO_DRIVE,d6
    bra.w Return

    ChooseCall:
    movea.l [ControlFrame::REQUEST,a6],a0
    move.w [IoParam::CODE,a0],d0
    subq.w #ControlCode::CHECK,d0
    beq.w Return
    subq.w #ControlCode::FORMAT - ControlCode::CHECK,d0
    beq.w Return
    subq.w #ControlCode::EJECT - ControlCode::FORMAT,d0
    beq.w Eject
    subi.w #ControlCode::USE_WHOLE_DISK - ControlCode::EJECT,d0
    beq UseDisk
    subq.w #ControlCode::GET_ICON - ControlCode::USE_WHOLE_DISK,d0
    beq GetIcon
    bra.w Refuse

    UseDisk:
    movea.l [ControlFrame::REQUEST,a6],a0
    moveq #0,d0
    move.w [IoParam::PARAMETERS,a0],d0
    moveq #1,d1
    cmp.l d0,d1
    bne UsePartition
    moveq #0,d0
    move.l d0,[DriveRecord::START,a4]
    bra.w Return

    UsePartition:
    move.l [DriveRecord::FIRST_BLOCK,a4],[DriveRecord::START,a4]
    bra.w Return

    GetIcon:
    ; The icon for the file system, and after it a text such as "Bus 0, SCSI ID 5 (v7.3.5, async)".
    cmpi.w #PRODOS_FILE_SYSTEM,[DriveRecord::QUEUE + Drive::FILE_SYSTEM,a4]
    bne OtherIcon
    jsr [GetProDosIcon,pc]
    movea.l d0,a3
    bra GiveIcon

    OtherIcon:
    jsr [GetDiskIcon,pc]
    movea.l d0,a3

    GiveIcon:
    movea.l [ControlFrame::REQUEST,a6],a0
    move.l a3,[IoParam::PARAMETERS,a0]
    move.l a3,d0
    add.l #ICON_BYTES,d0
    move.l d0,[ControlFrame::PLACE,a6]
    movea.l d0,a0
    clr.b [a0]
    tst.b [Global::USES_NEW_MANAGER,a5]
    beq.w OldNumber
    pea [BusBlock::SIZE].w
    pea [ControlFrame::BUS,a6]
    jsr [ClearBytes,pc]
    move.l [Global::DEVICE,a5],[ControlFrame::BUS + ActionBlock::DEVICE,a6]
    moveq #0,d0
    move.l d0,[ControlFrame::BUS + ActionBlock::FLAGS,a6]
    move.b #ScsiFunction::GET_BUS,[ControlFrame::BUS + ActionBlock::FUNCTION,a6]
    move.l d0,[ControlFrame::BUS + ActionBlock::COMPLETION,a6]
    move.w #BusBlock::SIZE,[ControlFrame::BUS + ActionBlock::LENGTH,a6]
    lea [ControlFrame::BUS,a6],a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction

    ; The bus's number, if the computer has more than one. The digits go into the text.
    moveq #0,d0
    move.b [ControlFrame::BUS + BusBlock::HIGHEST_BUS,a6],d0
    tst.l d0
    addq.w #8,a7
    beq AddNumber
    moveq #0,d0
    move.b [Global::DEVICE + DeviceIdentity::BUS,a5],d0
    cmpi.b #10,d0
    bcs OneDigitBus
    lea [LongBusText,pc],a3
    moveq #0,d0
    move.b [Global::DEVICE + DeviceIdentity::BUS,a5],d0
    ext.l d0
    divs #10,d0
    ext.l d0
    moveq #'0',d1
    add.l d1,d0
    move.b d0,[BusDigit::TENS,a3]
    moveq #0,d0
    move.b [Global::DEVICE + DeviceIdentity::BUS,a5],d0
    ext.l d0
    divs #10,d0
    swap d0
    ext.w d0
    add.w #'0',d0
    move.b d0,[BusDigit::ONES,a3]
    bra AddBus

    OneDigitBus:
    lea [ShortBusText,pc],a3
    move.b [Global::DEVICE + DeviceIdentity::BUS,a5],d0
    moveq #'0',d1
    add.b d1,d0
    move.b d0,[BusDigit::ONLY,a3]

    AddBus:
    move.l a3,-[a7]
    move.l [ControlFrame::PLACE,a6],-[a7]
    jsr [AppendText,pc]
    addq.w #8,a7

    AddNumber:
    ; The SCSI ID.
    lea [LongNumberText,pc],a3
    moveq #0,d0
    move.b [Global::DEVICE + DeviceIdentity::NUMBER,a5],d0
    cmpi.b #10,d0
    bcs OneDigitNumber
    moveq #0,d0
    move.b [Global::DEVICE + DeviceIdentity::NUMBER,a5],d0
    ext.l d0
    divs #10,d0
    ext.l d0
    moveq #'0',d1
    add.l d1,d0
    move.b d0,[NUMBER_DIGITS,a3]
    moveq #0,d0
    move.b [Global::DEVICE + DeviceIdentity::NUMBER,a5],d0
    ext.l d0
    divs #10,d0
    swap d0
    ext.w d0
    add.w #'0',d0
    move.b d0,[NUMBER_DIGITS + 1,a3]
    bra AddText

    OneDigitNumber:
    move.b [Global::DEVICE + DeviceIdentity::NUMBER,a5],d0
    moveq #'0',d1
    add.b d1,d0
    move.b d0,[NUMBER_DIGITS,a3]
    clr.b [NUMBER_DIGITS + 1,a3]

    AddText:
    move.l a3,-[a7]
    move.l [ControlFrame::PLACE,a6],-[a7]
    jsr [AppendText,pc]
    addq.w #8,a7
    bra AddVersion

    OldNumber:
    lea [NumberText,pc],a3
    move.b [Global::NUMBER + 3,a5],d0
    moveq #'0',d1
    add.b d1,d0
    move.b d0,[NUMBER_DIGITS,a3]
    move.l a3,-[a7]
    move.l [ControlFrame::PLACE,a6],-[a7]
    jsr [AppendText,pc]
    addq.w #8,a7

    AddVersion:
    ; The driver's version, and if it works while programs run on.
    pea [VersionStartText,pc]
    move.l [ControlFrame::PLACE,a6],-[a7]
    jsr [AppendText,pc]
    pea [VersionText,pc]
    move.l [ControlFrame::PLACE,a6],-[a7]
    jsr [AppendText,pc]
    tst.b [Global::USES_NEW_MANAGER,a5]
    lea [16,a7],a7
    beq AddEnd
    pea [GoesOnText,pc]
    move.l [ControlFrame::PLACE,a6],-[a7]
    jsr [AppendText,pc]
    addq.w #8,a7

    AddEnd:
    pea [VersionEndText,pc]
    move.l [ControlFrame::PLACE,a6],-[a7]
    jsr [AppendText,pc]
    move.l [ControlFrame::PLACE,a6],-[a7]
    jsr [ToPascalText,pc]
    lea [12,a7],a7
    bra Return

    Eject:
    ; There is no way to take the disk out: tells the system that it is there. Goes on to say that the call is one that
    ; the driver doesn't take.
    movea.w #EVENT_DISK_INSERTED,a0
    moveq #0,d0
    move.w [DriveRecord::NUMBER,a4],d0
    tst.l d0
    Trap PostEvent

    Refuse:
    moveq #ERROR_CONTROL,d6

    Return:
    ext.l d6
    move.l d6,d0
    movem.l [ControlFrame::SAVED,a6],d6-d7/a3-a4
    unlk a6
    rts
.endproc

;; The texts that <ControlDisk> puts together, each with a 0 at its end. It puts digits in the place of the question
;; marks.
VersionEndText:
    .byte ")", 0
GoesOnText:
    .byte ", async", 0
VersionText:
    .byte "7.3.5", 0
VersionStartText:
    .byte " (v", 0
NumberText:
    .byte "SCSI ID ?", 0
LongNumberText:
    .byte "SCSI ID ??", 0
    .byte 0
ShortBusText:
    .byte "Bus ?, ", 0
LongBusText:
    .byte "Bus ??, ", 0
    .byte 0

;; The stack of <ToDecimalDigits>, from A6.
.enum DigitsFrame
    ;; Where D7 is kept.
    SAVED = -4
    ;; The number: a byte.
    NUMBER = 11
.endenum

;; Makes a number's two decimal digits, four bits each.
;; In: 4(a7) = the number, 0 to 99, a byte in a long
;; Out: d0 = the digits, a byte, d1 = changed
;; Keeps: d2-d7, a0-a7
.proc ToDecimalDigits
    link a6,#0
    move.l d7,-[a7]
    move.b [DigitsFrame::NUMBER,a6],d7
    moveq #0,d0
    move.b d7,d0
    ext.l d0
    divs #10,d0
    ext.l d0
    lsl.l #4,d0
    moveq #0,d1
    move.b d7,d1
    ext.l d1
    divs #10,d1
    swap d1
    ext.w d1
    ext.l d1
    or.l d0,d1
    move.b d1,d0
    move.l [DigitsFrame::SAVED,a6],d7
    unlk a6
    rts
.endproc

;; The stack of <GetStatus>, from A6.
.enum StatusFrame
    ;; Where the registers are kept.
    SAVED = -24
    ;; What <StatusCode::GESTALT> gives: a long.
    ANSWER = -4
    ;; The <DeviceEntry>.
    DEVICE = 8
    ;; The <IoParam>.
    REQUEST = 12
.endenum

;; Does what a status call asks for.
;; In: 4(a7) = the <DeviceEntry>, 8(a7) = the <IoParam>
;; Out: d0 = 0 or an error, a word, d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc GetStatus
    link a6,#StatusFrame::ANSWER
    movem.l d3/d6-d7/a3-a4,-[a7]
    movea.l [StatusFrame::REQUEST,a6],a3
    clr.w d6
    clr.w d7
    moveq #DRIVES,d3

    NextDrive:
    move.l d7,d0
    asl.w #DRIVE_SHIFT,d0
    lea [Global::DRIVES,a5],a0
    lea [0,a0,d0.w],a4
    moveq #0,d0
    move.w [DriveRecord::NUMBER,a4],d0
    move.w [IoParam::DRIVE,a3],d1
    ext.l d1
    cmp.l d0,d1
    beq CheckFound
    move.w d7,d0
    addq.w #1,d7
    cmp.w d7,d3
    bgt NextDrive

    CheckFound:
    cmpi.w #DRIVES,d7
    bne ChooseCall
    moveq #ERROR_NO_DRIVE,d6
    bra.w Return

    ChooseCall:
    move.w [IoParam::CODE,a3],d0
    subq.w #StatusCode::DRIVE,d0
    beq GetDrive
    subi.w #StatusCode::GESTALT - StatusCode::DRIVE,d0
    beq AnswerGestalt
    bra.w Refuse

    GetDrive:
    moveq #DRIVE_STATUS_BYTES,d0
    move.l d0,-[a7]
    move.l a4,-[a7]
    pea [IoParam::PARAMETERS,a3]
    jsr [CopyBytes,pc]
    lea [12,a7],a7
    bra.w Return

    AnswerGestalt:
    move.l [GestaltAnswer::SELECTOR,a3],d0
    subi.l #SELECTOR_BOOT,d0
    beq GetBoot
    subi.l #SELECTOR_SYNC - SELECTOR_BOOT,d0
    beq GetSync
    subi.l #SELECTOR_VERSION - SELECTOR_SYNC,d0
    beq GetVersion
    bra.w Unknown

    GetSync:
    tst.b [Global::USES_NEW_MANAGER,a5]
    beq IsSync
    clr.b [StatusFrame::ANSWER,a6]
    bra.w GiveAnswer

    IsSync:
    move.b #1,[StatusFrame::ANSWER,a6]
    bra GiveAnswer

    GetBoot:
    ; Only the SCSI Manager 4.3 has a slot for the disk.
    tst.b [Global::USES_NEW_MANAGER,a5]
    beq NoPlace
    movea.l [StatusFrame::DEVICE,a6],a0
    move.b [DeviceEntry::SLOT_DEVICE,a0],[StatusFrame::ANSWER,a6]
    move.b d7,[StatusFrame::ANSWER + 1,a6]
    move.b [DeviceEntry::SLOT,a0],[StatusFrame::ANSWER + 2,a6]
    move.b [DeviceEntry::SLOT_RESOURCE,a0],[StatusFrame::ANSWER + 3,a6]
    bra GiveAnswer

    NoPlace:
    moveq #ERROR_STATUS,d6
    bra GiveAnswer

    GetVersion:
    ; The version as a 'vers' resource starts, with digits of four bits: 7, 3 and 5, for a finished program.
    moveq #7,d0
    move.l d0,-[a7]
    jsr [ToDecimalDigits,pc]
    move.b d0,[StatusFrame::ANSWER,a6]
    moveq #3,d0
    move.l d0,-[a7]
    jsr [ToDecimalDigits,pc]
    moveq #0,d1
    move.b d0,d1
    andi.b #$0F,[StatusFrame::ANSWER + 1,a6]
    lsl.b #4,d1
    or.b d1,[StatusFrame::ANSWER + 1,a6]
    moveq #5,d0
    move.l d0,-[a7]
    jsr [ToDecimalDigits,pc]
    moveq #0,d1
    move.b d0,d1
    andi.b #$F0,[StatusFrame::ANSWER + 1,a6]
    andi.b #$F,d1
    or.b d1,[StatusFrame::ANSWER + 1,a6]
    move.b #FINISHED_PROGRAM,[StatusFrame::ANSWER + 2,a6]
    moveq #0,d0
    move.l d0,-[a7]
    jsr [ToDecimalDigits,pc]
    move.b d0,[StatusFrame::ANSWER + 3,a6]
    lea [16,a7],a7
    bra GiveAnswer

    Unknown:
    moveq #ERROR_STATUS,d6

    GiveAnswer:
    move.l [StatusFrame::ANSWER,a6],[GestaltAnswer::ANSWER,a3]
    bra Return

    Refuse:
    moveq #ERROR_STATUS,d6

    Return:
    ext.l d6
    move.l d6,d0
    movem.l [StatusFrame::SAVED,a6],d3/d6-d7/a3-a4
    unlk a6
    rts
.endproc
