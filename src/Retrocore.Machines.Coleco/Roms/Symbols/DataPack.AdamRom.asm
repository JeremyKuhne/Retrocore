; rom: $F800-$FFFF sha256=ebe5543871078b8abffc8db93e139744648eabcaaec93e17b04f2dbaa9764de4
; data: $F81B-$F826
; data: $F9B7-$F9BB
; data: $FFD0-$FFEE
; data: $FFF0-$FFFF
;; The names of the Adam's Data Pack drives' 6801's firmware, $F800-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6801

;; Port 1's data direction register.
P1DDR = $00

;; Port 2's data direction register.
P2DDR = $01

;; Port 1's data: the drives' motion lines.
P1DATA = $02

;; Port 2's data: the track, the data written, drive 1's pack and the network.
P2DATA = $03

;; Port 3's data direction register; port 3 carries the external RAM's bus, so the firmware leaves it alone.
P3DDR = $04

;; Port 4's data direction register.
P4DDR = $05

;; Port 3's data.
P3DATA = $06

;; Port 4's data: the drives' motion senses, drive 0's pack and the data read.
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

;; The block the master asked for: four bytes, low byte first; LOCATE uses the low two.
REQUESTED_BLOCK = $80

;; The drive it is on: 0, or anything else for drive 1.
REQUESTED_DRIVE = $84

;; The block in BLOCK_BUFFER, as REQUESTED_BLOCK.
BUFFER_BLOCK = $85

;; Its drive, or NO_BLOCK.
BUFFER_DRIVE = $89

;; The bytes of the message left to receive or send, high byte first.
NET_COUNT = $8A

;; Its low byte.
NET_COUNT_LOW = $8B

;; Nonzero while the message received is a block's data, zero while it is a request.
NET_RECEIVING_DATA = $8C

;; Where the next byte received goes.
NET_POINTER = $8D

;; The checksum of the message received or being sent.
NET_CHECKSUM = $8F

;; The status message being sent: STATUS_MESSAGE's first four bytes, then TAPE_STATUS.
STATUS_BUFFER = $90

;; Both drives' status: drive 1's in the high nibble, drive 0's in the low (MAKE_TAPE_STATUS).
TAPE_STATUS = $94

;; Drive 0's status (OK to NO_DRIVE).
DRIVE_0_STATUS = $95

;; Drive 1's.
DRIVE_1_STATUS = $96

;; NET_INTERRUPT's state: NET_STATES' entry.
NET_STATE = $97

;; The work NET_INTERRUPT asks MAIN_LOOP for: 0 for none, COMMAND_WORK or RESET_WORK.
REQUEST = $9C

;; Which command: READ_WORK or WRITE_WORK.
REQUEST_COMMAND = $9D

;; A 0 for WRITE_BLOCK to write.
ZERO_BYTE = $9E

;; SYNC for WRITE_BLOCK to write; WRITE_BYTE leaves it 0, so it is stored before each use.
SYNC_BYTE = $9F

;; The bits of the byte READ_BYTES is reading that are still to come.
BITS_LEFT = $A1

;; Where READ_BYTES stops.
READ_END = $A2

;; The drive TAPE_PLACE is for.
LAST_DRIVE = $A4

;; The track TAPE_PLACE is for, as TRACK_A.
LAST_TRACK = $A5

;; The place of the next header on the tape, from the last header read; 0 at the start of the tape.
TAPE_PLACE = $A6

;; P4DATA just after the last change READ_BYTES saw.
LAST_PORT_4 = $A8

;; The drive the work is for: 0, or anything else for drive 1.
DRIVE = $A9

;; Nonzero for track A, which READ_BYTES and WRITE_BLOCK select with TRACK A/B high.
TRACK_A = $AA

;; The place of the block on its track (LOCATE).
TARGET_PLACE = $AB

;; MAIN_LOOP's ticks left before it stops the tape.
IDLE_TICKS = $AD

;; Nonzero when the last header's mark was HE_MARK, a type HE tape: block n of track B is then at place n + PLACES /
;; 2, round the track (SHIFT_PLACE).
HE_TAPE = $AE

