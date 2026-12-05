; retrocore: style=strict
;; DELUXE RS-232 PROGRAM PAK: THE ACIA, THE TERMINAL'S WORK AREA AND ITS CODES
;;
;; The 6551's registers, what the terminal keeps in its work area, the bytes of Color BASIC's page 1 it takes over,
;; and the codes its keyboard, its menu and its file transfers use. Rs232Pak.asm describes the program as a whole.

; ----------------------------------------------------------------------------------------------------------------
; The 6551 ACIA
; ----------------------------------------------------------------------------------------------------------------

;; The ACIA's data register: reading takes the character received, and writing sends one.
;;
;; The pak decodes $FF68-$FF6B itself, so it answers beside the disk controller in a Multi-Pak.
;; See: <AciaStatus>, <AciaCommand>, <AciaControl>
AciaData = $FF68

;; The ACIA's status register: bit 7 an interrupt, bit 5 no carrier (DCD high), bit 4 the transmitter ready for a
;; character, bit 3 a character received, and bits 0 to 2 a parity, framing or overrun error. Writing it resets the
;; ACIA.
AciaStatus = $FF69

;; The ACIA's command register: bits 5 to 7 the parity, bit 3 and 2 the transmitter's interrupt and RTS (or a break),
;; bit 1 the receiver's interrupt off, and bit 0 DTR, without which the ACIA neither sends nor interrupts.
AciaCommand = $FF6A

;; The ACIA's control register: bit 7 two stop bits, bits 5 and 6 the word length, bit 4 the baud rate from its own
;; 1.8432 MHz crystal, and bits 0 to 3 the rate.
AciaControl = $FF6B

;; What a status bit set means: an interrupt is pending.
STATUS_INTERRUPT = $80

;; What a status bit set means: no carrier, DCD high.
STATUS_NO_CARRIER = $20

;; What a status bit set means: the transmitter can take a character.
STATUS_TRANSMIT_EMPTY = $10

;; What a status bit set means: a character has been received.
STATUS_RECEIVE_FULL = $08

;; What a status bit set means: the character received overran another.
STATUS_OVERRUN = $04

;; The command the terminal runs with, before the parity: DTR on and the receiver's interrupt on, the transmitter's
;; interrupt off with RTS on.
COMMAND_RUN = $09

;; The command that sends a break: the transmitter holding the line at a space, with DTR and the receiver's interrupt
;; off.
COMMAND_BREAK = $0E

;; The command after a break, before the parity: DTR and RTS on, but the receiver's interrupt still off, so
;; characters are taken only when the terminal polls with SWI.
COMMAND_AFTER_BREAK = $0B

;; The control bit that takes the baud rate from the ACIA's crystal.
CONTROL_INTERNAL_CLOCK = $10

;; The control bits of a seven-bit word, with the menu's W.
CONTROL_SEVEN_BITS = $20

; ----------------------------------------------------------------------------------------------------------------
; Color BASIC's RAM the terminal takes over
; ----------------------------------------------------------------------------------------------------------------

;; Where the terminal keeps its work area's address, which Y holds: the address in <RVEC24>, the hook Extended
;; BASIC's listing of a line goes through.
WorkPointer = RVEC24+1

;; Whether the terminal's interrupt handler owns the ACIA: <TERMINAL_ACTIVE> in the high byte of <SW2VEC>'s
;; address, and anything else when BASIC runs.
TerminalActive = SW2VEC+1

;; What <TerminalActive> holds while the terminal runs.
TERMINAL_ACTIVE = $CD

;; The screen byte the menu's phone number prompt ends on, row 14's last column, which it clears before finding the
;; prompt's question mark.
MenuPromptEnd = VIDRAM+$1DF

;; A JMP extended's opcode, which the RAM hooks start with.
JMP_OPCODE = $7E

;; The 6809's reset vector, at the top of Color BASIC's ROM: where BASIC starts, warm when its program is kept.
ResetVector = $FFFE

; ----------------------------------------------------------------------------------------------------------------
; The screen
; ----------------------------------------------------------------------------------------------------------------

;; The terminal keeps eight text pages of 512 bytes, from $0400, page 0 at <VIDRAM>: the screen it shows, the
;; pages a host sends and a page put aside for later. The SAM's video offset shows one at a time.
PAGE_FIRST = $04

;; How many 256-byte blocks a page takes.
PAGE_BLOCKS = 2

;; The size of a page: 16 lines of 32 characters.
PAGE_SIZE = $0200

