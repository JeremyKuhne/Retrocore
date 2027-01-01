; rom: $4000-$5FFF sha256=65275417e2aa2038627f91cd58c8f95b61c165a1b33027c880219b23e86ab9a1
; data: $4000-$40A7
; data: $418E-$4195
; data: $41A0-$41FF
; data: $4294-$4295
; data: $42BA-$42BB
; data: $42F6-$42F7
; data: $42FC-$42FD
; data: $4302-$4303
; data: $4308-$4309
; data: $430E-$430F
; data: $4314-$4315
; data: $4328-$4329
; data: $4364-$4365
; data: $436A-$436B
; data: $4370-$4371
; data: $43F6-$43F9
; data: $4410-$4411
; data: $4418-$4419
; data: $446E-$446F
; data: $447C-$447D
; data: $448A-$448B
; data: $44A0-$44A1
; data: $44BA-$44BB
; data: $4512-$4513
; data: $4518-$4519
; data: $4532-$4535
; data: $454E-$454F
; data: $45B4-$45B5
; data: $45CC-$45CD
; data: $45DC-$45DD
; data: $45EA-$45EB
; data: $4600-$4601
; data: $461A-$461B
; data: $4672-$4673
; data: $4678-$4679
; data: $4858-$4859
; data: $4860-$4861
; data: $488E-$488F
; data: $48A0-$48A1
; data: $4968-$496B
; data: $49DE-$49E5
; data: $4D9C-$4D9F
; data: $4DFE-$4E09
; data: $4E8C-$4E8F
; data: $521E-$5225
; data: $53A0-$53E1
; data: $5528-$5BCD
; data: $5D2A-$5D31
; data: $5EA6-$5F6B
; data: $5F78-$5FFF
; equate: DiskData
; equate: DiskSetCommand
; equate: DiskSetData
; equate: DiskSetSector
; equate: DiskSetTrack
; equate: DiskStatus
; equate: DiskTrack
; equate: RamDensities
; equate: RamDriveKind
; equate: RamFlags
; equate: RamHighFlags
; equate: RamPad
; equate: UtilityNamesEnd
;; The names of the CorComp disk controller's ROM of 1989, bank 2, $4000-$5FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu TMS9900

FILE_OFFSET = -2

AT_R0 = 0

;; In an error for <Retry>: read again the ID that shows whether the disk has a second side.
RETRY_FORMAT = 1

VOLUME_SECTORS = 10

;; The records of a sector.
RECORD_DENSITY = 13

;; The sectors that the file has.
RECORD_SECTORS = 14

SAVED_R11 = 16

;; The drive and name of the file that is looked for.
NAME_BUFFER = 256

AT_R11 = 352

;; The bit of a VDP address that is to write.
VDP_WRITE = 16384

OUT_OF_SPACE = 32768

SAVED_R0 = 32768

;; Looks at the keyboard.
;; Also: SCAN (TIEA81)
ConsoleScan = $0E

;; The address of a routine that puts the GROM address on the stack of GPL's subroutines.
ConsolePushGrom = $50

;; Goes on with the GPL interpreter at the address in R6.
ConsoleGpl = $60

;; Goes on with the GPL interpreter.
ConsoleInterpreter = $6A

;; The tables of the instruction `XML`.
ConsoleXmlTables = $0CFA

;; The address of a routine that takes the GROM address back from the stack.
ConsolePopGrom = $166C

;; The start of the loader's memory. The mark says that the utilities are there.
LoaderMark = $2000

;; The start of the loader's memory: <LoaderMark> and the words after it.
LowMemory = $2000

;; The ends of the free low memory in Extended BASIC's loader.
ExtendedFirstLow = $2002

ExtendedLastLow = $2004

;; The routine that makes a number, while a program runs, and else a mark.
NumberRoutine = $2006

;; The two values of <NumberRoutine>.
RunningNumberRoutine = $2008

StoppedNumberRoutine = $200A

;; The place in the stack of the return addresses of CALL statements, so that a program can use one too. The first one
;; is in the word after the next routine.
LoaderReturnPlace = $200C

;; Puts the return address in R10 on the stack.
PushReturn = $200E

;; The entry of the instruction `XML $27` in the table at $2000, which `CallGpl` takes.
XmlEntry = $200E

LoaderReturns = $2018

;; The address where the loaded program starts, or 0.
;; Also: UTLTAB (TIEA81)
LoaderEntry = $2022

;; The first free address of the high memory.
FirstHigh = $2024

;; The last address there, for programs.
LastHigh = $2026

;; The first free address of the low memory, after the utilities.
FirstLow = $2028

;; The end of the free low memory, where the table of the names starts. Names go in from the end.
LastLow = $202A

;; The sum of the bytes of the record, to compare with the checksum.
LoaderChecksum = $202C

;; The address in VDP RAM of the second byte of the file's PAB.
LoaderPab = $202E

