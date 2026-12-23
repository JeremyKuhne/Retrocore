; retrocore: style=strict
;; The Miscellaneous Tools' calls for the state of the interrupts ($FF2F-$FF81).

;; GetInterruptState: copies the start of <InterruptState> to the caller's record.
;; Out: A = 0, carry = clear
.proc GetInterruptState
    ;; The caller's direct page.
    KeptPage = $01

    ;; The bytes that the caller wants.
    Size = $09

    ;; The caller's record.
    Record = $0B

    phd
    tsc
    tcd
    phb
    pea $E1E1
    plb
    plb
    ldy Size
    cpy #INTERRUPT_STATE_SIZE
    bcc HaveSize
    ldy #INTERRUPT_STATE_SIZE

    ;; There are no more than <INTERRUPT_STATE_SIZE>.
    HaveSize:
    dey
    sep #%00100000

    ;; Copies a byte.
    CopyByte:
    .a8
    lda a:InterruptState,y
    sta [Record],y
    dey
    bpl CopyByte
    rep #%00100000
    .a16
    plb
    jml Return6PullPage
.endproc

;; SetInterruptState: copies the caller's record to the start of <InterruptState>.
;; Out: A = 0, carry = clear
.proc SetInterruptState
    ;; The caller's direct page.
    KeptPage = $01

    ;; The bytes that the caller has.
    Size = $09

    ;; The caller's record.
    Record = $0B

    phd
    tsc
    tcd
    phb
    pea $E1E1
    plb
    plb
    ldy Size
    cpy #INTERRUPT_STATE_SIZE
    bcc HaveSize
    ldy #INTERRUPT_STATE_SIZE

    ;; There are no more than <INTERRUPT_STATE_SIZE>.
    HaveSize:
    dey
    sep #%00100000

    ;; Copies a byte.
    CopyByte:
    .a8
    lda [Record],y
    sta a:InterruptState,y
    dey
    bpl CopyByte
    rep #%00100000
    .a16
    plb
    jml Return6PullPage
.endproc

;; GetIntStateRecSize: puts the size of <InterruptState> in the caller's result.
;; Out: A = 0, carry = clear
.proc GetIntStateRecSize
    ;; The caller's result.
    Result = $07

    lda #INTERRUPT_STATE_SIZE
    sta Result,s
    jml Return0
.endproc
