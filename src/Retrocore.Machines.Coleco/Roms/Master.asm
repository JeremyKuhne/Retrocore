;; COLECO ADAM ADAMNET MASTER FIRMWARE ($F800-$FFFF)
;;
;; The program of the master 6801 on the Adam's memory and I/O board (master rev a 174b.u6), an MC6801 in single-chip
;; mode with its 2K ROM and 128 bytes of RAM (ADAMTRM 2.1.2). It is ADAMnet's master: the Z80 leaves work for it in
;; its own RAM, in the PCB (processor control block) and the DCBs (device communication blocks, ADAMTRM 3.8; 3.9 says
;; device control blocks) after it, and the master reads and writes that RAM by DMA through the MIOC (DMA_READ,
;; DMA_WRITE). MAIN_LOOP looks at the PCB's command (RUN_PCB_COMMAND), then at each DCB's (RUN_DCB), and runs what it
;; finds, mostly as network transactions (NET_TRANSACTION); after a DCB's, it sets the DCB's status. It uses no
;; interrupts.
;;
;; Port 1 gives the Z80's address lines BA8-BA15 and port 4 BA0-BA7, port 3 the data; port 2's line 0 is _DMA, which
;; asks the MIOC for the Z80's bus, and line 2 _BWR, low to write the Z80's RAM. Port 3's output strobe moves a byte
;; while _DMA is low, and a read's byte comes back latched by the input strobe. ADAMTRM says that the MIOC sets up
;; and runs the master's DMA, asking the Z80 for its bus (BUSRQ), but not how the master's ports drive it, so these
;; lines are from Retrocore's own AdamMasterPins, which follows MAME's adam.cpp (BSD-3-Clause, copyright holder Curt
;; Coder; credited in AdamMachine and THIRD-PARTY-NOTICES); the firmware's use of each fits them.
;;
;; The PCB's and DCBs' fields and commands have the names of ADAMTRM's section 3.8 and its EOS listing's equates; the
;; network's messages are ADAMTRM's section 3.3. Coleco documented none of the firmware's own names, so they are the
;; SDK's, after what each routine does, as are most of the result codes it leaves in NET_RESULT and the DCBs: the EOS
;; listing's DCB equates name four of them: TIMEOUT, CMND_FIN_STATUS (DONE), KBD_NAK and PR_NAK (RECEIVE_REFUSED and
;; READY_REFUSED as the keyboard and printer give them). The MC6801's registers and their bits have MC6801RM's names.
;;
;; Maintained by hand. ColecoRomSourceTests check that it assembles byte-identically to the ROM.

.cpu M6801

; The MC6801's registers (MC6801RM figure 2-17), by the names its listings use; P2DATA, which they don't use,
; follows P2DDR.
;; Port 1's data direction register.
P1DDR = $0000
;; Port 2's data direction register.
P2DDR = $0001
;; Port 1's data: the Z80's address lines BA8-BA15 during DMA.
P1DATA = $0002
;; Port 2's data: the DMA's control lines and the network.
P2DATA = $0003
;; Port 3's data direction register.
P3DDR = $0004
;; Port 4's data direction register.
P4DDR = $0005
;; Port 3's data: the Z80's data bus during DMA.
P3DATA = $0006
;; Port 4's data: the Z80's address lines BA0-BA7 during DMA.
P4DATA = $0007
;; Port 3's control and status register.
P3CSR = $000F
;; The serial interface's rate and mode control register.
RMCR = $0010
;; The serial interface's transmit/receive control and status register.
TRCS = $0011
;; The serial interface's receive data register.
RX = $0012
;; The serial interface's transmit data register.
TX = $0013

; Register bits (MC6801RM).
;; P3CSR: LATCH ENABLE, port 3's input latch, which the input strobe (IS3) loads.
LATCH_ENABLE = $08
;; P3CSR: OSS, set for the output strobe (OS3) on a write of P3DATA, clear for it on a read.
OSS = $10
;; RMCR: CC0, which with CC1 clear selects NRZ with the internal clock; SS1 and SS0 clear give E/16.
CC0 = $04
;; TRCS: the transmitter's enable.
TE = $02
;; TRCS: the receiver's enable.
RE = $08
;; TRCS: the transmit data register is empty.
TDRE = $20
;; TRCS: an overrun or framing error.
ORFE = $40
;; TRCS: the receive data register is full.
RDRF = $80

; Port 2's lines (Retrocore's AdamMasterPins).
;; An output, _DMA: low asks the MIOC for the Z80's bus.
DMA_LINE = $01
;; An output, _BWR: low for a DMA write to the Z80's RAM, high for a read.
BWR_LINE = $04
;; The serial interface's receive line (an input), ADAMnet's data line.
RECEIVE_LINE = $08
;; The serial interface's transmit line (an output).
TRANSMIT_LINE = $10
;; P2DDR during DMA: _DMA, _BWR and the transmit line out.
DMA_OUTPUTS = DMA_LINE | BWR_LINE | TRANSMIT_LINE
;; P2DATA for a DMA read: _DMA low, _BWR and the transmit line high; lines 1 and 3, inputs, are written high too.
DMA_READ_LINES = $1E
;; P2DATA for a DMA write: as DMA_READ_LINES with _BWR low.
DMA_WRITE_LINES = DMA_READ_LINES & ~BWR_LINE

; The PCB, the processor control block, in the Z80's RAM (ADAMTRM 3.8; its EOS listing's P_ names).
;; Where the PCB is until the Z80 moves it (INIT_PCB_ADDR).
INIT_PCB_ADDR = $FEC0
;; The PCB's command, and its status when DONE is set (P_COM_STAT).
P_COM_STAT = 0
;; PCB_SNA's new address, low byte first (P_REL_ADDR).
P_REL_ADDR = 1
;; How many DCBs follow the PCB (P_NUM_DCBS).
P_NUM_DCBS = 3
;; The PCB's bytes: where the first DCB starts (P_SIZE).
P_SIZE = 4

; The PCB's commands (ADAMTRM's EOS listing); each is answered with DONE set in it (PCB_SYNC1_ACK and the others).
;; The first step of synchronizing.
PCB_SYNC1 = 1
;; The second step.
PCB_SYNC2 = 2
;; Set a new PCB address (P_REL_ADDR).
PCB_SNA = 3
;; Reset all nodes.
PCB_RESET = 4
;; Wait: stop looking at the DCBs until the next command.
PCB_WAIT = 5

; A DCB, a device communication block (ADAMTRM 3.8): its fields' offsets. Words are low byte first.
;; The command, and the status when DONE is set.
DCB_CMD_STAT = 0
;; The buffer's address.
DCB_BA_LO = 1
;; The buffer's length.
DCB_BUF_LEN_LO = 3
;; The block's number, four bytes, followed by DCB_DEV_NUM: a block device's request.
DCB_SEC_NUM_0 = 5
;; The device's drive or unit, sent after the block's number.
DCB_DEV_NUM = 9
;; The tries a failed command has: each error SET_DCB_STATUS sets counts it down, and the error is set when it
;; reaches 0 (so 0 and 1 both set the first error); $FFFF tries until it works.
DCB_RETRY_LO = 14
;; The device's ADAMnet address.
DCB_ADD_CODE = 16
;; The device's longest message, the first of the status's four bytes, which GET_STATUS puts here.
DCB_MAXL_LO = 17
;; The device's type, the status's third byte: with BLOCK_MODE (bit 0) set, a block device.
DCB_DEV_TYPE = 19
;; The status's fourth byte.
DCB_NODE_TYPE = 20
;; A DCB's bytes.
DCB_SIZE = 21

; The DCBs' commands (ADAMTRM's EOS listing, which gives DCB_RD as 6; EOS's own calls, and this firmware, use 4).
;; The bits of a DCB's command that the firmware looks at.
COMMAND_BITS = $0F
;; Ask the device's status.
DCB_STATUS = 1
;; Reset the device.
DCB_RESET = 2
;; Write the buffer to the device.
DCB_WR = 3
;; Read from the device into the buffer.
DCB_RD = 4
;; Set in a PCB's or DCB's command when it is done: the PCB's is its answer, a DCB's DONE alone means all right, and
;; DONE also is NET_RESULT's all right (the EOS listing's CMND_FIN_STATUS names the all-right status).
DONE = $80

