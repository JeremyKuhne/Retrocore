; rom: $5000-$5FFF sha256=2cc53048652adef1ccb6c617288d81f15ad18aa01a9389778c379effaebdcb5b
; data: $5032-$5033
; data: $5058-$5059
; data: $5078-$5079
; data: $50EE-$50EF
; data: $5108-$5109
; data: $5124-$5125
; data: $5160-$5161
; data: $518A-$518B
; data: $51E8-$51EB
; data: $5358-$535F
; data: $540A-$540F
; data: $5476-$547B
; data: $56CE-$56D3
; data: $573E-$573F
; data: $57FE-$5803
; data: $58DA-$58DF
; data: $58F4-$58F9
; data: $59EC-$59F1
; data: $5A98-$5A9D
; data: $5AA2-$5AA7
; data: $5ACC-$5AD1
; data: $5AE0-$5AE5
; data: $5AF2-$5AF7
; data: $5BC8-$5BCB
; data: $5BD4-$5BD9
; data: $5BE2-$5BE7
; data: $5BF0-$5BF5
; data: $5BFC-$5BFF
; data: $5C08-$5C0D
; data: $5C38-$5C3B
; data: $5D2E-$5D2F
; data: $5D3C-$5D3F
; data: $5E72-$5E77
; data: $5E96-$5E99
; data: $5F06-$5F5D
; data: $5F8C-$5F93
; data: $5FD2-$5FFF
; equate: CardGromPort
;; The names of the P-Code card's interpreter, bank 2, $5000-$5FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu TMS9900

;; The number that reads from a unit.
READ_OPERATION = 0

;; The CRU address of the inputs for the keyboard's rows.
KEY_ROWS = 6

;; The number that gets a unit's status.
STATUS_OPERATION = 6

;; The bytes before the PAB in a device's block, for <FindDevice>.
PAB_START = 8

;; The first unit whose volume is in VDP RAM or a GROM: VDP RAM.
FIRST_GROM_UNIT = 13

;; The number of an execution error for a segment that isn't in the memory.
SEGMENT_FAULT = 128

;; The number of an execution error for a stack without room.
STACK_FAULT = 129

;; The CRU address of the output that picks the second ROM's page.
PAGE_CRU = 8064

;; The loop's address, where a handler goes for the next p-code. <PortLoop> or <MemoryLoop> is there.
NEXT_OPCODE = 33536

;; The fetch routine for two operands of a byte, in R4 and R3.
TAKE_TWO_BYTES = 33550

;; The fetch routine for an operand of a byte, in R3.
TAKE_BYTE = 33558

;; The fetch routine for two operands of a byte in R5 and R4, and in R3 one of a byte up to 127, or of two bytes.
TAKE_TWO_BYTES_BIG = 33568

;; The fetch routine for an operand of a byte in R4, and in R3 one of a byte up to 127, or of two bytes.
TAKE_BYTE_BIG = 33576

;; The fetch routine for an operand of a byte up to 127, or of two bytes, in R3.
TAKE_BIG = 33584

.scope Erec

;; Next_Rec: the next one.
NEXT = 8

.endscope

.scope Mscw

;; Msproc: the number of the procedure that called it, negative to end that one too.
PROCEDURE = 8

.endscope

.scope Unit

;; The result, 0 for no error.
RESULT = 12

.endscope


;; The console's routine that scans the keyboard.
ConsoleKeyScan = $0E

;; The console's routine that compares two reals. It returns to the address in R3.
ConsoleCompare = $0D50

;; The console's routine that subtracts a real.
ConsoleSubtract = $0D7C

;; The console's routine that adds two reals.
ConsoleAdd = $0D80

;; The console's routine that multiplies two reals.
ConsoleMultiply = $0E88

;; The console's routine that divides a real.
ConsoleDivide = $0FF4

;; The console's routine that makes an integer of a real.
ConsoleToInteger = $12B8

;; The code of the start, in the memory that later has the 80 columns of the console: its header, for
;; <StartCard::LoadCode>, is its address and the one after its end.
StartPart = $2000

;; Starts the p-System: loads the part that stays in the memory, sets the console and the units up, and builds what the
;; p-machine needs to run the operating system from the GROMs.
;;
;; In: R4 = the GROMs' port for addresses
StartSystem = $2004

.scope StartSystem

NextVariable = $2016

NextCard = $2066

CardsDone = $208A

NextPattern = $20BA

NextBlank = $20C8

NextHeader = $2126

Found = $214A

NextByte = $215E

Move = $2182

NextMove = $219E

Pabs = $21C0

NextUnit = $21D4

NextPair = $2248

NextPort = $2258

System = $225E

NextSegment = $229A

Empty = $231E

NextWord = $2370

.endscope


;; The return address of <StartSystem>.
StartReturn = $23F8

;; The command for the VDP's register 1 with the screen on.
ScreenOnValue = $23FA

;; Where <FindDevice> has left the disk controller's CRU address in VDP RAM.
ControllerPlace = $23FC

;; The header for the memory that the start takes from the top of VDP RAM: $AA, the top before, and 0 for the card.
HeaderStart = $23FE

HeaderTop = $2400

;; The blocks for the units with files: eight bytes for <FindDevice>, where only the name's length and the list of names
;; are set, 8 for devices and 10 for subprograms. Then the PAB: the operation and the file's type, the buffer, the
;; record's length and the number of its characters, the record's number, the offset, and the device's name after its
;; length.
RemotePab = $2404

PrinterPab = $2432

ThermalPab = $2460

;; The one for the disks calls the controller's subprogram $10, which moves a sector.
DiskPab = $2476

DiskPabEnd = $2489

;; The parameters for reading 64 bytes of block 2 from the units 15 and 16: the control word, the block, the length, the
;; buffer's index and address, and the unit.
FirstVolumeCall = $248A

;; The characters for the keys alone, with FCTN and with SHIFT, in rows of ten, for <KeyTables>. The places are those of
;; another keyboard than the TI-99/4A's: where that has SHIFT and FCTN are a blank and a key without a character.
ScanTables = $24A2

;; The address of <KeyTables> in VDP RAM.
KeyTablesPlace = $251A

;; The address of the operating system's segment dictionary in memory: after this part.
DictionaryAddress = $251C

;; The address after the start.
StartPartEnd = $251E

;; The code pool's first address in VDP RAM.
PoolBottom = $2780

;; The address after the code pool's last byte in VDP RAM.
PoolTop = $2782

;; A word for each of the four sound generators: the ticks in a 64th note.
VoiceTempo = $2784

;; A word for each generator: the ticks that are left of a unit of its tempo, for <VoiceUnits>.
VoiceTicks = $278C

;; A word for each generator: the ticks that the note sounds on.
VoiceSounding = $2794

;; A word for each generator: the ticks of silence after the note, and one more.
VoiceSilence = $279C

;; A word for each generator: the address of the music's next byte.
VoicePointer = $27A4

;; A word for each generator: counts the units of its tempo that went by, up to $7FFF.
VoiceUnits = $27AC

;; A byte for each generator: the music that it has to come back to, in bytes of <VoiceReturns>.
VoiceDepth = $27B4

;; The music to come back to: four words for each generator.
VoiceReturns = $27B8

;; A byte for each generator, that the music sets with $90 to $9F. Nothing reads it.
VoiceArticulation = $27D8

;; A byte for each generator: the command for its loudness.
VoiceAttenuation = $27DC

;; A word for each generator: the start of its music, from which the music's jumps count.
VoiceBase = $27E0

;; The values of <VoiceBase> to come back to: four words for each generator.
VoiceBases = $27E8

;; Counts the interrupts since two sprites touched, up to $7FFF. The program can wait for it.
SpriteTicks = $2808

;; A word whose bits are the sprites 0 to 15 with a motion, the lowest bit for sprite 0; the next one's are sprites
;; 16 to 31. <MoveSprites> takes the next one's for 0 to 15 if this one is 0.
SpritesMoving = $280A

;; The return address of <MoveSprites>.
SpriteReturn = $280E

;; The values that the VDP's registers have, with the commands that set them, from register 1 on.
VdpRegisters = $2810

;; The VDP's status at the last interrupt.
VdpStatus = $281E

;; Not 0 when the tape's motor has not run yet, so a block waits for ten seconds of leader.
TapeFlag = $2820

