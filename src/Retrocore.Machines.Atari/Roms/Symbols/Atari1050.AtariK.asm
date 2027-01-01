; rom: $F000-$FFFF sha256=b01c449440652d4a2bd5aa1f6dffe76404344af69e5a91b65ba5c87bc916fe16
; rom: $F000-$FFFF sha256=a4556b0eb2e3719d4e83c6286e2c2d2a2e400f804d8d1dc53295b9c6c60e2ea4
; data: $F000-$F012
; data: $FA07-$FA21
; data: $FFD7-$FFFF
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

RESET_BAD = $F09D

RESET_RAM_FILL = $F09E

RESET_RAM_FILL_BYTE = $F0A0

RESET_RAM_TEST = $F0A6

RESET_RAM_CLEAR = $F0AF

;; Waits for commands: follows the diskette enable switch, runs a command that arrives, and stops the motor when it has
;; run some seven seconds with none.
;; See: <FOLLOW_READY>, <POLL>, <KEEP_RUNNING>
IDLE = $F0D7

IDLE_WAIT = $F0E6

;; Looks at the controller's READY, the diskette enable switch. When a disk has gone in, runs the motor and tells its
;; density; when it has come out, stops the motor.
;; Uses: A, X, Y
;; See: <FIND_DENSITY>, <MOTOR_OFF>
FOLLOW_READY = $F0F7

FOLLOW_READY_CHANGED = $F102

FOLLOW_READY_CLOSED = $F10D

FOLLOW_READY_DONE = $F113

;; Stops the motor and turns the stepper's phases off.
;; Uses: A
;; Keeps: X, Y
MOTOR_OFF = $F119

;; Runs the motor, holds the head with the phase it was left on, and waits half a second for the disk's speed.
;; Uses: A, X, Y, DELAY_TENTHS, DELAY_QUARTERS
MOTOR_ON = $F130

;; Tells the disk's density: reads an ID field on track 0 in enhanced density, twice if need be, and takes the disk to
;; be single density if neither works. Leaves the controller in the disk's density, and the drive's status showing it.
;; Uses: A, X, Y
;; See: <READ_ID>
FIND_DENSITY = $F155

FIND_DENSITY_ENHANCED = $F179

;; Runs the motor if it's stopped, and starts its seven seconds again.
;; Uses: A, X, Y
;; See: <IDLE>
KEEP_RUNNING = $F180

KEEP_RUNNING_CLEAR = $F18A

;; Waits X times 100 us.
;; In: X = the count (0 for 256)
;; Out: X = 0, Y = 0
;; Keeps: A
DELAY = $F191

DELAY_LOOP = $F193

;; Waits X times 100 ms.
;; In: X = the count
;; Out: X = 0, Y = 0
;; Uses: DELAY_TENTHS, DELAY_QUARTERS
;; Keeps: A
LONG_DELAY = $F19C

LONG_DELAY_TENTH = $F19E

LONG_DELAY_QUARTER = $F1A2

;; Waits 5 cycles for each of Y.
;; In: Y = the count
;; Out: Y = 0
;; Keeps: A, X
SHORT_DELAY = $F1B0

;; Finds track 0 at reset: steps in ten tracks first, in case the head is against its stop, then goes on into
;; FIND_TRACK0.
;; Uses: A, X, Y
FIND_TRACK0_FROM_STOP = $F1B4

;; Finds track 0: steps the head out while the controller's status shows the track 0 line, then on until the phase that
;; holds track 0 is on, and sets the controller's track register to 0.
;;
;; The sensor's light is cut off at track 0, so the line is asserted (the status bit set) while the head is anywhere
;; else.
;; Out: A = 0, X = 0, Y = 0
;; Uses: STEP_DIRECTION, STEPS_TAKEN, STEPS_LEFT
;; See: <STEP>
FIND_TRACK0 = $F1B9

FIND_TRACK0_OUT = $F1C9

FIND_TRACK0_PHASE = $F1D6

FIND_TRACK0_DONE = $F1E2

;; Steps the head half a track in STEP_DIRECTION and waits 10 ms for it. A 120th step since STEPS_TAKEN was cleared, or
;; a step with the motor stopped, goes to FAILED.
;; Out: X = 0, Y = 0
;; Uses: A
;; See: <STEP_PHASES>
STEP = $F1EF

;; Turns the stepper's next phase on: one phase at a time holds the head, two to a track, and each pulls it half a track
;; from the last. The table's order is out, so the index goes down to step in.
;; In: STEP_DIRECTION = IN or OUT
;; Uses: A, X, Y
STEP_PHASES = $F1FA

STEP_PHASES_FAILED = $F209

STEP_PHASES_NEXT = $F20A

