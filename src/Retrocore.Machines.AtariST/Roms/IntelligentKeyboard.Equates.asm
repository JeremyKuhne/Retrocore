; retrocore: style=strict
;; THE ATARI ST'S KEYBOARD CONTROLLER: THE REGISTERS, THE REPORTS AND THE SIZES
;;
;; The microcomputer's registers with their bits, what goes to the computer and comes from it, and the program's times
;; and sizes. IntelligentKeyboard.asm describes the program as a whole.

; The microcomputer's registers.

;; Which of port 1's pins are outputs: none.
Port1Direction = $0000

;; Which of port 2's pins are outputs: <PORTS_OFF>'s.
Port2Direction = $0001

;; Port 1: the rows of the keys, 0 where a key of a selected column is down.
Port1 = $0002

;; Port 2: <PORTS_OFF>, the two buttons and the serial line.
Port2 = $0003

;; Which of port 3's pins are outputs: all.
Port3Direction = $0004

;; Which of port 4's pins are outputs: all while the keys are read, and otherwise none.
Port4Direction = $0005

;; Port 3: keyboard columns 1 to 7, bits 1 to 7, selected by a 0.
Port3 = $0006

;; Port 4: keyboard columns 8 to 15 while the keys are read, and otherwise the switches of the mouse or joystick 0
;; (bits 0 to 3) and joystick 1 (bits 4 to 7).
Port4 = $0007

;; The timer's control and status.
TimerStatus = $0008

;; The timer's counter, which goes up once a microsecond.
TimerCount = $0009

;; The count at which the timer interrupts.
TimerCompare = $000B

;; The serial line's speed and format.
SerialRate = $0010

;; The serial line's control and status.
SerialStatus = $0011

;; The byte the serial line received.
SerialReceived = $0012

;; The byte for the serial line to send.
SerialToSend = $0013

; The registers' bits.

;; <Port2>: 1 cuts the mouse and the joysticks off from <Port4>, while its pins select columns.
PORTS_OFF = $01

;; <Port2>: the left mouse button or joystick 0's fire button, 0 when it is down.
LEFT_BUTTON = $02

;; <Port2>: the right mouse button or joystick 1's fire button, 0 when it is down.
RIGHT_BUTTON = $04

;; <Port2>: both buttons.
BOTH_BUTTONS = LEFT_BUTTON | RIGHT_BUTTON

;; <TimerStatus>: the timer interrupts when the counter reaches <TimerCompare>.
COMPARE_INTERRUPTS = $08

;; <TimerStatus>: it has.
COMPARE_REACHED = $40

;; <SerialRate>: a bit each 128 microseconds, timed by the microcomputer.
SERIAL_FORMAT = $05

;; <SerialStatus>: the receiver ignores the line until it has been idle for ten bits, which clears this.
WAIT_FOR_IDLE = $01

;; <SerialStatus>: the transmitter runs.
SENDS = $02

;; <SerialStatus>: room for a byte in <SerialToSend> interrupts.
SEND_INTERRUPTS = $04

;; <SerialStatus>: the receiver runs.
RECEIVES = $08

;; <SerialStatus>: a received byte interrupts.
RECEIVE_INTERRUPTS = $10

;; <SerialStatus>: there is room for a byte in <SerialToSend>.
SEND_READY = $20

;; <SerialStatus>: a byte was lost, or ended without a stop bit, as a break's does.
RECEIVE_ERROR = $40

;; <SerialStatus>: a byte was received.
RECEIVE_READY = $80

; Opcodes of TST, put where an instruction is to be skipped: the instruction's bytes become the operand.

;; Skips one byte: TST of an indexed byte.
SKIP_ONE = $6D

;; Skips two bytes: TST of a byte at an address.
SKIP_TWO = $7D

; Reports to the computer (IKBD85).

;; What is sent after the tests: the program's version. IKBD85 has $F0 for the first release and $F1 for a second.
VERSION = $F1

;; The first byte of the answer to <ReadMemory> or an inquiry.
STATUS_REPORT = $F6

;; The first byte of the mouse's position.
POSITION_REPORT = $F7

;; The first byte of a mouse's movement, whose bit 1 is the left button and bit 0 the right one.
MOTION_REPORT = $F8

;; The first byte of the time.
CLOCK_REPORT = $FC

;; The first byte of both joysticks' state.
JOYSTICKS_REPORT = $FD

;; The first byte of joystick 0's state when it changed.
JOYSTICK0_REPORT = $FE

;; The first byte of joystick 1's.
JOYSTICK1_REPORT = $FF

;; The bit of a key's code that says it went up.
KEY_UP = $80

; Keys' codes (IKBD85's appendix A, and its section 4.3 for the mouse's buttons).

;; The left button, as a key.
LEFT_BUTTON_KEY = $74

;; The right button, as a key.
RIGHT_BUTTON_KEY = $75

;; The up arrow.
UP_KEY = $48

;; The down arrow.
DOWN_KEY = $50

;; The left arrow.
LEFT_KEY = $4B

;; The right arrow.
RIGHT_KEY = $4D

;; Control.
CONTROL_KEY = $1D

;; The left Shift.
LEFT_SHIFT_KEY = $2A

;; Alternate.
ALTERNATE_KEY = $38

;; The right Shift.
RIGHT_SHIFT_KEY = $36

; Commands (IKBD85).

;; The command that resets the program, if <RESET_CONFIRMED> follows.
RESET_COMMAND = $80

;; The byte that must follow <RESET_COMMAND>.
RESET_CONFIRMED = $01

;; The first command in <CommandRoutines>.
FIRST_COMMAND = $07

;; The last.
LAST_COMMAND = $22

;; The bit that makes a command an inquiry about what it sets.
INQUIRY = $80

;; The last inquiry; the first is <FIRST_COMMAND>'s.
LAST_INQUIRY = $9A

; Time and sizes.

;; The microseconds from one timer interrupt to the next.
TICK = 1000

;; The ticks in a second.
SECOND_TICKS = 1000

;; The microseconds from the read of <TimerCount> to the write of <TimerCompare>, in <Reset> and <TimerInterrupt>.
COMPARE_DELAY = $13

;; What <ButtonTicks>, which starts at 1, has counted to when the buttons are looked at again after a change.
BUTTON_TICKS = 10

;; What <StickTicks> has when the joysticks are.
STICK_TICKS = 5

;; The ticks after which a break that goes on resets the program.
BREAK_LIMIT = 205

;; What <TenthTicks> starts at, for a tenth of a second. The tick that finds 0 starts it again, so it takes 101 of the
;; ticks that <TimerInterrupt> counts, which leaves out about one in 65 while there are two joysticks.
TENTH_TICKS = 100

;; What <HundredthTicks> starts at, for a hundredth of a second. As with <TENTH_TICKS>, it takes one more: 11.
HUNDREDTH_TICKS = 10

;; The bytes in <ReportQueue>.
QUEUE_SIZE = 21

;; The keys other than Control, Shift and Alternate that can be down at once.
MOST_KEYS = 2

;; The columns 1 to 4, before this one, have one each of Control, the Shifts and Alternate, and 2 to 4 a key in row 0.
FIRST_FULL_COLUMN = 5

