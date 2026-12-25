; retrocore: style=strict
;; Macintosh SCSI disk driver: getting into the system ($03D4-$0691)
;;
;; The Start Manager loads the driver into the system's heap and calls its first byte, or, when the SCSI Manager 4.3 is
;; there, the one 8 bytes on. The driver makes itself a unit in the table of drivers, opens the disk (<OpenDisk>), which
;; gives the system its partitions as drives, and tells the SCSI Manager 4.3 which driver the disk has.

;; Starts the driver for a disk by its SCSI ID.
;; In: d5 = the SCSI ID
.proc StartByNumber
    bclr #IDENTITY_BIT,d5
    bra StartDriver
.endproc

;; Starts the driver for a disk of the SCSI Manager 4.3.
;; In: d5 = the disk, a <DeviceIdentity>, with <MOUNTS_LATER_BIT> if the system isn't to hear of its volumes yet
.proc StartByIdentity
    bset #IDENTITY_BIT,d5
.endproc
; Falls into <StartDriver>.

;; Puts the driver in the unit table and opens the disk.
;; In: d5 = the disk: its SCSI ID, or a <DeviceIdentity> with <IDENTITY_BIT>, and either perhaps with
;;   <MOUNTS_LATER_BIT>, d3 = what the <DriverIdentity> of a driver from before has to be
;; Out: d0 = 0 or <ERROR_OPEN>, d1, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
.proc StartDriver
    movem.l d2-d7/a2-a6,-[a7]
    jsr [CorrectFileManager,pc]

    ; The block that the driver was loaded into is a whole number of the disk's blocks: gives the rest back.
    lea [DriverStart,pc],a0
    move.l [DriverBytes,pc],d0
    Trap SetPtrSize

    ; Looks for a driver of this kind in the table, from its end down to unit 31. If one has the long that is in D3 as
    ; its <DriverIdentity>, this one goes.
    moveq #0,d0
    moveq #0,d1
    move.w [UnitCount].w,d0
    subi.l #FIRST_SCSI_UNIT,d0
    movea.l [UTableBase].w,a1
    move.w [UnitCount].w,d1
    lsl.l #2,d1
    adda.w d1,a1

    LookAtUnit:
    move.l -[a1],d2
    beq NextUnit
    movea.l d2,a2
    movea.l [a2],a0
    movea.l [a0],a2
    cmpi.l #DRIVER_MARK,[DriverMark - DriverHeader,a2]
    bne NextUnit
    cmp.l [DriverIdentity - DriverHeader,a2],d3
    bne NextUnit
    lea [DriverStart,pc],a0
    jmp [TakeOver - DriverHeader,a2]

    NextUnit:
    dbra d0,LookAtUnit

    ; Without the SCSI Manager 4.3 this is the computer's start, and the system's heap is small: makes it larger. A
    ; program that starts the driver can set the top bit to go without.
    tst.l d5
    bmi Install
    btst #IDENTITY_BIT,d5
    bne Install
    movea.l [SysZone].w,a0
    movea.l [a0],a0
    lea [MORE_HEAP,a0],a0
    move.l [TheZone].w,-[a7]
    Trap SetAppBase
    move.l [a7]+,[TheZone].w

    ;; Goes on once it is settled which copy of the driver stays.
    Install:
    ; The unit is the one of the SCSI ID, or the one that <ChooseUnit> found, by its reference number.
    movem.l d1-d2/a0-a2,-[a7]
    move.l d5,-[a7]
    jsr [ChooseUnit,pc]
    addq.l #4,a7
    movem.l [a7]+,d1-d2/a0-a2
    tst.w d0
    beq ByNumber
    move.w d0,d4
    not.w d4 ; the reference number is the unit's number, inverted
    bra PutInTable

    ByNumber:
    moveq #FIRST_SCSI_UNIT,d0
    add.w d5,d0
    move.w d0,d4
    not.w d0

    PutInTable:
    Trap DrvrInstall
    asl.w #2,d4 ; a handle for each unit
    movea.l [UTableBase].w,a1
    movea.l [0,a1,d4.w],a0
    movea.l [a0],a6
    Trap HLock

    ; Fills in the <DeviceEntry>.
    lea [DriverHeader,pc],a0
    move.l a0,[a6]
    move.w [a0]+,[DeviceEntry::FLAGS,a6]
    move.l [a0]+,[DeviceEntry::DELAY,a6] ; the delay and the events
    move.w [a0]+,[DeviceEntry::MENU,a6]
    bset #OPENED_BIT,[DeviceEntry::STATE,a6]
    bclr #IS_HANDLE_BIT,[DeviceEntry::STATE,a6]

    ; Opens the disk. The system hears of its volumes now, unless <MOUNTS_LATER_BIT> is set.
    moveq #1,d0
    btst #MOUNTS_LATER_BIT,d5
    beq Open
    moveq #0,d0

    Open:
    move.l d5,-[a7]
    move.l d0,-[a7]
    move.l a6,-[a7]
    jsr [OpenDisk,pc]
    adda.w #OPEN_PARAMETERS,a7
    tst.w d0
    beq Return
    moveq #ERROR_OPEN,d0

    Return:
    movem.l [a7]+,d2-d7/a2-a6
    rts
