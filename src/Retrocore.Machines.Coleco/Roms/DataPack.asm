;; COLECO ADAM DIGITAL DATA PACK FIRMWARE ($F800-$FFFF)
;;
;; The program of the data drives' 6801 (tape rev a 8865.u24), an MC6801 on the Memory and I/O Board that runs both
;; drives, with 1K of external RAM at $0400 for a block (ADAMTRM: "two 1024 x 4" chips), running at 1 MHz (ADAMTRM).
;; Port 4's low three lines are that RAM's high address lines (P4DDR, MC6801RM 3.4.4) and the rest inputs. It is
;; ADAMnet device 8 (TAPE_ID): NET_INTERRUPT takes the master's request for a block of a drive and its data, answers
;; its status, and hands each read, write or reset to MAIN_LOOP, which runs it with interrupts off.
;;
;; The drives are worked through the signals ADAMTRM lists (2.3.5): port 1 drives SPEED SELECT, GO FWD, GO REV and
;; BRAKE, and a STOP and a WRENABLE for each drive; port 2 drives TRACK A/B and the data to write; port 4 reads each
;; drive's MSENSE and the data read, and ports 2 and 4 read whether each drive has a pack (CIP). ADAMTRM lists one
;; drive's signals; which line is which, for which drive, is worked out from what the firmware does with each, with
;; ADAMTRM's polarities, except CIP: ADAMTRM gives it as low with a pack in, and the firmware reads a pack as high,
;; so the line reaches the 6801 inverted. The data is in bi-phase mark (ADAMTRM): READ_BYTES and WRITE_BYTE time
;; each bit cell by their instructions.
;;
;; Coleco documented none of the firmware's names, so they are the SDK's own, after what each routine does; the
;; MC6801's registers and their bits have MC6801RM's names, and the drives' signals ADAMTRM's.
;;
;; Maintained by hand. ColecoRomSourceTests check that it assembles byte-identically to the ROM.

.cpu M6801

; The MC6801's registers (MC6801RM figure 2-17), by the names its listings use; P2DATA, which they don't use,
; follows P2DDR.
;; Port 1's data direction register.
P1DDR = $0000
;; Port 2's data direction register.
P2DDR = $0001
;; Port 1's data: the drives' motion lines.
P1DATA = $0002
;; Port 2's data: the track, the data written, drive 1's pack and the network.
P2DATA = $0003
;; Port 3's data direction register; port 3 carries the external RAM's bus, so the firmware leaves it alone.
P3DDR = $0004
;; Port 4's data direction register.
P4DDR = $0005
;; Port 3's data.
P3DATA = $0006
;; Port 4's data: the drives' motion senses, drive 0's pack and the data read.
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
;; TCSR: the output compare flag, which the firmware polls: reading TCSR, then writing OUTCMP, clears it.
OCF = $40
;; RMCR: CC0, which with CC1 clear selects NRZ with the internal clock; SS1 and SS0 clear give E/16.
CC0 = $04
;; TRCS: wake-up on an idle line.
WU = $01
;; TRCS: the transmitter's enable.
TE = $02
;; TRCS: the receiver's enable.
RE = $08
;; TRCS: the receive interrupt's enable.
RIE = $10
;; TRCS: the transmit data register is empty.
TDRE = $20
;; TRCS: an overrun or framing error.
ORFE = $40
;; P4DDR: port 4's low three lines as address lines A8 to A10.
A8_A10 = $07

; Port 1's lines, all outputs: ADAMTRM's signals to the drives (2.3.5).
;; SPEED SELECT: high for 80 inches a second, low for 20.
SPEED_SELECT = $01
;; Drive 0's STOP: high stops it.
STOP_0 = $02
;; Drive 1's STOP.
STOP_1 = $04
;; GO FWD: low runs the tape forward.
GO_FORWARD = $08
;; GO REV: low runs it in reverse.
GO_REVERSE = $10
;; BRAKE: high brakes the tape.
BRAKE = $20
;; Drive 0's WRENABLE: low writes.
WRITE_ENABLE_0 = $40
;; Drive 1's WRENABLE.
WRITE_ENABLE_1 = $80
;; Both WRENABLEs.
WRITE_ENABLES = WRITE_ENABLE_0 | WRITE_ENABLE_1

; Port 1's values.
;; Both drives stopped.
MOTORS_STOPPED = WRITE_ENABLES | GO_REVERSE | GO_FORWARD | STOP_1 | STOP_0
;; Drive 0 forward at 20 inches a second.
FORWARD_0 = WRITE_ENABLES | GO_REVERSE | STOP_1
;; Drive 1 forward.
FORWARD_1 = WRITE_ENABLES | GO_REVERSE | STOP_0
;; Drive 0 forward at 80 inches a second.
FAST_FORWARD_0 = FORWARD_0 | SPEED_SELECT
;; Drive 1 fast forward.
FAST_FORWARD_1 = FORWARD_1 | SPEED_SELECT
;; Drive 0 in reverse at 80 inches a second.
FAST_REVERSE_0 = WRITE_ENABLES | GO_FORWARD | STOP_1 | SPEED_SELECT
;; Drive 1 fast reverse.
FAST_REVERSE_1 = WRITE_ENABLES | GO_FORWARD | STOP_0 | SPEED_SELECT
;; Drive 0 braking from forward.
BRAKE_FORWARD_0 = WRITE_ENABLES | BRAKE | GO_REVERSE | STOP_1
;; Drive 1 braking from forward.
BRAKE_FORWARD_1 = WRITE_ENABLES | BRAKE | GO_REVERSE | STOP_0
;; Drive 0 braking from reverse.
BRAKE_REVERSE_0 = WRITE_ENABLES | BRAKE | GO_FORWARD | STOP_1
;; Drive 1 braking from reverse.
BRAKE_REVERSE_1 = WRITE_ENABLES | BRAKE | GO_FORWARD | STOP_0

; Port 2's lines.
;; The data written (an output), ADAMTRM's DATA IN to the drive.
WRITE_DATA = $01
;; Drive 1's CIP, inverted (an input): high while it has a pack.
PACK_IN_1 = $02
;; TRACK A/B (an output): high for track A.
TRACK_A_B = $04
;; The serial interface's transmit line (an output), ADAMnet's data line.
TRANSMIT_LINE = $10

; Port 4's inputs.
;; Drive 0's MSENSE: high while its tape moves.
MOTION_SENSE_0 = $08
;; Drive 1's MSENSE.
MOTION_SENSE_1 = $10
;; Drive 0's CIP, inverted: high while it has a pack.
PACK_IN_0 = $20
;; The data read, ADAMTRM's DATA OUT from the drive.
READ_DATA = $80

; ADAMnet's messages (ADAMTRM 3.3): the type in the high nibble, the device's address in the low.
;; The data drives' address, by ADAMTRM's name.
TAPE_ID = 8
;; The bits of a message's first byte that hold the address.
ADDRESS_BITS = $0F
;; The command that resets a device.
COMMAND_RESET = $00
;; The command that asks for a device's status.
COMMAND_STATUS = $10
;; The command that clears a device to send (ADAMTRM's CLR).
COMMAND_CLR = $30
;; The command that asks whether a device has a message to send.
COMMAND_RECEIVE = $40
;; The command that sends a device data.
COMMAND_SEND = $60
;; Type 13, which the master sends (its firmware) but ADAMTRM doesn't list; the data drives acknowledge it.
COMMAND_13 = $D0
;; The response that gives a device's status.
RESPONSE_STATUS = $80
;; The response that acknowledges a command.
RESPONSE_ACK = $90
;; The response that sends the master data.
RESPONSE_SEND = $B0
;; The response that refuses a command.
RESPONSE_NACK = $C0
;; The status's transmit code for a device that sends blocks (ADAMTRM 3.3i).
BLOCK_MODE = 1
;; The bytes of the status after its first.
STATUS_LENGTH = 4
;; The bytes of a message that asks for a block: REQUESTED_BLOCK and REQUESTED_DRIVE.
REQUEST_LENGTH = 5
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
;; A data message's first byte.
NET_FIRST_BYTE_STATE = 3
;; A request's bytes, or a data message's after its first.
NET_BYTE_STATE = 4
;; Its checksum.
NET_CHECKSUM_STATE = 5

; A drive's status (ADAMTRM's TEST_TAPE and its listing).
;; All right.
OK = 0
;; The block's sum was wrong after READ_TRIES_ALLOWED reads.
BAD_SUM = 1
;; The block wasn't found.
NOT_FOUND = 2
;; No pack in the drive.
NO_PACK = 3
;; No drive: no pack, and its motion sense high.
NO_DRIVE = 4