;; The return address of a CALL statement.
LoaderReturn = $2030

;; What <DeviceLink> found: the card's CRU address, the routine, the length and the end of the name, and the number of
;; the item with that name.
DeviceCru = $2032

DeviceRoutine = $2034

DeviceNameLength = $2036

DeviceNameEnd = $2038

DeviceVersion = $203A

;; The loader's record.
LoaderRecord = $203C

;; The device's name.
DeviceNameText = $208C

;; The workspace of the small utilities. The next one overlaps it.
UtilityWs = $2094

;; The workspace of <DeviceLink>.
DeviceWs = $209A

;; The workspace that a program starts with.
ProgramWs = $20BA

;; The workspace of the loader.
LoaderWs = $20DA

LoaderCodeStart = $20FA

;; For <MakeNumber>.
NumberBase = $20FA

;; The bit of the status register for equal.
EqualBit = $20FC

;; A period.
Period = $20FE

;; The first byte of a card's ROM.
CardMark = $20FF

;; Runs a routine in GPL, for `blwp`. The word after the call is its address.
;; Also: GPLLNK (TIEA81)
GplLinkVector = $2100

;; Runs a routine of the console's ROM, for `blwp`. The word after the call is its number in the tables of `XML`, times
;; $100, or the address, from $8001 on, of a routine's.
;; Also: XMLLNK (TIEA81)
XmlLinkVector = $2104

;; Looks at the keyboard, as the console does, for `blwp`.
;; Also: KSCAN (TIEA81)
KeyScanVector = $2108

;; Writes the high byte of R1 to the address in R0 in VDP RAM, for `blwp`.
;; Also: VSBW (TIEA81)
WriteByteVector = $210C

;; Writes R2 bytes from the address in R1 to the address in R0 in VDP RAM, for `blwp`.
;; Also: VMBW (TIEA81)
WriteManyVector = $2110

;; Reads the byte at the address in R0 in VDP RAM to the high byte of R1, for `blwp`.
;; Also: VSBR (TIEA81)
ReadByteVector = $2114

;; Reads R2 bytes from the address in R0 in VDP RAM to the address in R1, for `blwp`.
;; Also: VMBR (TIEA81)
ReadManyVector = $2118

;; Writes the low byte of R0 to the VDP register that the high byte has the number of, for `blwp`.
;; Also: VWTR (TIEA81)
WriteRegisterVector = $211C

;; Calls a device or a subprogram of a card, for `blwp`. The word after the call is 8 for a device and 10 for a
;; subprogram, and <NameEnd> has the address of the name's length in VDP RAM.
;;
;; Out: equal = an error; R0 = its number, in the high byte.
;; Also: DSRLNK (TIEA81)
DeviceLinkVector = $2120

;; Loads a file of object code, for `blwp`. <NameEnd> has the address of the length of the name in its PAB.
;;
;; Out: equal = an error; R0 = its number, in the high byte, but see <EndLoad> for Myarc's ROMs.
;; Also: LOADER (TIEA81)
LoaderVector = $2124

;; Runs a program by its name in the table of the names. A card's routine starts before
;; <LinkProgram::Start>, to turn the card off: two bytes in Myarc's, with R0 0, and four in CorComp's.
;; Entry: Start = without a card
;;
;; In: Float = the name, six characters with spaces.
;; Uses: R0, R1, R2, R12
;; Entry: Finish = returns to the caller of the card with no token for TI BASIC
;; Entry: Return = returns to the caller of the card
LinkProgram = $2128

.scope LinkProgram

Start = $212C

Next = $2138

Compare = $2144

Return = $2168

Finish = $2182

Before = $218A

.endscope


;; The routine of <XmlLinkVector>.
XmlLink = $2190

.scope XmlLink

Go = $21B2

.endscope


GplLinkReturn = $21BE

GplLinkGrom = $21C0

;; The routine of <GplLinkVector>.
;;
;; The return address in GROM is that of an instruction `XML`, whose routine is the one that <XmlEntry> has: here
;; <GplLink::AfterRoutine>, from <GplLinkReturn>.
GplLink = $21C2

.scope GplLink

AfterRoutine = $21EA

.endscope


;; The routine of <KeyScanVector>.
KeyScan = $21FA

;; The routine of <WriteByteVector>.
WriteByte = $2210

;; The routine of <WriteManyVector>.
WriteMany = $221C

.scope WriteMany

Next = $2220

.endscope


;; The routine of <ReadByteVector>.
ReadByte = $222A

;; The routine of <ReadManyVector>.
ReadMany = $2236

.scope ReadMany

Next = $223A

.endscope


;; The routine of <WriteRegisterVector>.
WriteRegister = $2244

;; Sets the VDP to the address in the caller's R0, to write or to read.
;;
;; Out: R1 = the caller's R1; R2 = the caller's R2.
;; Entry: SetRead = to read
SetWrite = $2256

