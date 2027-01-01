; rom: $F800-$FFFF sha256=d0a34bbf31a7c1c2e38cc94aaccee9b4afd703845a68a0c216c37943f40cca5a
; data: $FCA1-$FDD7
; data: $FE1E-$FE2D
; data: $FF1C-$FF20
; data: $FF64-$FFFF
;; The names of the Adam's printer 6801's firmware, $F800-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6801

;; Port 1's data direction register.
P1DDR = $00

;; Port 2's data direction register.
P2DDR = $01

;; Port 1's data: the motors' phases (MOTOR_PHASES).
P1DATA = $02

;; Port 2's data.
P2DATA = $03

;; Port 3's data direction register.
P3DDR = $04

;; Port 4's data direction register.
P4DDR = $05

;; Port 3's data: the motors' speed tuning, the wheel's in the high nibble and the carriage's in the low, each
;; inverted, a count of ticks added to each step: a clear bit adds 1, 2, 4 or 8.
P3DATA = $06

;; Port 4's data: the solenoids and the platen out, the switches in.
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

;; The top of the stack.
STACK_TOP = $BA

;; The next character MAIN_LOOP types.
TEXT_POINTER = $BB

;; The characters left to type.
TEXT_COUNT = $BD

;; The message being typed, copied from RECEIVE_BUFFER.
TEXT_BUFFER = $BE

;; The half lines the platen has to move.
LINES_TO_FEED = $CE

;; The platen's state (LEAVING_DETENT, FINDING_DETENT, BRAKING, STOPPING), 0 when it is still.
PLATEN_STATE = $CF

;; The ticks left in the platen's state; while it is driven, DRIVE_PLATEN's count.
PLATEN_TIMER = $D0

;; The ticks left before the platen is taken to be stuck.
PLATEN_TIMEOUT = $D1

;; The character whose place the wheel is turning to, 0 when it is there.
WHEEL_CHARACTER = $D3

;; The wheel's state (MOVING, BACKWARD, SETTLING).
WHEEL_STATE = $D4

;; The ticks to its next step.
WHEEL_TIMER = $D5

;; The steps it has made in this move.
WHEEL_STEPS_DONE = $D6

;; The wheel's place while it is still; the steps it has left while it moves.
WHEEL_PLACE = $D7

;; The ticks the hammer is to strike for, 0 once its release is over.
HAMMER_STRENGTH = $D8

;; The hammer's state (STRIKING, RELEASING, RIBBON_HELD, RIBBON_FREED, RIBBON_TURN).
HAMMER_STATE = $D9

;; The ticks left in it.
HAMMER_TIMER = $DA

;; The column the carriage is moving to, 0 when it is there.
CARRIAGE_TARGET = $DB

;; The carriage's state (MOVING, BACKWARD, SETTLING).
CARRIAGE_STATE = $DC

;; The ticks to its next step.
CARRIAGE_TIMER = $DD

;; The steps it has made in this move.
CARRIAGE_STEPS_DONE = $DE

;; The carriage's column while it is still; the steps it has left while it moves, two a column.
CARRIAGE_PLACE = $DF

;; SELF_TEST and REVERSED.
PRINTER_FLAGS = $E0

;; What port 1 drives: the wheel's and the carriage's phases.
MOTOR_PHASES = $E1

;; The phases after RESET homed the motors, which IDLE puts back after homing them again.
HOMED_PHASES = $E2

;; The column the next character goes in (FIRST_COLUMN to LAST_COLUMN + 1).
COLUMN = $E3

;; IDLE's count of ticks, which TICK takes down; also where the homing delays end (TIMER).
IDLE_TIMER = $E4

;; NET_INTERRUPT's state: NET_STATES' entry.
NET_STATE = $E6

;; The bytes of the message left to receive or send, high byte first.
NET_COUNT = $E7

;; Its low byte.
NET_COUNT_LOW = $E8

