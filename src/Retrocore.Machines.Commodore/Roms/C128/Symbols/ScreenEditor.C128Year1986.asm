; rom: $C000-$CFFF sha256=4279a680451ff7dc250f9af4776786f5477b4044304859125f1fa7a812c49339
; data: $C030-$C07A
; data: $C1D9-$C1D9
; data: $C5BB-$C5BB
; data: $C6DD-$C6E6
; data: $C766-$C766
; data: $C78C-$C7B5
; data: $C8C1-$C8C1
; data: $C95B-$C95B
; data: $C982-$C982
; data: $C9DE-$CA13
; data: $CA15-$CA15
; data: $CAE4-$CAE4
; data: $CAEC-$CAEC
; data: $CB39-$CB39
; data: $CC2E-$CC2E
; data: $CC31-$CC31
; data: $CE4C-$CEFF
; data: $CF19-$CF7F
; data: $CF9E-$CFFF
;; The names of the Commodore 128's screen editor, 1986, $C000-$CFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; The 8502's port: bit 1 the VIC's colour RAM bank, bit 2 the VIC's character ROM, bit 6 CAPS LOCK (0 = down).
R8502 = $01

DFLTN = $99

DFLTO = $9A

;; The decode table SCNKEY uses.
KEYTAB = $CC

;; The keyboard buffer's count.
NDX = $D0

;; The function key text left to type.
KYNDX = $D1

;; Where the function key text goes on, in PKYDEF.
KEYIDX = $D2

;; The shift keys SCNKEY found: bit 0 SHIFT, 1 Commodore, 2 CONTROL, 3 ALT, 4 CAPS LOCK.
SHFLAG = $D3

;; The key SCNKEY found: 88 for none.
SFDX = $D4

;; The last key, for repeat.
LSTX = $D5

;; Nonzero while GETSCRN reads an input line back from the screen.
CRSW = $D6

;; Bit 7 set while the 80-column screen is active.
MODE = $D7

;; The VIC's mode for SCNIRQ: 0 text, $FF left alone, otherwise bitmap (bit 7 multicolour, bit 6 split with text).
GRAPHM = $D8

;; The VIC's character ROM bit for the 8502's port (bit 2) in text mode.
CHAREN = $D9

;; FINDLINK's line (the link routines take X back from it); TESTTAB's bit.
BITMSK = $DA

;; KEYSET's new length.
KEYSIZ = $DA

;; MOVLINE's source line; INIT80's character ROM pointer.
SEDSAL = $DA

;; KEYSET's end of all the keys' text.
KEYLEN = $DB

;; CRSRON's attribute.
SAVER = $DB

;; KEYSET's key, 0 to 9.
KEYNUM = $DC

;; MOVLINE's source attributes.
SEDEAL = $DC

;; KEYSET's start of the next key's text.
KEYNXT = $DD

;; KEYSET's bank configuration (GETCFG).
KEYBNK = $DE

;; SAVEPOS's column.
SEDT1 = $DE

;; KEYSET's index in PKYDEF.
KEYTMP = $DF

;; SAVEPOS's row.
SEDT2 = $DF

;; The cursor's line in screen memory.
PNT = $E0

;; The cursor's line in colour RAM or the 80-column attributes.
USER = $E2

;; The window: its bottom row, top row, left column and right column.
SCBOT = $E4

SCTOP = $E5

SCLF = $E6

SCRT = $E7

;; The input line's start: row (bit 7 set for none) and column.
LSXP = $E8

LSTP = $E9

;; The input line's end column.
INDX = $EA

;; The cursor's row and column.
TBLX = $EB

PNTR = $EC

;; The screen's last row and column.
LINES = $ED

COLUMNS = $EE

;; The character PRINT is handling.
DATAX = $EF

;; The last character printed, for ESC and HOME.
LSTCHR = $F0

;; The colour, or the 80-column attribute, to print in.
COLOR = $F1

;; The colour or attribute READCHR read.
TCOLOR = $F2

;; $80 in reverse mode.
RVS = $F3

;; Bit 0 set in quote mode.
QTSW = $F4

;; The inserts pending.
INSRT = $F5

;; $FF in auto-insert mode.
INSFLG = $F6

;; Bit 7 locks the character set; bit 6 turns off NO SCROLL and CONTROL-S.
LOCKS = $F7

;; Bit 7 stops scrolling at the window's bottom (UDCRSR, NEXTLIN) and makes SCROLL take a whole logical line; bit 6
;; stops linking lines. C128PRG's name is SCROLL, which M128 gives the routine.
SCROLL_FLAGS = $F8

;; Bit 7 silences the bell.
BEEPER = $F9

;; The RAM routine that reads (FETVEC),Y in bank configuration X; the caller stores the page 0 address in FETVEC.
FETCH = $02A2

