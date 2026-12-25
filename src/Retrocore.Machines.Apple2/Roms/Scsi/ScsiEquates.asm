; retrocore: style=strict
;; THE APPLE II SCSI CARD'S PORTS, MEMORY AND VALUES
;;
;; What the sixteen banks of the firmware share: the card's ports, where its RAM keeps what the banks hand each other,
;; the page zero bytes it borrows, and the values of SCSI and SmartPort. <ScsiProDos.asm> tells how the banks fit
;; together. The names are the SDK's own; the chip's registers are described in the 5380's data sheet.

; The card's ports. Each is at $C080 plus the slot times 16; <SlotOffset>, which the firmware keeps in Y, is $80 plus
; the slot times 16, so they are written from $C000 with an index.

;; The 5380's data register: what is on the bus when read, what the chip puts there when written.
ScsiData = $C000

;; The 5380's initiator command register, which drives the bus's lines: the `ICR_` values.
InitiatorCommand = $C001

;; The 5380's mode register: the `MODE_` values.
ChipMode = $C002

;; The 5380's target command register: the phase the chip expects, a `PHASE_` value divided by 4.
TargetCommand = $C003

;; Read, the state of the bus's lines: the `BUS_` values. Written, the IDs that may select the card.
BusStatus = $C004

;; Read, the 5380's bus and status register: `CHIP_PHASE_MATCH`. Written, starts a DMA transfer to the target.
ChipStatus = $C005

;; Written, starts a DMA transfer from the target.
StartReceiving = $C007

;; A byte of data, moved with the 5380's DMA acknowledge.
DmaData = $C008

;; The card's own SCSI ID, as a bit, from the switches on the card.
OwnId = $C009

;; The bank latch: the ROM bank at $CC00 in bits 0-3, and the RAM bank at $C800 in bits 4-6.
BankLatch = $C00A

;; Any access resets the 5380.
ResetChip = $C00B

;; Not connected on this card; the firmware writes to it before a DMA transfer.
UnusedPort = $C00D

;; Bit 7 is the 5380's DMA request: it has a byte, or wants one.
DmaRequest = $C00E

;; What a transfer loop adds to <SlotOffset> for its index in X. A store with an index always reads an address first,
;; which would take a byte from the chip; with the base 9 lower and the index 9 higher, that read falls in the page
;; before, on memory that nothing minds.
INDEX_BIAS = 9

;; <InitiatorCommand>: puts the data register on the bus.
ICR_DATA = $01

;; <InitiatorCommand>: pulls SEL.
ICR_SELECT = $04

;; <InitiatorCommand>: pulls BSY.
ICR_BUSY = $08

;; <InitiatorCommand>: pulls ACK.
ICR_ACKNOWLEDGE = $10

;; <InitiatorCommand>, read: arbitration was lost.
ICR_LOST = $20

;; <InitiatorCommand>, read: arbitration is in progress.
ICR_ARBITRATING = $40

;; <InitiatorCommand>: pulls RST, which resets everything on the bus.
ICR_RESET = $80

;; <ChipMode>: arbitrates for the bus.
MODE_ARBITRATE = $01

;; <ChipMode>: moves the data with DMA requests.
MODE_DMA = $02

;; <BusStatus>: I/O, C/D and MSG, which give the bus's phase.
PHASE_MASK = $1C

;; The phase in which the target takes data.
PHASE_DATA_OUT = $00

;; The phase in which the target gives data.
PHASE_DATA_IN = $04

;; The phase in which the target takes the command.
PHASE_COMMAND = $08

;; The phase in which the target gives its status byte.
PHASE_STATUS = $0C

;; The phase in which the target gives its message byte.
PHASE_MESSAGE_IN = $1C

;; <BusStatus>: REQ, with which the target asks for a byte to move.
BUS_REQUEST = $20

;; <BusStatus>: BSY, the bus is in use.
BUS_BUSY = $40

;; <BusStatus> with BSY alone low: every other line reads as pulled where nothing on the bus gives it power.
BUS_UNPOWERED = $BF

;; <ChipStatus>: the bus is in the phase <TargetCommand> expects.
CHIP_PHASE_MATCH = $08

; Page zero, which the firmware saves in <SavedZeroPage> and puts back.

