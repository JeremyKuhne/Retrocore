; retrocore: style=strict
;; The characters of the keyboard's ten layouts, and the times of the repeat

; The layouts that the code knows, by the numbers of the *Firmware Reference*.

;; The layout of the United States.
LAYOUT_UNITED_STATES = 0

;; The layout of the United Kingdom.
LAYOUT_UNITED_KINGDOM = 1

;; The layout of France.
LAYOUT_FRANCE = 2

;; The layout of Italy.
LAYOUT_ITALY = 5

;; The layout of Germany.
LAYOUT_GERMANY = 6

;; Dvorak's layout.
LAYOUT_DVORAK = 8

; The columns of <LayoutCharacters>.

;; How many keys have characters there: the first row and the second one have them all.
TABLE_KEYS = 21

;; The first of the ten digits. The third row ends here.
FIRST_DIGIT = 11

;; The size of a layout's table.
TABLE_SIZE = 2 * TABLE_KEYS + FIRST_DIGIT

;; How many of the keys have their numbers in <KeyLetters>, before the others'.
TABLE_KEYS_IN_LETTERS = 9

; What the modifier keys mean, by Shift, Control and Caps Lock in bits 0-2. A French typewriter has its digits with
; Shift: the row for Shift is what the keys give without it, and Caps Lock turns that around.

;; Shift alone.
AS_SHIFT = 1 << SHIFT_KEY

;; Control alone.
AS_CONTROL = 1 << CONTROL_KEY

;; What the modifier keys mean in France.
FrenchModifiers:
    .byte AS_SHIFT, 0, AS_CONTROL, AS_CONTROL | AS_SHIFT, 0, AS_SHIFT, AS_CONTROL | AS_SHIFT, AS_CONTROL

;; What they mean for the digits in Italy.
ItalianModifiers:
    .byte AS_SHIFT, 0, AS_CONTROL, AS_CONTROL | AS_SHIFT, 0, 0, AS_CONTROL | AS_SHIFT, AS_CONTROL | AS_SHIFT

;; In <KeyClasses>, a character that no layout changes.
FIXED = %10000000

;; In <KeyClasses>, a key that <FrenchKeys> and <GermanKeys> may exchange, by its number there.
EXCHANGED = %01000000

;; What each key is, by its place: a row for each of the built-in keyboard's ten columns, and in it the keyboard's rows.
;; <FIXED> and its character, <EXCHANGED> and its number, or the key's number. The numbers below 35 are those of
;; <KeyLetters>, and the others are the columns 9-20 of <LayoutCharacters>.
KeyClasses:
    .byte FIXED | $1B, FIXED | $09, EXCHANGED | 3, EXCHANGED | 4, FIXED | '/', FIXED | ')', FIXED | '*', FIXED | '='
    .byte 38, EXCHANGED | 1, 28, 21, FIXED | $08, FIXED | $18, FIXED | $15, FIXED | ' '
    .byte 39, EXCHANGED | 2, 7, 22, FIXED | '0', FIXED | '4', FIXED | '8', FIXED | '('
    .byte 40, 11, 16, 23, FIXED | '1', FIXED | '5', FIXED | '9', FIXED | '-'
    .byte 41, 10, 8, 24, FIXED | '2', FIXED | '6', FIXED | '.', FIXED | $0D
    .byte 43, EXCHANGED | 6, 17, 25, FIXED | '3', FIXED | '7', FIXED | '+', FIXED | ','
    .byte 42, 12, 18, EXCHANGED | 5, 32, 30, FIXED | $0D, FIXED | $7F
    .byte 44, 13, 19, 26, 33, 27, FIXED | $0B, FIXED | $0A
    .byte 45, 14, EXCHANGED | 0, 29, 37, 31, FIXED | ' ', FIXED | $08
    .byte 46, 9, 20, 15, 34, 35, 36, FIXED | $15

.if ROM_VERSION = 3
;; The ticks before a key repeats, by the delay's setting: 1/4, 1/2, 3/4, 1 and 1 1/4 s. The fifth is for the keypad's
;; mouse, because a character does not repeat with it.
RepeatDelays:
    .byte 30, 60, 90, 120, 150

;; The places of the keys 1 to 9.
PulseKeys:
    .byte $08, $10, $18, $20, $30, $28, $38, $40, $48

;; The ticks between the first two repeats of a move of the keypad's mouse, by the acceleration.
MouseIntervals:
    .byte 0, 15, 20, 25, 30

    .byte "(C)APPLE 1985-89"
    ; Nothing uses these.
    .res $FCFF - *, 0
    .byte $08
.else
    .byte "(C)APPLE 1985"
.endif

;; In <LayoutCharacters>, a character of <SpecialCharacters>, by its number in the layout's part.
SPECIAL = %10000000