FETVEC = $02AA

;; The editor's vectors: PRINT's control codes, its characters from 128 up, ESC sequences, the key logic and the
;; key store.
CTLVEC = $0334

SHFVEC = $0336

ESCVEC = $0338

KEYVEC = $033A

KEYCHK = $033C

;; The decode tables' addresses: normal, SHIFT, Commodore, CONTROL, ALT and CAPS LOCK.
DECODE = $033E

;; The keyboard buffer.
KEYD = $034A

;; The tab stops: a bit per column, 10 bytes.
TABMAP = $0354

;; The line links: a bit per row, set when the row goes on from the one above, 4 bytes.
BITABL = $035E

;; The RAM part of the kernal's DMA_CALL.
DMA = $03F0

;; Bit 6 set once the decode tables and function keys are set up.
INIT_STATUS = $0A04

;; The keyboard buffer's size.
XMAX = $0A20

;; $0D while CONTROL-S or NO SCROLL holds output.
PAUSE = $0A21

;; Key repeat: bit 7 for every key, bit 6 for none.
RPTFLG = $0A22

;; The delay between repeats.
KOUNT = $0A23

;; The delay before a key repeats.
DELAY = $0A24

;; The delay between SHIFT Commodore toggles.
LSTSHF = $0A25

;; The 40-column cursor: bit 7 showing, bit 6 not blinking.
BLNON = $0A26

;; Nonzero turns the 40-column cursor off.
BLNSW = $0A27

;; The 40-column cursor's blink count.
BLNCT = $0A28

;; The character and colour under the 40-column cursor.
GDBLN = $0A29

GDCOL = $0A2A

;; The 80-column cursor's mode (R10).
CURMOD = $0A2B

;; The VIC's text screen and characters (for $D018), and bitmap.
VM1 = $0A2C

VM2 = $0A2D

;; The 80-column screen's and attributes' page.
VM3 = $0A2E

VM4 = $0A2F

;; The row of the input line's last nonspace character (INDX is its column).
LINTMP = $0A30

;; Saved X and Y for the 80-column routines.
SAV80A = $0A31

SAV80B = $0A32

;; The 80-column attribute under the cursor.
CURCOL = $0A33

;; The split screen's raster line.
SPLIT = $0A34

;; The 40-column screen's page.
LDTB1_SA = $0A3B

;; The end of a VDC block fill (VDC_BLOCK).
CLR_EA_LO = $0A3C

CLR_EA_HI = $0A3D

;; The inactive screen's variables (PNT to one past BEEPER), and its tab stops and line links.
SWAP_VARIABLES = $0A40

SWAP_TABS = $0A60

;; The function keys' lengths (10 bytes), then their text.
PKYBUF = $1000

PKYDEF = $100A

;; The screen editor's jump table, at fixed addresses. JCINT: CINT.
JCINT = $C000

;; DISPLY.
JDISPLY = $C003

;; KEYIN, the kernal's GETIN from the keyboard.
JKEYIN = $C006

;; GETSCRN (Commodore's LOOP5), the kernal's BASIN from the keyboard or screen.
JGETSCRN = $C009

;; PRINT, the screen's BSOUT.
JPRINT = $C00C

;; SCRORG.
JSCRORG = $C00F

;; SCNKEY.
JSCNKEY = $C012

;; REPEAT.
JREPEAT = $C015

;; PLOT.
JPLOT = $C018

;; CRSR80.
JCRSR80 = $C01B

;; ESCAPE_KEY, the ESC handler, without going through ESCVEC.
JESCAPE = $C01E

;; KEYSET.
JKEYSET = $C021

;; SCNIRQ.
JSCNIRQ = $C024

;; INIT80.
JINIT80 = $C027

;; SWAPPER.
JSWAPPER = $C02A

;; WINDOW.
JWINDOW = $C02D

;; The 40-column screen's lines: the low bytes of their addresses, row * 40 (SETADDR doubles them for the 80-column
;; screen's rows of 80).
;; Also: LDTB2 (C128PRG)
SADDRTBL = $C033

;; The high bytes, for the screen at $0400 (SETADDR uses the low 2 bits, with LDTB1_SA or VM3).
LDTB1 = $C04C

;; The editor's vectors at reset, copied to CTLVEC to KEYCHK.
SCNVCTRS = $C065

;; The decode tables' addresses at reset, copied to DECODE: normal, SHIFT, Commodore, CONTROL, ALT (normal's) and
;; CAPS LOCK.
KEYPTRS = $C06F

;; Initializes the editor: the VIC bank and character ROM, the variables of both screens (VARTBL), the vectors
;; (SCNVCTRS), the key table pointers and function keys unless INIT_STATUS bit 6 says they are set, the tab stops, and
;; clears both screens, leaving the one the 40/80 key picks active.
CINT = $C07B

