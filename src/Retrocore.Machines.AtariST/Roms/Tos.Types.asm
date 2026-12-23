; retrocore: style=strict
;; TOS 1.04: THE LAYOUTS
;;
;; The records that TOS keeps in memory or is given by programs, as the distances of their fields from their start.
;; Tos.asm describes the system as a whole.
;;

;; The arguments of the XBIOS's floppy calls, from A7 at their start.
.enum FloppyFrame
    ;; Where the sectors come from or go to: a long.
    BUFFER = 4
    ;; Not used, but by <FormatFloppy>, which takes it for a table of the sectors' order: a long.
    UNUSED = 8
    ;; The drive, 0 or 1: a word.
    DRIVE = $C
    ;; The first sector, or the sectors of a track to format: a word.
    SECTOR = $E
    ;; The track: a word.
    TRACK = $10
    ;; The side: a word.
    SIDE = $12
    ;; The number of sectors, or the distance between two in a track's order: a word.
    COUNT = $14
    ;; <FORMAT_MAGIC>, to format: a long.
    MAGIC = $16
    ;; The word that new sectors are filled with: a word.
    FILL = $1A
.endenum

;; What the floppy driver keeps for each drive.
.enum DriveState
    ;; The track that the drive's head is on, or <TRACK_UNKNOWN>: a word.
    TRACK = 0
    ;; The drive's step rate, in the floppy controller's code: a word.
    STEP_RATE = 2
    ;; The size.
    SIZE = 4
.endenum

;; The parameters of a drive's disk: the block that `Getbpb` returns, and then what the BIOS keeps for itself.
.enum Bpb
    ;; The bytes of a sector: a word.
    ;; Also: recsiz (GEMDOS90)
    SECTOR_BYTES = 0
    ;; The sectors of a cluster: a word.
    ;; Also: clsiz (GEMDOS90)
    CLUSTER_SECTORS = 2
    ;; The bytes of a cluster: a word.
    ;; Also: clsizb (GEMDOS90)
    CLUSTER_BYTES = 4
    ;; The sectors of the root directory: a word.
    ;; Also: rdlen (GEMDOS90)
    ROOT_SECTORS = 6
    ;; The sectors of a file allocation table: a word.
    ;; Also: fsiz (GEMDOS90)
    TABLE_SECTORS = 8
    ;; The first sector of the second table: a word.
    ;; Also: fatrec (GEMDOS90)
    SECOND_TABLE = $A
    ;; The first sector of the first cluster: a word.
    ;; Also: datrec (GEMDOS90)
    FIRST_CLUSTER = $C
    ;; The number of clusters: a word.
    ;; Also: numcl (GEMDOS90)
    CLUSTERS = $E
    ;; Bit 0 is set for a table with 16 bits for a cluster. A word.
    ;; Also: bflags (GEMDOS90)
    FLAGS = $10
    ;; The number of tracks: a word.
    TRACKS = $12
    ;; The number of sides: a word.
    SIDES = $14
    ;; The sectors of a track on all sides: a word. 0 until `Getbpb` has read a disk, or <TransferSectors> has taken the
    ;; usual number.
    CYLINDER_SECTORS = $16
    ;; The sectors of a track on one side: a word.
    TRACK_SECTORS = $18
    ;; The number of hidden sectors: a word.
    HIDDEN_SECTORS = $1A
    ;; The disk's serial number, three bytes, which tells one disk from another.
    SERIAL = $1C
    ;; The size.
    SIZE = $20
.endenum

;; A queue of the bytes that a port has received or is to send: the record that `Iorec` returns.
.enum SerialBuffer
    ;; The address of the queue's memory: a long.
    ;; Also: ibuf (HITCHHIKER90)
    BYTES = 0
    ;; The size of that memory: a word.
    ;; Also: ibufsiz (HITCHHIKER90)
    SIZE_BYTES = 4
    ;; Where the byte taken last was, from the memory's start: a word.
    ;; Also: ibufhd (HITCHHIKER90)
    HEAD = 6
    ;; Where the byte put last is: a word. The queue is empty when both are the same.
    ;; Also: ibuftl (HITCHHIKER90)
    TAIL = 8
    ;; At this many bytes or fewer, the sender may go on: a word.
    ;; Also: ibuflow (HITCHHIKER90)
    LOW_MARK = $A
    ;; At this many bytes or more, the sender is to wait: a word.
    ;; Also: ibufhi (HITCHHIKER90)
    HIGH_MARK = $C
    ;; The size.
    SIZE = $E
.endenum

;; The serial port's record: two queues, and the state of the line.
.enum SerialPort
    ;; The queue of received bytes.
    INPUT = 0
    ;; The queue of bytes to send.
    OUTPUT = $E
    ;; The receiver's status with the last byte: a byte.
    RECEIVER_STATUS = $1C
    ;; The sender's status with the last byte: a byte.
    SENDER_STATUS = $1D
    ;; $FF while the other side has been asked to wait: a byte.
    HELD_SENDER = $1E
    ;; $FF while the other side asks to wait: a byte.
    HELD = $1F
    ;; <FLOW_XON> and <FLOW_RTS>: a byte.
    FLOW_CONTROL = $20
    ;; <XON> or <XOFF>, when one is to go before the queue's bytes: a byte.
    URGENT = $21
    ;; The size.
    SIZE = $22
.endenum

;; The three tables that make characters of keys' numbers: what `Keytbl` returns.
.enum KeyTables
    ;; The table for keys without shift: a long.
    PLAIN = 0
    ;; The table for keys with shift: a long.
    SHIFTED = 4
    ;; The table for keys with Caps Lock: a long.
    CAPS_LOCK = 8
    ;; The size.
    SIZE = $C
.endenum