.scope SetWrite

SetRead = $225C

Set = $225E

.endscope


;; Makes a number of TI BASIC from an integer: the exponent of 100 and $40, and the digits of 100. For a
;; negative one the first word, the exponent and the first digit, is negated.
;;
;; In: Float = the integer; R11 = the return address.
;; Out: Float = the number.
;; Uses: R0, R1, R3, R4, R5, R6, R7, R8
MakeNumber = $2276

.scope MakeNumber

Two = $22AC

One = $22BC

Return = $22CC

.endscope


;; The routine of <DeviceLinkVector>.
;; Entry: Fail = ends with the error in R1
DeviceLink = $22CE

.scope DeviceLink

NextCharacter = $22EC

NameEnds = $2300

NextCard = $232C

NoCard = $2332

NextItem = $2356

Item = $235C

Compare = $2378

Call = $2380

NoDevice = $23A4

NoError = $23A8

Fail = $23AA

.endscope


;; Loads a file of object code. A card's routine starts before <LoadProgram::Start>, to turn the card off:
;; two bytes in Myarc's, with R0 0, and four in CorComp's.
;; Entry: Start = without a card
;;
;; In: NameEnd = the address of the name's length, in its PAB in VDP RAM.
LoadProgram = $23B4

.scope LoadProgram

Start = $23B8

Failed = $23CC

.endscope


;; The routine of <LoaderVector>. A tag before each item in a record says what it is.
;;
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R12
;; Entry: Tag = the routines of the tags are at offsets from it, in <TagRoutines>
;; Entry: Next = the next item
LoadObject = $23D0

.scope LoadObject

Tag = $240E

NextRecord = $2414

Next = $2416

Return = $243E

.endscope


;; Ends the load with an error.
;;
;; In: R0 = its number, in the high half. In Myarc's ROMs closing the file loses it: the caller gets the high byte of
;;   the buffer's address.
;; Entry: Failed = without closing the file
EndLoad = $2440

.scope EndLoad

Failed = $2448

.endscope


;; Loads the items of a record.
;; Entry: First = with the tag's number in R3
;; Entry: Module, Entry, AbsoluteEntry, Checksum, Origin, AbsoluteOrigin, Data, AbsoluteData, Reference,
;; AbsoluteReference, Definition, AbsoluteDefinition = the routines of the tags
;; Entry: OutOfMemory = for no more memory
;; Entry: Fail = ends with the error in R0
LoadItems = $245C

.scope LoadItems

First = $2460

Module = $2474

Low = $2492

Fits = $24A6

SkipName = $24A8

NextCharacter = $24AC

ToNext = $24B4

OutOfMemory = $24B6

ToFail = $24BA

Entry = $24BC

AbsoluteEntry = $24BE

Checksum = $24C4

Fail = $24CE

Origin = $24D0

AbsoluteOrigin = $24D2

Data = $24D6

AbsoluteData = $24D8

Reference = $24E0

AbsoluteReference = $24E2

NextName = $24EA

Continue = $24F4

CompareName = $24F6

NextPlace = $250E

Drop = $2516

Definition = $2520

AbsoluteDefinition = $2522

NextOther = $2526

Other = $252A

Positive = $2534

NextUse = $2550

Move = $2564

Duplicate = $2578

ToError = $2580

.endscope


;; Ends for no more memory.
NoRoom = $2584

;; Reads a name to a new entry in the table of the names.
;;
;; In: R0 = its address.
;; Out: R4 = the entry; R6 = the table's end.
;; Uses: R3, R9, R10
GetSymbol = $2588

.scope GetSymbol

Next = $25A2

.endscope


;; Reads the number after a tag: two bytes of a compressed file, or four hexadecimal digits.
;;
;; Out: R0 = the number.
;; Uses: R3, R9, R10
GetItemNumber = $25B6

.scope GetItemNumber

Digits = $25CE

Next = $25D2

.endscope


;; Gives the value of a hexadecimal digit, or of a letter after F for a tag.
;;
;; In: R3 = the character.
;; Out: R3 = the value.
;; Entry: IllegalTag = ends for a tag that there isn't
GetDigit = $25E4

.scope GetDigit

Return = $25F8

IllegalTag = $25FA

.endscope


;; Calls the device of <DeviceLink>'s last call again, and gets the record.
;;
;; Out: R1 = the next byte's address; R2 = the bytes left; R3 = the byte; R8 = the sum.
;; Uses: R0
;; Entry: NextByte = gets the next byte, from the next record at the end of this one
ReadRecord = $2600

.scope ReadRecord

NextByte = $264E

NoDevice = $265A

Failed = $2660

.endscope


;; Looks for a name without a definition in the table of the names.
;;
;; Out: R1 = the table's start, and it returns two bytes on; or R0 = the error, and it returns to the caller's next
;;   word.
CheckNames = $2666

