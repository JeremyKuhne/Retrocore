; rom: $F800-$FFFF sha256=679f1700d086ecd27c084b7615aef4c7d7b7062ff23cc0c2f9c4709f421732be
; data: $F834-$F843
; data: $FAF8-$FBD7
; data: $FBEC-$FC05
; data: $FCA3-$FCE1
; data: $FD96-$FD9B
; data: $FDAD-$FDB5
; data: $FE79-$FE92
; data: $FF9A-$FF9E
; data: $FFE2-$FFEE
; data: $FFF0-$FFFF
;; The names of the Adam's keyboard 6801's firmware, $F800-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6801

;; Port 1's data direction register.
P1DDR = $00

;; Port 2's data direction register.
P2DDR = $01

;; Port 1's data: the matrix's rows, low where a key in the selected column is down.
P1DATA = $02

;; Port 2's data.
P2DATA = $03

;; Port 3's data direction register: columns 0-7, one an output at a time.
P3DDR = $04

;; Port 4's data direction register: columns 8-12, one an output at a time.
P4DDR = $05

;; Port 3's data.
P3DATA = $06

;; Port 4's data.
P4DATA = $07

;; The timer's control and status register.
TCSR = $08

;; The free-running counter.
TIMER = $09

;; The output compare register.
OUTCMP = $0B

;; The serial interface's rate and mode control register.
RMCR = $10

;; The serial interface's transmit/receive control and status register.
TRCS = $11

;; The serial interface's receive data register.
RX = $12

;; The serial interface's transmit data register.
TX = $13

;; The first byte of RAM.
RAM_START = $80

;; A byte of MODIFIERS or KEY_IMAGE that UPDATE_MODIFIERS or UPDATE_IMAGE is changing.
BITS_WORK = $81

;; SCAN_MATRIX's column; the changed rows SPLIT_CHANGES takes; FIND_FIRST_ROW's row and bits; READ_KEY's rows.
SCAN_COLUMN = $82

;; REPEAT_KEY's key; READ_KEY's key, then its column; UPDATE_IMAGE's PRESSED bit; DEBOUNCE's READ_KEY answer.
KEY_WORK = $83

;; READ_KEY's row; UPDATE_MODIFIERS' event; UPDATE_IMAGE's column; GET_KEY's key.
ROW_WORK = $84

;; TRANSLATE_EVENT's event; UPDATE_MODIFIERS' flag that the key is a modifier (TRUE) or not (0); UPDATE_IMAGE's row.
EVENT_WORK = $85

;; COUNT_BITS' count of bits to go; READ_TICKS' copy of TICKS' high byte.
TICKS_HIGH = $86

;; COUNT_BITS' count.
BIT_COUNT = $87

;; The event TRANSLATE_EVENT translates.
EVENT = $88

;; Its key's number.
EVENT_KEY = $89

;; Its PRESSED bit.
EVENT_PRESSED = $8A

;; The modifier keys held (CONTROL_DOWN, SHIFT_DOWN, LOCK_DOWN) and LOCKED.
MODIFIERS = $8B

;; The image FIND_CHANGED_KEY compares (KEY_IMAGE).
SCAN_IMAGE = $8C

;; The rows that changed in the column SCAN_MATRIX found.
SCAN_CHANGES = $8E

;; That column.
SCAN_FOUND = $8F

;; The rows of that column whose keys went up: SPLIT_CHANGES' record, which PRESSED_ROWS ends.
RELEASED_ROWS = $90

;; The rows whose keys went down.
PRESSED_ROWS = $91

;; SPLIT_CHANGES' return address.
SPLIT_RETURN = $92

;; DEBOUNCE's answer.
DEBOUNCE_RESULT = $94

;; Cleared by DEBOUNCE and read by nothing.
DEBOUNCE_UNUSED = $95

