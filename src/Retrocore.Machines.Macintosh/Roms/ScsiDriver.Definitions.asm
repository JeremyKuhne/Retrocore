; retrocore: style=strict
;; Macintosh SCSI disk driver: what the system, the disk and the SCSI Managers have
;;
;; The parts of the system's records that the driver uses, as offsets, and the traps that it calls. They have the names
;; that the sources of the ROMs give them (`PlusRom.asm`). *Inside Macintosh* describes them: Volumes II to V
;; (INSIDEMAC2, INSIDEMAC3, INSIDEMAC4, INSIDEMAC5), and *Devices* (IMDEVICES) the SCSI Managers and the map of the
;; partitions.

;; Writes a long, high word first.
;; Parameters:
;;   value = the long
.macro Long value
    .dbyt ((value) >> 16) & $FFFF, (value) & $FFFF
.endmacro

.cpu M68000

; The traps.

;; Calls a routine of the Operating System or the Toolbox by its trap word.
;; Parameters:
;;   name = the routine, one of <Traps>' names
;;   flags = for a routine of the Operating System, what else to ask of it, such as <IN_SYSTEM>
.macro Trap name, flags
    .ifblank flags
        .dbyt Traps::name
    .else
        .dbyt Traps::name | (flags)
    .endif
.endmacro

;; Of a trap word, the bits of the trap's number, which <FindTrap> takes.
TRAP_NUMBER_BITS = $03FF

;; For a memory call, uses the system heap instead of the current one.
IN_SYSTEM = $0400

;; For a memory call that makes a block, clears the block.
CLEAR = $0200

;; For <Traps::GetTrapAddress>, the trap is one of the Operating System's, or of the Toolbox's.
OF_SYSTEM = $0200
OF_TOOLBOX = $0600

;; For <Traps::Gestalt>, adds a selector of the program's own, or replaces a selector's routine.
NEW_SELECTOR = $0200
REPLACE_SELECTOR = $0400

;; The trap words. One from $A800 calls the Toolbox, which takes its parameters on the stack, but for
;; <Traps::Dequeue>'s. One below calls the Operating System, which takes them in registers; the dispatcher keeps A0 for
;; the caller unless the word has $0100.
.scope Traps

;; Makes a heap zone the one in use.
SetZone = $A01B

;; Gives a block of memory back.
DisposPtr = $A01F

;; Changes how many bytes a block of memory has.
SetPtrSize = $A020

;; Locks a handle's block, so that it stays where it is.
HLock = $A029

;; Copies bytes.
BlockMove = $A02E

;; Puts an event in the queue.
PostEvent = $A02F

;; Puts a driver's device control entry in the unit table.
DrvrInstall = $A03D

;; Puts a drive in the queue of drives.
AddDrive = $A04E

;; Moves the start of the application's heap zone, and so the end of the system's.
SetAppBase = $A057

;; Does what the <ActionBlock> at A0 asks of the SCSI Manager 4.3, for <SCSI_ACTION> in D0.
SCSIAction = $A089

;; Tells the File System Manager something, which looks after other file systems. It is a part of the system that not
;; every system has.
FileSystemManager = $A0AC

;; Gets the heap zone in use.
GetZone = $A11A

;; Makes a block of memory.
NewPtr = $A11E

;; Gets the address of a trap's routine.
GetTrapAddress = $A146

;; Asks about the computer and the system by a selector of four letters.
Gestalt = $A1AD

;; Calls the SCSI Manager.
SCSIDispatch = $A815

;; Takes an entry out of a queue.
Dequeue = $A96E

.endscope

;; The trap that a trap has whose routine isn't there: its routine's address is that of all of those.
UNIMPLEMENTED_TRAP = $A89F

; The low memory that `LowMemory.asm` doesn't have.

;; The disk drivers' last error: a word.
;; Also: DskErr (INSIDEMAC2)
DriverError = $0142

;; How many entries the unit table has room for: a word.
;; Also: UnitNtryCnt (MACTN86)
UnitCount = $01D2

;; Where the trap dispatcher's table has the routine of <Traps::SCSIDispatch>.
ScsiDispatchVector = $0C54

