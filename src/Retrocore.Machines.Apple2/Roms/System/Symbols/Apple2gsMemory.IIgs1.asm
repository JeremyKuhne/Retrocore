; rom: $0000-$1BFF sha256=19bc48f7e143eb0524f3a43a5aa9cf0d117b0f0d5b18bf1923d8178d23040e30
; bank: $FF
; a16: $01AB-$1897
; i16: $0209-$0DD3
; i16: $0E4D-$105D
; i16: $11FC-$140B
; i16: $1808-$18D6
; i16: $19D7-$19D9
; data: $0000-$00FF
; data: $010F-$014C
; data: $02AC-$02FB
; data: $1143-$1145
; data: $1327-$1378
; data: $13A6-$13B9
; data: $1493-$17FF
; data: $19E3-$1BFF
;; The names of the Apple IIgs's Memory, ROM 01, $0000-$1BFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

.include "../IIeEquates.asm"

;; The block has a fixed bank.
ATTRIBUTE_BANK = 1

;; Inherit: <Apple2gsSmartPort:ERROR_BAD_COMMAND>
ERROR_BAD_COMMAND = 1

;; The first step that purges: the level 3.
FIRST_PURGE_PASS = 2

;; The block starts at a page.
ATTRIBUTE_PAGE = 4

;; Inherit: <Apple2gsSmartPort:COMMAND_INIT>
COMMAND_INIT = 5

;; The step after those that purge.
PURGE_PASSES = 5

;; The block cannot have the memory that the screens use.
ATTRIBUTE_NO_SPECIAL = 8

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; The bit of the status byte for a disk in the drive.
STATUS_ONLINE = 16

;; SmartPort's error for a control or status code that the RAM disk does not have.
ERROR_BAD_CONTROL = 33

;; Inherit: <Apple2gsSmartPort:ERROR_IO>
ERROR_IO = 39

;; Inherit: <Apple2gsSmartPort:ERROR_NO_DRIVE>
ERROR_NO_DRIVE = 40

;; SmartPort's error for a block that the disk does not have.
ERROR_BAD_BLOCK = 45

;; Inherit: <Apple2gsSmartPort:COMMAND_EXTENDED>
COMMAND_EXTENDED = 64

;; <OutputState>: the next character printed turns 80 columns on instead.
TURN_ON_80 = 64

;; The opcode of MVN, which copies from the first byte up.
MVN_OPCODE = 84

;; The opcode of RTL.
RTL_OPCODE = 107

;; The bit of <SpeedRegister> that picks the fast speed.
SPEED_FAST = 128

;; <OutputState>: the next character becomes the cursor.
TAKE_CURSOR = 129

;; The owner of a handle in a table that nobody has, and after ROM 00 of the tables themselves.
OWNER_NONE = 255

;; Inherit: <Apple2gsSmartPort:BLOCK_SIZE>
BLOCK_SIZE = 512

;; Inherit: <Apple2gsFunctions:TOOL_INSTALL_CDA>
TOOL_INSTALL_CDA = 3845

;; The block is never moved.
ATTRIBUTE_FIXED = 16384

;; The block is locked: it is not moved or purged.
ATTRIBUTE_LOCKED = 32768

;; Inherit: <Apple2gsFunctions:PRODOS_ENTRY>
PRODOS_ENTRY = 48896

;; What comes before a new place in the directories. The place is the offset from the first block, and 0 is the end.
DIRECTORY_PLACE = 65278

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16711680

;; The function's error, or 0.
CallError = $01

;; The page's copy of a handle, in the same order: the block's address.
BlockAddress = $03

;; The address of the bytes to copy.
MoveSource = $03

;; A handle's offset of the attributes. The block's address is before them, or 0 for an empty handle.
HandleAttributes = $04

;; The offset of the owner.
HandleOwner = $06

;; Its attributes.
BlockAttributes = $07

;; Where they go.
MoveTarget = $07

;; The offset of the block's size, 4 bytes.
HandleSize = $08

;; Its owner.
BlockOwner = $09

;; Its size.
BlockSize = $0B

;; How many are left, 4 bytes.
MoveSize = $0B

;; The offset of the address of the handle before it in its list, or 0.
HandlePrevious = $0C

;; The handle of the block below a gap. It is in the place of the copy's previous handle.
LowerHandle = $0F

;; The offset of the address of the one after it, or 0. The used list goes from the lowest block to the highest.
HandleNext = $10

;; The bytes less one that one instruction copies.
MoveCount = $13

;; The handle of the block above it, in the place of the copy's next handle.
UpperHandle = $13

;; The handle that a function works on.
WorkHandle = $17

