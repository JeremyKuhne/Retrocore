; retrocore: style=strict
;; The ends of the functions of the tool sets in this bank, in ROM 00 ($0787-$0938). Each removes the bytes of
;; parameters in its name from the stack, and returns to the program.

; A function that made the system busy ends in one of the `ReturnBusy` routines, which let it be not busy again. The
; entries `PullPage` and `PullPageWithError` take D off the stack, and those with an error have it in X.

;; Ends a function that made the system busy, with no bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.scope ReturnBusy0
;; There is no error.
PullPage:
    ldx #0

;; Has the system be not busy again.
PullPageWithError:
    jsl DecrementBusyVector
    bra Return0::PullPageWithError
.endscope

;; Ends a function with no bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.scope Return0
;; There is no error.
PullPage:
    ldx #0

;; Takes D off the stack.
PullPageWithError:
    pld

;; Returns with the error in A.
WithError:
    txa
    cmp #1
    rtl
.endscope

;; Ends a function that made the system busy, with D off the stack and no error. Nothing in the ROM comes here.
;; Out: A = 0, carry = clear
;; Entry:
;;   WithError = X has the error
.proc ReturnBusy0Here
    ldx #0

    ;; Has the system be not busy again.
    WithError:
    jsl DecrementBusyVector
    bra Return0::WithError
.endproc

;; Ends a function with no bytes of parameters, without an error and with D off the stack.
;; Out: A = 0, carry = clear
Return0:
    ldx #0
    bra Return0::WithError

;; Ends a function that made the system busy, with 2 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.scope ReturnBusy2
;; There is no error.
PullPage:
    ldx #0

;; Has the system be not busy again.
PullPageWithError:
    jsl DecrementBusyVector
    bra Return2::PullPageWithError
.endscope

;; Ends a function with 2 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.scope Return2
;; There is no error.
PullPage:
    ldx #0

;; Takes D off the stack.
PullPageWithError:
    pld

;; Removes the parameters, and returns with the error in A.
WithError:
    ; Moves the two return addresses over the parameters.
    lda 5,s
    sta 7,s
    lda 3,s
    sta 5,s
    lda 1,s
    sta 3,s
    pla
    txa
    cmp #1
    rtl
.endscope

;; Ends a function that made the system busy, with D off the stack and no error. Nothing in the ROM comes here.
;; Out: A = 0, carry = clear
;; Entry:
;;   WithError = X has the error
.proc ReturnBusy2Here
    ldx #0

    ;; Has the system be not busy again.
    WithError:
    jsl DecrementBusyVector
    bra Return2::WithError
.endproc

;; Ends a function with 2 bytes of parameters, without an error and with D off the stack.
;; Out: A = 0, carry = clear
Return2:
    ldx #0
    bra Return2::WithError

;; Ends a function that made the system busy, with 4 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.scope ReturnBusy4
;; There is no error.
PullPage:
    ldx #0

;; Has the system be not busy again.
PullPageWithError:
    jsl DecrementBusyVector
    bra Return4::PullPageWithError
.endscope

;; Ends a function with 4 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.scope Return4
;; There is no error.
PullPage:
    ldx #0

;; Takes D off the stack.
PullPageWithError:
    pld

;; Removes the parameters, and returns with the error in A.
WithError:
    ; Moves the two return addresses over the parameters.
    lda 5,s
    sta 9,s
    lda 3,s
    sta 7,s
    lda 1,s
    sta 5,s
    pla
    pla
    txa
    cmp #1
    rtl
.endscope

;; Ends a function that made the system busy, with D off the stack and no error. The ROM uses only its entry.
;; Out: A = 0, carry = clear
;; Entry:
;;   WithError = X has the error
.proc ReturnBusy4Here
    ldx #0

    ;; Has the system be not busy again.
    WithError:
    jsl DecrementBusyVector
    bra Return4::WithError
.endproc

;; Ends a function with 4 bytes of parameters, without an error and with D off the stack.
;; Out: A = 0, carry = clear
Return4:
    ldx #0
    bra Return4::WithError

