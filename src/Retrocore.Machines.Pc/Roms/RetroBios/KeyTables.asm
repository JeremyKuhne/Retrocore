; retrocore: style=strict
;; The characters of the keys, by their scan codes from 0 to 39h, and of the keypad.

;; A key that gives nothing.
NO_KEY = $FF

;; The code that Ctrl and PrtSc give, with no character.
CTRL_PRINT = $7200

;; The code that Ctrl and Tab give, with no character.
CTRL_TAB = $9400

;; The code that Alt and Tab give.
ALT_TAB = $A5

;; The keys alone.
PlainKeys:
    .byte NO_KEY, $1B, '1', '2', '3', '4', '5', '6', '7', '8', '9', '0', '-', '=', 8, 9
    .byte 'q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p', '[', ']', 13
    .byte NO_KEY, 'a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l', ';', $27, '`'
    .byte NO_KEY, '\', 'z', 'x', 'c', 'v', 'b', 'n', 'm', ',', '.', '/', NO_KEY
    .byte '*', NO_KEY, ' '
.assert * - PlainKeys = SCAN_AFTER_SPACE, "A character for each key to the space bar."

;; The keys with Shift.
ShiftedKeys:
    .byte NO_KEY, $1B, '!', '@', '#', '$', '%', '^', '&', '*', '(', ')', '_', '+', 8, 0
    .byte 'Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P', '{', '}', 13
    .byte NO_KEY, 'A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L', ':', $22, '~'
    .byte NO_KEY, '|', 'Z', 'X', 'C', 'V', 'B', 'N', 'M', '<', '>', '?', NO_KEY
    .byte '*', NO_KEY, ' '
.assert * - ShiftedKeys = SCAN_AFTER_SPACE, "A character for each key to the space bar."

;; The keys with Ctrl.
ControlKeys:
    .byte NO_KEY, $1B, NO_KEY, 0, NO_KEY, NO_KEY, NO_KEY, $1E, NO_KEY, NO_KEY, NO_KEY, NO_KEY, $1F, NO_KEY
    .byte $7F, NO_KEY
    .byte 'Q' - $40, 'W' - $40, 'E' - $40, 'R' - $40, 'T' - $40, 'Y' - $40, 'U' - $40, 'I' - $40, 'O' - $40
    .byte 'P' - $40, $1B, $1D, 10
    .byte NO_KEY, 'A' - $40, 'S' - $40, 'D' - $40, 'F' - $40, 'G' - $40, 'H' - $40, 'J' - $40, 'K' - $40
    .byte 'L' - $40, NO_KEY, NO_KEY, NO_KEY
    .byte NO_KEY, $1C, 'Z' - $40, 'X' - $40, 'C' - $40, 'V' - $40, 'B' - $40, 'N' - $40, 'M' - $40, NO_KEY
    .byte NO_KEY, NO_KEY, NO_KEY
    .byte NO_KEY, NO_KEY, ' '
.assert * - ControlKeys = SCAN_AFTER_SPACE, "A character for each key to the space bar."

;; The keypad's characters, from 7 to the point.
KeypadKeys:
    .byte "789-456+1230."

;; The codes that the keypad's keys have with Ctrl.
ControlKeypadKeys:
    .byte $77, $8D, $84, $8E, $73, $8F, $74, $90, $75, $91, $76, $92, $93

;; The shift and lock keys: the scan code, the bit in <ShiftState>, the one in <HeldKeys>, and a byte that isn't used.
ShiftKeys:
    .byte SCAN_LEFT_SHIFT, $02, 0, 0
    .byte SCAN_RIGHT_SHIFT, $01, 0, 0
    .byte SCAN_CTRL, CTRL_KEY, $01, 0
    .byte SCAN_ALT, ALT_KEY, $02, 0
    .byte SCAN_CAPS_LOCK, CAPS_LOCK, $40, 0
    .byte SCAN_NUM_LOCK, NUM_LOCK, $20, 0
    .byte SCAN_SCROLL_LOCK, $10, $10, 0
    .byte SCAN_INSERT, $80, $80, 0
    .word 0