;; A letter of the language, by its place after `@`: 27 to 29 are where ASCII has brackets and the backslash.
LETTER = %11000000

;; The characters of the keys that have different ones with Shift and Control, in five tables. Each has a row with
;; Control, a row with Shift, and a row without them that ends before the digits. The columns are, in the United States,
;; the keys ; \ = - , / . ` [ ] ' and the digits from 0 to 9.
LayoutCharacters:
.assert <LayoutCharacters = 0, "The table starts a page."

    ; The United States, the United Kingdom, Denmark, Dvorak and Canada.
    .byte SPECIAL | 0, SPECIAL | 1, SPECIAL | 2, SPECIAL | 3, ',', SPECIAL | 4
    .byte '.', SPECIAL | 5, SPECIAL | 6, SPECIAL | 7, SPECIAL | 8
    .byte '0', '1', SPECIAL | 9, SPECIAL | 10, '4', '5', SPECIAL | 11, '7', '8', '9'
    .byte SPECIAL | 12, SPECIAL | 13, SPECIAL | 14, SPECIAL | 15, '<', SPECIAL | 16
    .byte '>', SPECIAL | 17, SPECIAL | 18, SPECIAL | 19, SPECIAL | 20
    .byte ')', '!', SPECIAL | 21, '#', '$', '%', SPECIAL | 22, '&', '*', '('
    .byte SPECIAL | 23, SPECIAL | 24, SPECIAL | 25, SPECIAL | 26, ',', SPECIAL | 27
    .byte '.', SPECIAL | 28, SPECIAL | 29, SPECIAL | 30, SPECIAL | 31

    ; Spain.
    .byte LETTER | 28, '~', $1B, $1F, ',', $1D, '.', $1E, $27, $00, ';'
    .byte '0', '1', '2', '3', '4', '5', '6', '7', '8', '9'
    .byte LETTER | 28, '@', '+', '_', '?', '"', '!', '>', '{', '^', ':'
    .byte ')', '[', ']', '#', '$', '%', '/', '&', '*', '('
    .byte LETTER | 28, '~', '=', '-', ',', '}', '.', '<', $27, '`', ';'

    ; France.
    .byte ',', '`', $1F, $1B, ';', '=', ':', '<', $1E, '$', '|'
    .byte $00, '&', '{', '"', $27, '(', $1D, '}', '!', $1C
    .byte ',', '`', '-', ')', ';', '=', ':', '<', '^', '$', '|'
    .byte '@', '&', '{', '"', $27, '(', ']', '}', '!', '\'
    .byte '?', '#', '_', '[', '.', '+', '/', '>', '~', '*', '%'

    ; Italy.
    .byte ',', $00, '=', $1F, ';', '|', ':', '<', $1E, '$', '`'
    .byte $1D, '&', '"', $27, '(', $1C, '}', ')', '#', '{'
    .byte '?', '[', '+', '_', '.', '!', '/', '>', '^', '*', '%'
    .byte ']', '&', '"', $27, '(', '\', '}', ')', '#', '{'
    .byte ',', '@', '=', '-', ';', '|', ':', '<', '~', '$', '`'

    ; Germany and Sweden.
    .byte LETTER | 28, SPECIAL | 0, $27, SPECIAL | 1, ',', $1F, '.', '<', LETTER | 29, SPECIAL | 2, LETTER | 27
    .byte '0', '1', '2', SPECIAL | 3, '4', '5', '6', '7', '8', '9'
    .byte LETTER | 28, SPECIAL | 4, '`', '?', ';', '_', ':', '>', LETTER | 29, SPECIAL | 5, LETTER | 27
    .byte '=', '!', '"', SPECIAL | 6, '$', '%', '&', '/', '(', ')'
    .byte LETTER | 28, SPECIAL | 7, $27, SPECIAL | 8, ',', '-', '.', '<', LETTER | 29, SPECIAL | 9, LETTER | 27