;; The places on a track, from the headers, high byte first; 0 until a header is read.
PLACES = $AF

;; SEEK's tries left.
SEEK_TRIES = $B1

;; READ_COMMAND's tries left.
READ_TRIES = $B2

;; The block's 16-bit sum, high byte first: as read from the tape, or taken for writing.
BLOCK_SUM = $B3

;; The header last read (HEADER_LENGTH bytes after a SYNC): its mark (GW_MARK or HE_MARK).
HEADER = $B5

;; Its place, high byte first.
HEADER_PLACE = $B7

;; The place's complement.
HEADER_COMPLEMENT = $B9

;; The track's places, high byte first.
HEADER_PLACES = $BB

;; A byte that makes the header's nine bytes add up to $FF.
HEADER_CHECK = $BD

;; READ_BYTES' mask for DRIVE's motion sense.
MOTION_MASK = $BE

;; The top of the stack.
STACK_TOP = $DC

;; The last byte of RAM.
RAM_END = $FF

;; The external RAM: the block read or to write.
BLOCK_BUFFER = $0400

;; The serial interface's interrupt: runs NET_STATE's step with the byte received (NET_READ_BYTE), or else goes back
;; to waiting for a command in wake-up mode.
NET_INTERRUPT = $F800

NET_DISPATCH = $F810

;; Each NET_STATE's step.
NET_STATES = $F81B

;; Runs a command for TAPE_ID: RESET asks MAIN_LOOP to rewind and restart, STATUS sends the status, CLR sends the
;; block or the status, RECEIVE answers whether the block asked for is in BLOCK_BUFFER, SEND receives a message, and
;; type 13 is acknowledged; the rest are ignored.
;; In: A = the command
NET_COMMAND = $F827

NET_COMMAND_NOT_RESET = $F832

;; RECEIVE: acknowledges when BLOCK_BUFFER holds the block asked for (all REQUEST_LENGTH bytes match); else asks
;; MAIN_LOOP to read it and doesn't answer.
NET_RECEIVE_COMPARE = $F841

NET_RECEIVE_READ = $F84C

NET_COMMAND_NOT_RECEIVE = $F855

NET_COMMAND_NOT_SEND = $F860

;; Sends NACK.
NET_REFUSE = $F867

NET_REFUSE_DONE = $F876

;; Sends ACK.
NET_ACKNOWLEDGE = $F879

NET_ACKNOWLEDGE_DONE = $F888

;; STATUS: sends STATUS_MESSAGE with TAPE_STATUS as its last byte; the checksum, which starts at the response byte,
;; covers the four after it.
NET_STATUS_COMMAND = $F88B

NET_STATUS_DONE = $F8AC

;; CLR: sends BLOCK_BUFFER when the drive's status is below NO_PACK, else TAPE_STATUS as one byte; after a BAD_SUM it
;; empties the buffer (NO_BLOCK).
NET_CLEAR_COMMAND = $F8AF

NET_CLEAR_DRIVE_0 = $F8B9

NET_CLEAR_STATUS = $F8BC

NET_CLEAR_SEND_STATUS = $F8CA

NET_CLEAR_SEND = $F8D5

NET_CLEAR_SENT_DRIVE_0 = $F8E4

NET_CLEAR_SENT = $F8E7

NET_CLEAR_DONE = $F8F0

NET_CLEAR_FAILED = $F8F3

;; Takes the high byte of the message's length.
NET_RECEIVE_LENGTH_HIGH = $F8F6

;; Takes its low byte: a message of REQUEST_LENGTH bytes is a request, taken into REQUESTED_BLOCK; any other is a
;; block's data for BLOCK_BUFFER, whose length nothing checks.
NET_RECEIVE_LENGTH_LOW = $F8FF

NET_RECEIVE_DATA_START = $F909

NET_RECEIVE_REQUEST_START = $F919

;; Takes a data message's first byte, starting its checksum.
NET_RECEIVE_FIRST_BYTE = $F92B