; A DCB's other statuses, the firmware's own.
;; A block device's DCB_BUF_LEN_LO isn't its DCB_MAXL_LO.
LENGTH_MISMATCH = $E0
;; A character device's DCB_BUF_LEN_LO is more than its DCB_MAXL_LO: DCB_MAXL_LO minus DCB_BUF_LEN_LO is negative as
;; a signed word, so lengths whose difference doesn't fit a signed word compare wrongly.
BUFFER_TOO_LONG = $E1
;; The command isn't one the firmware knows.
BAD_COMMAND = $E2

; ADAMnet's messages (ADAMTRM 3.3): the type in the high nibble, the device's address in the low.
;; The highest device address (ADAMTRM's MAX_DEV_ADDR).
MAX_DEV_ADDR = 15
;; The bits of a message's first byte that hold the address.
ADDRESS_BITS = $0F
;; The bits that hold the type.
TYPE_BITS = $F0
;; The command that resets a device.
COMMAND_RESET = $00
;; The command that asks for a device's status.
COMMAND_STATUS = $10
;; The command that acknowledges a message.
COMMAND_ACK = $20
;; The command that clears a device to send (ADAMTRM's CLR).
COMMAND_CLR = $30
;; The command that asks whether a device has a message to send.
COMMAND_RECEIVE = $40
;; The command that sends a device data.
COMMAND_SEND = $60
;; The command that refuses a message.
COMMAND_NACK = $70
;; Type 13, which ADAMTRM doesn't list: NET_SEND sends it first and wants an ACK before the data.
COMMAND_13 = $D0
;; The type of the response that gives a device's status.
STATUS_TYPE = 8
;; The type of the response that acknowledges a command.
ACK_TYPE = 9
;; The type of the response that sends the master data.
SEND_TYPE = 11
;; The type of the response that refuses a command.
NACK_TYPE = 12
;; The status's transmit code for a device that sends blocks (ADAMTRM 3.3i).
BLOCK_MODE = 1
;; The status message's bytes after its first, the four GET_STATUS puts in the DCB.
STATUS_LENGTH = 4
;; A block request's bytes: DCB_SEC_NUM_0's four and DCB_DEV_NUM.
BLOCK_NUMBER_LENGTH = 5
;; Set with the address in NET_DEVICE; NET_TRANSACTION uses only the address.
ADDRESS_FLAG = $80

; NET_REQUEST's values: the entries of NET_REQUESTS.
;; Nothing: NET_RESULT keeps its value, unless NET_TRANSACTION's restart set an error.
IDLE_REQUEST = 0
;; Reset the device (NET_RESET).
RESET_REQUEST = 1
;; Get the device's status into NET_BUFFER (NET_STATUS).
STATUS_REQUEST = 2
;; Get the device's message into NET_BUFFER (NET_RECEIVE).
RECEIVE_REQUEST = 3
;; Send the device NET_LENGTH bytes from NET_BUFFER (NET_SEND).
SEND_REQUEST = 4

; NET_RESULT's values besides DONE, the firmware's own; a DCB gets them as its status (SET_DCB_STATUS).
;; NET_RESULT at reset; never tested.
NO_RESULT = $FF
;; NET_SEND: the answer to COMMAND_13 came from another address.
READY_WRONG_DEVICE = $82
;; NET_SEND: the answer to the data came from another address.
SEND_WRONG_DEVICE = $84
;; NET_SEND: the answer to the data was neither ACK nor NACK.
SEND_BAD_ANSWER = $85
;; NET_SEND: COMMAND_13 was refused (NACK); the EOS listing's PR_NAK, for a busy printer.
READY_REFUSED = $86
;; NET_SEND: the answer to COMMAND_13 was neither ACK nor NACK.
READY_BAD_ANSWER = $87
;; NET_SEND: the data was refused (NACK).
SEND_REFUSED = $88
;; NET_RECEIVE: the answer to RECEIVE came from another address.
RECEIVE_WRONG_DEVICE = $8A
;; NET_RECEIVE: the answer to RECEIVE was neither ACK nor NACK.
RECEIVE_BAD_ANSWER = $8B
;; NET_RECEIVE: RECEIVE was refused (NACK): the device has nothing to send; the EOS listing's KBD_NAK, for no key
;; ready.
RECEIVE_REFUSED = $8C
;; NET_RECEIVE: the answer to CLR came from another address.
CLEAR_WRONG_DEVICE = $8E
;; NET_RECEIVE: the answer to CLR wasn't SEND.
CLEAR_BAD_ANSWER = $8F
;; A message's checksum didn't match; it was refused (NACK).
BAD_CHECKSUM = $90
;; NET_REQUEST was above SEND_REQUEST.
BAD_REQUEST = $92
;; NET_STATUS: the answer came from another address.
STATUS_WRONG_DEVICE = $94
;; NET_STATUS: the answer wasn't STATUS.
STATUS_BAD_ANSWER = $95
;; DROP_ECHO: the transmitter didn't take the byte.
ECHO_NOT_SENT = $96
;; DROP_ECHO: the byte sent didn't come back.
NO_ECHO = $97
;; The transmitter wasn't free to send a byte.
SEND_TIMEOUT = $98
;; Set only by code nothing reaches (SEND_BYTE_UNUSED, NET_SEND_DATA_UNUSED).
UNUSED_RESULT = $99
;; NET_READ_BYTE: a byte with an overrun or framing error.
RECEIVE_ERROR = $9A
;; NET_READ_BYTE: no byte came, no answer: ADAMTRM's EOS listing's TIMEOUT, for a device that timed out.
TIMEOUT = $9B
;; NET_TRANSACTION: a byte had come in by its last check, after the restart.
LINE_BUSY = $9C
;; NET_TRANSACTION: the transmitter was still busy.
TRANSMITTER_BUSY = $9D
;; NET_TRANSACTION: an overrun or framing error by its last check.
LINE_ERROR = $9E

; Waits, as passes of a loop.
;; WAIT_PCB_COMMAND's pause before each read and NEXT_DCB's before each DCB: 6 cycles a pass.
DCB_PAUSE = $0053
;; SYNC's pause before each read of the PCB: 6 cycles a pass.
SYNC_PAUSE = $067C
;; NET_TRANSACTION's pause with the serial interface off: 5 cycles a pass.
RESTART_PAUSE = $14
;; NET_PAUSE's passes, 6 cycles each.
NET_PAUSE_PASSES = $0021
;; How long NET_READ_BYTE waits for a byte: READ_TRIES - 1 polls of 15 cycles; the last pass only runs out.
READ_TRIES = $0021
;; How long SEND_BYTE and NET_SEND_DATA wait for the transmitter: SEND_TRIES - 1 polls of 14 cycles; the last pass
;; only runs out.
SEND_TRIES = $0660
;; How long DROP_ECHO waits, for each of its two steps: ECHO_TRIES - 1 polls, of 14 cycles for the first, 12 for the
;; second.
ECHO_TRIES = $0294

; The RAM (from $80).
;; The bytes left to receive (NET_RECEIVE_DATA), or the bytes sent so far (NET_SEND_DATA); high byte first.
NET_COUNT = $0080
;; Its low byte.
NET_COUNT_LOW = $0081
;; The checksum of the bytes so far: their exclusive OR (ADAMTRM figure 3-3).
NET_CHECKSUM = $0082
;; The stack pointer while DMA_READ and DMA_WRITE use S to clear two registers at once.
SAVED_STACK = $008E
;; NET_DEVICE's address.
NET_ADDRESS = $0091
;; The top of the stack.
STACK_TOP = $00B6
;; Where the PCB is in the Z80's RAM.
PCB_ADDRESS = $00B7
;; The DCBs MAIN_LOOP has left to look at.
DCBS_LEFT = $00B9
;; The next DCB MAIN_LOOP looks at.
DCB_ADDRESS = $00BA
;; A DCB's DCB_MAXL_LO.
MAX_LENGTH = $00C6
;; A DCB's DCB_BUF_LEN_LO.
BUFFER_LENGTH = $00C8
;; The transaction's device: its address and ADDRESS_FLAG.
NET_DEVICE = $00F9
;; Where in the Z80's RAM the transaction's data goes or comes from.
NET_BUFFER = $00FA
;; The data's length, high byte first: NET_SEND's to send; after NET_RECEIVE, the message's.
NET_LENGTH = $00FC
;; Its low byte.
NET_LENGTH_LOW = $00FD
;; What NET_TRANSACTION does.
NET_REQUEST = $00FE
;; How the last transaction went: DONE or an error.
NET_RESULT = $00FF

.org $F800

;; Reads a byte of the Z80's RAM by DMA: puts the address on ports 1 and 4 and DMA_READ_LINES on port 2, makes those
;; ports outputs, and, after a read of P3DATA that opens its latch, writes P3DATA, whose output strobe has the MIOC
;; read the byte into port 3's latch; then gives the lines back (ports 1, 3 and 4 in, port 2's transmit line only
;; out) and reads the latch. It uses S to clear P3DDR and P4DDR in one store, so the stack can't be used in the
;; middle.
;; In: X = the address
;; Out: A = the byte
;; Keeps: B, X
DMA_READ:
    PSHX
    PSHB
    LDAA #OSS | LATCH_ENABLE
    STAA P3CSR
    PSHX
    LDAA #DMA_READ_LINES
    STAA P2DATA
    PULA
    STAA P1DATA
    PULA
    STAA P4DATA
    LDD #(DMA_OUTPUTS << 8) | $FF            ; P2DDR, and $FF for ports 1 and 4
    LDX #TRANSMIT_LINE                       ; P1DDR all in, P2DDR the transmit line out
    STS >SAVED_STACK
    LDS #0                                   ; P3DDR and P4DDR all in, through STS
    STAA P2DDR
    STAB P4DDR
    STAB P1DDR
    LDAA P3DATA
    STAB P3DATA
    STS P3DDR
    STX P1DDR
    LDAA P3DATA
    LDS >SAVED_STACK
    PULB
    PULX
    RTS

;; Writes a byte to the Z80's RAM by DMA, as DMA_READ reads one, with DMA_WRITE_LINES and port 3 an output; P3CSR is
;; cleared, so the output strobe comes from a read of P3DATA.
;; In: A = the byte, X = the address
;; Keeps: A, B, X
DMA_WRITE:
    PSHX
    PSHA
    PSHB
    CLR P3CSR
    STAA P3DATA
    PSHX
    PULA
    STAA P1DATA
    PULA
    STAA P4DATA
    LDAA #DMA_WRITE_LINES
    STAA P2DATA
    LDD #(DMA_OUTPUTS << 8) | $FF            ; P2DDR, and $FF for ports 1, 3 and 4
    LDX #TRANSMIT_LINE                       ; P1DDR all in, P2DDR the transmit line out
    STS SAVED_STACK
    LDS #0                                   ; P3DDR and P4DDR all in, through STS
    STAA P2DDR
    STAB P3DDR
    STAB P4DDR
    STAB P1DDR
    LDAA P3DATA
    STS P3DDR
    STX P1DDR
    LDS SAVED_STACK
    PULB
    PULA
    PULX
    RTS

;; Sets DONE in the byte of the Z80's RAM at X: the answer to a PCB command.
;; In: X = the address
;; Out: A = the byte, with DONE
;; Keeps: B, X
MARK_DONE:
    JSR DMA_READ
    ORAA #DONE
    JSR DMA_WRITE
    RTS

;; Reads the PCB's command.
;; Out: A = the command, X = PCB_ADDRESS
;; Keeps: B
READ_PCB_COMMAND:
    LDX PCB_ADDRESS
    JSR DMA_READ
    RTS

;; Waits for a PCB command without DONE, reading it after each DCB_PAUSE.
;; Out: A = the command, X = PCB_ADDRESS
;; Keeps: B
WAIT_PCB_COMMAND:
    LDX #DCB_PAUSE
WAIT_PCB_COMMAND_PAUSE:
    DEX
    BNE WAIT_PCB_COMMAND_PAUSE
    LDX PCB_ADDRESS
    JSR DMA_READ
    TSTA
    BMI WAIT_PCB_COMMAND
    RTS

;; Sets up: NET_REQUEST to IDLE_REQUEST, NET_RESULT to NO_RESULT, the PCB at INIT_PCB_ADDR, ports 1, 3 and 4 in and
;; port 2's transmit line out, the serial interface at E/16 (62.5K bits a second at 1 MHz, ADAMTRM 3.7) with its
;; transmitter and receiver on; then waits 65,536 passes of 6 cycles and synchronizes with the Z80 (SYNC).
INIT:
    CLR NET_REQUEST
    LDAA #NO_RESULT
    STAA >NET_RESULT
    LDX #INIT_PCB_ADDR
    STX PCB_ADDRESS
    LDAA #0
    STAA P1DDR
    LDAA #TRANSMIT_LINE
    STAA P2DDR
    LDAA #0
    STAA P3DDR
    STAA P4DDR
    LDAA #CC0
    STAA RMCR
    LDAA #RE | TE
    STAA TRCS
    LDX #0                                   ; 65,536 passes
INIT_PAUSE:
    DEX
    BNE INIT_PAUSE
    BSR SYNC
    RTS

;; The reset: sets up (INIT), then runs MAIN_LOOP for good.
RESET:
    LDS #STACK_TOP
    BSR INIT

;; Runs the PCB's command (RUN_PCB_COMMAND), then each of the P_NUM_DCBS DCBs after the PCB in turn (RUN_DCB), with a
;; DCB_PAUSE before each and after the last, and starts over.
MAIN_LOOP:
    BSR RUN_PCB_COMMAND
    LDX PCB_ADDRESS
    LDAB #P_NUM_DCBS
    ABX
    JSR DMA_READ
    STAA DCBS_LEFT
    LDX PCB_ADDRESS
    LDAB #P_SIZE
    ABX
    STX DCB_ADDRESS
NEXT_DCB:
    LDX #DCB_PAUSE
NEXT_DCB_PAUSE:
    DEX
    BNE NEXT_DCB_PAUSE
    TST DCBS_LEFT
    BEQ MAIN_LOOP
    LDX DCB_ADDRESS
    JSR RUN_DCB
    LDX DCB_ADDRESS
    LDAB #DCB_SIZE
    ABX
    STX DCB_ADDRESS
    DEC DCBS_LEFT
    BRA NEXT_DCB

;; Synchronizes with the Z80: waits for PCB_SYNC1 in the PCB and answers it (DONE), then waits for the Z80's next
;; command and answers it if it is PCB_SYNC2; another command starts SYNC over. Each read of the PCB comes after a
;; SYNC_PAUSE.
SYNC:
    LDX #SYNC_PAUSE
SYNC_PAUSE_1:
    DEX
    BNE SYNC_PAUSE_1
    BSR READ_PCB_COMMAND
    CMPA #PCB_SYNC1
    BNE SYNC
    LDX PCB_ADDRESS
    JSR MARK_DONE
SYNC_WAIT_2:
    LDX #SYNC_PAUSE
SYNC_PAUSE_2:
    DEX
    BNE SYNC_PAUSE_2
    JSR READ_PCB_COMMAND
    TSTA
    BMI SYNC_WAIT_2
    CMPA #PCB_SYNC2
    BNE SYNC
    LDX PCB_ADDRESS
    JSR MARK_DONE
    RTS

;; Runs the PCB's command, unless it is answered (DONE): PCB_SYNC1 synchronizes again (SYNC), PCB_SNA moves the PCB
;; (MOVE_PCB), PCB_RESET resets the nodes (RESET_NODES) and PCB_WAIT holds the DCBs (HOLD). Any other command,
;; PCB_SYNC2 alone too, is left as it is.
RUN_PCB_COMMAND:
    JSR READ_PCB_COMMAND
    TSTA
    BMI RUN_PCB_COMMAND_DONE
    CMPA #PCB_SYNC1
    BNE RUN_PCB_NOT_SYNC1
    BSR SYNC
    BRA RUN_PCB_COMMAND_DONE
RUN_PCB_NOT_SYNC1:
    CMPA #PCB_SNA
    BNE RUN_PCB_NOT_SNA
    BSR MOVE_PCB
    BRA RUN_PCB_COMMAND_DONE
RUN_PCB_NOT_SNA:
    CMPA #PCB_RESET
    BNE RUN_PCB_NOT_RESET
    BSR RESET_NODES
    BRA RUN_PCB_COMMAND_DONE
RUN_PCB_NOT_RESET:
    CMPA #PCB_WAIT
    BNE RUN_PCB_COMMAND_DONE
    BSR HOLD
RUN_PCB_COMMAND_DONE:
    RTS

;; Takes the PCB's new address from P_REL_ADDR, answers the command in the old PCB (DONE), and runs the new PCB's
;; command.
MOVE_PCB:
    LDX PCB_ADDRESS
    INX
    JSR READ_WORD
    LDX PCB_ADDRESS
    STD PCB_ADDRESS
    JSR MARK_DONE
    BSR RUN_PCB_COMMAND
    RTS

;; Resets every device, addresses 1 to MAX_DEV_ADDR (RESET_REQUEST), and answers the command (DONE).
RESET_NODES:
    LDAB #ADDRESS_FLAG
RESET_NODES_NEXT:
    LDAA #RESET_REQUEST
    STAA >NET_REQUEST
    INCB
    STAB >NET_DEVICE
    PSHB
    JSR NET_TRANSACTION
    PULB
    CMPB #ADDRESS_FLAG | MAX_DEV_ADDR
    BNE RESET_NODES_NEXT
    LDX PCB_ADDRESS
    JSR MARK_DONE
    RTS

;; Answers PCB_WAIT (DONE) and waits for the Z80's next command, then runs it; while it is PCB_WAIT again, without
;; DONE, the firmware keeps waiting without answering. The DCBs are left alone meanwhile.
HOLD:
    LDX PCB_ADDRESS
    JSR MARK_DONE
HOLD_NEXT:
    JSR WAIT_PCB_COMMAND
    CMPA #PCB_WAIT
    BEQ HOLD_NEXT
    BSR RUN_PCB_COMMAND
    RTS

;; Runs a DCB's command, unless it is done (DONE) or its low nibble (COMMAND_BITS) is 0 (idle): DCB_RESET resets the
;; device (RESET_DEVICE), DCB_STATUS gets its status (GET_STATUS); any other command goes by DCB_DEV_TYPE: to
;; RUN_BLOCK_COMMAND for a block device (BLOCK_MODE), else to RUN_CHARACTER_COMMAND. Only the low nibble counts: $13
;; runs as DCB_WR.
;; In: X = the DCB
RUN_DCB:
    PSHX
    JSR DMA_READ
    PULX
    TSTA
    BMI RUN_DCB_DONE
    ANDA #COMMAND_BITS
    BNE RUN_DCB_COMMAND
    BRA RUN_DCB_DONE
RUN_DCB_COMMAND:
    CMPA #DCB_RESET
    BNE RUN_DCB_NOT_RESET
    BSR RESET_DEVICE
    BRA RUN_DCB_DONE
RUN_DCB_NOT_RESET:
    CMPA #DCB_STATUS
    BNE RUN_DCB_DATA
    BSR GET_STATUS
    BRA RUN_DCB_DONE
RUN_DCB_DATA:
    PSHA
    PSHX
    LDAB #DCB_DEV_TYPE
    ABX
    JSR DMA_READ
    PULX
    TAB
    PULA
    BITB #BLOCK_MODE
    BEQ RUN_DCB_CHARACTERS
    BSR RUN_BLOCK_COMMAND
    BRA RUN_DCB_DONE
RUN_DCB_CHARACTERS:
    BSR RUN_CHARACTER_COMMAND
RUN_DCB_DONE:
    RTS

;; A block device's command: DCB_WR writes a block (WRITE_BLOCK), DCB_RD reads one (READ_BLOCK); any other ends with
;; BAD_COMMAND.
;; In: A = the command, X = the DCB
RUN_BLOCK_COMMAND:
    CMPA #DCB_WR
    BNE RUN_BLOCK_NOT_WRITE
    JSR WRITE_BLOCK
    BRA RUN_BLOCK_DONE
RUN_BLOCK_NOT_WRITE:
    CMPA #DCB_RD
    BEQ RUN_BLOCK_READ
    LDAA #BAD_COMMAND
    JSR DMA_WRITE
    BRA RUN_BLOCK_DONE
RUN_BLOCK_READ:
    BSR READ_BLOCK
RUN_BLOCK_DONE:
    RTS

;; A character device's command: DCB_RD reads (READ_CHARACTERS), DCB_WR writes (WRITE_CHARACTERS); any other ends
;; with BAD_COMMAND.
;; In: A = the command, X = the DCB
RUN_CHARACTER_COMMAND:
    CMPA #DCB_RD
    BNE RUN_CHARACTER_NOT_READ
    JSR READ_CHARACTERS
    BRA RUN_CHARACTER_DONE
RUN_CHARACTER_NOT_READ:
    CMPA #DCB_WR
    BEQ RUN_CHARACTER_WRITE
    LDAA #BAD_COMMAND
    JSR DMA_WRITE
    BRA RUN_CHARACTER_DONE
RUN_CHARACTER_WRITE:
    JSR WRITE_CHARACTERS
RUN_CHARACTER_DONE:
    RTS

;; Resets a DCB's device (RESET_REQUEST) and sets the DCB's status (FINISH_DCB).
;; In: X = the DCB
RESET_DEVICE:
    PSHX
    LDAB #DCB_ADD_CODE
    ABX
    JSR DMA_READ
    ORAA #ADDRESS_FLAG
    STAA >NET_DEVICE
    LDAA #RESET_REQUEST
    STAA >NET_REQUEST
    JSR NET_TRANSACTION
    PULX
    JSR FINISH_DCB
    RTS

;; Gets a DCB's device's status (STATUS_REQUEST) into the DCB from DCB_MAXL_LO, its four bytes giving DCB_MAXL_LO
;; (two bytes), DCB_DEV_TYPE and DCB_NODE_TYPE, and sets the DCB's status (FINISH_DCB).
;; In: X = the DCB
GET_STATUS:
    PSHX
    LDAB #DCB_ADD_CODE
    ABX
    JSR DMA_READ
    ORAA #ADDRESS_FLAG
    STAA >NET_DEVICE
    PULX
    PSHX
    LDAB #DCB_MAXL_LO
    ABX
    STX >NET_BUFFER
    LDD #STATUS_LENGTH
    STD >NET_LENGTH
    LDAA #STATUS_REQUEST
    STAA >NET_REQUEST
    JSR NET_TRANSACTION
    PULX
    JSR FINISH_DCB
    RTS

;; Reads a word of the Z80's RAM, low byte first.
;; In: X = the address
;; Out: A = the word's high byte, B = its low byte
;; Keeps: X
READ_WORD:
    PSHX
    JSR DMA_READ
    PSHA
    INX
    JSR DMA_READ
    PULB
    PULX
    RTS

;; Writes a word to the Z80's RAM, low byte first.
;; In: A = the word's high byte, B = its low byte, X = the address
;; Keeps: A, B, X
WRITE_WORD:
    PSHX
    PSHA
    PSHB
    PSHA
    TBA
    JSR DMA_WRITE
    INX
    PULA
    JSR DMA_WRITE
    PULB
    PULA
    PULX
    RTS

;; Reads a block: sends the device the block's number (DCB_SEC_NUM_0 and DCB_DEV_NUM, SEND_REQUEST), then, if
;; DCB_BUF_LEN_LO is DCB_MAXL_LO, receives its message into the buffer (RECEIVE_REQUEST); else the status is
;; LENGTH_MISMATCH. The DCB's status comes from the last step (FINISH_DCB or SET_DCB_STATUS).
;; In: X = the DCB
READ_BLOCK:
    PSHX
    LDAB #DCB_SEC_NUM_0
    ABX
    STX >NET_BUFFER
    LDD #BLOCK_NUMBER_LENGTH
    STD >NET_LENGTH
    LDAA #SEND_REQUEST
    STAA >NET_REQUEST
    PULX
    PSHX
    LDAB #DCB_ADD_CODE
    ABX
    JSR DMA_READ
    ORAA #ADDRESS_FLAG
    STAA >NET_DEVICE
    JSR NET_TRANSACTION
    LDAA >NET_RESULT
    CMPA #DONE
    BEQ READ_BLOCK_ASKED
    PULX
    PSHX
    JSR FINISH_DCB
    BRA READ_BLOCK_DONE
READ_BLOCK_ASKED:
    PULX
    PSHX
    LDAB #DCB_BA_LO
    ABX
    BSR READ_WORD
    STD >NET_BUFFER
    PULX
    PSHX
    LDAB #DCB_MAXL_LO
    ABX
    JSR READ_WORD
    STD MAX_LENGTH
    PULX
    PSHX
    LDAB #DCB_BUF_LEN_LO
    ABX
    JSR READ_WORD
    SUBD MAX_LENGTH
    BEQ READ_BLOCK_RECEIVE
    PULX
    PSHX
    LDAA #LENGTH_MISMATCH
    JSR SET_DCB_STATUS
    BRA READ_BLOCK_DONE
READ_BLOCK_RECEIVE:
    LDD MAX_LENGTH
    STD >NET_LENGTH
    LDAA #RECEIVE_REQUEST
    STAA >NET_REQUEST
    JSR NET_TRANSACTION
    PULX
    PSHX
    JSR FINISH_DCB
READ_BLOCK_DONE:
    PULX
    RTS

;; Writes a block: sends the device the block's number as READ_BLOCK does, then, if DCB_BUF_LEN_LO is DCB_MAXL_LO,
;; sends it the buffer, DCB_MAXL_LO bytes (SEND_REQUEST); else the status is LENGTH_MISMATCH.
;; In: X = the DCB
WRITE_BLOCK:
    PSHX
    LDAB #DCB_SEC_NUM_0
    ABX
    STX >NET_BUFFER
    LDD #BLOCK_NUMBER_LENGTH
    STD >NET_LENGTH
    LDAA #SEND_REQUEST
    STAA >NET_REQUEST
    PULX
    PSHX
    LDAB #DCB_ADD_CODE
    ABX
    JSR DMA_READ
    ORAA #ADDRESS_FLAG
    STAA >NET_DEVICE
    JSR NET_TRANSACTION
    LDAA >NET_RESULT
    CMPA #DONE
    BEQ WRITE_BLOCK_ASKED
    PULX
    PSHX
    JSR FINISH_DCB
    BRA WRITE_BLOCK_DONE
WRITE_BLOCK_ASKED:
    PULX
    PSHX
    LDAB #DCB_BA_LO
    ABX
    JSR READ_WORD
    STD >NET_BUFFER
    PULX
    PSHX
    LDAB #DCB_MAXL_LO
    ABX
    JSR READ_WORD
    STD MAX_LENGTH
    PULX
    PSHX
    LDAB #DCB_BUF_LEN_LO
    ABX
    JSR READ_WORD
    SUBD MAX_LENGTH
    BEQ WRITE_BLOCK_SEND
    PULX
    PSHX
    LDAA #LENGTH_MISMATCH
    JSR SET_DCB_STATUS
    BRA WRITE_BLOCK_DONE
WRITE_BLOCK_SEND:
    LDD MAX_LENGTH
    STD >NET_LENGTH
    LDAA #SEND_REQUEST
    STAA >NET_REQUEST
    JSR NET_TRANSACTION
    PULX
    PSHX
    JSR FINISH_DCB
WRITE_BLOCK_DONE:
    PULX
    RTS

;; Reads from a character device: unless DCB_BUF_LEN_LO is more than DCB_MAXL_LO (BUFFER_TOO_LONG, a signed compare),
;; receives the device's message into the buffer (RECEIVE_REQUEST) and, when that worked, puts its length in
;; DCB_BUF_LEN_LO. The message's length isn't checked against the buffer's. Then sets the DCB's status (FINISH_DCB).
;; In: X = the DCB
READ_CHARACTERS:
    PSHX
    LDAB #DCB_BA_LO
    ABX
    JSR READ_WORD
    STD >NET_BUFFER
    PULX
    PSHX
    LDAB #DCB_BUF_LEN_LO
    ABX
    JSR READ_WORD
    STD BUFFER_LENGTH
    PULX
    PSHX
    LDAB #DCB_MAXL_LO
    ABX
    JSR READ_WORD
    STD MAX_LENGTH
    SUBD BUFFER_LENGTH
    BPL READ_CHARACTERS_RECEIVE
    PULX
    PSHX
    LDAA #BUFFER_TOO_LONG
    JSR SET_DCB_STATUS
    BRA READ_CHARACTERS_DONE
READ_CHARACTERS_RECEIVE:
    LDD BUFFER_LENGTH
    STD >NET_LENGTH
    LDAA #RECEIVE_REQUEST
    STAA >NET_REQUEST
    PULX
    PSHX
    LDAB #DCB_ADD_CODE
    ABX
    JSR DMA_READ
    ORAA #ADDRESS_FLAG
    STAA >NET_DEVICE
    JSR NET_TRANSACTION
    LDAA >NET_RESULT
    CMPA #DONE
    BNE READ_CHARACTERS_FINISH
    PULX
    PSHX
    LDD >NET_LENGTH
    PSHB
    LDAB #DCB_BUF_LEN_LO
    ABX
    PULB
    JSR WRITE_WORD
READ_CHARACTERS_FINISH:
    PULX
    PSHX
    JSR FINISH_DCB
READ_CHARACTERS_DONE:
    PULX
    RTS

;; Writes to a character device: unless DCB_BUF_LEN_LO is more than DCB_MAXL_LO (BUFFER_TOO_LONG, a signed compare),
;; sends it DCB_BUF_LEN_LO bytes of the buffer (SEND_REQUEST), then sets the DCB's status (FINISH_DCB).
;; In: X = the DCB
WRITE_CHARACTERS:
    PSHX
    LDAB #DCB_BA_LO
    ABX
    JSR READ_WORD
    STD >NET_BUFFER
    PULX
    PSHX
    LDAB #DCB_BUF_LEN_LO
    ABX
    JSR READ_WORD
    STD BUFFER_LENGTH
    PULX
    PSHX
    LDAB #DCB_MAXL_LO
    ABX
    JSR READ_WORD
    STD MAX_LENGTH
    SUBD BUFFER_LENGTH
    BPL WRITE_CHARACTERS_SEND
    PULX
    PSHX
    LDAA #BUFFER_TOO_LONG
    JSR SET_DCB_STATUS
    BRA WRITE_CHARACTERS_DONE
WRITE_CHARACTERS_SEND:
    LDD BUFFER_LENGTH
    STD >NET_LENGTH
    LDAA #SEND_REQUEST
    STAA >NET_REQUEST
    PULX
    PSHX
    LDAB #DCB_ADD_CODE
    ABX
    JSR DMA_READ
    ORAA #ADDRESS_FLAG
    STAA >NET_DEVICE
    JSR NET_TRANSACTION
    PULX
    PSHX
    JSR FINISH_DCB
WRITE_CHARACTERS_DONE:
    PULX
    RTS

;; Sets a DCB's status from NET_RESULT (SET_DCB_STATUS).
;; In: X = the DCB
;; Keeps: A, X
FINISH_DCB:
    PSHA
    LDAA >NET_RESULT
    BSR SET_DCB_STATUS
    PULA
    RTS

;; Sets a DCB's status, which ends its command. DONE is set at once; an error only when DCB_RETRY_LO runs out: with
;; DCB_RETRY_LO 0 it is set at once, with $FFFF never, and else DCB_RETRY_LO is counted down and the status set when
;; it reaches 0. A DCB left as it was is run again the next time MAIN_LOOP gets to it.
;; In: A = the status, X = the DCB
;; Keeps: A, X
SET_DCB_STATUS:
    CMPA #DONE
    BEQ SET_DCB_STATUS_WRITE
    PSHX
    PSHA
    LDAB #DCB_RETRY_LO
    ABX
    JSR READ_WORD
    SUBD #0                                  ; tests D
    BNE SET_DCB_STATUS_RETRY
    PULA
    PULX
    BRA SET_DCB_STATUS_WRITE
SET_DCB_STATUS_RETRY:
    ADDD #1                                  ; $FFFF?
    BNE SET_DCB_STATUS_COUNT
    PULA
    PULX
    BRA SET_DCB_STATUS_DONE
SET_DCB_STATUS_COUNT:
    SUBD #2                                  ; one less
    JSR WRITE_WORD
    SUBD #0                                  ; tests D
    PULA
    PULX
    BNE SET_DCB_STATUS_DONE
SET_DCB_STATUS_WRITE:
    JSR DMA_WRITE
SET_DCB_STATUS_DONE:
    RTS

;; The interrupts, none of which the master uses.
IGNORE_INTERRUPT:
    RTI

;; Runs NET_REQUEST with NET_DEVICE. First it restarts the serial interface: reads its status and data to clear them,
;; turns both halves off for a RESTART_PAUSE and on again, clears them again, pauses (NET_PAUSE) and reads them twice
;; more. By the last read of the status, NET_RESULT is TRANSMITTER_BUSY if the transmitter isn't empty, LINE_BUSY if
;; a byte has come in, LINE_ERROR after an overrun or framing error. Else it runs the request from NET_REQUESTS, or
;; sets BAD_REQUEST.
;; Out: NET_RESULT = DONE or an error (as it was for IDLE_REQUEST), NET_ADDRESS = NET_DEVICE's address when the
;; restart's checks pass
NET_TRANSACTION:
    LDAA TRCS
    LDAA RX
    LDAA #0
    STAA TRCS
    LDAA #RESTART_PAUSE
NET_TRANSACTION_PAUSE:
    DECA
    BNE NET_TRANSACTION_PAUSE
    LDAA #RE | TE
    STAA TRCS
    LDAA TRCS
    LDAA RX
    JSR NET_PAUSE
    LDAA TRCS
    LDAB RX
    LDAA TRCS
    LDAB RX
    BITA #TDRE
    BNE NET_TRANSACTION_SENT
    LDAA #TRANSMITTER_BUSY
    STAA NET_RESULT
    RTS
NET_TRANSACTION_SENT:
    BITA #RDRF
    BEQ NET_TRANSACTION_QUIET
    LDAA #LINE_BUSY
    STAA NET_RESULT
    RTS
NET_TRANSACTION_QUIET:
    BITA #ORFE
    BEQ NET_TRANSACTION_READY
    LDAA #LINE_ERROR
    STAA NET_RESULT
    RTS
NET_TRANSACTION_READY:
    LDAB NET_DEVICE
    ANDB #ADDRESS_BITS
    STAB NET_ADDRESS
    LDAB NET_REQUEST
    CMPB #SEND_REQUEST
    BHI NET_BAD_REQUEST
    ASLB
    LDX #NET_REQUESTS
    ABX
    LDX 0,X
    JMP 0,X
NET_BAD_REQUEST:
    LDAB #BAD_REQUEST
    STAB NET_RESULT
    BRA NET_TRANSACTION_DONE

;; NET_TRANSACTION's entries, by NET_REQUEST.
NET_REQUESTS:
    .dbyt NET_IDLE_REQUEST, NET_RESET_REQUEST, NET_STATUS_REQUEST, NET_RECEIVE_REQUEST, NET_SEND_REQUEST
NET_IDLE_REQUEST:
    NOP
    BRA NET_TRANSACTION_DONE
NET_RESET_REQUEST:
    JSR NET_RESET
    BRA NET_TRANSACTION_DONE
NET_STATUS_REQUEST:
    JSR NET_STATUS
    BRA NET_TRANSACTION_DONE
NET_RECEIVE_REQUEST:
    JSR NET_RECEIVE
    BRA NET_TRANSACTION_DONE
NET_SEND_REQUEST:
    JSR NET_SEND
    BRA NET_TRANSACTION_DONE
NET_TRANSACTION_DONE:
    RTS

;; Sends the device COMMAND_RESET, takes back its echo (DROP_ECHO), pauses (NET_PAUSE) and sets NET_RESULT to DONE;
;; there is no answer. An error leaves NET_RESULT as SEND_BYTE or DROP_ECHO set it.
NET_RESET:
    LDAA #COMMAND_RESET
    ORAA NET_ADDRESS
    JSR SEND_BYTE
    BCC NET_RESET_DONE
    JSR DROP_ECHO
    BCC NET_RESET_DONE
    JSR NET_PAUSE
    LDAA #DONE
    STAA NET_RESULT
NET_RESET_DONE:
    RTS

;; Asks the device's status (COMMAND_STATUS) and receives the STATUS answer's STATUS_LENGTH bytes into NET_BUFFER
;; (NET_RECEIVE_DATA). The answer must come from the device (STATUS_WRONG_DEVICE) and be STATUS (STATUS_BAD_ANSWER).
NET_STATUS:
    LDAA #COMMAND_STATUS
    ORAA NET_ADDRESS
    JSR SEND_BYTE
    BCC NET_STATUS_FAILED
    JSR DROP_ECHO
    BCC NET_STATUS_FAILED
    JSR NET_READ_BYTE
    BCC NET_STATUS_FAILED
    JSR IS_FROM_DEVICE
    BCS NET_STATUS_ANSWERED
    LDAB #STATUS_WRONG_DEVICE
    STAB NET_RESULT
    BRA NET_STATUS_FAILED
NET_STATUS_ANSWERED:
    JSR MESSAGE_TYPE
    BRA NET_STATUS_CHECK
NET_STATUS_FAILED:
    JMP NET_FINISH
NET_STATUS_CHECK:
    CMPA #STATUS_TYPE
    BEQ NET_STATUS_RECEIVE
    LDAB #STATUS_BAD_ANSWER
    STAB NET_RESULT
    JMP NET_FINISH
NET_STATUS_RECEIVE:
    LDX #STATUS_LENGTH
    STX NET_COUNT
    JMP NET_RECEIVE_DATA

;; Receives the device's message: asks whether it has one (COMMAND_RECEIVE), which it must ACK (RECEIVE_WRONG_DEVICE,
;; RECEIVE_REFUSED for a NACK, RECEIVE_BAD_ANSWER), then clears it to send (COMMAND_CLR), and it must answer SEND
;; (CLEAR_WRONG_DEVICE, CLEAR_BAD_ANSWER), followed by the length, high byte first, into NET_LENGTH, and the bytes
;; into NET_BUFFER (NET_RECEIVE_DATA). The length isn't checked: the device's message is taken whatever its length.
NET_RECEIVE:
    LDAA #COMMAND_RECEIVE
    ORAA NET_ADDRESS
    JSR SEND_BYTE
    BCC NET_RECEIVE_FAILED
    JSR DROP_ECHO
    BCC NET_RECEIVE_FAILED
    JSR NET_READ_BYTE
    BCC NET_RECEIVE_FAILED
    JSR IS_FROM_DEVICE
    BCS NET_RECEIVE_ANSWERED
    LDAB #RECEIVE_WRONG_DEVICE
    STAB NET_RESULT
    BRA NET_RECEIVE_FAILED