; REQUEST's values.
;; A reset.
RESET_WORK = $FF
;; A read or a write (REQUEST_COMMAND).
COMMAND_WORK = $AA
;; REQUEST_COMMAND: a read.
READ_WORK = $0B
;; REQUEST_COMMAND: a write.
WRITE_WORK = $0C

; Memory.
;; The first byte of RAM.
RAM_START = $0080
;; The last byte of RAM.
RAM_END = $00FF
;; The top of the stack.
STACK_TOP = $00DC
;; The external RAM: the block read or to write.
BLOCK_BUFFER = $0400
;; A block's bytes (ADAMTRM: 1K).
BLOCK_SIZE = $0400
;; BUFFER_DRIVE's value while BLOCK_BUFFER holds no block read from tape.
NO_BLOCK = $FF

; The tape.
;; The byte that comes before each part of a block on the tape.
SYNC = $16
;; The mark of a type GW tape's headers (ADAMTRM: block 0 at the end).
GW_MARK = ('G' << 8) | 'W'
;; The mark of a type HE tape's headers (ADAMTRM: block 0 in the middle): track B's blocks are half a track on
;; (HE_TAPE).
HE_MARK = ('H' << 8) | 'E'
;; A header's bytes (HEADER).
HEADER_LENGTH = 9
;; How many times READ_COMMAND reads a block before BAD_SUM (ADAMTRM: "a maximum of three attempts").
READ_TRIES_ALLOWED = 3
;; How many times SEEK tries.
SEEK_TRIES_ALLOWED = 6
;; SEEK reads its way forward to a place fewer than this ahead, and winds to one farther.
NEAR_PLACES = 5

; Time, in E cycles of the 1 MHz clock.
;; MAIN_LOOP's tick: 2 ms.
IDLE_TICK_CYCLES = $07D0
;; The ticks after a piece of work before MAIN_LOOP stops the tape: about half a second.
IDLE_TICKS_ALLOWED = $FA
;; HALF_START_DELAY's wait: 50 ms.
HALF_START_CYCLES = $C350
;; WRITE_DELAY's wait: 1 ms.
WRITE_START_CYCLES = $03E8
;; STEP_DELAY's parts.
STEP_PARTS = 7
;; Each part: 32 ms.
STEP_PART_CYCLES = $7D00

; Flags.
;; True.
TRUE = 1

; Variables.
;; The block the master asked for: four bytes, low byte first; LOCATE uses the low two.
REQUESTED_BLOCK = $0080
;; The drive it is on: 0, or anything else for drive 1.
REQUESTED_DRIVE = $0084
;; The block in BLOCK_BUFFER, as REQUESTED_BLOCK.
BUFFER_BLOCK = $0085
;; Its drive, or NO_BLOCK.
BUFFER_DRIVE = $0089
;; The bytes of the message left to receive or send, high byte first.
NET_COUNT = $008A
;; Its low byte.
NET_COUNT_LOW = $008B
;; Nonzero while the message received is a block's data, zero while it is a request.
NET_RECEIVING_DATA = $008C
;; Where the next byte received goes.
NET_POINTER = $008D
;; The checksum of the message received or being sent.
NET_CHECKSUM = $008F
;; The status message being sent: STATUS_MESSAGE's first four bytes, then TAPE_STATUS.
STATUS_BUFFER = $0090
;; Both drives' status: drive 1's in the high nibble, drive 0's in the low (MAKE_TAPE_STATUS).
TAPE_STATUS = $0094
;; Drive 0's status (OK to NO_DRIVE).
DRIVE_0_STATUS = $0095
;; Drive 1's.
DRIVE_1_STATUS = $0096
;; NET_INTERRUPT's state: NET_STATES' entry.
NET_STATE = $0097
;; The work NET_INTERRUPT asks MAIN_LOOP for: 0 for none, COMMAND_WORK or RESET_WORK.
REQUEST = $009C
;; Which command: READ_WORK or WRITE_WORK.
REQUEST_COMMAND = $009D
;; A 0 for WRITE_BLOCK to write.
ZERO_BYTE = $009E
;; SYNC for WRITE_BLOCK to write; WRITE_BYTE leaves it 0, so it is stored before each use.
SYNC_BYTE = $009F
;; The bits of the byte READ_BYTES is reading that are still to come.
BITS_LEFT = $00A1
;; Where READ_BYTES stops.
READ_END = $00A2
;; The drive TAPE_PLACE is for.
LAST_DRIVE = $00A4
;; The track TAPE_PLACE is for, as TRACK_A.
LAST_TRACK = $00A5
;; The place of the next header on the tape, from the last header read; 0 at the start of the tape.
TAPE_PLACE = $00A6
;; P4DATA just after the last change READ_BYTES saw.
LAST_PORT_4 = $00A8
;; The drive the work is for: 0, or anything else for drive 1.
DRIVE = $00A9
;; Nonzero for track A, which READ_BYTES and WRITE_BLOCK select with TRACK A/B high.
TRACK_A = $00AA
;; The place of the block on its track (LOCATE).
TARGET_PLACE = $00AB
;; MAIN_LOOP's ticks left before it stops the tape.
IDLE_TICKS = $00AD
;; Nonzero when the last header's mark was HE_MARK, a type HE tape: block n of track B is then at place n + PLACES /
;; 2, round the track (SHIFT_PLACE).
HE_TAPE = $00AE
;; The places on a track, from the headers, high byte first; 0 until a header is read.
PLACES = $00AF
;; SEEK's tries left.
SEEK_TRIES = $00B1
;; READ_COMMAND's tries left.
READ_TRIES = $00B2
;; The block's 16-bit sum, high byte first: as read from the tape, or taken for writing.
BLOCK_SUM = $00B3
;; The header last read (HEADER_LENGTH bytes after a SYNC): its mark (GW_MARK or HE_MARK).
HEADER = $00B5
;; Its place, high byte first.
HEADER_PLACE = $00B7
;; The place's complement.
HEADER_COMPLEMENT = $00B9
;; The track's places, high byte first.
HEADER_PLACES = $00BB
;; A byte that makes the header's nine bytes add up to $FF.
HEADER_CHECK = $00BD
;; READ_BYTES' mask for DRIVE's motion sense.
MOTION_MASK = $00BE

.org $F800

;; The serial interface's interrupt: runs NET_STATE's step with the byte received (NET_READ_BYTE), or else goes back
;; to waiting for a command in wake-up mode.
NET_INTERRUPT:
    JSR NET_READ_BYTE
    BCS NET_DISPATCH
    LDAB #RIE | RE | TE | WU
    STAB TRCS
    LDAA #NET_COMMAND_STATE
    STAA NET_STATE
    JMP NET_RETURN
