; retrocore: style=strict
;; THE ATARI ST'S KEYBOARD CONTROLLER: THE INTERRUPTS
;;
;; $FD9D-$FFFF. What the timer and the serial line do, and the end of the ROM. IntelligentKeyboard.asm describes the
;; program as a whole.

;; The timer's interrupt, each <TICK>: keeps the time, resets the program after a long break, counts the waits, and
;; every second time reads a column of keys.
.proc TimerInterrupt
    ldaa TimerStatus
    bita #COMPARE_REACHED
    bne SetNextTick
    jmp Done

    ; Don't write TimerCompare in the microsecond when the counter's low byte is the one it has: wait one more.
    SetNextTick:
    ldd TimerCount
    addb #COMPARE_DELAY
    cmpb TimerCompare+1
    bne AddTick
    nop
    AddTick:
    ldd TimerCompare
    addd #TICK
    std TimerCompare

    ; The clock runs once it has a month.
    ldaa ClockMonth
    bne CountTick
    SecondDone:
    jmp TestBreak
    CountTick:
    ldx SecondCountdown
    dex
    stx SecondCountdown
    bne SecondDone
    ldx #SECOND_TICKS
    stx SecondCountdown

    ; Add 1 to the second, and to the part before each one that reaches its limit, B. X is the part.
    ldx #CLOCK_BYTES
    ldab #$60
    NextPart:
    dex
    ldaa ClockTime,x
    adda #$01
    daa
    cpx #CLOCK_YEAR
    beq StorePart
    cba
    bne StorePart
    clra
    staa ClockTime,x
    cpx #CLOCK_SECOND
    beq NextPart
    cpx #CLOCK_MINUTE
    bne TestHour
    ldab #$24
    bra NextPart

    ; After the hour comes the day. February's limit depends on the year.
    TestHour:
    cpx #CLOCK_HOUR
    bne StartAtOne
    ldab ClockMonth
    cmpb #$02
    bne FindLimit
    ldab #$29
    ldaa ClockDay
    cmpa #$28
    bcs NextPart
    ldaa ClockTime+CLOCK_YEAR
    bita #$10
    beq TestLeapYear
    adda #10                        ; an odd ten is 2 years off a multiple of 4
    TestLeapYear:
    anda #$03
    bne NextPart
    ldab #$30
    bra NextPart
    FindLimit:
    ldx #DayLimits
    ldab ClockMonth
    decb
    abx
    ldab 0,x
    ldx #CLOCK_HOUR
    bra NextPart

    ; The day and the month start at 1, and the month's limit is 13.
    StartAtOne:
    ldaa #$01
    staa ClockTime,x
    ldab #$13
    jmp NextPart
    StorePart:
    staa ClockTime,x

    ; ReceiveError has started BreakTicks when a break came.
    TestBreak:
    ldaa BreakTicks
    beq TestModes
    cmpa #BREAK_LIMIT
    bne CountBreak

    ; Return from the interrupt to where the program waits for the break's end: its address goes where the interrupt's
    ; return address is, at the end of memory, and the stack below it.
    lds #StackBottom
    ldx #Reset::AfterBreak
    pshx
    lds #StackBottom-7
    jmp Done

    CountBreak:
    tim #WAIT_FOR_IDLE,SerialStatus
    bne BreakGoesOn
    clra
    aim #~REPORTS_LOST & $FF,CommandState
    oim #SEND_INTERRUPTS,SerialStatus
    .byte SKIP_ONE
    BreakGoesOn:
    inca
    staa BreakTicks

    ; Count what the modes need.
    TestModes:
    ldab JoystickMode
    ldaa MouseMode
    bita #TWO_JOYSTICKS
    bne TestTwoJoysticks
    bitb #JOYSTICKS_ON
    bne CountSticks
    tsta
    bmi CountButtons
    bra ReadKeys
    TestTwoJoysticks:
    bitb #JOYSTICKS_ON
    beq ReadKeys

    ; BITB leaves the carry as it was, so this doesn't tell whether FIRE_WATCHED is set. The carry is what the additions
    ; and comparisons above left. It is clear but at about one tick in 65, and at each
    ; tick of a break, which are then lost to all that follows.
    bitb #FIRE_WATCHED
    bcs Done

    CountSticks:
    ldaa StickTicks
    beq CountButtons
    inca
    staa StickTicks
    CountButtons:
    ldaa ButtonTicks
    beq CountJoysticks
    inca
    staa ButtonTicks

    CountJoysticks:
    bitb #JOYSTICKS_ON
    beq ReadKeys
    bitb #ARROWS
    beq TestMonitored

    ; For ArrowsFromJoystick, left and right's times with X as 0, and up and down's with X as 1.
    ldx #0
    CountPair:
    ldaa TenthTicks,x
    beq TenthPassed
    deca
    staa TenthTicks,x
    dex
    beq ReadKeys
    bra SecondPair

    ; Take 1 from each of the pair's countdowns, which are two bytes apart.
    TenthPassed:
    ldaa #TENTH_TICKS
    staa TenthTicks,x
    NextCountdown:
    inx
    inx
    ldaa TenthTicks,x
    beq TestLast
    deca
    staa TenthTicks,x
    TestLast:
    cpx #RepeatCountdown-TenthTicks
    bcs NextCountdown
    cpx #RepeatCountdown-TenthTicks+1
    beq ReadKeys
    SecondPair:
    ldx #1
    bra CountPair

    ; While the joysticks are monitored the keys aren't read.
    TestMonitored:
    bitb #MONITORED
    beq ReadKeys
    tim #PAUSED,CommandState
    bne Done
    ldaa HundredthTicks
    beq HundredthPassed
    deca
    bra SetHundredth
    HundredthPassed:
    ldaa #HUNDREDTH_TICKS
    ldab MonitorCountdown
    beq SetHundredth
    decb
    stab MonitorCountdown
    SetHundredth:
    staa HundredthTicks
    bra Done

    ReadKeys:
    ldaa KeysDown
    bmi SkipKeys
    jmp ScanColumn
    SkipKeys:
    eim #SKIPS_KEYS,KeysDown
    Done:
    rti

    ;; For each month as two decimal digits, from 1, 1 more than its last day. February's isn't used, and neither are
    ;; the six zeros, for $0A to $0F.
    DayLimits:
    .byte $32, $29, $32, $31, $32, $31, $32, $32, $31, 0, 0, 0, 0, 0, 0, $32, $31, $32
