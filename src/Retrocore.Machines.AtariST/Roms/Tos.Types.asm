; retrocore: style=strict
;; TOS: THE LAYOUTS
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
    .if TOS_VERSION >= $206
    ;; What each command that moves the head gets besides its step rate: a byte. `FDC_NO_SPIN_UP` has the commands not
    ;; wait for the motor.
    COMMAND_BITS = 0
    ;; The track that the drive's head is on, or <TRACK_UNKNOWN>: a word.
    TRACK = 2
    ;; The disk's density, as `FloppyDensity` has it: a word.
    DENSITY = 4
    ;; The drive's step rate, in the floppy controller's code: a word.
    STEP_RATE = 6
    ;; The size.
    SIZE = 8
    .elseif TOS_VERSION >= $200
    ;; The track that the drive's head is on, or <TRACK_UNKNOWN>: a word.
    TRACK = 0
    ;; The disk's density, as `FloppyDensity` has it: a word.
    DENSITY = 2
    ;; The drive's step rate, in the floppy controller's code: a word.
    STEP_RATE = 4
    ;; The size.
    SIZE = 6
    .else
    ;; The track that the drive's head is on, or <TRACK_UNKNOWN>: a word.
    TRACK = 0
    ;; The drive's step rate, in the floppy controller's code: a word.
    STEP_RATE = 2
    ;; The size.
    SIZE = 4
    .endif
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
    ;; Bit 0 is set for a table with 16 bits for a cluster; from TOS 2.06 on, `BPB_ONE_TABLE` for a disk with one table.
    ;; A word.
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
    .if TOS_VERSION >= $206
    ;; The disk's second serial number, <BootSector::VOLUME_SERIAL>: four bytes.
    VOLUME_SERIAL = $1F
    ;; The size.
    SIZE = $24
    .else
    ;; The size.
    SIZE = $20
    .endif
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
    .if TOS_VERSION >= $200
    ;; The speed, as `Rsconf` has it: a byte, or in TOS 2.05 a word.
    SPEED = $22
    .if TOS_VERSION >= $206
    ;; For the serial controller's ports, the bits of a received byte that count: a byte.
    DATA_MASK = $23
    .endif
    ;; The size.
    SIZE = $24

    ;; For the serial controller's ports, `Rsconf`'s control byte in place of <RECEIVER_STATUS>: a byte.
    CONTROL = RECEIVER_STATUS
    ;; For the serial controller's ports, what its register `SCC_SENDER` has in place of <SENDER_STATUS>: a byte.
    SENDER_CONTROL = SENDER_STATUS
    .else
    ;; The size.
    SIZE = $22
    .endif
.endenum

.if TOS_VERSION >= $200
;; The BIOS's routines for a serial device, in `SerialDevices` and for `Bconmap`.
.enum BiosDevice
    ;; The routine for `Bconstat`: a long.
    INPUT_STATUS = 0
    ;; The routine for `Bconin`: a long.
    INPUT = 4
    ;; The routine for `Bcostat`: a long.
    OUTPUT_STATUS = 8
    ;; The routine for `Bconout`: a long.
    OUTPUT = $C
    ;; The routine for `Rsconf`: a long.
    SETTINGS = $10
    ;; The queue that `Iorec` returns: a long.
    QUEUE = $14
    ;; The size.
    SIZE = $18
.endenum

;; A device's routines among the system's variables from <xconstat> on, as distances from its long there.
.enum DeviceVectors
    ;; In <xconstat>.
    INPUT_STATUS = 0
    ;; In <xconin>.
    INPUT = xconin - xconstat
    ;; In <xcostat>.
    OUTPUT_STATUS = xcostat - xconstat
    ;; In <xconout>.
    OUTPUT = xconout - xconstat
.endenum
.endif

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
    .if TOS_VERSION < $104
    ;; The attributes that may match: a byte.
    WANTED = $C
    ;; Where the search is: the next entry's place in the directory, a long.
    PLACE = $D
    ;; The <Directory>: a long.
    DIRECTORY = $11
    .else
    ;; Where the search is: the next entry's place in the directory for a root directory, and else 0, with the drive in
    ;; the low four bits. A long.
    PLACE = $C
    ;; The next entry's place in its cluster: a word.
    CLUSTER_BYTE = $10
    ;; The directory's cluster in hand, which isn't set for a root directory: a word.
    CLUSTER = $12
    ;; The attributes that may match: a byte.
    WANTED = $14
    .endif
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
    ;; The file allocation tables: a byte.
    TABLES = $10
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
    ;; A second serial number, which newer systems give a disk: four bytes. Only TOS 2.06 looks at it.
    VOLUME_SERIAL = $27
    ;; The size.
    SIZE = $200
.endenum

;; The start of a program's file.
.enum ProgramHeader
    ;; <PROGRAM_MAGIC>: a word.
    MAGIC = 0
    ;; The size of the code: a long.
    CODE_BYTES = 2
    ;; The size of the data: a long.
    DATA_BYTES = 6
    ;; The size of the memory to clear after them: a long.
    CLEARED_BYTES = $A
    ;; The size of the symbols, which come after the data in the file: a long.
    SYMBOL_BYTES = $E
    ;; The program's flags: a long. With bit 0 set, only the memory of <ProgramHeader::CLEARED_BYTES> is cleared, and
    ;; not all that is free.
    FLAGS = $16
    ;; Not 0 when no list of addresses follows: a word.
    HAS_NO_LIST = $1A
    ;; The size.
    SIZE = $1C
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
    ;; The flags from its file's header (<ProgramHeader::FLAGS>), from TOS 1.62 on: a long.
    FLAGS = $28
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
    ;; A byte that <Execute> gives a program with the drive from TOS 1.62 on. Nothing else uses it.
    BEFORE_DRIVE = $36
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
    ;; In bank 1, the hour of the alarm: two digits.
    ALARM_HOUR = 9
    ;; In bank 1, the day of the week of the alarm: one digit.
    ALARM_WEEKDAY = $D
    ;; In bank 1, the day of the month of the alarm: two digits.
    ALARM_DAY = $F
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

.if TOS_VERSION >= $104
;; How much longer the start of a <Disk> is than up to TOS 1.02: bytes.
DISK_GROWTH = 2
.else
;; How much longer the start of a <Disk> is than up to TOS 1.02: not at all.
DISK_GROWTH = 0
.endif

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
    .if TOS_VERSION < $104
    ;; The sectors of a table: a word.
    TABLE_SECTORS = 8
    .else
    ;; The first sector of the second table: a word.
    SECOND_TABLE = 8
    ;; The sectors of a table: a word.
    TABLE_SECTORS = $A
    .endif
    ;; The sectors of a cluster: a word.
    CLUSTER_SECTORS = $A + DISK_GROWTH
    ;; The bytes of a cluster: a word.
    CLUSTER_BYTES = $C + DISK_GROWTH
    ;; The bytes of a sector: a word.
    SECTOR_BYTES = $E + DISK_GROWTH
    ;; The number of clusters: a word.
    CLUSTERS = $10 + DISK_GROWTH
    ;; The logarithm of <Disk::CLUSTER_SECTORS>: a word.
    CLUSTER_SECTORS_SHIFT = $12 + DISK_GROWTH
    ;; The mask for a sector's number in its cluster: a word.
    CLUSTER_SECTORS_MASK = $14 + DISK_GROWTH
    ;; The logarithm of <Disk::SECTOR_BYTES>: a word.
    SECTOR_SHIFT = $16 + DISK_GROWTH
    ;; The mask for a byte's place in its sector: a word.
    SECTOR_MASK = $18 + DISK_GROWTH
    ;; The logarithm of <Disk::CLUSTER_BYTES>: a word.
    CLUSTER_SHIFT = $1A + DISK_GROWTH
    ;; The table as a file: a long.
    TABLE = $1C + DISK_GROWTH
    .if TOS_VERSION >= $206
    ;; `BPB_ONE_TABLE` when the disk has no second table, or 0: a word.
    HAS_ONE_TABLE = $22
    .endif
    ;; The root directory: a long.
    ROOT = $24 + DISK_GROWTH
    ;; 1 when the table has 16 bits for a cluster, and 0 for 12: a word.
    HAS_WORDS = $28 + DISK_GROWTH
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
    .if TOS_VERSION < $104
    ;; How far the search for the directories in it has come: a long.
    SEARCHED = $30
    .endif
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
    SIZE = $18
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

;; What `BlitText` works with, as distances from A4.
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
    ;; Where `SkewText` goes on, as a distance from `SkewNarrow`: a word.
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
    ;; The text cursor isn't hidden. Only TOS 1.00 uses this one and <TextFlag::IS_BUSY>.
    IS_SHOWN = 2
    ;; A character after the last column goes to the next row.
    WRAPS = 3
    ;; Characters have the color and the background exchanged.
    IS_REVERSED = 4
    ;; ESC j has kept the text cursor's place.
    HAS_SAVED = 5
    ;; The text cursor is being inverted, so that <BlinkCursor> must leave it alone.
    IS_BUSY = 6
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

;; A rectangle of pixels.
.enum Rectangle
    ;; The first column: a word.
    X = 0
    ;; The first line: a word.
    Y = 2
    ;; The width: a word.
    WIDTH = 4
    ;; The height: a word.
    HEIGHT = 6
    ;; The size.
    SIZE = 8
.endenum

