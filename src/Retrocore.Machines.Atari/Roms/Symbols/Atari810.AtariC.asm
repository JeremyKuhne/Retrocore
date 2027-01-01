; rom: $0800-$0FFF sha256=2259550b171b54e409050dbdf25e0f7c88d840e93923789bc91b3d2ec92ee488
; data: $0855-$087F
; data: $08E0-$08E0
; data: $096F-$096F
; data: $09E6-$09E7
; data: $0B1D-$0B1D
; data: $0DDE-$0DDE
; data: $0FDA-$0FFF
;; The names of the Atari 810 disk drive's firmware, $0800-$0FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; written: a command for the FD1771, complemented
FDC_COMMAND = $00

;; read: the FD1771's status, complemented
FDC_STATUS = $00

;; the FD1771's track register, complemented
FDC_TRACK = $01

;; the FD1771's sector register, complemented
FDC_SECTOR = $02

;; the FD1771's data register, complemented
FDC_DATA = $03

;; a sector's 128 bytes, received, read, written or sent; a format's bad sectors
BUFFER = $80

;; a format's pointer into FORMAT_ORDER, low byte then high byte
ORDER_POINTER = $E0

;; the sector a format writes next, complemented
FORMAT_SECTOR = $E2

;; the track a format is writing, complemented
FORMAT_TRACK = $E3

;; the command frame's device: '1' to '4' for drives 1 to 4
FRAME_DEVICE = $0181

;; the command frame's command
FRAME_COMMAND = $0182

;; the command frame's first auxiliary byte: the sector's low byte
FRAME_AUX1 = $0183

;; the command frame's second auxiliary byte: the sector's high byte
FRAME_AUX2 = $0184

;; the command frame's checksum
FRAME_CHECKSUM = $0185

;; the byte being sent, shifted out from bit 0
SEND_BYTE = $0186

;; a data frame's checksum, received or about to be sent
DATA_CHECKSUM = $0187

;; STEP's work: the stepper's next phases
STEP_PHASES = $01CD

;; the track the head is on, complemented ($FF is track 0)
HEAD_TRACK = $01CE

;; the steps left to park the head on track 39
PARK_STEPS = $01CF

;; the status block's first byte: the drive's status (STATUS_...)
DRIVE_STATUS = $01D0

;; the status block's second: the FD1771's last status, complemented
CONTROLLER_STATUS = $01D1

;; the status block's third: the timeout the OS gives a format
STATUS_TIMEOUT = $01D2

;; the status block's fourth, always 0
STATUS_UNUSED = $01D3

;; the status block's checksum, for the frame
STATUS_CHECKSUM = $01D4

;; FRAME_AUX2 as the command frame had it; nothing reads it
SAVED_AUX2 = $01D7

;; FRAME_AUX1 as the command frame had it; nothing reads it
SAVED_AUX1 = $01D8

;; the track of the command's sector, complemented
TARGET_TRACK = $01DA

;; the command's sector on its track (1-18), complemented
TARGET_SECTOR = $01DB

;; the firmware's flags (FLAG_...)
DRIVE_FLAGS = $01DD

;; the index in the frame where RECEIVE_BYTES or CHECKSUM_BYTES stops
RECEIVE_END = $01DE

;; DELAY's count; CHECK_RESULT keeps Y here across a recalibration
DELAY_COUNT = $01DF

;; a format's verify: the tries left for the sector
VERIFY_TRIES = $01E0

;; a format's verify: where in BUFFER the next bad sector's number goes
BAD_SECTOR_INDEX = $01E1

;; SECTOR_NUMBER's work: the sector on its track
NUMBER_SECTOR = $01E2

;; SECTOR_NUMBER's work: the track, times 2
NUMBER_TRACK2 = $01E3

;; SECTOR_NUMBER's work: the number's high byte
NUMBER_HIGH = $01E4

;; DISPATCH's jump into COMMAND_TABLE
COMMAND_VECTOR = $01E8

;; DISPATCH's work: the command's low three bits
COMMAND_INDEX = $01EA

