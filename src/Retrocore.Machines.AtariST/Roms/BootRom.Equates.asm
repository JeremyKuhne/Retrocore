; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: THE LAYOUTS AND THE SIZES
;;
;; The layouts of what the program keeps in memory, and its sizes and codes. Hardware.asm has the chips' registers.
;; BootRom.asm describes the program as a whole.

; The memory.

;; The word that <TestBank> expects to go up by from each word to the next.
PATTERN_STEP = $FA54

;; Where the pattern starts in a bank: after the first two vectors, where the first eight bytes of the ROM are read.
PATTERN_START = 8

;; The bytes after which a bank of 128 KB shows again while the memory controller is set for 2 MB, and where the pattern
;; ends. A bank of 512 KB shows again after twice as many.
SMALLEST_REPEAT = $0200

;; How many bytes of the pattern <TestBank> reads.
PATTERN_BYTES = $1F8

;; What <SizeMemory> adds for a bank of 2 MB to the size of one of 512 KB. $180000 would be right.
MORE_THAN_512_KB = $160000

;; The size of a bank of 512 KB, without the 128 KB that every bank has at least.
MORE_THAN_128_KB = $60000

;; The first byte that a cold start or a warm one clears.
FirstCleared = $0400

;; The start of the memory that programs can use.
FirstFree = $8900

;; Where the boot sector and every other sector that the program itself needs is read, and the bottom of the stack.
SectorBuffer = $0D50

;; The end of the room for the registers that a BIOS call saves, which go down from here.
CallSaves = $0550

; The disks.

;; The parameters of a drive's disk: the block that `Getbpb` returns, and then what the program keeps for itself.
.enum Bpb
    ;; The bytes of a sector: a word.
    ;; Also: recsiz (GEMDOS90)
    SECTOR_BYTES = $00
    ;; The sectors of a cluster: a word.
    ;; Also: clsiz (GEMDOS90)
    CLUSTER_SECTORS = $02
    ;; The bytes of a cluster: a word.
    ;; Also: clsizb (GEMDOS90)
    CLUSTER_BYTES = $04
    ;; The sectors of the root directory: a word.
    ;; Also: rdlen (GEMDOS90)
    ROOT_SECTORS = $06
    ;; The sectors of a file allocation table: a word.
    ;; Also: fsiz (GEMDOS90)
    TABLE_SECTORS = $08
    ;; The first sector of the second table: a word.
    ;; Also: fatrec (GEMDOS90)
    SECOND_TABLE = $0A
    ;; The first sector of the first cluster: a word.
    ;; Also: datrec (GEMDOS90)
    FIRST_CLUSTER = $0C
    ;; The number of clusters: a word.
    ;; Also: numcl (GEMDOS90)
    CLUSTERS = $0E
    ;; Flags, which the program doesn't use: a word.
    ;; Also: bflags (GEMDOS90)
    FLAGS = $10
    ;; The number of tracks: a word.
    TRACKS = $12
    ;; The number of sides: a word.
    SIDES = $14
    ;; The sectors of a track on all sides: a word. 0 until `Getbpb` has read a disk, or <TransferSectors> has taken
    ;; the usual number.
    CYLINDER_SECTORS = $16
    ;; The sectors of a track on one side: a word.
    TRACK_SECTORS = $18
    ;; The number of hidden sectors: a word.
    HIDDEN_SECTORS = $1A
    ;; The disk's serial number, three bytes, which tells one disk from another.
    SERIAL = $1C
    ;; The state of the drive (<DriveState>), 16 bytes.
    STATE = $20
.endenum

;; The size of a <Bpb>.
BPB_BYTES = $30

;; What <DriveBpbs> has for each drive after its parameters.
.enum DriveState
    ;; Not zero once the drive's head has been moved to track 0, so that <DriveState::TRACK> is right: a word.
    READY = 0
    ;; The track the drive's head is on: a word.
    TRACK = 2
    ;; The drive's step rate, in the floppy controller's code: a word.
    STEP_RATE = 4
.endenum

;; The words of <DriveState> that <FindDrives> clears.
STATE_WORDS = 8

;; The parts of a disk's first sector that the program looks at. Its words have their low bytes first.
.enum BootSector
    ;; The disk's serial number: three bytes.
    SERIAL = $08
    ;; The bytes of a sector: a word.
    SECTOR_BYTES = $0B
    ;; The sectors of a cluster: a byte.
    CLUSTER_SECTORS = $0D
    ;; The entries of the root directory: a word.
    ROOT_ENTRIES = $11
    ;; The disk's sectors: a word.
    SECTORS = $13
    ;; The sectors of a file allocation table: a word.
    TABLE_SECTORS = $16
    ;; The sectors of a track: a word.
    TRACK_SECTORS = $18
    ;; The disk's sides: a word.
    SIDES = $1A
    ;; The hidden sectors: a word.
    HIDDEN_SECTORS = $1C