;; A piece of a dialog, a menu or a window: an object of the AES. A tree of them is an array whose first object, the
;; root, contains the others. Objects name each other by their numbers in the array, and -1 stands for none.
.enum ScreenObject
    ;; The next object in the one that contains it, and for the last of them, that one: a word.
    ;; Also: ob_next (COMPENDIUM92)
    NEXT = 0
    ;; The first of the objects that it contains: a word.
    ;; Also: ob_head (COMPENDIUM92)
    FIRST = 2
    ;; The last of the objects that it contains: a word.
    ;; Also: ob_tail (COMPENDIUM92)
    LAST = 4
    ;; What it is, <ObjectKind>, in the low byte. The high byte is free for programs: a word.
    ;; Also: ob_type (COMPENDIUM92)
    KIND = 6
    ;; How it can be used, <ObjectFlag>: a word.
    ;; Also: ob_flags (COMPENDIUM92)
    FLAGS = 8
    ;; How it looks, <ObjectState>: a word.
    ;; Also: ob_state (COMPENDIUM92)
    STATE = $A
    ;; Its colors and its border, or an address, depending on the kind: a long.
    ;; Also: ob_spec (COMPENDIUM92)
    DETAILS = $C
    ;; Its place from the left of the object that contains it: a word.
    ;; Also: ob_x (COMPENDIUM92)
    X = $10
    ;; Its place from the top of the object that contains it: a word.
    ;; Also: ob_y (COMPENDIUM92)
    Y = $12
    ;; Its width: a word.
    ;; Also: ob_width (COMPENDIUM92)
    WIDTH = $14
    ;; Its height: a word.
    ;; Also: ob_height (COMPENDIUM92)
    HEIGHT = $16
    ;; The size.
    SIZE = $18
.endenum

;; What <ScreenObject::KIND>'s low byte says.
.enum ObjectKind
    ;; A box.
    ;; Also: G_BOX (COMPENDIUM92)
    BOX = $14
    ;; Text with a font and a color: an <EditedText>.
    ;; Also: G_TEXT (COMPENDIUM92)
    TEXT = $15
    ;; The same in a box.
    ;; Also: G_BOXTEXT (COMPENDIUM92)
    BOXED_TEXT = $16
    ;; A picture of one plane, a <PictureDetails>.
    ;; Also: G_IMAGE (COMPENDIUM92)
    PICTURE = $17
    ;; What a routine of the program draws, an <OwnDrawing>.
    ;; Also: G_USERDEF (COMPENDIUM92)
    OWN_DRAWING = $18
    ;; A box that isn't filled.
    ;; Also: G_IBOX (COMPENDIUM92)
    FRAME = $19
    ;; Text in a box, to be clicked.
    ;; Also: G_BUTTON (COMPENDIUM92)
    BUTTON = $1A
    ;; A character in a box.
    ;; Also: G_BOXCHAR (COMPENDIUM92)
    BOXED_LETTER = $1B
    ;; Text.
    ;; Also: G_STRING (COMPENDIUM92)
    LABEL = $1C
    ;; Text with places that can be typed in: an <EditedText>.
    ;; Also: G_FTEXT (COMPENDIUM92)
    FORM_TEXT = $1D
    ;; The same in a box.
    ;; Also: G_FBOXTEXT (COMPENDIUM92)
    BOXED_FORM_TEXT = $1E
    ;; A picture with its mask and a name: an <IconDetails>.
    ;; Also: G_ICON (COMPENDIUM92)
    ICON = $1F
    ;; The title of a menu.
    ;; Also: G_TITLE (COMPENDIUM92)
    TITLE = $20
.endenum

;; The bits of <ScreenObject::FLAGS>.
.enum ObjectFlag
    ;; A click selects it.
    ;; Also: SELECTABLE (COMPENDIUM92)
    SELECTABLE = 1
    ;; The key Return stands for a click on it.
    ;; Also: DEFAULT (COMPENDIUM92)
    IS_DEFAULT = 2
    ;; A click on it ends the dialog.
    ;; Also: EXIT (COMPENDIUM92)
    ENDS_DIALOG = 4
    ;; Its text can be typed in.
    ;; Also: EDITABLE (COMPENDIUM92)
    EDITABLE = 8
    ;; Selecting it takes the selection from the others in the same object.
    ;; Also: RBUTTON (COMPENDIUM92)
    ONE_OF_GROUP = $10
    ;; It is the last object of its tree.
    ;; Also: LASTOB (COMPENDIUM92)
    IS_LAST = $20
    ;; Pressing the button on it ends the dialog.
    ;; Also: TOUCHEXIT (COMPENDIUM92)
    ENDS_ON_PRESS = $40
    ;; It isn't drawn or found, nor what it contains.
    ;; Also: HIDETREE (COMPENDIUM92)
    HIDDEN = $80
    ;; <ScreenObject::DETAILS> isn't what the object needs, but the address of it.
    ;; Also: INDIRECT (COMPENDIUM92)
    INDIRECT_DETAILS = $100
.endenum

;; The bits of <ScreenObject::STATE>.
.enum ObjectState
    ;; It is selected, and its colors are inverted.
    ;; Also: SELECTED (COMPENDIUM92)
    SELECTED = 1
    ;; It has a cross over it.
    ;; Also: CROSSED (COMPENDIUM92)
    CROSSED = 2
    ;; It has a check mark.
    ;; Also: CHECKED (COMPENDIUM92)
    CHECKED = 4
    ;; It is pale and can't be selected.
    ;; Also: DISABLED (COMPENDIUM92)
    DISABLED = 8
    ;; It has a second frame.
    ;; Also: OUTLINED (COMPENDIUM92)
    OUTLINED = $10
    ;; It has a shadow.
    ;; Also: SHADOWED (COMPENDIUM92)
    SHADOWED = $20
    ;; For an icon: its mask isn't drawn while the background is white.
    WITHOUT_MASK = $40
.endenum

;; A text that can be typed in: the AES's TEDINFO.
.enum EditedText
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
    FONT = $C
    ;; Where the text is in its box: 0 at the left, 1 at the right, 2 in the middle. A word.
    ;; Also: te_just (COMPENDIUM92)
    ALIGN = $10
    ;; The colors and the pattern: a word.
    ;; Also: te_color (COMPENDIUM92)
    COLOR = $12
    ;; How thick the border is, to the inside, or to the outside when it is below 0: a word.
    ;; Also: te_thickness (COMPENDIUM92)
    BORDER = $16
    ;; The bytes of the text with its 0: a word.
    ;; Also: te_txtlen (COMPENDIUM92)
    TEXT_BYTES = $18
    ;; The bytes of the template with its 0: a word.
    ;; Also: te_tmplen (COMPENDIUM92)
    TEMPLATE_BYTES = $1A
    ;; The size.
    SIZE = $1C
.endenum

;; The start of a resource file: the distances of its parts from its start, and how many there are of each. All are
;; words.
.enum ResourceHeader
    ;; The version.
    VERSION = 0
    ;; The objects.
    OBJECTS = 2
    ;; The <EditedText> records.
    TEXTS = 4
    ;; The <IconDetails> records.
    ICONS = 6
    ;; The <PictureDetails> records.
    PICTURES = 8
    ;; The table of the free texts' addresses.
    TEXT_PLACES = $A
    ;; The characters of the texts.
    LETTERS = $C
    ;; The words of the pictures.
    PICTURE_DATA = $E
    ;; The table of the free pictures' addresses.
    PICTURE_PLACES = $10
    ;; The table of the trees' addresses.
    TREES = $12
    ;; How many objects there are.
    OBJECT_COUNT = $14
    ;; How many trees.
    TREE_COUNT = $16
    ;; How many <EditedText> records.
    TEXT_COUNT = $18
    ;; How many <IconDetails> records.
    ICON_COUNT = $1A
    ;; How many <PictureDetails> records.
    PICTURE_COUNT = $1C
    ;; How many free texts.
    TEXT_PLACE_COUNT = $1E
    ;; How many free pictures.
    PICTURE_PLACE_COUNT = $20
    ;; The size of all.
    BYTES = $22
    ;; The size.
    SIZE = $24
.endenum

;; An icon: the AES's ICONBLK.
.enum IconDetails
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
    LETTER = $C
    ;; The column of the character: a word.
    ;; Also: ib_xchar (COMPENDIUM92)
    LETTER_X = $E
    ;; The line of the character: a word.
    ;; Also: ib_ychar (COMPENDIUM92)
    LETTER_Y = $10
    ;; Where the picture is in the object.
    ;; Also: ib_xicon (COMPENDIUM92)
    AREA = $12
    ;; Where the name is in the object.
    ;; Also: ib_xtext (COMPENDIUM92)
    LABEL_AREA = $1A
    ;; The size.
    SIZE = $22
.endenum

;; A picture of one plane: the AES's BITBLK.
.enum PictureDetails
    ;; The address of its words: a long.
    ;; Also: bi_pdata (COMPENDIUM92)
    DATA = 0
    ;; The bytes of a line: a word.
    ;; Also: bi_wb (COMPENDIUM92)
    WIDTH_BYTES = 4
    ;; The number of its lines: a word.
    ;; Also: bi_hl (COMPENDIUM92)
    HEIGHT = 6
    ;; The first column to draw: a word.
    ;; Also: bi_x (COMPENDIUM92)
    X = 8
    ;; The first line to draw: a word.
    ;; Also: bi_y (COMPENDIUM92)
    Y = $A
    ;; Its color: a word.
    ;; Also: bi_color (COMPENDIUM92)
    COLOR = $C
    ;; The size.
    SIZE = $E
.endenum

;; An object that a routine draws: the AES's USERBLK.
.enum OwnDrawing
    ;; The routine's address: a long.
    ;; Also: ub_code (COMPENDIUM92)
    ROUTINE = 0
    ;; What the routine is given in <DrawingRequest::ARGUMENT>: a long.
    ;; Also: ub_parm (COMPENDIUM92)
    ARGUMENT = 4
    ;; The size.
    SIZE = 8
.endenum