COPY_SCREEN_VARIABLES = $C0E8

COPY_VECTORS = $C0F8

COPY_KEY_TABLES = $C108

COPY_KEY_DEFINITIONS = $C113

CLEAR_SCREENS = $C124

CINT_DONE = $C141

;; Clears the window and homes the cursor.
CLEAR = $C142

CLEAR_NEXT_LINE = $C145

HOME = $C150

HOME_COLUMN = $C156

;; Points PNT and USER at the cursor's line.
SETLINE = $C15C

;; Points PNT at line X of the screen and USER at its attributes (colour RAM, or the 80-column attributes).
;; In: X = the line
;; Keeps: X, Y
SETADDR = $C15E

STORE_LINE_LOW = $C166

VIC_LINE_HIGH = $C177

STORE_LINE_HIGH = $C17A

SET_ATTRIBUTE_ADDRESS = $C17C

VIC_COLOR_HIGH = $C18D

STORE_ATTRIBUTE_HIGH = $C191

;; The editor's part of the IRQ: on the VIC's raster interrupt, sets the VIC up for the text, bitmap or split screen
;; (GRAPHM); then, at all but some of a split screen's interrupts, scans the keyboard (SCNKEY) and blinks the 40-column
;; cursor (CRSR40).
;; Out: carry = set when it scanned the keyboard
SCNIRQ = $C194

CHECK_MODE = $C1A3

BOTTOM_PART = $C1AE

SET_BITMAP_MODE = $C1BD

SET_MULTICOLOR = $C1DA

SET_TEXT_MODE = $C1DF

SPLIT_DELAY = $C201

SET_VIC = $C207

CHECK_FAST_SPLIT = $C214

SCAN_KEYBOARD = $C229

SCNIRQ_DONE = $C233

;; Also: LP2 (M128)
;; Takes the next key: from a function key's text first, then from the keyboard buffer.
;; Out: A = the key; carry = clear; interrupts on
KEYIN = $C234

FROM_KEY_BUFFER = $C244

SHIFT_KEY_BUFFER = $C247

;; GETSCRN's keyboard part: prints a key, then waits for the next with the cursor on, until RETURN, which sets up the
;; line (the input row and columns) for reading back from the screen.
KEYLIN = $C258

WAIT_KEY_CURSOR = $C25B

WAIT_KEY = $C25E

CHECK_INPUT_END = $C292

SET_INPUT_ROW = $C294

SET_INPUT_COLUMN = $C296

