; rom: $E000-$FFFF sha256=cd012db8816fcebf0790fbc30f16d003ecd9ccfea844451c04b4a78c631cced3
; data: $E0BF-$E0C8
; data: $E1E8-$E1E8
; data: $E1F6-$E205
; data: $E3E6-$E3E6
; data: $F053-$F053
; data: $F10B-$F10E
; data: $F3DA-$F441
; data: $F80E-$F831
; data: $FBFE-$FC2F
; data: $FD5F-$FFFF
; equate: BLK_STRT_PTR
; equate: BLOCKS_REQ
; equate: BUF_END
; equate: BUF_START
; equate: BYTES_REQ
; equate: BYTES_TO_GO
; equate: CLEAR_RAM_START
; equate: COLORTABLE
; equate: CURRENT_PCB
; equate: CURSOR
; equate: CUR_BANK
; equate: DCB_IMAGE
; equate: DEFAULT_BT_DEV
; equate: DEVICE_ID
; equate: DIR_BLOCK_NO
; equate: EOS_DAY
; equate: EOS_MONTH
; equate: EOS_STACK
; equate: EOS_YEAR
; equate: FCB_BUFFER
; equate: FCB_DATA_ADDR
; equate: FCB_HEAD_ADDR
; equate: FILENAME_CMPS
; equate: FILE_COUNT
; equate: FILE_NAME_ADDR
; equate: FILE_NUMBR
; equate: FMGR_DIR_ENT
; equate: FNUM
; equate: FOUND_AVAIL_ENT
; equate: KEYBOARD_BUFFER
; equate: LINEBUFFER_
; equate: MOD_FILE_COUNT
; equate: NEW_HOLE_SIZE
; equate: NEW_HOLE_START
; equate: NUM_COLUMNS
; equate: NUM_LINES
; equate: OLDCHAR_
; equate: PATTRNGENTBL
; equate: PATTRNNAMETBL
; equate: PCB
; equate: PERSONAL_DEBOUNCE
; equate: PRINT_BUFFER
; equate: PTRN_NAME_TBL
; equate: PTR_TO_LST_OF_SND_ADDRS
; equate: PTR_TO_S_ON_0
; equate: PTR_TO_S_ON_1
; equate: PTR_TO_S_ON_2
; equate: PTR_TO_S_ON_3
; equate: QUERY_BUFFER
; equate: RETRY_COUNT
; equate: REV_NUM
; equate: SAVE_CTRL
; equate: SECTORS_TO_INIT
; equate: SECTOR_NO
; equate: SPIN_SW0_CT
; equate: SPIN_SW1_CT
; equate: SPRITEATTRTBL
; equate: SPRITEGENTBL
; equate: START_BLOCK
; equate: TEMP_STACK
; equate: UPPER_LEFT
; equate: USER_BUF
; equate: USER_NAME
; equate: VDP_MODE_WORD
; equate: VDP_STATUS_BYTE
; equate: VRAM_ADDR_TABLE
; equate: X_MAX
; equate: X_MIN
; equate: Y_MAX
; equate: Y_MIN
;; The names of the Adam's EOS, $E000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Where SmartWriter starts.
WP_START = $0100

;; The word that gives the address of SmartWriter's font.
WP_ASCII_TABLE = $0102

;; The operand of OS7's OUT to the sound chip.
SOUND_PORT_PTR = $018E

;; The operand of OS7's IN from the first controller.
CONTROLLER_0_PORT_PTR = $114B

;; The operand of OS7's IN from the second controller.
CONTROLLER_1_PORT_PTR = $1151

;; The operand of OS7's OUT that sets the controllers to their keypads.
STROBE_SET_PORT_PTR = $1157

;; The operand of OS7's OUT that sets the controllers to their joysticks.
STROBE_RESET_PORT_PTR = $1168

;; The operand of OS7's OUT to the video display processor's control port; CVPG Appendix F lists its address.
CTRL_PORT_PTR = $1D43

;; The operand of OS7's LD of the video display processor's data port; CVPG Appendix F lists its address.
DATA_PORT_PTR = $1D47

;; Where EOS_START loads block 0 of the boot device and runs it.
BOOT_BLOCK = $C800

;; WRITE_VRAM's code: writes BC bytes from HL to video RAM at DE. Unlike OS7's, it writes exactly BC bytes (none
;; for 0).
;; In: HL = the bytes, DE = the address, BC = the count
DO_WRITE_VRAM = $E000

WRITE_VRAM_BYTE = $E010

WRITE_VRAM_PAGE = $E016

;; READ_VRAM's code: reads BC bytes of video RAM at DE into HL, exactly BC bytes (none for 0).
;; In: HL = the buffer, DE = the address, BC = the count
DO_READ_VRAM = $E01A

READ_VRAM_BYTE = $E02A

READ_VRAM_PAGE = $E030

;; WRITE_REGISTER's code: writes C to the video display processor's register B, keeping registers 0 and 1 in
;; VDP_MODE_WORD and the byte after it.
;; In: B = the register, C = the value
DO_WRITE_REGISTER = $E034

WRITE_REGISTER_NOT_0 = $E049

;; READ_REGISTER's code: reads the video display processor's status, which also clears its interrupt, and keeps
;; it in VDP_STATUS_BYTE.
;; Out: A = the status
DO_READ_REGISTER = $E04F

;; FILL_VRAM's code: writes A into DE bytes of video RAM from HL (65,536 for a count of 0).
;; In: HL = the address, DE = the count, A = the byte
DO_FILL_VRAM = $E059

FILL_VRAM_BYTE = $E05E

;; INIT_TABLE's code: keeps table A's address in VRAM_ADDR_TABLE and sets its register. In graphics mode II the
;; pattern and color tables may be at $0000 or $2000 only, with their address masks set.
;; In: A = the table: 0 sprite attributes, 1 sprite patterns, 2 names, 3 patterns, 4 colors; HL = its address
DO_INIT_TABLE = $E066

INIT_TABLE_GENERATORS = $E089

INIT_TABLE_GENERATORS_SPLIT = $E093

INIT_TABLE_COLORS = $E097

INIT_TABLE_COLORS_SPLIT = $E0A1

INIT_TABLE_SHIFT = $E0A5

INIT_TABLE_SHIFT_BIT = $E0B3

INIT_TABLE_WRITE = $E0BB

;; For each table of INIT_TABLE, the right shifts that make its address the register's value, and the
;; register.
TABLE_SHIFTS = $E0BF

;; PUT_VRAM's code: writes IY items of table A from HL to item DE.
;; In: A = the table, DE = the first item, HL = the buffer, IY = the count
DO_PUT_VRAM = $E0C9

;; GET_VRAM's code: reads IY items of table A from item DE into HL.
;; In: A = the table, DE = the first item, HL = the buffer, IY = the count
DO_GET_VRAM = $E0CF

;; Gives an item's address in a table and the bytes in a count of them: four bytes a sprite's attributes, eight a
;; pattern, one a name, eight a color in graphics mode II and one in mode I.
;; In: A = the table, DE = the item, IY = the count
;; Out: DE = its address, BC = the bytes
TABLE_ITEM_ADDRESS = $E0D5

TABLE_ITEM_SIZE = $E0E4

TABLE_ITEM_COUNT = $E0EF

TABLE_ITEM_COUNTED = $E0F6

TABLE_ITEM_BASE = $E0F7

;; CALC_OFFSET's code: the offset in the name table of a row and column, either of them negative too.
;; In: D = the row, E = the column
;; Out: DE = row * 32 + column
DO_CALC_OFFSET = $E10A

CALC_OFFSET_ROW_POSITIVE = $E113

CALC_OFFSET_ROW = $E115

CALC_OFFSET_COLUMN_POSITIVE = $E123

CALC_OFFSET_ADD = $E125

;; PX_TO_PTRN_POS's code: a signed pixel position in DE divided by 8, as a pattern position kept within -128 to
;; 127.
;; In: DE = the position in pixels
;; Out: E = the position in patterns
DO_PX_TO_PTRN_POS = $E129

PX_TO_PTRN_POS_SHIFT = $E12D

PX_TO_PTRN_POS_NEGATIVE = $E141

;; LOAD_ASCII's code: copies SmartWriter's font, its 128 characters, into the pattern generator table at
;; PATTRNGENTBL, through PUT_ASCII.
DO_LOAD_ASCII = $E149