;; the Restores left before the motor stops, less one
RUN_ON_COUNT = $01EB

;; port A (PA_...)
RIOT_PORTA = $0380

;; port A's directions: 1 for an output
RIOT_DDRA = $0381

;; port B (PB_...)
RIOT_PORTB = $0382

;; port B's directions: 1 for an output
RIOT_DDRB = $0383

;; written: PA7's edge detect, on a falling edge with its interrupt off
RIOT_EDGE_OFF = $0384

;; read: the timer, clearing its interrupt and turning it off
RIOT_TIMER_IRQ_OFF = $0394

;; read: the interrupt flags, the timer's in bit 7
RIOT_FLAGS = $0395

;; read: the timer, clearing its interrupt and leaving it on
RIOT_TIMER_IRQ_ON = $039C

;; written: starts the timer counting every 64 cycles, with its interrupt
RIOT_TIMER_64 = $039E

;; written: starts the timer counting every 1,024 cycles, with its interrupt
RIOT_TIMER_1024 = $039F

;; Starts the drive on reset: sets up the RIOT and the FD1771, runs the motor, steps the head out 40 times to find
;; track 0, and goes to COMMAND_DONE, which parks it on track 39 and stops the motor.
;;
;; The drive status keeps only its write-protect bit, now the sensor's, and the computer is taken to be off until a
;; poll sees it on.
RESET = $0800

;; Ends every command that runs (a refused one goes back to POLL instead): resets the stack, counts the steps to park
;; the head on track 39, waits out RUN_ON's Restores while polling the bus (the motor running on, if it's running),
;; parks the head, and stops the motor to wait for the next command.
;; See: <RUN_ON>, <PARK>, <POLL>
COMMAND_DONE = $0841

;; Runs the motor on after a command: issues the FD1771 a Restore and polls the bus until it ends. With no stepper or
;; track 0 sensor wired to the controller, the Restore is only a timer: it steps nothing, and ends when the controller
;; gives up on finding track 0. Restores run until RUN_ON_COUNT, less one after each, goes negative; then PARK steps
;; the head to track 39.
;;
;; MOTOR_ON sets the count to 1, for two Restores, and the run-on leaves it at $FF. Status doesn't run the motor, so a
;; Status that comes after a run-on has ended gets one Restore and leaves the count one lower; the 128th such Status
;; in a row finds it at $80, which goes to $7F and runs 129 Restores.
;; See: <COMMAND_DONE>
RUN_ON = $084C

;; The order a format writes each track's sectors in, after sector 18, which is written first: complemented, as the
;; firmware keeps sector numbers. Revision C writes the odd sectors and then the even ones, so that the next of two
;; sectors in a row passes the head with 8 or 9 sectors between (8 after an odd sector, 9 after an even one), in the
;; time the computer takes to ask for it; revision B writes every 7th, which leaves 12 between.
;; See: <WRITE_TRACK>
FORMAT_ORDER = $086F

;; Waits for one of RUN_ON's Restores to end, polling the bus all the while. A command that arrives and runs ends at
;; COMMAND_DONE, which starts the run-on again; a refused frame, or one for another drive, comes back here.
;; In: A = FLAG_POLL_ONCE
;; See: <RUN_ON>
RUN_ON_WAIT = $0880

RUN_ON_POLL = $0883

RUN_ON_NEXT = $088E

;; Parks the head: steps it in to track 39, PARK_STEPS times, polling the bus between steps, then stops the motor and
;; the stepper and waits for a command.
;; See: <MOTOR_OFF>
PARK = $0893

PARK_WAIT = $08A3

;; Stops the motor and the stepper, and waits for a command. A Read, Put, Write or Format then waits for the motor to
;; come up to speed before it uses the disk (MOTOR_READY).
;; See: <POLL>
MOTOR_OFF = $08AA

;; Checks the command frame's sector number, from 1 to 720.
;; Out: carry = set if the number is out of range
;; Uses: A, X
CHECK_SECTOR = $08C1

CHECK_SECTOR_HIGH = $08C9

CHECK_SECTOR_GOOD = $08D1

