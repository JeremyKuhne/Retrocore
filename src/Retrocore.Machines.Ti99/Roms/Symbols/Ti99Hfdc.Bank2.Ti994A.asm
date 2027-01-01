; rom: $4000-$4FFF sha256=cc94b69ea9168c5b6e7392541ab04f7f4c40b4961448bd8c90632bf3c1bbce8c
; data: $4000-$4013
; data: $4042-$4045
; data: $404C-$404F
; data: $4056-$4059
; data: $4060-$4063
; data: $406A-$406D
; data: $4074-$4077
; data: $43D2-$43D3
; data: $46C6-$46D9
; data: $493C-$4FFF
; equate: Clock
; equate: ClockControl
; equate: ClockSeconds
; equate: ControllerCommand
; equate: ControllerData
; equate: ControllerDataWrite
; equate: InterruptStatus
; equate: UtilityNamesEnd
;; The names of the Myarc HFDC's ROM, bank 2, $4000-$4FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu TMS9900

;; For `Ti99Utilities.asm`: not CorComp's version.
CORCOMP = 0

;; $60 more than a character's code is its number on TI BASIC's screen.
SCREEN_OFFSET = 96

SHOW_PROTECTION = 250

SHOW_TYPE = 251

SHOW_NAME = 253

SHOW_NUMBER = 254

;; The low byte of a drive's form that can read high density.
HIGH_DENSITY = 255

NEW_LINE = 255

;; The bit of a VDP address that is to write.
VDP_WRITE = 16384

;; What to add to an address in the card's RAM, with <DmaOffset>, for the controller, which sees the RAM from 0 on.
RAM_TO_DMA = 51200

;; The high byte of the drive for a name without a drive's number.
ANY_DRIVE = 65280

;; Looks at the keyboard.
;; Also: SCAN (TIEA81)
ConsoleScan = $0E

;; Goes on with the GPL interpreter.
ConsoleInterpreter = $6A

;; The tables of the instruction `XML`.
ConsoleXmlTables = $0CFA

;; The start of the loader's memory. The mark says that the utilities are there.
LoaderMark = $2000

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

;; The instruction `XML $F0` in GPL. Its routine's address is the word at the start of the scratchpad.
GplReturn = $20FA

;; Runs a routine in GPL, for `blwp`. The word after the call is its address.
;; Also: GPLLNK (TIEA81)
GplLinkVector = $20FC

;; Runs a routine of the console's ROM, for `blwp`. The word after the call is its number in the tables of `XML`, times
;; $100, or the address, from $8001 on, of a routine's.
;; Also: XMLLNK (TIEA81)
XmlLinkVector = $2100

;; Looks at the keyboard, as the console does, for `blwp`.
;; Also: KSCAN (TIEA81)
KeyScanVector = $2104

;; Writes the high byte of R1 to the address in R0 in VDP RAM, for `blwp`.
;; Also: VSBW (TIEA81)
WriteByteVector = $2108

;; Writes R2 bytes from the address in R1 to the address in R0 in VDP RAM, for `blwp`.
;; Also: VMBW (TIEA81)
WriteManyVector = $210C

;; Reads the byte at the address in R0 in VDP RAM to the high byte of R1, for `blwp`.
;; Also: VSBR (TIEA81)
ReadByteVector = $2110

;; Reads R2 bytes from the address in R0 in VDP RAM to the address in R1, for `blwp`.
;; Also: VMBR (TIEA81)
ReadManyVector = $2114

;; Writes the low byte of R0 to the VDP register that the high byte has the number of, for `blwp`.
;; Also: VWTR (TIEA81)
WriteRegisterVector = $2118

;; Calls a device or a subprogram of a card, for `blwp`. The word after the call is 8 for a device and 10 for a
;; subprogram, and <NameEnd> has the address of the name's length in VDP RAM.
;;
;; Out: equal = an error; R0 = its number, in the high byte.
;; Also: DSRLNK (TIEA81)
DeviceLinkVector = $211C

;; Loads a file of object code, for `blwp`. <NameEnd> has the address of the length of the name in its PAB.
;;
;; Out: equal = an error; R0 = its number, in the high byte, but see <EndLoad> for Myarc's ROMs.
;; Also: LOADER (TIEA81)
LoaderVector = $2120

