;; COLECO ADAM DISK DRIVE FIRMWARE ($F000-$FFFF)
;;
;; The program of the disk drive's 6801 (adam disk u10 ad 31 rev a 09-27-84.u10), an MC6801 running without its ROM
;; (an MC6803) in the drive, with a WD2793 floppy disk controller and 1K of external RAM for a block. Its chip holds
;; 4K, but only the upper 2K, from $F800, is the program; the lower half is blank ($FF). It is ADAMnet device 4, or 5
;; for a second disk drive (ADAMTRM's device numbers, FIRST_DISK_ID): NET_INTERRUPT takes the master's request for a
;; block and its data, answers its status, and hands each read, write or reset to MAIN_LOOP, which runs a read or a
;; write with interrupts off.
;;
;; The WD2793's registers are on the external bus (FDC_STATUS to FDC_DATA, WD279X), and its INTRQ is the 6801's NMI:
;; each WD2793 command is started with NMI_RETURN set to where the work goes on, and NMI ends the command by
;; returning there. A sector's bytes move between the data register and the RAM through DATA_TO_RAM and RAM_TO_DATA,
;; one load a byte while DRQ is high. A 1K block is two of the disk's 512-byte sectors: track = block / 4 and sectors
;; 2 x (block AND 3) + 1 and + 2, through SECTOR_SKEW, of the 40 tracks and 8 sectors of one side.
;;
;; ADAMTRM gives ADAMnet's messages and the device numbers but not the drive's board. The bus addresses and port
;; lines are worked out from what the firmware does with each, with the WD279X data sheet's registers, commands and
;; status bits; what that can't show (port 1's side select, drive select and SW3 lines, and the bus's read and write
;; halves) is from Retrocore's own AdamDiskPins and AdamDiskBus, which follow MAME's fdc.cpp (BSD-3-Clause, copyright
;; holder Curt Coder; credited in AdamDiskController and THIRD-PARTY-NOTICES).
;;
;; Coleco documented none of the firmware's names, so they are the SDK's own, after what each routine does; the
;; MC6801's registers and their bits have MC6801RM's names, and the WD2793's commands and status bits the data
;; sheet's.
;;
;; Maintained by hand. ColecoRomSourceTests check that it assembles byte-identically to the ROM.

.cpu M6801

; The MC6801's registers (MC6801RM figure 2-17), by the names its listings use; P2DATA, which they don't use,
; follows P2DDR.
;; Port 1's data direction register.
P1DDR = $0000
;; Port 2's data direction register.
P2DDR = $0001
;; Port 1's data: the WD2793's DRQ and the drive's lines.
P1DATA = $0002
;; Port 2's data: the network.
P2DATA = $0003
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
;; The RAM control register.
RAMCR = $0014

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
;; RAMCR: the internal RAM's enable.
RAME = $40
;; RAMCR: the standby power bit.
STBY_PWR = $80

; The mode, from port 2's lines 0 to 2 at reset: mode 2 (MC6801RM figure 2-1), internal RAM and no ROM, with port 3
; the multiplexed address and data bus and port 4 the high address lines, so P4DDR's address is outside the chip.
;; Port 4's data direction register's address, which in mode 2 is on the external bus (MC6801RM figure 2-10), where
;; RESET's store selects neither the WD2793 nor the RAM.
P4DDR = $0005

; Port 1's lines (P1DDR's outputs are lines 1 and 3 to 6).
;; An input: high while the drive has no disk.
NO_DISK_LINE = $01
;; An output to the WD2793's ENP (WD279X), which enables write precompensation in double density: the firmware sets
;; it from INNER_TRACK in. That this line is ENP is inferred: the firmware sets it by track as precompensation is,
;; and the WD2793 has no other input that fits.
ENP = $02
;; An input: the WD2793's DRQ (WD279X), high while its data register wants reading or writing.
DRQ = $04
;; An output, _DDEN, low for double density (Retrocore's AdamDiskPins): the firmware never sets it.
SINGLE_DENSITY = $08
;; An output: the 320K drive's side select (AdamDiskPins); this firmware keeps it high.
SIDE_SELECT = $10
;; An output: the drive's select (AdamDiskPins), high while the drive is in use.
DRIVE_SELECT = $20
;; An output: the drive's motor, high to run it.
MOTOR = $40
;; An input: switch SW3 (AdamDiskPins), high for the second disk drive.
SECOND_DRIVE = $80

; Port 2's lines.
;; The serial interface's receive line (an input), ADAMnet's data line.
RECEIVE_LINE = $08
;; The serial interface's transmit line (an output).
TRANSMIT_LINE = $10
;; P2DDR's other outputs, lines 0 and 2, which the firmware never writes.
UNUSED_OUTPUTS = $05

; The external bus. Line A11 selects the WD2793, whose register lines A0 and A1 (WD279X) are A13 and A14; A10
; selects the RAM. A12 picks the direction: low reads the WD2793 and writes the RAM, high writes the WD2793 and reads
; the RAM. The firmware's own uses show this; Retrocore's AdamDiskBus has the same map.
;; The WD2793's status register (read).
FDC_STATUS = $0800
;; Its command register (write).
FDC_COMMAND = $1800
;; Its track register (write).
FDC_TRACK = $3800
;; Its sector register (write).
FDC_SECTOR = $5800
;; Its data register (write).
FDC_DATA = $7800
;; The external RAM, written here: the block received or to write.
BLOCK_BUFFER = $0400
;; The same RAM, read here.
BUFFER_READ = $1400
;; A read here takes the data register into the RAM at the address's low ten bits: the bus moves the byte, and the
;; value loaded is thrown away.
DATA_TO_RAM = $6C00
;; A read here writes the RAM's byte at the address's low ten bits to the data register.
RAM_TO_DATA = $7C00

; The WD2793's commands and their flags (WD279X table 1).
;; RESTORE: steps out to track 0.
RESTORE_COMMAND = $00
;; SEEK: steps to the track in the data register.
SEEK_COMMAND = $10
;; READ SECTOR.
READ_SECTOR_COMMAND = $80
;; WRITE SECTOR, with a data address mark of $FB.
WRITE_SECTOR_COMMAND = $A0
;; WRITE TRACK: writes the bytes given, interpreting $F5 to $F7.
WRITE_TRACK_COMMAND = $F0
;; FORCE INTERRUPT with no condition: ends the command at once, without INTRQ.
FORCE_INTERRUPT_COMMAND = $D0
;; Type I: verify the track at the end (V).
VERIFY = $04
;; Type I: stepping rate 2, 20 ms a step at the WD2793's 1 MHz (table 3).
STEP_20_MS = $02
;; Types II and III: wait 15 ms, 30 ms at 1 MHz, after loading the head (E).
SETTLE = $04

; The WD2793's status bits after a type II or III command (WD279X table 4).
;; BUSY: a command is running.
BUSY = $01
;; LOST DATA.
LOST_DATA = $04
;; CRC ERROR.
CRC_ERROR = $08
;; RECORD NOT FOUND.
RECORD_NOT_FOUND = $10
;; WRITE PROTECT.
WRITE_PROTECT = $40

; The disk: one side of 40 tracks of 8 sectors of 512 bytes, in double density (MFM).
;; Tracks.
TRACKS = 40
;; Sectors on a track, numbered from 1.
SECTORS = 8
;; A sector's bytes.
SECTOR_SIZE = $0200
;; A sector's length code in its ID field (WD279X: 2 for 512 bytes).
SIZE_CODE = 2
;; The first track on which ENP is set.
INNER_TRACK = 18

; WRITE TRACK's bytes (WD279X's double-density format).
;; The gaps' byte.
GAP_BYTE = $4E
;; Written as an A1 with a missing clock, a mark's sync.
MARK_SYNC = $F5
;; The ID address mark.
ID_MARK = $FE
;; The data address mark.
DATA_MARK = $FB
;; Writes the field's two CRC bytes.
WRITE_CRC = $F7
;; A new sector's data.
FILL_BYTE = $E5
;; Gap 1's bytes, before the first sector, and gap 3's, after each.
LONG_GAP = 100
;; Gap 2's, between a sector's ID and its data.
SHORT_GAP = 22
;; The zeros before each mark.
MARK_ZEROS = 12
;; The MARK_SYNCs before each mark.
MARK_SYNCS = 3

