; rom: $0000-$0FFF sha256=39c7656b326e4ad724ff4b50c995cb3b2b8ff9ed3bb2b4d277eb0ecd3cac062f
; data: $0015-$0017
; data: $001D-$001F
; data: $002F-$0037
; data: $00ED-$00F9
; data: $0100-$017F
; data: $01F3-$0207
; data: $0240-$0242
; data: $0252-$025F
; data: $027B-$0288
; data: $0292-$029F
; data: $02A9-$02B8
; data: $0483-$049A
; data: $04AB-$04B7
; data: $04BB-$04E9
; data: $0502-$0506
; data: $050A-$0518
; data: $051E-$0523
; data: $055D-$055D
; data: $0578-$0578
; data: $058B-$058B
; data: $05BC-$05BC
; data: $0D1A-$0EF4
; data: $0F04-$0FFF
; runs: $0D1A-$0D21 at $1100
; runs: $0D22-$0EE4 at $3000
; runs: $0EE5-$0F03 at $FFD0
; label: $0D22 BIOS02_ENTRY
; label: $0D2A RETURN_TO_Z80
; label: $0D33 DO_COMMAND
; label: $0D5A READ
; label: $0D9C READ_BYTE
; label: $0DA7 CHANNEL_FAILED
; label: $0DAA DRIVE_ERROR
; label: $0DB2 BURST_READ
; label: $0DC0 SEND_BURST
; label: $0DD2 BURST_SECTOR
; label: $0DDB BURST_BYTE
; label: $0DF1 NO_DRIVE
; label: $0DF9 OPEN_DRIVE
; label: $0E2C OPEN_DATA
; label: $0E52 OPENED
; label: $0E53 SEND_BLOCK_READ
; label: $0E58 SEND_COMMAND_BYTE
; label: $0E6E STATUS_OK
; label: $0E71 GET_BURST_BYTE
; label: $0E7C WAIT_BYTE
; label: $0E85 IGNORE_INTERRUPT
; label: $0E9A TO_DIGITS
; label: $0E9E COUNT_TENS
; label: $0EA5 ONES
; label: $0EA8 REOPEN_STATUS
; label: $0EAB READ_STATUS
; label: $0EB8 REOPEN_DATA
; label: $0EBB CHKIN_DATA
; label: $0EC3 REOPEN_COMMAND
; label: $0EC6 CHKOUT_COMMAND
; label: $0ECE BLOCK_READ_COMMAND
; label: $0ECF SECTOR_ONES
; label: $0ED0 SECTOR_TENS
; label: $0ED2 TRACK_ONES
; label: $0ED3 TRACK_TENS
; label: $0EDA LOG_IN_COMMAND
; label: $0EDE DATA_CHANNEL_NAME
; label: $0EDE LOG_IN_COMMAND_END
; label: $0EDF BURST_COMMAND
; label: $0EDF BURST_COUNT
; label: $0EE0 BURST_SECTOR_NUMBER
; label: $0EE1 BURST_TRACK
; equate: BRK_RAM_VECTOR
; equate: DMA_POINTER
; equate: IRQ_RAM_VECTOR
; equate: NMI_RAM_VECTOR
; equate: SERIAL
;; The names of the Commodore 128's Z80 BIOS, $0000-$0FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Power-up and reset: selects the I/O block and this ROM (configuration $3E) and starts the machine.
RESET = $00

;; RST 8: boots CP/M. The 8502 reaches it through ENABLE_Z80 once the kernal has loaded a CP/M disk's boot
;; sector: the Z80 resumes after the OUT in ENABLE_6502 and runs the RST 8 at RETURN_6502. Also the restart after
;; a disk error.
BOOT = $08

;; RST $10, with a function number in the next byte: jumps to the function for the screen FUN_OFFSET picks
;; (the 80-column one, or with FUN_OFFSET nonzero the 40-column one, the next entry).
RST_SCREEN_FUNCTION = $10

;; RST $18, with a function number in the next byte: jumps to that entry of FUNCTION_TABLE (the RJMP macro).
RST_FUNCTION = $18

;; where the sectors go, from AT_DMA
DMA_POINTER = $20

;; Picks the 40-column entry, two on, when FUN_OFFSET is nonzero.
;; In: L = the 80-column function's number
SCREEN_FUNCTION = $20