;; Takes a byte of the message.
NET_RECEIVE_BYTE = $F932

;; Takes the checksum: NACK if it doesn't match; else ACK, after asking MAIN_LOOP to write a block's data.
NET_RECEIVE_CHECKSUM = $F94C

NET_RECEIVE_CHECKSUM_GOOD = $F957

NET_RECEIVE_ACKNOWLEDGE = $F95B

NET_RECEIVE_WRITE = $F95E

;; Sends a SEND response: RESPONSE_SEND, NET_COUNT high byte first, the bytes and their checksum.
;; In: X = the bytes, NET_COUNT = how many
;; Out: carry = set if SEND_BYTE gave up; DROP_ECHO giving up leaves it clear
SEND_MESSAGE = $F966

;; Sends NET_COUNT bytes, each XORed into NET_CHECKSUM, then NET_CHECKSUM, and drops the echo.
;; In: X = the bytes, NET_COUNT = how many, NET_CHECKSUM = its start
;; Out: carry = set if SEND_BYTE gave up; DROP_ECHO giving up leaves it clear
SEND_BYTES = $F97E

SEND_MESSAGE_DONE = $F99D

;; Returns from the interrupt. While MAIN_LOOP has work to do (REQUEST), it turns the receive interrupt off and drops
;; what the receiver holds, so the master's messages go unanswered until the work is done.
NET_RETURN = $F99E

;; Returns from the interrupt: NET_RETURN's end, and where the answers go when SEND_BYTE gave up, leaving the receive
;; interrupt as it is.
NET_RETURN_NOW = $F9AB

;; Sets TAPE_STATUS from both drives' status.
;; Keeps: B, X
MAKE_TAPE_STATUS = $F9AC