.endproc

;; The serial line's interrupt: takes a byte that came, deals with an error, or sends the queue's next byte.
.proc SerialInterrupt
    ldaa SerialStatus
    bita #RECEIVE_ERROR
    bne LostByte
    bita #RECEIVE_READY
    bne TakeByte
    bita #SEND_READY
    bne Send
    rti
    TakeByte:
    bsr ReceiveByte
    rti
    LostByte:
    bsr ReceiveError
    rti

    Send:
    ldaa QueueRoom
    bpl SendNext
    aim #~SEND_INTERRUPTS & $FF,SerialStatus
    bra Done
    SendNext:
    jsr SendByte
    Done:
    rti
.endproc

;; Puts the byte that came in <CommandBytes>, and says when there is a command to run. A 0 where a command would be is
;; no command.
.proc ReceiveByte
    ldab CommandLength
    ldaa SerialReceived
    bne TestRoom
    tstb
    beq Return
    TestRoom:
    cmpb #MOST_COMMAND_BYTES
    beq Return
    ldaa CommandState
    bita #SKIPS_BYTES
    bne SkipByte
    ldx #CommandBytes
    abx
    ldab SerialReceived
    stab 0,x
    inc CommandLength

    ; Run a new command at once, and one that waits for parameters when the last has come.
    bita #BYTES_LEFT
    beq IsReady
    deca
    bita #BYTES_LEFT
    bne SetState
    oraa #PARAMETERS_READY
    IsReady:
    oraa #COMMAND_READY
    SetState:
    staa CommandState
    bra Return

    SkipByte:
    deca
    bita #BYTES_LEFT
    bne SetState
    anda #REPORTS_LOST | PAUSED
    staa CommandState
    clra
    staa CommandLength
    Return:
    rts
.endproc

;; Deals with a byte that was lost or that has no stop bit. If the line isn't idle this is taken to be a break, and
;; <TimerInterrupt> starts to count its ticks. The rest of a command that was coming in is ignored.
.proc ReceiveError
    ldab SerialReceived
    oim #WAIT_FOR_IDLE,SerialStatus
    ldaa #32
    WaitToTakeEffect:
    deca
    bne WaitToTakeEffect
    tim #WAIT_FOR_IDLE,SerialStatus
    beq TestCommand
    inc BreakTicks
    oim #REPORTS_LOST,CommandState
    aim #~SEND_INTERRUPTS & $FF,SerialStatus

    TestCommand:
    ldaa CommandState
    ldab CommandLength
    beq Forget
    deca
    bita #BYTES_LEFT
    bne SkipRest

    ; No more of its bytes are to come. This also clears the REPORTS_LOST that a break has just set.
    Forget:
    anda #PAUSED
    clrb
    stab CommandLength
    .byte SKIP_TWO
    SkipRest:
    oraa #SKIPS_BYTES
    staa CommandState
    rts
.endproc

;; A byte that makes the ROM add up to what <Reset> expects.
SumByte:
    .byte $A6

;; What the ROM has where the program doesn't use it, and its sum doesn't count it.
Unused:
    .byte $FF, $00, $FF, $00, $FF, $00, $FF, $00, $FF, $00, $FF, $00, $FF, $00, $FF, $00
    .byte $FF, $00, $FF, $00, $FF, $00, $FF, $00, $FF, $00, $FF, $00, $FF, $00, $FF, $00
    .byte $FF, $00, $FF, $00, $FF, $00, $FF, $00, $F1, $14, $00, $01, $46, $00, $FF, $F1
    .byte $14, $00, $01, $46, $7E, $0A, $FF, $00, $FF, $00, $FF, $00, $FF, $F1, $14, $00
    .byte $01, $31, $00, $FF, $F1, $14, $00, $01, $31, $7E, $0A, $00, $FF, $00, $FF, $00
    .byte $FF, $00, $F1, $14, $00, $01, $1C, $00, $FF, $F1, $14, $00, $01, $1C, $7E, $0A
    .byte $FE, $00, $DF, $00, $FF, $00, $FF, $F1, $1C, $00, $00, $FF, $01, $02, $F1, $1C
    .byte $00, $00, $FF, $7E, $81, $F3, $1C, $00, $00, $FF, $01, $00, $F3, $1C, $00, $00
    .byte $FF

;; The addresses at which interrupts and power-on start the microcomputer, each a word with its high byte first. Those
;; of the interrupts that aren't used start the program again.
Vectors:
    .dbyt SerialInterrupt           ; the serial line
    .dbyt Reset                     ; the timer's counter starting over
    .dbyt TimerInterrupt            ; the timer's comparison
    .dbyt Reset                     ; the timer's capture
    .dbyt Reset                     ; the interrupt pin
    .dbyt Reset                     ; SWI
    .dbyt Reset                     ; the pin for interrupts that can't be turned off
    .dbyt Reset                     ; power-on
