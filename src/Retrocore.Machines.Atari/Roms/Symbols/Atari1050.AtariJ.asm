; rom: $F000-$FFFF sha256=8157839145b53b5b235e8f264fa21eee017236146ac0ddd049842190c37eb179
; data: $F000-$F012
; data: $F9FF-$FA19
; data: $FFAD-$FFFF
;; The names of the Atari 1050 disk drive's firmware, $F000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; a sector's 128 bytes, received, read, written or sent
BUFFER = $00

;; Diagnose's data frame: which test (DIAGNOSE_...)
DIAGNOSE_WHICH = $00

;; Diagnose Result's data frame: the count, low byte then high byte
SPEED_COUNT = $00

;; the byte after the data field's CRC
BUFFER_AFTER_CRC = $01

;; Diagnose's data frame: the test's value, a word for the burn-in's passes
DIAGNOSE_VALUE = $01

;; FORMAT_CRC, for the data field's CRC
BUFFER_CRC = $02

;; the 128 bytes of data
BUFFER_FILL = $03

;; Diagnose's data frame: ten bytes for the burn-in's log
DIAGNOSE_HEADER = $03

;; the header's passes done, a word
LOG_PASSES = $0A

;; the header's passes wanted, a word
LOG_PASSES_WANTED = $0C

;; the ID field READ_ID read: track, side, sector, length and CRC
ID_FIELD = $7A

;; DISK_SPEED's data frame: the ROM's three bytes at REVISION
SPEED_REVISION = $7D

;; the command frame's device: '1' to '4' for drives 1 to 4
FRAME_DEVICE = $80

;; the command frame's command
FRAME_COMMAND = $81

;; the command frame's first auxiliary byte: the sector's low byte
FRAME_AUX1 = $82

;; the data field's mark
BUFFER_DATA_MARK = $83

;; the command frame's second auxiliary byte: the sector's high byte
FRAME_AUX2 = $83

;; the ID field's sector
FORMAT_SECTOR = $87

;; the ID field's track
FORMAT_TRACK = $89

;; the ID field's mark, the first of its bytes to go
FORMAT_ID = $8A

;; IDLE's count of its turns with the motor on and no command, a word
IDLE_COUNT = $8B

;; the track to work on, for SEEK
TARGET_TRACK = $8D

;; the sector to work on, on its track
TARGET_SECTOR = $8E

;; the WD2793's status after the last command, for a Status command
CONTROLLER_STATUS = $8F

;; the drive's status, for a Status command (STATUS_...)
DRIVE_STATUS = $90

;; how a frame, a command or a part of one went (RESULT_...)
RESULT = $91

;; the bytes left in a frame, or the tries left
COUNT = $92

;; which way STEP goes: IN or OUT
STEP_DIRECTION = $93

;; the test Diagnose Result runs: 0 for DISK_SPEED, or SPEED_TEST_SPIN_UP
SPEED_TEST = $94

;; SUBTRACT_TRACK's work
DIVISOR = $95

;; LOG_ERROR's error (ERROR_...)
ERROR_FLAG = $96

;; not 0 if a sector that didn't compare differed again, read again
MISMATCH_REPEATS = $97

;; the command's place in COMMANDS
COMMAND_INDEX = $98

;; READ_LOG's pointer to a sector's record in BUFFER, a word
LOG_POINTER = $98

;; RUN_COMMAND's jump
COMMAND_VECTOR = $99

;; Y, in LOG_ERROR
SAVED_ORDER = $9A

;; the controller's READY when FOLLOW_READY last saw it change, in bit 7
LAST_READY = $9B

;; the burn-in's pattern: 0 for PATTERN1, $FF for PATTERN2
BURN_IN_PATTERN = $9C

;; the burn-in's passes left, a word
PASSES = $9D

;; the stepper's phase that's on, by its place in PHASES
STEP_PHASE = $9F

;; not 0 once LOG_ERROR has seen a sector not found
NOT_FOUND_ONCE = $A0

;; not 0 when LOG_ERROR's caller should try the sector again
TRY_AGAIN = $A1

;; $FF while a burn-in writes a track, 0 while it reads one
WRITING = $A2

;; where in BUFFER a sector last didn't compare
MISMATCH_INDEX = $A3

;; LOG_ERROR's place in the record
ERROR_COUNTER = $A4

;; the ten bytes of DIAGNOSE_HEADER, while a burn-in starts
BURN_IN_HEADER = $A5

;; Status's data frame, 4 bytes
STATUS_BLOCK = $A5

;; the steps STEP_PHASES has taken, up to STEPS_LIMIT
STEPS_TAKEN = $AF

;; SEEK_BY's half tracks left
STEPS_LEFT = $B0

;; RECEIVE_FRAME's sum
CHECKSUM = $B1

;; LONG_DELAY's tenths of a second left
DELAY_TENTHS = $B1

;; the first track of a burn-in's pair
FIRST_TRACK = $B1

;; FIND_SECTOR's number, less the tracks so far, a word
SECTOR_NUMBER = $B1

;; SEND_BYTE's byte, shifted out from bit 0
SEND_BITS = $B1

;; CHECK_TRACKS's density: V after a BIT is set for single
SINGLE_DENSITY = $B1

;; LONG_DELAY's quarters of a tenth left
DELAY_QUARTERS = $B2

;; CHECK_TRACKS's place in FORMAT_ORDER
ORDER_INDEX = $B2

;; A, in SEND_BYTE
SAVED_A = $B2

;; the second track of a burn-in's pair
SECOND_TRACK = $B2

;; the pairs of tracks a burn-in has left
PAIRS_LEFT = $B3

;; X, in SEND_BYTE and RECEIVE_BYTE
SAVED_X = $B3

;; the tracks a burn-in has left
TRACKS_LEFT = $B3

