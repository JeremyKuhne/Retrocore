;; SIO'S TIMES AND THE DISPLAY MODES' TABLES ($EE11-$EEBB)
;;
;; The cassette's times for each video standard, NTSC then PAL, by PALNTS. Then the display modes' tables, one byte for
;; each GRAPHICS mode 0-15 in each: the memory a screen takes, its display list's lines, ANTIC's mode, its rows and
;; columns, and how a column becomes a byte and a pixel. Then the pixel masks.
;;
;; The leaders are counted in vertical blanks, so PAL, at 50 a second rather than 60, counts five sixths as many for the
;; same time; and a PAL frame has 312 lines, not 262, so VCOUNT counts 156 line pairs a frame, not 131.

SIO_NTSC_LINE_PAIRS = 131           ;; the line pairs in an NTSC frame, as VCOUNT counts them
SIO_PAL_LINE_PAIRS = 156            ;; the line pairs in a PAL frame
MODE_COUNT = 16                     ;; the GRAPHICS modes the display handler opens, 0-15

;; The tone written before a record with normal gaps, in vertical blanks (3 seconds).
SIO_WRITE_LEADERS:
    .byte 180, 150

;; The tape skipped before reading a record with normal gaps, in vertical blanks (2 seconds).
SIO_READ_LEADERS:
    .byte 120, 100

;; The tone written before a record with short gaps, in vertical blanks.
SIO_WRITE_SHORT_LEADERS:
    .byte 15, 13

;; The tape skipped before reading a record with short gaps, in vertical blanks.
SIO_READ_SHORT_LEADERS:
    .byte 10, 8

;; The line pairs in a frame, as VCOUNT counts them.
SIO_FRAME_LINE_PAIRS:
    .byte SIO_NTSC_LINE_PAIRS, SIO_PAL_LINE_PAIRS

;; The line pairs from the vertical blank, where RTCLOK counts up, to the frame's end.
;; See: <SIO_VBLANK_LINE>
SIO_BAUD_ADJUST:
    .byte SIO_NTSC_LINE_PAIRS - SIO_VBLANK_LINE, SIO_PAL_LINE_PAIRS - SIO_VBLANK_LINE

;; The screen memory each display mode takes, in 40-byte units, which the screen's open reserves below RAMTOP.
;;
;; GRAPHICS 0 takes its 24 lines. Each other mode takes its rows of pixels or characters and 160 bytes more for a split
;; screen's text window, whether or not it is split; GRAPHICS 8-11 and 15 also reserve 16 bytes more, so that the 4K
;; boundary the screen crosses falls between two lines.
;; See: <MODE_LINE_SHIFTS>, <MODE_ROWS>
MODE_MEMORY_SIZES:
    .byte 24, 16, 10, 10, 16, 28, 52, 100, 196, 196, 196, 196   ; GRAPHICS 0-11
    .byte 28, 16, 100, 196                                      ; GRAPHICS 12-15
    .assert * - MODE_MEMORY_SIZES = MODE_COUNT, "Each display mode has a size."

;; The number of mode lines in each display mode's display list after the first one, which loads the screen's
;; address, for a full screen and then (from offset MODE_COUNT) for a split screen.
;;
;; GRAPHICS 8-11 and 15 load the address again at the 4K boundary, after 93 more lines; their counts are the lines after
;; that. A split screen's four text lines follow these.
;; See: <MODE_ANTIC_CODES>
MODE_LINE_COUNTS:
    .byte 23, 23, 11, 23, 47, 47, 95, 95, 97, 97, 97, 97        ; full screen, GRAPHICS 0-11
    .byte 23, 11, 191, 97                                       ; GRAPHICS 12-15
    .byte 19, 19, 9, 19, 39, 39, 79, 79, 65, 65, 65, 65         ; split screen, GRAPHICS 0-11
    .byte 19, 9, 159, 65                                        ; GRAPHICS 12-15
    .assert * - MODE_LINE_COUNTS = 2 * MODE_COUNT, "Each display mode has two line counts."