;; Runs a program by its name in the table of the names. A card's routine starts before
;; <LinkProgram::Start>, to turn the card off: two bytes in Myarc's, with R0 0, and four in CorComp's.
;; Entry: Start = without a card
;;
;; In: Float = the name, six characters with spaces.
;; Uses: R0, R1, R2, R12
;; Entry: Finish = returns to the caller of the card with no token for TI BASIC
;; Entry: Return = returns to the caller of the card
LinkProgram = $2124

.scope LinkProgram

Start = $2126

Next = $2130

Compare = $213C

Finish = $215A

Return = $2160

Before = $216A

.endscope


;; The routine of <XmlLinkVector>.
XmlLink = $2170

;; $AA: the first byte of a card's ROM.
CardMark = $217B

.scope XmlLink

Go = $2192

.endscope


;; The routine of <GplLinkVector>.
GplLink = $219E

.scope GplLink

Next = $21AE

NotFirst = $21C0

Found = $21C4

Returned = $21EC

.endscope


;; The routine of <KeyScanVector>.
KeyScan = $21F2

;; The routine of <WriteByteVector>.
WriteByte = $2208

;; The routine of <WriteManyVector>.
WriteMany = $2214

.scope WriteMany

Next = $2218

.endscope


;; The routine of <ReadByteVector>.
ReadByte = $2222

;; The routine of <ReadManyVector>.
ReadMany = $222E

.scope ReadMany

Next = $2232

.endscope


;; The routine of <WriteRegisterVector>.
WriteRegister = $223C

;; Sets the VDP to the address in the caller's R0, to write or to read.
;;
;; Out: R1 = the caller's R1; R2 = the caller's R2.
;; Entry: SetRead = to read
SetWrite = $224E

.scope SetWrite

SetRead = $2254

Set = $2256

.endscope


;; Makes a number of TI BASIC from an integer: the exponent of 100 and $40, and the digits of 100. For a
;; negative one the first word, the exponent and the first digit, is negated.
;;
;; In: Float = the integer; R11 = the return address.
;; Out: Float = the number.
;; Uses: R0, R1, R3, R4, R5, R6, R7, R8
MakeNumber = $226E

.scope MakeNumber

Two = $22A8

One = $22B6

Return = $22C6

.endscope


;; The routine of <DeviceLinkVector>.
;; Entry: Fail = ends with the error in R1
DeviceLink = $22C8

.scope DeviceLink

NextCharacter = $22E6

NameEnds = $22FA

NextCard = $2326

NoCard = $232C

.endscope


;; $20: the bit of the status register for equal.
EqualBit = $2336

.scope DeviceLink continued

NextItem = $2350

Item = $2356

Compare = $2372

Call = $237A

NoDevice = $239E

NoError = $23A2

Fail = $23A4

.endscope


;; Loads a file of object code. A card's routine starts before <LoadProgram::Start>, to turn the card off:
;; two bytes in Myarc's, with R0 0, and four in CorComp's.
;; Entry: Start = without a card
;;
;; In: NameEnd = the address of the name's length, in its PAB in VDP RAM.
LoadProgram = $23AE

.scope LoadProgram

Start = $23B0

Failed = $23C6

.endscope


;; The routine of <LoaderVector>. A tag before each item in a record says what it is.
;;
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R12
;; Entry: Tag = the routines of the tags are at offsets from it, in <TagRoutines>
;; Entry: Next = the next item
LoadObject = $23CA

;; A period.
Period = $23EF

.scope LoadObject

Tag = $2408

NextRecord = $240E

Next = $2410

Return = $2432

.endscope


;; Closes the file.
;;
;; Uses: R0, R1, R10
CloseObjectFile = $2434

;; Ends the load with an error.
;;
;; In: R0 = its number, in the high half. In Myarc's ROMs closing the file loses it: the caller gets the high byte of
;;   the buffer's address.
;; Entry: Failed = without closing the file
EndLoad = $244A

.scope EndLoad

Failed = $244E

.endscope


;; Loads the items of a record.
;; Entry: First = with the tag's number in R3
;; Entry: Module, Entry, AbsoluteEntry, Checksum, Origin, AbsoluteOrigin, Data, AbsoluteData, Reference,
;; AbsoluteReference, Definition, AbsoluteDefinition = the routines of the tags
;; Entry: OutOfMemory = for no more memory
;; Entry: Fail = ends with the error in R0
LoadItems = $2456

.scope LoadItems

First = $245A

Module = $246E

Low = $248C

Fits = $24A0

SkipName = $24A2

NextCharacter = $24A6

ToNext = $24AE

OutOfMemory = $24B0

ToFail = $24B4

Entry = $24B6

AbsoluteEntry = $24B8