;; PUT_ASCII's code: copies BC characters of SmartWriter's font from character HL to video RAM at DE. It
;; switches the memory to MEM_CNFG00 (SmartWriter's ROM) to read the font, whose address is the word at WP_ASCII_TABLE,
;; with the stack at TEMP_STACK meanwhile, and back after.
;; In: HL = the first character, BC = the count, DE = the address in video RAM
DO_PUT_ASCII = $E153

;; SWITCH_MEM's code: sets the memory map to A, through the port PORT_TABLE names, and keeps it in CUR_BANK.
;; In: A = the map: bits 0-1 the lower 32K, bits 2-3 the upper 32K
;; Out: B = A
DO_SWITCH_MEM = $E185

;; PORT_COLLECTION's code: copies the ports OS7's code uses, from the operand bytes of OS7's instructions, into
;; VDP_CTRL_PORT to SOUNDPORT, with the memory switched to MEM_CNFG03 (OS7 and RAM) meanwhile.
DO_PORT_COLLECTION = $E191

;; WR_SPR_ATTRIBUTE's code: writes A sprites' attributes to the sprite attribute table, in the order of the
;; sprite numbers at HL, each sprite's four bytes from DE plus four times its number.
;; In: A = the count, HL = the sprite numbers, DE = the attributes
DO_WR_SPR_ATTRIBUTE = $E1C5

WR_SPR_ATTRIBUTE_NEXT = $E1D0

WR_SPR_ATTRIBUTE_BYTE = $E1DC

;; Sets the video display processor's address HL for reading (from here) or, at SET_WRITE_ADDRESS, for writing.
;; The $C2 after XOR A is the opcode of a JP NZ whose operand is the LD A,$40 below: XOR A sets zero, so that JP is
;; never taken and skips it.
;; In: HL = the address
;; Out: C = VDP_DATA_PORT
SET_READ_ADDRESS = $E1E7

SET_WRITE_ADDRESS = $E1E9

;; The keypad's numbers by the code its controller reads in the low four bits: 0-9, 10 for *, 11 for #, 12 for code 7
;; and 13 for code 11 (both of which OS7's table reads as no key), and 15 for no key.
KEYPAD_TABLE = $E1F6

;; Reads a controller: the keypad side, then the joystick side, and takes its spinner's count, clearing it.
;; Interrupts are off while the mode is switched.
;; In: A = 0 for the controller at CONTROLLER_1_PORT ($FF) and its spinner's SPIN_SW1_CT, else the one at
;; CONTROLLER_0_PORT ($FC) and SPIN_SW0_CT
;; Out: L = the joystick's directions, H = the fire button ($40), B = the arm button ($40), D = the key (KEYPAD_TABLE),
;; E = the spinner's count, C = the joystick side's whole reading, A = the keypad side's
READ_CONTROLLER = $E206

READ_CONTROLLER_PORT = $E21F

READ_CONTROLLER_DECODE = $E233

;; POLLER's code: reads the controllers that A's bit 0 (the one at CONTROLLER_1_PORT, into the first five bytes at
;; IX) and bit 1 (the one at CONTROLLER_0_PORT, into the next five) ask for: the joystick, the fire button,
;; the arm button and the keypad, each value written when two
;; readings agree (PERSONAL_DEBOUNCE keeps the last ones), and, when A's bit 7 is set, the spinner's count added to the
;; fifth byte.
;; In: A = the controllers, IX = the 10 bytes
DO_POLLER = $E253

POLLER_CONTROLLER_1 = $E262

;; Reads controller A and debounces it into the five bytes at IX.
;; In: A = the controller, C = POLLER's A, HL = its four bytes in PERSONAL_DEBOUNCE, IX = its five bytes
POLL_CONTROLLER = $E264

POLL_CONTROLLER_DONE = $E27B

POLLER_SKIP_0 = $E27E

;; Debounces a controller's four readings: A, then C, B and D.
DEBOUNCE_ALL = $E28B

;; Writes A at IX when it is the same as the last reading at HL, and keeps A at HL (with bit 7 set when it was
;; written, so the next reading isn't the same); steps both.
;; In: A = the reading, HL = the last one, IX = where it goes
DEBOUNCE = $E297

DEBOUNCE_STORE = $E29F

;; UPDATE_SPINNER's code: counts each spinner's pulse into SPIN_SW0_CT or SPIN_SW1_CT, up or down as its direction
;; bit says.
DO_UPDATE_SPINNER = $E2A4

UPDATE_SPINNER_0_UP = $E2B7

UPDATE_SPINNER_1 = $E2B8

UPDATE_SPINNER_1_UP = $E2C5

;; Steps a note's frequency sweep, for the sound area at IX: counts down the steps' timer and, when it runs out,
;; adds the step to the frequency and counts down the steps left.
;; In: IX = the sound area
;; Out: zero = set when the note is over (no steps left, or no sweep and its time ran out)
FREQ_SWEEP = $E2C7

FREQ_SWEEP_STEP = $E2D6

;; Steps a note's attenuation sweep, for the sound area at IX: when the steps' timer runs out, adds the step to the
;; attenuation and counts down the steps left.
;; In: IX = the sound area
;; Out: zero = set when the sweep is over
ATN_SWEEP = $E2F7

ATN_SWEEP_OVER = $E325

;; Sends a sound area's byte 4 to the sound chip with C's command bits: its high nibble, the attenuation, when bit 4
;; of C is set, or its low nibble, the noise's control, when it is clear.
;; In: IX = the sound area, C = the command bits
OUT_ATTENUATION = $E328

OUT_ATTENUATION_NIBBLE = $E333

;; Sends a sound area's 10-bit frequency to the sound chip: the low 4 bits with D's register bits, then the high 6.
;; In: IX = the sound area, D = the register's command bits
OUT_FREQUENCY = $E339

;; DECLSN's code: decrements the low nibble of the byte at HL, keeping the high nibble.
;; In: HL = the byte
;; Out: zero = set when the nibble was 1 (it is now 0); carry = set when it was 0
DO_DECLSN = $E355

;; DECMSN's code: decrements the high nibble of the byte at HL, keeping the low nibble.
;; In: HL = the byte
;; Out: zero = set when the nibble was 1; carry = set when it was 0
DO_DECMSN = $E35F

;; MSNTOLSN's code: copies the high nibble of the byte at HL into its low nibble (reloading a sweep's timer).
;; In: HL = the byte
DO_MSNTOLSN = $E369

;; ADD816's code: adds the signed byte in A to the 16-bit word at HL.
;; In: A = the signed byte, HL = the word
DO_ADD816 = $E374

ADD816_ADD = $E37B

;; Finds a song's sound area: the list at PTR_TO_LST_OF_SND_ADDRS gives each song's area.
;; In: B = the song's number, from 1
;; Out: IX = its area, HL = the high byte of its entry's area word (its notes' address is the word before)
AREA_OF_SONG = $E383

;; Says whether a sound area is playing a special effect (song number $3E), and where its routine is.
;; In: IX = the sound area
;; Out: A = $FF for an inactive area, $3E for an effect (with HL = its routine), else its song number bits
AREA_EFFECT = $E397

;; SOUND_INIT's code: keeps the list of songs at HL, marks the B sound areas the list's first entry points at as
;; inactive ($FF) with an end mark (0) after them, points every channel at INACTIVE_AREA, and turns the sound off.
;; In: B = the number of sound areas, HL = the list of songs (each two words: the song's notes, then its area)
DO_SOUND_INIT = $E3AB

SOUND_INIT_CLEAR_AREAS = $E3B9

;; TURN_OFF_SOUND's code: sets all four of the sound chip's channels to silence.
DO_TURN_OFF_SOUND = $E3D1

;; A sound area that is always inactive, which a silent channel points at: its one byte, $FF, marks it inactive.
INACTIVE_AREA = $E3E6

;; PLAY_IT's code: starts song B in its area, unless it is already playing there.
;; In: B = the song's number
DO_PLAY_IT = $E3E7

;; SOUNDS's code: sends each channel's note (from the areas the PTR_TO_S_ON_ words point at) to the sound chip, the
;; noise's control only when it changed (SAVE_CTRL keeps the last), then steps every sound area's note: OS7's
;; PLAY_SONGS and SOUND_MAN in one.
DO_SOUNDS = $E406

SOUNDS_NOISE = $E440

;; Sends one tone channel's note, or silence for an inactive area.
;; In: IX = the area, A = the channel's silence command, C = its attenuation bits, D = its frequency bits
OUT_TONE = $E456

OUT_TONE_ON = $E45F

SOUNDS_AREAS = $E465

SOUNDS_NEXT_AREA = $E46A

;; Points each channel's PTR_TO_S_ON_ word at the area playing on it (the area's channel bits pick it), or at
;; INACTIVE_AREA.
UPDATE_CHANNELS = $E47A

UPDATE_CHANNELS_NEXT = $E490

UPDATE_CHANNELS_SKIP = $E4AE

UPDATE_CHANNELS_DONE = $E4B5

;; EFFECT_OVER's code: ends a special effect, storing its next note's address and giving the area back its song
;; number, then loads the area's next note.
;; In: IX = the sound area, HL = the next note's address, DE = the song number's byte
DO_EFFECT_OVER = $E4B8

;; Steps one sound area, for SOUNDS: runs a special effect's routine, or steps the note's sweeps and, when the
;; note is over, loads the next.
;; In: IX = the sound area
PROCESS_AREA = $E4CD

PROCESS_AREA_SWEEP = $E4DC

PROCESS_AREA_NOTE_DONE = $E4E3

;; Loads the next note of the song in the sound area at IX: a rest, the song's end (which may repeat it), a special
;; effect, or a note of one of four types, copying its frequency, attenuation, duration and sweeps into the area.
;; In: IX = the sound area
NEXT_NOTE = $E4F2

NEXT_NOTE_NOT_REST = $E524

NEXT_NOTE_END = $E530

NEXT_NOTE_NOT_REPEAT = $E536

;; Where a special effect's routine returns when it starts: its routine is called again 7 bytes in.
NEXT_NOTE_EFFECT_RETURN = $E558

NEXT_NOTE_NOT_EFFECT = $E563

NEXT_NOTE_NOT_FIXED = $E58A

NEXT_NOTE_NOT_FREQ_SWEPT = $E5A8

NEXT_NOTE_ATN_SWEPT_SET = $E5B7

NEXT_NOTE_BOTH_SWEPT = $E5D2

NEXT_NOTE_SET_HEADER = $E5EC

NEXT_NOTE_STORE_HEADER = $E5FD

;; IX plus DE.
;; Out: DE = IX + DE, IY = the same
IX_PLUS_DE = $E603

;; Writes A to the sound chip, through SOUNDPORT.
;; In: A = the byte
OUT_SOUND = $E60D

;; FILE_QUERY's code: QUERY_FILE, but a name matches whatever its last character (the file's type letter).
FILE_QUERY = $E618