;; Where the ROM's table for the traps of the Operating System has two routines of the File Manager's own, which
;; `PlusRom.asm` calls TakeCatalogWork and FindTreeRecord.
TakeCatalogWorkVector = $0770
FindTreeRecordVector = $0748

; The Device Manager.

;; A driver's parameter block, as offsets.
.enum IoParam
    ;; The trap word of the call: a word.
    ;; Also: ioTrap (INSIDEMAC3)
    TRAP = 6
    ;; The result, a word: above 0 until the request is done.
    ;; Also: ioResult (INSIDEMAC3)
    RESULT = 16
    ;; The drive's number.
    ;; Also: ioVRefNum (INSIDEMAC4)
    DRIVE = 22
    ;; A control call's or a status call's code.
    ;; Also: csCode (INSIDEMAC4)
    CODE = 26
    ;; The call's parameters.
    ;; Also: csParam (INSIDEMAC4)
    PARAMETERS = 28
    ;; Where to read or write memory.
    ;; Also: ioBuffer (INSIDEMAC4)
    BUFFER = 32
    ;; The bytes to read or write.
    ;; Also: ioReqCount (INSIDEMAC4)
    COUNT = 36
    ;; The bytes that have been read or written.
    ;; Also: ioActCount (INSIDEMAC4)
    ACTUAL = 40
    ;; What <IoParam::POSITION> is from, and <WIDE_POSITION>.
    ;; Also: ioPosMode (INSIDEMAC4)
    POSITION_MODE = 44
    ;; Where to start.
    ;; Also: ioPosOffset (INSIDEMAC4)
    POSITION = 46
.endenum

;; Of <IoParam::POSITION_MODE>, set for a position of 64 bits: <IoParam::POSITION> is then its high long, and the low
;; one follows.
WIDE_POSITION = $0100

;; Of a trap word, set for a call that doesn't wait in the queue.
;; Also: noQueueBit (INSIDEMAC3)
IMMEDIATE_BIT = 9

;; <IMMEDIATE_BIT> as a number.
IMMEDIATE = 1 << IMMEDIATE_BIT

;; The low byte of the trap word of a write.
;; Also: aWrCmd (INSIDEMAC3)
WRITE_CALL = 3

;; A device control entry, as offsets. What follows the first 40 bytes is for the Macintoshes with slots.
.enum DeviceEntry
    ;; The driver: its address when it is a pointer, or else its handle.
    ;; Also: dCtlDriver (INSIDEMAC3)
    DRIVER = 0
    ;; The driver's flags: a word, whose low byte is the driver's state.
    ;; Also: dCtlFlags (INSIDEMAC3)
    FLAGS = 4
    ;; The driver's state: a byte.
    STATE = 5
    ;; Where a read or a write starts.
    ;; Also: dCtlPosition (INSIDEMAC3)
    POSITION = 16
    ;; Memory of the driver's own: here the address of <Global>, and not a handle.
    ;; Also: dCtlStorage (INSIDEMAC3)
    STORAGE = 20
    ;; The driver's number.
    ;; Also: dCtlRefNum (INSIDEMAC3)
    REFERENCE = 24
    ;; How often a driver that asks for time gets it, in ticks, and then the events that it takes: two words.
    ;; Also: dCtlDelay (INSIDEMAC3)
    DELAY = 34
    ;; The number of the driver's menu: a word.
    ;; Also: dCtlMenu (INSIDEMAC3)
    MENU = 38
    ;; The slot that the device is in: a byte.
    ;; Also: dCtlSlot (INSIDEMAC5)
    SLOT = 40
    ;; The number of the slot's resource: a byte.
    ;; Also: dCtlSlotId (IMDEVICES)
    SLOT_RESOURCE = 41
    ;; Which of the slot's devices it is: a byte, here the SCSI ID times 8 and the logical unit.
    ;; Also: dCtlExtDev (INSIDEMAC5)
    SLOT_DEVICE = 50
.endenum

;; Of <DeviceEntry::STATE>, set while the driver is open.
;; Also: dOpened (INSIDEMAC3)
OPENED_BIT = 5