.scope CheckNames

Next = $266A

Missing = $267C

.endscope


;; Closes the file.
;;
;; Uses: R0, R1, R10
CloseObjectFile = $2682

;; The routines of the tags 0 to 9 and A to I: the distance from <LoadObject::Tag> in words. The check of a tag also
;; lets J to P through, whose bytes are after the table, except in CorComp's version of 1989.
TagRoutines = $2698

UtilitiesEnd = $26AC

ManagerReturn = $27F8

ManagerItem = $27FA

ManagerSectors = $27FC

ManagerDrive = $27FE

ManagerBuffer = $2800

;; The names that every program can use, in the table that <LoadObject> adds a program's names to.
UtilityNames = $3F38

;; The card's RAM, of four bits in the high half of each byte.
CardRam = $4000

;; The end of the low memory and of the table of the names.
UtilityNamesEnd = $4000

RamFlags = $4001

RamDensities = $400A

RamHighFlags = $400B

RamPad = $400C

RamDriveKind = $407F

;; The routines of this bank, for `ToSecondBank`. They end with <ToFirstBank>.
RoutineTable = $4080

;; Runs the Disk Manager for CALL MGR. If there is none it returns from the statement.
ManagerRoutine = $40A8

;; Runs the Disk Manager at power-up. If there is none the power-up goes on.
PowerUpRoutine = $40B4

;; Finds a disk with the Disk Manager, loads the program into the memory expansion, and starts it. Without one it
;; returns after a sound. The program's list is in the third sector of its disk, after the letters MA. An item has the
;; number of sectors, the first one, its address in memory, and 0 when another item follows, or else a word that is not
;; 0 and then the program's start.
StartManager = $40C0

OneSector = $418E

ZeroFlags = $4190

BootFlags = $4191

Tone = $4192

;; Keeps the drive's byte, whose highest bit says that the buffer is in the processor's memory.
SetBufferKind = $4196

Zero = $41A0

;; The bit of R5 for a disk's second side.
SecondSide = $41A2

;; The bit of an instruction that makes `*R2` its source `*R2+`.
AutoIncrement = $41A4

;; The bits of R5 for the drives with a disk in single density. The first byte is also a 1, and the third one a 2.
DriveDensity = $41A6

;; The bit, in the high byte, that makes `*R2` the destination `*R2+`, and the controller's bit for the second side. It
;; is also the fourth drive's in <DriveDensity>.
AutoIncrementDestination = $41AC

OwnOrder = $41AE

BufferInRam = $41B0

Booting = $41B2

HighBit = $41B4

HighHalf = $41B6

;; The sectors of a track, in single density and in double.
SingleSectors = $41B8

DoubleSectors = $41BA

StopCommand = $41BC

WriteCheck = $41BD

IdMark = $41BE

;; What follows the sector's number in single density: the length's code, the CRC, the gap before the data, and the
;; data's mark.
SingleGap = $41BF

;; How much further on in the order each track begins than the one before.
SingleSkew = $41D3

;; The order of the sectors in a track.
SingleOrder = $41D4

;; The marks in double density: the first fifteen bytes are what is before an ID, and all of it is before the data.
DoubleMark = $41DD

DataMark = $41EC

DoubleSkew = $41ED

DoubleOrder = $41EE

;; Reads or writes a sector, for this bank and for `ToSecondBank`. After an error it tries again in the other density,
;; five times at most. After a write it reads the sector to compare it.
;;
;; The bits of R5 are:
;;
;; - `SECOND_SIDE`: the second side.
;; - `STEP_LOW` and `STEP_HIGH`: the drive's step rate, from the card's switches.
;; - `SINGLE_DENSITY_1`, and the next three: the drives' densities.
;; - `OWN_ORDER`, `BUFFER_IN_RAM` and `BOOTING`: flags in the card's RAM.
;; - `CHANGED`: the drive isn't the last one, and later that a write is being checked.
;;
;; In: Sector = the sector; Drive = the drive; Reading = 0 to write; Buffer = the buffer; <RamDriveKind> negative for a
;;   buffer in the processor's memory.
;; Out: Result = 0, or the error.
;; Entry: AccessRoutine = for `ToSecondBank`
;; Entry: EndTransfer = after a transfer that didn't compare
SectorCall = $4200

.scope SectorCall

AccessRoutine = $4204

EndTransfer = $42D8

.endscope


;; Tries again in the other density, or fails after the last attempt, with the error in the word after the call.
Retry = $4372

;; Formats a disk, and writes $E5 to all of its sectors. After each track it steps in. The second side follows from the
;; outside too.
;;
;; In: Drive = the drive; Reading = the tracks; Result = 2 for double density; Sides = the sides; Buffer = a buffer in
;;   VDP RAM for a track; <SectorOrder> = the order of the sectors, for `OWN_ORDER`.
;; Out: Sector = the disk's sectors; Result = 0, or the error.
FormatRoutine = $4386