;; QUERY_FILE's code: finds file DE on device A and copies the first 23 bytes of its directory entry (all but
;; the date) to HL. FILE_QUERY's entry leaves the type letter out of the comparison (FILENAME_CMPS set from A); a
;; FILE_QUERY that fails leaves FILENAME_CMPS set, for later scans too.
;; In: A = the device, DE = the name (ending with ETX), HL = the 23 bytes
;; Out: A = 0 and zero set, with BC:DE = the file's first block; or an error and zero clear
QUERY_FILE = $E61B

QUERY_FILE_COMMON = $E61D

QUERY_FILE_SET_MATCH = $E624

QUERY_FILE_DONE = $E64D

;; SET_FILE's code: finds file DE on device A and writes 23 bytes from HL into its directory entry (all but the
;; date). The name is compared as FILENAME_CMPS says.
;; In: A = the device, DE = the name, HL = the 23 bytes
;; Out: A = 0 and zero set, or an error and zero clear
SET_FILE = $E651

SET_FILE_DONE = $E68A

;; MAKE_FILE's code: makes file HL on device A, BC:DE bytes long: its blocks are the bytes / 1024 + 1. It takes
;; the first deleted entry with enough blocks (all of them), or else cuts the blocks from the start of BLOCKS LEFT's,
;; whose entry moves one place on. In block 1 the volume's entry counts as deleted when its attribute's bit 2 is set
;; (the directory's block count with bit 7 set, as for 4-7 or 12-15 blocks), so a file can be made over it. A size
;; of 0 takes all the free blocks, without checking that the name is new. It works in the first FCB, whose buffer
;; holds the directory's blocks; USER_BUF is the high word of the blocks.
;; In: A = the device, HL = the name (ending with ETX), DE = the size in bytes' low word, BC = its high word
;; Out: A = 0 and zero set; or an error and zero clear: 6 (the name is taken, whatever its type letter), 11 (too big),
;; 12 (the directory is full), 13 (not enough free blocks, or no place left after the directory's last entry for
;; BLOCKS LEFT's), 14 (a bad name), 24 (no directory), or READ_BLOCK's or WRITE_BLOCK's
MAKE_FILE = $E690

MAKE_FILE_COUNT_BLOCKS = $E6B3

MAKE_FILE_READ_DIRECTORY = $E6D3

MAKE_FILE_NEXT_ENTRY = $E74C

MAKE_FILE_ENTRY = $E75C

MAKE_FILE_COMPARE_NAME = $E79C

MAKE_FILE_ENTRY_DONE = $E7AB

MAKE_FILE_DIRECTORY_END = $E7FD

MAKE_FILE_BLOCKS_LEFT = $E807

MAKE_FILE_REUSE_ENTRY = $E80E

MAKE_FILE_NEXT_DELETED = $E83C

MAKE_FILE_FIND_DELETED = $E84C

MAKE_FILE_FROM_FREE_BLOCKS = $E872

MAKE_FILE_ROOM_FOR_ENTRY = $E898

MAKE_FILE_SIZE_CHECK = $E8B0

MAKE_FILE_NEW_BLOCKS_LEFT = $E93E

MAKE_FILE_WRITE_DIRECTORY = $E971

MAKE_FILE_DONE = $E989

MAKE_FILE_TOO_BIG = $E992

MAKE_FILE_EXISTS = $E996

MAKE_FILE_FULL_DIRECTORY = $E99A

MAKE_FILE_FULL_TAPE = $E99E

;; Checks a file name: it must end with ETX within 12 characters, and not be empty.
;; In: HL = the name
;; Out: zero = set when it is good, with BC = its length with the ETX; else A = 14 and zero clear
CHECK_FILE_NAME = $E9A2

CHECK_FILE_NAME_NEXT = $E9A7

CHECK_FILE_NAME_BAD = $E9B0

CHECK_FILE_NAME_END = $E9B5

;; Fills in the directory entry at IY for MAKE_FILE: the name at USER_NAME, a user file's attribute ($10), the
;; blocks BLOCKS_REQ as its maximum length, a used length of 1, a last count of 0, and the date. The first block is
;; the entry's own.
;; In: IY = the entry
;; Out: zero = set, or A = 14 for a bad name
NEW_DIR_ENTRY = $E9BF

NEW_DIR_ENTRY_DONE = $E9FF

;; OPEN_FILE's code: opens file HL on device A in mode B in a free FCB (the second or third) and reads its first
;; block into the FCB's buffer, except in mode 2 (writing). The modes: 1 reading, 2 writing, 3 reading and writing, 4
;; running.
;; In: A = the device, HL = the name, B = the mode
;; Out: A = the file number (1 or 2) and zero set; or an error and zero clear: 7 (no free FCB), MODE_CHECK's, or
;; QUERY_FILE's or READ_BLOCK's
OPEN_FILE = $EA00

OPEN_FILE_FIND_FCB = $EA1C

OPEN_FILE_FOUND_FCB = $EA3E

OPEN_FILE_READ_FIRST = $EADC

OPEN_FILE_OPENED = $EAF3

OPEN_FILE_FAILED = $EAF8

OPEN_FILE_DONE = $EAFD

;; CLOSE_FILE's code: closes file A. When its buffer holds changes, it writes the buffer, then puts the FCB's first 23
;; bytes in the file's directory entry; then it frees the FCB.
;; In: A = the file number
;; Out: A = 0 and zero set; or an error and zero clear: 9 (no such open file), or WRITE_BLOCK's (the file stays open)
;; or SET_FILE's
CLOSE_FILE = $EB04

CLOSE_FILE_FIND_FCB = $EB18

CLOSE_FILE_FREE_FCB = $EB52

CLOSE_FILE_BAD_FNUM = $EB5C

CLOSE_FILE_FAILED = $EB65

;; RESET_FILE's code: goes back to the start of file A, writing a buffer that holds changes first. A file open for
;; writing starts again empty (a used length of 1, a last count of 0); otherwise its first block is read.
;; In: A = the file number
;; Out: A = 0 and zero set; or an error and zero clear: 9 (no such open file), or the block's
RESET_FILE = $EB6C

RESET_FILE_FIND_FCB = $EB82

RESET_FILE_REWIND = $EBAF

RESET_FILE_READ_FIRST = $EBEC

RESET_FILE_DONE = $EC00

RESET_FILE_BAD_FNUM = $EC07

RESET_FILE_FAILED = $EC10

;; READ_FILE's code: reads BC bytes of file A into HL, from where the last read stopped.
;; In: A = the file number, HL = the buffer, BC = the count
;; Out: A = 0 and zero set when all were read; or an error and zero clear, with BC = the bytes read: 10 at the file's
;; end (but BC = 0 when its last block holds no bytes, even after bytes from earlier blocks; and when the end cut a
;; read short, the place isn't moved on, so the next read gives the same bytes again), 9 (a file number other than 1
;; or 2), MODE_CHECK's (17 for a file that isn't open) or READ_BLOCK's
READ_FILE = $EC17

READ_FILE_FIND_FCB = $EC3B

READ_FILE_NEXT = $EC56

READ_FILE_NEXT_BLOCK = $EC90

READ_FILE_READ_BLOCK = $ECAB

READ_FILE_AGAIN = $ECE7

READ_FILE_FROM_BUFFER = $ECEA

READ_FILE_COPY_REST = $ED0A

READ_FILE_AT_LAST_BLOCK = $ED27

READ_FILE_LAST_BLOCK = $ED2B

READ_FILE_EOF = $ED6C

READ_FILE_RETURN_COUNT = $ED6E

;; Not reached: returns error 21 with zero clear.
READ_FILE_UNUSED = $ED76

READ_FILE_BAD_FNUM = $ED7F

READ_FILE_FAILED = $ED81

;; WRITE_FILE's code: writes BC bytes from HL to file A, from where the last write stopped, writing each block
;; as its buffer fills. In mode 3 the next block is read, and then all the bytes left are copied into its buffer
;; unchecked: more than 1K overruns it.
;; In: A = the file number, HL = the bytes, BC = the count
;; Out: A = 0 and zero set; or an error and zero clear: 10 when the file's blocks are full, 9 (a file number other
;; than 1 or 2), MODE_CHECK's (17 for a file that isn't open) or the block's
WRITE_FILE = $ED8F

