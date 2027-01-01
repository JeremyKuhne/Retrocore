; rom: $0000-$07FF sha256=5231e5dd0f6fb64a8ec50951269c248e00875906e391d044918e212d14b08f55
; data: $005F-$0065
; data: $006A-$00AE
; data: $010D-$012E
; data: $0134-$0185
; data: $052F-$0567
; data: $05A7-$05CB
; data: $07FE-$07FF
; runs: $04A8-$052E at $FECD
; label: $04A8 MOVE_UNDER_ROM
; label: $04B7 READ_SINGLE
; label: $04BE READ_HOST_SECTOR
; label: $04C3 READ_SECTOR
; label: $04C8 WRITE_SINGLE
; label: $04CF WRITE_HOST_SECTOR
; label: $04D4 WRITE_SECTOR
; label: $04D7 TRANSFER_SECTOR
; label: $04F4 TRANSFER_SECTOR_COUNT
; label: $0501 TRANSFER_SECTOR_READ_FIRST
; label: $0506 TRANSFER_SECTOR_READ_LAST
; label: $050D TRANSFER_SECTOR_WRITE
; label: $0512 TRANSFER_SECTOR_WRITE_FIRST
; label: $0517 TRANSFER_SECTOR_WRITE_LAST
; label: $051C TRANSFER_SECTOR_DONE
; equate: NMI_VECTOR
;; The names of the Kaypro II's monitor ROM, $0000-$07FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

SERIAL_BAUD_PORT = 0

WRITE_DIRECTORY = 1

SYSTEM_MOTORS_OFF = 6

SYSTEM_ROM = 7

TRACK_1_FIRST_RECORD = 16

CLEAR_SCREEN = 26

SYSTEM_PORT = 28

;; The ROM's entry points, which CP/M's BIOS calls.
COLD_ENTRY = $00

DISK_RESET_ENTRY = $03

VIDEO_RESET_ENTRY = $06

DEVICE_RESET_ENTRY = $09

HOME_ENTRY = $0C

SELDSK_ENTRY = $0F

SETTRK_ENTRY = $12

SETSEC_ENTRY = $15

SETDMA_ENTRY = $18

READ_ENTRY = $1B

WRITE_ENTRY = $1E

SECTRAN_ENTRY = $21

MOTOR_ON_ENTRY = $24

MOTOR_OFF_ENTRY = $27

KEYBOARD_STATUS_ENTRY = $2A

KEYBOARD_IN_ENTRY = $2D

KEYBOARD_OUT_ENTRY = $30

SERIAL_STATUS_ENTRY = $33

SERIAL_IN_ENTRY = $36

SERIAL_OUT_ENTRY = $39

PRINTER_STATUS_ENTRY = $3C

PRINTER_OUT_ENTRY = $3F

SERIAL_OUT_STATUS_ENTRY = $42

VIDEO_OUT_ENTRY = $45

DELAY_ENTRY = $48

;; Power-up and reset: sets up the devices, the screen and the disks, then boots CP/M from drive A.
COLD = $4B

;; The NMI the floppy disk controller raises while the Z80 is halted: it only ends the HALT.
NMI = $66

NMI_VECTOR = $66

;; Shows the sign-on and boots the system from drive A's first records.
SIGN_ON = $67

;; Reads the system's records from SETTRK's track, record C on, B of them, and starts it.
SIGN_ON_READ = $E0

;; Reports a disk that cannot be read, turns the motors off and stops.
BOOT_FAILED = $010A

BOOT_FAILED_STOP = $0132

;; The disk parameter headers, blocks and single-density sector translation that DISK_RESET copies to DPH_A on.
DISK_TABLES = $0134

;; Copies the transfer routines and disk tables to the top of RAM and forgets every drive's state.
DISK_RESET = $0186

DISK_TABLES_END = $0186

;; CP/M's SELDSK: selects a drive.
;; In: C = the drive, 0 for A or 1 for B
;; Out: HL = its disk parameter header, or 0 for no such drive
SELDSK = $01B4

;; CP/M's SETSEC: sets the record to read or write.
;; In: C = the record, from 0, or for a single-density disk the sector, from 1
SETSEC = $01BB

;; CP/M's SETDMA: sets where READ and WRITE move the record.
;; In: BC = the address
SETDMA = $01C7

;; CP/M's SETTRK: sets the track to read or write.
;; In: BC = the track
SETTRK = $01CC

;; CP/M's HOME: moves the selected drive's head to track 0, first forgetting the sector in the host buffer
;; unless it has a write pending.
HOME_DISK = $01D8

HOME_DISK_RESTORE = $01E9

