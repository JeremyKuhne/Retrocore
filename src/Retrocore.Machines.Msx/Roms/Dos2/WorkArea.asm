; retrocore: style=strict

;; The variables of MSX-DOS2 at the top of RAM, which the whole system shares.

;; Shows the text at DE up to a dollar sign: `CALL SelectDiskRom` and `JP PrintDollarText`, in RAM.
PrintTextInRam = $F1C9
;; The second of its two instructions.
PrintTextJump = $F1CC

; Jumps to the routines in RAM that change the slots and segments of memory, in every page but this one.

;; <InstallResident> makes these jumps, to the routines of <ResidentCode> at the place in high memory where it put them.
ResidentJumps = $F1D3
;; Copies bytes between a program's memory and a slot.
CopyFromSlot = $F1D3
;; Copies bytes with a segment in page 0.
CopyWithSegment = $F1D6
;; Calls the BIOS.
CallBios = $F1D9
;; Prints characters.
PrintCharacters = $F1DC
;; Calls a disk driver.
CallDiskDriver = $F1DF
;; Jumps to the address that HL points to.
JumpThrough = $F1E2
;; The interrupt.
InterruptJump = $F1E5
;; Reads a byte from a slot.
ReadSlotJump = $F1E8
;; Writes a byte to a slot.
WriteSlotJump = $F1EB
;; Calls a routine in a slot.
CallSlotJump = $F1EE
;; Puts a slot into a page.
SelectSlotJump = $F1F1
;; Calls a routine in a slot, both given after the call.
CallSlotInlineJump = $F1F4
;; Puts the kernel's segments into pages 0 and 2.
EnterKernel = $F1F7
;; Puts the program's back.
LeaveKernel = $F1FA
;; Puts the slot of RAM into page 0.
SelectRamPage0 = $F1FD
;; The jumps that a program gets from the extended BIOS, to use the segments of memory. This one takes a segment.
MapperJumps = $F200
;; Gives a segment back.
FreeSegmentJump = $F203
;; Reads a byte from a segment.
ReadSegment = $F206
;; Writes a byte to a segment.
WriteSegment = $F209
;; Calls a routine in a segment.
CallSegment = $F20C
;; Calls a routine in a segment, both given after the call.
CallSegmentInline = $F20F
;; Puts a segment into the page of an address.
PutPage = $F212
;; Gives the segment in the page of an address.
GetPage = $F215
;; Puts a segment into page 0.
PutPage0 = $F218
;; Gives the segment in page 0.
GetPage0 = $F21B
;; Puts a segment into page 1.
PutPage1 = $F21E
;; Gives the segment in page 1.
GetPage1 = $F221
;; Puts a segment into page 2.
PutPage2 = $F224
;; Gives the segment in page 2.
GetPage2 = $F227
;; Does nothing: page 3 keeps its segment.
PutPage3 = $F22A
;; Gives the segment in page 3.
GetPage3 = $F22D

;; The current drive, from 1.
CurrentDrive = $F23C
;; The address for transfers with file control blocks.
TransferAddress = $F23D

; Hooks of the kernel. Each is a return, unless a program changes it.

;; Before a disk is asked for.
HookAskForDisk = $F24F
;; Before a function of MSX-DOS.
HookFunction = $F252
;; Before a letter is made a capital.
HookCapital = $F255
;; Before a byte is checked for being the first of a Kanji.
HookKanji = $F258
;; Before a character is read.
HookDosCharacterIn = $F25B
;; Before a character is written.
HookDosCharacterOut = $F25E
;; Before the keyboard is checked.
HookKeyWaiting = $F261
;; Before the characters kept for the screen are printed.
HookPrintBuffer = $F264
;; Before a character is printed on the printer.
HookDosPrinterOut = $F267
;; Before the printer is asked whether it is ready.
HookPrinterReady = $F26A

; The state of the kernel.