;; What the routine of an <OwnDrawing> is given: the AES's PARMBLK.
.enum DrawingRequest
    ;; The address of the tree: a long.
    ;; Also: pb_tree (COMPENDIUM92)
    TREE = 0
    ;; The object's number: a word.
    ;; Also: pb_obj (COMPENDIUM92)
    OBJECT = 4
    ;; Its state before, <ObjectState>: a word.
    ;; Also: pb_prevstate (COMPENDIUM92)
    OLD_STATE = 6
    ;; Its state from now on. When the two are the same, all of it is to be drawn: a word.
    ;; Also: pb_currstate (COMPENDIUM92)
    NEW_STATE = 8
    ;; Where it is on the screen.
    ;; Also: pb_x (COMPENDIUM92)
    AREA = $A
    ;; What may be drawn in.
    ;; Also: pb_xc (COMPENDIUM92)
    CLIP = $12
    ;; <OwnDrawing::ARGUMENT>: a long.
    ;; Also: pb_parm (COMPENDIUM92)
    ARGUMENT = $1A
    ;; The size.
    SIZE = $1E
.endenum

;; What a program gives the AES for a call: the addresses of six arrays.
.enum GemArguments
    ;; The address of the <GemControl>: a long.
    CONTROL = 0
    ;; The address of the program's <GlobalArray>: a long.
    GLOBAL = 4
    ;; The address of the arguments that are words: a long.
    WORDS = 8
    ;; The address for the answers, words: a long.
    ANSWERS = $C
    ;; The address of the arguments that are addresses, longs: a long.
    ADDRESSES = $10
    ;; The address for an answer that is an address: a long.
    ANSWERED_ADDRESSES = $14
    ;; The size.
    SIZE = $18
.endenum

;; Which function of the AES is called, and the sizes of its arrays.
.enum GemControl
    ;; The function's number: a word.
    FUNCTION = 0
    ;; The number of the arguments that are words: a word.
    WORD_COUNT = 2
    ;; The number of the answers that are words: a word.
    ANSWER_COUNT = 4
    ;; The number of the arguments that are addresses: a word.
    ADDRESS_COUNT = 6
    ;; The number of the answers that are addresses: a word.
    ANSWERED_ADDRESS_COUNT = 8
    ;; The size.
    SIZE = $A
.endenum

;; What the AES tells each program when it starts, and what it keeps there.
.enum GlobalArray
    ;; The AES's version: a word.
    ;; Also: ap_version (COMPENDIUM92)
    VERSION = 0
    ;; How many programs can run at a time: a word.
    ;; Also: ap_count (COMPENDIUM92)
    PROGRAMS = 2
    ;; The program's number: a word.
    ;; Also: ap_id (COMPENDIUM92)
    ID = 4
    ;; The address of the resource's table of trees: a long.
    ;; Also: ap_ptree (COMPENDIUM92)
    TREES = $A
    ;; The address of the program's resource: a long.
    RESOURCE = $E
    ;; The resource's size: a word.
    RESOURCE_BYTES = $12
    ;; The screen's planes: a word.
    PLANES = $14
    ;; The address of <GemData>: a long.
    MEMORY = $16
    ;; A copy of <IconDrives>: a word.
    ICON_DRIVES = $1A
    ;; A copy of <NoDrives>: a word.
    NO_DRIVES = $1C
    ;; The size.
    SIZE = $1E
.endenum

;; A message to a program about its windows and menus.
.enum GemMessage
    ;; What it is about, <GemMessageKind>: a word.
    KIND = 0
    ;; The number of the program that sent it: a word.
    SENDER = 2
    ;; The bytes that follow these 16: a word.
    MORE_BYTES = 4
    ;; The window, or for a menu the title's object: a word.
    WINDOW = 6
    ;; Four words that depend on the kind, the rectangle for some.
    WORDS = 8
    ;; The size.
    SIZE = $10
.endenum

;; The messages' numbers.
.enum GemMessageKind
    ;; A choice from a menu: the object of the title and that of the choice.
    ;; Also: MN_SELECTED (COMPENDIUM92)
    MENU_CHOSEN = $A
    ;; A part of a window has to be drawn: its rectangle.
    ;; Also: WM_REDRAW (COMPENDIUM92)
    REDRAW = $14
    ;; A window below another was clicked.
    ;; Also: WM_TOPPED (COMPENDIUM92)
    TO_TOP = $15
    ;; A window's closing box was clicked.
    ;; Also: WM_CLOSED (COMPENDIUM92)
    CLOSE = $16
    ;; A window's full box was clicked.
    ;; Also: WM_FULLED (COMPENDIUM92)
    FULL_SIZE = $17
    ;; A scroll bar's arrow or its page was clicked: <ScrollStep>.
    ;; Also: WM_ARROWED (COMPENDIUM92)
    STEP = $18
    ;; The horizontal slider was moved: its place, 0 to 1000.
    ;; Also: WM_HSLID (COMPENDIUM92)
    SLIDE_ACROSS = $19
    ;; The vertical slider was moved: its place, 0 to 1000.
    ;; Also: WM_VSLID (COMPENDIUM92)
    SLIDE_DOWN = $1A
    ;; A window's size box was dragged: its new rectangle.
    ;; Also: WM_SIZED (COMPENDIUM92)
    SIZE = $1B
    ;; A window's title was dragged: its new rectangle.
    ;; Also: WM_MOVED (COMPENDIUM92)
    MOVE = $1C
    ;; An accessory's line of the menu was chosen: the title, and the line's number among theirs.
    ;; Also: AC_OPEN (COMPENDIUM92)
    OPEN_ACCESSORY = $28
    ;; The main program ends: the line's number.
    ;; Also: AC_CLOSE (COMPENDIUM92)
    CLOSE_ACCESSORY = $29
.endenum

;; What a window has at its borders: the bits of <WindowRecord::PARTS>.
.enum WindowPart
    ;; The line with its title.
    ;; Also: NAME (COMPENDIUM92)
    TITLE = 1
    ;; The box that closes it.
    ;; Also: CLOSER (COMPENDIUM92)
    CLOSE_BOX = 2
    ;; The box that makes it large.
    ;; Also: FULLER (COMPENDIUM92)
    FULL_BOX = 4
    ;; It can be moved by its title.
    ;; Also: MOVER (COMPENDIUM92)
    MOVES = 8
    ;; The information line.
    INFO = $10
    ;; The box that changes its size.
    ;; Also: SIZER (COMPENDIUM92)
    SIZE_BOX = $20
    ;; The arrow up.
    ;; Also: UPARROW (COMPENDIUM92)
    UP_ARROW = $40
    ;; The arrow down.
    ;; Also: DNARROW (COMPENDIUM92)
    DOWN_ARROW = $80
    ;; The vertical slider.
    ;; Also: VSLIDE (COMPENDIUM92)
    SLIDER_Y = $100
    ;; The arrow to the left.
    ;; Also: LFARROW (COMPENDIUM92)
    LEFT_ARROW = $200
    ;; The arrow to the right.
    ;; Also: RTARROW (COMPENDIUM92)
    RIGHT_ARROW = $400
    ;; The horizontal slider.
    ;; Also: HSLIDE (COMPENDIUM92)
    SLIDER_X = $800
.endenum

;; The objects of <BorderObjects>, the tree that a window's borders are drawn and found with.
.enum WindowObject
    ;; The whole window.
    WHOLE = 0
    ;; The line at the top with the title and two boxes.
    TITLE_LINE = 1
    ;; The box that closes the window.
    CLOSE_BOX = 2
    ;; The title.
    TITLE = 3
    ;; The box that makes the window large.
    FULL_BOX = 4
    ;; The information line.
    INFO = 5
    ;; What is under these lines.
    INSIDE = 6
    ;; The part that the program draws in.
    WORK_AREA = 7
    ;; The box in the corner that changes the size.
    SIZE_BOX = 8
    ;; The bar at the right.
    BAR_Y = 9
    ;; Its arrow up.
    UP_ARROW = $A
    ;; Its arrow down.
    DOWN_ARROW = $B
    ;; What its slider moves in.
    TRACK_Y = $C
    ;; Its slider.
    SLIDER_Y = $D
    ;; The bar at the bottom.
    BAR_X = $E
    ;; Its arrow to the left.
    LEFT_ARROW = $F
    ;; Its arrow to the right.
    RIGHT_ARROW = $10
    ;; What its slider moves in.
    TRACK_X = $11
    ;; Its slider.
    SLIDER_X = $12
.endenum

;; Which of a window's rectangles <GetWindowPlace> tells.
.enum WindowPlace
    ;; <WindowRecord::FULL_AREA>.
    FULL = 0
    ;; Where it is, which is in <WindowObjects>.
    NOW = 1
    ;; <WindowRecord::AREA_BEFORE>.
    BEFORE = 2
    ;; <WindowRecord::WORK_AREA>.
    WORK = 3
    ;; Where it is, with 2 pixels more at the right and at the bottom for its shadow, unless it has no size.
    WITH_SHADOW = 4
.endenum

