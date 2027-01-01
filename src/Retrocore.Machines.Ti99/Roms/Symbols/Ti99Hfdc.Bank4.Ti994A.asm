; rom: $4000-$4FFF sha256=9ff5b6483a9ad9a6c03d232a68b363f9befbbc7a2369c3920470fc0e555dc4a0
; data: $4000-$4039
; data: $40E4-$40E5
; data: $42D4-$42D5
; data: $4646-$4647
; data: $4942-$494B
; data: $497C-$49DD
; data: $4A28-$4A35
; data: $4AEE-$4B09
; data: $4B72-$4B73
; data: $4BAA-$4BAB
; data: $4D26-$4D2F
; data: $4D60-$4D63
; data: $4E02-$4E05
; data: $4EE8-$4EEB
; data: $4F40-$4F43
; data: $4F66-$4F69
; data: $4F70-$4F73
; data: $4F78-$4F7B
; data: $4F82-$4F85
; data: $4F8C-$4F8F
; data: $4F96-$4F99
; data: $4FA0-$4FA3
; data: $4FAA-$4FAD
; data: $4FB4-$4FB7
; data: $4FBE-$4FFF
; equate: Clock
; equate: ClockControl
; equate: ClockSeconds
; equate: ControllerCommand
; equate: ControllerData
; equate: ControllerDataWrite
; equate: InterruptStatus
; equate: UtilityNamesEnd
;; The names of the Myarc HFDC's ROM, bank 4, $4000-$4FFF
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
Bank3Routines = $4000

;; The end of the low memory and of the table of the names.
UtilityNamesEnd = $4000

;; Numbers for the code.
Bank3Bytes = $4016

HardName = $4024

DirectoryMark = $4028

FilesHeader = $402B

ManagerName = $4030

;; The names of the devices, and what else the code needs to copy.
FloppyName = $4031

;; At power-up: resets the controller, clears the card's RAM, reads the switches, and takes the files' buffers from the
;; top of VDP RAM.
;;
;; In: R12 = the card's CRU address.
PowerUpHere = $403A

;; Makes a floppy drive's form from its two switches. A switch is 1 when it is off.
;;
;; In: R0 = the switches, from the first bit on. R1 = the drive's place in `FloppySetups`.
;; Out: R0 = after them.
;; Uses: R1, R3, R4.
GetFloppySetup = $410A

;; Begins a subprogram: takes its operands, and saves the scratchpad.
;;
;; In: R6 = the subprogram. R11 = the return address.
;; Out: R1 = `Scratch`.
StartSubprogram = $4136

;; Ends a subprogram with an error.
;;
;; Entry: Leave = with the result in R0, in the high byte
FileError = $41AE

.scope FileError

Leave = $41B2

.endscope


;; Takes a name of up to ten characters.
;;
;; In: R1 = its address.
;; Out: Name = the name, with spaces after it. R2 = its length. R0 = 0, or an error for one with a period.
;; Uses: R10, R11.
GetNameOperand = $41BA

;; Reads the file's next FDR.
;;
;; In: R9 = the FDR.
;; Out: equal = set when there is none.
;; Uses: R0, R7.
ReadNextFdr = $4216

;; Subprograms $10 and $20 read or write a sector, given by its number on the disk.
;;
;; In: SavedDrive = the drive, and not 0 to read. SavedBuffer = the buffer. SavedResult = the number, and after it for a
;;   hard disk the high word.
TransferSectorFor = $423C

;; Subprogram $27 sets a hard disk's current directory.
;;
;; In: Buffer = the path's address: its length and its text, with a period at the end.
;; Entry: Take = goes on for `CALL DIR` with the path's length in R0
;; Entry: Search = looks for the directory
SetCurrentPath = $4302

.scope SetCurrentPath

Take = $4316

Search = $437A

.endscope


;; Runs a subprogram.
;;
;; In: R6 = its number, in the high byte.
;; Entry: Leave = ends with the result in R0
Subprogram = $43EA

.scope Subprogram

Leave = $44E4

.endscope


;; Subprograms $28 to $2A create, delete and rename a directory in the current one.
;;
;; In: R2 = the length of its path. R6 = the subprogram. R7 = four times the drive. R8 = the current directory's record.
DirectorySubprogram = $46E6