;; The width of a line.
LINE_WIDTH = 32

;; A blank on the text screen: the VDG's space.
SCREEN_BLANK = $60

;; A blank in semigraphics: a black graphics block.
GRAPHICS_BLANK = $80

;; The cursor: a blue graphics block, which the terminal blinks with the character under it.
SCREEN_CURSOR = $AF

;; The VDG's question mark, which ends the menu's prompts.
SCREEN_QUESTION = $7F

;; What a byte a receiver keeps is masked with: seven bits, or eight for machine code and semigraphics.
MASK_SEVEN_BITS = $7F

; ----------------------------------------------------------------------------------------------------------------
; Codes
; ----------------------------------------------------------------------------------------------------------------

;; The end of a packet, ETX.
END_OF_TEXT = Ascii::ETX

;; A host's enquiry, ENQ, which the terminal answers.
ENQUIRY = Ascii::ENQ

;; DLE, which starts a packet and quotes the control characters inside one.
DATA_LINK_ESCAPE = Ascii::DLE

;; The refusal of a packet, NAK.
NEGATIVE_ACKNOWLEDGE = Ascii::NAK

;; What is added to a control character DLE quotes: it goes as the letter 64 places above it.
QUOTE_OFFSET = $40

;; The packet type after DLE B for the terminal's B protocol.
PACKET_B = 'B'

;; A packet's type: the host asks for one of the terminal's pages.
PACKET_REQUEST = 'R'

;; A packet's type, and after <PACKET_REQUEST> what is asked for: a page of text.
PACKET_PAGE = 'P'

;; A packet's type: the host shows one of the terminal's pages.
PACKET_DISPLAY = 'D'

;; The packet a page goes back to the host in.
PACKET_HOST_PAGE = 'H'

;; The packet that tells the host a request has failed.
PACKET_FAILURE = 'F'

;; What <SendCharacter> keeps in the receive buffer when the ACIA never takes a character.
SEND_FAILED = '$'

; The key codes the keyboard table gives for the terminal's own keys.

;; BREAK: the Protocol Menu.
KEY_MENU = $FE

;; SHIFT 0: upper case only, or upper and lower.
KEY_CASE = $FD

;; The control key with CLEAR: printing on or off.
KEY_PRINTER = $F8

;; The control key with BREAK: a break on the line.
KEY_BREAK = $F7

;; The control key with ;: the review of the pages.
KEY_REVIEW = $F5

;; No character for the key.
KEY_NONE = $FF

; The communications modes, the menu's Z.

;; Terminal communications: what is typed is sent, and what comes back is shown.
MODE_TERMINAL = 0

;; Store and forward: a page is written to send when the host asks for it.
MODE_STORE_AND_FORWARD = 1

;; Transmit BASIC program: LLIST, through the RS-232 port.
MODE_TRANSMIT_BASIC = 2

;; Receive BASIC program: what arrives is typed into BASIC.
MODE_RECEIVE_BASIC = 3

;; Transmit machine code, while its addresses are asked for.
MODE_TRANSMIT_CODE_ASK = 4

;; Transmit machine code, with its addresses.
MODE_TRANSMIT_CODE = 5

;; Receive machine code, while its address is asked for.
MODE_RECEIVE_CODE_ASK = 6

;; Receive machine code, with its address.
MODE_RECEIVE_CODE = 7

;; Go to BASIC.
MODE_BASIC = 8

; ----------------------------------------------------------------------------------------------------------------
; The work area
; ----------------------------------------------------------------------------------------------------------------

;; The size of the work area, which <Initialize> takes from the top of BASIC's string space.
WORK_SIZE = $66

;; Where Y points in the work area: past its first 17 bytes, so most of it is reached with short offsets.
WORK_BASE = $11