.endenum

;; The bytes of <Bpb::SERIAL>.
SERIAL_BYTES = 3

;; <LoadBootSector>'s answer: there is no drive to start from.
BOOT_NO_DRIVE = 1

;; <LoadBootSector>'s answer: the disk can't be read.
BOOT_UNREADABLE = 3

;; <LoadBootSector>'s answer: the disk's first sector isn't a program.
BOOT_NOT_A_PROGRAM = 4

;; `Rwabs`'s direction: bit 0 is set to write.
WRITES_BIT = 0

;; `Rwabs`'s direction: from here on, a change of the disk doesn't matter.
ANY_DISK = 2

; The arguments of the routines that keep them on the stack, as C's do, as distances from A6 once it is set up, or from
; A7 where the comment says so. Negative distances are the routines' own variables.

;; <FindDrives>'s variables.
.enum FindDrivesFrame
    ;; The number of the word to clear: a word.
    WORD = -4
    ;; The drive: a word.
    DRIVE = -2
.endenum

;; <GetDriveState>'s, <GetParameters>'s, <CheckMediaChange>'s and <ReadFirstSector>'s argument.
.enum DriveFrame
    ;; <GetParameters>: the error of the last read, or 0: a long.
    RESULT = -$0C
    ;; The drive: a word.
    DRIVE = 8
.endenum

;; <ReadWriteSectors>'s arguments: those of the BIOS call `Rwabs`.
.enum RwabsFrame
    ;; Bit <WRITES_BIT>, and <ANY_DISK>: a word.
    DIRECTION = $08
    ;; The address of the sectors in memory: a long.
    BUFFER = $0A
    ;; The number of sectors: a word.
    COUNT = $0E
    ;; The first sector: a word.
    SECTOR = $10
    ;; The drive: a word.
    DRIVE = $12
.endenum

;; <TransferSectors>'s arguments and variables.
.enum TransferFrame
    ;; Where the sectors are read, <SectorBuffer> when <TransferFrame::ODD> is set: a long.
    TARGET = -6
    ;; 1 when the address of the sectors is odd, which the DMA chip can't do: a word.
    ODD = -2
    ;; Not zero to write: a word.
    DIRECTION = $08
    ;; The address of the sectors in memory: a long.
    BUFFER = $0A
    ;; <TransferFrame::BUFFER>'s low byte, which has the odd bit.
    BUFFER_LOW = $0D
    ;; The first sector: a word.
    SECTOR = $0E
    ;; The drive: a word.
    DRIVE = $10
    ;; The number of sectors: a word.
    COUNT = $12
.endenum

;; <SumWords>'s arguments.
.enum SumFrame
    ;; The address of the words: a long.
    WORDS = $08
    ;; Their number: a word.
    COUNT = $0C
.endenum

;; <GetSwappedWord>'s argument.
.enum SwapFrame
    ;; The address of the word: a long.
    WORD = $08
.endenum

;; <CopySector>'s arguments, from A7.
.enum CopyFrame
    ;; Where the sector is: a long.
    SOURCE = 4
    ;; Where it goes: a long.
    TARGET = 8
.endenum

;; `Floprd`'s arguments, from A7 as the call starts.
.enum FloprdFrame
    ;; Where the sectors go: a long.
    BUFFER = $04
    ;; The drive's <DriveState>: a long. The guide calls it unused, but a program that gives 0 has the track written
    ;; to address 2, which is the ROM's: a bus error, and the machine starts again.
    STATE = $08
    ;; The drive: a word.
    DRIVE = $0C
    ;; The first sector: a word.
    SECTOR = $0E
    ;; The track: a word.
    TRACK = $10
    ;; The side: a word.
    SIDE = $12
    ;; The number of sectors, all on one track: a word.
    COUNT = $14
.endenum

;; The arguments of <FloprdFrame> seen from a routine that <ReadFloppy> or <ResetDrive> calls: one return address on.
NESTED = 4

; The picture.

;; The title picture's screen that is shown first, still empty. The picture is drawn on the other.
FirstScreen = $010000

;; The title picture's other screen.
SecondScreen = $018000