;; What `Initmous` is given.
.enum MouseSettings
    ;; 0 when the lines are counted from the top, and 1 from the bottom: a byte. The Hitchhiker's Guide has it the other
    ;; way round.
    FROM_BOTTOM = 0
    ;; The keyboard's setting for the buttons: a byte.
    BUTTONS = 1
    ;; The threshold, scale or distance across: a byte.
    ACROSS = 2
    ;; The threshold, scale or distance down: a byte.
    DOWN = 3
    ;; For the absolute mode, the largest column: a word.
    LAST_COLUMN = 4
    ;; The largest line: a word.
    LAST_LINE = 6
    ;; The column to start at: a word.
    FIRST_COLUMN = 8
    ;; The line to start at: a word.
    FIRST_LINE = $A
    ;; The size.
    SIZE = $C
.endenum

;; What `Prtblk` is given: a part of the screen to print.
.enum PrintJob
    ;; The address of the picture, or of a text: a long.
    PICTURE = 0
    ;; The first dot's place in its word or byte: a word, 0 to 7.
    OFFSET = 4
    ;; The dots of a line: a word.
    COLUMNS = 6
    ;; The number of lines, or 0 to print a text of <PrintJob::COLUMNS> characters: a word.
    LINES = 8
    ;; The dots of memory left of each line: a word.
    LEFT = $A
    ;; The dots of memory right of each line: a word.
    RIGHT = $C
    ;; The picture's resolution, as <Resolution>'s: a word.
    RESOLUTION = $E
    ;; 0 for the printer's draft quality, and 1 for the final: a word.
    QUALITY = $10
    ;; The address of the palette: a long.
    COLORS = $12
    ;; <PRINTER_MONOCHROME>, <PRINTER_COLOR>, <PRINTER_DAISY_WHEEL> or <PRINTER_EPSON>: a word.
    PRINTER = $16
    ;; 0 for the printer's port, and 1 for the serial port: a word.
    PORT = $18
    ;; The address of the nine pairs of half-tones, or 0 for the BIOS's: a long.
    MASKS = $1A
    ;; The size.
    SIZE = $1E
.endenum

;; What `Fsfirst` fills in, and `Fsnext` goes on from. GEMDOS keeps the first 21 bytes for itself.
.enum FileMatch
    ;; The pattern that the names must match, as text: 12 bytes, or 0 at the start after the last one.
    PATTERN = 0
    ;; Where the search is: the next entry's place in the directory for a root directory, and else 0, with the drive in
    ;; the low four bits. A long.
    PLACE = $C
    ;; The next entry's place in its cluster: a word.
    CLUSTER_BYTE = $10
    ;; The directory's cluster in hand, which isn't set for a root directory: a word.
    CLUSTER = $12
    ;; The attributes that may match: a byte.
    WANTED = $14
    ;; The file's attributes: a byte.
    ATTRIBUTES = $15
    ;; The file's time: a word.
    TIME = $16
    ;; The file's date: a word.
    DATE = $18
    ;; The file's size: a long.
    BYTES = $1A
    ;; The file's name.
    NAME = $1E
    ;; The size.
    SIZE = $2C
.endenum

;; The parts of a disk's first sector that the BIOS looks at. Its words have their low bytes first.
.enum BootSector
    ;; The disk's serial number: three bytes.
    SERIAL = 8
    ;; The bytes of a sector: a word.
    SECTOR_BYTES = $B
    ;; The sectors of a cluster: a byte.
    CLUSTER_SECTORS = $D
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
    ;; The size.
    SIZE = $200
.endenum

;; What starts a program's memory: where its parts are, and its command line.
.enum BasePage
    ;; The start of the program's memory, which is this record: a long.
    ;; Also: p_lowtpa (GEMDOS90)
    START = 0
    ;; The end of the program's memory: a long.
    ;; Also: p_hitpa (GEMDOS90)
    END = 4
    ;; The address of its code: a long.
    ;; Also: p_tbase (GEMDOS90)
    CODE = 8
    ;; The size of its code: a long.
    ;; Also: p_tlen (GEMDOS90)
    CODE_BYTES = $C
    ;; The address of its data: a long.
    ;; Also: p_dbase (GEMDOS90)
    DATA = $10
    ;; The size of its data: a long.
    ;; Also: p_dlen (GEMDOS90)
    DATA_BYTES = $14
    ;; The address of its memory that starts cleared: a long.
    ;; Also: p_bbase (GEMDOS90)
    CLEARED = $18
    ;; The size of that memory: a long.
    ;; Also: p_blen (GEMDOS90)
    CLEARED_BYTES = $1C
    ;; The address of what `Fsfirst` fills in (<FileMatch>): a long.
    ;; Also: p_dta (GEMDOS90)
    MATCH = $20
    ;; The base page of the program that started this one: a long.
    ;; Also: p_parent (GEMDOS90)
    PARENT = $24
    ;; The address of its environment: a long.
    ;; Also: p_env (GEMDOS90)
    ENVIRONMENT = $2C
    ;; What its six standard handles stand for: a byte each, a character device if it is negative, or else a handle. The
    ;; first is for input.
    HANDLES = $30
    ;; The one for output.
    OUTPUT_HANDLE = $31
    ;; The one for the serial port.
    SERIAL_HANDLE = $32
    ;; The one for the printer.
    PRINTER_HANDLE = $33
    ;; Its current drive: a byte.
    DRIVE = $37
    ;; Its current directory on each of the 16 drives, as a number in <Directories>, or 0: a byte each.
    DIRECTORIES = $40
    ;; D0, and with it the call's answer, while a call runs: a long.
    SAVED_D0 = $68
    ;; A3, A4 and A5: longs.
    SAVED_A3 = $6C
    ;; A4.
    SAVED_A4 = $70
    ;; A5.
    SAVED_A5 = $74
    ;; A6.
    SAVED_A6 = $78
    ;; The stack on which the other registers are, below the call's arguments: a long.
    SAVED_STACK = $7C
    ;; Its command line: the length, a byte, and then the text.
    ;; Also: p_cmdlin (GEMDOS90)
    COMMAND_LINE = $80
    ;; The size.
    SIZE = $100
.endenum

