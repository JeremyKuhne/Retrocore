; retrocore: style=strict
;
; TI-99/4A RS232 Interface card ROM: the 4K device service routine of the PHP 1220 card
;
;; The ROM of TI's RS232 Interface card in the Peripheral Expansion System, $4000-$4FFF while the card is on. Its
;; devices are the serial ports RS232, RS232/1 and RS232/2 and the parallel port PIO, and on a second card, whose CRU
;; address is $1500 and not $1300, RS232/3, RS232/4 and PIO/2.
;;
;; The console's <SearchCards>, which GPL calls for TI BASIC, finds a device by its name in the header's list and calls
;; its routine with the card on. A routine that did the work returns past the word after the call, and one
;; that didn't, on the wrong card, returns to it. The device's operation is in the peripheral access block (PAB) in
;; VDP RAM:
;;
;; - +0: the operation: OPEN, CLOSE, READ, WRITE, RESTORE, LOAD or SAVE.
;; - +1: the error in the first three bits, and the file's type.
;; - +2: the buffer's address in VDP RAM.
;; - +4: the record's length, and +5: the number of bytes to write, or that were read.
;; - +6: for LOAD and SAVE, the number of bytes.
;; - +8: what TI BASIC adds to a character on its screen.
;; - +9: the name's length, and the name with its options, as in RS232.BA=9600.DA=8.
;;
;; The routines run in the interpreter's workspace, `GplWs`, with these registers:
;;
;; - R3: 0 for a serial port, and not 0 for the parallel one.
;; - R4: the workspace's address. The variables in the scratchpad are at offsets from it.
;; - R12: the CRU address of the card's parallel port, or of the serial port's TMS 9902.
;; - R15: the VDP's write address port.
;;
;; A routine that calls others keeps its return address in the scratchpad, at one of four levels.
;;
;; The names are our own, from what the code does and TI's specifications of the card's software (TIRS232, TIRS232D).
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to the ROM.

.cpu tms9900
.org $4000

;; A jump to the next instruction, which gives the VDP time between two accesses.
.macro nop
    jmp  *+2
.endmacro

;; The GPL interpreter's workspace.
GplWs = $83E0

;; The code for the processor's frequency in the console's ROM: $30 for 3.0 MHz and $28 for 2.5 MHz.
ConsoleFrequency = $000C

;; The parallel port's data.
ParallelPort = $5000

; The VDP's ports.
VdpReadData = $8800
VdpWriteData = $8C00
VdpWriteAddress = $8C02

;; From R15.
VDP_READ_DATA = VdpReadData - VdpWriteAddress

;; From R15.
VDP_WRITE_DATA = VdpWriteData - VdpWriteAddress

;; The bit of a VDP address that is to write.
VDP_WRITE = $4000

; The interrupts' input buffer, from R4, as the caller of an OPEN with <INPUT_BY_INTERRUPT> sets it up.

;; Its address in VDP RAM.
INPUT_BUFFER = $8300 - GplWs

;; Its last offset.
INPUT_LENGTH = $8302 - GplWs

;; The offset of the last byte that the caller took.
INPUT_TAKEN = $8303 - GplWs

;; The offset of the last byte that came in.
INPUT_LAST = $8304 - GplWs

; The PAB's first ten bytes, from R4.
PAB_OPERATION = $834A - GplWs
PAB_STATUS = $834B - GplWs
PAB_BUFFER = $834C - GplWs
PAB_RECORD_LENGTH = $834E - GplWs
PAB_COUNT = $834F - GplWs

;; LOAD's and SAVE's number of bytes.
PAB_SIZE = $8350 - GplWs
PAB_SCREEN_OFFSET = $8352 - GplWs
PAB_NAME_LENGTH = $8353 - GplWs

; What the search for the device left, from R4.

;; The length of the device's name, without the options.
DEVICE_LENGTH = $8354 - GplWs

;; The address after the device's name, in the PAB.
DEVICE_END = $8356 - GplWs

; The options, from R4: $FF for each one that the name has.

;; .EC: no echo, and no editing.
NO_ECHO = $8358 - GplWs

;; .CR: no carriage return and line feed.
NO_LINE_END = $8359 - GplWs

;; .LF: no line feed.
NO_LINE_FEED = $835A - GplWs

;; .CH: parity errors count.
CHECK_PARITY = $835B - GplWs

;; .NU: six nulls after a carriage return.
SEND_NULLS = $835C - GplWs

;; Not an option: an OPEN with <INPUT_BY_INTERRUPT>.
TAKE_INTERRUPTS = $835D - GplWs

; LOAD's and SAVE's variables, from R4.

;; The bytes after the block.
BYTES_LEFT = $835E - GplWs

;; The block's bytes, up to 256.
BLOCK_SIZE = $8360 - GplWs

; The return addresses, from R4: the device's own, then the four levels, the lowest last.
DEVICE_RETURN = $8364 - GplWs
RETURN_1 = $8366 - GplWs
RETURN_2 = $8368 - GplWs
RETURN_3 = $836A - GplWs
RETURN_4 = $836C - GplWs

; The serial port's setting, in the interrupt's workspace, from R4.

;; The TMS 9902's control register.
SERIAL_CONTROL = $83DA - GplWs

;; Its rate registers.
SERIAL_RATE = $83DE - GplWs

; The PAB's operations.
OPERATION_LOAD = 5

;; With an OPEN: the bytes come in by interrupts.
INPUT_BY_INTERRUPT = $80

; The errors in the PAB's status, in a word's first byte.
ERROR_BAD_ATTRIBUTE = 2 << 13
ERROR_ILLEGAL_OPERATION = 3 << 13
ERROR_NO_SPACE = 4 << 13
ERROR_DEVICE = 6 << 13