;; What `wind_get` tells and `wind_set` sets.
.enum WindowField
    ;; The title's text: its address.
    ;; Also: WF_NAME (COMPENDIUM92)
    NAME = 2
    ;; The information line's text: its address.
    ;; Also: WF_INFO (COMPENDIUM92)
    INFO = 3
    ;; The rectangle that the program draws in.
    ;; Also: WF_WORKXYWH (COMPENDIUM92)
    WORK_AREA = 4
    ;; The whole window's rectangle.
    ;; Also: WF_CURRXYWH (COMPENDIUM92)
    AREA = 5
    ;; The rectangle before the last change.
    ;; Also: WF_PREVXYWH (COMPENDIUM92)
    AREA_BEFORE = 6
    ;; The largest rectangle.
    ;; Also: WF_FULLXYWH (COMPENDIUM92)
    FULL_AREA = 7
    ;; The horizontal slider's place, 0 to 1000.
    ;; Also: WF_HSLIDE (COMPENDIUM92)
    SLIDER_X = 8
    ;; The vertical slider's place, 0 to 1000.
    ;; Also: WF_VSLIDE (COMPENDIUM92)
    SLIDER_Y = 9
    ;; The window on top.
    ;; Also: WF_TOP (COMPENDIUM92)
    TOP = $A
    ;; The first of the rectangles that make up the visible part.
    ;; Also: WF_FIRSTXYWH (COMPENDIUM92)
    FIRST_VISIBLE = $B
    ;; The next of them, whose width and height are 0 after the last one.
    ;; Also: WF_NEXTXYWH (COMPENDIUM92)
    NEXT_VISIBLE = $C
    ;; Not in Atari's documents. Setting it for another window than 0 stops the drawing of all windows, and for window 0
    ;; it starts again and draws a rectangle of the screen.
    STOP = $D
    ;; The tree that is drawn behind the windows, and its first object.
    ;; Also: WF_NEWDESK (COMPENDIUM92)
    DESKTOP = $E
    ;; The horizontal slider's size, 0 to 1000.
    ;; Also: WF_HSLSIZE (COMPENDIUM92)
    SLIDER_WIDTH = $F
    ;; The vertical slider's size, 0 to 1000.
    ;; Also: WF_VSLSIZE (COMPENDIUM92)
    SLIDER_HEIGHT = $10
    ;; The address and the size of the memory for what is under the menus.
    ;; Also: WF_SCREEN (COMPENDIUM92)
    MENU_MEMORY = $11
    ;; Colors of a part of a window, from TOS 2.05 on: the part, <WindowObject>, and its colors while the window is on
    ;; top and while it isn't.
    ;; Also: WF_COLOR (COMPENDIUM92)
    COLORS = $12
    ;; The same for the windows that are made later.
    ;; Also: WF_DCOLOR (COMPENDIUM92)
    NEW_COLORS = $13
.endenum

;; What <GemMessageKind::STEP> asks for.
.enum ScrollStep
    ;; A page up.
    PAGE_UP = 0
    ;; A page down.
    PAGE_DOWN = 1
    ;; A row up.
    ROW_UP = 2
    ;; A row down.
    ROW_DOWN = 3
    ;; A page to the left.
    PAGE_LEFT = 4
    ;; A page to the right.
    PAGE_RIGHT = 5
    ;; A column to the left.
    COLUMN_LEFT = 6
    ;; A column to the right.
    COLUMN_RIGHT = 7
.endenum

;; The bits of what `evnt_multi` waits for.
.enum GemEvent
    ;; A key.
    ;; Also: MU_KEYBD (COMPENDIUM92)
    KEY = 1
    ;; The mouse's button.
    ;; Also: MU_BUTTON (COMPENDIUM92)
    BUTTON = 2
    ;; The mouse goes into a rectangle, or out of it.
    ;; Also: MU_M1 (COMPENDIUM92)
    PLACE_1 = 4
    ;; The same for a second rectangle.
    ;; Also: MU_M2 (COMPENDIUM92)
    PLACE_2 = 8
    ;; A message.
    ;; Also: MU_MESAG (COMPENDIUM92)
    MESSAGE = $10
    ;; A time.
    ;; Also: MU_TIMER (COMPENDIUM92)
    TIMER = $20
.endenum

;; What only one process may use at a time.
.enum LockRecord
    ;; How often its owner has it: a word.
    COUNT = 0
    ;; The owner's <ProcessRecord>, or 0: a long.
    OWNER = 2
    ;; The first <EventBlock> of those that wait for it: a long.
    WAITING = 6
    ;; The size.
    SIZE = $A
.endenum

.if TOS_VERSION >= $206
;; How much longer a <ProcessRecord> is than up to TOS 2.05: bytes.
PROCESS_GROWTH = $5E
.else
;; How much longer a <ProcessRecord> is than up to TOS 2.05: not at all.
PROCESS_GROWTH = 0
.endif

.if TOS_VERSION >= $200
;; Bit 0 of <ProcessRecord::STATE>: the process can run.
PROCESS_CAN_RUN = 1

;; Bit 1 of <ProcessRecord::STATE>: the process waits for an event.
PROCESS_WAITS = 2

;; Bit 2 of <ProcessRecord::STATE>: a <GemMessageKind::CLOSE_ACCESSORY> has come and the process hasn't run since, or
;; the process is an accessory that has just been started.
PROCESS_MUST_CLOSE = 4

;; Bit 3 of <ProcessRecord::STATE>: the process has been chosen to run after bit 2 was set, which is clear again.
PROCESS_CLOSES = 8

;; <ProcessRecord::STATE> of a process in `PausedList`.
PROCESS_PAUSES = $10
.endif

;; A program that the AES runs beside others: the main program with the Desktop, the screen manager, or an accessory.
.enum ProcessRecord
    ;; The next in the list that the process is in: a long.
    NEXT = 0
    ;; The address of its <ProcessContext>: a long.
    CONTEXT = 8
    ;; Its name, 8 characters with spaces behind.
    NAME = $C
    ;; The address of its <ProcessInput>: a long.
    INPUT = $14
    ;; The address of its base page, or for the screen manager that of its routine: a long.
    START = $18
    ;; Its number: a word.
    ID = $1C
    ;; 0 when it can run, 1 when it waits: a word. From TOS 2.05 on it has bits, and `PROCESS_CAN_RUN`, 1, is the first.
    STATE = $1E
    ;; The bits of its event blocks that are in use: a word.
    USED_EVENTS = $20
    ;; The bits that it waits for: a word.
    AWAITED_EVENTS = $22
    ;; The bits that have come: a word.
    HAPPENED_EVENTS = $24
    .if TOS_VERSION >= $206
    ;; 1 when <ProcessRecord::STEP> has a message that the process hasn't taken yet: a word.
    HAS_STEP = $26
    ;; The message of a held scroll arrow, a <GemMessage>, which doesn't go through the queue.
    STEP = $28
    ;; The shape of the mouse pointer that `graf_mouse` keeps for it: 37 words.
    MOUSE_SHAPE = $3A
    .endif
    ;; Its first <EventBlock>: a long.
    EVENTS = $26 + PROCESS_GROWTH
    ;; The event blocks that wait to read from its queue: a long.
    READERS = $2A + PROCESS_GROWTH
    ;; The event blocks that wait to write to its queue: a long.
    WRITERS = $2E + PROCESS_GROWTH
    ;; The address of <ProcessRecord::QUEUE>: a long.
    QUEUE_ADDRESS = $32 + PROCESS_GROWTH
    ;; How many bytes wait in the queue: a word.
    QUEUE_BYTES = $36 + PROCESS_GROWTH
    ;; The messages for it, 128 bytes.
    QUEUE = $38 + PROCESS_GROWTH
    ;; The size.
    SIZE = $B8 + PROCESS_GROWTH
.endenum

;; Where a process's registers and stack are while another runs.
.enum ProcessContext
    ;; 1 while the process is in a call of the AES, and from its start until its first call ends: a word.
    IS_CALLING = 0
    ;; D0 to D7 and A0 to A5, 14 longs.
    REGISTERS = 2
    ;; A0 among them: a long.
    KEPT_A0 = $22
    ;; A6: a long.
    KEPT_A6 = $3A
    ;; Its supervisor stack: a long.
    STACK = $3E
    ;; Its user stack: a long.
    USER_STACK = $42
    ;; Its supervisor stack at the call: a long.
    CALL_STACK = $46
    ;; The size.
    SIZE = $4A
.endenum

;; What waits for a process from the keyboard and the mouse.
.enum ProcessInput
    ;; The first <EventBlock> that waits for a key: a long.
    KEY_EVENTS = 2
    ;; The first that waits for the mouse to come somewhere: a long.
    MOVE_EVENTS = 6
    ;; The first that waits for the mouse's button: a long.
    BUTTON_EVENTS = $A
    ;; The keys that nobody has asked for yet, 8 words.
    KEYS = $E
    ;; Which of them is the next to be taken: a word.
    KEYS_OUT = $1E
    ;; Where the next one goes: a word.
    KEYS_IN = $20
    ;; How many there are: a word.
    KEY_COUNT = $22
    ;; The size.
    SIZE = $24
.endenum

;; Something that a process waits for.
.enum EventBlock
    ;; The next of the same process, or the next free one: a long.
    NEXT_OF_PROCESS = 0
    ;; The next in the list for this kind of event: a long.
    NEXT = 4
    ;; The one before. For the first one it is the address of the list's start less <LinkDistance>, so that its
    ;; <EventBlock::NEXT> is that start: a long.
    BEFORE = 8
    ;; The <ProcessRecord>: a long.
    PROCESS = $C
    ;; What it waits for, depending on the kind: a long.
    WAITS_FOR = $10
    ;; The bits of <EventFlag>: a word.
    FLAGS = $14
    ;; Its bit in <ProcessRecord::USED_EVENTS> and the two behind it: a word.
    MASK = $16
    ;; What the event brought, and before that, for the mouse's place, the rectangle's width and height: a long.
    ANSWER = $18
    ;; The size.
    SIZE = $1C
.endenum

;; What <EventKind::READ> and <EventKind::WRITE> take: a process's queue, and the bytes.
.enum QueueRequest
    ;; The process's number: a word.
    PROCESS = 0
    ;; How many bytes: a word.
    BYTES = 2
    ;; Where they go, or come from: a long.
    ADDRESS = 4
    ;; The size.
    SIZE = 8
.endenum