;; a byte nothing reads, which RECEIVE_BYTE shifts to spend 5 cycles
IDLE_BYTE = $B6

;; port A (PA_...)
RIOT_PORTA = $0280

;; port A's directions: 1 for an output
RIOT_DDRA = $0281

;; port B (PB_...)
RIOT_PORTB = $0282

;; port B's directions: 1 for an output
RIOT_DDRB = $0283

;; written: starts the timer counting every 64 cycles, with no interrupt
RIOT_TIMER_64 = $0296

;; read: the timer, clearing its interrupt and turning it off
RIOT_TIMER_IRQ_OFF = $0296

;; written: starts the timer counting every 1,024 cycles, with no interrupt
RIOT_TIMER_1024 = $0297

;; read: the interrupt flags, the timer's in bit 7
RIOT_FLAGS = $029F

;; written: starts the timer counting every 1,024 cycles, with its interrupt
RIOT_TIMER_1024_IRQ = $029F

;; written: a command for the WD2793
FDC_COMMAND = $0400

;; read: the WD2793's status
FDC_STATUS = $0400

;; the WD2793's track register: the track the head is on
FDC_TRACK = $0401

;; the WD2793's sector register
FDC_SECTOR = $0402

;; the WD2793's data register
FDC_DATA = $0403

;; The stepper's phases, as port B's lines: 4, 3, 2 and 1, out from the center, the last holding the even tracks from
;; track 0.
;; See: <STEP_PHASES>
PHASES = $F000

;; A byte that makes the ROM's sum 0 (see RESET); in revisions H and J it doesn't.
CHECKSUM_FIX = $F004

;; The commands, in the order of COMMAND_LOW and COMMAND_HIGH: the first SECTOR_COMMANDS name a sector.
COMMANDS = $F005

;; The drive numbers, by the drive-number switches (PA_DRIVE).
DRIVE_NUMBERS = $F00D

;; Starts the drive on reset: tests the hardware, clears the RAM, runs the motor, finds track 0, tells the density of
;; the disk, if there is one, and goes to IDLE.
;;
;; A test that fails goes to FAILED, by way of BRK. The tests are the RIOT's ports, the WD2793's track and sector
;; registers, the time it takes for a step (still busy after 4 ms, done after 8: it takes 6 at 1 MHz), the sum of the
;; ROM and the RAM.
;; See: <FAILED>, <IDLE>
RESET = $F013

RESET_FDC_WAIT = $F044

RESET_REGISTER_WAIT = $F058

RESET_ROM_SUM = $F08E

RESET_BAD = $F09B

RESET_RAM_FILL = $F09C

RESET_RAM_FILL_BYTE = $F09E

RESET_RAM_TEST = $F0A4

RESET_RAM_CLEAR = $F0AD

;; Waits for commands: follows the diskette enable switch, runs a command that arrives, and stops the motor when it has
;; run some seven seconds with none.
;; See: <FOLLOW_READY>, <POLL>, <KEEP_RUNNING>
IDLE = $F0D5

IDLE_WAIT = $F0E4

;; Looks at the controller's READY, the diskette enable switch. When a disk has gone in, runs the motor and tells its
;; density; when it has come out, stops the motor.
;; Uses: A, X, Y
;; See: <FIND_DENSITY>, <MOTOR_OFF>
FOLLOW_READY = $F0F5

FOLLOW_READY_CHANGED = $F100

FOLLOW_READY_CLOSED = $F10B

FOLLOW_READY_DONE = $F111

;; Stops the motor and turns the stepper's phases off.
;; Uses: A
;; Keeps: X, Y
MOTOR_OFF = $F117

;; Runs the motor, holds the head with the phase it was left on, and waits half a second for the disk's speed.
;; Uses: A, X, Y, DELAY_TENTHS, DELAY_QUARTERS
MOTOR_ON = $F12E

;; Tells the disk's density: reads an ID field on track 0 in enhanced density, twice if need be, and takes the disk to
;; be single density if neither works. Leaves the controller in the disk's density, and the drive's status showing it.
;; Uses: A, X, Y
;; See: <READ_ID>
FIND_DENSITY = $F153

FIND_DENSITY_ENHANCED = $F177

;; Runs the motor if it's stopped, and starts its seven seconds again.
;; Uses: A, X, Y
;; See: <IDLE>
KEEP_RUNNING = $F17E

KEEP_RUNNING_CLEAR = $F188

;; Waits X times 100 us.
;; In: X = the count (0 for 256)
;; Out: X = 0, Y = 0
;; Keeps: A
DELAY = $F18F

DELAY_LOOP = $F191

;; Waits X times 100 ms.
;; In: X = the count
;; Out: X = 0, Y = 0
;; Uses: DELAY_TENTHS, DELAY_QUARTERS
;; Keeps: A
LONG_DELAY = $F19A

LONG_DELAY_TENTH = $F19C

LONG_DELAY_QUARTER = $F1A0

;; Waits 5 cycles for each of Y.
;; In: Y = the count
;; Out: Y = 0
;; Keeps: A, X
SHORT_DELAY = $F1AE

;; Finds track 0 at reset: steps in ten tracks first, in case the head is against its stop, then goes on into
;; FIND_TRACK0.
;; Uses: A, X, Y
FIND_TRACK0_FROM_STOP = $F1B2

;; Finds track 0: steps the head out while the controller's status shows the track 0 line, then on until the phase that
;; holds track 0 is on, and sets the controller's track register to 0.
;;
;; The sensor's light is cut off at track 0, so the line is asserted (the status bit set) while the head is anywhere
;; else.
;; Out: A = 0, X = 0, Y = 0
;; Uses: STEP_DIRECTION, STEPS_TAKEN, STEPS_LEFT
;; See: <STEP>
FIND_TRACK0 = $F1B7

FIND_TRACK0_OUT = $F1C7

FIND_TRACK0_PHASE = $F1D4