;; Also: LOOP5 (M128)
;; Returns the next character of an input line (Commodore's LOOP5). With CRSW zero, reads keys, printing them, until
;; RETURN, then returns the line's characters from the screen one at a time, and a RETURN at its end.
;; Out: A = the character; carry = clear
;; Keeps: X, Y
GETSCRN = $C29B

END_OF_INPUT = $C2A5

ECHO_RETURN = $C2B5

RETURN_CR = $C2B8

READ_SCREEN_CHAR = $C2BC

CHECK_QUOTED = $C2CE

SET_BIT6 = $C2D4

CONVERTED = $C2D8

NEXT_INPUT_COLUMN = $C2EC

CHECK_PI = $C2EF

RETURN_CHAR = $C2F5

;; Toggles quote mode (QTSW) when A is a quote.
;; In: A = the character
;; Out: A = the character
;; Keeps: X, Y
QUOTECK = $C2FF

QUOTECK_DONE = $C30B

;; PRINT's exit: keeps the character as LSTCHR, moves the 80-column cursor, ends quote mode while inserts are pending,
;; and restores the registers PRINT saved.
;; Out: carry = clear
PRNTEXIT = $C30C

RESTORE_REGISTERS = $C319

;; Shows a character, as a screen code, at the cursor and advances it: SETCHAR sets bit 6 first, SETCHAR_CODE doesn't,
;; and both set bit 7 in reverse mode. It uses up a pending insert (INSRT, which INSERT counts), and in auto-insert mode
;; opens a space first.
SETCHAR = $C320

SETCHAR_CODE = $C322

SET_REVERSE = $C326

CHECK_INSERTS = $C328

CHECK_AUTO_INSERT = $C32E

SHOW_CHAR = $C33B

;; Moves the cursor one place right, unless it is at the window's end with scrolling off. From the right margin it goes
;; to the next row, which, unless already linked, becomes a new row (OPENLIN) linked to the one above, unless the linker
;; is off.
;; In: Y = the cursor's column
;; Out: carry = set when it didn't move, or the linker left the new row unlinked
UDCRSR = $C33E

ADVANCE_CURSOR = $C34C

UDCRSR_CLEAR = $C361

UDCRSR_DONE = $C362

;; Moves the cursor down a row, scrolling at the window's bottom (or going to the top with scrolling off).
NEXTLIN = $C363

SCROLL_FOR_ROW = $C373

DOWN_ROW = $C377

SET_NEW_ROW = $C379

;; Opens a blank row at the cursor's, moving it and the rows below down a row (the bottom one is lost) with their links,
;; and links the blank row to the one above.
OPENLIN = $C37C

OPEN_FROM_BOTTOM = $C386

MOVE_LINE_DOWN = $C388

CLEAR_OPENED_LINE = $C3A0

;; Scrolls the window up a row (SCRLUP) and unlinks the new top row. With SCROLL_FLAGS bit 7 set it goes on while the
;; top row continued a line, so a whole logical line goes.
SCROLL = $C3A6

FIND_TOP_LINE_END = $C3A8

ADJUST_ROWS = $C3B8

ADJUST_SAVED_ROW = $C3C0

SCROLL_ROW = $C3C8

SCROLL_DONE = $C3DB

;; Moves the window's lines from row X + 1 to the bottom up a row, with their links, and clears the bottom row. Holding
;; the Commodore key slows it down.
;; In: X = the row
SCRLUP = $C3DC

CLEAR_BOTTOM_ROW = $C3F4

SLOW_SCROLL = $C405

SCRLUP_DONE = $C40C

;; Copies line X, from column Y to the right margin, to the line PNT and USER point at.
;; In: X = the line to copy; Y = the first column
MOVLINE = $C40D

MOVE_VIC_LINE = $C428

MOVE_VDC_LINE = $C436

;; Unlinks line X and fills it, from the left margin to the right margin, with spaces in the current colour (COLOR).
;; In: X = the line
;; Out: X = the line; Y = SCRT
CLRLINE = $C4A5

;; Fills line X from column Y to the right margin with spaces in the current colour.
;; In: X = the line; Y = the first column
;; Out: X = the line; Y = SCRT
CLEAR_TO_MARGIN = $C4AA

CLEAR_VIC_CHAR = $C4B2

CLEAR_VDC_LINE = $C4C0

FILL_VDC_ATTRIBUTES = $C50B

CLEAR_DONE = $C536

;; Fills or copies VDC memory a block at a time: writes the word count (R30), which starts the 8563's fill or copy at
;; the update address, waits for it, and goes on a byte at a time while the update address's high byte (R18) is below
;; CLR_EA_HI or its low byte (R19) is below CLR_EA_LO. VDC_BLOCK_ONE starts with 1 byte.
;; In: A = the first count (VDC_BLOCK)
VDC_BLOCK_ONE = $C53C

VDC_BLOCK = $C53E

WAIT_VDC_BLOCK = $C543

;; Scans the keyboard: sets SHFLAG from the shift keys (and CAPS LOCK) and SFDX to the key (88 for none), points KEYTAB
;; at the normal table, then goes through KEYVEC. With no key down it goes straight to NEW_KEY.
SCNKEY = $C55D

SCAN_MATRIX = $C57D

SELECT_COLUMN = $C58E

SELECT_EXTRA_COLUMN = $C597

READ_ROWS = $C59A

DEBOUNCE = $C59D

CHECK_ROW = $C5A5

SET_SHIFT_BIT = $C5B7

SAVE_KEY = $C5BC

NEXT_KEY = $C5BF

KEYS_SCANNED = $C5D7

;; KEYVEC's default: handles NO SCROLL, SHIFT plus the Commodore key (the character set), CONTROL-S, and, for the shift
;; keys that have one, points KEYTAB at their table.
;; In: A = SFDX
KEYLOGIC = $C5E1

CHECK_SHIFT_KEYS = $C5F8

TOGGLE_VIC_CASE = $C620

SET_SHIFT_DELAY = $C628

CHECK_CONTROL_KEY = $C62F

KEYLOGIC_DONE = $C643

PICK_CAPS_TABLE = $C644

PICK_TABLE = $C646

;; Decodes the key (SFDX) through KEYTAB and handles key repeat, then stores a new key through KEYCHK.
REPEAT = $C651

SAME_KEY = $C661

COUNT_REPEAT_DELAY = $C67E

COUNT_REPEAT = $C688

NEW_KEY = $C697

;; KEYCHK's default: starts a function key's text (PFKCHRS), or adds the key to the keyboard buffer unless it is full.
;; In: A = the key
STORE_KEY = $C6AD

CHECK_FUNCTION_KEY = $C6AF

SCNKEY_DONE = $C6C4

FUNCTION_KEY = $C6CA

SUM_KEY_LENGTHS = $C6D1

SET_KEY_INDEX = $C6DA

;; The codes of the function keys, F1 to F8, SHIFT RUN/STOP and HELP, in PKYBUF's order.
PFKCHRS = $C6DD

;; Blinks the 40-column cursor, while that screen is active: every 20th call, shows the character at the cursor reversed
;; in the current colour, or puts it back in its own (GDBLN, GDCOL), unless the cursor is off (BLNSW) or set not to
;; blink.
CRSR40 = $C6E7

SHOW_BLINK = $C71F

CRSR40_DONE = $C72C

;; Prints a character on the screen (the screen's BSOUT): a control code, an escape sequence, or a character at the
;; cursor, which then advances. Returns through PRNTEXIT.
;; In: A = the character
;; Out: carry = clear
;; Keeps: A, X, Y
PRINT = $C72D

WAIT_PAUSE = $C734

CHECK_SHIFTED = $C756

CHECK_CONTROL_CODE = $C75C

MAKE_SCREEN_CODE = $C767

;; RETURN (and SHIFT RETURN): unlinks the row after FINDEND's place (the logical line's last nonspace character), moves
;; the cursor to the next row's left margin (NEXTLIN), and ends the modes (MODESOFF).
RTRN = $C76F

;; Ends quote, reverse and insert modes, and flashing and underline (ESC O).
MODESOFF = $C77D

;; The control codes below 32 that PRINT acts on.
CONTROL_CODES = $C78C

;; The addresses, less 1 for the RTS that reaches them, of the routines for CONTROL_CODES.
CONTROL_DISPATCH = $C79A

CONTROL_CHAR = $C7B6

;; CTLVEC's default: handles a control code below 32. In quote or insert mode the code shows as a reverse character,
;; except DELETE outside insert mode.
;; In: A = the code
CONTRL = $C7B9

SHOW_CONTROL = $C7C9

FIND_CONTROL_CODE = $C7D0

NEXT_CONTROL_CODE = $C7D2

;; Sets the colour (COLOR) for a colour code: the VIC's colour, or the VDC's RGBI value in the low nibble.
;; In: A = the code
COLORSET = $C7DA

FIND_COLOR_CODE = $C7DC

SET_VIC_COLOR = $C7E5

SET_VDC_COLOR = $C7EC

COLORSET_DONE = $C7F5

DISPATCH_CONTROL = $C7F6

SHIFTED_CHAR = $C802

;; SHFVEC's default: handles a character from 128 up: codes 128 to 159 are controls (or reverse characters in quote
;; mode), the rest show at the cursor.
;; In: A = the character
SHIFTD = $C805