;; What <StartEvent> can wait for.
.enum EventKind
    ;; Bytes from a process's queue. The argument is the address of a <QueueRequest>.
    READ = 1
    ;; Room in a process's queue, in the same way.
    WRITE = 2
    ;; Time. The argument is a number of the timer's interrupts.
    TIME = 3
    ;; A <LockRecord>, which is the argument.
    LOCK = 4
    ;; A key.
    KEY = 5
    ;; The mouse. The argument is the address of a word, 0 to wait until it is in a rectangle and 1 until it isn't, and
    ;; of the rectangle behind it.
    PLACE = 6
    ;; The mouse's buttons. The argument is what <MatchButtons> takes.
    BUTTON = 7
.endenum

;; The bits of <EventBlock::FLAGS>.
.enum EventFlag
    ;; Set for an event of a queue while its bytes are copied.
    IS_MOVED = 1
    ;; It has happened, and its block is in <FinishedEvents>.
    HAS_HAPPENED = 2
    ;; It waits for a time.
    IS_TIME = 4
    ;; It waits until the mouse isn't in the rectangle.
    UNTIL_LEFT = 8
.endenum

;; One of the rectangles that make up the visible part of a window.
.enum VisiblePiece
    ;; The next of the same window, or the next free one: a long.
    NEXT = 0
    ;; Where it is.
    AREA = 4
    ;; The size.
    SIZE = $C
.endenum

;; A routine that an interrupt wants to be run when the AES comes to it.
.enum PendingCall
    ;; The routine's address: a long.
    ROUTINE = 0
    ;; Its argument: a long.
    ARGUMENT = 4
    ;; The size.
    SIZE = 8
.endenum

.if TOS_VERSION >= $200
;; How much longer a <WindowRecord> is than up to TOS 1.62: bytes.
WINDOW_GROWTH = $4C
.else
;; How much longer a <WindowRecord> is than up to TOS 1.62: not at all.
WINDOW_GROWTH = 0
.endif

;; What the AES keeps of a window.
.enum WindowRecord
    ;; Bit 0 is set when it exists, and bit 1 when a higher window covers some of it: a word.
    FLAGS = 0
    ;; The <ProcessRecord> that it belongs to: a long.
    PROCESS = 2
    ;; Its title, borders and boxes: a word.
    PARTS = 6
    ;; The address of its title: a long.
    NAME = 8
    ;; The address of its information line: a long.
    INFO = $C
    ;; Its largest rectangle.
    FULL_AREA = $10
    ;; The part that its program draws in.
    WORK_AREA = $18
    ;; Where it was before the last change.
    AREA_BEFORE = $20
    ;; The horizontal slider's place: a word.
    SLIDER_X = $28
    ;; The vertical slider's place: a word.
    SLIDER_Y = $2A
    ;; The horizontal slider's size: a word.
    SLIDER_WIDTH = $2C
    ;; The vertical slider's size: a word.
    SLIDER_HEIGHT = $2E
    .if TOS_VERSION >= $200
    ;; The colors of the 19 objects of the border while the window is on top, a word for each.
    TOP_COLORS = $30
    ;; Their colors while it isn't.
    LOW_COLORS = $56
    .endif
    ;; The first <VisiblePiece>: a long.
    VISIBLE = $30 + WINDOW_GROWTH
    ;; The next that `wind_get` gives: a long.
    NEXT_VISIBLE = $34 + WINDOW_GROWTH
    ;; The size.
    SIZE = $38 + WINDOW_GROWTH
.endenum

;; The AES's own memory, <GemData>.
.enum GemMemory
    ;; The <ProcessContext> of the main program, with its stack, $74A bytes.
    MAIN_CONTEXT = 0
    ;; That of the screen manager, $4FA bytes.
    SCREEN_CONTEXT = $74A
    ;; That of a third process, $5C2 bytes.
    THIRD_CONTEXT = $C44
    ;; The first three <ProcessRecord> records. The third is the first accessory's, and those of further ones are with
    ;; their other memory.
    PROCESSES = $1206
    ;; Their <ProcessInput> records.
    INPUTS = $142E + 3 * PROCESS_GROWTH
    ;; The first of the <EventBlock> records.
    EVENTS = $149A + 3 * PROCESS_GROWTH
    ;; The queue of the calls that wait.
    CALLS = $163E + 3 * PROCESS_GROWTH
    ;; The records for the windows' visible parts.
    PIECES = $173E + 3 * PROCESS_GROWTH
    ;; The text that is in the text field that is typed in, 81 bytes.
    FIELD_TEXT = $1AFE + 3 * PROCESS_GROWTH
    ;; Its template, 81 bytes.
    FIELD_TEMPLATE = $1B4F + 3 * PROCESS_GROWTH
    ;; What says which characters each place takes, 81 bytes.
    FIELD_ALLOWED = $1BA0 + 3 * PROCESS_GROWTH
    ;; The text in its template, as it is drawn, 81 bytes.
    FIELD_LINE = $1BF1 + 3 * PROCESS_GROWTH
    ;; What `Fsfirst` finds for the AES, a <FileMatch>, or the copy of one of the AES's own texts that <FindSystemText>
    ;; makes: 256 bytes.
    SEARCH = $1C42 + 3 * PROCESS_GROWTH
    ;; The text of an alert into which <FormatText> has put values.
    ALERT_TEXT = $1D42 + 3 * PROCESS_GROWTH
    ;; The clipboard's directory, for `scrp_read` and `scrp_write`.
    SCRAP_PATH = $1E42 + 3 * PROCESS_GROWTH
    ;; The path of a file that is looked for, 128 bytes, or up to TOS 1.02 82.
    SEARCH_PATH = $1EE6 + 3 * PROCESS_GROWTH
    ;; The AES's own <GlobalArray>.
    .if TOS_VERSION < $104
    ARRAYS = $1F38
    .else
    ARRAYS = $1F66 + 3 * PROCESS_GROWTH
    .endif
    ;; The path of the program to run, 128 bytes.
    .if TOS_VERSION < $104
    PROGRAM = $1F56
    .else
    PROGRAM = $2004 + 3 * PROCESS_GROWTH
    .endif
    ;; The text of DESKTOP.INF, 4,192 bytes, or up to TOS 1.02 2,048.
    .if TOS_VERSION < $104
    DESKTOP_TEXT = $1FD6
    .else
    DESKTOP_TEXT = $2084 + 3 * PROCESS_GROWTH
    .endif
    ;; The command line for the program, 128 bytes.
    .if TOS_VERSION < $104
    COMMAND = $27D6
    .else
    COMMAND = $30E4 + 3 * PROCESS_GROWTH
    .endif
    ;; The windows.
    .if TOS_VERSION < $104
    WINDOWS = $2856
    .else
    WINDOWS = $3164 + 3 * PROCESS_GROWTH
    .endif
.endenum

.if TOS_VERSION < $200
;; A drive or another thing with an icon on the desktop, or a rule for some files' icons and how they are opened: a line
;; of DESKTOP.INF.
.enum InstalledItem
    ;; The next: a long.
    NEXT = 0
    ;; <ItemFlag>: a word.
    FLAGS = 4
    ;; What it is, <ItemKind>: a word.
    KIND = 6
    ;; Its object among <DesktopData::ITEMS>, or 0 or -1 when it has none: a word.
    ITEM = 8
    ;; The address of the icon's name, or of the pattern that a program's name has: a long.
    NAME = $A
    ;; The address of the pattern that the names of the files have, with which the program is opened: a long.
    DOCUMENT = $E
    ;; The number of its icon, <IconNumber>, or -1: a word.
    ICON = $12
    ;; That of its files, or -1: a word.
    DOCUMENT_ICON = $14
    ;; The drive's letter, or 0: a word.
    LETTER = $16
    ;; Where its icon is: a word.
    X = $18
    ;; Where its icon is: a word.
    Y = $1A
    ;; The size.
    SIZE = $1C
.endenum

;; The bits of <InstalledItem::FLAGS>.
.enum ItemFlag
    ;; The program is one for GEM, with the screen in graphics.
    USES_GEM = 1
    ;; Set together with <ItemFlag::USES_GEM>. Only this one is looked at when a program is started.
    IS_GEM_PROGRAM = 2
    ;; It has an icon on the desktop.
    ON_DESKTOP = 4
    ;; The Desktop asks for the command line first.
    TAKES_PARAMETERS = 8
    ;; The command line is one that is kept as it is. Only TOS 1.00 sets it, for a cartridge's program.
    KEEPS_COMMAND = $10
.endenum

;; What <InstalledItem::KIND> says.
.enum ItemKind
    ;; A program, or a file.
    PROGRAM = 0
    ;; A folder.
    FOLDER = 1
    ;; A drive.
    DRIVE = 2
    ;; The trash can.
    TRASH = 3
    ;; The cartridge.
    CARTRIDGE = 4
.endenum

;; The Desktop's icons.
.enum IconNumber
    ;; A drive.
    DRIVE = 0
    ;; A folder.
    FOLDER = 1
    ;; The trash can.
    TRASH = 2
    ;; A program.
    PROGRAM = 3
    ;; Another file.
    FILE = 4
.endenum

;; A file or a folder in a window.
.enum ListedFile
    ;; The next: a long.
    NEXT = 0
    ;; In the record with number n of the block, the address of the nth record, while they are sorted: a long.
    BY_NUMBER = 4
    ;; The bytes from here to the name are those of <FileMatch>: the attributes, a byte.
    ATTRIBUTES = 9
    ;; The time of the last change: a word.
    TIME = $A
    ;; The date of the last change: a word.
    DATE = $C
    ;; The file's size: a long.
    BYTES = $E
    ;; Its name, up to 12 characters and a 0.
    NAME = $12
    ;; Its object among <DesktopData::ITEMS>, or -1 when it isn't on the screen: a word.
    ITEM = $20
    ;; The <InstalledItem> whose pattern its name has: a long.
    KIND = $22
    ;; Not 0 when it is that of <InstalledItem::NAME>, and 0 for <InstalledItem::DOCUMENT>: a word.
    IS_PROGRAM = $26
    ;; The size.
    SIZE = $28