FIND_TRACK0_DONE = $F1E0

;; Steps the head half a track in STEP_DIRECTION and waits 10 ms for it. A 120th step since STEPS_TAKEN was cleared, or
;; a step with the motor stopped, goes to FAILED.
;; Out: X = 0, Y = 0
;; Uses: A
;; See: <STEP_PHASES>
STEP = $F1ED

;; Turns the stepper's next phase on: one phase at a time holds the head, two to a track, and each pulls it half a track
;; from the last. The table's order is out, so the index goes down to step in.
;; In: STEP_DIRECTION = IN or OUT
;; Uses: A, X, Y
STEP_PHASES = $F1F8

STEP_PHASES_FAILED = $F207

STEP_PHASES_NEXT = $F208

STEP_PHASES_IN = $F21D

STEP_PHASES_SET = $F222

;; Moves the head to TARGET_TRACK.
;;
;; The last half steps are always outward, so that play in the mechanism leaves the head in the same place from either
;; side: a seek in goes half a track too far and comes back. From track 20 in, the controller's write precompensation
;; goes on.
;; Out: zero = set if the head got there
;; Uses: A, X, Y, STEP_DIRECTION, STEPS_TAKEN, STEPS_LEFT
;; See: <STEP>
SEEK = $F22F

;; Moves the head by a number of tracks, for SEEK and FIND_TRACK0_FROM_STOP. A distance of 60 tracks or more, which only
;; Diagnose can ask for, goes to FAILED (STEPS_LIMIT), but one of 64 or more finds track 0 again and leaves RESULT
;; failed.
;; In: A = the tracks, positive for in, with its sign in the flags
;; Out: X = 0, Y = 0
SEEK_BY = $F23B

SEEK_BY_OUT = $F241

SEEK_BY_DOUBLE = $F248

SEEK_BY_STEPS = $F253

SEEK_BY_STEP = $F25B

SEEK_BY_THERE = $F27E

SEEK_BY_OUTER = $F28E

SEEK_BY_SETTLE = $F293

;; Stops the controller's command as FDC_STOP does, twice, so that the second leaves the status of a type I command.
;; Out: A = 1, X = 0
;; Keeps: Y
;; See: <FDC_STOP>
FDC_STOP_TWICE = $F29B

;; Ends the controller's command, if one is running, and waits until it isn't busy.
;; Out: A = 1, X = 0
;; Keeps: Y
FDC_STOP = $F29E

FDC_STOP_WAIT = $F2A5

FDC_STOP_BUSY = $F2AA

;; Runs a command if the computer is on and holds the command line: receives the command frame, checks it, answers it,
;; takes the data frame that comes with some commands, and runs the command. A frame for another drive is let go by, and
;; one with a bad checksum gets no answer.
;; Uses: A, X, Y
;; See: <RECEIVE_COMMAND>, <CHECK_COMMAND>, <RUN_COMMAND>
POLL = $F2B0

POLL_NONE = $F2B9

POLL_FRAME = $F2BA

POLL_ACCEPT = $F2D5

POLL_ACKNOWLEDGE = $F2F0

POLL_RUN = $F2F3

POLL_DONE = $F2FC

POLL_CLEAR = $F300

;; Checks the command frame: its drive number against the switches, its command against COMMANDS, and, for a read or
;; write, its sector number, 1 to 720 or 1,040 as the disk's density has it.
;; Out: RESULT = RESULT_FAILED for another drive, RESULT_REFUSED for a command or sector this drive hasn't,
;;   RESULT_DATA_FOLLOWS or 0, COMMAND_INDEX = the command's place in COMMANDS
;; Uses: A, X, Y
CHECK_COMMAND = $F306

CHECK_COMMAND_FIND = $F317

CHECK_COMMAND_FOUND = $F321

CHECK_COMMAND_ENHANCED = $F33B

CHECK_COMMAND_COMPARE = $F33F

CHECK_COMMAND_GOOD = $F348

CHECK_COMMAND_DATA = $F35D

CHECK_COMMAND_SET = $F35F

CHECK_COMMAND_OTHER_DRIVE = $F362

CHECK_COMMAND_REFUSE = $F367

;; Sends ACK: the frame is taken.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_ACK = $F36C

;; Sends NAK: the frame is refused.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_NAK = $F372

;; Sends Complete: the command succeeded.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_COMPLETE = $F378

;; Sends Error: the command failed.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_ERROR = $F37E

;; Receives the command frame into FRAME_DEVICE to FRAME_AUX2, and waits for the command line to go up.
;; Out: RESULT = 0, or RESULT_REFUSED for a frame that didn't come whole
;; Uses: A, X, Y, COUNT, CHECKSUM
RECEIVE_COMMAND = $F384

RECEIVE_COMMAND_LINE = $F38D

;; Receives a data frame into BUFFER, and waits 0.9 ms before it can be answered.
;; Out: RESULT = 0, or RESULT_REFUSED for a frame that didn't come whole
;; Uses: A, X, Y, COUNT, CHECKSUM
RECEIVE_DATA = $F393

;; Receives COUNT bytes and their checksum, the sum of the bytes with each carry added back, all within 261 ms.
;; In: X = where the bytes go, in page 0, COUNT = how many
;; Out: RESULT = 0, or RESULT_REFUSED for a bad checksum or a frame that didn't come whole
;; Uses: A, Y, COUNT, CHECKSUM
RECEIVE_FRAME = $F3A2

RECEIVE_FRAME_BYTE = $F3AB

RECEIVE_FRAME_BAD = $F3C9

RECEIVE_FRAME_END = $F3CB

;; Receives a byte from the computer: waits for its start bit, then samples each bit near its middle, every 52 cycles in
;; revision J and 51 in H: 52.1 is 19,200 baud. When the timer runs out before the start bit comes, drops the return
;; address and ends RECEIVE_FRAME instead.
;; Out: A = the byte, Y = the byte
;; Keeps: X
;; Uses: SAVED_X
;; See: <RECEIVE_FRAME>
RECEIVE_BYTE = $F3D1

