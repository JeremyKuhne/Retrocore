;; THE PERIPHERALS' HANDLERS ($E739-$E95B)
;;
;; A peripheral on the serial bus can bring its own handler. At power-up the OS asks, with the type 3 poll, whether
;; anyone is there; each peripheral answers in turn, and its handler loads at MEMLO. An OPEN asks, with the type 4 poll,
;; for the device's letter (<CIO_POLL_DEVICE>). The handlers make a chain from CHLINK, by a link in each one's header,
;; and a warm start starts each again. A header is a handler's table of vectors, then:
;;
;; - $0F: the checksum of the header's first 18 bytes, itself included, as <HANDLER_CHECKSUM> adds them.
;; - $10-$11: the handler's size, which goes on MEMLO; 0 for one that isn't counted there.
;; - $12-$13: the next handler's address, 0 at the end of the chain.
;;
;; The XL Addendum's section 4 describes the polls.

HANDLER_SUM = $0F                   ;; the offset of a loaded handler's header's checksum
HANDLER_SIZE = $10                  ;; the offset of a loaded handler's size
HANDLER_LINK = $12                  ;; the offset of the next handler's address
HANDLER_CHAIN = CHLINK - HANDLER_LINK ;; where the chain starts, as if CHLINK were the link of a handler here
SETVBV_REV_A = $E912                ;; <SET_VBLANK_VECTOR>'s address in rev. A
SIO_REV_B = $E959                   ;; <SIO_MAIN>'s address in rev. B

HANDLER_POLL_ID = $4F               ;; the bus ID of a poll of everyone
HANDLER_POLL_COMMAND = $40          ;; the command of every poll
HANDLER_POLL_RESET = $4F            ;; the auxiliary bytes that make every peripheral answer again
HANDLER_POLL_NULL = $4E             ;; the auxiliary bytes that ask for nothing, to start the peripherals' counts again
HANDLER_READ_COMMAND = $26          ;; the command that reads a block of a handler, whose number is in auxiliary byte 1
HANDLER_BLOCK_SIZE = 128            ;; the bytes in a block
HANDLER_TIMEOUT = 30                ;; the polls' and reads' timeout, in seconds
HANDLER_ZERO_PAGE = $80             ;; where a handler's zero-page variables go

;; Starts the peripherals' handlers: at power-up, those the peripherals load in answer to the poll; on a warm start,
;; those on the chain, up to the first with a bad checksum.
;; Uses: A, X, Y, ZCHAIN, MEMLO, DDEVIC..DAUX2, TEMP1, TEMP2, TEMP3
;; See: <COLD_START>, <HANDLER_ADD>
HANDLER_INITIALIZE:
    lda WARMST
    beq HANDLER_COLD
    lda #<HANDLER_CHAIN
    sta ZCHAIN
    lda #>HANDLER_CHAIN
    sta ZCHAIN+1
HANDLER_WARM_LOOP:
    ldy #HANDLER_LINK
    clc
    lda (ZCHAIN),y
    tax
    iny
    adc (ZCHAIN),y
    beq HANDLER_INITIALIZE_DONE     ; the end, when the link's two bytes add up to 0
    lda (ZCHAIN),y
    sta ZCHAIN+1
    stx ZCHAIN
    jsr HANDLER_CHECKSUM
    bne HANDLER_INITIALIZE_DONE
    jsr HANDLER_WARM_START
    bcs HANDLER_INITIALIZE_DONE
    bcc HANDLER_WARM_LOOP           ; always
HANDLER_COLD:
    lda #$00                        ; no handlers
    sta CHLINK
    sta CHLINK+1
    lda #HANDLER_POLL_RESET
    bne HANDLER_POLL_SEND           ; always
HANDLER_POLL:
    lda #$00                        ; is anyone there?
    tay
    jsr HANDLER_SEND_POLL
    bpl HANDLER_POLL_ANSWERED
HANDLER_INITIALIZE_DONE:
    rts
HANDLER_POLL_ANSWERED:
    clc                             ; DVSTAT = the size, then the bus ID to load from
    lda MEMLO
    adc DVSTAT
    sta TEMP1
    lda MEMLO+1
    adc DVSTAT+1
    sta TEMP1+1
    sec
    lda MEMTOP
    sbc TEMP1
    lda MEMTOP+1
    sbc TEMP1+1
    bcs HANDLER_POLL_LOAD
