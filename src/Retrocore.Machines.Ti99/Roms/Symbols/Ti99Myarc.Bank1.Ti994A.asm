; rom: $4000-$4FFF sha256=4e85f42d471cada2e3dc52db817a9d282cf36cc76da5727abfde0ccd347b734c
; data: $4000-$404D
; data: $40EE-$40EF
; data: $416A-$41D1
; data: $4258-$4259
; data: $425E-$425F
; data: $4270-$4271
; data: $4286-$4295
; data: $42BC-$42BF
; data: $4328-$4329
; data: $4356-$4357
; data: $43F2-$43F3
; data: $4410-$4411
; data: $448C-$448D
; data: $455C-$455D
; data: $45AE-$45AF
; data: $461E-$461F
; data: $4630-$4631
; data: $46CE-$46CF
; data: $4706-$4707
; data: $475A-$475B
; data: $4768-$4769
; data: $4810-$4811
; data: $4828-$4829
; data: $4830-$4831
; data: $486C-$486D
; data: $48B4-$48B5
; data: $4956-$4957
; data: $499E-$499F
; data: $49B2-$49B3
; data: $4AFA-$4AFB
; data: $4B38-$4B39
; data: $4BE0-$4BE1
; data: $4C9C-$4C9D
; data: $4D24-$4D25
; data: $4D40-$4D41
; data: $4D8C-$4D8D
; data: $4DCE-$4DCF
; data: $4E08-$4E09
; data: $4E1A-$4E1B
; data: $4E94-$4E95
; data: $4EEE-$4EEF
; data: $4F0A-$4F0B
; data: $4F46-$4F47
; data: $4F56-$4F57
; data: $4FD4-$4FD5
; data: $4FFC-$4FFF
; equate: MakeNumberInRom
; equate: UtilityNamesEnd
;; The names of the Myarc DDCC-1's ROM, bank 1, $4000-$4FFF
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

;; For <Device>, the drive of a DSK without a number.
ANY_DRIVE = 255

NEW_LINE = 255

;; The bit of a VDP address that is to write.
VDP_WRITE = 16384

;; What <FindFreeFile::FindFile> has in R2 for a file that isn't open: the end of the card's RAM.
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

;; The header by which the console finds what is in the ROM: the mark $AA, the version, and the lists. An item of a list
;; has the next one's address, its routine's, and its name after the name's length.
Header = $4000

;; The end of the low memory and of the table of the names.
UtilityNamesEnd = $4000

PowerUpItem = $4010

Dsk1Item = $4016

Dsk2Item = $4020

Dsk3Item = $402A

Dsk4Item = $4034

DskItem = $403E

;; The bit of a file with records of variable length, where <GetStatus> has turned it to.
AtEndBit = $4046

;; The start of the card's memory in VDP RAM, from its second byte: the mark, the top of the memory, the card's CRU
;; address and the number of files. The first byte is the number that stands for `CALL DIR`.
PowerUpHeader = $4048

;; At power-up: clears the card's RAM, takes the files' buffers from the top of VDP RAM, and sets three files.
PowerUp = $404E

;; CALL FILES sets the number of files that can be open.
Files = $4076

;; Subprogram $16 sets the number of files that can be open.
;;
;; In: DRIVE = the number, 1 to 9.
;; Out: RESULT = 0, or $FF for a number that isn't possible.
;; Entry: Skip = calls a routine of the second bank with the offset in R5, and returns past the word after the call
BuffersSubprogram = $407C

.scope BuffersSubprogram

Skip = $4080

.endscope


;; Calls a routine of the second bank. The switch of the bank is also the density's, so it has to run in the registers.
;;
;; In: R5 = the routine, an offset in `BankRoutines`.
;; Out: R4 = the workspace's address.
;; Uses: R6, R7, R8, R9
;; Entry: Go = in another workspace
CallBank = $4082

.scope CallBank

Go = $4084

.endscope


