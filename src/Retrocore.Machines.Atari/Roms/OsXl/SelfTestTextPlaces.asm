;; THE PLACES OF THE SELF-TEST'S TEXTS
;;
;; How long each of the self-test's texts is, and where it goes. They end the self-test's ROM, but for revision 3, whose
;; self-test has no room for them: they follow the vectors there, still in the internal codes' character map.

;; The lengths of the texts in <SELF_TEST_TEXT>, by number.
SELF_TEST_TEXT_LENGTHS:
    .byte SELF_TEST_RAM_TEXT - SELF_TEST_MEMORY_TEXT
    .byte SELF_TEST_KEYBOARD_TEXT - SELF_TEST_RAM_TEXT
    .byte SELF_TEST_KEYS_TEXT - SELF_TEST_KEYBOARD_TEXT
    .byte SELF_TEST_SHIFT_TEXT - SELF_TEST_SPACE_BAR_TEXT
.if VERSION = VERSION_800XE
    .byte SELF_TEST_RIGHT_SHIFT_TEXT - SELF_TEST_SHIFT_TEXT
    .byte SELF_TEST_BACK_SPACE_TEXT - SELF_TEST_RIGHT_SHIFT_TEXT
.else
    .byte SELF_TEST_BACK_SPACE_TEXT - SELF_TEST_SHIFT_TEXT
    .byte SELF_TEST_BACK_SPACE_TEXT - SELF_TEST_SHIFT_TEXT
.endif
    .byte SELF_TEST_CONTROL_TEXT - SELF_TEST_BACK_SPACE_TEXT
    .byte SELF_TEST_SPACE_BAR_TEXT - SELF_TEST_KEYS_TEXT
    .byte SELF_TEST_VOICE_TEXT - SELF_TEST_CONTROL_TEXT
    .byte SELF_TEST_TEXT_END - SELF_TEST_VOICE_TEXT

;; The places of the texts in <SELF_TEST_TEXT>, by number, from the top of the screen.
SELF_TEST_TEXT_POSITIONS:
    .byte $00                       ; the memory test's title
    .byte $28                       ; RAM
    .byte $00                       ; the keyboard test's title
    .byte $B7                       ; the space bar
    .byte $92                       ; the left SHIFT
    .byte $AB                       ; the right SHIFT
    .byte $4C                       ; BACK S, or revision 3's B that nothing draws
    .byte $22                       ; the keyboard
    .byte $72                       ; CTRL
    .byte $04                       ; VOICE #