RECEIVE_BYTE_START = $F3D3

RECEIVE_BYTE_START_WAIT = $F3E2

RECEIVE_BYTE_BIT = $F3E5

RECEIVE_BYTE_BIT_WAIT = $F3E7

RECEIVE_BYTE_ONE = $F3F4

RECEIVE_BYTE_SHIFT = $F3F6

RECEIVE_BYTE_TIMEOUT = $F3FD

;; Sends COUNT bytes and their checksum to the computer.
;; In: X = where the bytes are, in page 0, COUNT = how many
;; Uses: A, X, Y, COUNT
;; See: <SEND_BYTE>
SEND_BYTES = $F402

SEND_BYTES_LOOP = $F404

;; Sends BUFFER's 128 bytes as a data frame.
;; Uses: A, X, Y, COUNT
;; See: <SEND_BYTES>
SEND_BUFFER = $F418

;; Sends a byte to the computer: a start bit and the 8 bits from bit 0, 51 or 52 cycles each (52.1 is 19,200 baud),
;; and a stop bit, which lasts until the next byte, at least the 41 cycles left here.
;; In: Y = the byte
;; Keeps: A, X
;; Uses: Y, SEND_BITS, SAVED_A, SAVED_X
SEND_BYTE = $F421

SEND_BYTE_BIT = $F433

SEND_BYTE_ZERO = $F43E

SEND_BYTE_WAIT = $F444

SEND_BYTE_WAIT_LOOP = $F446

SEND_BYTE_LAST = $F451

SEND_BYTE_STOP = $F461

;; Jumps to the command's routine, COMMAND_INDEX in COMMAND_LOW and COMMAND_HIGH.
RUN_COMMAND = $F46B

;; Finds a sector's track and its number on the track.
;; In: FRAME_AUX1, FRAME_AUX2 = the sector, from 1
;; Out: TARGET_TRACK = the track, TARGET_SECTOR = the sector on it, from 1
;; Uses: A, Y, SECTOR_NUMBER, DIVISOR
FIND_SECTOR = $F47A

FIND_SECTOR_SINGLE = $F497

FIND_SECTOR_TRACK = $F499

FIND_SECTOR_FOUND = $F4A2

;; Takes Y from SECTOR_NUMBER, for FIND_SECTOR.
;; In: Y = the number to take
;; Out: TARGET_SECTOR = SECTOR_NUMBER's low byte before, carry = clear if Y was more than SECTOR_NUMBER
;; Uses: A, SECTOR_NUMBER, DIVISOR
;; Keeps: X, Y
SUBTRACT_TRACK = $F4A5

;; Read ('R'): reads a sector and sends Complete, or Error if it couldn't be read, and then BUFFER either way.
;; See: <READ_TARGET>, <FINISH>
COMMAND_READ_SECTOR = $F4B7

;; Reads the command's sector into BUFFER, in two tries. Between them it finds track 0 again if the sector wasn't found,
;; and otherwise moves the head half a track out and back, to settle it anew.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y
;; See: <READ_SECTOR>
READ_TARGET = $F4C0

READ_TARGET_TRY = $F4C9

READ_TARGET_READ = $F4CF

READ_TARGET_FAILED = $F4DE

READ_TARGET_NUDGE = $F4EF

READ_TARGET_END = $F511

;; Gets ready for a command that reads or writes a sector: takes it to have failed until it hasn't, finds its track and
;; sector, and runs the motor (in revisions K and L, only with a disk in).
;; Out: RESULT = RESULT_FAILED, COUNT = TRIES
;; Uses: A, X, Y
;; See: <FIND_SECTOR>, <KEEP_RUNNING>
START_DISK_COMMAND = $F512

START_DISK_COMMAND_END = $F520

;; Ends a command: keeps the controller's status for a Status command, sets or clears STATUS_FAILED, and sends Complete
;; or Error.
;; In: RESULT = the command's result
;; Uses: A, X, Y
FINISH = $F521

FINISH_FAILED = $F539

;; Reads the sector the controller is set up for into BUFFER, complementing each byte. The timer gives the controller an
;; index pulse every 236 ms: after five the controller stops looking for the sector. It starts again if a byte was lost.
;; Out: zero = set if the sector read well
;; Uses: A, X
READ_SECTOR = $F543

READ_SECTOR_BYTE = $F54F

READ_SECTOR_END = $F565

READ_SECTOR_INDEX = $F570

READ_SECTOR_ENDED = $F57E

;; Reads the next ID field into ID_FIELD, six bytes: the track, side, sector, length and CRC. Gives up after 131 ms.
;; Out: zero = set if one read well
;; Uses: A, X
READ_ID = $F58B

READ_ID_BYTE = $F597

READ_ID_END = $F5AB

READ_ID_NONE = $F5B6

;; Starts the RIOT's timer, clearing its interrupt, the controller's index pulse: A times 1,024 us until the next.
;; In: A = the time
;; Keeps: A, X, Y
START_TIMER = $F5BC

;; Put ('P'): writes a sector without checking it.
;; See: <WRITE_TARGET>, <FINISH>
COMMAND_PUT_SECTOR = $F5C3

;; Writes BUFFER to the command's sector.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y
;; See: <WRITE_TRIES>
WRITE_TARGET = $F5CA

;; Writes BUFFER to TARGET_SECTOR on TARGET_TRACK, in COUNT tries, finding track 0 again between them.
;; In: RESULT = RESULT_FAILED
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT
;; See: <WRITE_SECTOR>
WRITE_TRIES = $F5D3

WRITE_TRIES_WRITE = $F5D9

WRITE_TRIES_FAILED = $F5E8