;; CP/M's READ: reads the record SETTRK and SETSEC set to the DMA address.
;; Out: A = 0, or 1 after an error
READ = $01EC

;; CP/M's WRITE: writes the record SETTRK and SETSEC set from the DMA address.
;; In: C = WRITE_ALLOCATED, WRITE_DIRECTORY or WRITE_UNALLOCATED
;; Out: A = 0, or nonzero after an error
WRITE = $0207

;; Whether this write is the next record of an unallocated block, which needs no read.
CHKUNA = $0232

NOOVF = $026A

;; Not in an unallocated block: the host sector must be read first.
ALLOC = $0271

;; Reads or writes a record through the host buffer, reading or writing its host sector as needed.
;; Out: A = ERFLAG
RWOPER = $0279

NOMATCH = $02AE

FILHST = $02B5

MATCH = $02D2

RWMOVE = $02F8

;; Compares SEKTRK with a track.
;; In: HL = the track's address
;; Out: zero = the same
;; Uses: A, DE, HL
SEKTRKCMP = $0311

;; Selects a drive for the controller, saving the track register of the one it leaves, or on the Kaypro 4 its
;; DRIVE_STATE. The first time a drive is selected, it is restored to track 0 and its disk's density is found by
;; reading an ID field: double density if one reads, single otherwise. The Kaypro 4 finds a double-density disk's sides
;; too.
;;
;; The Kaypro 4 has a bug: after a drive's first select fails, as with an unformatted disk, the next select of the
;; other drive puts that drive's saved state in the failed one's place, and leaves the failed one's, single density, in
;; DRIVE_STATE.
;; In: C = the drive
;; Out: HL = its disk parameter header, or 0 for no such drive
SELECT_DRIVE = $031D

SELECT_DRIVE_HEADER = $032D

SELECT_DRIVE_SAVE = $0346

SELECT_DRIVE_RESTORE = $034E

SELECT_DRIVE_TRACK = $0356

SELECT_DRIVE_DOUBLE = $037F

SELECT_DRIVE_SINGLE = $039D

SELECT_DRIVE_FOUND = $03B9

;; Reads the next ID field under the head.
;; Out: zero = one was found, or the drive isn't ready, as with no disk in it
READ_ADDRESS = $03C1

;; Moves the selected drive's head to track 0.
;; Out: A = the controller's status
RESTORE = $03CB

;; Moves the selected drive's head to a track.
;; In: C = the track; on a double-sided disk, twice the cylinder, plus 1 for side 1
;; Out: A = the controller's status
SEEK = $03D4

;; Sets the sector to read or write.
;; In: C = the sector: 0 to 9 in double density, on either side, or 1 to 18 in single
SET_SECTOR = $03E0

;; CP/M's SECTRAN: translates a record to the sector that holds it.
;; In: BC = the record, DE = the translation table, or 0 for none
;; Out: HL = the sector
SECTRAN = $03E4

;; Stops the controller's command, turns the motors on and selects FDC_DRIVE at DENSITY.
;; Keeps: BC, DE, HL
FDC_SELECT = $03EF

;; Turns the drive motors on, waiting for them to come up to speed if they were off.
;; Uses: A, B, DE
MOTOR_ON = $040F

;; Turns the drive motors off.
MOTOR_OFF = $041E

;; Waits about 16 ms for each count.
;; In: B = the count
;; Out: B = 0
;; Uses: A, DE
DELAY = $0425

DELAY_LOOP = $0428

;; Waits for the controller's command to end: halts until its interrupt, then until it is no longer busy.
;; Out: A = the controller's status
FDC_WAIT = $0431

FDC_WAIT_BUSY = $0432

;; Writes the host buffer to its sector and reads it back, trying again until the read finds no error.
;; Out: ERFLAG = 0, or the error status, or $FF after the last try
WRITEHST = $0439

WRITEHST_TRY = $043B

WRITEHST_SEEK = $043E

WRITEHST_VERIFY = $0457

WRITEHST_VERIFY_FIRST = $045D

WRITEHST_VERIFY_SECOND = $0462

WRITEHST_DONE = $046C

;; Reads the host buffer's sector, seeking again after errors.
;; Out: ERFLAG = 0, or the error status; zero = read
READHST = $0477

READHST_SEEK = $047A

;; Selects the host buffer's drive, seeks its track and sets its sector.
SEEK_HOST = $0492

;; The transfer routines, which DISK_RESET copies to RELOCATED so they can reach the RAM under the ROM.
TRANSFER = $04A8

;; The SIO's and PIOs' setup: a count, then each port and the byte written to it.
DEVICE_TABLE = $052F

