; retrocore: style=strict
;; Constants and names of the Memory Manager, the RAM disk and the Memory Peeker.

; The machine.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FF0000

;; The bank of the Memory Manager's own memory.
MEMORY_BANK = $E10000

; A handle: 20 bytes. A program has the handle's address, and finds the block's address there.

;; The bytes of a handle.
HANDLE_BYTES = 20

;; A handle's offset of the attributes. The block's address is before them, or 0 for an empty handle.
HandleAttributes = 4

;; The offset of the owner.
HandleOwner = 6

;; The offset of the block's size, 4 bytes.
HandleSize = 8

;; The offset of the address of the handle before it in its list, or 0.
HandlePrevious = 12

;; The offset of the address of the one after it, or 0. The used list goes from the lowest block to the highest.
HandleNext = 16

; The attributes of a block.

;; The block is locked: it is not moved or purged.
ATTRIBUTE_LOCKED = %1000000000000000

;; The block is never moved.
ATTRIBUTE_FIXED = %0100000000000000

;; The block is a table of handles. Apple's documents have the bit as reserved.
ATTRIBUTE_TABLE = %0001000000000000

;; The purge level: 0 for a block that is not purged, and 3 for one that goes first.
ATTRIBUTE_PURGE_LEVEL = %0000001100000000

;; The block cannot have the memory that the screens use.
ATTRIBUTE_NO_SPECIAL = %0000000000001000

;; The block starts at a page.
ATTRIBUTE_PAGE = %0000000000000100

;; The block has a fixed address.
ATTRIBUTE_ADDRESS = %0000000000000010

;; The block has a fixed bank.
ATTRIBUTE_BANK = %0000000000000001

;; The attributes that a block of 0 bytes cannot have.
ATTRIBUTES_PLACED = ATTRIBUTE_LOCKED | ATTRIBUTE_FIXED | ATTRIBUTE_ADDRESS | ATTRIBUTE_BANK

; The owner of a block, which the Toolbox's functions call its user ID.

;; The type of the owner. 0 is the system's.
OWNER_TYPE = $F000

;; The number that a program can choose for a part of its blocks.
OWNER_AUXILIARY = $0F00

;; The owner's number.
OWNER_NUMBER = $00FF

;; The type with the auxiliary number: 0 for the blocks that stay after a reset.
OWNER_NUMBER_HIGH = $FF00

;; The owner of a handle in a table that nobody has, and of the tables themselves.
OWNER_NONE = $00FF

;; The RAM disk's.
OWNER_RAM_DISK = 1

; The errors.

;; There is no room for the block. <ResetMemoryManager> gives it for lists that are not good.
MEMORY_ERROR_NO_ROOM = $0201

;; The handle has no block.
MEMORY_ERROR_EMPTY = $0202

;; The handle has a block already.
MEMORY_ERROR_NOT_EMPTY = $0203

;; The block is locked, or cannot move.
MEMORY_ERROR_LOCKED = $0204

;; The block's purge level is 0.
MEMORY_ERROR_NOT_PURGEABLE = $0205

;; The handle is not valid.
MEMORY_ERROR_HANDLE = $0206

;; The owner is not valid.
MEMORY_ERROR_OWNER = $0207

;; The attributes do not fit the function.
MEMORY_ERROR_ATTRIBUTES = $0208

; The page zero of a call, which <EnterCall> makes on the stack.

;; The bytes of the page. The compaction has a page like it of its own.
PAGE_BYTES = $24

;; The function's error, or 0.
CallError = $01

;; The page's copy of a handle, in the same order: the block's address.
BlockAddress = $03

;; Its attributes.
BlockAttributes = $07

;; Its owner.
BlockOwner = $09

;; Its size.
BlockSize = $0B

;; The handle of the block below a gap. It is in the place of the copy's previous handle.
LowerHandle = $0F

;; The handle of the block above it, in the place of the copy's next handle.
UpperHandle = $13

;; The handle that a function works on.
WorkHandle = $17

;; The start of a gap between two blocks, and then the place for a block there.
GapStart = $1B

;; The end of the gap.
GapEnd = $1F

;; The step of <MakeRoom>, from 1.
PurgePass = $23

;; The step after those that purge.
PURGE_PASSES = 5

