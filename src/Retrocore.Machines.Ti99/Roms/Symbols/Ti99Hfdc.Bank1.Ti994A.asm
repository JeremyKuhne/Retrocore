; rom: $4000-$4FFF sha256=cc367d8d88d7edbaaa6f00b18f6aea25d89364eca9f9a5f10fc6c3d321570555
; data: $4000-$40A9
; data: $4170-$41FD
; data: $432C-$432D
; data: $43CC-$43F3
; data: $4408-$440B
; data: $447A-$447D
; data: $44FC-$44FD
; data: $4892-$4893
; data: $48C2-$48D1
; data: $4B0A-$4B0B
; data: $4E20-$4E5B
; data: $4E7C-$4E7F
; data: $4E84-$4E87
; data: $4E8E-$4E91
; data: $4E98-$4E9B
; data: $4EA2-$4EA5
; data: $4EAC-$4EAF
; data: $4EE6-$4EE9
; data: $4EF0-$4EF3
; data: $4EFA-$4EFD
; data: $4F04-$4F07
; data: $4F14-$4F17
; data: $4F1E-$4F21
; data: $4F28-$4F2B
; data: $4F32-$4F35
; data: $4F3C-$4F3F
; data: $4FA6-$4FFF
; equate: Clock
; equate: ClockControl
; equate: ClockSeconds
; equate: ControllerCommand
; equate: ControllerData
; equate: ControllerDataWrite
; equate: InterruptStatus
; equate: UtilityNamesEnd
;; The names of the Myarc HFDC's ROM, bank 1, $4000-$4FFF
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

;; The header by which the console finds what is in the ROM: the mark $AA, the version, and the lists. An item of a list
;; has the next one's address, its routine's, and its name after the name's length.
Header = $4000

;; The end of the low memory and of the table of the names.
UtilityNamesEnd = $4000

FloppySectorItem = $4010

FormatFloppyItem = $4016

ProtectFloppyFileItem = $401C

RenameFloppyFileItem = $4022

ReadFloppyFileItem = $4028

WriteFloppyFileItem = $402E

SetFilesItem = $4034

HardSectorItem = $403A

ProtectFileItem = $4040

RenameFileItem = $4046

ReadFileItem = $404C

WriteFileItem = $4052

SetPathItem = $4058

CreateDirectoryItem = $405E

DeleteDirectoryItem = $4064

RenameDirectoryItem = $406A

CallDirItem = $4070

CallIlrItem = $4078

CallLlrItem = $4080

CallLrItem = $4088

CallFilesItem = $4090

CallMdmItem = $409A

CallDtItem = $40A2

;; `CALL DIR`, the first item of the list, which the others of BASIC follow at the end of this bank.
CallDirectory = $40AA

;; The subprograms for floppy disks: each has its number in the high byte of R6, and goes on at
;; <FloppySubprograms::Common>.
;;
;; In: Drive = the drive, 1 to 4, or 5 to 8 where another card has the first four.
;; Entry: Format = subprogram $11
;; Entry: Protect = subprogram $12
;; Entry: Rename = subprogram $13
;; Entry: Read = subprogram $14
;; Entry: Write = subprogram $15
;; Entry: Common = checks the drive, and goes to the fourth bank
FloppySubprograms = $40B4

.scope FloppySubprograms

Format = $40BA

Protect = $40C0

Rename = $40C6

Read = $40CC

Write = $40D2

Common = $40D6

.endscope


;; The subprograms for hard disks: each has its number in the high byte of R6, and goes on at
;; <HardSubprograms::Common>.
;;
;; In: Drive = the drive, 1 to 3.
;; Out: Result = 7 in its first byte for another one.
;; Entry: Protect = subprogram $22
;; Entry: Rename = subprogram $23
;; Entry: Read = subprogram $24
;; Entry: Write = subprogram $25
;; Entry: SetPath = subprogram $27
;; Entry: Create = subprogram $28
;; Entry: Delete = subprogram $29
;; Entry: RenameDirectory = subprogram $2A
;; Entry: Common = checks the drive, and goes to the fourth bank
;; Entry: Go = goes to the fourth bank with the subprogram in R6
;; Entry: Leave = goes back to the console, which looks on
HardSubprograms = $4114

.scope HardSubprograms

Protect = $411A

