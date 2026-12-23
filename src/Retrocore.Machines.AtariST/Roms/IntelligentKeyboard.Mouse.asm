; retrocore: style=strict
;; THE ATARI ST'S KEYBOARD CONTROLLER: THE MOUSE
;;
;; $F371-$F680. Works out the mouse's movements, and reports them, its position or arrow keys. IntelligentKeyboard.asm
;; describes the program as a whole.

;; Follows the mouse: works out its steps and what its buttons did, and hands them on by <MouseMode>. <MainLoop> goes
;; on at its AfterMouse from there.
;; In: A = <Port4>'s switches
.proc FollowMouse
    anda #$0F
    staa Work2
    anda #$03
    ldx #WheelX
    clr Work4
    ldab WheelStepsX
    jsr ReadWheel
    staa WheelStepsX
    ldaa Work2
    lsra
    lsra
    anda #$03
    ldx #WheelY
    ldab #1
    stab Work4
    ldab WheelStepsY
    jsr ReadWheel
    staa WheelStepsY

    ; MouseButtons has the lines' bits turned over, and so exchanged: with one button down, the other's line is 1.
    clr ButtonChanges
    ldab SettledButtons
    andb #BOTH_BUTTONS
    beq TurnOver
    cmpb #BOTH_BUTTONS
    bne TestButtons
    TurnOver:
    eorb #BOTH_BUTTONS
    TestButtons:
    tba
    eorb MouseButtons
    beq HandOn

    ; Those that went down give bits 0 and 2 of ButtonChanges, and those that went up bits 1 and 3.
    staa MouseButtons
    stab Work1
    tab
    andb Work1
    stab Work2
    lsrb
    orab Work2
    andb #RIGHT_PRESSED | LEFT_PRESSED
    stab ButtonChanges
    coma
    tab
    andb Work1
    stab Work2
    aslb
    orab Work2
    andb #RIGHT_LET_GO | LEFT_LET_GO
    orab ButtonChanges
    stab ButtonChanges

    ; MOUSE_ARROWS, MOUSE_POSITION and MOUSE_MOTION in turn.
    HandOn:
    ldaa MouseMode
    asla
    asla
    bcc TestPosition
    jmp SendArrows
    TestPosition:
    asla
    bcc TestMotion
    jmp MovePosition
    TestMotion:
    asla
    bcc Done
    jmp ReportMotion
    Done:
    jmp MainLoop::AfterMouse
.endproc

;; Works out how far one of the mouse's wheels turned from its two lines, of which one changes at each step.
;;
;; The first step after a wheel turns around doesn't count. But if it turns back at once the step back does, so a wheel
;; that trembles on an edge moves on in its last direction. When both lines changed, two steps have gone by, and they
;; are taken to be in the last direction.
;; In: A = the lines, X = where they are kept (<WheelX> or <WheelY>), B = what this last gave for the wheel,
;;   Work4 = 0 for <WheelX> and 1 for <WheelY>
;; Out: A = the steps (<WHEEL_STEPS>, with <WHEEL_NEGATIVE> and <WHEEL_WAY>)
.proc ReadWheel
    andb #WHEEL_MEMORY
    staa Work1
    eora 0,x
    beq NoChange
    cmpa #$03
    bne OneStep
    orab #2
    tba
    bra Keep

    ; The line that changed, and what both were, give the direction: make A 1 for one way and 2 for the other.
    OneStep:
    pshb
    ldab 0,x
    beq TestWay
    cmpb #$03
    beq TestWay
    coma
    anda #$03
    TestWay:
    pulb
    cmpa #1
    bne OtherWay
    bitb #WHEEL_WAY
    beq Count
    ldaa #1
    subb #WHEEL_WAY_STEP
    bitb #WHEEL_WAY
    beq Count
    bra NotSure
    OtherWay:
    bitb #WHEEL_OTHER_WAY
    bne CountOther
    addb #WHEEL_WAY_STEP
    bitb #WHEEL_OTHER_WAY
    beq NotSure
    CountOther:
    ldaa #WHEEL_NEGATIVE | WHEEL_OTHER_WAY | 1

    ; Turn the sign over, but not for WheelY when up is positive: that is so for arrows and with Y_FROM_BOTTOM.
    Count:
    ldab Work4
    beq TurnOver
    tim #MOUSE_ARROWS,MouseMode
    bne Keep
    tim #Y_FROM_BOTTOM,MouseMode
    bne Keep
    TurnOver:
    eora #WHEEL_NEGATIVE
    Keep:
    ldab Work1
    stab 0,x
    rts
    NoChange:
    tba
    rts
    NotSure:
    tba
    bra Keep