STEP_PHASES_IN = $F21F

STEP_PHASES_SET = $F224

;; Moves the head to TARGET_TRACK.
;;
;; The last half steps are always outward, so that play in the mechanism leaves the head in the same place from either
;; side: a seek in goes half a track too far and comes back. From track 20 in, the controller's write precompensation
;; goes on.
;; Out: zero = set if the head got there
;; Uses: A, X, Y, STEP_DIRECTION, STEPS_TAKEN, STEPS_LEFT
;; See: <STEP>
SEEK = $F231

;; Moves the head by a number of tracks, for SEEK and FIND_TRACK0_FROM_STOP. A distance of 60 tracks or more, which only
;; Diagnose can ask for, goes to FAILED (STEPS_LIMIT), but one of 64 or more finds track 0 again and leaves RESULT
;; failed.
;; In: A = the tracks, positive for in, with its sign in the flags
;; Out: X = 0, Y = 0
SEEK_BY = $F23D

SEEK_BY_OUT = $F243

SEEK_BY_DOUBLE = $F24A

SEEK_BY_STEPS = $F255

SEEK_BY_STEP = $F25D

SEEK_BY_THERE = $F280

SEEK_BY_OUTER = $F290

SEEK_BY_SETTLE = $F295

;; Stops the controller's command as FDC_STOP does, twice, so that the second leaves the status of a type I command.
;; Out: A = 1, X = 0
;; Keeps: Y
;; See: <FDC_STOP>
FDC_STOP_TWICE = $F29D

;; Ends the controller's command, if one is running, and waits until it isn't busy.
;; Out: A = 1, X = 0
;; Keeps: Y
FDC_STOP = $F2A0

FDC_STOP_WAIT = $F2A7

FDC_STOP_BUSY = $F2AC

;; Runs a command if the computer is on and holds the command line: receives the command frame, checks it, answers it,
;; takes the data frame that comes with some commands, and runs the command. A frame for another drive is let go by, and
;; one with a bad checksum gets no answer.
;; Uses: A, X, Y
;; See: <RECEIVE_COMMAND>, <CHECK_COMMAND>, <RUN_COMMAND>
POLL = $F2B2

POLL_NONE = $F2BB

POLL_FRAME = $F2BC

POLL_ACCEPT = $F2D7

POLL_ACKNOWLEDGE = $F2F2

POLL_RUN = $F2F5

POLL_DONE = $F2FE

POLL_CLEAR = $F302

;; Checks the command frame: its drive number against the switches, its command against COMMANDS, and, for a read or
;; write, its sector number, 1 to 720 or 1,040 as the disk's density has it.
;; Out: RESULT = RESULT_FAILED for another drive, RESULT_REFUSED for a command or sector this drive hasn't,
;;   RESULT_DATA_FOLLOWS or 0, COMMAND_INDEX = the command's place in COMMANDS
;; Uses: A, X, Y
CHECK_COMMAND = $F308

CHECK_COMMAND_FIND = $F319

CHECK_COMMAND_FOUND = $F323

CHECK_COMMAND_ENHANCED = $F33D

CHECK_COMMAND_COMPARE = $F341

CHECK_COMMAND_GOOD = $F34A

CHECK_COMMAND_DATA = $F35F

CHECK_COMMAND_SET = $F361

CHECK_COMMAND_OTHER_DRIVE = $F364

CHECK_COMMAND_REFUSE = $F369

;; Sends ACK: the frame is taken.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_ACK = $F36E

;; Sends NAK: the frame is refused.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_NAK = $F374

;; Sends Complete: the command succeeded.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_COMPLETE = $F37A

;; Sends Error: the command failed.
;; Uses: Y
;; Keeps: A, X
;; See: <SEND_BYTE>
SEND_ERROR = $F380

;; Receives a byte from the computer: waits for its start bit, then samples each bit near its middle, every 53 cycles:
;; 52.1 is 19,200 baud. When the timer runs out before the start bit comes, drops the return address and ends
;; RECEIVE_FRAME instead.
;; Out: A = the byte, Y = the byte
;; Keeps: X
;; Uses: SAVED_X
;; See: <RECEIVE_FRAME>
RECEIVE_BYTE = $F386

RECEIVE_BYTE_START = $F388

RECEIVE_BYTE_START_WAIT = $F397

RECEIVE_BYTE_BIT = $F39A

RECEIVE_BYTE_BIT_WAIT = $F39C

RECEIVE_BYTE_ONE = $F3AA

RECEIVE_BYTE_SHIFT = $F3AC

RECEIVE_BYTE_TIMEOUT = $F3B3