Rename = $4120

Read = $4126

Write = $412C

SetPath = $4132

Create = $4138

Delete = $413E

RenameDirectory = $4144

Common = $4148

Go = $415C

Leave = $416E

.endscope


PowerUpItem = $4170

Wds1Item = $4176

Wds2Item = $4180

Wds3Item = $418A

WdsItem = $4194

TimeItem = $419C

Dsk1Item = $41A6

DskItem = $41B0

Dsk2Item = $41B8

Dsk3Item = $41C2

Dsk4Item = $41CC

Dsk5Item = $41D6

Dsk6Item = $41E0

Dsk7Item = $41EA

Dsk8Item = $41F4

;; The devices DSK2 to DSK8. The card at the usual address has DSK2 to DSK4, and one at another address DSK5 to DSK8.
;;
;; Entry: Dsk3 = device DSK3
;; Entry: Dsk4 = device DSK4
;; Entry: AfterDsk1 = goes on for DSK1 on the card at the usual address
;; Entry: Dsk5 = device DSK5
;; Entry: Dsk6 = device DSK6
;; Entry: Dsk7 = device DSK7
;; Entry: Dsk8 = device DSK8
FloppyDevices = $41FE

.scope FloppyDevices

Dsk3 = $4204

Dsk4 = $420A

AfterDsk1 = $4218

Dsk5 = $422A

Dsk6 = $424C

Dsk7 = $4252

Dsk8 = $4258

.endscope


;; The device `DSK`, with the volume's name after the period: first a directory `DSK` on the first hard disk, and then
;; the floppy drives.
AnyFloppy = $4268

;; The device DSK1: a file of a hard disk that stands for the floppy disk, a directory DSK1 on the first hard disk, or
;; the drive.
;;
;; Entry: TryDirectory = looks for the name on the first hard disk, with the device as a directory
Dsk1 = $428E

.scope Dsk1

TryDirectory = $42B0

.endscope


;; The devices `WDS`, WDS1 to WDS3 and `TIME`.
;;
;; Entry: Wds1 = device WDS1
;; Entry: Wds2 = device WDS2
;; Entry: Time = device `TIME`
;; Entry: Wds3 = device WDS3
;; Entry: Hard = a hard disk's file, with the drive in R6
;; Entry: Start = begins the request, with the drive in R6
HardDevices = $42BA

.scope HardDevices

Wds1 = $42C0

Wds2 = $42C6

Time = $42CC

Wds3 = $42D2

Hard = $42D6

Start = $42E8

.endscope


;; Takes the caller's PAB, the peripheral access block of the request, and goes to the operation's routine.
;;
;; The PAB is in VDP RAM, or in the CPU's when the first byte of `NameLength` has its first bit set. In `Pab` it has the
;; form of those in the CPU's memory. The operation's bit `CPU_DATA` says that the data is in the CPU's memory.
;;
;; In: DriveNumber = the drive, or `ANY_DRIVE` in its first byte for the name of a volume.
Request = $42F4

;; The routine of each operation of a PAB.
Operations = $43CC

;; Where the first ten bytes of a PAB in VDP RAM go in `Pab`.
PabPlaces = $43E0

;; Notes which sector the file's buffer has.
;;
;; In: R3 = the file's `File`. Unit = its unit. Place = its place in that.
SetPlace = $43F4

;; Once after power-up, on the card at the usual address: looks whether a file of the first hard disk stands for DSK1.
FindEmulation = $4408

;; Sets the address in VDP RAM to read from, or, with $4000 in the offset, to write to.
;;
;; In: R1 = the address, and in the first entry the word after the call = what to add.
;; Uses: R1.
;; Entry: AtR1 = with the address in R1 alone
SetVdpRead = $4426

.scope SetVdpRead

AtR1 = $4428

.endscope


;; Writes the file's FDR, its file descriptor record.
;;
;; In: R3 = the file's `File`. R9 = the FDR.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
WriteFdr = $4432

;; Reads an FDR of the file, and then the one before it, up to the file's first.
;;
;; In: R0 = the FDR's unit. R3 = the file's `File`. R9 = the buffer.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
;; Entry: First = goes to the first from the one in the buffer
ReadFdr = $444C

.scope ReadFdr

First = $4466

.endscope


