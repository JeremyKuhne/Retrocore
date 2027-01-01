; rom: $E00000-$E3FFFF sha256=c0c2cf6668f08f0ddfe8558d33a68896363322e4530062c584ea2c64067d5ffb
; data: $E00002-$E0002F
; data: $E002FE-$E0030D
; data: $E00340-$E00341
; data: $E00344-$E00345
; data: $E00348-$E0034B
; data: $E00350-$E00357
; data: $E00360-$E00363
; data: $E00506-$E00509
; data: $E00510-$E00513
; data: $E0061C-$E0063F
; data: $E00742-$E00751
; data: $E007CC-$E007EB
; data: $E009A6-$E00ADD
; data: $E00B06-$E00B85
; data: $E00D3A-$E00D51
; data: $E00D7C-$E00D8F
; data: $E00F2A-$E00F5D
; data: $E0381E-$E0386B
; data: $E038F4-$E03913
; data: $E03BCA-$E03BD5
; data: $E03C80-$E03C9F
; data: $E03D6A-$E03D7D
; data: $E03DCE-$E03E09
; data: $E0419A-$E0419D
; data: $E041E6-$E041E7
; data: $E0436C-$E0436F
; data: $E0A54A-$E0A571
; data: $E0A5E2-$E0A5EF
; data: $E0A6B0-$E0A6F5
; data: $E0A97A-$E0A989
; data: $E0AAF4-$E0AB13
; data: $E0ABD4-$E0ABF3
; data: $E0AE14-$E0AE63
; data: $E0B04E-$E0B055
; data: $E0B23E-$E0B25D
; data: $E0B3B6-$E0B3E7
; data: $E0B5DE-$E0B605
; data: $E0B82C-$E0B843
; data: $E0B874-$E0B8C3
; data: $E0FBE0-$E0FBE1
; data: $E101F0-$E101F3
; data: $E102D0-$E102D7
; data: $E10362-$E10383
; data: $E1049E-$E104A5
; data: $E104D4-$E10545
; data: $E10820-$E10849
; data: $E10E78-$E10E8F
; data: $E10EC4-$E10EE3
; data: $E1119A-$E111E7
; data: $E114E0-$E11513
; data: $E11638-$E11657
; data: $E11FF0-$E11FF3
; data: $E120E2-$E12101
; data: $E12222-$E122B1
; data: $E12342-$E12381
; data: $E123CE-$E123EF
; data: $E12648-$E1264B
; data: $E1265C-$E1265D
; data: $E1266A-$E1266B
; data: $E1268E-$E1268F
; data: $E126A4-$E126A5
; data: $E126D6-$E126D9
; data: $E126EC-$E126ED
; data: $E126F6-$E126FB
; data: $E1270C-$E1270D
; data: $E12716-$E1271B
; data: $E12738-$E1273B
; data: $E1275A-$E1275D
; data: $E12770-$E12771
; data: $E12778-$E1277F
; data: $E1279A-$E1279D
; data: $E127BC-$E127BF
; data: $E127DE-$E127E1
; data: $E12802-$E12803
; data: $E12820-$E12827
; data: $E1285A-$E12869
; data: $E12936-$E12955
; data: $E129CE-$E129D9
; data: $E12AD4-$E12ADB
; data: $E12D20-$E12D2F
; data: $E12E0C-$E12E1B
; data: $E1322A-$E1322D
; data: $E13442-$E134F3
; data: $E14FE2-$E15011
; data: $E1C190-$E1C203
; data: $E1E5B2-$E1E5B3
; data: $E1E752-$E1E757
; data: $E23864-$E23869
; data: $E23896-$E2389B
; data: $E23AA2-$E23AB1
; data: $E23F26-$E23F61
; data: $E29F50-$E29F51
; data: $E2A266-$E3FFFF
;; The names of the Atari ST family's TOS 1.62, $E00000-$E3FFFF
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

;; <SectorBuffer::KIND>: a sector of the file allocation table.
TABLE_SECTOR = 0

;; <FindResource>: the address of a tree.
TREE_RESOURCE = 0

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

;; The VDI's way of drawing that inverts what was there.
INVERT_MODE = 3

;; The normal font, for <DrawLettersAt> and <EditedText::FONT>.
NORMAL_FONT = 3

;; <PrintJob::PRINTER>: an Epson, or one like it.
PRINTER_EPSON = 3

;; <VDI_ESCAPE>: starts the text screen, `v_enter_cur`.
START_TEXT = 3

;; <LoadBootSector>'s answer: the disk's first sector isn't a program.
BOOT_NOT_A_PROGRAM = 4

;; <WriteMode> for <LogicRules::CLEAR>. The other rules follow, so that text can also be drawn by any of them.
LOGIC_MODES = 4

;; The AES's number for something that GEMDOS doesn't allow.
GEM_NO_ACCESS = 5

;; `Pexec`'s mode that only makes a base page.
PEXEC_BASE_PAGE = 5

;; The small font.
SMALL_FONT = 5

;; The VDI's function 5, whose parts <ControlArray::SUBFUNCTION> tells apart.
VDI_ESCAPE = 5

;; The first handle that isn't a standard one.
FIRST_HANDLE = 6

;; Twice the number of the country that this edition of the ROM is for, and in bit 0 whether its television has 50
;; pictures a second. No American edition of TOS 1.62 is known.
VERSION_COUNTRY = 7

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

;; An attribute: the entry is the disk's name.
VOLUME = 8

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

;; The places of <DesktopData::DRAGGED>: how many icons can be dragged at a time.
DRAGGED_COUNT = 60

;; What <RunProgramNow> keeps free on the stack above the part that the program's calls of the AES use.
PROCESS_ROOM = 64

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

;; What <ReadFolder> leaves in <GemdosAnswer> when there was no memory for even one file, or before TOS 1.04 when there
;; are more files than records.
NO_RECORDS_LEFT = 100

;; The trap 2's D0 for the VDI.
VDI_CALL = 115

;; <BlitterControl>: starts the blitter, and is set while it works.
BLITTER_BUSY = 128

;; What a key's number has when the key goes up.
KEY_UP = 128

;; The first bytes of DESKTOP.INF's text, the lines `#a` to `#d`, which the Desktop leaves as they are. The Control
;; Panel keeps its settings there.
OTHERS_BYTES = 128

;; <GemdosCall::KIND>: the call takes a handle, which may stand for a character device.
USES_HANDLE = 128

;; <DmaMode>: the hard disk's port, and not the floppy controller.
DMA_DISK = 136

;; The trap 2's D0 for the AES.
AES_CALL = 200

;; The trap 2's D0 to let the other processes run, and nothing else.
GIVE_WAY_CALL = 201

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

;; <SetMouseShapeAndYield>: the shape at the other argument's address.
OWN_POINTER = 255

;; The byte after a text for <SendText>.
PRINTER_TEXT_END = 255

;; `Crawio`'s argument to read a character.
RAW_INPUT = 255

;; <SetMouseShapeAndYield>: hides the pointer.
HIDE_POINTER = 256

;; The version that <StartDesktopGlobals> puts into the Desktop's `GlobalArray`, though into the word for the number of
;; programs. `appl_init` tells other programs $0140.
GEM_VERSION = 288

;; A screen with more lines than this has the <GRID_GAP> between the columns of its icons.
WIDE_LINES = 300

;; <GlobalArray::VERSION> of this AES.
AES_VERSION = 320

;; The most points that a VDI call works on, but in TOS 1.00, which has 128.
MOST_POINTS = 512

;; `ReturnGem`: A5 was kept.
SAVED_A5 = 2048

;; 360 degrees.
ANGLE_360 = 3600

;; GEMDOS's version, its low byte first: 0.23.
VERSION = 5888

;; The status register: supervisor mode.
SUPERVISOR = 8192

;; The memory for what is under a menu: up to TOS 1.04 at least this much, from TOS 1.06 on just this much.
SMALLEST_SAVE = 13312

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

;; What a routine for critical errors answers to have the disk's work done again.
TRY_AGAIN = 65536

;; The first long of a program that a reset is to run.
RESIDENT_VALID = 303182934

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

.scope DesktopData

;; The records for directories.
FOLDERS = 4

;; What `Fsfirst` has found for a window.
FOUND = 712

;; 0 when the windows show icons, and 1 when they show text: a word.
SHOWS_TEXT = 12292

;; How the files are sorted, `SortOrder`: a word.
SORT_ORDER = 12308

;; The size of this memory: a long.
COPY_BYTES = 12570

;; What `Fsfirst` keeps for each depth of directories.
SEARCHES = 12574

;; A path or a line of text, 128 bytes.
TEXT = 12982

;; The places of the dragged icons, two words for each, on the screen, and while the mouse moves them as distances
;; from the corner of the area around them: 60 of them.
DRAGGED = 13110

;; The message that has come.
MESSAGE = 13350

;; The program to start, 128 bytes.
PROGRAM = 13386

;; The command line for it: the number of its characters, and then these, 128 bytes.
COMMAND = 13518

;; Not 0 to ask before files are copied: a word.
ASKS_TO_COPY = 13728

;; Not 0 to ask before files are deleted: a word.
ASKS_TO_DELETE = 13730

;; Not 0 when the menu's `Blitter` is checked: a word.
USES_BLITTER = 13732

;; Not 0 to write over a file of the same name without asking: a word.
OVERWRITES = 13734

;; A word that is kept in <DesktopData::SAVED_UNUSED_SETTING> with the settings, but which nothing else uses.
UNUSED_SETTING = 13736

;; The outline of an icon that is dragged, 9 points of two words each.
ICON_OUTLINE = 13750

;; The outline of a line of text that is dragged, 5 points.
TEXT_OUTLINE = 13786

;; The text of DESKTOP.INF, 4,192 bytes. When it is written, it starts with 128 bytes for other programs.
SETTINGS = 13826

;; The names and patterns of the <DesktopData::INSTALLED>: 121 characters and 6 for each.
NAMES = 18020

;; The records for icons and programs.
INSTALLED = 22216

;; The icons, by `IconNumber`, with which a click is compared.
PICTURES = 23120

;; The icons, of which each item gets a copy.
FILE_PICTURES = 23324

;; <DesktopData::UNUSED_SETTING>: a word.
SAVED_UNUSED_SETTING = 23566

;; The windows, from the lowest to the top.
SAVED_WINDOWS = 23568

;; What is on the desktop and in the windows, as a tree: the root, the desktop, four windows, and 254 icons or lines
;; of text.
ITEMS = 24204

.endscope

.scope DesktopDialog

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

;; An icon for a drive.
INSTALL_DRIVE = 5

;; How a program is started, and its documents.
INSTALL_PROGRAM = 6

;; What is copied, moved or deleted.
COPY = 7

;; A file of the same name is there already.
CONFLICT = 8

;; The name for a new folder.
NEW_FOLDER = 9

;; The Desktop's choices.
PREFERENCES = 10

;; Formatting and copying floppy disks.
FORMAT = 11

;; The icons, not a dialog.
ICONS = 12

;; The file that is printed.
PRINT = 13

.endscope

.scope DesktopText

;; `-More-`, after a page of text.
MORE = 1

;; A document without a program: to show it, to print it, or neither.
DOCUMENT = 12

;; Whether to format the disk.
ERASES_DISK = 15

;; Whether to copy a disk onto another.
COPIES_DISK = 18

;; How many bytes a disk has after formatting.
DISK_SPACE = 29

.endscope

.scope DesktopWindow

;; The object on the desktop that it was opened from, or 0: a word.
ITEM = 8

;; The first column that is shown: a word.
COLUMN = 12

;; The first row that is shown: a word.
ROW = 14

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
TRACK = 0

;; The drive's step rate, in the floppy controller's code: a word.
STEP_RATE = 2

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

.scope FileWork

;; Count the files, the folders and their bytes.
COUNT = 0

;; Delete them.
DELETE = 1

;; Copy them.
COPY = 2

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
EVENTS = 5274

;; The queue of the calls that wait.
CALLS = 5694

;; The records for the windows' visible parts.
PIECES = 5950

;; The text that is in the text field that is typed in, 81 bytes.
FIELD_TEXT = 6910

;; What `Fsfirst` finds for the AES, a `FileMatch`, or the copy of one of the AES's own texts that <FindSystemText>
;; makes: 256 bytes.
SEARCH = 7234

;; The clipboard's directory, for `scrp_read` and `scrp_write`.
SCRAP_PATH = 7746

;; The path of a file that is looked for, 128 bytes, or up to TOS 1.02 82.
SEARCH_PATH = 7910

;; The AES's own `GlobalArray`.
ARRAYS = 8038

;; The path of the program to run, 128 bytes.
PROGRAM = 8196

;; The text of DESKTOP.INF, 4,192 bytes, or up to TOS 1.02 2,048.
DESKTOP_TEXT = 8324

;; The command line for the program, 128 bytes.
COMMAND = 12516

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

.scope InstalledItem

;; `ItemFlag`: a word.
FLAGS = 4

;; What it is, `ItemKind`: a word.
KIND = 6

;; The address of the icon's name, or of the pattern that a program's name has: a long.
NAME = 10

;; The address of the pattern that the names of the files have, with which the program is opened: a long.
DOCUMENT = 14

.endscope

.scope ItemFlag

;; The program is one for GEM, with the screen in graphics.
USES_GEM = 1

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

;; `Show Info`.
SHOW_INFO = 19

;; `New Folder`.
NEW_FOLDER = 21

;; `Show as Icons`.
ICONS = 27

;; `Show as Text`.
TEXT = 28

;; `Sort by Name`.
BY_NAME = 30

;; `Sort by Type`.
BY_KIND = 33

;; The box with the menu `Options`.
OPTIONS_MENU = 34

;; `Install Disk Drive`.
INSTALL_DRIVE = 35

;; `Set Preferences`.
PREFERENCES = 38

;; `Blitter`.
BLITTER = 42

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

;; The messages for it, 128 bytes.
QUEUE = 56

.endscope

.scope ProgramHeader

;; The size of the memory to clear after them: a long.
CLEARED_BYTES = 10

;; The program's flags: a long. With bit 0 set, only the memory of <ProgramHeader::CLEARED_BYTES> is cleared, and
;; not all that is free.
FLAGS = 22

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

;; The vector of the first of the 68000's seven interrupts, those that no device answers.
FirstInterruptVector = $64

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

;; The vector of the vertical blanking while `StartRainbow` has it: a long.
SavedVerticalBlank = $0800

;; The vector of the keyboard's and the MIDI's interrupt in the same time: a long.
SavedKeyboardVector = $0804

;; The vector of timer B's interrupt in the same time: a long.
SavedTimerB = $0808

;; The palette's color 1 in the same time: a word.
SavedColor = $080C

;; How many lines of the emblem are still to be colored in this picture: a word.
RainbowLines = $080E

;; How many pictures it takes until the colors move: a word.
RainbowDelay = $0810

;; The offset in `RainbowColors` from which a picture's colors go down: its second line has the one before it, and its
;; first line what the picture before has left: a word.
RainbowStart = $0812

;; The offset of the next line's color in `RainbowColors`: a word.
RainbowColor = $0814

;; The environment of the first program: `PATH=` and the start disk's root.
StartEnvironment = $0840

;; The end of the room for the registers that a BIOS call saves, which go down from here.
CallSavesEnd = $093A

;; A copy of the ROM's header, for <_sysbase>, with a jump to <Restart> before it.
HeaderCopy = $0940

;; The cookie jar, where <p_cookies> leads at the start: <COOKIES> pairs of longs, a cookie's name and its value.
CookieJar = $0980

;; <RunAutoFolder>'s return address: a long.
AutoReturn = $09C0

;; The pattern of the programs in the AUTO folder, with its path: a long.
AutoPattern = $09C4

;; Where the name starts in <AutoPattern>'s text: a long.
AutoName = $09C8

;; What `Fsfirst` finds in the AUTO folder.
AutoMatch = $09CC

;; The path of the AUTO folder's program to run: 32 bytes.
AutoPath = $09F8

;; What Alt and Help have `Prtblk` print: the screen.
ScreenJob = $0A18

;; How many more times to try: a word.
RetriesLeft = $0A36

;; Whether each drive's disk was write protected when <WatchDrives> last looked: two bytes, 0 or $FF.
ProtectedNow = $0A38

;; Whether each drive's disk was write protected at any time since the disk was last looked at: two bytes. Taking a disk
;; out covers the sensor for a moment, so a set byte may mean another disk.
ProtectedSince = $0A3A

;; <_frclock>, or up to TOS 1.02 <_hz_200>, at each drive's last use: two longs.
LastUses = $0A3C

;; Not zero while a drive's motor may run: a byte.
MotorOn = $0A44

;; Not zero once <WatchDrives> has deselected the drives: a word.
DrivesOff = $0A46

;; The drive of the call: a word.
FloppyDrive = $0A48

;; The track of the call: a word.
FloppyTrack = $0A4A

;; The next sector of the call: a word.
FloppySector = $0A4C

;; The side of the call: a word.
FloppySide = $0A4E

;; The number of sectors that are left: a word.
FloppyCount = $0A50

;; Where the next sector comes from or goes to: a long.
FloppyBuffer = $0A52

;; The sectors of the track to format: a word.
FormatSectors = $0A56

;; The distance between two sectors' numbers in the track to format, or from TOS 1.02 on a negative number when a table
;; has their order: a word.
FormatInterleave = $0A58

;; What the new sectors are filled with: a word.
FormatFill = $0A5A

;; The address of the table with the sectors' order: a long.
FormatOrder = $0A5C

;; <SelectDrive> clears this byte, which nothing reads.
DmaHighCleared = $0A60

;; The code for an error that nothing better is known of: a word.
UsualError = $0A64

;; The code of the last error: a word.
FloppyError = $0A66

;; The registers that a call of the floppy driver restores: nine longs.
FloppyRegisters = $0A68

;; The state of the two drives.
DriveStates = $0A8C

;; The time as the clock chip's 13 digits: the year first, and the seconds last.
ClockDigits = $0A94

;; A second reading of the digits, to see that none has changed between.
OtherClockDigits = $0AA1

;; The serial port's speed, as `Rsconf` has it: a word.
SerialSpeed = $0AAE

;; The room for the serial port's received bytes: 256 bytes.
ReceivedBytes = $0AB0

;; The room for the serial port's bytes to send: 256 bytes.
BytesToSend = $0BB0

;; The serial port's record.
Serial = $0CB0

;; The queue of keys. Each is a long.
KeyQueue = $0CD2

;; The room for the keys: 256 bytes.
KeyboardKeys = $0CE0

;; The queue of the MIDI port's received bytes.
Midi = $0DE0

;; The room for the MIDI port's received bytes: 128 bytes.
MidiBytes = $0DEE

;; The routine for a byte from the MIDI port: a long.
;; Also: midivec (HITCHHIKER90)
MidiRoutine = $0E6E

;; The routine for a keyboard byte that was lost: a long.
;; Also: vkbderr (HITCHHIKER90)
KeyboardErrorRoutine = $0E72

;; The routine for a MIDI byte that was lost: a long.
;; Also: vmiderr (HITCHHIKER90)
MidiErrorRoutine = $0E76

;; The routine for the keyboard's status reports: a long.
;; Also: statvec (HITCHHIKER90)
StatusRoutine = $0E7A

;; The routine for the keyboard's mouse reports: a long.
;; Also: mousevec (HITCHHIKER90)
MouseRoutine = $0E7E

;; The routine for the keyboard's time report: a long.
;; Also: clockvec (HITCHHIKER90)
TimeRoutine = $0E82

;; The routine for the keyboard's joystick reports: a long.
;; Also: joyvec (HITCHHIKER90)
JoystickRoutine = $0E86

;; The routine for the MIDI port's interrupt: a long.
;; Also: midisys (HITCHHIKER90)
MidiSystem = $0E8A

;; The routine for the keyboard's interrupt: a long.
;; Also: ikbdsys (HITCHHIKER90)
KeyboardSystem = $0E8E

;; The kind of the report that the keyboard is sending, or 0: a byte.
ReportKind = $0E92

;; How many bytes of it are to come: a byte.
ReportLeft = $0E93

;; A status report: seven bytes.
StatusReport = $0E94

;; The mouse's place: five bytes.
AbsoluteMouseReport = $0E9B

;; The mouse's movement: three bytes.
MouseReport = $0EA0

;; The time: six bytes.
TimeReport = $0EA3

;; The joysticks' report: its first byte, and then a byte for each joystick.
JoystickReport = $0EA9

;; The time that the keyboard has sent, as GEMDOS keeps it: a long, the date first.
KeyboardTime = $0EAC

;; The time to set the keyboard's clock to: a long.
TimeToSet = $0EB0

;; The time to send to the keyboard: six bytes, each of two digits.
TimeDigits = $0EB4

;; A mouse report made of keys: three bytes. <TimeDigits> ends here.
KeyMouseReport = $0EBA

;; The shift keys that are down, as `Kbshift` has them: a byte.
ShiftKeys = $0EBD

;; The tables of the keys.
Keys = $0EBE

;; The bytes that set the keyboard's mouse mode: 17 bytes.
MouseCommand = $0ECA

;; The number of the key that is held down, or 0: a byte.
RepeatedKey = $0EDB

;; The time until the held key repeats: a byte.
DelayLeft = $0EDC

;; The time until its next repeat: a byte.
RateLeft = $0EDD

;; The time until a held key repeats, in fiftieths of a second: a byte.
RepeatDelay = $0EDE

;; The time between two repeats, in fiftieths of a second: a byte.
RepeatRate = $0EDF

;; <_hz_200> when <PrinterOutput> last failed, also without asking the printer: a long.
PrinterFailed = $0EE0

;; A bit in each four, which goes around: the system timer calls at every fourth tick. A word.
TickBits = $0EE4

;; The next command of the sound list, or 0: a long.
SoundPlace = $0EE6

;; The time until it, in fiftieths of a second: a byte.
SoundDelay = $0EEA

;; The value that the list's <SOUND_SWEEP> changes: a byte.
SoundValue = $0EEB

;; The printer's settings, as `Setprt` has them: a word.
PrinterSettings = $0EEC

;; Not zero until the keyboard's time has come: a byte.
TimeAwaited = $0EEE

;; The last random number, before it was cut: a long.
RandomSeed = $0EF0

;; 1 to print on the printer's port, and 0 on the serial port: a byte.
ToPrinterPort = $0EF4

;; The byte of dots for the printer: a byte.
PrintByte = $0EF6

;; The blue of the color in hand: a word.
ColorBlue = $0EF8

;; 1 while no dot has been seen in the columns looked at: a byte.
BandIsEmpty = $0EFA

;; 1 with the BIOS's half-tones, whose last is empty: a byte. The columns at the right without dots aren't printed then.
UsesBiosMasks = $0EFC

;; The hues (<ColorHues>) of a column's dots: four words.
DotHues = $0EFE

;; How long after a drive's last use its disk can't have been changed, in frames, or up to TOS 1.02 in <_hz_200>'s
;; ticks: a long.
ChangeDelay = $0F06

;; The columns to print of the band: a word.
BandColumns = $0F0A

;; For each drive, 0, <MAYBE_CHANGED> or <SURELY_CHANGED>: two bytes.
DiskStates = $0F0C

;; The words of memory of a band: a word.
BandWords = $0F0E

;; The low byte of the number of dots that a band has across: a byte.
GraphicsLow = $0F10

;; Its high byte.
GraphicsHigh = $0F12

;; The drive that the only drive stands for: a word.
DriveInUse = $0F14

;; The words of memory of a line: a word.
LineWords = $0F16

;; The first word of the band: a long.
BandPlace = $0F18

;; The word of the dot in hand, in the plane in hand: a long.
PlanePlace = $0F1C

;; The number of the pass over the band, of which the final quality has two: a word.
PrintPass = $0F20

;; The word of the dot in hand, in the first plane: a long.
DotPlace = $0F22

;; The green of the color in hand: a word.
ColorGreen = $0F26

;; The word of the column in hand, in the band's first line: a long.
ColumnPlace = $0F28

;; What a bit of the plane in hand counts: a word.
PlaneValue = $0F2C

;; The number of the dot's color: a word.
DotColor = $0F2E

;; The bit of the dots that are printed in high resolution: a word.
InkBit = $0F30

;; The number of the pass of the color printer, each with a ribbon of its own: a word.
Ribbon = $0F32

;; The number of the column in hand: a word.
PrintColumn = $0F34

;; The length of the text in pixels: a word.
TextLength = $0F34

;; The red of the color in hand: a word.
ColorRed = $0F36

;; What is to be printed.
Job = $0F38

;; The parameters of the two drives' disks.
DriveBpbs = $0F56

;; The lines printed: a word.
LinesDone = $0F96

;; The lines that the text needs, with its effects: a word.
TextLines = $0F96

;; For each of the 16 colors, the three bits of its hue, red the highest: words.
ColorHues = $0F98

;; The planes of the picture: a word.
Planes = $0FB8

;; The first dot's place in its word: a word.
FirstBit = $0FBA

;; The color in hand: a word.
Color = $0FBC

;; 1 to print on a color printer: a byte.
IsColorPrinter = $0FBE

;; For each of the 16 colors, one more than the largest of its red, green and blue, or 8 without a color printer: words.
ColorPeaks = $0FC0

;; 1 to print on an Epson: a byte.
IsEpson = $0FE0

;; The half-tones of a column's dots: eight bytes.
DotMasks = $0FE2

;; What <ResetDrive> has said of each drive as the BIOS looked for them: two words.
DriveErrors = $0FEA

;; The lines of the band: a word.
BandLines = $0FEE

;; The peaks (<ColorPeaks>) of a column's dots: four words.
DotPeaks = $0FF0

;; 1 for a picture in high resolution: a byte.
IsHighResolution = $0FF8

;; 1 for a picture in medium resolution: a byte.
IsMediumResolution = $0FFA

;; 1 when the ribbon in hand prints only the dot's share of black, the half-tone of its peak (<DotPeaks>): a byte.
LeavesDot = $0FFC

;; The lines of a full band: a word.
FullBandLines = $0FFE

;; The column's place in its word: a word.
ColumnBit = $1000

;; What the printer's needle in hand counts in <PrintByte>: a word.
NeedleValue = $1002

;; The bytes that a column has across: a word.
ColumnBytes = $1004

;; 1 at every second byte: a byte.
OddByte = $1006

;; For each of the 16 colors, the number of its half-tone, 0 to 8: how light it is, or with a color printer the least of
;; its red, green and blue, and 8 for white. Words.
ColorLevels = $1008

;; 1 for the draft quality: a byte.
IsDraft = $1028

;; 1 for a daisy wheel printer: a byte.
IsDaisyWheel = $102A

;; 1 for a picture in low resolution: a byte.
IsLowResolution = $102C

;; 1 when the last band was a full one: a byte.
WasFullBand = $102E

;; <CallBios>'s return address: a long.
BiosReturn = $1032

;; <InstallTraps> keeps the status register here: a word.
SavedStatus = $103A

;; The end of the stack for GEMDOS's calls.
GemdosStackEnd = $1850

;; The routine that <etv_timer> had before GEMDOS's: a long.
OldTimerRoutine = $1854

;; The routine that the trap 2 had before: a long.
OldTrap2 = $1858

;; The buffer at <_dskbufp>: for one sector, and for the VDI's drawing.
DiskBuffer = $185C

;; 0 when a contour fill ends where the color <FillLimit> is, and 1 when it covers only what has that color: a word.
FillsOneColor = $185C

;; The columns where a polygon's edges cross the line in hand: words.
RowCrossings = $185C

;; The color that ends a contour fill, or that it covers: a word.
FillLimit = $185E

;; The contour fill's queue: the number of its first word in <FillQueue>, always 0. A word.
FillFirst = $1860

;; The number of the first word after the queue's last piece: a word.
FillEnd = $1862

;; The number of the next piece to look at: a word.
FillNext = $1864

;; The number of the piece in hand while the queue is searched: a word.
FillSlot = $1866

;; The number of the first free place in the queue, or -1: a word.
FillFree = $1868

;; The line of the piece in hand, with <COMES_FROM_ABOVE> as its bit 15: a word.
FillLine = $186A

;; The first column of the piece in hand: a word.
FillLeft = $186C

;; The last column of the piece in hand: a word.
FillRight = $186E

;; The first column of the piece found on the next line: a word.
NextLeft = $1870

;; The last column of the piece found on the next line: a word.
NextRight = $1872

;; The first column of the piece looked for: a word.
SeekLeft = $1874

;; The last column of the piece looked for: a word.
SeekRight = $1876

;; What leads from <FillLine> to the next line, 1 or -1: a word.
FillStep = $1878

;; Not 0 when the contour fill is to end: a word.
FillStops = $187A

;; Not 0 when the piece found on the next line is still to fill: a word.
NextIsNew = $187C

;; The line of the pieces at the left, as <FillLine>: a word.
LeftLine = $187E

;; <FillStep> for the pieces at the left: a word.
LeftStep = $1880

;; <NextIsNew> for the pieces at the left: a word.
LeftIsNew = $1882

;; <NextWasQueued> for the pieces at the left: a word.
LeftWasQueued = $1884

;; Where the text's place is across it, `TextAlign`: a word.
TextAlignX = $1884

;; 1 when the piece found was in the queue already, and has been filled and taken out: a word.
NextWasQueued = $1886

;; Which of the text's lines its place is on, 0 to 5: a word.
TextAlignY = $1886

;; The contour fill's queue: three words for each piece, <FillLine>, <FillLeft> and <FillRight>, or -1 as the first for
;; a free place.
FillQueue = $1888

;; The first column of the queue's first piece: a word.
FillQueueLeft = $188A

;; The last column of the queue's first piece: a word.
FillQueueRight = $188C

;; What each blank of justified text is wider by, across the screen: a word.
SpaceX = $188C

;; The same down the screen: a word.
SpaceY = $188E

;; The number of blanks that get a pixel more: a word.
SpaceRest = $1890

;; That pixel's step across the screen: a word.
SpaceRestX = $1892

;; That pixel's step down the screen: a word.
SpaceRestY = $1894

;; What each character of justified text is wider by, across the screen: a word.
LetterX = $1896

;; The same down the screen: a word.
LetterY = $1898

;; The number of characters that get a pixel more: a word.
LetterRest = $189A

;; That pixel's step across the screen: a word.
LetterRestX = $189C

;; That pixel's step down the screen: a word.
LetterRestY = $189E

;; What <VdiTrap> returns in D0: 0, or 1 after a call that has set it because its answer of points has sizes in it. Not
;; all such calls do. It lies in <FillQueue> and behind <RowCrossings>: after a contour fill with five pieces or more in
;; the queue, <VdiTrap> returns what is left of them, as a rule $FFFF, and after a polygon with more than 34 crossings
;; on a line, a column. A word.
AnswersSizes = $18A0

;; The VDI's own room for text with effects: two buffers, the second <SecondTextRoom> bytes on.
TextRoom = $1948

;; A copy of the call's points: two words each, up to <MOST_POINTS> points, or 128 in TOS 1.00. The call works on the
;; copy.
CallPoints = $1B5C

;; The angle in hand, in tenths of a degree: a word.
ArcAngle = $278E

;; The angle at which the arc starts: a word.
ArcStart = $2790

;; The font in use: a long.
;; Also: CUR_FONT (SALAD87)
CurrentFont = $2792

;; The angle from the arc's start to its end: a word.
ArcSpan = $2796

;; The angle at which the arc ends: a word.
ArcEnd = $279E

;; How many of a polygon's edges cross the line in hand: a word.
Crossings = $27A0

;; The polygon's last line: a word.
PolygonBottom = $27A2

;; The polygon's first line: a word.
PolygonTop = $27A4

;; The number of straight pieces to draw the arc with: a word.
ArcSteps = $27A6

;; <Workstation::LINE_START>, kept by <KeepFillSettings>: a word.
KeptLineStart = $27AA

;; <Workstation::LINE_END>, kept by <KeepFillSettings>: a word.
KeptLineEnd = $27AC

;; <Workstation::FILL_COLOR>, kept by <KeepFillSettings>: a word.
KeptFillColor = $27AE

;; <Workstation::OUTLINES_FILLS>, kept by <KeepFillSettings>: a word.
KeptOutlines = $27B0

;; A copy of <ArcStart>: a word.
ArcFirst = $27B8

;; The column of the arc's center: a word.
CenterX = $27BA

;; The arc's radius across the screen: a word.
RadiusX = $27BC

;; The line of the arc's center: a word.
CenterY = $27C0

;; The arc's radius down the screen: a word.
RadiusY = $27C2

;; The column of the pointer's hot spot in its form: a word.
;; Also: M_POS_HX (SALAD87)
PointerHotX = $27C4

;; The line of the pointer's hot spot in its form: a word.
;; Also: M_POS_HY (SALAD87)
PointerHotY = $27C6

;; How the pointer is drawn: 1 for a form with a mask, or -1 to invert what is under it. A word.
;; Also: M_PLANES (SALAD87)
PointerMode = $27C8

;; The color of the pointer's mask: a word.
;; Also: M_CDB_BG (SALAD87)
PointerBackColor = $27CA

;; The color of the pointer's form: a word.
;; Also: M_CDB_FG (SALAD87)
PointerFrontColor = $27CC

;; The pointer's mask and form: for each of its 16 lines a word of the mask, and then a word of the form.
;; Also: MASK_FORM (SALAD87)
PointerForm = $27CE

;; What `vq_extnd` answers about the screen: 45 words.
;; Also: INQ_TAB (SALAD87)
DeviceDetails = $280E

;; The number of colors for the background: a word.
DeviceBackgrounds = $2810

;; The effects of text that there are, `TextEffect`: a word.
DeviceEffects = $2812

;; The number of planes: a word.
DevicePlanes = $2816

;; 1 when the colors go through a palette, or 0: a word.
DeviceHasPalette = $2818

;; The most points of a call: a word.
DeviceMostPoints = $282A

;; Whether drawing keeps to a rectangle: a word.
DeviceClips = $2834

;; What `v_opnwk` answers about the screen: 45 words. The first is the number of its last column.
;; Also: DEV_TAB (SALAD87)
DeviceTable = $2868

;; The number of the screen's last line, <DeviceTable>'s second word.
LastLine = $286A

;; The width of a pixel in thousandths of a millimeter: a word.
PixelWidth = $286E

;; The height of a pixel in thousandths of a millimeter: a word.
PixelHeight = $2870

;; The number of sizes of text: a word.
DeviceTextSizes = $2872

;; The number of typefaces, of this workstation once a call has started: a word.
DeviceFaces = $287C

;; The number of colors: a word.
DeviceColors = $2882

;; 1 for a screen in color, or 0: a word.
DeviceHasColor = $28AE

;; The number of colors to choose from, or 0 for more than 32767: a word.
DeviceShades = $28B6

;; The column of the pointer's hot spot on the screen: a word.
;; Also: GCURX (SALAD87)
PointerX = $28C2

;; The line of the pointer's hot spot on the screen: a word.
;; Also: GCURY (SALAD87)
PointerY = $28C4

;; How often the pointer has been hidden without being shown again: a word.
;; Also: M_HID_CT (SALAD87)
PointerHides = $28C6

;; The mouse's buttons that are down: bit 0 for the left one, and bit 1 for the right one. A word.
;; Also: MOUSE_BT (SALAD87)
PointerButtons = $28C8

;; The red, green and blue that a program asked for, for each of the 16 colors: 48 words.
;; Also: REQ_COL (SALAD87)
RequestedColors = $28CA

;; The sizes of text, lines and markers: 15 words, of which `v_opnwk` answers the first 12.
;; Also: SIZ_TAB (SALAD87)
DeviceSizes = $292A

;; The height of the lowest character: a word.
LowestCharacter = $292C

;; The width of the widest character: a word.
WidestCharacter = $292E

;; The height of the highest character: a word.
HighestCharacter = $2930

;; The width of the thinnest line: a word.
ThinnestLine = $2932

;; The width of the thickest line: a word.
ThickestLine = $2936

;; The width of the smallest marker: a word.
NarrowestMarker = $293A

;; The height of the smallest marker: a word.
LowestMarker = $293C

;; The height of the largest marker: a word.
HighestMarker = $2940

;; The key or button of the call for input: a word.
InputCharacter = $2948

;; How the choice device answers, `InputMode`: a word.
ChoiceMode = $294A

;; The workstation of the call: a long.
;; Also: CUR_WORK (SALAD87)
CurrentWorkstation = $294C

;; The font that a new workstation starts with: a long.
;; Also: DEF_FONT (SALAD87)
DefaultFont = $2950

;; The first fonts of the lists to look through: longs, up to one of 0.
;; Also: FONT_RING (SALAD87)
FontLists = $2954

;; <FontLists>'s second: the fonts whose headers were copied to memory.
MiddleFonts = $2958

;; <FontLists>'s third: the fonts that the workstation has loaded.
LoadedFonts = $295C

;; <FontLists>'s fourth, 0.
FontListsEnd = $2960

;; The number of typefaces in the lists, without loaded ones: a word.
;; Also: FONT_COUNT (SALAD87)
FontCount = $2964

;; The width of the lines that <RoundHalves> is for, or -1: a word.
RoundWidth = $2966

;; How the locator answers, `InputMode`: a word.
LocatorMode = $2968

;; The words in <RoundHalves>: a word.
RoundLines = $296A

;; For each line from the middle of a wide line's round end, half its width: words.
RoundHalves = $296C

;; How the keyboard answers, `InputMode`: a word.
StringMode = $29BC

;; How the valuator answers, `InputMode`: a word.
ValuatorMode = $29BE

;; The mouse's buttons: the left one in bit 0 and the right one in bit 1. Bit 5 is set when it has moved, bit 6 when the
;; left button has changed, and bit 7 when the right one has: a byte.
;; Also: CUR_MS_STAT (SALAD87)
MouseState = $29C0

;; How often the text cursor has been hidden without being shown again: a word.
;; Also: V_HID_CNT (SALAD87)
CursorHides = $29C2

;; The column where the next vertical blanking draws the pointer: a word.
;; Also: CUR_X (SALAD87)
NewPointerX = $29C4

;; The line where the next vertical blanking draws the pointer: a word.
;; Also: CUR_Y (SALAD87)
NewPointerY = $29C6

;; Not 0 when the next vertical blanking is to draw the pointer in its new place: a byte.
;; Also: CUR_FLAG (SALAD87)
PointerMoved = $29C8

;; Not 0 while the vertical blanking isn't to draw the pointer, as while its form changes: a byte.
;; Also: MOUSE_FLAG (SALAD87)
PointerIsBusy = $29C9

;; <CallGemdosFromC>'s return address: a long.
VdiReturn = $29CA

;; The text cursor's column that ESC j keeps: a word.
;; Also: V_SAV_XY (SALAD87)
SavedColumn = $29CE

;; The text cursor's row that ESC j keeps: a word.
SavedRow = $29D0

;; The number of lines that were saved from under the pointer: a word.
;; Also: SAVE_LEN (SALAD87)
PointerSaveLines = $29D2

;; The address on the screen of what was saved from under the pointer: a long.
;; Also: SAVE_ADDR (SALAD87)
PointerSavePlace = $29D4

;; What <PointerSave> holds (<POINTER_IS_SAVED>, <POINTER_IS_WIDE>): bits of a byte.
;; Also: SAVE_STAT (SALAD87)
PointerSaveState = $29D8

;; The piece of the screen that is under the pointer: room for four planes of 16 longs.
;; Also: SAVE_AREA (SALAD87)
PointerSave = $29DA

;; A program's routine for each tick of the timer, which <VdiTimer> calls: a long.
;; Also: USER_TIM (SALAD87)
UserTimer = $2ADA

;; The timer's routine from before, to which <VdiTimer> goes on: a long.
;; Also: NEXT_TIM (SALAD87)
NextTimer = $2ADE

;; A program's routine for a change of the mouse's buttons: a long.
;; Also: USER_BUT (SALAD87)
UserButton = $2AE2

;; A program's routine that draws the pointer: a long.
;; Also: USER_CUR (SALAD87)
UserPointer = $2AE6

;; A program's routine for a movement of the mouse: a long.
;; Also: USER_MOT (SALAD87)
UserMotion = $2AEA

;; The lines of a character on the text screen: a word.
;; Also: V_CEL_HT (SALAD87)
CellHeight = $2AEE

;; The number of the text screen's last column: a word.
;; Also: V_CEL_MX (SALAD87)
LastColumn = $2AF0

;; The number of the text screen's last row: a word.
;; Also: V_CEL_MY (SALAD87)
LastRow = $2AF2

;; The bytes from a row of text to the next: a word.
;; Also: V_CEL_WR (SALAD87)
RowBytes = $2AF4

;; The color of the text screen's background: a word.
;; Also: V_COL_BG (SALAD87)
TextBackColor = $2AF6

;; The color of the text screen's characters: a word.
;; Also: V_COL_FG (SALAD87)
TextColor = $2AF8

;; The text cursor's address on the screen: a long.
;; Also: V_CUR_AD (SALAD87)
CursorPlace = $2AFA

;; The bytes from the screen's start to the text screen's first row: a word.
;; Also: V_CUR_OF (SALAD87)
TextOffset = $2AFE

;; The text cursor's column: a word.
;; Also: V_CUR_XY (SALAD87)
CursorColumn = $2B00

;; The text cursor's row: a word.
CursorRow = $2B02

;; The vertical blankings between two changes of the blinking text cursor: a byte.
;; Also: V_PERIOD (SALAD87)
BlinkPeriod = $2B04

;; The vertical blankings until the next change of the text cursor: a byte.
;; Also: V_CUR_CT (SALAD87)
BlinkCount = $2B05

;; The address of the pictures of the text screen's characters: a long.
;; Also: V_FNT_AD (SALAD87)
TextFontData = $2B06

;; The last character that the text screen's font has: a word.
;; Also: V_FNT_ND (SALAD87)
TextFontLast = $2B0A

;; The first character that the text screen's font has: a word.
;; Also: V_FNT_ST (SALAD87)
TextFontFirst = $2B0C

;; The bytes across the pictures of the text screen's font: a word.
;; Also: V_FNT_WD (SALAD87)
TextFontWidth = $2B0E

;; The pixels across the screen: a word.
;; Also: V_REZ_HZ (SALAD87)
ScreenWidth = $2B10

;; The address of the table that has the place of each character in the text screen's font: a long.
;; Also: V_OFF_AD (SALAD87)
TextFontPlaces = $2B12

;; The state of the text screen (`TextFlag`): a byte.
TextFlags = $2B16

;; What `Cursconf`'s function 6 sets, and what <BlinkCount> starts from after a character is written, when it isn't 0: a
;; byte.
CursorDelay = $2B17

;; The lines of the screen: a word.
;; Also: V_REZ_VT (SALAD87)
ScreenHeight = $2B18

;; The bytes from a line of the screen to the next: a word.
;; Also: BYTES_LIN (SALAD87)
LineBytes = $2B1A

;; The screen's planes: a word.
;; Also: PLANES (SALAD87)
ScreenPlanes = $2B1C

;; The bytes across the screen, for drawing: a word.
;; Also: WIDTH (SALAD87)
FormBytes = $2B1E

;; The call's control array: a long.
;; Also: CONTRL (SALAD87)
CallControl = $2B20

;; The call's input of words: a long.
;; Also: INTIN (SALAD87)
IntegerInput = $2B24

;; The call's input of points: a long.
;; Also: PTSIN (SALAD87)
PointInput = $2B28

;; Where the call's answer of words goes: a long.
;; Also: INTOUT (SALAD87)
IntegerOutput = $2B2C

;; Where the call's answer of points goes: a long.
;; Also: PTSOUT (SALAD87)
PointOutput = $2B30

;; Not 0 when the color to draw in has its bit of plane 0 set: a word.
;; Also: COLBIT0 (SALAD87)
ColorBit0 = $2B34

;; The same for plane 1.
;; Also: COLBIT1 (SALAD87)
ColorBit1 = $2B36

;; The same for plane 2.
;; Also: COLBIT2 (SALAD87)
ColorBit2 = $2B38

;; The same for plane 3.
;; Also: COLBIT3 (SALAD87)
ColorBit3 = $2B3A

;; 0 for a line that another follows from its last pixel, and not 0 otherwise. Drawn with exclusive or, a line with 0
;; leaves that pixel out, which the next would invert back. A word.
;; Also: LSTLIN (SALAD87)
IsLastLine = $2B3C

;; The pattern to draw a line with: a word.
;; Also: LNMASK (SALAD87)
LineMask = $2B3E

;; How to draw, `WriteModes`: a word.
;; Also: WMODE (SALAD87)
WriteMode = $2B40

;; A drawing's first column: a word.
X1 = $2B42

;; A drawing's first line: a word.
Y1 = $2B44

;; A drawing's last column: a word.
X2 = $2B46

;; A drawing's last line: a word.
Y2 = $2B48

;; The address of the pattern to fill with: a long.
;; Also: PATPTR (SALAD87)
PatternPlace = $2B4A

;; The bits of a line's number that count in the pattern: a word.
;; Also: PATMSK (SALAD87)
PatternMask = $2B4E

;; Not 0 when the pattern has words for each of the planes: a word.
;; Also: MFILL (SALAD87)
PatternPlanes = $2B50

;; Not 0 when drawing keeps to the rectangle that follows: a word.
;; Also: CLIP (SALAD87)
Clips = $2B52

;; The first column to draw in: a word.
;; Also: XMINCL (SALAD87)
ClipLeft = $2B54

;; The first line to draw in: a word.
;; Also: YMINCL (SALAD87)
ClipTop = $2B56

;; The last column to draw in: a word.
;; Also: XMAXCL (SALAD87)
ClipRight = $2B58

;; The last line to draw in: a word.
;; Also: YMAXCL (SALAD87)
ClipBottom = $2B5A

;; The fractions that add up while text is scaled: a word. The VDI's own text starts with $7FFF, and programs are told
;; to start with $8000.
;; Also: XDDA (SALAD87)
ScaleSum = $2B5C

;; What each pixel of scaled text adds to <ScaleSum>: a word.
;; Also: DDAINC (SALAD87)
ScaleStep = $2B5E

;; Not 0 when text is made larger, 0 when it is made smaller: a word.
;; Also: SCALDIR (SALAD87)
ScalesUp = $2B60

;; Not 0 when all characters of the font are equally wide: a word.
;; Also: MONO (SALAD87)
IsMonospaced = $2B62

;; The column of the character in the font's picture: a word.
;; Also: SOURCEX (SALAD87)
SourceX = $2B64

;; The line of the character in the font's picture: a word.
;; Also: SOURCEY (SALAD87)
SourceY = $2B66

;; The column of the character on the screen: a word.
;; Also: DESTX (SALAD87)
TextX = $2B68

;; The line of the character on the screen: a word.
;; Also: DESTY (SALAD87)
TextY = $2B6A

;; The width of the character: a word.
;; Also: DELX (SALAD87)
TextWidth = $2B6C

;; The height of the character: a word.
;; Also: DELY (SALAD87)
TextHeight = $2B6E

;; The address of the font's picture: a long.
;; Also: FBASE (SALAD87)
FontData = $2B70

;; The bytes across the font's picture: a word.
;; Also: FWIDTH (SALAD87)
FontBytes = $2B74

;; The effects of the text, `TextEffect`: a word.
;; Also: STYLE (SALAD87)
TextEffects = $2B76

;; The pattern that light text is thinned with: a word.
;; Also: LITEMASK (SALAD87)
LightMask = $2B78

;; The pattern whose bits say on which lines slanted text moves by a pixel: a word.
;; Also: SKEWMASK (SALAD87)
SkewMask = $2B7A

;; The pixels that thick text is wider: a word.
;; Also: WEIGHT (SALAD87)
ThickPixels = $2B7C

;; What slanted text needs to the right, above its base line: a word.
;; Also: ROFF (SALAD87)
SkewRight = $2B7E

;; What slanted text needs to the left, below its base line: a word.
;; Also: LOFF (SALAD87)
SkewLeft = $2B80

;; Not 0 when text is scaled: a word.
;; Also: SCALE (SALAD87)
Scales = $2B82

;; The angle that text is turned by, in tenths of a degree: 0, 900, 1800, 2700, or by a fault of <SetTextAngle> 3600. A
;; word.
;; Also: CHUP (SALAD87)
TextAngle = $2B84

;; The color of the text: a word.
;; Also: TEXTFG (SALAD87)
TextFront = $2B86

;; The address of two buffers in which text gets its effects: a long.
;; Also: SCRTCHP (SALAD87)
EffectBuffer = $2B88

;; The bytes from <EffectBuffer>'s address to the second buffer: a word.
;; Also: SCRPT2 (SALAD87)
EffectBuffer2 = $2B8C

;; The color of the text's background: a word.
;; Also: TEXTBG (SALAD87)
TextBack = $2B8E

;; Not 0 when `Copy raster form` is to turn a form of one plane into colors: a word.
;; Also: COPYTRAN (SALAD87)
CopiesTransparent = $2B90

;; The routine that a contour fill calls now and then, when it comes to its queue's end, and that ends the fill with an
;; answer that isn't 0: a long.
;; Also: SEEDABORT (SALAD87)
FillAbort = $2B92

;; The ten routines that depend on the blitter, which `SetBlitterUse` chooses: the one that draws a character of the
;; text screen. Longs.
DrawCharacterRoutine = $2B96

;; The routine that moves the text screen's rows up.
ScrollUpRoutine = $2B9A

;; The routine that moves the text screen's rows down.
ScrollDownRoutine = $2B9E

;; The routine that clears a rectangle of the text screen.
ClearCellsRoutine = $2BA2

;; The routine that copies a rectangle of pixels.
CopyFormRoutine = $2BA6

;; The routine that draws a text whose characters start at a byte.
DrawFastTextRoutine = $2BAA

;; The routine that fills a rectangle.
DrawRectangleRoutine = $2BAE

;; The routine that draws a vertical line.
DrawLineRoutine = $2BB2

;; The routine that draws a horizontal line.
DrawRowRoutine = $2BB6

;; The routine that draws a character of the VDI's text.
DrawTextRoutine = $2BBA

;; The address of `WithBlitter`: a long.
BlitterRoutines = $2BBE

;; The address of `WithoutBlitter`: a long.
PlainRoutines = $2BC2

;; Bit 0 is set when the blitter is in use: a word.
UsesBlitter = $2BC6

;; The milliseconds since <CurrentTime> last changed: a word.
TickedTime = $2BC8

;; The time, as GEMDOS keeps it: seconds by two in the low five bits, then six bits for the minute and five for the
;; hour. A word.
CurrentTime = $37CA

;; The start's stack and each program's supervisor stack go down from here.
FirstStackEnd = $37CA

;; What the ROM's header gives as the start of GEMDOS's own memory. Only the long at its $10, <AddedMemory>, is used: a
;; program like `FOLDR100.PRG` puts its memory there. Up to TOS 1.02 it has the lists of the freed records, a long for
;; each size.
OwnMemoryRoot = $37CC

;; The memory that a program such as `FOLDR100.PRG` has given GEMDOS for records, or 0: a long.
AddedMemory = $37DC

;; The characters typed ahead at the three devices: 80 longs for each, the printer's first.
TypedKeys = $381C

;; The first piece (`RecordGroup`) of GEMDOS's own memory: a long.
Groups = $3BDC

;; The column that the cursor of each of the three devices is in: words.
Columns = $3BE0

;; The number of the sector of a file allocation table that was used last: a word.
TableSector = $3BE6

;; Whether `GetTableSector` was last asked for that sector to change it, and so has marked its buffer: a word.
TableSectorChanges = $3BE8

;; The screen's workstation, which the others follow.
FirstWorkstation = $3BEA

;; The disk of that sector: a long.
TableDisk = $3D1E

;; Not 0 when that sector must be looked for again: a word.
TableSectorIsOld = $3D22

;; GEMDOS's own memory: 80 pieces, or 3000 words in TOS 1.00 and 8000 in TOS 1.02.
OwnMemory = $3D24

;; `DivideLongs`'s remainder: a long.
Remainder = $5304

;; How often <AskGemdos> has started the call: a word.
Tries = $5308

;; A copy of <Font8x8>'s header.
MiddleFont = $530A

;; The last answer of the BIOS's disk calls: a long.
LastError = $5364

;; The memory for programs.
Memory = $5368

;; The handles from <FIRST_HANDLE> on.
Handles = $5374

;; The base page of the program that runs: a long.
CurrentProgram = $5662

;; A copy of <Font8x16>'s header.
LargeFont = $5666

;; The number of characters typed ahead at each device: bytes.
TypedCounts = $56C0

;; `Pexec`'s caller's place, for an error while the program starts.
StartReturnPoint = $56C4

;; The four buffers of 512 bytes, of which two are for the tables and the root directories.
TableBuffer = $56D0

;; The second.
TableBuffer2 = $58D0

;; The first of the two for the files.
FileBuffer = $5AD0

;; The second.
FileBuffer2 = $5CD0

;; Counts GEMDOS's calls: a byte.
CallCount = $5ED0

;; The address of the bytes of <TableSector>: a long.
TableSectorBytes = $5ED2

;; The directories that are some program's current one: 40 longs. Number 0 isn't used.
Directories = $5ED6

;; <AskGemdos>'s place, for an error in the call.
CallReturnPoint = $5F76

;; How many programs have each of <Directories>: bytes.
DirectoryUses = $5F82

;; The disks that have been used, by the drives' numbers: 16 longs.
Disks = $5FAA

;; The drives that are in <Disks>, as bits: a word.
UsedDrives = $5FEA

;; All the milliseconds that <CountTime> has had: a long.
TickedLong = $5FEC

;; The drive of <LastError>: a word.
ErrorDrive = $5FF0

;; The base page that stands for the system itself.
FirstProgram = $5FF2

;; Where in <TypedKeys> each device's next character is: longs.
TypedStarts = $60F2

;; The date: the day in the low five bits, then four for the month and seven for the years since 1980. A word.
CurrentDate = $60FE

;; The first of the two buffers for the tables and the root directories.
TableBuffers = $6100

;; The second.
TableBuffers2 = $6114

;; The first of the two buffers for the files.
FileBuffers = $6128

;; The second.
FileBuffers2 = $613C

;; Where in <TypedKeys> each device's next character goes: longs.
TypedEnds = $6150

;; The start of the memory for programs.
SystemEnd = $615C

;; The return address of <AskGemdos>: a long.
GemdosReturn = $615E

;; The screen's resolution. Up to TOS 1.06 as the number of the VDI's device: 2 to 4 for the low to the high one. From
;; TOS 1.62 on 1 to 3 for them. At the first start it is 1. A word.
NextResolution = $6162

;; Not 0 when GEM ends to start again in another resolution: a word.
ChangesResolution = $6164

;; The end of the stack for the AES's start.
GemStack = $61E6

;; 1 when DESKTOP.INF can be read from the disk, and 0 after a start disk that couldn't be read: a word.
ReadsDesktopFile = $61EA

;; The path of the program that is started with the system, without its name.
StartFolder = $61EC

;; The path of the files that `WorkOnFiles` is given.
WorkSource = $626C

;; The path that they go to.
WorkTarget = $62EC

;; The name of the folder that is copied, as it is called at its new place.
FolderNow = $636C

;; The name of the folder that is copied, as it is called at its old place.
NameNow = $637C

;; The path that files were copied to: 128 bytes.
RefreshedPath = $638C

;; How many of the Desktop's windows are open, and so the place in <WindowPlaces> of the next one: a word.
OpenedWindows = $6406

;; A0 while <GiveWay> keeps the registers: a long.
SwitchA0 = $6408

;; The status register while the dispatcher changes from one process to another: a word.
SwitchStatus = $640C

;; The status register while <LockInterrupts> keeps the interrupts out: a word.
GemStatus = $640E

;; The status register while <PushStart> keeps the interrupts out: a word.
SwitchStatus2 = $6410

;; Where the stack of the dispatcher starts, which goes down from here to <SwitchStatus2>.
DispatcherStack = $6692

;; The return address of a routine that adds a call's number to its caller's arguments: a long.
CallReturn = $6696

;; The return address of `TrapGemdos`: a long.
GemdosReturn2 = $669A

;; GEMDOS's routine for critical errors from before the AES: a long.
OldErrorRoutine = $669E

;; <ProcessContext::STACK> while <ShowCriticalError> runs: a long.
StackBeforeError = $66A2

;; The vector of the trap 2 from before the AES, which is the VDI's: a long.
OldGemTrap = $66A6

;; <ProcessContext::STACK> while a program runs: a long.
StackBeforeProgram = $66AA

;; The address of the assembly routine that draws a file's line of text in a window, by way of `DrawFileText`: a long.
FileTextDrawing = $66AE

;; The stack pointer while `DrawListedFile` has its own: a long.
StackBeforeDrawing = $66B2

;; What the last <DivideNumbers> has left, or $80000000 after a division by 0: a long.
DivisionRemainder = $66B6

;; The stack pointer while <ShowCriticalError> has its own: a long.
StackBeforeAlert = $66BA

;; Where the stack for critical errors starts, which goes down from here.
ErrorStack = $6ABE

;; <MenuTree> from before <TakeMouse>: a long.
MenuBefore = $6AC2

;; <OwnedArea> from that time.
OwnedAreaBefore = $6AC6

;; <MouseOwner> from that time, which nothing reads: a long.
MouseOwnerBefore = $6ACE

;; <KeyboardOwner> from that time: a long.
KeyboardOwnerBefore = $6AD2

;; What the AES's `rsrc_gaddr` has found: a long.
FoundResource = $6AD8

;; The pattern to go on with in another folder, with a `\` before it, 40 bytes.
PatternWithSlash = $6ADC

;; The end of the path from the last `\` on, 40 bytes.
PathEndText = $6B04

;; The address of the last path that could be read: a long.
ShownPath = $6B2C

;; The drive that the file selector shows, 0 for A: a word.
SelectorDrive = $6B30

;; What <VdiTrap> is given: the addresses of the arrays.
VdiArrays = $6B32

;; The routine that draws the mouse pointer while <PlayEvents> moves it, which is the VDI's: a long.
PointerRoutine = $6B46

;; The address of the AES's routine for the timer's interrupt: a long.
TickRoutine = $6B4A

;; The program's stack pointer during <ButtonInterrupt> and <MoveInterrupt>: a long.
MouseStack = $6B4E

;; The program's stack pointer during <CountTick>: a long.
TimerStack = $6B52

;; The address of the routine that the timer's interrupt had before: a long.
OldTickRoutine = $6B56

;; The interrupts of the timer since <TimerEvents> was last brought up to date: a long. It only counts while <TicksLeft>
;; isn't 0.
TicksPassed = $6B5A

;; The interrupts until the first of <TimerEvents> has happened, or 0 when none waits: a long.
TicksLeft = $6B5E

;; The interrupts of the timer since the start: a long.
TickCount = $6B62

;; The end of the stack for <ButtonInterrupt> and <MoveInterrupt>.
MouseStackEnd = $6BC2

;; The end of the stack for <CountTick>.
TimerStackEnd = $6C22

;; How many pixels the bar of `DesktopDialog::FORMAT` gets longer for a track: a word.
BarStep = $6C26

;; The width of the whole bar: a word.
BarWidth = $6C28

;; The path of the file that `RenewDisk` opens, `A:\\X` for drive A, or in TOS 2.06 `A:\X`.
RenewedPath = $6C2A

;; The drive of `RenewDisk`: a word.
RenewedDrive = $6C32

;; <hdv_bpb> from before `RenewDisk`: a long.
KeptParametersRoutine = $6C34

;; <hdv_mediach> from before `RenewDisk`: a long.
KeptMediaRoutine = $6C38

;; <hdv_rw> from before `RenewDisk`: a long.
KeptSectorsRoutine = $6C3C

;; Not 0 while `KeepMouseShape` has the mouse pointer's shape: where it is in the VDI's memory, a long. The AES's
;; `graf_mouse` ends `TakePointer` for its change, and sets the first byte alone meanwhile, or from TOS 2.05 on the long
;; to 1, to know that it has to take the pointer again.
KeptMouseShape = $6C44

;; The shape that `KeepMouseShape` has kept: 37 words.
KeptShape = $6C48

;; The return address of <AskBios> during the call: a long.
AskBiosReturn = $6C92

;; The return address of <AskXbios> during the call: a long.
AskXbiosReturn = $6C96

;; The words that the VDI's calls answer with. The array goes on up to <VdiAnsweredPoints>.
VdiAnswerWords = $6C9A

;; The points that the VDI's calls answer with.
VdiAnsweredPoints = $6CAE

;; Where a click belongs to <AreaOwner>. In TOS 1.00 and 1.02 `TakeMouse` keeps the <MouseOwner> from before here, and
;; nothing reads it; their area is `MouseArea`.
OwnedArea = $6CC2

;; The object of the first of these lines in the menu's tree: a word.
FirstAccessoryLine = $6CFC

;; Their base pages: longs.
AccessoryPages = $6CFE

;; The mouse pointer's place from the left, as the AES knows it: a word.
GemMouseX = $6D22

;; Its place from the top: a word.
GemMouseY = $6D24

;; The height of a character with the space around it: a word.
LetterHeight = $6D26

;; How many accessories have a `ProcessRecord` in memory of their own: a word.
AccessoryCount = $6D28

;; The object that is the first menu's box, behind which its lines are: a word.
MenusObject = $6D2A

;; How many lines of the menu belong to accessories: a word.
AccessoryNameCount = $6D2C

;; How many buttons' events the screen manager is to ignore, as <ShowMenuBar> has made them up: a word.
SkippedClicks = $6D2E

;; The interrupts that are left to click again: a word.
ClickTicks = $6D30

;; Their memory, which starts with the `ProcessRecord`: longs.
AccessoryRecords = $6D32

;; The address of the mouse pointer's shape while something takes time, a bee: a long.
BusyShape = $6D4A

;; The texts of these lines: longs.
AccessoryNames = $6D4E

;; A copy of the icon that is drawn.
IconToDraw = $6D66

;; A copy of the `PictureDetails` of the picture that is drawn, or of one of the alerts' icons that is made ready at the
;; start.
GadgetPicture = $6D88

;; The address of the file selector's list: 16 bytes for each name, first a 7 for a folder and a space for a file, and
;; then the name as <SplitFileName> makes it: a long. Up to TOS 1.02 each takes only its own length, and
;; `SelectorPlaces` says where it is; the name is as `Fsfirst` gives it.
SelectorNames = $6D96

;; The clicks so far: a word.
ClickCount = $6D9A

;; The address of the name that was chosen, the text of <FileSelector::NAME>: a long.
SelectorName = $6D9C

;; The VDI's handle for the AES's workstation: a word.
VdiHandle = $6DA0

;; The address of the mouse pointer's normal shape, an arrow: a long.
ArrowShape = $6DA2

;; The interrupts that a click has to be followed by another in: a word.
ClickTime = $6DA6

;; The address of the resource's text that is the file selector's usual title: a long.
SelectorTitle = $6DA8

;; The title of the window in <BorderObjects>.
TitleText = $6DAC

;; The address of <GemMemory::PROGRAM>: a long.
ProgramPath = $6DCC

;; The address of the path that can be typed in, the text of <FileSelector::PATH>: a long.
SelectorPath = $6DD0

;; The screen's height in pixels: a word.
GemScreenHeight = $6DD4

;; Its information line.
InfoText = $6DD6

;; The number for that from `evnt_dclick`, 0 to 4: a word.
ClickSpeed = $6DF2

;; Not 0 while `appl_trecord` records events: a word.
IsRecording = $6DF4

;; The buttons whose clicks are counted: a word.
ClickedButtons = $6DF6

;; The Desktop's number as a program, from `appl_init`: a word.
DesktopId = $6DF8

;; The address of <GemMemory::SEARCH_PATH>: a long.
SearchedPath = $6DFA

;; The VDI's routine for the mouse's buttons from before the AES's: a long.
OldButtonRoutine = $6DFE

;; Its height, or 0 to draw everywhere: a word.
ClipHeight = $6E02

;; What <KeepDriveBits> gets second, always 0: a word.
NoDrives = $6E04

;; The address of <GemMemory::COMMAND>: a long.
ProgramCommand = $6E06

;; The address of the tree <TITLE_TREE>, the line at the top with a program's name: a long.
TitleTree = $6E0A

;; The address of what `Fsfirst` finds for the file selector: a long.
SelectorMatch = $6E0E

;; The width of a character with the space around it: a word.
LetterWidth = $6E12

;; The address of <ScreenLock>: a long.
ScreenLockAddress = $6E14

;; The drives that have an icon on the desktop, from bit 15 for A down: a word. From TOS 2.05 on nothing sets it.
IconDrives = $6E18

;; How many wait for more than one click. While there are none, a click isn't held back to see if another follows: a
;; word.
ClickWaiters = $6E1A

;; <WriteMode>'s number for the VDI, or -1: a word.
WriteModeNow = $6E1C

;; The address of <VdiWords>: a long.
VdiWordsAddress = $6E1E

;; The same for the small font: a word.
SmallLetterHeight = $6E22

;; Not 0 when the program to run is in the cartridge: a word.
FromCartridge = $6E24

;; The header of a resource file, to learn its size.
HeaderRoom = $6E26

;; How often the mouse pointer was hidden without being shown again: a word.
MouseHides = $6E4A

;; A box in the middle of the screen, where growing boxes start that have no other place.
CenterArea = $6E4C

;; Not 0 while the screen is that for graphics, <SetScreenKind>: a word.
ShowsGraphics = $6E54

;; The color that the VDI draws lines in, or -1: a word.
LineColorNow = $6E56

;; The VDI's routine for the mouse's movements from before the AES's: a long.
OldMouseRoutine = $6E58

;; The time between two of the timer's interrupts, in milliseconds: a word.
TickLength = $6E5C

;; The screen's planes: a word.
ScreenPlaneCount = $6E5E

;; The size of this memory: a long.
MenuSaveBytes = $6E60

;; What the last GEMDOS call has returned, the low word: a word.
GemdosAnswer = $6E64

;; Set to -1 and not used: a word.
FillColorNow = $6E66

;; How many characters fit in a line of the screen: a word.
TextColumns = $6E68

;; Not 0 to draw no windows and send no messages about them: a word.
StopsWindows = $6E6A

;; The address of the environment that GEM was started with: a long.
GemEnvironment = $6E6C

;; The numbers of their processes: words.
AccessoryOwners = $6E70

;; The tree that the program wants to have behind the windows, or 0: a long.
OwnDesktop = $6E7C

;; 1 when the window that is to come to the top wasn't covered by others: a word.
WasUncovered = $6E80

;; Where the menu's titles are.
MenuTitlesArea = $6E82

;; Where <FindFirstCartridge> and <FindNextCartridge> put what they find: a long.
CartridgeMatch = $6E8A

;; The address of <BorderObjects>: a long.
BorderTree = $6E8E

;; The address of the pattern above the list, the text of <FileSelector::PATTERN>: a long.
SelectorPattern = $6E92

;; Where the next event is recorded: a long.
RecordAddress = $6E96

;; The place of a window as a `VisiblePiece`, for which <FindPieces> has <CutPieces> cut the lower windows. Its first
;; long is only cleared.
CoveringPiece = $6E9A

;; The place in <CoveringPiece>: the window's rectangle with its shadow.
CoveringArea = $6E9E

;; What the screen manager waits for with the mouse, as <EventKind::PLACE> has it: 0 for entering, a word, and then
;; <MenuArea>.
LeavesMenu = $6EA6

;; Where the mouse opens the menus.
MenuArea = $6EA8

;; The Desktop's `GlobalArray`.
DesktopGlobals = $6EB0

;; Its width, or 0 to draw everywhere: a word.
ClipWidth = $6ECE

;; The path of the program that is started with the system, or an empty text.
AutoStartProgram = $6ED0

;; Not 0 when the program to run uses GEM: a word.
WantsGraphics = $6F50

;; The rectangle that drawing keeps to, its first column: a word.
ClipX = $6F52

;; The file selector's tree, `FileSelector`: a long.
SelectorTree = $6F54

;; How many more events there is room for: a word.
RecordRoom = $6F58

;; Its first line: a word.
ClipY = $6F5A

;; The height of a menu bar and of a window's boxes, <LetterHeight> and 3: a word.
BoxHeight = $6F5C

;; The base page of the accessory that uses the third of <GemMemory::PROCESSES>: a long.
FirstAccessory = $6F5E

;; The menu bar.
MenuBarArea = $6F62

;; The color that the VDI writes in, or -1: a word.
TextColorNow = $6F6A

;; The windows as a tree, the lowest one first. Its root is the desktop, which is window 0.
WindowObjects = $6F6C

;; The number of the process that has shown the menu. <ShowMenuBar> writes a long, whose low word has the number, but
;; <HandleMenuBar> reads the high word, which is 0.
MenuProcess = $702C

;; <GemClicks> before that change: a word.
ClicksBefore = $7030

;; Not 0 when a <GemMessageKind::STEP> of a held scroll arrow was sent and no program has taken a message since: a word.
StepIsSent = $7032

;; The same for the small font: a word.
SmallLetterWidth = $7034

;; The `GlobalArray` of the program whose resource is worked on: a long.
ResourceOwner = $7036

;; Not 0 while <PlayEvents> moves the mouse: a word.
PlaysEvents = $703A

;; How far <EventBlock::NEXT> is from the record's start, as a link to the block before counts it: a long.
LinkDistance = $703C

;; The process that gets the clicks in <OwnedArea>: a long.
AreaOwner = $7040

;; The font that the VDI writes in, 3 or 5, or -1: a word.
FontNow = $7044

;; The address of the copy of the ROM's resources, or 0 without memory for it: a long.
ResourceMemory = $7046

;; Not 0 when the shell has a program to run, and 0 for the Desktop: a word.
RunsProgram = $704A

;; The screen's width in pixels: a word.
GemScreenWidth = $704C

;; The address of <GemMemory::ARRAYS>, the `GlobalArray` of the AES: a long.
GemGlobals = $704E

;; The screen without the menu bar.
DesktopArea = $7052

;; The pattern of the VDI's fills, or -1: a word.
FillPatternNow = $705A

;; Not 0 until the file selector has read a folder for the first time, which leaves the name as the program has given
;; it: a word.
KeepsName = $705C

;; The message that the screen manager sends.
ManagerMessage = $705E

;; How many times <TakeMouse> was called without giving it back: a word.
DialogDepth = $706E

;; The whole screen.
ScreenArea = $7070

;; The cartridge's program to look at next, or 0: a long.
CartridgeProgram = $7078

;; The number of names in <SelectorNames>: a word.
NameCount = $707C

;; The object of that tree that drawing starts with: a word.
OwnDesktopObject = $707E

;; How many names there is memory for in <SelectorNames>: a long.
MostNames = $7080

;; The mouse's buttons as they were at the last interrupt: a word.
ButtonsNow = $7084

;; The message of <SendRedraw>.
RedrawMessage = $7086

;; The `ProcessRecord` that gets the keys: a long.
KeyboardOwner = $7096

;; How far a small character's baseline is under its top: a word.
SmallBaseline = $709A

;; How far a character's baseline is under its top: a word.
LetterBaseline = $709C

;; The width of a window's boxes, so that they look square: a word.
BoxWidth = $709E

;; The tree of the menu, or 0 when there is none: a long.
MenuTree = $70A0

;; The `ProcessRecord` that gets the mouse's buttons: a long.
MouseOwner = $70A4

;; Where the AES's resource ends, from the start of `RomResources`: a word.
AesResourceSize = $70A8

;; The address of <WindowObjects>: a long.
WindowTree = $70AA

;; What `wind_update` takes: the right to draw on the screen.
ScreenLock = $70AE

;; A rectangle of nothing.
NoArea = $70B8

;; Not 0 while the mouse pointer is shown: a word.
MouseIsShown = $70C0

;; The length of the text of the ROM's DESKTOP.INF: a word.
SettingsSize = $70C2

;; How many lines of text fit on the screen: a word.
TextRows = $70C4

;; <MouseHides> from before `TakePointer`: a word.
MouseHidesBefore = $70C6

;; The VDI's routine for the mouse's movements from before <PlayEvents>: a long.
OldMoveRoutine = $70C8

;; The number of the name in the list's first line: a word.
FirstName = $70CC

;; 1 from the start until DESKTOP.INF has been read for the first time, for what is only read then: a word.
FirstStart = $70CE

;; The number of the window on top, or -1: a word.
TopWindow = $70D0

;; The size of the Desktop's resource: a word.
DesktopResourceSize = $70D2

;; The address of the Desktop's resource: a long.
DesktopResource = $70D4

;; <GemMouseX> at the last change of the buttons: a word.
MouseXBefore = $70D8

;; <GemButtons> before that change: a word.
ButtonsBefore = $70DA

;; The places of the windows, a `Rectangle` for each of the four.
WindowPlaces = $70DC

;; The width of a small character without the space: a word.
SmallInkWidth = $70FC

;; The width of a character without the space: a word.
LetterInkWidth = $70FE

;; Where the stack for the VDI's calls starts. It goes down from here for 1024 bytes: a long.
CallStack = $7100

;; <GemMouseY> at that time: a word.
MouseYBefore = $7104

;; The keys Shift, Control and Alternate that are held, as bits: a word.
HeldKeys = $7106

;; A copy of the text object that is drawn or typed in.
FieldDetails = $7108

;; The buttons of the event that was taken last, for the process's answer: a word.
AnsweredButtons = $7124

;; 1 when the AES's resource was prepared: a word. In TOS 1.00 and 1.02 it is 1 while the resource still has to be
;; prepared, then 0, and 2 when it also fits the screen.
IsAesResourceReady = $7126

;; <GemMouseX> at the start of <PlayEvents>, which nothing reads: a word.
PlayStartX = $7128

;; <GemMouseY> at that time, which nothing reads either: a word.
PlayStartY = $712A

;; How many calls wait in <GemMemory::CALLS>: a word.
PendingCount = $712C

;; The first of the 57 words that the VDI tells about the opened workstation, the number of the screen's last column: a
;; word.
GemLastColumn = $712E

;; The number of the screen's last line: a word.
GemLastLine = $7130

;; 0 when the device can scale pictures exactly, and otherwise 1: a word.
GemScaling = $7132

;; The width of a pixel in micrometers: a word.
GemPixelWidth = $7134

;; The height of a pixel in micrometers: a word.
GemPixelHeight = $7136

;; The number of the colors that can be shown at a time: a word.
ColorCount = $7148

;; The height of the smallest characters, for the small font: a word.
SmallFontHeight = $718A

;; The height of the largest characters, and then of the normal font: a word.
NormalFontHeight = $718E

;; The VDI calls' input words.
VdiWords = $71A2

;; The `ProcessInput` of the process that runs: a long.
CurrentInput = $72A2

;; The tree of the window in hand, made for each anew (<WindowObject>).
BorderObjects = $72A6

;; 1 when the last GEMDOS call returned something below 0, and otherwise 0: a word.
GemdosFailed = $746E

;; The VDI calls' points, two words for each.
VdiPoints = $7470

;; Where the next call to run is: a word.
PendingOut = $7498

;; The first `EventBlock` that waits for a time: a long.
TimerEvents = $749A

;; The first `ProcessRecord` of those that have become ready, and that the dispatcher still has to put behind
;; <CurrentProcess>: a long.
ReadyList = $749E

;; The address of `GemMemory`, the AES's own memory.
GemData = $74A2

;; Where the stack is while the memory's size is being found.
TemporaryStack = $8000

;; Where <LeaveGem> reads messages that nobody looks at.
DiscardedMessages = $9042

;; The first `EventBlock` that isn't used: a long.
FreeEvents = $A7C6

;; How many folders deep the one in hand is, from the disk's root, which is 0; to copy or move, at its new place. It
;; also chooses among <DesktopData::SEARCHES>. In TOS 1.00 and 1.02 it is how many folders are in each other at most in
;; what the last search went through. A word.
FolderDepth = $A7CA

;; The address of the memory that the Desktop works with: a long.
DesktopState = $A7CC

;; Where the next call goes: a word.
PendingIn = $A7D0

;; The first `ProcessRecord` of those that wait: a long.
WaitingList = $A7D2

;; The `ProcessRecord` that runs: a long.
CurrentProcess = $A7D6

;; The first `VisiblePiece` that isn't used: a long.
FreePieces = $A7DA

;; Where nothing is kept: its address and that of <EventBlock::NEXT> after it only give their distance.
LinkPlaces = $A7DE

;; The address of 512 bytes for a text that is being put together: a long.
DesktopBuffer = $A7FA

;; The address of the four `DesktopWindow` records: a long.
DesktopWindows = $A7FE

;; The first `EventBlock` of those that have happened and whose answer wasn't fetched yet: a long.
FinishedEvents = $A802

;; Not 0 when the program that is started with the system uses GEM: a word.
AutoStartsGem = $A806

;; Not 0 while the screen is prepared for GEM: a word.
InGraphics = $A808

;; How often they were clicked for that: a word.
GemClicks = $A80A

;; The kind of the VDI's fills, `FillKind`, or -1: a word.
FillKindNow = $A80C

;; The number of the resource's text about a call that the AES doesn't have, 26: a word.
BadCallAlert = $A80E

;; The `ProcessRecord` of the screen manager, which handles the menus and the windows' borders: a long.
ScreenManager = $A810

;; What is copied.
SourceForm = $A814

;; Where the file selector is on the screen, with its frame.
SelectorArea = $A828

;; Where it is copied to.
TargetForm = $A830

;; The address of that resource: a long.
ResourceNow = $A844

;; The memory for what is under a menu or an alert.
MenuSave = $A848

;; 1 when the Desktop's resource was prepared: a word. In TOS 1.00 and 1.02 it is 1 while the resource still has to be
;; prepared, and then 0.
IsDesktopResourceReady = $A85C

;; The number of the resource's text about a printer that doesn't answer, 18: a word.
PrintAlert = $A85E

;; How many records of <GemMemory::PROCESSES> are in use, up to 3: a word.
ProcessCount = $A860

;; Not 0 to keep other processes from running: a byte.
KeepsProcess = $A862

;; 1 while the calls of <GemMemory::CALLS> are run. Nothing reads it: a byte.
RunsPendingCalls = $A864

;; The keys Shift, Control and Alternate that are held, as the VDI's function 128 tells them: a word.
ShiftKeysNow = $A866

;; The address of the AES's resource: a long.
AesResource = $A868

;; The VDI calls' control array.
VdiControl = $A86C

;; The address of the text of the ROM's DESKTOP.INF: a long.
RomSettings = $A884

;; The address of the file selector's memory for paths, and then the place 128 bytes behind it, which nothing uses: a
;; long.
SelectorMemory = $A888

;; How often the buttons have changed since a process was last told about the mouse: a word.
ButtonChanges = $A88C

;; <MouseIsShown> from before `TakePointer`: a word.
WasMouseShown = $A88E

;; The mouse's buttons, as the AES knows them, the left one in bit 0: a word.
GemButtons = $A890

;; The end of GEM's memory, where the free memory starts while GEM is there.
GemMemoryEnd = $A892

;; Where the screen is while the memory's size isn't known.
TemporaryScreen = $10000

;; The start of the ROM, whose first eight bytes the 68000 also sees at address 0 as it is reset: the long at 4 is where
;; it starts, <Restart>. The first is no useful stack pointer, so <SetUpSystem> sets one. The rest is the header that
;; <_sysbase> leads programs to.
RomStart = $E00000

;; The header after its first instruction: the version, and where things are.
Header = $E00002

;; Starts the machine, after power-on, after a reset, after a change of the monitor and after an exception that nothing
;; handles. A cartridge can take over at once. Each routine gets its return address in A6, or <TestBank> in A5, as there
;; is no stack yet.
Restart = $E00030

;; Goes first to the program that has left its address in <resvector>, at an even address below 16 MB. It can come back
;; to the address in A6.
TryResetVector = $E0005E

;; Sets the sound chip's ports, the picture's timing and the colors. Memory that a start has already sized keeps its
;; size and is not tested.
;; Out: d5 = the end of the memory, when it is known, d6 = the memory controller's configuration, when it is known
SetUpHardware = $E00080

;; Finds the size of the two banks of memory. With the memory controller set for two banks of 2 MB, a smaller bank
;; appears again and again in its 2 MB: a pattern at the bank's start shows again 512 bytes on in a bank of 128 KB, and
;; 1 KB on in a bank of 512 KB. An STE's memory controller repeats a bank after its own size instead, so TOS
;; looks 256 KB on and 512 KB on from 1.06 on. A second test then finds the end of the memory.
;; Out: d5 = the end of the memory, d6 = the memory controller's configuration
SizeMemory = $E000E4

;; Finds the end of the memory, in steps of 128 KB: a pattern is written below each end and read back, until it differs
;; or a bus error comes.
;; In: d0 = the pattern's first word, d6 = the memory controller's configuration, a5 = 0, needed from TOS 1.06 on
;; Out: d5 = the end of the memory
FindMemoryEnd = $E00150

;; Sets the system's variables and the exceptions' vectors, and starts the ports, the disks, the screen and the VDI's
;; lowest part. <StartPrograms> follows.
SetUpSystem = $E001E2

;; Empties the caches of a 68030's data and instructions. Nothing calls it.
;; Out: d0 = the caches' control register
;; Keeps: d1-d7, a0-a6
EmptyCaches = $E00500

;; The exception for a privileged instruction in user mode. `move sr,ea` is one from the 68010 on, where the 68000
;; allows it: the program's instruction is changed for good to `move ccr,ea`, which the 68000 doesn't have, and runs
;; again. Any other goes to <ReportCrash>.
;; In: a7 = the exception's frame
;; Keeps: d0-d7, a0-a6
ReplaceStatusMove = $E00518

;; Starts GEMDOS, and then the programs: the start disk's own, those of its AUTO folder, and the first program.
StartPrograms = $E00540

;; The environment of the first program: `PATH=`, an entry whose mark is replaced by a drive's letter, and the end.
StartPath = $E0061C

;; The program that runs in the desktop's place with <_cmdload>.
CommandName = $E00628

;; The desktop's name, which nothing uses.
DesktopName = $E00634

;; An empty text, for a name, a command line or an environment.
EmptyText = $E0063B

;; The keyboard's command to reset itself.
KeyboardReset = $E0063E

;; Starts the program in the start disk's boot sector, if it has one. <hdv_boot>'s routine reads the sector.
StartFromDisk = $E00640

;; Does nothing: the shared `rts` of the start's waits.
Nothing = $E0065A

;; Looks for a hard disk's first sector, on each of the eight devices of its port, and runs its program if the sector's
;; words add up to <BOOT_CHECKSUM>. The disk's driver comes in this way.
;; Out: d7 = 0, if the programs keep D7, which has the device
StartFromHardDisk = $E0065C

;; Reads the first sector of a device on the hard disk's port into <_dskbufp>'s buffer. From TOS 1.04 on a bad status
;; gets a second try, but no answer doesn't.
;; In: d7 = the device, in the high three bits of the byte, a4 = 0, needed from TOS 1.04 on
;; Out: d0 = 0, or something else after an error; zero = set after none
ReadHardDiskSector = $E00690

;; The command's next four bytes, in the high words, each with the DMA chip's mode for what follows: sector 0, and one
;; sector.
HardDiskCommand = $E00742

;; Sends a byte of a command to the hard disk's port, and waits a moment for the answer.
;; In: d0 = the byte in the high word, and the DMA chip's next mode in the low one, a4 = 0, needed from TOS 1.04 on, a5
;;   = <DmaData>'s address; from TOS 1.06 on, d1 = how long to wait, in <_hz_200>'s ticks
;; Out: zero = set when the device has answered
SendHardDiskByte = $E00752

;; Waits for the hard disk's answer.
;; In: d1 = how long, in <_hz_200>'s ticks, a4 = 0, needed from TOS 1.04 on
;; Out: zero = set when the device has answered
WaitForHardDisk = $E00754

;; Runs the applications of the cartridge that want to be called at this point. The registers are kept.
;; In: d0 = the bit of <Application::INITIALIZE> for this point
;; Keeps: d0-d7, a2-a6
RunCartridges = $E0076A

;; Only returns: the routine of the calls and devices that don't exist, and at first that of <etv_timer>, <etv_term> and
;; <swv_vec>.
DoNothing = $E00794

;; Looks for the pattern of <SizeMemory> in a bank.
;; In: a0 = where the pattern is to be, as a distance from the bank's start, d1 = the bank's address, a5 = the return
;;   address
;; Out: zero = set when the pattern is there
TestBank = $E00796

;; Tests whether the memory's size is known from an earlier start.
;; In: a6 = the return address
;; Out: zero = set when it is
TestMemoryMarks = $E007AC

;; The colors at the start: white, red, green, yellow, blue, magenta, cyan, light gray, dark gray, six paler colors, and
;; black. The first 16 words of <Palette>. An STE's digits are 0 to $F, with bit 0 of the level in bit 3.
StartColors = $E007CC

;; The horizontal blanking's interrupt, which nothing uses: it raises the interrupted program's level, so that it
;; doesn't come again.
LineInterrupt = $E007EC

;; The vertical blanking's interrupt: restarts the system if the monitor was changed, has the VDI draw the cursor and
;; the mouse's pointer, changes the colors and the screen for `Setpalette` and `Setscreen`, looks after the floppy
;; drives, runs the queue at <_vblqueue>, and prints the screen after Alt and Help.
BlankInterrupt = $E00802

;; Returns from an exception, and does nothing.
Ignore = $E00916

;; The XBIOS call `Vsync`: waits for the next vertical blanking.
WaitForBlank = $E00918

;; Goes to <etv_critic>'s routine after a disk's error, with the error's code and the drive on the stack.
;; In: a7 = the stack, which after the return address has the code, a word, and the drive, a word
;; Out: d0 = <RETRY>, or an error's code
CallCritic = $E00930

;; <etv_critic>'s routine until the AES has its own: the error stands.
;; Out: d0 = -1
CriticAnswer = $E00936

;; The XBIOS's calls, `trap #14`.
;; In: a7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: d0 = the call's answer
XbiosTrap = $E0093A

;; The BIOS's calls, `trap #13`.
;; In: a7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: d0 = the call's answer
BiosTrap = $E00940

;; Runs a call, with the caller's registers and return address saved where <savptr> says, not on the stack, so that a
;; call's routine can itself make calls. The routine gets 0 in A5.
;; In: a0 = the calls' table: their number, a word, and then their routines' addresses, or a vector's with
;;   <THROUGH_VECTOR>
RunCall = $E00944

;; The BIOS's calls, by their numbers. The disks' three go through vectors.
BiosCalls = $E009A6

;; The XBIOS's calls, by their numbers. There is a call for the numbers 0 and 2 to 39, from TOS 1.02 on for 64, and from
;; TOS 1.04 on for 41.
XbiosCalls = $E009D8

;; The XBIOS call `Supexec`: runs a program's routine, in supervisor mode as every call.
RunInSupervisorMode = $E00ADE

;; The BIOS call `Bconstat`: whether a character device has something to read.
ConsoleStatus = $E00AE4

;; The BIOS call `Bconin`: reads a character from a device, and waits for it.
ConsoleInput = $E00AEA

;; The BIOS call `Bcostat`: whether a character device can take a character.
ConsoleOutputStatus = $E00AF0

;; The BIOS call `Bconout`: writes a character to a device.
ConsoleOutput = $E00AF6

;; The character devices' routines, for <xconstat>, <xconin>, <xcostat> and <xconout>: in each eight, those of the
;; printer, the serial port, the console, the MIDI port, the keyboard (for <xcostat> the keyboard before the MIDI port),
;; the screen without control characters, and two that don't exist.
CharacterRoutines = $E00B06

;; The BIOS call `Drvmap`: which drives there are.
;; Out: d0 = <_drvbits>
GetDrives = $E00B86

;; The BIOS call `Kbshift`: the shift keys that are down, which it can also set.
;; Out: d0 = the keys that were down
GetShiftKeys = $E00B8C

;; The BIOS call `Getmpb`: describes the memory for programs to GEMDOS, as one free block.
GetMemory = $E00B9E

;; The BIOS call `Setexc`: reads an exception's vector, and changes it unless the new one is negative.
;; Out: d0 = the vector that was there
SetException = $E00BCA

;; The BIOS call `Tickcal`.
;; Out: d0 = the milliseconds between two calls of the system timer
GetTick = $E00BE2

;; The XBIOS call `Physbase`.
;; Out: d0 = the address of the screen that is shown
GetShownScreen = $E00BEA

;; The XBIOS call `Logbase`.
;; Out: d0 = the address of the screen that is drawn on
GetScreen = $E00BFE

;; The XBIOS call `Getrez`.
;; Out: d0 = the resolution, as <Resolution>'s
GetResolution = $E00C04

;; The XBIOS call `Setscreen`: changes the screen that is drawn on, the screen that is shown, and the resolution, each
;; unless it is negative. A change of the resolution clears the screen. Up to TOS 1.04, the screen that is shown starts
;; at a multiple of 256, whatever the address says.
SetScreen = $E00C10

;; The XBIOS call `Setpalette`: has the next vertical blanking set all 16 colors.
SetPalette = $E00C5C

;; The XBIOS call `Setcolor`: reads a color, and changes it unless the new one is negative.
;; Out: d0 = the color that was there
SetColor = $E00C64

;; The XBIOS call `Puntaes`: does away with an AES in RAM, and restarts the system without it. An AES in ROM stays, and
;; the call returns.
DiscardAes = $E00C88

;; Where every exception without a routine leads: keeps the processor's state where a debugger can find it, draws as
;; many bombs as the exception's number, and ends the program. A fault from TOS 1.04 on: A5 is always kept as 0.
ReportCrash = $E00CA2

SaveCrash = $E00CA6

;; Draws a row of bombs in the middle of the screen that is shown.
;; In: d1 = their number, less 1, a5 = 0, needed from TOS 1.04 on
DrawBombs = $E00CEE

;; Where the bombs start on the screen, by the resolution.
BombPlaces = $E00D3A

;; The planes, less 1, by the resolution.
BombPlanes = $E00D42

;; The bytes of a line of the screen, by the resolution.
BombLineBytes = $E00D4A

;; Copies a sector a byte at a time, as one of its addresses can be odd.
CopySector = $E00D52

;; Goes to <hdv_init>'s routine, which looks for the floppy drives.
InitializeDrives = $E00D74

;; The programs of the AUTO folder: the path, and in it the name alone.
AutoProgramsName = $E00D7C

AutoProgramNames = $E00D82

;; Runs the programs in the start disk's AUTO folder, in the order of its directory. A first program is made without a
;; file, whose code is <RunAutoPrograms>, as GEMDOS runs programs only for a program.
RunAutoFolder = $E00D90

;; The first program, which runs the AUTO folder's programs one after the other.
RunAutoPrograms = $E00DF4

;; The XBIOS call `Scrdmp`: goes to <scr_dump>'s routine to print the screen.
PrintScreen = $E00E96

;; <scr_dump>'s routine: has <PrintPicture> print the whole screen, as the printer's settings say.
DumpScreen = $E00EA8

;; The screen's columns, and then its lines, by the resolution.
PictureSizes = $E00F2A

;; The printers, by the low three bits of `Setprt`'s settings.
PrinterKinds = $E00F36

;; The bomb that <DrawBombs> draws.
Bomb = $E00F3E

;; Waits until the picture's last line has gone by, so that its timing can change without harm.
;; In: a6 = the return address
WaitForLine = $E00F5E

;; Looks through the memory for programs that stay after a reset, at each 512 bytes from <phystop> down to
;; <ResidentsEnd>, and runs them: each has <RESIDENT_VALID> and its own address first, and words that add up to
;; <RESIDENT_CHECKSUM>.
RunResidentPrograms = $E00F9A

;; The XBIOS call `Gettime`: reads the clock chip, or the keyboard's clock on a machine without one.
;; Out: d0 = the date and the time, as GEMDOS keeps them
GetTime = $E00FDA

;; The XBIOS call `Settime`: sets the clock chip, or the keyboard's clock on a machine without one.
SetTime = $E00FE8

;; Copies the ROM's header to memory, where <_sysbase> points while the AUTO folder's programs run. The copy starts with
;; a branch to a jump before it, and has the date also in the place of the country's configuration.
CopyHeader = $E00FFE

;; The instructions that <CopyHeader> puts around the header's copy.
HeaderJump = $E01032

;; The XBIOS call `Blitmode`: whether the VDI uses the blitter, and whether there is one.
;; Out: d0 = bit 0 set when the blitter was in use, and bit 1 when there is one
SetBlitter = $E0103A

;; Looks for the blitter.
;; Out: d0 = 2 when there is one, or 0
FindBlitter = $E01062

;; Finds out whether there is a drive, by moving its head to track 0.
;; In: a7 = the stack, which after the return address has `FloppyFrame`'s arguments, of which only the drive matters
;; Out: d0 = 0, or the error's code
ResetDrive = $E0108C

;; The XBIOS call `Floprd`, which reads sectors of one track.
;; In: a7 = the stack, which after the return address has `FloppyFrame`'s arguments
;; Out: d0 = 0, or the error's code
ReadFloppy = $E010D4

;; Makes an error's code of the floppy controller's status. A fault of TOS 1.00: the test for a check error is the wrong
;; way round, so <ERROR_CHECK> stands for the other errors, and a check error gives <UsualError>.
;; In: d0 = the status
;; Out: FloppyError = the code
;; Out: d1 = the code
SetFloppyError = $E01190

;; The XBIOS call `Flopwr`, which writes sectors of one track.
;; In: a7 = the stack, which after the return address has `FloppyFrame`'s arguments
;; Out: d0 = 0, or the error's code
WriteFloppy = $E011B2

;; The XBIOS call `Flopfmt`, which formats a track and reads its sectors back. A fault: with a wrong magic number it
;; ends the call without having begun it. The DMA chip's modes go to where the caller's A6 points, and the caller gets
;; the error of the call before, and the registers that <FloppyRegisters> still has from it.
;; In: a7 = the stack, which after the return address has `FloppyFrame`'s arguments
;; Out: d0 = 0, or the error's code. With 0 or <ERROR_BAD_SECTORS>, <FloppyFrame::BUFFER>'s words are the numbers of the
;;   bad sectors, and a 0.
FormatFloppy = $E0127A

;; Makes a track's bytes in the buffer, with everything between the sectors, and has the floppy controller write them.
;; Out: zero = set after no error
WriteTrack = $E012F0

;; Writes a byte several times.
;; In: d0 = the byte, d1 = how many, less 1, a2 = where
;; Out: a2 = the address after the last
FillBytes = $E0143C

;; The XBIOS call `Flopver`, which reads sectors and lists the bad ones.
;; In: a7 = the stack, which after the return address has `FloppyFrame`'s arguments
;; Out: d0 = 0, also with bad sectors, whose numbers and a 0 are then <FloppyFrame::BUFFER>'s words; or the error's code
;;   if the track wasn't found
VerifyFloppy = $E01444

;; Reads the call's sectors into the memory after the list of the bad ones.
ReadBack = $E01460

;; Watches the floppy drives while nothing is read, at each vertical blanking: it looks at the write protection of a
;; drive every eighth time, and deselects the drives once the motor has stopped.
WatchDrives = $E01528

;; Begins a call of the floppy driver: keeps the registers, takes the arguments, and moves the head to track 0 if the
;; drive's track isn't known.
;; In: d0 = the code for an error that nothing better is known of, a7 = the stack, which after two return addresses has
;;   `FloppyFrame`'s arguments
;; Out: a1 = the address of the drive's `DriveState`, a5 = 0, a6 = <DmaMode>'s address
StartFloppy = $E015A4

;; Ends a call of the floppy driver that failed.
;; Out: d0 = the error's code
EndWithError = $E01624

;; Ends a call of the floppy driver that went well. A last move to the track that the head is on already has the motor
;; stop after a while.
;; Out: d0 = 0
EndFloppy = $E01632

;; Moves the head to the call's track, without looking whether it is the right one.
;; Out: zero = clear if the drive doesn't answer
SeekWithoutCheck = $E01678

;; Moves the head, without looking whether it is the right track.
;; In: d7 = the track
;; Out: zero = clear if the drive doesn't answer
SeekTrack = $E0167E

;; Moves the head to the call's track by way of track 0 and <RESEEK_TRACK>, for when the head isn't where it should be.
;; Out: zero = clear if it failed
ReseekTrack = $E01696

;; Moves the head to the call's track, and sees by a sector's header that it is there.
;; Out: zero = clear if it failed
GoToTrack = $E016CA

;; Moves the head to track 0.
;; Out: zero = clear if it failed
GoToTrack0 = $E016F0

;; Runs a command that moves the head, at the drive's step rate, and waits for its end.
;; In: d6 = the command, a1 = the drive's `DriveState`
;; Out: d7 = the floppy controller's status, d6 = 0, or 1 if the drive didn't answer, zero = set if it did
RunFdcCommand = $E01706

;; Stops the floppy controller's command.
;; Out: d7 = the status
StopFdc = $E0175A

;; Selects the call's drive and side, and gives the floppy controller the head's track and the call's sector, and the
;; DMA chip the address.
SelectDrive = $E01774

;; Gives the floppy controller the call's sector, and the DMA chip the address.
SetSectorAndAddress = $E0179C

;; Sets port A's <DRIVE_LINES>, and leaves its other lines as they are.
;; In: d0 = the lines
;; Out: d2 = port A's value before
SetDriveLines = $E017BA

;; Writes a command to the floppy controller.
;; In: d6 = the command
WriteCommand = $E017E0

;; Writes to the floppy controller's or the DMA chip's register that <DmaMode> has selected.
;; In: d7 = the value
WriteFdc = $E017EA

;; Reads the register that <DmaMode> has selected.
;; Out: d7 = the value
ReadFdc = $E017F4

;; Reads the register that <DmaMode> has selected, the status in every place that calls this.
;; Out: d0 = the value
ReadStatus = $E017FE

;; Waits a moment, as the floppy controller needs between two uses.
;; Keeps: d7
WaitForFdc = $E01806

;; Has the only drive stand for both: when a call is for the drive that it doesn't stand for now, <etv_critic>'s routine
;; gets <ERROR_OTHER_DISK>, to ask for the other disk. The call's drive then becomes A.
;; In: a7 = the stack, which after two return addresses has `FloppyFrame`'s arguments
ChooseDisk = $E01818

;; Notes for the call's drive whether its disk may have been changed.
;; In: d0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>, a5 = 0
MarkDisk = $E0185A

;; The XBIOS call `Floprate`: the step rate of a drive, which it changes unless the new one is -1.
;; Out: d0 = the rate that was there, in the floppy controller's code
SetStepRate = $E0186A

;; <hdv_init>'s routine: counts the drives that are there, and adds both A and B to <_drvbits> if there is one.
FindDrives = $E01892

;; The XBIOS call 11, which has no debugger to talk to.
;; Out: d0 = 0
GetDebugMessage = $E0190A

;; <hdv_bpb>'s routine, for the BIOS call `Getbpb`: reads a disk's boot sector and works out the disk's parameters. The
;; disk then counts as unchanged, or as maybe changed when it is write protected.
;; Out: d0 = the address of the drive's `Bpb`, or 0 after an error or for a disk that has none
GetDiskParameters = $E01914

;; <hdv_mediach>'s routine, for the BIOS call `Mediach`: whether a disk may have been changed since it was last looked
;; at. A drive that was used a moment ago can't have another disk yet.
;; Out: d0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>, or an error's code. 0 and <MAYBE_CHANGED> are only words: the high
;;   word is what the time since the drive's last use left there
CheckMediaChange = $E01AC4

;; Finds out for certain whether a disk that may have been changed was: by the serial number in its boot sector.
;; Out: d0 = 0, <SURELY_CHANGED> or an error's code
CheckDisk = $E01B2E

;; <hdv_rw>'s routine, for the BIOS call `Rwabs`: reads or writes sectors by their numbers. A buffer at address 0 only
;; marks the disk's state.
;; Out: d0 = 0, or an error's code
TransferDisk = $E01BFC

;; Reads or writes sectors by their numbers: as many as are left on one side of a track at once, or one at a time
;; through <DiskBuffer> when the buffer's address is odd, as the DMA chip only has even ones.
;; Out: d0 = 0, or an error's code
TransferSectors = $E01C84

;; The XBIOS call `Random`: a random number of 24 bits. The first comes from the time since the start.
;; Out: d0 = the number
GetRandomNumber = $E01E4E

;; <hdv_boot>'s routine: reads the first sector of the disk in drive A, or up to TOS 1.02 in the drive <_bootdev>, if
;; that is A or B, and finds out whether it can be started.
;; Out: d0 = 0 for a sector that can be, <BOOT_NO_DRIVE>, <BOOT_NOT_READY>, <BOOT_UNREADABLE> or <BOOT_NOT_A_PROGRAM>
LoadBootSector = $E01E9E

;; The XBIOS call `Protobt`: makes a boot sector in the caller's buffer, or changes parts of the one that is there.
MakeBootSector = $E01F1A

;; Adds up words.
;; Out: d0 = the sum
SumWords = $E02006

;; Reads a word that has its low byte first, as a boot sector's parameters have.
;; Out: d0 = the word
ReadIntelWord = $E02036

;; Asks <prv_lsto>'s routine whether the printer is ready, for <PrintPicture>.
;; Out: d0 = -1 when it is, or 0
GetPrinterStatus = $E0205C

;; Gives a byte to <prv_lst>'s routine for the printer, for <PrintPicture>. The byte is on the stack twice: for that
;; routine, and for the one that a program may have put before it.
;; Out: d0 = 0 when the printer didn't answer
PrintCharacter = $E0206E

;; Asks <prv_auxo>'s routine whether the serial port can take a byte, for <PrintPicture>.
;; Out: d0 = -1 when it can, or 0
GetSerialStatus = $E0208A

;; Gives a byte to <prv_aux>'s routine for the serial port, for <PrintPicture>.
SendCharacter = $E0209C

;; Clears memory, 256 bytes at a time but for the ends.
;; Uses: d0-d2, a0-a2
ClearMemory = $E020B8

;; Sets GEMDOS's date and time by the clock chip.
;; Out: up to TOS 2.05, d0 = 0, or -1 when there is no clock chip; carry = clear. In TOS 2.06, d0 = 0 and carry = clear
;;   with a chip; without one carry = set and zero = clear, and D0 means nothing
ReadClockAtStart = $E02124

;; Looks for the clock chip: its alarm's registers keep what is written.
;; Out: a0 = <ClockChip>'s address, carry = set when there is none
FindClock = $E02148

;; Reads the clock chip. The digits are read again until two readings are the same.
;; Out: d0 = the date and the time, or -1 when there is no clock chip
ReadClock = $E0219A

;; Reads the clock chip's 13 digits, the seconds' first.
;; In: a0 = <ClockChip>'s address, a1 = where they go, the year's first
;; Keeps: a0, a1
ReadDigits = $E0223C

;; What <ReadClock> says when there is no clock chip.
;; Out: d0 = -1
NoTime = $E02254

;; Sets the clock chip.
;; Out: d0 = 0, or -1 when there is no clock chip
WriteClock = $E02258

;; The XBIOS call `Prtblk`: prints a picture, or with <PrintJob::LINES> 0 a text of <PrintJob::COLUMNS> characters.
;; Setting <_prt_cnt> to another value than 1 ends it, as Alt and Help do.
;; Out: d0 = 0, or -1 when something in the call makes no sense or the printer doesn't answer
PrintPicture = $E02334

;; Sends a byte to the printer or to the serial port, as <ToPrinterPort> says.
;; Out: d0 = 0, or -1 when the printer didn't answer
SendToPrinter = $E032BC

;; Sends a text to the printer, up to <PRINTER_TEXT_END>.
;; Out: d0 = 0, or -1 when the printer didn't answer
SendText = $E03308

;; <TimeRoutine>'s routine: takes the keyboard's report of its clock, and makes GEMDOS's date and time of it. The year
;; is counted from 80, so that 00 becomes 2028.
TakeTime = $E03336

;; Asks the keyboard for its clock, and waits for the answer: for a second, or up to TOS 1.02 for ever.
;; Out: d0 = the date and the time, or from TOS 1.04 on 0 when there was no answer
GetKeyboardTime = $E03380

;; Sets the keyboard's clock. A fault: from 2000 to 2059 the year's first digit is over 9, and the keyboard keeps the
;; year that it had.
SetKeyboardTime = $E033AA

;; Puts a number's two digits before the last ones.
;; In: d0 = the number, a0 = the address after its place
;; Out: a0 = the place
PutDigits = $E03418

;; Makes a number of two digits.
;; In: a0 = their address
;; Out: d0 = the number, a0 = the next address
TakeDigits = $E0342C

;; Whether the MIDI port can take a byte. The BIOS's table has this routine as the keyboard's, and the keyboard's as the
;; MIDI port's.
;; Out: d0 = -1 when it can, or 0
MidiOutputStatus = $E03442

;; `Bconout` for the MIDI port.
MidiOutput = $E03452

;; Sends a byte to the MIDI port, once it can take one.
;; In: d1 = the byte, a5 = 0
SendMidiByte = $E03456

;; The XBIOS call `Midiws`: sends bytes to the MIDI port.
WriteMidi = $E0346A

;; `Bconstat` for the MIDI port.
;; Out: d0 = -1 when a byte is there, or 0
MidiStatus = $E0347E

;; `Bconin` for the MIDI port: waits for a byte.
;; Out: d0 = the byte in the low eight bits, with all others set
MidiInput = $E03498

;; `Bconout` for the printer: sends a byte, and waits up to 30 s for the printer to take it. A printer that didn't
;; answer isn't asked again until five seconds have passed without a try. The bytes for a printer on the serial port are
;; meant to go there, but the bit is looked for in the high byte of <PrinterSettings>, where `Setprt`'s bit 12 is, and
;; not its bit 4.
;; Out: d0 = -1, or 0 when the printer didn't answer; nothing certain when the byte went to the serial port
PrinterOutput = $E034CE

;; Takes the printer's strobe line high, which is its rest.
RaiseStrobe = $E0353E

;; Takes the printer's strobe line low.
LowerStrobe = $E03544

;; `Bconin` for the printer: reads a byte from its port, for something that can send there.
;; Out: d0 = the byte
PrinterInput = $E0354A

;; `Bcostat` for the printer: whether it isn't busy.
;; Out: d0 = -1 when it can take a byte, or 0
PrinterStatus = $E0356A

;; `Bconstat` for the serial port.
;; Out: d0 = -1 when a byte is there, or 0
SerialStatus = $E0357E

;; `Bconin` for the serial port: waits for a byte. When the other side was asked to wait and the queue has become short
;; enough, it is told to go on.
;; Out: d0 = the byte
SerialInput = $E03596

;; `Bcostat` for the serial port.
;; Out: d0 = -1 when the queue has room, or 0
SerialOutputStatus = $E035E0

;; `Bconout` for the serial port: puts a byte in the queue, waiting for room, and starts the sender if it is idle.
SerialOutput = $E035FA

;; Has <SendNext> give the serial sender a byte, if it has none.
StartSender = $E03608

;; Whether the keyboard can take a byte.
;; Out: d0 = -1 when it can, or 0
KeyboardOutputStatus = $E03622

;; `Bconout` for the keyboard: sends a byte to its processor.
KeyboardOutput = $E03634

;; Sends a byte to the keyboard's processor, once the line can take one, and from TOS 1.02 on after a pause that gives
;; the processor time.
;; In: d1 = the byte
;; Uses: d2, a1
SendKeyboardByte = $E03638

;; The XBIOS call `Ikbdws`: sends bytes to the keyboard's processor.
WriteKeyboard = $E03658

;; Sends bytes to the keyboard's processor.
;; In: d3 = their number, less 1, a2 = their address
SendKeyboardBytes = $E03662

;; `Bconstat` for the console: whether a key waits.
;; Out: d0 = -1 when one does, or 0
ConsoleInputStatus = $E0366C

;; `Bconin` for the console: waits for a key.
;; Out: d0 = the key: its character in the low byte, its number in the high word's low byte, and with bit 3 of <conterm>
;;   the shift keys in the high byte
GetKey = $E03682

;; `Bcostat` for the screen, which can always take a character.
;; Out: d0 = -1
AlwaysReady = $E036B8

;; Starts the MFP with its timers, the serial port, the keyboard's and the MIDI port's lines, and all that belongs to
;; them.
SetUpPorts = $E036BC

;; The keyboard's reports that nothing wants end here.
NoReport = $E03814

;; Copies bytes.
;; In: a1 = where from, a0 = where to, d0 = how many, less 1
;; Out: a0, a1 = the addresses after them
CopyBytes = $E03816

;; What <KeyQueue> starts as.
KeyboardStart = $E0381E

;; What <Midi> starts as.
MidiStart = $E0382C

;; What <Serial> starts as. <XON> and <XOFF> are in use.
SerialPortStart = $E0383A

;; The serial port's interrupts, from <SEND_ERROR_INTERRUPT> on.
SerialRoutines = $E0385C

;; Stops one of the MFP's timers, and starts it anew. Its interrupt is off then.
;; In: d0 = the timer, 0 for A to 3 for D, d1 = its control register's bits, d2 = its count
;; Keeps: d0-d4, a0-a3
SetTimer = $E0386C

;; Clears a timer's bits in one of the MFP's registers.
;; In: d0 = the timer, a0 = <Mfp>'s address, a2 = a table of the bits to keep, a3 = a table of registers
;; Out: a3 = the register's address
;; Uses: d3, a2
ClearTimerBits = $E038DE

;; Finds a timer's register.
;; In: d0 = the timer, a0 = <Mfp>'s address, a2 = a table of bits, a3 = a table of registers
;; Out: a3 = the register's address, a2 = the address of the timer's bits
;; Uses: d3
FindTimerRegister = $E038E6

;; The registers that allow the timers' interrupts.
TimerEnables = $E038F4

;; The registers that have the timers' waiting interrupts.
TimerPendings = $E038F8

;; The registers that have the timers' interrupts in service.
TimerServices = $E038FC

;; The registers that let the timers' interrupts through.
TimerMasks = $E03900

;; Every bit but the timer's, in those registers.
TimerInterruptBits = $E03904

;; The timers' control registers.
TimerControls = $E03908

;; The bits of those that aren't the timer's.
TimerControlBits = $E0390C

;; The registers with the timers' counts.
TimerCounts = $E03910

;; The XBIOS call `Mfpint`: sets the routine of one of the MFP's interrupts, and allows it.
SetMfpInterrupt = $E03914

;; Sets the routine of one of the MFP's interrupts, and allows it.
;; In: d0 = the interrupt, 0 to 15, a2 = the routine
;; Keeps: d0-d2, a0-a2
SetInterrupt = $E03922

;; The XBIOS call `Jdisint`: turns one of the MFP's interrupts off.
DisableMfpInterrupt = $E0393E

;; Turns one of the MFP's interrupts off.
;; In: d0 = the interrupt, 0 to 15
;; Keeps: d0, d1, a0, a1
DisableInterrupt = $E03948

;; The XBIOS call `Jenabint`: allows one of the MFP's interrupts.
EnableMfpInterrupt = $E03978

;; Allows one of the MFP's interrupts.
;; In: d0 = the interrupt, 0 to 15
;; Keeps: d0, d1, a0, a1
EnableInterrupt = $E03982

;; Finds an interrupt's bit in one of the MFP's pairs of registers.
;; In: d0 = the interrupt, a1 = the register of group A
;; Out: d1 = the bit, a1 = the register
FindInterruptBit = $E039A2

;; The interrupt of a byte that the serial port has received: puts it in the queue. The other side is asked to wait when
;; the queue becomes too long.
TakeSerialByte = $E039B2

;; The interrupt of the serial sender that can take a byte.
ContinueSending = $E03A50

;; The interrupt of the serial port's line CTS, by which the other side says whether it can take bytes. The next
;; interrupt is to come at the line's other edge.
TakeClearToSend = $E03A6A

;; The interrupt of a byte that came in wrong: keeps the status, and drops the byte.
TakeReceiveError = $E03AB6

;; The interrupt of an error of the serial sender: keeps the status.
TakeSendError = $E03AD8

;; Gives the serial sender the next byte, if there is one and the other side doesn't ask to wait.
;; In: a2 = <Mfp>'s address
;; Uses: d0, d1, a0, a1
SendNext = $E03AF2

;; Puts a byte in a queue, and waits for room.
;; In: d0 = the byte, a0 = the `SerialBuffer`
;; Uses: d1, a1
PutByte = $E03B34

;; Takes the next byte of a queue, and waits for one.
;; In: a0 = the `SerialBuffer`
;; Out: d0 = the byte
;; Uses: d1, a1
TakeByte = $E03B54

;; Sets the serial port's line RTS to say that the computer can take bytes.
RaiseRequest = $E03B76

;; Sets the serial port's line RTS to say that the other side must wait.
LowerRequest = $E03B94

;; Goes on by one place in a queue.
;; In: d1 = the place, a0 = the `SerialBuffer`
;; Out: d1 = the next
NextPlace = $E03BB2

;; The XBIOS call `Iorec`: finds a device's queues.
;; Out: d0 = the address of the `SerialBuffer`
GetQueue = $E03BBE

;; The queues of the serial port, of the keyboard and of the MIDI port.
Queues = $E03BCA

;; The XBIOS call `Rsconf`: sets the serial port's speed, its flow control and the MFP's registers, but for negative
;; arguments; in TOS 1.04, only -1 is one for the flow control. From TOS 1.04 on, a speed of -2 only asks for the speed.
;;
;; For the flow control, both kinds at once make <XON> and <XOFF> alone, but not in TOS 1.00, which takes every value as
;; it is. In TOS 1.04, RTS and CTS alone become none, a fault, so nothing can turn them on. From TOS 1.06 on they work,
;; and negative values and those above 3 change nothing.
;; Out: d0 = the MFP's registers before, from <MfpRegister::SERIAL_CONTROL> on, or from TOS 1.04 on the speed for -2
SetSerialPort = $E03BD6

;; Timer D's control bits, by the speeds of `Rsconf`, which are meant to be 19200 to 50 bits a second. A fault: the last
;; two have the timer count at a tenth of its clock and not a 16th, so that 75 and 50 are really 120 and 80.
SpeedControls = $E03C80

;; Timer D's counts for them.
SpeedCounts = $E03C90

;; The interrupt that the keyboard's and the MIDI port's lines share: has both looked at until neither has anything.
TakeInput = $E03CA0

;; <MidiSystem>'s routine: takes a byte from the MIDI port, if there is one.
LookAtMidi = $E03CC6

;; <KeyboardSystem>'s routine: takes a byte from the keyboard, if there is one.
LookAtKeyboard = $E03CD4

;; Takes a byte from a line, and goes to the line's error routine if one was lost.
;; In: a0 = the line's queue, a1 = the address of its chip, a2 = its error routine, a5 = 0
LookAtLine = $E03CE2

;; The routine for a lost byte that does nothing.
NoErrorRoutine = $E03D08

;; Takes a byte from the keyboard's or the MIDI port's line.
;; In: a0 = the line's queue, a1 = the address of its chip, a5 = 0
TakeLineByte = $E03D0A

;; The kinds of the reports, from <STATUS_REPORT> on.
ReportKinds = $E03D6A

;; Their lengths, without the first byte.
ReportLengths = $E03D74

;; Puts a byte in the report that it belongs to, and goes to the report's routine after the last. A fault: the entry in
;; <Reports> of the report of both joysticks ends a byte too soon, so that its two bytes go to the places of the first
;; byte and joystick 0.
;; In: d0 = the byte, a5 = 0
TakeReportByte = $E03D7E

;; The kinds of reports, from 1 on, each as `ReportBytes` describes: the report, its end, and the address that has its
;; routine.
Reports = $E03DCE

;; Takes the byte of a report of one joystick, which goes to that joystick's place.
;; In: d0 = the byte, a5 = 0
TakeJoystickByte = $E03E0A

;; Takes a key's number from the keyboard: 1 to $72 as a key goes down, and with bit 7 set as it goes up.
;; In: d0 = the number, a0 = <KeyQueue>'s address, a5 = 0
TakeKey = $E03E24

;; Clicks, and makes a character of a key, or a mouse movement. The timer comes here too, to repeat a key.
;; In: d0 = the key's number, a0 = <KeyQueue>'s address, a5 = 0
MakeKey = $E03EFC

;; Only returns: the end of <MakeKey>, and of keys that put nothing in the queue.
KeyDone = $E04116

;; <kcl_hook>'s routine: plays the sound of a key.
;; In: a5 = 0
;; Keeps: d0-d7, a0-a6
ClickKey = $E04118

;; Goes to <MidiRoutine>'s routine with a byte from the MIDI port.
;; In: d0 = the byte, a0 = <Midi>'s address, a5 = 0
PassMidiByte = $E04128

;; <MidiRoutine>'s routine: puts the byte in the MIDI port's queue. A byte that finds no room is lost.
;; In: d0 = the byte, a0 = <Midi>'s address
TakeMidiByte = $E0412E

;; Makes a mouse's button of Home or Insert with Alt.
;; In: d1 = the key's number, a5 = 0, with a0's value on the stack
PressButton = $E04156

;; Reports a movement of the mouse that comes from the keys.
;; In: d1 = the movement across, d2 = the movement down, a5 = 0, with a0's value on the stack
MoveMouse = $E04174

;; The keys that are the mouse's buttons with Alt.
ButtonKeys = $E0419A

;; Clears the whole memory and restarts, as after power-on: Control, Alt, the right Shift key and Delete. The code goes
;; to address 8 to run, as it clears all that is behind it, and then a bus error ends it.
ClearMachine = $E0419E

;; The part that <ClearMachine> copies: clears from its own end on.
ClearAll = $E041BA

;; In <ClearAll>'s copy, the memory from here on is cleared.
ClearedFrom = $E041E6

;; The XBIOS call `Giaccess`: reads or writes one of the sound chip's registers.
;; Out: d0 = the register's value
AccessSound = $E041E8

;; Reads or writes one of the sound chip's registers.
;; In: d1 = the register, with <SOUND_WRITES> to write it, d0 = the value to write
;; Out: d0 = the register's value
;; Keeps: d1, d2, a0
AccessSoundChip = $E041F0

;; Sets the serial port's line <DTR> to say that the computer is there.
RaiseTerminalReady = $E0421C

;; The XBIOS call `Ongibit`: sets bits of port A.
SetPortBits = $E04220

;; Sets bits of port A.
;; In: d2 = the bits
;; Keeps: d0-d2
SetPortA = $E04226

;; The XBIOS call `Offgibit`: clears bits of port A.
ClearPortBits = $E04246

;; Clears bits of port A.
;; In: d2 = the bits to keep
;; Keeps: d0-d2
ClearPortA = $E0424C

;; The XBIOS call `Initmous`: sets how the keyboard reports the mouse, and the routine for its reports.
;; Out: d0 = -1, or 0 for a mode that doesn't exist
SetMouse = $E0426C

;; Puts what all modes have in the keyboard's commands: two numbers for the movement, where the top is, and what the
;; buttons do.
;; In: a3 = the `MouseSettings`, a2 = the place
;; Out: a2 = the next place
PutMouseSettings = $E0431C

;; The XBIOS call `Xbtimer`: sets one of the MFP's timers, and the routine of its interrupt unless that is negative.
SetMfpTimer = $E04336

;; The timers' interrupts.
TimerInterrupts = $E0436C

;; The XBIOS call `Keytbl`: sets the keys' tables, each unless it is negative.
;; Out: d0 = <Keys>'s address
SetKeyTables = $E04370

;; The XBIOS call `Bioskeys`: goes back to the ROM's tables.
ResetKeyTables = $E0439C

;; The XBIOS call `Dosound`: has the system timer play a sound list, unless the address is negative.
;; Out: d0 = the address of what was playing, or 0
PlaySound = $E043B6

;; The XBIOS call `Setprt`: sets the printer's settings, unless the new ones are negative.
;; Out: d0 = the settings before
SetPrinter = $E043CA

;; The XBIOS call `Kbrate`: sets how the keys repeat: the delay, and then the rate. A negative delay leaves both, and a
;; negative rate only the rate.
;; Out: d0 = <RepeatDelay> in the high byte, and <RepeatRate> in the low one, as they were
SetKeyRepeat = $E043DC

;; The XBIOS call `Kbdvbase`: finds the addresses of the keyboard's and the MIDI port's routines.
;; Out: d0 = <MidiRoutine>'s address, the first of nine
GetKeyboardRoutines = $E043FE

;; Timer C's interrupt, 200 times a second: counts, and at every fourth time goes on with the sound list and the keys'
;; repeat, and calls <etv_timer>'s routine.
SystemTimer = $E04406

;; Goes on with the sound list. The commands are a register's number and its value, or one of <SOUND_SET>, <SOUND_SWEEP>
;; and <SOUND_WAIT>.
;; In: a5 = 0
;; Keeps: d0, d1, a0
GoOnWithSound = $E04468

;; Rings the bell through <bell_hook>, unless <conterm> says no.
RingBell = $E044F2

;; <bell_hook>'s routine: plays the bell's sound.
;; In: a5 = 0
;; Keeps: d0-d7, a0-a6
PlayBell = $E04504

;; Whether a device has something to read, typed ahead or not.
;; Out: d0 = -1 when it has, or else 0
HasInput = $E04514

;; The GEMDOS call `Cconis`: whether the standard input has a character.
;; Out: d0 = -1 when it has, or else 0
HasStandardInput = $E0454A

;; The GEMDOS call `Cconos`: whether the standard output can take a character.
;; Out: d0 = -1 when it can, or else 0
CanWriteOutput = $E04564

;; The GEMDOS call `Cprnos`: whether the printer can take a character.
;; Out: d0 = -1 when it can, or else 0
CanPrint = $E04588

;; The GEMDOS call `Cauxis`: whether the serial port has a character.
;; Out: d0 = -1 when it has, or else 0
HasSerialInput = $E045AC

;; The GEMDOS call `Cauxos`: whether the serial port can take a character.
;; Out: d0 = -1 when it can, or else 0
CanWriteSerial = $E045C8

;; Takes what has come from a device, at most <KEYS_AT_ONCE> characters up to TOS 1.04, and acts on the control
;; characters: Control-C ends the program, Control-S holds the output until Control-Q, and Control-X forgets what was
;; typed ahead. The first three keys aren't kept for the program; Control-X itself is, and so are all others. More
;; characters are taken while the output is held. The printer has no input. Up to TOS 1.04 it is never
;; asked, so a program that waits for it waits for ever; later it is asked only when a program waits.
WatchKeys = $E045EC

;; Forgets the characters typed ahead at a device.
ForgetKeys = $E0469C

;; Keeps a character that was typed ahead, or rings the bell when there is no more room.
KeepTyped = $E046E0

;; Writes a character to a device, and keeps track of the cursor's column.
WriteCharacter = $E04794

;; The GEMDOS call `Cconout`: writes a character to the standard output.
WriteOutput = $E0481E

;; Writes a character to a device, and a tabulator as the blanks up to the next column that divides by eight.
WriteExpanded = $E04842

;; Writes a character that was typed: a control character as `^` and a letter.
EchoCharacter = $E04892

;; The GEMDOS call `Cauxout`: writes a character to the serial port.
WriteSerial = $E048E0

;; The GEMDOS call `Cprnout`: writes a character to the printer.
;; Out: d0 = 0 when the printer didn't take it
WritePrinter = $E04908

;; Reads a character from a device: the first typed ahead, or the next from the BIOS.
;; Out: d0 = the character, with the key's number in the upper word
TakeCharacter = $E04930

;; The GEMDOS call `Crawcin`: reads a character from the standard input, and neither shows it nor acts on it.
;; Out: d0 = the character, with the key's number in the upper word
ReadRaw = $E049DE

;; Reads a character from a device and writes it there too.
;; Out: d0 = the character, with the key's number in the upper word
ReadAndShow = $E049FA

;; The GEMDOS call `Cconin`: reads a character from the standard input and shows it.
;; Out: d0 = the character, with the key's number in the upper word
ReadInput = $E04A32

;; The GEMDOS call `Cnecin`: reads a character from the standard input, acts on the control characters, and doesn't show
;; it.
;; Out: d0 = the character, with the key's number in the upper word
ReadUnseen = $E04A4C

;; The GEMDOS call `Cauxin`: reads a character from the serial port.
;; Out: d0 = the character
ReadSerial = $E04A84

;; The GEMDOS call `Crawio`: with <RAW_INPUT> reads a character that is there, or else writes the character.
;; Out: d0 = with <RAW_INPUT> the character, or 0 when there was none
ReadOrWriteRaw = $E04AA8

;; The GEMDOS call `Cconws`: writes a text to the standard output.
WriteLine = $E04B08

;; Writes a text to a device, up to its 0.
WriteText = $E04B28

;; Goes to a new line, and to the column that the input started in.
StartLineAgain = $E04B56

;; Takes back the last character of the line, and wipes it from the screen: a tabulator or a control character is more
;; than one column wide, so the rest of the line gives the column to go back to.
;; Out: d0 = the characters that are left
RemoveCharacter = $E04B9C

;; The GEMDOS call `Cconrs`: reads a line from the standard input, which can be corrected while it is typed.
ReadLine = $E04C38

;; Reads a line from a device, up to Return or to as many characters as there is room for.
;; Out: d0 = the number of characters
EditLine = $E04C74

;; Finds a directory's record that can be spared, and takes it out of the tree of its disk.
;; Out: d0 = the address of the record, or 0
TakeUnusedDirectory = $E04D8E

;; Looks in a directory and those after it for one without known directories in it and without open files that isn't a
;; program's current one, isn't a root, and hasn't been used in this call.
;; In: a7 = the stack, with the return address and the first directory
;; Out: d0 = the address of the record, or 0
FindUnusedDirectory = $E04E0E

;; Makes the records of a disk, its root directory and the two files for the root directory and the table.
;; Out: d0 = the address of the `Disk`
MakeDisk = $E04EA0

;; Makes the records of a disk with the parameters that the BIOS has read from it.
;; Out: d0 = 0
AddDisk = $E04EF0

;; Writes a buffer that was changed, and with it all changed ones of the same drive and kind; from TOS 2.05 on, all
;; changed ones of the drive that are in the same list, also when the buffer itself hasn't changed. A sector of the
;; table goes to both tables; from TOS 2.06 on only to one, if the disk has no other.
;; In: a7 = the stack, with the return address and the buffer
WriteBuffer = $E05120

;; Reads or writes a file's sectors without the buffers. Buffers that have any of these sectors are written before, and
;; then are empty.
TransferDirectly = $E05236

;; Finds a disk's sector in the buffers, or reads it into the one that has been unused longest.
;; Out: d0 = the address of the sector's bytes
GetSector = $E052E0

;; Gets a sector of the file allocation table, and keeps in <TableSector> and the variables with it which one that was.
;; Out: d0 = the address of the sector's bytes
GetTableSector = $E05498

;; Changes a cluster's entry in the file allocation table.
SetNextCluster = $E054F6

;; Reads a cluster's entry in the file allocation table. After a cluster of a root directory comes simply the next one.
;; Out: d0 = the file's next cluster, 0 for a free cluster, or after the last a negative number: <LAST_CLUSTER>, or what
;;   else the table has from $FF0 or $FFF0 on
GetNextCluster = $E056CE

;; Moves a file's place to the start of its next cluster, and gives the file one more when it has none.
;; Out: d0 = 0, or -1 when there is no next cluster
GoToNextCluster = $E05886

;; Looks through a table with 16 bits for a cluster, whole sectors at a time: for the first free cluster, or to count
;; the free ones.
;; Out: d0 = the first free cluster, or 0; or the number of free ones
SearchWordTable = $E0598E

;; Moves a file's place on, and the file's end with it.
MovePlace = $E05A3A

;; Reads or writes a file from its place on. What doesn't fill a sector goes through a buffer, and whole sectors
;; directly: first those up to the end of the place's cluster, then all clusters, those that follow each other on the
;; disk with one call of the BIOS, and then the sectors of the last cluster.
;; Out: d0 = the number of bytes, or with `Frame::MEMORY` 0 the address of the bytes in the buffer, or 0 when there are
;;   none
TransferBytes = $E05A7C

;; Sees that a drive's disk has been read, and that the program has a current directory on it.
;; Out: d0 = the drive, or an error
UseDrive = $E05E4E

;; The GEMDOS call `Dfree`: how much of a disk is free.
;; Out: d0 = 0, or -1 when there is no such drive
GetFreeSpace = $E05F34

;; Gives a new program its parent's current directory on a drive.
InheritDirectory = $E05FE4

;; Makes the record of a directory from its entry, unless there is one.
;; Out: d0 = the address of the record
KnowDirectory = $E0601C

;; Looks for a name in a directory, from an entry on. With the long -1 at `Frame::PLACE` it is a directory that is
;; looked for, from the first entry on, and its record is made if it is there.
;; Out: d0 = the address of the entry, or of the directory's record, or 0. The place after the entry is where
;;   `Frame::PLACE` says, unless -1 is there.
FindEntry = $E060EC

;; Finds the directory that a path starts from: a drive before it, and the root for a backslash or else the current
;; directory.
;; Out: d0 = the address of the directory, or 0 for a bad drive. The long that `Frame::PATH` points to, the path's
;;   address, goes on to its rest, but not for a bad drive.
GetPathStart = $E06220

;; Goes along a path, from directory to directory.
;; Out: d0 = the address of the last directory, or 0. `Frame::REST` gets the address of what is left of the path,
;;   without `Frame::TO_END` the file's name; but nothing for a bad drive or a pattern among the directories.
FindDirectory = $E062BC

;; The GEMDOS call `Dsetpath`: changes the program's current directory on a drive. A fault: a drive in the path is taken
;; off before the directory is looked for, which so happens on the current drive, but is then the named drive's.
;; Out: d0 = 0, or an error
SetDirectory = $E063E2

;; The GEMDOS call `Dgetpath`: writes the program's current directory on a drive as text.
;; Out: d0 = 0, or an error
GetDirectory = $E064DE

;; Copies an entry's attributes, time, date, size and name for `Fsfirst` and `Fsnext`.
;; In: a7 = the stack, with the return address, the entry and the `FileMatch` to fill in, whose words get the
;;   processor's order of bytes
FillMatch = $E06562

;; Clears the cluster that a directory has just got.
;; Out: d0 = the address of its first sector's bytes
ClearCluster = $E065CC

;; The GEMDOS call `Dcreate`: makes a directory, with the entries `.` and `..`.
;; Out: d0 = 0, or an error
MakeDirectory = $E06668

;; The GEMDOS call `Ddelete`: removes a directory, which must be empty.
;; Out: d0 = 0, or an error
DeleteDirectory = $E06874

;; Looks for a file, and fills in what `Fsfirst` has to say of it.
;; Out: d0 = 0, or an error
FindFile = $E0699A

;; The GEMDOS call `Fsnext`: finds the next file for `Fsfirst`'s pattern.
;; Out: d0 = 0, or <ERROR_NO_MORE_FILES>
FindNextFile = $E06A80

;; Writes a file's entry in its directory, when the file has changed, and all buffers. With <CLOSE_FOR_GOOD>, and with
;; bit 2 of the kind, the file also leaves the list of its directory's open files.
;; Out: d0 = 0, or <ERROR_INTERNAL>
CloseFile = $E06C1A

;; Makes the record of a directory's file, which has no end but that of its clusters.
;; Out: d0 = the address of the `OpenFile`
OpenDirectory = $E06D76

;; Reads from a file, but not beyond its end.
;; Out: d0 = the number of bytes, or with `Frame::MEMORY` 0 the address of the bytes in the buffer, or 0 when there are
;;   none
ReadFile = $E06DCE

;; Writes to a file.
;; Out: d0 = the number of bytes
WriteFile = $E06E1E

;; Makes the record of an open file, for a handle. If the file is open already, the new record gets the time, date,
;; first cluster and size of the other. Later changes of the cluster and the size stay in one of them.
;; Out: d0 = the handle
AddOpenFile = $E06E46

;; Makes a file or a directory, and opens it. A file of the same name goes before.
;; Out: d0 = the handle, or an error
CreateFile = $E06F56

;; Opens a file.
;; Out: d0 = the handle, or an error
OpenByName = $E07208

;; The GEMDOS call `Fattrib`: reads or changes a file's attributes.
;; Out: d0 = the attributes, or an error
GetOrSetAttributes = $E0727E

;; The GEMDOS call `Fdatime`: reads or changes an open file's time and date.
;; Out: d0 = 0, or <ERROR_BAD_HANDLE>
GetOrSetTime = $E0735C

;; The GEMDOS call `Fdelete`: deletes a file.
;; Out: d0 = 0, or an error
DeleteFile = $E0740E

;; Frees a file's clusters and erases its entry. The program's own open files on it leave the directory's list. A fault:
;; their handles and records stay.
;; Out: d0 = 0, or <ERROR_NO_ACCESS> when another program has the file open
RemoveEntry = $E0747E

;; The GEMDOS call `Frename`: gives a file another name, and possibly another directory of the drive. A directory can
;; only change its name.
;; Out: d0 = 0, or an error
RenameFile = $E0759E

;; Gives a directory another name, in its record and its entry.
;; Out: d0 = 0, or an error
RenameDirectory = $E077E0

;; The GEMDOS call `Fseek`: changes a file's place, from its start, its place or its end on.
;; Out: d0 = the place, or an error
Seek = $E0788E

;; Sets a file's place, and finds its cluster.
;; Out: d0 = the place, or an error
GoToPlace = $E078F0

;; Finds what a handle stands for.
;; Out: d0 = the number in <Handles>, or a negative number for a character device
GetHandleIndex = $E07A00

;; Finds a handle's file.
;; Out: d0 = the address of the `OpenFile`, 0, or a character device's negative number for a handle that `Fdup` made
GetOpenFile = $E07A30

;; The GEMDOS call `Fdup`: makes another handle for what a standard handle stands for.
;; Out: d0 = the handle, or an error
CopyHandle = $E07A72

;; The GEMDOS call `Fforce`: makes a standard handle stand for what another handle does.
;; Out: d0 = 0, or <ERROR_BAD_HANDLE>
RedirectHandle = $E07AF6

;; Makes a program's standard handle stand for what another handle does.
;; Out: d0 = 0, or <ERROR_BAD_HANDLE>
SetStandardHandle = $E07B0C

;; The GEMDOS call `Fclose`: closes a handle. A standard handle gets its device back. The file's entry is written, and
;; its record goes when the handle's <Handle::USES> are over: also when a handle that `Fdup` made still stands for it, a
;; fault.
;; Out: d0 = 0, or an error
CloseHandle = $E07BBC

;; The GEMDOS call `Fread`: reads from a file.
;; Out: d0 = the number of bytes, or an error
Read = $E07C88

;; The GEMDOS call `Fwrite`: writes to a file.
;; Out: d0 = the number of bytes, or an error
Write = $E07CC8

;; Makes a handle for a directory's entry.
;; Out: d0 = the handle, or <ERROR_NO_HANDLE_LEFT>
MakeHandle = $E07D0E

;; Finds a free entry of <Handles>.
;; Out: d0 = its number, or -1
FindFreeHandle = $E07D70

;; The GEMDOS call `Fgetdta`.
;; Out: d0 = the address of the program's `FileMatch`
GetMatchAddress = $E07DA6

;; The GEMDOS call `Fsetdta`: changes the address of the program's `FileMatch`.
SetMatchAddress = $E07DB8

;; The GEMDOS call `Dsetdrv`: changes the program's current drive.
;; Out: d0 = the drives that there are, as bits
SetDrive = $E07DCC

;; The GEMDOS call `Dgetdrv`.
;; Out: d0 = the program's current drive
GetDrive = $E07DEC

;; The GEMDOS call `Fsfirst`: finds the first file that matches a pattern and the attributes (<MatchesPattern>).
;; Out: d0 = 0, or an error
FindFirstFile = $E07E02

;; The GEMDOS call `Fcreate`: makes a file and opens it.
;; Out: d0 = the handle, or an error
CreateAndOpen = $E07E24

;; The GEMDOS call `Fopen`: opens a file.
;; Out: d0 = the handle, or an error
Open = $E07E60

;; Finds the number of the highest bit of a number that is a power of two, up to $4000. With $8000 it never ends, as the
;; shift keeps the sign.
;; Out: d0 = the bit's number, or -1 for 0
GetLogarithm = $E07E78

;; Copies bytes, one by one.
MoveBytes = $E07E9E

;; Compares two names, large and small letters alike.
;; Out: d0 = 1 when they are equal, or else 0
AreNamesEqual = $E07EC8

;; Sees whether a directory's entry matches a pattern, and whether it has one of the attributes after it. An entry
;; without attributes matches all, except when only a volume's name is wanted.
;; Out: d0 = 1 when it does, or else 0
MatchesPattern = $E07F14

;; Makes a name as a directory has it from a path's text. A star becomes question marks.
PackName = $E07FBC

;; Reads a directory's name from a path. The last name isn't one, unless the caller wants it.
;; Out: d0 = its length, 0 for the last name or an empty one, -1 for `.` or -2 for `..`
ReadPathName = $E080A0

;; Writes a directory's name of a file as text, with a period before the extension.
;; Out: d0 = the address of the text's end, a 0
UnpackName = $E08100

;; Writes a directory's path as text, those that it is in first, each with a backslash after it.
;; Out: d0 = the address after the text
WritePath = $E081B2

;; Sees whether a path's name is `.` or `..`.
;; Out: d0 = -1 for `.`, -2 for `..`, 1 when the text is at its end, or else 0
CountDots = $E081FA

;; Compares bytes.
;; Out: d0 = 1 when all are equal, or else 0
AreBytesEqual = $E0823C

;; The GEMDOS call `Ptermres`: ends the program, whose memory stays its own but for what is beyond the size given.
;; In: a7 = the stack, with the return address, the size, a long, and what the program returns, a word
TerminateAndStay = $E0826E

;; The GEMDOS call `Pterm`: ends the program, after a call of its own routine for that, and goes back to the one that
;; started it.
;; In: a7 = the stack, with the return address and what the program returns, a word
Terminate = $E0829C

;; The GEMDOS call `Pterm0`: ends the program, which returns 0.
TerminateWithout = $E082F8

;; Closes a program's files, gives up its current directories and frees its memory.
;; In: a7 = the stack, with the return address and the base page
ReleaseProgram = $E08304

;; The GEMDOS call `Pexec`: loads a program, runs it, or makes a base page for one, as the mode says. The program that
;; is started runs from the end of this call on, and the caller goes on when that ends.
;; Out: d0 = with modes 0, 4 and 6 what the program returns, and with 3 and 5 the base page's address; or an error
Execute = $E083C6

;; Loads the rest of a program's file after a base page, changes the addresses in it to where it is, and closes the
;; file.
;; Out: d0 = 0, or an error
LoadProgram = $E088F8

;; Has the BIOS describe the memory for programs.
GetMemoryPool = $E08B3A

;; Takes memory from a pool: the first free block that is large enough, from the one after the last place on, or its
;; start. With the size -1 it only looks for the largest.
;; Out: d0 = the address of the `MemoryBlock`, or 0; or the largest free block's size
TakeBlock = $E08B52

;; The GEMDOS call `Mshrink`: makes a program's block smaller, or frees it with the size 0. A fault: the block then
;; stays in the list of the used ones as well, which goes on into the free ones.
;; Out: d0 = 0, or an error
ShrinkBlock = $E08C40

;; Puts a block into a pool's list of the free ones, in the order of the addresses, and joins it with the free ones next
;; to it.
FreeBlock = $E08CDE

;; Gives the program memory of a kind, or with -1 tells the size of the largest free block. The call `Mxalloc` of the
;; TT has these kinds, but this machine has only one kind of memory, which all four stand for.
;; Out: d0 = the block's address, or 0; or the size
AllocateKind = $E08DC8

;; The GEMDOS call `Malloc`: gives the program memory, or with -1 tells the size of the largest free block.
;; Out: d0 = the block's address, or 0; or the size
Allocate = $E08E7A

;; The GEMDOS call `Mfree`: frees memory that `Malloc` has given.
;; Out: d0 = 0, or <ERROR_BAD_BLOCK>
Free = $E08E8E

;; Takes a program's blocks out of the list, so that they stay used for ever.
KeepBlocks = $E08ED4

;; Gives a block to another program.
SetOwner = $E08F08

;; Says that GEMDOS's own memory is all used, and stops there.
HaltOutOfMemory = $E08F3A

;; Writes a text to the screen, whatever the standard output is.
ShowText = $E08F4C

;; Makes free pieces of GEMDOS's own memory.
SetUpRecords = $E08F7A

;; Makes free pieces of some memory.
AddGroups = $E08F98

;; Gives a cleared record of 64 bytes, for a disk, a directory or an open file.
;; Out: d0 = the record's address
TakeRecord = $E08FF6

;; Takes the memory that a program has left at <AddedMemory>. Stretches of it that follow each other become one.
;; Out: d0 = the first piece, or 0 when there is none
AddMemory = $E090A4

;; Gives a cleared description of a block.
;; Out: d0 = its address, or 0
TakeBlockRecord = $E09102

;; Brings the descriptions of blocks together, to free a piece: those of the piece with the fewest go to free places in
;; others. A fault up to TOS 1.06: a description that moves loses its <MemoryBlock::OWNER>, so that its block isn't
;; freed at the program's end.
;; Out: d0 = the piece, or 0
GatherBlockRecords = $E091CE

;; Moves the description of a block, and has the list that it is in point to its new place. A fault up to
;; TOS 1.06: <MemoryPool::NEXT_LOOK> can still have the old one.
;; Out: d0 = 0, or 1 when it isn't in a list
MoveBlockRecord = $E092C2

;; Finds the next free description, in another piece than the one to be freed. A fault up to TOS 1.06: it doesn't look
;; at <RecordGroup::USE>, so that a record of another kind with a 1 in an owner's place, as that of an open file of one
;; byte, counts too.
;; Out: d0 = its address, or 0
FindFreeBlockRecord = $E0933A

;; Frees a record of 64 bytes. One that is free already means that GEMDOS's memory is broken.
;; Out: d0 = 0
FreeRecord = $E093A6

;; Frees a description of a block. One that is free already, or that isn't one, means that GEMDOS's memory is broken.
;; Out: d0 = 0
FreeBlockRecord = $E093D0

;; Sets the vectors of GEMDOS's trap 1, of the trap 2 for GEM, and <etv_timer>'s, and prepares GEMDOS's records.
InstallTraps = $E09444

;; Makes a BIOS call for compiled C, whose return address would be in the way.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = the call's answer
CallBios = $E09492

;; Makes an XBIOS call for compiled C. Nothing uses it.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = the call's answer
CallXbios = $E094A2

;; The trap 2: the end of a program, as in CP/M, the VDI, or whatever had the trap before.
;; In: d0 = 0 for the end, <VDI_CALL>, or <VDI_ADDRESS_CALL> for the VDI's address
GemTrap = $E094B2

;; Makes a small letter large.
;; In: a7 = the stack, with the return address and the letter, a word
;; Out: d0 = the letter
MakeCapital = $E094EA

;; <etv_timer>'s routine: counts the time, and goes on to the one that was there before.
;; In: a7 = the stack, with the return address and the milliseconds, a word
TimerRoutine = $E09500

;; Calls the routine whose address is on the stack.
;; In: a7 = the stack, with the return address and the routine's
CallRoutine = $E09514

;; Exchanges the two bytes of a word in memory.
;; In: a7 = the stack, with the return address and the word's address
SwapWord = $E0951A

;; Turns the order of the four bytes of a long in memory round.
;; In: a7 = the stack, with the return address and the long's address
SwapLong = $E09526

;; Keeps the caller's place, to which <GoToReturnPoint> goes back.
;; Out: d0 = 0, or what <GoToReturnPoint> was given when it has come back here
SetReturnPoint = $E09536

;; Goes back to where <SetReturnPoint> was called, as if it returned again.
;; Out: d0 = the value, or 1 for 0
GoToReturnPoint = $E09552

;; GEMDOS's calls, `trap #1`.
;; In: a7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: d0 = the call's answer
GemdosTrap = $E0956C

;; Goes on with the program that is <CurrentProgram>, with the registers that its last call has saved.
;; In: d0 = the call's answer
ResumeProgram = $E095E6

;; Goes on with the program that is <CurrentProgram>, with the D0 that it has saved.
ResumeWithSavedD0 = $E0961A

;; `Super` from user mode: to supervisor mode, with 0 on the user's own stack, or else on the stack that is given. With
;; 1 it only asks.
;; In: a0 = the user's stack, with the call's number and the stack's address; a7 = the trap's frame
;; Out: d0 = the old supervisor's stack; or 0 for user mode
SuperFromUser = $E09626

;; `Super` from supervisor mode: to user mode, with the supervisor's stack that is given, or with the present one for
;; the user. With 1 it only asks.
;; In: a7 = the trap's frame, after the call's number and the stack's address
;; Out: d0 = -1 for supervisor mode, when that was the question
SuperFromSupervisor = $E09644

;; `Super` with 1: which mode the caller is in.
;; In: a7 = the trap's frame
;; Out: d0 = 0 in user mode, and -1 in supervisor mode
TellMode = $E09674

;; Makes a GEMDOS call from within GEMDOS, without the trap.
;; In: a7 = the stack, with the return address and the call's number and arguments
;; Out: d0 = the call's answer
CallGemdos = $E09682

;; Sets <CurrentTime> and <CurrentDate> by the clock chip, if there is one; from TOS 1.06 on, by the XBIOS's clock,
;; whichever it is.
TakeClockTime = $E0969C

;; Has the XBIOS set the clock chip, or without one the keyboard's clock, by <CurrentTime> and <CurrentDate>.
PassTimeOn = $E096BC

;; Multiplies two longs for compiled C.
;; Out: d0 = the product
MultiplyLongs = $E096D2

;; Divides two longs for compiled C. The remainder goes to <Remainder>.
;; Out: d0 = the quotient
DivideLongs = $E09726

;; Copies bytes from a file's memory to a sector's buffer: <TransferBytes>'s routine for <WriteFile>.
;; In: a7 = the stack, with the return address, the number of bytes, a word, the buffer's address and the memory's
CopyToBuffer = $E097C2

;; Copies bytes from a sector's buffer to a file's memory: <TransferBytes>'s routine for <ReadFile>.
;; In: a7 = the stack, with the return address, the number of bytes, a word, the buffer's address and the memory's
CopyFromBuffer = $E097CC

;; Starts GEMDOS: gives it its four buffers, for the BIOS too, and sets its vectors. The current drive is the start
;; disk's.
StartGemdos = $E09808

;; The routine of the numbers that are no GEMDOS call.
;; Out: d0 = <ERROR_NOT_A_CALL>
RefuseCall = $E09892

;; The GEMDOS call `Sversion`.
;; Out: d0 = <VERSION>
GetVersion = $E0989C

;; Prepares GEMDOS's memory, the lists of the memory for programs, the first base page, and the characters typed ahead.
PrepareGemdos = $E098AA

;; Frees the records of a directory, of all in it and of all after it.
ForgetDirectories = $E09952

;; Frees the records and handles of a disk's open files.
ForgetFiles = $E099E2

;; Runs a GEMDOS call: a call for a character device whose standard handle stands for a file goes to its part from
;; <HandleCalls>, a call with a device's handle to the device, and all others to their routines from <GemdosCalls>, with
;; their arguments.
;; Out: d0 = the call's answer
RunGemdosCall = $E09A62

;; Counts <CurrentTime> on, and at midnight <CurrentDate>.
CountTime = $E0A148

;; Forgets all about a disk that was changed: its files, directories and buffers. Then the new one's parameters are
;; read.
;; Out: d0 = 0, or the error
ForgetDisk = $E0A288

;; Reads a new disk's parameters and makes its records.
;; Out: d0 = 0, or the error for a disk that has none
ReadDisk = $E0A3EA

;; The GEMDOS call `Tgetdate`.
;; Out: d0 = <CurrentDate>
GetSystemDate = $E0A440

;; The GEMDOS call `Tsetdate`: sets the date, and the clock chip's or the keyboard's.
;; Out: d0 = 0, or -1 for a month or a day that is too high. A day 0 is taken
SetSystemDate = $E0A450

;; The GEMDOS call `Tgettime`.
;; Out: d0 = <CurrentTime>
GetSystemTime = $E0A4CE

;; The GEMDOS call `Tsettime`: sets the time, and the clock chip's or the keyboard's.
;; Out: d0 = 0, or -1 for no time
SetSystemTime = $E0A4DE

;; The VDI's function 5: the text screen, by the number in <ControlArray::SUBFUNCTION>. The functions 0 to 19 are in
;; <EscapeRoutines>, $65 is here, $66 is <SetTextFontOf>, and all others do nothing.
Escape = $E0A52C

;; The routines of the escape functions 0 to 19, as distances from here.
EscapeRoutines = $E0A54A

;; The escape functions from 20 on: $65 sets the text screen's first line, $66 its font.
;; In: d0 = the function's number
EscapeByNumber = $E0A572

;; The BIOS's device 5: writes a character to the screen. A control character is drawn like any other.
;; In: a7 = the stack, with the return address, the device's number and the character, words
WriteScreenRaw = $E0A598

;; The BIOS's device 2: writes a character to the screen, and acts on control characters and escape sequences.
;; In: a7 = the stack, with the return address, the device's number and the character, words
WriteScreenCharacter = $E0A5A4

;; Writes a character to the screen, and acts on control characters and escape sequences: what a character does depends
;; on the routine in <ConsoleState>.
;; In: d1 = the character, whose high byte doesn't count
WriteWithSequences = $E0A5A8

;; <ConsoleState> between two sequences: a character from the blank on is drawn, a control character acts.
;; In: d1 = the character; a4 = <TextFlags>
TakeAnyCharacter = $E0A5BA

;; The routines of the control characters 7 to 13, as distances from here.
ControlRoutines = $E0A5E2

;; Sounds the bell: Control-G.
RingScreenBell = $E0A5F0

;; Moves the cursor to the next column that divides by 8. In the last eight columns that is the last one.
GoToTab = $E0A5F4

;; <ConsoleState> after ESC: the letter says what to do. The sequences are over with it but for ESC Y, b and c. Letters
;; without a meaning do nothing.
;; In: d1 = the letter; a4 = <TextFlags>
TakeEscape = $E0A606

;; <ConsoleState> after ESC Y: the row and a blank's code. A row past the last is the last, up to TOS 1.02 by
;; <PlaceCursor>.
;; In: d1 = the character; a4 = <TextFlags>
TakeRow = $E0A62C

;; <ConsoleState> after ESC Y and the row: the column and a blank's code. A column past the last is the last, up to TOS
;; 1.02 by <PlaceCursor>.
;; In: d1 = the character; a4 = <TextFlags>
TakeColumn = $E0A646

;; ESC b: the next character has the color.
AskTextColor = $E0A666

;; <ConsoleState> after ESC b: the color of the characters from here on, and a blank's code. Bits that the screen has no
;; planes for don't count.
;; In: d1 = the character; a4 = <TextFlags>
TakeTextColor = $E0A66C

;; ESC c: the next character has the background's color.
AskBackColor = $E0A67A

;; <ConsoleState> after ESC c: the color of the background from here on, and a blank's code.
;; In: d1 = the character; a4 = <TextFlags>
TakeBackColor = $E0A680

;; ESC and what comes after `M`: the small letters `b` to `w`.
;; In: d1 = the letter, counted from `A`; a0 = <TakeAnyCharacter>
TakeSmallLetter = $E0A68E

;; ESC and a letter from `A` to `M`.
;; In: d1 = the letter, counted from `A`
ActOnLetter = $E0A69C

;; ESC and a letter from `b` to `w`.
;; In: d1 = the letter, counted from `b`
ActOnSmallLetter = $E0A6A6

;; What ESC and `A` to `M` do, as distances from here.
LetterRoutines = $E0A6B0

;; What ESC and `b` to `w` do, as distances from here.
SmallLetterRoutines = $E0A6CA

;; The escape function 1: answers with the numbers of rows and columns.
GetTextSize = $E0A6F6

;; The escape function 17: prints the screen, with the XBIOS's `Scrdmp`.
CopyScreen = $E0A718

;; The escape function 3: clears the screen and shows the cursor, however often it was hidden.
StartText = $E0A722

;; The escape function 2: hides the cursor and clears the screen.
EndText = $E0A728

;; ESC E: clears the screen, with the cursor in the first row and column.
ClearScreen = $E0A72C

;; The escape function 4 and ESC A: moves the cursor up. In the first row it stays.
MoveUp = $E0A730

;; The escape function 5 and ESC B: moves the cursor down. In the last row it stays.
MoveDown = $E0A740

;; The escape function 6 and ESC C: moves the cursor to the right. In the last column it stays.
MoveRight = $E0A754

;; The escape function 7, ESC D and Control-H: moves the cursor to the left. In the first column it stays.
MoveLeft = $E0A768

;; The escape function 8 and ESC H: moves the cursor to the first row and column.
MoveHome = $E0A778

;; The escape function 9 and ESC J: clears from the cursor to the end of the screen.
ClearToEnd = $E0A780

;; The escape function 10 and ESC K: clears from the cursor to the end of its row.
;; Out: d1 = the cursor's row; d2 = the last column
ClearRowToEnd = $E0A792

;; The escape function 11: moves the cursor to a row and a column, which count from 1 here.
MoveTo = $E0A7A4

;; The escape function 12: writes characters, which are words, with <WriteWithSequences>.
WriteWords = $E0A7B6

;; The escape function 13 and ESC p: draws characters with the color and the background exchanged from here on.
SetReverse = $E0A7D8

;; The escape function 14 and ESC q: draws characters as usual again.
ClearReverse = $E0A7DE

;; The escape function 15: answers with the cursor's row and column, which count from 1 here.
GetCursorPlace = $E0A7E4

;; The escape function 16: answers that there is a mouse.
HasMouse = $E0A804

;; The escape function 18: shows the mouse's pointer, however often it was hidden. The place that the call gives doesn't
;; count.
ShowPointerNow = $E0A816

;; The escape function 19: hides the mouse's pointer.
HidePointerToo = $E0A822

;; ESC I: moves the cursor up. In the first row, the screen scrolls down instead.
MoveUpOrScroll = $E0A828

;; ESC L: moves the cursor's row and those below it down, and clears it. The cursor goes to its first column.
InsertRow = $E0A83A

;; ESC M: moves the rows below the cursor's up over it, and clears the last. The cursor goes to the first column.
DeleteRow = $E0A850

;; ESC d: clears from the start of the screen up to the cursor, whose cell is cleared as well.
ClearToCursor = $E0A85C

;; Undoes one <HideCursor>: the cursor is back when nothing else hides it.
;; In: a4 = <TextFlags>
ShowCursorAgain = $E0A876

;; ESC e and `Cursconf`'s function 1: shows the cursor, however often it was hidden.
ShowCursorNow = $E0A886

;; ESC f and `Cursconf`'s function 0: hides the cursor.
HideCursorNow = $E0A8A0

;; Hides the cursor once more: it takes as many calls of <ShowCursorAgain> to have it back.
;; In: a4 = <TextFlags>
HideCursor = $E0A8A6

;; ESC j: keeps the cursor's place for ESC k.
SaveCursor = $E0A8B8

;; ESC k: moves the cursor to the place that ESC j has kept, once, and without one to the first row and column.
RestoreCursor = $E0A8C4

;; ESC l: clears the cursor's row, and moves the cursor to its start. A hidden cursor goes to a wrong column: the number
;; of times that it is hidden.
ClearRow = $E0A8D8

;; ESC o: clears from the start of the cursor's row to the cursor, whose cell is cleared as well.
ClearRowToCursor = $E0A8EA

;; Clears a rectangle of the text screen to the background's color, with the cursor hidden meanwhile.
;; In: d0 = its first column; d1 = its first row; d2 = its last column; d3 = its last row; a4 = <TextFlags>
ClearCells = $E0A8F6

;; ESC v: a character after the last column goes to the next row from here on.
SetWrap = $E0A900

;; ESC w: a character after the last column takes the place of the last one from here on.
ClearWrap = $E0A906

;; Control-M: moves the cursor to the first column.
GoToRowStart = $E0A90C

;; Control-J, K and L: moves the cursor down. In the last row, the screen scrolls up instead.
GoToNextRow = $E0A916

;; Runs at each vertical blanking, and changes the cursor when its time has come. A cursor that doesn't blink is only
;; drawn if it isn't.
BlinkCursor = $E0A92E

;; The XBIOS call `Cursconf`: hides and shows the text cursor, and sets how it blinks. A function above 7 does nothing.
;; In: a7 = the stack, with the return address, the function's number and its value, words
;; Out: d0 = what the functions 5 and 7 answer
SetCursor = $E0A960

;; `Cursconf`'s functions 0 to 7, as distances from here.
CursorRoutines = $E0A97A

;; `Cursconf`'s function 2: the cursor blinks from here on.
StartBlinking = $E0A98A

;; `Cursconf`'s function 3: the cursor stays from here on.
StopBlinking = $E0A990

;; `Cursconf`'s function 4: sets how many vertical blankings lie between two changes of the cursor.
SetBlinkPeriod = $E0A996

;; `Cursconf`'s function 5: answers what function 4 sets.
;; Out: d0 = the vertical blankings between two changes of the cursor
GetBlinkPeriod = $E0A99E

;; `Cursconf`'s function 6: sets <CursorDelay>.
SetCursorDelay = $E0A9A6

;; `Cursconf`'s function 7: answers what function 6 sets.
;; Out: d0 = <CursorDelay>
GetCursorDelay = $E0A9B0

;; Draws a character at the cursor's place, and moves the cursor on. After the last column it stays there, or with
;; <TextFlag::WRAPS> goes to the next row, for which the screen scrolls up at its end. A character that the font hasn't
;; got does nothing.
;; In: d1 = the character, a word
DrawScreenCharacter = $E0A9B8

;; Draws a character of the text screen with the blitter: byte by byte in each plane, as the font has a byte for each
;; line. The blitter moves the byte to the right half of its word or to the left one.
;; In: d6 = the character's color; d7 = the background's color; a0 = the character's first byte; a1 = its address on the
;;   screen; a4 = <TextFlags>
BlitCharacter = $E0AA86

;; For the place of the source's byte and of the target's, right halves being 1, the bits to write.
CharacterMasks = $E0AAF4

;; For the same, <BlitterSourceStep>. Each line has one word, so it isn't used but for its sign.
CharacterSteps = $E0AAFC

;; For the same, the value for <BlitterControl> and <BlitterSkew>: the blitter keeps the bus, and moves the source by 8
;; bits when the halves differ.
CharacterSkews = $E0AB04

;; For the plane's bits of the color and of the background, the value for <BlitterInput> and <BlitterRule>.
CharacterRules = $E0AB0C

;; Moves the rows of the text screen from the one after a row on up by one, and clears the last.
;; In: d1 = the row that goes away; a4 = <TextFlags>
ScrollUp = $E0AB14

;; <ScrollUp> with the blitter: each row of text is one of its lines.
;; In: d1 = the row that goes away; a4 = <TextFlags>
BlitRowsUp = $E0AB1A

;; Moves the rows of the text screen from a row on down by one, and clears that row.
;; In: d1 = the row to clear; a4 = <TextFlags>
ScrollDown = $E0AB76

;; <ScrollDown> with the blitter, which goes from the end of the screen to its start.
;; In: d1 = the row to clear; a4 = <TextFlags>
BlitRowsDown = $E0AB7C

;; For a rectangle of characters, the bits to write: those of the last word in the high word, and those of the first in
;; the low word. The number of a mask has 4 for an odd first column, 2 for an odd last one, and 1 for more than one
;; word.
CellMasks = $E0ABD4

;; Clears a rectangle of the text screen to the background's color.
;; In: d0 = its first column; d1 = its first row; d2 = its last column; d3 = its last row; a4 = <TextFlags>
ClearCellsBetween = $E0ABF4

;; <ClearCellsBetween> with the blitter.
;; In: d0 = the first column; d1 = the first row; d2 = the last column; d3 = the last row; a4 = <TextFlags>
BlitClearCells = $E0ABFA

;; The address of a character's cell on the screen.
;; In: d0 = the column, which is made the last one when it is larger; d1 = the row, in the same way; a4 = <TextFlags>
;; Out: d0 = the column; d1 = the row; a1 = the address
GetCellAddress = $E0AC86

;; Moves the cursor.
;; In: d0 = the column, which is made the last one when it is larger; d1 = the row, in the same way; a4 = <TextFlags>
PlaceCursor = $E0ACBE

;; Inverts a character's cell on the screen, which draws the cursor or takes it away.
;; In: a1 = the cell's address; a4 = <TextFlags>
InvertCell = $E0ACE0

;; The escape function $66: takes another font for the text screen. The first long of the call's words is its header's
;; address.
SetTextFontOf = $E0AD04

;; Has the text screen use a font, and counts the rows and columns that it then has. The characters must be 8 pixels
;; wide.
;; In: a0 = the font's header
SetTextFont = $E0AD0A

;; The VDI, which GEMDOS's trap #2 comes to. It keeps the addresses of the call's five arrays, copies the points, as the
;; call changes them, and runs the call.
;; In: d1 = the address of five longs: the addresses of the control array, the words given, the points given, the words
;;   answered and the points answered
;; Out: d0 = <AnswersSizes>
VdiTrap = $E0AD60

;; The line-A routines: the processor comes here for an instruction whose first hexadecimal digit is $A. The last three
;; digits are the routine's number, and one above 15 does nothing.
;; In: a7 = the exception's stack: the status register, and the address of the instruction
;; Out: d0-d2, a0-a2 = as the routine leaves them
LineATrap = $E0ADD6

;; The line-A routine 0: answers with the addresses of the variables, fonts and routines.
;; Out: d0 = the address of <ScreenPlanes>, from which the documents count the variables; a0 = the same; a1 =
;;   <LineAFonts>; a2 = <LineARoutines>
GetLineA = $E0ADFE

;; The line-A routines 0 to 15.
LineARoutines = $E0AE14

;; The headers of the three fonts, and 0 after them.
LineAFonts = $E0AE54

;; <FillAbort> for the VDI's own contour fill: goes on.
;; Out: d0 = 0
NeverAbort = $E0AE64

;; The root of the sum of two squares, rounded down: the length of a line by what it spans across and down. The root
;; lies between a power of 2 and its double, and halving the space between the two finds it.
;; In: a7 = the stack, with the return address and the two numbers, words
;; Out: d0 = the length in its low word
;; Uses: d1-d4
GetDistance = $E0AE68

;; The line-A routine 6: fills one line of a polygon. It finds the columns where the polygon's edges cross the line,
;; sorts them, and fills between the first and the second, the third and the fourth, and so on. An edge counts from its
;; upper end on, but not at its lower end.
;; In: CallControl, PointInput = the number of edges, and the corners, of which the last is the first one again; Y1 =
;;   the line; Clips = whether to draw only from <ClipLeft> to <ClipRight>. How to draw is as for <DrawRow>
;; Uses: d0-d7, a0-a5
DrawPolygonRow = $E0AECA

;; Sorts numbers, with their sign, from the smallest to the largest.
;; In: d0 = how many; a0 = their address
;; Out: a1 = their address, when there are at least two
;; Uses: d0-d2, a0
SortWords = $E0AFD0

;; Multiplies two numbers and divides the product by a third, rounded to the nearest whole number. With a negative
;; product the result may come out 1 too near to 0: unless its whole part is 0, its rest is taken 1 too small, so that
;; one of just half the divisor or a bit more isn't rounded.
;; In: a7 = the stack, with the return address and the three numbers, words
;; Out: d0 = the result in its low word
;; Uses: d1-d2
Scale = $E0AFF2

;; The place of a pixel on the screen.
;; In: d0 = its column; d1 = its line
;; Out: d0 = its number in the word, from the left; d1 = the distance of its word in plane 0 from the screen's start, in
;;   bytes
GetPixelPlace = $E0B024

;; For 1 to 4 planes and on: how many bits to the right the column of a word goes to give its distance, 1 byte for 8
;; pixels in each plane.
ColumnShifts = $E0B04E

;; The line-A routine 3: draws a line with the pattern in <LineMask>, which is then turned so that the next line goes on
;; with it. Vertical lines go to the routine in <DrawLineRoutine>, horizontal ones to <DrawMaskedRow>, and all others to
;; <DrawSlope>.
;; In: X1, Y1, X2, Y2 = the line's ends; LineMask = the pattern; IsLastLine = 0 to leave out the last pixel with
;;   <WriteModes::INVERT>, or by a fault the first one of a sloping line to the left; WriteMode = how to draw, in the
;;   color from <ColorBit0> on
;; Uses: d0-d7, a0-a5
DrawLine = $E0B056

;; Draws a vertical line with the blitter, whose halftone words have a bit of the pattern each: all set or all clear.
;; In: d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a3, a5
BlitVerticalLine = $E0B076

;; Draws a horizontal line with <LineMask>, which starts with its first pixel at a word's start, and not at the line's.
;; In: d0 = <WriteModes::INVERT>; d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a5
DrawMaskedRow = $E0B14A

;; Draws a line that is not horizontal, pixel by pixel, on a screen of up to eight planes. One of eight loops does it,
;; by <WriteMode> and by whether the line goes further across or down. They call a small routine on the stack that sets
;; a pixel to the color.
;; In: d0 = <WriteModes::INVERT>; d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a5
DrawSlope = $E0B18A

;; For each `WriteModes` with lines that go further down, and then for each with the others: the end of the loop's
;; instructions for each plane, and the loop, each as the distance from its own place.
SlopeLoops = $E0B23E

;; Writes a routine that sets a pixel to the color: <PixelInstructions> for each plane, and the jump.
;; In: d3 = the number of planes; a2 = the room for it; a4 = <ScreenPlanes>
;; Uses: d0-d3, a0-a1
MakePixelRoutine = $E0B25E

;; The parts of the routine that <MakePixelRoutine> writes: what clears a pixel in a plane, what sets it, and what ends
;; the routine.
PixelInstructions = $E0B284

;; Draws a line that goes further down, with the pattern's set bits in the color and the others in the background's.
;; In: d0 = the word without the pixel's bit; d1 = the pixel's bit; d2 = the pattern; d3 = the bytes to the plane's next
;;   word; d4 = what decides on a step to the side; d5 = what is added to it after a pixel without one; d6 = what is
;;   added after a pixel with one; d7 = the number of pixels less 1; a0 = the pixel's word in plane 0; a1 = the bytes to
;;   the next line; a2 = <MakePixelRoutine>'s routine; a3 = `SteepReplace::Step`; a4 = the last instructions before it,
;;   one for each plane
;; Uses: d0-d2, d4, d7, a0, a5
SteepReplace = $E0B28A

;; As <SteepTransparent>, with the pattern's clear bits in the color.
SteepReverse = $E0B2C4

;; Draws a line that goes further down, with the pattern's set bits in the color, where the others change nothing. It is
;; given what <SteepReplace> is, but for A4.
SteepTransparent = $E0B2C6

;; Draws a line that goes further down, where the pattern's set bits invert all planes. It is given what <SteepReplace>
;; is, but for D0 and A2.
SteepInvert = $E0B2EC

;; Draws a line that goes further across or as far, with the pattern's set bits in the color and the others in the
;; background's. It is given what <SteepReplace> is.
FlatReplace = $E0B320

;; As <FlatTransparent>, with the pattern's clear bits in the color.
FlatReverse = $E0B35A

;; Draws a line that goes further across or as far, with the pattern's set bits in the color, where the others change
;; nothing. It is given what <SteepReplace> is, but for A4.
FlatTransparent = $E0B35C

;; Draws a line that goes further across or as far, where the pattern's set bits invert all planes. It is given what
;; <SteepReplace> is, but for D0 and A2.
FlatInvert = $E0B382

;; <BlitterInput> and <BlitterRule> for each `WriteModes`: for a plane whose bit of the color is clear, and for one
;; where it is set.
HalftoneRules = $E0B3B6

;; For each pixel of a word, the bits from it to the word's right end, and at last none. The word after a pixel's has
;; the bits to its right.
PixelsFrom = $E0B3C6

;; The line-A routine 4: draws a horizontal line with the pattern at <PatternPlace>.
;; In: X1, Y1, X2 = the line, from left to right; PatternMask = the bits of the line's number that choose the pattern's
;;   word; PatternPlanes = whether each plane has words of its own; WriteMode = how to draw, in the color from
;;   <ColorBit0> on
;; Uses: d0-d7, a0-a5
DrawRow = $E0B3E8

;; <DrawRow> with the line in registers.
;; In: d4 = the first column; d5 = the line; d6 = the last column; a4 = <ScreenPlanes>
DrawPatternRow = $E0B3F4

;; <DrawRow> with a pattern word's address.
;; In: d0 = the bytes from there to the next plane's word, or 0; d4 = the first column; d5 = the line; d6 = the last
;;   column; a0 = the pattern word's address; a4 = <ScreenPlanes>
DrawWordRow = $E0B40C

;; <DrawRow> with the blitter, which has the pattern's word as its first halftone word.
;; In: d0 = the bytes to the next plane's pattern word, or 0; d1 = the first word's number; d2 = the number of words
;;   less 1; d4 = the bits to draw in the first; d5 = the line; d6 = the bits to draw in the last; a0 = the pattern
;;   word's address; a4 = <ScreenPlanes>
;; Uses: d1-d7, a0-a5
BlitRow = $E0B434

;; Tells which of the keyboard's shift keys are down.
;; Out: d0 = the lowest four bits of <ShiftKeys> in its low word
AskShiftKeys = $E0B4B0

;; The VDI's function 3: clears the screen. From TOS 1.04 on it keeps D0.
;; Uses: d0-d2, a0-a2
ClearPicture = $E0B4BC

;; Takes the timer and the mouse for the VDI, hides the text cursor and clears the screen.
TakeScreen = $E0B4EC

;; The VDI's function 118: takes a program's routine for each tick of the timer, and answers with the one before it and
;; with the milliseconds from a tick to the next.
ExchangeTimerRoutine = $E0B520

;; Gives the screen the resolution that a program opens its workstation with, and the colors that go with it. A
;; monochrome monitor keeps its own resolution.
;; In: IntegerInput = the device's number: 1 for the resolution as it is, 3 for the middle one, and any other for the
;;   low one
;; Out: d0 = the resolution that the screen has now, from 1 on
;; Uses: d1-d2, a0-a2
SetScreenMode = $E0B550

;; The colors of the middle resolution, which the high one gets too: white, red, green and black.
FourColors = $E0B5DE

;; The colors of the low resolution.
SixteenColors = $E0B5E6

;; The timer's routine: calls <UserTimer>, and goes on to the routine that was there before.
VdiTimer = $E0B606

;; Gives back the timer and the mouse, clears the screen and shows the text cursor.
GiveBackScreen = $E0B61E

;; What the VDI asks for the valuator, which there isn't one of: always answers the same. A fault of TOS 1.02: D0 stays
;; as it was.
;; Out: d0 = 1, but not in TOS 1.02; InputCharacter = 1
AskValuator = $E0B63C

;; Asks whether the mouse has moved, a button has changed, pressed or let go, or a key was pressed. A button's answer is
;; $20 for the left one and $21 for the right one.
;; Out: d0 = 0 for nothing, 1 for a button's change or a key, 2 for a movement, and 3 for both; Y1 = the pointer's
;;   place, with <X1>; InputCharacter = the button or key
;; Uses: d1-d2, a0-a2
AskLocator = $E0B648

;; Asks whether a key was pressed.
;; Out: d0 = 0 for none, or 1; InputCharacter = the key: its number in the high byte, and its character
;; Uses: d1-d2, a0-a2
AskKeyboard = $E0B696

;; Has the mouse move the pointer: sets the routines that programs can exchange, the pointer's form,
;; <DrawPointerAtBlanking> as the first routine of the vertical blankings, and <FollowMouse> with <PointerParameters> as
;; the mouse's routine.
;; Uses: d0-d2, a0-a2
StartMouse = $E0B6C4

;; Takes the pointer out of the vertical blankings, and switches the mouse off.
;; Uses: d0-d2, a0-a2
StopMouse = $E0B74A

;; Prepares the screen for text in the resolution that it has, and clears it. The high resolution gets the font of 16
;; lines, and the others that of 8.
;; Uses: d0-d7, a0-a5
StartScreenText = $E0B762

;; Prepares the VDI's lowest part to draw, with the blitter or without it.
;; In: d0 = what <SetBlitterUse> takes
StartDrawing = $E0B7EC

;; Sets the variables about the screen by its resolution.
;; In: d0 = the resolution, 0 to 2
;; Uses: d0, d1, a0
SetScreenShape = $E0B806

;; For each resolution the planes, the bytes of a line, the lines and the pixels of a line.
ScreenShapes = $E0B82C

;; Has the VDI draw with the blitter or without it: chooses the ten routines from <DrawCharacterRoutine> on.
;; In: d0 = its bit 0 set for the blitter
;; Uses: d0, a0-a1
SetBlitterUse = $E0B844

;; Tells whether the VDI draws with the blitter.
;; Out: d0 = <UsesBlitter>
GetBlitterUse = $E0B86C

;; The routines that use the blitter, in the order of the variables from <DrawCharacterRoutine> on.
WithBlitter = $E0B874

;; The routines that do without it.
WithoutBlitter = $E0B89C

;; Runs a VDI call: finds the workstation, copies its settings to the line-A variables, and calls the function. A handle
;; or a function that doesn't exist does nothing, but for the numbers of answers, which are 0.
RunVdi = $E0B8C4

;; The sine of an angle, times <WHOLE>, from a table for each degree from 0 to 90. Between two degrees it is as far
;; between their sines.
;; In: a7 = the stack, with the return address and the angle in tenths of a degree, from 0 on, a word
;; Out: d0 = the sine
GetSine = $E0BA34

;; The cosine of an angle, times <WHOLE>: the sine of the angle and 90 degrees.
;; In: a7 = the stack, with the return address and the angle in tenths of a degree, from 0 to <ANGLE_360>, a word
;; Out: d0 = the cosine
GetCosine = $E0BB16

;; The VDI's function 15, `vsl_type`: sets the pattern of lines, 1 to 6 for one of the VDI's and 7 for the program's
;; own.
SetLineStyle = $E0BB40

;; The VDI's function 16, `vsl_width`: sets how wide lines are, which is an odd number of pixels up to <ThickestLine>.
SetLineWidth = $E0BB8A

;; The VDI's function 108, `vsl_ends`: sets how lines start and end, `LineEnd`.
SetLineEnds = $E0BBEA

;; The VDI's function 17, `vsl_color`: sets the color of lines.
SetLineColor = $E0BC46

;; The VDI's function 19, `vsm_height`: sets how high markers are, which is a multiple of the smallest one's height. It
;; keeps the height that was asked for, within the limits, and answers with the size that markers get.
SetMarkerHeight = $E0BC96

;; The VDI's function 18, `vsm_type`: sets the marker, 1 to 6: a point, a plus sign, a star, a square, a cross or a
;; diamond. Others get the star.
SetMarkerKind = $E0BD22

;; The VDI's function 20, `vsm_color`: sets the color of markers.
SetMarkerColor = $E0BD72

;; The VDI's function 23, `vsf_interior`: sets what to fill with, `FillKind`.
SetFillKind = $E0BDC8

;; The VDI's function 24, `vsf_style`: sets the number of the pattern, 1 to 24, or of the hatching, 1 to 12.
SetFillPattern = $E0BE14

;; The VDI's function 25, `vsf_color`: sets the color to fill with.
SetFillColor = $E0BE7C

;; The VDI's function 28, `vrq_locator` and `vsm_locator`: puts the pointer at a place, and asks for its place. When
;; asked to wait, it shows the pointer and waits for a button's change or a key. Otherwise it answers with whatever is
;; there: the number of points answered says whether the mouse has moved, and that of words whether a button has changed
;; or a key was pressed.
GetLocator = $E0BECC

;; The VDI's function 122, `v_show_c`: shows the mouse's pointer. When asked to by a word of 0, it does so however often
;; the pointer was hidden.
ShowPointerCall = $E0BFE8

;; The VDI's function 123, `v_hide_c`: hides the mouse's pointer.
HidePointerCall = $E0C010

;; The VDI's function 29, `vrq_valuator` and `vsm_valuator`: does nothing, as there is no valuator.
GetValuator = $E0C01E

;; The VDI's function 30, `vrq_choice` and `vsm_choice`: asks for the choice device, which there isn't one of. Because
;; of <AskValuator>, the answer is always 1. In TOS 1.02 <AskValuator> doesn't set D0, so the call may wait for ever or
;; answer what D0 had.
GetChoice = $E0C026

;; The VDI's function 31, `vrq_string` and `vsm_string`: reads characters from the keyboard. When asked to wait, it does
;; so up to Control-M or as many characters as the call allows, and otherwise it takes the ones that are there. With a
;; number below 0, the answer has the keys' numbers in the words' high bytes, and Control-M doesn't end the wait, as its
;; word is compared whole.
GetText = $E0C0B0

;; The VDI's function 128, `vq_key_s`: tells which of the keyboard's shift keys are down.
GetShiftKeysCall = $E0C190

;; The VDI's function 32, `vswr_mode`: sets how to draw, `WriteModes` and 1.
SetWriteMode = $E0C1B4

;; The VDI's function 33, `vsin_mode`: sets how an input device answers, `InputMode` and 1. The device is 1 for the
;; locator, 2 for the valuator, 3 for the choice device and 4 for the keyboard.
SetInputMode = $E0C20E

;; The VDI's function 115, `vqin_mode`: tells how an input device answers. The answer is `InputMode`, one less than what
;; `vsin_mode` was given.
GetInputMode = $E0C27A

;; The VDI's function 104, `vsf_perimeter`: sets whether filled shapes get an outline.
SetFillOutline = $E0C2DE

;; The VDI's function 113, `vsl_udsty`: sets the program's own pattern for lines.
SetOwnLineStyle = $E0C324

;; The VDI's function 129, `vs_clip`: sets the rectangle to draw in, cut to the screen, or that there is none.
SetClip = $E0C33C

;; Changes two corners of a rectangle, so that they are the left one and the right one, and orders their lines.
;; In: a7 = the stack, with the return address, the corners' address, a long, and 1 to have the upper line first or 0 to
;;   have the lower one first, a word
OrderCorners = $E0C3E0

;; The VDI's function 109, `vro_cpyfm`: copies a rectangle of a form to another one, with a rule for each pair of
;; pixels.
CopyForm = $E0C42C

;; The VDI's function 121, `vrt_cpyfm`: copies a rectangle of a form of one plane to one with more, with colors for its
;; pixels.
CopyFormInColors = $E0C45E

;; The VDI's function 114, `vr_recfl`: fills a rectangle.
FillRectangle = $E0C496

;; The VDI's function 1, `v_opnwk`: prepares the screen and the tables about it for the resolution, and opens the first
;; workstation. The number of the device says the resolution, see <SetScreenMode>.
OpenScreen = $E0C516

;; The VDI's function 102, `vq_extnd`: answers what `v_opnwk` does, or when asked with a word that isn't 0, what else
;; there is to know about the screen.
GetDetails = $E0C74A

;; The VDI's function 2, `v_clswk`: closes the screen, and all workstations but the first.
CloseScreen = $E0C812

;; The VDI's function 6, `v_pline`: draws lines from each point to the next. Lines of one pixel can have a pattern, and
;; wider ones are filled shapes.
DrawLines = $E0C85A

;; The VDI's function 7, `v_pmarker`: draws a marker at each point, with the lines from <MarkerLists>. The settings for
;; lines are changed meanwhile.
DrawMarkers = $E0C8F4

;; The VDI's function 9, `v_fillarea`: fills a polygon.
FillPolygonCall = $E0CA3A

;; The VDI's function 11: draws one of ten shapes, by the number in <ControlArray::SUBFUNCTION>.
DrawShape = $E0CA46

;; The VDI's function 35, `vql_attributes`: tells the style, the color and how to draw, and as a point the width.
GetLineSettings = $E0CBF6

;; The VDI's function 36, `vqm_attributes`: tells the kind, the color and how to draw, and as a point the height. The
;; kind is 1 less than what `vsm_type` was given.
GetMarkerSettings = $E0CC52

;; The VDI's function 37, `vqf_attributes`: tells the kind, the color, the pattern, how to draw and whether there is an
;; outline.
GetFillSettings = $E0CCB2

;; Draws lines of one pixel from each point to the next, with <LineMask> and the color in <ColorBit0> and on.
;; In: CallControl, PointInput = the number of points and the points
DrawPolyline = $E0CD04

;; Cuts a line to the rectangle to draw in. As long as an end is outside, it goes to where the line crosses one of the
;; edges that it is beyond.
;; In: X1, Y1, X2, Y2 = the line's ends
;; Out: d0 = 1, or 0 when no part of the line is inside; X1, Y1, X2, Y2 = the ends of the part
ClipLine = $E0CD8E

;; Tells beyond which edges of the rectangle to draw in a point is.
;; In: a7 = the stack, with the return address, the column and the line, words
;; Out: d0 = bit 0 for the left edge, bit 1 for the right one, bit 2 for the upper one and bit 3 for the lower one, set
;;   when the point is beyond it
FindSides = $E0CF0A

;; Fills a polygon, line by line from its lowest one up, but for its uppermost line, and draws its outline if that is
;; set. The room for the points must have a place for one more, the first again.
;; In: CallControl, PointInput = the number of points and the points
FillPolygon = $E0CF62

;; Draws a rectangle with round corners as a polygon of 20 points, filled or not. Each corner has five points, at 0,
;; 22.5, 45, 67.5 and 90 degrees of an ellipse.
;; In: a5 = the address in <PointInput>, of two corners of the rectangle
DrawRoundedBox = $E0D0EA

;; `v_arc` and `v_pieslice`: draws an arc of a circle, or fills it with the two lines to the center. The radius is in
;; the fourth point, and the angles are the words given, counterclockwise from the right.
DrawCircleArc = $E0D494

;; Chooses the number of straight pieces for an arc: a quarter of the larger radius, from 32 to 128. Its angle doesn't
;; count.
;; In: RadiusX, RadiusY = the radii
;; Out: ArcSteps = the number
SetArcSteps = $E0D51A

;; `v_ellarc` and `v_ellpie`: draws an arc of an ellipse, or fills it with the two lines to the center. The radii are
;; the second point.
DrawEllipseArc = $E0D57A

;; Draws an arc's line, or fills it: an arc on its own, a slice with its center as another corner, or a whole circle or
;; ellipse. One that is outside the rectangle to draw in is left out.
;; In: CenterX, CenterY, RadiusX, RadiusY, ArcStart, ArcSpan, ArcEnd, ArcSteps = the arc
DrawArc = $E0D604

;; Writes a point of an arc among the points.
;; In: a7 = the stack, with the return address and the point's place as the number of its first word, a word; ArcAngle =
;;   its angle
MakeArcPoint = $E0D77A

;; Sets the workstation's pattern to fill with, by <Workstation::FILL_KIND> and <Workstation::FILL_INDEX>. The patterns
;; and hatchings are in two tables each, with the mask for a line's number before the first pattern.
ChoosePattern = $E0D80C

;; Prepares <RoundHalves> for a wide line: how far a circle as wide as the line reaches to the side on each line from
;; its middle on.
MakeRoundEnd = $E0D8EA

;; Draws lines of more than one pixel from each point to the next: each is a filled rectangle, with a circle at the
;; points between two lines, and at the first and last point when the end isn't <LineEnd::SQUARE>.
;; In: CallControl, PointInput = the number of points and the points
DrawWideLines = $E0DA04

;; Finds the point of a wide line's round end that is in a direction from its middle. The two words of the direction
;; become the point's distance from the middle.
;; In: a7 = the stack, with the return address, and the addresses of the direction's two parts, across and down, longs
FitToRoundEnd = $E0DBEE

;; Gives a distance the signs that it has in a quarter of the circle. As it changes each sign or leaves it, it also
;; takes them away.
;; In: a7 = the stack, with the return address, the quarter from 1 to 4, the parts across and down, words, and the
;;   addresses for the two answers, longs
TurnToQuarter = $E0DD2E

;; Draws a circle as wide as a wide line, with horizontal lines from the middle on up and down.
;; In: a7 = the stack, with the return address, the column and the line of the middle, words
DrawRoundEnd = $E0DDA4

;; Has shapes filled for a wide line or an arrow: solid, with the lines' color, and with an outline, whose lines have no
;; special ends. <RestoreFillSettings> undoes it, but for <PatternPlace>, <PatternMask>, <PatternPlanes> and <LineMask>,
;; which the next call sets anyway.
KeepFillSettings = $E0DEAC

;; Undoes <KeepFillSettings>.
RestoreFillSettings = $E0DF18

;; Draws the arrows at the first and the last point of a line, and moves these points to where the arrows start.
;; In: CallControl, PointInput = the number of points and the points
DrawArrows = $E0DF50

;; Draws an arrow whose point is an end of a line. It is 8 pixels long for a thin line, and else three times as long as
;; the line is wide, less 1, and as wide as it is long. When no point of the line is that far away, it isn't drawn.
;; In: a7 = the stack, with the return address, the address of the end's point, a long, and the words from there to the
;;   next point, 2 or -2, a word
DrawArrow = $E0DFEC

;; Sets the settings of <CurrentWorkstation> as the call that opens it asks for, and answers with <DeviceTable> and
;; <DeviceSizes>. The words are the device's number, the lines' style and color, the marker and its color, the typeface,
;; which doesn't count here, the text's color, what to fill with, its pattern and color, and which way the coordinates
;; count.
SetDefaults = $E0E258

;; The VDI's function 100, `v_opnvwk`: opens a workstation on the screen that the first one has. The handle is 0 when
;; there isn't enough memory.
OpenWorkstation = $E0E468

;; The VDI's function 101, `v_clsvwk`: closes a workstation and gives back its memory. The first one stays.
CloseWorkstation = $E0E4FA

;; The VDI's function 112, `vsf_udpat`: sets the program's own pattern to fill with: 16 words for all planes, or 16 for
;; each plane. With another number of words it does nothing.
SetOwnPattern = $E0E550

;; The VDI's function 8, `v_gtext`: draws text. <DrawFastText> does it when the font's characters are 8 pixels wide and
;; the text has no effects, isn't turned or scaled and starts at its place, and otherwise each character goes through
;; <DrawCharacter>. <DrawJustified> comes here too, with its text's room for blanks and letters set.
DrawTextCall = $E0E5AC

;; Goes through the fonts in <FontLists>: finds the one to start with, the smallest and the largest size, and the number
;; of sizes and typefaces, and brings each font's words into the processor's order.
StartFonts = $E0ECC2

;; The VDI's function 12, `vst_height`: sets the height of the text, from the base line to the top of the cell. It takes
;; the largest font of the typeface that isn't higher, or the first one, and makes the size that was asked for from it.
SetTextHeight = $E0EDF6

;; Copies a typeface's name.
;; In: a7 = the stack, with the return address, and the addresses to copy from and to, longs
CopyName = $E0EF14

;; Makes <Workstation::SCALED_FONT> from the workstation's font and <ScaleStep>, and has the workstation use it. The
;; size in points is always written as twice the font's, which is only right when the text's size is doubled.
;; Out: CurrentFont = the new header
MakeScaledHeader = $E0EF3C

;; The VDI's function 107, `vst_point`: sets the size of the text in points. It takes the largest font of the typeface
;; that isn't larger, or the first one, or one at twice its size when that comes nearer.
SetTextPoints = $E0F08C

;; The VDI's function 106, `vst_effects`: sets the effects of the text, `TextEffect`.
SetTextEffects = $E0F1D2

;; The VDI's function 39, `vst_alignment`: sets where a text's place is on it: across it `TextAlign`, and down it 0 for
;; the base line, 1 for the top of the small letters, 2 for that of the high ones, 3 for the bottom of the cell, 4 for
;; the lowest part of a letter, and 5 for the top of the cell.
SetTextAlignment = $E0F206

;; The VDI's function 13, `vst_rotation`: sets the angle of the text, rounded to a multiple of 90 degrees. From 315
;; degrees on it becomes 360 and not 0, which <DrawTextCall> has no place for: the text comes out where the last one
;; ended.
SetTextAngle = $E0F262

;; The VDI's function 21, `vst_font`: sets the typeface, and with it the size as before. One that there isn't becomes
;; the VDI's own. With coordinates that count from the bottom, <SetTextHeight> takes the size as a line of the screen,
;; and a wrong one comes out.
SetTypeface = $E0F29C

;; The VDI's function 22, `vst_color`: sets the color of text.
SetTextColor = $E0F380

;; The VDI's function 38, `vqt_attributes`: tells the typeface, the color, the angle, the alignment and how to draw, and
;; as points the sizes of characters and cells. The last word is `WriteModes`, one less than what `vswr_mode` was given,
;; unlike in the functions 35 to 37.
GetTextSettings = $E0F3D0

;; The VDI's function 116, `vqt_extent`: tells the four corners of the box that a text needs, counterclockwise from the
;; left lower one of the text, with the coordinates counted from the box's corner upwards.
;; Out: TextLength, TextLines = the text's length and its lines
GetTextExtent = $E0F44A

;; The VDI's function 117, `vqt_width`: tells the width of a character's cell, and how far it moves to the left and to
;; the right. A character that the font hasn't got is answered with -1.
GetCharacterWidth = $E0F606

;; The VDI's function 130, `vqt_name`: tells the number of the typeface at a place in <FontLists>, from 1 on, and its
;; name, a word for each character. Past the last one it is the VDI's own.
GetTypefaceName = $E0F6DE

;; The VDI's function 131, `vqt_fontinfo`: tells the font's first and last character, the widest cell, the distances of
;; the lines from the base line, and what the effects add.
GetFontDistances = $E0F76E

;; `v_justified`: draws a text that is as long as asked for. The words say whether the blanks and whether the characters
;; may be made wider or narrower, and the text follows them.
DrawJustified = $E0F7FC

;; The VDI's function 119, `vst_load_fonts`: takes the fonts that GDOS or the program has loaded, with the room for
;; effects that they need, and answers with the number of typefaces. The workstation keeps the first ones that it gets:
;; another call does nothing, and answers 0.
LoadFonts = $E0FB18

;; The VDI's function 120, `vst_unload_fonts`: forgets the fonts that were loaded, and goes back to the VDI's own room
;; for effects.
UnloadFonts = $E0FBAC

;; How far the second buffer is from the start of <TextRoom>, in bytes.
SecondTextRoom = $E0FBE0

;; <ScaleStep> for a change of size, and <ScalesUp>. For a larger size it is what is added as a fraction of the size
;; from which it is made, and for a smaller one the new size as such a fraction, in 65536ths.
;; In: a7 = the stack, with the return address, the size that there is and the size that is wanted, words
;; Out: d0 = the step, or <DOUBLE_SIZE> for twice the size or more; ScalesUp = whether text is made larger
GetScaleStep = $E0FBE2

;; Scales a length by <ScaleStep>. It becomes at least 1, unless it is 0.
;; In: a7 = the stack, with the return address and the length, a word
;; Out: d0 = the length
ScaleLength = $E0FC14

;; Draws a character, the one at <SourceX> and <SourceY> in the font's picture. The line-A routine 8 is this one too.
;; In: SourceX and the variables after it, WriteMode, Clips and the four after it, ScreenPlanes = the character, how to
;;   draw it, and where; ScaleSum = $8000 before the first character of scaled text
;; Out: TextX, TextY = the next character's place; ScaleSum = the next character's
;; Uses: d0-d7, a0-a4
DrawCharacter = $E0FC66

;; <DrawCharacter> with the blitter.
;; In: a6 = <ScreenPlanes>; a7 = the stack, with A5, A6 and <DrawCharacter>'s return address
BlitText = $E0FC78

;; For 1 to 4 planes: the bytes from a word on the screen to the next of the same plane. There is no screen with 3.
PlaneSteps = $E101F0

;; The last run of <BlitText>, onto the screen.
;; In: a0 = the source's word with the start of the last line; a4 = <BlitText>'s frame, `TextJob`; a5 =
;;   <BlitterControl>; a6 = <ScreenPlanes>; d0 = the first column in the source; d3 = the width less 1; d4 = the last
;;   column; d7 = the lines less 1
BlitToScreen = $E101F4

;; <ColumnShifts> again.
TextColumnShifts = $E102D0

;; <BlitToScreen> for a character that nothing is cut off from. It takes what <BlitToScreen> does.
BlitUncut = $E102D8

;; For 0 to 16 pixels, a word with so many bits set, from the left.
FirstPixels = $E10362

;; Copies a rectangle of pixels from a character's picture or a buffer, from the last line up, and slants it on the way.
;; In: a0 = the source's word with the start of the last line; a1 = the target's; a4 = `TextJob`, with the lines,
;;   distances and colors; a5 = <BlitterControl>; d0 = the source's first column; d4 = its last; d2 = the target's first
;;   column; d6 = its last
;; Uses: d0-d7, a0, a1
BlitPicture = $E10384

;; The control word and skew for <BlitPicture>. The first two are for when the source and the target have different
;; numbers of words, and the second and fourth for pixels that move to the left.
TextControls = $E1049E

;; Copies lines to each of the planes, each time from the same source. It starts at `BlitPlanes::Count`.
;; In: a0 = the source; a1 = the target; a4 = `TextJob`; a5 = <BlitterControl>; d2 = the background's color; d3 = the
;;   text's color; d4 = the lines; d5 = the planes; d7 = the control word
;; Uses: d2, d3, d5, d6, a1
BlitPlanes = $E104A6

;; The rules for text (`LogicRules`), four for each way to draw: for the plane's bits of the text's color and the
;; background's 0 and 0, 0 and 1, 1 and 0, and 1 and 1. After the four of `WriteModes`, from <LOGIC_MODES> on, come the
;; 16 rules themselves.
TextRules = $E104D4

;; Copies the character in groups of lines and moves each group by a pixel more to the right than the one below it. A
;; line ends a group when the bit for it in <TextJob::SKEW_MASK> is set.
;; In: a0 = the source; a1 = the target; a4 = `TextJob`; a5 = <BlitterControl>, set for the last line; d7 = the control
;;   word
;; Uses: d0-d7, a0, a1
SkewText = $E10546

;; Has <SkewText>'s next group start a pixel further to the right, for a source of one word a line. The masks move by a
;; pixel, with which the target can get a word more at the end or one less at the start.
;; In: d0 = the masks; d7 = the control word; a1 = the target; a4 = `TextJob`; a5 = <BlitterControl>
;; Out: d0, d7, a1 = the same for the next group
;; Uses: d6
SkewNarrow = $E105A0

;; <SkewNarrow> for a source of two words a line, whose last column is further left in its word than its first when the
;; target has more than one word. Its sides may each be in the target's one word or in two. It takes and leaves what
;; <SkewNarrow> does.
;; Uses: d6
SkewTwoWords = $E105FC

;; <SkewNarrow> for a target of more than one word and a source of more than two, whose last column is further left in
;; its word than its first. It takes and leaves what <SkewNarrow> does.
;; Uses: d6
SkewWideOver = $E10658

;; <SkewWideOver> for a source of two words or more whose last column isn't further left in its word than its first. It
;; takes and leaves what <SkewWideOver> does.
;; Uses: d6
SkewWide = $E106B8

;; Makes a line of a character larger or smaller, by <ScaleStep>.
;; In: a0 = the line's word with the first pixel; a1 = where the line goes; a6 = <ScreenPlanes>; d1 = the bytes from
;;   there to the next line; d2 = <ScaleStep>; d3 = the first pixel's bit; d4 = <FIRST_PIXEL>, the target's first bit;
;;   d7 = bit 31 set to make it larger; ScaleSum = the fraction to start with; TextWidth = the pixels
;; Out: a1 = the next line's place
;; Uses: d0, a2
ScaleRow = $E10714

;; The end of <DrawFastText> when the text isn't for it.
;; In: a7 = the stack, with A5 and the return address
;; Out: d0 = 0; a5 = what the stack had
RefuseFastText = $E10774

;; Draws a text whose characters are 8 pixels wide and start at a byte. The caller has made sure that it has no effects,
;; isn't turned or scaled and starts at its place.
;; In: TextX, TextY, TextHeight = the text's left upper corner and its lines; IntegerInput = the characters, whose
;;   number <CallControl> has. How to draw is in <FontData>, <FontBytes>, <TextFront>, <WriteMode>, <Clips> and the four
;;   after it
;; Out: d0 = 1, or 0 when a part of the text may be cut off or it doesn't start at a byte: then nothing is drawn
;; Uses: d0-d7, a0-a4
DrawFastText = $E1077A

;; <DrawFastText> with the blitter, which takes the pictures from the font a byte wide.
;; In: a5 = <FontData>; a7 = the stack, with A5 and the return address; d0 = the column; d1 = the line; d2 = the number
;;   of characters; d3 = the height
;; Out: d0 = 1; a5 = what the stack had
;; Uses: d0-d7, a0-a4
BlitFastText = $E107CE

;; <ColumnShifts> again, for 1 to 4 planes.
FastColumnShifts = $E10820

;; Nothing uses these.
UnusedShifts = $E10824

;; The rules (`LogicRules`) for fast text, two for each of `WriteModes`: for a plane whose bit of the text's color is 0,
;; and for one with 1. The background has the color 0.
FastTextRules = $E1082A

;; What to write of a word at the target, for the source's and the target's place: both in left bytes, the target in a
;; right one, the source in a right one, and both.
FastTextMasks = $E10832

;; <BlitterSourceStep> for the same: a source in a right byte moves to the left, which takes a negative step.
FastTextSteps = $E1083A

;; The control word for the same, and how far the pixels move.
FastTextControls = $E10842

;; Draws the characters. It starts at `BlitFastCharacters::Count`.
;; In: a0 = the font's picture; a2 = the characters, words; a4 = <BlitterControl>; a7 = the stack, with A5 and the
;;   return address; d1 = the address on the screen; d2 = the number of characters; d3 = the height; d4 = <WriteMode>;
;;   d5 = the planes less 1; d6 = the color
;; Out: d0 = 1; a5 = what the stack had
;; Uses: d1, d2, d7, a1-a3
BlitFastCharacters = $E1084A

;; Calls GEMDOS for compiled code: the call's number and arguments are where they would be for the trap, and only the
;; return address has to go.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer
;; Uses: d0-d2, a0-a2
CallGemdosFromC = $E108AC

;; Exchanges the bytes in each word of a font's picture.
;; In: FontData = the picture's address; FontBytes = the bytes across it; TextHeight = its lines
;; Uses: d0, d1, a0
SwapFontBytes = $E108BC

;; The line-A routine 1: draws a pixel.
;; In: PointInput = the address of its place; IntegerInput = that of its color
;; Uses: d0-d3, a0, a1
PutPixel = $E108DE

;; The line-A routine 2: answers with a pixel's color.
;; In: PointInput = the address of its place
;; Out: d0 = the color
;; Uses: d1-d3, a0
GetPixel = $E10926

;; <DrawPatternRow> for compiled code.
;; In: a7 = the stack, with the return address, and the first column, the last and the line, words
;; Uses: d0-d7, a0-a5
FillRow = $E10964

;; Looks along a line from a pixel to both sides for the last pixels of the same color, for the contour fill. The search
;; ends at the rectangle to draw in at the latest.
;; In: a7 = the stack, with the return address, the column and the line, words, and the addresses of two words for the
;;   first column and the last
;; Out: d0 = 1 when the color is one to fill, by <FillsOneColor> and <FillLimit>, else 0; also 0 for a line outside of
;;   the rectangle, for which the words aren't written; d2 = the color, but not for such a line
;; Uses: d1-d7, a0-a5
SeekEnds = $E10976

;; The end of <DrawRectangle> when nothing of it is to be drawn: writes the corners to <X1> and what follows. Some of
;; their sides may already be cut.
;; In: a0 = <X1>; d4, d5, d6, d7 = the values for <X1>, <Y1>, <X2> and <Y2>
RefuseRectangle = $E10A60

;; The line-A routine 5: fills a rectangle with a pattern. The part of it in the rectangle to draw in is put into <X1>
;; and what follows.
;; In: X1, Y1, X2, Y2 = the left upper and the right lower corner; PatternPlace = the pattern, with <PatternMask> and
;;   <PatternPlanes>. How to draw is in <WriteMode>, <ColorBit0> and on, <Clips> and the four after it
;; Uses: d0-d7, a0-a5
DrawRectangle = $E10A66

;; <DrawRectangle> with the blitter.
;; In: a2 = <ScreenPlanes>; d0 = the number of the first word of a line; d1 = the words less 1; d4 = the bits to draw in
;;   the first word; d6 = the bits to draw in the last; d5 = the first line; d7 = the last line
;; Uses: d0-d7, a0-a5
BlitRectangle = $E10ADC

;; Takes a packet of the mouse from the keyboard: the routine at <MouseRoutine>. It keeps the buttons and the place, and
;; calls <UserButton> for a change of the buttons, and <UserMotion> and <UserPointer> for a movement.
;; In: a0 = the packet: a byte of $F8 to $FB, whose bits 0 and 1 are the right and the left button, and the movements
;;   across and down, bytes
FollowMouse = $E10C32

;; Limits a place to the screen.
;; In: d0 = the column; d1 = the line
;; Out: d0, d1 = the same, or the nearest on the screen
KeepOnScreen = $E10CD8

;; What <UserPointer> is at the start: has the next vertical blanking draw the pointer in its new place.
;; In: d0 = the column; d1 = the line
;; Uses: a0
AskForPointer = $E10D06

;; Draws the pointer in its new place, if it has moved and is shown. The first routine in the list of the vertical
;; blanking's.
;; Uses: d0-d7, a0-a6
DrawPointerAtBlanking = $E10D1E

;; The VDI's function 125, `vex_butv`: sets <UserButton>, and answers with the address that it had. The routine gets the
;; buttons in D0.
;; Uses: a0
ExchangeButtonRoutine = $E10D64

;; The VDI's function 126, `vex_motv`: sets <UserMotion>, and answers with the address that it had. The routine gets the
;; place in D0 and D1.
;; Uses: a0
ExchangeMotionRoutine = $E10D7C

;; The VDI's function 127, `vex_curv`: sets <UserPointer>, and answers with the address that it had. The routine gets
;; the place in D0 and D1.
;; Uses: a0
ExchangePointerRoutine = $E10D94

;; The line-A routine 13: draws a form of 16 by 16 pixels, the pointer or a program's own, and saves what is under it.
;; In: a0 = the form: words with the column and the line of its hot spot, with 1 or -1 as <PointerMode> has it, with the
;;   mask's and the form's color, and then <PointerForm>; a2 = the room for what is saved, as from <PointerSaveLines>
;;   on: 8 bytes and up to 64 for each plane; d0 = the hot spot's column on the screen; d1 = its line
;; Uses: d0-d7, a0-a6
DrawPointer = $E10DAC

;; For a form on two words, on the second of them and on the first: the routine that writes a line, and the end of its
;; loop.
PointerWriters = $E10E78

;; Draws the pointer in each plane. It starts at `DrawPointerPlanes::Count`.
;; In: a0 = the form's first line to draw; a1 = its place on the screen; a2 = the room for what is saved; a3 = the
;;   routine that moves a line; a5, a6 = the entries of <PointerWriters>; a7 = the stack, with the rules' offset, the
;;   form's color and the mask's, words that are taken away, and the return address; d1 = the lines; d2 = the planes; d3
;;   = the bytes from the first word to the second; d4 = the bytes from a line to the next; d5 = the lines; d6 = the
;;   pixels to move by; d7 = the same as A1
;; Uses: d0-d2, d5, d7, a0-a2, a4
DrawPointerPlanes = $E10E90

;; How the form is put into the screen's pixels: for the plane's bits of the form's color and the mask's 0 and 0, 0 and
;; 1, 1 and 0, and 1 and 1; and the same four for a pointer that inverts.
PointerRules = $E10EC4

;; Draws the form's lines on two words.
;; In: d5 = the lines; a0 = the form; a1 = the place on the screen; a2 = the room for what is saved; a3, a4, a5 = the
;;   routines that go on, the last to `DrawWideLine::Write`; d3 = the bytes to the second word; d4 = the bytes to the
;;   next line; d6 = what the first of them moves by
;; Uses: d0-d2, d5, a0-a2
DrawWideLine = $E10EE4

;; <DrawWideLine> for a form that only has its second word on the screen. It takes what <DrawWideLine> does.
;; Uses: d0-d2, d5, a0-a2
DrawSecondWord = $E10F00

;; <DrawWideLine> for a form that only has its first word on the screen. It takes what <DrawWideLine> does.
;; Uses: d0-d2, d5, a0-a2
DrawFirstWord = $E10F10

;; Moves a line of the form and of its mask from the second word of two to the left.
;; In: a0 = the line; a4 = the routine that goes on; d6 = the pixels
;; Out: d0 = the mask; d1 = the form; a0 = the next line
MoveLineLeft = $E10F24

;; Moves a line of the form and of its mask from the first word of two to the right.
;; In: a0 = the line; a4 = the routine that goes on; d6 = the pixels
;; Out: d0 = the mask; d1 = the form; a0 = the next line
MoveLineRight = $E10F32

;; Clears the pixels of the mask and of the form.
;; In: d0 = the mask; d1 = the form; d2 = the pixels; a5 = the routine that goes on
;; Out: d2 = the pixels to write
;; Uses: d0, d1
ClearBoth = $E10F44

;; Sets the pixels of the mask, and then clears those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d1
SetMaskClearForm = $E10F4C

;; Clears the pixels of the mask, and then sets those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d0
ClearMaskSetForm = $E10F54

;; Sets the pixels of the mask and of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
SetBoth = $E10F5C

;; Inverts the pixels of the form, and then clears those of the mask; in TOS 1.00 it inverts those of the mask and
;; clears those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d0, d1
InvertFormClearMask = $E10F62

;; Sets the pixels of the mask, and then inverts those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
SetMaskInvertForm = $E10F6A

;; Clears the pixels of the mask, and then inverts those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d0
ClearMaskInvertForm = $E10F70

;; Inverts the pixels of the mask, and then sets those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
InvertMaskSetForm = $E10F78

;; The line-A routine 12: puts back what was saved from under a form, if anything is.
;; In: a2 = the room with it, as from <PointerSaveLines> on
;; Uses: d2-d5, a0-a5
UndrawPointer = $E10F7E

;; The line-A routine 10: takes the pointer from the screen when it is hidden for the first time, and counts how often.
;; Uses: d2-d5, a0-a5
HidePointer = $E1104E

;; The line-A routine 9: takes back one <HidePointer>, and draws the pointer when that was the last.
;; Uses: d0-d7, a0-a5
ShowPointer = $E1106C

;; The VDI's function 111, `vsc_form`, and the line-A routine 11: gives the pointer a form. From TOS 1.04 on the next
;; vertical blanking draws it, and before when the pointer next moves or is shown.
;; In: IntegerInput = the address of the form: words with the column and the line of the hot spot, with 1 or -1 as
;;   <PointerMode> has it, with the mask's and the form's color, and then 16 words of the mask and 16 of the form
;; Uses: d0, a0, a1
SetPointerForm = $E110B4

;; Puts the pointer to a place, for compiled code.
;; In: a7 = the stack, with the return address and the column and the line, words
;; Uses: d0, d1, a0
SetPointerPlace = $E11148

;; The VDI's function 124, `vq_mouse`: answers with the mouse's buttons and the pointer's place.
;; Uses: d0, a0, a1
SampleMouse = $E11168

;; What `Initmous` is given for the VDI's mouse (`MouseSettings`): lines from the top, no special use of the buttons,
;; and every step counts.
PointerParameters = $E1119A

;; The pointer to start with, an arrow, as <SetPointerForm> gets it: its hot spot, the 1, the colors of the mask and the
;; form, and then the mask and the form.
ArrowForm = $E1119E

;; The line-A routine 14: copies a rectangle of a form to another form. With <CopiesTransparent> 0 it does what
;; `vro_cpyfm` is for, and otherwise `vrt_cpyfm`. When the target is the screen, it keeps to the rectangle to draw in.
;; In: CallControl = the call, with the two forms' addresses (`MemoryForm`); IntegerInput = the rule (`LogicRules`),
;;   with 16 added when <PatternPlace>'s pattern masks the source, or 1 to 4, which is `WriteModes` with 1 added, and
;;   then the color of the pixels that are set and that of the others; PointInput = the source's two corners and the
;;   target's
;; Uses: none
CopyRaster = $E111E8

;; The line-A routine 7: copies a rectangle of pixels as a program's block says. The last 24 bytes of the block are for
;; the copy's own use. Without the blitter the block's planes, colors and pattern are changed too.
;; In: a6 = the block: `CopyJob`'s words up to <CopyJob::PATTERN_MASK>, and room for the rest
;; Uses: d0-d7, a0-a6
CopyBits = $E1149C

;; `FirstPixels` of the VDI again: for 0 to 16 pixels, a word with so many bits set, from the left.
CopyFirstPixels = $E114F2

;; Copies a rectangle of pixels with the blitter, one plane after the other. When the target has the higher address, it
;; goes from the end to the start, so that the two may overlap.
;; In: a6 = `CopyJob`, up to <CopyJob::PATTERN_MASK>, and with the last columns and lines of the source and the target;
;;   d0 = the first column to copy; d4 = the last; d2 = the first column to write; d6 = the last
;; Uses: d0-d7, a0-a5
CopyWithBlitter = $E11514

;; The control word and skew for <CopyWithBlitter>. Four each for the way from the end, for the way from the start and,
;; twice, for one word a line: for different numbers of words and pixels that move to the right or stay, for the same
;; and to the left, and the two for equal numbers of words.
CopyControls = $E11638

;; Starts the blitter for each plane.
;; In: a0 = the source; a1 = the target; a5 = <BlitterControl>, whose masks and distances are set; a6 = `CopyJob`; d7 =
;;   the control word
;; Uses: d0-d7, a0-a4
CopyPlanes = $E11658

;; <CopyPlanes> with any other pattern: a line at a time, with a halftone of one word. It takes what <CopyPlanes> does,
;; and what that has set, <BlitterInput> too.
;; In: d2 = the background's color; d3 = the color; d4 = the lines; d5 = the planes; d6 = the low word of the pattern's
;;   address; a2, a3 = the bytes from a plane to the next, of the source and the target
;; Uses: d0-d7, a0-a4
CopyByLine = $E11700

;; The VDI's function 103, `v_contourfill`: <FillContour>, which nothing ends early.
FillContourCall = $E11776

;; The line-A routine 15: fills an area with the pattern, from a pixel on.
;; In: PointInput = the address of the pixel's place; IntegerInput = that of the color of the area's border, or of a
;;   negative word to fill what has the pixel's own color; CurrentWorkstation = the color to fill with; WriteMode = how
;;   to draw, with the pattern from <PatternPlace> on; ClipLeft = the rectangle to draw in, with <ClipTop>, <ClipRight>
;;   and <ClipBottom>, which is always kept to; FillAbort = a routine that is called now and then, and ends the fill
;;   when it answers with anything but 0
;; Uses: d0-d6, a0-a5
FillContour = $E1178A

;; Takes the free places from the queue's end, and goes back to its start when <FillNext> is at the end. Then it asks
;; <FillAbort> whether to go on.
;; Uses: d0, a0
TrimQueue = $E11C56

;; Finds the piece at a pixel and puts it into the queue, unless it is waiting there for the way back: then nothing is
;; left to do from either side, and it is drawn and taken out.
;; In: a7 = the stack, with the return address, the pixel's column and its line with <COMES_FROM_ABOVE> or without it,
;;   words, and the addresses of words for the piece's first column, its last, and whether it was in the queue
;; Out: d0 = 1 when the piece is new in the queue, or else 0
;; Uses: d1-d7, a0-a5
LookAt = $E11CB0

;; The VDI's function 105, `v_get_pixel`: answers with a pixel's bits on the screen, and with the number of its color.
AskPixel = $E11E6C

;; The VDI's function 110, `vr_trnfm`: turns a form whose planes follow each other into one with the screen's order of
;; words, or back.
TransformForm = $E11EC6

;; <TurnForm> within the same memory. Each word is taken out and put where it belongs, and all words between move on by
;; one.
;; In: a0 = the form; d0, d1 = as for <TurnForm>
;; Uses: d0-d4, d7, a0-a2
TurnInPlace = $E11F14

;; Copies groups of words, so that the first words of all groups come first, then the second ones, and so on.
;; In: a0 = the form; a1 = the room for the other; d0 = the words of a group; d1 = the groups
;; Uses: d1, d3, d4, a0-a2
TurnForm = $E11F48

;; The VDI's function 14, `vs_color`: sets a color of the palette, by its red, green and blue from 0 to 1000. What was
;; asked for is kept in <RequestedColors>.
SetPaletteColor = $E11F66

;; For 1 to 4 planes: the number of the last color. There is no screen with 3.
LastColors = $E11FF0

;; <SetPaletteColor> for a screen with one plane, which can only exchange black and white: it does when a color is asked
;; for that is one of the two, and leaves the palette as it is for any other.
;; In: a0 = the red, green and blue that are asked for, words; a1 = the color's place in <RequestedColors>; d0 = the
;;   color's number, 0 or 1; from TOS 1.06 on, a7 = the stack, with the low words of D3 and D4, in TOS 2.06 of D5 too,
;;   that <SetPaletteColor> has kept; in TOS 2.06, d5 = 0 for an ST's palette
;; Uses: d0-d2, a0, a1
SetMonochrome = $E11FF4

;; Makes a part of a color 0 when it is under the palette's first level, and 1000 when it is above the last but one.
;; In: d1 = the part
;; Out: d1 = the same, or 0 or 1000
RoundColor = $E12022

;; The VDI's function 26, `vq_color`: answers with a color's number and its red, green and blue, as they were asked for
;; or, when asked with a word that isn't 0, as the palette has them. The number is -1 for a color that isn't there.
AskColor = $E12038

;; What the palette's eight levels are of 1000, or the STE's 16.
PaletteLevels = $E120E2

;; Copies a rectangle of pixels, one plane after the other. When the target has the higher address, it goes from the end
;; to the start, so that the two may overlap.
;; In: a6 = `CopyJob`, up to <CopyJob::PATTERN_MASK>, and with the last columns and lines of the source and the target;
;;   d0 = the first column to copy; d4 = the last; d2 = the first column to write; d6 = the last
;; Uses: d0-d7, a0-a5
CopyWithoutBlitter = $E12102

;; The routines for one word that becomes one word, by the lowest two bits of the entry's number: to the left, to the
;; right, and the same exchanged for 8 pixels or more.
OneWordTakers = $E12222

;; For each way through a line, the routine for the first word and the one that follows.
WordTakers = $E12232

;; Copies each plane.
;; In: a0, a1 = the first words of the source and the target; a3, a4 = the entry of <WordTakers>; a6 = `CopyJob`; d2 =
;;   the bytes from a word of the source to the next; d3 = the same for the target; d4 = how far to turn the source; d6
;;   = the mask for the first word, and in the high word the last
;; Uses: d0, d1, d5, d7, a0-a2, a4, a5
CopyPlanesPlain = $E122B2

;; The routines of the rules (`LogicRules`), at their entries for a whole word. The one for <LogicRules::KEEP> isn't
;; there, and its address isn't used.
LogicRoutines = $E12342

;; A plane for <CopyPlanesPlain> whose rule doesn't look at the source: the lines are written without reading it.
;; In: a1 = the target's first word; a2 = the rule's routine; d0 = the rule; d3 = the bytes to the target's next word;
;;   d6 = the masks; d5 = the lines, in the high word, and the middle words of a line, or -1; a6 = `CopyJob`
WritePlane = $E12382

;; Gets the masks for a line's ends.
;; In: a6 = `CopyJob`
;; Out: d6 = the bits to write of the first word, and in the high word those of the last
;; Uses: d0
GetMasks = $E123AC

;; `FirstPixels` of the VDI again: for 0 to 16 pixels, a word with so many bits set, from the left.
PlainFirstPixels = $E123CE

;; Gets the address of a source's word.
;; In: a6 = `CopyJob`; d0 = the column; d1 = the line
;; Out: a0 = the address; d3 = the bytes from a line to the next
;; Uses: d0, d1
GetSourcePlace = $E123F0

;; Gets the address of a target's word.
;; In: a6 = `CopyJob`; d0 = the column; d1 = the line
;; Out: a1 = the address; d3 = the bytes from a line to the next
;; Uses: d0, d1
GetTargetPlace = $E12406

;; <CopyWithoutBlitter> for pixels that stay in their places in the words and aren't changed.
;; In: a6 = `CopyJob`; d4, d6 = the words of a line less 1, at least 2
;; Uses: d0-d7, a0, a1, a4, a5
CopyWords = $E1241C

;; Gets the line's word of the pattern, and goes on.
;; In: a5 = the routine that gets the source; a6 = `CopyJob`; d7 = the place in the pattern, in the high word
;; Out: d7 = the next line's place, in the high word, and the pattern's word
;; Uses: d0, d1
TakePattern = $E124E8

;; Gets a line's only word, turned to the left.
;; In: a0 = the word; a2 = the rule's routine; d4 = how far to turn
;; Out: d0 = the word
TakeWordRol = $E12504

;; Gets a line's only word, turned to the right.
;; In: a0 = the word; a2 = the rule's routine; d4 = how far to turn
;; Out: d0 = the word
TakeWordRor = $E1250C

;; Gets what a line's first word at the target needs, from the end to the start, for pixels that move to the right, or 8
;; or more to the left: two words of the source, or at `TakeFirstBackRor::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
TakeFirstBackRor = $E12514

;; Gets what a line's first word at the target needs, from the end to the start, for pixels that move to the left, or 8
;; or more to the right: two words of the source, or at `TakeFirstBackRol::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
TakeFirstBackRol = $E12526

;; Gets what a line's first word at the target needs, for pixels that move to the right, or 8 or more to the left: two
;; words of the source, or at `TakeFirstRor::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
TakeFirstRor = $E12538

;; Gets what a line's first word at the target needs, for pixels that move to the left, or 8 or more to the right: two
;; words of the source, or at `TakeFirstRol::TakeOne` one.
;; In: a0 = the source; a2 = the rule's routine; d2 = the bytes to its next word; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word, in the half where the next one goes with it; a0 = the last word
TakeFirstRol = $E1254A

;; Gets the next middle word, in the way of <TakeFirstBackRor>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
CopyMiddleBackRor = $E1255C

;; Gets the next middle word, in the way of <TakeFirstBackRol>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
CopyMiddleBackRol = $E1256C

;; Gets the next middle word, in the way of <TakeFirstRor>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
CopyMiddleRor = $E1257C

;; Gets the next middle word, in the way of <TakeFirstRol>, and has it written.
;; In: a0, a1 = the words before; a2 = the rule's routine; d1 = the source's last word; d2, d3 = the bytes to the next
;;   words; d4 = how far to turn
;; Out: d0 = the word; d1 = the source's last word; a0, a1 = the source's and the target's word
CopyMiddleRol = $E1258C

;; What comes after a line's first word and its middle words, in the way of <TakeFirstBackRor>: the next one, or the
;; last, for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleBackRor>
;; Uses: d0, d5, a0
GoOnBackRor = $E1259C

;; What comes after a line's first word and its middle words, in the way of <TakeFirstBackRol>: the next one, or the
;; last, for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleBackRol>
;; Uses: d0, d5, a0
GoOnBackRol = $E125AA

;; What comes after a line's first word and its middle words, in the way of <TakeFirstRor>: the next one, or the last,
;; for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleRor>
;; Uses: d0, d5, a0
GoOnRor = $E125B8

;; What comes after a line's first word and its middle words, in the way of <TakeFirstRol>: the next one, or the last,
;; for which another word of the source is read.
;; In: d5 = the middle words that are left; the rest as for <CopyMiddleRol>
;; Uses: d0, d5, a0
GoOnRol = $E125C6

;; <GoOnBackRor> when all of the last word has been read already. It takes what <GoOnBackRor> does.
;; Uses: d5
GoOnReadBackRor = $E125D4

;; <GoOnBackRol> when all of the last word has been read already. It takes what <GoOnBackRol> does.
;; Uses: d5
GoOnReadBackRol = $E125DA

;; <GoOnRor> when all of the last word has been read already. It takes what <GoOnRor> does.
;; Uses: d5
GoOnReadRor = $E125E0

;; <GoOnRol> when all of the last word has been read already. It takes what <GoOnRol> does.
;; Uses: d5
GoOnReadRol = $E125E6

;; Has a line's last word written.
;; In: a2 = the rule's routine; d0 = what the last turn gave, whose high word is the one to write; at `WriteLast::Write`
;;   the low word is; d3 = the bytes to the target's next word; d6 = the masks
;; Uses: d0, d6, a1
WriteLast = $E125EA

;; Where a line's last word leads to.
;; In: d6 = the masks, exchanged; the rest as for <EndLine>
;; Out: d6 = the masks; d5 = the number of middle words again
EndLongLine = $E125F4

;; Goes on with the next line, or returns when that was the last.
;; In: a0, a1 = the last words; a4 = the routine that starts a line; a6 = `CopyJob`; d5 = the lines that are left, in
;;   the high word
EndLine = $E125FA

;; Starts a line for a rule that doesn't look at the source.
;; In: a2 = the rule's routine
WriteFirst = $E1260E

;; Has the next middle word written, without a source.
;; In: a1 = the word before; a2 = the rule's routine; d3 = the bytes to the next
WriteMiddle = $E12612

;; What comes after a line's first word and its middle words, without a source.
;; In: d5 = the middle words that are left; the rest as for <WriteLast>
GoOnWriting = $E12616

;; <EndLongLine> without a source.
EndLongWrittenLine = $E12622

;; <EndLine> without a source.
EndWrittenLine = $E12628

;; Writes a word with the rule <LogicRules::CLEAR>: clears the bits. The three entries are as `LogicRoutine` says, and
;; each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic0 = $E12636

;; Writes a word with the rule <LogicRules::AND>: keeps the target's bits that are set in the source. The three entries
;; are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic1 = $E12656

;; Writes a word with the rule <LogicRules::AND_INVERTED_TARGET>: takes the source without what is set in the target.
;; The three entries are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic2 = $E1267A

;; Writes a word with the rule <LogicRules::COPY>: takes the source. The three entries are as `LogicRoutine` says, and
;; each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0, d1
Logic3 = $E1269E

;; Writes a word with the rule <LogicRules::ERASE>: clears the target's bits that are set in the source. The three
;; entries are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic4 = $E126C4

;; Writes a word with the rule <LogicRules::XOR>: inverts the target's bits that are set in the source. The three
;; entries are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic6 = $E126E6

;; Writes a word with the rule <LogicRules::OR>: sets the bits of the source. The three entries are as `LogicRoutine`
;; says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic7 = $E12706

;; Writes a word with the rule <LogicRules::NOR>: sets the bits that are set in neither. The three entries are as
;; `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic8 = $E12726

;; Writes a word with the rule <LogicRules::EQUAL>: sets the bits that are equal in both. The three entries are as
;; `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic9 = $E12748

;; Writes a word with the rule <LogicRules::INVERT>: inverts the target. The three entries are as `LogicRoutine` says,
;; and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic10 = $E1276A

;; Writes a word with the rule <LogicRules::OR_INVERTED_TARGET>: inverts the target and sets the bits of the source. The
;; three entries are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic11 = $E12788

;; Writes a word with the rule <LogicRules::COPY_INVERTED>: takes the inverted source. The three entries are as
;; `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic12 = $E127AA

;; Writes a word with the rule <LogicRules::OR_INVERTED>: sets the bits that are clear in the source. The three entries
;; are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic13 = $E127CC

;; Writes a word with the rule <LogicRules::NAND>: clears the bits that are set in both, and sets the others. The three
;; entries are as `LogicRoutine` says, and each starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic14 = $E127EE

;; Writes a word with the rule <LogicRules::SET>: sets the bits. The three entries are as `LogicRoutine` says, and each
;; starts one instruction later when there is no pattern.
;; In: a1 = the word; d0 = the source; d6 = the mask for a first or last word, d7 = the pattern's word; a3 = the routine
;;   that goes on from a whole or first word
;; Uses: d0
Logic15 = $E12812

;; <BlitCharacter> without the blitter.
;; In: d6 = the character's color; d7 = the background's color; a0 = the character's first byte; a1 = its address on the
;;   screen; a4 = <TextFlags>
;; Uses: d0-d7, a2, a3, a5
DrawPlainCharacter = $E12830

;; For the plane's bits of the character's color and the background's 0 and 0, 0 and 1, 1 and 0, and 1 and 1: how the
;; plane is written.
CharacterLoops = $E1285A

;; Writes the font's bytes to a plane, and goes on. It takes what `DrawPlainCharacter::NextPlane` does, with a3 = the
;; plane's byte on the screen and d0 = the lines less 1.
CopyCharacter = $E1286A

;; Sets the character's cell in a plane.
SetCharacter = $E1287E

;; Clears the character's cell in a plane, and goes on. It takes what <CopyCharacter> does.
ClearCharacter = $E12882

;; Writes the inverted bytes of the font to a plane, and goes on. It takes what <CopyCharacter> does.
InvertCharacter = $E12896

;; <ScrollUp> without the blitter.
;; In: d1 = the row that goes away; a4 = <TextFlags>
;; Uses: d0-d7, a0-a3, a5
MoveRowsUp = $E128AE

;; <ScrollDown> without the blitter, from the end of the screen on.
;; In: d1 = the row to clear; a4 = <TextFlags>
;; Uses: d0-d7, a0-a3, a5
MoveRowsDown = $E128F2

;; For a rectangle of characters, the bits to write of the first word and of the last. The number of a pair has 4 for an
;; odd first column, 2 for an odd last one, and 1 for more than one word. With one word, only the first of the pair
;; counts.
PlainCellMasks = $E12936

;; <ClearCellsBetween> without the blitter.
;; In: d0 = the first column; d1 = the first row; d2 = the last column; d3 = the last row; a4 = <TextFlags>
;; Uses: d4-d7, a2, a3, a5
ClearCellsWithoutBlitter = $E12956

;; For 1, 2 and 4 planes, how the rectangle is cleared.
ClearRoutines = $E129CE

;; Clears a rectangle on a screen with one plane, or sets it.
;; In: a2 = the first word; a3 = the bytes from a line's end to the next line; a5 = the words of a line less 1; d4, d5 =
;;   the bits to write of the first and the last word, in both halves; d6 = the color; d7 = the lines
;; Uses: d0, d4-d7, a2
ClearOnePlane = $E129DA

;; <ClearOnePlane> for two planes, a word of each at a time. It takes what <ClearOnePlane> does.
;; Uses: d0, d2, d4-d7, a0, a2
ClearTwoPlanes = $E12A20

;; <ClearOnePlane> for four planes, a word of each at a time. It takes what <ClearOnePlane> does.
;; Uses: d0-d7, a0-a2
ClearFourPlanes = $E12A56

;; <BlitRow> without the blitter. It takes what <BlitRow> does.
;; Uses: d0-d7, a0-a5
DrawPlainRow = $E12AA6

;; For each of `WriteModes`, the routine that draws a line of a pattern, as the distance from the entry.
PatternRoutines = $E12AD4

;; <BlitRectangle> without the blitter: line by line. It takes what <BlitRectangle> does.
;; Uses: d0-d7, a0-a5
FillPlainRectangle = $E12ADC

;; Inverts the pixels of a line where the pattern has set bits, in all planes.
;; In: a0 = the pattern's word; a1 = the line's first word; a2 = the bytes to the next plane's pattern; a3 = where the
;;   plane's bits of the color are; d0 = the bytes from a word to the next of the same plane; d2 = the words less 1; d4,
;;   d6 = the bits to write of the first and the last word; d7 = the planes less 1
;; Out: a1 = the first word after the line's first one in all planes; a3 = after the bits that were read
;; Uses: d1, d3, d5, d7, a0, a4
InvertPattern = $E12B74

;; Draws a line of a pattern: its set bits in the color, and the others in the background's. It takes and leaves what
;; <InvertPattern> does.
;; Uses: d1, d3, d5, d7, a0, a4
ReplacePattern = $E12BA0

;; Draws a line of a pattern: its set bits in the color, while the others change nothing. It takes and leaves what
;; <InvertPattern> does.
;; Uses: d1, d3, d5, d7, a0, a4
DrawPattern = $E12C06

;; Draws a line of a pattern: its clear bits in the color, while the others change nothing. It takes and leaves what
;; <InvertPattern> does.
;; Uses: d1, d3, d5, d7, a0, a4
DrawInvertedPattern = $E12C24

;; Clears the pixels of a line in one plane where a pattern has clear bits.
;; In: a1, a4 = the line's first word; d3 = the pattern's word; d5 = the words less 1; the rest as for <InvertPattern>
;; Out: a1 = the next plane's first word
;; Uses: d1, d5, a4
ClearPattern = $E12C42

;; Sets the pixels of a line in one plane where a pattern has set bits. It takes what <ClearPattern> does.
;; Out: a1 = the next plane's first word
;; Uses: d1, d5, a4
SetPattern = $E12C68

;; <BlitVerticalLine> without the blitter, on a screen of up to eight planes. <MakePixelRoutine>'s routine sets a pixel
;; to the color.
;; In: d0 = <WriteModes::INVERT>; d4, d5, d6, d7 = <X1>, <Y1>, <X2>, <Y2>; a4 = <ScreenPlanes>
;; Uses: d0-d7, a0-a5
DrawPlainVerticalLine = $E12C8A

;; For each of `WriteModes`, the loop and the end of its instructions for each plane, as distances from here.
VerticalLoops = $E12D20

;; Draws a vertical line, with the pattern's set bits in the color and the others in the background's.
;; In: d0 = the word without the pixel's bit; d1 = the pixel's bit; d2 = the pattern; d7 = the pixels less 1; a1 = the
;;   bytes from after a line's planes to the next line; a2 = <MakePixelRoutine>'s routine; a3 = `VerticalReplace::Step`,
;;   where that goes on; a4 = the last instructions before `VerticalReplace::Step`, one for each plane; a5 = the pixel's
;;   word in plane 0
;; Uses: d2, d7, a5
VerticalReplace = $E12D30

;; As <VerticalTransparent>, with the pattern's clear bits in the color.
VerticalReverse = $E12D50

;; Draws a vertical line, with the pattern's set bits in the color, where the others change nothing. It is given what
;; <VerticalReplace> is, but with its own `Step` in A3, without A4, and in A0 the bytes from a line to the next.
VerticalTransparent = $E12D52

;; Draws a vertical line, where the pattern's set bits invert all planes. It is given what <VerticalTransparent> is, but
;; for D0 and A2, and A4 as <VerticalReplace> has it.
VerticalInvert = $E12D68

;; <BlitFastText> without the blitter. It takes what <BlitFastText> does.
;; Out: d0 = 1; a5 = what the stack had
;; Uses: d0-d7, a0-a4
DrawPlainFastText = $E12D8E

;; For each of `WriteModes`, the loops for a plane whose bit of the color is 0, and then those for one with 1, as
;; distances from here.
FastTextLoops = $E12E0C

;; Copies a character to a plane, and goes on.
;; In: a1 = the byte on the screen; a3 = the character's first byte in the font; d0, d1 = the bytes to their next lines;
;;   d3 = the lines less 1
;; Uses: d7, a4, a6
FastCopy = $E12E1C

;; Clears a character's cell in a plane, and goes on. It takes what <FastCopy> does.
FastClear = $E12E2E

;; Clears a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
FastErase = $E12E3C

;; Sets a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
FastSet = $E12E56

;; Clears a character's clear pixels in a plane, and goes on. It takes what <FastCopy> does.
FastEraseOthers = $E12E70

;; Sets a character's clear pixels in a plane, and goes on. It takes what <FastCopy> does.
FastSetOthers = $E12E8A

;; Inverts a character's set pixels in a plane, and goes on. It takes what <FastCopy> does.
FastInvert = $E12EA6

;; <DrawCharacter> without the blitter.
;; In: a6 = <ScreenPlanes>; a7 = the stack, with A5, A6 and <DrawCharacter>'s return address
DrawText = $E12EC0

;; <PlaneSteps> again.
TextPlaneSteps = $E1322A

;; The last run of <DrawText>, onto the screen, and the next character's place.
;; In: a5 = <DrawText>'s frame, `PlainTextJob`; a6 = <ScreenPlanes>; a7 = the stack, as <DrawText> has it
DrawTextToScreen = $E1322E

;; Copies a rectangle of pixels from a character's picture or a buffer, from the last line up, with the thick, light and
;; slanted effects.
;; In: a0 = the source's word with the start of the last line; a1 = the target's; a5 = `PlainTextJob`, with the size,
;;   the bits, the distances, the planes and the colors; a6 = <ScreenPlanes>. How to draw is in <WriteMode>,
;;   <TextEffects>, <LightMask> and <SkewMask>
;; Uses: d0-d7, a0-a4
DrawPlanes = $E13338

;; For each of `LogicRules`, the routine that writes some of a word's bits, as the distance from <DrawOneWord>.
MaskedRules = $E13442

;; For each of `LogicRules`, the routine that writes a whole word, as the distance from <DrawOneWord>.
WholeRules = $E13462

;; <TextRules> again, doubled.
PlainTextRules = $E13482

;; Puts the effects in front of the rule's routines, and draws the plane.
;; In: d0 = <TextEffects>; the rest as for <DrawPlanes>
ChainEffects = $E134F4

;; Draws the lines of a character that is in one word a line. It starts at `DrawOneWord::CountLine`. The other routines'
;; distances count from here.
;; In: a0 = the source's word; a1 = the target's; a3 = <DrawOneWord>; a5 = `PlainTextJob`; d2 = the bits to write; d3 =
;;   the lines
;; Uses: d0-d7, a0, a1, a4
DrawOneWord = $E135D6

;; Draws the lines of a character that is in two words a line. It starts at `DrawTwoWords::CountLine`. It takes what
;; <DrawOneWord> does.
;; Uses: d0-d7, a0, a1, a4
DrawTwoWords = $E13604

;; Draws the lines of a character that is in more words a line, or needs more than a long of the source, and whose
;; pixels move to the left. It takes what <DrawOneWord> does, but not D2.
;; Uses: d0-d7, a0, a1, a4
DrawWordsLeft = $E13650

;; <DrawWordsLeft> for pixels that move to the right or stay. It takes what <DrawWordsLeft> does.
;; Uses: d0-d7, a0, a1, a4
DrawWordsRight = $E136EC

;; Writes the bits of a mask by the rule <LogicRules::CLEAR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Masked0 = $E13788

;; Writes the bits of a mask by the rule <LogicRules::AND>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked1 = $E13792

;; Writes the bits of a mask by the rule <LogicRules::AND_INVERTED_TARGET>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked2 = $E1379C

;; Writes the bits of a mask by the rule <LogicRules::COPY>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked3 = $E137A6

;; Writes the bits of a mask by the rule <LogicRules::ERASE>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked4 = $E137AE

;; Writes the bits of a mask by the rule <LogicRules::KEEP>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked5 = $E137B6

;; Writes the bits of a mask by the rule <LogicRules::XOR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked6 = $E137BA

;; Writes the bits of a mask by the rule <LogicRules::OR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked7 = $E137C0

;; Writes the bits of a mask by the rule <LogicRules::NOR>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked8 = $E137C6

;; Writes the bits of a mask by the rule <LogicRules::EQUAL>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked9 = $E137CE

;; Writes the bits of a mask by the rule <LogicRules::INVERT>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked10 = $E137D6

;; Writes the bits of a mask by the rule <LogicRules::OR_INVERTED_TARGET>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Masked11 = $E137DC

;; Writes the bits of a mask by the rule <LogicRules::COPY_INVERTED>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked12 = $E137E4

;; Writes the bits of a mask by the rule <LogicRules::OR_INVERTED>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
Masked13 = $E137EE

;; Writes the bits of a mask by the rule <LogicRules::NAND>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Masked14 = $E137F6

;; Writes the bits of a mask by the rule <LogicRules::SET>.
;; In: d1 = the source; d2 = the bits to write; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Masked15 = $E13800

;; Writes a whole word by the rule <LogicRules::CLEAR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole0 = $E13806

;; Writes a whole word by the rule <LogicRules::AND>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole1 = $E1380A

;; Writes a whole word by the rule <LogicRules::AND_INVERTED_TARGET>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Whole2 = $E1380E

;; Writes a whole word by the rule <LogicRules::COPY>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole3 = $E13814

;; Writes a whole word by the rule <LogicRules::ERASE>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole4 = $E13816

;; Writes a whole word by the rule <LogicRules::KEEP>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole5 = $E1381C

;; Writes a whole word by the rule <LogicRules::XOR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole6 = $E13820

;; Writes a whole word by the rule <LogicRules::OR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole7 = $E13824

;; Writes a whole word by the rule <LogicRules::NOR>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole8 = $E13828

;; Writes a whole word by the rule <LogicRules::EQUAL>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole9 = $E1382E

;; Writes a whole word by the rule <LogicRules::INVERT>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole10 = $E13834

;; Writes a whole word by the rule <LogicRules::OR_INVERTED_TARGET>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
;; Uses: d4
Whole11 = $E1383A

;; Writes a whole word by the rule <LogicRules::COPY_INVERTED>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole12 = $E13840

;; Writes a whole word by the rule <LogicRules::OR_INVERTED>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole13 = $E13844

;; Writes a whole word by the rule <LogicRules::NAND>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole14 = $E1384A

;; Writes a whole word by the rule <LogicRules::SET>.
;; In: d1 = the source; d4 = the target
;; Out: d1 = the word to write
Whole15 = $E13850

;; Makes text thick in a line's first word, or its only one, and in the word after it: each pixel is also drawn at the
;; right of itself, <PlainTextJob::THICKNESS> times.
;; In: d1 = the word's pixels; d0 = the next word's; d2 = the bits to write; d4 = the target; a3 = <DrawOneWord>; a5 =
;;   `PlainTextJob`
;; Out: d0, d1 = the same, thick
;; Uses: d5-d7, a4
ThickenFirst = $E13854

;; Makes text thick in a middle word. What leaves the word goes into <PlainTextJob::THICK_REST> for the next one.
;; In: d1 = the word's pixels; d4 = the target; a3 = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d1 = the same, thick
;; Uses: d5, d6, a4
ThickenMiddle = $E138BA

;; Makes text thick in the first or the last word of a line that <DrawWordsLeft> or <DrawWordsRight> draws.
;; In: d1 = the word's pixels; d2 = the bits to write; d4 = the target; a3 = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d1 = the same, thick
;; Uses: d5-d7, a4
ThickenEdge = $E138EC

;; Thins text by <PlainTextJob::LIGHT_MASK> in a line's first word, or its only one, and in the word after it. The
;; pattern turns by a pixel for the next line.
;; In: d1 = the word's pixels; d0 = the next word's; a3 = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d0, d1 = the same, thinned
;; Uses: a4
LightenFirst = $E13982

;; Thins text in a middle word.
;; In: d1 = the word's pixels; a3 = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d1 = the same, thinned
;; Uses: a4
LightenMiddle = $E13996

;; Thins text in the first or the last word of a line that <DrawWordsLeft> or <DrawWordsRight> draws.
;; In: d1 = the word's pixels; a3 = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d1 = the same, thinned
;; Uses: a4
LightenEdge = $E139A2

;; Slants text in one or two words a line: moves the line, and all after it, by a pixel to the right when the next bit
;; of <PlainTextJob::SKEW_MASK> is set.
;; In: d1 = the word's pixels; d0 = the next word's; d2 = the bits to write; d4 = the target; a1 = the target's word; a3
;;   = <DrawOneWord>; a5 = `PlainTextJob`
;; Out: d1, d2, d4, a1 = the same for the line's new place; d0 = the next word's pixels, or nothing of use when the line
;;   has left its first word, as <PlainTextJob::LAST_MASK> is 0 then
;; Uses: a4
SkewFirst = $E139AE

;; Slants text in more than two words a line, after a line: moves the next ones by a pixel to the right when the next
;; bit of <PlainTextJob::SKEW_MASK> is clear. That is the opposite of <SkewFirst>, but comes a line later: with a
;; pattern whose bits take turns, the result is the same.
;; In: a1 = the target's next line; a5 = `PlainTextJob`; the rest as for <DrawWordsLeft>
;; Uses: d0-d2, a1
SkewLine = $E13A14

;; Turns the character by <TextAngle> into a buffer, which becomes the source.
;; In: SourceX, SourceY, TextWidth, TextHeight = the character there; a5 = `PlainTextJob`, with the source; a6 =
;;   <ScreenPlanes>
;; Out: SourceX, SourceY, TextWidth, TextHeight = the turned character; a5 = the `PlainTextJob` with its source
;; Uses: d0-d7, a0-a2
TurnText = $E13AAA

;; Makes a buffer the source, with the character at its start.
;; In: a1 = the buffer; a5 = `PlainTextJob`; a6 = <ScreenPlanes>
UseTurned = $E13BAE

;; <TurnText> for 180 degrees: the lines come out from the last up, each from its last word back, and the bits of each
;; word are turned around.
;; In: a0 = the source's first word; a1 = the buffer; d1 = the lines; the rest as for <TurnText>
;; Uses: d0-d5, a0-a2
TurnTextBack = $E13BBC

;; Scales the character into a buffer, which becomes the source.
;; In: SourceX, SourceY, TextWidth, TextHeight = the character there; a5 = `PlainTextJob`, with the source and
;;   <PlainTextJob::SCALED_HEIGHT>; a6 = <ScreenPlanes>
;; Out: SourceX, SourceY, TextWidth, TextHeight = the scaled character; a5 = the `PlainTextJob` with its source;
;;   ScaleSum = the next character's
;; Uses: d0-d7, a0-a3
ScaleText = $E13C24

;; <ScaleRow> for <ScaleText>. It takes what <ScaleRow> does, with <PlainTextJob::COLUMNS> in place of <TextWidth>, and
;; in A5 the `PlainTextJob`.
;; Out: a1 = the next line's place
;; Uses: d0, a2
ScalePlainRow = $E13CEC

;; Gives out the two halves of <EffectBuffer> by turns.
;; In: a5 = `PlainTextJob`; a6 = <ScreenPlanes>
;; Out: a1 = the half's address
TakeBuffer = $E13D4C

;; Replaces a character by its outline: a pixel is set when it isn't set in the character, but one of its eight
;; neighbors is. The outline replaces the character line by line, so the buffer's first line keeps what the line above
;; was.
;; In: a0 = the buffer: a line that is free and one for the outline, the character, and a line under it; a5 =
;;   `PlainTextJob`; a6 = <ScreenPlanes>; d7 = the bytes of a line; TextHeight = the lines of the outline
;; Uses: d0-d7, a0-a2
OutlineText = $E13D6A

;; The start of the program: gives back the memory behind it, goes to supervisor mode, and up to TOS 1.04 prepares the
;; calls through `GemCalls`. It never ends.
;;
;; When there is a hard disk's drive C, the environment's path is changed from the drive A to the drive C.
;; In: a7 = the stack of a program's start, with the address of its `BasePage`
StartGem = $E13E02

;; Calls GEMDOS and keeps its answer in <GemdosAnswer> and <GemdosFailed>.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer
AskGemdos = $E13EFC

;; Lets the other processes run, and waits until none of them draws. They run once, or from TOS 2.05 on as often as
;; `AccessoriesLoaded` says.
LetOthersRun = $E13F2A

;; Starts GEM, runs the Desktop and the programs until the resolution is to change, and ends GEM.
;;
;; The first process is the program itself. The second is the screen manager, and an accessory takes the third; for more
;; of them, <LoadAccessories> takes memory.
RunGem = $E13F5C

;; Prepares a `ProcessRecord` record: its input, its queue and an empty name.
PrepareProcess = $E14482

;; Reads the lines of DESKTOP.INF that are needed before the screen is opened, and keeps its text for the Desktop. It
;; looks for the file in the current drive's root and then in that of the drive C. Without it, the text is the one in
;; the ROM.
;;
;; The line `#Z` has the program that is started with the system: `00` or `01` for one that uses GEM, its path, and an
;; `@`. It counts only at the first start. The line `#E` has the resolution and the blitter's use in its second byte.
;; When the resolution was changed from the Desktop, that one goes into the text, and otherwise the text's is taken.
;; Out: d0 = 0 without a file, or when its line `#E` is taken and asks for the current resolution, and otherwise 1, also
;;   when the resolution was changed from the Desktop. Nothing uses it.
ReadStartSettings = $E144BC

;; Takes the memory for what is under a menu or an alert, and describes it in <MenuSave>. Up to TOS 1.04 it is a quarter
;; of the screen's bytes, but at least <SMALLEST_SAVE>. In TOS 1.06 and 1.62 it is always <SMALLEST_SAVE>, though the
;; quarter is still worked out. From TOS 2.05 on it is half of the screen's bytes.
MakeMenuSave = $E146B8

;; Moves the four sides of a rectangle inwards, or with a number below 0 outwards.
ShrinkRectangle = $E14732

;; Fills a rectangle with a color and a pattern, which replace what was there.
;; In: a7 = the stack, with the return address, the color and the pattern, 0 to 7, which are words, and the address of a
;;   `Rectangle`
FillArea = $E14746

;; Finds where a text goes in a rectangle, and cuts it to the rectangle's width. It leaves the text's words in
;; <VdiWords> for <DrawLettersAt>.
;; In: a7 = the stack, with the return address; how the text lies, as <EditedText::ALIGN>, and the font, which are
;;   words; the address of the text; the width and the height of the room; and the address of a `Rectangle`, which has
;;   the room's place and size
;; Out: d0 = the characters that fit, 0 for none or another font; the `Rectangle` has the text's place and size
PlaceText = $E1478E

;; Draws a text in a rectangle.
;; In: a7 = the stack, with the return address; how the text lies, as <EditedText::ALIGN>, and the font, which are
;;   words; the address of the text; and that of a `Rectangle`
DrawTextIn = $E147FC

;; Takes the word with the colors of an object apart. From the highest bits down it has the border's color, 4 bits, the
;; text's, 4 bits, a bit for text that replaces its background, the pattern, 3 bits, and the color inside, 4 bits.
SplitColors = $E14840

;; Draws an icon: its mask in the color of the background, its picture in the other color, its letter, and its name in a
;; box of the background's color. For a selected icon the two colors are exchanged.
;;
;; With <ObjectState::WITHOUT_MASK> in the state, when the background's color is 0, the mask and the box are left out.
;; In: a7 = the stack, with the return address; the state, `ObjectState`, a word; the addresses of the mask, the picture
;;   and the name; <IconDetails::LETTER>, <IconDetails::LETTER_X> and <IconDetails::LETTER_Y>; and the addresses of two
;;   rectangles, those of the picture and of the name
DrawIcon = $E1489A

;; Draws the mask or the picture of an icon: the pixels of its set bits.
;; In: a3 = the `Rectangle` of the place; d0 = the picture's address; d1 = the color of the bits that are 0, which isn't
;;   drawn; d2 = that of the set bits
;; Uses: d0-d2, a0-a2
DrawIconPart = $E1494C

;; Draws the frame of a rectangle, as many pixels thick as it is told: to the inside, or for a number below 0 to the
;; outside, and then with one more on the rectangle's edge. 0 draws nothing.
;; In: a7 = the stack, with the return address, a `Rectangle`, and the thickness, a word
DrawFrame = $E14986

;; Has drawing keep to a rectangle, or with a width or a height of 0 draw everywhere.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
;; Out: d0 = 1
SetDrawingArea = $E149E8

;; Tells the rectangle that drawing keeps to.
;; In: a7 = the stack, with the return address and the address for a `Rectangle`
GetDrawingArea = $E14A3A

;; Whether some of a rectangle can be seen in the one of <SetDrawingArea>. One that ends just before its left or its top
;; edge counts as well.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
;; Out: d0 = 1 when some of it can be seen or drawing goes everywhere, and otherwise 0
IsInClip = $E14A58

;; Draws dotted lines from point to point, as the outline of an icon that is dragged.
;; In: a7 = the stack, with the return address; the column and the line that are added to each point, and the number of
;;   the points, which are words; and the address of the points
DrawOutline = $E14A9C

;; Draws a line.
;; In: a7 = the stack, with the return address and the line's two ends, four words
DrawStraightLine = $E14AC6

;; Sets how the VDI combines what it draws with the screen, and the color of text or lines. It keeps the first of
;; <VdiWords>.
;; In: a7 = the stack, with the return address; 1 for text and 0 for lines; how to combine, from <REPLACE_MODE> to
;;   <INVERT_MODE>; and the color: words
SetColors = $E14AE6

;; Puts the corners of a rectangle into <VdiPoints>, the first one again at the end, so that they are five points.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
SetCorners = $E14B5E

;; Draws the outline of a rectangle, one pixel thick.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
DrawEdge = $E14B84

;; Describes a picture in memory of one plane, or the screen.
;; In: a7 = the stack, with the return address; the address of a `MemoryForm`; the picture's address, or 0 for the
;;   screen; the bytes of its lines, and the number of the lines, which are words
SetForm = $E14B9E

;; Copies pixels between a picture and the screen, or on the screen.
;; In: a7 = the stack, with the return address; the source: its address, or 0 for the screen, the first column and line,
;;   and the bytes of its lines; the target in the same way; the width and the height; the way to combine them; and two
;;   words of colors, for the bits that are set and those that are 0. When the first color is -1, all planes are copied,
;;   and otherwise one plane is drawn in these colors.
CopyPixels = $E14BDA

;; Copies a part of the screen to another place on the screen.
;; In: a7 = the stack, with the return address; the way to combine the two, a word; and three pairs of words: the first
;;   column and line of the source, those of the target, and the width and the height
CopyOnScreen = $E14C64

;; Converts a picture of one plane from the VDI's standard form to that of the screen.
;; In: a7 = the stack, with the return address; the address of the picture and the bytes of its lines; the address for
;;   the converted one and the bytes of its lines, which can be the same; and the number of the lines
;; Uses: d0-d3, a0-a2
ConvertPicture = $E14C88

;; Works out the AES's measures from what the VDI has told about the screen, and sets the drawing to known values.
;; Uses: d0-d2, a0-a3
MeasureScreen = $E14CD2

;; Fills a rectangle with a pattern in the color that was set last.
;; In: a7 = the stack, with the return address; how to combine it with the screen; the kind of the fill, `FillKind`; the
;;   pattern's number; and the column, the line, the width and the height of the rectangle: words
FillWithPattern = $E14E7C

;; Makes words of a text in <VdiWords>, and tells how many of its characters fit into a width.
;; In: a7 = the stack, with the return address; the font, a word; the address of the text; and three addresses of words:
;;   the room's width, the room's height, and one for the answer
;; Out: d0 = the characters that fit, 0 when the font is another or higher than the room; the width and the height are
;;   those of the text, but are left as they are when they are smaller, and 0 for another font
FitText = $E14F06

;; Draws the characters in <VdiWords>.
;; In: a7 = the stack, with the return address; the font; the column and the line of the place; and the number of the
;;   characters: words. With another font than <NORMAL_FONT> or <SMALL_FONT>, the one from before is used, and the line
;;   is that of the characters' foot.
DrawLettersAt = $E14F70

;; The normal font for <DrawLettersAt>: where its baseline and then its measures are, and the height to set.
NormalFont = $E14FE2

;; The same for the small font.
SmallFont = $E14FFA

;; Draws the dotted outline of a rectangle, as while a window or a box is moved.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
DrawDottedBox = $E15012

;; Draws the four corners of a rectangle with dotted lines, each two boxes wide and high.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
DrawDottedCorners = $E1503C

;; Draws dotted lines from point to point. The pattern's start depends on the line's place, so that two lines at the
;; same place cancel each other when they are drawn by inverting.
;; In: a7 = the stack, with the return address, the number of the points, a word, and their address
DrawDottedLines = $E150A6

;; Takes a free `InstalledItem` record and puts it into the list, at its start or at its end.
;; Out: d0 = the record, or 0 when all are used
TakeItemRecord = $E15110

;; Takes an `InstalledItem` out of the list and makes it a free one.
FreeItemRecord = $E15164

;; The value of a hexadecimal digit. The letters have to be capitals, and anything else counts as 0.
ReadHexDigit = $E151AA

;; The hexadecimal digit of a number from 0 to 15, or a space for another number.
MakeHexDigit = $E151EE

;; Reads two hexadecimal digits. The number $FF becomes -1.
;; Out: d0 = the place after the digits and the character that follows them
ReadHexNumber = $E1522C

;; Writes a number's low byte as two hexadecimal digits and a space.
;; Out: d0 = the place after them
WriteHexNumber = $E15270

;; Copies a name up to the `@` that ends it, without the spaces before it.
;; Out: d0 = the place after the `@`
ReadName = $E152AC

;; <ReadName>, with the place for the name behind another address.
;; Out: d0 = the place after the `@`
ReadNameAt = $E152E0

;; Writes a name with its end, an `@` and a space.
;; Out: d0 = the place after them
WriteName = $E15302

;; Reads a line of DESKTOP.INF about an icon, a program or a document, and fills in the record. The letter says what it
;; is:
;;
;; - `T`, `M` and `C`: the trash can, a drive and the cartridge, with their places on the desktop.
;; - `D`: folders.
;; - `F`: a file or a program that runs without GEM, `P` the same with parameters, and `G` a program for GEM.
;;
;; What follows is, for the icons on the desktop, the column and the row in the grid, and for all of them the numbers of
;; the icons for the program and for its documents, the drive's letter or a space, and the two names.
;; Out: d0 = the place after the second name
ReadInstalledItem = $E15332

;; Finds the place in the grid of the desktop's icons that is nearest to a point. In the right half and in the lower
;; half of the desktop the grid is moved, so that the last icons are at the edge.
PlaceInGrid = $E15432

;; Reads the text of DESKTOP.INF into the Desktop's records, and works out the desktop's grid and the outlines for
;; dragging. The text is the one that the AES keeps, if there is one, or else the file in the current folder, or the
;; ROM's text.
;; Out: d0 = 1
ReadDesktopFile = $E15536

;; Has GEM start again in another resolution once the Desktop ends, if it isn't the current one.
;; Out: d0 = 1 when the resolution changes, and otherwise 0
SetNextResolution = $E15ABC

;; Turns the list of the `InstalledItem` records around. <ReadDesktopFile> puts each at the start, so that the last line
;; of the file is the first record.
ReverseItems = $E15AE6

;; Makes the text of DESKTOP.INF from the Desktop's records, and gives it to the AES to keep. When its argument isn't 0,
;; it also writes it to the root of the drive C, or without one of the drive A.
;;
;; When the disk is full, an alert says so and the file is deleted. Of the first <OTHERS_BYTES>, the AES has the latest
;; text.
WriteDesktopFile = $E15B18

;; Makes the drive C the current one, or without it the drive A.
SetStartDrive = $E15F1A

;; Makes the objects of the desktop: its background, and an icon for each `InstalledItem` that has a place there.
PlaceDesktopIcons = $E15F36

;; Finds the `InstalledItem` record of an object on the desktop or of a file. A file belongs to the first record of its
;; kind without a place on the desktop whose <InstalledItem::DOCUMENT> its name fits, or whose <InstalledItem::NAME> it
;; fits or is, with the path or without it.
;; Out: d0 = the record, or 0 when there is none; the word at the last argument's address = 0 for a document and 1 for a
;;   program, only for files
FindInstalledItem = $E160E8

;; Finds the icon or the line of text at a place.
;; Out: d0 = its object, or that of the desktop or the window when there is none there, or -1 outside of it
FindIconAt = $E161CA

;; Moves the selected icons to where they were dragged, to the nearest places of the grid, and draws the old and the new
;; places.
MoveDesktopIcons = $E1622A

;; Finds the smallest rectangle that has all points in it.
FindAreaOfPoints = $E1636A

;; Draws the same outline at each of some places.
DrawOutlines = $E16434

;; Draws the outlines of the dragged icons, waits until the mouse moves or its button goes up, and takes the outlines
;; away again.
;; Out: d0 = 1 while the button is down, and 0 when it went up
HoldOutlines = $E164A8

;; Moves the outlines of icons with the mouse until its button goes up. A folder, a drive, the cartridge or the trash
;; can under the mouse becomes selected, to show that it takes the icons.
DragOutlines = $E16552

;; Whether a rectangle touches an icon's picture or its name, or in a window with text the line. For a point its size is
;; 1 by 1.
;; Out: d0 = the object, or the one that contains it when not
IsOnIcon = $E1687C

;; Sets or takes back a bit of an object's state, and draws it.
;; Out: d0 = 1, or 0 when the object is disabled and that counts
SetIconState = $E169F6

;; Sets or takes back a bit of the state of all icons in a rectangle but one, and draws the part of the screen that has
;; the changed ones.
SetIconsInArea = $E16AE2

;; Selects what is clicked. With a key Shift it changes only this icon. Without it, it takes the selection from all
;; others, but leaves them as they are when this icon is selected already and the last argument is 0.
;; Out: d0 = nothing of use: what the last call has left
ClickIcon = $E16C70

;; What follows when the mouse's button stays down. On an icon it drags the selected ones, and otherwise a rubber box,
;; which selects what it touches. Icons that are dragged on the desktop itself get new places here.
;; Out: d0 = the window that icons were dropped on, 0 for the desktop, or -1 when there is nothing more to do; the word
;;   at the last argument's address = the object there
DragIcons = $E16D80

;; Finds the last backslash of a path. There has to be one.
;; Out: d0 = its address
FindLastSlash = $E16FDC

;; Ends a dialog: the place it was at will be drawn again.
HideDialog = $E17006

;; Puts a dialog into the middle of the screen and draws it.
ShowDialog = $E1704E

;; Draws one object of a dialog again.
ShowDialogObject = $E170B8

;; The same as <ShowDialogObject>, but without letting other processes run.
ShowProgressObject = $E1711A

;; Replaces a path's pattern, from its first `*` on, by a name.
PutNameIntoPath = $E1717C

;; Replaces the name at the end of a path by the pattern `*.*`.
PutPatternIntoPath = $E171AA

;; Takes the last name of a path and spreads it to the 8 and 3 places of a dialog.
GetFormName = $E171D8

;; Shows an alert when the last GEMDOS call has failed. The answers from -1 to -31 show none, as <TakeErrorRoutine>'s
;; alerts have told of them already, and those from 0 on, some of which the calls here leave for the AES, show none
;; either.
;; Out: d0 = 1 when the call was right, and 0 when it has failed
CheckGemdosAnswer = $E1721E

;; Prepares <WorkOnFiles>: starts counting at 0, or shows what is to be done and waits for the button, if the
;; preferences want that. For copying and moving it takes the largest free piece of memory.
;; Out: d0 = 1 to begin, and 0 when there is no memory or the user doesn't want it
StartFileWork = $E1726E

;; Counts, deletes, copies or moves the selected files and folders of a list. With the key Control, copying becomes
;; moving.
;;
;; A fault: when counting, a file that is selected itself, and not in a folder, adds the bytes of whatever a search has
;; found last. Nothing uses this total.
;; Out: d0 = 1 when all was done, and 0 when it was stopped or has failed on the way. It has no meaning, being the
;;   caller's D6, when <StartFileWork> says no or nothing is selected. For counting, the last three arguments' addresses
;;   get the totals.
WorkOnFiles = $E1745C

;; Does the work for a folder with all that is in it. It goes down into a folder as it comes to it, and deletes a folder
;; after its files. A search for each depth is kept in <DesktopData::SEARCHES>.
;; Out: d0 = 1 when all was done, and 0 when it was stopped or has failed
WorkOnFolder = $E175FA

;; Counts, deletes, copies or moves a file. To move it, a new name is enough when both places are on the same drive, and
;; otherwise it is copied and the old one deleted.
;;
;; For a file with the same name at the new place, the user can give another name, or leave it as it is to write over
;; that file. A file isn't copied onto itself.
;;
;; A fault: a file that fills the buffer exactly, once or several times, is copied whole, but the answer is 0, as the
;; last read gives no bytes. So the copy doesn't get the file's time, the work stops, and a file that was to be moved
;; stays where it was too.
;; Out: d0 = 1 to go on, and 0 when it was stopped or has failed
WorkOnFile = $E17B54

;; Replaces a path's pattern by a folder's name, a backslash and the pattern `*.*`.
PutFolderIntoPath = $E17EC8

;; Shows the dialog about a name that is there already, with the name in both places.
;; Out: d0 = 1 to go on with the name that the last argument's address gets, 2 to leave the file out, and 0 to stop
AskForNewName = $E17F06

;; Whether a folder is outside of another one, by their paths.
;; Out: d0 = 0 when the second path is the first one or a folder in it, and otherwise 1
IsOutside = $E1804A

;; Whether none of the selected folders would be copied into itself. An alert tells of the first one that would.
;; Out: d0 = 1 when files can be copied, and 0 when not
CanCopyTo = $E1809A

;; Shows the file or the folder in hand and how many are left. When the key Undo was pressed, it asks whether to stop.
;; Out: d0 = 1 to go on, and 0 to stop
ShowProgress = $E18154

;; Takes the last name of a path and the name of the folder that it is in, both spread to the 8 and 3 places of a
;; dialog. In the root the folder's name is empty.
SplitPath = $E18290

;; Takes the last folder out of a path, so that its pattern is that of the folder above.
LeaveFolder = $E182DC

;; Fills in the `GlobalArray` of the Desktop, as `appl_init` does for a program. Up to TOS 1.62 the two first words are
;; exchanged: the version gets 1, and the number of programs <GEM_VERSION>.
;; Out: d0 = 1
StartDesktopGlobals = $E18316

;; Keeps the drives that have icons on the desktop. TOS 2.05 and 2.06 have no call of it.
;; In: a7 = the stack, with the return address and two words, for <IconDrives> and <NoDrives>
;; Out: d0 = 1
KeepDriveBits = $E1835A

;; Ends the Desktop as a program for the AES, as `appl_exit` does: takes the messages that are left out of its queue,
;; and waits until nobody draws.
;; Out: d0 = 1
LeaveGem = $E1836E

;; Sends a message to a program: `appl_write`.
;; In: a7 = the stack, with the return address, the program's number and the message's bytes, which are words, and its
;;   address
SendMessageAndYield = $E183A6

;; Calls the routine of an `OwnDrawing` with the address of its `DrawingRequest`.
;; In: a7 = the stack, with the return address, the routine's address, and that of the request
CallWithRequest = $E183CA

;; Waits for events: `evnt_multi`.
;; Out: d0 = the events, `GemEvent`
WaitForEventsAndYield = $E183D8

;; Waits for the mouse's button: `evnt_button`.
WaitForButtonAndYield = $E18434

;; Sets the time for a double click: `evnt_dclick`.
SetClickSpeedAndYield = $E1845A

;; Runs a dialog: `form_do`.
RunDialogAndYield = $E1846A

;; Prepares the screen for a dialog or ends it: `form_dial`.
PrepareDialogAndYield = $E18486

;; Shows an alert: `form_alert`.
ShowAlertAndYield = $E184A0

;; Shows an alert for a GEMDOS error: `form_error`.
ShowGemdosErrorAndYield = $E184B4

;; Puts a dialog into the middle of the screen: `form_center`.
CenterDialogAndYield = $E184C4

;; Sets the mouse pointer's shape, or hides or shows it: `graf_mouse`.
SetMouseShapeAndYield = $E184E2

;; Tells the VDI's handle and the measures of the text and the boxes: `graf_handle`. Nothing in the ROM calls it.
;; Out: d0 = the handle; the words at the four arguments' addresses = the width and the height of a character and of a
;;   box
GetTextMeasures = $E18558

;; Draws a box that follows the mouse: `graf_rubberbox`.
DragRubberBoxAndYield = $E18584

;; Tells where the mouse is and which buttons and keys are down: `graf_mkstate`.
ReadMouseStateAndYield = $E1858C

;; Draws a box that grows: `graf_growbox`.
GrowBoxAndYield = $E185A6

;; Draws a box that shrinks: `graf_shrinkbox`.
ShrinkBoxAndYield = $E185BC

;; Shows a menu's title as selected or as normal: `menu_tnormal`, with 1 for normal.
SetMenuTitleAndYield = $E185C4

;; Shows a menu bar or takes it away: `menu_bar`.
ShowMenuBarAndYield = $E185EE

;; Sets or takes back the check mark before a menu's line: `menu_icheck`.
CheckMenuItemAndYield = $E18602

;; Makes a menu's line one that can be chosen, or not: `menu_ienable`. When bit 15 of the object's number is set, the
;; line is drawn at once.
EnableMenuItemAndYield = $E1860E

;; Tells an object's place on the screen: `objc_offset`.
FindObjectPlaceAndYield = $E18636

;; Moves an object among those with the same parent: `objc_order`.
ReorderObjectAndYield = $E18640

;; Finds the object at a place: `objc_find`.
FindObjectAndYield = $E1864A

;; Adds an object to another one: `objc_add`.
AddObjectAndYield = $E18654

;; Draws the objects of a tree: `objc_draw`.
;; In: a7 = the stack, with the return address, the tree's address, the first object's number, how many levels to draw
;;   below it, and the rectangle to draw in, four words
DrawObjectsAndYield = $E1865E

;; Changes an object's state and draws it: `objc_change`.
ChangeObjectAndYield = $E18674

;; Gives back the memory of the Desktop's resource: `rsrc_free`. Nothing in the ROM calls it.
FreeResourceAndYield = $E18698

;; Tells the address of a part of the Desktop's resource: `rsrc_gaddr`.
FindResourceAndYield = $E186AA

;; Sets the program that runs next: `shel_write`.
SetProgramToRunAndYield = $E186C6

;; Reads the text of DESKTOP.INF that the AES keeps: `shel_get`.
GetDesktopTextAndYield = $E186D0

;; Gives the text of DESKTOP.INF to the AES: `shel_put`.
PutDesktopTextAndYield = $E186DA

;; Takes a window from the screen: `wind_close`.
CloseWindowAndYield = $E186E4

;; Gives a window's number back: `wind_delete`.
DeleteWindowAndYield = $E186EE

;; Tells which window is at a place: `wind_find`.
FindWindowAtAndYield = $E186F8

;; Keeps the screen or the mouse for the Desktop, or gives them free: `wind_update`.
LockScreenAndYield = $E18702

;; Gets a new window: `wind_create`.
CreateWindowAndYield = $E1870C

;; Shows a window: `wind_open`.
OpenWindowAndYield = $E18722

;; Reads something about a window: `wind_get`.
GetWindowFieldAndYield = $E1872A

;; Changes something about a window: `wind_set`.
SetWindowFieldAndYield = $E18744

;; Works out a window's size from that of its inside, or the other way: `wind_calc`.
FindWindowSizeAndYield = $E18758

;; Writes a number below 100 with two digits.
PutTwoDigits = $E18772

;; Writes a file's time as six characters: the hour from 1 to 12 and the minute with two digits each, and `am` or `pm`.
PutTime = $E187C6

;; Writes a file's date as six digits: the month, the day, and the year without its century. The British edition has the
;; day before the month.
PutDate = $E1884A

;; Writes the line that a window shows for a file as text: a mark for a folder, the name, the size, the date and the
;; time. The low resolution leaves some spaces out.
;; Out: d0 = its length with the 0 at its end
WriteFileLine = $E188AE

;; Draws a file's line of text, as the routine of an `OwnDrawing`.
;; Out: d0 = the object's new state
DrawFileText = $E18A58

;; Shows a dialog until one of its buttons ends it, takes it away, and lets the Desktop and the others do what this gave
;; them to do. The button is made normal again.
;; Out: d0 = the button's object
RunDialogBox = $E18B4A

;; Shows a dialog that has only one button, and makes this button normal again.
RunDialogWithOneButton = $E18BFA

;; Counts what is in a folder or on a disk, and puts the numbers of the files and the folders into a dialog.
;; Out: d0 = 1, or 0 when it has failed
CountForDialog = $E18C24

;; Puts a number or a file's name into a text of a dialog. A number goes to the text's right end.
PutIntoDialog = $E18CBC

;; Puts a file's date, time and size into a dialog.
PutFileDetails = $E18D74

;; Shows what is known of a file or a folder, and lets its name be changed, and for a file whether it is protected.
;; Out: d0 = 1 when something was changed, else 0; also 0 for a new name when changing the attributes then failed
ShowFileInfo = $E18DEE

;; Shows what is known of a disk: its name, what is on it, and how much is free.
;; Out: d0 = 1
ShowDiskInfo = $E1909E

;; Shows the dialog with the preferences, and keeps what is chosen.
;; Out: d0 = 1 when the screen's resolution has to change, else 0
ChoosePreferences = $E191B6

;; Tells how large a disk is and how much of it is free, in bytes.
;; Out: d0 = 1
MeasureDisk = $E19338

;; Shows the dialog for a drive's icon. A letter without an icon makes a new one next to this one, and the letter of
;; another icon gives that one the name.
;; Out: d0 = 1 when the desktop's icons have changed, else 0. By a fault it is also 0 when another icon got this one's
;;   name as it was.
InstallDrive = $E1939A

;; Shows the dialog for a program: how it is started, which documents it opens, and whether it starts with the system.
;; Out: d0 = 1, also when nothing was changed, or 0 for Cancel or when there is no record left
InstallProgram = $E19614

;; Makes the Desktop ready to read another directory: no memory is taken for its files yet.
StartListing = $E199DE

;; Makes all `FolderRecord` records free.
StartFolders = $E19A00

;; Makes a path of its parts: `C:\`, the folders, the name, a point, and what follows it.
;; Out: d0 = 1, or 0 when the folders have 108 characters or more. The test adds 13 for the rest. With the pattern `*.*`
;;   the rest has 7.
MakePath = $E19A6A

;; Takes a path apart: the drive's letter, the folders, the name, and what follows its point. Without a letter it is the
;; current drive.
TakePathApart = $E19AF0

;; Gives back the memory for the files of a `FolderRecord`.
FreeFiles = $E19BC2

;; Takes a `ListedFile`. For the first one it takes all free memory.
;; Out: d0 = its address, or 0 when there is none left
TakeFileRecord = $E19BE6

;; Takes a `FolderRecord`.
;; Out: d0 = its address, or 0 when there is none left
TakeFolderRecord = $E19C5A

;; Takes a `FolderRecord` for a path. When the path is too long, the record isn't given back: it stays taken until the
;; Desktop starts again.
;; Out: d0 = its address, or 0 when there is none left or the path is too long
MakeFolderRecord = $E19C9A

;; Gives a `FolderRecord` and the memory for its files back.
FreeFolderRecord = $E19CE0

;; Tells in which order two files come.
;; Out: d0 = above 0 when the second one comes first, below 0 when the first does, and 0 when they are equal
CompareFiles = $E19D1E

;; Sorts the files of a directory, folders first, and links them in this order.
;; Out: d0 = the first `ListedFile`
SortFiles = $E19DFC

;; Reads the files and folders of a directory and sorts them. Hidden files and those of the system are left out, as are
;; the two entries of the folder itself and the one above it.
;; Out: d0 = what the last GEMDOS call has returned, or <NO_RECORDS_LEFT> when there was no memory for even one file.
;;   When there was some, but not for all, nothing tells of it.
ReadFolder = $E1A014

;; Shows one of the Desktop's alerts.
;; Out: d0 = the number of the button
ShowDesktopAlert = $E1A1A8

;; Sends a message about a window's rectangle.
SendWindowMessage = $E1A206

;; Reads the folders of windows anew: those with a path, or all of a drive.
RefreshPath = $E1A254

;; Reads the folder of a window anew, in all windows that show it.
RefreshSameFolder = $E1A2D2

;; Reads a window's folder anew, and has the window drawn.
RefreshWindow = $E1A338

;; Asks for a name and makes a folder in a window's folder.
;; Out: d0 = 1, or 0 when the window's folder is too deep
MakeNewFolder = $E1A3BA

;; Counts the selected files, and then deletes, copies or moves them.
;; Out: d0 = 1 when that was done or tried, and 0 when it wasn't
DoFileWork = $E1A542

;; Does what dropping a folder's selected files on an icon means: a drive gets copies, and the trash can deletes them.
;; Out: d0 = 1 when that was done or tried, else 0
DropOnItem = $E1A638

;; Copies the selected files into a folder that a window shows, or into one in it.
;; Out: d0 = 1 when that was done or tried, else 0
CopyIntoPath = $E1A72A

;; Handles files that were dragged from a window to an icon on the desktop.
;; Out: d0 = what <DropOnItem> says, or for files of the cartridge what the alert has left
DropFilesOnIcon = $E1A80A

;; Handles a drive's icon that was dragged into a window: copies all that is in its root.
;; Out: d0 = 1 when that was done or tried, else 0, but the caller's D7 when there is no `FolderRecord` left
DropDriveOnto = $E1A8AC

;; Handles icons that were dragged from the desktop into a window.
;; Out: d0 = 0
DropIconsIntoWindow = $E1A9A2

;; Handles icons that were dragged from the desktop to another icon there. A drive on another drive copies the whole
;; disk.
;; Out: d0 = 0
DropIconsOnIcon = $E1AA68

;; Handles icons that were dragged to somewhere else.
;; Out: d0 = 0
DropIcons = $E1AC28

;; Finds a window's object that isn't used, one without a size, and gives it a rectangle.
;; Out: d0 = the object, 2 to 5, or 0 when all are used
TakeWindowObject = $E1AD36

;; Gives an object a rectangle, and frees all objects that it contains.
;; Out: d0 = -1
StartItems = $E1ADB4

;; Takes a free object for an icon or a line of text, and adds it to another one.
;; Out: d0 = its number, or 0 when there is none left
TakeItem = $E1AE4C

;; Makes a folder the current one of its drive. For the cartridge it only clears <GemdosFailed>.
;; Out: d0 = 1
OpenPath = $E1AEE4

;; Has a program run after the Desktop, which <DesktopData::PROGRAM> and <DesktopData::COMMAND> name.
;; Out: d0 = what `shel_write` returns
SetProgram = $E1AF7E

;; Makes all icons of a window, or of the desktop for 0, normal.
ClearSelection = $E1B010

;; Makes a window, or the desktop for 0, the one whose icons count as selected.
SelectWindow = $E1B080

;; Draws what is visible of a rectangle of a window, or of the desktop for 0.
RedrawPlace = $E1B0EA

;; Tells an object's rectangle, as it is in the tree.
GetPlaceInTree = $E1B1AC

;; Tells an object's <ScreenObject::DETAILS>.
;; Out: d0 = the details
GetObjectDetails = $E1B212

;; Moves a place to the nearest column that is a multiple of 16, and below the menu bar.
AlignPlace = $E1B22A

;; Draws a box that grows from a selected icon to a rectangle, makes the icon normal, and opens the window, if that is
;; wanted.
GrowFromIcon = $E1B294

;; Closes a window, if that is wanted, and draws a box that shrinks from it to an icon's place.
ShrinkWindow = $E1B392

;; Gives a window its full size, or when it has that its last one.
ChangeWindowSize = $E1B3EA

;; Reads a folder and shows it in a window.
;; Out: d0 = 1
ShowFolder = $E1B4A6

;; Opens a file: starts a program or the program that belongs to a document, or shows or prints a document without one.
;; Out: d0 = 1 when the Desktop ends for a program, else 0. For a document that was shown it is 1 too.
OpenListedFile = $E1B602

;; Opens a window for a drive or the cartridge.
;; Out: d0 = 0
OpenDrive = $E1B902

;; Has a window show another folder.
;; Out: d0 = 0
GoToFolderInWindow = $E1B9CA

;; Opens an icon.
;; Out: d0 = 1 when the Desktop ends for a program. After a document was shown it is 1 too.
OpenSelected = $E1BA6E

;; Shows what is known of an icon.
;; Out: d0 = 0
ShowInfo = $E1BBBE

;; Asks whether to format the disk of a drive's icon, and starts the dialog for it.
;; Out: d0 = 0
FormatDisk = $E1BCB4

;; Closes a window for good, with a box that shrinks to the icon it was opened from.
;; Out: d0 = 0
CloseFolderWindow = $E1BD5C

;; Has a window show the folder above, with a box that shrinks to the window's middle.
;; Out: d0 = 0
GoUpInWindow = $E1BE02

;; Closes a window's folder: it shows the one above, and the window closes for a root or when that is wanted.
;; Out: d0 = 0
CloseFolder = $E1BEA8

;; Whether a drive exists and has a disk that can be read. A missing drive gets an alert, and a disk that can't be read
;; the system's own.
;; Out: d0 = 1 when it can be used, else 0
CanUseDrive = $E1BF58

;; Starts the rainbow, unless the monitor is a monochrome one. Timer C stops meanwhile, as its interrupt would come
;; between those of the lines.
;; Uses: d0
StartRainbow = $E1C01C

;; Ends the rainbow, and gives the vectors, the color and timer C back.
;; Uses: d0, a0
StopRainbow = $E1C074

;; The keyboard's and the MIDI's interrupt while the rainbow runs: goes on with the routine from before, but lets the
;; MFP interrupt it.
LetTimerBIn = $E1C0C0

;; The vertical blanking's interrupt while the rainbow runs: has timer B interrupt at the emblem's first line, and goes
;; on with the routine from before. As timer C is stopped, it calls that timer's routine three times itself, which keeps
;; the clock going.
PrepareRainbow = $E1C0CA

;; Has timer B interrupt after some lines of the picture, and from then on each time after as many.
;; In: d0 = the number of lines, a byte
SetTimerB = $E1C0FE

;; Timer B's interrupt while the rainbow runs: gives a line its color. Of its 36 interrupts the first 23 give colors of
;; the rainbow, the next 10 grays, and 2 more the end of the table's rainbow. The last one gives back the color from
;; before.
ColorLine = $E1C120

;; The colors, from the last to the first: 48 that go through the rainbow, and 10 grays.
RainbowColors = $E1C190

;; Makes the mouse pointer the busy bee, or the arrow again.
ShowBusy = $E1C204

;; Finds what belongs to an object on the desktop or in a window.
;; Out: d0 = the `InstalledItem`, or 0; at the last two arguments' addresses the `ListedFile`, a long that is 0 on the
;;   desktop, and, only when a record was found for a file, a word that isn't 0 for a program's own name and is 0 for
;;   its documents
FindItemOfObject = $E1C224

;; Makes lines of the menus ones that can be chosen, or not.
EnableItems = $E1C352

;; Makes the lines of the menus ones that can be chosen, by what is selected and which window is on top.
UpdateMenu = $E1C388

;; Does what a line of the menu `File` says.
;; Out: d0 = 1 when the Desktop has to end
ChooseFromFile = $E1C54A

;; Does what a line of the menu `View` says.
;; Out: d0 = 0
ChooseFromView = $E1C626

;; Does what a line of the menu `Options` says.
;; Out: d0 = 1 when the Desktop has to end for another resolution
ChooseFromOptions = $E1C6F6

;; Handles a click on the desktop or in a window: selects, drags or opens icons.
;; Out: d0 = 1 when the Desktop has to end
HandleClick = $E1C8BE

;; Handles a key: `Esc` has the disk of the top window's drive read anew.
;; Out: d0 = 0
HandleKey = $E1C9FE

;; Does what a choice from the menus says.
;; Out: d0 = 1 when the Desktop has to end
HandleMenu = $E1CA9A

;; Handles a message from the AES about a window or a menu.
;; Out: d0 = 1 when the Desktop has to end
HandleMessage = $E1CBAA

;; Notes how the Desktop looks now, for DESKTOP.INF: the menus' choices and the windows.
KeepSettings = $E1CE34

;; Makes the Desktop look as DESKTOP.INF says, with its windows.
UseSettings = $E1CF68

;; Runs the Desktop: takes memory, reads its resource and DESKTOP.INF, draws the screen, and handles events until it has
;; to end for a program or another resolution.
;; Out: d0 = 0 when GEM starts again in another resolution, else 1
RunDesktop = $E1D092

;; Sets how the windows show files, and the measures that follow from it.
SetView = $E1D576

;; Prepares the tree of the objects: the root, the desktop and four windows, all others free. Then it prepares the
;; windows' records.
StartObjects = $E1D666

;; Takes a `DesktopWindow`, an object for it, and a window of the AES.
;; Out: d0 = the record, or 0 when four windows are open or the AES has none left
TakeWindow = $E1D7A6

;; Gives a window with its object back. The place that it had is the next window's.
FreeWindow = $E1D88A

;; Finds the record of a window.
;; Out: d0 = the `DesktopWindow`, or 0
FindDesktopWindow = $E1D920

;; Puts a window's object above those of the others, and makes its folder the current one.
PutWindowOnTop = $E1D964

;; Finds the window on top, and makes its folder the current one.
;; Out: d0 = the `DesktopWindow`, or 0 when there is no window
FindTopWindow = $E1D9C2

;; Tells the record of a window by its place in the pile.
;; Out: d0 = the `DesktopWindow`, for 1 the lowest one's and for 4 the top one's; those of windows that aren't open are
;;   among them
FindWindowByOrder = $E1DA3E

;; Works out which files of its folder a window shows.
PlanFiles = $E1DA84

;; Notes the `InstalledItem` whose pattern a file's name has.
FindKindOfFile = $E1DB8C

;; Gives the files that a window shows their objects, icons or lines of text, and sets the window's sliders.
PlaceFiles = $E1DBCE

;; Moves what a window shows to another row or column.
ScrollWindow = $E1DF4E

;; Scrolls a window to where its slider was moved.
MoveSlider = $E1E14E

;; Scrolls a window by a row, a column or a page.
StepWindow = $E1E1E6

;; Places the files of all windows anew, and has the windows drawn.
RefreshAllWindows = $E1E27A

;; Finds the next selected object in another one.
;; Out: d0 = its number, or 0 when there is none left
FindNextSelected = $E1E32C

;; Tells the name under an icon on the desktop.
;; Out: d0 = the address of the text
GetIconName = $E1E398

;; Makes a window's information line: how many bytes its files take, and how many there are.
MakeInfoLine = $E1E3C4

;; Makes a window's title: its path up to the pattern, between two spaces.
MakeTitle = $E1E430

;; Reads one of a window's rectangles.
GetWindowArea = $E1E468

;; Keeps the interrupts out until <UnlockInterrupts>.
;; Out: GemStatus = the status from before
;; Keeps: d0-d7, a0-a6
LockInterrupts = $E1E494

;; Lets the interrupts in as they were before <LockInterrupts>.
;; Keeps: d0-d7, a0-a6
UnlockInterrupts = $E1E4A0

;; Keeps the interrupts out until <EnableInterrupts>, without keeping the status as <LockInterrupts> does.
;; Keeps: d0-d7, a0-a6
DisableInterrupts = $E1E4A8

;; Lets all interrupts in.
;; Keeps: d0-d7, a0-a6
EnableInterrupts = $E1E4AE

;; Lets the other processes run, and goes on when it is this one's turn again. It does nothing while <KeepsProcess> is
;; set.
;; Keeps: d0-d7, a0-a6
GiveWay = $E1E4B4

;; Where an accessory's process starts: goes to the start of its program, in user mode. With the interrupts off nothing
;; changes the process on the way.
StartAccessory = $E1E540

;; Prepares the start of a process: puts an exception's return onto its stack, to a routine in supervisor mode.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, and the routine's address
;; Uses: d0, a0-a2
PushStart = $E1E56E

;; Tells the drives that exist, by setting the current drive to what it is.
;; Out: d0 = the drives as bits, bit 0 for A
ReadDrives = $E1E5A4

;; An empty text.
NoCommand = $E1E5B2

;; Calls GEMDOS and keeps its answer in <GemdosAnswer> and <GemdosFailed>.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer; d1 = <GemdosFailed>; zero = true when it is right
PassToGemdos = $E1E5B4

;; Loads a program without starting it, and gives back the memory that it doesn't need.
;; In: a7 = the stack, with the return address, a word that isn't used (the file's handle), the address of its path, and
;;   the address for that of its `BasePage`
;; Out: d0 = 1, or -1 when it can't be loaded or its memory can't be made smaller
LoadProgramFile = $E1E5BA

;; Finds the first file that matches a pattern: GEMDOS's `Fsfirst`.
;; In: a7 = the stack, with the return address, the path's address, and the attributes, a word
;; Out: d0 = 1 when there is one, else 0. When it is only that there is none, <GemdosAnswer> is <NO_MORE_FILES_ERROR>.
CallFsfirst = $E1E60A

;; Finds the next file that matches the pattern: GEMDOS's `Fsnext`.
;; Out: d0 = 1 when there is one, else 0, as <CallFsfirst> tells it
CallFsnext = $E1E634

;; Opens a file: GEMDOS's `Fopen`.
;; In: a7 = the stack, with the return address, the path's address, and how to open it, a word
;; Out: d0 = the handle, or 0 with <GemdosFailed> set. <GemdosAnswer> is <GEM_NO_FILE> when there is no such file.
CallFopen = $E1E640

;; Reads from a file: GEMDOS's `Fread`.
;; In: a7 = the stack, with the return address, the handle, the count of the bytes, which are words, and the address for
;;   them
;; Out: d0 = how many it has read, or GEMDOS's error
CallFread = $E1E666

;; Writes to a file: GEMDOS's `Fwrite`.
;; In: a7 = the stack, with the return address, the handle, the count of the bytes, which are words, and their address
;; Out: d0 = how many it has written, or GEMDOS's error
CallFwrite = $E1E66A

;; Changes the place in a file: GEMDOS's `Fseek`.
;; In: a7 = the stack, with the return address, the handle, from where it is counted, two words, and the distance, a
;;   long
;; Out: d0 = the new place, or GEMDOS's error
CallFseek = $E1E688

;; Tells a drive's current folder: GEMDOS's `Dgetpath`.
;; In: a7 = the stack, with the return address, the drive, a word, 1 for A, and the address for the path
;; Out: d0 = GEMDOS's answer
CallDgetpath = $E1E69E

;; Makes a folder: GEMDOS's `Dcreate`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = 1 when it was made, else 0. When it can't be made, <GemdosAnswer> is <GEM_NO_ACCESS>.
CallDcreate = $E1E6B2

;; Sets a file's time and date: GEMDOS's `Fdatime`.
;; In: a7 = the stack, with the return address, the handle, the time and the date, three words
;; Out: d0 = GEMDOS's answer
CallFdatime = $E1E6D6

;; Finds a disk's label.
;; In: a7 = the stack, with the return address, the drive, a word, 1 for A, and the address for the label
;; Out: d0 = 1 when it has one, else 0
ReadDiskLabel = $E1E6F0

;; What follows the drive's letter.
AllFiles = $E1E752

;; Gives a file another name: GEMDOS's `Frename`.
;; In: a7 = the stack, with the return address and the addresses of the old name and the new one
;; Out: d0 = GEMDOS's answer
CallFrename = $E1E758

;; Takes memory: GEMDOS's `Malloc`, with the size made even.
;; In: a7 = the stack, with the return address and the size, a long
;; Out: d0 = its address, or 0 with <GemdosFailed> set. When there is memory, <GemdosFailed> stays as it was.
CallMalloc = $E1E772

;; Tells the size of the largest free piece of memory.
;; Out: d0 = its bytes
MeasureFreeMemory = $E1E7A0

;; Shows a character: GEMDOS's `Cconout`.
;; In: a7 = the stack, with the return address and the character, a word
;; Out: d0 = GEMDOS's answer
CallCconout = $E1E7AE

;; Reads a key without waiting, or shows a character: GEMDOS's `Crawio`.
;; In: a7 = the stack, with the return address and $FF to read, or the character, a word
;; Out: d0 = the key, or 0
CallCrawio = $E1E7B2

;; Prints a character: GEMDOS's `Cprnout`.
;; In: a7 = the stack, with the return address and the character, a word
;; Out: d0 = 0 when the printer doesn't answer, and otherwise -1
CallCprnout = $E1E7B6

;; Tells the current drive: GEMDOS's `Dgetdrv`.
;; Out: d0 = the drive, 0 for A
CallDgetdrv = $E1E7BA

;; Sets where <CallFsfirst> puts what it finds: GEMDOS's `Fsetdta`.
;; In: a7 = the stack, with the return address and the address of a `FileMatch`
CallFsetdta = $E1E7BE

;; Closes a file: GEMDOS's `Fclose`.
;; In: a7 = the stack, with the return address and the handle, a word
;; Out: d0 = GEMDOS's answer
CallFclose = $E1E7C2

;; Changes the current folder: GEMDOS's `Dsetpath`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
CallDsetpath = $E1E7C6

;; Changes the current drive: GEMDOS's `Dsetdrv`.
;; In: a7 = the stack, with the return address and the drive, a word, 0 for A
;; Out: d0 = the drives that exist as bits, bit 0 for A
CallDsetdrv = $E1E7CA

;; Tells or changes a file's attributes: GEMDOS's `Fattrib`.
;; In: a7 = the stack, with the return address, the path's address, 1 to change them, and the attributes, which are
;;   words
;; Out: d0 = GEMDOS's answer
CallFattrib = $E1E7CE

;; Deletes a file: GEMDOS's `Fdelete`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
CallFdelete = $E1E7D2

;; Deletes a folder: GEMDOS's `Ddelete`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
CallDdelete = $E1E7D6

;; Makes a file: GEMDOS's `Fcreate`.
;; In: a7 = the stack, with the return address, the path's address, and the attributes, a word
;; Out: d0 = the handle, or GEMDOS's error
CallFcreate = $E1E7DA

;; Gives memory back: GEMDOS's `Mfree`.
;; In: a7 = the stack, with the return address and the memory's address
;; Out: d0 = GEMDOS's answer
CallMfree = $E1E7DE

;; Calls GEMDOS, without a return address of its own in the way of the arguments.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer; d1 = <GemdosFailed>; zero = true when it is right
TrapGemdos = $E1E7F6

;; Makes a folder the current one of a drive, and the drive the current one.
;; In: a7 = the stack, with the return address, the drive, a word, 0 for A, and the path's address
;; Out: d0 = the answer of `Dsetpath`
GoToFolder = $E1E81A

;; Gives the trap 2 back to the VDI alone.
GiveBackGemTrap = $E1E838

;; Has the trap 2 go to the AES first.
TakeGemTrap = $E1E844

;; Has the trap 2 and the critical errors go to the AES again, after a program may have changed that.
;; Out: d0 = the routine for critical errors from before
TakeTrapAndErrors = $E1E85A

;; Sets GEMDOS's routine for critical errors.
;; In: d0 = its address, or <KEEP_VECTOR>
;; Out: d0 = the one from before
SetErrorRoutine = $E1E86A

;; Gives GEMDOS its routine for critical errors back.
;; Out: d0 = the AES's routine
GiveBackErrorRoutine = $E1E87A

;; Has the AES show the critical errors, with <ShowCriticalError>.
;; Out: d0 = the routine from before, as <OldErrorRoutine>
TakeErrorRoutine = $E1E882

;; GEMDOS's routine for critical errors while GEM runs: shows an alert about the drive.
;;
;; The alert can let the other processes run. So the process gets another stack for that time. From TOS 1.04 on, what
;; its `ProcessContext` has as its stack is kept too.
;; In: a7 = the stack, with the return address, the error, and the drive, which are words
;; Out: d0 = <TRY_AGAIN>, or the error to give up
;; Uses: d1-d2, a0-a2
ShowCriticalError = $E1E894

;; Starts a program and waits until it ends. Meanwhile the program's calls of the AES, which <AesTrap> takes, get the
;; process's stack from <PROCESS_ROOM> bytes further down on.
;; In: a7 = the stack, with the return address, the program's path, the way for `Pexec`, a word, and the command line's
;;   address
;; Out: d0 = the program's answer, or GEMDOS's error; also in <GemdosAnswer> when it isn't 0
RunProgramNow = $E1E922

;; Multiplies two longs, with their signs.
;; Out: d0 = the product's low 32 bits
;; Uses: d1-d2
MultiplyNumbers = $E1E9A0

;; Divides two longs, with their signs. A division by 0 goes to the vector of the 68000 for that.
;;
;; What is left gets the quotient's sign, not the dividend's.
;; Out: d0 = the quotient; DivisionRemainder = what is left
;; Keeps: d1-d7
DivideNumbers = $E1E9F4

;; The routine of the trap 2. The VDI's calls go on to its own routine.
;;
;; For the AES's, the registers but D0 go onto the program's own stack, and the process gets the stack in
;; <ProcessContext::STACK>, which its start or <RunProgramNow> has set and each call leaves as it was. So the supervisor
;; stack is free. At the end A0 is the program's stack pointer from before the registers.
;; In: d0 = <AES_CALL>, <GIVE_WAY_CALL>, 0 to end the program, or a number for the VDI; d1 = the address of the call's
;;   `GemArguments`
;; Out: d0 = 0 after a call of the AES, a word
;; Keeps: d1-d7, a1-a6
AesTrap = $E1EA92

;; Draws a file's line of text, for the VDI's stack is too small for that: calls <DrawFileText>, or up to TOS 1.02
;; `DrawFileLine`, with the stack at <CallStack>.
;; In: a7 = the stack, with the return address and the address of the `DrawingRequest`
;; Out: d0 = what that routine says
DrawListedFile = $E1EB24

;; Tells an event's process that it has happened, and has the process run again when it waits for that.
;; In: a7 = the stack, with the return address and the `EventBlock`
;; Uses: d0-d2, a0-a2
MarkEvent = $E1EB44

;; Puts an event that has happened into <FinishedEvents>, and tells its process.
;; In: a7 = the stack, with the return address and the `EventBlock`
;; Uses: d0-d2, a0-a2
FinishEvent = $E1EBA8

;; Puts an event at the start of a list.
;; In: a7 = the stack, with the return address, the `EventBlock`, and the address of the list's start
;; Uses: d0-d2, a0-a2
AddEvent = $E1EBFA

;; Takes an event that isn't awaited any more out of its list, and gives its block back.
;; In: a7 = the stack, with the return address and the `EventBlock`
;; Uses: d0-d2, a0-a2
DropEvent = $E1EC34

;; Waits until one of some events has happened.
;; In: a7 = the stack, with the return address and the events' bits, a word
;; Out: d0 = the bits of all events of the process that have happened, a word
;; Uses: d1-d2, a0-a2
AwaitEvents = $E1EC8C

;; Has the process wait for something: gives it a block, and puts that into the right list. What has already happened
;; gets into <FinishedEvents> at once.
;;
;; There are faults. Without a free block it goes on with the address 0. And a time is counted from when <TimerEvents>
;; was last brought up to date, <TicksPassed> ago, so when another event comes first, this one is that much too early.
;; In: a7 = the stack, with the return address, the `EventKind`, a word, and its argument, a long
;; Out: d0 = the event's bit, a word
;; Uses: d1-d2, a0-a2
StartEvent = $E1ECCC

;; Takes the answer of an event that has happened, and gives the block back.
;; In: a7 = the stack, with the return address and the event's bit, a word
;; Out: d0 = the low word of <EventBlock::ANSWER>, or 100 when the process has no such event, or 101 when it hasn't
;;   happened; AnsweredButtons = the answer's high word, only when it is taken
;; Uses: d1-d2, a0-a2
TakeEvent = $E1EF7A

;; Ends the wait for some events: those that haven't happened are taken back.
;;
;; For the buttons it takes one off <ClickWaiters> for each event that waits for several clicks. After the first block
;; of <ProcessInput::BUTTON_EVENTS> it goes on by the list of the process's events, and so it takes the other kinds'
;; <EventBlock::WAITS_FOR> for clicks too.
;; In: a7 = the stack, with the return address and the events' bits, a word
;; Out: d0 = the bits of those that have happened, a word
;; Uses: d1-d2, a0-a2
CancelEvents = $E1F040

;; Loads an accessory and starts its process. The first one uses the third record of <GemMemory::PROCESSES>, and the
;; others get memory for theirs.
;;
;; When a later one can't be loaded, that memory isn't given back.
;; In: a7 = the stack, with the return address, the address of the file's name, and how many accessories there are, a
;;   word
;; Out: d0 = 1, or 0 when it wasn't loaded
;; Uses: d1-d2, a0-a2
LoadAccessory = $E1F102

;; Starts the accessories: first those of a cartridge, whose number isn't limited, and then, while there are fewer than
;; six, the files `*.ACC` in the root of drive C, or in that of the current drive when C has none. It tries no more than
;; six files. It does nothing about files when <ReadsDesktopFile> is 0.
;; Uses: d0-d2, a0-a2
LoadAccessories = $E1F1C4

;; Gives the accessories' memory back: their environments, their programs, and the memory for their processes.
;; Uses: d0-d2, a0-a2
FreeAccessories = $E1F2C8

;; Takes memory for the process of another accessory: its `ProcessRecord`, its `ProcessContext` with the stack, its
;; `ProcessInput`, and five `EventBlock` records more.
;; Out: d0 = 1, or 0 when there isn't enough memory
;; Uses: d1-d2, a0-a2
MakeProcessMemory = $E1F342

;; Sends a message, and waits until the mouse's left button isn't pressed. Meanwhile the other processes run.
;; In: a7 = the stack, with the return address, and seven words: the `GemMessageKind`, or 0 to send nothing, the number
;;   of the process, and the message's last five words
;; Uses: d0-d2, a0-a2
SendWhenReleased = $E1F3E8

;; Handles a click on a window. In the window on top it follows the mouse, for the title and the sliders and the box for
;; the size, and tells the window's process what was done to the window's borders. A click on another window only asks
;; for it to come to the top.
;; In: a7 = the stack, with the return address, the window, and the mouse's place, x and y, which are words
;; Uses: d0-d2, a0-a2
HandleWindowClick = $E1F428

;; Handles a click outside of the work area of the window on top; up to TOS 1.62 not one that <ShowMenuBar> has made up.
;; In: a7 = the stack, with the return address and the mouse's place, x and y, which are words
;; Uses: d0-d2, a0-a2
HandleBorderClick = $E1F748

;; When the mouse has come to the menu's titles: shows the menus, and tells about a choice. For an accessory's line it
;; is the accessory that gets the message, and otherwise the first program, though it is meant to be the process that
;; has shown the menu.
;; In: a7 = the stack, with the return address and the mouse's place, x and y, which are words
;; Uses: d0-d2, a0-a2
HandleMenuBar = $E1F790

;; Gives a process the keyboard and the mouse, and a rectangle where clicks are always its own.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, and the rectangle's address
;; Uses: d0-d2, a0-a2
GiveMouse = $E1F854

;; What the screen manager's process does, without an end: waits for a click that is for it, or for the mouse to come to
;; the menu.
RunScreenManager = $E1F8B8

;; Makes the process of the screen manager.
;; Out: d0 = its `ProcessRecord`
;; Uses: d1-d2, a0-a2
StartScreenManager = $E1F94A

;; Has the AES use the mouse pointer for itself, as an arrow that is shown, or gives it back as it was before.
;; In: a7 = the stack, with the return address, and a word, not 0 to take the pointer
;; Uses: d0-d2, a0-a2
TakePointer = $E1F984

;; Gives the process that runs the mouse and the keyboard alone, and switches the menu off, or ends that. It does
;; nothing more when it is called again before the end.
;;
;; Taking it also takes the screen, as <LockScreen> does, until the end.
;; In: a7 = the stack, with the return address, and a word, not 0 to take the mouse
;; Uses: d0-d2, a0-a2
TakeMouse = $E1FA20

;; Has the dispatcher call a routine later: puts the call into <GemMemory::CALLS>. It is also called by interrupts.
;; In: a7 = the stack, with the return address, the routine's address, and its argument, a long
;; Out: d0 = 1, or 0 when 32 calls wait already
;; Uses: d1-d2, a0-a2
AddPendingCall = $E1FAC4

;; Makes a process one that can run, and puts it behind the others that can.
;; In: a7 = the stack, with the return address and the `ProcessRecord`
;; Uses: d0-d2, a0-a2
AppendProcess = $E1FB24

;; Makes the calls of <GemMemory::CALLS>. Meanwhile <CurrentProcess> is -1.
;;
;; While <RecordEvents> records, each call is copied to its buffer first. A time that follows another is added to that
;; one instead. The key Control and `\` ends the recording. For the first call it looks at what is before the buffer.
;; Uses: d0-d2, a0-a2
RunPendingCalls = $E1FB54

;; Asks the VDI for a key, and for the keys Shift, Control and Alternate. When there is a key, or the others have
;; changed, <HandleTypedKey> is to be called. No key is read while the keyboard's owner has 8 that wait.
;; Uses: d0-d2, a0-a2
ReadKeyboard = $E1FC70

;; The dispatcher: leaves the process that runs, and chooses the next one that can, which becomes <CurrentProcess>.
;;
;; Up to TOS 1.04, <GiveWay> comes here with the process's status, A0 and return address on the stack, and this keeps
;; the registers and goes to the process that is chosen. From TOS 1.06 on, <GiveWay> calls this and does the rest.
;;
;; A process that waits goes into <WaitingList>, unless one of its events has happened. When no process can run, the
;; calls and the keyboard are looked at until one can.
SwitchProcess = $E1FD10

;; Takes a number of the timer's interrupts off the times in <TimerEvents>, and finishes the events whose time has come.
;; In: a7 = the stack, with the return address and the number, a long
;; Uses: d0-d2, a0-a2
HandleTicks = $E1FDAC

;; Takes a lock for the process that runs, when it is free or already its own.
;; In: a7 = the stack, with the return address and the `LockRecord`
;; Out: d0 = 1, or 0 when another process has it
;; Uses: d1-d2, a0-a2
TryLock = $E1FE18

;; Starts the event of a lock: it has happened at once when the lock is free.
;; In: a7 = the stack, with the return address, the `EventBlock`, and the `LockRecord`
;; Uses: d0-d2, a0-a2
AwaitLock = $E1FE54

;; Gives a lock back, once for each time that it was taken. Then the process that has come last of those that wait gets
;; it.
;; In: a7 = the stack, with the return address and the `LockRecord`
;; Uses: d0-d2, a0-a2
GiveUpLock = $E1FE8E

;; Takes the first key that waits for a process.
;; In: a7 = the stack, with the return address and the address of <ProcessInput::KEYS>
;; Out: d0 = the key, a word
;; Uses: d1-d2, a0-a2
TakeTypedKey = $E1FEDA

;; Forgets the keys that wait for the process that runs.
;; Uses: d0-d2, a0-a2
DropKeys = $E1FF10

;; Finishes an event that has happened: adds the answer's low word, and takes the event out of its list.
;; In: a7 = the stack, with the return address, the `EventBlock`, and the answer, a word
;; Uses: d0-d2, a0-a2
AnswerEvent = $E1FF34

;; Takes over a key and the state of Shift, Control and Alternate, as <ReadKeyboard> has them.
;; In: a7 = the stack, with the return address, the key, or 0, and the state, two words
;; Uses: d0-d2, a0-a2
HandleTypedKey = $E1FF76

;; Gives a process a key: to an event that waits for one, or else into the queue. The queue has room for 8, and further
;; keys are lost.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, and the key, a word
;; Uses: d0-d2, a0-a2
GiveKey = $E1FF9A

;; Takes over the state of the mouse's buttons, and chooses the process for a click with the left one: in <OwnedArea>
;; its owner, on the desktop the owner of window 0, and in the menu bar or on a window the screen manager. When the
;; screen manager is the mouse's owner already, it stays so. From TOS 2.06 on `FindMouseOwner` makes the choice.
;; In: a7 = the stack, with the return address, the buttons, and how often they were clicked, two words
;; Uses: d0-d2, a0-a2
HandleButtons = $E1FFF8

;; Whether the mouse's buttons are as an event waits for.
;; In: a7 = the stack, with the return address, the buttons, a word, and four bytes: 0, or 1 to wait until the buttons
;;   aren't as told; the number of clicks; the buttons that count; and their state
;; Out: d0 = 1 when the event has happened, else 0
;; Uses: d1-d2, a0-a2
MatchButtons = $E20102

;; Tells the events of a process that wait for the mouse's buttons what these are now, and finishes those that have
;; happened. Their answer is the number of the clicks, but not more than the event has asked for.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, the buttons, and the number of the clicks, words
;; Uses: d0-d2, a0-a2
TellButtons = $E2015A

;; Takes over the mouse's place. The VDI is asked for it, as the call may be late. Moving more than two pixels ends the
;; wait for another click.
;;
;; For <PlayEvents> the place is the one that the call has: the pointer is drawn there, and the VDI is told.
;;
;; When no button is pressed and the mouse has come to the menu's titles, the screen manager becomes its owner.
;; In: a7 = the stack, with the return address and the place, x and y, words
;; Uses: d0-d2, a0-a2
HandleMouse = $E201DA

;; Tells the events of a process that wait for the mouse to enter or leave a rectangle where the mouse is, and finishes
;; those that have happened.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, and the place, x and y, words
;; Uses: d0-d2, a0-a2
TellMousePlace = $E20328

;; Whether the mouse is where an event waits for it.
;; In: a7 = the stack, with the return address, the `EventBlock`, and the mouse's place, x and y, words
;; Out: d0 = 1 when the event has happened, else 0
;; Uses: d1-d2, a0-a2
MatchPlace = $E2036A

;; Whether a process has a name or a number.
;; In: a7 = the stack, with the return address, the name's address, or 0 to look at the number, the number, a word, and
;;   the `ProcessRecord`
;; Out: d0 = 1 or 0
;; Uses: d1-d2, a0-a2
IsProcess = $E203DE

;; Finds a process by its name or its number.
;; In: a7 = the stack, with the return address, the name's address, or 0 to look for the number, and the number, a word
;; Out: d0 = the `ProcessRecord`, or 0 when there is none
;; Uses: d1-d2, a0-a2
FindProcess = $E2043E

;; Finds a record for a new process, and gives it its number: one of the three in `GemMemory`, or the last memory in
;; <AccessoryRecords>, which it counts then.
;; Out: d0 = the `ProcessRecord`
;; Uses: d1-d2, a0-a2
TakeProcessRecord = $E204DA

;; Names a process by a file's name, up to its ending, with spaces behind.
;; In: a7 = the stack, with the return address, the `ProcessRecord`, and the name's address
;; Uses: d0-d2, a0-a2
SetProcessName = $E20554

;; Makes a process that is ready to run.
;; In: a7 = the stack, with the return address, the routine that it starts with, the address of its name, and what
;;   <ProcessRecord::START> gets
;; Out: d0 = the `ProcessRecord`
;; Uses: d1-d2, a0-a2
StartProcess = $E2058E

;; Copies bytes into a process's queue or out of it. A message to redraw a part of a window isn't added when there is
;; one for the same window already: that one's rectangle gets larger instead.
;; In: a7 = the stack, with the return address, not 0 to write, a word, the `ProcessRecord`, and the `QueueRequest`
;; Uses: d0-d2, a0-a2
MoveQueueBytes = $E205D6

;; Starts the event of reading from a process's queue or of writing to it. It has happened at once when the queue has
;; any bytes, or has the room. Then an event that waits to do the opposite is finished too, without a look at how many
;; bytes or how much room it needs. For a process that doesn't exist, it goes on with the address 0.
;; In: a7 = the stack, with the return address, not 0 to write, a word, the `EventBlock`, and the `QueueRequest`
;; Uses: d0-d2, a0-a2
UseQueue = $E206B6

;; Takes a `VisiblePiece` that isn't used.
;; Out: d0 = its address, or 0 when there is none
;; Uses: d1-d2, a0-a2
TakePiece = $E207AC

;; Makes the piece at one side of a window that covers a part of another piece. It doesn't look whether there is a free
;; `VisiblePiece`, and would write to the address 0.
;; In: a7 = the stack, with the return address, the side, a word, 0 above, 1 at the left, 2 at the right and 3 below,
;;   the covering window's place as a `VisiblePiece`, and the covered piece
;; Out: d0 = the new piece, whose next one is the covered one
;; Uses: d1-d2, a0-a2
MakePiece = $E207CE

;; Cuts a window's place out of a piece of a lower window: the piece is replaced by up to four around the place.
;; In: a7 = the stack, with the return address, the place as a `VisiblePiece`, the piece, and the piece before it, or
;;   the address where the list starts
;; Out: d0 = the last of the new pieces, or what the third argument has been when nothing of the piece is left, or 0
;;   when the two have nothing in common
;; Uses: d1-d2, a0-a2
SplitPiece = $E208BA

;; Cuts <CoveringPiece> out of a window's visible pieces, and notes in the bit 1 of <WindowRecord::FLAGS> when that has
;; changed them. <VisitObjects> calls it for each window below another.
;; In: a7 = the stack, with the return address, the tree, and the window, a word
;; Uses: d0-d2, a0-a2
CutPieces = $E209B6

;; Gives a window its visible pieces anew: a single one for its whole place, which is cut out of those of all lower
;; windows. A window without a size gets none. <VisitObjects> calls it for each window from the lowest up.
;; In: a7 = the stack, with the return address, the tree, and the window, a word
;; Uses: d0-d2, a0-a2
FindPieces = $E20A14

;; Does a call of the AES.
;; In: a7 = the stack, with the return address, the function's number, a word, the address of the program's
;;   `GlobalArray`, and the addresses of the arguments that are words, of the answers, and of the arguments that are
;;   addresses
;; Out: d0 = the first answer, a word. The others are at their address. Some functions don't set it, and it is 1 then.
;; Uses: d1-d2, a0-a2
RunGemCall = $E20AD6

;; Does a call of the AES with the arrays of a program. The counts in the `GemControl` aren't checked against the room
;; in the frame. An answer that is an address is only given for the function 112, `rsrc_gaddr`.
;; In: a7 = the stack, with the return address and the address of the `GemArguments`
;; Uses: d0-d2, a0-a2
HandleGemCall = $E21398

;; Reads from a process's queue or writes to it, and waits until that is possible.
;; In: a7 = the stack, with the return address, <EventKind::READ> or <EventKind::WRITE>, a word, and a `QueueRequest` in
;;   its full size
;; Uses: d0-d2, a0-a2
PassMessage = $E21470

;; Finds a process by its name.
;; In: a7 = the stack, with the return address and the address of the name, 8 characters and an end
;; Out: d0 = its number, or -1 when there is none, a word
;; Uses: d1-d2, a0-a2
FindProgramNumber = $E21488

;; Plays events that <RecordEvents> has recorded: has the calls made that the interrupts would have asked for.
;;
;; A recorded time counts the timer's interrupts, but it is taken for milliseconds here, so that all times get too
;; short. None is shorter than an interrupt.
;; In: a7 = the stack, with the return address, the events' address, their number, a word, and the speed, a word, with
;;   100 for that of the recording
;; Uses: d0-d2, a0-a2
PlayEvents = $E214C6

;; Records what the user does, until the room is used up or Control and `\` are pressed. The recorded calls
;; (`PendingCall`) then get a number for their routine: 0 for a time, 1 for the mouse's buttons, 2 for its movements,
;; and 3 for a key.
;; In: a7 = the stack, with the return address, the address for the events, and how many fit there, a word
;; Out: d0 = how many there are
;; Uses: d1-d2, a0-a2
RecordEvents = $E21662

;; Tells about the mouse: its place, which is the one at the last change of the buttons when that hasn't been told yet,
;; the buttons of the event, or in TOS 1.00 those of now, where <AnsweredButtons> is the same word as <GemButtons>, and
;; the keys Shift, Control and Alternate.
;; In: a7 = the stack, with the return address and the address for these four words
;; Uses: d0-d2, a0-a2
TellMouse = $E21732

;; Waits for one event.
;; In: a7 = the stack, with the return address, the `EventKind`, a word, and its argument, a long
;; Out: d0 = the event's answer
;; Uses: d1-d2, a0-a2
AwaitOne = $E2178E

;; Waits for a key: the AES's `evnt_keybd`.
;; Out: d0 = the key, a word
;; Uses: d1-d2, a0-a2
WaitForKey = $E217BC

;; Waits for the mouse's buttons: the AES's `evnt_button`.
;; In: a7 = the stack, with the return address, the number of the clicks, with $100 more to wait until the buttons
;;   aren't as told, the buttons that count, and their state, three words, and the address for what <TellMouse> tells
;; Out: d0 = the number of the clicks
;; Uses: d1-d2, a0-a2
WaitForButton = $E217CE

;; Waits until the mouse enters or leaves a rectangle: the AES's `evnt_mouse`.
;; In: a7 = the stack, with the return address, the address of the word and the rectangle for <EventKind::PLACE>, and
;;   the address for what <TellMouse> tells, whose buttons are those of now
;; Out: d0 = 0 when it was so at once, and otherwise the height of the rectangle, which <EventBlock::ANSWER> has kept, a
;;   word
;; Uses: d1-d2, a0-a2
WaitForPlace = $E21812

;; Waits for a message of 16 bytes: the AES's `evnt_mesag`.
;; In: a7 = the stack, with the return address and the address for it
;; Uses: d0-d2, a0-a2
WaitForMessage = $E21844

;; Waits: the AES's `evnt_timer`.
;; In: a7 = the stack, with the return address and the time in milliseconds, a long
;; Uses: d0-d2, a0-a2
WaitForTime = $E21870

;; Whether the mouse belongs to the process that runs, and is where the process waits for it.
;; In: a7 = the stack, with the return address and the address of the word and the rectangle for <EventKind::PLACE>
;; Out: d0 = 1 or 0
;; Uses: d1-d2, a0-a2
TestPlace = $E2189A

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
WaitForEvents = $E218E2

;; Sets how fast two clicks have to follow each other to count as a double click, or only tells it: the AES's
;; `evnt_dclick`.
;; In: a7 = the stack, with the return address, the speed, 0 to 4, and not 0 to set it, two words
;; Out: d0 = the speed, a word
;; Uses: d1-d2, a0-a2
SetClickSpeed = $E21C06

;; Takes one bracketed part of an alert's text to pieces, which are separated by `|`, and puts them into the objects'
;; texts. A `]` or `|` in a piece is written twice. A piece has at most 31 characters, and the rest of a longer one is
;; left out. Within that rest, a doubled `|` also ends the piece and a doubled `]` the whole part, and what comes next
;; starts with the second one.
;; In: a7 = the stack, with the return address, the alert's tree, the alert's text, the first object for the pieces, a
;;   word, the address of the place behind the `[`, a word that is moved on to the place behind the `]`, and the
;;   addresses for the number of the pieces and for the length of the longest
;; Out: d0 = the last piece's length or the longest one's so far, whichever is larger
;; Uses: d1-d2, a0-a2
ParseAlertPart = $E21C42

;; Puts an alert's text into the objects of its tree.
;; In: a7 = the stack, with the return address, the tree, the text, and the addresses for five words: the icon's number,
;;   the number of lines, the longest line's length, the number of buttons, and the width of the buttons, 1 more than
;;   the longest one's text
;; Uses: d0-d2, a0-a2
ParseAlert = $E21D3A

;; Gives an alert's objects their places: the icon at the left, the lines beside it, and the buttons in the middle
;; below. All is in characters, which <FixObject> later makes dots, with dots in the high byte.
;; In: a7 = the stack, with the return address, the tree, and five words: whether there is an icon, the number of lines,
;;   the longest line's length, the number of buttons, and the width of a button
;; Uses: d0-d2, a0-a2
LayOutAlert = $E21DB2

;; Shows an alert and waits for a button: the AES's `form_alert`.
;;
;; It shows it with nothing else on the screen changing: <LockScreen> keeps the other processes from drawing, and what
;; is under it is kept in the memory for the menus.
;; In: a7 = the stack, with the return address, the number of the default button from 1 on, or 0 for none, a word, and
;;   the text
;; Out: d0 = the number of the button that was chosen, a word
;; Uses: d1-d2, a0-a2
ShowAlert = $E21FE8

;; Finds another object in a dialog: the next field that can be typed in, the one before, or the default button.
;; In: a7 = the stack, with the return address, the tree, the object to start from, a word, and what to find, a word: 0
;;   for the next field, 1 for the one before and 2 for the default button
;; Out: d0 = the object, or the one to start from when there is no other, a word
;; Uses: d1-d2, a0-a2
FindField = $E221CC

;; Handles a dialog's own keys: the AES's `form_keybd`.
;;
;; Return and Enter stand for a click on the default button, and Tab and the arrow keys go to another field.
;; In: a7 = the stack, with the return address, the tree, the field that is typed in, a word, the address of the key,
;;   and the address for the object to go to
;; Out: d0 = 0 when the key ends the dialog, and otherwise 1, a word. A key that was handled is set to 0.
;; Uses: d1-d2, a0-a2
HandleDialogKey = $E2225E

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
HandleDialogButton = $E2230A

;; Has the user fill in a dialog: the AES's `form_do`.
;;
;; The mouse and the keys belong to the process until the dialog ends.
;; In: a7 = the stack, with the return address, the tree, and the field to type in first, or 0 for the tree's first, a
;;   word
;; Out: d0 = the object that ended the dialog, with bit 15 for a double click on one with <ObjectFlag::ENDS_ON_PRESS>, a
;;   word
;; Uses: d1-d2, a0-a2
RunDialog = $E22488

;; Does what is needed before a dialog is drawn and after it is done: the AES's `form_dial`.
;; In: a7 = the stack, with the return address, what to do, a word, and the addresses of the small and the large
;;   rectangle: 1 shows a box that grows from the small to the large one, 2 one that shrinks, and 3 has all in the large
;;   one drawn again. 0, which is to reserve the screen, and all else only lets the AES draw on the whole screen, as the
;;   others do too.
;; Uses: d0-d2, a0-a2
PrepareDialog = $E22600

;; Shows an alert whose text is in the AES's own resource.
;; In: a7 = the stack, with the return address, the text's number, a word, the address of what <FormatText> puts into
;;   it, or 0, a long, and the default button, a word
;; Out: d0 = the button that was chosen, from 1 on
;; Uses: d1-d2, a0-a2
ShowSystemAlert = $E22676

;; Shows the alert for an error of a device, and asks whether to try again. <ShowCriticalError> calls it.
;; In: a7 = the stack, with the return address, the error's place in <ErrorTexts>, and the drive, 0 for A, two words
;; Out: d0 = 0 for the first button, `Cancel` or `OK`, and 1 for the second, `Retry`
;; Uses: d1-d2, a0-a2
ShowErrorAlert = $E226C8

;; Shows the alert for an error of GEMDOS: the AES's `form_error`.
;; In: a7 = the stack, with the return address and the error's number as PC-DOS has it, a word: 2 for a file that isn't
;;   found. Numbers above 63 do nothing.
;; Out: d0 = 0 for the first button, and also when nothing was shown, and otherwise 1
;; Uses: d1-d2, a0-a2
ShowGemdosError = $E2273A

;; Finds where the last name of a path begins. After a drive's colon without a `\` it puts one in.
;; In: a7 = the stack, with the return address and the path
;; Out: d0 = the address of the last `\`, or the text's start when it has neither that nor a colon
;; Uses: d1-d2, a0-a2
FindPathEnd = $E227B2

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
RunFileSelector = $E22812

;; Reads a folder and shows its names from the first one on.
;; In: a7 = the stack, with the return address, the path with its pattern, the name in the form of <SplitFileName>, and
;;   the address for the number of names, a word
;; Out: d0 = 1, or 0 when there is no such folder, which an alert tells
;; Uses: d1-d2, a0-a2
ShowSelectorFolder = $E230C0

;; Reads a folder's names into <SelectorNames>: all folders, and the files that fit the pattern. The hidden ones and
;; those of the system are left out.
;; In: a7 = the stack, with the return address, the path with its pattern, the name, the address for the number of
;;   names, a word, and the address for the pattern
;; Out: d0 = 1, or 0 when there is no such folder or drive. With 1 the name is emptied, unless <KeepsName> is set, which
;;   is cleared then.
;; Uses: d1-d2, a0-a2
ReadSelectorFolder = $E231B2

;; Sorts <SelectorNames>. The folders come first, as their mark is the smaller character. It compares names that are
;; half the list apart, then a quarter, and so on.
;; In: a7 = the stack, with the return address, the list and the number of names, a word
;; Uses: d0-d2, a0-a2
SortNames = $E233B0

;; Shows nine names of the list, and puts the slider where they are.
;; In: a7 = the stack, with the return address and the first name's number, a word
;; Uses: d0-d2, a0-a2
ShowLines = $E23478

;; Puts a text into an object of the file selector and draws it.
;; In: a7 = the stack, with the return address, the object, a word, the text, the address for its place in the object,
;;   and the address for its greatest length, a word
;; Uses: d0-d2, a0-a2
SetSelectorText = $E23534

;; Half the difference between a side of a rectangle and one of another size.
;; In: a3 = the rectangle, d2 = 0 for the width and 2 for the height, a7 = the stack, where <FindMiddle> has the size
;; Out: d0 = the difference, a word
;; Uses: d1
HalfDifference = $E23572

;; Finds where a box is in the middle of a rectangle, and the steps from there to the rectangle's corner.
;; In: a7 = the stack, with the return address, the box's width and height, a long, the rectangle, and the addresses for
;;   five words: the box's place, two words, and what <ChooseSteps> tells
;; Uses: d0-d2, a0-a2
FindMiddle = $E23582

;; Takes the arguments of <GrowBox> and <ShrinkBox> and works out what they need. The five words go to the place of the
;; caller's registers D2, D3 and D4 on the stack.
;; In: a7 = the stack of its caller, with the return address, nine registers, the caller's return address, and the
;;   addresses of the small and the large rectangle
;; Out: a4 = the small rectangle, a5 = the large one, a6 = the five words: the place of the small box in the middle of
;;   the large one, what <ChooseSteps> tells
;; Uses: d0-d2, a0-a2
PrepareBoxes = $E235BC

;; Shows a box that moves to the middle of a rectangle and then grows to it: the AES's `graf_growbox`.
;; In: a7 = the stack, with the return address and the addresses of the small and the large rectangle
;; Uses: d0-d2, a0-a2
GrowBox = $E235DE

;; Shows a box that shrinks in the middle of a rectangle and then moves to its place: the AES's `graf_shrinkbox`.
;; In: a7 = the stack, with the return address and the addresses of the small and the large rectangle
;; Uses: d0-d2, a0-a2
ShrinkBox = $E23622

;; Draws a row of boxes, each at a step's distance from the one before. Drawing them again takes them away.
;; In: a7 = the stack, with the return address, nine words: 0 for whole boxes or not 0 for their corners only, the
;;   number of boxes less 1, the first box's rectangle, what is taken from its place for the next one, across and down,
;;   and not 0 when each is larger than the one before by twice that much
;; Uses: d0-d2, a0-a2
DrawBoxes = $E2366E

;; Shows a box that moves from one place to another: the AES's `graf_movebox`.
;; In: a7 = the stack, with the return address, the box's width and height, a long, and the places to move from and to,
;;   x and y in a long each
;; Uses: d0-d2, a0-a2
MoveBox = $E236BA

;; Chooses how many boxes to show on a way: as many as the sum of the two distances has binary digits, and at least one.
;; It also prepares to draw inverting lines.
;; In: a7 = the stack, with the return address, the distances across and down, two words, and the addresses for three
;;   words: the number of boxes less 1, and the steps across and down, each at least 1
;; Uses: d0-d2, a0-a2
ChooseSteps = $E23734

;; Follows the mouse with the button held, and shows an object in one state while the mouse is in it and in another
;; while it is not: the AES's `graf_watchbox`.
;; In: a7 = the stack, with the return address, the tree, the object, and the states for inside and outside, three words
;; Out: d0 = 1 when the button was let go inside, and otherwise 0
;; Uses: d1-d2, a0-a2
WatchObject = $E2377E

;; Waits until the mouse leaves or enters a rectangle or the button is let go.
;; In: a7 = the stack, with the return address, 1 to wait for the mouse outside the rectangle and 0 for the mouse in it,
;;   a word, and the rectangle itself, two longs
;; Out: d0 = 1 while the button is still held, and 0 when it was let go
;; Uses: d1-d2, a0-a2
HoldMouse = $E237D8

;; Draws the lines of a box that is dragged, and of a second one that goes with it.
;; In: a7 = the stack, with the return address, not 0 to draw the second one, a word, the address of the box's
;;   rectangle, and that of what is added to it for the second one
;; Uses: d0-d2, a0-a2
DrawDraggedBox = $E23806

;; Draws the lines of <HoldBox> with the mouse pointer off the screen.
;; In: d7 = not 0 to draw the second box, a word, a4 = what is added for it, a5 = the box's rectangle
;; Uses: d0-d2, a0-a2
DrawForHold = $E23840

;; Shows a box until the mouse moves away from a point or the button is let go.
;; In: a7 = the stack, with the return address, the address of the box's rectangle, the address of what is added to it
;;   for a second box, or of <NoArea> for none, and the point, x and y in a long
;; Out: d0 = 1 when the button is still held, and otherwise 0
;; Uses: d1-d2, a0-a2
HoldBox = $E23856

;; Has the VDI draw anywhere on the screen, with lines that invert the pixels.
;; In: a7 = the stack, with the return address and the lines' color, a word
;; Uses: d0-d2, a0-a2
PrepareInverting = $E23896

;; Has the user drag the lower right corner of a box: the AES's `graf_rubberbox`.
;; In: a7 = the stack, with the return address, the box's place, x and y, its smallest width and height, four words, and
;;   the addresses for the width and the height, two words
;; Uses: d0-d2, a0-a2
DragRubberBox = $E238B4

;; Follows the mouse with the lower right corner of a box as long as the button is held, and may show a second box in
;; it.
;; In: a7 = the stack, with the return address, the box's place, x and y, its smallest width and height, four words, the
;;   address of what is added to the box's rectangle for the second one, or of <NoArea>, and the addresses for the width
;;   and the height
;; Uses: d0-d2, a0-a2
DragCorner = $E238CC

;; Has the user drag a box within a rectangle: the AES's `graf_dragbox`.
;; In: a7 = the stack, with the return address, the box's width and height, its place, x and y, four words, the address
;;   of the rectangle that it has to stay in, and the addresses for the new place, two words
;; Uses: d0-d2, a0-a2
DragBox = $E2393A

;; The size from a place to the mouse in one direction, with both ends counted, but at least a certain one.
;; In: d2 = 0 for the direction across and 2 for that down, a0 = the address of the address for the answer, a7 = the
;;   stack of <MeasureToMouse>
;; Out: a0 = the address behind that
;; Uses: d0-d1, a1
DistanceFrom = $E239D2

;; The width and height of a box from a place to the mouse.
;; In: a7 = the stack, with the return address, the place, x and y, the smallest width and height, four words, and the
;;   addresses for the width and the height
;; Uses: d0-d2, a0-a1
MeasureToMouse = $E239EC

;; Has the user drag an object within another one, and tells where it is then: the AES's `graf_slidebox`. The object
;; itself isn't moved.
;; In: a7 = the stack, with the return address, the tree, the object to stay in, the object to drag, and 0 for a slider
;;   that moves across or else one that moves down, three words
;; Out: d0 = the place, 0 at the left or top to 1000, a word. 0 when there is no room to move.
;; Uses: d1-d2, a0-a2
DragObject = $E23A0E

;; Tells the mouse's place and buttons and the keys Shift, Control and Alternate: the AES's `graf_mkstate`.
;; In: a7 = the stack, with the return address and the addresses for four words
;; Uses: d0-d1, a0-a2
ReadMouseState = $E23A8A

;; Where the four words are: the mouse's place, x and y, its buttons, and the keys.
MouseStateWords = $E23AA2

;; Gives back the memory for what is under a menu.
;; Uses: d0-d2, a0-a2
FreeMenuSave = $E23AB2

;; Tells where the memory for what is under a menu is and how large it is.
;; In: a7 = the stack, with the return address and the addresses for two longs
;; Uses: a0
GetMenuMemory = $E23AC2

;; Calls a function of the VDI for the AES's workstation, whose words and points are where <VdiArrays> says.
;; In: a7 = the stack, with the return address, the function, the number of points and the number of words, three words
;; Uses: d0-d2, a0-a2
CallVdi = $E23AD8

;; Calls a function of the VDI that takes one word.
;; In: a7 = the stack, with the return address, the function and the word, two words
;; Uses: d0-d2, a0-a2
CallVdiWithWord = $E23AF6

;; Opens the VDI's workstation for the screen, works out the AES's measures, takes over the mouse, and asks where it is.
;; Uses: d0-d2, a0-a2
OpenGemScreen = $E23B0E

;; Has the screen show graphics, with the AES's routines for the mouse, or text without them. It does nothing when the
;; screen is so already.
;; In: a7 = the stack, with the return address and 1 for graphics or 0 for text, a word
;; Uses: d0-d2, a0-a2
SetScreenKind = $E23B32

;; Has the VDI call the AES's routines for the mouse.
;; Uses: d0-d2, a0-a2
TakeMouseRoutines = $E23B48

;; Prints the screen.
;; Uses: d0-d2, a0-a2
PrintGemScreen = $E23B6C

;; Changes between the screen for text and that for graphics, or does another part of the VDI's function 5.
;; In: a7 = the stack, with the return address and <START_GRAPHICS> or <START_TEXT>, a word
;; Uses: d0-d2, a0-a2
SwitchScreen = $E23B70

;; Calls a part of the VDI's function 5.
;; In: d0 = the part, a word
;; Uses: d0-d2, a0-a2
CallScreenPart = $E23B74

;; Opens the VDI's workstation for the screen in the resolution of <NextResolution>, which then gets the number of the
;; one that it is.
;; Uses: d0-d2, a0-a2
OpenScreenStation = $E23B80

;; Closes the VDI's workstation.
;; Uses: d0-d2, a0-a2
CloseGemScreen = $E23C22

;; Shows the mouse pointer, however often it was hidden.
;; Uses: d0-d2, a0-a2
ForceMouse = $E23C28

;; Copies a part of the screen to the memory for menus, or back. It is widened to whole words, of 16 pixels.
;; In: a7 = the stack, with the return address, the rectangle, x, y, width and height, four words, the address for its
;;   points on the screen, the address for its points in memory, the `MemoryForm` to make that of the screen, and the
;;   forms to copy from and to
;; Uses: d0-d2, a0-a2
CopyWithMenuMemory = $E23C3C

;; Copies what is under a rectangle into the memory for menus.
;; In: a7 = the stack, with the return address and the address of the rectangle
;; Uses: d0-d2, a0-a2
SaveUnderDialog = $E23CAE

;; Puts what <SaveUnderDialog> has kept back on the screen.
;; In: a7 = the stack, with the return address and the address of the same rectangle
;; Uses: d0-d2, a0-a2
RestoreUnderDialog = $E23CDE

;; Has the VDI call other routines for the mouse, and keeps the ones from before.
;; In: a7 = the stack, with the return address and the addresses of the routines for the buttons and for the movements
;; Uses: d0-d2, a0-a2
SetMouseRoutines = $E23D0E

;; Gives the VDI the routines from before <SetMouseRoutines> again.
;; Uses: d0-d2, a0-a2
PutMouseRoutinesBack = $E23D40

;; Gives the VDI a routine for the timer.
;; In: a7 = the stack, with the return address, the routine, and the address for the one from before
;; Out: d0 = the milliseconds between two calls of it, a word
;; Uses: d1-d2, a0-a2
SetVdiRoutine = $E23D60

;; Gives the mouse pointer a shape.
;; In: a7 = the stack, with the return address and the address of the shape's 37 words
;; Uses: d0-d2, a0-a2
SetMouseShape = $E23D80

;; Tells where the mouse pointer is.
;; In: a7 = the stack, with the return address and the addresses for x and y, two words
;; Uses: a0-a1
GetMousePlace = $E23D9C

;; Tells which of the mouse's buttons are held.
;; Out: d0 = the buttons, bit 0 the left one, a word
GetMouseButtons = $E23DB2

;; Hides the mouse pointer. Each call needs one of <ShowMouse> later.
;; Uses: d0-d2, a0-a2
HideMouse = $E23DBA

;; Shows the mouse pointer again, when it has been hidden only once.
;; Uses: d0-d2, a0-a2
ShowMouse = $E23DD6

;; Opens a workstation of the VDI.
;; In: a7 = the stack, with the return address, the address of the 11 words that say how, the address for the handle, a
;;   word, and the address for the 57 words that the VDI tells about it
;; Uses: d0-d2, a0-a2
OpenStation = $E23DF6

;; Draws lines: the VDI's `v_pline`.
;; In: a7 = the stack, with the return address, the number of points, a word, and the address of the points
;; Uses: d0-d2, a0-a2
VdiPolyline = $E23E42

;; Has the VDI draw only in a rectangle, or everywhere: the VDI's `vs_clip`.
;; In: a7 = the stack, with the return address, 1 for a rectangle or 0 for everywhere, a word, and the address of two
;;   corners
;; Uses: d0-d2, a0-a2
VdiClip = $E23E56

;; Chooses a font by its height: the VDI's `vst_height`.
;; In: a7 = the stack, with the return address, the height, a word, and the addresses for four words: the width and
;;   height of a character and of its cell
;; Uses: d0-d2, a0-a2
VdiTextHeight = $E23E6A

;; Fills a rectangle: the VDI's `vr_recfl`.
;; In: a7 = the stack, with the return address, the address of two corners, and the address of a `MemoryForm`, which
;;   this function has no use for
;; Uses: d0-d2, a0-a2
VdiFill = $E23E98

;; Copies pixels: the VDI's `vro_cpyfm`.
;; In: a7 = the stack, with the return address, the kind of the copy, a word, the address of the corners of the source
;;   and the destination, and the forms to copy from and to, `MemoryForm`
;; Uses: d0-d2, a0-a2
VdiCopyOpaque = $E23EA8

;; Copies a picture of one plane in two colors: the VDI's `vrt_cpyfm`.
;; In: a7 = the stack, with the return address, the write mode, a word, the address of the corners of the source and the
;;   destination, the forms to copy from and to, `MemoryForm`, and the two colors, words
;; Uses: d0-d2, a0-a2
VdiCopyTransparent = $E23EBA

;; Converts a picture between the VDI's form and the screen's: the VDI's `vr_trnfm`.
;; In: a7 = the stack, with the return address, and the forms to convert from and to, `MemoryForm`
;; Uses: d0-d2, a0-a2
VdiConvertForm = $E23ED0

;; Sets the width of lines: the VDI's `vsl_width`.
;; In: a7 = the stack, with the return address and the width, a word
;; Uses: d0-d2, a0-a2
VdiLineWidth = $E23EDA

;; Takes the addresses of two forms among the arguments for the VDI's call.
;; In: a0 = the address of the two addresses
;; Out: a0 = the address behind them
;; Uses: a1
TakeForms = $E23EEA

;; Takes the address of the points among the arguments for the VDI's call.
;; In: a0 = the address of the address
;; Out: a0 = the address behind it
TakePoints = $E23EF6

;; Calls a function of the VDI that takes neither words nor points.
;; In: d0 = the function, a word
;; Uses: d0-d2, a0-a2
CallVdiFunction = $E23EFE

;; Calls a function of the VDI from <VdiFunctions>.
;; In: d0 = the place of its three bytes there, a word
;; Uses: d0-d2, a0-a2
CallVdiFromList = $E23F02

;; What <CallVdiFromList> takes for each function: how many words and points it has, and its number.
VdiFunctions = $E23F26

;; The numbers of the VDI's devices, for the resolution at the same place in <DeviceResolutions>. 5 and 7 stand
;; beside the low resolution too, but the search always ends at the 2 before them.
DeviceNumbers = $E23F3E

;; The resolutions of <NextResolution> as <OpenScreenStation> looks for them.
DeviceResolutions = $E23F50

;; Prepares a place for <WaitForEvents>: that of an object.
;; In: a7 = the stack, with the return address, the tree, the address for the word and the rectangle, the object, and 1
;;   to wait until the mouse leaves it or 0 until it enters it, two words
;; Uses: d0-d2, a0-a2
SetMousePlace = $E23F62

;; Sets or takes back bits of an object's state.
;; In: a7 = the stack, with the return address, the tree, the object, the bits, `ObjectState`, 1 to set them or 0 to
;;   take them back, 1 to draw the object or 0 not to, and 1 to leave a disabled object alone, five words
;; Out: d0 = 1, or 0 when the object is disabled and was left alone
;; Uses: d1-d2, a0-a2
ChangeObjectState = $E23F88

;; Selects a title or a line of a menu, or takes its selection back, unless the mouse is still on it.
;; In: a7 = the stack, with the return address, the tree, the object or -1 for none, the one that the mouse was on or is
;;   on now, and 1 to select it or 0 to take it back, three words
;; Out: d0 = 1 when the object was changed, and otherwise 0
;; Uses: d1-d2, a0-a2
ChangeSelected = $E23FFE

;; Keeps what is under a menu's box, or puts it back on the screen.
;; In: a7 = the stack, with the return address, 1 to keep it or 0 to put it back, a word, the tree, and the box, a word
;; Uses: d0-d2, a0-a2
CopyUnderMenu = $E24042

;; Shows a menu's title as selected and draws its box, when the title isn't disabled.
;; In: a7 = the stack, with the return address, the tree, and the title, a word
;; Out: d0 = the object that is the menu's box
;; Uses: d1-d2, a0-a2
OpenMenu = $E24094

;; Follows the mouse through the menus, from when it has come to the titles until the button chooses a line or ends it,
;; or until the mouse goes away while no menu is open.
;; In: a7 = the stack, with the return address and the addresses for the title and the line, two words
;; Out: d0 = 1 when a line that isn't disabled was chosen, and otherwise 0
;; Uses: d1-d2, a0-a2
TrackMenu = $E2411C

;; Shows a menu's bar, or takes it away: the AES's `menu_bar`.
;;
;; In the first menu it puts the lines for the accessories, behind the first line and the line across. Up to TOS 1.62 it
;; also makes up an event of the button for the screen manager, so that it looks at the new menu. From TOS 2.05 on
;; `ReplaceAwaitedArea` changes the area that the manager waits for, and the call for the button, without one pressed,
;; ends no wait of its.
;; In: a7 = the stack, with the return address, the tree, and not 0 to show it, a word
;; Uses: d0-d2, a0-a2
ShowMenuBar = $E243E6

;; Tells the accessories to close, as the program ends.
;; Uses: d0-d2, a0-a2
CloseAccessories = $E245A0

;; Gives an accessory a line in the first menu, or a process its name: the AES's `menu_register`.
;; In: a7 = the stack, with the return address, the accessory's process, or -1 to name the process that runs, a word,
;;   and the address of the text
;; Out: d0 = the accessory's number, or -1 when six have one already, a word. For a name it is 1.
;; Uses: d1-d2, a0-a2
RegisterAccessory = $E245E8

;; Puts a dialog into the middle of the screen under the menu bar, and tells which part of the screen it needs: the
;; AES's `form_center`.
;; In: a7 = the stack, with the return address, the tree, and the address for a `Rectangle`, which gets the dialog's
;;   rectangle with its second frame and its shadow
;; Uses: d0-d2, a0-a2
CenterDialog = $E2466E

;; Finds a character in a template, and counts the places in front of it.
;; In: a7 = the stack, with the return address, the address in the template, the number of the place there, and the
;;   character, two words
;; Out: d0 = the number of the first place behind the character, or without the character the number of all places
;; Uses: d1-d2, a0-a2
FindInTemplate = $E2476E

;; Puts a character into a text, and cuts what then is too long.
;; In: a7 = the stack, with the return address, the text, the place for the character, the character, and the bytes that
;;   the text can have with its 0, three words
;; Uses: d0-d2, a0-a2
InsertCharacter = $E247A2

;; Finds the place in a template where a character of the text goes. Behind the template's last place it is the one
;; right behind that.
;; In: a7 = the stack, with the return address, the template, and the number of the text's characters in front, a word
;; Out: d0 = the distance from the template's start
;; Uses: d1-d2, a0-a2
FindPlace = $E2480A

;; Tells where a character of a text field is on the screen. It takes <FieldDetails>. All fonts count as the normal one.
;; In: a7 = the stack, with the return address, the tree, the object, and the character's distance from the template's
;;   start, two words, and the address for a `Rectangle`
;; Uses: d0-d2, a0-a2
GetCharacterArea = $E2487A

;; Draws some characters of a text field, or the cursor. It inverts the cursor's line, so drawing that again takes it
;; away.
;; In: a7 = the stack, with the return address, the tree, the object, the first character's distance from the template's
;;   start, and the number of characters, or 0 for the cursor in front of that character, three words
;; Uses: d0-d2, a0-a2
DrawFieldPart = $E248F8

;; Whether a character is in a list, such as `0..9a..z_`, of characters and of ranges. Bytes from $80 on are below 0 for
;; the comparisons.
;; In: a7 = the stack, with the return address, the character, a word, and the list's address
;; Out: d0 = 1 when it is in the list, and otherwise 0
;; Uses: d1-d2, a0-a2
IsInRanges = $E2499E

;; Whether a place of a text field takes a character. For some places a small letter becomes a capital.
;;
;; The place's letter tells what it takes. `9`: digits. `A`: capitals and the space. `a`: letters and the space. `N`:
;; digits, capitals and the space. `n`: digits, letters and the space. `f`: digits, letters and `_`. `F`: also `:`, `?`
;; and `*`. `p`: digits, letters, `_`, `:` and `\`. `P`: also `.`, `?` and `*`. `X` and `x`: everything. Small letters
;; become capitals for `F`, `f`, `P`, `p` and `x`.
;; In: a7 = the stack, with the return address, the character's address, and the place's letter, a word
;; Out: d0 = 1 when it is taken, and otherwise 0
;; Uses: d1-d2, a0-a2
IsAllowed = $E249E6

;; Tells which part of a text field has the text from a character to its end.
;; In: a7 = the stack, with the return address, the number of the character in <GemMemory::FIELD_TEXT>, a word, and the
;;   addresses for the two distances from the template's start: that of the character and that of the text's end
;; Uses: d0-d2, a0-a2
GetTypedPart = $E24A98

;; Takes a character out of <GemMemory::FIELD_TEXT>.
;; In: a7 = the stack, with the return address, and the character's number, a word
;; Out: d0 = 0, or 1 when the text ends there
;; Uses: d1-d2, a0-a2
DeleteCharacter = $E24AE8

;; Shows the cursor in a text field, or takes a key for it: the AES's `objc_edit`.
;; In: a7 = the stack, with the return address; the tree; the object and the key, two words; the address of a word with
;;   the number of the character that the cursor is in front of, which it changes; and a word that is 1 to start, 2 for
;;   a key, 3 to end, or 0 to do nothing
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
EditField = $E24B40

;; Puts a text into the places of a template, from the left, or for a text that lies at the right from its end. A text
;; that starts with `@` is made empty.
;; In: a7 = the stack, with the return address; how the text lies, <EditedText::ALIGN>, a word; and the addresses of the
;;   text, the template and the room for the line
;; Uses: d0-d2, a0-a2
FillTemplate = $E24EAC

;; Has a program's routine draw an object of the kind <ObjectKind::OWN_DRAWING>.
;; In: a7 = the stack, with the return address, the tree, the object, a word, the address of its `Rectangle` on the
;;   screen, that of its `OwnDrawing`, and the state before and now, two words
;; Out: d0 = what the routine answers: the bits of the state that still have to be shown
;; Uses: d1-d2, a0-a2
CallOwnDrawing = $E24F5E

;; Draws one object, without what it contains. <DrawObjects> has it called for each.
;; In: a7 = the stack, with the return address, the tree, the object, and its place on the screen, the column and the
;;   line, three words
;; Uses: d0-d2, a0-a2
DrawObject = $E24FAE

;; Draws an object and what it contains: the AES's `objc_draw`.
;; In: a7 = the stack, with the return address, the tree, the object, and how many levels below it are drawn as well,
;;   two words
;; Uses: d0-d2, a0-a2
DrawObjects = $E25600

;; Finds the object that is at a place of the screen: the AES's `objc_find`. Of objects that lie over each other it is
;; the last one, which is drawn on top.
;; In: a7 = the stack, with the return address, the tree, the object to start from, how many levels below it are looked
;;   at, and the column and the line, four words
;; Out: d0 = the object, or -1 for none
;; Uses: d1-d2, a0-a2
FindObject = $E2569A

;; Puts an object into another one, behind those that are in it: the AES's `objc_add`. With a -1 for one of the two it
;; does nothing.
;; In: a7 = the stack, with the return address, the tree, the object that is to contain it, and the object, two words
;; Uses: d0-d2, a0-a2
AddObject = $E257C6

;; Takes an object out of the one that contains it: the AES's `objc_delete`. The root can't be taken out.
;; In: a7 = the stack, with the return address, the tree, and the object, a word
;; Uses: d0-d2, a0-a2
RemoveObject = $E25832

;; Moves an object to another place among those in the same object: the AES's `objc_order`. An object that is alone
;; there gets lost: the one that contains it no longer has a last one.
;; In: a7 = the stack, with the return address, the tree, the object, and its new place, 0 for the first and -1 for the
;;   last, two words
;; Uses: d0-d2, a0-a2
ReorderObject = $E258E0

;; Gives an object a new state, and draws it when asked to: the AES's `objc_change`. Nothing happens when it has that
;; state already or its details are -1.
;;
;; When it becomes selected or no longer is, its inside is only inverted, and what else has changed isn't shown. Icons
;; are drawn as a whole, and so are objects with a routine of their own, which draws them.
;; In: a7 = the stack, with the return address, the tree, the object, the new state, `ObjectState`, and 1 to draw it or
;;   0 not to, three words
;; Uses: d0-d2, a0-a2
ChangeObject = $E259BE

;; Tells an object's state and its flags.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address for the flags,
;;   `ObjectFlag`, a word
;; Out: d0 = the state, `ObjectState`
;; Uses: d1-d2, a0-a2
GetObjectState = $E25B04

;; Tells where an object is on the screen.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address for a `Rectangle`
;; Uses: d0-d2, a0-a2
GetObjectArea = $E25B38

;; Tells an object's rectangle within the object that contains it.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address for a `Rectangle`
;; Uses: d0-d2, a0-a2
GetObjectPlace = $E25B92

;; Sets an object's rectangle within the object that contains it.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the address of a `Rectangle`
;; Uses: d0-d2, a0-a2
SetObjectPlace = $E25BBE

;; Tells an object's place on the screen: the AES's `objc_offset`. It adds up the places of all objects that contain it.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the addresses for the column and the
;;   line
;; Uses: d0-d2, a0-a2
FindObjectPlace = $E25BEA

;; Finds the object that is in front of another one in the same object. When the other one isn't in it, this doesn't
;; end.
;; In: a7 = the stack, with the return address, the tree, the object that contains them, and the other one, two words
;; Out: d0 = the object, or -1 when the other one is the first
;; Uses: d1-d2, a0-a2
FindObjectBefore = $E25C4E

;; Makes pixels of a coordinate or a size in an AES resource. It has a number of characters in the low byte and pixels
;; to add in the high byte, which counts as below 0 from $81 on. 80 characters across, for a column or a width, are the
;; width of the screen.
;; In: a7 = the stack, with the return address, the address of the word, and not 0 for a column or a width or 0 for a
;;   line or a height, a word
;; Uses: d0-d2, a0-a2
ScaleCoordinate = $E25C9C

;; Makes pixels of an object's place and size, which a resource has in characters: the AES's `rsrc_obfix`.
;; In: a7 = the stack, with the return address, the tree, and the object, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
FixObject = $E25D06

;; Copies one of the AES's own texts to <GemMemory::SEARCH>.
;; In: a7 = the stack, with the return address, and the text's number, a word
;; Out: d0 = the copy's address
;; Uses: d1-d2, a0-a2
FindSystemText = $E25D5A

;; Tells the address of a record or a table's entry in <ResourceNow>.
;; In: a7 = the stack, with the return address, the entry's number, the number of the header's word with the table's
;;   distance, and the bytes of an entry, three words
;; Out: d0 = the address
;; Uses: d1-d2, a0-a2
GetTableEntry = $E25D94

;; Tells the address of something in <ResourceNow>.
;; In: a7 = the stack, with the return address, the kind, from <TREE_RESOURCE> to <PICTURES_RESOURCE>, and the number
;;   among its kind, two words
;; Out: d0 = the address, or -1 for another kind. The number isn't checked.
;; Uses: d1-d2, a0-a2
GetResourceAddress = $E25DC2

;; Makes addresses of the trees' distances, and tells the program where the table is.
;; Uses: d0-d2, a0-a2
FixTrees = $E25EF8

;; Gives all objects of <ResourceNow> their places in pixels, and makes addresses of the distances in their details.
;; Uses: d0-d2, a0-a2
FixObjects = $E25F56

;; Makes addresses of the distances in all `EditedText` records, and measures their texts and templates.
;; Uses: d0-d2, a0-a2
FixTexts = $E25FC0

;; Makes addresses of all distances of a kind.
;; In: a7 = the stack, with the return address, the last number, and the kind of the places, two words
;; Uses: d0-d2, a0-a2
FixKind = $E2608E

;; Makes an address of a distance in the resource.
;; In: a7 = the stack, with the return address, the kind of the place, and its number, two words
;; Out: d0 = 1, or 0 when the place has -1, for nothing
;; Uses: d1-d2, a0-a2
FixOne = $E260BC

;; Makes an address of a distance from the start of <ResourceNow>.
;; In: a7 = the stack, with the return address, and the address of the long with the distance
;; Out: d0 = 1, or 0 when it is -1, for nothing
;; Uses: d1-d2, a0-a2
FixPlace = $E260D2

;; Has the routines here work on a program's resource.
;; In: a7 = the stack, with the return address, and the address of the program's `GlobalArray`
;; Uses: d0-d2, a0-a2
ChooseOwner = $E26108

;; Gives back the memory of a program's resource: the AES's `rsrc_free`.
;; In: a7 = the stack, with the return address, and the address of the program's `GlobalArray`
;; Out: d0 = 1, or 0 when GEMDOS refuses
;; Uses: d1-d2, a0-a2
FreeResource = $E2612A

;; Tells the address of something in a program's resource: the AES's `rsrc_gaddr`.
;; In: a7 = the stack, with the return address, the address of the program's `GlobalArray`, the kind, from
;;   <TREE_RESOURCE> on, and the number, two words, and the address for the answer
;; Out: d0 = 1, or 0 for an unknown kind
;; Uses: d1-d2, a0-a2
FindResource = $E2615E

;; Writes a long to a place in a program's resource: the AES's `rsrc_saddr`.
;; In: a7 = the stack, with the return address, the address of the program's `GlobalArray`, the kind of the place, from
;;   <TREE_RESOURCE> on, and its number, two words, and the long
;; Out: d0 = 1, or 0 for an unknown kind
;; Uses: d1-d2, a0-a2
SetResource = $E26194

;; Finds a resource file, takes memory for it, and reads it. Of a file that can't be read the memory isn't given back.
;; In: a7 = the stack, with the return address, the address of the program's `GlobalArray`, and that of the file's name
;; Out: d0 = 1, or 0 when it failed
;; Uses: d1-d2, a0-a2
ReadResource = $E261D0

;; Gives a resource in memory to <ResourceOwner>, and makes addresses of its distances except for those in the objects.
;; In: a7 = the stack, with the return address, the resource's address, which <ResourceNow> has too, and its size, a
;;   word
;; Uses: d0-d2, a0-a2
AttachResource = $E262B4

;; Does the rest for a program's resource: <FixObjects>.
;; In: a7 = the stack, with the return address, and the address of the program's `GlobalArray`
;; Uses: d0-d2, a0-a2
FitResource = $E26376

;; Loads a resource file for a program: the AES's `rsrc_load`.
;; In: a7 = the stack, with the return address, the address of the program's `GlobalArray`, and that of the file's name
;; Out: d0 = 1, or 0 when it failed
;; Uses: d1-d2, a0-a2
LoadResource = $E2638A

;; Tells the folder of the clipboard: the AES's `scrp_read`.
;; In: a7 = the stack, with the return address, and the address for the path
;; Uses: d0-d2, a0-a2
GetScrapPath = $E263B8

;; Sets the folder of the clipboard: the AES's `scrp_write`. The path isn't cut to the room of <GemMemory::SCRAP_PATH>.
;; In: a7 = the stack, with the return address, and the path's address
;; Uses: d0-d2, a0-a2
SetScrapPath = $E263D2

;; Tells the path and the command line of the program: the AES's `shel_read`. It copies 128 bytes for each.
;; In: a7 = the stack, with the return address, and the addresses for the path and the command line
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
ReadProgramToRun = $E263EC

;; Sets the program that runs when this one ends: the AES's `shel_write`.
;; In: a7 = the stack, with the return address, not 0 to run it or 0 to return to the Desktop, not 0 when it uses GEM,
;;   and a word that isn't used, all three words, and the addresses of its path and its command line, 128 bytes each
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
SetProgramToRun = $E26422

;; Copies from <GemMemory::DESKTOP_TEXT>: the AES's `shel_get`.
;; In: a7 = the stack, with the return address, the address for the text, and the number of bytes, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
GetDesktopText = $E26472

;; Copies to <GemMemory::DESKTOP_TEXT>: the AES's `shel_put`. The number of bytes isn't checked.
;; In: a7 = the stack, with the return address, the text's address, and the number of bytes, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
PutDesktopText = $E26492

;; Prepares the screen for GEM: takes the critical errors and the memory for menus, and shows the bee for a mouse
;; pointer.
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
SwitchToGraphics = $E264B2

;; Prepares the screen for a program that doesn't use GEM, and gives back what <SwitchToGraphics> has taken.
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
SwitchToText = $E264FC

;; Puts a text into the line at the top of the screen and draws objects of <TitleTree>. The text itself is changed to
;; capitals. Without graphics it does nothing.
;; In: a7 = the stack, with the return address, the text's address, the object to draw, and how many levels below it,
;;   two words
;; Uses: d0-d2, a0-a2
DrawTitleObject = $E26538

;; Draws the line at the top with a text, its box included, but not what is behind the windows. The AES doesn't use
;; this.
;; In: a7 = the stack, with the return address and the text's address
;; Uses: d0-d2, a0-a2
DrawTitleText = $E26596

;; Finds the name at the end of a path.
;;
;; Up to TOS 1.04, the search starts at the character behind the final 0. When that is a `\` or `:`, the answer is
;; wrong.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = the address behind the last `\` or `:`, or the path's own
;; Uses: d1-d2, a0-a2
FindFileName = $E265C0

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
FindVariable = $E265F2

;; Joins one of the folders of the environment's `PATH=` with a file's name. The folders are separated by `;` or `,`.
;; In: a7 = the stack, with the return address, the folder's number, a word, the address for the path, and that of the
;;   name
;; Out: d0 = the next folder's number, or 0 when there is none with this number
;; Uses: d1-d2, a0-a2
FindPathEntry = $E26636

;; Looks for the file <SearchedPath>.
;; In: a7 = the stack, with the return address, and the address of a routine that is first called with the path's
;;   address on the stack, or 0
;; Out: d0 = 1 when the file is there, and otherwise 0
;; Uses: d1-d2, a0-a2
TryFile = $E26710

;; Looks for a file in the program's folder, then at the given path, and then in the folders of the environment's
;; `PATH=`: the AES's `shel_find`.
;; In: a7 = the stack, with the return address, the address of the path, in whose place the one of the file is put, and
;;   the address of a routine for each path, or 0
;; Out: d0 = 1 when it is found, and otherwise 0
;; Uses: d1-d2, a0-a2
FindProgramFile = $E26744

;; Runs the Desktop and the programs by turns, until GEM ends or the resolution changes.
;; Uses: d0-d2, a0-a2
RunShell = $E2683E

;; Takes the links out of the objects of a tree.
;; In: a7 = the stack, with the return address, the number of the objects, a word, and the tree
;; Uses: d0-d2, a0-a2
ClearTree = $E26A2A

;; Puts an object into another one, behind those that are in it. With a -1 for one of the two it does nothing.
;; In: a7 = the stack, with the return address, the tree, the object that is to contain it, and the object, two words
;; Uses: d0-d2, a0-a2
AppendObject = $E26A7A

;; Makes the record of a new window. Its name, its information line and its rectangles aren't set. From TOS 2.05 on, it
;; also gets the colors that `TopWindowColors` and `LowWindowColors` have now.
;; In: a7 = the stack, with the return address, the `ProcessRecord` of its program, and the window and its parts,
;;   `WindowPart`, two words
;; Uses: d0-d2, a0-a2
StartWindowRecord = $E26AF4

;; Tells the address of one of a window's rectangles.
;; In: a7 = the stack, with the return address, which one, `WindowPlace`, and the window, two words
;; Out: d0 = the address
;; Uses: d1-d2, a0-a2
FindWindowPlace = $E26B40

;; Copies one of a window's rectangles.
;; In: a7 = the stack, with the return address, which one, `WindowPlace`, and the window, two words, and the address for
;;   the `Rectangle`
;; Uses: d0-d2, a0-a2
GetWindowPlace = $E26BBE

;; Sets one of a window's rectangles.
;; In: a7 = the stack, with the return address, which one, `WindowPlace`, and the window, two words, and the address of
;;   the `Rectangle`
;; Uses: d0-d2, a0-a2
SetWindowPlace = $E26C0A

;; Puts an object with nothing in it into <BorderObjects>.
;; In: a7 = the stack, with the return address, the object that is to contain it and the object, two words,
;;   <WindowObject>, and its rectangle
;; Uses: d0-d2, a0-a2
PlaceBorder = $E26C2A

;; Puts an object into <BorderObjects> that is as wide or as high as a bar.
;; In: a7 = the stack, with the return address, and nine words: 1 for the bar at the right or 0 for the one at the
;;   bottom, the object that is to contain it, the object, its place in the bar at the right, its place in the one at
;;   the bottom, its width at the bottom, and its height at the right
;; Uses: d0-d2, a0-a2
PlaceInBar = $E26C98

;; Draws a tree wherever a window can be seen. The window on top is drawn as a whole, even where it is outside of the
;; given rectangle, when the two have anything in common.
;; In: a7 = the stack, with the return address, the window, a word, the tree, the object to draw and how many levels
;;   below it, two words, and the address of a `Rectangle` to keep to, or 0
;; Uses: d0-d2, a0-a2
DrawInWindow = $E26CEE

;; Draws what is behind the windows, the program's tree or a plain area. It makes the rectangle that it is given 2
;; pixels wider and higher, for a window's shadow.
;; In: a7 = the stack, with the return address and the address of a `Rectangle`
;; Uses: d0-d2, a0-a2
DrawDesktop = $E26DA6

;; Draws the borders of a window where it can be seen.
;; In: a7 = the stack, with the return address, and four words: the window, the object to draw, <WindowObject>, how many
;;   levels below it, and 1 to draw all of the window or 0 to keep to the rectangle of <SetDrawingArea>, 2 pixels wider
;;   and higher
;; Uses: d0-d2, a0-a2
DrawWindow = $E26DF8

;; Sets a window's title or its information line, and draws it.
;; In: a7 = the stack, with the return address, the window, the object, <WindowObject::TITLE> or <WindowObject::INFO>,
;;   two words, and the text's address
;; Uses: d0-d2, a0-a2
SetWindowText = $E26E56

;; Tells where a slider is in its track.
;; In: a7 = the stack, with the return address; five words: 1 for the bar at the right or 0 for the one at the bottom,
;;   the track's length, the slider's place and its size, both 0 to 1000, with -1 for the smallest size, and the
;;   smallest size in pixels; and two addresses for the `Rectangle`, the first for the bar at the right and the second
;;   for the one at the bottom
;; Uses: d0-d2, a0-a2
PlaceSlider = $E26EBA

;; Puts a bar with two arrows and a slider into <BorderObjects>. For another window than the one on top it stays empty.
;; In: a7 = the stack, with the return address, and nine words: the window's parts, `WindowPart`, whether it is on top,
;;   the bar, <WindowObject::BAR_Y> or <WindowObject::BAR_X>, the slider's place and its size, or from TOS 2.05 on in
;;   the room of these two the address of the `WindowRecord`, and the bar's rectangle
;; Uses: d0-d2, a0-a2
BuildBar = $E26F56

;; Gives the keyboard and the mouse to the program of the window on top, or without a window to that of the desktop.
;; Uses: d0-d2, a0-a2
GiveTopWindowMouse = $E27166

;; Makes <BorderObjects> the borders of a window. The boxes to close it and for the full size, the sign in the size box
;; and the bars' contents are only there for the window on top. For window -1 it does nothing.
;; In: a7 = the stack, with the return address, and the window, a word
;; Uses: d0-d2, a0-a2
BuildBorders = $E271BC

;; Makes a `GemMessage` and sends it to a program.
;; In: a7 = the stack, with the return address, the address of the room for the message, and seven words: its kind,
;;   `GemMessageKind`, the program's number, the window, and four words
;; Uses: d0-d2, a0-a2
SendMessage = $E274A0

;; Sends a window's program the message <GemMessageKind::REDRAW> for the part of a rectangle that is within the smallest
;; rectangle around all pieces of the window that can be seen. When they have nothing in common, or the rectangle has
;; nothing in common with the window's work area, it sends nothing.
;; In: a7 = the stack, with the return address, the window, a word, and the address of the `Rectangle`
;; Uses: d0-d2, a0-a2
SendRedraw = $E27512

;; Cuts a rectangle to the desktop, for <MoveOnScreen>. When its left border was one pixel outside, the first column of
;; the other one is left out as well.
;; In: a7 = the stack, with the return address, the address of the `Rectangle`, and that of the other one
;; Out: d0 = 1 when it was outside at the left by one pixel, and otherwise 0
;; Uses: d1-d2, a0-a2
CutAtLeft = $E275B6

;; Moves the picture of the window on top to its new place, when all of it that is needed is on the screen.
;; In: a7 = the stack, with the return address, the window, a word, the address for the highest window that has to be
;;   drawn, 0 for all, and the address for the `Rectangle` that has to be drawn
;; Out: d0 = 1 when it was moved, or 0 when it has to be drawn at its new place. While <StopsWindows> is set, D0 and the
;;   two answers aren't set.
;; Uses: d1-d2, a0-a2
MoveOnScreen = $E275F4

;; Draws the borders of some windows in a rectangle, and tells their programs to draw the rest, from the highest one
;; down.
;; In: a7 = the stack, with the return address; the lowest window to draw, a word, or 0 for the lowest of all; the
;;   address of the `Rectangle`, which is cut to the desktop; and the highest window, or 0 for the highest of all, and 1
;;   to leave out the one on top, two words
;; Uses: d0-d2, a0-a2
RedrawWindows = $E2772E

;; Gives a window another place or size, or shows a change of the windows' order, and draws what that uncovers.
;; <WindowObjects> already has the new order.
;;
;; The caller's rectangle can be changed.
;; In: a7 = the stack, with the return address, the window, a word, and the address of its new `Rectangle`
;; Uses: d0-d2, a0-a2
ChangeWindow = $E277F0

;; Tells the next piece of a window that can be seen, for `wind_get`.
;; In: a7 = the stack, with the return address, the window, a word, the address of the `VisiblePiece` to start from,
;;   that of a `Rectangle` to keep to, and the address for the `Rectangle`, whose width and height are 0 when there is
;;   no more
;; Uses: d0-d2, a0-a2
GetNextPiece = $E27AFA

;; Tells the smallest rectangle that has all pieces of a window in it.
;; In: a7 = the stack, with the return address, the address of the first `VisiblePiece` or 0, and the address for the
;;   `Rectangle`
;; Out: d0 = 1, or 0 when there are none
;; Uses: d1-d2, a0-a2
UnitePieces = $E27B5A

;; Starts without windows: puts all pieces into <FreePieces>, and prepares <WindowObjects>, <BorderObjects> and window
;; 0, the desktop.
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
StartWindows = $E27BA4

;; Takes a window, but doesn't show it: the AES's `wind_create`.
;; In: a7 = the stack, with the return address, its parts, `WindowPart`, a word, and the address of its largest
;;   `Rectangle`
;; Out: d0 = the window's number, or -1 when there are eight already, with the desktop
;; Uses: d1-d2, a0-a2
CreateWindow = $E27DE2

;; Puts a window on top, or takes it from the screen.
;; In: a7 = the stack, with the return address, the window, a word, the address of its new `Rectangle`, and 1 to show it
;;   or 0 to take it away, a word
;; Uses: d0-d2, a0-a2
ShowWindow = $E27E66

;; Shows a window: the AES's `wind_open`.
;; In: a7 = the stack, with the return address, the window, a word, and the address of its `Rectangle`
;; Uses: d0-d2, a0-a2
OpenWindow = $E27EE4

;; Takes a window from the screen: the AES's `wind_close`.
;; In: a7 = the stack, with the return address, and the window, a word
;; Uses: d0-d2, a0-a2
CloseWindow = $E27EFE

;; Gives a window back: the AES's `wind_delete`. It only sets free its record, and doesn't close it.
;; In: a7 = the stack, with the return address, and the window, a word
;; Uses: d0-d2, a0-a2
DeleteWindow = $E27F18

;; Tells something about a window: the AES's `wind_get`.
;; In: a7 = the stack, with the return address, the window and the `WindowField`, two words, and the address for up to
;;   four words
;; Uses: d0-d2, a0-a2
GetWindowField = $E27F36

;; Changes something of a window: the AES's `wind_set`.
;; In: a7 = the stack, with the return address, the window and the `WindowField`, two words, and the address of up to
;;   four words. Some fields change these.
;; Uses: d0-d2, a0-a2
SetWindowField = $E28030

;; Finds the window that is at a place of the screen: the AES's `wind_find`.
;; In: a7 = the stack, with the return address, and the column and the line, two words
;; Out: d0 = the window, or 0 for the desktop
;; Uses: d1-d2, a0-a2
FindWindowAt = $E28210

;; Takes or gives back the right to draw on the screen, or the mouse: the AES's `wind_update`.
;; In: a7 = the stack, with the return address, and a word: 1 to take the screen, for which it waits, 0 to give it back,
;;   3 to take the mouse, or 2 to give that back
;; Uses: d0-d2, a0-a2
LockScreen = $E28232

;; Tells the rectangle of a window whose program needs a certain part, or that part of a certain window: the AES's
;; `wind_calc`.
;; In: a7 = the stack, with the return address; 0 for the whole window or 1 for its program's part, the window's parts,
;;   `WindowPart`, and the four words of the other rectangle; and the addresses for the four words of the answer
;; Uses: d0-d2, a0-a2
FindWindowSize = $E2828E

;; Brings everything back in order that a program may have left behind: closes the windows, takes away the menu, gives
;; the mouse to the screen manager, and gives back the right to draw.
;; Uses: d0-d2, a0-a2
ResetWindows = $E28344

;; Calls the VDI with what is in its arrays.
;; Uses: d0-d2, a0-a2
RunVdiCall = $E28388

;; Multiplies two numbers, and divides the product by a third one. The quotient is rounded. From -1 on down, it always
;; goes to the next number further from 0, even from a whole one: -1 comes out as -2.
;; In: a7 = the stack, with the return address, the two numbers and the divisor, three words
;; Out: d0 = the quotient, a word
ScaleRounded = $E2839C

;; Sets the address of the points that a VDI call takes. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
SetVdiPoints = $E283B8

;; Sets the address of the words that a VDI call takes. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
SetVdiWords = $E283C2

;; Sets the address for the points that a VDI call answers with. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
SetVdiAnsweredPoints = $E283CC

;; Sets the address for the words that a VDI call answers with. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
SetVdiAnswers = $E283D6

;; Sets the first of the two addresses that a VDI call can take in <VdiControl>.
;; In: a7 = the stack, with the return address and the address
SetFirstVdiAddress = $E283E0

;; Sets the second of the two addresses that a VDI call can take in <VdiControl>. Nothing calls it.
;; In: a7 = the stack, with the return address and the address
SetSecondVdiAddress = $E283EA

;; Tells the second of the two addresses in <VdiControl>, which some VDI calls answer with.
;; In: a7 = the stack, with the return address and the address for the long
;; Uses: a0
GetSecondVdiAddress = $E283F4

;; Copies a text and counts its characters.
;; In: a7 = the stack, with the return address, where to put it, and the text's address
;; Out: d0 = the number of characters without the 0 at the end, for up to 254; the count only has a byte
;; Uses: a0-a1
CopyText = $E28400

;; Makes a word of each character of a text, for the VDI. The 0 at the end isn't copied.
;; In: a7 = the stack, with the return address, where to put the words, and the text's address
;; Out: d0 = the number of characters, for up to 255
;; Uses: d1, a0-a1
TextToWords = $E28414

;; Copies words, from the first one on.
;; In: a7 = the stack, with the return address, where to put them, where they are, and how many they are, a word
;; Uses: d0, a0-a1
CopyWordsDown = $E2842C

;; Copies bytes, from the last one on when they go to a higher address, so that the two places can overlap.
;; In: a7 = the stack, with the return address, where to put them, where they are, and how many they are, a word
;; Uses: d0, a0-a1
CopyBytesDown = $E28442

;; Copies the four words of a rectangle to four places.
;; In: a7 = the stack, with the return address, the address of the `Rectangle`, and those for the column, the line, the
;;   width and the height
;; Uses: a0-a2
SplitRectangle = $E2846A

;; Makes a rectangle of four words.
;; In: a7 = the stack, with the return address, the address for the `Rectangle`, and the column, the line, the width and
;;   the height, four words
;; Uses: a0-a2
MakeRectangle = $E28482

;; Copies a rectangle.
;; In: a7 = the stack, with the return address, the address of the `Rectangle`, and the address for the copy
;; Uses: a0-a1
CopyRectangle = $E2848E

;; Tells whether a point is in a rectangle.
;; In: a7 = the stack, with the return address, the column and the line, two words, and the address of the `Rectangle`
;; Out: d0 = 1 when it is, or 0
;; Uses: d1-d2, a0
IsInRectangle = $E2849A

;; Tells whether two rectangles have the same place and size.
;; In: a7 = the stack, with the return address and the addresses of two `Rectangle` records
;; Out: d0 = 1 when they have, or 0
;; Uses: a0-a1
IsSameRectangle = $E284D0

;; Cuts a rectangle to what it has in common with another one.
;; In: a7 = the stack, with the return address, the address of the other `Rectangle`, and that of the one to change
;; Out: d0 = 1, or 0 when they have nothing in common and the width or the height is 0 or below
;; Uses: d1-d2, a0-a1
IntersectRectangles = $E284E6

;; Makes a rectangle as large as it takes to have another one in it as well.
;; In: a7 = the stack, with the return address, the address of the other `Rectangle`, and that of the one to change
;; Uses: d0-d2, a0-a1
UniteRectangles = $E28550

;; Moves a rectangle so that it is in another one, and keeps its size. The tests for the right and the bottom come last.
;; In: a7 = the stack, with the return address, the address of the `Rectangle` to be in, and that of the one to move
;; Uses: d0-d1, a0-a1
KeepInRectangle = $E285A8

;; Copies bytes, from the first one on.
;; In: a7 = the stack, with the return address, how many they are, a word, where they are, and where to put them
;; Uses: d0, a0-a1
CopyCountedBytes = $E285F2

;; Tells the smaller one of two numbers.
;; In: a7 = the stack, with the return address and the numbers, two words
;; Out: d0 = the smaller one, a word
GetSmaller = $E28606

;; Tells the larger one of two numbers.
;; In: a7 = the stack, with the return address and the numbers, two words
;; Out: d0 = the larger one, a word
GetLarger = $E28612

;; Fills memory with a byte.
;; In: a7 = the stack, with the return address, how many bytes to fill and the byte, two words, and the address
;; Uses: d0-d1, a0
FillMemory = $E28622

;; Makes a capital of a small letter from `a` to `z`.
;; In: a7 = the stack, with the return address and the character, a word
;; Out: d0 = the character, a word
ToCapital = $E28638

;; Counts the characters of a text.
;; In: a7 = the stack, with the return address and the text's address
;; Out: d0 = the number, a word
;; Uses: a0
MeasureText = $E28650

;; Tells whether two texts are the same.
;; In: a7 = the stack, with the return address and the texts' addresses
;; Out: d0 = 1 when they are, or 0
;; Uses: a0-a1
IsSameText = $E28660

;; Copies a text and tells where the copy ends.
;; In: a7 = the stack, with the return address, the text's address, and where to put it
;; Out: d0 = the address behind the copy's 0
;; Uses: a0-a1
CopyTextToEnd = $E2867C

;; Copies the characters of a text that come before a certain one, or all when it isn't in the text. No 0 is put behind
;; them.
;; In: a7 = the stack, with the return address, the text's address, where to put it, and the character, a word
;; Out: d0 = the address behind the copy
;; Uses: a0-a1
CopyTextUpTo = $E28688

;; Adds a text to the end of another one.
;; In: a7 = the stack, with the return address, the address of the text to add, and that of the other one
;; Out: d0 = the address behind the 0 at the end
;; Uses: a0-a1
AppendText = $E2869E

;; Finds a character in a text.
;; In: a7 = the stack, with the return address, the text's address, and the character, a word
;; Out: d0 = the address of the first one, or of the 0 at the end when there is none
;; Uses: a1
FindCharacter = $E286B2

;; Tells which one of two texts comes first by its characters' numbers, which are taken with a sign: those from $80 on
;; come before all others.
;; In: a7 = the stack, with the return address and the texts' addresses
;; Out: d0 = 0 when they are the same, below 0 when the first one comes first, or above 0, a word
;; Uses: d1, a0-a1
CompareTexts = $E286C6

;; Makes the form of a file's name in which eight characters come before the ending, without a point. Spaces fill up the
;; eight when there is an ending or a point.
;; In: a7 = the stack, with the return address, the name's address, and where to put the other form
;; Uses: d0, a0-a1
SplitFileName = $E286E8

;; Makes a file's name of the form that <SplitFileName> makes: leaves out the spaces, and puts a point before the
;; ending. In TOS 1.02 a name of eight characters without an ending gets the point too.
;; In: a7 = the stack, with the return address, the address of the form, and where to put the name
;; Uses: d0-d1, a0-a1
JoinFileName = $E2871C

;; Puts a text into an object whose details are an `EditedText`, and tells where it is.
;; In: a7 = the stack, with the return address, the tree, the object, a word, the text's address, the address for the
;;   text's place, a long, and the address for its room, <EditedText::TEXT_BYTES>, a word
;; Uses: d0-d2, a0-a1
SetFieldText = $E2874C

;; Puts a text into an object whose details are an `EditedText`.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the text's address
;; Uses: d0-d2, a0-a1
SetDialogText = $E2877E

;; Copies the text of an object whose details are an `EditedText`.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and where to put the text
;; Out: d0 = the number of its characters
;; Uses: d1-d2, a0-a1
GetDialogText = $E287A2

;; Gives an object one of two states, depending on some bits of a word.
;; In: a7 = the stack, with the return address, the tree, and five words: the object, the word, the bits to test, the
;;   `ObjectState` when one of them is set, and that when none is
;; Uses: d0, a0
SetDialogState = $E287BE

;; Tells which one of some objects behind each other in the tree is selected.
;; In: a7 = the stack, with the return address, the tree, the first object, and how many they are, two words
;; Out: d0 = the number of the first one that is, 0 for the first object, or -1 when none is
;; Uses: d1, a0
FindSelected = $E287E0

;; Tells which one of two buttons behind each other in the tree has ended a dialog, and makes it normal again.
;; In: a7 = the stack, with the return address, the tree, and the first button, a word
;; Out: d0 = 1 for the first one, 0 for the second one, or -1 when neither is selected
;; Uses: d1-d2, a0
TakeSelection = $E2880A

;; Copies a text and puts numbers and other texts into it: `%L` stands for a long, `%W` for a word without a sign, and
;; `%S` for a text. A long from $80000000 on is taken as below 0, and its digits come out wrong. `%%` stands for the
;; character itself. After a `%`, any other character is left out with it.
;; In: a7 = the stack, with the return address, where to put the text, the text's address, and the address of the
;;   values, each a long, of which a word is the first half
;; Uses: d0-d2, a0-a2
FormatText = $E28840

;; Tells whether a file's name fits a pattern. In the pattern `?` stands for any character but the point, or for none
;; before a point or at the end, and `*` for all up to the point or the end.
;; In: a7 = the stack, with the return address, the pattern's address, and the name's
;; Out: d0 = 1 when it does, or 0
;; Uses: a0-a1
FitsPattern = $E288FE

;; Tells the address of a field of an object, for the routines above. It takes the tree and the object from the stack of
;; its caller.
;; In: a0 = the field's place in `ScreenObject`; a7 = the stack, with the return address, the caller's one, the tree,
;;   and the object, a word
;; Out: a0 = the address
;; Uses: d0
FindDialogObject = $E2895E

;; Takes what is needed to draw an object out of its record: its size, its look, and its border, whose place depends on
;; the kind.
;;
;; When <ObjectFlag::INDIRECT_DETAILS> is set, the details lead to the real ones.
;; In: a7 = the stack, with the return address, the tree, the object, a word, and the addresses for the details, a long,
;;   the `ObjectState`, the `ObjectKind`, the `ObjectFlag` word, the `Rectangle`, of which only the size is set, and the
;;   thickness of the border, a word
;; Out: d0 = the first byte of the details with its sign, the character of an object that has one
;; Uses: d1-d2, a0-a2
TakeObjectDetails = $E2896E

;; Calls a routine for an object and those in it, down to a certain depth. Those in an object that is hidden,
;; <ObjectFlag::HIDDEN>, are left out, but it is itself visited.
;;
;; The routine gets the tree, the object, a word, and the object's place on the screen, two words, on the stack.
;; In: a7 = the stack, with the return address, the tree, the first object, and the object to stop at or -1, two words,
;;   the routine's address, the place of what contains the first object, two words, and how many levels to go below the
;;   first object, a word. There is room for the places of 6 levels, though the callers give up to 8.
;; Uses: d0-d2, a0-a2
VisitObjects = $E28A3A

;; Finds the object that contains another one: goes along those next to it, until the last one leads back.
;; In: a7 = the stack, with the return address, the tree, and the object, a word
;; Out: d0 = the object, or -1 for the root
;; Uses: d1-d2, a0-a2
FindParent = $E28B46

;; The VDI's routine for the mouse's buttons.
;;
;; When a process waits for more than one click, the first press starts a time, <ClickTicks>. Until it is over, each
;; time that the same buttons go down counts as another click and gives some time more, and nothing is told. Without
;; such a process each change is told at once.
;; In: d0 = the buttons, a word
;; Keeps: d0-d2, a0-a2
ButtonInterrupt = $E28B8A

;; The VDI's routine for the mouse's movements.
;; In: d0 = the mouse's column; d1 = its line
;; Keeps: d0-d2, a0-a2
MoveInterrupt = $E28C10

;; Calls <PointerRoutine>, which draws the mouse pointer.
;; In: a7 = the stack, with the return address, and the column and the line, two words
;; Uses: d0-d2, a0-a2
DrawPointerAt = $E28C3E

;; A routine that does nothing: <PointerRoutine> at first, and from TOS 1.02 on also what the VDI calls for the mouse
;; during <PlayEvents>.
IgnorePointer = $E28C4E

;; The AES's routine for the timer's interrupt. When the first of <TimerEvents> has happened, it has <HandleTicks>
;; called. If there is no room for the call, from TOS 1.04 on it tries again with the next interrupt; before that the
;; call is lost.
;;
;; It ends with the routine that was there before, <OldTickRoutine>.
;; Uses: d0-d2, a0-a2
CountTick = $E28C50

;; Takes interrupts off the time in which clicks are counted, <ClickTicks>. When it is over, the clicks are told, and if
;; the buttons have changed since, their state as well.
;; In: a7 = the stack, with the return address and the number of the interrupts, a word
;; Uses: d0-d2, a0-a2
CountClickTime = $E28CAC

;; Waits for one more interrupt of the timer than the number says, without giving the other processes a turn. With 0 it
;; returns at once.
;; In: a7 = the stack, with the return address and the number, a long
;; Uses: d0
WaitTicks = $E28D02

;; Tells whether the cartridge has programs, and starts with the first one: sets <CartridgeProgram>.
;; Out: d0 = 1, or 0 when there are none
;; Uses: d1-d2, a0-a2
FindCartridgePrograms = $E28D18

;; Goes to the next program of the cartridge.
;; In: a7 = the stack, with the return address, and a word: 1 to fill in <CartridgeMatch>, or 0
;; Out: d0 = the address of the program's `Application`, or 0 after the last one
;; Uses: d1-d2, a0-a2
NextCartridgeProgram = $E28D52

;; Finds the first program of the cartridge, as `Fsfirst` does with a file.
;; In: a7 = the stack, with the return address and the address for the `FileMatch`
;; Out: d0 = 1, or 0 when there is none, with an error in <GemdosAnswer>
;; Uses: d1-d2, a0-a2
FindFirstCartridge = $E28DC2

;; Finds the next program of the cartridge, as `Fsnext` does with a file.
;; Out: d0 = 1, or 0 when there is none, with an error in <GemdosAnswer>
;; Uses: d1-d2, a0-a2
FindNextCartridge = $E28DD8

;; Starts the cartridge's accessories, `*.ACC`, as long as there is room for processes.
;; Out: d0 = how many it has started
;; Uses: d1-d2, a0-a2
LoadCartridgeAccessories = $E28DFC

;; Runs a program of the cartridge until it ends. The name must be one that it has.
;; In: a7 = the stack, with the return address, the program's name, and the command line's address
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
RunCartridgeProgram = $E28E7E

;; Shows a file as text on the screen, or prints it. To show it, the screen has been prepared for a program that doesn't
;; use GEM. While it is printed, the Desktop's stays.
;; In: a7 = the stack, with the return address, the file's path, and a word: 1 to print it, or 0
;; Uses: d0-d2, a0-a2
TypeFile = $E28EF2

;; Asks for a key while a file is shown. The mouse's left button counts as the space key, and its right one as
;; Control-C.
;; Out: d0 = the key, as the BIOS gives it, or 0 without one; zero = set without one
;; Uses: d1-d2, a0-a2
AskForKey = $E291D6

;; Looks for a key while a file is shown, or waits for one.
;;
;; The space key goes on for a page, Return for a line, and D or Control-D for half a page. Q, Control-C and Undo end
;; it. Control-S stops until one of these keys or Control-Q comes.
;; In: a7 = the stack, with the return address, a word, 1 to wait for a key or 0 to go on without one, and the address
;;   of the count of the lines on the page
;; Out: d0 = 1 to end, or 0 to go on
;; Uses: d1-d2, a0-a2
AskForMore = $E29222

;; Shows a text on the screen with the BIOS.
;; In: a7 = the stack, with the return address and the text's address
;; Uses: d0-d2, a0-a2
ShowPlainText = $E292BC

;; Runs the dialog to format or to copy a disk, until its button to leave it is chosen.
;; In: a7 = the stack, with the return address, the address of the drive's letter, and what it starts with, a word:
;;   <COPY_A_DISK> to copy from that drive, or anything else, as <FORMAT_A_DISK>, to format the disk in it
;; Uses: d0-d2, a0-a2
RunDiskDialog = $E292EC

;; Formats a disk with 80 tracks of nine sectors, writes its boot sector, its name and its empty tables, and tells how
;; much room it has.
;; In: a7 = the stack, with the return address and the dialog's tree
;; Uses: d0-d2, a0-a2
FormatWholeDisk = $E295FE

;; Copies all sectors of a disk to another one, as many at a time as there is memory for, and gives the copy a serial
;; number of its own. With one drive the BIOS asks for the disks.
;; In: a7 = the stack, with the return address and the dialog's tree
;; Uses: d0-d2, a0-a2
CopyWholeDisk = $E29A5C

;; Reads or writes sectors with the BIOS. After an error an alert asks whether to try again.
;; In: a7 = the stack, with the return address, `Rwabs`'s direction, a word, the buffer's address, and the number of the
;;   sectors, the first one, and the drive, three words
;; Out: d0 = 0, or the alert's button, 2, when it was given up
;; Uses: d1-d2, a0-a2
TransferOrAsk = $E29D4C

;; Marks a cluster as bad in a file allocation table with 12 bits for each.
;;
;; It takes the table for an array of words with a byte in each, but <FormatWholeDisk> writes bytes to the disk. So the
;; mark comes to twice its place, and there the high bytes of the two words are changed as well.
;; In: a7 = the stack, with the return address, the cluster, a word, and the table's address
;; Uses: d0-d2, a0-a2
MarkBadCluster = $E29D92

;; Shows an alert of the Desktop's that needs no values.
;; In: a7 = the stack, with the return address and the alert, `DesktopText`, a word
;; Out: d0 = the button, 1 for the first one
;; Uses: d1-d2, a0-a2
ShowPlainAlert = $E29E38

;; Makes the bar that shows a drive's progress longer by a track.
;; In: a7 = the stack, with the return address, the dialog's tree, and the drive, 0 for A, a word
;; Uses: d0-d2, a0-a2
MoveBar = $E29E52

;; Draws an object of the dialog and all in it, without what is behind.
;; In: a7 = the stack, with the return address, the tree, and the object, a word
;; Uses: d0-d2, a0-a2
RedrawObject = $E29ECA

;; Calls the BIOS. The return address is kept in memory for that time, so the BIOS sees its own arguments on the stack.
;; In: a7 = the stack, with the return address, the call's number, a word, and its arguments
;; Out: d0 = what the call answers
;; Uses: d1-d2, a0-a2
AskBios = $E29F30

;; Calls the XBIOS, in the same way.
;; In: a7 = the stack, with the return address, the call's number, a word, and its arguments
;; Out: d0 = what the call answers
;; Uses: d1-d2, a0-a2
AskXbios = $E29F40

;; Keeps the mouse pointer's shape for <RestoreMouseShape>.
;; Uses: d0-d2, a0-a2
KeepMouseShape = $E29F50

;; Gives the mouse pointer its shape from before <KeepMouseShape> back.
;; Uses: d0, a0-a1
RestoreMouseShape = $E29F70

;; Makes GEMDOS forget what it keeps of the disk in a drive. For this time it takes the place of the BIOS's routines for
;; disks, and says that the disk has changed, while a file is opened that doesn't matter.
;; In: a7 = the stack, with the return address and the drive, 0 for A, a word
;; Out: d0 = 1 when GEMDOS hasn't asked for the parameters of the disk and the routines were put back here, or 0
;; Uses: d1-d2, a0-a2
RenewDisk = $E29F8E

;; <hdv_bpb>'s routine during <RenewDisk>. When it is asked for that drive, it puts the BIOS's routines back, and goes
;; on with them.
;; In: a7 = the stack, with the return address and the drive, a word
;; Out: d0 = what the BIOS's routine answers: the address of the `Bpb`, or 0
;; Uses: d1-d2, a0-a2
TellRenewedParameters = $E2A02E

;; <hdv_mediach>'s routine during <RenewDisk>: says that the disk has changed.
;; In: a7 = the stack, with the return address and the drive, a word
;; Out: d0 = 2 for the drive, or what the BIOS's routine answers
;; Uses: d1-d2, a0-a2
TellRenewedMedia = $E2A05C

;; <hdv_rw>'s routine during <RenewDisk>: says that the disk has changed.
;;
;; For another drive the versions before 2.06 go on with the BIOS's routine for <hdv_mediach>, not with the one for
;; <hdv_rw>.
;; In: a7 = the stack, with the return address and the arguments of `Rwabs`
;; Out: d0 = the error for a changed disk, -14, for the drive
;; Uses: d1-d2, a0-a2
RefuseSectors = $E2A074

;; Changes to the resource of the AES or to that of the Desktop, or copies the text of the ROM's DESKTOP.INF. A resource
;; is prepared when it is chosen for the first time.
;; In: a7 = the stack, with the return address, a word, 0 for the AES's, 1 for the Desktop's, or 3 for the text, and the
;;   address of the program's `GlobalArray`, or for the text that for the copy
;; Out: d0 = for the text, its length
;; Uses: d1-d2, a0-a2
ChooseResource = $E2A08C

;; Gives the resources' memory back.
;; Uses: d0-d2, a0-a2
FreeResources = $E2A15E

;; Copies the ROM's resources to memory, and marks them as not prepared. Without memory for them it shows a text and
;; waits for a key.
;; Uses: d0-d2, a0-a2
CopyResources = $E2A17E

;; Tells how many words of the AES's memory to clear, less 1. That is one more than <GemData> has.
;; Out: d0 = the number, a word
MeasureGemMemory = $E2A25A

;; The AES's block, which `os_magic` leads to: where its memory ends and where it starts.
GemBlock = $E2A266

;; The disks' parameters that `Protobt` puts into a boot sector, by its kinds of disks.
BootSectorPrototypes = $E2A272

;; The half-tones that a hard copy uses unless the call has its own: nine pairs of bytes, from black to white.
PrinterMasks = $E2A2BE

;; Has a color printer use the first of its ribbons. Like all of the printer's texts, it ends with $FF, and a 0 that
;; nothing needs.
FirstRibbon = $E2A2D0

;; The second ribbon.
SecondRibbon = $E2A2D5

;; The third ribbon.
ThirdRibbon = $E2A2DA

;; Starts an Epson's graphics. The number of dots follows.
EpsonGraphics = $E2A2DF

;; Starts an Atari printer's graphics.
AtariGraphics = $E2A2E3

;; Sets the paper's step to its smallest, for the step after each pass.
SmallStep = $E2A2E7

;; The same, for a draft: the step in place of the second pass, and one more on an Epson.
SmallStep2 = $E2A2EC

;; Sets the paper's step to what is left of a band after the small steps.
BandStep = $E2A2F1

;; The smallest step again, for a band that isn't full.
SmallStep3 = $E2A2F5

;; Sets the paper's step to that of a line of text.
NormalStep = $E2A2FA

;; Has a color printer use its black ribbon again.
BlackRibbon = $E2A2FE

;; The characters of the keys, by the keys' numbers, for the American keyboard or the British one, which has
;; one key more, number $60. 0 stands for none.
PlainKeys = $E2A304

;; The characters with a shift key.
ShiftedKeys = $E2A384

;; The characters with Caps Lock.
CapsLockKeys = $E2A404

;; The sound of the bell, as `Dosound` takes it.
BellSound = $E2A484

;; The click of a key.
KeySound = $E2A4A2

;; The keys that <EditLine> has a routine for: eight longs, the last 0.
LineKeys = $E2A4BC

;; The addresses of the routines, the last for all other keys.
LineKeyRoutines = $E2A4DC

;; For each number of bits from 0 to 15, a word with so many low bits set.
BitMasks = $E2A4FC

;; The long -1, for <FindEntry>.
FromTheStart = $E2A51C

;; The start of a directory's entry for itself, up to the time: the name, and 0 for the rest.
DotEntry = $E2A520

;; The start of its entry for the directory that it is in, in the same way.
DotDotEntry = $E2A536

;; The pattern `*.*`.
AllNames = $E2A54C

;; What <HaltOutOfMemory> says.
OutOfMemoryText = $E2A550

;; The two lists of <Memory> for <MoveBlockRecord>: the free blocks' and the used ones'.
BlockLists = $E2A5B4

;; The address <GemdosStackEnd>, a long.
GemdosStack = $E2A5BC

;; The days of each month from January's word on, with one before it. February has 28.
MonthDays = $E2A5C0

;; GEMDOS's calls (`GemdosCall`), by their numbers.
GemdosCalls = $E2A5DA

;; What the six standard handles stand for in the first base page, and again once a program has closed one. A program
;; that another starts has its caller's.
StandardHandles = $E2A7EA

;; The parts of <RunGemdosCall> for the calls 1 to 19 when a standard handle stands for a file: longs.
HandleCalls = $E2A7F0

;; `CON:`.
ConsoleName = $E2A83C

;; `con:`.
LowerConsoleName = $E2A841

;; `AUX:`.
SerialName = $E2A846

;; `aux:`.
LowerSerialName = $E2A84B

;; `PRN:`.
PrinterName = $E2A850

;; `prn:`.
LowerPrinterName = $E2A855

;; The smallest of the VDI's three fonts, with characters of 6 by 6 dots: its header (`FontHeader`).
Font6x6 = $E2A85A

;; The column in <Picture6x6> of each character's left side, and of the end: words.
Places6x6 = $E2A8B4

;; The picture of the font of 6 by 6 dots: a line of all the characters' first lines, one of their second lines, and so
;; on.
Picture6x6 = $E2AAB6

;; The header of the font for 200 lines, with characters of 8 by 8 dots.
Font8x8 = $E2AF36

;; The column of each character's left side in <Picture8x8> and in <Picture8x16>, and of the end: words.
Places8 = $E2AF90

;; The picture of the font of 8 by 8 dots, in the same way.
Picture8x8 = $E2B192

;; The picture of the font of 8 by 16 dots.
Picture8x16 = $E2B992

;; The header of the font for 400 lines, with characters of 8 by 16 dots.
Font8x16 = $E2C992

;; The most points in a call, a word: 512, or 128 in TOS 1.00. It is copied to <DeviceMostPoints>.
MostPoints = $E2C9EC

;; The patterns of the six line styles, the first of them solid, and a seventh that nothing uses. Words, the first dot
;; in bit 15.
LineStyles = $E2C9EE

;; What a workstation has as its own fill pattern until the program sets one: 16 words.
OwnPatternAtFirst = $E2C9FC

;; The number of lines less 1 of each of the <LaterPatterns>, a word.
LaterPatternsMask = $E2CA1C

;; The fill patterns behind the first eight, of 8 words each: <Workstation::FILL_INDEX> from 8 on.
LaterPatterns = $E2CA1E

;; The number of lines less 1 of each of the <FirstPatterns>, a word.
FirstPatternsMask = $E2CB1E

;; The eight shades that come first among the fill patterns, of 4 words each.
FirstPatterns = $E2CB20

;; The number of lines less 1 of each of the <FirstHatches>, a word.
FirstHatchesMask = $E2CB60

;; The first six hatches, of 8 words each.
FirstHatches = $E2CB62

;; The number of lines less 1 of each of the <LaterHatches>, a word.
LaterHatchesMask = $E2CBC2

;; The other six hatches, of 16 words each.
LaterHatches = $E2CBC4

;; The pattern of a hollow shape, a word of 0.
HollowPattern = $E2CC84

;; The pattern of a solid one, a word of ones.
SolidPattern = $E2CC86

;; For 1 to 4 planes, the bits of a color's number. Words.
PlaneMasks = $E2CC88

;; What <DeviceTable> starts out with: 45 words, for the low resolution.
DeviceTableAtFirst = $E2CC90

;; What <DeviceSizes> starts out with: 12 words.
DeviceSizesAtFirst = $E2CCEA

;; What <DeviceDetails> starts out with: 45 words.
DeviceDetailsAtFirst = $E2CD02

;; A point: a line from a place to itself. First the number of lines, and for each line the number of its points and
;; their distances from the marker's place, across and down.
PointMarker = $E2CD5C

;; A plus sign.
PlusMarker = $E2CD68

;; A star.
StarMarker = $E2CD7E

;; A square.
SquareMarker = $E2CD9E

;; A diagonal cross.
CrossMarker = $E2CDB6

;; A diamond.
DiamondMarker = $E2CDCC

;; For each color of a program, its number on the screen, whose bits are the planes'. Words.
ColorNumbers = $E2CDE4

;; The way back: for each number on the screen, the program's color. Words.
ProgramColors = $E2CE04

;; The routines of the VDI's functions from 1 on: longs.
LowVdiCalls = $E2CE24

;; The routines of the functions from 100 on: longs.
HighVdiCalls = $E2CEC0

;; The sine of each degree from 0 to 90 and one more, 32,767 standing for 1: words.
SineTable = $E2CF40

;; The parts of <GetSine> for the quarters of the circle: longs.
AngleParts = $E2CFF8

;; The parts of <SetInputMode> for the devices 0 to 4: longs.
InputModeParts = $E2D00C

;; The parts of <GetInputMode> for them.
InputModeAnswers = $E2D020

;; For each kind of marker, the address of its lines: longs. A list starts with the number of lines, and each line with
;; the number of its points.
MarkerLists = $E2D034

;; The parts of <DrawShape> for the shapes 1 to 10: longs.
ShapeParts = $E2D04C

;; The parts of <ChoosePattern> for each `FillKind`: longs.
PatternParts = $E2D074

;; The parts of <DrawTextCall> for the places of the line in the characters, 0 to 5: longs.
LineParts = $E2D088

;; An empty text.
NoText = $E2D0A0

;; The path of a drive's root.
RootFolder = $E2D0A1

;; The path of drive C's root.
DriveCRoot = $E2D0A3

;; The name DESKTOP.INF.
DesktopFileName = $E2D0A6

;; Where <ReadInstalledItem> goes for the letters from C to T.
ItemLetterRoutines = $E2D0B2

;; Where <ReadDesktopFile> goes for the letters from C to Z.
SettingsRoutines = $E2D0FA

;; Where <WriteDesktopFile> goes for the kinds of an item, `ItemKind`.
ItemKindRoutines = $E2D15A

;; The end of a folder's path, `\*.*`.
FolderPattern = $E2D16E

;; The pattern `*.*`.
AllFilesPattern = $E2D174

;; An empty text.
NoText2 = $E2D178

;; An empty text.
NoText3 = $E2D179

;; An empty text.
NoText4 = $E2D17A

;; An empty text.
NoText5 = $E2D17B

;; `%W`, a word for <FormatText>.
NumberFormat = $E2D17C

;; The end of a time from noon on: `pm`.
AfternoonText = $E2D17F

;; The end of a time before noon: `am`.
MorningText = $E2D182

;; `%L`, a long for <FormatText>.
SizeFormat = $E2D185

;; `%L`.
LongFormat = $E2D188

;; Five spaces.
NoFileCount = $E2D18B

;; Five spaces.
NoFolderCount = $E2D191

;; The rest of a path behind the drive's letter for all in its root: `:\*.*`.
DiskPattern = $E2D197

;; The same.
DropPattern = $E2D19E

;; An empty text.
NoFolders4 = $E2D1A4

;; The pattern `*`.
EveryName = $E2D1A5

;; The pattern `*`.
EveryKind = $E2D1A7

;; The root of <DesktopData::ITEMS>.
RootObject = $E2D1AA

;; The objects 1 to 5 of <DesktopData::ITEMS>, for the desktop and the windows.
WindowObject = $E2D1C2

;; Where <OpenSelected> goes for each `ItemKind`.
OpenRoutines = $E2D1DA

;; An empty text.
NoParameters = $E2D1EE

;; The start of a path behind the drive's letter: `:\`.
RootText = $E2D1F0

;; A `\`.
PathSeparator = $E2D1F3

;; An empty text.
NoFolders = $E2D1F5

;; An empty text.
NoFolders2 = $E2D1F6

;; The pattern `*`.
AnyName = $E2D1F7

;; The pattern `*`.
AnyKind = $E2D1F9

;; An empty text.
NoFolders3 = $E2D1FB

;; The pattern `*`.
AnyName2 = $E2D1FC

;; The pattern `*`.
AnyKind2 = $E2D1FE

;; A `\`.
FolderSeparator = $E2D200

;; `MenuItem` numbers and a 0: what a drive from C on has no use for.
OffForHardDisk = $E2D202

;; The lines between <MenuItem::OPEN> and <MenuItem::PREFERENCES>, which <UpdateMenu> makes ones that can't be chosen
;; again.
MenuLines = $E2D206

;; What a program has no use for.
OffForProgram = $E2D20C

;; What a file or a folder has no use for.
OffForFile = $E2D210

;; What the drives A and B have no use for.
OffForFloppy = $E2D214

;; What the trash can has no use for.
OffForTrash = $E2D216

;; What needs a selected icon.
OffForNothing = $E2D21C

;; What needs a window.
WindowItems = $E2D222

;; What needs a window, and the menu `View`.
WindowAndViewItems = $E2D226

;; What needs a single icon.
OffForMany = $E2D230

;; What the cartridge has no use for.
OffForCartridge = $E2D236

;; <MenuItem::NEW_FOLDER>.
NewFolderItem = $E2D23C

;; The first line of each menu, and a 0: words.
MenuFirstLines = $E2D23E

;; Where <UpdateMenu> goes for each `ItemKind`.
MenuKindRoutines = $E2D248

;; Where <ChooseFromFile> goes, from <MenuItem::OPEN> on.
FileMenuRoutines = $E2D25C

;; Where <ChooseFromView> goes, from <MenuItem::ICONS> on.
ViewMenuRoutines = $E2D27C

;; Where <ChooseFromOptions> goes, from <MenuItem::INSTALL_DRIVE> on.
OptionsMenuRoutines = $E2D298

;; Where <HandleMessage> goes first, from <GemMessageKind::REDRAW> on.
WindowMessageRoutines = $E2D2B8

;; Where <HandleMessage> goes, from <GemMessageKind::MENU_CHOSEN> on.
MessageRoutines = $E2D2DC

;; Where <StepWindow> goes for each `ScrollStep`.
StepRoutines = $E2D328

;; For a device's errors from -1 down to -18, the places of their alerts in <ErrorTexts>: bytes.
ErrorAlerts = $E2D348

;; Where <StartEvent> goes for each `EventKind`.
EventRoutines = $E2D35A

;; The pattern of the accessories' files, `\*.ACC`.
AccessoryPattern = $E2D376

;; The path of a drive's root, for the first search for accessories: on drive C, or on the current drive if there is no
;; drive C.
DriveCFolder = $E2D37E

;; The path of a drive's root, for the search that loads the accessories: on drive C if it has some, else on the drive
;; from before.
AccessoryFolder = $E2D380

;; The `ScrollStep` for the objects of a window's bars, from <WindowObject::UP_ARROW> on: words.
BarSteps = $E2D382

;; Where <HandleWindowClick> goes for the objects of a window's borders, from <WindowObject::CLOSE_BOX> on.
BorderRoutines = $E2D394

;; The name of the screen manager's process, `SCRENMGR`, and an ending.
ScreenManagerName = $E2D3D8

;; The parts of <RunGemCall> for the AES's functions from 10 on.
GemRoutines = $E2D3E6

;; The time for a double click in milliseconds, for the speeds 0 to 4: words.
ClickTimes = $E2D5BA

;; The first three words of an object that belongs to no other.
NoLinks = $E2D5C4

;; The numbers of the texts that <ShowErrorAlert> shows for the errors of devices.
ErrorTexts = $E2D5CA

;; For each, whether the text takes the drive's letter, and the default button: two bytes.
ErrorButtons = $E2D5D8

;; The keys that <HandleDialogKey> has a routine for.
DialogKeys = $E2D5E6

;; The parts of <HandleDialogKey> for them.
DialogKeyRoutines = $E2D602

;; The parts of <ShowGemdosError> for the errors from 2 to 18.
DosErrorRoutines = $E2D61E

;; The pattern `*.*`.
AllNamesPattern = $E2D662

;; The pattern `\*.*`.
RootPattern = $E2D666

;; The parts of <RunFileSelector> for the objects from <FileSelector::PATH> on.
SelectorRoutines = $E2D66C

;; An empty text.
NoPath = $E2D704

;; An empty text.
NoPattern = $E2D705

;; An empty text.
NoFileName = $E2D706

;; A space.
EmptyLine = $E2D707

;; A space, for a line without a name.
EmptyName = $E2D709

;; A space.
EmptyLine2 = $E2D70B

;; The letters that <IsAllowed> knows.
FieldLetters = $E2D70E

;; The parts of <IsAllowed> for them.
FieldRoutines = $E2D73E

;; The keys that <EditField> has a routine for.
FieldKeys = $E2D76E

;; The parts of <EditField> for them.
FieldKeyRoutines = $E2D786

;; The parts of <DrawObject> for the boxes of the objects' kinds, from <ObjectKind::BOX> on.
ShapeRoutines = $E2D79E

;; The parts of <DrawObject> for what is in the kinds' boxes, from <ObjectKind::TEXT> on.
ContentRoutines = $E2D7CA

;; The parts of <GetResourceAddress> for the kinds of resources.
ResourceRoutines = $E2D7F6

;; The name of the variable with the folders to search.
PathVariable = $E2D83A

;; An empty text.
NoProgram = $E2D840

;; An empty text.
NoCommandLine = $E2D841

;; The name of the process while no program runs.
NoProcessName = $E2D842

;; The kinds of the objects in <BorderObjects>: words.
BorderKinds = $E2D844

;; Their details: longs.
BorderDetails = $E2D86A

;; The start of <TitleText> and <InfoText>.
BorderText = $E2D8B6

;; The parts of <FindWindowPlace>.
PlaceRoutines = $E2D8D2

;; The parts of <GetWindowField> for the fields from <WindowField::WORK_AREA> on.
GetFieldRoutines = $E2D8E6

;; The parts of <SetWindowField> for the fields from <WindowField::NAME> on.
SetFieldRoutines = $E2D91E

;; The parts of <TakeObjectDetails> for the kinds of objects from <ObjectKind::BOX> on.
ObjectBorderRoutines = $E2D95A

;; `*.ACC`.
AccessoryPattern2 = $E2D98E

;; An empty text.
NoProgram2 = $E2D994

;; An empty text.
NoCommandLine2 = $E2D995

;; An empty text.
NoProgram3 = $E2D996

;; An empty text.
NoProgram4 = $E2D997

;; The keys of <AskForMore>, longs, and behind them the addresses of the parts for them.
ViewerKeys = $E2D998

;; The start of a line, for <DesktopText::MORE>.
LineStart = $E2D9F0

;; The VT52 codes to clear a line, and its start.
ClearLine = $E2D9F2

;; The end of a line.
LineEnd3 = $E2D9F7

;; The end of a line.
LineEnd4 = $E2D9FA

;; The buttons of <DesktopDialog::FORMAT> to make normal: seven words.
FormatButtons = $E2D9FE

;; What the order of the first side's sectors is made from: nine words. Each side has the order before it moved on by
;; two places, or by three on a disk with one side.
SectorOrder = $E2DA0C

;; The objects of <RunDiskDialog>, longs, and behind them the addresses of the parts for them.
FormatKeys = $E2DA1E

;; An empty text.
NoLabel = $E2DA56

;; `A`.
DriveLetterA = $E2DA57

;; `B`.
DriveLetterB = $E2DA59

;; The text without memory for the resources.
NoResourceMemory = $E2DA5C

;; The ROM's `RomResources`.
RomResourceData = $E2DA7A

.scope AesParts

Start = $E2DA84

.endscope


;; The AES's own resource: the file selector, the alerts' box, and its texts.
AesResourceData = $E2DA84

.scope AesParts continued

Characters = $E2DAA8

SelectorTitle = $E2DAA8

SelectorTitleTemplate = $E2DAC7

SelectorTitleLetters = $E2DAC8

SelectorDirectoryLabel = $E2DAC9

SelectorPath = $E2DAD4

SelectorPathTemplate = $E2DAFA

SelectorPathLetters = $E2DB20

SelectorSelectionLabel = $E2DB22

SelectorName = $E2DB2D

SelectorNameTemplate = $E2DB39

SelectorNameLetters = $E2DB46

SelectorDriveLabel = $E2DB48

SelectorPattern = $E2DB50

SelectorPatternTemplate = $E2DB5C

SelectorPatternLetters = $E2DB69

SelectorLine1 = $E2DB6B

SelectorLine1Template = $E2DB78

SelectorLine1Letters = $E2DB88

SelectorLine2 = $E2DB8B

SelectorLine2Template = $E2DB98

SelectorLine2Letters = $E2DBA8

SelectorLine3 = $E2DBAB

SelectorLine3Template = $E2DBB8

SelectorLine3Letters = $E2DBC8

SelectorLine4 = $E2DBCB

SelectorLine4Template = $E2DBD8

SelectorLine4Letters = $E2DBE8

SelectorLine5 = $E2DBEB

SelectorLine5Template = $E2DBF8

SelectorLine5Letters = $E2DC08

SelectorLine6 = $E2DC0B

SelectorLine6Template = $E2DC18

SelectorLine6Letters = $E2DC28

SelectorLine7 = $E2DC2B

SelectorLine7Template = $E2DC38

SelectorLine7Letters = $E2DC48

SelectorLine8 = $E2DC4B

SelectorLine8Template = $E2DC58

SelectorLine8Letters = $E2DC68

SelectorLine9 = $E2DC6B

SelectorLine9Template = $E2DC78

SelectorLine9Letters = $E2DC88

SelectorOk = $E2DC8B

SelectorCancel = $E2DC8E

AlertText = $E2DC95

AlertText2 = $E2DC9C

AlertText3 = $E2DCBC

AlertText4 = $E2DCDC

AlertText5 = $E2DCFC

AlertText6 = $E2DD1C

AlertButton = $E2DD3C

AlertButton2 = $E2DD47

AlertButton3 = $E2DD52

TitleLineText = $E2DD5D

TitleLineTextTemplate = $E2DD62

TitleLineTextLetters = $E2DD63

PathVariable = $E2DD64

Digits = $E2DD6A

Capitals = $E2DD6F

CapitalsAndDigits = $E2DD86

PathCharacters = $E2DDA1

FolderCharacters = $E2DDB8

PatternCharacters = $E2DDCC

NameCharacters = $E2DDE1

Letters = $E2DDF3

LettersAndDigits = $E2DE01

Nothing = $E2DE13

Nothing2 = $E2DE14

Nothing3 = $E2DE15

SelectorHeading = $E2DE16

WriteProtected = $E2DE24

NotResponding = $E2DE6E

DamagedDisk = $E2DECD

UnreadableDisk = $E2DF0E

DeafDevice = $E2DF5D

GemError = $E2DF9A

NotFound = $E2DFB2

NoRoom = $E2E009

NameExists = $E2E08B

NoSuchDrive = $E2E0F9

NoProgramMemory = $E2E12E

TosError = $E2E192

IllegalCall = $E2E1AE

InsertDisk = $E2E1D6

NoFolderMemory = $E2E208

NotePicture = $E2E252

PictureData = $E2E252

QuestionPicture = $E2E2D2

StopPicture = $E2E352

Arrow = $E2E3D2

TextCursor = $E2E41C

Bee = $E2E466

PointingHand = $E2E4B0

FlatHand = $E2E4FA

ThinCross = $E2E544

ThickCross = $E2E58E

OutlinedCross = $E2E5D8

TextPlaces = $E2E622

Pictures = $E2E696

PicturePlaces = $E2E730

EditedTexts = $E2E75C

Icons = $E2E75C

SelectorTitleField = $E2E75C

SelectorPathField = $E2E778

SelectorNameField = $E2E794

SelectorPatternField = $E2E7B0

SelectorLine1Field = $E2E7CC

SelectorLine2Field = $E2E7E8

SelectorLine3Field = $E2E804

SelectorLine4Field = $E2E820

SelectorLine5Field = $E2E83C

SelectorLine6Field = $E2E858

SelectorLine7Field = $E2E874

SelectorLine8Field = $E2E890

SelectorLine9Field = $E2E8AC

TitleLineTextField = $E2E8C8

;; The file selector.
FileSelectorTree = $E2E8E4

Objects = $E2E8E4

;; An alert: the box, the picture, five lines of text and three buttons. <ParseAlert> fills in the texts, and
;; <LayOutAlert> gives the objects their places.
AlertTree = $E2ECEC

;; The line at the top with a program's name: what is behind the windows, the line's box, and the name, which
;; <DrawTitleObject> puts in place of the text here.
TitleLineTree = $E2EDDC

Trees = $E2EE24

End = $E2EE30

.endscope

.scope DesktopParts

Start = $E2EE34

.endscope


;; The Desktop's resource: its menu, its dialogs, its icons and its texts.
DesktopResourceData = $E2EE34

.scope DesktopParts continued

Characters = $E2EE58

MenuDesk = $E2EE58

MenuFile = $E2EE5F

MenuView = $E2EE66

MenuOptions = $E2EE6D

MenuDesktopInfo = $E2EE77

MenuLine = $E2EE8C

MenuAccessory1 = $E2EEA1

MenuAccessory2 = $E2EEA3

MenuAccessory3 = $E2EEA5

MenuAccessory4 = $E2EEA7

MenuAccessory5 = $E2EEA9

MenuAccessory6 = $E2EEAB

MenuOpen = $E2EEAD

MenuShowInfo = $E2EEB4

MenuLine2 = $E2EEC3

MenuNewFolder = $E2EED4

MenuClose = $E2EEE4

MenuCloseWindow = $E2EEEC

MenuLine3 = $E2EEFB

MenuFormat = $E2EF0C

MenuIcons = $E2EF18

MenuText = $E2EF28

MenuLine4 = $E2EF37

MenuByName = $E2EF48

MenuByDate = $E2EF57

MenuBySize = $E2EF66

MenuByKind = $E2EF75

MenuInstallDrive = $E2EF84

MenuInstallProgram = $E2EF9C

MenuLine5 = $E2EFB5

MenuPreferences = $E2EFCF

MenuSaveDesktop = $E2EFE4

MenuPrintScreen = $E2EFF3

MenuLine6 = $E2F002

MenuBlitter = $E2F01C

FileTitle = $E2F027

FileTitleTemplate = $E2F029

FileTitleLetters = $E2F02A

FileName = $E2F02B

FileNameTemplate = $E2F037

FileNameLetters = $E2F04A

FileBytes = $E2F04C

FileBytesTemplate = $E2F057

FileBytesLetters = $E2F06E

FileDate = $E2F070

FileDateTemplate = $E2F077

FileDateLetters = $E2F086

FileTime = $E2F088

FileTimeTemplate = $E2F08F

FileTimeLetters = $E2F09E

FileFolders = $E2F0A0

FileFoldersTemplate = $E2F0A6

FileFoldersLetters = $E2F0BF

FileFiles = $E2F0C1

FileFilesTemplate = $E2F0C7

FileFilesLetters = $E2F0DE

FileReadOnly = $E2F0E0

FileReadWrite = $E2F0EA

FileAttributeLabel = $E2F0F5

FileOk = $E2F100

FileCancel = $E2F103

DiskDrive = $E2F10A

DiskDriveTemplate = $E2F10C

DiskDriveLetters = $E2F118

DiskLabel = $E2F11A

DiskLabelTemplate = $E2F126

DiskLabelLetters = $E2F13F

DiskFolders = $E2F141

DiskFoldersTemplate = $E2F147

DiskFoldersLetters = $E2F165

DiskFiles = $E2F167

DiskFilesTemplate = $E2F16D

DiskFilesLetters = $E2F18A

DiskUsed = $E2F18C

DiskUsedTemplate = $E2F197

DiskUsedLetters = $E2F1AE

DiskFree = $E2F1B0

DiskFreeTemplate = $E2F1BB

DiskFreeLetters = $E2F1D7

DiskOk = $E2F1D9

DiskInformationLabel = $E2F1DC

AboutGemGraphicEnvironmentManagerLabel = $E2F1ED

AboutTosLabel = $E2F20E

AboutLine = $E2F212

AboutCopyright19858687Label = $E2F230

AboutAtariCorporationLabel = $E2F24D

AboutDigitalResearchIncLabel = $E2F25F

AboutAllRightsReservedLabel = $E2F276

AboutOk = $E2F28A

OpenName = $E2F28D

OpenNameTemplate = $E2F299

OpenNameLetters = $E2F2AC

OpenParametersLabel = $E2F2AE

OpenParameters = $E2F2BA

OpenParametersTemplate = $E2F2E1

OpenParametersLetters = $E2F308

OpenOk = $E2F30A

OpenCancel = $E2F30D

OpenApplicationLabel = $E2F314

DriveLetter = $E2F325

DriveLetterTemplate = $E2F327

DriveLetterLetters = $E2F33C

DriveName = $E2F33E

DriveNameTemplate = $E2F34B

DriveNameLetters = $E2F364

DriveInstall = $E2F366

DriveRemove = $E2F36E

DriveCancel = $E2F375

DriveInstallDiskDriveLabel = $E2F37C

ProgramInstallApplicationLabel = $E2F38F

ProgramName = $E2F3A3

ProgramNameTemplate = $E2F3AF

ProgramNameLetters = $E2F3CE

ProgramDocuments = $E2F3D0

ProgramDocumentsTemplate = $E2F3D4

ProgramDocumentsLetters = $E2F3E7

ProgramBootStatusLabel = $E2F3E9

ProgramAuto = $E2F3F6

ProgramNormal = $E2F3FB

ProgramApplicationTypeLabel = $E2F402

ProgramGem = $E2F414

ProgramTos = $E2F418

ProgramParameters = $E2F41C

ProgramInstall = $E2F431

ProgramRemove = $E2F439

ProgramCancel = $E2F440

CopyFolders = $E2F447

CopyFoldersTemplate = $E2F44D

CopyFoldersLetters = $E2F466

CopyFiles = $E2F468

CopyFilesTemplate = $E2F46E

CopyFilesLetters = $E2F485

CopyFolder = $E2F487

CopyFolderTemplate = $E2F493

CopyFolderLetters = $E2F4AD

CopyFile = $E2F4AF

CopyFileTemplate = $E2F4BB

CopyFileLetters = $E2F4D3

CopyOk = $E2F4D5

CopyCancel = $E2F4DC

CopyTitle = $E2F4E3

CopyTitleTemplate = $E2F4E5

CopyTitleLetters = $E2F4E6

ConflictName = $E2F4E7

ConflictNameTemplate = $E2F4F3

ConflictNameLetters = $E2F50E

ConflictNewName = $E2F510

ConflictNewNameTemplate = $E2F51C

ConflictNewNameLetters = $E2F536

ConflictCopy = $E2F538

ConflictQuit = $E2F53D

ConflictSkip = $E2F542

ConflictText = $E2F547

ConflictTextTemplate = $E2F556

ConflictTextLetters = $E2F557

NewFolderName = $E2F558

NewFolderNameTemplate = $E2F564

NewFolderNameLetters = $E2F577

NewFolderOk = $E2F579

NewFolderCancel = $E2F57C

NewFolderLabel = $E2F583

PreferenceSetPreferencesLabel = $E2F58E

PreferenceConfirmationRequiredForLabel = $E2F59E

PreferenceFileDeletesLabel = $E2F5B9

PreferenceAskToDelete = $E2F5C7

PreferenceDeleteUnasked = $E2F5CB

PreferenceFileCopiesLabel = $E2F5CE

PreferenceAskToCopy = $E2F5DB

PreferenceCopyUnasked = $E2F5DF

PreferenceFileOverwritesLabel = $E2F5E2

PreferenceAskToOverwrite = $E2F5F3

PreferenceOverwriteUnasked = $E2F5F7

PreferenceSetScreenResolutionLabel = $E2F5FA

PreferenceLow = $E2F611

PreferenceMedium = $E2F615

PreferenceHigh = $E2F61C

PreferenceOk = $E2F621

PreferenceCancel = $E2F624

FormatFromToLabel = $E2F62B

FormatCopy = $E2F63B

FormatDriveLabel = $E2F640

FormatLabel = $E2F64F

FormatLabelTemplate = $E2F65B

FormatLabelLetters = $E2F66F

FormatSidedLabel = $E2F671

FormatSingle = $E2F677

FormatDouble = $E2F67E

FormatFormat = $E2F685

FormatDriveALabel = $E2F68C

FormatDriveBLabel = $E2F695

FormatOk = $E2F69E

FormatCancel = $E2F6A3

IconDriveName = $E2F6AA

IconFolderName = $E2F6B7

IconTrashName = $E2F6C4

IconProgramName = $E2F6D1

IconFileName = $E2F6DE

PrintName = $E2F6EB

PrintNameTemplate = $E2F6F7

PrintNameLetters = $E2F70A

PrintFileLabel = $E2F70C

WindowInfo = $E2F717

More = $E2F733

EndOfFile = $E2F73A

Cartridge = $E2F748

Copies = $E2F752

Deletes = $E2F75F

FileInfo = $E2F76E

FolderInfo = $E2F77F

Moves = $E2F792

ReadError = $E2F79F

CannotOpen = $E2F7B1

NoMemory = $E2F7BD

Document = $E2F7CF

NoWindow = $E2F811

OpensTrash = $E2F873

ErasesDisk = $E2F8B2

OnIcon = $E2F923

DiskToTrash = $E2F95E

CopiesDisk = $E2F9E1

FileToDesktop = $E2FA5B

TrashToWindow = $E2FAAA

BadFolderName = $E2FAE9

DiskFull = $E2FB6F

TooDeep = $E2FBB4

ToCartridge = $E2FC08

BadCopy = $E2FC4E

TrashInfo = $E2FC73

OutOfMemory = $E2FCBE

DiskError = $E2FCE8

DiskSpace = $E2FD59

OtherDiskKind = $E2FD90

SaveDesktop = $E2FDFE

PrintScreen = $E2FE22

FloppyOnly = $E2FE4E

Abort = $E2FE8D

NoMoreIcons = $E2FEB2

NoMorePrograms = $E2FEF1

EmblemPicture = $E2FF38

PictureData = $E2FF38

IconDriveMask = $E2FFB8

IconDrivePicture = $E30038

IconFolderMask = $E300B8

IconFolderPicture = $E30138

IconTrashMask = $E301B8

IconTrashPicture = $E30238

IconProgramMask = $E302B8

IconProgramPicture = $E30338

IconFileMask = $E303B8

IconFilePicture = $E30438

TextPlaces = $E304B8

Emblem = $E3054C

Pictures = $E3054C

IconDrive = $E3055A

Icons = $E3055A

IconFolder = $E3057C

IconTrash = $E3059E

IconProgram = $E305C0

IconFile = $E305E2

EditedTexts = $E30604

FileTitleField = $E30604

FileNameField = $E30620

FileBytesField = $E3063C

FileDateField = $E30658

FileTimeField = $E30674

FileFoldersField = $E30690

FileFilesField = $E306AC

DiskDriveField = $E306C8

DiskLabelField = $E306E4

DiskFoldersField = $E30700

DiskFilesField = $E3071C

DiskUsedField = $E30738

DiskFreeField = $E30754

OpenNameField = $E30770

OpenParametersField = $E3078C

DriveLetterField = $E307A8

DriveNameField = $E307C4

ProgramNameField = $E307E0

ProgramDocumentsField = $E307FC

CopyFoldersField = $E30818

CopyFilesField = $E30834

CopyFolderField = $E30850

CopyFileField = $E3086C

CopyTitleField = $E30888

ConflictNameField = $E308A4

ConflictNewNameField = $E308C0

ConflictTextField = $E308DC

NewFolderNameField = $E308F8

FormatLabelField = $E30914

PrintNameField = $E30930

;; <DesktopDialog::MENU>.
MenuTree = $E3094C

Objects = $E3094C

;; <DesktopDialog::FILE>.
FileTree = $E30D54

;; <DesktopDialog::DISK>.
DiskTree = $E30E8C

;; <DesktopDialog::ABOUT>.
AboutTree = $E30F64

;; <DesktopDialog::OPEN>.
OpenTree = $E31054

;; <DesktopDialog::INSTALL_DRIVE>.
InstallDriveTree = $E310FC

;; <DesktopDialog::INSTALL_PROGRAM>.
InstallProgramTree = $E311A4

;; <DesktopDialog::COPY>.
CopyTree = $E3130C

;; <DesktopDialog::CONFLICT>.
ConflictTree = $E313CC

;; <DesktopDialog::NEW_FOLDER>.
NewFolderTree = $E31474

;; <DesktopDialog::PREFERENCES>.
PreferencesTree = $E314EC

;; <DesktopDialog::FORMAT>.
FormatTree = $E316B4

;; <DesktopDialog::ICONS>. The number of an object is its `IconNumber` plus 1.
IconsTree = $E3190C

;; <DesktopDialog::PRINT>.
PrintTree = $E3199C

Trees = $E319E4

End = $E31A1C

.endscope


;; The settings that the Desktop starts with when there is no file DESKTOP.INF, in the same form. <ReadDesktopFile>
;; tells what the lines mean.
SettingsText = $E31A20

;; The rest of the ROM, which nothing uses.
ResourcesEnd = $E31C3E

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

;; The clock chip, an RP5C15, whose registers are at the odd addresses from here on (`ClockRegister`).
ClockChip = $FFFFFC20

