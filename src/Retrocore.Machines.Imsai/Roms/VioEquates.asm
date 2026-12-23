; retrocore: style=strict
;; The VIO-C's addresses and command byte, and the firmware's variables and codes, for Viorom.asm.

; The board's addresses.

;; The refresh memory: the screen's characters, line after line.
;; Also: REFRESH (VIOFM77)
Screen = $F000

;; The board's command port, the last byte of the refresh memory.
;; Also: CTRPORT (VIOFM77)
CommandPort = Screen + $7FF

;; The firmware.
;; Also: VIOFM (VIOFM77)
FIRMWARE = $F800

;; The firmware's size.
FIRMWARE_SIZE = $800

; The bits of the command byte, for CommandPort. The board ignores the last two, which the firmware keeps with them.

;; Shows 40 characters on a line, not 80.
FORTY_COLUMNS = $01

;; Shows 12 lines, not 24.
TWELVE_LINES = $02

;; The two bits that choose the characters: 0 blanks the screen.
MODE_BITS = $0C

;; Shows characters $80-$FF of the set for codes $00-$7F, and the same reversed for the others.
UPPER_HALF = $04

;; Shows characters $00-$7F, which have ASCII's, and the same reversed for the codes from $80.
LOWER_HALF = $08

;; Shows all 256 characters, and none reversed.
ALL_CHARACTERS = $0C

;; Shows the whole screen dark on light.
REVERSE_SCREEN = $10

;; Shows lowercase letters as they are, rather than as capitals.
LOWERCASE = $20

;; Goes back to the top after the last line, rather than scroll.
WRAP_AROUND = $80

;; The bit of a code on the screen that reverses its character, and marks it protected.
REVERSED = $80

; The size of the screen.

;; The characters on the largest screen, 80 by 24.
MOST_CHARACTERS = 1920

;; The characters on the smallest screen, 40 by 12.
FEWEST_CHARACTERS = 480

; Codes.

;; What the cursor is in the mode with all 256 characters: a checkerboard.
CURSOR_BLOCK = $7F

;; The character that a program can send for nothing to happen, in a text mode.
PADDING = $FF

;; Deletes a character.
RUBOUT = $7F

;; Starts an escape sequence.
ESCAPE_CODE = $1B

;; Moves to the start of the line.
RETURN = $0D

;; Moves down a line.
LINE_FEED = $0A

;; Has the monitor start again.
CONTROL_C = $03

;; What <EscapeCode> is ANDed with, so that a lowercase letter is its capital's code.
CAPITAL_MASK = $DF

;; What is added to a row or column in the sequence that places the cursor.
POSITION_BASE = $20

; The ports. They are both the SIO 2's channel A and, with the MIO at port 0, the MIO's.

;; The MIO's cassette data.
CASSETTE_DATA = 0

;; The keyboard's data.
KEYBOARD_DATA = 2

;; The keyboard's status and the MIO's, and the control port of each.
STATUS_PORT = 3

;; The bit of <STATUS_PORT> that says that a key waits.
KEY_READY = $02

;; The bit of <STATUS_PORT> that says that the cassette is ready for a byte, or has one.
CASSETTE_READY = $04

;; The port that protects a RAM 4A's 1K blocks.
PROTECTION_PORT = $FE

; What the MIO's control port is given for the cassette.

;; Writes.
CASSETTE_WRITE = $10

;; Reads bytes.
CASSETTE_READ = $20

;; Reads a byte at every bit, to find where bytes start.
CASSETTE_FIND = $60

;; The byte that a tape's records start with.
SYNC_BYTE = $E6

; The variables, after the largest screen.

;; The first of them.
;; Also: SYSRAM (VIOFM77)
Variables = Screen + MOST_CHARACTERS

;; Where <Vectors::Test> puts its stack, from <Variables>.
TEST_STACK = $7E

;; The cursor's line, from 0.
;; Also: CURLIN (VIOFM77)
CursorLine = Variables

;; The cursor's column, from 0.
;; Also: CURCOL (VIOFM77)
CursorColumn = CursorLine + 1

;; $FF while new characters are shown reversed, else 0.
;; Also: INVIDIO (VIOFM77)
Reversing = CursorColumn + 1

;; 0 in the mode with all 256 characters, else not.
;; Also: VDIMDE (VIOFM77)
TextMode = Reversing + 1

;; $FF while new characters push the rest of the line right, else 0.
;; Also: INSRT (VIOFM77)
Inserting = TextMode + 1

;; The characters of an escape sequence so far, ESC the first, or 0 outside one.
;; Also: ESCCNT (VIOFM77)
EscapeCount = Inserting + 1

;; The character after the last ESC.
;; Also: ESCCDE (VIOFM77)
EscapeCode = EscapeCount + 1

;; The address of a program's own table of control codes, looked in before <Tables::ControlCodes> for all but
;; <RUBOUT>, or 0.
;; Also: USERCTR (VIOFM77)
UserControls = EscapeCode + 1

;; The address of a program's own table of escape sequences, looked in before <Tables::EscapeSequences>, or 0.
;; Also: USERESC (VIOFM77)
UserEscapes = UserControls + 2

;; The address of a program's own table of monitor commands, looked in before <Tables::MonitorCommands>, or 0.
;; Also: USERCMD (VIOFM77)
UserCommands = UserEscapes + 2

;; The address of three bytes of RAM for <Commands::Input> and <Commands::Output> to build an instruction in.
;; Also: RAMPTR (VIOFM77)
InstructionBuffer = UserCommands + 2

;; The cursor's address in <Screen>.
;; Also: CURPTR (VIOFM77)
CursorAddress = InstructionBuffer + 2

;; $FF while reversed characters are protected, else 0.
;; Also: PRTMD (VIOFM77)
Protecting = CursorAddress + 2

;; The character that the cursor covers.
;; Also: CCUR (VIOFM77)
Covered = Protecting + 1

;; The character being written.
;; Also: CCHAR (VIOFM77)
Character = Covered + 1

;; The command byte in force, with the firmware's two bits.
;; Also: CTRLC (VIOFM77)
Command = Character + 1

;; The tab stops, a bit for each column. A byte has eight columns, the first in bit 7 and the rest from bit 0 up.
;; Also: TAB (VIOFM77)
TabStops = Command + 1

;; The bytes in <TabStops>.
TAB_BYTES = 10

;; The characters on a line.
;; Also: CLINE (VIOFM77)
LineLength = TabStops + TAB_BYTES

;; The last line's number: 23 or 11.
;; Also: LPAGE (VIOFM77)
LastLine = LineLength + 2

;; The characters on the screen.
;; Also: NCHARS (VIOFM77)
ScreenLength = LastLine + 1

;; Not 0 once a tab has passed a protected character.
;; Also: PRUPRF (VIOFM77)
PassedProtected = ScreenLength + 2

;; IMSAI's source calls it the entry point's flag. Nothing uses it.
;; Also: USERF (VIOFM77)
EntryFlag = PassedProtected + 1

;; The address after the screen's last character.
;; Also: LASTC (VIOFM77)
ScreenEnd = EntryFlag + 1

;; The first of the monitor's stack: <CommandPort>, which a push doesn't reach.
MONITOR_STACK = CommandPort