;; The status' bit of a file with records of variable length, in a word's first byte.
FILE_VARIABLE = $1000

; The card's CRU bits.

;; 1 for the parallel port to take data in.
PIO_INPUT = 1

;; The parallel port's handshake lines, out and in.
PIO_HANDSHAKE = 2
CARD_LIGHT = 7

; The CRU addresses of the card's two TMS 9902s, from the card's.
SERIAL_PORT_1 = $40
SERIAL_PORT_2 = $80

; The TMS 9902's CRU outputs, by the names of its data sheet, but for two that are instructions of other processors:
; LOAD_INTERVAL is its LDIR, and SERIAL_RESET its RESET.
LOAD_INTERVAL = 13
RTSON = 16
RIENB = 18
SERIAL_RESET = 31

; The TMS 9902's CRU inputs.
RCVERR = 9
RPER = 10
ROVER = 11
RFER = 12
RBINT = 16
RBRL = 21
XBRE = 22
DSR = 27
INT = 31

; The TMS 9902's control register: a stop bit, 7 or 8 bits, and odd parity.
STOP_1 = $80
PARITY_ODD = $30
BITS_7 = $02
BITS_8 = $03

; The control characters.
ACK = $06
LINE_FEED = $0A
CARRIAGE_RETURN = $0D

;; Control-R: shows the line again.
CONTROL_R = $12
NAK = $15
SYN = $16
DELETE = $7F

;; The CRU base of the outputs that choose a column of the console's keys.
KEY_SELECT = 18 * 2

;; From <KEY_SELECT>: the input of the row of the FCTN and 4 keys.
KEY_ROW = 7 - 18

;; A record's length when the OPEN has none.
DEFAULT_RECORD_LENGTH = 80

;; LOAD's tests of the port before it looks for CLEAR. It asks again after seven times as many.
LOAD_WAIT = $C01C

;; The header by which the console finds what is in the ROM: the mark $AA, the version, and the lists. An item of a list
;; has the next one's address, its routine's, and for a device its name after the name's length.
Header:
    .byte $AA, 1
    .dbyt 0                                 ; not used
    .dbyt PowerUpItem                       ; the routines at power-up
    .dbyt 0                                 ; programs: none
    .dbyt DeviceItems                       ; devices
    .dbyt 0                                 ; subprograms: none
    .dbyt InterruptItem                     ; interrupt routines
    .dbyt 0                                 ; not used

PowerUpItem:
    .dbyt 0, Interrupt::PowerUp, 0

;; The devices. A name's second form is on another item, and the names of a second card's ports are in both cards.
DeviceItems:
    .dbyt Rs232Slash1, Device::Port1
    .byte 5, "RS232"

Rs232Slash1:
    .dbyt Rs232Slash2, Device::Port1
    .byte 7, "RS232/1"

Rs232Slash2:
    .dbyt Pio, Device::Port2
    .byte 7, "RS232/2"

Pio:
    .dbyt PioSlash1, Device
    .byte 3, "PIO"

PioSlash1:
    .dbyt PioSlash2, Device
    .byte 5, "PIO/1"

PioSlash2:
    .dbyt Rs232Slash3, Device::SecondParallel
    .byte 5, "PIO/2"

Rs232Slash3:
    .dbyt Rs232Slash4, Device::Port3
    .byte 7, "RS232/3"

Rs232Slash4:
    .dbyt 0, Device::Port4
    .byte 7, "RS232/4"

InterruptItem:
    .dbyt 0, Interrupt, 0

;; The PAB's status bit for a file of INTERNAL data, as a word with the next byte, and the TMS 9902's control bit that
;; divides its clock by 4 and not 3, as a byte.
PabInternal:
    .byte $08

;; The two key columns of CLEAR: FCTN's, and 4's. The second is also <BITS_8>.
KeyColumns:
    .byte $00

Column3:
    .byte $03

Unused4075:
    .byte $03

;; The options of a name, by their first two letters, and their routines. LOAD and SAVE take the ones from
;; <TransferOptions>.
OpenOptions:
    .byte "EC"
    .dbyt Options
    .byte "CR"
    .dbyt Options::NoLineEnd
    .byte "LF"
    .dbyt Options::NoLineFeed
    .byte "NU"
    .dbyt Options::Nulls
    .byte "DA"
    .dbyt Options::DataBits

TransferOptions:
    .byte "BA"
    .dbyt Options::Rate
    .byte "PA"
    .dbyt Options::Parity
    .byte "TW"
    .dbyt Options::TwoStopBits
    .byte "CH"
    .dbyt Options::CheckParity
    .dbyt 0

;; The tables of rates for each frequency of the console's processor, as in <ConsoleFrequency>.
RateTables:
    .dbyt $28, Rates25
    .dbyt $30, Rates30
    .dbyt 0

;; The rates that .BA takes.
Rates:
    .dbyt 110, 300, 600, 1200, 2400, 4800, 9600, 0

;; The TMS 9902's rate register for each of <Rates> at 2.5 MHz, with the first bit for a clock divided by 4 and not 3.
Rates25:
    .dbyt $8563, $8482, $8209, $015B, $8082, $8041, $002B

;; The same at 3 MHz.
Rates30:
    .dbyt $85AA, $849C, $8271, $01A1, $809C, $804E, $8027