.endproc

;; Moves the mouse's position, and reports it if a button did what <ButtonAction> asks for. Goes back to <MainLoop>.
.proc MovePosition
    ldx #PositionY
    ldd FarthestY
    std Work1
    ldaa ScaleY
    ldab WheelStepsY
    jsr MoveCoordinate
    ldx #PositionX
    ldd RightmostX
    std Work1
    ldaa ScaleX
    ldab WheelStepsX
    jsr MoveCoordinate

    ldab ButtonChanges
    beq Done
    tba
    oraa UnreportedButtons
    staa UnreportedButtons
    tim #AS_KEYS,ButtonAction
    beq TestAction
    jmp SendButtons

    TestAction:
    clra
    bitb #RIGHT_PRESSED | LEFT_PRESSED
    beq TestLetGo
    oraa #ON_PRESS
    TestLetGo:
    bitb #RIGHT_LET_GO | LEFT_LET_GO
    beq Compare
    oraa #ON_RELEASE
    Compare:
    anda ButtonAction
    beq Done
    stab PositionRecord
    ldab #POSITION_BYTES
    ldx #PositionRecord
    sei
    ldaa #POSITION_REPORT
    jsr QueueReport
    cli
    Done:
    jmp MainLoop::AfterMouse
.endproc

;; Moves one coordinate of the mouse's position, from 0 to a limit.
;;
;; A step moves it by the scale. IKBD85 describes the scale the other way round, as the steps that move it by 1. The
;; second of two steps moves it by the new coordinate's high byte instead, which is in A by then.
;; In: B = the wheel's steps (from <ReadWheel>), X = the coordinate, A = its scale, <Work1> and <Work2> = the limit
.proc MoveCoordinate
    bitb #WHEEL_STEPS
    beq Return
    Step:
    pshb
    aslb                            ; the carry is WHEEL_NEGATIVE, and stays until the branch
    tab
    ldaa #0
    std Work3
    ldd 0,x
    bcc Add
    subd Work3
    bcc TestLimit
    ldd #0
    bra Stop
    Add:
    addd Work3
    TestLimit:
    std Work3
    subd Work1
    bcc AtLimit
    ldd Work3
    std 0,x
    pulb
    subb #1
    bitb #1                         ; one of two steps is left
    bne Step
    rts

    AtLimit:
    ldd Work1
    Stop:
    std 0,x
    pulb
    Return:
    rts
.endproc