;; The XOR of the data received (into RECEIVE_BUFFER) or sent (STATUS_MESSAGE's bytes after its first).
NET_CHECKSUM = $E9

;; The next byte of the message.
NET_INDEX = $EA

;; 1 while the serial interface's interrupts are for transmitting.
NET_TRANSMITTING = $EB

;; The message received (BUFFER_SIZE bytes). Nothing checks the length: a longer one overwrites the
;; variables after it, among them RECEIVED, which its data can set before the message is all in, and its count.
RECEIVE_BUFFER = $EC

;; Nonzero while RECEIVE_BUFFER holds a message MAIN_LOOP hasn't taken.
RECEIVED = $FD

;; The high byte of its length.
RECEIVED_LENGTH = $FE

;; The last byte of RAM.
RAM_END = $FF

;; Its low byte: the characters MAIN_LOOP takes.
RECEIVED_COUNT = $FF

;; Power-on, reset and the RESET command: clears RAM, sets up the ports and the serial interface, whose receive
;; interrupt it leaves off when the self-test pin is low, homes the carriage and the wheel, feeds half a line and
;; starts TICK.
RESET = $F800

RESET_CLEAR_RAM = $F803

RESET_NORMAL = $F83C

RESET_START = $F848

;; Types for ever: the next character of TEXT_BUFFER, or else a message received, or else SELF_TEST_TEXT in the
;; self-test; with nothing to type, IDLE.
MAIN_LOOP = $F865

MAIN_LOOP_IDLE = $F881

;; Copies the message received to TEXT_BUFFER and frees RECEIVE_BUFFER. It copies RECEIVED_COUNT bytes, so
;; more than BUFFER_SIZE overwrite the variables after TEXT_BUFFER, from LINES_TO_FEED on.
TAKE_RECEIVED = $F884

TAKE_RECEIVED_NEXT = $F88B

;; Types or acts on the next character: a byte with bit 7 set does nothing.
NEXT_CHARACTER = $F8A5

CONTROL_CHARACTER = $F8B2

SKIP_CHARACTER = $F8D0

;; Shift-in: left and right back the usual way round.
SHIFT_IN = $F8D3

;; Shift-out: left and right turned round.
SHIFT_OUT = $F8DC

;; The space: moves a column on, left when REVERSED.
SPACE = $F8E4

;; Moves a column right, up to LAST_COLUMN + 1.
MOVE_RIGHT = $F8EA

;; Backspace: moves a column back, right when REVERSED.
BACKSPACE = $F8F5

;; Moves a column left, down to FIRST_COLUMN.
MOVE_LEFT = $F8FB

;; Carriage return: back to FIRST_COLUMN, and left and right back the usual way round, as shift-in.
CARRIAGE_RETURN = $F906

;; Line feed: two half lines, each once LINES_TO_FEED has room.
LINE_FEED = $F912

;; Vertical tab: half a line.
HALF_LINE_FEED = $F91B

;; Escape: types the space's place on the wheel.
ESCAPE = $F926

;; Types a character at COLUMN, unless it is past LAST_COLUMN: turns the wheel to it and moves the carriage,
;; waits for both and for the platen, strikes it with its strength, then moves on as the space does.
;; In: A = the character
TYPE_CHARACTER = $F928

TYPE_CHARACTER_WAIT_CARRIAGE = $F930

TYPE_CHARACTER_WAIT = $F939

TYPE_CHARACTER_WAIT_HAMMER = $F94C

;; Goes on to the next character.
CHARACTER_DONE = $F953

MAIN_LOOP_AGAIN = $F95B

;; With nothing to type, moves the carriage to COLUMN, then waits for a message. After IDLE_TIMER's 65,535
;; ticks (a little over 27 seconds) it sets port 1 high, and when a message comes homes the carriage and the
;; wheel again.
IDLE = $F95E

IDLE_WAIT = $F96C

IDLE_MOTORS_OFF = $F979

;; Homes the carriage: steps right while the margin switch is high, then left until it is high again, which is
;; FIRST_COLUMN.
HOME_CARRIAGE = $F990

HOME_CARRIAGE_BACK = $F99A

;; Steps the carriage left: turns the carriage's phases right.
STEP_CARRIAGE_LEFT = $F9A9

;; Steps the carriage right: turns the carriage's phases left.
STEP_CARRIAGE_RIGHT = $F9BF

;; Waits CARRIAGE_HOME_CYCLES.
CARRIAGE_HOME_DELAY = $F9D5

CARRIAGE_HOME_DELAY_WAIT = $F9DC

;; Homes the wheel: steps it forward while the home sensor is high, then until it is high again, which is
;; HOME_PLACE.
HOME_WHEEL = $F9E3

HOME_WHEEL_ON = $F9ED

;; Steps the wheel forward, a place on: turns the wheel's phases left.
STEP_WHEEL_FORWARD = $F9FC

;; Steps the wheel back: turns the wheel's phases right.
STEP_WHEEL_BACK = $FA12

;; Waits WHEEL_HOME_CYCLES.
WHEEL_HOME_DELAY = $FA28

WHEEL_HOME_DELAY_WAIT = $FA2F

;; The output compare interrupt, every TICK_CYCLES: takes IDLE_TIMER down and runs a step of the wheel, the
;; carriage, the hammer and the platen. It lets the serial interface's interrupt in while it runs.
TICK = $FA36

;; The wheel: starts a move to WHEEL_CHARACTER's place the shorter way round, steps it with a delay from
;; WHEEL_DELAYS that speeds up and slows down, then lets it settle and clears WHEEL_CHARACTER.
TICK_WHEEL = $FA4C

WHEEL_START_FORWARD = $FA63

WHEEL_START_BACK = $FA6D

WHEEL_START = $FA73

WHEEL_START_BACKWARD = $FA7E

WHEEL_START_STEPS = $FA83

WHEEL_IDLE = $FA8C

WHEEL_MOVING = $FA8E

WHEEL_STEP_BACK = $FAA0

WHEEL_STEPPED = $FAA3

WHEEL_RAMP = $FAB3

WHEEL_RAMP_DELAY = $FAB9

WHEEL_SETTLE = $FACE

WHEEL_DONE = $FAE4

;; The carriage: starts a move to CARRIAGE_TARGET, two steps a column, steps it with a delay from
;; CARRIAGE_DELAYS, then lets it settle and clears CARRIAGE_TARGET.
TICK_CARRIAGE = $FAEA

CARRIAGE_START_LEFT = $FB02

CARRIAGE_START_STEPS = $FB07

CARRIAGE_IDLE = $FB11

CARRIAGE_MOVING = $FB13

CARRIAGE_STEP_LEFT = $FB25

CARRIAGE_STEPPED = $FB28

CARRIAGE_RAMP = $FB38

CARRIAGE_RAMP_DELAY = $FB3E

CARRIAGE_SETTLE = $FB51

CARRIAGE_DONE = $FB61

;; The hammer: strikes for HAMMER_STRENGTH ticks, releases, clears HAMMER_STRENGTH and, after the first
;; strike and every second one after it, works the ribbon solenoid.
TICK_HAMMER = $FB67

HAMMER_BUSY = $FB83

HAMMER_RELEASE = $FB98

HAMMER_RELEASED = $FBAA

RIBBON_RELEASE = $FBC3

HAMMER_IDLE = $FBD5

;; The platen: for each half line in LINES_TO_FEED, drives it out of its detent and into the next, brakes it
;; and takes one off LINES_TO_FEED; stops the printer if it takes PLATEN_TIMEOUT_TICKS (PLATEN_STUCK).
TICK_PLATEN = $FBDB

PLATEN_BUSY = $FBEF

PLATEN_LEAVE_DETENT = $FC01

PLATEN_NEXT = $FC1F

PLATEN_FIND_DETENT = $FC21

PLATEN_BRAKING = $FC4B

PLATEN_STOPPED = $FC60

;; Turns the output compare interrupt on again and returns.
TICK_DONE = $FC6B

;; The platen didn't move: turns off the interrupts, the serial interface's receiver interrupt and the platen,
;; and stops for good.
PLATEN_STUCK = $FC71

PLATEN_STUCK_HALT = $FC84

;; Drives the platen DRIVE_ON_TICKS of each DRIVE_CYCLE ticks, counted in PLATEN_TIMER.
DRIVE_PLATEN = $FC86

DRIVE_PLATEN_ON = $FC98

;; What the self-test types: an escape (the space's place), each character from ! to _, a line feed, a backspace
;; and shift-out, then DEL down to ` going left, a carriage return and two line feeds.
SELF_TEST_TEXT = $FCA1

;; The carriage's delays, in ticks, by the steps it has gone or has to go, whichever is fewer (1-8).
CARRIAGE_DELAYS = $FD07

SELF_TEST_TEXT_END = $FD07

;; The wheel's delays, in ticks, the same way.
WHEEL_DELAYS = $FD0F

;; Each character's place on the wheel, from the space to DEL.
WHEEL_PLACES = $FD17

;; The ticks the hammer strikes each character for, from the space to DEL.
HAMMER_STRENGTHS = $FD77

;; The serial interface's interrupt: while transmitting, runs NET_STATE's step for the next byte; else reads
;; the byte received and runs NET_STATE's step with it. A byte with an overrun or framing error goes back to waiting
;; for a command, and a command for another device is ignored (wake-up mode).
NET_INTERRUPT = $FDD8

NET_RECEIVE = $FDE6

NET_RECEIVED = $FDF6

NET_NOT_ADDRESSED = $FE05

NET_RECEIVE_CHECK = $FE06

NET_LISTEN = $FE08

NET_TRANSMIT = $FE11

NET_DISPATCH = $FE13

;; Each NET_STATE's step.
NET_STATES = $FE1E

;; Runs a command: RESET restarts the printer, STATUS sends STATUS_MESSAGE, SEND receives a message, command
;; 13 answers whether RECEIVE_BUFFER is free, and the rest are refused.
;; In: A = the command
NET_COMMAND = $FE2E

NET_COMMAND_NOT_RESET = $FE37

NET_REFUSE_DONE = $FE4D

NET_COMMAND_13 = $FE50

NET_COMMAND_13_BUSY = $FE58

NET_COMMAND_13_ANSWER = $FE5A

NET_COMMAND_13_DONE = $FE62

NET_SEND_COMMAND = $FE65

NET_STATUS_COMMAND = $FE6C

;; Takes the high byte of the message's length.
NET_RECEIVE_LENGTH_HIGH = $FE8C

;; Takes its low byte.
NET_RECEIVE_LENGTH_LOW = $FE97

;; Takes a byte of the message into RECEIVE_BUFFER.
NET_RECEIVE_BYTE = $FEA7

NET_RECEIVE_BYTE_DONE = $FEC1

;; Takes the checksum: ACK and RECEIVED if it matches, else NACK.
NET_RECEIVE_CHECKSUM = $FEC3

NET_RECEIVE_CHECKSUM_BAD = $FECF

NET_RECEIVE_CHECKSUM_ANSWER = $FED1

NET_RECEIVE_CHECKSUM_DONE = $FEDD

;; Sends STATUS_MESSAGE's next byte.
NET_SEND_STATUS_BYTE = $FEDF

NET_SEND_STATUS_BYTE_DONE = $FEFB

;; Sends its checksum and goes back to receiving.
NET_SEND_STATUS_CHECKSUM = $FEFD

;; Drops the byte that follows, then waits for a command.
NET_STATUS_SENT = $FF13

NET_RETURN = $FF1B

;; The status the printer gives (ADAMTRM 3.3i): the response, then its four bytes, the largest message it
;; takes, low byte first (the order is the ROM's: ADAMTRM gives none), then 0 and 0; NET_CHECKSUM, of those four,
;; follows.
STATUS_MESSAGE = $FF1C

;; Sends a byte once the transmitter is free, or gives up (NET_ABORT).
;; In: A = the byte
;; Out: carry = set if it gave up
;; Keeps: X
SEND_BYTE = $FF21

SEND_BYTE_WAIT = $FF25

SEND_BYTE_TIMEOUT = $FF33

SEND_BYTE_DONE = $FF37

;; Waits for the byte sent to start going out (TDRE) and drops what the receiver holds, then waits for the
;; byte received after it and drops it: the data line is both the 6801's RxD and TxD (ADAMTRM), so it receives
;; what it sends. Gives up (NET_ABORT) if it takes too long.
;; Keeps: X
DROP_ECHO = $FF39

DROP_ECHO_WAIT_SENT = $FF3D

DROP_ECHO_WAIT_BYTE = $FF48

DROP_ECHO_TIMEOUT = $FF53

;; Clears the serial interface's flags and goes back to waiting for a command.
NET_ABORT = $FF57

;; The MC6801's interrupt vectors; those not used point to $FFFF.
VECTORS = $FFF0

RESET_VECTOR = $FFFE

