; retrocore: style=strict

;; The disk ROM's work area in RAM, $F1C9 to $F37F, below that of the BIOS and BASIC: routines and tables that the start
;; copies from the ROM, the variables of MSX-DOS, and the entries that programs call.
;;
;; Every disk interface's ROM keeps them at the same addresses, but few are documented. Only the first interface that
;; the computer finds has them: it runs MSX-DOS and Disk BASIC for the drives of all.

; Routines and tables in RAM, copied from <RamRoutines>.

;; Shows the text at DE up to a dollar sign, function 9: here, since the text can be under the ROM. See <RamPrintText>.
PrintTextInRam = $F1C9

;; Copies BC bytes from HL to DE with RAM in place of the ROM. See <RamCopy>.
CopyInRam = $F1D9

;; Ends a program with RAM in place of the ROM, through address 0. See <RamEndProgram>.
EndProgramInRam = $F1E2

;; Goes to the routine whose address is at HL, with RAM in place of the ROM. See <RamJumpThrough>.
JumpThroughInRam = $F1E8

;; Jumps to <PutFileName>, through RAM so that a program can take it over.
PutFileNameJump = $F1F4

;; The five devices' names, four characters each, copied from <RamDeviceNames>.
DeviceNames = $F1F7

;; The directory entry of a device that was opened as a file.
DeviceEntry = $F20B

;; The days of the months, with a 0 before January's, copied from <RamMonthDays>.
MonthDays = $F22A

; The console.

;; The column of the console's cursor, as MSX-DOS counts it.
ConsoleColumn = $F237

;; The column where the line being typed starts.
LineColumn = $F238

;; Not 0 while characters typed go between those of the last line.
ConsoleInsertMode = $F239

;; The line's length when control J last started a new line on the screen: part of what shows the authors' names. See
;; <ReadConsoleLine>.
ForgottenLength = $F23A

;; Not 0 while the printer prints what the console shows, after control P.
PrinterEcho = $F23B

; Buffers and files.

;; $FF, or another value that isn't 0, while the directory's sector in memory has changes that the disk lacks.
DirectoryChanged = $F23C

;; Where the disk's data go to and come from, as function $1A sets it.
TransferAddress = $F23D

;; The sector in the <DataBuffer>.
BufferSector = $F23F

;; The drive of the sector in the <DataBuffer>, or $FF for none.
BufferDrive = $F241

;; Not 0 while the <DataBuffer> has changes that the disk lacks.
BufferChanged = $F242

;; The <DriveTable> for the sector in the <DataBuffer>.
BufferParameters = $F243

;; The sector of the directory in the <DirectoryBuffer>, from the directory's start.
DirectorySector = $F245

;; The drive of the sector in the <DirectoryBuffer>, or $FF for none.
DirectoryDrive = $F246

;; The current drive, from 0.
CurrentDrive = $F247

; The date.

;; The day of the month.
Day = $F248

;; The month, from 1.
Month = $F249

;; The year, from 1980.
Year = $F24A

;; The days since January 1, 1980.
DayCount = $F24C

;; The day of the week, 0 for Sunday.
Weekday = $F24E

; Hooks, three bytes each, that are only a return at first. MSX-DOS calls them so that a program can change what it
; does.

;; Called before the message that asks for the other drive's disk, with the drive's letter in A.
HookChangeDisk = $F24F

;; Called by <ReadFatEntry>.
HookReadFat = $F252

;; Called by <FindDevice>.
HookFindDevice = $F255

;; Called by <FindNextEntry>.
HookFindEntry = $F258

;; Called by <ReadDirectoryEntry>.
HookReadEntry = $F25B

;; Called by <NextDirectoryEntry>.
HookNextEntry = $F25E

;; Called by <ParseControlBlock>.
HookParseBlock = $F261

;; Called by <OpenFile>.
HookFillBlock = $F264

;; Called by <StartSearch>.
HookCheckDisk = $F267

;; Called by <FindDriveTable>.
HookFindDrive = $F26A