;; The start of a gap between two blocks, and then the place for a block there.
GapStart = $1B

;; The handle that it looks at.
ScanHandle = $1B

;; The bytes that are still needed. It is below 0 when there are enough.
BytesNeeded = $1F

;; The end of the gap.
GapEnd = $1F

;; The step of <MakeRoom>, from 1.
PurgePass = $23

;; The bytes of the function's arguments.
ArgumentSize = $25

;; The return addresses of the dispatcher and of the program, 3 bytes each.
ReturnAddresses = $27

;; The function's arguments, the last one first, and after them the place for its result.
CallArguments = $2D

;; The bits of an owner that count, for <FindOwned>. It takes the place of the owner that the program gave.
OwnerMask = $2D

;; Inherit: <Apple2gsSmartPort:BufferPointer>
BufferPointer = $42

;; Inherit: <Apple2gsSmartPort:Command>
Command = $45

;; Inherit: <Apple2gsSmartPort:DeviceParameters>
DeviceParameters = $48

;; Inherit: <Apple2gsSmartPort:PacketStatus>
PacketStatus = $50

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

;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; The walk up.
StepUp = $0DD6

;; The walk down.
StepDown = $0DF0

;; The keyboard's interrupt and mode register (KMSTATUS): bit 4 lets the ADB microcontroller's data interrupt.
KeyboardMouseStatus = $C027

;; The video graphics controller's register: bit 7 shows Super Hi-Res, and bit 0 lets the bank address choose the
;; auxiliary memory.
VideoMode = $C029

;; The slot register: a bit for each slot but 3, set when it has the card's ROM, clear for the built-in device's.
SlotRomSelect = $C02D

;; The speed register: bit 7 is the fast speed, and bits 0-3 slow the machine down while the disk motors of slots 4-7
;; run.
SpeedRegister = $C036

;; The Mega II's interrupt enables: bit 3 is the vertical blanking's.
MegaInterruptEnable = $C041

;; The Mega II's interrupt flags, whose bit 5 is annunciator 3.
MegaInterruptFlags = $C046

;; The state register: the language card's and the auxiliary memory's switches in one byte.
StateRegister = $C068

;; Goes to the firmware's BRK handler, in native mode.
NativeBreakEntry = $C071

;; Goes to the firmware's interrupt handler, for an IRQ in either mode or a BRK in emulation mode.
InterruptEntry = $C074

;; Goes to the firmware's ABORT handler.
AbortEntry = $C079

;; Goes to the firmware's COP handler.
CoprocessorEntry = $C07B

;; Byte 5 of slot 3's ROM, $38 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature1 = $C305

;; Byte 7 of slot 3's ROM, $18 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature2 = $C307

;; Starts the machine from the AppleTalk network, in slot 7's built-in ROM.
StartFromNetwork = $C7E0

;; Releases the $C800 expansion ROM: reading or writing it deselects every slot's.
;; Also: CLRROM (A2RM79, IIEROM82, IIETRM85)
ExpansionRomOff = $CFFF

;; AppleSoft's CHKCOM: takes a comma from the program, or stops with a syntax error.
;; <Apple2gsMonitor:ReadHorizontalLine> calls it.
BasicTakeComma = $DEBE

;; BASIC's cold start, which clears its program.
;; Also: BASIC (A2RM78, A2RM79, IIEROM82, IIETRM85)
BasicColdStart = $E000

;; BASIC's warm start, <BasicColdStart>'s second entry: it keeps the program in memory.
;; Also: BASIC2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
BasicWarmStart = $E003

;; AppleSoft's GETBYT: evaluates an expression into X, a byte. <Apple2gsMonitor:ReadHorizontalLine> calls it.
BasicReadByte = $E6F8

;; AppleSoft's jump to its ILLEGAL QUANTITY error, near its lo-res statements.
BasicRejectLine = $F206

;; Where AppleSoft puts a lo-res line's endpoints in order and reads its row.
BasicOrderLine = $F20C

;; The Toolbox's dispatcher: calls the function whose number is in X, in native mode with 16-bit registers.
;; Also: DISPATCH1 (IIGSFR87)
ToolDispatcher = $E10000

;; Inherit: <Apple2gsFunctions:IncrementBusyVector>
IncrementBusyVector = $E10064

;; Inherit: <Apple2gsFunctions:DecrementBusyVector>
DecrementBusyVector = $E10068

;; The vector of the Monitor's Control-Y command, a JML that a program may change; at first it goes back to
;; <Apple2gsMonitor:Commands::UserFromVector>.
;; Also: CTRLYVECTOR (IIGSFR87)
UserCommandVector = $E100A0

