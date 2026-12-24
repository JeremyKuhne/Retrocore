; retrocore: style=strict
;
; Myarc's Hard and Floppy Disk Controller for the TI-99/4A: its 16K ROM, in four banks
;
;; The ROM of Myarc's card for up to three hard disks and four floppy drives, version 11: the devices, the subprograms
;; and the `CALL` statements by which the console and its programs use them (MYHFDC). MAME has it as `ti99_hfdc`.
;;
;; The controller is SMC's HDC 9234 (HDC9234). It reads and writes the card's RAM by itself, so files need no buffers in
;; VDP RAM. A bank of the ROM has $4000-$4FBF. After it are the controller, the clock and the card's RAM:
;;
;; - The first bank has the devices and the PAB's operations that find, create and delete files, load and save.
;; - The second has the operations on an open file, directories read as files, and TI's loader and utilities, in
;;   `Ti99Utilities.asm`.
;; - The third has the controller's routines, the maps of free units, and the clock.
;; - The fourth has the subprograms and the `CALL` statements.
;;
;; A routine goes to one of another bank through <BankCode> in the card's RAM: a `blwp` whose vector is in its own bank,
;; and whose routine puts the place in the other bank's table in R0. The names of those end with the bank that calls, as
;; <ReadUnitFrom0>.
;;
;; A hard disk is divided into units of up to 16 sectors. Its directories, files and maps are made like a floppy disk's,
;; but for a file's FDR, its file descriptor record, that has units of 16 bits and can go on in another FDR. Three ways
;; lead from the name of a floppy disk to a hard disk: a file with a copy of a disk that stands for DSK1, a directory
;; `DSK1`, and a directory `DSK` with one for each volume.
;;
;; The names in this source are our own.
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to the ROM.

.cpu tms9900
.org $4000

;; The bytes at the end of a bank that are never seen.
CONTROLLER_SPACE = 64

;; Goes on with the next bank, whose code runs at the first one's addresses. Where the controller, the clock and the RAM
;; are, the ROM has no use for its bytes.
.macro nextBank
    .res CONTROLLER_SPACE, $FF
    .logicalorg
    .logicalorg $4000
.endmacro

;; An instruction that does nothing.
.macro nop
    jmp * + 2
.endmacro

;; For `Ti99Utilities.asm`: not CorComp's version.
CORCOMP = 0

;; For `Ti99Utilities.asm`: the outputs that turn the card off, up to those for the ROM's bank.
CARD_BITS = 5

; The console.

;; The scratchpad.
Pad = $8300

;; TI BASIC's place in the program.
BasicTokenPointer = $832C

;; TI BASIC's token.
BasicToken = $8342

;; A number of TI BASIC, or the name for a `CALL LLR`. It is also the workspace <SectorWs>.
Float = $834A

;; A drive, or a number of files.
Drive = $834C

;; Not 0 to read. Other subprograms have other uses for it.
Access = $834D

;; The result of a subprogram. On the way in it is an operand, a byte or a word.
Result = $8350

;; The operand of some subprograms: the address of a buffer or a name.
Buffer = $834E

;; The length of the device's name. In the first byte, $80 stands for a PAB in the CPU's memory.
NameLength = $8354

;; The address after the device's name in the PAB.
NameEnd = $8356

;; The last address of VDP RAM that is free.
VdpTop = $8370

;; Which keys the console's scan looks at, and the key it finds.
KeyUnit = $8374
Key = $8375

;; The status of GPL.
GplStatus = $837C

;; The console's workspace, for the GPL interpreter. Its R12 has the card's CRU address when the card's routines begin.
GplWs = $83E0
GplWsR12 = GplWs + 2 * 12

;; $60 more than a character's code is its number on TI BASIC's screen.
SCREEN_OFFSET = $60
SCREEN_COLUMNS = 32
SCREEN_SIZE = 768

; The VDP's ports.
VdpReadData = $8800
VdpWriteData = $8C00
VdpWriteAddress = $8C02

;; The bit of a VDP address that is to write.
VDP_WRITE = $4000

;; The low half of a workspace's R0.
R0_LOW = 1

;; Where the console looks for a card's ROM.
CARD_ROM = $4000

; The scratchpad while the card uses it.

;; The workspace of the routines for sectors, with the bank to return to before it.
SectorBank = $8348
SectorWs = $834A

;; R12 of <SectorWs>.
SectorCru = SectorWs + 2 * 12

;; Where <CommandCode> runs. The entry two bytes on doesn't change output 3.
StartCommand = $836A

; The card's CRU outputs.

;; Shows the card.
CARD = 0

;; The controller works while this is 1.
NOT_RESET = 1

;; The floppy drives' motors, and the first bit of the data separator's clock.
MOTOR = 2

;; The ROM's bank: its high bit, which is the clock's second bit too, and its low bit, which selects the switches for
;; the inputs.
PAGE_HIGH = 3
PAGE_LOW = 4

;; The first of the five outputs for the page of RAM at $5400, and the same for the one at $5800. Those for $5C00
;; follow.
PAGE_5400 = 9
PAGE_OUTPUTS = 14 * 2

; The card's CRU inputs.
INTERRUPT = 0
TRANSFERRING = 1
MOTORS_OFF = 2
WAIT_FOR_DISK = 3

; The outputs 0 to 4 for each bank, in the high byte: the card, the controller without its reset, and the bank.
BANK_0 = $0300
BANK_1 = $1300
BANK_2 = $0B00
BANK_3 = $1B00

; The controller, and the clock. What is read of the controller is two bytes before where it is written.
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

; The controller's commands. $40 more than a register's number is the command to go to that register.
COMMAND_DESELECT = $01
COMMAND_RESTORE = $03
COMMAND_STEP_IN = $04
COMMAND_STEP_OUT = $06
COMMAND_SELECT_HARD = $24
COMMAND_SELECT_HIGH = $28
COMMAND_SELECT_FLOPPY = $2C
COMMAND_READ = $5D
COMMAND_FORMAT = $70
COMMAND_WRITE = $B0

;; The bits of the interrupt status that a command leaves when it fails.
COMMAND_FAILED = $1800

;; The mode for a hard disk.
HARD_MODE = $E700

; How fast a floppy drive steps, in the mode.
STEP_2_MS = $0200
STEP_HIGH = $0300
STEP_8_MS = $0400
STEP_16_MS = $0500

;; The low byte of a drive's form that can read high density.
HIGH_DENSITY = $FF

;; What to add to an address in the card's RAM, with <DmaOffset>, for the controller, which sees the RAM from 0 on.
RAM_TO_DMA = $C800

;; <DmaOffset> for the page at $5000 and the one at $5400.
USUAL_OFFSET = $0800

; The card's RAM.

;; Not cleared at power-up: the mark says that the routine at power-up has run.
PoweredUp = $5038
POWERED_UP = $A55A

;; The workspace of the card's routines, with the bank to return to before it.
CardBank = $503C
CardWs = $503E
CardWsR12 = CardWs + 2 * 12

;; The workspace of the routines for a file's sectors, and of some others.
FileBank = $505E
FileWs = $5060
FileWsR12 = FileWs + 2 * 12

;; The workspace of the routines for `Volume`.
VolumeBank = $5080
VolumeWs = $5082
VolumeWsR12 = VolumeWs + 2 * 12

;; A PAB in the form that it has in the CPU's memory.
.struct CpuPab
    OPERATION .byte ;; The operation, with <CPU_DATA>.
    FLAGS .byte ;; The file's type and mode.
    ERROR .word ;; The error, in the high half of the first byte.
    BUFFER .word ;; The address of the data.
    RECORD .word ;; The number of the record, or the size of a program.
    RECORD_LENGTH .word ;; The length of the records.
    IN_VDP .word ;; In this ROM $FFFF for data in VDP RAM, and 0 in the CPU's.
    COUNT .word ;; The number of characters.
    STATUS .byte ;; The bits of the operation status.
    NAME_LENGTH .byte ;; The length of the name.
    NAME .res 40 ;; The name.
.endstruct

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
SavedDrive = SavedPad + Drive - SectorBank
SavedBuffer = SavedPad + Buffer - SectorBank
SavedResult = SavedPad + Result - SectorBank
SavedNameLength = SavedPad + NameLength - SectorBank
SavedNameEnd = SavedPad + NameEnd - SectorBank
SavedVdpTop = SavedPad + VdpTop - SectorBank
SavedKeyUnit = SavedPad + KeyUnit - SectorBank

;; The words of <SavedPad>, and those of the console's workspace after them.
SAVED_WORDS = 29
SAVED_REGISTERS = 12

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

;; What a drive's first sector says about its form. The number of units is 0 until that is read.
.struct DriveTable
    UNITS .word ;; The number of units.
    CONTROL .word ;; The sectors of a track, and how many units at the start are for FDRs, in groups of 64.
    STEPPING .word ;; The speed of the steps, and the cylinder from which on the write current is less, divided by 8.
    PLACES .word ;; The sectors of a unit less one, the heads less one, and the cylinder for the write compensation.
.endstruct

;; The tables of the hard disks, from the place of a drive 0 on.
DriveTables = $516A

; Drive 0's place has other variables.

;; The sectors of a track and the units for FDRs of the drive.
FirstUnits = $516A

;; Not 0 for the second try with a hard disk's sector.
SecondTry = $516C

;; Bits of the command to write: less current, and the compensation.
WriteBits = $516E

;; How often to double a unit's number for that of a floppy disk's sector.
UnitShift = $5170

;; The same for a floppy drive.
.struct FloppyTable
    SECTORS .word ;; The number of sectors.
    TRACKS .word ;; The number of tracks.
    TRACK_SECTORS .byte ;; The sectors of a track.
    DENSITY .byte ;; The density, 0 for single, 1 for double and 2 for high.
    TRACK .word ;; The track, in the second byte.
.endstruct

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

; Registers, while a routine calls another.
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

;; The volume information block of a floppy disk. This page of the RAM and the next ones are not at the addresses that
;; the controller has for them.
Volume = $5422

;; Where a disk's first sector goes to find out its form.
FormBuffer = $5526

;; <FormBuffer> for the controller.
FORM_ADDRESS = $2526

;; Two pages of the RAM that can change: a file's block.
PageWindow = $5400
FileWindow = $5800

;; What to add to a block's place, divided by 4, for its page.
BANK_CODE_PAGES = $0800

;; A file's block in the card's RAM.
.struct File
    ;; $FF for an open file, or $FE when its buffer has changed. 0 is a free block.
    STATE .byte
    DRIVE .byte ;; The drive.
    UNIT .word ;; The unit of the <FDR>.
    SECTOR_UNIT .word ;; The unit of the sector in the buffer, or 0.
    POSITION .word ;; For records of variable length, the number of the sector in the file.
    PLACES .byte ;; The places in their units of the <FDR> and of the sector in the buffer, four bits each.
    OFFSET .byte ;; For records of variable length, the place in the sector.
    POSITION_HIGH .byte ;; The high bits of `POSITION`.
    ;; The high bits of `SECTORS`. In the upper four bits, not 0 after a record was written.
    SECTORS_HIGH .byte
    END .word ;; The number of records or, for those of variable length, of the last sector.
    ;; The high bits of `END`. For a directory, this word has the address of its name.
    END_HIGH .byte
    END_OFFSET .byte ;; The place in the last sector after the last record.
    SECTORS .word ;; The number of sectors that the file has.
    UPDATED .word 2 ;; The date and the time of the last change.
    FLOPPY .word ;; $FFFF for a file on a floppy disk.
    INDEX .word ;; The unit of the directory's index.
    BUFFER .word ;; The address of the buffer for a sector.
    FDR .word ;; The address of the buffer for the FDR.
    PAGE .word ;; <DmaOffset> for these buffers.
    NAME .res 42 ;; The name's length and the name, with the device.
    DATA .res 520 ;; The two buffers, of 256 bytes, with four bytes after each.
.endstruct

;; The bytes of a block.
FILE_SIZE = .sizeof(File)

;; What there is between the starts of its two buffers.
FILE_BUFFER_SIZE = 260

;; The place of the first block in the card's RAM, after the page that begins at $5000.
FIRST_FILE = $062A

;; The place after the last of the eleven blocks, for a file that isn't open.
NO_FILE = $1FB0

; The disks.

NAME_SIZE = 10

;; The most files of a directory.
MAXIMUM_FILES = 127

;; The most directories in a directory.
MAXIMUM_DIRECTORIES = 114

;; The longest path.
MAXIMUM_PATH = 39

;; How many units of an index to search on a floppy disk.
FLOPPY_FILES = MAXIMUM_FILES

;; In an index, the place of the last file, and that of the unit of the directory's record.
LAST_FILE = 252
OWNER = 254

;; A floppy disk's volume information block.
.struct FloppyVolume
    VOLUME_NAME .res NAME_SIZE ;; The volume's name.
    SECTORS .word ;; The number of sectors.
    TRACK_SECTORS .byte ;; The sectors of a track.
    MARK .res 3 ;; `DSK`.
    PROTECTION .byte ;; Not used here.
    TRACKS .byte ;; The tracks of a side.
    SIDES .byte ;; The number of sides.
    DENSITY .byte ;; The density.
    DIRECTORIES .res 36 ;; Three directories: a name of ten characters, and the sector of the index.
    BITMAP .res 200 ;; A bit for each sector in use, from the lowest bit of a byte on.
.endstruct

;; The bytes of one of its directories.
FLOPPY_DIRECTORY_SIZE = 12

;; The most sectors of a floppy disk whose map has a bit for each, and a bit for two.
SECTORS_BY_1 = 1600
SECTORS_BY_2 = 3200

;; Where files' data begins on a floppy disk, so that there is room for FDRs before it.
FLOPPY_FIRST_DATA = $22

;; A hard disk's first sector, or the record of a directory.
.struct Directory
    DIRECTORY_NAME .res NAME_SIZE ;; The name of the volume or directory.
    UNITS .word ;; The number of units on the disk.
    TRACK_SECTORS .byte ;; The sectors of a track.
    ;; `DIR` for a directory. On a volume, the units for FDRs, the speed of the steps and the cylinder for less current.
    MARK .res 3
    FORM .word ;; The last word of a <DriveTable>.
    CREATED .word 2 ;; The time and the date.
    FILES .byte ;; The number of files.
    DIRECTORIES .byte ;; The number of directories.
    INDEX .word ;; The unit of the index of files.
    PARENT .word ;; The unit of the directory above, or on a volume that of the file that stands for DSK1.
    LIST .word MAXIMUM_DIRECTORIES ;; The units of the directories' records, in the order of the names.
.endstruct

;; An FDR, a file descriptor record.
.struct Fdr
    FILE_NAME .res NAME_SIZE ;; The file's name.
    LONG_LENGTH .word ;; The length of records with more than 255 bytes.
    FLAGS .byte ;; The `FLAG_` bits.
    SECTOR_RECORDS .byte ;; The records of a sector.
    SECTORS .word ;; The number of sectors that the file has, or for an FDR after the first the units before it.
    END_OFFSET .byte ;; The bytes in its last sector.
    RECORD_LENGTH .byte ;; The length of the records.
    LAST .word ;; The number of records, or of the last sector: the low byte first.
    CREATED .word 2 ;; The time and the date.
    UPDATED .word 2 ;; The same of the last change.
    ;; On a floppy disk the groups of units begin here: `FI` on a hard disk.
    MARK .word
    PREVIOUS .word ;; The unit of the file's FDR before this one, or 0.
    NEXT .word ;; The unit of the next one, or 0.
    UNITS .word ;; The units in this FDR's groups.
    INDEX .word ;; The unit of the directory's index.
    ;; Four bits each: the high ones of `SECTORS` and `LAST`, and the places in their units of the FDRs before and
    ;; after.
    EXTENDED .word
    CLUSTERS .word 108 ;; The groups of units: the first and the last one of each.
.endstruct

;; A floppy disk's groups of units, their number and their size.
FLOPPY_CLUSTERS = Fdr::MARK
FLOPPY_CLUSTER_COUNT = 76
FLOPPY_CLUSTER_SIZE = 3

; The flags of an FDR.
FLAG_PROGRAM = $01
FLAG_INTERNAL = $02
FLAG_PROTECTED = $08

;; The file has changed since it was last saved to another disk.
FLAG_CHANGED = $10

;; The file can stand for DSK1.
FLAG_EMULATION = $20
FLAG_VARIABLE = $80

; The PAB.

;; The numbers of a PAB in VDP RAM, before the name.
PAB_NUMBERS = 10

; Two operations of a PAB, and the last one.
CLOSE = 1
READ = 2
LAST_OPERATION = 9

;; The bit of the operation for data in the CPU's memory.
CPU_DATA = $40

;; In place of an operation, `CALL DIR`.
OPERATION_DIRECTORY = CALL_DIR >> 8 | $10

; The type and the mode of a file.
FILE_RELATIVE = $01
MODE_INPUT = $04
FILE_INTERNAL = $08
FILE_VARIABLE = $10

;; To read a file with records of fixed length: DISPLAY, FIXED and INPUT.
FILE_INPUT = MODE_INPUT

;; The bit of the status at the end of the file.
STATUS_END = $01

; The errors. In a PAB they are in the high half of a byte here, and a bit higher when they go back.
ERROR_PROTECTED = 1
ERROR_ATTRIBUTE = 2
ERROR_OPERATION = 3
ERROR_SPACE = 4
ERROR_END = 5
ERROR_DEVICE = 6
ERROR_FILE = 7

;; The controller's error with a sector, 1 or 2 more in the high byte. $10 more is one with a sector to write.
ERROR_READ = $2000

;; The result for a protected disk.
WRITE_PROTECTED = $34

;; The number of tries for a sector.
TRIES = 5

; The densities of a floppy disk, and how it is formatted.
DENSITY_DOUBLE = 1
SINGLE_SECTORS = 9
USUAL_INTERLEAVE = 4

;; The bytes of a density in <FormatGaps>.
GAPS_SIZE = 6

;; The high byte of the drive for a name without a drive's number.
ANY_DRIVE = $FF00

;; The bits of a drive's number.
DRIVE_BITS = $0F00

;; The card's usual CRU address.
CARD_CRU = $1100

;; The length of the records of a directory, and of the clock.
DIRECTORY_RECORD = 146
CLOCK_RECORD = 18

; The numbers of the subprograms. `CALL` statements have numbers after them.
FLOPPY_SECTOR = $1000
FLOPPY_FORMAT = $1100
FLOPPY_PROTECT = $1200
FLOPPY_RENAME = $1300
FLOPPY_READ = $1400
FLOPPY_WRITE = $1500
HARD_SECTOR = $2000
HARD_PROTECT = $2200
HARD_RENAME = $2300
HARD_READ = $2400
HARD_WRITE = $2500
HARD_SET_PATH = $2700
HARD_CREATE = $2800
HARD_DELETE = $2900
HARD_RENAME_DIRECTORY = $2A00
CALL_DIR = $2B00
CALL_ILR = $2C00
CALL_LLR = $2D00
CALL_LR = $2E00
CALL_MDM = $2F00
CALL_DT = $3000

; The first bank's routines for the others: offsets in <Bank0Routines>.
BANK0_SAVE = 0
BANK0_SUCCESS = 2
BANK0_NOT_HERE = 4
BANK0_SEARCH = 6
BANK0_FROM_VOLUME = 8
BANK0_CREATE_FILE = 10
BANK0_DELETE = 12
BANK0_LEAVE = 14
BANK0_NOT_USED = 16

; The second bank's, in <Bank1Routines>.
BANK1_READ = 0
BANK1_WRITE = 2
BANK1_CLOSE = 4
BANK1_RESTORE = 6
BANK1_STATUS = 8
BANK1_DIRECTORY = 10
BANK1_UTILITIES = 12

; The third bank's, in <Bank2Routines>.
BANK2_READ_UNIT = 0
BANK2_WRITE_UNIT = 2
BANK2_READ_SECTOR = 4
BANK2_WRITE_SECTOR = 6
BANK2_GET_TIME = 8
BANK2_USE_CLOCK = 10
BANK2_FIND_NAME = 12
BANK2_TAKE_UNITS = 14
BANK2_FREE_UNITS = 16
BANK2_ASK_TIME = 18
BANK2_NEXT_SECTOR = 20
BANK2_FIND_SECTOR = 22
BANK2_GET_VOLUME = 24
BANK2_EMULATION = 26
BANK2_KEEP_VOLUME = 28
BANK2_FORMAT = 30

; The fourth bank's, in <Bank3Routines>.
BANK3_SUBPROGRAM = 0
BANK3_WRITE_FILE = 2
BANK3_SET_FILES = 4
BANK3_CALL_FILES = 6
BANK3_CALL = 8
BANK3_SHOW_VOLUME = 10
BANK3_SHOW_FILE = 12
BANK3_AFTER_UTILITIES = 14
BANK3_POWER_UP = 16
BANK3_FIND_BLOCK = 18
BANK3_SCROLL = 20

; `CALL DIR` and directories read as files.

; The types of files, for those with a number that isn't of the four types of data.
TYPE_DIRECTORY = 6
TYPE_EMULATION = 7

;; The characters of a type's name.
TYPE_SIZE = 4

;; The exponent of a number of two digits in the console's form.
FLOAT_EXPONENT = $40

; The commands in a text.
SHOW_DRIVE = $F9
SHOW_PROTECTION = $FA
SHOW_TYPE = $FB
END_OF_LINE = $FC
SHOW_NAME = $FD
SHOW_NUMBER = $FE
NEW_LINE = $FF

;; Where the digits of the date and time are on the screen.
DATE_SCREEN = $02CC

;; How long the character or the cursor is on the screen, in scans of the keyboard.
BLINK = $0380

; TI BASIC's tokens.
RIGHT_PARENTHESIS = $B6
LEFT_PARENTHESIS = $B7
QUOTED_STRING = $C7
UNQUOTED_STRING = $C8

; The card's part of VDP RAM, for programs that look for it.

;; The bytes for each file.
FILE_BUFFER = 518

;; The first byte with three files.
FIRST_BUFFER = $37D8

; A `CALL LR`'s PAB and its buffer, in VDP RAM.
LOADER_PAB = $1000
LOADER_BUFFER = $1100

;; The header by which the console finds what is in the ROM: the mark $AA, the version, and the lists. An item of a list
;; has the next one's address, its routine's, and its name after the name's length.
Header:
    .byte $AA, 11                       ; version 11
    .dbyt 0                             ; programs that run at power-up: not used
    .dbyt PowerUpItem                   ; the routines at power-up
    .dbyt $0000                         ; programs: none
    .dbyt Wds1Item                      ; devices
    .dbyt FloppySectorItem              ; subprograms
    .dbyt $0000                         ; interrupt routines: none
    .dbyt $0000                         ; not used

FloppySectorItem:
    .dbyt FormatFloppyItem, FloppySubprograms
    .byte 1, $10

FormatFloppyItem:
    .dbyt ProtectFloppyFileItem, FloppySubprograms::Format
    .byte 1, $11

ProtectFloppyFileItem:
    .dbyt RenameFloppyFileItem, FloppySubprograms::Protect
    .byte 1, $12

RenameFloppyFileItem:
    .dbyt ReadFloppyFileItem, FloppySubprograms::Rename
    .byte 1, $13

ReadFloppyFileItem:
    .dbyt WriteFloppyFileItem, FloppySubprograms::Read
    .byte 1, $14

WriteFloppyFileItem:
    .dbyt SetFilesItem, FloppySubprograms::Write
    .byte 1, $15

SetFilesItem:
    .dbyt HardSectorItem, SetFiles
    .byte 1, $16

HardSectorItem:
    .dbyt ProtectFileItem, HardSubprograms
    .byte 1, $20

ProtectFileItem:
    .dbyt RenameFileItem, HardSubprograms::Protect
    .byte 1, $22

RenameFileItem:
    .dbyt ReadFileItem, HardSubprograms::Rename
    .byte 1, $23

ReadFileItem:
    .dbyt WriteFileItem, HardSubprograms::Read
    .byte 1, $24

WriteFileItem:
    .dbyt SetPathItem, HardSubprograms::Write
    .byte 1, $25

SetPathItem:
    .dbyt CreateDirectoryItem, HardSubprograms::SetPath
    .byte 1, $27

CreateDirectoryItem:
    .dbyt DeleteDirectoryItem, HardSubprograms::Create
    .byte 1, $28

DeleteDirectoryItem:
    .dbyt RenameDirectoryItem, HardSubprograms::Delete
    .byte 1, $29

RenameDirectoryItem:
    .dbyt CallDirItem, HardSubprograms::RenameDirectory
    .byte 1, $2A

CallDirItem:
    .dbyt CallIlrItem, CallDirectory
    .byte 3, "DIR"

CallIlrItem:
    .dbyt CallLlrItem, CallIlr
    .byte 3, "ILR"

CallLlrItem:
    .dbyt CallLrItem, CallIlr::Llr
    .byte 3, "LLR"

CallLrItem:
    .dbyt CallFilesItem, CallIlr::Lr
    .byte 2, "LR", $80

CallFilesItem:
    .dbyt CallMdmItem, CallFiles
    .byte 5, "FILES"

CallMdmItem:
    .dbyt CallDtItem, CallIlr::Mdm
    .byte 3, "MDM"

CallDtItem:
    .dbyt 0, CallIlr::Dt
    .byte 2, "DT", $35

;; `CALL DIR`, the first item of the list, which the others of BASIC follow at the end of this bank.
.proc CallDirectory
    li   R6, CALL_DIR
    blwp @FindEmulation

    jmp  HardSubprograms::Go
.endproc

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
.proc FloppySubprograms
    li   R6, FLOPPY_SECTOR
    jmp  Common

    Format:
    li   R6, FLOPPY_FORMAT
    jmp  Common

    Protect:
    li   R6, FLOPPY_PROTECT
    jmp  Common

    Rename:
    li   R6, FLOPPY_RENAME
    jmp  Common

    Read:
    li   R6, FLOPPY_READ
    jmp  Common

    Write:
    li   R6, FLOPPY_WRITE

    Common:
    seto @OnFloppy
    blwp @FindEmulation
    ci   R12, CARD_CRU
    jne  Second

    ; The card has the first four drives, and a fifth when a file of a hard disk stands for the first.
    li   R7, 4
    abs  @Emulating
    jeq  FromOne
    inc  R7

    FromOne:
    movb @Drive, R4

    Check:
    andi R4, DRIVE_BITS
    jeq  HardSubprograms::Leave
    srl  R4, 8
    c    R4, R7
    jh   HardSubprograms::Leave
    jmp  HardSubprograms::Go

    Second:
    ; A second card: its drives are 5 to 8.
    movb @Drive, R4
    andi R4, DRIVE_BITS
    ai   R4, -$0400
    li   R7, 4
    jmp  Check
.endproc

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
.proc HardSubprograms
    li   R6, HARD_SECTOR
    jmp  Common

    Protect:
    li   R6, HARD_PROTECT
    jmp  Common

    Rename:
    li   R6, HARD_RENAME
    jmp  Common

    Read:
    li   R6, HARD_READ
    jmp  Common

    Write:
    li   R6, HARD_WRITE
    jmp  Common

    SetPath:
    li   R6, HARD_SET_PATH
    jmp  Common

    Create:
    li   R6, HARD_CREATE
    jmp  Common

    Delete:
    li   R6, HARD_DELETE
    jmp  Common

    RenameDirectory:
    li   R6, HARD_RENAME_DIRECTORY

    Common:
    movb @Drive, R4
    andi R4, DRIVE_BITS
    jeq  BadDrive
    cb   R4, @HardDevices::Wds3+3       ; $03
    jh   BadDrive
    clr  @OnFloppy

    Go:
    mov  R11, @CallerReturn
    clr  R0                             ; BANK3_SUBPROGRAM
    b    @BankCode::InBank3

    BadDrive:
    inct R11
    movb @FloppyDevices::Dsk7+3, @Result ; $07

    Leave:
    b    *R11
.endproc

PowerUpItem:
    .dbyt 0, PowerUp, $0020

Wds1Item:
    .dbyt Wds2Item, HardDevices::Wds1
    .byte 4, "WDS1", $2E

Wds2Item:
    .dbyt Wds3Item, HardDevices::Wds2
    .byte 4, "WDS2", $05

Wds3Item:
    .dbyt WdsItem, HardDevices::Wds3
    .byte 4, "WDS3", $09

WdsItem:
    .dbyt TimeItem, HardDevices
    .byte 3, "WDS"

TimeItem:
    .dbyt Dsk1Item, HardDevices::Time
    .byte 4, "TIME", $37

Dsk1Item:
    .dbyt DskItem, Dsk1
    .byte 4, "DSK1", $00

DskItem:
    .dbyt Dsk2Item, AnyFloppy
    .byte 3, "DSK"

Dsk2Item:
    .dbyt Dsk3Item, FloppyDevices
    .byte 4, "DSK2", $0F

Dsk3Item:
    .dbyt Dsk4Item, FloppyDevices::Dsk3
    .byte 4, "DSK3", $50

Dsk4Item:
    .dbyt Dsk5Item, FloppyDevices::Dsk4
    .byte 4, "DSK4", $7F

Dsk5Item:
    .dbyt Dsk6Item, FloppyDevices::Dsk5
    .byte 4, "DSK5", $B2

Dsk6Item:
    .dbyt Dsk7Item, FloppyDevices::Dsk6
    .byte 4, "DSK6", $5D

Dsk7Item:
    .dbyt Dsk8Item, FloppyDevices::Dsk7
    .byte 4, "DSK7", $F0

Dsk8Item:
    .dbyt 0, FloppyDevices::Dsk8
    .byte 4, "DSK8", $00

