; retrocore: style=strict
;; The serial firmware's memory, its mode bits, and the serial chip's registers.
;;
;; The firmware keeps X = the port's page, $C1 or $C2, and Y = the port's <PortChips>, <CHIP_A> or <CHIP_B>, so the
;; tables here start that much below their first byte.

; The ports.

;; X for slot 1, the printer port: the high byte of the slot's ROM page.
PRINTER_PORT = $C1

;; X for slot 2, the modem port.
MODEM_PORT = $C2

;; Y for the serial chip's channel A, the printer port.
CHIP_A = $3C

;; Y for the serial chip's channel B, the modem port.
CHIP_B = $3B

;; What a table indexed by the port's page starts below its first byte.
PORT_BASE = PRINTER_PORT

;; What a slot's screen holes start below the first slot's, slot 0's.
HOLE_BASE = $C0

; The screen holes of the port's slot. IIGSFR87 gives the bits of four of them as the GetModeBits call's 32.

;; Which letter a command's E or D goes with, while <ParseCharacter> looks at it.
CommandLetter = $0478 - HOLE_BASE

;; The character that starts a command, without bit 7: Control-I for a printer, Control-A for a modem.
CommandCharacter = $04F8 - HOLE_BASE

;; Mode bits 24-31, which IIGSFR87 only asks to preserve: how far a command has come, and terminal mode.
CommandState = $0578 - HOLE_BASE

;; Mode bits 16-23: the errors that were received, and a few modes.
PortState = $05F8 - HOLE_BASE

;; Mode bits 8-15: buffers, handshakes, and what has stopped.
FlowModes = $0678 - HOLE_BASE

.if ROM_VERSION = 0
;; Mode bits 0-7: what is done with characters.
LineModes = $06F8 - HOLE_BASE
.else
;; The characters of a line, 0 for no limit.
LineLength = $06F8 - HOLE_BASE
.endif

;; The characters printed on this line.
LineColumn = $0778 - HOLE_BASE

.if ROM_VERSION = 0
;; The characters of a line, 0 for no limit.
LineLength = $07F8 - HOLE_BASE
.else
;; Mode bits 0-7: what is done with characters.
LineModes = $07F8 - HOLE_BASE
.endif

; <CommandState>'s bits.

;; A command has started.
COMMAND_STARTED = %10000000

;; Terminal mode: keys go to the port, and what comes from it goes to the screen.
COMMAND_TERMINAL = %01000000

;; The command's first letter was read, and an E or a D comes next.
COMMAND_SECOND = %00001000

;; Which of <TwoLetterCommands> the first letter was.
COMMAND_LETTER = %00000111

;; With <COMMAND_STARTED>, once a command character came where the E or D was due: another command starts after it.
COMMAND_AGAIN = %00000001

; <PortState>'s bits.

;; Characters that would start a command are sent (the Z command).
STATE_NO_COMMANDS = %10000000

;; A character came with a framing error.
STATE_FRAMING_ERROR = %01000000

;; A character came with a parity error.
STATE_PARITY_ERROR = %00010000

;; BASIC's column follows the line's (the AE command).
STATE_TABS = %00001000

;; The call came through BASIC's entries, not Pascal's.
STATE_BASIC = %00000100

;; Characters with errors are taken as they are, but ROM 00 does not look at it. Nothing in the firmware sets it.
STATE_KEEP_ERRORS = %00000010

; <FlowModes>' bits.

;; The command has had a digit.
FLOW_NUMBER = %10000000

;; The port has buffers, and interrupts fill and empty them.
FLOW_BUFFERED = %01000000

;; Sends only while the DCD input is on.
FLOW_DCD = %00100000

;; <KeptCharacter> has a character that a look for one took.
FLOW_KEPT = %00010000

;; Ends a line that has <LineLength> characters.
FLOW_LINE_END = %00001000

;; The input has been told to stop.
FLOW_INPUT_STOPPED = %00000100

;; The output waits for a handshake input.
FLOW_OUTPUT_STOPPED = %00000010

;; The output buffer is a program's, printed in the background.
FLOW_BACKGROUND = %00000001

; <LineModes>' bits.

;; Shows what is sent on the screen.
LINE_ECHO = %10000000

;; Sends a line feed after each return.
LINE_FEED = %01000000

;; Obeys and sends XON and XOFF.
LINE_XON = %00100000

;; Leaves the keyboard out of BASIC's input (the FD command).
LINE_NO_KEYBOARD = %00010000

;; Keeps the line feeds that are received (the MD command).
LINE_KEEP_LINE_FEEDS = %00001000

;; Sends only while the handshake input is on, and stops the input with the handshake output.
LINE_DTR = %00000100

;; An XOFF came, and no XON since.
LINE_STOPPED = %00000010

