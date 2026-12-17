;; COLECO ADAM PRINTER FIRMWARE ($F800-$FFFF)
;;
;; The program of the printer's 6801 (printer.u2), an MC6801 in its single chip mode with its own 2K of ROM and 128
;; bytes of RAM, running at 1 MHz (ADAMTRM). It is ADAMnet device 2 (PRINTER_ID): NET_INTERRUPT takes the master's
;; messages of up to BUFFER_SIZE characters (ADAMTRM's 16-character buffer) into RECEIVE_BUFFER, and MAIN_LOOP types
;; them, acting on the control codes ADAMTRM lists: carriage return, line feed, backspace, escape, shift-out, which
;; turns the left and right directions round, and shift-in, and also the space and vertical tab.
;;
;; The printer's motors and solenoids (ADAMTRM: the daisy wheel motor, the carriage motor, the platen advance, the
;; print solenoid and the ribbon solenoid) are run by TICK, the output compare interrupt: MAIN_LOOP asks for a move
;; and TICK runs each part's steps, so the wheel, the carriage and the platen move at once (ADAMTRM). Port 1 drives
;; the two stepper motors, the wheel's phases in its high nibble and the carriage's in its low; port 4's low bits
;; drive the hammer, the ribbon, the platen's drive and its brake, active low, and its high bits read the margin
;; switch, the platen's detent, the wheel's home sensor and the self-test pin. Which line is which is worked out from
;; what the firmware does with each, as the names say. Port 3's inputs tune the motors' speeds. With the self-test
;; pin low at reset, the printer types SELF_TEST_TEXT over and over.
;;
;; Coleco documented none of the firmware's names, so they are the SDK's own, after what each routine does; the
;; MC6801's registers and their bits have MC6801RM's names. TICK runs every TICK_CYCLES E cycles and a few
;; more, a little over 417 microseconds.
;;
;; Maintained by hand. ColecoRomSourceTests check that it assembles byte-identically to the ROM.

.cpu M6801

; The MC6801's registers (MC6801RM figure 2-17), by the names its listings use; P2DATA, which they don't use,
; follows P2DDR.
;; Port 1's data direction register.
P1DDR = $0000
;; Port 2's data direction register.
P2DDR = $0001
;; Port 1's data: the motors' phases (MOTOR_PHASES).
P1DATA = $0002
;; Port 2's data.
P2DATA = $0003
;; Port 3's data direction register.
P3DDR = $0004
;; Port 4's data direction register.
P4DDR = $0005
;; Port 3's data: the motors' speed tuning, the wheel's in the high nibble and the carriage's in the low, each
;; inverted, a count of ticks added to each step: a clear bit adds 1, 2, 4 or 8.
P3DATA = $0006
;; Port 4's data: the solenoids and the platen out, the switches in.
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

; Port 4's lines. The low four are outputs, each active low.
;; The hammer, the print solenoid.
HAMMER = $01
;; The ribbon solenoid.
RIBBON = $02
;; The platen's drive.
PLATEN_DRIVE = $04
;; The platen's brake.
PLATEN_BRAKE = $08
;; High while the carriage is at the margin.
MARGIN_SWITCH = $10
;; High while the platen is in a detent.
DETENT = $20
;; High while the wheel is at its home.
WHEEL_HOME = $40
;; Low at reset for the self-test.
SELF_TEST_PIN = $80

; The motors, on port 1.
;; The wheel's phases.
WHEEL_PHASES = $F0
;; The carriage's phases.
CARRIAGE_PHASES = $0F
;; The phases RESET starts with.
START_PHASES = $CC
;; The carriage's speed tuning in P3DATA, inverted.
CARRIAGE_TUNING = $0F

; ADAMnet's messages (ADAMTRM 3.3): the type in the high nibble, the device's address in the low.
;; The printer's address. ADAMTRM's listings name it PRINTER_ID.
PRINTER_ID = 2
;; The bits of a message's first byte that hold the address.
ADDRESS_BITS = $0F
;; The command that resets a device.
COMMAND_RESET = $00
;; The command that asks for a device's status.
COMMAND_STATUS = $10
;; The command that sends a device data.
COMMAND_SEND = $60
;; Type 13, which the master's firmware sends but ADAMTRM doesn't list: the printer answers ACK while
;; RECEIVE_BUFFER is free, else NACK.
COMMAND_13 = $D0
;; The response that gives a device's status.
RESPONSE_STATUS = $80
;; The response that acknowledges a command.
RESPONSE_ACK = $90
;; The response that refuses a command.
RESPONSE_NACK = $C0
;; The bytes of STATUS_MESSAGE after its first.
STATUS_LENGTH = 4
;; How long SEND_BYTE waits for the transmitter, in passes of its loop.
SEND_TRIES = $16
;; How long DROP_ECHO waits, in passes of its loops: one limit for both of its steps.
ECHO_TRIES = $22

; NET_STATE's values: the entries of NET_STATES.
;; Waiting for a command.
NET_COMMAND_STATE = 0
;; Receiving the high byte of a SEND's length.
NET_LENGTH_HIGH_STATE = 1
;; Its low byte.
NET_LENGTH_LOW_STATE = 2
;; Its data.
NET_DATA_STATE = 3
;; Its checksum.
NET_CHECKSUM_STATE = 4
;; Sending STATUS_MESSAGE's bytes.
NET_STATUS_STATE = 5
;; Sending its checksum.
NET_STATUS_CHECKSUM_STATE = 6
;; Waiting for the byte after it.
NET_STATUS_SENT_STATE = 7

; Memory.
;; The first byte of RAM.
RAM_START = $0080
;; The last byte of RAM.
RAM_END = $00FF
;; The top of the stack.
STACK_TOP = $00BA
;; The characters a message may hold.
BUFFER_SIZE = 16

; Control codes.
;; Backspace.
BS = $08
;; Line feed: a line, two half lines.
LF = $0A
;; Vertical tab: half a line.
VT = $0B
;; Carriage return.
CR = $0D
;; Shift-out: turns left and right round.
SO = $0E
;; Shift-in: turns them back.
SI = $0F
;; Escape: types the space's place on the wheel.
ESC = $1B

; The page.
;; The first column.
FIRST_COLUMN = 1
;; The last column typed in; COLUMN can go one further.
LAST_COLUMN = 80