;; The registers of the clock chip that the BIOS uses, from <ClockChip> on. The time's digits are at 1, 3 and so on.
.enum ClockRegister
    ;; The first digit, or in bank 1 the setting of the clock's output.
    FIRST = 1
    ;; In bank 1, the minutes of the alarm: two digits.
    ALARM = 5
    ;; In bank 1: 1 for 24 hours a day.
    HOURS_24 = $15
    ;; In bank 1: the year's number since a leap year.
    LEAP_YEAR = $17
    ;; <CLOCK_RUNS> and <CLOCK_BANK_1>.
    MODE = $1B
    ;; The test register, which must be 0.
    TEST = $1D
    ;; The resets: of the alarm, of the count below a second, and more.
    RESET = $1F
.endenum

;; The digits of a time from the clock chip, a byte each, the tens before the ones.
.enum ClockDigit
    ;; The year since 1980.
    YEAR = 0
    ;; The month.
    MONTH = 2
    ;; The day.
    DAY = 4
    ;; The day of the week, which the BIOS doesn't use: one digit.
    WEEKDAY = 6
    ;; The hour.
    HOUR = 7
    ;; The minute.
    MINUTE = 9
    ;; The second.
    SECOND = $B
    ;; The size.
    SIZE = $D
.endenum

;; The two registers of the keyboard's and the MIDI port's chips.
.enum SerialChip
    ;; The control register, or the status when it is read.
    CONTROL = 0
    ;; The byte received, or to send.
    DATA = 2
.endenum

;; The sound chip's two registers.
.enum SoundChip
    ;; The number of the register to use. Reading gives that register's value.
    SELECT = 0
    ;; The value for that register.
    WRITE = 2
.endenum

;; The parts of an entry of <Reports>: longs.
.enum ReportBytes
    ;; The address of the report.
    START = 0
    ;; The address after its last byte.
    END = 4
    ;; The address that has the address of its routine.
    ROUTINE = 8
.endenum

;; GEMDOS's lists of the memory for programs, which `Getmpb` fills in.
.enum MemoryPool
    ;; The first free block (<MemoryBlock>), in the order of their addresses: a long.
    ;; Also: mp_mfl (HITCHHIKER90)
    FREE = 0
    ;; The first block that a program has: a long.
    ;; Also: mp_mal (HITCHHIKER90)
    USED = 4
    ;; The free block after which the next search starts: a long.
    ;; Also: mp_rover (HITCHHIKER90)
    NEXT_LOOK = 8
    ;; The size.
    SIZE = $C
.endenum

;; A block of the memory for programs. The records are GEMDOS's own, and aren't in the memory that they describe.
.enum MemoryBlock
    ;; The next block of the list, or 0: a long.
    ;; Also: m_link (HITCHHIKER90)
    NEXT = 0
    ;; The block's address: a long.
    ;; Also: m_start (HITCHHIKER90)
    START = 4
    ;; Its size: a long.
    ;; Also: m_length (HITCHHIKER90)
    BYTES = 8
    ;; The base page of the program that has it: a long. <FREE_RECORD> for a record that describes nothing.
    ;; Also: m_own (HITCHHIKER90)
    OWNER = $C
    ;; The size.
    SIZE = $10
.endenum

;; A piece of GEMDOS's own memory: a record of 64 bytes for a disk, a directory or an open file, or four of
;; <MemoryBlock>.
.enum RecordGroup
    ;; The next piece, or 0: a long.
    NEXT = 0
    ;; 0 when it is free, <GROUP_OF_BLOCKS> or <GROUP_OF_ONE>: a byte.
    USE = 4
    ;; For a directory, <CallCount> at its last use: a byte, just before the record.
    LAST_USE = 5
    ;; The record, or the first of four.
    RECORDS = 6
    ;; The size.
    SIZE = $46
.endenum

;; What GEMDOS keeps of a disk. It gives the file allocation table and the root directory cluster numbers below those of
;; the files, so that all are read alike.
.enum Disk
    ;; What makes sector numbers of the disk of those of the table's clusters: a word.
    TABLE_OFFSET = 0
    ;; What does it for the root directory's: a word.
    ROOT_OFFSET = 2
    ;; What does it for the files': a word.
    FILE_OFFSET = 4
    ;; The drive: a word.
    DRIVE = 6
    ;; The first sector of the second table: a word.
    SECOND_TABLE = 8
    ;; The sectors of a table: a word.
    TABLE_SECTORS = $A
    ;; The sectors of a cluster: a word.
    CLUSTER_SECTORS = $C
    ;; The bytes of a cluster: a word.
    CLUSTER_BYTES = $E
    ;; The bytes of a sector: a word.
    SECTOR_BYTES = $10
    ;; The number of clusters: a word.
    CLUSTERS = $12
    ;; The logarithm of <Disk::CLUSTER_SECTORS>: a word.
    CLUSTER_SECTORS_SHIFT = $14
    ;; The mask for a sector's number in its cluster: a word.
    CLUSTER_SECTORS_MASK = $16
    ;; The logarithm of <Disk::SECTOR_BYTES>: a word.
    SECTOR_SHIFT = $18
    ;; The mask for a byte's place in its sector: a word.
    SECTOR_MASK = $1A
    ;; The logarithm of <Disk::CLUSTER_BYTES>: a word.
    CLUSTER_SHIFT = $1C
    ;; The table as a file: a long.
    TABLE = $1E
    ;; The root directory: a long.
    ROOT = $26
    ;; 1 when the table has 16 bits for a cluster, and 0 for 12: a word.
    HAS_WORDS = $2A
    ;; The size.
    SIZE = $40
.endenum

