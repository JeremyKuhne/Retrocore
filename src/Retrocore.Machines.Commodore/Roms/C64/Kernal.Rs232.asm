; retrocore: style=strict
; COMMODORE 64 KERNAL: RS-232 ($EEBB-$F0BC)

; RS-232's sending and receiving, its channels and its buffers. Opening and closing the device are in
; Kernal.Channels.asm, and the NMI that times the bits, with the baud rate tables, in Kernal.Interrupts.asm.
;
; The 64, like the VIC-20, has no serial chip: the kernal makes RS-232 in software on the user port, through CIA 2, and
; programs it as if it were a 6551 ACIA, through the control and command registers <Rs232::Control> and
; <Rs232::Command>, which OPEN copies from the file name. Bits go out on PA2, the TXD line of <Cia2PortA>, and come in
; on PB0, RXD, which an RS-232 interface also wires to the CIA's FLAG input (user port pins B and C); a 1 (mark) is
; high, and a byte starts with a 0 (space), the start bit. CIA 2's interrupts are the NMI, which the RESTORE key shares:
; timer A, free-running at the bit time, sends each bit; FLAG takes the start bit's falling edge; and timer B then
; samples each bit at its middle. Each direction has a 256-byte ring buffer that OPEN takes from the top of memory. With
; x-line handshaking (the command register's bit 0), <Cia2PortB>'s other lines are used too: RTS (PB1) and DTR (PB2)
; out, DCD (PB4), CTS (PB6) and DSR (PB7) in.
;
; A 6526's interrupt control register, <Cia2InterruptControl>, can't be read back as a mask, as a 6522's can: reading it
; gives the interrupts that have happened, and clears them. So the kernal keeps the mask it has written in
; <Rs232::EnabledInterrupts>, and <Rs232::SwitchInterrupts> changes the two together.

.scope Rs232 continued

; The user port's lines in <Cia2PortB>. CTS (bit 6) and DSR (bit 7) are tested with BIT, through overflow and negative.

;; Bit 1, out: RTS, Request To Send.
REQUEST_TO_SEND = %00000010

;; Bit 2, out: DTR, Data Terminal Ready.
DATA_TERMINAL_READY = %00000100

; The bits being sent.

;; A 1, as the bit being sent is kept in X: $FF for a 1 and 0 for a 0, so that ANDing it with a bit gives that bit
;; or nothing.
BIT_ONE = $FF

; The bits of <Control> and <Command>, as a 6551's registers have them.

;; The control register's bit 5, the word length's low bit: set for 7 or 5 data bits. Bit 6, which code tests
;; through overflow, is set for 6 or 5; bit 7, tested through negative, asks for two stop bits.
CONTROL_WORD_LENGTH_LOW = %00100000

;; The command register's bit 5: a parity bit is sent and checked. Bits 6 and 7, tested through overflow and
;; negative, pick it: 0 and 0 odd, 1 and 0 even, 0 and 1 mark (always 1), 1 and 1 space (always 0).
COMMAND_PARITY = %00100000

;; The command register's bit 4: half duplex, sending and receiving in turn. Bit 0, tested by shifting it into
;; carry, is x-line handshaking.
COMMAND_HALF_DUPLEX = %00010000

;; <WordBits> for an 8-bit word, the longest: the data bits plus one.
LONGEST_WORD_BITS = 9

; The bits of <Status>, RS-232's status, which BASIC's ST reads for device 2.

;; Bit 0: a received byte's parity bit was wrong.
STATUS_PARITY_ERROR = %00000001

;; Bit 1: a received byte's stop bit was a 0.
STATUS_FRAME_ERROR = %00000010

;; Bit 2: a byte came in with the input buffer full, and was lost.
STATUS_OVERRUN = %00000100

;; Bit 3: the input buffer was empty at the last read (<CharacterIn>).
STATUS_BUFFER_EMPTY = %00001000

;; Bit 4: CTS, Clear To Send, was missing when a byte was to be sent.
STATUS_NO_CTS = %00010000

;; Bit 5: DCD, Data Carrier Detect, was missing, as Commodore's listings call it; CHRIN tests it, but nothing in the
;; kernal sets it.
STATUS_NO_DCD = %00100000

;; Bit 6: DSR, Data Set Ready, was missing.
STATUS_NO_DSR = %01000000

;; Bit 7: a break, a byte and its stop bit all 0s, came in.
STATUS_BREAK = %10000000

;; Works out the next bit to send, for the NMI to put on the line at the next tick of timer A: called from the NMI
;; just after it has sent <NextBit>.
;;
;; The bits of a byte are the start bit (which <StartByte> sets), the data bits from the low bit up, the parity bit
;; <Command> asks for, and one or two stop bits as <Control> says. <SendBitCount> counts them down: from <WordBits> to 0
;; through the data bits, then negative for the stop bits, and at 0 again the next byte starts, through <StartByte>. The
;; data bits' parity builds up in <SendParity>, as $00 or $FF.
;; In: SendBitCount = the bits left, SendByte = the data bits not yet sent, SendParity = their parity so far
;; Out: NextBit = 0 or <CIA2_RS232_SEND>, the send line's bit, which the NMI ORs into <Cia2PortA>
;; Also: RSTRAB (K64R1, K64R2, K64R3)
.proc SendNextBit
    lda SendBitCount
    beq StartByte
    bmi StopBit

    ; A data bit, from the low bit up. The count's last pass shifts out the bit past the word, for the parity bit.
    lsr SendByte
    ldx #0
    bcc Parity
    dex

    ;; Adds the bit to the parity; after the data, goes on to the parity bit.
    ;; Also: RST005 (K64R1, K64R2, K64R3)
    Parity:
    txa
    eor SendParity
    sta SendParity
    dec SendBitCount
    beq ParityBit

    ;; Sets <NextBit> from the bit in X.
    ;; Also: RSTEXT (K64R1, K64R2, K64R3)
    SetBit:
    txa
    and #CIA2_RS232_SEND
    sta NextBit
    rts

    ;; After the data, the parity bit <Command> asks for: none, odd, even, mark or space. X is a 0 here, which becomes a
    ;; 1 at <SendNextBit::Flip>, but only if the byte's bits past the word are 0s: the count's last shift takes the next
    ;; bit, and adds it to the parity too, so a word shorter than 8 bits needs its unused bits clear.
    ;; Also: RST010 (K64R1, K64R2, K64R3)
    ParityBit:
    lda #COMMAND_PARITY
    bit Command
    beq NoParity
    bmi Fixed
    bvs Even

    ; Odd: a 1 when the data has an even number of 1s.
    lda SendParity
    bne StopBits

    ;; The bit is a 1.
    ;; Also: RSWEXT (K64R1, K64R2, K64R3)
    Flip:
    dex

    ;; The parity bit, then one or two stop bits, as <Control>'s bit 7 says.
    ;; Also: RSPEXT (K64R1, K64R2, K64R3)
    StopBits:
    dec SendBitCount
    lda Control
    bpl SetBit
    dec SendBitCount
    bne SetBit                      ; always: the count is negative

    ;; No parity: the first stop bit, a 1, takes the parity bit's place.
    ;; Also: RSPNO (K64R1, K64R2, K64R3)
    NoParity:
    inc SendBitCount
    bne Flip                        ; always: the count is now 1

    ;; Even: a 1 when the data has an odd number of 1s.
    ;; Also: RST030 (K64R1, K64R2, K64R3)
    Even:
    lda SendParity
    beq StopBits
    bne Flip

    ;; Mark, always a 1, or space, always a 0.
    ;; Also: RST040 (K64R1, K64R2, K64R3)
    Fixed:
    bvs StopBits
    bvc Flip

    ;; A stop bit: a 1.
    ;; Also: RST050 (K64R1, K64R2, K64R3)
    StopBit:
    inc SendBitCount
    ldx #BIT_ONE
    bne SetBit
.endproc

;; Starts the next byte from the output buffer: a start bit, with the parity and the count reset, or, with the
;; buffer empty, an end to sending.
;;
;; With x-line handshaking (<Command>'s bit 0) it first needs DSR and CTS, else it reports the one missing in <Status>
;; and stops sending. It reads them from <Cia2PortB>, the user port; the VIC-20's kernal read them from the keyboard's
;; VIA, by what looks like a slip.
;; In: OutputStart = the next byte's index, OutputEnd = the end's, WordBits = the bits to count
;; Out: NextBit = 0, the start bit, SendBitCount = <WordBits>, SendByte = the byte,
;;   OutputStart = the next index
;; Errors: Status = <STATUS_NO_DSR> or <STATUS_NO_CTS> ORed in, and sending stopped
;; Also: RSTBGN (K64R1, K64R2, K64R3)
.proc StartByte
    lda Command
    lsr a
    bcc NoHandshake
    bit Cia2PortB
    bpl SendError
    bvc SendError::ClearToSendLost

    ;; The parity cleared, and a start bit next.
    ;; Also: RST060 (K64R1, K64R2, K64R3)
    NoHandshake:
    lda #0
    sta SendParity
    sta NextBit
    ldx WordBits

    ;; The word's bits to count.
    ;; Also: RST070 (K64R1, K64R2, K64R3)
    SetCount:
    stx SendBitCount

    ;; The byte, if there is one; with the buffer empty, sending stops.
    ;; Also: RST080 (K64R1, K64R2, K64R3)
    NextByte:
    ldy OutputStart
    cpy OutputEnd
    beq SendError::StopSending
    lda (OutputBuffer),y
    sta SendByte
    inc OutputStart
    rts
.endproc

;; Reports DSR missing: ORs <STATUS_NO_DSR> into <Status>, and stops sending by turning timer A's interrupt off.
;; Out: A = <EnabledInterrupts>, EnabledInterrupts = timer A's interrupt off
;; Keeps: X, Y
;; Entry:
;;   ClearToSendLost = reports CTS missing, <STATUS_NO_CTS>, instead
;;   StopSending = only stops sending (<StartByte> comes here when the buffer is empty)
;; Also: DSRERR (K64R1, K64R2, K64R3)
.proc SendError
    lda #STATUS_NO_DSR
    .byte OPCODE_BIT                ; skips ClearToSendLost's LDA

    ;; CTS missing: <STATUS_NO_CTS>.
    ;; Also: CTSERR (K64R1, K64R2, K64R3)
    ClearToSendLost:
    lda #STATUS_NO_CTS
    ora Status
    sta Status

    ;; Turns timer A's interrupt off: nothing more is sent.
    ;; Also: RSODNE (K64R1, K64R2, K64R3)
    StopSending:
    lda #CIA_INTERRUPT_TIMER_A

    ; Falls into SwitchInterrupts.
.endproc

;; Turns CIA 2's RS-232 interrupts on or off, in <Cia2InterruptControl> and in <EnabledInterrupts>, its copy of the
;; mask.
;;
;; A's bit 7 says which: set, A's other bits are turned on in the CIA, clear, they are turned off. In
;; <EnabledInterrupts> they are flipped, not set or cleared, so each must be in the other state there already; then
;; <EnabledInterrupts> is written back to the CIA with <CIA_INTERRUPTS_ON>, which turns on again whatever it says is on.
;;
;; The flip goes wrong in <SelectInput>, which turns FLAG's interrupt on without checking that it is off. In x-line half
;; duplex, a CHKIN turns it on, a CHKOUT raises RTS and leaves it on, and the next CHKIN, finding RTS raised, flips it
;; off in <EnabledInterrupts> while the CIA keeps it on. The next start bit's NMI then finds it missing from
;; <EnabledInterrupts> and ignores it, and the NMI's end writes <EnabledInterrupts> back without it, so the receiver is
;; off; the CHKIN after the next CHKOUT flips it on again. As written, the receiver works only every other time CHKIN
;; turns the line round.
;; In: A = the interrupts to switch, with <CIA_INTERRUPTS_ON> to turn them on
;; Out: A = <EnabledInterrupts>, with <CIA_INTERRUPTS_ON>
;; Keeps: X, Y, carry
;; Also: OENABL (K64R1, K64R2, K64R3)
.proc SwitchInterrupts
    sta Cia2InterruptControl
    eor EnabledInterrupts
    ora #CIA_INTERRUPTS_ON
    sta EnabledInterrupts
    sta Cia2InterruptControl
    rts
.endproc

;; Works out <WordBits>, the bits counted for a word, from <Control>'s word length: the data bits plus one, so 9, 8, 7
;; or 6 for 8, 7, 6 or 5 data bits.
;; In: Control = the word length in bits 5 and 6
;; Out: X = the bits
;; Keeps: Y
;; Also: BITCNT (K64R1, K64R2, K64R3)
.proc CountWordBits
    ldx #LONGEST_WORD_BITS
    lda #CONTROL_WORD_LENGTH_LOW
    bit Control
    beq NotSeven
    dex

    ;; Bit 6 takes two more off.
    ;; Also: BIT010 (K64R1, K64R2, K64R3)
    NotSeven:
    bvc Done
    dex
    dex

    ;; Returns.
    ;; Also: BIT020 (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; Takes one received bit, called from the NMI in the middle of each bit with it in <ReceivedBit>: the start bit
;; checked, a data bit shifted into <ReceivedByte>, the byte stored, its parity bit checked, its stop bits checked.
;;
;; <ReceiveBitCount> counts the bits down from <WordBits>, set at the start bit's edge: at 0, after the data bits, the
;; byte goes into the input buffer and the bit is the parity bit (or with no parity the first stop bit), and then it
;; goes negative for the stop bits. A byte that ends, well or not, waits for the next start bit (<ReceiveBit::Rearm>).
;; Errors go into <Status>: a full buffer, a wrong parity bit, a 0 stop bit (a break if the byte is all 0s, else a frame
;; error).
;;
;; The parity check is wrong in 901227-01 and -02, as in the VIC-20's kernal. <ReceivedParity> builds up the data bits'
;; parity, but they never set it to a start value, so each byte starts from the last byte's, or from what the tape last
;; left in the same byte. And from 0, the check would report a byte whose parity is right: with odd parity, data and
;; parity bit together with an odd number of 1s set <STATUS_PARITY_ERROR>, and an even number pass. 901227-03 fixes
;; both: at each start bit, its patch `BeginByte` sets <ReceivedParity> to 1, so each byte's check starts afresh, with
;; the right sense.
;; In: ReceivedBit = the bit, 0 or 1, WaitingForStart = nonzero for the start bit
;; Also: RSRCVR (K64R1, K64R2, K64R3)
.proc ReceiveBit
    ldx WaitingForStart
    bne StartBit
    dec ReceiveBitCount
    beq StoreByte
    bmi StopBit

    ; A data bit: into the parity, and into the byte from the top.
    lda ReceivedBit
    eor ReceivedParity
    sta ReceivedParity
    lsr ReceivedBit
    ror ReceivedByte

    ;; Returns.
    ;; Also: RSREXT (K64R1, K64R2, K64R3)
    Return:
    rts

    ;; No parity bit: this bit is the first stop bit.
    ;; Also: RSR018 (K64R1, K64R2, K64R3)
    NoParity:
    dec ReceiveBitCount

    ;; A stop bit must be a 1; a 0 is a break or a frame error. With two stop bits (<Control>'s bit 7, into carry), the
    ;; first returns, and the second waits for the next byte.
    ;; Also: RSR020 (K64R1, K64R2, K64R3)
    StopBit:
    lda ReceivedBit
    beq CheckStop
    lda Control
    asl a
    lda #1
    adc ReceiveBitCount
    bne Return

    ;; Waits for the next start bit: FLAG's interrupt on, in the CIA and in <EnabledInterrupts>, with <WaitingForStart>
    ;; set.
    ;; Also: RSRABL (K64R1, K64R2, K64R3)
    Rearm:
    lda #CIA_INTERRUPTS_ON | CIA_INTERRUPT_FLAG
    sta Cia2InterruptControl
    ora EnabledInterrupts
    sta EnabledInterrupts
    sta WaitingForStart

    ;; Timer B's interrupt off: no more sampling until the next start bit.
    ;; Also: RSRSXT (K64R1, K64R2, K64R3)
    StopSampling:
    lda #CIA_INTERRUPT_TIMER_B
    jmp SwitchInterrupts

    ;; The start bit's middle: still a 1 there was noise, so wait again; a 0 starts the byte.
    ;; Also: RSRTRT (K64R1, K64R2, K64R3)
    StartBit:
    lda ReceivedBit
    bne Rearm
    .if REVISION <= 2
    ; 901227-01 and -02: WaitingForStart cleared; the parity stays as the last byte left it.
    sta WaitingForStart
    rts
    .endif
    .if REVISION = 3
    ; 901227-03: the patch clears WaitingForStart too, and sets the parity to 1.
    jmp BeginByte
    .endif

    ;; The data bits are in: the byte goes in at <InputEnd>, unless the buffer is full.
    ;; Also: RSR030 (K64R1, K64R2, K64R3)
    StoreByte:
    ldy InputEnd
    iny
    cpy InputStart
    beq Overrun
    sty InputEnd
    dey
    lda ReceivedByte
    ldx WordBits

    ;; Shifts a shorter word down to bit 0, since its bits came in at the top.
    ;; Also: RSR031 (K64R1, K64R2, K64R3)
    Align:
    cpx #LONGEST_WORD_BITS
    beq Store
    lsr a
    inx
    bne Align                       ; always

    ;; Into the buffer; then the parity bit, as <Command> asks.
    ;; Also: RSR032 (K64R1, K64R2, K64R3)
    Store:
    sta (Rs232::InputBuffer),y
    lda #COMMAND_PARITY
    bit Command
    beq NoParity
    bmi Return                      ; mark or space: not checked

    ; Odd or even: the parity bit with the data's.
    lda ReceivedBit
    eor ReceivedParity
    beq Even
    bvs Return
    .byte OPCODE_BIT                ; skips Even's BVC, to the error

    ;; The parity bit and <ReceivedParity> come to 0: right for odd parity, as 901227-03 starts <ReceivedParity>; for
    ;; even, an error.
    ;; Also: RSR050 (K64R1, K64R2, K64R3)
    Even:
    bvc Return
    lda #STATUS_PARITY_ERROR
    .byte OPCODE_BIT                ; skips the LDAs below

    ;; The buffer is full: <STATUS_OVERRUN>, and the byte is lost.
    ;; Also: RECERR (K64R1, K64R2, K64R3)
    Overrun:
    lda #STATUS_OVERRUN
    .byte OPCODE_BIT

    ;; A break: <STATUS_BREAK>.
    ;; Also: BREAKE (K64R1, K64R2, K64R3)
    Break:
    lda #STATUS_BREAK
    .byte OPCODE_BIT

    ;; A frame error: <STATUS_FRAME_ERROR>.
    ;; Also: FRAMEE (K64R1, K64R2, K64R3)
    FrameError:
    lda #STATUS_FRAME_ERROR

    ;; Every error ORs its bit into <Status> here and waits for the next byte.
    ;; Also: ERR232 (K64R1, K64R2, K64R3)
    RecordError:
    ora Status
    sta Status
    jmp Rearm

    ;; A 0 stop bit: a break if the byte is all 0s, otherwise a frame error.
    ;; Also: RSR060 (K64R1, K64R2, K64R3)
    CheckStop:
    lda ReceivedByte
    bne FrameError
    beq Break
.endproc

;; CHKOUT's work for device 2: makes RS-232 the output, and with x-line handshaking makes the line ready to send.
;;
;; With x-line handshaking (<Command>'s bit 0), it needs DSR. If RTS is already raised it is done; otherwise it waits
;; for a byte being received to end, then for CTS to drop, raises RTS and waits for CTS. Losing DSR on the way reports
;; it. Unlike the VIC-20's, it waits only for timer B's interrupt to be off, not FLAG's too, so the wait ends; the
;; receiver stays on, waiting for a start bit.
;; In: A = the device, 2
;; Out: OutputDevice = A, carry = clear
;; Errors: Status = <STATUS_NO_DSR>, with carry still clear
;; Keeps: X, Y
;; Entry:
;;   DsrError = sets <Status> to DSR missing and returns with carry clear (<SelectInput> and OPEN come here)
;; Also: CKO232 (K64R1, K64R2, K64R3)
.proc SelectOutput
    sta OutputDevice
    lda Command
    lsr a
    bcc Done

    ; Negative = DSR, zero = RTS low.
    lda #REQUEST_TO_SEND
    bit Cia2PortB
    bpl DsrError
    bne Done

    ;; Until no byte is being received.
    ;; Also: CKO020 (K64R1, K64R2, K64R3)
    WaitInputDone:
    lda EnabledInterrupts
    and #CIA_INTERRUPT_TIMER_B
    bne WaitInputDone

    ;; Until CTS is off; then RTS raised.
    ;; Also: CKO030 (K64R1, K64R2, K64R3)
    WaitClearToSendOff:
    bit Cia2PortB
    bvs WaitClearToSendOff
    lda Cia2PortB
    ora #REQUEST_TO_SEND
    sta Cia2PortB

    ;; Waits for CTS, as long as DSR holds.
    ;; Also: CKO040 (K64R1, K64R2, K64R3)
    WaitClearToSend:
    bit Cia2PortB
    bvs Done
    bmi WaitClearToSend

    ;; DSR missing: <Status> becomes <STATUS_NO_DSR> alone, its other bits cleared; unlike the VIC-20's, this doesn't
    ;; stop sending.
    ;; Also: CKDSRX (K64R1, K64R2, K64R3)
    DsrError:
    lda #STATUS_NO_DSR
    sta Status

    ;; Carry clear.
    ;; Also: CKO100 (K64R1, K64R2, K64R3)
    Done:
    clc
    rts
.endproc

;; The full buffer's wait in <CharacterOut>: makes sure the sender is running, which empties the buffer, and tries
;; again.
;; In: Temporary1 = the byte
;; Also: BSOBAD (K64R1, K64R2, K64R3)
.proc WaitForRoom
    jsr CharacterOut::StartSending

    ; Falls into CharacterOut.
.endproc

;; CHROUT's work for device 2: puts <Temporary1> in the output buffer, waiting while the buffer is full, and starts
;; sending if nothing is being sent.
;;
;; The wait for room has no limit: it ends only as the NMI sends bytes, so with the buffer full and DSR or CTS
;; missing it lasts until they come back.
;; In: Temporary1 = the byte
;; Entry:
;;   StartSending = starts the sender unless it is running
;; Also: BSO232 (K64R1, K64R2, K64R3)
.proc CharacterOut
    ldy OutputEnd
    iny
    cpy OutputStart
    beq WaitForRoom
    sty OutputEnd
    dey
    lda Temporary1
    sta (OutputBuffer),y

    ;; Unless timer A's interrupt is on: sending.
    ;; Also: BSO100 (K64R1, K64R2, K64R3)
    StartSending:
    lda EnabledInterrupts
    lsr a                           ; timer A's interrupt into carry
    bcs Done

    ;; Starts timer A at the bit time, free-running, with its interrupt on, and the first byte. The timer is stopped and
    ;; loaded first, and started only once the byte is ready, so that its first tick doesn't come early.
    ;; Also: BSO110 (K64R1, K64R2, K64R3)
    StartSender:
    lda #CIA_TIMER_LOAD
    sta Cia2ControlA
    lda BitTime
    sta Cia2TimerA
    lda BitTime + 1
    sta Cia2TimerAHigh
    lda #CIA_INTERRUPTS_ON | CIA_INTERRUPT_TIMER_A
    jsr SwitchInterrupts
    jsr StartByte
    lda #CIA_TIMER_LOAD | CIA_TIMER_START
    sta Cia2ControlA

    ;; Returns.
    ;; Also: BSO120 (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; CHKIN's work for device 2: makes RS-232 the input, and turns the receiver on to wait for a start bit.
;;
;; With x-line handshaking and half duplex (<Command>'s bits 0 and 4), it needs DSR. If RTS is already low it is done,
;; without turning the receiver on; otherwise it waits for sending to end, drops RTS, waits for the carrier, and turns
;; the receiver on, without checking that it is off (<SwitchInterrupts> says what that does). Otherwise it turns the
;; receiver on unless it is already on, waiting or receiving.
;;
;; The carrier's wait tests <DATA_TERMINAL_READY>, bit 2, DTR, which is an output that OPEN raised, so it ends at
;; once; DCD, the carrier, is bit 4.
;; In: A = the device, 2
;; Out: InputDevice = A, carry = clear
;; Errors: Status = <STATUS_NO_DSR>, with carry still clear
;; Keeps: X, Y
;; Also: CKI232 (K64R1, K64R2, K64R3)
.proc SelectInput
    sta InputDevice
    lda Command
    lsr a
    bcc FullDuplex
    and #COMMAND_HALF_DUPLEX >> 1
    beq FullDuplex

    ; Negative = DSR, zero = RTS low.
    lda #REQUEST_TO_SEND
    bit Cia2PortB
    bpl SelectOutput::DsrError
    beq Done

    ;; Until nothing is being sent; then RTS dropped.
    ;; Also: CKI010 (K64R1, K64R2, K64R3)
    WaitOutputDone:
    lda EnabledInterrupts
    lsr a                           ; timer A's interrupt into carry
    bcs WaitOutputDone
    lda Cia2PortB
    and #<~REQUEST_TO_SEND
    sta Cia2PortB

    ;; Until the carrier, as the code tests it.
    ;; Also: CKI020 (K64R1, K64R2, K64R3)
    WaitCarrier:
    lda Cia2PortB
    and #DATA_TERMINAL_READY
    beq WaitCarrier

    ;; FLAG's interrupt on: the receiver waits for a start bit.
    ;; Also: CKI080 (K64R1, K64R2, K64R3)
    EnableStartBit:
    lda #CIA_INTERRUPTS_ON | CIA_INTERRUPT_FLAG
    clc
    jmp SwitchInterrupts

    ;; Turns the receiver on unless it is already on, waiting or receiving.
    ;; Also: CKI100 (K64R1, K64R2, K64R3)
    FullDuplex:
    lda EnabledInterrupts
    and #CIA_INTERRUPT_TIMER_B | CIA_INTERRUPT_FLAG
    beq EnableStartBit

    ;; Carry clear.
    ;; Also: CKI110 (K64R1, K64R2, K64R3)
    Done:
    clc
    rts
.endproc

;; CHRIN's and GETIN's work for device 2: the next byte from the input buffer, or 0 if it is empty, with
;; <STATUS_BUFFER_EMPTY> in <Status> saying which.
;; Out: A = the byte, or 0, Status = <STATUS_BUFFER_EMPTY> set for 0 and cleared for a byte
;; Keeps: X
;; Also: BSI232 (K64R1, K64R2, K64R3)
.proc CharacterIn
    lda Status
    ldy InputStart
    cpy InputEnd
    beq Empty
    and #<~STATUS_BUFFER_EMPTY
    sta Status
    lda (Rs232::InputBuffer),y
    inc InputStart
    rts

    ;; A = 0.
    ;; Also: BSI010 (K64R1, K64R2, K64R3)
    Empty:
    ora #STATUS_BUFFER_EMPTY
    sta Status
    lda #0
    rts
.endproc

;; Before the serial bus or the tape, whose timing its NMIs would upset: if any of RS-232's interrupts is on, waits
;; for it to finish sending and receiving, then turns its start bit's interrupt off, so that no new byte is received,
;; and clears <EnabledInterrupts>. The receiver stays off until a CHKIN turns it on again (<SelectInput>).
;; Keeps: A, X, Y
;; Also: RSP232 (K64R1, K64R2, K64R3)
.proc Pause
    pha
    lda EnabledInterrupts
    beq Done

    ;; Until timers A and B are idle: nothing being sent or received.
    ;; Also: RSPOFF (K64R1, K64R2, K64R3)
    WaitDone:
    lda EnabledInterrupts
    and #CIA_INTERRUPT_TIMER_A | CIA_INTERRUPT_TIMER_B
    bne WaitDone
    lda #CIA_INTERRUPT_FLAG         ; bit 7 clear: off
    sta Cia2InterruptControl
    lda #0
    sta EnabledInterrupts

    ;; Restores A.
    ;; Also: RSPOK (K64R1, K64R2, K64R3)
    Done:
    pla
    rts
.endproc

.endscope