; PRINTER_FLAGS' bits.
;; Typing SELF_TEST_TEXT.
SELF_TEST = $80
;; Left and right turned round (shift-out).
REVERSED = $40

; WHEEL_STATE's and CARRIAGE_STATE's bits.
;; Moving.
MOVING = $80
;; Moving backward (the wheel) or left (the carriage).
BACKWARD = $40
;; There, waiting for it to settle.
SETTLING = $20

; HAMMER_STATE's bits.
;; The hammer on, for HAMMER_STRENGTH ticks.
STRIKING = $80
;; The hammer off, for RELEASE_TICKS.
RELEASING = $40
;; The ribbon solenoid on, for RIBBON_TICKS.
RIBBON_HELD = $20
;; The ribbon solenoid off, for RIBBON_FREE_TICKS.
RIBBON_FREED = $10
;; Changed by each strike: the ribbon solenoid works after the first and every second one after it.
RIBBON_TURN = $01

; PLATEN_STATE's bits.
;; Driving the platen out of its detent.
LEAVING_DETENT = $80
;; Driving it to the next.
FINDING_DETENT = $40
;; Braking it.
BRAKING = $20
;; Brake and drive off, a tick before the next.
STOPPING = $10

; Time, in ticks of TICK, except the homing delays.
;; The E cycles from TICK's read of the counter to its next interrupt; a tick adds the time from match to read.
TICK_CYCLES = $01A1
;; The E cycles between the carriage's steps while it is homed: about 30 ms.
CARRIAGE_HOME_CYCLES = $73A7
;; The E cycles between the wheel's steps while it is homed: about 15 ms.
WHEEL_HOME_CYCLES = $3AA4
;; The wheel's places.
PLACES = 96
;; The wheel's place at its home.
HOME_PLACE = 5
;; The steps over which the motors speed up and slow down (CARRIAGE_DELAYS, WHEEL_DELAYS).
RAMP_STEPS = 8
;; The ticks the wheel settles after a move.
WHEEL_SETTLE_TICKS = $A5
;; The ticks the carriage settles after a move.
CARRIAGE_SETTLE_TICKS = $64
;; The ticks the hammer is off before the ribbon solenoid works.
RELEASE_TICKS = 5
;; The ticks the ribbon solenoid is on.
RIBBON_TICKS = $1B
;; The ticks it is off after.
RIBBON_FREE_TICKS = $0A
;; The ticks the platen may take to leave or find a detent before the printer stops (PLATEN_STUCK): 2 seconds.
PLATEN_TIMEOUT_TICKS = $12C0
;; The ticks the brake holds the platen.
BRAKE_TICKS = $7D
;; DRIVE_PLATEN's cycle, in ticks.
DRIVE_CYCLE = 8
;; The ticks of each cycle the drive is on.
DRIVE_ON_TICKS = 6

; Flags.
;; False.
FALSE = 0