;; Inherit: <Apple2gsFunctions:InterruptDepth>
InterruptDepth = $E100CB

;; The character that Control-^ gave the cursor, or the firmware's own: $FF in 40 columns and 0 in 80.
CursorCharacter = $E10134

;; What the output routine does with the next character.
;;
;; Bit 7 makes it the cursor (<TAKE_CURSOR>), and bit 6 turns 80 columns on instead of printing it (<TURN_ON_80>).
;; It is 1 once a character has become the cursor, until <Apple2gsMonitor:CheckCursorTaken> clears it.
OutputState = $E10136

;; The speed the firmware goes back to when it returns to a program: <SPEED_FAST> or 0.
ProgramSpeed = $E10137

;; What the firmware puts in <SlotRomSelect>, from the Control Panel's slot settings.
SlotRomSettings = $E10138

;; The bank of the address before a command's "<", or of the number just typed.
TypedBank = $E1013E

;; The bank of a command's destination, which "<" sets: the bank of <Address4>.
DestinationBank = $E1013F

;; Bit 7: whether the Option key was down when the firmware reset the keyboard.
;;
;; The Monitor's commands use the byte for a number's fourth byte later.
OptionKeyAtPowerUp = $E10141

;; The heartbeat task that copies text page two, for <Apple2gsMonitor:ToggleTextPage2Copy>. The firmware builds it in
;; memory at reset.
TextPage2Task = $E10170

;; The Control Panel's text width: 0 for 40 columns, and other values for 80.
SettingColumns = $E102D9

;; The Control Panel's startup device: 0 to scan the slots, 1 to 7 for a slot, 8 and up for the RAM disk, the ROM disk
;; and, in ROM 03, the network.
SettingStartup = $E102E8

;; Inherit: <Apple2gsFunctions:SettingRamDiskMinimum>
SettingRamDiskMinimum = $E102F6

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

;; The end of the four pages of <StaticHandles>.
StaticHandlesEnd = $E11B00

;; The functions of the Toolbox's Memory Manager, tool set 2: the count of entries with this one, and each function's
;; address less one.
MemoryFunctions = $FF0000

;; The functions of the RAM disk, tool set 13, which Apple's documents only have as the system's.
RamDiskFunctions = $FF00C0

;; The RAM disk's functions that do nothing.
;; Out: A = 0, carry = clear
IgnoreRamDiskCall = $FF0100

;; The byte after <RamDiskFunctions>.
RamDiskFunctionsEnd = $FF0100

;; The Memory Manager's functions that do nothing.
;; Out: A = 0, carry = clear
IgnoreCall = $FF0107

;; The bytes of the arguments of the Memory Manager's functions, from function 1.
ArgumentSizes = $FF010F

;; The same for the RAM disk's.
RamDiskArgumentSizes = $FF013E

;; What <MemoryVectors> get at the start.
MemoryVectors0 = $FF014D

;; Does for the RAM disk's functions what <EnterCall> does.
;; In: X = the function's number in the high byte
EnterRamDiskCall = $FF0189

;; Starts a function: makes its page zero on the stack, with the data bank $E1, and makes the system busy. The function
;; calls it by <EnterVector>.
;; In: X = the function's number in the high byte
;; Out: D = the page, with <CallError> and <PurgePass> at 0, and <ArgumentSize> set
;; Entry:
;;   MakePage = goes on with the size of the arguments in A, and the data bank for the function on the stack
EnterCall = $FF0199

.scope EnterCall

;; Makes the page. The return address and the data bank come from the stack first, for the page goes under them.
MakePage = $FF01A7

.endscope


;; Ends a function: takes its page zero and its arguments from the stack, and returns to the dispatcher.
;; In: D = the page, CallError = 0 or the error
;; Out: A = 0 or the error, carry = set for an error
LeaveCall = $FF01C4

;; Returns from a function that has no page zero.
;; Out: A = 0, carry = clear
ReturnGood = $FF01E9

;; MMBootInit: makes the lists new when the machine came on, or when they are not good any more. Otherwise only the
;; system's blocks stay.
;; Out: A = 0, carry = clear
BootMemoryManager = $FF01EE

;; The addresses and the sizes of the markers' blocks: the memory that a program cannot have. The last one's
;; size is what a 32-bit address has from there, not a 24-bit one.
Markers = $FF02AC

;; What <UsedList>, <PurgeList>, <FreeList> and the markers' addresses get at the start.
FirstLists = $FF02DC

;; Looks for the last bank of RAM below bank $80: writes a different word to the start of each bank from $7F down to 2,
;; and looks from the top for the first that has it.
;; Out: A = the bank after it, X = the banks from there to bank $E0, TopBank = the bank after it
;; Uses: BlockAddress
FindTopBank = $FF02FC