;; The characters in the tape's buffer that were written or read.
TapePosition = $2822

;; The workspace of the tape's routines: R0 is the result.
TapeWs = $2824

;; The last character written to the tape, in the low byte.
TapeLast = $2844

;; A block of the tape: 64 characters.
TapeBuffer = $2846

;; 2 after the console's character 30, which two characters follow for the column and the row, 1 after the first of
;; them, and otherwise 0.
CursorCommand = $2886

;; The first character after character 30, less 32.
CursorColumn = $2888

;; The address in VDP RAM of the characters typed ahead.
TypeAhead = $288A

;; The address in VDP RAM of the keyboard's tables.
KeyTables = $288C

;; Counts up from 0 to turn the screen off after minutes without a key: the VDP's interrupts, two at a time.
BlankTicks = $288E

;; Not 0 while the user holds the output.
Stopped = $2890

;; Not 0 when the keyboard makes small letters capitals.
CapsOnly = $2892

;; Not 0 while the user has the console's output thrown away.
Flushing = $2894

;; The keyboard's workspace. R6 has flags, R7 is where the next key goes in <TypeAhead>, R8 where the next one comes
;; from, and R10 the VDP's address port.
KeyboardWs = $2896

;; The workspace of the interrupt routine.
ClockWs = $28B6

;; The characters of the printer's line, from its device.
PrinterWidth = $28D6

;; The line for the printer.
PrinterLine = $28D8

;; Not 0 after a carriage return to the printer, to drop a line feed that follows.
AfterReturn = $295C

;; The characters in <PrinterLine>.
LineLength = $295E

;; The address in VDP RAM of the device's block, which has the peripheral access block after <PAB_START> bytes.
Pab = $2960

;; The operation for the device's PAB, in the high byte.
DeviceOperation = $2962

;; The workspace for calls of the other cards' routines: R0 is the error.
DeviceWs = $2964

;; The interrupt routine's place in <Cards>.
CardIndex = $2984

;; The CRU addresses of the cards with an interrupt routine, and 0 after the last.
Cards = $2986

;; R12 while the second bank is on.
SavedLoop = $29A4

;; 1 for a unit's routine that machine code calls: it returns by `rt`.
FromInterpreter = $29A6

;; The parameters of a unit's operation: a `Unit`.
UnitCall = $29A8

;; A byte for each unit: the last character that UNITWRITE took, for the DLE character that a number of blanks follows.
LastCharacters = $29B8

;; A word for each unit: its block's address in VDP RAM, as in <Pab>.
UnitPabs = $29DC

;; The registers R0 to R7 while the pool gets room, and the segment's SIB in the second word.
SavedRegisters = $2A24

;; The return address of `PlaceSegment`.
SavedReturn = $2A34

;; Four digits of a constant that becomes a real.
RealDigits = $2A36

;; The exponent of a constant that becomes a real.
RealExponent = $2A38

;; R13 while a segment is read.
SavedPort = $2A3A

;; R15 while a segment is read.
SavedPlace = $2A3C

;; R12 while a segment is read.
SavedLoopToo = $2A3E

;; <NativeOrder> while a segment is read.
SavedOrder = $2A40

;; The words of a real constant that are left.
RealWords = $2A42

;; The address in the segment of a real constant.
RealAddress = $2A44

;; The environment vector (E_Vect) of the operating system: the number of its segments, and an E_Rec for each.
SystemVector = $2A46

;; The words at $83C6 that the console's keyboard scan keeps between two calls.
KeyScanWords = $2AA0

;; The part of the memory expansion that stays while the p-System runs: its header, for <StartCard::LoadCode>, is its
;; address and the one after it.
MainPart = $2AA6

;; The workspace and the address of <Clock>, for `blwp`.
ClockVector = $2AAA

;; <KeyboardVector> again, for <Clock>.
KeyboardVectorToo = $2AAE

;; The current segment's `Sib`.
CurrentSib = $2AB2

;; The current segment's `Erec`: the p-machine's register EREC.
CurrentRec = $2AB4

;; The first of the tasks that are ready to run: the p-machine's register READYQ.
ReadyQueue = $2AB6

;; The current segment's environment vector: the p-machine's register EVEC.
CurrentVector = $2AB8

;; The running task's `Tib`: the p-machine's register CURTASK.
CurrentTask = $2ABA

;; 1 while <EnterProcedure> gets ready to call machine code.
MachineCode = $2ABC

;; The address of the current segment's constants.
ConstantPool = $2ABE

;; Their offset in the segment.
ConstantPoolOffset = $2AC0

;; The number of the running procedure: the p-machine's register CURPROC.
CurrentProcedure = $2AC2

;; The bits from the first element on, for `BuildSubrange`.
FirstBits = $2AC4

UnusedTwo = $2AC6

;; The index of a name's last character, for `FindSymbol`.
NameEnd = $2AC8

UnusedNine = $2ACA

;; The address of a p-code that may have a fault, to run it again.
PcodeStart = $2ACC

;; 1 for the call of a formal procedure, whose three words come off the stack.
Formal = $2ACE

;; The bits up to the last element, for `BuildSubrange`.
LastBits = $2AD0

;; The place on the stack after both sets, for `CompareSets`.
SetsEnd = $2AD2

;; How many full words there are between the first element's and the last one's, for `BuildSubrange`.
FullWords = $2AD4

;; Not 0 when <FindSegment> is only to find a segment, not to set the interpreter for it.
OnlyLook = $2AD6

;; 1 if the first and the last element are in one word, for `BuildSubrange`.
InOneWord = $2AD8

;; The return address of a unit's routine that machine code calls.
UnitReturn = $2ADA

;; The return address of <EnterProcedure>.
EnterReturn = $2ADC

;; The address of the record for `FindSymbol`.
SymbolRecord = $2ADE

;; The E_Rec for a stack fault's message.
FaultRec = $2AE0

;; The current segment's address.
SegmentBase = $2AE2

;; The address of the current segment's procedure dictionary.
ProcedureDictionary = $2AE4

UnusedZero = $2AE6

;; Not 0 for a segment whose words have their high bytes first, as the 9900's.
NativeOrder = $2AE8

;; Not 0 when a call goes without a check of the stack: that of the error procedure.
NoStackCheck = $2AEA

;; The static link for the call of a procedure.
CallStaticLink = $2AEC

;; The address of the text for `FindSymbol`.
TextAddress = $2AEE

;; The bytes that a p-code needs on the stack.
StackNeeded = $2AF0

;; A word that several p-codes keep something in.
Work = $2AF2

;; Another word like <Work>.
WorkToo = $2AF4

;; What `ReadSegment` shows when a segment isn't where it should be. It puts the names and the unit's number in.
NotFoundMessage = $2AF6

SegmentName = $2B00

VolumeName = $2B1F

UnitDigits = $2B30

;; The parameters for clearing the console, writing the message and reading a key, for the stack.
MessageCalls = $2B50

;; The bytes of <MessageCalls>.
MessageCallsSize = $2B6A

Ten = $2B6C

;; SYSCOM, the record that the interpreter shares with the operating system. Its first word is IORESULT, the result of
;; the last operation with a unit.
Syscom = $2B6E

;; The number of an execution error that the interpreter found on its own.
ExecutionErrorNumber = $2B70

;; The unit of the system's volume: 14, the card's GROMs, and 4 once <StartSystem> has made the segments' records.
SystemUnit = $2B72

BeforeMessage = $2B74

;; Fault_Sem.Message_Sem, the semaphore that Faulthandler waits for: its count, and its first task.
FaultSemaphore = $2B7C

;; Fault_Sem.Message: the task, the segment's E_Rec, the words it needs, and <SEGMENT_FAULT> or <STACK_FAULT>.
FaultMessage = $2B80

;; The first segment in the code pool.
FirstSib = $2B88

;; Whether there is a pool in VDP RAM, 1 here, and words up to the clock.
SyscomRest = $2B8A

;; The low word of the clock, which counts the interrupts since the start.
ClockLow = $2BA4

;; The high word of the clock.
ClockHigh = $2BA6

;; SYSCOM's CRTCTRL and CRTINFO: the console's control characters, its size, and its keys, until the operating
;; system sets those of the file SYSTEM.MISCINFO.
ScreenControl = $2BA8

;; The key that throws the output away, until the file sets FCTN with 3.
FlushKey = $2BC0