;; ANTIC's mode for each display mode, the instruction its display list repeats.
;;
;; GRAPHICS 9-11 are ANTIC's mode $F, with GTIA's modes selected in PRIOR (GPRIOR).
MODE_ANTIC_CODES:
    .byte $02, $06, $07, $08, $09, $0A, $0B, $0D, $0F, $0F, $0F, $0F   ; GRAPHICS 0-11
    .byte $04, $05, $0C, $0E                                    ; GRAPHICS 12-15
    .assert * - MODE_ANTIC_CODES = MODE_COUNT, "Each display mode has an ANTIC mode."

;; Nonzero for the display modes whose display list ends at the top of a fresh page, below the screen's, so that
;; the longer list doesn't cross a 1K boundary, which ANTIC can't follow.
MODE_LIST_PAGES:
    .byte 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1                    ; GRAPHICS 0-11
    .byte 0, 0, 1, 1                                            ; GRAPHICS 12-15
    .assert * - MODE_LIST_PAGES = MODE_COUNT, "Each display mode has a page flag."

;; How many times to double 5 for each display mode's bytes per line: 3 for 40, 2 for 20 and 1 for 10.
;; See: <SCREEN_LOCATE>
MODE_LINE_SHIFTS:
    .byte 3, 2, 2, 1, 1, 2, 2, 3, 3, 3, 3, 3                    ; GRAPHICS 0-11
    .byte 3, 3, 2, 3                                            ; GRAPHICS 12-15
    .assert * - MODE_LINE_SHIFTS = MODE_COUNT, "Each display mode has a line length."

;; The number of columns in each display mode, the low byte for GRAPHICS 8's 320.
;; See: <SCREEN_CHECK_CURSOR>, <SCREEN_ADVANCE>
MODE_COLUMNS:
    .byte 40, 20, 20, 40, 80, 80, 160, 160, <320, 80, 80, 80    ; GRAPHICS 0-11
    .byte 40, 40, 160, 160                                      ; GRAPHICS 12-15
    .assert * - MODE_COLUMNS = MODE_COUNT, "Each display mode has a column count."

;; The number of rows in each display mode, for a full screen.
;; See: <SCREEN_CHECK_CURSOR>, <SCREEN_NEW_LINE>
MODE_ROWS:
    .byte 24, 24, 12, 24, 48, 48, 96, 96, 192, 192, 192, 192    ; GRAPHICS 0-11
    .byte 24, 12, 192, 192                                      ; GRAPHICS 12-15
    .assert * - MODE_ROWS = MODE_COUNT, "Each display mode has a row count."

;; How far to shift a column right for its byte in the line in each display mode: 0 for one character or pixel a
;; byte, 1 for two pixels, 2 for four and 3 for eight.
;;
;; GRAPHICS 15's is the first byte of <PIXEL_MASKS>, which that table doesn't use.
;; See: <SCREEN_LOCATE>, <PIXEL_MASKS>
MODE_PIXEL_SHIFTS:
    .byte 0, 0, 0, 2, 3, 2, 3, 2, 3, 1, 1, 1                    ; GRAPHICS 0-11
    .byte 0, 0, 3                                               ; GRAPHICS 12-14

;; The masks of a pixel in its byte, indexed by 2 to the power of the mode's pixel shift, plus the pixel's place in
;; the byte from the left.
;;
;; Its first entry is GRAPHICS 15's pixel shift; then one pixel a byte, two, four and eight. The eight one-bit masks are
;; also <BIT_MASKS>.
;; See: <SCREEN_LOCATE>, <MODE_PIXEL_SHIFTS>, <PIXEL_COLUMN_MASKS>
PIXEL_MASKS:
    .byte 2                             ; GRAPHICS 15's pixel shift
    .byte %11111111                     ; one pixel a byte
    .byte %11110000, %00001111          ; two pixels
    .byte %11000000, %00110000, %00001100, %00000011   ; four pixels
    .assert * - MODE_PIXEL_SHIFTS = MODE_COUNT + 7, "The two tables share a byte."

;; The masks of each bit of a byte, from bit 7 down to bit 0: the last eight <PIXEL_MASKS>, for eight pixels a
;; byte, and the masks of TABMAP's and LOGMAP's bits.
;; See: <SCREEN_MAP_POSITION>
BIT_MASKS:
    .byte %10000000, %01000000, %00100000, %00010000
    .byte %00001000, %00000100, %00000010, %00000001
