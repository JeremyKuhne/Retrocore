; retrocore: style=strict
;; The queues of characters ($52F6-$5427), whose records are at <QueueBuffer> in bank $E1.
;;
;; A queue keeps one place free, so that one that is full differs from one that is empty.

;; Puts a character in a queue.
;; In: A = the character
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: carry = set when the queue was full, and does not have it
;; Out: overflow = set when a quarter of the queue or less was free
;; Out: A = the character
;; Keeps: X, Y
.proc PutCharacter
    phx
    phy
    phb
    pha
    pha
    jsr CountFree
    .a16
    .i16
    bne HasRoom
    pla
    sec
    bra Return

    ;; X is the character.
    HasRoom:
    plx
    sep #%01000000
    pha
    lda a:QueueLength,y
    lsr a
    lsr a
    cmp 1,s
    pla
    bcs Store
    clv

    ;; Stores it with interrupts off, and zero page pointing at the buffer.
    Store:
    php
    sei
    phy
    jsr SwapPointer
    lda a:QueueIn,y
    tay
    txa
    sep #%00100000
    .a8
    sta [$00],y
    rep #%00100000
    .a16
    iny
    tya
    ply
    pha
    jsr SwapPointer
    pla
    cmp a:QueueLength,y
    bcc StorePlace
    lda #0

    ;; Keeps the next place, from the buffer's start again after its end.
    StorePlace:
    sta a:QueueIn,y
    plp
    clc
    txa

    ;; Returns the carry.
    Return:
    sep #%00110000
    .a8
    .i8
    plb
    ply
    plx
    rts
.endproc

;; Takes a character from a queue.
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: carry = set when there was one, A = the character
;; Out: overflow = set when the queue was a quarter full or less
;; Keeps: X, Y
.proc TakeCharacter
    phx
    phy
    phb
    jsr CountQueued
    .a16
    .i16
    beq Empty
    sep #%01000000
    pha
    lda a:QueueLength,y
    lsr a
    lsr a
    cmp 1,s
    pla
    bcs Take
    clv

    ;; Takes it with interrupts off, and zero page pointing at the buffer.
    Take:
    sec
    php
    sei
    jsr SwapPointer
    phy
    lda a:QueueOut,y
    tay
    lda [$00],y
    tax
    tya
    inc a
    ply
    pha
    jsr SwapPointer
    pla
    cmp a:QueueLength,y
    bcc StorePlace
    lda #0

    ;; Keeps the next place, from the buffer's start again after its end.
    StorePlace:
    sta a:QueueOut,y
    plp
    txa
    bra Return

    ;; There is none.
    Empty:
    clc

    ;; Returns the carry.
    Return:
    sep #%00110000
    .a8
    .i8
    plb
    ply
    plx
    rts
.endproc

;; Exchanges $00-$03 in zero page with a queue's address. A second call puts both back.
;; In: Y = the queue's place from <QueueBuffer>, 16-bit registers, data bank $E1
;; Keeps: X, Y
;; Uses: A
.proc SwapPointer
    .a16
    .i16
    lda a:QueueBuffer,y
    pha
    lda $00
    sta a:QueueBuffer,y
    pla
    sta $00
    lda a:QueueBuffer + 2,y
    pha
    lda $02
    sta a:QueueBuffer + 2,y
    pla
    sta $02
    rts
    .a8
    .i8
.endproc

;; Counts the characters in a queue.
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: A = the count, 16-bit registers, data bank $E1
;; Out: Y = the queue's place from <QueueBuffer>
;; Out: zero = set when it is empty
.proc CountQueued
    lda #.bankbyte(QueueBuffer)
    pha
    plb
    jsr FindQueue
    rep #%00110000
    .a16
    .i16
    lda a:QueueIn,y
    sec
    sbc a:QueueOut,y
    bcs Return
    adc a:QueueLength,y

    ;; Returns the count.
    Return:
    rts
    .a8
    .i8
.endproc

;; Counts a queue's free places, but for the one that stays free.
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: A = the count, 16-bit registers, data bank $E1
;; Out: Y = the queue's place from <QueueBuffer>
;; Out: zero = set when it is full
.proc CountFree
    jsr CountQueued
    .a16
    .i16
    sec
    sbc a:QueueLength,y
    eor #$FFFF
    rts
    .a8
    .i8
.endproc

;; Gives a port its buffers, unless it has them, and empties both queues.
;; In: X = the port's page
;; Keeps: X
;; Uses: A, Y
.proc PrepareQueues
    phx
    phb
    pea (.bankbyte(QueueBuffer)) * $0101
    plb
    plb
    clc
    jsr FindQueue
    lda a:BuffersMade,x
    bne Empty
    inc a:BuffersMade,x
    rep #%00110000
    .a16
    .i16
    phy
    jsr GetBufferMemory
    ply
    php
    bcc StoreInput

    ; No memory: the small buffers in bank $E1.
    ldx #.bankbyte(PrinterSmallBuffers)
    lda #.loword(PrinterSmallBuffers)
    cpy #0
    beq StoreInput
    lda #.loword(ModemSmallBuffers)

    ;; The input queue's buffer, and the output's after it.
    StoreInput:
    sta a:QueueBuffer,y
    txa
    sta a:QueueBuffer + 2,y
    plp
    lda #SMALL_BUFFER_SIZE
    bcs StoreLengths
    lda #BUFFER_SIZE

    ;; Both have the same length.
    StoreLengths:
    sta a:QueueLength,y
    sta a:QueueLength + QUEUE_RECORD,y
    clc
    adc a:QueueBuffer,y
    sta a:QueueBuffer + QUEUE_RECORD,y
    bcc StoreBank
    inx

    ;; The high word of the output's.
    StoreBank:
    txa
    sta a:QueueBuffer + QUEUE_RECORD + 2,y

    ;; Empties the queues.
    Empty:
    sep #%00110000
    .a8
    .i8
    plb
    plx
    clc
    jsr EmptyQueue
    sec
    jsr EmptyQueue
    rts
.endproc

;; Finds a queue's record.
;; In: X = the port's page
;; In: carry = set for the output queue, clear for the input's
;; Out: Y = the record's place from <QueueBuffer>
;; Keeps: A
.proc FindQueue
    xba
    lda #0
    bcc CheckPort
    lda #QUEUE_RECORD

    ;; The modem port's are after the printer port's two.
    CheckPort:
    cpx #MODEM_PORT
    bcc Return
    adc #2 * QUEUE_RECORD - 1

    ;; Returns the place.
    Return:
    tay
    xba
    rts
.endproc