; ADAMnet's messages (ADAMTRM 3.3): the type in the high nibble, the device's address in the low.
;; The first disk drive's address, ADAMTRM's device 4; a second disk drive (SECOND_DRIVE) is 5.
FIRST_DISK_ID = 4
;; The bits of a message's first byte that hold the address.
ADDRESS_BITS = $0F
;; The bits that hold the type.
TYPE_BITS = $F0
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
;; Type 13, which the master sends (its firmware) but ADAMTRM doesn't list; the disk drives acknowledge it.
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
;; A block's bytes (ADAMTRM: 1K).
BLOCK_SIZE = $0400
;; How long SEND_BYTE waits for the transmitter, in passes of its loop.
SEND_TRIES = $16
;; How long DROP_ECHO waits, in passes of its loops: one limit for both of its steps.
ECHO_TRIES = $22
;; How many polls in a row NET_WAIT_IDLE needs the receive line high.
IDLE_POLLS = 14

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

; A drive's status. 0 to 4 are as EOS gives the data drives' (ADAMTRM's TEST_TAPE and its listing); ADAMTRM doesn't
; list the disk drive's, and 5 is the firmware's own.
;; All right.
OK = 0
;; A sector's data had a CRC error, or was lost, after every try.
BAD_CRC = 1
;; The block wasn't found: no such track, or its sectors weren't found.
NOT_FOUND = 2
;; No disk in the drive.
NO_DISK = 3
;; No drive: always drive 1's status (DRIVE_1_STATUS).
NO_DRIVE = 4
;; The disk is write-protected.
WRITE_PROTECTED = 5

; What SEEK, READ_SECTOR and WRITE_SECTOR give back in A.
;; Done.
RESULT_OK = 0
;; SEEK: no disk, no such track, or the disk taken out during the seek; READ_SECTOR and WRITE_SECTOR: no such sector.
RESULT_BAD_PLACE = 1
;; RECORD NOT FOUND after SECTOR_TRIES_ALLOWED tries, or for a write LOST DATA.
RESULT_NOT_FOUND = 2
;; A read's CRC ERROR or LOST DATA after SECTOR_TRIES_ALLOWED tries.
RESULT_BAD_DATA = 3
;; A write's WRITE PROTECT.
RESULT_PROTECTED = 3
;; The disk was taken out during the command.
RESULT_NO_DISK = 4

; REQUEST's values.
;; A reset.
RESET_WORK = $FF
;; A read or a write (REQUEST_COMMAND).
COMMAND_WORK = $AA
;; REQUEST_COMMAND: a read.
READ_WORK = $0B
;; REQUEST_COMMAND: a write.
WRITE_WORK = $0C

; Blocks a write treats specially, by REQUESTED_BLOCK's low two bytes (CHECK_SPECIAL_BLOCK). ADAMTRM doesn't mention
; either.
;; A write here writes nothing: it only starts the motor and recalibrates if NEEDS_RESTORE says to, and gives OK.
READY_BLOCK = $CA53
;; A write here formats the disk (FORMAT) and gives OK.
FORMAT_BLOCK = $FACE

; Memory.
;; The first byte of RAM.
RAM_START = $0080
;; The last byte of RAM.
RAM_END = $00FF
;; The top of the stack, below FORMAT's variables.
STACK_TOP = $00E8
;; BUFFER_DRIVE's value while BLOCK_BUFFER holds no block read from disk.
NO_BLOCK = $FF

; Tries and time, in E cycles of the 1 MHz clock.
;; How many times READ_COMMAND and WRITE_COMMAND try a block, recalibrating between.
BLOCK_TRIES_ALLOWED = 5
;; How many times READ_SECTOR and WRITE_SECTOR try a sector.
SECTOR_TRIES_ALLOWED = 2
;; How many times FORMAT writes a track that lost data.
FORMAT_TRIES_ALLOWED = 10
;; MAIN_LOOP's tick: 16 ms.
MOTOR_TICK_CYCLES = $3E80
;; The ticks after a piece of work before MAIN_LOOP turns the motor off: 4 seconds.
MOTOR_TICKS_ALLOWED = 250
;; MOTOR_ON's wait: its parts, each MOTOR_ON_PASSES passes of a 6-cycle loop, 0.48 seconds in all.
MOTOR_ON_PARTS = 2
;; The passes of each part.
MOTOR_ON_PASSES = 40000
;; RUN_COMMAND's pause after MOTOR_ON, in passes of a 6-cycle loop: about 1 ms.
COMMAND_PAUSE = 180

; Flags.
;; True.
TRUE = 1

; Variables.
;; The block the master asked for: four bytes, low byte first; LOCATE uses only the low ten bits, so blocks 1024
;; apart are the same block.
REQUESTED_BLOCK = $0080
;; The drive it is on: 0, or anything else for drive 1, which this one doesn't have.
REQUESTED_DRIVE = $0084
;; The block in BLOCK_BUFFER, as REQUESTED_BLOCK.
BUFFER_BLOCK = $0085
;; Its drive, or NO_BLOCK.
BUFFER_DRIVE = $0089
;; The bytes of the message left to receive or send, high byte first.
NET_COUNT = $008A
;; Its low byte.
NET_COUNT_LOW = $008B
;; Where the next byte received goes.
NET_POINTER = $008C
;; The checksum of the message received or being sent.
NET_CHECKSUM = $008E
;; The status message being sent: STATUS_MESSAGE's first four bytes, then DISK_STATUS.
STATUS_BUFFER = $008F
;; Both drives' status: drive 1's in the high nibble, drive 0's in the low (MAKE_DISK_STATUS).
DISK_STATUS = $0093
;; The drive's status (OK to WRITE_PROTECTED).
DRIVE_0_STATUS = $0094
;; Drive 1's (REQUESTED_DRIVE nonzero), which this one doesn't have: MAIN_LOOP keeps it NO_DRIVE.
DRIVE_1_STATUS = $0095
;; Set when a status has been sent; nothing reads it.
STATUS_SENT = $0096
;; This drive's ADAMnet address: FIRST_DISK_ID, plus 1 for a second disk drive.
NODE = $0098
;; NET_INTERRUPT's state: NET_STATES' entry.
NET_STATE = $0099
;; The work NET_INTERRUPT asks MAIN_LOOP for: 0 for none, COMMAND_WORK or RESET_WORK.
REQUEST = $009E
;; Which command: READ_WORK or WRITE_WORK.
REQUEST_COMMAND = $009F
;; Where NMI returns to: where the work goes on when the WD2793's command ends.
NMI_RETURN = $00A0
;; DATA_TO_RAM or RAM_TO_DATA, plus the sector's place in the block.
TRANSFER = $00A2
;; The WD2793's status as NMI read it.
WD_STATUS = $00A4
;; The block's track (LOCATE).
TRACK = $00A5
;; The number of the block's first sector before SECTOR_SKEW: 1, 3, 5 or 7 (LOCATE).
FIRST_SECTOR = $00A6
;; The sector READ_SECTOR or WRITE_SECTOR is for.
SECTOR = $00A7
;; The track SEEK went to.
SEEK_TRACK = $00A8
;; READ_SECTOR's or WRITE_SECTOR's tries left.
SECTOR_TRIES = $00A9
;; READ_COMMAND's or WRITE_COMMAND's tries left.
BLOCK_TRIES = $00AA
;; Nonzero when the head's place isn't known (after a reset, a disk taken out or a command forced to end): the next
;; command recalibrates first.
NEEDS_RESTORE = $00AB
;; MAIN_LOOP's ticks left before it turns the motor off.
MOTOR_TICKS = $00AC
;; The track FORMAT is writing.
FORMAT_TRACK = $00E9
;; The number of the sector FORMAT writes next.
FORMAT_SECTOR = $00EA
;; FORMAT's tries left for the track.
FORMAT_TRIES = $00EB

.org $F000

    ; The chip's lower half, blank.
    .res $0800, $FF

    ; Not used.
    .byte $17

;; The serial interface's interrupt. While MAIN_LOOP has work (REQUEST) it drops the byte (NET_LISTEN, then
;; NET_RETURN). Else it runs NET_STATE's step with the byte received (NET_READ_BYTE); after an overrun or framing
;; error it waits for the line to go idle (NET_WAIT_IDLE), and refuses a message it was in the middle of; another
;; device's command is ignored.
NET_INTERRUPT:
    TST REQUEST
    BNE NET_LISTEN
    JSR NET_READ_BYTE
    BCS NET_DISPATCH
    BVC NET_LISTEN
    LDAA #TE
    STAA TRCS

