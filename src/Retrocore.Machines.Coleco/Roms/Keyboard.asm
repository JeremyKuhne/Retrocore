;; COLECO ADAM KEYBOARD FIRMWARE ($F800-$FFFF)
;;
;; The program of the keyboard's 6801 (keyboard.u2), an MC6801 in its single chip mode with its own 2K of ROM and
;; 128 bytes of RAM, running at 1 MHz (ADAMTRM). It is ADAMnet device 1 (KEYBOARD_ID): RESET scans the key matrix
;; over and over (MAIN_LOOP), turns each key that changes into a code from KEY_CODES, SHIFTED_KEY_CODES or
;; CONTROL_KEY_CODES, combines HOME and the arrows into the codes for both (COMBINE_KEYS), repeats the keys that
;; repeat (REPEAT_KEY) and holds the codes until the master asks for them; NET_INTERRUPT answers the master's
;; messages, sending one code each time the master clears it to send (ADAMTRM chapter 3).
;;
;; The matrix has 13 columns, the 6801's outputs (ports 3 and 4), and 8 rows, its inputs (port 1), as ADAMTRM
;; describes: SELECT_COLUMN pulls one column low and reads which rows a key pulls low with it. A key's number is
;; its column times 8 plus its row; an event is a key's number with bit 7 set when the key went down.
;;
;; Coleco documented none of the firmware's names, so they are the SDK's own, after what each routine does; the
;; MC6801's registers and their bits have MC6801RM's names. The key codes are ADAMTRM's (its ASCII keycode table).
;; TICK counts time in ticks of a little under a millisecond.
;;
;; Maintained by hand. ColecoRomSourceTests check that it assembles byte-identically to the ROM.

.cpu M6801

; The MC6801's registers (MC6801RM figure 2-17), by the names its listings use; P2DATA, which they don't use,
; follows P2DDR.
;; Port 1's data direction register.
P1DDR = $0000
;; Port 2's data direction register.
P2DDR = $0001
;; Port 1's data: the matrix's rows, low where a key in the selected column is down.
P1DATA = $0002
;; Port 2's data.
P2DATA = $0003
;; Port 3's data direction register: columns 0-7, one an output at a time.
P3DDR = $0004
;; Port 4's data direction register: columns 8-12, one an output at a time.
P4DDR = $0005
;; Port 3's data.
P3DATA = $0006
;; Port 4's data.
P4DATA = $0007
;; The timer's control and status register.
TCSR = $0008
;; The free-running counter.
TIMER = $0009
;; The output compare register.
OUTCMP = $000B
;; The serial interface's rate and mode control register.
RMCR = $0010
;; The serial interface's transmit/receive control and status register.
TRCS = $0011
;; The serial interface's receive data register.
RX = $0012
;; The serial interface's transmit data register.
TX = $0013

; Register bits (MC6801RM).
;; TCSR: the output compare interrupt's enable.
EOCI = $08
;; RMCR: CC0, which with CC1 clear selects NRZ with the internal clock; SS1 and SS0 clear give E/16.
CC0 = $04
;; TRCS: wake-up on an idle line.
WU = $01
;; TRCS: the transmitter's enable.
TE = $02
;; TRCS: the transmit interrupt's enable.
TIE = $04
;; TRCS: the receiver's enable.
RE = $08
;; TRCS: the receive interrupt's enable.
RIE = $10
;; TRCS: the transmit data register is empty.
TDRE = $20
;; TRCS: an overrun or framing error.
ORFE = $40
;; P2DDR: port 2's bit 4, the serial interface's transmit line, ADAMnet's data line.
TRANSMIT_LINE = $10

; ADAMnet's messages (ADAMTRM 3.3): the type in the high nibble, the device's address in the low.
;; The keyboard's address, by ADAMTRM's name.
KEYBOARD_ID = 1
;; The bits of a message's first byte that hold the address.
ADDRESS_BITS = $0F
;; The command that resets a device.
COMMAND_RESET = $00
;; The command that asks for a device's status.
COMMAND_STATUS = $10
;; The command that acknowledges a device's message.
COMMAND_ACK = $20
;; The command that clears a device to send (ADAMTRM's CLR).
COMMAND_CLR = $30
;; The command that asks whether a device has a message to send.
COMMAND_RECEIVE = $40
;; The command that sends a device data.
COMMAND_SEND = $60
;; Type 13, which the master sends (its firmware) but ADAMTRM doesn't list; the keyboard refuses it.
COMMAND_13 = $D0
;; The response that gives a device's status.
RESPONSE_STATUS = $80
;; The response that acknowledges a command.
RESPONSE_ACK = $90
;; The response that sends the master data.
RESPONSE_SEND = $B0
;; The response that refuses a command.
RESPONSE_NACK = $C0
;; The bytes of STATUS_MESSAGE after its first.
STATUS_LENGTH = 4
;; The bytes of data in a key's message.
KEY_LENGTH = 1
;; How long SEND_BYTE waits for the transmitter, in passes of its loop.
SEND_TRIES = $16
;; How long DROP_ECHO waits, in passes of its loops: one limit for both of its steps.
ECHO_TRIES = $22

; NET_STATE's values: the entries of NET_STATES.
;; Waiting for a command.
NET_COMMAND_STATE = 0
;; Sending STATUS_MESSAGE's bytes.
NET_STATUS_STATE = 5
;; Sending its checksum.
NET_STATUS_CHECKSUM_STATE = 6
;; Waiting for the byte after it.
NET_STATUS_SENT_STATE = 7
;; Sending the high byte of a key message's length.
NET_LENGTH_HIGH_STATE = 8
;; Sending its low byte.
NET_LENGTH_LOW_STATE = 9
;; Sending the key.
NET_KEY_STATE = 10
;; Sending its checksum.
NET_KEY_CHECKSUM_STATE = 11
;; Waiting for the master's ACK.
NET_KEY_SENT_STATE = 12

; Memory.
;; The first byte of RAM.
RAM_START = $0080
;; The last byte of RAM.
RAM_END = $00FF
;; The top of the stack.
STACK_TOP = $00F7

; Time.
;; The E cycles from TICK's read of the counter to its next interrupt; a tick adds the time from match to read.
TICK_CYCLES = $03B2
;; The ticks after which TICK restarts the keyboard unless MAIN_LOOP or COMBINE_KEYS sets WATCHDOG again.
WATCHDOG_TICKS = $10
;; The ticks a change must last before DEBOUNCE takes it.
DEBOUNCE_TICKS = 10
;; The ticks a held key waits in REPEAT_DELAYING before REPEAT_KEY counts to its first repeat: about half a
;; second.
REPEAT_DELAY_TICKS = $0215
;; One less than the ticks between repeats; the first comes REPEAT_TICKS + 2 ticks after REPEAT_DELAY_TICKS.
REPEAT_TICKS = $002D
;; How many times COMBINE_KEYS reads no key, waiting for a second key, before it takes the first alone.
COMBINE_TRIES = $003C

; The matrix.
;; Its columns.
COLUMNS = 13
;; Its rows.
ROWS = 8
;; The bits of port 4 that are columns.
P4_COLUMNS = $1F
;; An event's bit for a key that went down; READ_KEY's answer for a key that is down.
PRESSED = $80
;; The bits of an event that give the key's number.
KEY_NUMBER = $7F
;; The bits of a key's number that give its column.
COLUMN_BITS = $78
;; The bits of a key's number that give its row.
ROW_BITS = $07
;; The keys in each of KEY_CODES' tables: the keys after them have no code.
TABLE_KEYS = 72
;; CONTROL's key number.
CONTROL_KEY = $48
;; SHIFT's key number.
SHIFT_KEY = $50
;; LOCK's key number.
LOCK_KEY = $58
;; HOME's key number.
HOME_KEY = $60
;; FIND_FIRST_ROW's bit (BIT_MASKS' entry) that it has found a row.
ROW_FOUND_BIT = 6
;; Its value.
ROW_FOUND = $40
;; FIND_FIRST_ROW's bit (BIT_MASKS' entry) that the key went down.
ROW_PRESSED_BIT = 7