;; Receives the command frame into FRAME_DEVICE to FRAME_AUX2, and waits for the command line to go up.
;; Out: RESULT = 0, or RESULT_REFUSED for a frame that didn't come whole
;; Uses: A, X, Y, COUNT, CHECKSUM
RECEIVE_COMMAND = $F3B8

RECEIVE_COMMAND_LINE = $F3C1

;; Receives a data frame into BUFFER, and waits 0.9 ms before it can be answered.
;; Out: RESULT = 0, or RESULT_REFUSED for a frame that didn't come whole
;; Uses: A, X, Y, COUNT, CHECKSUM
RECEIVE_DATA = $F3C7

;; Receives COUNT bytes and their checksum, the sum of the bytes with each carry added back, all within 261 ms.
;; In: X = where the bytes go, in page 0, COUNT = how many
;; Out: RESULT = 0, or RESULT_REFUSED for a bad checksum or a frame that didn't come whole
;; Uses: A, Y, COUNT, CHECKSUM
RECEIVE_FRAME = $F3D6

RECEIVE_FRAME_BYTE = $F3DF

RECEIVE_FRAME_BAD = $F3FD

RECEIVE_FRAME_END = $F3FF

;; Sends COUNT bytes and their checksum to the computer.
;; In: X = where the bytes are, in page 0, COUNT = how many
;; Uses: A, X, Y, COUNT
;; See: <SEND_BYTE>
SEND_BYTES = $F405

SEND_BYTES_LOOP = $F407

;; Sends BUFFER's 128 bytes as a data frame.
;; Uses: A, X, Y, COUNT
;; See: <SEND_BYTES>
SEND_BUFFER = $F41B

;; Sends a byte to the computer: a start bit and the 8 bits from bit 0, 51 or 52 cycles each (52.1 is 19,200 baud),
;; and a stop bit, which lasts until the next byte, at least the 41 cycles left here.
;; In: Y = the byte
;; Keeps: A, X
;; Uses: Y, SEND_BITS, SAVED_A, SAVED_X
SEND_BYTE = $F424

SEND_BYTE_BIT = $F436

SEND_BYTE_ZERO = $F441

SEND_BYTE_WAIT = $F447

SEND_BYTE_WAIT_LOOP = $F449

SEND_BYTE_LAST = $F454

SEND_BYTE_STOP = $F464

;; Jumps to the command's routine, COMMAND_INDEX in COMMAND_LOW and COMMAND_HIGH.
RUN_COMMAND = $F46E

;; Finds a sector's track and its number on the track.
;; In: FRAME_AUX1, FRAME_AUX2 = the sector, from 1
;; Out: TARGET_TRACK = the track, TARGET_SECTOR = the sector on it, from 1
;; Uses: A, Y, SECTOR_NUMBER, DIVISOR
FIND_SECTOR = $F47D

FIND_SECTOR_SINGLE = $F49A

FIND_SECTOR_TRACK = $F49C

FIND_SECTOR_FOUND = $F4A5

;; Takes Y from SECTOR_NUMBER, for FIND_SECTOR.
;; In: Y = the number to take
;; Out: TARGET_SECTOR = SECTOR_NUMBER's low byte before, carry = clear if Y was more than SECTOR_NUMBER
;; Uses: A, SECTOR_NUMBER, DIVISOR
;; Keeps: X, Y
SUBTRACT_TRACK = $F4A8

;; Read ('R'): reads a sector and sends Complete, or Error if it couldn't be read, and then BUFFER either way.
;; See: <READ_TARGET>, <FINISH>
COMMAND_READ_SECTOR = $F4BA

;; Reads the command's sector into BUFFER, in two tries. Between them it finds track 0 again if the sector wasn't found,
;; and otherwise moves the head half a track out and back, to settle it anew.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y
;; See: <READ_SECTOR>
READ_TARGET = $F4C3

READ_TARGET_TRY = $F4CC

READ_TARGET_READ = $F4D2

READ_TARGET_FAILED = $F4E1

READ_TARGET_NUDGE = $F4F2

READ_TARGET_END = $F514

;; Gets ready for a command that reads or writes a sector: takes it to have failed until it hasn't, finds its track and
;; sector, and runs the motor (in revisions K and L, only with a disk in).
;; Out: RESULT = RESULT_FAILED, COUNT = TRIES
;; Uses: A, X, Y
;; See: <FIND_SECTOR>, <KEEP_RUNNING>
START_DISK_COMMAND = $F515

START_DISK_COMMAND_END = $F528

;; Ends a command: keeps the controller's status for a Status command, sets or clears STATUS_FAILED, and sends Complete
;; or Error.
;; In: RESULT = the command's result
;; Uses: A, X, Y
FINISH = $F529