;; Of <DeviceEntry::STATE>, set for a driver whose <DeviceEntry::DRIVER> is a handle.
;; Also: dRAMBased (INSIDEMAC2)
IS_HANDLE_BIT = 6

;; Of <DeviceEntry::FLAGS>, set by <OpenDisk>. It is in the byte of <DeviceEntry::STATE>, and tells the system
;; that the driver takes <StatusCode::GESTALT>.
ANSWERS_GESTALT = $0004

;; Of <DeviceEntry::FLAGS>, what stays when the driver has had its time once: all but that it asks for time, or for a
;; call before a program's heap is made anew, and the top bit.
TIMELESS_FLAGS = $4FFF

;; The driver takes no call with such a code.
;; Also: controlErr (INSIDEMAC3)
ERROR_CONTROL = -17

;; The driver takes no status call with such a code.
;; Also: statusErr (INSIDEMAC3)
ERROR_STATUS = -18

;; The driver can't be opened.
;; Also: openErr (INSIDEMAC3)
ERROR_OPEN = -23

;; The disk didn't do it.
;; Also: ioErr (INSIDEMAC3)
ERROR_IO = -36

;; The disk, or the partition, can't be written.
;; Also: wPrErr (INSIDEMAC3)
ERROR_LOCKED = -44

;; The call's bytes or its position aren't whole blocks, or are past the partition.
;; Also: paramErr (INSIDEMAC3)
ERROR_PARAMETER = -50

;; There is no such drive.
;; Also: nsDrvErr (INSIDEMAC3)
ERROR_NO_DRIVE = -56

;; The control calls' codes that the driver takes: <IoParam::CODE>.
.enum ControlCode
    ;; Checks the disk: does nothing.
    CHECK = 5
    ;; Formats the disk: does nothing.
    FORMAT = 6
    ;; Ejects the disk: the driver tells the system that it is there again.
    ;; Also: ejectCode (INSIDEMAC3)
    EJECT = 7
    ;; Lets reads and writes go by the disk's blocks, for the parameter 1, or by the partition's again.
    USE_WHOLE_DISK = 17
    ;; Gets the disk's icon, and where the disk is.
    GET_ICON = 21
    ;; Gives the driver time, as <DeviceEntry::FLAGS> asks for.
    ;; Also: accRun (INSIDEMAC3)
    TIME = 65
.endenum

;; The status calls' codes that the driver takes: <IoParam::CODE>.
.enum StatusCode
    ;; Gets a drive's state: the first <DRIVE_STATUS_BYTES> of its <DriveRecord>.
    ;; Also: drvStsCode (INSIDEMAC3)
    DRIVE = 8
    ;; Gets something about the driver, by a selector of four letters: see <GestaltAnswer>.
    GESTALT = 43
.endenum

;; The parameters of <StatusCode::GESTALT>, from the parameter block's start.
.enum GestaltAnswer
    ;; What is asked for, four letters: <SELECTOR_BOOT>, <SELECTOR_SYNC> or <SELECTOR_VERSION>.
    SELECTOR = IoParam::PARAMETERS
    ;; The answer: a long.
    ANSWER = IoParam::PARAMETERS + 4
.endenum

;; Asks what the computer keeps in its clock's memory to start from this drive: `boot`.
SELECTOR_BOOT = $626F6F74

;; Asks if the driver does only one thing at a time: `sync`.
SELECTOR_SYNC = $73796E63

;; Asks for the driver's version: `vers`.
SELECTOR_VERSION = $76657273

;; Of <StatusCode::GESTALT>'s version, as a 'vers' resource has it: a program that is finished.
FINISHED_PROGRAM = $80

;; An event: a disk is there. The event's message is the drive's number.
;; Also: diskInsertEvt (INSIDEMAC3)
EVENT_DISK_INSERTED = 7

;; What to tell <Traps::FileSystemManager>, and that the queue of drives has changed.
FILE_SYSTEM_MESSAGE = 4
MESSAGE_DRIVES_CHANGED = 1

;; Where a queue's header has the first entry.
;; Also: qHead (INSIDEMAC2)
QUEUE_HEAD = 2