;; Finds a block for another file. It looks for a file without a name, on no drive, which none is.
;;
;; Out: R3 = the block, or 0; FileBuffer = its buffer.
;; Entry: FindFile = finds the file that the PAB names: R2 = its block, or <NOT_OPEN> when it is not open
FindFreeFile = $409A

.scope FindFreeFile

FindFile = $40A4

.endscope


;; CALL LLR runs a program that the loader has put in the memory expansion by its name, as Editor/Assembler's CALL LINK
;; does.
LinkByName = $40AA

;; CALL LR loads an object file in the memory expansion, as Editor/Assembler's CALL LOAD does.
LoadByName = $40B0

;; CALL ILR puts the loader and Editor/Assembler's utilities in the memory expansion.
LoadUtilities = $40B6

;; Subprogram $11 formats a disk.
;;
;; In: DRIVE = the drive; READING = the tracks of a side; BUFFER = 3,548 bytes in VDP RAM for single density or
;;   6,200 for double; RESULT = 1 for single density or 2 for double, and the byte after it = the sides.
;; Out: RESULT = 0, or the error; $834A = the disk's sectors.
FormatSubprogram = $40BC

;; CALL DIR shows a disk's catalog on TI BASIC's screen.
Directory = $40CA

;; A device's operation, as its PAB says.
;;
;; In: NAME_END = the address after the device's name in the PAB; NAME_LENGTH = the name's length.
;; Entry: Drive1, Drive2, Drive3, Drive4 = the devices DSK1 to DSK4
Device = $40F8

.scope Device

Drive1 = $40FE

Drive2 = $4104

Drive3 = $410A

Drive4 = $4110

.endscope


;; The routines of the operations, from OPEN to STATUS.
Operations = $416A

;; The subprograms. Those for GPL programs have a name of one byte that no one can type. The others are for TI BASIC.
SubprogramItems = $417E

SubprogramItem11 = $4184

SubprogramItem12 = $418A

SubprogramItem13 = $4190

SubprogramItem14 = $4196

SubprogramItem15 = $419C

SubprogramItem16 = $41A2

FilesItem = $41A8

DirectoryItem = $41B2

LoadItem = $41BA

UtilitiesItem = $41C2

LinkItem = $41CA