WRITE_TRIES_END = $F5F2

;; Writes BUFFER, each byte complemented, to the sector the controller is set up for, as READ_SECTOR reads one.
;; Out: zero = set if the sector was written
;; Uses: A, X
;; See: <READ_SECTOR>
WRITE_SECTOR = $F5F3

WRITE_SECTOR_BYTE = $F5FF

WRITE_SECTOR_WAIT = $F603

WRITE_SECTOR_END = $F615

WRITE_SECTOR_INDEX = $F620

WRITE_SECTOR_ENDED = $F62E

;; Write ('W'): writes a sector and reads it back to check it.
;; See: <WRITE_TARGET>, <CHECK_SECTOR>, <FINISH>
COMMAND_WRITE_SECTOR = $F63C

COMMAND_WRITE_SECTOR_DONE = $F64A

;; Checks the sector just written against BUFFER, in COUNT tries.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, COUNT
;; See: <COMPARE_SECTOR>
CHECK_SECTOR = $F64E

CHECK_SECTOR_FAILED = $F65C

;; Reads the sector the controller is set up for, as READ_SECTOR does, comparing it with BUFFER. Stops at the first byte
;; that differs.
;; Out: zero = set if the sector read well and is BUFFER's, MISMATCH_INDEX = where it differed, if it did
;; Uses: A, X
;; See: <READ_SECTOR>
COMPARE_SECTOR = $F661

COMPARE_SECTOR_BYTE = $F66D

COMPARE_SECTOR_END = $F685

COMPARE_SECTOR_INDEX = $F690

COMPARE_SECTOR_DIFFERS = $F69E

COMPARE_SECTOR_ENDED = $F6A9

;; Status ('S'): sends the status block, four bytes: the drive's status, the controller's last, complemented, the time a
;; format may take, and 0.
;; See: <SEND_BYTES>
COMMAND_SEND_STATUS = $F6B6

COMMAND_SEND_STATUS_ENHANCED = $F6C7

COMMAND_SEND_STATUS_PROTECTED = $F6CB

COMMAND_SEND_STATUS_UNPROTECTED = $F6D4

COMMAND_SEND_STATUS_SEND = $F6D6

;; Format ('!'): formats the disk in single density, 18 sectors a track.
;; See: <FORMAT_SINGLE>, <FORMAT_REPLY>
COMMAND_FORMAT_SINGLE = $F6FF

;; Ends a format: reads every sector back, if the tracks were written, then sends Complete or Error and a list of bad
;; sectors: $FFFF, its end, with none. This drive names none: a failure's list starts with sector 0.
;; In: RESULT = the format's result
;; See: <CHECK_TRACKS>
FORMAT_REPLY = $F702

FORMAT_REPLY_ANSWER = $F709

FORMAT_REPLY_LIST = $F713

FORMAT_REPLY_SEND = $F722

;; Writes the 40 tracks in single density.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT
;; See: <WRITE_TRACK_SINGLE>
FORMAT_SINGLE = $F725

FORMAT_SINGLE_TRACK = $F734

FORMAT_SINGLE_FAILED = $F73D

FORMAT_SINGLE_WRITE = $F742

FORMAT_SINGLE_NEXT = $F756

;; Formats the track under the head in single density (FM): the odd sectors, then the even ones, each an ID field and
;; 128 bytes that read as $00.
;;
;; The timer gives the controller the index pulse that starts the track, and the next, 215 ms on, ends it: a little more
;; than a turn of the disk at 288 rpm, 208 ms, so the last gap closes over the first. If the controller ends the command
;; sooner, or a byte comes late, tries again, COUNT times.
;; In: FORMAT_ID = the last of the ID field's bytes in reverse, BUFFER_AFTER_CRC = the first of the data field's in
;;   reverse
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT, FORMAT_SECTOR
WRITE_TRACK_SINGLE = $F761

WRITE_TRACK_SINGLE_FIRST = $F76F

WRITE_TRACK_SINGLE_SECOND = $F777

WRITE_TRACK_SINGLE_START_GAP = $F786

WRITE_TRACK_SINGLE_INDEX_MARK = $F795

WRITE_TRACK_SINGLE_INDEX_GAP = $F7A3

WRITE_TRACK_SINGLE_TRY_AGAIN = $F7B2

WRITE_TRACK_SINGLE_SECTOR = $F7B5

WRITE_TRACK_SINGLE_SYNC = $F7B9

WRITE_TRACK_SINGLE_ID = $F7C8

WRITE_TRACK_SINGLE_ID_WAIT = $F7CA

WRITE_TRACK_SINGLE_ID_GAP = $F7DB

WRITE_TRACK_SINGLE_DATA = $F7EA

WRITE_TRACK_SINGLE_DATA_WAIT = $F7EC

WRITE_TRACK_SINGLE_MORE = $F800

WRITE_TRACK_SINGLE_GAP = $F80D

WRITE_TRACK_SINGLE_END = $F81D

WRITE_TRACK_SINGLE_FILL = $F821

WRITE_TRACK_SINGLE_ENDED = $F831

WRITE_TRACK_SINGLE_RESULT = $F83A

WRITE_TRACK_SINGLE_RETRY = $F845

WRITE_TRACK_SINGLE_FAILED = $F854

;; Format enhanced ($22): formats the disk in enhanced density, 26 sectors a track.
;; See: <FORMAT_ENHANCED>, <FORMAT_REPLY>
COMMAND_FORMAT_ENHANCED = $F859

;; Writes the 40 tracks in enhanced density.
;; Out: RESULT = 0, or RESULT_FAILED, negative = set if it failed
;; Uses: A, X, Y, COUNT
;; See: <WRITE_TRACK_ENHANCED>
FORMAT_ENHANCED = $F85F

FORMAT_ENHANCED_TRACK = $F86E