;; The key for the end of a file: CTRL with C.
EndKey = $2BC1

;; The key that stops the output, and lets it go on, until the file sets FCTN with 5.
StopKey = $2BC2

;; The key that ends the program, until the file sets FCTN with 4.
BreakKey = $2BC3

OtherKeys = $2BC4

;; The key for capital letters, until the file sets FCTN with 6.
CapsKey = $2BCA

UnusedKeys = $2BCB

;; The main task's `Tib`.
MainTask = $2BD0

;; The numbers of a unit's operations: twice the place of the handler in the unit's table.
ReadOperation = $2BEC

WriteOperation = $2BEE

ClearOperation = $2BF0

StatusOperation = $2BF2

;; The last of the user's units, from 128 on: none.
LastUserUnit = $2BF4

;; The address of a table with the user's units' handlers, or 0.
UserHandlers = $2BF6

;; The address of a table with their blocks, as in <Pab>, or 0.
UserPabs = $2BF8

;; The address of a table with their devices, or 0.
UserDevices = $2BFA

;; The device of each unit, or 0 for a unit without blocks: 1 to 6 for disk drives, 16 for a volume in VDP RAM, 17 for
;; the card's GROMs, and from 18 on for the GROMs of cartridges.
UnitDevices = $2BFC

;; For each unit, the table of its handlers, or 0.
UnitHandlers = $2C20

;; The handlers for reading, writing, clearing and the status, each address or 0.
ConsoleHandlers = $2C68

DiskHandlers = $2C70

PrinterHandlers = $2C78

RemoteHandlers = $2C80

TapeHandlers = $2C88

;; The sound chip's commands for a generator's pitch, for its loudness, and for silence.
ToneCommands = $2C90

LoudnessCommands = $2C94

SilenceCommands = $2C98

;; The 1 is the number of characters in a PAB, too.
OneByte = $2C9C

;; The commands of music, for <PlayVoice>.
MusicCall = $2C9D

UnusedConstants = $2C9E

MusicJump = $2CA2

MusicEnd = $2CA4

MusicReturn = $2CA5

MusicGoto = $2CA6

MusicCallBy = $2CA8

MusicLoudness = $2CAA

;; The first byte of a card's ROM.
CardMark = $2CAC

;; The bit of a sprite's color that puts it 32 dots to the left.
EarlyClock = $2CAE

;; The commands for the VDP's registers 1 to 7: the screen's table at $0800, the colors at $0BC0, the characters at
;; $0000, and the sprites at $0C00 with patterns at $0000.
RegisterValues = $2CB0

;; The address of the 24 lines of 80 characters, of which the screen shows a window.
ScreenImage = $2CBE

CursorRow = $2CC0

Column = $2CC2

;; The cursor's address in the 80 columns.
CursorAddress = $2CC4

;; The characters in a line of the window.
WindowWidth = $2CC6

ScreenLines = $2CC8

;; The window: 0 for the one at the first column, and one more for each half of its width.
WindowNumber = $2CCA

;; The bytes that move when the screen scrolls.
ScrollSize = $2CCC

TapeBufferSize = $2CCE

;; The scans until a key that is down repeats.
RepeatTicks = $2CD0

;; The interrupts between two scans of the keyboard.
KeyInterval = $2CD2

;; The interrupts until the next scan.
KeyTicks = $2CD4

UnusedNumber = $2CD6

;; The result for an error that a device's routine reports.
DeviceError = $2CD8

;; The result for a unit or device that isn't there.
NoUnitError = $2CDA

UnusedEight = $2CDC

;; Where the data of a GROM ends: its last two bytes are a checksum.
GromEnd = $2CDE

;; The bytes from there to the next GROM.
GromHole = $2CE0

;; The address of the second part of a block from a GROM, or 0 for the first part.
GromPlace = $2CE2

;; The first byte of a volume in VDP RAM or a GROM.
VolumeMark = $2CE4

;; The bytes of a disk's sector.
SectorSize = $2CE6

;; The bytes of a block in VDP RAM.
VideoPartSize = $2CE8

;; The address in VDP RAM of the buffer for a sector or a record.
SectorBuffer = $2CEA

UnusedBuffer = $2CEC

;; The disk controller's errors, and the results for them.
DiskErrors = $2CEE

PrinterLineAddress = $2CF4

;; The PAB's operations to write and to read a record.
PabWrite = $2CF6

PabRead = $2CF8

;; For each kind of memory with p-code, the port it is read from: 0 for the memory expansion, then VDP RAM, the card's
;; GROMs, and the GROMs of cartridges, each of their bases at its own ports, but for the last one, which is base 4
;; again.
CodePorts = $2CFA

;; For each kind of memory, what R15 has for it.
CodePlaces = $2D20

;; For each kind of memory, the loop that runs p-code from there.
FetchLoops = $2D46

;; For each kind of memory, the address of its volume.
VolumePlaces = $2D6C

;; The words with only the bit 0 to 15 set.
Bits = $2D92

;; The handler of each p-code.
OpcodeTable = $2DB2

;; The interpreter's own routines for procedures of the KERNEL, by number, or 0 for the procedure in the operating
;; system.
IntrinsicTable = $2FB2

;; The KERNEL's procedure 26: turns the card off, and the console starts anew.
LeaveSystem = $2FFE

;; The KERNEL's procedure 27: puts the sound chip and the video chip as they were at the start, by <ResetPicture>.
ResetIntrinsic = $3018

;; For each letter, the first of the reserved words that start with it, and how many there are.
WordTable = $3026

;; The word for the letters that have none.
NoWord = $308E

;; The reserved words: eight characters, the number of the symbol for the compiler, and its number as an operator, 15
;; for none.
WordAnd = $3098

WordBegin = $30AC

WordCase = $30B6

WordDefiniti = $30CA

WordElse = $30F2

WordFor = $3110

GotoWord = $3138

WordIf = $3142

WordLabel = $316A

WordMod = $3174

WordNot = $317E

WordOf = $3188

WordPacked = $319C

WordRecord = $31C4

WordSeparate = $31D8

WordThen = $31F6

WordUnit = $3214

WordVar = $3232

WordWhile = $323C

;; The heart of the interpreter for p-code in VDP RAM or a GROM, which <FindSegment> puts in the scratchpad at
;; <NEXT_OPCODE>: it takes the next p-code and goes to its handler's fetch routine, which gets the operands and goes to
;; the handler.
;;
;; In: R8 = the p-code's address; R13 = the port that has the next byte
;; Out: R1 = the p-code, twice; R2 = the handler; R3, R4, R5 = the operands, the last one in R3
;; Entry: TwoBytes = <TAKE_TWO_BYTES>; OneByte = <TAKE_BYTE>; TwoBytesBig = <TAKE_TWO_BYTES_BIG>;
;; ByteBig = <TAKE_BYTE_BIG>; Big = <TAKE_BIG>, for an operand of one byte up to 127, or two bytes
PortLoop = $3250

.scope PortLoop

TwoBytes = $325E

OneByte = $3266

Run = $326E

TwoBytesBig = $3270

ByteBig = $3278

Big = $3280

Long = $328C

.endscope


;; As <PortLoop>, for p-code in the memory expansion. The `nop` keep the routines where they are in the other loop.
MemoryLoop = $3298

.scope MemoryLoop

TwoBytes = $32A6

OneByte = $32AE

TwoBytesBig = $32B8

ByteBig = $32C0

Big = $32C8

Long = $32D2

.endscope


;; The interrupt routine, for the VDP's 60 interrupts a second: it counts the time, turns the screen off after a long
;; time without a key, runs the other cards' interrupt routines, moves the sprites, plays the music and scans the
;; keyboard.
Clock = $32DC

.scope Clock

Counted = $32EE

StillOn = $3306

NextCard = $3318

NextRoutine = $332E

CardsDone = $333E

NoCard = $3344

NextVoice = $334A

Keyboard = $335E

Leave = $3368

.endscope


;; Looks for a device's routine, or a subprogram, in the other cards. A list in a card's ROM has for each the next one's
;; address, the routine, and the name after its length.
;;
;; In: R6 = the PAB's address; R8 = the name's length, in the high byte; R10 = where a card's ROM has the list's
;;   address, in the low byte: 8 for devices, 10 for subprograms
;; Out: R7 = the routine, or 0 if there is none; R9 = the card's CRU address; R10 = the same, and in the high byte 1
;;   more for each routine found; the block at Pab = the same, to find it faster the next time
;; Uses: R3, R4, R5, R12
;; Entry: NextCard = goes on with the card after the one in R12
FindDevice = $337E