CHECK_SECTOR_LOW_ZERO = $08D3

CHECK_SECTOR_BAD = $08D7

CHECK_SECTOR_HIGH_PAGE = $08D9

;; Waits A times 256 loops of Y, about 2.56 ms each (A = 0 waits 256).
;; In: A = the count, Y = where the first loop starts (0 for a whole one)
;; Out: Y = 0
;; Uses: DELAY_COUNT
;; Keeps: X
DELAY = $08E1

DELAY_LOOP = $08E4

;; Steps the head one track, by turning the stepper's phases on one, and starts the RIOT's timer for the step's time.
;; A caller waits for the timer's flag before the next step.
;;
;; X gives the direction: STEP increments it, and steps in toward track 39 if the result is negative, out toward track
;; 0 if not, so a caller sets it once to $80 for in or to a value from $00 for out and calls repeatedly. HEAD_TRACK
;; follows the head.
;; In: X = the direction, Y = the steps left
;; Out: X = X + 1, Y = Y - 1, zero = set and negative = clear when Y reaches 0, negative = set when it reaches $FF
;; Uses: A, STEP_PHASES
STEP = $08ED

STEP_IN = $090C

STEP_SAME = $091E

STEP_SET = $0921

;; Read ('R'): reads a sector and sends it after Complete, or after Error if it couldn't be read in TRIES tries. A
;; sector number out of range is refused.
;; See: <READ_SECTOR>, <CHECK_RESULT>
COMMAND_READ_SECTOR = $0926

;; Reads the sector the FD1771 is set up for into BUFFER, until the controller ends the command; then checks the
;; result and tries again, or sends the frame.
;; In: X = $FF, Y = the tries left
READ_SECTOR = $0937

READ_SECTOR_WAIT = $093B

READ_SECTOR_BYTE = $0940

READ_SECTOR_DONE = $094C

;; Sends Complete and the 128 bytes of BUFFER as a data frame, and ends the command.
;; See: <SEND_FRAME>
SEND_COMPLETE_FRAME = $0951

;; Sends A and the 128 bytes of BUFFER as a data frame with its checksum, and ends the command.
;; In: A = SIO_COMPLETE or SIO_ERROR
;; See: <COMMAND_DONE>
SEND_FRAME = $0953

READ_SECTOR_FAILED = $0965

;; Sends Error and the 128 bytes of BUFFER as a data frame, and ends the command.
;; See: <SEND_FRAME>
SEND_ERROR_FRAME = $0967

READ_REFUSE = $096C

;; Checks how the FD1771's command ended, keeping its status for a Status command, and gets the controller ready to
;; try again.
;;
;; On an error, the third try (Y = 2) that couldn't find the sector recalibrates first: it steps out to track 0 and
;; back to the sector's track. A failure sets STATUS_FAILED; a success clears it.
;; In: Y = the tries left, this one included
;; Out: carry = set on an error, Y = the tries left after this one, zero = set if none are, X = $FF
;; Uses: A
;; See: <FDC_RESTART>
CHECK_RESULT = $0970

CHECK_RESULT_RESTART = $097F

CHECK_RESULT_ERROR = $0984

;; Marks the operation failed: sets STATUS_FAILED, then gets the controller ready to try again, as CHECK_RESULT does.
;; In: Y = the tries left, this one included
;; Out: carry = set, Y = the tries left after this one, zero = set if none are, X = $FF
;; Uses: A
;; See: <CHECK_RESULT>
OPERATION_FAILED = $09A3

;; Format ('!'): steps out to track 0, writes the 40 tracks, then reads each sector back, track 39 to track 0, and
;; sends the list of the bad sectors' numbers, ended by $FFFF, after Complete, or after Error if there were any. A
;; write-protected disk sends Error with an empty list.
;; See: <WRITE_TRACK>, <FORMAT_VERIFY>
COMMAND_FORMAT_DISK = $09AC

FORMAT_TRACKS = $09CC

FORMAT_NEXT = $09D3

FORMAT_WRITTEN = $09E3