WRITE_FILE_FIND_FCB = $EDB3

WRITE_FILE_FIND_BUFFER = $EDBE

WRITE_FILE_NEXT = $EDD1

WRITE_FILE_FILL_BUFFER = $EDE5

WRITE_FILE_BUFFER_FULL = $EE1C

WRITE_FILE_WRITE_BLOCK = $EE2B

WRITE_FILE_WRITE = $EE33

WRITE_FILE_NEXT_BLOCK = $EE72

WRITE_FILE_TO_BUFFER = $EE93

WRITE_FILE_BAD_FNUM = $EEBC

WRITE_FILE_FAILED = $EEBE

WRITE_FILE_DONE = $EEBF

;; SET_DATE's code: keeps the date for new files.
;; In: D = the year, C = the month, B = the day
SET_DATE = $EEC5

;; GET_DATE's code: gives the date SET_DATE kept.
;; Out: D = the year, C = the month, B = the day; A = 0 and zero set, or 4 and zero clear when it is all 0
GET_DATE = $EED4

GET_DATE_NONE = $EEE6

;; FMGR_INIT's code: sets up the file manager's three FCBs ($23 bytes each) at HL and their 1K buffers at DE,
;; all closed. The first is its own, for the directory; files get the other two.
;; In: HL = the FCBs, DE = the buffers
FMGR_INIT = $EEEA

FMGR_INIT_NEXT_FCB = $EEFE

;; SCAN_FOR_FILE's code: finds file HL in the directory of device A, reading it into the first FCB's buffer from
;; block 1 until the BLOCKS LEFT entry; deleted entries don't count. The name is compared as FILENAME_CMPS says. The
;; first FCB points at the entry, and FILE_COUNT gives its place (the volume's entry is 1).
;; In: A = the device, HL = the name
;; Out: A = 0 and zero set, with BC:DE = the file's first block; or an error and zero clear: 5 (no such file), 24 (no
;; directory), or READ_BLOCK's
SCAN_FOR_FILE = $EF0B

SCAN_FOR_FILE_NEXT_BLOCK = $EF86

SCAN_FOR_FILE_ENTRY = $EFD1

SCAN_FOR_FILE_EXACT = $EFF6

SCAN_FOR_FILE_COMPARED = $EFF9

SCAN_FOR_FILE_NEXT_ENTRY = $EFFB

SCAN_FOR_FILE_FOUND = $F010

SCAN_FOR_FILE_FAILED = $F026

SCAN_FOR_FILE_NO_FILE = $F02C

;; Checks that the volume entry at IY has a directory: its DIR_CHECK bytes are $55, $AA, $00, $FF.
;; In: IY = the volume entry
;; Out: A = 0 and zero set, or 24 and zero clear
CHECK_DIRECTORY = $F035

CHECK_DIRECTORY_NEXT = $F03E

CHECK_DIRECTORY_DONE = $F04A

CHECK_DIRECTORY_BAD = $F04F

;; Compares two file names, up to their ETX or 12 characters. The $E6 here is AND $37 with the SCF of
;; COMPARE_NAME_ANY_TYPE, clearing carry; COMPARE_NAME_ANY_TYPE lets the two names' last characters (the type
;; letters) differ.
;; In: HL = one name, DE = the other
;; Out: A = 0 and zero set when they are the same; else A = 8 and zero clear
COMPARE_NAME = $F053

COMPARE_NAME_ANY_TYPE = $F054

COMPARE_NAME_NEXT = $F05B

COMPARE_NAME_DIFFERENT = $F06B

COMPARE_NAME_END = $F077

COMPARE_NAME_CHECK_END = $F078

COMPARE_NAME_SAME = $F07D

COMPARE_NAME_NOT_SAME = $F082

;; CHECK_FCB's code: finds the open file named HL; but when file 1 is open and its name is the start of HL's,
;; it gives 5 without looking at file 2.
;; In: HL = the name
;; Out: A = its file number, B = its mode, HL = its FCB, zero set; or A = 5 and zero clear
CHECK_FCB = $F089

CHECK_FCB_NEXT = $F091

CHECK_FCB_COMPARE = $F0AC

CHECK_FCB_NOT_THIS = $F0B7

CHECK_FCB_NONE = $F0BE

CHECK_FCB_NAME_END = $F0C4

CHECK_FCB_DONE = $F0D5

;; MODE_CHECK's code: checks that the mode of the FCB at IX is 1-4 and that the attribute at HL (an FCB or entry)
;; allows it (MODE_PROTECTIONS).
;; In: IX = the FCB, HL = the attribute's FCB or entry
;; Out: A = 0 and zero set; or an error and zero clear: 17 (a bad mode), 20 (protected)
MODE_CHECK = $F0D9

MODE_CHECK_ATTRIBUTE = $F0F1

MODE_CHECK_PROTECTED = $F100

MODE_CHECK_BAD_MODE = $F104

MODE_CHECK_DONE = $F106

;; For modes 1-4, the attribute bit that forbids it: read protection, write protection, bit 7 (permanent
;; protection, which DELETE_FILE also keeps), and run protection.
MODE_PROTECTIONS = $F10B

;; RENAME_FILE's code: renames file DE on device A to HL. When a file is already named HL, it renames nothing but
;; returns A = 0 with zero set.
;; In: A = the device, DE = the name, HL = the new name
;; Out: A = 0 and zero set, or an error and zero clear
RENAME_FILE = $F10F

RENAME_FILE_DONE = $F148

;; The code of the DELETE_FILE entry: marks file HL on device A deleted, unless its attribute's bit 7 protects it.
;; ADAMTRM gives this entry's address to TRIM_FILE.
;; In: A = the device, HL = the name
;; Out: A = 0 and zero set; or an error and zero clear: 16 (protected), or QUERY_FILE's or SET_FILE's
DELETE_FILE = $F14E

DELETE_FILE_PROTECTED = $F174

DELETE_FILE_DONE = $F177

;; READ_BLOCK's code: reads block BC:DE of device A into HL: tries twice (once on a timeout), asks the device's
;; status and its drive's (DRIVE_STATUS), then reads again, twice at most.
;; In: A = the device (its drive in the high nibble), DE = the block's low word, BC = its high word, HL = the buffer
;; Out: A = $80 (the DCB's done status) and zero set; or an error and zero clear (22 for the device's); but when both
;; first tries fail, A = 22 with zero set, which callers that test zero take for success
READ_BLOCK = $F17B

READ_BLOCK_TRY = $F188

READ_BLOCK_STATUS = $F19D

READ_BLOCK_REQUEST_STATUS = $F19F

READ_BLOCK_CHECK_STATUS = $F1AE

READ_BLOCK_RETRY = $F1C5

READ_BLOCK_FAILED = $F1D6

READ_BLOCK_DONE = $F1D7

READ_BLOCK_DEVICE_ERROR = $F1DA

;; WRITE_BLOCK's code: writes HL to block BC:DE of device A: tries twice (once on a timeout), then asks the
;; device's status and its drive's (DRIVE_STATUS).
;; In: A = the device (its drive in the high nibble), DE = the block's low word, BC = its high word, HL = the bytes
;; Out: A = 0 and zero set, or 22 and zero clear; but when both tries fail, A = 22 with zero set, which callers that
;; test zero take for success
WRITE_BLOCK = $F1E6

WRITE_BLOCK_TRY = $F1EF

WRITE_BLOCK_STATUS = $F204

WRITE_BLOCK_REQUEST_STATUS = $F206

WRITE_BLOCK_CHECK_STATUS = $F215

WRITE_BLOCK_DEVICE_ERROR = $F21E

WRITE_BLOCK_DONE = $F220

;; The status of drive A's medium, from its DCB's DCB_NODE_TYPE byte: the low nibble for drive 0, the high for
;; the others.
;; In: A = the device, IY = its DCB
;; Out: A = the status
DRIVE_STATUS = $F225

DRIVE_STATUS_HIGH = $F238

DRIVE_STATUS_DONE = $F240