;; Saves the part of the scratchpad that the card uses, and puts the start of the controller's commands there.
;;
;; Entry: Save = with the bank to return to already noted
SaveScratchpad = $447A

.scope SaveScratchpad

Save = $4484

.endscope


;; Puts the scratchpad back, with the workspace of GPL but for its last registers, which it takes at the end.
;;
;; Uses: R8, R9, R10.
RestoreScratchpad = $44BC

;; Gives the controller a command and waits until it ends. This runs in the scratchpad, at `StartCommand`: while the
;; controller takes or gives data, the card's RAM isn't there for the processor.
;;
;; In: R0 = the command. In the entry two bytes on, output 3 stays as it is.
;; Out: R0 = the end of the command, and equal = set for success.
CommandCode = $44E4

;; The mark of an FDR on a hard disk.
CommandCodeEnd = $44FC

;; The operations load and save: the file must not be open.
;;
;; Entry: Search = finds the file by its path, and goes on with the operation
LoadOrSave = $44FE

.scope LoadOrSave

Search = $4504

.endscope


;; The operation open. A name of DSK1 or a volume that ends in a period is a floppy disk's directory. Appending needs
;; records of variable length.
Open = $456C

.scope Open

BadAttribute = $4594

.endscope


;; Looks for the file in the directory that the path has led to.
;;
;; Entry: CheckFloppy = starts again with the floppy drives, for a DSK1 or a volume's name
;; Entry: NoSuchFile = ends for a file that isn't there
;; Entry: NotHere = ends so that the console looks for the device on the next card
FindFile = $45F0

.scope FindFile

NotHere = $463C

CheckFloppy = $465A

NoSuchFile = $46B2

.endscope


;; Creates the file: takes a unit for its FDR, puts that in the directory's index, which is in the order of the names,
;; and counts it in the directory's record.
;;
;; In: R2 = the place in the index. R3 = the file's `File`. R8 = the index. R9 = the buffer for the FDR.
CreateFile = $46D6

;; Fills the file's block and its FDR.
;;
;; In: R1 = the FDR's unit. R3 = the file's `File`. R8 and R9 = the buffers.
NewFdr = $4732

;; The operation save: writes a program from memory to a file, a sector at a time.
;;
;; In: R3 = the file's `File`. R9 = its FDR.
;; Entry: WriteFdrOnly = for a program without a byte
Save = $47AC

.scope Save

WriteFdrOnly = $4846

.endscope


;; Ends a request: gives the PAB back with the error, and goes back to the console.
;;
;; Entry: Fail = keeps the file open, with the error in R0
;; Entry: Success = without another error
;; Entry: Leave = without a PAB
;; Entry: Free = frees the file's block, with the error in R0
Finish = $484A

.scope Finish

Free = $484C

Fail = $484E

Success = $4852

Leave = $48B4

.endscope


;; Where the second to ninth bytes of a PAB in VDP RAM come from.
PabResults = $48C2

;; Takes a part of the path, and goes to that volume or directory.
;;
;; In: R2 = the place in `Name`. R4 = how many characters of the path are left. R5 = where they are.
NextPart = $48D2

;; Ends the path at a directory, when R4 is 0: sets the current one, or opens it to read it as a file. Else goes on with
;; the next part.
WithoutName = $49E0

;; Goes on with a file that is there, with the operation.
;;
;; In: R3 = the file's `File`. R9 = its FDR.
FileFound = $4A60

;; The operation load: reads a program into memory.
;;
;; In: R3 = the file's `File`. R9 = its FDR.
Load = $4ACC

;; Opens a new or an emptied file to write to it.
;;
;; In: R3 = the file's `File`. R9 = its FDR.
;; Entry: SetRecords = goes on with the length of the records
OpenOutput = $4B54

.scope OpenOutput

SetRecords = $4B6C

.endscope


;; Opens a file that is there, if its type is the one that the program asks for.
;;
;; In: R3 = the file's `File`. R9 = its FDR.
OpenFile = $4BB0

;; The operation delete.
;;
;; Entry: Closed = deletes the file from its first FDR on, with no check
;; Entry: Units = the same, with that FDR in the buffer
;; Entry: ToProtected = ends with the error of a protected file
Delete = $4C90

.scope Delete

ToProtected = $4CA2