;; Steps the head in to the next track and formats it.
;; In: X = $80, FORMAT_TRACK = the track, complemented
;; See: <WRITE_TRACK>
FORMAT_STEP_AND_WRITE = $09E8

;; Formats the track under the head: writes its 18 sectors, sector 18 first and then FORMAT_ORDER's, each with its ID
;; field and 128 bytes that read as $00, and ends the command with a Force Interrupt, keeping what was written.
;;
;; The RIOT's timer gives the FD1771 the index pulse it waits for to start writing, 27 ms after the command, then is
;; started again for half a second, so that no other pulse comes before the track is written. If the controller ends
;; the command itself, the format has failed.
;; In: FORMAT_TRACK = the track, complemented
;; Out: X = $FF
;; Uses: A, Y, ORDER_POINTER, FORMAT_SECTOR
;; See: <FORMAT_FAILED>
WRITE_TRACK = $09EB

WRITE_TRACK_SECTOR = $0A1C

WRITE_TRACK_ENDED = $0A6D

WRITE_TRACK_LAST = $0A6F

WRITE_TRACK_END = $0A79

WRITE_REPEAT_ENDED = $0A7E

;; Writes Y copies of X to the FD1771 as it asks for them; if the controller ends the command, the format has failed.
;; In: X = the byte, complemented, Y = the count (0 for 256)
;; Out: Y = 0
;; Keeps: A, X
;; See: <WRITE_TRACK>
WRITE_REPEAT = $0A80

WRITE_BYTE_ENDED = $0A8B

;; Writes Y to the FD1771 when it asks for it; if the controller ends the command, the format has failed.
;; In: Y = the byte, complemented
;; Keeps: A, X, Y
;; See: <WRITE_TRACK>
WRITE_BYTE = $0A8D

;; Fails a format: sends Error with an empty list of bad sectors, keeping the FD1771's status.
;; See: <SEND_FAILED>
FORMAT_FAILED = $0A95

;; A format's verify: reads back each track's sectors, from track 39 to track 0, and lists each sector that can't be
;; read in FORMAT_VERIFY_TRIES tries in BUFFER.
;;
;; Each track is read every fourth sector, so that each passes the head soon after the last: revision C reads 1, 5,
;; 9, 13, 17, 4, 8, 12, 16, 3, 7, 11, 15, 2, 6, 10, 14, 18, and revision B 17, 13, 9, 5, 1, 15, 11, 7, 3, 16, 12, 8,
;; 4, 18, 14, 10, 6, 2.
;; See: <FORMAT_END>, <VERIFY_BAD_SECTOR>
FORMAT_VERIFY = $0AA3

FORMAT_VERIFY_TRACK = $0AA8

FORMAT_VERIFY_SECTOR = $0AAF

FORMAT_VERIFY_TRY = $0AB9

;; Goes on to the next sector of a format's verify, then to the next track out, or ends the format after track 0.
;; In: TARGET_SECTOR = the sector just read, complemented
;; See: <FORMAT_VERIFY>
FORMAT_VERIFY_NEXT = $0AC3

FORMAT_VERIFY_NEXT_1 = $0ACF

FORMAT_VERIFY_NEXT_2 = $0AD5

FORMAT_VERIFY_NEXT_3 = $0ADB

FORMAT_VERIFY_DONE = $0AF0

FORMAT_VERIFY_FAILED = $0AF3

;; Adds STATUS_MOTOR_ON to the drive status if the motor is running.
;; Uses: A
;; Keeps: X, Y
ADD_MOTOR_STATUS = $0AFE

;; Sets the drive status's bits in A.
;; In: A = the bits
;; Keeps: X, Y
ADD_STATUS = $0B09

;; Sets the drive status to A.
;; In: A = the status
;; Keeps: X, Y
SET_STATUS = $0B10

;; Sets the firmware's flags in A.
;; In: A = the flags
;; Keeps: X, Y
SET_FLAGS = $0B1E

;; Clears the firmware's flags that are clear in A.
;; In: A = the flags to keep
;; Keeps: X, Y
CLEAR_FLAGS = $0B25

