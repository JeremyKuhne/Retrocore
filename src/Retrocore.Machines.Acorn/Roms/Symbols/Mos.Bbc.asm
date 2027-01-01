; rom: $C000-$FFFF sha256=2d9fea69017864f6962704481829f95fee08446c8c3a13826d5d4e44000ac9de
; data: $C000-$C2FF
; data: $C303-$C4BF
; data: $D940-$D9CC
; data: $DBDB-$DBE5
; data: $DF0C-$DF88
; data: $E268-$E274
; data: $E311-$E31C
; data: $E31E-$E326
; data: $E3EA-$E3F5
; data: $E435-$E44F
; data: $E5B3-$E656
; data: $E824-$E82C
; data: $E9AD-$E9B5
; data: $EA90-$EA9B
; data: $EAD2-$EAD8
; data: $EB40-$EB43
; data: $EDFB-$EE12
; data: $F03B-$F044
; data: $F04A-$F054
; data: $F05B-$F064
; data: $F06B-$F084
; data: $F08B-$F094
; data: $F09B-$F0A4
; data: $F0C1-$F0CA
; data: $F1A3-$F1B0
; data: $F1FA-$F201
; data: $F251-$F252
; data: $F524-$F528
; data: $F581-$F587
; data: $F644-$F64E
; data: $F675-$F684
; data: $F724-$F72C
; data: $F94A-$F95C
; data: $F9AC-$F9B3
; data: $F9BA-$F9C3
; data: $FA8F-$FA96
; data: $FA9A-$FAA1
; data: $FAA5-$FAAD
; data: $FAC2-$FAD1
; data: $FBB2-$FBBA
; data: $FBFF-$FEFF
; data: $FFB6-$FFB8
; data: $FFFA-$FFFF
; equate: ACIA_CONTROL
; equate: ACIA_DATA
; equate: ACIA_STATUS
; equate: ADC_COMMAND
; equate: ADC_HIGH
; equate: ADC_LOW
; equate: ADC_STATUS
; equate: CRTC_ADDRESS
; equate: CRTC_DATA
; equate: FRED
; equate: JIM
; equate: JIM_VECTOR
; equate: KEY_TABLE
; equate: ROMSEL
; equate: SERIAL_ULA
; equate: SHEILA
; equate: SYS_VIA_ACR
; equate: SYS_VIA_DDRA
; equate: SYS_VIA_DDRB
; equate: SYS_VIA_IER
; equate: SYS_VIA_IFR
; equate: SYS_VIA_ORA_NH
; equate: SYS_VIA_ORB
; equate: SYS_VIA_PCR
; equate: SYS_VIA_T1CH
; equate: SYS_VIA_T1LH
; equate: SYS_VIA_T1LL
; equate: SYS_VIA_T2CH
; equate: SYS_VIA_T2CL
; equate: TUBE_R1_STATUS
; equate: TUBE_R3_DATA
; equate: USER_VIA_DDRA
; equate: USER_VIA_IER
; equate: USER_VIA_IFR
; equate: USER_VIA_ORA
; equate: USER_VIA_PCR
; equate: VIDEO_ULA_CONTROL
; equate: VIDEO_ULA_PALETTE
; location: ACIA_CONTROL_COPY, ACIA_IRQ_MASK, ADC_CHANNEL, ADC_CONVERSION
; location: ADC_HIGH_BYTES, ADC_LAST_CHANNEL, ADC_LOW_BYTES, ADC_MAX_CHANNEL
; location: ARGSV, AUTO_REPEAT_DELAY, AUTO_REPEAT_PERIOD, AUTO_REPEAT_TIMER
; location: AVAILABLE_RAM, BASIC_ROM, BELL_AMPLITUDE, BELL_CHANNEL
; location: BELL_DURATION, BELL_PITCH, BGETV, BPUTV
; location: BREAK_INTERCEPT, BRKV, BRK_ROM, BUFFER_BUSY
; location: BUFFER_END, BUFFER_START, BYTES_PER_CHARACTER, BYTES_PER_ROW
; location: BYTEV, CASSETTE_CRITICAL, CASSETTE_RS423_SELECT, CFS_BLOCK_EXEC
; location: CFS_BLOCK_FLAG, CFS_BLOCK_FLAGS, CFS_BLOCK_GAP, CFS_BLOCK_LENGTH
; location: CFS_BLOCK_LOAD, CFS_BLOCK_NAME, CFS_BLOCK_NUMBER, CFS_BLOCK_SIZE
; location: CFS_BLOCK_SPARE, CFS_INPUT_NAME, CFS_INPUT_OFFSET, CFS_LAST_CHARACTER
; location: CFS_LAST_FLAGS, CFS_NEXT_BLOCK, CFS_OPTIONS, CFS_OUTPUT_HEADER
; location: CFS_OUTPUT_OFFSET, CFS_RFS_SWITCH, CFS_SEARCH_NAME, CFS_STATUS
; location: CFS_TIMEOUT, CLIV, CLOCK_A, CNPV
; location: COLOUR_COUNT, COPYRIGHT_OFFSET, CURSOR_EDITING, CURSOR_START
; location: ECONET_OS_INTERCEPT, ECONET_RDCH_INTERCEPT, ECONET_WRCH_INTERCEPT, ENVELOPES
; location: ERROR_POINTER, ESCAPE_BREAK_EFFECT, ESCAPE_CHARACTER, ESCAPE_EFFECTS
; location: ESCAPE_FLAG, ESCAPE_KEY_STATUS, EVENT_ENABLE, EVNTV
; location: EXEC_HANDLE, EXTENDED_VECTORS, FILEV, FINDV
; location: FIRST_AUTO_REPEAT, FIRST_KEY_PRESSED, FLASH_COUNTER, FONT_EXPLOSION
; location: FONT_FLAGS, FONT_LOCATIONS, FSCV, FS_SCRATCH
; location: FS_WORKSPACE, GBPBV, GRAPHICS_BACKGROUND, GRAPHICS_BACKGROUND_ACTION
; location: GRAPHICS_CELL, GRAPHICS_CURSOR, GRAPHICS_CURSOR_INTERNAL, GRAPHICS_EOR_MASK
; location: GRAPHICS_FOREGROUND, GRAPHICS_FOREGROUND_ACTION, GRAPHICS_LINE, GRAPHICS_MASK
; location: GRAPHICS_ORIGIN, GRAPHICS_OR_MASK, GRAPHICS_WINDOW, GRAPHICS_WORK
; location: INKEY_TIMER, INPUT_BUFFER, INPUT_BUFFER_POINTER, INPUT_INTERPRETATION
; location: INPUT_SOURCE, INSV, INTERVAL_TIMER, IRQ1V
; location: IRQ2V, IRQ_A, KEYBOARD_DISABLE, KEYBOARD_SEMAPHORE
; location: KEYBOARD_STATUS, KEYV, LANGUAGE_ENTRY, LANGUAGE_ROM
; location: LAST_BREAK, LAST_KEY_PRESSED, LEFT_COLOUR_MASK, MARK_PERIOD
; location: MEMORY_MAP_TYPE, NETV, NMI_ROUTINE, OSFILE_BLOCK
; location: OSHWM, OS_A, OS_SCRATCH, OS_VARIABLES
; location: OS_WORK, OS_X, OS_Y, OUTPUT_BUFFER
; location: OUTPUT_CURSOR_Y, PAGED_LINES, PALETTE, PIXELS_PER_BYTE
; location: PRIMARY_OSHWM, PRINTER_DESTINATION, PRINTER_IGNORE, RDCHV
; location: REMV, RIGHT_COLOUR_MASK, ROLLOVER_WORK, ROMSEL_COPY
; location: ROM_FS_ROM, ROM_POINTER, ROM_TYPE, ROM_TYPE_TABLE
; location: ROW_TABLE, RS423_BUSY, RS423_HANDSHAKE, RS423_MODE
; location: RS423_SUPPRESS, RS423_TIMEOUT, SCREEN_BOTTOM, SCREEN_MODE
; location: SCREEN_SIZE, SCREEN_START, SERIAL_ULA_COPY, SERVICE_ENTRY
; location: SOFT_KEYS, SOFT_KEY_CONSISTENCY, SOFT_KEY_LENGTH, SOFT_KEY_POINTER
; location: SOUND_SEMAPHORE, SOUND_SUPPRESS, SOUND_WORKSPACE, SPACE_PERIOD
; location: SPEECH_PRESENT, SPEECH_SUPPRESS, SPOOL_HANDLE, STACK
; location: STARTUP_MESSAGE_BOOT, STARTUP_OPTIONS, SYS_VIA_IRQ_MASK, TAB_CHARACTER
; location: TELETEXT_CURSOR, TEXT_BACKGROUND, TEXT_CELL, TEXT_CURSOR_ADDRESS
; location: TEXT_CURSOR_X, TEXT_CURSOR_Y, TEXT_EOR_MASK, TEXT_FOREGROUND
; location: TEXT_OR_MASK, TEXT_POINTER, TEXT_WINDOW_BOTTOM, TEXT_WINDOW_LEFT
; location: TEXT_WINDOW_RIGHT, TEXT_WINDOW_TOP, TEXT_WINDOW_WIDTH, TIMER_SWITCH
; location: TUBE_CODE, TUBE_ESCAPE, TUBE_PRESENT, TUBE_TRANSFER
; location: TV_INTERLACE, TV_VERTICAL_ADJUST, UPTV, USERV
; location: USER_VIA_IRQ_MASK, VDUV, VDU_JUMP, VDU_QUEUE
; location: VDU_QUEUE_COUNT, VDU_QUEUE_END, VDU_STATUS, VDU_TEMP
; location: VIDEO_ULA_CONTROL_COPY, VIDEO_ULA_PALETTE_COPY, WORDV, WRCHV
; location: WRCH_DESTINATION
;; The names of the BBC Micro's MOS 1.20, $C000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../MosEquates.asm"

;; the window code bit for a point left of the graphics window
OUTSIDE_LEFT = 1

;; VDU_STATUS bit 0: the printer is on (VDU 2)
VDU_STATUS_PRINTER = 1

;; the window code bit for a point right of the graphics window
OUTSIDE_RIGHT = 2

;; VDU_STATUS bit 1: the text cursor wraps instead of scrolling
VDU_STATUS_NO_SCROLL = 2

;; the window code bit for a point below the graphics window
OUTSIDE_BELOW = 4

;; the PLOT number bit for absolute co-ordinates; clear for relative ones
PLOT_ABSOLUTE = 4

;; VDU_STATUS bit 2: paged mode (VDU 14)
VDU_STATUS_PAGED = 4

;; the centiseconds in a twentieth of a second, the unit of a note's duration
SOUND_TICKS = 5

;; the window code bit for a point above the graphics window
OUTSIDE_ABOVE = 8

;; the paged ROM service call, and NETV code, for an unrecognised OSWORD
SERVICE_UNRECOGNISED_OSWORD = 8

;; registers 12 and 13, the screen's start address, high byte first
CRTC_START_ADDRESS = 12

;; registers 14 and 15, the cursor's address, high byte first
CRTC_CURSOR_ADDRESS = 14

;; a cursor start register value whose blink mode shows no cursor
CURSOR_OFF = 32

;; VDU_STATUS bit 5: text goes to the graphics cursor (VDU 5)
VDU_STATUS_GRAPHICS_TEXT = 32

;; a soft BREAK restores &0200-&027D, up to <CURSOR_EDITING>
DEFAULTS_SOFT_BREAK = 126

;; bit 7: SHIFT reverses an engaged lock
KEY_STATUS_SHIFT_ENABLE = 128

;; VDU_STATUS bit 7: the VDU driver is disabled (VDU 21)
VDU_STATUS_DISABLED = 128

;; a hard BREAK restores &0200-&0286, up to <PRINTER_IGNORE>
DEFAULTS_HARD_BREAK = 135

;; power on restores &0200-&028C, up to <LANGUAGE_ROM>
DEFAULTS_POWER_ON = 141

;; the page a <VDU_ROUTINES_HIGH> entry with parameters counts its handler from
VDU_HANDLER_PAGE = 195

;; a command parameter that gives its handler the text as an offset in Y
COMMAND_TEXT_OFFSET = 255

;; the address of the current block's data, four bytes, &FFFFxxxx for this machine
CFS_DATA_ADDRESS = $B0

;; while saving, the address after the last byte to save, four bytes
CFS_SAVE_END = $B4

;; the number of the block expected next, two bytes
CFS_WANTED_BLOCK = $B4

;; the number of the block <SEARCH> stops at, two bytes
CFS_SEARCH_BLOCK = $B6

;; the pointer <PRINT_INLINE> walks through a message, then jumps through
CFS_MESSAGE_POINTER = $B8

;; zero, or decremented once for each block error reported since the last line
CFS_ERRORS = $BA

;; the operation's options, a nibble of <CFS_OPTIONS> in bits 4-7
CFS_CURRENT_OPTIONS = $BB

;; the byte being written or just read, and the discard flag while data arrives
CFS_BYTE = $BD

;; the CRC being worked out, low byte then high byte
CFS_CRC = $BE

;; bit 7 set once the interrupt has taken a byte to write or delivered one read
CFS_BYTE_DONE = $C0

;; nonzero when the last header read failed its CRC
CFS_HEADER_BAD = $C1

;; the state of <CASSETTE_INTERRUPT>'s reading, 0 (idle) to 5
CFS_RECEIVE_STATE = $C2

;; the Y for OSBYTE &89: 0 to write, nonzero to read
CFS_MOTOR_MODE = $C3

;; the byte OSBPUT is writing
CFS_BPUT_BYTE = $C4

;; the 6850's counter divide for the tape speed: 5 for 1200 baud, 6 for 300
CFS_ACIA_SPEED = $C6

;; the gap before each block but the first, in tenths of a second, less one
CFS_GAP = $C7

;; the address of the OSFILE control block
CFS_OSFILE_BLOCK = $C8

;; nonzero while the 6850 is writing to tape
CFS_TRANSMITTING = $CA

;; the bit counter of <ADD_TO_CRC>, a bit moving down from bit 7
CFS_CRC_BITS = $CB

;; a file's length, two bytes, as the last block's catalogue line works it out
CFS_FILE_LENGTH = $CC

;; the Y parameter *FX passes to OSBYTE
FX_PARAMETER_Y = $E4

;; bit 7 set for a quoted string; bit 6 set when a space does not end the string
GSREAD_FLAGS = $E4

;; the X parameter *FX passes to OSBYTE
FX_PARAMETER_X = $E5

;; &80 after |!, ORed into the character GSREAD returns, otherwise 0
GSREAD_TOP_BIT = $E5

;; OSRDCH's wait: &FF with a time limit (INKEY) or 0, then the character read
RDCH_CHARACTER = $E6

;; the longest line OSWORD 0 accepts
LINE_MAX_LENGTH = $02B3

;; the lowest character OSWORD 0 keeps in the line
LINE_MIN_CHARACTER = $02B4

;; the highest character OSWORD 0 keeps in the line
LINE_MAX_CHARACTER = $02B5

;; the load address, four bytes
OSFILE_BLOCK_LOAD = $02F0

;; the execution address; for *LOAD, its first byte is 0 to use the load address
OSFILE_BLOCK_EXEC = $02F4

;; *SAVE's start address, four bytes
OSFILE_BLOCK_START = $02F8

;; *SAVE's end address, four bytes
OSFILE_BLOCK_END = $02FC

;; the VDU variables in page three, which the routines here index by a point
VDU_POINTS = $0300

;; the graphics window's right column and top row, as a point
WINDOW_TOP_RIGHT = $0304

;; minus the rows still to fill in the part being filled, two bytes
TRIANGLE_ROWS = $031B

;; PLOT's first parameter, the PLOT number
PLOT_NUMBER = $031F

;; PLOT's point, the last four bytes of the VDU queue
NEW_POINT = $0320

;; the cursor less the new point, X then Y; then the minor axis's and the major's
DRAW_DELTAS = $0328

;; the edge record of the triangle's edge from its lowest point to its highest
LONG_EDGE = $0328

;; the point being drawn, kept up to date only while the line needs clipping
DRAW_POINT = $032C

;; the major axis co-ordinate the line ends at
DRAW_END = $0330

;; the address of the routine that steps one pixel along the minor axis
DRAW_MINOR_STEP = $0332

;; the edge record of the edge beside the part being filled
SHORT_EDGE = $0333

;; bit 7 set when a dotted line leaves out its next point
DRAW_DOTS = $0334

;; the error term, which says when to step along the minor axis
DRAW_ERROR = $0335

;; the line's length along its minor axis
DRAW_MINOR = $0337

;; the teletext character under the output cursor while it shows
TELETEXT_SAVED_CHARACTER = $0338

;; the line's length along its major axis
DRAW_MAJOR = $0339

;; the new point and the cursor, eight bytes, kept while the corners are sorted
TRIANGLE_SAVE = $033E

;; the output block's load address, four bytes
CFS_OUTPUT_LOAD = $038C

;; the output block's number, two bytes
CFS_OUTPUT_NUMBER = $0394

;; the output block's length, two bytes
CFS_OUTPUT_LENGTH = $0396

;; the output block's flag
CFS_OUTPUT_FLAGS = $0398

;; nonzero while a channel has notes queued or playing, &0804-&0807
SOUND_ACTIVE = $0800

;; a channel's amplitude, &C0 (silent) to &3F (loudest)
SOUND_AMPLITUDE = $0804

;; a channel's amplitude envelope phase: attack 0 to release 3, 4 when done
SOUND_AMPLITUDE_PHASE = $0808

;; a channel's note's pitch, before the pitch envelope's offset
SOUND_PITCH = $080C

;; a channel's pitch envelope section, 0-2, 3 when done, &FF to start
SOUND_PITCH_SECTION = $0810

;; the steps left in a channel's pitch envelope section
SOUND_PITCH_STEPS = $0814

;; a channel's note's time left, in twentieths of a second, &FF for ever
SOUND_DURATION = $0818

;; centiseconds left in the current twentieth of a second
SOUND_DURATION_TICKS = $081C

;; the offset of a channel's envelope in ENVELOPES, or &FF for none
SOUND_ENVELOPE = $0820

;; centiseconds until a channel's envelopes take their next step
SOUND_STEP_TIMER = $0824

;; nonzero while a channel waits for others to start a note with it
SOUND_SYNC_WAIT = $0828

;; the pitch last sent to a channel
SOUND_LAST_PITCH = $082C

;; what a channel's pitch envelope has added to its pitch so far
SOUND_PITCH_OFFSET = $0830

;; channels still awaited to start together, or &FF while none are gathering
SOUND_SYNC_COUNT = $0838

;; the amplitude change of the envelope phase being worked on
SOUND_AMPLITUDE_STEP = $0839

;; the amplitude that ends the envelope phase being worked on
SOUND_AMPLITUDE_TARGET = $083A

;; 1 for the centisecond in which the waiting channels start, otherwise 0
SOUND_SYNC_RELEASE = $083B

;; the quarter semitones of the pitch being set, 0-3
SOUND_QUARTERS = $083C

;; the period being worked out, two bytes; the octave, at first
SOUND_PERIOD = $083D

;; how much each quarter semitone takes off the period
SOUND_PERIOD_STEP = $083F

;; The MOS's font for characters 32-127, which modes 0-6 draw text with.
;;
;; Each character is eight bytes, one for each scan line from the top of its cell, with bit 7 the leftmost pixel.
;; <FIND_CHARACTER_DEFINITION> works out the page of this font's three zones of 32 characters, &C0, &C1 and &C2,
;; from the character code; only a zone that <FONT_FLAGS> marks as in RAM, after OSBYTE 20 explodes it, takes its
;; page from <FONT_LOCATIONS>. Character 96 is the pound sign, as on the keyboard; teletext shows it through
;; <TELETEXT_TRANSLATION>. Characters 128-255 have no ROM shapes: their four zones start out in RAM, all sharing
;; <FONT_RAM>, and an explosion gives each a page of its own.
;; See: <FONT_FLAGS>, <FONT_LOCATIONS>
FONT = $C000

;; The VDU driver's start-up entry, which <RESET> calls: jumps to <RESET_VDU>.
;; In: A = the screen mode to start in, in its low three bits
;; Uses: A, X, Y
;; See: <RESET_VDU>
INITIALIZE_VDU = $C300

;; a carriage return and "BBC Computer "
BANNER_TITLE = $C303

;; The start-up message, four strings that <RESET> prints by their offsets from &C300, the VDU driver's page.
;;
;; The first is a carriage return and "BBC Computer ". A power-up or hard BREAK then prints "16K" or "32K" with a bell,
;; and every start ends with the last string, a backspace over the space and two carriage returns. Each string ends
;; with a zero; the last one's zero is the first byte of <FOUR_COLOUR_EXPANSION>.
;; See: <STARTUP_BANNER_16K>, <STARTUP_BANNER_32K>, <STARTUP_BANNER_END>
STARTUP_BANNER = $C303

;; "16K" and a bell
BANNER_16K = $C312

STARTUP_BANNER_16K = $C312

;; "32K" and a bell
BANNER_32K = $C317

STARTUP_BANNER_32K = $C317

;; a backspace and two carriage returns, which end the banner
BANNER_END = $C31C

STARTUP_BANNER_END = $C31C

;; Spreads four pixels of a character's shape into a four-colour screen byte, each set pixel in colour 3.
;;
;; Indexed by four bits of a font byte, the leftmost pixel highest; the entry has each set bit copied from the low
;; nibble into the high nibble, as a four-colour byte keeps a pixel's two bits four apart. <WRITE_FOUR_COLOUR_CHARACTER>
;; then masks the entry with the text colours.
FOUR_COLOUR_EXPANSION = $C31F

;; Spreads two pixels of a character's shape into a sixteen-colour screen byte, each set pixel in colour 15.
;;
;; Indexed by two bits of a font byte, the left pixel the higher. Sixteen-colour bytes interleave their two pixels'
;; bits, so the left pixel is &AA and the right &55. The sixteen-colour character writer in Graphics.asm uses it.
SIXTEEN_COLOUR_EXPANSION = $C32F

;; The low bytes of the VDU control codes' handlers, indexed by the code, with delete (127) as code 32.
;; See: <VDU_ROUTINES_HIGH>, <VDU_DRIVER>
VDU_ROUTINES_LOW = $C333

;; The high bytes of the VDU control codes' handlers, with the number of parameters each takes, indexed like
;; <VDU_ROUTINES_LOW>. `VDU_HIGH` describes an entry.
;; See: <VDU_ROUTINES_LOW>, <VDU_DRIVER>
VDU_ROUTINES_HIGH = $C354

;; The offset from the screen's start of each character row in the 20K and 16K modes, 640 bytes apart: 32 entries, the
;; high byte of each first. The 10K and 8K modes use it halved, as <ROW_TABLE> says.
;; See: <ROW_TABLE>, <CALCULATE_TEXT_CURSOR>
ROW_OFFSETS_640 = $C375

;; The offset from the screen's start of each character row in teletext, 40 bytes apart: 25 entries, the high byte of
;; each first.
;; See: <ROW_TABLE>, <CALCULATE_TEXT_CURSOR>
ROW_OFFSETS_40 = $C3B5

;; The last character row of each mode, 0-7: the rows less one.
MODE_LAST_ROW = $C3E7

;; The last character column of each mode, 0-7: the columns less one.
MODE_LAST_COLUMN = $C3EF

;; The video ULA control register's value for each mode, 0-7: the cursor width (bits 5-7), the 2 MHz clock (bit 4),
;; the characters per line (bits 2-3) and teletext (bit 1).
;; See: <VIDEO_ULA_CONTROL>
MODE_ULA_CONTROL = $C3F7

;; The screen bytes a character takes in each mode, 0-6: 8 for two colours, 16 for four, 32 for sixteen. Mode 7's
;; entry, 1, is the first byte of <PIXEL_MASKS>.
MODE_BYTES_PER_CHARACTER = $C3FF

;; The pixel masks, indexed by the pixels per byte less one (<PIXELS_PER_BYTE>) plus the pixel, 0 the leftmost.
;;
;; Its first byte is mode 7's entry of <MODE_BYTES_PER_CHARACTER>; then <SIXTEEN_COLOUR_MASKS> start at index 1,
;; <FOUR_COLOUR_MASKS> at 3 and <TWO_COLOUR_MASKS> at 7, whose last mask is the first byte of <MODE_COLOURS>. The
;; graphics code takes a point's <GRAPHICS_MASK> from it, and <SET_MODE> takes <RIGHT_COLOUR_MASK> from index twice the
;; pixels per byte less one.
PIXEL_MASKS = $C406

;; The sixteen-colour pixel masks, left pixel first: each is the byte with that pixel in colour 15 and the other 0.
SIXTEEN_COLOUR_MASKS = $C407

;; The four-colour pixel masks, leftmost first: each is the byte with that pixel in colour 3 and the others 0.
FOUR_COLOUR_MASKS = $C409

;; The two-colour pixel masks, leftmost first. The eighth, %00000001, is the first byte of <MODE_COLOURS>.
;;
;; <VDU_DEFINE_CHARACTER> also uses entries 1-7 as the bits of <FONT_FLAGS> for the font zones &20-&FF.
TWO_COLOUR_MASKS = $C40D

;; The logical colours of each mode, 0-6, less one. Mode 7's entry, 0, is the first byte of <GCOL_EOR_SET>.
MODE_COLOURS = $C414

;; One of the four overlapping tables that turn a GCOL action, 0-4, into the masks that plot with it.
;;
;; <SET_GRAPHICS_MASKS> makes <GRAPHICS_OR_MASK> = (colour OR <GCOL_OR_SET>) EOR <GCOL_OR_FLIP> and <GRAPHICS_EOR_MASK>
;; = (colour OR GCOL_EOR_SET) EOR <GCOL_EOR_FLIP>, indexed by the action, and a screen byte becomes (byte OR the first)
;; EOR the second. That stores the colour (action 0), ORs it (1), ANDs it (2), exclusive-ORs it (3) or inverts the byte
;; (4). This table's entries are &00, &FF, &00, &00, &FF; its first is mode 7's entry of <MODE_COLOURS>.
;; See: <GCOL_OR_SET>, <GCOL_OR_FLIP>, <GCOL_EOR_FLIP>
GCOL_EOR_SET = $C41B

;; Inherit: <GCOL_EOR_SET>
;; This table's entries are &FF, &00, &00, &FF, &FF.
GCOL_OR_SET = $C41C

;; Inherit: <GCOL_EOR_SET>
;; This table's entries are &00, &00, &FF, &FF, &FF.
GCOL_OR_FLIP = $C41D

;; Inherit: <GCOL_EOR_SET>
;; This table's entries are &FF, &FF, &FF, &00, &00; its last is the first byte of <TWO_COLOUR_BYTES>.
GCOL_EOR_FLIP = $C420

;; The two-colour mode's colours: for each logical colour, the screen byte that is all that colour.
;;
;; With <FOUR_COLOUR_BYTES> and <SIXTEEN_COLOUR_BYTES> it makes one table that <SET_COLOUR> indexes from the byte
;; before this one, by the colour plus (the colours less one) AND 7: 1-2 here, 3-6 for four colours and 7-22 for
;; sixteen.
TWO_COLOUR_BYTES = $C424

;; The four-colour modes' colours: for each logical colour, the screen byte that is all that colour.
FOUR_COLOUR_BYTES = $C426

;; The sixteen-colour mode's colours: for each logical colour, the screen byte that is all that colour.
SIXTEEN_COLOUR_BYTES = $C42A

;; The pixels in a screen byte in each mode, 0-7, less one, or 0 in a mode without graphics. Its last two entries are
;; the first bytes of <MODE_MAP_TYPE>.
MODE_PIXELS_PER_BYTE = $C43A

;; The sound system's offsets to the tone channels' periods, at <SOUND_PERIOD_OFFSETS> + 4 + the channel.
;;
;; The tone generator in Keyboard.asm adds an entry to the period of channels 1-3, indexed by 4 plus the channel; the
;; bytes it reads, 0, 1 and 2, are the entries of <MODE_MAP_TYPE> for modes 2-4. This label is mode 3's entry of
;; <MODE_PIXELS_PER_BYTE>.
SOUND_PERIOD_OFFSETS = $C43D

;; The memory map type of each mode, 0-7: 0 for 20K, 1 for 16K, 2 for 10K, 3 for 8K and 4 for teletext. Its first two
;; entries are the last two of <MODE_PIXELS_PER_BYTE>, and mode 7's is the first byte of <WINDOW_EDGE_OFFSETS>.
;; See: <MEMORY_MAP_TYPE>
MODE_MAP_TYPE = $C440

;; The offset in page three of the graphics window edge a clipped line heads for, indexed by its direction: the right
;; (4), left (0), top (6) and bottom (2) edges of <GRAPHICS_WINDOW>. The line code in Graphics.asm uses it.
WINDOW_EDGE_OFFSETS = $C447

;; The value <SET_MODE> writes to the system VIA's addressable latch for its bit 5, one of the two that tell the
;; hardware how far to wrap screen addresses past &7FFF, indexed by the memory map type.
;;
;; A latch write is the bit number in bits 0-2 and the bit's value in bit 3: bit 5 is set for map types 0 and 2 and
;; clear for 1 and 3. The entry for teletext, the first of <SCREEN_WRAP_LATCH_B4>, writes bit 4 again instead.
;; See: <SCREEN_WRAP_LATCH_B4>, <WRITE_SYSTEM_LATCH>
SCREEN_WRAP_LATCH_B5 = $C44B

;; The value <SET_MODE> writes to the system VIA's addressable latch for its bit 4, the other screen wrap bit,
;; indexed by the memory map type: set for map types 2 and 3, clear for the others.
;; See: <SCREEN_WRAP_LATCH_B5>
SCREEN_WRAP_LATCH_B4 = $C44F

;; Where <CLEAR_SCREEN> enters <CLEAR_SCREEN_STORES> for each memory map type: the low byte of the store that clears
;; the screen's first page.
CLEAR_SCREEN_ENTRIES = $C454

;; The high byte of the screen's size for each memory map type; the low byte is zero.
;; See: <SCREEN_SIZE>
MAP_SCREEN_SIZE = $C459

;; The high byte of the screen's first address for each memory map type; the low byte is zero.
;; See: <SCREEN_BOTTOM>
MAP_SCREEN_START = $C45E

;; The low byte of the bytes in a character row: 40 for teletext, 320 for the 10K and 8K modes and 640 for the 20K
;; and 16K modes. <SET_MODE> indexes it by those three kinds, 0-2, which are also the rows' high bytes.
;; See: <BYTES_PER_ROW>
ROW_SIZE_LOW = $C463

;; The low byte of <ROW_TABLE> for each kind of row that <ROW_SIZE_LOW> indexes: the *40 table for teletext and the
;; *640 table for the others.
ROW_TABLE_LOW = $C466

;; The index in <CRTC_REGISTERS> of each memory map type's register 11, the last of its twelve.
CRTC_REGISTERS_LAST = $C469

;; The values of the 6845's registers 0-11 for each memory map type, twelve bytes each.
;;
;; <WRITE_CRTC_REGISTER> adds the *TV settings to registers 7 and 8 as it writes them, and one more to register 7.
CRTC_REGISTERS = $C46E

;; The line drawer's routines for a step along a line's major axis, two addresses, low byte first:
;; <DRAW_LINE_MAJOR_RIGHT> and <DRAW_LINE_MAJOR_UP>. The line code in Graphics.asm picks one by the line's direction,
;; reading the low byte here and the high byte at <LINE_MAJOR_STEPS_HIGH> with the same index.
;; See: <LINE_MAJOR_STEPS_HIGH>, <LINE_MINOR_STEPS_LOW>
LINE_MAJOR_STEPS = $C4AA

;; The high bytes of <LINE_MAJOR_STEPS>, one byte on, which the line code reads with the same index.
LINE_MAJOR_STEPS_HIGH = $C4AB

;; The low bytes of the line drawer's routines for a step along a line's minor axis: a pixel right, a pixel left, a
;; line up and a line down.
;; See: <LINE_MINOR_STEPS_HIGH>
LINE_MINOR_STEPS_LOW = $C4AE

;; The high bytes of <LINE_MINOR_STEPS_LOW>'s routines.
LINE_MINOR_STEPS_HIGH = $C4B2

;; The characters whose teletext codes differ: "#", "_" and the pound sign (&60), whose codes are at
;; <TELETEXT_CODES>, one byte on.
;;
;; The two tables overlap: each byte is a character's code and the next character. Writing translates # to &5F, _ to
;; &60 and the pound sign to &23; reading the screen translates back.
;; See: <TELETEXT_CODES>, <WRITE_TELETEXT_CHARACTER>
TELETEXT_TRANSLATION = $C4B6

;; The teletext codes for the characters of <TELETEXT_TRANSLATION>, indexed the same: &5F, &60 and &23.
TELETEXT_CODES = $C4B7

;; The font zones <EXPLODE_FONT> moves into RAM, in order, as indexes into <FONT_LOCATIONS>: &A0-&BF, &C0-&DF,
;; &E0-&FF, &20-&3F, &40-&5F and &60-&7F.
FONT_EXPLOSION_ZONES = $C4BA

;; VDUCHR: the VDU driver, which OSWRCH calls with each character for the screen.
;;
;; A character 32-126 is drawn at the text cursor, or at the graphics cursor after VDU 5, and the cursor moves on. A
;; control code 0-31, or delete (127) in the slot after 31, is decoded through <VDU_ROUTINES_LOW> and
;; <VDU_ROUTINES_HIGH>. If it takes parameters, its handler goes in <VDU_JUMP> and <VDU_QUEUE_COUNT> becomes minus
;; their number; each later call queues one, so that the last always lands at <VDU_QUEUE_END>, and the handler runs
;; when it arrives.
;;
;; While the driver is disabled (VDU 21), only VDU 6 is obeyed, and VDU 1 still prints its character. While cursor
;; editing is on, the driver swaps the text cursor for the output cursor around each character, and a carriage return
;; ends the editing.
;;
;; Falls into <VDU_DO_NOTHING>.
;; In: A = the character
;; Out: carry = set when OSWRCH should send the character to the printer too: a printable character or VDU 8-13 while
;;   the printer is on (VDU 2), or VDU 8-13 while the driver is disabled
;; Uses: A, X, Y, VDU_TEMP
;; See: <VDU_ROUTINES_LOW>, <VDU_STATUS>, <VDU_QUEUE>
VDU_DRIVER = $C4C0

VDU_DRIVER_DECODE = $C4D8

VDU_DRIVER_PRINTABLE_DONE = $C4EA

VDU_DRIVER_DELETE = $C4ED

VDU_DRIVER_CONTROL = $C4EF

;; VDU 0, VDU 27, and VDU 6 while the driver is enabled: does nothing.
;;
;; It is also <VDU_DRIVER>'s return while it waits for a control code's parameters, with carry clear.
VDU_DO_NOTHING = $C511

;; Queues a control code's parameter: the rest of <VDU_DRIVER>, reached while <VDU_QUEUE_COUNT> is nonzero.
;;
;; The parameter goes at <VDU_QUEUE_END> less the parameters still to come. When it is the last, the handler in
;; <VDU_JUMP> runs, between swaps to the output cursor while cursor editing; while the driver is disabled, only VDU 1's
;; handler runs.
;;
;; Falls into <VDU_PRINT_NEXT>.
;; In: A = the parameter, X = <VDU_QUEUE_COUNT>, minus the parameters still awaited
;; Out: carry = clear, but with the driver disabled, VDU 1's parameter returns <VDU_PRINT_NEXT>'s carry: set while
;;   the printer is on
;; Uses: A, X, Y
VDU_DRIVER_QUEUE = $C512

VDU_DRIVER_QUEUE_EDITING = $C526

VDU_DRIVER_SHOW_CURSOR = $C52F

VDU_DRIVER_DONE = $C532

VDU_DRIVER_DISABLED_QUEUE = $C534

;; VDU 1: sends the next character to the printer, and only to the printer, while the printer is on (VDU 2).
;;
;; The driver runs it even while it is disabled.
;; In: A = the character, the parameter
;; Out: carry = clear when the printer is off
;; Uses: A, X, Y
VDU_PRINT_NEXT = $C53B

