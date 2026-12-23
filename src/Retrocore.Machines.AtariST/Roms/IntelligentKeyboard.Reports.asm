; retrocore: style=strict
;; THE ATARI ST'S KEYBOARD CONTROLLER: PARAMETERS AND REPORTS
;;
;; $FCFE-$FD9C. Collects a command's parameters, and queues what goes to the computer. IntelligentKeyboard.asm
;; describes the program as a whole.

;; Checks whether a command's parameters have come. If not, <RunCommand> comes to the command again when they have.
;; It turns the serial line's interrupts for received bytes off, and the caller or <CommandDone> turns them on again.
;; In: B = the command's bytes, itself included
;; Out: carry = set if they have, with <CommandState>'s <BYTES_LEFT> the parameters' count, and clear if not
.proc NeedParameters
    aim #~RECEIVE_INTERRUPTS & $FF,SerialStatus
    ldaa CommandState
    bita #PARAMETERS_READY
    bne Ready
    cmpb CommandLength
    bcs Ready
    beq Ready
    subb CommandLength
    orab CommandState
    stab CommandState
    clc
    bra Return
    Ready:
    anda #REPORTS_LOST | PAUSED
    decb
    aba
    staa CommandState
    sec
    Return:
    rts
.endproc

;; Copies a command's parameters.
;; In: X = where to, <CommandState>'s <BYTES_LEFT> = their count, at least 1
;; Out: X = after them, B = their count, <CommandState>'s <BYTES_LEFT> = 0
.proc TakeParameters
    clrb
    NextByte:
    pshx
    ldx #CommandBytes
    abx
    ldaa Parameters-CommandBytes,x
    pulx
    staa 0,x
    inx
    incb
    dec CommandState
    tim #BYTES_LEFT,CommandState
    bne NextByte
    rts
.endproc

;; Puts a report in the queue, if it has room for all of it, and starts to send it if nothing is being sent. The caller
;; has turned interrupts off, or is one.
;; In: A = the first byte, X = the others, B = their count
;; Out: carry = set if it went in the queue and clear if there wasn't room. While reports are lost it doesn't say.
.proc QueueReport
    tim #REPORTS_LOST,CommandState
    bne Return
    cmpb QueueRoom
    bcc Return
    NextByte:
    pshx
    xgdx                            ; keep A, while X becomes QueueEnd
    clra
    ldab QueueEnd
    xgdx
    staa ReportQueue,x
    ldaa QueueEnd
    inca
    cmpa #QUEUE_SIZE
    bne SetEnd
    clra
    SetEnd:
    staa QueueEnd
    dec QueueRoom
    pulx
    tstb
    beq Queued
    ldaa 0,x
    inx
    decb
    bra NextByte

    Queued:
    ldaa QueueRoom
    bpl IsQueued
    aim #~QUEUE_EMPTY & $FF,QueueRoom
    jsr SendByte
    IsQueued:
    sec
    Return:
    rts
.endproc

;; Sends the next byte of the queue, if the serial line has room for it and the reports aren't paused at it.
.proc SendByte
    ldaa SerialStatus
    bita #SEND_READY
    beq Return
    ldaa QueueStart
    ldab CommandState
    bitb #PAUSED
    beq Send
    cmpa PauseEnd
    beq Return
    Send:
    ldx #ReportQueue
    ldab QueueStart
    abx
    ldab 0,x
    stab SerialToSend
    oim #SEND_INTERRUPTS,SerialStatus
    inca
    cmpa #QUEUE_SIZE
    bne SetStart
    clra
    SetStart:
    staa QueueStart
    ldaa QueueRoom
    anda #~QUEUE_EMPTY & $FF
    inca
    cmpa #QUEUE_SIZE
    bne SetRoom
    oraa #QUEUE_EMPTY
    SetRoom:
    staa QueueRoom
    Return:
    rts
.endproc