;; Keeps the blocks of the system after a reset, and frees the others: an owner with 0 in its high byte is the system's,
;; but for <OWNER_NONE>.
;; Out: carry = set when a list is not good, and nothing is done
KeepSystemBlocks = $FF0332

;; Looks whether the three lists are good: that each handle is the next one's previous, and that the last block of the
;; used list starts where <LastMarker>'s does.
;; Out: zero = set when they are
;; Entry:
;;   CheckList = looks at the list of X, an offset from <UsedList>
CheckLists = $FF039E

.scope CheckLists

;; Looks at the list of X.
CheckList = $FF03BF

.endscope


;; Marks the handles that go after a reset in the tables of handles: those that the system does not own get the owner
;; <OWNER_NONE>. A table without any of the system's goes: its own handle gets an owner that is not the system's. In ROM
;; 00 its second handle gets it, and its own keeps its owner, so a table that was made for a block of the system's
;; stays. A handle that got <OWNER_NONE> at an earlier reset counts as the system's here, so its table stays.
;; Uses: WorkHandle
MarkHandles = $FF03DB

;; Takes the handles that the system does not own from a list. Those that <MarkHandles> marked and those of
;; <StaticHandles> go to the free list; the others go with their tables. In ROM 00 those that <MarkHandles> marked stay
;; in the list, and the others are only taken from it, so nobody has them any more.
;; In: X = the list, an offset from <UsedList>
DropHandles = $FF043F

;; What the first vector of <MemoryVectors> goes to: nothing.
IgnoreVector1 = $FF0481

;; What the second one goes to: nothing.
IgnoreVector2 = $FF0482

;; MMStartUp: puts the owner of the block that the caller's code is in in the caller's result.
;; Out: A = 0 or the error, carry = set for an error
StartMemoryManager = $FF0483

;; MMShutDown: takes away the routine for the time when there is no room, in <NoRoomVector>.
;; Out: A = 0, carry = clear
StopMemoryManager = $FF04CF

;; MMVersion: puts the version in the caller's result.
;; Out: A = 0, carry = clear
GetMemoryVersion = $FF04E5

;; MMReset: gives an error when <CheckLists> finds one.
;; Out: A = 0 or the error, carry = set for an error
ResetMemoryManager = $FF04ED

;; MMStatus: puts $FFFF for true in the caller's result: the Memory Manager is always there.
;; Out: A = 0, carry = clear
GetMemoryStatus = $FF04FF

;; NewHandle: makes a block, and puts its handle in the caller's result, or 0. A block of 0 bytes is an empty one, whose
;; handle goes to the purge list.
;; The stack has the size, the owner, the attributes and the address, which counts only for a block that has a fixed
;; bank or address.
;; Out: A = 0 or the error, carry = set for an error
MakeBlock = $FF0507

;; ReAllocHandle: makes a block for an empty handle, with the size, owner, attributes and address that the caller gives.
;; The stack has the arguments of <MakeBlock>, then the handle.
;; Out: A = 0 or the error, carry = set for an error
RemakeBlock = $FF0567

;; RestoreHandle: makes a block for an empty handle, with what the handle has.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
RestoreBlock = $FF05C5

;; DisposeHandle: frees a block and its handle, whether it is locked or not.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
DiscardBlock = $FF05FB

;; DisposeAll: frees all the blocks and handles of an owner, those of the purge list too. ROM 03 does nothing when the
;; owner is that of the caller's own code.
;; The stack has the owner.
;; Out: A = 0 or the error, carry = set for an error
DiscardOwned = $FF060C

;; Frees an owner's handles from a list, and their blocks.
;; In: A = the low word of the list's first handle, X = its high word
;; In: OwnerMask, BlockOwner = as <PrepareOwner> leaves them
DiscardList = $FF0626

;; PurgeHandle: takes the memory from a block that can be purged. The handle stays, and is empty.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
PurgeBlock = $FF0638

;; PurgeAll: does that for all the blocks of an owner. It goes on after a block that it cannot purge, and gives the
;; error. In ROM 03 a 0 in bits 12-15 of the owner stands for all types, and owner 0 for all owners.
;; The stack has the owner.
;; Out: A = 0 or the error, carry = set for an error
PurgeOwned = $FF0646

;; Moves a handle to the purge list, which frees its memory, when it is not locked and its purge level is not 0.
;; In: WorkHandle = the handle
;; Out: CallError = the error, when it stays
PurgeUnlocked = $FF0661

;; GetHandleSize: puts a block's size in the caller's result.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
GetBlockSize = $FF0680