;; The card's interrupt routine: puts the byte that came in to a serial port in the input buffer. An interrupt with no
;; byte resets the card.
;;
;; In: R11 = the return address; R12 = the card's CRU address.
.proc Interrupt
    stwp R4
    sbo  CARD_LIGHT
    mov  R11, R5
    mov  R12, R6
    ai   R12, SERIAL_PORT_1
    tb   RBINT
    jeq  ByteIsIn
    tb   INT
    jeq  ResetCard
    ai   R12, SERIAL_PORT_2 - SERIAL_PORT_1
    tb   RBINT
    jeq  ByteIsIn
    tb   INT
    jne  Return

    ResetCard:
    mov  R6, R12

    ;; At power-up: resets the card's ports.
    ;;
    ;; In: R12 = the card's CRU address.
    PowerUp:
    mov  R12, R6
    sbo  CARD_LIGHT
    sbo  PIO_HANDSHAKE
    sbz  PIO_INPUT
    ai   R12, SERIAL_PORT_1
    sbo  SERIAL_RESET
    ai   R12, SERIAL_PORT_2 - SERIAL_PORT_1
    sbo  SERIAL_RESET
    mov  R6, R12
    sbz  CARD_LIGHT
    b    *R11

    ByteIsIn:
    bl   @TestInput::TestSerial
    jne  Return

    ; The next place, after the last the first
    movb @INPUT_LAST(R4), R1
    ab   @SetRate::FindRate+1, R1   ; $01
    cb   R1, @INPUT_LENGTH(R4)
    jle  TestTaken
    clr  R1

    TestTaken:
    cb   R1, @INPUT_TAKEN(R4)
    jeq  Overrun

    ; The byte, or $FF for one with an error
    stcr R7, 8
    tb   RCVERR
    jne  Store
    li   R7, $FF00
    jmp  Store

    Overrun:
    ; The buffer is full: $FE goes over the last byte
    li   R7, $FE00
    movb @INPUT_LAST(R4), R1

    Store:
    movb R1, @INPUT_LAST(R4)
    srl  R1, 8
    a    @INPUT_BUFFER(R4), R1
    andi R1, VDP_WRITE - 1
    bl   @SetPabAddress::AddWord
    .dbyt VDP_WRITE
    movb R7, @VDP_WRITE_DATA(R15)

    Return:
    sbo  RIENB                      ; which ends the port's interrupt, or lets the second port have them
    mov  R6, R12
    sbz  CARD_LIGHT
    b    *R5
.endproc

;; The devices' routines, by the names in <DeviceItems>. The console calls a name's routine on each card that has
;; it, and counts the calls, so a name of the second card's skips the first. The first entry is PIO and PIO/1.
;;
;; In: R1 = the calls so far, with this one; R12 = the card's CRU address.
.proc Device
    li   R6, 1
    jmp  Parallel

    ;; PIO/2.
    SecondParallel:
    li   R6, 2

    Parallel:
    seto R3
    clr  R2
    jmp  Start

    ;; RS232 and RS232/1.
    Port1:
    li   R6, 1
    jmp  FirstPort

    ;; RS232/2.
    Port2:
    li   R6, 1
    jmp  SecondPort

    ;; RS232/4.
    Port4:
    li   R6, 2
    jmp  SecondPort

    ;; RS232/3.
    Port3:
    li   R6, 2

    FirstPort:
    li   R2, SERIAL_PORT_1
    jmp  Serial

    SecondPort:
    li   R2, SERIAL_PORT_2

    Serial:
    clr  R3

    Start:
    stwp R4
    mov  R11, @DEVICE_RETURN(R4)

    ; The wrong card returns, for the search to go on
    c    R1, R6
    jeq  ClearVariables
    b    @LeaveCard

    ClearVariables:
    ; No options, and nothing left to load or save
    mov  R4, R6
    ai   R6, NO_ECHO
    li   R5, 6

    ClearNext:
    clr  *R6+
    dec  R5
    jne  ClearNext
    sbo  CARD_LIGHT

    ; The PAB's first ten bytes
    a    R2, R12
    bl   @SetPabAddress
    .dbyt 0
    li   R5, 10
    mov  R4, R6
    ai   R6, PAB_OPERATION

    CopyPab:
    movb @VDP_READ_DATA(R15), *R6+
    dec  R5
    jne  CopyPab

    ; No error yet
    szcb @SetRate::RateFound+1, @PAB_STATUS(R4); $E0

    ; An OPEN for input by interrupts is an OPEN
    cb   @Rates+13, @PAB_OPERATION(R4); $80
    jne  TestOperation
    socb @Interrupt::TestTaken+14, @TAKE_INTERRUPTS(R4); $FF
    szcb @Rates+13, @PAB_OPERATION(R4); $80

    TestOperation:
    cb   @PAB_OPERATION(R4), @ClearVariables+9; $06
    jle  Operate
    b    @IllegalOperation

    Operate:
    bl   @GetOptions
    movb @PAB_OPERATION(R4), R5
    srl  R5, 8
    sla  R5, 1
    mov  @Operations(R5), R5
    b    *R5
.endproc

;; <Device>'s routines for the PAB's operations.
Operations:
    .dbyt Open                              ; OPEN
    .dbyt Done                              ; CLOSE, which does nothing
    .dbyt Read                              ; READ
    .dbyt Write                             ; WRITE
    .dbyt IllegalOperation                  ; RESTORE, which it can't do
    .dbyt Load                              ; LOAD
    .dbyt Save                              ; SAVE

;; OPEN: gives the PAB a record's length when it has none, and refuses a file of RELATIVE records. <GetOptions> has set
;; the port up.
.proc Open
    ; A length of 0 becomes 80
    movb @PAB_RECORD_LENGTH(R4), R2
    jne  TestType
    bl   @SetPabAddress
    .dbyt VDP_WRITE + 4
    li   R2, DEFAULT_RECORD_LENGTH << 8
    movb R2, @PAB_RECORD_LENGTH(R4)
    movb R2, @VDP_WRITE_DATA(R15)

    TestType:
    movb @PAB_STATUS(R4), R1
    coc  @Load::BlockIsGood+8, R1   ; $0100
    jne  Read::GoFinish
    b    @BadAttribute