.endproc

;; The stack of <ChooseUnit>, from A6.
.enum ChooseUnitFrame
    ;; Where D7 is kept.
    SAVED = -4
    ;; The disk.
    DISK = 8
.endenum

;; Chooses the unit for a disk of the SCSI Manager 4.3.
;; In: 4(a7) = the disk, as <StartDriver> has it in D5
;; Out: d0 = the driver's reference number, or 0 for the one that goes with the SCSI ID, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc ChooseUnit
    link a6,#0
    move.l d7,-[a7]
    move.l #1 << IDENTITY_BIT,d0
    and.l [ChooseUnitFrame::DISK,a6],d0
    bne ByIdentity
    moveq #0,d0
    bra Return

    ByIdentity:
    clr.b [ChooseUnitFrame::DISK,a6]
    move.l [ChooseUnitFrame::DISK,a6],-[a7]
    jsr [FindUnit,pc]
    move.w d0,d7
    ext.l d7
    move.l d7,d0
    addq.w #4,a7

    Return:
    move.l [ChooseUnitFrame::SAVED,a6],d7
    unlk a6
    rts
.endproc

;; The stack of <NoteDriver>, from A6.
.enum NoteDriverFrame
    ;; The request that notes the driver.
    NOTE = -218
    ;; The request about the bus.
    BUS = -174
    ;; The disk's number and unit, as <DeviceEntry::SLOT_DEVICE> has them: a byte.
    PLACE = -2
    ;; The disk.
    DISK = 8
    ;; The driver's reference number.
    REFERENCE = 14
.endenum

;; Tells the SCSI Manager 4.3 which driver the disk has, and the system where the disk is, for a computer that keeps
;; that to start from it.
;; In: 4(a7) = the disk, a <DeviceIdentity>, 8(a7) = the driver's reference number, a word in a long
;; Out: d0, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc NoteDriver
    link a6,#NoteDriverFrame::NOTE
    pea [BusBlock::SIZE].w
    pea [NoteDriverFrame::BUS,a6]
    jsr [ClearBytes,pc]
    move.l [NoteDriverFrame::DISK,a6],[NoteDriverFrame::BUS + ActionBlock::DEVICE,a6]
    moveq #0,d0
    move.l d0,[NoteDriverFrame::BUS + ActionBlock::FLAGS,a6]
    move.b #ScsiFunction::GET_BUS,[NoteDriverFrame::BUS + ActionBlock::FUNCTION,a6]
    move.l d0,[NoteDriverFrame::BUS + ActionBlock::COMPLETION,a6]
    move.w #BusBlock::SIZE,[NoteDriverFrame::BUS + ActionBlock::LENGTH,a6]
    lea [NoteDriverFrame::BUS,a6],a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction
    movea.l [Global::DEVICE_ENTRY,a5],a0
    move.b [NoteDriverFrame::BUS + BusBlock::SLOT,a6],[DeviceEntry::SLOT,a0]
    movea.l [Global::DEVICE_ENTRY,a5],a0
    move.b [NoteDriverFrame::BUS + BusBlock::SLOT_RESOURCE + 1,a6],[DeviceEntry::SLOT_RESOURCE,a0]
    moveq #0,d0
    move.b [NoteDriverFrame::DISK + DeviceIdentity::NUMBER,a6],d0
    andi.b #LOW_BITS,[NoteDriverFrame::PLACE,a6] ; the number is in the bits above these
    lsl.b #3,d0
    or.b d0,[NoteDriverFrame::PLACE,a6]
    moveq #0,d0
    move.b [NoteDriverFrame::DISK + DeviceIdentity::UNIT,a6],d0
    andi.b #~LOW_BITS & $FF,[NoteDriverFrame::PLACE,a6]
    andi.b #LOW_BITS,d0
    or.b d0,[NoteDriverFrame::PLACE,a6]
    movea.l [Global::DEVICE_ENTRY,a5],a0
    move.b [NoteDriverFrame::PLACE,a6],[DeviceEntry::SLOT_DEVICE,a0]
    moveq #DriverBlock::SIZE,d0
    move.l d0,-[a7]
    pea [NoteDriverFrame::NOTE,a6]
    jsr [ClearBytes,pc]
    move.l [NoteDriverFrame::DISK,a6],[NoteDriverFrame::NOTE + ActionBlock::DEVICE,a6]
    move.w [NoteDriverFrame::REFERENCE,a6],[NoteDriverFrame::NOTE + DriverBlock::DRIVER,a6]
    move.b #ScsiFunction::NOTE_DRIVER,[NoteDriverFrame::NOTE + ActionBlock::FUNCTION,a6]
    moveq #0,d0
    move.l d0,[NoteDriverFrame::NOTE + ActionBlock::COMPLETION,a6]
    move.w #DriverBlock::SIZE,[NoteDriverFrame::NOTE + ActionBlock::LENGTH,a6]
    lea [NoteDriverFrame::NOTE,a6],a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction
    unlk a6
    rts