;; SetHandleSize: changes a block's size. A block that gets larger stays where it is when there is room; otherwise it
;; moves, when it is not locked or fixed. One that must be in one bank can go up to the next bank in its gap even then.
;; A block that gets 0 bytes is empty.
;; The stack has the size, then the handle.
;; Out: A = 0 or the error, carry = set for an error
SetBlockSize = $FF0698

;; FindHandle: puts the handle of the block that has an address in the caller's result, or 0.
;; The stack has the address.
;; Out: A = 0, carry = clear
FindBlock = $FF07B2

;; FreeMem: puts the count of free bytes in the caller's result: the gaps between the blocks.
;; Out: A = 0, carry = clear
GetFreeMemory = $FF07E4

;; MaxBlock: puts the size of the largest gap in the caller's result.
;; Out: A = 0, carry = clear
GetLargestGap = $FF0810

;; TotalMem: puts the size of all the memory in the caller's result, with banks $E0 and $E1.
;; Out: A = 0, carry = clear
GetTotalMemory = $FF083B

;; CheckHandle: gives an error for a handle that is not valid.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
CheckHandle = $FF084C

;; CompactMem: moves the blocks together, but not while an interrupt is being handled.
;; Out: A = 0, carry = clear
CompactMemory = $FF0857

;; HLock: locks a block: it is not moved or purged.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
LockBlock = $FF086D

;; HLockAll: locks all the blocks of an owner.
;; The stack has the owner.
;; Out: A = 0 or the error, carry = set for an error
LockOwned = $FF0882

;; Makes the mask for the functions that take all the blocks of an owner. A 0 in bits 0-7 or in bits 8-11 of the owner
;; stands for all values. Bits 12-15 cannot be 0.
;; In: CallArguments = the owner
;; Out: BlockOwner = the owner, OwnerMask = the mask
;; Out: A = the low word of <UsedList>, X = its high word
;; Out: carry = set for an owner that is not valid, with <CallError>
PrepareOwner = $FF08A2

;; HUnlock: unlocks a block.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
UnlockBlock = $FF08D0

;; HUnlockAll: unlocks all the blocks of an owner.
;; The stack has the owner.
;; Out: A = 0 or the error, carry = set for an error
UnlockOwned = $FF08E5

;; SetPurge: sets a block's purge level.
;; The stack has the level, then the handle.
;; Out: A = 0 or the error, carry = set for an error
SetPurgeLevel = $FF0905

;; SetPurgeAll: sets the purge level of all the blocks of an owner.
;; The stack has the level, then the owner.
;; Out: A = 0 or the error, carry = set for an error
SetOwnedPurgeLevel = $FF0924

;; PtrToHand: copies bytes from an address to a block. Nothing looks at the block's size.
;; The stack has the address, the handle, then the count.
;; Out: A = 0 or the error, carry = set for an error
CopyToBlock = $FF094E

;; HandToPtr: copies bytes from a block to an address.
;; The stack has the handle, the address, then the count.
;; Out: A = 0 or the error, carry = set for an error
CopyFromBlock = $FF098B

;; HandToHand: copies bytes from a block to another.
;; The stack has the source's handle, the other's, then the count.
;; Out: A = 0 or the error, carry = set for an error
CopyBlock = $FF09C8

;; BlockMove: copies bytes from an address to another.
;; The stack has the source, the other address, then the count.
;; Out: A = 0, carry = clear
CopyMemory = $FF0A14

;; Finds a place for a block, and makes room by <MakeRoomVector> when there is none.
;;
;; A block that cannot move goes as low as it can, and one that can move as high as it can. Both go to bank 1 and up
;; first, then to banks $E0 and $E1, and last to bank 0, unless the attributes give the bank. A table of handles goes to
;; banks $E0 and $E1 first. In ROM 03 the search for one that can move first goes on below `LastMovablePlace`, and
;; leaves out the gaps above that.
;; In: BlockAddress, BlockAttributes, BlockSize = what the block needs
;; Out: carry = set when there is a place, with its address in <GapStart>, and the handles before and after it in
;;   <LowerHandle> and <UpperHandle>
;; Out: BlockAttributes = with <ATTRIBUTE_FIXED> and <ATTRIBUTE_BANK> for a fixed address
FindRoom = $FF0A38

;; Starts a walk up the used list, for <GoUp>.
;; Out: UpperHandle = the first handle
;; Entry:
;;   From = starts from the handle that has the offset X from <UsedList>
StartUpward = $FF0AF5

.scope StartUpward

;; From the handle at X.
From = $FF0AF8

.endscope


;; Starts a walk down the used list, for <StepDown> or a walk of the caller's own.
;; In: X = the offset of the last handle, from <UsedList>
;; Out: LowerHandle = the handle
StartDownward = $FF0B03

