; rom: $F800-$FFFF sha256=79bc2380e05afbff9bb777e104bbabc6cad5c24c0805cbe8e34394e6d5fc1fad
; data: $FC3D-$FC46
; data: $FF37-$FFFF
; equate: INIT_PCB_ADDR
;; The names of the Adam's ADAMnet master 6801's firmware, $F800-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6801

;; Port 1's data direction register.
P1DDR = $00

;; Port 2's data direction register.
P2DDR = $01

;; Port 1's data: the Z80's address lines BA8-BA15 during DMA.
P1DATA = $02

;; Port 2's data: the DMA's control lines and the network.
P2DATA = $03

;; Port 3's data direction register.
P3DDR = $04

;; Port 4's data direction register.
P4DDR = $05

;; Port 3's data: the Z80's data bus during DMA.
P3DATA = $06

;; Port 4's data: the Z80's address lines BA0-BA7 during DMA.
P4DATA = $07

;; Port 3's control and status register.
P3CSR = $0F

;; The serial interface's rate and mode control register.
RMCR = $10

;; The serial interface's transmit/receive control and status register.
TRCS = $11

;; The serial interface's receive data register.
RX = $12

;; The serial interface's transmit data register.
TX = $13

;; The bytes left to receive (NET_RECEIVE_DATA), or the bytes sent so far (NET_SEND_DATA); high byte first.
NET_COUNT = $80

;; Its low byte.
NET_COUNT_LOW = $81

;; The checksum of the bytes so far: their exclusive OR (ADAMTRM figure 3-3).
NET_CHECKSUM = $82

;; The stack pointer while DMA_READ and DMA_WRITE use S to clear two registers at once.
SAVED_STACK = $8E

;; NET_DEVICE's address.
NET_ADDRESS = $91

;; The top of the stack.
STACK_TOP = $B6

;; Where the PCB is in the Z80's RAM.
PCB_ADDRESS = $B7

;; The DCBs MAIN_LOOP has left to look at.
DCBS_LEFT = $B9

;; The next DCB MAIN_LOOP looks at.
DCB_ADDRESS = $BA

;; A DCB's DCB_MAXL_LO.
MAX_LENGTH = $C6

;; A DCB's DCB_BUF_LEN_LO.
BUFFER_LENGTH = $C8

;; The transaction's device: its address and ADDRESS_FLAG.
NET_DEVICE = $F9

;; Where in the Z80's RAM the transaction's data goes or comes from.
NET_BUFFER = $FA

;; The data's length, high byte first: NET_SEND's to send; after NET_RECEIVE, the message's.
NET_LENGTH = $FC

;; Its low byte.
NET_LENGTH_LOW = $FD

;; What NET_TRANSACTION does.
NET_REQUEST = $FE

;; How the last transaction went: DONE or an error.
NET_RESULT = $FF

;; Reads a byte of the Z80's RAM by DMA: puts the address on ports 1 and 4 and DMA_READ_LINES on port 2, makes those
;; ports outputs, and, after a read of P3DATA that opens its latch, writes P3DATA, whose output strobe has the MIOC
;; read the byte into port 3's latch; then gives the lines back (ports 1, 3 and 4 in, port 2's transmit line only
;; out) and reads the latch. It uses S to clear P3DDR and P4DDR in one store, so the stack can't be used in the
;; middle.
;; In: X = the address
;; Out: A = the byte
;; Keeps: B, X
DMA_READ = $F800

;; Writes a byte to the Z80's RAM by DMA, as DMA_READ reads one, with DMA_WRITE_LINES and port 3 an output; P3CSR is
;; cleared, so the output strobe comes from a read of P3DATA.
;; In: A = the byte, X = the address
;; Keeps: A, B, X
DMA_WRITE = $F833

;; Sets DONE in the byte of the Z80's RAM at X: the answer to a PCB command.
;; In: X = the address
;; Out: A = the byte, with DONE
;; Keeps: B, X
MARK_DONE = $F865

;; Reads the PCB's command.
;; Out: A = the command, X = PCB_ADDRESS
;; Keeps: B
READ_PCB_COMMAND = $F86E

;; Waits for a PCB command without DONE, reading it after each DCB_PAUSE.
;; Out: A = the command, X = PCB_ADDRESS
;; Keeps: B
WAIT_PCB_COMMAND = $F874