.scope FindDevice

TestCard = $3386

NextCard = $3392

HasRom = $33A4

NextName = $33AC

NextCharacter = $33D0

Store = $33E2

.endscope


;; The workspace and address of <CallDevice>.
CallDeviceVector = $33F6

;; Runs another card's device routine or subprogram with the PAB of <Pab>. Its block in VDP RAM starts with the eight
;; bytes of R7 to R10 for <FindDevice>, and then has the PAB.
;;
;; In: DeviceOperation = the operation, in the high byte
;; Out: R0 = the result, 0 for no error
CallDevice = $33FA

.scope CallDevice

Found = $342C

Save = $3434

Run = $343E

Result = $347E

Done = $3498

NoDevice = $349A

NotThis = $34A0

.endscope


;; Reads from a unit, for machine code, by `bl`: the stack has the parameters as for <TransferUnit>.
UnitRead = $34AC

;; UNITREAD, the KERNEL's procedure 18.
ReadIntrinsic = $34B6

;; Writes to a unit, for machine code: the stack has the parameters as for <TransferUnit>.
UnitWrite = $34C4

;; UNITWRITE, the KERNEL's procedure 19.
WriteIntrinsic = $34CE

;; Clears a unit, for machine code: the stack has its number.
UnitClear = $34DC

;; UNITCLEAR, the KERNEL's procedure 34.
ClearIntrinsic = $34E6

;; Gets a unit's status, for machine code: the stack has the parameters as for <UnitStatus>.
UnitStatusCall = $34EE

;; UNITSTATUS, the KERNEL's procedure 36.
StatusIntrinsic = $34F8

;; UNITBUSY, the KERNEL's function 31: always false, as all operations end before the program goes on.
UnitBusy = $3500

;; UNITWAIT, the KERNEL's procedure 33: takes the unit's number off the stack.
UnitWait = $350A

;; Ends a unit's operation: turns the first bank on, and goes to the next p-code or back to the machine code.
EndUnit = $3510

.scope EndUnit

ToMachineCode = $3522

.endscope


;; Turns the ROM's second bank on.
SecondBank = $352C

;; Turns the ROM's first bank on.
;; Entry: Restore = <SavedLoop> has R12
FirstBank = $353C

.scope FirstBank

Restore = $3540

.endscope


;; RELOCSEG, the KERNEL's procedure 4: <Relocate> in the second bank.
RelocateIntrinsic = $354C

.scope RelocateIntrinsic

Relocated = $3558

.endscope


;; The execution error for a list that <Relocate> doesn't know.
BadRelocation = $355E

;; The end of the start: clears the 80 columns, whose memory the start's code was in, and starts the p-machine.
ClearScreenImage = $3568

.scope ClearScreenImage

NextWord = $3574

.endscope


;; Only returns.
MainPartReturn = $357E

;; The address after the part that stays.
MainPartEnd = $3580

;; A word that keeps the card off, when a program has put the first letters of <StartCard::NoGo> there.
CardSwitch = $38FA

;; Cleared at the start. Nothing else uses it.
ErrorNumber = $3900

;; Another card's ROM.
CardRom = $4000

;; The header by which the console finds the card: the mark $AA, the version, and the lists.
Header = $4000

PowerUpItem = $4010

UnusedWord = $4014

;; The top of the p-machine's stack, in the memory expansion.
RamStackTop = $4016

;; The block where the operating system's file starts on the card's volume.
SystemBlock = $4018

;; Addresses that programs for this ROM's version can use. Nothing here reads them.
RoutineTable = $401A

;; At power-up: loads the first part of the RAM's code from the GROMs and starts the p-System with it. It returns to the
;; console, which then starts as without the card, when <CardSwitch> has the first letters of `NOGO`.
;;
;; Entry: LoadCode = loads a part of the RAM's code: R4 = the GROMs' port for addresses
StartCard = $4038

.scope StartCard

NoGo = $406C

LoadCode = $4070

NextHeaderByte = $4078

NextByte = $408A

Return = $4092

.endscope


;; Characters, the ends of the letters' and the digits' ranges first.
CapitalA = $4094

CapitalZ = $4095

DigitZero = $4096

DigitNine = $4097

SmallA = $4098

SmallZ = $4099

Underscore = $409A

Dollar = $409B

;; The difference of a small and a capital letter.
CaseBit = $409C

CarriageReturn = $409D

LineFeed = $409E

DleCharacter = $409F

FormFeed = $40A0

Blanks = $40A2

;; The bytes from one reserved word's name to the next one's, for `FindSymbol`.
WordEntrySize = $40A4

UnusedBit = $40A6

;; False, and 0.
False = $40A8

;; The pointer to nothing.
Nil = $40AA

NoError = $40AC

MinusOne = $40AE

OneWord = $40B0

;; The bytes of a disk's block.
BlockSize = $40B2

;; What a segment's activity gets for each call.
ActivityStep = $40B4

;; True, and 1.
True = $40B6

NoKey = $40B8

;; The bits of a word.
Sixteen = $40BA

Zero = $40BC

;; The words with their lowest 0 to 16 bits set.
LowBits = $40BE

;; `sla R1` by 0 to 15 bits: an `x` runs the instruction at twice the count.
ShiftsLeft = $40E0

;; `srl R3` by 0 to 15 bits, for `x`.
ShiftsRight = $4100

;; `src R0`, which turns R0 0 to 15 bits to the left, for `x`.
Rotations = $4120

;; Sets the GROM's or the video chip's address to the p-code at R8, and goes on with it.
;;
;; In: R8 = the next p-code's address; R12 = <NEXT_OPCODE>; R13 = the port that the code is read from; R15 = where the
;;   code is: 1 in the GROMs, $FFFF in VDP RAM, and 0 in the memory expansion
;; Entry: Next = the p-codes that need the address set come here; SetAddress = only sets the address
GoOnReading = $4140

.scope GoOnReading

Next = $4142

SetAddress = $4144

Return = $4156

InGrom = $4158

.endscope


;; Reads a word of a segment, whose bytes are in the segment's own order.
;;
;; In: R1 = the address; R13 = the port; R15 = where the segment is; NativeOrder = not 0 when the segment has its high
;;   bytes first
;; Out: R1 = the address after it; R2 = the word
;; Uses: R2
;; Entry: ReadHeaderWord = the same, but in the memory expansion always with the high byte first
ReadSegmentWord = $4166

.scope ReadSegmentWord

Return = $4176

ReadHeaderWord = $4178

FromPort = $4180

InGrom = $4190

Read = $419C

HighFirst = $41AC

.endscope


;; The workspace and the address of <ReadKeyboard>, for `blwp`.
KeyboardVector = $41B6

;; Scans the keyboard and stores a new key's character in the queue of characters typed ahead. The characters that the
;; system watches for act at once: they stop the console's output, throw it away, end the program, move the window over
;; the screen's 80 columns, and choose capital letters. While the output is stopped, it waits here for the next key.
;;
;; Out: Stopped, Flushing, CapsOnly, WindowNumber = changed by their keys; R6 = the queue's flags; R7 = the place for
;;   the next key; R12 of PmeWs = <UserBreak>, after the character that ends the program
ReadKeyboard = $41BA

.scope ReadKeyboard

SameKey = $41D8

NewKey = $41E4

NotFlush = $4212

NotStop = $421E

NotBreak = $423C

NotCapitals = $4248

HasRoom = $4254

Store = $426A

NotFull = $4286

Leave = $428A

WindowRight = $4292

WindowLeft = $42B0

Show = $42BA

.endscope


;; Scans the keyboard for one key.
;;
;; Out: KeyCode = the key's character, or $FF for none; GplStatus = $20 for a new key, 0 for one that is still down
;; Uses: R0, R1, R2, R3, R4, R5, R6, R9, R12
;; Entry: ConsoleScan = uses the console's routine, whatever <KeyUnit> is
ScanKeys = $42C2

.scope ScanKeys

ConsoleScan = $42CE

Done = $431C

TableScan = $431E

Column = $4322

NotShift = $434C

NotAlone = $4354