;; Jumps to entry L of FUNCTION_TABLE; RST $28 (RCALL, with L loaded first) comes here.
;; In: L = the function number, even
CALL_FUNCTION = $28

;; The ROM's date, as it is written.
ROM_DATE = $30

;; Interrupt mode 1's entry: jumps through INT_VECTOR, which CP/M's BIOS fills in.
INTERRUPT = $38

;; The start-up: sets the VIC-IIe's extra keyboard lines and clock, then gives the 8502 the bus. A cartridge
;; (GAME or EXROM low) or the Commodore key held down starts C64 mode; otherwise the MMU is loaded from MMU_TABLE,
;; the 8502 is given START_8502 at $1100 as all three of its vectors, and ENABLE_6502 hands over.
START = $3B

;; C64 mode: the MCR's bit 6 and bit 0, which hands the bus to the 8502 in the 64's map.
GO_64 = $54

;; Reads the keyboard's row 7 through CIA 1, column 5 being the Commodore key.
CHECK_COMMODORE_KEY = $59

;; Writes MMU_TABLE to the MMU's registers, $D50A down to $D500.
LOAD_MMU = $84

;; Reads the next directory block and looks through its entries for CPM+.SYS, saving the block
;; numbers of each extent found (SAVE_EXTENT).
SEARCH_DIRECTORY = $B4

SEARCH_ENTRY = $BA

;; Compares a directory entry's user number, name and type with CPM_FILE_NAME, ignoring the attribute bits,
;; and on a match keeps the entry's extent number in EXT_NUM.
;; In: HL = the entry; DE = CPM_FILE_NAME
;; Out: zero = set on a match
MATCH_NAME = $D3

MATCH_NEXT = $D6

SAVE_EXT = $E8

;; The table's unused functions: return with A = 0 and zero set.
NO_FUNCTION = $EB

;; The directory entry MATCH_NAME looks for: user 0, CPM+.SYS.
CPM_FILE_NAME = $ED

;; Compares HL with DE.
;; Out: zero = set when equal; carry = set when HL < DE
;; C128PRG's name: R$cmp$hl$de.
CMP_HL_DE = $FA

;; The functions RST $10, RST $18 and RST $28 reach by number, even, the 40-column version of a screen function
;; two after the 80-column one (C128PRG, Appendix K, Part III).
FUNCTION_TABLE = $0100

;; The fixed entries CP/M's BIOS calls: writes D and A to the VDC's RAM at HL and HL + $0800.
R_WRITE_MEMORY = $0180

;; Reads the VDC's RAM at HL into B and at HL + $0800 into A.
R_READ_MEMORY = $0183

;; Sets the VDC's update address to HL.
R_SET_UPDATE_ADR = $0186

;; Selects VDC register A, after waiting for the VDC to be ready.
R_WAIT = $0189

;; Loads CPM+.SYS: clears bank 0 from $3000, runs BIOS02 on the 8502 to set up the disk, clears the
;; screens' memory, sets up both screens and the VDC's font, finds CPM+.SYS in the directory and loads it.
LOAD_CPM = $018C

LOAD_MMU_AGAIN = $01C1

;; Loads CPM+.SYS from the blocks in BLOCK_PTRS: its first record's header (INFO_BUFFER), the second's message, then the
;; data tables (from their first page up), the common and banked code and the 8502's code (each from the top down),
;; and jumps to its entry with the 8502's return jump pointed at its code.
LOAD_FILE = $0229

DATA_TABLES_LOOP = $026F

;; Reads track 1, sector 0 into AT_BUFFER and checks it for a CP/M Plus disk (CHECK_CBM), setting the block
;; size from the disk's sides: 1K blocks single-sided, 2K double-sided.
;; Out: zero = set for a CP/M Plus disk
CHECK_CBM_DISK = $02D2

SET_BLOCK_SIZE = $02F2

;; Saves the block numbers of the extent MATCH_NAME found (EXT_NUM 0 or 1), and loads the file once all its
;; extents are found; a third extent is too big.
SAVE_EXTENT = $02FA

COPY_POINTERS = $030A

IRQ_RAM_VECTOR = $0314

BRK_RAM_VECTOR = $0316

NMI_RAM_VECTOR = $0318

ALL_FOUND = $0321