.endenum

;; A directory that a window shows, or that something is copied from.
.enum FolderRecord
    ;; The next: a long.
    NEXT = 0
    ;; Set to 0 and not used: a word.
    FLAGS = 4
    ;; Which files to list, as `Fsfirst` takes it: a word.
    ATTRIBUTES = 6
    ;; Its path with the pattern for the files, up to 121 characters and a 0.
    PATH = 8
    ;; The first <ListedFile>, and the address of the block that all are in: a long.
    FILES = $82
    ;; The number of its files and folders: a word.
    FILE_COUNT = $86
    ;; What they take together: a long.
    BYTES = $88
    ;; The size.
    SIZE = $8C
.endenum

;; What the Desktop keeps of a window.
.enum DesktopWindow
    ;; Set to 0 and not used: a word.
    FLAGS = 4
    ;; The window's number for the AES, or 0 when the record is free: a word.
    WINDOW = 6
    ;; The object on the desktop that it was opened from, or 0: a word.
    ITEM = 8
    ;; The object that contains its icons, 2 to 5: a word.
    ROOT = $A
    ;; The first column that is shown: a word.
    COLUMN = $C
    ;; The first row that is shown: a word.
    ROW = $E
    ;; How many columns are shown: a word.
    COLUMNS_SHOWN = $10
    ;; How many rows are shown: a word.
    ROWS_SHOWN = $12
    ;; How many columns there are: a word.
    COLUMNS = $14
    ;; How many rows there are: a word.
    ROWS = $16
    ;; The <FolderRecord> that it shows: a long.
    FOLDER = $18
    ;; Its title: a space, the path without the pattern, and a space. For the cartridge it is the text at
    ;; <DesktopData::CARTRIDGE_NAME>, or before TOS 1.04 at `CartridgeName`.
    TITLE = $1C
    ;; Its information line.
    INFO = $95
    .if TOS_VERSION >= $104
    ;; Where it is on the screen.
    AREA = $E6
    ;; The size.
    SIZE = $EE
    .else
    ;; The size.
    SIZE = $E6
    .endif
.endenum

;; Where a window is, for DESKTOP.INF.
.enum SavedWindow
    ;; Where it is on the screen.
    AREA = 0
    ;; <DesktopWindow::COLUMN>: a word.
    COLUMN = 8
    ;; <DesktopWindow::ROW>: a word.
    ROW = $A
    ;; <DesktopWindow::ITEM>: a word.
    ITEM = $C
    ;; The path that it shows, or an empty text for no window.
    PATH = $E
    ;; The size.
    SIZE = $88
.endenum

.if TOS_VERSION < $104
.include "Tos.EarlyDesktopTypes.asm"
.else
;; What the Desktop works with. <DesktopState> has its address.
.enum DesktopData
    ;; The memory for the files that are being listed, or 0: a long.
    FILES = 0
    ;; The records for directories.
    FOLDERS = 4
    ;; The first of those that aren't used: a long.
    FREE_FOLDER = $2C0
    ;; The first of those that are used: a long.
    USED_FOLDER = $2C4
    ;; What `Fsfirst` has found for a window.
    FOUND = $2C8
    ;; The address of <DesktopData::FOUND>: a long.
    FOUND_ADDRESS = $348
    ;; How many windows are open: a word.
    WINDOW_COUNT = $34C
    ;; The icon of each of the <DesktopData::ITEMS>.
    ICONS = $34E
    ;; The number of each one's icon, <IconNumber>: 260 words.
    ICON_NUMBERS = $25D6
    ;; In place of the icons, the files' lines of text, which `DrawFileText` draws.
    TEXT_LINES = $27DE
    ;; How many points the outline of a file has in a window: a word.
    OUTLINE_POINTS = $2FFE
    ;; The address of these points: a long.
    OUTLINE = $3000
    ;; 0 when the windows show icons, and 1 when they show text: a word.
    SHOWS_TEXT = $3004
    ;; The width of a file in a window: a word.
    FILE_WIDTH = $3006
    ;; The height of a file in a window: a word.
    FILE_HEIGHT = $3008
    ;; What is free to the left of it: a word.
    FILE_GAP_X = $300A
    ;; What is free above it: a word.
    FILE_GAP_Y = $300C
    ;; The width of a column in a window: a word.
    COLUMN_WIDTH = $300E
    ;; The height of a row in a window: a word.
    ROW_HEIGHT = $3010
    ;; How many columns fit into the largest window: a word.
    COLUMNS_ACROSS = $3012
    ;; How the files are sorted, <SortOrder>: a word.
    SORT_ORDER = $3014
    ;; The path of the file that is copied, moved or deleted, 128 bytes.
    SOURCE_PATH = $3016
    ;; The path that it goes to, 128 bytes.
    TARGET_PATH = $3096
    ;; The memory that files are copied through: a long.
    COPY_BUFFER = $3116
    ;; The size of this memory: a long.
    COPY_BYTES = $311A
    ;; What `Fsfirst` keeps for each depth of directories.
    SEARCHES = $311E
    ;; How many files are counted, or left: a long.
    FILE_COUNT = $32AA
    ;; How many folders are counted, or left: a long.
    FOLDER_COUNT = $32AE
    ;; The bytes of the files that are counted: a long.
    BYTE_COUNT = $32B2
    ;; A path or a line of text, 128 bytes.
    TEXT = $32B6
    ;; The places of the dragged icons, two words for each, on the screen, and while the mouse moves them as distances
    ;; from the corner of the area around them: 60 of them.
    DRAGGED = $3336
    ;; The message that has come.
    MESSAGE = $3426
    ;; The address of <DesktopData::MESSAGE>: a long.
    MESSAGE_ADDRESS = $3436
    ;; The desktop: the screen without the menu bar.
    AREA = $343A
    ;; The part of the largest window that shows files.
    FULL_AREA = $3442
    ;; The program to start, 128 bytes.
    PROGRAM = $344A
    ;; The address of <DesktopData::PROGRAM>: a long.
    PROGRAM_ADDRESS = $34CA
    ;; The command line for it: the number of its characters, and then these, 128 bytes.
    COMMAND = $34CE
    ;; The address of <DesktopData::COMMAND>: a long.
    COMMAND_ADDRESS = $354E
    ;; The address of a text of the resource, or of <DesktopBuffer> when it is filled in: a long.
    MESSAGE_TEXT = $3552
    ;; The addresses of the dialogs, <DesktopDialog>: the menu, a long, and those that follow.
    MENU_TREE = $3556
    ;; <DesktopDialog::FILE>.
    FILE_TREE = $355A
    ;; <DesktopDialog::DISK>.
    DISK_TREE = $355E
    ;; <DesktopDialog::ABOUT>.
    ABOUT_TREE = $3562
    ;; <DesktopDialog::OPEN>.
    OPEN_TREE = $3566
    ;; <DesktopDialog::INSTALL_DRIVE>.
    DRIVE_TREE = $356A
    ;; <DesktopDialog::INSTALL_PROGRAM>.
    PROGRAM_TREE = $356E
    ;; <DesktopDialog::COPY>.
    COPY_TREE = $3572
    ;; <DesktopDialog::CONFLICT>.
    CONFLICT_TREE = $3576
    ;; <DesktopDialog::NEW_FOLDER>.
    FOLDER_TREE = $357A
    ;; <DesktopDialog::PREFERENCES>.
    PREFERENCES_TREE = $357E
    ;; <DesktopDialog::FORMAT>.
    FORMAT_TREE = $3582
    ;; <DesktopDialog::ICONS>.
    ICONS_TREE = $3586
    ;; <DesktopDialog::PRINT>.
    PRINT_TREE = $358A
    ;; The room for two more, which the resource doesn't have.
    NO_TREES = $358E
    ;; The object that contains the selected icons: 1 for the desktop, 2 to 5 for a window. A word.
    ROOT = $3596
    ;; The AES's number of the window with the selected icons, or 0 for the desktop: a word.
    WINDOW = $3598
    ;; The window that was clicked last or came to the top, or 0 for the desktop: a word.
    CLICKED_WINDOW = $359A
    ;; The menu's object with the check mark, <MenuItem::ICONS> or <MenuItem::TEXT>: a word.
    VIEW_CHOICE = $359C
    ;; The menu's object with the check mark, <MenuItem::BY_NAME> to <MenuItem::BY_KIND>: a word.
    SORT_CHOICE = $359E
    ;; Not 0 to ask before files are copied: a word.
    ASKS_TO_COPY = $35A0
    ;; Not 0 to ask before files are deleted: a word.
    ASKS_TO_DELETE = $35A2
    ;; Not 0 when the menu's `Blitter` is checked: a word.
    USES_BLITTER = $35A4
    ;; Not 0 to write over a file of the same name without asking: a word.
    OVERWRITES = $35A6
    .if TOS_VERSION >= $162
    ;; A word that is kept in <DesktopData::SAVED_UNUSED_SETTING> with the settings, but which nothing else uses.
    UNUSED_SETTING = $35A8
    .endif
    ;; The address of the title of the cartridge's window: a long.
    CARTRIDGE_NAME = $35A8 + NEW_SETTING_BYTES
    ;; The distance between the desktop's icons: a word.
    GRID_WIDTH = $35AC + NEW_SETTING_BYTES
    ;; The distance between their rows: a word.
    GRID_HEIGHT = $35AE + NEW_SETTING_BYTES
    ;; The number of points of <DesktopData::ICON_OUTLINE>, 9: a word.
    ICON_OUTLINE_POINTS = $35B0 + NEW_SETTING_BYTES
    ;; The number of points of <DesktopData::TEXT_OUTLINE>, 5: a word.
    TEXT_OUTLINE_POINTS = $35B2 + NEW_SETTING_BYTES
    ;; The outline of an icon that is dragged, 9 points of two words each.
    ICON_OUTLINE = $35B4 + NEW_SETTING_BYTES
    ;; The outline of a line of text that is dragged, 5 points.
    TEXT_OUTLINE = $35D8 + NEW_SETTING_BYTES
    ;; The width of an icon with its name: a word.
    ICON_WIDTH = $35FC + NEW_SETTING_BYTES
    ;; The height of an icon with its name: a word.
    ICON_HEIGHT = $35FE + NEW_SETTING_BYTES
    ;; The text of DESKTOP.INF, 4,192 bytes. When it is written, it starts with 128 bytes for other programs.
    SETTINGS = $3600 + NEW_SETTING_BYTES
    ;; Its length: a word.
    SETTINGS_BYTES = $4660 + NEW_SETTING_BYTES
    ;; The names and patterns of the <DesktopData::INSTALLED>: 121 characters and 6 for each.
    NAMES = $4662 + NEW_SETTING_BYTES
    ;; The address of <DesktopData::NAMES>, set and not used: a long.
    NAMES_ADDRESS = $56C2 + NEW_SETTING_BYTES
    ;; The records for icons and programs.
    INSTALLED = $56C6 + NEW_SETTING_BYTES
    ;; The first of those that aren't used: a long.
    FREE_INSTALLED = $5A46 + NEW_SETTING_BYTES
    ;; The first of those that are used: a long.
    FIRST_INSTALLED = $5A4A + NEW_SETTING_BYTES
    ;; The icons, by <IconNumber>, with which a click is compared.
    PICTURES = $5A4E + NEW_SETTING_BYTES
    ;; The icons, of which each item gets a copy.
    FILE_PICTURES = $5B1A + NEW_SETTING_BYTES
    ;; The settings that go into DESKTOP.INF: the order, <SortOrder>, a word.
    SAVED_SORT = $5BFE + NEW_SETTING_BYTES
    ;; <DesktopData::SHOWS_TEXT>: a word.
    SAVED_VIEW = $5C00 + NEW_SETTING_BYTES
    ;; <DesktopData::ASKS_TO_COPY>: a word.
    SAVED_ASKS_TO_COPY = $5C02 + NEW_SETTING_BYTES
    ;; <DesktopData::ASKS_TO_DELETE>: a word.
    SAVED_ASKS_TO_DELETE = $5C04 + NEW_SETTING_BYTES
    ;; <DesktopData::USES_BLITTER>: a word.
    SAVED_BLITTER = $5C06 + NEW_SETTING_BYTES
    ;; <NextResolution>, up to TOS 1.06 less 1: a word.
    SAVED_RESOLUTION = $5C08 + NEW_SETTING_BYTES
    ;; <DesktopData::OVERWRITES>: a word.
    SAVED_OVERWRITES = $5C0A + NEW_SETTING_BYTES
    .if TOS_VERSION >= $162
    ;; <DesktopData::UNUSED_SETTING>: a word.
    SAVED_UNUSED_SETTING = $5C0E
    .endif
    ;; The windows, from the lowest to the top.
    SAVED_WINDOWS = $5C0C + 2 * NEW_SETTING_BYTES
    ;; The address of <DesktopData::ITEMS>: a long.
    ITEMS_ADDRESS = $5E2C + 2 * NEW_SETTING_BYTES
    ;; The number of files as text: room for 3 digits and a 0.
    FILES_TEXT = $5E30 + 2 * NEW_SETTING_BYTES
    ;; The number of folders as text, 12 bytes.
    FOLDERS_TEXT = $5E34 + 2 * NEW_SETTING_BYTES
    ;; Not 0 when the dialog about two files of the same name has been shown: a word.
    SHOWED_CONFLICT = $5E40 + 2 * NEW_SETTING_BYTES
    ;; Not 0 when a dialog shows what is being done: a word.
    SHOWS_PROGRESS = $5E42 + 2 * NEW_SETTING_BYTES
    ;; The name of a file that is printed, 26 bytes.
    PRINTED_NAME = $5E44 + 2 * NEW_SETTING_BYTES
    ;; The name that was typed in for a copy, 13 bytes.
    NEW_NAME = $5E5E + 2 * NEW_SETTING_BYTES
    ;; A name with its point, 29 bytes.
    PLAIN_NAME = $5E6B + 2 * NEW_SETTING_BYTES
    ;; What is on the desktop and in the windows, as a tree: the root, the desktop, four windows, and 254 icons or lines
    ;; of text.
    ITEMS = $5E88 + 2 * NEW_SETTING_BYTES
    ;; The program that is started with the system: `0`, `0` or `1` for one that uses GEM, a space, and its path. The
    ;; first byte is 0 for none.
    AUTO_START = $76E8 + 2 * NEW_SETTING_BYTES
    ;; How many of the files' records are used: a word.
    LISTED = $7768 + 2 * NEW_SETTING_BYTES
    ;; How many there is memory for: a word.
    MOST_LISTED = $776A + 2 * NEW_SETTING_BYTES
    ;; The size.
    SIZE = $776C + 2 * NEW_SETTING_BYTES