;; What GEMDOS keeps of a directory that it has come by.
.enum Directory
    ;; Its name as the disk has it: 11 bytes.
    NAME = 0
    ;; Not 0 for a directory that must stay: a byte. Nothing sets it.
    IS_BUSY = $B
    ;; Its first cluster: a word, negative for a root directory.
    CLUSTER = $E
    ;; Its time, as the disk has it: a word.
    TIME = $10
    ;; Its date, as the disk has it: a word.
    DATE = $12
    ;; The directory as a file, or 0 while it isn't needed: a long.
    FILE = $14
    ;; The directory that it is in, or 0: a long.
    PARENT = $18
    ;; The first known directory in it, or 0: a long.
    CHILD = $1C
    ;; The next one in the same directory, or 0: a long.
    NEXT = $20
    ;; The disk: a long.
    DISK = $24
    ;; The file of the directory that it is in: a long.
    PARENT_FILE = $28
    ;; Where in that file its entry is: a long.
    ENTRY_PLACE = $2C
    ;; The first open file in it, or 0: a long.
    FILES = $34
    ;; The size.
    SIZE = $40
.endenum

;; An open file, a directory or a file allocation table.
.enum OpenFile
    ;; The next open file of the same directory, or 0: a long.
    NEXT = 0
    ;; Bit 0 is set when the directory's entry must be written: a word.
    CHANGES = 4
    ;; Its time, as the disk has it: a word.
    TIME = 6
    ;; Its date, as the disk has it: a word.
    DATE = 8
    ;; Its first cluster, or 0: a word.
    CLUSTER = $A
    ;; Its size: a long.
    BYTES = $C
    ;; The disk: a long.
    DISK = $10
    ;; The directory that it is in: a long.
    DIRECTORY = $14
    ;; That directory's file: a long.
    PARENT_FILE = $18
    ;; Where in that file its entry is: a long.
    ENTRY_PLACE = $1C
    ;; The place in the file for the next transfer: a long.
    PLACE = $20
    ;; The cluster of that place, at a cluster's edge the one before, or 0 at the start: a word.
    PLACE_CLUSTER = $24
    ;; That cluster's first sector: a word.
    PLACE_SECTOR = $26
    ;; The place in that cluster: a word. At a cluster's edge it is the cluster's size, or 0 after whole clusters or
    ;; <GoToPlace>.
    PLACE_BYTE = $28
    ;; The record of the same file's next opening: a long.
    NEXT_OPENING = $2C
    ;; `Fopen`'s mode: a word. Nothing reads it.
    MODE = $30
    ;; The size.
    SIZE = $40
.endenum

;; A directory's entry, as the disk has it: words and longs have their low bytes first.
.enum DirectoryEntry
    ;; The name, eight characters, and its extension, three.
    NAME = 0
    ;; The attributes: a byte.
    ATTRIBUTES = $B
    ;; Ten bytes of 0.
    UNUSED = $C
    ;; The time: a word.
    TIME = $16
    ;; The date: a word.
    DATE = $18
    ;; The first cluster: a word.
    CLUSTER = $1A
    ;; The size: a long.
    BYTES = $1C
    ;; The size.
    SIZE = $20
.endenum

;; The description of a buffer for a disk's sector.
.enum SectorBuffer
    ;; The next one's, or 0: a long. The one used last comes first.
    ;; Also: b_link (HITCHHIKER90)
    NEXT = 0
    ;; The drive, or <NO_DRIVE> for an empty buffer: a word.
    ;; Also: b_bufdrv (HITCHHIKER90)
    DRIVE = 4
    ;; <TABLE_SECTOR>, <ROOT_SECTOR> or <FILE_SECTOR>: a word.
    ;; Also: b_buftyp (HITCHHIKER90)
    KIND = 6
    ;; The sector's number, counted as <Disk> says: a word.
    ;; Also: b_bufrec (HITCHHIKER90)
    SECTOR = 8
    ;; Not 0 when it must be written: a word.
    ;; Also: b_dirty (HITCHHIKER90)
    CHANGED = $A
    ;; The disk: a long.
    ;; Also: b_dm (HITCHHIKER90)
    DISK = $C
    ;; The address of its 512 bytes: a long.
    ;; Also: b_bufr (HITCHHIKER90)
    BYTES = $10
    ;; The size.
    SIZE = $14
.endenum

;; What a handle stands for.
.enum Handle
    ;; The open file, a negative number for a character device, or 0: a long.
    FILE = 0
    ;; The base page of the program that has it, or 0 when it is free: a long.
    OWNER = 4
    ;; How often it was made or given to a standard handle, less how often it was closed: a word. `Fdup`'s copy counts
    ;; for itself.
    USES = 8
    ;; The size.
    SIZE = $A
.endenum

;; What `Dfree` fills in.
.enum FreeSpace
    ;; The free clusters: a long.
    FREE_CLUSTERS = 0
    ;; The disk's clusters: a long.
    CLUSTERS = 4
    ;; The bytes of a sector: a long.
    SECTOR_BYTES = 8
    ;; The sectors of a cluster: a long.
    CLUSTER_SECTORS = $C
    ;; The size.
    SIZE = $10
.endenum

;; What <SetReturnPoint> keeps for <GoToReturnPoint>.
.enum ReturnPoint
    ;; A6: a long.
    FRAME = 0
    ;; A7: a long.
    STACK = 4
    ;; The return address: a long.
    RETURN = 8
    ;; The size.
    SIZE = $C
.endenum

;; An entry of <GemdosCalls>.
.enum GemdosCall
    ;; The routine's address: a long.
    ROUTINE = 0
    ;; <USES_HANDLE> and, below it, a standard handle's number for the calls of the character devices, or how many longs
    ;; are among the arguments: a word.
    KIND = 4
    ;; The size.
    SIZE = 6
.endenum

;; What `Cconrs` is given: the line that is read follows.
.enum LineInput
    ;; The most characters to read: a byte.
    MOST = 0
    ;; How many were read: a byte.
    LENGTH = 1
    ;; The characters.
    TEXT = 2
    ;; The size.
    SIZE = 2
.endenum

;; What `Fdatime` reads and fills in.
.enum TimeAndDate
    ;; The time, as <CurrentTime> has it: a word.
    TIME = 0
    ;; The date, as <CurrentDate> has it: a word.
    DATE = 2
    ;; The size.
    SIZE = 4
.endenum

;; `Super`'s arguments on the user's stack.
.enum SuperFrame
    ;; The call's number: a word.
    NUMBER = 0
    ;; The stack's address, 0 or 1: a long.
    STACK = 2
    ;; The size.
    SIZE = 6