;; Communications mode, for a modem.
LINE_COMMUNICATIONS = %00000001

; The letters.

;; How many commands are one letter: <OneLetterCommands>.
ONE_LETTER_COMMANDS = 13

;; The return's place in <OneLetterCommands>, after which <ModeMasks> goes on with the letters that E and D follow.
COMMAND_RETURN = 4

;; How many letters E and D can follow: <TwoLetterCommands>.
TWO_LETTER_COMMANDS = 8

;; L's place in <TwoLetterCommands>.
LETTER_LINE_FEEDS = 0

;; B's place in <TwoLetterCommands>, the same as in <OneLetterCommands>.
LETTER_BUFFERS = 5

;; C's place in <TwoLetterCommands>.
LETTER_LINE_ENDS = 6

;; A's place in <TwoLetterCommands>.
LETTER_TABS = 7

; Characters.

;; A character's bits without bit 7.
ASCII_BITS = %01111111

;; The bits that make a letter's capital, without bit 7.
CAPITAL_BITS = %01011111

;; Bits of which every printing character has one, and no control character does.
PRINTING_BITS = %01100000

;; Control-Q, XON: sending may go on.
KEY_XON = Ascii::DC1 | $80

;; Control-S, XOFF: sending has to stop.
KEY_XOFF = Ascii::DC3 | $80

;; The cursor of a command: the question mark.
COMMAND_CURSOR = '?'

;; The cursor of terminal mode: the underline.
TERMINAL_CURSOR = '_'

;; The low byte of BASIC's input entry in the port's page.
BASIC_INPUT_ENTRY = $05

;; The low byte of BASIC's output entry in the port's page.
BASIC_OUTPUT_ENTRY = $07

; The serial chip.

;; The serial chip's control register, by Y = the port's chip: a register's number first, then the register.
SccControl = $C038 - CHIP_B

;; The serial chip's data, by Y = the port's chip.
SccData = $C03A - CHIP_B

;; Register 1, written: which interrupts the channel makes. Read: the errors of the character that came.
SCC_INTERRUPTS = 1

;; Register 9's bit for no vector, which <EnableInterrupts> writes with the interrupts off.
SCC_NO_VECTOR = %00000010

;; Register 3, written: receiving.
SCC_RECEIVE = 3

;; Register 4, written: the clock, stop bits and parity.
SCC_FORMAT = 4

;; Register 5, written: sending, and the handshake output.
SCC_TRANSMIT = 5

;; Register 9, written: the chip's interrupts as a whole.
SCC_MASTER = 9

;; Register 12, written: the low byte of the baud rate generator's count.
SCC_BAUD_LOW = 12

;; Register 13, written: the high byte of the baud rate generator's count.
SCC_BAUD_HIGH = 13

;; Register 14, written: the baud rate generator.
SCC_BAUD_CONTROL = 14

;; Register 15: which changes of the inputs interrupt.
SCC_CHANGES = 15

;; Register 0's bit, read: a character has come.
SCC_RECEIVED = %00000001

;; Register 0's bit, read: the chip can take a character to send.
SCC_CAN_SEND = %00000100

;; Register 0's bit, read: the DCD input, the port's general-purpose one.
SCC_DCD = %00001000

;; Register 0's bit, read: the CTS input, the port's handshake input.
SCC_CTS = %00100000

;; Register 0's bit, read: the end of what was sent, which is set on a port that sends one character at a time.
SCC_UNDERRUN = %01000000

;; Register 0's bit, read: a break.
SCC_BREAK = %10000000

;; Register 1's bits, read: a framing error and a parity error, in the places that <PortState> has them.
SCC_ERRORS = STATE_FRAMING_ERROR | STATE_PARITY_ERROR

;; Register 0's command that ends an interrupt of the inputs.
SCC_END_CHANGE = %00010000

;; Register 0's command that ends the interrupt of a character that was sent.
SCC_END_SEND = %00101000

;; Register 0's command that clears <SCC_UNDERRUN>, with <SCC_END_CHANGE>.
SCC_END_UNDERRUN = %11010000

;; Register 3's bit, written: receives.
SCC_RECEIVE_ON = %00000001

;; Register 3's bits, written: how many bits a character has.
SCC_RECEIVE_BITS = %11000000

;; Register 4's bits, written: one stop bit.
SCC_ONE_STOP_BIT = %00000100

;; Register 4's bit, written: with <SCC_ONE_STOP_BIT>, two stop bits.
SCC_TWO_STOP_BITS = %00001000

;; Register 4's bits, written: the parity.
SCC_PARITY = %00000011

;; Register 4's bit, written: a clock of 16 times the baud rate.
SCC_CLOCK_16 = %01000000