.endenum
.endif

;; What <DesktopData::SORT_ORDER> says.
.enum SortOrder
    ;; By their names.
    BY_NAME = 0
    ;; By the date and time, the latest first.
    BY_DATE = 1
    ;; By their size, the largest first.
    BY_SIZE = 2
    ;; By what follows the point in their names.
    BY_KIND = 3
.endenum

.if TOS_VERSION >= $104
;; The texts of the Desktop's resource. Those from <DesktopText::DOCUMENT> on are alerts. <DesktopText::ERASES_DISK>,
;; <DesktopText::COPIES_DISK> and <DesktopText::DISK_SPACE> get their values first.
.enum DesktopText
    ;; A window's information line, with the bytes and the number of its files.
    WINDOW_INFO = 0
    ;; `-More-`, after a page of text.
    MORE = 1
    ;; `-End of file-`.
    END_OF_FILE = 2
    ;; The title for the cartridge's window.
    CARTRIDGE = 3
    ;; The title of <DesktopDialog::COPY> while files are copied.
    COPIES = 4
    ;; The title while files are deleted.
    DELETES = 5
    ;; The title of <DesktopDialog::FILE> for a file.
    FILE_INFO = 6
    ;; The title for a folder.
    FOLDER_INFO = 7
    ;; The title of <DesktopDialog::COPY> while files are moved.
    MOVES = 8
    ;; A file that is shown can't be read.
    READ_ERROR = 9
    ;; A file that is shown can't be opened, with its path behind.
    CANNOT_OPEN = $A
    ;; There is no memory to show a file.
    NO_MEMORY = $B
    ;; A document without a program: to show it, to print it, or neither.
    DOCUMENT = $C
    ;; Four windows are open.
    NO_WINDOW = $D
    ;; The trash can can't be opened.
    OPENS_TRASH = $E
    ;; Whether to format the disk.
    ERASES_DISK = $F
    ;; An icon was dropped on another one.
    ON_ICON = $10
    ;; A drive was dragged to the trash can.
    DISK_TO_TRASH = $11
    ;; Whether to copy a disk onto another.
    COPIES_DISK = $12
    ;; A file was dragged to the desktop.
    FILE_TO_DESKTOP = $13
    ;; The trash can was dragged into a window.
    TRASH_TO_WINDOW = $14
    ;; A folder can't be made with this name.
    BAD_FOLDER_NAME = $15
    ;; The disk is full.
    DISK_FULL = $16
    ;; The path of the folders is too long.
    TOO_DEEP = $17
    ;; Files can't be copied to or from the cartridge.
    TO_CARTRIDGE = $18
    ;; A folder would be copied into itself, or the like.
    BAD_COPY = $19
    ;; What the trash can is for.
    TRASH_INFO = $1A
    ;; There is no memory left.
    OUT_OF_MEMORY = $1B
    ;; Formatting or copying a disk has failed.
    DISK_ERROR = $1C
    ;; How many bytes a disk has after formatting.
    DISK_SPACE = $1D
    ;; The two disks have another format.
    OTHER_DISK_KIND = $1E
    ;; Whether to save DESKTOP.INF.
    SAVE_DESKTOP = $1F
    ;; Whether to print the screen.
    PRINT_SCREEN = $20
    ;; Only floppy disks can be formatted or copied.
    FLOPPY_ONLY = $21
    ;; Whether to stop copying or deleting.
    ABORT = $22
    ;; There is no record left for a drive.
    NO_MORE_ICONS = $23
    ;; There is no record left for a program.
    NO_MORE_PROGRAMS = $24
.endenum

;; The trees of the Desktop's resource.
.enum DesktopDialog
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
    PREFERENCES = $A
    ;; Formatting and copying floppy disks.
    FORMAT = $B
    ;; The icons, not a dialog.
    ICONS = $C
    ;; The file that is printed.
    PRINT = $D
.endenum

;; The objects of <DesktopDialog::MENU>. The first four are the titles, and the others the lines of the menus, but for
;; <MenuItem::OPTIONS_MENU>, which is a menu's box.
.enum MenuItem
    ;; `Desk`.
    DESK = 3
    ;; `File`.
    FILE = 4
    ;; `View`.
    VIEW = 5
    ;; `Options`.
    OPTIONS = 6
    ;; `Desktop Info`.
    DESKTOP_INFO = 9
    ;; `Open`.
    OPEN = $12
    ;; `Show Info`.
    SHOW_INFO = $13
    ;; `New Folder`.
    NEW_FOLDER = $15
    ;; `Close`.
    CLOSE = $16
    ;; `Close Window`.
    CLOSE_WINDOW = $17
    ;; `Format`.
    FORMAT = $19
    ;; `Show as Icons`.
    ICONS = $1B
    ;; `Show as Text`.
    TEXT = $1C
    ;; `Sort by Name`.
    BY_NAME = $1E
    ;; `Sort by Date`.
    BY_DATE = $1F
    ;; `Sort by Size`.
    BY_SIZE = $20
    ;; `Sort by Type`.
    BY_KIND = $21
    ;; The box with the menu `Options`.
    OPTIONS_MENU = $22
    ;; `Install Disk Drive`.
    INSTALL_DRIVE = $23
    ;; `Install Application`.
    INSTALL_PROGRAM = $24
    ;; `Set Preferences`.
    PREFERENCES = $26
    ;; `Save Desktop`.
    SAVE_DESKTOP = $27
    ;; `Print Screen`.
    PRINT_SCREEN = $28
    ;; The line above `Blitter`.
    LINE = $29
    ;; `Blitter`.
    BLITTER = $2A