;; Goes on with subprogram $25 for a new file: takes over its parameters and its sectors.
;;
;; In: R3 = the file's `File`. R9 = its FDR.
FillFile = $48AC

;; Copies a name of ten characters.
;;
;; Uses: R0, R2.
;; Entry: Keep = from `Name` to the place for the new name
;; Entry: ToR2 = from `Name` to R2
;; Entry: Copy = from R0 to R2
CopyNewName = $4916

.scope CopyNewName

Keep = $491E

ToR2 = $4922

Copy = $4926

.endscope


;; Runs a `CALL` statement other than FILES and DIR.
;;
;; In: R2 = its number, in the high byte. R11 = the return address.
Call = $4932

;; The routines of the statements.
Statements = $4942

;; `CALL DIR` shows the line of a file or directory.
;;
;; In: R7 = the name's address. Name = the type, the length of the records and the size.
ShowFile = $494C

;; What <ShowVolume> shows: texts with their length before them, and commands. A minus sign repeats up to the length.
VolumeText = $497C

;; What <ShowFile> shows.
FileText = $49D5

;; `CALL DIR` shows the lines above the files: the drive, the directory, and how many sectors are used and free.
;;
;; In: Name = the units on the disk. R7 = those that are free. R8 = the volume's or the directory's record.
;; Entry: Start = shows a text, with its place in R5
;; Entry: Next = goes on with it
ShowVolume = $49DE

.scope ShowVolume

Start = $4A10

Next = $4A14

.endscope


;; The commands in a text.
Commands = $4A28

;; The commands in a text of `CALL DIR`. Each goes back to <ShowVolume::Next>.
;;
;; Entry: Number = a number, with its width in the next byte
;; Entry: ShowName = the name at `Name + 8`
;; Entry: NextCharacter = R7 characters from R6 on
;; Entry: Type = the type of a file
;; Entry: Protection = a P for a protected file
;; Entry: EndOfLine = goes on with the next line. A key stops the listing until the next one, and CLEAR ends it
ShowDrive = $4A36

.scope ShowDrive

Number = $4A44

ShowName = $4A52

NextCharacter = $4A5A

Type = $4A6A

Protection = $4A7C

EndOfLine = $4A90

.endscope


;; The types of a file, from 1 on.
TypeNames = $4AEE

;; `CALL FILES` with a number sets how many files can be open.
;;
;; Entry: Leave = goes back to BASIC, where a wrong statement still has its token
;; Entry: Direct = subprogram $16, with the number in `SavedDrive`
CallFilesStatement = $4B0A

.scope CallFilesStatement

Leave = $4B48

Direct = $4B4C

.endscope


;; Changes the number of buffers for files at the top of VDP RAM. They are for the programs that look for them: this
;; card has its own RAM for eleven files.
;;
;; In: R0 = the number, 1 to 9, in the high byte.
;; Out: R1 = 0, or $FFFF for a number that isn't possible. SavedResult = its high byte.
;; Uses: R0, R2, R3, R9, R10.
ChangeFiles = $4B56

;; `CALL DIR` with a path, or with the number of a floppy drive.
CallDirStatement = $4BCE

;; Takes the text in a `CALL` statement's parentheses. The utilities are put in the memory expansion if they aren't
;; there, but that loses R0, so it looks in the wrong place then.
;;
;; In: R0 = how far the text's token is from BASIC's place in the program.
;; Out: R1 = the text. R3 = its length, in the high byte.
;; Uses: R0, R2, R6, R9.
GetText = $4C68

;; `CALL ILR` puts the loader and the utilities in the memory expansion.
;;
;; Entry: EndStatement = goes back to BASIC after the statement
;; Entry: Leave = goes back to BASIC
IlrStatement = $4C92

.scope IlrStatement

EndStatement = $4C9C

Leave = $4CA2

.endscope


;; `CALL LLR` runs a program that is loaded, by its name.
LlrStatement = $4CAA

;; `CALL MDM` runs the disk manager, DSK1.MDM.
;;
;; Entry: Lr = `CALL LR` loads a file of object code
;; Entry: Load = loads the file with the name at R4
;; Entry: Run = goes to the routine in R9
MdmStatement = $4CD6

.scope MdmStatement

Lr = $4CE6