;; An entry of the queue of drives, as offsets.
.enum Drive
    ;; What <Drive::BLOCKS> is: a word, 1 for a long number.
    ;; Also: qType (INSIDEMAC3)
    KIND = 4
    ;; The drive's number.
    ;; Also: dQDrive (INSIDEMAC4)
    NUMBER = 6
    ;; The reference number of the drive's driver.
    ;; Also: dQRefNum (INSIDEMAC4)
    DRIVER = 8
    ;; Whose the disk's file system is: a word, 0 for the ROM's File Manager.
    ;; Also: dQFSID (INSIDEMAC4)
    FILE_SYSTEM = 10
    ;; How many blocks the drive has: the low word, and then the high one.
    ;; Also: dQDrvSz (INSIDEMAC4)
    BLOCKS = 12
.endenum

;; What the ROM starts with, as offsets from <ROMBase>.
.enum RomHeader
    ;; The ROM's version, a word: first the computer's kind, and then the version for it.
    VERSION = 8
.endenum

; The File Manager and the ROMs, for <InstallFix>.

;; The versions of the ROMs that <CatalogFix> is for (<RomHeader::VERSION>): the Macintosh Plus, SE, II, IIci and
;; Portable.
VERSION_PLUS = $0075
VERSION_SE = $0276
VERSION_II = $0178
VERSION_IICI = $067C
VERSION_PORTABLE = $037A

;; The Gestalt selector that tells which corrections are in place, `bugz`, and the bit for <InstallFix>'s.
FIX_SELECTOR = $6275677A
FIX_BIT = 31

;; Of the File Manager's stack while CheckCatalog calls FindInCatalog: how many bytes of registers are over
;; FindInCatalog's return address, and how many bytes TakeCatalogWork sets aside for its work.
SAVED_BYTES = 16
CATALOG_WORK_BYTES = 140

;; An open file's entry in the table at <FCBSPtr>, as offsets.
.enum OpenFileEntry
    ;; How many bytes are set aside for the file.
    ;; Also: fcbPLen (INSIDEMAC4)
    SPACE = 12
.endenum

;; A mounted volume, as offsets.
.enum MountedVolume
    ;; Where the table at <FCBSPtr> has the catalog's file.
    ;; Also: vcbCTRef (INSIDEMAC4)
    CATALOG_FILE = 166
    ;; The number of the directory that the File Manager's last search by place was in, or 0.
    LISTED_DIRECTORY = 172
.endenum

; The disk.

;; An entry of the partitions' map, as offsets. It has a block to itself, and the first is the disk's second block.
.enum PartitionEntry
    ;; <PARTITION_MARK>, a word.
    ;; Also: pmSig (IMDEVICES)
    MARK = 0
    ;; A word that is kept for later, but in which the driver looks for a file system's number.
    ;; Also: pmSigPad (IMDEVICES)
    FILE_SYSTEM = 2
    ;; How many entries the map has: a long.
    ;; Also: pmMapBlkCnt (IMDEVICES)
    MAP_ENTRIES = 4
    ;; The partition's first block: a long.
    ;; Also: pmPyPartStart (IMDEVICES)
    BLOCK = 8
    ;; Its name: up to 32 bytes.
    ;; Also: pmPartName (IMDEVICES)
    NAME = 16
    ;; Its type: up to 32 bytes.
    ;; Also: pmParType (IMDEVICES)
    KIND = 48
    ;; The first block of the partition's data, from <PartitionEntry::BLOCK> on: a long.
    ;; Also: pmLgDataStart (IMDEVICES)
    DATA_BLOCK = 80
    ;; How many blocks the data has: a long.
    ;; Also: pmDataCnt (IMDEVICES)
    DATA_BLOCKS = 84
    ;; What may be done with the partition: a long, with <WRITABLE_PARTITION>.
    ;; Also: pmPartStatus (IMDEVICES)
    STATUS = 88
.endenum

;; What <PartitionEntry::MARK> is: the letters PM.
PARTITION_MARK = $504D

;; Of <PartitionEntry::STATUS>, set for a partition that can be written.
WRITABLE_PARTITION = 1 << 5