;; Ends a function that made the system busy, with 6 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.scope ReturnBusy6
;; There is no error.
PullPage:
    ldx #0

;; Has the system be not busy again.
PullPageWithError:
    jsl DecrementBusyVector
    bra Return6::PullPageWithError
.endscope

;; Ends a function with 6 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.scope Return6
;; There is no error.
PullPage:
    ldx #0

;; Takes D off the stack.
PullPageWithError:
    pld

;; Removes the parameters, and returns with the error in A.
WithError:
    ; Moves the two return addresses over the parameters.
    lda 5,s
    sta 11,s
    lda 3,s
    sta 9,s
    lda 1,s
    sta 7,s
    pla
    pla
    pla
    txa
    cmp #1
    rtl
.endscope

;; Ends a function that made the system busy, with D off the stack and no error. Nothing in the ROM comes here.
;; Out: A = 0, carry = clear
;; Entry:
;;   WithError = X has the error
.proc ReturnBusy6Here
    ldx #0

    ;; Has the system be not busy again.
    WithError:
    jsl DecrementBusyVector
    bra Return6::WithError
.endproc

;; Ends a function with 6 bytes of parameters, without an error and with D off the stack.
;; Out: A = 0, carry = clear
Return6:
    ldx #0
    bra Return6::WithError

;; Ends a function that made the system busy, with 8 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.scope ReturnBusy8
;; There is no error.
PullPage:
    ldx #0

;; Has the system be not busy again.
PullPageWithError:
    jsl DecrementBusyVector
    bra Return8::PullPageWithError
.endscope

;; Ends a function with 8 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.scope Return8
;; There is no error.
PullPage:
    ldx #0

;; Takes D off the stack.
PullPageWithError:
    pld

;; Removes the parameters, and returns with the error in A.
WithError:
    ; Moves the two return addresses over the parameters.
    lda 5,s
    sta 13,s
    lda 3,s
    sta 11,s
    lda 1,s
    sta 9,s
    pla
    pla
    pla
    pla
    txa
    cmp #1
    rtl
.endscope

;; Ends a function that made the system busy, with D off the stack and no error. The ROM uses only its entry.
;; Out: A = 0, carry = clear
;; Entry:
;;   WithError = X has the error
.proc ReturnBusy8Here
    ldx #0

    ;; Has the system be not busy again.
    WithError:
    jsl DecrementBusyVector
    bra Return8::WithError
.endproc

;; Ends a function with 8 bytes of parameters, without an error and with D off the stack.
;; Out: A = 0, carry = clear
Return8:
    ldx #0
    bra Return8::WithError

;; Ends a function that made the system busy, with 10 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.scope ReturnBusy10
;; There is no error.
PullPage:
    ldx #0

;; Has the system be not busy again.
PullPageWithError:
    jsl DecrementBusyVector
    bra Return10::PullPageWithError
.endscope

;; Ends a function with 10 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.scope Return10
;; There is no error.
PullPage:
    ldx #0

;; Takes D off the stack.
PullPageWithError:
    pld

;; Removes the parameters, and returns with the error in A.
WithError:
    ; Moves the two return addresses over the parameters.
    lda 5,s
    sta 15,s
    lda 3,s
    sta 13,s
    lda 1,s
    sta 11,s
    tsc
    clc
    adc #10
    tcs
    txa
    cmp #1
    rtl
.endscope

;; Ends a function that made the system busy, with D off the stack and no error. Nothing in the ROM comes here.
;; Out: A = 0, carry = clear
;; Entry:
;;   WithError = X has the error
.proc ReturnBusy10Here
    ldx #0

    ;; Has the system be not busy again.
    WithError:
    jsl DecrementBusyVector
    bra Return10::WithError
.endproc

;; Ends a function with 10 bytes of parameters, without an error and with D off the stack.
;; Out: A = 0, carry = clear
Return10:
    ldx #0
    bra Return10::WithError

;; Ends a function that made the system busy, with 12 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.scope ReturnBusy12
;; There is no error.
PullPage:
    ldx #0

;; Has the system be not busy again.
PullPageWithError:
    jsl DecrementBusyVector
    bra Return12::PullPageWithError