HANDLER_POLL_REJECT:
    lda #HANDLER_POLL_NULL          ; no room, or a bad handler: go on to the next peripheral
HANDLER_POLL_SEND:
    tay
    jsr HANDLER_SEND_POLL
    jmp HANDLER_POLL
HANDLER_POLL_LOAD:
    lda DVSTAT+2                    ; load it at MEMLO
    ldx MEMLO
    stx DVSTAT+2
    ldx MEMLO+1
    stx DVSTAT+3
    jsr HANDLER_LOAD
    bmi HANDLER_POLL_REJECT
    sec                             ; add its size to MEMLO
    jsr HANDLER_ADD
    bcs HANDLER_POLL_REJECT
    bcc HANDLER_POLL                ; always

;; Sends a poll on the serial bus.
;; In: A, Y = the auxiliary bytes: 0 and 0 for the type 3 poll, and a device's letter and number for the type 4
;; Out: Y = the status, negative when no peripheral answers; DVSTAT = the size, the bus ID and the revision
;; Uses: A, X
;; See: <SIOV>
HANDLER_SEND_POLL:
    pha
    ldx #HANDLER_POLL_DCB_SIZE-1
HANDLER_SEND_POLL_LOOP:
    lda HANDLER_POLL_DCB,x
    sta DDEVIC,x
    dex
    bpl HANDLER_SEND_POLL_LOOP
    sty DAUX2
    pla
    sta DAUX1
    jmp SIOV

;; The device control block for a poll, DDEVIC to DBYTHI.
HANDLER_POLL_DCB:
    .byte HANDLER_POLL_ID, 1, HANDLER_POLL_COMMAND, DCB_RECEIVE
    .word DVSTAT
    .byte HANDLER_TIMEOUT, $00
    .word 4                         ; the answer's four bytes
HANDLER_POLL_DCB_SIZE = * - HANDLER_POLL_DCB ;; the bytes in <HANDLER_POLL_DCB>

;; Loads a peripheral's handler from the serial bus, in blocks of 128 bytes.
;; In: A = the bus ID to load it from, DVSTAT+2 = where it goes (2 bytes), made even
;; Out: Y = the status, RUNADR = where it runs, as <LOAD_RELOCATABLE> returns
;; Uses: A, X, TEMP1, TEMP2, TEMP3, CASBUF
;; See: <LOAD_RELOCATABLE>, <HANDLER_GET_BYTE>
HANDLER_LOAD:
    sta TEMP2                       ; the bus ID
    ldx #0
    stx TEMP1                       ; the next block
    dex
    stx TEMP3                       ; no byte is left in the buffer
    lda DVSTAT+2
    ror A
    bcc HANDLER_LOAD_ADDRESS        ; even already
    inc DVSTAT+2
    bne HANDLER_LOAD_ADDRESS
    inc DVSTAT+3
HANDLER_LOAD_ADDRESS:
    lda DVSTAT+2
    sta LOADAD
    lda DVSTAT+3
    sta LOADAD+1
    lda #<HANDLER_GET_BYTE
    sta GBYTEA
    lda #>HANDLER_GET_BYTE
    sta GBYTEA+1
    lda #HANDLER_ZERO_PAGE
    sta ZLOADA
    jmp LOAD_RELOCATABLE

;; The loader's byte routine: gets the next byte of a peripheral's handler, reading a block when the buffer is empty.
;; Out: A = the byte, carry = set when the block can't be read
;; Uses: X, Y, TEMP1, TEMP3
;; See: <GBYTEA>
HANDLER_GET_BYTE:
    ldx TEMP3                       ; $80-$FF in the buffer, which ends at $00
    inx
    stx TEMP3
    beq HANDLER_GET_BYTE_BLOCK
HANDLER_GET_BYTE_BUFFERED:
    ldx TEMP3
    lda CASBUF - HANDLER_BLOCK_SIZE,x
    clc
    rts
HANDLER_GET_BYTE_BLOCK:
    lda #$80
    sta TEMP3
    jsr HANDLER_READ_BLOCK
    bpl HANDLER_GET_BYTE_BUFFERED
    sec
    rts