NextColumn = $435A

ShiftDown = $4378

NoShift = $437E

Found = $4396

Row = $439A

InTable = $43B0

NewKey = $43CC

Character = $43D4

Read = $43F2

.endscope


;; Moves the sprites that a program has set in motion, at each interrupt. A sprite has eight bytes in VDP RAM from $0C80
;; on:
;;
;; - +0: the fractions of its row and column, in 16ths, a byte each.
;; - +2: its speeds down and to the right, a byte each, in 16ths of a dot per interrupt.
;; - +4: the interrupts until its next step, or 0 to go on for ever.
;; - +6: the address of the next step, a `SpriteStep`, or 0 to end there.
;;
;; In: SpritesMoving = the sprites that move
;; Out: SpriteTicks = counted
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R12
MoveSprites = $43FA

.scope MoveSprites

NotTouched = $4408

Count = $4412

Start = $4416

NextSprite = $442A

Done = $4436

NextWord = $443C

Test = $4446

Moving = $448A

Down = $448E

Step = $44B2

NoPattern = $44BC

NoColor = $44D0

NotEarly = $44E0

NoEarly = $44E4

NoRow = $44EC

NoColumn = $44F8

NoRowSpeed = $4500

NoColumnSpeed = $450C

Write = $4518

.endscope


;; Moves a sprite for one interrupt, down or to the right.
;;
;; In: R2 = the fraction in 16ths, in the high byte; R3 = the speed, in the high byte; R6 = the row or column, in the
;;   high byte
;; Out: R2, R6 = after the move, in the high bytes
;; Uses: R8, R9
MoveOneWay = $4538

;; Plays the music of one sound generator for one interrupt. Music is bytes:
;;
;; - $00 to $3F, and the byte after it: a tone's pitch in Hz, or for the noise generator its kind, 0 to 7.
;; - $40 to $5F: a note of 1 to 32 times the tempo, 0 for 32, held to its end.
;; - $60 to $7F: a note that is silent for its last eighth.
;; - $80: the end. $81: back to the music that called this one, or the end.
;; - $90 to $9F: a number that nothing uses.
;; - $A0 and a byte: the loudness, 0 to 15.
;; - $C0 and a word: a jump. $C1 and a word: a call. Both count from the music's start and its four-byte header.
;; - $C2 and an address: goes to other music. $C3 and an address: calls it.
;; - All others are skipped with their operands: a byte for $B0, a word from $C4 on, and three bytes from $E0 on.
;;
;; In: R1 = the generator, 0 to 3, 3 for noise
;; Keeps: R1
;; Uses: R0, R2, R3, R4, R5
PlayVoice = $4556

.scope PlayVoice

NextUnit = $456E

Note = $4574

Silent = $4592

Done = $4598

Loudness = $459A

Silence = $45A2

NextNote = $45A8

NextByte = $45AC

NotJump = $45B8

Divide = $45E0

Noise = $45FE

Length = $4610

Multiply = $4622

Start = $4636

Whole = $4642

Command = $4646

SetLoudness = $4660

GoBack = $4678

End = $467E

Pop = $4690

Articulation = $46B2

LongCommand = $46BE

NotJumpBy = $46E4

NotCallBy = $4708

NotGoto = $4724

Push = $4742

Save = $4750

Go = $4766

SkipThree = $476A

SkipTwo = $476C

.endscope


;; The bytes at the start of music, before its first note.
MusicHeader = $4772

;; The workspace and address of <VdpRead>, for `vdpRead`.
VdpReadVector = $4774

;; Reads from VDP RAM, for `vdpRead`: three words after the `blwp` say from where, to where and how many bytes.
;;
;; In: VdpWs = has the VDP's address port in R10
;; Uses: R1, R2, R3, R9
VdpRead = $4778

.scope VdpRead

Next = $4784

.endscope


;; The workspace and address of <VdpWrite>, for `vdpWrite`.
VdpWriteVector = $478E

;; Writes to VDP RAM: the words after the `blwp` say where the bytes are, where they go, and how many.
;;
;; In: VdpWs = has the VDP's address port in R10
;; Uses: R1, R2, R3, R9
;; Entry: TakeTwo = the first word is in R1 already; Start = all three are
VdpWrite = $4792

.scope VdpWrite

TakeTwo = $4794

Start = $4798

Next = $479E

Done = $47A6

.endscope


VdpWriteFromVector = $47A8

;; As <VdpWrite>, for `vdpWriteFrom`: the first word says where the buffer's address is.
VdpWriteFrom = $47AC

VdpWriteWithVector = $47B2

;; As <VdpWrite>, for `vdpWriteWith`: all three words are addresses of the values. It writes nothing for a length of 0.
VdpWriteWith = $47B6

;; Sets the VDP's address for writing.
;;
;; In: R9 = the address, or a register's value and command; R10 = the VDP's address port
;; Out: R9 = the address with the bit for writing
;; Entry: ForRead = sets it for reading, or as R9 has it
SetVdpWrite = $47C4

.scope SetVdpWrite

ForRead = $47C8

.endscope


;; Copies the window of the 80 columns that <WindowNumber> says to the screen.
;;
;; In: VdpWs = has the VDP's address port in R10
ShowWindow = $47D2

ShowWindowVector = $47D8

CopyWindow = $47DC

.scope CopyWindow

NextRow = $47F6

NextCharacter = $47FC

.endscope


;; The console's bell: plays <BellSound>.
;;
;; Uses: R1, R2, R3, R4
Beep = $480E

.scope Beep

NextStep = $4812

NextByte = $4816

Wait = $4824

Count = $4828

Done = $4832

.endscope


;; The bell: how many bytes for the sound chip and the bytes, then how long to wait, or 0 for the end.
BellSound = $4834

;; Goes on here after the character that ends a program: an execution error with the number in <ExecutionErrorNumber>.
UserBreak = $4840

;; Reports a fault or an error that a p-code found. For a fault, the operating system's Faulthandler gets the segment or
;; the stack ready, and the p-code runs again. For an error it calls the KERNEL's procedure for execution errors.
;;
;; In: R5 = the segment's E_Rec for <SEGMENT_FAULT>; the word after the call = <SEGMENT_FAULT>, <STACK_FAULT> or the
;;   error's number
;; Entry: WithNumber = the number is in R1
ExecutionError = $484A

.scope ExecutionError

WithNumber = $4850

NotSegment = $4860

Fault = $4876

Error = $488E

.endscope


;; `NAT` (168): runs the machine code that follows, from the next even address. The code returns by `bl *R11` right
;; before the next p-code.
EnterNative = $48B6

;; `NAT`-INFO (169): skips the information on machine code: as many bytes as its operand says.
SkipNativeInformation = $48C4

;; No p-code (64 to 95, 170, 175, 247 to 254): an execution error, "unimplemented instruction".
NoOpcode = $48CC

;; `BPT` (158): the execution error for a breakpoint.
BreakPoint = $48D4

;; `TJP` (241): jumps if the word on the stack is odd, which is true.
JumpIfTrue = $48DC

;; `FJP` (212): jumps if the word on the stack is even, which is false.
;; Entry: Short = jumps by the signed byte in R3
JumpIfFalse = $48E6

.scope JumpIfFalse

Short = $48F0

Negative = $48F6

Forward = $48FA

.endscope


;; `UJP` (138): jumps by a signed byte.
Jump = $48FE

;; `EFJ` (210): jumps if the two words on the stack differ.
JumpIfNotEqual = $4904

;; `NFJ` (211): jumps if the two words on the stack are the same.
JumpIfEqual = $490C

;; `UJPL` (139): jumps by a word, low byte first. After a jump, the interpreter lets the interrupts in.
;; Entry: Go = jumps by the bytes in R3 and R4; Interrupts = goes on after a jump, once an interrupt that waits is
;; served
JumpLong = $4914

.scope JumpLong

Go = $4916

Interrupts = $491C

None = $492C

Done = $492E

.endscope


;; `FJPL` (213): jumps by a word if the word on the stack is even.
JumpLongIfFalse = $4932

;; `XJP` (214): jumps by the entry of a table for the value on the stack: the table has the lowest value, the highest
;; one and a distance for each, and its operand is its place in the segment's constants.
CaseJump = $493C

.scope CaseJump

Done = $4964

.endscope