;; Loads a part of CPM+.SYS from the top down, record by record.
;; In: HL = its header entry: the number of pages, after the page above its top
LOAD_DOWN = $0324

LOAD_DOWN_LOOP = $0327

;; Sets LOAD_COUNT from a header entry's length, and HL from the page in the byte before it.
;; In: HL = the entry
;; Out: HL = that page times 256: the part's top page + 1 for LOAD_DOWN, the data tables' first page
GET_LOAD_COUNT = $0331

;; Copies the next 128-byte record from the block buffer to HL, reading the next block when the buffer is used.
;; Out: zero = set when LOAD_COUNT reaches 0
COPY_RECORD = $0344

;; Reads the next block whose number LD_BLK_PTR points at into BLOCK_BUFFER, with the 8502's help: sector by
;; sector, or with the drive in fast mode as bursts of a track's consecutive sectors.
READ_BLOCK = $036D

SET_FIRST = $038C

READ_PART = $038F

READ_BURST = $03B0

BURST_DONE = $03CD

NEXT_PART = $03D0

;; Converts AT_TRK, a logical 256-byte sector of the disk, into VIC_TRK and VIC_SECT, with the zone's skew and
;; the second side's tracks from 36.
;; C128PRG names its function number FR$trk$sect.
TRK_SECT = $03E3

FIND_ZONE = $03F8

ZONE_FOUND = $0420

DIVIDE = $0425

FIND_SKEW = $0440

SKEW_FOUND = $0447