;; What the lists of pictures have, as offsets in <ColorPictures> and <MonochromePictures>: longs.
.enum Picture
    ;; The OK box while the button is down in it.
    OK_DOWN = $00
    ;; The OK box otherwise.
    OK_UP = $04
    ;; The background.
    BACKGROUND = $08
    ;; What to do when there is no drive.
    CONNECT_DRIVE = $0C
    ;; What to do when the disk can't be read or started.
    INSERT_DISK = $10
.endenum

;; <PointerOver>: the pointer is in the OK box's inner part.
IN_INNER_BOX_BIT = 0

;; <PointerOver>: the pointer is in the message's box.
IN_OUTER_BOX_BIT = 1

;; <FlipRequest>: the two screens are to change places at the next vertical blanking.
FLIP_BIT = 0

;; The colors of the title picture that change in turn (<CycleColors>): from color 4 on.
RAINBOW_COLORS = 12

;; The changes that the lists of colors are for. The signs' colors then start again, and <BackgroundColors> from its
;; second.
COLOR_CHANGES = 180

;; The interrupts from one change of the colors to the next.
COLOR_TICKS = 5

;; The low resolution's bytes for each line.
LOW_LINE_BYTES = 160

;; The high resolution's bytes for each line.
HIGH_LINE_BYTES = 80

;; The bytes of a line of <SmallFont>: the characters it has.
SMALL_FONT_BYTES = 38

;; The lines of <SmallFont>.
SMALL_FONT_LINES = 8

;; The bytes of a line of <TallFont>: the characters it has.
TALL_FONT_BYTES = 36

;; The lines of <TallFont>.
TALL_FONT_LINES = 14

; Copying blocks.

;; The parameters of <CopyBlock>, which are those of the line A call `BITBLT`, and then its variables. The routine keeps
;; A6 at the block's end, <BLOCK> on.
.enum Blit
    ;; The width in dots: a word.
    WIDTH = $00
    ;; The height in lines: a word.
    HEIGHT = $02
    ;; The planes that are left to do: a word.
    PLANES = $04
    ;; The first color, a bit for each plane: a word. It is used up.
    FIRST_COLOR = $06
    ;; The second color, a bit for each plane: a word. It is used up.
    SECOND_COLOR = $08
    ;; The operations (<Raster>) for the four pairs of a bit of the first color and one of the second: four bytes.
    OPERATIONS = $0A
    ;; The source's first column: a word.
    SOURCE_X = $0E
    ;; The source's first line: a word.
    SOURCE_Y = $10
    ;; The address of the source's dots: a long.
    SOURCE = $12
    ;; The bytes from a word of the source to the next one of the same plane: a word.
    SOURCE_WORD = $16
    ;; The bytes from a line of the source to the next: a word.
    SOURCE_LINE = $18
    ;; The bytes from a plane of the source to the next: a word.
    SOURCE_PLANE = $1A
    ;; The target's first column: a word.
    TARGET_X = $1C
    ;; The target's first line: a word.
    TARGET_Y = $1E
    ;; The address of the target's dots: a long.
    TARGET = $20
    ;; The bytes from a word of the target to the next one of the same plane: a word.
    TARGET_WORD = $24
    ;; The bytes from a line of the target to the next: a word.
    TARGET_LINE = $26
    ;; The bytes from a plane of the target to the next: a word.
    TARGET_PLANE = $28
    ;; The address of the pattern that the source is masked with, or 0 for none: a long.
    PATTERN = $2A
    ;; The bytes from a line of the pattern to the next: a word.
    PATTERN_LINE = $2E
    ;; The bytes from a plane of the pattern to the next: a word.
    PATTERN_PLANE = $30
    ;; The bits of a distance in the pattern, which make it start again: a word.
    PATTERN_MASK = $32
    ;; The distance of the first line's word in the pattern: a word.
    PATTERN_OFFSET = $34
    ;; The address of the source's first word in the plane at hand: a long.
    SOURCE_START = $36
    ;; The source's last column: a word.
    SOURCE_LAST_X = $3A
    ;; The source's last line: a word.
    SOURCE_LAST_Y = $3C
    ;; The address of the target's first word in the plane at hand: a long.
    TARGET_START = $3E
    ;; The target's last column: a word.
    TARGET_LAST_X = $42
    ;; The target's last line: a word.
    TARGET_LAST_Y = $44
    ;; The target's words between the first and the last of a line, or -1 for a line of one word: a word.
    INNER_WORDS = $46
    ;; The bytes from the target's last word of a line to the first of the next: a word.
    TARGET_WRAP = $48
    ;; The bytes from the source's last word of a line to the first of the next: a word.
    SOURCE_WRAP = $4A