NET_DISPATCH:
    LDAB NET_STATE
    ASLB
    LDX #NET_STATES
    ABX
    LDX $00,X
    JMP $00,X

;; Each NET_STATE's step.
NET_STATES:
    .dbyt NET_COMMAND, NET_RECEIVE_LENGTH_HIGH, NET_RECEIVE_LENGTH_LOW, NET_RECEIVE_FIRST_BYTE, NET_RECEIVE_BYTE
    .dbyt NET_RECEIVE_CHECKSUM

;; Runs a command for TAPE_ID: RESET asks MAIN_LOOP to rewind and restart, STATUS sends the status, CLR sends the
;; block or the status, RECEIVE answers whether the block asked for is in BLOCK_BUFFER, SEND receives a message, and
;; type 13 is acknowledged; the rest are ignored.
;; In: A = the command
NET_COMMAND:
    CMPA #COMMAND_RESET | TAPE_ID
    BNE NET_COMMAND_NOT_RESET
    SEC
    JSR REQUEST_WORK
    JMP NET_RETURN
NET_COMMAND_NOT_RESET:
    CMPA #COMMAND_STATUS | TAPE_ID
    BEQ NET_STATUS_COMMAND
    CMPA #COMMAND_CLR | TAPE_ID
    BEQ NET_CLEAR_COMMAND
    CMPA #COMMAND_RECEIVE | TAPE_ID
    BNE NET_COMMAND_NOT_RECEIVE
    LDX #REQUEST_LENGTH

;; RECEIVE: acknowledges when BLOCK_BUFFER holds the block asked for (all REQUEST_LENGTH bytes match); else asks
;; MAIN_LOOP to read it and doesn't answer.
NET_RECEIVE_COMPARE:
    LDAA REQUESTED_BLOCK - 1,X
    CMPA BUFFER_BLOCK - 1,X
    BNE NET_RECEIVE_READ
    DEX
    BNE NET_RECEIVE_COMPARE
    BRA NET_ACKNOWLEDGE
NET_RECEIVE_READ:
    LDAA #READ_WORK
    CLC
    JSR REQUEST_WORK
    JMP NET_RETURN
NET_COMMAND_NOT_RECEIVE:
    CMPA #COMMAND_SEND | TAPE_ID
    BNE NET_COMMAND_NOT_SEND
    LDAA #NET_LENGTH_HIGH_STATE
    STAA NET_STATE
    JMP NET_RETURN
NET_COMMAND_NOT_SEND:
    CMPA #COMMAND_13 | TAPE_ID
    BEQ NET_ACKNOWLEDGE
    JMP NET_RETURN

;; Sends NACK.
NET_REFUSE:
    LDAA #RESPONSE_NACK | TAPE_ID
    JSR SEND_BYTE
    BCS NET_REFUSE_DONE
    JSR DROP_ECHO
    BCS NET_REFUSE_DONE
    JMP NET_RETURN
NET_REFUSE_DONE:
    JMP NET_RETURN_NOW

;; Sends ACK.
NET_ACKNOWLEDGE:
    LDAA #RESPONSE_ACK | TAPE_ID
    JSR SEND_BYTE
    BCS NET_ACKNOWLEDGE_DONE
    JSR DROP_ECHO
    BCS NET_ACKNOWLEDGE_DONE
    JMP NET_RETURN
NET_ACKNOWLEDGE_DONE:
    JMP NET_RETURN_NOW

;; STATUS: sends STATUS_MESSAGE with TAPE_STATUS as its last byte; the checksum, which starts at the response byte,
;; covers the four after it.
NET_STATUS_COMMAND:
    LDD STATUS_MESSAGE
    STD STATUS_BUFFER
    LDD STATUS_MESSAGE + 2
    STD STATUS_BUFFER + 2
    JSR MAKE_TAPE_STATUS
    LDX #STATUS_BUFFER
    LDD #STATUS_LENGTH + 1
    STD NET_COUNT
    LDAA #RESPONSE_STATUS | TAPE_ID
    STAA NET_CHECKSUM
    JSR SEND_BYTES
    BCS NET_STATUS_DONE
    JMP NET_RETURN
NET_STATUS_DONE:
    JMP NET_RETURN_NOW

;; CLR: sends BLOCK_BUFFER when the drive's status is below NO_PACK, else TAPE_STATUS as one byte; after a BAD_SUM it
;; empties the buffer (NO_BLOCK).
NET_CLEAR_COMMAND:
    TST REQUESTED_DRIVE
    BEQ NET_CLEAR_DRIVE_0
    LDAA >DRIVE_1_STATUS
    BRA NET_CLEAR_STATUS
NET_CLEAR_DRIVE_0:
    LDAA >DRIVE_0_STATUS
NET_CLEAR_STATUS:
    CMPA #NO_PACK
    BCC NET_CLEAR_SEND_STATUS
    LDX #BLOCK_BUFFER
    LDD #BLOCK_SIZE
    STD NET_COUNT
    BRA NET_CLEAR_SEND
NET_CLEAR_SEND_STATUS:
    JSR MAKE_TAPE_STATUS
    LDX #TAPE_STATUS
    LDD #1
    STD NET_COUNT
NET_CLEAR_SEND:
    JSR SEND_MESSAGE
    BCS NET_CLEAR_FAILED
    TST REQUESTED_DRIVE
    BEQ NET_CLEAR_SENT_DRIVE_0
    LDAA >DRIVE_1_STATUS
    BRA NET_CLEAR_SENT
NET_CLEAR_SENT_DRIVE_0:
    LDAA >DRIVE_0_STATUS
NET_CLEAR_SENT:
    CMPA #BAD_SUM
    BNE NET_CLEAR_DONE
    LDAA #NO_BLOCK
    STAA >BUFFER_DRIVE
NET_CLEAR_DONE:
    JMP NET_RETURN
NET_CLEAR_FAILED:
    JMP NET_RETURN_NOW

;; Takes the high byte of the message's length.
NET_RECEIVE_LENGTH_HIGH:
    STAA NET_COUNT
    LDAA #NET_LENGTH_LOW_STATE
    STAA NET_STATE
    JMP NET_RETURN

;; Takes its low byte: a message of REQUEST_LENGTH bytes is a request, taken into REQUESTED_BLOCK; any other is a
;; block's data for BLOCK_BUFFER, whose length nothing checks.
NET_RECEIVE_LENGTH_LOW:
    STAA NET_COUNT_LOW
    CMPA #REQUEST_LENGTH
    BNE NET_RECEIVE_DATA_START
    LDAA NET_COUNT
    BEQ NET_RECEIVE_REQUEST_START
NET_RECEIVE_DATA_START:
    LDAA #NET_FIRST_BYTE_STATE
    STAA NET_STATE
    LDAA #TRUE
    STAA NET_RECEIVING_DATA
    LDD #BLOCK_BUFFER
    STD NET_POINTER
    JMP NET_RETURN
NET_RECEIVE_REQUEST_START:
    LDAA #NET_BYTE_STATE
    STAA NET_STATE
    CLR NET_RECEIVING_DATA
    LDD #REQUESTED_BLOCK
    STD NET_POINTER
    CLR NET_CHECKSUM
    JMP NET_RETURN

;; Takes a data message's first byte, starting its checksum.
NET_RECEIVE_FIRST_BYTE:
    LDAB #NET_BYTE_STATE
    STAB NET_STATE
    CLR NET_CHECKSUM

;; Takes a byte of the message.
NET_RECEIVE_BYTE:
    LDX NET_POINTER
    STAA $00,X
    INX
    STX NET_POINTER
    EORA NET_CHECKSUM
    STAA NET_CHECKSUM
    LDD NET_COUNT
    SUBD #1
    STD NET_COUNT
    BNE NET_RETURN
    LDAA #NET_CHECKSUM_STATE
    STAA NET_STATE
    BRA NET_RETURN