;; The devices DSK2 to DSK8. The card at the usual address has DSK2 to DSK4, and one at another address DSK5 to DSK8.
;;
;; Entry: Dsk3 = device DSK3
;; Entry: Dsk4 = device DSK4
;; Entry: AfterDsk1 = goes on for DSK1 on the card at the usual address
;; Entry: Dsk5 = device DSK5
;; Entry: Dsk6 = device DSK6
;; Entry: Dsk7 = device DSK7
;; Entry: Dsk8 = device DSK8
.proc FloppyDevices
    li   R6, 2
    jmp  FirstCard

    Dsk3:
    li   R6, 3
    jmp  FirstCard

    Dsk4:
    li   R6, 4

    FirstCard:
    ci   R12, CARD_CRU
    jne  NotHere
    clr  @IsDsk

    AfterDsk1:
    blwp @FindEmulation
    abs  @IsDsk
    jeq  UseFloppy

    ; DSK1, when no file stands for it: first a directory DSK1 on the first hard disk.
    abs  @Emulating
    jne  UseFloppy
    jmp  Dsk1::TryDirectory

    Dsk5:
    ; On the card at the usual address, DSK5 is a real drive while a file of a hard disk stands for DSK1.
    li   R6, 5
    clr  @IsDsk
    ci   R12, CARD_CRU
    jne  UseFloppy
    blwp @FindEmulation
    abs  @Emulating
    jeq  NotHere

    UseFloppy:
    clr  @InDirectory
    seto @OnFloppy
    jmp  HardDevices::Start

    Dsk6:
    li   R6, 6
    jmp  OtherCard

    Dsk7:
    li   R6, 7
    jmp  OtherCard

    Dsk8:
    li   R6, 8

    OtherCard:
    clr  @IsDsk
    ci   R12, CARD_CRU
    jne  UseFloppy

    NotHere:
    b    *R11
.endproc

;; The device `DSK`, with the volume's name after the period: first a directory `DSK` on the first hard disk, and then
;; the floppy drives.
.proc AnyFloppy
    clr  @IsDsk
    blwp @FindEmulation
    li   R6, 8
    ci   R12, CARD_CRU
    jne  SetLast
    srl  R6, 1
    abs  @Emulating
    jeq  SetLast
    inc  R6

    SetLast:
    mov  R6, @LastDrive
    li   R6, 1
    jmp  Dsk1::TryDirectory
.endproc

;; The device DSK1: a file of a hard disk that stands for the floppy disk, a directory DSK1 on the first hard disk, or
;; the drive.
;;
;; Entry: TryDirectory = looks for the name on the first hard disk, with the device as a directory
.proc Dsk1
    ; On the Myarc 9640 the routine at power-up may not have run.
    li   R6, POWERED_UP
    c    R6, @PoweredUp
    jne  Prepare
    c    R6, @PoweredUp+2
    jeq  Prepared

    Prepare:
    blwp @SetUp

    Prepared:
    li   R6, 1
    seto @IsDsk
    ci   R12, CARD_CRU
    jeq  FloppyDevices::AfterDsk1

    TryDirectory:
    seto @InDirectory
    clr  @OnFloppy
    jmp  HardDevices::Start
.endproc

;; The devices `WDS`, WDS1 to WDS3 and `TIME`.
;;
;; Entry: Wds1 = device WDS1
;; Entry: Wds2 = device WDS2
;; Entry: Time = device `TIME`
;; Entry: Wds3 = device WDS3
;; Entry: Hard = a hard disk's file, with the drive in R6
;; Entry: Start = begins the request, with the drive in R6
.proc HardDevices
    li   R6, ANY_DRIVE
    jmp  Hard

    Wds1:
    li   R6, 1
    jmp  Hard

    Wds2:
    li   R6, 2
    jmp  Hard

    Time:
    seto @IsClock
    jmp  Request

    Wds3:
    li   R6, 3

    Hard:
    mov  @Wds3+2, @LastDrive            ; $0003
    clr  @IsDsk
    clr  @InDirectory
    clr  @OnFloppy

    Start:
    clr  @IsClock
    clr  @Place
    mov  R6, @DriveNumber
.endproc

;; Takes the caller's PAB, the peripheral access block of the request, and goes to the operation's routine.
;;
;; The PAB is in VDP RAM, or in the CPU's when the first byte of `NameLength` has its first bit set. In `Pab` it has the
;; form of those in the CPU's memory. The operation's bit `CPU_DATA` says that the data is in the CPU's memory.
;;
;; In: DriveNumber = the drive, or `ANY_DRIVE` in its first byte for the name of a volume.
.proc Request
    clr  @NoPab
    mov  R11, @CallerReturn
    blwp @SaveScratchpad
    li   R4, Pab
    mov  R4, R6

    Clear:
    clr  *R4+
    ci   R4, Pab + 16
    jne  Clear

    Fill:
    movb @PowerUpItem+5, *R4+           ; $20
    ci   R4, Name
    jl   Fill
    mov  @NameEnd, R1
    clr  @PabInVdp
    mov  @NameLength, R4
    jlt  PabInCpu

    ; The PAB begins ten bytes before the device's name.
    s    R4, R1
    bl   @SetVdpRead
    .dbyt -10 & $FFFF
    li   R2, PabPlaces
    li   R3, PAB_NUMBERS

    ReadNumbers:
    mov  *R2+, R6
    movb @VdpReadData, *R6
    dec  R3
    jne  ReadNumbers
    seto @Pab + CpuPab::IN_VDP
    movb *R6+, R7
    srl  R7, 8

    ReadName:
    movb @VdpReadData, *R6+
    dec  R7
    jne  ReadName

    ; Bit 6 of the operation: the data is in the CPU's memory.
    mov  @Pab, R3
    sla  R3, 2
    jnc  NameTaken
    clr  @Pab + CpuPab::IN_VDP
    seto @PabInVdp
    jmp  NameTaken

    PabInCpu:
    ; There it begins sixteen bytes before the device's name.
    ai   R1, -16
    szcb R4, R4
    mov  R4, @SavedNameLength
    s    R4, R1

    CopyNumbers:
    movb *R1+, *R6+
    ci   R6, Pab + 16
    jne  CopyNumbers

    ; One bit makes this R5 and not R1, which has the address of the name. R5 has what the caller left there.
    movb @-1(R6), R7
    srl  R7, 8

    CopyName:
    movb *R5+, *R6+
    dec  R7
    jne  CopyName

    NameTaken:
    dec  R6
    cb   @Wds1Item+9, *R6               ; $2E
    jne  SetDirectory
    seto R7

    SetDirectory:
    mov  R7, @EndsInPeriod
    abs  @IsClock
    jne  AskClock
    blwp @GetTimeFrom0
    blwp @FindBlockFrom0
    mov  R0, R0
    jne  Failed
    mov  @Pab, R6
    andi R6, $3FFF
    mov  R6, R11
    mov  R6, @Pab
    li   R0, ERROR_OPERATION << 12
    srl  R11, 8
    ci   R11, LAST_OPERATION
    jh   Failed
    sla  R11, 1
    mov  @Operations(R11), R11
    b    *R11

    AskClock:
    blwp @UseClockFrom0

    Failed:
    b    @Finish::Fail
.endproc

;; The routine of each operation of a PAB.
Operations:
    .dbyt Open                          ; 0: open
    .dbyt ToSecondBank::Close           ; 1: close
    .dbyt ToSecondBank                  ; 2: read
    .dbyt ToSecondBank::Write           ; 3: write
    .dbyt ToSecondBank::Restore         ; 4: restore
    .dbyt LoadOrSave                    ; 5: load
    .dbyt LoadOrSave                    ; 6: save
    .dbyt Delete                        ; 7: delete
    .dbyt Finish::Fail                  ; 8: scratch a record, which isn't possible
    .dbyt ToSecondBank::Status          ; 9: status

;; Where the first ten bytes of a PAB in VDP RAM go in `Pab`.
PabPlaces:
    .dbyt Pab
    .dbyt Pab + CpuPab::FLAGS
    .dbyt Pab + CpuPab::BUFFER
    .dbyt Pab + CpuPab::BUFFER+1
    .dbyt Pab + CpuPab::RECORD_LENGTH+1
    .dbyt Pab + CpuPab::COUNT+1
    .dbyt Pab + CpuPab::RECORD
    .dbyt Pab + CpuPab::RECORD+1
    .dbyt Pab + CpuPab::STATUS
    .dbyt Pab + CpuPab::NAME_LENGTH

;; Notes which sector the file's buffer has.
;;
;; In: R3 = the file's <File>. Unit = its unit. Place = its place in that.
.proc SetPlace
    mov  @Unit, @File::SECTOR_UNIT(R3)
    szcb @Dsk2Item+9, @File::PLACES(R3) ; $0F
    socb @Place+1, @File::PLACES(R3)
    b    *R11
.endproc

;; Once after power-up, on the card at the usual address: looks whether a file of the first hard disk stands for DSK1.
.proc FindEmulation
    .dbyt FileWs, FindEmulation::Enter

    Enter:
    abs  @EmulationKnown
    jne  Known
    ci   R12, CARD_CRU
    jne  Known
    blwp @SaveScratchpad
    blwp @FindEmulationFrom0
    bl   @RestoreScratchpad

    Known:
    rtwp
.endproc

;; Sets the address in VDP RAM to read from, or, with $4000 in the offset, to write to.
;;
;; In: R1 = the address, and in the first entry the word after the call = what to add.
;; Uses: R1.
;; Entry: AtR1 = with the address in R1 alone
.proc SetVdpRead
    a    *R11+, R1

    AtR1:
    swpb R1
    movb R1, *R15
    swpb R1
    movb R1, *R15
    b    *R11
.endproc

;; Writes the file's FDR, its file descriptor record.
;;
;; In: R3 = the file's <File>. R9 = the FDR.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
.proc WriteFdr
    mov  R9, @SectorBuffer
    mov  @File::UNIT(R3), @Unit
    movb @File::PLACES(R3), R0
    srl  R0, 12
    mov  R0, @Place
    blwp @WriteUnitFrom0
    b    *R11
.endproc

;; Reads an FDR of the file, and then the one before it, up to the file's first.
;;
;; In: R0 = the FDR's unit. R3 = the file's <File>. R9 = the buffer.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
;; Entry: First = goes to the first from the one in the buffer
.proc ReadFdr
    mov  R0, @Unit
    clr  @Place
    blwp @ReadUnitFrom0
    jeq  Done
    mov  @Unit, @File::UNIT(R3)
    szcb @Dsk7Item+9, @File::PLACES(R3) ; $F0

    First:
    abs  @OnFloppy
    jne  Done
    mov  R9, @SectorBuffer
    mov  @Fdr::PREVIOUS(R9), R0
    jne  ReadFdr

    ; To clear the equal bit.
    mov  R12, R12

    Done:
    b    *R11
.endproc

;; Saves the part of the scratchpad that the card uses, and puts the start of the controller's commands there.
;;
;; Entry: Save = with the bank to return to already noted
.proc SaveScratchpad
    .dbyt CardWs, SaveScratchpad::Enter

    Enter:
    mov  @OwnBank0, @CardBank           ; $0300

    Save:
    li   R6, SavedPad
    li   R7, SectorBank
    li   R3, SAVED_WORDS

    CopyPad:
    mov  *R7+, *R6+
    dec  R3
    jne  CopyPad
    mov  R12, @SectorCru
    li   R7, GplWs - 2
    li   R3, SAVED_REGISTERS

    CopyRegisters:
    mov  *R7+, *R6+
    dec  R3
    jne  CopyRegisters
    li   R7, CommandCode
    li   R6, StartCommand

    CopyCode:
    mov  *R7+, *R6+
    ci   R7, CommandCodeEnd
    jne  CopyCode
    b    @BankCode::Return
.endproc

;; Puts the scratchpad back, with the workspace of GPL but for its last registers, which it takes at the end.
;;
;; Uses: R8, R9, R10.
.proc RestoreScratchpad
    li   R10, SavedPad
    li   R9, SectorBank
    li   R8, SAVED_WORDS

    CopyPad:
    mov  *R10+, *R9+
    dec  R8
    jne  CopyPad
    li   R9, GplWs - 2
    li   R8, SAVED_REGISTERS - 3

    CopyRegisters:
    mov  *R10+, *R9+
    dec  R8
    jne  CopyRegisters
    mov  *R10+, R8
    mov  *R10+, R9
    mov  *R10, R10
    b    *R11
.endproc

;; Gives the controller a command and waits until it ends. This runs in the scratchpad, at `StartCommand`: while the
;; controller takes or gives data, the card's RAM isn't there for the processor.
;;
;; In: R0 = the command. In the entry two bytes on, output 3 stays as it is.
;; Out: R0 = the end of the command, and equal = set for success.
.proc CommandCode
    sbz  PAGE_HIGH
    movb R0, @ControllerCommand

    ; A wait of 15 shifts, for the interrupt of the command before to go.
    srl  R0, 15

    Wait:
    tb   INTERRUPT
    jne  Wait
    movb @InterruptStatus, R0
    andi R0, COMMAND_FAILED
    sbo  PAGE_HIGH
    b    *R11
.endproc

;; The mark of an FDR on a hard disk.
CommandCodeEnd:
    .byte "FI"

;; The operations load and save: the file must not be open.
;;
;; Entry: Search = finds the file by its path, and goes on with the operation
.proc LoadOrSave
    ci   R2, NO_FILE
    jne  Open::BadAttribute

    Search:
    ; The name goes to the file's block.
    clr  @Subdirectory
    li   R1, 8
    mov  R3, R5

    Clear:
    clr  *R5+
    dec  R1
    jne  Clear
    li   R2, Pab + CpuPab::NAME_LENGTH
    mov  R3, R5
    ai   R5, File::NAME
    mov  R5, R7

    CopyName:
    movb *R2+, *R7+
    ci   R2, Pab + CpuPab::NAME_LENGTH + 42
    jl   CopyName

    ; R5 goes past the device's name, and R4 has the length of what follows the period.
    mov  @Pab + CpuPab::STATUS, R4
    szcb R4, R4
    inc  R5
    mov  R5, R7
    a    @SavedNameLength, R5
    inc  R5
    s    @SavedNameLength, R4
    jeq  Open::BadAttribute
    dec  R4
    clr  @Unit
    movb @DriveNumber, R2
    jne  Open::TakePart

    FromVolume:
    abs  @OnFloppy
    jeq  Open::ReadVolume
    blwp @GetVolumeFrom0
    jeq  Open::BadAttribute

    HasVolume:
    abs  @OnFloppy
    jeq  Open::VolumeRead
    mov  R8, R11
    li   R0, Volume

    CopyVolume:
    mov  *R0+, *R11+
    ci   R0, Volume + 256
    jne  CopyVolume
    jmp  Open::VolumeRead
.endproc

;; The operation open. A name of DSK1 or a volume that ends in a period is a floppy disk's directory. Appending needs
;; records of variable length.
.proc Open
    abs  @EndsInPeriod
    jeq  CheckAppend
    abs  @InDirectory
    jeq  CheckAppend
    ci   R12, $1100
    jeq  UseFloppy
    abs  @IsDsk
    jne  FindFile::NotHere

    UseFloppy:
    bl   @UseFloppies

    CheckAppend:
    coc  @FloppyDevices::Dsk6+2, R6     ; $0006
    jne  LoadOrSave
    czc  @Finish::HasVolume+28, R6      ; $0010
    jne  LoadOrSave

    BadAttribute:
    li   R0, ERROR_ATTRIBUTE << 12

    ToFail:
    b    @Finish::Fail

    ReadVolume:
    mov  R8, @SectorBuffer
    blwp @ReadSectorFrom0
    jne  VolumeRead
    abs  @InDirectory
    jeq  ToFail
    b    @FindFile::CheckFloppy

    VolumeRead:
    mov  @Unit, @DirectoryUnit
    inc  @Unit
    abs  @OnFloppy
    jne  ToWithoutName
    mov  @Directory::INDEX(R8), @Unit
    abs  @InDirectory
    jne  WholePath

    ToWithoutName:
    b    @WithoutName

    WholePath:
    mov  R7, R5
    mov  @Pab + CpuPab::STATUS, R4
    szcb R4, R4

    TakePart:
    ; The next part of the path goes to `Name`, up to a period.
    li   R10, Name
    mov  R10, R2

    FillName:
    movb @PowerUpItem+5, *R10+          ; $20
    ci   R10, Name + NAME_SIZE
    jne  FillName

    NextCharacter:
    mov  R4, R4
    jeq  FindFile
    b    @NextPart
.endproc

;; Looks for the file in the directory that the path has led to.
;;
;; Entry: CheckFloppy = starts again with the floppy drives, for a DSK1 or a volume's name
;; Entry: NoSuchFile = ends for a file that isn't there
;; Entry: NotHere = ends so that the console looks for the device on the next card
.proc FindFile
    movb @DriveNumber, R10
    jne  Open::BadAttribute
    mov  R8, @File::BUFFER(R3)
    mov  R9, @File::FDR(R3)
    mov  @Unit, @File::INDEX(R3)
    mov  @Directory::FILES(R8), R11
    mov  R11, @EntryCounts
    srl  R11, 8
    mov  R8, @SectorBuffer
    blwp @ReadUnitFrom0
    jeq  ToFail
    mov  R9, @SectorBuffer
    mov  R8, R10
    abs  @OnFloppy
    jeq  Look
    li   R11, FLOPPY_FILES

    Look:
    blwp @FindNameFrom0
    jne  NotFound
    b    @FileFound

    NotFound:
    mov  R0, R0
    jeq  Missing
    abs  @InDirectory
    jeq  ToFail

    NotHere:
    dect @CallerReturn
    b    @Finish::Leave

    Missing:
    cb   R6, @FloppyDevices::Dsk7+3     ; $07
    jeq  ToSuccess
    abs  @InDirectory
    jeq  NoDirectory
    movb R6, R6
    jeq  OpenMissing
    cb   R6, @FloppyDevices::Dsk6+3     ; $06
    jne  LoadMissing

    CheckFloppy:
    abs  @IsDsk
    jne  OnlyFirstCard

    ToFloppy:
    bl   @UseFloppies

    TryAgain:
    b    @LoadOrSave::Search

    OpenMissing:
    abs  @IsDsk
    jeq  ToFloppy
    abs  @Emulating
    jne  FileError

    OnlyFirstCard:
    ci   R12, CARD_CRU
    jne  NotHere
    jmp  ToFloppy

    LoadMissing:
    abs  @IsDsk
    jeq  ToFloppy
    ci   R12, CARD_CRU
    jne  NotHere
    abs  @Emulating
    jeq  ToFloppy
    jmp  NoSuchFile

    NoDirectory:
    cb   R6, @FloppyDevices::Dsk6+3     ; $06
    jeq  CreateFile
    movb R6, R6
    jeq  OpenNew

    TryHard:
    ; The file that stands for DSK1 doesn't have it: try the directory DSK1.
    seto @InDirectory
    clr  @OnFloppy
    clr  @File::FLOPPY(R3)
    abs  @IsDsk
    jeq  NoSuchFile
    abs  @Emulating
    jne  TryAgain

    NoSuchFile:
    cb   R6, @Wds3Item+9                ; $09
    jeq  StatusMissing

    FileError:
    li   R0, ERROR_FILE << 12

    ToFail:
    b    @Finish::Fail

    StatusMissing:
    movb @CallLrItem+7, @Pab + CpuPab::STATUS ; $80

    ToSuccess:
    b    @Finish

    OpenNew:
    ; A file that is opened to read has to be there.
    coc  @FloppyDevices::Dsk4+2, R6     ; $0004
    jne  CreateFile
    coc  @HardDevices::Wds2+2, R6       ; $0002
    jne  TryHard
.endproc

;; Creates the file: takes a unit for its FDR, puts that in the directory's index, which is in the order of the names,
;; and counts it in the directory's record.
;;
;; In: R2 = the place in the index. R3 = the file's <File>. R8 = the index. R9 = the buffer for the FDR.
.proc CreateFile
    li   R0, ERROR_SPACE << 12

    ; The index has no room for more than 127.
    mov  @LAST_FILE(R8), R11
    jne  FindFile::ToFail
    clr  R0
    mov  R9, R1
    li   R5, 1
    blwp @TakeUnitsFrom0
    mov  R0, R0
    jne  FindFile::ToFail
    mov  R8, R7
    ai   R7, $0100
    mov  R1, R10

    Insert:
    mov  *R2, R11
    mov  R10, *R2+
    mov  R11, R10
    c    R7, R2
    jne  Insert
    dect R2
    mov  R10, *R2
    mov  @File::INDEX(R3), @Unit
    mov  R8, @SectorBuffer
    blwp @WriteUnitFrom0
    jeq  FindFile::ToFail
    abs  @OnFloppy
    jne  NewFdr
    mov  R10, @Unit
    blwp @ReadUnitFrom0
    jeq  FindFile::ToFail
    ab   @HardDevices::Wds1+3, @Directory::FILES(R8) ; $01
    blwp @WriteUnitFrom0
    jeq  FindFile::ToFail
.endproc

;; Fills the file's block and its FDR.
;;
;; In: R1 = the FDR's unit. R3 = the file's <File>. R8 and R9 = the buffers.
.proc NewFdr
    mov  R3, R7
    seto *R7
    inc  R7
    movb @DriveNumber+1, *R7+
    mov  R1, *R7+
    li   R11, 7

    ClearBlock:
    clr  *R7+
    dec  R11
    jne  ClearBlock
    mov  @Now, *R7+
    mov  @Today, *R7+
    c    *R7+, *R7+
    mov  R8, *R7+
    mov  R9, *R7+
    mov  R9, R7
    li   R5, Name

    CopyName:
    mov  *R5+, *R7+
    ci   R5, Name + NAME_SIZE
    jne  CopyName
    li   R5, (256 - NAME_SIZE) / 2

    ClearFdr:
    clr  *R7+
    dec  R5
    jne  ClearFdr
    li   R2, Today
    mov  *R2, @Fdr::CREATED + 2(R9)
    mov  *R2+, @Fdr::UPDATED + 2(R9)
    mov  *R2, @Fdr::CREATED(R9)
    mov  *R2, @Fdr::UPDATED(R9)
    abs  @OnFloppy
    jne  Operation
    mov  @File::INDEX(R3), @Fdr::INDEX(R9)
    mov  @CommandCodeEnd, @Fdr::MARK(R9) ; $4649

    Operation:
    cb   R6, @FloppyDevices::Dsk6+3     ; $06
    jeq  Save
    cb   R6, @CallDtItem+7              ; $35
    jeq  Direct

    ; To open the file.
    b    @OpenOutput

    Direct:
    li   R0, 2                          ; BANK3_WRITE_FILE
    b    @BankCode::InBank3
.endproc

;; The operation save: writes a program from memory to a file, a sector at a time.
;;
;; In: R3 = the file's <File>. R9 = its FDR.
;; Entry: WriteFdrOnly = for a program without a byte
.proc Save
    mov  R9, R7
    ai   R7, $0C
    mov  @NextSector+8, *R7+            ; $0100
    inct R7
    movb @Pab + CpuPab::RECORD+1, *R7

    ; R5 = the last sector.
    mov  @Pab + CpuPab::RECORD, R5
    jeq  WriteFdrOnly
    swpb R5
    movb R5, R5
    jne  Sectors
    dec  R5

    Sectors:
    szcb R5, R5
    clr  R4
    blwp @FindFileSectorFrom0
    mov  R0, R0
    jne  Finish::Fail
    abs  @OnFloppy
    jne  SetSize
    socb @FloppySectorItem+5, @Fdr::FLAGS(R9) ; $10
    mov  @Fdr::PREVIOUS(R9), R0
    jeq  SetSize
    bl   @WriteFdr
    jeq  Finish::Fail
    bl   @ReadFdr::First
    jeq  Finish::Fail

    SetSize:
    inc  R5
    mov  R5, @Fdr::SECTORS(R9)
    bl   @WriteFdr
    jeq  Finish::Fail
    mov  @Pab + CpuPab::BUFFER, R1
    movb @Pab + CpuPab::IN_VDP, R7
    jeq  Copy
    bl   @SetVdpRead::AtR1

    Copy:
    mov  R5, R10
    clr  R5
    clr  R4

    NextSector:
    blwp @FindFileSectorFrom0
    mov  R8, R7
    li   R11, 256
    movb @Pab + CpuPab::IN_VDP, R0
    jne  FromVdp

    FromCpu:
    movb *R1+, *R7+
    dec  R11
    jne  FromCpu
    jmp  Write

    FromVdp:
    movb @VdpReadData, *R7+
    dec  R11
    jne  FromVdp

    Write:
    mov  R8, @SectorBuffer
    blwp @WriteUnitFrom0
    jeq  Finish::Fail
    inc  R5
    dec  R10
    jne  NextSector
    jmp  Finish

    WriteFdrOnly:
    bl   @WriteFdr
.endproc

;; Ends a request: gives the PAB back with the error, and goes back to the console.
;;
;; Entry: Fail = keeps the file open, with the error in R0
;; Entry: Success = without another error
;; Entry: Leave = without a PAB
;; Entry: Free = frees the file's block, with the error in R0
.proc Finish
    clr  R0

    Free:
    clr  *R3

    Fail:
    socb R0, @Pab + CpuPab::ERROR

    Success:
    mov  @VolumeChanged, R4
    jeq  HasVolume
    blwp @KeepVolumeFrom0

    HasVolume:
    abs  @NoPab
    jne  Leave
    mov  @SavedNameEnd, R1
    s    @SavedNameLength, R1
    movb @Pab + CpuPab::IN_VDP, R7
    jne  ToVdp
    abs  @PabInVdp
    jne  ToVdp
    li   R2, 16
    s    R2, R1
    li   R3, Pab

    ToCpu:
    movb *R3+, *R1+
    dec  R2
    jne  ToCpu

    ; Set again the bit that says where the PAB is.
    ab   @CallLrItem+7, @SavedNameLength ; $80
    jmp  Leave

    ToVdp:
    ; From the second byte of the PAB, to write.
    bl   @SetVdpRead
    .dbyt $4000 - 9

    ; The error goes to the first three bits.
    movb @Pab + CpuPab::ERROR, R1
    sla  R1, 1
    andi R1, $E000
    ab   R1, @Pab + CpuPab::FLAGS
    li   R5, PAB_NUMBERS - 2
    li   R4, PabResults

    NextByte:
    mov  *R4+, R6
    movb *R6, @VdpWriteData
    dec  R5
    jne  NextByte

    Leave:
    bl   @RestoreScratchpad
    mov  @CallerReturn, R11
    inct R11
    clr  R8
    b    *R11
.endproc

;; Where the second to ninth bytes of a PAB in VDP RAM come from.
PabResults:
    .dbyt Pab + CpuPab::FLAGS
    .dbyt Pab + CpuPab::BUFFER
    .dbyt Pab + CpuPab::BUFFER+1
    .dbyt Pab + CpuPab::RECORD_LENGTH+1
    .dbyt Pab + CpuPab::COUNT+1
    .dbyt Pab + CpuPab::RECORD
    .dbyt Pab + CpuPab::RECORD+1
    .dbyt Pab + CpuPab::STATUS

;; Takes a part of the path, and goes to that volume or directory.
;;
;; In: R2 = the place in `Name`. R4 = how many characters of the path are left. R5 = where they are.
.proc NextPart
    li   R0, ERROR_ATTRIBUTE << 12
    dec  R4
    movb *R5+, R1
    jlt  PartEnd
    cb   R1, @PowerUpItem+5             ; $20
    jeq  Finish::Fail
    cb   R1, @Wds1Item+9                ; $2E
    jeq  PartEnd
    ci   R2, Name + NAME_SIZE
    jeq  Finish::Fail
    movb R1, *R2+
    b    @Open::NextCharacter

    PartEnd:
    ; A period without a name before it is an error.
    ci   R2, Name
    jeq  Finish::Fail

    ; A drive is known: this is a directory.
    movb @DriveNumber, R2
    jeq  InVolume

    ; The name of a volume: look at each drive. A card at another address begins with DSK5.
    li   R2, 1
    c    @LastDrive, @FloppyDevices::Dsk8+2 ; $0008
    jne  NextDrive
    c    *R2+, *R2+                     ; Adds 4.

    NextDrive:
    mov  R2, @DriveNumber
    abs  @OnFloppy
    jeq  HardVolume
    li   R11, Volume
    blwp @GetVolumeFrom0
    jmp  Compare

    OtherVolume:
    inc  R2
    c    R2, @LastDrive
    jle  NextDrive
    abs  @OnFloppy
    jne  NotHere

    NoVolume:
    li   R0, ERROR_FILE << 12

    ToFail:
    jmp  Finish::Fail

    HardVolume:
    mov  R8, @SectorBuffer
    mov  R8, R11
    blwp @ReadSectorFrom0

    Compare:
    jeq  OtherVolume
    li   R7, Name

    CompareName:
    c    *R7+, *R11+
    jne  OtherVolume
    ci   R7, Name + NAME_SIZE
    jne  CompareName
    b    @LoadOrSave::HasVolume

    InVolume:
    abs  @OnFloppy
    jeq  HardDirectory

    ; A floppy disk has directories only in its main one.
    abs  @Subdirectory
    jne  NoVolume
    li   R10, Volume + FloppyVolume::DIRECTORIES - FLOPPY_DIRECTORY_SIZE

    NextDirectory:
    ai   R10, FLOPPY_DIRECTORY_SIZE
    ci   R10, Volume + FloppyVolume::BITMAP
    jeq  NoVolume
    mov  R10, R2
    li   R0, Name

    CompareDirectory:
    c    *R0+, *R2+
    jne  NextDirectory
    ci   R0, Name + NAME_SIZE
    jne  CompareDirectory
    mov  *R2, @Unit
    jmp  UseDirectory

    HardDirectory:
    mov  R8, R10
    ai   R10, Directory::LIST
    mov  @Directory::FILES(R8), R11
    szcb R11, R11
    mov  R9, @SectorBuffer
    blwp @FindNameFrom0
    jeq  Found
    mov  R0, R0
    jne  ToFail
    abs  @InDirectory
    jne  NoDirectory

    ToNoSuchFile:
    b    @FindFile::NoSuchFile

    NoDirectory:
    abs  @IsDsk
    jne  FirstOnly
    seto @DriveNumber

    ToFloppy:
    b    @FindFile::ToFloppy

    FirstOnly:
    ci   R12, CARD_CRU
    jne  NotHere
    abs  @Emulating
    jne  ToNoSuchFile
    jmp  ToFloppy

    NotHere:
    b    @FindFile::NotHere

    Found:
    mov  @Unit, @DirectoryUnit
    mov  @Directory::INDEX(R9), @Unit
    mov  R9, R10

    UseDirectory:
    mov  R10, @Subdirectory

    ; Swap R8 and R9.
    xor  R8, R9
    xor  R9, R8
    xor  R8, R9
