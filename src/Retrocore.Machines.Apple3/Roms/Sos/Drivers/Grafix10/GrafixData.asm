; ---------------------------------------------------------------------------------------------------------------------
; The device information block and the defaults
; ---------------------------------------------------------------------------------------------------------------------

;; The device information block (DIB) for .GRAFIX.
GRAFIX_DIB:
    .word $0000                             ; the link to the next DIB: none
    .word GRAFIX_MAIN                       ; the entry point
    .byte 7                                 ; the name's length
    .byte ".GRAFIX        "
    .byte $80                               ; the DIB flags: the device is active
    .byte $00                               ; the slot number
    .byte $00                               ; the unit number
    .byte DEVTYPE
    .byte SUBTYPE
    .byte $00
    .word $0000                             ; the number of blocks: none, a character device
    .word MANID
    .word RELEASE

;; The configuration block's length, which the System Configuration Program reads.
CNFGBLK:
    .word DCB_LEN

;; The configuration block: the settings a reset (<CONTROL_RESET>) and D_OPEN start from, laid out as <STATE> up to the
;; color operator table, which <RESET_COLORS> fills.
DCB:
    .byte 0                                 ; the graphics mode: 280 by 192, black and white
    .byte 0                                 ; the transfer mode: store
    .word 0, 0                              ; the pen: X, Y
    .word 0, 279, 0, 191                    ; the viewport: left, right, bottom, top
    .byte 15                                ; the pen color: white
    .byte 0                                 ; the fill color: black
    .byte $00, $0C, $00                     ; the character set: $0C00 without extended addressing, the system's
    .byte 7, 8                              ; the character cell: width, height

;; The length of the configuration block: 21 bytes.
DCB_LEN = * - DCB

;; The driver's zero page from <ROW>, kept here between requests (<LOAD_ZPAGE>, <SAVE_ZPAGE>). It starts with
;; <ROW> at the bottom row of the screen in mode 0 and <SOURCE> at the system character set.
ZPSAVE:
    .word $3FD0
    .word $0C00
    .res 9
    .assert * - ZPSAVE = ZPSAVE_LEN, "A byte for each that LOAD_ZPAGE brings back."

; ---------------------------------------------------------------------------------------------------------------------
; Zero page: the current dot and settings, kept in ZPSAVE between requests
; ---------------------------------------------------------------------------------------------------------------------

;; The address of the current dot's screen row, in one of the mode's two pages; extended addressing reaches the
;; graphics pages. <OTHER_PAGE> moves it to the other page and back.
ROW = $CA

;; The character set or block of dots being drawn, through extended addressing.
SOURCE = $CC

;; The screen layout, the graphics mode's low two bits: 0 = 280 black and white, 1 = 280 color, 2 = 560, 3 = 140.
SCREENTYPE = $CE

;; The transfer mode's operation: bits 7 and 6 = %00 store, %01 OR, %10 XOR, %11 BIC.
OPERATION = $CF

;; Bit 7 set = BIC: invert the color before the operation; bit 6 set = the color operator table has changed.
DRAWFLAGS = $D0

;; What <DRAW_BITMAP> knows of characters. Bit 7 set = the character set is not the system's, bit 6 set = Character Set
;; was used in graphics mode 3, both from <XFERMODE>. Bit 0 set = a character is being drawn, not a block; bit 1 counts
;; its rows.
CHARFLAGS = $D1

;; The high byte of the mode's first screen page (<PAGE_TABLE>). The second page is 8K after it.
PAGE = $D2

;; The byte of the row that holds the current dot.
COLUMN = $D3

;; The current dot's bits in its byte. In mode 3, its bits in the first page's byte, and bit 7 set when that byte is the
;; one after <COLUMN>.
MASK = $D4

;; Mode 3: the current dot's bits in the second page's byte.
MASK2 = $D5

;; Mode 3: which of the seven dots of a four-byte group the current dot is, as $F9-$FF.
PHASE = $D6

;; The number of zero-page bytes from <ROW> kept in <ZPSAVE>.
ZPSAVE_LEN = $0D

; ---------------------------------------------------------------------------------------------------------------------
; Zero page: work areas
; ---------------------------------------------------------------------------------------------------------------------

;; A difference or other 16-bit work value.
DIFF = $D7

;; <TRACE_LINE>: bit 7 set = the line goes up the screen, bit 6 set = it goes left.
LINE_DIR = $D7