TRANSFER_END = $052F

;; Sets up the SIO, the PIOs and the baud rate generators from DEVICE_TABLE.
;; Uses: A, B, C, HL
DEVICE_RESET = $0568

DEVICE_TABLE_END = $0568

DEVICE_RESET_LOOP = $056C

;; Whether a key is waiting.
;; Out: A = $FF if one is, 0 if not; zero = none
KEYBOARD_STATUS = $0575

;; Waits for a key, translating the cursor and keypad keys to $80-$91.
;; Out: A = the key
KEYBOARD_IN = $057D

;; Sends a byte to the keyboard, such as KEYBOARD_BELL.
;; In: C = the byte
KEYBOARD_OUT = $0588

;; Translates a cursor or keypad key's code to its place in KEY_CODES.
;; In: A = the key
;; Out: A = the translated key, or the key itself
;; Uses: BC, DE, HL
TRANSLATE_KEY = $0592

;; The codes the keyboard sends for the arrows (up, down, left, right), then the keypad's 0 to 9, minus, comma,
;; ENTER and period. The $FF at the end matches the byte after KEY_CODES.
KEYBOARD_KEYS = $05A7

KEYBOARD_KEYS_END = $05BA

;; What KEYBOARD_IN returns for each of KEYBOARD_KEYS, which CP/M's BIOS translates again.
KEY_CODES = $05BA

;; Whether the serial port has received a character.
;; Out: A = $FF if it has, 0 if not; zero = none
SERIAL_STATUS = $05CC

;; Waits for a character from the serial port.
;; Out: A = the character
SERIAL_IN = $05D2

;; Sends a character to the serial port.
;; In: C = the character
SERIAL_OUT = $05DA

;; Whether the serial port can take a character.
;; Out: A = $FF if it can, 0 if not; zero = not
SERIAL_OUT_STATUS = $05E4

;; Whether the printer can take a character.
;; Out: A = $FF if it can, 0 if not; zero = not
PRINTER_STATUS = $05EA

STATUS_RESULT = $05EE

;; Sends a character to the printer, strobing it.
;; In: C = the character
PRINTER_OUT = $05F2

;; Clears the screen and homes the cursor, ending any escape sequence and the Greek characters.
VIDEO_RESET = $0605

;; Shows a character on the screen, or does what a control character or an escape sequence says:
;; BELL beeps, LINE_FEED, RETURN, BACKSPACE, CURSOR_RIGHT, CURSOR_UP and HOME move the cursor, CLEAR_TO_END_OF_LINE,
;; CLEAR_TO_END_OF_SCREEN and CLEAR_SCREEN clear, and ESCAPE starts ESC = (line plus 32, column plus 32), ESC G
;; and ESC A (Greek on and off), ESC R (delete the line) and ESC E (insert a line).
;; In: C = the character
VIDEO_OUT = $061E

VIDEO_OUT_CHARACTER = $062F

VIDEO_STORE = $066A

;; Scrolls the screen up a line if the cursor is past the last line.
;; In: HL = the cursor
;; Out: HL = the cursor
SCROLL_IF_NEEDED = $0677

;; Scrolls the screen up a line, clearing the last, and puts the cursor at its start.
;; Out: HL = the last line
SCROLL = $0682

SCROLL_LINE = $068A

;; Moves the cursor down a line, scrolling at the bottom.
DOWN = $069F

;; Moves the cursor left, but not past the start of the line.
LEFT = $06A5

;; Moves the cursor right, but not past the end of the line.
RIGHT = $06AB

;; Moves the cursor up a line, but not past the top.
UP = $06B3

;; Fills video RAM with spaces.
;; Out: HL = VIDEO, the cursor's home
CLEAR = $06C4

;; Moves the cursor home.
;; Out: HL = VIDEO
HOME_CURSOR = $06D5

;; Clears from the cursor to the end of the screen.
;; In: HL = the cursor
CLEAR_SCREEN_END = $06D9

CLEAR_SCREEN_END_DONE = $06FB

;; Clears from the cursor to the end of its line.
;; In: HL = the cursor
CLEAR_LINE_END = $06FD

CLEAR_LINE_END_FILL = $0707

;; Takes the cursor off the screen: clears the character's blink, or puts back the space under a CURSOR.
;; Out: HL = the cursor
HIDE_CURSOR = $0722

HIDE_CURSOR_BLINK = $072D

;; Moves the cursor to the start of its line.
;; In: HL = the cursor
;; Out: HL = the start of its line
LINE_START = $0730

;; Starts an escape sequence.
START_ESCAPE = $0735