;; Waits, with the receiver off, until the receive line has been high for IDLE_POLLS polls in a row, then listens
;; again and, if a message was coming in, refuses it (NACK).
NET_WAIT_IDLE:
    LDX #IDLE_POLLS
    LDAA #RECEIVE_LINE
NET_WAIT_IDLE_NEXT:
    BITA P2DATA
    BEQ NET_WAIT_IDLE
    DEX
    BNE NET_WAIT_IDLE_NEXT
    LDAA #RIE | RE | TE | WU
    STAA TRCS
    TST NET_STATE
    BEQ NET_LISTEN
    LDAA #NET_COMMAND_STATE
    STAA NET_STATE
    JMP NET_REFUSE

;; Listens for a command in wake-up mode and returns.
NET_LISTEN:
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

;; Runs a command for this drive: RESET asks MAIN_LOOP to reset, STATUS sends the status, CLR sends the block or the
;; status, RECEIVE acknowledges when the block asked for is in BLOCK_BUFFER and else asks for a read, SEND receives a
;; message, and type 13 is acknowledged; the rest are ignored.
;; In: A = the command
NET_COMMAND:
    ANDA #TYPE_BITS
    CMPA #COMMAND_RESET
    BNE NET_COMMAND_NOT_RESET
    SEC
    JSR REQUEST_WORK
    JMP NET_RETURN
NET_COMMAND_NOT_RESET:
    CMPA #COMMAND_STATUS
    BEQ NET_STATUS_COMMAND
    CMPA #COMMAND_CLR
    BNE NET_COMMAND_NOT_CLR
    JMP NET_CLEAR_COMMAND
NET_COMMAND_NOT_CLR:
    CMPA #COMMAND_RECEIVE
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
    CMPA #COMMAND_SEND
    BNE NET_COMMAND_NOT_SEND
    LDAA #NET_LENGTH_HIGH_STATE
    STAA NET_STATE
    JMP NET_RETURN
NET_COMMAND_NOT_SEND:
    CMPA #COMMAND_13
    BEQ NET_ACKNOWLEDGE
    JMP NET_RETURN

;; Sends NACK.
NET_REFUSE:
    LDAA #RESPONSE_NACK
    ORAA NODE
    JSR SEND_BYTE
    BCS NET_REFUSE_DONE
    JSR DROP_ECHO
    BCS NET_REFUSE_DONE
    JMP NET_RETURN
NET_REFUSE_DONE:
    JMP NET_RETURN_NOW

;; Sends ACK.
NET_ACKNOWLEDGE:
    LDAA #RESPONSE_ACK
    ORAA NODE
    JSR SEND_BYTE
    BCS NET_ACKNOWLEDGE_DONE
    JSR DROP_ECHO
    BCS NET_ACKNOWLEDGE_DONE
    JMP NET_RETURN
NET_ACKNOWLEDGE_DONE:
    JMP NET_RETURN_NOW

;; STATUS: sends STATUS_MESSAGE with DISK_STATUS as its last byte, and sets STATUS_SENT; the checksum, which starts
;; at the response byte, covers the four after it.
NET_STATUS_COMMAND:
    LDD STATUS_MESSAGE
    ORAA NODE
    STD STATUS_BUFFER
    LDD STATUS_MESSAGE + 2
    STD STATUS_BUFFER + 2
    JSR MAKE_DISK_STATUS
    LDX #STATUS_BUFFER
    LDD #STATUS_LENGTH + 1
    STD NET_COUNT
    LDAA #RESPONSE_STATUS
    ORAA NODE
    STAA NET_CHECKSUM
    JSR SEND_BYTES
    BCS NET_STATUS_DONE
    LDAA #TRUE
    STAA STATUS_SENT
    JMP NET_RETURN
NET_STATUS_DONE:
    JMP NET_RETURN_NOW

;; CLR: sends BLOCK_BUFFER when the drive's status is below NO_DISK, else DISK_STATUS as one byte; after a BAD_CRC it
;; marks the buffer empty (NO_BLOCK).
NET_CLEAR_COMMAND:
    TST REQUESTED_DRIVE
    BEQ NET_CLEAR_DRIVE_0
    LDAA >DRIVE_1_STATUS
    BRA NET_CLEAR_STATUS
NET_CLEAR_DRIVE_0:
    LDAA >DRIVE_0_STATUS
NET_CLEAR_STATUS:
    CMPA #NO_DISK
    BCC NET_CLEAR_SEND_STATUS
    LDX #BUFFER_READ
    LDD #BLOCK_SIZE
    STD NET_COUNT
    BRA NET_CLEAR_SEND
NET_CLEAR_SEND_STATUS:
    JSR MAKE_DISK_STATUS
    LDX #DISK_STATUS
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
    CMPA #BAD_CRC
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
    LDD #BLOCK_BUFFER
    STD NET_POINTER
    JMP NET_RETURN
NET_RECEIVE_REQUEST_START:
    LDAA #NET_BYTE_STATE
    STAA NET_STATE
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

;; Takes the checksum: if it doesn't match, sets DRIVE_0_STATUS to NOT_FOUND, whichever drive the message was for,
;; and refuses (NACK); else acknowledges (ACK), after asking MAIN_LOOP to write when NET_POINTER says the message was
;; a block's data.
NET_RECEIVE_CHECKSUM:
    LDAB #NET_COMMAND_STATE
    STAB NET_STATE
    CMPA NET_CHECKSUM
    BEQ NET_RECEIVE_CHECKSUM_GOOD
    LDAA #NOT_FOUND
    STAA DRIVE_0_STATUS
    JMP NET_REFUSE
