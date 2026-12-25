; retrocore: style=strict
;; Macintosh SCSI disk driver: opening the disk ($0692-$0E69)
;;
;; <OpenDisk> looks for the SCSI Manager 4.3, goes through the partitions' map, and gives the system a drive for each
;; partition with a file system: any number of them, up to <DRIVES>. The driver's own entry in the map tells it how to
;; transfer (<DriverSettings>).

;; The stack of <ClearTransferBlock>, from A6.
.enum ClearFrame
    ;; Where A4 is kept.
    SAVED = -4
    ;; How many bytes the <TransferBlock> has.
    BYTES = 10
.endenum

;; Fills in what stays the same in the <TransferBlock> for all requests.
;; In: 4(a7) = how many bytes it has, a word in a long
;; Out: d0-d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc ClearTransferBlock
    link a6,#0
    move.l a4,-[a7]
    lea [Global::REPORT,a5],a4
    movea.l [Global::BLOCK,a5],a0
    move.w [ClearFrame::BYTES,a6],[ActionBlock::LENGTH,a0]
    movea.l [Global::BLOCK,a5],a0
    move.l [Global::DEVICE,a5],[ActionBlock::DEVICE,a0]
    movea.l [Global::BLOCK,a5],a0
    move.b #ScsiFunction::TRANSFER,[ActionBlock::FUNCTION,a0]
    movea.l [Global::BLOCK,a5],a0
    clr.b [TransferBlock::KIND,a0]
    movea.l [Global::BLOCK,a5],a0
    move.l a4,[TransferBlock::REPORT,a0]
    movea.l [Global::BLOCK,a5],a0
    move.b #Report::SIZE,[TransferBlock::REPORT_BYTES,a0]
    movea.l [Global::BLOCK,a5],a0
    clr.b [TransferBlock::DATA_KIND,a0]
    movea.l [Global::BLOCK,a5],a0
    move.b #LONG_COMMAND_BYTES,[TransferBlock::COMMAND_BYTES,a0]
    movea.l [Global::BLOCK,a5],a0
    clr.b [TransferBlock::COMMAND + LongCommand::UNIT,a0]
    movea.l [Global::BLOCK,a5],a0
    clr.b [TransferBlock::COMMAND + LongCommand::UNUSED,a0]
    movea.l [Global::BLOCK,a5],a0
    clr.b [TransferBlock::COMMAND + LongCommand::CONTROL,a0]
    moveq #0,d0
    move.b [Global::TRANSFER_MODE,a5],d0

    ; In two parts a block, or in one.
    cmpi.w #TransferMode::SPLIT_BLOCKS,d0
    bne WholeBlocks
    movea.l [Global::BLOCK,a5],a0
    move.w [Global::FIRST_BYTES,a5],[TransferBlock::PARTS,a0]
    moveq #0,d0
    move.w [Global::FIRST_BYTES,a5],d0
    move.l #BLOCK_BYTES,d1
    sub.l d0,d1
    movea.l [Global::BLOCK,a5],a0
    move.w d1,[TransferBlock::PARTS + 2,a0]
    movea.l [Global::BLOCK,a5],a0
    clr.w [TransferBlock::PARTS + 4,a0]
    bra Return

    WholeBlocks:
    movea.l [Global::BLOCK,a5],a0
    move.w #BLOCK_BYTES,[TransferBlock::PARTS,a0]
    movea.l [Global::BLOCK,a5],a0
    clr.w [TransferBlock::PARTS + 2,a0]

    Return:
    movea.l [ClearFrame::SAVED,a6],a4
    unlk a6
    rts
.endproc

;; The stack of <ChooseFlags>, from A6.
.enum ChooseFlagsFrame
    ;; The request about the bus.
    BUS = -172
.endenum