;; Has the 8502 read sectors (BIOS02's command 1), showing the track and sector, with up to 3 tries.
READ_SECTORS = $044F

READ_TRY = $0454

;; Checks AT_BUFFER for CBM in its first bytes.
;; Out: zero = set when there; A = its last byte, $FF for a double-sided disk
CHECK_CBM = $046B

;; Reports a CPM+.SYS of more than two extents, and starts again.
TOO_BIG = $0480

RESTART = $049B

;; A failed read: starts again when the data channel failed ($FF), retries, and after 3 tries reports a read
;; error.
READ_FAILED = $049C

;; Asks for RETURN to try again or DEL to start C128 mode, and waits for one of them.
ASK_RETRY = $04B8

WAIT_KEY = $04EA

;; Reports a disk without CPM+.SYS.
NO_FILE = $04FF

FILE_MESSAGE = $0507

;; Reports a CPM+.SYS with an empty part.
BAD_FILE = $051B

;; Prints the message after the call on both screens, and returns after its end.
PRT_MSG_BOTH = $0526

;; Prints the message at DE on both screens, each byte decoded by XOR with the decoded byte before it ($FF
;; before the first), as the message at CREDITS is. Storing $FFFF at OLD_OFFSET sets PRT_FLG, the byte after it, to $FF,
;; which turns the decoding on; the message's zero end turns it off.
UPDATE_IT = $052C

;; Prints the message at DE on both screens.
PRT_DE_BOTH = $0532

;; Prints a message on both screens: a byte with bit 7 set and the next byte put the cursor at that row and
;; column; $FF clears both screens; CR starts a new line; LF is ignored; 0 or $ ends it.
;; In: HL = the message
PRINT_BOTH = $0534

PRINT_BYTE = $0541

CHECK_CLEAR = $055E

CHECK_POSITION = $0579

POSITION_BOTH = $0585

;; Shows VIC_TRK and VIC_SECT at the bottom right of both screens.
SHOW_TRACK_SECTOR = $058C

;; Prints A, 0-99, as two digits on both screens.
PRINT_NUMBER = $05A6

TENS = $05A8

;; Prints A on both screens.
PRINT_CHARACTER = $05B5

PRINT_D = $05B6

;; Rearranges the VDC's second character set, which the kernal loaded in screen-code order, into ASCII order,
;; and installs the nine characters ASCII has and the 128's set lacks from ASCII_CHARACTERS. Does nothing when
;; it is already done.
SET_UP_FONT = $05BD

;; Installs character definitions in the VDC's RAM.
CHR_INST = $0660

INSTALL_LOOP = $0662

;; Writes an 8-row character definition to the VDC's RAM.
;; In: HL = the VDC address; DE = the rows
;; Out: DE = after them
INSTALL_CHARACTER = $0670

INSTALL_ROW = $0675

INSTALL_WAIT = $067A

;; Writes D at the 80-column cursor with CURRENT_ATR and moves the cursor right, to the next line at the end.
WR_CHAR = $0684

;; Puts the VDC's cursor at HL.
SET_VDC_CURSOR = $069C

;; Puts the 80-column cursor at row D, column E.
CURSOR_POS = $06AB

;; Sets CHAR_ADR and the VDC's cursor from CHAR_ROW and CHAR_COL.
UPDATE_CURSOR = $06B7

CURSOR_UP = $06C2

SET_ROW = $06C8

NEXT_ROW = $06CD

;; Moves the 80-column cursor down a row, scrolling at the bottom.
CURSOR_DOWN = $06D1

CURSOR_LEFT = $06DD

SET_COLUMN = $06E3

CURSOR_RT = $06E8

;; Puts the 80-column cursor at the start of its row.
DO_CR = $06F1

BOTTOM_ROW = $06F4

;; Scrolls the 80-column screen's 24 rows up one and clears the last.
SCROLL_UP = $06F9

CLEAR_LAST_ROW = $0705

;; Clears the attribute bits in B, then sets those in C, in CURRENT_ATR.
ATTR = $0710

;; Sets the 80-column colour: B = a colour code, $20-$2F the characters', $30-$3F the background's, or $50-$6F
;; one of the logical colour table's (LOOK_UP_COLOR); other codes do nothing.
COLOR = $071B

COLOR_CODE = $072C

;; Out: A = the character colour; B = the background colour; D = CURRENT_ATR
RD_COLOR = $074E

CHARACTER_COLOR = $075A

;; Clears the 80-column screen from the cursor to the end of its row.
CEL = $077A

;; Clears the 80-column screen from the cursor to the end of row 23.
CES = $0780

CLEAR = $078E

;; Opens a space at the 80-column cursor, moving the rest of the row right.
CHAR_INS = $0791

MOVE_BACK = $07AD

WRITE_SPACE_AT = $07C7

;; Deletes the character at the 80-column cursor, moving the rest of the row left.
CHAR_DEL = $07CA

;; Opens a row at the 80-column cursor's, moving the rows below it down. On the status row (24) with the
;; cursor in column 24 it shows the credits (CREDITS).
LINE_INS = $07DC

LINE_INS_LOOP = $07F2

STATUS_ROW = $0804

;; Copies a row, B counts down, and moves HL and DE back a row.
MOVE_ROW = $080A

;; Deletes the 80-column cursor's row, moving the rows below it up.
LINE_DEL = $081E

;; Fills the VDC's RAM from the address on the stack, with characters and their attributes.
BLK_FILL = $083D

;; Fills BC characters of the 80-column screen from HL with spaces in CURRENT_ATR.
FILL_SPACES = $0841

;; Fills B pages and C bytes of the VDC's RAM from HL with D, and their attributes, $0800 on, with E where those
;; are below $2000 (CHECK_ATTRIBUTES).
FILL = $0847

FILL_PAGE = $084B

FILL_REST = $0858

FILL_PART = $085B

;; Fills A bytes of the VDC's RAM from HL with D, by its block write; finishes by hand where the VDC's update
;; address stops short.
FILL_VDC = $086C

FINISH_FILL = $08A0

;; Copies the VDC's RAM from the address on the stack, with the attributes.
BLK_MOVE = $08AE

;; Copies B pages and C bytes of the VDC's RAM from HL to DE, and their attributes, $0800 on, where those are
;; below $2000 (CHECK_ATTRIBUTES).
MOVE = $08B0

MOVE_PAGE = $08B4

MOVE_REST = $08C2

MOVE_PART = $08C5

;; Copies A bytes of the VDC's RAM from DE to HL, by its block copy.
COPY_VDC = $08D8

;; Makes its caller return, dropping the caller's saved AF, when HL, an attribute address, is at $2000 or above,
;; past the attributes.
CHECK_ATTRIBUTES = $08FE

;; Writes a space with CURRENT_ATR at HL.
WRITE_SPACE = $0905

;; Writes D with CURRENT_ATR at HL.
WRITE_CURRENT = $0907

;; Writes D to the VDC's RAM at HL and A at HL + $0800, its attribute.
WRITE_MEMORY = $090A

;; Writes D to the VDC's RAM at HL.
WRITE_VDC = $0916

;; Reads the character and attribute at row D, column E of the 80-column screen.
;; Out: B = the character; C = the attribute
RD_CHR_ATR = $091C

;; Writes character B and attribute C at row D, column E of the 80-column screen.
WR_CHR_ATR = $0927

;; Reads the VDC's RAM at HL + $0800 into A and at HL into B.
READ_MEMORY = $0933

;; Reads the VDC's RAM at HL into B.
READ_VDC = $093D

;; Waits for the VDC to be ready, then selects register A.
;; Out: BC = $D601, the VDC's data register
SELECT_REGISTER = $0945

WAIT_READY = $0949

;; Sets the VDC's update address (R18, R19) to HL and selects its data register (R31), ready.
;; Out: BC = $D601
SET_UPDATE_ADR = $0953

WAIT_DATA = $0967

;; The 40-column screen's wr$char: writes D at the cursor of the 80-column virtual screen in bank 0's RAM,
;; with REV_40 and ATTR_40, and moves the cursor right.
WR_CHAR_40 = $096E

;; The 40-column rd$chr$atr.
RD_CHR_ATR_40 = $0995

;; The 40-column wr$chr$atr: bit 6 of C reverses the character.
WR_CHR_ATR_40 = $09A2

STORE_40 = $09B3

;; The 40-column cursor$pos; marks the screen for painting.
CURSOR_POS_40 = $09BC

SET_POSITION_40 = $09C1

UPDATE_ADDRESS_40 = $09CD

CURSOR_UP_40 = $09DD

SET_ROW_40 = $09E3

MARK_PAINT_40 = $09E6

NEXT_ROW_40 = $09ED

;; The 40-column cursor$down, scrolling the virtual screen and its colours at the bottom.
CURSOR_DOWN_40 = $09F1

BOTTOM_ROW_40 = $09FD

SCROLL_UP_40 = $0A02

;; the kernal's fast serial flag: bit 6 set when the drive is a fast one
SERIAL = $0A1C

CURSOR_LEFT_40 = $0A31

SET_COLUMN_40 = $0A37

CURSOR_RT_40 = $0A3C

DO_CR_40 = $0A45

;; The 40-column CEL, then LINE_PAINT.
CEL_40 = $0A48

;; The 40-column CES, then SCREEN_PAINT.
CES_40 = $0A62

FILL_COLORS_40 = $0A7E

CHAR_INS_40 = $0A8E

STORE_SPACE_40 = $0AB3

CHAR_DEL_40 = $0ABA

LINE_INS_40 = $0ADF

CLEAR_LAST_ROW_40 = $0B1B

FILL_SPACES_40 = $0B24

LINE_DEL_40 = $0B2D

;; The 40-column attr: bits 4-6 of B and C; bit 6, reverse, sets REV_40.
SET_ATTR_40 = $0B62

;; The 40-column color: B = a colour code, $20-$2F the characters', $30-$3F the background's ($D021), $40-$4F
;; the border's ($D020), or $50-$7F one of the logical colour table's; other codes do nothing.
COLOR_40 = $0B7B

COLOR_KIND = $0B90

BACKGROUND_40 = $0BA3

;; The 40-column rd$color.
;; Out: A = the character colour; B = the background; C = the border; D = ATTR_40
RD_COLOR_40 = $0BAE

CHARACTER_COLOR_40 = $0BBD

;; Copies the cursor's row of the virtual screen to the VIC-IIe's screen, or the whole window when OFF_40 has
;; moved (SCREEN_PAINT); OLD_OFFSET of -1 first works out OFF_40 (TRK_40).
LINE_PAINT = $0BCF

;; Copies the 40-column window at OFF_40 of the virtual screen and its colours to the VIC-IIe's screen and colour
;; RAM.
SCREEN_PAINT = $0C0C

;; Copies A rows of 40 bytes from HL, a row of 80, to DE, with the MMU's preconfiguration C selected.
;; In: A = the rows; HL = the source; DE = the target
COPY_ROWS = $0C27

COPY_ROW = $0C2A

;; Sets OFF_40, the window's left column, from the cursor's: 32 columns left of it, on a multiple of 8.
TRK_40 = $0C3C

STORE_OFFSET = $0C44

;; Paints the 40-column window (LINE_PAINT) and sets FLASH_POS to the cursor's place in the VIC-IIe's
;; screen, or 0 outside the window.
SET_CUR_40 = $0C4A

NO_FLASH = $0C69

STORE_FLASH = $0C6C

;; Out: HL = the VIC-IIe's screen at row L
ROW_40 = $0C70

;; Converts ASCII character B to the screen code that draws it in the 40-column character set.
;; Out: A = the screen code
;; C128PRG's names: ASCII$pet, and FR$ASCII$to$pet for its function number.
ASCII_TO_PET = $0C7F

PET_GRAVE = $0CA7

PET_LEFT_BRACE = $0CAA

PET_BAR = $0CAD

PET_RIGHT_BRACE = $0CB0

PET_PUNCTUATION = $0CB3

PET_BACKSLASH = $0CBD

PET_AT = $0CC0

;; The 40-column cursor's offset in the virtual screen.
;; Out: HL = row * 80 + column; DE = row * 80, the row's start; BC = 79 - column; A = 80 - column
CUR_ADR_40 = $0CC2

;; As CUR_ADR_40, for the 80-column cursor.
CUR_ADR_80 = $0CC7

CUR_ADR = $0CCA

;; Out: HL = H * 80 + L; DE = H * 80; B = 0
ROW_COLUMN = $0CCE

;; Looks up colour code B, $30 to $30 + C - 1, in the logical colour table COLOR_TBL_PTR points at.
;; Out: carry = set when out of range; HL = the table + ((B - $30) AND $0F); B = (B - $30) AND $30, the kind
LOOK_COLOR = $0CE4

LOOK_UP_COLOR = $0CE5

LOOK_UP = $0CE8

;; Sounds the bell on the SID from SOUND_1, SOUND_2 and SOUND_3.
BELL = $0CFA

;; The 8502's first code, which START copies to START_8502: selects the system map and enters the kernal's reset.
START_8502_CODE = $0D1A

;; BIOS02, the 8502's disk code while booting, which LOAD_CPM copies to BIOS02. The Z80 hands it a command in
;; VIC_CMD and the bus; it does the command through the kernal and hands the bus back.
;; C128PRG's name: bios02 (BIOS02 is where it runs).
BIOS02_CODE = $0D22

START_8502_CODE_END = $0D22

BIOS02_CODE_END = $0EE5

;; The interprocessor code, which START copies to common memory at ENABLE_Z80: the 8502's half, then the Z80's.
INTERPROCESSOR_CODE = $0EE5

INTERPROCESSOR_CODE_END = $0F04

;; The VDC's colours for the VIC-IIe's: entry n is the VDC's RGBI colour for VIC-IIe colour n.
;; C128PRG's name: R$color$convert$tbl.
COLOR_CONVERT_TBL = $0F0A

;; The nine characters SET_UP_FONT installs in the VDC's ASCII set, eight rows each: \, ^, _, `, {, |, }, ~ and DEL.
ASCII_CHARACTERS = $0F1A

;; The credits LINE_INS shows, decoded as UPDATE_IT does: the screens cleared, then "Von Ertwine", "Fred Bowen",
;; "Terry Ryan", a blank line, "Bil Herd", "Dave Haynie" and "Frank Palaia", each on its own line.
CREDITS = $0F62

;; The MMU's registers, $D500 to $D50A, as START and LOAD_CPM load them: the configuration register and
;; preconfigurations A to D, the mode configuration register (the Z80 running, 128 mode), the RAM configuration
;; register (16K common at the top), and the zero page and stack page pointers (pages 0 and 1, bank 0), the last
;; three bytes being DIRECTORY_BLOCKS's.
MMU_TABLE = $0FAA

;; The directory's blocks, 0 and 1, which LOAD_CPM reads (the MMU_TABLE's last bytes).
DIRECTORY_BLOCKS = $0FB2