.endproc

;; Ends the path at a directory, when R4 is 0: sets the current one, or opens it to read it as a file. Else goes on with
;; the next part.
.proc WithoutName
    mov  R4, R4
    jeq  AtDirectory
    b    @Open::TakePart

    AtDirectory:
    cb   R6, @TimeItem+9                ; $37
    jl   OpenDirectory
    jh   ReadIndex

    ; Set the current directory.
    mov  @DriveNumber, R1
    sla  R1, 2
    movb @Pab + CpuPab::NAME_LENGTH, @CurrentPaths + 3(R1)
    mov  @DirectoryUnit, @CurrentPaths(R1)
    movb R1, @SavedResult
    jmp  ToSuccess

    OpenDirectory:
    ; A directory opens only as an internal file with fixed records, to read.
    li   R0, ERROR_ATTRIBUTE << 12
    ci   R6, FILE_INTERNAL | MODE_INPUT | FILE_RELATIVE
    jeq  CheckLength
    ci   R6, FILE_INTERNAL | MODE_INPUT
    jne  NextPart::ToFail

    CheckLength:
    mov  @Pab + CpuPab::RECORD_LENGTH, R11
    jne  HasLength
    mov  @HasLength+2, @Pab + CpuPab::RECORD_LENGTH ; $0092
    jmp  CheckLength

    HasLength:
    ci   R11, DIRECTORY_RECORD
    jne  NextPart::ToFail

    ReadIndex:
    mov  @Subdirectory, @File::END_HIGH(R3)
    mov  R9, @SectorBuffer
    blwp @ReadUnitFrom0
    jeq  FileFound::ToFail
    mov  R8, @File::BUFFER(R3)
    mov  R9, @File::FDR(R3)
    clr  @Pab + CpuPab::RECORD
    movb R6, R6
    jeq  KeepOpen
    li   R0, BANK1_DIRECTORY
    b    @ToSecondBank::Go

    KeepOpen:
    seto *R3
    movb @DriveNumber+1, @File::DRIVE(R3)

    ToSuccess:
    b    @Finish::Success
.endproc

;; Goes on with a file that is there, with the operation.
;;
;; In: R3 = the file's <File>. R9 = its FDR.
.proc FileFound
    mov  @Unit, @File::UNIT(R3)
    clr  R2
    movb @Fdr::FLAGS(R9), R2
    cb   R6, @Wds3Item+9                ; $09
    jne  CheckProtected

    ; Status: the bits of the file's flags go to where the status has them.
    mov  R2, R1
    sla  R2, 3
    srl  R1, 5
    socb R1, R2
    andi R2, $5C00
    movb R2, @Pab + CpuPab::STATUS

    ToSuccess:
    b    @Finish

    CheckProtected:
    sla  R2, 5
    jnc  Allowed
    cb   R6, @FloppyDevices::Dsk6+3     ; $06
    jne  CheckDelete

    Protected:
    li   R0, ERROR_PROTECTED << 12

    ToFail:
    b    @Finish::Fail

    CheckDelete:
    cb   R6, @FloppyDevices::Dsk7+3     ; $07
    jeq  Protected

    ; A protected file opens only to read.
    movb R6, R6
    jne  Allowed
    coc  @FloppyDevices::Dsk4+2, R6     ; $0004
    jne  Protected
    czc  @HardDevices::Wds2+2, R6       ; $0002
    jne  Protected

    Allowed:
    cb   R6, @FloppyDevices::Dsk7+3     ; $07
    jne  NotDelete
    b    @Delete::Closed

    NotDelete:
    cb   R6, @FloppyDevices::Dsk6+3     ; $06
    jne  NotSave
    b    @Delete::Units

    NotSave:
    cb   @Wds2Item+9, R6                ; $05
    jeq  Load

    ; To open the file.
    b    @OpenFile
.endproc

;; The operation load: reads a program into memory.
;;
;; In: R3 = the file's <File>. R9 = its FDR.
.proc Load
    li   R0, ERROR_ATTRIBUTE << 12
    sla  R2, 3
    jnc  FileFound::ToFail
    mov  @Fdr::SECTORS(R9), R2
    movb @Fdr::END_OFFSET(R9), R11
    jeq  CheckSize
    dec  R2

    CheckSize:
    li   R0, ERROR_SPACE << 12
    movb R2, R2
    jne  FileFound::ToFail
    movb R11, R2
    swpb R2
    c    R2, @Pab + CpuPab::RECORD
    jh   FileFound::ToFail

    ; R4 is 0 here.
    mov  R2, @Pab + CpuPab::COUNT(R4)
    jeq  Done
    movb R2, @Pab + CpuPab::RECORD_LENGTH+1(R4)
    mov  @Pab + CpuPab::BUFFER, R1
    movb @Pab + CpuPab::IN_VDP, R7
    jeq  Start
    bl   @SetVdpRead
    .dbyt $4000

    Start:
    clr  R5
    clr  R4

    NextSector:
    li   R11, 256
    mov  R8, R7
    blwp @FindFileSectorFrom0
    mov  R0, R0
    jne  FileFound::ToFail
    mov  R8, @SectorBuffer
    blwp @ReadUnitFrom0
    jeq  FileFound::ToFail
    ai   R2, -256
    jgt  Copy
    ai   R2, 256
    mov  R2, R11
    clr  R2

    Copy:
    movb @Pab + CpuPab::IN_VDP, R10
    jne  ToVdp

    ToCpu:
    movb *R7+, *R1+
    dec  R11
    jne  ToCpu
    jmp  Copied

    ToVdp:
    movb *R7+, @VdpWriteData
    dec  R11
    jne  ToVdp

    Copied:
    inc  R5
    mov  R2, R2
    jne  NextSector

    Done:
    jmp  FileFound::ToSuccess
.endproc

;; Opens a new or an emptied file to write to it.
;;
;; In: R3 = the file's <File>. R9 = its FDR.
;; Entry: SetRecords = goes on with the length of the records
.proc OpenOutput
    bl   @GetType
    movb R5, @Fdr::FLAGS(R9)

    SetLength:
    movb @Pab + CpuPab::RECORD_LENGTH+1, @Fdr::RECORD_LENGTH(R9)
    jne  SetRecords
    movb @Dsk3Item+9, @Pab + CpuPab::RECORD_LENGTH+1 ; $50
    jmp  SetLength

    SetRecords:
    mov  @Pab + CpuPab::RECORD_LENGTH, R5
    coc  @Finish::HasVolume+28, R6      ; $0010
    jne  Divide
    inc  R5

    Divide:
    ; How many records a sector has. One of variable length has a byte more, its length.
    clr  R10
    li   R11, 256
    div  R5, R10
    swpb R10
    movb R10, @Fdr::SECTOR_RECORDS(R9)

    ; Take sectors for as many records as the program asks for.
    swpb R10
    mov  @Pab + CpuPab::RECORD, R5
    jeq  Ready
    clr  R4
    div  R10, R4
    mov  R5, R5
    jne  Extend
    dec  R4

    Extend:
    mov  R4, R5
    clr  R4
    blwp @FindFileSectorFrom0
    mov  R0, R0
    jne  OpenFile::ToFree

    Ready:
    bl   @WriteFdr
    clr  @Pab + CpuPab::RECORD
    b    @Finish::Success
.endproc

;; Opens a file that is there, if its type is the one that the program asks for.
;;
;; In: R3 = the file's <File>. R9 = its FDR.
.proc OpenFile
    bl   @GetType
    seto *R3
    movb @DriveNumber+1, @File::DRIVE(R3)
    mov  @Fdr::UPDATED(R9), @File::UPDATED + 2(R3)
    mov  @Fdr::UPDATED + 2(R9), @File::UPDATED(R3)
    mov  @Fdr::SECTORS(R9), @File::SECTORS(R3)
    movb @Fdr::EXTENDED(R9), R7
    srl  R7, 4
    socb R7, @File::SECTORS_HIGH(R3)

    ; To write only: the file is emptied. On a floppy disk it is made again.
    coc  @HardDevices::Wds2+2, R6       ; $0002
    jne  CheckType
    czc  @FloppyDevices::Dsk4+2, R6     ; $0004
    jne  CheckType
    abs  @OnFloppy
    jne  Delete::Units
    clr  @Fdr::FLAGS(R9)
    clr  @Fdr::END_OFFSET(R9)
    clr  @Fdr::LAST(R9)
    szcb @Dsk2Item+9, @Fdr::EXTENDED(R9) ; $0F
    jmp  OpenOutput

    CheckType:
    movb @Fdr::FLAGS(R9), R7
    li   R0, ERROR_ATTRIBUTE << 12
    andi R7, (FLAG_VARIABLE | FLAG_INTERNAL | FLAG_PROGRAM) << 8
    cb   R5, R7
    jeq  CheckLength

    ToFree:
    b    @Finish::Free

    CheckLength:
    mov  @Pab + CpuPab::RECORD_LENGTH, R7
    jne  HasLength
    movb @Fdr::RECORD_LENGTH(R9), @Pab + CpuPab::RECORD_LENGTH+1

    HasLength:
    cb   @Fdr::RECORD_LENGTH(R9), @Pab + CpuPab::RECORD_LENGTH+1
    jne  ToFree
    mov  @Fdr::LAST(R9), R0
    swpb R0
    mov  R0, @File::END(R3)
    coc  @Finish::HasVolume+28, R6      ; $0010

    ToRecords:
    jne  OpenOutput::SetRecords
    movb @Fdr::END_OFFSET(R9), @File::END_OFFSET(R3)
    clr  R4
    abs  @OnFloppy
    jne  CheckMode
    movb @Fdr::EXTENDED(R9), R4
    andi R4, $0F00
    movb R4, @File::END_HIGH(R3)

    CheckMode:
    coc  @FloppyDevices::Dsk6+2, R6     ; $0006
    jne  ToRecords

    ; To append, from the end of the file.
    mov  @File::END(R3), R5
    mov  R5, @File::POSITION(R3)
    movb @Fdr::END_OFFSET(R9), @File::OFFSET(R3)
    movb R4, @File::POSITION_HIGH(R3)
    srl  R4, 8
    jne  HasSectors
    mov  R5, R5
    jeq  ToRecordsToo

    HasSectors:
    dec  R5
    joc  ReadLast
    dec  R4

    ReadLast:
    blwp @FindFileSectorFrom0
    mov  R0, R0
    jne  ToFree
    mov  R8, @SectorBuffer
    blwp @ReadUnitFrom0
    jeq  ToFree
    bl   @SetPlace

    ToRecordsToo:
    b    @OpenOutput::SetRecords
.endproc

;; The operation delete.
;;
;; Entry: Closed = deletes the file from its first FDR on, with no check
;; Entry: Units = the same, with that FDR in the buffer
;; Entry: ToProtected = ends with the error of a protected file
.proc Delete
    ci   R2, NO_FILE
    jne  IsOpen
    b    @Open+6

    IsOpen:
    movb @Fdr::FLAGS(R9), R1
    sla  R1, 5
    jnc  Closed

    ToProtected:
    b    @FileFound::Protected

    Closed:
    bl   @ReadFdr::First
    jeq  OpenFile::ToFree

    Units:
    ; Free the units of each FDR, and it.
    mov  @File::UNIT(R3), @OldUnit

    NextFdr:
    mov  R9, R6
    abs  @OnFloppy
    jeq  HardFdr
    blwp @GetVolumeFrom0
    jeq  ToFree

    ; A floppy disk's FDR: groups of three bytes, with the first unit and the last one's place in the file.
    ai   R6, FLOPPY_CLUSTERS
    clr  R10
    li   R5, FLOPPY_CLUSTER_COUNT

    NextFloppyCluster:
    movb *R6+, R1
    swpb R1
    movb *R6+, R1
    movb R1, R2
    andi R1, $0FFF
    jeq  FreeFdr
    swpb R2
    movb *R6+, R2
    srl  R2, 4
    s    R10, R2
    mov  R2, R10
    blwp @FreeUnitsFrom0
    dec  R5
    jne  NextFloppyCluster

    FreeFdr:
    mov  @File::UNIT(R3), R1
    clr  R2
    blwp @FreeUnitsFrom0
    mov  R1, R0
    mov  @Pab, R6
    cb   R6, @FloppyDevices::Dsk7+3     ; $07
    jne  MakeAgain
    jmp  RemoveFile

    HardFdr:
    ; A hard disk's: groups of the first and the last unit.
    ai   R6, Fdr::CLUSTERS
    mov  R9, R5
    ai   R5, 256
    mov  @Fdr::UNITS(R9), R11
    jeq  FreeHardFdr

    NextCluster:
    c    R6, R5
    jeq  FreeHardFdr
    mov  *R6+, R1
    jeq  FreeHardFdr
    mov  *R6+, R2
    s    R1, R2

    ; R2 = the units of the group, at most as many as are left.
    inc  R2
    s    R2, R11
    joc  FreeCluster
    a    R2, R11
    jeq  FreeHardFdr
    mov  R11, R2

    FreeCluster:
    dec  R2
    blwp @FreeUnitsFrom0
    mov  R0, R0
    jeq  NextCluster

    ToFree:
    b    @Finish::Free

    FreeHardFdr:
    mov  @File::UNIT(R3), R1
    clr  R2
    blwp @FreeUnitsFrom0
    mov  R0, R0
    jne  ToFree
    mov  @Fdr::NEXT(R9), @File::UNIT(R3)
    jeq  AllFreed
    mov  @Fdr::EXTENDED(R9), R1
    andi R1, $0F
    mov  R1, @Place
    mov  R9, @SectorBuffer
    mov  @File::UNIT(R3), @Unit
    blwp @ReadUnitFrom0
    jeq  ToFree
    jmp  NextFdr

    AllFreed:
    szcb @8(R9), @8(R9)
    mov  @Pab, R6
    cb   R6, @FloppyDevices::Dsk7+3     ; $07
    jeq  RemoveFile
    mov  @OldUnit, R0
    mov  @Fdr::INDEX(R9), @OldUnit
    mov  R8, R1

    MakeAgain:
    ; Not to delete the file but to write it anew: take a unit for the FDR.
    li   R5, 1
    blwp @TakeUnitsFrom0
    mov  R0, R0
    jne  ToFree
    b    @NewFdr
.endproc

;; Takes the file out of the directory's index, and off its count.
;;
;; In: R3 = the file's <File>. R8 = a buffer. OldUnit = the FDR's unit.
.proc RemoveFile
    ; The index begins with the first file.
    mov  @File::INDEX(R3), @Unit
    mov  R8, @SectorBuffer
    clr  @Place
    blwp @ReadUnitFrom0
    jeq  Delete::ToFree
    mov  @OldUnit, R5
    mov  R8, R7
    clr  R6

    Find:
    c    *R7+, R5
    jeq  CheckEnd
    inct R6
    jmp  Find

    Remove:
    mov  *R7+, @-4(R7)
    inct R6

    CheckEnd:
    ci   R6, LAST_FILE
    jne  Remove
    clr  @-2(R7)
    blwp @WriteUnitFrom0
    jeq  Delete::ToFree
    abs  @OnFloppy
    jne  Delete::ToFree
    mov  @OWNER(R8), @Unit
    blwp @ReadUnitFrom0
    jeq  Delete::ToFree
    ab   @Request::CopyNumbers+10, @Directory::FILES(R8) ; $FF
    blwp @WriteUnitFrom0
    jmp  Delete::ToFree
.endproc

;; Makes the flags of an FDR from those of a PAB.
;;
;; In: R6 = the operation and the flags.
;; Out: R5 = the flags, in the high byte.
.proc GetType
    clr  R5
    coc  @Finish::HasVolume+28, R6      ; $0010
    jne  CheckInternal
    socb @CallLrItem+7, R5              ; $80

    CheckInternal:
    coc  @FloppyDevices::Dsk8+2, R6     ; $0008
    jne  Done
    socb @CallDtItem+4, R5              ; $02

    Done:
    b    *R11
.endproc

;; Goes on with the floppy drives.
;;
;; In: R3 = the file's <File>.
.proc UseFloppies
    seto @OnFloppy
    clr  @InDirectory
    seto @File::FLOPPY(R3)
    abs  @IsDsk
    jne  Done
    seto @DriveNumber

    Done:
    b    *R11
.endproc

;; The place of <BankCode> in the ROM.
BankCodeInRom:
    .logicalorg $5000

;; The code that changes the ROM's bank. It runs in the card's RAM, at $5000. R0 has a routine's place in its bank's
;; table, and the word before the workspace gets the bank to return to.
;;
;; Entry: Select = selects the bank in R1, and goes to the routine
;; Entry: Return = goes back to the caller of a `blwp`, in the bank before the workspace
;; Entry: InBank1 = goes to a routine of the second bank
;; Entry: InBank0 = goes to a routine of the first bank
;; Entry: InBank3 = goes to a routine of the fourth bank
.proc BankCode
    stwp R1
    mov  @OwnBank0, @-2(R1)             ; $0300
    li   R1, BANK_2

    Select:
    ldcr R1, 5
    mov  R0, R1
    mov  @Header(R1), R1
    b    *R1

    Return:
    stwp R1
    ldcr @-2(R1), 5
    rtwp

    InBank1:
    li   R1, BANK_1
    jmp  Select

    InBank0:
    li   R1, BANK_0
    ldcr R1, 5
    mov  R0, R1
    mov  @Bank0Routines(R1), R1
    b    *R1

    InBank3:
    li   R1, BANK_3
    jmp  Select
.endproc

    .logicalorg

;; Puts <BankCode> in the card's RAM, and goes on in the fourth bank.
.proc SetUp
    .dbyt CardWs, SetUp::Enter

    Enter:
    li   R4, BankCodeInRom
    li   R5, BankCode

    Copy:
    mov  *R4+, *R5+
    ci   R4, SetUp
    jl   Copy
    mov  @GplWsR12, R12
    li   R0, BANK3_POWER_UP
    jmp  FindBlockFrom0::FromSetUp
.endproc

;; At power-up.
;;
;; Entry: Leave = goes back to the caller
.proc PowerUp
    blwp @SetUp

    Leave:
    b    *R11
.endproc

;; Reads a sector, given by its unit: <UnitAccess::Read>.
.proc ReadUnitFrom0
    .dbyt SectorWs, ReadUnitFrom0::Enter

    Enter:
    clr  R0                             ; BANK2_READ_UNIT
    jmp  FindEmulationFrom0::Go
.endproc

;; Writes a sector, given by its unit.
.proc WriteUnitFrom0
    .dbyt SectorWs, WriteUnitFrom0::Enter

    Enter:
    li   R0, BANK2_WRITE_UNIT
    jmp  FindEmulationFrom0::Go
.endproc

;; Reads a sector, given by its number.
.proc ReadSectorFrom0
    .dbyt SectorWs, ReadSectorFrom0::Enter

    Enter:
    li   R0, BANK2_READ_SECTOR
    jmp  FindEmulationFrom0::Go
.endproc

;; Writes a sector, given by its number. Not used.
.proc WriteSectorFrom0
    .dbyt SectorWs, WriteSectorFrom0::Enter

    Enter:
    li   R0, BANK2_WRITE_SECTOR
    jmp  FindEmulationFrom0::Go
.endproc

;; Reads the clock.
.proc GetTimeFrom0
    .dbyt CardWs, GetTimeFrom0::Enter

    Enter:
    li   R0, BANK2_GET_TIME
    jmp  FindEmulationFrom0::Go
.endproc

;; An operation of the device `TIME`.
;;
;; Out: R0 = 0, or an error.
.proc UseClockFrom0
    .dbyt CardWs, UseClockFrom0::Enter

    Enter:
    li   R0, BANK2_USE_CLOCK
    mov  @Pab, R6
    movb R6, R6
    jne  FindEmulationFrom0::Go

    ; To open it: an internal file with records of 18 bytes, fixed or variable.
    li   R0, ERROR_ATTRIBUTE << 12
    ci   R6, FILE_INTERNAL
    jeq  CheckLength
    ci   R6, FILE_INTERNAL | FILE_VARIABLE
    jne  Done

    CheckLength:
    mov  @Pab + CpuPab::RECORD_LENGTH, R10
    jne  HasLength
    mov  @HasLength+2, @Pab + CpuPab::RECORD_LENGTH ; $0012
    jmp  CheckLength

    HasLength:
    ci   R10, CLOCK_RECORD
    jne  Done
    clr  R0

    Done:
    mov  R0, *R13
    rtwp
.endproc

;; Looks for a name in a directory's index.
.proc FindNameFrom0
    .dbyt CardWs, FindNameFrom0::Enter

    Enter:
    li   R0, BANK2_FIND_NAME
    jmp  FindEmulationFrom0::Go
.endproc

;; Takes units that are free.
.proc TakeUnitsFrom0
    .dbyt CardWs, TakeUnitsFrom0::Enter

    Enter:
    li   R0, BANK2_TAKE_UNITS
    jmp  FindEmulationFrom0::Go
.endproc

;; Frees units.
.proc FreeUnitsFrom0
    .dbyt CardWs, FreeUnitsFrom0::Enter

    Enter:
    li   R0, BANK2_FREE_UNITS
    jmp  FindEmulationFrom0::Go
.endproc

;; Finds the block of an open file.
;;
;; Entry: FromSetUp = goes to the fourth bank with the routine in R0
.proc FindBlockFrom0
    .dbyt CardWs, FindBlockFrom0::Enter

    Enter:
    li   R0, BANK3_FIND_BLOCK

    FromSetUp:
    mov  @OwnBank0, @CardBank           ; $0300
    jmp  CallFiles::InBank3
.endproc

;; Finds the sector at the file's position. Not used.
.proc NextFileSectorFrom0
    .dbyt FileWs, NextFileSectorFrom0::Enter

    Enter:
    li   R0, BANK2_NEXT_SECTOR
    jmp  FindEmulationFrom0::Go
.endproc

;; Finds a sector of the file.
.proc FindFileSectorFrom0
    .dbyt FileWs, FindFileSectorFrom0::Enter

    Enter:
    li   R0, BANK2_FIND_SECTOR
    jmp  FindEmulationFrom0::Go
.endproc

;; Gets the volume information block of a floppy disk.
.proc GetVolumeFrom0
    .dbyt VolumeWs, GetVolumeFrom0::Enter

    Enter:
    li   R0, BANK2_GET_VOLUME
    jmp  FindEmulationFrom0::Go
.endproc

;; Writes that block, when it changed.
.proc KeepVolumeFrom0
    .dbyt VolumeWs, KeepVolumeFrom0::Enter

    Enter:
    li   R0, BANK2_KEEP_VOLUME
    jmp  FindEmulationFrom0::Go
.endproc

;; Looks for the file that stands for DSK1.
;;
;; Entry: Go = goes to the third bank with the routine in R0
.proc FindEmulationFrom0
    .dbyt CardWs, FindEmulationFrom0::Enter

    Enter:
    li   R0, BANK2_EMULATION

    Go:
    jmp  BankCode
.endproc

;; Operations that are in the second bank.
;;
;; Entry: Write = the operation write
;; Entry: Close = the operation close
;; Entry: Restore = the operation restore
;; Entry: Go = goes to the second bank with the routine in R0
;; Entry: Status = the operation status, for which the file doesn't have to be open
.proc ToSecondBank
    clr  R0                             ; BANK1_READ
    jmp  Go

    Write:
    li   R0, BANK1_WRITE
    jmp  Go

    Close:
    li   R0, BANK1_CLOSE
    jmp  Go

    Restore:
    li   R0, BANK1_RESTORE

    Go:
    jmp  BankCode::InBank1

    Status:
    li   R0, BANK1_STATUS
    ci   R2, NO_FILE
    jne  Go
    b    @LoadOrSave::Search
.endproc

;; `CALL FILES`, for the card at the usual address alone.
;;
;; Entry: First = goes to the fourth bank with the routine in R0
;; Entry: Go = the same, after saving the scratchpad
;; Entry: InBank3 = the same, after both
.proc CallFiles
    li   R0, BANK3_CALL_FILES

    First:
    ci   R12, CARD_CRU
    jne  PowerUp::Leave

    Go:
    mov  R11, @CallerReturn
    blwp @SaveScratchpad

    InBank3:
    jmp  BankCode::InBank3
.endproc

;; Subprogram $16 sets the number of files that can be open.
.proc SetFiles
    li   R0, BANK3_SET_FILES
    jmp  CallFiles::First
.endproc

;; The other `CALL` statements: ILR puts the utilities in the memory expansion, LLR runs a program, LR loads one, MDM
;; starts the disk manager, and DT asks for the date and time.
;;
;; Entry: Llr = `CALL LLR`
;; Entry: Lr = `CALL LR`
;; Entry: Mdm = `CALL MDM`
;; Entry: Dt = `CALL DT`
.proc CallIlr
    li   R2, CALL_ILR
    jmp  Go

    Llr:
    li   R2, CALL_LLR
    jmp  Go

    Lr:
    li   R2, CALL_LR
    jmp  Go

    Mdm:
    li   R2, CALL_MDM
    jmp  Go

    Dt:
    li   R2, CALL_DT

    Go:
    li   R0, BANK3_CALL
    jmp  CallFiles::InBank3
.endproc

;; Not used.
Unused0:
    .res 6, $FF

;; The routines of this bank that the others go to.
Bank0Routines:
    .dbyt SaveScratchpad::Save          ; BANK0_SAVE
    .dbyt Finish::Success               ; BANK0_SUCCESS
    .dbyt FindFile::NotHere             ; BANK0_NOT_HERE
    .dbyt LoadOrSave::Search            ; BANK0_SEARCH
    .dbyt LoadOrSave::FromVolume        ; BANK0_FROM_VOLUME
    .dbyt CreateFile                    ; BANK0_CREATE_FILE
    .dbyt Delete::Closed                ; BANK0_DELETE
    .dbyt Finish::Leave+4               ; BANK0_LEAVE
    .dbyt FloppyDevices::NotHere        ; BANK0_NOT_USED

;; The bank's own number, for the outputs 0 to 4. Each bank has it here, for the return.
OwnBank0:
    .dbyt BANK_0

    ; The second bank: reading, writing and closing files, reading directories, and the loader and utilities.
    nextBank

;; The routines of this bank that the others go to.
Bank1Routines:
    .dbyt ReadOrWrite                   ; BANK1_READ
    .dbyt ReadOrWrite                   ; BANK1_WRITE
    .dbyt CloseOrRestore                ; BANK1_CLOSE
    .dbyt CloseOrRestore                ; BANK1_RESTORE
    .dbyt Status                        ; BANK1_STATUS
    .dbyt ReadDirectory::Again          ; BANK1_DIRECTORY
    .dbyt PutUtilities                  ; BANK1_UTILITIES

;; Bits of an FDR's flags, and two bytes to compare with.
Bank1Bits:
    .dbyt FLAG_PROTECTED << 8
    .dbyt FLAG_EMULATION << 8
    .byte 'W', OPERATION_DIRECTORY

;; Copies the pieces of the utilities to the memory expansion, and goes back to the fourth bank.
.proc PutUtilities
    li   R0, BANK3_AFTER_UTILITIES
    li   R1, LoaderMemory

    NextPiece:
    mov  *R1+, R2
    jeq  Done
    mov  *R1+, R6

    Copy:
    mov  *R1+, *R6+
    dect R2
    jne  Copy
    jmp  NextPiece

    Done:
    ; The program that loads others turns this card on.
    mov  R12, @LinkProgram::Return+2
    b    @BankCode::InBank3
.endproc

;; Ends a request in the first bank.
;;
;; In: R3 = the file's <File>.
;; Entry: Fail = keeps the file, with the error in R0
;; Entry: Success = without another error
;; Entry: Free = frees the file's block, with the error in R0
.proc CloseFile
    clr  R0

    Free:
    clr  *R3

    Fail:
    socb R0, @Pab + CpuPab::ERROR

    Success:
    li   R0, BANK0_SUCCESS
    b    @BankCode::InBank0
.endproc

;; Reads a sector, given by its unit: <UnitAccess::Read>.
;;
;; Entry: Go = goes to the third bank with the routine in R0
.proc ReadUnitFrom1
    .dbyt SectorWs, ReadUnitFrom1::Enter

    Enter:
    clr  R0                             ; BANK2_READ_UNIT

    Go:
    b    @BankCode
.endproc

;; Writes a sector, given by its unit.
.proc WriteUnitFrom1
    .dbyt SectorWs, WriteUnitFrom1::Enter

    Enter:
    li   R0, BANK2_WRITE_UNIT
    jmp  ReadUnitFrom1::Go
.endproc

;; Reads a sector, given by its number.
.proc ReadSectorFrom1
    .dbyt SectorWs, ReadSectorFrom1::Enter

    Enter:
    li   R0, BANK2_READ_SECTOR
    jmp  ReadUnitFrom1::Go
.endproc

;; Finds the sector at the file's position.
.proc NextFileSectorFrom1
    .dbyt FileWs, NextFileSectorFrom1::Enter

    Enter:
    li   R0, BANK2_NEXT_SECTOR
    jmp  ReadUnitFrom1::Go
.endproc

;; Finds a sector of the file.
.proc FindFileSectorFrom1
    .dbyt FileWs, FindFileSectorFrom1::Enter

    Enter:
    li   R0, BANK2_FIND_SECTOR
    jmp  ReadUnitFrom1::Go
.endproc

;; Gets the volume information block of a floppy disk.
.proc GetVolumeFrom1
    .dbyt VolumeWs, GetVolumeFrom1::Enter

    Enter:
    li   R0, BANK2_GET_VOLUME
    jmp  ReadUnitFrom1::Go
.endproc

;; Sets the address in VDP RAM to read from, or, with $4000 in the word, to write to.
;;
;; In: R1 = the address, and in the first entry the word after the call = what to add.
;; Uses: R1.
;; Entry: AtR1 = with the address in R1 alone
.proc PointVdp
    a    *R11+, R1

    AtR1:
    swpb R1
    movb R1, *R15
    swpb R1
    movb R1, *R15
    b    *R11