Checksum = $24BE

Fail = $24C8

Origin = $24CA

AbsoluteOrigin = $24CC

Data = $24D0

AbsoluteData = $24D2

Reference = $24DA

AbsoluteReference = $24DC

NextName = $24E4

Continue = $24EE

CompareName = $24F0

NextPlace = $2508

Drop = $2510

Definition = $251A

AbsoluteDefinition = $251C

NextOther = $2520

Other = $2524

Positive = $252E

NextUse = $254A

Move = $255E

Duplicate = $2572

ToError = $257A

.endscope


;; Ends for no more memory.
NoRoom = $257E

;; Reads a name to a new entry in the table of the names.
;;
;; In: R0 = its address.
;; Out: R4 = the entry; R6 = the table's end.
;; Uses: R3, R9, R10
GetSymbol = $2582

.scope GetSymbol

Next = $259C

.endscope


;; Reads the number after a tag: two bytes of a compressed file, or four hexadecimal digits.
;;
;; Out: R0 = the number.
;; Uses: R3, R9, R10
GetItemNumber = $25B0

.scope GetItemNumber

Digits = $25C8

Next = $25CC

.endscope


;; Gives the value of a hexadecimal digit, or of a letter after F for a tag.
;;
;; In: R3 = the character.
;; Out: R3 = the value.
;; Entry: IllegalTag = ends for a tag that there isn't
GetDigit = $25DE

.scope GetDigit

Return = $25F2

IllegalTag = $25F4

.endscope


;; Calls the device of <DeviceLink>'s last call again, and gets the record.
;;
;; Out: R1 = the next byte's address; R2 = the bytes left; R3 = the byte; R8 = the sum.
;; Uses: R0
;; Entry: NextByte = gets the next byte, from the next record at the end of this one
ReadRecord = $25FA

.scope ReadRecord

NextByte = $2648

NoDevice = $2654

Failed = $265A

.endscope


;; Looks for a name without a definition in the table of the names.
;;
;; Out: R1 = the table's start, and it returns two bytes on; or R0 = the error, and it returns to the caller's next
;;   word.
CheckNames = $2660

.scope CheckNames

Next = $2664

Missing = $2676

.endscope


;; The routines of the tags 0 to 9 and A to I: the distance from <LoadObject::Tag> in words. The check of a tag also
;; lets J to P through, whose bytes are after the table, except in CorComp's version of 1989.
TagRoutines = $267C

UtilitiesEnd = $2690

;; The names that every program can use, in the table that <LoadObject> adds a program's names to.
UtilityNames = $3F38

;; The routines of this bank that the others go to.
Bank1Routines = $4000

;; The end of the low memory and of the table of the names.
UtilityNamesEnd = $4000

;; Bits of an FDR's flags, and two bytes to compare with.
Bank1Bits = $400E

;; Copies the pieces of the utilities to the memory expansion, and goes back to the fourth bank.
PutUtilities = $4014

;; Ends a request in the first bank.
;;
;; In: R3 = the file's `File`.
;; Entry: Fail = keeps the file, with the error in R0
;; Entry: Success = without another error
;; Entry: Free = frees the file's block, with the error in R0
CloseFile = $4032

.scope CloseFile

Free = $4034

Fail = $4036

Success = $403A

.endscope


;; Reads a sector, given by its unit: `UnitAccess::Read`.
;;
;; Entry: Go = goes to the third bank with the routine in R0
ReadUnitFrom1 = $4042

.scope ReadUnitFrom1

Go = $4048

.endscope


;; Writes a sector, given by its unit.
WriteUnitFrom1 = $404C

;; Reads a sector, given by its number.
ReadSectorFrom1 = $4056

;; Finds the sector at the file's position.
NextFileSectorFrom1 = $4060

;; Finds a sector of the file.
FindFileSectorFrom1 = $406A

;; Gets the volume information block of a floppy disk.
GetVolumeFrom1 = $4074

;; Sets the address in VDP RAM to read from, or, with $4000 in the word, to write to.
;;
;; In: R1 = the address, and in the first entry the word after the call = what to add.
;; Uses: R1.
;; Entry: AtR1 = with the address in R1 alone
PointVdp = $407E

.scope PointVdp

AtR1 = $4080

.endscope


;; Writes the FDR in the buffer.
;;
;; In: R3 = the file's `File`. R9 = the FDR.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
PutFdr = $408A