;; What the driver's own entry in the map has after the processor's name, where the documents have nothing: how the
;; driver is to transfer. Offsets from the entry's start; all but the first are bytes.
.enum DriverSettings
    ;; Which settings these are, a long: <OLD_SETTINGS> or <NEW_SETTINGS>.
    VERSION = 136
    ;; Other than 0 has the driver wait for the end of each transfer.
    WAITS = 140
    ;; Goes to <Global::UNUSED_SETTING>.
    UNUSED = 141
    ;; Other than 0 leaves the bytes' parity unchecked.
    NO_PARITY = 142
    ;; For <TransferMode::SPLIT_BLOCKS>, how many bytes the first part of a block has.
    FIRST_BYTES = 143
    ;; How to transfer a request's blocks: one of <TransferMode>, or 0.
    TRANSFER_MODE = 147
    ;; The computers on which the original SCSI Manager may transfer blindly, a bit for each of <Global::COMPUTER>.
    BLIND_COMPUTERS = 149
    ;; Other than 0 has the driver ask for SCSI's synchronous transfer.
    SYNCHRONOUS = 152
    ;; Other than 0 has it ask on a bus for fast SCSI, if <DriverSettings::SYNCHRONOUS> is 0.
    FAST_SYNCHRONOUS = 153
    ;; Other than 0 sets <SETTING_FLAG> in each transfer's flags.
    EXTRA_FLAG = 154
    ;; Other than 0 has the driver do reads of 10 to 15 blocks by the SCSI Manager 4.3 in two parts, the first of
    ;; <SPLIT_BLOCKS>. By the original one it does so whatever this says, if <Global::MODE_IN_USE> isn't 0.
    SPLIT_READS = 155
.endenum

;; What <DriverSettings::VERSION> can be.
OLD_SETTINGS = $00010500
NEW_SETTINGS = $00010600

; The original SCSI Manager.

;; The routines of <Traps::SCSIDispatch>, by the word that is pushed last.
.enum ScsiCall
    ;; Takes the bus, if it is free.
    ;; Also: SCSIGet (IMDEVICES)
    TAKE = 1
    ;; Selects a device.
    ;; Also: SCSISelect (IMDEVICES)
    SELECT = 2
    ;; Sends a command.
    ;; Also: SCSICmd (IMDEVICES)
    COMMAND = 3
    ;; Waits for the command's end, and gets its status and message.
    ;; Also: SCSIComplete (IMDEVICES)
    COMPLETE = 4
    ;; Reads, as instructions tell.
    ;; Also: SCSIRead (IMDEVICES)
    READ = 5
    ;; Writes, as instructions tell.
    ;; Also: SCSIWrite (IMDEVICES)
    WRITE = 6
    ;; Reads, and waits only for the first byte of each instruction.
    ;; Also: SCSIRBlind (IMDEVICES)
    READ_BLIND = 8
    ;; Writes, and waits only for the first byte of each instruction.
    ;; Also: SCSIWBlind (IMDEVICES)
    WRITE_BLIND = 9
    ;; Gets the chip's state and the bus's lines.
    ;; Also: SCSIStat (IMDEVICES)
    STATUS = 10
.endenum

;; Of what <ScsiCall::STATUS> gives: the bus is in use.
BUS_BUSY = 1 << 6

;; An instruction for a transfer, as offsets.
.enum ScsiInstruction
    ;; What to do, one of <ScsiOperation>: a word.
    ;; Also: scOpcode (IMDEVICES)
    OPERATION = 0
    ;; The address of the bytes, or how far to go on.
    ;; Also: scParam1 (IMDEVICES)
    ADDRESS = 2
    ;; How many bytes or times, a number or another address.
    ;; Also: scParam2 (IMDEVICES)
    COUNT = 6
.endenum

;; The bytes of a <ScsiInstruction>.
INSTRUCTION_BYTES = 10

;; What <ScsiInstruction::OPERATION> can be.
.enum ScsiOperation
    ;; Transfers bytes, and moves the address on by as many.
    ;; Also: scInc (IMDEVICES)
    TRANSFER = 1
    ;; Transfers bytes, and leaves the address.
    ;; Also: scNoInc (IMDEVICES)
    TRANSFER_SAME = 2
    ;; Copies the long at the address to the one at <ScsiInstruction::COUNT>.
    ;; Also: scMove (IMDEVICES)
    MOVE = 4
    ;; Takes 1 off the count and goes on at another instruction, until the count gets to 0.
    ;; Also: scLoop (IMDEVICES)
    LOOP = 5
    ;; Ends.
    ;; Also: scStop (IMDEVICES)
    STOP = 7
