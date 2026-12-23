; retrocore: style=strict
;; The starts and the ends of the Menu Manager's calls, and the routines that the Window Manager uses too.

;; Pushes the pointer to a place in the direct page, under the return address.
;; In: A = the place
.proc PushVariable
    ;; The place.
    Place = $01

    plx
    pea 0
    pha
    tdc
    clc
    adc Place,s
    sta Place,s
    phx
    rts
.endproc

;; Pushes the long word at the place X of the direct page, under the return address. Nothing uses it.
.proc PushLongAt
    ;; The place that X counts from.
    LongWord = $00

    ply
    lda LongWord + 2,x
    pha
    lda LongWord,x
    pha
    phy
    rts
.endproc

;; Makes a block that can be moved.
;; In: A = its size, Y = the user ID
;; Out: A = the low word of its handle, X = the high word, carry = set if there is no room
.proc NewPlainBlock
    ldx #0
    bra NewBlock
.endproc

;; Makes a fixed block that lies in one bank.
;; In: A = its size, Y = the user ID
;; Out: A = the low word of its handle, X = the high word, carry = set if there is no room
.proc NewFixedBlock
    ldx #ATTRIBUTE_FIXED + ATTRIBUTE_NO_CROSS
.endproc

;; Makes a block.
;; In: A = its size, X = its attributes, Y = the user ID
;; Out: A = the low word of its handle, X = the high word, carry = set if there is no room
.proc NewBlock
    pha
    pha
    pea 0
    pha
    phy
    phx
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    tay
    pla
    plx
    rts
.endproc

;; Starts a call: makes the system busy, and has the direct page and the data bank be the tool set's. The parameters
;; are 10 bytes above the stack pointer after that.
;; In: A = the tool set's work area
.proc BeginMenuCall
    jsl IncrementBusyVector
    plx
    phd
    phb
    tcd
    phk
    plb
    phx
    rts
.endproc

;; Ends a call without parameters and without an error.
.proc EndWithNone
    ldy #0

    ;; Y has the error.
    WithError:
    ldx #0
    bra EndWithBytes
.endproc

;; Ends a call with 2 bytes of parameters, without an error.
.proc EndWithWord
    ldy #0
.endproc

;; Ends a call with 2 bytes of parameters.
;; In: Y = the error or 0
.proc EndWithWordAndError
    ldx #2
    bra EndWithBytes
.endproc

;; Ends a call with 4 bytes of parameters, without an error.
.proc EndWithLong
    ldy #0
.endproc

;; Ends a call with 4 bytes of parameters.
;; In: Y = the error or 0
.proc EndWithLongAndError
    ldx #4
    bra EndWithBytes
.endproc

;; Ends a call with 6 bytes of parameters, without an error.
.proc EndWithThreeWords
    ldy #0
.endproc

;; Ends a call with 6 bytes of parameters.
;; In: Y = the error or 0
.proc EndWithThreeAndError
    ldx #6
    bra EndWithBytes
.endproc

;; Ends a call with 8 bytes of parameters, without an error.
.proc EndWithTwoLongs
    ldy #0
    ldx #8
    bra EndWithBytes
.endproc

;; Ends a call with 10 bytes of parameters, without an error.
.proc EndWithFiveWords
    ldy #0
    ldx #10
    bra EndWithBytes
.endproc

;; Ends a call with 12 bytes of parameters, without an error.
.proc EndWithThreeLongs
    ldy #0
    ldx #12
    bra EndWithBytes
.endproc

;; Ends a call with 14 bytes of parameters, without an error. Nothing uses it.
.proc EndWithSevenWords
    ldy #0
    ldx #14
    bra EndWithBytes
.endproc

;; Ends a call with 16 bytes of parameters, without an error.
.proc EndWithFourLongs
    ldy #0
    ldx #16
    bra EndWithBytes
.endproc

;; Ends a call with 18 bytes of parameters, without an error. Nothing uses it.
.proc EndWithNineWords
    ldy #0
    ldx #18
    bra EndWithBytes
.endproc

;; Ends a call with 26 bytes of parameters, without an error.
.proc EndWithThirteenWords
    ldy #0
    ldx #26
    bra EndWithBytes
.endproc

;; Ends a call with 32 bytes of parameters, without an error. Nothing uses it.
.proc EndWithSixteenWords
    ldy #0
    ldx #32
.endproc

;; Ends a call that <BeginMenuCall> began: moves the two return addresses over the parameters, and gives the busy
;; flag, the data bank, the direct page and the stack back.
;; In: X = the bytes of the parameters, Y = the error or 0
;; Out: A = the error or 0, carry = set with an error
.proc EndWithBytes
    ;; The bytes of the parameters.
    Bytes = $01

    ;; The end of the two return addresses.
    ReturnHigh = $07

    ;; Their middle.
    ReturnMiddle = $05

    ;; Their start.
    ReturnLow = $03

    jsl DecrementBusyVector
    plb
    tsc
    tcd
    lda 7,s
    sta ReturnHigh,x
    lda 5,s
    sta ReturnMiddle,x
    lda 3,s
    sta ReturnLow,x
    pld
    tsc
    phx
    clc
    adc Bytes,s
    tcs
    tya
    cmp #1
    rtl
.endproc