;; Reads an FDR of the file, and then the one before it, up to the file's first.
;;
;; In: R0 = the FDR's unit. R3 = the file's `File`. R9 = the buffer.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
;; Entry: First = goes to the first from the one in the buffer, unless the file is on a floppy disk
FetchFdr = $40A4

.scope FetchFdr

First = $40BE

.endscope


;; Makes `Scratch` the buffer of the sectors to read.
;;
;; Out: R1 = `Scratch`.
UseScratch = $40D2

;; Reads a record of a directory that is open as a file, or shows a line of `CALL DIR`. The first record is the volume,
;; and the others are its files and then its directories. After the last one there is one without a name.
;;
;; In: R1 = where the record goes. R3 = the file's `File`. R8 = the directory's record or the volume's. R9 = its index.
;; Entry: Again = for `CALL DIR`
ReadDirectory = $40E4

.scope ReadDirectory

Again = $40EC

.endscope


;; Ends with the error of the end of the file.
EndOfFile = $4378

;; The operations read and write.
;;
;; In: R2 = the block's place, or `NO_FILE`. R3 = the file's `File`. R6 = the operation and the flags. R8 = the data's
;;   buffer. R9 = the FDR.
;; Entry: NotOpen = ends for a file that isn't open
ReadOrWrite = $4382

.scope ReadOrWrite

NotOpen = $4388

.endscope


;; Reads or writes a record of fixed length.
Fixed = $4522

;; Copies bytes from the program's buffer.
;;
;; In: R1 = where they are in the CPU's memory, unless they are in VDP RAM. R2 = how many. R10 = where they go.
;; Out: R1 = after the bytes in the CPU's memory. R10 = after the place.
;; Uses: R2, R7.
TakeFromCaller = $45EA

;; Writes the sector in the file's buffer, if it changed.
;;
;; In: R3 = the file's `File`. R8 = the buffer.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
;; Entry: IfChanged = begins the routine
WriteBuffer = $4602

.scope WriteBuffer

IfChanged = $460A

.endscope


;; Notes which sector the file's buffer has.
;;
;; In: R3 = the file's `File`. Unit = its unit. Place = its place in that.
NoteSector = $4636

;; Counts the units that are free in a part of the map, where a bit is 1 for one in use.
;;
;; In: R0 = the words of the map. R6 = the map. R7 = the count so far. R10 = the units that are left on the disk.
;; Out: R7 = the count. R10 = the units after these, or 0.
;; Uses: R0, R5, R6.
CountFreeUnits = $464A

;; Puts a time and a date into the record, each as six numbers: the seconds, minutes, hour, day, month and year.
;;
;; In: R10 = the two words. The time has five bits for the hour, six for the minutes and five for the seconds, which it
;;   counts by two. The date has seven bits for the year from 1900 on or, below 80, from 2000 on, four for the month and
;;   five for the day.
;; Uses: R0, R10.
PutDate = $4678

;; Puts a number with a sign into the record: a vector for `blwp`, as the four after it. Each number has its length, 8,
;; before it.
PutSigned = $46C6

;; Puts a number without a sign.
PutUnsigned = $46CA

;; Puts a number of units as one of sectors.
PutUnits = $46CE

;; Puts the number of sectors that `Name` has from its fifth byte on.
PutSectors = $46D2

;; Puts a name, up to its first space.
PutName = $46D6

;; Makes a number of the console's form, in eight bytes: an exponent for the base 100, and seven digits. The registers
;; below are the caller's.
;;
;; In: R0 = the number. R1 = where it goes in the CPU's memory.
;; Out: R1 = after it.
;; Entry: FileSectors = for the number of sectors at `Name + 4`
;; Entry: Signed = for a number with a sign
;; Entry: Unsigned = for one without
ToFloat = $46DA

.scope ToFloat

FileSectors = $46FA

Signed = $4708

Unsigned = $470C

.endscope


;; Puts a text with its length before it into the record. The registers below are the caller's.
;;
;; In: R0 = a name of up to ten characters.
;; Entry: Counted = puts R6 bytes from R2 on
PutText = $478A

.scope PutText

Counted = $479E

.endscope


;; The operations close and restore. What was written goes to the disk first.
;;
;; Entry: Failed = goes on after an error in R0
;; Entry: WriteAll = goes on for an open file
;; Entry: Next = goes on when all is written
CloseOrRestore = $47CA

.scope CloseOrRestore

Failed = $47D4

WriteAll = $47D8

Next = $4868

.endscope


;; The operation status: the bits of a file that is open.
;;
;; In: R3 = the file's `File`. R9 = its FDR.
Status = $487C