WAIT_PCB_COMMAND_PAUSE = $F877

;; Sets up: NET_REQUEST to IDLE_REQUEST, NET_RESULT to NO_RESULT, the PCB at INIT_PCB_ADDR, ports 1, 3 and 4 in and
;; port 2's transmit line out, the serial interface at E/16 (62.5K bits a second at 1 MHz, ADAMTRM 3.7) with its
;; transmitter and receiver on; then waits 65,536 passes of 6 cycles and synchronizes with the Z80 (SYNC).
INIT = $F883

INIT_PAUSE = $F8A9

;; The reset: sets up (INIT), then runs MAIN_LOOP for good.
RESET = $F8AF

;; Runs the PCB's command (RUN_PCB_COMMAND), then each of the P_NUM_DCBS DCBs after the PCB in turn (RUN_DCB), with a
;; DCB_PAUSE before each and after the last, and starts over.
MAIN_LOOP = $F8B4

NEXT_DCB = $F8C7

NEXT_DCB_PAUSE = $F8CA

;; Synchronizes with the Z80: waits for PCB_SYNC1 in the PCB and answers it (DONE), then waits for the Z80's next
;; command and answers it if it is PCB_SYNC2; another command starts SYNC over. Each read of the PCB comes after a
;; SYNC_PAUSE.
SYNC = $F8E3

SYNC_PAUSE_1 = $F8E6

SYNC_WAIT_2 = $F8F4

SYNC_PAUSE_2 = $F8F7

;; Runs the PCB's command, unless it is answered (DONE): PCB_SYNC1 synchronizes again (SYNC), PCB_SNA moves the PCB
;; (MOVE_PCB), PCB_RESET resets the nodes (RESET_NODES) and PCB_WAIT holds the DCBs (HOLD). Any other command,
;; PCB_SYNC2 alone too, is left as it is.
RUN_PCB_COMMAND = $F90A

RUN_PCB_NOT_SYNC1 = $F918

RUN_PCB_NOT_SNA = $F920

RUN_PCB_NOT_RESET = $F928

RUN_PCB_COMMAND_DONE = $F92E

;; Takes the PCB's new address from P_REL_ADDR, answers the command in the old PCB (DONE), and runs the new PCB's
;; command.
MOVE_PCB = $F92F

;; Resets every device, addresses 1 to MAX_DEV_ADDR (RESET_REQUEST), and answers the command (DONE).
RESET_NODES = $F93F

RESET_NODES_NEXT = $F941

;; Answers PCB_WAIT (DONE) and waits for the Z80's next command, then runs it; while it is PCB_WAIT again, without
;; DONE, the firmware keeps waiting without answering. The DCBs are left alone meanwhile.
HOLD = $F959

HOLD_NEXT = $F95E

;; Runs a DCB's command, unless it is done (DONE) or its low nibble (COMMAND_BITS) is 0 (idle): DCB_RESET resets the
;; device (RESET_DEVICE), DCB_STATUS gets its status (GET_STATUS); any other command goes by DCB_DEV_TYPE: to
;; RUN_BLOCK_COMMAND for a block device (BLOCK_MODE), else to RUN_CHARACTER_COMMAND. Only the low nibble counts: $13
;; runs as DCB_WR.
;; In: X = the DCB
RUN_DCB = $F968

RUN_DCB_COMMAND = $F976

RUN_DCB_NOT_RESET = $F97E

RUN_DCB_DATA = $F986

RUN_DCB_CHARACTERS = $F999

RUN_DCB_DONE = $F99B

;; A block device's command: DCB_WR writes a block (WRITE_BLOCK), DCB_RD reads one (READ_BLOCK); any other ends with
;; BAD_COMMAND.
;; In: A = the command, X = the DCB
RUN_BLOCK_COMMAND = $F99C

RUN_BLOCK_NOT_WRITE = $F9A5

RUN_BLOCK_READ = $F9B0

RUN_BLOCK_DONE = $F9B2

;; A character device's command: DCB_RD reads (READ_CHARACTERS), DCB_WR writes (WRITE_CHARACTERS); any other ends
;; with BAD_COMMAND.
;; In: A = the command, X = the DCB
RUN_CHARACTER_COMMAND = $F9B3

RUN_CHARACTER_NOT_READ = $F9BC

