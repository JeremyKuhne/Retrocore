; rom: $4000-$4FFF sha256=674f1b0bc54af8f88a3f9e61f718c36318a3e9e754c58398eb5c7504e88f9cbb
; data: $4000-$4025
; data: $41A2-$41C3
; data: $4494-$4497
; data: $4AC0-$4AC3
; data: $4BD8-$4BDB
; data: $4D28-$4D29
; data: $4D90-$4D95
; data: $4E4C-$4E4D
; data: $4EAE-$4EAF
; data: $4ECE-$4F1F
; data: $4FAC-$4FAF
; data: $4FBC-$4FFF
; equate: Clock
; equate: ClockControl
; equate: ClockSeconds
; equate: ControllerCommand
; equate: ControllerData
; equate: ControllerDataWrite
; equate: InterruptStatus
; equate: UtilityNamesEnd
;; The names of the Myarc HFDC's ROM, bank 3, $4000-$4FFF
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
Bank2Routines = $4000

;; The end of the low memory and of the table of the names.
UtilityNamesEnd = $4000

;; Words to compare with.
Bank2Words = $4020

;; Makes `Scratch` the buffer of the sectors to read.
;;
;; Out: R1 = `Scratch`.
;; Entry: At = with a buffer in R1, by its address as `UseScratch` has it
UseScratchBuffer = $4026

.scope UseScratchBuffer

At = $402A

.endscope


;; Takes a group of a floppy disk's FDR: two numbers of 12 bits in three bytes.
;;
;; In: R6 = the group.
;; Out: R1 = the first unit. R2 = the place in the file of the last one. R6 = the next group.
GetCluster = $4038

;; Subprogram $11 formats a floppy disk.
;;
;; In: SavedDrive = the drive, and the number of tracks. SavedResult = the density with the interleave, and the number
;;   of sides.
;; Out: SavedPad = the number of sectors, in the second word. SavedResult = an error.
FormatDisk = $404C

;; What the controller's registers get to format a track, in the three densities.
FormatGaps = $41A2

;; Reads a sector, given by its unit: a vector for `blwp` in this bank, as the three after it.
ReadUnitHere = $41B4

;; Writes a sector, given by its unit.
WriteUnitHere = $41B8

;; Reads a sector, given by its number.
ReadSectorHere = $41BC

;; Writes a sector, given by its number.
WriteSectorHere = $41C0

;; Reads or writes a sector of 256 bytes. The registers below are the caller's.
;;
;; A hard disk's sector is given by its unit, a group of 1, 2, 4, 8 or 16 sectors, and its place in that, or by its
;; number on the disk's first track. A disk's first sector has its form: how many units, tracks and heads there are.
;; Until that is known it is read alone. A floppy disk's units are its sectors.
;;
;; In: DriveNumber = the drive. OnFloppy = $FFFF for a floppy disk. Unit = the sector's unit. Place = its place in that.
;;   SectorBuffer = the buffer. DmaOffset = what to add to its address for the controller.
;; Out: R0 = 0 or an error in the high byte. equal = set for an error.
;; Entry: ReadSectorHere = reads a sector by its number, for this bank
;; Entry: ReadSector = the same for the other banks
;; Entry: WriteSectorHere = writes a sector by its number, for this bank
;; Entry: WriteSector = the same for the other banks
;; Entry: ReadHere = reads a sector by its unit, for this bank
;; Entry: Read = the same for the other banks
;; Entry: WriteHere = writes a sector by its unit, for this bank
;; Entry: Write = the same for the other banks
;; Entry: Fail = ends with the error in R0
UnitAccess = $41C4

.scope UnitAccess

ReadSectorHere = $41C4

ReadSector = $41CA

WriteSectorHere = $41CE

WriteSector = $41D4

ReadHere = $41DC

Read = $41E2

WriteHere = $41E6

Write = $41EC

Fail = $4426

.endscope


;; Selects the drive with its mode in the controller's registers.
;;
;; In: R1 = `ControllerDataWrite`. R2 = the drive's table. R6 = 0 to read, or $FFFF to write.
;; Uses: R0, R7.
;; Entry: SelectOnly = without the registers
SelectDrive = $442E