;; The bytes of the function's arguments.
ArgumentSize = $25

;; The return addresses of the dispatcher and of the program, 3 bytes each.
ReturnAddresses = $27

;; The function's arguments, the last one first, and after them the place for its result.
CallArguments = $2D

;; The bits of an owner that count, for <FindOwned>. It takes the place of the owner that the program gave.
OwnerMask = $2D

; The same page for <MoveBytes>.

;; The address of the bytes to copy.
MoveSource = $03

;; Where they go.
MoveTarget = $07

;; How many are left, 4 bytes.
MoveSize = $0B

;; The bytes less one that one instruction copies.
MoveCount = $13

; The same page for <PurgeRegion>.

;; The handle that it looks at.
ScanHandle = $1B

;; The bytes that are still needed. It is below 0 when there are enough.
BytesNeeded = $1F

; The memory in bank $E1.

;; Bit 15: whether the lists were made since the machine came on.
MemoryReady = $E115FE

;; The first handle with a block: the first of <StaticHandles>.
UsedList = $E11600

;; The first empty handle.
PurgeList = $E11604

;; The first handle that nobody has.
FreeList = $E11608

;; The marker above the free memory of bank 0. The blocks of <Markers> are in the used list like others.
Bank0Marker = $E1160C

;; The marker above the free memory of bank 1.
Bank1Marker = $E11610

;; The marker above the free memory of the banks from 2 up: the banks without RAM.
TopMarker = $E11614

;; The marker above the free memory of bank $E1. The one of bank $E0 is before it.
LastMarker = $E1161C

;; The bank after the last one below $80 that has RAM.
TopBank = $E11624

;; The blocks of the RAM disk, or 0 when there is none.
RamDiskBlocks = $E11640

;; The bytes of memory that it has, 4 bytes.
RamDiskBytes = $E11642

;; The address of its first handle. The others come after it.
RamDiskHandles = $E11646

;; Bit 15: whether it has a directory.
RamDiskFormatted = $E1164A

;; Jumps to the Memory Manager's routines, 4 bytes each, which its own code uses too. A patch can change them.
MemoryVectors = $E11680

;; The jump to <EnterCall>.
EnterVector = $E11688

;; The jump to <LeaveCall>.
LeaveVector = $E1168C

;; The jump to <FindRoom>.
FindRoomVector = $E11690

;; The jump to <FitInGap>.
FitInGapVector = $E11694

;; The jump to <AllocateBlock>.
AllocateBlockVector = $E11698

;; The jump to <TakeFreeHandle>.
TakeFreeHandleVector = $E1169C

;; The jump to <MakeHandleTable>.
MakeHandleTableVector = $E116A0

;; The jump to <MoveBytes>.
MoveBytesVector = $E116A4

;; The jump to <MakeRoom>.
MakeRoomVector = $E116A8

;; The jump to <CompactRegion>.
CompactRegionVector = $E116AC

;; The jump to <PurgeRegion>.
PurgeRegionVector = $E116B0

;; A jump that a program can change: a routine that frees memory when purging did not. Returns with the carry set when
;; it did. A has the pass.
NoRoomVector = $E116B4

;; The jump to <KeepSystemBlocks>.
KeepSystemBlocksVector = $E116B8

;; The handles that are there from the start. The first six have the blocks of <Markers>.
StaticHandles = $E11700

;; The count of <StaticHandles>.
STATIC_HANDLES = 51

;; The end of their four pages.
StaticHandlesEnd = $E11B00

; Numbers.

;; The start of the block of the marker <LastMarker>.
LAST_MARKER_START = $E1C000

;; The handles that a new table has besides its own.
NEW_HANDLES = 50

;; The version of the tool set.
MEMORY_VERSION = $0200

;; The opcode of RTL.
RTL_OPCODE = $6B

;; The opcode of MVP, which copies from the last byte down.
MVP_OPCODE = $44

;; The opcode of MVN, which copies from the first byte up.
MVN_OPCODE = $54

; The RAM disk.

;; The bytes that a handle of the RAM disk has.
RAM_DISK_PART = $4000

;; The blocks there.
RAM_DISK_PART_BLOCKS = 32