.endproc

;; READ: fills the buffer with a record. With DISPLAY data, and without the option .EC, it sends the characters back and
;; lets the sender edit the line: DELETE takes back the last character, and Control-R shows the line again. A record of
;; DISPLAY data and variable length ends with a carriage return, which isn't kept.
.proc Read
    abs  R3                         ; still not 0 for the parallel port
    szcb @Interrupt::TestTaken+14, @PAB_COUNT(R4); $FF
    movb @PAB_RECORD_LENGTH(R4), R7
    mov  @PAB_BUFFER(R4), R9
    bl   @TestInternal
    jne  GetRecord

    ; INTERNAL data starts with its length
    bl   @GetByte
    cb   R7, R6
    jhe  LengthFits
    b    @NoSpace

    LengthFits:
    mov  R6, R7

    GetRecord:
    srl  R7, 8
    jeq  RecordEnds

    NextByte:
    bl   @GetByte
    bl   @TestInternal
    jeq  Keep

    ; Without the echo, only a record of variable length looks for its end
    movb @NO_ECHO(R4), R1
    jeq  Edit
    bl   @TestFixed
    jeq  Keep
    ci   R6, CARRIAGE_RETURN << 8
    jne  Keep
    jmp  RecordEnds

    Edit:
    ci   R6, CARRIAGE_RETURN << 8
    jeq  LineEnds
    ci   R6, DELETE << 8
    jeq  TakeBack
    ci   R6, CONTROL_R << 8
    jne  Echo

    ; Control-R: the line so far, on a line of its own
    mov  @PAB_BUFFER(R4), R1
    bl   @SetPabAddress::SetVdpAddress
    bl   @EndLine
    mov  R9, R2
    s    @PAB_BUFFER(R4), R2
    jmp  TestShown

    ShowNext:
    bl   @SendFromVdp
    dec  R2

    TestShown:
    jne  ShowNext
    jmp  NextByte

    TakeBack:
    ; DELETE: sends the character that it takes back
    c    @PAB_BUFFER(R4), R9
    jeq  NextByte
    inc  R7
    dec  R9
    mov  R9, R1
    bl   @SetPabAddress::SetVdpAddress
    bl   @SendFromVdp
    ci   R6, CARRIAGE_RETURN << 8
    jne  NextByte
    bl   @EndLine::AfterReturn
    jmp  NextByte

    LineEnds:
    bl   @TestFixed
    jeq  Echo
    bl   @EndLine
    jmp  RecordEnds

    Echo:
    bl   @SendByte

    Keep:
    mov  R9, R1
    bl   @SetPabAddress::AddWord
    .dbyt VDP_WRITE
    movb R6, @VDP_WRITE_DATA(R15)
    inc  R9
    dec  R7
    jne  NextByte

    RecordEnds:
    s    @PAB_BUFFER(R4), R9
    sla  R9, 8
    movb R9, @PAB_COUNT(R4)

    GoFinish:
    jmp  Write::Finished
.endproc

;; WRITE: sends a record: INTERNAL data after its length, and DISPLAY data of variable length with the line's end after
;; it.
.proc Write
    mov  R3, R3
    jeq  Send
    seto R3

    Send:
    mov  @PAB_BUFFER(R4), R1
    bl   @SetPabAddress::SetVdpAddress
    movb @PAB_COUNT(R4), R7
    bl   @TestInternal
    jne  SendRecord
    mov  R7, R6
    bl   @SendByte

    SendRecord:
    srl  R7, 8
    jeq  SendLineEnd

    SendNextByte:
    bl   @SendFromVdp
    dec  R7
    jne  SendNextByte

    SendLineEnd:
    bl   @TestInternal
    jeq  Finished
    bl   @TestFixed
    jeq  Finished
    bl   @EndLine

    Finished:
    b    @Done
.endproc

;; LOAD: takes a program from another computer's SAVE. It sends SYN, again and again until bytes come in (every seven
;; seconds, by TI's specification). They are the program's size and then its blocks, each with its CRC. It answers a
;; good one with ACK, and one that isn't with NAK, to have it sent again.
;;
;; In: R10 = the buffer's address.
.proc Load
    mov  @PAB_SIZE(R4), R0

    AskAgain:
    bl   @SendNext
    .dbyt SYN << 8
    li   R5, 7

    WaitAgain:
    li   R1, LOAD_WAIT

    WaitForByte:
    bl   @TestInput
    jeq  GetSize
    dec  R1
    jne  WaitForByte
    bl   @TestClear
    dec  R5
    jne  WaitAgain
    jmp  AskAgain

    GetSize:
    ; The size
    seto R9
    bl   @GetWithCrc
    mov  R6, R7
    bl   @GetWithCrc
    srl  R6, 8
    soc  R6, R7
    bl   @GetCrc
    bl   @ShowBlocks::ShowNumber
    c    R8, R9
    jeq  SizeIsGood
    bl   @SendNext
    .dbyt NAK << 8
    jmp  GetSize

    SizeIsGood:
    c    R0, R7
    jl   NoSpace
    bl   @SendNext
    .dbyt ACK << 8

    GetNextBlock:
    bl   @StartBlock

    GetBlock:
    ; A block, up to 256 bytes
    seto R9
    mov  R10, R1
    bl   @SetPabAddress::AddWord
    .dbyt VDP_WRITE

    GetNextByte:
    bl   @GetWithCrc
    movb R6, @VDP_WRITE_DATA(R15)
    dec  R7
    jne  GetNextByte
    bl   @GetCrc
    mov  R3, R3
    jeq  TestCrc
    bl   @WaitForPort

    TestCrc:
    c    R9, R8
    jeq  BlockIsGood
    mov  @BLOCK_SIZE(R4), R7
    bl   @SendNext
    .dbyt NAK << 8
    jmp  GetBlock

    BlockIsGood:
    bl   @SendNext
    .dbyt ACK << 8
    ai   R10, 256
    mov  @BYTES_LEFT(R4), R7
    jmp  GetNextBlock
