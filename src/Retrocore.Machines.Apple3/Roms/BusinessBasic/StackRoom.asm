; retrocore: style=strict
; Checking for room on the stack and below the strings.

; ---------------------------------------------------------------------------------------------------------------------
; Checking for room
; ---------------------------------------------------------------------------------------------------------------------

;; Checks that the stack has room for A more two-byte entries, beyond the levels every routine may use.
;;
;; Routines that push without limit, such as the formula evaluator, call it, and so do `FOR` and `GOSUB`, which leave
;; entries on the stack. The stack pointer must stay at or above 2A + 54 (2 * <STACK_LEVELS> + 16 more).
;; In: A = the number of two-byte entries
;; Errors: STACK OVERFLOW
;; Keeps: Y
;; Also: GETSTK (BB13)
.proc CheckStack
    asl
    adc #STACK_LEVELS*2+3+13
    bcs StackOverflowError
    sta Pointer1
    tsx
    cpx Pointer1
    bcc StackOverflowError
    rts
.endproc

;; Checks that an address is below <StringsBottom>, the bottom of the strings, collecting the strings' garbage once if
;; it is not.
;;
;; Around the collection it keeps <DestinationEnd> through <SourceStart> and their X-bytes, which a block move may be
;; using. 1.0 leaves out <SourceStart>'s address and <DestinationStartXByte>.
;; In: A = the address's low byte, Y = its high byte, X = its X-byte
;; Keeps: A, X, Y
;; Errors: OUT OF MEMORY when the address is still too high
;; See: <Strings::CollectGarbage>, <MoveRangeUp>
;; Also: REASON (BB13)
.proc CheckFreeMemory
    cpx StringsBottomXByte
    bcc Done
    bne Collect
    cpy StringsBottom+1
    bcc Done
    bne Collect
    cmp StringsBottom
    bcc Done

    ;; Collects the strings' garbage and checks again.
    ;; Also: TRYMOR (BB13)
    Collect:
    pha
    txa
    pha
    .if VERSION = 100
    ldx #8+1                                ; 1.0 leaves SourceStart out
    .else
    ldx #10+1
    .endif
    tya

    ;; Pushes Y, then <DestinationEnd> through <SourceStart>+1, eleven bytes (in 1.0, nine, up to
    ;; <SourceStart>).
    ;; Also: REASAV (BB13)
    SaveScratch:
    pha
    lda DestinationEnd-1,X
    dex
    bpl SaveScratch
    .if VERSION >= 110
    lda DestinationStartXByte
    pha
    .endif
    lda SourceStartXByte
    pha
    lda DestinationEndXByte
    pha
    lda SourceEndXByte
    pha
    jsr Strings::CollectGarbage
    pla
    sta SourceEndXByte
    pla
    sta DestinationEndXByte
    pla
    sta SourceStartXByte
    .if VERSION = 100
    ldx #$F7                                ; -9; the index wraps within zero page
    .else
    pla
    sta DestinationStartXByte
    ldx #$F5                                ; -11; the index wraps within zero page
    .endif

    ;; Pulls <DestinationEnd> on back.
    ;; Also: REASTO (BB13)
    RestoreScratch:
    pla
    .if VERSION = 100
    sta DestinationEnd+8+1,X
    .else
    sta DestinationEnd+10+1,X
    .endif
    inx
    bmi RestoreScratch
    pla
    tay
    pla
    tax
    pla
    cpx StringsBottomXByte
    bcc Done
    bne ReportOutOfMemory
    cpy StringsBottom+1
    bcc Done
    bne ReportOutOfMemory
    cmp StringsBottom
    bcs ReportOutOfMemory

    ;; Returns.
    ;; Also: REARTS (BB13)
    Done:
    rts
.endproc

;; Ends with `STACK OVERFLOW`.
;; See: <ReportError>
;; Also: OSERR (BB13)
.proc StackOverflowError
    ldx #ERROR_STACK_OVERFLOW
.if VERSION < 123
    jmp ReportError
.else
    bne ReportError
.endif
.endproc