FORMAT_ENHANCED_FAILED = $F877

FORMAT_ENHANCED_WRITE = $F87C

FORMAT_ENHANCED_NEXT = $F890

;; Formats the track under the head in enhanced density (MFM), as WRITE_TRACK_SINGLE does in single.
;; In: FORMAT_ID = the last of the ID field's bytes in reverse, BUFFER_AFTER_CRC = the first of the data field's in
;;   reverse
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT, FORMAT_SECTOR
;; See: <WRITE_TRACK_SINGLE>
WRITE_TRACK_ENHANCED = $F89B

WRITE_TRACK_ENHANCED_FIRST = $F8A9

WRITE_TRACK_ENHANCED_SECOND = $F8B4

WRITE_TRACK_ENHANCED_START_GAP = $F8C1

WRITE_TRACK_ENHANCED_START_GAP2 = $F8CE

WRITE_TRACK_ENHANCED_INDEX_SYNC = $F8DF

WRITE_TRACK_ENHANCED_INDEX_SYNC2 = $F8F0

WRITE_TRACK_ENHANCED_INDEX_MARK = $F8FF

WRITE_TRACK_ENHANCED_INDEX_GAP = $F90D

WRITE_TRACK_ENHANCED_TRY_AGAIN = $F91C

WRITE_TRACK_ENHANCED_SECTOR = $F91F

WRITE_TRACK_ENHANCED_SYNC = $F923

WRITE_TRACK_ENHANCED_ID_SYNC = $F934

WRITE_TRACK_ENHANCED_ID = $F943

WRITE_TRACK_ENHANCED_ID_WAIT = $F945

WRITE_TRACK_ENHANCED_ID_GAP = $F956

WRITE_TRACK_ENHANCED_DATA_SYNC = $F967

WRITE_TRACK_ENHANCED_DATA_SYNC2 = $F978

WRITE_TRACK_ENHANCED_DATA = $F987

WRITE_TRACK_ENHANCED_DATA_WAIT = $F989

WRITE_TRACK_ENHANCED_GAP = $F9A2

WRITE_TRACK_ENHANCED_GAP2 = $F9B3

WRITE_TRACK_ENHANCED_END = $F9C3

WRITE_TRACK_ENHANCED_FILL = $F9C7

WRITE_TRACK_ENHANCED_ENDED = $F9D7

WRITE_TRACK_ENHANCED_RESULT = $F9E0

WRITE_TRACK_ENHANCED_RETRY = $F9EB

WRITE_TRACK_ENHANCED_FAILED = $F9FA

;; The order a format writes a track's sectors in: the odd ones, then the even ones, ended by a byte over 127. Single
;; density leaves out those past 18, the last four of each half.
FORMAT_ORDER = $F9FF

;; Gets ready to write the tracks: runs the motor, finds track 0, lays out the bytes of a sector's ID and data fields,
;; last first, and starts the timer for the first index pulse.
;; Uses: A, X, Y
START_FORMAT = $FA1A

START_FORMAT_FILL = $FA28

START_FORMAT_ID = $FA3B

;; Reads back every sector of the disk after a format, from track 39 to track 0, each in two tries.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT, ORDER_INDEX, SINGLE_DENSITY
;; See: <READ_SECTOR>
CHECK_TRACKS = $FA4A

CHECK_TRACKS_TRACK = $FA56

CHECK_TRACKS_SECTOR = $FA63

CHECK_TRACKS_LAST = $FA71

CHECK_TRACKS_READ = $FA75

CHECK_TRACKS_TRY = $FA88

CHECK_TRACKS_FAILED = $FA99

CHECK_TRACKS_RESULT = $FA9B

CHECK_TRACKS_NEXT_TRACK = $FAA3

;; Diagnose ($23): runs the test the command's data frame names in its first byte (DIAGNOSE_WHICH), or, for 0, 1 and $82
;; to $FF, keeps it for the next Diagnose Result command to run.
;; See: <FINISH>, <BURN_IN>, <COMMAND_DIAGNOSE_RESULT>
COMMAND_DIAGNOSE = $FAAB

COMMAND_DIAGNOSE_OTHERS = $FAC6

COMMAND_DIAGNOSE_BURN_IN = $FAD2

COMMAND_DIAGNOSE_SEEK = $FADC

COMMAND_DIAGNOSE_FAILED = $FAE5

COMMAND_DIAGNOSE_KEEP = $FAEB

COMMAND_DIAGNOSE_GOOD = $FAED

COMMAND_DIAGNOSE_END = $FAF1

;; Burn-in: formats the disk in enhanced density and then writes, reads and compares it with two patterns, over and
;; over, for the number of passes the data frame gives, keeping a count of each sector's errors on the disk itself
;; (LOG_ERROR). It has answered Complete already, and never talks to the computer again until it's done; then it goes
;; back to IDLE. If the disk can't be formatted, it goes to FAILED_BLINK.
;;
;; Each pass writes and reads the tracks from outside in and from inside out, then from both ends by turns in to the
;; middle: long seeks as well as short.
;; In: DIAGNOSE_VALUE = the passes, low byte first (256 too many run if that is 0), DIAGNOSE_HEADER = ten bytes to keep
;;   in the log
;; See: <START_LOG>, <WRITE_TRACK_TEST>, <READ_TRACK_TEST>
BURN_IN = $FAF6

BURN_IN_COPY = $FB07

BURN_IN_PASS = $FB1D

BURN_IN_LOG_PASS = $FB58

;; Ends a burn-in: resets the stack, finds track 0 and goes back to IDLE.
BURN_IN_END = $FB68

;; Turns the motor on and off every two seconds, for good: the light on the front follows it.
FAILED_BLINK = $FB76

;; Reads the tracks in pairs from both ends, 39 and 0 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
READ_PAIRS_IN = $FB86

READ_PAIRS_IN_LOOP = $FB92