;; The bytes of <RamDiskName>.
RAM_DISK_NAME_SIZE = 21

;; What comes before a new place in the directories. The place is the offset from the first block, and 0 is the end.
DIRECTORY_PLACE = $FEFE

;; The place of the count of blocks in ProDOS's directory, in block 2.
PRODOS_BLOCK_COUNT = $0429

;; The place of ProDOS's bit map, block 6.
PRODOS_BIT_MAP = $0C00

;; The place of the count of blocks in Pascal's directory, in block 2.
PASCAL_BLOCK_COUNT = $040E

;; The status byte: a block device that can be read and written.
STATUS_BLOCK_DEVICE = %11101000

;; The bit of the status byte for a disk in the drive.
STATUS_ONLINE = %00010000

;; SmartPort's error for a control or status code that the RAM disk does not have.
ERROR_BAD_CONTROL = $21

;; SmartPort's error for a block that the disk does not have.
ERROR_BAD_BLOCK = $2D

;; Inherit: <Apple2gsSmartPort:ERROR_BAD_COMMAND>
ERROR_BAD_COMMAND = $01

;; Inherit: <Apple2gsSmartPort:ERROR_IO>
ERROR_IO = $27

;; Inherit: <Apple2gsSmartPort:ERROR_NO_DRIVE>
ERROR_NO_DRIVE = $28

;; Inherit: <Apple2gsSmartPort:COMMAND_EXTENDED>
COMMAND_EXTENDED = %01000000

;; Inherit: <Apple2gsSmartPort:COMMAND_INIT>
COMMAND_INIT = 5

;; Inherit: <Apple2gsSmartPort:COMMAND_COUNT>
COMMAND_COUNT = 10

;; Inherit: <Apple2gsSmartPort:BLOCK_SIZE>
BLOCK_SIZE = 512

;; Inherit: <Apple2gsSmartPort:BufferPointer>
BufferPointer = $42

;; Inherit: <Apple2gsSmartPort:Command>
Command = $45

;; Inherit: <Apple2gsSmartPort:DeviceParameters>
DeviceParameters = $48

;; Inherit: <Apple2gsSmartPort:PacketStatus>
PacketStatus = $50

; The Memory Peeker's page zero.

;; The number of the handle, from 1.
PeekCount = $80

;; The handle.
PeekHandle = $82

;; A copy of its 20 bytes.
PeekRecord = $85

;; The free bytes after its block.
PeekGap = $99

;; The total of the free bytes.
PeekTotal = $9D

;; The line: the count of characters, and then the characters.
PeekLine = $A1

; The Toolbox's functions that it calls.

;; <SetOutGlobals>, in the Text Tool Set: sets the bits that the characters keep, and those that they get.
TOOL_SET_OUTPUT_MASKS = $0A0C

;; <GetOutGlobals>: gets them.
TOOL_GET_OUTPUT_MASKS = $0D0C

;; <SetOutputDevice>: sets the type of the output device and its slot.
TOOL_SET_OUTPUT_DEVICE = $100C

;; <GetOutputDevice>: gets them.
TOOL_GET_OUTPUT_DEVICE = $130C

;; <InitTextDev>: starts the input device for 0, and the output device for 1.
TOOL_START_TEXT_DEVICE = $150C

;; <WriteLine>: writes a string with its count of characters first, and a carriage return.
TOOL_WRITE_LINE = $1A0C

;; <ReadChar>: waits for a character, and shows it for 1.
TOOL_READ_CHARACTER = $220C

;; Inherit: <Apple2gsFunctions:TOOL_INSTALL_CDA>
TOOL_INSTALL_CDA = $0F05

; The rest of the firmware.

;; Inherit: <Apple2gsFunctions:InterruptDepth>
InterruptDepth = $E100CB

;; Inherit: <Apple2gsFunctions:IncrementBusyVector>
IncrementBusyVector = $E10064

;; Inherit: <Apple2gsFunctions:DecrementBusyVector>
DecrementBusyVector = $E10068

;; Inherit: <Apple2gsFunctions:SettingRamDiskMinimum>
SettingRamDiskMinimum = $E102F6

;; Inherit: <Apple2gsFunctions:PRODOS_ENTRY>
PRODOS_ENTRY = $BF00