;; Gets the operands of a subprogram for GPL.
;;
;; Out: Operation = the subprogram's number; Pab + 2 = RESULT's word; Pab + 6 = the address of the additional
;;   information's second word, after the buffer's address (RESULT's first byte has the low byte of the
;;   information's); and as <GetDrive>.
;; Uses: R10
GetOperands = $41D2

;; Gets the drive of a subprogram for GPL.
;;
;; In: DRIVE = the drive, 1 to 4, and in the high half another number, which it ignores.
;; Out: FileDrive = the drive. One that isn't possible ends the subprogram with the error `BAD_REQUEST`.
;; Uses: R4, R5
;; Entry: BadRequest = ends the subprogram with that error
GetDrive = $41FA

.scope GetDrive

BadRequest = $4218

.endscope


;; Reads a file's name.
;;
;; In: R1 = its address in VDP RAM.
;; Out: FileName = the name.
;; Uses: R10, R11
ReadName = $4222

;; Subprogram $10 reads or writes a sector.
;;
;; In: DRIVE = the drive; READING = 0 to write; BUFFER = 256 bytes in VDP RAM; RESULT = the sector.
;; Out: RESULT = 0, or the error; $834A = the sector.
SectorSubprogram = $4238

;; Subprograms $12 to $15: change a file's protection, rename a file, and read and write a file's sectors.
;;
;; In: DRIVE = the drive; READING = for $12 0 to end the protection, and for $14 and $15 the number of sectors, or 0 for
;;   the file's information; BUFFER = the name in VDP RAM, for $13 the new one; RESULT = for $13 the old name, and for
;;   $14 and $15 the low byte of the address of the additional information in the scratchpad.
;; Out: RESULT = 0, or the error; READING = the number of sectors.
NameSubprograms = $4264

;; Reads a sector to <FileBuffer>, for `blwp`. The word after the call is where to go for an error.
;;
;; In: DiskWsR3 = the sector.
ReadBuffer = $4286

;; Reads a sector to a block in the card's RAM, for `blwp`. The word after the call is where to go for an error.
;;
;; In: DiskWsR1 = the block; DiskWsR3 = the sector.
ReadBlock = $428A

;; Writes <FileBuffer> to a sector, for `blwp`. The word after the call is where to go for an error.
;;
;; In: DiskWsR3 = the sector.
WriteBuffer = $428E

;; Writes a block in the card's RAM to a sector, for `blwp`. The word after the call is where to go for an error.
;;
;; In: DiskWsR1 = the block; DiskWsR3 = the sector.
WriteBlock = $4292

;; Reads or writes a sector, in the workspace <DiskWs>.
;; Entry: Write, ReadToRam, WriteFromRam = for <WriteBuffer>, <ReadBlock> and <WriteBlock>
AccessDisk = $4296

.scope AccessDisk

Write = $42A4

ReadToRam = $42AC

WriteFromRam = $42B8

.endscope


;; Reads or writes the sector of subprogram $10, for `blwp`. The word after the call is where to go for an error.
AccessSector = $42BC

AccessSubprogramSector = $42C0

;; Finds a file in the index of the names, by halves.
;;
;; In: R8 = the index in VDP RAM; R3 = a block for descriptor records; FileName = the name.
;; Out: equal = found; DiskWsR3 = the descriptor's sector; R1 = the place in the index, or where it would be.
;; Uses: R5, R6, R7, R8, R9, R10
FindName = $42EA

;; Takes a free sector: the first from one on, or from the disk's start.
;;
;; In: R0 = the sector to look at first. The word after the call is where to go when the disk is full.
;; Out: R0 = the sector; without one R10 = <OUT_OF_SPACE>.
;; Uses: R5, R6, R7, R8, R9, R10
AllocateSector = $4350

;; Gets the volume information of the drive in <FileDrive>, and writes that of another drive back when it has changed.
;;
;; The word after the call is where to go for an error.
;; Uses: R5
;; Entry: Failed = goes there, with no volume information
GetVolume = $43C6

.scope GetVolume

Failed = $4416

.endscope


;; Sets the VDP to an address, plus the word after the call.
;; Entry: SetVdpAddress = only the address
;;
;; In: R1 = the address.
;; Out: R1 = the sum.
SetVdpWrite = $441E

.scope SetVdpWrite

SetVdpAddress = $4420

.endscope


;; Finds a sector of a file, and gives the file sectors up to it when it has fewer.
;;
;; In: R3 = the file's block; R5 = the sector's number in the file, from 1. The word after the call is where to go when
;;   the disk is full.
;; Out: R1 = the sector on the disk; when the disk is full R10 = <OUT_OF_SPACE>.
;; Uses: R0, R2, R5, R6, R7, R8, R9, R10
ExtendFile = $442E

;; Gets a cluster of a file.
;;
;; In: R9 = its three bytes; R4 = the workspace.
;; Out: R1 = its first sector, or 0 at the end; R2 = the number of its last sector in the file; R9 = the next one.
GetCluster = $44EA

;; OPEN, for the drive in <FileDrive>, or for DSK the disk with the name that follows.
;; Entry: OpenProgram = for LOAD and SAVE
;; Entry: OpenNew = when the file is not open
;; Entry: BadAttribute = ends with that error
Open = $44FE

.scope Open

OpenProgram = $450E

OpenNew = $4518

BadAttribute = $452E

.endscope


;; Reads the index of the names to <FileBuffer>. Record 0 is next.
ReadIndex = $4614

;; Finds the file with the name in <FileName> on the disk, and goes on with the operation.
;; Entry: SearchIndex = with the index in <FileBuffer>
FindOnDisk = $4626

.scope FindOnDisk

SearchIndex = $4632

.endscope


;; Makes a file: its place in the index, its descriptor record, and the sectors that SAVE, OPEN and subprogram $15 need.
;;
;; In: IndexPlace = the place in the index; R3 = the block.
;; Entry: MakeRecord = with the descriptor record's sector in R0
CreateFile = $46AC

.scope CreateFile

MakeRecord = $4708

.endscope


;; Starts to go through a file's sectors and a buffer.
;;
;; In: R3 = the file's block; Pab + 2 = the buffer.
;; Out: DiskWsR3 = R1 = the first sector; FileBuffer = R6 = the buffer; R8 = 0; R2 = the last of the cluster.
;; Uses: R9, R10
StartSectors = $477A

;; Goes to the next sector of the file, and the next 256 bytes of the buffer.
;;
;; In: R1 = the sector; R2 = the number of the cluster's last sector; R6 = the buffer; R8 = the sector's number.
;; Out: DiskWsR3 = R1 = the sector; FileBuffer = R6 = the buffer; R8 = its number in the file.
;; Uses: R9, R10
NextSector = $478A

;; Reads a file's sectors, for subprograms $14 and $15 and LOAD.
;;
;; In: R5 = the number of sectors, in the high half. For LOAD the fourth word of <Pab> has the most bytes to
;;   read instead.
;; Entry: Load = LOAD
ReadSectors = $47A6

.scope ReadSectors

Load = $47D6

.endscope


;; DELETE.
;; Entry: DeleteContents = deletes the file in the block. What isn't DELETE makes it again.
;; Entry: MoveInIndex = writes the index without the file, or for RENAME with its new place
Delete = $484C

.scope Delete

DeleteContents = $486E

MoveInIndex = $48BE

.endscope


;; Gives a sector back.
;;
;; In: R1 = the sector.
;; Out: VolumeChanged = $01, as the volume information has changed.
;; Uses: R0, R1, R8, R10
FreeSector = $48FE

;; Gives a file's flags for the PAB's.
;;
;; In: R2 = <Operation>; R8 = 256, the bytes in a sector; R9 = the record's length.
;; Out: R5 = the flags; R8 = 255 for records of variable length; R9 = the length, with its byte for those records.
GetFlags = $491E

;; Makes the file that OPEN or subprogram $15 creates.
;; Entry: Finish = writes the descriptor record
;;
;; In: R2 = <Operation>; R3 = the block; R6 = the place of the flags in it.
MakeOpened = $493A

.scope MakeOpened

Finish = $49A4

.endscope


;; Goes on with the operation on a file that is on the disk.
;; Entry: Open = goes on when the file is not for a subprogram, or subprogram $15 creates it again
Found = $49B6

.scope Found

Open = $4A50

.endscope


;; Copies bytes of the file's sector to the PAB's buffer, by the card's RAM.
;;
;; In: R2 = the place in <FileBuffer>; R5 = the number of bytes.
;; Uses: R0, R1, R2, R5, R7, R8, R10
;; Entry: Copy = from the address in R2 to that in R0, with the return address in R10
;; Entry: Write = writes the bytes from <Work> to R8 first
CopyToBuffer = $4B08

;; In this ROM, `MakeNumber`, which can run at any address.
MakeNumberInRom = $4B10

.scope CopyToBuffer

Copy = $4B12

Write = $4B32

.endscope


;; Copies bytes from the PAB's buffer to the file's sector.
;;
;; In: R2 = the place in <FileBuffer>; R5 = the number of bytes.
;; Uses: R0, R1, R2, R5, R7, R8, R10
CopyFromBuffer = $4B4A

;; Copies a record from the PAB's buffer to the file's sector, with its length before it.
;;
;; In: R2 = the place in <FileBuffer>; R5 = the number of bytes; Work = the length.
;; Uses: R0, R1, R2, R5, R7, R8, R10
CopyRecord = $4B56

;; READ and WRITE.
;; Entry: Catalog = a record of the catalog, a file without a name: R3 = the block
;; Entry: End = for a file's end
;; Entry: ToFinish = ends with the next record's number
;; Entry: Done = ends
ReadWrite = $4B68

.scope ReadWrite

Catalog = $4B96

File = $4BB8

End = $4C74

ToFinish = $4C78

Done = $4C7C

.endscope


;; READ and WRITE of a record of fixed length.
;;
;; In: R2 = <Operation>; R3 = the block; R5 = the file's number of records.
;; Entry: AtEnd = for a READ at the end
ReadWriteFixed = $4CF6

.scope ReadWriteFixed

AtEnd = $4CFE

.endscope


;; Reads a sector of the file to <FileBuffer>.
;;
;; In: R1 = the sector; R3 = the block.
;; Out: File::SECTOR = the sector.
ReadDataSector = $4D84

;; READ and WRITE of a record of variable length. The byte before a record has its length, and $FF is after the last of
;; a sector.
;;
;; In: R2 = <Operation>; R3 = the block; R5 = the file's number of sectors with records.
ReadWriteVariable = $4D94

;; Writes a file's descriptor record and ends.
;; Entry: Finish = writes the volume information when it has changed and no file of the drive is open, puts the results
;; in the PAB, and returns
WriteRecordAndEnd = $4E50

.scope WriteRecordAndEnd

Finish = $4E56

.endscope


;; Returns to the console as a card does that has done the work: two bytes on.
ReturnDone = $4EA8

;; SCRATCH, and operations that there are not: an error.
;; Entry: SetError = puts the error in R10 in the PAB, and ends
Scratch = $4EB0

.scope Scratch

SetError = $4EB4

.endscope


;; The end for an error with a file's data: the file is closed.
;; Entry: WithError = with the error in R10
DataError = $4EBA

.scope DataError

WithError = $4EBE

.endscope


;; Ends an operation after which the file isn't open.
;; Entry: SetResult = puts R10 in the result and the PAB
;; Entry: BadAttribute, Disk, File, Full = with the error for that
;;
;; In: R3 = the block; R10 = the error, or 0.
EndFile = $4EC0

.scope EndFile

SetResult = $4EC2

BadAttribute = $4EC8

Disk = $4ECE

File = $4ED4

Full = $4EDA

.endscope


;; Writes a file's descriptor record.
;;
;; In: R3 = the block.
;; Entry: WriteSector = to the sector in DiskWsR3
WriteRecord = $4EE0

.scope WriteRecord

WriteSector = $4EE6

.endscope


;; Puts the first ten bytes of the PAB back. A subprogram has none.
;;
;; Uses: R1, R2, R7, R10
PutResults = $4EF2

;; Ends a READ or WRITE after the file's end, and closes the file.
;; Entry: Close = CLOSE and RESTORE, with no error in R10
;; Entry: WithError = with the error in R10
EndOfFile = $4F18

.scope EndOfFile

Close = $4F1C

WithError = $4F22

.endscope


;; STATUS.
;; Entry: Append = goes on after the last record: R3 = the block; R5 = the sector with it
GetStatus = $4F86

.scope GetStatus

Append = $4FF2

.endscope


;; Not used.
BankEnd = $4FFC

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

;; The return address of <CallBank>. The volume information's block has no use for these bytes.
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

;; For <ExtendFile>, the places for clusters that are left.
ClusterRoom = $835C

;; For <ExtendFile>, the sector that would continue the last cluster, or 0.
NextInCluster = $835E

;; For <ExtendFile>, the number of sectors that the file is to have.
SectorsWanted = $8362

;; For <ExtendFile>, the cluster's place in the descriptor record.
ClusterPlace = $8364

;; The return address of <ExtendFile>.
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

;; The loop of `ReadToRam`, up to the command's end.
ReadRamBytes = $83D2

;; The loop of `ReadToVdp`, up to the command's end.
ReadVdpBytes = $83D2

;; The item of the card's list that the search is at.
SearchItem = $83D2

.scope ReadRamBytes

Wait = $83D6

.endscope

.scope ReadVdpBytes

Wait = $83D6

.endscope


;; The loop of `WriteFromRam`, for R10 bytes.
WriteRamBytes = $83D6

;; The loop of `WriteFromVdp`, for R10 bytes.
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


;; The end of `WriteFromVdp` for `FormatRoutine`, which copies it there.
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

