;; MICRO-SEP 1600 SPANISH BASIC EQUATES: ITS RAM AND TOKENS
;;
;; The RAM and tokens the Micro-SEP 1600's Spanish BASIC adds to Color and Extended BASIC's, and the places it enters
;; Disk BASIC at. SpanishBasic.asm includes this file, and so does ExtendedBasic.asm for the part of the code it holds.
;; No document names any of these, so the names are our own.

; ----------------------------------------------------------------------------------------------------------------
; The direct page, and RAM under the ROM
; ----------------------------------------------------------------------------------------------------------------

;; While <TXCHAR> draws: a line of text's rows, in bytes.
TXROWS = $00
;; The page's columns in bytes, less one in a four-color mode.
TXCOLS = $13
;; From a line of text to the next, less a row, in bytes.
TXDOWN = $15
;; RAM code that moves a byte to or from the RAM under this ROM, at Y: <HISCODE>'s copy, whose second instruction
;; <HISUP> and <HISDOWN> change.
HISMOV = $41
;; Where the last line's characters start at the latest.
TXLAST = $51
;; Where the last line starts, less a row.
TXFULL = $53
;; What shows around a character's row: one byte, or two in a four-color mode.
TXBACK = $60
;; A row of the character being drawn.
TXBITS = $62
;; Nonzero to draw characters on the background color, zero to draw them over the page. Extended
;; BASIC's start leaves it nonzero, as its <DLBAUD>.
TXOPAQ = $E6
;; The character under the text screen's cursor.
UNDCUR = $E7
;; The text's column on the page, in bytes.
TXCOL = $F3
;; 1 in a two-color mode, whose characters are a byte across, 0 in a four-color one.
TXTWOC = $F4
;; The rows between lines of text, 0 to 15.
TXGAP = $F5
;; Nonzero while [, \, ], { and | draw the Spanish characters.
TXALT = $F6
;; Where the next character goes on the page.
TXPOS = $F7
;; The characters' shapes: <TXGLYPHS>, or a program's own.
TXFONT = $F9
;; Nonzero once an ESC has been printed to the page, until a CR: characters are drawn on it.
TXPAGE = $FB
;; A character's bytes across: 1, or 2 in a four-color mode.
TXWIDE = $FC
;; Nonzero to keep the lines that scroll off the text screen.
HISTON = $FD
;; Where the next line that scrolls off goes, in <HISRAM>.
HISPOS = $FE

;; The RAM under this ROM that keeps the last sixteen lines to leave the text screen.
HISRAM = $FC00

; ----------------------------------------------------------------------------------------------------------------
; Tokens and functions' codes
; ----------------------------------------------------------------------------------------------------------------

TK_MIENTRAS = $E2                   ;; MIENTRAS (WHILE), the first command after Disk BASIC's
TK_REPETIR = $E3                    ;; REPETIR (REPEAT)
TK_MFIN = $E4                       ;; MFIN (WEND)
TK_HACER = $E6                      ;; HACER (DO)
TK_CJUNTAR = $E8                    ;; CJUNTAR (CMERGE), the last
FN_EVAL = $28                       ;; EVAL's code, the first function after Disk BASIC's
FN_BOTON = $29                      ;; BOTON's

; ----------------------------------------------------------------------------------------------------------------
; Places in Disk BASIC 1.1
; ----------------------------------------------------------------------------------------------------------------

DKCOLD = $C002                      ;; Disk BASIC's start
DKINIT_SIGNON = $C0DC               ;; Disk BASIC 1.1's start-up where it shows the sign-on at X
DVEC4_FILE = $C5C2                  ;; Disk BASIC 1.1's console in hook, for a disk file
DVEC3_FILE = $CC22                  ;; Disk BASIC 1.1's console out hook, for a disk file