;; The first of the caller's page zero bytes $15-$1F, which the firmware keeps for the length of a call.
KeptPointers = $15

;; The volume's entry in <VolumeTable> or <DeviceTable>; at the start, the card's page.
EntryPointer = $19

;; Where <CallBank> finds a routine, and the control and status calls theirs.
JumpVector = $1B

;; Points to a SmartPort call's command byte, in the caller's code.
CallPointer = $1D

;; ProDOS's command: 0 status, 1 read, 2 write, 3 format.
ProDosCommand = $42

;; ProDOS's unit: the drive in bit 7 and the slot in bits 4-6.
ProDosUnit = $43

;; ProDOS's buffer.
ProDosBuffer = $44

;; The block's number: ProDOS's, or the firmware's own for the startup and the partition map.
BlockNumber = $46

;; A SmartPort call's parameter list, four bytes in an extended call.
ParameterPointer = $F6

;; Where the data goes or comes from, four bytes in an extended call.
BufferPointer = $FA

; The slots' and the IIgs's own bytes.

;; The 6502's stack.
Stack = $0100

;; The slot that has the shared ROM space, as $Cn. The firmware also puts an RTS here, to find its own slot.
MainSlot = $07F8

;; Where the boot block is loaded and started.
BootBlock = $0800

;; The IIgs's register that says which slots have their own card.
GsSlotRegister = $C02D

;; The IIgs's register that says what of the screen memory is shadowed.
GsShadowRegister = $C035

;; The IIgs's speed register; bit 7 is the fast speed.
GsSpeedRegister = $C036

;; <GsSpeedRegister>: the fast speed.
GS_FAST = $80

; The Monitor's and BASIC's routines that a startup without a disk uses.

;; Goes on with the startup scan at the next lower slot.
NextStartupSlot = $FABA

;; Shows the text screen, whole.
SetTextMode = $FB39

;; Clears the screen.
Home = $FC58

;; Writes the character in A.
CharacterOut = $FDED

;; Has the keyboard give the input.
SetKeyboard = $FE89

;; Has the screen take the output.
SetScreen = $FE93

;; Starts BASIC.
BasicColdStart = $E000

;; The cursor's line, for <Home> and <CharacterOut>.
CursorLine = $25

;; An RTS instruction.
RTS_OPCODE = $60

; The card's RAM, bank 0.

;; The unit the call is for: 0 for the card itself, else a volume's number from 1, which <FindUnit> replaces with the
;; place of its entry in <VolumeTable>, from 0. The same address in RAM bank 1 is the first of three hooks.
UnitNumber = $C800

;; How long is left, the byte that counts fastest.
Timer = $C801

;; How long is left, the middle byte; or the pages a transfer has left. Some loops count this byte slowest, and
;; <TimerHigh> before it.
TimerMiddle = $C802

;; How long is left, high byte.
TimerHigh = $C803

;; How <ReceiveData> and <SendData> move the data: a `TRANSFER_` value.
TransferMode = $C804

;; The disk's SCSI ID, as a bit.
TargetId = $C806

;; The bank of an extended call's buffer, while the card uses its own.
SavedBufferBank = $C807

;; <GsSpeedRegister>'s value, to put back.
SavedSpeed = $C808

;; <INITIALIZED> once the disks have been found.
InitState = $C809

;; Counts bytes or tries.
Counter = $C80A

;; The error the call ends with, or 0: an `ERROR_` value, or the disk's status byte.
ErrorCode = $C80B

;; The bank that calls, while <CallBank> works.
CallingBank = $C80C

;; How many bytes <CommandBlock> has: 6 or 10.
CommandLength = $C80D

;; The SCSI command, up to ten bytes: its code, then what the command wants.
CommandBlock = $C80E

;; The slot times 16, plus $80: the index of the card's ports.
SlotOffset = $C81A

;; A SmartPort call's command, without <CALL_EXTENDED>.
SmartPortCommand = $C81B

;; What is being called: 0 a SmartPort call, <CALL_EXTENDED> an extended one, <CALL_PRODOS> ProDOS's or the startup.
CallKind = $C81D

;; The status byte that ended the last SCSI command.
ScsiStatus = $C81E

