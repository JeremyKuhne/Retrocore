; rom: $4000-$5FFF sha256=008401388fe38c1dfc710ef06e3ec3b297c4e2efd032978d70954c6b26c9c676
; data: $4000-$4037
; data: $406C-$406F
; data: $4094-$40DF
; data: $41B6-$41B9
; data: $4458-$445D
; data: $446A-$446F
; data: $451C-$4521
; data: $452E-$4533
; data: $4772-$4777
; data: $478E-$4791
; data: $47A8-$47AB
; data: $47B2-$47B5
; data: $47D8-$47DB
; data: $4834-$483F
; data: $48B6-$48B7
; data: $48C4-$48C5
; data: $48CC-$48CD
; data: $48D2-$48D5
; data: $48DA-$48DD
; data: $48E6-$48E7
; data: $48FE-$48FF
; data: $4904-$4905
; data: $490C-$490D
; data: $4914-$4915
; data: $4932-$4933
; data: $493C-$493D
; data: $4968-$4969
; data: $4972-$4973
; data: $497E-$497F
; data: $498A-$498B
; data: $4996-$4999
; data: $49A6-$49A7
; data: $49BA-$49BB
; data: $49C4-$49C5
; data: $49CC-$49CD
; data: $49DA-$49DB
; data: $49E2-$49E3
; data: $49EE-$49EF
; data: $49FC-$49FD
; data: $4A08-$4A09
; data: $4A1A-$4A1B
; data: $4A22-$4A23
; data: $4A30-$4A31
; data: $4A3E-$4A3F
; data: $4A4E-$4A4F
; data: $4A5A-$4A5B
; data: $4A62-$4A63
; data: $4A6A-$4A6B
; data: $4A80-$4A81
; data: $4A98-$4A99
; data: $4AAC-$4AAD
; data: $4ACA-$4ACB
; data: $4AD8-$4AD9
; data: $4AE8-$4AE9
; data: $4AF4-$4AF5
; data: $4B28-$4B29
; data: $4B3E-$4B3F
; data: $4B52-$4B53
; data: $4B5A-$4B5B
; data: $4BCA-$4BCD
; data: $4BEC-$4BED
; data: $4C30-$4C31
; data: $4C3E-$4C3F
; data: $4C4C-$4C4D
; data: $4C56-$4C57
; data: $4C6A-$4C6B
; data: $4C88-$4C89
; data: $4CAA-$4CAB
; data: $4CB2-$4CB3
; data: $4CC8-$4CC9
; data: $4CDC-$4CDD
; data: $4CE4-$4CE5
; data: $4D06-$4D07
; data: $4D22-$4D23
; data: $4D2A-$4D2B
; data: $4D36-$4D37
; data: $4D4E-$4D4F
; data: $4D80-$4D81
; data: $4EC0-$4EC1
; data: $4EE8-$4EE9
; data: $4FFC-$4FFF
; data: $500E-$500F
; data: $50CE-$50CF
; data: $510A-$510B
; data: $5138-$5139
; data: $5150-$5151
; data: $5170-$5171
; data: $51AA-$51AB
; data: $51C4-$51C5
; data: $51CC-$51CD
; data: $51D2-$51D3
; data: $51D8-$51D9
; data: $51E6-$51E7
; data: $51EC-$51ED
; data: $51F2-$51F3
; data: $51F8-$51F9
; data: $51FE-$51FF
; data: $5204-$5205
; data: $520A-$520B
; data: $521E-$521F
; data: $524A-$524D
; data: $5256-$5257
; data: $526A-$526B
; data: $527E-$5285
; data: $52E6-$52E7
; data: $52F4-$52F5
; data: $533C-$533D
; data: $53A0-$53A1
; data: $53EA-$53ED
; data: $540A-$540D
; data: $5470-$5471
; data: $554E-$554F
; data: $55EE-$55EF
; data: $55FE-$55FF
; data: $5622-$5623
; data: $5632-$5639
; data: $56B4-$56B5
; data: $5720-$5721
; data: $581A-$581B
; data: $5934-$5935
; data: $593A-$593B
; data: $5A88-$5A89
; data: $5BFA-$5BFF
; data: $5E80-$5E81
; data: $5E86-$5E8B
; data: $5E9E-$5E9F
; data: $5EB0-$5EB1
; data: $5EB6-$5EB9
; data: $5EBE-$5EC1
; data: $5EC6-$5EC9
; data: $5ECE-$5ED1
; data: $5ED6-$5ED7
; data: $5EDC-$5EDD
; data: $5F04-$5F05
; data: $5F24-$5F25
; data: $5F34-$5F35
; data: $5F90-$5F93
; data: $5FEC-$5FFF
; equate: CardGromPort
; equate: CardRom
;; The names of the P-Code card's interpreter, bank 1, $4000-$5FFF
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

