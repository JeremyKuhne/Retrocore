; rom: $0000-$0FFF sha256=0f72f1cecb5a66f7d623156a69c0ea4036e47eb4df8e8fa165c0e95bd45067a0
; data: $005F-$0065
; data: $006A-$00AE
; data: $010D-$012E
; data: $0134-$0194
; data: $05C2-$05FA
; data: $063A-$065E
; data: $0891-$0FFF
; runs: $053B-$05C1 at $FED1
; label: $053B MOVE_UNDER_ROM
; label: $054A READ_SINGLE
; label: $0551 READ_HOST_SECTOR
; label: $0556 READ_SECTOR
; label: $055B WRITE_SINGLE
; label: $0562 WRITE_HOST_SECTOR
; label: $0567 WRITE_SECTOR
; label: $056A TRANSFER_SECTOR
; label: $0587 TRANSFER_SECTOR_COUNT
; label: $0594 TRANSFER_SECTOR_READ_FIRST
; label: $0599 TRANSFER_SECTOR_READ_LAST
; label: $05A0 TRANSFER_SECTOR_WRITE
; label: $05A5 TRANSFER_SECTOR_WRITE_FIRST
; label: $05AA TRANSFER_SECTOR_WRITE_LAST
; label: $05AF TRANSFER_SECTOR_DONE
; equate: NMI_VECTOR
;; The names of the Kaypro 4's monitor ROM, $0000-$0FFF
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

DPB_SINGLE_SIDED = $0165

DISK_TABLES_END = $0186

;; The double-density parameter block for a double-sided disk, which SELECT_DRIVE copies to DPB_DOUBLE: 2K blocks, 197
;; of them, 64 directory entries, 1 system track. A track is one side of a cylinder.
DPB_DOUBLE_SIDED = $0186

;; Copies the transfer routines and disk tables to the top of RAM and forgets every drive's state.
DISK_RESET = $0195

;; CP/M's SELDSK: selects a drive.
;; In: C = the drive, 0 for A or 1 for B
;; Out: HL = its disk parameter header, or 0 for no such drive
SELDSK = $01C3

;; CP/M's SETSEC: sets the record to read or write.
;; In: C = the record, from 0, or for a single-density disk the sector, from 1
SETSEC = $01CA

;; CP/M's SETDMA: sets where READ and WRITE move the record.
;; In: BC = the address
SETDMA = $01D6

;; CP/M's SETTRK: sets the track to read or write.
;; In: BC = the track
SETTRK = $01DB

;; CP/M's HOME: moves the selected drive's head to track 0, first forgetting the sector in the host buffer
;; unless it has a write pending.
HOME_DISK = $01E7

HOME_DISK_RESTORE = $01F8

;; CP/M's READ: reads the record SETTRK and SETSEC set to the DMA address.
;; Out: A = 0, or 1 after an error
READ = $01FB

;; CP/M's WRITE: writes the record SETTRK and SETSEC set from the DMA address.
;; In: C = WRITE_ALLOCATED, WRITE_DIRECTORY or WRITE_UNALLOCATED
;; Out: A = 0, or nonzero after an error
WRITE = $0216

;; Whether this write is the next record of an unallocated block, which needs no read.
CHKUNA = $0241

NOOVF = $0279

;; Not in an unallocated block: the host sector must be read first.
ALLOC = $0280

;; Reads or writes a record through the host buffer, reading or writing its host sector as needed.
;; Out: A = ERFLAG
RWOPER = $0288

NOMATCH = $02BD

FILHST = $02C4

MATCH = $02E1

RWMOVE = $0307

;; Compares SEKTRK with a track.
;; In: HL = the track's address
;; Out: zero = the same
;; Uses: A, DE, HL
SEKTRKCMP = $0320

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
SELECT_DRIVE = $032C

SELECT_DRIVE_HEADER = $033C

SELECT_DRIVE_SAVE = $0352

SELECT_DRIVE_RESTORE = $0361

