; retrocore: style=strict
;; The extended interface ($4F52-$50C5): calls with a list of parameters, for the mode bits, the buffers, the queues,
;; the interrupts and the chip itself.
;;
;; IIGSFR87's chapter 5 has the calls. Each list starts with its count of parameters, the call's code, and a word for
;; the result: 0, <ERROR_BAD_CALL> or <ERROR_BAD_COUNT>. Codes go in pairs. Below $10 the odd one, when
;; there is one, writes what the even one reads. From $10 to $17 the even one is the input queue's, and the odd one the
;; output's.

;; Does an extended call.
;; In: A, X, Y = the list's address, from its low byte to its bank
;; In: ExpansionRomSlot = the port's page
;; Out: carry = set for an error, with its number in the list's result
.proc ExtendedCall
    phb
    xba
    lda $00
    pha
    lda $01
    pha
    lda $02
    pha
    xba
    sta $00
    stx $01
    sty $02
    ldy #1
    lda [$00],y
    cmp #CALL_LIMIT
    bcs BadCall
    lsr a
    tax
    lda l:FIRMWARE_BANK + CallCounts,x
    ldy #0
    eor [$00],y
    bne BadCount

    ; The routine gets the carry for the odd code, X = the port's page and Y = its chip.
    lda l:FIRMWARE_BANK + CallRoutinesHigh,x
    pha
    lda l:FIRMWARE_BANK + CallRoutinesLow,x
    pha
    ldx ExpansionRomSlot
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    rts

    ;; Not the call's count.
    BadCount:
    lda #ERROR_BAD_COUNT
    bra StoreError

    ;; GetModeBits and SetModeBits: the port's four bytes of modes.
    ModeBitsCall:
    ldy #4
    lda LineModes,x
    bcc StoreLineModes
    lda [$00],y

    ;; Bits 0-7.
    StoreLineModes:
    sta LineModes,x
    sta [$00],y
    iny
    lda FlowModes,x
    bcc StoreFlowModes
    lda [$00],y

    ;; Bits 8-15.
    StoreFlowModes:
    sta FlowModes,x
    sta [$00],y
    iny
    lda PortState,x
    bcc StorePortState
    lda [$00],y

    ;; Bits 16-23.
    StorePortState:
    sta PortState,x
    sta [$00],y
    iny
    lda CommandState,x
    bcc StoreCommandState
    lda [$00],y

    ;; Bits 24-31.
    StoreCommandState:
    sta CommandState,x
    sta [$00],y

    ;; Returns no error.
    Success:
    clc
    lda #0
    bra StoreResult

    ;; No such call.
    BadCall:
    lda #ERROR_BAD_CALL

    ;; Returns an error.
    StoreError:
    sec

    ;; Stores the result, and puts everything back. ROM 03 returns it in A too.
    StoreResult:
    ldy #2
    sta [$00],y
.if ROM_VERSION = 3
    xba
.endif
    iny
    lda #0
    sta [$00],y
    pla
    sta $02
    pla
    sta $01
    pla
    sta $00
    plb
.if ROM_VERSION = 3
    xba
.endif
    rtl
.endproc

;; Each pair of calls' count of parameters, by the code over 2. The calls that do not exist have 0.
CallCounts:
    .byte 3, 0, 0, 3, 4, 3, 3, 0, 4, 4, 2, 4, 4

    ; Unused.
    .byte 0, 0, 0, 3, 3, 3, 3, 4, 0

;; The low byte of each pair's routine, less 1 for the rts that goes to it.
CallRoutinesLow:
    .lobytes ExtendedCall::ModeBitsCall - 1, ExtendedCall::BadCall - 1, ExtendedCall::BadCall - 1
    .lobytes PortStatusCall - 1, ChipRegisterCall - 1, HandshakeCall - 1
    .lobytes InterruptCall - 1, ExtendedCall::BadCall - 1, BufferCall::Get - 1
    .lobytes BufferCall - 1, FlushCall - 1, QueueStatusCall - 1
    .lobytes SendQueueCall - 1