SHOW_SHIFTED = $C811

SHIFTED_CONTROL = $C814

SHOW_SHIFTED_CONTROL = $C818

CHECK_INSERT_KEY = $C81D

CHECK_SHIFTED_CODES = $C824

CHECK_UNDERLINE_OFF = $C83B

CHECK_FLASH_OFF = $C842

CHECK_CLEAR = $C849

CHECK_COLOR = $C850

;; Cursor right (29).
CURSOR_RIGHT = $C854

;; Cursor down (17).
CURSOR_DOWN = $C85A

CHECK_NEW_LINE = $C85D

CURSOR_CLEAR = $C865

CURSOR_DONE = $C866

;; Cursor up (145), not above the window.
CURSOR_UP = $C867

UP_ROW = $C86D

;; Cursor left (157), wrapping to the row above.
CURSOR_LEFT = $C875

;; Lower case (14): the VIC's lower case set, or the VDC's alternate set (COLOR bit 7).
LOWERCASE = $C880

VDC_LOWERCASE = $C88B

;; Upper case (142).
UPPERCASE = $C892

SET_VM1 = $C89B

VDC_UPPERCASE = $C89F

;; Locks the character set (11): SHIFT and the Commodore key no longer switch it.
CASE_LOCK = $C8A6

;; Unlocks the character set (12).
CASE_UNLOCK = $C8AC

SET_LOCKS = $C8B0

;; Home (19): the window's top left; a second one in a row also makes the window the whole screen.
CURSOR_HOME = $C8B3

HOME_CURSOR = $C8BC

;; Reverse off (146).
REVERSE_OFF = $C8BF

;; Reverse on (18).
REVERSE_ON = $C8C2

;; Underline on (2).
UNDERLINE_ON = $C8C7

;; Underline off (130).
UNDERLINE_OFF = $C8CE

;; Flashing on (15).
FLASH_ON = $C8D5

;; Flashing off (143).
FLASH_OFF = $C8DC

;; Insert (148): opens a space at the cursor, moving the rest of the logical line right, and counts an insert (INSRT).
;; Past the line's last character it only counts; when the line can't grow it does nothing.
INSERT = $C8E3

CHECK_INSERT_ROOM = $C8EF

