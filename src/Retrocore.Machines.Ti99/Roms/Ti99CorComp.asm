; retrocore: style=strict
;
; TI-99/4A: the ROM of CorComp's disk controller cards, 16K in two banks
;
;; The ROM of CorComp's disk controllers, for four drives in single or double density. The card shows a bank of 8K at
;; $4000-$5FFF, with the registers of its controller, of the WD179x family, at $5FF0-$5FFE. The CRU's output `BANK`
;; chooses the bank, and both have the instructions of <ToSecondBank> and <ToFirstBank> at the same place.
;;
;; Its devices are DSK1 to DSK4, with capital or small letters, and DSK, which finds the disk by its volume's name. It
;; has the subprograms of TI's controller (TIDISKGPL) and these CALL statements, which CorComp's manual describes
;; (CC9900):
;;
;; - `FILES` sets how many files can be open.
;; - `MGR` runs the Disk Manager from a disk. So does the space bar when the console is turned on.
;; - `MPEEK`, `VPEEK`, `MPOKE`, `VPOKE`, `MOVEM` and `WRTRG` read, write and copy the processor's memory and VDP RAM,
;;   and write to the VDP's registers. `EXEC` runs code.
;; - `ILR` puts TI's loader for assembly programs in the memory expansion, `LR` and `LLR` load and run them, and `RUN`
;;   does it for memory images.
;;
;; A program that can't use a card's CALL statements gets them for `CALL LINK`, with `DELETE "LD-CMDS"` in Extended
;; BASIC and `DELETE "XILR"` in TI BASIC.
;;
;; The first bank has the files. That code is TI's, with small changes: `Ti99Disk.asm` has the same names for it, and
;; describes a PAB, a disk, the card's memory at the top of VDP RAM, and the use of the registers. Its errors and its
;; levels are the same. The variables in the scratchpad mostly have their addresses here, not the offsets from R9. The
;; second bank has the sectors, the CALL statements, and TI's loader and utilities, in `Ti99Utilities.asm`.
;;
;; The second bank also shows 128 bytes of RAM at $4000, of which only the high half of each is there. A word takes four
;; of them. They have the tracks of the drives, two bytes for each from $4002 on, and these:
;;
;; - <CardRam>: the drive that was used last, in the high half.
;; - <RamFlags>: `BUFFER_IN_RAM` while the transfer is a read, which only <Finish> looks at, and `NO_VERIFY`.
;; - <RamDensities> and <RamHighFlags>: the flags of <SectorCall> to keep.
;; - <RamPad>: what was in the scratchpad where a transfer's code is.
;; - <RamDriveKind>: the drive's byte for <SectorSubprogram>, for its highest bit.
;;
;; <CORCOMP> 1986 gives the version that Millers Graphics wrote for CorComp in 1986, which has a line on the console's
;; title screen, and 1989 the later one. The routines for sectors are different, in `Ti99CorCompSectors1986.asm` and
;; `Ti99CorCompSectors.asm`. The later version also corrects errors: the check of a program's length when the last
;; sector is full, a program of no bytes, a name that goes at the end of a full index, statements in GROM below $8000,
;; and the place of the loader's table of names.
;;
;; The names are our own, from what the code does and TI's and CorComp's documents (TIDISKSW, TIDISKGPL, CC9900).
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to the ROMs.

.cpu tms9900
.org $4000

;; A jump to the next instruction, which gives the VDP time between two accesses.
.macro nop
    jmp  *+2
.endmacro

;; Calls a routine that ends with <ReturnFromCall>.
.macro call routine
    bl   @Call
    .dbyt routine
.endmacro

;; Pushes registers on the stack: any of <SAVED_R0> to <SAVED_R11>.
.macro push registers
    blwp @VdpServiceVector
    .dbyt registers
.endmacro

;; Pops registers from the stack, the one with the lowest number first. <push> pushes that one last.
.macro pop registers
    blwp @VdpServiceVector
    .dbyt (registers) | 1
.endmacro

;; Sets the VDP to read from the address in a register: <AT_R0> to <AT_R11>.
.macro vread register
    blwp @VdpServiceVector
    .dbyt register | 2
.endmacro

;; Sets the VDP to write to the address in a register: <AT_R0> to <AT_R11>.
.macro vwrite register
    blwp @VdpServiceVector
    .dbyt register | 3
.endmacro

; The registers of push and pop.
SAVED_R0 = $8000
SAVED_R1 = $4000
SAVED_R2 = $2000
SAVED_R3 = $1000
SAVED_R4 = $0800
SAVED_R5 = $0400
SAVED_R6 = $0200
SAVED_R7 = $0100
SAVED_R8 = $0080
SAVED_R11 = $0010

; The registers of vread and vwrite: their offset in the workspace, 16 times.
AT_R0 = 0 << 5
AT_R1 = 1 << 5
AT_R2 = 2 << 5
AT_R3 = 3 << 5
AT_R4 = 4 << 5
AT_R5 = 5 << 5
AT_R7 = 7 << 5
AT_R8 = 8 << 5
AT_R10 = 10 << 5
AT_R11 = 11 << 5

; The VDP's ports, from R15.
VDP_READ_DATA = $8800 - $8C02
VDP_WRITE_DATA = $8C00 - $8C02

;; The bit of a VDP address that is to write.
VDP_WRITE = $4000

;; A VDP address without the bits that say what it is for.
VDP_ADDRESS = $3FFF

;; Goes on in the second bank: what follows runs $2000 lower than its place in the ROM.
.macro secondBank
    .logicalorg
    .logicalorg * - $2000
.endmacro

.ifndef CORCOMP
;; The year of the version, 1986 or 1989 (the default). `Ti99Utilities.asm` has 0 for other makers' cards.
CORCOMP = 1989
.endif
.assert (CORCOMP = 1986) | (CORCOMP = 1989), "CORCOMP is 1986 or 1989."

; The controller's registers.
DiskStatus = $5FF0
DiskTrack = $5FF2
DiskData = $5FF6
DiskSetCommand = $5FF8
DiskSetTrack = $5FFA
DiskSetSector = $5FFC
DiskSetData = $5FFE

; The controller's commands. Those for the head have the step rate in the last two bits.

;; To track 0, with the head down.
RESTORE_HEAD = $0800

;; To the track in the data register, and check its number.
SEEK = $1C00

;; One track in.
STEP_IN = $5800

.if CORCOMP == 1986
READ_SECTOR = $8C00
WRITE_SECTOR = $AC00
.else

;; Compares the side, which `SendSide` adds as bit 3.
READ_SECTOR = $8200
WRITE_SECTOR = $A200
.endif
WRITE_TRACK = $F400

;; Ends the command.
FORCE_INTERRUPT = $D0

;; Two bytes of the CRC, in what the controller writes to a track.
WRITE_CHECK = $F7

; The card's CRU address and outputs.
CARD_CRU = $1100
CARD = 0

;; Runs the motors for about five seconds, when it goes to 1.
MOTOR = 1

;; Holds the processor in an access to the controller's data until it has or takes a byte, or the command ends.
WAIT = 2
HEAD = 3

;; The first of the bits of the drives 1 to 3.
DRIVE_1 = 4
SIDE = 7
DRIVE_4 = 8
SINGLE_DENSITY = 10
BANK = 11

;; The CRU input that is 1 when the motors don't run.
MOTORS_OFF = 9

;; The end of the cards' CRU addresses.
LAST_CARD = $2000

; Disks.
DRIVES = 4

;; The tracks of a side.
TRACKS = 40
SINGLE_SECTORS = 9
DOUBLE_SECTORS = 18

; The bits of R5 in <SectorCall>.
SECOND_SIDE = $0001
STEP_LOW = $0040
STEP_HIGH = $0080

;; The first drive's bit for a disk in single density. The next bits are those of the other drives.
SINGLE_DENSITY_1 = $0100

;; <FormatRoutine> takes the order of the sectors from <SectorOrder>.
OWN_ORDER = $1000

;; The buffer is in the processor's memory.
BUFFER_IN_RAM = $2000

;; The Disk Manager is being loaded: <SectorCall> returns in its own bank.
BOOTING = $4000
CHANGED = $8000

;; In <RamFlags>: doesn't check what it wrote.
NO_VERIFY = $1000

; The routines of the second bank, for <ToSecondBank>: their places in <RoutineTable>.
MOVE = $02
EXECUTE = $04
PEEK = $06
VIDEO_PEEK = $08
POKE = $0A
VIDEO_POKE = $0C
WRITE_REGISTER = $0E
RESET = $10
ACCESS_SECTOR = $12
FORMAT_DISK = $14
RUN_AT_POWER_UP = $16
ADD_COMMANDS = $18
INIT = $1A
RUN_MANAGER = $1C
SET_BUFFER_KIND = $1E
LOAD_RUN = $20
LINK = $22
RUN = $24
ADD_BASIC_COMMANDS = $26

;; The names of <BasicCommandNames>, and those for Extended BASIC.
BASIC_COMMANDS = 11
COMMANDS = 8

;; The first address of a card's ROM.
CARD_ROM = $4000

; The operations of a PAB that the loader uses.
CLOSE = 1
READ = 2

; TI BASIC's tokens.
COMMA = $B3
SEMICOLON = $B4
CLOSING = $B6
OPENING = $B7
QUOTED = $C7
UNQUOTED = $C8

; The kinds of variables, in the high half of a word.
ONE_DIMENSION = $0100
TEXT = $8000

;; An entry of the symbol table: the value of a number, the first dimension of an array, or a string's address.
ENTRY_VALUE = 6

; The console's ROM and GROM.

;; The address of a routine that puts the GROM address on the stack of GPL's subroutines.
ConsolePushGrom = $0050

;; Goes on with the GPL interpreter at the address in R6.
ConsoleGpl = $0060

;; The address of a routine that takes the GROM address back from the stack.
ConsolePopGrom = $166C

;; An instruction `XML` in GROM whose routine is the one that <XmlEntry> has.
GROM_XML = $176C

;; Routines in GROM: the patterns of the capital letters and of the small ones go to the address in <Float>.
LOAD_CAPITALS = $0018
LOAD_SMALL_LETTERS = $004A

; A GROM's address ports, from its port for reading data.
GROM_READ_ADDRESS = 2
GROM_WRITE_ADDRESS = $0402

; VDP RAM.

;; Where a statement in GROM is copied to, and the PAB of CALL LR and CALL RUN with TI BASIC and with Extended BASIC.
STATEMENT_TEXT = $0320
EXTENDED_STATEMENT_TEXT = $0820
COLOR_TABLE = $0380
CHARACTER_TABLE = $0800

;; A part of a memory image.
FILE_COPY = $1380

; A PAB.
PAB_FLAGS = 1
PAB_NAME = 10

;; The PAB's flags in a word's high half: INTERNAL data.
FIXED_INTERNAL = $0800

; The scratchpad.
;; Its start.
Pad = $8300

; For the CALL statements.

;; The return address in the first bank.
CallReturn = $8300

; Return addresses of the routines that they use.
FirstReturn = $8302
SecondReturn = $8304
ThirdReturn = $8306
InnerReturn = $8352

;; The GROM address to restore after a statement in GROM, and that after the statement, or 0.
GromAddress = $8308
GromEnd = $830A

;; Bits: <ToStore> and <IsText>.
StatementFlags = $8354

;; What is added to a string's bytes: TI BASIC has its characters on the screen with 96 more.
Bias = $8355

;; A string or, for a copy, where it starts: from $8000 on in the memory expansion, and else in VDP RAM.
TextAddress = $8356

;; The other address of a copy.
MemoryAddress = $8358
TextLength = $835A

;; The copy for a string, a place in <TextRoutines>, or negative for none.
TextKind = $835B

;; A name's length, and its characters.
NameText = $835E

;; The loop of <RamToVideo>, in the scratchpad.
PadLoop = $835E

; For CALL RUN.

;; The address of the first file, where the program starts, or 0 before it is loaded.
ProgramStart = $8300

;; <StartWithoutCard> in the scratchpad.
StartCode = $8302

;; The statement's return address.
CallerReturn = $8306

;; The routine of the file's drive.
DriveRoutine = $8308

;; The address of the last character of the file's name, in VDP RAM.
ImageNameEnd = $830A

;; The start of a memory image: not 0 when another file follows, the length, and the address.
FileMore = $8310
FileLength = $8312
FileAddress = $8314

; For <CallGpl>: the return address, and what was in <XmlEntry>.
GplCaller = $8302
XmlEntryCopy = $8304

;; The word before the memory of the stack's service, <VdpService>'s workspace.
ServiceWs = $834E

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

;; The sector, and what <FormatRoutine> returns: the disk's sectors.
Sector = $834A

;; The first of the console's floating point registers.
Float = $834A

;; The drive, 1 to 4, and for <BuffersSubprogram::SetBuffers> the number of files.
Drive = $834C

;; Not 0 to read. For <FormatRoutine> it is the number of tracks, and other subprograms have other uses for it.
Reading = $834D

;; The buffer's address in VDP RAM, or a name's.
Buffer = $834E

;; The error, or 0. On the way in it is a parameter of a subprogram, a word or a byte.
Result = $8350

;; For <FormatRoutine>, the number of sides.
Sides = $8351

;; The PAB, or 0 for a subprogram that has none. When the console calls the card, the length of the device's name.
PabAddress = $8354

;; The open file's block, from its descriptor record. Before there is one, the byte after the mark of the card's memory.
;; When the console calls the card, the address after the device's name.
FileBlock = $8356

;; The volume information in VDP RAM.
Volume = $8358

;; The vector for <VdpService>: its workspace, and its address.
VdpServiceVector = $835A

;; The stack's address in VDP RAM: <VdpService>'s R12.
Stack = $8366

;; Its R15, the caller's status. The low byte is also the console's variable for the list of a header that its search
;; reads.
ServiceStatus = $836C

;; The last address of VDP RAM that is free, in the console's variables.
VdpTop = $8370

;; Which part of the keyboard the console looks at.
KeyUnit = $8374

;; The end of a program of Extended BASIC in the memory expansion, or 0.
HighMemoryTop = $8384

;; The console's memory of the last keys.
KeyState = $83C6

;; The console's copy of the VDP's register 1.
VdpModeCopy = $83D4

;; Where <BasicCommandCode> keeps its return address.
LinkReturn = $83D8

;; The GPL interpreter's workspace.
GplWs = $83E0

; Other ports.
VdpReadData = $8800
VdpWriteData = $8C00
VdpWriteAddress = $8C02

;; The low byte of a register in the caller's workspace.
R0_LOW = 1

;; The length of a device's name, for a device's routine, and the address after it.
NameLength = $8354
NameEnd = $8356

; The memory expansion.

;; The start of the loader's memory: <LoaderMark> and the words after it.
LowMemory = $2000

;; The ends of the free low memory in Extended BASIC's loader.
ExtendedFirstLow = $2002
ExtendedLastLow = $2004

;; The entry of the instruction `XML $27` in the table at $2000, which <CallGpl> takes.
XmlEntry = $200E

; For <StartManager>: its return address, the list's next item, the sectors left, and the drive.
ManagerReturn = $27F8
ManagerItem = $27FA
ManagerSectors = $27FC
ManagerDrive = $27FE
ManagerBuffer = $2800

; The card's RAM in the second bank.
RamFlags = CardRam + 1
RamDensities = CardRam + $0A
RamHighFlags = CardRam + $0B
RamPad = CardRam + $0C
RamDriveKind = CardRam + $7F

; The card's memory from <Volume>, in VDP RAM.

;; The drive that was used last. TI's controller has the tracks of the drives after it, which are in this card's RAM.
DRIVE_STATUS = -10

;; The drive of the volume information, and $80 for information to write to the disk.
VOLUME_DRIVE = -1

;; The drive and name of the file that is looked for.
NAME_BUFFER = $0100

;; The bytes from <Volume> to the top of the card's memory.
VOLUME_TO_TOP = $010A

;; The memory for three files.
MEMORY_SIZE = $0828

;; The mark that starts a peripheral's memory.
MEMORY_MARK = $AA

; The card's memory from the byte after its mark.
FILE_COUNT = 3
FIRST_FILE = FILE_COUNT + 1 - FILE_SECTOR

; The volume information.
VOLUME_SECTORS = 10
VOLUME_BITMAP = $38
BITMAP_SIZE = 200

; A file's block, from its descriptor record.
FILE_SECTOR = -6
FILE_RECORD_SECTOR = -4
FILE_OFFSET = -2
FILE_DRIVE = -1
FILE_BUFFER = $0100
FILE_SIZE = 518

; A descriptor record.

;; $01 for a program, $02 for INTERNAL data, $08 for a protected file and $80 for records of variable length.
RECORD_FLAGS = 12

;; The records of a sector.
RECORD_DENSITY = 13

;; The sectors that the file has.
RECORD_SECTORS = 14

;; The bytes in its last sector, for a program and for records of variable length.
RECORD_END = 16
RECORD_LENGTH = 17

;; The number of records, or for those of variable length the sectors in use: the low byte first.
RECORD_COUNT = 18

;; The clusters, three bytes each.
RECORD_CLUSTERS = 28

; The errors of a PAB, for <Fail>.
WRITE_PROTECTED = $2000
BAD_ATTRIBUTE = $4000
ILLEGAL_OPERATION = $6000
OUT_OF_SPACE = $8000
PAST_END = $A000
DEVICE_ERROR = $C000
FILE_ERROR = $E000

; The errors of level 1, for <FailSector> and <Retry>.
NOT_READY = $06

;; A drive, a sector or a format that isn't possible.
BAD_REQUEST = $07
SEEK_ERROR = $11
READ_NOT_FOUND = $21
READ_CRC = $22
READ_LOST = $23

;; What was read isn't what is in memory.
NOT_VERIFIED = $28
WRITE_NOT_FOUND = $31
WRITE_LOST = $33
NO_WRITING = $34

;; In an error for <Retry>: read again the ID that shows whether the disk has a second side.
RETRY_FORMAT = 1

; The PAB's mode, in the high half of a word: UPDATE is 0.
MODE = $0600
MODE_OUTPUT = $0200
MODE_INPUT = $0400
MODE_APPEND = $0600

; The PAB's other attributes, in the high half of a word.
RELATIVE = $0100
VARIABLE = $1000

;; The header by which the console finds what is in the ROM: the mark $AA, the version, and the lists. An item of a list
;; has the next one's address, its routine's, and its name after the name's length.
Header:
    .byte $AA, 2
    .dbyt 0                             ; not used
    .dbyt PowerUpItem                   ; the routines at power-up
    .dbyt $0000                         ; programs: none
    .dbyt DeviceItems                   ; devices
    .dbyt SubprogramItems               ; subprograms
    .dbyt $0000                         ; interrupt routines: none
.if CORCOMP == 1986
    .dbyt StartDevice::Operate+11
.else
    .dbyt $0000                         ; not used
.endif

;; The subprograms, for GPL programs, with names of one byte that no one can type, and for the CALL statement.
SubprogramItems:
    .dbyt SubprogramItem11, SectorSubprogram, $0110

SubprogramItem11:
    .dbyt SubprogramItem12, FormatSubprogram, $0111

SubprogramItem12:
    .dbyt SubprogramItem13, ProtectSubprogram, $0112

SubprogramItem13:
    .dbyt SubprogramItem14, RenameSubprogram, $0113

SubprogramItem14:
    .dbyt SubprogramItem15, ReadSubprogram, $0114

SubprogramItem15:
    .dbyt SubprogramItem16, WriteSubprogram, $0115

SubprogramItem16:
    .dbyt FilesItem, BuffersSubprogram, $0116

FilesItem:
    .dbyt ManagerListItem, Files
    .byte 5, "FILES"

ManagerListItem:
    .dbyt PeekItem, RunManager
    .byte 3, "MGR"

PeekItem:
    .dbyt VideoPeekItem, PeekStatement
    .byte 5, "MPEEK"

VideoPeekItem:
    .dbyt PokeItem, VideoPeekStatement
    .byte 5, "VPEEK"

PokeItem:
    .dbyt VideoPokeItem, PokeStatement
    .byte 5, "MPOKE"

VideoPokeItem:
    .dbyt MoveItem, VideoPokeStatement
    .byte 5, "VPOKE"

MoveItem:
    .dbyt RegisterItem, MoveStatement
    .byte 5, "MOVEM"

RegisterItem:
    .dbyt ExecuteItem, RegisterStatement
    .byte 5, "WRTRG"

ExecuteItem:
    .dbyt InitItem, ExecuteStatement
    .byte 4, "EXEC", 0

InitItem:
    .dbyt LoadRunItem, InitStatement
    .byte 3, "ILR"

LoadRunItem:
    .dbyt LinkItem, LoadRunStatement
    .byte 2, "LR", 0

LinkItem:
    .dbyt RunItem, LinkStatement
    .byte 3, "LLR"

RunItem:
    .dbyt 0, RunStatement
    .byte 3, "RUN"

;; The routine at power-up.
PowerUpItem:
    .dbyt 0, PowerUp, 0

;; The devices. The last two have no files, and only add the statements: `DELETE "LD-CMDS"` and `DELETE "XILR"`.
DeviceItems:
    .dbyt Dsk1Item, Device
    .byte 3, "DSK"

Dsk1Item:
    .dbyt Dsk2Item, Device::Drive1
    .byte 4, "DSK1", 0

Dsk2Item:
    .dbyt Dsk3Item, Device::Drive2
    .byte 4, "DSK2", 0

Dsk3Item:
    .dbyt Dsk4Item, Device::Drive3
    .byte 4, "DSK3", 0

Dsk4Item:
    .dbyt SmallDsk1Item, Device::Drive4
    .byte 4, "DSK4", 0

SmallDsk1Item:
    .dbyt SmallDsk2Item, Device::Drive1
    .byte 4, "dsk1", 0

SmallDsk2Item:
    .dbyt SmallDsk3Item, Device::Drive2
    .byte 4, "dsk2", 0

SmallDsk3Item:
    .dbyt SmallDsk4Item, Device::Drive3
    .byte 4, "dsk3", 0

SmallDsk4Item:
    .dbyt CommandsItem, Device::Drive4
    .byte 4, "dsk4", 0

CommandsItem:
    .dbyt BasicInitItem, LoadCommands
    .byte 7, "LD-CMDS"

BasicInitItem:
    .dbyt 0, LoadBasicInit
    .byte 4, "XILR", 0

.if CORCOMP == 1986