SELECT_DRIVE_STATE = $036B

SELECT_DRIVE_PARAMETERS = $0387

SELECT_DRIVE_FIRST = $0390

SELECT_DRIVE_DOUBLE = $03AF

SELECT_DRIVE_SIDES = $03E5

SELECT_DRIVE_SINGLE = $03F2

SELECT_DRIVE_FOUND = $0404

SELECT_DRIVE_KEEP = $0413

;; Reads the next ID field under the head.
;; Out: zero = one was found, or the drive isn't ready, as with no disk in it
READ_ADDRESS = $041D

READ_ADDRESS_BYTE = $0429

;; Moves the selected drive's head to track 0.
;; Out: A = the controller's status
RESTORE = $0436

;; Moves the selected drive's head to a track.
;; In: C = the track; on a double-sided disk, twice the cylinder, plus 1 for side 1
;; Out: A = the controller's status
SEEK = $0449

SEEK_SIDE_1 = $045D

SEEK_SIDE = $045F

SEEK_CYLINDER = $0461

;; Sets the sector to read or write.
;; In: C = the sector: 0 to 9 in double density, on either side, or 1 to 18 in single
SET_SECTOR = $046D

SET_SECTOR_NUMBER = $0476

;; CP/M's SECTRAN: translates a record to the sector that holds it.
;; In: BC = the record, DE = the translation table, or 0 for none
;; Out: HL = the sector
SECTRAN = $0479

;; Stops the controller's command, turns the motors on and selects FDC_DRIVE at DENSITY.
;; Keeps: BC, DE, HL
FDC_SELECT = $0484

;; Turns the drive motors on, waiting for them to come up to speed if they were off.
;; Uses: A, B, DE
MOTOR_ON = $04A2

;; Turns the drive motors off.
MOTOR_OFF = $04B1

;; Waits about 16 ms for each count.
;; In: B = the count
;; Out: B = 0
;; Uses: A, DE
DELAY = $04B8

DELAY_LOOP = $04BB

;; Waits for the controller's command to end: halts until its interrupt, then until it is no longer busy.
;; Out: A = the controller's status
FDC_WAIT = $04C4

FDC_WAIT_BUSY = $04C5

;; Writes the host buffer to its sector and reads it back, trying again until the read finds no error.
;; Out: ERFLAG = 0, or the error status, or $FF after the last try
WRITEHST = $04CC

WRITEHST_TRY = $04CE

WRITEHST_SEEK = $04D1

WRITEHST_VERIFY = $04EA

WRITEHST_VERIFY_FIRST = $04F0

WRITEHST_VERIFY_SECOND = $04F5

WRITEHST_DONE = $04FF

;; Reads the host buffer's sector, seeking again after errors.
;; Out: ERFLAG = 0, or the error status; zero = read
READHST = $050A

READHST_SEEK = $050D

;; Selects the host buffer's drive, seeks its track and sets its sector.
SEEK_HOST = $0525

;; The transfer routines, which DISK_RESET copies to RELOCATED so they can reach the RAM under the ROM.
TRANSFER = $053B

;; The SIO's and PIOs' setup: a count, then each port and the byte written to it.
DEVICE_TABLE = $05C2

TRANSFER_END = $05C2

;; Sets up the SIO, the PIOs and the baud rate generators from DEVICE_TABLE.
;; Uses: A, B, C, HL
DEVICE_RESET = $05FB

DEVICE_TABLE_END = $05FB

DEVICE_RESET_LOOP = $05FF

;; Whether a key is waiting.
;; Out: A = $FF if one is, 0 if not; zero = none
KEYBOARD_STATUS = $0608

;; Waits for a key, translating the cursor and keypad keys to $80-$91.
;; Out: A = the key
KEYBOARD_IN = $0610

;; Sends a byte to the keyboard, such as KEYBOARD_BELL.
;; In: C = the byte
KEYBOARD_OUT = $061B

