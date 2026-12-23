; retrocore: style=strict
;; The ends of the functions of the tool sets in ROM 03 ($FBD9-$FDBB), and the two functions for queues. The other tool
;; sets of the ROM return through these too.

; Most have two entries besides the start, which are for a function with D on the stack. The first of them has no error,
; and the second has the error in X. A third has no D to pull.

;; Ends a function that a tool set does not have, with the error $FFFF.
;; Out: A = $FFFF, carry = set
.proc IgnoreCall
    ldx #$FFFF
    jmp Return0::WithError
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

    ;; Returns the error.
    WithError:
    txa
    cmp #1
    rtl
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
    txa
    cmp #1
    jsl DecrementBusyVector
    rtl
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

;; Ends a function with 2 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc ReturnBusy2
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
    jmp EndBusyCallHere::WithError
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

;; Ends a function with 4 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc ReturnBusy4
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
    jmp EndBusyCallHere::WithError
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

;; Ends a function with 6 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc ReturnBusy6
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
    jmp EndBusyCallHere::WithError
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

;; Ends a function with 8 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc ReturnBusy8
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
    jmp EndBusyCallHere::WithError
.endproc

;; Ends a function with 10 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc Return10
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #10
    jmp EndBusyCall::ReturnToCaller
.endproc

;; Ends a function with 10 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc ReturnBusy10
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #10
    jmp EndBusyCallHere::WithError
.endproc

;; Ends a function with 12 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc Return12
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #12
    jmp EndBusyCall::ReturnToCaller
.endproc

;; Ends a function with 12 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc ReturnBusy12
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #12
    jmp EndBusyCallHere::WithError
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

;; Ends a function with 14 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc ReturnBusy14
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
    jmp EndBusyCallHere::WithError
.endproc

;; Ends a function with 16 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc Return16
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #16
    jmp EndBusyCall::ReturnToCaller
.endproc

;; Ends a function with 16 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
.proc ReturnBusy16
    phd

    ;; There is no error.
    PullPage:
    ldx #0

    ;; Takes D off the stack.
    PullPageWithError:
    pld

    ;; Sets the size.
    WithError:
    ldy #16
    jmp EndBusyCallHere::WithError
.endproc

;; Ends a function that made the system busy.
;; In: Y = the bytes of the parameters, and D is on the stack
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   WithError = X has the error
;;   ReturnGood = the system is not busy, and there is no error
;;   ReturnWithPage = the same, and X has the error
;;   ReturnToCaller = the same, with D off the stack
.proc EndBusyCall
    ; Where the two return addresses are from the stack pointer with Y on the stack: their last byte is at 8.
    ReturnAddresses = 3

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
    phy

    ; Y gets the new place, and X the old one.
    tsc
    clc
    adc 1,s
    tay
    tsc
    phx
    tax
    phb
    pea 0
    plb
    plb
    lda a:ReturnAddresses + 4,x
    sta ReturnAddresses + 4,y
    lda a:ReturnAddresses + 2,x
    sta ReturnAddresses + 2,y
    lda a:ReturnAddresses,x
    sta ReturnAddresses,y
    plb
    plx

    ; Drops the parameters and Y.
    tsc
    clc
    adc 1,s
    adc #2
    tcs
    txa
    cmp #1
    rtl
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

;; Ends a function without an error, with D off the stack.
;; In: Y = the bytes of the parameters
;; Out: A = 0, carry = clear
.proc ReturnGoodHere
    ldx #0
    bra EndBusyCall::ReturnToCaller
.endproc

;; AddToQueue: puts an element at the end of a queue. A queue has a header, the address of its first element, and each
;; element starts with the address of the next one, a word, and <HEARTBEAT_SIGNATURE>.
;; Out: A = 0, <ERROR_IN_QUEUE> or <ERROR_BAD_QUEUE_HEADER>, carry = set for an error
.proc AddToQueue
    ;; The parameters: the header's address, and the new element's.
    Header = $0D
    NewElement = $11

    pha
    pha
    phd
    tsc
    tcd
    ldy #HEARTBEAT_SIGNATURE_PLACE
    lda [NewElement],y
    cmp #HEARTBEAT_SIGNATURE
    bne BadHeader

    ; Goes to the end of the queue, unless the element is in it.
    pha
    pha
    pei (NewElement + 2)
    pei (NewElement)
    pei (Header + 2)
    pei (Header)
    jsr FindInQueue
    bcs NotThere
    pla
    pla
    ldx #ERROR_IN_QUEUE
    bra Finish

    ;; Links the element after the last one.
    NotThere:
    pla
    sta Header
    pla
    sta Header + 2
    ldy #2
    php
    sei
    lda NewElement
    sta [Header]
    lda NewElement + 2
    sta [Header],y
    lda #0
    sta [NewElement]
    sta [NewElement],y
    plp
    tax

    ;; Returns.
    Finish:
    pld
    pla
    pla
    jml FIRMWARE_BANK + Return8::WithError

    ;; The element does not have the signature.
    BadHeader:
    ldx #ERROR_BAD_QUEUE_HEADER
    bra Finish
.endproc

;; DeleteFromQueue: takes an element out of a queue.
;; Out: A = 0, <ERROR_NOT_IN_QUEUE> or <ERROR_BAD_QUEUE_HEADER>, carry = set for an error
.proc DeleteFromQueue
    ;; The parameters: the header's address, and the element's.
    Header = $0D
    Element = $11

    pha
    pha
    phd
    tsc
    tcd
    ldy #HEARTBEAT_SIGNATURE_PLACE
    lda [Element],y
    cmp #HEARTBEAT_SIGNATURE
    bne BadHeader
    pha
    pha
    pei (Element + 2)
    pei (Element)
    pei (Header + 2)
    pei (Header)
    jsr FindInQueue
    pla
    sta Header
    pla
    sta Header + 2
    bcc Found
    ldx #ERROR_NOT_IN_QUEUE
    bra Finish

    ;; The link to the element gets the element's own link.
    Found:
    ldy #2
    php
    sei
    lda [Element]
    sta [Header]
    lda [Element],y
    sta [Header],y
    plp
    ldx #0

    ;; Returns.
    Finish:
    pld
    pla
    pla
    jml FIRMWARE_BANK + Return8::WithError

    ;; The element does not have the signature.
    BadHeader:
    ldx #ERROR_BAD_QUEUE_HEADER
    bra Finish
.endproc

;; Looks for an element in a queue. The stack has room for the result, the element's address and the header's.
;; Out: the address of the link to the element on the stack, or of the last link, carry = set when it is not there
.proc FindInQueue
    ;; The parameters and the result.
    Header = 5
    Element = 9
    Link = $0D

    phd
    tsc
    tcd
    lda Header
    sta Link
    lda Header + 2
    sta Link + 2
    ldy #2

    ;; Looks at the next link.
    NextLink:
    lda [Link]
    ora [Link],y
    beq NotThere
    lda [Link]
    cmp Element
    bne GoOn
    lda [Link],y
    cmp Element + 2
    bne GoOn
    clc
    bra Finish

    ;; The queue ends.
    NotThere:
    sec

    ;; Drops the two addresses and returns.
    Finish:
    pld
    plx
    pla
    pla
    pla
    pla
    phx
    rts

    ;; Follows the link.
    GoOn:
    lda [Link]
    tax
    lda [Link],y
    sta Link + 2
    stx Link
    bra NextLink
.endproc

;; The bytes after the last one in use.
BankEnd:
    .res $FFFF - * + 1, 0