;; The last byte that came by <ReceiveByte>.
ReceivedByte = $C81F

;; Set to $FF around the transfers by hand; nothing reads it.
UnusedFlag = $C820

;; The stack pointer as the firmware was called, for <Abort>.
SavedStack = $C821

;; A copy of the block size's high byte; nothing reads it.
UnusedBlockSize = $C822

;; How many volumes the card's status gives.
VolumeCount = $C823

;; The volume's first block on the disk, high byte first.
VolumeStart = $C824

;; The volume's size in blocks, high byte first.
VolumeSize = $C827

;; The block size to give a disk, high byte first.
NewBlockSize = $C82A

;; <BufferPointer>'s four bytes, while <InquireForEntry> uses it.
SavedBuffer = $C82C

;; How many tries the wait for the disk's answer has left.
SelectionTries = $C830

;; Up to seven volumes, a <VolumeEntry> each.
VolumeTable = $C831

;; <ParameterPointer> to <ParameterPointer>+7, kept for the caller.
SavedZeroPage = $C8A8

;; $15 to $1F, kept for the caller.
SavedZeroPage15 = $C8B0

;; $42 to $49, kept for the caller.
SavedZeroPage42 = $C8BC

;; The ID being tried, or a count of tries.
TryCount = $C8C6

;; The block number within the volume.
VolumeBlock = $C8C7

;; How many of the ten test reads failed.
FailedReads = $C8C9

;; <ParameterPointer> or <BufferPointer>, while something else uses it.
SavedPointer = $C8CA

;; The interleave a format asks for.
FormatInterleave = $C8CC

;; Counts the tries while the disk is busy.
BusyTries = $C8CD

;; How many entries the partition map has.
MapEntries = $C8CE

;; Whether a disk has what was looked for: a map, a ProDOS partition; or how many of these the map has.
MapFound = $C8CF

;; The disk's block size, high byte first.
BlockSize = $C8D0

;; A partition's size in blocks, four bytes, high byte first.
PartitionSize = $C8D2

;; The number of the partition map's entry being read.
MapEntry = $C8D6

;; <BufferPointer> or <ParameterPointer>, while a disk is looked at.
SavedScanPointer = $C8D7

;; How many ProDOS partitions the map has.
PartitionsFound = $C8D9

;; Counts the tries to reach a disk.
ReachTries = $C8DA

;; The block's number on the disk, low byte first.
DiskBlock = $C8DB

;; <BufferPointer>, while a disk is formatted or looked at.
SavedDiskPointer = $C8DF

;; <BlockNumber>, while a disk is looked at.
SavedBlockNumber = $C8E1

;; <STARTING_UP> while the card starts the computer.
StartupFlag = $C8E3

;; What the call returns in X, the low byte of how many bytes it moved.
ResultX = $C8E4

;; What the call returns in Y, the high byte of how many bytes it moved.
ResultY = $C8E5

;; The SmartPort command's number, while the disks are found.
SavedCommand = $C8E6

;; <TransferMode>, while a transfer uses another.
SavedMode = $C8E7

;; The SmartPort call's unit: <UnitNumber> before the entry's place replaces it.
CallUnit = $C8E8

;; <ParameterPointer>, while the disks are found.
SavedParameters = $C8E9

;; The stack pointer, while a transfer runs on the stack; or the tries of a wait.
SavedTransferStack = $C8ED

;; <BufferPointer> or <BlockNumber>, while a command uses it.
SavedCommandPointer = $C8EE

;; Counts the waits for REQ.
RequestTimer = $C8F0

;; Whether the computer is a IIgs: 1 or 0.
IsGs = $C8F3

;; How many disks answered.
DisksFound = $C8F4

;; The parameter list and the block list of the REASSIGN BLOCKS command; and each volume's timeout, kept while the disks
;; are found again.
WorkList = $C8F5

;; What REQUEST SENSE gave: +2 the sense key, +12 the sense code. Its first seven bytes are its own parameter list
;; first.
SenseData = $C901

;; The number of the block after a transfer's last, low byte first.
LastBlock = $C911

;; The volume's SmartPort status byte, while it is worked out.
StatusByte = $C915

;; The status byte that a status call gives.
GivenStatus = $C916