;; Clears the drive status's bits but STATUS_WRITE_PROTECTED, as at reset and after a Status command has sent it.
;; Keeps: X, Y
KEEP_WRITE_PROTECT = $0B2C

;; Clears the drive status's bits that are clear in A.
;; In: A = the bits to keep
;; Keeps: X, Y
MASK_STATUS = $0B2E

;; Receives bytes from the computer into the command frame's bytes from X, until X reaches RECEIVE_END: waits for each
;; start bit, then samples the 8 bits every 26 cycles. The line is complemented, so each byte is complemented back
;; during the next byte's start bit, and the last after the loop.
;; In: X = the first byte's index from FRAME_DEVICE, RECEIVE_END = the index after the last
;; Out: X = RECEIVE_END
;; Uses: A, Y
RECEIVE_BYTES = $0B35

RECEIVE_BYTES_START = $0B45

RECEIVE_BYTES_BIT = $0B4A

RECEIVE_BYTES_FIRST = $0B67

;; Waits 5 ms and steps the head one track, for a format.
;; In: X = the direction, as STEP takes it
;; See: <STEP>
FORMAT_STEP = $0B6D

;; Receives a data frame from the computer: 128 bytes into BUFFER, then its checksum into DATA_CHECKSUM. Like
;; RECEIVE_BYTES, each byte is complemented back during the next one's start bit.
;; Out: X = 7
;; Uses: A, Y, RECEIVE_END
;; See: <RECEIVE_BYTES>
RECEIVE_DATA_FRAME = $0B76

RECEIVE_DATA_FRAME_BYTE = $0B7D

RECEIVE_DATA_FRAME_START = $0B8B

RECEIVE_DATA_FRAME_BIT = $0B90

RECEIVE_DATA_FRAME_NEXT = $0BAD

RECEIVE_DATA_FRAME_FIRST = $0BB1

;; Adds up the command frame's bytes from X to before RECEIVE_END, with each carry added back in, the SIO checksum,
;; and compares the sum with the byte after them.
;; In: X = the first byte's index from FRAME_DEVICE, RECEIVE_END = the index after the last
;; Out: A = the checksum, zero = set if the byte after matches, X = RECEIVE_END
;; Keeps: Y
CHECKSUM_BYTES = $0BB7

CHECKSUM_BYTES_NEXT = $0BBA

CHECKSUM_BYTES_DONE = $0BC8

;; Turns the command frame's sector number, 1 to 720, into its track (0-39) and its sector on the track (1-18), into
;; TARGET_TRACK and TARGET_SECTOR, complemented.
;;
;; It divides by 16, the number being 16 x q + r, then takes 16 back into r until 2 x q is less than r: the number is
;; then 18 x q + (r - 2 x q), with the sector from 1 to 18.
;; Uses: A, X, FRAME_AUX1, FRAME_AUX2, SAVED_AUX1, SAVED_AUX2
SECTOR_POSITION = $0BCF

SECTOR_POSITION_SHIFT = $0BDD

SECTOR_POSITION_REMAINDER = $0BE9

SECTOR_POSITION_TRY = $0BEF

SECTOR_POSITION_LESS = $0C0B

;; Works out the steps from the head's track to another, and their direction.
;; In: A = the track, complemented
;; Out: Y = the steps, X = the direction, as STEP takes it: $00 out or $80 in, zero = set if Y is 0
;; Uses: A
SEEK_DISTANCE = $0C1B

SEEK_DISTANCE_COUNT = $0C2E

SEEK_DISTANCE_DONE = $0C2F

;; Sets STATUS_WRITE_PROTECTED in the drive status if the disk is write-protected, and clears it if not.
;; Uses: A
;; Keeps: X, Y
WRITE_PROTECT_STATUS = $0C30

WRITE_PROTECT_STATUS_CLEAR = $0C3D

;; Starts the motor if it's stopped: turns it on and starts the FD1771 on a Seek of 12 steps at its slowest rate,
;; which, with nothing wired to its stepper, times the motor's spin-up for MOTOR_READY. Each command that runs the
;; motor resets RUN_ON_COUNT for the run-on afterward.
;; Uses: A
;; Keeps: X, Y
;; See: <MOTOR_READY>, <RUN_ON>
MOTOR_ON = $0C43