;; Reads a handler's next block into CASBUF.
;; In: TEMP1 = the block's number, TEMP2 = the bus ID
;; Out: Y = the status, negative = an error, TEMP1 = the next block's number
;; Uses: A, X
HANDLER_READ_BLOCK:
    ldx #HANDLER_READ_DCB_SIZE-1
HANDLER_READ_BLOCK_LOOP:
    lda HANDLER_READ_DCB,x
    sta DDEVIC,x
    dex
    bpl HANDLER_READ_BLOCK_LOOP
    ldx TEMP1
    stx DAUX1
    inx
    stx TEMP1
    lda TEMP2
    sta DDEVIC
    jmp SIOV

;; The device control block to read a handler's block, DDEVIC to DAUX2.
HANDLER_READ_DCB:
    .byte $00, 1, HANDLER_READ_COMMAND, DCB_RECEIVE ; the bus ID goes in the first
    .word CASBUF
    .byte HANDLER_TIMEOUT, $00
    .word HANDLER_BLOCK_SIZE
    .byte 0, 0                      ; the block's number goes in the first
HANDLER_READ_DCB_SIZE = * - HANDLER_READ_DCB ;; the bytes in <HANDLER_READ_DCB>
.if OS_1200XL_FIRST

.include "HandlerChecksum.asm"
.endif

;; Finds the handler on the chain that links to an address.
;; In: A = the address's high byte, Y = its low byte; both 0 to find the last
;; Out: ZCHAIN = the handler before it, or HANDLER_CHAIN; A, X = the address again; carry = clear
;; Uses: A, X, Y, TEMP1, TEMP2
;; Errors: carry = set when it isn't on the chain, or a handler's checksum is bad
HANDLER_FIND:
    sty TEMP1
    sta TEMP2
    lda #<HANDLER_CHAIN
    sta ZCHAIN
    lda #>HANDLER_CHAIN
    sta ZCHAIN+1
HANDLER_FIND_LOOP:
    ldy #HANDLER_LINK
    lda (ZCHAIN),y
    tax
    iny
    lda (ZCHAIN),y
    cmp TEMP2
    bne HANDLER_FIND_LINK
    cpx TEMP1
    bne HANDLER_FIND_LINK
    clc
    rts
HANDLER_FIND_LINK:
    cmp #$00
    bne HANDLER_FIND_NEXT
    cpx #$00
    bne HANDLER_FIND_NEXT
HANDLER_FIND_FAILED:
    sec                             ; the end of the chain
    rts
HANDLER_FIND_NEXT:
    stx ZCHAIN
    sta ZCHAIN+1
    jsr HANDLER_CHECKSUM
    bne HANDLER_FIND_FAILED
    beq HANDLER_FIND_LOOP           ; always

;; Starts a handler already on the chain again, on a warm start, and adds its size to MEMLO.
;;
;; When the handler's start fails, <HANDLER_REMOVE> gets the address in DVSTAT+2, which a warm start doesn't set.
;; In: ZCHAIN = the handler
;; Out: carry = set when it failed
;; See: <HANDLER_ADD>
HANDLER_WARM_START:
    sec
    php
    bcs HANDLER_START               ; always

;; PHINIV: puts a handler that a program has loaded on the chain, and starts it.
;; In: A = the handler's address's high byte, Y = its low byte, carry = set to add its size to MEMLO
;; Out: carry = set when it failed; it is off the chain again only if <HANDLER_REMOVE> allows it
;; See: <PHINIV>
HANDLER_ADD_AT:
    sta DVSTAT+3
    sty DVSTAT+2

;; Puts a handler at the end of the chain, starts it, and gives its header its checksum.
;; In: DVSTAT+2 = the handler (2 bytes), carry = set to add its size to MEMLO, or clear to zero its size
;; Out: carry = set when the chain is bad or the handler's initialization failed, after which it is off
;;   the chain again only if <HANDLER_REMOVE> allows it
;; Uses: A, X, Y, ZCHAIN, MEMLO, TEMP1, TEMP2
;; Entry: HANDLER_START = starts the handler at ZCHAIN, with the carry pushed as this has it
HANDLER_ADD:
    php
    lda #$00
    tay
    jsr HANDLER_FIND                ; the last on the chain
    bcs HANDLER_START_FAILED
    ldy #HANDLER_LINK               ; link it to this one
    lda DVSTAT+2
    sta (ZCHAIN),y
    tax
    iny
    lda DVSTAT+3
    sta (ZCHAIN),y
    stx ZCHAIN
    sta ZCHAIN+1
    lda #$00                        ; and this one to nothing
    sta (ZCHAIN),y
    dey
    sta (ZCHAIN),y