;; Finds the skew for an order of sectors, so that the head is ready for the next track's first sector after the last.
;;
;; In: R0 = the order; the first word after the call = the sectors; the second one = the sectors that pass during a
;;   step.
;; Out: R8 = how much further on in the order each track begins than the one before.
GetSkew = $467A

;; Writes a byte to VDP RAM as often as the word after the call says.
;;
;; In: R0 = the byte, in the high half.
;; Entry: Again = with the count in R6
FillTrack = $46AE

.scope FillTrack

Again = $46B0

.endscope


;; Gets the flags from the card's RAM, saves the part of the scratchpad for the transfer's code there, and puts the code
;; in the scratchpad: <GetSectorBytes>, or <PutSectorBytes> and <CompareSectorBytes>.
;;
;; Out: R5 = the flags.
SetUp = $46BA

;; Reads R6 bytes from the controller to the address in R2. It runs in the scratchpad.
GetSectorBytes = $4732

;; Writes R6 bytes to the controller from the address in R2. It runs in the scratchpad.
PutSectorBytes = $473C

;; Compares R6 bytes from the controller with those at the address in R2. It runs in the scratchpad.
CompareSectorBytes = $4746

;; Restores the scratchpad, keeps the drives' densities, and returns.
Finish = $4756

.scope Finish

Leave = $47CC

.endscope


;; The switches of the drives' step rates: the high bit for the drives 1 to 4, and the low bit.
StepSwitches = $47D0

StepSwitchesLow = $47D8

;; Selects the drive and gets its step rate.
;;
;; Out: R10 = the drive, times 2; R5 = the flags with `CHANGED` for another drive than the last one.
SelectDrive = $47E0

;; Moves the head to track 0.
RestoreHead = $485A

;; Waits for the end of a command.
;;
;; Out: R0 = the controller's status, with bit 0 in the carry already.
;; Entry: Test = leaves the processor's wait on
WaitForEnd = $4878

.scope WaitForEnd

Test = $487A

.endscope


;; Ends the operation with the error in the word after the call.
FailSector = $4890

;; Sends a command for the head with the drive's step rate.
;;
;; The word after the call is the command, for the high byte.
SendStep = $48B4

;; Sends a command for a sector, which compares the side.
;;
;; The word after the call is the command, for the high byte.
SendSide = $48C0

;; Sends a command, and starts the motors, or lets them go on. If they were off it waits until they have the speed.
;;
;; The word after the call is the command, for the high byte.
;; Entry: Send = with the command in R0
SendCommand = $48CE

.scope SendCommand

Send = $48D0

.endscope


;; Sets the VDP to write to the address in R2.
SetVdpWrite2 = $48F8

;; Sets the VDP to read from the address in R2.
SetVdpRead2 = $4908

;; Resets the controller and the card's RAM.
ResetRoutine = $4914

;; Resets the outputs, as the software reset of a TMS 9901 does, and turns the card and the second bank on again. It
;; runs in the scratchpad.
ResetCode = $4960

;; The kinds of copies for a string, the places in <TextRoutines>.
KindToVideo = $4968

KindToRam = $4969

KindFromVideo = $496A

KindFromRam = $496B

;; CALL MOVEM(type,from,to,bytes;...): copies memory. The types are 1 for VDP RAM to VDP RAM, 2 from VDP RAM to the
;; processor's memory, 3 the other way, and 4 in the processor's memory.
;;
;; In: BasicPointer = the address of the name's length, before the name.
;; Entry: Linked = after `CALL LINK("MOVEM")`, with R8 the address after LINK's closing parenthesis
MoveMemory = $496C

.scope MoveMemory

Linked = $4976

.endscope


MoveRoutines = $49DE

EndMove = $49E6

VideoToVideo = $49FE

VideoToRam = $4A30

;; Copies from the processor's memory to VDP RAM. The loop runs in the scratchpad.
RamToVideo = $4A4C

PadCopy = $4A74

RamToRam = $4A7E

;; CALL MPEEK(address,offset,variable,...;...): reads the processor's memory. A numeric variable gets a byte. A string
;; variable gets as many bytes as it is long, and the offset is added to each.
;;
;; In: BasicPointer = the address of the name's length, before the name.
;; Entry: Linked = after `CALL LINK("MPEEK")`, with R8 the address after LINK's closing parenthesis
PeekMemory = $4A8E

.scope PeekMemory

Linked = $4A98

.endscope


;; CALL VPEEK(address,offset,variable,...;...): reads VDP RAM, as <PeekMemory> does.
;; Entry: Linked = after `CALL LINK("VPEEK")`, with R8 the address after LINK's closing parenthesis
PeekVideo = $4B14

.scope PeekVideo

Linked = $4B1E