FINISH_FAILED = $F541

;; Reads the sector the controller is set up for into BUFFER, complementing each byte. The timer gives the controller an
;; index pulse every 236 ms: after five the controller stops looking for the sector. It starts again if a byte was lost.
;; Out: zero = set if the sector read well
;; Uses: A, X
READ_SECTOR = $F54B

READ_SECTOR_BYTE = $F557

READ_SECTOR_END = $F56D

READ_SECTOR_INDEX = $F578

READ_SECTOR_ENDED = $F586

;; Reads the next ID field into ID_FIELD, six bytes: the track, side, sector, length and CRC. Gives up after 131 ms.
;; Out: zero = set if one read well
;; Uses: A, X
READ_ID = $F593

READ_ID_BYTE = $F59F

READ_ID_END = $F5B3

READ_ID_NONE = $F5BE

;; Starts the RIOT's timer, clearing its interrupt, the controller's index pulse: A times 1,024 us until the next.
;; In: A = the time
;; Keeps: A, X, Y
START_TIMER = $F5C4

;; Put ('P'): writes a sector without checking it.
;; See: <WRITE_TARGET>, <FINISH>
COMMAND_PUT_SECTOR = $F5CB

;; Writes BUFFER to the command's sector.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y
;; See: <WRITE_TRIES>
WRITE_TARGET = $F5D2

;; Writes BUFFER to TARGET_SECTOR on TARGET_TRACK, in COUNT tries, finding track 0 again between them.
;; In: RESULT = RESULT_FAILED
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT
;; See: <WRITE_SECTOR>
WRITE_TRIES = $F5DB

WRITE_TRIES_WRITE = $F5E1

WRITE_TRIES_FAILED = $F5F0

WRITE_TRIES_END = $F5FA

;; Writes BUFFER, each byte complemented, to the sector the controller is set up for, as READ_SECTOR reads one.
;; Out: zero = set if the sector was written
;; Uses: A, X
;; See: <READ_SECTOR>
WRITE_SECTOR = $F5FB

WRITE_SECTOR_BYTE = $F607

WRITE_SECTOR_WAIT = $F60B

WRITE_SECTOR_END = $F61D

WRITE_SECTOR_INDEX = $F628

WRITE_SECTOR_ENDED = $F636

;; Write ('W'): writes a sector and reads it back to check it.
;; See: <WRITE_TARGET>, <CHECK_SECTOR>, <FINISH>
COMMAND_WRITE_SECTOR = $F644

COMMAND_WRITE_SECTOR_DONE = $F652

;; Checks the sector just written against BUFFER, in COUNT tries.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, COUNT
;; See: <COMPARE_SECTOR>
CHECK_SECTOR = $F656

CHECK_SECTOR_FAILED = $F664

;; Reads the sector the controller is set up for, as READ_SECTOR does, comparing it with BUFFER. Stops at the first byte
;; that differs.
;; Out: zero = set if the sector read well and is BUFFER's, MISMATCH_INDEX = where it differed, if it did
;; Uses: A, X
;; See: <READ_SECTOR>
COMPARE_SECTOR = $F669

COMPARE_SECTOR_BYTE = $F675

COMPARE_SECTOR_END = $F68D

COMPARE_SECTOR_INDEX = $F698

COMPARE_SECTOR_DIFFERS = $F6A6

COMPARE_SECTOR_ENDED = $F6B1

;; Status ('S'): sends the status block, four bytes: the drive's status, the controller's last, complemented, the time a
;; format may take, and 0.
;; See: <SEND_BYTES>
COMMAND_SEND_STATUS = $F6BE

COMMAND_SEND_STATUS_ENHANCED = $F6CF

COMMAND_SEND_STATUS_PROTECTED = $F6D3

COMMAND_SEND_STATUS_UNPROTECTED = $F6DC

COMMAND_SEND_STATUS_SEND = $F6DE

;; Format ('!'): formats the disk in single density, 18 sectors a track.
;; See: <FORMAT_SINGLE>, <FORMAT_REPLY>
COMMAND_FORMAT_SINGLE = $F707

;; Ends a format: reads every sector back, if the tracks were written, then sends Complete or Error and a list of bad
;; sectors: $FFFF, its end, with none. This drive names none: a failure's list starts with sector 0.
;; In: RESULT = the format's result
;; See: <CHECK_TRACKS>
FORMAT_REPLY = $F70A

FORMAT_REPLY_ANSWER = $F711

FORMAT_REPLY_LIST = $F71B

FORMAT_REPLY_SEND = $F72A

;; Writes the 40 tracks in single density.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT
;; See: <WRITE_TRACK_SINGLE>
FORMAT_SINGLE = $F72D

