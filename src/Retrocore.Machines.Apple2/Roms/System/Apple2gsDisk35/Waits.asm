; retrocore: style=strict
;; The waits for the drives ($5E84-$5EA5).

;; Waits twice as long as <Wait>: calls it, and falls into it.
;; In: A = half the milliseconds
;; Keeps: X, Y
.proc WaitTwice
    pha
    jsr Wait
    pla
.endproc

;; Waits, at the slow speed.
;; In: A = the milliseconds
;; Keeps: X, Y
.proc Wait
    sta Milliseconds
    lda SpeedRegister
    pha
    and #<(~SPEED_FAST)
    sta SpeedRegister

    ;; The next millisecond.
    NextMillisecond:
    lda #100
    sta DelayCount

    ;; 100 turns of 10 cycles.
    Delay:
    dec DelayCount
    nop
    bne Delay
    dec Milliseconds
    bne NextMillisecond
    pla
    sta SpeedRegister
    rts
.endproc