.endproc

;; Writes the FDR in the buffer.
;;
;; In: R3 = the file's <File>. R9 = the FDR.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
.proc PutFdr
    mov  R9, @SectorBuffer
    mov  @File::UNIT(R3), @Unit
    movb @File::PLACES(R3), R0
    srl  R0, 12
    mov  R0, @Place
    blwp @WriteUnitFrom1
    b    *R11
.endproc

;; Reads an FDR of the file, and then the one before it, up to the file's first.
;;
;; In: R0 = the FDR's unit. R3 = the file's <File>. R9 = the buffer.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
;; Entry: First = goes to the first from the one in the buffer, unless the file is on a floppy disk
.proc FetchFdr
    mov  R0, @Unit
    clr  @Place
    blwp @ReadUnitFrom1
    jeq  Done
    mov  @Unit, @File::UNIT(R3)
    szcb @CountFreeUnits+17, @File::PLACES(R3) ; $F0

    First:
    abs  @OnFloppy
    jne  Done
    mov  R9, @SectorBuffer
    mov  @Fdr::PREVIOUS(R9), R0
    jne  FetchFdr

    ; To clear the equal bit.
    mov  R12, R12

    Done:
    b    *R11
.endproc

;; Makes `Scratch` the buffer of the sectors to read.
;;
;; Out: R1 = `Scratch`.
.proc UseScratch
    ; The controller has the address with the offset of the file's page: take that off first.
    li   R1, Scratch + USUAL_OFFSET
    s    @DmaOffset, R1
    mov  R1, @SectorBuffer
    li   R1, Scratch
    b    *R11
.endproc

;; Reads a record of a directory that is open as a file, or shows a line of `CALL DIR`. The first record is the volume,
;; and the others are its files and then its directories. After the last one there is one without a name.
;;
;; In: R1 = where the record goes. R3 = the file's <File>. R8 = the directory's record or the volume's. R9 = its index.
;; Entry: Again = for `CALL DIR`
.proc ReadDirectory
    mov  @Pab + CpuPab::RECORD_LENGTH, @Pab + CpuPab::COUNT
    mov  R1, R10

    Again:
    bl   @UseScratch
    mov  R10, R1
    abs  @OnFloppy
    jeq  HasUnits

    ; A floppy disk with more than 1600 sectors has units of two, and one with more than 3200 of four.
    mov  @Volume + FloppyVolume::SECTORS, R5
    clr  R0
    ci   R5, SECTORS_BY_1
    jle  SetUnits
    inc  R0
    ci   R5, SECTORS_BY_2
    jle  SetUnits
    inc  R0

    SetUnits:
    mov  R0, @UnitShift

    HasUnits:
    mov  @Pab + CpuPab::RECORD, R10
    jne  NotFirst
    cb   R6, @Bank1Bits+5               ; $3B
    jeq  CountFree

    ; A directory of a floppy disk: its name is in the volume's block.
    mov  @File::END_HIGH(R3), R7
    jne  PutDirectory
    mov  R8, R0
    blwp @PutName
    clr  R0
    blwp @PutSigned

    CountFree:
    clr  R7
    abs  @OnFloppy
    jeq  CountHardFree
    mov  R5, R10
    mov  R10, @Name
    li   R0, 100
    li   R6, Volume + FloppyVolume::BITMAP
    bl   @CountFreeUnits
    mov  @UnitShift, R0
    jeq  Counted
    sla  R7, 0
    jmp  Counted

    CountHardFree:
    mov  @Directory::UNITS(R8), R10
    mov  R10, @Name
    clr  @Unit

    NextBitmap:
    inc  @Unit
    blwp @ReadSectorFrom1
    jeq  ToFree
    li   R0, 128
    li   R6, Scratch
    bl   @CountFreeUnits
    mov  R10, R10
    jne  NextBitmap

    Counted:
    cb   @Pab, @Bank1Bits+5             ; $3B
    jne  PutSizes
    li   R0, BANK3_SHOW_VOLUME
    b    @BankCode::InBank3

    PutSizes:
    mov  @Name, R0
    blwp @PutUnits
    mov  R7, R0
    mov  R8, R7

    PutLast:
    blwp @PutUnits
    abs  @OnFloppy
    jne  NextRecord
    mov  R7, R10
    ai   R10, Directory::CREATED
    bl   @PutDate

    NextRecord:
    inc  @Pab + CpuPab::RECORD

    ToSuccess:
    b    @CloseFile::Success

    PutDirectory:
    mov  R7, R0
    cb   @Pab, @Bank1Bits+5             ; $3B
    jne  PutDirectoryName

    ; `CALL DIR` takes the type and the size from `Name` on.
    li   R0, Name
    mov  @PutDirectoryName+6, *R0+      ; $0006
    clr  *R0+
    clr  *R0+
    mov  @PutDirectoryName+14, *R0      ; $0002
    b    @ToShowFile

    NotFirst:
    movb @Directory::FILES(R8), R7
    srl  R7, 8
    abs  @OnFloppy
    jeq  FileOrDirectory
    ci   R10, MAXIMUM_FILES + 3
    jh   End

    CountFiles:
    mov  R9, R11
    clr  R7

    NextFile:
    mov  *R11+, R0
    jeq  FileOrDirectory
    inc  R7
    jmp  NextFile

    FileOrDirectory:
    c    R7, R10
    jhe  FileRecord
    ci   R10, MAXIMUM_FILES + MAXIMUM_DIRECTORIES
    jle  DirectoryRecord

    End:
    cb   @Pab, @Bank1Bits+5             ; $3B
    jeq  LastLine
    li   R0, ERROR_END << 12

    ToFree:
    b    @CloseFile::Free

    DirectoryRecord:
    s    R7, R10
    mov  @Directory::FILES(R8), R7
    szcb R7, R7
    abs  @OnFloppy
    jeq  HardDirectory
    abs  @File::END_HIGH(R3)
    jne  NoMore
    ci   R10, 3
    jh   NoMore

    ; A floppy disk has three places for directories, of 12 bytes.
    mpy  @ToShowFile+2, R10             ; $000C
    a    R8, R11
    mov  @FloppyVolume::DIRECTORIES - 2(R11), R0
    jeq  NoMore
    mov  R11, R7
    ai   R7, FloppyVolume::DIRECTORIES - FLOPPY_DIRECTORY_SIZE
    jmp  PutDirectory

    HardDirectory:
    c    R7, R10
    jl   NoMore
    sla  R10, 1
    a    R8, R10
    mov  @Directory::LIST - 2(R10), @Unit
    blwp @ReadUnitFrom1
    jeq  ToFree
    li   R7, Scratch
    jmp  PutDirectory

    PutDirectoryName:
    blwp @PutName
    li   R0, TYPE_DIRECTORY
    blwp @PutSigned
    li   R0, 2
    blwp @PutSigned
    clr  R0
    jmp  PutLast

    NoMore:
    cb   @Pab, @Bank1Bits+5             ; $3B
    jne  PutEmpty

    LastLine:
    szcb @BasicToken, @BasicToken
    jmp  ToSuccess

    PutEmpty:
    li   R0, Bank1Bits + 2
    blwp @PutName
    li   R10, 15

    PutZero:
    clr  R0
    blwp @PutSigned
    dec  R10
    jne  PutZero
    jmp  NextRecord

    FileRecord:
    sla  R10, 1
    a    R9, R10
    mov  @-2(R10), @Unit
    blwp @ReadUnitFrom1
    jeq  ToFree
    li   R2, Scratch
    movb @Fdr::FLAGS(R2), R10

    ; The type: 1 is DISPLAY and FIXED, 2 DISPLAY and VARIABLE, 3 INTERNAL and FIXED, 4 INTERNAL and VARIABLE, 5
    ; PROGRAM, and 7 a file that can stand for DSK1.
    li   R0, TYPE_EMULATION
    clr  R7
    coc  @Bank1Bits+2, R10              ; $2000
    jeq  HasType
    mov  @Fdr::SECTORS(R2), R7
    movb @Fdr::END_OFFSET(R2), R7
    jeq  IsProgram
    dec  R7

    IsProgram:
    swpb R7
    dect R0
    coc  @Fixed::NotAtEnd+18, R10       ; $0100
    jeq  HasType
    mov  @Fdr::END_OFFSET(R2), R7
    szcb R7, R7
    mov  R7, R7
    jne  IsData
    mov  @Fdr::LONG_LENGTH(R2), R7

    IsData:
    dec  R0
    coc  @PutUtilities, R10             ; $0200
    jeq  CheckVariable
    dect R0

    CheckVariable:
    mov  R10, R10
    jlt  HasType
    dec  R0

    HasType:
    ; A protected file has a negative type.
    coc  @Bank1Bits, R10                ; $0800
    jne  PutFile
    neg  R0

    PutFile:
    mov  R0, @Name
    mov  R7, @Name + 2
    li   R6, 1

    ; The number of sectors in a unit, and the high nibble of the file's sectors.
    mov  @DriveNumber, R6
    sla  R6, 3
    mov  @DriveTables + DriveTable::PLACES(R6), R0
    srl  R0, 12
    mov  @Fdr::EXTENDED(R2), R6
    srl  R6, 12
    abs  @OnFloppy
    jeq  AddFdr
    mov  @UnitShift, R0
    clr  R6
    a    R0, R0
    jne  SetSize

    AddFdr:
    inc  R0

    SetSize:
    mov  R6, @Name + 4
    a    @Fdr::SECTORS(R2), R0
    jnc  HasSize
    inc  @Name + 4

    HasSize:
    mov  R0, @Name + 6
    cb   @Pab, @Bank1Bits+5             ; $3B
    jne  PutFileRecord
    mov  R2, R7

    ToShowFile:
    li   R0, BANK3_SHOW_FILE
    b    @BankCode::InBank3

    PutFileRecord:
    li   R0, Scratch
    blwp @PutName
    mov  @Name, R0
    blwp @PutSigned
    blwp @PutSectors
    mov  @Name + 2, R0
    blwp @PutUnsigned
    mov  R2, R7
    ai   R7, Fdr::CREATED
    mov  R7, R10
    bl   @PutDate
    c    *R7+, *R7+
    mov  R7, R10
    bl   @PutDate
    b    @NextRecord
.endproc

;; Ends with the error of the end of the file.
.proc EndOfFile
    socb @ReadDirectory::End+10, @Pab + CpuPab::ERROR ; $50
    b    @CloseOrRestore::WriteAll
.endproc

;; The operations read and write.
;;
;; In: R2 = the block's place, or `NO_FILE`. R3 = the file's <File>. R6 = the operation and the flags. R8 = the data's
;;   buffer. R9 = the FDR.
;; Entry: NotOpen = ends for a file that isn't open
.proc ReadOrWrite
    ci   R2, NO_FILE
    jne  IsOpen

    NotOpen:
    ; A floppy disk may be on another card.
    li   R0, ERROR_FILE << 12
    cb   @Pab + CpuPab::NAME, @Bank1Bits+4 ; $57
    jeq  ToFail
    li   R0, BANK0_NOT_HERE
    b    @BankCode::InBank0

    ToFail:
    b    @CloseFile::Fail

    IsOpen:
    mov  @DriveNumber, R2
    sla  R2, 3
    mov  @Pab + CpuPab::BUFFER, R1
    cb   @ReadDirectory::DirectoryRecord+23, R6 ; $03
    jne  ReadStart
    movb @Pab + CpuPab::IN_VDP, R7
    jeq  SetTime
    bl   @PointVdp::AtR1

    SetTime:
    mov  @Today, @File::UPDATED(R3)
    mov  @Now, @File::UPDATED + 2(R3)
    jmp  Started

    ReadStart:
    movb @Pab + CpuPab::IN_VDP, R7
    jeq  Started
    bl   @PointVdp
    .dbyt $4000

    Started:
    abs  @EndsInPeriod
    jeq  NotDirectory
    b    @ReadDirectory

    NotDirectory:
    coc  @CountFreeUnits+2, R6          ; $0010
    jeq  Variable
    b    @Fixed

    Variable:
    cb   R6, @ReadDirectory::PutDirectoryName+15 ; $02
    jne  WriteVariable

    ; Read a record of variable length. After the file's last one is the end.
    cb   @File::POSITION_HIGH(R3), @File::END_HIGH(R3)
    jh   EndOfFile
    jl   NotAtEnd
    c    @File::POSITION(R3), @File::END(R3)
    jh   EndOfFile
    jl   NotAtEnd
    cb   @File::OFFSET(R3), @File::END_OFFSET(R3)
    jhe  EndOfFile

    NotAtEnd:
    movb @File::OFFSET(R3), R10
    jeq  NextSector
    srl  R10, 8
    a    R8, R10
    clr  @Pab + CpuPab::COUNT

    NextLength:
    movb *R10+, R11
    jeq  Copied
    cb   R11, @CountFreeUnits+10        ; $FF
    jne  HasRecord
    movb @CountFreeUnits+2, @File::OFFSET(R3) ; $00
    clr  R11

    NextSector:
    blwp @NextFileSectorFrom1
    mov  R0, R0
    jne  ToCloseFree
    inc  @File::POSITION(R3)
    jnc  HasPosition
    inc  @File::POSITION_HIGH(R3)

    HasPosition:
    mov  R8, @SectorBuffer
    blwp @ReadUnitFrom1
    jeq  ToCloseFree
    bl   @NoteSector
    movb @CountFreeUnits+2, @File::OFFSET(R3) ; $00
    mov  R8, R10
    jmp  NextLength

    CopyToCpu:
    movb *R10+, *R1+
    dec  R11
    jne  CopyToCpu

    Copied:
    ab   @Fixed::NotAtEnd+18, @File::OFFSET(R3) ; $01
    joc  EndOfFile
    jmp  ToSuccess

    HasRecord:
    movb R11, @Pab + CpuPab::COUNT+1
    ab   R11, @File::OFFSET(R3)
    srl  R11, 8

    CopyRecord:
    movb @Pab + CpuPab::IN_VDP, R0
    jeq  CopyToCpu

    CopyToVdp:
    movb *R10+, @VdpWriteData
    dec  R11
    jne  CopyToVdp
    jmp  Copied

    WriteVariable:
    movb @File::OFFSET(R3), R10
    jeq  NewSector

    ; There has to be room for the length, the record and the mark after it.
    srl  R10, 8
    inc  R10
    a    @Pab + CpuPab::COUNT, R10
    movb R10, R10
    jeq  PutRecord

    NewSector:
    bl   @WriteBuffer::IfChanged
    jeq  ToCloseFree
    movb @CountFreeUnits+2, @File::OFFSET(R3) ; $00
    blwp @NextFileSectorFrom1
    mov  R0, R0
    jne  ToCloseFree
    inc  @File::POSITION(R3)
    jnc  HasNewPosition
    inc  @File::POSITION_HIGH(R3)

    HasNewPosition:
    bl   @NoteSector
    movb @File::SECTORS_HIGH(R3), R4
    andi R4, $0F00
    cb   R4, @File::POSITION_HIGH(R3)
    jl   SetSectors
    jh   PutRecord
    cb   @File::POSITION(R3), @File::SECTORS(R3)
    jle  PutRecord

    SetSectors:
    movb R4, @File::SECTORS_HIGH(R3)
    mov  @File::POSITION(R3), @File::SECTORS(R3)

    PutRecord:
    movb @Pab + CpuPab::COUNT+1, R11
    movb @File::OFFSET(R3), R10
    srl  R10, 8
    a    R8, R10
    movb R11, *R10+
    jeq  PutEnd
    ab   R11, @File::OFFSET(R3)
    srl  R11, 8
    mov  R11, R2
    bl   @TakeFromCaller

    PutEnd:
    ; $FF after the last record of a sector.
    movb @CountFreeUnits+10, *R10       ; $FF
    ab   @Fixed::NotAtEnd+18, @File::OFFSET(R3) ; $01
    mov  @File::POSITION(R3), @File::END(R3)
    movb @File::OFFSET(R3), @File::END_OFFSET(R3)
    movb @File::POSITION_HIGH(R3), @File::END_HIGH(R3)

    MarkChanged:
    szcb @Fixed::NotAtEnd+18, *R3       ; $01
    socb @CountFreeUnits+17, @File::SECTORS_HIGH(R3) ; $F0

    ToSuccess:
    b    @CloseFile::Success

    ToEndOfFile:
    b    @EndOfFile

    ToCloseFree:
    b    @CloseOrRestore::Failed
.endproc

;; Reads or writes a record of fixed length.
.proc Fixed
    cb   R6, @ReadDirectory::PutDirectoryName+15 ; $02
    jne  NotAtEnd

    ; Read: the record has to be before the end.
    c    @Pab + CpuPab::RECORD, @File::END(R3)
    jhe  ReadOrWrite::ToEndOfFile

    NotAtEnd:
    c    @Pab + CpuPab::RECORD, @CountFreeUnits+10 ; $FFFF
    jeq  ReadOrWrite::ToEndOfFile
    mov  @Pab + CpuPab::RECORD_LENGTH, @Pab + CpuPab::COUNT
    clr  R10
    li   R11, 256
    div  @Pab + CpuPab::RECORD_LENGTH, R10
    mov  @Pab + CpuPab::RECORD, R5
    clr  R4
    div  R10, R4
    mov  R5, @RecordInSector
    mov  R4, R5
    clr  R4

    ; R4:R5 = the sector in the file, and `RecordInSector` = the record in it.
    blwp @FindFileSectorFrom1
    mov  R0, R0
    jne  ReadOrWrite::ToCloseFree

    ; R4 is the high word, 0, so this counts only to 1.
    inc  R4
    c    R4, @File::SECTORS(R3)
    jle  Sized
    mov  R4, @File::SECTORS(R3)

    Sized:
    mov  R8, @SectorBuffer
    c    @Unit, @File::SECTOR_UNIT(R3)
    jne  OtherSector
    movb @File::PLACES(R3), R0
    andi R0, $0F00
    cb   R0, @Place+1
    jeq  HasSector

    OtherSector:
    mov  @Place, @OtherPlace
    mov  @Unit, @OtherUnit
    bl   @WriteBuffer::IfChanged
    jeq  ReadOrWrite::ToCloseFree
    mov  @OtherPlace, @Place
    mov  @OtherUnit, @Unit
    bl   @NoteSector
    blwp @ReadUnitFrom1
    jeq  ReadOrWrite::ToCloseFree
    movb @CountFreeUnits+10, *R3        ; $FF

    HasSector:
    mov  @Pab + CpuPab::RECORD_LENGTH, R2
    mov  @RecordInSector, R10
    mpy  R2, R10
    a    R8, R11
    inc  @Pab + CpuPab::RECORD
    mov  R11, R10
    cb   R6, @ReadDirectory::PutDirectoryName+15 ; $02
    jne  Write
    mov  R2, R11
    movb @CountFreeUnits+2, @File::OFFSET(R3) ; $00
    b    @ReadOrWrite::CopyRecord

    Write:
    c    @Pab + CpuPab::RECORD, @File::END(R3)
    jl   Take
    mov  @Pab + CpuPab::RECORD, @File::END(R3)

    Take:
    bl   @TakeFromCaller
    jmp  ReadOrWrite::MarkChanged
.endproc

;; Copies bytes from the program's buffer.
;;
;; In: R1 = where they are in the CPU's memory, unless they are in VDP RAM. R2 = how many. R10 = where they go.
;; Out: R1 = after the bytes in the CPU's memory. R10 = after the place.
;; Uses: R2, R7.
.proc TakeFromCaller
    movb @Pab + CpuPab::IN_VDP, R7
    jeq  FromCpu

    FromVdp:
    movb @VdpReadData, *R10+
    dec  R2
    jne  FromVdp
    b    *R11

    FromCpu:
    movb *R1+, *R10+
    dec  R2
    jne  FromCpu
    b    *R11
.endproc

;; Writes the sector in the file's buffer, if it changed.
;;
;; In: R3 = the file's <File>. R8 = the buffer.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
;; Entry: IfChanged = begins the routine
.proc WriteBuffer
    ; The first sector of a disk has no data, so a unit of 0 is a buffer without a sector.
    mov  @File::SECTOR_UNIT(R3), @Unit
    jne  Write

    IfChanged:
    clr  R0
    cb   *R3, @ReadDirectory::FileRecord+7 ; $FE
    jne  Done
    socb @Fixed::NotAtEnd+18, *R3       ; $01
    mov  R8, @SectorBuffer
    movb @File::PLACES(R3), R0
    andi R0, $0F00
    swpb R0
    mov  R0, @Place
    jeq  WriteBuffer
    mov  @File::SECTOR_UNIT(R3), @Unit

    Write:
    blwp @WriteUnitFrom1

    Done:
    b    *R11
.endproc

;; Notes which sector the file's buffer has.
;;
;; In: R3 = the file's <File>. Unit = its unit. Place = its place in that.
.proc NoteSector
    mov  @Unit, @File::SECTOR_UNIT(R3)
    szcb @ToFloat::Convert+29, @File::PLACES(R3) ; $0F
    socb @Place+1, @File::PLACES(R3)
    b    *R11
.endproc

;; Counts the units that are free in a part of the map, where a bit is 1 for one in use.
;;
;; In: R0 = the words of the map. R6 = the map. R7 = the count so far. R10 = the units that are left on the disk.
;; Out: R7 = the count. R10 = the units after these, or 0.
;; Uses: R0, R5, R6.
.proc CountFreeUnits
    ai   R7, 16
    mov  *R6+, R5
    jeq  NextWord
    ci   R5, $FFFF
    jne  Shift
    ai   R7, -16

    NextWord:
    ai   R10, -16
    jeq  Done
    jnc  AtEnd
    dec  R0
    jne  CountFreeUnits

    Done:
    b    *R11

    AtEnd:
    clr  R10
    b    *R11

    NextBit:
    jeq  NextWord

    Shift:
    sla  R5, 1
    jnc  NextBit
    dec  R7
    jmp  Shift
.endproc

;; Puts a time and a date into the record, each as six numbers: the seconds, minutes, hour, day, month and year.
;;
;; In: R10 = the two words. The time has five bits for the hour, six for the minutes and five for the seconds, which it
;;   counts by two. The date has seven bits for the year from 1900 on or, below 80, from 2000 on, four for the month and
;;   five for the day.
;; Uses: R0, R10.
.proc PutDate
    mov  *R10, R0
    andi R0, $1F
    sla  R0, 1
    blwp @PutSigned
    mov  *R10, R0
    andi R0, $07E0
    srl  R0, 5
    blwp @PutSigned
    mov  *R10+, R0
    srl  R0, 11
    blwp @PutSigned
    mov  *R10, R0
    andi R0, $1F
    blwp @PutSigned
    mov  *R10, R0
    andi R0, $01E0
    srl  R0, 5
    blwp @PutSigned
    mov  *R10, R0
    srl  R0, 9
    ai   R0, 1900
    ci   R0, 1980
    jhe  PutYear
    ai   R0, 100

    PutYear:
    blwp @PutSigned
    b    *R11
.endproc

;; Puts a number with a sign into the record: a vector for `blwp`, as the four after it. Each number has its length, 8,
;; before it.
PutSigned:
    .dbyt CardWs, ToFloat::Signed

;; Puts a number without a sign.
PutUnsigned:
    .dbyt CardWs, ToFloat::Unsigned

;; Puts a number of units as one of sectors.
PutUnits:
    .dbyt CardWs, ToFloat

;; Puts the number of sectors that `Name` has from its fifth byte on.
PutSectors:
    .dbyt CardWs, ToFloat::FileSectors

;; Puts a name, up to its first space.
PutName:
    .dbyt CardWs, PutText

;; Makes a number of the console's form, in eight bytes: an exponent for the base 100, and seven digits. The registers
;; below are the caller's.
;;
;; In: R0 = the number. R1 = where it goes in the CPU's memory.
;; Out: R1 = after it.
;; Entry: FileSectors = for the number of sectors at `Name + 4`
;; Entry: Signed = for a number with a sign
;; Entry: Unsigned = for one without
.proc ToFloat
    abs  @OnFloppy
    jne  Unsigned
    mov  @DriveNumber, R4
    sla  R4, 3
    mov  @DriveTables + DriveTable::PLACES(R4), R4
    srl  R4, 12
    inc  R4
    mov  *R13, R0
    mpy  R4, R0
    mov  R0, R10
    mov  R1, R6

    Positive:
    clr  R3
    jmp  Convert

    FileSectors:
    mov  @Name + 4, R10
    mov  @Name + 6, R6
    jmp  Positive

    Negative:
    abs  *R13
    jmp  OneWord

    Signed:
    mov  *R13, R3
    jlt  Negative

    Unsigned:
    clr  R3

    OneWord:
    clr  R10
    mov  *R13, R6

    Convert:
    ; R10:R6 = the number.
    li   R4, Float
    mov  R4, R5
    clr  *R5+
    clr  *R5+
    clr  *R5+
    clr  *R5
    li   R2, FLOAT_EXPONENT
    li   R5, 100
    mov  R10, R10
    jeq  LowWord

    ; Four digits of base 100, for 1,000,000 and more.
    ci   R10, 1000000 >> 16
    jl   TwoDigits
    ci   R6, 1000000 & $FFFF
    jl   TwoDigits
    inc  R2
    mov  R6, R7
    mov  R10, R6
    div  R5, R6
    swpb R7
    movb R7, @4(R4)
    jmp  TwoDigits

    LowWord:
    mov  R6, R6
    jeq  Put
    c    R6, R5
    jl   PutExponent
    ci   R6, 10000
    jl   OneDigit

    TwoDigits:
    inc  R2
    mov  R6, R7
    mov  R10, R6
    div  R5, R6
    swpb R7
    movb R7, @3(R4)

    OneDigit:
    inc  R2
    mov  R6, R7
    clr  R6
    div  R5, R6
    swpb R7
    movb R7, @2(R4)

    PutExponent:
    swpb R2
    movb R2, R6
    mov  R3, R3
    jeq  Store
    neg  R6
    neg  *R13

    Store:
    mov  R6, *R4

    Put:
    li   R2, Float
    li   R6, 8
    jmp  PutText::Counted
.endproc

;; Puts a text with its length before it into the record. The registers below are the caller's.
;;
;; In: R0 = a name of up to ten characters.
;; Entry: Counted = puts R6 bytes from R2 on
.proc PutText
    mov  *R13, R0
    clr  R6

    NextCharacter:
    cb   *R0+, @Bank1Bits+2             ; $20
    jeq  HasLength
    inc  R6
    ci   R6, NAME_SIZE
    jne  NextCharacter

    HasLength:
    mov  *R13, R2

    Counted:
    mov  R6, R0
    sla  R6, 8
    movb @Pab + CpuPab::IN_VDP, R11
    jeq  ToCpu
    movb R6, @VdpWriteData

    ToVdp:
    jeq  Done
    movb *R2+, @VdpWriteData
    dec  R0
    jmp  ToVdp

    ToCpu:
    mov  @2(R13), R1
    movb R6, *R1+

    NextToCpu:
    jeq  Copied
    movb *R2+, *R1+
    dec  R0
    jmp  NextToCpu

    Copied:
    mov  R1, @2(R13)

    Done:
    rtwp
.endproc

;; The operations close and restore. What was written goes to the disk first.
;;
;; Entry: Failed = goes on after an error in R0
;; Entry: WriteAll = goes on for an open file
;; Entry: Next = goes on when all is written
.proc CloseOrRestore
    ci   R2, NO_FILE
    jne  WriteAll
    b    @ReadOrWrite::NotOpen

    Failed:
    socb R0, @Pab + CpuPab::ERROR

    WriteAll:
    coc  @ReadOrWrite::NotOpen+14, R6   ; $0004
    jne  Flush
    czc  @ReadDirectory::PutDirectoryName+14, R6 ; $0002
    jeq  Next

    Flush:
    bl   @WriteBuffer::IfChanged
    socb R0, @Pab + CpuPab::ERROR
    abs  @OnFloppy
    jne  SetEnd

    ; The number of records is in the file's first FDR.
    mov  @Fdr::PREVIOUS(R9), R1
    jeq  SetEnd
    bl   @PutFdr
    socb R0, @Pab + CpuPab::ERROR
    bl   @FetchFdr::First
    socb R0, @Pab + CpuPab::ERROR

    SetEnd:
    mov  @File::END(R3), R0
    swpb R0
    mov  R0, @Fdr::LAST(R9)
    coc  @CountFreeUnits+2, R6          ; $0010
    jne  Units
    movb @File::END_OFFSET(R3), @Fdr::END_OFFSET(R9)
    abs  @OnFloppy
    jne  SetTimes
    szcb @ToFloat::Convert+29, @Fdr::EXTENDED(R9) ; $0F
    socb @File::END_HIGH(R3), @Fdr::EXTENDED(R9)

    Units:
    abs  @OnFloppy
    jne  SetTimes
    mov  @File::SECTORS(R3), @Fdr::SECTORS(R9)
    movb @File::SECTORS_HIGH(R3), R1
    jlt  Changed
    jmp  ClearHigh

    Changed:
    socb @CountFreeUnits+3, @Fdr::FLAGS(R9) ; $10

    ClearHigh:
    andi R1, $0F00
    szcb @CountFreeUnits+17, @Fdr::EXTENDED(R9) ; $F0

    SetTimes:
    mov  @File::UPDATED + 2(R3), @Fdr::UPDATED(R9)
    mov  @File::UPDATED(R3), @Fdr::UPDATED + 2(R9)
    bl   @PutFdr
    socb R0, @Pab + CpuPab::ERROR

    Next:
    clr  @File::SECTOR_UNIT(R3)
    movb @Pab + CpuPab::ERROR, R0
    jne  ToCloseFile
    cb   @ReadOrWrite::NotOpen+15, R6   ; $04
    jeq  Status::Restore

    ToCloseFile:
    b    @CloseFile
.endproc