.endenum

;; The size of a <Blit>, and so what A6 is past its start in <CopyBlock>.
BLOCK = $4C

;; The operations of <Blit::OPERATIONS> that the program uses: what becomes of a dot, from the source's and its own. The
;; numbers are the blitter's and the line A calls', of which this ROM has only these (<RasterRoutines>).
.enum Raster
    ;; 0.
    CLEAR = $0
    ;; The source.
    REPLACE = $3
    ;; 0 where the source is 1.
    ERASE = $4
    ;; No change.
    KEEP = $5
    ;; 1 where the source is 1.
    PAINT = $7
    ;; The source's opposite.
    INVERSE = $C
    ;; 1.
    SET = $F
.endenum

;; <Blit::OPERATIONS> for a solid color: a plane is all ones where the first color's bit is 1, and all zeros otherwise.
SOLID_OPERATIONS = Raster::SET << 8 | Raster::SET

;; <Blit::OPERATIONS> for a source in two colors: the first for its ones and the second for its zeros.
TWO_COLOR_OPERATIONS = Raster::INVERSE << 16 | Raster::REPLACE << 8 | Raster::SET

;; <Blit::OPERATIONS> for a copy of every plane, when both colors are 0.
COPY_OPERATIONS = Raster::REPLACE << 24

;; <Blit::OPERATIONS> for a source whose ones take the first color, and whose zeros change nothing.
DOTTED_OPERATIONS = Raster::ERASE << 24 | Raster::PAINT << 8

;; <Blit::OPERATIONS> for ones, whatever the colors.
ONES_OPERATIONS = Raster::SET << 24 | Raster::SET << 16 | SOLID_OPERATIONS

;; The dots of a word.
WORD_DOTS = 16

;; From this shift on, <CopyBlock> shifts the other way.
LONG_SHIFT = 8

;; The shift that makes a distance in <LineReaders> of a case's number.
CASE_SHIFT = 3

;; The columns of a letter.
LETTER_WIDTH = 8

;; The shift that makes the column of a letter in the font of its number.
LETTER_SHIFT = 3

;; The operations that don't need the source, a bit for each: <Raster::CLEAR>, <Raster::KEEP>, 10 and <Raster::SET>.
SOURCELESS = $8421

;; The parts of each of the routines in <RasterRoutines>, as distances from the address that it has there.
.enum RasterPart
    ;; A whole word, after the pattern's mask.
    WHOLE_PATTERN = -2
    ;; A whole word.
    WHOLE = 0
    ;; A line's first word, after the pattern's mask.
    FIRST_PATTERN = $06
    ;; A line's first word.
    FIRST = $08
    ;; A line's last word, after the pattern's mask.
    LAST_PATTERN = $14
    ;; A line's last word.
    LAST = $16
.endenum

; The pointer.

;; The lines, and the columns, of the pointer.
POINTER_SIZE = 16

;; <PointerSaved>: <SavedDots> has what is under the pointer.
SAVED_BIT = 0

;; <PointerSaved>: two words of each line and plane are saved, and not one.
SAVED_LONGS_BIT = 1

;; <PointerMoved>: the pointer is to be drawn at its new place.
MOVED_BIT = 0

; The three cases of <PointerWriters>, as distances in it.

;; The pointer is in two words of a line.
POINTER_IN_BOTH = 0

;; Only the right word is on the screen.
POINTER_IN_RIGHT = 8

;; Only the left word is on the screen.
POINTER_IN_LEFT = 16

; The mouse.

;; <MouseButtons>: the left and the right button, 1 when down.
BUTTONS = $03

;; <MouseButtons>: the mouse moved with the last report.
MOUSE_MOVED_BIT = 5

;; <MouseButtons>: the buttons that changed with the last report, bits 6 and 7.
BUTTONS_CHANGED = $C0

; The keyboard's reports, which start with a byte from <STATUS_REPORT> on.

;; The parts of an entry of <ReportKinds>: longs.
.enum ReportBytes
    ;; The address of the report.
    START = 0
    ;; The address after its last byte.
    END = 4
    ;; The address of the long with its routine's address.
    ROUTINE = 8
.endenum

;; The value of <ReportKind> for joystick 0's report: those before it are in <ReportKinds>.
SINGLE_JOYSTICK = 6

;; The code of the Return key.
RETURN_KEY = $1C