NET_RECEIVE_ANSWERED:
    JSR MESSAGE_TYPE
    BRA NET_RECEIVE_CHECK
NET_RECEIVE_FAILED:
    JMP NET_FINISH
NET_RECEIVE_CHECK:
    CMPA #ACK_TYPE
    BEQ NET_RECEIVE_CLEAR
    CMPA #NACK_TYPE
    BEQ NET_RECEIVE_REFUSED
    LDAB #RECEIVE_BAD_ANSWER
    STAB NET_RESULT
    JMP NET_FINISH
NET_RECEIVE_REFUSED:
    LDAB #RECEIVE_REFUSED
    STAB NET_RESULT
    JMP NET_FINISH
NET_RECEIVE_CLEAR:
    LDAA #COMMAND_CLR
    ORAA NET_ADDRESS
    JSR SEND_BYTE
    BCC NET_RECEIVE_CLEAR_FAILED
    JSR DROP_ECHO
    BCC NET_RECEIVE_CLEAR_FAILED
    JSR NET_READ_BYTE
    BCC NET_RECEIVE_CLEAR_FAILED
    JSR IS_FROM_DEVICE
    BCS NET_RECEIVE_CLEAR_ANSWERED
    LDAB #CLEAR_WRONG_DEVICE
    STAB NET_RESULT
    BRA NET_RECEIVE_CLEAR_FAILED