;; The sector skew tables for tracks of 21, 19, 18 and 17 sectors: the sector that holds each logical sector.
SKEW_TABLES = $0FB5

;; A work byte.
TEMP_1 = $2400

;; The left column of the 40-column window on the 80-column virtual screen, a multiple of 8.
;; C128PRG's name: @off40.
OFF_40 = $2402

;; OFF_40 as last painted; -1 has LINE_PAINT work it out again.
OLD_OFFSET = $2404

;; While a message prints, nonzero to decode each byte by XOR with the one before (UPDATE_IT).
PRT_FLG = $2405

;; The 40-column cursor's address in the VIC-IIe's screen, or 0 outside the window.
FLASH_POS = $2406

;; The rows SCREEN_PAINT copies.
PAINT_SIZE = $2408

;; The 40-column cursor's address in the virtual screen.
CHAR_ADR_40 = $2409

CHAR_COL_40 = $240B

CHAR_ROW_40 = $240C

;; The 40-column colour (bits 0-3) and attributes (bits 4-7).
ATTR_40 = $240D

BG_COLOR_40 = $240E

BD_COLOR_40 = $240F

;; $80 while the 40-column characters are reversed, 0 otherwise.
REV_40 = $2410

;; The 80-column cursor's address in the VDC's RAM.
CHAR_ADR = $2411