;; DEBOUNCE's state (DEBOUNCE_IDLE_STATE, DEBOUNCE_WAIT_STATE or DEBOUNCE_CONFIRM_STATE).
DEBOUNCE_STATE = $96

;; The event DEBOUNCE is checking.
DEBOUNCE_EVENT = $97

;; The low byte of TICKS when DEBOUNCE checks it.
DEBOUNCE_TIME = $98

;; The rows each column last read, one byte a column (13): a bit clear for a key down.
KEY_IMAGE = $99

;; GET_KEY's flag that the event was a key going down (1).
GET_KEY_DOWN = $A6

;; UPDATE_MODIFIERS' flag that the modifier went down (TRUE).
MODIFIER_DOWN = $A7

;; TRUE when the last event was a key going down, other than a modifier.
KEY_DOWN = $A8

;; The first of two keys COMBINE_KEYS may combine.
FIRST_KEY = $A9

;; The key after it, which MAIN_LOOP takes next when it isn't combined; 0 for none, so a held $00 (CONTROL with 2)
;; is lost.
HELD_KEY = $AA

;; The ticks left before TICK restarts the keyboard.
WATCHDOG = $AB

;; REPEAT_KEY's state (REPEAT_OFF, REPEAT_DELAYING or REPEAT_REPEATING).
REPEAT_STATE = $AC

;; The code that repeats.
REPEAT_CODE = $AD

;; When REPEAT_DELAY_TICKS end (TICKS).
REPEAT_START = $AE

;; When it repeats next: the first tick after this.
REPEAT_NEXT = $B0

;; The ticks since RESET, counted by TICK.
TICKS = $B2

;; The codes waiting to be sent: a ring of BUFFER_SIZE bytes.
KEY_BUFFER = $B4

;; Where TAKE_KEY reads it next.
BUFFER_READ = $C8

;; Where PUT_KEY writes it next.
BUFFER_WRITE = $C9

;; TRUE when KEY_BUFFER holds a code.
BUFFER_HAS_KEYS = $CA

;; NET_INTERRUPT's state: NET_STATES' entry.
NET_STATE = $CB

;; The bytes of STATUS_MESSAGE left to send.
NET_COUNT = $CC

;; The checksum of the message being sent.
NET_CHECKSUM = $CE

;; The next byte of STATUS_MESSAGE to send.
NET_INDEX = $CF

;; 1 while the serial interface's interrupts are for transmitting.
NET_TRANSMITTING = $D0

;; The top of the stack.
STACK_TOP = $F7

;; Nonzero while OUTPUT_KEY holds a code to send.
KEY_READY = $F8

;; The code the next CLR sends.
OUTPUT_KEY = $F9

;; The last byte of RAM.
RAM_END = $FF

;; Power-on, reset and the RESET command: clears RAM, sets up the ports, the serial interface and the timer
;; (INITIALIZE), starts TICK and goes to MAIN_LOOP.
RESET = $F800

RESET_CLEAR_RAM = $F807

;; Gives an event's key's place in KEY_CODES, by the modifiers held (TABLE_OFFSETS).
;; In: A = the event, X = MODIFIERS
;; Out: A = the place, or NO_KEY for a key beyond the tables
KEY_TABLE_INDEX = $F81F

KEY_TABLE_INDEX_IN_TABLE = $F828

;; Where each combination of MODIFIERS' bits finds its table in KEY_CODES: CONTROL wins, then SHIFT or
;; LOCKED.
TABLE_OFFSETS = $F834

;; Reads the columns from the last down, until one differs from the image.
;; In: X = the image (KEY_IMAGE)
;; Out: A = the rows that changed in that column (0 for none), B = its rows with a key down (set bits),
;; SCAN_COLUMN = the column
SCAN_MATRIX = $F844

SCAN_MATRIX_NEXT = $F849

SCAN_MATRIX_DONE = $F85B

SCAN_MATRIX_RETURN = $F861