;; Gives the marker below which to compact or to purge for a block.
;; In: BlockAttributes, BlockAddress = as for <FindRoom>
;; Out: X = the offset of the marker from <UsedList>: <Bank0Marker> or <Bank1Marker> for a block that must be in bank 0
;;   or 1, and <LastMarker> for all others
ChooseRegion = $FF0B0E

;; Looks whether a block fits in the gap between two others, by its attributes.
;; In: GapStart, GapEnd = the gap
;; In: BlockAddress, BlockAttributes, BlockSize = what the block needs
;; Out: carry = set when it does, with GapStart = the place: at the gap's start for a block that cannot move, and
;;   otherwise at its end
FitInGap = $FF0B27

;; Finds an owner's next handle in a list.
;; In: A = the low word of the first handle to look at, X = its high word
;; In: OwnerMask, BlockOwner = as <PrepareOwner> leaves them
;; Out: carry = set when there is one, with WorkHandle = the handle, A = the low word of the one after it, X = its high
;;   word
FindOwned = $FF0C2E

;; Puts a handle with its block in the used list.
;; In: WorkHandle = the handle
;; In: LowerHandle, UpperHandle = its neighbours
;; In: GapStart = the block's address
;; In: BlockAttributes, BlockOwner, BlockSize = what the handle gets
;; Out: BlockAddress = the block's address
;; Entry:
;;   StoreHandle = copies the page's copy of a handle, from <BlockAddress> on, to the handle
LinkHandle = $FF0C50

.scope LinkHandle

;; Copies the page's copy to the handle.
StoreHandle = $FF0C72

.endscope


;; Copies a handle to the page, from <BlockAddress> on.
;; In: WorkHandle = the handle
LoadHandle = $FF0C7F

;; Finds a place for the block of an empty handle, with what the handle has.
;; In: WorkHandle = the handle
;; Out: carry = clear when it has its block, set when there is no room, or when it had a block
AllocateBlock = $FF0C8C

;; Takes a handle from its list.
;; In: WorkHandle = the handle
;; Out: LowerHandle, UpperHandle = its neighbours
UnlinkHandle = $FF0CA8

;; Takes a handle from the free list. When it is empty, makes a table of 50 handles.
;; Out: carry = set when there is one, with WorkHandle = the handle
TakeFreeHandle = $FF0D16

;; Puts a handle at the start of the free list, without a block.
;; In: WorkHandle = the handle, or 0 for none
;; Entry:
;;   AddToList = puts a chain of handles at the start of a list: X has the list, as an offset from <UsedList>, and Y the
;;     size of the chain
AddToFreeList = $FF0D57

.scope AddToFreeList

;; Puts a chain at the start of a list.
AddToList = $FF0D5D

.endscope


;; Puts the handles of a new table in the free list, but for its first, which is the table's own.
;; In: WorkHandle = the table, Y = its size
;; Out: WorkHandle = the first handle after its own
;; Entry:
;;   AddRest = puts them in the list of X
AddToFreeListAfterTable = $FF0DAE

.scope AddToFreeListAfterTable

;; The first handle is the table's own.
AddRest = $FF0DB1

.endscope


;; Puts the handles of a new table in the purge list, but for its first.
;; In: WorkHandle = the table, Y = its size
;; Out: WorkHandle = the first handle after its own
AddToPurgeListAfterTable = $FF0DC9

;; Puts a handle at the start of the purge list, without a block.
;; In: WorkHandle = the handle
AddToPurgeList = $FF0DCE

;; Goes to the next gap up the used list.
;; In: UpperHandle = the handle below it
;; Out: LowerHandle = that handle, UpperHandle = the one above it
;; Out: GapStart, GapEnd = the gap between their blocks
;; Out: zero = set when there is none above it, and the gap is as before
GoUp = $FF0DD6

;; Goes to the next gap down the used list.
;; In: LowerHandle = the handle above it
;; Out: UpperHandle = that handle, LowerHandle = the one below it
;; Out: GapStart, GapEnd = the gap between their blocks
;; Out: zero = set when there is none below it, and the gap is as before
;; Entry:
;;   GetGap = gets the gap between the two, with X and Y 8 bits wide
;;   Return = returns with Z, and X and Y 16 bits wide
GoDown = $FF0DF0

.scope GoDown

;; The gap is from the end of the lower block to the start of the upper one.
GetGap = $FF0E08

;; The end, with Z.
Return = $FF0E24

.endscope