NET_RECEIVE_CHECKSUM_GOOD:
    LDX NET_POINTER
    CPX #RAM_END + 1
    BCS NET_RECEIVE_ACKNOWLEDGE
    LDAA #WRITE_WORK
    STAA REQUEST_COMMAND
    LDAA #COMMAND_WORK
    STAA REQUEST
NET_RECEIVE_ACKNOWLEDGE:
    JMP NET_ACKNOWLEDGE

;; Sends a SEND response: RESPONSE_SEND, NET_COUNT high byte first, the bytes and their checksum.
;; In: X = the bytes, NET_COUNT = how many
;; Out: carry = set if SEND_BYTE gave up; DROP_ECHO giving up leaves it clear
SEND_MESSAGE:
    LDAA #RESPONSE_SEND
    ORAA NODE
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

;; Returns from the interrupt. While MAIN_LOOP has work to do (REQUEST), it turns the receive interrupt off, drops
;; what the receiver holds and calls DROP_ECHO. With nothing sent, DROP_ECHO gives up if no byte comes in its time,
;; and its NET_ABORT then turns the receive interrupt back on; if a byte does come, DROP_ECHO returns and the
;; interrupt stays off until START_IDLE (after the work, or on RUN_COMMAND's no-disk exit) or RESET turns it on;
;; after a dropped read or write for drive 1 (RUN_WORK), until the drive is powered on again. While REQUEST is set
;; NET_INTERRUPT drops every byte, so the master's messages go unanswered.
NET_RETURN:
    TST REQUEST
    BEQ NET_RETURN_NOW
    LDAA #RE | TE
    STAA TRCS
    LDAA TRCS
    LDAA RX
    JSR DROP_ECHO

;; Returns from the interrupt: NET_RETURN's end, and where the answers go when SEND_BYTE gave up, leaving the receive
;; interrupt as it is.
NET_RETURN_NOW:
    RTI

;; Sets DISK_STATUS from both drives' status.
;; Keeps: B, X
MAKE_DISK_STATUS:
    LDAA DRIVE_1_STATUS
    ASLA
    ASLA
    ASLA
    ASLA
    ORAA DRIVE_0_STATUS
    STAA DISK_STATUS
    RTS

;; The status the disk drive gives (ADAMTRM 3.3i): the response, the largest message it takes, BLOCK_SIZE, low byte
;; first (the order is the ROM's: ADAMTRM gives none), and the transmit code; NET_STATUS_COMMAND puts NODE in the
;; response and sends DISK_STATUS after them.
STATUS_MESSAGE:
    .byte RESPONSE_STATUS
    .byte <BLOCK_SIZE, >BLOCK_SIZE, BLOCK_MODE

    ; Not used.
    .byte $00

;; Reads the byte received.
;; Out: A = the byte (for another device's command, only its address bits), carry = set to act on it: a byte of a
;; message, or a command for this drive; clear for an overrun or framing error (then overflow = set) or another
;; device's command (then overflow = clear)
;; Keeps: X
NET_READ_BYTE:
    SEC
    LDAB TRCS
    LDAA RX
    ANDB #ORFE
    BEQ NET_READ_BYTE_STATE
    CLC
    SEV
    RTS
NET_READ_BYTE_STATE:
    LDAB NET_STATE
    BNE NET_READ_BYTE_DONE
    TAB
    ANDA #ADDRESS_BITS
    CMPA NODE
    BNE NET_READ_BYTE_OTHER
    TBA
    SEC
    BRA NET_READ_BYTE_DONE
NET_READ_BYTE_OTHER:
    CLC
NET_READ_BYTE_DONE:
    CLV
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
    LDAA #RE | TE | WU
    STAA TRCS
REQUEST_WORK_DONE:
    RTS

;; Power-on and reset, and the end of a RESET command: sets up the ports, the serial interface and the internal RAM,
;; clears RAM, marks BLOCK_BUFFER empty (NO_BLOCK), marks the head's place unknown (NEEDS_RESTORE), takes NODE from
;; SW3 and starts MAIN_LOOP.
RESET:
    SEI
    LDS #STACK_TOP
    LDAA #MOTOR | DRIVE_SELECT | SIDE_SELECT | SINGLE_DENSITY | ENP
    STAA P1DDR
    LDAA #$FF                       ; port 4 out, though off the chip
    STAA P4DDR
    LDAA #TRANSMIT_LINE | UNUSED_OUTPUTS
    STAA P2DDR
    LDAA #CC0
    STAA RMCR
    LDAA #RIE | RE | TE | WU
    STAA TRCS
    LDAA #$FF                       ; RAME and STBY_PWR among them
    STAA RAMCR
    LDAA #SIDE_SELECT
    STAA P1DATA
    LDX #RAM_END
RESET_CLEAR_RAM:
    CLR $00,X
    DEX
    CPX #RAM_START
    BCC RESET_CLEAR_RAM
    DEC BUFFER_DRIVE
    INC NEEDS_RESTORE
    LDAA P1DATA
    ANDA #SECOND_DRIVE
    CLC
    ROLA
    ROLA
    ORAA #FIRST_DISK_ID
    STAA NODE
    LDX #MAIN_LOOP
    STX NMI_RETURN
    JMP START_IDLE

;; Waits for work, with interrupts on. Each pass reads the WD2793's status, which clears its INTRQ, and makes NMI
;; return here; counts MOTOR_TICKS down on the output compare flag, turning the motor and select off when they run
;; out; while there is no work, keeps the drive's status up to date: NO_DISK while there is no disk (which also marks
;; BLOCK_BUFFER empty, NO_BLOCK, and sets NEEDS_RESTORE), and OK, with the motor started, once a disk is in after
;; NO_DISK; and runs the work NET_INTERRUPT asks for (REQUEST).
MAIN_LOOP:
    LDX #FDC_STATUS
    LDAB $00,X
    LDX #MAIN_LOOP
    STX NMI_RETURN
    LDAA MOTOR_TICKS
    BEQ CHECK_DISK
    LDAA #OCF
    BITA TCSR
    BEQ CHECK_DISK
    LDAA TCSR
    LDD TIMER
    ADDD #MOTOR_TICK_CYCLES
    STD OUTCMP
    DEC MOTOR_TICKS
    BNE CHECK_DISK
    LDAA P1DATA
    ANDA #<~(MOTOR | DRIVE_SELECT)
    STAA P1DATA
CHECK_DISK:
    LDAA REQUEST
    BNE RUN_WORK
    LDAB #NO_DRIVE
    STAB >DRIVE_1_STATUS
    LDAB P1DATA
    BITB #NO_DISK_LINE
    BEQ DISK_IN
    LDAA #NO_DISK
    STAA >DRIVE_0_STATUS
    LDAA #NO_BLOCK
    STAA BUFFER_DRIVE
    LDAA #TRUE
    STAA NEEDS_RESTORE
    LDAA P1DATA
    ANDA #<~(MOTOR | DRIVE_SELECT)
    STAA P1DATA
    BRA CHECK_REQUEST
DISK_IN:
    LDAA #OK
    LDAB DRIVE_0_STATUS
    CMPB #NO_DISK
    BCS CHECK_REQUEST
    CMPB #WRITE_PROTECTED
    BEQ CHECK_REQUEST
    PSHA
    PSHB
    LDAA P1DATA
    ORAA #MOTOR | SIDE_SELECT
    STAA P1DATA
    JSR START_MOTOR_TICKS
    PULB
    PULA
    CMPB #WRITE_PROTECTED
    BEQ CHECK_REQUEST
    STAA DRIVE_0_STATUS
CHECK_REQUEST:
    LDAA REQUEST
    BEQ MAIN_LOOP

;; Runs the work asked for: a reset recalibrates and restarts; a read or a write for a drive other than 0 is dropped,
;; unanswered, with no status change; the drop turns nothing back on, so if NET_RETURN left the receive interrupt
;; off, the drive no longer hears the network until it is powered on again.
RUN_WORK:
    CMPA #RESET_WORK
    BEQ RUN_RESET
    LDAB REQUESTED_DRIVE
    BEQ RUN_COMMAND
    CLR REQUEST
    BRA MAIN_LOOP

;; Runs a read or a write, with interrupts off. With no disk it goes back through START_IDLE to MAIN_LOOP leaving
;; REQUEST set, so it runs again and again, restarting MOTOR_TICKS each time, until a disk is put in. It starts the
;; motor, pauses, recalibrates if NEEDS_RESTORE, then writes to READY_BLOCK and FORMAT_BLOCK are handled here; other
;; blocks are found (LOCATE) and read or written.
RUN_COMMAND:
    SEI
    LDAA P1DATA
    BITA #NO_DISK_LINE
    BEQ RUN_COMMAND_START
    JMP START_IDLE
RUN_COMMAND_START:
    JSR MOTOR_ON
    LDX #COMMAND_PAUSE
RUN_COMMAND_WAIT:
    DEX
    BNE RUN_COMMAND_WAIT
    TST NEEDS_RESTORE
    BEQ CHECK_SPECIAL_BLOCK
    JSR RESTORE
    CLR NEEDS_RESTORE
CHECK_SPECIAL_BLOCK:
    LDAA REQUEST_COMMAND
    CMPA #WRITE_WORK
    BNE LOCATE_COMMAND
    LDX REQUESTED_BLOCK
    CPX #(<READY_BLOCK << 8) | >READY_BLOCK
    BNE CHECK_FORMAT_BLOCK
    BRA SPECIAL_BLOCK_DONE

;; FORMAT_BLOCK: formats the disk, then marks BLOCK_BUFFER empty (NO_BLOCK) and sets REQUESTED_BLOCK's low two bytes
;; to $FF, storing them more than once.
CHECK_FORMAT_BLOCK:
    CPX #(<FORMAT_BLOCK << 8) | >FORMAT_BLOCK
    BNE LOCATE_COMMAND
    JSR FORMAT
    CLR TRACK
    LDAA #NO_BLOCK
    LDAB #NO_BLOCK
    STD BUFFER_BLOCK
    STD BUFFER_BLOCK + 2
    STAA BUFFER_DRIVE
    STD REQUESTED_BLOCK
    STD REQUESTED_BLOCK
    STAA REQUESTED_BLOCK
SPECIAL_BLOCK_DONE:
    CLR REQUEST
    JMP COMMAND_OK
LOCATE_COMMAND:
    JSR LOCATE
    BCC CHOOSE_COMMAND
    JMP COMMAND_NOT_FOUND
CHOOSE_COMMAND:
    LDAA REQUEST_COMMAND
    CMPA #READ_WORK
    BEQ READ_COMMAND
    CMPA #WRITE_WORK
    BEQ WRITE_COMMAND
    JMP COMMAND_OK
RUN_RESET:
    JSR MOTOR_ON
    JSR RESTORE
    JMP RESET

;; Reads REQUESTED_BLOCK's two sectors into BLOCK_BUFFER, the first to its first half and the second to its second,
;; seeking the track once a try, up to BLOCK_TRIES_ALLOWED times with a RESTORE between. The second half's LDAA TRACK
;; is overwritten at once.
READ_COMMAND:
    LDAA P1DATA
    BITA #NO_DISK_LINE
    BEQ READ_COMMAND_START
    JMP COMMAND_NO_DISK
READ_COMMAND_START:
    JSR MOTOR_ON
    LDAA #BLOCK_TRIES_ALLOWED
    STAA BLOCK_TRIES
READ_TRY:
    LDD #DATA_TO_RAM
    STD TRANSFER
    LDAA TRACK
    JSR SEEK
    BNE READ_FAILED
    LDAA FIRST_SECTOR
    JSR SKEW_SECTOR
    JSR READ_SECTOR
    TSTA
    BNE READ_FAILED
    LDD #DATA_TO_RAM + SECTOR_SIZE
    STD TRANSFER
    LDAA TRACK
    LDAA FIRST_SECTOR
    INCA
    JSR SKEW_SECTOR
    JSR READ_SECTOR
    TSTA
    BEQ READ_DONE

;; Gives up after the last try, by the last result: NOT_FOUND for RESULT_BAD_PLACE or RESULT_NOT_FOUND, BAD_CRC for
;; RESULT_BAD_DATA, NO_DISK for RESULT_NO_DISK.
;; In: A = the result
READ_FAILED:
    LDAB BLOCK_TRIES
    DECB
    STAB BLOCK_TRIES
    BNE READ_RETRY
    DECA
    BEQ READ_NOT_FOUND
    DECA
    BEQ READ_NOT_FOUND
    DECA
    BEQ READ_BAD_CRC
    JMP COMMAND_NO_DISK
READ_NOT_FOUND:
    JMP COMMAND_NOT_FOUND
READ_BAD_CRC:
    JMP COMMAND_BAD_CRC
READ_RETRY:
    JSR RESTORE
    BRA READ_TRY

;; BLOCK_BUFFER now holds REQUESTED_BLOCK.
READ_DONE:
    LDD REQUESTED_BLOCK
    STD BUFFER_BLOCK
    LDD REQUESTED_BLOCK + 2
    STD BUFFER_BLOCK + 2
    LDAA REQUESTED_DRIVE
    STAA BUFFER_DRIVE
    BRA COMMAND_OK

;; Writes BLOCK_BUFFER as REQUESTED_BLOCK's two sectors, seeking the track once a try, up to BLOCK_TRIES_ALLOWED
;; times with a RESTORE between; after the last try a RESULT_NO_DISK gives NO_DISK, a RESULT_PROTECTED
;; WRITE_PROTECTED, and the rest NOT_FOUND. With a disk in, it first marks the buffer empty (NO_BLOCK); with none it
;; gives NO_DISK at once.
WRITE_COMMAND:
    LDAA P1DATA
    BITA #NO_DISK_LINE
    BNE COMMAND_NO_DISK
    LDAA #NO_BLOCK
    STAA BUFFER_DRIVE
    JSR MOTOR_ON
    LDAA #BLOCK_TRIES_ALLOWED
    STAA BLOCK_TRIES
WRITE_TRY:
    LDD #RAM_TO_DATA
    STD TRANSFER
    LDAA TRACK
    JSR SEEK
    BNE WRITE_FAILED
    LDAA FIRST_SECTOR
    JSR SKEW_SECTOR
    JSR WRITE_SECTOR
    TSTA
    BNE WRITE_FAILED
    LDD #RAM_TO_DATA + SECTOR_SIZE
    STD TRANSFER
    LDAA FIRST_SECTOR
    INCA
    JSR SKEW_SECTOR
    JSR WRITE_SECTOR
    TSTA
    BEQ COMMAND_OK
WRITE_FAILED:
    LDAB BLOCK_TRIES
    DECB
    STAB BLOCK_TRIES
    BNE WRITE_RETRY
    CMPA #RESULT_NO_DISK
    BEQ COMMAND_NO_DISK
    CMPA #RESULT_PROTECTED
    BNE COMMAND_NOT_FOUND
    LDAA #WRITE_PROTECTED
    BRA COMMAND_DONE
WRITE_RETRY:
    JSR RESTORE
    BRA WRITE_TRY

;; Records the work's result as the drive's status, then listens again (START_IDLE). COMMAND_NO_DISK also names
;; REQUESTED_BLOCK and REQUESTED_DRIVE as BUFFER_BLOCK and BUFFER_DRIVE: after a read BLOCK_BUFFER doesn't hold that
;; block, and after a write it holds the data that wasn't written.
COMMAND_OK:
    LDAA #OK
    BRA COMMAND_DONE
COMMAND_NO_DISK:
    LDD REQUESTED_BLOCK
    STD BUFFER_BLOCK
    LDD REQUESTED_BLOCK + 2
    STD BUFFER_BLOCK + 2
    LDAA REQUESTED_DRIVE
    STAA BUFFER_DRIVE
    LDAA #NO_DISK
    BRA COMMAND_DONE
COMMAND_BAD_CRC:
    LDAA #BAD_CRC
    BRA COMMAND_DONE
COMMAND_NOT_FOUND:
    LDAA #NOT_FOUND
COMMAND_DONE:
    STAA DRIVE_0_STATUS
    BRA COMMAND_FINISHED

;; Not reached: records a result as DRIVE_1_STATUS.
COMMAND_DONE_DRIVE_1:
    STAA DRIVE_1_STATUS
COMMAND_FINISHED:
    CLR REQUEST
    LDAA #RIE | RE | TE | WU
    STAA TRCS

;; Starts MOTOR_TICKS and MAIN_LOOP, listening with interrupts on.
START_IDLE:
    JSR START_MOTOR_TICKS
    LDAA #RIE | RE | TE | WU
    STAA TRCS
    CLRA
    STAA NET_STATE
    CLI
    JMP MAIN_LOOP

;; Works out where REQUESTED_BLOCK is from its low ten bits: TRACK is the block / 4 and FIRST_SECTOR 2 x (block AND
;; 3) + 1. It also sets port 1 to the motor, select and side select, which clears ENP.
;; Out: carry = set if TRACK is TRACKS or more
;; Keeps: A, B
LOCATE:
    PSHB
    PSHA
    LDAA #MOTOR | DRIVE_SELECT | SIDE_SELECT
    STAA P1DATA
    LDAB REQUESTED_BLOCK
    LDAA REQUESTED_BLOCK + 1
    LSRD
    LSRD
    STAB TRACK
    CMPB #TRACKS
    BCC LOCATE_DONE
    LDAB REQUESTED_BLOCK
    ANDB #3
    ASLB
    INCB
    STAB FIRST_SECTOR
    SEC
LOCATE_DONE:
    TPA
    EORA #1                         ; the carry
    TAP
    PULA
    PULB
    RTS

;; Recalibrates: RESTORE with verify, waiting for its NMI, then sets the track register and SEEK_TRACK to 0. With no
;; disk, or if the disk is taken out while it steps (then the command is forced to end), it only does the last.
RESTORE:
    LDAA P1DATA
    BITA #NO_DISK_LINE
    BNE RESTORE_DONE
    LDX #RESTORE_DONE
    STX NMI_RETURN
    LDX #FDC_COMMAND
    LDAA #RESTORE_COMMAND | VERIFY | STEP_20_MS
    STAA $00,X
    LDAA #NO_DISK_LINE
RESTORE_WAIT:
    BITA P1DATA
    BEQ RESTORE_WAIT
    JSR FORCE_INTERRUPT
RESTORE_DONE:
    LDX #FDC_TRACK
    CLRA
    STAA $00,X
    STAA SEEK_TRACK
    RTS

;; Moves the head to a track: SEEK with verify, waiting for its NMI, then writes the track register and sets ENP from
;; INNER_TRACK in. SEEK's status isn't checked: a track not verified shows up as RECORD NOT FOUND in the read or
;; write.
;; In: A = the track
;; Out: A = RESULT_OK, or RESULT_BAD_PLACE if there is no disk, the track is TRACKS or more, or the disk was taken
;; out (then the command is forced to end); zero = set for RESULT_OK
SEEK:
    LDAB P1DATA
    BITB #NO_DISK_LINE
    BNE SEEK_FAILED
    CMPA #TRACKS
    BCC SEEK_FAILED
    LDX #SEEK_DONE
    STX NMI_RETURN
    LDX #FDC_DATA
    STAA $00,X
    STAA SEEK_TRACK
    LDX #FDC_COMMAND
    LDAB #SEEK_COMMAND | VERIFY | STEP_20_MS
    STAB $00,X
    LDAA #NO_DISK_LINE
SEEK_WAIT:
    BITA P1DATA
    BEQ SEEK_WAIT
    JSR FORCE_INTERRUPT
    BRA SEEK_FAILED
SEEK_DONE:
    LDAA SEEK_TRACK
    LDX #FDC_TRACK
    STAA $00,X
    CMPA #INNER_TRACK
    BCC SEEK_INNER
    LDAA P1DATA
    ANDA #<~ENP
    STAA P1DATA
    BRA SEEK_OK
SEEK_INNER:
    LDAA P1DATA
    ORAA #ENP
    STAA P1DATA
SEEK_OK:
    CLRA
    RTS
SEEK_FAILED:
    LDAA #RESULT_BAD_PLACE
    RTS

;; Reads a sector into the RAM: each byte with DRQ high is moved by a read of TRANSFER's next address, until NMI ends
;; the command. Tries SECTOR_TRIES_ALLOWED times while the sector isn't found, has a CRC error or lost data.
;; In: A = the sector, TRANSFER = DATA_TO_RAM plus where it goes in BLOCK_BUFFER
;; Out: A = RESULT_OK, RESULT_BAD_PLACE (sector above SECTORS), RESULT_NOT_FOUND, RESULT_BAD_DATA or RESULT_NO_DISK
READ_SECTOR:
    STAA SECTOR
    CMPA #SECTORS + 1
    BCC READ_SECTOR_BAD
    LDAA #SECTOR_TRIES_ALLOWED
    STAA SECTOR_TRIES
READ_SECTOR_TRY:
    LDX #FDC_SECTOR
    LDAA SECTOR
    STAA $00,X
    LDX #READ_SECTOR_DONE
    STX NMI_RETURN
    LDX #FDC_COMMAND
    LDAA #READ_SECTOR_COMMAND | SETTLE
    STAA $00,X
    LDX TRANSFER
READ_SECTOR_BYTE:
    LDAB P1DATA
    BITB #DRQ | NO_DISK_LINE
    BEQ READ_SECTOR_BYTE
    LDAA $00,X
    INX
    BITB #NO_DISK_LINE
    BEQ READ_SECTOR_BYTE
    JSR FORCE_INTERRUPT
    LDAA #RESULT_NO_DISK
    BRA READ_SECTOR_EXIT
READ_SECTOR_BAD:
    LDAA #RESULT_BAD_PLACE
    BRA READ_SECTOR_EXIT

;; Where NMI returns when READ SECTOR ends.
READ_SECTOR_DONE:
    LDAB WD_STATUS
    LDAA #RESULT_BAD_DATA
    BITB #CRC_ERROR | LOST_DATA
    BEQ READ_SECTOR_FOUND
    DEC SECTOR_TRIES
    BNE READ_SECTOR_TRY
    BRA READ_SECTOR_EXIT
READ_SECTOR_FOUND:
    LDAA #RESULT_NOT_FOUND
    BITB #RECORD_NOT_FOUND
    BEQ READ_SECTOR_OK
    DEC SECTOR_TRIES
    BNE READ_SECTOR_TRY
    BRA READ_SECTOR_EXIT
READ_SECTOR_OK:
    CLRA
READ_SECTOR_EXIT:
    RTS

;; Writes a sector from the RAM as READ_SECTOR reads one, through RAM_TO_DATA. Tries SECTOR_TRIES_ALLOWED times while
;; the sector isn't found or data was lost.
;; In: A = the sector, TRANSFER = RAM_TO_DATA plus where it is in BLOCK_BUFFER
;; Out: A = RESULT_OK, RESULT_BAD_PLACE (sector above SECTORS), RESULT_NOT_FOUND, RESULT_PROTECTED or RESULT_NO_DISK
WRITE_SECTOR:
    STAA SECTOR
    CMPA #SECTORS + 1
    BCC WRITE_SECTOR_BAD
    LDAA #SECTOR_TRIES_ALLOWED
    STAA SECTOR_TRIES
WRITE_SECTOR_TRY:
    LDAA SECTOR
    LDX #FDC_SECTOR
    STAA $00,X
    LDX #WRITE_SECTOR_DONE
    STX NMI_RETURN
    LDAA #WRITE_SECTOR_COMMAND | SETTLE
    LDX #FDC_COMMAND
    STAA $00,X
    LDX TRANSFER
WRITE_SECTOR_BYTE:
    LDAB P1DATA
    BITB #DRQ | NO_DISK_LINE
    BEQ WRITE_SECTOR_BYTE
    LDAA $00,X
    INX
    BITB #NO_DISK_LINE
    BEQ WRITE_SECTOR_BYTE
    JSR FORCE_INTERRUPT
    LDAA #RESULT_NO_DISK
    BRA WRITE_SECTOR_EXIT
WRITE_SECTOR_BAD:
    LDAA #RESULT_BAD_PLACE
    BRA WRITE_SECTOR_EXIT

;; Where NMI returns when WRITE SECTOR ends.
WRITE_SECTOR_DONE:
    LDAB WD_STATUS
    LDAA #RESULT_NOT_FOUND
    BITB #RECORD_NOT_FOUND | LOST_DATA
    BEQ WRITE_SECTOR_FOUND
    DEC SECTOR_TRIES
    BNE WRITE_SECTOR_TRY
    BRA WRITE_SECTOR_EXIT
WRITE_SECTOR_FOUND:
    LDAA #RESULT_PROTECTED
    BITB #WRITE_PROTECT
    BNE WRITE_SECTOR_EXIT
    CLRA
WRITE_SECTOR_EXIT:
    RTS

;; Turns the motor, select and side select on and waits for the disk to come up to speed (MOTOR_ON_PARTS), unless the
;; drive is already selected.
;; Keeps: A, B, X
MOTOR_ON:
    PSHA
    PSHX
    LDAA P1DATA
    BITA #DRIVE_SELECT
    BNE MOTOR_ON_DONE
    ORAA #MOTOR | DRIVE_SELECT | SIDE_SELECT
    STAA P1DATA
    LDAA #MOTOR_ON_PARTS
MOTOR_ON_WAIT:
    LDX #MOTOR_ON_PASSES
MOTOR_ON_WAIT_NEXT:
    DEX
    BNE MOTOR_ON_WAIT_NEXT
    DECA
    BNE MOTOR_ON_WAIT
MOTOR_ON_DONE:
    PULX
    PULA
    RTS

;; Not called: turns the motor and select off.
;; Keeps: A, B, X
MOTOR_OFF:
    PSHA
    LDAA P1DATA
    ANDA #<~(MOTOR | DRIVE_SELECT)
    STAA P1DATA
    PULA
    RTS

;; Starts MOTOR_TICKS from MOTOR_TICKS_ALLOWED and the output compare for the first tick.
;; Out: A = MOTOR_TICKS_ALLOWED
;; Keeps: X
START_MOTOR_TICKS:
    LDAA TCSR
    LDD TIMER
    ADDD #MOTOR_TICK_CYCLES
    STD OUTCMP
    LDAA #MOTOR_TICKS_ALLOWED
    STAA MOTOR_TICKS
    RTS

;; Not reached: sets DRIVE_0_STATUS to NO_DISK, then forces the command to end (FORCE_INTERRUPT).
SET_NO_DISK:
    LDAA #NO_DISK
    STAA >DRIVE_0_STATUS

;; Ends the WD2793's command at once (FORCE INTERRUPT) and sets NEEDS_RESTORE.
;; Out: A = TRUE, X = FDC_COMMAND
;; Keeps: B
FORCE_INTERRUPT:
    LDX #FDC_COMMAND
    LDAA #FORCE_INTERRUPT_COMMAND
    STAA $00,X
    LDAA #TRUE
    STAA NEEDS_RESTORE
    RTS

;; Turns a sector of the block's order into the disk's (SECTOR_SKEW).
;; In: A = the sector, 1 to SECTORS
;; Out: A = the sector on the disk
;; Keeps: B, X
SKEW_SECTOR:
    PSHX
    PSHB
    TAB
    DECB
    LDX #SECTOR_SKEW
    ABX
    LDAA $00,X
    PULB
    PULX
    RTS

;; Where each of the block order's sectors 1 to 8 is on the disk: a block's two halves are never next to each other
;; on the track.
SECTOR_SKEW:
    .byte 1, 6, 3, 8, 5, 2, 7, 4

;; The WD2793's INTRQ: reads its status, which clears INTRQ, and returns to NMI_RETURN instead of where it was
;; interrupted, by writing NMI_RETURN over the return address on the stack, so the routine that started the command
;; goes on there with the registers it had. Reads the status again a few cycles later into WD_STATUS.
NMI:
    LDX #FDC_STATUS
    LDAA $00,X
    TSX
    LDAB #5                         ; the return address
    ABX
    LDD NMI_RETURN
    STAA $00,X
    INX
    STAB $00,X
    LDX #FDC_STATUS
    BRN *
    LDAA $00,X
    STAA WD_STATUS
    RTI

;; Not used.
IGNORE_NMI:
    RTI

;; Formats the disk, from track 39 down to 0: seeks each track, then writes it with WRITE TRACK, in double density:
;; gap 1, then for sectors 1 to SECTORS in order an ID field (track, side 0, sector, SIZE_CODE) and a data field of
;; FILL_BYTE, each with its gap, and gap bytes until the track ends at the index pulse. A track that lost data is
;; written again, up to FORMAT_TRIES_ALLOWED writes in all. Then it recalibrates. With no disk it only turns the
;; motor and select off (port 1 = SIDE_SELECT).
FORMAT:
    LDAA P1DATA
    BITA #NO_DISK_LINE
    BEQ FORMAT_START
    JMP FORMAT_NO_DISK
FORMAT_START:
    JSR RESTORE
    LDAA #TRACKS - 1
    STAA FORMAT_TRACK
FORMAT_TRACK_SEEK:
    LDX #FORMAT_SEEK_DONE
    STX NMI_RETURN
    LDX #FDC_DATA
    LDAA FORMAT_TRACK
    STAA $00,X
    LDX #FDC_COMMAND
    LDAA #SEEK_COMMAND | VERIFY | STEP_20_MS
    STAA $00,X

;; Waits for the seek's NMI.
FORMAT_SEEK_WAIT:
    BRA FORMAT_SEEK_WAIT

;; Where NMI returns when the seek ends.
FORMAT_SEEK_DONE:
    LDAA #FORMAT_TRIES_ALLOWED
    STAA FORMAT_TRIES
FORMAT_WRITE_TRACK:
    LDAA #MOTOR | DRIVE_SELECT | SIDE_SELECT
    STAA P1DATA
    LDAA #1
    STAA FORMAT_SECTOR
    LDX #FORMAT_TRACK_DONE
    STX NMI_RETURN
    LDAA FORMAT_TRACK
    CMPA #INNER_TRACK
    BCC FORMAT_INNER
    LDAA P1DATA
    ANDA #<~ENP
    STAA P1DATA
    LDAA #WRITE_TRACK_COMMAND
    BRA FORMAT_TRACK_START
FORMAT_INNER:
    LDAA P1DATA
    ORAA #ENP
    STAA P1DATA
    LDAA #WRITE_TRACK_COMMAND
FORMAT_TRACK_START:
    LDX #FDC_COMMAND
    STAA $00,X
    LDX #FDC_DATA
    LDAB #LONG_GAP
FORMAT_GAP_1:
    LDAA #DRQ
FORMAT_GAP_1_WAIT:
    BITA P1DATA
    BEQ FORMAT_GAP_1_WAIT
    LDAA #GAP_BYTE
    STAA $00,X
    DECB
    BNE FORMAT_GAP_1
FORMAT_SECTOR_START:
    LDAB #MARK_ZEROS
FORMAT_ID_ZEROS:
    LDAA #DRQ
FORMAT_ID_ZEROS_WAIT:
    BITA P1DATA
    BEQ FORMAT_ID_ZEROS_WAIT
    LDAA #0
    STAA $00,X
    DECB
    BNE FORMAT_ID_ZEROS
    LDAB #MARK_SYNCS
FORMAT_ID_SYNC:
    LDAA #DRQ
FORMAT_ID_SYNC_WAIT:
    BITA P1DATA
    BEQ FORMAT_ID_SYNC_WAIT
    LDAA #MARK_SYNC
    STAA $00,X
    DECB
    BNE FORMAT_ID_SYNC
    LDAA #DRQ
FORMAT_ID_MARK_WAIT:
    BITA P1DATA
    BEQ FORMAT_ID_MARK_WAIT
    LDAA #ID_MARK
    STAA $00,X
    LDAA #DRQ
FORMAT_ID_TRACK_WAIT:
    BITA P1DATA
    BEQ FORMAT_ID_TRACK_WAIT
    LDAA FORMAT_TRACK
    STAA $00,X
    LDAA #DRQ
FORMAT_ID_SIDE_WAIT:
    BITA P1DATA
    BEQ FORMAT_ID_SIDE_WAIT
    CLRA
    STAA $00,X
    LDAA #DRQ
FORMAT_ID_SECTOR_WAIT:
    BITA P1DATA
    BEQ FORMAT_ID_SECTOR_WAIT
    LDAA FORMAT_SECTOR
    STAA $00,X
    INCA
    STAA FORMAT_SECTOR
    LDAA #DRQ
FORMAT_ID_SIZE_WAIT:
    BITA P1DATA
    BEQ FORMAT_ID_SIZE_WAIT
    LDAA #SIZE_CODE
    STAA $00,X
    LDAA #DRQ
FORMAT_ID_CRC_WAIT:
    BITA P1DATA
    BEQ FORMAT_ID_CRC_WAIT
    LDAA #WRITE_CRC
    STAA $00,X
    LDAB #SHORT_GAP
FORMAT_GAP_2:
    LDAA #DRQ
FORMAT_GAP_2_WAIT:
    BITA P1DATA
    BEQ FORMAT_GAP_2_WAIT
    LDAA #GAP_BYTE
    STAA $00,X
    DECB
    BNE FORMAT_GAP_2
    LDAB #MARK_ZEROS
FORMAT_DATA_ZEROS:
    LDAA #DRQ
FORMAT_DATA_ZEROS_WAIT:
    BITA P1DATA
    BEQ FORMAT_DATA_ZEROS_WAIT
    LDAA #0
    STAA $00,X
    DECB
    BNE FORMAT_DATA_ZEROS
    LDAB #MARK_SYNCS
FORMAT_DATA_SYNC:
    LDAA #DRQ
FORMAT_DATA_SYNC_WAIT:
    BITA P1DATA
    BEQ FORMAT_DATA_SYNC_WAIT
    LDAA #MARK_SYNC
    STAA $00,X
    DECB
    BNE FORMAT_DATA_SYNC
    LDAA #DRQ
FORMAT_DATA_MARK_WAIT:
    BITA P1DATA
    BEQ FORMAT_DATA_MARK_WAIT
    LDAA #DATA_MARK
    STAA $00,X
    CLRB
FORMAT_DATA_1:
    LDAA #DRQ
FORMAT_DATA_1_WAIT:
    BITA P1DATA
    BEQ FORMAT_DATA_1_WAIT
    LDAA #FILL_BYTE
    STAA $00,X
    DECB
    BNE FORMAT_DATA_1
FORMAT_DATA_2:
    LDAA #DRQ
FORMAT_DATA_2_WAIT:
    BITA P1DATA
    BEQ FORMAT_DATA_2_WAIT
    LDAA #FILL_BYTE
    STAA $00,X
    DECB
    BNE FORMAT_DATA_2
    LDAA #DRQ
FORMAT_DATA_CRC_WAIT:
    BITA P1DATA
    BEQ FORMAT_DATA_CRC_WAIT
    LDAA #WRITE_CRC
    STAA $00,X
    LDAB #LONG_GAP
FORMAT_GAP_3:
    LDAA #DRQ
FORMAT_GAP_3_WAIT:
    BITA P1DATA
    BEQ FORMAT_GAP_3_WAIT
    LDAA #GAP_BYTE
    STAA $00,X
    DECB
    BNE FORMAT_GAP_3
    LDAA FORMAT_SECTOR
    CMPA #SECTORS + 1
    BEQ FORMAT_GAP_4
    JMP FORMAT_SECTOR_START
FORMAT_GAP_4:
    LDAB #GAP_BYTE
FORMAT_GAP_4_WAIT:
    LDAA P1DATA
    BITA #DRQ
    BEQ FORMAT_GAP_4_WAIT
    STAB $00,X
    BRA FORMAT_GAP_4_WAIT

;; Where NMI returns when WRITE TRACK ends: waits for BUSY to clear, then writes the track again after LOST DATA, or
;; goes on to the next.
FORMAT_TRACK_DONE:
    LDX #FDC_STATUS
    LDAB $00,X
    BITB #BUSY
    BNE FORMAT_TRACK_DONE
    LDAA WD_STATUS
    BITA #LOST_DATA
    BEQ FORMAT_NEXT_TRACK
    DEC FORMAT_TRIES
    BEQ FORMAT_NEXT_TRACK
    JMP FORMAT_WRITE_TRACK
FORMAT_NEXT_TRACK:
    DEC FORMAT_TRACK
    LDAA FORMAT_TRACK
    CMPA #$FF                       ; past track 0
    BEQ FORMAT_DONE
    JMP FORMAT_TRACK_SEEK
FORMAT_DONE:
    JSR RESTORE
    RTS
FORMAT_NO_DISK:
    LDAA #SIDE_SELECT
    STAA P1DATA
    RTS

    ; Not used.
    .res $FFEF - *, $FF

;; The interrupts the disk drive doesn't use.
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
    .dbyt NMI                       ; NMI, the WD2793's INTRQ
RESET_VECTOR:
    .dbyt RESET