;; The return address of <PlaceSegment>.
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

;; The bits from the first element on, for <BuildSubrange>.
FirstBits = $2AC4

UnusedTwo = $2AC6

;; The index of a name's last character, for <FindSymbol>.
NameEnd = $2AC8

UnusedNine = $2ACA

;; The address of a p-code that may have a fault, to run it again.
PcodeStart = $2ACC

;; 1 for the call of a formal procedure, whose three words come off the stack.
Formal = $2ACE

;; The bits up to the last element, for <BuildSubrange>.
LastBits = $2AD0

;; The place on the stack after both sets, for <CompareSets>.
SetsEnd = $2AD2

;; How many full words there are between the first element's and the last one's, for <BuildSubrange>.
FullWords = $2AD4

;; Not 0 when <FindSegment> is only to find a segment, not to set the interpreter for it.
OnlyLook = $2AD6

;; 1 if the first and the last element are in one word, for <BuildSubrange>.
InOneWord = $2AD8

;; The return address of a unit's routine that machine code calls.
UnitReturn = $2ADA

;; The return address of <EnterProcedure>.
EnterReturn = $2ADC

;; The address of the record for <FindSymbol>.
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

;; The address of the text for <FindSymbol>.
TextAddress = $2AEE

;; The bytes that a p-code needs on the stack.
StackNeeded = $2AF0

;; A word that several p-codes keep something in.
Work = $2AF2

;; Another word like <Work>.
WorkToo = $2AF4

;; What <ReadSegment> shows when a segment isn't where it should be. It puts the names and the unit's number in.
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

;; The KERNEL's procedure 27: puts the sound chip and the video chip as they were at the start, by `ResetPicture`.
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


;; Reads from a unit, for machine code, by `bl`: the stack has the parameters as for `TransferUnit`.
UnitRead = $34AC

;; UNITREAD, the KERNEL's procedure 18.
ReadIntrinsic = $34B6

;; Writes to a unit, for machine code: the stack has the parameters as for `TransferUnit`.
UnitWrite = $34C4

;; UNITWRITE, the KERNEL's procedure 19.
WriteIntrinsic = $34CE

;; Clears a unit, for machine code: the stack has its number.
UnitClear = $34DC

;; UNITCLEAR, the KERNEL's procedure 34.
ClearIntrinsic = $34E6

;; Gets a unit's status, for machine code: the stack has the parameters as for `UnitStatus`.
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


;; RELOCSEG, the KERNEL's procedure 4: `Relocate` in the second bank.
RelocateIntrinsic = $354C

.scope RelocateIntrinsic

Relocated = $3558

.endscope


;; The execution error for a list that `Relocate` doesn't know.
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

;; The bytes from one reserved word's name to the next one's, for <FindSymbol>.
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

ReadHeaderWord = $4178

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

;; Scans the keyboard for one key.
;;
;; Out: KeyCode = the key's character, or $FF for none; GplStatus = $20 for a new key, 0 for one that is still down
;; Uses: R0, R1, R2, R3, R4, R5, R6, R9, R12
;; Entry: ConsoleScan = uses the console's routine, whatever <KeyUnit> is
ScanKeys = $42C2

.scope ScanKeys

ConsoleScan = $42CE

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

;; The bytes at the start of music, before its first note.
MusicHeader = $4772

;; The workspace and address of <VdpRead>, for `vdpRead`.
VdpReadVector = $4774

;; Reads from VDP RAM, for `vdpRead`: three words after the `blwp` say from where, to where and how many bytes.
;;
;; In: VdpWs = has the VDP's address port in R10
;; Uses: R1, R2, R3, R9
VdpRead = $4778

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

;; The console's bell: plays <BellSound>.
;;
;; Uses: R1, R2, R3, R4
Beep = $480E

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