; Variables.
;; The next character MAIN_LOOP types.
TEXT_POINTER = $00BB
;; The characters left to type.
TEXT_COUNT = $00BD
;; The message being typed, copied from RECEIVE_BUFFER.
TEXT_BUFFER = $00BE
;; The half lines the platen has to move.
LINES_TO_FEED = $00CE
;; The platen's state (LEAVING_DETENT, FINDING_DETENT, BRAKING, STOPPING), 0 when it is still.
PLATEN_STATE = $00CF
;; The ticks left in the platen's state; while it is driven, DRIVE_PLATEN's count.
PLATEN_TIMER = $00D0
;; The ticks left before the platen is taken to be stuck.
PLATEN_TIMEOUT = $00D1
;; The character whose place the wheel is turning to, 0 when it is there.
WHEEL_CHARACTER = $00D3
;; The wheel's state (MOVING, BACKWARD, SETTLING).
WHEEL_STATE = $00D4
;; The ticks to its next step.
WHEEL_TIMER = $00D5
;; The steps it has made in this move.
WHEEL_STEPS_DONE = $00D6
;; The wheel's place while it is still; the steps it has left while it moves.
WHEEL_PLACE = $00D7
;; The ticks the hammer is to strike for, 0 once its release is over.
HAMMER_STRENGTH = $00D8
;; The hammer's state (STRIKING, RELEASING, RIBBON_HELD, RIBBON_FREED, RIBBON_TURN).
HAMMER_STATE = $00D9
;; The ticks left in it.
HAMMER_TIMER = $00DA
;; The column the carriage is moving to, 0 when it is there.
CARRIAGE_TARGET = $00DB
;; The carriage's state (MOVING, BACKWARD, SETTLING).
CARRIAGE_STATE = $00DC
;; The ticks to its next step.
CARRIAGE_TIMER = $00DD
;; The steps it has made in this move.
CARRIAGE_STEPS_DONE = $00DE
;; The carriage's column while it is still; the steps it has left while it moves, two a column.
CARRIAGE_PLACE = $00DF
;; SELF_TEST and REVERSED.
PRINTER_FLAGS = $00E0
;; What port 1 drives: the wheel's and the carriage's phases.
MOTOR_PHASES = $00E1
;; The phases after RESET homed the motors, which IDLE puts back after homing them again.
HOMED_PHASES = $00E2
;; The column the next character goes in (FIRST_COLUMN to LAST_COLUMN + 1).
COLUMN = $00E3
;; IDLE's count of ticks, which TICK takes down; also where the homing delays end (TIMER).
IDLE_TIMER = $00E4
;; NET_INTERRUPT's state: NET_STATES' entry.
NET_STATE = $00E6
;; The bytes of the message left to receive or send, high byte first.
NET_COUNT = $00E7
;; Its low byte.
NET_COUNT_LOW = $00E8
;; The XOR of the data received (into RECEIVE_BUFFER) or sent (STATUS_MESSAGE's bytes after its first).
NET_CHECKSUM = $00E9
;; The next byte of the message.
NET_INDEX = $00EA
;; 1 while the serial interface's interrupts are for transmitting.
NET_TRANSMITTING = $00EB
;; The message received (BUFFER_SIZE bytes). Nothing checks the length: a longer one overwrites the
;; variables after it, among them RECEIVED, which its data can set before the message is all in, and its count.
RECEIVE_BUFFER = $00EC
;; Nonzero while RECEIVE_BUFFER holds a message MAIN_LOOP hasn't taken.
RECEIVED = $00FD
;; The high byte of its length.
RECEIVED_LENGTH = $00FE
;; Its low byte: the characters MAIN_LOOP takes.
RECEIVED_COUNT = $00FF

.org $F800

;; Power-on, reset and the RESET command: clears RAM, sets up the ports and the serial interface, whose receive
;; interrupt it leaves off when the self-test pin is low, homes the carriage and the wheel, feeds half a line and
;; starts TICK.
RESET:
    LDX #RAM_START
RESET_CLEAR_RAM:
    CLR $00,X
    INX
    CPX #RAM_END + 1
    BNE RESET_CLEAR_RAM
    LDS #STACK_TOP
    LDAA #START_PHASES
    STAA MOTOR_PHASES
    STAA P1DATA
    LDAA #$FF                       ; port 1 out: the motors
    STAA P1DDR
    LDAA #HAMMER | RIBBON | PLATEN_DRIVE | PLATEN_BRAKE
    STAA P4DATA
    LDAA #HAMMER | RIBBON | PLATEN_DRIVE | PLATEN_BRAKE
    STAA P4DDR
    LDAA #TRANSMIT_LINE
    STAA P2DDR
    LDAA P4DATA
    BITA #SELF_TEST_PIN
    BNE RESET_NORMAL
    LDAA #SELF_TEST
    STAA PRINTER_FLAGS
    LDAA #CC0
    STAA RMCR
    LDAA #RE | TE
    STAA TRCS
    LDAA #0
    STAA TCSR
    BRA RESET_START
RESET_NORMAL:
    LDAA #CC0
    STAA RMCR
    LDAA #RIE | RE | TE
    STAA TRCS
    LDAA #0
    STAA TCSR
RESET_START:
    CLI
    JSR HOME_CARRIAGE
    LDAA #FIRST_COLUMN
    STAA COLUMN
    JSR HOME_WHEEL
    LDAA MOTOR_PHASES
    STAA HOMED_PHASES
    INC LINES_TO_FEED
    LDD TIMER
    ADDD #TICK_CYCLES
    STD OUTCMP
    LDAA #EOCI
    STAA TCSR

;; Types for ever: the next character of TEXT_BUFFER, or else a message received, or else SELF_TEST_TEXT in the
;; self-test; with nothing to type, IDLE.
MAIN_LOOP:
    TST TEXT_COUNT
    BNE NEXT_CHARACTER
    TST RECEIVED
    BNE TAKE_RECEIVED
    LDAA PRINTER_FLAGS
    BITA #SELF_TEST
    BEQ MAIN_LOOP_IDLE
    LDX #SELF_TEST_TEXT
    STX TEXT_POINTER
    LDAA #SELF_TEST_TEXT_END - SELF_TEST_TEXT
    STAA TEXT_COUNT
    JMP NEXT_CHARACTER
MAIN_LOOP_IDLE:
    JMP IDLE

;; Copies the message received to TEXT_BUFFER and frees RECEIVE_BUFFER. It copies RECEIVED_COUNT bytes, so
;; more than BUFFER_SIZE overwrite the variables after TEXT_BUFFER, from LINES_TO_FEED on.
TAKE_RECEIVED:
    LDAB >RECEIVED_COUNT
    STAB TEXT_COUNT
    LDAB #0
TAKE_RECEIVED_NEXT:
    LDX #RECEIVE_BUFFER
    ABX
    LDAA $00,X
    LDX #TEXT_BUFFER
    ABX
    STAA $00,X
    INCB
    DEC RECEIVED_COUNT
    BNE TAKE_RECEIVED_NEXT
    LDX #TEXT_BUFFER
    STX TEXT_POINTER
    CLR RECEIVED

;; Types or acts on the next character: a byte with bit 7 set does nothing.
NEXT_CHARACTER:
    LDX TEXT_POINTER
    LDAA $00,X
    BMI SKIP_CHARACTER
    CMPA #' '
    BLS CONTROL_CHARACTER
    JMP TYPE_CHARACTER
CONTROL_CHARACTER:
    BEQ SPACE
    CMPA #CR
    BEQ CARRIAGE_RETURN
    CMPA #LF
    BEQ LINE_FEED
    CMPA #BS
    BEQ BACKSPACE
    CMPA #ESC
    BEQ ESCAPE
    CMPA #SO
    BEQ SHIFT_OUT
    CMPA #VT
    BEQ HALF_LINE_FEED
    CMPA #SI
    BEQ SHIFT_IN
SKIP_CHARACTER:
    JMP CHARACTER_DONE

;; Shift-in: left and right back the usual way round.
SHIFT_IN:
    LDAA PRINTER_FLAGS
    ANDA #<~REVERSED
    STAA PRINTER_FLAGS
    JMP CHARACTER_DONE

;; Shift-out: left and right turned round.
SHIFT_OUT:
    LDAA PRINTER_FLAGS
    ORAA #REVERSED
    STAA PRINTER_FLAGS
    BRA CHARACTER_DONE

;; The space: moves a column on, left when REVERSED.
SPACE:
    LDAA PRINTER_FLAGS
    BITA #REVERSED
    BNE MOVE_LEFT

;; Moves a column right, up to LAST_COLUMN + 1.
MOVE_RIGHT:
    LDAA COLUMN
    CMPA #LAST_COLUMN
    BHI CHARACTER_DONE
    INC COLUMN
    BRA CHARACTER_DONE

;; Backspace: moves a column back, right when REVERSED.
BACKSPACE:
    LDAA PRINTER_FLAGS
    BITA #REVERSED
    BNE MOVE_RIGHT

;; Moves a column left, down to FIRST_COLUMN.
MOVE_LEFT:
    LDAA COLUMN
    CMPA #FIRST_COLUMN
    BLS CHARACTER_DONE
    DEC COLUMN
    BRA CHARACTER_DONE

;; Carriage return: back to FIRST_COLUMN, and left and right back the usual way round, as shift-in.
CARRIAGE_RETURN:
    LDAA PRINTER_FLAGS
    ANDA #<~REVERSED
    STAA PRINTER_FLAGS
    LDAA #FIRST_COLUMN
    STAA COLUMN
    BRA CHARACTER_DONE

;; Line feed: two half lines, each once LINES_TO_FEED has room.
LINE_FEED:
    LDAA LINES_TO_FEED
    CMPA #$FF
    BEQ LINE_FEED
    INC LINES_TO_FEED

;; Vertical tab: half a line.
HALF_LINE_FEED:
    LDAA LINES_TO_FEED
    CMPA #$FF
    BEQ HALF_LINE_FEED
    INC LINES_TO_FEED
    BRA CHARACTER_DONE

;; Escape: types the space's place on the wheel.
ESCAPE:
    LDAA #' '

;; Types a character at COLUMN, unless it is past LAST_COLUMN: turns the wheel to it and moves the carriage,
;; waits for both and for the platen, strikes it with its strength, then moves on as the space does.
;; In: A = the character
TYPE_CHARACTER:
    LDAB COLUMN
    CMPB #LAST_COLUMN
    BHI CHARACTER_DONE
    STAA WHEEL_CHARACTER
TYPE_CHARACTER_WAIT_CARRIAGE:
    TST CARRIAGE_TARGET
    BNE TYPE_CHARACTER_WAIT_CARRIAGE
    LDAB COLUMN
    STAB CARRIAGE_TARGET
TYPE_CHARACTER_WAIT:
    LDAB WHEEL_CHARACTER
    ORAB CARRIAGE_TARGET
    ORAB LINES_TO_FEED
    BNE TYPE_CHARACTER_WAIT
    LDX #HAMMER_STRENGTHS
    TAB
    SUBB #' '
    ABX
    LDAA $00,X
    STAA HAMMER_STRENGTH
TYPE_CHARACTER_WAIT_HAMMER:
    TST HAMMER_STRENGTH
    BNE TYPE_CHARACTER_WAIT_HAMMER
    BRA SPACE

;; Goes on to the next character.
CHARACTER_DONE:
    LDX TEXT_POINTER
    INX
    STX TEXT_POINTER
    DEC TEXT_COUNT
MAIN_LOOP_AGAIN:
    JMP MAIN_LOOP

;; With nothing to type, moves the carriage to COLUMN, then waits for a message. After IDLE_TIMER's 65,535
;; ticks (a little over 27 seconds) it sets port 1 high, and when a message comes homes the carriage and the
;; wheel again.
IDLE:
    TST CARRIAGE_TARGET
    BNE MAIN_LOOP_AGAIN
    LDAA COLUMN
    STAA CARRIAGE_TARGET
    LDD #$FFFF
    STD IDLE_TIMER
IDLE_WAIT:
    TST RECEIVED
    BNE MAIN_LOOP_AGAIN
    LDD IDLE_TIMER
    BNE IDLE_WAIT
    LDAA #$FF
    STAA P1DATA
IDLE_MOTORS_OFF:
    TST RECEIVED
    BEQ IDLE_MOTORS_OFF
    LDAA MOTOR_PHASES
    STAA P1DATA
    JSR HOME_CARRIAGE
    JSR HOME_WHEEL
    LDAA HOMED_PHASES
    STAA MOTOR_PHASES
    STAA P1DATA
    BRA MAIN_LOOP_AGAIN

;; Homes the carriage: steps right while the margin switch is high, then left until it is high again, which is
;; FIRST_COLUMN.
HOME_CARRIAGE:
    BSR STEP_CARRIAGE_RIGHT
    BSR CARRIAGE_HOME_DELAY
    LDAA P4DATA
    BITA #MARGIN_SWITCH
    BNE HOME_CARRIAGE
HOME_CARRIAGE_BACK:
    BSR STEP_CARRIAGE_LEFT
    BSR CARRIAGE_HOME_DELAY
    LDAA P4DATA
    BITA #MARGIN_SWITCH
    BEQ HOME_CARRIAGE_BACK
    LDAA #FIRST_COLUMN
    STAA CARRIAGE_PLACE
    RTS

;; Steps the carriage left: turns the carriage's phases right.
STEP_CARRIAGE_LEFT:
    LDAA MOTOR_PHASES
    TAB
    LSRA
    ASLB
    ASLB
    ASLB
    ANDA #$07
    ANDB #$08
    ABA
    LDAB MOTOR_PHASES
    ANDB #WHEEL_PHASES
    ABA
    STAA MOTOR_PHASES
    STAA P1DATA
    RTS

;; Steps the carriage right: turns the carriage's phases left.
STEP_CARRIAGE_RIGHT:
    LDAA MOTOR_PHASES
    TAB
    ASLA
    LSRB
    LSRB
    LSRB
    ANDA #$0E
    ANDB #$01
    ABA
    LDAB MOTOR_PHASES
    ANDB #WHEEL_PHASES
    ABA
    STAA MOTOR_PHASES
    STAA P1DATA
    RTS

;; Waits CARRIAGE_HOME_CYCLES.
CARRIAGE_HOME_DELAY:
    LDD TIMER
    ADDD #CARRIAGE_HOME_CYCLES
    STD IDLE_TIMER
CARRIAGE_HOME_DELAY_WAIT:
    LDD TIMER
    SUBD IDLE_TIMER
    BMI CARRIAGE_HOME_DELAY_WAIT
    RTS

;; Homes the wheel: steps it forward while the home sensor is high, then until it is high again, which is
;; HOME_PLACE.
HOME_WHEEL:
    BSR STEP_WHEEL_FORWARD
    BSR WHEEL_HOME_DELAY
    LDAA P4DATA
    BITA #WHEEL_HOME
    BNE HOME_WHEEL
HOME_WHEEL_ON:
    BSR STEP_WHEEL_FORWARD
    BSR WHEEL_HOME_DELAY
    LDAA P4DATA
    BITA #WHEEL_HOME
    BEQ HOME_WHEEL_ON
    LDAA #HOME_PLACE
    STAA WHEEL_PLACE
    RTS

;; Steps the wheel forward, a place on: turns the wheel's phases left.
STEP_WHEEL_FORWARD:
    LDAA MOTOR_PHASES
    TAB
    ASLA
    LSRB
    LSRB
    LSRB
    ANDA #$E0
    ANDB #$10
    ABA
    LDAB MOTOR_PHASES
    ANDB #CARRIAGE_PHASES
    ABA
    STAA MOTOR_PHASES
    STAA P1DATA
    RTS

;; Steps the wheel back: turns the wheel's phases right.
STEP_WHEEL_BACK:
    LDAA MOTOR_PHASES
    TAB
    LSRA
    ASLB
    ASLB
    ASLB
    ANDA #$70
    ANDB #$80
    ABA
    LDAB MOTOR_PHASES
    ANDB #CARRIAGE_PHASES
    ABA
    STAA MOTOR_PHASES
    STAA P1DATA
    RTS

;; Waits WHEEL_HOME_CYCLES.
WHEEL_HOME_DELAY:
    LDD TIMER
    ADDD #WHEEL_HOME_CYCLES
    STD IDLE_TIMER
WHEEL_HOME_DELAY_WAIT:
    LDD TIMER
    SUBD IDLE_TIMER
    BMI WHEEL_HOME_DELAY_WAIT
    RTS

;; The output compare interrupt, every TICK_CYCLES: takes IDLE_TIMER down and runs a step of the wheel, the
;; carriage, the hammer and the platen. It lets the serial interface's interrupt in while it runs.
TICK:
    LDAA TCSR
    LDD TIMER
    ADDD #TICK_CYCLES
    STD OUTCMP
    CLR TCSR
    CLI
    LDD IDLE_TIMER
    BEQ TICK_WHEEL
    SUBD #1
    STD IDLE_TIMER

;; The wheel: starts a move to WHEEL_CHARACTER's place the shorter way round, steps it with a delay from
;; WHEEL_DELAYS that speeds up and slows down, then lets it settle and clears WHEEL_CHARACTER.
TICK_WHEEL:
    LDAA WHEEL_STATE
    BITA #MOVING
    BNE WHEEL_MOVING
    LDAB WHEEL_CHARACTER
    BEQ WHEEL_IDLE
    LDX #WHEEL_PLACES - ' '
    ABX
    LDAB $00,X
    SUBB WHEEL_PLACE
    BNE WHEEL_START_FORWARD
    JMP WHEEL_DONE
WHEEL_START_FORWARD:
    BMI WHEEL_START_BACK
    CMPB #PLACES / 2 + 1
    BLT WHEEL_START
    SUBB #PLACES
    BRA WHEEL_START
WHEEL_START_BACK:
    CMPB #<(-PLACES / 2)
    BGT WHEEL_START
    ADDB #PLACES
WHEEL_START:
    TSTB
    BMI WHEEL_START_BACKWARD
    ORAA #MOVING
    ANDA #<~BACKWARD
    STAA WHEEL_STATE
    BRA WHEEL_START_STEPS
WHEEL_START_BACKWARD:
    ORAA #MOVING | BACKWARD
    STAA WHEEL_STATE
    NEGB
WHEEL_START_STEPS:
    STAB WHEEL_PLACE
    CLR WHEEL_STEPS_DONE
    LDAA #1
    STAA WHEEL_TIMER
WHEEL_IDLE:
    BRA TICK_CARRIAGE
WHEEL_MOVING:
    DEC WHEEL_TIMER
    BNE TICK_CARRIAGE
    BITA #SETTLING
    BNE WHEEL_DONE
    BITA #BACKWARD
    BNE WHEEL_STEP_BACK
    JSR STEP_WHEEL_FORWARD
    BRA WHEEL_STEPPED
WHEEL_STEP_BACK:
    JSR STEP_WHEEL_BACK
WHEEL_STEPPED:
    INC WHEEL_STEPS_DONE
    DEC WHEEL_PLACE
    BEQ WHEEL_SETTLE
    LDAB WHEEL_PLACE
    CMPB WHEEL_STEPS_DONE
    BLS WHEEL_RAMP
    LDAB WHEEL_STEPS_DONE
WHEEL_RAMP:
    CMPB #RAMP_STEPS
    BLS WHEEL_RAMP_DELAY
    LDAB #RAMP_STEPS
WHEEL_RAMP_DELAY:
    LDX #WHEEL_DELAYS - 1
    ABX
    LDAB $00,X
    STAB WHEEL_TIMER
    LDAB P3DATA
    COMB
    LSRB
    LSRB
    LSRB
    LSRB
    ADDB WHEEL_TIMER
    STAB WHEEL_TIMER
    BRA TICK_CARRIAGE
WHEEL_SETTLE:
    LDAA #WHEEL_SETTLE_TICKS
    STAA WHEEL_TIMER
    LDAB WHEEL_CHARACTER
    LDX #WHEEL_PLACES - ' '
    ABX
    LDAB $00,X
    STAB WHEEL_PLACE
    LDAA WHEEL_STATE
    ORAA #SETTLING
    STAA WHEEL_STATE
    BRA TICK_CARRIAGE
WHEEL_DONE:
    CLR WHEEL_CHARACTER
    CLR WHEEL_STATE

;; The carriage: starts a move to CARRIAGE_TARGET, two steps a column, steps it with a delay from
;; CARRIAGE_DELAYS, then lets it settle and clears CARRIAGE_TARGET.
TICK_CARRIAGE:
    LDAA CARRIAGE_STATE
    BITA #MOVING
    BNE CARRIAGE_MOVING
    LDAB CARRIAGE_TARGET
    BEQ CARRIAGE_IDLE
    SUBB CARRIAGE_PLACE
    BEQ CARRIAGE_DONE
    BMI CARRIAGE_START_LEFT
    ORAA #MOVING
    ANDA #<~BACKWARD
    STAA CARRIAGE_STATE
    BRA CARRIAGE_START_STEPS
CARRIAGE_START_LEFT:
    ORAA #MOVING | BACKWARD
    STAA CARRIAGE_STATE
    NEGB
CARRIAGE_START_STEPS:
    ASLB
    STAB CARRIAGE_PLACE
    CLR CARRIAGE_STEPS_DONE
    LDAA #1
    STAA CARRIAGE_TIMER
CARRIAGE_IDLE:
    BRA TICK_HAMMER
CARRIAGE_MOVING:
    DEC CARRIAGE_TIMER
    BNE TICK_HAMMER
    BITA #SETTLING
    BNE CARRIAGE_DONE
    BITA #BACKWARD
    BNE CARRIAGE_STEP_LEFT
    JSR STEP_CARRIAGE_RIGHT
    BRA CARRIAGE_STEPPED
CARRIAGE_STEP_LEFT:
    JSR STEP_CARRIAGE_LEFT
CARRIAGE_STEPPED:
    INC CARRIAGE_STEPS_DONE
    DEC CARRIAGE_PLACE
    BEQ CARRIAGE_SETTLE
    LDAB CARRIAGE_PLACE
    CMPB CARRIAGE_STEPS_DONE
    BLS CARRIAGE_RAMP
    LDAB CARRIAGE_STEPS_DONE
CARRIAGE_RAMP:
    CMPB #RAMP_STEPS
    BLS CARRIAGE_RAMP_DELAY
    LDAB #RAMP_STEPS
CARRIAGE_RAMP_DELAY:
    LDX #CARRIAGE_DELAYS - 1
    ABX
    LDAB $00,X
    STAB CARRIAGE_TIMER
    LDAB P3DATA
    COMB
    ANDB #CARRIAGE_TUNING
    ADDB CARRIAGE_TIMER
    STAB CARRIAGE_TIMER
    BRA TICK_HAMMER
CARRIAGE_SETTLE:
    LDAA #CARRIAGE_SETTLE_TICKS
    STAA CARRIAGE_TIMER
    LDAB CARRIAGE_TARGET
    STAB CARRIAGE_PLACE
    LDAA CARRIAGE_STATE
    ORAA #SETTLING
    STAA CARRIAGE_STATE
    BRA TICK_HAMMER
CARRIAGE_DONE:
    CLR CARRIAGE_TARGET
    CLR CARRIAGE_STATE

;; The hammer: strikes for HAMMER_STRENGTH ticks, releases, clears HAMMER_STRENGTH and, after the first
;; strike and every second one after it, works the ribbon solenoid.
TICK_HAMMER:
    LDAA HAMMER_STATE
    BITA #STRIKING | RELEASING | RIBBON_HELD | RIBBON_FREED
    BNE HAMMER_BUSY
    LDAA HAMMER_STRENGTH
    BEQ TICK_PLATEN
    STAA HAMMER_TIMER
    LDAA P4DATA
    ANDA #<~HAMMER
    STAA P4DATA
    LDAA HAMMER_STATE
    ORAA #STRIKING
    EORA #RIBBON_TURN
    STAA HAMMER_STATE
    BRA TICK_PLATEN
HAMMER_BUSY:
    DEC HAMMER_TIMER
    BNE TICK_PLATEN
    BITA #STRIKING
    BNE HAMMER_RELEASE
    BITA #RELEASING
    BNE HAMMER_RELEASED
    BITA #RIBBON_HELD
    BNE RIBBON_RELEASE
    BITA #RIBBON_FREED
    BNE HAMMER_IDLE
HAMMER_RELEASE:
    ORAA #RELEASING
    ANDA #<~STRIKING
    STAA HAMMER_STATE
    LDAA P4DATA
    ORAA #HAMMER
    STAA P4DATA
    LDAA #RELEASE_TICKS
    STAA HAMMER_TIMER
    BRA TICK_PLATEN
HAMMER_RELEASED:
    CLR HAMMER_STRENGTH
    BITA #RIBBON_TURN
    BEQ HAMMER_IDLE
    ORAA #RIBBON_HELD
    ANDA #<~RELEASING
    STAA HAMMER_STATE
    LDAA P4DATA
    ANDA #<~RIBBON
    STAA P4DATA
    LDAA #RIBBON_TICKS
    STAA HAMMER_TIMER
    BRA TICK_PLATEN
RIBBON_RELEASE:
    ORAA #RIBBON_FREED
    ANDA #<~RIBBON_HELD
    STAA HAMMER_STATE
    LDAA P4DATA
    ORAA #RIBBON
    STAA P4DATA
    LDAA #RIBBON_FREE_TICKS
    STAA HAMMER_TIMER
    BRA TICK_PLATEN
HAMMER_IDLE:
    LDAA HAMMER_STATE
    ANDA #RIBBON_TURN
    STAA HAMMER_STATE

;; The platen: for each half line in LINES_TO_FEED, drives it out of its detent and into the next, brakes it
;; and takes one off LINES_TO_FEED; stops the printer if it takes PLATEN_TIMEOUT_TICKS (PLATEN_STUCK).
TICK_PLATEN:
    LDAA PLATEN_STATE
    BNE PLATEN_BUSY
    LDAA LINES_TO_FEED
    BEQ PLATEN_NEXT
    LDAA #LEAVING_DETENT
    STAA PLATEN_STATE
    LDD #PLATEN_TIMEOUT_TICKS
    STD >PLATEN_TIMEOUT
    BRA PLATEN_NEXT
PLATEN_BUSY:
    BITA #LEAVING_DETENT
    BNE PLATEN_LEAVE_DETENT
    BITA #FINDING_DETENT
    BNE PLATEN_FIND_DETENT
    BITA #BRAKING
    BNE PLATEN_BRAKING
    BITA #STOPPING
    BNE PLATEN_STOPPED
    BRA PLATEN_NEXT
PLATEN_LEAVE_DETENT:
    LDD >PLATEN_TIMEOUT
    SUBD #1
    STD >PLATEN_TIMEOUT
    BEQ PLATEN_STUCK
    JSR DRIVE_PLATEN
    LDAA P4DATA
    BITA #DETENT
    BNE TICK_DONE
    LDAA #FINDING_DETENT
    STAA PLATEN_STATE
    LDD #PLATEN_TIMEOUT_TICKS
    STD >PLATEN_TIMEOUT
PLATEN_NEXT:
    BRA TICK_DONE
PLATEN_FIND_DETENT:
    LDD >PLATEN_TIMEOUT
    SUBD #1
    STD >PLATEN_TIMEOUT
    BEQ PLATEN_STUCK
    JSR DRIVE_PLATEN
    LDAA P4DATA
    BITA #DETENT
    BEQ TICK_DONE
    LDAA P4DATA
    ORAA #PLATEN_DRIVE
    STAA P4DATA
    NOP
    NOP
    ANDA #<~PLATEN_BRAKE
    STAA P4DATA
    LDAA #BRAKE_TICKS
    STAA PLATEN_TIMER
    LDAA #BRAKING
    STAA PLATEN_STATE
    BRA TICK_DONE
PLATEN_BRAKING:
    DEC PLATEN_TIMER
    BNE TICK_DONE
    LDAA P4DATA
    ORAA #PLATEN_DRIVE | PLATEN_BRAKE
    STAA P4DATA
    LDAA #1
    STAA PLATEN_TIMER
    LDAA #STOPPING
    STAA PLATEN_STATE
    BRA TICK_DONE
PLATEN_STOPPED:
    DEC PLATEN_TIMER
    BNE TICK_DONE
    CLR PLATEN_STATE
    DEC LINES_TO_FEED

;; Turns the output compare interrupt on again and returns.
TICK_DONE:
    SEI
    LDAA #EOCI
    STAA TCSR
    RTI

;; The platen didn't move: turns off the interrupts, the serial interface's receiver interrupt and the platen,
;; and stops for good.
PLATEN_STUCK:
    SEI
    LDAA #0
    STAA TCSR
    LDAA #CC0
    STAA RMCR
    LDAA #RE | TE
    STAA TRCS
    LDAA P4DATA
    ORAA #PLATEN_DRIVE | PLATEN_BRAKE
    STAA P4DATA
PLATEN_STUCK_HALT:
    BRA PLATEN_STUCK_HALT

;; Drives the platen DRIVE_ON_TICKS of each DRIVE_CYCLE ticks, counted in PLATEN_TIMER.
DRIVE_PLATEN:
    INC PLATEN_TIMER
    LDAA PLATEN_TIMER
    ANDA #DRIVE_CYCLE - 1
    CMPA #DRIVE_ON_TICKS
    BCS DRIVE_PLATEN_ON
    LDAA P4DATA
    ORAA #PLATEN_DRIVE | PLATEN_BRAKE
    STAA P4DATA
    RTS
DRIVE_PLATEN_ON:
    LDAA P4DATA
    ORAA #PLATEN_BRAKE
    ANDA #<~PLATEN_DRIVE
    STAA P4DATA
    RTS

;; What the self-test types: an escape (the space's place), each character from ! to _, a line feed, a backspace
;; and shift-out, then DEL down to ` going left, a carriage return and two line feeds.
SELF_TEST_TEXT:
    .byte ESC, "!", $22, "#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[", $5C, "]^_", LF, BS, SO
    .byte $7F, "~}|{zyxwvutsrqponmlkjihgfedcba`", CR, LF, LF
SELF_TEST_TEXT_END:

;; The carriage's delays, in ticks, by the steps it has gone or has to go, whichever is fewer (1-8).
CARRIAGE_DELAYS:
    .byte $47, $32, $29, $23, $20, $1D, $1B, $19

;; The wheel's delays, in ticks, the same way.
WHEEL_DELAYS:
    .byte $15, $12, $0F, $0D, $0B, $09, $08, $07

;; Each character's place on the wheel, from the space to DEL.
WHEEL_PLACES:
    .byte $02, $44, $46, $2E, $2C, $2F, $45, $36, $3C, $3A, $3D, $2D, $03, $2B, $05, $42 ; space !"#$%&'()*+,-./
    .byte $25, $21, $22, $23, $24, $26, $27, $28, $29, $2A, $0C, $1F, $39, $30, $32, $41 ; 0123456789:;<=>?
    .byte $3E, $0B, $08, $0A, $16, $0F, $09, $18, $11, $14, $1D, $1C, $15, $06, $13, $12 ; @ABCDEFGHIJKLMNO
    .byte $1A, $1B, $0D, $0E, $10, $17, $1E, $04, $20, $19, $07, $35, $3F, $33, $40, $37 ; PQRSTUVWXYZ[\]^_
    .byte $38, $54, $4E, $4F, $4C, $53, $59, $4A, $57, $55, $48, $5D, $4D, $47, $52, $50 ; `abcdefghijklmno
    .byte $5A, $5C, $51, $58, $56, $5B, $49, $00, $4B, $5E, $5F, $31, $3B, $43, $34, $01 ; pqrstuvwxyz{|}~ DEL

;; The ticks the hammer strikes each character for, from the space to DEL.
HAMMER_STRENGTHS:
    .byte 7, 6, 6, 7, 7, 7, 7, 5, 6, 6, 7, 6, 5, 5, 5, 6 ; space !"#$%&'()*+,-./
    .byte 7, 6, 7, 6, 7, 7, 7, 6, 7, 7, 5, 6, 6, 7, 6, 6 ; 0123456789:;<=>?
    .byte 8, 7, 8, 7, 8, 8, 8, 8, 8, 6, 7, 8, 8, 8, 8, 7 ; @ABCDEFGHIJKLMNO
    .byte 8, 8, 8, 7, 7, 8, 8, 8, 8, 8, 7, 6, 6, 6, 5, 6 ; PQRSTUVWXYZ[\]^_
    .byte 5, 6, 8, 6, 7, 6, 7, 8, 7, 6, 7, 7, 6, 8, 7, 7 ; `abcdefghijklmno
    .byte 8, 8, 6, 7, 6, 7, 6, 7, 7, 8, 7, 6, 6, 6, 5, 5 ; pqrstuvwxyz{|}~ DEL

    ; Not used: an RTI.
    .byte $3B

;; The serial interface's interrupt: while transmitting, runs NET_STATE's step for the next byte; else reads
;; the byte received and runs NET_STATE's step with it. A byte with an overrun or framing error goes back to waiting
;; for a command, and a command for another device is ignored (wake-up mode).
NET_INTERRUPT:
    LDAA NET_TRANSMITTING
    BEQ NET_RECEIVE
    DECA
    BEQ NET_TRANSMIT
    LDAA #FALSE
    STAA NET_TRANSMITTING
    JMP NET_RETURN
NET_RECEIVE:
    SEC
    LDAB TRCS
    LDAA RX
    ANDB #ORFE
    BEQ NET_RECEIVED
    LDAA #NET_COMMAND_STATE
    STAA NET_STATE
    JMP NET_LISTEN
NET_RECEIVED:
    LDAB NET_STATE
    BNE NET_RECEIVE_CHECK
    TAB
    ANDA #ADDRESS_BITS
    CMPA #PRINTER_ID
    BNE NET_NOT_ADDRESSED
    TBA
    SEC
    BRA NET_RECEIVE_CHECK
NET_NOT_ADDRESSED:
    CLC
NET_RECEIVE_CHECK:
    BCS NET_DISPATCH
NET_LISTEN:
    LDAB TRCS
    ORAB #WU
    STAB TRCS
    JMP NET_RETURN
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
    .dbyt NET_COMMAND, NET_RECEIVE_LENGTH_HIGH, NET_RECEIVE_LENGTH_LOW, NET_RECEIVE_BYTE, NET_RECEIVE_CHECKSUM
    .dbyt NET_SEND_STATUS_BYTE, NET_SEND_STATUS_CHECKSUM, NET_STATUS_SENT

;; Runs a command: RESET restarts the printer, STATUS sends STATUS_MESSAGE, SEND receives a message, command
;; 13 answers whether RECEIVE_BUFFER is free, and the rest are refused.
;; In: A = the command
NET_COMMAND:
    CMPA #COMMAND_RESET | PRINTER_ID
    BNE NET_COMMAND_NOT_RESET
    LDX RESET_VECTOR
    JMP $00,X
NET_COMMAND_NOT_RESET:
    CMPA #COMMAND_13 | PRINTER_ID
    BEQ NET_COMMAND_13
    CMPA #COMMAND_SEND | PRINTER_ID
    BEQ NET_SEND_COMMAND
    CMPA #COMMAND_STATUS | PRINTER_ID
    BEQ NET_STATUS_COMMAND
    LDAA #RESPONSE_NACK | PRINTER_ID
    JSR SEND_BYTE
    BCS NET_REFUSE_DONE
    JSR DROP_ECHO
NET_REFUSE_DONE:
    JMP NET_RETURN
NET_COMMAND_13:
    LDAA RECEIVED
    BNE NET_COMMAND_13_BUSY
    LDAA #RESPONSE_ACK | PRINTER_ID
    BRA NET_COMMAND_13_ANSWER
NET_COMMAND_13_BUSY:
    LDAA #RESPONSE_NACK | PRINTER_ID
NET_COMMAND_13_ANSWER:
    JSR SEND_BYTE
    BCS NET_COMMAND_13_DONE
    JSR DROP_ECHO
NET_COMMAND_13_DONE:
    JMP NET_RETURN
NET_SEND_COMMAND:
    LDAA #NET_LENGTH_HIGH_STATE
    STAA NET_STATE
    JMP NET_RETURN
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
    CLR NET_CHECKSUM
    LDAA STATUS_MESSAGE
    STAA TX
    JMP NET_RETURN

;; Takes the high byte of the message's length.
NET_RECEIVE_LENGTH_HIGH:
    STAA NET_COUNT
    STAA RECEIVED_LENGTH
    LDAB #NET_LENGTH_LOW_STATE
    STAB NET_STATE
    JMP NET_RETURN

;; Takes its low byte.
NET_RECEIVE_LENGTH_LOW:
    STAA NET_COUNT_LOW
    STAA RECEIVED_COUNT
    LDAB #NET_DATA_STATE
    STAB NET_STATE
    CLR NET_INDEX
    CLR NET_CHECKSUM
    BRA NET_RETURN

;; Takes a byte of the message into RECEIVE_BUFFER.
NET_RECEIVE_BYTE:
    LDX #RECEIVE_BUFFER
    LDAB NET_INDEX
    ABX
    STAA $00,X
    EORA NET_CHECKSUM
    STAA NET_CHECKSUM
    INC NET_INDEX
    LDX NET_COUNT
    DEX
    STX NET_COUNT
    BNE NET_RECEIVE_BYTE_DONE
    LDAA #NET_CHECKSUM_STATE
    STAA NET_STATE
NET_RECEIVE_BYTE_DONE:
    BRA NET_RETURN

;; Takes the checksum: ACK and RECEIVED if it matches, else NACK.
NET_RECEIVE_CHECKSUM:
    CMPA NET_CHECKSUM
    BNE NET_RECEIVE_CHECKSUM_BAD
    LDAA #1
    STAA RECEIVED
    LDAA #RESPONSE_ACK | PRINTER_ID
    BRA NET_RECEIVE_CHECKSUM_ANSWER
NET_RECEIVE_CHECKSUM_BAD:
    LDAA #RESPONSE_NACK | PRINTER_ID
NET_RECEIVE_CHECKSUM_ANSWER:
    JSR SEND_BYTE
    BCS NET_RECEIVE_CHECKSUM_DONE
    JSR DROP_ECHO
    LDAA #NET_COMMAND_STATE
    STAA NET_STATE
NET_RECEIVE_CHECKSUM_DONE:
    BRA NET_RETURN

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
    BRA NET_RETURN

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
    BRA NET_RETURN

;; Drops the byte that follows, then waits for a command.
NET_STATUS_SENT:
    LDAB #NET_COMMAND_STATE
    STAB NET_STATE
    LDAA #RIE | RE | TE | WU
    STAA TRCS
NET_RETURN:
    RTI

;; The status the printer gives (ADAMTRM 3.3i): the response, then its four bytes, the largest message it
;; takes, low byte first (the order is the ROM's: ADAMTRM gives none), then 0 and 0; NET_CHECKSUM, of those four,
;; follows.
STATUS_MESSAGE:
    .byte RESPONSE_STATUS | PRINTER_ID
    .byte <BUFFER_SIZE, >BUFFER_SIZE, $00, $00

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
    .res $FFF0 - *, $FF

;; The MC6801's interrupt vectors; those not used point to $FFFF.
VECTORS:
    .dbyt NET_INTERRUPT             ; the serial interface (IRQ2)
    .dbyt $FFFF                     ; timer overflow, not used
    .dbyt TICK                      ; output compare
    .dbyt $FFFF                     ; input capture, not used
    .dbyt $FFFF                     ; IRQ1, not used
    .dbyt $FFFF                     ; SWI, not used
    .dbyt $FFFF                     ; NMI, not used
RESET_VECTOR:
    .dbyt RESET