;; Register 5's bit, written: sends.
SCC_SEND_ON = %00001000

;; Register 5's bit, written: the RTS output, which turns the port's driver on.
SCC_RTS = %00000010

;; Register 5's bit, written: sends a break.
SCC_SEND_BREAK = %00010000

;; Register 5's bits, written: how many bits a character has.
SCC_SEND_BITS = %01100000

;; Register 5's bit, written: the DTR output, the port's handshake output.
SCC_DTR = %10000000

;; Register 9's value, written: interrupts on, without a vector.
SCC_MASTER_ON = %00001010

;; Register 1's value, written: interrupts for each character that comes, each one that was sent, and the inputs.
SCC_ALL_INTERRUPTS = %00010011

;; Register 11's value for channel A, written: the channel's crystal as the clock, and the chip's baud rate generator
;; for sending and receiving.
SCC_CLOCK_A = %11010010

;; Register 11's value for channel B, written: as <SCC_CLOCK_A>, with channel A's crystal.
SCC_CLOCK_B = %01010010

;; Register 14's value, written: the baud rate generator, from the crystal.
SCC_BAUD_ON = %00000001

;; Register 15's bit: the baud rate generator reached 0, which makes a first interrupt after interrupts are turned on.
SCC_CHANGE_BAUD = %00000010

;; Register 15's bits for the changes that a program can ask for: a break, the end of what was sent, the CTS and DCD
;; inputs, and the baud rate generator.
SCC_CHANGES_ALLOWED = SCC_BREAK | SCC_UNDERRUN | SCC_CTS | SCC_DCD | SCC_CHANGE_BAUD

;; Register 3's bits, read, from which channel A's start.
SCC_CHANNEL_A_PENDING = %00001000

;; The serial chip's crystal, 3.6864 MHz, over the 32 clocks that the baud rate generator counts for a bit.
SCC_BAUD_CLOCK = 115200

; The machine.

;; The bits of <StateRegister> that a program may have set, and the firmware clears: auxiliary memory for reading and
;; for writing, and page two.
STATE_PROGRAM_BANKS = %01110000

; The extended interface.

;; The code after the last call's. This one and all above it are refused.
CALL_LIMIT = $19

;; The result for a wrong count of parameters. IIGSFR87 has it as 2, and 1 for a bad call.
ERROR_BAD_COUNT = 1

;; The result for a call that does not exist.
ERROR_BAD_CALL = 2

; Pascal's.

;; The byte at $Cn0B: the card has Pascal's entries.
PASCAL_SIGNATURE = $01

;; The byte at $Cn0C: a serial or parallel card.
PASCAL_SERIAL_CARD = $31

;; <PascalPort>'s result in X for a status other than 0 and 1.
PASCAL_BAD_REQUEST = $40

; The firmware's memory in bank $E1.

;; The length of a queue's record at <QueueBuffer>.
QUEUE_RECORD = 10

;; The ports' four queues, <QUEUE_RECORD> bytes each: the printer port's input and output, and the modem port's. The
;; first four bytes are the buffer's address.
QueueBuffer = $E11DD8

;; A queue's length, a word.
QueueLength = QueueBuffer + 4

;; Where a queue's next character comes out, a word.
QueueOut = QueueBuffer + 6

;; Where a queue's next character goes in, a word. The queue is empty when it is the same as <QueueOut>.
QueueIn = QueueBuffer + 8

;; The system's count of vertical blanking interrupts, which the Toolbox's heartbeat keeps.
TickCount = $E100DC

;; The printer port's buffers, in bank $E1, when the Memory Manager has no memory for them: 128 bytes each.
PrinterSmallBuffers = $E11E00

;; The modem port's, as <PrinterSmallBuffers>.
ModemSmallBuffers = $E11F00

;; The length of one of <PrinterSmallBuffers>.
SMALL_BUFFER_SIZE = 128

;; The length of a buffer that the Memory Manager gave.
BUFFER_SIZE = 2048

;; The number that a command's digits make.
CommandNumber = $E1158A

;; The cursor to show again after a command: terminal mode's while that is on.
PreviousCursor = $E1158B

;; What <PreviousCursor> was when terminal mode started.
CursorBeforeTerminal = $E1158C

;; Register 3 of the port's channel, by Y or X = the port's chip.
ReceiveControl = $E1158E - CHIP_B

;; Register 4 of the port's channel, by the port's chip.
FormatControl = $E11590 - CHIP_B

;; Register 5 of the port's channel, by the port's chip.
TransmitControl = $E11592 - CHIP_B

;; The baud rate, 1-15, by the port's chip.
BaudRate = $E11594 - CHIP_B