;; The code of the TRIM_FILE entry: cuts file DE on device A to its used length. The freed blocks go to BLOCKS
;; LEFT only when the file's entry is just before its entry. When the file's entry isn't the last of its directory
;; block, its date is rewritten with FCB_BUFFER's last three bytes: stale bytes,
;; which QUERY_FILE doesn't fill. ADAMTRM gives this entry's address to DELETE_FILE.
;; In: A = the device, DE = the name
;; Out: A = 0 and zero set, or an error and zero clear
TRIM_FILE = $F241

TRIM_FILE_FIND_BLOCK = $F277

TRIM_FILE_LAST_IN_BLOCK = $F29E

TRIM_FILE_GROW_HOLE = $F2DA

TRIM_FILE_WRITE_DIRECTORY = $F2FA

TRIM_FILE_DONE = $F311

TRIM_FILE_FAILED = $F31A

;; INIT_TAPE_DIR's code: writes a new directory on device A: block 1 with the volume's entry (name HL, DE blocks, C
;; blocks of directory), BOOT (block 0), DIRECTORY (blocks 1 to C) and BLOCKS LEFT (the rest), then empty blocks 2 to
;; C.
;; In: A = the device, HL = the volume's name, DE = its blocks, C = the directory's blocks
;; Out: A = 0 and zero set, or WRITE_BLOCK's error and zero clear
INIT_TAPE_DIR = $F323

INIT_TAPE_DIR_NAME = $F346

INIT_TAPE_DIR_NAME_END = $F353

INIT_TAPE_DIR_NEXT_BLOCK = $F39D

INIT_TAPE_DIR_DONE = $F3A8

INIT_TAPE_DIR_RETURN = $F3A9

;; Clears the first FCB's 1K buffer.
CLEAR_FCB_DATA = $F3AF

;; Writes the first FCB's buffer to block SECTOR_NO of DEVICE_ID.
;; Out: A = 0 and zero set, or WRITE_BLOCK's error
WRITE_DIR_BLOCK = $F3C5

;; INIT_TAPE_DIR's first four directory entries, 26 bytes each: the volume (its name filled in; attribute $80,
;; then DIR_CHECK and the size).
DIRECTORY_TEMPLATE = $F3DA

;; BOOT: the boot block, block 0.
TEMPLATE_BOOT = $F3F4

;; DIRECTORY: from block 1; INIT_TAPE_DIR fills in its blocks.
TEMPLATE_DIRECTORY = $F40E

;; BLOCKS LEFT: the free blocks, after the directory; INIT_TAPE_DIR fills in where. MAKE_FILE and TRIM_FILE also
;; use its name. Its date bytes are $57, $07, $11.
TEMPLATE_BLOCKS_LEFT = $F428

;; The code of the entries POSIT_FILE, EOS_1, EOS_2, EOS_3 and CYA, which this EOS doesn't have.
;; Out: A = 23 and zero clear
NO_SUCH_ENTRY = $F442

;; FIND_DCB's code (also GET_DCB_ADDR's): finds the DCB of device A among the current PCB's.
;; In: A = the device (its low nibble)
;; Out: IY = its DCB, A = the device and zero set; or A = 1 and zero clear
FIND_DCB = $F446

FIND_DCB_NEXT = $F45F

FIND_DCB_FOUND = $F46A

FIND_DCB_NONE = $F46D

FIND_DCB_DONE = $F470

;; REQUEST_STATUS's code: has device A's DCB ask for its status, and waits for the answer.
;; In: A = the device
;; Out: A = the DCB's status, zero = set when it is $80 (done); or A = 1 and zero clear (no DCB); IY = the DCB
REQUEST_STATUS = $F473

REQUEST_STATUS_WAIT = $F47C

REQUEST_STATUS_DONE = $F487

;; RD_DEV_DEP_STAT's code: device A's device-dependent status, its DCB's DCB_NODE_TYPE byte.
;; In: A = the device
;; Out: A = the status and zero set; or A = 1 and zero clear
RD_DEV_DEP_STAT = $F488

RD_DEV_DEP_STAT_DONE = $F493

;; Checks that the DCB at IY is free for a command: its status byte is 0 or done (bit 7 set).
;; In: IY = the DCB
;; Out: A = A and zero set; or A = 2 and zero clear
CHECK_DCB_FREE = $F496

CHECK_DCB_FREE_YES = $F4A5

CHECK_DCB_FREE_BUSY = $F4A9

CHECK_DCB_FREE_DONE = $F4AC

;; Checks that the DCB at IY has a command: its status byte isn't 0.
;; In: IY = the DCB
;; Out: A = 0 and zero set; or A = 3 and zero clear
CHECK_DCB_ACTIVE = $F4AE

CHECK_DCB_ACTIVE_YES = $F4B8

;; RD_KBD's code: waits for a key from the keyboard (forever, if its DCB has no command).
;; Out: A = the key and zero set; or an error and zero clear
RD_KBD = $F4BA

RD_KBD_WAIT = $F4C2

RD_KBD_DONE = $F4C8

;; REQ_KBD_STAT's code: REQUEST_STATUS for the keyboard (device 1).
REQ_KBD_STAT = $F4CB

;; START_RD_KBD's code: asks the keyboard for a key, into KEYBOARD_BUFFER.
;; Out: zero = set when asked; else A = the error
START_RD_KBD = $F4D0

;; END_RD_KBD's code: checks for the key START_RD_KBD asked for; when the keyboard has none ($8C), asks again.
;; Out: carry = clear while waiting; set when done, with zero set and A = the key, or zero clear and A = the error; but
;; A = 3 (the DCB has no command) comes back with carry clear, as if waiting
END_RD_KBD = $F4E0

END_RD_KBD_ERROR = $F4F2

END_RD_KBD_KEY = $F4F5

END_RD_KBD_AGAIN = $F4FA

END_RD_KBD_DONE = $F4FB

;; PR_CH's code: prints character A, through PRINT_BUFFER and PR_BUFF.
;; In: A = the character
;; Out: zero = set when printed; else A = the error
PR_CH = $F4FC

;; PR_BUFF's code: prints the text at HL up to its ETX, 16 characters at a time, sending each again while the
;; printer answers $86 (busy).
;; In: HL = the text
;; Out: zero = set when printed; else A = the error
PR_BUFF = $F515

PR_BUFF_NEXT_PART = $F526

PR_BUFF_FIND_END = $F52B

PR_BUFF_WRITE_PART = $F538

PR_BUFF_PART_DONE = $F545

PR_BUFF_LAST_PART = $F548

PR_BUFF_WRITE_LAST = $F54D

PR_BUFF_DONE = $F558

;; Not reached: the same as START_PR_CH.
START_PR_CH_UNUSED = $F55E

;; START_PR_CH's code: starts printing character A, through PRINT_BUFFER and START_PR_BUFF.
;; In: A = the character
;; Out: zero = set when started; else A = the error
START_PR_CH = $F56D

;; END_PR_CH's code: END_PR_BUFF.
END_PR_CH = $F57C

;; START_PR_BUFF's code: starts printing the text at HL up to its ETX; only its first 16 characters.
;; In: HL = the text
;; Out: zero = set when started; else A = the error
START_PR_BUFF = $F580

START_PR_BUFF_FIND_END = $F596

START_PR_BUFF_LAST_PART = $F5AA

START_PR_BUFF_DONE = $F5B2

;; END_PR_BUFF's code: checks the printing START_PR_BUFF started; when the printer answered $86 (busy), sends
;; it again.
;; Out: carry = clear while printing; set when done, with zero set, or zero clear and A = the error; but A = 3 (the
;; DCB has no command) comes back with carry clear, as if printing
END_PR_BUFF = $F5B8

END_PR_BUFF_DONE = $F5CF

;; REQ_PR_STAT's code: REQUEST_STATUS for the printer (device 2).
REQ_PR_STAT = $F5D2

;; REQ_TAPE_STAT's code: REQUEST_STATUS for the Data Pack (device 8).
REQ_TAPE_STAT = $F5D7

;; CONS_INIT's code: sets up the console's window: C + 1 lines of B + 1 columns from column D of line E, in the
;; name table at HL, with the cursor (an underline) at its top left.
;; In: B = the columns - 1, C = the lines - 1, D = the left column, E = the top line, HL = the name table's address
CONS_INIT = $F5DC

;; CONS_OUT's code: writes character A to the console: a control character of CONS_CONTROLS does its action,
;; any other is shown at the cursor (CONS_DISP).
;; In: A = the character, DE = the column and line for $1C
CONS_OUT = $F60A

;; CONS_DISP's code: shows character A at the cursor and moves the cursor on, to the next line at the window's
;; edge, scrolling at the bottom. The character under the cursor is kept in OLDCHAR_.
;; In: A = the character
CONS_DISP = $F627

CONS_DISP_CHARACTER = $F62F

CONS_MOVE_CURSOR = $F650

CONS_READ_UNDER_CURSOR = $F653

CONS_SHOW_CURSOR = $F656

CONS_DONE = $F65B

;; Return ($0D): the cursor goes to the line's start.
CONS_RETURN = $F664

