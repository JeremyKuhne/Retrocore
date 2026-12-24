; retrocore: style=strict
;; The Super Serial Card's ports, switches and variables
;;
;; The variables are screen holes: the eight bytes at the end of each 128 bytes of text page one that the screen does
;; not show. Each slot has one byte in each group. The firmware reaches slot n's as the group's address less $C0,
;; indexed by X = $Cn.

; The Monitor's entries and the expansion ROM switch, which MonitorEntries.asm does not have.

;; Inherit: <Monitor:CharacterOut>
;; Also: COUT (A2RM78, A2RM79, IIEROM82, IIETRM85, SSCM81)
CharacterOut = $FDED

;; Prints a character on the screen, whatever the output hook holds: <Monitor:ScreenOut> past its test for inverse.
;; In: A = the character
;; Keeps: A, X, Y
;; Also: VIDOUT (SSCM81)
ScreenOutNoInverse = $FDF6

;; An access here takes the shared pages $C800-$CFFF from every card.
;; Also: ROMSOFF (SSCM81)
ExpansionRomOff = $CFFF

;; The 6502's stack page: the byte an RTS or a JSR left just below the stack pointer is at `StackPage,x` after a TSX.
;; Also: STACK (SSCM81)
StackPage = $0100

; Page zero. The firmware borrows bytes the Monitor uses for lo-res graphics, scrolling and saving Y.

;; The card's port offset, $n0.
;; Also: SLOT16 (SSCM81)
SlotOffset = LowResBase

;; The character being sent, received or shown, and the one under the cursor while a key is awaited.
;; Also: CHARACTER (SSCM81)
Character = LowResBaseHigh

;; Scratch: on BASIC's entries, the caller's X, which is where the key goes in the input buffer.
;; Also: ZPTEMP (SSCM81)
Work = SavedOutputY

;; Scratch: new bits for a register or a variable.
;; Also: ZPTMP1 (SSCM81)
NewBits = ScrollBase

;; Scratch: the bits of a register to keep, and in <SetUpCard>, until it sets the 6551's format, the second switches.
;; Also: ZPTMP2 (SSCM81)
KeptBits = ScrollBaseHigh

; The card's ports, indexed by Y = $n0.

;; The first switch block, SW1. A switch that is on reads 0.
;;
;; Bits 7-4 are SW1-1 to SW1-4, the baud rate; bit 1 is SW1-5 and bit 0 is SW1-6, the mode.
;; Also: DIPSW1 (SSCM81)
Switches1 = $C081

;; The second switch block, SW2, and the clear to send line. A switch that is on reads 0.
;;
;; Bit 7 is SW2-1, the stop bits; bit 5 is SW2-2, bit 3 is SW2-3 and bit 2 is SW2-4, whose meanings depend on the mode;
;; bit 1 is SW2-5, a line feed after each carriage return; bit 0 is clear to send, 0 when the line is true.
;; Also: DIPSW2 (SSCM81)
Switches2 = $C082

;; The 6551's data register: the character received, or the next one to send.
;; Also: RDREG (SSCM81), TDREG (SSCM81)
SerialData = $C088

;; The 6551's status register, STATUS_*. Writing it, with any value, resets the chip: command bits 4-0 become 0.
;; Also: STREG (SSCM81), RESET (SSCM81)
SerialStatus = $C089

;; The 6551's command register: parity in bits 7-5, echo, transmitter, receiver interrupt and Data Terminal Ready.
;; Also: CMDREG (SSCM81)
SerialCommand = $C08A

;; The 6551's control register: stop bits in bit 7, word length in bits 6-5, clock source and baud rate.
;; Also: CTLREG (SSCM81)
SerialControl = $C08B

; The 6551's registers' bits.

;; Status bits 6-4, which <CheckSend> reads together: Data Set Ready and Data Carrier Detect, 0 when the line is true,
;; and the transmitter empty.
STATUS_SEND = $70

;; Status bit 5: Data Carrier Detect is false.
STATUS_NO_CARRIER = $20

;; Status bit 4: the transmitter can take a character.
STATUS_TRANSMITTER_EMPTY = $10

;; Status bit 3: a character has been received.
STATUS_RECEIVED = $08