;; Adds the mouse's steps to those that aren't reported, and reports them when there are enough. Goes back to
;; <MainLoop>.
;;
;; While the reports flow, that is when a movement has reached its threshold and the queue is empty, when it can't grow,
;; or when a button changed. While they are paused, only a movement that can't grow or a button gives one. When the
;; buttons are keys (<AS_KEYS>) a change of one gives a key's code and no report. While the reports are paused and a
;; movement has reached its threshold, it gives a report and then the code.
.proc ReportMotion
    clr Work2
    ldab WheelStepsY
    stab Work4
    aim #WHEEL_STEPS,Work4
    ldaa MotionY
    aslb
    bcc AddY
    suba Work4
    cmpa #LEAST+1
    bcc KeepY
    cmpa #MOST
    bcs KeepY
    ldaa #LEAST
    staa Work2                      ; LOWEST, the same bit
    KeepY:
    staa MotionY
    bpl TestAboveY
    nega
    cmpa ThresholdY
    bcs MoveX
    oim #FAR_BELOW,Work2
    bra MoveX
    TestAboveY:
    cmpa ThresholdY
    bcs MoveX
    oim #FAR_ABOVE,Work2
    bra MoveX
    AddY:
    adda Work4
    cmpa #MOST
    bcs KeepY
    cmpa #LEAST+1
    bcc KeepY
    oim #HIGHEST,Work2
    ldaa #MOST
    bra KeepY

    ; The same to the side.
    MoveX:
    ldab WheelStepsX
    stab Work4
    aim #WHEEL_STEPS,Work4
    ldaa MotionX
    aslb
    bcc AddX
    suba Work4
    cmpa #LEAST+1
    bcc KeepX
    cmpa #MOST
    bcs KeepX
    ldaa #LEAST
    oim #LOWEST,Work2
    KeepX:
    staa MotionX
    bpl TestAboveX
    nega
    cmpa ThresholdX
    bcs Decide
    oim #FAR_BELOW,Work2
    bra Decide
    TestAboveX:
    cmpa ThresholdX
    bcs Decide
    oim #FAR_ABOVE,Work2
    bra Decide
    AddX:
    adda Work4
    cmpa #MOST
    bcs KeepX
    cmpa #LEAST+1
    bcc KeepX
    oim #HIGHEST,Work2
    ldaa #MOST
    bra KeepX

    Decide:
    ldaa Work2
    beq TestButtons
    anda #LOWEST | HIGHEST
    bne Report
    tim #REPORTS_FLOW,MouseMode
    bne TestQueue
    tim #RIGHT_PRESSED | RIGHT_LET_GO | LEFT_PRESSED | LEFT_LET_GO,ButtonChanges
    beq Done
    bra Report
    TestQueue:
    tim #QUEUE_EMPTY,QueueRoom
    bne Report

    TestButtons:
    tim #RIGHT_PRESSED | RIGHT_LET_GO | LEFT_PRESSED | LEFT_LET_GO,ButtonChanges
    beq Done
    tim #AS_KEYS,ButtonAction
    beq ReportButtons
    jmp SendButtons

    ; A report that doesn't fit in the queue leaves the movement for the next one.
    ReportButtons:
    ldaa MouseButtons
    lsra
    oraa #MOTION_REPORT
    ldx #MotionX
    sei
    ldab #2
    jsr QueueReport
    bcc ButtonsTried
    clr MotionY
    clr MotionX
    ButtonsTried:
    cli
    bra Done

    Report:
    ldaa MouseButtons
    lsra
    oraa #MOTION_REPORT
    ldx #MotionX
    sei
    ldab #2
    jsr QueueReport
    bcc MotionTried
    clr MotionY
    clr MotionX
    MotionTried:
    cli
    tim #RIGHT_PRESSED | RIGHT_LET_GO | LEFT_PRESSED | LEFT_LET_GO,ButtonChanges
    beq Done
    tim #AS_KEYS,ButtonAction
    beq Done
    jmp SendButtons
    Done:
    jmp MainLoop::AfterMouse
.endproc

;; Adds the mouse's steps to those since the last arrow, and says whether they reach the next.
;; In: B = the wheel's steps (from <ReadWheel>), X = <ArrowMotionX> or <ArrowMotionY>, Work1 = the steps for an arrow
;; Out: Work2 = <LOWEST>, <HIGHEST>, <FAR_BELOW> and <FAR_ABOVE>, as they apply
.proc AddArrowMotion
    clr Work2
    stab Work4
    aim #WHEEL_STEPS,Work4
    ldaa 0,x
    aslb
    bcc Add
    suba Work4
    cmpa #LEAST+1
    bcc Keep
    cmpa #MOST
    bcs Keep
    oim #LOWEST,Work2
    ldaa #LEAST
    Keep:
    staa 0,x
    bpl TestAbove
    nega
    cmpa Work1
    bcs Return
    oim #FAR_BELOW,Work2
    bra Return
    TestAbove:
    cmpa Work1
    bcs Return
    oim #FAR_ABOVE,Work2
    Return:
    rts
    Add:
    adda Work4
    cmpa #MOST
    bcs Keep
    cmpa #LEAST+1
    bcc Keep
    oim #HIGHEST,Work2
    ldaa #MOST
    bra Keep
