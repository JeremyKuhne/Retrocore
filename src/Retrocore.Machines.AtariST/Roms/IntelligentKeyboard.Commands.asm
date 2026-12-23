; retrocore: style=strict
;; THE ATARI ST'S KEYBOARD CONTROLLER: THE COMMANDS
;;
;; $F8D4-$FC58. Finds a command's routine and has the routines of all but the inquiries. IntelligentKeyboard.asm
;; describes the program as a whole.

;; Runs the command in <CommandBytes>, or goes on with one that waited for its parameters. One that is neither
;; $80 nor in <CommandRoutines> is ignored. So is an inquiry while the reports are paused, or the joysticks monitored.
.proc RunCommand
    aim #PARAMETERS_READY | SKIPS_BYTES | REPORTS_LOST | PAUSED,CommandState
    ldab CommandBytes
    tba
    bpl TestCommand
    cmpb #RESET_COMMAND
    bne TestInquiry
    jmp ResetCommand

    ; Inquiries follow the commands in the table.
    TestInquiry:
    cmpb #INQUIRY | FIRST_COMMAND
    bcs Ignore
    cmpb #LAST_INQUIRY+1
    bcc Ignore
    andb #~INQUIRY & $FF
    subb #FIRST_COMMAND
    addb #LAST_COMMAND-FIRST_COMMAND+1
    bra Find
    TestCommand:
    cmpb #FIRST_COMMAND
    bcs Ignore
    cmpb #LAST_COMMAND+1
    bcc Ignore
    subb #FIRST_COMMAND
    Find:
    aslb
    ldx #CommandRoutines
    abx
    ldx 0,x
    beq Ignore
    bita #INQUIRY
    beq Run
    tim #PAUSED,CommandState
    bne Ignore
    tim #MONITORED | FIRE_WATCHED,JoystickMode
    bne Ignore
    Run:
    jmp 0,x
    Ignore:
    aim #REPORTS_LOST | PAUSED,CommandState
    bra CommandDone
.endproc

;; Ends a command, and a pause of the reports with it. It is also the command that only does that ($11).
.proc ResumeReports
    tim #PAUSED,CommandState
    beq CommandDone
    aim #~PAUSED & $FF,CommandState
    oim #REPORTS_FLOW,MouseMode
    oim #SEND_INTERRUPTS,SerialStatus
    ; Falls into CommandDone.
.endproc

;; Ends a command, so that the next byte starts another.
.proc CommandDone
    clr CommandLength
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; The routines of commands $07 to $22 and then of inquiries $87 to $9A, each a word with its high byte first, and 0
;; for none.
CommandRoutines:
    .dbyt SetButtonAction           ; $07
    .dbyt SetMotionReports          ; $08
    .dbyt SetMousePosition          ; $09
    .dbyt SetMouseArrows            ; $0A
    .dbyt SetThreshold              ; $0B
    .dbyt SetScale                  ; $0C
    .dbyt AskPosition               ; $0D
    .dbyt LoadPosition              ; $0E
    .dbyt SetBottomOrigin           ; $0F
    .dbyt SetTopOrigin              ; $10
    .dbyt ResumeReports             ; $11
    .dbyt TurnMouseOff              ; $12
    .dbyt PauseReports              ; $13
    .dbyt SetJoystickEvents         ; $14
    .dbyt SetJoystickAsked          ; $15
    .dbyt AskJoysticks              ; $16
    .dbyt MonitorJoysticks          ; $17
    .dbyt SetFireWatch              ; $18
    .dbyt SetJoystickArrows         ; $19
    .dbyt TurnJoysticksOff          ; $1A
    .dbyt SetClock                  ; $1B
    .dbyt AskClock                  ; $1C
    .dbyt 0, 0, 0                   ; $1D to $1F
    .dbyt LoadMemory                ; $20
    .dbyt ReadMemory                ; $21
    .dbyt RunMemory                 ; $22
    .dbyt TellButtonAction          ; $87
    .dbyt TellMouseMode             ; $88
    .dbyt TellMouseMode             ; $89
    .dbyt TellMouseMode             ; $8A
    .dbyt TellThreshold             ; $8B
    .dbyt TellScale                 ; $8C
    .dbyt 0, 0                      ; $8D and $8E
    .dbyt TellOrigin                ; $8F
    .dbyt TellOrigin                ; $90
    .dbyt 0                         ; $91
    .dbyt TellMouseOn               ; $92
    .dbyt 0                         ; $93
    .dbyt TellJoystickMode          ; $94
    .dbyt TellJoystickMode          ; $95
    .dbyt 0, 0, 0                   ; $96 to $98
    .dbyt TellJoystickMode          ; $99
    .dbyt TellJoysticksOn           ; $9A