;; SLDC (0 to 31): pushes the constant that the opcode is, 0 to 31.
LoadShortConstant = $4968

;; SLDL (32 to 47): pushes the local variable 1 to 16.
LoadShortLocal = $4972

;; SLDO (48 to 63): pushes the global variable 1 to 16.
LoadShortGlobal = $497E

;; SIND (120 to 127): pushes the word 0 to 7 words after the address on the stack.
LoadShortIndexed = $498A

;; NOP (156, 255): does nothing.
NoOperation = $4996

;; LDB (167): pushes the byte at an index from an address.
LoadByte = $4998

;; STB (200): stores a byte at an index from an address.
StoreByte = $49A6

;; IND (230): pushes the word at an offset in words from the address on the stack.
LoadIndexed = $49BA

;; INC (231): adds an offset in words to the address on the stack.
Increment = $49C4

;; `IXA` (215): adds an index, times the element's size in words, to the address on the stack.
IndexArray = $49CC

.scope IndexArray

Done = $49D8

.endscope


;; `LDCN` (152): pushes the pointer NIL.
LoadNil = $49DA

;; `LDCI` (129): pushes a word, low byte first.
LoadConstantWord = $49E2

;; `LDL` (135): pushes a local variable.
LoadLocal = $49EE

;; `LLA` (132): pushes a local variable's address.
LocalAddress = $49FC

;; SLLA (96 to 103): pushes the address of the local variable 1 to 8.
ShortLocalAddress = $4A08

.scope ShortLocalAddress

FromMark = $4A12

.endscope


;; `STL` (164): stores in a local variable.
StoreLocal = $4A1A

;; SSTL (104 to 111): stores in the local variable 1 to 8.
StoreShortLocal = $4A22

;; `LDO` (133): pushes a global variable.
LoadGlobal = $4A30

;; `LAO` (134): pushes a global variable's address.
GlobalAddress = $4A3E

;; `SRO` (165): stores in a global variable.
StoreGlobal = $4A4E

;; SLOD1 (173): pushes a variable of the procedure that has this one in it.
LoadOneOut = $4A5A

;; SLOD2 (174): pushes a variable of the procedure two levels out.
LoadTwoOut = $4A62

;; `LOD` (137): pushes a variable of a procedure some levels out.
LoadIntermediate = $4A6A

.scope LoadIntermediate

Outwards = $4A6C

NextLevel = $4A6E

.endscope


;; LDA (136): pushes the address of a variable some levels out.
IntermediateAddress = $4A80

.scope IntermediateAddress

NextLevel = $4A84

.endscope


;; STR (166): stores in a variable some levels out.
StoreIntermediate = $4A98

.scope StoreIntermediate

NextLevel = $4A9C

.endscope


;; `STO` (196): stores a word at an address.
StoreIndirect = $4AAC

;; Finds a global variable of another segment.
;;
;; In: R3 = the variable's number; R4 = the segment's number in the environment
;; Out: R4 = the address of the word <Mscw::PROCEDURE> bytes before it
FindExternal = $4AB8

;; `LDE` (154): pushes a global variable of another segment.
LoadExternal = $4ACA

;; `LAE` (155): pushes the address of another segment's global variable.
ExternalAddress = $4AD8

;; `STE` (217): stores in another segment's global variable.
StoreExternal = $4AE8

;; LDM (208): pushes words from an address, up to 255.
LoadMultiple = $4AF4

.scope LoadMultiple

Next = $4B1C

Done = $4B26

.endscope


;; `STM` (142): stores the words on the stack at the address under them.
StoreMultiple = $4B28

.scope StoreMultiple

Next = $4B34

Done = $4B3A

.endscope


;; LSL (153): pushes the static link some levels out, for the call of a procedure that is a parameter.
LoadStaticLink = $4B3E

.scope LoadStaticLink

NextLevel = $4B46

Push = $4B4C

.endscope


;; LDCB (128): pushes a constant from 0 to 255.
LoadConstantByte = $4B52

;; MOV (197): copies words to an address from another one, or from the segment's constants, turning the bytes of words
;; around if the segment has them so.
Move = $4B5A

.scope Move

InMemory = $4B6E

NextTurned = $4B7C

Next = $4B88

Done = $4B8E

FromSegment = $4B90

NextLowFirst = $4BA8

Restore = $4BB4

NextHighFirst = $4BBA

.endscope


;; The bytes of a real.
RealSize = $4BCA

;; `LDCRL` (242): pushes a real of the segment's constants.
LoadRealConstant = $4BCC

.scope LoadRealConstant

Offset = $4BDE

.endscope


;; `LDC` (131): pushes words of the segment's constants.
LoadConstants = $4BEC

.scope LoadConstants

Address = $4BFE

Length = $4C0A

NotNone = $4C10

Go = $4C18

.endscope


;; `LCO` (130): pushes the offset in the segment of a constant.
ConstantOffset = $4C30

;; `SWAP` (189): exchanges the two words on the stack.
Swap = $4C3E

;; `DUP1` (226): pushes the word on the stack again.
Duplicate = $4C4C

;; `DUPR` (198): pushes the real on the stack again.
DuplicateReal = $4C56

;; `LPR` (157): pushes a register of the p-machine. Its number is a word's in the running task's TIB, once the registers
;; are stored there, or negative: -1 for the running task, -2 for the environment vector, -3 for the first task that is
;; ready.
LoadRegister = $4C6A

.scope LoadRegister

Global = $4C80

.endscope


;; `SPR` (209): stores in a register of the p-machine, numbered as for <LoadRegister>.
StoreRegister = $4C88

.scope StoreRegister

Global = $4CA4

.endscope


;; SCPI1 (239): calls a procedure of the segment that is one level out.
CallOneOut = $4CAA

;; SCPI2 (240): calls a procedure of the segment that is two levels out.
CallTwoOut = $4CB2

.scope CallTwoOut

Go = $4CB8

.endscope


;; `CIP` (146): calls a procedure of the segment that is some levels out.
CallIntermediate = $4CC8

;; `CLP` (144): calls a procedure that is in this one.
CallLocal = $4CDC

;; `CGP` (145): calls a procedure of the segment's outer level.
CallGlobal = $4CE4

.scope CallGlobal

Go = $4CEA

Known = $4CF2

.endscope


;; `CXI` (149): calls a procedure some levels out in another segment.
CallExternalIntermediate = $4D06

.scope CallExternalIntermediate

Level = $4D1A

.endscope


;; `CXL` (147): calls a procedure in this one, in another segment.
CallExternalLocal = $4D22

;; SCXG1 (112): calls a procedure of the KERNEL, or the interpreter's own routine for it.
CallKernel = $4D2A

;; SCXG (113 to 119): calls a procedure of the segment 2 to 8.
CallSegment = $4D36

.scope CallSegment

Go = $4D40

.endscope


;; `CXG` (148): calls a procedure of another segment's outer level.
;; Entry: Find = calls it, with its number in R3 and the segment's in R5; Enter = calls it, with the segment's E_Rec in
;; R5 and its address in R4
CallExternalGlobal = $4D4E

.scope CallExternalGlobal

NotKernel = $4D5A

External = $4D5E

Find = $4D6A

Enter = $4D6E

.endscope


;; `CFP` (151): calls a procedure that is a parameter: the stack has its number, its segment's E_Rec and its static
;; link.
CallFormal = $4D80

;; Goes to the interpreter's own routine for a procedure of the KERNEL, if there is one.
;;
;; In: R3 = the procedure's number
;; Keeps: R3
;; Uses: R2
FindIntrinsic = $4DA0

.scope FindIntrinsic

NotHere = $4DB0

Done = $4DB2

.endscope


;; Finds the activation record of a procedure some levels out, for a call's static link.
;;
;; In: R4 = the levels
;; Out: CallStaticLink = the record's address
;; Uses: R2, R4
FindLevel = $4DB4

.scope FindLevel

NextLevel = $4DBA

Found = $4DC0

.endscope


;; Calls a procedure: makes room for its variables on the stack and puts an activation record, a `Mscw`, under them. The
;; word before a procedure's code is the number of its variables' words, and negative for a procedure of machine code.
;;
;; In: R3 = the procedure's number; R4 = the address of its segment's procedure dictionary; R5 = the segment's E_Rec;
;;   R6 = the segment's address; CallStaticLink = the static link; PcodeStart = the p-code's address, to run it again
;; Out: R8, R9, R10, CurrentProcedure = the procedure's
EnterProcedure = $4DC6