RUN_CHARACTER_WRITE = $F9C7

RUN_CHARACTER_DONE = $F9CA

;; Resets a DCB's device (RESET_REQUEST) and sets the DCB's status (FINISH_DCB).
;; In: X = the DCB
RESET_DEVICE = $F9CB

;; Gets a DCB's device's status (STATUS_REQUEST) into the DCB from DCB_MAXL_LO, its four bytes giving DCB_MAXL_LO
;; (two bytes), DCB_DEV_TYPE and DCB_NODE_TYPE, and sets the DCB's status (FINISH_DCB).
;; In: X = the DCB
GET_STATUS = $F9E4

;; Reads a word of the Z80's RAM, low byte first.
;; In: X = the address
;; Out: A = the word's high byte, B = its low byte
;; Keeps: X
READ_WORD = $FA0B

;; Writes a word to the Z80's RAM, low byte first.
;; In: A = the word's high byte, B = its low byte, X = the address
;; Keeps: A, B, X
WRITE_WORD = $FA17

;; Reads a block: sends the device the block's number (DCB_SEC_NUM_0 and DCB_DEV_NUM, SEND_REQUEST), then, if
;; DCB_BUF_LEN_LO is DCB_MAXL_LO, receives its message into the buffer (RECEIVE_REQUEST); else the status is
;; LENGTH_MISMATCH. The DCB's status comes from the last step (FINISH_DCB or SET_DCB_STATUS).
;; In: X = the DCB
READ_BLOCK = $FA28

READ_BLOCK_ASKED = $FA58

READ_BLOCK_RECEIVE = $FA81

READ_BLOCK_DONE = $FA93

;; Writes a block: sends the device the block's number as READ_BLOCK does, then, if DCB_BUF_LEN_LO is DCB_MAXL_LO,
;; sends it the buffer, DCB_MAXL_LO bytes (SEND_REQUEST); else the status is LENGTH_MISMATCH.
;; In: X = the DCB
WRITE_BLOCK = $FA95

WRITE_BLOCK_ASKED = $FAC5

WRITE_BLOCK_SEND = $FAEF

WRITE_BLOCK_DONE = $FB01

;; Reads from a character device: unless DCB_BUF_LEN_LO is more than DCB_MAXL_LO (BUFFER_TOO_LONG, a signed compare),
;; receives the device's message into the buffer (RECEIVE_REQUEST) and, when that worked, puts its length in
;; DCB_BUF_LEN_LO. The message's length isn't checked against the buffer's. Then sets the DCB's status (FINISH_DCB).
;; In: X = the DCB
READ_CHARACTERS = $FB03

READ_CHARACTERS_RECEIVE = $FB2E

READ_CHARACTERS_FINISH = $FB5C

READ_CHARACTERS_DONE = $FB61

;; Writes to a character device: unless DCB_BUF_LEN_LO is more than DCB_MAXL_LO (BUFFER_TOO_LONG, a signed compare),
;; sends it DCB_BUF_LEN_LO bytes of the buffer (SEND_REQUEST), then sets the DCB's status (FINISH_DCB).
;; In: X = the DCB
WRITE_CHARACTERS = $FB63

WRITE_CHARACTERS_SEND = $FB8E

WRITE_CHARACTERS_DONE = $FBAD

;; Sets a DCB's status from NET_RESULT (SET_DCB_STATUS).
;; In: X = the DCB
;; Keeps: A, X
FINISH_DCB = $FBAF

;; Sets a DCB's status, which ends its command. DONE is set at once; an error only when DCB_RETRY_LO runs out: with
;; DCB_RETRY_LO 0 it is set at once, with $FFFF never, and else DCB_RETRY_LO is counted down and the status set when
;; it reaches 0. A DCB left as it was is run again the next time MAIN_LOOP gets to it.
;; In: A = the status, X = the DCB
;; Keeps: A, X
SET_DCB_STATUS = $FBB7

SET_DCB_STATUS_RETRY = $FBCC

SET_DCB_STATUS_COUNT = $FBD5

SET_DCB_STATUS_WRITE = $FBE2

SET_DCB_STATUS_DONE = $FBE5

;; The interrupts, none of which the master uses.
IGNORE_INTERRUPT = $FBE6

