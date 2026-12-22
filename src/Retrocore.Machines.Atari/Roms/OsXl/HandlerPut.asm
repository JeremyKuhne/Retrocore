;; A PUT BYTE THAT LOADS ITS HANDLER ($EF26-$EF6D)
;;
;; The PUT BYTE that an IOCB has until its handler is loaded.

CIO_IOCBS_END = IOCB_SIZE * IOCB_COUNT ;; the offset after the last IOCB
CIO_PUT_COPY_SIZE = ICAX2Z + 1 - ICHIDZ ;; the bytes of an IOCB that a PUT BYTE copies to the zero-page IOCB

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
.if OS_1200XL_FIRST = 0

    .res 6, $00                     ; unused

; At rev. B's address of <CASSETTE_OPEN_MOTOR>, for programs that call it there. The 1200XL's revision 10 lacks it.
    jmp CASSETTE_OPEN_MOTOR
.endif