CHAR_COL = $2413

CHAR_ROW = $2414

;; The 80-column attribute the characters are written with.
CURRENT_ATR = $2415

BG_COLOR_80 = $2416

CHAR_COLOR_80 = $2417

;; The 8502's disk code while booting, copied from BIOS02_CODE.
BIOS02 = $3000

;; Does the command in VIC_CMD with VIC_DATA cleared, then hands the bus back to the Z80.
BIOS02_ENTRY = $3000

;; Selects the Z80's configuration and hands it the bus.
RETURN_TO_Z80 = $3008

;; VIC_CMD 0 sets up: the system map, the VIC-IIe's interrupts off, every RAM vector at IGNORE_INTERRUPT, and the
;; drive's channels opened (OPEN_DRIVE). 1 reads from VIC_TRK and VIC_SECT to AT_DMA: BURST_COUNT sectors in a
;; burst from a fast drive, otherwise one sector with a block read command.
DO_COMMAND = $3011

READ = $3038

READ_BYTE = $307A

CHANNEL_FAILED = $3085

;; Returns a drive error ($0D) to the Z80; CHANNEL_FAILED returns $FF, the data channel failed.
DRIVE_ERROR = $3088

;; Sends the burst read command, then reads each sector's status byte and its 256 bytes.
BURST_READ = $3090