NET_RECEIVE_CLEAR_ANSWERED:
    JSR MESSAGE_TYPE
    BRA NET_RECEIVE_CLEAR_CHECK
NET_RECEIVE_CLEAR_FAILED:
    JMP NET_FINISH
NET_RECEIVE_CLEAR_CHECK:
    CMPA #SEND_TYPE
    BEQ NET_RECEIVE_LENGTH
    LDAA #CLEAR_BAD_ANSWER
    STAA NET_RESULT
    JMP NET_FINISH
NET_RECEIVE_LENGTH:
    JSR NET_READ_BYTE
    BCS NET_RECEIVE_LENGTH_HIGH
    JMP NET_FINISH
NET_RECEIVE_LENGTH_HIGH:
    STAA NET_LENGTH
    STAA NET_COUNT
    JSR NET_READ_BYTE
    BCS NET_RECEIVE_LENGTH_LOW
    JMP NET_FINISH
NET_RECEIVE_LENGTH_LOW:
    STAA NET_LENGTH_LOW
    STAA NET_COUNT_LOW

;; Receives NET_COUNT bytes, each written to NET_BUFFER onwards as it comes, and the checksum after them; a NET_COUNT
;; of 0 is taken as 65,536. Then answers: with a checksum that matches, ACK and DONE; else NACK and BAD_CHECKSUM. The
;; bytes are in the Z80's RAM either way.
NET_RECEIVE_DATA:
    CLR NET_CHECKSUM