.endproc

;; SAVE: sends a program to another computer's <Load>, once that has sent SYN: the size and the blocks, each with its
;; CRC, and each again until the answer is ACK.
;;
;; In: R10 = the buffer's address.
.proc Save
    mov  R10, R1
    bl   @SetPabAddress::SetVdpAddress

    WaitForSyn:
    bl   @GetByte
    ci   R6, SYN << 8
    jne  WaitForSyn

    SendSize:
    ; The size
    seto R9
    mov  R3, R3
    jeq  SizeBytes
    bl   @WaitForPort

    SizeBytes:
    mov  @PAB_SIZE(R4), R6
    bl   @SendWithCrc
    swpb R6
    bl   @SendWithCrc
    bl   @SendCrc
    bl   @GetByte
    ci   R6, ACK << 8
    jne  SendSize
    mov  @PAB_SIZE(R4), R7

    SendNextBlock:
    bl   @StartBlock

    SendBlock:
    ; A block, up to 256 bytes
    seto R9
    mov  R10, R1
    bl   @SetPabAddress::SetVdpAddress

    SendNextByte:
    movb @VDP_READ_DATA(R15), R6
    bl   @SendWithCrc
    dec  R7
    jne  SendNextByte
    bl   @SendCrc
    bl   @GetByte
    ci   R6, ACK << 8
    jeq  BlockIsGood
    mov  R3, R3
    jeq  SendAgain
    bl   @WaitForPort

    SendAgain:
    mov  @BLOCK_SIZE(R4), R7
    jmp  SendBlock

    BlockIsGood:
    ai   R10, 256
    mov  @BYTES_LEFT(R4), R7
    jmp  SendNextBlock
.endproc

;; Ends the operation with the error for a wrong attribute or option.
.proc BadAttribute
    li   R1, ERROR_BAD_ATTRIBUTE
    jmp  DeviceError::SetError
.endproc

;; Ends an operation that the card doesn't have.
.proc IllegalOperation
    li   R1, ERROR_ILLEGAL_OPERATION
    jmp  DeviceError::SetError
.endproc

;; Ends the operation when what comes in is longer than the buffer.
.proc NoSpace
    li   R1, ERROR_NO_SPACE
    jmp  DeviceError::SetError
.endproc

;; Ends the operation with the error for the port, or for CLEAR.
.proc DeviceError
    li   R1, ERROR_DEVICE

    SetError:
    socb R1, @PAB_STATUS(R4)
.endproc

;; Ends the operation: puts the status and the count in the PAB, and has the device's routine return past the word after
;; its call, as the work is done.
.proc Done
    bl   @SetPabAddress
    .dbyt VDP_WRITE + 1
    movb @PAB_STATUS(R4), @VDP_WRITE_DATA(R15)
    bl   @SetPabAddress
    .dbyt VDP_WRITE + 5
    movb @PAB_COUNT(R4), @VDP_WRITE_DATA(R15)
    inct @DEVICE_RETURN(R4)
.endproc

;; Leaves the card, with its parallel port and light as they rest.
;;
;; In: DEVICE_RETURN = the address to return to.
.proc LeaveCard
    andi R12, $FF00                 ; the card's CRU address
    mov  @DEVICE_RETURN(R4), R11
    sbo  PIO_HANDSHAKE
    sbz  PIO_INPUT
    sbz  CARD_LIGHT
    b    *R11
.endproc

;; Takes the options after the device's name, and sets the port up for an OPEN, a LOAD or a SAVE. LOAD and SAVE start
;; with 8 bits and no parity, and the others with 7 bits and odd parity. All have a stop bit and 300 baud.
;;
;; Out: R10 = the buffer's address, for LOAD and SAVE.
.proc GetOptions
    mov  R11, @RETURN_1(R4)
    bl   @TestTransfer
    jeq  ForTransfer
    li   R8, OpenOptions
    li   R1, (STOP_1 | PARITY_ODD | BITS_7) << 8
    jmp  SetDefaults

    ForTransfer:
    li   R8, TransferOptions
    li   R1, (STOP_1 | BITS_8) << 8

    SetDefaults:
    li   R5, 300
    mov  R4, R9
    ai   R9, SERIAL_CONTROL
    movb R1, *R9
    bl   @SetRate

    ; The options, with what is left of the name in R0
    movb @PAB_NAME_LENGTH(R4), R0
    srl  R0, 8
    s    @DEVICE_LENGTH(R4), R0
    jle  SetUp
    mov  @DEVICE_END(R4), R1
    bl   @SetPabAddress::SetVdpAddress
    seto R6

    NextOption:
    mov  R0, R0
    jeq  SetUp
    bl   @FindCharacter
    .dbyt '.' << 8
    jeq  SetUp

    ; Its two letters
    mov  R8, R7
    srl  R6, 8
    movb @VDP_READ_DATA(R15), R6
    dec  R0
    swpb R6

    FindOption:
    mov  *R7+, R1
    jeq  BadOption
    mov  *R7+, R2
    c    R1, R6
    jne  FindOption
    b    *R2

    SetUp:
    movb @PAB_OPERATION(R4), R1
    jeq  SetUpNow
    bl   @TestTransfer
    jne  GoReturn
    bl   @ShowBlocks
    mov  @PAB_BUFFER(R4), R10

    SetUpNow:
    bl   @SetUpPort

    GoReturn:
    jmp  SendWithCrc::Return

    BadOption:
    jmp  BadAttribute
