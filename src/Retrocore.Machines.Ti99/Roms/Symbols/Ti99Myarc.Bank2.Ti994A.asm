; rom: $4000-$4FFF sha256=f9c650be7d75858e6541a08d49e26f8036dff437d37ba4bfb4050bd76fe87981
; data: $4000-$4017
; data: $4032-$4093
; data: $40B0-$40BB
; data: $41A0-$41C3
; data: $431A-$4323
; data: $442C-$4437
; data: $448C-$44B3
; data: $44EC-$44ED
; data: $4660-$466D
; data: $47D6-$4863
; data: $4980-$4FFF
; equate: MakeNumberInRom
; equate: UtilityNamesEnd
;; The names of the Myarc DDCC-1's ROM, bank 2, $4000-$4FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu TMS9900

DRIVE = -148

READING = -147

RESULT = -144

NAME_LENGTH = -140

NAME_END = -138

;; For `Ti99Utilities.asm`: not CorComp's version.
CORCOMP = 0

OPEN = 0

GET_STATUS = 9

;; $60 more than a character's code is its number on TI BASIC's screen.
SCREEN_OFFSET = 96

SHOW_PROTECTION = 250

SHOW_TYPE = 251

END_OF_TEXT = 252

SHOW_NAME = 253

SHOW_NUMBER = 254

;; For `Device`, the drive of a DSK without a number.
ANY_DRIVE = 255

NEW_LINE = 255

;; The bit of a VDP address that is to write.
VDP_WRITE = 16384

;; What `FindFreeFile::FindFile` has in R2 for a file that isn't open: the end of the card's RAM.
NOT_OPEN = 22528

OUT_OF_SPACE = 32768

;; The changed bit of `File::SECTOR`.
SECTOR_CHANGED = 32768

.scope File

;; The drive, or 0 for a block that isn't in use.
DRIVE = 1

;; The sector in the buffer, with <SECTOR_CHANGED> when the disk doesn't have it yet, or 0.
SECTOR = 4

.endscope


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

;; The routines of this bank, for `CallBank`. They end with <ReturnToFirstBank>, or go on somewhere else.
BankRoutines = $4000

;; The end of the low memory and of the table of the names.
UtilityNamesEnd = $4000

;; Shows a file's line of the catalog on the screen.
;;
;; In: R0 = the type, negative for a protected file; R3 = the file's block; R10 = its sectors.
CatalogLine = $4018

;; Goes on with <Print> with letters of a text.
;;
;; In: R7 = how many, in the high half; R5 = their address; R9 = `VdpWriteData`.
PrintLetters = $4022

;; The head of the catalog. A line has 28 characters, from the third column on.
HeadText = $4032

;; Shows the head of the catalog.
;;
;; In: R3 = the volume information's block; R2 = the free sectors; R10 = the disk's.
CatalogHead = $4094

;; Shows a text at the place that the VDP is set to. A byte from <SHOW_PROTECTION> on is a command, whose routine goes
;; back here. Another is the number of letters after it.
;;
;; In: R5 = the text; R0, R2, R3 and R10 = what the commands show.
Print = $409A

;; The routines of the commands in a text.
PrintRoutines = $40B0

;; The command <NEW_LINE>: moves the screen's lines up, and clears the last.
PrintLine = $40BC

;; The command <SHOW_NUMBER>: shows R10 with five places, without zeros before it. The next number is R2.
PrintNumber = $4106

;; The command <SHOW_NAME>: shows the name in the block at R3.
;; Entry: Next = shows R7 characters at R6
PrintName = $413E

.scope PrintName

Next = $4148

.endscope


;; The command <SHOW_TYPE>: shows the file's type.
PrintType = $4156

;; The command <SHOW_PROTECTION>: shows a P for a protected file, and is the end of the text.
PrintProtection = $416C

;; The command <END_OF_TEXT>: ends the text. A key stops the catalog until the next one.
EndText = $417C

;; A file's line in the catalog.
LineText = $41A0

;; The types' texts, from type 1 on.
TypeTexts = $41A6

;; Makes a number of TI BASIC from the integer in <Float>, with the loader's routine in this ROM.
MakeFloat = $41C4

;; Gets the number of a CALL FILES and sets the number of files that can be open.
SetFiles = $41CA

