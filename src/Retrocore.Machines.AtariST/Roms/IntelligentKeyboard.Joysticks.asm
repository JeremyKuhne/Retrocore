; retrocore: style=strict
;; THE ATARI ST'S KEYBOARD CONTROLLER: THE JOYSTICKS
;;
;; $F681-$F8D3. Reports the joysticks, or arrow keys for one of them, or the fire button alone.
;; IntelligentKeyboard.asm describes the program as a whole.

;; Follows the joysticks: takes a change once the switches have settled, and then does what <JoystickMode> says. Goes
;; back to <MainLoop>.
;; In: A = <Port4>'s switches, 0 for one that is closed
.proc FollowJoysticks
    coma
    ldab StickTicks
    beq Compare
    cmpb #STICK_TICKS
    bcs TestMode

    ; As in ReadInputs.
    clrb
    stab StickTicks
    staa Work1
    tab
    eora SeenSticks
    anda SettledSticks
    andb SeenSticks
    aba
    staa SettledSticks
    ldaa Work1
    Compare:
    cmpa SettledSticks
    beq TestMode
    staa SeenSticks
    inc StickTicks

    TestMode:
    tim #ARROWS,JoystickMode
    beq TestSwitches
    jmp ArrowsFromJoystick

    TestSwitches:
    ldaa SettledSticks
    cmpa KnownSticks
    bne SwitchesChanged
    ldaa SettledButtons
    ldab MouseMode
    bitb #TWO_JOYSTICKS
    bne TestFire
    tstb
    bpl OnlyJoystick1
    jmp MainLoop

    ; X is 0 for joystick 0 and 1 for joystick 1, in JoystickStates.
    SwitchesChanged:
    staa KnownSticks
    tim #TWO_JOYSTICKS,MouseMode
    bne BothJoysticks
    ldx #$FFFF
    bra NextJoystick
    BothJoysticks:
    ldx #0
    anda #$0F
    TestJoystick:
    ldab JoystickStates,x
    andb #$0F
    cba
    beq SameSwitches
    ldab JoystickStates,x
    asla                            ; put the fire button's bit in front of the new switches
    aslb
    rora
    staa JoystickStates,x
    dex
    bne Joystick0Changed
    oim #JOYSTICK1_CHANGED,JoystickMode
    bra SwitchesDone
    Joystick0Changed:
    oim #JOYSTICK0_CHANGED,JoystickMode
    NextJoystick:
    ldaa KnownSticks
    lsra
    lsra
    lsra
    lsra
    inx
    inx
    bra TestJoystick
    SameSwitches:
    dex
    bne NextJoystick

    ; The fire buttons: both when joystick 0 is in the mouse's port, and joystick 1's alone when nothing is.
    SwitchesDone:
    ldaa SettledButtons
    ldab MouseMode
    bitb #TWO_JOYSTICKS
    bne TestFire
    tstb
    bpl OnlyJoystick1
    jmp Report
    OnlyJoystick1:
    oraa #~RIGHT_BUTTON & $FF
    TestFire:
    coma
    cmpa KnownFire
    beq Report
    staa KnownFire

    ; Bring a joystick's button into the carry, with bit 7 set for the last joystick.
    rora
    ldab MouseMode
    bitb #TWO_JOYSTICKS
    bne FromJoystick0
    ldx #1
    rora
    sec
    bra NextFire
    FromJoystick0:
    ldx #0
    clc
    NextFire:
    rora
    ldab JoystickStates,x
    bcc FireUp
    bmi FireDone
    orab #FIRE
    bra KeepFire
    FireUp:
    bpl FireDone
    andb #~FIRE & $FF
    KeepFire:
    stab JoystickStates,x
    tsta
    bmi Fire1Changed
    oim #JOYSTICK0_CHANGED,JoystickMode
    FireDone:
    tsta
    bmi Report
    inx
    sec
    bra NextFire
    Fire1Changed:
    oim #JOYSTICK1_CHANGED,JoystickMode

    Report:
    ldaa JoystickMode
    bita #MONITORED
    bne Monitor
    bita #JOYSTICK0_CHANGED | JOYSTICK1_CHANGED
    beq Done
    bita #EVENTS
    bne ReportChanges
    ForgetChanges:
    cli
    aim #~(JOYSTICK0_CHANGED | JOYSTICK1_CHANGED) & $FF,JoystickMode
    Done:
    jmp MainLoop

    ReportChanges:
    bita #JOYSTICK0_CHANGED
    beq TestChange1
    sei
    ldaa #JOYSTICK0_REPORT
    ldab #1
    ldx #JoystickStates
    jsr QueueReport
    cli
    TestChange1:
    tim #JOYSTICK1_CHANGED,JoystickMode
    beq ForgetChanges
    sei
    ldaa #JOYSTICK1_REPORT
    ldab #1
    ldx #Joystick1State
    jsr QueueReport
    bra ForgetChanges

    ; Send both buttons in one byte and both joysticks' switches in another, when it is time.
    Monitor:
    ldaa >MonitorCountdown
    bne ForgetChanges
    ldaa JoystickRate
    staa >MonitorCountdown
    clra
    ldab JoystickStates
    bpl PutSwitches0
    oraa #MONITOR_FIRE0
    PutSwitches0:
    aslb
    aslb
    aslb
    aslb
    stab KnownSticks
    ldab Joystick1State
    bpl PutSwitches1
    oraa #MONITOR_FIRE1
    PutSwitches1:
    andb #~FIRE & $FF
    orab KnownSticks
    stab KnownSticks
    sei
    ldab #1
    ldx #KnownSticks
    jsr QueueReport
    bra ForgetChanges

    ;; In a monitored joysticks' report: joystick 0's fire button is down.
    MONITOR_FIRE0 = $02

    ;; Joystick 1's is.
    MONITOR_FIRE1 = $01