;; Turns an event into a key code: CONTROL, SHIFT and LOCK change MODIFIERS instead, and HOME gives HOME
;; whatever the modifiers. Sets KEY_DOWN for a key, not a modifier, that went down.
;; In: A = the event
;; Out: A = the code, NO_KEY for a modifier or a place with no key
TRANSLATE_EVENT = $F862

TRANSLATE_EVENT_MODIFIER = $F880

TRANSLATE_EVENT_KEY = $F88F

TRANSLATE_EVENT_HOME_CHECK = $F89C

TRANSLATE_EVENT_LOOK_UP = $F8A6

TRANSLATE_EVENT_DONE = $F8AE

;; Finds a key that changed: the first changed row of the last column that differs from the image, unless the
;; change is ambiguous (CHECK_ONE_KEY).
;; In: X = the image (KEY_IMAGE)
;; Out: A = the event, or NO_KEY for none
FIND_CHANGED_KEY = $F8AF

FIND_CHANGED_KEY_AMBIGUOUS = $F8E4

FIND_CHANGED_KEY_DONE = $F8E6

FIND_CHANGED_KEY_NONE = $F8E8

FIND_CHANGED_KEY_RETURN = $F8EA

;; Splits a column's changed rows into those whose keys went up and those whose keys went down.
;; In: A = the column, X = the image, SCAN_COLUMN = the changed rows, and on the stack under the return address the
;; record's address (RELEASED_ROWS), which it takes off
;; Out: RELEASED_ROWS = the rows that went up, PRESSED_ROWS = the rows that went down, when the record is those
SPLIT_CHANGES = $F8EB

;; Makes an event of a column and FIND_FIRST_ROW's row.
;; In: A = the column, SCAN_COLUMN = the row, with PRESSED for a key that went down
;; Out: A = the event
MAKE_EVENT = $F901

;; Finds an event's key's code in KEY_CODES.
;; In: A = the event, X = MODIFIERS
;; Out: A = the code, or NO_KEY
LOOK_UP_KEY = $F90E

LOOK_UP_KEY_NONE = $F920

LOOK_UP_KEY_DONE = $F922

;; Reads whether a key is down.
;; In: A = the key's number
;; Out: A = PRESSED if it is down, else 0
READ_KEY = $F923

READ_KEY_UP = $F949

READ_KEY_DONE = $F94A

;; Sets or clears a modifier's bit in MODIFIERS as it goes down or up; LOCK going down changes LOCKED.
;; In: A = the event, X = MODIFIERS
UPDATE_MODIFIERS = $F94B

UPDATE_MODIFIERS_CONTROL = $F96A

UPDATE_MODIFIERS_CONTROL_BIT = $F974

UPDATE_MODIFIERS_SHIFT = $F978

UPDATE_MODIFIERS_SHIFT_BIT = $F982

UPDATE_MODIFIERS_LOCK = $F986

UPDATE_MODIFIERS_LOCK_BIT = $F996

UPDATE_MODIFIERS_OTHER = $F99A

UPDATE_MODIFIERS_APPLY = $F99D

UPDATE_MODIFIERS_SET = $F9B8

UPDATE_MODIFIERS_STORE = $F9C3

UPDATE_MODIFIERS_DONE = $F9C6

;; Finds the first row, from row 0, whose key went up or down.
;; In: X = SPLIT_CHANGES' record (RELEASED_ROWS)
;; Out: A = SCAN_COLUMN = the row, with ROW_FOUND, and PRESSED for a key that went down; the record is rotated
FIND_FIRST_ROW = $F9C7

FIND_FIRST_ROW_NEXT = $F9CA

FIND_FIRST_ROW_RELEASED = $F9EC

FIND_FIRST_ROW_COUNT = $FA02

FIND_FIRST_ROW_CHECK = $FA0B

FIND_FIRST_ROW_DONE = $FA17