;; Called by <WriteChangedFats>.
HookWriteFats = $F26D

;; Called by <ReadDiskSectors>.
HookReadSectors = $F270

;; Called by <DiskError>.
HookDiskError = $F273

;; Called by <WriteChangedDirectory>, when the sector has changes.
HookWriteDirectory = $F276

;; Called by <WriteDiskSectors>.
HookWriteSectors = $F279

;; Called by <Multiply>.
HookMultiply = $F27C

;; Called by <Divide>.
HookDivide = $F27F

;; Called by <FindCluster>.
HookFindCluster = $F282

;; Called by <SkipClusters>.
HookSkipClusters = $F285

;; Called by <ReadPart>.
HookReadPart = $F288

;; Called by <WritePart>.
HookWritePart = $F28B

;; Called by <ReadRecords>, once it knows that there is something to read.
HookReadRecords = $F28E

;; Called by <ReadRecords>, after the last read.
HookReadDone = $F291

;; Called by <ReadRecords>.
HookFinishTransfer = $F294

;; Called by <WriteRecords>, when the disk is full.
HookDiskFull = $F297

;; Called by <WriteRecords>, before it finds the cluster.
HookWriteRecords = $F29A

;; Called by <WriteRecords>, after the whole sectors.
HookWriteDone = $F29D

;; Called by <FindRun>.
HookFindRun = $F2A0

;; Called by <SectorOfCluster>.
HookClusterSector = $F2A3

;; Called by <AllocateClusters>.
HookAllocate = $F2A6

;; Called by <FreeClusters>.
HookFreeClusters = $F2A9

;; Called by <ReadConsoleLine>, for each key.
HookReadLine = $F2AC

;; Called by <ShowFunction>.
HookConsoleOut = $F2AF

;; Called by <PackDate>.
HookPackDate = $F2B2

;; Called by <SetYear>.
HookSetYear = $F2B5

; A search in the directory.

;; The number of the directory entry at hand, or $FF before the first.
EntryNumber = $F2B8

;; The name that a directory is searched for, 11 characters.
SearchName = $F2B9

;; The byte before the name in the control block. With bit 7 set (<SEARCH_ALL>) a search finds hidden files and the
;; other special entries too, and a new file gets the attributes of a hidden system file.
SearchKind = $F2C4

;; A file's new name.
NewName = $F2C5

;; The name <RenameFiles> searches for, and its <SearchKind>.
OldName = $F2D0

;; Not 0 to find the entries that an ordinary search passes over. Nothing sets it but a hook.
FindSpecial = $F2DC

; A transfer at hand.

;; The sector in the cluster.
SectorInCluster = $F2DD

;; A transfer's result for the program: 0, or 1 when it ended early.
TransferResult = $F2DE

;; Not 0 once the transfer has touched the disk.
TransferStarted = $F2DF

;; Not 0 if the sector doesn't have to be read before the <DataBuffer> changes.
SkipRead = $F2E0

;; The drive at hand, from 0.
Drive = $F2E1

;; Where the transfer goes on in memory.
NextAddress = $F2E2

;; The first record's number, four bytes.
RecordNumber = $F2E4

;; The number of records to transfer.
RecordCount = $F2E8

;; The place in the file of the cluster at hand, from 0.
ClusterPosition = $F2EA

;; The cluster at hand.
Cluster = $F2EC

;; The place in the file of the sector at hand, from 0.
SectorPosition = $F2EE

;; The file's first sector that has nothing yet: a write there needs no read before it.
FirstNewSector = $F2F0

;; The place in the sector of the transfer's first byte.
ByteInSector = $F2F2

;; The place in the file of the transfer's first byte, four bytes.
BytePosition = $F2F4

;; The bytes to transfer in the first sector, when it isn't a whole one.
FirstBytes = $F2F8

;; The bytes to transfer in the last sector.
LastBytes = $F2FA

;; The number of whole sectors to transfer.
WholeSectors = $F2FC

;; The number of the first free directory entry that a search met, or $FF.
FreeEntry = $F2FE