;; Status bits 2-0: overrun, framing and parity errors in the character received.
STATUS_ERRORS = $07

;; Command bits 4-0: everything but the parity. They are 0 after a reset.
COMMAND_LINES = $1F

;; Command: Data terminal ready and request to send true, and no interrupts.
COMMAND_READY = $0B

;; Command bits 3-2: send a break.
COMMAND_BREAK = $0C

;; Control bit 4: the chip's own baud rate generator.
CONTROL_INTERNAL_CLOCK = $10

;; Control: the bits a new baud rate leaves alone, the data format.
CONTROL_FORMAT = $E0

;; Control: the bits a new data format leaves alone, the clock. In the command register, those a new parity leaves.
CONTROL_CLOCK = $1F

; The switches' bits.

;; <Switches2>: SW2-1 off, two stop bits.
SWITCH_STOP_BITS = $80

;; <Switches2>: SW2-2 off. Seven data bits in communications mode; no delay after a carriage return in the others.
SWITCH_2_2 = $20

;; <Switches2>: SW2-3 and SW2-4. The parity in communications mode, and the line width in the others.
SWITCHES_2_3_4 = $0C

; The variables, indexed by X = $Cn.

;; The delays after a carriage return, line feed and form feed, and how the screen shows lowercase letters.
;;
;; Bits 7-6: 0 shows lowercase as uppercase, 1 as it is, 2 as uppercase in inverse, 3 as uppercase with uppercase in
;; inverse. With 1 to 3, lowercase typed or received also gets past the Monitor. Bits 5-4 are the delay after a
;; carriage return, 3-2 after a line feed and 1-0 after a form feed: 0 none, 1 32 milliseconds, 2 a quarter of a
;; second, 3 two seconds.
;; Also: DELAYFLG (SSCM81)
Options = $0478 - $C0

;; <Options> bits 7-6: how the screen shows letters.
OPTIONS_LETTERS = $C0

;; <Options> bits 5-4: the delay after a carriage return.
OPTIONS_RETURN_DELAY = $30

;; <Options> bits 3-2: the delay after a line feed.
OPTIONS_FEED_DELAY = $0C

;; <Options> bits 1-0: the delay after a form feed.
OPTIONS_PAGE_DELAY = $03

;; A delay or a letter option, once it is in bits 1-0.
OPTION_MASK = $03

;; The number being typed in a command, or a command's routine or flag.
;; Also: PARAMETER (SSCM81)
Parameter = $04F8 - $C0

;; In P8A emulation, a count of characters sent, down from 255, that says when to wait for the printer.
;; Also: HANDSHKE (SSCM81)
SentCount = Parameter

;; Where a command, terminal mode and lowercase input stand.
;;
;; Bits 2-0 are the command's state, STATE_*. Bits 5-3 are the slot of the card that shows characters, 0 for the
;; Apple's own screen. Bit 6 is <FLAG_LOWERCASE_READ> and bit 7 <FLAG_TERMINAL>, or <FLAG_FORCE_RETURN> in the
;; printer mode and P8 emulation. In P8A emulation, which has no commands, bits 4-0 are the character that asks the
;; printer whether it is ready.
;; Also: STATEFLG (SSCM81)
CommandState = $0578 - $C0

;; <CommandState> bit 7 in communications mode: in terminal mode.
FLAG_TERMINAL = $80

;; <CommandState> bit 7 in the others: end a line that reaches <PrinterWidth> with a carriage return.
FLAG_FORCE_RETURN = FLAG_TERMINAL

;; <CommandState> bit 6: the last character read was a lowercase letter, which the Monitor has since made uppercase.
FLAG_LOWERCASE_READ = $40

;; <CommandState> bits 5-3: the slot of the card that shows characters.
SCREEN_SLOT = $38

;; <CommandState> bits 2-0: the command's state.
COMMAND_STATE = $07

;; <CommandState> bits 4-0 in P8A emulation: the query character.
QUERY_CHARACTER = $1F

; The command states.

;; No command.
STATE_IDLE = 0

;; The command character has come.
STATE_STARTED = 1

;; Collecting a number, up to the command's letter.
STATE_NUMBER = 2

;; Skipping the rest of a word, up to a space.
STATE_SKIP_WORD = 3

