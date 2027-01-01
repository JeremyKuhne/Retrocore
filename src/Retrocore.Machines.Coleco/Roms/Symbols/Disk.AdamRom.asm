; rom: $F000-$FFFF sha256=1da7da84ff6ff8f147e847a351dea0e47b93487618690415967c8eff94918111
; data: $F000-$F800
; data: $F843-$F84E
; data: $F9F5-$F9F9
; data: $FE04-$FE0B
; data: $FF94-$FFEE
; data: $FFF0-$FFFF
;; The names of the Adam's disk drive 6801's firmware, $F000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6801

;; Port 1's data direction register.
P1DDR = $00

;; Port 2's data direction register.
P2DDR = $01

;; Port 1's data: the WD2793's DRQ and the drive's lines.
P1DATA = $02

;; Port 2's data: the network.
P2DATA = $03

;; Port 4's data direction register's address, which in mode 2 is on the external bus (MC6801RM figure 2-10), where
;; RESET's store selects neither the WD2793 nor the RAM.
P4DDR = $05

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

;; The RAM control register.
RAMCR = $14

;; The first byte of RAM.
RAM_START = $80

;; The block the master asked for: four bytes, low byte first; LOCATE uses only the low ten bits, so blocks 1024
;; apart are the same block.
REQUESTED_BLOCK = $80

;; The drive it is on: 0, or anything else for drive 1, which this one doesn't have.
REQUESTED_DRIVE = $84

;; The block in BLOCK_BUFFER, as REQUESTED_BLOCK.
BUFFER_BLOCK = $85

;; Its drive, or NO_BLOCK.
BUFFER_DRIVE = $89

;; The bytes of the message left to receive or send, high byte first.
NET_COUNT = $8A

;; Its low byte.
NET_COUNT_LOW = $8B

;; Where the next byte received goes.
NET_POINTER = $8C

;; The checksum of the message received or being sent.
NET_CHECKSUM = $8E

;; The status message being sent: STATUS_MESSAGE's first four bytes, then DISK_STATUS.
STATUS_BUFFER = $8F

;; Both drives' status: drive 1's in the high nibble, drive 0's in the low (MAKE_DISK_STATUS).
DISK_STATUS = $93

;; The drive's status (OK to WRITE_PROTECTED).
DRIVE_0_STATUS = $94

;; Drive 1's (REQUESTED_DRIVE nonzero), which this one doesn't have: MAIN_LOOP keeps it NO_DRIVE.
DRIVE_1_STATUS = $95

;; Set when a status has been sent; nothing reads it.
STATUS_SENT = $96

;; This drive's ADAMnet address: FIRST_DISK_ID, plus 1 for a second disk drive.
NODE = $98

;; NET_INTERRUPT's state: NET_STATES' entry.
NET_STATE = $99

;; The work NET_INTERRUPT asks MAIN_LOOP for: 0 for none, COMMAND_WORK or RESET_WORK.
REQUEST = $9E

;; Which command: READ_WORK or WRITE_WORK.
REQUEST_COMMAND = $9F

;; Where NMI returns to: where the work goes on when the WD2793's command ends.
NMI_RETURN = $A0

;; DATA_TO_RAM or RAM_TO_DATA, plus the sector's place in the block.
TRANSFER = $A2

;; The WD2793's status as NMI read it.
WD_STATUS = $A4

;; The block's track (LOCATE).
TRACK = $A5

;; The number of the block's first sector before SECTOR_SKEW: 1, 3, 5 or 7 (LOCATE).
FIRST_SECTOR = $A6

;; The sector READ_SECTOR or WRITE_SECTOR is for.
SECTOR = $A7

;; The track SEEK went to.
SEEK_TRACK = $A8

;; READ_SECTOR's or WRITE_SECTOR's tries left.
SECTOR_TRIES = $A9

;; READ_COMMAND's or WRITE_COMMAND's tries left.
BLOCK_TRIES = $AA

;; Nonzero when the head's place isn't known (after a reset, a disk taken out or a command forced to end): the next
;; command recalibrates first.
NEEDS_RESTORE = $AB

;; MAIN_LOOP's ticks left before it turns the motor off.
MOTOR_TICKS = $AC

;; The top of the stack, below FORMAT's variables.
STACK_TOP = $E8

;; The track FORMAT is writing.
FORMAT_TRACK = $E9

;; The number of the sector FORMAT writes next.
FORMAT_SECTOR = $EA