;; Runs a control code that takes no parameters: the rest of <VDU_DRIVER>.
;;
;; Codes 8-13 (the cursor movements and carriage return) leave carry set for the printer test that follows. While
;; the driver is disabled, only VDU 6 is obeyed.
;;
;; Falls into <MARK_OUTPUT_CURSOR>.
;; In: A = the high byte of the handler, Y = the code, VDU_JUMP = the low byte of the handler
;; Out: carry = set when the character should go to the printer as well
;; Uses: A, X, Y
;; Entry: VDU_DRIVER_TO_PRINTER = sets carry from the printer bit and finishes, for a printable character
VDU_DRIVER_NO_PARAMETERS = $C545

VDU_DRIVER_RUN = $C553

VDU_DRIVER_TO_PRINTER = $C55E

VDU_DRIVER_FINISH = $C561

;; Shows the output cursor and swaps back to the copy cursor, for cursor editing.
;;
;; Falls into <SWAP_EDITING_CURSORS>.
;; Keeps: A, P
;; See: <DRAW_OUTPUT_CURSOR>, <SWAP_EDITING_CURSORS>
MARK_OUTPUT_CURSOR = $C565

;; Swaps the text cursor with the other of cursor editing's two cursors, at <OUTPUT_CURSOR_X>, and moves the 6845's
;; cursor to it.
;;
;; At rest the text cursor is the copy cursor, which the cursor keys move and the hardware cursor shows, and
;; <OUTPUT_CURSOR_X> holds where output goes. Each swap also flips <VDU_STATUS_NO_SCROLL>, which is set while the copy
;; cursor is current.
;; Keeps: A, P
;; Uses: X, Y
SWAP_EDITING_CURSORS = $C568

;; Handles a control code while the driver is disabled: obeys VDU 6, which enables it again, and ignores the rest.
;; In: A = the code, carry = set for codes 8-13
;; Out: carry = as given
;; Uses: A
VDU_DRIVER_DISABLED = $C580

;; Tests whether text goes to the graphics cursor (VDU 5).
;; Out: A = <VDU_STATUS> AND <VDU_STATUS_GRAPHICS_TEXT>, zero = set when text goes to the text cursor
;; Keeps: X, Y
TEST_GRAPHICS_TEXT = $C588

TEST_GRAPHICS_TEXT_DONE = $C58C

;; VDU 14: turns paged mode on, with no lines yet printed.
;; Uses: A, Y
VDU_PAGED_MODE_ON = $C58D

;; VDU 2: turns the printer on, after telling the printer driver through UPTV.
;;
;; The printer driver is called with A = 2, the VDU code. Then the EOR that VDU 21 enters at turns &94 into
;; <VDU_STATUS_PRINTER>, so the two codes share the code that sets their bits.
;;
;; Falls into <VDU_DISABLE>.
;; Uses: A, X, Y
VDU_PRINTER_ON = $C596

;; VDU 21: disables the VDU driver, which then obeys only VDU 6.
;;
;; It enters with A = 21, the code, which the EOR turns into <VDU_STATUS_DISABLED>.
;;
;; Falls into <SET_VDU_STATUS>.
;; In: A = 21
;; Uses: A
VDU_DISABLE = $C59B

;; Sets bits of <VDU_STATUS>.
;; In: A = the bits to set
;; Out: A = the new <VDU_STATUS>
;; Keeps: X, Y
SET_VDU_STATUS = $C59D

;; VDU 3: turns the printer off, after telling the printer driver through UPTV.
;;
;; The printer driver is called with A = 3, the VDU code. Then the EOR that VDU 15 enters at turns &0A into a mask
;; without <VDU_STATUS_PRINTER>.
;;
;; Falls into <VDU_PAGED_MODE_OFF>.
;; Uses: A, X, Y
VDU_PRINTER_OFF = $C5A1

;; VDU 15: turns paged mode off.
;;
;; It enters with A = 15, the code, which the EOR turns into a mask without <VDU_STATUS_PAGED>.
;;
;; Falls into <CLEAR_VDU_STATUS>.
;; In: A = 15
;; Uses: A
VDU_PAGED_MODE_OFF = $C5A6

;; Clears bits of <VDU_STATUS>.
;; In: A = the bits to keep
;; Out: A = the new <VDU_STATUS>
;; Keeps: X, Y
;; Entry: STORE_VDU_STATUS = stores A as <VDU_STATUS>
CLEAR_VDU_STATUS = $C5A8

STORE_VDU_STATUS = $C5AA

STORE_VDU_STATUS_DONE = $C5AC

;; VDU 4: sends text to the text cursor again, and shows the cursor. A mode without graphics ignores it.
;; Uses: A, Y
VDU_TEXT_AT_TEXT_CURSOR = $C5AD

;; VDU 5: sends text to the graphics cursor, and hides the text cursor. A mode without graphics ignores it.
;; Uses: A, Y
VDU_TEXT_AT_GRAPHICS_CURSOR = $C5B9

;; VDU 8: moves the cursor back a character, to the end of the line above at the window's left edge.
;;
;; The text cursor's address moves back by a character's bytes, wrapping below the screen's start; at the left edge,
;; it falls into <TEXT_CURSOR_UP>. After VDU 5 the graphics cursor moves back instead.
;; Uses: A, X, Y, VDU_TEMP
VDU_BACKSPACE = $C5C5

VDU_BACKSPACE_SET = $C5EA

VDU_BACKSPACE_WRAP = $C5EE

;; Moves the text cursor up a line, scrolling the window down at its top.
;;
;; The scroll is a hardware scroll of the whole screen, or a soft scroll when a text window is set; the line that
;; appears is cleared. <CHECK_SCROLL> may wrap the cursor to the bottom instead. It also counts the line back off
;; <PAGED_LINES>, without going below zero.
;; Uses: A, X, Y, VDU_TEMP
TEXT_CURSOR_UP = $C5F4

TEXT_CURSOR_UP_1 = $C5FC

TEXT_CURSOR_UP_SCROLL = $C60A

TEXT_CURSOR_UP_SOFT = $C619

TEXT_CURSOR_UP_CLEAR = $C61C

;; Moves the graphics cursor back a character, VDU 8 after VDU 5: left by 8, wrapping to the right edge of the graphics
;; window and up a line.
;;
;; Falls into <GRAPHICS_CURSOR_BACK>.
;; Uses: A, X, Y, VDU_TEMP
GRAPHICS_BACKSPACE = $C61F

;; Moves the graphics cursor back by a character, 8 in internal co-ordinates, along one axis.
;;
;; Moving left past the graphics window wraps to its right edge, less 7, and moves up a line
;; (<GRAPHICS_CURSOR_ADVANCE>); moving down past it wraps to its top. A cursor already outside the window just
;; moves. It then updates <GRAPHICS_CURSOR> from <GRAPHICS_CURSOR_INTERNAL>.
;; In: X = 0 to move left, 2 to move down
;; Uses: A, X, Y, VDU_TEMP
;; Entry: GRAPHICS_CURSOR_DONE = only updates <GRAPHICS_CURSOR>
GRAPHICS_CURSOR_BACK = $C621

GRAPHICS_CURSOR_BACK_1 = $C636

GRAPHICS_CURSOR_BACK_WRAP = $C64A

GRAPHICS_CURSOR_DONE = $C658

;; VDU 11: moves the cursor up a line, scrolling at the top of the window (<TEXT_CURSOR_UP>). After VDU 5 the graphics
;; cursor moves up 8, wrapping to the bottom of the graphics window.
;; Uses: A, X, Y, VDU_TEMP
;; Entry: GRAPHICS_CURSOR_UP = moves the graphics cursor up a line
VDU_CURSOR_UP = $C65B

GRAPHICS_CURSOR_UP = $C660

;; VDU 9: moves the cursor forward a character, to the start of the next line at the window's right edge.
;;
;; Inside the line, the text cursor's address moves on by a character's bytes; at the right edge, the cursor goes to the
;; left edge and down a line, as <TEXT_LINE_FEED>. After VDU 5 the graphics cursor moves on instead.
;; Uses: A, X, Y, VDU_TEMP
VDU_FORWARD = $C664

VDU_FORWARD_WRAP = $C684

;; Moves the text cursor down a line, scrolling the window up at its bottom.
;;
;; First it pauses for paged mode or CTRL and SHIFT (<PAUSE_OUTPUT>). The scroll is a hardware scroll of the whole
;; screen, or a soft scroll when a text window is set, and the line that appears is cleared; <CHECK_SCROLL> may wrap the
;; cursor to the top instead.
;; Uses: A, X, Y, VDU_TEMP
;; Entry: CLEAR_LINE_AND_SET_CURSOR = clears the cursor's line and moves the 6845's cursor to the text cursor,
;;   SET_TEXT_CURSOR = only moves the 6845's cursor to the text cursor, recalculating its address
TEXT_LINE_FEED = $C68A

TEXT_LINE_FEED_SCROLL = $C69B

TEXT_LINE_FEED_SOFT = $C6A9

CLEAR_LINE_AND_SET_CURSOR = $C6AC

SET_TEXT_CURSOR = $C6AF

;; Moves the graphics cursor forward a character, VDU 9 after VDU 5: right by 8, wrapping to the left edge of the
;; graphics window and down a line.
;;
;; Falls into <GRAPHICS_CURSOR_ADVANCE>.
;; Uses: A, X, Y, VDU_TEMP
GRAPHICS_FORWARD = $C6B4

;; Moves the graphics cursor on by a character, 8 in internal co-ordinates, along one axis.
;;
;; Moving right past the graphics window wraps to its left edge and moves down a line (<GRAPHICS_CURSOR_BACK>); moving
;; up past it wraps to its bottom, plus 7. A cursor already outside the window just moves. It then updates
;; <GRAPHICS_CURSOR> from <GRAPHICS_CURSOR_INTERNAL>.
;; In: X = 0 to move right, 2 to move up
;; Uses: A, X, Y, VDU_TEMP
GRAPHICS_CURSOR_ADVANCE = $C6B6

GRAPHICS_CURSOR_ADVANCE_1 = $C6CB

GRAPHICS_CURSOR_ADVANCE_WRAP = $C6DF

;; VDU 10: moves the cursor down a line, scrolling at the bottom of the window (<TEXT_LINE_FEED>). After VDU 5 the
;; graphics cursor moves down 8, wrapping to the top of the graphics window.
;; Uses: A, X, Y, VDU_TEMP
;; Entry: GRAPHICS_LINE_FEED = moves the graphics cursor down a line
VDU_LINE_FEED = $C6F0

GRAPHICS_LINE_FEED = $C6F5

;; VDU 28: sets the text window from its left, bottom, right and top character positions.
;;
;; A window that does not fit the mode, or whose bottom is above its top or right left of its left, is ignored. A
;; cursor outside the new window goes to its top left (<VDU_HOME>).
;;
;; Falls into <UPDATE_CRTC_CURSOR>.
;; In: VDU_QUEUE+5 = the left column, VDU_QUEUE+6 = the bottom row, VDU_QUEUE+7 = the right column,
;;   VDU_QUEUE_END = the top row
;; Uses: A, X, Y, VDU_TEMP
VDU_TEXT_WINDOW = $C6FA

VDU_TEXT_WINDOW_1 = $C70C

VDU_TEXT_WINDOW_2 = $C717

;; Moves the 6845's cursor to <TEXT_CURSOR_ADDRESS>, with the text cursor's cell as given (<SET_CRTC_CURSOR>).
;; In: A = the high byte of the text cell's address, X = its low byte
;; Uses: A, X, Y
UPDATE_CRTC_CURSOR = $C732

;; OSWORD &09: reads the logical colour of a point on the screen, like BASIC's POINT.
;; In: OS_X/OS_Y = the parameter block: the point's X and Y co-ordinates in its first four bytes
;; Out: OS_X/OS_Y = the block, with the logical colour in its fifth byte, or &FF when the point is off the screen or
;;   outside the graphics window
;; Uses: A, X, Y, VDU_TEMP
READ_PIXEL = $C735

READ_PIXEL_COPY = $C737

;; OSWORD &0B: reads a logical colour's entry in the palette.
;; In: A = the logical colour, the block's first byte, Y = 0, OS_X/OS_Y = the parameter block
;; Out: OS_X/OS_Y = the block, with the physical colour in its second byte and zeros in its third to fifth
;; Uses: A, X, Y
;; Entry: READ_PALETTE_DONE = only returns
READ_PALETTE = $C748

READ_PALETTE_NEXT = $C74F

READ_PALETTE_STORE = $C750

READ_PALETTE_DONE = $C758

;; VDU 12: clears the text window to the text background colour and homes the cursor.
;;
;; Without a text window it clears the whole screen and resets the hardware scroll (<CLEAR_SCREEN>); with one, it
;; clears it a line at a time. After VDU 5 it clears the graphics window instead and homes the graphics cursor.
;;
;; Falls into <VDU_HOME>.
;; Uses: A, X, Y, VDU_TEMP
VDU_CLS = $C759

VDU_CLS_WINDOW = $C767

VDU_CLS_LOOP = $C76A

;; VDU 30: moves the cursor to the top left of the text window, or after VDU 5 the graphics cursor to the top left of
;; the graphics window.
;;
;; Falls into <VDU_TAB>.
;; Uses: A, X, Y, VDU_TEMP
VDU_HOME = $C779

VDU_HOME_TEXT = $C781

;; VDU 31: moves the text cursor to a column and row of the text window, like BASIC's TAB(X,Y).
;;
;; A position outside the window leaves the cursor where it was. After VDU 5 it does nothing.
;; In: VDU_QUEUE+7 = the column, VDU_QUEUE_END = the row
;; Uses: A, X, Y
VDU_TAB = $C787

VDU_TAB_SWAP = $C7A8

;; VDU 13: moves the cursor to the left edge of the text window, or after VDU 5 the graphics cursor to the left edge
;; of the graphics window.
;; Uses: A, X, Y
VDU_RETURN = $C7AF

VDU_RETURN_TEXT = $C7B7

;; Clears the graphics window and homes the graphics cursor: VDU 12 after VDU 5.
;;
;; Falls into <VDU_CLG>.
;; Uses: A, X, Y, VDU_TEMP
VDU_CLS_GRAPHICS = $C7BD

;; VDU 16: clears the graphics window to the graphics background colour, with its plotting action.
;;
;; It copies the window to <GRAPHICS_WORK> and fills it with horizontal lines from the top down. A mode without
;; graphics ignores it.
;; Uses: A, X, Y, VDU_TEMP
VDU_CLG = $C7C0

VDU_CLG_LOOP = $C7E1

VDU_CLG_NEXT = $C7F0

VDU_CLG_DONE = $C7F8

;; VDU 17: sets a text colour, like BASIC's COLOUR: the foreground, or with 128 added the background.
;; In: VDU_QUEUE_END = the colour
;; Uses: A, X, Y, VDU_TEMP
VDU_COLOUR = $C7F9

;; VDU 18: sets a graphics colour and its plotting action, like BASIC's GCOL: the foreground, or with 128 added the
;; background.
;;
;; Falls into <SET_COLOUR>.
;; In: VDU_QUEUE+7 = the action, 0-4, VDU_QUEUE_END = the colour
;; Uses: A, X, Y, VDU_TEMP
VDU_GCOL = $C7FD

;; Sets one of the four colours from <VDU_QUEUE_END>, the background when its bit 7 is set.
;;
;; The colour becomes the byte of that colour from <TWO_COLOUR_BYTES> or the tables after it. For a text colour it
;; also sets <TEXT_EOR_MASK> to the foreground inverted and <TEXT_OR_MASK> to that EOR the background, which turn a
;; font byte into colours (<WRITE_CHARACTER>). For a graphics colour it also stores the action from VDU_QUEUE+7 in
;; <GRAPHICS_FOREGROUND_ACTION> or <GRAPHICS_BACKGROUND_ACTION>. Teletext has no colours to set.
;; In: Y = 0 for text, 2 for graphics, VDU_QUEUE_END = the colour, VDU_QUEUE+7 = the action for graphics
;; Uses: A, X, Y, VDU_TEMP
SET_COLOUR = $C7FF

SET_COLOUR_1 = $C805

SET_COLOUR_DONE = $C82B

SET_COLOUR_ACTION = $C82C

;; Makes the teletext background a space, the byte that clears a teletext screen.
;; Uses: A
DEFAULT_TELETEXT_COLOURS = $C833

;; VDU 20: restores the default colours and palette.
;;
;; The foregrounds become the mode's white (colour 7 in sixteen colours, the last colour otherwise) and the
;; backgrounds and actions zero, and each logical colour's physical colour becomes its default: 0-15 in sixteen
;; colours, black, red, yellow and white in four, and black and white in two.
;;
;; Falls into <VDU_PALETTE>.
;; Uses: A, X, Y, OS_SCRATCH
VDU_DEFAULT_COLOURS = $C839

VDU_DEFAULT_COLOURS_CLEAR = $C83D

VDU_DEFAULT_COLOURS_WHITE = $C850

VDU_DEFAULT_COLOURS_SIXTEEN = $C868

VDU_DEFAULT_COLOURS_FOUR = $C874

VDU_DEFAULT_COLOURS_FOUR_LOOP = $C879

VDU_DEFAULT_COLOURS_TWO = $C885

VDU_DEFAULT_COLOURS_SET = $C88F

;; VDU 19: sets the physical colour a logical colour shows, in <PALETTE> and the video ULA's palette.
;;
;; Falls into <PROGRAM_PALETTE>.
;; In: VDU_QUEUE+4 = the logical colour, VDU_QUEUE+5 = the physical colour, 0-15
;; Uses: A, X, Y, OS_SCRATCH
VDU_PALETTE = $C892

;; Sets a logical colour's physical colour in <PALETTE> and in each video ULA palette entry that shows it, then pulls
;; the flags its caller pushed.
;;
;; The ULA's palette has an entry for each four-bit pixel value: one shows the logical colour in sixteen colours,
;; four in four colours and eight in two. It shifts the logical colour's bits into the top of the value, then writes
;; the value with each combination of the low bits, swapping bits 5 and 6 in four-colour modes. Each write is the
;; pixel value in the high nibble and the physical colour in the low (<WRITE_PALETTE_REGISTER_A>).
;; In: A = the physical colour, X = the logical colour, STACK = the caller's flags, pushed with PHP
;; Uses: A, X, Y, OS_SCRATCH
PROGRAM_PALETTE = $C89E

PROGRAM_PALETTE_SHIFT = $C8AD

PROGRAM_PALETTE_LOOP = $C8BA

PROGRAM_PALETTE_SAME = $C8CB

PROGRAM_PALETTE_ENTRY = $C8CC

;; OSWORD &0C: writes a logical colour's entry in the palette.
;; In: A = the logical colour, the block's first byte, Y = 0, OS_X/OS_Y = the parameter block, whose second byte is
;;   the physical colour
;; Uses: A, X, Y, OS_SCRATCH
WRITE_PALETTE = $C8E0

;; VDU 22: changes the screen mode, like BASIC's MODE.
;; In: VDU_QUEUE_END = the mode
;; Uses: A, X, Y, VDU_TEMP, OS_SCRATCH
VDU_MODE = $C8EB

;; VDU 23: defines a character's shape, or with a first parameter of 0-31 controls the cursor and the 6845.
;;
;; A character 32-255 takes the eight bytes of its shape, top line first, into its font zone's page in RAM. A zone of
;; characters whose shapes are still read from the ROM (its bit of <FONT_FLAGS> clear) is first copied from the ROM to
;; the page <FONT_LOCATIONS> gives it, and marked as in RAM.
;; In: VDU_QUEUE = the character or the control number, VDU_QUEUE+1..VDU_QUEUE_END = the eight bytes
;; Uses: A, X, Y, VDU_TEMP
VDU_DEFINE_CHARACTER = $C8F1

VDU_DEFINE_CHARACTER_COPY = $C920

VDU_DEFINE_CHARACTER_STORE = $C927

VDU_DEFINE_CHARACTER_LOOP = $C92D

VDU_DEFINE_CHARACTER_DONE = $C937

;; Passes a PLOT the MOS does not handle to VDUV, with A = its code from VDU_QUEUE+4 and carry clear: one with a code
;; it does not know, or any PLOT in a mode without graphics.
;; Calls: VDUV
;; Entry: CALL_VDUV = passes A and carry to VDUV as they are
UNKNOWN_PLOT = $C938

CALL_VDUV = $C93C

;; VDU 23,0-31: VDU 23,0 writes a 6845 register, VDU 23,1 turns the cursor off (0) or on, and VDU 23,2-31 go to VDUV
;; with carry set.
;;
;; VDU 23,1 does nothing after VDU 5, which keeps the cursor off.
;;
;; Falls into <SHOW_CURSOR>.
;; In: A = the control number, VDU_QUEUE+1 = its first parameter, the register for VDU 23,0, VDU_QUEUE+2 = the value
;; Uses: A, Y
VDU_23_CONTROL = $C93F

;; Shows the text cursor again, setting the 6845's cursor start register from <CURSOR_START>.
;;
;; Falls into <SET_CURSOR_START>.
;; Uses: A, Y
SHOW_CURSOR = $C951

;; Writes the 6845's cursor start register, which can hide the cursor (<CURSOR_OFF>).
;; In: A = the value
;; Out: zero = clear
;; Uses: Y
SET_CURSOR_START = $C954

;; VDU 23,0: writes a 6845 register, as <WRITE_CRTC_REGISTER> adjusts it.
;;
;; Falls into <WRITE_CRTC_REGISTER>.
;; Uses: A, Y
VDU_23_CRTC = $C958

;; Writes a 6845 register, adjusting the registers the MOS keeps track of.
;;
;; Register 7, the vertical sync position, has *TV's adjustment added, and one more from the carry the compare
;; leaves. Register 8, the interlace, has its bit 0 flipped by *TV's interlace setting unless the value's bit 7 is set.
;; Register 10, the cursor start, is remembered in <CURSOR_START>, but after VDU 5 is not written, which keeps the
;; cursor hidden.
;; In: A = the value, Y = the register
;; Uses: A, Y
;; Entry: WRITE_CRTC_REGISTER_NOW = writes A to register Y as it is
WRITE_CRTC_REGISTER = $C95E

WRITE_CRTC_REGISTER_1 = $C967

WRITE_CRTC_REGISTER_2 = $C972

WRITE_CRTC_REGISTER_NOW = $C985

WRITE_CRTC_REGISTER_DONE = $C98B

;; VDU 25: PLOT, like BASIC's PLOT, through Graphics.asm, or through VDUV (<UNKNOWN_PLOT>) in a mode without
;; graphics.
;; In: VDU_QUEUE+4 = the PLOT code, VDU_QUEUE+5..VDU_QUEUE_END = the X and Y co-ordinates
;; Uses: A, X, Y, VDU_TEMP
VDU_PLOT = $C98C

;; Scrolls the whole screen down a line in hardware: moves the screen's start back a row, wrapping below the screen's
;; first address, and tells the 6845.
;; Uses: A, X, Y, VDU_TEMP
HARDWARE_SCROLL_DOWN = $C994

;; Scrolls the whole screen up a line in hardware: moves the screen's start on a row, wrapping past &7FFF, and tells
;; the 6845.
;; Out: zero = clear
;; Uses: A, X, Y, VDU_TEMP
;; Entry: SET_SCREEN_START = stores A and X as <SCREEN_START> and tells the 6845
HARDWARE_SCROLL_UP = $C9A4

SET_SCREEN_START = $C9B3

;; VDU 26: restores the default text and graphics windows, the whole screen, and homes the text cursor.
;;
;; It clears the VDU variables from <GRAPHICS_WINDOW> to GRAPHICS_WORK+4, which also zeroes the origin and the cursors,
;; sets the text window to the mode's size, and sets the graphics window to 0,0-1279,1023 through
;; <VDU_GRAPHICS_WINDOW>.
;;
;; Falls into <SET_TEXT_CURSOR_ADDRESS>.
;; Uses: A, X, Y, VDU_TEMP
VDU_DEFAULT_WINDOWS = $C9BD

VDU_DEFAULT_WINDOWS_CLEAR = $C9C1

;; Moves the text cursor's address and tells the 6845, wrapping the cell's address into screen memory.
;;
;; <TEXT_CURSOR_ADDRESS> keeps the address as given, which can be past &7FFF as the 6845 counts; <TEXT_CELL> gets the
;; address in memory.
;;
;; Falls into <SET_CRTC_CURSOR>.
;; In: A = the high byte of the address, X = its low byte
;; Uses: A, X, Y, VDU_TEMP
SET_TEXT_CURSOR_ADDRESS = $C9F6

;; Sets <TEXT_CELL> and moves the 6845's cursor to <TEXT_CURSOR_ADDRESS>.
;;
;; Falls into <WRITE_CRTC_ADDRESS>.
;; In: A = the high byte of the text cell's address, X = its low byte
;; Uses: A, X, Y, VDU_TEMP
SET_CRTC_CURSOR = $CA02

;; Writes a screen address to a pair of 6845 address registers, the start or the cursor.
;;
;; The 6845 counts characters, not bytes: in modes 0-6 it takes the address divided by 8. In teletext it takes the
;; address less &7400 with bit 13 flipped, which the video ULA reads as teletext memory.
;; In: A = the high byte of the address, X = its low byte, Y = the first register, <CRTC_START_ADDRESS> or
;;   <CRTC_CURSOR_ADDRESS>
;; Out: A = the high byte written, X = the low byte
;; Uses: Y, VDU_TEMP
;; Entry: WRITE_CRTC_PAIR = writes A and X to registers Y and Y + 1 as they are
WRITE_CRTC_ADDRESS = $CA0E

WRITE_CRTC_ADDRESS_TELETEXT = $CA27

WRITE_CRTC_PAIR = $CA2B

;; VDU 24: sets the graphics window from its left, bottom, right and top co-ordinates, relative to the origin.
;;
;; A window whose right is left of its left or whose top is below its bottom, or one that is off the screen once
;; converted to internal co-ordinates, is ignored. The conversion (<CONVERT_ABSOLUTE_POINT>) records each point as the
;; graphics cursor, so the real <GRAPHICS_CURSOR> waits in <GRAPHICS_WORK> meanwhile.
;; In: VDU_QUEUE+1..VDU_QUEUE+4 = the left and bottom, VDU_QUEUE+5..VDU_QUEUE_END = the right and top, two bytes each
;; Uses: A, X, Y, VDU_TEMP
VDU_GRAPHICS_WINDOW = $CA39

VDU_GRAPHICS_WINDOW_SET = $CA7A

VDU_GRAPHICS_WINDOW_SWAP = $CA81

;; Sets <TEXT_WINDOW_WIDTH> from the window's columns less one: the columns times the bytes per character.
;; In: Y = the last column less the first
;; Uses: A, Y
SET_TEXT_WINDOW_WIDTH = $CA88

SET_TEXT_WINDOW_WIDTH_LOOP = $CA98

SET_TEXT_WINDOW_WIDTH_DONE = $CAA1

;; VDU 29: sets the graphics origin, and recalculates the graphics cursor relative to it.
;; In: VDU_QUEUE+5..VDU_QUEUE_END = the origin's X and Y co-ordinates, two bytes each
;; Uses: A, X, Y, VDU_TEMP
VDU_ORIGIN = $CAA2

;; VDU 127: delete. Moves the cursor back a character and erases the character there.
;;
;; It draws a space from the font in the text colours, or a teletext space; after VDU 5 it plots character 127, a
;; solid block, in the graphics background colour at the graphics cursor.
;; Uses: A, X, Y, VDU_TEMP
VDU_DELETE = $CAAC

VDU_DELETE_TELETEXT = $CAC2

VDU_DELETE_GRAPHICS = $CAC7

;; Adds a character row's bytes to a screen address.
;; In: A = the high byte of the address, X = its low byte
;; Out: A = the high byte of the sum, X = its low byte, negative = set when it is past &7FFF
;; Keeps: Y
ADD_ROW = $CAD4

;; Restarts the paged mode count while CTRL and SHIFT stop the output, then falls into <PAUSE_OUTPUT>.
;; Uses: A, X, Y
PAUSE_OUTPUT_RESTART = $CAE0

;; Pauses output while CTRL and SHIFT are held, and in paged mode when the text window has filled since the last pause,
;; until SHIFT is pressed; then counts a line in <PAGED_LINES>.
;;
;; A page is full when <PAGED_LINES>, plus the cursor's row over 4, plus one and the window's top, reaches the window's
;; bottom, so it pauses when about three quarters of the window has gone by, keeping the rest of the page before in
;; view. Paged mode does not pause while cursor editing or while scrolling is off. While it waits,
;; <REFLECT_KEYBOARD_STATUS> lights the CAPS LOCK and SHIFT LOCK lights.
;; In: carry = clear
;; Uses: A, X, Y
PAUSE_OUTPUT = $CAE3

PAUSE_OUTPUT_PAGED = $CAEA

PAUSE_OUTPUT_WAIT = $CB0E

PAUSE_OUTPUT_RESET = $CB14

PAUSE_OUTPUT_COUNT = $CB19

PAUSE_OUTPUT_DONE = $CB1C

;; Resets the VDU driver: clears the VDU workspace and the VDU status, implodes the font, and selects a mode.
;;
;; Falls into <SET_MODE>.
;; In: A = the mode, in its low three bits
;; Uses: A, X, Y, VDU_TEMP, OS_SCRATCH
RESET_VDU = $CB1D

RESET_VDU_CLEAR = $CB24

;; Selects a screen mode: sets the mode's variables, the hardware and the 6845, then the default colours and windows,
;; and clears the screen.
;;
;; A machine with 16K of RAM gives modes 4-7 for modes 0-3. The mode's tables give its colours, the bytes per
;; character, the pixels per byte and the pixel masks, and its memory map type gives the screen's size and start, the
;; screen wrap latch bits, the row table and the row size. The paged, window, VDU 5 and disabled bits of
;; <VDU_STATUS> are cleared.
;;
;; Falls into <CLEAR_SCREEN>.
;; In: A = the mode
;; Uses: A, X, Y, VDU_TEMP, OS_SCRATCH
SET_MODE = $CB33

SET_MODE_1 = $CB3A

SET_MODE_MASKS = $CB56

SET_MODE_LEFT_MASK = $CB5E

SET_MODE_CRTC = $CBB0

;; Clears the whole screen to the text background colour, resets the hardware scroll and homes the text cursor.
;;
;; It enters <CLEAR_SCREEN_STORES> at the store for the screen's first page, through <VDU_JUMP>, and runs it 256
;; times.
;; Uses: A, X, Y, VDU_TEMP
CLEAR_SCREEN = $CBC1

;; OSWORD &0A: reads a character's shape.
;; In: A = the character, the block's first byte, OS_X/OS_Y = the parameter block
;; Out: OS_X/OS_Y = the block, with the shape in its second to ninth bytes, top line first
;; Uses: A, X, Y, VDU_TEMP
READ_CHARACTER_DEFINITION = $CBF3

READ_CHARACTER_DEFINITION_LOOP = $CBF8

;; Stores A in the same byte of each page of screen memory, &3000-&7FFF: <CLEAR_SCREEN> runs it from the screen's
;; first page with X = 0-255, through <CALL_VDU_JUMP>.
;; In: A = the byte, X = the offset in each page
;; See: <CLEAR_SCREEN_ENTRIES>
CLEAR_SCREEN_STORES = $CC02

;; Jumps through <VDU_JUMP>: <VDU_DRIVER> calls a control code's handler with it, and <CLEAR_SCREEN_STORES> loop
;; through it.
CALL_VDU_JUMP = $CCF5

;; Subtracts a character row's bytes from a screen address, and compares it with the screen's first address.
;; In: A = the high byte of the address, X = its low byte
;; Out: A = the high byte of the difference, X = its low byte, carry = clear when it is below <SCREEN_BOTTOM>
;; Keeps: Y
;; Entry: SUBTRACT_ROW_RETURN = only returns
SUBTRACT_ROW = $CCF8

SUBTRACT_ROW_RETURN = $CD06

;; OSBYTE &14: explodes the font, giving font zones their own pages of RAM from <PRIMARY_OSHWM> up, or implodes it.
;;
;; Every zone starts at page &0C, <FONT_RAM>, and zones &80-&FF are marked as in RAM. Then the first X zones of
;; <FONT_EXPLOSION_ZONES>, at most six, take a page each, and OSHWM moves above them. Paged ROMs are told with service
;; call &11, the font change warning, with Y = the new OSHWM.
;; In: X = the zones to explode: 0 implodes, 6 or more explodes them all
;; Uses: A, X, Y
EXPLODE_FONT = $CD07

EXPLODE_FONT_IMPLODE = $CD10

EXPLODE_FONT_1 = $CD1C

EXPLODE_FONT_LOOP = $CD24

EXPLODE_FONT_DONE = $CD34

;; Decides what happens when the text cursor would scroll the window: continues the scroll, or wraps the cursor.
;;
;; With scrolling off and no cursor editing, the cursor wraps to the other edge of the window and the caller is
;; abandoned for <SET_TEXT_CURSOR>. While cursor editing, the scroll goes ahead and the other cursor, at
;; <OUTPUT_CURSOR_X>, moves with the text, unless it is on the edge row the text leaves.
;; In: carry = set when moving down, clear when moving up
;; Uses: A
;; Entry: CHECK_SCROLL_RETURN = only returns
CHECK_SCROLL = $CD3F

CHECK_SCROLL_1 = $CD47

CHECK_SCROLL_EDGE = $CD4F

CHECK_SCROLL_EDITING = $CD59

CHECK_SCROLL_RETURN = $CD65

CHECK_SCROLL_DOWN = $CD66

;; Removes the output cursor that <DRAW_OUTPUT_CURSOR> drew at the text cursor, for cursor editing.
;;
;; In teletext it puts back the character the cursor covered; otherwise it inverts the cell again.
;; Keeps: A, X, P
;; Uses: Y, VDU_TEMP
REMOVE_OUTPUT_CURSOR = $CD6A

REMOVE_OUTPUT_CURSOR_PULL = $CD77

REMOVE_OUTPUT_CURSOR_FLAGS = $CD78

REMOVE_OUTPUT_CURSOR_DONE = $CD79

;; Draws the output cursor at the text cursor, for cursor editing.
;;
;; In teletext it saves the character there in <TELETEXT_SAVED_CHARACTER> and shows <TELETEXT_CURSOR>; otherwise it
;; inverts the character cell.
;; Keeps: A, X, P
;; Uses: Y, VDU_TEMP
DRAW_OUTPUT_CURSOR = $CD7A

;; Inverts the text cursor's character cell, then pulls A and the flags: the rest of <REMOVE_OUTPUT_CURSOR> and
;; <DRAW_OUTPUT_CURSOR>.
;;
;; In the sixteen-colour mode it leaves each pixel's top colour bit alone, so flashing colours do not change.
;; In: Y = the bytes per character less one, STACK = the flags and A, pushed in that order
;; Uses: Y, VDU_TEMP
INVERT_TEXT_CELL = $CD8F

INVERT_TEXT_CELL_1 = $CD97

INVERT_TEXT_CELL_LOOP = $CD99

;; Scrolls the text window down a line in software, copying each row from the one above, from the bottom up.
;;
;; A row that crosses the end of screen memory is copied a character at a time, each address wrapping; others are
;; copied as one run of bytes. The cursor is kept in <GRAPHICS_WORK> meanwhile, and a window one line high is not
;; copied at all.
;;
;; Falls into <SWAP_SAVED_TEXT_CURSOR>.
;; Uses: A, X, Y, VDU_TEMP
SCROLL_WINDOW_DOWN = $CDA4

SCROLL_WINDOW_DOWN_LOOP = $CDB0

SCROLL_WINDOW_DOWN_SOURCE = $CDB8

SCROLL_WINDOW_DOWN_SLOW = $CDC0

SCROLL_WINDOW_DOWN_FAST = $CDC6

SCROLL_WINDOW_DOWN_NEXT = $CDCE

;; Swaps the text cursor with the copy of it in <GRAPHICS_WORK>: saves it before a soft scroll and restores it after.
;;
;; Falls into <SWAP_VDU_PAIR>.
;; Uses: A, X, Y, VDU_TEMP
SWAP_SAVED_TEXT_CURSOR = $CDDA