; The commands. RunCommand jumps to each, and it returns to MainLoop.

;; Starts the program again, keeping the time ($80, and then <RESET_CONFIRMED>). Another byte than that is ignored.
;;
;; But <NeedParameters> leaves the parameters' count in <BYTES_LEFT>, and nothing here clears it. If the next
;; command takes any it runs at its first byte, with what earlier commands left in <CommandBytes>.
.proc ResetCommand
    aim #~RECEIVE_INTERRUPTS & $FF,SerialStatus
    ldab #2
    jsr NeedParameters
    bcc Wait
    ldaa Parameters
    cmpa #RESET_CONFIRMED
    bne Refuse
    lds #StackBottom
    ldx #Reset::Restart
    pshx
    rts
    Refuse:
    jmp CommandDone
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Pauses the reports ($13) after those that are in the queue. The next command to run ends the pause, but not an
;; inquiry, <LoadMemory>, another $13, or one that is refused.
.proc PauseReports
    tim #PAUSED,CommandState
    bne Done
    oim #PAUSED,CommandState
    aim #~REPORTS_FLOW & $FF,MouseMode
    ldaa QueueEnd
    staa PauseEnd
    Done:
    jmp CommandDone
.endproc

;; Reports the joysticks when they change ($14).
.proc SetJoystickEvents
    ldaa #JOYSTICKS_ON | EVENTS
    bra SetJoystickAsked::Set
.endproc

;; Reports the joysticks when the computer asks ($15).
.proc SetJoystickAsked
    ldaa #JOYSTICKS_ON | ASKED
    Set:
    staa JoystickMode
    jmp StartJoysticks
.endproc

;; Reports both joysticks now ($16), while they are reported when they change or when asked.
.proc AskJoysticks
    ldaa JoystickMode
    bita #JOYSTICKS_ON
    bne TestMode
    jmp CommandDone
    TestMode:
    bita #ASKED | EVENTS
    beq Refuse

    ; With the mouse in its port joystick 0 has nothing to tell.
    tim #TWO_JOYSTICKS,MouseMode
    bne Send
    clr JoystickStates
    Send:
    sei
    ldaa #JOYSTICKS_REPORT
    ldab #2
    ldx #JoystickStates
    jsr QueueReport
    cli
    jmp ResumeReports
    Refuse:
    jmp CommandDone
.endproc

;; Reports both joysticks at regular times, and neither the keys nor the mouse ($17, and the hundredths of a second
;; between reports).
.proc MonitorJoysticks
    ldab #2
    jsr NeedParameters
    bcc Wait
    aim #~BYTES_LEFT & $FF,CommandState
    ldaa Parameters
    staa JoystickRate
    staa MonitorCountdown
    ldaa #HUNDREDTH_TICKS
    staa HundredthTicks
    ldaa #JOYSTICKS_ON | MONITORED
    staa JoystickMode
    jmp StartJoysticks
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Reports joystick 1's fire button without a pause ($18). Keys are reported too, as <TimerInterrupt>'s test for this
;; mode doesn't work.
.proc SetFireWatch
    ldaa #JOYSTICKS_ON | FIRE_WATCHED
    staa JoystickMode
    oim #TWO_JOYSTICKS,MouseMode
    ldd #8                          ; no samples, and room for eight
    std FireSamples
    jmp ResumeReports
.endproc

;; Turns joystick 0 into arrow keys ($19, and the six bytes of <RepeatTimes>).
.proc SetJoystickArrows
    ldab #7
    jsr NeedParameters
    bcc Wait
    ldx #RepeatTimes
    jsr TakeParameters
    clra
    clrb
    staa ClosedSwitches
    staa RepeatState
    std TenthTicks
    ldaa #JOYSTICKS_ON | ARROWS
    staa JoystickMode
    jmp StartJoysticks
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Turns the joysticks off ($1A).
.proc TurnJoysticksOff
    aim #~JOYSTICKS_ON & $FF,JoystickMode
    jmp ResumeReports
.endproc

;; Forgets what the joysticks did, and gives joystick 0 the mouse's port.
.proc StartJoysticks
    clra
    clrb
    std JoystickStates
    std ButtonTicks
    std KnownFire
    staa SettledSticks
    ldaa #BOTH_BUTTONS
    staa SettledButtons
    oim #TWO_JOYSTICKS,MouseMode
    jmp ResumeReports
.endproc