NET_RECEIVE_DATA_NEXT:
    JSR NET_READ_BYTE
    BCC NET_FINISH

    ; Write it to NET_BUFFER (DMA_WRITE's steps).
    LDX NET_BUFFER
    PSHA
    CLR P3CSR
    STAA P3DATA
    PSHX
    PULA
    STAA P1DATA
    PULA
    STAA P4DATA
    LDAA #DMA_WRITE_LINES
    STAA P2DATA
    LDD #(DMA_OUTPUTS << 8) | $FF            ; P2DDR, and $FF for ports 1, 3 and 4
    LDX #TRANSMIT_LINE                       ; P1DDR all in, P2DDR the transmit line out
    STS >SAVED_STACK
    LDS #0                                   ; P3DDR and P4DDR all in, through STS
    STAA P2DDR
    STAB P3DDR
    STAB P4DDR
    STAB P1DDR
    LDAA P3DATA
    STS P3DDR
    STX P1DDR
    LDS >SAVED_STACK

    ; Add it to the checksum and count it.
    PULA
    EORA NET_CHECKSUM
    STAA NET_CHECKSUM
    LDX NET_BUFFER
    INX
    STX NET_BUFFER
    LDX NET_COUNT
    DEX
    STX NET_COUNT
    BNE NET_RECEIVE_DATA_NEXT

    ; Check the checksum and answer.
    JSR NET_READ_BYTE
    BCC NET_FINISH
    CMPA NET_CHECKSUM
    BEQ NET_RECEIVE_DATA_GOOD
    LDAB #BAD_CHECKSUM
    STAB NET_RESULT
    JSR NET_PAUSE
    LDAA #COMMAND_NACK
    ORAA NET_ADDRESS
    JSR SEND_BYTE
    BCC NET_FINISH
    JSR DROP_ECHO
    BRA NET_FINISH
NET_RECEIVE_DATA_GOOD:
    LDAB #DONE
    STAB NET_RESULT
    JSR NET_PAUSE
    LDAA #COMMAND_ACK
    ORAA >NET_ADDRESS
    JSR SEND_BYTE
    BCC NET_FINISH
    JSR DROP_ECHO
    BRA NET_FINISH

;; Pauses (NET_PAUSE) and returns.
NET_FINISH:
    JSR NET_PAUSE
    RTS

;; Waits NET_PAUSE_PASSES passes of 6 cycles.
;; Out: X = 0
;; Keeps: A, B
NET_PAUSE:
    LDX #NET_PAUSE_PASSES
NET_PAUSE_NEXT:
    DEX
    BNE NET_PAUSE_NEXT
    RTS

;; Sends the device NET_LENGTH bytes from NET_BUFFER. First COMMAND_13, which it must ACK (READY_WRONG_DEVICE,
;; READY_REFUSED for a NACK, READY_BAD_ANSWER); then COMMAND_SEND, the length, high byte first, the bytes and their
;; checksum; the answer must come from the device (SEND_WRONG_DEVICE) and be ACK, which sets DONE (SEND_REFUSED for a
;; NACK, SEND_BAD_ANSWER). Only COMMAND_13's echo and the checksum's are taken back (DROP_ECHO).
NET_SEND:
    LDAA #COMMAND_13
    ORAA NET_ADDRESS
    JSR SEND_BYTE
    BCC NET_SEND_FAILED
    JSR DROP_ECHO
    BCC NET_SEND_FAILED
    JSR NET_READ_BYTE
    BCC NET_SEND_FAILED
    JSR IS_FROM_DEVICE
    BCS NET_SEND_ANSWERED
    LDAB #READY_WRONG_DEVICE
    STAB NET_RESULT
    BRA NET_SEND_FAILED
NET_SEND_ANSWERED:
    JSR MESSAGE_TYPE
    BRA NET_SEND_CHECK
NET_SEND_FAILED:
    JMP NET_SEND_DONE
NET_SEND_CHECK:
    CMPA #ACK_TYPE
    BEQ NET_SEND_HEADER
    CMPA #NACK_TYPE
    BNE NET_SEND_NOT_NACK
    JMP NET_SEND_NOT_READY
NET_SEND_NOT_NACK:
    JMP NET_SEND_BAD_READY
NET_SEND_HEADER:
    LDAA #COMMAND_SEND
    ORAA NET_ADDRESS
    JSR SEND_BYTE
    BCC NET_SEND_HEADER_FAILED
    LDAA NET_LENGTH
    JSR SEND_BYTE
    BCC NET_SEND_HEADER_FAILED
    LDAA NET_LENGTH_LOW
    JSR SEND_BYTE
    BCS NET_SEND_DATA
NET_SEND_HEADER_FAILED:
    JMP NET_SEND_FAILED_2

;; Sends the bytes, each read from NET_BUFFER onwards as it goes, until NET_COUNT reaches NET_LENGTH; a NET_LENGTH of
;; 0 sends 65,536. A byte the transmitter isn't free for in SEND_TRIES - 1 polls ends with SEND_TIMEOUT, but leaves
;; the byte on the stack, so NET_SEND's return goes astray.
NET_SEND_DATA:
    LDX #0
    STX NET_COUNT
    CLR NET_CHECKSUM
NET_SEND_DATA_NEXT:

    ; Read the byte at NET_BUFFER (DMA_READ's steps).
    LDX NET_BUFFER
    LDAA #OSS | LATCH_ENABLE
    STAA P3CSR
    PSHX
    LDAA #DMA_READ_LINES
    STAA P2DATA
    PULA
    STAA P1DATA
    PULA
    STAA P4DATA
    LDD #(DMA_OUTPUTS << 8) | $FF            ; P2DDR, and $FF for ports 1 and 4
    LDX #TRANSMIT_LINE                       ; P1DDR all in, P2DDR the transmit line out
    STS >SAVED_STACK
    LDS #0                                   ; P3DDR and P4DDR all in, through STS
    STAA P2DDR
    STAB P4DDR
    STAB P1DDR
    LDAA P3DATA
    STAB P3DATA
    STS P3DDR
    STX P1DDR
    LDAA P3DATA
    LDS >SAVED_STACK
    LDX NET_BUFFER
    INX
    STX NET_BUFFER

    ; Send it (SEND_BYTE's steps), keeping it on the stack meanwhile.
    PSHA
    LDX #SEND_TRIES
NET_SEND_DATA_WAIT:
    DEX
    BEQ NET_SEND_DATA_TIMEOUT
    LDAB TRCS
    ANDB #TDRE
    BEQ NET_SEND_DATA_WAIT
    STAA TX
    SEC
    BRA NET_SEND_DATA_SENT
NET_SEND_DATA_TIMEOUT:
    LDAA #SEND_TIMEOUT
    STAA NET_RESULT
    CLC
    BRA NET_SEND_DATA_SENT

;; Not reached.
NET_SEND_DATA_UNUSED:
    LDAA #UNUSED_RESULT
    STAA NET_RESULT
    CLC
NET_SEND_DATA_SENT:
    BCC NET_SEND_FAILED_2
    PULA
    EORA NET_CHECKSUM
    STAA NET_CHECKSUM
    LDX NET_COUNT
    INX
    STX NET_COUNT
    CPX NET_LENGTH
    BNE NET_SEND_DATA_NEXT
    LDAA NET_CHECKSUM
    JSR SEND_BYTE
    BCC NET_SEND_FAILED_2
    JSR DROP_ECHO
    BCC NET_SEND_FAILED_2
    JSR NET_READ_BYTE
    BCC NET_SEND_FAILED_2
    JSR IS_FROM_DEVICE
    BCS NET_SEND_ANSWERED_2
    LDAB #SEND_WRONG_DEVICE
    STAB NET_RESULT
    BRA NET_SEND_FAILED_2
NET_SEND_ANSWERED_2:
    JSR MESSAGE_TYPE
    BRA NET_SEND_RESULT
NET_SEND_FAILED_2:
    BRA NET_SEND_DONE
NET_SEND_RESULT:
    CMPA #ACK_TYPE
    BEQ NET_SEND_ACKNOWLEDGED
    CMPA #NACK_TYPE
    BEQ NET_SEND_REFUSED
    BRA NET_SEND_BAD_ANSWER
NET_SEND_ACKNOWLEDGED:
    LDAB #DONE
    STAB NET_RESULT
    BRA NET_SEND_DONE
NET_SEND_REFUSED:
    LDAB #SEND_REFUSED
    STAB NET_RESULT
    BRA NET_SEND_DONE
NET_SEND_BAD_ANSWER:
    LDAB #SEND_BAD_ANSWER
    STAB NET_RESULT
    BRA NET_SEND_DONE
NET_SEND_NOT_READY:
    LDAB #READY_REFUSED
    STAB NET_RESULT
    BRA NET_SEND_DONE
NET_SEND_BAD_READY:
    LDAB #READY_BAD_ANSWER
    STAB NET_RESULT
NET_SEND_DONE:
    RTS

;; Waits for a byte, READ_TRIES - 1 polls at most, from the network.
;; Out: carry = set and A = the byte; or carry = clear, with NET_RESULT = TIMEOUT, or RECEIVE_ERROR for a byte with
;; an overrun or framing error
NET_READ_BYTE:
    LDX #READ_TRIES
NET_READ_BYTE_WAIT:
    DEX
    BEQ NET_READ_BYTE_TIMEOUT
    LDAA TRCS
    BMI NET_READ_BYTE_READY
    BRA NET_READ_BYTE_WAIT
NET_READ_BYTE_READY:
    LDAB RX
    ANDA #ORFE
    BEQ NET_READ_BYTE_GOOD
    LDAB #RECEIVE_ERROR
    STAB NET_RESULT
    CLC
    RTS
NET_READ_BYTE_GOOD:
    TBA
    SEC
    RTS
NET_READ_BYTE_TIMEOUT:
    LDAB #TIMEOUT
    STAB NET_RESULT
    CLC
    RTS

;; Tells whether a message's first byte has the device's address (NET_ADDRESS).
;; In: A = the byte
;; Out: carry = set if it has
;; Keeps: A, B, X
IS_FROM_DEVICE:
    PSHA
    ANDA #ADDRESS_BITS
    CMPA NET_ADDRESS
    BNE IS_FROM_DEVICE_NOT
    SEC
    BRA IS_FROM_DEVICE_DONE
IS_FROM_DEVICE_NOT:
    CLC
IS_FROM_DEVICE_DONE:
    PULA
    RTS

;; Gives a message's type.
;; In: A = its first byte
;; Out: A = its type, 0 to 15
;; Keeps: B, X
MESSAGE_TYPE:
    ANDA #TYPE_BITS
    LSRA
    LSRA
    LSRA
    LSRA
    RTS

;; Sends a byte, waiting up to SEND_TRIES - 1 polls for the transmitter.
;; In: A = the byte
;; Out: carry = set if it was sent, clear with NET_RESULT = SEND_TIMEOUT
SEND_BYTE:
    LDX #SEND_TRIES
SEND_BYTE_WAIT:
    DEX
    BEQ SEND_BYTE_TIMEOUT
    LDAB TRCS
    ANDB #TDRE
    BEQ SEND_BYTE_WAIT
    STAA TX
    SEC
    RTS
SEND_BYTE_TIMEOUT:
    LDAA #SEND_TIMEOUT
    STAA NET_RESULT
    CLC
    RTS

;; Not reached.
SEND_BYTE_UNUSED:
    LDAA #UNUSED_RESULT
    STAA NET_RESULT
    CLC
    RTS

;; Takes back the byte just sent, which the master hears on the shared line: waits for the transmitter to take it
;; (ECHO_NOT_SENT), drops any byte received before, and waits for the echo (NO_ECHO), up to ECHO_TRIES - 1 polls for
;; each.
;; Out: carry = set if it came back, clear with NET_RESULT set
DROP_ECHO:
    LDX #ECHO_TRIES
DROP_ECHO_WAIT_SENT:
    DEX
    BEQ DROP_ECHO_NOT_SENT
    LDAB TRCS
    ANDB #TDRE
    BEQ DROP_ECHO_WAIT_SENT
    LDAB RX
    LDX #ECHO_TRIES
DROP_ECHO_WAIT_BYTE:
    DEX
    BEQ DROP_ECHO_NONE
    LDAB TRCS
    BPL DROP_ECHO_WAIT_BYTE
    LDAB RX
    SEC
    RTS
DROP_ECHO_NOT_SENT:
    LDAA #ECHO_NOT_SENT
    STAA NET_RESULT
    CLC
    RTS
DROP_ECHO_NONE:
    LDAA #NO_ECHO
    STAA NET_RESULT
    CLC
    RTS

    ; Not used.
    .res $FFF0 - *, $FF

;; The MC6801's interrupt vectors.
VECTORS:
    .dbyt IGNORE_INTERRUPT          ; the serial interface (IRQ2)
    .dbyt IGNORE_INTERRUPT          ; timer overflow
    .dbyt IGNORE_INTERRUPT          ; output compare
    .dbyt IGNORE_INTERRUPT          ; input capture
    .dbyt IGNORE_INTERRUPT          ; IRQ1
    .dbyt IGNORE_INTERRUPT          ; SWI
    .dbyt IGNORE_INTERRUPT          ; NMI
RESET_VECTOR:
    .dbyt RESET