;; Swaps two bytes of VDU workspace with two others.
;; In: X, Y = their offsets in page three
;; Uses: A, X, Y, VDU_TEMP
SWAP_VDU_PAIR = $CDDE

;; Swaps the graphics cursor, <GRAPHICS_CURSOR_INTERNAL>, with the previous one, <OLD_GRAPHICS_CURSOR>.
;;
;; Falls into <SWAP_WITH_OLD_GRAPHICS_CURSOR>.
;; Uses: A, X, Y, VDU_TEMP
SWAP_GRAPHICS_CURSORS = $CDE2

;; Swaps a point in VDU workspace with <OLD_GRAPHICS_CURSOR>.
;;
;; Falls into <SWAP_VDU_POINTS>.
;; In: X = the point's offset in page three
;; Uses: A, X, Y, VDU_TEMP
SWAP_WITH_OLD_GRAPHICS_CURSOR = $CDE4

;; Swaps a point, four bytes of VDU workspace, with another.
;;
;; Falls into <SWAP_VDU_BYTES>.
;; In: X, Y = their offsets in page three
;; Uses: A, X, Y, VDU_TEMP
SWAP_VDU_POINTS = $CDE6

;; Swaps bytes of VDU workspace with others.
;; In: A = the number of bytes, X, Y = their offsets in page three
;; Uses: A, X, Y, VDU_TEMP
SWAP_VDU_BYTES = $CDE8

SWAP_VDU_BYTES_LOOP = $CDEA

;; Scrolls the text window up a line in software, copying each row from the one below, from the top down.
;;
;; As <SCROLL_WINDOW_DOWN>, a row that crosses the end of screen memory is copied a character at a time.
;; Uses: A, X, Y, VDU_TEMP
SCROLL_WINDOW_UP = $CDFF

SCROLL_WINDOW_UP_LOOP = $CE0B

SCROLL_WINDOW_UP_SOURCE = $CE14

SCROLL_WINDOW_UP_SLOW = $CE1C

SCROLL_WINDOW_UP_FAST = $CE22

SCROLL_WINDOW_UP_NEXT = $CE2A

;; Copies a row of the text window as one run of <TEXT_WINDOW_WIDTH> bytes: whole pages first, then the rest from
;; the end back.
;; In: VDU_TEMP = the source, TEXT_CELL = the destination
;; Uses: A, X, Y, TEXT_CELL, VDU_TEMP
COPY_ROW_FAST = $CE38

COPY_ROW_FAST_PAGE = $CE3F

COPY_ROW_FAST_REST = $CE4D

COPY_ROW_FAST_LOOP = $CE52

COPY_ROW_FAST_DONE = $CE5A

;; Prepares a soft scroll: saves the text cursor (<SWAP_SAVED_TEXT_CURSOR>), counts the rows to copy into VDU_TEMP+4,
;; and moves the cursor to the window's left edge.
;;
;; A window one line high has nothing to copy: it restores the cursor and returns from its caller too.
;; Out: VDU_TEMP+4 = the window's height less one, carry = set
;; Uses: A, X, Y, VDU_TEMP
START_WINDOW_SCROLL = $CE5B

;; Moves the text cursor to the left edge of the text window, without recalculating its address.
;; Out: carry = set
;; Keeps: X, Y
TEXT_CURSOR_TO_LEFT = $CE6E

;; Copies a row of the text window a character at a time, wrapping both addresses past &7FFF.
;; In: VDU_TEMP = the source, TEXT_CELL = the destination
;; Out: VDU_TEMP = as given
;; Uses: A, X, Y, TEXT_CELL, VDU_TEMP+1, VDU_TEMP+5
COPY_ROW_BY_CHARACTER = $CE73

COPY_ROW_BY_CHARACTER_NEXT = $CE7F

COPY_ROW_BY_CHARACTER_COPY = $CE83

COPY_ROW_BY_CHARACTER_ADVANCE = $CE8C

COPY_ROW_BY_CHARACTER_WRAP = $CE9E

;; Clears the text cursor's line of the text window to the text background colour, leaving the cursor where it was.
;; Out: carry = set
;; Uses: A, X, Y, VDU_TEMP+2
;; Entry: CLEAR_TEXT_LINE_SET_X = only sets <TEXT_CURSOR_X> from A, CLEAR_TEXT_LINE_SET_CARRY = only sets carry
CLEAR_TEXT_LINE = $CEAC

CLEAR_TEXT_LINE_NEXT = $CEBF

CLEAR_TEXT_LINE_FILL = $CEC5

CLEAR_TEXT_LINE_WRAP = $CEDA

CLEAR_TEXT_LINE_SET_X = $CEE3

CLEAR_TEXT_LINE_SET_CARRY = $CEE6

;; Checks that the text cursor is inside the text window, and if so calculates its address (<CALCULATE_TEXT_CURSOR>).
;;
;; Falls into <CALCULATE_TEXT_CURSOR>.
;; Out: carry = set when it is outside; otherwise as <CALCULATE_TEXT_CURSOR>
;; Uses: A, X, Y
CHECK_TEXT_CURSOR = $CEE8

CHECK_TEXT_CURSOR_ROW = $CEF7

;; Calculates the text cursor's address from its column and row: <TEXT_CURSOR_ADDRESS> as the 6845 counts it, and
;; <TEXT_CELL> wrapped into screen memory.
;;
;; The row's offset comes from <ROW_TABLE>, halved for the 10K and 8K modes, and the column is multiplied by the bytes
;; per character with shifts.
;; Out: A = the high byte of <TEXT_CELL>, X = its low byte, carry = clear
;; Uses: Y
CALCULATE_TEXT_CURSOR = $CF06

CALCULATE_TEXT_CURSOR_ADD = $CF1E

CALCULATE_TEXT_CURSOR_16 = $CF39

CALCULATE_TEXT_CURSOR_8 = $CF3A

CALCULATE_TEXT_CURSOR_4 = $CF40

CALCULATE_TEXT_CURSOR_COLUMN = $CF44

CALCULATE_TEXT_CURSOR_SUM = $CF45

CALCULATE_TEXT_CURSOR_DONE = $CF59

;; Plots a character at the graphics cursor in the graphics foreground colour and action: text after VDU 5.
;;
;; Each set pixel of the shape is plotted as a point (<PLOT_AT_CURSOR>), from the cursor rightwards and down. The
;; graphics cursor is put back afterwards.
;; In: VDU_TEMP+4 = the character's shape
;; Uses: A, X, Y, VDU_TEMP
;; Entry: PLOT_CHARACTER_IN_COLOUR = plots in colour X with action Y
PLOT_CHARACTER = $CF5D

PLOT_CHARACTER_IN_COLOUR = $CF63

PLOT_CHARACTER_ROW = $CF6B

PLOT_CHARACTER_PIXEL = $CF75

PLOT_CHARACTER_RIGHT = $CF7A

PLOT_CHARACTER_SHIFT = $CF82

PLOT_CHARACTER_NEXT_ROW = $CF86

PLOT_CHARACTER_DOWN = $CF95

;; Moves the graphics cursor to the top left of the graphics window.
;; Uses: A, X, Y, VDU_TEMP
;; Entry: GRAPHICS_CURSOR_TO_LEFT = moves it to the window's left edge only
HOME_GRAPHICS_CURSOR = $CFA6

GRAPHICS_CURSOR_TO_LEFT = $CFAD

;; Draws a character at the text cursor in the text colours, or at the graphics cursor after VDU 5.
;;
;; Each byte of the shape becomes a screen byte (two colours), two (four colours, <WRITE_FOUR_COLOUR_CHARACTER>) or
;; four (sixteen colours, in Graphics.asm), as (expansion OR <TEXT_OR_MASK>) EOR <TEXT_EOR_MASK>. Teletext stores the
;; character itself.
;; In: A = the character
;; Uses: A, X, Y, VDU_TEMP
;; Entry: WRITE_CHARACTER_SHAPE = draws the shape at VDU_TEMP+4
WRITE_CHARACTER = $CFB7

WRITE_CHARACTER_SHAPE = $CFBF

WRITE_TWO_COLOUR_CHARACTER = $CFD0

;; Stores a character at the text cursor in teletext, translating the three characters whose teletext codes differ.
;; In: A = the character, X = 0
;; Uses: A, Y
;; See: <TELETEXT_TRANSLATION>
WRITE_TELETEXT_CHARACTER = $CFDC

WRITE_TELETEXT_CHARACTER_FIND = $CFDE

WRITE_TELETEXT_CHARACTER_STORE = $CFE6

WRITE_TELETEXT_CHARACTER_TRANSLATE = $CFE9

;; Draws a character's shape at the text cursor in a four-colour mode: each byte of the shape becomes two screen bytes,
;; its left four pixels in the cell's left column and its right four eight bytes on.
;;
;; The subtraction that steps back to the next line borrows one more, as carry is clear, which also counts the line.
;; In: Y = 7, VDU_TEMP+4 = the shape
;; Uses: A, X, Y
;; Entry: WRITE_CHARACTER_DONE = only returns, which the sixteen-colour writer in Graphics.asm also does
WRITE_FOUR_COLOUR_CHARACTER = $CFEE

WRITE_CHARACTER_DONE = $D017

DRAW_CHARACTER_SIXTEEN_COLOURS_NEXT_ROW = $D018

;; Draws a character in a sixteen colour mode, two pixels to a screen byte, so that each row of its shape takes four
;; bytes.
;;
;; Each pair of the shape's bits picks a byte of <SIXTEEN_COLOUR_EXPANSION>, which the text colour masks then colour.
;; The row byte is shifted out two bits at a time, with a 1 rotated in behind it: when that marker has been shifted
;; out, the row is done.
;; In: VDU_TEMP+4/VDU_TEMP+5 = the character's shape, from <FIND_CHARACTER_DEFINITION>, TEXT_CELL = the character's
;;   screen address, Y = 7, the bottom row
;; Uses: A, X, Y, VDU_TEMP+2
;; See: <TEXT_OR_MASK>, <TEXT_EOR_MASK>
DRAW_CHARACTER_SIXTEEN_COLOURS = $D01E

DRAW_CHARACTER_SIXTEEN_COLOURS_LOOP = $D023

;; Finds a character's shape: the address of its eight bytes, in ROM or wherever its zone of 32 has been put in RAM.
;;
;; Zones &20-&3F, &40-&5F and &60-&7F are in pages &C0-&C2 of <FONT>. When a zone's bit in <FONT_FLAGS> says it is
;; in RAM, the page is the zone's byte of <FONT_LOCATIONS> instead. The other zones have no shapes in ROM, and only
;; make sense in RAM.
;; In: A = the character
;; Out: VDU_TEMP+4/VDU_TEMP+5 = the address of the character's shape
;; Uses: A, X, Y
FIND_CHARACTER_DEFINITION = $D03E

FIND_CHARACTER_DEFINITION_PAGE = $D057

;; VDU 25: PLOT, which moves the graphics cursor, and draws a point, a line, a horizontal fill or a triangle.
;;
;; It converts the new point to internal co-ordinates, sets the colour masks from the PLOT number's low two bits (0 a
;; move, 1 the foreground colour, 2 the logical inverse, 3 the background colour), then picks the work from the rest:
;;
;; - 0-31: a line from the cursor; 8-15 and 24-31 plot the new point first, so that when the line inverts the point it
;;   is left out, and 16-31 are dotted.
;; - 32-63: reserved for the Graphics Extension ROM, and passed to VDUV, as are 96-255.
;; - 64-71: a point.
;; - 72-79: a horizontal line from the point left and right to the nearest pixels not in the background colour.
;; - 80-87: a triangle between the point and the last two positions of the cursor.
;; - 88-95: a horizontal line from the point right to the nearest pixel in the background colour.
;;
;; Moves (the low bits 0) go through the same work with masks that change nothing. Each PLOT ends with the cursor at
;; the new point and the old cursor where the cursor was, except that the fills leave the ends of their lines in the
;; two.
;; In: PLOT_NUMBER, NEW_POINT = the VDU queue's PLOT number and point, in external co-ordinates
;; Uses: A, X, Y, VDU_TEMP..VDU_TEMP+5, GRAPHICS_WORK
;; See: <FIND_CHARACTER_DEFINITION>, <DRAW_LINE>, <FILL_LEFT_RIGHT>, <FILL_TRIANGLE>, <VDUV>
PLOT = $D060

PLOT_COLOUR = $D078

PLOT_SET_MASKS = $D080

PLOT_TRIANGLE = $D0A8

PLOT_UNRECOGNISED = $D0AB

PLOT_FILL_LEFT_RIGHT = $D0AE

;; Sets the graphics colour masks for a colour and a plotting action, which every point plotted then applies.
;;
;; A screen byte becomes (byte OR <GRAPHICS_OR_MASK>) EOR <GRAPHICS_EOR_MASK>, under the point's pixel mask. The four
;; tables from <GCOL_EOR_SET> give each action the bytes to OR into the colour and then EOR with it: for action 0 the
;; masks are &FF and the colour inverted, which store the colour; for 1, the colour and 0 (OR); for 2, the colour
;; inverted for both (AND); for 3, 0 and the colour (EOR); for 4, 0 and &FF (invert); and for 5, 0 and 0 (no change).
;; In: X = the colour, as a byte of that colour, Y = the action, 0-5
;; Out: GRAPHICS_OR_MASK, GRAPHICS_EOR_MASK
;; Uses: A
;; Keeps: X, Y
SET_GRAPHICS_MASKS = $D0B3

PLOT_LINE = $D0C6

PLOT_LINE_DRAW = $D0D0

PLOT_POINT = $D0D6

;; Moves the graphics cursor to the new point, making the cursor the old cursor.
;; In: NEW_POINT = the new point, GRAPHICS_CURSOR_INTERNAL = the cursor
;; Out: OLD_GRAPHICS_CURSOR = the cursor, GRAPHICS_CURSOR_INTERNAL = the new point
;; Uses: A, X, Y, VDU_TEMP
;; Entry:
;;   SET_GRAPHICS_CURSOR = only copies the new point to the cursor
;;   COPY_NEW_POINT = copies the new point to the point at Y
MOVE_GRAPHICS_CURSOR = $D0D9

SET_GRAPHICS_CURSOR = $D0DC

COPY_NEW_POINT = $D0DE

;; Plots the graphics cursor's point, if it is inside the graphics window, as VDU 5 text does for each pixel.
;; Out: GRAPHICS_CELL, GRAPHICS_MASK, GRAPHICS_LINE = the cursor's pixel, when it is inside
;; Uses: A, X, Y, VDU_TEMP
PLOT_AT_CURSOR = $D0E3

;; Plots the new point, if it is inside the graphics window.
;;
;; It falls through into <PLOT_PIXEL>.
;; Out: GRAPHICS_CELL, GRAPHICS_MASK, GRAPHICS_LINE = the point's pixel, when it is inside
;; Uses: A, X, Y, VDU_TEMP
PLOT_NEW_POINT = $D0EB

;; Plots the pixels of a screen byte that GRAPHICS_MASK selects, with the graphics colour masks.
;; In: GRAPHICS_CELL, GRAPHICS_LINE, GRAPHICS_MASK = the pixels
;; Out: Y = GRAPHICS_LINE
;; Uses: A, VDU_TEMP
;; Keeps: X
;; Entry: PLOT_PIXEL_AT_Y = plots in the byte at GRAPHICS_CELL + Y
;; See: <SET_GRAPHICS_MASKS>
PLOT_PIXEL = $D0F0

PLOT_PIXEL_AT_Y = $D0F3

PLOT_PIXEL_DONE = $D103

;; Plots every pixel of a screen byte with the graphics colour masks.
;; In: GRAPHICS_CELL = the byte's cell, Y = its offset in the cell
;; Uses: A
;; Keeps: X, Y
PLOT_BYTE = $D104

;; Finds the graphics cursor's window code, as <POINT_WINDOW_CODE> does.
;; Out: A/VDU_TEMP = the window code, zero = set when the cursor is inside the window, X = its offset
;; Uses: Y
CURSOR_WINDOW_CODE = $D10D

;; Finds a point's window code, which says where it lies against the graphics window: zero inside, or the bits
;; <OUTSIDE_LEFT>, <OUTSIDE_RIGHT>, <OUTSIDE_BELOW> and <OUTSIDE_ABOVE>.
;; In: X = the point's offset
;; Out: A/VDU_TEMP = the window code, zero = set when the point is inside
;; Uses: Y
;; Keeps: X
POINT_WINDOW_CODE = $D10F

;; Adds one co-ordinate's part of a window code to VDU_TEMP: 1 when it is below the window's lower edge on that axis,
;; 2 when it is beyond the upper edge.
;; In: X = the point's offset less 2 for its X co-ordinate, or its offset for Y, Y = 0 for X or 2 for Y
;; Out: VDU_TEMP = the code so far, plus 0, 1 or 2
;; Uses: A
;; Keeps: X, Y
AXIS_WINDOW_CODE = $D128

AXIS_WINDOW_CODE_BELOW = $D146

AXIS_WINDOW_CODE_DONE = $D148

;; Converts a point from absolute external co-ordinates to internal ones, as <CONVERT_POINT> does, for VDU 24 and
;; OSWORD 9.
;; In: X = the point's offset
;; Out: X = the offset less 2, GRAPHICS_CURSOR = the point in external co-ordinates
;; Uses: A, Y, VDU_TEMP
CONVERT_ABSOLUTE_POINT = $D149

;; Converts the point at X from external co-ordinates to internal ones, absolute or relative as the PLOT number says.
;;
;; It falls through into <CONVERT_POINT>.
;; In: X = the point's offset, PLOT_NUMBER
;; Out: X = the offset less 2, GRAPHICS_CURSOR = the point in absolute external co-ordinates
;; Uses: A, Y, VDU_TEMP
CONVERT_PLOT_POINT = $D14D

;; Converts a point from external co-ordinates to internal ones, in place.
;;
;; A relative point is first added to <GRAPHICS_CURSOR>. The absolute point is stored in GRAPHICS_CURSOR, added to the
;; graphics origin, and scaled: Y is divided by four, and X by eight, four or two to give the mode's pixels.
;; In: X = the point's offset, A = a PLOT number, whose <PLOT_ABSOLUTE> bit says whether the point is absolute
;; Out: X = the offset less 2, GRAPHICS_CURSOR = the point in absolute external co-ordinates
;; Uses: A, Y, VDU_TEMP
CONVERT_POINT = $D150

CONVERT_POINT_FOUR_COLOURS = $D16D

CONVERT_POINT_40_COLUMNS = $D170

;; Converts one co-ordinate of a point to absolute, stores it in GRAPHICS_CURSOR, adds the origin and halves it.
;;
;; It falls through into <HALVE_COORDINATE>.
;; In: X = the point's offset less 2 for its X co-ordinate, or its offset for Y, Y = 0 for X or 2 for Y,
;;   VDU_TEMP = the PLOT number
;; Out: GRAPHICS_CURSOR,Y = the absolute external co-ordinate
;; Uses: A
;; Keeps: X, Y
CONVERT_COORDINATE = $D176

CONVERT_COORDINATE_RELATIVE = $D186

CONVERT_COORDINATE_STORE = $D194

;; Halves a signed co-ordinate, rounding down.
;; In: X = the offset of the co-ordinate less 2
;; Uses: A
;; Keeps: X, Y
HALVE_COORDINATE = $D1AD

;; Converts the graphics cursor from internal co-ordinates back to external ones, in <GRAPHICS_CURSOR>, the reverse of
;; <CONVERT_POINT>.
;; In: GRAPHICS_CURSOR_INTERNAL
;; Out: GRAPHICS_CURSOR = the cursor in external co-ordinates
;; Uses: A, X, Y, VDU_TEMP
UPDATE_EXTERNAL_CURSOR = $D1B8

UPDATE_EXTERNAL_CURSOR_COUNT = $D1CB

UPDATE_EXTERNAL_CURSOR_SCALE = $D1D5

UPDATE_EXTERNAL_CURSOR_ORIGIN = $D1E3