FORMAT_SINGLE_TRACK = $F73C

FORMAT_SINGLE_FAILED = $F745

FORMAT_SINGLE_WRITE = $F74A

FORMAT_SINGLE_NEXT = $F75E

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
WRITE_TRACK_SINGLE = $F769

WRITE_TRACK_SINGLE_FIRST = $F777

WRITE_TRACK_SINGLE_SECOND = $F77F

WRITE_TRACK_SINGLE_START_GAP = $F78E

WRITE_TRACK_SINGLE_INDEX_MARK = $F79D

WRITE_TRACK_SINGLE_INDEX_GAP = $F7AB

WRITE_TRACK_SINGLE_TRY_AGAIN = $F7BA

WRITE_TRACK_SINGLE_SECTOR = $F7BD

WRITE_TRACK_SINGLE_SYNC = $F7C1

WRITE_TRACK_SINGLE_ID = $F7D0

WRITE_TRACK_SINGLE_ID_WAIT = $F7D2

WRITE_TRACK_SINGLE_ID_GAP = $F7E3

WRITE_TRACK_SINGLE_DATA = $F7F2

WRITE_TRACK_SINGLE_DATA_WAIT = $F7F4

WRITE_TRACK_SINGLE_MORE = $F808

WRITE_TRACK_SINGLE_GAP = $F815

WRITE_TRACK_SINGLE_END = $F825

WRITE_TRACK_SINGLE_FILL = $F829

WRITE_TRACK_SINGLE_ENDED = $F839

WRITE_TRACK_SINGLE_RESULT = $F842

WRITE_TRACK_SINGLE_RETRY = $F84D

WRITE_TRACK_SINGLE_FAILED = $F85C

;; Format enhanced ($22): formats the disk in enhanced density, 26 sectors a track.
;; See: <FORMAT_ENHANCED>, <FORMAT_REPLY>
COMMAND_FORMAT_ENHANCED = $F861

;; Writes the 40 tracks in enhanced density.
;; Out: RESULT = 0, or RESULT_FAILED, negative = set if it failed
;; Uses: A, X, Y, COUNT
;; See: <WRITE_TRACK_ENHANCED>
FORMAT_ENHANCED = $F867

FORMAT_ENHANCED_TRACK = $F876

FORMAT_ENHANCED_FAILED = $F87F

FORMAT_ENHANCED_WRITE = $F884

FORMAT_ENHANCED_NEXT = $F898

;; Formats the track under the head in enhanced density (MFM), as WRITE_TRACK_SINGLE does in single.
;; In: FORMAT_ID = the last of the ID field's bytes in reverse, BUFFER_AFTER_CRC = the first of the data field's in
;;   reverse
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT, FORMAT_SECTOR
;; See: <WRITE_TRACK_SINGLE>
WRITE_TRACK_ENHANCED = $F8A3

WRITE_TRACK_ENHANCED_FIRST = $F8B1

WRITE_TRACK_ENHANCED_SECOND = $F8BC

WRITE_TRACK_ENHANCED_START_GAP = $F8C9

WRITE_TRACK_ENHANCED_START_GAP2 = $F8D6

WRITE_TRACK_ENHANCED_INDEX_SYNC = $F8E7

WRITE_TRACK_ENHANCED_INDEX_SYNC2 = $F8F8

WRITE_TRACK_ENHANCED_INDEX_MARK = $F907

WRITE_TRACK_ENHANCED_INDEX_GAP = $F915

WRITE_TRACK_ENHANCED_TRY_AGAIN = $F924

WRITE_TRACK_ENHANCED_SECTOR = $F927

WRITE_TRACK_ENHANCED_SYNC = $F92B

WRITE_TRACK_ENHANCED_ID_SYNC = $F93C

WRITE_TRACK_ENHANCED_ID = $F94B

WRITE_TRACK_ENHANCED_ID_WAIT = $F94D

WRITE_TRACK_ENHANCED_ID_GAP = $F95E

WRITE_TRACK_ENHANCED_DATA_SYNC = $F96F

WRITE_TRACK_ENHANCED_DATA_SYNC2 = $F980

WRITE_TRACK_ENHANCED_DATA = $F98F

WRITE_TRACK_ENHANCED_DATA_WAIT = $F991

WRITE_TRACK_ENHANCED_GAP = $F9AA

WRITE_TRACK_ENHANCED_GAP2 = $F9BB

WRITE_TRACK_ENHANCED_END = $F9CB

WRITE_TRACK_ENHANCED_FILL = $F9CF

WRITE_TRACK_ENHANCED_ENDED = $F9DF

WRITE_TRACK_ENHANCED_RESULT = $F9E8

