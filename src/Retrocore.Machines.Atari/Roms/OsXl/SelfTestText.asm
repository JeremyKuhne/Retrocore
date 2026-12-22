;; THE SELF-TEST'S TEXT ($CA57-$CBF0)
;;
;; The self-test's words, in ANTIC's internal codes, which <SELF_TEST_DRAW_TEXT> copies to the screen by number; they
;; sit here as the self-test's own 2K is full. The keyboard's rows are the keys as the keyboard test shows them.

    SCREEN_CODES

;; The offsets of the texts in <SELF_TEST_TEXT>, by number. The lengths and places are in <SELF_TEST_TEXT_LENGTHS> and
;; <SELF_TEST_TEXT_POSITIONS>.
SELF_TEST_TEXT_OFFSETS:
    .byte SELF_TEST_MEMORY_TEXT - SELF_TEST_TEXT ; 0: MEMORY TEST   ROM
    .byte SELF_TEST_RAM_TEXT - SELF_TEST_TEXT ; 1: RAM
    .byte SELF_TEST_KEYBOARD_TEXT - SELF_TEST_TEXT ; 2: KEYBOARD TEST
    .byte SELF_TEST_SPACE_BAR_TEXT - SELF_TEST_TEXT ; 3: the space bar
    .byte SELF_TEST_SHIFT_TEXT - SELF_TEST_TEXT ; 4: the left SHIFT
.if VERSION = VERSION_800XE
    .byte SELF_TEST_RIGHT_SHIFT_TEXT - SELF_TEST_TEXT ; 5: the right SHIFT
    .byte SELF_TEST_BACK_SPACE_TEXT - SELF_TEST_TEXT ; 6: a B, which nothing draws
.else
    .byte SELF_TEST_SHIFT_TEXT - SELF_TEST_TEXT ; 5: the right SHIFT
    .byte SELF_TEST_BACK_SPACE_TEXT - SELF_TEST_TEXT ; 6: BACK S
.endif
    .byte SELF_TEST_KEYS_TEXT - SELF_TEST_TEXT ; 7: the keyboard
    .byte SELF_TEST_CONTROL_TEXT - SELF_TEST_TEXT ; 8: CTRL
    .byte SELF_TEST_VOICE_TEXT - SELF_TEST_TEXT ; 9: VOICE #

;; The self-test's texts. The names of the space bar, SHIFT, CTRL and, except in revision 3, BACK S are drawn in inverse
;; video, and again in normal video from the short texts after the keyboard's while the key is held.
;; See: <SELF_TEST_TEXT_OFFSETS>
SELF_TEST_TEXT:
SELF_TEST_MEMORY_TEXT:
    .byte "  MEMORY TEST   ROM"
SELF_TEST_RAM_TEXT:
    .byte "RAM"
SELF_TEST_KEYBOARD_TEXT:
.if VERSION = VERSION_800XE
    .byte "  KEYBOARD TEST"
SELF_TEST_KEYS_TEXT:
    .byte "h  s  ", $F3, "  o  r " ; HELP, START, SELECT, OPTION and RESET
    .byte "  ", $5B, " 1 2 3 4 5 6 7 8 9 0 < > d b " ; $5B: ESC; d: DELETE; b: BREAK
    .byte "  ", $FF, $FF, " Q W E R T Y U I O P - = rt " ; $FF: TAB's arrow
    .byte "  _", $DC, "_ A S D F G H J K L ; + * c " ; $DC: CTRL, as an up arrow
    .byte "  _sh_ Z X C V B N M , . / sh ", $48, " " ; $48: the inverse video key
.else
    .byte "  KEYBOARD TEST   r"      ; r: the RESET key
SELF_TEST_KEYS_TEXT:
    .byte $91, " ", $92, " ", $93, " ", $94, " h a b " ; F1 to F4, HELP, the Atari key and BREAK
    .byte "  ", $5B, " 1 2 3 4 5 6 7 8 9 0 < > b_s " ; $5B: ESC
    .byte "  ", $FF, $FF, " Q W E R T Y U I O P - = rt " ; $FF: TAB's arrow
    .byte "  _", $DC, "_ A S D F G H J K L ; + * c " ; $DC: CTRL, as an up arrow
    .byte "  _sh_ Z X C V B N M , . / _sh_ "
.endif
    .byte "       _s_p_a_c_e___b_a_r_"
SELF_TEST_SPACE_BAR_TEXT:
    .byte " S P A C E   B A R "
SELF_TEST_SHIFT_TEXT:
    .byte " SH "
.if VERSION = VERSION_800XE
SELF_TEST_RIGHT_SHIFT_TEXT:
    .byte "SH"
SELF_TEST_BACK_SPACE_TEXT:
    .byte "B"
.else
SELF_TEST_BACK_SPACE_TEXT:
    .byte "B S"
.endif
SELF_TEST_CONTROL_TEXT:
    .byte " ", $5C, " "
SELF_TEST_VOICE_TEXT:
    .byte "VOICE #"
SELF_TEST_TEXT_END:

    ASCII_CODES

.if VERSION = VERSION_800XE
    .res 4, $00                     ; unused
.endif