.endscope


;; `FJPL` (213): jumps by a word if the word on the stack is even.
JumpLongIfFalse = $4932

;; `XJP` (214): jumps by the entry of a table for the value on the stack: the table has the lowest value, the highest
;; one and a distance for each, and its operand is its place in the segment's constants.
CaseJump = $493C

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

;; LDA (136): pushes the address of a variable some levels out.
IntermediateAddress = $4A80

;; STR (166): stores in a variable some levels out.
StoreIntermediate = $4A98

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

;; `STM` (142): stores the words on the stack at the address under them.
StoreMultiple = $4B28

;; LSL (153): pushes the static link some levels out, for the call of a procedure that is a parameter.
LoadStaticLink = $4B3E

;; LDCB (128): pushes a constant from 0 to 255.
LoadConstantByte = $4B52

;; MOV (197): copies words to an address from another one, or from the segment's constants, turning the bytes of words
;; around if the segment has them so.
Move = $4B5A

;; The bytes of a real.
RealSize = $4BCA

;; `LDCRL` (242): pushes a real of the segment's constants.
LoadRealConstant = $4BCC

;; `LDC` (131): pushes words of the segment's constants.
LoadConstants = $4BEC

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

;; `SPR` (209): stores in a register of the p-machine, numbered as for <LoadRegister>.
StoreRegister = $4C88

;; SCPI1 (239): calls a procedure of the segment that is one level out.
CallOneOut = $4CAA

;; SCPI2 (240): calls a procedure of the segment that is two levels out.
CallTwoOut = $4CB2

;; `CIP` (146): calls a procedure of the segment that is some levels out.
CallIntermediate = $4CC8

;; `CLP` (144): calls a procedure that is in this one.
CallLocal = $4CDC

;; `CGP` (145): calls a procedure of the segment's outer level.
CallGlobal = $4CE4

;; `CXI` (149): calls a procedure some levels out in another segment.
CallExternalIntermediate = $4D06

;; `CXL` (147): calls a procedure in this one, in another segment.
CallExternalLocal = $4D22

;; SCXG1 (112): calls a procedure of the KERNEL, or the interpreter's own routine for it.
CallKernel = $4D2A

;; SCXG (113 to 119): calls a procedure of the segment 2 to 8.
CallSegment = $4D36

;; `CXG` (148): calls a procedure of another segment's outer level.
;; Entry: Find = calls it, with its number in R3 and the segment's in R5; Enter = calls it, with the segment's E_Rec in
;; R5 and its address in R4
CallExternalGlobal = $4D4E

.scope CallExternalGlobal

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

;; Finds the activation record of a procedure some levels out, for a call's static link.
;;
;; In: R4 = the levels
;; Out: CallStaticLink = the record's address
;; Uses: R2, R4
FindLevel = $4DB4

;; Calls a procedure: makes room for its variables on the stack and puts an activation record, a `Mscw`, under them. The
;; word before a procedure's code is the number of its variables' words, and negative for a procedure of machine code.
;;
;; In: R3 = the procedure's number; R4 = the address of its segment's procedure dictionary; R5 = the segment's E_Rec;
;;   R6 = the segment's address; CallStaticLink = the static link; PcodeStart = the p-code's address, to run it again
;; Out: R8, R9, R10, CurrentProcedure = the procedure's
EnterProcedure = $4DC6

;; Makes a segment the current one.
;;
;; In: R5 = its E_Rec; R6 = its address
;; Out: R14, CurrentRec, CurrentVector, CurrentSib, SegmentBase = the segment's
;; Uses: R2, R5
;; Entry: Count = only makes the segment more active, so that it stays in the pool
EnterSegment = $4E6C

.scope EnterSegment

Count = $4E86

.endscope


;; Checks that the stack has room, and leaves 80 bytes. Without it, there is a fault and the p-code runs again.
;;
;; In: StackNeeded = the bytes
;; Uses: R4
NeedStack = $4E98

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

.endscope


;; Finds the current segment's constants and procedures, and its byte order, from its first words: a `Segment`.
;;
;; In: R4 = the segment's address
;; Out: R4, ProcedureDictionary = its procedure dictionary's address; ConstantPool = its constants' address;
;;   ConstantPoolOffset = their offset; NativeOrder = not 0 for its high bytes first
;; Uses: R0, R1, R2
SetSegmentTables = $4FCA

