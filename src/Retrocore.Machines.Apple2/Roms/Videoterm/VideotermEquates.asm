; retrocore: style=strict
;; The Videoterm's ports, memory and variables
;;
;; The variables are screen holes: the eight bytes at the end of each 128 bytes of text page one that the screen does
;; not show. The card's own are slot 3's, which is the only slot this firmware runs in. Slot 0's, which has no card with
;; firmware, are scratch for every card.

; The Monitor's entries that MonitorEntries.asm does not have.

;; An RTS in the Monitor, $60, whose bit 6 a BIT copies to the overflow flag. Videx's listing calls it IORTS, a name
;; that Apple gives another RTS.
KnownReturn = $FFCB

; The Apple's ports that IIeEquates.asm does not have.

;; Push button 2, in bit 7. With the shift wire, a modification of the keyboard, it is 0 while a shift key is down.
ShiftKey = $C063

;; An access here takes the shared pages $C800-$CFFF from every card.
ExpansionRomOff = $CFFF

;; What to add to an address in the card's own page for the same byte in the shared pages, at $CB00.
SHARED_COPY = $CB00 - $C300

; The card's ports, in slot 3. Address bits 3-2 of any access also choose the quarter of the screen memory at
; <ScreenMemory>.

;; The 6845's address register: the number of the register that <CrtcData> reaches.
;; Also: DEV0 (VTERM82)
CrtcAddress = $C0B0

;; The 6845's register.
;; Also: DEV1 (VTERM82)
CrtcData = $C0B1

;; The first 256 bytes of the quarter of the card's 2 KB of screen memory that the last access to its ports chose.
;; Also: DISP0 (VTERM82)
ScreenMemory = $CC00

;; The other 256 bytes of it.
;; Also: DISP1 (VTERM82)
ScreenMemoryHigh = $CD00

; Memory of the 6502's and the Monitor's.

;; The 6502's stack page: a byte pushed is at `StackPage,x` and up after a TSX.
StackPage = $0100

;; Inherit: <Monitor:CV>
;; Also: CV (VTERM82)
CursorRowOfMonitor = $25

;; Scratch on BASIC's entries: the character, then the caller's X.
;; Also: XSAVE (VTERM82)
Work = SavedOutputY

; The scratch bytes, slot 0's.

;; Bit 7 is set when BASIC calls, so that a full line starts the next one at once. For Pascal it is clear: the line
;; after a full one starts with the next character.
;; Also: CRFLAG (VTERM82)
WrapsAtOnce = $0478

;; The row whose address <RowAddress::OfRow> works out.
;; Also: ASAV1 (VTERM82)
Row = $04F8

;; The column of a cursor position that has come so far.
;; Also: TEMPX (VTERM82)
NewColumn = $05F8

;; The last key read for a line of input, as it was typed, or 0.
;; Also: OLDCHAR (VTERM82)
LastKey = $0678

; The card's variables, slot 3's.

;; The low byte of the screen address of the cursor's row.
;; Also: BASEL (VTERM82)
RowBase = $047B

;; The high byte of the screen address of the cursor's row.
;; Also: BASEH (VTERM82)
RowBaseHigh = $04FB

;; The cursor's column, 0 to 79, or 80 after a full line for Pascal.
;; Also: CHORZ (VTERM82)
Column = $057B

;; The cursor's row, 0 to 23.
;; Also: CVERT (VTERM82)
CursorRow = $05FB

;; The character being shown, or the last key for Pascal, without bit 7.
;; Also: BYTE (VTERM82)
Character = $067B

;; Where the screen starts in the card's memory, in sixteens. It goes up by a row's <ROW_SIXTEENTHS> at each scroll.
;; Also: START (VTERM82)
ScreenStart = $06FB

;; Whether the card is set up, and how much of a command's characters are still to come.
;;
;; Bits 7-3 are <STATE_READY> once it is set up. Bits 2-0 are 0, or <PENDING_OPTION> after Control-Z, or
;; <PENDING_POSITION> and the characters that are left after Control-^.
;; Also: POFF (VTERM82)
State = $077B

;; What is on, FLAG_*.
;; Also: FLAGS (VTERM82)
Flags = $07FB

; Sizes.

;; The characters in a row.
COLUMNS = 80

;; The rows on the screen.
ROWS = 24

;; A row's characters, in sixteens.
ROW_SIXTEENTHS = COLUMNS / 16

;; The sixteens in the card's memory, less 1.
START_MASK = $7F

;; The registers of the 6845 that <SetUp> sets, the cursor's address included.
CRTC_REGISTERS = 16

;; The 6845's registers for the address of the screen's start.
CRTC_START_HIGH = 12

;; See: <CRTC_START_HIGH>
CRTC_START_LOW = 13

;; The 6845's registers for the cursor's address.
CRTC_CURSOR_HIGH = 14

;; See: <CRTC_CURSOR_HIGH>
CRTC_CURSOR_LOW = 15

; <State>'s values.

;; <State> bits 7-3 when the card is set up. Nothing else is likely to leave them so as the Apple is turned on.
STATE_READY = $30

;; <State>: bits 7-3.
STATE_SETUP = $F8

;; <State>: the bits that count a command's characters.
STATE_PENDING = $07

;; <State>: Control-Z has come, and a digit is next.
PENDING_OPTION = $04

;; <State>: two characters are to come, the cursor's new column and row.
PENDING_POSITION = $02

;; <State>: the bits that count a position's characters.
PENDING_COUNT = $03

; <Flags>' bits.

;; <Flags> bit 7: a line is being read, so the next character printed is its echo.
FLAG_READING_LINE = $80

;; <Flags> bit 6: letters are typed in lowercase.
FLAG_LOWERCASE = $40

;; <Flags> bit 3: the card is to be left for the Apple's own screen.
FLAG_LEAVING = $08

;; <Flags> bit 0: characters are from the second character set, which is the first in inverse when Videx's inverse chip
;; is in its socket.
FLAG_ALTERNATE = $01

; Characters. BASIC's have bit 7 set, as the Apple's keyboard and screen have them.

;; Bit 7, set in the Apple's characters.
HIGH_BIT = $80

;; Control-A, which turns lowercase on and off.
CASE_KEY = $01 | HIGH_BIT

;; Control-C, which ends a listing.
BREAK_KEY = $03 | HIGH_BIT

;; Control-G, the first control character with a use.
BELL_CHARACTER = $07 | HIGH_BIT

;; The left arrow key, a backspace.
BACKSPACE = $08 | HIGH_BIT

;; Control-K, which types a left bracket.
BRACKET_KEY = $0B | HIGH_BIT

;; A carriage return.
RETURN = $0D | HIGH_BIT

;; A carriage return as Pascal sends it.
PASCAL_RETURN = $0D

;; Control-S, which stops a listing until the next key.
PAUSE_KEY = $13 | HIGH_BIT

;; The right arrow key, which takes the character under the cursor.
RIGHT_ARROW = $15 | HIGH_BIT

;; ESC.
ESCAPE = $1B | HIGH_BIT

;; A space.
SPACE = ' ' | HIGH_BIT

;; The first lowercase character, the grave accent.
LOWERCASE = $60 | HIGH_BIT

;; The bit that makes an uppercase letter lowercase.
LOWERCASE_BIT = $20