;; What went on when a disk error came up: 0 for a read, 1 for a write.
DiskOperation = $F2FF

;; Where the console's line goes on for a read from CON, or 0 for a new line.
ConsoleNext = $F300

;; The number of clusters on the disk, plus 1.
ClusterLimit = $F302

;; Not 0 for a function that returns A and B, which then go to L and H too, 0 for one that returns HL itself.
ResultGoesToHl = $F306

;; The control block of the last search for a first file, for a search for the next.
SearchBlock = $F307

;; The <DriveTable> of the last search.
SearchDrive = $F309

;; The <EntryNumber> that the last search found, or $FF for none.
SearchEntry = $F30B

;; The byte after the name in the control block: the extent.
SearchExtent = $F30C

;; Not 0 to check each write by reading, as function $2E sets it.
;; Also: RAWFLG (MSXTDB)
VerifyWrites = $F30D

;; The date's form: 0 for year, month and day, 1 for month, day and year, 2 for day, month and year.
DateForm = $F30E

;; The two ranges of the first bytes of two-byte characters: each one's first, and the one after its last.
WideCharacters = $F30F

; Entries for errors and devices.

;; The address of the address of the routine for disk errors.
DiskErrorEntry = $F323

;; The address of the address of the routine for control C.
BreakEntry = $F325

;; Reads a byte from the auxiliary device: five bytes for a cartridge to change, at first an end of file.
HookAuxiliaryIn = $F327

;; Writes a byte to the auxiliary device: five bytes for a cartridge to change, at first a return.
HookAuxiliaryOut = $F32C

;; Goes to <CallFunction>, across the slots.
HookFunctions = $F331

; The keyboard and the clock.

;; Not 0 while <KeyAhead> has a key.
HasKeyAhead = $F336

;; A key that was read ahead.
KeyAhead = $F337

;; $FF if the computer has a clock chip.
HasClock = $F338

;; The stack <FormatDisk> goes back to when it is stopped.
FormatStack = $F339

;; The date as a count of days, for a computer without a clock chip.
StoredDate = $F33B

;; The size of a record of the file that is being opened.
RecordSize = $F33D

;; The drive within its interface: what the drivers call it. At the start, 0 if the control key is down.
DriverDrive = $F33F

; The start, and what it found.

;; 0 at the first start, not 0 when BASIC starts again from MSX-DOS.
StartedBefore = $F340

;; The slot of the RAM for page 0.
;; Also: RAMAD0 (MSXTDB)
RamSlot0 = $F341

;; The slot of the RAM for page 1.
;; Also: RAMAD1 (MSXTDB)
RamSlot1 = $F342

;; The slot of the RAM for page 2.
;; Also: RAMAD2 (MSXTDB)
RamSlot2 = $F343

;; The slot of the RAM for page 3.
;; Also: RAMAD3 (MSXTDB)
RamSlot3 = $F344

;; The number of files that Disk BASIC can have open, with file 0.
FileLimit = $F345

;; Not 0 if MSX-DOS can run, or has run.
DosPresent = $F346

;; The number of drives.
DriveCount = $F347

;; The slot of the disk ROM that runs MSX-DOS.
DiskRomSlot = $F348

;; The bottom of what the disk ROMs keep in high memory.
;; Also: HIMSAV (MSX2TH)
WorkBottom = $F349

;; The bottom of that and of the code that MSX-DOS adds.
DosBottom = $F34B

;; A sector's buffer for the drivers, and for any use that is short.
;; Also: _SECBUF (MSXTDB)
SectorBuffer = $F34D

;; The buffer for sectors of which only a part is transferred.
DataBuffer = $F34F

;; The buffer for a sector of a directory.
DirectoryBuffer = $F351

;; Disk BASIC's control blocks, one for each file.
;; Also: FCBBASE (MSX2TH)
ControlBlocks = $F353

;; The addresses of the <DriveTable> of each of up to eight drives.
DriveTables = $F355