.endproc

;; Turns the mouse's movements into arrow keys, one each time it has gone as far as the computer asked, and its buttons
;; into keys. Goes back to <MainLoop>.
.proc SendArrows
    ldaa ArrowStepsY
    staa Work1
    ldx #ArrowMotionY
    ldab WheelStepsY
    jsr AddArrowMotion
    ldaa Work2
    beq TestX
    anda #LOWEST | FAR_BELOW
    beq Up
    ldab #SendMouseKey::DOWN
    bra SendY
    Up:
    ldab #SendMouseKey::UP
    SendY:
    jsr SendMouseKey
    clr ArrowMotionY

    TestX:
    ldaa ArrowStepsX
    staa Work1
    ldx #ArrowMotionX
    ldab WheelStepsX
    jsr AddArrowMotion
    ldaa Work2
    beq SendButtons
    anda #LOWEST | FAR_BELOW
    beq Right
    ldab #SendMouseKey::LEFT
    bra SendX
    Right:
    ldab #SendMouseKey::RIGHT
    SendX:
    jsr SendMouseKey
    clr ArrowMotionX
    ; Falls into SendButtons.
.endproc

;; Sends the mouse's buttons that changed as keys. Goes back to <MainLoop>.
.proc SendButtons
    ldab ButtonChanges
    beq Done
    andb #RIGHT_PRESSED | RIGHT_LET_GO
    beq TestLeft
    lsrb
    bcc RightUp
    ldab #SendMouseKey::RIGHT_PRESS
    bra SendRight
    RightUp:
    ldab #SendMouseKey::RIGHT_RELEASE
    SendRight:
    jsr SendMouseKey

    TestLeft:
    ldab ButtonChanges
    andb #LEFT_PRESSED | LEFT_LET_GO
    beq Done
    lsrb
    lsrb
    lsrb
    bcc LeftUp
    ldab #SendMouseKey::LEFT_PRESS
    bra SendLeft
    LeftUp:
    ldab #SendMouseKey::LEFT_RELEASE
    SendLeft:
    jsr SendMouseKey
    Done:
    jmp MainLoop::AfterMouse
.endproc

;; Sends a key of the mouse's: an arrow going down and up, or a button's code.
;; In: B = the key: UP, DOWN, RIGHT, LEFT, LEFT_PRESS, RIGHT_PRESS, LEFT_RELEASE or RIGHT_RELEASE
.proc SendMouseKey
    ;; <Codes>: the up arrow.
    UP = 0

    ;; <Codes>: the down arrow.
    DOWN = 1

    ;; <Codes>: the right arrow.
    RIGHT = 2

    ;; <Codes>: the left arrow.
    LEFT = 3

    ;; <Codes>: the left button going down.
    LEFT_PRESS = 4

    ;; <Codes>: the right button going down.
    RIGHT_PRESS = 5

    ;; <Codes>: the left button going up.
    LEFT_RELEASE = 6

    ;; <Codes>: the right button going up.
    RIGHT_RELEASE = 7

    ;; The codes from here on are the buttons', which are sent as they are.
    FIRST_BUTTON_CODE = $60

    clr Work3
    ldx #Codes
    abx
    ldaa 0,x
    cmpa #FIRST_BUTTON_CODE
    bcc Send
    staa Work3
    Send:
    sei
    clrb
    jsr QueueReport
    bcc Done
    ldaa Work3
    beq Done
    oraa #KEY_UP
    clr Work3
    bra Send
    Done:
    cli
    rts

    ;; The codes.
    Codes:
    .byte UP_KEY, DOWN_KEY, RIGHT_KEY, LEFT_KEY
    .byte LEFT_BUTTON_KEY, RIGHT_BUTTON_KEY, LEFT_BUTTON_KEY | KEY_UP, RIGHT_BUTTON_KEY | KEY_UP
.endproc