WRITE_TRACK_ENHANCED_RETRY = $F9F3

WRITE_TRACK_ENHANCED_FAILED = $FA02

;; The order a format writes a track's sectors in: the odd ones, then the even ones, ended by a byte over 127. Single
;; density leaves out those past 18, the last four of each half.
FORMAT_ORDER = $FA07

;; Gets ready to write the tracks: runs the motor, finds track 0, lays out the bytes of a sector's ID and data fields,
;; last first, and starts the timer for the first index pulse.
;; Uses: A, X, Y
START_FORMAT = $FA22

START_FORMAT_FILL = $FA30

START_FORMAT_ID = $FA43

;; Reads back every sector of the disk after a format, from track 39 to track 0, each in two tries.
;; Out: RESULT = 0, or RESULT_FAILED
;; Uses: A, X, Y, COUNT, ORDER_INDEX, SINGLE_DENSITY
;; See: <READ_SECTOR>
CHECK_TRACKS = $FA52

CHECK_TRACKS_TRACK = $FA5E

CHECK_TRACKS_SECTOR = $FA6B

CHECK_TRACKS_LAST = $FA79

CHECK_TRACKS_READ = $FA7D

CHECK_TRACKS_TRY = $FA90

CHECK_TRACKS_FAILED = $FAA1

CHECK_TRACKS_RESULT = $FAA3

CHECK_TRACKS_NEXT_TRACK = $FAAB

;; Stops the motor for 35 seconds, between a burn-in's parts, and runs it again.
;; Uses: A, X, Y
COOL_DOWN = $FAB3

;; Diagnose ($23): runs the test the command's data frame names in its first byte (DIAGNOSE_WHICH), or, for 0, 1 and $82
;; to $FF, keeps it for the next Diagnose Result command to run.
;; See: <FINISH>, <BURN_IN>, <COMMAND_DIAGNOSE_RESULT>
COMMAND_DIAGNOSE = $FAC4

COMMAND_DIAGNOSE_OTHERS = $FADF

COMMAND_DIAGNOSE_BURN_IN = $FAEB

COMMAND_DIAGNOSE_SEEK = $FAF5

COMMAND_DIAGNOSE_FAILED = $FAFE

COMMAND_DIAGNOSE_KEEP = $FB04

COMMAND_DIAGNOSE_GOOD = $FB06

COMMAND_DIAGNOSE_END = $FB0A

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
BURN_IN = $FB0F

BURN_IN_COPY = $FB19

BURN_IN_PASS = $FB2F

BURN_IN_LOG_PASS = $FB82

;; Ends a burn-in: resets the stack, finds track 0 and goes back to IDLE.
BURN_IN_END = $FB92

;; Turns the motor on and off every two seconds, for good: the light on the front follows it.
FAILED_BLINK = $FBA0

;; Reads the tracks in pairs from both ends, 39 and 0 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
READ_PAIRS_IN = $FBB0

READ_PAIRS_IN_LOOP = $FBBC

;; Reads the tracks in pairs from both ends, 0 and 39 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
READ_PAIRS_FROM_0 = $FBC8

READ_PAIRS_FROM_0_LOOP = $FBD4

;; Writes the tracks in pairs from both ends, 39 and 0 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
WRITE_PAIRS_IN = $FBE0

WRITE_PAIRS_IN_LOOP = $FBEC

;; Writes the tracks in pairs from both ends, 0 and 39 first, to the middle.
;; Uses: A, X, Y, FIRST_TRACK, SECOND_TRACK, PAIRS_LEFT
WRITE_PAIRS_FROM_0 = $FBF8

WRITE_PAIRS_FROM_0_LOOP = $FC04

;; Diagnose's seek: moves the head to the track the data frame gives.
;; Out: carry = set for a track from 40 to 167, clear for the others: 168 to 255 are less than 40 as signed bytes
;; Uses: A, X, Y
DIAGNOSE_SEEK_TRACK = $FC10

DIAGNOSE_SEEK_TRACK_BAD = $FC1D

;; Reads FIRST_TRACK and then SECOND_TRACK.
;; Uses: A, X, Y
;; See: <READ_TRACK_TEST>
READ_PAIR = $FC1F

;; Writes FIRST_TRACK and then SECOND_TRACK.
;; Uses: A, X, Y
;; See: <WRITE_TRACK_TEST>
WRITE_PAIR = $FC2E

;; Diagnose's step: steps the head half a track in the direction the data frame gives, IN or OUT.
;; Uses: A, X, Y
DIAGNOSE_STEP_ONCE = $FC3D