.scope EnterProcedure

Size = $4DF4

Enough = $4E0A

NoFormal = $4E1C

Pcode = $4E38

.endscope


;; Makes a segment the current one.
;;
;; In: R5 = its E_Rec; R6 = its address
;; Out: R14, CurrentRec, CurrentVector, CurrentSib, SegmentBase = the segment's
;; Uses: R2, R5
;; Entry: Count = only makes the segment more active, so that it stays in the pool
EnterSegment = $4E6C

.scope EnterSegment

Count = $4E86

Done = $4E96

.endscope


;; Checks that the stack has room, and leaves 80 bytes. Without it, there is a fault and the p-code runs again.
;;
;; In: StackNeeded = the bytes
;; Uses: R4
NeedStack = $4E98

.scope NeedStack

TooSmall = $4EB0

Done = $4EC2

.endscope


;; Finds a segment and sets the interpreter for the memory that it is in. A segment on a disk comes to the pool, by
;; a fault if there is no room for it, after which the p-code runs again. One in a GROM runs from there.
;;
;; In: R5 = the segment's number in the environment
;; Out: R4 = the segment's address; R5 = its E_Rec; R13 = the port for its code; R15 = where it is
;; Uses: R0, R1, R2
;; Entry: Known = R5 is the E_Rec
FindSegment = $4EC4

.scope FindSegment

Known = $4ECC

NotInMemory = $4EDA

Fault = $4EE0

PcodeOnly = $4EEA

FromDisk = $4EFC

Pool = $4F16

NextSegment = $4F1C

NotLocked = $4F26

Counted = $4F2C

InPool = $4F4A

FromGrom = $4F50

FromVideo = $4F7E

ReadAddress = $4F8C

Kind = $4F94

Set = $4FA8

NextWord = $4FC2

Done = $4FC8

.endscope


;; Finds the current segment's constants and procedures, and its byte order, from its first words: a `Segment`.
;;
;; In: R4 = the segment's address
;; Out: R4, ProcedureDictionary = its procedure dictionary's address; ConstantPool = its constants' address;
;;   ConstantPoolOffset = their offset; NativeOrder = not 0 for its high bytes first
;; Uses: R0, R1, R2
SetSegmentTables = $4FCA

.scope SetSegmentTables

Known = $4FE8

.endscope


UnusedWords = $4FFC

;; Writes the characters for UNITWRITE. After a DLE character comes a number of blanks, plus 32, and a carriage return
;; gets a line feed, unless the control word says otherwise.
;;
;; In: R0 = the control word; R2 = the length; R3 = the text; R4 = the unit
WriteText = $5000

;; UNITREAD and UNITWRITE, the KERNEL's procedures 18 and 19. The stack has the control word, the block, the length, the
;; buffer's index and address, and the unit.
;;
;; In: UnitCall = the operation
TransferUnit = $509C

;; UNITCLEAR, the KERNEL's procedure 34. The stack has the unit.
ClearUnit = $5196

;; UNITSTATUS, the KERNEL's procedure 36. The stack has the control word, the address for the status, and the unit.
UnitStatus = $51BC

;; The workspace and address of <CallUnit>, for `callUnit`.
CallUnitVector = $51E8

;; Runs a unit's operation, for `callUnit`: the word after the `blwp` is the address of its parameters, a `Unit`. A
;; handler ends with `rtwp`, and has the parameters' address in R10.
CallUnit = $51EC

;; Clears CONSOLE and SYSTERM: rings the bell, throws away the characters typed ahead, and for CONSOLE puts the sound
;; chip and the video chip as they were at the start.
ClearConsole = $5270

;; Makes the sound generators silent, sets the video chip's registers, and takes the sprites off the screen.
;;
;; Uses: R0, R1, R2, R3, R4, R5
ResetPicture = $52B2

;; Writes a word to the VDP's address port.
;;
;; In: R2 = the word; R3 = the port
WriteVdpAddress = $534E

;; A sprite's entry below the screen's last line.
HiddenSprite = $5358

;; The commands that make the four sound generators silent.
SilentVoices = $535C

;; Gives the number of characters typed ahead, or 0 for the status of the output.
ConsoleStatus = $5360

;; Reads a character from the keyboard. While there is none, the cursor blinks.
ConsoleRead = $538E

;; Puts a character at the cursor, in the 80 columns and on the screen.
;;
;; In: R2 = the character, in the high byte
;; Keeps: R1, R2
;; Uses: R3, R4, R5
ShowAtCursor = $5436

;; Writes a character to the console, or does what a control character says.
ConsoleWrite = $547E

;; Gives the status of a unit with blocks: no characters, and the disk's sectors and tracks. A volume in VDP RAM or a
;; GROM has one track, whose sectors are its blocks.
DiskStatus = $5652

;; Checks that there is a volume in a unit with blocks: it reads a disk's sector 4, or compares the first byte in VDP
;; RAM or a GROM with <VolumeMark>.
;;
;; Out: LastCharacters = 0 for the unit, or $FF for no volume
DiskClear = $568C

;; Gets the parameters for <DiskRead> and <DiskWrite>, and ends the operation if the unit has no volume.
;;
;; Out: R1 = the buffer; R2 = the length; R3 = the block, or for a disk its sector; R4 = the control word; R8 = the
;;   VDP's address port; R9 = the device; DiskUnit = the drive; DiskBuffer = <SectorBuffer>
;; Entry: NoVolume = the error for no volume
GetBlockCall = $56F4

.scope GetBlockCall

NoVolume = $5736

.endscope


;; The result for writing to a volume that isn't a disk.
BadMode = $573E

;; Writes blocks to a disk, by the sector. The first two bits of the control word say where they come from: 0 for the
;; memory expansion, 1 for the code pool in VDP RAM, and 2 or 3 for a code pool in GRAMs.
DiskWrite = $5740

;; Reads blocks from a disk, from VDP RAM or from a GROM. The first two bits of the control word say where they go: 0
;; for the memory expansion, 1 for the code pool in VDP RAM, and 2 or 3 for a code pool in GRAMs.
DiskRead = $5796

;; Reads or writes a disk's sector by the disk controller's subprogram.
;;
;; In: R3 = the sector; R11 = where it goes on if there was no error; DiskReading = the direction
;; Out: R2 = the length less a sector; R3 = the next sector
;; Uses: R0, R6, R12
MoveSector = $5892

;; Reads the number of the last block of the volume in VDP RAM, or ends the operation if there is none.
;;
;; Out: R0 = the number
;; Uses: R6
FindVideoVolume = $58D6

;; Reads the number of the last block of the volume in a GROM, or ends the operation if there is none.
;;
;; In: R9 = the device
;; Out: R0 = the number; R5 = the GROM's port for addresses; R12 = the volume's address
;; Uses: R6, R7
FindGromVolume = $58FC

;; Copies bytes in VDP RAM.
;;
;; In: R0 = from where; R1 = to where; R7 = how many; R8 = the VDP's address port
;; Out: R0, R1 = the addresses after them
;; Uses: R5, R7
CopyVideo = $592C

;; Copies bytes from VDP RAM to a GRAM. Its address goes out for each byte.
;;
;; In: R5 = 0; R6 = the GRAM's address; R7 = how many; R8 = the VDP's address port, set for reading
;; Out: R6 = the address after them
;; Uses: R5, R7
VideoToGram = $5952

;; Copies bytes from a GRAM to VDP RAM.
;;
;; In: R5 = 0; R6 = the GRAM's address; R7 = how many; R8 = the VDP's address port, set for writing
;; Out: R6 = the address after them
;; Uses: R5, R7
GramToVideo = $5970

;; Sets the VDP's address to <SectorBuffer>.
;;
;; In: R0 = $4000 for writing, 0 for reading; R8 = the VDP's address port
;; Entry: Whole = R0 is the address
SetBufferAddress = $59A6

.scope SetBufferAddress

Whole = $59AA

.endscope


;; Reads a word from a GROM.
;;
;; In: R5 = the GROM's port for addresses; R6 = the address
;; Out: R0 = the word
ReadGromWord = $59B4

;; Opens the printer's file, and gets the length of its line from the PAB.
PrinterClear = $59CA