UnusedWords = $4FFC

;; The end of <SetSegmentTables>: the procedure dictionary, whose place in words is the segment's first word.
SetProcedures = $5000

;; `RPU` (150): returns from a procedure and takes its variables and parameters off the stack.
ReturnFromProcedure = $500E

;; Finds what a parameter by value is copied from: the stack has the address of a `SourcePointer`, and the address to
;; copy to under that.
;;
;; Out: R0 = 0 for the memory expansion; R1 = the address, or the port that is ready to read it; R2 = where it goes
;; Uses: R4, R5, R6, R7
FindSource = $5080

;; `CAP` (171): copies an array that is a parameter by value to the procedure's own memory.
CopyArrayParameter = $50CE

;; `CSP` (172): copies a string that is a parameter by value, if the procedure has room for it.
CopyStringParameter = $510A

;; `LDP` (201): pushes a field of a packed record. The stack has the word's address, the field's width in bits and its
;; lowest bit.
LoadPacked = $5150

;; STP (202): stores in a field of a packed record.
StorePacked = $5170

;; `IXP` (216): gives a packed array's element as <LoadPacked> takes it.
IndexPacked = $51AA

;; `LAND` (161): the bits that two words have both.
LogicalAnd = $51C4

;; `LOR` (160): the bits that one of two words has.
LogicalOr = $51CC

;; `LNOT` (229): a word's bits inverted.
LogicalNot = $51D2

;; `BNOT` (159): true for false, and false for true.
BooleanNot = $51D8

;; `INCI` (237): adds 1.
IncrementInteger = $51E6

;; `DECI` (238): subtracts 1.
DecrementInteger = $51EC

;; `ABI` (224): the absolute value of an integer.
AbsoluteInteger = $51F2

;; ADI (162): adds two integers.
AddIntegers = $51F8

;; `NGI` (225): an integer's opposite.
NegateInteger = $51FE

;; SBI (163): subtracts an integer from the one under it.
SubtractIntegers = $5204

;; `MODI` (143): the remainder of the absolute values of two integers.
ModuloIntegers = $520A

;; `DVI` (141): divides an integer by the one above it.
DivideIntegers = $521E

;; `MPI` (140): multiplies two integers.
MultiplyIntegers = $524C

;; `CHK` (203): an execution error if the integer under two limits isn't in their range.
CheckRange = $5256

;; Compares two rows of characters, and pushes whether the comparison holds.
;;
;; In: R0 = the address of the one that was on top of the stack; R1 = the instruction from <Conditions> for the
;;   comparison; R2 = the address of the other one; R4 = the first one's length; R5 = 2 if the first one is in the
;;   segment, plus 4 if the second is, for memory other than the expansion; R6 = the second one's length
CompareText = $526C

;; Where <CompareText> goes on for each pair of places.
CompareRoutines = $527E

;; The loops of <CompareText>: both texts in the memory expansion.
;; Entry: Result = pushes the result for the lengths in R4 and R6; Flags = pushes the result for the flags;
;; False = pushes false
CompareMemory = $5286

.scope CompareMemory

Result = $52C2

Flags = $52C4

False = $52CE

.endscope


;; The jump to <CompareMemory::False> for each comparison, which <CompareMemory::Flags> runs. Characters compare as
;; signed bytes, so those from 128 on come before the others.
Conditions = $52D4

;; `EQUI`, `NEQI`, `LEQI`, `GEQI`, `LEUSW` and `GEUSW` (176 to 181): compares two words, as integers or without a sign.
CompareWords = $52E6

;; `EQBYT`, `LEBYT` and `GEBYT` (185 to 187): compares two arrays of bytes. The operands say for each whether it is a
;; constant of the segment, and how many bytes.
CompareBytes = $52F4

;; `EQSTR`, `LESTR` and `GESTR` (232 to 234): compares two strings. The operands say for each whether it is a constant
;; of the segment.
CompareStrings = $533C

;; `ASTR` (235): copies a string to a variable, if it has room for it.
AssignString = $53A0

;; `CSTR` (236): an execution error if an index is not in the string.
CheckStringIndex = $53EC