.endscope


;; CALL MPOKE(address,offset,value,...;...): writes to the processor's memory. A number is a byte, and a string's bytes
;; get the offset added.
;; Entry: Linked = after `CALL LINK("MPOKE")`, with R8 the address after LINK's closing parenthesis
PokeMemory = $4BA0

.scope PokeMemory

Linked = $4BAA

.endscope


;; CALL VPOKE(address,offset,value,...;...): writes to VDP RAM, as <PokeMemory> does.
;; Entry: Linked = after `CALL LINK("VPOKE")`, with R8 the address after LINK's closing parenthesis
PokeVideo = $4C22

.scope PokeVideo

Linked = $4C2C

.endscope


;; CALL WRTRG(register,value;...): writes to a register of the VDP.
;; Entry: Linked = after `CALL LINK("WRTRG")`, with R8 the address after LINK's closing parenthesis
WriteRegister2 = $4CAA

.scope WriteRegister2

Linked = $4CB4

.endscope


;; CALL EXEC(address;...): runs code in the machine's language, which returns to R11.
;; Entry: Linked = after `CALL LINK("EXEC")`, with R8 the address after LINK's closing parenthesis
ExecuteCode = $4D02

.scope ExecuteCode

Linked = $4D0C

.endscope


;; Ends a statement with an error: <BasicToken> is not 0 but $07, the first byte of the instruction here.
;; Entry: Fail = the end with an error
FailStatement = $4D3A

.scope FailStatement

Fail = $4D3C

.endscope


;; Ends a statement.
;; Entry: Leave = with <BasicToken> as it is
;; Entry: Return = with <CallReturn> as it is, and the return address in R11
EndStatement = $4D44

.scope EndStatement

Leave = $4D4A

Return = $4D4E

.endscope


;; Gets the program's next byte, from VDP RAM, or from the memory expansion for an address from $8000 on.
;;
;; In: R8 = its address.
;; Out: R1 = the byte, in the high half; R8 = the next byte's address.
GetToken = $4D7A

;; Gets the program's next byte without stepping the address.
;;
;; In: R8 = its address.
;; Out: R1 = the byte, in the high half.
PeekToken = $4D82

;; The bits of <StatementFlags>: the variable gets the value, and the argument is a string.
ToStore = $4D9C

IsText = $4D9E

;; Finds a variable in the symbol table, or ends the statement with an error.
;;
;; In: R5 = the kind of the variable, in the high half; NameText = the name after its length.
;; Out: R3 = its entry's address in VDP RAM.
FindVariable = $4DA0

;; The powers of 10, for <GetDecimal>.
Powers = $4DFE

FromDigit = $4E08

LastDigit = $4E09

;; Makes an integer of a number in the program's text.
;;
;; In: NameText = the digits after their number.
;; Out: Float = the integer.
GetDecimal = $4E0A

;; Makes a byte a number of TI BASIC, with the exponent of 100 and $40, and the digits of 100.
;;
;; In: Float = the byte, in the low half.
;; Out: Float = the number.
MakeFloat = $4E4C

Hundred = $4E8C

;; Makes a number of TI BASIC an integer, if it isn't negative and at most 65535. A larger one loses its high bits.
;;
;; In: Float = the number.
;; Out: Float = the integer.
GetInteger = $4E90

;; Copies a name or a number of the program's text to <NameText>, up to the next token.
;;
;; In: R8 = its address.
;; Out: R1 = the token, in the high half; R3 = the length, in the high half; R8 = the token's address.
GetName = $4EDA

;; Gets an argument that is a number: digits, a numeric variable, or an element of an array.
;;
;; In: R8 = its address in the program.
;; Out: Float = the integer; R8 = the address after it.
GetNumberArgument = $4F40

;; Gives a byte to a numeric variable.
;;
;; In: R8 = the variable's address in the program; Float = the byte, in the low half.
;; Out: R8 = the address after it.
StoreNumber = $4F84

;; Gets the index of an array: digits or a numeric variable.
;;
;; In: R8 = the address of the parenthesis.
;; Out: Float = the integer; R8 = the address of the closing parenthesis.
GetIndex = $4FC0

;; Gets the value of a numeric variable or stores one.
;;
;; In: R5 = the kind; R7 = the byte to store; R8 = the program's address after the name.
;; Out: Float = the integer; R8 = the address after the variable.
AccessNumber = $5012

BadArgument = $50B2

;; Finds the string of a string variable. It must not be empty.
;;
;; In: R5 = the kind; R8 = the program's address after the name.
;; Out: TextAddress = the string; TextLength = its length; R8 = the address after the variable.
FindText = $50B6

;; Reads a number from VDP RAM to <Float>.
VideoToFloat = $5118

;; Copies a number from the address in R1 to <Float>.
RamToFloat = $512A

;; Writes the number in <Float> to VDP RAM.
FloatToVideo = $513A