;; At power-up: takes the card's memory from the top of VDP RAM, clears it, resets the controller, and shows a line on
;; the screen.
;;
;; In: R12 = the card's CRU address.
.proc PowerUp
    mov  R11, R7
    clr  @Drive
    li   R1, SET_BUFFER_KIND
    bl   @ToSecondBank
    stwp R9
    ai   R9, Pad - GplWs
    mov  @VdpTop, R0
    mov  R0, R2
    ai   R0, -MEMORY_SIZE
    mov  R0, @VdpTop
    inc  R0
    bl   @StartWriting
    li   R1, MEMORY_SIZE
    li   R4, $8C00

    Clear:
    clr  *R4
    dec  R1
    jne  Clear
    bl   @StartWriting
    li   R3, MEMORY_MARK << 8 | 3       ; and three files
    movb R3, *R4
    nop
    movb R2, *R4
    swpb R2
    movb R2, *R4
    nop
    movb R12, *R4
    swpb R3
    movb R3, *R4

    ; No drive, and the controller's reset.
    bl   @EnterDevice::Enter
    ai   R12, 4 * 2
    ldcr @StartBytes+6, 5               ; $0000
    ai   R12, -4 * 2
    sbz  MOTOR
    sbo  MOTOR
    movb @StartBytes+8, @DiskSetCommand ; $D0, $FF
    call ResetController

    ; The screen's second row is blank, and the first one has the message.
    li   R0, $20
    bl   @StartWriting
    li   R0, $2000
    li   R1, 32

    ClearRow:
    movb R0, @VDP_WRITE_DATA(R15)
    dec  R1
    jne  ClearRow
    clr  R0
    bl   @StartWriting
    li   R0, Message
    li   R1, 32

    CopyMessage:
    movb *R0+, @VDP_WRITE_DATA(R15)
    dec  R1
    jne  CopyMessage
    sbz  MOTOR
    sbz  WAIT
    sbz  4
    sbz  5
    sbz  6
    sbz  SIDE
    sbz  DRIVE_4
    sbz  SINGLE_DENSITY

    ; The space bar: with it down, the card runs the Disk Manager when all cards are ready.
    li   R12, 3 * 2
    stcr R1, 8
    li   R12, CARD_CRU
    sla  R1, 7
    joc  AtLastCard::Finish

    ; The console is not ready with its own variables: the keyboard's, the copy of the VDP's register 1, and a sound to
    ; end.
    li   R1, StartVariables
    li   R2, $83C6
    mov  *R1+, *R2+
    mov  *R1+, *R2+
    mov  *R1, *R2
    clr  @KeyUnit
    mov  @StartVariables+6, @VdpModeCopy ; $E0E0
    movb @StartBytes+1, @SoundChip      ; $9F

    ; The search for the other cards' routines goes on in the scratchpad.
    li   R1, PowerUpOthers
    li   R2, (AtLastCard - PowerUpOthers) / 2
    li   R3, Pad

    CopyNext:
    mov  *R1+, *R3+
    dec  R2
    jne  CopyNext
    b    @Pad
.endproc

;; Calls the routines at power-up of the cards after this one. It runs at the start of the scratchpad.
.proc PowerUpOthers
    sbz  CARD
    ai   R12, $0100
    ci   R12, LAST_CARD
    jhe  LastCard
    sbo  CARD
    movb @Header, R1                    ; $AA
    srl  R1, 8
    ci   R1, $AA
    jne  PowerUpOthers
    mov  @Header+4, R1                  ; $40B2
    jeq  PowerUpOthers
    inct R1
    mov  *R1, R1
    bl   *R1
    jmp  PowerUpOthers

    ; For a card's routine that returns past a word.
    jmp  PowerUpOthers

    LastCard:
    li   R12, CARD_CRU
    sbo  CARD
    b    @AtLastCard
.endproc

;; All cards are ready.
;; Entry: Finish = the end of the power-up
.proc AtLastCard
    li   R1, RUN_AT_POWER_UP
    b    @ToSecondBank

    Finish:
    clr  @PabAddress
    pop  SAVED_R11
    mov  @StartBytes+4, @ServiceStatus  ; $0404
    b    *R11
.endproc

StartBytes:
    .byte $A0                           ; nothing reads it
    .byte $9F                           ; the first sound generator is off
    .byte $FE, 0                        ; nothing reads them
    .byte 4, 4                          ; for <ServiceStatus>, the place of the power-up list in a header
    .byte 0, 0                          ; the outputs for the drives and the side
    .byte FORCE_INTERRUPT, 0

StartVariables:
    .byte $02, $00, $FF, $FF, $FF, $60  ; for <KeyState>
    .byte $E0, $E0                      ; the VDP's register 1
.else

;; At power-up: takes the card's memory from the top of VDP RAM, clears it, and resets the controller.
;;
;; In: R12 = the card's CRU address.
.proc PowerUp
    mov  R11, R7
    stwp R9
    ai   R9, Pad - GplWs
    mov  @VdpTop, R0
    mov  R0, R2
    ai   R0, -MEMORY_SIZE
    mov  R0, @VdpTop
    inc  R0
    bl   @StartWriting
    li   R1, MEMORY_SIZE
    li   R4, $8C00

    Clear:
    clr  *R4
    dec  R1
    jne  Clear
    bl   @StartWriting
    li   R3, MEMORY_MARK << 8 | 3       ; and three files
    movb R3, *R4
    nop
    movb R2, *R4
    swpb R2
    movb R2, *R4
    nop
    movb R12, *R4

    swpb R3
    movb R3, *R4
    bl   @EnterDevice::Enter
    call ResetController

    ; Clears <RamDriveKind>, with the drive 0: buffers are in VDP RAM.
    clr  @Drive
    li   R1, SET_BUFFER_KIND
    bl   @ToSecondBank

    ; The space bar: with it down, the card runs the Disk Manager when all cards are ready.
    li   R12, $24
    ldcr @StartVariables+5, 3           ; $00
    tb   -14
    jeq  Finish

    ; The console is not ready with its own variables: the keyboard's, the copy of the VDP's register 1, and a sound to
    ; end.
    li   R12, CARD_CRU
    li   R1, StartVariables
    li   R2, $83C6
    mov  *R1+, *R2+
    mov  *R1+, *R2+
    movb *R1, *R2
    clr  @KeyUnit
    movb @StartVariables+8, @VdpModeCopy ; $E0
    movb @StartVariables+7, @SoundChip  ; $9F

    ; The search for the other cards' routines goes on in the scratchpad.
    li   R1, PowerUpOthers
    li   R2, Pad
    li   R3, (StartVariables - PowerUpOthers) / 2

    CopyNext:
    mov  *R1+, *R2+
    dec  R3
    jne  CopyNext
    b    @Pad+2

    Ready:
    ; All cards are ready. Looks for this card's memory by its CRU address, for the stack.
    stwp R9
    ai   R9, Pad - GplWs
    mov  @VdpTop, R8

    NextByte:
    inct R8
    bl   @ReadWord
    mov  R0, R8
    cb   @VdpReadData, R12
    jne  NextByte
    ai   R8, DRIVE_STATUS - VOLUME_TO_TOP - 2 ; with R11 on the stack
    mov  R8, @Stack
    li   R1, RUN_AT_POWER_UP
    b    @ToSecondBank

    Finish:
    li   R12, CARD_CRU
    clr  @PabAddress
    pop  SAVED_R11
    movb @StartVariables+6, @ServiceStatus+1 ; $04
    b    *R11
.endproc

;; Calls the routines at power-up of the cards after this one. It runs at the start of the scratchpad.
.proc PowerUpOthers
    .dbyt $AA00                         ; a card's mark

    NextCard:
    sbz  CARD
    ai   R12, $0100
    ci   R12, LAST_CARD
    jeq  LastCard
    sbo  CARD
    cb   @Header, @Pad                  ; $AA
    jne  NextCard
    mov  @Header+4, R9                  ; $40B2
    jeq  NextCard
    mov  @2(R9), R9
    bl   *R9
    jmp  NextCard

    LastCard:
    li   R12, CARD_CRU
    sbo  CARD
    b    @PowerUp::Ready
.endproc

StartVariables:
    .byte $02, $00, $FF, $FF, $FF       ; for <KeyState>
    .byte 0                             ; the keyboard's column with the space bar
    .byte 4                             ; the place of the power-up list in a header
    .byte $9F                           ; the first sound generator is off
    .byte $E0, 0                        ; the VDP's register 1
.endif

;; The CALL statements. Each has the length of its name, negative and with one more, and its routine in the second bank.
.proc MoveStatement
    li   R0, -(5 + 1)
    li   R1, MOVE
    jmp  BeginStatement
.endproc

.proc ExecuteStatement
    li   R0, -(4 + 1)
    li   R1, EXECUTE
    jmp  BeginStatement
.endproc

.proc PeekStatement
    li   R0, -(5 + 1)
    li   R1, PEEK
    jmp  BeginStatement
.endproc

.proc VideoPeekStatement
    li   R0, -(5 + 1)
    li   R1, VIDEO_PEEK
    jmp  BeginStatement
.endproc

.proc PokeStatement
    li   R0, -(5 + 1)
    li   R1, POKE
    jmp  BeginStatement
.endproc

.proc VideoPokeStatement
    li   R0, -(5 + 1)
    li   R1, VIDEO_POKE
    jmp  BeginStatement
.endproc

.proc RegisterStatement
    li   R0, -(5 + 1)
    li   R1, WRITE_REGISTER
    jmp  BeginStatement
.endproc

;; Forgets the tracks of the drives, and in the version of 1989 resets the controller. It returns as a routine of
;; `call`.
.proc ResetController
    li   R1, RESET
    jmp  LoadManager::Go
.endproc

;; Reads or writes a sector, and checks a sector that it wrote. It returns as a routine of `call`.
;;
;; In: Float = the sector; Drive = the drive, with $80 for a buffer in the processor's memory if `SET_BUFFER_KIND` was
;;   called for it; Reading = 0 to write; Buffer = the 256 bytes, in VDP RAM or the processor's memory.
;; Out: Result = 0, or the error.
.proc AccessSector
    li   R1, ACCESS_SECTOR
    jmp  LoadManager::Go
.endproc

;; Formats a disk. It returns as a routine of `call`.
.proc FormatDisk
    li   R1, FORMAT_DISK
    jmp  LoadManager::Go
.endproc

.proc AddCommands
    li   R1, ADD_COMMANDS
    jmp  LoadManager::Go
.endproc

;; CALL ILR, CALL LR, CALL LLR and CALL RUN. The name of the first one doesn't matter, as nothing follows it.
.proc InitStatement
    li   R1, INIT
    jmp  LoadManager::Go
.endproc

.proc LoadRunStatement
    li   R0, -(2 + 1)
    li   R1, LOAD_RUN
    jmp  BeginStatement
.endproc

.proc LinkStatement
    li   R0, -(3 + 1)
    li   R1, LINK
    jmp  BeginStatement
.endproc

.proc RunStatement
    li   R0, -(3 + 1)
    li   R1, RUN
    jmp  BeginStatement
.endproc

.proc AddBasicCommands
    li   R1, ADD_BASIC_COMMANDS
    jmp  LoadManager::Go
.endproc

;; Runs the Disk Manager.
;;
;; Entry: Go = the routine in the second bank with its offset in R1
.proc LoadManager
    li   R1, RUN_MANAGER

    Go:
    b    @ToSecondBank
.endproc

;; Sets the VDP to write to an address.
;;
;; In: R0 = the address.
;; Out: R0 = the address.
.proc StartWriting
    ori  R0, VDP_WRITE
    swpb R0
    movb R0, *R15
    swpb R0
    movb R0, *R15
    andi R0, VDP_ADDRESS
    b    *R11
.endproc

;; CALL MGR: runs the Disk Manager from a disk.
.proc RunManager
    mov  R11, R7
    bl   @EnterDevice
    b    @LoadManager
.endproc

.proc ToReturn
    b    @ReturnFromCall
.endproc

;; Goes to the routine of a CALL statement in the second bank. For a program of TI BASIC in a cartridge's GROM, it first
;; copies the statement to VDP RAM, where the routine can read it.
;;
;; In: R0 = the length of the statement's name, negative and with one more; R1 = the routine; BasicPointer = for a
;;   program in GROM the address of the token after the name, and else that of the name's length.
;; Out: GromEnd = the GROM address after the statement, or 0, but as it was in the version of 1989 when
;;   <HighMemoryTop> isn't 0; GromAddress = the GROM address to restore.
.proc BeginStatement
.if CORCOMP == 1986
    clr  @GromEnd
    movb @HighMemoryTop, @HighMemoryTop
    jne  Go

    ; Only an address from $8000 on counts as one in GROM, though GROM starts at $6000 for a cartridge.
    movb @BasicPointer, @BasicPointer
    jgt  Go
.else
    movb @HighMemoryTop, R2
    jne  Go

    ; A program in GROM has an address from $4000 on. With Extended BASIC and the memory expansion there is none.
    clr  @GromEnd
    mov  @BasicPointer, R2
    ci   R2, $4000
    jl   Go
.endif

    ; A GROM address reads as one more than it is.
    movb @GROM_READ_ADDRESS(R13), @GromAddress
    swpb @GromAddress
    movb @GROM_READ_ADDRESS(R13), @GromAddress
    swpb @GromAddress
    dec  @GromAddress
.if CORCOMP == 1986
    a    R0, @BasicPointer
    movb @BasicPointer, @GROM_WRITE_ADDRESS(R13)
    swpb @BasicPointer
    movb @BasicPointer, @GROM_WRITE_ADDRESS(R13)
    swpb @BasicPointer
.else
    a    R0, R2
    movb R2, @GROM_WRITE_ADDRESS(R13)
    swpb R2
    movb R2, @GROM_WRITE_ADDRESS(R13)
.endif
    li   R0, ((VDP_WRITE | STATEMENT_TEXT) & $FF) << 8 | (VDP_WRITE | STATEMENT_TEXT) >> 8
    movb R0, *R15
    swpb R0
    movb R0, *R15
    ai   R0, -VDP_WRITE & $FFFF
    mov  R0, @BasicPointer
    li   R0, 80

.if CORCOMP == 1986
    clr  R2

    CopyNext:
    movb *R13, R2
    jeq  Copied
    movb R2, @VDP_WRITE_DATA(R15)
.else
    CopyNext:
    movb *R13, @VDP_WRITE_DATA(R15)
    jeq  Copied
.endif
    dec  R0
    jne  CopyNext

    Copied:
    movb @GROM_READ_ADDRESS(R13), @GromEnd
    swpb @GromEnd
    movb @GROM_READ_ADDRESS(R13), @GromEnd
    swpb @GromEnd
    dect @GromEnd

    Go:
.if CORCOMP == 1986
    b    @LoadManager::Go
.else
    b    @ToSecondBank
.endif
.endproc

.if CORCOMP == 1986

;; The line on the screen. The character 10 is a copyright sign on the console's title screen.
Message:
    .byte "   DOS "
    .byte 10
    .byte "1986 MILLERS GRAPHICS   "
.endif

;; Starts a routine of the card, whose return address goes on the stack: it finds the card's memory in VDP RAM, and the
;; PAB. A routine that starts here returns past the word after its call, as one that did its work does. One that starts
;; at <EnterDevice::Enter> returns to that word.
;;
;; In: R7 = the return address; PabAddress = the length of the device's name; FileBlock = the address after it.
;; Out: R2 = the length of the rest of the name; R3 = the address after the device's name; R9 = the scratchpad.
.proc EnterDevice
    inct R7

    Enter:
    mov  R11, R10
    stwp R9
    ai   R9, Pad - GplWs
    li   R0, VdpService
    mov  R0, @VdpServiceVector + 2 - Pad(R9)
    mov  R9, R0
    ai   R0, ServiceWs - Pad
    mov  R0, @VdpServiceVector - Pad(R9)

    ; The memory of the peripherals is a list, each with the top before it. The card's own has its CRU address.
    mov  @VdpTop - Pad(R9), R8

    NextMemory:
    inct R8
    bl   @ReadWord
    mov  R8, R2
    mov  R0, R8
    movb @VdpReadData, R1
    cb   R12, R1
    jne  NextMemory
    ai   R8, -VOLUME_TO_TOP
    mov  R8, @Volume - Pad(R9)
    ai   R8, DRIVE_STATUS
    mov  R8, @Stack - Pad(R9)
    blwp @VdpServiceVector - Pad(R9)
    .dbyt SAVED_R7

    ; The name's length is in the byte before the name, at +9 in the PAB.
    mov  @FileBlock - Pad(R9), R7
    mov  R7, R3
    s    @PabAddress - Pad(R9), R7
    mov  R2, @FileBlock - Pad(R9)
    dec  R7
    clr  R2
    blwp @VdpServiceVector - Pad(R9)
    .dbyt AT_R7 | 2
    movb @VdpReadData, R2
    swpb R2
    s    @PabAddress - Pad(R9), R2
    ai   R7, -9
    mov  R7, @PabAddress - Pad(R9)
    b    *R10
.endproc

;; Makes the file that the PAB or <SetName> names, or empties one that exists, and opens it. The caller fills in the
;; descriptor record.
;;
;; In: R2 = the characters left in the PAB's name; R3 = the address of the first of these, the period before the file's
;;   name or what <FindVolume> put there; R6 = the drive.
;; Out: FileBlock = the file's block.
.proc CreateFile
    call OpenFile

    ;; Goes on after <OpenFile>.
    ;;
    ;; In: R4 = 0 for a file that exists.
    MakeOrEmpty:
    mov  R4, R4
    jne  MakeFile
    call FreeFile
    jmp  ClearRecord

    ;; Goes on with a file that doesn't exist.
    ;;
    ;; In: R8 = the place in the index.
    MakeFile:
    bl   @InsertIndexEntry
    seto R1                             ; from the first sector on
    call AllocateSector
    mov  R0, R0
    jne  GotRecord

    ; There is no free sector.
    bl   @Fail
    .dbyt 32768

    GotRecord:
    ; The new record's sector goes into the index and the file's block.
    vwrite AT_R8
    movb R0, @VdpWriteData
    swpb R0
    movb R0, @VdpWriteData
    swpb R0
    mov  @FileBlock, R1
    ai   R1, FILE_RECORD_SECTOR
    vwrite AT_R1
    movb R0, @VdpWriteData
    swpb R0
    movb R0, @VdpWriteData
    ai   R1, FILE_DRIVE - FILE_RECORD_SECTOR
    vwrite AT_R1
    movb R6, @VdpWriteData
    clr  R2                             ; to write
    inc  R1
    call ReadIndex::Access

    ; Writes the volume information, with the bit map.
    mov  @Volume, R5
    clr  R4
    call AccessDisk

    ; Copies the name to the descriptor record.
    mov  R5, R3
    ai   R3, NAME_BUFFER + 1
    li   R2, $0A

    NextCharacter:
    vread AT_R3
    movb @VdpReadData, R0
    inc  R3
    vwrite AT_R1
    movb R0, @VdpWriteData
    inc  R1
    dec  R2
    jne  NextCharacter

    ClearRecord:
    ; Clears the rest of it, byte by byte, with the high half of the counter.
    mov  @FileBlock, R1
    ai   R1, $0A
    li   R2, 256 - 10
    vwrite AT_R1

    NextByte:
    movb R2, @VdpWriteData
    dec  R2
    jne  NextByte
    jmp  SaveRecord::Write
.endproc

;; Writes the open file's descriptor record to the disk if it changed.
.proc SaveRecord
    mov  @FileBlock, R5
    vread AT_R5
    movb @VdpReadData, R4
    jlt  Changed
    jmp  Done

    Changed:
    andi R4, $7F00
    vwrite AT_R5
    movb R4, @VdpWriteData

    Write:
    clr  R2
    b    @AccessRecord

    Done:
    b    @ReturnFromCall
.endproc

;; Writes what changed to the disk, and frees the file's block.
.proc CloseFile
    call SaveBuffer
    call SaveRecord

    Release:
    mov  @FileBlock, R5

    FreeBlock:
    clr  R6
    vwrite AT_R5
    movb R6, @VdpWriteData
    b    @GetVolume
.endproc

;; Writes the open file's buffer to the disk if it changed.
.proc SaveBuffer
    mov  @FileBlock, R4
    dec  R4
    vread AT_R4
    movb @VdpReadData, R1
    jlt  Changed
    jmp  Done

    Changed:
    andi R1, $7F00
    vwrite AT_R4
    movb R1, @VdpWriteData
    ai   R4, FILE_SECTOR - FILE_DRIVE
    vread AT_R4
    movb @VdpReadData, R3
    swpb R3
    movb @VdpReadData, R3
    swpb R3
    mov  R4, R7
    ai   R7, FILE_BUFFER - FILE_SECTOR
    jmp  WriteFileSector

    Done:
    b    @ReturnFromCall
.endproc

;; Frees the open file's sectors, all but its descriptor record. A protected file is an error.
.proc FreeFile
    mov  @FileBlock, R2
    ai   R2, RECORD_FLAGS
    vread AT_R2
    movb @VdpReadData, R0
    andi R0, $0800
    jeq  NotProtected
    bl   @Fail
    .dbyt 8192

    NotProtected:
    mov  @FileBlock, R8
    ai   R8, RECORD_CLUSTERS
    seto R4                             ; the last sector of the cluster before

    NextCluster:
    bl   @GetCluster
    ai   R8, 3
    mov  R1, R1
    jeq  Done

    ; The cluster's sectors: the difference between its last one's number in the file and that of the one before.
    mov  R2, R0
    s    R4, R2
    mov  R0, R4
    call FreeSector::FreeSectors
    mov  R8, R1
    s    @FileBlock, R1
    ci   R1, FILE_BUFFER
    jne  NextCluster

    Done:
    b    @ReturnFromCall
.endproc

;; Reads a sector of the open file by its number in the file.
;;
;; In: R3 = the number; R7 = the buffer in VDP RAM.
.proc ReadFileSector
    bl   @ReadFileWord
    .dbyt 14
    c    R0, R3
    jh   InFile
    bl   @Fail
    .dbyt 40960

    InFile:
    call FindCluster
    a    R1, R4
    seto R2                             ; to read

    ;; Reads or writes the sector.
    ;;
    ;; In: R2 = not 0 in the low half to read; R4 = the sector on the disk; R7 = the buffer in VDP RAM.
    Transfer:
    mov  R7, R5
    b    @AccessDisk
.endproc

;; Writes a sector of the open file by its number in the file, and makes the file larger if need be.
;;
;; In: R3 = the number; R7 = the buffer in VDP RAM.
.proc WriteFileSector
    push SAVED_R0 | SAVED_R7
    call ExtendFile
    pop  SAVED_R0 | SAVED_R7
    clr  R2
    jmp  ReadFileSector::Transfer
.endproc

;; Makes the open file at least so large that it has a sector, and finds that one.
;;
;; In: R3 = the sector's number in the file.
;; Out: R4 = the sector on the disk.
.proc ExtendFile
    bl   @ReadFileWord
    .dbyt 14
    c    R0, R3
    jh   HasSector

    ; Goes to the last cluster. R5 is the sector that is wanted, and R3 the last one that there is, or 0.
    mov  R0, R0
    jeq  FindLast
    dec  R0

    FindLast:
    mov  R3, R5
    mov  R0, R3
    call FindCluster
    push SAVED_R1
    a    R4, R1
    mov  R5, R4

    NextSector:
    ; Allocates the sector after the one in R1, or if it is in use the next free one. For an empty file R1 is 0.
    call AllocateSector
    mov  R0, R0
    jne  GotSector

    ; The disk is full: keeps what there is.
    mov  R2, R5
    bl   @StoreCluster
    jmp  NoSpace

    GotSector:
    mov  R1, R1
    jeq  Other
    inc  R1
    c    R0, R1
    jeq  ToMark
    pop  SAVED_R1

    ; The sector isn't the next one: starts another cluster.
    push SAVED_R0 | SAVED_R2
    bl   @PutCluster
    pop  SAVED_R0 | SAVED_R2
    ai   R8, 3
    mov  R8, R1
    s    @FileBlock, R1
    ci   R1, FILE_BUFFER
    jne  StartCluster

    ; The descriptor record has no room for another.
    call FreeSector

    NoSpace:
    b    @OpenFile::NoSpace

    StartCluster:
    mov  R0, R1
    push SAVED_R1

    ToMark:
    jmp  Allocated

    Other:
    pop  SAVED_R1
    push SAVED_R0
    seto R2                             ; before the cluster's first

    Allocated:
    mov  R0, R1                         ; the sector to go on after
    inc  R2
    c    R2, R4
    jne  NextSector
    mov  R4, R5
    bl   @StoreCluster
    jmp  Done

    HasSector:
    call FindCluster
    a    R1, R4

    Done:
    b    @ReturnFromCall
