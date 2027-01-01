; rom: $E00000-$E3FFFF sha256=ad2f9ced7d972679b2549c9e2977630ecf4a542d1bab0af941dfaa99907c73b4
; data: $E00002-$E0002F
; data: $E0022C-$E0023B
; data: $E0039A-$E0039B
; data: $E0039E-$E0039F
; data: $E003A2-$E003A5
; data: $E003AA-$E003B1
; data: $E003BA-$E003BD
; data: $E0049A-$E0049D
; data: $E00626-$E00629
; data: $E00630-$E00633
; data: $E00836-$E00857
; data: $E0093E-$E00961
; data: $E00BD0-$E00BEF
; data: $E00DA4-$E00EDB
; data: $E00F30-$E00FAF
; data: $E0119A-$E011B9
; data: $E011E4-$E011F7
; data: $E0139E-$E013D1
; data: $E01A62-$E01A71
; data: $E01CF2-$E01D09
; data: $E02384-$E023D3
; data: $E0245A-$E02479
; data: $E0271E-$E02729
; data: $E027F4-$E0285B
; data: $E0295C-$E02987
; data: $E02E3E-$E02EC1
; data: $E02F8A-$E02F9D
; data: $E02FEE-$E03029
; data: $E03408-$E0340B
; data: $E035C4-$E035C7
; data: $E03EDE-$E03EE1
; data: $E05E6A-$E05ED1
; data: $E06058-$E0607F
; data: $E060F0-$E060FD
; data: $E061BE-$E06203
; data: $E06488-$E06497
; data: $E06602-$E06621
; data: $E066E2-$E06701
; data: $E06922-$E06971
; data: $E06B5C-$E06B63
; data: $E06D4C-$E06D6B
; data: $E06EC4-$E06EF5
; data: $E070EC-$E07113
; data: $E0733A-$E07351
; data: $E07382-$E073D1
; data: $E0B6EE-$E0B6EF
; data: $E0BCFE-$E0BD01
; data: $E0BDDE-$E0BDE5
; data: $E0BE70-$E0BE91
; data: $E0BFAC-$E0BFB3
; data: $E0BFE2-$E0C053
; data: $E0C32E-$E0C357
; data: $E0C986-$E0C99D
; data: $E0C9D2-$E0C9F1
; data: $E0CCA8-$E0CCF5
; data: $E0CFEE-$E0D021
; data: $E0D146-$E0D165
; data: $E0DA74-$E0DA77
; data: $E0DBF0-$E0DBF3
; data: $E0DC80-$E0DCAF
; data: $E0DDF4-$E0DE83
; data: $E0DF14-$E0DF53
; data: $E0DFA0-$E0DFC1
; data: $E0E21A-$E0E21D
; data: $E0E22E-$E0E22F
; data: $E0E23C-$E0E23D
; data: $E0E260-$E0E261
; data: $E0E276-$E0E277
; data: $E0E2A8-$E0E2AB
; data: $E0E2BE-$E0E2BF
; data: $E0E2C8-$E0E2CD
; data: $E0E2DE-$E0E2DF
; data: $E0E2E8-$E0E2ED
; data: $E0E30A-$E0E30D
; data: $E0E32C-$E0E32F
; data: $E0E342-$E0E343
; data: $E0E34A-$E0E351
; data: $E0E36C-$E0E36F
; data: $E0E38E-$E0E391
; data: $E0E3B0-$E0E3B3
; data: $E0E3D4-$E0E3D5
; data: $E0E3F2-$E0E3F9
; data: $E0E42C-$E0E43B
; data: $E0E508-$E0E527
; data: $E0E5A0-$E0E5AB
; data: $E0E6A6-$E0E6AD
; data: $E0E8F2-$E0E901
; data: $E0E9DE-$E0E9ED
; data: $E0EDFC-$E0EDFF
; data: $E0F014-$E0F0C5
; data: $E1A7AC-$E1A7B3
; data: $E20F3A-$E20F69
; data: $E21358-$E2135D
; data: $E2138A-$E2138F
; data: $E21594-$E215A3
; data: $E219FC-$E21A37
; data: $E21EE2-$E21EE3
; data: $E22082-$E22087
; data: $E22870-$E22871
; data: $E303F8-$E303FB
; data: $E30404-$E3040B
; data: $E32572-$E3FFFF
;; The names of the Atari ST family's TOS 2.06, $E00000-$E3FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M68000

.include "../SystemVariables.asm"

.include "../Hardware.asm"

;; <DriveState::TRACK>: where the drive's head is isn't known.
TRACK_UNKNOWN = -256

;; <AccessSoundChip>: bit 7 has it write the register, and not only read it. It is negative as `MOVEQ` takes a byte with
;; its sign.
SOUND_WRITES = -128

;; GEMDOS's records don't fit together.
ERROR_INTERNAL = -65

;; No more file matches.
ERROR_NO_MORE_FILES = -49

;; No memory was given out at this address.
ERROR_BAD_BLOCK = -40

;; There isn't enough memory.
ERROR_NO_MEMORY = -39

;; The handle stands for nothing.
ERROR_BAD_HANDLE = -37

;; The file can't be used so.
ERROR_NO_ACCESS = -36

;; Too many files are open.
ERROR_NO_HANDLE_LEFT = -35

;; There is no such call.
ERROR_NOT_A_CALL = -32

;; The call can't reach its buffer, and there is no other for it.
ERROR_NO_BUFFER = -12

;; The sectors couldn't be read.
ERROR_READ_FAULT = -11

;; The sectors couldn't be written.
ERROR_WRITE_FAULT = -10

;; <SettleName>'s answer when the name has been changed and has to be tried again.
RETRIES_NAME = -9

;; <SetStepRate>'s code to ask whether the drive's commands wait for the motor.
RATE_GET_SPIN_UP = -4

;; <SetStepRate>'s code to have the drive's commands wait for the motor.
RATE_WITH_SPIN_UP = -3

;; <SetStepRate>'s code to have the drive's commands not wait for the motor.
RATE_WITHOUT_SPIN_UP = -2

;; For `Setexc`: only tells the vector.
KEEP_VECTOR = -1

;; What GEMDOS puts in the table for a file's last cluster. A fault: only this one is taken for the end, and other marks
;; of it for clusters. Only <RemoveEntry> stops at those too, but then doesn't free the last cluster.
LAST_CLUSTER = -1

;; <SectorBuffer::DRIVE>: the buffer is empty.
NO_DRIVE = -1

;; The trap 2's D0 to ask for the VDI's address.
VDI_ADDRESS_CALL = -1

;; <CloseFile>: the file leaves its directory's list, as for `Fclose`.
CLOSE_FOR_GOOD = 0

;; <PointerSaveState>: the bit that is set when <PointerSave> holds a piece of the screen.
POINTER_IS_SAVED = 0

;; <PrintJob::PRINTER>: Atari's matrix printer.
PRINTER_MONOCHROME = 0

;; The serial controller's register 0: the state of the port when it is read, and commands when it is written.
SCC_STATUS = 0

;; <SectorBuffer::KIND>: a sector of the file allocation table.
TABLE_SECTOR = 0

;; <FindResource>: the address of a tree.
TREE_RESOURCE = 0

;; Twice the number of the country that this edition of the ROM is for, and in bit 0 whether its television has 50
;; pictures a second.
VERSION_COUNTRY = 0

;; `Rwabs`'s direction: set to write.
WRITES_BIT = 0

;; <LoadBootSector>'s answer: there is no drive to start from.
BOOT_NO_DRIVE = 1

;; <ClockRegister::MODE>: the registers are those of bank 1.
CLOCK_BANK_1 = 1

;; <conterm>: a key clicks.
CONSOLE_CLICKS = 1

;; <SerialPort::FLOW_CONTROL>: with <XON> and <XOFF>.
FLOW_XON = 1

;; <MemoryBlock::OWNER>: the record describes nothing.
FREE_RECORD = 1

;; <RecordGroup::USE>: four records of `MemoryBlock`.
GROUP_OF_BLOCKS = 1

;; In a program's list of addresses to change: nothing is to be changed here, and the next is <RELOCATION_STEP> further.
NEXT_RELOCATION_FAR = 1

;; <PointerSaveState>: the bit that is set when that is a long wide instead of a word.
POINTER_IS_WIDE = 1

;; <PrintJob::PRINTER>: Atari's color printer.
PRINTER_COLOR = 1

;; An attribute: the file can't be written.
READ_ONLY = 1

;; The VDI's way of drawing that replaces what was there.
REPLACE_MODE = 1

;; <SectorBuffer::KIND>: a sector of a root directory.
ROOT_SECTOR = 1

;; <COOKIE_SOUND>: the ST's sound chip.
SOUND_CHIP = 1

;; `Rwabs`'s direction: from here on, a change of the disk doesn't matter.
ANY_DISK = 2

;; <conterm>: Control-G rings the bell.
BELL_BIT = 2

;; <LoadBootSector>'s answer: the drive has no disk that can be read.
BOOT_NOT_READY = 2

;; <conterm>: a key that is held repeats.
CONSOLE_REPEATS = 2

;; <SectorBuffer::KIND>: a sector of a file or another directory.
FILE_SECTOR = 2

;; <SerialPort::FLOW_CONTROL>: with the lines RTS and CTS.
FLOW_RTS = 2

;; The AES's number for a file that isn't there.
GEM_NO_FILE = 2

;; The number of the key 1, the first of the row with the digits.
KEY_1 = 2

;; <PrintJob::PRINTER>: Atari's daisy wheel printer.
PRINTER_DAISY_WHEEL = 2

;; `ReturnGem`: D3 was kept.
SAVED_D3 = 2

;; <COOKIE_SOUND>: the STE's sound from the memory.
SOUND_DMA = 2

;; <VDI_ESCAPE>: ends the text screen, `v_exit_cur`.
START_GRAPHICS = 2

;; The AES's resource: the line at the top with a program's name.
TITLE_TREE = 2

;; <LoadBootSector>'s answer: the disk can't be read.
BOOT_UNREADABLE = 3

;; What a negative handle needs added to be a device of the BIOS: -1 is the console, -2 the serial port and -3 the
;; printer.
CHARACTER_DEVICES = 3

;; <DriveState::DENSITY> and <FloppyDensity>: a disk with 18 sectors per track. 0 is one with 9 or 10.
HIGH_DENSITY = 3

;; The VDI's way of drawing that inverts what was there.
INVERT_MODE = 3

;; The normal font, for <DrawLettersAt> and <EditedText::FONT>.
NORMAL_FONT = 3

;; <PrintJob::PRINTER>: an Epson, or one like it.
PRINTER_EPSON = 3

;; The serial controller's register 3: the receiver.
SCC_RECEIVER = 3

;; <VDI_ESCAPE>: starts the text screen, `v_enter_cur`.
START_TEXT = 3

;; <LoadBootSector>'s answer: the disk's first sector isn't a program.
BOOT_NOT_A_PROGRAM = 4

;; <WriteMode> for <LogicRules::CLEAR>. The other rules follow, so that text can also be drawn by any of them.
LOGIC_MODES = 4

;; The serial controller's register 4: the stop bits, the parity and the clock.
SCC_FORMAT = 4

;; The AES's number for something that GEMDOS doesn't allow.
GEM_NO_ACCESS = 5

;; `Pexec`'s mode that only makes a base page.
PEXEC_BASE_PAGE = 5

;; The serial controller's register 5: the sender, and the lines `RTS` and `DTR`.
SCC_SENDER = 5

;; The small font.
SMALL_FONT = 5

;; The VDI's function 5, whose parts <ControlArray::SUBFUNCTION> tells apart.
VDI_ESCAPE = 5

;; The first handle that isn't a standard one.
FIRST_HANDLE = 6

;; The number that `Bconmap` has for the first of the serial devices.
FIRST_SERIAL_DEVICE = 6

;; The words of each of `AtariLogo`'s lines.
LOGO_WORDS = 6

;; The first sectors of a disk whose sums <CheckDisk> compares.
SUMMED_SECTORS = 6

;; `Pexec`: makes a base page as <PEXEC_BASE_PAGE> does, for a program with the flags that are given for its name.
PEXEC_BASE_PAGE_FLAGS = 7

;; <ClockRegister::MODE>: the clock runs.
CLOCK_RUNS = 8

;; How many cookies fit into <CookieJar>, with the end.
COOKIES = 8

;; How far down the path folders are copied.
FOLDER_DEPTH = 8

;; The least distance between two columns of icons on the desktop, on a screen with more than <WIDE_LINES> lines.
GRID_GAP = 8

;; Port A's line RTS of the serial port, low when the computer can take bytes.
RTS = 8

;; The serial controller's register 8: the bytes themselves.
SCC_DATA = 8

;; An attribute: the entry is the disk's name.
VOLUME = 8

;; The serial controller's register 9: the interrupts, and the resets.
SCC_INTERRUPTS = 9

;; The first of the serial port's four interrupts.
SEND_ERROR_INTERRUPT = 9

;; The registers that a call puts on the stack: D1 to D7 and A0 to A2.
STACKED_REGISTERS = 10

;; Port A's line DTR of the serial port, low when the computer is there.
DTR = 16

;; Up to TOS 1.04, how many characters <WatchKeys> takes from a device before it goes on. Later it takes all there are.
KEYS_AT_ONCE = 16

;; <FindResource>: the place with a picture's address.
PICTURES_RESOURCE = 16

;; An attribute: the entry is a directory.
SUBDIRECTORY = 16

;; `ObjectFlag` of a button of which only one in its box is selected.
CHOICE = 17

;; The character that asks the other side to go on.
XON = 17

;; A search has found nothing more, as the AES's number.
NO_MORE_FILES_ERROR = 18

;; The character that asks the other side to wait.
XOFF = 19

;; The count for the DMA chip as a track is written, in sectors of 512 bytes: more than a track has.
TRACK_BUFFER_SECTORS = 31

;; The number of the key F1.
F1 = 59

;; The places of `DesktopData::DRAGGED`: how many icons can be dragged at a time.
DRAGGED_COUNT = 60

;; The number of the key Clr Home.
HOME = 71

;; The number of the arrow to the left.
LEFT_ARROW = 75

;; The number of the arrow to the right.
RIGHT_ARROW = 77

;; What fills a track's gaps.
GAP_BYTE = 78

;; The characters of a device in <TypedKeys>.
TYPED_LONGS = 80

;; The number of the key Insert.
INSERT = 82

;; The lines of `AtariLogo`.
LOGO_LINES = 86

;; What <ReadFolder> leaves in <GemdosAnswer> when there was no memory for even one file, or before TOS 1.04 when there
;; are more files than records.
NO_RECORDS_LEFT = 100

;; The keypad's 0, the last of its digits.
KEYPAD_0 = 112

;; The trap 2's D0 for the VDI.
VDI_CALL = 115

;; <BlitterControl>: starts the blitter, and is set while it works.
BLITTER_BUSY = 128

;; What a key's number has when the key goes up.
KEY_UP = 128

;; The first bytes of DESKTOP.INF's text, the lines `#a` to `#d`, which the Desktop leaves as they are. The Control
;; Panel keeps its settings there.
OTHERS_BYTES = 128

;; What <RunProgramNow> keeps free on the stack above the part that the program's calls of the AES use.
PROCESS_ROOM = 128

;; <GemdosCall::KIND>: the call takes a handle, which may stand for a character device.
USES_HANDLE = 128

;; <DmaMode>: the hard disk's port, and not the floppy controller.
DMA_DISK = 136

;; The trap 2's D0 for the AES.
AES_CALL = 200

;; The trap 2's D0 to let the other processes run, and nothing else.
GIVE_WAY_CALL = 201

;; Has the disk say what it is.
IDE_IDENTIFY = 236

;; The floppy controller's command to write a whole track, with everything between the sectors.
FDC_WRITE_TRACK = 240

;; `RunDiskDialog`: the dialog starts with copying.
COPY_A_DISK = 251

;; `RunDiskDialog`: the dialog starts with formatting.
FORMAT_A_DISK = 252

;; How far <NEXT_RELOCATION_FAR> goes.
RELOCATION_STEP = 254

;; <RecordGroup::USE>: one record of 64 bytes.
GROUP_OF_ONE = 255

;; `SetMouseShapeAndYield`: the shape at the other argument's address.
OWN_POINTER = 255

;; The byte after a text for <SendText>.
PRINTER_TEXT_END = 255

;; `Crawio`'s argument to read a character.
RAW_INPUT = 255

;; `SetMouseShapeAndYield`: hides the pointer.
HIDE_POINTER = 256

;; `graf_mouse`: keeps the mouse pointer's shape in the process's record.
KEEP_POINTER = 258

;; A screen with more lines than this has the <GRID_GAP> between the columns of its icons.
WIDE_LINES = 300

;; The most points that a VDI call works on, but in TOS 1.00, which has 128.
MOST_POINTS = 512

;; The AES's version that `appl_init` tells programs in TOS 2.05.
GEM_VERSION = 784

;; <GlobalArray::VERSION> of this AES.
AES_VERSION = 800

;; <WaitForTimerA>'s wait after it, about 21 milliseconds: the clock divided by 200, and 256 ticks.
WAIT_AFTER_RESET = 1792

;; `ReturnGem`: A5 was kept.
SAVED_A5 = 2048

;; 360 degrees.
ANGLE_360 = 3600

;; The status register: supervisor mode.
SUPERVISOR = 8192

;; GEMDOS's version, its low byte first: 0.32.
VERSION = 8192

;; The memory for what is under a menu: up to TOS 1.04 at least this much, from TOS 1.06 on just this much.
SMALLEST_SAVE = 13312

;; What the 68030's cache register gets when the settings in the Desktop's file want the caches: both on, cleared, and
;; filled in bursts.
CACHES_ON = 14617

;; What the 256 words of a program that a reset is to run add up to.
RESIDENT_CHECKSUM = 22136

;; The first word of a program's file.
PROGRAM_MAGIC = 24602

;; What <GetSine> answers for 1.
WHOLE = 32767

;; <FillLine>: the bit that says which way the fill goes from this piece, down when it is set.
COMES_FROM_ABOVE = 32768

;; The bit of a word's first pixel.
FIRST_PIXEL = 32768

;; <ScaleStep> for text of twice the size.
DOUBLE_SIZE = 65535

;; <TypedNumber> while no digit was typed.
NO_NUMBER = 65535

;; What a routine for critical errors answers to have the disk's work done again.
TRY_AGAIN = 65536

;; The first long of a program that a reset is to run.
RESIDENT_VALID = 303182934

;; The cookie `_FDC`: what the floppy drives can do.
COOKIE_FLOPPIES = 1598440515

;; The cookie `_FPU`: the coprocessor for floating point.
COOKIE_COPROCESSOR = 1598443605

;; The cookie `_FRB`: the address of a 64 KB buffer in memory that the DMA chip reaches, on a machine that has other
;; memory too.
COOKIE_LOW_BUFFER = 1598444098

;; `_MCH`: the machine, with the major number in the high word.
COOKIE_MACHINE = 1598899016

;; `_SND`: the sound, as bits: <SOUND_CHIP> and <SOUND_DMA>.
COOKIE_SOUND = 1599295044

;; `_VDO`: the Shifter, with the major number in the high word.
COOKIE_SHIFTER = 1599489103

;; The bit of a call's address in <BiosCalls> that makes it the address of a vector.
THROUGH_VECTOR = 2147483648

;; What `Flopfmt` must be given, as <FloppyFrame::MAGIC>.
FORMAT_MAGIC = 2271560481

.scope BootSector

;; A second serial number, which newer systems give a disk: four bytes. Only TOS 2.06 looks at it.
VOLUME_SERIAL = 39

.endscope

.scope Bpb

;; Bit 0 is set for a table with 16 bits for a cluster; from TOS 2.06 on, `BPB_ONE_TABLE` for a disk with one table.
;; A word.
;; Also: bflags (GEMDOS90)
FLAGS = 16

;; The disk's serial number, three bytes, which tells one disk from another.
SERIAL = 28

.endscope

.scope ClockRegister

;; <CLOCK_RUNS> and <CLOCK_BANK_1>.
MODE = 27

;; The resets: of the alarm, of the count below a second, and more.
RESET = 31

.endscope

.scope ConfigurationDialog

;; The arrow to the path's beginning.
LEFT = 12

.endscope

.scope ControlArray

;; The number of the escape function or of the drawing: a word.
SUBFUNCTION = 10

.endscope

.scope CopyJob

;; The color for the pixels that are set, whose bits come out one for each plane: a word.
;; Also: FG_COL (SALAD87)
FRONT_COLOR = -70

;; The color for the others: a word.
;; Also: BG_COL (SALAD87)
BACK_COLOR = -68

;; The bits that count of the place in the pattern: a word.
;; Also: P_MASK (SALAD87)
PATTERN_MASK = -26

.endscope

.scope DesktopIcon

;; Which of the icons it has: a word.
SHAPE = 2

.endscope

.scope DesktopKind

;; A drive.
DRIVE = 5

.endscope

.scope DesktopText

;; A folder can't be copied into itself.
INTO_ITSELF = 35

.endscope

.scope DesktopTree

;; The menu bar with its menus.
MENU = 0

;; What is known of a file or a folder.
FILE = 1

;; What is known of a disk.
DISK = 2

;; About the Desktop.
ABOUT = 3

;; The parameters for a program.
OPEN = 4

;; An icon on the desktop.
ICON = 5

;; How a program is started, and its documents.
PROGRAM = 6

;; The name for a new folder.
NEW_FOLDER = 7

;; The Desktop's choices.
PREFERENCES = 8

;; Formatting and copying floppy disks.
FORMAT = 9

;; The icons that the Desktop uses when there is no DESKICON.RSC, not a dialog.
ICONS = 10

;; The file that is printed.
PRINT = 11

;; The desktop, with an object for each icon.
DESKTOP = 12

;; The background of the desktop and of the windows.
COLORS = 13

;; The pattern that a window's files have to fit.
FILE_MASK = 14

;; A program and its command line.
COMMAND = 15

;; A line of text for a file, whose record the windows' lines get.
TEXT_LINE = 16

;; An item of the same name is there already.
CONFLICT = 17

;; What is copied, moved or deleted.
COPY = 18

;; An icon for some files or folders.
WINDOW_ICON = 19

;; The first page of the help.
HELP = 20

;; The second page.
MORE_HELP = 21

;; The file to look for.
SEARCH = 22

;; The keys and what programs are started with.
CONFIGURATION = 23

.endscope

.scope DesktopWindow

;; The address of room for the path of an item: a long.
ITEM_PATH = 12

;; The first column that is shown: a word.
COLUMN = 130

;; The first row that is shown: a word.
ROW = 134

.endscope

.scope DirectoryEntry

;; The time: a word.
TIME = 22

.endscope

.scope Disk

;; What does it for the files': a word.
FILE_OFFSET = 4

;; The sectors of a cluster: a word.
CLUSTER_SECTORS = 12

;; The bytes of a cluster: a word.
CLUSTER_BYTES = 14

;; The bytes of a sector: a word.
SECTOR_BYTES = 16

.endscope

.scope DrawingRequest

;; <OwnDrawing::ARGUMENT>: a long.
;; Also: pb_parm (COMPENDIUM92)
ARGUMENT = 26

.endscope

.scope DriveState

;; The track that the drive's head is on, or <TRACK_UNKNOWN>: a word.
TRACK = 2

;; The disk's density, as `FloppyDensity` has it: a word.
DENSITY = 4

;; The drive's step rate, in the floppy controller's code: a word.
STEP_RATE = 6

.endscope

.scope EditedText

;; The address of what is typed in, ending with a 0: a long. The first character `@` stands for no text.
;; Also: te_ptext (COMPENDIUM92)
TEXT = 0

;; The address of what is shown, with an underline character for each place to type in: a long.
;; Also: te_ptmplt (COMPENDIUM92)
TEMPLATE = 4

;; The address of a text that says which characters each place takes: a long.
;; Also: te_pvalid (COMPENDIUM92)
ALLOWED = 8

;; The font, 3 for the normal and 5 for the small one: a word.
;; Also: te_font (COMPENDIUM92)
FONT = 12

;; Where the text is in its box: 0 at the left, 1 at the right, 2 in the middle. A word.
;; Also: te_just (COMPENDIUM92)
ALIGN = 16

;; The colors and the pattern: a word.
;; Also: te_color (COMPENDIUM92)
COLOR = 18

;; How thick the border is, to the inside, or to the outside when it is below 0: a word.
;; Also: te_thickness (COMPENDIUM92)
BORDER = 22

;; The bytes of the text with its 0: a word.
;; Also: te_txtlen (COMPENDIUM92)
TEXT_BYTES = 24

;; The bytes of the template with its 0: a word.
;; Also: te_tmplen (COMPENDIUM92)
TEMPLATE_BYTES = 26

.endscope

.scope EventBlock

;; The next in the list for this kind of event: a long.
NEXT = 4

;; What it waits for, depending on the kind: a long.
WAITS_FOR = 16

;; The bits of `EventFlag`: a word.
FLAGS = 20

;; What the event brought, and before that, for the mouse's place, the rectangle's width and height: a long.
ANSWER = 24

.endscope

.scope EventKind

;; Bytes from a process's queue. The argument is the address of a `QueueRequest`.
READ = 1

;; Room in a process's queue, in the same way.
WRITE = 2

;; The mouse. The argument is the address of a word, 0 to wait until it is in a rectangle and 1 until it isn't, and
;; of the rectangle behind it.
PLACE = 6

.endscope

.scope FileMatch

;; Where the search is: the next entry's place in the directory for a root directory, and else 0, with the drive in
;; the low four bits. A long.
PLACE = 12

.endscope

.scope FileSelector

;; The path with the pattern, which can be typed in.
PATH = 3

;; The name, which can be typed in.
NAME = 5

;; The box that leads to the folder above.
CLOSE = 7

;; The pattern above the list.
PATTERN = 8

;; The arrow down.
DOWN = 37

;; The arrow up.
UP = 40

.endscope

.scope FloppyFrame

;; Where the sectors come from or go to: a long.
BUFFER = 4

;; <FORMAT_MAGIC>, to format: a long.
MAGIC = 22

.endscope

.scope FontHeader

;; `FontFlag`: a word.
FLAGS = 66

;; The address of what moves each character from its place, bytes: a long.
OFFSETS = 68

.endscope

.scope GemEvent

;; The mouse goes into a rectangle, or out of it.
;; Also: MU_M1 (COMPENDIUM92)
PLACE_1 = 4

;; The same for a second rectangle.
;; Also: MU_M2 (COMPENDIUM92)
PLACE_2 = 8

.endscope

.scope GemMemory

;; The first three `ProcessRecord` records. The third is the first accessory's, and those of further ones are with
;; their other memory.
PROCESSES = 4614

;; The first of the `EventBlock` records.
EVENTS = 5556

;; The queue of the calls that wait.
CALLS = 5976

;; The records for the windows' visible parts.
PIECES = 6232

;; The text that is in the text field that is typed in, 81 bytes.
FIELD_TEXT = 7192

;; What `Fsfirst` finds for the AES, a `FileMatch`, or the copy of one of the AES's own texts that <FindSystemText>
;; makes: 256 bytes.
SEARCH = 7516

;; The clipboard's directory, for `scrp_read` and `scrp_write`.
SCRAP_PATH = 8028

;; The path of a file that is looked for, 128 bytes, or up to TOS 1.02 82.
SEARCH_PATH = 8192

;; The AES's own `GlobalArray`.
ARRAYS = 8320

;; The path of the program to run, 128 bytes.
PROGRAM = 8478

;; The text of DESKTOP.INF, 4,192 bytes, or up to TOS 1.02 2,048.
DESKTOP_TEXT = 8606

;; The command line for the program, 128 bytes.
COMMAND = 12798

.endscope

.scope GemMessageKind

;; A choice from a menu: the object of the title and that of the choice.
;; Also: MN_SELECTED (COMPENDIUM92)
MENU_CHOSEN = 10

;; A part of a window has to be drawn: its rectangle.
;; Also: WM_REDRAW (COMPENDIUM92)
REDRAW = 20

;; A window's closing box was clicked.
;; Also: WM_CLOSED (COMPENDIUM92)
CLOSE = 22

;; A scroll bar's arrow or its page was clicked: `ScrollStep`.
;; Also: WM_ARROWED (COMPENDIUM92)
STEP = 24

;; The main program ends: the line's number.
;; Also: AC_CLOSE (COMPENDIUM92)
CLOSE_ACCESSORY = 41

.endscope

.scope GemdosCall

;; <USES_HANDLE> and, below it, a standard handle's number for the calls of the character devices, or how many longs
;; are among the arguments: a word.
KIND = 4

.endscope

.scope GlobalArray

;; The AES's version: a word.
;; Also: ap_version (COMPENDIUM92)
VERSION = 0

.endscope

.scope Handle

;; How often it was made or given to a standard handle, less how often it was closed: a word. `Fdup`'s copy counts
;; for itself.
USES = 8

.endscope

.scope IconDetails

;; The address of its mask: a long.
;; Also: ib_pmask (COMPENDIUM92)
MASK = 0

;; The address of its picture: a long.
;; Also: ib_pdata (COMPENDIUM92)
PICTURE = 4

;; The address of its name: a long.
;; Also: ib_ptext (COMPENDIUM92)
LABEL = 8

;; Its colors, and in the low byte a character that is drawn in it, as a drive's letter: a word.
;; Also: ib_char (COMPENDIUM92)
LETTER = 12

;; The column of the character: a word.
;; Also: ib_xchar (COMPENDIUM92)
LETTER_X = 14

;; The line of the character: a word.
;; Also: ib_ychar (COMPENDIUM92)
LETTER_Y = 16

.endscope

.scope InstalledProgram

;; The icon of the program: a word.
SHAPE = 2

;; The function key that starts it, 1 to 20, or 0: a word.
KEY = 26

.endscope

.scope LineEnd

;; At the point.
SQUARE = 0

.endscope

.scope MemoryBlock

;; The base page of the program that has it: a long. <FREE_RECORD> for a record that describes nothing.
;; Also: m_own (HITCHHIKER90)
OWNER = 12

.endscope

.scope MemoryPool

;; The free block after which the next search starts: a long.
;; Also: mp_rover (HITCHHIKER90)
NEXT_LOOK = 8

.endscope

.scope MenuItem

;; `Open`.
OPEN = 18

;; `Show Information`.
SHOW_INFO = 19

;; `Create Folder`.
NEW_FOLDER = 24

;; `Show as Icons`.
ICONS = 33

;; `Show as Text`.
TEXT = 34

;; `Sort by Name`.
BY_NAME = 36

;; `Sort by Type`.
BY_KIND = 39

;; `Install Icon`.
INSTALL_ICON = 46

;; `Set Preferences`.
PREFERENCES = 51

;; An empty object in the place of <CACHE>, which a routine draws.
BLITTER = 58

;; `Cache` on a 68030, and otherwise `Blitter`.
CACHE = 59

.endscope

.scope ObjectFlag

;; Selecting it takes the selection from the others in the same object.
;; Also: RBUTTON (COMPENDIUM92)
ONE_OF_GROUP = 16

;; Pressing the button on it ends the dialog.
;; Also: TOUCHEXIT (COMPENDIUM92)
ENDS_ON_PRESS = 64

;; It isn't drawn or found, nor what it contains.
;; Also: HIDETREE (COMPENDIUM92)
HIDDEN = 128

;; <ScreenObject::DETAILS> isn't what the object needs, but the address of it.
;; Also: INDIRECT (COMPENDIUM92)
INDIRECT_DETAILS = 256

.endscope

.scope ObjectKind

;; A box.
;; Also: G_BOX (COMPENDIUM92)
BOX = 20

;; Text with a font and a color: an `EditedText`.
;; Also: G_TEXT (COMPENDIUM92)
TEXT = 21

;; The same in a box.
;; Also: G_BOXTEXT (COMPENDIUM92)
BOXED_TEXT = 22

;; What a routine of the program draws, an `OwnDrawing`.
;; Also: G_USERDEF (COMPENDIUM92)
OWN_DRAWING = 24

.endscope

.scope ObjectState

;; For an icon: its mask isn't drawn while the background is white.
WITHOUT_MASK = 64

.endscope

.scope OwnDrawing

;; What the routine is given in <DrawingRequest::ARGUMENT>: a long.
;; Also: ub_parm (COMPENDIUM92)
ARGUMENT = 4

.endscope

.scope PictureDetails

;; The first column to draw: a word.
;; Also: bi_x (COMPENDIUM92)
X = 8

;; The first line to draw: a word.
;; Also: bi_y (COMPENDIUM92)
Y = 10

;; Its color: a word.
;; Also: bi_color (COMPENDIUM92)
COLOR = 12

.endscope

.scope PlainTextJob

;; The height after scaling: a word.
SCALED_HEIGHT = -80

;; What thick text carries over into the next word: a word.
THICK_REST = -68

;; The pattern for slanted text: a word.
SKEW_MASK = -66

;; The pattern for light text: a word.
LIGHT_MASK = -64

;; What thick text is wider by: a word.
THICKNESS = -62

;; How far the character moves to the right, or with bit 15 set to the left: a word.
SHIFT = -36

;; The bits of the last word that the character covers: a word.
LAST_MASK = -30

;; The bits of a word up to the place <PlainTextJob::THICKNESS> columns before the end, where the character ended
;; before it became thicker, unless it goes straight to the screen in a font whose characters are all equally wide:
;; a word.
THICK_MASK = -28

;; The character's columns: a word.
COLUMNS = -16

.endscope

.scope PrintJob

;; The dots of a line: a word.
COLUMNS = 6

;; The number of lines, or 0 to print a text of <PrintJob::COLUMNS> characters: a word.
LINES = 8

;; <PRINTER_MONOCHROME>, <PRINTER_COLOR>, <PRINTER_DAISY_WHEEL> or <PRINTER_EPSON>: a word.
PRINTER = 22

.endscope

.scope ProcessContext

;; 1 while the process is in a call of the AES, and from its start until its first call ends: a word.
IS_CALLING = 0

;; Its supervisor stack: a long.
STACK = 62

.endscope

.scope ProcessInput

;; The first that waits for the mouse's button: a long.
BUTTON_EVENTS = 10

;; The keys that nobody has asked for yet, 8 words.
KEYS = 14

.endscope

.scope ProcessRecord

;; The address of its base page, or for the screen manager that of its routine: a long.
START = 24

;; 0 when it can run, 1 when it waits: a word. From TOS 2.05 on it has bits, and `PROCESS_CAN_RUN`, 1, is the first.
STATE = 30

;; The bits of its event blocks that are in use: a word.
USED_EVENTS = 32

;; The bits that have come: a word.
HAPPENED_EVENTS = 36

;; The message of a held scroll arrow, a `GemMessage`, which doesn't go through the queue.
STEP = 40

;; The messages for it, 128 bytes.
QUEUE = 150

.endscope

.scope ProgramHeader

;; The size of the memory to clear after them: a long.
CLEARED_BYTES = 10

;; The program's flags: a long. With bit 0 set, only the memory of <ProgramHeader::CLEARED_BYTES> is cleared, and
;; not all that is free.
FLAGS = 22

.endscope

.scope ProgramKind

;; A program for GEM.
USES_GEM = 1

.endscope

.scope RecordGroup

;; 0 when it is free, <GROUP_OF_BLOCKS> or <GROUP_OF_ONE>: a byte.
USE = 4

.endscope

.scope ScreenObject

;; What it is, `ObjectKind`, in the low byte. The high byte is free for programs: a word.
;; Also: ob_type (COMPENDIUM92)
KIND = 6

;; How it can be used, `ObjectFlag`: a word.
;; Also: ob_flags (COMPENDIUM92)
FLAGS = 8

;; How it looks, `ObjectState`: a word.
;; Also: ob_state (COMPENDIUM92)
STATE = 10

;; Its colors and its border, or an address, depending on the kind: a long.
;; Also: ob_spec (COMPENDIUM92)
DETAILS = 12

;; Its place from the left of the object that contains it: a word.
;; Also: ob_x (COMPENDIUM92)
X = 16

;; Its place from the top of the object that contains it: a word.
;; Also: ob_y (COMPENDIUM92)
Y = 18

;; Its width: a word.
;; Also: ob_width (COMPENDIUM92)
WIDTH = 20

;; Its height: a word.
;; Also: ob_height (COMPENDIUM92)
HEIGHT = 22

.endscope

.scope SectorBuffer

;; The drive, or <NO_DRIVE> for an empty buffer: a word.
;; Also: b_bufdrv (HITCHHIKER90)
DRIVE = 4

;; <TABLE_SECTOR>, <ROOT_SECTOR> or <FILE_SECTOR>: a word.
;; Also: b_buftyp (HITCHHIKER90)
KIND = 6

.endscope

.scope SerialPort

;; The receiver's status with the last byte: a byte.
RECEIVER_STATUS = 28

;; The sender's status with the last byte: a byte.
SENDER_STATUS = 29

;; <FLOW_XON> and <FLOW_RTS>: a byte.
FLOW_CONTROL = 32

;; <XON> or <XOFF>, when one is to go before the queue's bytes: a byte.
URGENT = 33

.endscope

.scope SortOrder

;; As in the folder.
NONE = 4

.endscope

.scope TextFlag

;; A character after the last column goes to the next row.
WRAPS = 3

;; The text cursor is being inverted, so that <BlinkCursor> must leave it alone.
IS_BUSY = 6

.endscope

.scope TextJob

;; The inverted pattern for slanted text, or 0: a word.
SKEW_MASK = -18

.endscope

.scope WindowField

;; The title's text: its address.
;; Also: WF_NAME (COMPENDIUM92)
NAME = 2

;; The rectangle that the program draws in.
;; Also: WF_WORKXYWH (COMPENDIUM92)
WORK_AREA = 4

.endscope

.scope WindowObject

;; The box that closes the window.
CLOSE_BOX = 2

;; The title.
TITLE = 3

;; The information line.
INFO = 5

;; The bar at the right.
BAR_Y = 9

;; Its arrow up.
UP_ARROW = 10

;; The bar at the bottom.
BAR_X = 14

.endscope

.scope WindowRecord

;; Bit 0 is set when it exists, and bit 1 when a higher window covers some of it: a word.
FLAGS = 0

;; Its title, borders and boxes: a word.
PARTS = 6

;; Its largest rectangle.
FULL_AREA = 16

;; The part that its program draws in.
WORK_AREA = 24

;; Where it was before the last change.
AREA_BEFORE = 32

.endscope

.scope Workstation

;; The color to fill with, as the screen has it: a word.
FILL_COLOR = 30

;; The number of the pattern or hatching to fill with: a word.
FILL_INDEX = 32

;; 1 when filled shapes get an outline: a word.
OUTLINES_FILLS = 34

;; What to fill with, `FillKind`: a word.
FILL_KIND = 36

;; How a line starts, `LineEnd`: a word.
LINE_START = 42

;; How a line ends, `LineEnd`: a word.
LINE_END = 46

;; The header of the font whose size is made from another.
SCALED_FONT = 72

;; The program's own pattern to fill with: 16 words, or 16 for each plane.
OWN_PATTERN = 166

;; The first column to draw in: a word.
CLIP_LEFT = 300

.endscope

.scope WriteModes

;; The pattern's set bits are inverted.
INVERT = 2

.endscope


;; The address that the 68000 starts at.
ResetVector = $04

;; The vector of the instructions that start with %1010, which the VDI's lowest part uses.
LineAVector = $28

;; The vector of the instructions that start with %1111, which up to TOS 1.04 call the AES's routines.
LineFVector = $2C

;; Where the processor goes when a coprocessor gives a wrong answer, as one that isn't there does.
CoprocessorVector = $34

;; The vector of the first of the 68000's seven interrupts, those that no device answers.
FirstInterruptVector = $64

;; Where the processor goes at an interrupt that nothing can hold off.
Level7Vector = $7C

;; The vector of the trap 1, for GEMDOS.
GemdosVector = $84

;; The vector of the trap 2.
GemTrapVector = $88

;; The vector of the MFP's timer C, the 200 Hz clock.
TimerCVector = $0114

;; The vector of the MFP's interrupt for the keyboard's and the MIDI's chips.
KeyboardVector = $0118

;; The vector of the MFP's timer B.
TimerBVector = $0120

;; The first of the serial controller's vectors.
ControllerVector = $0180

;; The first byte that a cold start clears.
FirstCleared = $0400

;; Where <RunResidentPrograms> stops looking.
ResidentsEnd = $0400

;; The routine that takes the next character for the text screen, and so what the characters before it mean: a long. It
;; is one of <TakeAnyCharacter>, <TakeEscape>, <TakeRow>, <TakeColumn>, <TakeTextColor> and <TakeBackColor>.
;; Also: con_state (COMPENDIUM92)
ConsoleState = $04A8

;; The row of an ESC Y whose column is still to come: a word.
;; Also: save_row (COMPENDIUM92)
AskedRow = $04AC

;; The room for the queue at <_vblqueue>: eight addresses of routines.
BlankQueue = $04CE

;; The environment of the first program: `PATH=` and the start disk's root.
StartEnvironment = $0840

;; The end of the room for the registers that a BIOS call saves, which go down from here.
CallSavesEnd = $093A

;; A copy of the ROM's header, for <_sysbase>, with a jump to <Restart> before it.
HeaderCopy = $0940

;; The cookie jar, where <p_cookies> leads at the start: <COOKIES> pairs of longs, a cookie's name and its value.
CookieJar = $0980

;; Which system the program in a hard disk's first sector is to start, which it gets in D5: a word. The start always
;; clears it.
BootPreference = $0A00

;; Not zero on a machine with the STE's sound from the memory: a byte.
HasSoundDma = $0A02

;; Not zero on an ST, whose screen address has no low byte, and which so has none of the STE's hardware: a byte.
IsPlainSt = $0A03

;; The routine that <ReplaceStatusMove> makes and runs: 8 bytes.
StatusMove = $0A04

;; <RunAutoFolder>'s return address: a long.
AutoReturn = $0A0C

;; The pattern of the programs in the AUTO folder, with its path: a long.
AutoPattern = $0A10

;; Where the name starts in <AutoPattern>'s text: a long.
AutoName = $0A14

;; What `Fsfirst` finds in the AUTO folder.
AutoMatch = $0A18

;; The path of the AUTO folder's program to run: 32 bytes.
AutoPath = $0A44

;; What Alt and Help have `Prtblk` print: the screen.
ScreenJob = $0A64

;; When the next command may go to the hard disks' port, on <_hz_200>'s clock: a long.
NextCommandTime = $0A82

;; The command for a device on the DMA port: six bytes.
DiskCommand = $0A86

;; Not zero when <WriteHardDisk> has been called and not <ReadHardDisk>: a byte.
DiskWrites = $0A90

;; What the IDE disk says about itself: 512 bytes.
DiskIdentity = $0A92

;; The time as the clock chip's 13 digits: the year first, and the seconds last.
ClockDigits = $0C96

;; A second reading of the digits, to see that none has changed between.
OtherClockDigits = $0CA3

;; The date and the time that `SetWakeTime` keeps for the alarm of the clock chip, or 0: a long.
WakeTime = $0CB0

;; The room for the serial port's received bytes: 256 bytes.
ReceivedBytes = $0CB4

;; The room for the serial port's bytes to send: 256 bytes.
BytesToSend = $0DB4

;; The serial port's record.
Serial = $0EB4

;; The queue of keys. Each is a long.
KeyQueue = $0ED8

;; The room for the keys: 256 bytes.
KeyboardKeys = $0EE6

;; The queue of the MIDI port's received bytes.
Midi = $0FE6

;; The room for the MIDI port's received bytes: 128 bytes.
MidiBytes = $0FF4

;; The routine that <TakeLineByte> gives each byte of a key to, with <KeyQueue>'s address in A0: a long. It is
;; <TakeAnyKey>.
KeyRoutine = $1074

;; The routine for a byte from the MIDI port: a long.
;; Also: midivec (HITCHHIKER90)
MidiRoutine = $1078

;; The routine for a keyboard byte that was lost: a long.
;; Also: vkbderr (HITCHHIKER90)
KeyboardErrorRoutine = $107C

;; The routine for a MIDI byte that was lost: a long.
;; Also: vmiderr (HITCHHIKER90)
MidiErrorRoutine = $1080

;; The routine for the keyboard's status reports: a long.
;; Also: statvec (HITCHHIKER90)
StatusRoutine = $1084

;; The routine for the keyboard's mouse reports: a long.
;; Also: mousevec (HITCHHIKER90)
MouseRoutine = $1088

;; The routine for the keyboard's time report: a long.
;; Also: clockvec (HITCHHIKER90)
TimeRoutine = $108C

;; The routine for the keyboard's joystick reports: a long.
;; Also: joyvec (HITCHHIKER90)
JoystickRoutine = $1090

;; The routine for the MIDI port's interrupt: a long.
;; Also: midisys (HITCHHIKER90)
MidiSystem = $1094

;; The routine for the keyboard's interrupt: a long.
;; Also: ikbdsys (HITCHHIKER90)
KeyboardSystem = $1098

;; The kind of the report that the keyboard is sending, or 0: a byte.
ReportKind = $109C

;; How many bytes of it are to come: a byte.
ReportLeft = $109D

;; The character's number that is being typed with Alt and the keypad's digits, or <NO_NUMBER>: a word.
TypedNumber = $109E

;; A status report: seven bytes.
StatusReport = $10A0

;; The mouse's place: five bytes.
AbsoluteMouseReport = $10A7

;; The mouse's movement: three bytes.
MouseReport = $10AC

;; The time: six bytes.
TimeReport = $10AF

;; The joysticks' report: its first byte, and then a byte for each joystick.
JoystickReport = $10B5

;; The time that the keyboard has sent, as GEMDOS keeps it: a long, the date first.
KeyboardTime = $10B8

;; The time to set the keyboard's clock to: a long.
TimeToSet = $10BC

;; The time to send to the keyboard: six bytes, each of two digits.
TimeDigits = $10C0

;; A mouse report made of keys: three bytes. <TimeDigits> ends here.
KeyMouseReport = $10C6

;; The shift keys that are down, as `Kbshift` has them: a byte.
ShiftKeys = $10C9

;; The tables of the keys.
Keys = $10CA

;; The bytes that set the keyboard's mouse mode: 17 bytes.
MouseCommand = $10D6

;; The number of the key that is held down, or 0: a byte.
RepeatedKey = $10E7

;; The time until the held key repeats: a byte.
DelayLeft = $10E8

;; The time until its next repeat: a byte.
RateLeft = $10E9

;; The time until a held key repeats, in fiftieths of a second: a byte.
RepeatDelay = $10EA

;; The time between two repeats, in fiftieths of a second: a byte.
RepeatRate = $10EB

;; <_hz_200> when <PrinterOutput> last failed, also without asking the printer: a long.
PrinterFailed = $10EC

;; A bit in each four, which goes around: the system timer calls at every fourth tick. A word.
TickBits = $10F0

;; The next command of the sound list, or 0: a long.
SoundPlace = $10F2

;; The time until it, in fiftieths of a second: a byte.
SoundDelay = $10F6

;; The value that the list's <SOUND_SWEEP> changes: a byte.
SoundValue = $10F7

;; The printer's settings, as `Setprt` has them: a word.
PrinterSettings = $10F8

;; Not zero until the keyboard's time has come: a byte.
TimeAwaited = $10FA

;; The address of <SerialDevices>. `Bconmap` tells where this is, so that a program can give a longer table, and change
;; the count behind it: a long.
SerialDeviceTable = $10FC

;; The number of entries in <SerialDeviceTable>: a word.
SerialDeviceCount = $1100

;; The device, from <FIRST_SERIAL_DEVICE> on, that the BIOS's device 1 and `Rsconf` stand for: a word.
CurrentSerialDevice = $1102

;; That device's routine for `Rsconf`: a long.
SetPortRoutine = $1104

;; That device's queue, which `Iorec` gives in TOS 2.06: a long.
PortQueue = $1108

;; The serial devices from <FIRST_SERIAL_DEVICE> on, a `BiosDevice` record for each: 72 bytes.
SerialDevices = $110C

;; The bytes that port A of the serial controller has received: 256 bytes.
ControllerInputA = $116C

;; The bytes that port A of the serial controller is to send: 256 bytes.
ControllerOutputA = $126C

;; The serial controller's port A, as `SerialPort` describes it.
ControllerPortA = $136C

;; The bytes that port B of the serial controller has received: 256 bytes.
ControllerInputB = $1390

;; The bytes that port B of the serial controller is to send: 256 bytes.
ControllerOutputB = $1490

;; The serial controller's port B, as `SerialPort` describes it.
ControllerPortB = $1590

;; How many more times to try: a word.
RetriesLeft = $15B4

;; Whether each drive's disk was write protected when <WatchDrives> last looked: two bytes, 0 or $FF.
ProtectedNow = $15B6

;; Whether each drive's disk was write protected at any time since the disk was last looked at: two bytes. Taking a disk
;; out covers the sensor for a moment, so a set byte may mean another disk.
ProtectedSince = $15B8

;; <_frclock>, or up to TOS 1.02 <_hz_200>, at each drive's last use: two longs.
LastUses = $15BA

;; When the drives are deselected even if the motor still seems to run, on <_hz_200>'s clock: a long.
DeselectTime = $15C2

;; Not zero while a drive's motor may run: a byte.
MotorOn = $15C6

;; Not zero once <WatchDrives> has deselected the drives: a word.
DrivesOff = $15C8

;; The drive of the call: a word.
FloppyDrive = $15CA

;; The track of the call: a word.
FloppyTrack = $15CC

;; The next sector of the call: a word.
FloppySector = $15CE

;; The side of the call: a word.
FloppySide = $15D0

;; The number of sectors that are left: a word.
FloppyCount = $15D2

;; Where the next sector comes from or goes to: a long.
FloppyBuffer = $15D4

;; The sectors of the track to format: a word.
FormatSectors = $15D8

;; The distance between two sectors' numbers in the track to format, or from TOS 1.02 on a negative number when a table
;; has their order: a word.
FormatInterleave = $15DA

;; What the new sectors are filled with: a word.
FormatFill = $15DC

;; The address of the table with the sectors' order: a long.
FormatOrder = $15DE

;; The code for an error that nothing better is known of: a word.
UsualError = $15E2

;; The code of the last error: a word.
FloppyError = $15E4

;; The registers that a call of the floppy driver restores: nine longs.
FloppyRegisters = $15E6

;; The state of the two drives.
DriveStates = $160A

;; The tries left to find the track with one density or the other: a word.
SeekTries = $161A

;; The buffer that the cookie <COOKIE_LOW_BUFFER> gives, in memory that the DMA chip reaches, or 0 while nothing has
;; asked for it: a long.
LowBuffer = $161C

;; Where the call wants the sectors that <LowBuffer> gets: a long.
CopyPlace = $1620

;; The sectors to copy from <LowBuffer> to <CopyPlace> at the call's end, or 0: a word.
CopyCount = $1624

;; The routine that does the next step of the memory test, or 0 before the first: a long.
MemoryTestStep = $1626

;; The block that is tested next: a long.
MemoryTestPlace = $162A

;; The first block that isn't in use, and so is tested: a long.
MemoryTestStart = $162E

;; The end of the blocks that aren't in use: a long.
MemoryTestLimit = $1632

;; The end of the memory: a long.
MemoryTestEnd = $1636

;; The memory that each column of the bar stands for: a long.
MemoryPerColumn = $163A

;; What is left to test for the bar's next column: a long.
MemoryInColumn = $163E

;; Not zero when a test has failed since the bar's last column: a word.
MemoryIsBad = $1642

;; The buffer at <_dskbufp>: for one sector, and for the VDI's drawing.
DiskBuffer = $1644

;; 0 when a contour fill ends where the color <FillLimit> is, and 1 when it covers only what has that color: a word.
FillsOneColor = $1644

;; The columns where a polygon's edges cross the line in hand: words.
RowCrossings = $1644

;; The color that ends a contour fill, or that it covers: a word.
FillLimit = $1646

;; The contour fill's queue: the number of its first word in <FillQueue>, always 0. A word.
FillFirst = $1648

;; The number of the first word after the queue's last piece: a word.
FillEnd = $164A

;; The number of the next piece to look at: a word.
FillNext = $164C

;; The number of the piece in hand while the queue is searched: a word.
FillSlot = $164E

;; The number of the first free place in the queue, or -1: a word.
FillFree = $1650

;; The line of the piece in hand, with <COMES_FROM_ABOVE> as its bit 15: a word.
FillLine = $1652

;; The first column of the piece in hand: a word.
FillLeft = $1654

;; The last column of the piece in hand: a word.
FillRight = $1656

;; The first column of the piece found on the next line: a word.
NextLeft = $1658

;; The last column of the piece found on the next line: a word.
NextRight = $165A

;; The first column of the piece looked for: a word.
SeekLeft = $165C

;; The last column of the piece looked for: a word.
SeekRight = $165E

;; What leads from <FillLine> to the next line, 1 or -1: a word.
FillStep = $1660

;; Not 0 when the contour fill is to end: a word.
FillStops = $1662

;; Not 0 when the piece found on the next line is still to fill: a word.
NextIsNew = $1664

;; The line of the pieces at the left, as <FillLine>: a word.
LeftLine = $1666

;; <FillStep> for the pieces at the left: a word.
LeftStep = $1668

;; <NextIsNew> for the pieces at the left: a word.
LeftIsNew = $166A

;; <NextWasQueued> for the pieces at the left: a word.
LeftWasQueued = $166C

;; Where the text's place is across it, `TextAlign`: a word.
TextAlignX = $166C

;; 1 when the piece found was in the queue already, and has been filled and taken out: a word.
NextWasQueued = $166E

;; Which of the text's lines its place is on, 0 to 5: a word.
TextAlignY = $166E

;; The contour fill's queue: three words for each piece, <FillLine>, <FillLeft> and <FillRight>, or -1 as the first for
;; a free place.
FillQueue = $1670

;; The number of the column in hand: a word.
PrintColumn = $1670

;; The length of the text in pixels: a word.
TextLength = $1670

;; The first column of the queue's first piece: a word.
FillQueueLeft = $1672

;; The lines printed: a word.
LinesDone = $1672

;; The lines that the text needs, with its effects: a word.
TextLines = $1672

;; The last column of the queue's first piece: a word.
FillQueueRight = $1674

;; What each blank of justified text is wider by, across the screen: a word.
SpaceX = $1674

;; The same down the screen: a word.
SpaceY = $1676

;; The number of blanks that get a pixel more: a word.
SpaceRest = $1678

;; That pixel's step across the screen: a word.
SpaceRestX = $167A

;; That pixel's step down the screen: a word.
SpaceRestY = $167C

;; What each character of justified text is wider by, across the screen: a word.
LetterX = $167E

;; The same down the screen: a word.
LetterY = $1680

;; The number of characters that get a pixel more: a word.
LetterRest = $1682

;; That pixel's step across the screen: a word.
LetterRestX = $1684

;; That pixel's step down the screen: a word.
LetterRestY = $1686

;; What <VdiTrap> returns in D0: 0, or 1 after a call that has set it because its answer of points has sizes in it. Not
;; all such calls do. It lies in <FillQueue> and behind <RowCrossings>: after a contour fill with five pieces or more in
;; the queue, <VdiTrap> returns what is left of them, as a rule $FFFF, and after a polygon with more than 34 crossings
;; on a line, a column. A word.
AnswersSizes = $1688

;; The VDI's own room for text with effects: two buffers, the second <SecondTextRoom> bytes on.
TextRoom = $1730

;; A copy of the call's points: two words each, up to <MOST_POINTS> points, or 128 in TOS 1.00. The call works on the
;; copy.
CallPoints = $1944

;; The angle in hand, in tenths of a degree: a word.
ArcAngle = $2576

;; The angle at which the arc starts: a word.
ArcStart = $2578

;; The font in use: a long.
;; Also: CUR_FONT (SALAD87)
CurrentFont = $257A

;; The angle from the arc's start to its end: a word.
ArcSpan = $257E

;; The angle at which the arc ends: a word.
ArcEnd = $2586

;; How many of a polygon's edges cross the line in hand: a word.
Crossings = $2588

;; The polygon's last line: a word.
PolygonBottom = $258A

;; The polygon's first line: a word.
PolygonTop = $258C

;; The number of straight pieces to draw the arc with: a word.
ArcSteps = $258E

;; <Workstation::LINE_START>, kept by <KeepFillSettings>: a word.
KeptLineStart = $2592

;; <Workstation::LINE_END>, kept by <KeepFillSettings>: a word.
KeptLineEnd = $2594

;; <Workstation::FILL_COLOR>, kept by <KeepFillSettings>: a word.
KeptFillColor = $2596

;; <Workstation::OUTLINES_FILLS>, kept by <KeepFillSettings>: a word.
KeptOutlines = $2598

;; A copy of <ArcStart>: a word.
ArcFirst = $25A0

;; The column of the arc's center: a word.
CenterX = $25A2

;; The arc's radius across the screen: a word.
RadiusX = $25A4

;; The line of the arc's center: a word.
CenterY = $25A8

;; The arc's radius down the screen: a word.
RadiusY = $25AA

;; The column of the pointer's hot spot in its form: a word.
;; Also: M_POS_HX (SALAD87)
PointerHotX = $25AC

;; The line of the pointer's hot spot in its form: a word.
;; Also: M_POS_HY (SALAD87)
PointerHotY = $25AE

;; How the pointer is drawn: 1 for a form with a mask, or -1 to invert what is under it. A word.
;; Also: M_PLANES (SALAD87)
PointerMode = $25B0

;; The color of the pointer's mask: a word.
;; Also: M_CDB_BG (SALAD87)
PointerBackColor = $25B2

;; The color of the pointer's form: a word.
;; Also: M_CDB_FG (SALAD87)
PointerFrontColor = $25B4

;; The pointer's mask and form: for each of its 16 lines a word of the mask, and then a word of the form.
;; Also: MASK_FORM (SALAD87)
PointerForm = $25B6

;; What `vq_extnd` answers about the screen: 45 words.
;; Also: INQ_TAB (SALAD87)
DeviceDetails = $25F6

;; The number of colors for the background: a word.
DeviceBackgrounds = $25F8

;; The effects of text that there are, `TextEffect`: a word.
DeviceEffects = $25FA

;; The number of planes: a word.
DevicePlanes = $25FE

;; 1 when the colors go through a palette, or 0: a word.
DeviceHasPalette = $2600

;; The most points of a call: a word.
DeviceMostPoints = $2612

;; Whether drawing keeps to a rectangle: a word.
DeviceClips = $261C

;; What `v_opnwk` answers about the screen: 45 words. The first is the number of its last column.
;; Also: DEV_TAB (SALAD87)
DeviceTable = $2650

;; The number of the screen's last line, <DeviceTable>'s second word.
LastLine = $2652

;; The width of a pixel in thousandths of a millimeter: a word.
PixelWidth = $2656

;; The height of a pixel in thousandths of a millimeter: a word.
PixelHeight = $2658

;; The number of sizes of text: a word.
DeviceTextSizes = $265A

;; The number of typefaces, of this workstation once a call has started: a word.
DeviceFaces = $2664

;; The number of colors: a word.
DeviceColors = $266A

;; 1 for a screen in color, or 0: a word.
DeviceHasColor = $2696

;; The number of colors to choose from, or 0 for more than 32767: a word.
DeviceShades = $269E

;; The column of the pointer's hot spot on the screen: a word.
;; Also: GCURX (SALAD87)
PointerX = $26AA

;; The line of the pointer's hot spot on the screen: a word.
;; Also: GCURY (SALAD87)
PointerY = $26AC

;; How often the pointer has been hidden without being shown again: a word.
;; Also: M_HID_CT (SALAD87)
PointerHides = $26AE

;; The mouse's buttons that are down: bit 0 for the left one, and bit 1 for the right one. A word.
;; Also: MOUSE_BT (SALAD87)
PointerButtons = $26B0

;; The red, green and blue that a program asked for, for each of the 16 colors: 48 words.
;; Also: REQ_COL (SALAD87)
RequestedColors = $26B2

;; The sizes of text, lines and markers: 15 words, of which `v_opnwk` answers the first 12.
;; Also: SIZ_TAB (SALAD87)
DeviceSizes = $2712

;; The height of the lowest character: a word.
LowestCharacter = $2714

;; The width of the widest character: a word.
WidestCharacter = $2716

;; The height of the highest character: a word.
HighestCharacter = $2718

;; The width of the thinnest line: a word.
ThinnestLine = $271A

;; The width of the thickest line: a word.
ThickestLine = $271E

;; The width of the smallest marker: a word.
NarrowestMarker = $2722

;; The height of the smallest marker: a word.
LowestMarker = $2724

;; The height of the largest marker: a word.
HighestMarker = $2728

;; The key or button of the call for input: a word.
InputCharacter = $2730

;; How the choice device answers, `InputMode`: a word.
ChoiceMode = $2732

;; The workstation of the call: a long.
;; Also: CUR_WORK (SALAD87)
CurrentWorkstation = $2734

;; The font that a new workstation starts with: a long.
;; Also: DEF_FONT (SALAD87)
DefaultFont = $2738

;; The first fonts of the lists to look through: longs, up to one of 0.
;; Also: FONT_RING (SALAD87)
FontLists = $273C

;; <FontLists>'s second: the fonts whose headers were copied to memory.
MiddleFonts = $2740

;; <FontLists>'s third: the fonts that the workstation has loaded.
LoadedFonts = $2744

;; <FontLists>'s fourth, 0.
FontListsEnd = $2748

;; The number of typefaces in the lists, without loaded ones: a word.
;; Also: FONT_COUNT (SALAD87)
FontCount = $274C

;; The width of the lines that <RoundHalves> is for, or -1: a word.
RoundWidth = $274E

;; How the locator answers, `InputMode`: a word.
LocatorMode = $2750

;; The words in <RoundHalves>: a word.
RoundLines = $2752

;; For each line from the middle of a wide line's round end, half its width: words.
RoundHalves = $2754

;; How the keyboard answers, `InputMode`: a word.
StringMode = $27A4

;; How the valuator answers, `InputMode`: a word.
ValuatorMode = $27A6

;; The mouse's buttons: the left one in bit 0 and the right one in bit 1. Bit 5 is set when it has moved, bit 6 when the
;; left button has changed, and bit 7 when the right one has: a byte.
;; Also: CUR_MS_STAT (SALAD87)
MouseState = $27A8

;; How often the text cursor has been hidden without being shown again: a word.
;; Also: V_HID_CNT (SALAD87)
CursorHides = $27AA

;; The column where the next vertical blanking draws the pointer: a word.
;; Also: CUR_X (SALAD87)
NewPointerX = $27AC

;; The line where the next vertical blanking draws the pointer: a word.
;; Also: CUR_Y (SALAD87)
NewPointerY = $27AE

;; Not 0 when the next vertical blanking is to draw the pointer in its new place: a byte.
;; Also: CUR_FLAG (SALAD87)
PointerMoved = $27B0

;; Not 0 while the vertical blanking isn't to draw the pointer, as while its form changes: a byte.
;; Also: MOUSE_FLAG (SALAD87)
PointerIsBusy = $27B1

;; <CallGemdosFromC>'s return address: a long.
VdiReturn = $27B2

;; The text cursor's column that ESC j keeps: a word.
;; Also: V_SAV_XY (SALAD87)
SavedColumn = $27B6

;; The text cursor's row that ESC j keeps: a word.
SavedRow = $27B8

;; The number of lines that were saved from under the pointer: a word.
;; Also: SAVE_LEN (SALAD87)
PointerSaveLines = $27BA

;; The address on the screen of what was saved from under the pointer: a long.
;; Also: SAVE_ADDR (SALAD87)
PointerSavePlace = $27BC

;; What <PointerSave> holds (<POINTER_IS_SAVED>, <POINTER_IS_WIDE>): bits of a byte.
;; Also: SAVE_STAT (SALAD87)
PointerSaveState = $27C0

;; The piece of the screen that is under the pointer: room for four planes of 16 longs.
;; Also: SAVE_AREA (SALAD87)
PointerSave = $27C2

;; A program's routine for each tick of the timer, which <VdiTimer> calls: a long.
;; Also: USER_TIM (SALAD87)
UserTimer = $28C2

;; The timer's routine from before, to which <VdiTimer> goes on: a long.
;; Also: NEXT_TIM (SALAD87)
NextTimer = $28C6

;; A program's routine for a change of the mouse's buttons: a long.
;; Also: USER_BUT (SALAD87)
UserButton = $28CA

;; A program's routine that draws the pointer: a long.
;; Also: USER_CUR (SALAD87)
UserPointer = $28CE

;; A program's routine for a movement of the mouse: a long.
;; Also: USER_MOT (SALAD87)
UserMotion = $28D2

;; The lines of a character on the text screen: a word.
;; Also: V_CEL_HT (SALAD87)
CellHeight = $28D6

;; The number of the text screen's last column: a word.
;; Also: V_CEL_MX (SALAD87)
LastColumn = $28D8

;; The number of the text screen's last row: a word.
;; Also: V_CEL_MY (SALAD87)
LastRow = $28DA

;; The bytes from a row of text to the next: a word.
;; Also: V_CEL_WR (SALAD87)
RowBytes = $28DC

;; The color of the text screen's background: a word.
;; Also: V_COL_BG (SALAD87)
TextBackColor = $28DE

;; The color of the text screen's characters: a word.
;; Also: V_COL_FG (SALAD87)
TextColor = $28E0

;; The text cursor's address on the screen: a long.
;; Also: V_CUR_AD (SALAD87)
CursorPlace = $28E2

;; The bytes from the screen's start to the text screen's first row: a word.
;; Also: V_CUR_OF (SALAD87)
TextOffset = $28E6

;; The text cursor's column: a word.
;; Also: V_CUR_XY (SALAD87)
CursorColumn = $28E8

;; The text cursor's row: a word.
CursorRow = $28EA

;; The vertical blankings between two changes of the blinking text cursor: a byte.
;; Also: V_PERIOD (SALAD87)
BlinkPeriod = $28EC

;; The vertical blankings until the next change of the text cursor: a byte.
;; Also: V_CUR_CT (SALAD87)
BlinkCount = $28ED

;; The address of the pictures of the text screen's characters: a long.
;; Also: V_FNT_AD (SALAD87)
TextFontData = $28EE

;; The last character that the text screen's font has: a word.
;; Also: V_FNT_ND (SALAD87)
TextFontLast = $28F2

;; The first character that the text screen's font has: a word.
;; Also: V_FNT_ST (SALAD87)
TextFontFirst = $28F4

;; The bytes across the pictures of the text screen's font: a word.
;; Also: V_FNT_WD (SALAD87)
TextFontWidth = $28F6

;; The pixels across the screen: a word.
;; Also: V_REZ_HZ (SALAD87)
ScreenWidth = $28F8

;; The address of the table that has the place of each character in the text screen's font: a long.
;; Also: V_OFF_AD (SALAD87)
TextFontPlaces = $28FA

;; The state of the text screen (`TextFlag`): a byte.
TextFlags = $28FE

;; What `Cursconf`'s function 6 sets, and what <BlinkCount> starts from after a character is written, when it isn't 0: a
;; byte.
CursorDelay = $28FF

;; The lines of the screen: a word.
;; Also: V_REZ_VT (SALAD87)
ScreenHeight = $2900

;; The bytes from a line of the screen to the next: a word.
;; Also: BYTES_LIN (SALAD87)
LineBytes = $2902

;; The screen's planes: a word.
;; Also: PLANES (SALAD87)
ScreenPlanes = $2904

;; The bytes across the screen, for drawing: a word.
;; Also: WIDTH (SALAD87)
FormBytes = $2906

;; The call's control array: a long.
;; Also: CONTRL (SALAD87)
CallControl = $2908

;; The call's input of words: a long.
;; Also: INTIN (SALAD87)
IntegerInput = $290C

;; The call's input of points: a long.
;; Also: PTSIN (SALAD87)
PointInput = $2910

;; Where the call's answer of words goes: a long.
;; Also: INTOUT (SALAD87)
IntegerOutput = $2914

;; Where the call's answer of points goes: a long.
;; Also: PTSOUT (SALAD87)
PointOutput = $2918

;; Not 0 when the color to draw in has its bit of plane 0 set: a word.
;; Also: COLBIT0 (SALAD87)
ColorBit0 = $291C

;; The same for plane 1.
;; Also: COLBIT1 (SALAD87)
ColorBit1 = $291E

;; The same for plane 2.
;; Also: COLBIT2 (SALAD87)
ColorBit2 = $2920

;; The same for plane 3.
;; Also: COLBIT3 (SALAD87)
ColorBit3 = $2922

;; 0 for a line that another follows from its last pixel, and not 0 otherwise. Drawn with exclusive or, a line with 0
;; leaves that pixel out, which the next would invert back. A word.
;; Also: LSTLIN (SALAD87)
IsLastLine = $2924

;; The pattern to draw a line with: a word.
;; Also: LNMASK (SALAD87)
LineMask = $2926

;; How to draw, `WriteModes`: a word.
;; Also: WMODE (SALAD87)
WriteMode = $2928

;; A drawing's first column: a word.
X1 = $292A

;; A drawing's first line: a word.
Y1 = $292C

;; A drawing's last column: a word.
X2 = $292E

;; A drawing's last line: a word.
Y2 = $2930

;; The address of the pattern to fill with: a long.
;; Also: PATPTR (SALAD87)
PatternPlace = $2932

;; The bits of a line's number that count in the pattern: a word.
;; Also: PATMSK (SALAD87)
PatternMask = $2936

;; Not 0 when the pattern has words for each of the planes: a word.
;; Also: MFILL (SALAD87)
PatternPlanes = $2938

;; Not 0 when drawing keeps to the rectangle that follows: a word.
;; Also: CLIP (SALAD87)
Clips = $293A

;; The first column to draw in: a word.
;; Also: XMINCL (SALAD87)
ClipLeft = $293C

;; The first line to draw in: a word.
;; Also: YMINCL (SALAD87)
ClipTop = $293E

;; The last column to draw in: a word.
;; Also: XMAXCL (SALAD87)
ClipRight = $2940

;; The last line to draw in: a word.
;; Also: YMAXCL (SALAD87)
ClipBottom = $2942

;; The fractions that add up while text is scaled: a word. The VDI's own text starts with $7FFF, and programs are told
;; to start with $8000.
;; Also: XDDA (SALAD87)
ScaleSum = $2944

;; What each pixel of scaled text adds to <ScaleSum>: a word.
;; Also: DDAINC (SALAD87)
ScaleStep = $2946

;; Not 0 when text is made larger, 0 when it is made smaller: a word.
;; Also: SCALDIR (SALAD87)
ScalesUp = $2948

;; Not 0 when all characters of the font are equally wide: a word.
;; Also: MONO (SALAD87)
IsMonospaced = $294A

;; The column of the character in the font's picture: a word.
;; Also: SOURCEX (SALAD87)
SourceX = $294C

;; The line of the character in the font's picture: a word.
;; Also: SOURCEY (SALAD87)
SourceY = $294E

;; The column of the character on the screen: a word.
;; Also: DESTX (SALAD87)
TextX = $2950

;; The line of the character on the screen: a word.
;; Also: DESTY (SALAD87)
TextY = $2952

;; The width of the character: a word.
;; Also: DELX (SALAD87)
TextWidth = $2954

;; The height of the character: a word.
;; Also: DELY (SALAD87)
TextHeight = $2956

;; The address of the font's picture: a long.
;; Also: FBASE (SALAD87)
FontData = $2958

;; The bytes across the font's picture: a word.
;; Also: FWIDTH (SALAD87)
FontBytes = $295C

;; The effects of the text, `TextEffect`: a word.
;; Also: STYLE (SALAD87)
TextEffects = $295E

;; The pattern that light text is thinned with: a word.
;; Also: LITEMASK (SALAD87)
LightMask = $2960

;; The pattern whose bits say on which lines slanted text moves by a pixel: a word.
;; Also: SKEWMASK (SALAD87)
SkewMask = $2962

;; The pixels that thick text is wider: a word.
;; Also: WEIGHT (SALAD87)
ThickPixels = $2964

;; What slanted text needs to the right, above its base line: a word.
;; Also: ROFF (SALAD87)
SkewRight = $2966

;; What slanted text needs to the left, below its base line: a word.
;; Also: LOFF (SALAD87)
SkewLeft = $2968

;; Not 0 when text is scaled: a word.
;; Also: SCALE (SALAD87)
Scales = $296A

;; The angle that text is turned by, in tenths of a degree: 0, 900, 1800, 2700, or by a fault of <SetTextAngle> 3600. A
;; word.
;; Also: CHUP (SALAD87)
TextAngle = $296C

;; The color of the text: a word.
;; Also: TEXTFG (SALAD87)
TextFront = $296E

;; The address of two buffers in which text gets its effects: a long.
;; Also: SCRTCHP (SALAD87)
EffectBuffer = $2970

;; The bytes from <EffectBuffer>'s address to the second buffer: a word.
;; Also: SCRPT2 (SALAD87)
EffectBuffer2 = $2974

;; The color of the text's background: a word.
;; Also: TEXTBG (SALAD87)
TextBack = $2976

;; Not 0 when `Copy raster form` is to turn a form of one plane into colors: a word.
;; Also: COPYTRAN (SALAD87)
CopiesTransparent = $2978

;; The routine that a contour fill calls now and then, when it comes to its queue's end, and that ends the fill with an
;; answer that isn't 0: a long.
;; Also: SEEDABORT (SALAD87)
FillAbort = $297A

;; The ten routines that depend on the blitter, which `SetBlitterUse` chooses: the one that draws a character of the
;; text screen. Longs.
DrawCharacterRoutine = $297E

;; The routine that moves the text screen's rows up.
ScrollUpRoutine = $2982

;; The routine that moves the text screen's rows down.
ScrollDownRoutine = $2986

;; The routine that clears a rectangle of the text screen.
ClearCellsRoutine = $298A

;; The routine that copies a rectangle of pixels.
CopyFormRoutine = $298E

;; The routine that draws a text whose characters start at a byte.
DrawFastTextRoutine = $2992

;; The routine that fills a rectangle.
DrawRectangleRoutine = $2996

;; The routine that draws a vertical line.
DrawLineRoutine = $299A

;; The routine that draws a horizontal line.
DrawRowRoutine = $299E

;; The routine that draws a character of the VDI's text.
DrawTextRoutine = $29A2

;; The address of `WithBlitter`: a long.
BlitterRoutines = $29A6

;; The address of `WithoutBlitter`: a long.
PlainRoutines = $29AA

;; Bit 0 is set when the blitter is in use: a word.
UsesBlitter = $29AE

;; <CallBios>'s return address: a long.
BiosReturn = $29B2

;; <InstallTraps> keeps the status register here: a word.
SavedStatus = $29BA

;; The end of the stack for GEMDOS's calls.
GemdosStackEnd = $31D0

;; The routine that <etv_timer> had before GEMDOS's: a long.
OldTimerRoutine = $31D4

;; The routine that the trap 2 had before: a long.
OldTrap2 = $31D8

;; The last random number, before it was cut: a long.
RandomSeed = $31DC

;; 1 to print on the printer's port, and 0 on the serial port: a byte.
ToPrinterPort = $31E0

;; The byte of dots for the printer: a byte.
PrintByte = $31E2

;; The milliseconds since <CurrentTime> last changed: a word.
TickedTime = $31E4

;; The blue of the color in hand: a word.
ColorBlue = $31E6

;; 1 while no dot has been seen in the columns looked at: a byte.
BandIsEmpty = $3DE8

;; The start's stack and each program's supervisor stack go down from here.
FirstStackEnd = $3DE8

;; 1 with the BIOS's half-tones, whose last is empty: a byte. The columns at the right without dots aren't printed then.
UsesBiosMasks = $3DEA

;; The time, as GEMDOS keeps it: seconds by two in the low five bits, then six bits for the minute and five for the
;; hour. A word.
CurrentTime = $3DEC

;; The hues (<ColorHues>) of a column's dots: four words.
DotHues = $3DEE

;; What the ROM's header gives as the start of GEMDOS's own memory. Only the long at its $10, <AddedMemory>, is used: a
;; program like `FOLDR100.PRG` puts its memory there. Up to TOS 1.02 it has the lists of the freed records, a long for
;; each size.
OwnMemoryRoot = $3DF6

;; The memory that a program such as `FOLDR100.PRG` has given GEMDOS for records, or 0: a long.
AddedMemory = $3E06

;; The characters typed ahead at the three devices: 80 longs for each, the printer's first.
TypedKeys = $3E46

;; The first piece (`RecordGroup`) of GEMDOS's own memory: a long.
Groups = $4206

;; How long after a drive's last use its disk can't have been changed, in frames, or up to TOS 1.02 in <_hz_200>'s
;; ticks: a long.
ChangeDelay = $420A

;; The column that the cursor of each of the three devices is in: words.
Columns = $420E

;; The columns to print of the band: a word.
BandColumns = $4214

;; For each drive, 0, <MAYBE_CHANGED> or <SURELY_CHANGED>: two bytes.
DiskStates = $4216

;; The number of the sector of a file allocation table that was used last: a word.
TableSector = $4218

;; The words of memory of a band: a word.
BandWords = $421A

;; The low byte of the number of dots that a band has across: a byte.
GraphicsLow = $421C

;; Its high byte.
GraphicsHigh = $421E

;; Whether `GetTableSector` was last asked for that sector to change it, and so has marked its buffer: a word.
TableSectorChanges = $4220

;; The drive that the only drive stands for: a word.
DriveInUse = $4222

;; The words of memory of a line: a word.
LineWords = $4224

;; The first word of the band: a long.
BandPlace = $4226

;; The word of the dot in hand, in the plane in hand: a long.
PlanePlace = $422A

;; The number of the pass over the band, of which the final quality has two: a word.
PrintPass = $422E

;; The screen's workstation, which the others follow.
FirstWorkstation = $4230

;; The word of the dot in hand, in the first plane: a long.
DotPlace = $4364

;; The disk of that sector: a long.
TableDisk = $4368

;; The green of the color in hand: a word.
ColorGreen = $436C

;; The word of the column in hand, in the band's first line: a long.
ColumnPlace = $436E

;; What a bit of the plane in hand counts: a word.
PlaneValue = $4372

;; The number of the dot's color: a word.
DotColor = $4374

;; Not 0 when that sector must be looked for again: a word.
TableSectorIsOld = $4376

;; The bit of the dots that are printed in high resolution: a word.
InkBit = $4378

;; The number of the pass of the color printer, each with a ribbon of its own: a word.
Ribbon = $437A

;; `DivideLongs`'s remainder: a long.
Remainder = $437C

;; GEMDOS's own memory: 80 pieces, or 3000 words in TOS 1.00 and 8000 in TOS 1.02.
OwnMemory = $4380

;; The sums of each drive's first <SUMMED_SECTORS> sectors, words, by which <CheckDisk> knows the disk. By an original
;; fault, those of drive B are written over those of drive A.
SectorSums = $5960

;; How often <AskGemdos> has started the call: a word.
Tries = $5978

;; A copy of <Font8x8>'s header.
MiddleFont = $597A

;; The last answer of the BIOS's disk calls: a long.
LastError = $59D4

;; The red of the color in hand: a word.
ColorRed = $59D8

;; The memory for programs.
Memory = $59DA

;; The handles from <FIRST_HANDLE> on.
Handles = $59E6

;; The base page of the program that runs: a long.
CurrentProgram = $5CD4

;; A copy of <Font8x16>'s header.
LargeFont = $5CD8

;; What is to be printed.
Job = $5D32

;; The number of characters typed ahead at each device: bytes.
TypedCounts = $5D50

;; `Pexec`'s caller's place, for an error while the program starts.
StartReturnPoint = $5D54

;; The parameters of the two drives' disks.
DriveBpbs = $5D60

;; The four buffers of 512 bytes, of which two are for the tables and the root directories.
TableBuffer = $5DA8

;; The second.
TableBuffer2 = $5FA8

;; The first of the two for the files.
FileBuffer = $61A8

;; The second.
FileBuffer2 = $63A8

;; Counts GEMDOS's calls: a byte.
CallCount = $65A8

;; The address of the bytes of <TableSector>: a long.
TableSectorBytes = $65AA

;; For each of the 16 colors, the three bits of its hue, red the highest: words.
ColorHues = $65AE

;; The directories that are some program's current one: 40 longs. Number 0 isn't used.
Directories = $65CE

;; The planes of the picture: a word.
Planes = $666E

;; The first dot's place in its word: a word.
FirstBit = $6670

;; <AskGemdos>'s place, for an error in the call.
CallReturnPoint = $6672

;; The color in hand: a word.
Color = $667E

;; 1 to print on a color printer: a byte.
IsColorPrinter = $6680

;; For each of the 16 colors, one more than the largest of its red, green and blue, or 8 without a color printer: words.
ColorPeaks = $6682

;; 1 to print on an Epson: a byte.
IsEpson = $66A2

;; The half-tones of a column's dots: eight bytes.
DotMasks = $66A4

;; What <ResetDrive> has said of each drive as the BIOS looked for them: two words.
DriveErrors = $66AC

;; How many programs have each of <Directories>: bytes.
DirectoryUses = $66B0

;; The disks that have been used, by the drives' numbers: 16 longs.
Disks = $66D8

;; The drives that are in <Disks>, as bits: a word.
UsedDrives = $6718

;; The lines of the band: a word.
BandLines = $671A

;; 1 for a picture in high resolution: a byte.
IsHighResolution = $671C

;; The peaks (<ColorPeaks>) of a column's dots: four words.
DotPeaks = $671E

;; 1 for a picture in medium resolution: a byte.
IsMediumResolution = $6726

;; 1 when the ribbon in hand prints only the dot's share of black, the half-tone of its peak (<DotPeaks>): a byte.
LeavesDot = $6728

;; All the milliseconds that <CountTime> has had: a long.
TickedLong = $672A

;; The lines of a full band: a word.
FullBandLines = $672E

;; The drive of <LastError>: a word.
ErrorDrive = $6730

;; 1 at every second byte: a byte.
OddByte = $6732

;; The bytes that a column has across: a word.
ColumnBytes = $6734

;; What the printer's needle in hand counts in <PrintByte>: a word.
NeedleValue = $6736

;; The column's place in its word: a word.
ColumnBit = $6738

;; 1 for the draft quality: a byte.
IsDraft = $673A

;; For each of the 16 colors, the number of its half-tone, 0 to 8: how light it is, or with a color printer the least of
;; its red, green and blue, and 8 for white. Words.
ColorLevels = $673C

;; The base page that stands for the system itself.
FirstProgram = $675C

;; Where in <TypedKeys> each device's next character is: longs.
TypedStarts = $685C

;; 1 for a picture in low resolution: a byte.
IsLowResolution = $6868

;; 1 for a daisy wheel printer: a byte.
IsDaisyWheel = $686A

;; The date: the day in the low five bits, then four for the month and seven for the years since 1980. A word.
CurrentDate = $686C

;; The first of the two buffers for the tables and the root directories.
TableBuffers = $686E

;; The second.
TableBuffers2 = $6882

;; The first of the two buffers for the files.
FileBuffers = $6896

;; The second.
FileBuffers2 = $68AA

;; 1 when the last band was a full one: a byte.
WasFullBand = $68BE

;; Where in <TypedKeys> each device's next character goes: longs.
TypedEnds = $68C0

;; The return address of <AskGemdos>: a long.
GemdosReturn = $68CC

;; The start of the memory for programs.
SystemEnd = $68CC

;; The screen's resolution. Up to TOS 1.06 as the number of the VDI's device: 2 to 4 for the low to the high one. From
;; TOS 1.62 on 1 to 3 for them. At the first start it is 1. A word.
NextResolution = $68D0

;; Not 0 when GEM ends to start again in another resolution: a word.
ChangesResolution = $68D2

;; The end of the stack for the AES's start.
GemStack = $6954

;; 1 when DESKTOP.INF can be read from the disk, and 0 after a start disk that couldn't be read: a word.
ReadsDesktopFile = $6958

;; The empty command line, a 0, that <StartGem> gives `Pexec`: a word.
EmptyTail = $695A

;; `Pexec`'s mode with which <StartGem> makes the AES's base page: a word.
GemExecMode = $695C

;; The program flags that `Pexec` gets with it: a long.
GemProgramFlags = $695E

;; What the AES's `rsrc_gaddr` has found: a long.
FoundResource = $6964

;; <MenuTree> from before <TakeMouse>: a long.
MenuBefore = $6968

;; <OwnedArea> from that time.
OwnedAreaBefore = $696C

;; <MouseOwner> from that time, which nothing reads: a long.
MouseOwnerBefore = $6974

;; <KeyboardOwner> from that time: a long.
KeyboardOwnerBefore = $6978

;; The pattern to go on with in another folder, with a `\` before it, 40 bytes.
PatternWithSlash = $697C

;; The end of the path from the last `\` on, 40 bytes.
PathEndText = $69A4

;; The address of the last path that could be read: a long.
ShownPath = $69CC

;; The drive that the file selector shows, 0 for A: a word.
SelectorDrive = $69D0

;; The path of the program that is started with the system, without its name.
StartFolder = $69D2

;; The colors of the 19 objects of a border that a new window gets for when it is on top, a word for each.
TopWindowColors = $6A52

;; The colors that a new window gets for when it isn't on top.
LowWindowColors = $6A78

;; What <VdiTrap> is given: the addresses of the arrays.
VdiArrays = $6A9E

;; GEMDOS's routine for critical errors from before the AES: a long.
OldErrorRoutine = $6AB2

;; The routine for critical errors from before <HoldBackErrors>: a long.
ErrorRoutineBefore = $6AB6

;; <ProcessContext::STACK> while <ShowCriticalError> runs: a long.
StackBeforeError = $6ABA

;; The vector of the trap 2 from before the AES, which is the VDI's: a long.
OldGemTrap = $6ABE

;; <ProcessContext::STACK> while a program runs: a long.
StackBeforeProgram = $6AC2

;; What the last <DivideNumbers> has left, or $80000000 after a division by 0: a long.
DivisionRemainder = $6ACA

;; The stack pointer while <ShowCriticalError> has its own: a long.
StackBeforeAlert = $6ACE

;; Where the stack for critical errors starts, which goes down from here.
ErrorStack = $6ED2

;; A0 while <GiveWay> keeps the registers: a long.
SwitchA0 = $6ED6

;; The status register while the dispatcher changes from one process to another: a word.
SwitchStatus = $6EDA

;; The status register while <LockInterrupts> keeps the interrupts out: a word.
GemStatus = $6EDC

;; The status register while <PushStart> keeps the interrupts out: a word.
SwitchStatus2 = $6EDE

;; Where the stack of the dispatcher starts, which goes down from here to <SwitchStatus2>.
DispatcherStack = $7160

;; The return address of a routine that adds a call's number to its caller's arguments: a long.
CallReturn = $7164

;; The return address of `TrapGemdos`: a long.
GemdosReturn2 = $7168

;; The routine that draws the mouse pointer while <PlayEvents> moves it, which is the VDI's: a long.
PointerRoutine = $716C

;; The address of the AES's routine for the timer's interrupt: a long.
TickRoutine = $7170

;; The program's stack pointer during <ButtonInterrupt> and <MoveInterrupt>: a long.
MouseStack = $7174

;; The program's stack pointer during <CountTick>: a long.
TimerStack = $7178

;; The address of the routine that the timer's interrupt had before: a long.
OldTickRoutine = $717C

;; The interrupts of the timer since <TimerEvents> was last brought up to date: a long. It only counts while <TicksLeft>
;; isn't 0.
TicksPassed = $7180

;; The interrupts until the first of <TimerEvents> has happened, or 0 when none waits: a long.
TicksLeft = $7184

;; The interrupts of the timer since the start: a long.
TickCount = $7188

;; The end of the stack for <ButtonInterrupt> and <MoveInterrupt>.
MouseStackEnd = $71E8

;; The end of the stack for <CountTick>.
TimerStackEnd = $7248

;; The path of the file that `RenewDisk` opens, `A:\\X` for drive A, or in TOS 2.06 `A:\X`.
RenewedPath = $724C

;; The drive of `RenewDisk`: a word.
RenewedDrive = $7254

;; <hdv_bpb> from before `RenewDisk`: a long.
KeptParametersRoutine = $7256

;; <hdv_mediach> from before `RenewDisk`: a long.
KeptMediaRoutine = $725A

;; <hdv_rw> from before `RenewDisk`: a long.
KeptSectorsRoutine = $725E

;; Not 0 while `KeepMouseShape` has the mouse pointer's shape: where it is in the VDI's memory, a long. The AES's
;; `graf_mouse` ends `TakePointer` for its change, and sets the first byte alone meanwhile, or from TOS 2.05 on the long
;; to 1, to know that it has to take the pointer again.
KeptMouseShape = $7266

;; The shape that `KeepMouseShape` has kept: 37 words.
KeptShape = $726A

;; The return address of <AskBios> during the call: a long.
AskBiosReturn = $72B4

;; The return address of <AskXbios> during the call: a long.
AskXbiosReturn = $72B8

;; How many pixels the bar of `DesktopDialog::FORMAT` gets longer for a track: a word.
BarStep = $72BC

;; The width of the whole bar: a word.
BarWidth = $72BE

;; Where the Desktop's calls of the BIOS, the XBIOS and GEMDOS keep the return address: a long.
DesktopReturn = $72C0

;; The distance between two items side by side in a window: a word.
WindowCellWidth = $72C8

;; The distance between two items below each other: a word.
WindowCellHeight = $72CA

;; The words that the VDI's calls answer with. The array goes on up to <VdiAnsweredPoints>.
VdiAnswerWords = $72CC

;; Set to 1 when the menu bar is on the screen: a word.
MenuIsShown = $72E0

;; The points that the VDI's calls answer with.
VdiAnsweredPoints = $72E2

;; 0 with a TT's video hardware, whose cookie `_VDO` is 2.0, or 1: a word.
IsWithoutTtVideo = $72F6

;; The screen without the menu bar.
DesktopSpace = $72F8

;; Where a click belongs to <AreaOwner>. In TOS 1.00 and 1.02 `TakeMouse` keeps the <MouseOwner> from before here, and
;; nothing reads it; their area is `MouseArea`.
OwnedArea = $7300

;; The object of the first of these lines in the menu's tree: a word.
FirstAccessoryLine = $733A

;; Their base pages: longs.
AccessoryPages = $733C

;; That word for the windows with 2, 4 and 16 colors: three words.
WindowBackgrounds = $7354

;; The mouse pointer's place from the left, as the AES knows it: a word.
GemMouseX = $7366

;; Its place from the top: a word.
GemMouseY = $7368

;; 1 when the 68030's caches are on: a word.
UsesCaches = $736A

;; The height of a character with the space around it: a word.
LetterHeight = $736C

;; How many accessories have a `ProcessRecord` in memory of their own: a word.
AccessoryCount = $736E

;; The object that is the first menu's box, behind which its lines are: a word.
MenusObject = $7370

;; How many lines of the menu belong to accessories: a word.
AccessoryNameCount = $7372

;; The interrupts that are left to click again: a word.
ClickTicks = $7374

;; The address of the mouse pointer's shape while something takes time, a bee: a long.
BusyShape = $7376

;; Their memory, which starts with the `ProcessRecord`: longs.
AccessoryRecords = $737A

;; The texts of these lines: longs.
AccessoryNames = $7392

;; A copy of the icon that is drawn.
IconToDraw = $73AA

;; A copy of the `PictureDetails` of the picture that is drawn, or of one of the alerts' icons that is made ready at the
;; start.
GadgetPicture = $73CC

;; The clicks so far: a word.
ClickCount = $73DA

;; The address of the file selector's list: 16 bytes for each name, first a 7 for a folder and a space for a file, and
;; then the name as <SplitFileName> makes it: a long. Up to TOS 1.02 each takes only its own length, and
;; `SelectorPlaces` says where it is; the name is as `Fsfirst` gives it.
SelectorNames = $73DC

;; The VDI's handle for the AES's workstation: a word.
VdiHandle = $73E0

;; The address of the mouse pointer's normal shape, an arrow: a long.
ArrowShape = $73E2

;; The address of the name that was chosen, the text of <FileSelector::NAME>: a long.
SelectorName = $73E6

;; An alert's text with its values.
AlertTextWithValues = $73EA

;; 1 when programs are started in their own folder, or 0 for the top window's: a word.
UsesOwnFolder = $748A

;; The address of the resource's text that is the file selector's usual title: a long.
SelectorTitle = $748C

;; The interrupts that a click has to be followed by another in: a word.
ClickTime = $7490

;; 1 when the user is asked before files are deleted: a word.
AsksToDelete = $7492

;; The screen's height in pixels: a word.
GemScreenHeight = $7494

;; The title of the window in <BorderObjects>.
TitleText = $7496

;; The address of <GemMemory::PROGRAM>: a long.
ProgramPath = $74B6

;; The address of the path that can be typed in, the text of <FileSelector::PATH>: a long.
SelectorPath = $74BA

;; The Desktop's number for the AES: a word.
DesktopNumber = $74BE

;; Its information line.
InfoText = $74C0

;; The buttons whose clicks are counted: a word.
ClickedButtons = $74DC

;; The number for that from `evnt_dclick`, 0 to 4: a word.
ClickSpeed = $74DE

;; Not 0 while `appl_trecord` records events: a word.
IsRecording = $74E0

;; Set to 0 when the settings are saved: a word.
SettingsChanged = $74E2

;; The address of what <PrepareOutlines> has made: the number of objects and their points: a long.
OutlinePoints = $74E4

;; The address of <GemMemory::SEARCH_PATH>: a long.
SearchedPath = $74E8

;; The `OwnDrawing` of <MenuItem::BLITTER>, the empty object in the place of the menu's last item.
RedrawButton = $74EC

;; The objects of the icons, one for each shape, from DESKICON.RSC or from <DesktopTree::ICONS>: a long.
IconTreeObjects = $74F4

;; The VDI's routine for the mouse's buttons from before the AES's: a long.
OldButtonRoutine = $74F8

;; Its height, or 0 to draw everywhere: a word.
ClipHeight = $74FC

;; What <KeepDriveBits> gets second, always 0: a word.
NoDrives = $74FE

;; The address of <GemMemory::COMMAND>: a long.
ProgramCommand = $7500

;; The address of the tree <TITLE_TREE>, the line at the top with a program's name: a long.
TitleTree = $7504

;; How many accessories run, those from a cartridge included: a word.
AccessoriesLoaded = $7508

;; 1 when the blitter is on: a word.
BlitterIsOn = $750A

;; 1 when a file with an icon or an installed program has got another path or is gone, so that <CollectPaths> has to
;; run: a word.
IconPathsChanged = $750C

;; The width of a character with the space around it: a word.
LetterWidth = $750E

;; The address of what `Fsfirst` finds for the file selector: a long.
SelectorMatch = $7510

;; A byte for each of 32 drives: not 0 when its windows have to be read again, or for <InstallDevices> when it has an
;; icon.
ChangedDrives = $7514

;; The address of <ScreenLock>: a long.
ScreenLockAddress = $7534

;; <WriteMode>'s number for the VDI, or -1: a word.
WriteModeNow = $7538

;; How many wait for more than one click. While there are none, a click isn't held back to see if another follows: a
;; word.
ClickWaiters = $753A

;; The shape that the mouse pointer has: 37 words.
MouseShapeNow = $753C

;; The drives that have an icon on the desktop, from bit 15 for A down: a word. From TOS 2.05 on nothing sets it.
IconDrives = $7586

;; Not 0 when Alternate was held, so that the user can change each name: a word.
AsksForNames = $7588

;; The address of <VdiWords>: a long.
VdiWordsAddress = $758A

;; The same for the small font: a word.
SmallLetterHeight = $758E

;; The tree of the desktop: a root and an object for each icon: a long.
DesktopTreeAddress = $7590

;; The tree of the Desktop's menu bar: a long.
DesktopMenu = $7594

;; How often the mouse pointer was hidden without being shown again: a word.
MouseHides = $7598

;; A box in the middle of the screen, where growing boxes start that have no other place.
CenterArea = $759A

;; Not 0 when the program to run is in the cartridge: a word.
FromCartridge = $75A2

;; The header of a resource file, to learn its size.
HeaderRoom = $75A4

;; The number of colors on the screen: a word.
ScreenColorCount = $75C8

;; How many levels of folders there is room for in the windows' paths: a word.
FolderLevels = $75CA

;; Not 0 while the screen is that for graphics, <SetScreenKind>: a word.
ShowsGraphics = $75CC

;; The color that the VDI draws lines in, or -1: a word.
LineColorNow = $75CE

;; 1 when the user has ended the operation: a word.
IsAborted = $75D0

;; How many folders <HandleFolder> or <CountFolder> has gone into: a word.
FoldersDeep = $75D2

;; The VDI's routine for the mouse's movements from before the AES's: a long.
OldMouseRoutine = $75D4

;; The screen's planes: a word.
ScreenPlaneCount = $75D8

;; The time between two of the timer's interrupts, in milliseconds: a word.
TickLength = $75DA

;; The command that the user types, or the path of a file with settings.
CommandText = $75DC

;; Room for a rectangle whose last two words are <IconCellWidth> and <IconCellHeight>.
IconCellSize = $765C

;; The distance between two icons side by side on the desktop: a word.
IconCellWidth = $7660

;; The distance between two icons below each other: a word.
IconCellHeight = $7662

;; What the last GEMDOS call has returned, the low word: a word.
GemdosAnswer = $7664

;; The size of this memory: a long.
MenuSaveBytes = $7666

;; Set to -1 and not used: a word.
FillColorNow = $766A

;; How many characters fit in a line of the screen: a word.
TextColumns = $766C

;; Room for a path: 128 bytes.
PathRoom = $766E

;; 1 when the dialog about copying is on the screen: a word.
ShowsProgress = $76EE

;; Not 0 to draw no windows and send no messages about them: a word.
StopsWindows = $76F0

;; The address of the environment that GEM was started with: a long.
GemEnvironment = $76F2

;; The numbers of their processes: words.
AccessoryOwners = $76F6

;; The top one of the windows, with the others behind it: a long.
FirstDesktopWindow = $7702

;; The address of room for the path of an item of the desktop: a long.
DesktopPath = $7706

;; The resolution for the settings: a word.
ResolutionSetting = $770A

;; The tree that the program wants to have behind the windows, or 0: a long.
OwnDesktop = $770C

;; 1 when the window that is to come to the top wasn't covered by others: a word.
WasUncovered = $7710

;; Where the menu's titles are.
MenuTitlesArea = $7712

;; The Desktop's `GlobalArray`.
DesktopGlobals = $771A

;; The path of the settings file.
SettingsPath = $7738

;; Its width, or 0 to draw everywhere: a word.
ClipWidth = $77B8

;; Where <FindFirstCartridge> and <FindNextCartridge> put what they find: a long.
CartridgeMatch = $77BA

;; The place of a window as a `VisiblePiece`, for which <FindPieces> has <CutPieces> cut the lower windows. Its first
;; long is only cleared.
CoveringPiece = $77BE

;; The place in <CoveringPiece>: the window's rectangle with its shadow.
CoveringArea = $77C2

;; The address of <BorderObjects>: a long.
BorderTree = $77CA

;; The path of the program that is started with the system, or an empty text.
AutoStartProgram = $77CE

;; The address of the pattern above the list, the text of <FileSelector::PATTERN>: a long.
SelectorPattern = $784E

;; What the screen manager waits for with the mouse, as <EventKind::PLACE> has it: 0 for entering, a word, and then
;; <MenuArea>.
LeavesMenu = $7852

;; Where the mouse opens the menus.
MenuArea = $7854

;; Where the next event is recorded: a long.
RecordAddress = $785C

;; 1 to give copies the time and date of the files, or 0 for the present ones: a word.
KeepsDates = $7860

;; The rectangle that drawing keeps to, its first column: a word.
ClipX = $7862

;; Not 0 when the program to run uses GEM: a word.
WantsGraphics = $7864

;; The first one that isn't used: a long.
FreePrograms = $7866

;; The key of each menu item in <MenuKeyItems>, or 0: 30 bytes.
MenuKeys = $786A

;; Its first line: a word.
ClipY = $7888

;; The height of a menu bar and of a window's boxes, <LetterHeight> and 3: a word.
BoxHeight = $788A

;; The file selector's tree, `FileSelector`: a long.
SelectorTree = $788C

;; The shape that the mouse pointer had before that one: 37 words.
MouseShapeBefore = $7890

;; How many more events there is room for: a word.
RecordRoom = $78DA

;; The menu bar.
MenuBarArea = $78DC

;; The color that the VDI writes in, or -1: a word.
TextColorNow = $78E4

;; The base page of the accessory that uses the third of <GemMemory::PROCESSES>: a long.
FirstAccessory = $78E6

;; The windows as a tree, the lowest one first. Its root is the desktop, which is window 0.
WindowObjects = $78EA

;; The number of the process that has shown the menu. <ShowMenuBar> writes a long, whose low word has the number, but
;; <HandleMenuBar> reads the high word, which is 0.
MenuProcess = $79AA

;; <GemClicks> before that change: a word.
ClicksBefore = $79AE

;; Their memory: a long.
ProgramMemory = $79B0

;; The same for the small font: a word.
SmallLetterWidth = $79B4

;; The address of the memory with DESKICON.RSC, or 0: a long.
OwnIconResource = $79B6

;; The `GlobalArray` of the program whose resource is worked on: a long.
ResourceOwner = $79BA

;; How far <EventBlock::NEXT> is from the record's start, as a link to the block before counts it: a long.
LinkDistance = $79BE

;; Not 0 while <PlayEvents> moves the mouse: a word.
PlaysEvents = $79C2

;; The command line for a program, with its length in front.
CommandTail = $79C4

;; The font that the VDI writes in, 3 or 5, or -1: a word.
FontNow = $7A44

;; The process that gets the clicks in <OwnedArea>: a long.
AreaOwner = $7A46

;; A number of the settings that is only kept: a word.
KeptSetting = $7A4A

;; The screen's width in pixels: a word.
GemScreenWidth = $7A4C

;; Not 0 when the shell has a program to run, and 0 for the Desktop: a word.
RunsProgram = $7A4E

;; The address of the copy of the ROM's resources, or 0 without memory for it: a long.
ResourceMemory = $7A50

;; The address of <GemMemory::ARRAYS>, the `GlobalArray` of the AES: a long.
GemGlobals = $7A54

;; The screen without the menu bar.
DesktopArea = $7A58

;; The pattern of the VDI's fills, or -1: a word.
FillPatternNow = $7A60

;; The whole screen.
ScreenArea = $7A62

;; Not 0 until the file selector has read a folder for the first time, which leaves the name as the program has given
;; it: a word.
KeepsName = $7A6A

;; The message that the screen manager sends.
ManagerMessage = $7A6C

;; How many times <TakeMouse> was called without giving it back: a word.
DialogDepth = $7A7C

;; The settings that <RenamePaths> writes, which then take the place of <SettingsCopy>: a long.
NewSettings = $7A7E

;; A byte for each resolution, from the ST's low one on: 1 when the user can choose it.
ResolutionsAllowed = $7A82

;; The cartridge's program to look at next, or 0: a long.
CartridgeProgram = $7A88

;; The number of names in <SelectorNames>: a word.
NameCount = $7A8C

;; The object of that tree that drawing starts with: a word.
OwnDesktopObject = $7A8E

;; How many names there is memory for in <SelectorNames>: a long.
MostNames = $7A90

;; The number of objects for icons on the desktop: a word.
DesktopObjectCount = $7A94

;; The item that <GetNextSelected> looks at next: a word.
NextSelected = $7A96

;; The mouse's buttons as they were at the last interrupt: a word.
ButtonsNow = $7A98

;; 1 when the user is asked before files are copied: a word.
AsksToCopy = $7A9A

;; The number of files: a long.
FilesLeft = $7A9C

;; How far a small character's baseline is under its top: a word.
SmallBaseline = $7AA0

;; How far a character's baseline is under its top: a word.
LetterBaseline = $7AA2

;; The message of <SendRedraw>.
RedrawMessage = $7AA4

;; The `ProcessRecord` that gets the keys: a long.
KeyboardOwner = $7AB4

;; Not 0 from the start of <ShowCriticalError> until <SwitchProcess> has chosen its process once, or until its end: a
;; word.
ErrorAlertShows = $7AB8

;; The width of a window's boxes, so that they look square: a word.
BoxWidth = $7ABA

;; The tree of the menu, or 0 when there is none: a long.
MenuTree = $7ABC

;; The `ProcessRecord` that gets the mouse's buttons: a long.
MouseOwner = $7AC0

;; What the line `#Z` of the settings says: `01 ` for GEM or `00 `, and the path of the program that starts with the
;; system.
AutoProgram = $7AC4

;; The address of <WindowObjects>: a long.
WindowTree = $7B44

;; Where the AES's resource ends, from the start of `RomResources`: a word.
AesResourceSize = $7B48

;; What `wind_update` takes: the right to draw on the screen.
ScreenLock = $7B4A

;; The memory for the paths of the programs and icons, 4,096 bytes: a long.
KeptPaths = $7B54

;; 1 when a program gets the whole path of its document, or 0 for the name only: a word.
PassesFullPath = $7B58

;; A rectangle of nothing.
NoArea = $7B5A

;; Not 0 while the mouse pointer is shown: a word.
MouseIsShown = $7B62

;; 1 when there are as many columns as fit into a window, or 0 for as many as fit on the screen: a word.
FitsToWindow = $7B64

;; How many lines of text fit on the screen: a word.
TextRows = $7B66

;; The length of the text of the ROM's DESKTOP.INF: a word.
SettingsSize = $7B68

;; The number of shapes there: a word.
IconShapeCount = $7B6A

;; The name of the item in hand.
ItemNameNow = $7B6E

;; <MouseHides> from before `TakePointer`: a word.
MouseHidesBefore = $7B7C

;; The low word of the color for the inside of windows, as in <ScreenObject::DETAILS> of a box: a word.
WindowBackground = $7B7E

;; The VDI's routine for the mouse's movements from before <PlayEvents>: a long.
OldMoveRoutine = $7B80

;; Not 0 when Control was held at the AES's start, so that neither the accessories nor the settings file nor
;; DESKICON.RSC are read: a word.
SkipsAccessories = $7B84

;; 1 from the start until DESKTOP.INF has been read for the first time, for what is only read then: a word.
FirstStart = $7B86

;; The number of the name in the list's first line: a word.
FirstName = $7B88

;; How many lines of text the screen has for a file, one less than the screen: a word.
ViewerRows = $7B8A

;; The number of the window on top, or -1: a word.
TopWindow = $7B8C

;; 1 when a copy may take the place of a file with the same name without a question: a word.
OverwritesUnasked = $7B8E

;; The first `InstalledProgram` of the list: a long.
ProgramList = $7B90

;; The size of the Desktop's resource: a word.
DesktopResourceSize = $7B94

;; The address of the Desktop's resource: a long.
DesktopResource = $7B96

;; 1 when there is such an object: a word.
HasSelectedObject = $7B9A

;; The width of a small character without the space: a word.
SmallInkWidth = $7B9C

;; The width of a character without the space: a word.
LetterInkWidth = $7B9E

;; <GemMouseX> at the last change of the buttons: a word.
MouseXBefore = $7BA0

;; <GemButtons> before that change: a word.
ButtonsBefore = $7BA2

;; Where the stack for the VDI's calls starts. It goes down from here for 1024 bytes: a long.
CallStack = $7BA4

;; The text of the settings: 4,192 bytes.
SettingLines = $7BA8

;; Where the stack is while the memory's size is being found.
TemporaryStack = $8000

;; <GemMouseY> at that time: a word.
MouseYBefore = $8C08

;; How many folders it has found: a word.
FoldersSelected = $8C0A

;; The number of folders to copy or delete, or that have been counted: a long.
FoldersLeft = $8C0C

;; A copy of the text object that is drawn or typed in.
FieldDetails = $8C10

;; 1 when something is selected: a word.
HasSelection = $8C40

;; The number of bytes: a long.
BytesLeft = $8C42

;; Room for a rectangle whose last two words are <IconWidth> and <IconHeight>, and the others 0.
IconSize = $8C46

;; The width of an icon with its text: a word.
IconWidth = $8C4A

;; The height of an icon with its text: a word.
IconHeight = $8C4C

;; The buttons of the event that was taken last, for the process's answer: a word.
AnsweredButtons = $8C4E

;; The low word of the cookie `_CPU`, $1E for a 68030: a word.
ProcessorNumber = $8C50

;; 1 when the AES's resource was prepared: a word. In TOS 1.00 and 1.02 it is 1 while the resource still has to be
;; prepared, then 0, and 2 when it also fits the screen.
IsAesResourceReady = $8C52

;; That word for the desktop with 2, 4 and 16 colors: three words.
DesktopBackgrounds = $8C54

;; <GemMouseX> at the start of <PlayEvents>, which nothing reads: a word.
PlayStartX = $8C5A

;; <GemMouseY> at that time, which nothing reads either: a word.
PlayStartY = $8C5C

;; How many calls wait in <GemMemory::CALLS>: a word.
PendingCount = $8C5E

;; Its window, or 0: a long.
WindowOfSelection = $8C60

;; Its tree: a long.
CopyDialogTree = $8C64

;; The first of the 57 words that the VDI tells about the opened workstation, the number of the screen's last column: a
;; word.
GemLastColumn = $8C68

;; The number of the screen's last line: a word.
GemLastLine = $8C6A

;; 0 when the device can scale pictures exactly, and otherwise 1: a word.
GemScaling = $8C6C

;; The number of the colors that can be shown at a time: a word.
ColorCount = $8C82

;; The height of the smallest characters, for the small font: a word.
SmallFontHeight = $8CC4

;; The height of the largest characters, and then of the normal font: a word.
NormalFontHeight = $8CC8

;; The item that it has found last: a word.
LastSelected = $8CDC

;; The Desktop's windows, a `DesktopWindow` for each.
WindowList = $8CDE

;; The VDI calls' input words.
VdiWords = $914E

;; The window in which something is selected, or 0: a long.
SelectedWindow = $924E

;; The `ProcessInput` of the process that runs: a long.
CurrentInput = $9252

;; 1 from <AwaitEvents> until <SwitchProcess> has put the process into <WaitingList>: a word.
GoesToWait = $9256

;; The tree of the window in hand, made for each anew (`WindowObject`).
BorderObjects = $9258

;; 1 when the last GEMDOS call returned something below 0, and otherwise 0: a word.
GemdosFailed = $9420

;; The VDI calls' points, two words for each.
VdiPoints = $9422

;; The process that ran when <SwitchProcess> was called during a critical error's alert: a long.
AlertProcess = $944A

;; Where the next call to run is: a word.
PendingOut = $944E

;; The first `EventBlock` that waits for a time: a long.
TimerEvents = $9450

;; The first `ProcessRecord` of those that have become ready, and that the dispatcher still has to put behind
;; <CurrentProcess>: a long.
ReadyList = $9454

;; The address of `GemMemory`, the AES's own memory.
GemData = $9458

;; The first `EventBlock` that isn't used: a long.
FreeEvents = $CAF6

;; Where the next call goes: a word.
PendingIn = $CAFA

;; The first `ProcessRecord` of those that wait: a long.
WaitingList = $CAFC

;; The `ProcessRecord` that runs: a long.
CurrentProcess = $CB00

;; The accessories that have got a <GemMessageKind::CLOSE_ACCESSORY> and then given way without waiting for an event, a
;; list like <WaitingList>: a long. <EndPauses> lets them go on when the program ends.
PausedList = $CB04

;; The first `VisiblePiece` that isn't used: a long.
FreePieces = $CB08

;; Where nothing is kept: its address and that of <EventBlock::NEXT> after it only give their distance.
LinkPlaces = $CB0C

;; The first `EventBlock` of those that have happened and whose answer wasn't fetched yet: a long.
FinishedEvents = $CB28

;; A `DesktopIcon` for each object of the desktop, the root's too: a long.
DesktopIcons = $CB2C

;; Not 0 when the program that is started with the system uses GEM: a word.
AutoStartsGem = $CB30

;; The address of a copy of <SettingLines> as it was read or saved: a long.
SettingsCopy = $CB32

;; The address of the memory for the windows' paths, or 0: a long.
DesktopWindowMemory = $CB36

;; Where that memory ends: a long.
KeptPathsEnd = $CB3A

;; Not 0 while the screen is prepared for GEM: a word.
InGraphics = $CB3E

;; How often they were clicked for that: a word.
GemClicks = $CB40

;; The kind of the VDI's fills, `FillKind`, or -1: a word.
FillKindNow = $CB42

;; Where the next path goes: a long.
NextKeptPath = $CB44

;; The number of the resource's text about a call that the AES doesn't have, 26: a word.
BadCallAlert = $CB48

;; What the Desktop's searches in folders find.
DesktopSearch = $CB4A

;; The part of <DesktopSearch> from the attributes on, as a window keeps it.
FoundItem = $CB5E

;; The `ProcessRecord` of the screen manager, which handles the menus and the windows' borders: a long.
ScreenManager = $CB7A

;; 1 when a file has been moved by giving it another path: a word.
WasRenamed = $CB7E

;; What <HandleFiles> does, one of `FileOperation`: a word.
OperationNow = $CB80

;; What is copied.
SourceForm = $CB82

;; The number of the selected object that <FindSelectedPlace> has found: a word.
SelectedObject = $CBBE

;; Why <RunDesktop> is to return, one of `EndReason`: a word.
EndReasonNow = $CBC0

;; Where it is copied to.
TargetForm = $CBC2

;; Where the file selector is on the screen, with its frame.
SelectorArea = $CBD6

;; The address of that resource: a long.
ResourceNow = $CBDE

;; The memory for what is under a menu or an alert.
MenuSave = $CBE2

;; 1 when the Desktop's resource was prepared: a word. In TOS 1.00 and 1.02 it is 1 while the resource still has to be
;; prepared, and then 0.
IsDesktopResourceReady = $CBF6

;; The size of its memory: a word.
SourceRoom = $CBF8

;; The number of the resource's text about a printer that doesn't answer, 18: a word.
PrintAlert = $CBFA

;; Its length as copying counts it: at first 5 more than it is, and 12 less after each name that is done. By an original
;; fault, <GrowPath> doesn't add those 12 before: a word.
SourceLength = $CBFC

;; How many records of <GemMemory::PROCESSES> are in use, up to 3: a word.
ProcessCount = $CBFE

;; Not 0 to keep other processes from running: a byte.
KeepsProcess = $CC00

;; The size of its memory: a word.
TargetRoom = $CC02

;; 1 while the calls of <GemMemory::CALLS> are run. Nothing reads it: a byte.
RunsPendingCalls = $CC04

;; Its length, counted like <SourceLength>, but at first 17 more than it is: a word.
TargetLength = $CC06

;; The number of all of them: a word.
ProgramCount = $CC08

;; The keys Shift, Control and Alternate that are held, as the VDI's function 128 tells them: a word.
ShiftKeysNow = $CC0A

;; 1 when the windows show lines of text, or 0 for icons: a word.
ShowsText = $CC0C

;; The address of the path of what is copied, moved or deleted: a long.
SourcePath = $CC0E

;; The address of the AES's resource: a long.
AesResource = $CC12

;; 1 when that object is in a window: a word.
ObjectIsInWindow = $CC16

;; The address of the path of its copy: a long.
TargetPath = $CC18

;; The VDI calls' control array.
VdiControl = $CC1C

;; The nine points of the line around an icon and its text, a column and a line each.
IconOutline = $CC34

;; The point at the right of the text, whose words are an icon's width and the top of its text.
IconOutlineEnd = $CC40

;; The line of the text's bottom, an icon's height: a word.
IconOutlineBottom = $CC46

;; The address of the text of the ROM's DESKTOP.INF: a long.
RomSettings = $CC58

;; The five points of the line around a line of text, a column and a line each.
TextOutline = $CC5C

;; Its right column, the line's width: a word.
TextOutlineRight = $CC60

;; Its bottom line, the line's height: a word.
TextOutlineBottom = $CC66

;; How often the buttons have changed since a process was last told about the mouse: a word.
ButtonChanges = $CC80

;; The address of the file selector's memory for paths, and then the place 128 bytes behind it, which nothing uses: a
;; long.
SelectorMemory = $CC82

;; The windows from the top on, while the settings are written: 8 longs.
WindowsInOrder = $CC86

;; 1 when it is in a window: a word.
SelectionIsInWindow = $CCA6

;; In what order they show the items, one of `SortOrder`: a word.
SortsBy = $CCA8

;; The window that <GetNextWindow> goes on from: a long.
WindowIterator = $CCAA

;; <MouseIsShown> from before `TakePointer`: a word.
WasMouseShown = $CCAE

;; The mouse's buttons, as the AES knows them, the left one in bit 0: a word.
GemButtons = $CCB0

;; The end of GEM's memory, where the free memory starts while GEM is there.
GemMemoryEnd = $CCB2

;; Where the screen is while the memory's size isn't known.
TemporaryScreen = $10000

;; The start of the ROM, whose first eight bytes the 68000 also sees at address 0 as it is reset: the long at 4 is where
;; it starts, <Restart>. The first is no useful stack pointer, so <SetUpSystem> sets one. The rest is the header that
;; <_sysbase> leads programs to.
RomStart = $E00000

;; The header after its first instruction: the version, and where things are.
Header = $E00002

;; Starts the machine, after power-on, after a reset, after a change of the monitor and after an exception that nothing
;; handles. A cartridge can take over at once. Each routine gets its return address in A6, or <TestBank> in A4, as there
;; is no stack yet.
Restart = $E00030

;; Goes first to the program that has left its address in <resvector>, at an even address below 16 MB. It can come back
;; to the address in A6.
TryResetVector = $E0005C

;; Sets the sound chip's ports, the picture's timing and the colors. Memory that a start has already sized keeps its
;; size and is not tested.
;; Out: d5 = the end of the memory, when it is known, d6 = the memory controller's configuration, when it is known
SetUpHardware = $E0007E

;; Finds the size of the two banks of memory, as <SizeMemory> does in the other versions. An ST's memory controller, set
;; for two banks of 2 MB, repeats a smaller bank's pattern in it, and an STE's repeats a bank after its own size. TOS
;; 2.05 only knows the STE's.
;; Out: d5 = the end of the memory, d6 = the memory controller's configuration
SizeMemory = $E000E2

;; Finds the end of the memory, in steps of 128 KB: a pattern is written below each end and read back, until it differs
;; or a bus error comes.
;; In: d0 = the pattern's first word, d6 = the memory controller's configuration
;; Out: d5 = the end of the memory
FindMemoryEnd = $E00178

;; Sets the system's variables and the exceptions' vectors, makes the cookies, and starts the ports, the screen and the
;; VDI's lowest part. <StartPrograms> follows.
SetUpSystem = $E00202

;; Empties the caches of a 68030's data and instructions. Nothing calls it.
;; Out: d0 = the caches' control register
;; Keeps: d1-d7, a0-a6
EmptyCaches = $E00620

;; The exception for a privileged instruction in user mode. `move sr,ea` is one from the 68010 on, where the 68000
;; allows it: a routine is made in <StatusMove> that writes the status register from the exception's frame to the same
;; operand, and the program goes on after its instruction. An operand with an index register, and any other instruction,
;; goes to <ReportCrash>.
;; In: a7 = the exception's frame
;; Keeps: d0-d7, a0-a6
ReplaceStatusMove = $E00638

;; Starts GEMDOS, and then the programs: the start disk's own, those of its AUTO folder, and the first program.
StartPrograms = $E00728

;; The environment of the first program: `PATH=`, an entry whose mark is replaced by a drive's letter, and the end.
StartPath = $E0093E

;; The program that runs in the desktop's place with <_cmdload>.
CommandName = $E0094A

;; The desktop's name, which nothing uses.
DesktopName = $E00956

;; An empty text, for a name, a command line or an environment.
EmptyText = $E0095D

;; The keyboard's command to reset itself.
KeyboardReset = $E00960

;; Starts the program in the start disk's boot sector, if it has one. <hdv_boot>'s routine reads the sector.
StartFromDisk = $E00962

;; Looks for a hard disk's first sector, first on the devices 16 to 23 in TOS 2.06, of which only 16 exists, the IDE
;; port's, and then on the eight devices of the DMA port. It runs the sector's program if its words add up to
;; <BOOT_CHECKSUM>. The disk's driver comes in this way. After the power came on it first waits for the disks to start,
;; until a key is pressed.
StartFromHardDisk = $E0097A

RunCartridges = $E00B68

DoNothing = $E00B9A

TestBank = $E00B9C

TestMemoryMarks = $E00BB2

;; The colors at the start: white, red, green, yellow, blue, magenta, cyan, light gray, dark gray, six paler colors, and
;; black. The first 16 words of <Palette>. An STE's digits are 0 to $F, with bit 0 of the level in bit 3.
StartColors = $E00BD0

;; The horizontal blanking's interrupt, which nothing uses: it raises the interrupted program's level, so that it
;; doesn't come again.
LineInterrupt = $E00BF0

;; The vertical blanking's interrupt: restarts the system if the monitor was changed, has the VDI draw the cursor and
;; the mouse's pointer, changes the colors and the screen for `Setpalette` and `Setscreen`, looks after the floppy
;; drives, runs the queue at <_vblqueue>, and prints the screen after Alt and Help.
BlankInterrupt = $E00C06

;; Returns from an exception, and does nothing.
Ignore = $E00D1A

;; The XBIOS call `Vsync`: waits for the next vertical blanking.
WaitForBlank = $E00D1C

;; Goes to <etv_critic>'s routine after a disk's error, with the error's code and the drive on the stack.
;; In: a7 = the stack, which after the return address has the code, a word, and the drive, a word
;; Out: d0 = <RETRY>, or an error's code
CallCritic = $E00D34

;; <etv_critic>'s routine until the AES has its own: the error stands.
;; Out: d0 = -1
CriticAnswer = $E00D3A

;; The XBIOS's calls, `trap #14`.
;; In: a7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: d0 = the call's answer
XbiosTrap = $E00D3E

;; The BIOS's calls, `trap #13`.
;; In: a7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: d0 = the call's answer
BiosTrap = $E00D44

;; Runs a call, with the caller's registers and return address saved where <savptr> says, not on the stack, so that a
;; call's routine can itself make calls. The routine gets 0 in A5.
;; In: a0 = the calls' table: their number, a word, and then their routines' addresses, or a vector's with
;;   <THROUGH_VECTOR>
RunCall = $E00D48

;; The BIOS's calls, by their numbers. The disks' three go through vectors.
BiosCalls = $E00DA4

;; The XBIOS's calls, by their numbers. There is a call for the numbers 0, 2 to 39, 41 to 44 and
;; 64, and in TOS 2.06 for 47.
XbiosCalls = $E00DD6

;; The XBIOS call `Supexec`: runs a program's routine, in supervisor mode as every call.
RunInSupervisorMode = $E00EDC

;; The BIOS call `Bconstat`: whether a character device has something to read.
ConsoleStatus = $E00EE2

;; The BIOS call `Bconin`: reads a character from a device, and waits for it.
ConsoleInput = $E00EEA

;; The BIOS call `Bcostat`: whether a character device can take a character.
ConsoleOutputStatus = $E00EF2

;; The BIOS call `Bconout`: writes a character to a device.
ConsoleOutput = $E00EFA

;; The character devices' routines, for <xconstat>, <xconin>, <xcostat> and <xconout>: in each eight, those of the
;; printer, the serial port, the console, the MIDI port, the keyboard (for <xcostat> the keyboard before the MIDI port),
;; the screen without control characters, and two that don't exist.
CharacterRoutines = $E00F30

;; The BIOS call `Drvmap`: which drives there are.
;; Out: d0 = <_drvbits>
GetDrives = $E00FB0

;; The BIOS call `Kbshift`: the shift keys that are down, which it can also set.
;; Out: d0 = the keys that were down
GetShiftKeys = $E00FB6

;; The BIOS call `Getmpb`: describes the memory for programs to GEMDOS, as one free block.
GetMemory = $E00FC8

;; The BIOS call `Setexc`: reads an exception's vector, and changes it unless the new one is negative.
;; Out: d0 = the vector that was there
SetException = $E00FF4

;; The BIOS call `Tickcal`.
;; Out: d0 = the milliseconds between two calls of the system timer
GetTick = $E0100C

;; The XBIOS call `Physbase`.
;; Out: d0 = the address of the screen that is shown
GetShownScreen = $E01014

;; The XBIOS call `Logbase`.
;; Out: d0 = the address of the screen that is drawn on
GetScreen = $E01030

;; The XBIOS call `Getrez`.
;; Out: d0 = the resolution, as <Resolution>'s
GetResolution = $E01036

;; The XBIOS call `Setscreen`: changes the screen that is drawn on, the screen that is shown, and the resolution, each
;; unless it is negative. A change of the resolution clears the screen.
SetScreen = $E01042

;; The XBIOS call `Setpalette`: has the next vertical blanking set all 16 colors.
SetPalette = $E0108E

;; The XBIOS call `Setcolor`: reads a color, and changes it unless the new one is negative.
;; Out: d0 = the color that was there
SetColor = $E01096

;; The XBIOS call `Puntaes`: does away with an AES in RAM, and restarts the system without it. An AES in ROM stays, and
;; the call returns.
DiscardAes = $E010C8

;; Where every exception without a routine leads: keeps the processor's state where a debugger can find it, draws as
;; many bombs as the exception's number, and ends the program.
ReportCrash = $E010E2

SaveCrash = $E010E8

;; Draws a row of bombs in the middle of the screen that is shown.
;; In: d1 = their number, less 1
DrawBombs = $E0112E

;; The planes, less 1, by the resolution. Those from 4 on are a TT's; 0 stands for none.
BombPlanes = $E0119A

;; The bytes of a line of the screen, by the resolution.
BombLineBytes = $E011AA

;; Copies a sector a byte at a time, as one of its addresses can be odd.
CopySector = $E011BA

;; Goes to <hdv_init>'s routine, which looks for the floppy drives.
InitializeDrives = $E011DC

;; The programs of the AUTO folder: the path, and in it the name alone.
AutoProgramsName = $E011E4

AutoProgramNames = $E011EA

;; Runs the programs in the start disk's AUTO folder, in the order of its directory. A first program is made without a
;; file, whose code is <RunAutoPrograms>, as GEMDOS runs programs only for a program. In TOS 2.06 nothing is run while
;; the Control key is held down.
RunAutoFolder = $E011F8

;; The first program, which runs the AUTO folder's programs one after the other.
RunAutoPrograms = $E0126A

;; The XBIOS call `Scrdmp`: goes to <scr_dump>'s routine to print the screen.
PrintScreen = $E0130C

;; <scr_dump>'s routine: has <PrintPicture> print the whole screen, as the printer's settings say.
DumpScreen = $E0131E

;; The screen's columns, and then its lines, by the resolution.
PictureSizes = $E0139E

;; The printers, by the low three bits of `Setprt`'s settings.
PrinterKinds = $E013AA

;; The bomb that <DrawBombs> draws.
Bomb = $E013B2

;; Waits until the picture's last line has gone by, or in TOS 2.05 until a picture starts, so that its timing can change
;; without harm.
;; In: a6 = the return address
WaitForLine = $E013D2

;; Waits for the next vertical blanking, as <WaitForBlank> does.
WaitForBlank2 = $E01404

;; Looks through the memory for programs that stay after a reset, at each 512 bytes from <phystop> down to
;; <ResidentsEnd>, and runs them: each has <RESIDENT_VALID> and its own address first, and words that add up to
;; <RESIDENT_CHECKSUM>.
RunResidentPrograms = $E01408

;; The XBIOS call `Gettime`: reads the clock chip, or the keyboard's clock on a machine without one.
;; Out: d0 = the date and the time, as GEMDOS keeps them
GetTime = $E01446

;; The XBIOS call `Settime`: sets GEMDOS's date and time, and the clock chip, or the keyboard's clock on a machine
;; without one.
SetTime = $E01454

;; Copies the ROM's header to memory, where <_sysbase> points while the AUTO folder's programs run. The copy starts with
;; a branch that is meant for a jump before it, and has the date also in the place of the country's configuration. A
;; fault: the jump is the one with a short address, so the branch goes to the address behind the jump's first word, and
;; that jump wouldn't take the long address either.
CopyHeader = $E0147A

;; The instructions that <CopyHeader> puts around the header's copy.
HeaderJump = $E014AE

;; The XBIOS call `Blitmode`: whether the VDI uses the blitter, and whether there is one.
;; Out: d0 = bit 0 set when the blitter was in use, and bit 1 when there is one
SetBlitter = $E014B4

;; Looks for the blitter.
;; Out: d0 = 2 when there is one, or 0
FindBlitter = $E014DC

;; Waits for as long as timer A counts.
;; In: d0 = the timer's count, 0 for 256, and in the high byte what divides its clock (<MfpRegister::TIMER_A>)
;; Keeps: d1-d7, a0-a6
WaitForTimerA = $E01506

;; Starts timer A, whose end only shows in <MfpRegister::PENDING_A>, as its interrupt doesn't reach the processor.
;; In: d0 = as for <WaitForTimerA>
;; Keeps: d1-d7, a0-a6
StartTimerA = $E01516

;; Clears memory, 256 bytes at a time but for the ends.
;; Uses: d0-d2, a0-a2
ClearMemory = $E01548

;; Works out the checksum (CRC-16) of every second or every byte of a block. <ChecksumTable> has what a high byte comes
;; to.
;; In: 4,a7 = the first byte, 8,a7 = the number of bytes, $C,a7 = the distance from each byte to the next
;; Out: d0 = the checksum
Checksum = $E015B4

;; The XBIOS call `DMAread`: reads sectors of a hard disk: device 0 to 7 of the DMA port, or in TOS 2.06 device 16, the
;; IDE port's. In 2.06, 8 to 15 stand for 0 to 7 too.
;; Out: d0 = 0, or an error's code: <ERROR_READ_FAULT> for a device's own status, <ERROR_NO_DEVICE>, or -1 when the time
;;   is over
ReadHardDisk = $E015E6

;; The XBIOS call `DMAwrite`: writes sectors of a hard disk, which are numbered as in <ReadHardDisk>.
;; Out: d0 = as in <ReadHardDisk>, with <ERROR_WRITE_FAULT> for the status
WriteHardDisk = $E015F4

;; Reads sectors from the DMA port, for <ReadHardDisk>.
ReadDmaPort = $E016F6

;; Writes sectors to the DMA port, for <WriteHardDisk>.
WriteDmaPort = $E016FA

;; Waits up to three seconds for a device's answer to a whole command.
;; Out: d0 = 0, or -1 when the time is over; negative = set when it is
WaitForLastAnswer = $E01700

;; Waits up to a tenth of a second for a device's answer to a byte of a command, in TOS 2.06 after a pause of more than
;; two of <_hz_200>'s ticks.
;; Out: d0 = 0, or -1 when the time is over; negative = set when it is
WaitForDiskAnswer = $E01708

;; Waits for the answer to a whole command, and reads its status. The next command may follow after more than two ticks.
;; In: d1 = the DMA chip's mode for the status
;; Out: d0 = the status, or -1 when the time is over
ReadDiskStatus = $E01734

;; Gives the DMA chip back to the floppy controller.
LeaveDmaPort = $E01754

;; Waits until <NextCommandTime> is over.
;; Keeps: d0-d7, a0-a6
WaitForPause = $E01760

;; Reads sectors from the DMA port, with the command in <DiskCommand>. The change of the direction clears the DMA chip.
;; In TOS 2.06, a look at <DmaMode> gives a bus error on a machine without the chip.
;; In: a0 = the buffer, d0 = the device, d2 = the command's bytes
;; Out: d0 = the status, -1 when the time is over, or in TOS 2.06 <ERROR_NO_DEVICE>
StartDmaRead = $E01772

;; Writes sectors to the DMA port, with the command in <DiskCommand>.
;; In: a0 = the buffer, d0 = the device, d2 = the command's bytes
;; Out: d0 = the status, -1 when the time is over, or in TOS 2.06 <ERROR_NO_DEVICE>
StartDmaWrite = $E017BC

;; The bus error of <StartDmaRead> and <StartDmaWrite>.
;; In: a1 = the vector of the bus error before, a2 = the stack before
;; Out: d0 = <ERROR_NO_DEVICE>
NoDmaChip = $E01800

;; Sends a command to a device of the DMA port and waits for its status.
;; In: d0 = the device, d1 = <DMA_WRITE>'s bit to write or 0 to read, d2 = the command's bytes, a1 = <DmaData>'s address
;; Out: d0 = the status, or -1 when the time is over
SendDiskCommand = $E0180A

;; Sets the DMA chip's address, the low byte first.
;; In: a0 = the buffer
;; Keeps: d0-d7, a0-a6
SetDmaAddress = $E0184E

;; Lets the DMA chip move up to 255 sectors.
;; In: a1 = <DmaData>'s address
;; Keeps: d0-d7, a0-a6
SetDmaCount = $E01866

;; Gives the DMA chip time for a change of its mode.
;; Keeps: d0-d7, a0-a6
DmaPause = $E0186C

;; Waits up to ten seconds for the IDE disk's interrupt, and reads its status.
;; Out: d0 = -1 when the time is over, the disk's error, its status when it has or wants data, and otherwise 0
WaitForIdeDisk = $E0187E

;; Reads sectors of the IDE disk.
;; Out: d0 = 0, or what <WaitForIdeDisk> found wrong
ReadIdeDisk = $E018BA

;; Writes sectors of the IDE disk.
;; Out: d0 = 0, or what <WaitForIdeDisk> found wrong
WriteIdeDisk = $E018F8

;; Gives the IDE disk the cylinder, the head and the sector of a sector's number, for <ReadIdeDisk> and <WriteIdeDisk>.
SetIdeSector = $E01940

;; Reads the block in which the IDE disk says what it is.
;; Out: d0 = 0, or what <WaitForIdeDisk> found wrong
IdentifyIdeDisk = $E01980

;; Reads a sector's words from the IDE disk.
;; In: a0 = the buffer
;; Out: a0 = the buffer's end
;; Keeps: d1-d7, a2-a6
ReadIdeWords = $E019B8

;; Writes a sector's words to the IDE disk.
;; In: a0 = the buffer
;; Out: a0 = the buffer's end
;; Keeps: d1-d7, a2-a6
WriteIdeWords = $E019D6

;; Chooses the IDE disk, and waits up to five seconds until it is ready.
;; In: d0 = the device
;; Out: d0 = 1 when it is, and otherwise 0; zero = set for 0
SelectIdeDisk = $E019F4

;; Finds the shape of the IDE disk from its block. A Conner CP2024 gets its own, as it doesn't say.
;; Out: d0 = the cylinders, d1 = the heads, d2 = the sectors of a track
GetIdeShape = $E01A24

;; The name of the model that <GetIdeShape> knows: it only looks for the second part, <ConnerCp2024>, and nothing uses
;; the first.
ConnerModel = $E01A62

ConnerCp2024 = $E01A6A

;; Compares two texts.
;; Out: d0 = 0 when they are the same; zero = set when they are
;; Keeps: d1-d7, a0-a6
AreSame = $E01A72

;; Sets GEMDOS's date and time by the clock chip.
;; Out: up to TOS 2.05, d0 = 0, or -1 when there is no clock chip; carry = clear. In TOS 2.06, d0 = 0 and carry = clear
;;   with a chip; without one carry = set and zero = clear, and D0 means nothing
ReadClockAtStart = $E01A96

;; Looks for the clock chip: its alarm's registers keep what is written.
;; Out: a0 = <ClockChip>'s address, carry = set when there is none
FindClock = $E01AA8

;; Reads the clock chip. The digits are read again until two readings are the same.
;; Out: d0 = the date and the time, or -1 when there is no clock chip
ReadClock = $E01AF8

;; Reads the clock chip's 13 digits, the seconds' first.
;; In: a0 = <ClockChip>'s address, a1 = where they go, the year's first
;; Keeps: a0, a1
ReadDigits = $E01BA8

;; What <ReadClock> says when there is no clock chip.
;; Out: d0 = -1
NoTime = $E01BC0

;; Sets the clock chip.
;; Out: d0 = 0, or -1 when there is no clock chip
WriteClock = $E01BC4

;; Works out the day of the week of a date.
;; In: a2 = the date, as GEMDOS has it
;; Out: d0 = the day, 0 for Sunday
GetWeekday = $E01CB0

;; The days of a year before each month.
DaysBefore = $E01CF2

;; The XBIOS call `Waketime`: takes the date and the time at which the clock chip's alarm is to turn the computer on.
;; They are only kept in <WakeTime>; the chip gets them from a call with 1, which nothing in the ROM makes.
;; Out: d0 = with a date and a time: 0 when they are kept or when there is no clock chip, 1 when that is not after now,
;;   2 when it is not before a kept one that is still to come, and 4 or 5 when it is the same day and minute of another
;;   month; with 0, which turns the alarm off, 3, or -1 when there is no clock chip; with -1 the kept date and time;
;;   with 1, 0, or -1 when the alarm was for now
SetWakeTime = $E01D0A

;; <TimeRoutine>'s routine: takes the keyboard's report of its clock, and makes GEMDOS's date and time of it. The year
;; is counted from 80, so that 00 becomes 2028.
TakeTime = $E01E86

;; Asks the keyboard for its clock, and waits for the answer for a second.
;; Out: d0 = the date and the time, or 0 when there was no answer
GetKeyboardTime = $E01ECA

;; Sets the keyboard's clock. A fault: from 2000 to 2059 the year's first digit is over 9, and the keyboard keeps the
;; year that it had.
SetKeyboardTime = $E01EF4

;; Puts a number's two digits before the last ones.
;; In: d0 = the number, a0 = the address after its place
;; Out: a0 = the place
PutDigits = $E01F62

;; Makes a number of two digits.
;; In: a0 = their address
;; Out: d0 = the number, a0 = the next address
TakeDigits = $E01F76

;; Whether the MIDI port can take a byte. The BIOS's table has this routine as the keyboard's, and the keyboard's as the
;; MIDI port's.
;; Out: d0 = -1 when it can, or 0
MidiOutputStatus = $E01F8C

;; `Bconout` for the MIDI port.
MidiOutput = $E01F9C

;; Sends a byte to the MIDI port, once it can take one.
;; In: d1 = the byte
SendMidiByte = $E01FA0

;; The XBIOS call `Midiws`: sends bytes to the MIDI port.
WriteMidi = $E01FB2

;; `Bconstat` for the MIDI port.
;; Out: d0 = -1 when a byte is there, or 0
MidiStatus = $E01FC6

;; `Bconin` for the MIDI port: waits for a byte.
;; Out: d0 = the byte in the low eight bits, with all others clear, or in TOS 2.05 set
MidiInput = $E01FE0

;; `Bconout` for the printer: sends a byte, and waits up to 30 s for the printer to take it. A printer that didn't
;; answer isn't asked again until five seconds have passed without a try. The bytes for a printer on the serial port are
;; meant to go there, but the bit is looked for in the high byte of <PrinterSettings>, where `Setprt`'s bit 12 is, and
;; not its bit 4.
;; Out: d0 = -1, or 0 when the printer didn't answer; nothing certain when the byte went to the serial port
PrinterOutput = $E02016

;; Takes the printer's strobe line high, which is its rest.
RaiseStrobe = $E0208C

;; Takes the printer's strobe line low.
LowerStrobe = $E02092

;; `Bconin` for the printer: reads a byte from its port, for something that can send there.
;; Out: d0 = the byte
PrinterInput = $E0209A

;; `Bcostat` for the printer: whether it isn't busy.
;; Out: d0 = -1 when it can take a byte, or 0
PrinterStatus = $E020BC

;; `Bconstat` for the serial port.
;; Out: d0 = -1 when a byte is there, or 0
SerialStatus = $E020CC

;; `Bconin` for the serial port: waits for a byte. When the other side was asked to wait and the queue has become short
;; enough, it is told to go on.
;; Out: d0 = the byte
SerialInput = $E020E2

;; Tells the other side of the MFP's serial port that it can go on.
;; In: a0 = <Serial>'s address, a2 = <Mfp>'s address
ReleaseMfpSender = $E02116

;; `Bcostat` for the serial port.
;; Out: d0 = -1 when the queue has room, or 0
SerialOutputStatus = $E0212E

;; `Bconout` for the serial port: puts a byte in the queue, waiting for room, and starts the sender if it is idle.
SerialOutput = $E02146

;; Has <SendNext> give the serial sender a byte, if it has none.
;; In: a0 = <Serial>'s address, a2 = <Mfp>'s address
StartMfpSender = $E0215A

;; Whether the keyboard can take a byte.
;; Out: d0 = -1 when it can, or 0
KeyboardOutputStatus = $E0216E

;; `Bconout` for the keyboard: sends a byte to its processor.
KeyboardOutput = $E0217E

;; Sends a byte to the keyboard's processor, once the line can take one, and after a pause that gives the processor
;; time.
;; In: d1 = the byte
;; Uses: d0, d2, a0, a1
SendKeyboardByte = $E02182

;; The XBIOS call `Ikbdws`: sends bytes to the keyboard's processor.
WriteKeyboard = $E021A6

;; Sends bytes to the keyboard's processor.
;; In: d3 = their number, less 1, a2 = their address
SendKeyboardBytes = $E021AE

;; `Bconstat` for the console: whether a key waits.
;; Out: d0 = -1 when one does, or 0
ConsoleInputStatus = $E021B8

;; `Bconin` for the console: waits for a key.
;; Out: d0 = the key: its character in the low byte, its number in the high word's low byte, and with bit 3 of <conterm>
;;   the shift keys in the high byte
GetKey = $E021CE

;; `Bcostat` for the screen, which can always take a character.
;; Out: d0 = -1
AlwaysReady = $E02202

;; Starts the MFP with its timers, the serial port, the keyboard's and the MIDI port's lines, and all that belongs to
;; them.
SetUpPorts = $E02206

;; The keyboard's reports that nothing wants end here.
NoReport = $E0237A

;; Copies bytes.
;; In: a1 = where from, a0 = where to, d0 = how many, less 1
;; Out: a0, a1 = the addresses after them
CopyBytes = $E0237C

;; What <KeyQueue> starts as.
KeyboardStart = $E02384

;; What <Midi> starts as.
MidiStart = $E02392

;; What <Serial> starts as. <XON> and <XOFF> are in use.
SerialPortStart = $E023A0

;; The serial port's interrupts, from <SEND_ERROR_INTERRUPT> on.
SerialRoutines = $E023C4

;; Stops one of the MFP's timers, and starts it anew. Its interrupt is off then.
;; In: d0 = the timer, 0 for A to 3 for D, d1 = its control register's bits, d2 = its count
;; Keeps: d0-d4, a0-a3
SetTimer = $E023D4

;; Clears a timer's bits in one of the MFP's registers.
;; In: d0 = the timer, a0 = <Mfp>'s address, a2 = a table of the bits to keep, a3 = a table of registers
;; Out: a3 = the register's address
;; Uses: d3, a2
ClearTimerBits = $E02444

;; Finds a timer's register.
;; In: d0 = the timer, a0 = <Mfp>'s address, a2 = a table of bits, a3 = a table of registers
;; Out: a3 = the register's address, a2 = the address of the timer's bits
;; Uses: d3
FindTimerRegister = $E0244C

;; The registers that allow the timers' interrupts.
TimerEnables = $E0245A

;; The registers that have the timers' waiting interrupts.
TimerPendings = $E0245E

;; The registers that have the timers' interrupts in service.
TimerServices = $E02462

;; The registers that let the timers' interrupts through.
TimerMasks = $E02466

;; Every bit but the timer's, in those registers.
TimerInterruptBits = $E0246A

;; The timers' control registers.
TimerControls = $E0246E

;; The bits of those that aren't the timer's.
TimerControlBits = $E02472

;; The registers with the timers' counts.
TimerCounts = $E02476

;; The XBIOS call `Mfpint`: sets the routine of one of the MFP's interrupts, and allows it.
SetMfpInterrupt = $E0247A

;; Sets the routine of one of the MFP's interrupts, and allows it.
;; In: d0 = the interrupt, 0 to 15, a2 = the routine
;; Keeps: d0-d2, a0-a2
SetInterrupt = $E02488

;; The XBIOS call `Jdisint`: turns one of the MFP's interrupts off.
DisableMfpInterrupt = $E024A4

;; Turns one of the MFP's interrupts off.
;; In: d0 = the interrupt, 0 to 15
;; Keeps: d0, d1, a0, a1
DisableInterrupt = $E024AE

;; The XBIOS call `Jenabint`: allows one of the MFP's interrupts.
EnableMfpInterrupt = $E024DA

;; Allows one of the MFP's interrupts.
;; In: d0 = the interrupt, 0 to 15
;; Keeps: d0, d1, a0, a1
EnableInterrupt = $E024E4

;; Finds an interrupt's bit in one of the MFP's pairs of registers.
;; In: d0 = the interrupt, a1 = the register of group A
;; Out: d1 = the bit, a1 = the register
FindInterruptBit = $E02502

;; The interrupt of a byte that the serial port has received: puts it in the queue. The other side is asked to wait when
;; the queue becomes too long.
TakeSerialByte = $E02512

;; The interrupt of the serial sender that can take a byte.
ContinueSending = $E025AC

;; The interrupt of the serial port's line CTS, by which the other side says whether it can take bytes. The next
;; interrupt is to come at the line's other edge.
TakeClearToSend = $E025C8

;; The interrupt of a byte that came in wrong: keeps the status, and drops the byte.
TakeReceiveError = $E0260E

;; The interrupt of an error of the serial sender: keeps the status.
TakeSendError = $E0262E

;; Gives the serial sender the next byte, if there is one. An <SerialPort::URGENT> byte goes even when the other side
;; asks to wait.
;; In: a0 = <Serial>'s address, a2 = <Mfp>'s address
;; Keeps: a0
;; Uses: d0, d1, a1
SendNext = $E0264A

;; Puts a byte in a queue, and waits for room.
;; In: d0 = the byte, a0 = the `SerialBuffer`
;; Uses: d1, a1
PutByte = $E02688

;; Takes the next byte of a queue, and waits for one.
;; In: a0 = the `SerialBuffer`
;; Out: d0 = the byte
;; Uses: d1, a1
TakeByte = $E026A6

;; Sets the serial port's line RTS to say that the computer can take bytes.
RaiseRequest = $E026C6

;; Sets the serial port's line RTS to say that the other side must wait.
LowerRequest = $E026E2

;; Goes on by one place in a queue.
;; In: d1 = the place, a0 = the `SerialBuffer`
;; Out: d1 = the next
NextPlace = $E026FE

;; The XBIOS call `Iorec`: finds a device's queues. In TOS 2.06, those of the serial port are those of the device that
;; <MapDevice> has chosen, and in 2.05 always the MFP's.
;; Out: d0 = the address of the `SerialBuffer`
GetQueue = $E0270A

;; The queues of the serial port, which TOS 2.06 doesn't use, of the keyboard and of the MIDI port.
Queues = $E0271E

;; The XBIOS call `Rsconf`: goes to the routine of the serial device that <MapDevice> has chosen.
SetSerialPort = $E0272A

;; `Rsconf` for the MFP's serial port: sets the speed, the flow control and the MFP's registers, but for negative
;; arguments. A speed of -2 only asks for the speed.
;;
;; For the flow control, both kinds at once make <XON> and <XOFF> alone, and values above 3 change nothing. A change of
;; it lets both sides go on that were asked to wait.
;; Out: d0 = the MFP's registers before, from <MfpRegister::SERIAL_CONTROL> on, or the speed
SetMfpPort = $E02730

;; Timer D's control bits, by the speeds of `Rsconf`, which are meant to be 19200 to 50 bits a second. A fault: the last
;; two have the timer count at a tenth of its clock and not a 16th, so that 75 and 50 are really 120 and 80.
SpeedControls = $E027F4

;; Timer D's counts for them.
SpeedCounts = $E02804

;; The records of the serial devices, as `BiosDevice` describes them: the MFP's port, and the serial controller's ports
;; B and A, whose connectors are the second modem port and the second serial port.
StandardDevices = $E02814

;; The XBIOS call `Bconmap`: chooses the serial device that the BIOS's device 1, `Rsconf` and in TOS 2.06 `Iorec` stand
;; for. -1 only asks for it, and -2 for the table of the devices.
;; Out: d0 = the device before, 0 when there is no such device, or for -2 the address of <SerialDeviceTable>
MapDevice = $E0285C

;; Makes the table of the serial devices, for `Bconmap`. Only a machine with a system control unit has the serial
;; controller; elsewhere the look at it gives a bus error, and the table has one device.
SetUpDevices = $E028EA

;; Writes to the serial controller's registers.
;; In: a0 = the address of the port's control register, a1 = pairs of a register's number and its value, which end with
;;   a negative byte
;; Out: a1 = the address after them
SetControllerRegisters = $E02950

;; What each port of the serial controller gets at the start: a clock at 16 times the speed and one stop bit, no parity,
;; eight bits, 9600 bits a second, and the interrupts of the receiver, the sender and the line CTS.
ControllerSettings = $E0295C

;; Sets the sound chip's highest line of port A, which gives the serial controller's port A to the connector of the
;; second serial port and not to the network's.
;; Uses: d0, d1
RaisePortLine = $E02988

;; Sets up the serial controller with its two ports, if there is one.
SetUpController = $E029AA

;; The interrupt of port B that has sent a byte.
TakeSentB = $E02A3C

;; The interrupt of port B whose line CTS has changed.
TakeLinesB = $E02A4C

;; The interrupt of port B that has received a byte.
TakeByteB = $E02A5C

;; The interrupt of port B that has received a byte wrongly. No vector points here.
TakeErrorB = $E02A6A

;; The interrupt of port A that has sent a byte.
TakeSentA = $E02A7C

;; The interrupt of port A whose line CTS has changed.
TakeLinesA = $E02A8C

;; The interrupt of port A that has received a byte.
TakeByteA = $E02A9C

;; The interrupt of port A that has received a byte wrongly. No vector points here.
TakeErrorA = $E02AAA

;; The end of <TakeByteA> and <TakeByteB>: puts the byte in the queue, or drops it when that is full, and holds the
;; other side when the queue fills.
;; In: a0 = the port's `SerialPort`, a2 = the address of its control register, a7 = the registers that the interrupt has
;;   kept
TakeControllerByte = $E02ABC

;; Ends the serial controller's interrupt.
EndControllerInterrupt = $E02B50

;; The end of <TakeErrorA> and <TakeErrorB>: drops the byte and its error.
TakeControllerError = $E02B5E

;; Gives a port of the serial controller the next byte, if there is one, the port can take it, and the other side
;; doesn't ask to wait.
;; In: a0 = the port's `SerialPort`, a2 = the address of its control register
;; Uses: d0, d1, a1
SendNextToController = $E02B74

;; The end of <TakeSentA> and <TakeSentB>: gives the port the next byte.
;; In: a0 = the port's `SerialPort`, a2 = the address of its control register, a7 = the registers that the interrupt has
;;   kept
TakeControllerSent = $E02BBA

;; The end of <TakeLinesA> and <TakeLinesB>: the line CTS says whether the other side can take bytes.
;; In: a0 = the port's `SerialPort`, a2 = the address of its control register, a7 = the registers that the interrupt has
;;   kept
TakeControllerLines = $E02BD2

;; `Bconstat` for port B.
;; Out: d0 = -1 when a byte has come in, or 0
InputStatusB = $E02C02

;; `Bconin` for port B: waits for a byte.
;; Out: d0 = the byte
InputB = $E02C0C

;; `Bcostat` for port B.
;; Out: d0 = as <ControllerOutputStatus> has it
OutputStatusB = $E02C16

;; `Bconout` for port B.
OutputB = $E02C20

;; `Bconstat` for port A.
;; Out: d0 = -1 when a byte has come in, or 0
InputStatusA = $E02C2C

;; `Bconin` for port A: waits for a byte.
;; Out: d0 = the byte
InputA = $E02C36

;; `Bcostat` for port A.
;; Out: d0 = as <ControllerOutputStatus> has it
OutputStatusA = $E02C40

;; `Bconout` for port A.
OutputA = $E02C4A

;; `Bconstat` for a port of the serial controller.
;; In: a0 = the port's `SerialPort`
;; Out: d0 = -1 when a byte has come in, or 0
ControllerInputStatus = $E02C54

;; `Bcostat` for a port of the serial controller. A fault: it looks at the queue of the bytes that have come in, and not
;; at that of the bytes to send.
;; In: a0 = the port's `SerialPort`
;; Out: d0 = -1 when that queue has room, or 0
ControllerOutputStatus = $E02C66

;; `Bconin` for a port of the serial controller: waits for a byte, and has the other side go on when the queue has
;; become short enough.
;; In: a0 = the port's `SerialPort`, a2 = the address of its control register
;; Out: d0 = the byte
ControllerInput = $E02C7C

;; Tells the other side of a port of the serial controller that it can send again.
;; In: a0 = the port's `SerialPort`, a2 = the address of its control register
;; Uses: d0, d1, a1
ReleaseSender = $E02CA8

;; `Bconout` for a port of the serial controller: puts a byte in the queue, waiting for room, and starts the sender if
;; it is idle.
;; In: a0 = the port's `SerialPort`, a2 = the address of its control register
ControllerOutput = $E02CD0

;; Has <SendNextToController> give a port the next byte, if the sender is idle.
;; In: a0 = the port's `SerialPort`, a2 = the address of its control register
StartControllerSender = $E02CE0

;; `Rsconf` for port A, as <SetControllerPort> has it.
SetControllerPortA = $E02CFA

;; `Rsconf` for port B, as <SetControllerPort> has it.
SetControllerPortB = $E02D04

;; `Rsconf` for a port of the serial controller, whose registers get what the arguments mean for the MFP's: sets the
;; port's speed, its flow control and its format, but for negative arguments. A speed of -2 only asks for the speed. For
;; the flow control, both kinds at once make <XON> and <XOFF> alone.
;; In: a0 = the port's `SerialPort`, a2 = the address of its control register
;; Out: d0 = the arguments for the control and the sender before, as the MFP's registers would have them, or the speed
SetControllerPort = $E02D0C

;; The serial controller's counts for the speeds of `Rsconf`, from 19200 to 50 bits a second.
ControllerSpeeds = $E02E3E

;; The serial controller's interrupts, two longs for each: the sender, the lines, the receiver and the receiver's errors
;; of port B, and then those of port A.
ControllerVectors = $E02E5E

;; What <ControllerPortA> has at the start, and <ControllerPortB> but for the addresses.
ControllerPort = $E02E9E

;; The interrupt that the keyboard's and the MIDI port's lines share: has both looked at until neither has anything.
TakeInput = $E02EC2

;; <MidiSystem>'s routine: takes a byte from the MIDI port, if there is one.
LookAtMidi = $E02EE6

;; <KeyboardSystem>'s routine: takes a byte from the keyboard, if there is one.
LookAtKeyboard = $E02EF4

;; Takes a byte from a line, and goes to the line's error routine if one was lost.
;; In: a0 = the line's queue, a1 = the address of its chip, a2 = its error routine
LookAtLine = $E02F00

;; The routine for a lost byte that does nothing.
NoErrorRoutine = $E02F24

;; Takes a byte from the keyboard's or the MIDI port's line.
;; In: a0 = the line's queue, a1 = the address of its chip
TakeLineByte = $E02F26

;; The kinds of the reports, from <STATUS_REPORT> on.
ReportKinds = $E02F8A

;; Their lengths, without the first byte.
ReportLengths = $E02F94

;; Puts a byte in the report that it belongs to, and goes to the report's routine after the last. A fault: the entry in
;; <Reports> of the report of both joysticks ends a byte too soon, so that its two bytes go to the places of the first
;; byte and joystick 0.
;; In: d0 = the byte
TakeReportByte = $E02F9E

;; The kinds of reports, from 1 on, each as `ReportBytes` describes: the report, its end, and the address that has its
;; routine.
Reports = $E02FEE

;; Takes the byte of a report of one joystick, which goes to that joystick's place.
;; In: d0 = the byte
TakeJoystickByte = $E0302A

;; Takes a key's number from the keyboard: 1 to $72 as a key goes down, and with bit 7 set as it goes up.
;; In: d0 = the number, a0 = <KeyQueue>'s address
TakeAnyKey = $E03044

;; Clicks, and makes a character of a key, or a mouse movement. The timer comes here too, to repeat a key.
;; In: d0 = the key's number, a0 = <KeyQueue>'s address
MakeKey = $E03142

;; Only returns: the end of <MakeKey>, and of keys that put nothing in the queue.
KeyDone = $E03388

;; <kcl_hook>'s routine: plays the sound of a key.
;; Keeps: d0-d7, a0-a6
ClickKey = $E0338A

;; Goes to <MidiRoutine>'s routine with a byte from the MIDI port.
;; In: d0 = the byte, a0 = <Midi>'s address
PassMidiByte = $E0339A

;; <MidiRoutine>'s routine: puts the byte in the MIDI port's queue. A byte that finds no room is lost.
;; In: d0 = the byte, a0 = <Midi>'s address
TakeMidiByte = $E033A0

;; Makes a mouse's button of Home or Insert with Alt.
;; In: d1 = the key's number, with a0's value on the stack
PressButton = $E033C6

;; Reports a movement of the mouse that comes from the keys.
;; In: d1 = the movement across, d2 = the movement down, with a0's value on the stack
MoveMouse = $E033E4

;; The keys that are the mouse's buttons with Alt.
ButtonKeys = $E03408

;; Clears the whole memory and restarts, as after power-on: Control, Alt, the right Shift key and Delete. The code goes
;; to address $C to run, as it clears all that is behind it, and then a bus error ends it.
ClearMachine = $E0340C

;; The part that <ClearMachine> copies: clears from its own end on.
ClearAll = $E03426

;; In <ClearAll>'s copy, the memory from here on is cleared.
ClearedFrom = $E0343C

;; The XBIOS call `Giaccess`: reads or writes one of the sound chip's registers.
;; Out: d0 = the register's value
AccessSound = $E0343E

;; Reads or writes one of the sound chip's registers.
;; In: d1 = the register, with <SOUND_WRITES> to write it, d0 = the value to write
;; Out: d0 = the register's value
;; Keeps: d1, d2, a0
AccessSoundChip = $E03446

;; Sets the serial port's line <DTR> to say that the computer is there.
RaiseTerminalReady = $E03470

;; The XBIOS call `Ongibit`: sets bits of port A.
SetPortBits = $E03476

;; Sets bits of port A.
;; In: d2 = the bits
;; Keeps: d0-d2
SetPortA = $E0347C

;; The XBIOS call `Offgibit`: clears bits of port A.
ClearPortBits = $E0349E

;; Clears bits of port A.
;; In: d2 = the bits to keep
;; Keeps: d0-d2
ClearPortA = $E034A4

;; The XBIOS call `Initmous`: sets how the keyboard reports the mouse, and the routine for its reports.
;; Out: d0 = -1, or 0 for a mode that doesn't exist
SetMouse = $E034C6

;; Puts what all modes have in the keyboard's commands: two numbers for the movement, where the top is, and what the
;; buttons do.
;; In: a3 = the `MouseSettings`, a2 = the place
;; Out: a2 = the next place
PutMouseSettings = $E03576

;; The XBIOS call `Xbtimer`: sets one of the MFP's timers, and the routine of its interrupt unless that is negative.
SetMfpTimer = $E0358E

;; The timers' interrupts.
TimerInterrupts = $E035C4

;; The XBIOS call `Keytbl`: sets the keys' tables, each unless it is negative.
;; Out: d0 = <Keys>'s address
SetKeyTables = $E035C8

;; The XBIOS call `Bioskeys`: goes back to the ROM's tables.
ResetKeyTables = $E035F4

;; The XBIOS call `Dosound`: has the system timer play a sound list, unless the address is negative.
;; Out: d0 = the address of what was playing, or 0
PlaySound = $E03612

;; The XBIOS call `Setprt`: sets the printer's settings, unless the new ones are negative.
;; Out: d0 = the settings before
SetPrinter = $E03626

;; The XBIOS call `Kbrate`: sets how the keys repeat: the delay, and then the rate. A negative delay leaves both, and a
;; negative rate only the rate.
;; Out: d0 = <RepeatDelay> in the high byte, and <RepeatRate> in the low one, as they were
SetKeyRepeat = $E03638

;; The XBIOS call `Kbdvbase`: finds the addresses of the keyboard's and the MIDI port's routines.
;; Out: d0 = <MidiRoutine>'s address, the first of nine
GetKeyboardRoutines = $E0365A

;; Timer C's interrupt, 200 times a second: counts, and at every fourth time goes on with the sound list and the keys'
;; repeat, and calls <etv_timer>'s routine.
SystemTimer = $E03662

;; Goes on with the sound list. The commands are a register's number and its value, or one of <SOUND_SET>, <SOUND_SWEEP>
;; and <SOUND_WAIT>.
;; Keeps: d0, d1, a0
GoOnWithSound = $E036C0

;; Rings the bell through <bell_hook>, unless <conterm> says no.
RingBell = $E0374A

;; <bell_hook>'s routine: plays the bell's sound.
;; Keeps: d0-d7, a0-a6
PlayBell = $E0375C

;; Finds out whether there is a drive, by moving its head to track 0.
;; In: a7 = the stack, which after the return address has `FloppyFrame`'s arguments, of which only the drive matters
;; Out: d0 = 0, or the error's code
ResetDrive = $E0376C

;; The XBIOS call `Floprd`, which reads sectors of one track.
;; In: a7 = the stack, which after the return address has `FloppyFrame`'s arguments
;; Out: d0 = 0, or the error's code
ReadFloppy = $E037C6

;; Makes an error's code of the floppy controller's status.
;; In: d0 = the status
;; Out: FloppyError = the code
;; Out: d1 = the code
SetFloppyError = $E038A0

;; The XBIOS call `Flopwr`, which writes sectors of one track.
;; In: a7 = the stack, which after the return address has `FloppyFrame`'s arguments
;; Out: d0 = 0, or the error's code
WriteFloppy = $E038C2

;; The XBIOS call `Flopfmt`, which formats a track and reads its sectors back. A fault: with a wrong magic number it
;; ends the call without having begun it. The DMA chip's modes go to where the caller's A6 points, and the caller gets
;; the error of the call before, and the registers that <FloppyRegisters> still has from it.
;; In: a7 = the stack, which after the return address has `FloppyFrame`'s arguments
;; Out: d0 = 0, or the error's code. With 0 or <ERROR_BAD_SECTORS>, <FloppyFrame::BUFFER>'s words are the numbers of the
;;   bad sectors, and a 0.
FormatFloppy = $E039AA

;; Makes a track's bytes in the buffer, with everything between the sectors, and has the floppy controller write them.
;; Out: zero = set after no error
WriteTrack = $E03A40

;; Writes a byte several times.
;; In: d0 = the byte, d1 = how many, less 1, a2 = where
;; Out: a2 = the address after the last
FillBytes = $E03B9C

;; The XBIOS call `Flopver`, which reads sectors and lists the bad ones.
;; In: a7 = the stack, which after the return address has `FloppyFrame`'s arguments
;; Out: d0 = 0, also with bad sectors, whose numbers and a 0 are then <FloppyFrame::BUFFER>'s words; or the error's code
;;   if the track wasn't found
VerifyFloppy = $E03BA4

;; Reads the call's sectors into the memory after the list of the bad ones.
ReadBack = $E03BC4

;; Watches the floppy drives while nothing is read, at each vertical blanking: it looks at the write protection of a
;; drive every eighth time, and deselects the drives once the motor has stopped.
WatchDrives = $E03CA4

;; Begins a call of the floppy driver: keeps the registers, takes the arguments, and moves the head to track 0 if the
;; drive's track isn't known.
;; In: d0 = the code for an error that nothing better is known of, a7 = the stack, which after two return addresses has
;;   `FloppyFrame`'s arguments
;; Out: a1 = the address of the drive's `DriveState`, a6 = <DmaMode>'s address, and in TOS 2.05 a5 = 0
StartFloppy = $E03D2C

;; Ends a call of the floppy driver that failed.
;; Out: d0 = the error's code
EndWithError = $E03DAC

;; Ends a call of the floppy driver that went well. A last move to the track that the head is on already has the motor
;; stop after a while.
;; Out: d0 = 0
EndFloppy = $E03DBA

;; Moves the head to the call's track, without looking whether it is the right one.
;; Out: zero = clear if the drive doesn't answer
SeekWithoutCheck = $E03E16

;; Moves the head, without looking whether it is the right track.
;; In: d7 = the track
;; Out: zero = clear if the drive doesn't answer
SeekTrack = $E03E1C

;; Moves the head to the call's track by way of track 0 and <RESEEK_TRACK>, for when the head isn't where it should be.
;; Out: zero = clear if it failed
ReseekTrack = $E03E34

;; Moves the head to the call's track, and sees by a sector's header that it is there. When it finds none it tries once
;; more with the other density.
;; Out: zero = clear if it failed. A fault: in TOS 2.06 the carry is meant to be set only if the drive didn't answer,
;;   but the count of <SeekTries> below 0 sets it too when no header was found, so that <ReadFloppy> and <WriteFloppy>
;;   don't try again.
GoToTrack = $E03E6C

;; Moves the head to track 0.
;; Out: zero = clear if it failed
GoToTrack0 = $E03EC8

;; The step rates for high density disks, by those of <DriveState::STEP_RATE>: as the clock runs at twice the speed, 6
;; and 3 ms take another code, 12 ms becomes 6 and 2 ms becomes 3.
HighDensityStepRates = $E03EDE

;; Runs a command that moves the head, at the drive's step rate, and waits for its end.
;; In: d6 = the command, a1 = the drive's `DriveState`
;; Out: d7 = the floppy controller's status, d6 = 0, or if the drive didn't answer $FFFF, in TOS 2.05 1, zero = set if
;;   it did, carry = in TOS 2.06 set if it didn't
RunFdcCommand = $E03EE2

;; Stops the floppy controller's command.
;; Out: d7 = the status
StopFdc = $E03F50

;; Selects the call's drive and side, and gives the floppy controller the head's track and the call's sector, and the
;; DMA chip the address.
SelectDrive = $E03F72

;; Gives the floppy controller the call's sector, and the DMA chip the address.
SetSectorAndAddress = $E03F96

;; Sets port A's <DRIVE_LINES>, and leaves its other lines as they are.
;; In: d0 = the lines
;; Out: d2 = port A's value before
SetDriveLines = $E03FB4

;; Writes a command to the floppy controller.
;; In: d6 = the command
WriteCommand = $E03FD4

;; Writes to the floppy controller's or the DMA chip's register that <DmaMode> has selected.
;; In: d7 = the value
WriteFdc = $E03FDC

;; Reads the register that <DmaMode> has selected.
;; Out: d7 = the value
ReadFdc = $E03FE4

;; Reads the register that <DmaMode> has selected, the status in every place that calls this.
;; Out: d0 = the value
ReadStatus = $E03FEC

;; Waits a moment, as the floppy controller needs between two uses: for three changes of timer C's count, up to 78
;; microseconds, however fast the processor is.
;; Keeps: d0-d7, a0-a6
WaitForFdc = $E03FF4

;; Has the only drive stand for both: when a call is for the drive that it doesn't stand for now, <etv_critic>'s routine
;; gets <ERROR_OTHER_DISK>, to ask for the other disk. The call's drive then becomes A.
;; In: a7 = the stack, which after two return addresses has `FloppyFrame`'s arguments
ChooseDisk = $E04010

;; Notes for the call's drive whether its disk may have been changed.
;; In: d0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>
MarkDisk = $E04052

;; The XBIOS call `Floprate`: the step rate of a drive, which it changes unless the new one is -1 or, in TOS 2.06, one
;; of the codes -2 to -4. In TOS 2.06, <RATE_WITHOUT_SPIN_UP> and <RATE_WITH_SPIN_UP> set whether the commands that move
;; the head wait for the motor, and <RATE_GET_SPIN_UP> asks for that.
;; Out: d0 = the rate that was there, in the floppy controller's code; or with one of the special codes 0, or -1 when
;;   they were asked for and don't wait
SetStepRate = $E04072

;; Copies the sectors that a call has read into <LowBuffer> to where the call wants them.
CopyFromLowBuffer = $E040C4

;; Has a call that reads use <LowBuffer> when its own buffer is in memory that the DMA chip doesn't reach, and
;; <CopyFromLowBuffer> copy the sectors at the end. If there is no such buffer the call ends.
;; In: a7 = the stack, which after two return addresses has `FloppyFrame`'s arguments
;; Out: d0 = <ERROR_NO_BUFFER>, if the call ends
ReadToLowBuffer = $E040F0

;; Copies the sectors that a call writes to <LowBuffer>, and has the call use that, when its own buffer is in memory
;; that the DMA chip doesn't reach. If there is no such buffer the call ends.
;; In: a7 = the stack, which after two return addresses has `FloppyFrame`'s arguments
;; Out: d0 = <ERROR_NO_BUFFER>, if the call ends
WriteFromLowBuffer = $E04116

;; Has a call that formats or checks a track use <LowBuffer> as <ReadToLowBuffer> does, where only the first sector, the
;; list of the bad ones, is copied at the end.
;; In: a7 = the stack, which after two return addresses has `FloppyFrame`'s arguments
;; Out: d0 = <ERROR_NO_BUFFER>, if the call ends
CheckInLowBuffer = $E04136

;; Finds the buffer that a machine with memory beyond the DMA chip's reach has for it, by its cookie. Without one it
;; ends the call that needs it, and drops the return addresses of the two routines in between.
;; Out: LowBuffer = its address
FindLowBuffer = $E0415C

;; The XBIOS call `Prtblk`: prints a picture, or with <PrintJob::LINES> 0 a text of <PrintJob::COLUMNS> characters.
;; Setting <_prt_cnt> to another value than 1 ends it, as Alt and Help do.
;; Out: d0 = 0, or -1 when something in the call makes no sense or the printer doesn't answer
PrintPicture = $E0418C

;; Sends a byte to the printer or to the serial port, as <ToPrinterPort> says.
;; Out: d0 = 0, or -1 when the printer didn't answer
SendToPrinter = $E05114

;; Sends a text to the printer, up to <PRINTER_TEXT_END>.
;; Out: d0 = 0, or -1 when the printer didn't answer
SendText = $E05160

;; <hdv_init>'s routine: counts the drives that are there, and adds both A and B to <_drvbits> if there is one.
FindDrives = $E0518E

;; The XBIOS call 11, which has no debugger to talk to.
;; Out: d0 = 0
GetDebugMessage = $E05206

;; <hdv_bpb>'s routine, for the BIOS call `Getbpb`: reads a disk's first six sectors, works out the disk's parameters by
;; its boot sector, and keeps the sectors' sums, by which <CheckDisk> knows the disk. It then counts as unchanged, or as
;; maybe changed when it is write protected.
;; Out: d0 = the address of the drive's `Bpb`, or 0 after an error or for a disk that has none
GetDiskParameters = $E05210

;; <hdv_mediach>'s routine, for the BIOS call `Mediach`: whether a disk may have been changed since it was last looked
;; at. A drive that was used a moment ago can't have another disk yet.
;; Out: d0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>, or an error's code. 0 and <MAYBE_CHANGED> are only words: the high
;;   word is what the frames since the drive's last use left there
CheckMediaChange = $E05462

;; Finds out for certain whether a disk that may have been changed was: by the two serial numbers in its
;; boot sector, and the sums of its first six sectors.
;; Out: d0 = 0, <SURELY_CHANGED> or an error's code
CheckDisk = $E054CC

;; <hdv_rw>'s routine, for the BIOS call `Rwabs`: reads or writes sectors by their numbers. A buffer at address 0 only
;; marks the disk's state.
;; Out: d0 = 0, or an error's code
TransferDisk = $E0564A

;; Reads or writes sectors by their numbers: as many as are left on one side of a track at once, or one at a time
;; through the buffer at <_dskbufp> when the caller's is at an odd address, as the DMA chip only has even ones.
;; Out: d0 = 0, or an error's code
TransferSectors = $E056D2

;; The XBIOS call `Random`: a random number of 24 bits. The first comes from the time since the start.
;; Out: d0 = the number
GetRandomNumber = $E058EC

;; <hdv_boot>'s routine: reads the first sector of the disk in drive A, and finds out whether it can be started.
;; Out: d0 = 0 for a sector that can be, <BOOT_NO_DRIVE>, <BOOT_NOT_READY>, <BOOT_UNREADABLE> or <BOOT_NOT_A_PROGRAM>
LoadBootSector = $E0593C

;; The XBIOS call `Protobt`: makes a boot sector in the caller's buffer, or changes parts of the one that is there.
MakeBootSector = $E059B8

;; Adds up words.
;; Out: d0 = the sum
SumWords = $E05AAC

;; Reads a word that has its low byte first, as a boot sector's parameters have.
;; Out: d0 = the word
ReadIntelWord = $E05AD6

;; Asks <prv_lsto>'s routine whether the printer is ready, for <PrintPicture>.
;; Out: d0 = -1 when it is, or 0
GetPrinterStatus = $E05AFC

;; Gives a byte to <prv_lst>'s routine for the printer, for <PrintPicture>. The byte is on the stack twice: for that
;; routine, and for the one that a program may have put before it.
;; Out: d0 = 0 when the printer didn't answer
PrintCharacter = $E05B0E

;; Asks <prv_auxo>'s routine whether the serial port can take a byte, for <PrintPicture>.
;; Out: d0 = -1 when it can, or 0
GetSerialStatus = $E05B2A

;; Gives a byte to <prv_aux>'s routine for the serial port, for <PrintPicture>.
SendCharacter = $E05B3C

;; Does the next step of the memory test: a block of the ST's memory, and then of that which <ramtop> says a TT has
;; besides. A bar has one column for each part that is still to be tested, and each becomes a line, or an X if the part
;; is bad.
;; Out: d0 = 0 while there is more to do, and then -1
TestMemory = $E05B58

;; Ends the memory test early, and says so. It does nothing before the test or after its end.
;; Out: d0 = -1
AbortMemoryTest = $E05DA6

;; The step after the memory test's end, and the end of <AbortMemoryTest>.
;; Out: d0 = -1
IsDone = $E05DCE

;; Shows the bar of the memory test in inverse letters, with a column for each block, or 32 columns for more than 4 MB,
;; and goes back to its start.
;; Out: d0 = 0
ShowMemoryBar = $E05DD2

;; What the memory test shows first.
MemoryTestText = $E05E6A

;; What it shows before the TT's memory.
TtMemoryText = $E05E80

;; What it shows at its end.
TestCompleteText = $E05E8A

;; What comes after a size: the end of the inverse letters, and nothing behind it in the line.
KilobytesText = $E05EA4

;; What a key brings.
TestAbortedText = $E05EAC

;; The start of inverse letters.
InverseText = $E05EC7

;; Room for the size of a short bar.
SpacesText = $E05ECA

;; Shows a text on the console.
;; In: a0 = the text, which ends with 0
ShowOnConsole = $E05ED2

;; Tests a block of 128 KB, if it isn't in use, with all bits set, a bit that wanders, and all bits clear, which stay.
;; The next step has the block after it.
;; Out: d0 = 0 when the block is good or in use, and otherwise -1
TestBlock = $E05EEC

;; Shows a number on the console. Nothing calls it.
;; In: d0 = the number, below 100000
ShowNumber = $E05F8A

;; Shows a number on the console, with spaces before it for five digits.
;; In: d0 = the number, below 100000
ShowPaddedNumber = $E05F92

;; The VDI's function 5: the text screen, by the number in <ControlArray::SUBFUNCTION>. The functions 0 to 19 are in
;; <EscapeRoutines>, $65 is here, $66 is <SetTextFontOf>, and all others do nothing.
Escape = $E0603A

;; The routines of the escape functions 0 to 19, as distances from here.
EscapeRoutines = $E06058

;; The escape functions from 20 on: $65 sets the text screen's first line, $66 its font.
;; In: d0 = the function's number
EscapeByNumber = $E06080

;; The BIOS's device 5: writes a character to the screen. A control character is drawn like any other.
;; In: a7 = the stack, with the return address, the device's number and the character, words
WriteScreenRaw = $E060A6

;; The BIOS's device 2: writes a character to the screen, and acts on control characters and escape sequences.
;; In: a7 = the stack, with the return address, the device's number and the character, words
WriteScreenCharacter = $E060B2

;; Writes a character to the screen, and acts on control characters and escape sequences: what a character does depends
;; on the routine in <ConsoleState>.
;; In: d1 = the character, whose high byte doesn't count
WriteWithSequences = $E060B6

;; <ConsoleState> between two sequences: a character from the blank on is drawn, a control character acts.
;; In: d1 = the character; a4 = <TextFlags>
TakeAnyCharacter = $E060C8

;; The routines of the control characters 7 to 13, as distances from here.
ControlRoutines = $E060F0

;; Sounds the bell: Control-G.
RingScreenBell = $E060FE

;; Moves the cursor to the next column that divides by 8. In the last eight columns that is the last one.
GoToTab = $E06102

;; <ConsoleState> after ESC: the letter says what to do. The sequences are over with it but for ESC Y, b and c. Letters
;; without a meaning do nothing.
;; In: d1 = the letter; a4 = <TextFlags>
TakeEscape = $E06114

;; <ConsoleState> after ESC Y: the row and a blank's code. A row past the last is the last, up to TOS 1.02 by
;; <PlaceCursor>.
;; In: d1 = the character; a4 = <TextFlags>
TakeRow = $E0613A

;; <ConsoleState> after ESC Y and the row: the column and a blank's code. A column past the last is the last, up to TOS
;; 1.02 by <PlaceCursor>.
;; In: d1 = the character; a4 = <TextFlags>
TakeColumn = $E06154

;; ESC b: the next character has the color.
AskTextColor = $E06174

;; <ConsoleState> after ESC b: the color of the characters from here on, and a blank's code. Bits that the screen has no
;; planes for don't count.
;; In: d1 = the character; a4 = <TextFlags>
TakeTextColor = $E0617A

;; ESC c: the next character has the background's color.
AskBackColor = $E06188

;; <ConsoleState> after ESC c: the color of the background from here on, and a blank's code.
;; In: d1 = the character; a4 = <TextFlags>
TakeBackColor = $E0618E

;; ESC and what comes after `M`: the small letters `b` to `w`.
;; In: d1 = the letter, counted from `A`; a0 = <TakeAnyCharacter>
TakeSmallLetter = $E0619C

;; ESC and a letter from `A` to `M`.
;; In: d1 = the letter, counted from `A`
ActOnLetter = $E061AA

;; ESC and a letter from `b` to `w`.
;; In: d1 = the letter, counted from `b`
ActOnSmallLetter = $E061B4

;; What ESC and `A` to `M` do, as distances from here.
LetterRoutines = $E061BE

;; What ESC and `b` to `w` do, as distances from here.
SmallLetterRoutines = $E061D8

;; The escape function 1: answers with the numbers of rows and columns.
GetTextSize = $E06204

;; The escape function 17: prints the screen, with the XBIOS's `Scrdmp`.
CopyScreen = $E06226

;; The escape function 3: clears the screen and shows the cursor, however often it was hidden.
StartText = $E06230

;; The escape function 2: hides the cursor and clears the screen.
EndText = $E06236

;; ESC E: clears the screen, with the cursor in the first row and column.
ClearScreen = $E0623A

;; The escape function 4 and ESC A: moves the cursor up. In the first row it stays.
MoveUp = $E0623E

;; The escape function 5 and ESC B: moves the cursor down. In the last row it stays.
MoveDown = $E0624E

;; The escape function 6 and ESC C: moves the cursor to the right. In the last column it stays.
MoveRight = $E06262

;; The escape function 7, ESC D and Control-H: moves the cursor to the left. In the first column it stays.
MoveLeft = $E06276

;; The escape function 8 and ESC H: moves the cursor to the first row and column.
MoveHome = $E06286

;; The escape function 9 and ESC J: clears from the cursor to the end of the screen.
ClearToEnd = $E0628E

;; The escape function 10 and ESC K: clears from the cursor to the end of its row.
;; Out: d1 = the cursor's row; d2 = the last column
ClearRowToEnd = $E062A0

;; The escape function 11: moves the cursor to a row and a column, which count from 1 here.
MoveTo = $E062B2

;; The escape function 12: writes characters, which are words, with <WriteWithSequences>.
WriteWords = $E062C4

;; The escape function 13 and ESC p: draws characters with the color and the background exchanged from here on.
SetReverse = $E062E6

;; The escape function 14 and ESC q: draws characters as usual again.
ClearReverse = $E062EC

;; The escape function 15: answers with the cursor's row and column, which count from 1 here.
GetCursorPlace = $E062F2

;; The escape function 16: answers that there is a mouse.
HasMouse = $E06312

;; The escape function 18: shows the mouse's pointer, however often it was hidden. The place that the call gives doesn't
;; count.
ShowPointerNow = $E06324

;; The escape function 19: hides the mouse's pointer.
HidePointerToo = $E06330

;; ESC I: moves the cursor up. In the first row, the screen scrolls down instead.
MoveUpOrScroll = $E06336

;; ESC L: moves the cursor's row and those below it down, and clears it. The cursor goes to its first column.
InsertRow = $E06348

;; ESC M: moves the rows below the cursor's up over it, and clears the last. The cursor goes to the first column.
DeleteRow = $E0635E

;; ESC d: clears from the start of the screen up to the cursor, whose cell is cleared as well.
ClearToCursor = $E0636A

;; Undoes one <HideCursor>: the cursor is back when nothing else hides it.
;; In: a4 = <TextFlags>
ShowCursorAgain = $E06384

;; ESC e and `Cursconf`'s function 1: shows the cursor, however often it was hidden.
ShowCursorNow = $E06394

;; ESC f and `Cursconf`'s function 0: hides the cursor.
HideCursorNow = $E063AE

;; Hides the cursor once more: it takes as many calls of <ShowCursorAgain> to have it back.
;; In: a4 = <TextFlags>
HideCursor = $E063B4

;; ESC j: keeps the cursor's place for ESC k.
SaveCursor = $E063C6

;; ESC k: moves the cursor to the place that ESC j has kept, once, and without one to the first row and column.
RestoreCursor = $E063D2

;; ESC l: clears the cursor's row, and moves the cursor to its start. A hidden cursor goes to a wrong column: the number
;; of times that it is hidden.
ClearRow = $E063E6

;; ESC o: clears from the start of the cursor's row to the cursor, whose cell is cleared as well.
ClearRowToCursor = $E063F8

;; Clears a rectangle of the text screen to the background's color, with the cursor hidden meanwhile.
;; In: d0 = its first column; d1 = its first row; d2 = its last column; d3 = its last row; a4 = <TextFlags>
ClearCells = $E06404

;; ESC v: a character after the last column goes to the next row from here on.
SetWrap = $E0640E

;; ESC w: a character after the last column takes the place of the last one from here on.
ClearWrap = $E06414

;; Control-M: moves the cursor to the first column.
GoToRowStart = $E0641A

;; Control-J, K and L: moves the cursor down. In the last row, the screen scrolls up instead.
GoToNextRow = $E06424

;; Runs at each vertical blanking, and changes the cursor when its time has come. A cursor that doesn't blink is only
;; drawn if it isn't.
BlinkCursor = $E0643C

;; The XBIOS call `Cursconf`: hides and shows the text cursor, and sets how it blinks. A function above 7 does nothing.
;; In: a7 = the stack, with the return address, the function's number and its value, words
;; Out: d0 = what the functions 5 and 7 answer
SetCursor = $E0646E

;; `Cursconf`'s functions 0 to 7, as distances from here.
CursorRoutines = $E06488

;; `Cursconf`'s function 2: the cursor blinks from here on.
StartBlinking = $E06498

;; `Cursconf`'s function 3: the cursor stays from here on.
StopBlinking = $E0649E

;; `Cursconf`'s function 4: sets how many vertical blankings lie between two changes of the cursor.
SetBlinkPeriod = $E064A4

;; `Cursconf`'s function 5: answers what function 4 sets.
;; Out: d0 = the vertical blankings between two changes of the cursor
GetBlinkPeriod = $E064AC

;; `Cursconf`'s function 6: sets <CursorDelay>.
SetCursorDelay = $E064B4

;; `Cursconf`'s function 7: answers what function 6 sets.
;; Out: d0 = <CursorDelay>
GetCursorDelay = $E064BE

;; Draws a character at the cursor's place, and moves the cursor on. After the last column it stays there, or with
;; <TextFlag::WRAPS> goes to the next row, for which the screen scrolls up at its end. A character that the font hasn't
;; got does nothing.
;; In: d1 = the character, a word
DrawScreenCharacter = $E064C6

;; Draws a character of the text screen with the blitter: byte by byte in each plane, as the font has a byte for each
;; line. The blitter moves the byte to the right half of its word or to the left one.
;; In: d6 = the character's color; d7 = the background's color; a0 = the character's first byte; a1 = its address on the
;;   screen; a4 = <TextFlags>
BlitCharacter = $E06594

;; For the place of the source's byte and of the target's, right halves being 1, the bits to write.
CharacterMasks = $E06602

;; For the same, <BlitterSourceStep>. Each line has one word, so it isn't used but for its sign.
CharacterSteps = $E0660A

;; For the same, the value for <BlitterControl> and <BlitterSkew>: the blitter keeps the bus, and moves the source by 8
;; bits when the halves differ.
CharacterSkews = $E06612

;; For the plane's bits of the color and of the background, the value for <BlitterInput> and <BlitterRule>.
CharacterRules = $E0661A

;; Moves the rows of the text screen from the one after a row on up by one, and clears the last.
;; In: d1 = the row that goes away; a4 = <TextFlags>
ScrollUp = $E06622

;; <ScrollUp> with the blitter: each row of text is one of its lines.
;; In: d1 = the row that goes away; a4 = <TextFlags>
BlitRowsUp = $E06628

;; Moves the rows of the text screen from a row on down by one, and clears that row.
;; In: d1 = the row to clear; a4 = <TextFlags>
ScrollDown = $E06684

;; <ScrollDown> with the blitter, which goes from the end of the screen to its start.
;; In: d1 = the row to clear; a4 = <TextFlags>
BlitRowsDown = $E0668A

;; For a rectangle of characters, the bits to write: those of the last word in the high word, and those of the first in
;; the low word. The number of a mask has 4 for an odd first column, 2 for an odd last one, and 1 for more than one
;; word.
CellMasks = $E066E2

;; Clears a rectangle of the text screen to the background's color.
;; In: d0 = its first column; d1 = its first row; d2 = its last column; d3 = its last row; a4 = <TextFlags>
ClearCellsBetween = $E06702

;; <ClearCellsBetween> with the blitter.
;; In: d0 = the first column; d1 = the first row; d2 = the last column; d3 = the last row; a4 = <TextFlags>
BlitClearCells = $E06708

;; The address of a character's cell on the screen.
;; In: d0 = the column, which is made the last one when it is larger; d1 = the row, in the same way; a4 = <TextFlags>
;; Out: d0 = the column; d1 = the row; a1 = the address
GetCellAddress = $E06794

;; Moves the cursor.
;; In: d0 = the column, which is made the last one when it is larger; d1 = the row, in the same way; a4 = <TextFlags>
PlaceCursor = $E067CC

;; Inverts a character's cell on the screen, which draws the cursor or takes it away.
;; In: a1 = the cell's address; a4 = <TextFlags>
InvertCell = $E067EE

;; The escape function $66: takes another font for the text screen. The first long of the call's words is its header's
;; address.
SetTextFontOf = $E06812

;; Has the text screen use a font, and counts the rows and columns that it then has. The characters must be 8 pixels
;; wide.
;; In: a0 = the font's header
SetTextFont = $E06818

;; The VDI, which GEMDOS's trap #2 comes to. It keeps the addresses of the call's five arrays, copies the points, as the
;; call changes them, and runs the call.
;; In: d1 = the address of five longs: the addresses of the control array, the words given, the points given, the words
;;   answered and the points answered
;; Out: d0 = <AnswersSizes>
VdiTrap = $E0686E

;; The line-A routines: the processor comes here for an instruction whose first hexadecimal digit is $A. The last three
;; digits are the routine's number, and one above 15 does nothing.
;; In: a7 = the exception's stack: the status register, and the address of the instruction
;; Out: d0-d2, a0-a2 = as the routine leaves them
LineATrap = $E068E4

;; The line-A routine 0: answers with the addresses of the variables, fonts and routines.
;; Out: d0 = the address of <ScreenPlanes>, from which the documents count the variables; a0 = the same; a1 =
;;   <LineAFonts>; a2 = <LineARoutines>
GetLineA = $E0690C

;; The line-A routines 0 to 15.
LineARoutines = $E06922

;; The headers of the three fonts, and 0 after them.
LineAFonts = $E06962

;; <FillAbort> for the VDI's own contour fill: goes on.
;; Out: d0 = 0
NeverAbort = $E06972

;; The root of the sum of two squares, rounded down: the length of a line by what it spans across and down. The root
;; lies between a power of 2 and its double, and halving the space between the two finds it.
;; In: a7 = the stack, with the return address and the two numbers, words
;; Out: d0 = the length in its low word
;; Uses: d1-d4
GetDistance = $E06976

;; The line-A routine 6: fills one line of a polygon. It finds the columns where the polygon's edges cross the line,
;; sorts them, and fills between the first and the second, the third and the fourth, and so on. An edge counts from its
;; upper end on, but not at its lower end.
;; In: CallControl, PointInput = the number of edges, and the corners, of which the last is the first one again; Y1 =
;;   the line; Clips = whether to draw only from <ClipLeft> to <ClipRight>. How to draw is as for <DrawRow>
;; Uses: d0-d7, a0-a5
DrawPolygonRow = $E069D8

;; Sorts numbers, with their sign, from the smallest to the largest.
;; In: d0 = how many; a0 = their address
;; Out: a1 = their address, when there are at least two
;; Uses: d0-d2, a0
SortWords = $E06ADE

;; Multiplies two numbers and divides the product by a third, rounded to the nearest whole number. With a negative
;; product the result may come out 1 too near to 0: unless its whole part is 0, its rest is taken 1 too small, so that
;; one of just half the divisor or a bit more isn't rounded.
;; In: a7 = the stack, with the return address and the three numbers, words
;; Out: d0 = the result in its low word
;; Uses: d1-d2
Scale = $E06B00

;; The place of a pixel on the screen.
;; In: d0 = its column; d1 = its line
;; Out: d0 = its number in the word, from the left; d1 = the distance of its word in plane 0 from the screen's start, in
;;   bytes
GetPixelPlace = $E06B32

;; For 1 to 4 planes and on: how many bits to the right the column of a word goes to give its distance, 1 byte for 8
;; pixels in each plane.
ColumnShifts = $E06B5C

;; The line-A routine 3: draws a line with the pattern in <LineMask>, which is then turned so that the next line goes on
;; with it. Vertical lines go to the routine in <DrawLineRoutine>, horizontal ones to <DrawMaskedRow>, and all others to
;; <DrawSlope>.
;; In: X1, Y1, X2, Y2 = the line's ends; LineMask = the pattern; IsLastLine = 0 to leave out the last pixel with
;;   <WriteModes::INVERT>, or by a fault the first one of a sloping line to the left; WriteMode = how to draw, in the
;;   color from <ColorBit0> on
;; Uses: d0-d7, a0-a5
DrawLine = $E06B64

;; Draws a vertical line with the blitter, whose halftone words have a bit of the pattern each: all set or all clear.
;; In: d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a3, a5
BlitVerticalLine = $E06B84

;; Draws a horizontal line with <LineMask>, which starts with its first pixel at a word's start, and not at the line's.
;; In: d0 = <WriteModes::INVERT>; d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a5
DrawMaskedRow = $E06C58

;; Draws a line that is not horizontal, pixel by pixel, on a screen of up to eight planes. One of eight loops does it,
;; by <WriteMode> and by whether the line goes further across or down. They call a small routine on the stack that sets
;; a pixel to the color.
;; In: d0 = <WriteModes::INVERT>; d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a5
DrawSlope = $E06C98

;; For each `WriteModes` with lines that go further down, and then for each with the others: the end of the loop's
;; instructions for each plane, and the loop, each as the distance from its own place.
SlopeLoops = $E06D4C

;; Writes a routine that sets a pixel to the color: <PixelInstructions> for each plane, and the jump.
;; In: d3 = the number of planes; a2 = the room for it; a4 = <ScreenPlanes>
;; Uses: d0-d3, a0-a1
MakePixelRoutine = $E06D6C

;; The parts of the routine that <MakePixelRoutine> writes: what clears a pixel in a plane, what sets it, and what ends
;; the routine.
PixelInstructions = $E06D92

;; Draws a line that goes further down, with the pattern's set bits in the color and the others in the background's.
;; In: d0 = the word without the pixel's bit; d1 = the pixel's bit; d2 = the pattern; d3 = the bytes to the plane's next
;;   word; d4 = what decides on a step to the side; d5 = what is added to it after a pixel without one; d6 = what is
;;   added after a pixel with one; d7 = the number of pixels less 1; a0 = the pixel's word in plane 0; a1 = the bytes to
;;   the next line; a2 = <MakePixelRoutine>'s routine; a3 = `SteepReplace::Step`; a4 = the last instructions before it,
;;   one for each plane
;; Uses: d0-d2, d4, d7, a0, a5
SteepReplace = $E06D98

;; As <SteepTransparent>, with the pattern's clear bits in the color.
SteepReverse = $E06DD2

;; Draws a line that goes further down, with the pattern's set bits in the color, where the others change nothing. It is
;; given what <SteepReplace> is, but for A4.
SteepTransparent = $E06DD4

;; Draws a line that goes further down, where the pattern's set bits invert all planes. It is given what <SteepReplace>
;; is, but for D0 and A2.
SteepInvert = $E06DFA

;; Draws a line that goes further across or as far, with the pattern's set bits in the color and the others in the
;; background's. It is given what <SteepReplace> is.
FlatReplace = $E06E2E

;; As <FlatTransparent>, with the pattern's clear bits in the color.
FlatReverse = $E06E68

;; Draws a line that goes further across or as far, with the pattern's set bits in the color, where the others change
;; nothing. It is given what <SteepReplace> is, but for A4.
FlatTransparent = $E06E6A

;; Draws a line that goes further across or as far, where the pattern's set bits invert all planes. It is given what
;; <SteepReplace> is, but for D0 and A2.
FlatInvert = $E06E90

;; <BlitterInput> and <BlitterRule> for each `WriteModes`: for a plane whose bit of the color is clear, and for one
;; where it is set.
HalftoneRules = $E06EC4

;; For each pixel of a word, the bits from it to the word's right end, and at last none. The word after a pixel's has
;; the bits to its right.
PixelsFrom = $E06ED4

;; The line-A routine 4: draws a horizontal line with the pattern at <PatternPlace>.
;; In: X1, Y1, X2 = the line, from left to right; PatternMask = the bits of the line's number that choose the pattern's
;;   word; PatternPlanes = whether each plane has words of its own; WriteMode = how to draw, in the color from
;;   <ColorBit0> on
;; Uses: d0-d7, a0-a5
DrawRow = $E06EF6

;; <DrawRow> with the line in registers.
;; In: d4 = the first column; d5 = the line; d6 = the last column; a4 = <ScreenPlanes>
DrawPatternRow = $E06F02

;; <DrawRow> with a pattern word's address.
;; In: d0 = the bytes from there to the next plane's word, or 0; d4 = the first column; d5 = the line; d6 = the last
;;   column; a0 = the pattern word's address; a4 = <ScreenPlanes>
DrawWordRow = $E06F1A

;; <DrawRow> with the blitter, which has the pattern's word as its first halftone word.
;; In: d0 = the bytes to the next plane's pattern word, or 0; d1 = the first word's number; d2 = the number of words
;;   less 1; d4 = the bits to draw in the first; d5 = the line; d6 = the bits to draw in the last; a0 = the pattern
;;   word's address; a4 = <ScreenPlanes>
;; Uses: d1-d7, a0-a5
BlitRow = $E06F42

;; Tells which of the keyboard's shift keys are down.
;; Out: d0 = the lowest four bits of <ShiftKeys> in its low word
AskShiftKeys = $E06FBE

;; The VDI's function 3: clears the screen. From TOS 1.04 on it keeps D0.
;; Uses: d0-d2, a0-a2
ClearPicture = $E06FCA

;; Takes the timer and the mouse for the VDI, hides the text cursor and clears the screen.
TakeScreen = $E06FFA

;; The VDI's function 118: takes a program's routine for each tick of the timer, and answers with the one before it and
;; with the milliseconds from a tick to the next.
ExchangeTimerRoutine = $E0702E

;; Gives the screen the resolution that a program opens its workstation with, and the colors that go with it. A
;; monochrome monitor keeps its own resolution.
;; In: IntegerInput = the device's number: 1 for the resolution as it is, 3 for the middle one, and any other for the
;;   low one
;; Out: d0 = the resolution that the screen has now, from 1 on
;; Uses: d1-d2, a0-a2
SetScreenMode = $E0705E

;; The colors of the middle resolution, which the high one gets too: white, red, green and black.
FourColors = $E070EC

;; The colors of the low resolution.
SixteenColors = $E070F4

;; The timer's routine: calls <UserTimer>, and goes on to the routine that was there before.
VdiTimer = $E07114

;; Gives back the timer and the mouse, clears the screen and shows the text cursor.
GiveBackScreen = $E0712C

;; What the VDI asks for the valuator, which there isn't one of: always answers the same. A fault of TOS 1.02: D0 stays
;; as it was.
;; Out: d0 = 1, but not in TOS 1.02; InputCharacter = 1
AskValuator = $E0714A

;; Asks whether the mouse has moved, a button has changed, pressed or let go, or a key was pressed. A button's answer is
;; $20 for the left one and $21 for the right one.
;; Out: d0 = 0 for nothing, 1 for a button's change or a key, 2 for a movement, and 3 for both; Y1 = the pointer's
;;   place, with <X1>; InputCharacter = the button or key
;; Uses: d1-d2, a0-a2
AskLocator = $E07156

;; Asks whether a key was pressed.
;; Out: d0 = 0 for none, or 1; InputCharacter = the key: its number in the high byte, and its character
;; Uses: d1-d2, a0-a2
AskKeyboard = $E071A4

;; Has the mouse move the pointer: sets the routines that programs can exchange, the pointer's form,
;; <DrawPointerAtBlanking> as the first routine of the vertical blankings, and <FollowMouse> with <PointerParameters> as
;; the mouse's routine.
;; Uses: d0-d2, a0-a2
StartMouse = $E071D2

;; Takes the pointer out of the vertical blankings, and switches the mouse off.
;; Uses: d0-d2, a0-a2
StopMouse = $E07258

;; Prepares the screen for text in the resolution that it has, and clears it. The high resolution gets the font of 16
;; lines, and the others that of 8.
;; Uses: d0-d7, a0-a5
StartScreenText = $E07270

;; Prepares the VDI's lowest part to draw, with the blitter or without it.
;; In: d0 = what <SetBlitterUse> takes
StartDrawing = $E072FA

;; Sets the variables about the screen by its resolution.
;; In: d0 = the resolution, 0 to 2
;; Uses: d0, d1, a0
SetScreenShape = $E07314

;; For each resolution the planes, the bytes of a line, the lines and the pixels of a line.
ScreenShapes = $E0733A

;; Has the VDI draw with the blitter or without it: chooses the ten routines from <DrawCharacterRoutine> on.
;; In: d0 = its bit 0 set for the blitter
;; Uses: d0, a0-a1
SetBlitterUse = $E07352

;; Tells whether the VDI draws with the blitter.
;; Out: d0 = <UsesBlitter>
GetBlitterUse = $E0737A

;; The routines that use the blitter, in the order of the variables from <DrawCharacterRoutine> on.
WithBlitter = $E07382

;; The routines that do without it.
WithoutBlitter = $E073AA

;; Runs a VDI call: finds the workstation, copies its settings to the line-A variables, and calls the function. A handle
;; or a function that doesn't exist does nothing, but for the numbers of answers, which are 0.
RunVdi = $E073D2

;; The sine of an angle, times <WHOLE>, from a table for each degree from 0 to 90. Between two degrees it is as far
;; between their sines.
;; In: a7 = the stack, with the return address and the angle in tenths of a degree, from 0 on, a word
;; Out: d0 = the sine
GetSine = $E07542

;; The cosine of an angle, times <WHOLE>: the sine of the angle and 90 degrees.
;; In: a7 = the stack, with the return address and the angle in tenths of a degree, from 0 to <ANGLE_360>, a word
;; Out: d0 = the cosine
GetCosine = $E07624

;; The VDI's function 15, `vsl_type`: sets the pattern of lines, 1 to 6 for one of the VDI's and 7 for the program's
;; own.
SetLineStyle = $E0764E

;; The VDI's function 16, `vsl_width`: sets how wide lines are, which is an odd number of pixels up to <ThickestLine>.
SetLineWidth = $E07698

;; The VDI's function 108, `vsl_ends`: sets how lines start and end, `LineEnd`.
SetLineEnds = $E076F8

;; The VDI's function 17, `vsl_color`: sets the color of lines.
SetLineColor = $E07754

;; The VDI's function 19, `vsm_height`: sets how high markers are, which is a multiple of the smallest one's height. It
;; keeps the height that was asked for, within the limits, and answers with the size that markers get.
SetMarkerHeight = $E077A4

;; The VDI's function 18, `vsm_type`: sets the marker, 1 to 6: a point, a plus sign, a star, a square, a cross or a
;; diamond. Others get the star.
SetMarkerKind = $E07830

;; The VDI's function 20, `vsm_color`: sets the color of markers.
SetMarkerColor = $E07880

;; The VDI's function 23, `vsf_interior`: sets what to fill with, `FillKind`.
SetFillKind = $E078D6

;; The VDI's function 24, `vsf_style`: sets the number of the pattern, 1 to 24, or of the hatching, 1 to 12.
SetFillPattern = $E07922

;; The VDI's function 25, `vsf_color`: sets the color to fill with.
SetFillColor = $E0798A

;; The VDI's function 28, `vrq_locator` and `vsm_locator`: puts the pointer at a place, and asks for its place. When
;; asked to wait, it shows the pointer and waits for a button's change or a key. Otherwise it answers with whatever is
;; there: the number of points answered says whether the mouse has moved, and that of words whether a button has changed
;; or a key was pressed.
GetLocator = $E079DA

;; The VDI's function 122, `v_show_c`: shows the mouse's pointer. When asked to by a word of 0, it does so however often
;; the pointer was hidden.
ShowPointerCall = $E07AF6

;; The VDI's function 123, `v_hide_c`: hides the mouse's pointer.
HidePointerCall = $E07B1E

;; The VDI's function 29, `vrq_valuator` and `vsm_valuator`: does nothing, as there is no valuator.
GetValuator = $E07B2C

;; The VDI's function 30, `vrq_choice` and `vsm_choice`: asks for the choice device, which there isn't one of. Because
;; of <AskValuator>, the answer is always 1. In TOS 1.02 <AskValuator> doesn't set D0, so the call may wait for ever or
;; answer what D0 had.
GetChoice = $E07B34

;; The VDI's function 31, `vrq_string` and `vsm_string`: reads characters from the keyboard. When asked to wait, it does
;; so up to Control-M or as many characters as the call allows, and otherwise it takes the ones that are there. With a
;; number below 0, the answer has the keys' numbers in the words' high bytes, and Control-M doesn't end the wait, as its
;; word is compared whole.
GetText = $E07BBE

;; The VDI's function 128, `vq_key_s`: tells which of the keyboard's shift keys are down.
GetShiftKeysCall = $E07C9E

;; The VDI's function 32, `vswr_mode`: sets how to draw, `WriteModes` and 1.
SetWriteMode = $E07CC2

;; The VDI's function 33, `vsin_mode`: sets how an input device answers, `InputMode` and 1. The device is 1 for the
;; locator, 2 for the valuator, 3 for the choice device and 4 for the keyboard.
SetInputMode = $E07D1C

;; The VDI's function 115, `vqin_mode`: tells how an input device answers. The answer is `InputMode`, one less than what
;; `vsin_mode` was given.
GetInputMode = $E07D88

;; The VDI's function 104, `vsf_perimeter`: sets whether filled shapes get an outline.
SetFillOutline = $E07DEC

;; The VDI's function 113, `vsl_udsty`: sets the program's own pattern for lines.
SetOwnLineStyle = $E07E32

;; The VDI's function 129, `vs_clip`: sets the rectangle to draw in, cut to the screen, or that there is none.
SetClip = $E07E4A

;; Changes two corners of a rectangle, so that they are the left one and the right one, and orders their lines.
;; In: a7 = the stack, with the return address, the corners' address, a long, and 1 to have the upper line first or 0 to
;;   have the lower one first, a word
OrderCorners = $E07EEE

;; The VDI's function 109, `vro_cpyfm`: copies a rectangle of a form to another one, with a rule for each pair of
;; pixels.
CopyForm = $E07F3A

;; The VDI's function 121, `vrt_cpyfm`: copies a rectangle of a form of one plane to one with more, with colors for its
;; pixels.
CopyFormInColors = $E07F6C

;; The VDI's function 114, `vr_recfl`: fills a rectangle.
FillRectangle = $E07FA4

;; The VDI's function 1, `v_opnwk`: prepares the screen and the tables about it for the resolution, and opens the first
;; workstation. The number of the device says the resolution, see <SetScreenMode>.
OpenScreen = $E08024

;; The VDI's function 102, `vq_extnd`: answers what `v_opnwk` does, or when asked with a word that isn't 0, what else
;; there is to know about the screen.
GetDetails = $E08258

;; The VDI's function 2, `v_clswk`: closes the screen, and all workstations but the first.
CloseScreen = $E08320

;; The VDI's function 6, `v_pline`: draws lines from each point to the next. Lines of one pixel can have a pattern, and
;; wider ones are filled shapes.
DrawLines = $E08368

;; The VDI's function 7, `v_pmarker`: draws a marker at each point, with the lines from <MarkerLists>. The settings for
;; lines are changed meanwhile.
DrawMarkers = $E08402

;; The VDI's function 9, `v_fillarea`: fills a polygon.
FillPolygonCall = $E08548

;; The VDI's function 11: draws one of ten shapes, by the number in <ControlArray::SUBFUNCTION>.
DrawShape = $E08554

;; The VDI's function 35, `vql_attributes`: tells the style, the color and how to draw, and as a point the width.
GetLineSettings = $E08704

;; The VDI's function 36, `vqm_attributes`: tells the kind, the color and how to draw, and as a point the height. The
;; kind is 1 less than what `vsm_type` was given.
GetMarkerSettings = $E08760

;; The VDI's function 37, `vqf_attributes`: tells the kind, the color, the pattern, how to draw and whether there is an
;; outline.
GetFillSettings = $E087C0

;; Draws lines of one pixel from each point to the next, with <LineMask> and the color in <ColorBit0> and on.
;; In: CallControl, PointInput = the number of points and the points
DrawPolyline = $E08812

;; Cuts a line to the rectangle to draw in. As long as an end is outside, it goes to where the line crosses one of the
;; edges that it is beyond.
;; In: X1, Y1, X2, Y2 = the line's ends
;; Out: d0 = 1, or 0 when no part of the line is inside; X1, Y1, X2, Y2 = the ends of the part
ClipLine = $E0889C

;; Tells beyond which edges of the rectangle to draw in a point is.
;; In: a7 = the stack, with the return address, the column and the line, words
;; Out: d0 = bit 0 for the left edge, bit 1 for the right one, bit 2 for the upper one and bit 3 for the lower one, set
;;   when the point is beyond it
FindSides = $E08A18

;; Fills a polygon, line by line from its lowest one up, but for its uppermost line, and draws its outline if that is
;; set. The room for the points must have a place for one more, the first again.
;; In: CallControl, PointInput = the number of points and the points
FillPolygon = $E08A70

;; Draws a rectangle with round corners as a polygon of 20 points, filled or not. Each corner has five points, at 0,
;; 22.5, 45, 67.5 and 90 degrees of an ellipse.
;; In: a5 = the address in <PointInput>, of two corners of the rectangle
DrawRoundedBox = $E08BF8

;; `v_arc` and `v_pieslice`: draws an arc of a circle, or fills it with the two lines to the center. The radius is in
;; the fourth point, and the angles are the words given, counterclockwise from the right.
DrawCircleArc = $E08FA2

;; Chooses the number of straight pieces for an arc: a quarter of the larger radius, from 32 to 128. Its angle doesn't
;; count.
;; In: RadiusX, RadiusY = the radii
;; Out: ArcSteps = the number
SetArcSteps = $E09028

;; `v_ellarc` and `v_ellpie`: draws an arc of an ellipse, or fills it with the two lines to the center. The radii are
;; the second point.
DrawEllipseArc = $E09088

;; Draws an arc's line, or fills it: an arc on its own, a slice with its center as another corner, or a whole circle or
;; ellipse. One that is outside the rectangle to draw in is left out.
;; In: CenterX, CenterY, RadiusX, RadiusY, ArcStart, ArcSpan, ArcEnd, ArcSteps = the arc
DrawArc = $E09112

;; Writes a point of an arc among the points.
;; In: a7 = the stack, with the return address and the point's place as the number of its first word, a word; ArcAngle =
;;   its angle
MakeArcPoint = $E09288

;; Sets the workstation's pattern to fill with, by <Workstation::FILL_KIND> and <Workstation::FILL_INDEX>. The patterns
;; and hatchings are in two tables each, with the mask for a line's number before the first pattern.
ChoosePattern = $E0931A

;; Prepares <RoundHalves> for a wide line: how far a circle as wide as the line reaches to the side on each line from
;; its middle on.
MakeRoundEnd = $E093F8

;; Draws lines of more than one pixel from each point to the next: each is a filled rectangle, with a circle at the
;; points between two lines, and at the first and last point when the end isn't <LineEnd::SQUARE>.
;; In: CallControl, PointInput = the number of points and the points
DrawWideLines = $E09512

;; Finds the point of a wide line's round end that is in a direction from its middle. The two words of the direction
;; become the point's distance from the middle.
;; In: a7 = the stack, with the return address, and the addresses of the direction's two parts, across and down, longs
FitToRoundEnd = $E096FC

;; Gives a distance the signs that it has in a quarter of the circle. As it changes each sign or leaves it, it also
;; takes them away.
;; In: a7 = the stack, with the return address, the quarter from 1 to 4, the parts across and down, words, and the
;;   addresses for the two answers, longs
TurnToQuarter = $E0983C

;; Draws a circle as wide as a wide line, with horizontal lines from the middle on up and down.
;; In: a7 = the stack, with the return address, the column and the line of the middle, words
DrawRoundEnd = $E098B2

;; Has shapes filled for a wide line or an arrow: solid, with the lines' color, and with an outline, whose lines have no
;; special ends. <RestoreFillSettings> undoes it, but for <PatternPlace>, <PatternMask>, <PatternPlanes> and <LineMask>,
;; which the next call sets anyway.
KeepFillSettings = $E099BA

;; Undoes <KeepFillSettings>.
RestoreFillSettings = $E09A26

;; Draws the arrows at the first and the last point of a line, and moves these points to where the arrows start.
;; In: CallControl, PointInput = the number of points and the points
DrawArrows = $E09A5E

;; Draws an arrow whose point is an end of a line. It is 8 pixels long for a thin line, and else three times as long as
;; the line is wide, less 1, and as wide as it is long. When no point of the line is that far away, it isn't drawn.
;; In: a7 = the stack, with the return address, the address of the end's point, a long, and the words from there to the
;;   next point, 2 or -2, a word
DrawArrow = $E09AFA

;; Sets the settings of <CurrentWorkstation> as the call that opens it asks for, and answers with <DeviceTable> and
;; <DeviceSizes>. The words are the device's number, the lines' style and color, the marker and its color, the typeface,
;; which doesn't count here, the text's color, what to fill with, its pattern and color, and which way the coordinates
;; count.
SetDefaults = $E09D66

;; The VDI's function 100, `v_opnvwk`: opens a workstation on the screen that the first one has. The handle is 0 when
;; there isn't enough memory.
OpenWorkstation = $E09F76

;; The VDI's function 101, `v_clsvwk`: closes a workstation and gives back its memory. The first one stays.
CloseWorkstation = $E0A008

;; The VDI's function 112, `vsf_udpat`: sets the program's own pattern to fill with: 16 words for all planes, or 16 for
;; each plane. With another number of words it does nothing.
SetOwnPattern = $E0A05E

;; The VDI's function 8, `v_gtext`: draws text. <DrawFastText> does it when the font's characters are 8 pixels wide and
;; the text has no effects, isn't turned or scaled and starts at its place, and otherwise each character goes through
;; <DrawCharacter>. <DrawJustified> comes here too, with its text's room for blanks and letters set.
DrawTextCall = $E0A0BA

;; Goes through the fonts in <FontLists>: finds the one to start with, the smallest and the largest size, and the number
;; of sizes and typefaces, and brings each font's words into the processor's order.
StartFonts = $E0A7D0

;; The VDI's function 12, `vst_height`: sets the height of the text, from the base line to the top of the cell. It takes
;; the largest font of the typeface that isn't higher, or the first one, and makes the size that was asked for from it.
SetTextHeight = $E0A904

;; Copies a typeface's name.
;; In: a7 = the stack, with the return address, and the addresses to copy from and to, longs
CopyName = $E0AA22

;; Makes <Workstation::SCALED_FONT> from the workstation's font and <ScaleStep>, and has the workstation use it. The
;; size in points is always written as twice the font's, which is only right when the text's size is doubled.
;; Out: CurrentFont = the new header
MakeScaledHeader = $E0AA4A

;; The VDI's function 107, `vst_point`: sets the size of the text in points. It takes the largest font of the typeface
;; that isn't larger, or the first one, or one at twice its size when that comes nearer.
SetTextPoints = $E0AB9A

;; The VDI's function 106, `vst_effects`: sets the effects of the text, `TextEffect`.
SetTextEffects = $E0ACE0

;; The VDI's function 39, `vst_alignment`: sets where a text's place is on it: across it `TextAlign`, and down it 0 for
;; the base line, 1 for the top of the small letters, 2 for that of the high ones, 3 for the bottom of the cell, 4 for
;; the lowest part of a letter, and 5 for the top of the cell.
SetTextAlignment = $E0AD14

;; The VDI's function 13, `vst_rotation`: sets the angle of the text, rounded to a multiple of 90 degrees. From 315
;; degrees on it becomes 360 and not 0, which <DrawTextCall> has no place for: the text comes out where the last one
;; ended.
SetTextAngle = $E0AD70

;; The VDI's function 21, `vst_font`: sets the typeface, and with it the size as before. One that there isn't becomes
;; the VDI's own. With coordinates that count from the bottom, <SetTextHeight> takes the size as a line of the screen,
;; and a wrong one comes out.
SetTypeface = $E0ADAA

;; The VDI's function 22, `vst_color`: sets the color of text.
SetTextColor = $E0AE8E

;; The VDI's function 38, `vqt_attributes`: tells the typeface, the color, the angle, the alignment and how to draw, and
;; as points the sizes of characters and cells. The last word is `WriteModes`, one less than what `vswr_mode` was given,
;; unlike in the functions 35 to 37.
GetTextSettings = $E0AEDE

;; The VDI's function 116, `vqt_extent`: tells the four corners of the box that a text needs, counterclockwise from the
;; left lower one of the text, with the coordinates counted from the box's corner upwards.
;; Out: TextLength, TextLines = the text's length and its lines
GetTextExtent = $E0AF58

;; The VDI's function 117, `vqt_width`: tells the width of a character's cell, and how far it moves to the left and to
;; the right. A character that the font hasn't got is answered with -1.
GetCharacterWidth = $E0B114

;; The VDI's function 130, `vqt_name`: tells the number of the typeface at a place in <FontLists>, from 1 on, and its
;; name, a word for each character. Past the last one it is the VDI's own.
GetTypefaceName = $E0B1EC

;; The VDI's function 131, `vqt_fontinfo`: tells the font's first and last character, the widest cell, the distances of
;; the lines from the base line, and what the effects add.
GetFontDistances = $E0B27C

;; `v_justified`: draws a text that is as long as asked for. The words say whether the blanks and whether the characters
;; may be made wider or narrower, and the text follows them.
DrawJustified = $E0B30A

;; The VDI's function 119, `vst_load_fonts`: takes the fonts that GDOS or the program has loaded, with the room for
;; effects that they need, and answers with the number of typefaces. The workstation keeps the first ones that it gets:
;; another call does nothing, and answers 0.
LoadFonts = $E0B626

;; The VDI's function 120, `vst_unload_fonts`: forgets the fonts that were loaded, and goes back to the VDI's own room
;; for effects.
UnloadFonts = $E0B6BA

;; How far the second buffer is from the start of <TextRoom>, in bytes.
SecondTextRoom = $E0B6EE

;; <ScaleStep> for a change of size, and <ScalesUp>. For a larger size it is what is added as a fraction of the size
;; from which it is made, and for a smaller one the new size as such a fraction, in 65536ths.
;; In: a7 = the stack, with the return address, the size that there is and the size that is wanted, words
;; Out: d0 = the step, or <DOUBLE_SIZE> for twice the size or more; ScalesUp = whether text is made larger
GetScaleStep = $E0B6F0

;; Scales a length by <ScaleStep>. It becomes at least 1, unless it is 0.
;; In: a7 = the stack, with the return address and the length, a word
;; Out: d0 = the length
ScaleLength = $E0B722

;; Draws a character, the one at <SourceX> and <SourceY> in the font's picture. The line-A routine 8 is this one too.
;; In: SourceX and the variables after it, WriteMode, Clips and the four after it, ScreenPlanes = the character, how to
;;   draw it, and where; ScaleSum = $8000 before the first character of scaled text
;; Out: TextX, TextY = the next character's place; ScaleSum = the next character's
;; Uses: d0-d7, a0-a4
DrawCharacter = $E0B774

;; <DrawCharacter> with the blitter.
;; In: a6 = <ScreenPlanes>; a7 = the stack, with A5, A6 and <DrawCharacter>'s return address
BlitText = $E0B786

;; For 1 to 4 planes: the bytes from a word on the screen to the next of the same plane. There is no screen with 3.
PlaneSteps = $E0BCFE

;; The last run of <BlitText>, onto the screen.
;; In: a0 = the source's word with the start of the last line; a4 = <BlitText>'s frame, `TextJob`; a5 =
;;   <BlitterControl>; a6 = <ScreenPlanes>; d0 = the first column in the source; d3 = the width less 1; d4 = the last
;;   column; d7 = the lines less 1
BlitToScreen = $E0BD02

;; <ColumnShifts> again.
TextColumnShifts = $E0BDDE

;; <BlitToScreen> for a character that nothing is cut off from. It takes what <BlitToScreen> does.
BlitUncut = $E0BDE6

;; For 0 to 16 pixels, a word with so many bits set, from the left.
FirstPixels = $E0BE70

;; Copies a rectangle of pixels from a character's picture or a buffer, from the last line up, and slants it on the way.
;; In: a0 = the source's word with the start of the last line; a1 = the target's; a4 = `TextJob`, with the lines,
;;   distances and colors; a5 = <BlitterControl>; d0 = the source's first column; d4 = its last; d2 = the target's first
;;   column; d6 = its last
;; Uses: d0-d7, a0, a1
BlitPicture = $E0BE92

;; The control word and skew for <BlitPicture>. The first two are for when the source and the target have different
;; numbers of words, and the second and fourth for pixels that move to the left.
TextControls = $E0BFAC

;; Copies lines to each of the planes, each time from the same source. It starts at `BlitPlanes::Count`.
;; In: a0 = the source; a1 = the target; a4 = `TextJob`; a5 = <BlitterControl>; d2 = the background's color; d3 = the
;;   text's color; d4 = the lines; d5 = the planes; d7 = the control word
;; Uses: d2, d3, d5, d6, a1
BlitPlanes = $E0BFB4

;; The rules for text (`LogicRules`), four for each way to draw: for the plane's bits of the text's color and the
;; background's 0 and 0, 0 and 1, 1 and 0, and 1 and 1. After the four of `WriteModes`, from <LOGIC_MODES> on, come the
;; 16 rules themselves.
TextRules = $E0BFE2

;; Copies the character in groups of lines and moves each group by a pixel more to the right than the one below it. A
;; line ends a group when the bit for it in <TextJob::SKEW_MASK> is set.
;; In: a0 = the source; a1 = the target; a4 = `TextJob`; a5 = <BlitterControl>, set for the last line; d7 = the control
;;   word
;; Uses: d0-d7, a0, a1
SkewText = $E0C054

;; Has <SkewText>'s next group start a pixel further to the right, for a source of one word a line. The masks move by a
;; pixel, with which the target can get a word more at the end or one less at the start.
;; In: d0 = the masks; d7 = the control word; a1 = the target; a4 = `TextJob`; a5 = <BlitterControl>
;; Out: d0, d7, a1 = the same for the next group
;; Uses: d6
SkewNarrow = $E0C0AE

;; <SkewNarrow> for a source of two words a line, whose last column is further left in its word than its first when the
;; target has more than one word. Its sides may each be in the target's one word or in two. It takes and leaves what
;; <SkewNarrow> does.
;; Uses: d6
SkewTwoWords = $E0C10A

;; <SkewNarrow> for a target of more than one word and a source of more than two, whose last column is further left in
;; its word than its first. It takes and leaves what <SkewNarrow> does.
;; Uses: d6
SkewWideOver = $E0C166

;; <SkewWideOver> for a source of two words or more whose last column isn't further left in its word than its first. It
;; takes and leaves what <SkewWideOver> does.
;; Uses: d6
SkewWide = $E0C1C6

;; Makes a line of a character larger or smaller, by <ScaleStep>.
;; In: a0 = the line's word with the first pixel; a1 = where the line goes; a6 = <ScreenPlanes>; d1 = the bytes from
;;   there to the next line; d2 = <ScaleStep>; d3 = the first pixel's bit; d4 = <FIRST_PIXEL>, the target's first bit;
;;   d7 = bit 31 set to make it larger; ScaleSum = the fraction to start with; TextWidth = the pixels
;; Out: a1 = the next line's place
;; Uses: d0, a2
ScaleRow = $E0C222

;; The end of <DrawFastText> when the text isn't for it.
;; In: a7 = the stack, with A5 and the return address
;; Out: d0 = 0; a5 = what the stack had
RefuseFastText = $E0C282

;; Draws a text whose characters are 8 pixels wide and start at a byte. The caller has made sure that it has no effects,
;; isn't turned or scaled and starts at its place.
;; In: TextX, TextY, TextHeight = the text's left upper corner and its lines; IntegerInput = the characters, whose
;;   number <CallControl> has. How to draw is in <FontData>, <FontBytes>, <TextFront>, <WriteMode>, <Clips> and the four
;;   after it
;; Out: d0 = 1, or 0 when a part of the text may be cut off or it doesn't start at a byte: then nothing is drawn
;; Uses: d0-d7, a0-a4
DrawFastText = $E0C288

;; <DrawFastText> with the blitter, which takes the pictures from the font a byte wide.
;; In: a5 = <FontData>; a7 = the stack, with A5 and the return address; d0 = the column; d1 = the line; d2 = the number
;;   of characters; d3 = the height
;; Out: d0 = 1; a5 = what the stack had
;; Uses: d0-d7, a0-a4
BlitFastText = $E0C2DC

;; <ColumnShifts> again, for 1 to 4 planes.
FastColumnShifts = $E0C32E

;; Nothing uses these.
UnusedShifts = $E0C332

;; The rules (`LogicRules`) for fast text, two for each of `WriteModes`: for a plane whose bit of the text's color is 0,
;; and for one with 1. The background has the color 0.
FastTextRules = $E0C338

;; What to write of a word at the target, for the source's and the target's place: both in left bytes, the target in a
;; right one, the source in a right one, and both.
FastTextMasks = $E0C340

;; <BlitterSourceStep> for the same: a source in a right byte moves to the left, which takes a negative step.
FastTextSteps = $E0C348

;; The control word for the same, and how far the pixels move.
FastTextControls = $E0C350

;; Draws the characters. It starts at `BlitFastCharacters::Count`.
;; In: a0 = the font's picture; a2 = the characters, words; a4 = <BlitterControl>; a7 = the stack, with A5 and the
;;   return address; d1 = the address on the screen; d2 = the number of characters; d3 = the height; d4 = <WriteMode>;
;;   d5 = the planes less 1; d6 = the color
;; Out: d0 = 1; a5 = what the stack had
;; Uses: d1, d2, d7, a1-a3
BlitFastCharacters = $E0C358

;; Calls GEMDOS for compiled code: the call's number and arguments are where they would be for the trap, and only the
;; return address has to go.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer
;; Uses: d0-d2, a0-a2
CallGemdosFromC = $E0C3BA

;; Exchanges the bytes in each word of a font's picture.
;; In: FontData = the picture's address; FontBytes = the bytes across it; TextHeight = its lines
;; Uses: d0, d1, a0
SwapFontBytes = $E0C3CA

;; The line-A routine 1: draws a pixel.
;; In: PointInput = the address of its place; IntegerInput = that of its color
;; Uses: d0-d3, a0, a1
PutPixel = $E0C3EC

;; The line-A routine 2: answers with a pixel's color.
;; In: PointInput = the address of its place
;; Out: d0 = the color
;; Uses: d1-d3, a0
GetPixel = $E0C434

;; <DrawPatternRow> for compiled code.
;; In: a7 = the stack, with the return address, and the first column, the last and the line, words
;; Uses: d0-d7, a0-a5
FillRow = $E0C472

;; Looks along a line from a pixel to both sides for the last pixels of the same color, for the contour fill. The search
;; ends at the rectangle to draw in at the latest.
;; In: a7 = the stack, with the return address, the column and the line, words, and the addresses of two words for the
;;   first column and the last
;; Out: d0 = 1 when the color is one to fill, by <FillsOneColor> and <FillLimit>, else 0; also 0 for a line outside of
;;   the rectangle, for which the words aren't written; d2 = the color, but not for such a line
;; Uses: d1-d7, a0-a5
SeekEnds = $E0C484

;; The end of <DrawRectangle> when nothing of it is to be drawn: writes the corners to <X1> and what follows. Some of
;; their sides may already be cut.
;; In: a0 = <X1>; d4, d5, d6, d7 = the values for <X1>, <Y1>, <X2> and <Y2>
RefuseRectangle = $E0C56E

;; The line-A routine 5: fills a rectangle with a pattern. The part of it in the rectangle to draw in is put into <X1>
;; and what follows.
;; In: X1, Y1, X2, Y2 = the left upper and the right lower corner; PatternPlace = the pattern, with <PatternMask> and
;;   <PatternPlanes>. How to draw is in <WriteMode>, <ColorBit0> and on, <Clips> and the four after it
;; Uses: d0-d7, a0-a5
DrawRectangle = $E0C574

;; <DrawRectangle> with the blitter.
;; In: a2 = <ScreenPlanes>; d0 = the number of the first word of a line; d1 = the words less 1; d4 = the bits to draw in
;;   the first word; d6 = the bits to draw in the last; d5 = the first line; d7 = the last line
;; Uses: d0-d7, a0-a5
BlitRectangle = $E0C5EA

;; Takes a packet of the mouse from the keyboard: the routine at <MouseRoutine>. It keeps the buttons and the place, and
;; calls <UserButton> for a change of the buttons, and <UserMotion> and <UserPointer> for a movement.
;; In: a0 = the packet: a byte of $F8 to $FB, whose bits 0 and 1 are the right and the left button, and the movements
;;   across and down, bytes
FollowMouse = $E0C740

;; Limits a place to the screen.
;; In: d0 = the column; d1 = the line
;; Out: d0, d1 = the same, or the nearest on the screen
KeepOnScreen = $E0C7E6

;; What <UserPointer> is at the start: has the next vertical blanking draw the pointer in its new place.
;; In: d0 = the column; d1 = the line
;; Uses: a0
AskForPointer = $E0C814

;; Draws the pointer in its new place, if it has moved and is shown. The first routine in the list of the vertical
;; blanking's.
;; Uses: d0-d7, a0-a6
DrawPointerAtBlanking = $E0C82C

;; The VDI's function 125, `vex_butv`: sets <UserButton>, and answers with the address that it had. The routine gets the
;; buttons in D0.
;; Uses: a0
ExchangeButtonRoutine = $E0C872

;; The VDI's function 126, `vex_motv`: sets <UserMotion>, and answers with the address that it had. The routine gets the
;; place in D0 and D1.
;; Uses: a0
ExchangeMotionRoutine = $E0C88A

;; The VDI's function 127, `vex_curv`: sets <UserPointer>, and answers with the address that it had. The routine gets
;; the place in D0 and D1.
;; Uses: a0
ExchangePointerRoutine = $E0C8A2

;; The line-A routine 13: draws a form of 16 by 16 pixels, the pointer or a program's own, and saves what is under it.
;; In: a0 = the form: words with the column and the line of its hot spot, with 1 or -1 as <PointerMode> has it, with the
;;   mask's and the form's color, and then <PointerForm>; a2 = the room for what is saved, as from <PointerSaveLines>
;;   on: 8 bytes and up to 64 for each plane; d0 = the hot spot's column on the screen; d1 = its line
;; Uses: d0-d7, a0-a6
DrawPointer = $E0C8BA

;; For a form on two words, on the second of them and on the first: the routine that writes a line, and the end of its
;; loop.
PointerWriters = $E0C986

;; Draws the pointer in each plane. It starts at `DrawPointerPlanes::Count`.
;; In: a0 = the form's first line to draw; a1 = its place on the screen; a2 = the room for what is saved; a3 = the
;;   routine that moves a line; a5, a6 = the entries of <PointerWriters>; a7 = the stack, with the rules' offset, the
;;   form's color and the mask's, words that are taken away, and the return address; d1 = the lines; d2 = the planes; d3
;;   = the bytes from the first word to the second; d4 = the bytes from a line to the next; d5 = the lines; d6 = the
;;   pixels to move by; d7 = the same as A1
;; Uses: d0-d2, d5, d7, a0-a2, a4
DrawPointerPlanes = $E0C99E

;; How the form is put into the screen's pixels: for the plane's bits of the form's color and the mask's 0 and 0, 0 and
;; 1, 1 and 0, and 1 and 1; and the same four for a pointer that inverts.
PointerRules = $E0C9D2

;; Draws the form's lines on two words.
;; In: d5 = the lines; a0 = the form; a1 = the place on the screen; a2 = the room for what is saved; a3, a4, a5 = the
;;   routines that go on, the last to `DrawWideLine::Write`; d3 = the bytes to the second word; d4 = the bytes to the
;;   next line; d6 = what the first of them moves by
;; Uses: d0-d2, d5, a0-a2
DrawWideLine = $E0C9F2

;; <DrawWideLine> for a form that only has its second word on the screen. It takes what <DrawWideLine> does.
;; Uses: d0-d2, d5, a0-a2
DrawSecondWord = $E0CA0E

;; <DrawWideLine> for a form that only has its first word on the screen. It takes what <DrawWideLine> does.
;; Uses: d0-d2, d5, a0-a2
DrawFirstWord = $E0CA1E

;; Moves a line of the form and of its mask from the second word of two to the left.
;; In: a0 = the line; a4 = the routine that goes on; d6 = the pixels
;; Out: d0 = the mask; d1 = the form; a0 = the next line
MoveLineLeft = $E0CA32

;; Moves a line of the form and of its mask from the first word of two to the right.
;; In: a0 = the line; a4 = the routine that goes on; d6 = the pixels
;; Out: d0 = the mask; d1 = the form; a0 = the next line
MoveLineRight = $E0CA40

;; Clears the pixels of the mask and of the form.
;; In: d0 = the mask; d1 = the form; d2 = the pixels; a5 = the routine that goes on
;; Out: d2 = the pixels to write
;; Uses: d0, d1
ClearBoth = $E0CA52

;; Sets the pixels of the mask, and then clears those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d1
SetMaskClearForm = $E0CA5A

;; Clears the pixels of the mask, and then sets those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d0
ClearMaskSetForm = $E0CA62

;; Sets the pixels of the mask and of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
SetBoth = $E0CA6A

;; Inverts the pixels of the form, and then clears those of the mask; in TOS 1.00 it inverts those of the mask and
;; clears those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d0, d1
InvertFormClearMask = $E0CA70

;; Sets the pixels of the mask, and then inverts those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
SetMaskInvertForm = $E0CA78

;; Clears the pixels of the mask, and then inverts those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d0
ClearMaskInvertForm = $E0CA7E

;; Inverts the pixels of the mask, and then sets those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
InvertMaskSetForm = $E0CA86

;; The line-A routine 12: puts back what was saved from under a form, if anything is.
;; In: a2 = the room with it, as from <PointerSaveLines> on
;; Uses: d2-d5, a0-a5
UndrawPointer = $E0CA8C

;; The line-A routine 10: takes the pointer from the screen when it is hidden for the first time, and counts how often.
;; Uses: d2-d5, a0-a5
HidePointer = $E0CB5C

;; The line-A routine 9: takes back one <HidePointer>, and draws the pointer when that was the last.
;; Uses: d0-d7, a0-a5
ShowPointer = $E0CB7A

;; The VDI's function 111, `vsc_form`, and the line-A routine 11: gives the pointer a form. From TOS 1.04 on the next
;; vertical blanking draws it, and before when the pointer next moves or is shown.
;; In: IntegerInput = the address of the form: words with the column and the line of the hot spot, with 1 or -1 as
;;   <PointerMode> has it, with the mask's and the form's color, and then 16 words of the mask and 16 of the form
;; Uses: d0, a0, a1
SetPointerForm = $E0CBC2

;; Puts the pointer to a place, for compiled code.
;; In: a7 = the stack, with the return address and the column and the line, words
;; Uses: d0, d1, a0
SetPointerPlace = $E0CC56

;; The VDI's function 124, `vq_mouse`: answers with the mouse's buttons and the pointer's place.
;; Uses: d0, a0, a1
SampleMouse = $E0CC76

;; What `Initmous` is given for the VDI's mouse (`MouseSettings`): lines from the top, no special use of the buttons,
;; and every step counts.
PointerParameters = $E0CCA8

;; The pointer to start with, an arrow, as <SetPointerForm> gets it: its hot spot, the 1, the colors of the mask and the
;; form, and then the mask and the form.
ArrowForm = $E0CCAC

;; The line-A routine 14: copies a rectangle of a form to another form. With <CopiesTransparent> 0 it does what
;; `vro_cpyfm` is for, and otherwise `vrt_cpyfm`. When the target is the screen, it keeps to the rectangle to draw in.
;; In: CallControl = the call, with the two forms' addresses (`MemoryForm`); IntegerInput = the rule (`LogicRules`),
;;   with 16 added when <PatternPlace>'s pattern masks the source, or 1 to 4, which is `WriteModes` with 1 added, and
;;   then the color of the pixels that are set and that of the others; PointInput = the source's two corners and the
;;   target's
;; Uses: none
CopyRaster = $E0CCF6

;; The line-A routine 7: copies a rectangle of pixels as a program's block says. The last 24 bytes of the block are for
;; the copy's own use. Without the blitter the block's planes, colors and pattern are changed too.
;; In: a6 = the block: `CopyJob`'s words up to <CopyJob::PATTERN_MASK>, and room for the rest
;; Uses: d0-d7, a0-a6
CopyBits = $E0CFAA

;; `FirstPixels` of the VDI again: for 0 to 16 pixels, a word with so many bits set, from the left.
CopyFirstPixels = $E0D000

;; Copies a rectangle of pixels with the blitter, one plane after the other. When the target has the higher address, it
;; goes from the end to the start, so that the two may overlap.
;; In: a6 = `CopyJob`, up to <CopyJob::PATTERN_MASK>, and with the last columns and lines of the source and the target;
;;   d0 = the first column to copy; d4 = the last; d2 = the first column to write; d6 = the last
;; Uses: d0-d7, a0-a5
CopyWithBlitter = $E0D022

;; The control word and skew for <CopyWithBlitter>. Four each for the way from the end, for the way from the start and,
;; twice, for one word a line: for different numbers of words and pixels that move to the right or stay, for the same
;; and to the left, and the two for equal numbers of words.
CopyControls = $E0D146

;; Starts the blitter for each plane.
;; In: a0 = the source; a1 = the target; a5 = <BlitterControl>, whose masks and distances are set; a6 = `CopyJob`; d7 =
;;   the control word
;; Uses: d0-d7, a0-a4
CopyPlanes = $E0D166

;; <CopyPlanes> with any other pattern: a line at a time, with a halftone of one word. It takes what <CopyPlanes> does,
;; and what that has set, <BlitterInput> too.
;; In: d2 = the background's color; d3 = the color; d4 = the lines; d5 = the planes; d6 = the low word of the pattern's
;;   address; a2, a3 = the bytes from a plane to the next, of the source and the target
;; Uses: d0-d7, a0-a4
CopyByLine = $E0D20E

;; The VDI's function 103, `v_contourfill`: <FillContour>, which nothing ends early.
FillContourCall = $E0D284

;; The line-A routine 15: fills an area with the pattern, from a pixel on.
;; In: PointInput = the address of the pixel's place; IntegerInput = that of the color of the area's border, or of a
;;   negative word to fill what has the pixel's own color; CurrentWorkstation = the color to fill with; WriteMode = how
;;   to draw, with the pattern from <PatternPlace> on; ClipLeft = the rectangle to draw in, with <ClipTop>, <ClipRight>
;;   and <ClipBottom>, which is always kept to; FillAbort = a routine that is called now and then, and ends the fill
;;   when it answers with anything but 0
;; Uses: d0-d6, a0-a5
FillContour = $E0D298

;; Takes the free places from the queue's end, and goes back to its start when <FillNext> is at the end. Then it asks
;; <FillAbort> whether to go on.
;; Uses: d0, a0
TrimQueue = $E0D764

;; Finds the piece at a pixel and puts it into the queue, unless it is waiting there for the way back: then nothing is
;; left to do from either side, and it is drawn and taken out.
;; In: a7 = the stack, with the return address, the pixel's column and its line with <COMES_FROM_ABOVE> or without it,
;;   words, and the addresses of words for the piece's first column, its last, and whether it was in the queue
;; Out: d0 = 1 when the piece is new in the queue, or else 0
;; Uses: d1-d7, a0-a5
LookAt = $E0D7BE

;; The VDI's function 105, `v_get_pixel`: answers with a pixel's bits on the screen, and with the number of its color.
AskPixel = $E0D97A

;; The VDI's function 110, `vr_trnfm`: turns a form whose planes follow each other into one with the screen's order of
;; words, or back.
TransformForm = $E0D9D4

;; <TurnForm> within the same memory. Each word is taken out and put where it belongs, and all words between move on by
;; one.
;; In: a0 = the form; d0, d1 = as for <TurnForm>
;; Uses: d0-d4, d7, a0-a2
TurnInPlace = $E0DA22

;; Copies groups of words, so that the first words of all groups come first, then the second ones, and so on.
;; In: a0 = the form; a1 = the room for the other; d0 = the words of a group; d1 = the groups
;; Uses: d1, d3, d4, a0-a2
TurnForm = $E0DA56

;; For 1 to 4 planes: the number of the last color. There is no screen with 3.
LastColors = $E0DA74

;; The VDI's function 14, `vs_color`: sets a color of the palette, by its red, green and blue from 0 to 1000. What was
;; asked for is kept in <RequestedColors>.
SetPaletteColor = $E0DA78

;; <SetPaletteColor> for a screen with one plane, which can only exchange black and white: it does when a color is asked
;; for that is one of the two, and leaves the palette as it is for any other.
;; In: a0 = the red, green and blue that are asked for, words; a1 = the color's place in <RequestedColors>; d0 = the
;;   color's number, 0 or 1; from TOS 1.06 on, a7 = the stack, with the low words of D3 and D4, in TOS 2.06 of D5 too,
;;   that <SetPaletteColor> has kept; in TOS 2.06, d5 = 0 for an ST's palette
;; Uses: d0-d2, a0, a1
SetMonochrome = $E0DB3C

;; Makes a part of a color 0 when it is under the palette's first level, and 1000 when it is above the last but one.
;; In: d1 = the part
;; Out: d1 = the same, or 0 or 1000
RoundColor = $E0DB68

;; The VDI's function 26, `vq_color`: answers with a color's number and its red, green and blue, as they were asked for
;; or, when asked with a word that isn't 0, as the palette has them. The number is -1 for a color that isn't there.
AskColor = $E0DB94

;; What the palette's eight levels are of 1000, or the STE's 16.
PaletteLevels = $E0DC80

;; What the eight levels of an ST's palette are of 1000.
StPaletteLevels = $E0DCA0

;; Finds the Shifter's cookie.
;; Out: d0 = the high word of the cookie's value, 0 for an ST and 1 for an STE, in its low word; 0 when there is none
;; Uses: d0, d1, a0
AskShifter = $E0DCB0

;; Copies a rectangle of pixels, one plane after the other. When the target has the higher address, it goes from the end
;; to the start, so that the two may overlap.
;; In: a6 = `CopyJob`, up to <CopyJob::PATTERN_MASK>, and with the last columns and lines of the source and the target;
;;   d0 = the first column to copy; d4 = the last; d2 = the first column to write; d6 = the last
;; Uses: d0-d7, a0-a5
CopyWithoutBlitter = $E0DCD4

;; The routines for one word that becomes one word, by the lowest two bits of the entry's number: to the left, to the
;; right, and the same exchanged for 8 pixels or more.
OneWordTakers = $E0DDF4

;; For each way through a line, the routine for the first word and the one that follows.
WordTakers = $E0DE04

;; Copies each plane.
;; In: a0, a1 = the first words of the source and the target; a3, a4 = the entry of <WordTakers>; a6 = `CopyJob`; d2 =
;;   the bytes from a word of the source to the next; d3 = the same for the target; d4 = how far to turn the source; d6
;;   = the mask for the first word, and in the high word the last
;; Uses: d0, d1, d5, d7, a0-a2, a4, a5
CopyPlanesPlain = $E0DE84

;; The routines of the rules (`LogicRules`), at their entries for a whole word. The one for <LogicRules::KEEP> isn't
;; there, and its address isn't used.
LogicRoutines = $E0DF14

;; A plane for <CopyPlanesPlain> whose rule doesn't look at the source: the lines are written without reading it.
;; In: a1 = the target's first word; a2 = the rule's routine; d0 = the rule; d3 = the bytes to the target's next word;
;;   d6 = the masks; d5 = the lines, in the high word, and the middle words of a line, or -1; a6 = `CopyJob`
WritePlane = $E0DF54

;; Gets the masks for a line's ends.
;; In: a6 = `CopyJob`
;; Out: d6 = the bits to write of the first word, and in the high word those of the last
;; Uses: d0
GetMasks = $E0DF7E

;; `FirstPixels` of the VDI again: for 0 to 16 pixels, a word with so many bits set, from the left.
PlainFirstPixels = $E0DFA0

;; Gets the address of a source's word.
;; In: a6 = `CopyJob`; d0 = the column; d1 = the line
;; Out: a0 = the address; d3 = the bytes from a line to the next
;; Uses: d0, d1
GetSourcePlace = $E0DFC2

;; Gets the address of a target's word.
;; In: a6 = `CopyJob`; d0 = the column; d1 = the line
;; Out: a1 = the address; d3 = the bytes from a line to the next
;; Uses: d0, d1
GetTargetPlace = $E0DFD8

;; <CopyWithoutBlitter> for pixels that stay in their places in the words and aren't changed.
;; In: a6 = `CopyJob`; d4, d6 = the words of a line less 1, at least 2
;; Uses: d0-d7, a0, a1, a4, a5
CopyWords = $E0DFEE

;; Gets the line's word of the pattern, and goes on.
;; In: a5 = the routine that gets the source; a6 = `CopyJob`; d7 = the place in the pattern, in the high word
;; Out: d7 = the next line's place, in the high word, and the pattern's word
;; Uses: d0, d1
TakePattern = $E0E0BA

;; Gets a line's only word, turned to the left.
;; In: a0 = the word; a2 = the rule's routine; d4 = how far to turn
;; Out: d0 = the word
TakeWordRol = $E0E0D6

;; Gets a line's only word, turned to the right.
;; In: a0 = the word; a2 = the rule's routine; d4 = how far to turn
;; Out: d0 = the word
TakeWordRor = $E0E0DE

;; Gets what a line's first word at the target needs, from the end to the start, for pixels that move to the right, or 8
;; or more to the left: two words of the source, or at `TakeFirstBackRor::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
TakeFirstBackRor = $E0E0E6

;; Gets what a line's first word at the target needs, from the end to the start, for pixels that move to the left, or 8
;; or more to the right: two words of the source, or at `TakeFirstBackRol::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
TakeFirstBackRol = $E0E0F8

;; Gets what a line's first word at the target needs, for pixels that move to the right, or 8 or more to the left: two
;; words of the source, or at `TakeFirstRor::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
TakeFirstRor = $E0E10A

;; Gets what a line's first word at the target needs, for pixels that move to the left, or 8 or more to the right: two
;; words of the source, or at `TakeFirstRol::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
TakeFirstRol = $E0E11C

;; Gets the next middle word, in the way of <TakeFirstBackRor>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
CopyMiddleBackRor = $E0E12E

;; Gets the next middle word, in the way of <TakeFirstBackRol>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
CopyMiddleBackRol = $E0E13E

;; Gets the next middle word, in the way of <TakeFirstRor>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
CopyMiddleRor = $E0E14E

;; Gets the next middle word, in the way of <TakeFirstRol>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
CopyMiddleRol = $E0E15E

;; What comes after a line's first word and its middle words, in the way of <TakeFirstBackRor>: the next one, or the
;; last, for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleBackRor>
;; Uses: d0, d5, a0
GoOnBackRor = $E0E16E

;; What comes after a line's first word and its middle words, in the way of <TakeFirstBackRol>: the next one, or the
;; last, for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleBackRol>
;; Uses: d0, d5, a0
GoOnBackRol = $E0E17C

;; What comes after a line's first word and its middle words, in the way of <TakeFirstRor>: the next one, or the last,
;; for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleRor>
;; Uses: d0, d5, a0
GoOnRor = $E0E18A

;; What comes after a line's first word and its middle words, in the way of <TakeFirstRol>: the next one, or the last,
;; for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleRol>
;; Uses: d0, d5, a0
GoOnRol = $E0E198

;; <GoOnBackRor> when all of the last word has been read already. It takes what <GoOnBackRor> does.
;; Uses: d5
GoOnReadBackRor = $E0E1A6

;; <GoOnBackRol> when all of the last word has been read already. It takes what <GoOnBackRol> does.
;; Uses: d5
GoOnReadBackRol = $E0E1AC

;; <GoOnRor> when all of the last word has been read already. It takes what <GoOnRor> does.
;; Uses: d5
GoOnReadRor = $E0E1B2

;; <GoOnRol> when all of the last word has been read already. It takes what <GoOnRol> does.
;; Uses: d5
GoOnReadRol = $E0E1B8

;; Has a line's last word written.
;; In: a2 = the rule's routine; d0 = what the last turn gave, whose high word is the one to write; at `WriteLast::Write`
;;   the low word is; d3 = the bytes to the target's next word; d6 = the masks
;; Uses: d0, d6, a1
WriteLast = $E0E1BC

;; Where a line's last word leads to.
;; In: d6 = the masks, exchanged; the rest as for <EndLine>
;; Out: d6 = the masks; d5 = the number of middle words again
EndLongLine = $E0E1C6

;; Goes on with the next line, or returns when that was the last.
;; In: a0, a1 = the last words; a4 = the routine that starts a line; a6 = `CopyJob`; d5 = the lines that are left, in
;;   the high word
EndLine = $E0E1CC

;; Starts a line for a rule that doesn't look at the source.
;; In: a2 = the rule's routine
WriteFirst = $E0E1E0

;; Has the next middle word written, without a source.
;; In: a1 = the word before; a2 = the rule's routine; d3 = the bytes to the next
WriteMiddle = $E0E1E4

;; What comes after a line's first word and its middle words, without a source.
;; In: d5 = the middle words that are left; the rest as for <WriteLast>
GoOnWriting = $E0E1E8

;; <EndLongLine> without a source.
EndLongWrittenLine = $E0E1F4

;; <EndLine> without a source.
EndWrittenLine = $E0E1FA

;; Writes a word with the rule <LogicRules::CLEAR>: clears the bits. The three entries are as `LogicRoutine` says, and
;; each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic0 = $E0E208

;; Writes a word with the rule <LogicRules::AND>: keeps the target's bits that are set in the source. The three entries
;; are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic1 = $E0E228

;; Writes a word with the rule <LogicRules::AND_INVERTED_TARGET>: takes the source without what is set in the target.
;; The three entries are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic2 = $E0E24C

;; Writes a word with the rule <LogicRules::COPY>: takes the source. The three entries are as `LogicRoutine` says, and
;; each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0, d1
Logic3 = $E0E270

;; Writes a word with the rule <LogicRules::ERASE>: clears the target's bits that are set in the source. The three
;; entries are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic4 = $E0E296

;; Writes a word with the rule <LogicRules::XOR>: inverts the target's bits that are set in the source. The three
;; entries are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic6 = $E0E2B8

;; Writes a word with the rule <LogicRules::OR>: sets the bits of the source. The three entries are as `LogicRoutine`
;; says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic7 = $E0E2D8

;; Writes a word with the rule <LogicRules::NOR>: sets the bits that are set in neither. The three entries are as
;; `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic8 = $E0E2F8

;; Writes a word with the rule <LogicRules::EQUAL>: sets the bits that are equal in both. The three entries are as
;; `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic9 = $E0E31A

;; Writes a word with the rule <LogicRules::INVERT>: inverts the target. The three entries are as `LogicRoutine` says,
;; and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic10 = $E0E33C

;; Writes a word with the rule <LogicRules::OR_INVERTED_TARGET>: inverts the target and sets the bits of the source. The
;; three entries are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic11 = $E0E35A

;; Writes a word with the rule <LogicRules::COPY_INVERTED>: takes the inverted source. The three entries are as
;; `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic12 = $E0E37C

;; Writes a word with the rule <LogicRules::OR_INVERTED>: sets the bits that are clear in the source. The three entries
;; are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic13 = $E0E39E

;; Writes a word with the rule <LogicRules::NAND>: clears the bits that are set in both, and sets the others. The three
;; entries are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic14 = $E0E3C0

;; Writes a word with the rule <LogicRules::SET>: sets the bits. The three entries are as `LogicRoutine` says, and each
;; starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic15 = $E0E3E4

;; <BlitCharacter> without the blitter.
;; In: d6 = the character's color; d7 = the background's color; a0 = the character's first byte; a1 = its address on the
;;   screen; a4 = <TextFlags>
;; Uses: d0-d7, a2, a3, a5
DrawPlainCharacter = $E0E402

;; For the plane's bits of the character's color and the background's 0 and 0, 0 and 1, 1 and 0, and 1 and 1: how the
;; plane is written.
CharacterLoops = $E0E42C

;; Writes the font's bytes to a plane, and goes on. It takes what `DrawPlainCharacter::NextPlane` does, with a3 = the
;; plane's byte on the screen and d0 = the lines less 1.
CopyCharacter = $E0E43C

;; Sets the character's cell in a plane.
SetCharacter = $E0E450

;; Clears the character's cell in a plane, and goes on. It takes what <CopyCharacter> does.
ClearCharacter = $E0E454

;; Writes the inverted bytes of the font to a plane, and goes on. It takes what <CopyCharacter> does.
InvertCharacter = $E0E468

;; <ScrollUp> without the blitter.
;; In: d1 = the row that goes away; a4 = <TextFlags>
;; Uses: d0-d7, a0-a3, a5
MoveRowsUp = $E0E480

;; <ScrollDown> without the blitter, from the end of the screen on.
;; In: d1 = the row to clear; a4 = <TextFlags>
;; Uses: d0-d7, a0-a3, a5
MoveRowsDown = $E0E4C4

;; For a rectangle of characters, the bits to write of the first word and of the last. The number of a pair has 4 for an
;; odd first column, 2 for an odd last one, and 1 for more than one word. With one word, only the first of the pair
;; counts.
PlainCellMasks = $E0E508

;; <ClearCellsBetween> without the blitter.
;; In: d0 = the first column; d1 = the first row; d2 = the last column; d3 = the last row; a4 = <TextFlags>
;; Uses: d4-d7, a2, a3, a5
ClearCellsWithoutBlitter = $E0E528

;; For 1, 2 and 4 planes, how the rectangle is cleared.
ClearRoutines = $E0E5A0

;; Clears a rectangle on a screen with one plane, or sets it.
;; In: a2 = the first word; a3 = the bytes from a line's end to the next line; a5 = the words of a line less 1; d4, d5 =
;;   the bits to write of the first and the last word, in both halves; d6 = the color; d7 = the lines
;; Uses: d0, d4-d7, a2
ClearOnePlane = $E0E5AC

;; <ClearOnePlane> for two planes, a word of each at a time. It takes what <ClearOnePlane> does.
;; Uses: d0, d2, d4-d7, a0, a2
ClearTwoPlanes = $E0E5F2

;; <ClearOnePlane> for four planes, a word of each at a time. It takes what <ClearOnePlane> does.
;; Uses: d0-d7, a0-a2
ClearFourPlanes = $E0E628

;; <BlitRow> without the blitter. It takes what <BlitRow> does.
;; Uses: d0-d7, a0-a5
DrawPlainRow = $E0E678

;; For each of `WriteModes`, the routine that draws a line of a pattern, as the distance from the entry.
PatternRoutines = $E0E6A6

;; <BlitRectangle> without the blitter: line by line. It takes what <BlitRectangle> does.
;; Uses: d0-d7, a0-a5
FillPlainRectangle = $E0E6AE

;; Inverts the pixels of a line where the pattern has set bits, in all planes.
;; In: a0 = the pattern's word; a1 = the line's first word; a2 = the bytes to the next plane's pattern; a3 = where the
;;   plane's bits of the color are; d0 = the bytes from a word to the next of the same plane; d2 = the words less 1; d4,
;;   d6 = the bits to write of the first and the last word; d7 = the planes less 1
;; Out: a1 = the first word after the line's first one in all planes; a3 = after the bits that were read
;; Uses: d1, d3, d5, d7, a0, a4
InvertPattern = $E0E746

;; Draws a line of a pattern: its set bits in the color, and the others in the background's. It takes and leaves what
;; <InvertPattern> does.
;; Uses: d1, d3, d5, d7, a0, a4
ReplacePattern = $E0E772

;; Draws a line of a pattern: its set bits in the color, while the others change nothing. It takes and leaves what
;; <InvertPattern> does.
;; Uses: d1, d3, d5, d7, a0, a4
DrawPattern = $E0E7D8

;; Draws a line of a pattern: its clear bits in the color, while the others change nothing. It takes and leaves what
;; <InvertPattern> does.
;; Uses: d1, d3, d5, d7, a0, a4
DrawInvertedPattern = $E0E7F6

;; Clears the pixels of a line in one plane where a pattern has clear bits.
;; In: a1, a4 = the line's first word; d3 = the pattern's word; d5 = the words less 1; the rest as for <InvertPattern>
;; Out: a1 = the next plane's first word
;; Uses: d1, d5, a4
ClearPattern = $E0E814

;; Sets the pixels of a line in one plane where a pattern has set bits. It takes what <ClearPattern> does.
;; Out: a1 = the next plane's first word
;; Uses: d1, d5, a4
SetPattern = $E0E83A

;; <BlitVerticalLine> without the blitter, on a screen of up to eight planes. <MakePixelRoutine>'s routine sets a pixel
;; to the color.
;; In: d0 = <WriteModes::INVERT>; d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a5
DrawPlainVerticalLine = $E0E85C

;; For each of `WriteModes`, the loop and the end of its instructions for each plane, as distances from here.
VerticalLoops = $E0E8F2

;; Draws a vertical line, with the pattern's set bits in the color and the others in the background's.
;; In: d0 = the word without the pixel's bit; d1 = the pixel's bit; d2 = the pattern; d7 = the pixels less 1; a1 = the
;;   bytes from after a line's planes to the next line; a2 = <MakePixelRoutine>'s routine; a3 = `VerticalReplace::Step`,
;;   where that goes on; a4 = the last instructions before `VerticalReplace::Step`, one for each plane; a5 = the pixel's
;;   word in plane 0
;; Uses: d2, d7, a5
VerticalReplace = $E0E902

;; As <VerticalTransparent>, with the pattern's clear bits in the color.
VerticalReverse = $E0E922

;; Draws a vertical line, with the pattern's set bits in the color, where the others change nothing. It is given what
;; <VerticalReplace> is, but with its own `Step` in A3, without A4, and in A0 the bytes from a line to the next.
VerticalTransparent = $E0E924

;; Draws a vertical line, where the pattern's set bits invert all planes. It is given what <VerticalTransparent> is, but
;; for D0 and A2, and A4 as <VerticalReplace> has it.
VerticalInvert = $E0E93A

;; <BlitFastText> without the blitter. It takes what <BlitFastText> does.
;; Out: d0 = 1; a5 = what the stack had
;; Uses: d0-d7, a0-a4
DrawPlainFastText = $E0E960

;; For each of `WriteModes`, the loops for a plane whose bit of the color is 0, and then those for one with 1, as
;; distances from here.
FastTextLoops = $E0E9DE

;; Copies a character to a plane, and goes on.
;; In: a1 = the byte on the screen; a3 = the character's first byte in the font; d0, d1 = the bytes to their next lines;
;;   d3 = the lines less 1
;; Uses: d7, a4, a6
FastCopy = $E0E9EE

;; Clears a character's cell in a plane, and goes on. It takes what <FastCopy> does.
FastClear = $E0EA00

;; Clears a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
FastErase = $E0EA0E

;; Sets a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
FastSet = $E0EA28

;; Clears a character's clear pixels in a plane, and goes on. It takes what <FastCopy> does.
FastEraseOthers = $E0EA42

;; Sets a character's clear pixels in a plane, and goes on. It takes what <FastCopy> does.
FastSetOthers = $E0EA5C

;; Inverts a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
FastInvert = $E0EA78

;; <DrawCharacter> without the blitter.
;; In: a6 = <ScreenPlanes>; a7 = the stack, with A5, A6 and <DrawCharacter>'s return address
DrawText = $E0EA92

;; <PlaneSteps> again.
TextPlaneSteps = $E0EDFC

;; The last run of <DrawText>, onto the screen, and the next character's place.
;; In: a5 = <DrawText>'s frame, `PlainTextJob`; a6 = <ScreenPlanes>; a7 = the stack, as <DrawText> has it
DrawTextToScreen = $E0EE00

;; Copies a rectangle of pixels from a character's picture or a buffer, from the last line up, with the thick, light and
;; slanted effects.
;; In: a0 = the source's word with the start of the last line; a1 = the target's; a5 = `PlainTextJob`, with the size,
;;   the bits, the distances, the planes and the colors; a6 = <ScreenPlanes>. How to draw is in <WriteMode>,
;;   <TextEffects>, <LightMask> and <SkewMask>
;; Uses: d0-d7, a0-a4
DrawPlanes = $E0EF0A

;; For each of `LogicRules`, the routine that writes some of a word's bits, as the distance from <DrawOneWord>.
MaskedRules = $E0F014

;; For each of `LogicRules`, the routine that writes a whole word, as the distance from <DrawOneWord>.
WholeRules = $E0F034

;; <TextRules> again, doubled.
PlainTextRules = $E0F054

;; Puts the effects in front of the rule's routines, and draws the plane.
;; In: d0 = <TextEffects>; the rest as for <DrawPlanes>
ChainEffects = $E0F0C6

;; Draws the lines of a character that is in one word a line. It starts at `DrawOneWord::CountLine`. The other routines'
;; distances count from here.
;; In: a0 = the source's word; a1 = the target's; a3 = <DrawOneWord>; a5 = `PlainTextJob`; d2 = the bits to write; d3 =
;;   the lines
;; Uses: d0-d7, a0, a1, a4
DrawOneWord = $E0F1A8

;; Draws the lines of a character that is in two words a line. It starts at `DrawTwoWords::CountLine`. It takes what
;; <DrawOneWord> does.
;; Uses: d0-d7, a0, a1, a4
DrawTwoWords = $E0F1D6

;; Draws the lines of a character that is in more words a line, or needs more than a long of the source, and whose
;; pixels move to the left. It takes what <DrawOneWord> does, but not D2.
;; Uses: d0-d7, a0, a1, a4
DrawWordsLeft = $E0F222

;; <DrawWordsLeft> for pixels that move to the right or stay. It takes what <DrawWordsLeft> does.
;; Uses: d0-d7, a0, a1, a4
DrawWordsRight = $E0F2BE

;; Writes the bits of a mask by the rule <LogicRules::CLEAR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Masked0 = $E0F35A

;; Writes the bits of a mask by the rule <LogicRules::AND>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked1 = $E0F364

;; Writes the bits of a mask by the rule <LogicRules::AND_INVERTED_TARGET>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked2 = $E0F36E

;; Writes the bits of a mask by the rule <LogicRules::COPY>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked3 = $E0F378

;; Writes the bits of a mask by the rule <LogicRules::ERASE>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked4 = $E0F380

;; Writes the bits of a mask by the rule <LogicRules::KEEP>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked5 = $E0F388

;; Writes the bits of a mask by the rule <LogicRules::XOR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked6 = $E0F38C

;; Writes the bits of a mask by the rule <LogicRules::OR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked7 = $E0F392

;; Writes the bits of a mask by the rule <LogicRules::NOR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked8 = $E0F398

;; Writes the bits of a mask by the rule <LogicRules::EQUAL>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked9 = $E0F3A0

;; Writes the bits of a mask by the rule <LogicRules::INVERT>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked10 = $E0F3A8

;; Writes the bits of a mask by the rule <LogicRules::OR_INVERTED_TARGET>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Masked11 = $E0F3AE

;; Writes the bits of a mask by the rule <LogicRules::COPY_INVERTED>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked12 = $E0F3B6

;; Writes the bits of a mask by the rule <LogicRules::OR_INVERTED>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked13 = $E0F3C0

;; Writes the bits of a mask by the rule <LogicRules::NAND>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Masked14 = $E0F3C8

;; Writes the bits of a mask by the rule <LogicRules::SET>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Masked15 = $E0F3D2

;; Writes a whole word by the rule <LogicRules::CLEAR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole0 = $E0F3D8

;; Writes a whole word by the rule <LogicRules::AND>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole1 = $E0F3DC

;; Writes a whole word by the rule <LogicRules::AND_INVERTED_TARGET>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Whole2 = $E0F3E0

;; Writes a whole word by the rule <LogicRules::COPY>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole3 = $E0F3E6

;; Writes a whole word by the rule <LogicRules::ERASE>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole4 = $E0F3E8

;; Writes a whole word by the rule <LogicRules::KEEP>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole5 = $E0F3EE

;; Writes a whole word by the rule <LogicRules::XOR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole6 = $E0F3F2

;; Writes a whole word by the rule <LogicRules::OR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole7 = $E0F3F6

;; Writes a whole word by the rule <LogicRules::NOR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole8 = $E0F3FA

;; Writes a whole word by the rule <LogicRules::EQUAL>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole9 = $E0F400

;; Writes a whole word by the rule <LogicRules::INVERT>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole10 = $E0F406

;; Writes a whole word by the rule <LogicRules::OR_INVERTED_TARGET>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Whole11 = $E0F40C

;; Writes a whole word by the rule <LogicRules::COPY_INVERTED>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole12 = $E0F412

;; Writes a whole word by the rule <LogicRules::OR_INVERTED>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole13 = $E0F416

;; Writes a whole word by the rule <LogicRules::NAND>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole14 = $E0F41C

;; Writes a whole word by the rule <LogicRules::SET>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole15 = $E0F422

;; Makes text thick in a line's first word, or its only one, and in the word after it: each pixel is also drawn at the
;; right of itself, <PlainTextJob::THICKNESS> times.
;; In: d1 = the word's pixels; d0 = the next word's; d2 = the bits to write; d4 = the target; a3 = <DrawOneWord>; a5 =
;;   `PlainTextJob`
;; Out: d0, d1 = the same, thick
;; Uses: d5-d7, a4
ThickenFirst = $E0F426

;; Makes text thick in a middle word. What leaves the word goes into <PlainTextJob::THICK_REST> for the next one.
;; In: d1 = the word's pixels; d4 = the target; a3 = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d1 = the same, thick
;; Uses: d5, d6, a4
ThickenMiddle = $E0F48C

;; Makes text thick in the first or the last word of a line that <DrawWordsLeft> or <DrawWordsRight> draws.
;; In: d1 = the word's pixels; d2 = the bits to write; d4 = the target; a3 = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d1 = the same, thick
;; Uses: d5-d7, a4
ThickenEdge = $E0F4BE

;; Thins text by <PlainTextJob::LIGHT_MASK> in a line's first word, or its only one, and in the word after it. The
;; pattern turns by a pixel for the next line.
;; In: d1 = the word's pixels; d0 = the next word's; a3 = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d0, d1 = the same, thinned
;; Uses: a4
LightenFirst = $E0F554

;; Thins text in a middle word.
;; In: d1 = the word's pixels; a3 = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d1 = the same, thinned
;; Uses: a4
LightenMiddle = $E0F568

;; Thins text in the first or the last word of a line that <DrawWordsLeft> or <DrawWordsRight> draws.
;; In: d1 = the word's pixels; a3 = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d1 = the same, thinned
;; Uses: a4
LightenEdge = $E0F574

;; Slants text in one or two words a line: moves the line, and all after it, by a pixel to the right when the next bit
;; of <PlainTextJob::SKEW_MASK> is set.
;; In: d1 = the word's pixels; d0 = the next word's; d2 = the bits to write; d4 = the target; a1 = the target's word; a3
;;   = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d1, d2, d4, a1 = the same for the line's new place; d0 = the next word's pixels, or nothing of use when the line
;;   has left its first word, as <PlainTextJob::LAST_MASK> is 0 then
;; Uses: a4
SkewFirst = $E0F580

;; Slants text in more than two words a line, after a line: moves the next ones by a pixel to the right when the next
;; bit of <PlainTextJob::SKEW_MASK> is clear. That is the opposite of <SkewFirst>, but comes a line later: with a
;; pattern whose bits take turns, the result is the same.
;; In: a1 = the target's next line; a5 = `PlainTextJob`; the rest as for <DrawWordsLeft>
;; Uses: d0-d2, a1
SkewLine = $E0F5E6

;; Turns the character by <TextAngle> into a buffer, which becomes the source.
;; In: SourceX, SourceY, TextWidth, TextHeight = the character there; a5 = `PlainTextJob`, with the source; a6 =
;;   <ScreenPlanes>
;; Out: SourceX, SourceY, TextWidth, TextHeight = the turned character; a5 = the `PlainTextJob` with its source
;; Uses: d0-d7, a0-a2
TurnText = $E0F67C

;; Makes a buffer the source, with the character at its start.
;; In: a1 = the buffer; a5 = `PlainTextJob`; a6 = <ScreenPlanes>
UseTurned = $E0F780

;; <TurnText> for 180 degrees: the lines come out from the last up, each from its last word back, and the bits of each
;; word are turned around.
;; In: a0 = the source's first word; a1 = the buffer; d1 = the lines; the rest as for <TurnText>
;; Uses: d0-d5, a0-a2
TurnTextBack = $E0F78E

;; Scales the character into a buffer, which becomes the source.
;; In: SourceX, SourceY, TextWidth, TextHeight = the character there; a5 = `PlainTextJob`, with the source and
;;   <PlainTextJob::SCALED_HEIGHT>; a6 = <ScreenPlanes>
;; Out: SourceX, SourceY, TextWidth, TextHeight = the scaled character; a5 = the `PlainTextJob` with its source;
;;   ScaleSum = the next character's
;; Uses: d0-d7, a0-a3
ScaleText = $E0F7F6

;; <ScaleRow> for <ScaleText>. It takes what <ScaleRow> does, with <PlainTextJob::COLUMNS> in place of <TextWidth>, and
;; in A5 the `PlainTextJob`.
;; Out: a1 = the next line's place
;; Uses: d0, a2
ScalePlainRow = $E0F8BE

;; Gives out the two halves of <EffectBuffer> by turns.
;; In: a5 = `PlainTextJob`; a6 = <ScreenPlanes>
;; Out: a1 = the half's address
TakeBuffer = $E0F91E

;; Replaces a character by its outline: a pixel is set when it isn't set in the character, but one of its eight
;; neighbors is. The outline replaces the character line by line, so the buffer's first line keeps what the line above
;; was.
;; In: a0 = the buffer: a line that is free and one for the outline, the character, and a line under it; a5 =
;;   `PlainTextJob`; a6 = <ScreenPlanes>; d7 = the bytes of a line; TextHeight = the lines of the outline
;; Uses: d0-d7, a0-a2
OutlineText = $E0F93C

;; Sets the vectors of GEMDOS's trap 1, of the trap 2 for GEM, and <etv_timer>'s, and prepares GEMDOS's records.
InstallTraps = $E0F9D4

;; Makes a BIOS call for compiled C, whose return address would be in the way.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = the call's answer
CallBios = $E0FA1C

;; Makes an XBIOS call for compiled C. Nothing uses it.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = the call's answer
CallXbios = $E0FA2C

;; The trap 2: the end of a program, as in CP/M, the VDI, or whatever had the trap before.
;; In: d0 = 0 for the end, <VDI_CALL>, or <VDI_ADDRESS_CALL> for the VDI's address
GemTrap = $E0FA3C

;; Makes a small letter large.
;; In: a7 = the stack, with the return address and the letter, a word
;; Out: d0 = the letter
MakeCapital = $E0FA74

;; <etv_timer>'s routine: counts the time, and goes on to the one that was there before.
;; In: a7 = the stack, with the return address and the milliseconds, a word
TimerRoutine = $E0FA8A

;; Calls the routine whose address is on the stack.
;; In: a7 = the stack, with the return address and the routine's
CallRoutine = $E0FA9E

;; Exchanges the two bytes of a word in memory.
;; In: a7 = the stack, with the return address and the word's address
SwapWord = $E0FAA4

;; Turns the order of the four bytes of a long in memory round.
;; In: a7 = the stack, with the return address and the long's address
SwapLong = $E0FAB0

;; Keeps the caller's place, to which <GoToReturnPoint> goes back.
;; Out: d0 = 0, or what <GoToReturnPoint> was given when it has come back here
SetReturnPoint = $E0FAC0

;; Goes back to where <SetReturnPoint> was called, as if it returned again.
;; Out: d0 = the value, or 1 for 0
GoToReturnPoint = $E0FADA

;; GEMDOS's calls, `trap #1`.
;; In: a7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: d0 = the call's answer
GemdosTrap = $E0FAF6

;; Goes on with the program that is <CurrentProgram>, with the registers that its last call has saved.
;; In: d0 = the call's answer
ResumeProgram = $E0FB8E

;; Goes on with the program that is <CurrentProgram>, with the D0 that it has saved.
ResumeWithSavedD0 = $E0FBCC

;; `Super` from user mode: to supervisor mode, with 0 on the user's own stack, or else on the stack that is given. With
;; 1 it only asks.
;; In: a0 = the user's stack, with the call's number and the stack's address; a7 = the trap's frame
;; Out: d0 = the old supervisor's stack; or 0 for user mode
SuperFromUser = $E0FBD8

;; `Super` from supervisor mode: to user mode, with the supervisor's stack that is given, or with the present one for
;; the user. With 1 it only asks.
;; In: a7 = the trap's frame, after the call's number and the stack's address
;; Out: d0 = -1 for supervisor mode, when that was the question
SuperFromSupervisor = $E0FC02

;; `Super` with 1: which mode the caller is in.
;; In: a7 = the trap's frame
;; Out: d0 = 0 in user mode, and -1 in supervisor mode
TellMode = $E0FC5E

;; Makes a GEMDOS call from within GEMDOS, without the trap.
;; In: a7 = the stack, with the return address and the call's number and arguments
;; Out: d0 = the call's answer
CallGemdos = $E0FC6C

;; Sets <CurrentTime> and <CurrentDate> by the clock chip, if there is one; from TOS 1.06 on, by the XBIOS's clock,
;; whichever it is.
TakeClockTime = $E0FC86

;; Has the XBIOS set the clock chip, or without one the keyboard's clock, by <CurrentTime> and <CurrentDate>.
PassTimeOn = $E0FCA6

;; Multiplies two longs for compiled C.
;; Out: d0 = the product
MultiplyLongs = $E0FCBC

;; Divides two longs for compiled C. The remainder goes to <Remainder>.
;; Out: d0 = the quotient
DivideLongs = $E0FD10

;; Copies bytes from a file's memory to a sector's buffer: <TransferBytes>'s routine for <WriteFile>.
;; In: a7 = the stack, with the return address, the number of bytes, a word, the buffer's address and the memory's
CopyToBuffer = $E0FDAC

;; Copies bytes from a sector's buffer to a file's memory: <TransferBytes>'s routine for <ReadFile>.
;; In: a7 = the stack, with the return address, the number of bytes, a word, the buffer's address and the memory's
CopyFromBuffer = $E0FDB6

;; Whether a device has something to read, typed ahead or not.
;; Out: d0 = -1 when it has, or else 0
HasInput = $E0FDF2

;; The GEMDOS call `Cconis`: whether the standard input has a character.
;; Out: d0 = -1 when it has, or else 0
HasStandardInput = $E0FE28

;; The GEMDOS call `Cconos`: whether the standard output can take a character.
;; Out: d0 = -1 when it can, or else 0
CanWriteOutput = $E0FE42

;; The GEMDOS call `Cprnos`: whether the printer can take a character.
;; Out: d0 = -1 when it can, or else 0
CanPrint = $E0FE66

;; The GEMDOS call `Cauxis`: whether the serial port has a character.
;; Out: d0 = -1 when it has, or else 0
HasSerialInput = $E0FE8A

;; The GEMDOS call `Cauxos`: whether the serial port can take a character.
;; Out: d0 = -1 when it can, or else 0
CanWriteSerial = $E0FEA6

;; Takes what has come from a device, at most <KEYS_AT_ONCE> characters up to TOS 1.04, and acts on the control
;; characters: Control-C ends the program, Control-S holds the output until Control-Q, and Control-X forgets what was
;; typed ahead. The first three keys aren't kept for the program; Control-X itself is, and so are all others. More
;; characters are taken while the output is held. The printer has no input. Up to TOS 1.04 it is never
;; asked, so a program that waits for it waits for ever; later it is asked only when a program waits.
WatchKeys = $E0FECA

;; Forgets the characters typed ahead at a device.
ForgetKeys = $E0FF7A

;; Keeps a character that was typed ahead, or rings the bell when there is no more room.
KeepTyped = $E0FFBE

;; Writes a character to a device, and keeps track of the cursor's column.
WriteCharacter = $E10072

;; The GEMDOS call `Cconout`: writes a character to the standard output.
WriteOutput = $E100FC

;; Writes a character to a device, and a tabulator as the blanks up to the next column that divides by eight.
WriteExpanded = $E10120

;; Writes a character that was typed: a control character as `^` and a letter.
EchoCharacter = $E10170

;; The GEMDOS call `Cauxout`: writes a character to the serial port.
WriteSerial = $E101BE

;; The GEMDOS call `Cprnout`: writes a character to the printer.
;; Out: d0 = 0 when the printer didn't take it
WritePrinter = $E101E6

;; Reads a character from a device: the first typed ahead, or the next from the BIOS.
;; Out: d0 = the character, with the key's number in the upper word
TakeCharacter = $E1020E

;; The GEMDOS call `Crawcin`: reads a character from the standard input, and neither shows it nor acts on it.
;; Out: d0 = the character, with the key's number in the upper word
ReadRaw = $E102BC

;; Reads a character from a device and writes it there too.
;; Out: d0 = the character, with the key's number in the upper word
ReadAndShow = $E102D8

;; The GEMDOS call `Cconin`: reads a character from the standard input and shows it.
;; Out: d0 = the character, with the key's number in the upper word
ReadInput = $E10310

;; The GEMDOS call `Cnecin`: reads a character from the standard input, acts on the control characters, and doesn't show
;; it.
;; Out: d0 = the character, with the key's number in the upper word
ReadUnseen = $E1032A

;; The GEMDOS call `Cauxin`: reads a character from the serial port.
;; Out: d0 = the character
ReadSerial = $E10362

;; The GEMDOS call `Crawio`: with <RAW_INPUT> reads a character that is there, or else writes the character.
;; Out: d0 = with <RAW_INPUT> the character, or 0 when there was none
ReadOrWriteRaw = $E10386

;; The GEMDOS call `Cconws`: writes a text to the standard output.
WriteLine = $E103E6

;; Writes a text to a device, up to its 0.
WriteText = $E10406

;; Goes to a new line, and to the column that the input started in.
StartLineAgain = $E10434

;; Takes back the last character of the line, and wipes it from the screen: a tabulator or a control character is more
;; than one column wide, so the rest of the line gives the column to go back to.
;; Out: d0 = the characters that are left
RemoveCharacter = $E1047A

;; The GEMDOS call `Cconrs`: reads a line from the standard input, which can be corrected while it is typed.
ReadLine = $E10516

;; Reads a line from a device, up to Return or to as many characters as there is room for.
;; Out: d0 = the number of characters
EditLine = $E10552

;; Finds a directory's record that can be spared, and takes it out of the tree of its disk.
;; Out: d0 = the address of the record, or 0
TakeUnusedDirectory = $E1066C

;; Looks in a directory and those after it for one without known directories in it and without open files that isn't a
;; program's current one, isn't a root, and hasn't been used in this call.
;; In: a7 = the stack, with the return address and the first directory
;; Out: d0 = the address of the record, or 0
FindUnusedDirectory = $E106EC

;; Makes the records of a disk, its root directory and the two files for the root directory and the table.
;; Out: d0 = the address of the `Disk`
MakeDisk = $E1077E

;; Makes the records of a disk with the parameters that the BIOS has read from it.
;; Out: d0 = 0
AddDisk = $E107CE

;; Empties the buffers of a drive that haven't changed: its disk may be another one.
;; In: a7 = the stack, with the return address and the drive
ForgetBuffers = $E10A12

;; Writes a buffer that was changed, and with it all changed ones of the same drive and kind; from TOS 2.05 on, all
;; changed ones of the drive that are in the same list, also when the buffer itself hasn't changed. A sector of the
;; table goes to both tables; from TOS 2.06 on only to one, if the disk has no other.
;; In: a7 = the stack, with the return address and the buffer
WriteBuffer = $E10A56

;; Writes all buffers that have changed, drive by drive, for each the files' first and then the tables' and the
;; directories'.
WriteBuffers = $E10B64

;; Reads or writes a file's sectors without the buffers. Buffers that have any of these sectors are written before, and
;; then are empty.
TransferDirectly = $E10BB6

;; Finds a disk's sector in the buffers, or reads it into the one that has been unused longest.
;; Out: d0 = the address of the sector's bytes
GetSector = $E10C7E

;; Gets a sector of the file allocation table, and keeps in <TableSector> and the variables with it which one that was.
;; Out: d0 = the address of the sector's bytes
GetTableSector = $E10E6C

;; Changes a cluster's entry in the file allocation table.
SetNextCluster = $E10ECA

;; Reads a cluster's entry in the file allocation table. After a cluster of a root directory comes simply the next one.
;; Out: d0 = the file's next cluster, 0 for a free cluster, or after the last a negative number: <LAST_CLUSTER>, or what
;;   else the table has from $FF0 or $FFF0 on
GetNextCluster = $E110A2

;; Moves a file's place to the start of its next cluster, and gives the file one more when it has none.
;; Out: d0 = 0, or -1 when there is no next cluster
GoToNextCluster = $E1125A

;; Looks through a table with 16 bits for a cluster, whole sectors at a time: for the first free cluster, or to count
;; the free ones.
;; Out: d0 = the first free cluster, or 0; or the number of free ones
SearchWordTable = $E11362

;; Moves a file's place on, and the file's end with it.
MovePlace = $E1140E

;; Reads or writes a file from its place on. What doesn't fill a sector goes through a buffer, and whole sectors
;; directly: first those up to the end of the place's cluster, then all clusters, those that follow each other on the
;; disk with one call of the BIOS, and then the sectors of the last cluster.
;; Out: d0 = the number of bytes, or with `Frame::MEMORY` 0 the address of the bytes in the buffer, or 0 when there are
;;   none
TransferBytes = $E11450

;; Sees that a drive's disk has been read, and that the program has a current directory on it.
;; Out: d0 = the drive, or an error
UseDrive = $E11822

;; The GEMDOS call `Dfree`: how much of a disk is free.
;; Out: d0 = 0, or -1 when there is no such drive
GetFreeSpace = $E11908

;; Gives a new program its parent's current directory on a drive.
InheritDirectory = $E119B8

;; Makes the record of a directory from its entry, unless there is one.
;; Out: d0 = the address of the record
KnowDirectory = $E119F0

;; Looks for a name in a directory, from an entry on. With the long -1 at `Frame::PLACE` it is a directory that is
;; looked for, from the first entry on, and its record is made if it is there.
;; Out: d0 = the address of the entry, or of the directory's record, or 0. The place after the entry is where
;;   `Frame::PLACE` says, unless -1 is there.
FindEntry = $E11AC0

;; Finds the directory that a path starts from: a drive before it, and the root for a backslash or else the current
;; directory.
;; Out: d0 = the address of the directory, or 0 for a bad drive. The long that `Frame::PATH` points to, the path's
;;   address, goes on to its rest, but not for a bad drive.
GetPathStart = $E11BF4

;; Goes along a path, from directory to directory.
;; Out: d0 = the address of the last directory, or 0. `Frame::REST` gets the address of what is left of the path,
;;   without `Frame::TO_END` the file's name; but nothing for a bad drive or a pattern among the directories.
FindDirectory = $E11C90

;; The GEMDOS call `Dsetpath`: changes the program's current directory on a drive. A fault: a drive in the path is taken
;; off before the directory is looked for, which so happens on the current drive, but is then the named drive's.
;; Out: d0 = 0, or an error
SetDirectory = $E11DB6

;; The GEMDOS call `Dgetpath`: writes the program's current directory on a drive as text.
;; Out: d0 = 0, or an error
GetDirectory = $E11EB2

;; Copies an entry's attributes, time, date, size and name for `Fsfirst` and `Fsnext`.
;; In: a7 = the stack, with the return address, the entry and the `FileMatch` to fill in, whose words get the
;;   processor's order of bytes
FillMatch = $E11F36

;; Clears the cluster that a directory has just got.
;; Out: d0 = the address of its first sector's bytes
ClearCluster = $E11FA0

;; The GEMDOS call `Dcreate`: makes a directory, with the entries `.` and `..`.
;; Out: d0 = 0, or an error
MakeDirectory = $E1203C

;; The GEMDOS call `Ddelete`: removes a directory, which must be empty.
;; Out: d0 = 0, or an error
DeleteDirectory = $E12248

;; Looks for a file, and fills in what `Fsfirst` has to say of it.
;; Out: d0 = 0, or an error
FindFile = $E1237A

;; The GEMDOS call `Fsnext`: finds the next file for `Fsfirst`'s pattern.
;; Out: d0 = 0, or <ERROR_NO_MORE_FILES>
FindNextFile = $E12460

;; Writes a file's entry in its directory, when the file has changed, and all buffers. With <CLOSE_FOR_GOOD>, and with
;; bit 2 of the kind, the file also leaves the list of its directory's open files.
;; Out: d0 = 0, or <ERROR_INTERNAL>
CloseFile = $E125FA

;; Makes the record of a directory's file, which has no end but that of its clusters.
;; Out: d0 = the address of the `OpenFile`
OpenDirectory = $E1271E

;; Reads from a file, but not beyond its end.
;; Out: d0 = the number of bytes, or with `Frame::MEMORY` 0 the address of the bytes in the buffer, or 0 when there are
;;   none
ReadFile = $E12776

;; Writes to a file.
;; Out: d0 = the number of bytes
WriteFile = $E127C6

;; Makes the record of an open file, for a handle. If the file is open already, the new record gets the time, date,
;; first cluster and size of the other. Later changes of the cluster and the size stay in one of them.
;; Out: d0 = the handle
AddOpenFile = $E127EE

;; Makes a file or a directory, and opens it. A file of the same name goes before.
;; Out: d0 = the handle, or an error
CreateFile = $E128FE

;; Opens a file.
;; Out: d0 = the handle, or an error
OpenByName = $E12BB0

;; The GEMDOS call `Fattrib`: reads or changes a file's attributes.
;; Out: d0 = the attributes, or an error
GetOrSetAttributes = $E12C26

;; The GEMDOS call `Fdatime`: reads or changes an open file's time and date.
;; Out: d0 = 0, or <ERROR_BAD_HANDLE>
GetOrSetTime = $E12D04

;; The GEMDOS call `Fdelete`: deletes a file.
;; Out: d0 = 0, or an error
DeleteFile = $E12DB6

;; Frees a file's clusters and erases its entry. The program's own open files on it leave the directory's list. A fault:
;; their handles and records stay.
;; Out: d0 = 0, or <ERROR_NO_ACCESS> when another program has the file open
RemoveEntry = $E12E26

;; The GEMDOS call `Frename`: gives a file another name, and possibly another directory of the drive. A directory can
;; only change its name.
;; Out: d0 = 0, or an error
RenameFile = $E12F46

;; Gives a directory another name, in its record and its entry.
;; Out: d0 = 0, or an error
RenameDirectory = $E13188

;; The GEMDOS call `Fseek`: changes a file's place, from its start, its place or its end on.
;; Out: d0 = the place, or an error
Seek = $E13236

;; Sets a file's place, and finds its cluster.
;; Out: d0 = the place, or an error
GoToPlace = $E13298

;; Finds what a handle stands for.
;; Out: d0 = the number in <Handles>, or a negative number for a character device
GetHandleIndex = $E133A8

;; Finds a handle's file.
;; Out: d0 = the address of the `OpenFile`, 0, or a character device's negative number for a handle that `Fdup` made
GetOpenFile = $E133D8

;; The GEMDOS call `Fdup`: makes another handle for what a standard handle stands for.
;; Out: d0 = the handle, or an error
CopyHandle = $E1341A

;; The GEMDOS call `Fforce`: makes a standard handle stand for what another handle does.
;; Out: d0 = 0, or <ERROR_BAD_HANDLE>
RedirectHandle = $E1349E

;; Makes a program's standard handle stand for what another handle does.
;; Out: d0 = 0, or <ERROR_BAD_HANDLE>
SetStandardHandle = $E134B4

;; The GEMDOS call `Fclose`: closes a handle. A standard handle gets its device back. The file's entry is written, and
;; its record goes when the handle's <Handle::USES> are over: also when a handle that `Fdup` made still stands for it, a
;; fault.
;; Out: d0 = 0, or an error
CloseHandle = $E13564

;; The GEMDOS call `Fread`: reads from a file.
;; Out: d0 = the number of bytes, or an error
Read = $E13630

;; The GEMDOS call `Fwrite`: writes to a file.
;; Out: d0 = the number of bytes, or an error
Write = $E13670

;; Makes a handle for a directory's entry.
;; Out: d0 = the handle, or <ERROR_NO_HANDLE_LEFT>
MakeHandle = $E136B6

;; Finds a free entry of <Handles>.
;; Out: d0 = its number, or -1
FindFreeHandle = $E13718

;; The GEMDOS call `Fgetdta`.
;; Out: d0 = the address of the program's `FileMatch`
GetMatchAddress = $E1374E

;; The GEMDOS call `Fsetdta`: changes the address of the program's `FileMatch`.
SetMatchAddress = $E13760

;; The GEMDOS call `Dsetdrv`: changes the program's current drive.
;; Out: d0 = the drives that there are, as bits
SetDrive = $E13774

;; The GEMDOS call `Dgetdrv`.
;; Out: d0 = the program's current drive
GetDrive = $E13794

;; The GEMDOS call `Fsfirst`: finds the first file that matches a pattern and the attributes (<MatchesPattern>).
;; Out: d0 = 0, or an error
FindFirstFile = $E137AA

;; The GEMDOS call `Fcreate`: makes a file and opens it.
;; Out: d0 = the handle, or an error
CreateAndOpen = $E137CC

;; The GEMDOS call `Fopen`: opens a file.
;; Out: d0 = the handle, or an error
Open = $E13808

;; Finds the number of the highest bit of a number that is a power of two, up to $4000. With $8000 it never ends, as the
;; shift keeps the sign.
;; Out: d0 = the bit's number, or -1 for 0
GetLogarithm = $E13820

;; Copies bytes, one by one.
MoveBytes = $E13846

;; Compares two names, large and small letters alike.
;; Out: d0 = 1 when they are equal, or else 0
AreNamesEqual = $E13870

;; Sees whether a directory's entry matches a pattern, and whether it has one of the attributes after it. An entry
;; without attributes matches all, except when only a volume's name is wanted.
;; Out: d0 = 1 when it does, or else 0
MatchesPattern = $E138BC

;; Makes a name as a directory has it from a path's text. A star becomes question marks.
PackName = $E13964

;; Reads a directory's name from a path. The last name isn't one, unless the caller wants it.
;; Out: d0 = its length, 0 for the last name or an empty one, -1 for `.` or -2 for `..`
ReadPathName = $E13A48

;; Writes a directory's name of a file as text, with a period before the extension.
;; Out: d0 = the address of the text's end, a 0
UnpackName = $E13AA8

;; Writes a directory's path as text, those that it is in first, each with a backslash after it.
;; Out: d0 = the address after the text
WritePath = $E13B5A

;; Sees whether a path's name is `.` or `..`.
;; Out: d0 = -1 for `.`, -2 for `..`, 1 when the text is at its end, or else 0
CountDots = $E13BA2

;; Compares bytes.
;; Out: d0 = 1 when all are equal, or else 0
AreBytesEqual = $E13BE4

;; The GEMDOS call `Ptermres`: ends the program, whose memory stays its own but for what is beyond the size given.
;; In: a7 = the stack, with the return address, the size, a long, and what the program returns, a word
TerminateAndStay = $E13C16

;; The GEMDOS call `Pterm`: ends the program, after a call of its own routine for that, and goes back to the one that
;; started it.
;; In: a7 = the stack, with the return address and what the program returns, a word
Terminate = $E13C44

;; The GEMDOS call `Pterm0`: ends the program, which returns 0.
TerminateWithout = $E13CA0

;; Closes a program's files, gives up its current directories and frees its memory.
;; In: a7 = the stack, with the return address and the base page
ReleaseProgram = $E13CAC

;; The GEMDOS call `Pexec`: loads a program, runs it, or makes a base page for one, as the mode says. The program that
;; is started runs from the end of this call on, and the caller goes on when that ends.
;; Out: d0 = with modes 0, 4 and 6 what the program returns, and with 3 and 5 the base page's address; or an error
Execute = $E13D48

;; Loads the rest of a program's file after a base page, changes the addresses in it to where it is, and closes the
;; file.
;; Out: d0 = 0, or an error
LoadProgram = $E1430A

;; Has the BIOS describe the memory for programs, and makes the blocks' sizes even, or 0 for one below 0. A fault: a
;; block's address was meant to become even too, but its bits are combined with 0, which finds none of them.
GetMemoryPool = $E1454C

;; Finds the size of the largest free block of a kind. The blocks of the fast memory are the list's last ones, so that
;; the first of them ends the search for the other kind.
;; Out: d0 = the size, or 0
FindLargestBlock = $E145AC

;; Takes memory from a pool: the first free block of the kind that is large enough, or its start.
;; Out: d0 = the address of the `MemoryBlock`, or 0
TakeBlock = $E145F8

;; The GEMDOS call `Mshrink`: makes a program's block smaller, or frees it with the size 0. A fault: the block then
;; stays in the list of the used ones as well, which goes on into the free ones.
;; Out: d0 = 0, or an error
ShrinkBlock = $E1475C

;; Puts a block into a pool's list of the free ones, in the order of the addresses, and joins it with the free ones next
;; to it. An address from $80000000 on comes after those below it.
FreeBlock = $E147FC

;; The GEMDOS call `Mxalloc`: gives the program memory of a kind, or with -1 tells the size of the largest free block.
;; Out: d0 = the block's address, or 0; or the size
AllocateKind = $E148B2

;; The GEMDOS call `Malloc`: gives the program memory, or with -1 tells the size of the largest free block. The
;; program's flags say whether it may be the fast one.
;; Out: d0 = the block's address, or 0; or the size
Allocate = $E1490C

;; The GEMDOS call `Mfree`: frees memory that `Malloc` or `Mxalloc` has given.
;; Out: d0 = 0, or <ERROR_BAD_BLOCK>
Free = $E1493E

;; Takes a program's blocks out of the list, so that they stay used for ever.
KeepBlocks = $E14988

;; Frees all blocks of a program.
FreeProgramBlocks = $E149BC

;; Gives a block to another program.
SetOwner = $E149FE

;; The GEMDOS call `Maddalt`: adds fast memory to the pool. An odd address becomes the next even one.
;; Out: d0 = 0, also for a size below 2, or -1 when there is no memory for the block's description
AddFastMemory = $E14A38

;; Says that GEMDOS's own memory is all used, and stops there.
HaltOutOfMemory = $E14AB0

;; Writes a text to the screen, whatever the standard output is.
ShowText = $E14AC2

;; Makes free pieces of GEMDOS's own memory.
SetUpRecords = $E14AF0

;; Makes free pieces of some memory.
AddGroups = $E14B0E

;; Gives a cleared record of 64 bytes, for a disk, a directory or an open file.
;; Out: d0 = the record's address
TakeRecord = $E14B6C

;; Takes the memory that a program has left at <AddedMemory>. Stretches of it that follow each other become one.
;; Out: d0 = the first piece, or 0 when there is none
AddMemory = $E14C1A

;; Gives a cleared description of a block.
;; Out: d0 = its address, or 0
TakeBlockRecord = $E14C78

;; Brings the descriptions of blocks together, to free a piece: those of the piece with the fewest go to free places in
;; others. A fault up to TOS 1.06: a description that moves loses its <MemoryBlock::OWNER>, so that its block isn't
;; freed at the program's end.
;; Out: d0 = the piece, or 0
GatherBlockRecords = $E14D44

;; Moves the description of a block, and has the list that it is in point to its new place. A fault up to
;; TOS 1.06: <MemoryPool::NEXT_LOOK> can still have the old one.
;; Out: d0 = 0, or 1 when it isn't in a list
MoveBlockRecord = $E14E38

;; Finds the next free description, in another piece than the one to be freed. A fault up to TOS 1.06: it doesn't look
;; at <RecordGroup::USE>, so that a record of another kind with a 1 in an owner's place, as that of an open file of one
;; byte, counts too.
;; Out: d0 = its address, or 0
FindFreeBlockRecord = $E14EA2

;; Frees a record of 64 bytes. One that is free already means that GEMDOS's memory is broken.
;; Out: d0 = 0
FreeRecord = $E14F0E

;; Frees a description of a block. One that is free already, or that isn't one, means that GEMDOS's memory is broken.
;; Out: d0 = 0
FreeBlockRecord = $E14F38

;; Starts GEMDOS: gives it its four buffers, for the BIOS too, and sets its vectors. The current drive is the start
;; disk's.
StartGemdos = $E14FAC

;; The routine of the numbers that are no GEMDOS call.
;; Out: d0 = <ERROR_NOT_A_CALL>
RefuseCall = $E15036

;; The GEMDOS call `Sversion`.
;; Out: d0 = <VERSION>
GetVersion = $E15040

;; Prepares GEMDOS's memory, the lists of the memory for programs, the first base page, and the characters typed ahead.
PrepareGemdos = $E1504E

;; Frees the records of a directory, of all in it and of all after it.
ForgetDirectories = $E150F6

;; Frees the records and handles of a disk's open files.
ForgetFiles = $E15186

;; Runs a GEMDOS call: a call for a character device whose standard handle stands for a file goes to its part from
;; <HandleCalls>, a call with a device's handle to the device, and all others to their routines from <GemdosCalls>, with
;; their arguments.
;; Out: d0 = the call's answer
RunGemdosCall = $E15206

;; Counts <CurrentTime> on, and at midnight <CurrentDate>.
CountTime = $E158EC

;; Forgets all about a disk that was changed: its files, directories and buffers. Then the new one's parameters are
;; read.
;; Out: d0 = 0, or the error
ForgetDisk = $E15A2C

;; Reads a new disk's parameters and makes its records.
;; Out: d0 = 0, or the error for a disk that has none
ReadDisk = $E15B8E

;; The GEMDOS call `Tgetdate`.
;; Out: d0 = <CurrentDate>
GetSystemDate = $E15BE4

;; The GEMDOS call `Tsetdate`: sets the date, and the clock chip's or the keyboard's.
;; Out: d0 = 0, or -1 for a month or a day that is too high. A day 0 is taken
SetSystemDate = $E15BF4

;; The GEMDOS call `Tgettime`.
;; Out: d0 = <CurrentTime>
GetSystemTime = $E15C72

;; The GEMDOS call `Tsettime`: sets the time, and the clock chip's or the keyboard's.
;; Out: d0 = 0, or -1 for no time
SetSystemTime = $E15C82

;; The start of the program: gives back the memory behind it, goes to supervisor mode, and up to TOS 1.04 prepares the
;; calls through `GemCalls`. It never ends.
;;
;; When there is a hard disk's drive C, the environment's path is changed from the drive A to the drive C.
;; In: a7 = the stack of a program's start, with the address of its `BasePage`
StartGem = $E15CD0

;; Calls GEMDOS and keeps its answer in <GemdosAnswer> and <GemdosFailed>.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer
AskGemdos = $E15E56

;; Tells an event's process that it has happened, and has the process run again when it waits for that.
;; In: a7 = the stack, with the return address and the `EventBlock`
;; Uses: d0-d2, a0-a2
MarkEvent = $E15E84

;; Puts an event that has happened into <FinishedEvents>, and tells its process.
;; In: a7 = the stack, with the return address and the `EventBlock`
;; Uses: d0-d2, a0-a2
FinishEvent = $E15EEA

;; Fills in a program's `GlobalArray`: the AES's `appl_init`.
;; In: a7 = the stack, with the return address and the array's address
;; Out: d0 = the process's number
;; Uses: d1, a0-a1
RegisterProgram = $E15F3C

;; Ends a program for the AES, its `appl_exit`: the accessories get to know it, the messages for the program are read
;; and forgotten, and the other processes run.
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
LeaveProgram = $E15FB2

;; Takes the message of a held scroll arrow, <ProcessRecord::STEP>, when the process that runs has one.
;; In: a7 = the stack, with the return address and where to put the message, a `GemMessage`
;; Out: d0 = 1, or 0 when there is none
;; Uses: d1-d2, a0-a2
TakeStep = $E15FFC

;; Reads from a process's queue or writes to it, and waits until that is possible.
;; In: a7 = the stack, with the return address, <EventKind::READ> or <EventKind::WRITE>, a word, and a `QueueRequest` in
;;   its full size
;; Uses: d0-d2, a0-a2
PassMessage = $E1603E

;; Finds a process by its name.
;; In: a7 = the stack, with the return address and the address of the name, 8 characters and an end
;; Out: d0 = its number, or -1 when there is none, a word
;; Uses: d1-d2, a0-a2
FindProgramNumber = $E16056

;; Plays events that <RecordEvents> has recorded: has the calls made that the interrupts would have asked for.
;;
;; A recorded time counts the timer's interrupts, but it is taken for milliseconds here, so that all times get too
;; short. None is shorter than an interrupt.
;; In: a7 = the stack, with the return address, the events' address, their number, a word, and the speed, a word, with
;;   100 for that of the recording
;; Uses: d0-d2, a0-a2
PlayEvents = $E16094

;; Records what the user does, until the room is used up or Control and `\` are pressed. The recorded calls
;; (`PendingCall`) then get a number for their routine: 0 for a time, 1 for the mouse's buttons, 2 for its movements,
;; and 3 for a key.
;; In: a7 = the stack, with the return address, the address for the events, and how many fit there, a word
;; Out: d0 = how many there are
;; Uses: d1-d2, a0-a2
RecordEvents = $E16230

;; Puts an event at the start of a list.
;; In: a7 = the stack, with the return address, the `EventBlock`, and the address of the list's start
;; Uses: d0-d2, a0-a2
AddEvent = $E162F6

;; Takes an event that isn't awaited any more out of its list, and gives its block back.
;; In: a7 = the stack, with the return address and the `EventBlock`
;; Uses: d0-d2, a0-a2
DropEvent = $E16330

;; Waits until one of some events has happened.
;; In: a7 = the stack, with the return address and the events' bits, a word
;; Out: d0 = the bits of all events of the process that have happened, a word
;; Uses: d1-d2, a0-a2
AwaitEvents = $E16388

;; Has the process wait for something: gives it a block, and puts that into the right list. What has already happened
;; gets into <FinishedEvents> at once.
;;
;; There are faults. Without a free block it goes on with the address 0. And a time is counted from when <TimerEvents>
;; was last brought up to date, <TicksPassed> ago, so when another event comes first, this one is that much too early.
;; In: a7 = the stack, with the return address, the `EventKind`, a word, and its argument, a long
;; Out: d0 = the event's bit, a word
;; Uses: d1-d2, a0-a2
StartEvent = $E163DC

;; Takes the answer of an event that has happened, and gives the block back.
;; In: a7 = the stack, with the return address and the event's bit, a word
;; Out: d0 = the low word of <EventBlock::ANSWER>, or 100 when the process has no such event, or 101 when it hasn't
;;   happened; AnsweredButtons = the answer's high word, only when it is taken
;; Uses: d1-d2, a0-a2
TakeEvent = $E1668A

;; Ends the wait for some events: those that haven't happened are taken back.
;;
;; For the buttons it takes one off <ClickWaiters> for each event that waits for several clicks. After the first block
;; of <ProcessInput::BUTTON_EVENTS> it goes on by the list of the process's events, and so it takes the other kinds'
;; <EventBlock::WAITS_FOR> for clicks too.
;; In: a7 = the stack, with the return address and the events' bits, a word
;; Out: d0 = the bits of those that have happened, a word
;; Uses: d1-d2, a0-a2
CancelEvents = $E16750

;; Does a call of the AES.
;; In: a7 = the stack, with the return address, the function's number, a word, the address of the program's
;;   `GlobalArray`, and the addresses of the arguments that are words, of the answers, and of the arguments that are
;;   addresses
;; Out: d0 = the first answer, a word. The others are at their address. Some functions don't set it, and it is 1 then.
;; Uses: d1-d2, a0-a2
RunGemCall = $E16812

;; Does a call of the AES with the arrays of a program. The counts in the `GemControl` aren't checked against the room
;; in the frame. An answer that is an address is only given for the function 112, `rsrc_gaddr`.
;; In: a7 = the stack, with the return address and the address of the `GemArguments`
;; Uses: d0-d2, a0-a2
HandleGemCall = $E1724A

;; Lets the processes in <PausedList> wait for their events again. Before that the other processes run, until the main
;; program or the screen manager runs alone.
;; Uses: d0-d2, a0-a2
EndPauses = $E1731E

;; Lets the other processes run, and waits until none of them draws. They run once, or from TOS 2.05 on as often as
;; `AccessoriesLoaded` says.
LetOthersRun = $E173B0

;; Loads an accessory and starts its process. The first one uses the third record of <GemMemory::PROCESSES>, and the
;; others get memory for theirs.
;;
;; When a later one can't be loaded, that memory isn't given back.
;; In: a7 = the stack, with the return address, the address of the file's name, and how many accessories there are, a
;;   word
;; Out: d0 = 1, or 0 when it wasn't loaded
;; Uses: d1-d2, a0-a2
LoadAccessory = $E173E6

;; Starts the accessories: first those of a cartridge, whose number isn't limited, and then, while there are fewer than
;; six, the files `*.ACC` in the root of drive C, or in that of the current drive when C has none. It tries no more than
;; six files. It does nothing about files when <ReadsDesktopFile> is 0.
;; Uses: d0-d2, a0-a2
LoadAccessories = $E174B6

;; Gives the accessories' memory back: their environments, their programs, and the memory for their processes.
;; Uses: d0-d2, a0-a2
FreeAccessories = $E175C4

;; Takes memory for the process of another accessory: its `ProcessRecord`, its `ProcessContext` with the stack, its
;; `ProcessInput`, and five `EventBlock` records more.
;; Out: d0 = 1, or 0 when there isn't enough memory
;; Uses: d1-d2, a0-a2
MakeProcessMemory = $E1763E

;; Sends a message, and waits until the mouse's left button isn't pressed. Meanwhile the other processes run.
;; In: a7 = the stack, with the return address, and seven words: the `GemMessageKind`, or 0 to send nothing, the number
;;   of the process, and the message's last five words
;; Uses: d0-d2, a0-a2
SendWhenReleased = $E176F4

;; Handles a click on a window. In the window on top it follows the mouse, for the title and the sliders and the box for
;; the size, and tells the window's process what was done to the window's borders. A click on another window only asks
;; for it to come to the top.
;; In: a7 = the stack, with the return address, the window, and the mouse's place, x and y, which are words
;; Uses: d0-d2, a0-a2
HandleWindowClick = $E17734

;; Handles a click outside of the work area of the window on top; up to TOS 1.62 not one that <ShowMenuBar> has made up.
;; In: a7 = the stack, with the return address and the mouse's place, x and y, which are words
;; Uses: d0-d2, a0-a2
HandleBorderClick = $E17AC0

;; When the mouse has come to the menu's titles: shows the menus, and tells about a choice. For an accessory's line it
;; is the accessory that gets the message, and otherwise the first program, though it is meant to be the process that
;; has shown the menu.
;; In: a7 = the stack, with the return address and the mouse's place, x and y, which are words
;; Uses: d0-d2, a0-a2
HandleMenuBar = $E17AF6

;; Gives a process the keyboard and the mouse, and a rectangle where clicks are always its own.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, and the rectangle's address
;; Uses: d0-d2, a0-a2
GiveMouse = $E17BBA

;; What the screen manager's process does, without an end: waits for a click that is for it, or for the mouse to come to
;; the menu.
RunScreenManager = $E17C1E

;; Makes the process of the screen manager.
;; Out: d0 = its `ProcessRecord`
;; Uses: d1-d2, a0-a2
StartScreenManager = $E17CB0

;; Has the AES use the mouse pointer for itself, as an arrow that is shown, or gives it back as it was before.
;; In: a7 = the stack, with the return address, and a word, not 0 to take the pointer
;; Uses: d0-d2, a0-a2
TakePointer = $E17CEA

;; Gives the process that runs the mouse and the keyboard alone, and switches the menu off, or ends that. It does
;; nothing more when it is called again before the end.
;;
;; Taking it also takes the screen, as <LockScreen> does, until the end.
;; In: a7 = the stack, with the return address, and a word, not 0 to take the mouse
;; Uses: d0-d2, a0-a2
TakeMouse = $E17D86

;; Has the dispatcher call a routine later: puts the call into <GemMemory::CALLS>. It is also called by interrupts.
;; In: a7 = the stack, with the return address, the routine's address, and its argument, a long
;; Out: d0 = 1, or 0 when 32 calls wait already
;; Uses: d1-d2, a0-a2
AddPendingCall = $E17E2A

;; Makes a process one that can run, and puts it behind the others that can.
;; In: a7 = the stack, with the return address and the `ProcessRecord`
;; Uses: d0-d2, a0-a2
AppendProcess = $E17E8A

;; Puts a process into <PausedList>, where it stays until <EndPauses>.
;; In: a7 = the stack, with the return address and the `ProcessRecord`
PauseProcess = $E17EC2

;; Makes the calls of <GemMemory::CALLS>. Meanwhile <CurrentProcess> is -1.
;;
;; While <RecordEvents> records, each call is copied to its buffer first. A time that follows another is added to that
;; one instead. The key Control and `\` ends the recording. For the first call it looks at what is before the buffer.
;; Uses: d0-d2, a0-a2
RunPendingCalls = $E17EEA

;; Asks the VDI for a key, and for the keys Shift, Control and Alternate. When there is a key, or the others have
;; changed, <HandleTypedKey> is to be called. No key is read while the keyboard's owner has 8 that wait.
;; Uses: d0-d2, a0-a2
ReadKeyboard = $E18006

;; The dispatcher: leaves the process that runs, and chooses the next one that can, which becomes <CurrentProcess>.
;;
;; Up to TOS 1.04, <GiveWay> comes here with the process's status, A0 and return address on the stack, and this keeps
;; the registers and goes to the process that is chosen. From TOS 1.06 on, <GiveWay> calls this and does the rest.
;;
;; A process that waits goes into <WaitingList>, unless one of its events has happened. When no process can run, the
;; calls and the keyboard are looked at until one can.
SwitchProcess = $E180A6

;; Tells about the mouse: its place, which is the one at the last change of the buttons when that hasn't been told yet,
;; the buttons of the event, or in TOS 1.00 those of now, where <AnsweredButtons> is the same word as <GemButtons>, and
;; the keys Shift, Control and Alternate.
;; In: a7 = the stack, with the return address and the address for these four words
;; Uses: d0-d2, a0-a2
TellMouse = $E181F6

;; Waits for one event.
;; In: a7 = the stack, with the return address, the `EventKind`, a word, and its argument, a long
;; Out: d0 = the event's answer
;; Uses: d1-d2, a0-a2
AwaitOne = $E18252

;; Waits for a key: the AES's `evnt_keybd`.
;; Out: d0 = the key, a word
;; Uses: d1-d2, a0-a2
WaitForKey = $E18280

;; Waits for the mouse's buttons: the AES's `evnt_button`.
;; In: a7 = the stack, with the return address, the number of the clicks, with $100 more to wait until the buttons
;;   aren't as told, the buttons that count, and their state, three words, and the address for what <TellMouse> tells
;; Out: d0 = the number of the clicks
;; Uses: d1-d2, a0-a2
WaitForButton = $E18292

;; Waits until the mouse enters or leaves a rectangle: the AES's `evnt_mouse`.
;; In: a7 = the stack, with the return address, the address of the word and the rectangle for <EventKind::PLACE>, and
;;   the address for what <TellMouse> tells, whose buttons are those of now
;; Out: d0 = 0 when it was so at once, and otherwise the height of the rectangle, which <EventBlock::ANSWER> has kept, a
;;   word
;; Uses: d1-d2, a0-a2
WaitForPlace = $E182D6

;; Waits for a message of 16 bytes: the AES's `evnt_mesag`.
;; In: a7 = the stack, with the return address and the address for it
;; Uses: d0-d2, a0-a2
WaitForMessage = $E18308

;; Waits: the AES's `evnt_timer`.
;; In: a7 = the stack, with the return address and the time in milliseconds, a long
;; Uses: d0-d2, a0-a2
WaitForTime = $E18340

;; Whether the mouse belongs to the process that runs, and is where the process waits for it.
;; In: a7 = the stack, with the return address and the address of the word and the rectangle for <EventKind::PLACE>
;; Out: d0 = 1 or 0
;; Uses: d1-d2, a0-a2
TestPlace = $E1836A

;; Waits until one of several events happens: the AES's `evnt_multi`.
;;
;; What is so already is told at once, for all events together. Only when nothing is, it waits, and then the first that
;; happens ends that. A message has come when the queue has any bytes, and a time of 0 has always passed.
;; In: a7 = the stack, with the return address, the events, `GemEvent`, a word, the addresses of the words and
;;   rectangles for <GemEvent::PLACE_1> and <GemEvent::PLACE_2>, the time in milliseconds, a long, what <MatchButtons>
;;   takes, a long, the address for the message, and the address for the answers: what <TellMouse> tells, the key, and
;;   the number of the clicks, six words
;; Out: d0 = the events that have happened, a word
;; Uses: d1-d2, a0-a2
WaitForEvents = $E183B2

;; Sets how fast two clicks have to follow each other to count as a double click, or only tells it: the AES's
;; `evnt_dclick`.
;; In: a7 = the stack, with the return address, the speed, 0 to 4, and not 0 to set it, two words
;; Out: d0 = the speed, a word
;; Uses: d1-d2, a0-a2
SetClickSpeed = $E186F8

;; Takes a number of the timer's interrupts off the times in <TimerEvents>, and finishes the events whose time has come.
;; In: a7 = the stack, with the return address and the number, a long
;; Uses: d0-d2, a0-a2
HandleTicks = $E18734

;; Takes a lock for the process that runs, when it is free or already its own.
;; In: a7 = the stack, with the return address and the `LockRecord`
;; Out: d0 = 1, or 0 when another process has it
;; Uses: d1-d2, a0-a2
TryLock = $E187A0

;; Starts the event of a lock: it has happened at once when the lock is free.
;; In: a7 = the stack, with the return address, the `EventBlock`, and the `LockRecord`
;; Uses: d0-d2, a0-a2
AwaitLock = $E187DC

;; Gives a lock back, once for each time that it was taken. Then the process that has come last of those that wait gets
;; it.
;; In: a7 = the stack, with the return address and the `LockRecord`
;; Uses: d0-d2, a0-a2
GiveUpLock = $E18816

;; Takes one bracketed part of an alert's text to pieces, which are separated by `|`, and puts them into the objects'
;; texts. A `]` or `|` in a piece is written twice. A piece has at most 31 characters, and the rest of a longer one is
;; left out. Within that rest, a doubled `|` also ends the piece and a doubled `]` the whole part, and what comes next
;; starts with the second one.
;; In: a7 = the stack, with the return address, the alert's tree, the alert's text, the first object for the pieces, a
;;   word, the address of the place behind the `[`, a word that is moved on to the place behind the `]`, and the
;;   addresses for the number of the pieces and for the length of the longest
;; Out: d0 = the last piece's length or the longest one's so far, whichever is larger
;; Uses: d1-d2, a0-a2
ParseAlertPart = $E18862

;; Puts an alert's text into the objects of its tree.
;; In: a7 = the stack, with the return address, the tree, the text, and the addresses for five words: the icon's number,
;;   the number of lines, the longest line's length, the number of buttons, and the width of the buttons, 1 more than
;;   the longest one's text
;; Uses: d0-d2, a0-a2
ParseAlert = $E1895A

;; Gives an alert's objects their places: the icon at the left, the lines beside it, and the buttons in the middle
;; below. All is in characters, which <FixObject> later makes dots, with dots in the high byte.
;; In: a7 = the stack, with the return address, the tree, and five words: whether there is an icon, the number of lines,
;;   the longest line's length, the number of buttons, and the width of a button
;; Uses: d0-d2, a0-a2
LayOutAlert = $E189D2

;; Shows an alert and waits for a button: the AES's `form_alert`.
;;
;; It shows it with nothing else on the screen changing: <LockScreen> keeps the other processes from drawing, and what
;; is under it is kept in the memory for the menus.
;; In: a7 = the stack, with the return address, the number of the default button from 1 on, or 0 for none, a word, and
;;   the text
;; Out: d0 = the number of the button that was chosen, a word
;; Uses: d1-d2, a0-a2
ShowAlert = $E18C08

;; Finds another object in a dialog: the next field that can be typed in, the one before, or the default button.
;; In: a7 = the stack, with the return address, the tree, the object to start from, a word, and what to find, a word: 0
;;   for the next field, 1 for the one before and 2 for the default button
;; Out: d0 = the object, or the one to start from when there is no other, a word
;; Uses: d1-d2, a0-a2
FindField = $E18DEC

;; Handles a dialog's own keys: the AES's `form_keybd`.
;;
;; Return and Enter stand for a click on the default button, and Tab and the arrow keys go to another field.
;; In: a7 = the stack, with the return address, the tree, the field that is typed in, a word, the address of the key,
;;   and the address for the object to go to
;; Out: d0 = 0 when the key ends the dialog, and otherwise 1, a word. A key that was handled is set to 0.
;; Uses: d1-d2, a0-a2
HandleDialogKey = $E18E7E

;; Handles a click on an object of a dialog: the AES's `form_button`.
;;
;; Only an object that can be selected and isn't disabled changes its state. With <ObjectFlag::ONE_OF_GROUP> it becomes
;; selected, and the others of its group no longer are. Without, the mouse is followed until the button is let go, and
;; the state changes when the mouse is in the object then.
;; In: a7 = the stack, with the return address, the tree, the object, the number of clicks, two words, and the address
;;   for the object: that to type in next or that ended the dialog, in which case bit 15 tells a double click on an
;;   object with <ObjectFlag::ENDS_ON_PRESS>. 0 stands for an object that can't be typed in.
;; Out: d0 = 0 when the click ends the dialog, and otherwise 1, a word
;; Uses: d1-d2, a0-a2
HandleDialogButton = $E18F2A

;; Has the user fill in a dialog: the AES's `form_do`.
;;
;; The mouse and the keys belong to the process until the dialog ends.
;; In: a7 = the stack, with the return address, the tree, and the field to type in first, or 0 for the tree's first, a
;;   word
;; Out: d0 = the object that ended the dialog, with bit 15 for a double click on one with <ObjectFlag::ENDS_ON_PRESS>, a
;;   word
;; Uses: d1-d2, a0-a2
RunDialog = $E190A8

;; Does what is needed before a dialog is drawn and after it is done: the AES's `form_dial`.
;; In: a7 = the stack, with the return address, what to do, a word, and the addresses of the small and the large
;;   rectangle: 1 shows a box that grows from the small to the large one, 2 one that shrinks, and 3 has all in the large
;;   one drawn again. 0, which is to reserve the screen, and all else only lets the AES draw on the whole screen, as the
;;   others do too.
;; Uses: d0-d2, a0-a2
PrepareDialog = $E19220

;; Shows an alert whose text is in the AES's own resource.
;; In: a7 = the stack, with the return address, the text's number, a word, the address of what <FormatText> puts into
;;   it, or 0, a long, and the default button, a word
;; Out: d0 = the button that was chosen, from 1 on
;; Uses: d1-d2, a0-a2
ShowSystemAlert = $E19296

;; Shows the alert for an error of a device, and asks whether to try again. <ShowCriticalError> calls it.
;; In: a7 = the stack, with the return address, the error's place in <ErrorTexts>, and the drive, 0 for A, two words
;; Out: d0 = 0 for the first button, `Cancel` or `OK`, and 1 for the second, `Retry`
;; Uses: d1-d2, a0-a2
ShowErrorAlert = $E192E8

;; Shows the alert for an error of GEMDOS: the AES's `form_error`.
;; In: a7 = the stack, with the return address and the error's number as PC-DOS has it, a word: 2 for a file that isn't
;;   found. Numbers above 63 do nothing.
;; Out: d0 = 0 for the first button, and also when nothing was shown, and otherwise 1
;; Uses: d1-d2, a0-a2
ShowGemdosError = $E1935A

;; Finds where the last name of a path begins. After a drive's colon without a `\` it puts one in.
;; In: a7 = the stack, with the return address and the path
;; Out: d0 = the address of the last `\`, or the text's start when it has neither that nor a colon
;; Uses: d1-d2, a0-a2
FindPathEnd = $E193D2

;; Has the user choose a file: the AES's `fsel_input` and `fsel_exinput`.
;;
;; <RunDialog> comes back with every click on an object of the list, its slider or a drive's button, and after handling
;; it the dialog goes on. OK, and up to TOS 1.62 Cancel too, ends it only when the path hasn't been changed: a new path
;; is read first. From TOS 2.05 on Cancel always ends it. The path is copied to a field of 122 bytes without a look at
;; its length.
;; In: a7 = the stack, with the return address, the path with its pattern, the name, the address for the button, a word,
;;   and the title
;; Out: d0 = 1, or 0 when there isn't enough memory. The path and the name are what was chosen, and the button's word is
;;   1 for OK and 0 for Cancel.
;; Uses: d1-d2, a0-a2
RunFileSelector = $E19432

;; Reads a folder and shows its names from the first one on.
;; In: a7 = the stack, with the return address, the path with its pattern, the name in the form of <SplitFileName>, and
;;   the address for the number of names, a word
;; Out: d0 = 1, or 0 when there is no such folder, which an alert tells
;; Uses: d1-d2, a0-a2
ShowSelectorFolder = $E19D10

;; Reads a folder's names into <SelectorNames>: all folders, and the files that fit the pattern. The hidden ones and
;; those of the system are left out.
;; In: a7 = the stack, with the return address, the path with its pattern, the name, the address for the number of
;;   names, a word, and the address for the pattern
;; Out: d0 = 1, or 0 when there is no such folder or drive. With 1 the name is emptied, unless <KeepsName> is set, which
;;   is cleared then.
;; Uses: d1-d2, a0-a2
ReadSelectorFolder = $E19E04

;; Sorts <SelectorNames>. The folders come first, as their mark is the smaller character. It compares names that are
;; half the list apart, then a quarter, and so on.
;; In: a7 = the stack, with the return address, the list and the number of names, a word
;; Uses: d0-d2, a0-a2
SortNames = $E1A01A

;; Shows nine names of the list, and puts the slider where they are.
;; In: a7 = the stack, with the return address and the first name's number, a word
;; Uses: d0-d2, a0-a2
ShowLines = $E1A0E2

;; Puts a text into an object of the file selector and draws it.
;; In: a7 = the stack, with the return address, the object, a word, the text, the address for its place in the object,
;;   and the address for its greatest length, a word
;; Uses: d0-d2, a0-a2
SetSelectorText = $E1A19E

;; Tells how many words of the AES's memory to clear, less 1. That is one more than <GemData> has.
;; Out: d0 = the number, a word
MeasureGemMemory = $E1A1DC

;; Starts GEM, runs the Desktop and the programs until the resolution is to change, and ends GEM.
;;
;; The first process is the program itself. The second is the screen manager, and an accessory takes the third; for more
;; of them, <LoadAccessories> takes memory.
RunGem = $E1A1E8

;; Prepares a `ProcessRecord` record: its input, its queue and an empty name.
PrepareProcess = $E1A766

;; Sets the 68030's cache register.
;; In: a7 = the stack, with the return address and the register's new value, a long
;; Out: d0 = the old value
SetCaches = $E1A7A0

;; Reads the lines of DESKTOP.INF that are needed before the screen is opened, and keeps its text for the Desktop. It
;; looks for the file in the current drive's root and then in that of the drive C. Without it, the text is the one in
;; the ROM.
;;
;; The line `#Z` has the program that is started with the system: `00` or `01` for one that uses GEM, its path, and an
;; `@`. It counts only at the first start. The line `#E` has the resolution and the blitter's use in its second byte.
;; When the resolution was changed from the Desktop, that one goes into the text, and otherwise the text's is taken.
;; Out: d0 = 0 without a file, or when its line `#E` is taken and asks for the current resolution, and otherwise 1, also
;;   when the resolution was changed from the Desktop. Nothing uses it.
ReadStartSettings = $E1A7BE

;; Takes the memory for what is under a menu or an alert, and describes it in <MenuSave>. Up to TOS 1.04 it is a quarter
;; of the screen's bytes, but at least <SMALLEST_SAVE>. In TOS 1.06 and 1.62 it is always <SMALLEST_SAVE>, though the
;; quarter is still worked out. From TOS 2.05 on it is half of the screen's bytes.
MakeMenuSave = $E1AA26

;; Makes the drive C the current one, or without it the drive A.
SetStartDrive = $E1AA96

;; Gives the mouse pointer a shape, which neither <MouseShapeNow> nor <MouseShapeBefore> gets to know.
;; In: a7 = the stack, with the return address and the shape's address
;; Uses: d0-d2, a0-a2
PutMouseShape = $E1AAB2

;; Gives the mouse pointer a shape, and keeps it and the one from before.
;; In: a7 = the stack, with the return address and the shape's address
;; Uses: d0-d2, a0-a2
SetMouseShape = $E1AAEE

;; Changes the mouse pointer: the AES's `graf_mouse`.
;; In: a7 = the stack, with the return address, the number of a shape or of what to do, a word, and the address of the
;;   shape for <OWN_POINTER>
;; Uses: d0-d2, a0-a2
ChangeMouse = $E1AB50

;; Chooses the process for a click: with the left button alone, in <OwnedArea> its owner, on the desktop the owner of
;; window 0, and in the menu bar or on a window the screen manager. With other buttons it is the mouse's owner.
;; In: a7 = the stack, with the return address and the buttons, a word
;; Out: d0 = its `ProcessRecord`
;; Uses: d1-d2, a0-a2
FindMouseOwner = $E1AC3E

;; Takes the first key that waits for a process.
;; In: a7 = the stack, with the return address and the address of <ProcessInput::KEYS>
;; Out: d0 = the key, a word
;; Uses: d1-d2, a0-a2
TakeTypedKey = $E1ACE4

;; Forgets the keys that wait for the process that runs.
;; Uses: d0-d2, a0-a2
DropKeys = $E1AD1A

;; Finishes an event that has happened: adds the answer's low word, and takes the event out of its list.
;; In: a7 = the stack, with the return address, the `EventBlock`, and the answer, a word
;; Uses: d0-d2, a0-a2
AnswerEvent = $E1AD3E

;; Takes over a key and the state of Shift, Control and Alternate, as <ReadKeyboard> has them.
;; In: a7 = the stack, with the return address, the key, or 0, and the state, two words
;; Uses: d0-d2, a0-a2
HandleTypedKey = $E1AD80

;; Gives a process a key: to an event that waits for one, or else into the queue. The queue has room for 8, and further
;; keys are lost.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, and the key, a word
;; Uses: d0-d2, a0-a2
GiveKey = $E1ADA4

;; Takes over the state of the mouse's buttons, and chooses the process for a click with the left one: in <OwnedArea>
;; its owner, on the desktop the owner of window 0, and in the menu bar or on a window the screen manager. When the
;; screen manager is the mouse's owner already, it stays so. From TOS 2.06 on `FindMouseOwner` makes the choice.
;; In: a7 = the stack, with the return address, the buttons, and how often they were clicked, two words
;; Uses: d0-d2, a0-a2
HandleButtons = $E1AE02

;; Whether the mouse's buttons are as an event waits for.
;; In: a7 = the stack, with the return address, the buttons, a word, and four bytes: 0, or 1 to wait until the buttons
;;   aren't as told; the number of clicks; the buttons that count; and their state
;; Out: d0 = 1 when the event has happened, else 0
;; Uses: d1-d2, a0-a2
MatchButtons = $E1AE78

;; Tells the events of a process that wait for the mouse's buttons what these are now, and finishes those that have
;; happened. Their answer is the number of the clicks, but not more than the event has asked for.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, the buttons, and the number of the clicks, words
;; Uses: d0-d2, a0-a2
TellButtons = $E1AED0

;; Takes over the mouse's place. The VDI is asked for it, as the call may be late. Moving more than two pixels ends the
;; wait for another click.
;;
;; For <PlayEvents> the place is the one that the call has: the pointer is drawn there, and the VDI is told.
;;
;; When no button is pressed and the mouse has come to the menu's titles, the screen manager becomes its owner.
;; In: a7 = the stack, with the return address and the place, x and y, words
;; Uses: d0-d2, a0-a2
HandleMouse = $E1AF50

;; Tells the events of a process that wait for the mouse to enter or leave a rectangle where the mouse is, and finishes
;; those that have happened.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, and the place, x and y, words
;; Uses: d0-d2, a0-a2
TellMousePlace = $E1B09E

;; Whether the mouse is where an event waits for it.
;; In: a7 = the stack, with the return address, the `EventBlock`, and the mouse's place, x and y, words
;; Out: d0 = 1 when the event has happened, else 0
;; Uses: d1-d2, a0-a2
MatchPlace = $E1B0E0

;; Prepares a place for <WaitForEvents>: that of an object.
;; In: a7 = the stack, with the return address, the tree, the address for the word and the rectangle, the object, and 1
;;   to wait until the mouse leaves it or 0 until it enters it, two words
;; Uses: d0-d2, a0-a2
SetMousePlace = $E1B154

;; Sets or takes back bits of an object's state.
;; In: a7 = the stack, with the return address, the tree, the object, the bits, `ObjectState`, 1 to set them or 0 to
;;   take them back, 1 to draw the object or 0 not to, and 1 to leave a disabled object alone, five words
;; Out: d0 = 1, or 0 when the object is disabled and was left alone
;; Uses: d1-d2, a0-a2
ChangeObjectState = $E1B17A

;; Selects a title or a line of a menu, or takes its selection back, unless the mouse is still on it.
;; In: a7 = the stack, with the return address, the tree, the object or -1 for none, the one that the mouse was on or is
;;   on now, and 1 to select it or 0 to take it back, three words
;; Out: d0 = 1 when the object was changed, and otherwise 0
;; Uses: d1-d2, a0-a2
ChangeSelected = $E1B1F0

;; Keeps what is under a menu's box, or puts it back on the screen.
;; In: a7 = the stack, with the return address, 1 to keep it or 0 to put it back, a word, the tree, and the box, a word
;; Uses: d0-d2, a0-a2
CopyUnderMenu = $E1B234

;; Shows a menu's title as selected and draws its box, when the title isn't disabled.
;; In: a7 = the stack, with the return address, the tree, and the title, a word
;; Out: d0 = the object that is the menu's box
;; Uses: d1-d2, a0-a2
OpenMenu = $E1B286

;; Follows the mouse through the menus, from when it has come to the titles until the button chooses a line or ends it,
;; or until the mouse goes away while no menu is open.
;; In: a7 = the stack, with the return address and the addresses for the title and the line, two words
;; Out: d0 = 1 when a line that isn't disabled was chosen, and otherwise 0
;; Uses: d1-d2, a0-a2
TrackMenu = $E1B30E

;; Shows a menu's bar, or takes it away: the AES's `menu_bar`.
;;
;; In the first menu it puts the lines for the accessories, behind the first line and the line across. Up to TOS 1.62 it
;; also makes up an event of the button for the screen manager, so that it looks at the new menu. From TOS 2.05 on
;; `ReplaceAwaitedArea` changes the area that the manager waits for, and the call for the button, without one pressed,
;; ends no wait of its.
;; In: a7 = the stack, with the return address, the tree, and not 0 to show it, a word
;; Uses: d0-d2, a0-a2
ShowMenuBar = $E1B5D8

;; Tells the accessories to close, as the program ends.
;; Uses: d0-d2, a0-a2
CloseAccessories = $E1B7AE

;; Gives an accessory a line in the first menu, or a process its name: the AES's `menu_register`.
;; In: a7 = the stack, with the return address, the accessory's process, or -1 to name the process that runs, a word,
;;   and the address of the text
;; Out: d0 = the accessory's number, or -1 when six have one already, a word. For a name it is 1.
;; Uses: d1-d2, a0-a2
RegisterAccessory = $E1B7F6

;; Where the screen manager waits for the mouse to enter or leave a rectangle, has it wait for another one instead.
;; In: a7 = the stack, with the return address, the address of the old `Rectangle` and that of the new one
;; Uses: d0-d1, a0-a1
ReplaceAwaitedArea = $E1B87C

;; Puts a dialog into the middle of the screen under the menu bar, and tells which part of the screen it needs: the
;; AES's `form_center`.
;; In: a7 = the stack, with the return address, the tree, and the address for a `Rectangle`, which gets the dialog's
;;   rectangle with its second frame and its shadow
;; Uses: d0-d2, a0-a2
CenterDialog = $E1B94E

;; Finds a character in a template, and counts the places in front of it.
;; In: a7 = the stack, with the return address, the address in the template, the number of the place there, and the
;;   character, two words
;; Out: d0 = the number of the first place behind the character, or without the character the number of all places
;; Uses: d1-d2, a0-a2
FindInTemplate = $E1BA4E

;; Puts a character into a text, and cuts what then is too long.
;; In: a7 = the stack, with the return address, the text, the place for the character, the character, and the bytes that
;;   the text can have with its 0, three words
;; Uses: d0-d2, a0-a2
InsertCharacter = $E1BA82

;; Finds the place in a template where a character of the text goes. Behind the template's last place it is the one
;; right behind that.
;; In: a7 = the stack, with the return address, the template, and the number of the text's characters in front, a word
;; Out: d0 = the distance from the template's start
;; Uses: d1-d2, a0-a2
FindPlace = $E1BAEA

;; Tells where a character of a text field is on the screen. It takes <FieldDetails>. All fonts count as the normal one.
;; In: a7 = the stack, with the return address, the tree, the object, and the character's distance from the template's
;;   start, two words, and the address for a `Rectangle`
;; Uses: d0-d2, a0-a2
GetCharacterArea = $E1BB5A

;; Draws some characters of a text field, or the cursor. It inverts the cursor's line, so drawing that again takes it
;; away.
;; In: a7 = the stack, with the return address, the tree, the object, the first character's distance from the template's
;;   start, and the number of characters, or 0 for the cursor in front of that character, three words
;; Uses: d0-d2, a0-a2
DrawFieldPart = $E1BBD8

;; Whether a character is in a list, such as `0..9a..z_`, of characters and of ranges. Bytes from $80 on are below 0 for
;; the comparisons.
;; In: a7 = the stack, with the return address, the character, a word, and the list's address
;; Out: d0 = 1 when it is in the list, and otherwise 0
;; Uses: d1-d2, a0-a2
IsInRanges = $E1BC7E

;; Whether a place of a text field takes a character. For some places a small letter becomes a capital.
;;
;; The place's letter tells what it takes. `9`: digits. `A`: capitals and the space. `a`: letters and the space. `N`:
;; digits, capitals and the space. `n`: digits, letters and the space. `f`: digits, letters and `_`. `F`: also `:`, `?`
;; and `*`. `p`: digits, letters, `_`, `:` and `\`. `P`: also `.`, `?` and `*`. `X` and `x`: everything. Small letters
;; become capitals for `F`, `f`, `P`, `p` and `x`.
;; In: a7 = the stack, with the return address, the character's address, and the place's letter, a word
;; Out: d0 = 1 when it is taken, and otherwise 0
;; Uses: d1-d2, a0-a2
IsAllowed = $E1BCC6

;; Tells which part of a text field has the text from a character to its end.
;; In: a7 = the stack, with the return address, the number of the character in <GemMemory::FIELD_TEXT>, a word, and the
;;   addresses for the two distances from the template's start: that of the character and that of the text's end
;; Uses: d0-d2, a0-a2
GetTypedPart = $E1BD78

;; Takes a character out of <GemMemory::FIELD_TEXT>.
;; In: a7 = the stack, with the return address, and the character's number, a word
;; Out: d0 = 0, or 1 when the text ends there
;; Uses: d1-d2, a0-a2
DeleteCharacter = $E1BDC8

;; Shows the cursor in a text field, or takes a key for it: the AES's `objc_edit`.
;; In: a7 = the stack, with the return address; the tree; the object and the key, two words; the address of a word with
;;   the number of the character that the cursor is in front of, which it changes; and a word that is 1 to start, 2 for
;;   a key, 3 to end, or 0 to do nothing
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
EditField = $E1BE20

;; Takes what is needed to draw an object out of its record: its size, its look, and its border, whose place depends on
;; the kind.
;;
;; When <ObjectFlag::INDIRECT_DETAILS> is set, the details lead to the real ones.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the addresses for the details, a long,
;;   the `ObjectState`, the `ObjectKind`, the `ObjectFlag` word, the `Rectangle`, of which only the size is set, and the
;;   thickness of the border, a word
;; Out: d0 = the first byte of the details with its sign, the character of an object that has one
;; Uses: d1-d2, a0-a2
TakeObjectDetails = $E1C18C

;; Calls a routine for an object and those in it, down to a certain depth. Those in an object that is hidden,
;; <ObjectFlag::HIDDEN>, are left out, but it is itself visited.
;;
;; The routine gets the tree, the object, a word, and the object's place on the screen, two words, on the stack.
;; In: a7 = the stack, with the return address, the tree, the first object, and the object to stop at or -1, two words,
;;   the routine's address, the place of what contains the first object, two words, and how many levels to go below the
;;   first object, a word. There is room for the places of 6 levels, though the callers give up to 8.
;; Uses: d0-d2, a0-a2
VisitObjects = $E1C258

;; Finds the object that contains another one: goes along those next to it, until the last one leads back.
;; In: a7 = the stack, with the return address, the tree, and the object, a word
;; Out: d0 = the object, or -1 for the root
;; Uses: d1-d2, a0-a2
FindParent = $E1C364

;; Whether a process has a name or a number.
;; In: a7 = the stack, with the return address, the name's address, or 0 to look at the number, the number, a word, and
;;   the `ProcessRecord`
;; Out: d0 = 1 or 0
;; Uses: d1-d2, a0-a2
IsProcess = $E1C3A8

;; Finds a process by its name or its number.
;; In: a7 = the stack, with the return address, the name's address, or 0 to look for the number, and the number, a word
;; Out: d0 = the `ProcessRecord`, or 0 when there is none
;; Uses: d1-d2, a0-a2
FindProcess = $E1C408

;; Finds a record for a new process, and gives it its number: one of the three in `GemMemory`, or the last memory in
;; <AccessoryRecords>, which it counts then.
;; Out: d0 = the `ProcessRecord`
;; Uses: d1-d2, a0-a2
TakeProcessRecord = $E1C4A4

;; Names a process by a file's name, up to its ending, with spaces behind.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, and the name's address
;; Uses: d0-d2, a0-a2
SetProcessName = $E1C51E

;; Makes a process that is ready to run.
;; In: a7 = the stack, with the return address, the routine that it starts with, the address of its name, and what
;;   <ProcessRecord::START> gets
;; Out: d0 = the `ProcessRecord`
;; Uses: d1-d2, a0-a2
StartProcess = $E1C558

;; Copies bytes into a process's queue or out of it. A message to redraw a part of a window isn't added when there is
;; one for the same window already: that one's rectangle gets larger instead.
;; In: a7 = the stack, with the return address, not 0 to write, a word, the `ProcessRecord`, and the `QueueRequest`
;; Uses: d0-d2, a0-a2
MoveQueueBytes = $E1C5A2

;; Starts the event of reading from a process's queue or of writing to it. It has happened at once when the queue has
;; any bytes, or has the room. Then an event that waits to do the opposite is finished too, without a look at how many
;; bytes or how much room it needs. For a process that doesn't exist, it goes on with the address 0.
;; In: a7 = the stack, with the return address, not 0 to write, a word, the `EventBlock`, and the `QueueRequest`
;; Uses: d0-d2, a0-a2
UseQueue = $E1C68E

;; Changes to the resource of the AES or to that of the Desktop, or copies the text of the ROM's DESKTOP.INF. A resource
;; is prepared when it is chosen for the first time.
;; In: a7 = the stack, with the return address, a word, 0 for the AES's, 1 for the Desktop's, or 3 for the text, and the
;;   address of the program's `GlobalArray`, or for the text that for the copy
;; Out: d0 = for the text, its length
;; Uses: d1-d2, a0-a2
ChooseResource = $E1C784

;; Gives the resources' memory back.
;; Uses: d0-d2, a0-a2
FreeResources = $E1C856

;; Copies the ROM's resources to memory, and marks them as not prepared. Without memory for them it shows a text and
;; waits for a key.
;; Uses: d0-d2, a0-a2
CopyResources = $E1C876

;; Makes pixels of a coordinate or a size in an AES resource. It has a number of characters in the low byte and pixels
;; to add in the high byte, which counts as below 0 from $81 on. 80 characters across, for a column or a width, are the
;; width of the screen.
;; In: a7 = the stack, with the return address, the address of the word, and not 0 for a column or a width or 0 for a
;;   line or a height, a word
;; Uses: d0-d2, a0-a2
ScaleCoordinate = $E1C952

;; Makes pixels of an object's place and size, which a resource has in characters: the AES's `rsrc_obfix`.
;; In: a7 = the stack, with the return address, the tree, and the object, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
FixObject = $E1C9BC

;; Copies one of the AES's own texts to <GemMemory::SEARCH>.
;; In: a7 = the stack, with the return address, and the text's number, a word
;; Out: d0 = the copy's address
;; Uses: d1-d2, a0-a2
FindSystemText = $E1CA10

;; Tells the address of a record or a table's entry in <ResourceNow>.
;; In: a7 = the stack, with the return address, the entry's number, the number of the header's word with the table's
;;   distance, and the bytes of an entry, three words
;; Out: d0 = the address
;; Uses: d1-d2, a0-a2
GetTableEntry = $E1CA4A

;; Tells the address of something in <ResourceNow>.
;; In: a7 = the stack, with the return address, the kind, from <TREE_RESOURCE> to <PICTURES_RESOURCE>, and the number
;;   among its kind, two words
;; Out: d0 = the address, or -1 for another kind. The number isn't checked.
;; Uses: d1-d2, a0-a2
GetResourceAddress = $E1CA78

;; Makes addresses of the trees' distances, and tells the program where the table is.
;; Uses: d0-d2, a0-a2
FixTrees = $E1CBAE

;; Gives all objects of <ResourceNow> their places in pixels, and makes addresses of the distances in their details.
;; Uses: d0-d2, a0-a2
FixObjects = $E1CC0C

;; Makes addresses of the distances in all `EditedText` records, and measures their texts and templates.
;; Uses: d0-d2, a0-a2
FixTexts = $E1CC76

;; Makes addresses of all distances of a kind.
;; In: a7 = the stack, with the return address, the last number, and the kind of the places, two words
;; Uses: d0-d2, a0-a2
FixKind = $E1CD44

;; Makes an address of a distance in the resource.
;; In: a7 = the stack, with the return address, the kind of the place, and its number, two words
;; Out: d0 = 1, or 0 when the place has -1, for nothing
;; Uses: d1-d2, a0-a2
FixOne = $E1CD72

;; Makes an address of a distance from the start of <ResourceNow>.
;; In: a7 = the stack, with the return address, and the address of the long with the distance
;; Out: d0 = 1, or 0 when it is -1, for nothing
;; Uses: d1-d2, a0-a2
FixPlace = $E1CD88

;; Has the routines here work on a program's resource.
;; In: a7 = the stack, with the return address, and the address of the program's `GlobalArray`
;; Uses: d0-d2, a0-a2
ChooseOwner = $E1CDBE

;; Gives back the memory of a program's resource: the AES's `rsrc_free`.
;; In: a7 = the stack, with the return address, and the address of the program's `GlobalArray`
;; Out: d0 = 1, or 0 when GEMDOS refuses
;; Uses: d1-d2, a0-a2
FreeResource = $E1CDE0

;; Tells the address of something in a program's resource: the AES's `rsrc_gaddr`.
;; In: a7 = the stack, with the return address, the address of the program's `GlobalArray`, the kind, from
;;   <TREE_RESOURCE> on, and the number, two words, and the address for the answer
;; Out: d0 = 1, or 0 for an unknown kind
;; Uses: d1-d2, a0-a2
FindResource = $E1CE14

;; Writes a long to a place in a program's resource: the AES's `rsrc_saddr`.
;; In: a7 = the stack, with the return address, the address of the program's `GlobalArray`, the kind of the place, from
;;   <TREE_RESOURCE> on, and its number, two words, and the long
;; Out: d0 = 1, or 0 for an unknown kind
;; Uses: d1-d2, a0-a2
SetResource = $E1CE4A

;; Finds a resource file, takes memory for it, and reads it. Of a file that can't be read the memory isn't given back.
;; In: a7 = the stack, with the return address, the address of the program's `GlobalArray`, and that of the file's name
;; Out: d0 = 1, or 0 when it failed
;; Uses: d1-d2, a0-a2
ReadResource = $E1CE86

;; Gives a resource in memory to <ResourceOwner>, and makes addresses of its distances except for those in the objects.
;; In: a7 = the stack, with the return address, the resource's address, which <ResourceNow> has too, and its size, a
;;   word
;; Uses: d0-d2, a0-a2
AttachResource = $E1CF6A

;; Does the rest for a program's resource: <FixObjects>.
;; In: a7 = the stack, with the return address, and the address of the program's `GlobalArray`
;; Uses: d0-d2, a0-a2
FitResource = $E1D02C

;; Loads a resource file for a program: the AES's `rsrc_load`.
;; In: a7 = the stack, with the return address, the address of the program's `GlobalArray`, and that of the file's name
;; Out: d0 = 1, or 0 when it failed
;; Uses: d1-d2, a0-a2
LoadResource = $E1D040

;; Tells the folder of the clipboard: the AES's `scrp_read`.
;; In: a7 = the stack, with the return address, and the address for the path
;; Uses: d0-d2, a0-a2
GetScrapPath = $E1D06E

;; Sets the folder of the clipboard: the AES's `scrp_write`. The path isn't cut to the room of <GemMemory::SCRAP_PATH>.
;; In: a7 = the stack, with the return address, and the path's address
;; Uses: d0-d2, a0-a2
SetScrapPath = $E1D088

;; Tells the path and the command line of the program: the AES's `shel_read`. It copies 128 bytes for each.
;; In: a7 = the stack, with the return address, and the addresses for the path and the command line
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
ReadProgramToRun = $E1D0A2

;; Sets the program that runs when this one ends: the AES's `shel_write`.
;; In: a7 = the stack, with the return address, not 0 to run it or 0 to return to the Desktop, not 0 when it uses GEM,
;;   and a word that isn't used, all three words, and the addresses of its path and its command line, 128 bytes each
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
SetProgramToRun = $E1D0D8

;; Copies from <GemMemory::DESKTOP_TEXT>: the AES's `shel_get`.
;; In: a7 = the stack, with the return address, the address for the text, and the number of bytes, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
GetDesktopText = $E1D128

;; Copies to <GemMemory::DESKTOP_TEXT>: the AES's `shel_put`. The number of bytes isn't checked.
;; In: a7 = the stack, with the return address, the text's address, and the number of bytes, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
PutDesktopText = $E1D148

;; Prepares the screen for GEM: takes the critical errors and the memory for menus, and shows the bee for a mouse
;; pointer.
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
SwitchToGraphics = $E1D168

;; Prepares the screen for a program that doesn't use GEM, and gives back what <SwitchToGraphics> has taken.
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
SwitchToText = $E1D1B2

;; Puts a text into the line at the top of the screen and draws objects of <TitleTree>. The text itself is changed to
;; capitals. Without graphics it does nothing.
;; In: a7 = the stack, with the return address, the text's address, the object to draw, and how many levels below it,
;;   two words
;; Uses: d0-d2, a0-a2
DrawTitleObject = $E1D1EE

;; Draws the line at the top with a text, its box included, but not what is behind the windows. The AES doesn't use
;; this.
;; In: a7 = the stack, with the return address and the text's address
;; Uses: d0-d2, a0-a2
DrawTitleText = $E1D24C

;; Finds the name at the end of a path.
;;
;; Up to TOS 1.04, the search starts at the character behind the final 0. When that is a `\` or `:`, the answer is
;; wrong.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = the address behind the last `\` or `:`, or the path's own
;; Uses: d1-d2, a0-a2
FindFileName = $E1D276

;; Finds a variable in the AES's environment: the AES's `shel_envrn`. An environment is a row of texts that ends with an
;; empty one. The search ends only where another 0 follows that one's: when what is behind the environment isn't 0, it
;; reads on.
;;
;; The last character isn't really compared: `cmpm` steps past one that is different, and the name is at its end then.
;; So `PATHS=...` is also found as `PATH=`, and the text from there on starts with the `=`. When a text ends before the
;; name's last character, the text after it isn't looked at. When it ends just there, such as `PATH` without the `=`,
;; the answer is the text after it.
;; In: a7 = the stack, with the return address, the address for the answer, which is the address behind the name or 0,
;;   and the address of the name with its `=`
;; Uses: d0-d2, a0-a2
FindVariable = $E1D2A8

;; Joins one of the folders of the environment's `PATH=` with a file's name. The folders are separated by `;` or `,`.
;; In: a7 = the stack, with the return address, the folder's number, a word, the address for the path, and that of the
;;   name
;; Out: d0 = the next folder's number, or 0 when there is none with this number
;; Uses: d1-d2, a0-a2
FindPathEntry = $E1D2EC

;; Looks for the file <SearchedPath>.
;; In: a7 = the stack, with the return address, and the address of a routine that is first called with the path's
;;   address on the stack, or 0
;; Out: d0 = 1 when the file is there, and otherwise 0
;; Uses: d1-d2, a0-a2
TryFile = $E1D3C6

;; Looks for a file in the program's folder, then at the given path, and then in the folders of the environment's
;; `PATH=`: the AES's `shel_find`.
;; In: a7 = the stack, with the return address, the address of the path, in whose place the one of the file is put, and
;;   the address of a routine for each path, or 0
;; Out: d0 = 1 when it is found, and otherwise 0
;; Uses: d1-d2, a0-a2
FindProgramFile = $E1D3FA

;; Runs the Desktop and the programs by turns, until GEM ends or the resolution changes.
;; Uses: d0-d2, a0-a2
RunShell = $E1D4F4

;; Takes the links out of the objects of a tree.
;; In: a7 = the stack, with the return address, the number of the objects, a word, and the tree
;; Uses: d0-d2, a0-a2
ClearTree = $E1D70C

;; Puts an object into another one, behind those that are in it. With a -1 for one of the two it does nothing.
;; In: a7 = the stack, with the return address, the tree, the object that is to contain it, and the object, two words
;; Uses: d0-d2, a0-a2
AppendObject = $E1D75C

;; Makes the record of a new window. Its name, its information line and its rectangles aren't set. From TOS 2.05 on, it
;; also gets the colors that `TopWindowColors` and `LowWindowColors` have now.
;; In: a7 = the stack, with the return address, the `ProcessRecord` of its program, and the window and its parts,
;;   `WindowPart`, two words
;; Uses: d0-d2, a0-a2
StartWindowRecord = $E1D7D6

;; Tells the address of one of a window's rectangles.
;; In: a7 = the stack, with the return address, which one, `WindowPlace`, and the window, two words
;; Out: d0 = the address
;; Uses: d1-d2, a0-a2
FindWindowPlace = $E1D868

;; Copies one of a window's rectangles.
;; In: a7 = the stack, with the return address, which one, `WindowPlace`, and the window, two words, and the address for
;;   the `Rectangle`
;; Uses: d0-d2, a0-a2
GetWindowPlace = $E1D8E6

;; Sets one of a window's rectangles.
;; In: a7 = the stack, with the return address, which one, `WindowPlace`, and the window, two words, and the address of
;;   the `Rectangle`
;; Uses: d0-d2, a0-a2
SetWindowPlace = $E1D932

;; Gives an object of <BorderObjects> the color that a window has for it. Only objects of the kind
;; <ObjectKind::BOXED_TEXT> have their own word for it; the others keep the character that is with it.
;; In: a7 = the stack, with the return address; the object, a word, `WindowObject`; the address of the `WindowRecord`;
;;   and 1 when the window is on top, or else 0, a word
;; Uses: d0-d1, a0
ColorBorder = $E1D952

;; Puts an object with nothing in it into <BorderObjects>.
;; In: a7 = the stack, with the return address, the object that is to contain it and the object, two words,
;;   `WindowObject`, and its rectangle
;; Uses: d0-d2, a0-a2
PlaceBorder = $E1D9C4

;; Puts an object into <BorderObjects> that is as wide or as high as a bar.
;; In: a7 = the stack, with the return address, and nine words: 1 for the bar at the right or 0 for the one at the
;;   bottom, the object that is to contain it, the object, its place in the bar at the right, its place in the one at
;;   the bottom, its width at the bottom, and its height at the right
;; Uses: d0-d2, a0-a2
PlaceInBar = $E1DA14

;; Draws a tree wherever a window can be seen. The window on top is drawn as a whole, even where it is outside of the
;; given rectangle, when the two have anything in common.
;; In: a7 = the stack, with the return address, the window, a word, the tree, the object to draw and how many levels
;;   below it, two words, and the address of a `Rectangle` to keep to, or 0
;; Uses: d0-d2, a0-a2
DrawInWindow = $E1DA68

;; Draws what is behind the windows, the program's tree or a plain area. It makes the rectangle that it is given 2
;; pixels wider and higher, for a window's shadow.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
;; Uses: d0-d2, a0-a2
DrawDesktop = $E1DB20

;; Draws the borders of a window where it can be seen.
;; In: a7 = the stack, with the return address, and four words: the window, the object to draw, `WindowObject`, how many
;;   levels below it, and 1 to draw all of the window or 0 to keep to the rectangle of <SetDrawingArea>, 2 pixels wider
;;   and higher
;; Uses: d0-d2, a0-a2
DrawWindow = $E1DB72

;; Sets a window's title or its information line, and draws it.
;; In: a7 = the stack, with the return address, the window, the object, <WindowObject::TITLE> or <WindowObject::INFO>,
;;   two words, and the text's address
;; Uses: d0-d2, a0-a2
SetWindowText = $E1DBD0

;; Tells where a slider is in its track.
;; In: a7 = the stack, with the return address; five words: 1 for the bar at the right or 0 for the one at the bottom,
;;   the track's length, the slider's place and its size, both 0 to 1000, with -1 for the smallest size, and the
;;   smallest size in pixels; and two addresses for the `Rectangle`, the first for the bar at the right and the second
;;   for the one at the bottom
;; Uses: d0-d2, a0-a2
PlaceSlider = $E1DC34

;; Puts a bar with two arrows and a slider into <BorderObjects>. For another window than the one on top it stays empty.
;; In: a7 = the stack, with the return address, and nine words: the window's parts, `WindowPart`, whether it is on top,
;;   the bar, <WindowObject::BAR_Y> or <WindowObject::BAR_X>, the slider's place and its size, or from TOS 2.05 on in
;;   the room of these two the address of the `WindowRecord`, and the bar's rectangle
;; Uses: d0-d2, a0-a2
BuildBar = $E1DCD0

;; Gives the keyboard and the mouse to the program of the window on top, or without a window to that of the desktop.
;; Uses: d0-d2, a0-a2
GiveTopWindowMouse = $E1DF5A

;; Makes <BorderObjects> the borders of a window. The boxes to close it and for the full size, the sign in the size box
;; and the bars' contents are only there for the window on top. For window -1 it does nothing.
;; In: a7 = the stack, with the return address, and the window, a word
;; Uses: d0-d2, a0-a2
BuildBorders = $E1DFB0

;; Makes a `GemMessage` and sends it to a program.
;; In: a7 = the stack, with the return address, the address of the room for the message, and seven words: its kind,
;;   `GemMessageKind`, the program's number, the window, and four words
;; Uses: d0-d2, a0-a2
SendMessage = $E1E2EA

;; Sends a window's program the message <GemMessageKind::REDRAW> for the part of a rectangle that is within the smallest
;; rectangle around all pieces of the window that can be seen. When they have nothing in common, or the rectangle has
;; nothing in common with the window's work area, it sends nothing.
;; In: a7 = the stack, with the return address, the window, a word, and the address of the `Rectangle`
;; Uses: d0-d2, a0-a2
SendRedraw = $E1E35C

;; Cuts a rectangle to the desktop, for <MoveOnScreen>. When its left border was one pixel outside, the first column of
;; the other one is left out as well.
;; In: a7 = the stack, with the return address, the address of the `Rectangle`, and that of the other one
;; Out: d0 = 1 when it was outside at the left by one pixel, and otherwise 0
;; Uses: d1-d2, a0-a2
CutAtLeft = $E1E400

;; Moves the picture of the window on top to its new place, when all of it that is needed is on the screen.
;; In: a7 = the stack, with the return address, the window, a word, the address for the highest window that has to be
;;   drawn, 0 for all, and the address for the `Rectangle` that has to be drawn
;; Out: d0 = 1 when it was moved, or 0 when it has to be drawn at its new place. While <StopsWindows> is set, D0 and the
;;   two answers aren't set.
;; Uses: d1-d2, a0-a2
MoveOnScreen = $E1E43E

;; Draws the borders of some windows in a rectangle, and tells their programs to draw the rest, from the highest one
;; down.
;; In: a7 = the stack, with the return address; the lowest window to draw, a word, or 0 for the lowest of all; the
;;   address of the `Rectangle`, which is cut to the desktop; and the highest window, or 0 for the highest of all, and 1
;;   to leave out the one on top, two words
;; Uses: d0-d2, a0-a2
RedrawWindows = $E1E578

;; Gives a window another place or size, or shows a change of the windows' order, and draws what that uncovers.
;; <WindowObjects> already has the new order.
;;
;; The caller's rectangle can be changed.
;; In: a7 = the stack, with the return address, the window, a word, and the address of its new `Rectangle`
;; Uses: d0-d2, a0-a2
ChangeWindow = $E1E63A

;; Tells the next piece of a window that can be seen, for `wind_get`.
;; In: a7 = the stack, with the return address, the window, a word, the address of the `VisiblePiece` to start from,
;;   that of a `Rectangle` to keep to, and the address for the `Rectangle`, whose width and height are 0 when there is
;;   no more
;; Uses: d0-d2, a0-a2
GetNextPiece = $E1E944

;; Tells the smallest rectangle that has all pieces of a window in it.
;; In: a7 = the stack, with the return address, the address of the first `VisiblePiece` or 0, and the address for the
;;   `Rectangle`
;; Out: d0 = 1, or 0 when there are none
;; Uses: d1-d2, a0-a2
UnitePieces = $E1E9A4

;; Starts without windows: puts all pieces into <FreePieces>, and prepares <WindowObjects>, <BorderObjects> and window
;; 0, the desktop.
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
StartWindows = $E1E9EE

;; Sets the colors that new windows get, and then does <StartWindows>. On top, the title and the two sliders' tracks
;; have a pattern.
;; Uses: d0-d2, a0-a2
StartWindowColors = $E1EC2C

;; Takes a window, but doesn't show it: the AES's `wind_create`.
;; In: a7 = the stack, with the return address, its parts, `WindowPart`, a word, and the address of its largest
;;   `Rectangle`
;; Out: d0 = the window's number, or -1 when there are eight already, with the desktop
;; Uses: d1-d2, a0-a2
CreateWindow = $E1EC82

;; Puts a window on top, or takes it from the screen.
;; In: a7 = the stack, with the return address, the window, a word, the address of its new `Rectangle`, and 1 to show it
;;   or 0 to take it away, a word
;; Uses: d0-d2, a0-a2
ShowWindow = $E1ED06

;; Shows a window: the AES's `wind_open`.
;; In: a7 = the stack, with the return address, the window, a word, and the address of its `Rectangle`
;; Uses: d0-d2, a0-a2
OpenWindow = $E1ED84

;; Takes a window from the screen: the AES's `wind_close`.
;; In: a7 = the stack, with the return address, and the window, a word
;; Uses: d0-d2, a0-a2
CloseWindow = $E1ED9E

;; Gives a window back: the AES's `wind_delete`. It only sets free its record, and doesn't close it.
;; In: a7 = the stack, with the return address, and the window, a word
;; Uses: d0-d2, a0-a2
DeleteWindow = $E1EDB8

;; Tells something about a window: the AES's `wind_get`.
;; In: a7 = the stack, with the return address, the window and the `WindowField`, two words, and the address for up to
;;   four words
;; Uses: d0-d2, a0-a2
GetWindowField = $E1EDD6

;; Changes something of a window: the AES's `wind_set`.
;; In: a7 = the stack, with the return address, the window and the `WindowField`, two words, and the address of up to
;;   four words. Some fields change these.
;; Uses: d0-d2, a0-a2
SetWindowField = $E1EEF4

;; Finds the window that is at a place of the screen: the AES's `wind_find`.
;; In: a7 = the stack, with the return address, and the column and the line, two words
;; Out: d0 = the window, or 0 for the desktop
;; Uses: d1-d2, a0-a2
FindWindowAt = $E1F142

;; Takes or gives back the right to draw on the screen, or the mouse: the AES's `wind_update`.
;; In: a7 = the stack, with the return address, and a word: 1 to take the screen, for which it waits, 0 to give it back,
;;   3 to take the mouse, or 2 to give that back
;; Uses: d0-d2, a0-a2
LockScreen = $E1F164

;; Tells the rectangle of a window whose program needs a certain part, or that part of a certain window: the AES's
;; `wind_calc`.
;; In: a7 = the stack, with the return address; 0 for the whole window or 1 for its program's part, the window's parts,
;;   `WindowPart`, and the four words of the other rectangle; and the addresses for the four words of the answer
;; Uses: d0-d2, a0-a2
FindWindowSize = $E1F1C0

;; Brings everything back in order that a program may have left behind: closes the windows, takes away the menu, gives
;; the mouse to the screen manager, and gives back the right to draw.
;; Uses: d0-d2, a0-a2
ResetWindows = $E1F276

;; Takes a `VisiblePiece` that isn't used.
;; Out: d0 = its address, or 0 when there is none
;; Uses: d1-d2, a0-a2
TakePiece = $E1F2BA

;; Makes the piece at one side of a window that covers a part of another piece. It doesn't look whether there is a free
;; `VisiblePiece`, and would write to the address 0.
;; In: a7 = the stack, with the return address, the side, a word, 0 above, 1 at the left, 2 at the right and 3 below,
;;   the covering window's place as a `VisiblePiece`, and the covered piece
;; Out: d0 = the new piece, whose next one is the covered one
;; Uses: d1-d2, a0-a2
MakePiece = $E1F2DC

;; Cuts a window's place out of a piece of a lower window: the piece is replaced by up to four around the place.
;; In: a7 = the stack, with the return address, the place as a `VisiblePiece`, the piece, and the piece before it, or
;;   the address where the list starts
;; Out: d0 = the last of the new pieces, or what the third argument has been when nothing of the piece is left, or 0
;;   when the two have nothing in common
;; Uses: d1-d2, a0-a2
SplitPiece = $E1F3C8

;; Cuts <CoveringPiece> out of a window's visible pieces, and notes in the bit 1 of <WindowRecord::FLAGS> when that has
;; changed them. <VisitObjects> calls it for each window below another.
;; In: a7 = the stack, with the return address, the tree, and the window, a word
;; Uses: d0-d2, a0-a2
CutPieces = $E1F4C4

;; Gives a window its visible pieces anew: a single one for its whole place, which is cut out of those of all lower
;; windows. A window without a size gets none. <VisitObjects> calls it for each window from the lowest up.
;; In: a7 = the stack, with the return address, the tree, and the window, a word
;; Uses: d0-d2, a0-a2
FindPieces = $E1F522

;; Tells whether the cartridge has programs, and starts with the first one: sets <CartridgeProgram>.
;; Out: d0 = 1, or 0 when there are none
;; Uses: d1-d2, a0-a2
FindCartridgePrograms = $E1F5E4

;; Goes to the next program of the cartridge.
;; In: a7 = the stack, with the return address, and a word: 1 to fill in <CartridgeMatch>, or 0
;; Out: d0 = the address of the program's `Application`, or 0 after the last one
;; Uses: d1-d2, a0-a2
NextCartridgeProgram = $E1F61E

;; Finds the first program of the cartridge, as `Fsfirst` does with a file.
;; In: a7 = the stack, with the return address and the address for the `FileMatch`
;; Out: d0 = 1, or 0 when there is none, with an error in <GemdosAnswer>
;; Uses: d1-d2, a0-a2
FindFirstCartridge = $E1F68E

;; Finds the next program of the cartridge, as `Fsnext` does with a file.
;; Out: d0 = 1, or 0 when there is none, with an error in <GemdosAnswer>
;; Uses: d1-d2, a0-a2
FindNextCartridge = $E1F6A4

;; Starts the cartridge's accessories, `*.ACC`, as long as there is room for processes.
;; Out: d0 = how many it has started
;; Uses: d1-d2, a0-a2
LoadCartridgeAccessories = $E1F6C8

;; Runs a program of the cartridge until it ends. The name must be one that it has.
;; In: a7 = the stack, with the return address, the program's name, and the command line's address
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
RunCartridgeProgram = $E1F74A

;; Tells whether a program is one of the cartridge's, by its name.
;; In: a7 = the stack, with the return address, and the address of the program's path
;; Out: d0 = 1 when the cartridge has a program with this name, or else 0
;; Uses: d1-d2, a0-a2
IsOnCartridge = $E1F7C8

;; Calls the routine of an `OwnDrawing` with the address of its `DrawingRequest`.
;; In: a7 = the stack, with the return address, the routine's address, and that of the request
;; Out: d0 = the routine's answer
CallWithRequest = $E1F810

;; Puts a text into the places of a template, from the left, or for a text that lies at the right from its end. A text
;; that starts with `@` is made empty.
;; In: a7 = the stack, with the return address; how the text lies, <EditedText::ALIGN>, a word; and the addresses of the
;;   text, the template and the room for the line
;; Uses: d0-d2, a0-a2
FillTemplate = $E1F824

;; Has a program's routine draw an object of the kind <ObjectKind::OWN_DRAWING>.
;; In: a7 = the stack, with the return address, the tree, the object, a word, the address of its `Rectangle` on the
;;   screen, that of its `OwnDrawing`, and the state before and now, two words
;; Out: d0 = what the routine answers: the bits of the state that still have to be shown
;; Uses: d1-d2, a0-a2
CallOwnDrawing = $E1F8DA

;; Draws one object, without what it contains. <DrawObjects> has it called for each.
;; In: a7 = the stack, with the return address, the tree, the object, and its place on the screen, the column and the
;;   line, three words
;; Uses: d0-d2, a0-a2
DrawObject = $E1F932

;; Draws an object and what it contains: the AES's `objc_draw`.
;; In: a7 = the stack, with the return address, the tree, the object, and how many levels below it are drawn as well,
;;   two words
;; Uses: d0-d2, a0-a2
DrawObjects = $E1FFF2

;; Finds the object that is at a place of the screen: the AES's `objc_find`. Of objects that lie over each other it is
;; the last one, which is drawn on top.
;; In: a7 = the stack, with the return address, the tree, the object to start from, how many levels below it are looked
;;   at, and the column and the line, four words
;; Out: d0 = the object, or -1 for none
;; Uses: d1-d2, a0-a2
FindObject = $E20092

;; Puts an object into another one, behind those that are in it: the AES's `objc_add`. With a -1 for one of the two it
;; does nothing.
;; In: a7 = the stack, with the return address, the tree, the object that is to contain it, and the object, two words
;; Uses: d0-d2, a0-a2
AddObject = $E201C2

;; Takes an object out of the one that contains it: the AES's `objc_delete`. The root can't be taken out.
;; In: a7 = the stack, with the return address, the tree, and the object, a word
;; Uses: d0-d2, a0-a2
RemoveObject = $E2022E

;; Moves an object to another place among those in the same object: the AES's `objc_order`. An object that is alone
;; there gets lost: the one that contains it no longer has a last one.
;; In: a7 = the stack, with the return address, the tree, the object, and its new place, 0 for the first and -1 for the
;;   last, two words
;; Uses: d0-d2, a0-a2
ReorderObject = $E202DC

;; Gives an object a new state, and draws it when asked to: the AES's `objc_change`. Nothing happens when it has that
;; state already or its details are -1.
;;
;; When it becomes selected or no longer is, its inside is only inverted, and what else has changed isn't shown. Icons
;; are drawn as a whole, and so are objects with a routine of their own, which draws them.
;; In: a7 = the stack, with the return address, the tree, the object, the new state, `ObjectState`, and 1 to draw it or
;;   0 not to, three words
;; Uses: d0-d2, a0-a2
ChangeObject = $E203BA

;; Tells an object's state and its flags.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address for the flags,
;;   `ObjectFlag`, a word
;; Out: d0 = the state, `ObjectState`
;; Uses: d1-d2, a0-a2
GetObjectState = $E204F6

;; Tells where an object is on the screen.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address for a `Rectangle`
;; Uses: d0-d2, a0-a2
GetObjectArea = $E2052A

;; Tells an object's rectangle within the object that contains it.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address for a `Rectangle`
;; Uses: d0-d2, a0-a2
GetObjectPlace = $E20582

;; Sets an object's rectangle within the object that contains it.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address of a `Rectangle`
;; Uses: d0-d2, a0-a2
SetObjectPlace = $E205AE

;; Tells an object's place on the screen: the AES's `objc_offset`. It adds up the places of all objects that contain it.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the addresses for the column and the
;;   line
;; Uses: d0-d2, a0-a2
FindObjectPlace = $E205DA

;; Finds the object that is in front of another one in the same object. When the other one isn't in it, this doesn't
;; end.
;; In: a7 = the stack, with the return address, the tree, the object that contains them, and the other one, two words
;; Out: d0 = the object, or -1 when the other one is the first
;; Uses: d1-d2, a0-a2
FindObjectBefore = $E2063E

;; Moves the four sides of a rectangle inwards, or with a number below 0 outwards.
ShrinkRectangle = $E2068C

;; Fills a rectangle with a color and a pattern, which replace what was there.
;; In: a7 = the stack, with the return address, the color and the pattern, 0 to 7, which are words, and the address of a
;;   `Rectangle`
FillArea = $E206A0

;; Finds where a text goes in a rectangle, and cuts it to the rectangle's width. It leaves the text's words in
;; <VdiWords> for <DrawLettersAt>.
;; In: a7 = the stack, with the return address; how the text lies, as <EditedText::ALIGN>, and the font, which are
;;   words; the address of the text; the width and the height of the room; and the address of a `Rectangle`, which has
;;   the room's place and size
;; Out: d0 = the characters that fit, 0 for none or another font; the `Rectangle` has the text's place and size
PlaceText = $E206E8

;; Draws a text in a rectangle.
;; In: a7 = the stack, with the return address; how the text lies, as <EditedText::ALIGN>, and the font, which are
;;   words; the address of the text; and that of a `Rectangle`
DrawTextIn = $E20756

;; Takes the word with the colors of an object apart. From the highest bits down it has the border's color, 4 bits, the
;; text's, 4 bits, a bit for text that replaces its background, the pattern, 3 bits, and the color inside, 4 bits.
SplitColors = $E2079A

;; Draws an icon: its mask in the color of the background, its picture in the other color, its letter, and its name in a
;; box of the background's color. For a selected icon the two colors are exchanged.
;;
;; With <ObjectState::WITHOUT_MASK> in the state, when the background's color is 0, the mask and the box are left out.
;; In: a7 = the stack, with the return address; the state, `ObjectState`, a word; the addresses of the mask, the picture
;;   and the name; <IconDetails::LETTER>, <IconDetails::LETTER_X> and <IconDetails::LETTER_Y>; and the addresses of two
;;   rectangles, those of the picture and of the name
DrawIcon = $E207F4

;; Draws the mask or the picture of an icon: the pixels of its set bits.
;; In: a3 = the `Rectangle` of the place; d0 = the picture's address; d1 = the color of the bits that are 0, which isn't
;;   drawn; d2 = that of the set bits
;; Uses: d0-d2, a0-a2
DrawIconPart = $E208A6

;; Draws the frame of a rectangle, as many pixels thick as it is told: to the inside, or for a number below 0 to the
;; outside, and then with one more on the rectangle's edge. 0 draws nothing.
;; In: a7 = the stack, with the return address, a `Rectangle`, and the thickness, a word
DrawFrame = $E208E0

;; Has drawing keep to a rectangle, or with a width or a height of 0 draw everywhere.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
;; Out: d0 = 1
SetDrawingArea = $E20940

;; Tells the rectangle that drawing keeps to.
;; In: a7 = the stack, with the return address and the address for a `Rectangle`
GetDrawingArea = $E20992

;; Whether some of a rectangle can be seen in the one of <SetDrawingArea>. One that ends just before its left or its top
;; edge counts as well.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
;; Out: d0 = 1 when some of it can be seen or drawing goes everywhere, and otherwise 0
IsInClip = $E209B0

;; Draws dotted lines from point to point, as the outline of an icon that is dragged.
;; In: a7 = the stack, with the return address; the column and the line that are added to each point, and the number of
;;   the points, which are words; and the address of the points
DrawOutline = $E209F4

;; Draws a line.
;; In: a7 = the stack, with the return address and the line's two ends, four words
DrawStraightLine = $E20A1E

;; Sets how the VDI combines what it draws with the screen, and the color of text or lines. It keeps the first of
;; <VdiWords>.
;; In: a7 = the stack, with the return address; 1 for text and 0 for lines; how to combine, from <REPLACE_MODE> to
;;   <INVERT_MODE>; and the color: words
SetColors = $E20A3E

;; Puts the corners of a rectangle into <VdiPoints>, the first one again at the end, so that they are five points.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
SetCorners = $E20AB6

;; Draws the outline of a rectangle, one pixel thick.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
DrawEdge = $E20ADC

;; Describes a picture in memory of one plane, or the screen.
;; In: a7 = the stack, with the return address; the address of a `MemoryForm`; the picture's address, or 0 for the
;;   screen; the bytes of its lines, and the number of the lines, which are words
SetForm = $E20AF6

;; Copies pixels between a picture and the screen, or on the screen.
;; In: a7 = the stack, with the return address; the source: its address, or 0 for the screen, the first column and line,
;;   and the bytes of its lines; the target in the same way; the width and the height; the way to combine them; and two
;;   words of colors, for the bits that are set and those that are 0. When the first color is -1, all planes are copied,
;;   and otherwise one plane is drawn in these colors.
CopyPixels = $E20B32

;; Copies a part of the screen to another place on the screen.
;; In: a7 = the stack, with the return address; the way to combine the two, a word; and three pairs of words: the first
;;   column and line of the source, those of the target, and the width and the height
CopyOnScreen = $E20BBC

;; Converts a picture of one plane from the VDI's standard form to that of the screen.
;; In: a7 = the stack, with the return address; the address of the picture and the bytes of its lines; the address for
;;   the converted one and the bytes of its lines, which can be the same; and the number of the lines
;; Uses: d0-d3, a0-a2
ConvertPicture = $E20BE0

;; Works out the AES's measures from what the VDI has told about the screen, and sets the drawing to known values.
;; Uses: d0-d2, a0-a3
MeasureScreen = $E20C2A

;; Fills a rectangle with a pattern in the color that was set last.
;; In: a7 = the stack, with the return address; how to combine it with the screen; the kind of the fill, `FillKind`; the
;;   pattern's number; and the column, the line, the width and the height of the rectangle: words
FillWithPattern = $E20DD4

;; Makes words of a text in <VdiWords>, and tells how many of its characters fit into a width.
;; In: a7 = the stack, with the return address; the font, a word; the address of the text; and three addresses of words:
;;   the room's width, the room's height, and one for the answer
;; Out: d0 = the characters that fit, 0 when the font is another or higher than the room; the width and the height are
;;   those of the text, but are left as they are when they are smaller, and 0 for another font
FitText = $E20E5E

;; Draws the characters in <VdiWords>.
;; In: a7 = the stack, with the return address; the font; the column and the line of the place; and the number of the
;;   characters: words. With another font than <NORMAL_FONT> or <SMALL_FONT>, the one from before is used, and the line
;;   is that of the characters' foot.
DrawLettersAt = $E20EC8

;; The normal font for <DrawLettersAt>: where its baseline and then its measures are, and the height to set.
NormalFont = $E20F3A

;; The same for the small font.
SmallFont = $E20F52

;; Draws the dotted outline of a rectangle, as while a window or a box is moved.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
DrawDottedBox = $E20F6A

;; Draws the four corners of a rectangle with dotted lines, each two boxes wide and high.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
DrawDottedCorners = $E20F92

;; Draws dotted lines from point to point. The pattern's start depends on the line's place, so that two lines at the
;; same place cancel each other when they are drawn by inverting.
;; In: a7 = the stack, with the return address, the number of the points, a word, and their address
DrawDottedLines = $E20FFC

;; Half the difference between a side of a rectangle and one of another size.
;; In: a3 = the rectangle, d2 = 0 for the width and 2 for the height, a7 = the stack, where <FindMiddle> has the size
;; Out: d0 = the difference, a word
;; Uses: d1
HalfDifference = $E21066

;; Finds where a box is in the middle of a rectangle, and the steps from there to the rectangle's corner.
;; In: a7 = the stack, with the return address, the box's width and height, a long, the rectangle, and the addresses for
;;   five words: the box's place, two words, and what <ChooseSteps> tells
;; Uses: d0-d2, a0-a2
FindMiddle = $E21076

;; Takes the arguments of <GrowBox> and <ShrinkBox> and works out what they need. The five words go to the place of the
;; caller's registers D2, D3 and D4 on the stack.
;; In: a7 = the stack of its caller, with the return address, nine registers, the caller's return address, and the
;;   addresses of the small and the large rectangle
;; Out: a4 = the small rectangle, a5 = the large one, a6 = the five words: the place of the small box in the middle of
;;   the large one, what <ChooseSteps> tells
;; Uses: d0-d2, a0-a2
PrepareBoxes = $E210B0

;; Shows a box that moves to the middle of a rectangle and then grows to it: the AES's `graf_growbox`.
;; In: a7 = the stack, with the return address and the addresses of the small and the large rectangle
;; Uses: d0-d2, a0-a2
GrowBox = $E210D2

;; Shows a box that shrinks in the middle of a rectangle and then moves to its place: the AES's `graf_shrinkbox`.
;; In: a7 = the stack, with the return address and the addresses of the small and the large rectangle
;; Uses: d0-d2, a0-a2
ShrinkBox = $E21116

;; Draws a row of boxes, each at a step's distance from the one before. Drawing them again takes them away.
;; In: a7 = the stack, with the return address, nine words: 0 for whole boxes or not 0 for their corners only, the
;;   number of boxes less 1, the first box's rectangle, what is taken from its place for the next one, across and down,
;;   and not 0 when each is larger than the one before by twice that much
;; Uses: d0-d2, a0-a2
DrawBoxes = $E21162

;; Shows a box that moves from one place to another: the AES's `graf_movebox`.
;; In: a7 = the stack, with the return address, the box's width and height, a long, and the places to move from and to,
;;   x and y in a long each
;; Uses: d0-d2, a0-a2
MoveBox = $E211AE

;; Chooses how many boxes to show on a way: as many as the sum of the two distances has binary digits, and at least one.
;; It also prepares to draw inverting lines.
;; In: a7 = the stack, with the return address, the distances across and down, two words, and the addresses for three
;;   words: the number of boxes less 1, and the steps across and down, each at least 1
;; Uses: d0-d2, a0-a2
ChooseSteps = $E21228

;; Follows the mouse with the button held, and shows an object in one state while the mouse is in it and in another
;; while it is not: the AES's `graf_watchbox`.
;; In: a7 = the stack, with the return address, the tree, the object, and the states for inside and outside, three words
;; Out: d0 = 1 when the button was let go inside, and otherwise 0
;; Uses: d1-d2, a0-a2
WatchObject = $E21272

;; Waits until the mouse leaves or enters a rectangle or the button is let go.
;; In: a7 = the stack, with the return address, 1 to wait for the mouse outside the rectangle and 0 for the mouse in it,
;;   a word, and the rectangle itself, two longs
;; Out: d0 = 1 while the button is still held, and 0 when it was let go
;; Uses: d1-d2, a0-a2
HoldMouse = $E212CC

;; Draws the lines of a box that is dragged, and of a second one that goes with it.
;; In: a7 = the stack, with the return address, not 0 to draw the second one, a word, the address of the box's
;;   rectangle, and that of what is added to it for the second one
;; Uses: d0-d2, a0-a2
DrawDraggedBox = $E212FA

;; Draws the lines of <HoldBox> with the mouse pointer off the screen.
;; In: d7 = not 0 to draw the second box, a word, a4 = what is added for it, a5 = the box's rectangle
;; Uses: d0-d2, a0-a2
DrawForHold = $E21334

;; Shows a box until the mouse moves away from a point or the button is let go.
;; In: a7 = the stack, with the return address, the address of the box's rectangle, the address of what is added to it
;;   for a second box, or of <NoArea> for none, and the point, x and y in a long
;; Out: d0 = 1 when the button is still held, and otherwise 0
;; Uses: d1-d2, a0-a2
HoldBox = $E2134A

;; Has the VDI draw anywhere on the screen, with lines that invert the pixels.
;; In: a7 = the stack, with the return address and the lines' color, a word
;; Uses: d0-d2, a0-a2
PrepareInverting = $E2138A

;; Has the user drag the lower right corner of a box: the AES's `graf_rubberbox`.
;; In: a7 = the stack, with the return address, the box's place, x and y, its smallest width and height, four words, and
;;   the addresses for the width and the height, two words
;; Uses: d0-d2, a0-a2
DragRubberBox = $E213A8

;; Follows the mouse with the lower right corner of a box as long as the button is held, and may show a second box in
;; it.
;; In: a7 = the stack, with the return address, the box's place, x and y, its smallest width and height, four words, the
;;   address of what is added to the box's rectangle for the second one, or of <NoArea>, and the addresses for the width
;;   and the height
;; Uses: d0-d2, a0-a2
DragCorner = $E213C0

;; Has the user drag a box within a rectangle: the AES's `graf_dragbox`.
;; In: a7 = the stack, with the return address, the box's width and height, its place, x and y, four words, the address
;;   of the rectangle that it has to stay in, and the addresses for the new place, two words
;; Uses: d0-d2, a0-a2
DragBox = $E2142E

;; The size from a place to the mouse in one direction, with both ends counted, but at least a certain one.
;; In: d2 = 0 for the direction across and 2 for that down, a0 = the address of the address for the answer, a7 = the
;;   stack of <MeasureToMouse>
;; Out: a0 = the address behind that
;; Uses: d0-d1, a1
DistanceFrom = $E214C4

;; The width and height of a box from a place to the mouse.
;; In: a7 = the stack, with the return address, the place, x and y, the smallest width and height, four words, and the
;;   addresses for the width and the height
;; Uses: d0-d2, a0-a1
MeasureToMouse = $E214DE

;; Has the user drag an object within another one, and tells where it is then: the AES's `graf_slidebox`. The object
;; itself isn't moved.
;; In: a7 = the stack, with the return address, the tree, the object to stay in, the object to drag, and 0 for a slider
;;   that moves across or else one that moves down, three words
;; Out: d0 = the place, 0 at the left or top to 1000, a word. 0 when there is no room to move.
;; Uses: d1-d2, a0-a2
DragObject = $E21500

;; Tells the mouse's place and buttons and the keys Shift, Control and Alternate: the AES's `graf_mkstate`.
;; In: a7 = the stack, with the return address and the addresses for four words
;; Uses: d0-d1, a0-a2
ReadMouseState = $E2157C

;; Where the four words are: the mouse's place, x and y, its buttons, and the keys.
MouseStateWords = $E21594

;; Gives back the memory for what is under a menu.
;; Uses: d0-d2, a0-a2
FreeMenuSave = $E215A4

;; Tells where the memory for what is under a menu is and how large it is.
;; In: a7 = the stack, with the return address and the addresses for two longs
;; Uses: a0
GetMenuMemory = $E215B4

;; Calls a function of the VDI for the AES's workstation, whose words and points are where <VdiArrays> says.
;; In: a7 = the stack, with the return address, the function, the number of points and the number of words, three words
;; Uses: d0-d2, a0-a2
CallVdi = $E215CA

;; Calls a function of the VDI that takes one word.
;; In: a7 = the stack, with the return address, the function and the word, two words
;; Uses: d0-d2, a0-a2
CallVdiWithWord = $E215E8

;; Opens the VDI's workstation for the screen, works out the AES's measures, takes over the mouse, and asks where it is.
;; Uses: d0-d2, a0-a2
OpenGemScreen = $E21600

;; Has the screen show graphics, with the AES's routines for the mouse, or text without them. It does nothing when the
;; screen is so already.
;; In: a7 = the stack, with the return address and 1 for graphics or 0 for text, a word
;; Uses: d0-d2, a0-a2
SetScreenKind = $E21624

;; Has the VDI call the AES's routines for the mouse.
;; Uses: d0-d2, a0-a2
TakeMouseRoutines = $E2163A

;; Prints the screen.
;; Uses: d0-d2, a0-a2
PrintGemScreen = $E2165E

;; Changes between the screen for text and that for graphics, or does another part of the VDI's function 5.
;; In: a7 = the stack, with the return address and <START_GRAPHICS> or <START_TEXT>, a word
;; Uses: d0-d2, a0-a2
SwitchScreen = $E21662

;; Calls a part of the VDI's function 5.
;; In: d0 = the part, a word
;; Uses: d0-d2, a0-a2
CallScreenPart = $E21666

;; Opens the VDI's workstation for the screen in the resolution of <NextResolution>, which then gets the number of the
;; one that it is.
;; Uses: d0-d2, a0-a2
OpenScreenStation = $E21672

;; Closes the VDI's workstation.
;; Uses: d0-d2, a0-a2
CloseGemScreen = $E21714

;; Shows the mouse pointer, however often it was hidden.
;; Uses: d0-d2, a0-a2
ForceMouse = $E2171A

;; Copies a part of the screen to the memory for menus, or back. It is widened to whole words, of 16 pixels.
;; In: a7 = the stack, with the return address, the rectangle, x, y, width and height, four words, the address for its
;;   points on the screen, the address for its points in memory, the `MemoryForm` to make that of the screen, and the
;;   forms to copy from and to
;; Uses: d0-d2, a0-a2
CopyWithMenuMemory = $E2172E

;; Copies what is under a rectangle into the memory for menus.
;; In: a7 = the stack, with the return address and the address of the rectangle
;; Uses: d0-d2, a0-a2
SaveUnderDialog = $E217A0

;; Puts what <SaveUnderDialog> has kept back on the screen.
;; In: a7 = the stack, with the return address and the address of the same rectangle
;; Uses: d0-d2, a0-a2
RestoreUnderDialog = $E217D0

;; Has the VDI call other routines for the mouse, and keeps the ones from before.
;; In: a7 = the stack, with the return address and the addresses of the routines for the buttons and for the movements
;; Uses: d0-d2, a0-a2
SetMouseRoutines = $E21800

;; Gives the VDI the routines from before <SetMouseRoutines> again.
;; Uses: d0-d2, a0-a2
PutMouseRoutinesBack = $E21832

;; Gives the VDI a routine for the timer.
;; In: a7 = the stack, with the return address, the routine, and the address for the one from before
;; Out: d0 = the milliseconds between two calls of it, a word
;; Uses: d1-d2, a0-a2
SetVdiRoutine = $E21852

;; Tells where the mouse pointer is.
;; In: a7 = the stack, with the return address and the addresses for x and y, two words
;; Uses: a0-a1
GetMousePlace = $E21872

;; Tells which of the mouse's buttons are held.
;; Out: d0 = the buttons, bit 0 the left one, a word
GetMouseButtons = $E21888

;; Hides the mouse pointer. Each call needs one of <ShowMouse> later.
;; Uses: d0-d2, a0-a2
HideMouse = $E21890

;; Shows the mouse pointer again, when it has been hidden only once.
;; Uses: d0-d2, a0-a2
ShowMouse = $E218AC

;; Opens a workstation of the VDI.
;; In: a7 = the stack, with the return address, the address of the 11 words that say how, the address for the handle, a
;;   word, and the address for the 57 words that the VDI tells about it
;; Uses: d0-d2, a0-a2
OpenStation = $E218CC

;; Draws lines: the VDI's `v_pline`.
;; In: a7 = the stack, with the return address, the number of points, a word, and the address of the points
;; Uses: d0-d2, a0-a2
VdiPolyline = $E21918

;; Has the VDI draw only in a rectangle, or everywhere: the VDI's `vs_clip`.
;; In: a7 = the stack, with the return address, 1 for a rectangle or 0 for everywhere, a word, and the address of two
;;   corners
;; Uses: d0-d2, a0-a2
VdiClip = $E2192C

;; Chooses a font by its height: the VDI's `vst_height`.
;; In: a7 = the stack, with the return address, the height, a word, and the addresses for four words: the width and
;;   height of a character and of its cell
;; Uses: d0-d2, a0-a2
VdiTextHeight = $E21940

;; Fills a rectangle: the VDI's `vr_recfl`.
;; In: a7 = the stack, with the return address, the address of two corners, and the address of a `MemoryForm`, which
;;   this function has no use for
;; Uses: d0-d2, a0-a2
VdiFill = $E2196E

;; Copies pixels: the VDI's `vro_cpyfm`.
;; In: a7 = the stack, with the return address, the kind of the copy, a word, the address of the corners of the source
;;   and the destination, and the forms to copy from and to, `MemoryForm`
;; Uses: d0-d2, a0-a2
VdiCopyOpaque = $E2197E

;; Copies a picture of one plane in two colors: the VDI's `vrt_cpyfm`.
;; In: a7 = the stack, with the return address, the write mode, a word, the address of the corners of the source and the
;;   destination, the forms to copy from and to, `MemoryForm`, and the two colors, words
;; Uses: d0-d2, a0-a2
VdiCopyTransparent = $E21990

;; Converts a picture between the VDI's form and the screen's: the VDI's `vr_trnfm`.
;; In: a7 = the stack, with the return address, and the forms to convert from and to, `MemoryForm`
;; Uses: d0-d2, a0-a2
VdiConvertForm = $E219A6

;; Sets the width of lines: the VDI's `vsl_width`.
;; In: a7 = the stack, with the return address and the width, a word
;; Uses: d0-d2, a0-a2
VdiLineWidth = $E219B0

;; Takes the addresses of two forms among the arguments for the VDI's call.
;; In: a0 = the address of the two addresses
;; Out: a0 = the address behind them
;; Uses: a1
TakeForms = $E219C0

;; Takes the address of the points among the arguments for the VDI's call.
;; In: a0 = the address of the address
;; Out: a0 = the address behind it
TakePoints = $E219CC

;; Calls a function of the VDI that takes neither words nor points.
;; In: d0 = the function, a word
;; Uses: d0-d2, a0-a2
CallVdiFunction = $E219D4

;; Calls a function of the VDI from <VdiFunctions>.
;; In: d0 = the place of its three bytes there, a word
;; Uses: d0-d2, a0-a2
CallVdiFromList = $E219D8

;; What <CallVdiFromList> takes for each function: how many words and points it has, and its number.
VdiFunctions = $E219FC

;; The numbers of the VDI's devices, for the resolution at the same place in <DeviceResolutions>. 5 and 7 stand
;; beside the low resolution too, but the search always ends at the 2 before them.
DeviceNumbers = $E21A14

;; The resolutions of <NextResolution> as <OpenScreenStation> looks for them.
DeviceResolutions = $E21A26

;; Calls the VDI with what is in its arrays.
;; Uses: d0-d2, a0-a2
RunVdiCall = $E21A38

;; Multiplies two numbers, and divides the product by a third one. The quotient is rounded. From -1 on down, it always
;; goes to the next number further from 0, even from a whole one: -1 comes out as -2.
;; In: a7 = the stack, with the return address, the two numbers and the divisor, three words
;; Out: d0 = the quotient, a word
ScaleRounded = $E21A4C

;; Sets the address of the points that a VDI call takes. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
SetVdiPoints = $E21A68

;; Sets the address of the words that a VDI call takes. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
SetVdiWords = $E21A72

;; Sets the address for the points that a VDI call answers with. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
SetVdiAnsweredPoints = $E21A7C

;; Sets the address for the words that a VDI call answers with. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
SetVdiAnswers = $E21A86

;; Sets the first of the two addresses that a VDI call can take in <VdiControl>.
;; In: a7 = the stack, with the return address and the address
SetFirstVdiAddress = $E21A90

;; Sets the second of the two addresses that a VDI call can take in <VdiControl>. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
SetSecondVdiAddress = $E21A9A

;; Tells the second of the two addresses in <VdiControl>, which some VDI calls answer with.
;; In: a7 = the stack, with the return address and the address for the long
;; Uses: a0
GetSecondVdiAddress = $E21AA4

;; Gives the trap 2 back to the VDI alone.
GiveBackGemTrap = $E21AB0

;; Has the trap 2 go to the AES first.
TakeGemTrap = $E21ABA

;; Has the trap 2 and the critical errors go to the AES again, after a program may have changed that.
;; Out: d0 = the routine for critical errors from before
TakeTrapAndErrors = $E21ACC

;; Sets GEMDOS's routine for critical errors.
;; In: d0 = its address, or <KEEP_VECTOR>
;; Out: d0 = the one from before
SetErrorRoutine = $E21ADA

;; Gives GEMDOS its routine for critical errors back.
;; Out: d0 = the AES's routine
GiveBackErrorRoutine = $E21AEA

;; Has the AES show the critical errors, with <ShowCriticalError>.
;; Out: d0 = the routine from before, as <OldErrorRoutine>
TakeErrorRoutine = $E21AF2

;; Has critical errors go to <ShowDiskChange>, which is meant to pass only a wish for another disk on, until
;; <TakeErrorsAgain>.
;; Out: d0 = the routine from before, which <ErrorRoutineBefore> keeps too
;; Uses: d1-d2, a0-a2
HoldBackErrors = $E21B04

;; Has critical errors go to the routine from before <HoldBackErrors> again.
;; Out: d0 = <ShowDiskChange>
;; Uses: d1-d2, a0-a2
TakeErrorsAgain = $E21B16

;; GEMDOS's routine for critical errors after <HoldBackErrors>. It is meant to show an alert only when another disk is
;; wanted. A fault: it looks for the error in D0, where <CallCritic> always leaves -1, and not on the stack, so for the
;; BIOS's errors no alert shows, also when another disk is wanted.
;; In: d0 = -1 from <CallCritic>, taken for the error; a7 = the stack, with the return address, the error, and the
;;   drive, two words
;; Out: d0 = the same, or what <ShowCriticalError> says
ShowDiskChange = $E21B1E

;; GEMDOS's routine for critical errors while GEM runs: shows an alert about the drive.
;;
;; The alert can let the other processes run. So the process gets another stack for that time. From TOS 1.04 on, what
;; its `ProcessContext` has as its stack is kept too.
;; In: a7 = the stack, with the return address, the error, and the drive, which are words
;; Out: d0 = <TRY_AGAIN>, or the error to give up
;; Uses: d1-d2, a0-a2
ShowCriticalError = $E21B2C

;; Starts a program and waits until it ends. Meanwhile the program's calls of the AES, which <AesTrap> takes, get the
;; process's stack from <PROCESS_ROOM> bytes further down on.
;; In: a7 = the stack, with the return address, the program's path, the way for `Pexec`, a word, and the command line's
;;   address
;; Out: d0 = the program's answer, or GEMDOS's error; also in <GemdosAnswer> when it isn't 0
RunProgramNow = $E21BCE

;; Multiplies two longs, with their signs.
;; Out: d0 = the product's low 32 bits
;; Uses: d1-d2
MultiplyNumbers = $E21C48

;; Divides two longs, with their signs. A division by 0 goes to the vector of the 68000 for that.
;;
;; What is left gets the quotient's sign, not the dividend's.
;; Out: d0 = the quotient; DivisionRemainder = what is left
;; Keeps: d1-d7
DivideNumbers = $E21C9C

;; The routine of the trap 2. The VDI's calls go on to its own routine.
;;
;; For the AES's, the registers but D0 go onto the program's own stack, and the process gets the stack in
;; <ProcessContext::STACK>, which its start or <RunProgramNow> has set and each call leaves as it was. So the supervisor
;; stack is free. At the end A0 is the program's stack pointer from before the registers.
;; In: d0 = <AES_CALL>, <GIVE_WAY_CALL>, 0 to end the program, or a number for the VDI; d1 = the address of the call's
;;   `GemArguments`
;; Out: d0 = 0 after a call of the AES, a word
;; Keeps: d1-d7, a1-a6
AesTrap = $E21D38

;; Keeps the interrupts out until <UnlockInterrupts>.
;; Out: GemStatus = the status from before
;; Keeps: d0-d7, a0-a6
LockInterrupts = $E21DCA

;; Lets the interrupts in as they were before <LockInterrupts>.
;; Keeps: d0-d7, a0-a6
UnlockInterrupts = $E21DD6

;; Keeps the interrupts out until <EnableInterrupts>, without keeping the status as <LockInterrupts> does.
;; Keeps: d0-d7, a0-a6
DisableInterrupts = $E21DDE

;; Lets all interrupts in.
;; Keeps: d0-d7, a0-a6
EnableInterrupts = $E21DE4

;; Lets the other processes run, and goes on when it is this one's turn again. It does nothing while <KeepsProcess> is
;; set.
;; Keeps: d0-d7, a0-a6
GiveWay = $E21DEA

;; Where an accessory's process starts: goes to the start of its program, in user mode. With the interrupts off nothing
;; changes the process on the way.
StartAccessory = $E21E74

;; Prepares the start of a process: puts an exception's return onto its stack, to a routine in supervisor mode.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, and the routine's address
;; Uses: d0, a0-a2
PushStart = $E21EA0

;; Tells the drives that exist, by setting the current drive to what it is.
;; Out: d0 = the drives as bits, bit 0 for A
ReadDrives = $E21ED4

;; An empty text.
NoCommand = $E21EE2

;; Calls GEMDOS and keeps its answer in <GemdosAnswer> and <GemdosFailed>.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer; d1 = <GemdosFailed>; zero = true when it is right
PassToGemdos = $E21EE4

;; Loads a program without starting it, and gives back the memory that it doesn't need.
;; In: a7 = the stack, with the return address, a word that isn't used (the file's handle), the address of its path, and
;;   the address for that of its `BasePage`
;; Out: d0 = 1, or -1 when it can't be loaded or its memory can't be made smaller
LoadProgramFile = $E21EEA

;; Finds the first file that matches a pattern: GEMDOS's `Fsfirst`.
;; In: a7 = the stack, with the return address, the path's address, and the attributes, a word
;; Out: d0 = 1 when there is one, else 0. When it is only that there is none, <GemdosAnswer> is <NO_MORE_FILES_ERROR>.
CallFsfirst = $E21F3A

;; Finds the next file that matches the pattern: GEMDOS's `Fsnext`.
;; Out: d0 = 1 when there is one, else 0, as <CallFsfirst> tells it
CallFsnext = $E21F64

;; Opens a file: GEMDOS's `Fopen`.
;; In: a7 = the stack, with the return address, the path's address, and how to open it, a word
;; Out: d0 = the handle, or 0 with <GemdosFailed> set. <GemdosAnswer> is <GEM_NO_FILE> when there is no such file.
CallFopen = $E21F70

;; Reads from a file: GEMDOS's `Fread`.
;; In: a7 = the stack, with the return address, the handle, the count of the bytes, which are words, and the address for
;;   them
;; Out: d0 = how many it has read, or GEMDOS's error
CallFread = $E21F96

;; Writes to a file: GEMDOS's `Fwrite`.
;; In: a7 = the stack, with the return address, the handle, the count of the bytes, which are words, and their address
;; Out: d0 = how many it has written, or GEMDOS's error
CallFwrite = $E21F9A

;; Changes the place in a file: GEMDOS's `Fseek`.
;; In: a7 = the stack, with the return address, the handle, from where it is counted, two words, and the distance, a
;;   long
;; Out: d0 = the new place, or GEMDOS's error
CallFseek = $E21FB8

;; Tells a drive's current folder: GEMDOS's `Dgetpath`.
;; In: a7 = the stack, with the return address, the drive, a word, 1 for A, and the address for the path
;; Out: d0 = GEMDOS's answer
CallDgetpath = $E21FCE

;; Makes a folder: GEMDOS's `Dcreate`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = 1 when it was made, else 0. When it can't be made, <GemdosAnswer> is <GEM_NO_ACCESS>.
CallDcreate = $E21FE2

;; Sets a file's time and date: GEMDOS's `Fdatime`.
;; In: a7 = the stack, with the return address, the handle, the time and the date, three words
;; Out: d0 = GEMDOS's answer
CallFdatime = $E22006

;; Finds a disk's label.
;; In: a7 = the stack, with the return address, the drive, a word, 1 for A, and the address for the label
;; Out: d0 = 1 when it has one, else 0
ReadDiskLabel = $E22020

;; What follows the drive's letter.
AllFiles = $E22082

;; Gives a file another name: GEMDOS's `Frename`.
;; In: a7 = the stack, with the return address and the addresses of the old name and the new one
;; Out: d0 = GEMDOS's answer
CallFrename = $E22088

;; Takes memory: GEMDOS's `Malloc`, with the size made even.
;; In: a7 = the stack, with the return address and the size, a long
;; Out: d0 = its address, or 0 with <GemdosFailed> set. When there is memory, <GemdosFailed> stays as it was.
CallMalloc = $E220A2

;; Tells the size of the largest free piece of memory.
;; Out: d0 = its bytes
MeasureFreeMemory = $E220D0

;; Shows a character: GEMDOS's `Cconout`.
;; In: a7 = the stack, with the return address and the character, a word
;; Out: d0 = GEMDOS's answer
CallCconout = $E220DE

;; Reads a key without waiting, or shows a character: GEMDOS's `Crawio`.
;; In: a7 = the stack, with the return address and $FF to read, or the character, a word
;; Out: d0 = the key, or 0
CallCrawio = $E220E2

;; Prints a character: GEMDOS's `Cprnout`.
;; In: a7 = the stack, with the return address and the character, a word
;; Out: d0 = 0 when the printer doesn't answer, and otherwise -1
CallCprnout = $E220E6

;; Tells the current drive: GEMDOS's `Dgetdrv`.
;; Out: d0 = the drive, 0 for A
CallDgetdrv = $E220EA

;; Sets where <CallFsfirst> puts what it finds: GEMDOS's `Fsetdta`.
;; In: a7 = the stack, with the return address and the address of a `FileMatch`
CallFsetdta = $E220EE

;; Closes a file: GEMDOS's `Fclose`.
;; In: a7 = the stack, with the return address and the handle, a word
;; Out: d0 = GEMDOS's answer
CallFclose = $E220F2

;; Changes the current folder: GEMDOS's `Dsetpath`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
CallDsetpath = $E220F6

;; Changes the current drive: GEMDOS's `Dsetdrv`.
;; In: a7 = the stack, with the return address and the drive, a word, 0 for A
;; Out: d0 = the drives that exist as bits, bit 0 for A
CallDsetdrv = $E220FA

;; Tells or changes a file's attributes: GEMDOS's `Fattrib`.
;; In: a7 = the stack, with the return address, the path's address, 1 to change them, and the attributes, which are
;;   words
;; Out: d0 = GEMDOS's answer
CallFattrib = $E220FE

;; Deletes a file: GEMDOS's `Fdelete`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
CallFdelete = $E22102

;; Deletes a folder: GEMDOS's `Ddelete`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
CallDdelete = $E22106

;; Makes a file: GEMDOS's `Fcreate`.
;; In: a7 = the stack, with the return address, the path's address, and the attributes, a word
;; Out: d0 = the handle, or GEMDOS's error
CallFcreate = $E2210A

;; Gives memory back: GEMDOS's `Mfree`.
;; In: a7 = the stack, with the return address and the memory's address
;; Out: d0 = GEMDOS's answer
CallMfree = $E2210E

;; Calls GEMDOS, without a return address of its own in the way of the arguments.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer; d1 = <GemdosFailed>; zero = true when it is right
TrapGemdos = $E22126

;; Makes a folder the current one of a drive, and the drive the current one.
;; In: a7 = the stack, with the return address, the drive, a word, 0 for A, and the path's address
;; Out: d0 = the answer of `Dsetpath`
GoToFolder = $E2214A

;; Copies a text and counts its characters.
;; In: a7 = the stack, with the return address, where to put it, and the text's address
;; Out: d0 = the number of characters without the 0 at the end, for up to 254; the count only has a byte
;; Uses: a0-a1
CopyText = $E22168

;; Makes a word of each character of a text, for the VDI. The 0 at the end isn't copied.
;; In: a7 = the stack, with the return address, where to put the words, and the text's address
;; Out: d0 = the number of characters, for up to 255
;; Uses: d1, a0-a1
TextToWords = $E2217C

;; Copies words, from the first one on.
;; In: a7 = the stack, with the return address, where to put them, where they are, and how many they are, a word
;; Uses: d0, a0-a1
CopyWordsDown = $E22194

;; Copies bytes, from the last one on when they go to a higher address, so that the two places can overlap.
;; In: a7 = the stack, with the return address, where to put them, where they are, and how many they are, a word
;; Uses: d0, a0-a1
CopyBytesDown = $E221AA

;; Copies the four words of a rectangle to four places.
;; In: a7 = the stack, with the return address, the address of the `Rectangle`, and those for the column, the line, the
;;   width and the height
;; Uses: a0-a2
SplitRectangle = $E221D2

;; Makes a rectangle of four words.
;; In: a7 = the stack, with the return address, the address for the `Rectangle`, and the column, the line, the width and
;;   the height, four words
;; Uses: a0-a2
MakeRectangle = $E221EA

;; Copies a rectangle.
;; In: a7 = the stack, with the return address, the address of the `Rectangle`, and the address for the copy
;; Uses: a0-a1
CopyRectangle = $E221F6

;; Tells whether a point is in a rectangle.
;; In: a7 = the stack, with the return address, the column and the line, two words, and the address of the `Rectangle`
;; Out: d0 = 1 when it is, or 0
;; Uses: d1-d2, a0
IsInRectangle = $E22202

;; Tells whether two rectangles have the same place and size.
;; In: a7 = the stack, with the return address and the addresses of two `Rectangle` records
;; Out: d0 = 1 when they have, or 0
;; Uses: a0-a1
IsSameRectangle = $E22238

;; Cuts a rectangle to what it has in common with another one.
;; In: a7 = the stack, with the return address, the address of the other `Rectangle`, and that of the one to change
;; Out: d0 = 1, or 0 when they have nothing in common and the width or the height is 0 or below
;; Uses: d1-d2, a0-a1
IntersectRectangles = $E2224E

;; Makes a rectangle as large as it takes to have another one in it as well.
;; In: a7 = the stack, with the return address, the address of the other `Rectangle`, and that of the one to change
;; Uses: d0-d2, a0-a1
UniteRectangles = $E222B8

;; Moves a rectangle so that it is in another one, and keeps its size. The tests for the right and the bottom come last.
;; In: a7 = the stack, with the return address, the address of the `Rectangle` to be in, and that of the one to move
;; Uses: d0-d1, a0-a1
KeepInRectangle = $E22310

;; Copies bytes, from the first one on.
;; In: a7 = the stack, with the return address, how many they are, a word, where they are, and where to put them
;; Uses: d0, a0-a1
CopyCountedBytes = $E2235A

;; Tells the smaller one of two numbers.
;; In: a7 = the stack, with the return address and the numbers, two words
;; Out: d0 = the smaller one, a word
GetSmaller = $E2236E

;; Tells the larger one of two numbers.
;; In: a7 = the stack, with the return address and the numbers, two words
;; Out: d0 = the larger one, a word
GetLarger = $E2237A

;; Fills memory with a byte.
;; In: a7 = the stack, with the return address, how many bytes to fill and the byte, two words, and the address
;; Uses: d0-d1, a0
FillMemory = $E2238A

;; Makes a capital of a small letter from `a` to `z`.
;; In: a7 = the stack, with the return address and the character, a word
;; Out: d0 = the character, a word
ToCapital = $E223A0

;; Counts the characters of a text.
;; In: a7 = the stack, with the return address and the text's address
;; Out: d0 = the number, a word
;; Uses: a0
MeasureText = $E223B8

;; Tells whether two texts are the same.
;; In: a7 = the stack, with the return address and the texts' addresses
;; Out: d0 = 1 when they are, or 0
;; Uses: a0-a1
IsSameText = $E223C8

;; Copies a text and tells where the copy ends.
;; In: a7 = the stack, with the return address, the text's address, and where to put it
;; Out: d0 = the address behind the copy's 0
;; Uses: a0-a1
CopyTextToEnd = $E223E4

;; Copies the characters of a text that come before a certain one, or all when it isn't in the text. No 0 is put behind
;; them.
;; In: a7 = the stack, with the return address, the text's address, where to put it, and the character, a word
;; Out: d0 = the address behind the copy
;; Uses: a0-a1
CopyTextUpTo = $E223F0

;; Adds a text to the end of another one.
;; In: a7 = the stack, with the return address, the address of the text to add, and that of the other one
;; Out: d0 = the address behind the 0 at the end
;; Uses: a0-a1
AppendText = $E22406

;; Finds a character in a text.
;; In: a7 = the stack, with the return address, the text's address, and the character, a word
;; Out: d0 = the address of the first one, or of the 0 at the end when there is none
;; Uses: a1
FindCharacter = $E2241A

;; Tells which one of two texts comes first by its characters' numbers, which are taken with a sign: those from $80 on
;; come before all others.
;; In: a7 = the stack, with the return address and the texts' addresses
;; Out: d0 = 0 when they are the same, below 0 when the first one comes first, or above 0, a word
;; Uses: d1, a0-a1
CompareTexts = $E2242E

;; Makes the form of a file's name in which eight characters come before the ending, without a point. Spaces fill up the
;; eight when there is an ending or a point.
;; In: a7 = the stack, with the return address, the name's address, and where to put the other form
;; Uses: d0, a0-a1
SplitFileName = $E22450

;; Makes a file's name of the form that <SplitFileName> makes: leaves out the spaces, and puts a point before the
;; ending. In TOS 1.02 a name of eight characters without an ending gets the point too.
;; In: a7 = the stack, with the return address, the address of the form, and where to put the name
;; Uses: d0-d1, a0-a1
JoinFileName = $E22484

;; Puts a text into an object whose details are an `EditedText`, and tells where it is.
;; In: a7 = the stack, with the return address, the tree, the object, a word, the text's address, the address for the
;;   text's place, a long, and the address for its room, <EditedText::TEXT_BYTES>, a word
;; Uses: d0-d2, a0-a1
SetFieldText = $E224B4

;; Puts a text into an object whose details are an `EditedText`.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the text's address
;; Uses: d0-d2, a0-a1
SetDialogText = $E224E2

;; Copies the text of an object whose details are an `EditedText`.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and where to put the text
;; Out: d0 = the number of its characters
;; Uses: d1-d2, a0-a1
GetDialogText = $E22504

;; Gives an object one of two states, depending on some bits of a word.
;; In: a7 = the stack, with the return address, the tree, and five words: the object, the word, the bits to test, the
;;   `ObjectState` when one of them is set, and that when none is
;; Uses: d0, a0
SetDialogState = $E2251E

;; Tells which one of some objects behind each other in the tree is selected.
;; In: a7 = the stack, with the return address, the tree, the first object, and how many they are, two words
;; Out: d0 = the number of the first one that is, 0 for the first object, or -1 when none is
;; Uses: d1, a0
FindSelected = $E2253E

;; Tells which one of two buttons behind each other in the tree has ended a dialog, and makes it normal again.
;; In: a7 = the stack, with the return address, the tree, and the first button, a word
;; Out: d0 = 1 for the first one, 0 for the second one, or -1 when neither is selected
;; Uses: d1-d2, a0
TakeSelection = $E22564

;; Copies a text and puts numbers and other texts into it: `%L` stands for a long, `%W` for a word without a sign, and
;; `%S` for a text. A long from $80000000 on is taken as below 0, and its digits come out wrong. `%%` stands for the
;; character itself. After a `%`, any other character is left out with it.
;; In: a7 = the stack, with the return address, where to put the text, the text's address, and the address of the
;;   values, each a long, of which a word is the first half
;; Uses: d0-d2, a0-a2
FormatText = $E22598

;; Tells whether a file's name fits a pattern. In the pattern `?` stands for any character but the point, or for none
;; before a point or at the end, and `*` for all up to the point or the end.
;; In: a7 = the stack, with the return address, the pattern's address, and the name's
;; Out: d0 = 1 when it does, or 0
;; Uses: a0-a1
FitsPattern = $E22652

;; Tells the address of a field of an object, for the routines above. It takes the tree and the object from the stack of
;; its caller.
;; In: a0 = the field's place in `ScreenObject`; a7 = the stack, with the return address, the caller's one, the tree,
;;   and the object, a word
;; Out: a0 = the address
;; Uses: d0
FindDialogObject = $E226B2

;; The VDI's routine for the mouse's buttons.
;;
;; When a process waits for more than one click, the first press starts a time, <ClickTicks>. Until it is over, each
;; time that the same buttons go down counts as another click and gives some time more, and nothing is told. Without
;; such a process each change is told at once.
;; In: d0 = the buttons, a word
;; Keeps: d0-d2, a0-a2
ButtonInterrupt = $E226C2

;; The VDI's routine for the mouse's movements.
;; In: d0 = the mouse's column; d1 = its line
;; Keeps: d0-d2, a0-a2
MoveInterrupt = $E22748

;; Calls <PointerRoutine>, which draws the mouse pointer.
;; In: a7 = the stack, with the return address, and the column and the line, two words
;; Uses: d0-d2, a0-a2
DrawPointerAt = $E22776

;; A routine that does nothing: <PointerRoutine> at first, and from TOS 1.02 on also what the VDI calls for the mouse
;; during <PlayEvents>.
IgnorePointer = $E22786

;; The AES's routine for the timer's interrupt. When the first of <TimerEvents> has happened, it has <HandleTicks>
;; called. If there is no room for the call, from TOS 1.04 on it tries again with the next interrupt; before that the
;; call is lost.
;;
;; It ends with the routine that was there before, <OldTickRoutine>.
;; Uses: d0-d2, a0-a2
CountTick = $E22788

;; Takes interrupts off the time in which clicks are counted, <ClickTicks>. When it is over, the clicks are told, and if
;; the buttons have changed since, their state as well.
;; In: a7 = the stack, with the return address and the number of the interrupts, a word
;; Uses: d0-d2, a0-a2
CountClickTime = $E227E4

;; Waits for one more interrupt of the timer than the number says, without giving the other processes a turn. With 0 it
;; returns at once.
;; In: a7 = the stack, with the return address and the number, a long
;; Uses: d0
WaitTicks = $E2283A

;; Calls the BIOS. The return address is kept in memory for that time, so the BIOS sees its own arguments on the stack.
;; In: a7 = the stack, with the return address, the call's number, a word, and its arguments
;; Out: d0 = what the call answers
;; Uses: d1-d2, a0-a2
AskBios = $E22850

;; Calls the XBIOS, in the same way.
;; In: a7 = the stack, with the return address, the call's number, a word, and its arguments
;; Out: d0 = what the call answers
;; Uses: d1-d2, a0-a2
AskXbios = $E22860

;; Keeps the mouse pointer's shape for <RestoreMouseShape>.
;; Uses: d0-d2, a0-a2
KeepMouseShape = $E22870

;; Gives the mouse pointer its shape from before <KeepMouseShape> back.
;; Uses: d0, a0-a1
RestoreMouseShape = $E2288E

;; Makes GEMDOS forget what it keeps of the disk in a drive. For this time it takes the place of the BIOS's routines for
;; disks, and says that the disk has changed, while a file is opened that doesn't matter.
;; In: a7 = the stack, with the return address and the drive, 0 for A, a word
;; Out: d0 = 1 when GEMDOS hasn't asked for the parameters of the disk and the routines were put back here, or 0
;; Uses: d1-d2, a0-a2
RenewDisk = $E228AC

;; <hdv_bpb>'s routine during <RenewDisk>. When it is asked for that drive, it puts the BIOS's routines back, and goes
;; on with them.
;; In: a7 = the stack, with the return address and the drive, a word
;; Out: d0 = what the BIOS's routine answers: the address of the `Bpb`, or 0
;; Uses: d1-d2, a0-a2
TellRenewedParameters = $E2294A

;; <hdv_mediach>'s routine during <RenewDisk>: says that the disk has changed.
;; In: a7 = the stack, with the return address and the drive, a word
;; Out: d0 = 2 for the drive, or what the BIOS's routine answers
;; Uses: d1-d2, a0-a2
TellRenewedMedia = $E22976

;; <hdv_rw>'s routine during <RenewDisk>: says that the disk has changed.
;;
;; For another drive the versions before 2.06 go on with the BIOS's routine for <hdv_mediach>, not with the one for
;; <hdv_rw>.
;; In: a7 = the stack, with the return address and the arguments of `Rwabs`
;; Out: d0 = the error for a changed disk, -14, for the drive
;; Uses: d1-d2, a0-a2
RefuseSectors = $E2298E

;; Finds out what is below the mouse, and whether the dragged items can be dropped there: on an icon of the desktop, a
;; folder, or a program that takes a file's path.
;; In: a7 = the stack, with the return address, the mouse's place, a column and a line, two words, and the addresses
;;   that <FindUnderMouse> fills in
;; Out: d0 = 1, or 0
CanDropHere = $E229A6

;; Asks whether to stop when the user has pressed Undo.
;; Out: d0 = 1 to go on, or 0
AskToGoOn = $E22AA6

;; Shows the dialog about copying, moving or deleting the selected items, does it, and draws the windows again that it
;; changes.
;; In: a7 = the stack, with the return address, the address of the path where they go, and what to do, one of
;;   `FileOperation`, a word. With Control held, copying becomes moving; with Alternate, the user can change the names
HandleSelection = $E22AF0

;; Finds the rectangle around the selected objects that can be seen.
;; In: a7 = the stack, with the return address, the address of the tree, that for the `Rectangle`, and the width and
;;   height of its objects, two words
;; Out: d0 = 1, or 0 when no selected object can be seen; the rectangle is then empty
FindSelectedArea = $E22EC4

;; Selects what lies in a rectangle, of a window or of the desktop.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, or 0 for the desktop; that of the
;;   `Rectangle`; and the AES's number of the window, a word
SelectInArea = $E22FF6

;; Draws the dotted frame that follows the mouse, or takes it away.
;; In: a7 = the stack, with the return address, two opposite corners, a column and a line each, four words
DrawFrameDotted = $E231BE

;; While the left button is held, lets the user pull a frame around some items, and selects them.
;; In: a7 = the stack, with the return address, the AES's number of the window, or 0, a word, and the address of its
;;   `DesktopWindow`, or 0
DragFrame = $E23238

;; Tells how far two numbers are apart.
;; In: a7 = the stack, with the return address, the numbers, two words
;; Out: d0 = the distance
FindDistance = $E233D0

;; Handles items of a window that were dropped on the desktop: each gets an icon there, or the icon that they were
;; dropped on takes them.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`; the item that the mouse held, and
;;   the icon that it was dropped on, or 0, two words; and how far the items were moved, a column and a line,
;;   two words
DropOnDesktop = $E233F6

;; Handles icons of the desktop that were dropped on the desktop: they move there, or the icon that they were dropped on
;; takes them. A floppy disk that is dropped on the other one is copied.
;; In: a7 = the stack, with the return address, the icon that the mouse held, and the one that it was dropped on, or 0,
;;   two words; and how far it was moved, two words
DropIcon = $E2365C

;; Works out the outlines of all selected objects that can be seen, for <DrawOutlines>. The memory for them is the
;; largest block that GEMDOS has free.
;; In: a7 = the stack, with the return address, the address of the tree, and 1 for icons or 0 for lines of text, a word
;; Out: d0 = 1, or 0 when there is no memory
PrepareOutlines = $E2385A

;; Moves the outlines that <PrepareOutlines> has made, and draws them, or takes them away.
;; In: a7 = the stack, with the return address, how far to move them, a column and a line, and 1 for icons or 0 for
;;   lines of text, three words
DrawOutlines = $E239BC

;; Lets the user drag the selected items with the mouse, and does what their new place asks for.
;; In: a7 = the stack, with the return address, the item that the mouse holds, a word; 1 when it is in a window or 0 on
;;   the desktop, a word; and the address of the `DesktopWindow`
DragSelection = $E23A84

;; Gives what was dropped on an icon of the desktop to it: a drive or a folder copies it, the trash can deletes it, a
;; program gets it as its command line, and the printer prints it.
;; In: a7 = the stack, with the return address, the icon, a word, and the address of the command line for a program
GiveToIcon = $E24022

;; Handles items that were dropped on a window: the folder or the program that they lie on takes them, or the window's
;; own folder.
;; In: a7 = the stack, with the return address, the item that the mouse held, a word; the address of its
;;   `DesktopWindow`, or 0 for the desktop; the item that it was dropped on, or 0, a word; and the address of the window
;;   that it was dropped on
DropOnWindow = $E240D8

;; Puts a new icon on the desktop.
;; In: a7 = the stack, with the return address, the drive's letter, or 0; the shape of the icon; its kind; and the
;;   address of its label. The first three are words
;; Out: d0 = its number, or -1 when there is no room
AddIcon = $E2421A

;; Has another resolution set the next time the shell runs something, and starts the Desktop again with it.
;; In: a7 = the stack, with the return address, the resolution, a word
;; Out: d0 = 1, or 0 when it is the one that is set
SetNextResolution = $E242A8

;; Finds which icon the settings have for a file or a folder.
;; In: a7 = the stack, with the return address, the address of its name or path; its kind, `ProgramKind`, or -1 to look
;;   at the installed programs, the files without a program and the icons for files, a word; and the address for the
;;   shape of the icon, a word
;; Out: d0 = the address of the `InstalledProgram`, or 0
FindIconFor = $E242E0

;; Takes an installed program from the list, and keeps its place for another one.
;; In: a7 = the stack, with the return address, the address of the `InstalledProgram`
RemoveProgram = $E2438E

;; Takes a free `InstalledProgram`, and puts it first in the list.
;; Out: d0 = its address, or 0
AddProgram = $E243E8

;; Finds the installed program that a file is, or that opens it. One with its own path wins over one without.
;; In: a7 = the stack, with the return address, the address of the path, and that for 1 when the file is a document or 0
;;   when it is the program, a word
;; Out: d0 = the address of the `InstalledProgram`, or 0
FindProgramFor = $E2444C

;; Tells whether a path is the one asked for. With a `*` in the first one, only the names are compared, as a pattern.
;; In: a7 = the stack, with the return address, the address of the pattern, and that of the path
;; Out: d0 = 1, or 0
IsSamePath = $E244F4

;; Finds the installed program that a function key starts.
;; In: a7 = the stack, with the return address, the key's code as in <FunctionKeys>, a word
;; Out: d0 = the address of the `InstalledProgram`, or 0
FindProgramByKey = $E2454A

;; Calls <ResetWindows>, and lets the other applications run.
ResetAesWindows = $E24592

;; Calls <RunFileSelector>, and lets the other applications run.
;; In: a7 = the stack, with the return address, what <RunFileSelector> takes: four addresses
;; Out: d0 = its result
AskForFileName = $E245A6

;; Loads a resource file for the Desktop, and lets the other applications run.
;; In: a7 = the stack, with the return address, the address of the file's path
;; Out: d0 = what <LoadResource> returns
LoadDesktopResource = $E245D8

;; Gives the mouse pointer a shape, with <ChangeMouse> in TOS 2.06 and `SetMouseShapeAndYield` in 2.05, and lets the
;; other applications run.
;; In: a7 = the stack, with the return address, the shape, a word, and the address of an own one
ChangeMousePointer = $E24600

;; Shows the mouse pointer with the VDI's call.
;; In: a7 = the stack, with the return address, 0 to show it even when it was hidden more than once, a word
ShowVdiMouse = $E2461E

;; Hides the mouse pointer with the VDI's call.
HideVdiMouse = $E24640

;; Clears the screen after text, with the VDI's call.
LeaveTextScreen = $E24658

;; Clears the screen for text, with the VDI's call.
EnterTextScreen = $E24678

;; Keeps what the VDI draws within a rectangle, or no longer does.
;; In: a7 = the stack, with the return address, 1 or 0, a word, and the address of two corners, a column and a line each
SetClippingArea = $E24698

;; Takes an object of the desktop's tree that isn't used, for a new icon, and puts it into the first free cell.
;; Out: d0 = its number, or -1 when there is none
TakeFreeIcon = $E246EA

;; Takes the selection from the desktop's icons.
DeselectIcons = $E2483C

;; Handles a click on an item, or beside one: selects it, drags it, or opens it.
;; In: a7 = the stack, with the return address, the number of clicks, the state of the Shift keys, and the mouse's
;;   place, a column and a line, four words
ClickItem = $E248AC

;; Copies, moves, deletes or counts what is selected, with all that is in its folders.
;; In: a7 = the stack, with the return address, the address of the first item's path; that of the path where it goes;
;;   what to do, one of `FileOperation`, a word; the addresses for the number of folders, of files and of bytes, three
;;   long words, which all but counting takes them from; the item's kind; and 1 to go on with the other selected items,
;;   two words
;; Out: d0 = 0 when the target is the cartridge; 1 when <IsAborted> is set; and otherwise the result of the last item
;;   that was handled: 1, 0 when it failed, or 5 when it was skipped. It is 0 when there was none. Items of the
;;   cartridge, a drive that isn't to be deleted, and the end after <DesktopText::INTO_ITSELF> don't change it
HandleFiles = $E24AB2

;; Copies, moves or deletes one item, whose paths <PreparePaths> has made.
;; In: a7 = the stack, with the return address, 1 for a file or 3 for a folder, a word
;; Out: d0 = 1, 0 to end, or 5 when the file was skipped, or the last file in a folder that is copied
HandleItem = $E24D7C

;; Copies, moves or deletes all that is in the folder of <SourcePath>. It calls itself for the folders in it.
;; Out: d0 = 1, 5 when the last file in it was left out, or 0 to end
HandleFolder = $E24F2E

;; Counts a file, or all that is in a folder.
;; In: a7 = the stack, with the return address, the address of its path, which ends with `*` for a folder
;; Out: d0 = 1, or 0 when it failed
CountItem = $E25462

;; Counts the files, folders and bytes in the current folder. It calls itself for the folders in it.
;; Out: d0 = 1, or 0 when it failed
CountFolder = $E254AC

;; Copies or moves the file of <SourcePath> to <TargetPath>. It moves by giving the file its new path, and copies it
;; when that fails. TOS 2.05 copies only between drives or when the new path is refused, and any other error ends all.
;; In: a7 = the stack, with the return address, the address of the file's name
;; Out: d0 = 1, 0 to end, or 5 when it was skipped
CopyFile = $E255FC

;; Gets the memory for <SourcePath> and <TargetPath> and sets them up for an item, and makes the folder that a folder is
;; copied to.
;; In: a7 = the stack, with the return address, the address of the item's path, and that of the path where it goes
;; Out: d0 = 1 for a file, 3 for a folder, 5 when it was skipped, or 0 to end
PreparePaths = $E25AA0

;; Creates the folder of <TargetPath>, after asking about one that exists.
;; In: a7 = the stack, with the return address, the address of its name
;; Out: d0 = 1, 5 to skip it, or 0 to end
MakeTargetFolder = $E25C66

;; Deletes the empty folder of <SourcePath>, unless it is the root of a drive.
;; Out: d0 = 1, or 0 to end
DeleteSourceFolder = $E25D66

;; Copies a path up to its `*`.
;; In: a7 = the stack, with the return address, the address of the path, and that for the copy
;; Out: d0 = 1 when it had a `*`, or 0
CopyPathStart = $E25E22

;; Gets twice the memory for a path when another name might not fit any more.
;; In: a7 = the stack, with the return address, its length and the size of its memory, two words, and the address of the
;;   path's address. The caller's length and size don't change (an original fault)
GrowPath = $E25E60

;; Replaces a path's pattern, from its first `*` on, by a name.
PutNameIntoPath = $E25EC4

;; Takes the `\` from the end of a path, or the `\*.*`.
;; In: a7 = the stack, with the return address, the address of the path
CutPattern = $E25EFA

;; Takes the last name from a path, but not the `\` before it.
;; In: a7 = the stack, with the return address, the address of the path
CutLastName = $E25F26

;; Finds out whether something with the name of a copy exists, and asks what to do then.
;; In: a7 = the stack, with the return address, the address of the name, and 7 for a file or 8 for a folder, a word
;; Out: d0 = 1 or 4 to go on, 0 to end, 5 to skip it, 6 to stop, or <RETRIES_NAME> when the name has been changed
SettleName = $E25F5C

;; Shows the dialog about two items with the same name, in which the user can change the new one's name.
;; In: a7 = the stack, with the return address, the address of the name; 7 for a file or 8 for a folder, a word; and 1
;;   when the user has asked for the dialog, or 0 for a name that exists, a word
;; Out: d0 = 4 to go on, 5 to skip it, 6 to stop, or <RETRIES_NAME>
AskForName = $E26082

;; Converts a file's name into the form for a dialog, or back.
;; In: a7 = the stack, with the return address, the address of the name, and 0 for the dialog's form or 1 for GEMDOS's,
;;   a word
ConvertName = $E26224

;; Copies the last name of a path.
;; In: a7 = the stack, with the return address, the address for the name, and that of the path
GetLastName = $E26270

;; Shows a number in the dialog about copying, when it is on the screen.
;; In: a7 = the stack, with the return address, the object, a word, and the number, a long word
ShowProgress = $E262C8

;; Shows a name in the dialog about copying, when it is on the screen.
;; In: a7 = the stack, with the return address, the object, a word, and the address of the name
ShowProgressName = $E26300

;; Shows a folder's name in the dialog about copying, and no file's name.
;; In: a7 = the stack, with the return address, the address of the name
ShowFolderName = $E2635C

;; Shows the dialog for formatting and copying disks, and does it.
;; In: a7 = the stack, with the return address, the address of the drive's letter, and 0 to format or 1 to copy, a word
RunDiskDialog = $E263E2

;; Formats a floppy disk as the dialog says, and tells how much room it has.
;; In: a7 = the stack, with the return address, the address of the dialog's tree
;; Out: d0 = 0 when it is done and the user chose `Quit`, or not 0 after an error or for `Continue`, to format another
;;   disk
FormatWholeDisk = $E266E4

;; Copies all sectors of a disk to another one, as many at a time as there is memory for, and gives the copy a serial
;; number of its own. With one drive the BIOS asks for the disks.
;; In: a7 = the stack, with the return address and the dialog's tree
;; Uses: d0-d2, a0-a2
CopyWholeDisk = $E26B94

;; Reads or writes sectors with the BIOS. After an error an alert asks whether to try again.
;; In: a7 = the stack, with the return address, `Rwabs`'s direction, a word, the buffer's address, and the number of the
;;   sectors, the first one, and the drive, three words
;; Out: d0 = 0, or the alert's button, 2, when it was given up
;; Uses: d1-d2, a0-a2
TransferOrAsk = $E26EC2

;; Marks a cluster as bad in a file allocation table with 12 bits for each.
;;
;; It takes the table for an array of words with a byte in each, but <FormatWholeDisk> writes bytes to the disk. So the
;; mark comes to twice its place, and there the high bytes of the two words are changed as well.
;; In: a7 = the stack, with the return address, the cluster, a word, and the table's address
;; Uses: d0-d2, a0-a2
MarkBadCluster = $E26F10

;; Makes the bar of a floppy drive in the dialog about formatting longer, by one step.
;; In: a7 = the stack, with the return address, the address of the dialog's tree, and 0 for drive A or 1 for B, a word
MoveBar = $E26FC4

;; Draws an object of a dialog and what is in it on the screen.
;; In: a7 = the stack, with the return address, the address of the tree, and the object, a word
DrawObjectNow = $E2704C

;; Prints a text, and asks what to do when the printer doesn't take it. Control+C, Undo or Q ends the printing.
;; In: a7 = the stack, with the return address, 1 for a printer at the serial port or 0 at the parallel one, a word, and
;;   the address of the text
;; Out: d0 = 1, or 0 when it was ended
PrintText = $E270BA

;; Prints what is in the top window as lines of text.
PrintTopWindow = $E27168

;; Asks for a name, and creates a folder with it in a window's folder.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`
MakeFolder = $E272E2

;; Sorts the items of a window with Shell's method. Folders come first, unless the order is <SortOrder::NONE>.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, and the order, one of `SortOrder`, a
;;   word
SortItems = $E27496

;; Puts the items of a window into its objects, from a certain one on.
;; In: a7 = the stack, with the return address, the first item, a word, and the address of the `DesktopWindow`
FillObjects = $E276BE

;; Reads a window's folder into the memory, and sorts it.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`
;; Out: d0 = 1, or 0 when the first search had an error; a later error or a lack of memory only ends the reading
ReadFolder = $E27856

;; Makes the path of the Desktop's settings file: on drive C when there is one, or on drive A.
;; In: a7 = the stack, with the return address, the address for the path
MakeSettingsPath = $E27AC0

;; The hexadecimal digit of a number from 0 to 15, or a space for another number.
MakeHexDigit = $E27AF4

;; Copies a name up to the `@` that ends it, without the spaces before it.
;; Out: d0 = the place after the `@`, or after the 0 when the text ends before one
ReadName = $E27B32

;; Reads two hexadecimal digits. The number $FF becomes -1.
;; Out: d0 = the place after the digits and the character that follows them
ReadHexNumber = $E27B6A

;; Writes a number's low byte as two hexadecimal digits and a space.
;; Out: d0 = the place after them
WriteHexNumber = $E27BAE

;; Writes a name with its end, an `@` and a space.
;; Out: d0 = the place after them
WriteName = $E27BEC

;; Reads a line of the settings that puts an icon on the desktop.
;; In: a7 = the stack, with the return address, the address of the line, from its letter on
;; Out: d0 = the address behind it, or that behind its letter when the line is passed over
ReadIconSetting = $E27C1C

;; Reads a line of the settings about an installed program, or about an icon for some files.
;; In: a7 = the stack, with the return address, the address behind the line's letter and the space after it
;; Out: d0 = the address behind the line, or behind its letter when the line is passed over
ReadProgramSetting = $E27E3E

;; Reads the text of the settings, line by line.
;; In: a7 = the stack, with the return address, the address of the text
ReadSettingLines = $E27F4C

;; Reads the Desktop's settings: from the AES when it has them from before, from the file, or from the ROM.
ReadSettings = $E283EC

;; The value of a hexadecimal digit. The letters have to be capitals, and anything else counts as 0.
ReadHexDigit = $E285A4

;; Writes the line of the settings about a window.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, and that for the line
;; Out: d0 = the address behind it
WriteWindowSetting = $E285E8

;; Writes the text of the Desktop's settings for the AES, and into the file too when that is asked for.
;; In: a7 = the stack, with the return address, 1 for the file, a word
;; Out: d0 = in TOS 2.06, 0 when there is not enough memory to make the text, or else 1, also when it isn't kept; TOS
;;   2.05 gives nothing
WriteSettings = $E286C6

;; Finds the place of a cell on the desktop.
;; In: a7 = the stack, with the return address, the cell's column and row, two words, and the addresses for the column
;;   and the line of an object there
PlaceInCell = $E28DAC

;; Finds the place of the cell of the desktop that is nearest to a place.
;; In: a7 = the stack, with the return address, the place, a column and a line, two words, and the addresses for those
;;   of the cell
PlaceInGrid = $E28DF6

;; Uses the desktop's and the windows' backgrounds that the settings have for the number of colors on the screen, or
;; puts the present ones into the settings.
;; In: a7 = the stack, with the return address, 1 to use them, or 0 to keep them, a word
SwapBackgrounds = $E28ECE

;; Takes the selected icons from the desktop.
RemoveIcons = $E28F60

;; Shows the dialog about installing an application for each selected program.
InstallApplication = $E2900C

;; Shows the dialog about the desktop's icons, for each selected one or for a new one.
InstallIcon = $E295C6

;; Copies the shape of an icon: its pictures, its letter and the letter's place, but not its text.
;; In: a7 = the stack, with the return address, the address of the `IconDetails`, and that for the copy
CopyIconShape = $E299BE

;; Shows the dialog about which icon files or folders of some name have in the windows.
InstallWindowIcon = $E299F8

;; Gives each drive an icon on the desktop, and takes those of drives that don't exist.
InstallDevices = $E29DAC

;; Counts for a while: longer, the lower the number of the speed of double clicks is.
WaitForClickSpeed = $E29F28

;; Gets the memory for 48 more installed programs.
;; Out: d0 = 1, or 0 when there is not enough memory
MakePrograms = $E29F78

;; Gets the memory for the paths of the icons and installed programs, and for the programs themselves.
;; Out: d0 = 1, or 0 when there is not enough memory
PreparePrograms = $E2A082

;; Copies a path into the memory for them, and keeps its address.
;; In: a7 = the stack, with the return address, the address of the path, which ends with a 0 or a `@`, and that for its
;;   new address
;; Out: d0 = the address behind the path, or, when it can't be kept and the new address is 0, that of the first letter
;;   that wasn't copied
KeepPath = $E2A0E8

;; Copies the paths that are in use to new memory, without the gaps that others have left.
;; Out: d0 = 1, or 0 when there is not enough memory
CollectPaths = $E2A148

;; Writes a menu item's key into its text, or takes it from there.
;; In: a7 = the stack, with the return address, the index in <MenuKeyItems>, a word
ShowMenuKey = $E2A23A

;; Writes the keys into the texts of all menu items.
ShowMenuKeys = $E2A2D8

;; Looks for a key in a table.
;; In: a7 = the stack, with the return address, the key, a word; the address of the table, which ends with a 0; and that
;;   for the index, a word
;; Out: d0 = 1, or 0
FindKey = $E2A2FC

;; Enables the menu items that can be used now, and disables the others.
EnableMenuItems = $E2A342

;; Selects all items of the top window that its pattern allows.
SelectAllItems = $E2A4D4

;; Does what a key asks for: starts the program of a function key, chooses a menu item, changes the resolution, opens or
;; shows a drive, moves a window's content, prints a window, shows the help, ends the selection, or reads a window's
;; folder again.
;; In: a7 = the stack, with the return address, the key, a word
HandleKey = $E2A564

;; Asks for the pattern that the files in a window have to fit.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`
SetFileMask = $E2A88E

;; Moves a window's content for a click on an arrow or beside a slider. For an arrow, it goes on while the button is
;; held.
;; In: a7 = the stack, with the return address, the address of the `GemMessage`
StepWindow = $E2A98E

;; Handles the items of the menu "Options".
;; In: a7 = the stack, with the return address, the item, a word
ChooseOption = $E2AA9E

;; Handles the items of the menu "View", and puts the check marks there.
;; In: a7 = the stack, with the return address, the item, a word
ChooseView = $E2AD52

;; Handles the items of the menu "File".
;; In: a7 = the stack, with the return address, the item, a word
ChooseFileItem = $E2AE98

;; Handles the choice of a menu item.
;; In: a7 = the stack, with the return address, the address of the `GemMessage`
HandleMenu = $E2B0D2

;; Handles a message of the AES.
;; In: a7 = the stack, with the return address, the address of the `GemMessage`
HandleMessage = $E2B152

;; Waits for clicks, keys and messages, and handles them until <EndReasonNow> is set.
RunDesktop = $E2B5BC

;; Adds up all free memory: takes all pieces, and gives them back.
;; Out: d0 = the number of bytes
CountFreeMemory = $E2B69C

;; Shows the dialog about the keys of the menu items, the function keys' programs, and what programs are started with.
ConfigureDesktop = $E2B72A

;; Looks for the first file or folder of a path with wildcards, in the cartridge when the path starts with `c`. The
;; mouse pointer is a bee in the meantime, but not for the cartridge.
;; In: a7 = the stack, with the return address, the path's address and the attributes that are allowed, a word
;; Out: d0 = 0 or GEMDOS's error; for the cartridge 0 when it has a program with that name, or else 1. When GEMDOS has
;;   found a file, <DesktopSearch> has it; for the cartridge it isn't changed
LookForFile = $E2BAEA

;; Makes sure that there is room for a path: when it has more levels of folders than <FolderLevels>, <SetFolderLevels>
;; gets more memory for the paths.
;; In: a7 = the stack, with the return address, the path's address
;; Out: d0 = 1 when the path can be used, or 0 when there is not enough memory
IsPathAllowed = $E2BB50

;; Tells whether a disk can be read, by a search for its first file or folder.
;; In: a7 = the stack, with the return address, the drive's letter, a word
;; Out: d0 = 1 when it can, also when the disk is empty, or 0
HasFiles = $E2BB84

;; Tells the address of the details of one of the icons' shapes, <IconTreeObjects>.
;; In: a7 = the stack, with the return address, the shape, a word; one beyond the last counts as the last one
;; Out: d0 = the address of its `IconDetails`
GetIconShape = $E2BBF2

;; Tells the address of one of the Desktop's trees of objects.
;; In: a7 = the stack, with the return address, the tree's number, `DesktopTree`, a word
;; Out: d0 = its address
GetTree = $E2BC24

;; Tells the address of one of the Desktop's texts.
;; In: a7 = the stack, with the return address, the text's number, a word
;; Out: d0 = its address
GetTextOfDesktop = $E2BC42

;; Tells the address of the record of what a window shows at a place.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, and the place in the window, from 1
;;   on, a word
;; Out: d0 = the address of the `FolderItem`
GetWindowItem = $E2BC62

;; Puts a window's items into its objects again, from the first one shown, and has the window drawn.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`
RedrawContent = $E2BC92

;; Draws a window's content anew and sets its information line.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`
RenewWindow = $E2BCC6

;; Puts together the path of one of a window's items.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, and that of the name
;; Out: d0 = the address of the path, <DesktopWindow::ITEM_PATH>
GetItemPath = $E2BCDE

;; Tells whether an object of a tree can be seen: whether its top left corner is in the root's rectangle.
;; In: a7 = the stack, with the return address, the tree's address, and the object, a word
;; Out: d0 = 1 when it can, or 0
IsObjectVisible = $E2BD18

;; Puts a file's name into a dialog's field, without the period.
;; In: a7 = the stack, with the return address, the address of the dialog's tree, the object, a word, and the name's
;;   address
SetNameField = $E2BD66

;; Gives the mouse pointer one of the AES's shapes.
;; In: a7 = the stack, with the return address, the shape, a word
SetPointer = $E2BD9A

;; Makes the mouse pointer a bee, or an arrow again.
;; In: a7 = the stack, with the return address, 1 for the bee, or 0 for the arrow, a word
ShowBusy = $E2BDB0

;; Draws one object of a dialog again.
;; In: a7 = the stack, with the return address, the address of the dialog's tree, and the object, a word
DrawPart = $E2BDD0

;; Looks for an entry of the list that programs and the BIOS keep at <p_cookies>.
;; In: a7 = the stack, with the return address, the entry's name, a long, and the address for its value, a long
;; Out: d0 = 1 when it is there, or 0
FindCookie = $E2BE44

;; Puts a decimal number at the right end of a dialog's field, over spaces.
;; In: a7 = the stack, with the return address, the address of the dialog's tree, the object, a word, and the number, a
;;   long
PutNumberIntoField = $E2BE8A

;; Counts the backslashes in a path.
;; In: a7 = the stack, with the return address, the path's address
;; Out: d0 = their number
CountLevels = $E2BF18

;; Puts a dialog into the middle of the screen and draws it.
;; In: a7 = the stack, with the return address, the dialog's number, `DesktopTree`, a word
;; Out: d0 = the address of its tree
ShowDialog = $E2BF48

;; Waits for messages and time events after a dialog has gone, and handles the messages, until there is none.
WaitForDesktopEvent = $E2BFA8

;; Has what a dialog has covered drawn again.
;; In: a7 = the stack, with the return address, the dialog's number, `DesktopTree`, a word
HideDialog = $E2C03E

;; Lets the user work with a dialog that is on the screen, and makes the button that ended it look unused again.
;; In: a7 = the stack, with the return address, the address of the dialog's tree, and the field to start with, a word
;; Out: d0 = the button
AskInDialog = $E2C09A

;; Shows a dialog, lets the user work with it, and takes it away.
;; In: a7 = the stack, with the return address, the dialog's number, `DesktopTree`, and the field to start with, two
;;   words
;; Out: d0 = the button that ended it
RunDesktopDialog = $E2C0D0

;; Writes a decimal number without a sign. It has to be below $80000000, as the division takes signs into account.
;; In: a7 = the stack, with the return address, the number, a long, and the address for the text
WriteNumber = $E2C100

;; Finds the last backslash of a path.
;; In: a7 = the stack, with the return address, the path's address
;; Out: d0 = its address, or the path's address when there is none
FindLastSlash = $E2C1BC

;; Takes the name of the last folder out of a path that ends with a backslash and a mask.
;; In: a7 = the stack, with the return address, the path's address, the address for a text, and 1 to take the folder
;;   out of the path as well, a word. The text gets the folder's name without the mask, or when it is taken out, the
;;   mask
;; Out: d0 = 1, or 0 when the path is that of a drive
GetFolderName = $E2C1F0

;; Makes a path that of the folder one level up.
;; In: a7 = the stack, with the return address, the path's address
LeaveFolder = $E2C278

;; Puts a folder's name into a path, before its mask.
;; In: a7 = the stack, with the return address, the addresses of the name and of the path
EnterFolder = $E2C2A2

;; Puts a name in the place of what follows a path's last backslash.
;; In: a7 = the stack, with the return address, the addresses of the name and of the path
SetNameInPath = $E2C2F6

;; Shows one of the Desktop's texts as an alert.
;; In: a7 = the stack, with the return address, the button for Return, and the text's number, two words
;; Out: d0 = the button that was pressed
ShowDesktopAlert = $E2C31E

;; Shows one of the Desktop's texts as an alert, with the first button for Return.
;; In: a7 = the stack, with the return address, the text's number, a word
;; Out: d0 = the button that was pressed
ShowPlainAlert = $E2C33C

;; Tells the middle of a rectangle.
;; In: a7 = the stack, with the return address, the address of the `Rectangle`, and that for the place, a column and a
;;   line, two words
FindRectangleMiddle = $E2C350

;; Writes a number below 100 with two digits.
PutTwoDigits = $E2C394

;; Writes a file's time as six characters: the hour from 1 to 12 and the minute with two digits each, and `am` or `pm`.
PutTime = $E2C3E6

;; Writes a file's date as six digits: the month, the day, and the year without its century.
PutDate = $E2C46C

;; Writes the line that a window with text shows for a file or a folder: a mark for a folder or for a file that can't be
;; written, the name, the size, the date and the time.
;; In: a7 = the stack, with the return address, the address of the `FolderItem`, and that for the text
;; Out: d0 = the address of the text's end
DescribeItem = $E2C4D4

;; Finds the name at the end of a path.
;; In: a7 = the stack, with the return address, the path's address
;; Out: d0 = its address
FindNameInPath = $E2C68E

;; Copies the name at the end of a path.
;; In: a7 = the stack, with the return address, the path's address, and the address for the name
CopyItemName = $E2C6B4

;; Copies the name of a path's last folder.
;; In: a7 = the stack, with the return address, the path's address, and the address for the name
CopyFolderName = $E2C6D2

;; Tells whether a path doesn't match another one that can end with a `*`.
;; In: a7 = the stack, with the return address, the addresses of the path with the `*`, and of the other one
;; Out: d0 = 1 when they differ, or 0; also 0 when the first one ends while the other one goes on, as nothing looks
;;   whether that has ended too
DiffersFromMask = $E2C6EA

;; Shows one of the Desktop's texts as an alert with a file's name in it. From TOS 2.06 on, the characters `[`, `]` and
;; `|`, which mean something in an alert, are taken out of the name first, also in the caller's path.
;; In: a7 = the stack, with the return address, the path's address, and the text's number, a word
;; Out: d0 = the button that was pressed
ShowNameAlert = $E2C746

;; Reads a decimal number without a sign.
;; In: a7 = the stack, with the return address, the text's address, and the address for the number, a long
;; Out: d0 = 1, or 0 when the text has anything but digits or the number is found to be too large. Not every one is: of
;;   `6000000000` only the low 32 bits come out
ReadNumber = $E2C7CE

;; Asks the VDI for the first answer of its escape 1, the lines of text on the screen.
;; In: a7 = the stack, with the return address, the address for the answer, a word
GetTextRows = $E2C850

;; Opens a window for each path that the settings have given, and forgets the paths that can't be shown.
OpenSavedWindows = $E2C87A

;; Gives a window its path for its title. In a window as wide as the desktop, or with 127 letters or more, the start of
;; a path that is longer than the title's line is left out.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`
SetWindowTitle = $E2C8D0

;; Reads the folder that a window shows, and sets the window's title, its sliders and what it shows.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, and four words: the icon or the item
;;   that it opens from, or 0; 1 to open the window on the screen; 1 to set both sliders to their start; and 1 to have
;;   the window drawn
;; Out: d0 = 1, or 0 when the folder can't be shown
FillWindow = $E2C962

;; Does the menu's Show Information: for the selected items, or without any for the drive of the window on top.
ShowInformation = $E2CA88

;; Shows the information dialog for each selected item in turn, and renames a file or folder and changes its attribute
;; when the user asks for that. At the end, what shows a changed drive is drawn again.
ShowItemInformation = $E2CAD6

;; Shows the information dialog for a drive: its label, what is on it and how much is free.
;; In: a7 = the stack, with the return address, the path's address, which starts with the drive's letter. The rest of it
;;   can be changed
;; Out: d0 = 0 when the user has pressed Cancel, and otherwise 1
ShowDriveInformation = $E2D1E8

;; Makes a window show the folder one level up. From the top level on, the window is closed.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`
CloseFolder = $E2D3B2

;; Closes the window on top.
CloseTopWindow = $E2D434

;; Opens something: a window for a drive or a folder, or a program or a document. An icon whose file isn't there any
;; more can be removed or given another file.
;; In: a7 = the stack, with the return address, the place of the icon on the desktop or of the item in the window, and 0
;;   for the desktop or 1 for a window, two words, and the address of the `DesktopWindow`, or 0
OpenItem = $E2D47A

;; Opens a file or a folder. A folder opens in the same window, or with the Alternate key in a new one. A file is
;; started, shown or printed.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, or 0 for an icon of the desktop; the
;;   item's place, a word; and the address of the command line that the program gets, with its length in front
OpenIconFile = $E2D650

;; Opens a new window that shows a folder.
;; In: a7 = the stack, with the return address, the icon that the window opens from, or 0, a word; the path's address;
;;   and 1 to set both sliders to their start, a word
;; Out: d0 = 1, or 0 when it can't be shown
OpenWindowFor = $E2D78E

;; Draws a box that grows from an icon to a window, or shrinks the other way.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, and four words: the icon or item, or
;;   0 for none; 1 when it is on the desktop, or 0 when it is in the window; 1 to let the box grow, or 0 to let it
;;   shrink; and 1 when it is to reach the whole desktop, or 0 for the window's inside
DrawOpening = $E2D858

;; Tells whether the system has a drive.
;; In: a7 = the stack, with the return address, the drive's letter, a word
;; Out: d0 = 1 when it has, or 0
IsDriveThere = $E2D960

;; Tells whether the system has a drive, and shows an alert when it hasn't.
;; In: a7 = the stack, with the return address, the drive's letter, a word
;; Out: d0 = 1 when it has, or 0
IsDriveAllowed = $E2D99C

;; Changes what the Desktop keeps about a file or a folder when its path has changed or it has gone: icons of the
;; desktop, installed applications and keys. An icon that has lost its file is hidden.
;; In: a7 = the stack, with the return address, the address of the old path, and that of the new one, or 0 when the file
;;   has gone
RenameIcons = $E2D9D0

;; Has the user look for a file with the file selector, and keeps its path.
;; In: a7 = the stack, with the return address, the icon, a word, the address of the path's address, and 1 when a file
;;   has to be chosen, a word
LocateItem = $E2DB96

;; Shows the preferences dialog, and takes over what the user has chosen. A new resolution ends the Desktop.
SetPreferences = $E2DC52

;; Shows the dialog for the colors and patterns of the desktop and of the windows, and changes both.
SetColorsAndStyles = $E2DE0A

;; Scrolls a window so far that one of its items can be seen, and draws it.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, and the item's index, from 0 on, a
;;   word
ShowItemAt = $E2E034

;; Does the menu's Search: looks for the files that fit a name with wildcards on the selected drives and in the selected
;; folders, or in the window on top when nothing is selected, and selects what it finds. When only files are selected,
;; it finds nothing.
;; In: a7 = the stack, with the return address, the address of the name. It is changed: see <CompletePattern>
SearchItems = $E2E198

;; Looks for files in GEMDOS's current folder and in all folders below it. A window shows each folder that has some, and
;; the user is asked whether to go on.
;; In: a7 = the stack, with the return address, the address of the name with wildcards
;; Out: d0 = 1 when the search is to end, or 0
SearchFolder = $E2E348

;; Shows the current folder in a window, and selects the files there that fit a name. The first time it opens a new
;; window, and later it uses the one on top.
;; In: a7 = the stack, with the return address, the address of the name with wildcards
;; Out: d0 = 1, or 0 when there is no memory or no window, or the folder can't be shown
ShowFound = $E2E514

;; Makes a search name one that GEMDOS takes: puts a `*` behind the name and one behind an extension that are shorter
;; than they can be, and `*.*` behind a name without a period.
;; In: a7 = the stack, with the return address, the address of the name, with room for 4 more characters
CompletePattern = $E2E76C

;; Takes the selection from the item that <GetNextSelected> has found last, without drawing it.
DeselectItem = $E2E830

;; Finds the object of the desktop or of a window that is at a place on the screen. An icon counts where its picture or
;; its name is.
;; In: a7 = the stack, with the return address, the address of the tree; the place, a column and a line, two words; and
;;   1 to take the first object there, or 0 for the last one, which is drawn on top
;; Out: d0 = the object, 0 for the tree's own area, or -1 when the place is outside
FindIconAt = $E2E87A

;; Looks for a selected item, in the windows from the top on and then on the desktop, and sets <ObjectIsInWindow>,
;; <WindowOfSelection>, <SelectedObject> and <HasSelectedObject>.
FindSelectedPlace = $E2EA2C

;; Finds out where the selected items are, and sets <SelectionIsInWindow>, <SelectedWindow> and <HasSelection>.
FindSelection = $E2EAEC

;; Goes on to the next selected item, for <GetFirstSelected>.
;; In: a7 = the stack, with the return address, the address for the address of its path, and that for its kind,
;;   `DesktopKind`, a word
;; Out: d0 = 1, or 0 when there is no other
GetNextSelected = $E2EB74

;; Finds the first selected item, on the desktop or in a window. The routines <GetNextSelected> and <DeselectItem> go on
;; from there.
;; In: a7 = the stack, with the return address, the address for the address of its path, and that for its kind,
;;   `DesktopKind`, a word
;; Out: d0 = 1, or 0 when nothing is selected, or on the desktop only icons without a path, such as the trash can
GetFirstSelected = $E2EC62

;; Finds what is at a place on the screen: something in a window, a window, or an icon of the desktop.
;; In: a7 = the stack, with the return address, the place, a column and a line, two words; the address for the address
;;   of the `DesktopWindow`; and those for the object and for 1 in a window or 0 on the desktop, two words. The object
;;   is 0 for no icon
;; Out: d0 = 1, or 0 when there is nothing of the Desktop
FindUnderMouse = $E2ED14

;; Finds the next selected object of a tree that isn't hidden.
;; In: a7 = the stack, with the return address, the object to start with, a word, the address of the tree, and that for
;;   the object, a word
;; Out: d0 = 1, or 0 when there is none
FindSelectedObject = $E2EDE2

;; Goes on to the next selected icon of the desktop that has a path, for <GetNextSelected>.
;; In: a7 = the stack, with the return address, the address for the address of its path, and that for its kind,
;;   `DesktopKind`, a word
;; Out: d0 = 1, or 0 when there is no other
GetNextIcon = $E2EE38

;; Puts two texts together as a program's command line, with the length in front.
;; In: a7 = the stack, with the return address, the addresses of the second and of the first text, and that for the
;;   command line
;; Out: d0 = 1, or 0 when it is too long
JoinCommand = $E2EEFE

;; Makes a text a program's command line, with the length in front.
;; In: a7 = the stack, with the return address, the addresses of the text, and that for the command line
;; Out: d0 = 1, or 0 when it is too long
MakeCommand = $E2EF74

;; Shows a file on the whole screen, and has the desktop drawn again.
;; In: a7 = the stack, with the return address, the path's address
ShowFile = $E2EF90

;; Shows the dialog that names the file that is printed, without a name.
ShowPrintDialog = $E2F02A

;; Prints a file, and shows its name in the dialog.
;; In: a7 = the stack, with the return address, the path's address
;; Out: d0 = what <TypeFile> answers: 0 to print no more
PrintFile = $E2F05C

;; Prints the selected files and programs, and takes the selection from each.
PrintSelection = $E2F0B2

;; Asks for a program with its command line, and starts it.
RunCommand = $E2F1AE

;; Makes a path's folder GEMDOS's current one, and its drive the current drive.
;; In: a7 = the stack, with the return address, the path's address. It is changed for a moment
;; Out: d0 = 1, or 0 when it can't be done
SetFolderOfPath = $E2F2AA

;; Starts a program, or for a document the program that is installed for it, with the document's path or name for its
;; command line. A document without such a program is shown or printed.
;; In: a7 = the stack, with the return address, the path's address; the address of the `DesktopWindow` that gives it, or
;;   0; the item's place, a word; and the address of the command line that the program gets, with its length in front
StartFile = $E2F388

;; Has the AES start a program when the Desktop ends, which it then does. Before that it makes a folder the current one,
;; and keeps the Desktop's state.
;; In: a7 = the stack, with the return address, the path's address; that of the command line; and two words, 1 for a
;;   program with graphics, and 1 for the program's own folder or 0 for that of the window on top
StartProgram = $E2F5CE

;; Shows a file as text on the screen, or prints it.
;; In: a7 = the stack, with the return address, the address of the file's path, and 1 to print it, a word
;; Out: d0 = 1, also when a key has ended it or the file can't be read to its end; or 0 without memory, when the file
;;   can't be opened, or when the printer is silent and the user gives up
TypeFile = $E2F714

;; Asks for a key while a file is shown. The mouse's left button counts as the space key, and its right one as
;; Control-C.
;; Out: d0 = the key, as the BIOS gives it, or 0 without one; zero = set without one
;; Uses: d1-d2, a0-a2
AskForKey = $E2FA0C

;; Looks for a key while a file is shown, or waits for one.
;;
;; The space key goes on for a page, Return for a line, and D or Control-D for half a page. Q, Control-C and Undo end
;; it. Control-S stops until one of these keys or Control-Q comes.
;; In: a7 = the stack, with the return address, a word, 1 to wait for a key or 0 to go on without one, and the address
;;   of the count of the lines on the page
;; Out: d0 = 1 to end, or 0 to go on
;; Uses: d1-d2, a0-a2
AskForMore = $E2FA58

;; Shows a text on the screen with the BIOS.
;; In: a7 = the stack, with the return address and the text's address
;; Uses: d0-d2, a0-a2
ShowPlainText = $E2FB08

;; Has the menu's last item show whether the caches or the blitter are on, just before that item is drawn: the routine
;; that the AES calls for <MenuItem::BLITTER>, the item before it. It draws nothing itself.
;; In: a7 = the stack, with the return address, the address of the `DrawingRequest`
;; Out: d0 = 0, a word
RefreshCacheItem = $E2FB3A

;; Reads the user's own icons, DESKICON.RSC, from drive C or A.
;; Out: d0 = 1, or 0 when the icons of the ROM stay
LoadIcons = $E2FB4A

;; Gets the memory for the `DesktopIcon` records, and gives each object of the desktop one of them. All are hidden.
;; Out: d0 = 1, or 0 when there is not enough memory
MakeIconRecords = $E2FC42

;; Moves one of the menus to the left when it would not fit on the screen.
;; In: a7 = the stack, with the return address, the menu's object, a word
MoveMenuOnScreen = $E2FD36

;; Gets the Desktop's trees and icons, and works out the sizes that windows and icons need.
PrepareDesktop = $E2FDC4

;; The Desktop as a program of the AES: reads the settings, shows the desktop, handles its events until a program is
;; started or the resolution changes, and gives its memory back. Another settings file starts it anew.
;; Out: d0 = 0 after a change of the resolution, or 1 otherwise: when the AES has a program to start, or when there is
;;   not enough memory
RunNewDesktop = $E3005C

;; Finds out from the cookies `_VDO` and `_CPU` what the machine is, and which resolutions the preferences offer.
FindMachine = $E30324

;; Changes the register of a 68020's or 68030's caches.
;; In: a7 = the stack, with the return address, the value for it, or -1 to leave it, a long
;; Out: d0 = its value now
SwitchCaches = $E303EC

;; Makes the menu's last item show whether the blitter, or on a 68030 the caches, are in use, and switches them on or
;; off. The item is gray without a blitter.
;; In: a7 = the stack, with the return address, 1 to set them as <BlitterIsOn> or <UsesCaches> says, or 0 only to read
;;   them, a word
SetCacheItem = $E30416

;; Copies the settings' text, which <RenamePaths> may change later.
;; Out: d0 = the address behind the copy's 0, or 0 when there is not enough memory. <SettingsCopy> has the copy's
;;   address
CopySettings = $E3051A

;; Changes a path in the copied settings, wherever a line names a file or a folder, or takes the lines out.
;; In: a7 = the stack, with the return address, the address of the old path, and that of the new one, or 0
RenamePaths = $E3056A

;; Writes the copied settings back to their file when <RenamePaths> has changed them.
SaveSettings = $E307CC

;; Shows in a window's information line how many items there are, or how many are selected, and their bytes.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`
SetInfoLine = $E30872

;; Goes on to the next open window down, for <GetTopWindow>.
;; Out: d0 = the address of its `DesktopWindow`, or 0
GetNextWindow = $E30982

;; Finds the Desktop's window that lies on top.
;; Out: d0 = the address of its `DesktopWindow`, or 0
GetTopWindow = $E309BC

;; Reads the folder again in each window that shows one of a drive. A folder that has gone gives way to the top level.
;; In: a7 = the stack, with the return address, the address of a path that starts with the drive's letter
RenewDriveWindows = $E309D0

;; Reads the folder again in each window that shows a path or a drive.
;; In: a7 = the stack, with the return address, the address of the path, or of an empty text for all windows; 1 for
;;   windows with just this path, or 0 for its whole drive; and 1 to have GEMDOS look at the disk again, two words
RenewWindows = $E30A4E

;; Does <RenewWindows> without looking at the disk again.
;; In: a7 = the stack, with the return address, the address of the path, and 1 for windows with just this path, or 0 for
;;   its whole drive, a word
RenewPathWindows = $E30AD6

;; Reads the folder of a window again.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, and 1 to have GEMDOS look at the
;;   disk again, a word
;; Out: d0 = 0 when the disk can't be read; otherwise 1, or what <FillWindow> gives for the top level when a folder that
;;   has gone gives way to it. Without looking at the disk again, a folder that has gone is left, and d0 = 1
ReadFolderAgain = $E30AEE

;; Does the menu's Bottom to Top.
RaiseLowestWindow = $E30BB6

;; Makes room for paths with more levels of folders, for all windows at once: doubles <FolderLevels> until it is enough.
;; In: a7 = the stack, with the return address, the levels, a word
;; Out: d0 = 1, or 0 when there is not enough memory
SetFolderLevels = $E30C0C

;; Gives the memory of the windows' paths back.
FreePaths = $E30D46

;; Takes the selection from everything in windows.
DeselectAllWindows = $E30D6E

;; Takes the selection from what a window shows.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, and 1 to write the information line
;;   again, a word
DeselectWindow = $E30D9C

;; Shows the part of a window that the slider at the right was moved to.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, and the slider's place, from 0 to
;;   1000, a word
MoveSliderY = $E30E5E

;; Shows the part of a window that the slider at the bottom was moved to.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, and the slider's place, from 0 to
;;   1000, a word
MoveSliderX = $E30F56

;; Moves a window's content up or down, as far as there is some.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, how many lines, and 1 for later
;;   lines or 0 for earlier ones, two words
ScrollLines = $E31068

;; Moves a window's content to the left or right, as far as there is some.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, how many columns, and 2 for those at
;;   the right or 3 for those at the left, two words
ScrollColumns = $E31110

;; Copies what stays in a window to its new place, draws the rest, and sets the slider.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, the direction as for <ScrollLines>
;;   and <ScrollColumns>, and how many lines or columns, two words
ScrollWindow = $E3117C

;; Works out how many lines and columns of a window can be seen, sets both sliders, and puts the items into the objects.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`
SetSliders = $E31526

;; Sorts or lays out the items of all windows again, and draws them.
;; In: a7 = the stack, with the return address, the new order, one of `SortOrder`, and 1 when icons and text have been
;;   switched or the windows' size matters now, two words
RenewAllWindows = $E3176C

;; Gives the objects of a window their places and sizes, for icons or for lines of text.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`
LayOutWindow = $E317DC

;; Makes a window the first one of the Desktop's list.
;; In: a7 = the stack, with the return address, the address of the `DesktopWindow`, or 0
PutWindowOnTop = $E31A2E

;; Gets the memory for a window's objects, with their icons and texts: as many as can be on the screen, whichever way
;; they are shown.
;; In: a7 = the stack, with the return address, a word that isn't used, and the address of the `DesktopWindow`
;; Out: d0 = 1, or 0 when there is not enough memory
MakeWindowTree = $E31A72

;; Sets up <WindowList>, with the memory of their paths and objects.
;; Out: d0 = the address of the last `DesktopWindow`
PrepareWindows = $E31C60

;; Finds a `DesktopWindow` that isn't used, and takes it.
;; Out: d0 = its address, or 0
TakeFreeWindow = $E31D50

;; Finds the `DesktopWindow` for one of the AES's windows.
;; In: a7 = the stack, with the return address, the AES's number of the window, a word
;; Out: d0 = its address, or 0
FindWindow = $E31D80

;; Opens a window on the screen, and puts it on top.
;; In: a7 = the stack, with the return address, the AES's number of the window, a word
ShowNewWindow = $E31DAE

;; Takes a free `DesktopWindow`, and creates the AES's window for it.
;; Out: d0 = the AES's number of the window, or -1 when there is none left
MakeWindow = $E31E88

;; Does <GetTopWindow>.
;; Out: d0 = the address of the `DesktopWindow`, or 0
GetTopWindowAgain = $E31EE0

;; Closes and deletes one of the AES's windows, and frees its `DesktopWindow`.
;; In: a7 = the stack, with the return address, the AES's number of the window, and 1 when it is open, two words
DiscardWindow = $E31EEC

;; Discards all windows and gives their memory back.
DiscardAllWindows = $E31F6C

;; Draws a rectangle of the desktop, or of the inside of a window, where nothing covers it.
;; In: a7 = the stack, with the return address, the AES's number of the window, or 0 for the desktop, a word; the
;;   address of the `Rectangle`; and an object to draw in its place, or 0, a word
DrawPieces = $E31FD2

;; Shrinks a rectangle for a window to at most the desktop's size, has it start no further than right behind the
;; desktop's right and bottom edges, and puts its left at the nearest multiple of 16 pixels.
;; In: a7 = the stack, with the return address, the address of the `Rectangle`
FitOnScreen = $E3210A

;; Keeps the drives that have icons on the desktop. TOS 2.05 and 2.06 have no call of it.
;; In: a7 = the stack, with the return address and two words, for <IconDrives> and <NoDrives>
;; Out: d0 = 1
KeepDriveBits = $E321E8

;; Sends a message to a program: `appl_write`.
;; In: a7 = the stack, with the return address, the program's number and the message's bytes, which are words, and its
;;   address
SendMessageAndYield = $E321FC

;; Waits for events: `evnt_multi`.
;; Out: d0 = the events, `GemEvent`
WaitForEventsAndYield = $E32220

;; Waits for the mouse's button: `evnt_button`.
WaitForButtonAndYield = $E3227C

;; Sets the time for a double click: `evnt_dclick`.
SetClickSpeedAndYield = $E322A2

;; Runs a dialog: `form_do`.
RunDialogAndYield = $E322B2

;; Prepares the screen for a dialog or ends it: `form_dial`.
PrepareDialogAndYield = $E322CE

;; Shows an alert: `form_alert`.
ShowAlertAndYield = $E322E8

;; Shows an alert for a GEMDOS error: `form_error`.
ShowGemdosErrorAndYield = $E322FC

;; Puts a dialog into the middle of the screen: `form_center`.
CenterDialogAndYield = $E3230C

;; Tells the VDI's handle and the measures of the text and the boxes: `graf_handle`. Nothing in the ROM calls it.
;; Out: d0 = the handle; the words at the four arguments' addresses = the width and the height of a character and of a
;;   box
GetTextMeasures = $E3232A

;; Draws a box that follows the mouse: `graf_rubberbox`.
DragRubberBoxAndYield = $E32356

;; Tells where the mouse is and which buttons and keys are down: `graf_mkstate`.
ReadMouseStateAndYield = $E3235E

;; Draws a box that grows: `graf_growbox`.
GrowBoxAndYield = $E32378

;; Draws a box that shrinks: `graf_shrinkbox`.
ShrinkBoxAndYield = $E3238E

;; Shows a menu's title as selected or as normal: `menu_tnormal`, with 1 for normal.
SetMenuTitleAndYield = $E32396

;; Shows a menu bar or takes it away: `menu_bar`.
ShowMenuBarAndYield = $E323C0

;; Sets or takes back the check mark before a menu's line: `menu_icheck`.
CheckMenuItemAndYield = $E323D4

;; Makes a menu's line one that can be chosen, or not: `menu_ienable`. When bit 15 of the object's number is set, the
;; line is drawn at once.
EnableMenuItemAndYield = $E323E0

;; Tells an object's place on the screen: `objc_offset`.
FindObjectPlaceAndYield = $E32408

;; Moves an object among those with the same parent: `objc_order`.
ReorderObjectAndYield = $E32412

;; Finds the object at a place: `objc_find`.
FindObjectAndYield = $E3241C

;; Adds an object to another one: `objc_add`.
AddObjectAndYield = $E32426

;; Draws the objects of a tree: `objc_draw`.
;; In: a7 = the stack, with the return address, the tree's address, the first object's number, how many levels to draw
;;   below it, and the rectangle to draw in, four words
DrawObjectsAndYield = $E32430

;; Changes an object's state and draws it: `objc_change`.
ChangeObjectAndYield = $E32446

;; Gives back the memory of the Desktop's resource: `rsrc_free`. Nothing in the ROM calls it.
FreeResourceAndYield = $E3246A

;; Tells the address of a part of the Desktop's resource: `rsrc_gaddr`.
FindResourceAndYield = $E3247C

;; Sets the program that runs next: `shel_write`.
SetProgramToRunAndYield = $E32498

;; Reads the text of DESKTOP.INF that the AES keeps: `shel_get`.
GetDesktopTextAndYield = $E324A2

;; Gives the text of DESKTOP.INF to the AES: `shel_put`.
PutDesktopTextAndYield = $E324AC

;; Takes a window from the screen: `wind_close`.
CloseWindowAndYield = $E324B6

;; Gives a window's number back: `wind_delete`.
DeleteWindowAndYield = $E324C0

;; Tells which window is at a place: `wind_find`.
FindWindowAtAndYield = $E324CA

;; Keeps the screen or the mouse for the Desktop, or gives them free: `wind_update`.
LockScreenAndYield = $E324D4

;; Gets a new window: `wind_create`.
CreateWindowAndYield = $E324DE

;; Shows a window: `wind_open`.
OpenWindowAndYield = $E324F4

;; Reads something about a window: `wind_get`.
GetWindowFieldAndYield = $E324FC

;; Changes something about a window: `wind_set`.
SetWindowFieldAndYield = $E32516

;; Works out a window's size from that of its inside, or the other way: `wind_calc`.
FindWindowSizeAndYield = $E3252A

;; Calls the XBIOS for the Desktop, without a return address of its own in the way of the arguments. Nothing calls it.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = the XBIOS's answer
AskDesktopXbios = $E32542

;; Calls the BIOS for the Desktop, as <AskDesktopXbios> does.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = the BIOS's answer
AskDesktopBios = $E32552

;; Calls GEMDOS for the Desktop, as <AskDesktopXbios> does.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer
AskDesktopGemdos = $E32562

;; The AES's block, which `os_magic` leads to: where its memory ends and where it starts.
GemBlock = $E32572

;; The picture that the start shows: Atari's sign, <LOGO_LINES> lines of <LOGO_WORDS> words.
AtariLogo = $E3257E

;; The remainders by which <Checksum> takes a whole byte at once: a word for each byte.
ChecksumTable = $E32986

;; The characters of the keys, by the keys' numbers, for the American keyboard or the British one, which has
;; one key more, number $60. 0 stands for none.
PlainKeys = $E32B86

;; The characters with a shift key.
ShiftedKeys = $E32C06

;; The characters with Caps Lock.
CapsLockKeys = $E32C86

;; The sound of the bell, as `Dosound` takes it.
BellSound = $E32D06

;; The click of a key.
KeySound = $E32D24

;; The half-tones that a hard copy uses unless the call has its own: nine pairs of bytes, from black to white.
PrinterMasks = $E32D42

;; Has a color printer use the first of its ribbons. Like all of the printer's texts, it ends with $FF, and a 0 that
;; nothing needs.
FirstRibbon = $E32D54

;; The second ribbon.
SecondRibbon = $E32D59

;; The third ribbon.
ThirdRibbon = $E32D5E

;; Starts an Epson's graphics. The number of dots follows.
EpsonGraphics = $E32D63

;; Starts an Atari printer's graphics.
AtariGraphics = $E32D67

;; Sets the paper's step to its smallest, for the step after each pass.
SmallStep = $E32D6B

;; The same, for a draft: the step in place of the second pass, and one more on an Epson.
SmallStep2 = $E32D70

;; Sets the paper's step to what is left of a band after the small steps.
BandStep = $E32D75

;; The smallest step again, for a band that isn't full.
SmallStep3 = $E32D79

;; Sets the paper's step to that of a line of text.
NormalStep = $E32D7E

;; Has a color printer use its black ribbon again.
BlackRibbon = $E32D82

;; The disks' parameters that `Protobt` puts into a boot sector, by its kinds of disks.
BootSectorPrototypes = $E32D88

;; The smallest of the VDI's three fonts, with characters of 6 by 6 dots: its header (`FontHeader`).
Font6x6 = $E32DFA

;; The column in <Picture6x6> of each character's left side, and of the end: words.
Places6x6 = $E32E54

;; The picture of the font of 6 by 6 dots: a line of all the characters' first lines, one of their second lines, and so
;; on.
Picture6x6 = $E33056

;; The header of the font for 200 lines, with characters of 8 by 8 dots.
Font8x8 = $E334D6

;; The column of each character's left side in <Picture8x8> and in <Picture8x16>, and of the end: words.
Places8 = $E33530

;; The picture of the font of 8 by 8 dots, in the same way.
Picture8x8 = $E33732

;; The picture of the font of 8 by 16 dots.
Picture8x16 = $E33F32

;; The header of the font for 400 lines, with characters of 8 by 16 dots.
Font8x16 = $E34F32

;; The most points in a call, a word: 512, or 128 in TOS 1.00. It is copied to <DeviceMostPoints>.
MostPoints = $E34F8C

;; The patterns of the six line styles, the first of them solid, and a seventh that nothing uses. Words, the first dot
;; in bit 15.
LineStyles = $E34F8E

;; What a workstation has as its own fill pattern until the program sets one: 16 words.
OwnPatternAtFirst = $E34F9C

;; The number of lines less 1 of each of the <LaterPatterns>, a word.
LaterPatternsMask = $E34FBC

;; The fill patterns behind the first eight, of 8 words each: <Workstation::FILL_INDEX> from 8 on.
LaterPatterns = $E34FBE

;; The number of lines less 1 of each of the <FirstPatterns>, a word.
FirstPatternsMask = $E350BE

;; The eight shades that come first among the fill patterns, of 4 words each.
FirstPatterns = $E350C0

;; The number of lines less 1 of each of the <FirstHatches>, a word.
FirstHatchesMask = $E35100

;; The first six hatches, of 8 words each.
FirstHatches = $E35102

;; The number of lines less 1 of each of the <LaterHatches>, a word.
LaterHatchesMask = $E35162

;; The other six hatches, of 16 words each.
LaterHatches = $E35164

;; The pattern of a hollow shape, a word of 0.
HollowPattern = $E35224

;; The pattern of a solid one, a word of ones.
SolidPattern = $E35226

;; For 1 to 4 planes, the bits of a color's number. Words.
PlaneMasks = $E35228

;; What <DeviceTable> starts out with: 45 words, for the low resolution.
DeviceTableAtFirst = $E35230

;; What <DeviceSizes> starts out with: 12 words.
DeviceSizesAtFirst = $E3528A

;; What <DeviceDetails> starts out with: 45 words.
DeviceDetailsAtFirst = $E352A2

;; A point: a line from a place to itself. First the number of lines, and for each line the number of its points and
;; their distances from the marker's place, across and down.
PointMarker = $E352FC

;; A plus sign.
PlusMarker = $E35308

;; A star.
StarMarker = $E3531E

;; A square.
SquareMarker = $E3533E

;; A diagonal cross.
CrossMarker = $E35356

;; A diamond.
DiamondMarker = $E3536C

;; For each color of a program, its number on the screen, whose bits are the planes'. Words.
ColorNumbers = $E35384

;; The way back: for each number on the screen, the program's color. Words.
ProgramColors = $E353A4

;; The routines of the VDI's functions from 1 on: longs.
LowVdiCalls = $E353C4

;; The routines of the functions from 100 on: longs.
HighVdiCalls = $E35460

;; The sine of each degree from 0 to 90 and one more, 32,767 standing for 1: words.
SineTable = $E354E0

;; The parts of <GetSine> for the quarters of the circle: longs.
AngleParts = $E35598

;; The parts of <SetInputMode> for the devices 0 to 4: longs.
InputModeParts = $E355AC

;; The parts of <GetInputMode> for them.
InputModeAnswers = $E355C0

;; For each kind of marker, the address of its lines: longs. A list starts with the number of lines, and each line with
;; the number of its points.
MarkerLists = $E355D4

;; The parts of <DrawShape> for the shapes 1 to 10: longs.
ShapeParts = $E355EC

;; The parts of <ChoosePattern> for each `FillKind`: longs.
PatternParts = $E35614

;; The parts of <DrawTextCall> for the places of the line in the characters, 0 to 5: longs.
LineParts = $E35628

;; The address <GemdosStackEnd>, a long.
GemdosStack = $E35640

;; The keys that <EditLine> has a routine for: eight longs, the last 0.
LineKeys = $E35644

;; The addresses of the routines, the last for all other keys.
LineKeyRoutines = $E35664

;; For each number of bits from 0 to 15, a word with so many low bits set.
BitMasks = $E35684

;; The long -1, for <FindEntry>.
FromTheStart = $E356A4

;; The start of a directory's entry for itself, up to the time: the name, and 0 for the rest.
DotEntry = $E356A8

;; The start of its entry for the directory that it is in, in the same way.
DotDotEntry = $E356BE

;; The pattern `*.*`.
AllNames = $E356D4

;; What <HaltOutOfMemory> says.
OutOfMemoryText = $E356D8

;; The two lists of <Memory> for <MoveBlockRecord>: the free blocks' and the used ones'.
BlockLists = $E3573C

;; The days of each month from January's word on, with one before it. February has 28.
MonthDays = $E35744

;; GEMDOS's calls (`GemdosCall`), by their numbers.
GemdosCalls = $E3575E

;; What the six standard handles stand for in the first base page, and again once a program has closed one. A program
;; that another starts has its caller's.
StandardHandles = $E3596E

;; The parts of <RunGemdosCall> for the calls 1 to 19 when a standard handle stands for a file: longs.
HandleCalls = $E35974

;; `CON:`.
ConsoleName = $E359C0

;; `con:`.
LowerConsoleName = $E359C5

;; `AUX:`.
SerialName = $E359CA

;; `aux:`.
LowerSerialName = $E359CF

;; `PRN:`.
PrinterName = $E359D4

;; `prn:`.
LowerPrinterName = $E359D9

;; Where <StartEvent> goes for each `EventKind`.
EventRoutines = $E359DE

;; The parts of <RunGemCall> for the AES's functions from 10 on.
GemRoutines = $E359FA

;; The pattern of the accessories' files, `\*.ACC`.
AccessoryPattern = $E35BCA

;; The path of a drive's root, for the first search for accessories: on drive C, or on the current drive if there is no
;; drive C.
DriveCFolder = $E35BD2

;; The path of a drive's root, for the search that loads the accessories: on drive C if it has some, else on the drive
;; from before.
AccessoryFolder = $E35BD4

;; The `ScrollStep` for the objects of a window's bars, from <WindowObject::UP_ARROW> on: words.
BarSteps = $E35BD6

;; Where <HandleWindowClick> goes for the objects of a window's borders, from <WindowObject::CLOSE_BOX> on.
BorderRoutines = $E35BE8

;; The name of the screen manager's process, `SCRENMGR`, and an ending.
ScreenManagerName = $E35C2C

;; The time for a double click in milliseconds, for the speeds 0 to 4: words.
ClickTimes = $E35C3A

;; The first three words of an object that belongs to no other.
NoLinks = $E35C44

;; The numbers of the texts that <ShowErrorAlert> shows for the errors of devices.
ErrorTexts = $E35C4A

;; For each, whether the text takes the drive's letter, and the default button: two bytes.
ErrorButtons = $E35C58

;; The keys that <HandleDialogKey> has a routine for.
DialogKeys = $E35C66

;; The parts of <HandleDialogKey> for them.
DialogKeyRoutines = $E35C82

;; The parts of <ShowGemdosError> for the errors from 2 to 18.
DosErrorRoutines = $E35C9E

;; The pattern `*.*`.
AllNamesPattern = $E35CE2

;; The pattern `\*.*`.
RootPattern = $E35CE6

;; The parts of <RunFileSelector> for the objects from <FileSelector::PATH> on.
SelectorRoutines = $E35CEC

;; An empty text.
NoPath = $E35D84

;; An empty text.
NoPattern = $E35D85

;; An empty text.
NoFileName = $E35D86

;; A space.
EmptyLine = $E35D87

;; A space, for a line without a name.
EmptyName = $E35D89

;; A space.
EmptyLine2 = $E35D8B

;; Where `ChangeMouse` goes for the numbers from <HIDE_POINTER> on.
MouseRoutines = $E35D8E

;; An empty text, the command line of the program that starts with the system.
NoDesktopTail = $E35DA2

;; The path of a drive's root, for <ReadStartSettings>.
SettingsRoot = $E35DA3

;; The name NEWDESK.INF, which TOS 2.05 and 2.06 look for before DESKTOP.INF.
NewDesktopName = $E35DA5

;; The path of drive C's root, for <ReadStartSettings>.
SettingsRootC = $E35DB1

;; The name NEWDESK.INF again, for drive C.
NewDesktopNameC = $E35DB3

;; The letters that <IsAllowed> knows.
FieldLetters = $E35DC0

;; The parts of <IsAllowed> for them.
FieldRoutines = $E35DF0

;; The keys that <EditField> has a routine for.
FieldKeys = $E35E20

;; The parts of <EditField> for them.
FieldKeyRoutines = $E35E38

;; The parts of <TakeObjectDetails> for the kinds of objects from <ObjectKind::BOX> on.
ObjectBorderRoutines = $E35E50

;; The text without memory for the resources.
NoResourceMemory = $E35E84

;; The parts of <GetResourceAddress> for the kinds of resources.
ResourceRoutines = $E35EA2

;; The name of the variable with the folders to search.
PathVariable = $E35EE6

;; An empty text.
NoProgram = $E35EEC

;; An empty text.
NoCommandLine = $E35EED

;; The name of the process while no program runs.
NoProcessName = $E35EEE

;; The kinds of the objects in <BorderObjects>: words.
BorderKinds = $E35EF0

;; Their details: longs.
BorderDetails = $E35F16

;; Two rows of twelve words that nothing uses, and whose meaning isn't known.
UnusedNumbers = $E35F62

;; The start of <TitleText> and <InfoText>.
BorderText = $E35F92

;; The parts of <FindWindowPlace>.
PlaceRoutines = $E35FAE

;; The parts of <GetWindowField> for the fields from <WindowField::WORK_AREA> on.
GetFieldRoutines = $E35FC2

;; The parts of <SetWindowField> for the fields from <WindowField::NAME> on.
SetFieldRoutines = $E35FFA

;; `*.ACC`.
AccessoryPattern2 = $E36042

;; An empty text.
NoProgram2 = $E36048

;; An empty text.
NoCommandLine2 = $E36049

;; An empty text.
NoProgram3 = $E3604A

;; An empty text.
NoProgram4 = $E3604B

;; The parts of <DrawObject> for the boxes of the objects' kinds, from <ObjectKind::BOX> on.
ShapeRoutines = $E3604C

;; The parts of <DrawObject> for what is in the kinds' boxes, from <ObjectKind::TEXT> on.
ContentRoutines = $E36078

;; For a device's errors from -1 down to -18, the places of their alerts in <ErrorTexts>: bytes.
ErrorAlerts = $E360A4

;; Where <CanDropHere> goes for each `ProgramKind`, from <ProgramKind::USES_GEM> on.
DropRoutines = $E360B6

;; Where <GiveToIcon> goes for each `DesktopKind`, from <DesktopKind::DRIVE> on.
IconTargetRoutines = $E360DE

;; The keys for <InstalledProgram::KEY>: none, the function keys, and those with Shift: words.
FunctionKeys = $E360FE

;; Where <HandleFolder> goes for the answers of <SettleName>, from <RETRIES_NAME> to 6.
FolderAnswers = $E36128

;; Where <MakeTargetFolder> goes for the answers of <SettleName>, from <RETRIES_NAME> to 6.
TargetAnswers = $E36168

;; What <ShowFolderName> shows for a file: the text of an empty field.
EmptyNameField = $E361A8

;; The buttons of <DesktopTree::FORMAT> to make normal: seven words.
FormatButtons = $E361AA

;; The order of the sectors on a track with 18 of them, twice: words.
HighDensityOrder = $E361B8

;; The order of the sectors on a track with 9 of them, twice: words.
SectorOrder = $E36200

;; The objects that <RunDiskDialog> handles, longs, and behind them the addresses of the parts for them.
FormatKeys = $E36224

;; `A`.
DriveLetterA = $E3625C

;; `B`.
DriveLetterB = $E3625E

;; Where <SortItems> goes for each `SortOrder`.
OrderRoutines = $E36260

;; What the printer gets behind a window's path: two new lines.
PrintedLineEnd = $E36274

;; What the printer gets at the end: a new page.
PrintedPageEnd = $E36278

;; The keys of the menu items without settings: `O` to open, `S` for information, `L` to search, `F` for a new folder,
;; `B` to close a folder, `C` to close a window, `W` for the next window, `E` to select all, `X` for the file mask, `R`
;; to remove an icon, `M` for the configuration, `V` to save the desktop, `P` to print the screen, and none for the
;; others: 30 bytes.
FirstMenuKeys = $E3627A

;; The letters of the settings' lines about icons, longs, and behind them where <ReadIconSetting> goes for each.
IconLetters = $E36298

;; Where <ReadProgramSetting> goes for the letters from D to Y.
ProgramLetterRoutines = $E362D0

;; Where <ReadSettingLines> goes for the letters from C to Z.
SettingsRoutines = $E36328

;; Where <WriteSettings> goes for each `ProgramKind`.
ProgramKindRoutines = $E36388

;; Where <WriteSettings> goes for each `DesktopKind`, from <DesktopKind::DRIVE> on.
IconKindRoutines = $E363C0

;; The pattern of the programs for GEM with a command line, `*.GTP`.
ParameterPattern = $E363E0

;; The pattern `*.GTP` again.
ParameterPattern2 = $E363E6

;; Where <InstallApplication> goes for each `ProgramKind`, from <ProgramKind::USES_GEM> on.
ProgramButtonRoutines = $E363EC

;; The start of the pattern for a program's documents, `*.`.
DocumentPattern = $E36414

;; The keys with Alternate for the drives from A on, and a 0: words.
DriveKeys = $E36418

;; The keys with Control for the drives from A on, and a 0: words.
WindowDriveKeys = $E3644E

;; The arrow keys that move a window's content, with and without Shift, and a 0: words.
ScrollKeys = $E36484

;; The `ScrollStep` for each of them: words.
ScrollKeySteps = $E36496

;; The menu items that need a window, and a 0: words.
WindowMenuItems = $E364A6

;; The menu items that need a selection, and a 0: words. With a selection in a window, the first one is passed over, and
;; stays as it was.
SelectionMenuItems = $E364B4

;; The menu items of the menu `View` with a check mark, words: two groups, each with a 0 behind it.
ViewMenuItems = $E364BC

;; The menu items that can have a key: 30 words.
MenuKeyItems = $E364CE

;; The keys with Alternate for the resolutions from the ST's low one on, and a 0: words.
ResolutionKeys = $E3650A

;; Where <HandleKey> goes for the items in <MenuKeyItems>.
MenuKeyRoutines = $E36518

;; Where <StepWindow> goes for each `ScrollStep`.
StepRoutines = $E36590

;; Where <ChooseOption> goes, from <MenuItem::INSTALL_ICON> on.
OptionsMenuRoutines = $E365B0

;; Where <ChooseView> goes, from <MenuItem::ICONS> on.
ViewMenuRoutines = $E365E8

;; Where <ChooseFileItem> goes, from <MenuItem::OPEN> on.
FileMenuRoutines = $E36614

;; Where <HandleMessage> goes, from <GemMessageKind::CLOSE> on.
MessageRoutines = $E3664C

;; Where <ConfigureDesktop> goes for the objects from <ConfigurationDialog::LEFT> on.
ConfigurationRoutines = $E36668

;; What the end of a menu item with a key looks like.
MenuKeyFrame = $E366AC

;; The end of one without a key.
NoMenuKey = $E366B0

;; The path for the choice of a settings file, `C:\*.INF`.
SettingsPattern = $E366B4

;; `A`, the drive that the dialog for formatting has when none is selected.
FirstDrive = $E366BD

;; `%W`, a word for <FormatText>.
NumberFormat = $E366C0

;; The end of a time from noon on: `pm`.
AfternoonText = $E366C3

;; The end of a time before noon: `am`.
MorningText = $E366C6

;; Where <OpenItem> goes for each `DesktopKind`, from <DesktopKind::DRIVE> on.
OpenRoutines = $E366CA

;; The path for the search for an icon's file, `C:\*.*`.
LocatePattern = $E366EA

;; Where <SetPreferences> goes for the resolutions from the ST's low one on.
ResolutionRoutines = $E366F2

;; The name of the folder above another one, `..`.
ParentFolder = $E3670A

;; Where <StartFile> goes for each `ProgramKind`, from <ProgramKind::USES_GEM> on.
StartRoutines = $E3670E

;; The keys that <AskForMore> knows, longs, and behind them the addresses of the parts for them.
ViewerKeys = $E36736

;; The start of a line.
LineStart = $E3678E

;; What clears the line.
ClearLine = $E36790

;; `-More-`, after a page of text.
MoreText = $E36796

;; `-End of file-`.
EndOfFileText = $E3679E

;; `Cartridge`. Nothing uses it.
CartridgeText = $E367AC

;; The title of <DesktopTree::COPY> while files are copied.
CopiesText = $E367B6

;; The title while files are deleted.
DeletesText = $E367C4

;; The title of <DesktopTree::FILE> for a file.
FileInfoText = $E367D4

;; The title for a folder.
FolderInfoText = $E367E6

;; The title of <DesktopTree::COPY> while files are moved.
MovesText = $E367FA

;; A file that is shown can't be read.
ReadErrorText = $E36808

;; `Can't open `. Nothing uses it.
CannotOpenText = $E3681A

;; `Not enough memory`. Nothing uses it.
NotEnoughMemoryText = $E36826

;; The menu item for the 68030's caches.
CacheText = $E36838

;; The menu item for the blitter.
BlitterText = $E36856

;; The title of <DesktopTree::CONFLICT> for a name that exists.
ConflictText = $E36874

;; The title when Alternate was held.
NewNameText = $E36884

;; The title of <DesktopTree::COPY> while files are copied with Alternate held.
CopiesAndRenamesText = $E3689C

;; The title while files are moved with Alternate held.
MovesAndRenamesText = $E368B4

;; The information line of a window with one item.
OneItemText = $E368CC

;; The information line with some selected items.
SelectedItemsText = $E368E8

;; The information line with one selected item.
SelectedItemText = $E3690E

;; The information line of a window with another number of items.
ItemsText = $E36932

;; The text of a new icon for a drive.
DriveText = $E3694E

;; The title for the choice of a settings file.
SettingsTitle = $E36956

;; The title for the search for an icon's file.
LocateTitle = $E3696A

;; The pattern `*.*`.
AllFilesPattern = $E36976

;; The end of a folder's path, and the path of a drive's root: `\` alone.
FolderEnd = $E3697A

;; All files of the current folder: `.\*.*`.
CurrentFiles = $E3697C

;; The folder above the current one: `.\..`.
CurrentParent = $E36982

;; All files of a drive's root: `A:\*.*`.
DrivePattern = $E36988

;; All files of a folder, behind its path: `\*.*`.
FolderFiles = $E36990

;; The document pattern of a program without documents: `*.`.
KindPattern = $E36996

;; An empty text.
NoLabel = $E3699A

;; The name DESKTOP.INF.
DesktopFileName = $E3699C

;; The path of the settings file. <SettingsFile> + 3 is its name alone.
SettingsFile = $E369A8

;; The path of the file with other icons.
IconFile = $E369B8

;; The end of a line.
LineEnd3 = $E369C8

;; Where <RunNewDesktop> goes for each `SortOrder`.
MenuKindRoutines = $E369CC

;; The letters of the settings' lines with paths, longs, and behind them where <RenamePaths> goes for each.
PathLetters = $E369E0

;; The place and the size that every window has at first, a `Rectangle`.
FirstWindowArea = $E36A18

;; The object that all items of a window are in.
WindowRoot = $E36A20

;; The ROM's `RomResources`.
RomResourceData = $E36A38

.scope AesParts

Start = $E36A42

.endscope


;; The AES's own resource: the file selector, the alerts' box, and its texts.
AesResourceData = $E36A42

.scope AesParts continued

Characters = $E36A66

SelectorTitle = $E36A66

SelectorTitleTemplate = $E36A85

SelectorTitleLetters = $E36A86

SelectorDirectoryLabel = $E36A87

SelectorPath = $E36A92

SelectorPathTemplate = $E36AB8

SelectorPathLetters = $E36ADE

SelectorSelectionLabel = $E36AE0

SelectorName = $E36AEB

SelectorNameTemplate = $E36AF7

SelectorNameLetters = $E36B04

SelectorDriveLabel = $E36B06

SelectorPattern = $E36B0E

SelectorPatternTemplate = $E36B1C

SelectorPatternLetters = $E36B1D

SelectorLine1 = $E36B1E

SelectorLine1Template = $E36B2B

SelectorLine1Letters = $E36B3B

SelectorLine2 = $E36B3E

SelectorLine2Template = $E36B4B

SelectorLine2Letters = $E36B5B

SelectorLine3 = $E36B5E

SelectorLine3Template = $E36B6B

SelectorLine3Letters = $E36B7B

SelectorLine4 = $E36B7E

SelectorLine4Template = $E36B8B

SelectorLine4Letters = $E36B9B

SelectorLine5 = $E36B9E

SelectorLine5Template = $E36BAB

SelectorLine5Letters = $E36BBB

SelectorLine6 = $E36BBE

SelectorLine6Template = $E36BCB

SelectorLine6Letters = $E36BDB

SelectorLine7 = $E36BDE

SelectorLine7Template = $E36BEB

SelectorLine7Letters = $E36BFB

SelectorLine8 = $E36BFE

SelectorLine8Template = $E36C0B

SelectorLine8Letters = $E36C1B

SelectorLine9 = $E36C1E

SelectorLine9Template = $E36C2B

SelectorLine9Letters = $E36C3B

SelectorOk = $E36C3E

SelectorCancel = $E36C41

AlertText = $E36C48

AlertText2 = $E36C4F

AlertText3 = $E36C6F

AlertText4 = $E36C8F

AlertText5 = $E36CAF

AlertText6 = $E36CCF

AlertButton = $E36CEF

AlertButton2 = $E36CFA

AlertButton3 = $E36D05

TitleLineText = $E36D10

TitleLineTextTemplate = $E36D15

TitleLineTextLetters = $E36D16

PathVariable = $E36D17

Digits = $E36D1D

Capitals = $E36D22

CapitalsAndDigits = $E36D39

PathCharacters = $E36D54

FolderCharacters = $E36D6B

PatternCharacters = $E36D7F

NameCharacters = $E36D94

Letters = $E36DA6

LettersAndDigits = $E36DB4

Nothing = $E36DC6

Nothing2 = $E36DC7

Nothing3 = $E36DC8

SelectorHeading = $E36DC9

WriteProtected = $E36DD7

NotResponding = $E36E21

DamagedDisk = $E36E80

UnreadableDisk = $E36EC1

DeafDevice = $E36F10

GemError = $E36F4D

NotFound = $E36F65

NoRoom = $E36FBC

NameExists = $E3703E

NoSuchDrive = $E370AC

NoProgramMemory = $E370E1

TosError = $E37145

IllegalCall = $E37161

InsertDisk = $E37189

NoFolderMemory = $E371BB

NotePicture = $E37204

PictureData = $E37204

QuestionPicture = $E37284

StopPicture = $E37304

Arrow = $E37384

TextCursor = $E373CE

Bee = $E37418

PointingHand = $E37462

FlatHand = $E374AC

ThinCross = $E374F6

ThickCross = $E37540

OutlinedCross = $E3758A

TextPlaces = $E375D4

Pictures = $E37648

PicturePlaces = $E376E2

EditedTexts = $E3770E

Icons = $E3770E

SelectorTitleField = $E3770E

SelectorPathField = $E3772A

SelectorNameField = $E37746

SelectorPatternField = $E37762

SelectorLine1Field = $E3777E

SelectorLine2Field = $E3779A

SelectorLine3Field = $E377B6

SelectorLine4Field = $E377D2

SelectorLine5Field = $E377EE

SelectorLine6Field = $E3780A

SelectorLine7Field = $E37826

SelectorLine8Field = $E37842

SelectorLine9Field = $E3785E

TitleLineTextField = $E3787A

;; The file selector.
FileSelectorTree = $E37896

Objects = $E37896

;; An alert: the box, the picture, five lines of text and three buttons. <ParseAlert> fills in the texts, and
;; <LayOutAlert> gives the objects their places.
AlertTree = $E37C9E

;; The line at the top with a program's name: what is behind the windows, the line's box, and the name, which
;; <DrawTitleObject> puts in place of the text here.
TitleLineTree = $E37D8E

Trees = $E37DD6

End = $E37DE2

.endscope

.scope DesktopParts

Start = $E37DE6

.endscope


;; The Desktop's resource: its menu, its dialogs, its icons and its texts.
DesktopResourceData = $E37DE6

.scope DesktopParts continued

Characters = $E37E0A

MenuDesk = $E37E0A

MenuFile = $E37E11

MenuView = $E37E18

MenuOptions = $E37E1F

MenuDesktopInfo = $E37E29

MenuLine = $E37E3E

MenuAccessory1 = $E37E53

MenuAccessory2 = $E37E55

MenuAccessory3 = $E37E57

MenuAccessory4 = $E37E59

MenuAccessory5 = $E37E5B

MenuAccessory6 = $E37E5D

MenuOpen = $E37E5F

MenuShowInfo = $E37E7A

MenuSearch = $E37E95

MenuLine2 = $E37EB0

MenuDelete = $E37ECB

MenuLine3 = $E37EE6

MenuNewFolder = $E37F01

MenuClose = $E37F1C

MenuCloseWindow = $E37F37

MenuBottomToTop = $E37F52

MenuSelectAll = $E37F6D

MenuFileMask = $E37F88

MenuLine4 = $E37FA3

MenuFormat = $E37FBE

MenuIcons = $E37FD9

MenuText = $E37FF3

MenuLine5 = $E3800D

MenuByName = $E38027

MenuByDate = $E38041

MenuBySize = $E3805B

MenuByKind = $E38075

MenuUnsorted = $E3808F

MenuLine6 = $E380A9

MenuSizeToFit = $E380C3

MenuColors = $E380DD

MenuLine7 = $E380F7

MenuInstallIcon = $E38111

MenuInstallProgram = $E3812F

MenuInstallDevices = $E3814D

MenuRemoveIcon = $E3816B

MenuLine8 = $E38189

MenuPreferences = $E381A7

MenuReadSettings = $E381C5

MenuConfiguration = $E381E3

MenuLine9 = $E38201

MenuSaveDesktop = $E3821F

MenuPrintScreen = $E3823D

MenuLine10 = $E3825B

MenuBlitter = $E38279

MenuCache = $E3827A

FileTitle = $E38298

FileTitleTemplate = $E3829A

FileTitleLetters = $E3829B

FilePath = $E3829C

FilePathTemplate = $E382B5

FilePathLetters = $E382CE

FileName = $E382D0

FileNameTemplate = $E382DC

FileNameLetters = $E382EF

FileBytes = $E382F1

FileBytesTemplate = $E382FC

FileBytesLetters = $E38313

FileDate = $E38315

FileDateTemplate = $E3831C

FileDateLetters = $E3832B

FileTime = $E3832D

FileTimeTemplate = $E38334

FileTimeLetters = $E38343

FileFolders = $E38345

FileFoldersTemplate = $E3834B

FileFoldersLetters = $E38364

FileFiles = $E38366

FileFilesTemplate = $E3836C

FileFilesLetters = $E38383

FileReadOnly = $E38385

FileReadWrite = $E3838F

FileAttribute = $E3839A

FileOk = $E383A5

FileSkip = $E383A8

FileCancel = $E383AD

DiskInformationLabel = $E383B4

DiskDrive = $E383C5

DiskDriveTemplate = $E383C7

DiskDriveLetters = $E383D3

DiskLabel = $E383D5

DiskLabelTemplate = $E383E1

DiskLabelLetters = $E383FA

DiskFolders = $E383FC

DiskFoldersTemplate = $E38402

DiskFoldersLetters = $E38420

DiskFiles = $E38422

DiskFilesTemplate = $E38428

DiskFilesLetters = $E38445

DiskUsed = $E38447

DiskUsedTemplate = $E38452

DiskUsedLetters = $E38469

DiskFree = $E3846B

DiskFreeTemplate = $E38476

DiskFreeLetters = $E38492

DiskOk = $E38494

DiskCancel = $E38497

AboutGemGraphicEnvironmentManagerLabel = $E3849E

AboutTosLabel = $E384BF

AboutLine = $E384C3

AboutCopyright19858687Label = $E384E1

AboutAtariCorporationLabel = $E38504

AboutDigitalResearchIncLabel = $E38516

AboutAllRightsReservedLabel = $E3852D

AboutOk = $E38541

OpenName = $E38544

OpenNameTemplate = $E38550

OpenNameLetters = $E38563

OpenParametersLabel = $E38565

OpenParameters = $E38571

OpenParametersTemplate = $E38598

OpenParametersLetters = $E385BF

OpenOk = $E385C1

OpenCancel = $E385C4

OpenApplicationLabel = $E385CB

DesktopIconInstallDesktopIconLabel = $E385DC

DesktopIconLetter = $E385F1

DesktopIconLetterTemplate = $E385F3

DesktopIconLetterLetters = $E38607

DesktopIconName = $E38609

DesktopIconNameTemplate = $E38616

DesktopIconNameLetters = $E3862F

DesktopIconIconTypeLabel = $E38631

DesktopIconDrive = $E3863C

DesktopIconTrash = $E38642

DesktopIconPrinter = $E3864C

IconShapeName = $E38654

DesktopIconIconShapeLabel = $E38655

DesktopIconInstall = $E38661

DesktopIconSkip = $E38664

DesktopIconCancel = $E38669

ProgramInstallApplicationLabel = $E38670

ProgramName = $E38684

ProgramNameTemplate = $E38690

ProgramNameLetters = $E386AF

ProgramParameters = $E386B1

ProgramParametersTemplate = $E386BD

ProgramParametersLetters = $E386D4

ProgramDocuments = $E386D6

ProgramDocumentsTemplate = $E386DA

ProgramDocumentsLetters = $E386ED

ProgramKey = $E386EF

ProgramKeyTemplate = $E386F2

ProgramKeyLetters = $E38702

ProgramBootStatusLabel = $E38704

ProgramAuto = $E38711

ProgramNormal = $E38716

ProgramApplicationTypeLabel = $E3871D

ProgramTos = $E3872F

ProgramTosParameters = $E38733

ProgramGem = $E38748

ProgramGemParameters = $E3874C

ProgramOwnFolder = $E38761

ProgramWindowFolder = $E3876D

ProgramDefaultDirLabel = $E38778

ProgramFullPath = $E38785

ProgramFileName = $E3878F

ProgramParameterLabel = $E38799

ProgramInstall = $E387A4

ProgramRemove = $E387AC

ProgramSkip = $E387B3

ProgramCancel = $E387B8

NewFolderName = $E387BF

NewFolderNameTemplate = $E387CB

NewFolderNameLetters = $E387DE

NewFolderOk = $E387E0

NewFolderLabel = $E387E3

NewFolderCancel = $E387EE

PreferenceSetPreferencesLabel = $E387F5

PreferenceConfirmationRequiredForLabel = $E38805

PreferenceFileDeletesLabel = $E38820

PreferenceAskToDelete = $E3882E

PreferenceDeleteUnasked = $E38832

PreferenceFileCopiesLabel = $E38835

PreferenceAskToCopy = $E38842

PreferenceCopyUnasked = $E38846

PreferenceFileOverwritesLabel = $E38849

PreferenceAskToOverwrite = $E3885A

PreferenceOverwriteUnasked = $E3885E

PreferenceSetScreenResolutionLabel = $E38861

PreferenceLow = $E38878

PreferenceStMedium = $E3887F

PreferenceStHigh = $E38889

PreferenceTtMedium = $E38891

PreferenceTtHigh = $E3889B

PreferenceTtLow = $E388A3

PreferenceOk = $E388AA

PreferenceCancel = $E388AD

FormatFromToLabel = $E388B4

FormatCopy = $E388C4

FormatDriveLabel = $E388C9

FormatLabel = $E388D8

FormatLabelTemplate = $E388E4

FormatLabelLetters = $E388F8

FormatDouble = $E388FA

FormatSingle = $E38907

FormatHighDensity = $E38914

FormatFormat = $E38921

FormatDriveALabel = $E38928

FormatDriveBLabel = $E38931

FormatOk = $E3893A

FormatCancel = $E3893F

IconDriveName = $E38946

IconFolderName = $E38953

IconTrashName = $E38960

IconProgramName = $E3896D

IconFileName = $E3897A

IconPrinterName = $E38987

IconLzprinterName = $E38994

IconCdRomName = $E389A1

IconCartridgeName = $E389AE

IconFloppyDiskName = $E389BB

IconNewProgramName = $E389C8

IconHardDiskName = $E389D5

PrintName = $E389E2

PrintNameTemplate = $E389EE

PrintNameLetters = $E38A01

PrintFileLabel = $E38A03

ColorsText = $E38A0E

ColorsTextTemplate = $E38A22

ColorsTextLetters = $E38A23

ColorsSetLabel = $E38A24

ColorsDesktop = $E38A29

ColorsWindows = $E38A31

ColorsStyleLabel = $E38A38

ColorsColorLabel = $E38A3F

ColorsOk = $E38A46

ColorsCancel = $E38A49

FileMaskSetFileMaskLabel = $E38A50

FileMaskPattern = $E38A5E

FileMaskPatternTemplate = $E38A6A

FileMaskPatternLetters = $E38A7D

FileMaskOk = $E38A7F

FileMaskCancel = $E38A82

CommandOpenApplicationLabel = $E38A89

CommandCommand = $E38A9B

CommandCommandTemplate = $E38AC1

CommandCommandLetters = $E38AE7

CommandTos = $E38AE9

CommandGem = $E38AED

CommandTypeLabel = $E38AF1

CommandOk = $E38AF7

CommandCancel = $E38AFE

TextLineLine = $E38B05

TextLineLineTemplate = $E38B36

TextLineLineLetters = $E38B37

ConflictTitle = $E38B38

ConflictTitleTemplate = $E38B3A

ConflictTitleLetters = $E38B3B

ConflictName = $E38B3C

ConflictNameTemplate = $E38B48

ConflictNameLetters = $E38B63

ConflictNewName = $E38B65

ConflictNewNameTemplate = $E38B71

ConflictNewNameLetters = $E38B8C

ConflictOk = $E38B8E

ConflictSkip = $E38B93

ConflictQuit = $E38B98

CopyTitle = $E38B9F

CopyTitleTemplate = $E38BA1

CopyTitleLetters = $E38BA2

CopyFolders = $E38BA3

CopyFoldersTemplate = $E38BA9

CopyFoldersLetters = $E38BC4

CopyFiles = $E38BC6

CopyFilesTemplate = $E38BCC

CopyFilesLetters = $E38BE5

CopySource = $E38BE7

CopySourceTemplate = $E38BE9

CopySourceLetters = $E38BF9

CopyTarget = $E38BFB

CopyTargetTemplate = $E38BFD

CopyTargetLetters = $E38C12

CopyFile = $E38C14

CopyFileTemplate = $E38C20

CopyFileLetters = $E38C38

CopyFolder = $E38C3A

CopyFolderTemplate = $E38C46

CopyFolderLetters = $E38C60

CopyPreserveTimeDateLabel = $E38C62

CopyKeepDates = $E38C76

CopyRenewDates = $E38C7A

CopyOk = $E38C7D

CopyCancel = $E38C80

WindowIconInstallWindowIconsLabel = $E38C87

WindowIconName = $E38C9C

WindowIconNameTemplate = $E38CA8

WindowIconNameLetters = $E38CBB

WindowIconIconShapeLabel = $E38CBD

IconShapeName2 = $E38CC9

WindowIconFolder = $E38CCA

WindowIconFile = $E38CD1

WindowIconSkip = $E38CD6

WindowIconRemove = $E38CDB

WindowIconInstall = $E38CE2

WindowIconFileTypeLabel = $E38CEA

WindowIconCancel = $E38CF5

HelpMenuLabel = $E38CFC

HelpText = $E38D06

HelpTextTemplate = $E38D2B

HelpTextLetters = $E38D2C

HelpANewWindowLabel = $E38D2D

HelpText2 = $E38D3B

HelpTextTemplate2 = $E38D5F

HelpTextLetters2 = $E38D60

HelpDriveLabel = $E38D61

HelpText3 = $E38D69

HelpTextTemplate3 = $E38D8D

HelpTextLetters3 = $E38D8E

HelpWindowLabel = $E38D8F

HelpText4 = $E38D96

HelpTextTemplate4 = $E38DB9

HelpTextLetters4 = $E38DBA

HelpText5 = $E38DBB

HelpTextTemplate5 = $E38DD9

HelpTextLetters5 = $E38DDA

HelpText6 = $E38DDB

HelpTextTemplate6 = $E38DF6

HelpTextLetters6 = $E38DF7

HelpText7 = $E38DF8

HelpTextTemplate7 = $E38E1D

HelpTextLetters7 = $E38E1E

HelpText8 = $E38E1F

HelpTextTemplate8 = $E38E44

HelpTextLetters8 = $E38E45

HelpText9 = $E38E46

HelpTextTemplate9 = $E38E6B

HelpTextLetters9 = $E38E6C

HelpOk = $E38E6D

HelpCancel = $E38E72

MoreHelpHelpMenuLabel = $E38E79

MoreHelpText = $E38E83

MoreHelpTextTemplate = $E38EA7

MoreHelpTextLetters = $E38EA8

MoreHelpText2 = $E38EA9

MoreHelpTextTemplate2 = $E38ECB

MoreHelpTextLetters2 = $E38ECC

MoreHelpRenameFilesLabel = $E38ECD

MoreHelpText3 = $E38EDA

MoreHelpTextTemplate3 = $E38EFD

MoreHelpTextLetters3 = $E38EFE

MoreHelpFilesLabel = $E38EFF

MoreHelpText4 = $E38F05

MoreHelpTextTemplate4 = $E38F2A

MoreHelpTextLetters4 = $E38F2B

MoreHelpText5 = $E38F2C

MoreHelpTextTemplate5 = $E38F4C

MoreHelpTextLetters5 = $E38F4D

MoreHelpText6 = $E38F4E

MoreHelpTextTemplate6 = $E38F68

MoreHelpTextLetters6 = $E38F69

MoreHelpText7 = $E38F6A

MoreHelpTextTemplate7 = $E38F8D

MoreHelpTextLetters7 = $E38F8E

MoreHelpOk = $E38F8F

SearchFileLabel = $E38F92

SearchName = $E38F9E

SearchNameTemplate = $E38FAA

SearchNameLetters = $E38FBD

SearchOk = $E38FBF

SearchCancel = $E38FC2

ConfigurationDesktopLabel = $E38FC9

ConfigurationSetDefaultDirectoryAsLabel = $E38FDF

ConfigurationOwnFolder = $E38FF9

ConfigurationWindowFolder = $E39005

ConfigurationSetInputParameterLabel = $E39010

ConfigurationFullPath = $E39025

ConfigurationFileName = $E3902F

ConfigurationFunctionKeyAssignmentsLabel = $E3903E

ConfigurationPath = $E39058

ConfigurationPathTemplate = $E3906A

ConfigurationPathLetters = $E3907C

ConfigurationKey = $E3907E

ConfigurationKeyTemplate = $E39081

ConfigurationKeyLetters = $E39085

ConfigurationDefineSingleKeystrokeLabel = $E39087

ConfigurationMenuItemLabel = $E390A0

ConfigurationItem = $E390AB

ConfigurationItemTemplate = $E390CA

ConfigurationItemLetters = $E390CB

ConfigurationLetter = $E390CC

ConfigurationLetterTemplate = $E390CE

ConfigurationLetterLetters = $E390D5

ConfigurationClear = $E390D7

ConfigurationMemory = $E390E3

ConfigurationMemoryTemplate = $E390EE

ConfigurationMemoryLetters = $E39113

ConfigurationOk = $E39115

ConfigurationCancel = $E39118

ShowOrPrint = $E3911F

NoMoreWindows = $E39163

BadFolderName = $E391C5

DiskFull = $E3924B

TooDeep = $E39295

Illegal = $E392F2

TrashAlert = $E39314

NoMemory = $E39354

FormatFailed = $E3937E

FormattedAlert = $E393EF

OtherDisk = $E39431

SaveDesktop = $E3949F

PrintScreen = $E394C4

AbortAlert = $E394F1

NoMoreIcons = $E39516

NoMorePrograms = $E39555

NoDrive = $E3959B

PrinterSilent = $E395C4

OpenFailed = $E39605

FolderFailed = $E39634

CopyFailed = $E3966A

ReadFailed = $E396A5

CreateFailed = $E396EA

DeleteFailed = $E3971B

FolderDeleteFailed = $E3974C

IsPrinter = $E39782

RenameFailed = $E397A8

PathTooLong = $E397CD

DeleteAll = $E397EE

NotAProgram = $E3982E

DirectoryFailed = $E39855

AutoFailed = $E39884

NoWindowMemory = $E398AB

BadKind = $E398DB

WhichIcon = $E398FB

IntoItself = $E39930

NothingToInstall = $E39962

NoMoreFiles = $E39982

NoLetter = $E3999E

BadSettings = $E399B9

NoCartridge = $E399DE

NoSuchIcon = $E399F7

RemoveOrDelete = $E39A19

CollectingFailed = $E39A63

NotFound = $E39A85

SearchOn = $E39A9E

HelpTooWide = $E39AC5

NoCartridgeSearch = $E39AFE

KeyInUse = $E39B25

NoCartridgeInfo = $E39B72

BadKey = $E39BA6

LocateAlert = $E39BCD

EmblemPicture = $E39C2C

PictureData = $E39C2C

IconShapeMask = $E39CAC

IconShapePicture = $E39D2C

IconDriveMask = $E39DAC

IconDrivePicture = $E39E2C

IconFolderMask = $E39EAC

IconFolderPicture = $E39F2C

IconTrashMask = $E39FAC

IconTrashPicture = $E3A02C

IconProgramMask = $E3A0AC

IconProgramPicture = $E3A12C

IconFileMask = $E3A1AC

IconFilePicture = $E3A22C

IconPrinterMask = $E3A2AC

IconPrinterPicture = $E3A32C

IconLzprinterMask = $E3A3AC

IconLzprinterPicture = $E3A42C

IconCdRomMask = $E3A4AC

IconCdRomPicture = $E3A52C

IconCartridgeMask = $E3A5AC

IconCartridgePicture = $E3A62C

IconFloppyDiskMask = $E3A6AC

IconFloppyDiskPicture = $E3A72C

IconNewProgramMask = $E3A7AC

IconNewProgramPicture = $E3A82C

IconHardDiskMask = $E3A8AC

IconHardDiskPicture = $E3A92C

IconShapeMask2 = $E3A9AC

IconShapePicture2 = $E3AA2C

TextPlaces = $E3AAAC

Emblem = $E3AB7C

Pictures = $E3AB7C

IconShape = $E3AB8A

Icons = $E3AB8A

IconDrive = $E3ABAC

IconFolder = $E3ABCE

IconTrash = $E3ABF0

IconProgram = $E3AC12

IconFile = $E3AC34

IconPrinter = $E3AC56

IconLzprinter = $E3AC78

IconCdRom = $E3AC9A

IconCartridge = $E3ACBC

IconFloppyDisk = $E3ACDE

IconNewProgram = $E3AD00

IconHardDisk = $E3AD22

IconShape2 = $E3AD44

EditedTexts = $E3AD66

FileTitleField = $E3AD66

FilePathField = $E3AD82

FileNameField = $E3AD9E

FileBytesField = $E3ADBA

FileDateField = $E3ADD6

FileTimeField = $E3ADF2

FileFoldersField = $E3AE0E

FileFilesField = $E3AE2A

DiskDriveField = $E3AE46

DiskLabelField = $E3AE62

DiskFoldersField = $E3AE7E

DiskFilesField = $E3AE9A

DiskUsedField = $E3AEB6

DiskFreeField = $E3AED2

OpenNameField = $E3AEEE

OpenParametersField = $E3AF0A

DesktopIconLetterField = $E3AF26

DesktopIconNameField = $E3AF42

ProgramNameField = $E3AF5E

ProgramParametersField = $E3AF7A

ProgramDocumentsField = $E3AF96

ProgramKeyField = $E3AFB2

NewFolderNameField = $E3AFCE

FormatLabelField = $E3AFEA

PrintNameField = $E3B006

ColorsTextField = $E3B022

FileMaskPatternField = $E3B03E

CommandCommandField = $E3B05A

TextLineLineField = $E3B076

ConflictTitleField = $E3B092

ConflictNameField = $E3B0AE

ConflictNewNameField = $E3B0CA

CopyTitleField = $E3B0E6

CopyFoldersField = $E3B102

CopyFilesField = $E3B11E

CopySourceField = $E3B13A

CopyTargetField = $E3B156

CopyFileField = $E3B172

CopyFolderField = $E3B18E

WindowIconNameField = $E3B1AA

HelpTextField = $E3B1C6

HelpTextField2 = $E3B1E2

HelpTextField3 = $E3B1FE

HelpTextField4 = $E3B21A

HelpTextField5 = $E3B236

HelpTextField6 = $E3B252

HelpTextField7 = $E3B26E

HelpTextField8 = $E3B28A

HelpTextField9 = $E3B2A6

MoreHelpTextField = $E3B2C2

MoreHelpTextField2 = $E3B2DE

MoreHelpTextField3 = $E3B2FA

MoreHelpTextField4 = $E3B316

MoreHelpTextField5 = $E3B332

MoreHelpTextField6 = $E3B34E

MoreHelpTextField7 = $E3B36A

SearchNameField = $E3B386

ConfigurationPathField = $E3B3A2

ConfigurationKeyField = $E3B3BE

ConfigurationItemField = $E3B3DA

ConfigurationLetterField = $E3B3F6

ConfigurationMemoryField = $E3B412

;; <DesktopTree::MENU>.
MenuTree = $E3B42E

Objects = $E3B42E

;; <DesktopTree::FILE>.
FileTree = $E3B9CE

;; <DesktopTree::DISK>.
DiskTree = $E3BB66

;; <DesktopTree::ABOUT>.
AboutTree = $E3BC56

;; <DesktopTree::OPEN>.
OpenTree = $E3BD46

;; <DesktopTree::ICON>.
IconTree = $E3BDEE

;; <DesktopTree::PROGRAM>.
ProgramTree = $E3BF86

;; <DesktopTree::NEW_FOLDER>.
NewFolderTree = $E3C20E

;; <DesktopTree::PREFERENCES>.
PreferencesTree = $E3C286

;; <DesktopTree::FORMAT>.
FormatTree = $E3C4AE

;; <DesktopTree::ICONS>.
IconsTree = $E3C706

;; <DesktopTree::PRINT>.
PrintTree = $E3C83E

;; <DesktopTree::DESKTOP>.
DesktopTree = $E3C886

;; <DesktopTree::COLORS>.
ColorsTree = $E3CD1E

;; <DesktopTree::FILE_MASK>.
FileMaskTree = $E3D0AE

;; <DesktopTree::COMMAND>.
CommandTree = $E3D126

;; <DesktopTree::TEXT_LINE>.
TextLineTree = $E3D1FE

;; <DesktopTree::CONFLICT>.
ConflictTree = $E3D22E

;; <DesktopTree::COPY>.
CopyTree = $E3D2D6

;; <DesktopTree::WINDOW_ICON>.
WindowIconTree = $E3D456

;; <DesktopTree::HELP>.
HelpTree = $E3D5EE

;; <DesktopTree::MORE_HELP>.
MoreHelpTree = $E3D76E

;; <DesktopTree::SEARCH>.
SearchTree = $E3D88E

;; <DesktopTree::CONFIGURATION>.
ConfigurationTree = $E3D906

Trees = $E3DBBE

End = $E3DC1E

.endscope


;; The settings that the Desktop starts with when there is no file with them, in the same form. <ReadSettingLines> and
;; <WriteSettings> tell what the lines mean.
SettingsText = $E3DC22

;; The rest of the ROM, which nothing uses.
ResourcesEnd = $E3DECA

;; The checksums of the ROM's two chips up to here: a high byte of the one with the even addresses and one of the other,
;; and then a low byte of each. <Checksum> works them out from every second byte.
ChipChecksums = $E3FFFC

;; The IDE disk's data: a word.
IdeData = $FFF00000

;; What went wrong on the IDE disk: a byte.
IdeError = $FFF00005

;; How many sectors the IDE disk moves: a byte.
IdeCount = $FFF00009

;; The sector's number in its track, from 1 on: a byte.
IdeSector = $FFF0000D

;; The low byte of the cylinder's number.
IdeCylinderLow = $FFF00011

;; The high byte of the cylinder's number.
IdeCylinderHigh = $FFF00015

;; The disk (bit 4) and the head (bits 0 to 3): a byte.
IdeHead = $FFF00019

;; Written, a command for the IDE disk; read, its status (`IdeStatus`), which ends its interrupt: a byte.
IdeCommand = $FFF0001D

;; Written, what the IDE disk is allowed, 0 for its interrupts; read, its status, which leaves the interrupt: a byte.
IdeControl = $FFF00039

;; Which clock the floppy controller has, and which density the drive is told of, <HIGH_DENSITY> or 0: a word.
FloppyDensity = $FFFF860E

;; The control register of the serial controller's port A, whose first byte is the number of the register that the next
;; one is for: a byte.
SerialControlA = $FFFF8C81

;; The data register of the serial controller's port A: a byte.
SerialDataA = $FFFF8C83

;; The control register of the serial controller's port B: a byte.
SerialControlB = $FFFF8C85

;; Which levels of the board's own interrupts reach the processor, a bit for each: a byte.
SystemLevels = $FFFF8E01

;; A byte that keeps what is written to it. The start only looks whether it is there.
ControlUnitNote = $FFFF8E09

;; Which levels of the interrupts of the bus and the serial chips reach the processor, a bit for each: a byte.
BusLevels = $FFFF8E0D

;; The 68901's register <MfpRegister::ENABLE_A>.
MfpEnableA = $FFFFFA07

;; The 68901's register <MfpRegister::ENABLE_B>.
MfpEnableB = $FFFFFA09

;; The 68901's register <MfpRegister::IN_SERVICE_A>.
MfpInServiceA = $FFFFFA0F

;; The 68901's register <MfpRegister::MASK_A>.
MfpMaskA = $FFFFFA13

;; The MFP's timer B: how it counts.
TimerBControl = $FFFFFA1B

;; The MFP's timer B: its count.
TimerBData = $FFFFFA21

;; The status of a coprocessor on the bus and not on the processor's lines: a word.
PeripheralCoprocessor = $FFFFFA40

;; The clock chip, an RP5C15, whose registers are at the odd addresses from here on (`ClockRegister`).
ClockChip = $FFFFFC20