;; Runs NET_REQUEST with NET_DEVICE. First it restarts the serial interface: reads its status and data to clear them,
;; turns both halves off for a RESTART_PAUSE and on again, clears them again, pauses (NET_PAUSE) and reads them twice
;; more. By the last read of the status, NET_RESULT is TRANSMITTER_BUSY if the transmitter isn't empty, LINE_BUSY if
;; a byte has come in, LINE_ERROR after an overrun or framing error. Else it runs the request from NET_REQUESTS, or
;; sets BAD_REQUEST.
;; Out: NET_RESULT = DONE or an error (as it was for IDLE_REQUEST), NET_ADDRESS = NET_DEVICE's address when the
;; restart's checks pass
NET_TRANSACTION = $FBE7

NET_TRANSACTION_PAUSE = $FBF1

NET_TRANSACTION_SENT = $FC10

NET_TRANSACTION_QUIET = $FC19

NET_TRANSACTION_READY = $FC22

NET_BAD_REQUEST = $FC37

;; NET_TRANSACTION's entries, by NET_REQUEST.
NET_REQUESTS = $FC3D

NET_IDLE_REQUEST = $FC47

NET_RESET_REQUEST = $FC4A

NET_STATUS_REQUEST = $FC4F

NET_RECEIVE_REQUEST = $FC54

NET_SEND_REQUEST = $FC59

NET_TRANSACTION_DONE = $FC5E

;; Sends the device COMMAND_RESET, takes back its echo (DROP_ECHO), pauses (NET_PAUSE) and sets NET_RESULT to DONE;
;; there is no answer. An error leaves NET_RESULT as SEND_BYTE or DROP_ECHO set it.
NET_RESET = $FC5F

NET_RESET_DONE = $FC74

;; Asks the device's status (COMMAND_STATUS) and receives the STATUS answer's STATUS_LENGTH bytes into NET_BUFFER
;; (NET_RECEIVE_DATA). The answer must come from the device (STATUS_WRONG_DEVICE) and be STATUS (STATUS_BAD_ANSWER).
NET_STATUS = $FC75

NET_STATUS_ANSWERED = $FC93

NET_STATUS_FAILED = $FC98

NET_STATUS_CHECK = $FC9B

NET_STATUS_RECEIVE = $FCA6

;; Receives the device's message: asks whether it has one (COMMAND_RECEIVE), which it must ACK (RECEIVE_WRONG_DEVICE,
;; RECEIVE_REFUSED for a NACK, RECEIVE_BAD_ANSWER), then clears it to send (COMMAND_CLR), and it must answer SEND
;; (CLEAR_WRONG_DEVICE, CLEAR_BAD_ANSWER), followed by the length, high byte first, into NET_LENGTH, and the bytes
;; into NET_BUFFER (NET_RECEIVE_DATA). The length isn't checked: the device's message is taken whatever its length.
NET_RECEIVE = $FCAE

NET_RECEIVE_ANSWERED = $FCCC

NET_RECEIVE_FAILED = $FCD1

NET_RECEIVE_CHECK = $FCD4

NET_RECEIVE_REFUSED = $FCE3

NET_RECEIVE_CLEAR = $FCEA

NET_RECEIVE_CLEAR_ANSWERED = $FD08

NET_RECEIVE_CLEAR_FAILED = $FD0D

NET_RECEIVE_CLEAR_CHECK = $FD10

NET_RECEIVE_LENGTH = $FD1B

NET_RECEIVE_LENGTH_HIGH = $FD23

NET_RECEIVE_LENGTH_LOW = $FD2F

;; Receives NET_COUNT bytes, each written to NET_BUFFER onwards as it comes, and the checksum after them; a NET_COUNT
;; of 0 is taken as 65,536. Then answers: with a checksum that matches, ACK and DONE; else NACK and BAD_CHECKSUM. The
;; bytes are in the Z80's RAM either way.
NET_RECEIVE_DATA = $FD33

NET_RECEIVE_DATA_NEXT = $FD36

NET_RECEIVE_DATA_GOOD = $FD9A

;; Pauses (NET_PAUSE) and returns.
NET_FINISH = $FDB0

;; Waits NET_PAUSE_PASSES passes of 6 cycles.
;; Out: X = 0
;; Keeps: A, B
NET_PAUSE = $FDB4

NET_PAUSE_NEXT = $FDB7