SEND_BURST = $309E

BURST_SECTOR = $30B0

BURST_BYTE = $30B9

;; Returns no drive ($0F) to the Z80.
NO_DRIVE = $30CF

;; Opens the command channel to drive 8 with LOG_IN_COMMAND. A fast drive leaves FAST nonzero; otherwise the data
;; channel is opened too (OPEN_DATA) and FAST cleared.
OPEN_DRIVE = $30D7

;; Opens the data channel, "#", as DATA_FILE, and clears FAST.
OPEN_DATA = $310A

OPENED = $3130

;; Sends BLOCK_READ_COMMAND on the command channel and reads the drive's status, setting VIC_DATA to a drive error
;; unless it starts with 0.
SEND_BLOCK_READ = $3131

SEND_COMMAND_BYTE = $3136

STATUS_OK = $314C

;; Reads a byte from the fast serial bus: toggles the clock line to ask for it and waits for the serial port.
;; Out: A = the byte
GET_BURST_BYTE = $314F

WAIT_BYTE = $315A

;; The interrupt, BRK and NMI handler while BIOS02 runs: clears the CIAs' and the VIC-IIe's interrupts and
;; returns as the kernal's handler would.
IGNORE_INTERRUPT = $3163

;; Converts A, 0-99, to two ASCII digits, the tens in X and the ones in A.
TO_DIGITS = $3178

COUNT_TENS = $317C

ONES = $3183

REOPEN_STATUS = $3186

;; Reads the first byte of the drive's status.
;; Out: zero = set when it is "0", no error
READ_STATUS = $3189

REOPEN_DATA = $3196

;; Makes the data channel the input.
CHKIN_DATA = $3199

REOPEN_COMMAND = $31A1

;; Makes the command channel the output.
CHKOUT_COMMAND = $31A4

;; The block read command, "U1:8 0 tt ss" with the track and sector in two digits each, then a return, stored backwards:
;; SEND_COMMAND_BYTE sends it from its end. Its U is also LOG_IN_COMMAND's first byte.
BLOCK_READ_COMMAND = $31AC

SECTOR_ONES = $31AD

SECTOR_TENS = $31AE