.endenum

;; A GEMDOS call's number and the words of its arguments.
.enum CallArguments
    ;; The call's number: a word.
    NUMBER = 0
    ;; The first word.
    FIRST = 2
    ;; The second.
    SECOND = 4
    ;; The third.
    THIRD = 6
    ;; The fourth.
    FOURTH = 8
    ;; The fifth.
    FIFTH = $A
    ;; The sixth.
    SIXTH = $C
    ;; The seventh.
    SEVENTH = $E
    ;; The size.
    SIZE = $10
.endenum

;; What the VDI's calls are given and answer about themselves.
.enum ControlArray
    ;; The function's number: a word.
    FUNCTION = 0
    ;; The number of points in <PointInput>: a word.
    INPUT_POINTS = 2
    ;; The number of points in <PointOutput>: a word.
    OUTPUT_POINTS = 4
    ;; The number of words in <IntegerInput>: a word.
    INPUT_WORDS = 6
    ;; The number of words in <IntegerOutput>: a word.
    OUTPUT_WORDS = 8
    ;; The number of the escape function or of the drawing: a word.
    SUBFUNCTION = $A
    ;; The workstation's handle: a word.
    HANDLE = $C
    ;; The calls that need an address have it here: a form, a routine or room for text. A long.
    FIRST = $E
    ;; A second address, given or answered: a long. For `vst_load_fonts`, the size of half the room as a word.
    SECOND = $12
    ;; For `vst_load_fonts`, the first font's address: a long.
    FONTS = $14
    ;; The size.
    SIZE = $C
.endenum

;; A picture in memory, or with the address 0 the screen.
.enum MemoryForm
    ;; The address of its first word, or 0 for the screen: a long.
    ADDRESS = 0
    ;; Its width in pixels: a word.
    WIDTH = 4
    ;; Its height in lines: a word.
    HEIGHT = 6
    ;; The words across one of its planes: a word.
    LINE_WORDS = 8
    ;; 1 when its planes follow each other, or 0 when it is as on the screen, where words of the planes take turns: a
    ;; word.
    IS_STANDARD = $A
    ;; Its planes: a word.
    PLANES = $C
    ;; The size.
    SIZE = $14
.endenum

;; A font.
.enum FontHeader
    ;; The typeface's number: a word.
    FACE = 0
    ;; The size in points: a word.
    POINTS = 2
    ;; The typeface's name: 32 bytes.
    NAME = 4
    ;; The first character: a word.
    FIRST = $24
    ;; The last character: a word.
    LAST = $26
    ;; The lines from the base line to the top of the cell: a word.
    TOP = $28
    ;; The lines from the base line to the top of the highest letter: a word.
    ASCENT = $2A
    ;; The lines from the base line to the top of a small letter: a word.
    HALF = $2C
    ;; The lines from the base line to the lowest part of a letter: a word.
    DESCENT = $2E
    ;; The lines from the base line to the bottom of the cell: a word.
    BOTTOM = $30
    ;; The width of the widest character: a word.
    WIDEST_CHARACTER = $32
    ;; The width of the widest cell: a word.
    WIDEST_CELL = $34
    ;; What slanted text needs at the left: a word.
    SKEW_LEFT = $36
    ;; What slanted text needs at the right: a word.
    SKEW_RIGHT = $38
    ;; What thick text is wider by: a word.
    THICK_PIXELS = $3A
    ;; The lines of an underline: a word.
    UNDERLINE_LINES = $3C
    ;; The pattern for light text: a word.
    LIGHT_MASK = $3E
    ;; The pattern for slanted text: a word.
    SKEW_MASK = $40
    ;; <FontFlag>: a word.
    FLAGS = $42
    ;; The address of what moves each character from its place, bytes: a long.
    OFFSETS = $44
    ;; The address of the words with each character's column in the picture: a long.
    PLACES = $48
    ;; The picture's address: a long.
    DATA = $4C
    ;; The bytes across the picture: a word.
    LINE_BYTES = $50
    ;; The picture's lines: a word.
    HEIGHT = $52
    ;; The next font, or 0: a long.
    NEXT = $54
    ;; The size.
    SIZE = $5A
.endenum