MOTOR_ON_COUNT = $0C59

;; Waits for the motor to come up to speed if FLAG_MOTOR_STARTING says it may not be: waits for the FD1771's command
;; to end: MOTOR_ON's Seek when the motor was started from rest, and otherwise whatever the FD1771 is running, a
;; run-on's Restore, or nothing, when INTRQ is still set from the last. Then sets the drive status to STATUS_MOTOR_ON
;; alone.
;; Uses: A
;; Keeps: X, Y
;; See: <MOTOR_ON>
MOTOR_READY = $0C5F

MOTOR_READY_WAIT = $0C67

MOTOR_READY_STATUS = $0C71

;; Waits for the computer to drop the command line, then acknowledges the command frame.
;; Uses: A, X, Y
;; See: <SEND_ACK>
ACKNOWLEDGE = $0C77

;; Sends Acknowledge.
;; Uses: A, X, Y
SEND_ACK = $0C7C

;; Sends a byte to the computer.
;; In: A = the byte
;; Uses: A, X, Y
SEND_ONE = $0C7E

;; Finds track 0: holds the head on track 0's phases, then steps it out Y+1 times, more than enough to bring it up
;; against the stop from anywhere, and waits about 50 ms for it to settle. HEAD_TRACK is then track 0.
;; In: Y = the steps, less one
;; Out: Y = 0
;; Uses: A, X
RECALIBRATE = $0C8B

RECALIBRATE_STEP = $0C90

RECALIBRATE_WAIT = $0C95

RECALIBRATE_SETTLE = $0C9D

RECALIBRATE_DELAY = $0CA3

;; Polls the bus: watches the computer's power, and receives a command frame when the command line is asserted. A
;; frame for this drive runs its command, which ends at COMMAND_DONE; a refused one comes back here.
;;
;; With FLAG_POLL_ONCE set, it returns when no command is waiting; otherwise it waits for one. When the computer comes
;; on, it waits 105 ms first.
;; Uses: A, X, Y
;; See: <DISPATCH>
POLL = $0CAB

POLL_IDLE = $0CCC

POLL_RETURN = $0CD6

POLL_COMPUTER_ON = $0CD7

POLL_COMPUTER_OFF = $0CE4

;; Receives a command frame and checks its checksum, then runs it if it's for this drive, whose number the switches
;; on PA2 and PA0 give: '1' with both, '2' with PA2's, '3' with neither and '4' with PA0's. A frame for another drive
;; is let pass: the poll waits for the command line to drop.
;; See: <DISPATCH>
POLL_RECEIVE = $0CEC

POLL_DRIVE = $0D0A

POLL_DRIVE_2 = $0D1C

POLL_DRIVE_3 = $0D1D

POLL_DRIVE_4 = $0D1E

POLL_OTHER_DRIVE = $0D23

POLL_RUN = $0D30

;; Status ('S'): acknowledges, then sends Complete and the 4-byte status block as a data frame: the drive status, the
;; FD1771's last status, the format timeout and 0. Afterward the drive status keeps only its write-protect bit and
;; the motor's.
;; See: <COMMAND_DONE>
COMMAND_STATUS_BLOCK = $0D36

COMMAND_STATUS_BLOCK_NEXT = $0D53

;; Turns a track and a sector on it into the sector's number, 18 x the track + the sector, and stores it in BUFFER
;; at X, low byte first, for a format's list of bad sectors.
;; In: HEAD_TRACK = the track, complemented, TARGET_SECTOR = the sector, complemented, X = the index in BUFFER
;; Out: X = the index of the high byte
;; Uses: A, Y
SECTOR_NUMBER = $0D6A

;; Runs the command frame's command, or refuses it for a bad checksum or an unknown command; Read, Put and Write go to
;; REFUSE themselves for a sector number out of range. The commands from $4F to $57 go through COMMAND_TABLE by their
;; low three bits.
;; See: <COMMAND_TABLE>, <REFUSE>
DISPATCH = $0D95

