;; THE EDITOR'S AND KEYBOARD'S TABLES ($FB04-$FC18)
;;
;; The pixels' places in a byte, the default colours, the screen editor's control codes, the conversions between ATASCII
;; and the internal character code, the keyboard's definition, the ATASCII character for each key code, and the function
;; keys'.

CONTROL_CODE_COUNT = 16             ;; the control codes in <CONTROL_CODES>
SUPER_CONTROL_CODE_COUNT = 4        ;; the cursor moves in <SUPER_CONTROL_CODES>

;; The mask of the column's bits that say a pixel's place in its byte, by the mode's pixel shift.
;; See: <SCREEN_LOCATE>, <MODE_PIXEL_SHIFTS>
PIXEL_COLUMN_MASKS:
    .byte %000, %001, %011, %111

;; The colours the screen's open puts in COLOR0-COLOR4: orange, light green, dark blue, red and black.
DEFAULT_COLOURS:
    .byte $28, $CA, $94, $46, $00

;; A control code the screen editor obeys: its ATASCII character and the address of the routine that obeys it.
;; Parameters:
;;   character = the ATASCII character
;;   routine = the routine's address, which the editor jumps to through ADRESS
.macro CONTROL_CODE character, routine
    .byte character
    .word routine
.endmacro

;; The control codes the screen editor obeys, unless ESC came before or DSPFLG is set, each a <CONTROL_CODE>.
;;
;; <SCREEN_FIND_CONTROL_CODE> searches it; the editor jumps to the routine with the character in ATACHR.
;; See: <SCREEN_FIND_CONTROL_CODE>
CONTROL_CODES:
    CONTROL_CODE $1B, EDIT_ESCAPE            ; ESC: show the next character rather than obey it
    CONTROL_CODE $1C, EDIT_CURSOR_UP         ; cursor up
    CONTROL_CODE $1D, EDIT_CURSOR_DOWN       ; cursor down
    CONTROL_CODE $1E, EDIT_CURSOR_LEFT       ; cursor left
    CONTROL_CODE $1F, EDIT_CURSOR_RIGHT      ; cursor right
    CONTROL_CODE $7D, EDIT_CLEAR_SCREEN      ; clear the screen
    CONTROL_CODE $7E, EDIT_BACKSPACE         ; backspace
    CONTROL_CODE $7F, EDIT_TAB               ; tab
    CONTROL_CODE $9B, SCREEN_NEW_LINE_EOL    ; EOL
    CONTROL_CODE $9C, EDIT_DELETE_LINE       ; delete the line
    CONTROL_CODE $9D, EDIT_INSERT_LINE       ; insert a line
    CONTROL_CODE $9E, EDIT_CLEAR_TAB         ; clear a tab stop
    CONTROL_CODE $9F, EDIT_SET_TAB           ; set a tab stop
    CONTROL_CODE $FD, EDIT_BELL              ; the bell
    CONTROL_CODE $FE, EDIT_DELETE_CHARACTER  ; delete the character
    CONTROL_CODE $FF, EDIT_INSERT_CHARACTER  ; insert a space
    .assert * - CONTROL_CODES = 3 * CONTROL_CODE_COUNT, "Each control code has a character and a routine."

;; The cursor moves the function keys make with SHIFT, each a <CONTROL_CODE>, which the editor obeys when SUPERF is set.
;;
;; <SCREEN_FIND_CONTROL_CODE> finds the character in <CONTROL_CODES>, and the editor then looks here for its routine, so
;; these are in the same order as the four cursor moves there.
SUPER_CONTROL_CODES:
.if OS_1200XL_FIRST
    CONTROL_CODE $1C, EDIT_SHIFT_F1          ; SHIFT+F1: to the top left corner
    CONTROL_CODE $1D, EDIT_CURSOR_BOTTOM     ; SHIFT+F2: to the bottom left corner
    CONTROL_CODE $1E, EDIT_SHIFT_F3          ; SHIFT+F3: to the row's left margin
    CONTROL_CODE $1F, EDIT_SHIFT_F4          ; SHIFT+F4: to the row's right margin
.else
    CONTROL_CODE $1C, HOME_CURSOR            ; SHIFT+F1: to the top left corner
    CONTROL_CODE $1D, EDIT_CURSOR_BOTTOM     ; SHIFT+F2: to the bottom left corner
    CONTROL_CODE $1E, EDIT_LEFT_EDGE         ; SHIFT+F3: to the row's left margin
    CONTROL_CODE $1F, EDIT_RIGHT_EDGE        ; SHIFT+F4: to the row's right margin
.endif
    .assert * - SUPER_CONTROL_CODES = 3 * SUPER_CONTROL_CODE_COUNT, "Each cursor move has a character and a routine."

;; What to OR into an ATASCII character, with its bits 5 and 6 cleared, for its internal code, indexed by those two
;; bits: $00-$1F become $40-$5F, $20-$3F become $00-$1F, $40-$5F become $20-$3F, and $60-$7F stay.
;; See: <INTERNAL_TO_ATASCII>
ATASCII_TO_INTERNAL:
    .byte $40, $00, $20, $60

;; What to OR into an internal code, with its bits 5 and 6 cleared, for its ATASCII character, indexed by those two
;; bits: the reverse of <ATASCII_TO_INTERNAL>.
;; See: <SCREEN_TO_ATASCII>
INTERNAL_TO_ATASCII:
    .byte $20, $40, $00, $60