;; Bit 7 set when the port's characters go through the network's vectors, not through the serial chip. The slots' own
;; entries clear it, and ROM 03 sets it again for a port that is AppleTalk's. After ROM 00, slot 7's firmware calls
;; <SerialEntries> without them.
NetworkFlag = $E11596 - PORT_BASE

;; The character that <FLOW_KEPT> says there is.
KeptCharacter = $E11598 - PORT_BASE

;; <TickCount>'s low word when the last character came, a word for each port.
LastTick = $E1159A - PORT_BASE

;; The kinds of interrupt that a program asked to hear of.
WantedInterrupts = $E1159E - PORT_BASE

;; Register 0 at the last interrupt, without the bits for a character.
LastStatus = $E115A0 - PORT_BASE

;; The kinds of interrupt that came, of <WantedInterrupts>.
SeenInterrupts = $E115A2 - PORT_BASE

;; The printer port's recharge routine, three bytes: a background printing's address for more characters.
PrinterRecharge = $E115A4

;; The modem port's recharge routine, as <PrinterRecharge>.
ModemRecharge = $E115A7

;; A jump to the program's completion routine for each port, four bytes: a jml.
CompletionJumps = $E115C1

;; The Memory Manager's number for the owner of each port's buffers, a word.
BufferOwners = $E115C9 - PORT_BASE

;; Not 0 while the firmware has buffers for a port.
BuffersMade = PortBuffersMade - PORT_BASE

; ROM 03's jumps to the serial firmware, which it writes at power-up.

;; ROM 03's jump to <SerialEntries::Basic>.
SerialBasicVector = $E1020C

;; ROM 03's jump to <SerialEntries::Pascal>.
SerialPascalVector = $E10210

;; ROM 03's jump to <SerialEntries::Extended>.
SerialExtendedVector = $E10214

;; AppleTalk, in <SettingPrinterDevice> and <SettingModemDevice>.
SETTING_APPLETALK = 2

; The network's vectors, for a port with <NetworkFlag> set.

;; Gives register 0's bits for the network.
NetworkStatusVector = $E11026

;; Sends the character in A.
NetworkSendVector = $E1102A

;; Receives a character into A.
NetworkReceiveVector = $E1102E

;; Starts printing in the background.
NetworkPrintVector = $E11032

; The Toolbox's calls.

;; The Memory Manager's NewHandle.
TOOL_NEW_HANDLE = $0902

;; The Memory Manager's DisposeHandle.
TOOL_DISPOSE_HANDLE = $1002

;; The Memory Manager's FindHandle.
TOOL_FIND_HANDLE = $1A02

;; The Miscellaneous Tool Set's <GetNewID>.
TOOL_GET_NEW_ID = $2003

;; The Miscellaneous Tool Set's <DeleteID>.
TOOL_DELETE_ID = $2103

;; The kind of owner that <TOOL_GET_NEW_ID> makes a number for.
OWNER_TYPE = $8000

;; NewHandle's attributes: memory that does not move, outside the special memory that Apple II programs use.
BUFFER_ATTRIBUTES = %0100000000001000

; The settings of a port, from the first of the printer's or the modem's among the Control Panel's settings.

;; 1 for a modem, 0 for a printer, and in ROM 03 2 for AppleTalk.
PORT_SETTING_KIND = 0

;; The line's length, a number for <LineLengths>.
PORT_SETTING_LINE = 1

;; 1 to use buffers.
PORT_SETTING_BUFFER = 5

;; The baud rate, 0-14.
PORT_SETTING_BAUD = 6

;; The bits of a character and the stop bits.
PORT_SETTING_FORMAT = 7

;; The parity: 0 odd, 1 even, 2 none.
PORT_SETTING_PARITY = 8

;; 1 to obey the DCD input.
PORT_SETTING_DCD = 9

;; The last setting that is a bit of <LineModes>.
PORT_SETTING_LAST = 11

;; The settings of one port.
PORT_SETTINGS = 12

; The 80-column firmware's and the Monitor's routines.

;; Inherit: <Apple2gsFirmware:Screen::StoreCharacter>
StoreCharacter = $CDE7

;; Inherit: <Apple2gsFirmware:ResumeOutput>
ResumeOutput = $CF59

;; Inherit: <Apple2gsMonitor:FarCharacterOut>
FarCharacterOut = $F894

;; Inherit: <Apple2gsMonitor:FarScreenOut>
FarScreenOut = $F897

.if ROM_VERSION = 3
;; Inherit: <Apple2gsMonitor:FarResetScreen>
FarResetScreen = $FB2B
.else
;; Inherit: <Apple2gsMonitor:FarResetScreen>
FarResetScreen = $FB2C
.endif

; Opcodes that hide the instruction after them.

;; The opcode of beq.
BEQ_OPCODE = $F0

;; The opcode of bcs.
BCS_OPCODE = $B0