.endscope

;; Ends a function with 12 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.scope Return12
;; There is no error.
PullPage:
    ldx #0

;; Takes D off the stack.
PullPageWithError:
    pld

;; Removes the parameters, and returns with the error in A.
WithError:
    ; Moves the two return addresses over the parameters.
    lda 5,s
    sta 17,s
    lda 3,s
    sta 15,s
    lda 1,s
    sta 13,s
    tsc
    clc
    adc #12
    tcs
    txa
    cmp #1
    rtl
.endscope

;; Ends a function that made the system busy, with D off the stack and no error. Nothing in the ROM comes here.
;; Out: A = 0, carry = clear
;; Entry:
;;   WithError = X has the error
.proc ReturnBusy12Here
    ldx #0

    ;; Has the system be not busy again.
    WithError:
    jsl DecrementBusyVector
    bra Return12::WithError
.endproc

;; Ends a function with 12 bytes of parameters, without an error and with D off the stack.
;; Out: A = 0, carry = clear
Return12:
    ldx #0
    bra Return12::WithError

;; Ends a function that made the system busy, with 14 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.scope ReturnBusy14
;; There is no error.
PullPage:
    ldx #0

;; Has the system be not busy again.
PullPageWithError:
    jsl DecrementBusyVector
    bra Return14::PullPageWithError
.endscope

;; Ends a function with 14 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.scope Return14
;; There is no error.
PullPage:
    ldx #0

;; Takes D off the stack.
PullPageWithError:
    pld

;; Removes the parameters, and returns with the error in A.
WithError:
    ; Moves the two return addresses over the parameters.
    lda 5,s
    sta 19,s
    lda 3,s
    sta 17,s
    lda 1,s
    sta 15,s
    tsc
    clc
    adc #14
    tcs
    txa
    cmp #1
    rtl

    ; Nothing comes here.
    txa
    cmp #1
    rtl
.endscope

;; Ends a function that made the system busy, with D off the stack and no error. Nothing in the ROM comes here.
;; Out: A = 0, carry = clear
;; Entry:
;;   WithError = X has the error
.proc ReturnBusy14Here
    ldx #0

    ;; Has the system be not busy again.
    WithError:
    jsl DecrementBusyVector
    bra Return14::WithError
.endproc

;; Ends a function with 14 bytes of parameters, without an error and with D off the stack.
;; Out: A = 0, carry = clear
Return14:
    ldx #0
    bra Return14::WithError

;; Ends a function that made the system busy, with 16 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.scope ReturnBusy16
;; There is no error.
PullPage:
    ldx #0

;; Has the system be not busy again.
PullPageWithError:
    jsl DecrementBusyVector
    bra Return16::PullPageWithError
.endscope

;; Ends a function with 16 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.scope Return16
;; There is no error.
PullPage:
    ldx #0

;; Takes D off the stack.
PullPageWithError:
    pld

;; Removes the parameters, and returns with the error in A.
WithError:
    ; Moves the two return addresses over the parameters.
    lda 5,s
    sta 21,s
    lda 3,s
    sta 19,s
    lda 1,s
    sta 17,s
    tsc
    clc
    adc #16
    tcs
    txa
    cmp #1
    rtl

    ; Nothing comes here.
    txa
    cmp #1
    rtl
.endscope

;; Ends a function that made the system busy, with D off the stack and no error. Nothing in the ROM comes here.
;; Out: A = 0, carry = clear
;; Entry:
;;   WithError = X has the error
.proc ReturnBusy16Here
    ldx #0

    ;; Has the system be not busy again.
    WithError:
    jsl DecrementBusyVector
    bra Return16::WithError
.endproc

;; Ends a function with 16 bytes of parameters, without an error and with D off the stack.
;; Out: A = 0, carry = clear
Return16:
    ldx #0
    bra Return16::WithError

;; Ends a function that a tool set does not have, with the error $FFFF.
;; Out: A = $FFFF, carry = set
.proc IgnoreCall
    ldx #$FFFF
    jmp Return0::WithError
.endproc