;; Up ($A0): the cursor goes up a line, but not above the window.
CONS_UP = $F673

CONS_RESTORE_AND_MOVE = $F67D

;; Line feed ($0A) and down ($A2): the cursor goes down a line; at the bottom a line feed scrolls.
CONS_DOWN = $F683

CONS_DOWN_AT_BOTTOM = $F690

;; Right ($A1): the cursor goes right, or to the next line's start; not past the bottom right.
CONS_RIGHT = $F69E

CONS_RIGHT_AT_EDGE = $F6AB

;; Backspace ($08) and left ($A3): the cursor goes left, or to the line above's end; not past the top left.
CONS_LEFT = $F6B9

CONS_LEFT_AT_EDGE = $F6C6

;; Form feed ($0C): clears the window, the cursor at its top left.
CONS_CLEAR = $F6D4

;; $80: the cursor goes to the window's top left.
CONS_HOME = $F6E3

;; $16: erases from the cursor to the line's end.
CONS_ERASE_LINE = $F6EC

;; $18: erases from the cursor to the window's end.
CONS_ERASE_SCREEN = $F6F2

;; $1C: the cursor goes to column D, line E, when that is in the window.
CONS_GOTO = $F710

CONS_GOTO_X_MIN_OK = $F719

CONS_GOTO_X_MAX_OK = $F722

CONS_GOTO_Y_MIN_OK = $F72B

CONS_GOTO_IN_WINDOW = $F734

;; Fills B bytes at HL with spaces.
;; In: HL = the bytes, B = the count
FILL_SPACES = $F738

;; Fills LINEBUFFER_ with 32 spaces.
CLEAR_LINE_BUFFER = $F73C

FILL_SPACES_HL = $F743

FILL_SPACES_NEXT = $F745

;; Clears B lines of the window's width from column H of line L.
;; In: B = the lines, H = the column, L = the first line
CLEAR_LINES = $F74C

CLEAR_LINES_NEXT = $F753

;; Erases from the cursor to the line's end, and leaves OLDCHAR_ a space.
ERASE_TO_END_OF_LINE = $F766

;; Reads the line from the cursor to the window's edge into LINEBUFFER_.
;; Out: C = the characters, DE = the cursor's address, HL = LINEBUFFER_, B = 0
READ_REST_OF_LINE = $F779

;; Scrolls the window up a line, clearing its bottom line.
SCROLL_UP = $F794

SCROLL_UP_NEXT_LINE = $F7A4

;; Puts OLDCHAR_ back under the cursor.
RESTORE_UNDER_CURSOR = $F7D7

;; Shows character A at the cursor.
;; In: A = the character
PUT_AT_CURSOR = $F7DA

;; Reads the character at the cursor into OLDCHAR_; READ_AT_POSITION at column H, line L.
READ_AT_CURSOR = $F7ED

READ_AT_POSITION = $F7F0

;; A screen position's address in the name table.
;; In: H = the column, L = the line
;; Out: DE = the address
NAME_ADDRESS = $F7FC

;; The control characters CONS_OUT acts on: backspace, return, line feed, form feed, $80, $16, $18, $1C and the
;; arrow keys up ($A0), down ($A2), left ($A3) and right ($A1).
CONS_CONTROLS = $F80E

;; Their actions, in the opposite order: CPIR leaves BC = the characters after the one found.
CONS_HANDLERS = $F81A

;; EOS_START's code: starts the Adam. It clears EOS's RAM from CLEAR_RAM_START, sets REV_NUM to 5, takes the
;; ports from OS7, turns the sound off, clears the video RAM, sets the memory to MEM_CNFG01 (all RAM), sets up AdamNet
;; and the file manager (FCBs at $D390, buffers at $D400), and boots from the first of disk 4, disk 5 and the Data Pack
;; (its drive 0, then 1) whose medium status is below 3: its block 0 is read to BOOT_BLOCK and run with B = the device.
;; With none it goes to SmartWriter (GOTO_WP). A disk's read is tried until it works, the Data Pack's again only after
;; a time-out ($9B); its other errors go to SmartWriter.
EOS_START = $F832

EOS_START_TRY_DISK_2 = $F886

EOS_START_TRY_TAPE = $F89D

EOS_START_NO_BOOT = $F8C2

EOS_START_TAPE_1 = $F8C5

EOS_START_SET_DEVICE = $F8C8

EOS_START_READ_BOOT = $F8CB

EOS_START_RUN_BOOT = $F8EF

;; HARD_INIT's code: puts the PCB at PCB, resets AdamNet, waits, clears the PCB and its DCBs, synchronizes with
;; the master 6801 (SYNC, until it works) and finds the devices (SCAN_ACTIVE).
HARD_INIT = $F8F6

HARD_INIT_SYNC = $F914

;; SOFT_INIT's code: HARD_INIT with the PCB at HL.
;; In: HL = the PCB
SOFT_INIT = $F922

SOFT_INIT_SYNC = $F93D

;; HARD_RESET_NET's code: resets AdamNet's devices, holding the reset port's bits a moment.
;; Out: A = 0, C = NET_RESET_PORT
HARD_RESET_NET = $F94B

HARD_RESET_NET_WAIT = $F955

;; The code of the DLY_AFT_HRD_RES entry, the delay after AdamNet's reset: its counts are 1, so it loops once.
DLY_AFT_HRD_RES = $F95F

DLY_AFT_HRD_RES_OUTER = $F963

DLY_AFT_HRD_RES_INNER = $F966

;; SYNC's code: synchronizes with the master 6801 through the PCB: its SYNC1 command (1), then SYNC2 (2), each
;; answered with bit 7 set, and gives the PCB's address in its own bytes 1-2. No DCBs are counted.
;; Out: A = 0 and zero set; or A = 18 or 19 (no answer to SYNC1, SYNC2) and zero clear
SYNC = $F970

SYNC_WAIT_1 = $F986

SYNC_CHECK_1 = $F995

SYNC_WAIT_2 = $F9A5

SYNC_CHECK_2 = $F9B4

SYNC_DONE = $F9C5

;; SCAN_ACTIVE's code: clears the DCBs and asks devices 1-15 for their status, keeping a DCB for each that
;; answers; the PCB's byte 3 counts them.
SCAN_ACTIVE = $F9CB

SCAN_ACTIVE_NEXT = $F9F6

SCAN_ACTIVE_WAIT = $F9FE

SCAN_ACTIVE_FOUND = $FA16

SCAN_ACTIVE_DONE = $FA27

;; RELOC_PCB's code: tells the master 6801 the PCB's new address HL (command 3), waits for the answer ($83), and
;; keeps it in CURRENT_PCB. It copies no bytes: the caller moves the PCB.
;; In: HL = the new PCB
RELOC_PCB = $FA2F

RELOC_PCB_WAIT = $FA3F

;; GET_PCB_ADDR's code.
;; Out: IY = the current PCB
GET_PCB_ADDR = $FA4C

;; SOFT_RES_KBD's code: SOFT_RES_DEV for the keyboard (device 1).
SOFT_RES_KBD = $FA51

;; SOFT_RES_PR's code: SOFT_RES_DEV for the printer (device 2).
SOFT_RES_PR = $FA55

;; SOFT_RES_TAPE's code: SOFT_RES_DEV for the Data Pack (device 8).
SOFT_RES_TAPE = $FA59

;; SOFT_RES_DEV's code: resets device A (DCB command 2) and waits for the answer.
;; In: A = the device
;; Out: A = the DCB's status, zero = set when it is $80; or an error and zero clear
SOFT_RES_DEV = $FA5D

SOFT_RES_DEV_WAIT = $FA6D

SOFT_RES_DEV_DONE = $FA78

;; RD_KBD_RET_CODE's code: RD_RET_CODE for the keyboard.
RD_KBD_RET_CODE = $FA7B

;; RD_PR_RET_CODE's code: RD_RET_CODE for the printer.
RD_PR_RET_CODE = $FA7F

;; RD_TAPE_RET_CODE's code: RD_RET_CODE for the Data Pack.
RD_TAPE_RET_CODE = $FA83

;; The code of the entry at $FC75 (RD_RET_CODE, a name read from a poor copy of ADAMTRM, where its place in the
;; alphabetical list, between RD_PR_RET_CODE and RD_TAPE_RET_CODE, fits it): device A's DCB's
;; status byte.
;; In: A = the device
;; Out: A = the status and zero set; or A = 1 and zero clear
RD_RET_CODE = $FA87

RD_RET_CODE_DONE = $FA91

;; GOTO_WP's code: switches the memory to MEM_CNFG00 (SmartWriter's ROM) and starts SmartWriter.
GOTO_WP = $FA94

;; READ_EOS's code: does nothing.
READ_EOS = $FA9D

;; RD_1_BLOCK's code: reads block BC:DE of device A into HL and waits for the end (forever, if its DCB has no command).
;; In: A = the device (its drive in the high nibble), DE = the block's low word, BC = its high word, HL = the buffer
;; Out: A = the DCB's status and zero set when it is $80; or an error and zero clear
RD_1_BLOCK = $FA9E