MOVE_RIGHT = $C8F6

COUNT_INSERT = $C912

INSERT_DONE = $C918

;; Delete (20): moves the cursor left and the rest of the logical line left over it, clearing the last place.
DELETE = $C91B

DELETE_NEXT = $C923

;; Moves the cursor back to where SAVEPOS kept it (SEDT1, SEDT2).
RSTRPOS = $C932

;; Moves the character after the cursor left a place, and the cursor right.
DELCHAR = $C93D

;; Tab (9): moves the cursor to the next tab stop, or the right margin.
TAB = $C94F

FIND_TAB = $C951

TAB_TO_MARGIN = $C95C

;; Sets or clears the tab stop at the cursor (24).
SET_TAB = $C961

;; Finds column Y's bit in TABMAP.
;; In: Y = the column
;; Out: A = its TABMAP byte; X = the byte's index; BITMSK = the bit; zero = clear when the tab stop is set
;; Keeps: Y
TESTTAB = $C96C

;; Clears every tab stop (ESC Z).
CLEAR_TABS = $C980

;; Sets a tab stop every 8 columns (ESC Y).
DEFAULT_TABS = $C983

STORE_TABS = $C987

TABS_DONE = $C98D

;; Bell (7): a short tone on voice 1, unless BEEPER is set.
BELL = $C98E

;; Line feed (10): moves the cursor down a row from the logical line's last nonspace character (FINDEND), keeping its
;; column.
LINE_FEED = $C9B1

;; Goes through ESCVEC with the character after ESC.
;; In: A = the character
ESCAPE = $C9BE

;; ESCVEC's default: ESC ESC ends the modes (MODESOFF); ESC and @ to Z go through ESCTBL.
;; In: A = the character
ESCAPE_KEY = $C9C1

DISPATCH_ESCAPE = $C9CA

ESCAPE_DONE = $C9DD

;; The addresses, less 1 for the RTS that reaches them, of the ESC sequences @ to Z.
ESCTBL = $C9DE

;; Sets the window's top left corner at the cursor (ESC T).
SETTOP = $CA14

;; Sets the window's bottom right corner at the cursor (ESC B).
SETBTM = $CA16

;; Sets a corner of the window and clears the line links.
;; In: carry = clear for the top left, set for the bottom right; A = the row; X = the column
WINDOW = $CA1B

SET_BOTTOM_RIGHT = $CA1D

;; Makes the window the whole screen, and clears the line links.
FULLW = $CA24

SET_TOP_LEFT = $CA2E

CLEAR_LINKS = $CA32

CLEAR_LINK_BYTE = $CA36

;; Inserts a blank line at the cursor (ESC I).
INSERT_LINE = $CA3D

INSERT_LINE_DONE = $CA51

;; Deletes the cursor's logical line (ESC D), scrolling the window below it up.
DELETE_LINE = $CA52

;; Erases from the cursor to the end of the logical line (ESC Q).
ERASE_TO_END = $CA76

ERASE_ROW_END = $CA79

ERASE_DONE = $CA88

;; Erases from the logical line's start to the cursor (ESC P).
ERASE_TO_START = $CA8B

ERASE_BACK = $CA8E

ERASE_PREVIOUS = $CA9A

;; Erases from the cursor to the end of the window (ESC @).
ERASE_TO_WINDOW_END = $CA9F

ERASE_NEXT_ROW = $CAA2

;; Scrolls the window up through SCROLL (ESC V).
SCROLL_UP = $CABC

;; Scrolls the window down a line (ESC W).
SCROLL_DOWN = $CACA

OPEN_TOP_LINE = $CAD5

;; Allows scrolling (ESC L).
SCROLLING_ON = $CAE2

;; Stops scrolling (ESC M).
SCROLLING_OFF = $CAE5

;; Ends auto-insert mode (ESC C).
AUTO_INSERT_OFF = $CAEA

;; Starts auto-insert mode (ESC A).
AUTO_INSERT_ON = $CAED

;; Makes the 80-column cursor a block (ESC S).
SOLID_CURSOR = $CAF2

;; Makes the 80-column cursor an underline (ESC U).
UNDERLINE_CURSOR = $CAFE

;; Stops the cursor blinking (ESC E).
BLINK_OFF = $CB0B

SET_CURSOR_MODE = $CB14

VIC_BLINK_OFF = $CB1A

;; Makes the cursor blink (ESC F).
BLINK_ON = $CB21

VIC_BLINK_ON = $CB2E

SET_BLNON = $CB33

CURSOR_MODE_DONE = $CB36

;; Allows the bell (ESC G).
BELL_ON = $CB37

;; Silences the bell (ESC H).
BELL_OFF = $CB3A