.endproc

;; Puts a cluster and the file's size in the descriptor record.
;;
;; The cluster's first sector is on the stack.
;;
;; In: R1 = the last sector's number on the disk; R2 = the cluster's last sector in the file; R5 = the file's last
;;   sector; R8 = the cluster's place.
;; Out: R4 = R1.
.proc StoreCluster
    mov  R11, R10
    mov  R1, R4
    pop  SAVED_R1
    mov  R1, R1
    jeq  Done
    bl   @PutCluster
    mov  @FileBlock, R2
    vread AT_R2
    movb @VdpReadData, R1
    ori  R1, $8000                      ; changed
    vwrite AT_R2
    movb R1, @VdpWriteData
    ai   R2, RECORD_SECTORS
    inc  R5
    vwrite AT_R2
    movb R5, @VdpWriteData
    swpb R5
    movb R5, @VdpWriteData

    Done:
    b    *R10
.endproc

;; Finds the cluster of a sector of the open file.
;;
;; In: R3 = the sector's number in the file.
;; Out: R1 = the cluster's first sector, or 0 in an empty file; R2 = its last one's number in the file; R4 = the
;;   sector's place in the cluster; R8 = the place of the cluster in the descriptor record.
.proc FindCluster
    mov  @FileBlock, R8
    ai   R8, RECORD_CLUSTERS
    mov  R3, R4

    Next:
    bl   @GetCluster
    c    R2, R3
    jlt  NotThis
    jmp  Done

    NotThis:
    ai   R8, 3
    mov  R3, R4
    s    R2, R4
    dec  R4
    jmp  Next

    Done:
    b    @ReturnFromCall
.endproc

;; DELETE: takes the file out of the index and frees its sectors. A file that doesn't exist is no error.
.proc Delete
    call FindOpenFile
    mov  R4, R4
    jeq  IsOpen
    call OpenFile::TakeBlock
    mov  R4, R4
    jeq  Remove
    b    @ReturnFromCall                ; there is no such file

    IsOpen:
    inc  R1
    mov  R1, @FileBlock
    call ReadIndex

    ; Finds the file's place in the index, by its descriptor record's sector.
    bl   @ReadFileWord
    .dbyt 65532
    mov  R0, R3
    mov  R5, R8

    NextEntry:
    bl   @ReadWord
    inct R8
    c    R0, R3
    jne  NextEntry
    dect R8

    Remove:
    push SAVED_R8
    call FreeFile
    pop  SAVED_R8
    bl   @RemoveIndexEntry
    clr  R2
    call ReadIndex::Access
    bl   @ReadFileWord
    .dbyt 65532
    call FreeSector
    b    @CloseFile::Release
.endproc

;; Takes an entry out of the index, in the open file's buffer.
;;
;; In: R8 = its place.
;; Out: R5 = the buffer.
.proc RemoveIndexEntry
    mov  @FileBlock, R5
    ai   R5, FILE_BUFFER
    mov  R5, R3
    ai   R3, $0100
    mov  R8, R2
    inct R2

    NextByte:
    vread AT_R2
    movb @VdpReadData, R0
    inc  R2
    vwrite AT_R8
    movb R0, @VdpWriteData
    inc  R8
    c    R2, R3
    jne  NextByte
    b    *R11
.endproc

;; Makes room for an entry in the index, in the open file's buffer. It is full when its last entry but one is in use.
;; In the version of 1986 the new entry's place must be before that one: from there, the loop would go through all of
;; VDP RAM.
;;
;; In: R8 = the entry's place.
.proc InsertIndexEntry
    mov  R11, R10
    mov  R8, R1
    bl   @ReadFileWord
    .dbyt 508
    mov  R0, R0
.if CORCOMP == 1986
    jeq  NextByte
.else
    jeq  TestEnd
.endif
    b    @OpenFile::NoSpace

    NextByte:
    dec  R8
    vread AT_R8
    movb @VdpReadData, R0
    inct R8
    vwrite AT_R8
    movb R0, @VdpWriteData
    dect R8

    TestEnd:
    c    R8, R1
    jne  NextByte
    b    *R10
.endproc

;; Compares bytes in VDP RAM with the ones from <NAME_BUFFER>. A byte's high bit, which has the changes to write to the
;; disk, doesn't count.
;;
;; In: R1 = the bytes; R4 = how many.
;; Out: R4 = 0 if they are the same; R0 = the first one that isn't; R3 = the name buffer's one there.
.proc CompareName
    mov  @Volume, R2
    ai   R2, NAME_BUFFER

    Next:
    vread AT_R1
    movb @VdpReadData, R0
    andi R0, $7FFF
    vread AT_R2
    movb @VdpReadData, R3
    cb   R0, R3
    jne  Done
    inc  R1
    inc  R2
    dec  R4
    jne  Next

    Done:
    b    *R11
.endproc

;; Reads a word of the PAB. The word after the call is its place.
;;
;; Out: R0 = the word; R8 = its address.
.proc ReadPabWord
    mov  @PabAddress, R8
    jmp  ReadFileWord::AddOffset
.endproc

;; Reads a word of the open file's block. The word after the call is its place.
;;
;; Out: R0 = the word; R8 = its address.
.proc ReadFileWord
    mov  @FileBlock, R8

    ;; Reads a word after the address in R8.
    AddOffset:
    a    *R11+, R8
.endproc

;; Reads a word of VDP RAM.
;;
;; In: R8 = the address.
;; Out: R0 = the word.
.proc ReadWord
    vread AT_R8
    movb @VdpReadData, R0
    swpb R0
    movb @VdpReadData, R0
.if CORCOMP == 1986
    swpb R0
.else
    src  R0, 8
.endif
    b    *R11
.endproc

;; Finds the drive of the volume whose name follows DSK in the PAB, and changes the period after the name to the drive
;; with the high bit set, which then takes the search's place.
;;
;; In: R2 = the characters after the device's name; R3 = the address of the first, a period.
;; Out: R6 = the drive; R2 and R3 = the same for the file's name, with the drive in the period's place.
.proc FindVolume
    mov  @Volume, R1
    ai   R1, NAME_BUFFER
    bl   @CopyName
    push SAVED_R2 | SAVED_R3
    mov  R0, R0
    jlt  HasDrive
    jmp  SearchDrives

    HasDrive:
    mov  R0, R6
    andi R6, $0700
    jeq  CopyName::BadName
    jmp  Done

    SearchDrives:
    ; Writes a changed bit map, as the volume information gets other drives' ones.
    clr  R6
    call GetVolume

    NextDrive:
    ai   R6, $0100
    seto R7                             ; an error isn't the end of the search
    seto R2
    clr  R4
    call AccessDisk::KeepErrors
    mov  R7, R7
    jne  NotTwo
    li   R4, $0A
    mov  @Volume, R1
    push SAVED_R1 | SAVED_R2 | SAVED_R3
    bl   @CompareName
    pop  SAVED_R1 | SAVED_R2 | SAVED_R3
    mov  R4, R4
    jne  NotTwo
    mov  R6, R0
    ori  R0, $8000
    vwrite AT_R3
    movb R0, @VdpWriteData

    ; The volume information is this drive's.
    dec  R5
    vwrite AT_R5
    movb R6, @VdpWriteData
    jmp  Done

    NotTwo:
    ci   R6, $0400
    jne  NextDrive
    jmp  CopyName::BadName

    Done:
    pop  SAVED_R2 | SAVED_R3
    b    @ReturnFromCall
.endproc

;; Copies a name of the PAB, up to a period or a character with the high bit set, and fills it up with spaces. A name
;; with a space, more than ten characters or none is an error.
;;
;; In: R1 = the place for it in VDP RAM; R2 = the characters that are left, with the one before the name; R3 = the
;;   address of that one.
;; Out: R0 = the character that ended it, or the PAB's last; R2 = the characters that are left, with the one that ended
;;   it, or 0; R3 = the address of the character in R0.
.proc CopyName
    dec  R2
    jh   HasName

    BadName:
    bl   @FailAtOnce
    .dbyt 57344

    HasName:
    li   R0, ' ' << 8
    vwrite AT_R1
    li   R8, $0A

    NextSpace:
    movb R0, @VdpWriteData
    dec  R8
    jne  NextSpace
    li   R8, $0B

    NextCharacter:
    inc  R3
    vread AT_R3
    movb @VdpReadData, R0
    jeq  BadName
    jlt  Ended
    ci   R0, '.' << 8
    jeq  Ended
    dec  R8
    jeq  BadName
    ci   R0, ' ' << 8
    jeq  BadName
    vwrite AT_R1
    movb R0, @VdpWriteData
    inc  R1
    dec  R2
    jne  NextCharacter

    Ended:
    ci   R8, $0B
    jeq  BadName
    b    *R11
.endproc

MarkByte:
    .byte MEMORY_MARK, 0

;; Ends the operation with an error, the word after the call, and closes the file that it had opened. Before that,
;; <FileBlock> points after the mark of the card's memory.
.proc Fail
    mov  R11, R0
    mov  @FileBlock, R3
    dec  R3
    vread AT_R3
    movb @VdpReadData, R2
    cb   R2, @MarkByte                  ; $AA
    jeq  NoFile

    ; Closes the file.
    push SAVED_R0
    call CloseFile
    pop  SAVED_R0

    NoFile:
    mov  R0, R11
.endproc

;; Ends the operation with an error, the word after the call, in the PAB or for a subprogram in <Result>.
.proc FailAtOnce
    mov  @PabAddress, R1
    jeq  ForSubprogram
    inc  R1
    vread AT_R1
    movb @VdpReadData, R2
    soc  *R11+, R2
    vwrite AT_R1
    movb R2, @VdpWriteData
    jmp  Leave

    ForSubprogram:
    mov  *R11+, @Result

    Leave:
    ; Only the return address of the card's caller is left on the stack.
    mov  @Volume, R8
    ai   R8, DRIVE_STATUS - 2
    mov  R8, @Stack
    b    @ReturnFromCall
.endproc

;; Reads the volume information of a drive, and first writes that of another one if it changed.
;;
;; In: R6 = the drive, or 0 only to write.
;; Out: R5 = the volume information.
.proc GetVolume
    push SAVED_R2 | SAVED_R3
    mov  @Volume, R5
    dec  R5
    vread AT_R5
    movb @VdpReadData, R2
    mov  R2, R3
    clr  R4
    andi R2, $0700
    cb   R2, R6
    jeq  HasIt

    ; The last one's drive is in R2, whose low half is 0 to write.
    mov  R3, R3
    jlt  Changed
    jmp  Read

    Changed:
    vwrite AT_R5
    movb R4, @VdpWriteData
    inc  R5
    call AccessDisk::OnDrive
    dec  R5

    Read:
    seto R2
    movb R6, R2
    jeq  Remember
    inc  R5
    call AccessDisk::KeepErrors
    dec  R5

    Remember:
    vwrite AT_R5
    movb R6, @VdpWriteData

    HasIt:
    inc  R5
    pop  SAVED_R2 | SAVED_R3
    b    @ReturnFromCall
.endproc

;; Reads the index into the open file's buffer.
;;
;; Out: R5 = the buffer.
.proc ReadIndex
    seto R2

    ;; Reads or writes the index.
    ;;
    ;; In: R2 = not 0 in the low half to read.
    Access:
    li   R4, 1
    li   R5, FILE_BUFFER
    jmp  AccessBlock::AtOffset
.endproc

;; Reads or writes the open file's descriptor record.
;;
;; In: R2 = not 0 in the low half to read.
.proc AccessRecord
    bl   @ReadFileWord
    .dbyt 65532
.endproc

;; Reads or writes a sector, with the open file's block as the buffer.
;;
;; In: R0 = the sector; R2 = not 0 in the low half to read.
;; Out: R5 = the block.
.proc AccessBlock
    mov  R0, R4

    ;; Takes the sector from R4.
    FromBlock:
    clr  R5

    ;; Takes the buffer's place in the block from R5.
    AtOffset:
    a    @FileBlock, R5
.endproc

;; Reads or writes a sector, and ends the operation if there is an error.
;;
;; In: R2 = not 0 in the low half to read; R4 = the sector; R5 = the buffer in VDP RAM; R6 = the drive.
.proc AccessDisk
    clr  R7

    ;; Returns the error of a read if the low half of R7 is negative.
    ;;
    ;; Out: R7 = the error, or 0.
    KeepErrors:
    movb R6, R2

    ;; Takes the drive from the high half of R2.
    OnDrive:
    push SAVED_R0 | SAVED_R1 | SAVED_R2 | SAVED_R3 | SAVED_R4 | SAVED_R5 | SAVED_R6 | SAVED_R7 | SAVED_R8
    mov  R4, @Sector
    mov  R2, @Drive
    mov  R5, @Buffer
    call AccessSector
    pop  SAVED_R0 | SAVED_R1 | SAVED_R2 | SAVED_R3 | SAVED_R4 | SAVED_R5 | SAVED_R6 | SAVED_R7 | SAVED_R8
    movb @Result, R7
    swpb R7
    jeq  Done
    mov  R7, R7
    jgt  Failed
    jmp  Keep

    Failed:
    andi R7, $FF
    ci   R7, NO_WRITING
    jne  OtherError
    bl   @Fail
    .dbyt 8192

    OtherError:
    bl   @Fail
    .dbyt 49152

    Keep:
    movb @Reading, @Reading             ; 0 to write
    jeq  Failed

    Done:
    andi R7, $FF
    b    @ReturnFromCall
.endproc

;; Looks for the PAB's file among the open ones.
;;
;; In: R2 = the characters left in the PAB's name; R3 = the address of the first of these, the period before the file's
;;   name or what <FindVolume> put there; R6 = the drive.
;; Out: R4 = 0 if it is open; R1 = the byte before its descriptor record; R3 = the number of files that can be open.
.proc FindOpenFile
    mov  @Volume, R1
    ai   R1, NAME_BUFFER
    vwrite AT_R1
    movb R6, @VdpWriteData
    inc  R1
    bl   @CopyName

    ; Something follows the name.
    mov  R2, R2
    jeq  Search

    BadName:
    b    @CopyName::BadName

    ;; Looks for the file in the name buffer.
    Search:
    mov  @FileBlock, R1
    ai   R1, FILE_COUNT
    vread AT_R1
    movb @VdpReadData, R2
    srl  R2, 8
    mov  R2, R3
    ai   R1, FIRST_FILE + FILE_DRIVE - FILE_COUNT

    NextFile:
    li   R4, $0B
    push SAVED_R1 | SAVED_R2 | SAVED_R3
    bl   @CompareName
    pop  SAVED_R1 | SAVED_R2 | SAVED_R3
    mov  R4, R4
    jeq  Done
    ai   R1, FILE_SIZE
    dec  R2
    jne  NextFile

    Done:
    b    @ReturnFromCall
.endproc

;; Opens the PAB's file: takes a free block, and reads the descriptor record into it. An open file is an error.
;;
;; In: R2 = the characters left in the PAB's name; R3 = the address of the first of these, the period before the file's
;;   name or what <FindVolume> put there; R6 = the drive.
;; Out: FileBlock = the block, with the index in its buffer; R4 = 0 if the file exists; R8 = its place in the index, or
;;   the one that it would have.
.proc OpenFile
    call FindOpenFile

    ;; Goes on after <FindOpenFile>.
    TestOpen:
    mov  R4, R4
    jeq  FindOpenFile::BadName

    ;; Takes a block for the file in the name buffer.
    ;;
    ;; In: R3 = the number of files that can be open.
    TakeBlock:
    mov  @FileBlock, R5
    ai   R5, FIRST_FILE

    NextBlock:
    vread AT_R5
    movb @VdpReadData, R2
    jeq  GotBlock
    ai   R5, FILE_SIZE
    dec  R3
    jne  NextBlock

    NoSpace:
    bl   @Fail
    .dbyt 32768

    GotBlock:
    mov  R5, @FileBlock
    call ReadIndex
.endproc

;; Finds the file of the name buffer in the index, which is in the open file's buffer, with a binary search.
;;
;; In: R6 = the drive.
;; Out: R4 = 0 if the file exists, with its descriptor record in the block; R8 = its place in the index, or the one that
;;   it would have.
.proc SearchIndex
    mov  @FileBlock, R8
    ai   R8, FILE_BUFFER + 126
    li   R2, $40

    NextStep:
    seto R4
    bl   @ReadWord
    mov  R0, R0
    jeq  Before
    push SAVED_R2
    seto R2
    call AccessBlock
    mov  R5, R1
    ai   R5, FILE_RECORD_SECTOR
    vwrite AT_R5
    movb R4, @VdpWriteData
    swpb R4
    movb R4, @VdpWriteData
    mov  R1, R5

    ; The drive and the name.
    dec  R1
    vwrite AT_R1
    movb R6, @VdpWriteData
    li   R4, $0B
    bl   @CompareName
    pop  SAVED_R2
    jeq  Done

    ; It is another file: the block is free again.
    vwrite AT_R5
    movb R4, @VdpWriteData
    c    R0, R3                         ; the first bytes that aren't the same
    jh   Before
    a    R2, R8
    mov  R2, R2
    jne  Halve
    inct R8

    Done:
    b    @ReturnFromCall

    Before:
    s    R2, R8
    mov  R2, R2
    jeq  Done

    Halve:
    srl  R2, 2
    a    R2, R2
    jmp  NextStep
.endproc

;; Gets a cluster of a descriptor record. Its three bytes have two numbers of 12 bits, the low digits first.
;;
;; In: R8 = the cluster's place in VDP RAM.
;; Out: R1 = its first sector; R2 = the number in the file of its last one.
.proc GetCluster
    mov  R11, R10
    bl   @ReadWord
    swpb R0
    movb @VdpReadData, R2
    mov  R0, R1
    andi R1, $0FFF
    szc  R1, R0
    srl  R2, 8
    soc  R0, R2
    src  R2, 12
    b    *R10
.endproc

;; Puts a cluster into a descriptor record.
;;
;; In: R1 = its first sector; R2 = the number in the file of its last one; R8 = the cluster's place in VDP RAM.
.proc PutCluster
    src  R2, 4
    mov  R2, R0
    andi R0, $F000
    soc  R0, R1
    vwrite AT_R8
    swpb R1
    movb R1, @VdpWriteData
    swpb R1
    movb R1, @VdpWriteData
    swpb R2
    movb R2, @VdpWriteData
    b    *R11
.endproc

;; Allocates the first free sector after one. After the disk's last sector it starts again from the first, up to the
;; byte of the bit map before the one that it started in.
;;
;; In: R1 = the sector to start after, or 0 for a file's first one; R6 = the drive.
;; Out: R0 = the new sector, or 0 if it found none.
.proc AllocateSector
    push SAVED_R1 | SAVED_R2 | SAVED_R3 | SAVED_R4
    call GetVolume
    mov  R1, R1
    jne  StartSearch

    ; Leaves the first sectors to the descriptor records, whose search starts from 0. A file's first sector is one of 2
    ; to 31 only when there are no others, and never 32 or 33.
    li   R1, $21

    StartSearch:
    inc  R1
    mov  R1, R0
    srl  R1, 3
    li   R2, $FF

    ; The byte's sectors before the first one that is wanted count as in use: they are the lowest bits.
    andi R0, 7
    jeq  FindByte
    sla  R2, 0

    FindByte:
    mov  R1, R3
    a    R5, R3
    ai   R3, VOLUME_BITMAP              ; where the search ends
    ci   R1, BITMAP_SIZE
    jlt  SetPointer
    clr  R1

    SetPointer:
    a    R5, R1
    ai   R1, VOLUME_BITMAP
    vread AT_R1

    NextByte:
    seto R0                             ; R0 is the byte and $FF
    movb @VdpReadData, R0
    mov  R0, R4
    soc  R2, R0
    clr  R2
    inc  R0
    jne  HasFree
    inc  R1
    mov  R1, R0
    ai   R0, -256
    c    R0, R5
    jne  TestEnd

    ; From the bit map's end to its start.
    ai   R1, -BITMAP_SIZE
    vread AT_R1

    TestEnd:
    c    R1, R3
    jne  NextByte
    mov  R4, R0
    inc  R0
    jeq  Done

    HasFree:
    dec  R0

    ; The lowest bit that is 0.
    mov  R0, R2
    clr  R0
    swpb R2

    NextBit:
    inc  R0
    src  R2, 1
    joc  NextBit
    li   R2, $80
    sla  R2, 0
    dec  R0
    soc  R2, R4
    vwrite AT_R1
    movb R4, @VdpWriteData

    ; The sector: the byte's place times 8, and the bit's.
    ai   R1, -VOLUME_BITMAP
    s    R5, R1
    sla  R1, 3
    soc  R0, R1
    mov  R1, R0

    MarkVolume:
    ; The volume information changed.
    dec  R5
    vread AT_R5
    movb @VdpReadData, R1
    ori  R1, $8000
    vwrite AT_R5
    movb R1, @VdpWriteData
    inc  R5

    Done:
    pop  SAVED_R1 | SAVED_R2 | SAVED_R3 | SAVED_R4
    b    @ReturnFromCall
.endproc

;; Frees a sector.
;;
;; In: R0 = the sector; R6 = the drive.
.proc FreeSector
    mov  R0, R1
    li   R2, 1

    ;; Frees sectors.
    ;;
    ;; In: R1 = the first; R2 = how many; R6 = the drive.
    FreeSectors:
    push SAVED_R1 | SAVED_R2 | SAVED_R3 | SAVED_R4
    call GetVolume
    mov  R1, R0
    andi R0, 7
    srl  R1, 3
    a    R5, R1
    ai   R1, VOLUME_BITMAP

    ; R0 is how many of the byte's sectors are from the first one on.
    mov  R0, R3
    neg  R0
    ai   R0, 8
    li   R4, $FF
    c    R2, R0
    jlt  OneByte
    jmp  ManyBytes

    OneByte:
    ; All are in one byte: the mask gets as many bits, and goes to their place.
    li   R0, 8
    s    R2, R0
    src  R4, 0
    mov  R3, R0
.if CORCOMP == 1986
    jeq  AllBits
    sla  R4, 0

    AllBits:
    jmp  LastMask

    ; Nothing comes here.
    srl  R9, 3
.else
    jeq  LastMask
    sla  R4, 0
.endif

    LastMask:
    swpb R4
    jmp  ClearLast

    ManyBytes:
    src  R4, 0

    NextByte:
    s    R0, R2
    vread AT_R1
    movb @VdpReadData, R0
    szc  R4, R0
    vwrite AT_R1
    movb R0, @VdpWriteData
    li   R4, $FF00
    inc  R1
    li   R0, 8
    c    R2, R0
    jlt  LastByte
    jmp  NextByte

    LastByte:
    mov  R2, R0
    li   R4, $FF
    sla  R4, 0

    ClearLast:
    ; The last bits, in the high half of R4.
    vread AT_R1
    movb @VdpReadData, R0
    szc  R4, R0
    vwrite AT_R1
    movb R0, @VdpWriteData
    jmp  AllocateSector::MarkVolume
.endproc

.if CORCOMP == 1986

;; The device DSK, with a volume's name.
.proc Device
    mov  R11, R7
    bl   @EnterDevice
    call FindVolume
    jmp  StartDevice::Operate

    ;; The device DSK1.
    Drive1:
    li   R6, $0100
    jmp  StartDevice

    ;; The device DSK2.
    Drive2:
    li   R6, $0200
    jmp  StartDevice

    ;; The device DSK3.
    Drive3:
    li   R6, $0300
    jmp  StartDevice

    ;; The device DSK4.
    Drive4:
    li   R6, $0400
    jmp  StartDevice
