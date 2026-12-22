;; ADDING HANDLERS' NAMES, AND LOADING THEM ON THEIR FIRST USE ($EEBC-$EF6D)
;;
;; PENTV's routine, which adds a handler to HATABS; the type 4 poll, which CIO sends for an OPEN of a device that HATABS
;; doesn't have; and the PUT BYTE that the IOCB has until its handler is loaded.

HATABS_LAST_ENTRY = $21             ;; the last entry's offset; its third byte is PUPBT1, on these machines
HANDLER_NAME_NO_ROOM = $FF          ;; Y when HATABS is full
CIO_IOCBS_END = IOCB_SIZE * IOCB_COUNT ;; the offset after the last IOCB
CIO_PUT_COPY_SIZE = ICAX2Z + 1 - ICHIDZ ;; the bytes of an IOCB that a PUT BYTE copies to the zero-page IOCB

;; PENTV: adds a device's letter and its handler's table to HATABS.
;; In: X = the letter, A = the table's address's high byte, Y = its low byte
;; Out: carry = clear when it was added, with A as it was and Y = the letter
;; Uses: X, Y
;; Errors: carry = set with X = the offset of the address in the entry that has the letter already; carry = set,
;;   Y = HANDLER_NAME_NO_ROOM when the table is full
;; See: <PENTV>, <HATABS>
HANDLER_NAME_ENTER:
    pha
    tya
    pha
    txa
    ldx #0
HANDLER_NAME_FIND:
    cmp HATABS,x
    beq HANDLER_NAME_EXISTS
    inx
    inx
    inx
    cpx #HATABS_LAST_ENTRY+1
    bmi HANDLER_NAME_FIND
    ldx #0
    tay
    lda #$00
HANDLER_NAME_FREE:
    cmp HATABS,x
    beq HANDLER_NAME_STORE
    inx
    inx
    inx
    cpx #HATABS_LAST_ENTRY+1
    bmi HANDLER_NAME_FREE
    pla
    pla
    ldy #HANDLER_NAME_NO_ROOM
    sec
    rts
HANDLER_NAME_EXISTS:
    pla
    tay
    pla
    inx
    sec
    rts
HANDLER_NAME_STORE:
    tya
    sta HATABS,x
    pla
    sta HATABS+1,x
    pla
    sta HATABS+2,x
    clc
    rts

;; Asks the serial bus, with the type 4 poll, for a device that HATABS doesn't have, and opens the IOCB for it when one
;; answers, until its handler is loaded.
;;
;; The IOCB gets CIO_POLLED for its handler, <CIO_PUT_LOAD_HANDLER> for its PUT BYTE, the letter in ICAX3 and the bus ID
;; to load the handler from in ICAX4.
;; In: ICBALZ/ICBAHZ = the device's name, ICDNOZ = the device's number, ICIDNO = the IOCB's offset
;; Out: Y = SUCCES
;; Uses: A, X, DVSTAT
;; Errors: Y = NONDEV when nothing answers
;; See: <HANDLER_SEND_POLL>, <LOAD_OPEN_HANDLER>
CIO_POLL_DEVICE:
    ldy #0
    lda (ICBALZ),y
    ldy ICDNOZ
    jsr HANDLER_SEND_POLL
    bpl CIO_POLL_DEVICE_ANSWERED
    ldy #NONDEV
    rts
CIO_POLL_DEVICE_ANSWERED:
    lda #CIO_POLLED
    sta ICHIDZ
    lda #<(CIO_PUT_LOAD_HANDLER-1)
    sta ICPTLZ
    lda #>(CIO_PUT_LOAD_HANDLER-1)
    sta ICPTHZ
    lda DVSTAT+2
    ldx a:ICIDNO
    sta ICAX4,x
    ldy #0
    lda (ICBALZ),y
    sta ICAX3,x
    ldy #SUCCES
    rts

;; The PUT BYTE of an IOCB whose handler isn't loaded, for programs that call it through ICPTL and ICPTH: loads and
;; opens the handler, then goes on to the handler's own PUT BYTE.
;; In: A = the byte, X = the IOCB's offset
;; Out: Y = the status
;; Uses: X, ICIDNO, ICHIDZ..ICAX2Z
;; Errors: Y = BADIOC for a bad offset, Y = NONDEV when HNDLOD doesn't allow it or it doesn't load, or its OPEN's
;;   status
;; See: <LOAD_OPEN_HANDLER>
CIO_PUT_LOAD_HANDLER:
    pha
    txa
    pha
    and #IOCB_SIZE-1
    bne CIO_PUT_LOAD_HANDLER_BAD_IOCB
    cpx #CIO_IOCBS_END
    bpl CIO_PUT_LOAD_HANDLER_BAD_IOCB
    lda HNDLOD
    bne CIO_PUT_LOAD_HANDLER_LOAD
    ldy #NONDEV
CIO_PUT_LOAD_HANDLER_FAILED:
    pla
    pla
    cpy #$00                        ; for the flags
    rts
CIO_PUT_LOAD_HANDLER_BAD_IOCB:
    ldy #BADIOC
    bmi CIO_PUT_LOAD_HANDLER_FAILED ; always
CIO_PUT_LOAD_HANDLER_LOAD:
    stx a:ICIDNO
    ldy #0
CIO_PUT_LOAD_HANDLER_COPY:
    lda ICHID,x
    sta a:ICHIDZ,y
    inx
    iny
    cpy #CIO_PUT_COPY_SIZE
    bmi CIO_PUT_LOAD_HANDLER_COPY
    jsr LOAD_OPEN_HANDLER
    bmi CIO_PUT_LOAD_HANDLER_FAILED
    pla
    tax
    pla
    tay
    lda ICPTHZ                      ; go to the handler's PUT BYTE, returning to the caller
    pha
    lda ICPTLZ
    pha
    tya
    ldy #FNCNOT
    rts

    .byte $00, $00, $00, $00, $00, $00 ; unused

; At rev. B's address of <CASSETTE_OPEN_MOTOR>, for programs that call it there.
    jmp CASSETTE_OPEN_MOTOR