HANDLER_START:
    jsr HANDLER_CALL_INIT
    bcc HANDLER_STARTED
    lda DVSTAT+3
    ldy DVSTAT+2
    jsr HANDLER_REMOVE
HANDLER_START_FAILED:
    plp
    sec
    rts
HANDLER_STARTED:
    plp
    bcs HANDLER_RESERVE
    lda #$00
    ldy #HANDLER_SIZE
    sta (ZCHAIN),y
    iny
    sta (ZCHAIN),y

;; Adds a handler's size to MEMLO, and gives its header its checksum.
;; In: ZCHAIN = the handler
;; Out: carry = clear
;; Uses: A, Y
HANDLER_RESERVE:
    clc
    ldy #HANDLER_SIZE
    lda MEMLO
    adc (ZCHAIN),y
    sta MEMLO
    iny
    lda MEMLO+1
    adc (ZCHAIN),y
    sta MEMLO+1
    ldy #HANDLER_SUM
    lda #$00
    sta (ZCHAIN),y
    jsr HANDLER_CHECKSUM
    ldy #HANDLER_SUM
    sta (ZCHAIN),y
    clc
    rts

;; Calls a handler's initialization, the JMP in its table.
;; In: ZCHAIN = the handler
;; Out: carry = set when it failed
;; Uses: A, X, Y, TEMP1
HANDLER_CALL_INIT:
    clc
    lda ZCHAIN
    adc #HANDLER_INIT
    sta TEMP1
    lda ZCHAIN+1
    adc #$00
    sta TEMP1+1
    jmp (TEMP1)

.if OS_1200XL_FIRST
.include "HandlerNames.asm"
.else
; At rev. A's address of SETVBV's routine, for programs that call it there, as rev. B has it too.
    .assert * = SETVBV_REV_A, "The JMP is at rev. A's address."
    jmp SET_VBLANK_VECTOR
.endif

;; PHUNLV: takes a handler off the chain.
;;
;; Except during a cold start, only a handler whose size is 0 can go, as the memory of the others is below MEMLO.
;; In: A = the handler's address's high byte, Y = its low byte
;; Out: carry = set when it isn't on the chain, can't go or has a bad checksum
;; Uses: A, X, Y, ZCHAIN, TEMP1, TEMP2
;; See: <PHUNLV>
HANDLER_REMOVE:
    jsr HANDLER_FIND
    bcs HANDLER_REMOVE_FAILED
    tay
    lda ZCHAIN                      ; the one before it
    pha
    lda ZCHAIN+1
    pha
    stx ZCHAIN
    sty ZCHAIN+1
    lda COLDST
    bne HANDLER_REMOVE_UNLINK       ; still starting up
    ldy #HANDLER_SIZE
    clc
    lda (ZCHAIN),y
    iny
    adc (ZCHAIN),y
    bne HANDLER_REMOVE_REFUSED
    jsr HANDLER_CHECKSUM
    bne HANDLER_REMOVE_REFUSED
HANDLER_REMOVE_UNLINK:
    ldy #HANDLER_LINK               ; its link goes to the one before it
    lda (ZCHAIN),y
    tax
    iny
    lda (ZCHAIN),y
    tay
    pla
    sta ZCHAIN+1
    pla
    sta ZCHAIN
    tya
    ldy #HANDLER_LINK+1
    sta (ZCHAIN),y
    dey
    txa
    sta (ZCHAIN),y
    clc
    rts
HANDLER_REMOVE_REFUSED:
    pla
    pla
HANDLER_REMOVE_FAILED:
    sec
    rts
.if OS_1200XL_FIRST = 0

    .byte $00, $00                  ; unused

; SIO's entry at the address of rev. B's SIO_MAIN, for programs that call it there.
    .assert * = SIO_REV_B, "The JMP is at rev. B's address."
.if OS_1200XL
    jmp SIO_MAIN
.else
    jmp PARALLEL_SIO_ENTRY
.endif
.endif