;; Takes the checksum: NACK if it doesn't match; else ACK, after asking MAIN_LOOP to write a block's data.
NET_RECEIVE_CHECKSUM:
    LDAB #NET_COMMAND_STATE
    STAB NET_STATE
    CMPA NET_CHECKSUM
    BEQ NET_RECEIVE_CHECKSUM_GOOD
    JMP NET_REFUSE
NET_RECEIVE_CHECKSUM_GOOD:
    LDAA NET_RECEIVING_DATA
    BNE NET_RECEIVE_WRITE
NET_RECEIVE_ACKNOWLEDGE:
    JMP NET_ACKNOWLEDGE
NET_RECEIVE_WRITE:
    CLC
    LDAA #WRITE_WORK
    JSR REQUEST_WORK
    BRA NET_RECEIVE_ACKNOWLEDGE

;; Sends a SEND response: RESPONSE_SEND, NET_COUNT high byte first, the bytes and their checksum.
;; In: X = the bytes, NET_COUNT = how many
;; Out: carry = set if SEND_BYTE gave up; DROP_ECHO giving up leaves it clear
SEND_MESSAGE:
    LDAA #RESPONSE_SEND | TAPE_ID
    JSR SEND_BYTE
    BCS SEND_MESSAGE_DONE
    LDAA NET_COUNT
    JSR SEND_BYTE
    BCS SEND_MESSAGE_DONE
    LDAA NET_COUNT_LOW
    JSR SEND_BYTE
    BCS SEND_MESSAGE_DONE
    CLR NET_CHECKSUM

;; Sends NET_COUNT bytes, each XORed into NET_CHECKSUM, then NET_CHECKSUM, and drops the echo.
;; In: X = the bytes, NET_COUNT = how many, NET_CHECKSUM = its start
;; Out: carry = set if SEND_BYTE gave up; DROP_ECHO giving up leaves it clear
SEND_BYTES:
    LDAA $00,X
    JSR SEND_BYTE
    BCS SEND_MESSAGE_DONE
    EORA NET_CHECKSUM
    STAA NET_CHECKSUM
    INX
    LDD NET_COUNT
    SUBD #1
    STD NET_COUNT
    BNE SEND_BYTES
    LDAA NET_CHECKSUM
    JSR SEND_BYTE
    BCS SEND_MESSAGE_DONE
    JSR DROP_ECHO
SEND_MESSAGE_DONE:
    RTS

;; Returns from the interrupt. While MAIN_LOOP has work to do (REQUEST), it turns the receive interrupt off and drops
;; what the receiver holds, so the master's messages go unanswered until the work is done.
NET_RETURN:
    TST REQUEST
    BEQ NET_RETURN_NOW
    LDAA #RE | TE
    STAA TRCS
    LDAA TRCS
    LDAA RX

;; Returns from the interrupt: NET_RETURN's end, and where the answers go when SEND_BYTE gave up, leaving the receive
;; interrupt as it is.
NET_RETURN_NOW:
    RTI

;; Sets TAPE_STATUS from both drives' status.
;; Keeps: B, X
MAKE_TAPE_STATUS:
    LDAA DRIVE_1_STATUS
    ASLA
    ASLA
    ASLA
    ASLA
    ORAA DRIVE_0_STATUS
    STAA TAPE_STATUS
    RTS