;; Makes a block with new handles, each linked to the one before and the one after it. The first is the block's own.
;; In: A = the count of handles, BlockOwner = their owner
;; Out: carry = set when there is room, with WorkHandle = the table, Y = its size
;; Out: BlockAddress, BlockAttributes, BlockSize = 0
MakeHandleTable = $FF0E27

;; Takes a function's handle, and leaves the function with an error when it is not valid: when the handle before it does
;; not lead to it, and it is not the first of a list.
;; In: CallArguments = the handle
;; Out: WorkHandle = the handle
;; Entry:
;;   CheckWorkHandle = looks at <WorkHandle>, whose high word is in A, with Z from it
CheckArgument = $FF0E9A

.scope CheckArgument

;; Looks at a handle. The first 64 KB have none.
CheckWorkHandle = $FF0EA2

.endscope


;; Copies bytes, also between banks and to a place that overlaps. It makes the block move instruction on the stack, with
;; an RTL after it, and runs it for a part of the bytes at a time, which stays in one bank at each side.
;; In: MoveSource, MoveTarget, MoveSize = what to copy
;; Out: MoveSize = no meaning
MoveBytes = $FF0EEA

.scope MoveBytes

;; What is left to copy, less one.
PartDone = $FF0F51

;; What is left to copy, less one.
PartDoneUp = $FF0FBA

.endscope


;; Makes room, a step at a time: first compacts, and then purges, from level 3 down to 1 until there is enough, and
;; compacts. In ROM 00 nothing is purged.
;; In: PurgePass = 0 the first time
;; In: BlockAttributes, BlockAddress, BlockSize = as for <FindRoom>
;; Out: carry = set when it is worth another look, clear when there is no more to do
MakeRoom = $FF0FD2

;; Moves the blocks below a marker up, each as far as the one above it lets it. A locked or a fixed one stays.
;; In: BlockAttributes, BlockAddress = as for `ChooseRegion`, after ROM 00, which goes through all the banks
;; Keeps: D
CompactRegion = $FF0FFC

;; What <NoRoomVector> goes to: frees nothing.
;; Out: carry = clear
GiveUp = $FF1072

;; Purges the blocks below a marker, from the top, until those have more bytes than the new block, with one more counted
;; for each. A block with purge level 3 goes with all the others of that level that its owner has.
;; In: PurgePass = the pass, from <FIRST_PURGE_PASS> for level 3 to two more for level 1
;; In: A = the pass too, which only ROM 01 looks at
;; In: BlockSize = the bytes
;; In: BlockAttributes, BlockAddress = as for <ChooseRegion>
;; Out: carry = set when that was enough or there was no more to purge, clear for <PURGE_PASSES> and more
;; Out: PurgePass = one less than the pass of the next step. The next step is the pass that this stopped in when there
;;   was enough, and <PURGE_PASSES> when there is no more to purge
PurgeRegion = $FF1074

;; Finds the next block down that can be purged in this pass.
;; In: ScanHandle = the handle to go on from, LowerHandle = the one below it, X, Y = 8 bits wide
;; Out: carry = set when there is one, with its handle in <ScanHandle> and its neighbours in <LowerHandle> and
;;   <UpperHandle>
FindPurgeable = $FF10F8

;; The purge levels of <PurgeRegion>'s passes, from <FIRST_PURGE_PASS>.
PurgeLevels = $FF1143

;; Moves the handle that <FindPurgeable> found to the purge list, and counts its bytes.
;;
;; When the purge list is empty, it writes to $00000C-$00000F: it sets the previous handle of a first one that is not
;; there.
;; In: ScanHandle = the handle
;; In: LowerHandle, UpperHandle = its neighbours
;; In: X, Y = 8 bits wide
;; Out: BytesNeeded = less the block's size and 1
PurgeScanned = $FF1146

;; Function $0C of the RAM disk: puts the bytes of memory that it has in the caller's result.
;; Out: A = 0, carry = clear
GetRamDiskSize = $FF11A4

;; Makes the RAM disk: a table with a handle for each 16 KB of its largest size, which get their memory when they are
;; first used. Its smallest size gets the memory here.
;; In: X, Y = 16 bits wide
;; Out: carry = set when it has no size, or no room for the table
MakeRamDisk = $FF11B3

;; Finds a block of the RAM disk, and gives it memory when it has none.
;; The caller's parameters have the block's number, 4 bytes.
;; Out: BlockAddress = its address, carry = clear
;; Out: carry = set for an error, with <CallError>
;; Entry:
;;   FindBlockOfA = finds the block whose number is in A
FindRamBlock = $FF1238

.scope FindRamBlock

;; The block's number is in A.
FindBlockOfA = $FF1242

.endscope