;; Reads the primary slots into A: `IN A,[SlotSelect]` and a return, in RAM.
ReadPrimarySlots = $F365

; Jumps in high memory. The first three are returns while Disk BASIC runs, since BASIC never needs RAM in place of the
; ROM.

;; Puts the disk ROM at $4000.
SelectDiskRom = $F368

;; Puts RAM at $4000.
SelectRam = $F36B

;; Copies BC bytes from HL to DE with RAM at $4000. Without MSX-DOS it does nothing.
;; Also: XFER (MSXTDB)
CopyWithRam = $F36E

;; Jumps to <HookAuxiliaryIn>.
AuxiliaryIn = $F371

;; Jumps to <HookAuxiliaryOut>.
AuxiliaryOut = $F374

;; Loads a binary file into memory, for `BLOAD`: see <RamLoadBinary>.
;; Also: BLDCHK (MSX2TH)
LoadBinaryJump = $F377

;; Saves memory in a binary file, for `BSAVE`: see <RamSaveBinary>.
SaveBinaryJump = $F37A

;; Calls the function of MSX-DOS whose number is C, from Disk BASIC.
FunctionsJump = $F37D
;; What the extended BIOS has set up: bit 0 is set once its hook, <HookExtended>, can be called.
HooksReady = $FB20

;; Up to four disk interfaces: the number of drives and the slot of each.
Interfaces = $FB21

;; What was at <HookTimer> before each interface set it: a slot and an address, 0 for none.
TimerCalls = $FB29

;; The entry of the extended BIOS, by which programs reach a cartridge's services: five bytes, as for the hooks after
;; it.
;; Also: FCALL (MSX2TH)
HookExtended = $FFCA

;; Called before a disk transfer that needs the interrupts off for long.
;; Also: DISINT (MSX2TH)
HookStopInterrupts = $FFCF

;; Called after such a transfer.
;; Also: ENAINT (MSX2TH)
HookStartInterrupts = $FFD4

;; A return, the end of <WritePrimary>: where a hook's call returns to when BASIC's own routine isn't to go on.
ReturnInRam = $F38B

; Places in memory that are only used for a while.

;; Where MSX-DOS has the copy of <RamSecondary>, in place of entries of the BIOS that it doesn't need.
SecondaryInPage0 = $003B

;; The parameters of MSX-DOS's `BASIC` command, their length first.
COMMAND_TAIL = $0080

;; Where the boot sector's first 256 bytes go.
BOOT_SECTOR = $C000

;; Where the boot sector's program for the MSX starts.
BOOT_ENTRY = $C01E

;; The top of the stack while the system starts.
START_STACK = $C200

;; Where <ReadConsoleLine> builds the new line, in BASIC's <CrunchBuffer>.
ConsoleWork = $F459

;; The buffer for a line that a program reads from `CON`, there too.
ConsoleLine = $F4D9

;; The command that Disk BASIC runs at its start, in BASIC's <LineBuffer> as the next blocks are.
StartLine = $F568

;; The control block for the file of that command.
StartBlock = $F579

;; Two instructions that go on in BASIC at Disk BASIC's start.
StartReturn = $F59E

;; The stack to go back to when the user stops while the date is typed.
DateStack = $F5C0

;; The buffer for the date.
DateLine = $F5C2

;; The control block that statements of Disk BASIC make from a file's name.
StatementBlock = $F568

;; The control block of the second name, for `NAME` and `COPY`.
SecondBlock = $F58D

;; A directory entry that a search found, with the drive before it: `COPY`'s control block for the file it reads.
FoundBlock = $F5B2

;; `COPY`'s control block for the file that it writes.
TargetBlock = $F5D7

;; A number's copy, for `GET` and `PUT` with a record number.
RecordArgument = $F5FC

;; Where an error's text goes.
ErrorTextBuffer = $F604

;; The bytes of a record in `FIELD`.
FieldLimit = StatementBlock

;; The bytes of the record that `FIELD` gave to variables so far.
FieldCount = StatementBlock + 2