;; Makes the 80-column screen reverse (ESC R).
REVERSE_SCREEN = $CB3F

;; Makes the 80-column screen normal (ESC N).
NORMAL_SCREEN = $CB48

SET_SCREEN_MODE = $CB4F

;; Moves the cursor a place right (UDCRSR) from the logical line's last nonspace character (FINDEND) (ESC K).
END_OF_LINE = $CB52

;; Reads the character and attribute at the cursor.
;; Out: A = the screen code; TCOLOR = its colour or attribute; Y = PNTR
READCHR = $CB58

READ_VDC_CHAR = $CB65

;; Tests whether the cursor's line (TESTLINK) or line X (TEST_LINE) is linked to the one above.
;; Out: carry = set when it is; X = the line
;; Keeps: Y
TESTLINK = $CB74

TEST_LINE = $CB76

;; Links the cursor's line (SETLINK) or line X (SET_LINE) to the one above when carry is set, or unlinks it when clear.
;; Out: X = the line
;; Keeps: Y
SETLINK = $CB81

SET_LINE = $CB83

;; Unlinks line X from the one above.
;; In: X = the line
;; Out: X = the line (back from BITMSK)
;; Keeps: Y
UNLINK = $CB85

STORE_LINKS = $CB8D

RESTORE_LINE = $CB90

;; Links line X to the one above, unless the linker is off (SCROLL_FLAGS bit 6).
;; In: X = the line
;; Out: X = the line (back from BITMSK)
;; Keeps: Y
LINK = $CB93

;; Finds line X's bit in BITABL.
;; In: X = the line
;; Out: A = the bit; X = the byte's index; BITMSK = the line
;; Keeps: Y
FINDLINK = $CB9F

;; Moves the cursor to the start of the logical line (ESC J).
START_OF_LINE = $CBB1

FIND_LINE_START = $CBB5

SET_START_LINE = $CBC0

;; Finds the logical line's end: moves the cursor onto its last nonspace character (or the first row's left margin when
;; the line is blank) and sets INDX to that column.
;; Out: X = TBLX; Y = INDX
FINDEND = $CBC3

CHECK_LAST_CHAR = $CBD3

BACK_ONE = $CBE5

SET_LINE_END = $CBEA

;; Moves the cursor right, to the next row's left margin from the right margin.
;; Out: carry = set when it went to the next row; Y = PNTR
;; Keeps: A
FORWARD = $CBED

SET_COLUMN = $CBFB

;; Moves the cursor left, to the row above's right margin from the left margin.
;; Out: carry = set when it was already at the window's top left; zero = set, with carry clear, when it went to the row
;; above
;; Keeps: A
RETREAT = $CC00

PREVIOUS_ROW = $CC09

SET_RETREAT_COLUMN = $CC18

RETREAT_DONE = $CC1D

;; Keeps the cursor's column in SEDT1 and row in SEDT2.
;; Out: Y = PNTR; X = TBLX
SAVEPOS = $CC1E

;; Shows a space at the cursor in the current colour, without flashing, underline or reverse.
SPACE = $CC27

;; Shows a screen code at the cursor in the current colour (COLOR).
;; In: A = the screen code
DISPLY1 = $CC2F

;; Shows a screen code at the cursor in the colour READCHR read (TCOLOR).
;; In: A = the screen code
DISPLY2 = $CC32

;; Shows a screen code at the cursor, and has the 40-column cursor blink again soon (BLNCT = 2).
;; In: A = the screen code; X = the colour or attribute
DISPLY = $CC34

STORE_CHAR = $CC40

STORE_VDC_CHAR = $CC4A

;; Returns the window's size.
;; Out: X = its columns less 1; Y = its rows less 1; A = the screen's last column (COLUMNS)
SCRORG = $CC5B

;; Reads or sets the cursor's place in the window.
;; In: carry = set to read; clear to set, with X = the row and Y = the column
;; Out: carry = set when the place is outside the window (nothing changes); X = the row and Y = the column after a read
PLOT = $CC6A

CHECK_PLOT_COLUMN = $CC77

PLOT_OUTSIDE = $CC84

PLOT_DONE = $CC85

SET_PLOT = $CC86

READ_PLOT = $CC95

;; Gives a function key new text.
;; In: X = the key, 1 to 10; Y = the text's length; A = the page 0 address of the text's address, followed by its bank
;; Out: carry = set when there is no room
KEYSET = $CCA2

MOVE_DEFINITIONS_UP = $CCD5

MOVE_DEFINITIONS_DOWN = $CCE3

MOVE_DOWN_NEXT = $CCE8

COPY_DEFINITION = $CCF6

COPY_DEFINITION_BYTE = $CD05

KEYSET_DONE = $CD1E

KEYSET_RETURN = $CD1F