;; Writes an empty directory on the RAM disk before the first command, unless that is Init: Pascal's when there is a 0
;; at the entry of ProDOS 8, and otherwise ProDOS's. The volume's name is RAM5.
;; In: A = the command
;; Keeps: A
FormatRamDisk = $FF12B6

;; ProDOS's directory, in block 2 and the three blocks after it: words, with <DIRECTORY_PLACE> before each new place.
ProDosDirectory = $FF1327

;; The first word of the bit map, by the disk's count of blocks / 4096: a bit for each block, bit 7 of the first
;; byte for block 0. The blocks up to the map's last are used, and one more for a multiple of 4096.
BitMapStarts = $FF1357

;; Pascal's directory, in block 2.
PascalDirectory = $FF1367

;; Function $0A of the RAM disk: runs a command of SmartPort's.
;; The command and its parameters are in page zero of bank 0.
;; Out: PacketStatus = the error or 0, with the count of bytes after it, whose low byte ROM 00 clears
;; Out: A = 0 or the error, carry = set for an error
CallRamDisk = $FF1379

;; The commands' routines.
RamDiskCommands = $FF13A6

;; A command that a RAM disk does not have.
;; Out: CallError = the error
;; Entry:
;;   Return = returns, which is all that the command `Format` does
RejectCommand = $FF13BA

.scope RejectCommand

;; The end.
Return = $FF13BF

.endscope


;; Status: gives the status byte with the count of blocks, and for code 3 the name and the type too.
;; Out: PacketStatus = with the count of bytes that it gives after it
GetRamDiskStatus = $FF13C0

;; `ReadBlock`: copies a block to the buffer.
;; Entry:
;;   CopyRamBlock = copies the block from <MoveSource> to <MoveTarget>
ReadRamBlock = $FF142A

.scope ReadRamBlock

;; Copies the 512 bytes.
CopyRamBlock = $FF143E

.endscope


;; `WriteBlock`: copies the buffer to a block.
WriteRamBlock = $FF144E

;; Control: takes code 0 alone, which does nothing.
ControlRamDisk = $FF146D

;; Init: makes the RAM disk when there is none.
StartRamDisk = $FF147C

;; The name of the RAM disk for status code 3: the count of characters, 16 characters, the type, the subtype and the
;; version.
RamDiskName = $FF1493

;; Adds the Memory Peeker to the classic desk accessories.
;; Out: A = 0 or the error, carry = set for an error, A, X, Y = 16 bits wide
InstallMemoryPeeker = $FF1800

;; The desk accessory: shows a list of handles for each key of its menu, until Q.
;; Entry:
;;   Stop = what the Desk Manager calls when the accessory goes, but not in ROM 00: nothing
RunMemoryPeeker = $FF1810

.scope RunMemoryPeeker

;; The menu. The keys come after it.
ShowMenu = $FF185E

;; The end.
Stop = $FF18AA

.endscope


;; Shows the handles of a list, a line for each, and for the used list the free memory. After ROM 00 interrupts are off
;; meanwhile. It goes back to <RunMemoryPeeker::ShowMenu>.
;; In: X = the list, an offset from <UsedList>
ShowList = $FF18BA

;; Adds a number of 4 bytes in hexadecimal and a space to the line.
;; In: X = the offset of its low byte from <PeekCount>
;; Entry:
;;   AddThreeBytes = adds one of 3 bytes
;;   AddTwoBytes = adds one of 2 bytes
AddNumber = $FF1993

.scope AddNumber

;; A number of 3 bytes.
AddThreeBytes = $FF199A

;; A number of 2 bytes.
AddTwoBytes = $FF19A1

.endscope


;; Adds a byte in hexadecimal to the line.
;; In: A = the byte
;; Entry:
;;   AddCharacter = adds the character in A
AddByte = $FF19B1

.scope AddByte

;; A character.
AddCharacter = $FF19C4

.endscope


;; Adds a space to the line.
AddSpace = $FF19CB

;; Writes the line and starts a new one.
;; Out: A, X, Y = 8 bits wide
WritePeekLine = $FF19CF

;; The menu.
PeekMenu = $FF19E3

;; The titles of the columns.
PeekTitles = $FF1A16

;; The line for the total of the free memory. The count ends before the equals sign, so the number goes over it.
PeekTotalLine = $FF1A52

;; The accessory's handle, for the Desk Manager: the address of <PeekerAccessory>.
PeekerHeader = $FF1A91

;; The accessory: its name, and the addresses that start it and stop it. ROM 00 has none to stop it.
PeekerAccessory = $FF1A95

;; Has the AppleTalk network start again after a reset: goes to <Apple2gsAppleTalk:ResetNetwork>.
ResetNetwork = $FF1C03

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF9212

