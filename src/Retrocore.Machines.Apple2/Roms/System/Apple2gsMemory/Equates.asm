; retrocore: style=strict
;; Constants and names of the Memory Manager, the RAM disk and the Memory Peeker.

; The machine.

.if ROM_VERSION = 3
;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FC0000
.else
;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FF0000
.endif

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

;; The owner of a handle in a table that nobody has, and after ROM 00 of the tables themselves.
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
.if ROM_VERSION = 3

;; The queue of <RoomRoutines> is damaged. The machine stops with it.
MEMORY_ERROR_QUEUE = $0209
.endif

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

.if ROM_VERSION = 3
;; The step after those that purge.
PURGE_PASSES = 6
.else
;; The step after those that purge.
PURGE_PASSES = 5
.endif

.if ROM_VERSION = 3
;; The first step that purges: the level 3.
FIRST_PURGE_PASS = 3
.else
;; The first step that purges: the level 3.
FIRST_PURGE_PASS = 2
.endif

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

.if ROM_VERSION = 3
; The page zero of <AskRoomRoutines>, on its stack: the page that it keeps, and then these.

;; Whether the memory was purged before: 0 the first time that the routines are asked, and 1 the second. It starts with
;; the pass.
RoomStage = $03

;; The bytes that the new block needs.
RoomNeeded = $05

;; The address of a routine's header.
RoomHeader = $09

;; The bytes that the routines gave free.
RoomFreed = $0D

; A routine's header, which its code comes after.

;; The offset of the header's signature. The address of the next header, or 0, is at the start.
RoomHeaderSignature = 6

;; The signature.
ROOM_SIGNATURE = $A55A

;; The bytes of the header.
ROOM_HEADER_BYTES = 8

; The page zero of <GetAvailableMemory>, on its stack.

;; The handle.
CountHandle = $01

;; The result, after the kept page and two return addresses: the bytes of the blocks that stay, and then what they
;; leave.
CountResult = $0D
.endif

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

.if ROM_VERSION = 0
;; The marker above the free memory of the banks from 2 up: the banks without RAM.
TopMarker = $E11610

;; The marker above the free memory of bank $E1.
LastMarker = $E11614

;; The bank after the last one below $80 that has RAM.
TopBank = $E1161A

;; The count of the addresses in <FirstLists>.
FIRST_LISTS = 6
.else
;; The marker above the free memory of bank 1.
Bank1Marker = $E11610

;; The marker above the free memory of the banks from 2 up: the banks without RAM.
TopMarker = $E11614

;; The marker above the free memory of bank $E1. The one of bank $E0 is before it.
LastMarker = $E1161C

;; The bank after the last one below $80 that has RAM.
TopBank = $E11624

;; The count of the addresses in <FirstLists>.
FIRST_LISTS = 8
.endif

.if ROM_VERSION = 3
;; The handle that the last search from below gave a place to, or 0. Only <LeavePlaces> reads it.
LastFixedPlace = $E11628

;; The handle that the last search from above gave a place to, or 0: <FindRoom> goes on from there.
LastMovablePlace = $E1162C

;; A count of the searches of <FindRoom>, 4 bytes, which nothing in the ROM reads.
SearchCount = $E11630

;; A count of those that found a place from <LastMovablePlace>, 4 bytes, which nothing in the ROM reads.
QuickSearchCount = $E11634

;; The header of the first routine that can free memory for others, or 0: Apple's out-of-memory queue.
RoomRoutines = $E11638
.endif

;; The blocks of the RAM disk, or 0 when there is none.
RamDiskBlocks = $E11640

;; The bytes of memory that it has, 4 bytes.
RamDiskBytes = $E11642

;; The address of its first handle. In ROM 00 and ROM 01 the others come after it, and in ROM 03 there is no other.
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

;; A jump that a program can change: a routine that frees memory when purging did not, and in ROM 03 before that too.
;; Returns with the carry set when it did. A has the pass in ROM 00 and ROM 01, and ROM 03's routine takes it from
;; <PurgePass>.
NoRoomVector = $E116B4

;; The jump to <KeepSystemBlocks>.
KeepSystemBlocksVector = $E116B8