;; Checks that a column's change can only be one key: one row down in it, or no other column joined to it
;; through keys held down (read on ports 3 and 4).
;; In: A = the column's rows with a key down (set bits)
;; Out: A = 0 if so, else $FF
CHECK_ONE_KEY = $FA18

CHECK_ONE_KEY_DONE = $FA35

;; Counts the bits set in A.
;; In: A = the byte
;; Out: A = the count
COUNT_BITS = $FA36

COUNT_BITS_NEXT = $FA3E

COUNT_BITS_ZERO = $FA44

;; Records an event in the image: clears the key's bit for a key that went down, sets it for one that went up.
;; In: A = the event, X = the image (KEY_IMAGE)
UPDATE_IMAGE = $FA4C

UPDATE_IMAGE_RELEASED = $FA7F

UPDATE_IMAGE_DONE = $FA96

;; Takes a key's change once it has lasted DEBOUNCE_TICKS: finds a change, waits, then reads the key again and,
;; if it still differs, records it in KEY_IMAGE and translates it (TRANSLATE_EVENT). One step a call.
;; Out: A = the code, or NO_KEY
DEBOUNCE = $FA97

DEBOUNCE_IDLE = $FAAA

DEBOUNCE_IDLE_DONE = $FAC1

DEBOUNCE_WAIT = $FAC3

DEBOUNCE_WAIT_DONE = $FACF

DEBOUNCE_CONFIRM = $FAD1

DEBOUNCE_RESTART = $FAF1

DEBOUNCE_DONE = $FAF5

;; The codes of the keys with no modifier, by key number: each line a column, its rows 0-7.
KEY_CODES = $FAF8

;; The codes with SHIFT, or locked.
SHIFTED_KEY_CODES = $FB40

;; The codes with CONTROL.
CONTROL_KEY_CODES = $FB88

;; Each bit, from bit 0.
BIT_MASKS = $FBD0

;; Makes a column the one output, driven low, and reads the rows.
;; In: A = the column (0-12)
;; Out: A = the rows (P1DATA), a bit clear for a key down
;; Keeps: X
SELECT_COLUMN = $FBD8

;; The data direction bits of ports 3 and 4 that select each column.
COLUMN_LINES = $FBEC

;; Gets the next code from the keyboard: a key that went down, or a repeat (REPEAT_KEY).
;; Out: A = the code, or NO_KEY
GET_KEY = $FC06

GET_KEY_REPEAT = $FC13

GET_KEY_DONE = $FC24

;; The output compare interrupt, every TICK_CYCLES: counts TICKS and restarts the keyboard (RESET) when
;; neither MAIN_LOOP nor COMBINE_KEYS has set WATCHDOG for WATCHDOG_TICKS.
TICK = $FC27

TICK_RETURN = $FC3F

;; Reads TICKS.
;; Out: A = B = its low byte, TICKS_HIGH = its high byte
READ_TICKS = $FC40

;; Adds a code to KEY_BUFFER, unless it is full.
;; In: A = the code
PUT_KEY = $FC46

PUT_KEY_STORE = $FC55

PUT_KEY_NO_WRAP = $FC62

PUT_KEY_DONE = $FC64

;; Takes the oldest code from KEY_BUFFER.
;; Out: A = the code, or NO_KEY when it is empty
;; Keeps: B
TAKE_KEY = $FC69

TAKE_KEY_READ = $FC74

TAKE_KEY_NO_WRAP = $FC82

TAKE_KEY_DONE = $FC8D

;; Writes INIT_TABLE's values to their addresses.
INITIALIZE = $FC8F

INITIALIZE_NEXT = $FC92

;; The values RESET starts with: each a byte and the address it goes to.
INIT_TABLE = $FCA3

INIT_TABLE_END = $FCE2

;; Scans the keyboard for ever: gets each code (GET_KEY) and puts it in OUTPUT_KEY for the master, or in
;; KEY_BUFFER while OUTPUT_KEY is full; HOME and the arrows go through COMBINE_KEYS first.
MAIN_LOOP = $FCE2