;; Clears the burn-in's log, sectors 1 and 3 of every track, and writes its header in sector 1 of track 0: the ten bytes
;; the data frame gave, the passes done, and the passes wanted.
;; See: <LOG_ERROR>
START_LOG = $FC45

START_LOG_TRACK = $FC4F

START_LOG_HEADER = $FC6F

;; Fills BUFFER with the pattern in use, after the log used it.
;; Uses: A, X, Y
FILL_PATTERN = $FC88

FILL_PATTERN_SECOND = $FC8F

;; Reads the log sector that has the current sector's record into BUFFER: sector 1 for sectors 1 to 15, sector 3 for 16
;; to 26, each with 8 bytes a sector. If it doesn't read, tries once more; if it isn't found while a sector that wasn't
;; found is being logged, finds track 0 first, and the error becomes ERROR_LOG_LOST. If it still doesn't read, the
;; burn-in ends.
;; In: FDC_SECTOR = the sector
;; Out: LOG_POINTER = the record in BUFFER, TARGET_SECTOR = the log's sector
;; Uses: A, X, Y, COUNT
READ_LOG = $FC92

READ_LOG_HIGH = $FC9E

READ_LOG_SECTOR = $FCA3

READ_LOG_READ = $FCB7

READ_LOG_GIVE_UP = $FCCA

READ_LOG_FIND = $FCCD

READ_LOG_END = $FCE6

;; Fills BUFFER with the first pattern, $6D and $B6 by turns, which reads $6DB6... : single gaps between ones, and
;; double.
;; Uses: A, X, Y, BURN_IN_PATTERN
PATTERN1 = $FCE7

;; Fills BUFFER with the second pattern, $DB and $66 by turns.
;; Uses: A, X, Y, BURN_IN_PATTERN
PATTERN2 = $FCF2

;; Fills BUFFER with two bytes by turns.
;; In: A = the first, Y = the second
;; Out: X = 128
;; Keeps: A, Y
FILL_BUFFER = $FCFA

FILL_BUFFER_LOOP = $FCFC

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
LOG_ERROR = $FD05

LOG_ERROR_NOT_FOUND_READ = $FD1E

LOG_ERROR_NOT_FOUND = $FD20

LOG_ERROR_FIRST = $FD23

LOG_ERROR_AGAIN = $FD32

LOG_ERROR_FOUND = $FD35

LOG_ERROR_NOT_CRC = $FD3F

LOG_ERROR_MISMATCH = $FD49

LOG_ERROR_MISMATCH_ONCE = $FD51

LOG_ERROR_RECORD = $FD53

LOG_ERROR_INDEX = $FD85

LOG_ERROR_COUNT = $FD8F

LOG_ERROR_WRITE = $FD99

LOG_ERROR_END = $FDA1

;; Writes BUFFER to TARGET_SECTOR on TARGET_TRACK and checks it, two tries for each.
;; Out: RESULT = 0 or RESULT_FAILED, negative = set if it failed
;; Uses: A, X, Y, COUNT
;; See: <WRITE_TRIES>, <CHECK_SECTOR>
WRITE_AND_CHECK = $FDA7

WRITE_AND_CHECK_END = $FDC3

;; Waits for sector 1 to pass, steps in to the next track and reads the first ID field that comes, which should be of a
;; sector numbered no higher than TARGET_SECTOR: how long a seek of one track takes.
;; Out: carry = set if the ID field didn't read, or came too late
;; Uses: A, X, Y
CHECK_NEXT_ID = $FDC4

CHECK_NEXT_ID_BYTE = $FDDA

CHECK_NEXT_ID_END = $FDEE

CHECK_NEXT_ID_BAD = $FE00

CHECK_NEXT_ID_GOOD = $FE02

;; Diagnose's seek time test: CHECK_NEXT_ID on every track from track 0 in.
;; In: TARGET_SECTOR = the highest number of a sector that may come first
;; Out: carry = set if a track failed
;; Uses: A, X, Y
DIAGNOSE_NEXT_IDS = $FE04

DIAGNOSE_NEXT_IDS_END = $FE10

;; Reads every track from track 0 in.
;; Uses: A, X, Y, TRACKS_LEFT
;; See: <READ_TRACK_TEST>
READ_TRACKS_IN = $FE11

READ_TRACKS_IN_LOOP = $FE19

;; Reads every track from track 39 out.
;; Uses: A, X, Y
;; See: <READ_TRACK_TEST>
READ_TRACKS_OUT = $FE23

READ_TRACKS_OUT_LOOP = $FE27

;; Writes every track from track 0 in.
;; Uses: A, X, Y, TRACKS_LEFT
;; See: <WRITE_TRACK_TEST>
WRITE_TRACKS_IN = $FE2F

WRITE_TRACKS_IN_LOOP = $FE37