;; Draws a line from the graphics cursor to the new point, clipped to the graphics window, for PLOT 0-31.
;;
;; The line's major axis is the one it is longer along. It is drawn from the end with the lower co-ordinate on that
;; axis, one pixel at a time along it, stepping along the minor axis whenever the error term <DRAW_ERROR> runs out
;; (Bresenham's method). Both ends are drawn. A step along the major axis goes through <VDU_JUMP> to
;; <DRAW_LINE_MAJOR_RIGHT> or <DRAW_LINE_MAJOR_UP>, and one along the minor axis through <DRAW_MINOR_STEP> to
;; <DRAW_LINE_STEP_UP>, <DRAW_LINE_STEP_DOWN>, <DRAW_LINE_STEP_RIGHT> or <DRAW_LINE_STEP_LEFT>; the steps move the
;; screen address and pixel mask without working them out again.
;;
;; A line whose ends are both beyond the same side of the window draws nothing, and one that ends beyond the window's
;; far side on the major axis stops at that side. A line that starts inside stops when it leaves the window on the
;; minor axis. One that starts outside is followed one point at a time in <DRAW_POINT>, checking each against the
;; window. A dotted line, PLOT 16-31, draws every other point.
;; In: GRAPHICS_CURSOR_INTERNAL, NEW_POINT = the ends, PLOT_NUMBER, GRAPHICS_OR_MASK, GRAPHICS_EOR_MASK
;; Uses: A, X, Y, VDU_TEMP..VDU_TEMP+5, VDU_JUMP, GRAPHICS_CELL, GRAPHICS_MASK, GRAPHICS_LINE,
;;   GRAPHICS_WORK..GRAPHICS_WORK+18
;; Entry:
;;   DRAW_LINE_STEP_UP = (through DRAW_MINOR_STEP) steps up a pixel
;;   DRAW_LINE_STEP_DOWN = (through DRAW_MINOR_STEP) steps down a pixel
;;   DRAW_LINE_STEP_RIGHT = (through DRAW_MINOR_STEP) steps right a pixel
;;   DRAW_LINE_STEP_LEFT = (through DRAW_MINOR_STEP) steps left a pixel
;;   DRAW_LINE_MAJOR_UP = (through VDU_JUMP) steps up a pixel and counts the point
;;   DRAW_LINE_MAJOR_RIGHT = (through VDU_JUMP) steps right a pixel and counts the point
;; See: <LINE_MAJOR_STEPS>, <LINE_MINOR_STEPS_LOW>, <DRAW_LINE_SETUP>
DRAW_LINE = $D1ED

DRAW_LINE_OPPOSITE_SIGNS = $D207

DRAW_LINE_CHOOSE_AXIS = $D214

DRAW_LINE_MAJOR_AXIS = $D21E

DRAW_LINE_FROM_NEW_POINT = $D235

DRAW_LINE_START = $D237

DRAW_LINE_START_INSIDE = $D263

DRAW_LINE_VISIBLE = $D26D

DRAW_LINE_CLIP_END = $D273

DRAW_LINE_SET_UP = $D27E

DRAW_LINE_MINOR_ROUTINE = $D290

DRAW_LINE_EDGE_DISTANCE = $D2C0

DRAW_LINE_EDGE_HIGH = $D2C5

DRAW_LINE_EDGE_STEPS = $D2CA

DRAW_LINE_CLIPPED = $D2CE

DRAW_LINE_FIRST_POINT = $D2D7

DRAW_LINE_COUNT_LOW = $D2E2

DRAW_LINE_LOOP = $D2E3

DRAW_LINE_DOT = $D2F3

DRAW_LINE_CHECK = $D2F9

DRAW_LINE_PLOT = $D306

DRAW_LINE_ERROR = $D316

DRAW_LINE_STEP = $D339

DRAW_LINE_STEP_UP = $D342

DRAW_LINE_MAJOR_STEP = $D348

DRAW_LINE_STEP_DOWN = $D34B

DRAW_LINE_STEP_DOWN_WRAPPED = $D363

DRAW_LINE_STEP_RIGHT = $D36A

DRAW_LINE_STEP_LEFT = $D374

DRAW_LINE_MAJOR_UP = $D37E

DRAW_LINE_MAJOR_RIGHT = $D386

DRAW_LINE_NEXT_POINT = $D38D

DRAW_LINE_TRACK = $D395

DRAW_LINE_DONE = $D39F

DRAW_LINE_MOVE_POINT = $D3A0

DRAW_LINE_MINOR_BACK = $D3B7

DRAW_LINE_MINOR_BACK_LOW = $D3BF

DRAW_LINE_MOVE_MAJOR = $D3C2

DRAW_LINE_MOVED = $D3CE

DRAW_LINE_AGAIN = $D3D0

;; Moves the graphics point's screen address up a character row, to the bottom line of the cell above, wrapping round
;; from the start of screen memory to its end.
;; Out: GRAPHICS_CELL, Y = 7
;; Uses: A
;; Keeps: X
GRAPHICS_ROW_UP = $D3D3

GRAPHICS_ROW_UP_WRAPPED = $D3E8

;; Moves the graphics point to the leftmost pixel of the next screen byte to the right.
;; In: carry = set, as the shift that ran off the byte leaves it
;; Out: GRAPHICS_CELL, GRAPHICS_MASK = <LEFT_COLOUR_MASK>
;; Uses: A
;; Keeps: X, Y
GRAPHICS_CELL_RIGHT = $D3ED

GRAPHICS_CELL_RIGHT_DONE = $D3FC

;; Moves the graphics point to the rightmost pixel of the next screen byte to the left.
;;
;; GRAPHICS_CELL is a multiple of eight, so the high byte only needs lowering when the low byte is zero.
;; In: carry = set, as the shift that ran off the byte leaves it
;; Out: GRAPHICS_CELL, GRAPHICS_MASK = <RIGHT_COLOUR_MASK>
;; Uses: A
;; Keeps: X, Y
GRAPHICS_CELL_LEFT = $D3FD

GRAPHICS_CELL_LEFT_LOW = $D408

;; Works out the graphics cursor less the new point, into <DRAW_DELTAS>.
;; Out: DRAW_DELTAS = the X difference, DRAW_DELTAS+2 = the Y difference
;; Uses: A, X, Y
CURSOR_DELTAS = $D40D

;; Works out the difference between two points: the point at X + 4 less the point at X.
;; In: X = the first point's offset, Y = where the difference goes
;; Out: X/Y = each plus 2
;; Uses: A
;; Entry: SUBTRACT_COORDINATE = works out only the X co-ordinates' difference
POINT_DELTAS = $D411

SUBTRACT_COORDINATE = $D418

;; Sets up <DRAW_LINE>'s counts: the points to draw, the error term and the line's lengths along its two axes.
;; In: VDU_TEMP+4 = the major axis, 0 for X or 2 for Y, DRAW_DELTAS, DRAW_POINT, DRAW_END
;; Out: VDU_TEMP+2/VDU_TEMP+3 = minus the major axis distance from DRAW_POINT to DRAW_END,
;;   DRAW_MINOR/DRAW_MAJOR = the lengths, made positive, DRAW_ERROR = half DRAW_MAJOR,
;;   DRAW_DELTAS = the minor difference, then the major one
;; Uses: A, X, Y, VDU_TEMP
DRAW_LINE_SETUP = $D42C

DRAW_LINE_SETUP_ORDERED = $D437

DRAW_LINE_SETUP_COUNT = $D453

;; Makes the two co-ordinates after the one at X positive, and sets the one at X to half the second of them: for a
;; line's or an edge's error term, width and height.
;; In: X = the offset of the error term
;; Out: X = the offset less 2, A/Y = the first co-ordinate, high and low bytes
;; Uses: none
;; Entry: ABSOLUTE_COORDINATE = only makes the co-ordinate at X + 4 positive
ABSOLUTE_DELTAS = $D459

ABSOLUTE_COORDINATE = $D467

ABSOLUTE_COORDINATE_DONE = $D47B

;; Copies two points, eight bytes, in page three.
;; In: X = the offset to copy from, Y = the offset to copy to
;; Out: X/Y = each plus the bytes copied, VDU_TEMP = 0
;; Uses: A
;; Entry:
;;   COPY_TO_DRAW_END = copies a co-ordinate, two bytes, to DRAW_END
;;   COPY_COORDINATE = copies a co-ordinate, two bytes
;;   COPY_CURSOR_TO_WORK = copies the graphics cursor to GRAPHICS_WORK
;;   COPY_CURSOR = copies the graphics cursor to the point at Y
;;   COPY_POINT = copies a point, four bytes
;;   COPY_BYTES = copies the number of bytes in A
COPY_POINTS = $D47C

COPY_TO_DRAW_END = $D480

COPY_COORDINATE = $D482

COPY_CURSOR_TO_WORK = $D486

COPY_CURSOR = $D488

COPY_POINT = $D48A

COPY_BYTES = $D48C

COPY_BYTES_LOOP = $D48E

;; Negates a 16-bit number.
;; In: A/Y = the number, high and low bytes
;; Out: A/Y = minus the number
;; Uses: none
NEGATE = $D49B

NEGATE_DONE = $D4A9

;; Finds the new point's pixel and how its screen byte differs from the graphics background colour, for the fills.
;;
;; When the point is outside the graphics window it does not return: it drops its caller's return address and ends
;; the PLOT through <FILL_NOTHING>.
;; Out: VDU_TEMP = the byte EORed with <GRAPHICS_BACKGROUND>, with 1 bits where a pixel is not in that colour,
;;   GRAPHICS_CELL, GRAPHICS_MASK, GRAPHICS_LINE, Y = GRAPHICS_LINE
;; Uses: A, X
FILL_FIND_POINT = $D4AA

FILL_OUTSIDE = $D4B7

;; Ends a fill that fills nothing: the cursor goes to the new point, and the old cursor to the point one row above it.
;; Only the low byte of the row is increased, so from internal row 255 the old cursor wraps to row 0, not 256, as
;; OSWORD 13 then reads it.
;; Uses: A, X, Y, VDU_TEMP
FILL_NOTHING = $D4B9

;; PLOT 72-79: fills a horizontal line left and right from the new point to the nearest pixels that are not in the
;; graphics background colour, or to the window's edges.
;;
;; It scans left from the point a pixel at a time, a byte at a time where the whole byte is background, plotting as
;; it goes; then it plots from the point to the right, through <FILL_RIGHT>. The old cursor ends at the left end of
;; the line, and the cursor at the right end. PLOT 72 and 76 plot with masks that change nothing, so only the cursors
;; move. A point that is not in the background colour fills nothing.
;; In: NEW_POINT, GRAPHICS_CURSOR_INTERNAL = the new point, VDU_TEMP+2 = 0
;; Uses: A, X, Y, VDU_TEMP..VDU_TEMP+5, GRAPHICS_CELL, GRAPHICS_MASK, GRAPHICS_LINE
;; See: <READ_GRAPHICS_CURSORS>
FILL_LEFT_RIGHT = $D4BF

FILL_LEFT_BYTE = $D4D9

FILL_LEFT_WHOLE_BYTE = $D4F0

FILL_LEFT_LAST_BYTE = $D4F7

FILL_LEFT_END = $D4FA

;; PLOT 88-95, and the second half of PLOT 72-79: fills a horizontal line right from the new point, to the nearest
;; pixel in the graphics background colour (or, for 72-79, to the nearest pixel that is not), or to the window's edge.
;;
;; It scans a pixel at a time, or for 72-79 a byte at a time where the whole byte is background. The cursor ends at
;; the right end of the line. PLOT 88 and 92 plot with masks that change nothing, so only the cursors move.
;; In: NEW_POINT = the new point, VDU_TEMP+2 = 2 for PLOT 88-95, 0 for 72-79
;; Uses: A, X, Y, VDU_TEMP..VDU_TEMP+5, GRAPHICS_CELL, GRAPHICS_MASK, GRAPHICS_LINE
;; See: <READ_GRAPHICS_CURSORS>
FILL_RIGHT = $D506

FILL_RIGHT_COUNT = $D513

FILL_RIGHT_PIXEL_LOOP = $D514

FILL_RIGHT_BYTE = $D519

FILL_RIGHT_WHOLE_BYTE = $D536

FILL_RIGHT_LAST_BYTE = $D53D

FILL_RIGHT_END = $D540

;; Ends a PLOT that fills: moves the old cursor to the cursor, the cursor to NEW_POINT, and works out the external
;; cursor.
;; Uses: A, X, Y, VDU_TEMP
FILL_FINISH = $D545

;; Plots pixels rightwards within a screen byte from the one in GRAPHICS_MASK, while they can be filled, counting them.
;;
;; A pixel can be filled when it is in the background colour, or for PLOT 88-95 when it is not: the code flips the
;; zero flag on the stack with VDU_TEMP+2, since bit 1 of the processor status is the zero flag.
;; In: GRAPHICS_MASK = the first pixel, VDU_TEMP = the byte's pixels not in the background colour,
;;   VDU_TEMP+2 = 2 for PLOT 88-95, 0 for 72-79, X/VDU_TEMP+1 = minus the pixels left before the window's edge
;; Out: carry = set when every pixel to the byte's right end could be filled, clear when the fill stopped,
;;   X/VDU_TEMP+1 = the count, GRAPHICS_MASK = the pixels plotted, Y = GRAPHICS_LINE
;; Uses: A
FILL_RIGHT_PIXELS = $D54B

FILL_RIGHT_PIXELS_NEXT = $D551

FILL_RIGHT_PIXELS_MOVE = $D559

FILL_RIGHT_PIXELS_TEST = $D560

;; Plots the pixels in A, the end of both fills' pixel scans.
;; In: A = the pixels
;; Out: GRAPHICS_MASK = A, Y = GRAPHICS_LINE
;; Uses: A, VDU_TEMP
;; Keeps: X
FILL_PLOT_PIXELS = $D56F

;; Plots pixels leftwards within a screen byte from the one in GRAPHICS_MASK, while they are in the background colour,
;; counting them.
;; In: GRAPHICS_MASK = the first pixel, VDU_TEMP = the byte's pixels not in the background colour,
;;   X/VDU_TEMP+1 = minus the pixels left before the window's edge
;; Out: carry = set when every pixel to the byte's left end was background, clear when the fill stopped,
;;   X/VDU_TEMP+1 = the count, GRAPHICS_MASK = the pixels plotted, Y = GRAPHICS_LINE
;; Uses: A
FILL_LEFT_PIXELS = $D574

FILL_LEFT_PIXELS_NEXT = $D579

FILL_LEFT_PIXELS_MOVE = $D580

FILL_LEFT_PIXELS_TEST = $D583

FILL_LEFT_PIXELS_FULL = $D58E

;; Works out the distance from the new point to one of the graphics window's edges, as a negative count for the fills.
;; In: X = the offset of the window's corner: GRAPHICS_WINDOW for the left edge, WINDOW_TOP_RIGHT for the right
;; Out: X/VDU_TEMP+1 = minus the distance, low and high bytes, zero = set when the point is on the edge
;; Uses: A, Y
FILL_DISTANCE = $D592

FILL_DISTANCE_NEGATIVE = $D5A5

;; Puts where a fill stopped into the new point's X co-ordinate: the window's edge, moved back by the count of pixels
;; that <FILL_DISTANCE> started and the scan counted up.
;; In: Y = the offset of the window's corner: GRAPHICS_WINDOW for the left edge, WINDOW_TOP_RIGHT for the right,
;;   X/VDU_TEMP+1 = the count, taken as zero above when VDU_TEMP+1 is not negative
;; Out: NEW_POINT = the X co-ordinate of the fill's last pixel
;; Uses: A, X, Y, VDU_TEMP
FILL_END_POINT = $D5AC

FILL_END_POINT_COUNT = $D5B6

FILL_END_POINT_ADD = $D5BD

;; OSWORD 13: reads the last two graphics cursor positions, in external co-ordinates: the old cursor's four bytes at
;; XY+0, then the cursor's at XY+4.
;; In: OS_X/OS_Y = the parameter block
;; Uses: A, X, Y, VDU_TEMP
;; Entry: READ_GRAPHICS_CURSORS_ONE = A = the offset of the last byte to write: swaps the cursors and writes
;;   the one now in GRAPHICS_CURSOR_INTERNAL
READ_GRAPHICS_CURSORS = $D5CE

READ_GRAPHICS_CURSORS_ONE = $D5D5

READ_GRAPHICS_CURSORS_LOOP = $D5E0

;; PLOT 80-87: fills a triangle between the new point and the last two positions of the graphics cursor.
;;
;; It sorts the corners by height, so that NEW_POINT is the lowest, OLD_GRAPHICS_CURSOR the middle one and
;; GRAPHICS_CURSOR_INTERNAL the highest. <LONG_EDGE> runs from the lowest to the highest. The triangle is filled a row
;; at a time between it and the short edge, first the lower part from the lowest corner up to the middle one, then the
;; upper part from there to the highest, whose top row it includes. Then the points are put back and the cursor moves
;; to the new point.
;; In: NEW_POINT, GRAPHICS_CURSOR_INTERNAL, OLD_GRAPHICS_CURSOR, GRAPHICS_OR_MASK, GRAPHICS_EOR_MASK
;; Uses: A, X, Y, VDU_TEMP..VDU_TEMP+5, VDU_QUEUE..VDU_QUEUE+1, GRAPHICS_WORK..GRAPHICS_WORK+29
;; See: <FILL_TRIANGLE_PART>, <STEP_EDGE>
FILL_TRIANGLE = $D5EA

;; Sorts the new point and the old cursor by height, as <SORT_POINTS_BY_Y> does.
;; Uses: A, X, Y, VDU_TEMP
SORT_NEW_AND_OLD_POINTS = $D632

;; Sorts two points by height, exchanging them unless the point at X is lower than the one at Y.
;; In: X, Y = the points' offsets
;; Uses: A, X, Y, VDU_TEMP
SORT_POINTS_BY_Y = $D636

;; OSBYTE &86: reads the text cursor's position (POS and VPOS), measured from the text window's top left corner.
;; Out: X = the column, Y = the row
;; Uses: A
READ_TEXT_CURSOR = $D647

READ_TEXT_CURSOR_DONE = $D657

;; Fills one part of a triangle a row at a time, from NEW_POINT's row up to the graphics cursor's, between the long
;; edge and a short edge from NEW_POINT to the cursor.
;; In: NEW_POINT, GRAPHICS_CURSOR_INTERNAL = the short edge's ends, LONG_EDGE, carry = set to fill the cursor's row too
;; Uses: A, X, Y, VDU_TEMP..VDU_TEMP+5, TRIANGLE_ROWS
FILL_TRIANGLE_PART = $D658

FILL_TRIANGLE_PART_LOOP = $D688

FILL_TRIANGLE_PART_LAST = $D69F

;; Fills one row of a triangle, between the points its two edges have reached.
;;
;; It falls through into <FILL_HORIZONTAL_LINE>.
;; Uses: A, X, Y, VDU_TEMP..VDU_TEMP+5
FILL_TRIANGLE_ROW = $D6A2

;; Fills a horizontal line between two points on the same row, clipped to the graphics window, with the graphics
;; colour masks, as the triangle fill and CLG do.
;;
;; It plots the right end's byte a pixel at a time, then whole bytes leftwards, then the left end's pixels, moving Y
;; down by eight a byte and GRAPHICS_CELL down a page when Y wraps.
;; In: X, Y = the ends' offsets, either way round
;; Uses: A, X, Y, VDU_TEMP..VDU_TEMP+5, GRAPHICS_CELL, GRAPHICS_MASK, GRAPHICS_LINE
FILL_HORIZONTAL_LINE = $D6A6

FILL_HORIZONTAL_LINE_ORDERED = $D6BC

FILL_HORIZONTAL_LINE_RIGHT = $D6DA

FILL_HORIZONTAL_LINE_LEFT = $D6E9

FILL_HORIZONTAL_LINE_RIGHT_BYTE = $D6FE

FILL_HORIZONTAL_LINE_DONE = $D70E

FILL_HORIZONTAL_LINE_COUNT = $D719

FILL_HORIZONTAL_LINE_BYTES = $D72A

FILL_HORIZONTAL_LINE_DIVIDE = $D73B

FILL_HORIZONTAL_LINE_WHOLE = $D73E

FILL_HORIZONTAL_LINE_LOOP = $D744

FILL_HORIZONTAL_LINE_PLOT = $D74D

FILL_HORIZONTAL_LINE_LAST = $D753

FILL_HORIZONTAL_LINE_MASK = $D75C

FILL_HORIZONTAL_LINE_PIXELS = $D76E

;; Moves a triangle's edge up a row: the row goes up by one, and the X co-ordinate moves towards the edge's top end
;; as far as the error term says (Bresenham's method).
;; In: X = the offset of the edge record, <LONG_EDGE> or <SHORT_EDGE>
;; Uses: A
;; Keeps: X, Y
STEP_EDGE = $D774

STEP_EDGE_ERROR = $D77C

STEP_EDGE_MOVE = $D791

STEP_EDGE_LEFT = $D7A1

STEP_EDGE_LEFT_LOW = $D7A9

STEP_EDGE_HEIGHT = $D7AC

STEP_EDGE_DONE = $D7C1

;; OSBYTE &87: reads the character at the text cursor, and the screen mode.
;;
;; In teletext it reads the screen byte and undoes the three translations <TELETEXT_TRANSLATION> makes. In the other
;; modes it reads the character cell as a pattern of foreground and background pixels and looks for the character
;; from 32 to 255 whose shape matches, leaving out 127.
;; Out: X = the character, or 0 when none matches, zero = set when it is 0, Y = the screen mode
;; Uses: A, VDU_TEMP..VDU_TEMP+5, GRAPHICS_WORK..GRAPHICS_WORK+7
READ_CHARACTER = $D7C2

READ_CHARACTER_TRANSLATE = $D7CB

READ_CHARACTER_TRANSLATE_NEXT = $D7D4

READ_CHARACTER_DONE = $D7D7

READ_CHARACTER_GRAPHICS = $D7DC

READ_CHARACTER_ZONE = $D7E1

READ_CHARACTER_COMPARE = $D7E8

READ_CHARACTER_COMPARE_LOOP = $D7EA

READ_CHARACTER_NEXT = $D7F9

;; Reads the character cell at the text cursor as a character shape: eight bytes, bit 7 the leftmost pixel, with 1 for
;; each pixel not in the text background colour.
;; In: TEXT_CELL = the cell's address
;; Out: GRAPHICS_WORK..GRAPHICS_WORK+7 = the pattern, top row first
;; Uses: A, Y, VDU_TEMP..VDU_TEMP+2
;; Keeps: X
READ_CELL_PATTERN = $D808

READ_CELL_PATTERN_ROW = $D80A

READ_CELL_PATTERN_BYTE = $D810

READ_CELL_PATTERN_PIXEL = $D81B

READ_CELL_PATTERN_BIT = $D820

READ_CELL_PATTERN_STORE = $D82E

;; Reads the logical colour of a point, for OSWORD 9 and BASIC's POINT.
;;
;; It collects the bits of the point's screen byte that its pixel mask selects, leftmost first.
;; In: A = the offset of the point, in absolute external co-ordinates, which it converts in place
;; Out: A = the logical colour, or &FF when the point is outside the graphics window, GRAPHICS_CURSOR = the point
;; Uses: X, Y, VDU_TEMP, GRAPHICS_CELL, GRAPHICS_MASK, GRAPHICS_LINE
;; Entry: READ_POINT_DONE = an RTS
READ_POINT = $D839

READ_POINT_BIT = $D847

READ_POINT_KEEP = $D851

READ_POINT_OUTSIDE = $D85A

READ_POINT_DONE = $D85C

;; Finds the new point's screen byte and pixel, as <FIND_POINT> does.
;; Out: A = the window code, zero = set when the point is inside, and then GRAPHICS_CELL, GRAPHICS_MASK,
;;   GRAPHICS_LINE, Y = GRAPHICS_LINE, X = the offset of <NEW_POINT>
;; Uses: VDU_TEMP
FIND_NEW_POINT = $D85D

;; Finds a point's screen byte and pixel, if it is inside the graphics window.
;; In: X = the point's offset
;; Out: A = the window code, zero = set when the point is inside, and then GRAPHICS_CELL, GRAPHICS_MASK,
;;   GRAPHICS_LINE, Y = GRAPHICS_LINE
;; Uses: Y, VDU_TEMP
;; Keeps: X
FIND_POINT = $D85F

;; Works out a point's screen byte and pixel.
;;
;; The row is 255 less Y: its low three bits are the line in the character cell, and the rest index the row table at
;; <ROW_TABLE>, halved for 320-byte rows, to which the screen's start is added. X picks the pixel's mask from
;; <SIXTEEN_COLOUR_MASKS>, <FOUR_COLOUR_MASKS> or <TWO_COLOUR_MASKS>, and its byte, eight bytes to a cell. An
;; address past &7FFF wraps round to the start of screen memory.
;; In: X = the point's offset
;; Out: GRAPHICS_CELL = the address of the top line of its character cell, GRAPHICS_LINE, Y = the line in the cell,
;;   GRAPHICS_MASK = the pixel, A = 0, zero = set
;; Uses: VDU_TEMP
;; Keeps: X
;; Entry: FIND_POINT_ADDRESS_DONE = returns 0 in A, with zero set
FIND_POINT_ADDRESS = $D864

FIND_POINT_ADDRESS_ROW = $D884

FIND_POINT_ADDRESS_FOUR_COLOURS = $D8B2

FIND_POINT_ADDRESS_COLUMN = $D8B5

FIND_POINT_ADDRESS_WRAPPED = $D8C6

FIND_POINT_ADDRESS_DONE = $D8CB

;; Moves the cursor for a cursor key, &88-&8B, starting cursor editing if it has not started.
;;
;; Editing starts by making the cursor blink fast, copying the text cursor to the output cursor (<OUTPUT_CURSOR_X>),
;; showing it (<DRAW_OUTPUT_CURSOR>) and setting <VDU_STATUS> bit 1. Then the key less &80, VDU 8-11, goes to the VDU
;; driver with bit 6 cleared, so that it moves the text cursor. When the VDU driver is waiting for parameters, is
;; disabled (VDU 21) or writes text at the graphics cursor (VDU 5), the key does nothing.
;; In: A = the key
;; Out: A = the key, when it does nothing
;; Uses: A, X, Y
;; See: <COPY_CHARACTER>, <END_CURSOR_EDITING>
MOVE_EDITING_CURSOR = $D8CE

MOVE_EDITING_CURSOR_MOVE = $D8F5

;; Reads the character under the cursor for the COPY key, and moves the cursor on past it.
;; Out: A = the character, or 0 when not editing, when writing text at the graphics cursor, or when the character is
;;   not recognized, zero = set when it is 0
;; Uses: X, Y, VDU_TEMP..VDU_TEMP+5, GRAPHICS_WORK..GRAPHICS_WORK+7
;; See: <READ_CHARACTER>, <MOVE_EDITING_CURSOR>
COPY_CHARACTER = $D905

MOVE_EDITING_CURSOR_IGNORE = $D916

MOVE_EDITING_CURSOR_DONE = $D917

;; Ends cursor editing, when RETURN is written while the cursors are apart: clears <VDU_STATUS> bits 6 and 1 and puts
;; the 6845's cursor back as <CURSOR_START> has it.
;; Out: A = &0D, carriage return
;; Uses: X, Y
END_CURSOR_EDITING = $D918

;; OSBYTE &84: reads the bottom of display memory (HIMEM) for the current screen mode.
;;
;; It falls through into <READ_MODE_HIMEM>.
;; Out: X/Y = the address, low and high bytes
;; Uses: A
READ_HIMEM = $D923

;; OSBYTE &85: reads the bottom of display memory (HIMEM) for a screen mode.
;;
;; On a 16K machine the screen is in the top of 16K, so the address is ANDed with &3FFF, and modes 0-3, which do not
;; fit, give 0.
;; In: X = the mode
;; Out: X/Y = the address, low and high bytes
;; Uses: A
;; Entry: READ_MODE_HIMEM_DONE = an RTS
READ_MODE_HIMEM = $D926

READ_MODE_HIMEM_HIGH = $D93E

READ_MODE_HIMEM_DONE = $D93F

;; The default contents of page two from &0200 to &028C: the 27 vectors, then the OS variables (<OS_VARIABLE_DEFAULTS>).
;;
;; <RESET> copies the table to <USERV> onward: all of it on power on, the vectors and the variables up to
;; <PRINTER_IGNORE> on a hard BREAK, and up to <CURSOR_EDITING> on a soft BREAK. The vectors the MOS does not
;; handle (OSGBPB, the event, user print, Econet and VDU vectors, and the three spares) point at <UNUSED_VECTOR>,
;; which returns. Keyboard.asm copies the filing system vectors' part again when it selects the cassette filing
;; system.
;; See: <RESET>, <DEFAULTS_POWER_ON>, <DEFAULTS_HARD_BREAK>, <DEFAULTS_SOFT_BREAK>
DEFAULT_VECTORS = $D940

;; The OS variables' defaults, for &0236-&028C, the tail of <DEFAULT_VECTORS>.
;;
;; The locations the MOS does not use (OSBYTE &EE-&F0 and &FA-&FB) are zero. <OVERFLOW_BYTE>, the default for
;; <USER_VIA_IRQ_MASK>, is also the byte that BIT uses to set overflow.
;; See: <DEFAULT_VECTORS>
OS_VARIABLE_DEFAULTS = $D976

;; The default for <USER_VIA_IRQ_MASK>, &FF, which is also the byte that `BIT OVERFLOW_BYTE` tests to set the
;; overflow flag (and negative) without changing a register.
OVERFLOW_BYTE = $D9B7

;; Starts the machine on power on and on BREAK, where the 6502's reset vector points, and enters a language.
;;
;; The BREAK key resets the 6502 and the user VIA but not the system VIA, so the system VIA's interrupt enable
;; register tells the two apart: it reads &80 after power on, as its bit 7 always reads set, and shifted left past
;; that bit it is zero only then. A BREAK with CTRL held is a hard BREAK and one without is a soft BREAK; OSBYTE &FD
;; reads which it was from <LAST_BREAK> (1 power on, 2 hard, 0 soft). In order, reset:
;;
;; - On power on, or on any BREAK once OSBYTE &C8 has set bit 1 of <ESCAPE_BREAK_EFFECT> (with bits 2-7 clear),
;;   clears memory from &0400 up and finds the top of RAM: on a 16K machine &4000 up is a copy of &0000 up, so the
;;   clearing stops when a write to &4001 clears &0001.
;; - Reads the startup option links and CTRL from the keyboard. Power on and a hard BREAK store the links in
;;   <STARTUP_OPTIONS>.
;; - Clears page two from &0290 (from the interval timer, &029C, on a soft BREAK), setting &02CE-&02FF to &FF, and
;;   clears &E2-&FF; then restores the vectors and OS variables from <DEFAULT_VECTORS>, as much as the reset calls
;;   for.
;; - Sets up the VIAs, the 100 Hz timer, the 6850 and the serial ULA, silences the sound generator, and clears the
;;   soft keys if they were left inconsistent.
;; - Surveys the paged ROMs into <ROM_TYPE_TABLE> and notes BASIC in <BASIC_ROM>, then looks for a speech
;;   processor.
;; - Starts the VDU driver in the mode the links select, puts the BREAK key's soft key code in the keyboard buffer,
;;   makes the first BREAK intercept call, selects the cassette filing system, and looks for a Tube.
;; - Offers the paged ROMs service calls &01 and &02 to place their workspace, which sets OSHWM, then &FE.
;; - Prints the banner, makes the second BREAK intercept call, and offers service call &03, auto-boot, with Y = 0
;;   when SHIFT is held (or not held, when the links reverse SHIFT+BREAK). When no ROM takes it, a boot selects the
;;   ROM filing system and runs !BOOT, and otherwise reset selects the cassette filing system.
;; - Re-enters the current language after a soft BREAK, and otherwise the highest-numbered ROM that is a language.
;;   With none, and no Tube, it stops with error &F9, "Language?".
;;
;; Entry:
;;   RESET_SELECT_TAPE = selects the cassette filing system and enters a language; <BRKV_DEFAULT> goes here after
;;     printing an error
;; See: <DEFAULT_VECTORS>, <ENTER_LANGUAGE>, <LAST_BREAK>, <STARTUP_OPTIONS>, <BREAK_INTERCEPT>
RESET = $D9CD

RESET_CLEAR_MEMORY = $D9E7

RESET_CLEAR_MEMORY_LOOP = $D9EE

RESET_MEMORY_SIZED = $D9FD

RESET_HARDWARE = $DA03

RESET_LATCH_LOOP = $DA08

RESET_LINKS_LOOP = $DA11

RESET_POWER_ON = $DA36

RESET_CLEAR_PAGE_TWO = $DA42

RESET_CLEAR_PAGE_TWO_LOOP = $DA44

RESET_CLEAR_PAGE_TWO_STORE = $DA4A

RESET_CLEAR_ZERO_PAGE = $DA56

RESET_COPY_DEFAULTS = $DA5B

RESET_DISABLE_VIAS = $DA6E

RESET_SET_UP_VIAS = $DA80

RESET_START_TIMER = $DAA2

RESET_SURVEY_ROMS = $DABD

RESET_CHECK_COPYRIGHT = $DAC5

RESET_FIND_COPY = $DAD5

RESET_COMPARE_ROMS = $DAE3

RESET_SKIP_ROM = $DAFB

RESET_RECORD_ROM = $DAFF

RESET_NEXT_ROM = $DB0C

RESET_SPEECH_LOOP = $DB19

RESET_START_VDU = $DB27

RESET_CLAIM_WORKSPACE = $DB4D

RESET_PRINT_MEMORY = $DB7F

RESET_END_BANNER = $DB82

RESET_AUTO_BOOT = $DB87

RESET_SELECT_TAPE = $DBB8

RESET_CHOOSE_LANGUAGE = $DBBE

RESET_FIND_LANGUAGE = $DBC8

RESET_FIND_LANGUAGE_LOOP = $DBCA

RESET_ENTER_LANGUAGE = $DBE6

;; OSBYTE &8E: enters the language in a paged ROM, printing its title, or passes it to the Tube.
;;
;; It records the ROM in <LANGUAGE_ROM>, so that a soft BREAK and a BRK re-enter it, selects it, prints its title,
;; and leaves <ERROR_POINTER> on the zero after the title: the zero before the version string, or before the
;; copyright string when there is none. Then it enters the ROM at &8000 with A = 1, or the Tube host code with A = 1
;; when a Tube is fitted. *BASIC comes here with carry set, reset with carry clear; the carry is passed on.
;; In: X = the ROM, carry = passed to the language
;; Entry:
;;   ENTER_LANGUAGE_TUBE = enters the Tube host code with A as given
;; See: <RESET>, <LANGUAGE_ENTRY>, <TUBE_CODE>
ENTER_LANGUAGE = $DBE7

ENTER_LANGUAGE_TUBE = $DC08

;; OSRDRM: reads a byte from a paged ROM, then selects the ROM that was selected before.
;; In: Y = the ROM, ROM_POINTER = the address in it
;; Out: A = the byte
;; Uses: X, Y
;; See: <OSRDRM>, <SELECT_ROM>
OSRDRM_HANDLER = $DC0B

;; Selects a paged ROM, in the ROM select latch and in its copy.
;; In: X = the ROM
;; Keeps: A, X, Y
;; See: <ROMSEL>, <ROMSEL_COPY>
SELECT_ROM = $DC16

;; Takes a BRK or an interrupt, where the 6502's IRQ/BRK vector points.
;;
;; An interrupt goes to <IRQ1V>, with A in <IRQ_A> and nothing else saved. A BRK sets <ERROR_POINTER> to the byte
;; after the BRK, the error number, records the ROM selected in <BRK_ROM> and the stack pointer in <OS_X>, offers the
;; paged ROMs service call &06, selects the current language's ROM again, and goes to <BRKV> with interrupts enabled
;; and A and X as they were at the BRK.
;; In: A = as the interrupted code left it
;; See: <BRKV_DEFAULT>, <IRQ1V_DEFAULT>
IRQ_ENTRY = $DC1C

IRQ_ENTRY_BRK = $DC27

;; The MOS's BRK handler, for when no language has claimed <BRKV>: prints the error message and enters a language
;; again.
;;
;; When bit 0 of <STARTUP_MESSAGE_BOOT> is set it locks up instead, after printing. Reset clears that bit while it
;; runs a ROM filing system !BOOT, so with the default an error there carries on, and an error with no language
;; anywhere else stops the machine.
;; In: ERROR_POINTER = the error number, followed by the message and a zero
;; See: <IRQ_ENTRY>, <RESET>
BRKV_DEFAULT = $DC54

BRKV_DEFAULT_LOCK = $DC5D

;; Part of <IRQ1V_DEFAULT>: the 6850 can transmit but RS-423 has nothing to send, so stops transmitting.
;;
;; It marks RS-423 free in <RS423_BUSY>, then writes the 6850's control register with the transmit interrupt off,
;; and with RTS high, holding off input, when receive interrupts are off or the input buffer is nearly full, and RTS
;; low otherwise.
;; Entry:
;;   IRQ_RS423_RTS_HIGH = sets RTS high
;;   IRQ_RS423_SET_RTS = sets the control register's transmit bits to X
;; See: <IRQ_RS423_RECEIVE>, <RS423_HANDSHAKE>
IRQ_RS423_IDLE = $DC68

IRQ_RS423_RTS_HIGH = $DC78

IRQ_RS423_SET_RTS = $DC7A

;; Part of <IRQ1V_DEFAULT>: takes a character RS-423 has received.
;;
;; A receive error raises event 7 instead. A character is dropped while <RS423_SUPPRESS> is nonzero, and otherwise
;; goes into the RS-423 input buffer (which may make it an escape), and RTS goes high if the buffer is now nearly
;; full.
;; In: A = the 6850's status, masked by ACIA_IRQ_MASK and shifted right one
;; See: <IRQ_RS423_IDLE>, <RS423_HANDSHAKE>
IRQ_RS423_RECEIVE = $DC7D

IRQ_RS423_RECEIVE_DONE = $DC92

;; The MOS's interrupt handler, where <IRQ1V> points: finds which device interrupted and services it.
;;
;; It saves A, X and Y on the stack and pushes the address of <IRQ1V_EXIT>, so that each device's code ends with an
;; RTS that restores them and returns from the interrupt. It looks at the devices in this order, servicing the first
;; whose interrupt it finds and whose bit the masks in <ACIA_IRQ_MASK>, <SYS_VIA_IRQ_MASK> and <USER_VIA_IRQ_MASK>
;; allow:
;;
;; - The 6850: for the cassette filing system, the cassette code; for RS-423, a received character, a lost carrier
;;   (event 7), or the next character to send from the RS-423 output buffer or, for a serial printer, the printer
;;   buffer.
;; - The system VIA: vertical sync (the CFS and RS-423 timeouts, the flashing colours, event 4); timer 2, the speech
;;   processor; timer 1, the 100 Hz tick; CB1, the end of an ADC conversion; and CA2, a key pressed.
;; - The user VIA: CA1, the parallel printer's acknowledge, which sends it the next character.
;;
;; An interrupt it does not recognize goes to the paged ROMs as service call &05, and then, if none takes it, to
;; <IRQ2V> with the registers restored.
;;
;; The 100 Hz tick updates the clock and the interval timer (event 5), counts down the INKEY timer, runs the sound
;; system's envelopes with interrupts enabled, feeds the speech processor, polls the 6850 and the printer, runs the
;; keyboard's timer entry, and picks up an ADC conversion that has finished.
;;
;; Entry:
;;   IRQ1V_ACIA = services the 6850; the 100 Hz tick calls it with overflow set to poll RS-423, which skips the
;;     receive interrupt, and it returns
;; See: <IRQ_ENTRY>, <IRQ2V_DEFAULT>, <FEED_SPEECH>, <START_ADC_CHANNEL>
IRQ1V_DEFAULT = $DC93

IRQ1V_ACIA = $DCA2

IRQ1V_ACIA_OWNER = $DCA9

IRQ_RS423_CARRIER = $DCB3

IRQ_RS423_ERROR = $DCB8

IRQ_RS423_TRANSMIT = $DCBF

IRQ_RS423_SEND = $DCD6

IRQ1V_RETURN = $DCDD

IRQ_RS423 = $DCDE

IRQ_RS423_NOT_RECEIVE = $DCEB

IRQ1V_UNRECOGNISED = $DCF3

IRQ1V_SYSTEM_VIA = $DD06

IRQ1V_FLASH = $DD1E

IRQ1V_FLASH_TOGGLE = $DD34

IRQ1V_VSYNC_EVENT = $DD3D

IRQ1V_USER_VIA = $DD47

IRQ1V_NOT_VSYNC = $DD69

;; Moves commands from the speech buffer to the speech processor, meant to be up to four of them.
;;
;; The pass counter in OS_SCRATCH+1 does not hold: each byte taken from the buffer goes through <POINT_AT_BUFFER>,
;; which leaves the speech buffer's base high byte, &09, there, so the shift after a command leaves 4, never 0. It
;; goes on until the buffer is empty or, for a command from 1 up, the speech processor is talking.
;; Each command in the buffer is three bytes: the command, then an address, high byte first. A command of 0 sends
;; the address's two bytes, low byte first; a command from 1 to &7F waits until the speech processor stops talking,
;; then sends itself and the two bytes. Commands from &80 speak from a PHROM: &80-&BF load the address into
;; it, &C0-&FF double the address (a word number) and look it up, and both then send the command in
;; <SPEECH_SUPPRESS>, normally SPEAK, and stop.
;; Uses: A, X, Y, ROM_FS_ROM, ROM_POINTER, OS_SCRATCH+1
;; See: <SPEECH_BUFFER>, <SPEECH_PRESENT>
FEED_SPEECH = $DD79

FEED_SPEECH_LOOP = $DD7D

FEED_SPEECH_COMMAND = $DD8D

FEED_SPEECH_WORD = $DDAB

FEED_SPEECH_SPEAK = $DDB2

FEED_SPEECH_WRITE_COMMAND = $DDB8

FEED_SPEECH_BYTES = $DDBB

FEED_SPEECH_DONE = $DDC9

;; Part of <IRQ1V_DEFAULT>: the system VIA's timer 1, the 100 Hz tick, then its CB1 and CA2 interrupts.
;; In: A = the system VIA's flags shifted, carry = timer 1
;; Entry:
;;   IRQ1V_ADC = reads the finished ADC conversion and starts the next
;;   IRQ1V_CLEAR_FLAG = clears the system VIA's flags in A and returns
IRQ1V_TIMER1 = $DDCA

IRQ1V_CLOCK_LOOP = $DDD9

IRQ1V_CLOCK_DONE = $DDE7

IRQ1V_INTERVAL_LOOP = $DDED

IRQ1V_INKEY_TIMER = $DDFA

IRQ1V_INKEY_LOW = $DE07

IRQ1V_ENVELOPES = $DE0A

IRQ1V_POLL_SPEECH = $DE1A

IRQ1V_POLL_DEVICES = $DE2B

IRQ1V_POLL_PRINTER = $DE3E

IRQ1V_NOT_TIMER1 = $DE47

IRQ1V_ADC = $DE4A

IRQ1V_ADC_NEXT = $DE69

IRQ1V_ADC_DONE = $DE6C

IRQ1V_CLEAR_FLAG = $DE6E

IRQ1V_NOT_ADC = $DE72

IRQ1V_NOT_KEYBOARD = $DE7F

;; Ends an interrupt that <IRQ1V_DEFAULT> handled: restores Y, X and A and returns from the interrupt.
;;
;; IRQ1V_DEFAULT pushes this address less one, so the RTS that ends each device's code comes here. It falls into
;; <IRQ2V_DEFAULT>.
IRQ1V_EXIT = $DE82

;; The default for <IRQ2V>, the interrupts nothing recognized: restores A and returns from the interrupt.
;; In: IRQ_A = A at the interrupt
IRQ2V_DEFAULT = $DE89

;; OSBYTE &11: starts an ADC conversion, setting <ADC_LAST_CHANNEL> from Y.
;;
;; The conversion is 8 or 12 bits as <ADC_CONVERSION> says, 12 for its default of 0.
;; In: X = the channel, 1-4 (more is taken as 4), Y = the value for ADC_LAST_CHANNEL
;; Uses: A, X, Y
;; Entry:
;;   START_ADC_CHANNEL = only starts the conversion
;; See: <ADC_COMMAND>, <ADC_CHANNEL>
START_ADC_CONVERSION = $DE8C

START_ADC_CHANNEL = $DE8F

START_ADC_SET_CHANNEL = $DE95

;; Prints a string from the page that holds <STARTUP_BANNER>, up to and including its zero.
;; In: Y = the string's offset in the page, less one
;; Out: Y = the zero's offset, A = 0, X = 0
;; Uses: ERROR_POINTER
;; Entry:
;;   PRINT_TEXT_IN_PAGE = prints from page A instead
;;   PRINT_TEXT = prints from ERROR_POINTER + Y + 1
;; See: <OSASCI>
PRINT_BANNER_TEXT = $DEA9

PRINT_TEXT_IN_PAGE = $DEAB

PRINT_TEXT = $DEB1

;; OSBYTE &81 with a time limit: reads a character, waiting no longer than the time given.
;; In: X/Y = the time limit in centiseconds, low byte in X
;; Out: A = the character, carry = set on an escape (A = &1B) or when the time ran out (A = &FF)
;; Keeps: X, Y
;; See: <RDCHV_DEFAULT>, <INKEY_TIMER>
READ_KEY_TIMED = $DEBB

;; OSRDCH, the default for <RDCHV>: reads a character from the *EXEC file, the keyboard or RS-423.
;;
;; While a *EXEC file is open the character comes from it; at its end the file is closed. Otherwise it waits for
;; a character from the input buffer that <INPUT_SOURCE> selects, or an escape.
;; Out: A = the character, carry = set on an escape (A = &1B)
;; Keeps: X, Y
;; See: <OSRDCH>, <READ_KEY_TIMED>
RDCHV_DEFAULT = $DEC5

READ_INPUT_CHARACTER = $DEC7

READ_INPUT_CHARACTER_WAIT = $DEE6

READ_INPUT_CHARACTER_ESCAPE = $DF00

READ_INPUT_CHARACTER_FOUND = $DF03

READ_INPUT_CHARACTER_DONE = $DF05

;; The four bytes a paged ROM's copyright string begins with, a zero and "(C)", stored backwards.
;;
;; Both the reset code's search for languages and the ROM filing system's check of a ROM compare them with X counting
;; down from 3, so the zero is read first.
COPYRIGHT_SIGNATURE = $DF0C

;; The command table: each of the MOS's * commands, its handler and the parameter its handler is given.
;;
;; Each entry is a `COMMAND`: the name in capitals, then the handler's address high byte first, which ends the name
;; because its bit 7 is set, then the parameter. <CLIV_DEFAULT> searches the entries in order, so an abbreviation such
;; as "*L." finds the first command it fits, *LOAD. Before calling the handler it sets up the registers from the
;; parameter (see <SET_UP_COMMAND_REGISTERS>):
;;
;; - A parameter with bit 7 clear is passed in A, with X and Y pointing to the text after the command: the FSCV call
;;   for *. *CAT and *RUN, and what the handlers of *LOAD, *SAVE, *SPOOL, *EXEC and *LINE expect.
;; - A parameter with bit 7 set is passed in A, with the text at (TEXT_POINTER),Y: an OSBYTE number for the
;;   commands that are OSBYTE calls, or <COMMAND_TEXT_OFFSET> for *FX, *HELP and *KEY.
;;
;; The last entry has no name: it is found only when the command does not start with a letter, and passes the
;; command straight to the filing system, as FSCV 3, without offering it to the paged ROMs first. A zero ends the
;; table.
;; See: <CLIV_DEFAULT>
COMMAND_TABLE = $DF10

;; The default OSCLI: interprets a command line.
;;
;; It first tells the filing system (FSCV 8), then ignores a line that has no carriage return in its first 256
;; bytes. It skips spaces and asterisks, ignores an empty line or one starting with |, and passes a line starting
;; with / to the filing system to run (FSCV 2). Otherwise it looks the command up in <COMMAND_TABLE>, ignoring case:
;; a name matches when the text has all its letters and is not followed by another letter, and a name typed in part
;; matches when the part ends in a full stop. The handler is entered through an RTI, with the registers that
;; <SET_UP_COMMAND_REGISTERS> sets up from the entry's parameter, carry clear, and zero set when nothing follows the
;; command. A command not in the table goes to <UNRECOGNISED_COMMAND>.
;; In: X/Y = the command line, ending in a carriage return
;; Uses: A, X, Y, TEXT_POINTER, OS_WORK+2 (the offset of the command)
;; See: <COMMAND_TABLE>, <CHECK_LETTER>
CLIV_DEFAULT = $DF89

CLIV_DEFAULT_FIND_END = $DF94

CLIV_DEFAULT_ENDED = $DF9E

CLIV_DEFAULT_SKIP_STARS = $DFA0

CLIV_DEFAULT_SEARCH = $DFBE

CLIV_DEFAULT_COMPARE = $DFC4

CLIV_DEFAULT_NEXT_CHARACTER = $DFCD

CLIV_DEFAULT_END_OF_WORD = $DFD7

CLIV_DEFAULT_MISMATCH = $DFE2

CLIV_DEFAULT_ABBREVIATED = $DFE6

CLIV_DEFAULT_SKIP_NAME = $DFE8

CLIV_DEFAULT_FOUND = $DFF2

CLIV_DEFAULT_DISPATCH = $DFF4

;; Sets up the registers for a command's handler from its parameter in <COMMAND_TABLE>.
;;
;; A parameter with bit 7 set leaves the text as an offset in Y; any other gives the text's address in X and Y.
;; In: X = the offset of the entry's handler's high byte, Y = the offset of the text after the command
;; Out:
;;   A = the parameter
;;   X/Y = the text's address, when the parameter's bit 7 is clear
;; Entry:
;;   SET_UP_COMMAND_POINTER = for any parameter
;;   POINT_AT_TEXT = sets X/Y to TEXT_POINTER plus A, and returns the Y it is given in A
SET_UP_COMMAND_REGISTERS = $E004

SET_UP_COMMAND_POINTER = $E009

POINT_AT_TEXT = $E00D

SET_UP_COMMAND_REGISTERS_DONE = $E017

;; *BASIC: enters the BASIC ROM as the language.
;;
;; With no BASIC ROM fitted, the command is treated as unrecognised.
;; See: <ENTER_LANGUAGE>, <BASIC_ROM>
BASIC_COMMAND = $E018

;; Passes a command the MOS does not know to the paged ROMs (service call 4), and when none claims it, to the filing
;; system (FSCV 3).
;; In: OS_WORK+2 = the offset of the command in <TEXT_POINTER>
;; See: <ISSUE_SERVICE_CALL>
UNRECOGNISED_COMMAND = $E021

;; Calls the filing system control vector, FSCV; the handler of *. *CAT and *RUN.
;; In: A = the reason, X/Y = its parameters
CALL_FSCV = $E031

;; OSBYTE &8B, *OPT: sets a filing system option through FSCV 0.
;;
;; A is the OSBYTE number, &8B; doubling it leaves bit 0 clear, so A becomes 0.
;; In: A = &8B, X/Y = the option and its value
SET_FILING_SYSTEM_OPTION = $E034

;; OSBYTE &7F: reads whether a file is at its end, through FSCV 1.
;;
;; A is the OSBYTE number, &7F, whose bit 0 is the reason, 1.
;; In: A = &7F, X = the file's handle
;; Out: X = nonzero at the end of the file (&40 from the cassette and ROM filing systems), otherwise 0
READ_END_OF_FILE = $E035

;; Skips spaces in the command line, after stepping past the current character.
;; In: Y = the offset of the current character in <TEXT_POINTER>
;; Out: A = the next character that is not a space, Y = its offset, zero = set when it ends the line
;; Entry:
;;   SKIP_SPACES = skips spaces from the current character
;;   CHECK_END_OF_LINE = only compares A with a carriage return
NEXT_NON_SPACE = $E039

SKIP_SPACES = $E03A

CHECK_END_OF_LINE = $E040

;; Skips spaces in the command line, and when carry is set also a comma after them.
;;
;; *FX uses the carry to skip the comma after its first number, which the commands that are OSBYTE calls do not
;; have.
;; In: carry = set to skip a comma, Y = the offset in <TEXT_POINTER>
;; Out:
;;   A = the character after the spaces, or the comma
;;   Y = the offset of that character, or of the one after the comma
;;   zero = set when the line ends
;; Entry: SKIP_COMMA = always skips a comma
SKIP_SEPARATOR = $E043

SKIP_COMMA = $E045

;; Reads a decimal number from 0 to 255 from the command line, after any spaces.
;; In: Y = the offset in <TEXT_POINTER>
;; Out:
;;   carry = set when a number was read, clear when there was none or it was over 255
;;   X = the number
;;   A = the character after it, Y = that character's offset
;;   zero = set when that character ends the line
;;   OS_WORK+2 = the number
;; See: <READ_DIGIT>
PARSE_DECIMAL_NUMBER = $E04E

PARSE_DECIMAL_NUMBER_LOOP = $E056

PARSE_DECIMAL_NUMBER_DONE = $E076

;; Reads a decimal digit from the command line, after stepping past the current character.
;; In: Y = the offset of the current character in <TEXT_POINTER>
;; Out: carry = set for a digit, A = its value, or the character when it is not a digit, Y = its offset
;; Entry: READ_DIGIT = reads the current character
NEXT_DIGIT = $E07C

READ_DIGIT = $E07D

;; Ends a hexadecimal number: skips spaces and a comma after it, and returns carry clear.
;; In: Y = the offset in <TEXT_POINTER>
;; Out: carry = clear, A = the character after the spaces or the comma, zero = set when the line ends
;; Entry: NOT_A_NUMBER = only clears carry, the exit of the number readers that found no number
NOT_HEX_DIGIT = $E08A

NOT_A_NUMBER = $E08D

;; Reads a hexadecimal digit, 0-9 or A-F in either case, from the command line.
;; In: Y = the offset of the digit in <TEXT_POINTER>
;; Out:
;;   carry = set for a digit, clear when the number has ended
;;   A = the digit's value, 0-15
;;   Y = the offset after the digit, or after the spaces and comma that follow the number
;;   zero = set, when the number has ended, if the line ends there too
READ_HEX_DIGIT = $E08F

READ_HEX_DIGIT_DONE = $E0A2

;; The default OSWRCH: writes a character to each destination <WRCH_DESTINATION> selects.
;;
;; While Econet intercepts OSWRCH (<ECONET_WRCH_INTERCEPT>), NETV 4 is offered the character first, and keeps it
;; when it returns carry set. Otherwise the character goes, in turn:
;;
;; - to the VDU driver, unless output to it is disabled;
;; - to the printer, when the VDU driver says the printer is on (VDU 2) or *FX 3 sends everything to it;
;; - to RS-423, when it is selected and the cassette system does not have the 6850, waiting while the RS-423 output
;;   buffer is full;
;; - to the *SPOOL file, when one is open and spooling is not disabled.
;; In: A = the character
;; Keeps: A, X, Y
;; See: <VDU_DRIVER>, <PRINT_CHARACTER>
WRCHV_DEFAULT = $E0A4

WRCHV_DEFAULT_VDU = $E0BB

WRCHV_DEFAULT_PRINTER = $E0C8

WRCHV_DEFAULT_PRINT = $E0D1

WRCHV_DEFAULT_RS423 = $E0D6

WRCHV_DEFAULT_INSERT = $E0F0

WRCHV_DEFAULT_SPOOL = $E0F7

WRCHV_DEFAULT_DONE = $E10D

;; Sends a character to the printer, unless *FX 3 sends only VDU 1's characters to it or it is the character
;; *FX 6 says the printer ignores.
;;
;; The character is put into the printer buffer, waiting while it is full, and a dormant printer driver is
;; started. Nothing is printed when *FX 3 disables the printer.
;; In: A = the character
;; Uses: A, X, Y
;; Entry: BUFFER_PRINTER_CHARACTER = for VDU 1: skips the two checks
;; See: <SEND_TO_PRINTER>, <PRINTER_IGNORE>
PRINT_CHARACTER = $E114

BUFFER_PRINTER_CHARACTER = $E11E

BUFFER_PRINTER_CHARACTER_DONE = $E138

PRINT_CHARACTER_DONE = $E139

;; Gives the printer the next character from the printer buffer, by printer type, or marks the printer dormant
;; when the buffer is empty.
;;
;; - Type 0 throws the buffer's characters away.
;; - Type 1, the parallel printer: puts the character on the user VIA's port A and pulses CA2, the strobe, low. The
;;   printer's acknowledge on CA1 raises the interrupt that comes back here for the next one.
;; - Type 2, the serial printer: unless the cassette system has the 6850, marks RS-423 busy and starts its transmit
;;   interrupt, which takes the characters; otherwise throws them away.
;; - Other types are user printers: their drivers are called through NETV and UPTV with A = 1.
;; In: X = 3, the printer buffer
;; Uses: A, X, Y
;; See: <PRINT_CHARACTER>, <START_USER_PRINTER>
SEND_TO_PRINTER = $E13A

SEND_TO_PRINTER_SERIAL = $E164

;; Marks RS-423 busy and, when its input buffer has room, sets RTS low and enables the 6850's transmit interrupt.
;; Uses: A, X, Y
;; Entry: RESUME_RS423 = does not mark RS-423 busy; called when a character has been taken from the input buffer
;; See: <CHECK_RS423_INPUT_ROOM>, <SET_ACIA_TRANSMIT_CONTROL>
START_RS423_OUTPUT = $E170

RESUME_RS423 = $E173

;; Sets the 6850's transmit control bits, 5 and 6, which control RTS and the transmit interrupt.
;; In: X = the new bits 5-6
;; Out: X = the old control register
;; Uses: A, Y
SET_ACIA_TRANSMIT_CONTROL = $E17A

;; OSBYTE &9C: reads and writes the 6850's control register, through the copy in <ACIA_CONTROL_COPY>.
;;
;; The new value is the old one ANDed with Y, then exclusive-ORed with X.
;; In: X = the bits to change, Y = the bits to keep
;; Out: A = the new value, X = the old value
;; Uses: OS_SCRATCH
;; Keeps: Y
;; Entry: WRITE_ACIA_CONTROL = writes A to the register and its copy, then pulls the flags its caller pushed
UPDATE_ACIA_CONTROL = $E17C

WRITE_ACIA_CONTROL = $E189

UPDATE_ACIA_CONTROL_DONE = $E190

;; Starts a user printer: calls the printer drivers with A = 1, and marks the printer active when the driver
;; returns carry clear.
;; Uses: A, X, Y
;; Entry: MARK_PRINTER_DORMANT = OSBYTE &7B, which the OSBYTE code calls with carry set: marks the printer dormant
;; See: <CALL_PRINTER_DRIVER>
START_USER_PRINTER = $E191

MARK_PRINTER_DORMANT = $E197

START_USER_PRINTER_DONE = $E19A

;; Gives an active printer driver its 10 ms poll: calls the printer drivers with A = 0.
;; Uses: A, X, Y
POLL_PRINTER_DRIVER = $E19B

;; Calls the printer drivers: first the network printer, through NETV, then the user print vector, UPTV.
;; In: A = the reason
;; Out: carry = clear when the driver is going active, for A = 1
;; Entry: CALL_PRINTER_DRIVER_FOR = passes the X given (OSBYTE 5 passes the new printer type)
;; See: <UPTV>, <NETV>
CALL_PRINTER_DRIVER = $E1A2

CALL_PRINTER_DRIVER_FOR = $E1A4

;; Empties a buffer: resets a sound channel's sound, marks the buffer empty, and for the input buffers also stops a
;; soft key's expansion and abandons the VDU queue.
;; In: X = the buffer
;; Keeps: A
;; Uses: Y (for a sound channel)
;; Entry: FLUSH_BUFFER_LEAVE_CHANNEL = with carry set, does not reset a sound channel
;; See: <CLEAR_SOUND_CHANNEL>, <PURGE_BUFFER>
FLUSH_BUFFER = $E1AD

FLUSH_BUFFER_LEAVE_CHANNEL = $E1AE

FLUSH_BUFFER_EMPTY = $E1BB

FLUSH_BUFFER_PURGE = $E1CB

;; The default CNPV: counts the characters in a buffer, or the free space in it, or purges it.
;;
;; A buffer's offsets run from its first offset, in <BUFFER_FIRST_OFFSET>, up to &FF and round again, so a count
;; that goes negative is corrected by the buffer's size. A buffer holds one character less than its size.
;; In: X = the buffer, overflow = set to purge, carry = set to count the free space rather than the characters
;; Out: X = the count, Y = 0, when counting
;; Uses: A
CNPV_DEFAULT = $E1D1

CNPV_DEFAULT_COUNT = $E1DA

CNPV_DEFAULT_COUNTED = $E1EA

CNPV_DEFAULT_DONE = $E1F3

;; Puts a character into a buffer, waiting for room while the buffer is full.
;;
;; While it waits, <LIGHT_KEYBOARD_LEDS> lights the keyboard lights and interrupts are enabled so that the buffer can
;; empty; <SET_KEYBOARD_LEDS> restores the lights. An ESCAPE ends the wait.
;; In: A = the character, X = the buffer
;; Out: carry = clear when it was inserted, set when an ESCAPE stopped the wait
;; Uses: A, Y
INSERT_OR_WAIT = $E1F8

INSERT_OR_WAIT_DONE = $E20D

;; Clears an address in <OSFILE_BLOCK>.
;; In: X = the address's offset in OSFILE_BLOCK
;; Keeps: A, X, Y
CLEAR_OSFILE_ADDRESS = $E20E

;; Adds a hexadecimal digit to the end of an address in <OSFILE_BLOCK>, shifting it left four bits.
;; In: A = the digit, X = the address's offset in OSFILE_BLOCK
;; Errors: "Bad address" when the address grows past 32 bits
;; Uses: A, OS_WORK+2
;; Keeps: X, Y
ADD_HEX_DIGIT = $E21F

ADD_HEX_DIGIT_LOOP = $E227

;; *LOAD: loads a file, at the address given or at its own.
;;
;; Both build an OSFILE control block in <OSFILE_BLOCK>, with the file name's address from X/Y. *LOAD takes an
;; optional load address. *SAVE takes the start address, then the end address or + and the length, then optionally
;; the execution address, which is otherwise the start address, and the reload address, which is otherwise the start
;; address too.
;; In: X/Y = the text after the command
;; Errors: "Bad address" for an address that is not hexadecimal, "Bad command" for one missing or extra text
;; Entry: SAVE_COMMAND = *SAVE: saves memory as a file
LOAD_COMMAND = $E23C

SAVE_COMMAND = $E23E

LOAD_COMMAND_SKIP_NAME = $E257

;; Raises the "Bad address" error.
BAD_ADDRESS = $E267

;; OSBYTE &77: closes the *SPOOL and *EXEC files, unless a paged ROM claims service call &10 to do it.
;; Uses: A, X, Y
;; See: <SPOOL_COMMAND>, <CLOSE_EXEC>
CLOSE_SPOOL_AND_EXEC = $E275

;; *SPOOL: closes the *SPOOL file, then opens the one named for output, if any, as the new one.
;; In: X/Y = the text after the command, zero = set when there is no file name
;; Errors: "Bad command" when the file cannot be opened
;; Uses: A, X, Y, OS_WORK+2
SPOOL_COMMAND = $E281

SPOOL_COMMAND_OPEN = $E28F

SPOOL_COMMAND_DONE = $E29F

LOAD_COMMAND_AT_ADDRESS = $E2A0

LOAD_COMMAND_OSFILE = $E2A5

;; Reads a hexadecimal address from the command line into <OSFILE_BLOCK>, after any spaces.
;; In: X = the address's offset in OSFILE_BLOCK, Y = the offset in <TEXT_POINTER>
;; Out:
;;   carry = set when an address was read
;;   Y = the offset after it and any spaces and comma
;;   zero = set when the line ends there
;; Errors: "Bad address" when the address is over 32 bits
;; Uses: A, OS_WORK+2
READ_HEX_ADDRESS = $E2AD

READ_HEX_ADDRESS_LOOP = $E2B8

READ_HEX_ADDRESS_DONE = $E2C1

SAVE_COMMAND_ADDRESSES = $E2C2

SAVE_COMMAND_END = $E2D4

SAVE_COMMAND_ADD_LENGTH = $E2E1

SAVE_COMMAND_DEFAULTS = $E2ED

SAVE_COMMAND_DEFAULTS_LOOP = $E2EF

;; The default USERV, which *CODE and *LINE call: raises the "Bad command" error, which the commands also raise for
;; text they cannot read.
;;
;; The message has no zero of its own: the BRK that starts <BAD_KEY> ends it.
USERV_DEFAULT = $E310

;; Raises the "Bad key" error.
BAD_KEY = $E31D

;; *KEY: defines a soft key, or with no text after the key number, clears its definition.
;;
;; The text is read with GSREAD, so it can hold control characters written as |M and so on. The old definition is
;; deleted first; the new one is read into the free space at the end of <SOFT_KEYS> and becomes the key's.
;; In: Y = the offset of the text after the command
;; Errors: "Bad key" for a key number over 15 or a definition that does not fit, "Bad string" from <GSREAD_HANDLER>
;;   for a malformed definition such as an unterminated quotation, "Key in use" while a soft key is being expanded
;; Uses: A, X, Y, OS_WORK+2 (the key), OS_SCRATCH
;; See: <DELETE_SOFT_KEY>
KEY_COMMAND = $E327

;; *FX: makes an OSBYTE call, with the number and up to two parameters, in decimal and separated by commas.
;; In: Y = the offset of the text after the command
;; Errors: "Bad command" for a bad number, extra text, or an OSBYTE call nothing recognises
;; Uses: A, X, Y, OS_WORK..OS_WORK+2
;; Entry: OSBYTE_COMMAND = *CODE, *MOTOR, *OPT, *ROM, *TAPE and *TV: makes OSBYTE call A, with up to two parameters
FX_COMMAND = $E342

OSBYTE_COMMAND = $E348

FX_COMMAND_CALL = $E36C

KEY_COMMAND_DEFINE = $E377

KEY_COMMAND_READ = $E37B

KEY_COMMAND_END = $E388

KEY_COMMAND_EMPTY_KEYS = $E391

KEY_COMMAND_NEXT = $E3A3

;; Finds the length of a soft key's definition: the distance from its start to the next definition's start, or to
;; the free space.
;; In: Y = the key, 0-15
;; Out: A = the length, OS_SCRATCH+1 = the length
;; Keeps: X, Y
GET_SOFT_KEY_LENGTH = $E3A8

GET_SOFT_KEY_LENGTH_LOOP = $E3B7

GET_SOFT_KEY_LENGTH_NEXT = $E3C8

;; Deletes a soft key's definition and moves the key to the free space, empty.
;;
;; The definitions after the key's, up to offset X, move down over it, and the start offsets after it move down by
;; its length. The key then starts at the free space, and the free space starts where the moved text ends.
;; <KEY_COMMAND> calls it again after reading a new definition into the free space: the key is then empty and at the
;; free space, so nothing moves and only the free space's start moves past the new text. <SOFT_KEY_CONSISTENCY> is
;; &FF while the buffer changes and back to zero after, so a reset in between clears the soft keys.
;; In: X = the end of the text to keep, normally the free space's start, OS_WORK+2 = the key
;; Out: X = the free space's new start, Y = the key
;; Errors: "Key in use" while a soft key is being expanded
;; Uses: A, OS_SCRATCH, OS_SCRATCH+1
DELETE_SOFT_KEY = $E3D1

DELETE_SOFT_KEY_MOVE = $E3F6

DELETE_SOFT_KEY_MOVE_LOOP = $E401

DELETE_SOFT_KEY_ADJUST = $E40D

DELETE_SOFT_KEY_ADJUST_LOOP = $E413

DELETE_SOFT_KEY_ADJUST_NEXT = $E422

;; Where each buffer is, by buffer number: the high bytes of the buffers' base addresses.
;;
;; A buffer's offsets run from its first offset in <BUFFER_FIRST_OFFSET> up to &FF, so the base is the address of
;; the buffer's end less &100, and BUFFER_START and BUFFER_END are offsets from it. The buffers are the keyboard,
;; RS-423 input, RS-423 output, the printer, the four sound channels and speech.
;; See: <BUFFER_BASE_LOW>, <POINT_AT_BUFFER>
BUFFER_BASE_HIGH = $E435

;; The low bytes of the buffers' base addresses, by buffer number.
;; See: <BUFFER_BASE_HIGH>
BUFFER_BASE_LOW = $E43E

;; Each buffer's first offset, &100 less its size, by buffer number: where its offsets go after &FF.
;; See: <BUFFER_BASE_HIGH>
BUFFER_FIRST_OFFSET = $E447

;; Points OS_SCRATCH at a buffer's base address.
;; In: X = the buffer
;; Out: OS_SCRATCH/OS_SCRATCH+1 = the base address
;; Uses: A
;; Keeps: X, Y
POINT_AT_BUFFER = $E450

;; OSBYTE &98: examines the next character in a buffer without removing it, through REMV.
;; In: X = the buffer
;; Out: carry = set when the buffer is empty, A = the character, Y = its offset
EXAMINE_BUFFER = $E45B

;; OSBYTE &91: removes the next character from a buffer, through REMV.
;; In: X = the buffer
;; Out: carry = set when the buffer was empty, A = the character, Y = the character
REMOVE_FROM_BUFFER = $E460

REMOVE_FROM_BUFFER_CALL = $E461

;; The default REMV: removes the next character from a buffer, or only examines it.
;;
;; When an output buffer becomes empty, event 0 is raised.
;; In: X = the buffer, overflow = set to examine only
;; Out:
;;   carry = set when the buffer is empty
;;   A = the character
;;   Y = the character, or when examining, its offset
;; Keeps: X
;; Uses: OS_SCRATCH
REMV_DEFAULT = $E464

REMV_DEFAULT_ADVANCE = $E47E

REMV_DEFAULT_REMOVED = $E48F

REMV_DEFAULT_DONE = $E491

;; OSEVEN: raises an event, calling EVNTV when the event is enabled.
;;
;; The event handler is called with interrupts disabled, the event number in A and the caller's A in Y.
;; In: Y = the event, A = a value for the handler
;; Out: carry = clear when the event was enabled and the handler called
;; Keeps: A, X
;; Uses: Y, OS_SCRATCH
;; See: <EVENT_ENABLE>, <EVNTV>
OSEVEN_HANDLER = $E494

;; Raises event 2, a character entering the input buffer, and puts the character into the buffer.
;; In: Y = the character, X = the buffer
;; Out: carry = set when the buffer was full
;; Uses: A, Y
INSERT_WITH_EVENT = $E4A8

;; OSBYTE &8A: puts a character into a buffer, through INSV.
;; In: Y = the character, X = the buffer
;; Out: carry = set when the buffer was full
;; Uses: A, Y
INSERT_Y_INTO_BUFFER = $E4AF

;; Puts a character into a buffer, through INSV.
;; In: A = the character, X = the buffer
;; Out: carry = set when the buffer was full
;; Uses: Y
INSERT_INTO_BUFFER = $E4B0

;; The default INSV: puts a character into a buffer.
;;
;; When an input buffer is full, event 1 is raised.
;; In: A = the character, X = the buffer
;; Out: carry = set when the buffer was full
;; Keeps: A, X
;; Uses: Y, OS_SCRATCH
;; Entry:
;;   INSV_DEFAULT_DISCARD = pulls A and returns as below; the exit of <OSEVEN_HANDLER> for a disabled event
;;   INSV_DEFAULT_FAIL = pulls the flags and returns carry set; the exit of <REMV_DEFAULT> for an empty buffer
INSV_DEFAULT = $E4B3

INSV_DEFAULT_CHECK_ROOM = $E4BF

INSV_DEFAULT_FULL = $E4D4

INSV_DEFAULT_DISCARD = $E4DF

INSV_DEFAULT_FAIL = $E4E0

;; Checks whether a character is a letter, a capital or a small one.
;; In: A = the character
;; Out: carry = clear for a letter
;; Keeps: A, X, Y
CHECK_LETTER = $E4E3

CHECK_LETTER_NOT = $E4EE

CHECK_LETTER_DONE = $E4EF

;; Puts a key into the keyboard buffer, checking for ESCAPE.
;; In: Y = the character
;; Out: carry = set when the buffer was full
;; Uses: A, X, Y
INSERT_KEY = $E4F1

;; OSBYTE &99: puts a character into an input buffer, checking for ESCAPE.
;;
;; RS-423 input is checked only when <RS423_MODE> is zero, so that RS-423 input is taken as keyboard input; a
;; character that is not ESCAPE raises event 2 first. When the character is ESCAPE and ESCAPE is enabled, it is not
;; put in the buffer: event 6 is raised, and when that event is disabled the escape flag is set. When ESCAPE is
;; disabled by *FX 200, the character is thrown away.
;; In: X = the buffer, 0 or 1, Y = the character
;; Out: carry = set when the buffer was full
;; Uses: A, Y
;; See: <INSERT_WITH_EVENT>, <SET_ESCAPE>
INSERT_INPUT_CHARACTER = $E4F3

INSERT_INPUT_CHARACTER_DONE = $E513

;; Part of <READ_INPUT>: a cursor key or COPY while the cursor keys do not edit.
;;
;; With *FX 4,1 the key's code, &87-&8B, is returned; with *FX 4,2 the keys are soft keys 11-15, taken as the codes
;; &8B-&8F by READ_INPUT_FUNCTION_CODE.
;; Entry: READ_INPUT_FUNCTION_CODE = interprets a code &80-&FF from the input buffer, kept on the stack, by
;;   <INPUT_INTERPRETATION> or <FUNCTION_KEY_STATUS>
READ_INPUT_CURSOR_KEY = $E515

READ_INPUT_FUNCTION_CODE = $E519

READ_INPUT_NOTHING_TO_COPY = $E534

READ_INPUT_NEXT = $E539

READ_INPUT_INTERPRET = $E549

READ_INPUT_CODE = $E551

;; Reads the next character of input: from Econet, from a soft key being expanded, or from the input buffer.
;;
;; A character from the input buffer is interpreted: codes &80-&FF are taken as <INPUT_INTERPRETATION> and
;; <FUNCTION_KEY_STATUS> say, which can expand a soft key, and while the cursor keys edit, the cursor keys move the
;; cursor and COPY gives the character under it. RS-423 input that is not keyboard input is not interpreted.
;; In: X = the input buffer, 0 or 1
;; Out: carry = clear when A holds a character, set when the buffer is empty
;; Uses: A, Y
;; Keeps: X
;; See: <GET_SOFT_KEY_LENGTH>, <COPY_CHARACTER>
READ_INPUT = $E577

;; Calls the Econet vector, NETV.
;; In: A = the reason
CALL_NETV = $E57E

READ_INPUT_SOFT_KEY = $E581

READ_INPUT_DONE = $E592

READ_INPUT_RETURN = $E593

READ_INPUT_EXPAND_KEY = $E594

READ_INPUT_COPY = $E5A6

;; The OSBYTE and OSWORD dispatch table: the address of each call's handler, which <BYTEV_DEFAULT> and
;; <WORDV_DEFAULT> jump to.
;;
;; The table is indexed by a call number mapped onto it: OSBYTE &00-&15 take entries 0-&15, OSBYTE &75-&A0 entries
;; &16-&41, every OSBYTE &A6-&FF the one entry at &42 (<READ_WRITE_OS_VARIABLE>), OSWORD &E0-&FF the entry at &43
;; (<JUMP_USERV>), and OSWORD &00-&0D entries &44-&51. The names are the Advanced User Guide's.
;; See: <BYTEV_DEFAULT>, <WORDV_DEFAULT>, <DISPATCH_OS_CALL>
OSBYTE_ROUTINES = $E5B3

;; The dispatch table's entries for OSBYTE &75-&A0, part of <OSBYTE_ROUTINES>.
HIGH_OSBYTE_ROUTINES = $E5DF

;; The dispatch table's entry for every OSBYTE &A6-&FF, part of <OSBYTE_ROUTINES>.
VARIABLE_OSBYTE_ROUTINE = $E637

;; The dispatch table's entry for every OSWORD &E0-&FF, part of <OSBYTE_ROUTINES>.
USER_OSWORD_ROUTINE = $E639

;; The dispatch table's entries for OSWORD &00-&0D, part of <OSBYTE_ROUTINES>.
OSWORD_ROUTINES = $E63B

;; OSBYTE &88: performs *CODE, calling USERV with A = 0.
;;
;; The user's routine gets the call's X and Y.
;; In: X, Y = the parameters for the user's routine
;; Out: A, X, Y = as the user's routine returns them
;; Entry: JUMP_USERV = jumps through USERV with A unchanged, for OSWORD &E0-&FF
;; See: <USERV>
CALL_USER_CODE = $E657

JUMP_USERV = $E659

;; OSBYTE &7E: acknowledges an escape, clearing the escape flag.
;;
;; When an escape is pending and <ESCAPE_EFFECTS> is zero, the acknowledgement also has its side effects: it resets
;; the paged mode line count, closes any *EXEC file and flushes every buffer, with interrupts enabled. The routine
;; then falls into <CLEAR_ESCAPE>.
;; Out: X = &FF when an escape was pending, otherwise 0
;; Uses: A, Y (when the buffers are flushed)
ACKNOWLEDGE_ESCAPE = $E65C

ACKNOWLEDGE_ESCAPE_1 = $E671

;; OSBYTE &7C: clears the escape flag, then falls into <SET_ESCAPE> to tell the Tube.
CLEAR_ESCAPE = $E673

;; OSBYTE &7D: sets the escape flag, or with carry clear clears it, and passes the escape across the Tube when one is
;; fitted.
;;
;; OSBYTE &7D arrives with carry set, as every OSBYTE does.
;; In: carry = the new escape state: set for an escape
;; See: <TUBE_ESCAPE>
SET_ESCAPE = $E674

SET_ESCAPE_TUBE = $E67C

;; OSBYTE &89: performs *MOTOR, turning the cassette motor on or off.
;;
;; It sets bit 7 of the serial ULA's control register and its copy, then joins <WRITE_SERIAL_ULA>.
;; In: X = 0 to turn the motor off, 1 to turn it on
;; Out: X/Y = the serial ULA's previous setting
;; Uses: A
SET_CASSETTE_MOTOR = $E67F

;; OSBYTE &08: sets the RS-423 transmit baud rate.
;;
;; It loads the mask for the transmit bits exclusive-ORed with &3F, the form <SET_RECEIVE_BAUD> expects in A, and
;; falls into it.
;; In: X = the rate: 1 for 75 baud up to 8 for 19200, or 0 for the default of 9600
;; Out: X/Y = the serial ULA's previous setting
;; Uses: A, OS_SCRATCH
SET_TRANSMIT_BAUD = $E689

;; OSBYTE &07: sets the RS-423 receive baud rate.
;;
;; OSBYTE 7's own number, exclusive-ORed with &3F, gives the receive bits' mask, &38, and the &38 that
;; <SET_TRANSMIT_BAUD> loads gives the transmit bits', &07. The new bits come from <SERIAL_ULA_RATES>. Bit 6, which
;; selects RS-423, is set unless <CASSETTE_RS423_SELECT> says the cassette has the serial ULA. A rate of 9 or more
;; changes nothing.
;; In: A = 7, X = the rate: 1 for 75 baud up to 8 for 19200, or 0 for the default of 9600
;; Out: X/Y = the serial ULA's previous setting
;; Uses: A, OS_SCRATCH
SET_RECEIVE_BAUD = $E68B

;; Writes the serial ULA's control register and its copy.
;; In: A = the new setting, Y = a value to return in X
;; Out: X = Y
;; Entry: RETURN_Y_IN_X = only copies Y to X, RETURN_A_IN_X = only copies A to X
;; Keeps: Y
WRITE_SERIAL_ULA = $E6A7

RETURN_Y_IN_X = $E6AD

RETURN_A_IN_X = $E6AE

;; OSBYTE &09: sets the duration of the flashing colours' mark state, the first named colours, in fiftieths of a
;; second.
;;
;; OSBYTE calls &00-&15 arrive with Y = 0, so this one writes the second period, <SPACE_PERIOD> at &0253, which the
;; vertical sync interrupt loads when it changes the video ULA's flash bit to 0. It then joins
;; <SET_FLASH_SPACE_DURATION> with carry clear.
;; In: X = the duration, or 0 for ever, Y = 0
;; Out: X/Y = the previous duration
;; Uses: A
SET_FLASH_MARK_DURATION = $E6B0

;; OSBYTE &0A: sets the duration of the flashing colours' space state, the second named colours, in fiftieths of a
;; second.
;;
;; It writes <MARK_PERIOD> at &0252 (Y = 0), which the vertical sync interrupt loads when it changes the video ULA's
;; flash bit to 1. When flashing has stopped, with <FLASH_COUNTER> at zero, it restarts it from this state: the
;; count becomes the new duration and the flash bit becomes carry, set for OSBYTE &0A and clear for OSBYTE 9.
;; In: X = the duration, or 0 for ever, Y = the period's offset from MARK_PERIOD, carry = the state it sets
;; Out: X/Y = the previous duration
;; Uses: A
;; See: <MARK_PERIOD>, <SPACE_PERIOD>, <FLASH_COUNTER>
SET_FLASH_SPACE_DURATION = $E6B2

SET_FLASH_SPACE_DURATION_1 = $E6D1

;; OSBYTE &02: selects the input stream, the keyboard or RS-423, and whether RS-423 may receive.
;;
;; Bit 7 of the 6850's control register enables its receive interrupt. When that changes, reading the data register
;; discards any byte already received.
;; In: X = 0 for the keyboard with RS-423 disabled, 1 for RS-423, or 2 for the keyboard with RS-423 enabled
;; Out: X = the previous input source
;; Uses: A, Y
;; See: <INPUT_SOURCE>, <ACIA_CONTROL_COPY>
SELECT_INPUT_STREAM = $E6D3

SELECT_INPUT_STREAM_1 = $E6F1

;; OSBYTE &0D: disables an event.
;;
;; OSBYTE &00-&15 arrive with Y = 0, which is the disabled state; the routine joins <ENABLE_EVENT> with it.
;; In: X = the event number, Y = 0
;; Out: X/Y = the event's previous state, 0 when disabled
;; Uses: A
DISABLE_EVENT = $E6F9

;; OSBYTE &0E: enables an event, by storing its own OSBYTE number, which is nonzero.
;; In: A = the new state, nonzero to enable, X = the event number
;; Out: X/Y = the event's previous state, 0 when disabled; for an event number of 10 or more, X = A
;; Uses: A
;; See: <EVENT_ENABLE>
ENABLE_EVENT = $E6FA

;; OSBYTE &10: selects how many ADC channels are converted, and starts converting the highest.
;;
;; A nonzero X starts a conversion through <START_ADC_CONVERSION> with Y = 0, which also clears <ADC_LAST_CHANNEL>. X =
;; 0 stops the conversions.
;; In: X = the highest channel to convert, 1-4, or 0 for none, Y = 0, zero = set when X is 0
;; Out: X = the previous highest channel
;; Uses: A, Y
;; See: <ADC_MAX_CHANNEL>
SELECT_ADC_CHANNELS = $E706

SELECT_ADC_CHANNELS_1 = $E70B

;; OSBYTE &81: reads a key within a time limit, or with a negative Y tests a key or the keyboard.
;;
;; With Y positive it reads a character through OSRDCH's time-limited entry, <READ_KEY_TIMED>, with interrupts enabled.
;; With Y negative, X is the negative INKEY number: exclusive-ORing it with &7F gives the key number exclusive-ORed with
;; &80 that KEYV's scan (as OSBYTE &79, with the OSBYTE's carry set) takes.
;; In: X, Y = the time limit in centiseconds, low byte first, or Y = &FF and X = the negative INKEY number
;; Out: X = the character when one is read (on an escape or a timeout, the time limit's low byte), Y = 0 for a
;;   character, &1B for an escape or &FF for a timeout; for a key test, X/Y = &FF when the key is pressed, otherwise 0
;; Uses: A
;; See: <READ_HIGH_ORDER_ADDRESS>
READ_KEY_WITH_TIME_LIMIT = $E713

READ_KEY_WITH_TIME_LIMIT_1 = $E71F

READ_KEY_WITH_TIME_LIMIT_SCAN = $E721

;; OSBYTE &82: reads the machine high order address, &FFFF in the I/O processor.
;;
;; Other routines use it to return &FFFF or 0 by carry: OSBYTE calls arrive with carry set.
;; In: carry = set for &FFFF, clear for 0
;; Out: X/Y = &FF, or 0
;; Keeps: A
READ_HIGH_ORDER_ADDRESS = $E729

READ_HIGH_ORDER_ADDRESS_1 = $E731

;; OSBYTE &80 for a buffer: counts the characters in an input buffer or the spaces left in an output buffer.
;; In: X = &FF minus the buffer number: &FF for the keyboard buffer down to &F7 for the speech buffer
;; Out: X/Y = the count, low byte first
;; Uses: A
;; See: <READ_ADC_OR_BUFFER>, <CNPV>
READ_BUFFER_STATUS = $E732

;; Counts a buffer's characters or spaces through CNPV.
;; In: X = the buffer number, carry = clear to count the characters, set to count the spaces
;; Out: X/Y = the count, low byte first
;; Uses: A
;; See: <CNPV>, <PURGE_BUFFER>
COUNT_BUFFER = $E738

;; Purges a buffer through CNPV.
;; In: X = the buffer number
;; Entry: CALL_CNPV = jumps through CNPV with overflow as the caller set it
;; See: <CNPV>, <COUNT_BUFFER>
PURGE_BUFFER = $E73B

CALL_CNPV = $E73E

;; Says whether the RS-423 input buffer has room above the handshake level, so RTS can let more in.
;; Out: carry = set when the free space is at least <RS423_HANDSHAKE>
;; Uses: A, X, Y
CHECK_RS423_INPUT_ROOM = $E741

CHECK_RS423_INPUT_ROOM_DONE = $E74E

;; OSBYTE &80: reads an ADC channel's last conversion, the fire buttons, or a buffer's status.
;;
;; X = 5-&7F returns &FFFF through <READ_HIGH_ORDER_ADDRESS>.
;; In: X = 1-4 for a channel, 0 for the fire buttons, or negative for a buffer (<READ_BUFFER_STATUS>), zero = set
;;   when X is 0, negative = set when X is negative
;; Out: X/Y = the channel's 16-bit value, low byte first; or for X = 0, X = the fire buttons in bits 0-1 and
;;   Y = the channel last converted, or 0
;; Uses: A
READ_ADC_OR_BUFFER = $E74F

;; OSBYTE &80 with X = 0: reads the joystick fire buttons and the ADC channel last converted, which it clears.
;; In: X = 0
;; Out: X = the fire buttons, bits 0 and 1 set while pressed, Y = the channel last converted, or 0
;; Uses: A
READ_FIRE_BUTTONS = $E75F

;; The default OSBYTE handler, which BYTEV points to: finds the call in <OSBYTE_ROUTINES> and runs it.
;;
;; OSBYTE &00-&15 take Y = 0 whatever the caller passed, so their handlers can use OS_Y as the mask that leaves an
;; OS variable's old value out. OSBYTE &16-&74 and &A1-&A5 are unrecognised, and are offered to the paged ROMs.
;;
;; Every handler is entered with A = the OSBYTE number, X and Y = the call's (also in OS_X and OS_Y), carry set,
;; overflow clear (unless bit 6 of <ECONET_OS_INTERCEPT> is set) and zero and negative set from X, interrupts
;; disabled. It returns X and Y to the caller with carry, and the caller's A comes back unchanged.
;; In: A = the OSBYTE number, X, Y = its parameters
;; Out: X/Y = its results, carry = as the handler returns it, overflow = set for a call nothing recognized
;; Keeps: A
;; See: <WORDV_DEFAULT>, <OSBYTE_ROUTINES>, <DISPATCH_OS_CALL>
BYTEV_DEFAULT = $E772

;; Indexes the dispatch table's OS variable entry (carry clear) or its USERV entry (carry set), then dispatches.
;;
;; The entry that follows OSBYTE &A0's is number &A1 less the offset BYTEV_DEFAULT_HIGH subtracts.
;; In: carry = clear for OSBYTE &A6-&FF, set for OSWORD &E0-&FF, X = the unrecognised call's service number, Y = the
;;   call's Y
BYTEV_DEFAULT_VARIABLE = $E78A

;; Indexes the dispatch table for OSBYTE &75-&A0, then dispatches.
;; In: A = the OSBYTE number, X = the unrecognised call's service number, Y = the call's Y
BYTEV_DEFAULT_HIGH = $E78E

;; Doubles a dispatch table index into an offset, then dispatches an OSBYTE.
;; In: A = the index, X = the unrecognised call's service number, Y = the call's Y
BYTEV_DEFAULT_INDEX = $E791

;; Runs an OSBYTE or OSWORD handler from <OSBYTE_ROUTINES>, after letting Econet intercept it.
;;
;; When bit 7 of <ECONET_OS_INTERCEPT> is set, NETV is called first with A = 7 or 8, the same number as the service
;; call; when it returns with overflow set the call is not made. An OSBYTE handler gets A = the OSBYTE number and Y
;; the call's Y; an OSWORD handler gets A = the first byte of the parameter block and Y = 0. Both get X = OS_X and
;; carry set. The exit, <OS_CALL_EXIT>, returns the handler's carry in the caller's flags.
;; In: A = the entry's offset in OSBYTE_ROUTINES, X = 7 for an OSBYTE or 8 for an OSWORD, Y = the call's Y,
;;   carry = set for an OSBYTE, clear for an OSWORD; the stack holds the caller's A and flags
;; Out: X/Y = the handler's results, carry = the handler's carry
;; Keeps: A
;; Entry: OS_CALL_EXIT = returns to the caller with carry and X and Y as they are
;; See: <BYTEV_DEFAULT>, <WORDV_DEFAULT>, <NETV>
DISPATCH_OS_CALL = $E793

DISPATCH_OS_CALL_1 = $E7A2

DISPATCH_OS_CALL_2 = $E7B6

OS_CALL_EXIT = $E7BC

;; Indexes the dispatch table for OSBYTE &00-&15, giving them Y = 0, or treats OSBYTE &16-&74 as unrecognised.
;; In: A = the OSBYTE number, X = 7
BYTEV_DEFAULT_LOW = $E7C2

;; Offers an unrecognised OSBYTE or OSWORD to the paged ROMs, as service call 7 or 8.
;;
;; When a ROM claims it, the call returns with the ROM's X from OS_X and its Y. Otherwise it returns with overflow
;; set. <OFFER_OS_CALL_TO_ROMS> is where a handler that turns its call down jumps, with its return address on the
;; stack: the two PHPs here stand in for that address, so both paths pull two bytes.
;; In: X = 7 for an OSBYTE or 8 for an OSWORD; the stack holds the caller's A and flags
;; Out: overflow = set when no ROM claimed the call, X, Y = a claiming ROM's results
;; Keeps: A
;; Entry: OFFER_OS_CALL_TO_ROMS = from a handler, dropping its return address
;; See: <ISSUE_SERVICE_CALL>
UNRECOGNISED_OS_CALL = $E7C8

OFFER_OS_CALL_TO_ROMS = $E7CA

UNRECOGNISED_OS_CALL_UNCLAIMED = $E7D6

;; Says whether the cassette filing system should print its messages.
;;
;; It keeps quiet while <CASSETTE_CRITICAL> is set, talks while cataloguing, and otherwise follows the message bit
;; of the current options, which the cassette code keeps in the high nibble of &BB (FS_SCRATCH+11).
;; Out: A = 0 and zero = set to keep quiet; otherwise A = &08 when cataloguing, or the options' message bit (&80)
CHECK_CFS_MESSAGES = $E7DC

CHECK_CFS_MESSAGES_DONE = $E7EA

;; The default OSWORD handler, which WORDV points to: finds the call in <OSBYTE_ROUTINES> and runs it.
;;
;; OSWORD &E0-&FF go to USERV with the registers unchanged; &0E-&DF are offered to the paged ROMs as service call 8.
;; Each handler is entered with A = the parameter block's first byte, X = OS_X, Y = 0, carry set and the block's
;; address in OS_X and OS_Y. The OSWORD number is in OS_A.
;; In: A = the OSWORD number, X, Y = the parameter block's address, low byte first
;; Out: carry = as the handler returns it, overflow = set for a call nothing recognized
;; Keeps: A
;; See: <BYTEV_DEFAULT>, <OSBYTE_ROUTINES>, <DISPATCH_OS_CALL>
WORDV_DEFAULT = $E7EB

;; OSWORD &05: reads a byte of the I/O processor's memory.
;; In: OS_X/OS_Y = the parameter block: the address in its first two bytes, the byte returned in its fifth
;; Out: A = the byte
;; Uses: X, Y, OS_SCRATCH
READ_IO_MEMORY = $E803

;; OSWORD &06: writes a byte of the I/O processor's memory.
;; In: OS_X/OS_Y = the parameter block: the address in its first two bytes, the byte to write in its fifth
;; Out: A = 0
;; Uses: X, Y, OS_SCRATCH
;; Entry: RETURN_A_ZERO = only returns A = 0
WRITE_IO_MEMORY = $E80B

RETURN_A_ZERO = $E812

;; Takes OSWORD 5 or 6's address from its parameter block into OS_SCRATCH.
;;
;; It returns X = 1 so the caller can reach the address as (OS_SCRATCH-1,X) while Y indexes the block.
;; In: A = the address's low byte, the block's first byte, Y = 0
;; Out: OS_SCRATCH = the address, Y = 4, the data byte's offset in the block, X = 1
;; Uses: A
;; Entry: GET_IO_ADDRESS_1 = only sets X to 1
GET_IO_ADDRESS = $E815

GET_IO_ADDRESS_1 = $E81E

;; OSBYTE &00: identifies the operating system version: X = 1 for OS 1.20, or with X = 0 the error "OS 1.20".
;; In: X = 0 for the error, otherwise the version number is returned, zero = set when X is 0
;; Out: X = 1
IDENTIFY_OS_VERSION = $E821

;; OSWORD &07: performs a SOUND command, queueing a note on a sound channel, or passes a speech command on.
;;
;; The parameter block holds the channel, amplitude, pitch and duration, two bytes each. A channel of &FFxx sends a
;; command to the speech system (<SPEECH_COMMAND>); one of &2000 or more is offered to the paged ROMs as an
;; unrecognised OSWORD. Otherwise the channel is &HSFN: N the channel, F nonzero to flush it first, S the
;; synchronization count and H nonzero to hold. Each note takes three bytes of the channel's buffer: the first
;; packs the sync count in bits 0-1, the hold bit in bit 2 and (amplitude - 1) * 8 above them, which is an envelope's
;; number less one in bits 3-6 or, with bit 7 set, a volume of -15 to 0 plus 15; then the pitch and the duration.
;; It waits while the buffer is full, unless an escape is pending.
;; In: OS_X/OS_Y = the parameter block, A = the channel's low byte, Y = 0
;; Uses: A, X, Y, OS_SCRATCH
;; See: <SOUND_BELL>, <READ_SOUND_PARAMETER>, <INSERT_OR_WAIT>
SOUND_COMMAND = $E82D

SOUND_COMMAND_1 = $E848

;; Abandons a SOUND or speech command whose buffer stayed full until an escape, dropping what it had stacked, and
;; returns through <READ_VDU_STATUS>.
SOUND_COMMAND_ABANDON = $E869

;; OSBYTE &75: reads the VDU status byte.
;; Out: X = <VDU_STATUS>
READ_VDU_STATUS = $E86C

;; Sounds the bell, for VDU 7: queues a note from the bell's OS variables.
;;
;; <BELL_AMPLITUDE> is kept in the form of a note's first byte, so it is queued as it is.
;; Uses: A, X, Y
;; See: <BELL_CHANNEL>, <BELL_AMPLITUDE>, <BELL_PITCH>, <BELL_DURATION>, <SOUND_COMMAND>
SOUND_BELL = $E86F

;; Marks a sound channel active, then queues the note's pitch and duration from the stack.
;; In: X = the channel's buffer, 4-7; the stack holds the pitch, then the duration, then the flags to restore
QUEUE_NOTE_REST = $E887

;; OSWORD &07 with a channel of &FFxx: queues a three-byte speech command, the channel's low byte then the
;; amplitude's high and low bytes, in the speech buffer.
;; In: OS_X/OS_Y = the parameter block, Y = 1
;; Uses: A, X, Y
SPEECH_COMMAND = $E88D

;; Queues two bytes from the stack in buffer X, then restores the flags under them.
;; In: X = the buffer; the stack holds the two bytes, then the flags
;; Uses: A, Y
QUEUE_LAST_TWO_BYTES = $E8A4

;; OSWORD &08: defines an ENVELOPE.
;;
;; Envelope n takes the sixteen bytes at <ENVELOPES> + (n - 1) * 16: the parameter block's thirteen parameters,
;; then three zeros. Envelopes 5-16 lie in the output buffer's space.
;; In: A = the envelope number, 1-16, the block's first byte, carry = set; OS_X/OS_Y = the parameter block
;; Uses: A, X, Y
DEFINE_ENVELOPE = $E8AE

DEFINE_ENVELOPE_LOOP = $E8BB

DEFINE_ENVELOPE_STORE = $E8C1

;; Reads a byte of a SOUND command's channel number.
;; In: Y = the byte's offset in the parameter block
;; Out: A = its bits 0-1, carry = set when its high nibble is nonzero, Y = Y + 1
READ_SOUND_PARAMETER = $E8C9

;; OSWORD &03: reads the interval timer into the parameter block, low byte first.
;; In: OS_X/OS_Y = the parameter block
;; Uses: A, X, Y
;; See: <INTERVAL_TIMER>
READ_INTERVAL_TIMER = $E8D1

;; OSWORD &01: reads the system clock into the parameter block, low byte first.
;; In: OS_X/OS_Y = the parameter block
;; Uses: A, X, Y
;; See: <CLOCK_A>, <TIMER_SWITCH>
READ_SYSTEM_CLOCK = $E8D5

;; Copies five bytes, stored high byte first, into the parameter block low byte first.
;;
;; The offsets count from five bytes before CLOCK_A, so 5 is <CLOCK_A>, 10 <CLOCK_B> and 15 <INTERVAL_TIMER>.
;; In: X = the offset, OS_X/OS_Y = the parameter block
;; Uses: A, X, Y
;; Entry: READ_CLOCK_COPY_DONE = only returns
READ_CLOCK_COPY = $E8D8

READ_CLOCK_COPY_LOOP = $E8DA

READ_CLOCK_COPY_DONE = $E8E3

;; OSWORD &04: writes the interval timer from the parameter block, low byte first.
;; In: OS_X/OS_Y = the parameter block, carry = set
;; Uses: A, X, Y
WRITE_INTERVAL_TIMER = $E8E4

;; OSWORD &02: writes the system clock from the parameter block, low byte first.
;;
;; It writes the copy that is not current, then makes it current, so the interrupt never updates a half-written
;; clock.
;; In: OS_X/OS_Y = the parameter block
;; Uses: A, X, Y
;; See: <CLOCK_A>, <TIMER_SWITCH>
WRITE_SYSTEM_CLOCK = $E8E8

;; Copies five bytes from the parameter block, low byte first, into a clock stored high byte first.
;; In: A = the offset, as <READ_CLOCK_COPY> takes it, carry = clear to make it the current clock
;; Uses: A, X, Y
WRITE_CLOCK_COPY = $E8EE

WRITE_CLOCK_COPY_LOOP = $E8F2

;; OSWORD &00: reads a line from the current input stream into memory.
;;
;; Characters are echoed through OSWRCH. DELETE removes the last character and CTRL-U the whole line; RETURN or an
;; escape ends it. A character outside the block's range is echoed but not kept, and once the line is full only
;; RETURN is kept: anything else gets a bell. While the VDU driver is collecting a control code's parameters,
;; characters are echoed without being kept. On RETURN the routine prints a new line and tells NETV (code &0D).
;; In: OS_X/OS_Y = the parameter block: the buffer's address, the maximum length, then the lowest and highest
;;   characters to keep
;; Out: Y = the line's length, not counting its RETURN, carry = set when an escape ended it
;; Uses: A, X
;; See: <INPUT_BUFFER_POINTER>, <LINE_INPUT_WORK>
READ_LINE = $E902

READ_LINE_PARAMETERS = $E904

READ_LINE_BELL = $E91D

READ_LINE_REJECT = $E91F

READ_LINE_ACCEPT = $E920

READ_LINE_ECHO = $E921

READ_LINE_NEXT = $E924

READ_LINE_CHARACTER = $E937

READ_LINE_NOT_DELETE = $E942

READ_LINE_ERASE = $E94B

READ_LINE_STORE = $E953

READ_LINE_END = $E96C

READ_LINE_EXIT = $E972

;; OSBYTE &05: selects the printer type, once the printer buffer has emptied.
;;
;; It waits, with interrupts let in between checks, until the printer buffer is empty, giving up if an escape is
;; pending. It then tells the user print routine (UPTV, A = 5) and writes <PRINTER_DESTINATION> through
;; <WRITE_OS_VARIABLE_F0>.
;; In: A = 5, X = the printer type
;; Out: X = the previous printer type, Y = <PRINTER_IGNORE>, once the type is changed; given up for an escape, X
;;   and Y are as they came in
;; Uses: A
;; See: <UPTV>, <CALL_PRINTER_DRIVER_FOR>
SELECT_PRINTER_TYPE = $E976

;; OSBYTE &01 and &06: write the OS variable that OSBYTE &F0 + A reads, <USER_FLAG> or <PRINTER_IGNORE>.
;; In: A = the OSBYTE number, X = the new value, OS_Y = 0
;; Out: X = the previous value, Y = the next variable's value
WRITE_OS_VARIABLE_F0 = $E988

;; OSBYTE &0C: sets the keyboard auto-repeat period, or with X = 0 resets the period and the delay to their
;; defaults, 8 and 50 centiseconds.
;;
;; It then joins <SET_AUTO_REPEAT_DELAY>, whose arithmetic turns &0C into &C5, <AUTO_REPEAT_PERIOD>'s OSBYTE.
;; In: A = &0C, X = the period in centiseconds, zero = set when X is 0, carry = set, OS_Y = 0
;; Out: X = the previous period, Y = the next variable's value
SET_AUTO_REPEAT_PERIOD = $E98C

;; OSBYTE &0B: sets the keyboard auto-repeat delay, writing <AUTO_REPEAT_DELAY>, the variable OSBYTE &C4 reads.
;;
;; With carry set, adding &CF and then &E9 adds &B9, taking &0B to &C4 and &0C to &C5.
;; In: A = &0B or &0C, X = the delay in centiseconds, carry = set, OS_Y = 0
;; Out: X = the previous value, Y = the next variable's value
SET_AUTO_REPEAT_DELAY = $E995

;; OSBYTE &03 and &04: write the OS variable that OSBYTE &E9 + A reads, <WRCH_DESTINATION> or <CURSOR_EDITING>.
;; In: A = the OSBYTE number, X = the new value, OS_Y = 0
;; Out: X = the previous value, Y = the next variable's value
WRITE_OS_VARIABLE_E9 = $E997

;; Writes an OS variable: new = (old AND OS_Y) EOR X.
;; In: A = the OSBYTE number that reads the variable, &A6-&FF, X = the value to exclusive-OR, OS_Y = the mask
;; Out: X = the previous value, Y = the next variable's value
SET_OS_VARIABLE = $E99A

;; OSBYTE &A6-&FF: read and write an OS variable: new = (old AND Y) EOR X.
;; In: A = the OSBYTE number, OS_X = X, OS_Y = Y
;; Out: X = the previous value, Y = the next variable's value
;; Entry: READ_WRITE_OS_VARIABLE_DONE = only returns
;; See: <OS_VARIABLES>
READ_WRITE_OS_VARIABLE = $E99C

READ_WRITE_OS_VARIABLE_DONE = $E9AC

;; The serial ULA's settings for the baud rates OSBYTE 7 and 8 take, and a flag for each buffer.
;;
;; The table is indexed by the rate number, 0 (the default, 9600 baud) and 1-8 (75 to 19200 baud): bits 0-2 and
;; 3-5 hold the rate in the serial ULA's transmit and receive fields, and <SET_RECEIVE_BAUD> takes the field it
;; needs. Indexed by buffer number instead, bit 7 marks the four sound channels' buffers, 4-7, which
;; <FLUSH_BUFFER_LEAVE_CHANNEL> treats specially when it flushes one. Bit 6 is set in every entry.
;; See: <SERIAL_ULA>
SERIAL_ULA_RATES = $E9AD

;; OSBYTE &13: waits for the next vertical sync, then falls into <READ_VDU_VARIABLE>.
;;
;; The vertical sync interrupt decrements <CFS_TIMEOUT>, so the routine waits, letting interrupts in, until it
;; changes.
;; In: X = a VDU variable's offset, for the fall into READ_VDU_VARIABLE
;; Uses: A, X, Y
WAIT_FOR_VSYNC = $E9B6

WAIT_FOR_VSYNC_LOOP = $E9B9

;; OSBYTE &A0: reads a VDU variable and the one after it.
;;
;; The VDU variables start at &0300, with <GRAPHICS_WINDOW>.
;; In: X = the variable's offset from &0300
;; Out: X = the variable, Y = the next byte
;; Uses: A
READ_VDU_VARIABLE = $E9C0

;; OSBYTE &12: resets the soft keys, so every key's string is empty.
;;
;; Each key's start offset, and the free space pointer after them, becomes &10, the start of the strings. The
;; buffer is marked inconsistent while it is being changed.
;; Out: X = 0
;; Uses: A
;; See: <SOFT_KEYS>, <SOFT_KEY_CONSISTENCY>
RESET_SOFT_KEYS = $E9C8

RESET_SOFT_KEYS_LOOP = $E9CF

;; OSBYTE &76: reflects the keyboard status in the keyboard LEDs, and tests CTRL and SHIFT.
;;
;; With carry set, as OSBYTE calls arrive, it first lights both LEDs (<LIGHT_KEYBOARD_LEDS>). Unless an escape is
;; pending, it then calls KEYV to test SHIFT and CTRL, which sets the LEDs from <KEYBOARD_STATUS> and returns its
;; flags in A, so rotating A gives CTRL in carry and SHIFT in negative.
;; In: carry = set to light both LEDs first
;; Out: carry = set when CTRL is pressed, negative = set when SHIFT is pressed; with an escape pending, carry clear
;;   and negative set
;; Uses: A, X, Y
;; See: <KEYV>
REFLECT_KEYBOARD_STATUS = $E9D9

REFLECT_KEYBOARD_STATUS_DONE = $E9E7

;; With carry set, lights the CAPS LOCK and SHIFT LOCK LEDs, by writing 0 to the addressable latch's bits 7 and 6;
;; then tests for an escape.
;; In: carry = set to light the LEDs
;; Out: negative = set when an escape is pending
;; Uses: Y
;; Keeps: A, X
LIGHT_KEYBOARD_LEDS = $E9EA

LIGHT_KEYBOARD_LEDS_ESCAPE = $E9F5

;; Writes the system VIA's port B, setting a bit of the addressable latch, with interrupts disabled.
;; In: A = the latch bit's number in bits 0-2 and its new value in bit 3
;; Keeps: A, X, Y
WRITE_SYSTEM_LATCH = $E9F8

;; OSBYTE &9A: writes the video ULA's control register and its copy.
;;
;; Writing it restarts the flash count from <SPACE_PERIOD>.
;; In: X = the new value
;; Uses: A
;; Keeps: X, Y
;; Entry: SET_VIDEO_ULA_CONTROL = takes the value in A
;; See: <VIDEO_ULA_CONTROL>, <VIDEO_ULA_CONTROL_COPY>
WRITE_VIDEO_ULA_CONTROL = $E9FF

SET_VIDEO_ULA_CONTROL = $EA00

;; OSBYTE &9B: writes to the video ULA's palette register, keeping a copy in <VIDEO_ULA_PALETTE_COPY>.
;;
;; A palette entry is a logical colour in the high nibble and a physical colour in the low. The ULA takes the physical
;; colour's red, green and blue bits inverted, so the value is exclusive-ORed with 7 first, as the Advanced User
;; Guide says. Interrupts are held off so that the copy and the register agree.
;; In: X = the palette entry
;; Uses: A
;; Keeps: X, Y
;; Entry: WRITE_PALETTE_REGISTER_A = writes A instead, for the VDU driver
WRITE_PALETTE_REGISTER = $EA10

WRITE_PALETTE_REGISTER_A = $EA11

;; Starts reading a string that a space ends, as for a file name: GSINIT with carry clear. Falls into
;; <GSINIT_HANDLER>.
GSINIT_SPACE_ENDS = $EA1D

;; GSINIT: skips the spaces before a string in a command line, and starts reading it with <GSREAD_HANDLER>.
;;
;; It notes in <GSREAD_FLAGS> whether the string starts with a quotation mark (bit 7), which it then steps past, and
;; whether a space is part of the string (bit 6, from carry).
;; In: TEXT_POINTER = the text's address, Y = the offset to start at, carry = set when only a carriage return or a
;;   closing quotation mark ends the string, clear when a space does too
;; Out: A = the first character after the spaces, Y = the offset of the string's first character (after any quotation
;;   mark), zero = set when there is no string (A is a carriage return)
;; Uses: GSREAD_FLAGS
;; Keeps: X
;; See: <GSREAD_HANDLER>, <GSINIT>
GSINIT_HANDLER = $EA1E

GSINIT_HANDLER_QUOTED = $EA2A

;; GSREAD: reads the next character of a string that <GSINIT_HANDLER> started.
;;
;; | brings in control codes and other characters: |@ and |A to |Z give 0-26 (|a to |z give the same), |[, |\, |],
;; |^, |_ and |£ give 27-31, and |{, |} and |~ give 27, 29 and 30. |? gives DELETE (127), || gives |, |" gives a
;; quotation mark, and |! sets bit 7 of the character that follows it, which may itself use |. Every other
;; character after | goes through <CTRL_CHARACTER>: one from space to > is left as it is, and one from &80 up is
;; changed as that routine changes the function keys' codes. Inside quotation marks, two quotation marks give one.
;;
;; The string ends at a carriage return, at the closing quotation mark of a quoted string, or at a space when
;; GSINIT was called with carry clear. A carriage return before the closing quotation mark, or any control character
;; in the text, is an error.
;; In: TEXT_POINTER = the text's address, Y = the offset of the next character, GSREAD_FLAGS = as GSINIT left them
;; Out: carry = set at the end of the string, A = the character (at the end, the first character after the spaces
;;   that follow), Y = the offset of the next character, overflow = set when | and a character other than |, " or ?
;;   gave the character
;; Errors: BRK error &FD, "Bad string" (<BAD_STRING>)
;; Uses: GSREAD_TOP_BIT
;; Keeps: X
;; See: <GSREAD>, <CTRL_CHARACTER>
GSREAD_HANDLER = $EA2F

GSREAD_HANDLER_NEXT = $EA31

GSREAD_HANDLER_NOT_CR = $EA3F

GSREAD_HANDLER_NOT_SPACE = $EA4B

GSREAD_HANDLER_END = $EA5A

GSREAD_HANDLER_NOT_QUOTE = $EA5F

GSREAD_HANDLER_ESCAPE = $EA77

GSREAD_HANDLER_DELETE = $EA87

GSREAD_HANDLER_PLAIN = $EA89

GSREAD_HANDLER_RETURN = $EA8A

;; Raises the "Bad string" error, for <GSREAD_HANDLER> and the cassette filing system's file names.
BAD_STRING = $EA8F

;; Applies SHIFT to a character from the keyboard, giving the key's other legend.
;;
;; Letters change case, the digits 1-9 and the symbols :;,-./ give !"#$%&'()*+<=>?, and the symbols [\]^ give {|}~
;; and the other way round. _ and £ (&60) change places. Space, 0, @, DELETE and the control characters are kept,
;; and the function and cursor keys' codes, &80-&8F, gain &10.
;; In: A = the character
;; Out: A = the shifted character
;; Keeps: X, Y
;; Entry: SHIFT_CHARACTER_SWAP = exclusive-ORs A with &20, but exchanges &5F and &60; <CTRL_CHARACTER> uses it for
;;   codes from &80
SHIFT_CHARACTER = $EA9C

SHIFT_CHARACTER_SWAP = $EAAC

SHIFT_CHARACTER_UNDERLINE = $EAB6

SHIFT_CHARACTER_SYMBOL = $EAB8

SHIFT_CHARACTER_FLIP = $EABC

SHIFT_CHARACTER_DONE = $EABE

;; Applies CTRL to a character: @, the letters (either case), [\]^_ and £ give 0-31.
;;
;; DELETE and the characters below @ are kept, {|}~ give 27-30, and the function and cursor keys' codes, &80-&8F,
;; gain &20 through <SHIFT_CHARACTER_SWAP>.
;; In: A = the character
;; Out: A = the control character
;; Keeps: X, Y
CTRL_CHARACTER = $EABF

CTRL_CHARACTER_1 = $EACB

CTRL_CHARACTER_DONE = $EAD1

;; "/!BOOT" and a carriage return, which SHIFT+BREAK runs without a boot ROM
BOOT_COMMAND = $EAD2

;; Calls the BREAK intercept, if <BREAK_INTERCEPT> holds a JMP: reset calls this twice, with carry clear before the
;; start-up message and set after it (OSBYTE &F7-&F9).
;;
;; The intercept may change anything else.
;; In: carry = clear for the first call, set for the second
;; Out: A = nonzero when there is no intercept
;; Uses: A, X, Y (the intercept's)
CALL_BREAK_INTERCEPT = $EAD9

;; OSBYTE &90, *TV: sets the vertical shift and interlace that the next mode change gives the 6845.
;; In: X = the vertical shift in lines, Y = 0 for interlace on or 1 for off (only bit 0 is kept)
;; Out: X = the old vertical shift, Y = the old interlace setting
;; Uses: A
SET_TV = $EAE3

SET_TV_DONE = $EAF3

;; OSBYTE &93: writes a byte to FRED, the 1 MHz bus's page of memory-mapped devices at &FC00.
;; In: X = the offset in the page, Y = the byte
;; Out: A = the byte
;; Keeps: X, Y
WRITE_FRED = $EAF4

;; OSBYTE &95: writes a byte to JIM, the 1 MHz bus's page of paged memory at &FD00.
;; In: X = the offset in the page, Y = the byte
;; Out: A = the byte
;; Keeps: X, Y
WRITE_JIM = $EAF9

;; OSBYTE &97: writes a byte to SHEILA, the BBC's own hardware at &FE00.
;; In: X = the offset in the page, Y = the byte
;; Out: A = the byte
;; Keeps: X, Y
WRITE_SHEILA = $EAFE

;; Silences a sound channel: ends its amplitude envelope and gives it the amplitude of silence. Falls into
;; <SET_AMPLITUDE>.
;; In: X = the channel's buffer number, 4-7
;; Out: Y = 0
;; Uses: A
;; Keeps: X
SILENCE_CHANNEL = $EB03

;; Sets a sound channel's amplitude and gives the sound chip the attenuation for it, or silence while OSBYTE &D2
;; suppresses sound.
;;
;; An amplitude is an envelope level, 0-126, less 63, so that it fits a signed byte and the envelope code can catch
;; it going out of range with the overflow flag: &C0 is silence and &3F the loudest. Each eight steps is one of the
;; chip's sixteen attenuations. Falls into <WRITE_SOUND_CHIP>.
;; In: A = the amplitude, X = the channel's buffer number, 4-7
;; Out: Y = 0
;; Uses: A
;; Keeps: X
SET_AMPLITUDE = $EB0A

SET_AMPLITUDE_1 = $EB14

;; Writes a byte to the SN76489 sound chip over the slow data bus.
;;
;; The byte goes out on the system VIA's port A; then latch bit 0, the chip's write enable, is held low for a few
;; microseconds (the chip needs 8) and raised again. Interrupts are off meanwhile, since the interrupt code uses the
;; same port.
;; In: A = the byte, a register's latch byte (bit 7 set) or a frequency's high bits (bit 7 clear)
;; Out: Y = 0
;; Keeps: A, X
;; Entry: WRITE_SOUND_CHIP_PUSHED = for a caller that has pushed the flags this should return with
WRITE_SOUND_CHIP = $EB21

WRITE_SOUND_CHIP_PUSHED = $EB22

WRITE_SOUND_CHIP_WAIT = $EB31

WRITE_SOUND_CHIP_DELAY = $EB3B

;; The sound chip's register bits for each sound channel, indexed by the channel's buffer number less 4: a latch
;; byte's bit 7 and the chip channel in bits 6-5. Sound channel 0 is the noise generator, and channels 1-3 are the
;; chip's tone generators 2, 1 and 0.
;; See: <SET_AMPLITUDE>, <SET_PITCH>
CHANNEL_REGISTER_BITS = $EB40

;; Goes on to <PROCESS_SOUND>'s next channel, for its branches that cannot reach <PROCESS_SOUND_NEXT>.
NEXT_SOUND_CHANNEL = $EB44

;; Runs the sound system for a centisecond, from the 100 Hz interrupt: counts down each active channel's note,
;; starting the next when it ends, and steps the envelopes.
;;
;; The interrupt code calls this with interrupts enabled, using <SOUND_SEMAPHORE> to keep it from running twice at
;; once. Channels are taken from 3 down to 0, as buffers 7 down to 4. For each active one:
;;
;; - A note's duration counts down in twentieths of a second, <SOUND_TICKS> calls each. When it ends, or the buffer
;;   has been flushed, <NEXT_NOTE> moves the envelope to release and starts the next note when it may.
;; - Every T centiseconds (the envelope's first parameter) the envelopes take a step. The amplitude changes by the
;;   phase's AA, AD, AS or AR, kept within &C0-&3F, until it reaches the phase's level (ALA, ALD, then 0 for sustain
;;   and release); then the next phase begins. The sound chip is told only when the attenuation changes. The pitch
;;   offset changes by PI1, PI2 and PI3 for PN1, PN2 and PN3 steps, and starts again unless T's bit 7 is set.
;;
;; Before the channels, this releases the channels waiting to start a note together: when <SOUND_SYNC_COUNT> has
;; reached zero, it sets <SOUND_SYNC_RELEASE> for this call and starts gathering afresh.
;; Uses: A, X, Y
;; See: <NEXT_NOTE>, <START_NOTE>, <SET_AMPLITUDE>, <SET_PITCH>
PROCESS_SOUND = $EB47

PROCESS_SOUND_START = $EB57

PROCESS_SOUND_CHANNEL = $EB59

PROCESS_SOUND_NEXT_NOTE = $EB69

PROCESS_SOUND_DURATION = $EB6C

PROCESS_SOUND_NOTE_OVER = $EB84

PROCESS_SOUND_ENVELOPE = $EB87

PROCESS_SOUND_STEP = $EB91

PROCESS_SOUND_LIMIT = $EBCF

PROCESS_SOUND_CLAMP = $EBDE

PROCESS_SOUND_TARGET = $EBE1

PROCESS_SOUND_CHANGED = $EBF9

PROCESS_SOUND_PITCH = $EC07

PROCESS_SOUND_PITCH_SECTION = $EC2D

PROCESS_SOUND_PITCH_STEP = $EC3D

PROCESS_SOUND_NEXT = $EC59

;; Silences and clears the four sound channels, at reset.
;; Out: X = 4
;; Uses: A, Y
;; See: <CLEAR_SOUND_CHANNEL>
RESET_SOUND = $EC60

RESET_SOUND_LOOP = $EC62

RESET_SOUND_DONE = $EC6A

;; Ends a sound channel's note, when its time is up or its buffer has been flushed, and starts the next note when
;; it may.
;;
;; The amplitude envelope moves to release, unless it has finished. A flush, which sets the channel's <BUFFER_BUSY>
;; byte, also ends the note at once and drops the synchronisation being gathered.
;;
;; A note's synchronisation count, bits 1-0 of its first byte, is the number of other channels it starts with. The
;; first such note to come up sets <SOUND_SYNC_COUNT> to its count, and each later one counts it down; each waits,
;; with <SOUND_SYNC_WAIT> set, until the count reaches zero and <PROCESS_SOUND> sets <SOUND_SYNC_RELEASE>. A channel
;; that has no note queued goes inactive once its envelope has finished, and one without an envelope is silenced.
;; In: X = the channel's buffer number, 4-7
;; Uses: A, Y
;; Keeps: X
;; See: <NEXT_NOTE_EMPTY>, <START_NOTE>
NEXT_NOTE = $EC6B

NEXT_NOTE_FLUSHED = $EC77

NEXT_NOTE_CLEAR_SYNC = $EC83

NEXT_NOTE_SYNC = $EC90

NEXT_NOTE_START = $EC9F

;; Silences a sound channel and clears it: no note, inactive, no synchronisation for any channel, and pitch 0 on the
;; chip. Flushing a sound channel's buffer calls this, and so does <RESET_SOUND>.
;; In: X = the channel's buffer number, 4-7
;; Uses: A, Y
;; Keeps: X
CLEAR_SOUND_CHANNEL = $ECA2

CLEAR_SOUND_CHANNEL_LOOP = $ECB1

;; The rest of <NEXT_NOTE>, for a channel with an empty buffer: once its envelope has finished, and the buffer is
;; still empty with interrupts off, the channel goes inactive.
;; In: X = the channel's buffer number, 4-7
;; Uses: A, Y
;; Keeps: X
;; Entry:
;;   NEXT_NOTE_WAIT = leaves the channel as it is, but silences one without an envelope
;;   NEXT_NOTE_PEEK = looks at the next note in the buffer, starting it unless it must wait for other channels
NEXT_NOTE_EMPTY = $ECBC

NEXT_NOTE_EMPTY_1 = $ECCF

NEXT_NOTE_WAIT = $ECD0

NEXT_NOTE_DONE = $ECDA

NEXT_NOTE_PEEK = $ECDB

NEXT_NOTE_COUNT = $ECFB

NEXT_NOTE_HOLD = $ECFE

;; Sets a sound channel's pitch on the chip, unless the channel already has it.
;;
;; A pitch is in quarter semitones. For the noise channel, its low four bits go to the chip as the noise control.
;; For a tone channel, the pitch's semitone within its octave picks a period from <SEMITONE_PERIODS_LOW> and
;; <SEMITONE_PERIODS_HIGH>, which hold the lowest octave's; each quarter semitone takes the semitone's step off it,
;; and each octave up halves it. Channels 2 and 3 then add 1 and 2 to the period, from <SOUND_PERIOD_OFFSETS>. The chip
;; takes the ten-bit period as a latch byte with its low four bits and a data byte with the other six.
;; In: A = the pitch, X = the channel's buffer number, 4-7
;; Uses: A, Y
;; Keeps: X
;; Entry: SET_PITCH_NOW = sets the pitch even when it is unchanged
SET_PITCH = $ED01

SET_PITCH_NOW = $ED06

SET_PITCH_TONE = $ED16

SET_PITCH_OCTAVE = $ED24

SET_PITCH_SEMITONE = $ED2F

SET_PITCH_QUARTER = $ED53

SET_PITCH_QUARTER_1 = $ED5C

SET_PITCH_SHIFT = $ED5F

SET_PITCH_SHIFT_LOOP = $ED66

SET_PITCH_OFFSET = $ED6F

SET_PITCH_WRITE = $ED7E

SET_PITCH_LAST = $ED95

;; Starts the next note in a sound channel's buffer.
;;
;; A note is three bytes, as OSWORD 7 (<SOUND_COMMAND>) queues it. The first holds the envelope or amplitude in bits
;; 7-3, hold in bit 2 and the synchronisation count in bits 1-0: with bit 7 clear, bits 6-3 are the envelope number less
;; one; with it set, bits 6-3 are SOUND's amplitude plus 15, a fixed amplitude. Then come the pitch and the duration.
;;
;; A note with hold set is not played: it lets the last note's release go on for its duration. A note with an
;; envelope starts its envelopes from the beginning at the next centisecond.
;; In: X = the channel's buffer number, 4-7
;; Uses: A, Y
;; Keeps: X
START_NOTE = $ED98

START_NOTE_HOLD = $EDAD

START_NOTE_PLAY = $EDB7

START_NOTE_ENVELOPE = $EDC8

START_NOTE_DURATION = $EDF7

;; The low bytes of the tone generators' periods for the twelve semitones of the lowest octave, from pitch 0
;; (period 1008, about 124 Hz), indexed by semitone; <SEMITONE_PERIODS_HIGH> holds the rest.
;;
;; The chip's tone is 4 MHz / 32 / the period, so a higher pitch has a smaller period.
;; See: <SET_PITCH>
SEMITONE_PERIODS_LOW = $EDFB

;; The other half of <SEMITONE_PERIODS_LOW>, indexed by semitone: in bits 1-0 the period's top two bits, and in
;; bits 7-4 how much a quarter semitone takes off the period, about a quarter of the gap to the next semitone.
;; Bits 3-2 are not used.
;; See: <SET_PITCH>
SEMITONE_PERIODS_HIGH = $EE07

;; Starts the ROM filing system's search over again: the next <RFS_NEXT_ROM> tries the first speech PHROM.
;; Out: A = <ROM_FS_ROM> = &EF
RFS_START_SEARCH = $EE13

;; Moves the ROM filing system on to its next ROM that holds files: the speech PHROMs &F0-&FF, then the paged ROMs.
;;
;; A PHROM holds files when bytes 1-4 are a zero and "(C)", which are checked against the paged ROMs' copyright
;; signature at <COPYRIGHT_SIGNATURE>; then the word at &3E in the PHROM is the address of its files. For the paged
;; ROMs, <ROM_FS_ROM> holds 15 less the ROM number (0 for ROM 15), and service call &0D asks them for it; the ROM that
;; takes the call sets ROM_FS_ROM and ROM_POINTER itself, and may skip ROM numbers that have no ROM. Falls into
;; <PHROM_FOLLOW_POINTER> for a PHROM.
;; Out: carry = clear when a ROM was found, set when there are no more
;; Uses: A, X, Y
;; See: <RFS_START_SEARCH>, <RFS_GET_BYTE>
RFS_NEXT_ROM = $EE18

RFS_NEXT_ROM_CHECK = $EE2C

;; Points the speech PHROM at the address held at <ROM_POINTER> in it, for the ROM filing system and for speaking
;; words.
;;
;; The two bytes there are read low byte first, with each byte's bits in the reverse order, the form the speech
;; processor uses for addresses in its indirect commands.
;; In: ROM_POINTER = the address of the pointer, ROM_FS_ROM = the PHROM
;; Out: ROM_POINTER = the address the PHROM now has, carry = clear
;; Uses: A, X, Y
PHROM_FOLLOW_POINTER = $EE3B

PHROM_FOLLOW_POINTER_BYTE = $EE40

PHROM_FOLLOW_POINTER_BIT = $EE45

;; Reads the next byte from the ROM filing system's current ROM: from a speech PHROM through the speech processor,
;; or from a paged ROM through service call &0E.
;; Out: A/Y = the byte, carry = set when no paged ROM gave one
;; Uses: X
;; See: <RFS_NEXT_ROM>
RFS_GET_BYTE = $EE51

;; Issues a ROM filing system service call to the paged ROMs.
;; In: X = the service call, Y = its argument
;; Out: A/Y = the Y the ROMs returned, carry = clear when one took the call
;; Uses: X
RFS_SERVICE = $EE59

;; Reads the byte at the speech PHROM's current address, which then moves on, with the speech processor's Read Byte
;; command.
;; Out: A/Y = the byte
;; Keeps: X
PHROM_READ_BYTE = $EE62

;; OSBYTE &9E: reads a byte from the speech processor, its status, or a PHROM byte after a Read Byte command.
;; Out: Y = the byte; without a speech processor, nothing is read and Y = A
;; Uses: A
;; Keeps: X
READ_SPEECH = $EE6D

;; Sends the speech processor a byte of a PHROM address, as two Load Address commands, low four bits first.
;; In: A = the byte
;; Uses: A, Y
;; Keeps: X
;; Entry: PHROM_LOAD_NIBBLE = sends only A's low four bits
PHROM_LOAD_BYTE = $EE71

PHROM_LOAD_NIBBLE = $EE7A

;; OSBYTE &9F: writes a command or data byte to the speech processor.
;; In: Y = the byte
;; Uses: A, Y
;; Keeps: X
WRITE_SPEECH = $EE7F

;; Reads or writes a byte over the slow data bus to the speech processor, with interrupts off.
;;
;; The speech processor's read or write select (latch bit 1 or 2) goes low, then the code waits for its ready line,
;; port B's bit 7, to go low, takes what is on the bus, and raises the select again. Nothing happens without a
;; speech processor (<SPEECH_PRESENT> zero).
;; In: Y = 0 to read, 1 to write, A = the byte to write
;; Out: A/Y = the byte on the bus: the one read, or A unchanged without a speech processor
;; Keeps: X
;; Entry: SPEECH_TRANSFER_PUSHED = for a caller that has pushed its flags and disabled interrupts
SPEECH_TRANSFER = $EE82

SPEECH_TRANSFER_PUSHED = $EE84

SPEECH_TRANSFER_WAIT = $EE9A

SPEECH_TRANSFER_DONE = $EEAA

;; Points the ROM filing system at the end of its current file, as the block header's spare bytes give it, for the
;; ROM filing system's quick search; for a PHROM, the speech processor is told the address.
;; Uses: A, Y
;; Keeps: X
RFS_SKIP_FILE = $EEAD

;; Gives the speech processor the PHROM address in <ROM_POINTER> and the PHROM in <ROM_FS_ROM>.
;;
;; It sends five Load Address commands, four bits each: the address's fourteen bits, then the PHROM's number, the low
;; four bits of ROM_FS_ROM, above them.
;; Uses: A, Y
;; Keeps: X, carry
PHROM_SET_ADDRESS = $EEBB

PHROM_SET_ADDRESS_DONE = $EED9

;; Ends a pass of the keyboard code: while no key is held, re-enables the key-pressed interrupt and stops the timer
;; scanning the keyboard. Falls into <SET_KEYBOARD_LEDS>, which returns the flags this leaves, not the caller's.
;; Out: X = 0 when no key is held, &FF otherwise; A = the flags then: zero set and negative clear when no key is
;;   held, zero clear otherwise
END_KEYBOARD_SCAN = $EEDA

END_KEYBOARD_SCAN_1 = $EEE8

;; Lights the CAPS LOCK and SHIFT LOCK lights from <KEYBOARD_STATUS>, and leaves the keyboard scanning itself.
;;
;; The flags it was called with come back in A, and the negative and overflow flags are as they were, so the
;; KEYV entry that tests SHIFT and CTRL can return through here.
;; Out: A = the flags on entry, negative and overflow kept
;; Keeps: X, Y
SET_KEYBOARD_LEDS = $EEEB

;; The keyboard vector's default: tests SHIFT and CTRL, scans the keyboard, or handles the keyboard's interrupts.
;;
;; The entry conditions are the Advanced User Guide's:
;;
;; - carry clear, overflow clear: tests SHIFT and CTRL (<READ_SHIFT_CTRL>).
;; - carry set, overflow clear: scans the keyboard, as OSBYTE &79 (<KEYV_SCAN>).
;; - carry clear, overflow set: a key has been pressed (<KEY_PRESSED_INTERRUPT>).
;; - carry set, overflow set: the 100 Hz timer (<KEYBOARD_TIMER>).
;;
;; Both interrupt entries disable the key-pressed interrupt; <END_KEYBOARD_SCAN> enables it again when no key is
;; held.
;; In: carry, overflow = the entry, X = the key number for a scan
;; See: <KEYV>
KEYV_DEFAULT = $EF02

KEYV_DEFAULT_1 = $EF0E

;; The keyboard's work at each 100 Hz interrupt while a key is held: SHIFT and CTRL, the lock keys, two-key
;; rollover, auto-repeat, and the character for a key.
;;
;; <LAST_KEY_PRESSED> holds the most recent key and <FIRST_KEY_PRESSED> one pressed before it and still held. A key
;; number found by a scan has bit 7 clear; the next scan that still sees the key sets bit 7, so a key must be seen
;; twice before it counts. The last key is forgotten once it is seen released twice, but the first key on the first
;; scan that finds it released. A confirmed key gives its character when
;; <AUTO_REPEAT_TIMER> runs out: one centisecond after it is confirmed, then after the auto-repeat delay, then after
;; each auto-repeat period. CAPS LOCK and SHIFT LOCK change <KEYBOARD_STATUS> instead and do not repeat.
;;
;; The key's code comes from <KEY_TABLE>, then CTRL, SHIFT LOCK or CAPS LOCK (letters only) and SHIFT apply in that
;; order; when <KEY_STATUS_SHIFT_ENABLE> is clear, SHIFT has no effect while a lock has. While another key is held,
;; a key with CTRL or SHIFT gives nothing yet and tries again a centisecond later. The ESCAPE character does not
;; repeat. The character goes in the keyboard buffer unless OSBYTE &C9 has disabled the keyboard.
;;
;; Then, while there is room for another key, the keyboard is scanned for a new one, ignoring the keys already held.
;; When <FIRST_KEY_PRESSED> is free, the new key becomes the last and the old last becomes the first.
;; Uses: A, X, Y, OS_SCRATCH
;; Entry: READ_SHIFT_CTRL = KEYV with carry and overflow clear: returns with the negative flag set when CTRL is held
;;   and the overflow flag set when SHIFT is, and A holding the flags, leaving KEYBOARD_STATUS as it was
KEYBOARD_TIMER = $EF13

READ_SHIFT_CTRL = $EF16

KEYBOARD_TIMER_CTRL = $EF2A

KEYBOARD_TIMER_KEYS = $EF34

KEYBOARD_TIMER_SET_LAST = $EF42

KEYBOARD_TIMER_RETRY = $EF4A

KEYBOARD_TIMER_TO_FIRST = $EF4D

KEYBOARD_TIMER_HELD = $EF50

KEYBOARD_TIMER_LOCKS = $EF74

KEYBOARD_TIMER_NO_CHARACTER = $EF7B

KEYBOARD_TIMER_CAPS_LOCK = $EF7E

KEYBOARD_TIMER_TOGGLE_CAPS = $EF8C

KEYBOARD_TIMER_TRANSLATE = $EF91

KEYBOARD_TIMER_MODIFIERS = $EF99

KEYBOARD_TIMER_WAIT = $EFA4

KEYBOARD_TIMER_SHIFT_LOCK = $EFA9

KEYBOARD_TIMER_CAPS = $EFB5

KEYBOARD_TIMER_SHIFT_ENABLE = $EFC1

KEYBOARD_TIMER_SHIFT = $EFC6

KEYBOARD_TIMER_ESCAPE = $EFD1

KEYBOARD_TIMER_INSERT = $EFDD

KEYBOARD_TIMER_FIRST = $EFE9

KEYBOARD_TIMER_FIND_KEY = $EFF8

KEYBOARD_TIMER_NEW_KEY = $F007

KEYBOARD_TIMER_DONE = $F00C

;; KEYV's key-pressed interrupt entry: takes the key that was pressed as the last key, unless one is held already,
;; and starts the timer's scanning.
;; Uses: A, X, Y
;; Entry: FIND_SECOND_KEY = with a first key held, scans for another key as the last one, for <KEYBOARD_TIMER>
KEY_PRESSED_INTERRUPT = $F00F

FIND_SECOND_KEY = $F012

;; Starts the auto-repeat over: the next character comes at the next centisecond, then after the auto-repeat delay.
;; Uses: X
START_AUTO_REPEAT = $F01F

;; Tests one key, with the keyboard set for the CPU to test keys.
;;
;; The key number goes out on the slow data bus, row in bits 6-4 and column in bits 3-0, and the keyboard pulls
;; bit 7, the one input, high when that key is down. The keyboard stays in this state until <RESUME_AUTO_SCAN>.
;; In: X = the internal key number (bit 7 is ignored)
;; Out: X = the key number, with bit 7 set when the key is pressed, negative = pressed
;; Uses: Y
;; Keeps: A, carry, overflow
TEST_KEY = $F02A

;; The keyboard translation table, the character each key gives before CTRL, SHIFT and the locks, indexed by
;; internal key number (the Advanced User Guide's appendix C); OSBYTE &AC and &AD read its address.
;;
;; The keys are numbered by their row on the keyboard's matrix, in the high nibble, and their column, 0-9, in the
;; low, so each row of the table is ten bytes, &x0-&x9, at sixteen-byte intervals. <KEYBOARD_TIMER> translates only
;; keys &10 and up; row 0, which would hold SHIFT, CTRL and the links, is the code of <TEST_KEY> that comes before.
;; The six bytes between rows hold short pieces of code and data, each documented where it is.
;;
;; TAB's entry is 0, which means the character in <TAB_CHARACTER>. CAPS LOCK's and SHIFT LOCK's entries, 1 and 2,
;; are never used: the keys are handled before the table is read.
;; See: <KEY_TABLE_ADDRESS>, <SHIFT_CHARACTER>, <CTRL_CHARACTER>
KEY_TABLE = $F02B

;; OSBYTE &78: writes the keys pressed, for two-key rollover.
;; In: X = the first key, for <FIRST_KEY_PRESSED>, Y = the last, for <LAST_KEY_PRESSED>
;; Keeps: A, X, Y
WRITE_KEYS_PRESSED = $F045

;; Jumps through <JIM_VECTOR>, for reset: when an interrupt comes in during the moment reset enables them, the
;; interrupt code leaves &7F in IRQ_A, and reset calls this to let something on the 1 MHz bus deal with it.
CALL_JIM_VECTOR = $F055

;; Jumps to the address in <OS_SCRATCH>, for OSBYTE's dispatch: a JSR here calls it.
CALL_OS_SCRATCH = $F058

;; Calls <KEYV> with overflow set, for the keyboard's interrupt entries.
;; In: carry = set for the timer, clear for a key pressed
;; Entry: CALL_KEYV = calls KEYV with the flags as they are
CALL_KEYV_INTERRUPT = $F065

CALL_KEYV = $F068

;; The system VIA's port A data direction for a speech transfer, indexed by Y: all inputs to read, all outputs to
;; write.
;; See: <SPEECH_TRANSFER>
SPEECH_DIRECTIONS = $F075

;; The latch write that starts a speech transfer, indexed by Y: the read or write select low.
SPEECH_SELECTS = $F077

;; The latch write that ends a speech transfer, indexed by Y: the read or write select high again.
SPEECH_DESELECTS = $F079

;; OSBYTE &83: reads OSHWM, the page where user memory starts.
;; Out: X = 0, Y = <OSHWM>
READ_OSHWM = $F085

;; Flushes the current input buffer, the keyboard's or RS-423's as <INPUT_SOURCE> says, for OSBYTE &0F.
;; Entry: GO_FLUSH_BUFFER = flushes buffer X, through <FLUSH_BUFFER>
FLUSH_INPUT_BUFFER = $F095

GO_FLUSH_BUFFER = $F098

;; Calls the event vector, for OSEVEN.
;; See: <EVNTV>
CALL_EVNTV = $F0A5

;; OSBYTE &0F: flushes all the buffers (X = 0) or the current input buffer (X nonzero).
;;
;; Interrupts are let in between buffers.
;; In: X = which, zero = set when X is 0
;; Uses: A, X, Y
;; Entry: FLUSH_ALL_BUFFERS = flushes buffers 8 down to 0
FLUSH_BUFFERS = $F0A8

FLUSH_ALL_BUFFERS = $F0AA

FLUSH_ALL_BUFFERS_LOOP = $F0AC

;; OSBYTE &15: flushes buffer X, if there is one (0-8).
;; In: X = the buffer number
;; Uses: A, Y
FLUSH_SPECIFIC_BUFFER = $F0B4

;; *HELP: offers the command to the paged ROMs with service call 9, then prints the MOS's version.
;;
;; The version goes through <PRINT_INLINE>, which prints a string from after its JSR only when Y is nonzero, as the
;; offset of the rest of the command line is.
;; In: TEXT_POINTER = the command line, Y = the offset of what follows HELP
;; Uses: A, X, Y
HELP_COMMAND = $F0B9

;; Scans the keyboard for a newly pressed key, for <KEYBOARD_TIMER> and <KEY_PRESSED_INTERRUPT>.
;; In: Y = LAST_KEY_PRESSED or FIRST_KEY_PRESSED, the zero page byte holding the key to ignore
;; Out: X/A = the key number, or &FF for none, negative = none
;; Uses: Y
;; Entry:
;;   SCAN_FROM_16 = OSBYTE &7A: scans through <KEYV> from key 16
;;   SCAN_KEYBOARD = OSBYTE &79: scans through KEYV as X says
SCAN_FOR_NEW_KEY = $F0CC

SCAN_FROM_16 = $F0CD

SCAN_KEYBOARD = $F0CF

;; KEYV with carry set and overflow clear: scans the keyboard, or tests one key, as OSBYTE &79 does.
;;
;; With X negative, it tests key X EOR &80. Otherwise it looks for a pressed key numbered X or more: OSBYTE's scan,
;; with carry set, takes the first it reaches, and only <SCAN_FOR_NEW_KEY>'s, with carry clear, passes over the key
;; in <LAST_KEY_PRESSED> or <FIRST_KEY_PRESSED>. It goes down the columns from 9 to 0: a pressed key in the
;; selected column raises CA2, and only then are the column's rows tested, from the lowest key number, so the key
;; found is the first of its column. Interrupts are let in between columns, so each kind of scan keeps the key number
;; it started from in its own byte of <ROLLOVER_WORK>.
;; In: X = the key number, or the key number EOR &80 to test one key, carry = set (clear for SCAN_FOR_NEW_KEY)
;; Out: X/A = the key number found, &FF for none, negative = none; for one key, X = the key with bit 7 set when it
;;   is pressed
;; Uses: Y
KEYV_SCAN = $F0D1

KEYV_SCAN_MATRIX = $F0D9

KEYV_SCAN_START = $F0DE

KEYV_SCAN_COLUMN = $F0E3

KEYV_SCAN_ROW = $F103

KEYV_SCAN_NEXT_ROW = $F11E

KEYV_SCAN_NEXT_COLUMN = $F123

KEYV_SCAN_DONE = $F127

;; Leaves the keyboard scanning itself and lets any waiting interrupt in, then falls into <RESUME_AUTO_SCAN>.
;; Out: A = X
;; Keeps: X, Y
KEYBOARD_INTERRUPT_WINDOW = $F129

;; Leaves the keyboard scanning itself: it then raises CA2, the key-pressed interrupt, when any key is down.
;; Out: A = X
;; Keeps: X, Y
RESUME_AUTO_SCAN = $F12E

;; OSBYTE &8C and &8D, *TAPE and *ROM: select the cassette filing system or the ROM filing system.
;;
;; Both share the cassette filing system's code, and <CFS_RFS_SWITCH> tells it which it is. *TAPE3 (X = 3) sets 300
;; baud; any other X sets 1200 baud.
;; In: A = &8C for the cassette, &8D for ROMs, X = 3 for 300 baud
;; Uses: A, X, Y
;; Entry: SELECT_TAPE_OR_ROM_1 = with A = 0 for the cassette, 1 for ROMs, for reset
SELECT_TAPE_OR_ROM = $F135

SELECT_TAPE_OR_ROM_1 = $F137

;; Sets the cassette's *OPT settings to their defaults and selects the cassette filing system, for reset. Falls into
;; <START_TAPE_FS>.
;; In: zero = set for 300 baud
;; Uses: A, X, Y
RESET_TAPE_OPTIONS = $F140

;; Makes the cassette filing system's code the filing system: warns the old filing system, sets the cassette's speed
;; and the vectors from <FILEV> to <FSCV>, and tells the paged ROMs with service call &0F.
;; In: zero = set for 300 baud, clear for 1200
;; Uses: A, X, Y
START_TAPE_FS = $F14B

START_TAPE_FS_1 = $F157

START_TAPE_FS_VECTORS = $F15B

;; OSBYTE &8F: issues a paged ROM service call to each paged ROM with a service entry, from ROM 15 down, until one
;; takes it.
;;
;; Each ROM is entered at <SERVICE_ENTRY> with A = the call, X = its own number and Y = the argument, and takes the
;; call by returning A = 0. The ROM that was selected is selected again afterwards.
;; In: X = the service call, Y = its argument
;; Out: X/A = 0 when a ROM took the call, otherwise &FF, not the call; zero = set when one took it; Y = as the ROMs
;;   left it
;; See: <ROM_TYPE_TABLE>
ISSUE_SERVICE_CALL = $F168

ISSUE_SERVICE_CALL_LOOP = $F16E

ISSUE_SERVICE_CALL_NEXT = $F183

ISSUE_SERVICE_CALL_DONE = $F186

;; The cassette and ROM filing systems' OSARGS: reads which filing system is active.
;;
;; Only OSARGS with A = 0 and Y = 0 does anything. The number comes from the tape speed's counter divide (5 or 6,
;; whose bit 2 is cleared to leave 1 or 2) and <CFS_RFS_SWITCH> (0, or 2 for the ROM filing system), which is ORed
;; in on both sides of a shift so that 1 and 2 both become 3.
;; In: A = the call, Y = a handle
;; Out: A = 1 for the cassette at 1200 baud, 2 at 300 baud, or 3 for the ROM filing system, when A and Y were 0;
;;   otherwise A is unchanged
;; Keeps: X, Y
ARGSV_DEFAULT = $F18E

ARGSV_DEFAULT_DONE = $F1A2

;; The OSFSC calls the cassette filing system handles, each an address less one for <FSCV_DEFAULT> to return to.
;;
;; Indexed by the call number: *OPT (0), the end of file check (1), */ (2), an unrecognised command (3), *RUN (4),
;; *CAT (5) and a new filing system taking over (6), which closes the *SPOOL and *EXEC files.
;; See: <FSCV_DEFAULT>
FSC_ROUTINES = $F1A3

;; The cassette and ROM filing systems' OSFSC: dispatches a filing system control call.
;;
;; It pushes the routine's address from <FSC_ROUTINES> and returns to it, so the routine returns to the caller.
;; Calls 7 and above do nothing.
;; In: A = the call, X and Y = its parameters
;; Out: A/X/Y = as the call's routine leaves them
;; Uses: FS_SCRATCH+12
;; See: <FSC_ROUTINES>
FSCV_DEFAULT = $F1B1

;; Loads the file named in <CFS_SEARCH_NAME>, for OSFILE and *RUN.
;;
;; It finds block 0, then reads the blocks one by one to <CFS_DATA_ADDRESS> or across the Tube, retrying or
;; aborting on an error as *OPT 2 says. A nonzero <CFS_BLOCK_EXEC> asks for the file's own load address, which must
;; not be &FFFFFFFF ("Bad address"). A protected file can only be *RUN, and then ESCAPE is disabled and BREAK clears
;; memory. At the end it writes <CFS_FILE_LENGTH> to bytes 10-13 of the control block at <CFS_OSFILE_BLOCK>; for
;; *RUN that is the last OSFILE call's block. <SHOW_BLOCK_INFO> works the length out from the last block only when
;; it shows block information: not with *OPT 1,0, nor in the ROM filing system without extended messages. Then the
;; length written is whatever an earlier file left there. "Loading" is shown when the first block is found.
;; In: A = &FF for OSFILE or 0 for *RUN, CFS_DATA_ADDRESS = the load address, CFS_BLOCK_EXEC = nonzero to load at
;;   the file's own address
;; Uses: A, X, Y, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Errors: "Locked", "Bad address", and the block errors
;; Entry: LOCKED_ERROR = releases the cassette and gives the "Locked" error
;; See: <RUN_FILE>, <FILEV_DEFAULT>, <LOAD_BLOCK>
LOAD_FILE = $F1C4

LOAD_FILE_COPY_ADDRESS = $F1D7

LOAD_FILE_CHECK_LOCK = $F1ED

LOCKED_ERROR = $F1F6

LOAD_FILE_RUN = $F202

LOAD_FILE_BLOCK = $F209

LOAD_FILE_RECEIVE = $F213

LOAD_FILE_READ = $F21D

LOAD_FILE_DONE = $F232

;; Ends a file's transfer: rings the bell if messages are on, releases the cassette, and ends the line.
;;
;; The line is left alone after a block error, whose message already ended it.
;; Uses: A, X, Y
;; Entry: FINISH_LINE = only ends the line, CFS_NEW_LINE = ends the line if messages are on, whatever the errors,
;;   keeping the flags
;; See: <STOP_TAPE>, <PRINT_CFS_MESSAGE>
FINISH_TAPE = $F246

FINISH_LINE = $F249

CFS_NEW_LINE = $F24D

FINISH_TAPE_DONE = $F254

LOAD_FILE_RETRY = $F255

;; Reads a file name from a command line or OSFILE block into <CFS_SEARCH_NAME>, with GSREAD.
;;
;; A name of more than ten characters, or one with a zero character in it, is a "Bad string".
;; In: X/Y = the address of the name
;; Out: X = the name's length, A = 0, CFS_SEARCH_NAME = the name, ending in a zero
;; Uses: Y, TEXT_POINTER
;; Errors: "Bad string"
;; Entry: READ_FILE_NAME_BAD = gives the "Bad string" error
;; See: <GSREAD_HANDLER>
READ_FILE_NAME = $F25A

READ_FILE_NAME_LOOP = $F265

READ_FILE_NAME_BAD = $F274

READ_FILE_NAME_END = $F277

;; The cassette and ROM filing systems' OSFILE: loads (A = &FF) or saves (A = 0) a whole file.
;;
;; It reads the name, copies the load and execution addresses into <CFS_BLOCK_LOAD> and <CFS_DATA_ADDRESS>, and
;; for a save the start and end addresses into CFS_DATA_ADDRESS and <CFS_SAVE_END>. A save asks for RECORD and
;; writes the file in blocks of 256 bytes, the last with the rest. Other values of A return at once.
;; In: A = &FF to load or 0 to save, X/Y = the control block
;; Uses: A, X, Y, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Errors: "Bad string", and the errors of <LOAD_FILE> and <WRITE_BLOCK>
;; See: <LOAD_FILE>, <WRITE_BLOCK>
FILEV_DEFAULT = $F27D

FILEV_DEFAULT_COPY = $F290

SAVE_FILE = $F2A7

SAVE_FILE_COPY = $F2AD

SAVE_FILE_BLOCK = $F2C8

SAVE_FILE_LENGTH = $F2CB

SAVE_FILE_FULL_BLOCK = $F2E8

SAVE_FILE_WRITE = $F2F0

;; OSFSC 2 and 4: *RUN and */, which load a file at its own address and run it.
;;
;; A file whose execution address is not &FFFFxxxx runs in the second processor, when there is one.
;; In: X/Y = the file name
;; Errors: those of <LOAD_FILE>
;; See: <LOAD_FILE>
RUN_FILE = $F305

RUN_FILE_HERE = $F31F

RUN_FILE_TUBE = $F322

;; OSFSC 5: *CAT, which lists the blocks on the tape until ESCAPE, or the files in the ROMs.
;; Uses: A, X, Y, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; See: <SEARCH>
CATALOGUE = $F32B

;; Clears the cataloguing bit of <CFS_STATUS>.
;; Out: A = CFS_STATUS
;; Keeps: X, Y, carry
;; Entry: CLEAR_STATUS_BITS = clears the bits clear in A, STORE_STATUS = stores A
END_CATALOGUE = $F33B

CLEAR_STATUS_BITS = $F33D

STORE_STATUS = $F33F

STORE_STATUS_DONE = $F341

;; Marks the input file as at its end.
;; Out: A = CFS_STATUS
;; Keeps: X, Y, carry
;; Entry: SET_STATUS_BITS = sets the bits set in A, which must have a bit set, as every caller's constant has
SET_EOF = $F342

SET_STATUS_BITS = $F344

;; Reads headers until it finds the file and block wanted, or lists every block for *CAT.
;;
;; With A = &FF it looks for a block of the file in <CFS_SEARCH_NAME> and returns with its header read, the data
;; still to come. When errors are ignored any block of the file will do; otherwise it must be block
;; <CFS_SEARCH_BLOCK>. With A = 0 it never finds anything. Blocks it passes are shown as a catalogue, and their data
;; read and checked, unless the ROM filing system can skip the rest of the file. On tape the search goes on until
;; ESCAPE; in the ROM filing system it ends after the last ROM.
;; In: A = &FF to search or 0 to catalogue, CFS_SEARCH_BLOCK = the block to find
;; Out: overflow = clear when the ROM filing system ran out of ROMs
;; Uses: A, X, Y, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; See: <FIND_BLOCK>, <CATALOGUE>, <READ_HEADER>
SEARCH = $F348

SEARCH_FIRST = $F359

SEARCH_NEXT = $F370

SEARCH_CHECK = $F376

SEARCH_MATCH = $F37D

SEARCH_DONE = $F39A

SEARCH_SKIP = $F39C

SEARCH_SKIP_ROM_FILE = $F3A1

SEARCH_NEXT_FILE = $F3A4

SEARCH_LIST = $F3AE

SEARCH_CHECK_BLOCK = $F3B5

SEARCH_FOLLOW = $F3C3

;; The cassette and ROM filing systems' OSFIND: opens a file for input or output, or closes one or all.
;;
;; One file can be open for input, handle 1 (3 in the ROM filing system), and one for output, handle 2. Opening for
;; input reads the file's first block into <INPUT_BUFFER>; opening for output asks for RECORD, then sets up the
;; header in <CFS_OUTPUT_HEADER> with load and execution addresses of &FFFFFFFF. Closing the output file writes its
;; last block. Closing all files also closes the *SPOOL and *EXEC files.
;; In: A = 0 to close or &40, &80 or &C0 to open, Y = the handle to close (0 for all), X/Y = the name to open
;; Out: A = the handle opened, or 0
;; Keeps: X, Y
;; Uses: FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Errors: "Bad string", "Channel", and those of <FIND_FILE> and <READ_INPUT_BLOCK>
;; See: <CLOSE_OUTPUT>, <READ_INPUT_BLOCK>
FINDV_DEFAULT = $F3CA

FINDV_CLOSE_INPUT = $F3DD

FINDV_CLOSE = $F3E3

FINDV_CLOSE_OUTPUT = $F3EC

FINDV_CLOSED = $F3EF

FINDV_OPEN = $F3F2

FINDV_COPY_NAME = $F416

FINDV_INPUT_HANDLE = $F42F

FINDV_OPEN_OUTPUT = $F436

FINDV_OUTPUT_NAME = $F43C

FINDV_OUTPUT_NAME_LOOP = $F43E

FINDV_OUTPUT_ADDRESSES = $F44B

FINDV_OUTPUT_CLEAR = $F454

;; Returns from a filing system call with A as its result and the caller's X and Y.
;;
;; The caller pushed X and then Y.
;; In: A = the result
;; Out: A = the result, X and Y = as pushed
;; Uses: FS_SCRATCH+12
;; Entry: CFS_RETURN = returns FS_SCRATCH+12
CFS_RETURN_A = $F46F

CFS_RETURN = $F471

CLOSE_OUTPUT_DONE = $F477

;; Closes the output file, if one is open, writing what is in its buffer as the last block.
;; Uses: A, X, Y, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; See: <WRITE_OUTPUT_BLOCK>
CLOSE_OUTPUT = $F478

;; Writes the output file's buffer, <OUTPUT_BUFFER>, to tape as its next block.
;;
;; It copies the header from <CFS_OUTPUT_HEADER> into the block header, writes the block, and counts it.
;; Uses: A, X, Y, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; See: <WRITE_BLOCK>
WRITE_OUTPUT_BLOCK = $F496

WRITE_OUTPUT_BLOCK_COPY = $F49B

WRITE_OUTPUT_BLOCK_DONE = $F4C8

;; The cassette and ROM filing systems' OSBGET: reads the next byte of the input file.
;;
;; The block in <INPUT_BUFFER> is used up a byte at a time. Its last byte is kept in <CFS_LAST_CHARACTER>, so that
;; the next block can be read before the byte is returned. Offsets wrap at 256, so only a full block can be followed
;; by another. At the end of the file the first call returns &FE with carry set, and the next is an "EOF" error.
;; In: Y = the handle
;; Out: A = the byte, carry = set at the end of the file
;; Keeps: X, Y
;; Uses: FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Errors: "Channel", "EOF", and those of <READ_NEXT_INPUT_BLOCK>
;; See: <READ_NEXT_INPUT_BLOCK>
BGETV_DEFAULT = $F4C9

BGETV_NEXT = $F4E3

BGETV_LAST_BYTE = $F513

BGETV_FROM_BUFFER = $F516

BGETV_RESULT = $F51B

BGETV_DONE = $F51D

;; Gives the "EOF" error, for an OSBGET after the end of the file was returned.
EOF_ERROR = $F523

;; The cassette filing system's OSBPUT: writes a byte to the output file.
;;
;; Bytes collect in <OUTPUT_BUFFER>; when it holds 256 they are written as a block and the cassette is released.
;; In: A = the byte, Y = the handle
;; Keeps: A, X, Y
;; Uses: FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Errors: "Channel", and those of <WRITE_OUTPUT_BLOCK>
;; See: <WRITE_OUTPUT_BLOCK>
BPUTV_DEFAULT = $F529

BPUTV_STORED = $F545

;; OSFSC 0: *OPT, which sets the messages (*OPT 1), the error action (*OPT 2) and the gap between sequential blocks
;; (*OPT 3), or restores the defaults (*OPT 0).
;;
;; *OPT 1 and 2 set both nibbles of <CFS_OPTIONS>, for LOAD and SAVE and for sequential files, from
;; <OPTION_BITS>. *OPT 3 with 0 or a negative number restores the default gap.
;; In: X = the first parameter, Y = the second
;; Uses: A, X, Y
;; Errors: "Bad command", for X above 3 or, with X = 1 or 2, Y above 2
;; See: <OPTION_BITS>
SET_OPTIONS = $F54D

SET_OPTIONS_BAD = $F55E

SET_OPTIONS_MESSAGES = $F561

SET_OPTIONS_ERRORS = $F568

SET_OPTIONS_MERGE = $F56A

SET_OPTIONS_STORE = $F56D

SET_OPTIONS_GAP = $F573

SET_OPTIONS_DEFAULT_GAP = $F578

SET_OPTIONS_STORE_GAP = $F57A

SET_OPTIONS_RESET = $F57E

;; The bits *OPT sets in <CFS_OPTIONS>, for both nibbles: the defaults, then the error actions for *OPT 2,0-2,
;; then the messages for *OPT 1,0-1,2.
;;
;; In each nibble bit 0 aborts on an error and bit 1 asks for a retry; bit 3 turns messages on and bit 2 makes them
;; extended.
;; See: <SET_OPTIONS>
OPTION_BITS = $F581

;; Handles the 6850's interrupt while the cassette filing system has it, writing or reading a byte.
;;
;; Writing, each transmit interrupt sends <CFS_BYTE>. Reading, it takes the received byte and the DCD status bit,
;; which the serial ULA sets while it hears high tone, and steps through <CFS_RECEIVE_STATE>:
;;
;; - 0: idle.
;; - 1: waiting for high tone.
;; - 2: waiting for the tone to end and the synchronisation byte, "*"; any other byte starts again at state 1.
;; - 3: the header: each byte is left in CFS_BYTE for <READ_BYTE>. High tone ends it, with <CFS_BYTE_DONE> &80.
;; - 4: the data: each byte is added to the CRC and stored at <CFS_DATA_ADDRESS> or sent across the Tube, unless
;;   CFS_BYTE is negative, until the block's length is reached. High tone abandons the block.
;; - 5: the data's CRC, two bytes, after which it resets the 6850 and goes back to state 0.
;;
;; Every call decrements CFS_BYTE_DONE, so that it goes negative for the foreground when a byte has gone or come.
;; The ROM filing system calls it too, from <WAIT_BLOCK_END>, and then the byte comes from the ROM. The interrupt
;; handler jumps here, and the RTS returns to the end of its interrupt.
;; Uses: A, X, Y, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Entry: CASSETTE_INTERRUPT_STATE = steps the reading with Y = the byte and carry = the DCD bit
;; See: <WRITE_BYTE>, <WAIT_FOR_BYTE>, <START_RECEIVING>
CASSETTE_INTERRUPT = $F588

CASSETTE_INTERRUPT_ACIA = $F596

CASSETTE_INTERRUPT_RECEIVE = $F5A9

CASSETTE_INTERRUPT_STATE = $F5B0

CASSETTE_INTERRUPT_STATE_2 = $F5BD

CASSETTE_INTERRUPT_STATE_3 = $F5D3

CASSETTE_INTERRUPT_HEADER_END = $F5DC

CASSETTE_INTERRUPT_STATE_4 = $F5E2

CASSETTE_INTERRUPT_STORE = $F5FD

CASSETTE_INTERRUPT_COUNT = $F600

CASSETTE_INTERRUPT_STATE_5 = $F60E

CASSETTE_INTERRUPT_STOP = $F616

CASSETTE_INTERRUPT_SET_STATE = $F61B

CASSETTE_INTERRUPT_DONE = $F61D

;; OSFSC 1: checks whether a file is at its end.
;;
;; The handle must be open. The end of file bit is the input file's, whichever handle is asked about.
;; In: X = the handle
;; Out: X = &40 at the end of the file, otherwise 0
;; Keeps: A, Y
;; Uses: FS_SCRATCH+12
;; Errors: "Channel"
;; See: <CHECK_HANDLE>
CHECK_EOF = $F61E

;; Finds block 0 of the file named in <CFS_SEARCH_NAME>, showing "Searching".
;;
;; <FIND_BLOCK> finds the block in <CFS_WANTED_BLOCK>. Looking for block 0, an empty name takes the name of the
;; first file found, so the later blocks must belong to it. On tape the search goes on until ESCAPE; the ROM filing
;; system gives "File not found" when its ROMs run out. It returns with the block's header read and its data still
;; to come.
;; Out: Y = &FF, zero = clear
;; Uses: A, X, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Errors: "File not found", "Escape"
;; Entry: FIND_BLOCK = finds the block in CFS_WANTED_BLOCK
;; See: <SEARCH>
FIND_FILE = $F631

FIND_BLOCK = $F637

FIND_BLOCK_CHECK = $F66D

;; Gives the "File not found" error.
FILE_NOT_FOUND_ERROR = $F674

FIND_BLOCK_DONE = $F685

;; Closes the *EXEC file: falls into <STAR_EXEC> with no name.
CLOSE_EXEC = $F68B

;; *EXEC: closes the *EXEC file, if there is one, then opens the named file as the new one.
;;
;; <CLOSE_EXEC> falls into it with no name. The escape acknowledgement and OSFSC 6 close the file that way.
;; In: X/Y = the file name, A = 0, zero = set when there is no name
;; Out: Y = the new file's handle, or Y as it came in when there is no name
;; Uses: A, OS_WORK+2
;; Errors: "File not found", from the OSFIND that opens the file
;; See: <EXEC_HANDLE>, <FILE_NOT_FOUND_ERROR>
STAR_EXEC = $F68D

STAR_EXEC_OPEN = $F69B

STAR_EXEC_DONE = $F6AB

;; Reads the input file's next block into <INPUT_BUFFER>, for OSBGET.
;;
;; It reads the next header for the file named in <CFS_INPUT_NAME>, then falls into <READ_INPUT_BLOCK>.
;; Uses: A, X, Y, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Errors: those of <READ_INPUT_BLOCK>
READ_NEXT_INPUT_BLOCK = $F6AC

;; Reads the data of the block whose header has just been read into <INPUT_BUFFER>, as the input file's block
;; <CFS_NEXT_BLOCK>.
;;
;; A protected file is "Locked". On an error it finds the block again and retries, or aborts, as *OPT 2 says. It
;; keeps the block's length, flag and last byte for OSBGET, counts the block, and releases the cassette.
;; In: Y = nonzero to show "Loading"
;; Uses: A, X, Y, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Errors: "Locked", and the block errors
;; See: <LOAD_BLOCK>, <BGETV_DEFAULT>
READ_INPUT_BLOCK = $F6B4

READ_INPUT_BLOCK_UNLOCKED = $F6BD

READ_INPUT_BLOCK_COPY = $F6EE

READ_INPUT_BLOCK_DONE = $F6FF

READ_INPUT_BLOCK_RETRY = $F702

;; Takes the first byte of a ROM filing system block, which says what follows: "*" a header, "#" a short header,
;; which only moves the block number on, or anything else "Bad ROM".
;;
;; It returns as <READ_HEADER> does.
;; In: A = the byte
;; Errors: "Bad ROM"
;; Entry: BAD_ROM_ERROR = ends any catalogue and gives the "Bad ROM" error
;; See: <READ_HEADER>
ROM_BLOCK_START = $F707

ROM_BLOCK_START_SHORT = $F717

BAD_ROM_ERROR = $F71E

;; Reads a block header from tape: turns the motor on, waits for the high tone and the synchronisation byte, then
;; reads the header.
;;
;; The name is read up to its zero, ten characters at most, and the rest of the header, with its CRC, to the fixed
;; places after <CFS_BLOCK_NAME>. High tone in the middle ends the header early. Taking in the CRC leaves
;; <CFS_CRC> zero when the header is good, and <CFS_HEADER_BAD> is set from it. A header without a name is ignored
;; and the next one read. It returns as <READ_HEADER> does.
;; Entry: READ_HEADER_BYTES = reads the header after the synchronisation byte
;; See: <READ_HEADER>, <CASSETTE_INTERRUPT>
READ_TAPE_HEADER = $F72D

READ_TAPE_HEADER_WAIT = $F739

READ_HEADER_BYTES = $F742

READ_HEADER_NAME = $F747

READ_HEADER_REST = $F757

READ_HEADER_REST_LOOP = $F759

READ_HEADER_END = $F766

READ_HEADER_DONE = $F773

;; Reads the next block header, from tape or from the ROM filing system's ROMs, into <CFS_BLOCK_NAME>.
;;
;; In the ROM filing system "+" ends a ROM, and the next ROM is tried; while cataloguing a new line starts.
;; In: CFS_RFS_SWITCH = which filing system
;; Out:
;;   overflow = set when a header was read, clear when the ROMs ran out or tape high tone cut the header short
;;   zero = clear after a header
;;   X = after a header, the name's length, or &FF for a ROM's short header
;;   Y = 0 after a header
;;   CFS_HEADER_BAD = nonzero when the header's CRC failed
;; Uses: A, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Errors: "Bad ROM", "Escape"
;; See: <READ_TAPE_HEADER>, <ROM_BLOCK_START>
READ_HEADER = $F77B

READ_ROM_HEADER = $F780

READ_ROM_HEADER_NEXT_ROM = $F790

;; Reads the next byte of a header, from tape or a ROM, and adds it to the CRC.
;; Out: A = the byte, overflow = clear when tape high tone ended the header instead
;; Keeps: X, Y
;; Uses: CFS_BYTE_DONE, CFS_CRC, CFS_CRC_BITS
;; See: <WAIT_FOR_BYTE>, <ADD_TO_CRC>
READ_BYTE = $F797

READ_BYTE_WAIT = $F7AD

;; Adds a byte to the CRC in <CFS_CRC>: the CRC-16 of the tape format, with the polynomial &1021.
;;
;; The high byte takes the byte, then for each of eight bits the CRC shifts left, and when a bit leaves the top it
;; is exclusive-ORed with &0810 before the shift and has bit 0 set by it, together &1021.
;; In: A = the byte
;; Keeps: A, X, Y, carry, zero, negative, overflow
;; Uses: CFS_CRC_BITS
ADD_TO_CRC = $F7B0

ADD_TO_CRC_BIT = $F7B9

ADD_TO_CRC_SHIFT = $F7CA

ADD_TO_CRC_DONE = $F7D4

;; Gets <CASSETTE_INTERRUPT> ready to store the data of the block whose header has just been read.
;;
;; It starts state 4, reading the data, when the header was read and the block has data; otherwise it leaves the
;; reading idle.
;; In: overflow = set when the header was read
;; Out: X = the state
;; Uses: A, FS_SCRATCH+12
;; Entry: RECEIVE_DATA_MODE = with A = &FF to read the data and drop it, or 0 to store it
;; See: <CASSETTE_INTERRUPT>
RECEIVE_DATA = $F7D5

RECEIVE_DATA_MODE = $F7D7

RECEIVE_DATA_STATE = $F7E9

;; Writes a block to tape: the high tone, the header, the data, and their CRCs.
;;
;; Block 0 has five seconds of tone first, the others the gap in <CFS_GAP>. The name comes from
;; <CFS_SEARCH_NAME>, the rest of the header from <CFS_BLOCK_LOAD> on, with the spare bytes cleared, and the data
;; from <CFS_DATA_ADDRESS> or across the Tube. After the block it shows the catalogue line, and after the last block
;; of the file five more seconds of tone, the bell and the end of the line. <START_WRITING> has started the 6850.
;; In: CFS_BLOCK_LOAD..CFS_BLOCK_FLAGS = the header, CFS_SEARCH_NAME = the name
;; Out: negative = set when it was the file's last block
;; Uses: A, X, Y, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Errors: "Escape"
;; See: <WRITE_BYTE>, <SHOW_BLOCK_INFO>
WRITE_BLOCK = $F7EC

WRITE_BLOCK_CLEAR = $F7F1

WRITE_BLOCK_GAP = $F804

WRITE_BLOCK_HEADER = $F807

WRITE_BLOCK_NAME = $F815

WRITE_BLOCK_HEADER_REST = $F823

WRITE_BLOCK_DATA = $F83E

WRITE_BLOCK_DATA_BYTE = $F848

WRITE_BLOCK_END = $F855

WRITE_BLOCK_DONE = $F874

;; Writes a byte to tape and adds it to the CRC.
;; In: A = the byte
;; Out: A = the byte, zero = set when it is 0
;; Keeps: X, Y
;; Uses: CFS_BYTE, CFS_BYTE_DONE, CFS_CRC, CFS_CRC_BITS
;; Errors: "Escape"
;; See: <WRITE_BYTE>, <ADD_TO_CRC>
WRITE_BYTE_CRC = $F875

;; Writes the CRC in <CFS_CRC> to tape, the high byte first.
;; Keeps: X, Y
;; Uses: A, CFS_BYTE, CFS_BYTE_DONE
;; Errors: "Escape"
WRITE_CRC = $F87B

;; Writes a byte to tape: leaves it in <CFS_BYTE> and waits until the transmit interrupt has taken it.
;; In: A = the byte
;; Out: A = the byte, zero = set when it is 0
;; Keeps: X, Y
;; Uses: CFS_BYTE_DONE
;; Errors: "Escape"
;; Entry: WAIT_FOR_BYTE = only waits for the interrupt to take or deliver a byte, returning CFS_BYTE
;; See: <CASSETTE_INTERRUPT>
WRITE_BYTE = $F882

WAIT_FOR_BYTE = $F884

;; Waits 5.1 seconds, the high tone before a file's first block and after its last.
;; Out: X = 0
;; Uses: A, CFS_TIMEOUT
;; Errors: "Escape"
;; Entry: WAIT_GAP = waits for the gap in <CFS_GAP>, WAIT_TENTHS = waits A + 1 tenths of a second
;; See: <CFS_TIMEOUT>
WAIT_LEADER = $F892

WAIT_GAP = $F896

WAIT_TENTHS = $F898

WAIT_TENTHS_LOOP = $F89A

WAIT_TENTHS_FIELD = $F89D

;; Shows the catalogue line of the block whose header has just been read, starting a new line for a new file.
;;
;; A new file is block 0 or a block after a file's last; the line is left alone after a block error.
;; Uses: A, X, Y, CFS_ERRORS, CFS_LAST_FLAGS, CFS_FILE_LENGTH
;; Entry: SHOW_BLOCK_NEW_LINE = always starts a new line
;; See: <SHOW_BLOCK_INFO>
SHOW_BLOCK = $F8A9

SHOW_BLOCK_NEW_LINE = $F8B6

;; Shows a block's catalogue line, when messages are on: the name, the block number, and for the last block the
;; file's length and, with extended messages, its load and execution addresses, all in hexadecimal.
;;
;; The line starts with a carriage return alone, so each block's line overwrites the last until the file ends.
;; Characters in the name that do not print show as "?". The ROM filing system shows only the name unless
;; extended messages are on. The length is worked out into <CFS_FILE_LENGTH> as it is shown: the block number
;; plus the last block's length.
;; Uses: A, X, Y, CFS_FILE_LENGTH
;; Out: CFS_ERRORS = 0, CFS_LAST_FLAGS = the block's flag
;; See: <SHOW_BLOCK>, <PRINT_HEX>
SHOW_BLOCK_INFO = $F8B9

SHOW_BLOCK_NAME = $F8CD

SHOW_BLOCK_UNPRINTABLE = $F8DA

SHOW_BLOCK_CHARACTER = $F8DC

SHOW_BLOCK_PAD = $F8E2

SHOW_BLOCK_SPACE = $F8EB

SHOW_BLOCK_GAP = $F917

;; Prints a four-byte address from the block header in hexadecimal, the high byte first.
;; In: X = the offset of the address's high byte from <CFS_BLOCK_NAME>
;; Out: X = 4 less, Y = 0
;; Uses: A
PRINT_HEADER_ADDRESS = $F927

PRINT_HEADER_ADDRESS_LOOP = $F929

SHOW_BLOCK_DONE = $F933

;; Gets the tape ready to write: turns the motor on, starts the 6850 writing, and when messages are on asks for
;; RECORD and waits for RETURN.
;;
;; The ROM filing system cannot be written to, and gives "Bad command".
;; Uses: A, X, Y
;; Errors: "Bad command", "Escape"
;; See: <START_WRITING>
PROMPT_RECORD = $F934

PROMPT_RECORD_TAPE = $F93C

PROMPT_RECORD_WAIT = $F95D

;; Moves <CFS_DATA_ADDRESS> on by a page, to the next block's data.
;; Keeps: A, X, Y
NEXT_PAGE = $F96A

NEXT_PAGE_DONE = $F974

;; Prints a space, then a byte in hexadecimal.
;; In: A = the byte
;; Keeps: X, Y
;; Uses: A
;; See: <PRINT_HEX>
PRINT_SPACE_HEX = $F975

;; Prints a byte in hexadecimal, two digits.
;; In: A = the byte
;; Keeps: X, Y
;; Uses: A
;; Entry: PRINT_HEX_DIGIT = prints A's low nibble as a digit
PRINT_HEX = $F97A

PRINT_HEX_DIGIT = $F983

PRINT_HEX_DIGIT_WRITE = $F98E

;; Prints a space.
;; Out: A = " "
;; Keeps: X, Y
PRINT_SPACE = $F991

;; Checks for ESCAPE while the cassette filing system waits, and gives the "Escape" error if it has been pressed.
;;
;; While the filing system is being called for *EXEC or *SPOOL (<CASSETTE_CRITICAL>) escapes are left alone. Before
;; the error it ends any catalogue, releases the cassette and acknowledges the escape.
;; Keeps: A, X, Y, carry, zero, negative, overflow
;; Errors: "Escape"
CHECK_ESCAPE = $F995

CHECK_ESCAPE_DONE = $F99E

CHECK_ESCAPE_ERROR = $F9A0

;; Reads a block's data and checks the block, after its header: the name, the block number and both CRCs.
;;
;; A bad header is a "Data?" error, a block of another file "File?", one out of sequence "Block?", and data whose
;; CRC fails "Data?". Errors go to <BLOCK_ERROR>, which may abort, retry or carry on. <RECEIVE_DATA> has started
;; the data's reading.
;; In: Y = nonzero to show "Loading" first
;; Out: zero = set when the block is good or its error is ignored, clear to read it again
;; Uses: A, X, Y, FS_SCRATCH..FS_WORKSPACE+$0F, CFS_OUTPUT_HEADER..CFS_LAST_FLAGS
;; Errors: the block errors, "Escape"
;; Entry: CHECK_BLOCK = checks the block's number and CRCs, not its name, with X = 0 to report errors and carry on,
;;   or &FF to act on them as *OPT 2 says
;; See: <BLOCK_ERROR>, <SHOW_BLOCK>
LOAD_BLOCK = $F9B4

LOAD_BLOCK_CHECK = $F9C4

CHECK_BLOCK = $F9D9

CHECK_BLOCK_NUMBER = $F9E3

CHECK_BLOCK_WRONG = $F9F1

CHECK_BLOCK_ERROR = $F9F5

CHECK_BLOCK_READ = $FA04

;; Acts on a block error as *OPT 2 says: aborts with the error, or shows its message and asks to rewind the tape for
;; a retry, or carries on.
;;
;; It aborts when the filing system is being called for *EXEC or *SPOOL, or, with X = &FF, for any error in the
;; ROM filing system or when *OPT 2 says to; then it closes the *EXEC file, releases the cassette and jumps to the
;; error's BRK.
;; Otherwise it prints the error's text as a message, through <PRINT_CFS_MESSAGE>, which returns after the text,
;; to the BNE there. Messages on or off, that BNE reaches <BLOCK_ERROR_RETRY>: the return address's increment
;; leaves zero clear. "Block?" has no BNE and falls into it.
;; In: A/Y = the error's BRK (high byte in A), X = 0 to report the error and carry on, or &FF to act on it
;; Out: zero = set to carry on, clear to read the block again
;; Uses: A, X, Y, CFS_MESSAGE_POINTER, CFS_ERRORS
;; See: <DATA_ERROR>, <FILE_ERROR>, <BLOCK_NUMBER_ERROR>
BLOCK_ERROR = $FA18

BLOCK_ERROR_ABORT = $FA2C

BLOCK_ERROR_MESSAGE = $FA3C

BLOCK_ERROR_PUSH = $FA43

;; Prints the zero-terminated message that follows the JSR to it, when messages are on, and returns after it.
;; Out: A = 0, Y = 0
;; Keeps: X
;; Uses: CFS_MESSAGE_POINTER
;; Entry: PRINT_INLINE = prints the message when Y is nonzero, whatever the options
;; See: <CHECK_CFS_MESSAGES>
PRINT_CFS_MESSAGE = $FA46

PRINT_INLINE = $FA4A

PRINT_INLINE_NEXT = $FA52

PRINT_INLINE_CHARACTER = $FA58

PRINT_INLINE_END = $FA68

PRINT_INLINE_RETURN = $FA6F

;; Compares the name in the block header with the one searched for, ignoring the case of letters.
;;
;; An empty search name matches any file.
;; Out: zero = set when they match
;; Uses: A, X
;; See: <CFS_SEARCH_NAME>, <CFS_BLOCK_NAME>
COMPARE_NAMES = $FA72

COMPARE_NAMES_LOOP = $FA74

COMPARE_NAMES_END = $FA80

COMPARE_NAMES_CHARACTER = $FA81

COMPARE_NAMES_NEXT = $FA8B

COMPARE_NAMES_DONE = $FA8D

;; The "Data?" error: a header or data CRC failed.
;;
;; <BLOCK_ERROR> jumps to the BRK, or prints the text and continues at the BNE after it.
;; See: <BLOCK_ERROR>
DATA_ERROR = $FA8E

;; The "File?" error: a block of a file other than the one being read.
;; See: <BLOCK_ERROR>
FILE_ERROR = $FA99

;; The "Block?" error: a block other than the one expected next.
;; See: <BLOCK_ERROR>
BLOCK_NUMBER_ERROR = $FAA4

;; Finishes a block error that was not an abort: asks to rewind the tape for a retry, or carries on.
;;
;; With retries on, X = &FF and <CFS_ERRORS> nonzero (as <BLOCK_ERROR> leaves it), it resets the 6850, prints
;; "Rewind tape" and returns zero clear. Otherwise it ends the line, waits for the block's data to finish, and
;; returns zero set. For the ROM filing system that wait runs <CASSETTE_INTERRUPT>, which changes X.
;; In: X = 0 to carry on, &FF to act on *OPT 2
;; Out: zero = clear to read the block again
;; Uses: A, X, Y
;; Entry: BLOCK_ERROR_CONTINUE = ends the line and waits for the block to end
BLOCK_ERROR_RETRY = $FAAE

WAIT_BLOCK_END_DONE = $FAD2

BLOCK_ERROR_CONTINUE = $FAD3

;; Waits until <CASSETTE_INTERRUPT> has finished reading the block, feeding it the bytes in the ROM filing system.
;; Out: A = 0, zero = set
;; Uses: X, Y, FS_SCRATCH..FS_WORKSPACE+$0F
;; Errors: "Escape"
WAIT_BLOCK_END = $FAD6

;; Stops the tape at the end of an operation: rings the bell if messages are on, then releases the cassette.
;; Uses: A, X, Y
;; See: <RELEASE_CASSETTE>
STOP_TAPE = $FAE8

;; Gives the 6850 back to RS-423: turns the motor off, restores the serial ULA, and resets the 6850 to its RS-423
;; setting.
;;
;; When the data address is in the second processor it first makes the Tube's release call, through <CALL_TUBE>,
;; which claims the Tube before it. <RS423_TIMEOUT> is left 0, as if RS-423 had timed out.
;; Uses: A, X, Y
;; Entry: RESTORE_SERIAL = without the Tube or the motor
;; See: <CLAIM_SERIAL>, <RESTORE_ACIA>
RELEASE_CASSETTE = $FAF2

RESTORE_SERIAL = $FAFC

;; Resets the 6850 and sets it from <ACIA_CONTROL_COPY>, the RS-423 setting.
;; Keeps: X, Y, interrupt
;; Uses: A
;; Entry: RESTORE_ACIA_LOCKED = with the flags already pushed
RESTORE_ACIA = $FB0A

RESTORE_ACIA_LOCKED = $FB0B

CLAIM_SERIAL_BUSY = $FB14

;; Sets up a sequential file operation: its options, the low nibble of <CFS_OPTIONS>, and the gap between blocks
;; from <CFS_BLOCK_GAP>; then claims the 6850.
;;
;; A gap of 0, which *OPT 3 cannot set, falls into <SET_LOAD_SAVE_OPTIONS> instead.
;; Uses: A
;; Keeps: X, Y
;; See: <CLAIM_SERIAL>
SET_SEQUENTIAL_OPTIONS = $FB1A

;; Sets up a LOAD or SAVE: its options, the high nibble of <CFS_OPTIONS>, and the gap between blocks; then claims
;; the 6850.
;; Uses: A
;; Keeps: X, Y
;; Entry: SET_GAP = sets the gap from A
;; See: <CLAIM_SERIAL>
SET_LOAD_SAVE_OPTIONS = $FB27

SET_GAP = $FB2F

;; Claims the 6850 for the cassette from RS-423, waiting while RS-423 is busy or has not timed out, and resets it.
;;
;; It enables interrupts, and gives up without the 6850 if ESCAPE is pressed, which the next <CHECK_ESCAPE> reports.
;; Out: RS423_TIMEOUT = 1, the cassette's
;; Uses: A
;; Keeps: X, Y
;; See: <RELEASE_CASSETTE>
CLAIM_SERIAL = $FB31

;; Resets the 6850 (a master reset), stopping it.
;; Out: A = 3
;; Keeps: X, Y
RESET_ACIA = $FB46

;; Starts the 6850 writing to tape, its transmit interrupt sending <CFS_BYTE>.
;; Uses: A
;; Keeps: X, Y
START_TRANSMITTING = $FB4A

;; Starts the 6850 reading from tape, its receive interrupt stepping <CASSETTE_INTERRUPT>.
;;
;; First it turns the serial ULA's motor bit off for about 0.6 ms and back on.
;; Out: X = 0
;; Uses: A
;; Keeps: Y
;; Entry:
;;   SET_ACIA_SPEED = sets the 6850 to A ORed with the tape speed; keeps X, Y
;;   SET_ACIA = sets the 6850 to A; keeps X, Y
START_RECEIVING = $FB50

START_RECEIVING_DELAY = $FB57

SET_ACIA_SPEED = $FB63

SET_ACIA = $FB65

;; Sets <CFS_WANTED_BLOCK> to the block after the one whose header was read.
;; Out: X/Y = that block's number
;; Keeps: A
SET_NEXT_BLOCK = $FB69

SET_NEXT_BLOCK_HIGH = $FB75

;; Clears <CFS_CRC> and <CFS_BYTE_DONE>, ready for a block.
;; Out: Y = 0
;; Keeps: A, X
;; Entry: SET_CRC = sets the CRC to Y
CLEAR_CRC_AND_FLAG = $FB78

SET_CRC = $FB7C

;; Copies a zero-terminated name from the cassette workspace in page 3 to <CFS_SEARCH_NAME>.
;; In: X = the name's offset in page 3, less one
;; Out: A = 0, Y = the name's length
;; Uses: X
COPY_SEARCH_NAME = $FB81

COPY_SEARCH_NAME_LOOP = $FB83

;; Turns the cassette motor on for writing, with OSBYTE &89.
;; Uses: A, X, Y
;; Entry: MOTOR_ON = turns it on with Y = 0 to write or nonzero to read, SET_MOTOR = turns it off (X = 0) or on
;;   (X = 1), as <CFS_MOTOR_MODE> says
MOTOR_ON_WRITING = $FB8E

MOTOR_ON = $FB90

SET_MOTOR = $FB95

;; Checks that a handle is the cassette filing system's and open, for OSBGET, OSBPUT and OSFSC 1.
;;
;; The handles are 1 for input and 2 for output, or 3 for input in the ROM filing system, which has no output.
;; In: Y = the handle, A = the <CFS_STATUS> bits it may be (CFS_INPUT_OPEN, CFS_OUTPUT_OPEN or both)
;; Out: carry = set
;; Uses: A, Y, FS_SCRATCH+12
;; Errors: "Channel"
;; Entry: CHANNEL_ERROR = gives the "Channel" error
CHECK_HANDLE = $FB9C

CHECK_HANDLE_OPEN = $FBAF

CHANNEL_ERROR = $FBB1

;; Starts a load's transfer across the Tube, when the data goes to the second processor.
;; Uses: A, X, Y
;; Entry: START_TUBE_TRANSFER = starts the transfer or Tube call in A instead
;; See: <CALL_TUBE>, <CHECK_TUBE_ADDRESS>
START_TUBE_LOAD = $FBBB

START_TUBE_TRANSFER = $FBBD

;; Claims the Tube for the filing system, waiting until it is free, then makes a Tube call.
;; In: A = the call, X/Y = its control block, the four-byte address
;; Uses: A, X, Y
;; See: <TUBE_TRANSFER>
CALL_TUBE = $FBC7

CALL_TUBE_CLAIM = $FBCA

;; Checks whether <CFS_DATA_ADDRESS> is in the second processor: a Tube is fitted and the address's high half is not
;; &FFFF.
;; In: A = a byte to keep
;; Out: X = that byte, zero = set when the address is in this machine, A = &80 when not
;; Keeps: Y
CHECK_TUBE_ADDRESS = $FBD3

CHECK_TUBE_ADDRESS_DONE = $FBE1

;; Starts the 6850 for writing to tape: turns the motor on, sets the 6850 without interrupts, waits for its
;; transmit register to be empty, and sends &AA.
;; Uses: A
;; Keeps: X, Y
;; Errors: "Escape"
;; See: <START_TRANSMITTING>
START_WRITING = $FBE2

START_WRITING_WAIT = $FBEF

START_WRITING_DONE = $FBFE

;; The copyright notice and credits, at &FC00-&FEFD.
;;
;; FRED, JIM and SHEILA cover &FC00-&FEFF, so the processor never reads these bytes; they are there for anyone who
;; reads the ROM chip itself. The notice begins with "(C)", as a paged ROM's does, though nothing in the MOS looks for
;; it here and there is no zero before it: a paged ROM's copyright offset points to a zero, then "(C)", which is
;; what <RESET_CHECK_COPYRIGHT> compares.
;; See: <FRED>, <JIM>, <SHEILA>
CREDITS = $FC00

;; &FDFE-&FDFF, an address in the 1 MHz bus's paged memory that reset may call
JIM_VECTOR = $FDFE

;; Two bytes that hold &D9CD, the address of <RESET>, just below <EXTENDED_VECTOR_ENTRIES>. SHEILA hides them, and
;; nothing reads them.
RESET_ADDRESS_COPY = $FEFE

;; The extended vector entries: 27 calls to <EXTENDED_VECTOR_HANDLER>, one for each vector in page two.
;;
;; A paged ROM claims a vector by pointing it here, at &FF00 + 3 * n for vector n (USERV is 0 and IND3V 26), and
;; storing the address of its routine and its own ROM number at <EXTENDED_VECTORS> + 3 * n. A call through the vector
;; reaches the entry's JSR, which leaves the entry's address plus two on the stack: <EXTENDED_VECTOR_HANDLER> uses its
;; low byte, 3 * n + 2, to find the vector's three bytes.
;; See: <EXTENDED_VECTOR_HANDLER>, <EXTENDED_VECTORS_ADDRESS>
EXTENDED_VECTOR_ENTRIES = $FF00

;; Calls a vector's routine in a paged ROM: selects the ROM, jumps to the routine with the caller's registers and
;; flags, and puts the ROM that was selected back when the routine returns.
;;
;; It builds a frame on the stack below the entry's return address: five bytes of space, then the flags, A, X and Y.
;; Into the space it writes, from the top, the ROM selected now, &FF88 (the address before
;; <EXTENDED_VECTOR_RETURN>), and the routine's address. Pulling Y, X and A and then an RTI restores the flags and
;; starts the routine, whose RTS returns to <EXTENDED_VECTOR_RETURN>.
;; In: STACK = the entry's address + 2, from its JSR; A, X, Y = the vector call's
;; Out: A, X, Y = as the vector's routine returns them
;; See: <EXTENDED_VECTOR_ENTRIES>, <EXTENDED_VECTOR_RETURN>, <EXTENDED_VECTORS>
EXTENDED_VECTOR_HANDLER = $FF51

;; Where a paged ROM's vector routine returns: puts back the ROM that was selected before the call and returns to the
;; vector's caller with the routine's registers and flags.
;;
;; The stack holds the ROM to restore, then the return address of the entry's JSR, which is no longer needed, then
;; the vector caller's return address. The routine's A and flags are copied over the unneeded address, so the last
;; pulls restore the ROM, A and the flags in turn.
;; In: A, X, Y = as the routine returns them, with its flags
;; Keeps: A, X, Y
;; See: <EXTENDED_VECTOR_HANDLER>
EXTENDED_VECTOR_RETURN = $FF89

;; The default contents of the vectors the MOS has no routine for: an RTS.
;; See: <DEFAULT_VECTORS>
UNUSED_VECTOR = $FFA6

;; OSBYTE &9D: writes the byte in X to the file whose handle is in Y, through OSBPUT. A Tube host uses it for a fast
;; BPUT.
;;
;; OSBYTE calls its routines with carry set, so the branch is always taken.
;; In: X = the byte, Y = the file handle, carry = set
;; See: <OSBPUT>
FAST_BPUT = $FFA7

;; OSBYTE &92: reads a byte of FRED, the 1 MHz bus's device page.
;; In: X = the offset in FRED
;; Out: Y = the byte
;; See: <READ_JIM>, <READ_SHEILA>
READ_FRED = $FFAA

;; OSBYTE &94: reads a byte of JIM, the 1 MHz bus's paged memory.
;; In: X = the offset in JIM
;; Out: Y = the byte
;; See: <READ_FRED>, <READ_SHEILA>
READ_JIM = $FFAE

;; OSBYTE &96: reads a byte of SHEILA, the BBC's own hardware.
;; In: X = the offset in SHEILA
;; Out: Y = the byte
;; See: <READ_FRED>, <READ_JIM>
READ_SHEILA = $FFB2

;; The length of <DEFAULT_VECTORS>, in bytes, as the Advanced User Guide documents it at &FFB6.
;; See: <DEFAULT_VECTORS_ADDRESS>
DEFAULT_VECTORS_LENGTH = $FFB6

;; The address of <DEFAULT_VECTORS>, as the Advanced User Guide documents it at &FFB7, for software that restores
;; the vectors.
;; See: <DEFAULT_VECTORS_LENGTH>
DEFAULT_VECTORS_ADDRESS = $FFB7

;; OSRDRM: reads a byte from a paged ROM.
;; In: Y = the ROM, ROM_POINTER = the address
;; Out: A = the byte
;; See: <OSRDRM_HANDLER>
OSRDRM = $FFB9

;; VDUCHR: sends a character to the VDU driver, whatever OSWRCH's destinations.
;; In: A = the character
;; See: <VDU_DRIVER>
VDUCHR = $FFBC

;; OSEVEN: raises an event, calling EVNTV if the event is enabled.
;; In: Y = the event number
;; See: <OSEVEN_HANDLER>, <EVNTV>
OSEVEN = $FFBF

;; GSINIT: starts reading a string from the text at TEXT_POINTER + Y, for <GSREAD>.
;; See: <GSINIT_HANDLER>
GSINIT = $FFC2

;; GSREAD: reads the next character of a string that <GSINIT> started, decoding | escapes.
;; See: <GSREAD_HANDLER>
GSREAD = $FFC5

;; NVRDCH: OSRDCH that does not go through RDCHV.
;; See: <RDCHV_DEFAULT>
NVRDCH = $FFC8

;; NVWRCH: OSWRCH that does not go through WRCHV.
;; See: <WRCHV_DEFAULT>
NVWRCH = $FFCB

;; OSFIND: opens or closes a file, through FINDV.
;; See: <FINDV>
OSFIND = $FFCE

;; OSGBPB: reads or writes a group of bytes, through GBPBV. The cassette filing system has no routine for it.
;; See: <GBPBV>
OSGBPB = $FFD1

;; OSBPUT: writes a byte to a file, through BPUTV.
;; See: <BPUTV>
OSBPUT = $FFD4

;; OSBGET: reads a byte from a file, through BGETV.
;; See: <BGETV>
OSBGET = $FFD7

;; OSARGS: reads or writes a file's arguments, through ARGSV.
;; See: <ARGSV>
OSARGS = $FFDA

;; OSFILE: loads or saves a whole file, through FILEV.
;; See: <FILEV>
OSFILE = $FFDD

;; OSRDCH: reads a character from the current input stream, through RDCHV.
;; See: <RDCHV>
OSRDCH = $FFE0

;; OSASCI: writes a character, writing a carriage return as a line feed and a carriage return.
;; In: A = the character
;; See: <OSNEWL>, <OSWRCH>
OSASCI = $FFE3

;; OSNEWL: writes a line feed and a carriage return.
;; Out: A = &0D
;; See: <OSASCI>, <OSWRCR>
OSNEWL = $FFE7

;; Writes a carriage return. Not one of the documented calls, but where <OSNEWL> and <OSASCI> finish.
;; Out: A = &0D
OSWRCR = $FFEC

;; OSWRCH: writes a character to the current output streams, through WRCHV.
;; In: A = the character
;; See: <WRCHV>, <NVWRCH>
OSWRCH = $FFEE

;; OSWORD: an OS call with a parameter block, through WORDV.
;; In: A = the call, X = the parameter block's address, low byte, Y = its high byte
;; See: <WORDV>, <OSBYTE>
OSWORD = $FFF1

;; OSBYTE: an OS call with byte parameters, through BYTEV.
;; In: A = the call, X = its first parameter, Y = its second
;; See: <BYTEV>, <OSWORD>
OSBYTE = $FFF4

;; OSCLI: interprets a command line, through CLIV.
;; In: X = the command's address, low byte, Y = its high byte; the command ends with a carriage return
;; See: <CLIV>
OSCLI = $FFF7

;; The 6502's NMI, reset and IRQ vectors. An NMI runs the routine in page &0D that the NMI's owner (a disc or network
;; filing system) puts there; an IRQ or BRK goes to <IRQ_ENTRY>.
;; See: <NMI_ROUTINE>, <RESET>, <IRQ_ENTRY>
HARDWARE_VECTORS = $FFFA