;; A program's screen, with all that it has set for its drawing.
.enum Workstation
    ;; The angle of the text, in tenths of a degree: a word.
    TEXT_ANGLE = 0
    ;; Not 0 when drawing keeps to the rectangle from <Workstation::CLIP_LEFT> on: a word.
    CLIPS = 2
    ;; The font: a long.
    FONT = 4
    ;; <ScaleStep> for the text's size: a word.
    SCALE_STEP = 8
    ;; Not 0 when <Workstation::OWN_PATTERN> has words for each plane: a word.
    PATTERN_PLANES = $A
    ;; The bits of a line's number that count in the pattern: a word.
    PATTERN_MASK = $C
    ;; The address of the pattern to fill with: a long.
    PATTERN = $E
    ;; 1 when the text's size was set in points, 0 when in lines: a word.
    SIZES_IN_POINTS = $12
    ;; The address of the room for text with effects: a long.
    EFFECT_BUFFER = $14
    ;; The bytes from there to the second half: a word.
    EFFECT_BUFFER_2 = $18
    ;; The text's effects, <TextEffect>: a word.
    TEXT_EFFECTS = $1A
    ;; Not 0 when text is made larger: a word.
    SCALES_UP = $1C
    ;; The color to fill with, as the screen has it: a word.
    FILL_COLOR = $1E
    ;; The number of the pattern or hatching to fill with: a word.
    FILL_INDEX = $20
    ;; 1 when filled shapes get an outline: a word.
    OUTLINES_FILLS = $22
    ;; What to fill with, <FillKind>: a word.
    FILL_KIND = $24
    ;; Where the text's place is across it, <TextAlign>: a word.
    TEXT_ALIGN_X = $26
    ;; The workstation's number: a word.
    HANDLE = $28
    ;; How a line starts, <LineEnd>: a word.
    LINE_START = $2A
    ;; The lines' color, as the screen has it: a word.
    LINE_COLOR = $2C
    ;; How a line ends, <LineEnd>: a word.
    LINE_END = $2E
    ;; The number of the lines' pattern, from 0 on, or -1 after a workstation was opened with the style 0: a word.
    LINE_STYLE = $30
    ;; The lines' width in pixels: a word.
    LINE_WIDTH = $32
    ;; The fonts that the workstation has loaded, or 0: a long.
    LOADED_FONTS = $34
    ;; The markers' color, as the screen has it: a word.
    MARKER_COLOR = $38
    ;; The height that was asked for, for markers: a word.
    MARKER_HEIGHT = $3A
    ;; The number of the marker, from 0 on: a word.
    MARKER_KIND = $3C
    ;; How many times larger than the smallest ones markers are: a word.
    MARKER_SCALE = $3E
    ;; The next workstation, or 0: a long.
    NEXT = $40
    ;; The number of typefaces: a word.
    FONT_COUNT = $44
    ;; Not 0 when the text's size is made from another: a word.
    SCALES_TEXT = $46
    ;; The header of the font whose size is made from another.
    SCALED_FONT = $48
    ;; The text's color, as the screen has it: a word.
    TEXT_COLOR = $A2
    ;; The program's own pattern for lines: a word.
    OWN_LINE_STYLE = $A4
    ;; The program's own pattern to fill with: 16 words, or 16 for each plane.
    OWN_PATTERN = $A6
    ;; Which of the text's lines its place is on, 0 to 5: a word.
    TEXT_ALIGN_Y = $126
    ;; How to draw, <WriteModes>: a word.
    WRITE_MODE = $128
    ;; What the program said about its coordinates when it opened the workstation: below 2, it counts lines from the
    ;; bottom, a kind that is GDOS's to serve. <SetTextHeight> only turns a height around for 0. A word.
    RAW_POINTS = $12A
    ;; The first column to draw in: a word.
    CLIP_LEFT = $12C
    ;; The last column to draw in: a word.
    CLIP_RIGHT = $12E
    ;; The first line to draw in: a word.
    CLIP_TOP = $130
    ;; The last line to draw in: a word.
    CLIP_BOTTOM = $132
    ;; The size.
    SIZE = $134
.endenum

;; What the routine that copies a rectangle of pixels works with, as distances from A6. The first 26 words are also what
;; the instruction $A007 is given.
.enum CopyJob
    ;; The pixels across: a word.
    ;; Also: B_WD (SALAD87)
    WIDTH = -76
    ;; The lines: a word.
    ;; Also: B_HT (SALAD87)
    HEIGHT = -74
    ;; The planes to copy, or that are left: a word.
    ;; Also: PLANE_CT (SALAD87)
    PLANES = -72
    ;; The color for the pixels that are set, whose bits come out one for each plane: a word.
    ;; Also: FG_COL (SALAD87)
    FRONT_COLOR = -70
    ;; The color for the others: a word.
    ;; Also: BG_COL (SALAD87)
    BACK_COLOR = -68
    ;; The rules (<LogicRules>) for the four pairs of a bit of <CopyJob::FRONT_COLOR> and one of <CopyJob::BACK_COLOR>:
    ;; bytes.
    ;; Also: OP_TAB (SALAD87)
    RULES = -66
    ;; The second of them: a byte.
    RULE_01 = -65
    ;; The third: a byte.
    RULE_10 = -64
    ;; The fourth: a byte.
    RULE_11 = -63
    ;; The first column to copy: a word.
    ;; Also: S_XMIN (SALAD87)
    SOURCE_LEFT = -62
    ;; The first line to copy: a word.
    ;; Also: S_YMIN (SALAD87)
    SOURCE_TOP = -60
    ;; The address of the form to copy from: a long.
    ;; Also: S_FORM (SALAD87)
    SOURCE = -58
    ;; The bytes from a word to the next of the same plane: a word.
    ;; Also: S_NXWD (SALAD87)
    SOURCE_STEP = -54
    ;; The bytes from a line to the next: a word.
    ;; Also: S_NXLN (SALAD87)
    SOURCE_BYTES = -52
    ;; The bytes from a plane to the next: a word.
    ;; Also: S_NXPL (SALAD87)
    SOURCE_PLANE = -50
    ;; The first column to write: a word.
    ;; Also: D_XMIN (SALAD87)
    TARGET_LEFT = -48
    ;; The first line to write: a word.
    ;; Also: D_YMIN (SALAD87)
    TARGET_TOP = -46
    ;; The address of the form to write to: a long.
    ;; Also: D_FORM (SALAD87)
    TARGET = -44
    ;; The bytes from a word to the next of the same plane: a word.
    ;; Also: D_NXWD (SALAD87)
    TARGET_STEP = -40
    ;; The bytes from a line to the next: a word.
    ;; Also: D_NXLN (SALAD87)
    TARGET_BYTES = -38
    ;; The bytes from a plane to the next: a word.
    ;; Also: D_NXPL (SALAD87)
    TARGET_PLANE = -36
    ;; The address of the pattern that masks the source, or 0: a long.
    ;; Also: P_ADDR (SALAD87)
    PATTERN = -34
    ;; The bytes from a line of the pattern to the next: a word.
    ;; Also: P_NXLN (SALAD87)
    PATTERN_LINE = -30
    ;; The bytes from the pattern for a plane to the next: a word.
    ;; Also: P_NXPL (SALAD87)
    PATTERN_PLANE = -28
    ;; The bits that count of the place in the pattern: a word.
    ;; Also: P_MASK (SALAD87)
    PATTERN_MASK = -26
    ;; The target's first line to be written, and then its place in the pattern: a word.
    PATTERN_PLACE = -24
    ;; The address of the first word to read of the plane: a long.
    SOURCE_PLACE = -22
    ;; The last column to copy: a word.
    SOURCE_RIGHT = -18
    ;; The last line to copy: a word.
    SOURCE_BOTTOM = -16
    ;; The address of the first word to write of the plane: a long.
    TARGET_PLACE = -14
    ;; The last column to write: a word.
    TARGET_RIGHT = -10
    ;; The last line to write: a word.
    TARGET_BOTTOM = -8
    ;; The words between the first and the last of a line, or -1. <CopyWords> has one less here: a word.
    MIDDLE_WORDS = -6
    ;; What leads from the end of a line to the next, in the target: a word.
    TARGET_SKIP = -4
    ;; The same in the source: a word.
    SOURCE_SKIP = -2