.endproc
.endif

;; `DELETE "LD-CMDS"`: puts the names of the CALL statements for `CALL LINK` in the low memory of Extended BASIC.
.proc LoadCommands
    mov  R11, R7
    bl   @EnterDevice
    bl   @AddCommands
    b    @ReturnFromCall
.endproc

;; `DELETE "XILR"`: puts the loader for assembly programs in the low memory of TI BASIC, with the names of the CALL
;; statements.
.proc LoadBasicInit
    mov  R11, R7
    bl   @EnterDevice
    bl   @AddBasicCommands
    b    @ReturnFromCall
.endproc

.if CORCOMP == 1986

;; Starts the operation of a device's PAB.
;;
;; In: R6 = the drive.
;; Entry: Operate = with the start of the routine done
.proc StartDevice
    mov  R11, R7
    bl   @EnterDevice

    Operate:
    ; The PAB's operation.
    mov  @PabAddress, R0
    vread AT_R0
    movb @VdpReadData, R1
    srl  R1, 8
    ci   R1, 9
    jh   FailOperation

    ; Only the period follows the device's name: the catalog, which has just OPEN, CLOSE and READ.
    ci   R2, 1
    jne  Dispatch
    ai   R1, (CatalogOperations - Operations) / 2
    ci   R1, (CatalogOperations - Operations) / 2 + 2
    jh   FailOperation

    Dispatch:
    a    R1, R1
    mov  @Operations(R1), R1
    b    *R1
.endproc
.else

;; The device DSK, with a volume's name.
.proc Device
    mov  R11, R7
    bl   @EnterDevice
    call FindVolume
    jmp  Operate

    ;; The device DSK1.
    Drive1:
    li   R6, $0100
    jmp  OnDrive

    ;; The device DSK2.
    Drive2:
    li   R6, $0200
    jmp  OnDrive

    ;; The device DSK3.
    Drive3:
    li   R6, $0300
    jmp  OnDrive

    ;; The device DSK4.
    Drive4:
    li   R6, $0400

    OnDrive:
    mov  R11, R7
    bl   @EnterDevice

    Operate:
    ; The PAB's operation.
    mov  @PabAddress, R0
    vread AT_R0
    movb @VdpReadData, R1
    srl  R1, 8
    ci   R1, 9
    jh   FailOperation

    ; Only the period follows the device's name: the catalog, which has just OPEN, CLOSE and READ.
    ci   R2, 1
    jne  Dispatch
    ai   R1, (CatalogOperations - Operations) / 2
    ci   R1, (CatalogOperations - Operations) / 2 + 2
    jh   FailOperation

    Dispatch:
    a    R1, R1
    mov  @Operations(R1), R1
    b    *R1
.endproc
.endif

;; The routines for the operations of a PAB, and then those for the catalog.
Operations:
    .dbyt Open                          ; OPEN
    .dbyt Close                         ; CLOSE
    .dbyt Read                          ; READ
    .dbyt Write                         ; WRITE
    .dbyt Restore                       ; RESTORE
    .dbyt Load                          ; LOAD
    .dbyt Save                          ; SAVE
    .dbyt Delete                        ; DELETE
.if CORCOMP == 1986
    .dbyt FailAtOnce                    ; SCRATCH RECORD
.else
    .dbyt FailOperation                 ; SCRATCH RECORD
.endif
    .dbyt Status                        ; STATUS

CatalogOperations:
    .dbyt OpenCatalog                   ; OPEN
    .dbyt CloseCatalog                  ; CLOSE
    .dbyt ReadCatalog                   ; READ

;; Ends an operation that isn't possible.
.proc FailOperation
    bl   @Fail
    .dbyt ILLEGAL_OPERATION
.endproc

;; OPEN: opens a file, or for OUTPUT makes a new one.
.proc Open
    clr  R0
    movb @VdpReadData, R0
    push SAVED_R0

    ; A file of fixed records can't be open for APPEND.
    andi R0, VARIABLE | MODE
    ci   R0, MODE_APPEND
    jne  TestLength

    BadAttribute:
    bl   @Fail
    .dbyt BAD_ATTRIBUTE

    TestLength:
    jle  TestMode

    ; A record of variable length has 254 bytes at most.
    mov  R0, R1
    bl   @ReadPabWord
    .dbyt 4
    ci   R0, $FF00
    jhe  BadAttribute
    mov  R1, R0
    andi R0, MODE

    TestMode:
    ci   R0, MODE_OUTPUT
    jne  OldFile
    call CreateFile

    FillRecord:
    ; Fills in the new file's descriptor record.
    bl   @GetOpenFlags
    vwrite AT_R4
    movb R2, @VdpWriteData
    mov  @PabAddress, R3
    ai   R3, 4
    clr  R5
    vread AT_R3
    movb @VdpReadData, R5
    jne  HasLength
    li   R5, 80 << 8                    ; the record's length if the PAB has 0
    vwrite AT_R3
    movb R5, @VdpWriteData

    HasLength:
    ai   R4, RECORD_LENGTH - RECORD_FLAGS
    vwrite AT_R4
    movb R5, @VdpWriteData

    ; How many records a sector has. One of variable length has a byte for its length, and the sector one more.
    li   R1, $0100
    mov  R2, R2
    jlt  HasLengthBytes
    jmp  Divide

    HasLengthBytes:
    a    R1, R5
    dec  R1

    Divide:
    swpb R5
    clr  R0
    div  R5, R0
    ai   R4, RECORD_DENSITY - RECORD_LENGTH
    mov  R0, R1
    swpb R0
    vwrite AT_R4
    movb R0, @VdpWriteData

    ; The descriptor record changed.
    mov  @FileBlock, R8
    vread AT_R8
    movb @VdpReadData, R0
    ori  R0, $8000
    vwrite AT_R8
    movb R0, @VdpWriteData
    pop  SAVED_R0

    ; The PAB's record number is how many records to make room for.
    bl   @ReadPabWord
    .dbyt 6
    mov  R0, R4
    jeq  AtStart
    jlt  BadAttribute
    a    R1, R4
    dec  R4
    clr  R3
    div  R1, R3
    dec  R3
    call ExtendFile

    AtStart:
    b    @Restore::SetStart

    OldFile:
    push SAVED_R0
    call OpenFile
    pop  SAVED_R0
    mov  R4, R4
    jeq  Exists
    ci   R0, MODE_INPUT
    jeq  NotMatching

    ; UPDATE and APPEND make a new file.
    call CreateFile::MakeFile
    jmp  FillRecord

    NotMatching:
    b    @BadAttribute

    Exists:
    mov  R0, R7
    bl   @GetOpenFlags

    ; A protected file is only for INPUT.
    vread AT_R4
    movb @VdpReadData, R0
    mov  R0, R3
    andi R3, $0800
    jeq  TestType
    ci   R7, MODE_INPUT
    jeq  TestType
    bl   @Fail
    .dbyt 8192

    TestType:
    ; The file's type must be the PAB's.
    andi R0, $8300
    xor  R2, R0
    jne  NotMatching

    ; So must the record's length, unless the PAB has 0.
    mov  @PabAddress, R3
    ai   R3, 4
    ai   R4, RECORD_LENGTH - RECORD_FLAGS
    vread AT_R4
    movb @VdpReadData, R0
    vread AT_R3
    movb @VdpReadData, R2
    jeq  SameLength
    cb   R0, R2
    jne  NotMatching

    SameLength:
    vwrite AT_R3
    movb R0, @VdpWriteData
    pop  SAVED_R0
    andi R0, MODE
    clr  R2
    seto R3                             ; before the first sector
    ci   R0, MODE_APPEND
    jne  Start

    ; For APPEND, reads the last sector.
    mov  @FileBlock, R4
    mov  R4, R7
    ai   R4, RECORD_SECTORS
    vread AT_R4
    movb @VdpReadData, R3
    swpb R3
    movb @VdpReadData, R3
    swpb R3
    movb @VdpReadData, R2               ; RECORD_END
    dec  R3
    jlt  Start
    push SAVED_R2 | SAVED_R3
    ai   R7, FILE_BUFFER
    call ReadFileSector
    pop  SAVED_R2 | SAVED_R3

    Start:
    bl   @SetPosition

    Leave:
    b    @ReturnFromCall
.endproc

;; Gets the descriptor record's flags from the PAB's, which are on the stack and stay there.
;;
;; Out: R2 = the record's flags, in the high half; R4 = the place of the record's flags.
.proc GetOpenFlags
    pop  SAVED_R0
    push SAVED_R0
    li   R2, 2
    mov  @FileBlock, R4
    sla  R0, 4
    jnc  TestInternal                   ; fixed records
    li   R2, $82
    mov  R0, R0

    TestInternal:
    jlt  Swap
    dect R2

    Swap:
    ai   R4, RECORD_FLAGS
    swpb R2
    b    *R11
.endproc

;; Sets the open file's position.
;;
;; In: R2 = the place in the sector, in the high half; R3 = the sector's number in the file, or -1.
.proc SetPosition
    mov  @FileBlock, R4
    ai   R4, FILE_SECTOR
    vwrite AT_R4
    movb R3, @VdpWriteData
    swpb R3
    movb R3, @VdpWriteData
    ai   R4, FILE_OFFSET - FILE_SECTOR
    vwrite AT_R4
    movb R2, @VdpWriteData
    b    *R11
.endproc

;; CLOSE.
.proc Close
    call GetOpenFile
    b    @CloseFile
.endproc

;; READ: reads a record into the PAB's buffer. Records of variable length are read one after the other; one of fixed
;; length is found by its number in the PAB.
.proc Read
    call GetOpenFile

    ; A file for OUTPUT or APPEND can't be read.
    andi R0, $0200
    jeq  IsInput

    NotPossible:
    b    @FailOperation

    IsInput:
    bl   @GetRecordFlags
    jlt  VariableLength
    bl   @GetRecordPlace
    jl   Fixed

    PastEnd:
    bl   @Fail
    .dbyt 40960

    Fixed:
    call ReadRecordSector
    jmp  SkipRecord::StoreCount

    VariableLength:
    call FindNextRecord

    ; There isn't one.
    jmp  PastEnd
.endproc

.proc SkipRecord
    ; The place after the record.
    inc  R2
    a    R4, R0
    inc  R0
    mov  @FileBlock, R5
    dect R5                             ; FILE_OFFSET
    swpb R0
    vwrite AT_R5
    movb R0, @VdpWriteData
    mov  R4, R0

    StoreCount:
    mov  @PabAddress, R4
    ai   R4, 5
    swpb R0
    vwrite AT_R4
    movb R0, @VdpWriteData
    swpb R0

    ;; Copies bytes in VDP RAM.
    ;;
    ;; In: R0 = how many; R1 = where to; R2 = where from.
    CopyBytes:
    mov  R0, R0
    jeq  Done

    Next:
    vread AT_R2
    movb @VdpReadData, R3
    inc  R2
    vwrite AT_R1
    movb R3, @VdpWriteData
    inc  R1
    dec  R0
    jne  Next

    Done:
    b    @ReturnFromCall
.endproc

;; Finds the next record of variable length. It returns past the word after the call, or to it at the file's end.
;;
;; Out: R0 = the record's place in the sector; R1 = the PAB's buffer; R2 = the address of the record's length; R4 = the
;;   length.
.proc FindNextRecord
    bl   @GetPosition
    mov  R3, R3
    jlt  NextSector
    jmp  InSector

    NextSector:
    mov  R3, R0
    inc  R0
    c    R0, R2
    jeq  SkipRecord::Done

    ; Reads the next sector.
    call SaveBuffer
    mov  R0, R3
    clr  R5
    bl   @SetSector
    ai   R7, FILE_BUFFER
    call ReadFileSector
    clr  R0
    jmp  GetLength

    InSector:
    mov  R0, R0
    jne  GetLength
    c    R0, R2
    jeq  SkipRecord::Done

    GetLength:
    mov  R0, R2
    call ReadRecordSector::GetAddresses
    vread AT_R2
    movb @VdpReadData, R4
    srl  R4, 8

    ; At a sector's start there is always a record. Later, the length $FF is the sector's end.
    mov  R0, R0
    jeq  Found
    ci   R4, $FF
    jne  Found
    bl   @GetPosition
    jmp  NextSector

    Found:
    pop  SAVED_R11
    inct R11
    b    *R11
.endproc

;; WRITE: writes a record from the PAB's buffer.
.proc Write
    call GetOpenFile
    andi R0, MODE
    ci   R0, MODE_INPUT
    jeq  Read::NotPossible
    bl   @GetRecordFlags
    jlt  VariableLength
    bl   @GetRecordPlace
    jl   HasSector

    ; The record is after the file's end.
    push SAVED_R0 | SAVED_R1 | SAVED_R3 | SAVED_R4
    mov  R0, R3
    call ExtendFile
    pop  SAVED_R0 | SAVED_R1 | SAVED_R3 | SAVED_R4
    bl   @SetRecordCount

    HasSector:
    call ReadRecordSector
    jmp  CopyRecord

    VariableLength:
    bl   @GetPosition
    mov  R3, R3
    jlt  NextSector
    jmp  TestEnd

    NextSector:
    ; The sector is full, or the file is before its first one: the record goes into the next one.
    push SAVED_R2 | SAVED_R3
    call SaveBuffer
    pop  SAVED_R2 | SAVED_R3
    inc  R3
    clr  R0

    TestEnd:
    c    R3, R2
    jne  TestRoom
    push SAVED_R0 | SAVED_R3
    call ExtendFile
    pop  SAVED_R0 | SAVED_R3

    TestRoom:
    ; The record needs a byte for its length, and the sector one after its last record.
    mov  @PabAddress, R5
    ai   R5, 5
    vread AT_R5
    movb @VdpReadData, R4
    srl  R4, 8
    mov  R4, R5
    a    R0, R5
    inc  R5
    ci   R5, $FF
    jh   NextSector
    seto R2
    mov  @FileBlock, R1
    a    R5, R1
    ai   R1, FILE_BUFFER
    vwrite AT_R1
    movb R2, @VdpWriteData
    push SAVED_R0
    mov  R3, R0
    bl   @SetSector
    ai   R1, RECORD_END - FILE_OFFSET
    vwrite AT_R1
    movb R5, @VdpWriteData
    bl   @SetRecordCount
    pop  SAVED_R2                       ; the record's place, which was in R0
    mov  R4, R0
    call ReadRecordSector::GetAddresses
    swpb R4
    vwrite AT_R2
    movb R4, @VdpWriteData
    inc  R2

    CopyRecord:
    mov  R2, R3
    mov  R1, R2
    mov  R3, R1

    ; The buffer changed.
    mov  @FileBlock, R4
    dec  R4
    vread AT_R4
    movb @VdpReadData, R5
    ori  R5, $8000
    vwrite AT_R4
    movb R5, @VdpWriteData
    b    @SkipRecord::CopyBytes
.endproc

;; Gets the PAB's file, which must be open.
;;
;; In: R2 = the characters left in the PAB's name; R3 = the address of the first of these, the period before the file's
;;   name or what <FindVolume> put there; R6 = the drive.
;; Out: FileBlock = the file's block; R0 = the PAB's flags, in the high half.
.proc GetOpenFile
    call FindOpenFile
    mov  R4, R4
    jeq  IsOpen
    bl   @Fail
    .dbyt 57344

    ;; Goes on with an open file.
    ;;
    ;; In: R1 = the byte before its descriptor record.
    IsOpen:
    inc  R1
    mov  R1, @FileBlock
    mov  @PabAddress, R4
    inc  R4
    clr  R0
    vread AT_R4
    movb @VdpReadData, R0
    b    @ReturnFromCall
.endproc

;; Reads the flags of the open file's descriptor record. The VDP is then at <RECORD_DENSITY>.
;;
;; Out: R0 = the flags, in the high half; less than 0 = records of variable length; R4 = the flags' place.
.proc GetRecordFlags
    mov  @FileBlock, R4
    ai   R4, RECORD_FLAGS
    vread AT_R4
    movb @VdpReadData, R0
    b    *R11
.endproc

;; Gets the place of the PAB's record of fixed length, and adds 1 to the number in the PAB. The VDP is at
;; <RECORD_DENSITY>.
;;
;; Out: R0 = the sector's number in the file; R1 = the record's in the sector; lower = the file has the record; R3 = the
;;   record's number; R2 = the file's number of records.
.proc GetRecordPlace
    movb @VdpReadData, R5
    srl  R5, 8
    jne  HasDensity
    li   R5, $0100

    HasDensity:
    mov  @PabAddress, R3
    ai   R3, 6
    vread AT_R3
    movb @VdpReadData, R1
    swpb R1
    movb @VdpReadData, R1
    swpb R1
    mov  R1, R0
    jlt  TooLarge
    jmp  NextNumber

    TooLarge:
    bl   @Fail
    .dbyt 32768

    NextNumber:
    inc  R0
    vwrite AT_R3
    movb R0, @VdpWriteData
    swpb R0
    movb R0, @VdpWriteData
    clr  R0
    mov  R1, R3
    div  R5, R0

    ;; Reads the number of records, or in a file of variable length the sectors in use, and compares R3 with it.
    TestCount:
    mov  @FileBlock, R2
    ai   R2, RECORD_COUNT
    vread AT_R2
    movb @VdpReadData, R2
    swpb R2
    movb @VdpReadData, R2
    c    R3, R2
    b    *R11
.endproc

.proc ReadRecordSector
    push SAVED_R1
    ai   R4, FILE_SECTOR - RECORD_FLAGS
    vread AT_R4
    movb @VdpReadData, R5
    swpb R5
    movb @VdpReadData, R5
    src  R5, 8
    jlt  SetBuffer
    c    R5, R0
    jeq  HasSector

    ReadSector:
    call SaveBuffer

    SetBuffer:
    mov  R0, R3
    bl   @SetSector
    ai   R7, FILE_BUFFER
    call ReadFileSector

    HasSector:
    pop  SAVED_R1
    mov  @FileBlock, R3
    ai   R3, RECORD_LENGTH
    vread AT_R3
    movb @VdpReadData, R0
    srl  R0, 8
    mpy  R0, R1

    ;; Gets the address of a place in the file's buffer, and of the PAB's buffer.
    ;;
    ;; In: R2 = the place.
    ;; Out: R1 = the PAB's buffer; R2 = the address.
    GetAddresses:
    a    @FileBlock, R2
    ai   R2, FILE_BUFFER
    mov  @PabAddress, R3
    inct R3
    vread AT_R3
    movb @VdpReadData, R1
    swpb R1
    movb @VdpReadData, R1
    swpb R1
    b    @ReturnFromCall
.endproc

;; Sets the open file's position.
;;
;; In: R0 = the sector's number in the file; R5 = the place in it.
;; Out: R1 = the address of <FILE_OFFSET>; R7 = the file's block.
.proc SetSector
    mov  @FileBlock, R7
    mov  R7, R1
    ai   R1, FILE_SECTOR
    vwrite AT_R1
    movb R0, @VdpWriteData
    swpb R0
    movb R0, @VdpWriteData
    ai   R1, FILE_OFFSET - FILE_SECTOR
    swpb R5
    vwrite AT_R1
    movb R5, @VdpWriteData
    b    *R11
.endproc

;; Sets how many records the open file has, or for records of variable length how many sectors, to one more than R3.
.proc SetRecordCount
    mov  @FileBlock, R2
    vread AT_R2

    ; The descriptor record changed. R10 has the flag.
    movb @VdpReadData, R10
    ori  R10, $8000
    vwrite AT_R2
    movb R10, @VdpWriteData
    ai   R2, RECORD_COUNT
    inc  R3
    vwrite AT_R2
    swpb R3
    movb R3, @VdpWriteData
    swpb R3
    movb R3, @VdpWriteData
    b    *R11
.endproc

;; Gets the position of an open file with records of variable length.
;;
;; Out: R0 = the place in the sector; R3 = the sector's number in the file, or -1; R2 = the number of sectors in use;
;;   R4 = the buffer.
.proc GetPosition
    mov  @FileBlock, R8
    mov  R8, R4
    ai   R4, FILE_BUFFER
    dect R8                             ; FILE_OFFSET
    vread AT_R8
    movb @VdpReadData, R2
    srl  R2, 8
    mov  R11, R10
    bl   @ReadFileWord::AddOffset
    .dbyt 65532
    mov  R0, R3
    mov  R10, R11
    mov  R2, R0
    b    @GetRecordPlace::TestCount
.endproc

;; RESTORE: goes back to the first record. With RELATIVE files, the program sets the record's number in the PAB.
.proc Restore
    call GetOpenFile
    push SAVED_R0

    ; Only for UPDATE and INPUT.
    andi R0, MODE
    jeq  IsPossible
    ci   R0, MODE_INPUT
    jeq  IsPossible
    b    @FailOperation

    IsPossible:
    call SaveBuffer
    pop  SAVED_R0
    andi R0, RELATIVE
    jne  Done

    ;; Sets the open file and the PAB to the first record.
    SetStart:
    clr  R2
    seto R3                             ; before the first sector
    bl   @SetPosition
    clr  R0
    mov  @PabAddress, R8
    ai   R8, 6
    vwrite AT_R8
    movb R0, @VdpWriteData
    nop
    movb R0, @VdpWriteData

    Done:
    b    @ReturnFromCall
.endproc

;; LOAD: reads a program's file into the PAB's buffer.
.proc Load
    call OpenFile
    mov  R4, R4
    jeq  Exists

    NotLoadable:
    bl   @Fail
    .dbyt 57344

    Exists:
    bl   @ReadFileWord
    .dbyt 12
    andi R0, $0100
    jeq  NotLoadable
    inct R8
    vread AT_R8
    movb @VdpReadData, R1
    swpb R1
    movb @VdpReadData, R1
    src  R1, 8
.if CORCOMP == 1986
    jeq  NotLoadable                    ; no sectors
.else
    jeq  Done                           ; no sectors
.endif
    bl   @GetProgramSize
    inct R8
    clr  R4
    vread AT_R8
    movb @VdpReadData, R4

    ; The program must not be larger than the PAB allows.
    c    R1, R2
    jh   NotLoadable
    jne  HasRoom
.if CORCOMP == 1989
    mov  R0, R0
    jeq  HasRoom
    mov  R4, R4
    jeq  NotLoadable
.endif
    c    R0, R4
    jl   NotLoadable

    HasRoom:
    clr  R3
    swpb R4

    NextSector:
    ; Reads all sectors but the last to their place.
    dec  R1
    jeq  LastSector
    push SAVED_R0 | SAVED_R1 | SAVED_R3 | SAVED_R4 | SAVED_R7
    call ReadFileSector
    pop  SAVED_R0 | SAVED_R1 | SAVED_R3 | SAVED_R4 | SAVED_R7
    inc  R3
    ai   R7, $0100
    jmp  NextSector

    LastSector:
    mov  R4, R4
    jne  PartOfSector
    call ReadFileSector
    jmp  Done

    PartOfSector:
    ; Reads the last sector into the file's buffer, and copies the program's part of it.
    mov  R7, R5
    mov  @FileBlock, R7
    ai   R7, FILE_BUFFER
    push SAVED_R4 | SAVED_R5 | SAVED_R7
    call ReadFileSector
    pop  SAVED_R0 | SAVED_R1 | SAVED_R2 ; they were R4, R5 and R7
    call SkipRecord::CopyBytes

    Done:
    b    @CloseFile