;; The keyboard's definition: the ATASCII character for each key code, 64 alone, then 64 with SHIFT, then 64 with
;; CTRL. The keyboard handler takes CTRL+SHIFT combinations as none.
;;
;; The key code's bits 0-5 are the key, bit 6 SHIFT and bit 7 CTRL. The keys, eight codes to a row, with (none)
;; for the codes no key gives:
;;
;; > $00: L J ; F1 F2 K + *
;; > $08: O (none) P U RETURN I - =
;; > $10: V HELP C F3 F4 B X Z
;; > $18: 4 (none) 3 6 ESC 5 2 1
;; > $20: , SPACE . N (none) M / ATARI
;; > $28: R (none) E Y TAB T W Q
;; > $30: 9 (none) 0 7 BACK-S 8 < >
;; > $38: F H D (none) CAPS/LOWR G S A
;;
;; The codes $80-$85 are the keyboard handler's own, <KEYDEF_NONE> to <KEYDEF_END_OF_FILE>, and so are $89-$8D,
;; <KEYDEF_CLICK> and <KEYDEF_F1> to F4, and in the 1200XL's revision 10 $88, `KEYDEF_GONZO`. HELP and most of the
;; function keys with CTRL never get here either. CTRL+1 never gets here: the keyboard interrupt toggles SSFLAG for it.
;; In revision 10 a held CTRL+F4 does get here, as it repeats, and types nothing.
KEYBOARD_DEFINITIONS:
    .byte $6C, $6A, $3B, $8A, $8B, $6B, $2B, $2A    ; l j ; F1 F2 k + *
    .byte $6F, $80, $70, $75, $9B, $69, $2D, $3D    ; o none p u EOL i - =
    .byte $76, $80, $63, $8C, $8D, $62, $78, $7A    ; v none c F3 F4 b x z
    .byte $34, $80, $33, $36, $1B, $35, $32, $31    ; 4 none 3 6 ESC 5 2 1
    .byte $2C, $20, $2E, $6E, $80, $6D, $2F, $81    ; , SPACE . n none m / INVERSE
    .byte $72, $80, $65, $79, $7F, $74, $77, $71    ; r none e y TAB t w q
    .byte $39, $80, $30, $37, $7E, $38, $3C, $3E    ; 9 none 0 7 BACKSPACE 8 < >
    .byte $66, $68, $64, $80, $82, $67, $73, $61    ; f h d none LOWER g s a
; With SHIFT.
    .byte $4C, $4A, $3A, $8A, $8B, $4B, $5C, $5E    ; L J : F1 F2 K \ ^
    .byte $4F, $80, $50, $55, $9B, $49, $5F, $7C    ; O none P U EOL I _ |
    .byte $56, $80, $43, $8C, $8D, $42, $58, $5A    ; V none C F3 F4 B X Z
    .byte $24, $80, $23, $26, $1B, $25, $22, $21    ; $ none # & ESC % " !
    .byte $5B, $20, $5D, $4E, $80, $4D, $3F, $81    ; [ SPACE ] N none M ? INVERSE
    .byte $52, $80, $45, $59, $9F, $54, $57, $51    ; R none E Y SET-TAB T W Q
    .byte $28, $80, $29, $27, $9C, $40, $7D, $9D    ; ( none ) ' DELETE-LINE @ CLEAR INSERT-LINE
    .byte $46, $48, $44, $80, $83, $47, $53, $41    ; F H D none UPPER G S A
; With CTRL.
    .byte $0C, $0A, $7B, $80, $80, $0B, $1E, $1F    ; CTRL-L CTRL-J spade none none CTRL-K LEFT RIGHT
    .byte $0F, $80, $10, $15, $9B, $09, $1C, $1D    ; CTRL-O none CTRL-P CTRL-U EOL CTRL-I UP DOWN
    .byte $16, $80, $03, $89, $80, $02, $18, $1A    ; CTRL-V none CTRL-C F3 none CTRL-B CTRL-X CTRL-Z
    .byte $80, $80, $85, $80, $1B, $80, $FD, $80    ; none none EOF none ESC none BELL none
    .byte $00, $20, $60, $0E, $80, $0D, $80, $81    ; heart SPACE diamond CTRL-N none CTRL-M none INVERSE
    .byte $12, $80, $05, $19, $9E, $14, $17, $11    ; CTRL-R none CTRL-E CTRL-Y CLEAR-TAB CTRL-T CTRL-W CTRL-Q
    .byte $80, $80, $80, $80, $FE, $80, $7D, $FF    ; none none none none DELETE none CLEAR INSERT
    .byte $06, $08, $04, $80, $84, $07, $13, $01    ; CTRL-F CTRL-H CTRL-D none CTRL-LOCK CTRL-G CTRL-S CTRL-A
    .assert * - KEYBOARD_DEFINITIONS = 3 * 64, "Each key code has a character alone, with SHIFT and with CTRL."

;; The function keys' definitions: the character for F1 to F4 alone and then with SHIFT.
;;
;; They are the four cursor characters, and the <KEYDEF_SUPER> values, which move the cursor to an edge of the screen.
;; See: <FKDEF>
FUNCTION_KEY_DEFINITIONS:
    .byte $1C, $1D, $1E, $1F                ; F1 up, F2 down, F3 left, F4 right
    .byte KEYDEF_SUPER, KEYDEF_SUPER+1, KEYDEF_SUPER+2, KEYDEF_SUPER+3 ; with SHIFT