;; The operation status: the bits of a file that is open.
;;
;; In: R3 = the file's <File>. R9 = its FDR.
.proc Status
    mov  *R3, R1
    clr  R10
    coc  @CountFreeUnits+2, R6          ; $0010
    jne  FixedStatus
    c    @File::POSITION(R3), @File::END(R3)
    jne  SetStatus
    cb   @File::OFFSET(R3), @File::END_OFFSET(R3)
    jne  SetStatus
    cb   @File::POSITION_HIGH(R3), @File::END_HIGH(R3)
    jne  SetStatus

    AtEnd:
    ; At the end of the file: is there room on the disk for more?
    abs  @OnFloppy
    jne  FloppyMap

    ; A hard disk: look through its map for a sector with a 0.
    mov  @DriveNumber, R5
    sla  R5, 3
    mov  @DriveTables + DriveTable::UNITS(R5), R2
    srl  R2, 4
    bl   @UseScratch
    li   R5, 1

    NextBitmap:
    mov  R5, @Unit
    blwp @ReadSectorFrom1
    jne  HardMap

    ToFail:
    socb R0, @Pab + CpuPab::ERROR
    jmp  CloseOrRestore::WriteAll

    Restore:
    ; The operation restore goes to the first record, or to the one that a relative file is asked for.
    coc  @CountFreeUnits+2, R6          ; $0010
    jne  RestoreFixed
    clr  @File::POSITION(R3)
    movb @CountFreeUnits+2, @File::POSITION_HIGH(R3) ; $00
    clr  @File::PLACES(R3)

    ToSuccess:
    b    @CloseFile::Success

    RestoreFixed:
    coc  @ReadDirectory::PutFile+10, R6 ; $0001
    jeq  ToSuccess
    clr  @Pab + CpuPab::RECORD
    jmp  ToSuccess

    Full:
    sla  R10, 1

    SetStatus:
    clr  R7
    movb @Fdr::FLAGS(R9), R7
    mov  R7, R11
    sla  R7, 3
    srl  R11, 5
    socb R11, R7
    andi R7, $5C00
    socb R7, R10
    movb R10, @Pab + CpuPab::STATUS
    jmp  ToSuccess

    HardMap:
    mov  R1, R7

    LookForZero:
    li   R0, 128
    li   R10, STATUS_END << 8

    NextWord:
    inc  *R7+
    jne  SetStatus
    dec  R2
    jeq  Full
    dec  R0
    jne  NextWord
    inc  R5
    jmp  NextBitmap

    FixedStatus:
    c    @Pab + CpuPab::RECORD, @File::END(R3)
    jeq  AtEnd
    jmp  SetStatus

    FloppyMap:
    blwp @GetVolumeFrom1
    jeq  ToFail
    li   R2, 100
    li   R7, Volume + FloppyVolume::BITMAP
    jmp  LookForZero
.endproc

;; Not used.
Unused1:
    .res 2, $FF

    .include "Ti99Utilities.asm"

;; The bank's own number.
OwnBank1:
    .dbyt BANK_1

    ; The third bank: the controller, the maps of free units, and the clock.
    nextBank

;; The routines of this bank that the others go to.
Bank2Routines:
    .dbyt UnitAccess::Read              ; BANK2_READ_UNIT
    .dbyt UnitAccess::Write             ; BANK2_WRITE_UNIT
    .dbyt UnitAccess::ReadSector        ; BANK2_READ_SECTOR
    .dbyt UnitAccess::WriteSector       ; BANK2_WRITE_SECTOR
    .dbyt GetTime                       ; BANK2_GET_TIME
    .dbyt UseClock::Start               ; BANK2_USE_CLOCK
    .dbyt FindName                      ; BANK2_FIND_NAME
    .dbyt TakeUnitsStart::ForOthers     ; BANK2_TAKE_UNITS
    .dbyt FreeUnits::Start              ; BANK2_FREE_UNITS
    .dbyt AskTime                       ; BANK2_ASK_TIME
    .dbyt NextSector                    ; BANK2_NEXT_SECTOR
    .dbyt NextSector::Find              ; BANK2_FIND_SECTOR
    .dbyt GetVolume::ForOthers          ; BANK2_GET_VOLUME
    .dbyt FindEmulationFile             ; BANK2_EMULATION
    .dbyt KeepVolume                    ; BANK2_KEEP_VOLUME
    .dbyt FormatDisk                    ; BANK2_FORMAT

;; Words to compare with.
Bank2Words:
    .dbyt $FFFF
    .dbyt FLOPPY_CLUSTER_COUNT
    .dbyt $07F0

;; Makes `Scratch` the buffer of the sectors to read.
;;
;; Out: R1 = `Scratch`.
;; Entry: At = with a buffer in R1, by its address as `UseScratch` has it
.proc UseScratchBuffer
    li   R1, Scratch + USUAL_OFFSET

    At:
    s    @DmaOffset, R1
    mov  R1, @SectorBuffer
    li   R1, Scratch
    b    *R11
.endproc

;; Takes a group of a floppy disk's FDR: two numbers of 12 bits in three bytes.
;;
;; In: R6 = the group.
;; Out: R1 = the first unit. R2 = the place in the file of the last one. R6 = the next group.
.proc GetCluster
    movb *R6+, R1
    swpb R1
    movb *R6, R1
    andi R1, $0FFF
    movb *R6+, R2
    swpb R2
    movb *R6+, R2
    srl  R2, 4
    b    *R11
.endproc

;; Subprogram $11 formats a floppy disk.
;;
;; In: SavedDrive = the drive, and the number of tracks. SavedResult = the density with the interleave, and the number
;;   of sides.
;; Out: SavedPad = the number of sectors, in the second word. SavedResult = an error.
.proc FormatDisk
    bl   @PrepareDrive
    clr  @Buffered

    ; Nine sectors in a track, twice that in double density, and four times in high density.
    movb @SavedResult, R11
    movb R11, R5
    li   R6, SINGLE_SECTORS << 8
    andi R11, $0300
    jeq  HasDensity
    ai   R11, -$0100
    jeq  HasDensity
    sla  R6, 1
    ci   R11, $0200
    jne  HasDensity
    sla  R6, 1

    HasDensity:
    movb R11, @FloppyTable::DENSITY(R2)
    movb R6, @FloppyTable::TRACK_SECTORS(R2)
    srl  R5, 2
    movb R5, R5
    jeq  UsualInterleave
    cb   R5, R6
    jl   Order

    UsualInterleave:
    li   R5, USUAL_INTERLEAVE << 8

    Order:
    ; The order of the sectors in a track, by the interleave.
    li   R8, SectorOrder
    mov  R8, R9

    ClearOrder:
    clr  *R8+
    ci   R8, SectorOrder + 36
    jne  ClearOrder
    mov  R6, R8
    srl  R8, 8
    mov  R8, R0
    ai   R8, SectorOrder
    li   R10, $0100
    mov  R5, R11
    srl  R11, 8

    NextSector:
    movb R10, *R9
    ai   R10, $0100
    cb   R10, R6
    jh   Ordered
    a    R11, R9
    c    R9, R8
    jl   NextSector
    s    R0, R9

    FindPlace:
    movb *R9, R7
    jeq  NextSector
    inc  R9
    jmp  FindPlace

    Ordered:
    movb @SavedDrive+1, R4
    srl  R4, 8
    ci   R4, 40
    jeq  HasTracks
    li   R0, ERROR_FILE << 8
    ci   R4, 80
    jne  ToFail
    c    R4, @FloppySetup
    jh   ToFail

    HasTracks:
    mov  R4, @FloppyTable::TRACKS(R2)
    bl   @SelectDrive
    bl   @FindTrack0
    jnc  Failed
    clr  R8

    NextTrackAgain:
    clr  *R2

    NextTrack:
    clr  R9

    NextSide:
    ; The fields for each sector's address: the mark in double and high density, the cylinder, the side, the sector
    ; and its size.
    li   R10, SectorOrder
    li   R3, Scratch
    bl   @SetBuffer
    bl   @SelectDrive
    movb R6, R11
    srl  R11, 8
    a    R11, *R2

    NextField:
    movb @FloppyTable::DENSITY(R2), R7
    jeq  PutField
    movb @FormatGaps+6, *R3+            ; $FE

    PutField:
    movb R8, *R3+
    movb R9, *R3+
    movb *R10+, *R3
    ab   @GetCluster+9, *R3+            ; $FF
    movb @ScaleUnits+7, *R3+            ; $01
    dec  R11
    jne  NextField

    ; The controller's registers get the sizes of the gaps, as complements.
    li   R11, FormatGaps
    cb   @FloppyTable::DENSITY(R2), @ScaleUnits+7 ; $01
    jl   SetRegisters
    jeq  Double
    ai   R11, GAPS_SIZE

    Double:
    ai   R11, GAPS_SIZE

    SetRegisters:
    movb @FindBit+15, @ControllerCommand ; $40
    movb *R11+, *R1
    movb *R11+, *R1
    movb *R11+, *R1
    movb *R11+, *R1
    movb R9, *R1
    movb *R11+, *R1
    movb *R11+, *R1
    movb @FormatGaps, *R1               ; $FD
    li   R0, COMMAND_FORMAT << 8
    bl   @StartCommand+2
    jne  Failed

    ; Format the first track twice.
    mov  @FormatPass, R0
    jne  SideDone
    seto @FormatPass
    jmp  NextTrackAgain

    SideDone:
    movb R9, R9
    jne  TrackDone
    cb   @SavedResult+1, @FormatDisk+34 ; $02
    jl   TrackDone
    ai   R9, $0100
    jmp  NextSide

    TrackDone:
    ai   R8, $0100
    cb   R8, @FloppyTable::TRACKS + 1(R2)
    jhe  AllDone
    bl   @SeekTrack
    jmp  NextTrack

    AllDone:
    mov  *R2, @SavedPad + 2
    movb @FloppyTable::TRACK_SECTORS(R2), @SavedDrive+1
    b    @UnitAccess::Success

    Failed:
    li   R0, ERROR_DEVICE << 8

    ToFail:
    b    @UnitAccess::Fail
.endproc

;; What the controller's registers get to format a track, in the three densities.
FormatGaps:
    ; Single density
    .byte $FD, $E6, $F5, $E5, $F9, $F6
    ; Double density
    .byte $FE, $E2, $EA, $EC, $F3, $ED
    ; High density
    .byte $FE, $E2, $EA, $EC, $F3, $DB

;; Reads a sector, given by its unit: a vector for `blwp` in this bank, as the three after it.
ReadUnitHere:
    .dbyt SectorWs, UnitAccess::ReadHere

;; Writes a sector, given by its unit.
WriteUnitHere:
    .dbyt SectorWs, UnitAccess::WriteHere

;; Reads a sector, given by its number.
ReadSectorHere:
    .dbyt SectorWs, UnitAccess::ReadSectorHere

;; Writes a sector, given by its number.
WriteSectorHere:
    .dbyt SectorWs, UnitAccess::WriteSectorHere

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
.proc UnitAccess
    ReadSectorHere:
    mov  @OwnBank2, @SectorBank         ; $0B00

    ReadSector:
    clr  R6
    jmp  SetSector

    WriteSectorHere:
    mov  @OwnBank2, @SectorBank         ; $0B00

    WriteSector:
    seto R6

    SetSector:
    seto @BySector
    jmp  Start

    ReadHere:
    mov  @OwnBank2, @SectorBank         ; $0B00

    Read:
    clr  R6
    jmp  SetUnit

    WriteHere:
    mov  @OwnBank2, @SectorBank         ; $0B00

    Write:
    seto R6

    SetUnit:
    clr  @BySector

    Start:
    mov  @Unit, @WantedUnit
    bl   @PrepareDrive

    FormKnown:
    clr  @Buffered
    clr  R8
    clr  R9
    abs  @Emulated
    jeq  NotEmulated

    ; A sector of the file that stands for DSK1: find its unit in the groups of the file's FDR.
    mov  @DriveTable::PLACES(R2), R10
    mov  R10, R11
    srl  R10, 12
    inc  R10
    mov  @Unit, R1
    jeq  HasSector
    mov  @FloppyTables+8, R4
    jeq  NoSuchSector
    c    R1, R4
    jhe  NoSuchSector

    HasSector:
    clr  R0
    div  R10, R0
    mov  R1, @Place
    inc  R0
    li   R1, EmulationFdr + Fdr::CLUSTERS

    NextCluster:
    mov  *R1+, R10
    dec  R10
    mov  *R1+, R4
    s    R10, R4
    s    R4, R0
    jeq  InCluster
    joc  NextCluster

    InCluster:
    a    R4, R0
    a    R0, R10
    jeq  NoSuchSector
    mov  R10, @Unit
    li   R1, ControllerDataWrite
    b    @HasForUnit

    NotEmulated:
    mov  @Unit, R10
    jne  NotFirst
    abs  @IsFloppy
    jne  FirstSector

    ; The first sector of a hard disk.
    mov  *R2, R7
    jne  CheckNumber
    abs  @BySector
    jne  FirstSector
    mov  @Place, R11
    jeq  FirstSector

    NoSuchSector:
    li   R0, ERROR_FILE << 8
    b    @CheckDetail

    TryAgain:
    abs  @IsFloppy
    jeq  ReadForm
    sbo  MOTOR

    ReadForm:
    ; First read the disk's first sector, to `FormBuffer`.
    seto @Buffered

    FirstSector:
    bl   @SelectDrive
    abs  @IsFloppy
    jne  ToTrack0
    mov  *R2, R0
    jne  AtTrack0

    ToTrack0:
    bl   @FindTrack0
    jnc  FormatDisk::Failed

    AtTrack0:
    bl   @SetBuffer
    clr  *R1
    clr  *R1
    clr  *R1
    bl   @TransferSector
    jne  OtherDensity

    TakeForm:
    li   R7, FormBuffer
    abs  @Buffered
    jne  HasFormBuffer
    mov  @SectorBuffer, R7

    HasFormBuffer:
    ai   R7, Directory::UNITS
    mov  *R7+, *R2+
    abs  @IsFloppy
    jeq  HardForm

    ; A disk that doesn't say how many tracks it has has 40.
    li   R0, 40
    movb @5(R7), R0
    jeq  HasTracks
    srl  R0, 8

    HasTracks:
    mov  R0, *R2+
    movb *R7, *R2
    inct R2
    jmp  HasForm

    HardForm:
    mov  *R7+, *R2+
    mov  *R7+, R0
    andi R0, $07FF
    mov  R0, *R2+
    mov  *R7, *R2

    HasForm:
    ai   R2, -DriveTable::PLACES
    abs  @Buffered
    jne  FormKnown

    Success:
    clr  R0

    Return:
    movb R0, *R13
    sbz  MOTOR
    li   R0, COMMAND_DESELECT << 8
    bl   @StartCommand
    b    @BankCode::Return

    OtherDensity:
    ; Five tries, on a floppy disk with another density each time.
    dec  R3
    jeq  GiveUp
    abs  @IsFloppy
    jeq  ReadForm
    li   R0, DENSITY_DOUBLE << 8
    cb   @FloppyTable::DENSITY(R2), R0
    jne  SetDensity

    ; To single density, or to high density in a drive that has it.
    srl  R0, 1
    movb @FloppySetup+2+1, R7
    jeq  SetDensity
    sla  R0, 2

    SetDensity:
    movb R0, @FloppyTable::DENSITY(R2)

    ToTryAgain:
    jmp  TryAgain

    NotFirst:
    mov  *R2, R7
    jeq  NoSuchSector

    CheckNumber:
    c    R10, R7
    jhe  NoSuchSector
    abs  @BySector
    jne  Transfer
    abs  @IsFloppy
    jeq  HardUnit

    ; A floppy disk: the tracks go in on the first side and out again on the second.
    movb @FloppyTable::TRACK_SECTORS(R2), R7
    srl  R7, 8
    div  R7, R9
    mov  R9, R8
    clr  R9
    mov  @FloppyTable::TRACKS(R2), R4
    c    R8, R4
    jl   Seek
    sla  R4, 1
    dec  R4
    s    R8, R4
    jnc  NoSuchSector
    li   R9, $0100
    mov  R4, R8

    Seek:
    swpb R8
    bl   @SelectDrive
    bl   @SeekTrack
    jmp  Transfer

    ReadDone:
    mov  @WantedUnit, @Unit
    jne  Success

    ; The first sector of the file that stands for DSK1 has that disk's form.
    abs  @Emulated
    jeq  Success
    li   R2, FloppyTables + 8
    jmp  TakeForm

    HardUnit:
    ; A hard disk: the unit times its sectors, and the place in it.
    mov  @DriveTable::PLACES(R2), R11

    HasForUnit:
    srl  R11, 12
    jeq  HasNumber

    Double:
    sla  R9, 1
    sla  R10, 1
    jnc  NoCarry
    inc  R9

    NoCarry:
    srl  R11, 1
    jne  Double

    HasNumber:
    a    @Place, R10
    movb @DriveTable::CONTROL(R2), R0
    srl  R0, 8
    div  R0, R9
    mov  @DriveTable::PLACES(R2), R0
    sla  R0, 4
    srl  R0, 12
    inc  R0
    div  R0, R8

    ; The high bits of the cylinder go with the head. The write current is less from one cylinder on, and the
    ; compensation begins at another.
    sla  R9, 4
    movb R8, R9
    sla  R9, 4
    sla  R8, 5
    movb @DriveTable::STEPPING + 1(R2), R0
    jeq  NormalCurrent
    cb   R8, R0
    jl   NormalCurrent
    movb @SelectDrive::SelectOnly+7, @WriteBits ; $08

    NormalCurrent:
    srl  R8, 1
    movb @DriveTable::PLACES + 1(R2), R0
    jeq  Joined
    cb   R8, R0
    jl   Joined
    socb @FormatDisk+34, @WriteBits     ; $02

    Joined:
    sla  R8, 4

    Transfer:
    swpb R10
    clr  @SecondTry

    Again:
    bl   @SetBuffer
    movb R10, *R1
    movb R9, *R1
    movb R8, *R1
    movb @ScaleUnits+7, *R1             ; $01
    bl   @SelectDrive
    bl   @TransferSector::Transfer
    jeq  ReadDone
    abs  @IsFloppy
    jne  CountTry
    inv  @SecondTry
    jne  Again

    CountTry:
    dec  R3
    jne  ToTryAgain

    GiveUp:
    movb @AskTime::Enter+1, @ControllerCommand ; $48
    movb @ControllerData, R3
    li   R0, ERROR_READ + $0200
    andi R3, $2000
    jne  HasError
    li   R0, ERROR_READ + $0100

    HasError:
    mov  R6, R6
    jeq  CheckDetail
    ai   R0, $1000

    CheckDetail:
    abs  @DetailedErrors
    jne  Fail
    li   R0, ERROR_DEVICE << 12

    Fail:
    socb @FindName::Look+7, R15         ; $20
    b    @Return
.endproc

;; Selects the drive with its mode in the controller's registers.
;;
;; In: R1 = `ControllerDataWrite`. R2 = the drive's table. R6 = 0 to read, or $FFFF to write.
;; Uses: R0, R7.
;; Entry: SelectOnly = without the registers
.proc SelectDrive
    movb @FreeUnits::NextWord+5, @ControllerCommand ; $47
    movb @FloppySelect, R0

    ; The retries, as a complement: fifteen, but none to write.
    abs  @Buffered
    jne  SetRetries
    mov  R6, R6
    jeq  SetRetries
    ori  R0, $F000

    SetRetries:
    movb R0, *R1
    movb @FloppySetup+2, R0

    ; The mode: how fast the drive steps, and the density.
    movb @FloppyTable::DENSITY(R2), R7
    jne  SetMode
    ai   R0, $0F00

    SetMode:
    abs  @IsFloppy
    jne  PutMode
    li   R0, HARD_MODE
    mov  *R2, *R2
    jeq  PutMode
    movb @DriveTable::STEPPING(R2), R0
    ori  R0, $E0A5

    PutMode:
    movb R0, *R1
    movb @SetMode+21, *R1               ; $A5

    SelectOnly:
    movb @DriveNumber+1, R0
    ori  R0, COMMAND_SELECT_HARD << 8 | $08
    abs  @IsFloppy
    jeq  ToStart
    li   R0, COMMAND_SELECT_FLOPPY << 8 | $51
    cb   @FloppyTable::DENSITY(R2), @FormatDisk+34 ; $02
    jne  ToStart
    li   R0, COMMAND_SELECT_HIGH << 8

    ToStart:
    b    @StartCommand
.endproc

;; The controller's user outputs for each floppy drive.
FloppySelects:
    .byte 1, 2, 4, 8

;; Prepares to read or write: finds the drive's table, and turns the floppy drives' motors on. The caller's equal status
;; is cleared.
;;
;; Out: R1 = `ControllerDataWrite`. R2 = the drive's table. R3 = the number of tries.
;; Uses: R0.
.proc PrepareDrive
    szcb @FindName::Look+7, R15         ; $20
    li   R3, TRIES
    clr  @WriteBits
    clr  @FloppySelect
    clr  @IsFloppy
    clr  @Emulated
    clr  @FormatPass
    li   R1, ControllerDataWrite
    mov  @DriveNumber, R2
    abs  @OnFloppy
    jeq  Hard
    abs  @Emulating
    jeq  Floppy

    ; DSK1, and a file stands for it: that is on the first hard disk. The other names are for the drives from the first
    ; on.
    dec  R2
    jne  Floppy
    seto @Emulated
    inc  R2

    Hard:
    sla  R2, 3
    ai   R2, DriveTables
    b    *R11

    Floppy:
    dec  R2
    sbo  MOTOR
    seto @IsFloppy
    andi R2, 3
    movb @FloppySelects(R2), @FloppySelect
    sla  R2, 2
    mov  @FloppySetups(R2), @FloppySetup
    mov  @FloppySetups+2(R2), @FloppySetup+2
    mov  @DriveNumber, R2
    sla  R2, 3
    ai   R2, FloppyTables
    b    *R11
.endproc

;; Ends with the error of a disk that is protected.
.proc WriteProtected
    li   R0, WRITE_PROTECTED << 8 | ERROR_PROTECTED << 4
    abs  @DetailedErrors
    jne  UnitAccess::Fail
    swpb R0
    jmp  UnitAccess::Fail
.endproc

;; Gives the controller the address of the buffer in the card's RAM.
;;
;; In: R1 = `ControllerDataWrite`.
;; Uses: R0.
.proc SetBuffer
    li   R0, FORM_ADDRESS
    abs  @Buffered
    jne  Put
    mov  @SectorBuffer, R0
    a    @DmaOffset, R0
    ai   R0, RAM_TO_DMA

    Put:
    swpb R0
    movb @FindBit+15, @ControllerCommand ; $40
    movb R0, *R1
    swpb R0
    movb R0, *R1
    clr  *R1
    b    *R11
.endproc

;; Waits for the first hard disk after power-up, takes the drive's heads to track 0, and checks whether a disk to write
;; to is protected.
;;
;; Out: carry = set at track 0. R0 = the drive's status, after four shifts.
;; Uses: R0, R5.
;; Entry: CheckWrite = without the move
.proc FindTrack0
    mov  R11, @SavedR11
    mov  R8, @SavedR8
    abs  @IsFloppy
    jne  SeekTrack::ToTrack0
    c    @DriveNumber, @ScaleUnits+6    ; $0001
    jne  IsReady

    ; Up to 75 times: until the disk is ready.
    abs  @DiskWaited
    jne  IsReady
    seto @DiskWaited
    tb   WAIT_FOR_DISK
    jne  IsReady
    li   R5, 75

    NextWait:
    bl   @SelectDrive::SelectOnly
    bl   @GetDriveStatus
    sla  R0, 3
    jnc  Delay
    bl   @GetDriveStatus
    sla  R0, 3
    joc  IsReady

    Delay:
    li   R0, $0100
    bl   @StartCommand

    Wait:
    dec  R0
    jne  Wait
    dec  R5
    jne  NextWait

    IsReady:
    bl   @GetDriveStatus
    joc  CheckWrite
    li   R0, COMMAND_RESTORE << 8
    bl   @StartCommand

    CheckWrite:
    bl   @GetDriveStatus
    mov  R6, R6
    jeq  Done
    sla  R0, 2
    joc  WriteProtected

    Done:
    mov  @SavedR11, R11
    mov  @SavedR8, R8
.endproc

;; Reads the drive's status from the controller.
;;
;; Out: R0 = the status after four shifts. carry = set at track 0.
.proc GetDriveStatus
    movb @FindName+25, @ControllerCommand ; $49
    movb @ControllerData, R0
    sla  R0, 4
    b    *R11
.endproc

;; Steps a floppy drive to a track. A disk of 40 tracks in a drive of 80 takes two steps for each.
;;
;; In: R2 = the drive's table. R8 = the track, in the high byte.
;; Uses: R0.
;; Entry: ToTrack0 = steps out until the drive says that it is at track 0
.proc SeekTrack
    mov  R8, @SavedR8
    mov  R11, @SavedR11
    c    @FloppyTable::TRACKS(R2), @FloppySetup
    jeq  NextStep
    sla  R8, 1

    NextStep:
    li   R0, COMMAND_STEP_IN << 8 | COMMAND_STEP_OUT
    cb   @FloppyTable::TRACK + 1(R2), R8
    jeq  FindTrack0::CheckWrite
    jl   Step
    dect @FloppyTable::TRACK(R2)
    swpb R0

    Step:
    inc  @FloppyTable::TRACK(R2)
    bl   @StartCommand

    CheckTrack0:
    bl   @GetDriveStatus
    jnc  NextStep
    clr  @FloppyTable::TRACK(R2)
    jmp  FindTrack0::CheckWrite

    ToTrack0:
    movb @SelectDrive::SelectOnly+17, @FloppyTable::TRACK + 1(R2) ; $51
    clr  R8
    jmp  CheckTrack0
.endproc

;; Reads or writes the sector that the registers have. The clock of the data separator is by the density.
;;
;; In: R1 = `ControllerDataWrite`. R2 = the drive's table. R6 = 0 to read, or $FFFF to write.
;; Out: equal = set for success.
;; Uses: R0, R7.
;; Entry: Transfer = with the number of sectors already set
.proc TransferSector
    movb @ScaleUnits+7, *R1             ; $01

    Transfer:
    li   R0, COMMAND_READ << 8 | COMMAND_WRITE
    abs  @Buffered
    jne  HasCommand
    mov  R6, R6
    jeq  HasCommand
    swpb R0
    socb @WriteBits, R0

    HasCommand:
    li   R7, StartCommand + 2
    abs  @IsFloppy
    jeq  Start
    sbz  MOTOR
    cb   @FloppyTable::DENSITY(R2), @ScaleUnits+7 ; $01
    jl   Start
    jh   Divide
    sbo  MOTOR

    Divide:
    dect R7

    Start:
    b    *R7
.endproc

;; Finds a sector of a floppy disk's file, and takes more units when the file ends before it.
;;
;; In: R5 = the sector. R9 = the file's FDR.
.proc FindInFloppyFile
    mov  R9, R6

    ; R0 = where to look for free units: from $22 on, or after the file's last one.
    ai   R6, FLOPPY_CLUSTERS
    seto R8
    mov  R5, @UnitsWanted
    inc  @UnitsWanted
    clr  @NextUnit
    li   R0, FLOPPY_FIRST_DATA
    mov  @Bank2Words+2, @ClustersLeft   ; $004C
    bl   @GetCluster
    mov  R1, R1
    jeq  TakeMore

    NextCluster:
    c    R2, R5
    jhe  InCluster
    dec  @ClustersLeft
    jeq  NoRoom
    mov  R8, R7
    mov  R2, R8
    mov  R1, R0
    bl   @GetCluster
    mov  R1, R1
    jne  NextCluster
    a    R8, R0
    s    R7, R0
    s    @Fdr::SECTORS(R9), @UnitsWanted

    LookFrom:
    mov  R0, @NextUnit

    TakeMore:
    blwp @TakeUnitsHere
    mov  R0, R0
    jne  Return
    ai   R6, -FLOPPY_CLUSTER_SIZE
    mov  R1, R0
    c    R0, @NextUnit
    jne  PutCluster

    ; The new units follow the last group: make that longer.
    ai   R6, -FLOPPY_CLUSTER_SIZE
    inc  @ClustersLeft
    bl   @GetCluster
    ai   R6, -FLOPPY_CLUSTER_SIZE

    PutCluster:
    mov  @Fdr::SECTORS(R9), R2
    a    R5, @Fdr::SECTORS(R9)
    a    R5, R2
    dec  R2
    src  R2, 4
    socb R1, R2
    swpb R1
    movb R1, *R6+
    movb R2, *R6+
    swpb R2
    movb R2, *R6+
    ai   R6, FLOPPY_CLUSTER_SIZE
    mov  R0, R1
    a    R5, R0
    s    R5, @UnitsWanted
    jeq  Found
    jnc  Found
    dec  @ClustersLeft
    jne  LookFrom

    NoRoom:
    li   R0, ERROR_SPACE << 12
    jmp  Return

    Found:
    mov  @UnitsWanted, R8
    neg  R8

    InCluster:
    a    R5, R1
    s    R8, R1
    dec  R1
    mov  R1, @Unit
    clr  R0

    Return:
    mov  R0, *R13
    b    @BankCode::Return
.endproc