;; Mode 1: bit 0 set = <OPERATE> takes the screen color from the color byte's background nibble, clear = foreground.
NIBBLE = $D8

;; <TRACE_LINE>: the distance up or down, in rows.
LINE_DY = $D9

;; <TRACE_LINE>: the distance across, a 16-bit count of dots.
LINE_DX = $DB

;; <TRACE_LINE>: the number of dots left to draw.
STEPS = $DF

;; <TRACE_LINE>: the error term between the two directions.
LINE_ERR = $E1

;; <FIND_EDGE>: the bits shifted out when halving the X sum.
ROUNDX = $D9

;; <FIND_EDGE>: the bits shifted out when halving the Y sum.
ROUNDY = $DB

;; <FIND_EDGE>: the edges that <SEG_A> is past and <SEG_B> is not, as bits 4-7 of an <OUTCODE>.
INSIDE = $DD

;; <COPY_POINT>: the number of bytes left to copy.
COPYCOUNT = $DE

;; The points of <CLIP_LINE>, five bytes each: X, Y and the <OUTCODE>.
POINTS = $DF

;; The near end of the segment <FIND_EDGE> halves.
SEG_A = POINTS + 0

;; The far end of the segment <FIND_EDGE> halves.
SEG_B = POINTS + 5

;; The middle of the segment.
MIDPOINT = POINTS + 10

;; The line's start: X, Y and the outcode.
LINE_START = POINTS + 15

;; The line's end: X, Y and the outcode.
LINE_END = POINTS + 20

;; <OPERATE>: the screen color. It is <LASTBIT>'s byte, which <DRAW_BITMAP> still needs.
SCRNCOLOR = $DA

;; Mode 3: the current dot's color bits in its first-page byte.
PAGEA_BITS = $DD

;; <CLEAR_VIEWPORT>: the dots left in the row: the low byte, then how many times more to count 256.
DOTS = $EE

;; <CLEAR_VIEWPORT>: the rows left.
ROWS = $F2

;; <DRAW_BITMAP> and <CLEAR_VIEWPORT>: the X of the first dot of each row, with <BMY> a point for <SET_ROW> and
;; <SET_COLUMN>.
BMX = LINE_END

;; <DRAW_BITMAP> and <CLEAR_VIEWPORT>: the Y of the row being drawn.
BMY = LINE_END + 2

;; <DRAW_BITMAP>: the bit of the first visible dot.
FIRSTBIT = $D9

;; <DRAW_BITMAP>: the bit after the last visible dot.
LASTBIT = $DA

;; <DRAW_BITMAP>: the byte of each source row holding the first visible dot.
FIRSTBYTE = $DB

;; <DRAW_BITMAP>: the byte holding the dot after the last visible one.
LASTBYTE = $DC

;; <DRAW_BITMAP>: the source byte being drawn.
BYTEINDEX = $E4

;; <DRAW_BITMAP>: the bit being drawn.
BITINDEX = $E5

;; <DRAW_BITMAP>: the source byte, shifted to the bit being drawn.
SRCBITS = $E6

; ---------------------------------------------------------------------------------------------------------------------
; The current settings: the status table, which starts laid out as the configuration block
; ---------------------------------------------------------------------------------------------------------------------

;; The graphics mode, 0-7: the status table's first byte (<STATE>).
GMODE:
    .byte 0

;; The transfer mode, 0-3: store, OR, XOR, BIC.
;;
;; The driver keeps flags of its own in the high bits: bit 7 set = the color operator table has changed
;; (<SET_COLORS>), bit 6 = the character set is not the system's, bit 5 = Character Set was used in graphics mode 3
;; (<SET_FONT>).
XFERMODE:
    .byte 0

;; The pen's X, a signed 16-bit dot position.
PENX:
    .word 0

;; The pen's Y, a signed 16-bit row from the bottom of the screen.
PENY:
    .word 0

;; The viewport's left edge.
VPLEFT:
    .word 0

;; The viewport's right edge.
VPRIGHT:
    .word 279

;; The viewport's bottom edge.
VPBOTTOM:
    .word 0

;; The viewport's top edge.
VPTOP:
    .word 191

;; The pen color, 0-15.
PENCOLOR:
    .byte 15

;; The fill color, 0-15: for clearing the viewport and for the 0 bits of characters and blocks, except in mode 1.
FILLCOLOR:
    .byte 0