;; Not used.
Unused1 = $493C

LoaderMemory = $493E

ControllerData = $4FD0

ControllerDataWrite = $4FD2

InterruptStatus = $4FD4

ControllerCommand = $4FD6

;; The clock's first register, for its control. Reading it tells whether the time went on since the last read.
Clock = $4FE0

;; The tens of the seconds. The other digits of the time and the date are before and after it.
ClockSeconds = $4FE6

;; The clock's last register.
ClockControl = $4FFE

;; The code that changes the ROM's bank. It runs in the card's RAM, at $5000. R0 has a routine's place in its bank's
;; table, and the word before the workspace gets the bank to return to.
;;
;; Entry: Select = selects the bank in R1, and goes to the routine
;; Entry: Return = goes back to the caller of a `blwp`, in the bank before the workspace
;; Entry: InBank1 = goes to a routine of the second bank
;; Entry: InBank0 = goes to a routine of the first bank
;; Entry: InBank3 = goes to a routine of the fourth bank
BankCode = $5000

.scope BankCode

Select = $500C

Return = $5016

InBank1 = $501E

InBank0 = $5024

InBank3 = $5032

.endscope


;; Not cleared at power-up: the mark says that the routine at power-up has run.
PoweredUp = $5038

;; The workspace of the card's routines, with the bank to return to before it.
CardBank = $503C

CardWs = $503E

CardWsR12 = $5056

;; The workspace of the routines for a file's sectors, and of some others.
FileBank = $505E

FileWs = $5060

FileWsR12 = $5078

;; The workspace of the routines for `Volume`.
VolumeBank = $5080

VolumeWs = $5082

VolumeWsR12 = $509A

;; The PAB of the operation. For a subprogram the first word has its number, and the buffer and the record the addresses
;; of its operands.
Pab = $50A2

;; A name, or the clock's digits, or numbers to show.
Name = $50DA

;; The date and the time, in the form that FDRs have.
Today = $50E6

Now = $50E8

;; The drive. For the name of a volume it is <ANY_DRIVE> until that is found.
DriveNumber = $50EA

;; How many files and directories the current directory has, in a byte each.
EntryCounts = $50EC

;; The unit of the FDR to take out of the index. <EntryCounts> and this one have other uses for a while.
OldUnit = $50EE

;; The address to go back to from the card. Two bytes on it says that the request is done.
CallerReturn = $50F0

;; The part of the scratchpad that the card uses, with the operands of subprograms.
SavedPad = $50F2

SavedDrive = $50F6

SavedBuffer = $50F8

SavedResult = $50FA

SavedNameLength = $50FE

SavedNameEnd = $5100

SavedVdpTop = $511A

SavedKeyUnit = $511E

;; Not 0 when a file of the first hard disk stands for DSK1.
Emulating = $5144

;; Not 0 after the first look for that file.
EmulationKnown = $5146

;; Not 0 while the name's device is looked up as a directory of a hard disk.
InDirectory = $5148

;; Not 0 for the device DSK1.
IsDsk = $514A

;; Not 0 for a floppy disk.
OnFloppy = $514C

;; The address of the directory's name, or 0 for the main one.
Subdirectory = $514E

;; The last drive to look for a volume on.
LastDrive = $5150

;; Not 0 for a sector of the file that stands for DSK1.
Emulated = $5154

;; The number of files that programs can have buffers for in VDP RAM.
FileLimit = $5156

;; Not 0 for the device `TIME`.
IsClock = $5158

;; Not 0 for a sector that is given by its number, and not by its unit.
BySector = $515A

;; What to add to a buffer's address in the card's RAM for the controller's, besides <RAM_TO_DMA>.
DmaOffset = $515C

;; A sector that waits while another is written, and its place in the unit.
OtherUnit = $515E

OtherPlace = $5160

;; For a record of fixed length, its number in the sector.
RecordInSector = $5162

;; The place in its unit of the file's sector to find, while FDRs are read.
WantedPlace = $5164

;; Not 0 for a PAB in VDP RAM with data in the CPU's memory.
PabInVdp = $5166

;; Not 0 after the wait for the first hard disk.
DiskWaited = $5168

;; The tables of the hard disks, from the place of a drive 0 on.
DriveTables = $516A

;; The sectors of a track and the units for FDRs of the drive.
FirstUnits = $516A

;; Not 0 for the second try with a hard disk's sector.
SecondTry = $516C

;; Bits of the command to write: less current, and the compensation.
WriteBits = $516E