;; `ADJ` (199): makes a set as long as its operand says, and drops its length.
AdjustSet = $540C

;; `SRS` (188): makes the set of the integers in a range.
BuildSubrange = $5470

;; `INN` (218): whether an integer is in a set.
InSet = $554E

;; Takes the length off the set on the stack, for a p-code with two sets. The set under it gets words of 0, if it is
;; shorter.
;;
;; Out: R1 = the length; R2 = the address of the first word of the set under it; R10 = the first word of the set on top;
;;   zero = set for a length of 0
;; Uses: R3
MatchSets = $559E

;; `UNI` (219): the elements that one of two sets has.
Union = $55EE

;; INT (220): the elements that two sets have both.
Intersection = $55FE

;; `DIF` (221): the elements of a set that the one above it doesn't have.
Difference = $5622

;; Where <CompareSets> goes on, for =, <= and >=.
SetComparisons = $5632

;; `EQPWR`, `LEPWR` and `GEPWR` (182 to 184): whether two sets are the same, or one is in the other.
CompareSets = $5638

;; ATTACH, the KERNEL's procedure 29: does nothing. The card has no events for a semaphore.
Attach = $56AE

;; `SIGNAL` (222): signals a semaphore: counts it up, or makes the first task that waits for it ready.
;; Entry: Go = the machine code's entry
Signal = $56B4

.scope Signal

Go = $56B6

.endscope


;; WAIT (223): waits for a semaphore: counts it down, or lets another task run until a signal.
Wait = $5720

;; Puts a task in a queue, after those of the same or a higher priority and before the others.
;;
;; In: R4 = the first task of the queue; R5 = the task, a `Tib`
;; Out: R4 = the first task
;; Uses: R6, R7
QueueTask = $575C

;; Takes the first task from a queue.
;;
;; In: R4 = the queue's first task
;; Out: R4 = the queue's next task; R5 = the task
TakeTask = $578C

;; Saves the p-machine's registers in the running task's `Tib`.
;;
;; Out: R5 = the task
SaveTask = $579A

;; Goes on with the task in <CurrentTask>, from the registers in its `Tib`.
;;
GoOn = $57BE

;; IOCHECK, the KERNEL's procedure 23: an execution error if the last operation with a unit had one.
CheckResult = $580E

;; The KERNEL's procedure 24: has a segment read into the memory, if it isn't there. The stack has its E_Rec.
LoadSegment = $581C

;; The KERNEL's function 25: the words of the code pool that locked segments don't take.
PoolRoom = $582E

;; MOVELEFT, the KERNEL's procedure 15: copies bytes from the first to the last. The stack has their number, and for
;; each of the two places an index and an address, the one to copy to first.
MoveLeft = $5856

;; MOVERIGHT, the KERNEL's procedure 16: copies bytes from the last to the first, with the stack as for <MoveLeft>.
MoveRight = $5884

;; FILLCHAR, the KERNEL's procedure 21: fills memory with a character. The stack has the character, the number of bytes,
;; an index and an address.
FillBytes = $58A6

;; TIME, the KERNEL's procedure 20: stores the clock's two words, the low one first, which count the interrupts since
;; the start.
ReadTime = $58D6

;; SCAN, the KERNEL's function 22: how far it is to a character, or to another one than that. The stack has a word that
;; isn't used, an index and an address, the character, 1 for another one, and the limit, negative to go to lower
;; addresses.
Scan = $58E4

;; IORESULT, the KERNEL's function 30: the result of the last operation with a unit.
ReadResult = $592A

;; The KERNEL's HALT, 35: the execution error of a program's HALT.
HaltProgram = $5930

;; The execution error for an instruction that there isn't. Nothing comes here.
NotImplemented = $5936

;; IDSEARCH, the KERNEL's procedure 37, for the compiler: takes the name at an index in the text, and looks for it in
;; the reserved words. The stack has the text's address and that of a record: the index, which becomes that of the
;; name's last character, the symbol, the operator, and the first eight characters of the name in capitals.
FindSymbol = $593C

;; TREESEARCH, the KERNEL's function 38, for the compiler: looks for a name of eight characters in a tree. The stack has
;; the name's address, that of a pointer to set to the last node, and the tree's root. A node has the name, and then the
;; nodes after and before it.
;;
;; It gives 0 for the name's node, 1 if the name is to come after the node and -1 if before it.
FindInTree = $5A16