.endproc

;; SAVE: writes the PAB's buffer to a new file as a program.
.proc Save
    call CreateFile
    bl   @GetProgramSize
.if CORCOMP == 1989
    mov  R2, R2
    jeq  SetEnd
.endif
    clr  R3

    NextSector:
    push SAVED_R0 | SAVED_R2 | SAVED_R3 | SAVED_R7
    call WriteFileSector
    pop  SAVED_R0 | SAVED_R2 | SAVED_R3 | SAVED_R7
    inc  R3
    ai   R7, $0100
    dec  R2
    jne  NextSector

    SetEnd:
    mov  @FileBlock, R1
.if CORCOMP == 1989
    vread AT_R1
    movb @VdpReadData, R2
    ori  R2, $8000
    vwrite AT_R1
    movb R2, @VdpWriteData
.endif
    ai   R1, RECORD_FLAGS
    li   R2, $0100
    vwrite AT_R1
    movb R2, @VdpWriteData
    ai   R1, RECORD_END - RECORD_FLAGS
    vwrite AT_R1
    movb R0, @VdpWriteData
    b    @CloseFile
.endproc

;; Gets the PAB's buffer and number of bytes.
;;
;; Out: R0 = the bytes in the last sector, in the high half; R2 = the number of sectors; R7 = the buffer.
.proc GetProgramSize
    mov  @PabAddress, R0
    inct R0
    vread AT_R0
    movb @VdpReadData, R7
    swpb R7
    movb @VdpReadData, R7
    swpb R7
    ai   R0, 4
    vread AT_R0
    movb @VdpReadData, R2
    srl  R2, 8
    clr  R0
    movb @VdpReadData, R0
    jeq  Done
    inc  R2

    Done:
    b    *R11
.endproc

;; STATUS: tells about a file, open or not, in the PAB's byte +8.
.proc Status
    call FindOpenFile
    mov  R4, R4
    jeq  IsOpen
    call OpenFile::TakeBlock
    li   R0, $8000                      ; there is no such file
    mov  R4, R4
    jne  NotOpen::Store

    ; The file isn't open: frees the block that it got.
    mov  @FileBlock, R1
    clr  R2
    vwrite AT_R1
    movb R2, @VdpWriteData
    jmp  NotOpen::GetType

    IsOpen:
    call GetOpenFile::IsOpen
    bl   @GetRecordFlags
    jlt  VariableLength
    jmp  NotOpen::Fixed

    VariableLength:
    call FindNextRecord

    ; There is no next record.
    jmp  NotOpen::AtEnd
.endproc

.proc NotOpen
    clr  R2
    jmp  GetType

    Fixed:
    movb @VdpReadData, R5
    srl  R5, 8
    jne  HasDensity
    li   R5, $0100

    HasDensity:
    bl   @ReadPabWord
    .dbyt 6
    mov  R0, R3
    jlt  PhysicalEnd
    bl   @GetRecordPlace::TestCount
    clr  R2
    jl   GetType
    div  R5, R2                         ; the record's sector in the file
    mov  R2, R3

    AtEnd:
    ; At the end of the file. With records of fixed length, and no free sectors for the PAB's, it is at the physical end
    ; instead. With variable length R3 is the last sector in use, so the jump to <TestDisk> isn't taken.
    bl   @ReadFileWord
    .dbyt 14
    inc  R3
    li   R2, $0100
    s    R0, R3
    jgt  TestDisk
    jmp  GetType

    TestDisk:
    ; The file has no sector for the next record: compares the ones that it needs with the free ones.
    call GetVolume
    mov  R3, R4
    mov  R5, R8
    ai   R8, VOLUME_SECTORS
    bl   @CountFree
    li   R2, $0100
    c    R3, R4
    jhe  GetType

    PhysicalEnd:
    li   R2, $0200

    GetType:
    ; The record's flags go to their bits in the status. That for records of variable length would be
    ; lost, so it goes in the low half first.
    bl   @ReadFileWord
    .dbyt 12
    andi R0, $8F00
.if CORCOMP == 1986
    jgt  Shift
    jeq  Shift
.else
    jlt  Variable
    jmp  Shift
.endif

    Variable:
    ori  R0, $80

    Shift:
    sla  R0, 3
    socb R2, R0

    Store:
    mov  @PabAddress, R1
    ai   R1, 8
    vwrite AT_R1
    movb R0, @VdpWriteData
    b    @ReturnFromCall
.endproc

;; The subprogram $10: reads or writes a sector.
.proc SectorSubprogram
    mov  R11, R7
    bl   @EnterDevice
    li   R1, SET_BUFFER_KIND
    bl   @ToSecondBank
    mov  @Result, @Float
    b    @AccessSector
.endproc

;; The subprogram $11: <FormatDisk>.
.proc FormatSubprogram
    mov  R11, R7
    bl   @EnterDevice
    b    @FormatDisk
.endproc

;; The subprogram $12: protects a file, or takes the protection away.
;;
;; In: Drive = the drive; Reading = $FF to protect, or 0; Buffer = the name's address in VDP RAM.
.proc ProtectSubprogram
    mov  R11, R7
    bl   @EnterDevice
    movb @Reading, R0
    andi R0, $0800
    push SAVED_R0
    mov  @Buffer, R0
    call OpenNamed
    pop  SAVED_R2
    bl   @ReadFileWord
    .dbyt 12
    andi R0, $F700
    socb R2, R0
    vwrite AT_R8
    movb R0, @VdpWriteData

    ;; Has the open file's descriptor record written, and closes the file.
    Finish:
    mov  @FileBlock, R8
    vread AT_R8
    movb @VdpReadData, R0
    ori  R0, $8000
    vwrite AT_R8
    movb R0, @VdpWriteData
    b    @CloseFile
.endproc

;; The subprogram $13: gives a file another name.
;;
;; In: Drive = the drive; Buffer = the new name's address in VDP RAM; Result = the old one's.
.proc RenameSubprogram
    mov  R11, R7
    bl   @EnterDevice
    mov  @Buffer, R0                    ; the new name
    push SAVED_R0
    mov  @Result, R0
    call OpenNamed
    bl   @RemoveIndexEntry
    bl   @ReadFileWord
    .dbyt 12
    andi R0, $0800
    jeq  NotProtected
    bl   @Fail
    .dbyt 8192

    NotProtected:
    ; Keeps the descriptor record's sector, for the new entry in the index.
    bl   @ReadFileWord
    .dbyt 65532
    mov  R0, R1
    pop  SAVED_R0
    push SAVED_R1
    bl   @SetName
    call SearchIndex
    mov  R4, R4
    jeq  OpenNamed::NoFile              ; the new name is in use

    ; Puts the entry in its new place.
    bl   @InsertIndexEntry
    pop  SAVED_R4
    vwrite AT_R8
    movb R4, @VdpWriteData
    swpb R4
    movb R4, @VdpWriteData
    swpb R4

    ; Puts the new name in the descriptor record.
    seto R2
    clr  R5
    call AccessBlock::AtOffset
    mov  R5, R1
    mov  @Volume, R0
    ai   R0, NAME_BUFFER + 1
    dec  R1
    bl   @SetName::CopyName
    clr  R2
    call AccessDisk
    call ReadIndex::Access

    ; The block is free.
    mov  @FileBlock, R1
    vwrite AT_R1
    movb R4, @VdpWriteData
    b    @ReturnFromCall
.endproc

;; Opens the file of a subprogram.
;;
;; In: Drive = the drive; R0 = the name's address in VDP RAM.
.proc OpenNamed
    clr  R6
    movb @Drive, R6
    bl   @SetName
    call FindOpenFile::Search
    call OpenFile::TestOpen
    mov  R4, R4
    jeq  Done

    NoFile:
    bl   @FailAtOnce
    .dbyt 57344

    Done:
    b    @ReturnFromCall
.endproc

;; The subprogram $14: reads sectors of a file, or its size and parameters.
;;
;; In: Drive = the drive; Reading = the number of sectors, or 0 for the parameters; Buffer = the name's address in VDP
;;   RAM; Result = the low byte of the address of the information block, in the scratchpad. The block has the buffer's
;;   address and the first sector's number in the file.
;; Out: Drive = the number of sectors read, a word. For the parameters, the block has the file's sectors in its second
;;   word and then the descriptor record's flags, density, end and length, and the count of records.
.proc ReadSubprogram
    mov  R11, R7
    bl   @EnterDevice
    bl   @StartFile
    bl   @OpenForSectors
    mov  R2, R2
    jeq  GetParameters
    s    R3, R0
    jgt  HasSectors

    ; There is no such sector in the file.
    clr  R2
    jmp  StoreCount

    HasSectors:
    c    R2, R0
    jl   ReadSectors
    mov  R0, R2

    ReadSectors:
    push SAVED_R2

    NextSector:
    push SAVED_R2 | SAVED_R3 | SAVED_R7
    call ReadFileSector
    pop  SAVED_R2 | SAVED_R3 | SAVED_R7
    inc  R3
    ai   R7, $0100
    dec  R2
    jne  NextSector

    DoneSectors:
    pop  SAVED_R2

    StoreCount:
    mov  R2, @Drive
    jmp  Close

    GetParameters:
    mov  R0, *R4+

    ; The flags and the density, and then from <RECORD_END> on.
    dect R8
    inct R2
    bl   @ReadBytes
    li   R2, RECORD_END - RECORD_FLAGS
    a    R2, R8
    bl   @ReadBytes

    Close:
    call CloseFile
    clr  @Result
    b    @ReturnFromCall
.endproc

;; The subprogram $15: writes sectors of a file, or makes a new one.
;;
;; In: Drive = the drive; Reading = the number of sectors, or 0 for a new file; Buffer = the name's address in VDP RAM;
;;   Result = the low byte of the address of the information block, in the scratchpad. The block has the buffer's
;;   address and the first sector's number in the file; for a new file the second is its size, and the parameters
;;   follow, as <ReadSubprogram> gives them.
.proc WriteSubprogram
    mov  R11, R7
    bl   @EnterDevice
    bl   @StartFile
    jeq  MakeFile
    bl   @OpenForSectors
    push SAVED_R2

    NextSector:
    push SAVED_R2 | SAVED_R3 | SAVED_R7
    call WriteFileSector
    pop  SAVED_R2 | SAVED_R3 | SAVED_R7
    inc  R3
    ai   R7, $0100
    dec  R2
    jne  NextSector
    jmp  ReadSubprogram::DoneSectors

    MakeFile:
    call FindOpenFile::Search
    call OpenFile::TestOpen
    call CreateFile::MakeOrEmpty
    pop  SAVED_R4
    mov  @FileBlock, R8
    inct R4
    mov  *R4+, R3

    ; Copies the parameters.
    ai   R8, RECORD_FLAGS - 2
    bl   @WriteBytes
    .dbyt 2
    bl   @WriteBytes
    .dbyt 4

    ; Gives the file its sectors.
    dec  R3
    jlt  Finish
    call ExtendFile

    Finish:
    b    @ProtectSubprogram::Finish
.endproc

;; CALL FILES(n) of TI BASIC. If the statement is right, it goes on after it.
.proc Files
    mov  R11, R7
    bl   @EnterDevice
    mov  @BasicPointer, R8

    ; A number of one digit follows the parenthesis: the token of an unquoted string, and its length.
    ai   R8, 7
    bl   @ReadWord
    ci   R0, $C801
    jne  Done
    inct R8
    bl   @ReadWord

    ; The digit, and the token of the right parenthesis, $B6: the sum is the digit's value, and with another token more.
    swpb R0
    ai   R0, $10000 - $B630
    ci   R0, 9
    jh   Done
    swpb R0
    movb R0, @Drive
    call BuffersSubprogram::SetBuffers
    movb @Result, @Result
    jne  Done

    ; Goes on after the statement.
    mov  @BasicPointer, R8
    ai   R8, $0C
    mov  R8, @BasicPointer
    szcb @BasicToken, @BasicToken

    Done:
    b    @ReturnFromCall
.endproc

;; The subprogram $16: <BuffersSubprogram::SetBuffers>.
.proc BuffersSubprogram
    mov  R11, R7
    bl   @EnterDevice

    ;; Changes how many files can be open, and with it the size of the card's memory. The memory of peripherals below it
    ;; moves.
    ;;
    ;; In: Drive = the number of files, 1 to 16.
    ;; Out: Result = 0, or $FF if it isn't possible.
    SetBuffers:
    clr  R0
    movb @Drive, R0
    jeq  NotPossible
    mov  @FileBlock, R8
    ai   R8, FILE_COUNT
    clr  R3
    vread AT_R8
    movb @VdpReadData, R3
    li   R5, FILE_SIZE
    cb   R0, R3
    jeq  Good
    jle  Fewer
    mov  R0, R6
    ci   R0, 16 << 8
    jh   NotPossible

    ; More files: moves the bytes from the memory's start down to the number of files. 2K must be left below.
    s    R3, R0
    srl  R0, 8
    mpy  R5, R0
    mov  R1, R4
    neg  R4
    mov  @VdpTop, R2
    mov  R2, R0
    s    R1, R0
    ci   R0, $0800
    jlt  NotPossible
    mov  R0, R1

    MoveDown:
    inc  R2
    inc  R0
    vread AT_R2
    movb @VdpReadData, R3
    vwrite AT_R0
    movb R3, @VdpWriteData
    c    R2, R8
    jne  MoveDown
    vwrite AT_R0
    movb R6, @VdpWriteData

    ; Clears the new blocks, so that they are free.
    clr  R6
    s    R0, R2

    ClearNext:
    movb R6, @VdpWriteData
    dec  R2
    jne  ClearNext
    jmp  SetTop

    Fewer:
    vwrite AT_R8
    movb R0, @VdpWriteData

    ; Moves the same bytes up.
    s    R0, R3
    srl  R3, 8
    mpy  R5, R3
    mov  R4, R1
    a    R8, R1
    mov  @VdpTop, R2

    MoveUp:
    vread AT_R8
    movb @VdpReadData, R0
    vwrite AT_R1
    movb R0, @VdpWriteData
    dec  R1
    dec  R8
    c    R8, R2
    jne  MoveUp

    SetTop:
    mov  R1, @VdpTop

    ; Changes the links of the list of memories, up to the card's own.
    mov  R1, R8

    NextMemory:
    inct R8
    bl   @ReadWord
    movb @VdpReadData, R1
    cb   R12, R1
    jeq  Good
    a    R4, R0
    vwrite AT_R8
    movb R0, @VdpWriteData
    mov  R0, R8
    swpb R0
    movb R0, @VdpWriteData
    jmp  NextMemory

    Good:
    clr  @Result
    jmp  Done

    NotPossible:
    seto @Result

    Done:
    b    @ReturnFromCall
.endproc

;; Puts a subprogram's drive and file name in the name buffer.
;;
;; In: R0 = the name's address in VDP RAM; R6 = the drive.
.proc SetName
    clr  @PabAddress
    mov  @Volume, R1
    ai   R1, NAME_BUFFER
    vwrite AT_R1
    movb R6, @VdpWriteData

    ;; Copies a name in VDP RAM.
    ;;
    ;; In: R0 = the name; R1 = the address before the place for it.
    CopyName:
    li   R2, $0A

    Next:
    inc  R1
    vread AT_R0
    movb @VdpReadData, R3
    inc  R0
    vwrite AT_R1
    movb R3, @VdpWriteData
    dec  R2
    jne  Next
    b    *R11
.endproc

;; Gets the parameters of <ReadSubprogram> and <WriteSubprogram>.
;;
;; Out: R0 = the number of sectors, with the condition for it; R4 = the information block, which is on the stack too.
.proc StartFile
    mov  R11, R10
    clr  R6
    movb @Drive, R6
    mov  @Buffer, R0
    bl   @SetName
    movb @Result, R4
    srl  R4, 8
    a    R9, R4
    movb @Reading, R0
    push SAVED_R4
    srl  R0, 8
    b    *R10
.endproc

;; Opens the subprogram's file. The information block's address is on the stack.
;;
;; In: R0 = the number of sectors.
;; Out: R0 = the sectors that the file has; R2 = the number of sectors; R3 = the block's second word; R4 = that word's
;;   address; R7 = the buffer in VDP RAM; R8 = the place of <RECORD_SECTORS>.
.proc OpenForSectors
    push SAVED_R0 | SAVED_R11
    call FindOpenFile::Search
    call OpenFile::TestOpen
    mov  R4, R4
    jeq  Exists
    bl   @Fail
    .dbyt 57344

    Exists:
    bl   @ReadFileWord
    .dbyt 14
    pop  SAVED_R2 | SAVED_R11
    pop  SAVED_R4
    mov  *R4+, R7
    mov  *R4, R3
    b    *R11
.endproc

;; Copies bytes from VDP RAM.
;;
;; In: R2 = how many; R4 = where to; R8 = where from.
.proc ReadBytes
    vread AT_R8

    Next:
    movb @VdpReadData, *R4+
    dec  R2
    jne  Next
    b    *R11
.endproc

;; Copies bytes to VDP RAM. The word after the call is how many, and also what R8 goes up by before.
;;
;; In: R4 = where from; R8 = the address.
.proc WriteBytes
    mov  *R11+, R2
    a    R2, R8
    vwrite AT_R8

    Next:
    movb *R4+, @VdpWriteData
    dec  R2
    jne  Next
    b    *R11
.endproc

;; OPEN for the catalog, a file of INTERNAL, FIXED records for INPUT, with a block that has the drive and a space for a
;; name.
.proc OpenCatalog
    ; The VDP is at the PAB's flags.
    movb @VdpReadData, R0
    andi R0, VARIABLE | MODE | FIXED_INTERNAL
    ci   R0, MODE_INPUT | FIXED_INTERNAL
    jeq  IsInput

    BadAttribute:
    bl   @FailAtOnce
    .dbyt BAD_ATTRIBUTE

    IsInput:
    bl   @ReadPabWord
    .dbyt 4
    srl  R0, 8
    jeq  SetLength
    ci   R0, $26
    jne  BadAttribute

    SetLength:
    li   R0, 38 << 8
    vwrite AT_R8
    movb R0, @VdpWriteData
    clr  R7
    bl   @FindCatalog
    .dbyt NotOpen

    FailFile:
    ; The catalog is open already, or for CLOSE and READ it isn't open.
    bl   @Fail
    .dbyt 57344

    NotOpen:
    mov  R7, R7
    jne  HasBlock
    bl   @FailAtOnce
    .dbyt 32768

    HasBlock:
    vwrite AT_R7
    movb R3, @VdpWriteData
    swpb R3
    movb R3, @VdpWriteData
    b    @ReturnFromCall
.endproc

;; CLOSE for the catalog.
.proc CloseCatalog
    bl   @FindCatalog
    .dbyt OpenCatalog::FailFile
    clr  R0
    vwrite AT_R8
    movb R0, @VdpWriteData
    b    @ReturnFromCall
.endproc

;; READ for the catalog: record 0 has the volume, and the others the files. A record is a name and three numbers, each
;; with its length in front: the type, the sectors, and the record's length. For the volume the last two are the disk's
;; sectors, less the volume information and the index, and the free ones.
.proc ReadCatalog
    bl   @FindCatalog
    .dbyt OpenCatalog::FailFile
    inc  R8
    mov  R8, R5
    bl   @ReadPabWord
    .dbyt 6
    mov  R0, R2
    inc  R2
    vwrite AT_R8
    movb R2, @VdpWriteData
    swpb R2
    movb R2, @VdpWriteData

    ; 127 is the last record.
    sla  R0, 1
    movb R0, R0
    jeq  IsRecord
    bl   @Fail
    .dbyt 40960

    IsRecord:
    seto R2                             ; to read
    mov  R0, R4
    jeq  Volume

    ; Reads the index, and the file's descriptor record.
    li   R4, 1
    call AccessDisk
    mov  R5, R8
    ai   R5, FILE_BUFFER - 1
    dect R0
    a    R0, R8
    bl   @ReadWord
    mov  R0, R4
    jeq  NoFile
    call AccessDisk
    bl   @ReadFileWord
    .dbyt 270
    mov  R0, R6

    ; The sectors, with the descriptor record's.
    inc  R6
    movb @VdpReadData, R3               ; not used
    li   R2, 10 << 8
    movb @VdpReadData, R3               ; the record's length
    srl  R3, 8

    ; The type: 1 is DISPLAY, FIXED, 2 is DISPLAY, VARIABLE, 3 is INTERNAL, FIXED, 4 is INTERNAL, VARIABLE and 5 is a
    ; program. A protected file has it negative.
    dect R8
    vread AT_R8
    movb @VdpReadData, R0
    mov  R0, R7
    andi R0, $0800
    szcb R0, R7
    srl  R7, 8
    inc  R7
    ci   R7, 2
    jne  TestVariable
    ai   R7, 3

    TestVariable:
    ci   R7, 8
    jl   AddSign
    ai   R7, 2 - $81

    AddSign:
    sla  R0, 4
    soc  R0, R7
    jmp  ToRecord

    NoFile:
    clr  R2
    clr  R6
    clr  R3
    clr  R7

    ToRecord:
    jmp  StoreRecord

    Volume:
    ai   R5, FILE_BUFFER - 1
    call AccessDisk
    bl   @ReadFileWord
    .dbyt 266

    ; Two sectors less, for the volume information and the index.
    mov  R0, R6
    dect R6
    bl   @CountFree
    clr  R7
    li   R2, 10 << 8

    StoreRecord:
    ; Writes the record to the PAB's buffer: the name, without the spaces after it, and its length.
    bl   @ReadPabWord
    .dbyt 2
    mov  R0, R8
    inc  R8
    srl  R2, 8
    jeq  StoreLength
    clr  R1

    NextCharacter:
    vread AT_R5
    movb @VdpReadData, R1
    ci   R1, ' ' << 8
    jeq  NameEnded
    vwrite AT_R8
    movb R1, @VdpWriteData
    inc  R5
    inc  R8
    dec  R2
    jne  NextCharacter

    NameEnded:
    neg  R2
    ai   R2, $0A
    swpb R2

    StoreLength:
    vwrite AT_R0
    movb R2, @VdpWriteData
    vwrite AT_R8
    mov  R7, R1
    bl   @WriteNumber
    mov  R6, R1
    bl   @WriteNumber
    mov  R3, R1
    bl   @WriteNumber
    mov  @PabAddress, R8
    ai   R8, 5
    li   R0, 38 << 8
    vwrite AT_R8
    movb R0, @VdpWriteData
    b    @ReturnFromCall
.endproc

;; Counts the free sectors in a bit map.
;;
;; In: R8 = the volume information's <VOLUME_SECTORS>.
;; Out: R3 = the free sectors.
.proc CountFree
    ai   R8, VOLUME_BITMAP - VOLUME_SECTORS
    li   R2, BITMAP_SIZE
    clr  R3
    vread AT_R8

    NextByte:
    movb @VdpReadData, R1

    ; $FF, with no free sector, becomes 0, and 0 becomes 1.
    ai   R1, $0100
    srl  R1, 8
    jeq  ByteDone
    dec  R1
    jne  SomeInUse
    ai   R3, 8
    jmp  ByteDone

    SomeInUse:
    li   R0, 8

    NextBit:
    srl  R1, 1
    joc  TestLast
    inc  R3

    TestLast:
    dec  R0
    jne  NextBit

    ByteDone:
    dec  R2
    jne  NextByte
    b    *R11
.endproc