;; The character set's address: low, high and X-byte; $0C00 with an X-byte under $80 is the system character set.
FONT:
    .byte $00, $0C, $00

;; The character cell's width in dots.
CHARWIDTH:
    .byte 7

;; The character cell's height in rows.
CHARHEIGHT:
    .byte 8

;; The color operator table: for each pen color, 8 bytes holding the result for each screen color, two to a byte,
;; the even color in the high nibble.
COLORTABLE:
    DEFAULT_COLORS

;; The status table Preserve Status Table returns and Restore Status Table takes: <GMODE> to the end of
;; <COLORTABLE>, <STATE_LEN> bytes.
STATE = GMODE

;; The length of <STATE>: 149 bytes.
STATE_LEN = * - STATE

; ---------------------------------------------------------------------------------------------------------------------
; Variables
; ---------------------------------------------------------------------------------------------------------------------

;; Bit 7 set = the device is open.
OPENFLG:
    .byte $00

;; A bit for each pen color 0-7 whose row of the color operator table has changed (bit 0 for color 0). <OPERATE> takes
;; it for colors 8-15's.
COLORS_LOW:
    .byte $00

;; A bit for each pen color 8-15 whose row has changed (bit 0 for color 8). <OPERATE> takes it for colors 0-7's.
COLORS_HIGH:
    .byte $00

;; The bytes in a row of a character.
CHARROW:
    .byte 1

;; The control code waiting for its bytes, or 0.
PENDING:
    .byte $00

;; The number of bytes of the pending control code taken so far, the code included.
ARGINDEX:
    .byte $00

;; The bytes that follow the pending control code.
ARGS:
    .res 32

; The block of dots to draw, as Drawblock's bytes have it: DRAWBLOCK leaves it there, and DRAW_CHAR puts a character's.

;; The bytes in each row of the source.
BM_ROWBYTES = ARGS + 3

;; The dots to skip at the start of each source row.
BM_SKIPX = ARGS + 5

;; The rows to skip at the top of the source.
BM_SKIPY = ARGS + 7

;; The width of the block in dots. <DRAW_BITMAP> makes it the source dot after the last one to draw.
BM_WIDTH = ARGS + 9

;; The height of the block in rows. <DRAW_BITMAP> makes it the screen row to stop at.
BM_HEIGHT = ARGS + 11

;; <CLEAR_VIEWPORT>: the viewport's width, as <DOTS> starts each row.
CLRWIDTH:
    .word 0

; ---------------------------------------------------------------------------------------------------------------------
; Tables
; ---------------------------------------------------------------------------------------------------------------------

;; The low bytes of the largest X of each screen layout (<SCREENTYPE>).
XLIMIT_LO:
    .byte <279, <279, <559, <139

;; The high bytes of the largest X of each screen layout.
XLIMIT_HI:
    .byte >279, >279, >559, >139

;; For each group of eight screen rows, the bits of the rows' address high byte, before the page and the row
;; within the group.
ROWHI:
.repeat 24, GROUP
    .byte (GROUP & 7) >> 1
.endrepeat

;; For each group of eight screen rows, the low byte of the rows' address.
ROWLO:
.repeat 24, GROUP
    .byte ((GROUP & 1) << 7) + (GROUP >> 3) * $28
.endrepeat

;; The high byte of each graphics mode's first screen page.
PAGE_TABLE:
    .byte $20, $20, $20, $20, $40, $60, $60, $60

;; Mode 3: each of the seven dots of a group's bits in its first-page byte. Bit 7 set = that byte is the group's next
;; one.
PIXEL140_A:
    .byte $0F, $70, $00, $83, $3C, $40, $00

;; Mode 3: each of the seven dots of a group's bits in its second-page byte.
PIXEL140_B:
    .byte $00, $01, $1E, $60, $00, $07, $78

;; The bit for each of a byte's dots, and for each of eight colors (<COLORS_LOW>).
BITMASKS:
    .byte $01, $02, $04, $08, $10, $20, $40, $80

;; The row-group bits of a row address's high byte, for BIT.
GROUP_BITS:
    .byte $03

;; The bit above them.
THIRD_BIT:
    .byte $04

;; The bits of a row address's high byte that count the rows within a group of eight, for BIT.
LINE_BITS:
    .byte $1C