.scope SelectDrive

SelectOnly = $4472

.endscope


;; The controller's user outputs for each floppy drive.
FloppySelects = $4494

;; Prepares to read or write: finds the drive's table, and turns the floppy drives' motors on. The caller's equal status
;; is cleared.
;;
;; Out: R1 = `ControllerDataWrite`. R2 = the drive's table. R3 = the number of tries.
;; Uses: R0.
PrepareDrive = $4498

;; Ends with the error of a disk that is protected.
WriteProtected = $4506

;; Gives the controller the address of the buffer in the card's RAM.
;;
;; In: R1 = `ControllerDataWrite`.
;; Uses: R0.
SetBuffer = $4514

;; Waits for the first hard disk after power-up, takes the drive's heads to track 0, and checks whether a disk to write
;; to is protected.
;;
;; Out: carry = set at track 0. R0 = the drive's status, after four shifts.
;; Uses: R0, R5.
;; Entry: CheckWrite = without the move
FindTrack0 = $453C

.scope FindTrack0

CheckWrite = $4596

.endscope


;; Reads the drive's status from the controller.
;;
;; Out: R0 = the status after four shifts. carry = set at track 0.
GetDriveStatus = $45AA

;; Steps a floppy drive to a track. A disk of 40 tracks in a drive of 80 takes two steps for each.
;;
;; In: R2 = the drive's table. R8 = the track, in the high byte.
;; Uses: R0.
;; Entry: ToTrack0 = steps out until the drive says that it is at track 0
SeekTrack = $45B8

.scope SeekTrack

ToTrack0 = $45F0

.endscope


;; Reads or writes the sector that the registers have. The clock of the data separator is by the density.
;;
;; In: R1 = `ControllerDataWrite`. R2 = the drive's table. R6 = 0 to read, or $FFFF to write.
;; Out: equal = set for success.
;; Uses: R0, R7.
;; Entry: Transfer = with the number of sectors already set
TransferSector = $45FA

.scope TransferSector

Transfer = $45FE

.endscope


;; Finds a sector of a floppy disk's file, and takes more units when the file ends before it.
;;
;; In: R5 = the sector. R9 = the file's FDR.
FindInFloppyFile = $462E

;; Finds the sector at the file's position. The registers below are the caller's.
;;
;; In: R3 = the file's `File`. R8 and R9 = its buffers.
;; Out: Unit = its unit. Place = its place in that. R0 = 0 or an error.
;; Entry: Find = finds the sector R4:R5, and takes more units when the file ends before it
NextSector = $46EC

.scope NextSector

Find = $46FC

.endscope


;; Looks for the name in `Name` in a directory's index, which is in the order of the names: a binary search that reads
;; the FDR or the directory record in the middle each time. The registers below are the caller's.
;;
;; In: R10 = the list of units. R11 = how many there are.
;; Out: equal = set when it is there, and `SectorBuffer` has it. When it isn't: R2 = the place for it. R0 = 0 or an
;;   error.
FindName = $4924

;; Frees units: sets their bits in the map to 0. The registers below are the caller's.
;;
;; In: R1 = the first unit. R2 = how many there are after it. R8 = a buffer.
;; Out: R0 = 0 or an error.
;; Entry: Start = begins the routine
FreeUnits = $49A2

.scope FreeUnits

Start = $49C0

.endscope


;; Reads the sector of a hard disk's map that has a unit.
;;
;; In: R4 = the unit. SectorBuffer = the buffer.
;; Out: equal = set for an error.
;; Uses: R0, R7.
ReadMap = $4A18

;; Finds how many sectors of a floppy disk a bit of its map stands for: 1, or 2 with more than 1600 sectors, or 4 with
;; more than 3200.
;;
;; In: R4 = a sector. R2 = a number of them.
;; Out: R4 = the bit. R2 = the number of bits. R9 = the sectors of a bit.
;; Uses: R6.
ScaleUnits = $4A28

;; Finds a bit in a floppy disk's map.
;;
;; In: R4 = the bit's number.
;; Out: R7 = its byte. R8 = the bit, in the high byte.
;; Uses: R0.
FindBit = $4A4A