;; Translates a cursor or keypad key's code to its place in KEY_CODES.
;; In: A = the key
;; Out: A = the translated key, or the key itself
;; Uses: BC, DE, HL
TRANSLATE_KEY = $0625

;; The codes the keyboard sends for the arrows (up, down, left, right), then the keypad's 0 to 9, minus, comma,
;; ENTER and period. The $FF at the end matches the byte after KEY_CODES.
KEYBOARD_KEYS = $063A

KEYBOARD_KEYS_END = $064D

;; What KEYBOARD_IN returns for each of KEYBOARD_KEYS, which CP/M's BIOS translates again.
KEY_CODES = $064D

;; Whether the serial port has received a character.
;; Out: A = $FF if it has, 0 if not; zero = none
SERIAL_STATUS = $065F

;; Waits for a character from the serial port.
;; Out: A = the character
SERIAL_IN = $0665

;; Sends a character to the serial port.
;; In: C = the character
SERIAL_OUT = $066D

;; Whether the serial port can take a character.
;; Out: A = $FF if it can, 0 if not; zero = not
SERIAL_OUT_STATUS = $0677

;; Whether the printer can take a character.
;; Out: A = $FF if it can, 0 if not; zero = not
PRINTER_STATUS = $067D

STATUS_RESULT = $0681

;; Sends a character to the printer, strobing it.
;; In: C = the character
PRINTER_OUT = $0685

;; Clears the screen and homes the cursor, ending any escape sequence and the Greek characters.
VIDEO_RESET = $0698

;; Shows a character on the screen, or does what a control character or an escape sequence says:
;; BELL beeps, LINE_FEED, RETURN, BACKSPACE, CURSOR_RIGHT, CURSOR_UP and HOME move the cursor, CLEAR_TO_END_OF_LINE,
;; CLEAR_TO_END_OF_SCREEN and CLEAR_SCREEN clear, and ESCAPE starts ESC = (line plus 32, column plus 32), ESC G
;; and ESC A (Greek on and off), ESC R (delete the line) and ESC E (insert a line).
;; In: C = the character
VIDEO_OUT = $06B1

VIDEO_OUT_CHARACTER = $06C2

VIDEO_STORE = $06FD

;; Scrolls the screen up a line if the cursor is past the last line.
;; In: HL = the cursor
;; Out: HL = the cursor
SCROLL_IF_NEEDED = $070A

;; Scrolls the screen up a line, clearing the last, and puts the cursor at its start.
;; Out: HL = the last line
SCROLL = $0715

SCROLL_LINE = $071D

;; Moves the cursor down a line, scrolling at the bottom.
DOWN = $0732

;; Moves the cursor left, but not past the start of the line.
LEFT = $0738

;; Moves the cursor right, but not past the end of the line.
RIGHT = $073E

;; Moves the cursor up a line, but not past the top.
UP = $0746

;; Fills video RAM with spaces.
;; Out: HL = VIDEO, the cursor's home
CLEAR = $0757

;; Moves the cursor home.
;; Out: HL = VIDEO
HOME_CURSOR = $0768

;; Clears from the cursor to the end of the screen.
;; In: HL = the cursor
CLEAR_SCREEN_END = $076C

CLEAR_SCREEN_END_DONE = $078E

;; Clears from the cursor to the end of its line.
;; In: HL = the cursor
CLEAR_LINE_END = $0790

CLEAR_LINE_END_FILL = $079A

;; Takes the cursor off the screen: clears the character's blink, or puts back the space under a CURSOR.
;; Out: HL = the cursor
HIDE_CURSOR = $07B5

HIDE_CURSOR_BLINK = $07C0

;; Moves the cursor to the start of its line.
;; In: HL = the cursor
;; Out: HL = the start of its line
LINE_START = $07C3

;; Starts an escape sequence.
START_ESCAPE = $07C8

;; Takes the character after ESCAPE, or a cursor address's line or column.
;; In: A = ESCAPE_STATE, C = the character
VIDEO_ESCAPE = $07CE

VIDEO_ESCAPE_LINE = $07F4