;; Halves the activity of all segments in the pool.
;;
;; Keeps: R0, R1
HalveActivity = $5A60

;; The start of the real 10,000: the exponent 2 and the digit 1, for the base 100.
TenThousand = $5A88

;; Pushes the real 10,000.
PushTenThousand = $5A8A

;; Reads a segment into the code pool in VDP RAM. If no gap is large enough, it moves the segments together, or before
;; that takes those out that were used least.
;;
;; In: R1 = the segment's `Sib`
;; Out: R4 = the segment's address
;; Keeps: R0, R1, R2, R3, R5, R6, R7
PlaceSegment = $5A9E

;; The console never reads these words from the ROM: the last two are where the card's GROMs are read.
GromPorts = $5BFA

;; The port of the card's GROMs.
CardGromPort = $5BFC

;; The rest of <PlaceSegment>: reads the segment, checks its name, and makes the interpreter's reals of its real
;; constants. Until the right disk is there, it asks for it.
ReadSegment = $5C00

;; Takes a real off the stack into <FloatArgument>.
;;
;; Uses: R2
;; Entry: ToAccumulator = into <FloatAccumulator>
PopArgument = $5E28

.scope PopArgument

ToAccumulator = $5E2E

.endscope


;; Pushes the real in <FloatAccumulator>.
;;
;; Uses: R1, R2
PushAccumulator = $5E3C

;; Runs a routine of the console's ROM with the two reals on the stack, and goes to the next p-code.
;;
;; In: R12 = where to go on; the word after the call = the routine
;; Entry: Check = goes on if the console found no error
Calculate = $5E50

.scope Calculate

Check = $5E6E

.endscope


;; No p-code (245 and 246): do nothing. The numbers are not used in this version.
NoRealOperation = $5E88

;; `LDRL` (243): pushes the real at an address.
LoadReal = $5E8A

;; `STRL` (244): stores a real at an address.
StoreReal = $5E9E

;; `ADR` (192): adds two reals.
;; Entry: Go = the entry for machine code, with the address to return to in R12
AddReals = $5EB0

.scope AddReals

Go = $5EB2

.endscope


;; `SBR` (193): subtracts a real from the one under it.
SubtractReals = $5EB8

;; `DVR` (195): divides a real by the one above it.
;; Entry: Go = the entry for machine code, with the address to return to in R12
DivideReals = $5EC0

.scope DivideReals

Go = $5EC2

.endscope


;; `MPR` (194): multiplies two reals.
;; Entry: Go = the entry for machine code, with the address to return to in R12
MultiplyReals = $5EC8

.scope MultiplyReals

Go = $5ECA

.endscope


;; `ABR` (227): a real's absolute value.
AbsoluteReal = $5ED0

;; `NGR` (228): a real's opposite.
NegateReal = $5ED6

;; `EQREAL`, `LEREAL` and `GEREAL` (205 to 207): compares two reals.
CompareReals = $5EDC

;; `ROUND`, RND (191): makes a real the nearest integer.
;; Entry: Go = the entry after <TruncateReal>
RoundReal = $5F04

.scope RoundReal

Go = $5F06

.endscope


;; `FLT` (204): makes an integer a real.
FloatInteger = $5F24

;; `TNC` (190): makes a real an integer, without its fraction.
TruncateReal = $5F34

;; POWEROFTEN, the KERNEL's function 32: gives a power of ten as a real. The stack has the exponent, -127 to 127, over
;; the real's place.
;;
;; In: R12 = where to go on
;; Uses: R0, R1, R2
PowerOfTen = $5F5C

Hundred = $5F92

;; Makes a real of an integer.
;;
;; In: FloatAccumulator = the integer
;; Out: FloatAccumulator = the real
;; Uses: R0, R1, R2, R3, R4, R5
MakeReal = $5F94

UnusedEnd = $5FEC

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

;; The workspace of `CallUnit` and the handlers of units.
UnitWs = $83C0

;; The words that the console's keyboard scan keeps between two calls.
ScanWords = $83C6

;; The console's copy of the VDP's register 1.
VdpRegister1 = $83D4

;; Its R13 to R15, with what `CallUnit` returns to.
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