;; The terminal's work area, which Y points into. Its fields are offsets from Y. When the terminal starts again, the
;; line feeds, baud rate and word length, before <Work::SCREEN_START>, keep their values, and <Initialize> clears the
;; rest: the other settings come back half duplex, no parity, one stop bit, upper case only and MODEM I.
.scope Work

    ;; Whether a carriage return also moves down a line: $FF, ON, or 0, OFF, the menu's L.
    AUTO_LINE_FEED = -$10

    ;; What a cleared screen is filled with: <SCREEN_BLANK>, or <GRAPHICS_BLANK> in semigraphics.
    BLANK = -$0F

    ;; The baud rate, as the ACIA's control register's rate bits: the menu's B.
    BAUD_RATE = -$0E

    ;; What a character received is masked with: <MASK_SEVEN_BITS>, or $FF for eight bits.
    RECEIVE_MASK = -$0D

    ;; The word length, as the ACIA's control register's bits: 0 for eight bits or <CONTROL_SEVEN_BITS>, the menu's
    ;; W.
    WORD_LENGTH = -$0C

    ;; The first byte of the page being written to.
    SCREEN_START = -$0B

    ;; The byte after the page being written to.
    SCREEN_END = -$09

    ;; Where the next character goes.
    CURSOR = -$07

    ;; The cursor's low byte.
    CURSOR_LOW = -$06

    ;; The screen byte the cursor covers while it shows.
    UNDER_CURSOR = -$05

    ;; Counts keyboard scans down to the cursor's next blink.
    BLINK_COUNT = -$04

    ;; Nonzero while the cursor does not blink.
    CURSOR_HELD = -$03

    ;; The keys held with the one pressed: 1 SHIFT, 2 the down arrow, which is the terminal's control key.
    MODIFIERS = -$02

    ;; Nonzero for upper and lower case; 0 for upper case only, the menu's U.
    LOWERCASE = -$01

    ;; The sum of the machine code sent or received; $FF after a receive whose sum is wrong.
    CHECKSUM = 0

    ;; The communications mode, the menu's Z: a MODE_ code.
    MODE = $01

    ;; The duplex: 0, half, which shows what is typed, or $FF, full, which leaves it to the host's echo.
    DUPLEX = $02

    ;; The parity, as the ACIA's command register's parity bits: the menu's P.
    PARITY = $03

    ;; Where the line is: the column after the last character written, 0 at a line's start; negative after a
    ;; carriage return without a line feed, its column before it.
    COLUMN = $04

    ;; Where the interrupt handler puts the next character received.
    BUFFER_IN = $05

    ;; Where the last character taken from the buffer was.
    LAST_READ = $07

    ;; Where the next character is taken from the buffer.
    BUFFER_OUT = $09

    ;; The next character received to print.
    PRINT_NEXT = $0B

    ;; The stop bits, as the ACIA's control register's bit: 0 or $80, the menu's S.
    STOP_BITS = $0D

    ;; Nonzero while <ReadReceived> waits a while for a character.
    WAITING = $0E

    ;; The receive buffer's first byte: the stack's top when the terminal started.
    BUFFER_START = $0F

    ;; Nonzero once the host has sent <ENQUIRY>: from then a key pressed while the carrier is lost starts the review
    ;; of the pages rather than being sent.
    ENQUIRY_ANSWERED = $11

    ;; The keyboard column being scanned.
    SCAN_COLUMN = $12

    ;; The rows of the key that changed in the column.
    SCAN_CHANGED = $13

    ;; The rows each column read last, column 0 at the last byte.
    KEY_ROWS = $14

    ;; The first byte after <Work::KEY_ROWS>, which the menu borrows while it cycles a setting.
    MENU_CYCLE = $1C

    ;; Nonzero while what is received is also printed.
    PRINTING = $1D

    ;; Nonzero while the pages are reviewed.
    REVIEWING = $1E

    ;; Nonzero while a field takes a *, a dial's pause.
    STAR_ALLOWED = $1F

    ;; The packet sequence digit, '0' to '9'.
    SEQUENCE = $20

    ;; A packet's checksum.
    PACKET_CHECKSUM = $21

    ;; A page number; also where the LLIST being typed has got to.
    PAGE = $22

    ;; Nonzero when the Modem II is to dial once the menu is left.
    DIAL_PENDING = $23

    ;; The modem, the menu's M: 0 MODEM I, which the user dials, or 1 MODEM II, which dials itself.
    MODEM = $24

    ;; Where the phone number is: 0 not asked for, 1 being typed, 2 typed, or $FE left out.
    PHONE_STATE = $25

    ;; The phone number, up to 19 digits and a zero.
    PHONE_NUMBER = $26

    ;; Nonzero to show PLACE CALL once the page to forward is stored.
    PLACE_CALL = $3F

    ;; The byte after the receive buffer: the bottom of the string space below the work area.
    BUFFER_END = $40

    ;; The starting address of machine code to send or receive, as up to five digits and a zero.
    START_ADDRESS = $42

    ;; The ending address of machine code to send, as up to five digits and a zero.
    END_ADDRESS = $48

    ;; BASIC's console output and input hooks, <RVEC3> and <RVEC4>, as they were before a BASIC program's transfer.
    SAVED_HOOKS = $4E

.endscope