;; Works out the flags for the requests to the SCSI Manager 4.3 from <DriverSettings> and what the bus can do.
;; Out: d0-d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc ChooseFlags
    link a6,#ChooseFlagsFrame::BUS
    pea [BusBlock::SIZE].w
    pea [ChooseFlagsFrame::BUS,a6]
    jsr [ClearBytes,pc]
    move.l [Global::DEVICE,a5],[ChooseFlagsFrame::BUS + ActionBlock::DEVICE,a6]
    moveq #0,d0
    move.l d0,[ChooseFlagsFrame::BUS + ActionBlock::FLAGS,a6]
    move.l d0,[ChooseFlagsFrame::BUS + ActionBlock::COMPLETION,a6]
    move.w #BusBlock::SIZE,[ChooseFlagsFrame::BUS + ActionBlock::LENGTH,a6]
    move.b #ScsiFunction::GET_BUS,[ChooseFlagsFrame::BUS + ActionBlock::FUNCTION,a6]
    lea [ChooseFlagsFrame::BUS,a6],a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction
    move.l #GO_ON_AFTER_ERROR,[Global::FLAGS,a5]
    move.w #OTHER_FLAG,[Global::MORE_FLAGS,a5]
    clr.b [Global::ASKS_SYNCHRONOUS,a5]
    move.l #ASK_SYNCHRONOUS,d0
    and.l [ChooseFlagsFrame::BUS + BusBlock::FLAGS,a6],d0
    beq Parity
    tst.b [Global::SYNCHRONOUS,a5]
    bne AskSynchronous
    tst.b [Global::FAST_SYNCHRONOUS,a5]
    beq Parity
    moveq #FAST_BUS,d0
    and.l [ChooseFlagsFrame::BUS + BusBlock::FEATURES,a6],d0
    beq Parity

    AskSynchronous:
    move.b #1,[Global::ASKS_SYNCHRONOUS,a5]
    ori.w #AGREE_FOR_REPORT,[Global::MORE_FLAGS,a5]

    Parity:
    tst.b [Global::NO_PARITY,a5]
    beq ExtraFlag
    ori.w #NO_PARITY_CHECK,[Global::MORE_FLAGS,a5]

    ExtraFlag:
    tst.b [Global::EXTRA_FLAG,a5]
    beq OnlySupported
    ori.l #SETTING_FLAG,[Global::FLAGS,a5]

    OnlySupported:
    move.l [ChooseFlagsFrame::BUS + BusBlock::FLAGS,a6],d0
    and.l d0,[Global::FLAGS,a5]
    move.w [ChooseFlagsFrame::BUS + BusBlock::MORE_FLAGS,a6],d0
    and.w d0,[Global::MORE_FLAGS,a5]
    unlk a6
    rts
.endproc

;; The stack of <FindFreeDrive>, from A6.
.enum FreeDriveFrame
    ;; Where the registers are kept.
    SAVED = -12
.endenum

;; Finds a place among the drives that isn't used.
;; Out: d0 = its number from 0 on, or -1, a word
;; Keeps: d1-d7, a0-a7
.proc FindFreeDrive
    link a6,#0
    movem.l d3/d7/a4,-[a7]
    lea [Global::DRIVES,a5],a4
    clr.w d7
    moveq #DRIVES,d3

    LookAtDrive:
    move.l d7,d0
    asl.w #DRIVE_SHIFT,d0 ; a <DriveRecord> has 64 bytes
    cmpi.w #NO_DRIVE,[DriveRecord::NUMBER,a4,d0.w]
    bne IsUsed
    ext.l d7
    move.l d7,d0
    bra Return

    IsUsed:
    move.w d7,d0
    addq.w #1,d7
    cmp.w d7,d3
    bgt LookAtDrive
    moveq #-1,d0

    Return:
    movem.l [FreeDriveFrame::SAVED,a6],d3/d7/a4
    unlk a6
    rts
.endproc

;; The stack of <ToCapital>, from A6.
.enum CharacterFrame
    ;; Where D7 is kept.
    SAVED = -4
    ;; The character: a byte.
    CHARACTER = 11
.endenum

;; Makes a small letter a capital one.
;; In: 4(a7) = the character, a byte in a long
;; Out: d0 = the same character, or the capital letter, a byte, d1 = changed
;; Keeps: d2-d7, a0-a7
.proc ToCapital
    link a6,#0
    move.l d7,-[a7]
    move.b [CharacterFrame::CHARACTER,a6],d7
    moveq #0,d0
    move.b d7,d0
    cmpi.b #'a',d0
    bcs IsOther
    moveq #0,d0
    move.b d7,d0
    cmpi.b #'z',d0
    bhi IsOther
    moveq #0,d0
    move.b d7,d0
    move.w #CAPITAL_BITS,d1
    and.b d0,d1
    move.b d1,d0
    bra Return

    IsOther:
    move.b d7,d0

    Return:
    move.l [CharacterFrame::SAVED,a6],d7
    unlk a6
    rts
.endproc

;; The stack of <GetPartitionKind>, from A6.
.enum PartitionKindFrame
    ;; Where the registers are kept.
    SAVED = -24
    ;; The type that is compared.
    NAME = -4
    ;; The <PartitionEntry>.
    ENTRY = 8
    ;; Where the file system's number goes.
    FILE_SYSTEM = 12
