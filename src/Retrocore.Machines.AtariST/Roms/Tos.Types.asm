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