;; Expecting E or D, to enable or disable <Parameter>'s flag.
STATE_ENABLE = 4

;; Done: skipping to the carriage return.
STATE_SKIP_LINE = 6

;; Skipping to the carriage return, then running the routine <Parameter> names.
STATE_RUN_AT_RETURN = 7

;; The character that starts a command, Control-I for a printer and Control-A in communications mode. Its bit 7 is set
;; when commands are off.
;; Also: CMDBYTE (SSCM81)
CommandCharacter = $05F8 - $C0

;; The errors of the last character, for Pascal: 0, or <ERROR_BASE> plus the 6551's error bits and <ERROR_CARRIER>.
;; Also: STSBYTE (SSCM81)
ErrorStatus = $0678 - $C0

;; Added to <ErrorStatus>'s bits so that they don't look like Pascal's own errors; alone, a command was not known.
ERROR_BASE = $20

;; The line width, or 0 for none.
;; Also: PWDBYTE (SSCM81)
PrinterWidth = $06F8 - $C0

;; In communications mode, the low byte of the output entry of the card that shows characters.
;; Also: CHNBYTE (SSCM81)
ScreenEntry = PrinterWidth

;; The column the printer is in.
;; Also: COLBYTE (SSCM81)
PrinterColumn = $0778 - $C0

;; In communications mode, one character received while looking for Control-S. Bit 7 is set while there is one.
;; Also: BUFBYTE (SSCM81)
HeldCharacter = PrinterColumn

;; What is on, MODE_*.
;; Also: MISCFLG (SSCM81)
Modes = $07F8 - $C0

;; <Modes> bit 7: show what is sent on the screen.
MODE_ECHO = $80

;; <Modes> bit 6 in the printer mode and P8 emulation: tabs, forward and back, follow the cursor's column.
MODE_TABS = $40

;; <Modes> bit 6 in communications mode: ESC shifts letters in terminal mode.
MODE_SHIFT = MODE_TABS

;; <Modes> bit 5: throw away line feeds received.
MODE_DISCARD_FEEDS = $20

;; <Modes> bit 4: Pascal is calling, not BASIC.
MODE_PASCAL = $10

;; <Modes> bit 3: stop sending from Control-S to Control-Q; Control-T and Control-R received turn terminal mode on
;; and off.
MODE_XOFF = $08

;; <Modes> bit 2: read the Apple's keyboard too.
MODE_KEYBOARD = $04

;; <Modes> bit 1: communications mode.
MODE_COMMUNICATIONS = $02

;; <Modes> bit 0: send a line feed after each carriage return.
MODE_ADD_FEEDS = $01

; Characters. BASIC's have bit 7 set, as the Apple's keyboard and screen have them.

;; Bit 7, set in the Apple's characters.
HIGH_BIT = $80

;; Control-Q, which lets sending go on.
XON_CHARACTER = $11 | HIGH_BIT

;; Control-S, which stops it.
XOFF_CHARACTER = $13 | HIGH_BIT

;; Control-T, which turns terminal mode on from the other end.
REMOTE_ON = $14 | HIGH_BIT

;; Control-R, which turns it off.
REMOTE_OFF = $12 | HIGH_BIT

;; The left arrow key, a backspace.
BACKSPACE = $08 | HIGH_BIT

;; The right arrow key, which takes the character under the cursor.
RIGHT_ARROW = $15 | HIGH_BIT

;; A line feed.
LINE_FEED = $0A | HIGH_BIT

;; A form feed.
FORM_FEED = $0C | HIGH_BIT

;; A carriage return.
RETURN = $0D | HIGH_BIT

;; ESC.
ESCAPE = $1B | HIGH_BIT

;; A space.
SPACE = ' ' | HIGH_BIT

;; The printer's answer to <QUERY_CHARACTER> when it has room, with bit 7 set.
ACKNOWLEDGE = $06 | HIGH_BIT

;; The query character P8A emulation starts with, Control-C, which ASCII calls ETX.
END_OF_TEXT = $03

;; The first lowercase character, the grave accent.
LOWERCASE = $60 | HIGH_BIT

;; The bit that makes an uppercase letter lowercase.
LOWERCASE_BIT = $20

;; The underline terminal mode's cursor flashes with.
UNDERLINE = '_' | HIGH_BIT