;; What was at <HookTimer> before the start, 5 bytes.
OldTimerHook = $F2C0
;; The interrupts in a tenth of a second.
TenthTicks = $F2B8
;; The interrupts since the last tenth of a second.
TenthCount = $F2B9
;; A number that changes with each interrupt, 3 bytes, for the disks' numbers.
RandomSource = $F2BA
;; How many checks of the keyboard are left until one looks for a break.
BreakCheckCount = $F2BD
;; Ticks until <PrintBuffer> is printed: 1 when it is due, 0 when it is empty.
PrintTicks = $F2BE
;; How many times the drives' states should count down.
StateTicks = $F2BF
;; The address of the table of memory mappers, a <Mapper> for each and a 0 after the last.
MapperTable = $F2C5
;; The segments in the four pages now.
Segments = $F2C7
;; The segments that the program had in the four pages when it called the kernel.
ProgramSegments = $F2CB
;; The segment with the kernel's variables, <HeapStart> and the ones after it.
DataSegment = $F2CF
;; The segment with the kernel.
KernelSegment = $F2D0
;; The stack of the program while an interrupt has its own.
InterruptedStack = $F2D1
;; The end of the interrupts' stack, which has <INTERRUPT_STACK> bytes.
InterruptStack = $F2D3
;; What the hook of the extended BIOS did before, 5 bytes.
ExtendedBiosHook = $F2D5
;; The address of the routine in the ROM that gives an error's text, in the slot of the disk ROM.
ErrorTextRoutine = $F2DA
;; The address of the routine in the ROM that asks for a disk.
AskForDiskAddress = $F2DC
;; The address of the routine in the ROM that <FunctionsJump> calls.
FunctionsAddress = $F2DE
;; The secondary slots that a slot had, while those of a page change.
SavedSecondary = $F2E0
;; The address in the program's memory for <CopyFromSlot>.
SlotAddress = $F2E1
;; The sector where the RAM disk's transfer goes on.
RamDiskSector = $F2E3
;; The sectors that are left of it.
RamDiskCount = $F2E5
;; IX of the program that called <FunctionsJump>.
FunctionIx = $F2E6
;; The stack of a program while the functions of MSX-DOS have their own.
CallerStack = $F2E8
;; The primary slots of the program that called the kernel.
ProgramSlots = $F2EA
;; The secondary slots of that program.
ProgramSecondary = $F2EB
;; 0 if the boot sector's number is looked at to see whether a disk was changed, $FF if not.
DiskCheckOff = $F2EC
;; The address of what runs `BLOAD` for a disk: see <RamLoadBinary>.
LoadBinaryJump = $F2F1
;; The address of what runs `BSAVE` for a disk: see <RamSaveBinary>.
SaveBinaryJump = $F2F3
;; The address of a buffer for a function's text or record, of 100 bytes, since the kernel can't reach the caller's
;; memory below $C000: see <BdosEntry>.
StringBuffer = $F2F5
;; The address of a buffer for a <FileInfo>.
FileInfoBuffer = $F2F7
;; The address of a buffer for a function's second text, of 100 bytes.
SecondBuffer = $F2F9
;; The address of a buffer for an error's text, of 64 bytes.
ErrorTextBuffer = $F2FB
;; The drive that MSX-DOS2 was started from.
SystemDrive = $F2FD
;; The end of the stack of the functions of MSX-DOS, which has <FUNCTION_STACK> bytes.
FunctionStack = $F2FE
;; The address of the routine that takes disk errors to the program.
DiskErrorRoutine = $F300
;; The address of the routine that ends a program.
EndRoutine = $F302
;; 0 after a call of an entry of MSX-DOS1. Nothing in this ROM reads it.
OldCall = $F306
;; Whether a write is checked by reading, $FF if so.
VerifyWrites = $F30D
;; The order of a date's parts, from the BIOS: 0 for year, month, day, 1 for month, day, year and 2 for day, month,
;; year.
DateForm = $F30E
;; The two ranges of the first bytes of Kanji, 4 bytes.
KanjiRanges = $F30F
;; The version of MSX-DOS in the ROM, $23, or 0 for MSX-DOS1.
DosVersion = $F313
;; The four segments that a program's pages have at the start.
FirstSegments = $F314
;; The address of the address of a program's routine for disk errors.
DiskErrorEntry = $F323
;; The address of the address of a program's routine for its end by control C or an error.
BreakEntry = $F325
;; Reads a character from the auxiliary device, for <AuxiliaryIn>: five bytes for a cartridge to change, at first an end
;; of file.
HookAuxiliaryIn = $F327
;; Writes a character to the auxiliary device, for <AuxiliaryOut>: five bytes for a cartridge to change, at first a
;; return.
HookAuxiliaryOut = $F32C
;; The address of <BdosEntry>, the functions for a call in the ROM's own slot. Programs for MSX-DOS1 look here for it.
OldFunctionsAddress = $F333
;; $FF: MSX-DOS2 needs a clock chip.
HasClock = $F338
;; The address of the buffer for the path of a file in Disk BASIC.
PathBuffer = $F33B
;; The size of a record of the file that Disk BASIC is opening.
RecordSize = $F33D
;; The drive's letter for the driver, from 0.
DriverDrive = $F33F
;; 0 at the first start, and not 0 when BASIC starts again from MSX-DOS.
StartedBefore = $F340
;; The slot of RAM for page 0.
RamSlot0 = $F341
;; The slot of RAM for page 1.
RamSlot1 = $F342
;; The slot of RAM for page 2.
RamSlot2 = $F343
;; The slot of RAM in page 3, where the first memory mapper is.
RamSlot3 = $F344
;; Not 0 if MSX-DOS can run.
DosPresent = $F346
;; The number of drives.
DriveCount = $F347
;; The slot of the disk ROM.
DiskRomSlot = $F348
;; The bottom of what the disk ROMs keep in high memory.
WorkBottom = $F349
;; The bottom of that and of what MSX-DOS adds.
DosBottom = $F34B
;; A buffer of a sector for the drivers. The byte before it is set to $FF by a program that changed the disks itself.
SectorBuffer = $F34D
;; The bytes of the largest sector.
SectorLimit = $F34F
;; The address of a sector's buffer for Disk BASIC, the same as <PathBuffer>.
DirectoryBuffer = $F351
;; The address of the RAM disk's parameters.
RamDiskTable = $F353
;; The addresses of the parameters of each drive, for the drivers.
DriveTables = $F355
;; Gives the primary slots in A.
ReadPrimarySlots = $F365
;; Puts the disk ROM into page 1.
SelectDiskRom = $F368
;; Puts RAM into page 1.
SelectRam = $F36B
;; Copies bytes while page 1 has RAM.
CopyWithRam = $F36E
;; Reads a character from the auxiliary device.
AuxiliaryIn = $F371
;; Writes a character to the auxiliary device.
AuxiliaryOut = $F374
;; Calls the routine at HL while the kernel is in page 0.
CallInKernel = $F377
;; Calls a function of the kernel, without the ROM's part.
CallKernel = $F37A
;; Calls a function of MSX-DOS.
FunctionsJump = $F37D
;; A return, the end of <WritePrimary>: where a hook's call returns to when BASIC's own routine isn't to go on.
ReturnInRam = $F38B
;; Jumps to the address in IX: the end of <CallPrimary>. From its second byte on it jumps to the address in HL.
CallIx = $F398
;; The end of the list that <FindMappers> makes, in <CrunchBuffer>, downwards from here.
MapperList = $F43F
;; What a statement of Disk BASIC knows of the file it works on, a <FileInfo>. `CALL SYSTEM` keeps its command here.
FoundFile = $F568
;; Where `LOAD` puts the `CLEAR` that it goes on with: see <ClearStatement>.
StatementBlock = $F568
;; The bytes of a record in `FIELD`.
FieldLimit = $F568
;; The bytes of the record that `FIELD` gave to variables so far.
FieldCount = $F56A
;; `COPY`'s <FileInfo> for the file that it writes, or 64 bytes for a path.
TargetFile = $F5A8
;; The buffer for the path that `FILES` shows, after its first byte.
PathWork = $F5A9
;; `COPY`'s handle for the file that it reads.
CopySource = $F5E8
;; Its handle for the file that it writes, or <NO_HANDLE>.
CopyTarget = $F5E9
;; The time of the last change of the file.
CopyTime = $F5EA
;; The date of it.
CopyDate = $F5EC
;; Two instructions that run after BASIC's ROM is back in page 1, in BASIC's <LineBuffer>, as <StartLine> is.
StartReturn = $F568
;; The command that Disk BASIC runs at its start.
StartLine = $F56A
;; What the extended BIOS has set up: bit 0 is set once its hook, <HookExtended>, can be called.
HooksReady = $FB20
;; For up to four disk interfaces the number of drives and the slot.
Interfaces = $FB21
;; The routine for the timer of each interface's driver: a slot and an address, 0 for none.
TimerCalls = $FB29
;; The hook of the disk drivers before a transfer, when they turn interrupts off.
HookStopInterrupts = $FFCF
;; The hook after it, when interrupts may run again.
HookStartInterrupts = $FFD4
;; The entry of the extended BIOS, by which programs reach a cartridge's services: five bytes, as for the two hooks
;; after it.
HookExtended = $FFCA

; Places in memory that are only used for a while.

;; Where the boot sector's first 256 bytes go.
BOOT_SECTOR = $C000
;; Where the boot sector's program for the MSX starts.
BOOT_ENTRY = $C01E
;; Where MSX-DOS2's boot sectors have the text "VOL_ID".
BOOT_NAME = $C020
;; The command line of a program: its length, and then its characters.
COMMAND_TAIL = $0080
;; The top of the stack while the system starts.
START_STACK = $C200