;; Puts a character in the printer's line. A carriage return, or a full line, sends it. A line feed after a carriage
;; return does nothing, and another one sends the line and keeps the place in it. A form feed sends the line and five
;; empty ones.
PrinterWrite = $59FA

;; Writes the printer's line, as a record of its file.
;;
;; Out: R10 = has the device's result in <Unit::RESULT>
;; Uses: R3
WritePrinterLine = $5A8C

;; Opens the file for the printer, the remote line's input or its output.
RemoteClear = $5AB4

;; Reads a character from the remote line.
RemoteRead = $5ABE

;; Writes a character to the printer or the remote line.
RemoteWrite = $5AD8

;; Has the device do the operation in <DeviceOperation>.
;;
;; Out: R10 = has the device's result in <Unit::RESULT>
CallFile = $5B04

;; Starts the tape again: with no characters in its buffer, and its motor off.
TapeClear = $5B10

;; Writes to the tape. The unit 31 takes a character: it goes to the buffer, which is written when it is full and after
;; the character for the end. The unit 128 takes a block of memory.
TapeWrite = $5B22

;; Reads from the tape: a character from the buffer for the unit 31, a block of memory for the unit 128.
TapeRead = $5B68

;; Writes or reads the tape's buffer.
;;
;; In: R4 = <TapeSaveVector> or <TapeLoadVector>
;; Uses: R2, R3
MoveTapeBuffer = $5B98

;; Writes or reads the block of the unit 128, and ends the operation. For the unit 31 it does nothing.
;;
;; In: R4 = <TapeSaveVector> or <TapeLoadVector>
MoveTapeBlock = $5BAA

TapePromptVector = $5BC8

;; Shows what to do with the recorder, in a box of asterisks at the top of the screen, and waits for a key.
;;
;; In: TapeWs = has the message's address in R0
;; Uses: R0, R1, R2, R3, R4, R5, R6, R9, R12
TapePrompt = $5BCC

;; The port of the card's GROMs.
CardGromPort = $5BFC

;; Here are the card's GROMs, as at `GromPorts`.
GromPortsToo = $5BFC

;; The end of <TapePrompt>: waits until no key is down, for a key, and until it is let go.
WaitForKey = $5C00

;; The workspace and address of <SaveTape>.
TapeSaveVector = $5C38

;; Writes a block of memory to the cassette, in the console's format: 768 zero bytes, a byte $FF, the number of records
;; twice, then each record twice. A record is eight zero bytes, a byte $FF, 64 bytes of data and their sum.
;;
;; In: R13 = the caller's workspace, with the length in R2 and the address in R3
;; Out: R0 = the result
SaveTape = $5C3C

;; Prepares for the cassette. At the start of a tape it shows what to do with the recorder, and leaves ten seconds with
;; the motor on.
;;
;; In: R2 = the message for the recorder's keys; R3 = the timer's value, and 1 to set it
;; Out: R0 = the address; R5 = the number of 64-byte records
;; Uses: R4, R10, R12
SetUpTape = $5CAE

;; Writes a byte to the cassette. The level changes where each bit starts, and once more in the middle of a 1.
;;
;; In: R4 = the byte, in the high half; R8 = the instruction that sets the output's level
;; Uses: R4, R6, R8, R10
WriteTapeByte = $5D0A

;; The bits that make `sbo` of `sbz`.
OutputSwitch = $5D2E

;; Waits for the timer, and lets it run again.
WaitForTimer = $5D30

;; The workspace and address of <LoadTape>.
TapeLoadVector = $5D3C

;; Reads a block of memory from the cassette.
;;
;; In: R13 = the caller's workspace, with the length in R2 and the address in R3
;; Out: R0 = the result, 0 for a good block
LoadTape = $5D40

;; Ends the cassette's routines: the motor and the timer off, and the other interrupts on again.
;;
;; In: R1 = the result, in the high byte
;; Out: R0 = the result
EndTape = $5E82

;; The bit of R1 for the level of the tape's input.
TapeLevel = $5E96

;; The result of a block that can't be read.
ReadFailed = $5E98

;; Reads a bit from the cassette, and sets the timer for the next one. When none comes in time, it goes on at the
;; address in R6.
;;
;; In: R3 = the timer's value; R6 = where to go on without a bit
;; Out: R1 = the level, in <TapeLevel>; R10 = the return address, one instruction further for a 1
;; Uses: R11
;; Entry: WaitForLevel = waits for the change of the level that ends the bit; R10 is the return address
ReadTapeBit = $5E9A

.scope ReadTapeBit

WaitForLevel = $5EA6

.endscope


;; Reads a byte from the cassette.
;;
;; In: R3 = the timer's value; R6 = where to go on without a bit; R7 = the sum of the bytes
;; Out: R4 = the byte; R7 = the sum with it; zero = set for a sum of 0
;; Uses: R8, R9, R10
ReadTapeByte = $5ED2

;; Tests whether the tape's level changed.
;;
;; In: R1 = the last level, in <TapeLevel>
;; Out: R1 = the level; R11 = one instruction further if it is the same
TestTapeLevel = $5EEC

;; What <TapePrompt> shows.
RewindPrompt = $5F06

PlayPrompt = $5F14

RecordPrompt = $5F22

KeyPrompt = $5F30

Asterisks = $5F40

;; RELOCSEG, the KERNEL's procedure 4: puts the addresses in a segment's machine code right. A segment has lists of the
;; words to change, from the end of its code down. A list has its kind, for kind 2 a segment's number, how many words it
;; has, and their offsets. The kinds are:
;;
;; - 1: relative to the segment.
;; - 2: relative to the global data of a segment.
;; - 3: relative to the interpreter, which is <RamStackTop>.
;; - 0: the end.
;;
;; The stack has whether to change the addresses in lists 2 and 3, the segment's E_Rec, the distance for list 1, and the
;; segment's address.
Relocate = $5F5E

LastZeros = $5FD2

;; The console's first floating point accumulator.
FloatAccumulator = $834A

;; For the disk controller: the drive.
DiskUnit = $834C

;; For the disk controller: not 0 to read.
DiskReading = $834D

;; For the disk controller: the buffer in VDP RAM.
DiskBuffer = $834E

;; For the disk controller: the sector, and then the error.
DiskSector = $8350

;; For another card's routine: the length of the device's name. The console's arithmetic leaves its error here.
NameLength = $8354

;; For another card's routine: the address after the device's name.
AfterName = $8356

;; The console's second floating point accumulator.
FloatArgument = $835C

;; The last free address of VDP RAM.
VdpTop = $8370

;; The console's stack of GROM addresses.
SubroutineStack = $8373

;; The part of the keyboard to scan. The console's scan makes it 0.
KeyUnit = $8374

;; The key's character, or $FF for none.
KeyCode = $8375

;; The console's status, with $20 for a new key.
GplStatus = $837C

;; The workspace of the interpreter.
PmeWs = $8380

;; The low byte of <PmeWs>'s R0.
R0Low = $8381

;; The low byte of <PmeWs>'s R1.
R1Low = $8383

;; The low byte of <PmeWs>'s R2.
R2Low = $8385

;; The low byte of <PmeWs>'s R3.
R3Low = $8387

;; The low byte of <PmeWs>'s R4.
R4Low = $8389

;; The low byte of <PmeWs>'s R5.
R5Low = $838B

;; The low byte of <PmeWs>'s R6.
R6Low = $838D

;; The low byte of <PmeWs>'s R7.
R7Low = $838F

;; The low byte of <PmeWs>'s R8.
R8Low = $8391

;; The workspace of <VdpRead> and <VdpWrite>, whose R10 has the VDP's port for addresses.
VdpWs = $83A0

;; That port.
VdpPort = $83B4

;; The workspace of <CallUnit> and the handlers of units.
UnitWs = $83C0

;; The words that the console's keyboard scan keeps between two calls.
ScanWords = $83C6

;; The console's copy of the VDP's register 1.
VdpRegister1 = $83D4

;; Its R13 to R15, with what <CallUnit> returns to.
CallReturn = $83DA

;; The console's workspace.
GplWs = $83E0

;; The sound chip.
SoundPort = $8400

;; The port that reads VDP RAM.
VdpReadData = $8800

;; The VDP's status.
VdpStatusPort = $8802

;; The VDP's port for addresses.
VdpWriteAddress = $8C02