.endenum

;; Tells what to do with a partition, by its type, in capital or small letters.
;;
;; A partition of a type that isn't in <Global::TYPE_NAMES> is a volume of another file system, whatever its type says.
;; <PartitionEntry::FILE_SYSTEM> has the file system's number if that is above <LAST_KNOWN_FILE_SYSTEM> and below $8000,
;; and the others give <UNKNOWN_FILE_SYSTEM>. The number $FFFE was to leave the partition out, but that comparison can't
;; be true, as the word gets its sign first.
;; In: 4(a7) = the <PartitionEntry>, 8(a7) = where the file system's number goes
;; Out: d0 = a <PartitionKind>, a word, d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc GetPartitionKind
    link a6,#PartitionKindFrame::NAME
    movem.l d3/d6-d7/a3-a4,-[a7]
    movea.l [PartitionKindFrame::ENTRY,a6],a3
    lea [Global::DRIVER_NAME,a5],a4
    clr.w d6

    NextType:
    clr.w d7
    move.l d6,d0
    asl.w #2,d0
    lea [Global::TYPE_NAMES,a5],a0
    move.l [0,a0,d0.w],[PartitionKindFrame::NAME,a6]
    bra CompareType

    IsSame:
    move.w d7,d0
    addq.w #1,d7
    movea.l [PartitionKindFrame::NAME,a6],a0
    moveq #0,d1
    move.b [0,a0,d0.w],d1
    tst.l d1
    bne CompareType

    ; The name of the type has ended, and all of it was the same: D6 tells which type it is.
    move.w d6,d0
    beq IsDriver
    subq.w #1,d0
    beq IsHfs
    subq.w #4,d0
    beq IsProDos
    bra NotOurs

    IsHfs:
    movea.l [PartitionKindFrame::FILE_SYSTEM,a6],a0
    clr.w [a0]
    moveq #PartitionKind::HFS,d0
    bra.w Return

    IsProDos:
    movea.l [PartitionKindFrame::FILE_SYSTEM,a6],a0
    move.w #PRODOS_FILE_SYSTEM,[a0]
    moveq #PartitionKind::OTHER,d0
    bra.w Return

    IsDriver:
    ; A driver: this one, if the partition has the name that is in <Global::DRIVER_NAME>.
    clr.w d7
    bra CompareName

    NextLetter:
    move.w d7,d0
    addq.w #1,d7
    moveq #0,d1
    move.b [0,a4,d0.w],d1
    tst.l d1
    bne CompareName
    moveq #PartitionKind::SETTINGS,d0
    bra Return

    CompareName:
    moveq #0,d0
    move.b [PartitionEntry::NAME,a3,d7.w],d0
    move.l d0,-[a7]
    jsr [ToCapital,pc]
    cmp.b [0,a4,d7.w],d0
    addq.w #4,a7
    beq NextLetter

    NotOurs:
    moveq #PartitionKind::NOT_OURS,d0
    bra Return

    CompareType:
    movea.l [PartitionKindFrame::NAME,a6],a0
    move.l a0,-[a7]
    moveq #0,d0
    move.b [PartitionEntry::KIND,a3,d7.w],d0
    move.l d0,-[a7]
    jsr [ToCapital,pc]
    addq.l #4,a7
    movea.l [a7]+,a0
    cmp.b [0,a0,d7.w],d0
    beq.w IsSame
    move.w d6,d0
    addq.w #1,d6
    cmpi.w #LAST_TYPE,d6
    ble.w NextType

    ; None of the types: takes the file system's number from the entry.
    move.w [PartitionEntry::FILE_SYSTEM,a3],d6
    ext.l d6
    cmpi.l #$FFFE,d6
    bne HasNumber
    moveq #PartitionKind::NOT_OURS,d0
    bra Return

    HasNumber:
    cmpi.w #LAST_KNOWN_FILE_SYSTEM,d6
    bgt OwnNumber
    movea.l [PartitionKindFrame::FILE_SYSTEM,a6],a0
    move.w #UNKNOWN_FILE_SYSTEM,[a0]
    bra OtherSystem

    OwnNumber:
    movea.l [PartitionKindFrame::FILE_SYSTEM,a6],a0
    move.w d6,[a0]

    OtherSystem:
    moveq #PartitionKind::OTHER,d0

    Return:
    movem.l [PartitionKindFrame::SAVED,a6],d3/d6-d7/a3-a4
    unlk a6
    rts
.endproc