;; Ends a CALL statement: TI BASIC sees no token.
EndStatement = $41EC

;; Goes back to the address that `CallBank` has kept.
;; Entry: Go = goes to the address in R11, in the first bank
ReturnToFirstBank = $41F2

.scope ReturnToFirstBank

Go = $41F6

.endscope


;; Subprogram $16 sets the number of files.
SetBuffers = $4200

;; Changes the top of the free VDP RAM for another number of files.
;;
;; In: DRIVE = the number.
;; Out: RESULT = 0, or $FF for a number that isn't possible.
;; Uses: R0, R1, R9
ReserveBuffers = $4206

;; Gets a number of one digit from a CALL statement.
;;
;; In: R1 = its place after `CALL`.
;; Out: R0 = the number, times $100; another operand that is one character gives a larger number, and any other ends the
;;   statement's search for a routine.
;; Uses: R1, R9
GetDigitOperand = $4248

;; Gets the drive of a CALL DIR.
;;
;; In: R10 = where to go in the first bank when there is no drive from 1 to 4.
;; Out: FileDrive = the drive.
GetCatalogDrive = $4264

;; Gets a string in quotes from a CALL statement, and puts the utilities in the low memory when they aren't there.
;;
;; In: R0 = its place after `CALL`.
;; Out: R1 = the address of its length in <Work>; R3 = the length, in the high half. Another operand ends the
;;   statement's search for a routine.
;; Uses: R2, R6, R9
GetNameOperand = $4280

;; CALL ILR puts the loader and the utilities in the low memory.
PutUtilities = $42AA

;; CALL LLR runs a program.
LinkRoutine = $42B0

;; CALL LR loads a file of object code.
;; Entry: Start = goes to the routine in R9 with the card off
LoadRoutine = $42DE

.scope LoadRoutine

Start = $4310

.endscope


;; The file's PAB up to the name's length.
LoaderPabStart = $431A

QuotedString = $4323

;; Reads a word in VDP RAM.
;;
;; In: R1 = its address.
;; Out: R0 = the word.
ReadWord = $4324

;; Sets the VDP to an address, plus the word after the call.
;; Entry: SetBankVdp = only the address
;;
;; In: R1 = the address.
;; Out: R1 = the sum.
SetBankVdpWrite = $433C

.scope SetBankVdpWrite

SetBankVdp = $433E

.endscope


;; Copies the loader and the utilities to the low memory.
;;
;; Uses: R1, R2, R6
CopyUtilities = $434C

;; Finds the file that the PAB names, and a block that is free.
;;
;; Out: R3 = the file's block, or else a free one, or 0; R2 = the file's block or <NOT_OPEN>; FileBuffer = the block's
;;   buffer; FileDrive = the drive of an open file.
;; Uses: R5, R6, R7, R8, R9, R11
;; Entry: Next = goes on with the next block
;; Entry: CheckDrive = with the drive's number in R5
FindFileBlock = $435E

.scope FindFileBlock

Next = $4388

CheckDrive = $43AA

.endscope


;; Finds the drive for the volume's name in a PAB.
;;
;; In: R6 = the name after the period; R9 = the length with the period.
CompareVolume = $43FA

;; The files' buffers in VDP RAM, from the last file's.
BufferAddresses = $442C

;; Waits for the end of the controller's command.
;;
;; Uses: R8, R10
;; Entry: NoDrive = ends for a drive that doesn't answer
;; Entry: End = ends with the error in R10, or 0
WaitForDrive = $4438

.scope WaitForDrive

NoDrive = $444A

End = $4464

.endscope


;; A sector of a track in double density, for <FormatRoutine>: pairs of a byte and how often it is there. A byte 1 alone
;; is the sector's ID, and a 2 the end.
DoubleTrack = $448C

;; A sector of a track in single density.
SingleTrack = $44A2

;; Writes a byte to the VDP a number of times.
;;
;; In: R0 = the byte; R7 = the number.
;; Uses: R7
FillVdp = $44B4

;; Subprogram $11 formats a disk.
FormatRoutine = $44BE

RepeatCode = $4660

;; Reads or writes a sector.
;;
;; In: FileDrive = the drive; R0 = 0 to write; R1 = the address; R3 = the sector; BufferInRam = whether the address is
;;   in the card's RAM.
;; Out: R9 = the error for a PAB, or 0; RESULT = the error, or 0.
AccessRoutine = $466E