;; Copies the number in <Float> to the address in R1.
FloatToRam = $514C

;; Sets the VDP to write to the address in R0.
SetVideoWrite = $515C

;; Sets the VDP to read from the address in R0.
SetVideoRead = $516C

;; Reads a word from VDP RAM to R1.
ReadVideoWord = $5178

;; Gets an argument that is a number or a string. For a string it goes on with the copy of <TextKind>.
;;
;; In: R8 = its address in the program; TextKind = the copy, or $FF for none.
;; Out: Float = the integer; R8 = the address after it; StatementFlags = whether it is a string; TextAddress = the
;;   string; TextLength = its length.
;; Entry: TextVariable = for a string variable, with the token after its name in R1
;; Entry: HasText = for a string that is found
GetArgument = $5186

.scope GetArgument

TextVariable = $51F0

HasText = $5202

.endscope


;; The copies of strings.
TextRoutines = $521E

ToRamEntry = $5220

FromVideoEntry = $5222

FromRamEntry = $5224

;; Gives a byte to a numeric variable, or fills a string variable with the copy of <TextKind>.
;;
;; In: R8 = the variable's address in the program; Float = the byte, in the low half; TextKind = the copy.
;; Out: R8 = the address after it; StatementFlags = whether it is a string; TextLength = its length.
StoreArgument = $5226

;; Copies a string to VDP RAM, with <Bias> added.
TextToVideo = $5276

;; Copies a string to the processor's memory, with <Bias> added.
TextToRam = $52D0

;; Copies VDP RAM to a string, with <Bias> added.
VideoToText = $530E

;; Copies the processor's memory to a string, with <Bias> added.
RamToText = $5366

;; The names of the CALL statements for `CALL LINK`, of six characters. Those for Extended BASIC start with the fourth.
BasicCommandNames = $53A0

CommandNames = $53B2

;; The routines with these names. They are copied to the low memory, so they have no addresses in themselves. Each has
;; the same length but the last one, `MGR`.
;; Entry: ForBoth = the ones for Extended BASIC too
;; Entry: Finish = the end
BasicCommandCode = $53E2

.scope BasicCommandCode

ForBoth = $53F4

Finish = $546E

.endscope


;; Adds the names of CALL statements to the table of Extended BASIC's loader, and their code after its programs.
AddCommandsRoutine = $5472

;; Puts the loader in the low memory for TI BASIC, and adds the names of the CALL statements.
AddBasicRoutine = $54B2

;; Returns from a routine that `call` called in the first bank.
;; Entry: Go = the start. The instruction before it is only for <AddBasicRoutine> to copy.
ReturnToFirstBank = $5506

.scope ReturnToFirstBank

Go = $5508

.endscope


LoaderMemory = $5528

Utilities = $5528

;; The utilities' code.
LoaderCode = $5554

;; The table of the utilities' names.
LoaderNames = $5B06

;; CALL ILR: puts TI's loader and utilities in the low memory.
InitLowMemory = $5BCE

LoaderNamesEnd = $5BCE

HasExpansion = $5BE2

;; Finds out if there is a memory expansion.
;;
;; It returns to the word after the next one if there is one.
TestExpansion = $5BEE

;; Puts TI's loader and utilities, from <LoaderMemory> on, in the low memory, and clears the memory between.
PutLoader = $5C0C

;; CALL LR("device.name"): loads a file of object code, and runs it.
;; Entry: Linked = after `CALL LINK("LR")`, with R8 the address after LINK's closing parenthesis
LoadAndRun = $5C52

.scope LoadAndRun

Linked = $5C5C

.endscope


LoadFile = $5C6E

;; A PAB for a file of object code: OPEN for INPUT, with DISPLAY, FIXED records of 80 characters.
ObjectPab = $5D2A

;; CALL LLR("name"): runs a program that is loaded, by its name.
;; Entry: Linked = after `CALL LINK("LLR")`, with R8 the address after LINK's closing parenthesis
LinkCode = $5D32

.scope LinkCode

Linked = $5D3C

.endscope


LinkName = $5D4E

;; CALL RUN("DSKn.name"): loads a program in the format of memory images, and runs it. Without a name it is DSK1.UTIL1.
;; Entry: Linked = after `CALL LINK("RUN")`, with R8 the address after LINK's closing parenthesis
RunFile = $5DCC

.scope RunFile

Linked = $5DD6

.endscope


RunName = $5DE0

;; A PAB for a memory image: LOAD, to `FILE_COPY`, at most $2100 bytes.
ImagePab = $5EA6

DefaultName = $5EAF

DefaultNameEnd = $5EBA

SecondFill = $5EC4

;; The end of `ToSecondBank`, with the ROM's second bank on.
InSecondBank = $5F6C

;; Goes back to the first bank, where the instruction after the switch returns.
ToFirstBank = $5F74