TRACK_ONES = $31B0

TRACK_TENS = $31B1

;; The command channel's name, "U0", $4C and 0: the 1571's burst INQUIRE STATUS with C, bit 6, set to log in the
;; disk (the 1571 User's Guide, chapter 10).
LOG_IN_COMMAND = $31B8

;; The data channel's name: any free buffer.
DATA_CHANNEL_NAME = $31BC

LOG_IN_COMMAND_END = $31BC

;; The burst read command, "U0", 0 (read), the track, the sector and the count, stored backwards: SEND_BURST sends
;; it from its end.
BURST_COMMAND = $31BD

BURST_COUNT = $31BD

BURST_SECTOR_NUMBER = $31BE

BURST_TRACK = $31BF

;; The 128-byte records left to load of the part being loaded (GET_LOAD_COUNT).
LOAD_COUNT = $3C00

;; Points at the number of the next block READ_BLOCK reads.
LD_BLK_PTR = $3C02

;; The next record COPY_RECORD takes from BLOCK_BUFFER.
BLK_UNLD_PTR = $3C04

;; The 32-byte directory entries in a block: 32 for 1K blocks, 64 for 2K (an eighth of it is the block's sectors).
BLOCK_SIZE = $3C06

;; The end of a block in BLOCK_BUFFER.
BLOCK_END = $3C07

;; The block numbers of CPM+.SYS's two extents, 16 each.
BLOCK_PTRS = $3C09

;; The extent number of the directory entry MATCH_NAME found.
EXT_NUM = $3C35

;; The tries left of a read.
RETRY = $3C36

VIC_IRQ_FLAGS = $D019

VIC_IRQ_MASK = $D01A

;; the fast serial bus's data
CIA1_SDR = $DC0C

CIA1_ICR = $DC0D

;; bit 4: the serial bus's clock line out
CIA2_PRA = $DD00

CIA2_ICR = $DD0D

;; The 8502's disk command: 0 sets up the drive, 1 reads.
VIC_CMD = $FD01

VIC_TRK = $FD03

VIC_SECT = $FD04

;; The sectors a read still has to take (the Z80's count; BIOS02 reads BURST_COUNT).
VIC_COUNT = $FD05

;; The 8502's result: 0, or an error ($0D a drive error, $0F no drive, $FF the data channel failed).
VIC_DATA = $FD06

;; Nonzero when the drive is a fast one (a 1571), which BIOS02 reads in bursts.
FAST = $FD08

;; Points at the keyboard's tables, from CPM+.SYS's header.
KEY_TBL = $FD09

;; Points at the function keys' table: the start of CPM+.SYS's data tables.
FUN_TBL = $FD0B

;; Points at the logical colour table.
COLOR_TBL_PTR = $FD0D

;; Nonzero while the 40-column screen is the one RST $10 reaches.
FUN_OFFSET = $FD0F

SOUND_1 = $FD10

SOUND_2 = $FD12

SOUND_3 = $FD14

;; The logical sector TRK_SECT converts.
AT_TRK = $FD16

;; Where the 8502 puts the sectors it reads.
AT_DMA = $FD18

;; A JP to CP/M's interrupt handler.
INT_VECTOR = $FDFD

;; The configuration register, as the 8502 and the Z80 see it at $FF00 in every bank.
MMU_CR = $FF00

;; Writing it loads preconfiguration A into the configuration register.
MMU_LCRA = $FF01

;; Writing it loads preconfiguration C into the configuration register.
MMU_LCRC = $FF03

;; the kernal's jump table
SETBNK = $FF68

READSS = $FFB7

SETLFS = $FFBA

SETNAM = $FFBD

OPEN = $FFC0

CLOSE = $FFC3

CHKIN = $FFC6

CKOUT = $FFC9

CLRCH = $FFCC

BASIN = $FFCF

;; 8502 code: gives the Z80 the bus.
ENABLE_Z80 = $FFD0

BSOUT = $FFD2

;; Z80 code: gives the 8502 the bus.
ENABLE_6502 = $FFE0

;; Z80 code: where the Z80 resumes when the 8502 gives it the bus back.
RETURN_6502 = $FFEE

NMI_VECTOR_8502 = $FFFA

RESET_VECTOR_8502 = $FFFC

IRQ_VECTOR_8502 = $FFFE