;; The high byte of each pair's routine, as <CallRoutinesLow>.
CallRoutinesHigh:
    .hibytes ExtendedCall::ModeBitsCall - 1, ExtendedCall::BadCall - 1, ExtendedCall::BadCall - 1
    .hibytes PortStatusCall - 1, ChipRegisterCall - 1, HandshakeCall - 1
    .hibytes InterruptCall - 1, ExtendedCall::BadCall - 1, BufferCall::Get - 1
    .hibytes BufferCall - 1, FlushCall - 1, QueueStatusCall - 1
    .hibytes SendQueueCall - 1

;; SetInBuffer and SetOutBuffer, an even and an odd code: a program's buffer for a queue, which starts empty. The code
;; in <CallRoutinesLow> for GetInBuffer and GetOutBuffer is <BufferCall::Get>.
;; In: carry = set for the output's
;; In: X = the port's page
;; Entry:
;;   Get = gives the buffer's address and length, and changes nothing
.proc BufferCall
    jsr EmptyQueue
    sep #%01000000
    bra Copy

    ;; Reads them.
    Get:
    clv
    jsr FindQueue

    ;; Overflow set writes the queue's six bytes, and clear reads them.
    Copy:
    tyx
    ldy #4

    ;; Copies a byte.
    CopyByte:
    lda QueueBuffer,x
    bvc Store
    lda [$00],y

    ;; Stores it in both places.
    Store:
    sta QueueBuffer,x
    sta [$00],y
    inx
    iny
    cpy #10
    bcc CopyByte
    jmp ExtendedCall::Success
.endproc

;; Empties a queue.
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: Y = the queue's place from <QueueBuffer>
;; Uses: A
.proc EmptyQueue
    jsr FindQueue
    phx
    tyx
    rep #%00100000
    .a16
    lda #0
    sta QueueOut,x
    sta QueueIn,x
    sep #%00100000
    .a8
    plx
    rts
.endproc

;; FlushInQueue and FlushOutQueue.
;; In: carry = set for the output's
;; In: X = the port's page
.proc FlushCall
    jsr EmptyQueue
    jmp ExtendedCall::Success
.endproc

;; InQStatus and OutQStatus: the characters in the input queue or the room in the output's, and the ticks since the
;; last character came.
;; In: carry = set for the output's
;; In: X = the port's page
.proc QueueStatusCall
    bcs Output
    jsr CountQueued
    bra Store

    ;; The output queue's room.
    Output:
    jsr CountFree

    ;; Stores the count, with 16-bit registers.
    Store:
    .a16
    .i16
    ldy #4
    sta [$00],y
    iny
    iny
    lda TickCount
    cpx #MODEM_PORT
    bcc StoreTicks
    inx

    ;; Stores the ticks.
    StoreTicks:
    sec
    sbc LastTick,x
    sta [$00],y
    sep #%00110000
    .a8
    .i8
    jmp ExtendedCall::Success
.endproc

;; GetIntInfo and SetIntInfo: the kinds of interrupt that have come for the program's completion routine, or those that
;; it wants to hear of, and that routine's address.
;;
;; For kinds that are changes of the line's inputs, SetIntInfo means to have the chip interrupt for them. But it pulls
;; them into the data bank, so the chip's register is written in that bank, where the chip is only by chance.
;; In: carry = set for SetIntInfo
;; In: X = the port's page
;; In: Y = the port's chip
.proc InterruptCall
    phy
    phx
    php
    ldy #8
    lda #3
    cpx #PRINTER_PORT
    beq HaveJump
    lda #7

    ;; X goes down the address of the port's jump, and Y down the list's.
    HaveJump:
    tax

    ;; Copies a byte of the address, with the caller's carry.
    CopyAddress:
    plp
    php
    lda [$00],y
    bcs Store
    lda CompletionJumps,x

    ;; Stores it in both places.
    Store:
    sta [$00],y
    sta CompletionJumps,x
    dex
    dey
    cpy #6
    bpl CopyAddress
    lda #JML_OPCODE
    sta CompletionJumps,x
    plp
    plx
    bcs Set
    ply
    lda SeenInterrupts,x
    jmp HandshakeCall::ReturnWord

    ;; Keeps the kinds, and writes the chip's register for changes in the wrong bank.
    Set:
    ldy #4
    lda [$00],y
    sta WantedInterrupts,x
    and #SCC_CHANGES_ALLOWED
    ply
    pha
    lda #SCC_CHANGES
    tax
    jsr ReadRegister
    ora 1,s
    plb
    jmp HandshakeCall::WriteChip
.endproc