;; Finds the drive's open catalog, whose block it makes the open file. The word after the call is where to go if it
;; isn't open.
;;
;; In: R6 = the drive.
;; Out: R8 = the catalog's name in the block; R7 = when it isn't open, the byte before a free block, if there is one.
.proc FindCatalog
    mov  *R11+, R10
    mov  R11, R5
    mov  @FileBlock, R8
    ai   R8, FILE_COUNT
    vread AT_R8
    movb @VdpReadData, R2
    sra  R2, 8
    ai   R8, FIRST_FILE + FILE_DRIVE - FILE_COUNT
    li   R3, ' '
    movb R6, R3

    NextFile:
    bl   @ReadWord
    c    R3, R0
    jeq  Found
    andi R0, $FF
    jne  InUse
    mov  R8, R7

    InUse:
    ai   R8, FILE_SIZE
    dec  R2
    jne  NextFile
    b    *R10

    Found:
    inc  R8
    mov  R8, @FileBlock
    b    *R5
.endproc

;; Writes a number in TI BASIC's form at the VDP's address, after its length: the exponent and the digits to base 100.
;;
;; In: R1 = the number, up to 9,999, with the high bit set for a negative one.
.proc WriteNumber
    li   R2, 8 << 8
    movb R2, @VdpWriteData
    mov  R1, R5
    andi R1, $7FFF
    ci   R1, $64
    jl   NoSign

    ; Two digits: the first is the hundreds.
    clr  R0
    li   R4, $64
    div  R4, R0
    ori  R0, $4100
    jmp  TestSign

    NoSign:
    mov  R1, R0
    jeq  Zero
    ori  R0, $4000

    Zero:
    clr  R1

    TestSign:
    mov  R5, R5
    jlt  Negative
    jmp  Store

    Negative:
    neg  R0

    Store:
    movb R0, @VdpWriteData
    swpb R0
    movb R0, @VdpWriteData
    swpb R1
    movb R1, @VdpWriteData
    li   R2, 5

    NextZero:
    movb R2, @VdpWriteData
    dec  R2
    jne  NextZero
    b    *R11
.endproc

;; Calls the routine in the word after the call, with the return address on the stack.
.proc Call
    dect @Stack
    mov  @Stack, R10
    vwrite AT_R10
    mov  *R11+, R10
    movb @GplWs+$17, @VdpWriteData
    nop
    movb R11, @VdpWriteData
    b    *R10
.endproc

;; Returns from a routine that `call` called.
.proc ReturnFromCall
    mov  @Stack, R11
    vread AT_R11
    movb @VdpReadData, @GplWs+$17
    inct @Stack
    movb @VdpReadData, R11
    b    *R11
.endproc

;; Does what the word after the `blwp` asks, for <push>, <pop>, <vread> and <vwrite>. The last two bits are the routine
;; in <VdpServices>. The others are the registers to push or pop, from R0 in the highest to R11, or the offset in the
;; caller's workspace of the register with the address.
;;
;; In: R12 = the stack; R13 = the caller's workspace.
.proc VdpService
    mov  R13, R10
    mov  *R14+, R8
    mov  R8, R9
    srl  R9, 4
    andi R8, 3
    a    R8, R8

    ; The caller's R15.
    mov  @30(R13), R11
    mov  @VdpServices(R8), R8
    b    *R8
.endproc

;; The routines of <VdpService>.
VdpServices:
    .dbyt Push                          ; 0
    .dbyt Pop                           ; 1
    .dbyt SetReadAddress                ; 2
    .dbyt SetWriteAddress               ; 3

.proc Push
    ai   R10, 11 * 2
    jmp  Next

    Skip:
    dect R10

    Next:
    srl  R9, 1
    jnc  Skip
    dect R12
    movb @Stack+1, *R11
    ori  R12, $4000
    movb R12, *R11
    mov  *R10, R8
    movb @ServiceWs + 2 * 8 + 1, @VdpWriteData
    nop
    movb R8, @VdpWriteData
    mov  R9, R9
    jne  Skip
    rtwp
.endproc

.proc Pop
    sla  R9, 4
    jmp  Next

    Skip:
    inct R10

    Next:
    sla  R9, 1
    jnc  Skip
    movb @Stack+1, *R11
    andi R12, VDP_ADDRESS
    movb R12, *R11
    inct R12
    movb @VdpReadData, R8
    swpb R8
    movb @VdpReadData, R8
    mov  R8, *R10+
    mov  R9, R9
    jne  Next
    rtwp
.endproc

.proc SetWriteAddress
    a    R13, R9
    mov  *R9, R8
    movb @ServiceWs + 2 * 8 + 1, *R11
    ori  R8, VDP_WRITE
    movb R8, *R11
    rtwp
.endproc

.proc SetReadAddress
    a    R13, R9
    mov  *R9, R8
    movb @ServiceWs + 2 * 8 + 1, *R11
    andi R8, VDP_ADDRESS
    movb R8, *R11
    rtwp
.endproc

.proc RunFailed
    b    @RunError
.endproc

;; Loads and runs a program in the format of memory images, for CALL RUN. Each file starts with three words: not 0 when
;; another file follows, whose name has the next character at its end; the length; and the address. The program starts
;; at the first file's address, with the screen as Editor/Assembler leaves it.
;;
;; In: ImageNameEnd = the last character of the file's name in VDP RAM, in a PAB that starts at a multiple of 256 and
;;   $20.
.proc RunProgram
    ; Turns the screen off: the VDP's register 1.
    li   R0, $8081
    movb R0, *R15
    swpb R0

    ; The device must be DSK1 to DSK4.
    movb R0, *R15
    mov  @ImageNameEnd, R0
    andi R0, $FF00
    ai   R0, (STATEMENT_TEXT & $FF) + PAB_NAME
    bl   @SetVdpRead
    clr  @ProgramStart
    li   R0, 3
    li   R1, DeviceName

    Compare:
    cb   @VDP_READ_DATA(R15), *R1+
    jne  RunFailed
    dec  R0
    jne  Compare
    movb @VDP_READ_DATA(R15), R1
    ai   R1, -('1' << 8)
    srl  R1, 8
    a    R1, R1
    ci   R1, 3 * 2
    jh   RunFailed
    mov  @DriveRoutines(R1), @DriveRoutine

    NextFile:
    ; Loads the file. The device's routine returns after the next word, when it knows the name.
    li   R0, 4
    mov  R0, @PabAddress
    mov  @ImageNameEnd, R0
    andi R0, $FF00
    ai   R0, (STATEMENT_TEXT & $FF) + PAB_NAME + 4
    mov  R0, @FileBlock
    mov  @DriveRoutine, R9
    bl   *R9
    nop
    bl   @TestPab

    ; The first six bytes go to <FileMore>, <FileLength> and <FileAddress>.
    li   R0, FILE_COPY
    bl   @SetVdpRead
    li   R1, 6
    li   R2, FileMore

    NextOfHeader:
    movb @VDP_READ_DATA(R15), *R2+
    dec  R1
    jne  NextOfHeader

    ; The program's start.
.if CORCOMP == 1986
    mov  @ProgramStart, @ProgramStart
.else
    mov  @ProgramStart, R0
.endif
    jne  HasStart
    mov  @FileAddress, @ProgramStart

    HasStart:
    mov  @FileLength, R1
    mov  @FileAddress, R2

    CopyNext:
    movb @VDP_READ_DATA(R15), *R2+
    dec  R1
    jne  CopyNext
.if CORCOMP == 1986
    mov  @FileMore, @FileMore
.else
    mov  @FileMore, R0
.endif
    jeq  Loaded

    ; The next file's name.
    mov  @ImageNameEnd, R0
    bl   @SetVdpRead
    movb @VDP_READ_DATA(R15), R1
    ai   R1, $0100
    bl   @SetVdpWrite
    movb R1, @VDP_WRITE_DATA(R15)
    jmp  NextFile

    Loaded:
    ; The screen: clears the names, the sprites and the characters.
    clr  R0
    bl   @SetVdpWrite
    li   R1, $1000

    ClearNext:
    clr  @VDP_WRITE_DATA(R15)
    dec  R1
    jne  ClearNext

    ; The colors. $F3 is in the low half of R0, so that the byte is 0, and all is transparent.
    li   R0, COLOR_TABLE
    bl   @SetVdpWrite
    li   R0, $F3
    li   R1, $20

    NextColor:
    movb R0, @VDP_WRITE_DATA(R15)
    dec  R1
    jne  NextColor

    ; The cursor's last seven lines. The address is in R1, but <SetVdpWrite> takes R0, which is still $00F3.
    li   R1, CHARACTER_TABLE + $1F * 8 + 1
    bl   @SetVdpWrite
    li   R1, $7F00
    li   R2, 7

    NextLine:
    movb R1, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  NextLine

    ; The capital letters and the small ones, from the console's GROM.
    li   R0, CHARACTER_TABLE + ' ' * 8
    mov  R0, @Float
    bl   @CallGpl
    .dbyt LOAD_CAPITALS
    li   R0, CHARACTER_TABLE + '`' * 8
    mov  R0, @Float
    bl   @CallGpl
    .dbyt LOAD_SMALL_LETTERS
    li   R0, VdpRegisters
    li   R1, 8 * 2

    NextRegister:
    movb *R0+, *R15
    dec  R1
    jne  NextRegister
    li   R0, $E0 << 8
    movb R0, @VdpModeCopy

    ; Starts the program from the scratchpad, with the card off.
    li   R0, StartCode
    li   R1, (RunError - StartWithoutCard) / 2
    li   R2, StartWithoutCard

    CopyStart:
    mov  *R2+, *R0+
    dec  R1
    jne  CopyStart
    li   R12, CARD_CRU
    b    @StartCode
.endproc

;; Starts the program. It runs at <StartCode>.
.proc StartWithoutCard
    sbz  CARD
    mov  @ProgramStart, R9
    b    *R9
.endproc

;; Ends CALL RUN after an error. When a part of the program is in memory already, only a reset is possible.
.proc RunError
.if CORCOMP == 1986
    mov  @ProgramStart, @ProgramStart
.else
    mov  @ProgramStart, R0
.endif
    jeq  ResetConsole::NothingLoaded
    li   R0, ResetConsole
    li   R1, Pad
    li   R2, 3

    CopyNext:
    mov  *R0+, *R1+
    dec  R2
    jne  CopyNext
    b    @ProgramStart
.endproc

;; Turns the card off and resets the console. It runs in the scratchpad.
.proc ResetConsole
    sbz  CARD
    blwp @$0000

    NothingLoaded:
.if CORCOMP == 1986
    li   R0, $81
    movb @VdpModeCopy, R0
    movb R0, *R15
    swpb R0
    movb R0, *R15
    li   R12, CARD_CRU
.else
    movb @VdpModeCopy, *R15
    nop
    movb @VdpRegisters+3, *R15          ; $81
    li   R12, CARD_CRU
.endif
    mov  @CallerReturn, R9
    b    *R9
.endproc

DeviceName:
    .byte "DSK "

GplReturnAddress:
    .dbyt AfterGpl

GplReturnGrom:
    .dbyt GROM_XML

;; Calls a routine in the console's GROM. The return address in GROM is that of an instruction `XML`, whose routine is
;; the one that <XmlEntry> has.
;;
;; The word after the call is the routine's address.
.proc CallGpl
    mov  R11, @GplCaller
    mov  @ConsolePushGrom, R4
    mov  *R11+, R6
    mov  @XmlEntry, @XmlEntryCopy

    ; The console's routine puts the GROM address on GPL's stack.
.if CORCOMP == 1986
    mov  @GplReturnAddress, @XmlEntry   ; $5EBA
.else
    mov  @GplReturnAddress, @XmlEntry   ; $5E64
.endif
    bl   *R4
    mov  @GplReturnGrom, @Pad + 2(R4) ; $176C
    inct @GplStack-1
    b    @ConsoleGpl
.endproc

;; The routine of the instruction `XML` at `GROM_XML`.
.proc AfterGpl
    mov  @ConsolePopGrom, R4
    bl   *R4
    mov  @XmlEntryCopy, @XmlEntry
    mov  @GplCaller, R11
    b    *R11
.endproc

;; The routines of DSK1 to DSK4.
DriveRoutines:
    .dbyt Device::Drive1
    .dbyt Device::Drive2
    .dbyt Device::Drive3
    .dbyt Device::Drive4

;; The VDP's registers, each with its number: the value, and the number with $80.
VdpRegisters:
    .byte $00, $80
    .byte $E0, $81
    .byte $00, $82
    .byte $0E, $83
    .byte $01, $84
    .byte $06, $85
    .byte $00, $86
    .byte $F3, $87

;; Sets the VDP to write to the address in R0.
.proc SetVdpWrite
    movb @GplWs+1, *R15
    ori  R0, VDP_WRITE
    movb R0, *R15
    andi R0, VDP_ADDRESS
    b    *R11
.endproc

;; Sets the VDP to read from the address in R0.
.proc SetVdpRead
    movb @GplWs+1, *R15
    andi R0, VDP_ADDRESS
    movb R0, *R15
    b    *R11
.endproc

;; Returns if there is no error in the PAB, and ends CALL RUN if there is one.
.proc TestPab
    mov  R11, R3
    mov  @ImageNameEnd, R0
    andi R0, $FF00
    ai   R0, (STATEMENT_TEXT & $FF) + PAB_FLAGS
    bl   @SetVdpRead
    movb @VDP_READ_DATA(R15), R1
    srl  R1, 13
    jeq  NoError
    b    @RunFailed

    NoError:
    b    *R3
.endproc

.if CORCOMP == 1986

Date:
    .byte "231086"                      ; nothing reads it

Fill:
    .res 78, $FF
.else

DateAndName:
    .byte "170489MTR", 0                ; nothing reads it

Fill:
    .res $98, $FF
.endif

;; Goes to a routine in the second bank. The same instructions are at this place in both banks.
;;
;; In: R1 = the routine's place in <RoutineTable>; R12 = the card's CRU address.
.proc ToSecondBank
    sbo  BANK
    mov  @RoutineTable(R1), R1
    b    *R1
.endproc

;; The end of the second bank's code to get back here.
.proc ReturnInFirstBank
    sbz  BANK
    b    *R11
.endproc

.if CORCOMP == 1989

;; Two words, and two more that would make up a checksum. No code reads them.
Checksums:
    .dbyt $0009, $F429, $00F4, $4C21
.endif

Fill2:
    .res $80, $FF

    ; The second bank, for the sectors and the CALL statements.
    secondBank

.if CORCOMP == 1986

;; The card's RAM, of four bits in the high half of each byte.
CardRam:
    .res 126, $FF
    .dbyt $1000
.else

;; The card's RAM, of four bits in the high half of each byte.
CardRam:
    .res 128, $FF
.endif

.if CORCOMP == 1986
    .include "Ti99CorCompSectors1986.asm"
.else
    .include "Ti99CorCompSectors.asm"
.endif

;; The kinds of copies for a string, the places in <TextRoutines>.
KindToVideo:
    .byte 0

KindToRam:
    .byte ToRamEntry - TextRoutines

KindFromVideo:
    .byte FromVideoEntry - TextRoutines

KindFromRam:
    .byte FromRamEntry - TextRoutines
.if CORCOMP == 1986
    .byte $7D, $77                      ; nothing reads it
.endif

;; CALL MOVEM(type,from,to,bytes;...): copies memory. The types are 1 for VDP RAM to VDP RAM, 2 from VDP RAM to the
;; processor's memory, 3 the other way, and 4 in the processor's memory.
;;
;; In: BasicPointer = the address of the name's length, before the name.
;; Entry: Linked = after `CALL LINK("MOVEM")`, with R8 the address after LINK's closing parenthesis
.proc MoveMemory
    mov  @BasicPointer, R8
    ai   R8, 5 + 1
    inct R11

    Linked:
    mov  R11, @CallReturn
    bl   @GetToken
    movb R1, R1
    jeq  EndMove::Bad

    Next:
    bl   @GetNumberArgument
    movb @Float+1, @TextKind
    bl   @GetToken
    ci   R1, COMMA << 8
    jne  EndMove::Bad
    bl   @GetNumberArgument
    mov  @Float, @TextAddress
    bl   @GetToken
    ci   R1, COMMA << 8
    jne  EndMove::Bad
    bl   @GetNumberArgument
    mov  @Float, @MemoryAddress
    bl   @GetToken
    ci   R1, COMMA << 8
    jne  EndMove::Bad
    bl   @GetNumberArgument
    mov  @Float, R5
    clr  R1
    movb @TextKind, R1
    jeq  EndMove::Bad

    ; The type, and its routine.
    swpb R1
    ci   R1, 4
    jh   EndMove::Bad
    sla  R1, 1
    mov  @MoveRoutines-2(R1), R1
    b    *R1
.endproc

MoveRoutines:
    .dbyt VideoToVideo                  ; 1
    .dbyt VideoToRam                    ; 2
    .dbyt RamToVideo                    ; 3
    .dbyt RamToRam                      ; 4

.proc EndMove

    Copied:
    bl   @GetToken
    ci   R1, SEMICOLON << 8
    jeq  MoveMemory::Next
    ci   R1, CLOSING << 8
    jne  Bad

.if CORCOMP == 1986
    Done:
    mov  R8, @BasicPointer
    szcb @BasicToken, @BasicToken
    mov  @CallReturn, R11
    b    @LeaveStatement
.else
    b    @EndStatement
.endif

    Bad:
    b    @FailStatement::Fail
.endproc

.proc VideoToVideo
    mov  @TextAddress, R2
    mov  @MemoryAddress, R3
    dec  R3

    CopyByte:
    movb @GplWs+5, *R15
    inc  R3
    movb R2, *R15
    inc  R2
    movb @VDP_READ_DATA(R15), R1
    nop
    movb @GplWs+7, *R15
    ori  R3, VDP_WRITE
    movb R3, *R15
    ai   R3, -VDP_WRITE & $FFFF
    movb R1, @VDP_WRITE_DATA(R15)
    dec  R5
    jne  CopyByte
    jmp  EndMove
.endproc

.proc VideoToRam
    mov  @TextAddress, R0
    mov  @MemoryAddress, R3
    bl   @SetVideoRead
    ai   R15, VdpReadData - VdpWriteAddress

    CopyByte:
    movb *R15, *R3+
    dec  R5
    jne  CopyByte
    ai   R15, VdpWriteAddress - VdpReadData
    jmp  EndMove
.endproc

;; Copies from the processor's memory to VDP RAM. The loop runs in the scratchpad.
.proc RamToVideo
    mov  @TextAddress, R2
    mov  @MemoryAddress, R0
    bl   @SetVideoWrite
    li   R3, PadCopy
    li   R4, PadLoop
    mov  *R3+, *R4+
    mov  *R3+, *R4+
    mov  *R3+, *R4+
    mov  *R3+, *R4+
    mov  *R3, *R4
.if CORCOMP == 1986
    ai   R15, -2
.else
    dect R15
.endif
    b    @PadLoop

    Return:
.if CORCOMP == 1986
    ai   R15, 2
.else
    inct R15
.endif
    jmp  EndMove
.endproc

.proc PadCopy
    movb *R2+, *R15
    dec  R5
    jne  PadCopy

    ; To the end, by its address.
    b    @RamToVideo::Return
.endproc

.proc RamToRam
    mov  @TextAddress, R2
    mov  @MemoryAddress, R3

    CopyWord:
    mov  *R2+, *R3+
    dect R5
    jgt  CopyWord
    jmp  EndMove
.endproc

;; CALL MPEEK(address,offset,variable,...;...): reads the processor's memory. A numeric variable gets a byte. A string
;; variable gets as many bytes as it is long, and the offset is added to each.
;;
;; In: BasicPointer = the address of the name's length, before the name.
;; Entry: Linked = after `CALL LINK("MPEEK")`, with R8 the address after LINK's closing parenthesis
.proc PeekMemory
.if CORCOMP == 1986
    inct R11
.endif
    mov  @BasicPointer, R8
    ai   R8, 5 + 1
.if CORCOMP == 1989
    inct R11
.endif

    Linked:
    mov  R11, @CallReturn
    movb @KindFromRam, @TextKind        ; $06
    bl   @GetToken
    movb R1, R1
    jeq  Bad

    Next:
    bl   @GetNumberArgument
    mov  @Float, @MemoryAddress
    bl   @GetToken
    ci   R1, COMMA << 8
    jne  Bad
    bl   @GetNumberArgument
    movb @Float+1, @Bias

    NextVariable:
    bl   @GetToken
    ci   R1, COMMA << 8
    jeq  GetByte
    ci   R1, SEMICOLON << 8
    jeq  Next
    ci   R1, CLOSING << 8
    jeq  Done
    jmp  Bad

    GetByte:
    mov  @MemoryAddress, R1
    movb *R1, R1
    srl  R1, 8
    mov  R1, @Float
    bl   @StoreArgument
    movb @StatementFlags, R1
    coc  @IsText, R1                    ; $0200
    jeq  WasText
    inc  @MemoryAddress
    jmp  NextVariable

    WasText:
    movb @TextLength, R1
    srl  R1, 8
    a    R1, @MemoryAddress
    jmp  NextVariable

    Done:
.if CORCOMP == 1986
    mov  R8, @BasicPointer
    szcb @BasicToken, @BasicToken
    mov  @CallReturn, R11
    b    @LeaveStatement
.else
    b    @EndStatement
.endif

    Bad:
    b    @FailStatement::Fail
.endproc

;; CALL VPEEK(address,offset,variable,...;...): reads VDP RAM, as <PeekMemory> does.
;; Entry: Linked = after `CALL LINK("VPEEK")`, with R8 the address after LINK's closing parenthesis
.proc PeekVideo
    mov  @BasicPointer, R8
    ai   R8, 5 + 1
    inct R11

    Linked:
    mov  R11, @CallReturn
    movb @KindFromVideo, @TextKind      ; $04
    bl   @GetToken
    movb R1, R1
    jeq  Bad

    Next:
    bl   @GetNumberArgument
    mov  @Float, @MemoryAddress
    bl   @GetToken
    ci   R1, COMMA << 8
    jne  Bad
    bl   @GetNumberArgument
    movb @Float+1, @Bias

    NextVariable:
    bl   @GetToken
    ci   R1, COMMA << 8
    jeq  GetByte
    ci   R1, SEMICOLON << 8
    jeq  Next
    ci   R1, CLOSING << 8
    jeq  Done
    jmp  Bad

    GetByte:
    mov  @MemoryAddress, R0
    bl   @SetVideoRead
    movb @VDP_READ_DATA(R15), R1
    srl  R1, 8
    mov  R1, @Float
    bl   @StoreArgument
    movb @StatementFlags, R1
    coc  @IsText, R1                    ; $0200
    jeq  WasText
    inc  @MemoryAddress
    jmp  NextVariable

    WasText:
    movb @TextLength, R1
    srl  R1, 8
    a    R1, @MemoryAddress
    jmp  NextVariable

    Done:
.if CORCOMP == 1986
    mov  R8, @BasicPointer
    szcb @BasicToken, @BasicToken
    mov  @CallReturn, R11
    b    @LeaveStatement
.else
    b    @EndStatement
.endif

    Bad:
    b    @FailStatement::Fail
.endproc

