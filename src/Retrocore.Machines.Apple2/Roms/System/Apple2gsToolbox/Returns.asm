; retrocore: style=strict
;; The ends of the functions of the tool sets in this bank ($FF1F-$FFFF). Each goes on to the Scheduler's return,
;; which removes the parameters, and they differ in the bytes of the parameters.

; Most have three entries. The first keeps D, the second takes it off the stack, and the third has the error in X too.
; The first 10 but <ReturnGoodHere> let the system be not busy again before they return.

;; Ends a function that made the system busy.
;; In: Y = the bytes of the parameters
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   WithError = X has the error
;;   ReturnGood = the system is not busy, and there is no error
;;   ReturnWithPage = the same, and X has the error
;;   ReturnToCaller = the same, with D off the stack
.proc EndBusyCall
    ldx #0

    ;; Has the system be not busy again.
    WithError:
    jsl DecrementBusyVector
    bra ReturnWithPage

    ;; There is no error. Nothing in the ROM comes here.
    ReturnGood:
    ldx #0

    ;; Takes D off the stack.
    ReturnWithPage:
    pld

    ;; Removes the parameters and returns.
    ReturnToCaller:
    jml ToolReturnWithError
.endproc

;; Ends a function that made the system busy, with D off the stack.
;; In: Y = the bytes of the parameters
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   WithError = X has the error
.proc EndBusyCallHere
    ldx #0

    ;; Has the system be not busy again.
    WithError:
    jsl DecrementBusyVector
    bra EndBusyCall::ReturnToCaller
.endproc

;; Ends a function without an error. Nothing in the ROM comes here.
;; In: Y = the bytes of the parameters
.proc ReturnGoodHere
    ldx #0
    bra EndBusyCall::ReturnToCaller
.endproc

;; Ends a function with no bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.proc ReturnBusy0
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld
    ldy #0
    jmp EndBusyCallHere::WithError
.endproc

;; Ends a function with 10 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.proc ReturnBusy10
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld
    ldy #10
    jmp EndBusyCallHere::WithError
.endproc

;; Ends a function with 12 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.proc ReturnBusy12
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld
    ldy #12
    jmp EndBusyCallHere::WithError
.endproc

;; Ends a function with 2 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.proc ReturnBusy2
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld
    ldy #2
    jmp EndBusyCallHere::WithError
.endproc

;; Ends a function with 4 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.proc ReturnBusy4
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld
    ldy #4
    jmp EndBusyCallHere::WithError
.endproc

;; Ends a function with 6 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.proc ReturnBusy6
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld
    ldy #6
    jmp EndBusyCallHere::WithError
.endproc

;; Ends a function with 8 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.proc ReturnBusy8
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Has the system be not busy again.
    WithError:
    ldy #8
    jmp EndBusyCallHere::WithError
.endproc

;; Ends a function with no bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc Return0
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #0
    jmp EndBusyCall::ReturnToCaller
.endproc

;; Ends a function with 10 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.proc Return10
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld
    ldy #10
    jmp EndBusyCall::ReturnToCaller
.endproc

;; Ends a function with 12 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.proc Return12
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld
    ldy #12
    jmp EndBusyCall::ReturnToCaller
.endproc

;; Ends a function with 14 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc Return14
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #14
    jmp EndBusyCall::ReturnToCaller
.endproc

;; Ends a function with 2 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc Return2
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #2
    jmp EndBusyCall::ReturnToCaller
.endproc

;; Ends a function with 4 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc Return4
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #4
    jmp EndBusyCall::ReturnToCaller
.endproc

;; Ends a function with 6 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc Return6
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #6
    jmp EndBusyCall::ReturnToCaller
.endproc

;; Ends a function with 8 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc Return8
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #8
    jmp EndBusyCall::ReturnToCaller
.endproc

;; Ends a function that a tool set does not have, with the error $FFFF.
;; Out: A = $FFFF, carry = set
.proc IgnoreCall
    ldx #$FFFF
    jmp Return0::WithError
.endproc

;; Ends a function with 16 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
.proc Return16
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld
    ldy #16
    jmp EndBusyCall::ReturnToCaller
.endproc

;; The bytes after the last one in use.
BankEnd:
    .res $FFFF - * + 1, 0