.endenum

; The SCSI Manager 4.3.

;; For <Traps::SCSIAction> in D0: do what the <ActionBlock> says.
SCSI_ACTION = 1

;; What every parameter block of <Traps::SCSIAction> starts with, as offsets. It has <ActionBlock::SIZE> bytes, and
;; what a function adds comes after them.
.enum ActionBlock
    ;; How many bytes the block has: a word.
    ;; Also: scsiPBLength (IMDEVICES)
    LENGTH = 6
    ;; What to do, one of <ScsiFunction>: a byte.
    ;; Also: scsiFunctionCode (IMDEVICES)
    FUNCTION = 8
    ;; The result: a word, 1 until the request is done.
    ;; Also: scsiResult (IMDEVICES)
    RESULT = $0A
    ;; The device, a <DeviceIdentity>.
    ;; Also: scsiDevice (IMDEVICES)
    DEVICE = $0C
    ;; A routine to call when the request is done, or 0 to wait for it.
    ;; Also: scsiCompletion (IMDEVICES)
    COMPLETION = $10
    ;; How to do it: a long of bits such as <DIRECTION_IN>.
    ;; Also: scsiFlags (IMDEVICES)
    FLAGS = $14
    ;; How many bytes these are.
    SIZE = $24
.endenum

;; What <ActionBlock::FUNCTION> can be.
.enum ScsiFunction
    ;; Sends a command to a device, and transfers its data: a <TransferBlock>.
    ;; Also: SCSIExecIO (IMDEVICES)
    TRANSFER = $01
    ;; Tells about a bus: a <BusBlock>.
    ;; Also: SCSIBusInquiry (IMDEVICES)
    GET_BUS = $03
    ;; Finds the device that has a SCSI ID for the original SCSI Manager: an <OldNumberBlock>.
    ;; Also: SCSIGetVirtualIDInfo (IMDEVICES)
    FIND_BY_NUMBER = $80
    ;; Notes which driver a device has: a <DriverBlock>.
    ;; Also: SCSICreateRefNumXref (IMDEVICES)
    NOTE_DRIVER = $85
    ;; Forgets a device's driver: a <DriverBlock>.
    ;; Also: SCSIRemoveRefNumXref (IMDEVICES)
    FORGET_DRIVER = $87
.endenum

;; Which device it is, as offsets into a long: *Devices*' DeviceIdent.
.enum DeviceIdentity
    ;; Not used by the SCSI Manager. <StartDriver> has its own bits here, such as <IDENTITY_BIT>.
    FLAGS = 0
    ;; The bus's number.
    BUS = 1
    ;; The SCSI ID.
    NUMBER = 2
    ;; The logical unit.
    UNIT = 3
.endenum

;; The parameter block of <ScsiFunction::TRANSFER>, as offsets. What follows <TransferBlock::PARTS> is mostly
;; the SCSI Manager's own, and as long as <BusBlock::TRANSFER_BLOCK_BYTES> says.
.enum TransferBlock
    ;; What the data's bytes go to or come from.
    ;; Also: scsiDataPtr (IMDEVICES)
    BUFFER = $28
    ;; How many bytes of data there are.
    ;; Also: scsiDataLength (IMDEVICES)
    BYTES = $2C
    ;; Where the SCSI Manager puts what the disk reports when it couldn't do a command.
    ;; Also: scsiSensePtr (IMDEVICES)
    REPORT = $30
    ;; How many bytes that has room for: a byte.
    ;; Also: scsiSenseLength (IMDEVICES)
    REPORT_BYTES = $34
    ;; How many bytes the command has: a byte.
    ;; Also: scsiCDBLength (IMDEVICES)
    COMMAND_BYTES = $35
    ;; The command's status: a byte.
    ;; Also: scsiSCSIstatus (IMDEVICES)
    STATUS = $3C
    ;; The result's flags, with <REPORT_VALID>: a word.
    ;; Also: scsiResultFlags (IMDEVICES)
    RESULT_FLAGS = $24
    ;; The command.
    ;; Also: scsiCDB (IMDEVICES)
    COMMAND = $44
    ;; More of how to do it: a word of bits such as <NO_PARITY_CHECK>.
    ;; Also: scsiIOFlags (IMDEVICES)
    MORE_FLAGS = $5E
    ;; What <TransferBlock::BUFFER> is: a byte, 0 for an address.
    ;; Also: scsiDataType (IMDEVICES)
    DATA_KIND = $66
    ;; How the bytes go: a byte, 0 for blindly and 1 with a wait for each.
    ;; Also: scsiTransferType (IMDEVICES)
    KIND = $67
    ;; For a blind transfer, after how many bytes to wait for the disk: words, one after the other up to a 0, and then
    ;; from the first again.
    ;; Also: scsiHandshake (IMDEVICES)
    PARTS = $70