.endproc

;; The options' routines, which go on with <GetOptions::NextOption>. This one is .EC.
;;
;; In: R0 = the characters left in the name; R3 = not 0 for the parallel port, which ignores the serial ports' options;
;; R4 = the workspace; R6 = the option's two letters, the first in the high half; R9 = the address
;; of the control register's value.
.proc Options
    li   R1, NO_ECHO
    jmp  SetOption

    ;; .CR.
    NoLineEnd:
    li   R1, NO_LINE_END
    jmp  SetOption

    ;; .LF.
    NoLineFeed:
    li   R1, NO_LINE_FEED
    jmp  SetOption

    ;; .NU.
    Nulls:
    li   R1, SEND_NULLS
    jmp  SetOption

    ;; .CH.
    CheckParity:
    li   R1, CHECK_PARITY

    SetOption:
    a    R4, R1
    socb @Interrupt::TestTaken+14, *R1; $FF
    jmp  Next

    ;; .BA=, with one of <Rates>.
    Rate:
    mov  R3, R3
    jne  Next
    bl   @GetRate
    jmp  Next

    ;; .PA=, with N, E or O.
    Parity:
    mov  R3, R3
    jne  Next
    bl   @FindCharacter
    .dbyt '=' << 8
    jeq  GetOptions::BadOption
    szcb @RateTables+5, *R9         ; $30
    srl  R6, 8
    ci   R6, 'N'
    jeq  Next
    ci   R6, 'E'
    jeq  Even
    ci   R6, 'O'
    jne  GetOptions::BadOption
    socb @RateTables+5, *R9         ; $30
    jmp  Next

    Even:
    socb @Open::TestType+4, *R9     ; $20
    jmp  Next

    ;; .DA=, with 7 or 8.
    DataBits:
    mov  R3, R3
    jne  Next
    bl   @FindCharacter
    .dbyt '=' << 8
    jeq  GetOptions::BadOption
    bl   @GetNumber
    socb @Column3, *R9              ; $03
    ai   R5, -7
    jeq  SevenBits
    dec  R5
    jne  GetOptions::BadOption
    jmp  GoNext

    SevenBits:
    szcb @SetRate::FindRate+1, *R9  ; $01

    GoNext:
    jmp  Next

    ;; .TW.
    TwoStopBits:
    szcb @Read::Keep, *R9           ; $C0
    socb @Header+4, *R9             ; $40

    Next:
    jmp  GetOptions::NextOption
.endproc

;; Gets a CRC from the port.
;;
;; Out: R8 = the CRC.
.proc GetCrc
    mov  R11, @RETURN_1(R4)
    bl   @GetByte
    mov  R6, R8
    bl   @GetByte
    swpb R6
    soc  R6, R8
    jmp  SendWithCrc::Return
.endproc

;; Sends a CRC.
;;
;; In: R9 = the CRC.
.proc SendCrc
    mov  R11, @RETURN_1(R4)
    mov  R9, R6
    bl   @SendByte
    swpb R6
    bl   @SendByte
    jmp  SendWithCrc::Return
.endproc

;; Gets a byte that counts in the CRC.
;;
;; In: R9 = the CRC so far.
;; Out: R6 = the byte, in the high half; R9 = the CRC with it.
.proc GetWithCrc
    mov  R11, @RETURN_1(R4)
    bl   @GetByte
    jmp  SendWithCrc::AddByte
.endproc

;; Sends a byte that counts in the CRC.
;;
;; In: R6 = the byte, in the high half; R9 = the CRC so far.
;; Out: R9 = the CRC with it.
.proc SendWithCrc
    mov  R11, @RETURN_1(R4)
    bl   @SendByte

    AddByte:
    bl   @AddToCrc

    Return:
    mov  @RETURN_1(R4), R11
    b    *R11
.endproc

;; Gets .BA's number, and goes on as <SetRate>.
.proc GetRate
    mov  R11, @RETURN_2(R4)
    bl   @FindCharacter
    .dbyt '=' << 8
    jeq  GetOptions::BadOption
    bl   @GetNumber
    jmp  SetRate::FindRate
.endproc

;; Finds a rate's value for the TMS 9902.
;;
;; In: R5 = the rate, one of <Rates>; R9 = the address of the control register's value.
;; Out: SERIAL_RATE = the rate registers' value; the control register's bit for the clock.
.proc SetRate
    mov  R11, @RETURN_2(R4)

    FindRate:
    li   R1, Rates
    clr  R2

    NextRate:
    mov  *R1+, R11
    jeq  GetOptions::BadOption
    c    R5, R11
    jeq  RateFound
    inct R2
    jmp  NextRate

    RateFound:
    ; The table for the console's processor
    movb @ConsoleFrequency, R11
    srl  R11, 8
    li   R1, RateTables

    NextTable:
    mov  *R1+, R5
    jeq  GetByte::Error
    c    R5, R11
    jeq  TableFound
    inct R1
    jmp  NextTable

    TableFound:
    a    *R1, R2
    mov  *R2, R1
    jgt  DivideBy3
    socb @PabInternal, *R9
    andi R1, $7FFF
    jmp  KeepRate

    DivideBy3:
    szcb @PabInternal, *R9

    KeepRate:
    mov  R1, @SERIAL_RATE(R4)
    jmp  GetByte::Return
.endproc