; MODIFIERS' bits.
;; UPDATE_MODIFIERS' bit (BIT_MASKS' entry) for CONTROL held.
CONTROL_DOWN = 0
;; Its bit for SHIFT held.
SHIFT_DOWN = 1
;; Its bit for LOCK held.
LOCK_DOWN = 2
;; Set while the keys are locked shifted: each press of LOCK changes it.
LOCKED = $08
;; The bits TABLE_OFFSETS is indexed by.
MODIFIER_BITS = $0F
;; Where SHIFTED_KEY_CODES is in KEY_CODES.
SHIFTED_TABLE = 72
;; Where CONTROL_KEY_CODES is.
CONTROL_TABLE = 144

; Key codes (ADAMTRM's keycode table).
;; BACKSPACE.
BACKSPACE = $08
;; DEL, the last code that repeats among the characters.
DEL = $7F
;; HOME.
HOME = $80
;; The up arrow; the right, down and left arrows follow it.
UP_ARROW = $A0
;; The right arrow.
RIGHT_ARROW = $A1
;; The down arrow.
DOWN_ARROW = $A2
;; The left arrow.
LEFT_ARROW = $A3
;; The low two bits of an arrow's code: 0 up, 1 right, 2 down, 3 left.
DIRECTION = $03
;; The up and right arrows together.
UP_RIGHT = $A8
;; The right and down arrows together.
RIGHT_DOWN = $A9
;; The down and left arrows together.
DOWN_LEFT = $AA
;; The left and up arrows together.
LEFT_UP = $AB
;; HOME with the up arrow; HOME with the right, down and left arrows follow it.
HOME_UP = $AC
;; SHIFT with BACKSPACE.
SHIFT_BACKSPACE = $B8
;; No key.
NO_KEY = $FF

; Flags.
;; True.
TRUE = $FF
;; False.
FALSE = 0

; DEBOUNCE_STATE's values.
;; Looking for a key that changed.
DEBOUNCE_IDLE_STATE = 0
;; Waiting DEBOUNCE_TICKS.
DEBOUNCE_WAIT_STATE = 1
;; Checking that the change lasted.
DEBOUNCE_CONFIRM_STATE = 2

; REPEAT_STATE's values.
;; No key repeating.
REPEAT_OFF = 0
;; A key held, waiting REPEAT_DELAY_TICKS.
REPEAT_DELAYING = 1
;; A key repeating every REPEAT_TICKS.
REPEAT_REPEATING = 2
;; The keys KEY_BUFFER holds.
BUFFER_SIZE = 20

; Variables. Those named for work are scratch, shared by several routines.
;; A byte of MODIFIERS or KEY_IMAGE that UPDATE_MODIFIERS or UPDATE_IMAGE is changing.
BITS_WORK = $0081
;; SCAN_MATRIX's column; the changed rows SPLIT_CHANGES takes; FIND_FIRST_ROW's row and bits; READ_KEY's rows.
SCAN_COLUMN = $0082
;; REPEAT_KEY's key; READ_KEY's key, then its column; UPDATE_IMAGE's PRESSED bit; DEBOUNCE's READ_KEY answer.
KEY_WORK = $0083
;; READ_KEY's row; UPDATE_MODIFIERS' event; UPDATE_IMAGE's column; GET_KEY's key.
ROW_WORK = $0084
;; TRANSLATE_EVENT's event; UPDATE_MODIFIERS' flag that the key is a modifier (TRUE) or not (0); UPDATE_IMAGE's row.
EVENT_WORK = $0085
;; COUNT_BITS' count of bits to go; READ_TICKS' copy of TICKS' high byte.
TICKS_HIGH = $0086
;; COUNT_BITS' count.
BIT_COUNT = $0087
;; The event TRANSLATE_EVENT translates.
EVENT = $0088
;; Its key's number.
EVENT_KEY = $0089
;; Its PRESSED bit.
EVENT_PRESSED = $008A
;; The modifier keys held (CONTROL_DOWN, SHIFT_DOWN, LOCK_DOWN) and LOCKED.
MODIFIERS = $008B
;; The image FIND_CHANGED_KEY compares (KEY_IMAGE).
SCAN_IMAGE = $008C
;; The rows that changed in the column SCAN_MATRIX found.
SCAN_CHANGES = $008E
;; That column.
SCAN_FOUND = $008F
;; The rows of that column whose keys went up: SPLIT_CHANGES' record, which PRESSED_ROWS ends.
RELEASED_ROWS = $0090
;; The rows whose keys went down.
PRESSED_ROWS = $0091
;; SPLIT_CHANGES' return address.
SPLIT_RETURN = $0092
;; DEBOUNCE's answer.
DEBOUNCE_RESULT = $0094
;; Cleared by DEBOUNCE and read by nothing.
DEBOUNCE_UNUSED = $0095
;; DEBOUNCE's state (DEBOUNCE_IDLE_STATE, DEBOUNCE_WAIT_STATE or DEBOUNCE_CONFIRM_STATE).
DEBOUNCE_STATE = $0096
;; The event DEBOUNCE is checking.
DEBOUNCE_EVENT = $0097
;; The low byte of TICKS when DEBOUNCE checks it.
DEBOUNCE_TIME = $0098
;; The rows each column last read, one byte a column (13): a bit clear for a key down.
KEY_IMAGE = $0099
;; GET_KEY's flag that the event was a key going down (1).
GET_KEY_DOWN = $00A6
;; UPDATE_MODIFIERS' flag that the modifier went down (TRUE).
MODIFIER_DOWN = $00A7
;; TRUE when the last event was a key going down, other than a modifier.
KEY_DOWN = $00A8
;; The first of two keys COMBINE_KEYS may combine.
FIRST_KEY = $00A9
;; The key after it, which MAIN_LOOP takes next when it isn't combined; 0 for none, so a held $00 (CONTROL with 2)
;; is lost.
HELD_KEY = $00AA
;; The ticks left before TICK restarts the keyboard.
WATCHDOG = $00AB
;; REPEAT_KEY's state (REPEAT_OFF, REPEAT_DELAYING or REPEAT_REPEATING).
REPEAT_STATE = $00AC
;; The code that repeats.
REPEAT_CODE = $00AD
;; When REPEAT_DELAY_TICKS end (TICKS).
REPEAT_START = $00AE
;; When it repeats next: the first tick after this.
REPEAT_NEXT = $00B0
;; The ticks since RESET, counted by TICK.
TICKS = $00B2
;; The codes waiting to be sent: a ring of BUFFER_SIZE bytes.
KEY_BUFFER = $00B4
;; Where TAKE_KEY reads it next.
BUFFER_READ = $00C8
;; Where PUT_KEY writes it next.
BUFFER_WRITE = $00C9
;; TRUE when KEY_BUFFER holds a code.
BUFFER_HAS_KEYS = $00CA
;; NET_INTERRUPT's state: NET_STATES' entry.
NET_STATE = $00CB
;; The bytes of STATUS_MESSAGE left to send.
NET_COUNT = $00CC
;; The checksum of the message being sent.
NET_CHECKSUM = $00CE
;; The next byte of STATUS_MESSAGE to send.
NET_INDEX = $00CF
;; 1 while the serial interface's interrupts are for transmitting.
NET_TRANSMITTING = $00D0
;; Nonzero while OUTPUT_KEY holds a code to send.
KEY_READY = $00F8
;; The code the next CLR sends.
OUTPUT_KEY = $00F9

.org $F800

;; Power-on, reset and the RESET command: clears RAM, sets up the ports, the serial interface and the timer
;; (INITIALIZE), starts TICK and goes to MAIN_LOOP.
RESET:
    SEI
    LDS #STACK_TOP
    LDX #RAM_END
RESET_CLEAR_RAM:
    CLR $00,X
    DEX
    CPX #RAM_START
    BCC RESET_CLEAR_RAM
    JSR INITIALIZE
    LDAA TCSR
    LDD TIMER
    ADDD #TICK_CYCLES
    STD OUTCMP
    CLI
    JMP MAIN_LOOP

;; Gives an event's key's place in KEY_CODES, by the modifiers held (TABLE_OFFSETS).
;; In: A = the event, X = MODIFIERS
;; Out: A = the place, or NO_KEY for a key beyond the tables
KEY_TABLE_INDEX:
    ANDA #KEY_NUMBER
    CMPA #TABLE_KEYS
    BMI KEY_TABLE_INDEX_IN_TABLE
    LDAA #NO_KEY
    RTS
KEY_TABLE_INDEX_IN_TABLE:
    LDAB $00,X
    ANDB #MODIFIER_BITS
    LDX #TABLE_OFFSETS
    ABX
    LDAB $00,X
    ABA
    RTS

;; Where each combination of MODIFIERS' bits finds its table in KEY_CODES: CONTROL wins, then SHIFT or
;; LOCKED.
TABLE_OFFSETS:
    .byte 0, CONTROL_TABLE, SHIFTED_TABLE, CONTROL_TABLE ; none, CONTROL, SHIFT, CONTROL and SHIFT
    .byte 0, CONTROL_TABLE, SHIFTED_TABLE, CONTROL_TABLE ; the same with LOCK held
    .byte SHIFTED_TABLE, CONTROL_TABLE, SHIFTED_TABLE, CONTROL_TABLE ; locked
    .byte SHIFTED_TABLE, CONTROL_TABLE, SHIFTED_TABLE, CONTROL_TABLE ; locked, with LOCK held

;; Reads the columns from the last down, until one differs from the image.
;; In: X = the image (KEY_IMAGE)
;; Out: A = the rows that changed in that column (0 for none), B = its rows with a key down (set bits),
;; SCAN_COLUMN = the column
SCAN_MATRIX:
    LDAB #COLUMNS
    STAB SCAN_COLUMN
    ABX
SCAN_MATRIX_NEXT:
    LDAA SCAN_COLUMN
    DECA
    JSR SELECT_COLUMN
    DEX
    TAB
    COMB
    EORA $00,X
    BNE SCAN_MATRIX_DONE
    DEC SCAN_COLUMN
    BNE SCAN_MATRIX_NEXT
SCAN_MATRIX_DONE:
    TSTA
    BEQ SCAN_MATRIX_RETURN
    DEC SCAN_COLUMN
SCAN_MATRIX_RETURN:
    RTS

;; Turns an event into a key code: CONTROL, SHIFT and LOCK change MODIFIERS instead, and HOME gives HOME
;; whatever the modifiers. Sets KEY_DOWN for a key, not a modifier, that went down.
;; In: A = the event
;; Out: A = the code, NO_KEY for a modifier or a place with no key
TRANSLATE_EVENT:
    STAA EVENT
    STAA EVENT_WORK
    ANDA #PRESSED
    STAA EVENT_PRESSED
    LDAA EVENT_WORK
    ANDA #KEY_NUMBER
    STAA EVENT_KEY
    EORA #CONTROL_KEY
    BEQ TRANSLATE_EVENT_MODIFIER
    LDAA EVENT_KEY
    EORA #SHIFT_KEY
    BEQ TRANSLATE_EVENT_MODIFIER
    LDAA EVENT_KEY
    EORA #LOCK_KEY
    BNE TRANSLATE_EVENT_KEY
TRANSLATE_EVENT_MODIFIER:
    LDAA EVENT
    LDX #MODIFIERS
    JSR UPDATE_MODIFIERS
    LDAA #NO_KEY
    CLR KEY_DOWN
    BRA TRANSLATE_EVENT_DONE
TRANSLATE_EVENT_KEY:
    LDAA EVENT_PRESSED
    CLR KEY_DOWN
    COMA
    BITA #PRESSED
    BNE TRANSLATE_EVENT_HOME_CHECK
    COM KEY_DOWN
TRANSLATE_EVENT_HOME_CHECK:
    LDAA EVENT_KEY
    EORA #HOME_KEY
    BNE TRANSLATE_EVENT_LOOK_UP
    LDAA #HOME
    BRA TRANSLATE_EVENT_DONE
TRANSLATE_EVENT_LOOK_UP:
    LDX #MODIFIERS
    LDAA EVENT
    JSR LOOK_UP_KEY
TRANSLATE_EVENT_DONE:
    RTS

;; Finds a key that changed: the first changed row of the last column that differs from the image, unless the
;; change is ambiguous (CHECK_ONE_KEY).
;; In: X = the image (KEY_IMAGE)
;; Out: A = the event, or NO_KEY for none
FIND_CHANGED_KEY:
    STX SCAN_IMAGE
    JSR SCAN_MATRIX
    STAA SCAN_CHANGES
    PSHB
    LDAB SCAN_COLUMN
    STAB SCAN_FOUND
    PULB
    TSTA
    BEQ FIND_CHANGED_KEY_NONE
    TBA
    JSR CHECK_ONE_KEY
    TSTA
    BNE FIND_CHANGED_KEY_AMBIGUOUS
    LDX #RELEASED_ROWS
    PSHX
    LDX SCAN_IMAGE
    LDAA SCAN_CHANGES
    STAA SCAN_COLUMN
    LDAA SCAN_FOUND
    JSR SPLIT_CHANGES
    LDX #RELEASED_ROWS
    JSR FIND_FIRST_ROW
    STAA SCAN_COLUMN
    LDAA SCAN_FOUND
    JSR MAKE_EVENT
    BRA FIND_CHANGED_KEY_DONE
FIND_CHANGED_KEY_AMBIGUOUS:
    LDAA #NO_KEY
FIND_CHANGED_KEY_DONE:
    BRA FIND_CHANGED_KEY_RETURN
FIND_CHANGED_KEY_NONE:
    LDAA #NO_KEY
FIND_CHANGED_KEY_RETURN:
    RTS

;; Splits a column's changed rows into those whose keys went up and those whose keys went down.
;; In: A = the column, X = the image, SCAN_COLUMN = the changed rows, and on the stack under the return address the
;; record's address (RELEASED_ROWS), which it takes off
;; Out: RELEASED_ROWS = the rows that went up, PRESSED_ROWS = the rows that went down, when the record is those
SPLIT_CHANGES:
    TAB
    ABX
    LDAA $00,X
    TAB
    COMA
    ANDA SCAN_COLUMN
    PULX
    STX SPLIT_RETURN
    PULX
    STAA $00,X
    ANDB SCAN_COLUMN
    STAB $01,X
    LDX SPLIT_RETURN
    PSHX
    RTS

;; Makes an event of a column and FIND_FIRST_ROW's row.
;; In: A = the column, SCAN_COLUMN = the row, with PRESSED for a key that went down
;; Out: A = the event
MAKE_EVENT:
    ASLA
    ASLA
    ASLA
    LDAB SCAN_COLUMN
    STAA SCAN_COLUMN
    ANDB #PRESSED | ROW_BITS
    ORAB SCAN_COLUMN
    TBA
    RTS

;; Finds an event's key's code in KEY_CODES.
;; In: A = the event, X = MODIFIERS
;; Out: A = the code, or NO_KEY
LOOK_UP_KEY:
    JSR KEY_TABLE_INDEX
    INCA
    BEQ LOOK_UP_KEY_NONE
    DECA
    PSHX
    LDX #KEY_CODES
    TAB
    ABX
    LDAA $00,X
    PULX
    BRA LOOK_UP_KEY_DONE
LOOK_UP_KEY_NONE:
    LDAA #NO_KEY
LOOK_UP_KEY_DONE:
    RTS

;; Reads whether a key is down.
;; In: A = the key's number
;; Out: A = PRESSED if it is down, else 0
READ_KEY:
    STAA KEY_WORK
    ANDA #ROW_BITS
    STAA ROW_WORK
    LDAA KEY_WORK
    ANDA #COLUMN_BITS
    LSRA
    LSRA
    LSRA
    STAA KEY_WORK
    JSR SELECT_COLUMN
    STAA SCAN_COLUMN
    LDAB ROW_WORK
    PSHX
    LDX #BIT_MASKS
    ABX
    LDAB $00,X
    ANDB SCAN_COLUMN
    PULX
    BNE READ_KEY_UP
    LDAA #PRESSED
    BRA READ_KEY_DONE
READ_KEY_UP:
    CLRA
READ_KEY_DONE:
    RTS

;; Sets or clears a modifier's bit in MODIFIERS as it goes down or up; LOCK going down changes LOCKED.
;; In: A = the event, X = MODIFIERS
UPDATE_MODIFIERS:
    STAA ROW_WORK
    CLR MODIFIER_DOWN
    LDAB #TRUE
    STAB EVENT_WORK
    ANDA #KEY_NUMBER
    STAA SCAN_COLUMN
    EORA #CONTROL_KEY
    BEQ UPDATE_MODIFIERS_CONTROL
    LDAA SCAN_COLUMN
    EORA #SHIFT_KEY
    BEQ UPDATE_MODIFIERS_SHIFT
    LDAA SCAN_COLUMN
    EORA #LOCK_KEY
    BEQ UPDATE_MODIFIERS_LOCK
    BRA UPDATE_MODIFIERS_OTHER
UPDATE_MODIFIERS_CONTROL:
    LDAA ROW_WORK
    COMA
    BITA #PRESSED
    BNE UPDATE_MODIFIERS_CONTROL_BIT
    COM MODIFIER_DOWN
UPDATE_MODIFIERS_CONTROL_BIT:
    LDAA #CONTROL_DOWN
    BRA UPDATE_MODIFIERS_APPLY
UPDATE_MODIFIERS_SHIFT:
    LDAA ROW_WORK
    COMA
    BITA #PRESSED
    BNE UPDATE_MODIFIERS_SHIFT_BIT
    COM MODIFIER_DOWN
UPDATE_MODIFIERS_SHIFT_BIT:
    LDAA #SHIFT_DOWN
    BRA UPDATE_MODIFIERS_APPLY
UPDATE_MODIFIERS_LOCK:
    LDAA ROW_WORK
    COMA
    BITA #PRESSED
    BNE UPDATE_MODIFIERS_LOCK_BIT
    LDAA #LOCKED
    EORA $00,X
    STAA $00,X
    COM MODIFIER_DOWN
UPDATE_MODIFIERS_LOCK_BIT:
    LDAA #LOCK_DOWN
    BRA UPDATE_MODIFIERS_APPLY
UPDATE_MODIFIERS_OTHER:
    INC EVENT_WORK
UPDATE_MODIFIERS_APPLY:
    LDAB EVENT_WORK
    BEQ UPDATE_MODIFIERS_DONE
    LDAB $00,X
    STAB BITS_WORK
    PSHX
    LDAB MODIFIER_DOWN
    BNE UPDATE_MODIFIERS_SET
    TAB
    LDX #BIT_MASKS
    ABX
    LDAB $00,X
    COMB
    ANDB BITS_WORK
    STAB BITS_WORK
    BRA UPDATE_MODIFIERS_STORE
UPDATE_MODIFIERS_SET:
    TAB
    LDX #BIT_MASKS
    ABX
    LDAB $00,X
    ORAB BITS_WORK
    STAB BITS_WORK
UPDATE_MODIFIERS_STORE:
    PULX
    STAB $00,X
UPDATE_MODIFIERS_DONE:
    RTS

;; Finds the first row, from row 0, whose key went up or down.
;; In: X = SPLIT_CHANGES' record (RELEASED_ROWS)
;; Out: A = SCAN_COLUMN = the row, with ROW_FOUND, and PRESSED for a key that went down; the record is rotated
FIND_FIRST_ROW:
    CLR SCAN_COLUMN
FIND_FIRST_ROW_NEXT:
    INX
    LDAA $00,X
    RORA
    STAA $00,X
    BCC FIND_FIRST_ROW_RELEASED
    PSHX
    LDAB #ROW_FOUND_BIT
    LDX #BIT_MASKS
    ABX
    LDAB $00,X
    ORAB SCAN_COLUMN
    STAB SCAN_COLUMN
    LDAB #ROW_PRESSED_BIT
    LDX #BIT_MASKS
    ABX
    LDAB $00,X
    ORAB SCAN_COLUMN
    STAB SCAN_COLUMN
    PULX
FIND_FIRST_ROW_RELEASED:
    DEX
    LDAA $00,X
    RORA
    STAA $00,X
    BCC FIND_FIRST_ROW_COUNT
    PSHX
    LDAB #ROW_FOUND_BIT
    LDX #BIT_MASKS
    ABX
    LDAB $00,X
    ORAB SCAN_COLUMN
    STAB SCAN_COLUMN
    PULX
FIND_FIRST_ROW_COUNT:
    LDAA SCAN_COLUMN
    BITA #ROW_FOUND
    BNE FIND_FIRST_ROW_CHECK
    INC SCAN_COLUMN
FIND_FIRST_ROW_CHECK:
    LDAA SCAN_COLUMN
    BITA #ROW_FOUND
    BNE FIND_FIRST_ROW_DONE
    BITA #ROWS
    BNE FIND_FIRST_ROW_DONE
    BRA FIND_FIRST_ROW_NEXT
FIND_FIRST_ROW_DONE:
    RTS

;; Checks that a column's change can only be one key: one row down in it, or no other column joined to it
;; through keys held down (read on ports 3 and 4).
;; In: A = the column's rows with a key down (set bits)
;; Out: A = 0 if so, else $FF
CHECK_ONE_KEY:
    JSR COUNT_BITS
    DECA
    BEQ CHECK_ONE_KEY_DONE
    LDAA P3DATA
    COMA
    JSR COUNT_BITS
    STAA SCAN_COLUMN
    LDAA P4DATA
    COMA
    ANDA #P4_COLUMNS
    JSR COUNT_BITS
    ADDA SCAN_COLUMN
    DECA
    BEQ CHECK_ONE_KEY_DONE
    LDAA #$FF
CHECK_ONE_KEY_DONE:
    RTS

;; Counts the bits set in A.
;; In: A = the byte
;; Out: A = the count
COUNT_BITS:
    LDAB #$00
    STAB BIT_COUNT
    LDAB #8
    STAB TICKS_HIGH
COUNT_BITS_NEXT:
    RORA
    BCC COUNT_BITS_ZERO
    INC BIT_COUNT
COUNT_BITS_ZERO:
    DEC TICKS_HIGH
    BNE COUNT_BITS_NEXT
    LDAA BIT_COUNT
    RTS

;; Records an event in the image: clears the key's bit for a key that went down, sets it for one that went up.
;; In: A = the event, X = the image (KEY_IMAGE)
UPDATE_IMAGE:
    STAA EVENT_WORK
    ANDA #PRESSED
    STAA KEY_WORK
    LDAA EVENT_WORK
    ANDA #COLUMN_BITS
    LSRA
    LSRA
    LSRA
    STAA ROW_WORK
    LDAA EVENT_WORK
    ANDA #ROW_BITS
    STAA EVENT_WORK
    LDAA KEY_WORK
    BEQ UPDATE_IMAGE_RELEASED
    LDAB ROW_WORK
    ABX
    LDAA $00,X
    STAA BITS_WORK
    LDAB EVENT_WORK
    PSHX
    LDX #BIT_MASKS
    ABX
    LDAB $00,X
    COMB
    ANDB BITS_WORK
    STAB BITS_WORK
    PULX
    STAB $00,X
    BRA UPDATE_IMAGE_DONE
UPDATE_IMAGE_RELEASED:
    LDAB ROW_WORK
    ABX
    LDAA $00,X
    STAA BITS_WORK
    LDAB EVENT_WORK
    PSHX
    LDX #BIT_MASKS
    ABX
    LDAB $00,X
    ORAB BITS_WORK
    STAB BITS_WORK
    PULX
    STAB $00,X
UPDATE_IMAGE_DONE:
    RTS

;; Takes a key's change once it has lasted DEBOUNCE_TICKS: finds a change, waits, then reads the key again and,
;; if it still differs, records it in KEY_IMAGE and translates it (TRANSLATE_EVENT). One step a call.
;; Out: A = the code, or NO_KEY
DEBOUNCE:
    LDAA #NO_KEY
    STAA DEBOUNCE_RESULT
    LDAA #$00
    STAA DEBOUNCE_UNUSED
    LDAA DEBOUNCE_STATE
    CMPA #DEBOUNCE_IDLE_STATE
    BEQ DEBOUNCE_IDLE
    DECA
    BEQ DEBOUNCE_WAIT
    BRA DEBOUNCE_CONFIRM
DEBOUNCE_IDLE:
    LDX #KEY_IMAGE
    JSR FIND_CHANGED_KEY
    CMPA #NO_KEY
    BEQ DEBOUNCE_IDLE_DONE
    STAA DEBOUNCE_EVENT
    JSR READ_TICKS
    ADDA #DEBOUNCE_TICKS
    STAA DEBOUNCE_TIME
    LDAA #DEBOUNCE_WAIT_STATE
    STAA DEBOUNCE_STATE
DEBOUNCE_IDLE_DONE:
    BRA DEBOUNCE_DONE
DEBOUNCE_WAIT:
    JSR READ_TICKS
    LDAB DEBOUNCE_TIME
    CBA
    BNE DEBOUNCE_WAIT_DONE
    LDAA #DEBOUNCE_CONFIRM_STATE
    STAA DEBOUNCE_STATE
DEBOUNCE_WAIT_DONE:
    BRA DEBOUNCE_DONE
DEBOUNCE_CONFIRM:
    LDAA DEBOUNCE_EVENT
    ANDA #KEY_NUMBER
    JSR READ_KEY
    STAA KEY_WORK
    LDAA DEBOUNCE_EVENT
    ANDA #PRESSED
    EORA KEY_WORK
    BNE DEBOUNCE_RESTART
    LDAA DEBOUNCE_EVENT
    LDX #KEY_IMAGE
    JSR UPDATE_IMAGE
    LDAA DEBOUNCE_EVENT
    JSR TRANSLATE_EVENT
    STAA DEBOUNCE_RESULT
DEBOUNCE_RESTART:
    LDAA #DEBOUNCE_IDLE_STATE
    STAA DEBOUNCE_STATE
DEBOUNCE_DONE:
    LDAA DEBOUNCE_RESULT
    RTS

;; The codes of the keys with no modifier, by key number: each line a column, its rows 0-7.
KEY_CODES:
    .byte $90, $81, $82, $83, $84, $85, $86, $91 ; WILD CARD, I-VI, UNDO
    .byte '1', '2', '3', '4', '5', '6', '7', '8' ; 1-8
    .byte $09, 'q', 'w', 'e', 'r', 't', 'y', 'u' ; TAB, Q-U
    .byte 'a', 's', 'd', 'f', 'g', 'h', 'j', 'k' ; A-K
    .byte 'z', 'x', 'c', 'v', 'b', 'n', 'm', ',' ; Z-M, comma
    .byte '9', '0', '-', '+', '^', 'l', ';', $27 ; 9, 0, -, +, ^, L, ;, '
    .byte 'i', 'o', 'p', '[', ']', '.', '/', $0D ; I, O, P, [, ], ., /, RETURN
    .byte $5C, $1B, NO_KEY, NO_KEY, ' ', $92, $93, $96 ; \, ESCAPE/WP, -, -, SPACE, MOVE/COPY, STORE/GET, CLEAR
    .byte $A0, $A1, $A2, $A3, $08, $94, $95, $97 ; the arrows, BACKSPACE, INSERT, PRINT, DELETE

;; The codes with SHIFT, or locked.
SHIFTED_KEY_CODES:
    .byte $98, $89, $8A, $8B, $8C, $8D, $8E, $99 ; WILD CARD, I-VI, UNDO
    .byte '!', '@', '#', '$', '%', '_', '&', '*' ; 1-8
    .byte $B9, 'Q', 'W', 'E', 'R', 'T', 'Y', 'U' ; TAB, Q-U
    .byte 'A', 'S', 'D', 'F', 'G', 'H', 'J', 'K' ; A-K
    .byte 'Z', 'X', 'C', 'V', 'B', 'N', 'M', '<' ; Z-M, comma
    .byte '(', ')', '`', '=', '~', 'L', ':', '"' ; 9, 0, -, +, ^, L, ;, '
    .byte 'I', 'O', 'P', '{', '}', '>', '?', $0D ; I, O, P, [, ], ., /, RETURN
    .byte '|', $1B, NO_KEY, NO_KEY, ' ', $9A, $9B, $9E ; \, ESCAPE/WP, -, -, SPACE, MOVE/COPY, STORE/GET, CLEAR
    .byte $A0, $A1, $A2, $A3, $08, $9C, $9D, $9F ; the arrows, BACKSPACE, INSERT, PRINT, DELETE

;; The codes with CONTROL.
CONTROL_KEY_CODES:
    .byte $90, $81, $82, $83, $84, $85, $86, $91 ; WILD CARD, I-VI, UNDO
    .byte '1', $00, '3', '4', '5', $1F, '7', '8' ; 1-8
    .byte $09, $11, $17, $05, $12, $14, $19, $15 ; TAB, Q-U
    .byte $01, $13, $04, $06, $07, $08, $0A, $0B ; A-K
    .byte $1A, $18, $03, $16, $02, $0E, $0D, ',' ; Z-M, comma
    .byte '9', '0', '-', '+', $1E, $0C, ';', $27 ; 9, 0, -, +, ^, L, ;, '
    .byte $09, $0F, $10, $1B, $1D, '.', '/', $0D ; I, O, P, [, ], ., /, RETURN
    .byte $1C, $1B, NO_KEY, NO_KEY, ' ', $92, $93, $96 ; \, ESCAPE/WP, -, -, SPACE, MOVE/COPY, STORE/GET, CLEAR
    .byte $A4, $A5, $A6, $A7, $08, $94, $95, $7F ; the arrows, BACKSPACE, INSERT, PRINT, DELETE

;; Each bit, from bit 0.
BIT_MASKS:
    .byte $01, $02, $04, $08, $10, $20, $40, $80

;; Makes a column the one output, driven low, and reads the rows.
;; In: A = the column (0-12)
;; Out: A = the rows (P1DATA), a bit clear for a key down
;; Keeps: X
SELECT_COLUMN:
    PSHX
    TAB
    ASLB
    LDX #COLUMN_LINES
    ABX
    LDD $00,X
    STD P3DDR
    LDD #0
    STD P3DATA
    LDAA P1DATA
    PULX
    RTS

;; The data direction bits of ports 3 and 4 that select each column.
COLUMN_LINES:
    .dbyt $0100, $0200, $0400, $0800, $1000, $2000, $4000, $8000 ; columns 0-7, port 3
    .dbyt $0001, $0002, $0004, $0008, $0010 ; columns 8-12, port 4

;; Gets the next code from the keyboard: a key that went down, or a repeat (REPEAT_KEY).
;; Out: A = the code, or NO_KEY
GET_KEY:
    JSR DEBOUNCE
    STAA ROW_WORK
    CLRA
    LDAB KEY_DOWN
    CMPB #TRUE
    BNE GET_KEY_REPEAT
    INCA
GET_KEY_REPEAT:
    STAA GET_KEY_DOWN
    LDAA ROW_WORK
    JSR REPEAT_KEY
    STAA ROW_WORK
    LDAA GET_KEY_DOWN
    BNE GET_KEY_DONE
    LDAA #NO_KEY
    STAA ROW_WORK
GET_KEY_DONE:
    LDAA ROW_WORK
    RTS

;; The output compare interrupt, every TICK_CYCLES: counts TICKS and restarts the keyboard (RESET) when
;; neither MAIN_LOOP nor COMBINE_KEYS has set WATCHDOG for WATCHDOG_TICKS.
TICK:
    LDAA TCSR
    LDD TIMER
    ADDD #TICK_CYCLES
    STD OUTCMP
    LDD TICKS
    ADDD #1
    STD TICKS
    DEC WATCHDOG
    BNE TICK_RETURN
    JMP RESET
TICK_RETURN:
    RTI

;; Reads TICKS.
;; Out: A = B = its low byte, TICKS_HIGH = its high byte
READ_TICKS:
    LDD TICKS
    STAA TICKS_HIGH
    TBA
    RTS

;; Adds a code to KEY_BUFFER, unless it is full.
;; In: A = the code
PUT_KEY:
    PSHA
    LDD BUFFER_READ
    CBA
    BNE PUT_KEY_STORE
    LDAA BUFFER_HAS_KEYS
    CMPA #FALSE
    BEQ PUT_KEY_STORE
    PULA
    BRA PUT_KEY_DONE
PUT_KEY_STORE:
    PULA
    LDX #KEY_BUFFER
    ABX
    STAA $00,X
    INCB
    CMPB #BUFFER_SIZE
    BNE PUT_KEY_NO_WRAP
    CLRB
PUT_KEY_NO_WRAP:
    STAB BUFFER_WRITE
PUT_KEY_DONE:
    LDAA #TRUE
    STAA BUFFER_HAS_KEYS
    RTS

;; Takes the oldest code from KEY_BUFFER.
;; Out: A = the code, or NO_KEY when it is empty
;; Keeps: B
TAKE_KEY:
    PSHB
    LDAA BUFFER_HAS_KEYS
    CMPA #FALSE
    BNE TAKE_KEY_READ
    LDAA #NO_KEY
    BRA TAKE_KEY_DONE
TAKE_KEY_READ:
    LDX #KEY_BUFFER
    LDAB BUFFER_READ
    ABX
    LDAA $00,X
    INCB
    CMPB #BUFFER_SIZE
    BNE TAKE_KEY_NO_WRAP
    CLRB
TAKE_KEY_NO_WRAP:
    STAB BUFFER_READ
    CMPB BUFFER_WRITE
    BNE TAKE_KEY_DONE
    LDAB #FALSE
    STAB >BUFFER_HAS_KEYS
TAKE_KEY_DONE:
    PULB
    RTS

;; Writes INIT_TABLE's values to their addresses.
INITIALIZE:
    LDX #INIT_TABLE
INITIALIZE_NEXT:
    LDAA $00,X
    PSHX
    LDX $01,X
    STAA $00,X
    PULX
    INX
    INX
    INX
    CPX #INIT_TABLE_END
    BNE INITIALIZE_NEXT
    RTS

;; The values RESET starts with: each a byte and the address it goes to.
INIT_TABLE:
    .byte DEBOUNCE_IDLE_STATE ; idle
    .dbyt DEBOUNCE_STATE
    .repeat COLUMNS, Column
        .byte $FF ; no key down
        .dbyt KEY_IMAGE + Column
    .endrepeat
    .byte 0 ; port 1 (the rows) in
    .dbyt P1DDR
    .byte TRANSMIT_LINE ; port 2: the transmit line out
    .dbyt P2DDR
    .byte $FF ; port 3: columns 0-7 out
    .dbyt P3DDR
    .byte $FF ; port 4 out (columns 8-12, and bits 5-7)
    .dbyt P4DDR
    .byte CC0 ; the serial interface: NRZ, at E/16 (62,500 bits a second)
    .dbyt RMCR
    .byte RIE | RE | TE ; its receiver, transmitter and receive interrupt on
    .dbyt TRCS
    .byte EOCI ; the output compare interrupt on
    .dbyt TCSR
INIT_TABLE_END:

;; Scans the keyboard for ever: gets each code (GET_KEY) and puts it in OUTPUT_KEY for the master, or in
;; KEY_BUFFER while OUTPUT_KEY is full; HOME and the arrows go through COMBINE_KEYS first.
MAIN_LOOP:
    LDAA #WATCHDOG_TICKS
    STAA WATCHDOG
    LDAA HELD_KEY
    CLR HELD_KEY
    TSTA
    BNE QUEUE_KEY
    JSR GET_KEY
    JSR IS_COMBINING_KEY
    BCC COMBINE_KEYS
    CMPA #NO_KEY
    BEQ MAIN_LOOP_NO_KEY

;; Queues a code for the master: while OUTPUT_KEY is full the code goes to KEY_BUFFER; else OUTPUT_KEY takes the
;; oldest code in KEY_BUFFER, the code going in behind it, or the code itself when KEY_BUFFER is empty. PUT_KEY
;; drops a code when KEY_BUFFER is full.
;; In: A = the code
QUEUE_KEY:
    TAB
    LDAA KEY_READY
    BNE QUEUE_KEY_BUFFER
    JSR TAKE_KEY
    CMPA #NO_KEY
    BEQ QUEUE_KEY_DIRECT
    STAA OUTPUT_KEY
    TBA
    JSR PUT_KEY
    BRA QUEUE_KEY_READY
QUEUE_KEY_DIRECT:
    STAB OUTPUT_KEY
QUEUE_KEY_READY:
    LDAA #1
    STAA KEY_READY
    BRA QUEUE_KEY_DONE
QUEUE_KEY_BUFFER:
    TBA
    JSR PUT_KEY
QUEUE_KEY_DONE:
    BRA MAIN_LOOP_NEXT
MAIN_LOOP_NO_KEY:
    LDAA KEY_READY
    BNE MAIN_LOOP_NEXT
    JSR TAKE_KEY
    CMPA #NO_KEY
    BEQ MAIN_LOOP_NEXT
    STAA OUTPUT_KEY
    LDAA #1
    STAA KEY_READY
MAIN_LOOP_NEXT:
    BRA MAIN_LOOP

;; Waits for a second key after HOME or an arrow: HOME with an arrow gives HOME_ARROW_CODES' code, two arrows
;; at right angles a diagonal's (DIAGONAL_CODES). Otherwise the first key goes alone and the second follows.
;; In: A = the first key
COMBINE_KEYS:
    STAA FIRST_KEY
    LDX #COMBINE_TRIES
COMBINE_KEYS_WAIT:
    LDAA #WATCHDOG_TICKS
    STAA WATCHDOG
    PSHX
    JSR GET_KEY
    PULX
    CMPA #NO_KEY
    BNE COMBINE_KEYS_SECOND
    DEX
    BNE COMBINE_KEYS_WAIT
    BRA COMBINE_KEYS_ALONE
COMBINE_KEYS_SECOND:
    STAA HELD_KEY
    LDAB FIRST_KEY
    SBA
    BEQ COMBINE_KEYS_ALONE
    LDAA HELD_KEY
    BSR IS_COMBINING_KEY
    BCS COMBINE_KEYS_ALONE
    CMPB #HOME
    BEQ COMBINE_HOME_FIRST
    CMPA #HOME
    BNE COMBINE_ARROWS
    BRA COMBINE_HOME_ARROW
COMBINE_HOME_FIRST:
    TAB
COMBINE_HOME_ARROW:
    ANDB #DIRECTION
    LDX #HOME_ARROW_CODES
COMBINE_KEYS_LOOK_UP:
    ABX
    LDAA $00,X
    CLR FIRST_KEY
    CLR HELD_KEY
COMBINE_KEYS_QUEUE:
    BRA QUEUE_KEY
COMBINE_KEYS_ALONE:
    LDAA FIRST_KEY
    BRA COMBINE_KEYS_QUEUE
COMBINE_ARROWS:
    EORA FIRST_KEY
    ANDA #1
    BEQ COMBINE_KEYS_ALONE
    ANDB #DIRECTION
    LDAA HELD_KEY
    ANDA #DIRECTION
    ABA
    TAB
    CMPA #3
    BNE COMBINE_ARROWS_LOOK_UP
    LDAA FIRST_KEY
    CMPA #LEFT_ARROW
    BEQ COMBINE_ARROWS_LEFT
    LDAA HELD_KEY
    CMPA #LEFT_ARROW
    BNE COMBINE_ARROWS_LOOK_UP
COMBINE_ARROWS_LEFT:
    INCB
COMBINE_ARROWS_LOOK_UP:
    LDX #DIAGONAL_CODES
    BRA COMBINE_KEYS_LOOK_UP

;; The diagonals, by the sum of the two arrows' DIRECTION bits, plus one for the left and up arrows (whose sum, 3,
;; is the right and down arrows' too).
DIAGONAL_CODES:
    .byte NO_KEY, UP_RIGHT, NO_KEY, RIGHT_DOWN, LEFT_UP, DOWN_LEFT

;; Checks whether a code is HOME or an arrow.
;; In: A = the code
;; Out: carry = clear if it is
IS_COMBINING_KEY:
    LDX #COMBINING_KEYS
IS_COMBINING_KEY_NEXT:
    CMPA $00,X
    BEQ IS_COMBINING_KEY_FOUND
    INX
    CPX #HOME_ARROW_CODES
    BNE IS_COMBINING_KEY_NEXT
    SEC
    RTS
IS_COMBINING_KEY_FOUND:
    CLC
    RTS

;; HOME and the arrows.
COMBINING_KEYS:
    .byte HOME, UP_ARROW, RIGHT_ARROW, DOWN_ARROW, LEFT_ARROW

;; HOME with each arrow, by DIRECTION.
HOME_ARROW_CODES:
    .byte HOME_UP, HOME_UP + 1, HOME_UP + 2, HOME_UP + 3

;; Repeats the held key. A key that repeats (BACKSPACE, SHIFT with BACKSPACE, the characters from the
;; space to DEL, and UP_ARROW to HOME_UP) repeats REPEAT_DELAY_TICKS + REPEAT_TICKS + 2 ticks after DEBOUNCE takes
;; it, then every REPEAT_TICKS + 1, until a key changes.
;; In: A = DEBOUNCE's code, or NO_KEY
;; Out: A = the code, the repeated code when one is due, or NO_KEY
REPEAT_KEY:
    STAA KEY_WORK
    LDAA REPEAT_STATE
    DECA                            ; REPEAT_DELAYING
    BNE REPEAT_KEY_CHECK
    JSR READ_TICKS
    LDAA TICKS_HIGH
    PSHA
    PSHB
    SUBD REPEAT_START
    BLS REPEAT_KEY_WAITING
    LDAA #REPEAT_REPEATING
    STAA REPEAT_STATE
    PULB
    PULA
    ADDD #REPEAT_TICKS
    STD REPEAT_NEXT
    BRA REPEAT_KEY_CHECK
REPEAT_KEY_WAITING:
    PULB
    PULA
REPEAT_KEY_CHECK:
    LDAB KEY_DOWN
    CMPB #TRUE
    BNE STOP_REPEAT
    LDAA KEY_WORK
    INCA
    BEQ REPEAT_KEY_HELD
    DECA
    CMPA #BACKSPACE
    BEQ START_REPEAT
    CMPA #SHIFT_BACKSPACE
    BEQ START_REPEAT
    CMPA #UP_ARROW - 1
    BLS REPEAT_KEY_PRINTABLE
    CMPA #HOME_UP
    BLS START_REPEAT
REPEAT_KEY_PRINTABLE:
    CMPA #' ' - 1
    BLS STOP_REPEAT
    CMPA #DEL
    BHI STOP_REPEAT
    BRA START_REPEAT
REPEAT_KEY_HELD:
    LDAA REPEAT_STATE
    DECA
    DECA                            ; REPEAT_REPEATING
    BNE REPEAT_KEY_NONE
    JSR READ_TICKS
    LDAA TICKS_HIGH
    PSHA
    PSHB
    SUBD REPEAT_NEXT
    BLS REPEAT_KEY_NOT_DUE
    PULB
    PULA
    ADDD #REPEAT_TICKS
    STD REPEAT_NEXT
    LDAA REPEAT_CODE
    BRA REPEAT_KEY_DONE
REPEAT_KEY_NOT_DUE:
    PULB
    PULA
REPEAT_KEY_NONE:
    BRA REPEAT_KEY_NEW
START_REPEAT:
    JSR READ_TICKS
    LDAA TICKS_HIGH
    ADDD #REPEAT_DELAY_TICKS
    BCS REPEAT_KEY_NEW
    STD REPEAT_START
    LDAA #REPEAT_DELAYING
    STAA REPEAT_STATE
    LDAA KEY_WORK
    STAA REPEAT_CODE
    BRA REPEAT_KEY_DONE
STOP_REPEAT:
    LDAA #REPEAT_OFF
    STAA REPEAT_STATE
REPEAT_KEY_NEW:
    LDAA KEY_WORK
REPEAT_KEY_DONE:
    RTS

;; The serial interface's interrupt: while transmitting, runs NET_STATE's step for the next byte; else reads
;; the byte received and runs NET_STATE's step with it, which for a command must be addressed to KEYBOARD_ID.
NET_INTERRUPT:
    LDAA NET_TRANSMITTING
    BEQ NET_RECEIVE
    DECA
    BEQ NET_TRANSMIT
    LDAA #FALSE
    STAA NET_TRANSMITTING
    RTI
NET_RECEIVE:
    SEC
    LDAB TRCS
    LDAA RX
    ANDB #ORFE
    BEQ NET_RECEIVED
    LDAA #NET_COMMAND_STATE
    STAA NET_STATE
    BRA NET_LISTEN
NET_RECEIVED:
    LDAB NET_STATE
    BNE NET_RECEIVE_CHECK
    TAB
    ANDA #ADDRESS_BITS
    CMPA #KEYBOARD_ID
    BNE NET_NOT_ADDRESSED
    TBA
    SEC
    BRA NET_RECEIVE_CHECK
NET_NOT_ADDRESSED:
    CLC
NET_RECEIVE_CHECK:
    BCS NET_DISPATCH
NET_LISTEN:
    LDAB #RIE | RE | TE | WU
    STAB TRCS
    RTI
NET_TRANSMIT:
    LDAA TRCS
NET_DISPATCH:
    LDAB NET_STATE
    ASLB
    LDX #NET_STATES
    ABX
    LDX $00,X
    JMP $00,X

;; Each NET_STATE's step.
NET_STATES:
    .dbyt NET_COMMAND, NET_STATE_1, NET_STATE_2, NET_STATE_3, NET_STATE_4
    .dbyt NET_SEND_STATUS_BYTE, NET_SEND_STATUS_CHECKSUM, NET_STATUS_SENT
    .dbyt NET_SEND_LENGTH_HIGH, NET_SEND_LENGTH_LOW, NET_SEND_KEY, NET_SEND_KEY_CHECKSUM, NET_KEY_SENT

;; Runs a command: RESET restarts the keyboard, STATUS sends STATUS_MESSAGE, RECEIVE answers ACK if a code
;; is waiting (KEY_READY), CLR sends it, and the rest are refused.
;; In: A = the command
NET_COMMAND:
    CMPA #COMMAND_RESET | KEYBOARD_ID
    BNE NET_COMMAND_NOT_RESET
    LDX RESET_VECTOR
    JMP $00,X
NET_COMMAND_NOT_RESET:
    CMPA #COMMAND_13 | KEYBOARD_ID
    BEQ NET_COMMAND_13
    CMPA #COMMAND_SEND | KEYBOARD_ID
    BEQ NET_SEND_COMMAND
    CMPA #COMMAND_STATUS | KEYBOARD_ID
    BEQ NET_STATUS_COMMAND
    CMPA #COMMAND_RECEIVE | KEYBOARD_ID
    BNE NET_COMMAND_NOT_RECEIVE
    JMP NET_RECEIVE_COMMAND
NET_COMMAND_NOT_RECEIVE:
    CMPA #COMMAND_CLR | KEYBOARD_ID
    BNE NET_REFUSE
    JMP NET_CLR_COMMAND
NET_REFUSE:
    LDAA #RESPONSE_NACK | KEYBOARD_ID
    JSR SEND_BYTE
    BCS NET_REFUSE_DONE
    JSR DROP_ECHO
NET_REFUSE_DONE:
    RTI
NET_COMMAND_13:
    LDAA #RESPONSE_NACK | KEYBOARD_ID
    JSR SEND_BYTE
    BCS NET_COMMAND_13_DONE
    JSR DROP_ECHO
NET_COMMAND_13_DONE:
    RTI
NET_SEND_COMMAND:
    LDAA #RESPONSE_NACK | KEYBOARD_ID
    JSR SEND_BYTE
    BCS NET_SEND_COMMAND_DONE
    JSR DROP_ECHO
NET_SEND_COMMAND_DONE:
    RTI
NET_STATUS_COMMAND:
    LDAA #RE | TIE | TE | WU
    STAA TRCS
    LDX #STATUS_LENGTH
    STX NET_COUNT
    LDAA #NET_STATUS_STATE
    STAA NET_STATE
    LDAA #1
    STAA NET_TRANSMITTING
    LDAA #1
    STAA NET_INDEX
    LDAA STATUS_MESSAGE
    STAA TX
    CLR NET_CHECKSUM
    RTI

;; A step nothing selects.
NET_STATE_1:
    RTI

;; A step nothing selects.
NET_STATE_2:
    RTI

;; A step nothing selects.
NET_STATE_3:
    RTI

;; A step nothing selects.
NET_STATE_4:
    RTI

;; Sends STATUS_MESSAGE's next byte.
NET_SEND_STATUS_BYTE:
    LDX #STATUS_MESSAGE
    LDAB NET_INDEX
    ABX
    LDAA $00,X
    STAA TX
    EORA NET_CHECKSUM
    STAA NET_CHECKSUM
    INC NET_INDEX
    LDX NET_COUNT
    DEX
    STX NET_COUNT
    BNE NET_SEND_STATUS_BYTE_DONE
    LDAA #NET_STATUS_CHECKSUM_STATE
    STAA NET_STATE
NET_SEND_STATUS_BYTE_DONE:
    RTI

;; Sends its checksum and goes back to receiving.
NET_SEND_STATUS_CHECKSUM:
    LDAA NET_CHECKSUM
    STAA TX
    LDAA TRCS
    LDAA RX
    LDAA #RIE | RE | TE | WU
    STAA TRCS
    LDAA #FALSE
    STAA NET_TRANSMITTING
    LDAA #NET_STATUS_SENT_STATE
    STAA NET_STATE
    RTI

;; Drops the byte that follows, then waits for a command.
NET_STATUS_SENT:
    LDAB #NET_COMMAND_STATE
    STAB NET_STATE
    LDAA #RIE | RE | TE | WU
    STAA TRCS
    RTI

;; Answers RECEIVE: ACK if a code is waiting, else NACK.
NET_RECEIVE_COMMAND:
    LDAA KEY_READY
    BNE NET_RECEIVE_COMMAND_READY
    LDAA #RESPONSE_NACK | KEYBOARD_ID
    BRA NET_RECEIVE_COMMAND_ANSWER
NET_RECEIVE_COMMAND_READY:
    LDAA #RESPONSE_ACK | KEYBOARD_ID
NET_RECEIVE_COMMAND_ANSWER:
    JSR SEND_BYTE
    BCS NET_RECEIVE_COMMAND_DONE
    JSR DROP_ECHO
NET_RECEIVE_COMMAND_DONE:
    RTI

;; Answers CLR: starts sending OUTPUT_KEY, after RESPONSE_SEND.
NET_CLR_COMMAND:
    LDAA #RE | TIE | TE | WU
    STAA TRCS
    LDAA #NET_LENGTH_HIGH_STATE
    STAA NET_STATE
    LDAA #1
    STAA NET_TRANSMITTING
    LDAA #RESPONSE_SEND | KEYBOARD_ID
    STAA TX
    RTI

;; Sends the message's length, high byte first.
NET_SEND_LENGTH_HIGH:
    LDAA #>KEY_LENGTH
    STAA TX
    LDAA #NET_LENGTH_LOW_STATE
    STAA NET_STATE
    RTI

;; Sends its low byte.
NET_SEND_LENGTH_LOW:
    LDAA #<KEY_LENGTH
    STAA TX
    LDAA #NET_KEY_STATE
    STAA NET_STATE
    RTI

;; Sends the code.
NET_SEND_KEY:
    LDAA OUTPUT_KEY
    STAA NET_CHECKSUM
    STAA TX
    LDAA #NET_KEY_CHECKSUM_STATE
    STAA NET_STATE
    RTI

;; Sends its checksum, the code itself, and goes back to receiving.
NET_SEND_KEY_CHECKSUM:
    LDAA NET_CHECKSUM
    STAA TX
    LDAA TRCS
    LDAA RX
    LDAA #RIE | RE | TE | WU
    STAA TRCS
    LDAA #FALSE
    STAA NET_TRANSMITTING
    LDAA #NET_KEY_SENT_STATE
    STAA NET_STATE
    RTI

;; Takes the next byte: an ACK means the master has the code, which frees OUTPUT_KEY.
;; In: A = the byte
NET_KEY_SENT:
    CMPA #COMMAND_ACK | KEYBOARD_ID
    BNE NET_KEY_SENT_DONE
    CLR KEY_READY
NET_KEY_SENT_DONE:
    LDAB #NET_COMMAND_STATE
    STAB NET_STATE
    LDAA #RIE | RE | TE | WU
    STAA TRCS
    RTI

;; The status the keyboard gives (ADAMTRM 3.3i): the response, then its four bytes, which NET_CHECKSUM
;; follows.
STATUS_MESSAGE:
    .byte RESPONSE_STATUS | KEYBOARD_ID
    .byte $01, $00, $00, $00

;; Sends a byte once the transmitter is free, or gives up (NET_ABORT).
;; In: A = the byte
;; Out: carry = set if it gave up
;; Keeps: X
SEND_BYTE:
    PSHX
    LDX #SEND_TRIES
SEND_BYTE_WAIT:
    DEX
    BEQ SEND_BYTE_TIMEOUT
    LDAB TRCS
    ANDB #TDRE
    BEQ SEND_BYTE_WAIT
    STAA TX
    CLC
    BRA SEND_BYTE_DONE
SEND_BYTE_TIMEOUT:
    JSR NET_ABORT
    SEC
SEND_BYTE_DONE:
    PULX
    RTS

;; Waits for the byte sent to start going out (TDRE) and drops what the receiver holds, then waits for the
;; byte received after it and drops it: the data line is both the 6801's RxD and TxD (ADAMTRM), so it receives
;; what it sends. Gives up (NET_ABORT) if it takes too long.
;; Keeps: X
DROP_ECHO:
    PSHX
    LDX #ECHO_TRIES
DROP_ECHO_WAIT_SENT:
    DEX
    BEQ DROP_ECHO_TIMEOUT
    LDAB TRCS
    ANDB #TDRE
    BEQ DROP_ECHO_WAIT_SENT
    LDAB RX
DROP_ECHO_WAIT_BYTE:
    DEX
    BEQ DROP_ECHO_TIMEOUT
    LDAB TRCS
    BPL DROP_ECHO_WAIT_BYTE
    LDAB RX
    PULX
    RTS
DROP_ECHO_TIMEOUT:
    BSR NET_ABORT
    PULX
    RTS

;; Clears the serial interface's flags and goes back to waiting for a command.
NET_ABORT:
    LDAB TRCS
    LDAB RX
    LDAB #RIE | RE | TE | WU
    STAB TRCS
    LDAB #NET_COMMAND_STATE
    STAB NET_STATE
    RTS

    ; Not used.
    .res $FFEF - *, $FF

;; The interrupts the keyboard doesn't use.
IGNORE_INTERRUPT:
    RTI

;; The MC6801's interrupt vectors.
VECTORS:
    .dbyt NET_INTERRUPT             ; the serial interface (IRQ2)
    .dbyt IGNORE_INTERRUPT          ; timer overflow
    .dbyt TICK                      ; output compare
    .dbyt IGNORE_INTERRUPT          ; input capture
    .dbyt IGNORE_INTERRUPT          ; IRQ1
    .dbyt IGNORE_INTERRUPT          ; SWI
    .dbyt IGNORE_INTERRUPT          ; NMI
RESET_VECTOR:
    .dbyt RESET