;; Reads the tracks in pairs from both ends, 0 and 39 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
READ_PAIRS_FROM_0 = $FB9E

READ_PAIRS_FROM_0_LOOP = $FBAA

;; Writes the tracks in pairs from both ends, 39 and 0 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
WRITE_PAIRS_IN = $FBB6

WRITE_PAIRS_IN_LOOP = $FBC2

;; Writes the tracks in pairs from both ends, 0 and 39 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
WRITE_PAIRS_FROM_0 = $FBCE

WRITE_PAIRS_FROM_0_LOOP = $FBDA

;; Diagnose's seek: moves the head to the track the data frame gives.
;; Out: carry = set for a track from 40 to 167, clear for the others: 168 to 255 are less than 40 as signed bytes
;; Uses: A, X, Y
DIAGNOSE_SEEK_TRACK = $FBE6

DIAGNOSE_SEEK_TRACK_BAD = $FBF3

;; Reads FIRST_TRACK and then SECOND_TRACK.
;; Uses: A, X, Y
;; See: <READ_TRACK_TEST>
READ_PAIR = $FBF5

;; Writes FIRST_TRACK and then SECOND_TRACK.
;; Uses: A, X, Y
;; See: <WRITE_TRACK_TEST>
WRITE_PAIR = $FC04

;; Diagnose's step: steps the head half a track in the direction the data frame gives, IN or OUT.
;; Uses: A, X, Y
DIAGNOSE_STEP_ONCE = $FC13

;; Clears the burn-in's log, sectors 1 and 3 of every track, and writes its header in sector 1 of track 0: the ten bytes
;; the data frame gave, the passes done, and the passes wanted.
;; See: <LOG_ERROR>
START_LOG = $FC1B

START_LOG_TRACK = $FC25

START_LOG_HEADER = $FC45

;; Fills BUFFER with the pattern in use, after the log used it.
;; Uses: A, X, Y
FILL_PATTERN = $FC5E

FILL_PATTERN_SECOND = $FC65

;; Reads the log sector that has the current sector's record into BUFFER: sector 1 for sectors 1 to 15, sector 3 for 16
;; to 26, each with 8 bytes a sector. If it doesn't read, tries once more; if it isn't found while a sector that wasn't
;; found is being logged, finds track 0 first, and the error becomes ERROR_LOG_LOST. If it still doesn't read, the
;; burn-in ends.
;; In: FDC_SECTOR = the sector
;; Out: LOG_POINTER = the record in BUFFER, TARGET_SECTOR = the log's sector
;; Uses: A, X, Y, COUNT
READ_LOG = $FC68

READ_LOG_HIGH = $FC74

READ_LOG_SECTOR = $FC79

READ_LOG_READ = $FC8D

READ_LOG_GIVE_UP = $FCA0

READ_LOG_FIND = $FCA3

READ_LOG_END = $FCBC

;; Fills BUFFER with the first pattern, $6D and $B6 by turns, which reads $6DB6... : single gaps between ones, and
;; double.
;; Uses: A, X, Y, BURN_IN_PATTERN
PATTERN1 = $FCBD

;; Fills BUFFER with the second pattern, $DB and $66 by turns.
;; Uses: A, X, Y, BURN_IN_PATTERN
PATTERN2 = $FCC8

;; Fills BUFFER with two bytes by turns.
;; In: A = the first, Y = the second
;; Out: X = 128
;; Keeps: A, Y
FILL_BUFFER = $FCD0

FILL_BUFFER_LOOP = $FCD2

;; Counts an error of a burn-in in the current sector's record: its kind's bit in the record's first byte (ERROR_...),
;; and one more in that kind's count, for all but lost data. A count that passes 127 goes to FAILED.
;;
;; A sector that isn't found is written again, if it was being read, and tried once more before it counts; when that
;; write fails, it counts at once, though before revision K the sector is tried again all the same.
;; In: WRITING = $FF for a write, 0 for a read, Y = the caller's place in FORMAT_ORDER, NOT_FOUND_ONCE = 0 for the
;;   sector's first error
;; Out: TRY_AGAIN = $FF for the caller to try the sector again, or 0
;; Uses: A, X
;; Keeps: Y
;; See: <READ_LOG>
LOG_ERROR = $FCDB

LOG_ERROR_NOT_FOUND_READ = $FCF4

LOG_ERROR_NOT_FOUND = $FCF6

LOG_ERROR_FIRST = $FCF9

LOG_ERROR_AGAIN = $FD08

LOG_ERROR_FOUND = $FD0B

LOG_ERROR_NOT_CRC = $FD15

LOG_ERROR_MISMATCH = $FD1F

LOG_ERROR_MISMATCH_ONCE = $FD27

LOG_ERROR_RECORD = $FD29

LOG_ERROR_FLAG = $FD2D

LOG_ERROR_INDEX = $FD5B

LOG_ERROR_COUNT = $FD65

LOG_ERROR_WRITE = $FD6F

LOG_ERROR_END = $FD77

;; Writes BUFFER to TARGET_SECTOR on TARGET_TRACK and checks it, two tries for each.
;; Out: RESULT = 0 or RESULT_FAILED, negative = set if it failed
;; Uses: A, X, Y, COUNT
;; See: <WRITE_TRIES>, <CHECK_SECTOR>
WRITE_AND_CHECK = $FD7D

WRITE_AND_CHECK_END = $FD99

;; Waits for sector 1 to pass, steps in to the next track and reads the first ID field that comes, which should be of a
;; sector numbered no higher than TARGET_SECTOR: how long a seek of one track takes.
;; Out: carry = set if the ID field didn't read, or came too late
;; Uses: A, X, Y
CHECK_NEXT_ID = $FD9A

CHECK_NEXT_ID_BYTE = $FDB0

CHECK_NEXT_ID_END = $FDC4