;; FORMAT's tries left for the track.
FORMAT_TRIES = $EB

;; The last byte of RAM.
RAM_END = $FF

;; The external RAM, written here: the block received or to write.
BLOCK_BUFFER = $0400

;; The WD2793's status register (read).
FDC_STATUS = $0800

;; The same RAM, read here.
BUFFER_READ = $1400

;; Its command register (write).
FDC_COMMAND = $1800

;; Its track register (write).
FDC_TRACK = $3800

;; Its sector register (write).
FDC_SECTOR = $5800

;; A read here takes the data register into the RAM at the address's low ten bits: the bus moves the byte, and the
;; value loaded is thrown away.
DATA_TO_RAM = $6C00

;; Its data register (write).
FDC_DATA = $7800

;; A read here writes the RAM's byte at the address's low ten bits to the data register.
RAM_TO_DATA = $7C00

;; The serial interface's interrupt. While MAIN_LOOP has work (REQUEST) it drops the byte (NET_LISTEN, then
;; NET_RETURN). Else it runs NET_STATE's step with the byte received (NET_READ_BYTE); after an overrun or framing
;; error it waits for the line to go idle (NET_WAIT_IDLE), and refuses a message it was in the middle of; another
;; device's command is ignored.
NET_INTERRUPT = $F801

;; Waits, with the receiver off, until the receive line has been high for IDLE_POLLS polls in a row, then listens
;; again and, if a message was coming in, refuses it (NACK).
NET_WAIT_IDLE = $F811

NET_WAIT_IDLE_NEXT = $F816

;; Listens for a command in wake-up mode and returns.
NET_LISTEN = $F82D

NET_DISPATCH = $F838

;; Each NET_STATE's step.
NET_STATES = $F843

;; Runs a command for this drive: RESET asks MAIN_LOOP to reset, STATUS sends the status, CLR sends the block or the
;; status, RECEIVE acknowledges when the block asked for is in BLOCK_BUFFER and else asks for a read, SEND receives a
;; message, and type 13 is acknowledged; the rest are ignored.
;; In: A = the command
NET_COMMAND = $F84F

NET_COMMAND_NOT_RESET = $F85C

NET_COMMAND_NOT_CLR = $F867

;; RECEIVE: acknowledges when BLOCK_BUFFER holds the block asked for (all REQUEST_LENGTH bytes match); else asks
;; MAIN_LOOP to read it and doesn't answer.
NET_RECEIVE_COMPARE = $F86E

NET_RECEIVE_READ = $F879

NET_COMMAND_NOT_RECEIVE = $F882

NET_COMMAND_NOT_SEND = $F88D

;; Sends NACK.
NET_REFUSE = $F894

NET_REFUSE_DONE = $F8A5

;; Sends ACK.
NET_ACKNOWLEDGE = $F8A8

NET_ACKNOWLEDGE_DONE = $F8B9

;; STATUS: sends STATUS_MESSAGE with DISK_STATUS as its last byte, and sets STATUS_SENT; the checksum, which starts
;; at the response byte, covers the four after it.
NET_STATUS_COMMAND = $F8BC

NET_STATUS_DONE = $F8E5

;; CLR: sends BLOCK_BUFFER when the drive's status is below NO_DISK, else DISK_STATUS as one byte; after a BAD_CRC it
;; marks the buffer empty (NO_BLOCK).
NET_CLEAR_COMMAND = $F8E8

NET_CLEAR_DRIVE_0 = $F8F2

NET_CLEAR_STATUS = $F8F5

NET_CLEAR_SEND_STATUS = $F903

NET_CLEAR_SEND = $F90E

NET_CLEAR_SENT_DRIVE_0 = $F91D

NET_CLEAR_SENT = $F920

NET_CLEAR_DONE = $F929

NET_CLEAR_FAILED = $F92C

;; Takes the high byte of the message's length.
NET_RECEIVE_LENGTH_HIGH = $F92F

;; Takes its low byte: a message of REQUEST_LENGTH bytes is a request, taken into REQUESTED_BLOCK; any other is a
;; block's data for BLOCK_BUFFER, whose length nothing checks.
NET_RECEIVE_LENGTH_LOW = $F938

NET_RECEIVE_DATA_START = $F942

NET_RECEIVE_REQUEST_START = $F94E

;; Takes a data message's first byte, starting its checksum.
NET_RECEIVE_FIRST_BYTE = $F95D