;; The stack of <OpenDisk>, from A6.
.enum OpenFrame
    ;; Where the registers are kept.
    SAVED = -774
    ;; The number of a partition's file system: a word.
    FILE_SYSTEM = -750
    ;; The memory for the driver's globals.
    GLOBALS = -748
    ;; The caller's A5.
    OLD_A5 = -744
    ;; The caller's heap zone.
    OLD_ZONE = -740
    ;; The disk's SCSI ID, a word. Nothing reads it.
    NUMBER = -736
    ;; Other than 0 once <DriverSettings> are found: a byte.
    HAS_SETTINGS = -733
    ;; 1 if there is a partition with another file system than HFS: a word.
    TELLS_OTHERS = -732
    ;; How many entries the map has.
    MAP_ENTRIES = -730
    ;; A drive's place among the driver's: a word.
    DRIVE = -726
    ;; The request about the bus.
    BUS = -724
    ;; The request that asks for the disk with the SCSI ID.
    FIND = -552
    ;; The block of the map that is looked at.
    ENTRY = -512
    ;; The <DeviceEntry>.
    DEVICE = 8
    ;; Other than 0 to have the system mount the volumes now.
    MOUNTS = 12
    ;; The disk.
    DISK = 16
.endenum

;; Opens the disk: makes the driver's globals, finds out which SCSI Manager to use, and makes a drive of each partition.
;; In: 4(a7) = the <DeviceEntry>, 8(a7) = other than 0 to have the system mount the volumes now, a long, 12(a7) = the
;;   disk, as <StartDriver> has it in D5
;; Out: d0 = 0, or other than 0 if the disk can't be read or its map has no entry with <DriverSettings>, a word,
;;   d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc OpenDisk
    link a6,#OpenFrame::FILE_SYSTEM
    movem.l d4-d7/a3-a4,-[a7]
    movea.l [OpenFrame::DEVICE,a6],a0
    tst.l [DeviceEntry::STORAGE,a0]
    beq GetMemory
    move.l [DeviceEntry::STORAGE,a0],-[a7]
    jsr [SwapGlobals,pc]
    move.l d0,[OpenFrame::OLD_A5,a6]
    addq.w #4,a7
    bra.w Begin

    GetMemory:
    ; The globals are in the system's heap.
    Trap GetZone
    move.l a0,[OpenFrame::OLD_ZONE,a6]
    movea.l [SysZone].w,a0
    Trap SetZone
    jsr [MakeGlobals,pc]
    move.l d0,[OpenFrame::GLOBALS,a6]
    movea.l [OpenFrame::OLD_ZONE,a6],a0
    Trap SetZone
    tst.l [OpenFrame::GLOBALS,a6]
    bne HasMemory
    moveq #-1,d0
    bra.w Return

    HasMemory:
    move.l [OpenFrame::GLOBALS,a6],-[a7]
    jsr [StartGlobals,pc]
    movea.l [OpenFrame::DEVICE,a6],a0
    move.l [OpenFrame::GLOBALS,a6],[DeviceEntry::STORAGE,a0]
    jsr [SwapGlobals,pc]
    move.l d0,[OpenFrame::OLD_A5,a6]

    ; The computer, by its ROM. On the Macintosh Plus the driver doesn't transfer blindly.
    move.l [ROMBase].w,d0
    addq.l #RomHeader::VERSION,d0
    movea.l d0,a0
    move.b [a0],[Global::COMPUTER,a5]
    moveq #0,d0
    move.b [Global::COMPUTER,a5],d0
    tst.l d0
    addq.w #4,a7
    bne HasBlind
    clr.b [Global::MAY_BE_BLIND,a5]
    bra ClearDrives

    HasBlind:
    move.b #1,[Global::MAY_BE_BLIND,a5]
    moveq #0,d0
    move.b [Global::COMPUTER,a5],d0
    cmpi.b #3,d0
    bcs ClearDrives
    move.b #2,[Global::COMPUTER,a5]

    ClearDrives:
    clr.b [Global::MOUNTED,a5]
    moveq #0,d6
    bra CompareDrives

    NextDrive:
    move.l d6,d0
    asl.w #DRIVE_SHIFT,d0
    lea [Global::DRIVES,a5],a0
    move.w #NO_DRIVE,[DriveRecord::NUMBER,a0,d0.w]
    move.l d6,d0
    addq.l #1,d6

    CompareDrives:
    moveq #DRIVES,d0
    cmp.l d6,d0
    bhi NextDrive

    Begin:
    ; The disk's number: a <DeviceIdentity> only from the SCSI Manager 4.3.
    movea.l [OpenFrame::DEVICE,a6],a0
    move.l a0,[Global::DEVICE_ENTRY,a5]
    ori.w #ANSWERS_GESTALT,[DeviceEntry::FLAGS,a0]
    clr.b [Global::USES_NEW_MANAGER,a5]
    moveq #0,d0
    move.l d0,[Global::BLOCK,a5]
    move.l #1 << IDENTITY_BIT,d1
    and.l [OpenFrame::DISK,a6],d1
    bne HasIdentity
    moveq #-1,d0
    move.l d0,[Global::DEVICE,a5]
    move.l #$FF,d1
    and.l [OpenFrame::DISK,a6],d1
    move.w d1,[OpenFrame::NUMBER,a6]
    moveq #0,d2
    move.w d1,d2
    move.l d2,[Global::NUMBER,a5]
    bra LookForManager

    HasIdentity:
    move.l [OpenFrame::DISK,a6],[Global::DEVICE,a5]
    clr.b [Global::DEVICE,a5]
    moveq #0,d0
    move.b [OpenFrame::DISK + DeviceIdentity::NUMBER,a6],d0
    move.w d0,[OpenFrame::NUMBER,a6]
    moveq #0,d1
    move.w d0,d1
    move.l d1,[Global::NUMBER,a5]

    LookForManager:
    ; Is there a SCSI Manager 4.3? If so, and the disk came by its SCSI ID, asks for its <DeviceIdentity>.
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
    move.l #1 << IDENTITY_BIT,d0
    and.l [OpenFrame::DISK,a6],d0
    bne AskAboutBus
    moveq #OldNumberBlock::SIZE,d0
    move.l d0,-[a7]
    pea [OpenFrame::FIND,a6]
    jsr [ClearBytes,pc]
    move.l #$FF,d0
    and.l [OpenFrame::DISK,a6],d0
    move.w d0,[OpenFrame::FIND + OldNumberBlock::NUMBER,a6]
    move.b #ScsiFunction::FIND_BY_NUMBER,[OpenFrame::FIND + ActionBlock::FUNCTION,a6]
    moveq #0,d0
    move.l d0,[OpenFrame::FIND + ActionBlock::COMPLETION,a6]
    move.w #OldNumberBlock::SIZE,[OpenFrame::FIND + ActionBlock::LENGTH,a6]
    lea [OpenFrame::FIND,a6],a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction
    tst.b [OpenFrame::FIND + OldNumberBlock::EXISTS,a6]
    addq.w #8,a7
    beq AskAboutBus
    move.l [OpenFrame::FIND + ActionBlock::DEVICE,a6],[Global::DEVICE,a5]

    AskAboutBus:
    ; Uses the SCSI Manager 4.3 if it has the disk's bus.
    moveq #-1,d0
    cmp.l [Global::DEVICE,a5],d0
    beq ManagerKnown
    pea [BusBlock::SIZE].w
    pea [OpenFrame::BUS,a6]
    jsr [ClearBytes,pc]
    move.l [Global::DEVICE,a5],[OpenFrame::BUS + ActionBlock::DEVICE,a6]
    moveq #0,d0
    move.l d0,[OpenFrame::BUS + ActionBlock::FLAGS,a6]
    move.b #ScsiFunction::GET_BUS,[OpenFrame::BUS + ActionBlock::FUNCTION,a6]
    move.l d0,[OpenFrame::BUS + ActionBlock::COMPLETION,a6]
    move.w #BusBlock::SIZE,[OpenFrame::BUS + ActionBlock::LENGTH,a6]
    lea [OpenFrame::BUS,a6],a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction
    tst.w [OpenFrame::BUS + ActionBlock::RESULT,a6]
    addq.w #8,a7
    bne ManagerKnown
    moveq #0,d0
    move.b [OpenFrame::BUS + BusBlock::VERSION,a6],d0
    cmpi.w #SCSI_MANAGER_VERSION,d0
    bne ManagerKnown
    moveq #0,d0
    move.w [OpenFrame::BUS + BusBlock::TRANSFER_BLOCK_BYTES,a6],d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,[Global::BLOCK,a5]
    move.l a0,d0
    beq ManagerKnown
    move.b #1,[Global::USES_NEW_MANAGER,a5]
    movea.l [OpenFrame::DEVICE,a6],a0
    move.w [DeviceEntry::REFERENCE,a0],d0
    ext.l d0
    move.l d0,-[a7]
    move.l [Global::DEVICE,a5],-[a7]
    jsr [NoteDriver,pc]
    moveq #0,d0
    move.w [OpenFrame::BUS + BusBlock::TRANSFER_BLOCK_BYTES,a6],d0
    move.l d0,-[a7]
    jsr [ClearTransferBlock,pc]
    lea [12,a7],a7

    ManagerKnown:
    ; With the original one there is no <DeviceIdentity>.
    moveq #0,d0
    move.b [Global::USES_NEW_MANAGER,a5],d0
    tst.l d0
    bne ReadMap
    moveq #-1,d0
    move.l d0,[Global::DEVICE,a5]

    ReadMap:
    ; Goes through the map. An error at the command's end doesn't matter.
    moveq #0,d0
    move.l d0,-[a7]
    jsr [MakeInstructions,pc]
    clr.b [OpenFrame::HAS_SETTINGS,a6]
    moveq #1,d0
    move.l d0,[OpenFrame::MAP_ENTRIES,a6]
    clr.w [OpenFrame::TELLS_OTHERS,a6]
    moveq #1,d6
    addq.w #4,a7
    bra.w CompareEntries

    ReadEntry:
    moveq #0,d0
    move.l d0,-[a7]
    pea [OpenFrame::ENTRY,a6]
    move.l d6,-[a7]
    moveq #1,d1
    move.l d1,-[a7]
    move.l d0,-[a7]
    jsr [TransferBlocks,pc]
    move.w d0,d4
    lea [20,a7],a7
    beq CheckMark
    cmpi.w #END_FAILED,d4
    bne.w NextEntry

    CheckMark:
    moveq #0,d0
    move.w [OpenFrame::ENTRY,a6],d0
    cmpi.l #PARTITION_MARK,d0
    bne.w NextEntry
    moveq #1,d0
    cmp.l d6,d0
    bne CheckKind
    move.l [OpenFrame::ENTRY + PartitionEntry::MAP_ENTRIES,a6],[OpenFrame::MAP_ENTRIES,a6]

    CheckKind:
    pea [OpenFrame::FILE_SYSTEM,a6]
    pea [OpenFrame::ENTRY,a6]
    jsr [GetPartitionKind,pc]
    move.w d0,d5

    ; By its <PartitionKind>.
    subq.w #1,d0
    addq.w #8,a7
    bmi.w NextEntry
    cmpi.w #PartitionKind::OTHER - 1,d0
    bgt.w NextEntry
    add.w d0,d0
    move.w [Kinds,pc,d0.w],d0
    jmp [Kinds - 2,pc,d0.w]

    Kinds:
    .dbyt IsSettings - (Kinds - 2)
    .dbyt IsVolume - (Kinds - 2)
    .dbyt NextEntry - (Kinds - 2)
    .dbyt IsVolume - (Kinds - 2)

    IsSettings:
    ; The driver's own entry: the first one with settings counts.
    tst.b [OpenFrame::HAS_SETTINGS,a6]
    bne.w NextEntry
    cmpi.l #NEW_SETTINGS,[OpenFrame::ENTRY + DriverSettings::VERSION,a6]
    beq TakeSettings
    cmpi.l #OLD_SETTINGS,[OpenFrame::ENTRY + DriverSettings::VERSION,a6]
    bne.w NextEntry

    TakeSettings:
    move.b #1,[OpenFrame::HAS_SETTINGS,a6]
    moveq #0,d0
    move.b [OpenFrame::ENTRY + DriverSettings::FIRST_BYTES,a6],d0
    move.w d0,[Global::FIRST_BYTES,a5]
    move.b [OpenFrame::ENTRY + DriverSettings::TRANSFER_MODE,a6],[Global::TRANSFER_MODE,a5]
    move.b [OpenFrame::ENTRY + DriverSettings::BLIND_COMPUTERS,a6],[Global::BLIND_COMPUTERS,a5]
    move.b [OpenFrame::ENTRY + DriverSettings::WAITS,a6],[Global::WAITS,a5]
    move.b [OpenFrame::ENTRY + DriverSettings::UNUSED,a6],[Global::UNUSED_SETTING,a5]
    move.b [OpenFrame::ENTRY + DriverSettings::NO_PARITY,a6],[Global::NO_PARITY,a5]
    move.b [OpenFrame::ENTRY + DriverSettings::SYNCHRONOUS,a6],[Global::SYNCHRONOUS,a5]
    move.b [OpenFrame::ENTRY + DriverSettings::FAST_SYNCHRONOUS,a6],[Global::FAST_SYNCHRONOUS,a5]
    move.b [OpenFrame::ENTRY + DriverSettings::EXTRA_FLAG,a6],[Global::EXTRA_FLAG,a5]
    moveq #0,d0
    move.b [OpenFrame::ENTRY + DriverSettings::SPLIT_READS,a6],d0
    move.l d0,[Global::SPLIT_READS,a5]
    bra.w NextEntry

    IsVolume:
    ; A partition with a file system: a drive, if there is room.
    jsr [FindFreeDrive,pc]
    move.w d0,[OpenFrame::DRIVE,a6]
    moveq #-1,d0
    cmp.w [OpenFrame::DRIVE,a6],d0
    beq.w NextEntry
    move.w [OpenFrame::DRIVE,a6],d0
    asl.w #DRIVE_SHIFT,d0
    lea [Global::DRIVES,a5],a0
    lea [0,a0,d0.w],a4

    ; The first number from 8 on that no drive has.
    moveq #FIRST_DRIVE_NUMBER,d7

    TryNumber:
    movea.l [DrvQHdr + QUEUE_HEAD].w,a3
    bra CheckQueueEnd

    CompareNumber:
    moveq #0,d0
    move.w d7,d0
    move.w [Drive::NUMBER,a3],d1
    ext.l d1
    cmp.l d0,d1
    bne NextInQueue
    move.w d7,d0
    addq.w #1,d7
    bra TryNumber

    NextInQueue:
    movea.l [a3],a3

    CheckQueueEnd:
    move.l a3,d0
    bne CompareNumber

    ; What the system wants to know of a drive.
    clr.w [a4]
    moveq #WRITABLE_PARTITION,d0
    and.l [OpenFrame::ENTRY + PartitionEntry::STATUS,a6],d0
    beq IsLocked
    moveq #0,d0
    bra FillDrive

    IsLocked:
    move.l #DRIVE_LOCKED,d0

    FillDrive:
    move.b d0,[DriveRecord::LOCKED,a4]
    move.b #STAYS_IN,[DriveRecord::KIND,a4]
    move.b #1,[DriveRecord::INSTALLED,a4]
    clr.b [DriveRecord::SIDES,a4]
    move.w #1,[DriveRecord::QUEUE + Drive::KIND,a4]
    moveq #0,d0
    move.l d0,[DriveRecord::QUEUE,a4]
    move.w [OpenFrame::FILE_SYSTEM,a6],[DriveRecord::QUEUE + Drive::FILE_SYSTEM,a4]
    clr.w [DriveRecord::MOUNTS,a4]

    ; A volume of the system's own is one to mount.
    cmpi.w #PartitionKind::HFS,d5
    bne CheckOther
    tst.l [OpenFrame::MOUNTS,a6]
    beq CheckOther
    move.b [Global::MOUNTED,a5],d0
    addq.b #1,[Global::MOUNTED,a5]
    move.w #1,[DriveRecord::MOUNTS,a4]

    CheckOther:
    cmpi.w #PartitionKind::OTHER,d5
    bne SetSize
    move.w #1,[OpenFrame::TELLS_OTHERS,a6]

    SetSize:
    ; How many blocks it has, and where it starts.
    move.w [OpenFrame::ENTRY + PartitionEntry::DATA_BLOCKS + 2,a6],[DriveRecord::QUEUE + Drive::BLOCKS,a4]
    move.l [OpenFrame::ENTRY + PartitionEntry::DATA_BLOCKS,a6],d0
    clr.w d0
    swap d0
    move.w d0,[DriveRecord::QUEUE + Drive::BLOCKS + 2,a4]
    move.l [OpenFrame::ENTRY + PartitionEntry::DATA_BLOCK,a6],d0
    add.l [OpenFrame::ENTRY + PartitionEntry::BLOCK,a6],d0
    move.l d0,[DriveRecord::FIRST_BLOCK,a4]
    move.l d0,[DriveRecord::START,a4]
    move.l [OpenFrame::ENTRY + PartitionEntry::DATA_BLOCKS,a6],[DriveRecord::BLOCKS,a4]
    move.w d7,[DriveRecord::NUMBER,a4]

    ; Puts it in the system's queue, and has the volume mounted.
    movea.l [OpenFrame::DEVICE,a6],a0
    move.w [DeviceEntry::REFERENCE,a0],-[a7]
    move.w d7,-[a7]
    pea [DriveRecord::QUEUE,a4]
    jsr [QueueDrive,pc]
    tst.l [OpenFrame::MOUNTS,a6]
    beq NextEntry
    tst.w [DriveRecord::MOUNTS,a4]
    beq NextEntry
    movea.w #EVENT_DISK_INSERTED,a0
    moveq #0,d0
    move.w d7,d0
    tst.l d0
    Trap PostEvent

    NextEntry:
    move.l d6,d0
    addq.l #1,d6

    CompareEntries:
    cmp.l [OpenFrame::MAP_ENTRIES,a6],d6
    bls.w ReadEntry

    ; Tells the File System Manager, if there is one, of drives that aren't for HFS.
    tst.w [OpenFrame::TELLS_OTHERS,a6]
    beq MapDone
    subq.l #4,a7
    move.w #Traps::FileSystemManager & TRAP_NUMBER_BITS,-[a7]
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
    beq MapDone
    subq.l #2,a7
    moveq #MESSAGE_DRIVES_CHANGED,d0
    move.w d0,-[a7]
    jsr [TellFileSystems,pc]
    move.w [a7]+,d4

    MapDone:
    ; Without settings the disk isn't the driver's.
    tst.b [OpenFrame::HAS_SETTINGS,a6]
    bne IsUsable
    moveq #-2,d4
    bra CheckResult

    IsUsable:
    move.b #1,[Global::REMAKES_INSTRUCTIONS,a5]
    clr.w d4
    tst.b [Global::USES_NEW_MANAGER,a5]
    beq CheckResult
    jsr [ChooseFlags,pc]

    CheckResult:
    ; If the disk can't be used, its drives come out of the queue again.
    tst.w d4
    beq PutBack
    movea.l [DrvQHdr + QUEUE_HEAD].w,a3
    bra CompareQueue

    LookAtQueue:
    movea.l [OpenFrame::DEVICE,a6],a0
    move.w [DeviceEntry::REFERENCE,a0],d0
    cmp.w [Drive::DRIVER,a3],d0
    bne NextOld
    movea.l a3,a0
    movea.w #DrvQHdr,a1
    Trap Dequeue

    NextOld:
    movea.l [a3],a3

    CompareQueue:
    move.l a3,d0
    bne LookAtQueue

    PutBack:
    move.l [OpenFrame::OLD_A5,a6],-[a7]
    jsr [UseGlobals,pc]
    ext.l d4
    move.l d4,d0
    addq.w #4,a7

    Return:
    movem.l [OpenFrame::SAVED,a6],d4-d7/a3-a4
    unlk a6
    rts