;; Sets the time ($1B, and the six bytes of <ClockTime>).
;;
;; A byte with a digit above 9 leaves its part of the time as it is.
.proc SetClock
    ldab #CLOCK_BYTES+1
    jsr NeedParameters
    bcc Wait
    aim #~BYTES_LEFT & $FF,CommandState
    sei
    clrb
    NextByte:
    ldx #Parameters
    abx
    ldaa 0,x
    anda #$0F
    cmpa #$0A
    bcc Skip
    ldaa 0,x
    anda #$F0
    cmpa #$A0
    bcc Skip
    ldaa 0,x
    ldx #ClockTime
    abx
    staa 0,x
    Skip:
    incb
    cmpb #CLOCK_BYTES
    bne NextByte
    ldx #SECOND_TICKS
    stx SecondCountdown
    cli
    jmp ResumeReports
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Reports the time ($1C).
.proc AskClock
    sei
    ldab #CLOCK_BYTES
    ldaa #CLOCK_REPORT
    ldx #ClockTime
    jsr QueueReport
    cli
    jmp ResumeReports
.endproc

;; Sets what the mouse's buttons do ($07, and <ButtonAction>).
.proc SetButtonAction
    ldab #2
    jsr NeedParameters
    bcc Wait
    aim #~BYTES_LEFT & $FF,CommandState
    ldaa Parameters
    staa ButtonAction
    jmp ResumeReports
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Reports the mouse's movements ($08).
.proc SetMotionReports
    jsr NoteMouse
    aim #MOUSE_KEPT,MouseMode
    oim #MOUSE_ON | MOUSE_MOTION,MouseMode
    clr MotionY
    clr MotionX
    jmp GiveMousePort
.endproc

;; Keeps the mouse's position ($09, and the bytes of <RightmostX> and <FarthestY>).
;;
;; IKBD85 says that this also resets the position, but the position stays as it was.
.proc SetMousePosition
    ldab #5
    jsr NeedParameters
    bcc Wait
    ldx #RightmostX
    jsr TakeParameters
    jsr NoteMouse
    aim #MOUSE_KEPT,MouseMode
    oim #MOUSE_ON | MOUSE_POSITION,MouseMode
    jmp GiveMousePort
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Turns the mouse's movements into arrow keys ($0A, <ArrowStepsX> and <ArrowStepsY>).
.proc SetMouseArrows
    ldab #3
    jsr NeedParameters
    bcc Wait
    ldx #ArrowStepsX
    jsr TakeParameters
    jsr NoteMouse
    aim #MOUSE_KEPT,MouseMode
    oim #MOUSE_ON | MOUSE_ARROWS,MouseMode
    clr ArrowMotionX
    clr ArrowMotionY
    jmp GiveMousePort
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Sets how far the mouse must go for a report ($0B, <ThresholdX> and <ThresholdY>).
.proc SetThreshold
    ldab #3
    jsr NeedParameters
    bcc Wait
    ldx #ThresholdX
    jsr TakeParameters
    clr MotionX
    clr MotionY
    jmp ResumeReports
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Sets how far a step moves the mouse's position, as <MoveCoordinate> has it ($0C, <ScaleX> and <ScaleY>).
.proc SetScale
    ldab #3
    jsr NeedParameters
    bcc Wait
    ldx #ScaleX
    jsr TakeParameters
    jmp ResumeReports
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Reports the mouse's position ($0D), if it is kept, and what the buttons did since this was last asked.
.proc AskPosition
    ldaa MouseMode
    bita #TWO_JOYSTICKS
    bne Refuse
    tsta
    bpl Refuse
    bita #MOUSE_POSITION
    beq Refuse
    sei
    ldaa UnreportedButtons
    staa PositionRecord
    ldaa #POSITION_REPORT
    ldab #POSITION_BYTES
    ldx #PositionRecord
    jsr QueueReport
    cli
    aim #~(RIGHT_PRESSED | RIGHT_LET_GO | LEFT_PRESSED | LEFT_LET_GO) & $FF,UnreportedButtons
    jmp ResumeReports
    Refuse:
    jmp CommandDone
.endproc

;; Sets the mouse's position ($0E, a byte of 0, and the bytes of <PositionX> and <PositionY>), and keeps it from then
;; on, whatever the mouse did before. While joystick 0 has the mouse's port the mouse isn't followed.
.proc LoadPosition
    ldab #6
    jsr NeedParameters
    bcc Wait
    ldx #PositionRecord
    jsr TakeParameters
    aim #~(RIGHT_PRESSED | RIGHT_LET_GO | LEFT_PRESSED | LEFT_LET_GO) & $FF,UnreportedButtons
    aim #MOUSE_KEPT,MouseMode
    oim #MOUSE_ON | MOUSE_POSITION,MouseMode
    jmp ResumeReports
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Counts the mouse's movements up as positive ($0F).
.proc SetBottomOrigin
    oim #Y_FROM_BOTTOM,MouseMode
    jmp ResumeReports
.endproc

;; Counts its movements down as positive ($10).
.proc SetTopOrigin
    aim #~Y_FROM_BOTTOM & $FF,MouseMode
    jmp ResumeReports