;; Takes the character after ESCAPE, or a cursor address's line or column.
;; In: A = ESCAPE_STATE, C = the character
VIDEO_ESCAPE = $073B

VIDEO_ESCAPE_LINE = $0761

VIDEO_ESCAPE_COLUMN = $076C

VIDEO_ESCAPE_COLUMN_MODULO = $0779

VIDEO_ESCAPE_LINE_MODULO = $0785

VIDEO_ESCAPE_LINE_ADD = $078E

;; Shows the cursor: sets the character's blink, showing CURSOR on a space, and keeps its place.
;; In: HL = the cursor
SHOW_CURSOR = $0795

SHOW_CURSOR_BLINK = $079C

ESCAPE_RETURN = $07A2

;; ESC G: lowercase letters show as Greek letters.
GREEK_ON = $07A3

;; ESC A: lowercase letters show as themselves.
GREEK_OFF = $07A9

;; ESC R: deletes the cursor's line, moving the lines below it up and clearing the last.
DELETE_LINE = $07AF

DELETE_LINE_LAST = $07B8

;; ESC E: inserts a line at the cursor's, moving it and the lines below it down and dropping the last.
INSERT_LINE = $07C1

INSERT_LINE_CLEAR = $07D0

;; The bytes from the line below the cursor's to the last line.
;; Out: HL = the next line, DE = the cursor's line, BC = the bytes between it and the last line; zero = none
LINES_BELOW = $07D8

;; Shows the zero-terminated string after the CALL and returns past it.
;; Uses: A, BC, DE, HL
PRINT = $07F2

VIDEO = $3000

LAST_LINE = $3B80

VIDEO_END = $3C00

BOOT_RECORD = $FA00

BOOT_LOAD = $FA02

BOOT_START = $FA04

BOOT_RECORDS = $FA06

SEKDSK = $FC00

SEKTRK = $FC01

SEKSEC = $FC03

HSTDSK = $FC04

HSTTRK = $FC05

HSTSEC = $FC07

SEKHST = $FC08

HSTACT = $FC09

HSTWRT = $FC0A

UNACNT = $FC0B

UNADSK = $FC0C

UNATRK = $FC0D

UNASEC = $FC0F

ERFLAG = $FC10

RSFLAG = $FC11

READOP = $FC12

WRTYPE = $FC13

DMAADR = $FC14

HSTBUF = $FC16

FDC_DRIVE = $FE16

DENSITY = $FE17

TRACK_A = $FE18

TRACK_B = $FE19

CSV_A = $FE1A

ALV_A = $FE2A

CSV_B = $FE43

ALV_B = $FE53

ESCAPE_STATE = $FE6C

CURSOR_LINE = $FE6D

CURSOR_ADDRESS = $FE6E

CHARACTER_MASK = $FE70

DPH_A = $FE71

DPH_B = $FE82

DPB_SINGLE = $FE93

DPB_DOUBLE = $FEA2

XLT_SINGLE = $FEB1

;; Moves bytes with the ROM banked out, as LDIR does.
;; In: HL = from, DE = to, BC = the count
MOVE_UNDER_ROM = $FECD

RELOCATED = $FECD

;; Reads a single-density sector to the DMA address.
;; Out: A = 0, or 1 after an error; zero = read
READ_SINGLE = $FEDC

;; Reads a double-density sector to the host buffer.
;; Out: A = 0, or 1 after an error; zero = read
READ_HOST_SECTOR = $FEE3

READ_SECTOR = $FEE8

;; Writes a single-density sector from the DMA address.
;; Out: A = 0, or 1 after an error; zero = written
WRITE_SINGLE = $FEED

;; Writes a double-density sector from the host buffer.
;; Out: A = 0, or 1 after an error; zero = written
WRITE_HOST_SECTOR = $FEF4

WRITE_SECTOR = $FEF9

;; Reads or writes a sector of 128 or 512 bytes with the ROM banked out, a byte for each NMI.
;; In: HL = the bytes, B = 1 for 128 bytes or 4 for 512, D = the status bits that are errors, E = the command
;; Out: A = 0, or 1 after an error; zero = no error
TRANSFER_SECTOR = $FEFC

TRANSFER_SECTOR_COUNT = $FF19

TRANSFER_SECTOR_READ_FIRST = $FF26

TRANSFER_SECTOR_READ_LAST = $FF2B

TRANSFER_SECTOR_WRITE = $FF32

TRANSFER_SECTOR_WRITE_FIRST = $FF37

TRANSFER_SECTOR_WRITE_LAST = $FF3C

TRANSFER_SECTOR_DONE = $FF41

DIRBUF = $FF73