RD_1_BLOCK_WAIT = $FAA6

RD_1_BLOCK_DONE = $FAAD

;; WR_1_BLOCK's code: writes HL to block BC:DE of device A and waits for the end (forever, if its DCB has no command).
;; In: A = the device (its drive in the high nibble), DE = the block's low word, BC = its high word, HL = the bytes
;; Out: A = the DCB's status and zero set when it is $80; or an error and zero clear
WR_1_BLOCK = $FAB2

WR_1_BLOCK_WAIT = $FABA

WR_1_BLOCK_DONE = $FAC1

;; START_RD_1_BLOCK's code: starts reading block BC:DE of device A into HL (DCB command 4).
;; In: A = the device, DE = the block's low word, BC = its high word, HL = the buffer
;; Out: zero = set when started; else A = the error
START_RD_1_BLOCK = $FAC6

START_RD_1_BLOCK_DONE = $FADC

;; END_RD_1_BLOCK's code: checks the read START_RD_1_BLOCK started.
;; In: A = the device
;; Out: carry = clear while busy; set when done, with zero set when the status is $80, else A = the status or error;
;; but A = 3 (the DCB has no command) comes back with carry clear, as if busy
END_RD_1_BLOCK = $FAE2

END_RD_1_BLOCK_DONE = $FAFC

;; START_WR_1_BLOCK's code: starts writing HL to block BC:DE of device A (DCB command 3).
;; In: A = the device, DE = the block's low word, BC = its high word, HL = the bytes
;; Out: zero = set when started; else A = the error
START_WR_1_BLOCK = $FAFF

START_WR_1_BLOCK_DONE = $FB15

;; END_WR_1_BLOCK's code: checks the write START_WR_1_BLOCK started.
;; In: A = the device
;; Out: carry = clear while busy; set when done, with zero set when the status is $80, else A = the status or error;
;; but A = 3 (the DCB has no command) comes back with carry clear, as if busy
END_WR_1_BLOCK = $FB1B

END_WR_1_BLOCK_DONE = $FB35

;; Sets the DCB at IY for a block: the drive (A's high nibble), the buffer HL, the device's maximum message as its
;; length, and the block BC:DE.
;; In: IY = the DCB, A = the device, DE = the block's low word, BC = its high word, HL = the buffer
SET_BLOCK_DCB = $FB38

;; Reads BC bytes from character device A into DE and waits for the end (forever,
;; if its DCB has no command). No entry of the jump table leads here.
;; In: A = the device, DE = the buffer, BC = the count
;; Out: A = the DCB's status and zero set when it is $80; or an error and zero clear
RD_CH_DEV = $FB64

RD_CH_DEV_WAIT = $FB6C

RD_CH_DEV_DONE = $FB74

;; WR_CH_DEV's code: writes BC bytes from HL to character device A and waits for the end (forever,
;; if its DCB has no command).
;; In: A = the device, HL = the bytes, BC = the count
;; Out: A = the DCB's status and zero set when it is $80; or an error and zero clear
WR_CH_DEV = $FB75

WR_CH_DEV_WAIT = $FB7D

WR_CH_DEV_DONE = $FB85

;; START_RD_CH_DEV's code: starts reading BC bytes from character device A into DE (DCB command 4).
;; In: A = the device, DE = the buffer, BC = the count
;; Out: zero = set when started; else A = the error
START_RD_CH_DEV = $FB86

START_RD_CH_DEV_DONE = $FBA2

;; END_RD_CH_DEV's code: checks the read START_RD_CH_DEV started.
;; In: A = the device
;; Out: carry = clear while busy; set when done, with zero set when the status is $80, else A = the status or error;
;; but A = 3 (the DCB has no command) comes back with carry clear, as if busy
END_RD_CH_DEV = $FBA5

END_RD_CH_DEV_DONE = $FBBF

;; START_WR_CH_DEV's code: starts writing BC bytes from HL to character device A (DCB command 3).
;; In: A = the device, HL = the bytes, BC = the count
;; Out: zero = set when started; else A = the error
START_WR_CH_DEV = $FBC2

START_WR_CH_DEV_DONE = $FBDE

;; END_WR_CH_DEV's code: checks the write START_WR_CH_DEV started.
;; In: A = the device
;; Out: carry = clear while busy; set when done, with zero set when the status is $80, else A = the status or error;
;; but A = 3 (the DCB has no command) comes back with carry clear, as if busy
END_WR_CH_DEV = $FBE1

END_WR_CH_DEV_DONE = $FBFB

;; The vectors for RST $08 to RST $38 (VECTOR_08H to VECTOR_38H), three bytes each: RET, until a program puts
;; its own jump there.
INT_VCTR_TBL = $FBFF

VECTOR_08H = $FBFF

VECTOR_10H = $FC02

VECTOR_18H = $FC05

VECTOR_20H = $FC08

VECTOR_28H = $FC0B

VECTOR_30H = $FC0E

VECTOR_38H = $FC11

;; The vector for the NMI: RETN.
VECTOR_66H = $FC14

MEM_CNFG00 = $FC17

;; The memory maps for SWITCH_MEM, by their numbers (also MEM_CNFG00): MEM_CNFG00 to MEM_CNFG0F hold 0 to 15.
SWITCH_TABLE = $FC17

MEM_CNFG01 = $FC18

MEM_CNFG02 = $FC19

MEM_CNFG03 = $FC1A

MEM_CNFG04 = $FC1B

MEM_CNFG05 = $FC1C

MEM_CNFG06 = $FC1D

MEM_CNFG07 = $FC1E

MEM_CNFG08 = $FC1F

MEM_CNFG09 = $FC20

MEM_CNFG0A = $FC21

MEM_CNFG0B = $FC22

MEM_CNFG0C = $FC23

MEM_CNFG0D = $FC24

MEM_CNFG0E = $FC25

MEM_CNFG0F = $FC26

MEM_SWITCH_PORT = $FC27

;; The memory map's port (also MEM_SWITCH_PORT), the first of the ports EOS uses.
PORT_TABLE = $FC27

;; AdamNet's reset port.
NET_RESET_PORT = $FC28

;; The video display processor's control port (PORT_COLLECTION copies it and those after it from OS7).
VDP_CTRL_PORT = $FC29

;; The video display processor's data port.
VDP_DATA_PORT = $FC2A

;; The first controller's port.
CONTROLLER_0_PORT = $FC2B

;; The second controller's port.
CONTROLLER_1_PORT = $FC2C

;; The port that sets the controllers to their keypads.
STROBE_SET_PORT = $FC2D

;; The port that sets the controllers to their joysticks.
STROBE_RESET_PORT = $FC2E

;; The sound chip's port.
SOUNDPORT = $FC2F