;; Takes a byte of the message.
NET_RECEIVE_BYTE = $F964

;; Takes the checksum: if it doesn't match, sets DRIVE_0_STATUS to NOT_FOUND, whichever drive the message was for,
;; and refuses (NACK); else acknowledges (ACK), after asking MAIN_LOOP to write when NET_POINTER says the message was
;; a block's data.
NET_RECEIVE_CHECKSUM = $F97E

NET_RECEIVE_CHECKSUM_GOOD = $F98D

NET_RECEIVE_ACKNOWLEDGE = $F99C

;; Sends a SEND response: RESPONSE_SEND, NET_COUNT high byte first, the bytes and their checksum.
;; In: X = the bytes, NET_COUNT = how many
;; Out: carry = set if SEND_BYTE gave up; DROP_ECHO giving up leaves it clear
SEND_MESSAGE = $F99F

;; Sends NET_COUNT bytes, each XORed into NET_CHECKSUM, then NET_CHECKSUM, and drops the echo.
;; In: X = the bytes, NET_COUNT = how many, NET_CHECKSUM = its start
;; Out: carry = set if SEND_BYTE gave up; DROP_ECHO giving up leaves it clear
SEND_BYTES = $F9B9

SEND_MESSAGE_DONE = $F9D8

;; Returns from the interrupt. While MAIN_LOOP has work to do (REQUEST), it turns the receive interrupt off, drops
;; what the receiver holds and calls DROP_ECHO. With nothing sent, DROP_ECHO gives up if no byte comes in its time,
;; and its NET_ABORT then turns the receive interrupt back on; if a byte does come, DROP_ECHO returns and the
;; interrupt stays off until START_IDLE (after the work, or on RUN_COMMAND's no-disk exit) or RESET turns it on, or,
;; after a dropped read or write for drive 1 (RUN_WORK), until the drive is powered on again. While REQUEST is set
;; NET_INTERRUPT drops every byte, so the master's messages go unanswered.
NET_RETURN = $F9D9

;; Returns from the interrupt: NET_RETURN's end, and where the answers go when SEND_BYTE gave up, leaving the receive
;; interrupt as it is.
NET_RETURN_NOW = $F9E9

;; Sets DISK_STATUS from both drives' status.
;; Keeps: B, X
MAKE_DISK_STATUS = $F9EA

;; The status the disk drive gives (ADAMTRM 3.3i): the response, the largest message it takes, BLOCK_SIZE, low byte
;; first (the order is the ROM's: ADAMTRM gives none), and the transmit code; NET_STATUS_COMMAND puts NODE in the
;; response and sends DISK_STATUS after them.
STATUS_MESSAGE = $F9F5

;; Reads the byte received.
;; Out: A = the byte (for another device's command, only its address bits), carry = set to act on it: a byte of a
;; message, or a command for this drive; clear for an overrun or framing error (then overflow = set) or another
;; device's command (then overflow = clear)
;; Keeps: X
NET_READ_BYTE = $F9FA

NET_READ_BYTE_STATE = $FA06

NET_READ_BYTE_OTHER = $FA15

NET_READ_BYTE_DONE = $FA16

;; Sends a byte once the transmitter is free, or gives up (NET_ABORT).
;; In: A = the byte
;; Out: carry = set if it gave up
;; Keeps: X
SEND_BYTE = $FA18

SEND_BYTE_WAIT = $FA1C

SEND_BYTE_TIMEOUT = $FA2A

SEND_BYTE_DONE = $FA2E

;; Waits for the byte sent to start going out (TDRE) and drops what the receiver holds, then waits for the byte
;; received after it and drops it: the data line is both the 6801's RxD and TxD (ADAMTRM), so it receives what it
;; sends. Gives up (NET_ABORT) if it takes too long, which it doesn't report: carry stays as it was, and its callers'
;; checks of it after a SEND_BYTE never branch.
;; Keeps: X
DROP_ECHO = $FA30

DROP_ECHO_WAIT_SENT = $FA34

DROP_ECHO_WAIT_BYTE = $FA3F

DROP_ECHO_TIMEOUT = $FA4A

;; Clears the serial interface's flags and goes back to waiting for a command.
NET_ABORT = $FA4E

;; Asks MAIN_LOOP for work.
;; In: carry = set for a reset; else A = the command (READ_WORK or WRITE_WORK)
;; Keeps: B, X
REQUEST_WORK = $FA5B

REQUEST_COMMAND_WORK = $FA63

REQUEST_WORK_DONE = $FA6D

;; Power-on and reset, and the end of a RESET command: sets up the ports, the serial interface and the internal RAM,
;; clears RAM, marks BLOCK_BUFFER empty (NO_BLOCK), marks the head's place unknown (NEEDS_RESTORE), takes NODE from
;; SW3 and starts MAIN_LOOP.
RESET = $FA6E

RESET_CLEAR_RAM = $FA91

;; Waits for work, with interrupts on. Each pass reads the WD2793's status, which clears its INTRQ, and makes NMI
;; return here; counts MOTOR_TICKS down on the output compare flag, turning the motor and select off when they run
;; out; while there is no work, keeps the drive's status up to date: NO_DISK while there is no disk (which also marks
;; BLOCK_BUFFER empty, NO_BLOCK, and sets NEEDS_RESTORE), and OK, with the motor started, once a disk is in after
;; NO_DISK; and runs the work NET_INTERRUPT asks for (REQUEST).
MAIN_LOOP = $FAB2

CHECK_DISK = $FADA

DISK_IN = $FAFE

CHECK_REQUEST = $FB1D

;; Runs the work asked for: a reset recalibrates and restarts; a read or a write for a drive other than 0 is dropped
;; with no status change; the drop turns nothing back on, so if NET_RETURN left the receive interrupt off, the drive
;; no longer hears the network until it is powered on again.
RUN_WORK = $FB21

;; Runs a read or a write, with interrupts off. With no disk it goes back through START_IDLE to MAIN_LOOP leaving
;; REQUEST set, so it runs again and again, restarting MOTOR_TICKS each time, until a disk is put in. It starts the
;; motor, pauses, recalibrates if NEEDS_RESTORE, then writes to READY_BLOCK and FORMAT_BLOCK are handled here; other
;; blocks are found (LOCATE) and read or written.
RUN_COMMAND = $FB2E

RUN_COMMAND_START = $FB38

RUN_COMMAND_WAIT = $FB3E

CHECK_SPECIAL_BLOCK = $FB4C

;; FORMAT_BLOCK: formats the disk, then marks BLOCK_BUFFER empty (NO_BLOCK) and sets REQUESTED_BLOCK's low two bytes
;; to $FF, storing them more than once.
CHECK_FORMAT_BLOCK = $FB5B

SPECIAL_BLOCK_DONE = $FB76

LOCATE_COMMAND = $FB7C

CHOOSE_COMMAND = $FB84

RUN_RESET = $FB91

;; Reads REQUESTED_BLOCK's two sectors into BLOCK_BUFFER, the first to its first half and the second to its second,
;; seeking the track once a try, up to BLOCK_TRIES_ALLOWED times with a RESTORE between. The second half's LDAA TRACK
;; is overwritten at once.
READ_COMMAND = $FB9A

READ_COMMAND_START = $FBA3

READ_TRY = $FBAA

;; Gives up after the last try, by the last result: NOT_FOUND for RESULT_BAD_PLACE or RESULT_NOT_FOUND, BAD_CRC for
;; RESULT_BAD_DATA, NO_DISK for RESULT_NO_DISK.
;; In: A = the result
READ_FAILED = $FBD4

READ_NOT_FOUND = $FBE7

READ_BAD_CRC = $FBEA

READ_RETRY = $FBED

;; BLOCK_BUFFER now holds REQUESTED_BLOCK.
READ_DONE = $FBF2

;; Writes BLOCK_BUFFER as REQUESTED_BLOCK's two sectors, seeking the track once a try, up to BLOCK_TRIES_ALLOWED
;; times with a RESTORE between; after the last try a RESULT_NO_DISK gives NO_DISK, a RESULT_PROTECTED
;; WRITE_PROTECTED, and the rest NOT_FOUND. With a disk in, it first marks the buffer empty (NO_BLOCK); with none it
;; gives NO_DISK at once.
WRITE_COMMAND = $FC00

WRITE_TRY = $FC11

WRITE_FAILED = $FC39

WRITE_RETRY = $FC4C

;; Records the work's result as the drive's status, then listens again (START_IDLE). COMMAND_NO_DISK also names
;; REQUESTED_BLOCK and REQUESTED_DRIVE as BUFFER_BLOCK and BUFFER_DRIVE: after a read BLOCK_BUFFER doesn't hold that
;; block, and after a write it holds the data that wasn't written.
COMMAND_OK = $FC51

COMMAND_NO_DISK = $FC55

COMMAND_BAD_CRC = $FC65

COMMAND_NOT_FOUND = $FC69

COMMAND_DONE = $FC6B

;; Not reached: records a result as DRIVE_1_STATUS.
COMMAND_DONE_DRIVE_1 = $FC6F

COMMAND_FINISHED = $FC71

;; Starts MOTOR_TICKS and MAIN_LOOP, listening with interrupts on.
START_IDLE = $FC78

;; Works out where REQUESTED_BLOCK is from its low ten bits: TRACK is the block / 4 and FIRST_SECTOR 2 x (block AND
;; 3) + 1. It also sets port 1 to the motor, select and side select, which clears ENP.
;; Out: carry = set if TRACK is TRACKS or more
;; Keeps: A, B
LOCATE = $FC86

LOCATE_DONE = $FCA1

;; Recalibrates: RESTORE with verify, waiting for its NMI, then sets the track register and SEEK_TRACK to 0. With no
;; disk, or if the disk is taken out while it steps (then the command is forced to end), it only does the last.
RESTORE = $FCA8

RESTORE_WAIT = $FCBC

RESTORE_DONE = $FCC3

;; Moves the head to a track: SEEK with verify, waiting for its NMI, then writes the track register and sets ENP from
;; INNER_TRACK in. SEEK's status isn't checked: a track not verified shows up as RECORD NOT FOUND in the read or
;; write.
;; In: A = the track
;; Out: A = RESULT_OK, or RESULT_BAD_PLACE if there is no disk, the track is TRACKS or more, or the disk was taken
;; out (then the command is forced to end); zero = set for RESULT_OK
SEEK = $FCCC

SEEK_WAIT = $FCEB

SEEK_DONE = $FCF4

SEEK_INNER = $FD07

SEEK_OK = $FD0D

SEEK_FAILED = $FD0F

;; Reads a sector into the RAM: each byte with DRQ high is moved by a read of TRANSFER's next address, until NMI ends
;; the command. Tries SECTOR_TRIES_ALLOWED times while the sector isn't found, has a CRC error or lost data.
;; In: A = the sector, TRANSFER = DATA_TO_RAM plus where it goes in BLOCK_BUFFER
;; Out: A = RESULT_OK, RESULT_BAD_PLACE (sector above SECTORS), RESULT_NOT_FOUND, RESULT_BAD_DATA or RESULT_NO_DISK
READ_SECTOR = $FD12

READ_SECTOR_TRY = $FD1C

READ_SECTOR_BYTE = $FD31

READ_SECTOR_BAD = $FD45

;; Where NMI returns when READ SECTOR ends.
READ_SECTOR_DONE = $FD49

READ_SECTOR_FOUND = $FD58

READ_SECTOR_OK = $FD65

READ_SECTOR_EXIT = $FD66

;; Writes a sector from the RAM as READ_SECTOR reads one, through RAM_TO_DATA. Tries SECTOR_TRIES_ALLOWED times while
;; the sector isn't found or data was lost.
;; In: A = the sector, TRANSFER = RAM_TO_DATA plus where it is in BLOCK_BUFFER
;; Out: A = RESULT_OK, RESULT_BAD_PLACE (sector above SECTORS), RESULT_NOT_FOUND, RESULT_PROTECTED or RESULT_NO_DISK
WRITE_SECTOR = $FD67

WRITE_SECTOR_TRY = $FD71

WRITE_SECTOR_BYTE = $FD86

WRITE_SECTOR_BAD = $FD9A

;; Where NMI returns when WRITE SECTOR ends.
WRITE_SECTOR_DONE = $FD9E

WRITE_SECTOR_FOUND = $FDAD

WRITE_SECTOR_EXIT = $FDB4

;; Turns the motor, select and side select on and waits for the disk to come up to speed (MOTOR_ON_PARTS), unless the
;; drive is already selected.
;; Keeps: A, B, X
MOTOR_ON = $FDB5

MOTOR_ON_WAIT = $FDC3

MOTOR_ON_WAIT_NEXT = $FDC6

MOTOR_ON_DONE = $FDCC

;; Not called: turns the motor and select off.
;; Keeps: A, B, X
MOTOR_OFF = $FDCF

;; Starts MOTOR_TICKS from MOTOR_TICKS_ALLOWED and the output compare for the first tick.
;; Out: A = MOTOR_TICKS_ALLOWED
;; Keeps: X
START_MOTOR_TICKS = $FDD8

;; Not reached: sets DRIVE_0_STATUS to NO_DISK, then forces the command to end (FORCE_INTERRUPT).
SET_NO_DISK = $FDE6

;; Ends the WD2793's command at once (FORCE INTERRUPT) and sets NEEDS_RESTORE.
;; Out: A = TRUE, X = FDC_COMMAND
;; Keeps: B
FORCE_INTERRUPT = $FDEB

;; Turns a sector of the block's order into the disk's (SECTOR_SKEW).
;; In: A = the sector, 1 to SECTORS
;; Out: A = the sector on the disk
;; Keeps: B, X
SKEW_SECTOR = $FDF7

;; Where each of the block order's sectors 1 to 8 is on the disk: a block's two halves are never next to each other
;; on the track.
SECTOR_SKEW = $FE04

;; The WD2793's INTRQ: reads its status, which clears INTRQ, and returns to NMI_RETURN instead of where it was
;; interrupted, by writing NMI_RETURN over the return address on the stack, so the routine that started the command
;; goes on there with the registers it had. Reads the status again a few cycles later into WD_STATUS.
NMI = $FE0C

;; Not used.
IGNORE_NMI = $FE26

;; Formats the disk, from track 39 down to 0: seeks each track, then writes it with WRITE TRACK, in double density:
;; gap 1, then for sectors 1 to SECTORS in order an ID field (track, side 0, sector, SIZE_CODE) and a data field of
;; FILL_BYTE, each with its gap, and gap bytes until the track ends at the index pulse. A track that lost data is
;; written again, up to FORMAT_TRIES_ALLOWED writes in all. Then it recalibrates. With no disk it only turns the
;; motor and select off (port 1 = SIDE_SELECT).
FORMAT = $FE27

FORMAT_START = $FE30

FORMAT_TRACK_SEEK = $FE37

;; Waits for the seek's NMI.
FORMAT_SEEK_WAIT = $FE4A

;; Where NMI returns when the seek ends.
FORMAT_SEEK_DONE = $FE4C

FORMAT_WRITE_TRACK = $FE50

FORMAT_INNER = $FE6D

FORMAT_TRACK_START = $FE75

FORMAT_GAP_1 = $FE7F

FORMAT_GAP_1_WAIT = $FE81

FORMAT_SECTOR_START = $FE8C

FORMAT_ID_ZEROS = $FE8E

FORMAT_ID_ZEROS_WAIT = $FE90

FORMAT_ID_SYNC = $FE9D

FORMAT_ID_SYNC_WAIT = $FE9F

FORMAT_ID_MARK_WAIT = $FEAC

FORMAT_ID_TRACK_WAIT = $FEB6

FORMAT_ID_SIDE_WAIT = $FEC0

FORMAT_ID_SECTOR_WAIT = $FEC9

FORMAT_ID_SIZE_WAIT = $FED6

FORMAT_ID_CRC_WAIT = $FEE0

FORMAT_GAP_2 = $FEEA

FORMAT_GAP_2_WAIT = $FEEC

FORMAT_DATA_ZEROS = $FEF9

FORMAT_DATA_ZEROS_WAIT = $FEFB

FORMAT_DATA_SYNC = $FF08

FORMAT_DATA_SYNC_WAIT = $FF0A

FORMAT_DATA_MARK_WAIT = $FF17

FORMAT_DATA_1 = $FF20

FORMAT_DATA_1_WAIT = $FF22

FORMAT_DATA_2 = $FF2D

FORMAT_DATA_2_WAIT = $FF2F

FORMAT_DATA_CRC_WAIT = $FF3C

FORMAT_GAP_3 = $FF46

FORMAT_GAP_3_WAIT = $FF48

FORMAT_GAP_4 = $FF5C

FORMAT_GAP_4_WAIT = $FF5E

;; Where NMI returns when WRITE TRACK ends: waits for BUSY to clear, then writes the track again after LOST DATA, or
;; goes on to the next.
FORMAT_TRACK_DONE = $FF68

FORMAT_NEXT_TRACK = $FF7F

FORMAT_DONE = $FF8B

FORMAT_NO_DISK = $FF8F

;; The interrupts the disk drive doesn't use.
IGNORE_INTERRUPT = $FFEF

;; The MC6801's interrupt vectors.
VECTORS = $FFF0

RESET_VECTOR = $FFFE