;; How often to double a unit's number for that of a floppy disk's sector.
UnitShift = $5170

;; The tables of the floppy drives, from the place of a drive 0 on.
FloppyTables = $5182

;; For each floppy drive, from the switches: the number of its tracks, the speed of its steps, and <HIGH_DENSITY>.
FloppySetups = $51CA

;; Not 0 for a name that ends in a period, that of a directory.
EndsInPeriod = $51DA

;; For each hard disk the unit of the current directory's record, and the length of its path, from the place of a drive
;; 0 on.
CurrentPaths = $51DC

;; Not 0 for a subprogram, which has no PAB to give back. It is in the place of a drive 0, as the next one.
NoPab = $51DC

;; Not 0 for a subprogram that gets the controller's errors.
DetailedErrors = $51DE

;; The address of the buffer for a sector.
SectorBuffer = $51EC

;; The sector: its unit, and its place in that.
Unit = $51EE

Place = $51F0

;; The unit that the program wanted, while the disk's form is read.
WantedUnit = $51F2

;; Not 0 after the first track was formatted once.
FormatPass = $51F4

;; The unit of the directory's record.
DirectoryUnit = $51F6

;; Not 0 when the sector is on a floppy disk.
IsFloppy = $51F8

;; The drive's entry of <FloppySetups>.
FloppySetup = $51FA

;; The controller's user outputs that select the floppy drive.
FloppySelect = $51FE

;; Not 0 while a disk's first sector is read for its form.
Buffered = $5200

;; Two bytes of the scratchpad while the console looks at the keyboard.
SavedStatus = $5202

SavedUnit = $5204

;; The file's sector to find.
WantedSector = $5206

;; The units that a floppy disk's file still needs, and where to look for them.
UnitsWanted = $520A

NextUnit = $520C

SavedR8 = $520E

SavedR11 = $5212

;; The groups that an FDR still has room for.
ClustersLeft = $5214

;; Not 0 when `Volume` has changed. The next byte has its drive, or 0.
VolumeChanged = $5218

;; A sector, or what a track is formatted from.
Scratch = $521A

;; A row of the screen, on its way up.
RowBuffer = $5224

;; The order of the sectors in a track to format.
SectorOrder = $52F6

;; The FDR of the file that stands for DSK1.
EmulationFdr = $531E

;; Two pages of the RAM that can change: a file's block.
PageWindow = $5400

;; The volume information block of a floppy disk. This page of the RAM and the next ones are not at the addresses that
;; the controller has for them.
Volume = $5422

;; Where a disk's first sector goes to find out its form.
FormBuffer = $5526

FileWindow = $5800

;; The utilities' code.
LoaderCode = $5956

;; The table of the utilities' names.
LoaderNames = $5EF0

;; The bank's own number.
OwnBank1 = $5FBE

;; The scratchpad.
Pad = $8300

;; TI BASIC's place in the program.
BasicTokenPointer = $832C

;; TI BASIC's token.
BasicToken = $8342

;; The workspace of the routines for sectors, with the bank to return to before it.
SectorBank = $8348

;; A number of TI BASIC, or the name for a `CALL LLR`. It is also the workspace <SectorWs>.
Float = $834A

SectorWs = $834A

;; A drive, or a number of files.
Drive = $834C

;; Not 0 to read. Other subprograms have other uses for it.
Access = $834D

;; The operand of some subprograms: the address of a buffer or a name.
Buffer = $834E

;; The result of a subprogram. On the way in it is an operand, a byte or a word.
Result = $8350

;; The length of the device's name. In the first byte, $80 stands for a PAB in the CPU's memory.
NameLength = $8354

;; The address after the device's name in the PAB.
NameEnd = $8356

;; R12 of <SectorWs>.
SectorCru = $8362

;; Where `CommandCode` runs. The entry two bytes on doesn't change output 3.
StartCommand = $836A

;; The last address of VDP RAM that is free.
VdpTop = $8370

;; The stack of GPL: the low byte of the address of its last word.
GplStack = $8373

;; Which keys the console's scan looks at, and the key it finds.
KeyUnit = $8374

Key = $8375

;; The status of GPL.
GplStatus = $837C

;; The card that the console's search for a device is at.
SearchCru = $83D0

;; The item of the card's list that the search is at.
SearchItem = $83D2

;; The console's workspace, for the GPL interpreter. Its R12 has the card's CRU address when the card's routines begin.
GplWs = $83E0

GplWsR12 = $83F8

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