;; Runs the program in the scratchpad.
TransferVector = $47D6

;; Writes from VDP RAM. The second command is for a format.
WriteFromVdp = $47DA

;; Reads to VDP RAM.
ReadToVdp = $47F0

;; Writes from the card's RAM.
WriteFromRam = $4802

;; Reads to the card's RAM.
ReadToRam = $4818

PadProgramCode = $4828

;; Selects the drive.
;;
;; In: R2 = the drive from 0; R12 = the card's CRU address.
SelectDrive = $4864

;; Looks at the drive's switch for the time of a step.
;;
;; In: R2 = the drive from 0; R12 = the card's CRU address.
;; Out: equal = 6 ms, or else 20 ms.
;; Uses: R12
TestSwitch = $487E

;; Puts the scratchpad back.
;;
;; Uses: R6, R9
RestorePad = $488A

;; Keeps the disk's format, from the first sector in the card's RAM, or from the density.
;;
;; In: R1 = the sector; R2 = the drive from 0; R4 = the sectors of a track.
;; Out: R4 = the sectors of a track.
;; Uses: R9, R10
;; Entry: ByDensity = from the density
SetFormat = $489C

.scope SetFormat

ByDensity = $48DA

.endscope


;; Keeps the scratchpad, and puts <PadProgram> there.
;;
;; Out: R2 = the drive from 0.
;; Uses: R6, R8, R10
StartDisk = $48F4

;; Puts a program for a transfer at <TransferCode>.
;;
;; In: R8 = the program; R4 = the sectors of a track.
;; Uses: R8, R10
CopyTransfer = $4924

;; Moves the head to track 0, on the first side.
;;
;; Out: R5 = R6 = R7 = 0.
;; Uses: R10
;; Entry: HasCommand = keeps the track in R6's high half
;; Entry: Return = returns
GoToTrack0 = $4936

.scope GoToTrack0

HasCommand = $4956

Return = $495A

.endscope


;; Moves the head to a track.
;;
;; In: R6 = the track, in the high half.
;; Uses: R10
GoToTrack = $4960

LoaderMemory = $4980

;; The loader and the utilities for assembly programs.
Utilities = $4980

;; In this ROM, `MakeNumber`, which can run at any address.
MakeNumberInRom = $4B10

;; The workspace of the routines for sectors: R1 has the buffer's address, R3 the sector, and R9 the error for a PAB.
DiskWs = $5000

DiskWsR1 = $5002

DiskWsR3 = $5006

DiskWsR4 = $5008

DiskWsR5 = $500A

DiskWsR7 = $500E

DiskWsR8 = $5010

DiskWsR9 = $5012

DiskWsR12 = $5018

;; Bytes on their way between two places in VDP RAM, or the scratchpad's while <PadProgram> is there.
Work = $5020

;; The operation, or a subprogram's number.
Operation = $508C

;; The PAB, with what follows `DSK` from +13 on, and the name after `DSKn.` from +15 on.
Pab = $508C

;; For a record of fixed length, its number in the sector.
PartSector = $509A

;; The tries that are left for a sector.
Retries = $50AF

;; The drive, 1 to 4. The high half is 0.
FileDrive = $50B0

;; Not 0 when the volume information has changed, and in the next byte the drive that it is of, or 0.
VolumeChanged = $50B2

VolumeDrive = $50B3

;; The address of the file's sector in VDP RAM.
FileBuffer = $50B4

;; For each drive, the number of sectors, and of those of a track. 0 is not known yet.
DriveSectors = $50B6

;; For each drive, the track.
DriveTracks = $50C6

;; The block of the volume information, a `File` whose record is sector 0.
VolumeBlock = $50C8

;; The return address of `CallBank`. The volume information's block has no use for these bytes.
BankReturn = $50CA

;; Not 0 to read a sector for the disk's format only.
FindingFormat = $50CC

;; Not 0 after a sector was written: it is read again.
Verifying = $50CD

;; Not 0 when the address for a sector is in the card's RAM.
BufferInRam = $50CE

;; The number of files that can be open.
FileLimit = $50CF

;; The volume information: the name, the number of sectors, the sectors of a track.
Volume = $50D0