.endproc

;; The stack of <CloseDisk>, from A6.
.enum CloseFrame
    ;; Where the registers are kept.
    SAVED = -16
    ;; The <DeviceEntry>.
    DEVICE = 8
.endenum

;; Closes the disk: takes its drives out of the system's queue, and gives the globals back. The <TransferBlock> stays.
;; In: 4(a7) = the <DeviceEntry>, 8(a7) = the <IoParam>, a5 = the globals
;; Out: d0 = 0, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc CloseDisk
    link a6,#0
    movem.l d3/d7/a3-a4,-[a7]
    lea [Global::DRIVES,a5],a3
    move.l [Global::DEVICE,a5],-[a7]
    jsr [ForgetDriver,pc]
    moveq #0,d7
    addq.w #4,a7

    NextDrive:
    move.l d7,d0
    asl.w #DRIVE_SHIFT,d0
    lea [0,a3,d0.w],a4
    movea.l a4,a0
    addq.l #DriveRecord::QUEUE,a0
    movea.w #DrvQHdr,a1
    Trap Dequeue
    move.w #NO_DRIVE,[DriveRecord::NUMBER,a4]
    moveq #0,d0
    move.w [DriveRecord::MOUNTS,a4],d0
    moveq #1,d1
    cmp.l d0,d1
    bne NotMounted
    move.b [Global::MOUNTED,a5],d0
    subq.b #1,[Global::MOUNTED,a5]

    NotMounted:
    move.l d7,d0
    addq.l #1,d7
    moveq #DRIVES,d0
    cmp.l d7,d0
    bgt NextDrive

    ; The globals are in the system's heap.
    Trap GetZone
    movea.l a0,a3
    movea.l [SysZone].w,a0
    Trap SetZone
    movea.l [CloseFrame::DEVICE,a6],a0
    move.l [DeviceEntry::STORAGE,a0],-[a7]
    jsr [DropGlobals,pc]
    movea.l a3,a0
    Trap SetZone
    moveq #0,d0
    addq.w #4,a7
    movem.l [CloseFrame::SAVED,a6],d3/d7/a3-a4
    unlk a6
    rts
.endproc
