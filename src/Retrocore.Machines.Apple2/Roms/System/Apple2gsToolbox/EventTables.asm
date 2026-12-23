; retrocore: style=strict
;; The Event Manager's small tables: bits, masks, and times of the Control Panel's settings.

;; The bits of <MouseState> for buttons 0 and 1.
ButtonBits:
    .word MOUSE_BUTTON_0_DOWN, MOUSE_BUTTON_1_DOWN

;; The bit of an event mask for each kind of event.
EventBits:
    .word $0001, $0002, $0004, $0008, $0010, $0020, $0040, $0080, $0100, $0200, $0400, $0800, $1000, $2000, $4000, $8000

;; The modifier flags of an event for each bit of <KeyModifiers> from bit 0 up: Shift, Control, Caps Lock, a repeated
;; key, the keypad, a change of these, Option and Apple. The repeat and the change have none.
ModifierBits:
    .word $0200, $1000, $0400, 0, $2000, 0, $0800, $0100

;; The ticks between two clicks for each of the Control Panel's settings.
DoubleClickTimes:
    .dword 50, 40, 30, 20, 10

;; The ticks between two blinks of the caret for each of the Control Panel's settings. The first does not blink.
CaretTimes:
    .dword 0, 60, 30, 15, 10

;; The mode of the ADB microcontroller that <EMStartUp> sets, for a keyboard buffer.
BufferingMode:
    .byte $10