DISPATCH_FORMAT = $0DBF

;; Refuses the command frame: sets the drive status to STATUS_BAD_COMMAND and the motor's bit, waits for the command
;; line to drop and sends Not Acknowledge.
;; Uses: A, X, Y
REFUSE = $0DC3

REFUSE_WAIT = $0DCB

DISPATCH_FORMAT_DISK = $0DDB

;; Ends SECTOR_NUMBER: adds the sector to the track's part and stores the number.
;; In: Y = 18 x the track's low byte, A = its high byte, X = the index in BUFFER
;; Out: X = the index of the high byte
;; Uses: A, NUMBER_HIGH
;; See: <SECTOR_NUMBER>
SECTOR_NUMBER_STORE = $0DDF

;; Adds up BUFFER's 128 bytes with each carry added back in, the SIO checksum, and compares the sum with
;; DATA_CHECKSUM.
;; Out: A = the checksum, zero = set if DATA_CHECKSUM matches, X = $80
;; Keeps: Y
BUFFER_CHECKSUM = $0DF2

BUFFER_CHECKSUM_NEXT = $0DF6

;; Takes the serial data line: makes PB0 an output, first latching the level the line has, so it doesn't glitch.
;; Uses: X
;; Keeps: A, Y
DRIVE_LINE = $0E01

;; Sends SEND_BYTE, then BUFFER's 128 bytes and DATA_CHECKSUM as a data frame, and lets the line go.
;; In: SEND_BYTE = the byte before the frame, DATA_CHECKSUM = the frame's checksum
;; Uses: A, X, Y
SEND_BUFFER = $0E0F

SEND_BUFFER_NEXT = $0E14

;; Lets the serial data line go: makes PB0 an input again.
;; Uses: X
;; Keeps: A, Y
RELEASE_LINE = $0E27

;; Sends SEND_BYTE on the serial data line, which DRIVE_LINE has taken: a start bit, the 8 bits from bit 0, and a stop
;; bit, 26 cycles each, for 19,200 baud.
;; Out: X = X + 1, negative = set if X is $80 or more
;; Uses: A, Y, SEND_BYTE
SEND_SERIAL = $0E2F

;; Sends SEND_BYTE, as SEND_SERIAL does, with port B already in A.
;; In: A = port B
;; See: <SEND_SERIAL>
SEND_SERIAL_A = $0E32

SEND_SERIAL_BIT = $0E3B

;; Ends a format: ends the list of bad sectors with $FFFF and sends it after Complete, or after Error if there were
;; any.
;; See: <SEND_FRAME>
FORMAT_END = $0E58

FORMAT_END_BAD = $0E6C

;; Sets STATUS_FAILED, and sends Error and BUFFER as a data frame.
;; See: <SEND_ERROR_FRAME>
SEND_FAILED = $0E71

;; Lists a sector a format's verify couldn't read, and goes on to the next, or ends the format when the list is full.
;; In: X = BAD_SECTOR_INDEX
;; See: <SECTOR_NUMBER>, <FORMAT_END>
VERIFY_BAD_SECTOR = $0E79

VERIFY_BAD_SECTOR_NEXT = $0E8C

;; The commands from 'P' to 'W', by their low three bits; those the drive doesn't know are refused. 'O' ($4F), which
;; DISPATCH lets through, lands on 'W''s entry.
;; See: <DISPATCH>
COMMAND_TABLE = $0E8F

;; Put ('P') and Write ('W'): receives the data frame and acknowledges it, or refuses it for a wrong checksum, then
;; writes it to the sector in TRIES tries and, for a Write, reads it back to check it. Sends Complete, or Error if
;; the disk is write-protected or the write or its check failed.
;; See: <COMMAND_PUT_SECTOR>, <VERIFY_WRITE>
PUT_SECTOR = $0EA7

PUT_SECTOR_TRY = $0EC5

PUT_SECTOR_FIND = $0EC9

PUT_SECTOR_ENDED = $0ED6