;; CALL MPOKE(address,offset,value,...;...): writes to the processor's memory. A number is a byte, and a string's bytes
;; get the offset added.
;; Entry: Linked = after `CALL LINK("MPOKE")`, with R8 the address after LINK's closing parenthesis
.proc PokeMemory
    mov  @BasicPointer, R8
    ai   R8, 5 + 1
    inct R11

    Linked:
    mov  R11, @CallReturn
    movb @KindToRam, @TextKind          ; $02
    bl   @GetToken
    movb R1, R1
    jeq  Bad

    Next:
    bl   @GetNumberArgument
    mov  @Float, @MemoryAddress
    bl   @GetToken
    ci   R1, COMMA << 8
    jne  Bad
    bl   @GetNumberArgument
    movb @Float+1, @Bias

    NextValue:
    bl   @GetToken
    ci   R1, COMMA << 8
    jeq  PutByte
    ci   R1, SEMICOLON << 8
    jeq  Next
    ci   R1, CLOSING << 8
    jeq  Done
    jmp  Bad

    PutByte:
    bl   @GetArgument
    movb @StatementFlags, R1
    coc  @IsText, R1                    ; $0200
    jeq  WasText
    mov  @MemoryAddress, R1
    movb @Float+1, *R1
    inc  @MemoryAddress
    jmp  NextValue

    WasText:
    movb @TextLength, R1
    srl  R1, 8
    a    R1, @MemoryAddress
    jmp  NextValue

    Done:
.if CORCOMP == 1986
    mov  R8, @BasicPointer
    szcb @BasicToken, @BasicToken
    mov  @CallReturn, R11
    b    @LeaveStatement
.else
    b    @EndStatement
.endif

    Bad:
    b    @FailStatement::Fail
.endproc

;; CALL VPOKE(address,offset,value,...;...): writes to VDP RAM, as <PokeMemory> does.
;; Entry: Linked = after `CALL LINK("VPOKE")`, with R8 the address after LINK's closing parenthesis
.proc PokeVideo
    mov  @BasicPointer, R8
    ai   R8, 5 + 1
    inct R11

    Linked:
    mov  R11, @CallReturn
    movb @KindToVideo, @TextKind        ; $00
    bl   @GetToken
    movb R1, R1
    jeq  Bad

    Next:
    bl   @GetNumberArgument
    mov  @Float, @MemoryAddress
    bl   @GetToken
    ci   R1, COMMA << 8
    jne  Bad
    bl   @GetNumberArgument
    movb @Float+1, @Bias

    NextValue:
    bl   @GetToken
    ci   R1, COMMA << 8
    jeq  PutByte
    ci   R1, SEMICOLON << 8
    jeq  Next
    ci   R1, CLOSING << 8
    jeq  Done
    jmp  Bad

    PutByte:
    bl   @GetArgument
    movb @StatementFlags, R1
    coc  @IsText, R1                    ; $0200
    jeq  WasText
    mov  @MemoryAddress, R0
    bl   @SetVideoWrite
    movb @Float+1, @VDP_WRITE_DATA(R15)
    inc  @MemoryAddress
    jmp  NextValue

    WasText:
    movb @TextLength, R1
    srl  R1, 8
    a    R1, @MemoryAddress
    jmp  NextValue

    Done:
.if CORCOMP == 1986
    mov  R8, @BasicPointer
    szcb @BasicToken, @BasicToken
    mov  @CallReturn, R11
    b    @LeaveStatement
.else
    b    @EndStatement
.endif

    Bad:
    b    @FailStatement::Fail
.endproc

;; CALL WRTRG(register,value;...): writes to a register of the VDP.
;; Entry: Linked = after `CALL LINK("WRTRG")`, with R8 the address after LINK's closing parenthesis
.proc WriteRegister2
    mov  @BasicPointer, R8
    ai   R8, 5 + 1
    inct R11

    Linked:
    mov  R11, @CallReturn
    bl   @GetToken
    movb R1, R1
    jeq  Bad

    Next:
    bl   @GetNumberArgument
    mov  @Float, @TextAddress
    bl   @GetToken
    ci   R1, COMMA << 8
    jne  Bad
    bl   @GetNumberArgument
.if CORCOMP == 1989
    movb @Float+1, *R15
.endif
    movb @TextAddress+1, R0
    andi R0, $0700
    ori  R0, $8000
.if CORCOMP == 1986
    mov  @Float, R2
    andi R2, $FF
    soc  R2, R0
    movb @GplWs+1, *R15
.endif
    movb R0, *R15
    bl   @GetToken
    ci   R1, SEMICOLON << 8
    jeq  Next
    ci   R1, CLOSING << 8
    jne  Bad

.if CORCOMP == 1986
    Done:
    mov  R8, @BasicPointer
    szcb @BasicToken, @BasicToken
    mov  @CallReturn, R11
    b    @LeaveStatement
.else
    b    @EndStatement
.endif

    Bad:
    b    @FailStatement::Fail
.endproc

;; CALL EXEC(address;...): runs code in the machine's language, which returns to R11.
;; Entry: Linked = after `CALL LINK("EXEC")`, with R8 the address after LINK's closing parenthesis
.proc ExecuteCode
    mov  @BasicPointer, R8
    ai   R8, 4 + 1
    inct R11

    Linked:
    mov  R11, @CallReturn
    bl   @GetToken
    movb R1, R1
    jeq  Bad

    Next:
    bl   @GetNumberArgument
    mov  @Float, R1
    bl   *R1
    bl   @GetToken
    ci   R1, SEMICOLON << 8
    jeq  Next
    ci   R1, CLOSING << 8
    jne  Bad

.if CORCOMP == 1986
    Done:
    szcb @BasicToken, @BasicToken
    mov  R8, @BasicPointer
    mov  @CallReturn, R11
    b    @LeaveStatement
.else
    b    @EndStatement
.endif

    Bad:
    b    @FailStatement::Fail
.endproc

.if CORCOMP == 1986

;; Turns the second bank off, and returns. <LeaveStatement> copies it to the scratchpad.
.proc BankOff
    sbz  BANK
    b    *R11
.endproc

;; Ends a statement, with the first bank on.
;;
;; In: R11 = the return address; R8 = the end of the statement for a program that isn't in GROM, already in
;;   <BasicPointer>.
.proc LeaveStatement
    li   R12, CARD_CRU
    mov  @BankOff, @CallReturn          ; $1E0B
    mov  @BankOff+2, @FirstReturn       ; $045B

    ; For a program in GROM: the GROM address as it was, and the statement's end.
    movb @HighMemoryTop, @HighMemoryTop
    jne  Done
    movb @GromEnd, @GromEnd
    jeq  Done
    movb @GromAddress, @GROM_WRITE_ADDRESS(R13)
    swpb @GromAddress
    movb @GromAddress, @GROM_WRITE_ADDRESS(R13)
    mov  @GromEnd, @BasicPointer

    Done:
    b    @CallReturn
.endproc
.endif

;; Ends a statement with an error: <BasicToken> is not 0 but $07, the first byte of the instruction here.
;; Entry: Fail = the end with an error
.proc FailStatement
    seto R0

    Fail:
.if CORCOMP == 1986
    mov  R8, @BasicPointer
    movb @FailStatement, @BasicToken    ; $07
    mov  @CallReturn, R11

    Done:
    b    @LeaveStatement
.else
    movb @FailStatement, @BasicToken    ; $07
    jmp  EndStatement::Leave
.endif
.endproc

.if CORCOMP == 1989

;; Ends a statement.
;; Entry: Leave = with <BasicToken> as it is
;; Entry: Return = with <CallReturn> as it is, and the return address in R11
.proc EndStatement
    sb   @BasicToken, @BasicToken

    Leave:
    mov  @CallReturn, R11

    Return:
    li   R12, CARD_CRU
    mov  R8, @BasicPointer

    ; For a program in GROM: the GROM address as it was, and the statement's end. But this version takes only the high
    ; byte of that: the low one is what R0 had.
    movb @HighMemoryTop, R0
    jne  Done
    movb @GromEnd, R0
    jeq  Done
    movb @GromAddress, @GROM_WRITE_ADDRESS(R13)
    swpb @GromAddress
    movb @GromAddress, @GROM_WRITE_ADDRESS(R13)
    mov  R0, @BasicPointer

    Done:
    b    @ToFirstBank
.endproc
.endif

;; Gets the program's next byte, from VDP RAM, or from the memory expansion for an address from $8000 on.
;;
;; In: R8 = its address.
;; Out: R1 = the byte, in the high half; R8 = the next byte's address.
.proc GetToken
    mov  R8, R0
    inc  R8
    jlt  PeekToken::FromRam
    jmp  PeekToken::FromVideo
.endproc

;; Gets the program's next byte without stepping the address.
;;
;; In: R8 = its address.
;; Out: R1 = the byte, in the high half.
.proc PeekToken
    mov  R8, R0
    jlt  FromRam

    FromVideo:
    movb @GplWs+1, *R15
    clr  R1
    movb R0, *R15
    nop
    movb @VDP_READ_DATA(R15), R1
    b    *R11

    FromRam:
    clr  R1
    movb *R0, R1
    b    *R11
.endproc

;; The bits of <StatementFlags>: the variable gets the value, and the argument is a string.
ToStore:
    .dbyt $0100

IsText:
    .dbyt $0200
.if CORCOMP == 1986
    .dbyt $0400                         ; nothing reads it
.endif

;; Finds a variable in the symbol table, or ends the statement with an error.
;;
;; In: R5 = the kind of the variable, in the high half; NameText = the name after its length.
;; Out: R3 = its entry's address in VDP RAM.
.proc FindVariable
    mov  R11, @InnerReturn
    mov  @BasicSymbols, R3

    Next:
    mov  R3, R0
    bl   @SetVideoRead

    ; An entry has the kind, the name's length, the next entry's address, the name's address, and the value or its
    ; place.
    cb   @VDP_READ_DATA(R15), R5
    jeq  SameKind
    movb @VDP_READ_DATA(R15), R0
    jmp  GetLink

    SameKind:
    cb   @NameText, @VDP_READ_DATA(R15)
    jeq  SameLength

    GetLink:
    bl   @ReadVideoWord
    mov  R1, R3
    jeq  NotFound
    jmp  Next

    SameLength:
    bl   @ReadVideoWord
    mov  R1, R4
    bl   @ReadVideoWord
    mov  R1, R0
    bl   @SetVideoRead
    li   R2, NameText
    movb *R2+, R1
    srl  R1, 8

    Compare:
    cb   @VDP_READ_DATA(R15), *R2+
    jeq  SameCharacter
    mov  R4, R3
    jeq  NotFound
    jmp  Next

    SameCharacter:
    dec  R1
    jne  Compare
    mov  @InnerReturn, R11
    b    *R11

    NotFound:
    b    @FailStatement::Fail
.endproc

.if CORCOMP == 1986

Powers:
    .dbyt 1
    .dbyt 10
    .dbyt 100
    .dbyt 1000
    .dbyt 10000
.else

;; The powers of 10, for <GetDecimal>.
Powers:
    .dbyt 1
    .dbyt 10
    .dbyt 100
    .dbyt 1000
    .dbyt 10000
.endif

FromDigit:
    .byte -'0' & $FF

LastDigit:
    .byte 9

;; Makes an integer of a number in the program's text.
;;
;; In: NameText = the digits after their number.
;; Out: Float = the integer.
.proc GetDecimal
    li   R3, NameText
    movb *R3+, R2
    srl  R2, 8
    ci   R2, 5
    jh   Bad
    mov  R2, R5

    NextDigit:
    ab   @FromDigit, *R3                ; $D0
    cb   *R3+, @LastDigit               ; $09
    jh   Bad
    dec  R2
    jne  NextDigit
    li   R3, NameText + 1
    sla  R5, 1
    clr  R4
    clr  R0

    AddDigit:
    mov  @Powers-2(R5), R1
    movb *R3+, @GplWs+1
    mpy  R0, R1
    a    R2, R4
    dect R5
    jne  AddDigit
    mov  R4, @Float
    b    *R11

    Bad:
    b    @FailStatement::Fail
.endproc

;; Makes a byte a number of TI BASIC, with the exponent of 100 and $40, and the digits of 100.
;;
;; In: Float = the byte, in the low half.
;; Out: Float = the number.
.proc MakeFloat
    li   R3, Float
    mov  *R3, R1
    andi R1, $FF
.if CORCOMP == 1986
    jne  NotZero
    clr  *R3+
    clr  *R3
    jmp  Return

    NotZero:
.else
    jeq  ClearLast
.endif
    ci   R1, 99
    jgt  Hundreds
    ai   R1, $4000
    mov  R1, *R3+
    clr  *R3+
    jmp  ClearRest

    Hundreds:
    ci   R1, 199
    jgt  TwoHundreds
    ai   R1, -100
    li   R2, $4101
    jmp  HasHundreds

    TwoHundreds:
    ai   R1, -200
    li   R2, $4102

    HasHundreds:
    mov  R2, *R3+
    swpb R1
    mov  R1, *R3+

    ClearRest:
    clr  *R3+

    ClearLast:
    clr  *R3

.if CORCOMP == 1986
    Return:
.endif
    b    *R11
.endproc

Hundred:
    .dbyt 100
    .dbyt 10000

;; Makes a number of TI BASIC an integer, if it isn't negative and at most 65535. A larger one loses its high bits.
;;
;; In: Float = the number.
;; Out: Float = the integer.
.proc GetInteger
    clr  R0
    clr  R5
    clr  R4
    li   R3, Float
    movb *R3+, R4
    jeq  Done
    ci   R4, $4000
    jl   Bad
    ci   R4, $4200
    jh   Bad
    andi R4, $0300
    jeq  OneDigit
    ci   R4, $0200
    jl   TwoDigits
    movb *R3+, @GplWs+1
    mpy  @Hundred+2, R0                 ; $2710
    a    R1, R5

    TwoDigits:
    movb *R3+, @GplWs+1
    mpy  @Hundred, R0                   ; $0064
    a    R1, R5

    OneDigit:
    movb *R3+, @GplWs+1
    a    R0, R5
    mov  R5, @Float

    Done:
    b    *R11

    Bad:
    b    @FailStatement::Fail
.endproc

;; Copies a name or a number of the program's text to <NameText>, up to the next token.
;;
;; In: R8 = its address.
;; Out: R1 = the token, in the high half; R3 = the length, in the high half; R8 = the token's address.
.proc GetName
    mov  R11, @InnerReturn
    clr  R1
    clr  R3
    mov  R8, R0
    jlt  FromRam
    bl   @SetVideoRead

    NextFromVideo:
    movb @VDP_READ_DATA(R15), R1
    inc  R3
    ci   R3, 15 + 1
    jh   Bad
    ci   R1, COMMA << 8
    jl   IsCharacter
    ci   R1, OPENING << 8
    jle  Ended
    jmp  Bad

    IsCharacter:
    movb R1, @NameText(R3)
    jmp  NextFromVideo

    FromRam:
    mov  R0, R2

    NextFromRam:
    movb *R2+, R1
    inc  R3
    ci   R3, 15 + 1
    jh   Bad
    ci   R1, COMMA << 8
    jl   IsCharacter2
    ci   R1, OPENING << 8
    jle  Ended
    jmp  Bad

    IsCharacter2:
    movb R1, @NameText(R3)
    jmp  NextFromRam

    Ended:
    dec  R3
    jeq  Bad
    a    R3, R8
    swpb R3
    movb R3, @NameText
    mov  @InnerReturn, R11
    b    *R11

    Bad:
.if CORCOMP == 1986
    ; An error. The write is left over: nothing reads the word, which is in the memory expansion.
    li   R1, $1111
    mov  R1, @$E000
.endif
    b    @FailStatement::Fail
.endproc

;; Gets an argument that is a number: digits, a numeric variable, or an element of an array.
;;
;; In: R8 = its address in the program.
;; Out: Float = the integer; R8 = the address after it.
.proc GetNumberArgument
    mov  R11, @FirstReturn
    szcb @ToStore, @StatementFlags      ; $01
    bl   @PeekToken
    ci   R1, UNQUOTED << 8
    jne  NotDigits
    inct R8
    bl   @GetName
    bl   @GetDecimal
    jmp  Done

    NotDigits:
    ci   R1, QUOTED << 8
    jeq  Bad
    bl   @GetName
    clr  R5
    ci   R1, OPENING << 8
    jne  HasKind
    li   R5, ONE_DIMENSION

    HasKind:
    bl   @AccessNumber

    Done:
    mov  @FirstReturn, R11
    b    *R11

    Bad:
    b    @FailStatement::Fail
.endproc

;; Gives a byte to a numeric variable.
;;
;; In: R8 = the variable's address in the program; Float = the byte, in the low half.
;; Out: R8 = the address after it.
.proc StoreNumber
    mov  R11, @FirstReturn
    mov  @Float, R7
    socb @ToStore, @StatementFlags      ; $01
    bl   @PeekToken
    ci   R1, UNQUOTED << 8
    jeq  Bad
    ci   R1, QUOTED << 8
    jeq  Bad
    bl   @GetName
    clr  R5
    ci   R1, OPENING << 8
    jne  HasKind
    li   R5, ONE_DIMENSION

    HasKind:
    bl   @AccessNumber
    mov  @FirstReturn, R11
    b    *R11

    Bad:
    b    @FailStatement::Fail
.endproc

;; Gets the index of an array: digits or a numeric variable.
;;
;; In: R8 = the address of the parenthesis.
;; Out: Float = the integer; R8 = the address of the closing parenthesis.
.proc GetIndex
    mov  R11, @ThirdReturn
    inc  R8
    bl   @PeekToken
    ci   R1, UNQUOTED << 8
    jne  NotDigits
    inct R8
    bl   @GetName
    bl   @GetDecimal
    jmp  Done

    NotDigits:
    ci   R1, QUOTED << 8
    jeq  BadArgument
    bl   @GetName
    clr  R5
    bl   @FindVariable
    ai   R3, ENTRY_VALUE
    mov  R3, R0
    bl   @SetVideoRead

    ; With the program in the memory expansion the values are there too, and the entry has the address.
    mov  R8, R8
    jgt  FromVideo
    bl   @ReadVideoWord
    bl   @RamToFloat
    jmp  HasValue

    FromVideo:
    bl   @VideoToFloat

    HasValue:
    bl   @GetInteger

    Done:
    mov  @ThirdReturn, R11
    b    *R11
.endproc

;; Gets the value of a numeric variable or stores one.
;;
;; In: R5 = the kind; R7 = the byte to store; R8 = the program's address after the name.
;; Out: Float = the integer; R8 = the address after the variable.
.proc AccessNumber
    mov  R11, @SecondReturn
    bl   @FindVariable
    mov  R3, R6
    mov  R5, R5
    jeq  Scalar

    ; The element's place.
    bl   @GetIndex
    inc  R8
    mov  @Float, R2
    ai   R6, ENTRY_VALUE
    mov  R6, R0
    bl   @SetVideoRead
    bl   @ReadVideoWord
    c    R2, R1
    jh   BadArgument
    inct R6
    mov  R8, R8
    jlt  HasPlace
    sla  R2, 3
    a    R2, R6
    jmp  HasPlace

    Scalar:
    clr  R2
    ai   R6, ENTRY_VALUE

    HasPlace:
    ; To store the byte.
    mov  R6, R0
    movb @StatementFlags, R1
    coc  @ToStore, R1                   ; $0100
    jne  GetValue
    mov  R8, R8
    jgt  StoreToVideo
    bl   @SetVideoRead
    bl   @ReadVideoWord
    sla  R2, 3
    a    R2, R1
    mov  R1, R4
    mov  R7, @Float
    bl   @MakeFloat
    mov  R4, R1
    bl   @FloatToRam
    jmp  Done

    StoreToVideo:
    bl   @SetVideoWrite
    mov  R7, @Float
    bl   @MakeFloat
    bl   @FloatToVideo
    jmp  Done

    GetValue:
    bl   @SetVideoRead
    mov  R8, R8
    jgt  FromVideo
    bl   @ReadVideoWord
    sla  R2, 3
    a    R2, R1
    bl   @RamToFloat
    jmp  HasValue

    FromVideo:
    bl   @VideoToFloat

    HasValue:
    bl   @GetInteger

    Done:
    mov  @SecondReturn, R11
    b    *R11
.endproc

.proc BadArgument
    b    @FailStatement::Fail
.endproc

;; Finds the string of a string variable. It must not be empty.
;;
;; In: R5 = the kind; R8 = the program's address after the name.
;; Out: TextAddress = the string; TextLength = its length; R8 = the address after the variable.
.proc FindText
    mov  R11, @SecondReturn
    bl   @FindVariable
    mov  R3, R6
    ci   R5, TEXT
    jeq  Scalar
    bl   @GetIndex
    inc  R8
    mov  @Float, R2
    ai   R6, ENTRY_VALUE
    mov  R6, R0
    bl   @SetVideoRead
    bl   @ReadVideoWord
    c    R2, R1
    jh   Bad
    inct R6
    sla  R2, 1
    a    R2, R6
    jmp  HasPlace

    Scalar:
    ai   R6, ENTRY_VALUE

    HasPlace:
    mov  R6, R0
    bl   @SetVideoRead
    bl   @ReadVideoWord
    mov  R1, @TextAddress
.if CORCOMP == 1989
    jeq  Bad
.endif

    ; The length is before the string.
    dec  R1
    mov  R1, R0
    bl   @SetVideoRead
    movb @VDP_READ_DATA(R15), @TextLength
    jeq  Bad
    mov  @SecondReturn, R11
    b    *R11

    Bad:
    b    @FailStatement::Fail
.endproc

;; Reads a number from VDP RAM to <Float>.
.proc VideoToFloat
    li   R1, Float
    li   R2, 8

    Next:
    movb @VDP_READ_DATA(R15), *R1+
    dec  R2
    jne  Next
    b    *R11
.endproc

;; Copies a number from the address in R1 to <Float>.
.proc RamToFloat
    li   R2, Float
    li   R0, 8

    Next:
    movb *R1+, *R2+
    dec  R0
    jne  Next
    b    *R11
.endproc

;; Writes the number in <Float> to VDP RAM.
.proc FloatToVideo
    li   R1, Float
    li   R2, 8

    Next:
    movb *R1+, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  Next
    b    *R11
.endproc

;; Copies the number in <Float> to the address in R1.
.proc FloatToRam
    li   R2, Float
    li   R0, 8

    Next:
    movb *R2+, *R1+
    dec  R0
    jne  Next
    b    *R11
.endproc

;; Sets the VDP to write to the address in R0.
.proc SetVideoWrite
    movb @GplWs+1, *R15
    ori  R0, VDP_WRITE
    movb R0, *R15
    andi R0, VDP_ADDRESS
    b    *R11
.endproc

;; Sets the VDP to read from the address in R0.
.proc SetVideoRead
    movb @GplWs+1, *R15
    andi R0, VDP_ADDRESS
    movb R0, *R15
    b    *R11
.endproc

;; Reads a word from VDP RAM to R1.
.proc ReadVideoWord
    movb @VDP_READ_DATA(R15), R1
    nop
    movb @VDP_READ_DATA(R15), @GplWs+3
    b    *R11
.endproc

;; Gets an argument that is a number or a string. For a string it goes on with the copy of <TextKind>.
;;
;; In: R8 = its address in the program; TextKind = the copy, or $FF for none.
;; Out: Float = the integer; R8 = the address after it; StatementFlags = whether it is a string; TextAddress = the
;;   string; TextLength = its length.
;; Entry: TextVariable = for a string variable, with the token after its name in R1
;; Entry: HasText = for a string that is found
.proc GetArgument
    mov  R11, @FirstReturn
    bl   @PeekToken
    ci   R1, UNQUOTED << 8
    jne  NotDigits
    inct R8
    bl   @GetName
    bl   @GetDecimal
    jmp  IsNumber

    NotDigits:
    ci   R1, QUOTED << 8
    jne  Variable
    inc  R8