Load = $4CF2

Run = $4D1A

.endscope


;; The start of the PAB, up to the name's length.
LoaderPabStart = $4D26

;; The token before a text in quotes.
QuotedText = $4D2F

;; `CALL DT` asks for the date and the time.
DtStatement = $4D30

;; Reads two bytes of BASIC's program.
;;
;; In: R1 = how far they are from BASIC's place in the program.
;; Out: R0 = the bytes.
;; Uses: R1.
;; Entry: Next = reads the next two
GetTokens = $4D3C

.scope GetTokens

Next = $4D4A

.endscope


;; `PutUtilities` comes here, and this goes back to the caller of <PutTheUtilities>.
AfterUtilities = $4D56

;; Puts the utilities in the memory expansion, and goes on after the call: `PutUtilities`.
PutTheUtilities = $4D58

;; Shows a number, with spaces before it. The registers below are the caller's.
;;
;; In: R0 = the number's high word. R1 = its low word. R7 = twice the number of digits: 10 for five, or 12 for six. A
;;   larger number is asterisks with 12.
PutDecimal = $4D60

;; Sets the address in VDP RAM to read from, or, with $4000 in the word, to write to.
;;
;; In: R1 = the address, and in the first entry the word after the call = what to add.
;; Uses: R1.
;; Entry: AtR1 = with the address in R1 alone
PointVdpFrom3 = $4DD8

.scope PointVdpFrom3

AtR1 = $4DDA

.endscope


;; Writes the file's FDR.
;;
;; In: R3 = the file's `File`. R9 = the FDR.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
StoreFdr = $4DE8

;; Finds the block of the open file with the PAB's name, or a free block. The registers below are the caller's.
;;
;; In: Pab = the name.
;; Out: R0 = 0, or an error when there is no free block. R2 = the block's place in the card's RAM, or `NO_FILE` for a
;;   file that isn't open. R3, R8 and R9 = the `File`, the buffer and the FDR.
;; Entry: NoName = without a name, so that none is found
;; Entry: ForOthers = begins the routine for the other banks
FindFileBlock = $4E02

.scope FindFileBlock

NoName = $4E06

ForOthers = $4E10

.endscope


;; Maps the two pages of the card's RAM that have a file's block.
;;
;; In: R4 = the block's place in the card's RAM.
;; Out: R2 = its address.
;; Uses: R5.
;; Entry: Pages = with the address already made, and the place in R5 too
MapFile = $4EC0

.scope MapFile

Pages = $4ECC

.endscope


;; Moves the screen's rows up, and clears the last one.
;;
;; Entry: Start = begins the routine
ScrollScreen = $4EE8

.scope ScrollScreen

Start = $4EF2

.endscope


;; Saves the scratchpad: `SaveScratchpad`.
SavePadFrom3 = $4F40

;; Goes on in the first bank.
;;
;; Entry: FromVolume = looks for the rest of a path
;; Entry: Create = creates the file
;; Entry: Go = goes to the first bank with the routine in R0
;; Entry: MakeAgain = frees the file's units to write it anew
ToBank0 = $4F4E

.scope ToBank0

FromVolume = $4F54

Create = $4F5A

Go = $4F5E

MakeAgain = $4F60

.endscope


;; Asks for the date and time.
;;
;; Entry: ToGo = goes to the third bank with the routine in R0
AskTimeFrom3 = $4F66

.scope AskTimeFrom3

ToGo = $4F6E

.endscope


;; Reads a sector, given by its unit.
;;
;; Entry: Go = goes to the third bank with the routine in R0
ReadUnitFrom3 = $4F70

.scope ReadUnitFrom3

Go = $4F76

.endscope


;; Writes a sector, given by its unit.
WriteUnitFrom3 = $4F78

;; Reads the clock.
GetTimeFrom3 = $4F82

;; Looks for a name in a directory's index.
FindNameFrom3 = $4F8C

;; Takes units that are free.
TakeUnitsFrom3 = $4F96

;; Frees units.
FreeUnitsFrom3 = $4FA0

;; Finds a sector of the file.
FindFileSectorFrom3 = $4FAA

;; Formats a floppy disk.
FormatFrom3 = $4FB4

;; The bank's own number.
OwnBank3 = $4FBE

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