;; Finds the sector at the file's position. The registers below are the caller's.
;;
;; In: R3 = the file's <File>. R8 and R9 = its buffers.
;; Out: Unit = its unit. Place = its place in that. R0 = 0 or an error.
;; Entry: Find = finds the sector R4:R5, and takes more units when the file ends before it
.proc NextSector
    mov  @6(R13), R3
    mov  @File::POSITION(R3), R6
    mov  @File::POSITION_HIGH(R3), R5
    srl  R5, 8
    jmp  Look

    Find:
    mov  @8(R13), R5
    mov  @10(R13), R6

    Look:
    mov  R5, @WantedSector
    mov  R6, @WantedSector+2
    mov  @16(R13), R8
    mov  @18(R13), R9
    mov  R9, @SectorBuffer
    mov  R9, R7
    ai   R7, 256
    mov  @6(R13), R3
    mov  @DriveNumber, R10
    sla  R10, 3
    mov  @DriveTables + DriveTable::PLACES(R10), R4

    ; R4 = the sectors in a unit, R5 = the unit in the file, and R6 = the place in the unit.
    srl  R4, 12
    abs  @OnFloppy
    jeq  HasPlaces
    ai   R10, FloppyTables - DriveTables
    clr  R4

    HasPlaces:
    inc  R4
    div  R4, R5
    jno  Fits

    NoRoom:
    li   R0, ERROR_SPACE << 12

    Failed:
    ; The offsets are those of an FDR, but R3 has the file's block, so what the file's size gets here isn't its own.
    mov  R0, *R13
    mov  @34(R3), R5
    mov  @File::PAGE(R3), R6
    jeq  SetSize
    a    @File::END_HIGH(R3), R5

    SetSize:
    mpy  R4, R5
    b    @CountSector

    Fits:
    abs  @OnFloppy
    jeq  Hard
    b    @FindInFloppyFile

    Hard:
    dec  R4
    c    R5, @DriveTables + DriveTable::UNITS(R10)
    jhe  NoRoom
    mov  @DriveTables + DriveTable::CONTROL(R10), @FirstUnits
    mov  R6, @WantedPlace
    inc  R5

    CheckPrevious:
    ; Go back to the FDR that has the unit, or to one before it.
    mov  @Fdr::PREVIOUS(R9), R0
    jeq  CheckNext
    s    @Fdr::SECTORS(R9), R5
    jeq  ReadPrevious
    joc  CheckNext

    ReadPrevious:
    a    @Fdr::SECTORS(R9), R5
    movb @Fdr::EXTENDED(R9), R10
    srl  R10, 12
    mov  R10, @Place
    mov  R0, @Unit
    blwp @ReadUnitHere
    jeq  Failed
    jmp  CheckPrevious

    CheckNext:
    ; Go on to the FDR that has it.
    s    @Fdr::UNITS(R9), R5
    jeq  InFdr
    jnc  InFdr
    mov  @Fdr::NEXT(R9), @Unit
    jeq  Extend
    mov  @Fdr::EXTENDED(R9), R10
    andi R10, $0F
    mov  R10, @Place
    blwp @ReadUnitHere
    jeq  Failed
    mov  @Unit, @File::UNIT(R3)
    szcb @Bank2Words+5, @File::PLACES(R3) ; $F0
    sla  R10, 12
    socb R10, @File::PLACES(R3)
    jmp  CheckNext

    Extend:
    ; The file ends before it: take more units. R10 = the place of a new group, and R0 = the first unit to look at.
    mov  @FirstUnits, R0
    szcb R0, R0
    sla  R0, 6
    mov  R9, R10
    ai   R10, Fdr::CLUSTERS
    clr  R2
    mov  *R10+, R11
    jne  LastCluster
    dect R10
    jmp  Take

    NextCluster:
    mov  *R10+, R11
    jeq  AtEnd

    LastCluster:
    mov  *R10+, R0
    c    R10, R7
    jl   NextCluster
    inct R10

    AtEnd:
    dect R10

    TakeFrom:
    inc  R0
    mov  R0, R2

    Take:
    mov  R5, R6
    blwp @TakeUnitsHere
    mov  R0, R0
    jne  Failed
    mov  R1, R0
    a    R5, R0
    dec  R0
    c    R1, R2
    jne  NewCluster
    dect R10

    Put:
    mov  R0, *R10+
    a    R5, @Fdr::UNITS(R9)
    mov  R5, R1
    mov  R6, R5
    s    R1, R5
    jne  TakeFrom
    jmp  HasUnit

    InFdr:
    a    @Fdr::UNITS(R9), R5
    ai   R9, Fdr::CLUSTERS

    FindCluster:
    mov  *R9+, R0
    mov  *R9+, R11
    dec  R0
    s    R0, R11
    s    R11, R5
    jeq  InCluster
    joc  FindCluster

    InCluster:
    a    R11, R5
    a    R5, R0

    HasUnit:
    mov  R0, @Unit
    clr  *R13
    mov  @WantedPlace, @Place
    mov  @WantedSector, R5
    mov  @WantedSector+2, R6
    inc  R6
    jnc  CountSector
    inc  R5

    CountSector:
    ; Is the file longer now?
    movb @File::SECTORS_HIGH(R3), R7
    swpb R7
    andi R7, $0F
    c    R7, R5
    jh   Return
    jl   SetSectors
    c    @File::SECTORS(R3), R6
    jhe  Return

    SetSectors:
    mov  R6, @File::SECTORS(R3)
    swpb R5
    szcb @CountSector+9, @File::SECTORS_HIGH(R3) ; $0F
    socb R5, @File::SECTORS_HIGH(R3)

    Return:
    b    @BankCode::Return

    NewCluster:
    c    R7, R10
    jeq  NewFdr
    mov  R1, *R10+
    jmp  Put

    NewFdr:
    ; No room for the group: another FDR, in the next sector of this one's unit or in a new unit.
    movb @File::PLACES(R3), R10
    srl  R10, 12
    c    R10, R4
    jhe  NewUnit
    inc  R10
    soc  R10, @Fdr::EXTENDED(R9)
    dec  R10
    mov  @File::UNIT(R3), @Fdr::NEXT(R9)

    WriteFdr:
    mov  @File::UNIT(R3), @Unit
    mov  R10, @Place
    mov  R9, @SectorBuffer
    blwp @WriteUnitHere
    jne  StartFdr
    b    @Failed

    StartFdr:
    mov  @Fdr::NEXT(R9), @File::UNIT(R3)
    clr  R11
    movb @Fdr::EXTENDED + 1(R9), R11
    sla  R11, 4
    szcb @Bank2Words+5, @File::PLACES(R3) ; $F0
    socb R11, @File::PLACES(R3)
    sla  R10, 12

    ; The two places in units.
    movb R10, @Fdr::EXTENDED + 1(R9)
    clr  @Fdr::NEXT(R9)
    mov  @Fdr::PREVIOUS(R9), R0
    jne  SetUnits
    clr  @Fdr::SECTORS(R9)

    SetUnits:
    a    @Fdr::UNITS(R9), @Fdr::SECTORS(R9)
    mov  @Unit, @Fdr::PREVIOUS(R9)
    clr  @Fdr::UNITS(R9)
    mov  R9, R10
    ai   R10, Fdr::CLUSTERS
    mov  R10, R11
    li   R2, (256 - Fdr::CLUSTERS) / 2

    ClearClusters:
    clr  *R11+
    dec  R2
    jne  ClearClusters
    mov  R5, R5
    jeq  PutLater
    b    @Take+10

    PutLater:
    mov  R1, R0
    mov  R6, R5
    b    @Take

    NewUnit:
    mov  R1, @Fdr::NEXT(R9)
    inc  R1
    dec  R5
    jmp  WriteFdr
.endproc

;; Looks for the name in `Name` in a directory's index, which is in the order of the names: a binary search that reads
;; the FDR or the directory record in the middle each time. The registers below are the caller's.
;;
;; In: R10 = the list of units. R11 = how many there are.
;; Out: equal = set when it is there, and `SectorBuffer` has it. When it isn't: R2 = the place for it. R0 = 0 or an
;;   error.
.proc FindName
    socb @Look+7, R15                   ; $20
    clr  R0
    mov  @20(R13), R2
    mov  R2, R8
    mov  @22(R13), R9
    jeq  NotThere
    clr  @Place
    sla  R9, 1
    dect R9
    a    R8, R9
    mov  R9, R10

    Halve:
    mov  R8, R2
    a    R9, R2
    srl  R2, 2
    sla  R2, 1

    Look:
    mov  *R2, @Unit
    jeq  Before
    blwp @ReadUnitHere
    jeq  NotThere
    mov  @SectorBuffer, R5
    li   R7, Name

    Compare:
    c    *R7+, *R5+
    jh   NotEqual
    jl   Before
    ci   R7, Name + NAME_SIZE
    jne  Compare
    jmp  Return

    Before:
    c    R2, R8
    jeq  NotThere
    c    R2, R9
    jeq  NotThere
    mov  R2, R9
    jmp  Halve

    NotEqual:
    c    R2, R9
    jeq  After
    mov  R2, R8
    mov  R8, R7
    a    R9, R7
    srl  R7, 2
    sla  R7, 1
    c    R2, R7
    jne  SetPlace
    mov  R10, R7
    c    R9, R10
    jne  After

    SetPlace:
    mov  R7, R2
    jmp  Look

    After:
    inct R2

    NotThere:
    szcb @Look+7, R15                   ; $20
    mov  R2, @4(R13)
    mov  R0, *R13

    Return:
    jmp  FreeUnits::ToReturn
.endproc

;; Frees units: sets their bits in the map to 0. The registers below are the caller's.
;;
;; In: R1 = the first unit. R2 = how many there are after it. R8 = a buffer.
;; Out: R0 = 0 or an error.
;; Entry: Start = begins the routine
.proc FreeUnits
    blwp @GetVolumeHere
    jeq  Failed
    bl   @ScaleUnits

    NextFloppyUnit:
    bl   @FindBit
    movb R8, @VolumeChanged
    szcb R8, *R7
    inc  R4
    dec  R2
    jnc  Success
    jne  NextFloppyUnit
    jmp  Success

    Start:
    mov  @4(R13), R2
    inc  R2
    mov  @2(R13), R4
    abs  @OnFloppy
    jne  FreeUnits
    mov  @16(R13), R8

    NextSector:
    mov  R8, @SectorBuffer
    bl   @ReadMap
    jeq  Failed

    NextWord:
    mov  R4, R7
    srl  R7, 3
    andi R7, $FE
    a    R8, R7

    NextUnit:
    mov  R4, R0
    li   R1, $8000
    src  R1, 0
    szc  R1, *R7
    dec  R2
    jeq  WriteLast
    inc  R4
    czc  @NextSector::CountSector+8, R4 ; $000F
    jne  NextUnit
    czc  @Bank2Words+4, R4              ; $07F0
    jne  NextWord
    blwp @WriteSectorHere
    jne  NextSector

    Failed:
    mov  R0, *R13

    ToReturn:
    jmp  FindEmulationFile::ToReturn

    WriteLast:
    blwp @WriteSectorHere
    jeq  Failed

    Success:
    clr  *R13
    jmp  ToReturn
.endproc

;; Reads the sector of a hard disk's map that has a unit.
;;
;; In: R4 = the unit. SectorBuffer = the buffer.
;; Out: equal = set for an error.
;; Uses: R0, R7.
.proc ReadMap
    mov  R4, R7
    srl  R7, 11
    inc  R7
    mov  R7, @Unit
    blwp @ReadSectorHere
    b    *R11
.endproc

;; Finds how many sectors of a floppy disk a bit of its map stands for: 1, or 2 with more than 1600 sectors, or 4 with
;; more than 3200.
;;
;; In: R4 = a sector. R2 = a number of them.
;; Out: R4 = the bit. R2 = the number of bits. R9 = the sectors of a bit.
;; Uses: R6.
.proc ScaleUnits
    mov  @Volume + FloppyVolume::SECTORS, R6
    li   R9, 1
    ci   R6, SECTORS_BY_1
    jle  Done
    sla  R9, 1
    srl  R4, 1
    srl  R2, 1
    ci   R6, SECTORS_BY_2
    jle  Done
    sla  R9, 1
    srl  R4, 1
    srl  R2, 1

    Done:
    b    *R11
.endproc

;; Finds a bit in a floppy disk's map.
;;
;; In: R4 = the bit's number.
;; Out: R7 = its byte. R8 = the bit, in the high byte.
;; Uses: R0.
.proc FindBit
    mov  R4, R7
    srl  R7, 3
    ai   R7, Volume + FloppyVolume::BITMAP
    li   R8, $0100
    mov  R4, R0
    andi R0, 7
    jeq  Done
    sla  R8, 0

    Done:
    b    *R11
.endproc

;; Looks for the file that stands for DSK1: the first hard disk's first sector has its unit, and the file's flags say
;; whether it is active. Its FDR stays in `EmulationFdr`.
.proc FindEmulationFile
    mov  @OnFloppy, R10
    clr  @OnFloppy
    mov  @DriveNumber, R7
    mov  @ScaleUnits+6, @DriveNumber    ; $0001
    mov  @KeepVolume::NextFile+16, @DmaOffset ; $0800
    bl   @UseScratchBuffer
    clr  @Unit
    clr  @Place
    blwp @ReadSectorHere
    jeq  Done
    mov  @Directory::PARENT(R1), @Unit
    jeq  Done
    li   R1, EmulationFdr + USUAL_OFFSET
    bl   @UseScratchBuffer::At
    li   R1, EmulationFdr
    blwp @ReadUnitHere
    jeq  Done
    movb @Fdr::FLAGS(R1), R2
    sla  R2, 3
    jnc  Done
    seto @Emulating

    Done:
    seto @EmulationKnown
    mov  R10, @OnFloppy
    mov  R7, @DriveNumber

    ToReturn:
    jmp  GetVolume::Return
.endproc

;; Gets a floppy disk's volume information block, for this bank.
GetVolumeHere:
    .dbyt VolumeWs, GetVolume

;; Gets the drive's volume information block, unless `Volume` has it. One of another drive that has changed is written
;; first.
;;
;; Out: equal = set for an error.
;; Entry: ForOthers = begins the routine for the other banks
.proc GetVolume
    mov  @OwnBank2, @VolumeBank         ; $0B00

    ForOthers:
    clr  @Unit
    szcb @FindName::Look+7, R15         ; $20
    bl   @UseVolumeBuffer
    movb @VolumeChanged+1, R5
    jeq  ReadIt
    movb @DriveNumber+1, R11
    cb   R5, R11
    jeq  Done
    movb @VolumeChanged, R4
    jeq  ReadIt
    movb R5, @DriveNumber+1
    blwp @WriteUnitHere
    movb R11, @DriveNumber+1

    ReadIt:
    mov  @DriveNumber, @VolumeChanged
    blwp @ReadUnitHere
    jne  Done
    socb @FindName::Look+7, R15         ; $20

    Forget:
    clr  @VolumeChanged

    Done:
    mov  R6, @DmaOffset

    Return:
    b    @BankCode::Return
.endproc

;; Writes the block in `Volume` when it has changed and no file of its drive is open, and forgets it.
.proc KeepVolume
    li   R4, FIRST_FILE

    NextFile:
    mov  R4, R5
    mov  R4, R2
    andi R2, $03FF
    ai   R2, FileWindow
    srl  R5, 2
    ai   R5, BANK_CODE_PAGES
    ai   R12, PAGE_OUTPUTS
    ldcr R5, 5
    ai   R5, $0100
    ai   R12, 5 * 2
    ldcr R5, 5
    andi R12, $FF00
    mov  *R2, R6
    jeq  NotThis
    cb   @1(R2), @VolumeChanged+1
    jne  NotThis
    mov  @22(R2), R11
    jne  GetVolume::Return

    NotThis:
    ai   R4, FILE_SIZE
    ci   R4, NO_FILE
    jne  NextFile
    mov  @VolumeChanged, R0
    movb R0, R0
    jeq  GetVolume::Forget
    szcb R0, R0
    mov  R0, @DriveNumber
    clr  @Unit
    bl   @UseVolumeBuffer
    seto @OnFloppy
    blwp @WriteUnitHere
    socb R0, @Pab + CpuPab::ERROR
    jmp  GetVolume::Forget
.endproc

;; Makes `Volume` the buffer of the sectors.
;;
;; Out: R6 = the old `DmaOffset`.
;; Uses: R5.
.proc UseVolumeBuffer
    li   R5, Volume
    mov  @DmaOffset, R6
    mov  @KeepVolume::NextFile+16, @DmaOffset ; $0800
    mov  R5, @SectorBuffer
    b    *R11
.endproc

;; Takes units that are free, from a given one on: the first that is free, and those that follow it. On a hard disk it
;; can find one before that, in the same group of 16. The registers below are the caller's.
;;
;; In: R0 = the first unit to look at. R5 = how many.
;; Out: R1 = the first one. R5 = how many there are. R0 = 0 or an error.
.proc TakeUnits
    ; A floppy disk: one bit of the map at a time.
    blwp @GetVolumeHere
    jeq  TakeUnitsStart::CheckRead
    c    R4, @Volume + FloppyVolume::SECTORS
    jhe  TakeUnitsStart::FromStart
    mov  R4, R1
    bl   @ScaleUnits
    clr  R2

    NextByte:
    bl   @FindBit
    movb *R7, R2

    NextBit:
    czc  R2, R8
    jeq  TakeBit
    sla  R8, 1
    jeq  ByteDone
    inc  R4
    a    R9, R1
    jmp  NextBit

    TakeBit:
    mov  R1, @2(R13)
    socb R8, *R7
    movb R8, @VolumeChanged
    jmp  TakeUnitsStart::Done

    ByteDone:
    inc  R4
    a    R9, R1
    clr  R0
    c    R1, @Volume + FloppyVolume::SECTORS
    jhe  TakeUnitsStart::NoneFrom
    ci   R4, 1600
    jhe  TakeUnitsStart::NoneFrom
    jmp  NextByte
.endproc

;; Takes units, for this bank.
TakeUnitsHere:
    .dbyt CardWs, TakeUnitsStart

;; Begins <TakeUnits>.
;;
;; Entry: FromStart = looks from the start of the disk
;; Entry: ForOthers = begins the routine for the other banks
.proc TakeUnitsStart
    mov  @OwnBank2, @CardBank           ; $0B00
    jmp  ForOthers

    FromStart:
    clr  *R13

    ForOthers:
    mov  *R13, R4
    clr  R9
    mov  @10(R13), R5
    abs  @OnFloppy
    jne  TakeUnits
    bl   @UseScratchBuffer
    mov  @DriveNumber, R6
    sla  R6, 3
    c    R4, @DriveTables + DriveTable::UNITS(R6)
    jhe  FromStart

    NextSector:
    clr  R2
    bl   @ReadMap

    CheckRead:
    jeq  Failed
    mov  R4, R7
    srl  R7, 3
    andi R7, $FE

    NextWord:
    mov  R4, R0
    mov  R1, R8
    a    R7, R8
    li   R10, $8000
    c    *R8, @Bank2Words               ; $FFFF
    jne  HasFree
    mov  R9, R9
    jne  Done
    jmp  WordDone

    HasFree:
    src  R10, 0

    NextUnit:
    czc  *R8, R10
    jne  InUse
    mov  R9, R9
    jne  Take

    First:
    mov  R4, @2(R13)

    Take:
    soc  R10, *R8
    seto R2
    inc  R9
    dec  R5
    jeq  Done
    srl  R10, 1
    jne  NextUnit

    WordDone:
    andi R4, $FFF0
    ai   R4, 16
    c    R4, @DriveTables + DriveTable::UNITS(R6)
    jhe  AtEnd
    inct R7
    movb R7, R7
    jeq  NextWord
    mov  R9, R9
    jeq  NextSector
    clr  R2
    blwp @WriteSectorHere
    jeq  Failed
    jmp  NextSector

    InUse:
    mov  R9, R9
    jne  Done
    andi R4, $FFF0
    li   R10, $8000

    FindFirst:
    czc  *R8, R10
    jeq  First
    src  R10, 1
    inc  R4
    jmp  FindFirst

    Done:
    clr  R0
    jmp  WriteMap

    AtEnd:
    mov  R9, R9
    jne  Done

    NoneFrom:
    ; None from there on: look again from the start, unless that is where it began.
    mov  *R13, R4
    jne  FromStart
    li   R0, ERROR_SPACE << 12

    WriteMap:
    mov  R0, *R13
    abs  @OnFloppy
    jne  SetCount
    mov  R2, R2
    jeq  SetCount
    blwp @WriteSectorHere
    jne  SetCount

    Failed:
    mov  R0, *R13

    SetCount:
    mov  R9, @10(R13)
    jmp  GetTime::Return
.endproc

;; An operation of the device `TIME`. A record is six texts of two digits: the seconds, minutes, hour, day, month and
;; year. The registers below are the caller's.
;;
;; In: R6 = the operation and the flags.
;; Out: R0 = 0 or an error.
;; Entry: Start = begins the routine
;; Entry: Success = ends without an error
.proc UseClock
    ; Write: take the record from the CPU's memory.
    cb   *R1+, @FormatDisk+34           ; $02
    jne  Return
    movb *R1+, *R8+
    movb *R1+, *R8+
    dec  R10
    jne  UseClock

    Set:
    bl   @SetClock

    Success:
    clr  R0

    Return:
    mov  R0, *R13
    jmp  GetTime::Return

    Start:
    li   R0, ERROR_DEVICE << 12
    cb   R6, @FormatDisk+20             ; $03
    jne  CheckRead
    li   R10, 6
    li   R8, Name
    mov  @Pab + CpuPab::BUFFER, R1
    movb @Pab + CpuPab::IN_VDP, R7
    jeq  UseClock
    bl   @PointVdpFrom2::AtR1
    li   R9, VdpReadData

    NextFromVdp:
    ; Or from VDP RAM.
    cb   *R9, @FormatDisk+34            ; $02
    jne  Return
    movb *R9, *R8+
    nop
    movb *R9, *R8+
    dec  R10
    jne  NextFromVdp
    jmp  Set

    Other:
    ; Of the other operations only open and close are possible.
    srl  R0, 1
    cb   R6, @ScaleUnits+7              ; $01
    jne  Return
    jmp  ToSuccess

    CheckRead:
    cb   R6, @FormatDisk+34             ; $02
    jne  Other
    bl   @ReadClock
    jne  Return
    mov  @Pab + CpuPab::RECORD_LENGTH, @Pab + CpuPab::COUNT
    mov  R1, R8
    mov  @Pab + CpuPab::BUFFER, R1
    li   R10, 6
    clr  R5
    movb @Pab + CpuPab::IN_VDP, R7
    jeq  NextNumber
    bl   @PointVdpFrom2
    .dbyt $4000

    NextNumber:
    movb R7, R7
    jeq  LengthToCpu
    movb @FormatDisk+34, @VdpWriteData  ; $02

    NextDigit:
    movb *R8+, R2
    ori  R2, '0' << 8
    movb R7, R7
    jeq  DigitToCpu
    movb R2, @VdpWriteData

    DigitDone:
    inv  R5
    jne  NextDigit
    dec  R10
    jne  NextNumber

    ToSuccess:
    jmp  Success

    LengthToCpu:
    movb @FormatDisk+34, *R1+           ; $02
    jmp  NextDigit

    DigitToCpu:
    movb R2, *R1+
    jmp  DigitDone
.endproc

;; Reads the clock into `Now` and `Today`, in the form that FDRs have.
.proc GetTime
    clr  @Today
    clr  @Now
    bl   @ReadClock
    jne  Return
    li   R4, TimeShifts
    li   R6, Now
    bl   @TakeDigits
    srl  R3, 1
    jmp  Add

    NextNumber:
    bl   @TakeDigits
    movb *R4+, R0
    jne  Shift
    dect R6
    jmp  Add

    Shift:
    srl  R0, 8
    sla  R3, 0

    Add:
    a    R3, *R6
    ci   R1, Name + 12
    jne  NextNumber

    Return:
    b    @BankCode::Return
.endproc

;; How far to shift the minutes, the hour, the month and the year. A 0 goes to the next word. The last byte isn't used.
TimeShifts:
    .byte 5, 11, 0, 5, 9, $2E

;; Reads a number of two digits.
;;
;; In: R1 = the digits.
;; Out: R3 = the number.
;; Uses: R2.
.proc TakeDigits
    movb *R1+, R2
    srl  R2, 8
    mpy  @KeepVolume::NextFile+30, R2   ; $000A
    movb *R1+, R2
    srl  R2, 8
    a    R2, R3
    b    *R11
.endproc

;; Reads the clock's twelve digits into `Name`.
;;
;; Out: R1 = `Name`. equal = set for success.
;; Uses: R2, R3, R4, R7, R8.
.proc ReadClock
    ; Two tries, for the clock may go on while this reads it.
    li   R2, -3

    Again:
    li   R1, Name
    mov  R1, R8
    inc  R2
    jeq  Failed
    li   R4, 6
    movb @Clock, R3
    li   R3, ClockSeconds

    NextNumber:
    movb *R3, *R1+
    dect R3
    movb *R3, *R1+
    ai   R3, 6
    dec  R4
    jne  NextNumber
    movb @Clock, R3
    sla  R3, 5
    joc  Again
    mov  R8, R1

    Check:
    movb *R8, R7
    andi R7, $0F00
    ci   R7, $0900
    jh   Failed
    movb R7, *R8+
    ci   R8, Name + 12
    jne  Check
    b    *R11

    Failed:
    mov  R12, R2
    b    *R11
.endproc

;; Shows the date and the time, takes changes from the keyboard, and sets the clock: for `CALL DT`.
.proc AskTime
    li   R9, VdpWriteData
    bl   @ReadClock
    jeq  Show

    ; The clock has no valid time: begin at January 1, 1989.
    li   R2, FirstTime

    CopyFirst:
    mov  *R2+, *R1+
    ci   R1, Name + 12
    jne  CopyFirst

    Show:
    li   R0, DateList

    NextLine:
    blwp @ScrollFrom2

    ; The date is in the row above the last, and the time is in the last.
    li   R1, $4000 | DATE_SCREEN + SCREEN_COLUMNS
    bl   @PointVdpFrom2::AtR1
    blwp @PutNumbers
    mov  *R0, R1
    jne  NextLine
    clr  R8
    li   R4, DigitPlaces

    NextDigit:
    mov  *R4, R1
    bl   @PointVdpFrom2::AtR1
    movb @VdpReadData, R5
    clr  R7
    li   R6, BLINK - 1

    Scan:
    lwpi GplWs
    bl   @ConsoleScan
    lwpi CardWs

    ; The console's scan changes R12 of the workspace of GPL.
    mov  R12, @GplWsR12
    mov  *R4, R1
    bl   @PointVdpFrom2
    .dbyt 16384
    movb @GplStatus, R3
    jne  KeyDown
    inc  R6
    ci   R6, BLINK
    jl   Scan
    mov  R5, R11
    inv  R7
    jeq  Blink
    li   R11, ('~' + SCREEN_OFFSET - $60 & $FF) << 8

    Blink:
    movb R11, *R9
    clr  R6
    jmp  Scan

    Left:
    ci   R4, DigitPlaces
    jle  NextDigit
    ai   R4, -4
    jmp  NextDigit

    KeyDown:
    movb R5, *R9
    movb @Key, R3
    cb   R3, @KeepVolume::NextFile+16   ; $08
    jeq  Left
    cb   R3, @GetCluster+16             ; $09
    jeq  Right
    cb   R3, @NextSector::CountSector+9 ; $0F
    jeq  Leave
    cb   R3, @DateList+11               ; $0D
    jeq  Enter
    sb   @UseClock::NextDigit+4, R3     ; $30
    cb   R3, @GetCluster+16             ; $09
    jh   NextDigit
    mov  R4, R1
    inct R1
    mov  *R1, R1
    movb R3, *R1
    mov  *R4, R1
    bl   @PointVdpFrom2
    .dbyt 16384
    ai   R3, -$7000
    movb R3, *R9
    seto R8

    Right:
    ci   R4, DigitPlacesEnd
    jhe  NextDigit
    c    *R4+, *R4+
    jmp  NextDigit

    Enter:
    abs  R8
    jeq  Leave
    bl   @SetClock

    Leave:
    b    @UseClock::Success
.endproc

;; Where each digit is on the screen, and in `Name`.
DigitPlaces:
    .dbyt $02CC, $50E2
    .dbyt $02CD, $50E3
    .dbyt $02CF, $50E0
    .dbyt $02D0, $50E1
    .dbyt $02D2, $50E4
    .dbyt $02D3, $50E5
    .dbyt $02EC, $50DE
    .dbyt $02ED, $50DF
    .dbyt $02EF, $50DC
    .dbyt $02F0, $50DD
    .dbyt $02F2, $50DA

DigitPlacesEnd:
    .dbyt $02F3, $50DB

;; The date and the time for <PutNumbers>.
DateList:
    .byte '/' + SCREEN_OFFSET, $70
    .dbyt Name + 8
    .dbyt Name + 6
    .dbyt Name + NAME_SIZE
    .dbyt $0000
    .byte ':' + SCREEN_OFFSET, $0D
    .dbyt Name + 4
    .dbyt Name + 2
    .dbyt Name

;; The seconds, minutes, hour, day, month and year of January 1, 1989.
FirstTime:
    .byte 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 8, 9

;; Shows three numbers of two digits. The registers below are the caller's.
;;
;; In: R0 = a list with a word that has the character between them, the numbers' addresses, and 0.
;; Out: R0 = after the list.
.proc PutNumbers
    .dbyt FileWs, PutNumbers::Enter

    Enter:
    mov  *R13, R1
    mov  *R1+, R4
    mov  *R1+, R2
    jmp  Put

    Next:
    mov  *R1+, R2
    jeq  Done
    movb R4, @VdpWriteData

    Put:
    bl   @PutDigit
    bl   @PutDigit
    jmp  Next

    Done:
    mov  R1, *R13
    rtwp
.endproc

;; Shows a digit.
;;
;; In: R2 = where it is.
;; Uses: R3.
.proc PutDigit
    movb *R2+, R3
    ori  R3, ('0' + SCREEN_OFFSET) << 8
    movb R3, @VdpWriteData
    b    *R11
.endproc

;; Sets the address in VDP RAM to read from, or, with $4000 in the word, to write to.
;;
;; In: R1 = the address, and in the first entry the word after the call = what to add.
;; Uses: R1.
;; Entry: AtR1 = with the address in R1 alone
.proc PointVdpFrom2
    a    *R11+, R1

    AtR1:
    swpb R1
    movb R1, @VdpWriteAddress
    swpb R1
    movb R1, @VdpWriteAddress
    b    *R11
.endproc