Closed = $4CA6

Units = $4CAC

.endscope


;; Takes the file out of the directory's index, and off its count.
;;
;; In: R3 = the file's `File`. R8 = a buffer. OldUnit = the FDR's unit.
RemoveFile = $4D98

;; Makes the flags of an FDR from those of a PAB.
;;
;; In: R6 = the operation and the flags.
;; Out: R5 = the flags, in the high byte.
GetType = $4DF0

;; Goes on with the floppy drives.
;;
;; In: R3 = the file's `File`.
UseFloppies = $4E08

;; The place of <BankCode> in the ROM.
BankCodeInRom = $4E20

;; Puts <BankCode> in the card's RAM, and goes on in the fourth bank.
SetUp = $4E58

;; At power-up.
;;
;; Entry: Leave = goes back to the caller
PowerUp = $4E76

.scope PowerUp

Leave = $4E7A

.endscope


;; Reads a sector, given by its unit: `UnitAccess::Read`.
ReadUnitFrom0 = $4E7C

;; Writes a sector, given by its unit.
WriteUnitFrom0 = $4E84

;; Reads a sector, given by its number.
ReadSectorFrom0 = $4E8E

;; Writes a sector, given by its number. Not used.
WriteSectorFrom0 = $4E98

;; Reads the clock.
GetTimeFrom0 = $4EA2

;; An operation of the device `TIME`.
;;
;; Out: R0 = 0, or an error.
UseClockFrom0 = $4EAC

;; Looks for a name in a directory's index.
FindNameFrom0 = $4EE6

;; Takes units that are free.
TakeUnitsFrom0 = $4EF0

;; Frees units.
FreeUnitsFrom0 = $4EFA

;; Finds the block of an open file.
;;
;; Entry: FromSetUp = goes to the fourth bank with the routine in R0
FindBlockFrom0 = $4F04

.scope FindBlockFrom0

FromSetUp = $4F0C

.endscope


;; Finds the sector at the file's position. Not used.
NextFileSectorFrom0 = $4F14

;; Finds a sector of the file.
FindFileSectorFrom0 = $4F1E

;; Gets the volume information block of a floppy disk.
GetVolumeFrom0 = $4F28

;; Writes that block, when it changed.
KeepVolumeFrom0 = $4F32

;; Looks for the file that stands for DSK1.
;;
;; Entry: Go = goes to the third bank with the routine in R0
FindEmulationFrom0 = $4F3C

.scope FindEmulationFrom0

Go = $4F44

.endscope


;; Operations that are in the second bank.
;;
;; Entry: Write = the operation write
;; Entry: Close = the operation close
;; Entry: Restore = the operation restore
;; Entry: Go = goes to the second bank with the routine in R0
;; Entry: Status = the operation status, for which the file doesn't have to be open
ToSecondBank = $4F46

.scope ToSecondBank

Write = $4F4A

Close = $4F50

Restore = $4F56

Go = $4F5A

Status = $4F5C

.endscope


;; `CALL FILES`, for the card at the usual address alone.
;;
;; Entry: First = goes to the fourth bank with the routine in R0
;; Entry: Go = the same, after saving the scratchpad
;; Entry: InBank3 = the same, after both
CallFiles = $4F6A

.scope CallFiles

First = $4F6E

Go = $4F74

InBank3 = $4F7C

.endscope


;; Subprogram $16 sets the number of files that can be open.
SetFiles = $4F7E

;; The other `CALL` statements: ILR puts the utilities in the memory expansion, LLR runs a program, LR loads one, MDM
;; starts the disk manager, and DT asks for the date and time.
;;
;; Entry: Llr = `CALL LLR`
;; Entry: Lr = `CALL LR`
;; Entry: Mdm = `CALL MDM`
;; Entry: Dt = `CALL DT`
CallIlr = $4F84

.scope CallIlr

Llr = $4F8A

Lr = $4F90

Mdm = $4F96

Dt = $4F9C

.endscope


;; Not used.
Unused0 = $4FA6

;; The routines of this bank that the others go to.
Bank0Routines = $4FAC

;; The bank's own number, for the outputs 0 to 4. Each bank has it here, for the return.
OwnBank0 = $4FBE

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

;; Where <CommandCode> runs. The entry two bytes on doesn't change output 3.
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