;; Looks for the file that stands for DSK1: the first hard disk's first sector has its unit, and the file's flags say
;; whether it is active. Its FDR stays in `EmulationFdr`.
FindEmulationFile = $4A62

;; Gets a floppy disk's volume information block, for this bank.
GetVolumeHere = $4AC0

;; Gets the drive's volume information block, unless `Volume` has it. One of another drive that has changed is written
;; first.
;;
;; Out: equal = set for an error.
;; Entry: ForOthers = begins the routine for the other banks
GetVolume = $4AC4

.scope GetVolume

ForOthers = $4ACA

.endscope


;; Writes the block in `Volume` when it has changed and no file of its drive is open, and forgets it.
KeepVolume = $4B12

;; Makes `Volume` the buffer of the sectors.
;;
;; Out: R6 = the old `DmaOffset`.
;; Uses: R5.
UseVolumeBuffer = $4B7C

;; Takes units that are free, from a given one on: the first that is free, and those that follow it. On a hard disk it
;; can find one before that, in the same group of 16. The registers below are the caller's.
;;
;; In: R0 = the first unit to look at. R5 = how many.
;; Out: R1 = the first one. R5 = how many there are. R0 = 0 or an error.
TakeUnits = $4B90

;; Takes units, for this bank.
TakeUnitsHere = $4BD8

;; Begins <TakeUnits>.
;;
;; Entry: FromStart = looks from the start of the disk
;; Entry: ForOthers = begins the routine for the other banks
TakeUnitsStart = $4BDC

.scope TakeUnitsStart

FromStart = $4BE4

ForOthers = $4BE6

.endscope


;; An operation of the device `TIME`. A record is six texts of two digits: the seconds, minutes, hour, day, month and
;; year. The registers below are the caller's.
;;
;; In: R6 = the operation and the flags.
;; Out: R0 = 0 or an error.
;; Entry: Start = begins the routine
;; Entry: Success = ends without an error
UseClock = $4CA8

.scope UseClock

Success = $4CBA

Start = $4CC0

.endscope


;; Reads the clock into `Now` and `Today`, in the form that FDRs have.
GetTime = $4D56

;; How far to shift the minutes, the hour, the month and the year. A 0 goes to the next word. The last byte isn't used.
TimeShifts = $4D90

;; Reads a number of two digits.
;;
;; In: R1 = the digits.
;; Out: R3 = the number.
;; Uses: R2.
TakeDigits = $4D96

;; Reads the clock's twelve digits into `Name`.
;;
;; Out: R1 = `Name`. equal = set for success.
;; Uses: R2, R3, R4, R7, R8.
ReadClock = $4DA6

;; Shows the date and the time, takes changes from the keyboard, and sets the clock: for `CALL DT`.
AskTime = $4DF2

;; Where each digit is on the screen, and in `Name`.
DigitPlaces = $4ECE

DigitPlacesEnd = $4EFA

;; The date and the time for <PutNumbers>.
DateList = $4EFE

;; The seconds, minutes, hour, day, month and year of January 1, 1989.
FirstTime = $4F10

;; Shows three numbers of two digits. The registers below are the caller's.
;;
;; In: R0 = a list with a word that has the character between them, the numbers' addresses, and 0.
;; Out: R0 = after the list.
PutNumbers = $4F1C

;; Shows a digit.
;;
;; In: R2 = where it is.
;; Uses: R3.
PutDigit = $4F3E

;; Sets the address in VDP RAM to read from, or, with $4000 in the word, to write to.
;;
;; In: R1 = the address, and in the first entry the word after the call = what to add.
;; Uses: R1.
;; Entry: AtR1 = with the address in R1 alone
PointVdpFrom2 = $4F4A

.scope PointVdpFrom2

AtR1 = $4F4C

.endscope


;; Sets the clock from the twelve digits in `Name`.
;;
;; Uses: R3, R4, R5, R8.
SetClock = $4F5A

;; Moves the screen up a row: `ScrollScreen`.
ScrollFrom2 = $4FAC

;; Not used.
Unused2 = $4FBC

;; The bank's own number.
OwnBank2 = $4FBE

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