.endproc

;; The stack of <ForgetDriver>, from A6.
.enum ForgetDriverFrame
    ;; The request.
    FORGET = -44
    ;; The disk.
    DISK = 8
.endenum

;; Tells the SCSI Manager 4.3 that the disk has no driver any more.
;; In: 4(a7) = the disk, a <DeviceIdentity>
;; Out: d0, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc ForgetDriver
    link a6,#ForgetDriverFrame::FORGET
    tst.b [Global::USES_NEW_MANAGER,a5]
    beq Return
    moveq #DriverBlock::SIZE,d0
    move.l d0,-[a7]
    pea [ForgetDriverFrame::FORGET,a6]
    jsr [ClearBytes,pc]
    move.l [ForgetDriverFrame::DISK,a6],[ForgetDriverFrame::FORGET + ActionBlock::DEVICE,a6]
    move.b #ScsiFunction::FORGET_DRIVER,[ForgetDriverFrame::FORGET + ActionBlock::FUNCTION,a6]
    moveq #0,d0
    move.l d0,[ForgetDriverFrame::FORGET + ActionBlock::COMPLETION,a6]
    move.w #DriverBlock::SIZE,[ForgetDriverFrame::FORGET + ActionBlock::LENGTH,a6]
    lea [ForgetDriverFrame::FORGET,a6],a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction
    addq.w #8,a7

    Return:
    unlk a6
    rts
.endproc

;; The stack of <FindUnit>, from A6.
.enum FindUnitFrame
    ;; Where the registers are kept.
    SAVED = -48
    ;; The request that asks for the disk with the SCSI ID.
    FIND = -40
    ;; The disk.
    DISK = 8
.endenum

;; Finds the unit for a disk: the one that goes with its SCSI ID, if the original SCSI Manager has the disk under that,
;; or else the first free one from <FIRST_FREE_UNIT> on.
;; In: 4(a7) = the disk, a <DeviceIdentity>
;; Out: d0 = the driver's reference number, or 0 if there is no SCSI Manager 4.3 or no unit is free, d1-d2, a0-a1 =
;;   changed
;; Keeps: d3-d7, a2-a7
.proc FindUnit
    link a6,#FindUnitFrame::FIND
    movem.l d6-d7,-[a7]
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
    bne AskForNumber

    ; Without the SCSI Manager 4.3 there is only the unit that goes with the SCSI ID.
    moveq #0,d0
    bra Return

    AskForNumber:
    moveq #OldNumberBlock::SIZE,d0
    move.l d0,-[a7]
    pea [FindUnitFrame::FIND,a6]
    jsr [ClearBytes,pc]
    moveq #0,d0
    move.b [FindUnitFrame::DISK + DeviceIdentity::NUMBER,a6],d0
    move.w d0,[FindUnitFrame::FIND + OldNumberBlock::NUMBER,a6]
    move.b #ScsiFunction::FIND_BY_NUMBER,[FindUnitFrame::FIND + ActionBlock::FUNCTION,a6]
    moveq #0,d0
    move.l d0,[FindUnitFrame::FIND + ActionBlock::COMPLETION,a6]
    move.w #OldNumberBlock::SIZE,[FindUnitFrame::FIND + ActionBlock::LENGTH,a6]
    lea [FindUnitFrame::FIND,a6],a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction
    tst.b [FindUnitFrame::FIND + OldNumberBlock::EXISTS,a6]
    addq.w #8,a7
    beq LookForFree

    ; The disk is on the bus that the original SCSI Manager has first, or it is another one with the same number.
    move.b [FindUnitFrame::DISK + DeviceIdentity::BUS,a6],d0
    cmp.b [FindUnitFrame::FIND + ActionBlock::DEVICE + DeviceIdentity::BUS,a6],d0
    bne LookForFree
    moveq #0,d0
    move.b [FindUnitFrame::DISK + DeviceIdentity::NUMBER,a6],d0
    add.w #FIRST_SCSI_UNIT,d0
    not.w d0
    ext.l d0
    bra Return

    LookForFree:
    moveq #FIRST_FREE_UNIT,d7
    bra Compare

    NextUnit:
    move.l d7,d6
    not.l d6
    subq.l #4,a7
    move.w d6,-[a7]
    jsr [GetUnitEntry,pc]
    tst.l [a7]+
    bne IsTaken
    ext.l d6
    move.l d6,d0
    bra Return

    IsTaken:
    move.l d7,d0
    addq.l #1,d7

    Compare:
    moveq #0,d0
    move.w [UnitCount].w,d0
    cmp.l d7,d0
    bhi NextUnit
    moveq #0,d0

    Return:
    movem.l [FindUnitFrame::SAVED,a6],d6-d7
    unlk a6
    rts
.endproc