;; Waits for a byte from the port, or for CLEAR, which ends the operation with an error.
;;
;; Out: R6 = the byte, in the high half.
.proc GetByte
    mov  R11, @RETURN_2(R4)

    Wait:
    bl   @TestInput
    jeq  TakeByte
    bl   @TestClear
    jmp  Wait

    TakeByte:
    ; A serial port's byte
    mov  R3, R3
    jne  TakeParallel
    clr  R6
    stcr R6, 8
    sbz  RIENB                      ; which makes room for the next byte
    tb   ROVER
    jeq  Error
    tb   RFER
    jeq  Error
    movb @CHECK_PARITY(R4), R11
    jeq  Return
    tb   RPER
    jne  Return

    Error:
    b    @DeviceError

    TakeParallel:
    ; The parallel port's: the handshake lines bring it
    sbo  PIO_INPUT
    sbz  PIO_HANDSHAKE

    WaitForLine:
    tb   PIO_HANDSHAKE
    jne  ReadPort
    bl   @TestClear
    jmp  WaitForLine

    ReadPort:
    clr  R6
    movb @ParallelPort, R6
    sbo  PIO_HANDSHAKE

    Return:
    mov  @RETURN_2(R4), R11
    b    *R11
.endproc

;; Starts LOAD's or SAVE's next block, or ends the operation after the last, and shows how many whole blocks
;; are left.
;;
;; In: R7 = the bytes left.
;; Out: R7 = the block's bytes, up to 256; BLOCK_SIZE = the same; BYTES_LEFT = the ones after it.
.proc StartBlock
    mov  R11, @RETURN_2(R4)
    movb R7, R7
    jeq  LastBlock
    bl   @ShowBlocks::ShowNumber
    ai   R7, -256
    mov  R7, @BYTES_LEFT(R4)
    li   R7, 256
    jmp  KeepSize

    LastBlock:
    mov  R7, R7
    jne  NothingAfter
    b    @Done

    NothingAfter:
    clr  @BYTES_LEFT(R4)

    KeepSize:
    mov  R7, @BLOCK_SIZE(R4)
    jmp  GetByte::Return
.endproc

;; Shows a number in the middle of the screen's first line, whose others but the last become spaces. The first entry
;; shows 255, for a link that isn't there yet.
.proc ShowBlocks
    seto R7

    ;; In: R7 = the number, in the high half.
    ShowNumber:
    mov  R11, @RETURN_3(R4)
    clr  R1
    bl   @SetPabAddress::AddWord
    .dbyt VDP_WRITE
    bl   @WriteSpaces
    mov  R7, R2
    srl  R2, 8
    li   R6, 100

    NextDigit:
    clr  R1
    div  R6, R1
    ai   R1, '0'
    sla  R1, 8
    ab   @PAB_SCREEN_OFFSET(R4), R1
    movb R1, @VDP_WRITE_DATA(R15)
    clr  R5
    div  @Ten, R5
    mov  R5, R6
    jne  NextDigit
    bl   @WriteSpaces
    jmp  EndLine::Return
.endproc

;; Sends the end of a line, by the options: a carriage return, six nulls and a line feed.
.proc EndLine
    mov  R11, @RETURN_3(R4)
    movb @NO_LINE_END(R4), R11
    jne  Return
    bl   @SendNext
    .dbyt CARRIAGE_RETURN << 8
    jmp  TestNulls

    ;; Sends what follows a carriage return.
    AfterReturn:
    mov  R11, @RETURN_3(R4)

    TestNulls:
    movb @SEND_NULLS(R4), R1
    jeq  TestLineFeed
    li   R5, 6

    NextNull:
    bl   @SendNext
    .dbyt 0
    dec  R5
    jne  NextNull

    TestLineFeed:
    movb @NO_LINE_END(R4), R1
    jne  Return
    movb @NO_LINE_FEED(R4), R1
    jne  Return
    bl   @SendNext
    .dbyt LINE_FEED << 8

    Return:
    mov  @RETURN_3(R4), R11
    b    *R11
.endproc

;; Tests for LOAD and SAVE.
;;
;; Out: equal = it is one of them.
.proc TestTransfer
    movb @PAB_OPERATION(R4), R1
    srl  R1, 8
    ai   R1, -OPERATION_LOAD
    jeq  Return
    dec  R1

    Return:
    b    *R11
.endproc

;; Tests for a file of INTERNAL data.
;;
;; Out: equal = it is one.
.proc TestInternal
    movb @PAB_STATUS(R4), R1
    coc  @PabInternal, R1
    b    *R11
.endproc

;; Tests for a file with records of fixed length.
;;
;; Out: equal = it is one.
.proc TestFixed
    movb @PAB_STATUS(R4), R1
    andi R1, FILE_VARIABLE
    b    *R11
.endproc

;; Gets a decimal number from the name.
;;
;; In: R0 = the characters left; R6 = the first digit.
;; Out: R5 = the number.
.proc GetNumber
    mov  R11, @RETURN_3(R4)
    clr  R1
    clr  R11
    jmp  AddDigit

    NextDigit:
    movb @VDP_READ_DATA(R15), R6
    dec  R0

    AddDigit:
    mov  R6, R7
    srl  R7, 8
    ai   R7, -'0'
    jlt  EndNumber
    ci   R7, 9
    jh   EndNumber
    inc  R11
    mpy  @Ten, R1
    mov  R1, R1
    jne  Bad
    a    R7, R2
    mov  R2, R1
    mov  R0, R0
    jne  NextDigit

    EndNumber:
    mov  R11, R11
    jne  Good

    Bad:
    b    @BadAttribute

    Good:
    mov  R1, R5
    mov  @RETURN_3(R4), R11
    b    *R11
.endproc

Ten:
    .dbyt 10