;; The bits of the sectors in use, from the lowest bit of the first byte on.
VolumeBitmap = $5108

;; The utilities' code.
LoaderCode = $5998

DiskCommand = $5F01

DiskTrack = $5F03

DiskSector = $5F05

DiskData = $5F07

;; The table of the utilities' names.
LoaderNames = $5F32

;; The scratchpad.
Pad = $8300

;; TI BASIC's token.
BasicToken = $8342

;; An integer, or a number of TI BASIC, or a name for a CALL LLR.
Float = $834A

;; The drive, or a number of files.
Drive = $834C

;; Not 0 to read. Other subprograms have other uses for it.
Reading = $834D

;; The buffer's address in VDP RAM, or a name's.
Buffer = $834E

;; The error, or 0. On the way in it is a parameter of a subprogram, a word or a byte.
Result = $8350

;; The name of the file, from the PAB or a subprogram: ten characters. The next two variables are done with by then.
FileName = $8352

;; The length of the device's name.
NameLength = $8354

;; The address after the device's name in the PAB.
NameEnd = $8356

;; For `ExtendFile`, the places for clusters that are left.
ClusterRoom = $835C

;; For `ExtendFile`, the sector that would continue the last cluster, or 0.
NextInCluster = $835E

;; For `ExtendFile`, the number of sectors that the file is to have.
SectorsWanted = $8362

;; For `ExtendFile`, the cluster's place in the descriptor record.
ClusterPlace = $8364

;; The return address of `ExtendFile`.
ExtendReturn = $8366

;; The address in VDP RAM of the file's place in the index.
IndexPlace = $8368

;; The PAB's address in VDP RAM.
PabAddress = $836A

;; The address to go back to from the card.
CallerReturn = $836C

;; The last address of VDP RAM that is free.
VdpTop = $8370

;; The stack of GPL: the low byte of the address of its last word.
GplStack = $8373

;; The status of GPL.
GplStatus = $837C

;; Where <PadProgram> runs.
PadCode = $8394

;; Runs a command of the controller, and the transfer at <TransferCode>. The ROM's bank can go away here for double
;; density.
;; Entry: Finished = waits for the command's end
;; Entry: Done = ends
;;
;; In: DiskWsR5 = the side; R9 = the sectors of a track, with a high byte that isn't 0 for the first side always; R10
;;   and R11 = the bytes and their address.
;; Out: R9 = 0 when the controller hasn't answered.
PadProgram = $8394

.scope PadProgram

SideSet = $83A0

Command = $83A6

.endscope


;; The address of the command that <PadProgram> gives the controller, in its instruction in the scratchpad.
CommandOperand = $83AA

.scope PadProgram continued

Wait = $83AE

Finished = $83C0

WaitForEnd = $83C2

Done = $83CA

.endscope


;; The card that the console's search for a device is at.
SearchCru = $83D0

;; Where the program for a transfer runs, up to the first registers of <GplWs>.
TransferCode = $83D0

;; The loop of <ReadToRam>, up to the command's end.
ReadRamBytes = $83D2

;; The loop of <ReadToVdp>, up to the command's end.
ReadVdpBytes = $83D2

;; The item of the card's list that the search is at.
SearchItem = $83D2

.scope ReadRamBytes

Wait = $83D6

.endscope

.scope ReadVdpBytes

Wait = $83D6

.endscope


;; The loop of <WriteFromRam>, for R10 bytes.
WriteRamBytes = $83D6

;; The loop of <WriteFromVdp>, for R10 bytes.
WriteVdpBytes = $83D6

.scope ReadRamBytes continued

Ready = $83DA

.endscope

.scope ReadVdpBytes continued

Ready = $83DA

.endscope

.scope WriteRamBytes

Ready = $83DA

.endscope

.scope WriteVdpBytes

Ready = $83DA

.endscope


;; The console's workspace, for the GPL interpreter.
GplWs = $83E0

.scope WriteRamBytes continued

Next = $83E0

.endscope


;; The end of <WriteFromVdp> for <FormatRoutine>, which copies it there.
RepeatLast = $83E4

.scope RepeatLast

Again = $83E8

.endscope


;; R9 of <GplWs>: the sectors of a track, and after a transfer 0 for no answer.
TransferLeft = $83F2

GplWsR10 = $83F4

GplWsR11 = $83F6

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