.endenum

;; The entries of the routines from <Logic0> on, as distances from the address in <LogicRoutines>.
.enum LogicRoutine
    ;; The entry that takes only what is in the pattern in D7. Each of the entries has one like it two bytes before.
    PATTERNED = -2
    ;; The entry for a whole word.
    MIDDLE = 0
    ;; The entry for a line's first word.
    FIRST = 8
    ;; The entry for a line's last word.
    LAST = $16
.endenum

;; What <BlitText> works with, as distances from A4.
.enum TextJob
    ;; What the character's thickness still adds to its width: a word.
    THICKNESS = -46
    ;; The column of the character on the screen: a word.
    SCREEN_X = -44
    ;; Its line: a word.
    SCREEN_Y = -42
    ;; Not 0 when a part of the character is outside of the rectangle to draw in: a word.
    IS_CUT = -40
    ;; The lines that are cut off, at the top and at the bottom together: a word.
    CUT_LINES = -38
    ;; The columns that are cut off, at both sides together: a word.
    CUT_COLUMNS = -36
    ;; The lines that are cut off at the top: a word.
    CUT_TOP = -34
    ;; The columns that are cut off at the left: a word.
    CUT_LEFT = -32
    ;; The height after scaling: a word.
    SCALED_HEIGHT = -30
    ;; The width after scaling: a word.
    SCALED_WIDTH = -28
    ;; <ScaleSum> for the next character: a word.
    NEXT_SCALE_SUM = -26
    ;; How to draw, as <WriteMode>: a word.
    MODE = -24
    ;; The bytes from <EffectBuffer>'s address to the buffer that is free: a word.
    BUFFER = -22
    ;; Where <SkewText> goes on, as a distance from <SkewNarrow>: a word.
    SKEW_ROUTINE = -20
    ;; The inverted pattern for slanted text, or 0: a word.
    SKEW_MASK = -18
    ;; The inverted pattern for light text, or 0: a word.
    LIGHT_MASK = -16
    ;; The background's color: a word.
    BACK_COLOR = -14
    ;; The text's color: a word.
    FRONT_COLOR = -12
    ;; The planes to draw in: a word.
    PLANES = -10
    ;; The character's lines: a word.
    LINES = -8
    ;; The bytes from a word of the last plane back to the first's: a word.
    PLANES_BACK = -6
    ;; The bytes from a line to the next, where the character goes: a word.
    TARGET_BYTES = -4
    ;; The bytes from a line to the next, where it comes from: a word.
    SOURCE_BYTES = -2
.endenum

;; What <DrawText> works with, as distances from A5. Its routines are kept as distances from <DrawOneWord>.
.enum PlainTextJob
    ;; <ScaleSum> for the next character: a word.
    NEXT_SCALE_SUM = -84
    ;; 1 when the height and the width have changed places: a word.
    IS_ON_ITS_SIDE = -82
    ;; The height after scaling: a word.
    SCALED_HEIGHT = -80
    ;; The width after scaling: a word.
    SCALED_WIDTH = -78
    ;; The bytes from a word to the next of the same plane: a word.
    TARGET_STEP = -76
    ;; The planes that are left: a word.
    PLANES = -74
    ;; The background's color: a word.
    BACK_COLOR = -72
    ;; The text's color: a word.
    FRONT_COLOR = -70
    ;; What thick text carries over into the next word: a word.
    THICK_REST = -68
    ;; The pattern for slanted text: a word.
    SKEW_MASK = -66
    ;; The pattern for light text: a word.
    LIGHT_MASK = -64
    ;; What thick text is wider by: a word.
    THICKNESS = -62
    ;; The routine after <LightenMiddle>: a word.
    MIDDLE_AFTER_LIGHT = -60
    ;; The routine after <ThickenMiddle>: a word.
    MIDDLE_AFTER_THICK = -58
    ;; The routine for a word between the first and the last: a word.
    MIDDLE_ROUTINE = -56
    ;; The routine after <LightenEdge>: a word.
    EDGE_AFTER_LIGHT = -54
    ;; The routine after <ThickenEdge>: a word.
    EDGE_AFTER_THICK = -52
    ;; The routine after <SkewFirst>: a word.
    FIRST_AFTER_SKEW = -50
    ;; The routine after <LightenFirst>: a word.
    FIRST_AFTER_LIGHT = -48
    ;; The routine after <ThickenFirst>: a word.
    FIRST_AFTER_THICK = -46
    ;; The routine for the first and the last word of a line that <DrawWordsLeft> or <DrawWordsRight> draws: a word.
    EDGE_ROUTINE = -44
    ;; The routine for the first word of a line that <DrawOneWord> or <DrawTwoWords> draws: a word.
    FIRST_ROUTINE = -42
    ;; The routine for the second of two words: a word.
    SECOND_ROUTINE = -40
    ;; The routine that draws the lines: a word.
    LINE_ROUTINE = -38
    ;; How far the character moves to the right, or with bit 15 set to the left: a word.
    SHIFT = -36
    ;; The bits of a word that come from the source's word before: a word.
    SHIFT_MASK = -34
    ;; The bits of the first word that the character covers: a word.
    FIRST_MASK = -32
    ;; The bits of the last word that the character covers: a word.
    LAST_MASK = -30
    ;; The bits of a word up to the place <PlainTextJob::THICKNESS> columns before the end, where the character ended
    ;; before it became thicker, unless it goes straight to the screen in a font whose characters are all equally wide:
    ;; a word.
    THICK_MASK = -28
    ;; The words of a line up to the one that <PlainTextJob::THICK_MASK> is for, and one more, as the first counts
    ;; twice: a byte.
    LINE_WORDS = -26
    ;; How many of them are left: a byte.
    WORDS_LEFT = -25
    ;; The words between the first and the last: a word.
    MIDDLE_WORDS = -24
    ;; The column in the first word that is written: a word.
    TARGET_BIT = -22
    ;; The column in the first word that is read: a word.
    SOURCE_BIT = -20
    ;; The character's lines: a word.
    LINES = -18
    ;; The character's columns: a word.
    COLUMNS = -16
    ;; The bytes from a line to the next, where the character goes: a word.
    TARGET_BYTES = -14
    ;; The bytes from a line to the next, where it comes from: a word.
    SOURCE_BYTES = -12
    ;; The address of the picture that the character comes from: a long.
    SOURCE = -6
    ;; The bytes from <EffectBuffer>'s address to the buffer that is free: a word.
    BUFFER = -2