;; Finds a character in the name, and gets the one after it that isn't a space. The word after the call has the
;; character in its high half.
;;
;; In: R0 = the characters left; R6 = one to test first, in the high half.
;; Out: equal = there is none; R0 = the characters left; R6 = the character after it.
.proc FindCharacter
    mov  *R11+, R5
    cb   R5, R6
    jeq  SkipSpaces

    NextCharacter:
    movb @VDP_READ_DATA(R15), R6
    dec  R0
    cb   R5, R6
    jeq  SkipSpaces
    mov  R0, R0
    jne  NextCharacter

    SkipSpaces:
    mov  R0, R0
    jeq  Return

    GetAfter:
    clr  R6
    movb @VDP_READ_DATA(R15), R6
    dec  R0
    ci   R6, ' ' << 8
    jeq  SkipSpaces

    Return:
    b    *R11
.endproc

;; Adds a byte to a CRC of 16 bits, with the polynomial $1021: TI's specification of the card has this routine.
;;
;; In: R6 = the byte, in the high half; R9 = the CRC so far.
;; Out: R9 = the CRC with it.
;;
;; Also: CRCALC (TIRS232D)
.proc AddToCrc
    mov  R6, R1
    andi R1, $FF00
    xor  R1, R9
    mov  R9, R1
    srl  R1, 4
    xor  R9, R1
    andi R1, $FF00
    srl  R1, 4
    xor  R1, R9
    src  R1, 7
    xor  R1, R9
    swpb R9
    b    *R11
.endproc

;; Sends the next byte of the VDP's RAM.
.proc SendFromVdp
    movb @VDP_READ_DATA(R15), R6
    jmp  SendByte
.endproc

;; Sends the byte in the word after the call.
.proc SendNext
    mov  *R11+, R6
.endproc

;; Sends a byte, when the port is ready for it, or stops at CLEAR.
;;
;; In: R6 = the byte, in the high half.
.proc SendByte
    mov  R11, @RETURN_4(R4)

    Wait:
    mov  R3, R3
    jne  Parallel
    sbo  RTSON
    tb   DSR
    jne  NotReady
    tb   XBRE
    jeq  Ready

    NotReady:
    bl   @TestClear
    jmp  Wait

    Ready:
    ldcr R6, 8
    sbz  RTSON                      ; once the byte is out

    Return:
    mov  @RETURN_4(R4), R11
    b    *R11

    Parallel:
    sbz  PIO_INPUT
    tb   PIO_HANDSHAKE
    jeq  NotReady
    movb R6, @ParallelPort
    sbz  PIO_HANDSHAKE

    WaitForLine:
    tb   PIO_HANDSHAKE
    jeq  Taken
    bl   @TestClear
    jmp  WaitForLine

    Taken:
    sbo  PIO_HANDSHAKE
    jmp  Return
.endproc

;; Sets the port up, a serial one by the options.
.proc SetUpPort
    mov  R3, R3
    jeq  Serial
    sbo  PIO_HANDSHAKE
    sbz  PIO_INPUT
    b    *R11

    Serial:
    sbo  SERIAL_RESET
    ldcr @SERIAL_CONTROL(R4), 8
    sbz  LOAD_INTERVAL              ; no interval, so that the next goes to both rates
    ldcr @SERIAL_RATE(R4), 12
    movb @TAKE_INTERRUPTS(R4), R1
    jeq  Return
    sbo  RIENB

    Return:
    b    *R11
.endproc

;; Sends the VDP the address of a byte of the PAB. The word after the call is the byte's place, with <VDP_WRITE> to
;; write.
.proc SetPabAddress
    mov  @DEVICE_END(R4), R1
    s    @DEVICE_LENGTH(R4), R1
    ai   R1, -10

    ;; Sends the VDP the address that is the sum of R1 and the word after the call.
    AddWord:
    a    *R11+, R1

    ;; Sends the VDP an address.
    ;;
    ;; In: R1 = the address, with <VDP_WRITE> to write.
    SetVdpAddress:
    movb @3(R4), *R15
    nop
    movb R1, *R15
    b    *R11
.endproc

;; Writes 14 spaces to the screen, at the VDP's address.
.proc WriteSpaces
    li   R1, $2020
    ab   @PAB_SCREEN_OFFSET(R4), R1
    li   R2, 14

    NextSpace:
    movb R1, @VDP_WRITE_DATA(R15)
    dec  R2
    jne  NextSpace
    b    *R11
.endproc

;; Tests for a byte in a serial port. For the parallel port it tests that the other side's handshake line is at
;; rest, for <GetByte> to ask for a byte.
;;
;; Out: equal = there is one, or the line is at rest.
.proc TestInput
    mov  R3, R3
    jne  TestParallel

    TestSerial:
    tb   DSR
    jne  Return
    tb   RBRL

    Return:
    b    *R11

    TestParallel:
    tb   PIO_HANDSHAKE
    b    *R11
.endproc

;; Tests for CLEAR, FCTN and 4, which ends the operation with an error.
.proc TestClear
    mov  R12, R1
    li   R12, KEY_SELECT
    ldcr @KeyColumns, 3
    tb   KEY_ROW
    jeq  NotPressed
    ldcr @Column3, 3                ; $03
    tb   KEY_ROW
    jne  Pressed

    NotPressed:
    mov  R1, R12
    b    *R11

    Pressed:
    mov  R1, R12
    b    @DeviceError
.endproc

Unused48A0:
    .dbyt $ABCD

;; Gives the other computer time to turn its parallel port around. Nothing changes, as R0 turns a whole turn three
;; times.
.proc WaitForPort
    src  R0, 8
    src  R0, 8
    src  R0, 8
    src  R0, 8
    src  R0, 8
    src  R0, 8
    b    *R11
.endproc

;; Not used.
Unused48B0:
    .res 1870, $FF

;; Nothing reads this.
LastWord:
    .dbyt $B3E0