;; <CallKind>, while the disks are found again.
SavedCallKind = $C918

;; <TransferMode> or <EntryPointer>, while a command uses it.
SavedEntry = $C91F

;; <BufferPointer>'s high bytes, beside <SavedCommandPointer>.
SavedBufferHigh = $C921

;; <ParameterPointer>'s high bytes, beside <SavedPointer>.
SavedParametersHigh = $C925

;; The number of the disk's last block, high byte first. <WriteMapBlocks> copies the four bytes after it to block 0 too,
;; where `FinishDriverMap` clears them. A transfer keeps its own sizes here: <DivisionRest>, <Divisor> and
;; <TransferBlocks>.
Capacity = $C929

;; What is left of the bytes of a transfer after its whole blocks, low byte first. It and the names from
;; here to <VolumeBlockSize> are in <Capacity>'s bytes and the four after it.
DivisionRest = $C929

;; <TargetId>, while the disks are found again.
KeptTargetId = $C929

;; <UnitNumber>, while the disks are found again.
KeptUnit = $C92A

;; The block size a transfer's bytes are divided by, low byte first.
Divisor = $C92B

;; The bytes of a transfer, low byte first, which the division makes its blocks.
TransferBlocks = $C92D

;; What the look for volumes knows of a disk before it asks: the ID of the one whose block size is being changed, or the
;; device type of a CD-ROM drive.
ScanHint = $C92D

;; <CHANGING_SIZE> while a disk's block size is being changed.
ChangingFlag = $C92E

;; The volume's block size, high byte first.
VolumeBlockSize = $C92F

;; For each volume, a <DeviceEntry>: all but its first byte is the device information block that an extended call gives.
DeviceTable = $C931

;; How many bytes a SmartPort READ or WRITE asks for, low byte first.
ByteCount = $C9EE

;; How many bytes of the last page a transfer moved.
MovedBytes = $C9F1

;; How many pages a transfer moved.
MovedPages = $C9F2

;; The disk's SmartPort status byte for its kind: a `KIND_` value.
DeviceKind = $C9F3

;; <EntryPointer>, while the disk is asked what it is.
SavedDevicePointer = $C9F4

;; How long the volume's commands may take: the start of the timer's slowest byte.
CommandTimeout = $C9F6

;; <BufferPointer>, while the disks are found again.
SavedStatusBuffer = $C9F7

;; ProDOS's unit byte.
CallProDosUnit = $C9FD

;; <UnitNumber>, while the disks are found.
SavedUnit = $C9FE

;; A block, and what INQUIRY, MODE SENSE and MODE SELECT move.
BlockBuffer = $CA00

; Values of the bytes above.

;; <InitState>: the disks have been found.
INITIALIZED = $77

;; <InitState>: a disk that says it is busy is being waited for.
WAITING_BUSY = $76

;; <InitState>: the disks are being found again.
FINDING_AGAIN = $A5

;; <StartupFlag>: the card is starting the computer.
STARTING_UP = $55

;; <CallKind>: ProDOS's call.
CALL_PRODOS = $01

;; <CallKind> and the SmartPort command: the parameters have four-byte pointers.
CALL_EXTENDED = $40

;; <TransferMode>: a block, by DMA requests.
TRANSFER_BLOCK = 0

;; <TransferMode>: a block, by DMA requests, as fast as a IIgs goes.
TRANSFER_FAST = 1

;; <TransferMode>: by hand, with REQ and ACK; only routines that nothing calls use it.
TRANSFER_BY_HAND_2 = 2

;; <TransferMode>: as many bytes as the disk gives or takes, by hand, with REQ and ACK.
TRANSFER_BY_HAND = 3

;; The size of a <VolumeEntry>.
VOLUME_ENTRY_SIZE = .sizeof(VolumeEntry)

;; The size of a <DeviceEntry>.
DEVICE_ENTRY_SIZE = .sizeof(DeviceEntry)

;; An entry's first byte when it has a volume.
VOLUME_IN_USE = $86

;; <ChangingFlag> while a disk's block size is changed, so that finding the disks leaves the disk alone.
CHANGING_SIZE = $44

; The layouts of the tables, and of what a partitioned disk holds.