;; The characters for <SPECIAL>, or <LETTER> and a letter of the language. Each layout's start where <LayoutTraits>
;; says. The last two parts are shorter, and other tables are around them.
SpecialCharacters:

    ; The United States and the United Kingdom.
    .byte ';', $1C, '=', $1F, '/', '`', $1B, $1D
    .byte $27, $00, '3', $1E, ':', '|', '+', '_'
    .byte '?', '~', '{', '}', '"', '@', '^', ';'
    .byte '\', '=', '-', '/', '`', '[', ']', $27

    ; Dvorak.
    .byte ';', $1C, $1D, $1B, $27, '`', '/', '='
    .byte $1F, $00, '3', $1E, ':', '|', '}', '{'
    .byte '"', '~', '?', '+', '_', '@', '^', ';'
    .byte '\', ']', '[', $27, '`', '/', '=', '-'

    ; Canada.
    .byte ';', $1D, '=', $1F, $1C, '~', $7F, '|'
    .byte $27, $00, '3', $1E, ':', '?', '+', '_'
    .byte '\', '/', '}', '^', '"', '[', ']', ';'
    .byte '`', '=', '-', '{', '~', '@', '|', $27

    ; Denmark.
    .byte LETTER | 27, $1E, '=', '-', $1F, ';', LETTER | 29, $27
    .byte LETTER | 28, '2', $00, '6', LETTER | 27, '~', '+', '_'
    .byte '?', ':', LETTER | 29, '"', LETTER | 28, '@', '^', LETTER | 27
    .byte '`', '=', '-', '/', ';', LETTER | 29, $27, LETTER | 28

    ; Germany.
    .byte $1E, '~', '+', $00, '^', '*', '@', '#', '~', '+'

;; What the keys of <EXCHANGED> are in France and Italy: the numbers of <KeyLetters>. $FF is no change, and so is bit 6
;; in Italy.
FrenchKeys:
    .byte 5, %01000000 | 3, 4, %01000000 | 1, 2, 0, $FF

;; What they are in Germany.
GermanKeys:
    .byte $FF, $FF, $FF, $FF, 6, $FF, 4

;; The bits of a byte, by their number.
RowBits:
    .byte %00000001, %00000010, %00000100, %00001000, %00010000, %00100000, %01000000, %10000000

; Sweden's part of <SpecialCharacters>.
.assert * = SpecialCharacters + 5 * 32, "The part is where the layout's number says."
    .byte $00, '+', $1E, '3', '*', '^', '#', '@', '+', '~'

;; What the keys' numbers are in Dvorak's layout, by the number.
DvorakKeys:
    .byte 7, 15, 26, 3, 0, 5, 8, 9, 13, 10, 27, 29, 6, 17, 22
    .byte 4, 28, 14, 16, 12, 25, 1, 18, 19, 21, 24, 2, 20, 11, 23

;; How many keys have a number there.
DVORAK_KEYS_SIZE = * - DvorakKeys

;; In <KeyLetters>, a letter, by its place in the alphabet.
KEY_LETTER = %10000000

;; What the keys' numbers are: <KEY_LETTER> and the letter, or the key's column in <LayoutCharacters>.
KeyLetters:
    .byte 0, KEY_LETTER | ('Q' & $1F), KEY_LETTER | ('W' & $1F), KEY_LETTER | ('A' & $1F), KEY_LETTER | ('Z' & $1F)
    .byte KEY_LETTER | ('M' & $1F), KEY_LETTER | ('Y' & $1F), KEY_LETTER | ('S' & $1F)
    .byte KEY_LETTER | ('F' & $1F), KEY_LETTER | ('O' & $1F)
    .byte KEY_LETTER | ('R' & $1F), KEY_LETTER | ('E' & $1F), KEY_LETTER | ('T' & $1F)
    .byte KEY_LETTER | ('U' & $1F), KEY_LETTER | ('I' & $1F)
    .byte 5, KEY_LETTER | ('H' & $1F), KEY_LETTER | ('G' & $1F), KEY_LETTER | ('J' & $1F), KEY_LETTER | ('K' & $1F)
    .byte KEY_LETTER | ('L' & $1F), KEY_LETTER | ('X' & $1F), KEY_LETTER | ('C' & $1F)
    .byte KEY_LETTER | ('V' & $1F), KEY_LETTER | ('B' & $1F)
    .byte KEY_LETTER | ('N' & $1F), 4, KEY_LETTER | ('P' & $1F), KEY_LETTER | ('D' & $1F), 6
    .byte 7, 8, 1, 2, 3

;; How many numbers there are.
KEY_LETTERS_SIZE = * - KeyLetters

.if ROM_VERSION = 3
;; The ticks between two repeats of a key, less one, by the speed's setting. It goes on in <MouseTimes>: the settings 0
;; to 10 are from about 1 to 60 times a second. Nothing keeps the 65C816 from setting more.
RepeatTimes:
    .byte 116, 58, 29

;; The ticks between two moves of the keypad's mouse at the highest speeds 0 to 7.
MouseTimes:
    .byte 14, 10, 7, 5, 4, 3, 2, 1

    ; Nothing uses this.
    .byte $C7
.else
;; The ticks before a key repeats, by the delay's setting: 1/4, 1/2, 3/4 and 1 s. A key does not repeat with the fifth.
RepeatDelays:
    .byte 30, 60, 90, 120

;; The ticks between two repeats of a key, less one, by the speed's setting: 40, 30, 24, 20, 15, 11, 8 and 4 times a
;; second if there were 120 ticks in one.
RepeatTimes:
    .byte 2, 3, 4, 5, 7, 10, 14, 29
.endif