SecondChecksums = $5F78

SecondFill2 = $5F80

DiskStatus = $5FF0

DiskTrack = $5FF2

DiskData = $5FF6

DiskSetCommand = $5FF8

DiskSetTrack = $5FFA

DiskSetSector = $5FFC

DiskSetData = $5FFE

;; The return address in the first bank.
CallReturn = $8300

;; Its start.
Pad = $8300

;; The address of the first file, where the program starts, or 0 before it is loaded.
ProgramStart = $8300

FirstReturn = $8302

GplCaller = $8302

;; `StartWithoutCard` in the scratchpad.
StartCode = $8302

SecondReturn = $8304

XmlEntryCopy = $8304

;; The statement's return address.
CallerReturn = $8306

ThirdReturn = $8306

;; The routine of the file's drive.
DriveRoutine = $8308

;; The GROM address to restore after a statement in GROM, and that after the statement, or 0.
GromAddress = $8308

GromEnd = $830A

;; The address of the last character of the file's name, in VDP RAM.
ImageNameEnd = $830A

;; The start of a memory image: not 0 when another file follows, the length, and the address.
FileMore = $8310

FileLength = $8312

FileAddress = $8314

;; TI BASIC's place in the program.
BasicPointer = $832C

;; The order of a track's sectors for <FormatRoutine>, from the caller.
SectorOrder = $8338

;; The address of TI BASIC's symbol table in VDP RAM.
BasicSymbols = $833E

;; TI BASIC's next character or token.
BasicToken = $8342

;; The return address of <SectorCall>.
SectorReturn = $8348

;; The first of the console's floating point registers.
Float = $834A

;; The sector, and what <FormatRoutine> returns: the disk's sectors.
Sector = $834A

;; The drive, 1 to 4, and for `BuffersSubprogram::SetBuffers` the number of files.
Drive = $834C

;; Not 0 to read. For <FormatRoutine> it is the number of tracks, and other subprograms have other uses for it.
Reading = $834D

;; The buffer's address in VDP RAM, or a name's.
Buffer = $834E

;; The word before the memory of the stack's service, `VdpService`'s workspace.
ServiceWs = $834E

;; The error, or 0. On the way in it is a parameter of a subprogram, a word or a byte.
Result = $8350

;; For <FormatRoutine>, the number of sides.
Sides = $8351

InnerReturn = $8352

;; The length of a device's name, for a device's routine, and the address after it.
NameLength = $8354

;; The PAB, or 0 for a subprogram that has none. When the console calls the card, the length of the device's name.
PabAddress = $8354

;; Bits: <ToStore> and <IsText>.
StatementFlags = $8354

;; What is added to a string's bytes: TI BASIC has its characters on the screen with 96 more.
Bias = $8355

;; The open file's block, from its descriptor record. Before there is one, the byte after the mark of the card's memory.
;; When the console calls the card, the address after the device's name.
FileBlock = $8356

NameEnd = $8356

;; A string or, for a copy, where it starts: from $8000 on in the memory expansion, and else in VDP RAM.
TextAddress = $8356

;; The other address of a copy.
MemoryAddress = $8358

;; The volume information in VDP RAM.
Volume = $8358

TextLength = $835A

;; The vector for `VdpService`: its workspace, and its address.
VdpServiceVector = $835A

;; The copy for a string, a place in <TextRoutines>, or negative for none.
TextKind = $835B

;; A name's length, and its characters.
NameText = $835E

;; The loop of <RamToVideo>, in the scratchpad.
PadLoop = $835E

;; The stack's address in VDP RAM: `VdpService`'s R12.
Stack = $8366

;; Its R15, the caller's status. The low byte is also the console's variable for the list of a header that its search
;; reads.
ServiceStatus = $836C

;; The last address of VDP RAM that is free, in the console's variables.
VdpTop = $8370

;; The stack of GPL: the low byte of the address of its last word.
GplStack = $8373

;; Which part of the keyboard the console looks at.
KeyUnit = $8374

;; The end of a program of Extended BASIC in the memory expansion, or 0.
HighMemoryTop = $8384

;; The console's memory of the last keys.
KeyState = $83C6

;; The card that the console's search for a device is at.
SearchCru = $83D0

;; The item of the card's list that the search is at.
SearchItem = $83D2

;; The console's copy of the VDP's register 1.
VdpModeCopy = $83D4

;; Where <BasicCommandCode> keeps its return address.
LinkReturn = $83D8

;; The GPL interpreter's workspace.
GplWs = $83E0

SoundChip = $8400

VdpReadData = $8800

VdpStatus = $8802

VdpWriteData = $8C00

VdpWriteAddress = $8C02

SpeechRead = $9000

SpeechWrite = $9400

GromReadData = $9800

GromReadAddress = $9802

GromWriteData = $9C00

GromWriteAddress = $9C02