.endenum

;; Of <ActionBlock::FLAGS>, the bytes come from the device.
;; Also: scsiDirectionIn (IMDEVICES)
DIRECTION_IN = 1 << 30

;; Of <ActionBlock::FLAGS>, the bytes go to the device.
;; Also: scsiDirectionOut (IMDEVICES)
DIRECTION_OUT = 1 << 31

;; Of <ActionBlock::FLAGS>, agrees with the device on SCSI's synchronous transfer.
;; Also: scsiInitiateSyncData (IMDEVICES)
ASK_SYNCHRONOUS = 1 << 22

;; Of <ActionBlock::FLAGS>, an error doesn't hold back the requests that wait for the device.
;; Also: scsiSIMQNoFreeze (IMDEVICES)
GO_ON_AFTER_ERROR = 1 << 18

;; Of <ActionBlock::FLAGS>, a bit that the documents don't have.
SETTING_FLAG = 1 << 2

;; Of <TransferBlock::MORE_FLAGS>, doesn't check the bytes' parity.
;; Also: scsiNoParityCheck (IMDEVICES)
NO_PARITY_CHECK = $0002

;; Of <TransferBlock::MORE_FLAGS>, agrees on the transfer again before a report is read.
;; Also: scsiRenegotiateSense (IMDEVICES)
AGREE_FOR_REPORT = $0100

;; Of <TransferBlock::MORE_FLAGS>, a bit that the documents don't have.
OTHER_FLAG = $0200

;; Of <TransferBlock::RESULT_FLAGS>, <TransferBlock::REPORT> has what the disk reported.
;; Also: scsiAutosenseValid (IMDEVICES)
REPORT_VALID = $0002

;; The parameter block of <ScsiFunction::GET_BUS>, as offsets.
.enum BusBlock
    ;; How many bytes a <TransferBlock> has for this bus: a word.
    ;; Also: scsiIOpbSize (IMDEVICES)
    TRANSFER_BLOCK_BYTES = $2C
    ;; What the bus can do: a long, with <FAST_BUS>.
    ;; Also: scsiFeatureFlags (IMDEVICES)
    FEATURES = $30
    ;; The version of the bus's software: a byte, <SCSI_MANAGER_VERSION>.
    ;; Also: scsiVersionNumber (IMDEVICES)
    VERSION = $34
    ;; The bus's highest number: a byte.
    ;; Also: scsiHiBusID (IMDEVICES)
    HIGHEST_BUS = $44
    ;; Which bits of <ActionBlock::FLAGS> the bus takes.
    ;; Also: scsiFlagsSupported (IMDEVICES)
    FLAGS = $4C
    ;; Which bits of <TransferBlock::MORE_FLAGS> the bus takes: a word.
    ;; Also: scsiIOFlagsSupported (IMDEVICES)
    MORE_FLAGS = $50
    ;; The slot of the bus's card: a byte.
    ;; Also: scsiHBAslotNumber (IMDEVICES)
    SLOT = $A5
    ;; The number of the slot's resource: a word.
    ;; Also: scsiSIMsRsrcID (IMDEVICES)
    SLOT_RESOURCE = $A6
    ;; How many bytes the block has.
    SIZE = $AC