;; Sends the device NET_LENGTH bytes from NET_BUFFER. First COMMAND_13, which it must ACK (READY_WRONG_DEVICE,
;; READY_REFUSED for a NACK, READY_BAD_ANSWER); then COMMAND_SEND, the length, high byte first, the bytes and their
;; checksum; the answer must come from the device (SEND_WRONG_DEVICE) and be ACK, which sets DONE (SEND_REFUSED for a
;; NACK, SEND_BAD_ANSWER). Only COMMAND_13's echo and the checksum's are taken back (DROP_ECHO).
NET_SEND = $FDBB

NET_SEND_ANSWERED = $FDD9

NET_SEND_FAILED = $FDDE

NET_SEND_CHECK = $FDE1

NET_SEND_NOT_NACK = $FDEC

NET_SEND_HEADER = $FDEF

NET_SEND_HEADER_FAILED = $FE06

;; Sends the bytes, each read from NET_BUFFER onwards as it goes, until NET_COUNT reaches NET_LENGTH; a NET_LENGTH of
;; 0 sends 65,536. A byte the transmitter isn't free for in SEND_TRIES - 1 polls ends with SEND_TIMEOUT, but leaves
;; the byte on the stack, so NET_SEND's return goes astray.
NET_SEND_DATA = $FE09

NET_SEND_DATA_NEXT = $FE11

NET_SEND_DATA_WAIT = $FE4A

NET_SEND_DATA_TIMEOUT = $FE58

;; Not reached.
NET_SEND_DATA_UNUSED = $FE5F

NET_SEND_DATA_SENT = $FE64

NET_SEND_ANSWERED_2 = $FE90

NET_SEND_FAILED_2 = $FE95

NET_SEND_RESULT = $FE97

NET_SEND_ACKNOWLEDGED = $FEA1

NET_SEND_REFUSED = $FEA7

NET_SEND_BAD_ANSWER = $FEAD

NET_SEND_NOT_READY = $FEB3

NET_SEND_BAD_READY = $FEB9

NET_SEND_DONE = $FEBD

;; Waits for a byte, READ_TRIES - 1 polls at most, from the network.
;; Out: carry = set and A = the byte; or carry = clear, with NET_RESULT = TIMEOUT, or RECEIVE_ERROR for a byte with
;; an overrun or framing error
NET_READ_BYTE = $FEBE

;; Where the PCB is until the Z80 moves it (INIT_PCB_ADDR).
INIT_PCB_ADDR = $FEC0

NET_READ_BYTE_WAIT = $FEC1

NET_READ_BYTE_READY = $FECA

NET_READ_BYTE_GOOD = $FED6

NET_READ_BYTE_TIMEOUT = $FED9

;; Tells whether a message's first byte has the device's address (NET_ADDRESS).
;; In: A = the byte
;; Out: carry = set if it has
;; Keeps: A, B, X
IS_FROM_DEVICE = $FEDF

IS_FROM_DEVICE_NOT = $FEE9

IS_FROM_DEVICE_DONE = $FEEA

;; Gives a message's type.
;; In: A = its first byte
;; Out: A = its type, 0 to 15
;; Keeps: B, X
MESSAGE_TYPE = $FEEC

;; Sends a byte, waiting up to SEND_TRIES - 1 polls for the transmitter.
;; In: A = the byte
;; Out: carry = set if it was sent, clear with NET_RESULT = SEND_TIMEOUT
SEND_BYTE = $FEF3

SEND_BYTE_WAIT = $FEF6

SEND_BYTE_TIMEOUT = $FF03

;; Not reached.
SEND_BYTE_UNUSED = $FF09

;; Takes back the byte just sent, which the master hears on the shared line: waits for the transmitter to take it
;; (ECHO_NOT_SENT), drops any byte received before, and waits for the echo (NO_ECHO), up to ECHO_TRIES - 1 polls for
;; each.
;; Out: carry = set if it came back, clear with NET_RESULT set
DROP_ECHO = $FF0F

DROP_ECHO_WAIT_SENT = $FF12

DROP_ECHO_WAIT_BYTE = $FF20

DROP_ECHO_NOT_SENT = $FF2B

DROP_ECHO_NONE = $FF31

;; The MC6801's interrupt vectors.
VECTORS = $FFF0

RESET_VECTOR = $FFFE