;; The handles that are there from the start. The first six have the blocks of <Markers>.
StaticHandles = $E11700

;; The count of <StaticHandles>.
STATIC_HANDLES = 51

.if ROM_VERSION = 3
;; <MakeBlock> writes the new handle here, in the ROM, where a write does nothing.
MadeHandleMark = $FEFFFC

;; <DiscardBlock> writes the old handle here, in the same way.
DiscardedHandleMark = $FEFFF8
.endif

;; The end of the four pages of <StaticHandles>.
StaticHandlesEnd = $E11B00

; Numbers.

;; The start of the block of the marker <LastMarker>.
LAST_MARKER_START = $E1C000

;; The handles that a new table has besides its own.
NEW_HANDLES = 50

.if ROM_VERSION = 3
;; The version of the tool set.
MEMORY_VERSION = $0300
.elseif ROM_VERSION = 0
;; The version of the tool set.
MEMORY_VERSION = $0100
.else
;; The version of the tool set.
MEMORY_VERSION = $0200
.endif

;; The opcode of RTL.
RTL_OPCODE = $6B

;; The opcode of MVP, which copies from the last byte down.
MVP_OPCODE = $44

;; The opcode of MVN, which copies from the first byte up.
MVN_OPCODE = $54

; The RAM disk.

;; The bytes that a handle of the RAM disk has in ROM 00 and ROM 01.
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

;; The commands that the RAM disk has a routine for, 0 to 9.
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

.if ROM_VERSION = 3
;; The number of the handle, from 1.
PeekCount = $90
.else
;; The number of the handle, from 1.
PeekCount = $80
.endif

.if ROM_VERSION = 3
;; The handle.
PeekHandle = $92
.else
;; The handle.
PeekHandle = $82
.endif

.if ROM_VERSION = 3
;; A copy of its 20 bytes.
PeekRecord = $95
.else
;; A copy of its 20 bytes.
PeekRecord = $85
.endif

.if ROM_VERSION = 3
;; The free bytes after its block.
PeekGap = $A9
.else
;; The free bytes after its block.
PeekGap = $99
.endif

.if ROM_VERSION = 3
;; The total of the free bytes.
PeekTotal = $AD
.else
;; The total of the free bytes.
PeekTotal = $9D
.endif

.if ROM_VERSION = 3
;; The line: the count of characters, and then the characters.
PeekLine = $B1
.else
;; The line: the count of characters, and then the characters.
PeekLine = $A1
.endif

.if ROM_VERSION = 3
;; The event that the Event Manager gives: its kind.
PeekEvent = $80

;; The key of a key's event.
PeekEventMessage = $82

;; The kind of the event for a key that goes down.
EVENT_KEY_DOWN = 3

;; The kind of the event for a key that repeats.
EVENT_AUTO_KEY = 5

;; The mask for the events of the keys.
EVENT_MASK_KEYS = 1 << EVENT_KEY_DOWN | 1 << EVENT_AUTO_KEY

;; The code of the Escape key.
ESCAPE_KEY = $1B

;; Bank $E0, which has the soft switches at all times.
SLOW_BANK = $E00000
.endif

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

.if ROM_VERSION = 3
;; <GetNextEvent>: takes an event of the kinds that a mask gives.
TOOL_GET_NEXT_EVENT = $0A06

;; <EventAvail>: looks whether there is one.
TOOL_EVENT_AVAILABLE = $0B06

;; <MakeBlock>, by the dispatcher.
TOOL_NEW_HANDLE = $0902

;; <PurgeOwned>.
TOOL_PURGE_ALL = $1302

;; <GetTotalMemory>.
TOOL_TOTAL_MEMORY = $1D02

;; <SysFailMgr>: stops the machine with an error.
TOOL_SYSTEM_FAILURE = $1503

;; `AddToQueue`, in the Miscellaneous Tools: puts a header at the start of a queue.
TOOL_ADD_TO_QUEUE = $2E03

;; `DeleteFromQueue`: takes one out.
TOOL_DELETE_FROM_QUEUE = $2F03
.endif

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
