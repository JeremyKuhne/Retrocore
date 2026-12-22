;; A PERIPHERAL'S HANDLER LOADED AT AN OPEN ($CA29-$CA56)
;;
;; CIO's loading of a peripheral's handler on its first use. It follows the parallel bus's routines
;; (ParallelDevices.asm), or in the 1200XL's ROM, which has none, the vectors, at $E492, or in its revision 10
;; <CIO_POLL_DEVICE>.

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