;; Writes every track from track 39 out.
;; Uses: A, X, Y
;; See: <WRITE_TRACK_TEST>
WRITE_TRACKS_OUT = $FE41

WRITE_TRACKS_OUT_LOOP = $FE45

;; Reads TARGET_TRACK's sectors, but for the log's two, and compares them with BUFFER, logging the errors. A sector that
;; differs with no error the controller saw is read up to five times more, to tell an error of the read from one on the
;; disk.
;; Uses: A, X, Y, COUNT
;; See: <COMPARE_SECTOR>, <LOG_ERROR>
READ_TRACK_TEST = $FE4D

READ_TRACK_TEST_NEXT = $FE56

READ_TRACK_TEST_SECTOR = $FE5A

READ_TRACK_TEST_AGAIN = $FE73

READ_TRACK_TEST_ONCE = $FE8A

READ_TRACK_TEST_LOG = $FE8E

READ_TRACK_TEST_END = $FE99

;; Writes BUFFER to TARGET_TRACK's sectors, but for the log's two, logging the errors, then reads them
;; (READ_TRACK_TEST).
;; Uses: A, X, Y, COUNT
;; See: <WRITE_SECTOR>, <LOG_ERROR>
WRITE_TRACK_TEST = $FE9A

WRITE_TRACK_TEST_NEXT = $FEA3

WRITE_TRACK_TEST_SECTOR = $FEA7

;; Diagnose Result ($24): runs the speed test the last Diagnose command named, and sends BUFFER, with the test's count
;; in its first two bytes and, after DISK_SPEED, the firmware's revision in its last three. SPIN_UP_TIME reads an ID
;; field over those.
;; See: <DISK_SPEED>, <SPIN_UP_TIME>
COMMAND_DIAGNOSE_RESULT = $FEC0

;; Ends Diagnose Result with Error.
;; See: <DIAGNOSE_ANSWER>
DIAGNOSE_FAILED = $FEE3

;; Ends Diagnose Result with Complete.
;; See: <DIAGNOSE_ANSWER>
DIAGNOSE_GOOD = $FEEB

;; Stops the controller and sends Complete or Error, and BUFFER.
;; In: RESULT = the test's result
DIAGNOSE_ANSWER = $FEF1

;; Times a turn of the disk, from one passing of sector 1 to the next, in units of 100 us: about 2,083 at 288 rpm.
;; Out: SPEED_COUNT = the count
;; See: <WAIT_FOR_SECTOR1>, <TIME_SECTOR1>
DISK_SPEED = $FEFC

;; Times the motor's start: stops it for five seconds, starts it, and counts periods of a little over 1,024 us until
;; an ID field of track 20, where it moved the head, reads well. After 65,536 the test fails.
;; Out: SPEED_COUNT = the count
;; See: <DIAGNOSE_ANSWER>
SPIN_UP_TIME = $FF09

SPIN_UP_TIME_TICK = $FF27

SPIN_UP_TIME_WAIT = $FF2C

SPIN_UP_TIME_BYTE = $FF44

SPIN_UP_TIME_TAKE = $FF49

SPIN_UP_TIME_END = $FF53

SPIN_UP_TIME_AGAIN = $FF5E

SPIN_UP_TIME_ID = $FF67

SPIN_UP_TIME_LAST_TICK = $FF6C

;; Waits for sector 1's data to come round.
;; Out: carry = set if it didn't in 236 ms
;; Uses: A, X
WAIT_FOR_SECTOR1 = $FF77

WAIT_FOR_SECTOR1_WAIT = $FF89

WAIT_FOR_SECTOR1_NONE = $FF9E

;; Counts units of 100 us until sector 1's data comes round.
;; Out: SPEED_COUNT = the count, carry = set if 65,536 passed
;; Uses: A, Y
TIME_SECTOR1 = $FFA0

TIME_SECTOR1_LOOP = $FFAF

TIME_SECTOR1_FOUND = $FFC7

;; Stops the controller and turns the stepper's phases off, then blinks the motor (FAILED_BLINK) until the drive is
;; switched off: where BRK goes, from a test at reset that fails, a head that doesn't find track 0 and an error count
;; that's full.
FAILED = $FFC9

;; The commands' routines, low bytes, in the order of COMMANDS.
COMMAND_LOW = $FFE0

;; The commands' routines, high bytes, in the order of COMMANDS.
COMMAND_HIGH = $FFE8

;; The firmware's revision, as Diagnose Result sends it after DISK_SPEED, three bytes: its letter and the NMI vector's
;; two, which the 6507 doesn't have. Revisions H and J start a byte early, at a byte of the filling.
REVISION = $FFF9