;; Sets the clock from the twelve digits in `Name`.
;;
;; Uses: R3, R4, R5, R8.
.proc SetClock
    movb @GetCluster+9, @Clock          ; $FF
    clr  @ClockControl
    movb @FreeUnits::Start+4, @Clock    ; $05
    movb @ScaleUnits+7, @ClockControl   ; $01
    li   R3, Name
    li   R8, ClockSeconds

    NextNumber:
    movb *R3+, *R8
    dect R8
    movb *R3+, *R8
    ai   R8, 6
    ci   R3, Name + 12
    jne  NextNumber

    ; How many years after a leap year it is, from the last two digits.
    dect R3
    movb *R3+, R4
    movb *R3, R5
    srl  R4, 9
    jnc  HasYear
    xor  @FormatDisk+34, R5             ; $0200

    HasYear:
    sla  R5, 2
    andi R5, $0C00
    ori  R5, $0100
    movb R5, @ClockControl
    movb @ScaleUnits+7, @Clock          ; $01
    b    *R11
.endproc

;; Moves the screen up a row: <ScrollScreen>.
.proc ScrollFrom2
    .dbyt FileWs, ScrollFrom2::Enter

    Enter:
    mov  @OwnBank2, @FileBank           ; $0B00
    li   R0, BANK3_SCROLL
    jmp  BankCode::InBank3
.endproc

;; Not used.
Unused2:
    .res 2, $FF

;; The bank's own number.
OwnBank2:
    .dbyt BANK_2

    ; The fourth bank: the subprograms, the CALL statements, and what they show.
    nextBank

;; The routines of this bank that the others go to.
Bank3Routines:
    .dbyt Subprogram                    ; BANK3_SUBPROGRAM
    .dbyt FillFile                      ; BANK3_WRITE_FILE
    .dbyt CallFilesStatement::Direct    ; BANK3_SET_FILES
    .dbyt CallFilesStatement            ; BANK3_CALL_FILES
    .dbyt Call                          ; BANK3_CALL
    .dbyt ShowVolume                    ; BANK3_SHOW_VOLUME
    .dbyt ShowFile                      ; BANK3_SHOW_FILE
    .dbyt AfterUtilities                ; BANK3_AFTER_UTILITIES
    .dbyt PowerUpHere                   ; BANK3_POWER_UP
    .dbyt FindFileBlock::ForOthers      ; BANK3_FIND_BLOCK
    .dbyt ScrollScreen::Start           ; BANK3_SCROLL

;; Numbers for the code.
Bank3Bytes:
    .byte MAXIMUM_FILES, 0              ; the files of a floppy disk, for <EntryCounts>
    .dbyt 1, 10, 100, 1000, 10000       ; the powers of 10 for <PutDecimal>
    .byte $C8, MAXIMUM_PATH

HardName:
    .byte "WDS"
    .byte HARD_READ >> 8 | $10

DirectoryMark:
    .byte "DIR"

FilesHeader:
    .byte $AA, $3F, $FF
    .byte $B6, 'P' + SCREEN_OFFSET

ManagerName:
    .byte 8

;; The names of the devices, and what else the code needs to copy.
FloppyName:
    .byte "DSK1.MDM"
    .byte 0

;; At power-up: resets the controller, clears the card's RAM, reads the switches, and takes the files' buffers from the
;; top of VDP RAM.
;;
;; In: R12 = the card's CRU address.
.proc PowerUpHere
    li   R4, POWERED_UP
    mov  R4, @PoweredUp
    mov  R4, @PoweredUp+2
    sbz  NOT_RESET
    li   R4, $0800
    sbo  NOT_RESET
    ai   R12, PAGE_5400 * 2
    movb @Bank3Bytes+3, @ControllerCommand ; $01

    ; This ends an interrupt.
    movb @InterruptStatus, R11

    ; The first page is the one at $5000, which has the code and this workspace, so its start stays as it is.
    li   R5, PageWindow + $5E

    ClearPage:
    ldcr R4, 5

    ClearWord:
    clr  *R5+
    ci   R5, FileWindow
    jne  ClearWord
    ai   R4, $0100
    li   R5, PageWindow
    ci   R4, $1000
    jne  ClearPage
    ldcr @MdmStatement::Load+11, 5      ; $09
    andi R12, $FF00

    ; Each hard disk's path is `WDSn.`, for its main directory.
    li   R4, 5
    li   R5, CurrentPaths + 6
    mov  R4, *R5+
    inct R5
    mov  R4, *R5+
    inct R5
    mov  R4, *R5+
    mov  R12, @FileWsR12
    mov  R12, @VolumeWsR12

    ; The switches, two for each drive: those of drive 3 come first.
    stcr R0, 8
    li   R1, FloppySetups + 8
    bl   @GetFloppySetup
    li   R1, FloppySetups + 12
    bl   @GetFloppySetup
    li   R1, FloppySetups
    bl   @GetFloppySetup
    li   R1, FloppySetups + 4
    bl   @GetFloppySetup

    ; Each floppy drive begins with double density.
    li   R4, 5
    li   R3, FloppyTables + 13

    SetDensity:
    movb @Bank3Bytes+3, *R3             ; $01
    ai   R3, 8
    dec  R4
    jne  SetDensity
    ci   R12, CARD_CRU
    jne  Return

    ; The card at the usual address has the buffers for the programs that need them there, with a header.
    li   R1, FIRST_BUFFER - 1
    mov  R1, @VdpTop
    inc  R1
    bl   @PointVdpFrom3
    .dbyt $4000
    li   R1, FilesHeader
    li   R5, 3

    PutHeader:
    movb *R1+, @VdpWriteData
    dec  R5
    jne  PutHeader
    movb R12, @VdpWriteData
    mov  @ChangeFiles::PutHeader+22, @FileLimit ; $0003
    movb @FileLimit+1, @VdpWriteData

    Return:
    b    @BankCode::Return
.endproc

;; Makes a floppy drive's form from its two switches. A switch is 1 when it is off.
;;
;; In: R0 = the switches, from the first bit on. R1 = the drive's place in `FloppySetups`.
;; Out: R0 = after them.
;; Uses: R1, R3, R4.
.proc GetFloppySetup
    li   R3, 40
    sla  R0, 1
    jnc  FirstOn

    ; The first one is off.
    li   R4, STEP_16_MS
    sla  R0, 1
    joc  Store
    li   R4, STEP_2_MS

    Has80:
    li   R3, 80

    Store:
    mov  R3, *R1+
    mov  R4, *R1
    b    *R11

    FirstOn:
    li   R4, STEP_8_MS
    sla  R0, 1
    joc  Store

    ; Both are on: a drive for high density.
    li   R4, STEP_HIGH | HIGH_DENSITY
    jmp  Has80
.endproc

;; Begins a subprogram: takes its operands, and saves the scratchpad.
;;
;; In: R6 = the subprogram. R11 = the return address.
;; Out: R1 = `Scratch`.
.proc StartSubprogram
    mov  R11, @EntryCounts
    mov  @Result, R11

    ; `Result` has the address of the old name, to rename, or the low byte of that of the direct access's block at
    ; $83xx.
    mov  R11, @Pab + CpuPab::BUFFER
    swpb R11
    movb @StartSubprogram+6, R11        ; $83
    mov  R11, @Pab + CpuPab::RECORD
    jmp  WithoutOperand
    mov  R11, @EntryCounts

    WithoutOperand:
    clr  @Place
    clr  @Unit
    mov  R6, @Pab
    blwp @SavePadFrom3
    mov  @Pab, R6
    clr  @Pab + CpuPab::IN_VDP
    movb @Drive, R5
    jlt  HasMemory
    seto @Pab + CpuPab::IN_VDP

    HasMemory:
    srl  R5, 8
    andi R5, $0F
    mov  R5, @DriveNumber
    seto @NoPab
    clr  @DetailedErrors
    mov  @MapFile::Pages+4, @DmaOffset  ; $0800
    li   R1, Scratch + USUAL_OFFSET
    s    @DmaOffset, R1
    mov  R1, @SectorBuffer
    li   R1, Scratch
    mov  @EntryCounts, R11
    clr  @InDirectory
    clr  @IsClock
    blwp @GetTimeFrom3
    b    *R11
.endproc

;; Ends a subprogram with an error.
;;
;; Entry: Leave = with the result in R0, in the high byte
.proc FileError
    li   R0, ERROR_FILE << 8

    Leave:
    movb R0, @SavedResult
    b    @ToBank0
.endproc

;; Takes a name of up to ten characters.
;;
;; In: R1 = its address.
;; Out: Name = the name, with spaces after it. R2 = its length. R0 = 0, or an error for one with a period.
;; Uses: R10, R11.
.proc GetNameOperand
    mov  R11, R10
    li   R2, Name

    Fill:
    movb @TypeNames, *R2+               ; $20
    ci   R2, Name + NAME_SIZE
    jne  Fill
    li   R0, ERROR_FILE << 8
    clr  R2
    movb @Pab + CpuPab::IN_VDP, R11
    jeq  FromCpu
    bl   @PointVdpFrom3::AtR1
    li   R11, Name

    NextFromVdp:
    movb @VdpReadData, *R11
    cb   *R11, @TypeNames               ; $20
    jeq  Good
    cb   *R11+, @FloppyName+4           ; $2E
    jeq  Return
    inc  R2
    ci   R11, Name + NAME_SIZE
    jne  NextFromVdp

    Good:
    clr  R0

    Return:
    b    *R10

    FromCpu:
    li   R11, Name

    Next:
    movb *R1+, *R11
    cb   *R11, @TypeNames               ; $20
    jeq  Good
    cb   *R11+, @FloppyName+4           ; $2E
    jeq  Return
    inc  R2
    ci   R11, Name + NAME_SIZE
    jne  Next
    jmp  Good
.endproc

;; Reads the file's next FDR.
;;
;; In: R9 = the FDR.
;; Out: equal = set when there is none.
;; Uses: R0, R7.
.proc ReadNextFdr
    abs  @OnFloppy
    jeq  Hard
    szc  R0, R0
    b    *R11

    Hard:
    mov  @Fdr::NEXT(R9), @Unit
    jeq  Done
    mov  @Fdr::EXTENDED(R9), R7
    andi R7, $0F
    mov  R7, @Place
    blwp @ReadUnitFrom3
    jeq  FileError::Leave

    Done:
    b    *R11
.endproc

;; Subprograms $10 and $20 read or write a sector, given by its number on the disk.
;;
;; In: SavedDrive = the drive, and not 0 to read. SavedBuffer = the buffer. SavedResult = the number, and after it for a
;;   hard disk the high word.
.proc TransferSectorFor
    seto @DetailedErrors
    mov  @SavedResult, R6

    ; The number goes back in the scratchpad.
    mov  R6, @SavedPad + 2
    li   R3, 256
    mov  R1, R2
    mov  @SavedBuffer, R1
    mov  @DriveNumber, R7
    sla  R7, 3
    mov  @SavedResult+2, R5
    abs  @OnFloppy
    jeq  HasTable
    clr  R5
    ai   R7, FloppyTables - DriveTables

    HasTable:
    mov  R6, R6
    jne  HasNumber

    ; The disk's first sector: to read that also gets the disk's form.
    mov  R5, R5
    jne  HasNumber
    seto R11
    movb @Access, R4
    jeq  SetUnit

    ReadFirst:
    clr  @Unit
    blwp @ReadUnitFrom3
    jeq  FileError::Leave
    abs  R11
    jne  ReadDone
    mov  @DriveTables + DriveTable::UNITS(R7), R11
    jeq  FileError

    HasNumber:
    mov  @DriveTables + DriveTable::UNITS(R7), R11
    jeq  ReadFirst
    li   R11, 1
    abs  @OnFloppy
    jne  Divide
    mov  @DriveTables + DriveTable::PLACES(R7), R11
    srl  R11, 12
    inc  R11

    Divide:
    div  R11, R5
    jno  SetUnit
    b    @FileError

    SetUnit:
    mov  R5, @Unit
    mov  R6, @Place
    movb @Access, R4
    jeq  Write
    blwp @ReadUnitFrom3
    jeq  Leave

    ReadDone:
    mov  @Pab + CpuPab::IN_VDP, R11
    jne  ToVdp

    CopyToCpu:
    movb *R2+, *R1+
    dec  R3
    jne  CopyToCpu

    Success:
    clr  R0
    jmp  Leave

    ToVdp:
    bl   @PointVdpFrom3
    .dbyt 16384

    CopyToVdp:
    movb *R2+, @VdpWriteData
    dec  R3
    jne  CopyToVdp
    jmp  Success

    Write:
    mov  @Pab + CpuPab::IN_VDP, R11
    jne  FromVdp

    CopyFromCpu:
    movb *R1+, *R2+
    dec  R3
    jne  CopyFromCpu
    jmp  WriteIt

    FromVdp:
    bl   @PointVdpFrom3::AtR1

    CopyFromVdp:
    movb @VdpReadData, *R2+
    dec  R3
    jne  CopyFromVdp

    WriteIt:
    blwp @WriteUnitFrom3

    Leave:
    b    @FileError::Leave
.endproc

;; Subprogram $27 sets a hard disk's current directory.
;;
;; In: Buffer = the path's address: its length and its text, with a period at the end.
;; Entry: Take = goes on for `CALL DIR` with the path's length in R0
;; Entry: Search = looks for the directory
.proc SetCurrentPath
    mov  @Buffer, R1
    movb *R1, R0
    abs  @Pab + CpuPab::IN_VDP
    jeq  Take
    bl   @PointVdpFrom3::AtR1
    movb @VdpReadData, R0

    Take:
    li   R2, Pab + CpuPab::NAME_LENGTH
    cb   R0, @FindFileBlock::Found+3    ; $04
    jl   Bad
    cb   R0, @Bank3Bytes+13             ; $27
    jh   Bad
    movb R0, *R2+
    inc  R1
    srl  R0, 8
    abs  @Pab + CpuPab::IN_VDP
    jeq  CopyFromCpu

    CopyFromVdp:
    movb @VdpReadData, *R2+
    dec  R0
    jne  CopyFromVdp
    jmp  Copied

    CopyFromCpu:
    movb *R1+, *R2+
    dec  R0
    jne  CopyFromCpu

    Copied:
    movb @FloppyName+4, *R2             ; $2E
    clr  @OnFloppy
    li   R4, HardName

    CompareDevice:
    li   R5, Pab + CpuPab::NAME
    li   R0, 3

    Compare:
    cb   *R4+, *R5+
    jne  OtherDevice
    dec  R0
    jne  Compare
    movb *R5+, R4
    srl  R4, 8
    ai   R4, -'0'
    jeq  Bad
    cb   R6, @Subprogram::Others+2      ; $3B
    jeq  ForDirectory
    c    @DriveNumber, R4
    jne  Bad

    CheckPeriod:
    cb   *R5+, @FloppyName+4            ; $2E
    jne  Bad

    Search:
    movb @Pab + CpuPab::NAME_LENGTH, R4
    blwp @FindFileBlock
    mov  R0, R0
    jne  TransferSectorFor::Leave
    clr  @Subdirectory
    movb R4, @Pab + CpuPab::NAME_LENGTH

    ; Past the device's name and its period.
    srl  R4, 8
    ai   R4, -5
    li   R5, Pab + CpuPab::NAME + 5
    b    @ToBank0::FromVolume

    ForDirectory:
    abs  @OnFloppy
    jne  Floppy
    ci   R4, 3
    jh   Bad

    UseDrive:
    inc  @Pab + CpuPab::STATUS
    mov  R4, @DriveNumber
    jmp  CheckPeriod

    Floppy:
    ci   R12, CARD_CRU
    jeq  FirstCard
    ci   R4, 4
    jl   Bad
    ci   R4, 8
    jle  UseDrive

    Bad:
    b    @FileError

    FirstCard:
    li   R11, 4
    abs  @Emulating
    jeq  CheckLast
    inc  R11

    CheckLast:
    c    R4, R11
    jh   Bad
    jmp  UseDrive

    OtherDevice:
    ; After `WDS` try `DSK`.
    ci   R4, FloppyName
    jh   Bad
    li   R4, FloppyName
    seto @OnFloppy
    jmp  CompareDevice
.endproc

;; Runs a subprogram.
;;
;; In: R6 = its number, in the high byte.
;; Entry: Leave = ends with the result in R0
.proc Subprogram
    ori  R6, $3000
    bl   @StartSubprogram
    ci   R6, HARD_SET_PATH | $1000
    jeq  SetCurrentPath
    ci   R6, FLOPPY_FORMAT | $2000
    jeq  Format
    jh   Others
    b    @TransferSectorFor

    Others:
    ci   R6, CALL_DIR | $1000
    jne  WithFile
    b    @CallDirStatement

    Format:
    abs  @Emulating
    jeq  FormatIt
    c    @DriveNumber, @ForFile+8       ; $0001
    jne  FormatIt

    ; The file that stands for DSK1 isn't formatted.
    blwp @ReadUnitFrom3
    mov  @Scratch+FloppyVolume::SECTORS, @SavedPad + 2
    movb @Scratch+FloppyVolume::TRACK_SECTORS, @SavedDrive+1
    jmp  Leave

    FormatIt:
    seto @DetailedErrors
    blwp @FormatFrom3
    jmp  Leave

    WithFile:
    ; The others work on a file, or a directory, in the current directory.
    blwp @FindFileBlock
    mov  R0, R0
    jne  Leave
    mov  @SavedBuffer, R1
    clr  @Pab + CpuPab::RECORD_LENGTH
    mov  R8, @SectorBuffer
    abs  @OnFloppy
    jne  HasDirectory
    mov  @DriveNumber, R7
    sla  R7, 2
    mov  @CurrentPaths(R7), @Unit

    HasDirectory:
    mov  @Unit, @DirectoryUnit
    blwp @ReadUnitFrom3
    jeq  Leave

    ; The first name: the new one to rename.
    mov  @Directory::FILES(R8), @EntryCounts
    bl   @GetNameOperand
    mov  R0, R0
    jne  Leave
    a    @CurrentPaths + 2(R7), R2
    ci   R6, HARD_CREATE | $1000
    jl   ForFile
    b    @DirectorySubprogram

    ForFile:
    abs  @OnFloppy
    jeq  HardFile
    li   R7, 1
    mov  @Bank3Bytes, @EntryCounts      ; $7F00
    jmp  ReadIndex

    HardFile:
    ci   R2, MAXIMUM_PATH + 1
    jh   TooLong
    mov  @Directory::INDEX(R8), R7

    ReadIndex:
    mov  R7, @File::INDEX(R3)
    mov  R7, @Unit
    blwp @ReadUnitFrom3
    jeq  Leave

    Look:
    mov  @EntryCounts, R11
    srl  R11, 8
    mov  R9, @SectorBuffer
    mov  R8, R10
    blwp @FindNameFrom3
    jeq  Found
    mov  R0, R0
    jne  Leave
    ci   R6, HARD_RENAME | $1000
    jeq  IsNewName
    ci   R6, HARD_WRITE | $1000
    jne  ToFileError
    li   R0, ERROR_SPACE << 8
    mov  @LAST_FILE(R8), R11
    jne  Leave
    b    @ToBank0::Create

    TooLong:
    li   R0, ERROR_ATTRIBUTE << 8

    Leave:
    b    @FileError::Leave

    IsNewName:
    ; To rename: there is no file with the new name. Now look for the one with the old name.
    abs  @Pab + CpuPab::RECORD_LENGTH
    jne  ToFileError
    mov  R2, R3
    bl   @CopyNewName::Keep
    mov  @Pab + CpuPab::BUFFER, R1
    seto @Pab + CpuPab::RECORD_LENGTH
    bl   @GetNameOperand
    mov  R0, R0
    jne  Leave
    abs  @OnFloppy
    jne  Look
    mov  @DriveNumber, R11
    sla  R11, 2
    a    @CurrentPaths + 2(R11), R2
    ci   R2, MAXIMUM_PATH + 1
    jh   TooLong
    jmp  Look

    Found:
    ci   R6, HARD_RENAME | $1000
    jne  NotRename
    abs  @Pab + CpuPab::RECORD_LENGTH
    jeq  ToFileError

    ; Move the unit to the new name's place in the index, first all behind it up a place.
    mov  R8, R11
    ai   R11, 256
    mov  R3, R2
    mov  @Unit, R1

    MoveUp:
    mov  *R2, R0
    mov  R1, *R2+
    mov  R0, R1
    c    R2, R11
    jl   MoveUp

    ; The old place is the one that isn't the new.
    mov  R8, R5
    inct R3

    FindOld:
    c    *R5+, @Unit
    jne  FindOld
    c    R5, R3
    jeq  FindOld
    mov  R5, R10
    dect R10

    MoveDown:
    mov  *R5+, *R10+
    c    R5, R11
    jl   MoveDown
    mov  R1, @-2(R11)
    mov  R8, @SectorBuffer
    mov  @Unit, R10
    mov  R7, @Unit
    blwp @WriteUnitFrom3
    jeq  Leave
    mov  R10, @Unit
    mov  R9, @SectorBuffer

    WriteName:
    ; The new name goes to each of the file's FDRs.
    bl   @CopyNewName
    blwp @WriteUnitFrom3
    jeq  Leave
    bl   @ReadNextFdr
    jne  WriteName

    ToLeave:
    jmp  Leave

    ToFileError:
    b    @FileError

    NotRename:
    jh   Direct

    ; Protect the file, or not.
    li   R2, FLAG_PROTECTED << 8
    mov  R2, R3
    movb @SavedDrive+1, R0
    jne  SetFlags
    clr  R3

    SetFlags:
    szcb R2, @Fdr::FLAGS(R9)
    socb R3, @Fdr::FLAGS(R9)
    blwp @WriteUnitFrom3
    jeq  ToLeave
    bl   @ReadNextFdr
    jne  SetFlags
    jmp  ToLeave

    Direct:
    ; Direct access: R10 = the block for it, after the buffer's address.
    mov  @Pab + CpuPab::RECORD, R10
    inct R10
    ci   R6, HARD_READ | $1000
    jne  WriteDirect
    movb @SavedDrive+1, R2
    jne  Sectors
    mov  @Fdr::SECTORS(R9), *R10+
    mov  @Fdr::FLAGS(R9), R1
    mov  R1, *R10+
    mov  @Fdr::END_OFFSET(R9), R0
    mov  R0, *R10+
    mov  @Fdr::LAST(R9), *R10+
    andi R0, $FF
    jne  HasLength
    andi R1, FLAG_PROGRAM << 8
    jne  HasLength
    mov  @Fdr::LONG_LENGTH(R9), @2(R10)

    HasLength:
    abs  @OnFloppy
    jne  Success
    mov  @Fdr::EXTENDED(R9), R1
    mov  R1, R2
    srl  R1, 4
    andi R2, $0F00
    movb R1, *R10+
    movb R2, *R10

    Success:
    clr  R0
    jmp  ToLeave

    WriteDirect:
    movb @SavedDrive+1, R2
    jne  Sectors

    ; Write the file anew.
    mov  @Unit, @File::UNIT(R3)
    b    @ToBank0::MakeAgain

    Sectors:
    ; R1 = the buffer, R2 = how many sectors, R4:R5 = the first one, and R3:R6 = the file's size.
    srl  R2, 8
    mov  @-2(R10), R1
    mov  @Fdr::SECTORS(R9), R6
    clr  R3
    clr  R4
    abs  @OnFloppy
    jne  HasSize
    mov  @Fdr::EXTENDED(R9), R3
    srl  R3, 12
    mov  @8(R10), R4
    szcb R4, R4

    HasSize:
    mov  *R10, R5
    cb   @Pab, @HardName+3              ; $34
    jne  WriteSectors
    movb @Pab + CpuPab::IN_VDP, R7
    jeq  StartRead
    bl   @PointVdpFrom3
    .dbyt 16384

    StartRead:
    clr  R7

    NextRead:
    c    R4, R3
    jh   AllRead
    jl   ReadSector
    c    R5, R6
    jhe  AllRead

    ReadSector:
    blwp @FindFileSectorFrom3
    mov  R0, R0
    jne  Failed
    mov  R8, @SectorBuffer
    blwp @ReadUnitFrom3
    jeq  Failed
    inc  R7
    inc  R5
    jne  NoCarry
    inc  R4

    NoCarry:
    mov  R8, R11
    li   R0, 256
    abs  @Pab + CpuPab::IN_VDP
    jne  CopyToVdp

    CopyToCpu:
    movb *R11+, *R1+
    dec  R0
    jne  CopyToCpu
    jmp  CountRead

    CopyToVdp:
    movb *R11+, @VdpWriteData
    dec  R0
    jne  CopyToVdp

    CountRead:
    ab   @VolumeText+74, @SavedDrive+1  ; $FF
    jne  NextRead

    AllRead:
    swpb R7
    movb R7, @SavedDrive+1
    jmp  Done

    WriteSectors:
    movb @Pab + CpuPab::IN_VDP, R7
    jeq  NextWrite
    bl   @PointVdpFrom3::AtR1

    NextWrite:
    blwp @FindFileSectorFrom3
    mov  R0, R0
    jne  Failed
    mov  R8, R11
    li   R0, 256
    abs  @Pab + CpuPab::IN_VDP
    jne  CopyFromVdp

    CopyFromCpu:
    movb *R1+, *R11+
    dec  R0
    jne  CopyFromCpu
    jmp  WriteSector

    CopyFromVdp:
    movb @VdpReadData, *R11+
    dec  R0
    jne  CopyFromVdp

    WriteSector:
    mov  R8, @SectorBuffer
    blwp @WriteUnitFrom3
    jeq  Failed
    inc  R5
    jne  CountWrite
    inc  R4

    CountWrite:
    dec  R2
    jne  NextWrite

    Done:
    clr  R0

    Failed:
    mov  R0, @SavedResult
    b    @ToBank0
.endproc

;; Subprograms $28 to $2A create, delete and rename a directory in the current one.
;;
;; In: R2 = the length of its path. R6 = the subprogram. R7 = four times the drive. R8 = the current directory's record.
.proc DirectorySubprogram
    ci   R2, MAXIMUM_PATH - 1
    jh   ToError
    ci   R6, HARD_DELETE | $1000
    jne  NotDelete
    mov  @EntryCounts, R11
    szcb R11, R11
    mov  R8, R10
    ai   R10, Directory::LIST
    mov  R9, @SectorBuffer
    blwp @FindNameFrom3
    jeq  Delete
    mov  R0, R0
    jne  ToLeave

    ToError:
    li   R0, ERROR_FILE << 8

    ToLeave:
    b    @FileError::Leave

    Delete:
    ; It has to be empty.
    mov  @Directory::FILES(R9), R0
    jne  ToError
    dec  @Directory::FILES(R8)
    mov  R8, R10
    ai   R10, Directory::LIST
    mov  R8, R11
    ai   R11, 256
    mov  @Unit, R1

    Find:
    c    *R10+, R1
    jne  Find
    mov  R10, R5
    dect R5

    Remove:
    c    R10, R11
    jeq  Removed
    mov  *R10+, *R5+
    jmp  Remove

    Removed:
    mov  R8, @SectorBuffer
    mov  @CurrentPaths(R7), @Unit
    blwp @WriteUnitFrom3
    jeq  Subprogram::Failed

    ; Free its unit, and that of its index.
    clr  R2
    blwp @FreeUnitsFrom3
    mov  R0, R0
    jne  Subprogram::Failed
    mov  @Directory::INDEX(R9), R1
    blwp @FreeUnitsFrom3
    jmp  Subprogram::Failed

    NotDelete:
    jh   Rename

    ; Create one: a unit for the record and one for the index.
    mov  @EntryCounts, R11
    szcb R11, R11
    li   R0, ERROR_SPACE << 8
    ci   R11, MAXIMUM_DIRECTORIES
    jhe  Subprogram::Failed
    mov  R8, R10
    ai   R10, Directory::LIST
    mov  R9, @SectorBuffer
    blwp @FindNameFrom3
    jeq  ToError
    mov  R0, R0
    jne  ToLeaveToo
    li   R5, 2
    blwp @TakeUnitsFrom3
    mov  R0, R0
    jne  Subprogram::Failed
    mov  R1, R3
    inc  R1
    ci   R5, 2
    jeq  HasUnits
    mov  R1, R0
    blwp @TakeUnitsFrom3
    mov  R0, R0
    jne  Subprogram::Failed

    HasUnits:
    inc  @Directory::FILES(R8)
    mov  R8, R10
    ai   R10, 256
    mov  *R2, R4
    mov  R3, R7

    Insert:
    mov  R3, *R2+
    mov  R4, R3
    mov  *R2, R4
    c    R2, R10
    jl   Insert
    mov  R8, @SectorBuffer
    mov  @DriveNumber, R11
    sla  R11, 2
    mov  @CurrentPaths(R11), @Unit
    blwp @WriteUnitFrom3
    jeq  ToLeaveToo

    ; Fill the record.
    mov  R8, R2
    bl   @CopyNewName::ToR2
    ai   R2, 3
    li   R4, DirectoryMark
    movb *R4+, *R2+
    movb *R4+, *R2+
    movb *R4+, *R2+
    clr  *R2+
    mov  @Now, *R2+
    mov  @Today, *R2+
    clr  *R2+
    mov  R1, *R2+
    mov  @CurrentPaths(R11), *R2+

    ClearList:
    clr  *R2+
    c    R2, R10
    jl   ClearList
    mov  R7, @Unit
    blwp @WriteUnitFrom3
    jeq  ToLeaveToo
    mov  R8, R2

    ClearIndex:
    clr  *R2+
    c    R2, R10
    jl   ClearIndex
    mov  R7, @OWNER(R8)

    WriteLast:
    mov  R1, @Unit
    blwp @WriteUnitFrom3

    ToLeaveToo:
    b    @FileError::Leave

    Rename:
    ; No directory may have the new name.
    mov  @EntryCounts, R11
    szcb R11, R11
    mov  R8, R10
    ai   R10, Directory::LIST
    mov  R9, @SectorBuffer
    blwp @FindNameFrom3
    jeq  Exists
    mov  R0, R0
    jne  ToLeaveToo
    mov  R2, R3
    bl   @CopyNewName::Keep
    mov  @Pab + CpuPab::BUFFER, R1
    bl   @GetNameOperand
    mov  @EntryCounts, R11
    szcb R11, R11
    mov  R8, R10
    ai   R10, Directory::LIST
    blwp @FindNameFrom3
    jeq  HasOld
    mov  R0, R0
    jne  ToLeaveToo

    Exists:
    b    @FileError

    HasOld:
    bl   @CopyNewName
    blwp @WriteUnitFrom3
    jeq  ToLeaveToo
    mov  R8, R10
    ai   R10, $0102
    mov  R8, R11
    ai   R11, Directory::LIST
    mov  @Unit, R7
    mov  R3, R2

    MoveUp:
    mov  *R2, R6
    mov  R7, *R2+
    mov  R6, R7
    c    R2, R10
    jl   MoveUp
    inct R3

    FindOld:
    c    *R11+, @Unit
    jne  FindOld
    c    R11, R3
    jeq  FindOld
    mov  R11, R5
    dect R5

    MoveDown:
    mov  *R11+, *R5+
    c    R11, R10
    jl   MoveDown

    ; This is the first hard disk's directory, whatever the drive.
    mov  R8, @SectorBuffer
    mov  @CurrentPaths + 4, R1
    jmp  WriteLast
