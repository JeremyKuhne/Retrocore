;; THE PARALLEL BUS'S DEVICES ($C8FC-$CA56)
;;
;; The expansion connector takes devices with ROM and registers of their own. A bit of PDVREG selects each of up to
;; eight, which then puts its ROM at $D800-$DFFF in place of the floating point package. The OS starts each device at
;; power-up; offers each SIO call to them before the serial bus; calls the one whose interrupt line is active, through
;; VPIRQ; and has a CIO handler, at GPDVV, that offers each call to every device in turn. A device takes a call by
;; returning with carry set. SHPDVS keeps a copy of PDVREG, which can't be read back.
;;
;; Before them is the self-test's entry, and after them CIO's loading of a peripheral's handler on its first use. The
;; XL Addendum doesn't cover the bus; the names of the variables are from "Mapping the Atari"'s XL appendix.

PARALLEL_DEVICES = 8                ;; the devices the bus takes, a bit each in PDVREG and PDVMSK
PARALLEL_ID_VALUE = $80             ;; what a device's ROM holds at <PARALLEL_ID>
PARALLEL_ID_2_VALUE = $91           ;; what a device's ROM holds at <PARALLEL_ID_2>

; The start of a device's ROM.

PARALLEL_ID = $D803                 ;; the first of the two bytes that mark a device's ROM, $80
PARALLEL_SIO = $D805                ;; a JMP to the device's SIO routine, which returns carry set when it took the call
PARALLEL_INTERRUPT = $D808          ;; a JMP to the device's interrupt routine
PARALLEL_ID_2 = $D80B               ;; the second of the bytes that mark a device's ROM, $91
PARALLEL_VECTORS = $D80D            ;; the device's CIO routines, addresses less 1, as a handler's table
PARALLEL_DEVICE_INIT = $D819        ;; a JMP to the device's initialization

;; Runs the self-test: puts its ROM at $5000 and starts it. RESET leaves it by a cold start.
;; See: <PUPDIV>, <SELF_TEST_START>
SELF_TEST:
    lda #$FF
    sta COLDST
    lda PORTB
    and #~PORTB_SELF_TEST_OFF & $FF
    sta PORTB
    jmp SLFTSV

;; Starts each device on the parallel bus: selects it, looks for its ROM's marks and calls its initialization, which
;; sets its bit in PDVMSK, and in PDIMSK when it interrupts.
;; Out: PDVREG = SHPDVS = 0
;; Uses: A, X, Y
;; See: <INIT_OS>
PARALLEL_INIT:
    lda #$01
    sta SHPDVS
PARALLEL_INIT_LOOP:
    lda SHPDVS
    sta PDVREG
    lda PARALLEL_ID
    cmp #PARALLEL_ID_VALUE
    bne PARALLEL_INIT_NEXT
    lda PARALLEL_ID_2
    cmp #PARALLEL_ID_2_VALUE
    bne PARALLEL_INIT_NEXT
    jsr PARALLEL_DEVICE_INIT
PARALLEL_INIT_NEXT:
    asl SHPDVS
    bne PARALLEL_INIT_LOOP
    lda #$00
    sta PDVREG
    rts

;; SIO, for SIOV: offers the call to each device on the parallel bus, and does it on the serial bus when none takes it.
;; In: DDEVIC..DAUX2 = the device control block
;; Out: Y = the status, as in DSTATS; negative = set for an error
;; Uses: A, X, CRITIC, SHPDVS
;; Keeps: DUNIT
;; See: <SIOV>, <SIO_MAIN>
PARALLEL_SIO_ENTRY:
    lda #$01
    sta a:CRITIC
    lda DUNIT
    pha
    lda PDVMSK
    beq PARALLEL_SIO_SERIAL         ; no devices
    ldx #PARALLEL_DEVICES
PARALLEL_SIO_LOOP:
    jsr PARALLEL_SELECT_NEXT
    beq PARALLEL_SIO_SERIAL         ; no more devices
    txa
    pha
    jsr PARALLEL_SIO
    pla
    tax
    bcc PARALLEL_SIO_LOOP           ; not this device's
    lda #$00
    sta SHPDVS
    sta PDVREG
    beq PARALLEL_SIO_DONE           ; always
PARALLEL_SIO_SERIAL:
    jsr SIO_MAIN
PARALLEL_SIO_DONE:
    pla
    sta DUNIT
    lda #$00
    sta a:CRITIC
    sty DSTATS
    ldy DSTATS                      ; for the flags
    rts

;; The parallel bus's interrupt handler, VPIRQ's default: selects the device whose bit is set, calls its interrupt
;; routine, and selects again the one that was in use.
;;
;; <IRQ_HANDLER> jumps here with A and X pushed.
;; In: A = the interrupting devices' bits
;; Calls: PARALLEL_INTERRUPT
;; See: <VPIRQ>, <IRQ_HANDLER>
PARALLEL_IRQ:
    ldx #PARALLEL_DEVICES
PARALLEL_IRQ_FIND:
    ror A
    bcs PARALLEL_IRQ_FOUND
    dex
    bne PARALLEL_IRQ_FIND
PARALLEL_IRQ_FOUND:
    lda SHPDVS
    pha
    lda PARALLEL_MASKS-1,x
    sta SHPDVS
    sta PDVREG
    jsr PARALLEL_INTERRUPT
    pla
    sta SHPDVS
    sta PDVREG
    pla
    tax
    pla
    rti

; The parallel bus's CIO handler, whose table is <GPDVV>. Each routine offers the call to the devices with the offset in
; Y of the high byte of the matching routine's address in their tables.

