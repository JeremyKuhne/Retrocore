; retrocore: style=strict
;; The interrupts' test ($7874-$79E6).

;; Test 11: the interrupts of the Mega II and of the clock's second.
;; Out: TestCode = the error: <TestMegaInterrupts> has 1 to 4, and <TestSecondInterrupt> 5 and 6
.proc InterruptTest
    jsr TestMegaInterrupts
    bcs Return
    jsr TestSecondInterrupt

    ;; The carry is set for an error.
    Return:
    rtl
.endproc

;; Waits for an interrupt of the vertical blanking, and one of the quarter second.
;; Out: carry = set for an error, with TestCode = 1 when the blanking has none, 2 when its flag is clear, 3 when the
;;   quarter second has none, 4 when its flag is clear
.proc TestMegaInterrupts
    sei
    lda InterruptVectors + 1
    sta SavedVector1
    lda InterruptVectors + 2
    sta SavedVector2
    lda InterruptVectors + 3
    sta SavedVector3
    lda #<MegaInterrupt
    sta InterruptVectors + 1
    lda #>MegaInterrupt
    sta InterruptVectors + 2
    lda #FIRMWARE_BANK >> 16
    sta InterruptVectors + 3
    stz MegaInterruptEnable
    stz InterruptWaits
    stz InterruptWaits + 1
    stz InterruptCount
    cli
    stz MegaInterruptsOff
    lda #VERTICAL_BLANK_INTERRUPT
    sta MegaInterruptEnable

    ;; Waits for the first interrupt.
    WaitBlanking:
    lda InterruptCount
    cmp #1
    beq CheckBlanking
    dec InterruptWaits
    bne WaitBlanking
    dec InterruptWaits + 1
    bne WaitBlanking
    lda #1
    bra SetError

    ;; The interrupt's flag.
    CheckBlanking:
    lda FlagsSeen
    and #VERTICAL_BLANK_INTERRUPT
    bne TestQuarter
    lda #2
    bra SetError

    ;; The same with the quarter second.
    TestQuarter:
    stz InterruptWaits
    stz InterruptWaits + 1
    stz MegaInterruptsOff
    lda #QUARTER_SECOND_INTERRUPT
    sta MegaInterruptEnable

    ;; Waits for the second interrupt.
    WaitQuarter:
    lda InterruptCount
    cmp #2
    beq CheckQuarter
    dec InterruptWaits
    bne WaitQuarter
    dec InterruptWaits + 1
    bne WaitQuarter
    lda #3
    bra SetError

    ;; The interrupt's flag.
    CheckQuarter:
    lda FlagsSeen
    and #QUARTER_SECOND_INTERRUPT
    bne Finish
    lda #4

    ;; Keeps the error.
    SetError:
    sta TestCode

    ;; Puts the vector back.
    Finish:
.if ROM_VERSION != 0
    sei
.endif
    lda SavedVector1
    sta InterruptVectors + 1
    lda SavedVector2
    sta InterruptVectors + 2
    lda SavedVector3
    sta InterruptVectors + 3
    lda TestCode
    beq Good
    sec
    rts

    ;; No error.
    Good:
    clc
    rts
.endproc

;; Takes <TestMegaInterrupts>'s interrupts: turns them off, and keeps the flags.
.proc MegaInterrupt
    stz MegaInterruptEnable
    lda MegaInterruptFlags
    sta FlagsSeen
    inc InterruptCount
    rti
.endproc

;; Waits for an interrupt of the clock's second.
;; Out: carry = set for an error, with TestCode = 5 when there is none, 6 when its flags are wrong
.proc TestSecondInterrupt
    sep #%00110000
    sei
    lda InterruptVectors + 1
    sta SavedVector1
    lda InterruptVectors + 2
    sta SavedVector2
    lda InterruptVectors + 3
    sta SavedVector3
    lda #<SecondInterrupt
    sta InterruptVectors + 1
    lda #>SecondInterrupt
    sta InterruptVectors + 2
    lda #FIRMWARE_BANK >> 16
    sta InterruptVectors + 3
    stz VgcInterrupts
    stz VgcInterruptsOff
    stz ScanLineUsed
    stz InterruptCount
    stz InterruptWaits + 1
    lda #16
    sta InterruptWaits + 2
    cli
    lda #VGC_SECOND_ENABLE
    sta VgcInterrupts

    ;; Waits for the interrupt.
    WaitSecond:
    lda InterruptCount
    cmp #1
    beq CheckFlags
    dec InterruptWaits
    bne WaitSecond
    dec InterruptWaits + 1
    bne WaitSecond
    dec InterruptWaits + 2
    bne WaitSecond
    lda #5
    bra SetError

    ;; The interrupt's flags.
    CheckFlags:
    lda FlagsSeen
    and #VGC_ANY | VGC_SECOND | VGC_SECOND_ENABLE
    cmp #VGC_ANY | VGC_SECOND | VGC_SECOND_ENABLE
    beq Finish
    lda #6

    ;; Keeps the error.
    SetError:
    sta TestCode

    ;; Puts the vector back.
    Finish:
    sei
    stz VgcInterrupts
    lda #VIDEO_BANK_LATCH
    sta VideoMode
    lda SavedVector1
    sta InterruptVectors + 1
    lda SavedVector2
    sta InterruptVectors + 2
    lda SavedVector3
    sta InterruptVectors + 3
    lda TestCode
    beq Good
    sec
    rts

    ;; No error.
    Good:
    clc
    rts
.endproc

;; Takes <TestSecondInterrupt>'s interrupt: keeps the flags, and turns it off. It can turn a scan line's interrupt off
;; too, which nothing uses.
.proc SecondInterrupt
    lda VgcInterrupts
    sta FlagsSeen
    lda ScanLineUsed
    beq Done
    ldx ScanLine

    ; Turns the scan line's interrupt off, in its control byte.
    lda #%10111111
    and ScanLineControl,x
    sta ScanLineControl,x

    ;; Turns the interrupt off, and counts it.
    Done:
    stz VgcInterrupts
    inc InterruptCount
    rti
.endproc