;; Queues a code for the master: while OUTPUT_KEY is full the code goes to KEY_BUFFER; else OUTPUT_KEY takes the
;; oldest code in KEY_BUFFER, the code going in behind it, or the code itself when KEY_BUFFER is empty. PUT_KEY
;; drops a code when KEY_BUFFER is full.
;; In: A = the code
QUEUE_KEY = $FCFA

QUEUE_KEY_DIRECT = $FD0E

QUEUE_KEY_READY = $FD10

QUEUE_KEY_BUFFER = $FD16

QUEUE_KEY_DONE = $FD1A

MAIN_LOOP_NO_KEY = $FD1C

MAIN_LOOP_NEXT = $FD2D

;; Waits for a second key after HOME or an arrow: HOME with an arrow gives HOME_ARROW_CODES' code, two arrows
;; at right angles a diagonal's (DIAGONAL_CODES). Otherwise the first key goes alone and the second follows.
;; In: A = the first key
COMBINE_KEYS = $FD2F

COMBINE_KEYS_WAIT = $FD34

COMBINE_KEYS_SECOND = $FD46

COMBINE_HOME_FIRST = $FD5D

COMBINE_HOME_ARROW = $FD5E

COMBINE_KEYS_LOOK_UP = $FD63

COMBINE_KEYS_QUEUE = $FD6C

COMBINE_KEYS_ALONE = $FD6E

COMBINE_ARROWS = $FD72

COMBINE_ARROWS_LEFT = $FD90

COMBINE_ARROWS_LOOK_UP = $FD91

;; The diagonals, by the sum of the two arrows' DIRECTION bits, plus one for the left and up arrows (whose sum, 3,
;; is the right and down arrows' too).
DIAGONAL_CODES = $FD96

;; Checks whether a code is HOME or an arrow.
;; In: A = the code
;; Out: carry = clear if it is
IS_COMBINING_KEY = $FD9C

IS_COMBINING_KEY_NEXT = $FD9F

IS_COMBINING_KEY_FOUND = $FDAB

;; HOME and the arrows.
COMBINING_KEYS = $FDAD

;; HOME with each arrow, by DIRECTION.
HOME_ARROW_CODES = $FDB2

;; Repeats the held key. A key that repeats (BACKSPACE, SHIFT with BACKSPACE, the characters from the
;; space to DEL, and UP_ARROW to HOME_UP) repeats REPEAT_DELAY_TICKS + REPEAT_TICKS + 2 ticks after DEBOUNCE takes
;; it, then every REPEAT_TICKS + 1, until a key changes.
;; In: A = DEBOUNCE's code, or NO_KEY
;; Out: A = the code, the repeated code when one is due, or NO_KEY
REPEAT_KEY = $FDB6

REPEAT_KEY_WAITING = $FDD5

REPEAT_KEY_CHECK = $FDD7

REPEAT_KEY_PRINTABLE = $FDF3

REPEAT_KEY_HELD = $FDFD

REPEAT_KEY_NOT_DUE = $FE19

REPEAT_KEY_NONE = $FE1B

START_REPEAT = $FE1D

STOP_REPEAT = $FE33

REPEAT_KEY_NEW = $FE37

REPEAT_KEY_DONE = $FE39

;; The serial interface's interrupt: while transmitting, runs NET_STATE's step for the next byte; else reads
;; the byte received and runs NET_STATE's step with it, which for a command must be addressed to KEYBOARD_ID.
NET_INTERRUPT = $FE3A

NET_RECEIVE = $FE46

NET_RECEIVED = $FE55

NET_NOT_ADDRESSED = $FE64

NET_RECEIVE_CHECK = $FE65

NET_LISTEN = $FE67

NET_TRANSMIT = $FE6C

