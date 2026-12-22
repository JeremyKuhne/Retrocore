; retrocore: style=strict
;; Values several of the 80-column firmware's files use, and the firmware's memory in bank $E1 that the Monitor's
;; source does not name.

; Characters.

;; A character's bits without its high bit: the code a control character or Pascal has.
ASCII_BITS = %01111111

;; Bit 7 of a screen character or a key: set for normal video, clear for inverse or flashing.
NORMAL_BIT = %10000000

; The masks <InverseMask> holds for the 80-column firmware.

;; <InverseMask> for normal text: the 80-column firmware stores characters as they are.
TEXT_NORMAL = $FF

;; <InverseMask> for inverse text: the 80-column firmware stores characters with bit 7 clear.
TEXT_INVERSE = $7F

; The text screen's size.

;; The columns of a 40-column line.
COLUMNS_40 = 40

;; The columns of an 80-column line.
COLUMNS_80 = 80

;; The lines of the text screen.
SCREEN_LINES = 24

;; The text screen's last line.
LAST_LINE = SCREEN_LINES - 1

; The state register.

;; The bits of <StateRegister> that read and write auxiliary memory, $0200-$BFFF.
STATE_AUX_READ_WRITE = %00110000

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = %00001000

; The Monitor's bell, which MonitorEntries.asm does not have.

;; Inherit: <Apple2gsMonitor:RingBell::Always>
RingBell = $FBDD

; The firmware's memory in bank $E1.

;; The character at the cursor, while a cursor of the program's or the checkerboard is shown in its place; between
;; blinks, whichever of the two the screen does not show.
HiddenCharacter = FIRMWARE_STATE + 1

;; Counts down to the cursor's next blink. <StartBlink> sets it.
BlinkCount = $E10145

;; The event the Event Manager gives <EventKeys::GetKeyEvent>: its kind, a word.
EventKind = $E10158

;; The event's message, which comes right after its kind and is two words: the key, for a key event.
EventMessage = $E1015A

.if ROM_VERSION = 3

;; The Control Panel's cursor flash rate, 0 (the slowest) to 4.
SettingCursorFlash = $E102EE
.else

;; The Control Panel's cursor flash rate, 0 (the slowest) to 4.
SettingCursorFlash = $E102EF
.endif