.if CORCOMP == 1986
    jlt  FromRam
    movb @VDP_READ_DATA(R15), R1
    jmp  HasLength

    FromRam:
    movb *R8, R1

    HasLength:
    movb R1, @TextLength
    inc  R8
.else
    bl   @GetToken
    movb R1, @TextLength
    jeq  StoreArgument::Bad
.endif
    mov  R8, @TextAddress
    srl  R1, 8
    a    R1, R8
    jmp  HasText

    Variable:
    bl   @GetName
    swpb R3
    clr  R2
    movb @NameText(R3), R2
    ci   R2, '$' << 8
    jeq  TextVariable
    clr  R5
    ci   R1, OPENING << 8
    jne  HasKind
    li   R5, ONE_DIMENSION

    HasKind:
    szcb @ToStore, @StatementFlags      ; $01
    bl   @AccessNumber

    IsNumber:
    szcb @IsText, @StatementFlags       ; $02
    mov  @FirstReturn, R11
    b    *R11

    TextVariable:
    li   R5, TEXT
    ci   R1, OPENING << 8
    jne  FindIt
    li   R5, TEXT | ONE_DIMENSION

    FindIt:
    bl   @FindText

    HasText:
    socb @IsText, @StatementFlags       ; $02
    movb @TextKind, R2
    sla  R2, 1
    jnc  HasCopy
    mov  @FirstReturn, R3
    jmp  Copy

    HasCopy:
    srl  R2, 9
    mov  @TextRoutines(R2), R3

    Copy:
    b    *R3
.endproc

;; The copies of strings.
TextRoutines:
    .dbyt TextToVideo

ToRamEntry:
    .dbyt TextToRam

FromVideoEntry:
    .dbyt VideoToText

FromRamEntry:
    .dbyt RamToText

;; Gives a byte to a numeric variable, or fills a string variable with the copy of <TextKind>.
;;
;; In: R8 = the variable's address in the program; Float = the byte, in the low half; TextKind = the copy.
;; Out: R8 = the address after it; StatementFlags = whether it is a string; TextLength = its length.
.proc StoreArgument
    mov  R11, @FirstReturn
    mov  @Float, R7
    bl   @PeekToken
    ci   R1, UNQUOTED << 8
    jeq  Bad
    ci   R1, QUOTED << 8
    jeq  Bad
    bl   @GetName
    swpb R3
    clr  R2
    movb @NameText(R3), R2
    ci   R2, '$' << 8
    jeq  GetArgument::TextVariable
    clr  R5
    ci   R1, OPENING << 8
    jne  HasKind
    li   R5, ONE_DIMENSION

    HasKind:
    szcb @IsText, @StatementFlags       ; $02
    socb @ToStore, @StatementFlags      ; $01
    bl   @AccessNumber
    mov  @FirstReturn, R11
    b    *R11

    Bad:
    b    @FailStatement::Fail
.endproc

;; Copies a string to VDP RAM, with <Bias> added.
.proc TextToVideo
    mov  @MemoryAddress, R3
    movb @Bias, R4
    movb @TextLength, R5
    srl  R5, 8
    mov  @TextAddress, R2
    jlt  FromRam
    dec  R3

    Next:
    movb @GplWs+5, *R15
    inc  R3
    movb R2, *R15
    inc  R2
    movb @VDP_READ_DATA(R15), R1
    ab   R4, R1
    movb @GplWs+7, *R15
    ori  R3, VDP_WRITE
    movb R3, *R15
    ai   R3, -VDP_WRITE & $FFFF
    movb R1, @VDP_WRITE_DATA(R15)
    dec  R5
    jne  Next

    Done:
    mov  @FirstReturn, R11
    b    *R11

    FromRam:
    movb @GplWs+7, *R15
    ori  R3, VDP_WRITE
    movb R3, *R15

    NextFromRam:
    movb *R2+, R1
    ab   R4, R1
    movb R1, @VDP_WRITE_DATA(R15)
    dec  R5
    jne  NextFromRam
    jmp  Done
.endproc

;; Copies a string to the processor's memory, with <Bias> added.
.proc TextToRam
    movb @Bias, R3
    mov  @MemoryAddress, R2
    movb @TextLength, R4
    srl  R4, 8
    mov  @TextAddress, R0
    jlt  FromRam
    bl   @SetVideoRead
    ai   R15, VdpReadData - VdpWriteAddress

    Next:
    movb *R15, R1
    ab   R3, R1
    movb R1, *R2+
    dec  R4
    jne  Next
    ai   R15, VdpWriteAddress - VdpReadData

    Done:
    mov  @FirstReturn, R11
    b    *R11

    FromRam:
    mov  R0, R1

    NextFromRam:
    movb *R1+, R0
    ab   R3, R0
    movb R0, *R2+
    dec  R4
    jne  NextFromRam
    jmp  Done
.endproc

;; Copies VDP RAM to a string, with <Bias> added.
.proc VideoToText
    mov  @MemoryAddress, R3
    movb @Bias, R4
    movb @TextLength, R5
    srl  R5, 8
    mov  @TextAddress, R2
    jlt  ToRam
    dec  R2

    Next:
    movb @GplWs+7, *R15
    inc  R2
    movb R3, *R15
    inc  R3
    movb @VDP_READ_DATA(R15), R1
    ab   R4, R1
    movb @GplWs+5, *R15
    ori  R2, VDP_WRITE
    movb R2, *R15
    ai   R2, -VDP_WRITE & $FFFF
    movb R1, @VDP_WRITE_DATA(R15)
    dec  R5
    jne  Next

    Done:
    mov  @FirstReturn, R11
    b    *R11

    ToRam:
    movb @GplWs+7, *R15
    nop
    movb R3, *R15

    NextToRam:
    movb @VDP_READ_DATA(R15), R1
    ab   R4, R1
    movb R1, *R2+
    dec  R5
    jne  NextToRam
    jmp  Done
.endproc

;; Copies the processor's memory to a string, with <Bias> added.
.proc RamToText
    movb @Bias, R3
    mov  @MemoryAddress, R2
    movb @TextLength, R4
    srl  R4, 8
    mov  @TextAddress, R0
    jlt  ToRam
    bl   @SetVideoWrite
.if CORCOMP == 1986
    ai   R15, -2
.else
    dect R15
.endif

    Next:
    movb *R2+, R1
    ab   R3, R1
    movb R1, *R15
    dec  R4
    jne  Next
.if CORCOMP == 1986
    ai   R15, 2
.else
    inct R15
.endif

    Done:
    mov  @FirstReturn, R11
    b    *R11

    ToRam:
    mov  R0, R1

    NextToRam:
    movb *R2+, R0
    ab   R3, R0
    movb R0, *R1+
    dec  R4
    jne  NextToRam
    jmp  Done
.endproc

;; The names of the CALL statements for `CALL LINK`, of six characters. Those for Extended BASIC start with the fourth.
BasicCommandNames:
    .byte "LR    "
    .byte "LLR   "
    .byte "RUN   "

CommandNames:
    .byte "MPEEK "
    .byte "VPEEK "
    .byte "MPOKE "
    .byte "VPOKE "
    .byte "MOVEM "
    .byte "WRTRG "
    .byte "EXEC  "
    .byte "MGR   "

;; The routines with these names. They are copied to the low memory, so they have no addresses in themselves. Each has
;; the same length but the last one, `MGR`.
;; Entry: ForBoth = the ones for Extended BASIC too
;; Entry: Finish = the end
.proc BasicCommandCode
    li   R1, LoadAndRun::Linked
    jmp  Go
    li   R1, LinkCode::Linked
    jmp  Go
    li   R1, RunFile::Linked
    jmp  Go

    ForBoth:
    li   R1, PeekMemory::Linked
    jmp  Go
    li   R1, PeekVideo::Linked
    jmp  Go
    li   R1, PokeMemory::Linked
    jmp  Go
    li   R1, PokeVideo::Linked
    jmp  Go
    li   R1, MoveMemory::Linked
    jmp  Go
    li   R1, WriteRegister2::Linked
    jmp  Go
    li   R1, ExecuteCode::Linked
    jmp  Go

    Manager:
    mov  R11, @CallReturn
    lwpi GplWs
    li   R12, CARD_CRU
    sbo  CARD
    sbz  BANK
    bl   @RunManager
    nop
    mov  @CallReturn, @LinkReturn
    jmp  Leave

    Go:
    mov  R11, @LinkReturn
    mov  R1, @GplWs+2
    lwpi GplWs
    li   R12, CARD_CRU
    mov  @BasicPointer, R8
    sbo  CARD
    sbo  BANK
    bl   *R1

    Leave:
    ; A closing parenthesis, as after LINK's arguments, or 0 after an error.
    sbz  CARD
    clr  R1
    movb @BasicToken, @BasicToken
    jne  HasToken
    li   R1, CLOSING << 8

    HasToken:
    movb R1, @BasicToken
    mov  @LinkReturn, R11

    Finish:
    nop
    b    *R11
.endproc

;; Adds the names of CALL statements to the table of Extended BASIC's loader, and their code after its programs.
.proc AddCommandsRoutine
    li   R2, COMMANDS * 8
    s    R2, @ExtendedLastLow
    mov  @ExtendedLastLow, R3
    mov  @ExtendedFirstLow, R4
    mov  R4, R5
    li   R2, COMMANDS
    li   R1, CommandNames

    NextName:
    mov  *R1+, *R3+
    mov  *R1+, *R3+
    mov  *R1+, *R3+
    mov  R4, *R3+
    ai   R4, 6
    dec  R2
    jne  NextName
    li   R2, AddCommandsRoutine - BasicCommandCode::ForBoth
    a    R2, @ExtendedFirstLow
    li   R3, BasicCommandCode::ForBoth

    NextWord:
.if CORCOMP == 1986
    movb *R3+, *R5+
    dec  R2
.else
    mov  *R3+, *R5+
    dect R2
.endif
    jne  NextWord
    b    @ToFirstBank
.endproc

;; Puts the loader in the low memory for TI BASIC, and adds the names of the CALL statements.
.proc AddBasicRoutine
    mov  R11, R5
    bl   @PutLoader
    mov  R5, R11
    li   R2, BASIC_COMMANDS * 8
    s    R2, @LastLow
    mov  @LastLow, R3
    mov  @FirstLow, R4
    mov  R4, R5
    li   R2, BASIC_COMMANDS
    li   R1, BasicCommandNames

    NextName:
    mov  *R1+, *R3+
    mov  *R1+, *R3+
    mov  *R1+, *R3+
    mov  R4, *R3+
    ai   R4, 6
    dec  R2
    jne  NextName
    li   R2, AddCommandsRoutine - BasicCommandCode
    a    R2, @FirstLow
    li   R3, BasicCommandCode

    NextWord:
.if CORCOMP == 1986
    movb *R3+, *R5+
    dec  R2
.else
    mov  *R3+, *R5+
    dect R2
.endif
    jne  NextWord

    ; TI BASIC's loader has the return address one word earlier: the code's `nop` becomes `inct R11`.
    mov  @FirstLow, R0
    dect R0
    dect R0
    mov  @ReturnToFirstBank, *R0        ; $05CB
    b    @ToFirstBank
.endproc

;; Returns from a routine that `call` called in the first bank.
;; Entry: Go = the start. The instruction before it is only for <AddBasicRoutine> to copy.
.proc ReturnToFirstBank
    inct R11

    Go:
    mov  @Stack, R11
    movb @GplWs+$17, *R15
    andi R11, VDP_ADDRESS
    movb R11, *R15
    inct @Stack
    movb @VdpReadData, R11
    swpb R11
    movb @VdpReadData, R11
    b    @ToFirstBank
.endproc

Utilities:
    .include "Ti99Utilities.asm"

    ; Goes on in the second bank.
    secondBank

;; CALL ILR: puts TI's loader and utilities in the low memory.
.proc InitLowMemory
.if CORCOMP == 1986
    inct @BasicPointer
    inct @BasicPointer
.else
    mov  @BasicPointer, R8
    ai   R8, 3 + 1
.endif
    inct R11
    mov  R11, @CallReturn
    bl   @TestExpansion
    jmp  HasExpansion::Bad
.endproc

.if CORCOMP == 1986

.proc HasExpansion
    bl   @PutLoader
    szcb @BasicToken, @BasicToken
    mov  @CallReturn, R11
    b    @LeaveStatement

    Bad:
    ; With no memory expansion there is an error.
    mov  @BasicPointer, R8
    b    @FailStatement::Fail
.endproc
.else

.proc HasExpansion
    bl   @PutLoader
    b    @EndStatement

    Bad:
    ; With no memory expansion there is an error.
    b    @FailStatement::Fail
.endproc
.endif

;; Finds out if there is a memory expansion.
;;
;; It returns to the word after the next one if there is one.
.proc TestExpansion
    mov  @LowMemory, R0
    clr  @LowMemory
    inc  @LowMemory
    mov  @LowMemory, @LowMemory
    jeq  Done
    jlt  Done
    inct R11
    mov  R0, @LowMemory

    Done:
    b    *R11
.endproc

;; Puts TI's loader and utilities, from <LoaderMemory> on, in the low memory, and clears the memory between.
.proc PutLoader
.if CORCOMP == 1986
    li   R1, (LoaderNames - LoaderMemory) / 2
    li   R2, LowMemory
.else
    li   R1, (LoaderCodeStart - LowMemory - $2C) / 2
    li   R2, LowMemory + $2C
.endif

    ClearNext:
    clr  *R2+
    dec  R1
    jne  ClearNext
    li   R1, LoaderMemory
    li   R2, (LoaderCode - LoaderMemory) / 2
    li   R3, LowMemory

    CopyMemory:
    mov  *R1+, *R3+
    dec  R2
    jne  CopyMemory
    li   R1, LoaderCode
    li   R2, (LoaderNames - LoaderCode) / 2
    li   R3, LoaderCodeStart

    CopyCode:
    mov  *R1+, *R3+
    dec  R2
    jne  CopyCode

.if CORCOMP == 1986
    ; The names go eight bytes too low, so UTLTAB comes before the table's start, <LastLow>, and isn't found.
    li   R1, LoaderNames
    li   R2, (LoaderNamesEnd - LoaderNames) / 2
    li   R3, UtilityNames - 8
.else
    li   R1, LoaderNames
    li   R2, (LoaderNamesEnd - LoaderNames) / 2
    li   R3, UtilityNames
.endif

    CopyNames:
    mov  *R1+, *R3+
    dec  R2
    jne  CopyNames
    b    *R11
.endproc

;; CALL LR("device.name"): loads a file of object code, and runs it.
;; Entry: Linked = after `CALL LINK("LR")`, with R8 the address after LINK's closing parenthesis
.proc LoadAndRun
    mov  @BasicPointer, R8
    ai   R8, 2 + 1
    inct R11

    Linked:
    mov  R11, @CallReturn
    bl   @GetToken
    movb R1, R1
    jeq  LoadFile::Bad
    bl   @TestExpansion
    jmp  LoadFile::Bad
.endproc

.proc LoadFile
    mov  @LowMemory, R11
    ci   R11, LinkProgram::Start
    jeq  HasLoader
    bl   @PutLoader

    HasLoader:
    bl   @PeekToken
    ci   R1, QUOTED << 8
    jeq  HasArgument
    ci   R1, COMMA << 8
    jhe  Bad

    HasArgument:
    seto @TextKind
    bl   @GetArgument
    bl   @GetToken
    ci   R1, CLOSING << 8
    jne  Bad
    movb @TextLength, R3
    li   R2, LoaderRecord
    movb R3, *R2+
    srl  R3, 8
    ci   R3, 70
    jh   Bad
    mov  @TextAddress, R0
    jlt  FromRam
    bl   @SetVideoRead

    FromVideo:
    movb @VDP_READ_DATA(R15), *R2+
    dec  R3
    jne  FromVideo
    jmp  HasName

    FromRam:
    movb *R0+, *R2+
    dec  R3
    jne  FromRam

    HasName:
    ; A PAB for the file, in VDP RAM.
    li   R0, STATEMENT_TEXT
    movb @HighMemoryTop, @HighMemoryTop
    jeq  HasPlace
    ai   R0, EXTENDED_STATEMENT_TEXT - STATEMENT_TEXT

    HasPlace:
    bl   @SetVideoWrite
    li   R1, ObjectPab
    movb *R1+, @VDP_WRITE_DATA(R15)
    movb *R1+, @VDP_WRITE_DATA(R15)
    movb R0, @VDP_WRITE_DATA(R15)
    li   R2, 6

    CopyPab:
    movb *R1+, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  CopyPab
    li   R1, LoaderRecord
    movb *R1, R2
    srl  R2, 8
    inc  R2

    CopyName:
    movb *R1+, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  CopyName
.if CORCOMP == 1986
    mov  R8, @BasicPointer
    szcb @BasicToken, @BasicToken
    mov  @CallReturn, R11
    ai   R0, PAB_NAME - 1
    mov  R0, @NameEnd
.else
    ai   R0, PAB_NAME - 1
    mov  R0, @NameEnd
    mov  R8, @BasicPointer
    mov  @CallReturn, R11
.endif
    mov  @LowMemory+4, R9

    ; Starts two instructions before the routine for programs, which turn the card off.
    dect R9
    dect R9
    b    *R9

    Bad:
    b    @FailStatement::Fail
.endproc

;; A PAB for a file of object code: OPEN for INPUT, with DISPLAY, FIXED records of 80 characters.
ObjectPab:
    .byte 0, MODE_INPUT >> 8            ; the high byte of the buffer's address follows
    .byte $70, 80, 80, 0, 0, 0
.if CORCOMP == 1986
    .byte $00, $00
.endif

;; CALL LLR("name"): runs a program that is loaded, by its name.
;; Entry: Linked = after `CALL LINK("LLR")`, with R8 the address after LINK's closing parenthesis
.proc LinkCode
    mov  @BasicPointer, R8
    ai   R8, 3 + 1
    inct R11

    Linked:
    mov  R11, @CallReturn
    bl   @GetToken
    movb R1, R1
    jeq  LinkName::Bad
    bl   @TestExpansion
    jmp  LinkName::Bad
.endproc

.proc LinkName
    mov  @LowMemory, R11
    ci   R11, LinkProgram::Start
    jne  Bad
    bl   @PeekToken
    ci   R1, QUOTED << 8
    jeq  HasArgument
    ci   R1, COMMA << 8
    jhe  Bad

    HasArgument:
    seto @TextKind
    bl   @GetArgument
    bl   @GetToken
    ci   R1, CLOSING << 8
    jne  Bad
    li   R0, ' ' << 8 | ' '
    li   R1, 3
    li   R2, Float

    FillNext:
    mov  R0, *R2+
    dec  R1
    jne  FillNext
    li   R2, Float
    movb @TextLength, R3
    srl  R3, 8
    ci   R3, 6
    jh   Bad
    mov  @TextAddress, R0
    jlt  FromRam
    bl   @SetVideoRead

    FromVideo:
    movb @VDP_READ_DATA(R15), *R2+

    TestLast:
    dec  R3
    jne  FromVideo
    jmp  Go

    FromRam:
    movb *R0+, *R2+
    dec  R3
    jne  FromRam

    Go:
    mov  R8, @BasicPointer
    mov  @CallReturn, R11
.if CORCOMP == 1986
    mov  @LastLow, R0
.endif
    mov  @LowMemory+2, R9
    dect R9
    dect R9
    b    *R9

    Bad:
    b    @FailStatement::Fail
.endproc

;; CALL RUN("DSKn.name"): loads a program in the format of memory images, and runs it. Without a name it is DSK1.UTIL1.
;; Entry: Linked = after `CALL LINK("RUN")`, with R8 the address after LINK's closing parenthesis
.proc RunFile
    mov  @BasicPointer, R8
    ai   R8, 3 + 1
    inct R11

    Linked:
.if CORCOMP == 1986
    mov  R11, @CallerReturn
.else
    mov  R11, @CallReturn
.endif
    bl   @TestExpansion
    jmp  RunName::Bad
.endproc

.proc RunName
    bl   @GetToken
    movb R1, R1
    jne  GetIt
    li   R1, DefaultName
    li   R2, DefaultNameEnd - DefaultName
    li   R3, LoaderRecord

    CopyDefault:
    movb *R1+, *R3+
    dec  R2
    jne  CopyDefault
    li   R1, 10
    mov  R1, @ImageNameEnd
    jmp  HasName

    GetIt:
    bl   @PeekToken
    ci   R1, QUOTED << 8
    jeq  HasArgument
    ci   R1, COMMA << 8
    jhe  Bad

    HasArgument:
    seto @TextKind
    bl   @GetArgument
    bl   @GetToken
    ci   R1, CLOSING << 8
    jne  Bad
    movb @TextLength, R3
    li   R2, LoaderRecord
    movb R3, *R2+
    srl  R3, 8
    ci   R3, 15
    jh   Bad
    mov  R3, @ImageNameEnd
    mov  @TextAddress, R0
    jlt  FromRam
    bl   @SetVideoRead

    FromVideo:
    movb @VDP_READ_DATA(R15), *R2+
    dec  R3
    jne  FromVideo
    jmp  HasName

    FromRam:
    movb *R0+, *R2+
    dec  R3
    jne  FromRam

    HasName:
    li   R0, STATEMENT_TEXT
    movb @HighMemoryTop, @HighMemoryTop
    jeq  HasPlace
    ai   R0, EXTENDED_STATEMENT_TEXT - STATEMENT_TEXT

    HasPlace:
    bl   @SetVideoWrite
    li   R1, ImagePab
    li   R2, 9

    CopyPab:
    movb *R1+, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  CopyPab
    li   R1, LoaderRecord
    movb *R1, R2
    srl  R2, 8
    inc  R2

    CopyName:
    movb *R1+, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  CopyName
    ai   R0, PAB_NAME - 1

    ; The rest is in the first bank.
    a    R0, @ImageNameEnd
.if CORCOMP == 1986
    mov  R8, @BasicPointer
    li   R11, RunProgram
    b    @LeaveStatement

    Bad:
    mov  @CallerReturn, @CallReturn
.else
    mov  @CallReturn, @CallerReturn
    li   R11, RunProgram
    b    @EndStatement::Return

    Bad:
.endif
    b    @FailStatement::Fail
.endproc

;; A PAB for a memory image: LOAD, to `FILE_COPY`, at most $2100 bytes.
ImagePab:
    .byte 5
    .byte 0
    .byte >FILE_COPY
    .byte <FILE_COPY
    .byte 0, 0, $21, $00, 0

DefaultName:
    .byte 10, "DSK1.UTIL1"

.if CORCOMP == 1986

DefaultNameEnd:
    .byte "180986"                      ; nothing reads it

SecondFill:
    .res 18, $FF
.else

DefaultNameEnd:
    .byte "170489MTR", 0                ; nothing reads it

SecondFill:
    .res $A8, $FF
.endif

;; The end of <ToSecondBank>, with the ROM's second bank on.
.proc InSecondBank
    sbo  BANK
    mov  @RoutineTable(R1), R1
    b    *R1
.endproc

;; Goes back to the first bank, where the instruction after the switch returns.
.proc ToFirstBank
    sbz  BANK
    b    *R11
.endproc

.if CORCOMP == 1989

SecondChecksums:
    .dbyt $000A, $54B5, $00E8, $22AD
.endif

SecondFill2:
    .res $80, $FF