NET_DISPATCH = $FE6E

;; Each NET_STATE's step.
NET_STATES = $FE79

;; Runs a command: RESET restarts the keyboard, STATUS sends STATUS_MESSAGE, RECEIVE answers ACK if a code
;; is waiting (KEY_READY), CLR sends it, and the rest are refused.
;; In: A = the command
NET_COMMAND = $FE93

NET_COMMAND_NOT_RESET = $FE9C

NET_COMMAND_NOT_RECEIVE = $FEAF

NET_REFUSE = $FEB6

NET_REFUSE_DONE = $FEC0

NET_COMMAND_13 = $FEC1

NET_COMMAND_13_DONE = $FECB

NET_SEND_COMMAND = $FECC

NET_SEND_COMMAND_DONE = $FED6

NET_STATUS_COMMAND = $FED7

;; A step nothing selects.
NET_STATE_1 = $FEF5

;; A step nothing selects.
NET_STATE_2 = $FEF6

;; A step nothing selects.
NET_STATE_3 = $FEF7

;; A step nothing selects.
NET_STATE_4 = $FEF8

;; Sends STATUS_MESSAGE's next byte.
NET_SEND_STATUS_BYTE = $FEF9

NET_SEND_STATUS_BYTE_DONE = $FF15

;; Sends its checksum and goes back to receiving.
NET_SEND_STATUS_CHECKSUM = $FF16

;; Drops the byte that follows, then waits for a command.
NET_STATUS_SENT = $FF2B

;; Answers RECEIVE: ACK if a code is waiting, else NACK.
NET_RECEIVE_COMMAND = $FF34

NET_RECEIVE_COMMAND_READY = $FF3C

NET_RECEIVE_COMMAND_ANSWER = $FF3E

NET_RECEIVE_COMMAND_DONE = $FF46

;; Answers CLR: starts sending OUTPUT_KEY, after RESPONSE_SEND.
NET_CLR_COMMAND = $FF47

;; Sends the message's length, high byte first.
NET_SEND_LENGTH_HIGH = $FF58

;; Sends its low byte.
NET_SEND_LENGTH_LOW = $FF61

;; Sends the code.
NET_SEND_KEY = $FF6A

;; Sends its checksum, the code itself, and goes back to receiving.
NET_SEND_KEY_CHECKSUM = $FF75

;; Takes the next byte: an ACK means the master has the code, which frees OUTPUT_KEY.
;; In: A = the byte
NET_KEY_SENT = $FF8A

NET_KEY_SENT_DONE = $FF91

;; The status the keyboard gives (ADAMTRM 3.3i): the response, then its four bytes, which NET_CHECKSUM
;; follows.
STATUS_MESSAGE = $FF9A

;; Sends a byte once the transmitter is free, or gives up (NET_ABORT).
;; In: A = the byte
;; Out: carry = set if it gave up
;; Keeps: X
SEND_BYTE = $FF9F

SEND_BYTE_WAIT = $FFA3

SEND_BYTE_TIMEOUT = $FFB1

SEND_BYTE_DONE = $FFB5

;; Waits for the byte sent to start going out (TDRE) and drops what the receiver holds, then waits for the
;; byte received after it and drops it: the data line is both the 6801's RxD and TxD (ADAMTRM), so it receives
;; what it sends. Gives up (NET_ABORT) if it takes too long.
;; Keeps: X
DROP_ECHO = $FFB7

DROP_ECHO_WAIT_SENT = $FFBB

DROP_ECHO_WAIT_BYTE = $FFC6

DROP_ECHO_TIMEOUT = $FFD1

;; Clears the serial interface's flags and goes back to waiting for a command.
NET_ABORT = $FFD5

;; The interrupts the keyboard doesn't use.
IGNORE_INTERRUPT = $FFEF

;; The MC6801's interrupt vectors.
VECTORS = $FFF0

RESET_VECTOR = $FFFE

