; retrocore: style=strict
;; THE ATARI ST'S KEYBOARD CONTROLLER: THE START AND THE MAIN LOOP
;;
;; $F000-$F1B6. The tests at power-on, the loop that the program runs without end, and the reading of the ports.
;; IntelligentKeyboard.asm describes the program as a whole.

;; Starts the program at power-on: waits for the line to be idle, tests the memory and the ROM, reports a key that is
;; stuck, sends <VERSION>, clears the memory, sets the modes to their defaults and goes to <MainLoop>.
;;
;; A test that fails starts over, without end, so a faulty controller is silent. IKBD85 says that the codes of all the
;; stuck keys are sent, but only the first one found is.
.proc Reset
    ;; The second pattern the memory test writes.
    LAST_PATTERN = $A5

    ;; The microseconds to the first tick.
    FIRST_TICK = 16

    ldaa WarmMark
    cmpa #WARM
    beq Restart
    ldd #MemoryStart
    bra SetUpPorts

    ; A break has reset the program (TimerInterrupt): wait until the line is idle again.
    AfterBreak:
    tim #WAIT_FOR_IDLE,SerialStatus
    bne AfterBreak

    ; A reset by command or break keeps the time.
    Restart:
    sei
    ldd #FirstCleared

    ; From here to the tests, B is the first byte of memory to clear.
    SetUpPorts:
    lds #StackBottom
    clra
    staa Port1Direction
    inca
    staa Port2
    staa Port2Direction
    ldx #$FFFF
    stx Port3
    stx Port3Direction

    ; Start the serial line, and forget what it has received.
    ldaa #SERIAL_FORMAT
    staa SerialRate
    ldaa #SENDS | RECEIVES | RECEIVE_INTERRUPTS
    staa SerialStatus
    ldaa SerialStatus
    ldaa SerialReceived
    cmpb #<FirstCleared
    beq StartTimer

    ; At power-on, also wait until the computer's end is idle.
    clra
    WaitForPower:
    deca
    nop
    bne WaitForPower
    oim #WAIT_FOR_IDLE,SerialStatus
    ldaa #32
    WaitToTakeEffect:
    deca
    bne WaitToTakeEffect
    WaitForLine:
    tim #WAIT_FOR_IDLE,SerialStatus
    bne WaitForLine

    StartTimer:
    ldaa #COMPARE_INTERRUPTS
    staa TimerStatus

    ; Fill the memory with each pattern and read it back.
    TestMemory:
    ldaa #$5A
    TestPattern:
    ldx #0
    abx
    WritePattern:
    staa 0,x
    inx
    cpx #MemoryEnd
    bne WritePattern
    ldx #0
    abx
    ComparePattern:
    cmpa 0,x
    bne TestMemory
    inx
    cpx #MemoryEnd
    bne ComparePattern
    cmpa #LAST_PATTERN
    beq TestRom
    ldaa #LAST_PATTERN
    bra TestPattern

    ; Add up the ROM's bytes but those from Unused to the vectors, and 1 more for each of the others before Unused but
    ; the first: the carry of the comparison before it. $FF is right.
    TestRom:
    clra
    ldx #Reset
    AddByte:
    adca 0,x
    inx
    beq CheckSum
    cpx #Unused
    bne AddByte
    ldx #Vectors
    bra AddByte
    CheckSum:
    coma
    bne TestMemory

    ; Look for a stuck key, a column at a time.
    ldab #1
    stab ScannedColumn
    clra
    incb
    SelectColumn:
    std ColumnSelect
    coma
    comb
    stab Port3
    staa Port4
    ldaa Port1
    coma
    bne FoundStuckKey
    NextColumn:
    inc ScannedColumn
    ldd ColumnSelect
    asld
    bcc SelectColumn
    bra SendVersion

    ; In columns 1 to 4 it is row 0's key, or else Control, Shift or Alternate.
    FoundStuckKey:
    ldab ScannedColumn
    cmpb #FIRST_FULL_COLUMN
    bcc FirstRow
    bita #$01
    bne FirstRow
    bita #$F0
    beq NextColumn
    decb
    ldx #ScanColumn::ModifierKeys
    abx
    ldaa 0,x
    bra SendStuckKey

    ; Make B the lowest row's bit.
    FirstRow:
    ldab #1
    .byte SKIP_ONE
    NextRow:
    aslb
    lsra
    bcc NextRow
    tba
    jsr KeyCode
    SendStuckKey:
    oraa #KEY_UP
    WaitToSendKey:
    ldab SerialStatus
    bitb #SEND_READY
    beq WaitToSendKey
    staa SerialToSend

    SendVersion:
    ldd #$FFFF
    std Port3
    WaitToSendVersion:
    ldaa SerialStatus
    bita #SEND_READY
    beq WaitToSendVersion
    ldaa #VERSION
    staa SerialToSend

    ; Clear the memory the tests filled. They filled the time's only at power-on, and no year is LAST_PATTERN.
    clra
    ldx #0
    ldab ClockTime
    cmpb #LAST_PATTERN
    bne KeepTime
    ldab #<MemoryStart
    bra ClearMemory
    KeepTime:
    ldab #<FirstCleared
    ClearMemory:
    abx
    ClearByte:
    staa 0,x
    inx
    cpx #MemoryEnd
    bne ClearByte

    ; Set what isn't 0. The mouse is on, reports its movements, and has its port; joystick 1's changes are reported.
    ldab #WARM
    stab WarmMark
    ldab #NO_KEYS
    stab FreeHeldKey
    ldab #1
    stab ScannedColumn
    incb
    std ColumnSelect
    inca
    staa ThresholdX
    staa ThresholdY
    staa ScaleX
    staa ScaleY
    ldaa #MOUSE_ON | MOUSE_MOTION | REPORTS_FLOW
    staa MouseMode
    ldaa #JOYSTICKS_ON | EVENTS
    staa JoystickMode
    ldaa #BOTH_BUTTONS
    staa SettledButtons
    ldaa #QUEUE_EMPTY | QUEUE_SIZE
    staa QueueRoom

    ; Let the mouse and the joysticks through.
    ldaa #~PORTS_OFF & $FF
    staa Port2
    clra
    staa Port4Direction
    jsr NoteMouse

    ; Have the first tick soon, as TimerInterrupt does.
    ldd TimerCount
    addb #COMPARE_DELAY
    cmpb TimerCompare+1
    bne SetFirstTick
    nop
    SetFirstTick:
    ldd TimerCount
    addd #FIRST_TICK
    std TimerCompare
    cli
    ; Falls into MainLoop.
