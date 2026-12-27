; retrocore: style=strict

;; The constants of the 128 and the later machines: their ports, their memory's pages, and their editor's keys.

; Paging.

;; The bank register: the page at $C000 in <BANK_PAGE>, <OTHER_SCREEN>, <ROM_LOW> and <PAGING_OFF>. It can't be read, so
;; <BankSwitch> has what was written.
;; Also: BANK1 (SPECP3)
BankPort = $7FFD
;; The number of the page at $C000.
BANK_PAGE = %111
;; The screen is in page 7, not 5.
OTHER_SCREEN = $08
;; The low bit of the ROM's number.
ROM_LOW = $10
;; <ROM_LOW>'s number.
ROM_LOW_BIT = 4
;; Turns the paging off, until a reset.
PAGING_OFF = $20

.if MODEL = MODEL_PLUS3
;; The +2A's and +3's other register: <RAM_ONLY>, <ROM_HIGH>, <MOTOR_ON> and <PRINTER_STROBE>. <PlusSwitch> has what was
;; written.
;; Also: BANK2 (SPECP3)
PlusPort = $1FFD
;; Puts four pages of RAM in the whole of the memory, in place of the ROM.
RAM_ONLY = $01
;; The high bit of the ROM's number.
ROM_HIGH = $04
;; <ROM_HIGH>'s number.
ROM_HIGH_BIT = 2
;; Turns the disk drives' motors.
MOTOR_ON = $08
;; <MOTOR_ON>'s number.
MOTOR_ON_BIT = 3
;; The printer's strobe: the printer takes a character when it goes back to 1.
PRINTER_STROBE = $10
;; <PRINTER_STROBE>'s number.
PRINTER_STROBE_BIT = 4
;; Reads the state of the printer, 0 in bit 0 when it can take a character. Writes a character for it.
PrinterDataPort = $0FFD
.endif

; The sound chip, an AY-3-8912.

;; Chooses a <SoundRegister>, and reads it.
SoundRegisterPort = $FFFD
;; Writes the register.
SoundDataPort = $BFFD

;; The sound chip's registers.
.enum SoundRegister
    TONE_A = 0       ;; channel A's period, in two
    TONE_B = 2       ;; channel B's
    TONE_C = 4       ;; channel C's
    NOISE = 6        ;; the noise's period
    MIXER            ;; what the channels sound, 0 for on, and bit 6 for the port to put out
    VOLUME_A         ;; channel A's volume, or bit 4 for the envelope
    VOLUME_B         ;; channel B's
    VOLUME_C         ;; channel C's
    ENVELOPE_PERIOD  ;; the envelope's period, in two
    ENVELOPE = 13    ;; the envelope's shape
    PORT             ;; the port, with the RS232 and keypad lines
.endenum

;; The port's bits that are read, not put out.
SOUND_PORT_INPUTS = $F0

;; The port's line to the keypad.
KEYPAD_OUT = $01

.if MODEL != MODEL_PLUS3

; The keypad.

;; The port's line from the keypad.
KEYPAD_IN = $20
;; <KEYPAD_IN>'s number.
KEYPAD_IN_BIT = 5
;; The bit of <KeypadState> for a keypad that has answered.
KEYPAD_WORKS = $80
;; The bits that <KeypadState> must have for a scan.
KEYPAD_READY = $C0
;; The shift key's bit in the last byte from <KeypadState> on.
KEYPAD_SHIFT = $08
;; No bit, as a bit's number.
NO_BIT = $80
;; The first key in <KeySlots>, above the characters of the keyboard's.
KEYPAD_FIRST = $5B
;; What the shift key adds to a key's number.
KEYPAD_SHIFTED = 18

.endif

; The editor.

;; The keys of 128 BASIC's editor, besides those of <Key>. The keypad gives them, and the keyboard does in the extended
;; mode, where they are words of 48 BASIC.
.enum EditorKey
    LAST_LINE = $A5        ;; goes to the last line
    FIRST_LINE             ;; goes to the first line
    LINE_END               ;; goes to the line's end
    LINE_START             ;; goes to the line's start
    OTHER_SCREEN           ;; goes to the upper or the lower screen
    DELETE_RIGHT           ;; takes out the character at the cursor
    TEN_DOWN = $AC         ;; goes down ten lines
    TEN_UP                 ;; goes up ten lines
    NEXT_WORD              ;; goes to the next word
    PREVIOUS_WORD          ;; goes to the word before
    DELETE_TO_END          ;; takes out the rest of the line
    DELETE_TO_START        ;; takes out the line before the cursor
    NOT_USED               ;; a key of the keypad that the editor doesn't know
    DELETE_NEXT_WORD       ;; takes out the next word
    DELETE_WORD            ;; takes out the word before
.endenum

; The other ROM's entries that this one goes to, in 128 BASIC. They are those of the 128's and +2's `EditorEntries`. The
; +2A's and +3's ROM 0 has other code at these addresses, and +3 BASIC in ROM 1 does this work itself.

;; Ends a report, with the comma and the line.
OtherReportEnd = $010F
;; Ends a statement: looks for a jump, and goes on.
OtherStatementEnd = $0112
;; Goes on after a statement's operands.
OtherNextStatement = $0115

.if MODEL = MODEL_PLUS3
;; Calls HL in ROM 1, which this ROM has put in place, and comes back to `CallSyntaxRom::Back`.
SyntaxRomEntry = $3D00
;; ROM 1's routine for `PrinterChannelInput`.
SyntaxRomInput = $3D03
;; ROM 1's routine for `PrinterChannelOutput`.
SyntaxRomOutput = $3D06
.endif