;; An entry of <VolumeTable>.
.struct VolumeEntry
    IN_USE .byte                    ;; <VOLUME_IN_USE>, or 0.
    SIZE .res 4                     ;; The volume's size in blocks, high byte first.
    UNUSED .res 2                   ;; Nothing uses these.
    BLOCK_SIZE .res 2               ;; The size of a block, high byte first.
    ALSO_UNUSED .byte               ;; Nor this.
    FIRST_BLOCK .res 3              ;; The volume's first block on the disk, high byte first.
    TARGET .byte                    ;; The disk's ID, as a bit.
    TIMEOUT .byte                   ;; How long its commands may take.
    LAST .res 2                     ;; Nothing uses these.
.endstruct

;; How long a device's name may be.
NAME_SIZE = 16

;; An entry of <DeviceTable>.
.struct DeviceEntry
    IN_USE .byte                    ;; <VOLUME_IN_USE>, or 0.
    STATUS .byte                    ;; The status byte.
    SIZE .res 4                     ;; The volume's size in blocks, low byte first.
    NAME_LENGTH .byte               ;; How long the name is.
    NAME .res NAME_SIZE             ;; The name.
    TYPE .byte                      ;; SmartPort's device type.
    SUBTYPE .byte                   ;; Its subtype.
    VERSION .res 2                  ;; The version, low byte first.
.endstruct

;; The start of an entry of Apple's partition map. Its numbers have the high byte first.
.struct MapEntry
    SIGNATURE .res 4                ;; `PM`, and two bytes that are 0.
    MAP_BLOCKS .res 4               ;; How many blocks the map has.
    FIRST_BLOCK .res 4              ;; The partition's first block.
    BLOCKS .res 4                   ;; How many blocks it has.
    NAME .res 32                    ;; Its name.
    TYPE .res 32                    ;; What it is for.
    DATA_START .res 4               ;; Where in the partition its data starts.
    DATA_BLOCKS .res 4              ;; How many blocks of data it has.
    STATUS .res 4                   ;; Whether it can be used, read and written.
.endstruct

;; The time that a disk's commands have, in <VolumeEntry::TIMEOUT>, unless <LONG_TIMEOUT> or a control code says
;; otherwise.
DEFAULT_TIMEOUT = 12

;; The time for a disk that can be taken from its drive.
LONG_TIMEOUT = 53

;; How long the commands with a four-byte block number are.
LONG_COMMAND = 10

;; How many bytes the firmware asks of REQUEST SENSE; bank 10 asks for 13.
SENSE_SIZE = 28

;; Where in its answer the reason is, the additional sense code.
SENSE_CODE = 12

;; <SENSE_CODE>: the disk may have been changed.
SENSE_CHANGED = $28

;; <SENSE_CODE>: the drive has no disk in it, as Apple's drives tell it.
SENSE_NO_DISK = $B0

;; <SENSE_CODE>: the drive isn't ready yet, as Apple's CD-ROM drive tells it.
SENSE_WAIT = $B7

;; <DeviceEntry::TYPE>: SmartPort's type for any SCSI device.
DEVICE_SCSI = 3

;; <DeviceEntry::TYPE>: a CD-ROM drive.
DEVICE_CD_ROM = 5

;; <DeviceEntry::TYPE>: a tape drive. The firmware also gives it to a disk that can be taken from its drive.
DEVICE_TAPE = 6

;; <DeviceEntry::TYPE>: a hard disk.
DEVICE_HARD_DISK = 7

;; <DeviceEntry::TYPE>: a scanner.
DEVICE_SCANNER = 8

;; <DeviceEntry::TYPE>: a printer.
DEVICE_PRINTER = 9

;; <DeviceEntry::SUBTYPE>: gives extended calls ($80) and tells when the disk was changed ($40).
SUBTYPE_CHANGEABLE = $C0

;; <DeviceEntry::SUBTYPE>: gives extended calls ($80), and the disk can't be changed ($20).
SUBTYPE_FIXED = $A0

;; A IIgs's <GsSpeedRegister>, slow.
GS_SLOW = $0F

;; What the test for a IIgs writes to <GsSlotRegister>, and reads back from one.
GS_TEST = $54

;; Where on a disk that the firmware formats the first partition starts, behind the driver map and the partition map.
FIRST_PARTITION = 64