.endproc

;; Goes round without end: runs a command that is ready, follows the mouse if it is on, and then the joysticks.
.proc MainLoop
    ldaa CommandState
    bpl TestMouse
    jsr RunCommand
    TestMouse:
    ldab MouseMode
    bitb #TWO_JOYSTICKS
    bne TestJoysticks
    tstb
    bpl AfterCommand
    jsr ReadInputs
    jmp FollowMouse

    ; FollowMouse comes back here.
    AfterMouse:
    ldaa CommandState
    bpl TestJoysticks
    jsr RunCommand

    AfterCommand:
    tim #JOYSTICKS_ON,JoystickMode
    beq MainLoop
    ldaa MouseMode
    bpl ReadJoysticks
    ReadJoystick1:
    ldaa Port4
    cmpa Port4
    bne ReadJoystick1
    anda #$F0
    jmp FollowJoysticks
    ReadJoysticks:
    jsr ReadInputs
    jmp FollowJoysticks

    TestJoysticks:
    ldaa JoystickMode
    bita #JOYSTICKS_ON
    beq MainLoop
    bita #MONITORED | FIRE_WATCHED
    beq ReadJoysticks

    ; While they are monitored, a pause also stops the reading.
    tim #PAUSED,CommandState
    bne MainLoop
    lsra
    bcc ReadJoysticks
    jmp WatchFireButton
.endproc

;; Reads the buttons and <Port4>'s switches. When the buttons change, they are looked at again when <ButtonTicks> has
;; counted to <BUTTON_TICKS>, and a button that still is as it was when they changed has settled.
;; Out: A = the switches, 0 for one that is closed, SettledButtons = the buttons
.proc ReadInputs
    ldaa Port2
    cmpa Port2
    bne ReadInputs
    anda #BOTH_BUTTONS
    ldab ButtonTicks
    beq Compare
    cmpb #BUTTON_TICKS
    bcs ReadSwitches

    ; Where the buttons agree with SeenButtons they have settled, and elsewhere they stay as they were.
    clrb
    stab ButtonTicks
    staa Work1
    tab
    eora SeenButtons
    anda SettledButtons
    andb SeenButtons
    aba
    staa SettledButtons
    ldaa Work1

    Compare:
    cmpa SettledButtons
    beq ReadSwitches
    staa SeenButtons
    inc ButtonTicks

    ReadSwitches:
    ldaa Port4
    cmpa Port4
    bne ReadSwitches
    rts
.endproc