;; EOS's jump table: the entries programs call, whose addresses stay put. Their names are the ADAM Technical
;; Reference Manual's (ADAMTRM 4.1.7), read from a poor copy: _DLY_AFT_HRD_RES and _RD_RET_CODE are best guesses
;; (each fits its place in the manual's alphabetical list), and where the code shows ADAMTRM's pairing of names and
;; addresses wrong (DELETE_FILE and TRIM_FILE, SET_DATE and GET_DATE) the names follow the code. _EOS_START starts EOS.
_EOS_START = $FC30

_CONS_DISP = $FC33

_CONS_INIT = $FC36

_CONS_OUT = $FC39

;; The delay after AdamNet's reset (a short one); ADAMTRM's name for it is hard to read in the copy,
;; so this one is a guess.
_DLY_AFT_HRD_RES = $FC3C

_END_PR_BUFF = $FC3F

_END_PR_CH = $FC42

_END_RD_1_BLOCK = $FC45

_END_RD_CH_DEV = $FC48

_END_RD_KBD = $FC4B

_END_WR_1_BLOCK = $FC4E

_END_WR_CH_DEV = $FC51

_FIND_DCB = $FC54

_GET_DCB_ADDR = $FC57

_GET_PCB_ADDR = $FC5A

_HARD_INIT = $FC5D

_HARD_RESET_NET = $FC60

_PR_BUFF = $FC63

_PR_CH = $FC66

_RD_1_BLOCK = $FC69

_RD_KBD = $FC6C

_RD_KBD_RET_CODE = $FC6F

_RD_PR_RET_CODE = $FC72

;; Device A's DCB status; ADAMTRM's name for it is hard to read in the copy, so this one is a guess.
_RD_RET_CODE = $FC75

_RD_TAPE_RET_CODE = $FC78

_RELOC_PCB = $FC7B

_REQUEST_STATUS = $FC7E

_REQ_KBD_STAT = $FC81

_REQ_PR_STAT = $FC84

_REQ_TAPE_STAT = $FC87

_SCAN_ACTIVE = $FC8A

_SOFT_INIT = $FC8D

_SOFT_RES_DEV = $FC90

_SOFT_RES_KBD = $FC93

_SOFT_RES_PR = $FC96

_SOFT_RES_TAPE = $FC99

_START_PR_BUFF = $FC9C

_START_PR_CH = $FC9F

_START_RD_1_BLOCK = $FCA2

_START_RD_CH_DEV = $FCA5

_START_RD_KBD = $FCA8

_START_WR_1_BLOCK = $FCAB

_START_WR_CH_DEV = $FCAE

_SYNC = $FCB1

_WR_1_BLOCK = $FCB4

_WR_CH_DEV = $FCB7

_FMGR_INIT = $FCBA

_INIT_TAPE_DIR = $FCBD

_OPEN_FILE = $FCC0

_CLOSE_FILE = $FCC3

_RESET_FILE = $FCC6

_MAKE_FILE = $FCC9

_QUERY_FILE = $FCCC

_SET_FILE = $FCCF

_READ_FILE = $FCD2

_WRITE_FILE = $FCD5

;; Sets the date (SET_DATE's code); ADAMTRM names this address _GET_DATE.
_SET_DATE = $FCD8

;; Gets the date (GET_DATE's code); ADAMTRM names this address _SET_DATE.
_GET_DATE = $FCDB

_RENAME_FILE = $FCDE

;; Deletes a file (DELETE_FILE's code); ADAMTRM names this address _TRIM_FILE.
_DELETE_FILE = $FCE1

_RD_DEV_DEP_STAT = $FCE4

_GOTO_WP = $FCE7

_READ_EOS = $FCEA

;; Trims a file (TRIM_FILE's code); ADAMTRM names this address _DELETE_FILE.
_TRIM_FILE = $FCED

_CHECK_FCB = $FCF0

_READ_BLOCK = $FCF3

_WRITE_BLOCK = $FCF6

_MODE_CHECK = $FCF9

_SCAN_FOR_FILE = $FCFC

_FILE_QUERY = $FCFF

_POSIT_FILE = $FD02

_EOS_1 = $FD05

_EOS_2 = $FD08

_EOS_3 = $FD0B

CYA = $FD0E

PORT_COLLECTION = $FD11

SWITCH_MEM = $FD14

PUT_ASCII = $FD17

WRITE_VRAM = $FD1A

READ_VRAM = $FD1D

WRITE_REGISTER = $FD20

READ_REGISTER = $FD23

FILL_VRAM = $FD26

INIT_TABLE = $FD29

PUT_VRAM = $FD2C

GET_VRAM = $FD2F

CALC_OFFSET = $FD32

PX_TO_PTRN_POS = $FD35

LOAD_ASCII = $FD38

WR_SPR_ATTRIBUTE = $FD3B

POLLER = $FD3E

UPDATE_SPINNER = $FD41

DECLSN = $FD44

DECMSN = $FD47

MSNTOLSN = $FD4A

ADD816 = $FD4D

SOUND_INIT = $FD50

TURN_OFF_SOUND = $FD53

PLAY_IT = $FD56

SOUNDS = $FD59

EFFECT_OVER = $FD5C

;; Where EOS_START starts clearing EOS's RAM, CLEAR_RAM_SIZE + 1 bytes; also REV_NUM.
CLEAR_RAM_START = $FD60

REV_NUM = $FD60

;; The video display processor's registers 0 and 1, as WRITE_REGISTER last wrote them.
VDP_MODE_WORD = $FD61

;; The status READ_REGISTER last read.
VDP_STATUS_BYTE = $FD63

SPRITEATTRTBL = $FD64

;; The video RAM addresses INIT_TABLE keeps, a word for each table: SPRITEATTRTBL (also here), SPRITEGENTBL,
;; PATTRNNAMETBL, PATTRNGENTBL and COLORTABLE.
VRAM_ADDR_TABLE = $FD64

SPRITEGENTBL = $FD66

PATTRNNAMETBL = $FD68

PATTRNGENTBL = $FD6A

COLORTABLE = $FD6C

;; The memory map SWITCH_MEM last set.
CUR_BANK = $FD6E

;; The device EOS booted from.
DEFAULT_BT_DEV = $FD6F

;; The PCB's address.
CURRENT_PCB = $FD70

;; The device WR_CH_DEV, RD_CH_DEV and INIT_TAPE_DIR work with.
DEVICE_ID = $FD72

;; CLOSE_FILE's FCB, whose name SET_FILE looks for.
FILE_NAME_ADDR = $FD73

;; The key START_RD_KBD asks for.
KEYBOARD_BUFFER = $FD75

;; PR_CH's character, with an ETX after it.
PRINT_BUFFER = $FD76

;; The directory's blocks, for INIT_TAPE_DIR.
SECTORS_TO_INIT = $FD86

;; The block INIT_TAPE_DIR writes.
SECTOR_NO = $FD87

DCB_IMAGE = $FD88

;; A directory entry, for RENAME_FILE and DELETE_FILE.
QUERY_BUFFER = $FDA0

;; A directory entry, for TRIM_FILE.
FCB_BUFFER = $FDBA

;; The place of the entry SCAN_FOR_FILE found (the volume's is 1).
FILE_COUNT = $FDD4

;; TRIM_FILE's copy of FILE_COUNT.
MOD_FILE_COUNT = $FDD5

;; The tries READ_BLOCK and WRITE_BLOCK have left.
RETRY_COUNT = $FDD6

;; The file number CHECK_FCB is looking at.
FILE_NUMBR = $FDD7

;; Not 0 when SCAN_FOR_FILE compares names without their type letters (FILE_QUERY).
FILENAME_CMPS = $FDD8

;; The directory block of the deleted entry MAKE_FILE found.
DIR_BLOCK_NO = $FDD9

;; Bit 0 set when MAKE_FILE found a deleted entry with enough blocks.
FOUND_AVAIL_ENT = $FDDB

;; The date of SET_DATE, for new files.
EOS_YEAR = $FDE0

EOS_MONTH = $FDE1

EOS_DAY = $FDE2

FMGR_DIR_ENT = $FDE3

;; The three FCBs, from FMGR_INIT.
FCB_HEAD_ADDR = $FDFD

;; Their three 1K buffers.
FCB_DATA_ADDR = $FDFF

;; The file number READ_FILE or WRITE_FILE works with.
FNUM = $FE01

;; The bytes asked of READ_FILE or WRITE_FILE.
BYTES_REQ = $FE02

;; Those still to read or write.
BYTES_TO_GO = $FE04

;; Where the next byte goes or comes from in the caller's buffer.
BUF_START = $FE06

;; The FCB's buffer.
BLK_STRT_PTR = $FE08

;; Its end.
BUF_END = $FE0A

;; The blocks MAKE_FILE makes, with USER_BUF as its high word.
BLOCKS_REQ = $FE0C

USER_BUF = $FE0E

;; The name MAKE_FILE or SCAN_FOR_FILE works with.
USER_NAME = $FE10

START_BLOCK = $FE12

;; The first free block after MAKE_FILE's, four bytes.
NEW_HOLE_START = $FE16

;; The free blocks after MAKE_FILE's, or those TRIM_FILE frees.
NEW_HOLE_SIZE = $FE1A

;; The stack's top after EOS_START; also SPIN_SW0_CT.
EOS_STACK = $FE58

;; The spinners' counts, from UPDATE_SPINNER, for controller 0 and 1.
SPIN_SW0_CT = $FE58

SPIN_SW1_CT = $FE59

;; POLLER's last readings, four bytes for each controller.
PERSONAL_DEBOUNCE = $FE5A

;; The list of songs SOUND_INIT keeps.
PTR_TO_LST_OF_SND_ADDRS = $FE6E

;; The stack's top while PUT_ASCII has SmartWriter's ROM mapped in.
TEMP_STACK = $FE6E

;; The sound area playing on the noise channel; PTR_TO_S_ON_1 to 3, the tones'.
PTR_TO_S_ON_0 = $FE70

PTR_TO_S_ON_1 = $FE72

PTR_TO_S_ON_2 = $FE74

PTR_TO_S_ON_3 = $FE76

;; The noise's control SOUNDS last sent.
SAVE_CTRL = $FE78

;; The character under the console's cursor.
OLDCHAR_ = $FE79

;; The console's window: its left column, right column, top line and bottom line.
X_MIN = $FE7A

X_MAX = $FE7B

Y_MIN = $FE7C

Y_MAX = $FE7D

;; A line of the console's window, 32 bytes.
LINEBUFFER_ = $FE7E

;; The window's lines, then its columns.
NUM_LINES = $FE9F

NUM_COLUMNS = $FEA0

;; The window's top left: its line, then its column.
UPPER_LEFT = $FEA1

;; The name table the console writes.
PTRN_NAME_TBL = $FEA3

;; The cursor: its line, then its column.
CURSOR = $FEA5

;; The PCB, where HARD_INIT puts it, with its DCBs after it.
PCB = $FEC0