.endproc

;; Goes on with subprogram $25 for a new file: takes over its parameters and its sectors.
;;
;; In: R3 = the file's <File>. R9 = its FDR.
.proc FillFile
    clr  *R3
    mov  @Pab + CpuPab::RECORD, R10
    inct R10
    mov  *R10+, R5
    abs  @OnFloppy
    jne  HasSectors
    mov  R5, @Fdr::SECTORS(R9)

    HasSectors:
    mov  *R10, R0
    coc  @TransferSectorFor+14, R0      ; $0100
    jeq  CopyFlags
    movb @3(R10), R0
    jne  CopyFlags
    mov  @8(R10), @Fdr::LONG_LENGTH(R9)

    CopyFlags:
    mov  *R10+, @Fdr::FLAGS(R9)
    mov  *R10+, @Fdr::END_OFFSET(R9)
    mov  *R10+, @Fdr::LAST(R9)
    clr  R4
    abs  @OnFloppy
    jne  TakeSectors
    socb @ShowDrive::Protection+12, @Fdr::FLAGS(R9) ; $10
    mov  *R10, R4
    mov  R4, R2
    swpb R2
    sla  R4, 4
    socb R4, R2
    movb R2, @Fdr::EXTENDED(R9)
    srl  R4, 12

    TakeSectors:
    ; Find the last sector, so that the file gets all of them.
    dec  R5
    joc  Extend
    dec  R4
    jnc  Write

    Extend:
    blwp @FindFileSectorFrom3
    mov  R0, R0
    jne  ToDone

    Write:
    bl   @StoreFdr

    ToDone:
    ; This loses an error's number.
    b    @Subprogram::Done
.endproc

;; Copies a name of ten characters.
;;
;; Uses: R0, R2.
;; Entry: Keep = from `Name` to the place for the new name
;; Entry: ToR2 = from `Name` to R2
;; Entry: Copy = from R0 to R2
.proc CopyNewName
    ; From the place for the new name to R9.
    mov  R9, R2
    li   R0, Pab + CpuPab::NAME
    jmp  Copy

    Keep:
    li   R2, Pab + CpuPab::NAME

    ToR2:
    li   R0, Name

    Copy:
    mov  *R0+, *R2+
    mov  *R0+, *R2+
    mov  *R0+, *R2+
    mov  *R0+, *R2+
    mov  *R0+, *R2+
    b    *R11
.endproc

;; Runs a `CALL` statement other than FILES and DIR.
;;
;; In: R2 = its number, in the high byte. R11 = the return address.
.proc Call
    mov  R11, @CallerReturn
    movb R2, @Pab
    srl  R2, 7
    mov  @Statements - 2 * (CALL_ILR >> 8)(R2), R2
    b    *R2
.endproc

;; The routines of the statements.
Statements:
    .dbyt IlrStatement                  ; CALL_ILR
    .dbyt LlrStatement                  ; CALL_LLR
    .dbyt MdmStatement::Lr              ; CALL_LR
    .dbyt MdmStatement                  ; CALL_MDM
    .dbyt DtStatement                   ; CALL_DT

;; `CALL DIR` shows the line of a file or directory.
;;
;; In: R7 = the name's address. Name = the type, the length of the records and the size.
.proc ShowFile
    mov  R7, @Name + 8
    li   R5, FileText
    mov  @Name + 4, R0
    mov  @Name + 6, R1
    clr  R10
    mov  @Name + 2, R11
    jmp  ShowVolume::Start

    PutText:
    ; A minus sign in the text stands for the rest of its length.
    srl  R7, 8

    NextCharacter:
    ci   R2, '-' + SCREEN_OFFSET << 8
    jeq  PutCharacter
    movb *R5+, R2
    ai   R2, SCREEN_OFFSET << 8

    PutCharacter:
    movb R2, @VdpWriteData
    dec  R7
    jne  NextCharacter
    jmp  ShowVolume::Next
.endproc

;; What <ShowVolume> shows: texts with their length before them, and commands. A minus sign repeats up to the length.
VolumeText:
    .byte 6, "DRIVE=", SHOW_DRIVE
    .byte 11, " DIRECTORY=", SHOW_NAME, NEW_LINE
    .byte 5, "USED=", SHOW_NUMBER, 12
    .byte 11, " AVAILABLE=", SHOW_NUMBER, 12, NEW_LINE
    .byte 28, " FILENAME   SIZE    TYPE   P", NEW_LINE
    .byte 10, "-", 1, " ", 6, "-", 1, " ", 8, "-", 2, " -", END_OF_LINE

;; What <ShowFile> shows.
FileText:
    .byte SHOW_NAME, 1, " ", SHOW_NUMBER, 12, SHOW_TYPE, SHOW_NUMBER, 10, SHOW_PROTECTION

;; `CALL DIR` shows the lines above the files: the drive, the directory, and how many sectors are used and free.
;;
;; In: Name = the units on the disk. R7 = those that are free. R8 = the volume's or the directory's record.
;; Entry: Start = shows a text, with its place in R5
;; Entry: Next = goes on with it
.proc ShowVolume
    mov  @Subdirectory, R11
    jne  HasName
    mov  R8, R11

    HasName:
    mov  R11, @Name + 8
    mov  @Name, R0
    s    R7, R0
    mov  R7, R10
    clr  R5
    abs  @OnFloppy
    jne  Scale
    mov  @DriveNumber, R5
    sla  R5, 3
    mov  @DriveTables + DriveTable::PLACES(R5), R5
    srl  R5, 12

    Scale:
    inc  R5
    mpy  R5, R10
    mpy  R5, R0
    li   R5, VolumeText

    Start:
    blwp @ScrollScreen

    Next:
    clr  R7
    clr  R2
    movb *R5+, R7
    cb   R7, @VolumeText+7              ; $F9
    jl   ShowFile::PutText
    srl  R7, 7
    mov  @Commands - 2 * SHOW_DRIVE(R7), R7
    b    *R7
.endproc

;; The commands in a text.
Commands:
    .dbyt ShowDrive                     ; SHOW_DRIVE
    .dbyt ShowDrive::Protection         ; SHOW_PROTECTION
    .dbyt ShowDrive::Type               ; SHOW_TYPE
    .dbyt ShowDrive::EndOfLine          ; END_OF_LINE
    .dbyt ShowDrive::ShowName           ; SHOW_NAME
    .dbyt ShowDrive::Number             ; SHOW_NUMBER
    .dbyt ShowVolume::Start             ; NEW_LINE

;; The commands in a text of `CALL DIR`. Each goes back to <ShowVolume::Next>.
;;
;; Entry: Number = a number, with its width in the next byte
;; Entry: ShowName = the name at `Name + 8`
;; Entry: NextCharacter = R7 characters from R6 on
;; Entry: Type = the type of a file
;; Entry: Protection = a P for a protected file
;; Entry: EndOfLine = goes on with the next line. A key stops the listing until the next one, and CLEAR ends it
.proc ShowDrive
    li   R2, '0' + SCREEN_OFFSET << 8
    ab   @DriveNumber+1, R2
    movb R2, @VdpWriteData
    jmp  ShowVolume::Next

    Number:
    movb *R5+, R7
    srl  R7, 8
    blwp @PutDecimal
    mov  R10, R0
    mov  R11, R1
    jmp  ShowVolume::Next

    ShowName:
    mov  @Name + 8, R6
    li   R7, NAME_SIZE

    NextCharacter:
    movb *R6+, R2
    ai   R2, SCREEN_OFFSET << 8
    movb R2, @VdpWriteData
    dec  R7
    jne  NextCharacter
    jmp  ShowVolume::Next

    Type:
    mov  @Name, R6
    abs  R6
    sla  R6, 2
    ai   R6, TypeNames - TYPE_SIZE
    li   R7, TYPE_SIZE
    jmp  NextCharacter

    Protection:
    mov  @Name, R7
    jgt  EndOfLine
    movb @PutDecimal::HasDigit+10, @VdpWriteData ; $80
    nop
    movb @FilesHeader+4, @VdpWriteData  ; $B0

    EndOfLine:
    mov  @KeyUnit, @SavedUnit
    mov  @GplStatus, @SavedStatus
    mov  @SavedKeyUnit, @KeyUnit
    bl   @ConsoleScan
    mov  @CardWsR12, R12
    movb @GplStatus, R1
    jeq  NextLine

    ; FCTN 4 (CLEAR) ends the listing, and another key stops it until the next key.
    cb   @Key, @PutDecimal::HasDigit+15 ; $02
    jeq  Break

    WaitForKey:
    bl   @ConsoleScan
    mov  @CardWsR12, R12
    movb @GplStatus, R1
    jeq  WaitForKey
    cb   @Key, @PutDecimal::HasDigit+15 ; $02
    jeq  Break

    NextLine:
    inc  @Pab + CpuPab::RECORD
    mov  @SavedStatus, @GplStatus
    mov  @SavedUnit, @KeyUnit
    li   R0, BANK1_DIRECTORY
    b    @BankCode::InBank1

    Break:
    szcb @BasicToken, @BasicToken
    jmp  CallFilesStatement::Leave
.endproc

;; The types of a file, from 1 on.
TypeNames:
    .byte " D/F D/V I/F I/V"
    .byte " PGM DIR EMU"

;; `CALL FILES` with a number sets how many files can be open.
;;
;; Entry: Leave = goes back to BASIC, where a wrong statement still has its token
;; Entry: Direct = subprogram $16, with the number in `SavedDrive`
.proc CallFilesStatement
    li   R1, 6
    bl   @GetTokens
    ci   R0, LEFT_PARENTHESIS << 8 | UNQUOTED_STRING
    jne  Leave

    ; The number is one digit, and then come the parenthesis and the end.
    bl   @GetTokens::Next
    mov  R0, R2
    bl   @GetTokens::Next
    ci   R0, RIGHT_PARENTHESIS << 8
    jne  Leave
    mov  R2, R0
    ai   R0, -($0100 | '0')
    movb R0, R0
    jne  Leave
    swpb R0
    bl   @ChangeFiles
    movb R1, R1
    jne  Leave
    a    @PutTheUtilities+2, @BasicTokenPointer ; $000C
    szcb @BasicToken, @BasicToken

    Leave:
    b    @ToBank0

    Direct:
    movb @SavedDrive, R0
    bl   @ChangeFiles
    jmp  Leave
.endproc

;; Changes the number of buffers for files at the top of VDP RAM. They are for the programs that look for them: this
;; card has its own RAM for eleven files.
;;
;; In: R0 = the number, 1 to 9, in the high byte.
;; Out: R1 = 0, or $FFFF for a number that isn't possible. SavedResult = its high byte.
;; Uses: R0, R2, R3, R9, R10.
.proc ChangeFiles
    mov  R11, R10
    seto R1
    srl  R0, 8
    jeq  Return
    ci   R0, 9
    jh   Return
    mov  @FileLimit, R9
    mov  @SavedVdpTop, R1
    inc  R1

    ; Take the old header away.
    bl   @PointVdpFrom3
    .dbyt 16384
    clr  R2
    li   R3, 5

    ClearHeader:
    movb R2, @VdpWriteData
    dec  R3
    jne  ClearHeader
    mov  @SavedVdpTop, R1

    Adjust:
    c    R0, R9
    jl   Fewer
    jeq  PutHeader
    ai   R1, -FILE_BUFFER
    inc  R9
    jmp  Adjust

    Fewer:
    ai   R1, FILE_BUFFER
    dec  R9
    jmp  Adjust

    PutHeader:
    mov  R9, @FileLimit
    mov  R1, @SavedVdpTop
    inc  R1
    bl   @PointVdpFrom3
    .dbyt 16384
    li   R1, FilesHeader
    li   R2, 3

    CopyHeader:
    movb *R1+, @VdpWriteData
    dec  R2
    jne  CopyHeader
    movb R12, @VdpWriteData
    clr  R1
    movb @FileLimit+1, @VdpWriteData

    Return:
    movb R1, @SavedResult
    b    *R10
.endproc

;; `CALL DIR` with a path, or with the number of a floppy drive.
.proc CallDirStatement
    seto @Pab + CpuPab::IN_VDP
    li   R1, 4
    bl   @GetTokens
    ai   R0, $10000 - (LEFT_PARENTHESIS << 8 | QUOTED_STRING)
    jeq  WithPath
    dec  R0
    jne  CallFilesStatement::Leave
    bl   @GetTokens::Next
    mov  R0, R2
    bl   @GetTokens::Next
    ci   R0, RIGHT_PARENTHESIS << 8
    jne  ToLeave
    ai   R2, -($0100 | '0')
    jeq  ToLeave
    ci   R12, CARD_CRU
    jne  OtherCard

    ; The card at the usual address has the drives up to 4, and 5 with a file that stands for DSK1.
    ci   R2, 5
    jh   NotHere
    jl   MakePath
    abs  @Emulating
    jeq  NotHere

    MakePath:
    ; Make the path `DSKn.`. The digit is a wrong byte, from $3n00, but only <DriveNumber> counts.
    mov  R2, @DriveNumber
    li   R11, Pab + CpuPab::NAME_LENGTH
    movb @ChangeFiles+35, *R11+         ; $05
    li   R1, FloppyName
    movb *R1+, *R11+
    movb *R1+, *R11+
    movb *R1+, *R11+
    ori  R2, '0'
    swpb R2
    movb *R2, *R11+
    inc  R1
    movb *R1, *R11
    a    @Bank3Bytes+4, @BasicTokenPointer ; $000A
    seto @OnFloppy
    b    @SetCurrentPath::Search

    OtherCard:
    ci   R2, 4
    jle  NotHere
    ci   R2, 8
    jle  MakePath

    NotHere:
    dect @CallerReturn

    ToLeave:
    b    @ToBank0

    WithPath:
    a    @OtherCard+8, @BasicTokenPointer ; $0008
    movb @VdpReadData, R0
    srl  R0, 8
    a    R0, @BasicTokenPointer
    sla  R0, 8
    b    @SetCurrentPath::Take
.endproc

;; Takes the text in a `CALL` statement's parentheses. The utilities are put in the memory expansion if they aren't
;; there, but that loses R0, so it looks in the wrong place then.
;;
;; In: R0 = how far the text's token is from BASIC's place in the program.
;; Out: R1 = the text. R3 = its length, in the high byte.
;; Uses: R0, R2, R6, R9.
.proc GetText
    mov  R11, R9
    c    @LoaderMark, @PowerUpHere+2    ; $A55A
    jeq  HasUtilities
    bl   @PutTheUtilities

    HasUtilities:
    a    @BasicTokenPointer, R0
    li   R2, 116
    li   R1, Scratch
    blwp @ReadManyVector
    cb   *R1+, @QuotedText              ; $C7
    jne  IlrStatement::Leave
    movb *R1+, R3
    jeq  IlrStatement::Leave
    b    *R9
.endproc

;; `CALL ILR` puts the loader and the utilities in the memory expansion.
;;
;; Entry: EndStatement = goes back to BASIC after the statement
;; Entry: Leave = goes back to BASIC
.proc IlrStatement
    bl   @PutTheUtilities
    a    @FindFileBlock::Found+2, @BasicTokenPointer ; $0004

    EndStatement:
    szcb @BasicToken, @BasicToken

    Leave:
    li   R0, BANK0_LEAVE
    b    @BankCode::InBank0
.endproc

;; `CALL LLR` runs a program that is loaded, by its name.
.proc LlrStatement
    li   R0, 5
    bl   @GetText
    li   R2, Float
    mov  R2, R5

    Fill:
    movb @TypeNames, *R5+               ; $20
    ci   R5, Float + 8
    jne  Fill
    srl  R3, 8
    ci   R3, 6
    jh   IlrStatement::Leave

    Copy:
    movb *R1+, *R2+
    dec  R3
    jne  Copy
    mov  @LoaderMark+2, R9
    jmp  MdmStatement::Run
.endproc

;; `CALL MDM` runs the disk manager, DSK1.MDM.
;;
;; Entry: Lr = `CALL LR` loads a file of object code
;; Entry: Load = loads the file with the name at R4
;; Entry: Run = goes to the routine in R9
.proc MdmStatement
    a    @FindFileBlock::Found+2, @BasicTokenPointer ; $0004
    bl   @PutTheUtilities
    li   R4, ManagerName
    jmp  Load

    Lr:
    li   R0, 4
    bl   @GetText
    li   R4, Scratch + 1

    Load:
    ; A PAB in VDP RAM, and the file's name after it.
    li   R1, LoaderPabStart
    li   R0, LOADER_PAB
    li   R2, 9
    blwp @WriteManyVector
    ai   R0, 9
    mov  R0, @NameEnd
    mov  R4, R1
    movb *R1, R2
    srl  R2, 8
    inc  R2
    blwp @WriteManyVector
    mov  @LoaderMark+4, R9

    Run:
    mov  @CallerReturn, R11
    inct R11
    clr  R0

    ; Two bytes earlier the utilities have an instruction that turns the card off, with 0 in R0.
    dect R9
    b    *R9
.endproc

;; The start of the PAB, up to the name's length.
LoaderPabStart:
    .byte 0, FILE_INPUT, >LOADER_BUFFER, <LOADER_BUFFER, 0, 0, 0, 0, SCREEN_OFFSET

;; The token before a text in quotes.
QuotedText:
    .byte QUOTED_STRING

;; `CALL DT` asks for the date and the time.
.proc DtStatement
    a    @ChangeFiles::PutHeader+22, @BasicTokenPointer ; $0003
    blwp @AskTimeFrom3
    jmp  IlrStatement::EndStatement
.endproc

;; Reads two bytes of BASIC's program.
;;
;; In: R1 = how far they are from BASIC's place in the program.
;; Out: R0 = the bytes.
;; Uses: R1.
;; Entry: Next = reads the next two
.proc GetTokens
    a    @BasicTokenPointer, R1
    swpb R1
    movb R1, *R15
    swpb R1
    movb R1, *R15
    nop

    Next:
    movb @VdpReadData, R0
    swpb R0
    movb @VdpReadData, R0
    swpb R0
.endproc

;; <PutUtilities> comes here, and this goes back to the caller of <PutTheUtilities>.
AfterUtilities:
    b    *R11

;; Puts the utilities in the memory expansion, and goes on after the call: <PutUtilities>.
.proc PutTheUtilities
    li   R0, BANK1_UTILITIES
    b    @BankCode::InBank1
.endproc

;; Shows a number, with spaces before it. The registers below are the caller's.
;;
;; In: R0 = the number's high word. R1 = its low word. R7 = twice the number of digits: 10 for five, or 12 for six. A
;;   larger number is asterisks with 12.
.proc PutDecimal
    .dbyt CardWs, PutDecimal::Enter

    Enter:
    clr  R10
    mov  *R13, R6
    mov  @2(R13), R7
    mov  @14(R13), R4
    ci   R4, 12
    jl   NextDigit
    div  @Bank3Bytes+10, R6             ; $2710
    jno  Fits

    TooBig:
    li   R5, '*' + SCREEN_OFFSET << 8

    Star:
    movb R5, @VdpWriteData
    dect R4
    jne  Star
    rtwp

    Fits:
    ci   R6, 100
    jhe  TooBig
    clr  R5
    div  @Bank3Bytes+4, R5              ; $000A
    mov  R5, R5
    jeq  PutFirst
    ai   R5, '0' - ' '
    inc  R10
    swpb R5

    PutFirst:
    ai   R5, ' ' + SCREEN_OFFSET << 8
    movb R5, @VdpWriteData
    dect R4
    jmp  HasDigit

    NextDigit:
    clr  R6
    div  @Bank3Bytes(R4), R6

    HasDigit:
    mov  R6, R6
    jne  IsDigit
    mov  R10, R10
    jne  IsDigit

    ; A zero before the first digit is a space, but not the last one.
    li   R6, ' ' + SCREEN_OFFSET << 8
    ci   R4, 2
    jne  PutDigit

    IsDigit:
    ai   R6, '0' + SCREEN_OFFSET
    inc  R10
    swpb R6

    PutDigit:
    movb R6, @VdpWriteData
    dect R4
    jne  NextDigit
    rtwp
.endproc

;; Sets the address in VDP RAM to read from, or, with $4000 in the word, to write to.
;;
;; In: R1 = the address, and in the first entry the word after the call = what to add.
;; Uses: R1.
;; Entry: AtR1 = with the address in R1 alone
.proc PointVdpFrom3
    a    *R11+, R1

    AtR1:
    swpb R1
    movb R1, @VdpWriteAddress
    swpb R1
    movb R1, @VdpWriteAddress
    b    *R11
.endproc

;; Writes the file's FDR.
;;
;; In: R3 = the file's <File>. R9 = the FDR.
;; Out: equal = set for an error, with its number in R0.
;; Uses: R0.
.proc StoreFdr
    mov  R9, @SectorBuffer
    mov  @File::UNIT(R3), @Unit
    movb @File::PLACES(R3), R0
    srl  R0, 12
    mov  R0, @Place
    blwp @WriteUnitFrom3
    b    *R11
.endproc

;; Finds the block of the open file with the PAB's name, or a free block. The registers below are the caller's.
;;
;; In: Pab = the name.
;; Out: R0 = 0, or an error when there is no free block. R2 = the block's place in the card's RAM, or `NO_FILE` for a
;;   file that isn't open. R3, R8 and R9 = the <File>, the buffer and the FDR.
;; Entry: NoName = without a name, so that none is found
;; Entry: ForOthers = begins the routine for the other banks
.proc FindFileBlock
    .dbyt CardWs, FindFileBlock::NoName

    NoName:
    mov  @OwnBank3, @CardBank           ; $1B00
    clr  @Pab + CpuPab::NAME_LENGTH

    ForOthers:
    li   R0, ERROR_ATTRIBUTE << 12
    clr  R3
    li   R4, FIRST_FILE
    cb   @Pab + CpuPab::NAME_LENGTH, @Subprogram::HardFile+3 ; $28
    jh   Return

    NextFile:
    li   R1, Pab + CpuPab::NAME_LENGTH
    bl   @MapFile
    mov  *R2, R6
    jeq  IsFree
    mov  R2, R10
    ai   R10, File::NAME
    movb *R1+, R11
    cb   *R10+, R11
    jne  NotThis
    srl  R11, 8

    Compare:
    cb   *R10+, *R1+
    jne  NotThis
    dec  R11
    jne  Compare
    mov  R2, R3
    mov  *R3, R8
    szcb R8, R8
    mov  R8, @DriveNumber
    mov  R3, @6(R13)
    mov  @File::BUFFER(R3), @16(R13)
    mov  @File::FDR(R3), @18(R13)
    mov  @File::PAGE(R3), @DmaOffset
    mov  @File::FLOPPY(R3), @OnFloppy
    jmp  Found

    IsFree:
    mov  R4, R3

    NotThis:
    ai   R4, FILE_SIZE
    ci   R4, NO_FILE
    jne  NextFile

    ; It isn't open. The error for no free block is twice that for a name that is too long.
    sla  R0, 1
    mov  R3, R3
    jeq  Return
    mov  R3, R5
    bl   @MapFile::Pages

    ; The page of the block's start is what the controller adds to an address.
    mov  R3, R11
    andi R11, $7C00
    andi R3, $03FF
    ai   R3, FileWindow
    mov  R11, @File::PAGE(R3)
    mov  @OnFloppy, @File::FLOPPY(R3)
    mov  R11, @DmaOffset
    mov  R3, @6(R13)
    ai   R3, File::DATA
    mov  R3, @16(R13)
    ai   R3, FILE_BUFFER_SIZE
    mov  R3, @18(R13)

    Found:
    mov  R4, @4(R13)
    clr  R0

    Return:
    mov  R0, *R13
    b    @BankCode::Return
.endproc

;; Maps the two pages of the card's RAM that have a file's block.
;;
;; In: R4 = the block's place in the card's RAM.
;; Out: R2 = its address.
;; Uses: R5.
;; Entry: Pages = with the address already made, and the place in R5 too
.proc MapFile
    mov  R4, R5
    mov  R4, R2
    andi R2, $03FF
    ai   R2, FileWindow

    Pages:
    srl  R5, 2
    ai   R5, BANK_CODE_PAGES
    ai   R12, PAGE_OUTPUTS
    ldcr R5, 5
    ai   R5, $0100
    ai   R12, 5 * 2
    ldcr R5, 5
    andi R12, $FF00
    b    *R11
.endproc

;; Moves the screen's rows up, and clears the last one.
;;
;; Entry: Start = begins the routine
.proc ScrollScreen
    .dbyt FileWs, ScrollScreen::Enter

    Enter:
    mov  @OwnBank3, @FileBank           ; $1B00

    Start:
    li   R7, SCREEN_COLUMNS
    mov  R7, R1
    li   R9, VdpWriteData

    NextRow:
    li   R6, RowBuffer
    bl   @PointVdpFrom3::AtR1

    Read:
    movb @VdpReadData, *R6+
    ci   R6, RowBuffer + SCREEN_COLUMNS
    jne  Read
    ai   R1, $4000 - SCREEN_COLUMNS
    bl   @PointVdpFrom3::AtR1
    li   R6, RowBuffer

    Write:
    movb *R6+, *R9
    ci   R6, RowBuffer + SCREEN_COLUMNS
    jne  Write
    ai   R1, 2 * SCREEN_COLUMNS - $4000
    ci   R1, SCREEN_SIZE
    jne  NextRow

    Clear:
    movb @PutDecimal::HasDigit+10, *R9  ; $80
    dec  R7
    jne  Clear

    ; The text begins in its third column.
    li   R1, $4000 | SCREEN_SIZE - SCREEN_COLUMNS + 2
    bl   @PointVdpFrom3::AtR1
    b    @BankCode::Return
.endproc

;; Saves the scratchpad: <SaveScratchpad>.
.proc SavePadFrom3
    .dbyt CardWs, SavePadFrom3::Enter

    Enter:
    clr  R0                             ; BANK0_SAVE
    mov  @OwnBank3, @CardBank           ; $1B00
    jmp  ToBank0::Go
.endproc

;; Goes on in the first bank.
;;
;; Entry: FromVolume = looks for the rest of a path
;; Entry: Create = creates the file
;; Entry: Go = goes to the first bank with the routine in R0
;; Entry: MakeAgain = frees the file's units to write it anew
.proc ToBank0
    li   R0, BANK0_SUCCESS
    jmp  Go

    FromVolume:
    li   R0, BANK0_FROM_VOLUME
    jmp  Go

    Create:
    li   R0, BANK0_CREATE_FILE

    Go:
    jmp  BankCode::InBank0

    MakeAgain:
    li   R0, BANK0_DELETE
    jmp  Go
.endproc

;; Asks for the date and time.
;;
;; Entry: ToGo = goes to the third bank with the routine in R0
.proc AskTimeFrom3
    .dbyt CardWs, AskTimeFrom3::Enter

    Enter:
    li   R0, BANK2_ASK_TIME

    ToGo:
    jmp  ReadUnitFrom3::Go
.endproc

;; Reads a sector, given by its unit.
;;
;; Entry: Go = goes to the third bank with the routine in R0
.proc ReadUnitFrom3
    .dbyt SectorWs, ReadUnitFrom3::Enter

    Enter:
    clr  R0                             ; BANK2_READ_UNIT

    Go:
    jmp  BankCode
.endproc

;; Writes a sector, given by its unit.
.proc WriteUnitFrom3
    .dbyt SectorWs, WriteUnitFrom3::Enter

    Enter:
    li   R0, BANK2_WRITE_UNIT
    jmp  ReadUnitFrom3::Go
.endproc

;; Reads the clock.
.proc GetTimeFrom3
    .dbyt CardWs, GetTimeFrom3::Enter

    Enter:
    li   R0, BANK2_GET_TIME
    jmp  ReadUnitFrom3::Go
.endproc

;; Looks for a name in a directory's index.
.proc FindNameFrom3
    .dbyt CardWs, FindNameFrom3::Enter

    Enter:
    li   R0, BANK2_FIND_NAME
    jmp  ReadUnitFrom3::Go
.endproc

;; Takes units that are free.
.proc TakeUnitsFrom3
    .dbyt CardWs, TakeUnitsFrom3::Enter

    Enter:
    li   R0, BANK2_TAKE_UNITS
    jmp  ReadUnitFrom3::Go
.endproc

;; Frees units.
.proc FreeUnitsFrom3
    .dbyt CardWs, FreeUnitsFrom3::Enter

    Enter:
    li   R0, BANK2_FREE_UNITS
    jmp  ReadUnitFrom3::Go
.endproc

;; Finds a sector of the file.
.proc FindFileSectorFrom3
    .dbyt FileWs, FindFileSectorFrom3::Enter

    Enter:
    li   R0, BANK2_FIND_SECTOR
    jmp  ReadUnitFrom3::Go
.endproc

;; Formats a floppy disk.
.proc FormatFrom3
    .dbyt SectorWs, FormatFrom3::Enter

    Enter:
    li   R0, BANK2_FORMAT
    jmp  ReadUnitFrom3::Go
.endproc

;; The bank's own number.
OwnBank3:
    .dbyt BANK_3

    .res CONTROLLER_SPACE, $FF