PUT_SECTOR_WAIT = $0ED8

PUT_SECTOR_BYTE = $0EDD

PUT_SECTOR_DONE = $0EE5

PUT_SECTOR_COMPLETE = $0EFC

PUT_SECTOR_RESULT = $0EFE

PUT_SECTOR_BAD_DATA = $0F01

PUT_SECTOR_SEND = $0F08

PUT_SECTOR_PROTECTED = $0F0E

;; Steps the head Y times in X's direction, waiting each step's time but the last's, then waits 10 ms for it to
;; settle.
;; In: X = the direction, as STEP takes it, Y = the steps, zero = set if there are none
;; Out: Y = 0, X = X plus the steps
;; Uses: A
;; See: <STEP>
SEEK = $0F18

SEEK_STEP = $0F1A

SEEK_WAIT = $0F1F

SEEK_SETTLE = $0F27

SEEK_SETTLE_WAIT = $0F2C

SEEK_DONE = $0F31

;; Write ('W'): a Put that reads the sector back to check it.
;; See: <PUT_SECTOR>
COMMAND_WRITE_SECTOR = $0F32

;; Put ('P'): writes a sector, as PUT_SECTOR describes. A sector number out of range is refused.
;; See: <PUT_SECTOR>
COMMAND_PUT_SECTOR = $0F37

PUT_REFUSE = $0F3F

PUT_SECTOR_FAILED = $0F42

PUT_SECTOR_GIVE_UP = $0F49

;; Finds the command's sector: works out its track and sector, turns the stepper on again if it's off (the head is
;; parked on track 39), seeks the track, waits for the motor, and sets the FD1771 up for the sector.
;; Out: X = $FF, Y = TRIES
;; Uses: A
;; See: <SECTOR_POSITION>, <PREPARE>
POSITION = $0F4B

POSITION_SEEK = $0F5A

;; Waits for the motor, then sets the FD1771 up for TARGET_TRACK and TARGET_SECTOR, with TRIES tries.
;; Out: X = $FF, Y = TRIES
;; Uses: A
;; See: <MOTOR_READY>, <FDC_RESTART>
PREPARE = $0F63

;; Gets the FD1771 ready for a command: ends the one in progress, waits about 2.5 ms, sets its track and sector
;; registers to TARGET_TRACK and TARGET_SECTOR, and starts the RIOT's timer for half a second, after which its
;; interrupt gives the controller the index pulses that make it give up on a sector it can't find.
;; Out: X = $FF, overflow = clear, for BIT's INTRQ
;; Uses: A
;; Keeps: Y
FDC_RESTART = $0F68

FDC_RESTART_WAIT = $0F6E

;; Reads a sector for a format's verify, the head's track and TARGET_SECTOR, throwing its bytes away.
;; Uses: A, X
;; See: <FORMAT_VERIFY>
READ_TO_CHECK = $0F81

READ_TO_CHECK_WAIT = $0F8D

READ_TO_CHECK_BYTE = $0F92

READ_TO_CHECK_DONE = $0F9C

;; Checks a Write: reads the sector back and compares it with BUFFER, in two tries if the read itself fails. A
;; difference fails at once. Clears FLAG_VERIFY.
;;
;; It counts in Y the tries after this one, from 1, where Read and Put count this one too, and tries again while
;; CHECK_RESULT leaves Y not negative; so, like FORMAT_VERIFY, which gives each try Y = 1, it never recalibrates.
;; Out: carry = set if the check failed
;; Uses: A, X, Y
VERIFY_WRITE = $0F9D

VERIFY_WRITE_TRY = $0FA2

VERIFY_WRITE_WAIT = $0FA7

VERIFY_WRITE_BYTE = $0FAC

VERIFY_WRITE_DONE = $0FBA

VERIFY_WRITE_END = $0FC1

VERIFY_WRITE_DIFFERENT = $0FC7

;; Waits 205 ms for a motor started from rest to come up to speed before the head is stepped.
;; Uses: A, Y
;; Keeps: X
SPIN_UP = $0FCD

SPIN_UP_DONE = $0FD9