.endproc

;; Turns the mouse off ($12).
.proc TurnMouseOff
    aim #~MOUSE_ON & $FF,MouseMode
    jmp ResumeReports
.endproc

;; Notes how the mouse's lines and buttons are, so that only what they do from now on counts.
.proc NoteMouse
    ldaa Port4
    tab
    anda #$03
    staa WheelX
    lsrb
    lsrb
    andb #$03
    stab WheelY
    clrb
    stab ButtonTicks
    ldaa Port2
    anda #BOTH_BUTTONS
    staa SettledButtons
    beq TurnOver
    cmpa #BOTH_BUTTONS
    bne Keep
    TurnOver:
    eora #BOTH_BUTTONS              ; as in FollowMouse
    Keep:
    staa MouseButtons
    rts
.endproc

;; Gives the mouse its port, and forgets what joystick 0 did there. If the joysticks gave arrows or were monitored,
;; joystick 1 goes back to being reported when it changes.
.proc GiveMousePort
    aim #~TWO_JOYSTICKS & $FF,MouseMode
    tim #ARROWS | MONITORED | FIRE_WATCHED,JoystickMode
    bne ReportJoystick1
    aim #$F0,SettledSticks
    aim #$F0,KnownSticks
    aim #$F0,SeenSticks
    aim #RIGHT_BUTTON,KnownFire
    bra Done
    ReportJoystick1:
    ldaa #JOYSTICKS_ON | EVENTS
    staa JoystickMode
    clra
    clrb
    std JoystickStates
    std KnownFire
    std StickTicks
    Done:
    jmp ResumeReports
.endproc

;; Puts bytes in the microcomputer's memory ($20, <MemoryAddress>, their count, and the bytes).
;;
;; It takes them itself, with the timer's interrupts off, and gives up when one is about 82 milliseconds late. IKBD85
;; allows 20.
;;
;; A byte of 0 is never loaded: <CommandLength> is 0 before each byte, so <ReceiveByte> takes a 0 for no command, and
;; the bytes after it go one place too early.
;;
;; It returns without <CommandDone>, so <CommandLength> isn't cleared: it is 1 after the last byte, and the byte that
;; comes next is taken as the second one of a command whose first is that last byte. With a count of 0 the command stays
;; in <CommandBytes> and runs again at each byte, until there is no room for more. Then only a
;; break that resets the program or power-on helps.
.proc LoadMemory
    ;; How often the wait for a byte looks for it.
    LOOKS = 100

    ;; What the wait between two looks counts down from: 800 microseconds.
    LOOK_WAIT = 200

    ldab #4
    jsr NeedParameters
    bcc Wait
    ldx #MemoryAddress
    jsr TakeParameters
    oim #RECEIVE_INTERRUPTS,SerialStatus
    aim #~COMPARE_INTERRUPTS & $FF,TimerStatus
    ldx MemoryAddress
    ldaa MemoryCount
    beq Done
    NextByte:
    clr CommandLength
    ldab #LOOKS
    Look:
    tim #COMMAND_READY,CommandState
    bne Store
    ldaa #LOOK_WAIT
    WaitToLook:
    deca
    bne WaitToLook
    decb
    beq Done
    bra Look
    Store:
    aim #~COMMAND_READY & $FF,CommandState
    ldaa CommandBytes
    staa 0,x
    inx
    dec MemoryCount
    bne NextByte
    Done:
    oim #COMPARE_INTERRUPTS,TimerStatus
    rts
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Reports six bytes of the microcomputer's memory ($21, and <MemoryAddress>).
.proc ReadMemory
    ;; The report's second byte: the command that loads memory.
    LOAD_COMMAND = $20

    ;; The bytes it gives.
    MEMORY_BYTES = 6

    ldab #3
    jsr NeedParameters
    bcc Wait
    ldx #MemoryAddress
    jsr TakeParameters
    sei
    ldaa #STATUS_REPORT
    clrb
    jsr QueueReport
    ldaa #LOAD_COMMAND
    ldab #MEMORY_BYTES
    ldx MemoryAddress
    jsr QueueReport
    cli
    jmp ResumeReports
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc

;; Calls a routine in the microcomputer's memory ($22, and <MemoryAddress>), with the timer's interrupts off.
.proc RunMemory
    ldab #3
    jsr NeedParameters
    bcc Wait
    ldx #MemoryAddress
    jsr TakeParameters
    aim #~COMPARE_INTERRUPTS & $FF,TimerStatus
    ldx MemoryAddress
    jsr 0,x
    oim #COMPARE_INTERRUPTS,TimerStatus
    jmp ResumeReports
    Wait:
    oim #RECEIVE_INTERRUPTS,SerialStatus
    rts
.endproc