;; The parallel handler's OPEN.
;; See: <PARALLEL_HANDLER>
PARALLEL_OPEN:
    ldy #HANDLER_OPEN+1
    jmp PARALLEL_HANDLER

;; The parallel handler's CLOSE.
;; See: <PARALLEL_HANDLER>
PARALLEL_CLOSE:
    ldy #HANDLER_CLOSE+1
    jmp PARALLEL_HANDLER

;; The parallel handler's GET BYTE.
;; See: <PARALLEL_HANDLER>
PARALLEL_GET:
    ldy #HANDLER_GET+1
    jmp PARALLEL_HANDLER

;; The parallel handler's PUT BYTE.
;; See: <PARALLEL_HANDLER>
PARALLEL_PUT:
    ldy #HANDLER_PUT+1
    jmp PARALLEL_HANDLER

;; The parallel handler's STATUS.
;; See: <PARALLEL_HANDLER>
PARALLEL_STATUS:
    ldy #HANDLER_STATUS+1
    jmp PARALLEL_HANDLER

;; The parallel handler's SPECIAL.
;; See: <PARALLEL_HANDLER>
PARALLEL_SPECIAL:
    ldy #HANDLER_SPECIAL+1
    jmp PARALLEL_HANDLER

;; Selects the next device in PDVMSK, from the lowest bit up, or none when there are no more.
;; In: X = the number after the device to look at first
;; Out: X = the device's number, 7 for the lowest bit; zero = set when there are no more
;; Uses: A
;; Keeps: Y
PARALLEL_SELECT_NEXT:
    dex
    bpl PARALLEL_SELECT_TEST
    lda #$00
    sta SHPDVS
    sta PDVREG
    rts
PARALLEL_SELECT_TEST:
    lda PDVMSK
    and PARALLEL_MASKS,x
    beq PARALLEL_SELECT_NEXT
    sta SHPDVS
    sta PDVREG
    rts

;; Calls the selected device's CIO routine, by pushing its address, less 1, and returning to it.
;; In: Y = the offset of its address's high byte, PPTMPA = the byte for it, PPTMPX = the IOCB's offset
;; Out: what the routine returns: carry = set when it took the call, A = the byte, Y = the status
PARALLEL_CALL:
    lda PARALLEL_VECTORS,y
    pha
    dey
    lda PARALLEL_VECTORS,y
    pha
    lda PPTMPA
    ldx PPTMPX
    ldy #FNCNOT
    rts

;; Offers a CIO call to each device on the parallel bus in turn, until one takes it.
;; In: Y = the offset of the routine's address's high byte in a device's table, A = the byte for a PUT BYTE, X = the
;;   IOCB's offset
;; Out: Y = the status, A = the byte for a GET BYTE
;; Uses: X, PPTMPA, PPTMPX, CRITIC (kept)
;; Errors: Y = NONDEV when no device takes it
PARALLEL_HANDLER:
    sta PPTMPA
    stx PPTMPX
    lda a:CRITIC
    pha
    lda #$01
    sta a:CRITIC
    ldx #PARALLEL_DEVICES
PARALLEL_HANDLER_LOOP:
    jsr PARALLEL_SELECT_NEXT
    beq PARALLEL_HANDLER_NONE
    txa
    pha
    tya
    pha
    jsr PARALLEL_CALL
    bcc PARALLEL_HANDLER_NEXT       ; not this device's
    sta PPTMPA
    pla
    pla
    jmp PARALLEL_HANDLER_DONE
PARALLEL_HANDLER_NONE:
    ldy #NONDEV
PARALLEL_HANDLER_DONE:
    lda #$00
    sta SHPDVS
    sta PDVREG
    pla
    sta a:CRITIC
    lda PPTMPA
    sty PPTMPX
    ldy PPTMPX                      ; for the flags
    rts
PARALLEL_HANDLER_NEXT:
    pla
    tay
    pla
    tax
    bcc PARALLEL_HANDLER_LOOP       ; always

;; The bit in PDVREG of each device, by its number in <PARALLEL_SELECT_NEXT>.
PARALLEL_MASKS:
    .byte $80, $40, $20, $10, $08, $04, $02, $01

;; Loads the handler that a type 4 poll found at OPEN, puts it on the chain, and opens the device with it.
;;
;; CIO comes here on an open IOCB's first use, when HNDLOD allows loading: <CIO_POLL_DEVICE> left the handler's serial
;; bus address in ICAX4 and the device's letter in ICAX3.
;; In: ICIDNO = the IOCB's offset, ICHIDZ..ICAX2Z = the IOCB
;; Out: Y = the status, as an OPEN's
;; Errors: Y = NONDEV when it doesn't load or start, or isn't then in HATABS
;; See: <CIO_POLL_DEVICE>, <HANDLER_LOAD>, <HANDLER_ADD>
LOAD_OPEN_HANDLER:
    ldx a:ICIDNO
    lda ICAX4,x
    jsr HANDLER_LOAD
    bcs LOAD_OPEN_HANDLER_FAILED
    clc                             ; its size isn't added to MEMLO
    jsr HANDLER_ADD
    bcs LOAD_OPEN_HANDLER_FAILED
    ldx a:ICIDNO
    lda ICAX3,x
    jsr CIO_FIND_NAME
    bcs LOAD_OPEN_HANDLER_FAILED
    ldx a:ICIDNO
    sta ICHID,x
    sta ICHIDZ
    lda #COPN
    sta ICCOMT
    jmp CIO_OPEN_HANDLER
LOAD_OPEN_HANDLER_FAILED:
    jmp CIO_NO_DEVICE