VIDEO_ESCAPE_COLUMN = $07FF

VIDEO_ESCAPE_COLUMN_MODULO = $080C

VIDEO_ESCAPE_LINE_MODULO = $0818

VIDEO_ESCAPE_LINE_ADD = $0821

;; Shows the cursor: sets the character's blink, showing CURSOR on a space, and keeps its place.
;; In: HL = the cursor
SHOW_CURSOR = $0828

SHOW_CURSOR_BLINK = $082F

ESCAPE_RETURN = $0835

;; ESC G: lowercase letters show as Greek letters.
GREEK_ON = $0836

;; ESC A: lowercase letters show as themselves.
GREEK_OFF = $083C

;; ESC R: deletes the cursor's line, moving the lines below it up and clearing the last.
DELETE_LINE = $0842

DELETE_LINE_LAST = $084B

;; ESC E: inserts a line at the cursor's, moving it and the lines below it down and dropping the last.
INSERT_LINE = $0854

INSERT_LINE_CLEAR = $0863

;; The bytes from the line below the cursor's to the last line.
;; Out: HL = the next line, DE = the cursor's line, BC = the bytes between it and the last line; zero = none
LINES_BELOW = $086B

;; Shows the zero-terminated string after the CALL and returns past it.
;; Uses: A, BC, DE, HL
PRINT = $0885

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

DRIVE_STATE = $FE17

TRACK = $FE17

DENSITY = $FE18

;; Nonzero for a double-sided disk. A single-density disk's first select doesn't clear it, a bug: after a double-sided
;; disk in the other drive, SEEK halves the single-density disk's tracks.
DOUBLE_SIDED = $FE19

STATE_A = $FE1A

STATE_B = $FE1D

CSV_A = $FE20

ALV_A = $FE30

CSV_B = $FE4A

ALV_B = $FE5A

ESCAPE_STATE = $FE74

CURSOR_LINE = $FE75

CURSOR_ADDRESS = $FE76

CHARACTER_MASK = $FE78

DPH_A = $FE79

DPH_B = $FE8A

DPB_SINGLE = $FE9B

DPB_DOUBLE = $FEAA

XLT_SINGLE = $FEB9

ID_FIELD = $FECB

ID_FIELD_SECTOR = $FECD

;; Moves bytes with the ROM banked out, as LDIR does.
;; In: HL = from, DE = to, BC = the count
MOVE_UNDER_ROM = $FED1

RELOCATED = $FED1

;; Reads a single-density sector to the DMA address.
;; Out: A = 0, or 1 after an error; zero = read
READ_SINGLE = $FEE0

;; Reads a double-density sector to the host buffer.
;; Out: A = 0, or 1 after an error; zero = read
READ_HOST_SECTOR = $FEE7

READ_SECTOR = $FEEC

;; Writes a single-density sector from the DMA address.
;; Out: A = 0, or 1 after an error; zero = written
WRITE_SINGLE = $FEF1

;; Writes a double-density sector from the host buffer.
;; Out: A = 0, or 1 after an error; zero = written
WRITE_HOST_SECTOR = $FEF8

WRITE_SECTOR = $FEFD

;; Reads or writes a sector of 128 or 512 bytes with the ROM banked out, a byte for each NMI.
;; In: HL = the bytes, B = 1 for 128 bytes or 4 for 512, D = the status bits that are errors, E = the command
;; Out: A = 0, or 1 after an error; zero = no error
TRANSFER_SECTOR = $FF00

TRANSFER_SECTOR_COUNT = $FF1D

TRANSFER_SECTOR_READ_FIRST = $FF2A

TRANSFER_SECTOR_READ_LAST = $FF2F

TRANSFER_SECTOR_WRITE = $FF36

TRANSFER_SECTOR_WRITE_FIRST = $FF3B

TRANSFER_SECTOR_WRITE_LAST = $FF40

TRANSFER_SECTOR_DONE = $FF45

DIRBUF = $FF6D