.endenum

;; Of <BusBlock::FEATURES>, the bus has fast SCSI.
;; Also: scsiBusFastSCSI (IMDEVICES)
FAST_BUS = $0002

;; What <BusBlock::VERSION> has to be: 43.
;; Also: scsiVERSION (IMDEVICES)
SCSI_MANAGER_VERSION = 43

;; The parameter block of <ScsiFunction::FIND_BY_NUMBER>, as offsets.
.enum OldNumberBlock
    ;; The SCSI ID that the device has for the original SCSI Manager: a word.
    ;; Also: scsiOldCallID (IMDEVICES)
    NUMBER = $24
    ;; Other than 0 if there is one, and <ActionBlock::DEVICE> then has which: a byte.
    ;; Also: scsiExists (IMDEVICES)
    EXISTS = $26
    ;; How many bytes the block has.
    SIZE = $28
.endenum

;; The parameter block of <ScsiFunction::NOTE_DRIVER> and <ScsiFunction::FORGET_DRIVER>, as offsets.
.enum DriverBlock
    ;; The driver's reference number: a word.
    ;; Also: scsiDriver (IMDEVICES)
    DRIVER = $24
    ;; How many bytes the block has.
    SIZE = $2C
.endenum

; SCSI's commands and what a disk answers. The *Apple SCSI Development Package* has them for Apple's disks.

;; Reads what went wrong with the last command, in 6 bytes: REQUEST SENSE.
COMMAND_REPORT = $03

;; Gives blocks of a disk that have gone bad another place, in 6 bytes: REASSIGN BLOCKS.
COMMAND_REASSIGN = $07

;; Reads blocks, in 10 bytes.
COMMAND_READ = $28

;; Writes blocks, in 10 bytes.
COMMAND_WRITE = $2A

;; Where <COMMAND_REPORT> has how many bytes it asks for.
SHORT_COMMAND_COUNT = 4

;; How many bytes a short and a long command have.
SHORT_COMMAND_BYTES = 6
LONG_COMMAND_BYTES = 10

;; A long command's bytes, as offsets.
.enum LongCommand
    ;; What to do.
    OPERATION = 0
    ;; The logical unit, which is 0 here.
    UNIT = 1
    ;; The first block: a long, high byte first. It is at an even address.
    BLOCK = 2
    ;; Not used.
    UNUSED = 6
    ;; How many blocks: two bytes, high one first, at an odd address.
    BLOCKS = 7
    ;; Always 0.
    CONTROL = 9
.endenum

;; A command's status when the disk has something to report.
CHECK_STATUS = 2

;; What the disk reports, as offsets.
.enum Report
    ;; The kind of report, with <REPORT_HAS_BLOCK>.
    KIND = 0
    ;; What it is: the low four bits are one of <ReportKey>.
    KEY = 2
    ;; The block that it is about: a long at an odd address.
    BLOCK = 3
    ;; How many bytes the driver asks for.
    SIZE = 16
.endenum

;; Of <Report::KIND>, <Report::BLOCK> has a block.
REPORT_HAS_BLOCK = $80

;; Of <Report::KEY>, the bits of a <ReportKey>.
REPORT_KEY_BITS = $0F

;; What a disk reports: <Report::KEY>. SCSI calls it the sense key.
.enum ReportKey
    ;; The command was done, but only after the disk put an error right.
    RECOVERED = 1
    ;; The bytes on the disk are bad.
    BAD_BYTES = 3
    ;; The disk's hardware failed.
    HARDWARE = 4
    ;; The disk was started or reset since the last command.
    ATTENTION = 6
.endenum

;; The list of <COMMAND_REASSIGN>, as offsets.
.enum ReassignList
    ;; Not used: two bytes.
    UNUSED = 0
    ;; How many bytes the blocks' numbers have: a word, high byte first.
    BYTES = 2
    ;; The first block's number: a long.
    BLOCK = 4
    ;; How many bytes a list for one block has.
    SIZE = 8
.endenum

;; The bytes of a disk's block, and how far to shift a number of blocks to get its bytes.
BLOCK_BYTES = 512
BLOCK_SHIFT = 9