.endenum

;; How the VDI combines what it draws with the screen, as <WriteMode> has it. The program's numbers are one higher.
.enum WriteModes
    ;; The pattern's set bits get the color, and the others the background.
    REPLACE = 0
    ;; The pattern's set bits get the color, and the others stay.
    TRANSPARENT = 1
    ;; The pattern's set bits are inverted.
    INVERT = 2
    ;; The pattern's clear bits get the color, and the others stay.
    REVERSE_TRANSPARENT = 3
.endenum

;; The 16 ways to combine the bits of a source and a target, by the blitter's numbers, which the VDI uses too.
.enum LogicRules
    ;; 0.
    CLEAR = 0
    ;; Source and target.
    AND = 1
    ;; Source and inverted target.
    AND_INVERTED_TARGET = 2
    ;; The source.
    COPY = 3
    ;; Inverted source and target.
    ERASE = 4
    ;; The target.
    KEEP = 5
    ;; Source or target, not both.
    XOR = 6
    ;; Source or target.
    OR = 7
    ;; Neither of the two.
    NOR = 8
    ;; Both or neither.
    EQUAL = 9
    ;; The inverted target.
    INVERT = $A
    ;; Source or inverted target.
    OR_INVERTED_TARGET = $B
    ;; The inverted source.
    COPY_INVERTED = $C
    ;; Inverted source or target.
    OR_INVERTED = $D
    ;; Not both.
    NAND = $E
    ;; 1.
    SET = $F
.endenum

;; The numbers of <TextFlags>'s bits.
.enum TextFlag
    ;; The text cursor blinks.
    BLINKS = 0
    ;; The text cursor is on the screen now.
    IS_DRAWN = 1
    ;; A character after the last column goes to the next row.
    WRAPS = 3
    ;; Characters have the color and the background exchanged.
    IS_REVERSED = 4
    ;; ESC j has kept the text cursor's place.
    HAS_SAVED = 5
.endenum

;; Where the place of a text is across it.
.enum TextAlign
    ;; At its left end.
    LEFT = 0
    ;; In its middle.
    CENTER = 1
    ;; At its right end.
    RIGHT = 2
.endenum

;; How an input device answers.
.enum InputMode
    ;; It waits for an answer.
    REQUEST = 0
    ;; It answers with what is there.
    SAMPLE = 1
.endenum

;; The numbers of the bits in <TextEffects>.
.enum TextEffect
    ;; Thick.
    THICK = 0
    ;; Light.
    LIGHT = 1
    ;; Slanted.
    SKEWED = 2
    ;; Underlined.
    UNDERLINED = 3
    ;; Outlined.
    OUTLINED = 4
.endenum

;; The numbers of the bits in <FontHeader::FLAGS>'s low byte.
.enum FontFlag
    ;; The font to start with.
    IS_DEFAULT = 0
    ;; <FontHeader::OFFSETS> has a table.
    HAS_OFFSETS = 1
    ;; The words of the picture have their high byte first.
    IS_MOTOROLA = 2
    ;; All characters are equally wide.
    IS_MONOSPACED = 3
.endenum

;; What <Workstation::FILL_KIND> says to fill with.
.enum FillKind
    ;; The background.
    HOLLOW = 0
    ;; The color.
    SOLID = 1
    ;; One of 24 patterns.
    PATTERN = 2
    ;; One of 12 hatchings.
    HATCH = 3
    ;; The program's own pattern.
    OWN = 4
.endenum

;; How lines start and end. <Workstation::LINE_START> and <Workstation::LINE_END> have these, and the ends of wide lines
;; are round whenever they end in anything but <LineEnd::SQUARE>.
.enum LineEnd
    ;; At the point.
    SQUARE = 0
    ;; With an arrow, whose point is the place.
    ARROW = 1
    ;; Round.
    ROUND = 2
.endenum

;; The words that `vro_cpyfm` and `vrt_cpyfm` are given.
.enum CopyChoice
    ;; How to combine the source and the target, or how to draw: a word.
    RULE = 0
    ;; `vrt_cpyfm`: the color for the pixels that are set: a word.
    FRONT_COLOR = 2
    ;; `vrt_cpyfm`: the color for the others: a word.
    BACK_COLOR = 4
    ;; The size.
    SIZE = 6
.endenum

;; The points that they are given.
.enum CopyCorners
    ;; The first column to copy: a word.
    SOURCE_LEFT = 0
    ;; The first line to copy: a word.
    SOURCE_TOP = 2
    ;; The last column to copy: a word.
    SOURCE_RIGHT = 4
    ;; The last line to copy: a word.
    SOURCE_BOTTOM = 6
    ;; The first column to write: a word.
    TARGET_LEFT = 8
    ;; The first line to write: a word.
    TARGET_TOP = $A
    ;; The last column to write: a word.
    TARGET_RIGHT = $C
    ;; The last line to write: a word.
    TARGET_BOTTOM = $E
    ;; The size.
    SIZE = $10
.endenum