;; The status the data drives give (ADAMTRM 3.3i): the response, the largest message they take, BLOCK_SIZE, low byte
;; first (the order is the ROM's: ADAMTRM gives none), and the transmit code; NET_STATUS_COMMAND sends TAPE_STATUS
;; after them.
STATUS_MESSAGE:
    .byte RESPONSE_STATUS | TAPE_ID
    .byte <BLOCK_SIZE, >BLOCK_SIZE, BLOCK_MODE

    ; Not used.
    .byte $00

;; Reads the byte received.
;; Out: A = the byte (for another device's command, only its address bits), carry = set to act on it: a byte of a
;; message, or a command for TAPE_ID; clear for an overrun or framing error or another device's command
;; Keeps: X
NET_READ_BYTE:
    SEC
    LDAB TRCS
    LDAA RX
    ANDB #ORFE
    BEQ NET_READ_BYTE_STATE
    CLC
    RTS
NET_READ_BYTE_STATE:
    LDAB NET_STATE
    BNE NET_READ_BYTE_DONE
    TAB
    ANDA #ADDRESS_BITS
    CMPA #TAPE_ID
    BNE NET_READ_BYTE_OTHER
    TBA
    SEC
    BRA NET_READ_BYTE_DONE
NET_READ_BYTE_OTHER:
    CLC
NET_READ_BYTE_DONE:
    RTS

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

;; Waits for the byte sent to start going out (TDRE) and drops what the receiver holds, then waits for the byte
;; received after it and drops it: the data line is both the 6801's RxD and TxD (ADAMTRM), so it receives what it
;; sends. Gives up (NET_ABORT) if it takes too long, which it doesn't report: carry stays as it was, and its callers'
;; checks of it after a SEND_BYTE never branch.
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

;; Asks MAIN_LOOP for work.
;; In: carry = set for a reset; else A = the command (READ_WORK or WRITE_WORK)
;; Keeps: B, X
REQUEST_WORK:
    BCC REQUEST_COMMAND_WORK
    LDAA #RESET_WORK
    STAA REQUEST
    BRA REQUEST_WORK_DONE
REQUEST_COMMAND_WORK:
    STAA REQUEST_COMMAND
    LDAA #COMMAND_WORK
    STAA REQUEST
REQUEST_WORK_DONE:
    RTS

;; Power-on and reset, and the end of a RESET command: sets up the ports, the external RAM's address lines and the
;; serial interface, clears RAM, empties BLOCK_BUFFER (NO_BLOCK) and starts MAIN_LOOP.
RESET:
    SEI
    LDS #STACK_TOP
    LDAA #MOTORS_STOPPED
    STAA P1DATA
    LDAA #$FF                       ; port 1 out: the drives
    STAA P1DDR
    LDAA #TRANSMIT_LINE | TRACK_A_B | WRITE_DATA
    STAA P2DDR
    LDAA #A8_A10
    STAA P4DDR
    LDAA #CC0
    STAA RMCR
    LDAA #RIE | RE | TE
    STAA TRCS
    LDX #RAM_END
RESET_CLEAR_RAM:
    CLR $00,X
    DEX
    CPX #RAM_START
    BCC RESET_CLEAR_RAM
    DEC BUFFER_DRIVE
    CLI
    JMP START_IDLE

;; Waits for work, with interrupts on. It counts IDLE_TICKS down on the output compare flag, stopping the tape when
;; they run out; keeps each drive's status up to date with its pack: OK when a pack comes back after NO_PACK or
;; NO_DRIVE; without one, NO_DRIVE while its motion sense is high, else NO_PACK, which also empties BLOCK_BUFFER if
;; the work was last for that drive; and runs the work NET_INTERRUPT asks for (REQUEST).
MAIN_LOOP:
    TST IDLE_TICKS
    BEQ CHECK_PACK_1
    LDAA #OCF
    BITA TCSR
    BEQ CHECK_PACK_1
    LDAA TCSR
    LDD TIMER
    ADDD #IDLE_TICK_CYCLES
    STD OUTCMP
    DEC IDLE_TICKS
    BNE CHECK_PACK_1
    JSR STOP_FORWARD
CHECK_PACK_1:
    LDAA P2DATA
    BITA #PACK_IN_1
    BNE PACK_1
    LDAA P4DATA
    BITA #MOTION_SENSE_1
    BEQ NO_PACK_1
    LDAB #NO_DRIVE
    STAB DRIVE_1_STATUS
    BRA CHECK_PACK_0
NO_PACK_1:
    LDAB #NO_PACK
    STAB DRIVE_1_STATUS
    TST DRIVE
    BEQ CHECK_PACK_0
    LDAA #NO_BLOCK
    STAA BUFFER_DRIVE
    BRA CHECK_PACK_0
PACK_1:
    LDAA DRIVE_1_STATUS
    CMPA #NO_PACK
    BCS CHECK_PACK_0
    LDAB #OK
    STAB DRIVE_1_STATUS
CHECK_PACK_0:
    LDAA P4DATA
    BITA #PACK_IN_0
    BNE PACK_0
    BITA #MOTION_SENSE_0
    BEQ NO_PACK_0
    LDAB #NO_DRIVE
    STAB DRIVE_0_STATUS
    BRA CHECK_REQUEST
NO_PACK_0:
    LDAB #NO_PACK
    STAB DRIVE_0_STATUS
    TST DRIVE
    BNE CHECK_REQUEST
    LDAA #NO_BLOCK
    STAA BUFFER_DRIVE
    BRA CHECK_REQUEST
PACK_0:
    LDAA DRIVE_0_STATUS
    CMPA #NO_PACK
    BCS CHECK_REQUEST
    LDAB #OK
    STAB DRIVE_0_STATUS

;; Runs the work asked for, with interrupts off: a reset rewinds each drive that has a pack and restarts; a read or a
;; write finds where its block is (LOCATE) and runs.
CHECK_REQUEST:
    LDAA REQUEST
    BEQ MAIN_LOOP
    SEI
    CMPA #RESET_WORK
    BEQ RUN_RESET
    JSR LOCATE
    BCC RUN_COMMAND
    JMP COMMAND_NOT_FOUND
RUN_COMMAND:
    CMPA #COMMAND_WORK
    BNE COMMAND_OK
    LDAA REQUEST_COMMAND
    CMPA #READ_WORK
    BEQ READ_COMMAND
    CMPA #WRITE_WORK
    BEQ WRITE_COMMAND
    BNE COMMAND_OK
RUN_RESET:
    LDAA #0
    STAA DRIVE
    JSR CHECK_PACK
    BCS RESET_DRIVE_1
    JSR REWIND
RESET_DRIVE_1:
    LDAA #1
    STAA DRIVE
    JSR CHECK_PACK
    BCS RESET_DONE
    JSR REWIND
RESET_DONE:
    JMP RESET

;; Reads REQUESTED_BLOCK into BLOCK_BUFFER: finds it (SEEK), reads it and checks its sum, up to READ_TRIES_ALLOWED
;; times. BUFFER_BLOCK names the block even when its sum stays wrong.
READ_COMMAND:
    JSR CHECK_PACK
    BCS COMMAND_NO_PACK
    LDAA #READ_TRIES_ALLOWED
    STAA READ_TRIES
READ_TRY:
    JSR SEEK
    BCS COMMAND_NOT_FOUND
    JSR READ_BLOCK
    LDD REQUESTED_BLOCK
    STD BUFFER_BLOCK
    LDD REQUESTED_BLOCK + 2
    STD BUFFER_BLOCK + 2
    LDAA REQUESTED_DRIVE
    STAA BUFFER_DRIVE
    JSR SUM_BLOCK
    SUBD >BLOCK_SUM
    BEQ COMMAND_OK
    DEC READ_TRIES
    BNE READ_TRY
    BRA COMMAND_BAD_SUM

;; Writes BLOCK_BUFFER as REQUESTED_BLOCK: empties the buffer (NO_BLOCK), as writing shifts it out of memory, takes
;; its sum, finds the block's header (SEEK) and writes the data after it (WRITE_BLOCK), whose result isn't checked.
WRITE_COMMAND:
    JSR CHECK_PACK
    BCS COMMAND_NO_PACK
    LDAA #NO_BLOCK
    STAA BUFFER_DRIVE
    JSR SUM_BLOCK
    STD BLOCK_SUM
    JSR SEEK
    BCS COMMAND_NOT_FOUND
    JSR WRITE_BLOCK

;; Records the work's result as DRIVE's status, then turns the serial interface's receive interrupt back on.
;; COMMAND_NO_PACK also copies REQUESTED_BLOCK's four bytes to BUFFER_BLOCK, but stores REQUESTED_DRIVE back into
;; itself, leaving BUFFER_DRIVE as it was.
COMMAND_OK:
    LDAA #OK
    BRA COMMAND_DONE
COMMAND_NO_PACK:
    LDD REQUESTED_BLOCK
    STD BUFFER_BLOCK
    LDD REQUESTED_BLOCK + 2
    STD BUFFER_BLOCK + 2
    LDAA REQUESTED_DRIVE
    STAA REQUESTED_DRIVE
    LDAA #NO_PACK
    BRA COMMAND_DONE
COMMAND_BAD_SUM:
    LDAA #BAD_SUM
    BRA COMMAND_DONE
COMMAND_NOT_FOUND:
    LDAA #NOT_FOUND
COMMAND_DONE:
    TST DRIVE
    BNE COMMAND_DONE_1
    STAA DRIVE_0_STATUS
    BRA COMMAND_FINISHED
COMMAND_DONE_1:
    STAA DRIVE_1_STATUS
COMMAND_FINISHED:
    CLR REQUEST
    LDAA TRCS
    LDAA RX
    LDAA #RIE | RE | TE | WU
    STAA TRCS

;; Starts IDLE_TICKS and MAIN_LOOP, with interrupts on.
START_IDLE:
    LDAA TCSR
    LDD TIMER
    ADDD #IDLE_TICK_CYCLES
    STD OUTCMP
    LDAA #IDLE_TICKS_ALLOWED
    STAA IDLE_TICKS
    CLI
    JMP MAIN_LOOP

;; Finds the header of place TARGET_PLACE on DRIVE's tape, on TRACK_A's track, so that the block's data comes next.
;; On a new drive or track it reads a header first to learn where the tape is. A place fewer than NEAR_PLACES ahead
;; it reads its way to; for one farther, or behind, it winds fast forward or in reverse, a STEP_DELAY a place, to
;; NEAR_PLACES - 1 places before it, reads a header and tries again, up to SEEK_TRIES_ALLOWED times. When a header
;; can't be read it winds back PLACES - TARGET_PLACE steps, or to the start of the tape.
;; Out: carry = set if it wasn't found
SEEK:
    LDAA #SEEK_TRIES_ALLOWED
    STAA SEEK_TRIES
SEEK_TRY:
    TST SEEK_TRIES
    BNE SEEK_SAME_TRACK
    SEC
    RTS
SEEK_SAME_TRACK:
    LDAA DRIVE
    CMPA LAST_DRIVE
    BNE SEEK_NEW_TRACK
    LDAA TRACK_A
    CMPA LAST_TRACK
    BEQ SEEK_DISTANCE
SEEK_NEW_TRACK:
    LDAA DRIVE
    STAA LAST_DRIVE
    LDAA TRACK_A
    STAA LAST_TRACK
SEEK_READ_HEADER:
    JSR READ_HEADER
    BCC SEEK_CHECK
    JMP SEEK_LOST
SEEK_CHECK:
    LDD HEADER_PLACE
    SUBD TARGET_PLACE
    BNE SEEK_STOP
    CLC
    RTS
SEEK_STOP:
    JSR STOP_FORWARD
SEEK_DISTANCE:
    LDD TARGET_PLACE
    SUBD TAPE_PLACE
    BNE SEEK_AHEAD
    BRA SEEK_READ_FORWARD
SEEK_AHEAD:
    TSTA
    BMI SEEK_BACK
    BNE SEEK_FAST_FORWARD
    CMPB #NEAR_PLACES
    BCC SEEK_FAST_FORWARD
    BRA SEEK_READ_FORWARD
SEEK_FAST_FORWARD:
    SUBD #NEAR_PLACES - 1
    JSR FAST_FORWARD
SEEK_FAST_FORWARD_STEP:
    JSR STEP_DELAY
    JSR CHECK_MOVING
    BCS SEEK_LOST
    SUBD #1
    BNE SEEK_FAST_FORWARD_STEP
    JSR STOP_FORWARD
    DEC SEEK_TRIES
    BNE SEEK_READ_HEADER
    SEC
    RTS
SEEK_LOST:
    JSR STOP_FORWARD
    LDD PLACES
    SUBD TARGET_PLACE
    JSR FAST_REVERSE
    BRA SEEK_FAST_REVERSE_STEP
SEEK_BACK:
    COMA
    COMB
    ADDD #NEAR_PLACES
    JSR FAST_REVERSE
SEEK_FAST_REVERSE_STEP:
    JSR STEP_DELAY
    JSR CHECK_MOVING
    BCS SEEK_AT_START
    SUBD #1
    BNE SEEK_FAST_REVERSE_STEP
    JSR STOP_REVERSE
    DEC SEEK_TRIES
    BNE SEEK_READ_HEADER
    SEC
    RTS
SEEK_AT_START:
    JSR STOP_REVERSE
    LDD #0
    STD TAPE_PLACE
    DEC SEEK_TRIES
    JMP SEEK_TRY
SEEK_READ_FORWARD:
    JSR READ_HEADER
    BCS SEEK_LOST
    LDD TARGET_PLACE
    SUBD HEADER_PLACE
    BEQ SEEK_FOUND
    BPL SEEK_READ_FORWARD
    JSR STOP_FORWARD
    DEC SEEK_TRIES
    JMP SEEK_TRY
SEEK_FOUND:
    CLC
    RTS

;; Winds DRIVE's tape fast in reverse until it stops at its start, stops the drives, waits and sets TAPE_PLACE to 0.
;; Keeps: A, B, X
REWIND:
    PSHB
    PSHA
    TST DRIVE
    BNE REWIND_DRIVE_1
    LDAA #FAST_REVERSE_0
    BRA REWIND_START
REWIND_DRIVE_1:
    LDAA #FAST_REVERSE_1
REWIND_START:
    STAA P1DATA
    JSR LONG_DELAY
REWIND_WAIT:
    JSR CHECK_MOVING
    BCC REWIND_WAIT
    JSR STOP_REVERSE
    JSR LONG_DELAY
    JSR LONG_DELAY
    LDD #0
    STD TAPE_PLACE
    PULA
    PULB
    RTS

;; Starts DRIVE's tape forward at 20 inches a second, keeping the WRENABLEs, and waits two START_DELAYs (200 ms).
;; Keeps: A, B, X
START_FORWARD:
    PSHA
    PSHB
    TST DRIVE
    BNE START_FORWARD_DRIVE_1
    LDAA #FORWARD_0
    BRA START_FORWARD_START
START_FORWARD_DRIVE_1:
    LDAA #FORWARD_1
START_FORWARD_START:
    LDAB P1DATA
    ANDB #WRITE_ENABLES
    ANDA #<~WRITE_ENABLES
    ABA
    STAA P1DATA
    JSR START_DELAY
    JSR START_DELAY
    PULB
    PULA
    RTS

;; Winds DRIVE's tape fast forward and waits a START_DELAY (100 ms).
;; Keeps: A, B, X
FAST_FORWARD:
    PSHA
    TST DRIVE
    BNE FAST_FORWARD_DRIVE_1
    LDAA #FAST_FORWARD_0
    BRA FAST_FORWARD_START
FAST_FORWARD_DRIVE_1:
    LDAA #FAST_FORWARD_1
FAST_FORWARD_START:
    STAA P1DATA
    JSR START_DELAY
    PULA
    RTS

;; Brakes DRIVE's tape, coming from forward, while its motion sense is high, for up to 65,535 passes of a loop, then
;; stops both drives.
;; Keeps: A, B, X
STOP_FORWARD:
    PSHA
    PSHB
    PSHX
    LDX #$FFFF
    TST DRIVE
    BNE STOP_FORWARD_DRIVE_1
    LDAA #BRAKE_FORWARD_0
    LDAB #MOTION_SENSE_0
    BRA STOP_FORWARD_BRAKE
STOP_FORWARD_DRIVE_1:
    LDAA #BRAKE_FORWARD_1
    LDAB #MOTION_SENSE_1
STOP_FORWARD_BRAKE:
    BITB P4DATA
    BEQ STOP_FORWARD_DONE
    STAA P1DATA
STOP_FORWARD_WAIT:
    BITB P4DATA
    BEQ STOP_FORWARD_DONE
    DEX
    BNE STOP_FORWARD_WAIT
STOP_FORWARD_DONE:
    LDAA #MOTORS_STOPPED
    STAA P1DATA
    PULX
    PULB
    PULA
    RTS

;; Winds DRIVE's tape fast in reverse and waits a START_DELAY (100 ms).
;; Keeps: A, B, X
FAST_REVERSE:
    PSHA
    TST DRIVE
    BNE FAST_REVERSE_DRIVE_1
    LDAA #FAST_REVERSE_0
    BRA FAST_REVERSE_START
FAST_REVERSE_DRIVE_1:
    LDAA #FAST_REVERSE_1
FAST_REVERSE_START:
    STAA P1DATA
    JSR START_DELAY
    PULA
    RTS

;; Brakes DRIVE's tape, coming from reverse, as STOP_FORWARD does.
;; Keeps: A, B, X
STOP_REVERSE:
    PSHA
    PSHB
    PSHX
    LDX #$FFFF
    TST DRIVE
    BNE STOP_REVERSE_DRIVE_1
    LDAA #BRAKE_REVERSE_0
    LDAB #MOTION_SENSE_0
    BRA STOP_REVERSE_BRAKE
STOP_REVERSE_DRIVE_1:
    LDAA #BRAKE_REVERSE_1
    LDAB #MOTION_SENSE_1
STOP_REVERSE_BRAKE:
    BITB P4DATA
    BEQ STOP_REVERSE_DONE
    STAA P1DATA
STOP_REVERSE_WAIT:
    BITB P4DATA
    BEQ STOP_REVERSE_DONE
    DEX
    BNE STOP_REVERSE_WAIT
STOP_REVERSE_DONE:
    LDAA #MOTORS_STOPPED
    STAA P1DATA
    PULX
    PULB
    PULA
    RTS

;; Adds up BLOCK_BUFFER's bytes.
;; Out: A = the 16-bit sum's high byte, B = its low byte
SUM_BLOCK:
    LDD #0
    LDX #BLOCK_BUFFER
SUM_BLOCK_NEXT:
    ADDB $00,X
    ADCA #0
    INX
    CPX #BLOCK_BUFFER + BLOCK_SIZE
    BNE SUM_BLOCK_NEXT
    RTS

;; Waits 65,535 passes of a loop, about 0.4 seconds.
;; Keeps: A, B, X
LONG_DELAY:
    PSHX
    LDX #$FFFF
LONG_DELAY_WAIT:
    DEX
    BNE LONG_DELAY_WAIT
    PULX
    RTS

;; Waits two HALF_START_DELAYs, 100 ms.
;; Keeps: A, B, X
START_DELAY:
    BSR HALF_START_DELAY

;; Waits HALF_START_CYCLES on the output compare flag.
;; Keeps: A, B, X
HALF_START_DELAY:
    PSHB
    PSHA
    LDAA TCSR
    LDD TIMER
    ADDD #HALF_START_CYCLES
    STD OUTCMP
    LDAA #OCF
HALF_START_DELAY_WAIT:
    BITA TCSR
    BEQ HALF_START_DELAY_WAIT
    PULA
    PULB
    RTS

;; Waits WRITE_START_CYCLES on the output compare flag.
;; Keeps: A, B, X
WRITE_DELAY:
    PSHB
    PSHA
    LDAA TCSR
    LDD TIMER
    ADDD #WRITE_START_CYCLES
    STD OUTCMP
    LDAA #OCF
WRITE_DELAY_WAIT:
    BITA TCSR
    BEQ WRITE_DELAY_WAIT
    PULA
    PULB
    RTS

;; Waits STEP_PARTS times STEP_PART_CYCLES, 224 ms: SEEK winds the tape one of these a place.
;; Keeps: A, B, X
STEP_DELAY:
    PSHA
    PSHB
    PSHX
    LDX #STEP_PARTS
STEP_DELAY_NEXT:
    BSR STEP_DELAY_PART
    DEX
    BNE STEP_DELAY_NEXT
    PULX
    PULB
    PULA
    RTS

;; Waits STEP_PART_CYCLES on the output compare flag.
STEP_DELAY_PART:
    LDAA TCSR
    LDD TIMER
    ADDD #STEP_PART_CYCLES
    STD OUTCMP
    LDAA #OCF
STEP_DELAY_PART_WAIT:
    BITA TCSR
    BEQ STEP_DELAY_PART_WAIT
    RTS

;; Works out where REQUESTED_BLOCK is: DRIVE becomes REQUESTED_DRIVE, and when PLACES isn't known yet a header is
;; read first. Blocks below PLACES are on track B at their own place, half a track on when HE_TAPE; the rest are on
;; track A at the block less PLACES.
;; Out: TARGET_PLACE, TRACK_A, carry = set if no header could be read
;; Keeps: A, B
LOCATE:
    PSHB
    PSHA
    LDAA REQUESTED_DRIVE
    STAA DRIVE
    LDD PLACES
    BNE LOCATE_PLACE
    JSR READ_HEADER
    BCS LOCATE_FAILED
    JSR STOP_FORWARD
LOCATE_PLACE:
    LDAA REQUESTED_BLOCK + 1
    LDAB REQUESTED_BLOCK
    SUBD PLACES
    BCC LOCATE_TRACK_A
    LDAA REQUESTED_BLOCK + 1
    LDAB REQUESTED_BLOCK
    STD TARGET_PLACE
    JSR SHIFT_PLACE
    CLR TRACK_A
    PULA
    PULB
    CLC
    RTS
LOCATE_TRACK_A:
    STD TARGET_PLACE
    LDAA #TRUE
    STAA TRACK_A
    PULA
    PULB
    CLC
    RTS
LOCATE_FAILED:
    JSR STOP_FORWARD
    PULA
    PULB
    SEC
    RTS

;; When HE_TAPE, moves TARGET_PLACE on by PLACES / 2, round the track.
SHIFT_PLACE:
    TST HE_TAPE
    BEQ SHIFT_PLACE_DONE
    LDD PLACES
    LSRD
    ADDD TARGET_PLACE
    STD TARGET_PLACE
    SUBD PLACES
    BCC SHIFT_PLACE_WRAP
    RTS
SHIFT_PLACE_WRAP:
    LDD TARGET_PLACE
    SUBD PLACES
    STD TARGET_PLACE
SHIFT_PLACE_DONE:
    RTS

;; Out: carry = clear if drive DRIVE has a pack
;; Keeps: A, B, X
CHECK_PACK:
    PSHA
    TST DRIVE
    BNE CHECK_PACK_DRIVE_1
    LDAA P4DATA
    BITA #PACK_IN_0
    BEQ CHECK_PACK_OUT
    BNE CHECK_PACK_IN
CHECK_PACK_DRIVE_1:
    LDAA P2DATA
    BITA #PACK_IN_1
    BEQ CHECK_PACK_OUT
CHECK_PACK_IN:
    PULA
    CLC
    RTS
CHECK_PACK_OUT:
    PULA
    SEC
    RTS

;; Out: carry = clear while DRIVE's tape moves (its motion sense high)
;; Keeps: A, B, X
CHECK_MOVING:
    PSHA
    LDAA P4DATA
    TST DRIVE
    BNE CHECK_MOVING_DRIVE_1
    BITA #MOTION_SENSE_0
    BEQ CHECK_MOVING_STOPPED
    BRA CHECK_MOVING_YES
CHECK_MOVING_DRIVE_1:
    BITA #MOTION_SENSE_1
    BNE CHECK_MOVING_YES
CHECK_MOVING_STOPPED:
    SEC
    PULA
    RTS
CHECK_MOVING_YES:
    CLC
    PULA
    RTS

;; Reads a block's data after a SYNC into BLOCK_BUFFER, then its sum after the next SYNC into BLOCK_SUM, and checks
;; it. It doesn't check whether READ_BYTES gave up.
;; Out: carry = set if the tape stopped (then the drives are stopped) or the sum is wrong
READ_BLOCK:
    LDX #BLOCK_BUFFER + BLOCK_SIZE
    STX READ_END
    LDX #BLOCK_BUFFER
    JSR READ_BYTES
    LDX #BLOCK_SUM + 2
    STX READ_END
    LDX #BLOCK_SUM
    JSR READ_BYTES
    JSR CHECK_MOVING
    BCS READ_BLOCK_STOPPED
    JSR SUM_BLOCK
    SUBD BLOCK_SUM
    BNE READ_BLOCK_FAILED
    CLC
    RTS
READ_BLOCK_STOPPED:
    JSR STOP_FORWARD
READ_BLOCK_FAILED:
    SEC
    RTS

;; Starts the tape forward (START_FORWARD) and reads headers until one is right: its mark, its place and the place's
;; complement, and its sum. HE_TAPE follows its mark; then TAPE_PLACE is its place plus 1 and PLACES its count of
;; places.
;; Out: carry = set if the tape stopped (then the drives are stopped) or READ_BYTES gave up
READ_HEADER:
    JSR START_FORWARD
READ_HEADER_NEXT:
    JSR CHECK_MOVING
    BCS READ_HEADER_FAILED
    LDX #HEADER + HEADER_LENGTH
    STX READ_END
    LDX #HEADER
    JSR READ_BYTES
    BCS READ_HEADER_FAILED
    CLR HE_TAPE
    LDD >HEADER
    SUBD #GW_MARK
    BEQ READ_HEADER_CHECK
    LDD HEADER
    SUBD #HE_MARK
    BNE READ_HEADER_NEXT
    INC HE_TAPE
READ_HEADER_CHECK:
    LDD HEADER_PLACE
    COMA
    COMB
    SUBD HEADER_COMPLEMENT
    BNE READ_HEADER_NEXT
    LDAA HEADER
    ADDA HEADER + 1
    ADDA HEADER_PLACE
    ADDA HEADER_PLACE + 1
    ADDA HEADER_COMPLEMENT
    ADDA HEADER_COMPLEMENT + 1
    ADDA HEADER_PLACES
    ADDA HEADER_PLACES + 1
    ADDA HEADER_CHECK
    INCA
    BNE READ_HEADER_NEXT
    LDD HEADER_PLACE
    ADDD #1
    STD TAPE_PLACE
    LDD HEADER_PLACES
    STD PLACES
    JSR CHECK_MOVING
    BCS READ_HEADER_FAILED
    CLC
    RTS
READ_HEADER_FAILED:
    JSR STOP_FORWARD
    SEC
    RTS

;; Reads bytes from DRIVE's tape, on TRACK_A's track: waits for a SYNC, then stores the bytes after it from X up to
;; READ_END. In bi-phase mark each bit cell starts with a change of the data read and a 1 has another within it
;; (ADAMTRM). The routine samples port 4 a fixed time
;; after each change, then waits for the next: if the sample already differs from the port just after the last
;; change, the cell had a change in its middle, a 1. When the motion sense drops it stops the tape and, with PLACES
;; unknown, rewinds; else it winds back PLACES - TARGET_PLACE steps, or to the start, and stops the drives.
;; In: X = where the bytes go, READ_END = where they stop
;; Out: carry = set if it gave up
READ_BYTES:
    LDAA P2DATA
    ANDA #<~TRACK_A_B
    TST TRACK_A
    BEQ READ_BYTES_TRACK
    ORAA #TRACK_A_B
READ_BYTES_TRACK:
    STAA P2DATA
    LDAA #MOTION_SENSE_0
    TST DRIVE
    BEQ READ_BYTES_DRIVE
    LDAA #MOTION_SENSE_1
READ_BYTES_DRIVE:
    STAA MOTION_MASK
    LDAA #8
    STAA BITS_LEFT
    CLRA
READ_SYNC_BIT:
    LDAB P4DATA
READ_SYNC_EDGE:
    CMPB P4DATA
    BEQ READ_SYNC_EDGE
    EORB LAST_PORT_4
    ASLD
    LDAB P4DATA
    STAB LAST_PORT_4
    BITB MOTION_MASK
    BEQ READ_BYTES_LOST
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    BRN *
    CMPA #SYNC
    BNE READ_SYNC_BIT
READ_BIT:
    LDAB P4DATA
READ_BIT_EDGE:
    CMPB P4DATA
    BEQ READ_BIT_EDGE
    EORB LAST_PORT_4
    ASLD
    LDAB P4DATA
    STAB LAST_PORT_4
    BITB MOTION_MASK
    BEQ READ_BYTES_LOST
    DEC BITS_LEFT
    BNE READ_BYTES_NEXT
    STAA $00,X
    LDAA #8
    STAA BITS_LEFT
    INX
    BRA READ_BIT
READ_BYTES_NEXT:
    NOP
    NOP
    NOP
    CPX READ_END
    BNE READ_BIT
    JSR CHECK_MOVING
    BCS READ_BYTES_LOST
    CLC
    RTS
READ_BYTES_LOST:
    JSR STOP_FORWARD
    LDD PLACES
    BEQ READ_BYTES_REWIND
    SUBD TARGET_PLACE
    JSR FAST_REVERSE
READ_BYTES_WIND_BACK:
    JSR STEP_DELAY
    JSR CHECK_MOVING
    BCS READ_BYTES_FAILED
    SUBD #1
    BNE READ_BYTES_WIND_BACK
    BRA READ_BYTES_FAILED
READ_BYTES_REWIND:
    JSR REWIND
READ_BYTES_FAILED:
    JSR STOP_REVERSE
    SEC
    RTS

;; Writes a block's data on DRIVE's tape, on TRACK_A's track, after the header SEEK found: with WRENABLE low, four
;; zeros, a SYNC, BLOCK_BUFFER, two zeros, a SYNC, BLOCK_SUM and a zero. WRITE_BYTE leaves each byte it writes 0.
;; Out: carry = set if the tape stopped (then the drives are stopped)
WRITE_BLOCK:
    LDAB P2DATA
    ANDB #<~TRACK_A_B
    TST TRACK_A
    BEQ WRITE_BLOCK_TRACK
    ORAB #TRACK_A_B
WRITE_BLOCK_TRACK:
    STAB P2DATA
    TST DRIVE
    BNE WRITE_BLOCK_DRIVE_1
    LDAA P1DATA
    ANDA #<~WRITE_ENABLE_0
    STAA P1DATA
    BRA WRITE_BLOCK_START
WRITE_BLOCK_DRIVE_1:
    LDAA P1DATA
    ANDA #<~WRITE_ENABLE_1
    STAA P1DATA
WRITE_BLOCK_START:
    JSR WRITE_DELAY
    CLR ZERO_BYTE
    LDAA #SYNC
    STAA SYNC_BYTE
    LDAB P2DATA
    LDX #ZERO_BYTE
    JSR WRITE_BYTE
    CLR ZERO_BYTE
    NOP
    NOP
    JSR WRITE_BYTE
    CLR ZERO_BYTE
    NOP
    NOP
    JSR WRITE_BYTE
    CLR ZERO_BYTE
    NOP
    NOP
    JSR WRITE_BYTE
    LDX #SYNC_BYTE
    BRN *
    NOP
    NOP
    JSR WRITE_BYTE
    LDX #BLOCK_BUFFER
    BRN *
    NOP
    NOP
WRITE_BLOCK_DATA:
    JSR WRITE_BYTE
    INX
    CPX #BLOCK_BUFFER + BLOCK_SIZE
    BNE WRITE_BLOCK_DATA
    LDX #ZERO_BYTE
    BSR WRITE_BYTE
    CLR ZERO_BYTE
    NOP
    NOP
    BSR WRITE_BYTE
    LDAA #SYNC
    STAA >SYNC_BYTE
    LDX #SYNC_BYTE
    NOP
    BSR WRITE_BYTE
    LDX #BLOCK_SUM
    NOP
    NOP
    BRN *
    BSR WRITE_BYTE
    INX
    BRN *
    NOP
    NOP
    BSR WRITE_BYTE
    LDX #ZERO_BYTE
    NOP
    NOP
    NOP
    NOP
    NOP
    BSR WRITE_BYTE
    LDAA P1DATA
    ORAA #WRITE_ENABLES
    STAA P1DATA
    JSR CHECK_MOVING
    BCS WRITE_BLOCK_STOPPED
    CLC
    RTS
WRITE_BLOCK_STOPPED:
    JSR STOP_FORWARD
    SEC
    RTS

;; Writes a byte in bi-phase mark: each bit cell starts with a change of WRITE_DATA, and a 1 adds one in its middle.
;; It shifts the byte out of memory, leaving 0 there.
;; In: X = where the byte is, B = P2DATA's value
;; Out: B = P2DATA's value
;; Keeps: X
WRITE_BYTE:
    EORB #WRITE_DATA
    STAB P2DATA
    LDAA #8
    BRA WRITE_BIT_FIRST
WRITE_BIT:
    EORB #WRITE_DATA
    STAB P2DATA
    NOP
    BRN *
WRITE_BIT_FIRST:
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    ASL $00,X
    BCC WRITE_ZERO
    EORB #WRITE_DATA
    STAB P2DATA
WRITE_BIT_REST:
    NOP
    NOP
    NOP
    NOP
    DECA
    BEQ WRITE_BYTE_DONE
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    NOP
    BRA WRITE_BIT
WRITE_ZERO:
    NOP
    BRA WRITE_BIT_REST
WRITE_BYTE_DONE:
    RTS

    ; Not used.
    .res $FFEF - *, $FF

;; The interrupts the data drives don't use.
IGNORE_INTERRUPT:
    RTI

;; The MC6801's interrupt vectors.
VECTORS:
    .dbyt NET_INTERRUPT             ; the serial interface (IRQ2)
    .dbyt IGNORE_INTERRUPT          ; timer overflow
    .dbyt IGNORE_INTERRUPT          ; output compare
    .dbyt IGNORE_INTERRUPT          ; input capture
    .dbyt IGNORE_INTERRUPT          ; IRQ1
    .dbyt IGNORE_INTERRUPT          ; SWI
    .dbyt IGNORE_INTERRUPT          ; NMI
RESET_VECTOR:
    .dbyt RESET
