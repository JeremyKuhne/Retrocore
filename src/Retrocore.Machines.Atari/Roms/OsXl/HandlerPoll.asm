;; THE POLL FOR A DEVICE THAT HATABS DOESN'T HAVE ($EEF9-$EF25)
;;
;; The type 4 poll, which CIO sends for an OPEN of a device that HATABS doesn't have.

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