CHECK_NEXT_ID_BAD = $FDD6

CHECK_NEXT_ID_GOOD = $FDD8

;; Diagnose's seek time test: CHECK_NEXT_ID on every track from track 0 in.
;; In: TARGET_SECTOR = the highest number of a sector that may come first
;; Out: carry = set if a track failed
;; Uses: A, X, Y
DIAGNOSE_NEXT_IDS = $FDDA

DIAGNOSE_NEXT_IDS_END = $FDE6

;; Reads every track from track 0 in.
;; Uses: A, X, Y, TRACKS_LEFT
;; See: <READ_TRACK_TEST>
READ_TRACKS_IN = $FDE7

READ_TRACKS_IN_LOOP = $FDEF

;; Reads every track from track 39 out.
;; Uses: A, X, Y
;; See: <READ_TRACK_TEST>
READ_TRACKS_OUT = $FDF9

READ_TRACKS_OUT_LOOP = $FDFD

;; Writes every track from track 0 in.
;; Uses: A, X, Y, TRACKS_LEFT
;; See: <WRITE_TRACK_TEST>
WRITE_TRACKS_IN = $FE05

WRITE_TRACKS_IN_LOOP = $FE0D

;; Writes every track from track 39 out.
;; Uses: A, X, Y
;; See: <WRITE_TRACK_TEST>
WRITE_TRACKS_OUT = $FE17

WRITE_TRACKS_OUT_LOOP = $FE1B

;; Reads TARGET_TRACK's sectors, but for the log's two, and compares them with BUFFER, logging the errors. A sector that
;; differs with no error the controller saw is read up to five times more, to tell an error of the read from one on the
;; disk.
;; Uses: A, X, Y, COUNT
;; See: <COMPARE_SECTOR>, <LOG_ERROR>
READ_TRACK_TEST = $FE23

READ_TRACK_TEST_NEXT = $FE2C

READ_TRACK_TEST_SECTOR = $FE30

READ_TRACK_TEST_AGAIN = $FE49

READ_TRACK_TEST_ONCE = $FE60

READ_TRACK_TEST_LOG = $FE64

READ_TRACK_TEST_END = $FE6F

;; Writes BUFFER to TARGET_TRACK's sectors, but for the log's two, logging the errors, then reads them
;; (READ_TRACK_TEST).
;; Uses: A, X, Y, COUNT
;; See: <WRITE_SECTOR>, <LOG_ERROR>
WRITE_TRACK_TEST = $FE70

WRITE_TRACK_TEST_NEXT = $FE79

WRITE_TRACK_TEST_SECTOR = $FE7D

;; Diagnose Result ($24): runs the speed test the last Diagnose command named, and sends BUFFER, with the test's count
;; in its first two bytes and, after DISK_SPEED, the firmware's revision in its last three. SPIN_UP_TIME reads an ID
;; field over those.
;; See: <DISK_SPEED>, <SPIN_UP_TIME>
COMMAND_DIAGNOSE_RESULT = $FE96

;; Ends Diagnose Result with Error.
;; See: <DIAGNOSE_ANSWER>
DIAGNOSE_FAILED = $FEB9

;; Ends Diagnose Result with Complete.
;; See: <DIAGNOSE_ANSWER>
DIAGNOSE_GOOD = $FEC1

;; Stops the controller and sends Complete or Error, and BUFFER.
;; In: RESULT = the test's result
DIAGNOSE_ANSWER = $FEC7

;; Times a turn of the disk, from one passing of sector 1 to the next, in units of 100 us: about 2,083 at 288 rpm.
;; Out: SPEED_COUNT = the count
;; See: <WAIT_FOR_SECTOR1>, <TIME_SECTOR1>
DISK_SPEED = $FED2

;; Times the motor's start: stops it for five seconds, starts it, and counts periods of a little over 1,024 us until
;; an ID field of track 20, where it moved the head, reads well. After 65,536 the test fails.
;; Out: SPEED_COUNT = the count
;; See: <DIAGNOSE_ANSWER>
SPIN_UP_TIME = $FEDF

SPIN_UP_TIME_TICK = $FEFD

SPIN_UP_TIME_WAIT = $FF02

SPIN_UP_TIME_BYTE = $FF1A

SPIN_UP_TIME_TAKE = $FF1F

SPIN_UP_TIME_END = $FF29

SPIN_UP_TIME_AGAIN = $FF34

SPIN_UP_TIME_ID = $FF3D

SPIN_UP_TIME_LAST_TICK = $FF42

;; Waits for sector 1's data to come round.
;; Out: carry = set if it didn't in 236 ms
;; Uses: A, X
WAIT_FOR_SECTOR1 = $FF4D

WAIT_FOR_SECTOR1_WAIT = $FF5F

WAIT_FOR_SECTOR1_NONE = $FF74

;; Counts units of 100 us until sector 1's data comes round.
;; Out: SPEED_COUNT = the count, carry = set if 65,536 passed
;; Uses: A, Y
TIME_SECTOR1 = $FF76

TIME_SECTOR1_LOOP = $FF85

TIME_SECTOR1_FOUND = $FF9D

;; Stops the controller and turns the stepper's phases off, then blinks the motor (FAILED_BLINK) until the drive is
;; switched off: where BRK goes, from a test at reset that fails, a head that doesn't find track 0 and an error count
;; that's full.
FAILED = $FF9F

;; The commands' routines, low bytes, in the order of COMMANDS.
COMMAND_LOW = $FFE0

;; The commands' routines, high bytes, in the order of COMMANDS.
COMMAND_HIGH = $FFE8

;; The firmware's revision, as Diagnose Result sends it after DISK_SPEED, three bytes: its letter and the NMI vector's
;; two, which the 6507 doesn't have. Revisions H and J start a byte early, at a byte of the filling.
REVISION = $FFF8