;; The status the data drives give (ADAMTRM 3.3i): the response, the largest message they take, BLOCK_SIZE, low byte
;; first (the order is the ROM's: ADAMTRM gives none), and the transmit code; NET_STATUS_COMMAND sends TAPE_STATUS
;; after them.
STATUS_MESSAGE = $F9B7

;; Reads the byte received.
;; Out: A = the byte (for another device's command, only its address bits), carry = set to act on it: a byte of a
;; message, or a command for TAPE_ID; clear for an overrun or framing error or another device's command
;; Keeps: X
NET_READ_BYTE = $F9BC

NET_READ_BYTE_STATE = $F9C7

NET_READ_BYTE_OTHER = $F9D6

NET_READ_BYTE_DONE = $F9D7

;; Sends a byte once the transmitter is free, or gives up (NET_ABORT).
;; In: A = the byte
;; Out: carry = set if it gave up
;; Keeps: X
SEND_BYTE = $F9D8

SEND_BYTE_WAIT = $F9DC

SEND_BYTE_TIMEOUT = $F9EA

SEND_BYTE_DONE = $F9EE

;; Waits for the byte sent to start going out (TDRE) and drops what the receiver holds, then waits for the byte
;; received after it and drops it: the data line is both the 6801's RxD and TxD (ADAMTRM), so it receives what it
;; sends. Gives up (NET_ABORT) if it takes too long, which it doesn't report: carry stays as it was, and its callers'
;; checks of it after a SEND_BYTE never branch.
;; Keeps: X
DROP_ECHO = $F9F0

DROP_ECHO_WAIT_SENT = $F9F4

DROP_ECHO_WAIT_BYTE = $F9FF

DROP_ECHO_TIMEOUT = $FA0A

;; Clears the serial interface's flags and goes back to waiting for a command.
NET_ABORT = $FA0E

;; Asks MAIN_LOOP for work.
;; In: carry = set for a reset; else A = the command (READ_WORK or WRITE_WORK)
;; Keeps: B, X
REQUEST_WORK = $FA1B

REQUEST_COMMAND_WORK = $FA23

REQUEST_WORK_DONE = $FA29

;; Power-on and reset, and the end of a RESET command: sets up the ports, the external RAM's address lines and the
;; serial interface, clears RAM, empties BLOCK_BUFFER (NO_BLOCK) and starts MAIN_LOOP.
RESET = $FA2A

RESET_CLEAR_RAM = $FA49

;; Waits for work, with interrupts on. It counts IDLE_TICKS down on the output compare flag, stopping the tape when
;; they run out; keeps each drive's status up to date with its pack: OK when a pack comes back after NO_PACK or
;; NO_DRIVE; without one, NO_DRIVE while its motion sense is high, else NO_PACK, which also empties BLOCK_BUFFER if
;; the work was last for that drive; and runs the work NET_INTERRUPT asks for (REQUEST).
MAIN_LOOP = $FA58

CHECK_PACK_1 = $FA74

NO_PACK_1 = $FA86

PACK_1 = $FA95

CHECK_PACK_0 = $FA9F

NO_PACK_0 = $FAAF

PACK_0 = $FABE

;; Runs the work asked for, with interrupts off: a reset rewinds each drive that has a pack and restarts; a read or a
;; write finds where its block is (LOCATE) and runs.
CHECK_REQUEST = $FAC8

RUN_COMMAND = $FAD9

RUN_RESET = $FAE9

RESET_DRIVE_1 = $FAF5

RESET_DONE = $FB01

;; Reads REQUESTED_BLOCK into BLOCK_BUFFER: finds it (SEEK), reads it and checks its sum, up to READ_TRIES_ALLOWED
;; times. BUFFER_BLOCK names the block even when its sum stays wrong.
READ_COMMAND = $FB04

READ_TRY = $FB0D

;; Writes BLOCK_BUFFER as REQUESTED_BLOCK: empties the buffer (NO_BLOCK), as writing shifts it out of memory, takes
;; its sum, finds the block's header (SEEK) and writes the data after it (WRITE_BLOCK), whose result isn't checked.
WRITE_COMMAND = $FB30

;; Records the work's result as DRIVE's status, then turns the serial interface's receive interrupt back on.
;; COMMAND_NO_PACK also copies REQUESTED_BLOCK's four bytes to BUFFER_BLOCK, but stores REQUESTED_DRIVE back into
;; itself, leaving BUFFER_DRIVE as it was.
COMMAND_OK = $FB46

COMMAND_NO_PACK = $FB4A

COMMAND_BAD_SUM = $FB5A

COMMAND_NOT_FOUND = $FB5E

COMMAND_DONE = $FB60

COMMAND_DONE_1 = $FB69

COMMAND_FINISHED = $FB6B

;; Starts IDLE_TICKS and MAIN_LOOP, with interrupts on.
START_IDLE = $FB76

;; Finds the header of place TARGET_PLACE on DRIVE's tape, on TRACK_A's track, so that the block's data comes next.
;; On a new drive or track it reads a header first to learn where the tape is. A place fewer than NEAR_PLACES ahead
;; it reads its way to; for one farther, or behind, it winds fast forward or in reverse, a STEP_DELAY a place, to
;; NEAR_PLACES - 1 places before it, reads a header and tries again, up to SEEK_TRIES_ALLOWED times. When a header
;; can't be read it winds back PLACES - TARGET_PLACE steps, or to the start of the tape.
;; Out: carry = set if it wasn't found
SEEK = $FB87

SEEK_TRY = $FB8B

SEEK_SAME_TRACK = $FB92

SEEK_NEW_TRACK = $FB9E

SEEK_READ_HEADER = $FBA6

SEEK_CHECK = $FBAE

SEEK_STOP = $FBB6

SEEK_DISTANCE = $FBB9

SEEK_AHEAD = $FBC1

SEEK_FAST_FORWARD = $FBCC

SEEK_FAST_FORWARD_STEP = $FBD2

SEEK_LOST = $FBE9

SEEK_BACK = $FBF5

SEEK_FAST_REVERSE_STEP = $FBFD

SEEK_AT_START = $FC14

SEEK_READ_FORWARD = $FC22

SEEK_FOUND = $FC38

;; Winds DRIVE's tape fast in reverse until it stops at its start, stops the drives, waits and sets TAPE_PLACE to 0.
;; Keeps: A, B, X
REWIND = $FC3A

REWIND_DRIVE_1 = $FC45

REWIND_START = $FC47

REWIND_WAIT = $FC4C

;; Starts DRIVE's tape forward at 20 inches a second, keeping the WRENABLEs, and waits two START_DELAYs (200 ms).
;; Keeps: A, B, X
START_FORWARD = $FC62

START_FORWARD_DRIVE_1 = $FC6D

START_FORWARD_START = $FC6F

;; Winds DRIVE's tape fast forward and waits a START_DELAY (100 ms).
;; Keeps: A, B, X
FAST_FORWARD = $FC81

FAST_FORWARD_DRIVE_1 = $FC8B

FAST_FORWARD_START = $FC8D

;; Brakes DRIVE's tape, coming from forward, while its motion sense is high, for up to 65,535 passes of a loop, then
;; stops both drives.
;; Keeps: A, B, X
STOP_FORWARD = $FC94

STOP_FORWARD_DRIVE_1 = $FCA5

STOP_FORWARD_BRAKE = $FCA9

STOP_FORWARD_WAIT = $FCAF

STOP_FORWARD_DONE = $FCB6

;; Winds DRIVE's tape fast in reverse and waits a START_DELAY (100 ms).
;; Keeps: A, B, X
FAST_REVERSE = $FCBE

FAST_REVERSE_DRIVE_1 = $FCC8

FAST_REVERSE_START = $FCCA

;; Brakes DRIVE's tape, coming from reverse, as STOP_FORWARD does.
;; Keeps: A, B, X
STOP_REVERSE = $FCD1

STOP_REVERSE_DRIVE_1 = $FCE2

STOP_REVERSE_BRAKE = $FCE6

STOP_REVERSE_WAIT = $FCEC

STOP_REVERSE_DONE = $FCF3

;; Adds up BLOCK_BUFFER's bytes.
;; Out: A = the 16-bit sum's high byte, B = its low byte
SUM_BLOCK = $FCFB

SUM_BLOCK_NEXT = $FD01

;; Waits 65,535 passes of a loop, about 0.4 seconds.
;; Keeps: A, B, X
LONG_DELAY = $FD0C

LONG_DELAY_WAIT = $FD10

;; Waits two HALF_START_DELAYs, 100 ms.
;; Keeps: A, B, X
START_DELAY = $FD15

;; Waits HALF_START_CYCLES on the output compare flag.
;; Keeps: A, B, X
HALF_START_DELAY = $FD17

HALF_START_DELAY_WAIT = $FD24

;; Waits WRITE_START_CYCLES on the output compare flag.
;; Keeps: A, B, X
WRITE_DELAY = $FD2B

WRITE_DELAY_WAIT = $FD38

;; Waits STEP_PARTS times STEP_PART_CYCLES, 224 ms: SEEK winds the tape one of these a place.
;; Keeps: A, B, X
STEP_DELAY = $FD3F

STEP_DELAY_NEXT = $FD45

;; Waits STEP_PART_CYCLES on the output compare flag.
STEP_DELAY_PART = $FD4E

STEP_DELAY_PART_WAIT = $FD59

;; Works out where REQUESTED_BLOCK is: DRIVE becomes REQUESTED_DRIVE, and when PLACES isn't known yet a header is
;; read first. Blocks below PLACES are on track B at their own place, half a track on when HE_TAPE; the rest are on
;; track A at the block less PLACES.
;; Out: TARGET_PLACE, TRACK_A, carry = set if no header could be read
;; Keeps: A, B
LOCATE = $FD5E

LOCATE_PLACE = $FD70

LOCATE_TRACK_A = $FD88

LOCATE_FAILED = $FD92

;; When HE_TAPE, moves TARGET_PLACE on by PLACES / 2, round the track.
SHIFT_PLACE = $FD99

SHIFT_PLACE_WRAP = $FDAA

SHIFT_PLACE_DONE = $FDB0

;; Out: carry = clear if drive DRIVE has a pack
;; Keeps: A, B, X
CHECK_PACK = $FDB1

CHECK_PACK_DRIVE_1 = $FDBF

CHECK_PACK_IN = $FDC5

CHECK_PACK_OUT = $FDC8

;; Out: carry = clear while DRIVE's tape moves (its motion sense high)
;; Keeps: A, B, X
CHECK_MOVING = $FDCB

CHECK_MOVING_DRIVE_1 = $FDD9

CHECK_MOVING_STOPPED = $FDDD

CHECK_MOVING_YES = $FDE0

;; Reads a block's data after a SYNC into BLOCK_BUFFER, then its sum after the next SYNC into BLOCK_SUM, and checks
;; it. It doesn't check whether READ_BYTES gave up.
;; Out: carry = set if the tape stopped (then the drives are stopped) or the sum is wrong
READ_BLOCK = $FDE3

READ_BLOCK_STOPPED = $FE07

READ_BLOCK_FAILED = $FE0A

;; Starts the tape forward (START_FORWARD) and reads headers until one is right: its mark, its place and the place's
;; complement, and its sum. HE_TAPE follows its mark; then TAPE_PLACE is its place plus 1 and PLACES its count of
;; places.
;; Out: carry = set if the tape stopped (then the drives are stopped) or READ_BYTES gave up
READ_HEADER = $FE0C

READ_HEADER_NEXT = $FE0F

READ_HEADER_CHECK = $FE36

READ_HEADER_FAILED = $FE65

;; Reads bytes from DRIVE's tape, on TRACK_A's track: waits for a SYNC, then stores the bytes after it from X up to
;; READ_END. In bi-phase mark each bit cell starts with a change of the data read and a 1 has another within it
;; (ADAMTRM). The routine samples port 4 a fixed time
;; after each change, then waits for the next: if the sample already differs from the port just after the last
;; change, the cell had a change in its middle, a 1. When the motion sense drops it stops the tape and, with PLACES
;; unknown, rewinds; else it winds back PLACES - TARGET_PLACE steps, or to the start, and stops the drives.
;; In: X = where the bytes go, READ_END = where they stop
;; Out: carry = set if it gave up
READ_BYTES = $FE6A

READ_BYTES_TRACK = $FE75

READ_BYTES_DRIVE = $FE80

READ_SYNC_BIT = $FE87

READ_SYNC_EDGE = $FE89

READ_BIT = $FEA6

READ_BIT_EDGE = $FEA8

READ_BYTES_NEXT = $FEC5

READ_BYTES_LOST = $FED3

READ_BYTES_WIND_BACK = $FEDF

READ_BYTES_REWIND = $FEEE

READ_BYTES_FAILED = $FEF1

;; Writes a block's data on DRIVE's tape, on TRACK_A's track, after the header SEEK found: with WRENABLE low, four
;; zeros, a SYNC, BLOCK_BUFFER, two zeros, a SYNC, BLOCK_SUM and a zero. WRITE_BYTE leaves each byte it writes 0.
;; Out: carry = set if the tape stopped (then the drives are stopped)
WRITE_BLOCK = $FEF6

WRITE_BLOCK_TRACK = $FF01

WRITE_BLOCK_DRIVE_1 = $FF10

WRITE_BLOCK_START = $FF16

WRITE_BLOCK_DATA = $FF51

WRITE_BLOCK_STOPPED = $FF98

;; Writes a byte in bi-phase mark: each bit cell starts with a change of WRITE_DATA, and a 1 adds one in its middle.
;; It shifts the byte out of memory, leaving 0 there.
;; In: X = where the byte is, B = P2DATA's value
;; Out: B = P2DATA's value
;; Keeps: X
WRITE_BYTE = $FF9D

WRITE_BIT = $FFA5

WRITE_BIT_FIRST = $FFAC

WRITE_BIT_REST = $FFBA

WRITE_ZERO = $FFCC

WRITE_BYTE_DONE = $FFCF

;; The interrupts the data drives don't use.
IGNORE_INTERRUPT = $FFEF

;; The MC6801's interrupt vectors.
VECTORS = $FFF0

RESET_VECTOR = $FFFE