.endproc

;; Turns joystick 0's switches into arrow keys that repeat, by <RepeatTimes>, and its fire button into the left
;; button's key. Goes back to <MainLoop>.
;;
;; An arrow is sent when a switch closes, and again at the slower rate until the time to the faster one has passed. It
;; works out left and right first, with X as 0, and then up and down with X as 1. IKBD85 gives joystick 1's button a
;; key too, but nothing here looks at joystick 1.
.proc ArrowsFromJoystick
    ;; <RepeatTimes>: the tenths of a second to the faster repeat.
    FASTER_AFTER = 0

    ;; <RepeatTimes>: those between arrows until then.
    SLOW_EVERY = 2

    ;; <RepeatTimes>: those between arrows after it.
    FAST_EVERY = 4

    ;; The switches for left and right.
    SIDEWAYS = $0C

    ;; Those for up and down.
    UP_AND_DOWN = $03

    aim #~VERTICAL & $FF,RepeatState
    ldx #0
    ldaa #SIDEWAYS
    staa Work1

    ; Work1 is the pair of switches, and ClosedSwitches the switches that were closed.
    NextPair:
    ldab SettledSticks
    andb Work1
    bne Closed
    ldab Work1
    bitb ClosedSwitches
    beq SkipPair
    clra
    staa FastCountdown,x
    staa SlowCountdown,x
    staa RepeatCountdown,x
    comb
    andb ClosedSwitches
    stab ClosedSwitches
    bsr SlowDown
    SkipPair:
    jmp PairDone

    ; Two opposite switches can't both be closed, so that counts as nothing.
    Closed:
    cmpb Work1
    bne TestSame
    jmp PairDone
    TestSame:
    ldaa ClosedSwitches
    anda Work1
    cba
    beq StillClosed

    ; It has just closed.
    coma
    anda ClosedSwitches
    aba
    staa ClosedSwitches
    bsr SlowDown
    ldaa #TENTH_TICKS
    staa TenthTicks,x
    ldaa RepeatTimes+FASTER_AFTER,x
    beq StartFast
    staa FastCountdown,x
    bra StartSlow

    ; Clear the pair's bit in RepeatState.
    SlowDown:
    ldaa RepeatState
    bmi SlowVertical
    anda #~HORIZONTAL_FAST & $FF
    .byte SKIP_TWO
    SlowVertical:
    anda #~VERTICAL_FAST & $FF
    staa RepeatState
    rts

    StillClosed:
    ldaa RepeatState
    bmi TestVertical
    bita #HORIZONTAL_FAST
    bne Fast
    bra TestFaster
    TestVertical:
    bita #VERTICAL_FAST
    bne Fast
    TestFaster:
    ldab RepeatTimes+FASTER_AFTER,x
    bne Slow

    ; At the faster rate. An interval of 0 is no repeat.
    Fast:
    ldab RepeatTimes+FAST_EVERY,x
    beq PairDone
    ldab RepeatCountdown,x
    bne PairDone
    bra StartFast

    ; At the slower one.
    Slow:
    ldab RepeatTimes+SLOW_EVERY,x
    beq TestTime
    ldab SlowCountdown,x
    beq SlowElapsed
    TestTime:
    ldab FastCountdown,x
    bne PairDone
    bsr SpeedUp
    ldab RepeatTimes+FAST_EVERY,x
    stab RepeatCountdown,x
    bra PairDone
    SlowElapsed:
    ldab FastCountdown,x
    beq BothElapsed
    StartSlow:
    ldab RepeatTimes+SLOW_EVERY,x
    stab SlowCountdown,x
    bra SendArrow
    BothElapsed:
    bsr SpeedUp
    StartFast:
    ldab RepeatTimes+FAST_EVERY,x
    stab RepeatCountdown,x

    SendArrow:
    ldab ClosedSwitches
    ldx #ArrowCodes
    ldaa RepeatState
    bmi SecondSwitch
    inx
    inx
    lsrb
    lsrb
    SecondSwitch:
    lsrb
    andb #1
    abx
    ldaa 0,x
    sei
    tab
    orab #KEY_UP
    stab Work2
    ldx #Work2
    ldab #1
    jsr QueueReport
    cli

    PairDone:
    ldaa RepeatState
    bmi SendFire
    oraa #VERTICAL
    staa RepeatState
    ldaa #UP_AND_DOWN
    staa Work1
    ldx #1
    jmp NextPair

    ; Set the pair's bit in RepeatState, which A has.
    SpeedUp:
    tsta
    bmi SpeedVertical
    oraa #HORIZONTAL_FAST
    .byte SKIP_TWO
    SpeedVertical:
    oraa #VERTICAL_FAST
    staa RepeatState
    rts

    ;; The codes for the switches: up, down, left and right.
    ArrowCodes:
    .byte UP_KEY, DOWN_KEY, LEFT_KEY, RIGHT_KEY

    SendFire:
    ldaa #LEFT_BUTTON_KEY
    ldab RepeatState
    tim #LEFT_BUTTON,SettledButtons
    bne FireUp
    bitb #FIRE_DOWN
    bne Done
    orab #FIRE_DOWN
    bra QueueFire
    FireUp:
    bitb #FIRE_DOWN
    beq Done
    andb #~FIRE_DOWN & $FF
    oraa #KEY_UP
    QueueFire:
    stab RepeatState
    sei
    clrb
    jsr QueueReport
    cli
    Done:
    jmp MainLoop
.endproc

;; Takes one sample of joystick 1's fire button, 1 when it is down, and sends each eight as a byte, the first in bit 7.
;; Nothing is taken until the queue is empty. Goes back to <MainLoop>.
.proc WatchFireButton
    ;; What the wait counts down from. It makes eight samples take about as long as a byte takes to send.
    SAMPLE_WAIT = 22

    tim #REPORTS_LOST,CommandState
    bne Done
    ldab QueueRoom
    bpl Done
    ldaa #SAMPLE_WAIT
    Wait:
    deca
    bne Wait
    ReadButton:
    ldaa Port2
    cmpa Port2
    bne ReadButton
    bita #RIGHT_BUTTON
    beq ButtonDown
    .byte SKIP_ONE                  ; which clears the carry
    ButtonDown:
    sec
    ldaa FireSamples
    rola
    staa FireSamples
    dec SamplesLeft
    bne Done
    ldab #8
    stab SamplesLeft
    WaitToSend:
    tim #SEND_READY,SerialStatus
    beq WaitToSend
    staa SerialToSend
    Done:
    jmp MainLoop
.endproc