.endenum

;; The objects of <DesktopDialog::FILE>.
.enum FileDialog
    ;; What it is about.
    TITLE = 1
    ;; The name.
    NAME = 2
    ;; The size.
    BYTES = 3
    ;; The date of the last change.
    DATE = 4
    ;; The time of the last change.
    TIME = 5
    ;; The number of the folders in a folder.
    FOLDERS = 6
    ;; The number of the files in a folder.
    FILES = 7
    ;; The button for a protected file.
    READ_ONLY = 8
    ;; The button for one that can be written.
    READ_WRITE = 9
    ;; The button to go on.
    OK = $B
    ;; The button to change nothing.
    CANCEL = $C
.endenum

;; The objects of <DesktopDialog::DISK>.
.enum DiskDialog
    ;; The drive's letter.
    DRIVE = 1
    ;; The disk's name.
    LABEL = 2
    ;; The number of the folders.
    FOLDERS = 3
    ;; The number of the files.
    FILES = 4
    ;; The bytes that are used.
    USED = 5
    ;; The bytes that are free.
    FREE = 6
    ;; The button to go on.
    OK = 7
.endenum

;; The objects of <DesktopDialog::ABOUT>.
.enum AboutDialog
    ;; Atari's emblem.
    EMBLEM = 4
    ;; The button to go on.
    OK = 9
.endenum

;; The objects of <DesktopDialog::OPEN>.
.enum OpenDialog
    ;; The program's name.
    NAME = 1
    ;; The command line.
    PARAMETERS = 3
    ;; The button to start the program.
    OK = 4
    ;; The button to change nothing.
    CANCEL = 5
.endenum

;; The objects of <DesktopDialog::FORMAT>.
.enum FormatDialog
    ;; The box with the drives for a copy.
    COPY_CHOICES = 2
    ;; The button to copy from drive A.
    FROM_A = 4
    ;; The button to copy from drive B.
    FROM_B = 5
    ;; The letter of the drive to copy to.
    TARGET = 6
    ;; The button to choose copying.
    COPY = 7
    ;; The box with the drives, the name and the sides for formatting.
    FORMAT_CHOICES = 9
    ;; The button for drive A.
    FORMAT_A = $B
    ;; The button for drive B.
    FORMAT_B = $C
    ;; The disk's new name.
    LABEL = $D
    ;; The button for one side.
    SINGLE = $10
    ;; The button for two sides.
    DOUBLE = $11
    ;; The button to choose formatting.
    FORMAT = $12
    ;; The bar for what is done on drive A.
    PROGRESS_A = $14
    ;; The bar for drive B.
    PROGRESS_B = $16
    ;; The button to start.
    OK = $17
    ;; The button to leave the dialog.
    CANCEL = $18
.endenum
.endif
.endif

;; What the ROM has for the AES and the Desktop: this record, and behind it the AES's resource, the Desktop's one, and
;; the text of DESKTOP.INF.
.enum RomResources
    ;; Where the Desktop's resource starts, from this record's start: a word.
    DESKTOP = 0
    ;; Where the text starts: a word.
    SETTINGS = 2
    ;; The size of all: a word.
    END = 4
.endenum

.if TOS_VERSION >= $104 && TOS_VERSION < $200
;; The objects of <DesktopDialog::INSTALL_DRIVE>.
.enum DriveDialog
    ;; The drive's letter.
    LETTER = 1
    ;; The icon's name.
    NAME = 2
    ;; The button for a new icon.
    INSTALL = 3
    ;; The button to take the icon away.
    REMOVE = 4
    ;; The button to change nothing.
    CANCEL = 5
.endenum

;; The objects of <DesktopDialog::INSTALL_PROGRAM>.
.enum ProgramDialog
    ;; The program's name.
    NAME = 2
    ;; What follows the point in its documents' names.
    DOCUMENTS = 3
    ;; The button to start it with the system.
    AUTO = 5
    ;; The button not to do so.
    NORMAL = 6
    ;; The button for a program that uses GEM.
    USES_GEM = 9
    ;; The button for one that doesn't.
    TOS = $A
    ;; The button for one that has parameters too.
    PARAMETERS = $B
    ;; The button to keep the choices.
    INSTALL = $C
    ;; The button to forget the program.
    REMOVE = $D
    ;; The button to change nothing.
    CANCEL = $E
.endenum

;; The objects of <DesktopDialog::COPY>.
.enum CopyDialog
    ;; The number of folders that are left.
    FOLDERS = 1
    ;; The number of files that are left.
    FILES = 2
    ;; The folder in hand.
    FOLDER = 3
    ;; The file in hand.
    FILE = 4
    ;; The button to start.
    OK = 5
    ;; The button not to.
    CANCEL = 6
    ;; What is done.
    TITLE = 7
.endenum

;; The objects of <DesktopDialog::CONFLICT>.
.enum ConflictDialog
    ;; The name that is there already.
    NAME = 1
    ;; The name for the copy.
    NEW_NAME = 2
    ;; The button to copy under this name, or over the file with the same one.
    COPY = 3
    ;; The button to stop.
    QUIT = 4
    ;; The button to leave this file out.
    SKIP = 5
.endenum

;; The objects of <DesktopDialog::NEW_FOLDER>.
.enum FolderDialog
    ;; The name.
    NAME = 1
    ;; The button to make the folder.
    OK = 2
    ;; The button not to.
    CANCEL = 3
.endenum

;; The objects of <DesktopDialog::PREFERENCES>.
.enum PreferencesDialog
    ;; `Yes` for a question before files are deleted.
    ASK_TO_DELETE = 4
    ;; `No`.
    DELETE_UNASKED = 5
    ;; `Yes` for a question before files are copied.
    ASK_TO_COPY = 7
    ;; `No`.
    COPY_UNASKED = 8
    ;; `Yes` for a question before a file is written over.
    ASK_TO_OVERWRITE = $A
    ;; `No`.
    OVERWRITE_UNASKED = $B
    ;; The low resolution.
    LOW = $E
    ;; The medium resolution.
    MEDIUM = $F
    ;; The high resolution.
    HIGH = $10
    ;; The button to keep the choices.
    OK = $11
    ;; The button to change nothing.
    CANCEL = $12
.endenum

;; The objects of <DesktopDialog::PRINT>.
.enum PrintDialog
    ;; The file's name.
    NAME = 1
.endenum

.endif

.if TOS_VERSION < $200
;; What `WorkOnFiles` does.
.enum FileWork
    ;; Count the files, the folders and their bytes.
    COUNT = 0
    ;; Delete them.
    DELETE = 1
    ;; Copy them.
    COPY = 2
    ;; Move them.
    MOVE = 3
.endenum
.endif

.if TOS_VERSION >= $104
;; The objects of the file selector's dialog.
.enum FileSelector
    ;; What the file is for.
    TITLE = 1
    ;; The path with the pattern, which can be typed in.
    PATH = 3
    ;; The name, which can be typed in.
    NAME = 5
    ;; The box that leads to the folder above.
    CLOSE = 7
    ;; The pattern above the list.
    PATTERN = 8
    ;; The button for drive A.
    FIRST_DRIVE = $A
    ;; The button for drive P.
    LAST_DRIVE = $19
    ;; The box with the names.
    LIST = $1A
    ;; The first of nine lines.
    FIRST_LINE = $1B
    ;; The last line.
    LAST_LINE = $23
    ;; The arrow down.
    DOWN = $25
    ;; What the slider moves in.
    TRACK = $26
    ;; The slider.
    SLIDER = $27
    ;; The arrow up.
    UP = $28
    ;; The button to take the name.
    OK = $29
    ;; The button to take none.
    CANCEL = $2A
.endenum
.else
;; The objects of the file selector's dialog.
.enum FileSelector
    ;; The path with the pattern, which can be typed in.
    PATH = 2
    ;; The name, which can be typed in.
    NAME = 3
    ;; The box that leads to the folder above.
    CLOSE = 4
    ;; The pattern above the list.
    PATTERN = 5
    ;; The box with the names.
    LIST = 6
    ;; The box with the arrows and the slider.
    BAR = 7
    ;; The arrow up.
    UP = 8
    ;; The arrow down.
    DOWN = 9
    ;; What the slider moves in.
    TRACK = $A
    ;; The slider.
    SLIDER = $B
    ;; The first of nine lines.
    FIRST_LINE = $C
    ;; The last line.
    LAST_LINE = $14
    ;; The button to take the name.
    OK = $15
    ;; The button to leave without one.
    CANCEL = $16
.endenum
.endif

;; The addresses of the arrays for a call of the VDI.
.enum ArrayAddresses
    ;; The <ControlArray>: a long.
    CONTROL = 0
    ;; The words that are given: a long.
    WORDS = 4
    ;; The points that are given: a long.
    POINTS = 8
    ;; The words that are answered: a long.
    ANSWERS = $C
    ;; The points that are answered: a long.
    ANSWERED_POINTS = $10
    ;; The size.
    SIZE = $14
.endenum