;; <BlockBuffer>'s second byte in INQUIRY's answer: the disk can be taken from its drive.
INQUIRY_REMOVABLE = $80

;; The opcode of `sta [BufferPointer],y`, which takes the place of the store in a loop copied to the stack.
STORE_LONG_OPCODE = $97

; The kinds of disk, as SmartPort's status byte gives them: $80 it has blocks, $40 it can be written, $20 read, $10 it
; is there, $08 it can be formatted, $04 it is write-protected.

;; A hard disk.
KIND_DISK = $F8

;; A tape drive.
KIND_TAPE = $78

;; A printer.
KIND_PRINTER = $58

;; A disk that can be written once.
KIND_WRITE_ONCE = $F0

;; A CD-ROM drive.
KIND_CD_ROM = $B4

;; A scanner.
KIND_SCANNER = $38

;; <DeviceKind>: the device has blocks.
KIND_HAS_BLOCKS = $80

;; The status byte: the device is there.
STATUS_ONLINE = $10

;; The status byte: write-protected.
STATUS_PROTECTED = $04

;; The status byte: the disk was changed.
STATUS_CHANGED = $01

; The errors of ProDOS and SmartPort.

;; There is no such unit.
ERROR_BAD_UNIT = $11

;; There is no such status or control code.
ERROR_BAD_CONTROL = $21

;; The parameters are wrong.
ERROR_BAD_PARAMETER = $22

;; Input or output failed.
ERROR_IO = $27

;; There is no such device.
ERROR_NO_DEVICE = $28

;; The disk is write-protected.
ERROR_PROTECTED = $2B

;; There is no such block.
ERROR_BAD_BLOCK = $2D

;; The disk was changed.
ERROR_CHANGED = $2E

;; The device is there but not ready.
ERROR_OFFLINE = $2F

;; The SCSI status byte of a disk that has something to say about the command: CHECK CONDITION.
SCSI_CHECK = $02

;; The SCSI status byte of a busy disk.
SCSI_BUSY = $08

; The SCSI commands.

;; Is the disk ready.
TEST_UNIT_READY = $00

;; Moves the heads to the start.
REZERO_UNIT = $01

;; What went wrong with the last command.
REQUEST_SENSE = $03

;; Formats the disk.
FORMAT_UNIT = $04

;; Puts other blocks in the place of bad ones.
REASSIGN_BLOCKS = $07

;; Reads blocks.
READ_BLOCKS = $08

;; Writes blocks.
WRITE_BLOCKS = $0A

;; What the device is.
INQUIRE = $12

;; Changes the device's settings.
MODE_SELECT = $15

;; Keeps the device for this computer.
RESERVE_UNIT = $16

;; Gives a kept device up.
RELEASE_UNIT = $17

;; Reads the device's settings.
MODE_SENSE = $1A

;; Starts or stops the device.
START_STOP_UNIT = $1B

;; Reads the results of a test.
RECEIVE_DIAGNOSTIC = $1C

;; Has the device test itself.
SEND_DIAGNOSTIC = $1D

;; Locks the disk in the drive, or lets it go.
PREVENT_REMOVAL = $1E

;; How many blocks the disk has, and their size.
READ_CAPACITY = $25

;; Moves the heads to a block.
SEEK_LONG = $2B

;; Has the disk check its blocks.
VERIFY_BLOCKS = $2F

;; Reads the list of bad blocks.
READ_DEFECTS = $37

;; AppleCD: ejects the disc.
CD_EJECT = $C0

;; AppleCD: reads the table of contents.
CD_READ_CONTENTS = $C1

;; AppleCD: reads where the disc is playing.
CD_READ_SUBCODE = $C2

;; AppleCD: reads a block's header.
CD_READ_HEADER = $C3

;; AppleCD: finds a track to play.
CD_FIND_TRACK = $C8

;; AppleCD: plays.
CD_PLAY = $C9

;; AppleCD: pauses, or goes on.
CD_PAUSE = $CA

;; AppleCD: sets where to stop playing.
CD_STOP = $CB

;; AppleCD: how the playing goes.
CD_AUDIO_STATUS = $CC

;; AppleCD: plays fast, forward or back.
CD_SCAN = $CD
