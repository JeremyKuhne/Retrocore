; retrocore: style=strict
;; The paddles, or with the mouse on the mouse in their place.

;; Starts the paddles' timers for <ReadPaddle::Timed>, or with the mouse on returns its position in their place.
;;
;; The mouse stands for the paddles in the mode that is only <Mouse::MODE_ON>, without interrupts for a program.
;; In: X = the paddle, 0 or 1 for the mouse's X or Y
;; Out: Y = the position, at most 255
;; Also: MPADDLE (IICREF84)
.proc StartPaddleOrReadMouse
    lda Mouse::Mode
    cmp #Mouse::MODE_ON
    beq ReadMouse
    lda PaddleTrigger
    jmp ReadPaddle::Timed

    ;; A is 1: the carry, set for paddle 1, goes into bit 7, and the 1 out.
    ;; Also: PDON (IICREF84)
    ReadMouse:
    cpx #1
    ror a
    tay
    lda Mouse::PositionXHigh,y
    beq LowByte
    lda #$FF

    ;; Also: PDOK (IICREF84)
    LowByte:
    ora Mouse::PositionX,y
    tay
    rts
.endproc