;; Adds the lengths of the keys before key X: where its text starts in PKYDEF.
;; In: X = the key, 0 to 9 (10 for the end of all of them)
;; Out: A = the offset
KEY_OFFSET = $CD20

ADD_KEY_LENGTH = $CD23

KEY_OFFSET_DONE = $CD2B

;; Switches screens (ESC X).
SWITCH_SCREEN = $CD2C

;; Switches between the 40- and 80-column screens: swaps the screen variables with their copy at $0A40, the tab stops
;; and line links with theirs at $0A60, and flips MODE.
SWAPPER = $CD2E

SWAP_SCREEN_VARIABLES = $CD30

SWAP_TABS_AND_LINKS = $CD40

CRSR80_DONE = $CD56

;; Puts the 80-column cursor (R14-R15) at the cursor's place, when the 80-column screen is active.
CRSR80 = $CD57

;; Turns the cursor on: the 80-column cursor takes the current colour, the 40-column one starts blinking.
CRSRON = $CD6F

WRITE_CURSOR_MODE = $CD91

VIC_CURSOR_ON = $CD99

;; Turns the cursor off, putting back the character or attribute under it.
;; In: A = nonzero (the 40-column cursor's BLNSW)
CRSROFF = $CD9F

VIC_CURSOR_OFF = $CDB3

CRSROFF_DONE = $CDC9

;; Writes A to VDC memory at the update address (R31), which then advances.
;; Keeps: A, Y
WRITE80 = $CDCA

;; Writes A to VDC register X.
;; Keeps: A, X, Y
WRITEREG = $CDCC

WAIT_WRITE = $CDCF

;; Reads VDC memory at the update address (R31), which then advances.
;; Out: A = the byte
;; Keeps: Y
READ80 = $CDD8

;; Reads VDC register X.
;; Out: A = the value
;; Keeps: X, Y
READREG = $CDDA

WAIT_READ = $CDDD

;; Sets the VDC's update address (R18-R19) to column Y of the line PNT points at.
;; Keeps: Y
SCNPOS = $CDE6

;; Sets the VDC's update address (R18-R19) to column Y of the attributes USER points at.
;; Keeps: Y
ATTRPOS = $CDF9

;; Copies the character ROM (bank 14's $D000-$DFFF) to the VDC's character memory at $2000, padding each 8-byte
;; character to 16.
INIT80 = $CE0C

COPY_CHARACTER = $CE23

PAD_CHARACTER = $CE34

;; The colour codes, in the VIC's colour order.
COLORTBL = $CE4C

;; The VDC's RGBI value for each VIC colour.
COLOR80 = $CE5C

;; The bits of a byte, from bit 7 down: the masks for TABMAP and BITABL.
MASKTBL = $CE6C

;; The screen variables (PNT to BEEPER) at reset: the 40-column screen's, then (VARTBL_80) the 80-column screen's. CINT
;; copies 27 bytes from each, one past the end.
VARTBL = $CE74

VARTBL_80 = $CE8E

;; The function keys' text at reset: the 10 lengths (PKYBUF), then the text (PKYDEF).
KEYDEFS = $CEA8

KEYDEFS_END = $CEF5

;; -05's FUNCTION_KEY: ignores a function key while another's text is still being typed (KYNDX), and returns
;; through SCNKEY_DONE.
FUNCTION_KEY_PATCH = $CF00

PATCH_SUM_LENGTHS = $CF0C

PATCH_SET_INDEX = $CF14

PATCH_DONE = $CF16

;; -05's DMA_CALL (the kernal's jump table entry at $FF50 comes here): for the transfer, sets the VIC's bank in
;; the RAM configuration register (bits 6-7), which the expansion's DMA reaches, to bank X's RAM bank (from
;; GETCFG's table), runs DMA with X = that configuration and interrupts off, then puts the register back.
;; In: X = the bank; Y = the DMA command
DMA_CALL_PATCH = $CF80

SCROLY = $D011

RASTER = $D012

SCROLX = $D016

VMCSB = $D018

VICIRQ = $D019

;; The extra keyboard lines.
XSCAN = $D02F

;; Bit 0 set at 2 MHz.
CLKRATE = $D030

FREHI1 = $D401

VCREG1 = $D404

ATDCY1 = $D405

SUREL1 = $D406

SIGVOL = $D418

;; Bit 7 clear while the 40/80 key is down.
MMUMCR = $D505

MMURCR = $D506

VDCADR = $D600

VDCDAT = $D601

D1PRA = $DC00

D1PRB = $DC01

D2PRA = $DD00

;; GETCFG's table: the MMU configuration for each bank.
CONFIGURATIONS = $F7F0

GETCFG = $FF6B

INDFET = $FF74

CLRCH = $FFCC

