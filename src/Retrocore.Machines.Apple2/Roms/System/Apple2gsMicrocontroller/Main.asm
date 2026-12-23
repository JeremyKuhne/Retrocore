; retrocore: style=strict
;; The start, the loop that everything runs from, and the polls of the mouse and the keyboard

;; Timer 2's value at a tick.
TICK_START = $A3

;; Timer 2 has to be below this for a tick.
TICK_PASSED = $8A

;; Timer 1, which runs around in 37 counts, has to be below this for a tick that comes early. Once timer 2 is below $80,
;; 36 counts after the last tick, one comes anyway.
TICK_PHASE = $0C

;; Timer X's start, and its prescaler's: the program starts again after about 0.28 s without a poll of the bus.
WATCHDOG = $FA

;; Timer X has to be below this for a poll of the bus: 7 counts of about 1.1 ms.
POLL_PASSED = $F4

;; The settings without the 65C816's: the mouse at address 3 and the keyboard at 2.
DEFAULT_ADDRESSES = $32

;; The settings without the 65C816's: the third delay and the fifth speed.
DEFAULT_REPEAT = $24

;; Where a reset starts the program. It waits for the 65C816's <DoCommand::Sync>, and goes on without it, with its own
;; settings, when none comes.
.proc StartProgram
    ldx #STACK_TOP
    txs
    .if ROM_VERSION = 3
    stx StackMark
    sei
    .else
    sei
    nop
    .endif
    clt
    cld
    .if ROM_VERSION = 3
    ldx #ProgramState2 - KeyFlags
    .endif
    jsr ClearVariables::SetPorts
    .if ROM_VERSION = 3
    ldm #1,MouseStep
    .endif

    ;; The next try. <WriteGlu> left the number before the first one's in Y.
    ;; In: Y = the number of the try before
    Retry:
    iny

    ;; Gives up after the last try.
    ;; In: zero = Y is 0
    CheckTries:
    beq UseDefaults
    jsr \ReadByte
    bcc Retry
    cmp #DoCommand::SYNC
    bne CheckTries
    jsr DoCommand::SetByte
    bra StartLoop
.endproc

;; Clears the variables, and sets the timers and the ports.
;; In: X = how many variables after <KeyFlags> to clear, in the second chip
.proc ClearVariables
    .if ROM_VERSION = 3
    ldm #0,TimerControl
    lda #53 - 2
    sta Prescaler12
    lda #37 - 1
    sta Timer1
    sta Timer2

    ;; Clears the variables and sets the ports, not the timers.
    ;; In: X = how many variables after <KeyFlags> to clear
    SetPorts:
    lda #0
    sta TimerControl
    sta InterruptControl

    ;; Clears them, the last first.
    ClearNext:
    sta KeyFlags,X
    dex
    bpl ClearNext
    sta Disabled
    sta BusErrors
    sta GluDirection
    ldm #STROBE | GLU_FLAGS,Port2
    ldm #PORT_2_OUTPUTS,Port2Direction
    ldm #%11000111,Port3
    ldm #%00111000,Port3Direction
    ldm #%10110111,Port1
    ldm #%01111000,Port1Direction
    .else
    lda #0
    ldx #BusModifiers - KeyFlags

    ;; Clears them, the last first.
    ClearNext:
    sta KeyFlags,X
    dex
    bpl ClearNext
    sta BusErrors
    sta TimerControl
    sta InterruptControl
    lda #53 - 2
    sta Prescaler12
    lda #37 - 1
    sta Timer1
    sta Timer2

    ;; Sets the ports alone.
    SetPorts:
    lda #0
    sta GluDirection
    sta Port1Direction
    ldm #STROBE | GLU_FLAGS,Port2
    ldm #PORT_2_OUTPUTS,Port2Direction
    sta Port3
    ldm #%00111000,Port3Direction
    .endif

    ; No move of the mouse.
    jsr \WriteMouseY
    dey
    jmp WriteGlu
.endproc

.if ROM_VERSION = 1
;; Starts timer X, which <Interrupted> ends if it is not started again in time.
.proc StartWatchdog
    lda #WATCHDOG
    sta PrescalerX
    sta TimerX
    lda #TIMER_X_INTERRUPT
    sta TimerControl
    cli
    nop
    rts
.endproc
.endif

;; Goes on without the 65C816's settings.
.proc UseDefaults
    ldm #DEFAULT_ADDRESSES,Addresses
    ldm #DEFAULT_REPEAT,RepeatSettings
    ldm #0,Languages
    ldm #0,Modes
    .if ROM_VERSION = 3
    ldx #ProgramState2 - KeyFlags
    .endif
    jsr ClearVariables
    jsr ResetBus
.endproc

;; Starts the watchdog, and then the loop.
.proc StartLoop
    .if ROM_VERSION = 3
    jsr \StartWatchdog
    .else
    jsr StartWatchdog
    .endif
.endproc

;; Everything in turn, for ever: the Reset key, the tick, a poll of the bus, and the 65C816's commands.
.proc MainLoop
    .if ROM_VERSION = 1
    ;; The branches reach it.
    GoAskKeyboard = PollKeyboard
    .endif

    .if ROM_VERSION = 3
    ; The pins that no document explains.
    bbs PULSE_INPUT_2,Port1,CheckInput1
    jsr DoCharacter::Pulse2

    ;; The second of them.
    CheckInput1:
    bbs PULSE_INPUT_1,Port1,CheckReset
    jsr DoCharacter::Pulse1

    ;; Reset works with Control, or with a mode alone.
    CheckReset:
    bbs RESET_IN_REGISTER,Held,PullReset
    bbc RESET_DOWN,Held,LetReset
    bbs MODE_RESET_ALONE,Modes,PullReset
    bbc BUS_CONTROL,BusModifiers,CheckStickyControl
    .else
    ; Reset works with Control, or with a mode alone.
    bbs RESET_IN_REGISTER,Held,PullReset
    bbc BUILT_IN_RESET,Port2,CheckControl
    bbc RESET_DOWN,Held,LetReset

    ;; Control on either keyboard.
    CheckControl:
    bbs MODE_RESET_ALONE,Modes,PullReset
    bbc BUILT_IN_CONTROL,Port3,PullReset
    bbc BUS_CONTROL,BusModifiers,LetReset
    .endif

    ;; Holds the 65C816 in its reset while the key is down.
    PullReset:
    ldm #PORT_2_RESET_OUTPUTS,Port2Direction
    ldm #PORT_2_RESET,Port2
    .if ROM_VERSION = 3
    clb SETTING_OUTPUT,Port1
    clb NO_PULSE_2,Disabled
    clb NO_PULSE_1,Disabled
    .endif
    clb HAS_RESPONSE,ProgramState
    ldm #0,StatusByte
    bra CheckTurn

    .if ROM_VERSION = 3
    ;; A sticky Control does as well.
    CheckStickyControl:
    bbc STICKY_KEYS,ProgramState,LetReset
    bbs CONTROL_KEY,StickyModifiers,PullReset
    bbs CONTROL_KEY + 4,StickyModifiers,PullReset
    .endif

    ;; Lets the 65C816 run, and sees whether the time for a tick has passed.
    LetReset:
    ldm #PORT_2_OUTPUTS,Port2Direction
    lda Timer2
    bpl StartTick
    cmp #TICK_PASSED
    bcs CheckCommands
    lda Timer1
    cmp #TICK_PHASE
    bcs CheckCommands

    ;; A tick, about 120 times a second. It returns to <MainLoop>.
    StartTick:
    lda #TICK_START
    sta Timer2
    jmp Tick

    .if ROM_VERSION = 3
    ;; The branch below does not reach.
    GoServe:
    jmp ServeCommands
    .endif

    ;; The 65C816's turn.
    CheckCommands:
    .if ROM_VERSION = 3
    bbs SERVES_COMMANDS,ProgramState,GoServe
    .else
    bbs SERVES_COMMANDS,ProgramState,ServeCommands
    .endif

    ;; The bus's: the mouse, when enough time has passed.
    CheckTurn:
    bbs ASKS_KEYBOARD,ProgramState,GoAskKeyboard
    lda TimerX
    cmp #POLL_PASSED
    bcs EndTurn
    lda #0
    sta TimerControl
    .if ROM_VERSION = 3
    jsr \StartWatchdog
    .else
    jsr StartWatchdog
    .endif
    bbs MODE_MOUSE_OFF,Modes,GoAskKeyboard
    lda #GLU_MOUSE_FULL
    jsr \TestFlags
    .if ROM_VERSION = 3
    bcc AskMouse

    ;; The branches above do not reach.
    GoAskKeyboard:
    jmp PollKeyboard

    ;; Has the mouse send its register 0.
    AskMouse:
    .else
    bcs GoAskKeyboard

    ; Has the mouse send its register 0.
    .endif
    lda Addresses
    and #$F0
    jsr \Talk
    bcc MouseAsked

    .if ROM_VERSION = 3
    ; The horizontal move, with the second button in the top bit: 0 while it is down. The tracking makes a move of 3 or
    ; more longer.
    lda SecondByte
    bbs 7,A,SecondIsUp
    seb SECOND_BUTTON,Held
    bra BoostAcross

    ;; The second button is up.
    SecondIsUp:
    clb SECOND_BUTTON,Held

    ;; The move, in seven bits with its sign.
    BoostAcross:
    and #$7F
    bbc 6,A,BoostRight
    cmp #(-2) & $7F
    bcs KeepAcross
    sec
    sbc MouseBoost
    bra KeepAcross

    ;; To the right.
    BoostRight:
    cmp #3
    bcc KeepAcross
    clc
    adc MouseBoost

    ;; Keeps it in X.
    KeepAcross:
    seb 7,A
    tax
    jsr NoteMouseMove

    ; The vertical move, with the first button.
    lda FirstByte
    bbs 7,A,FirstIsUp
    seb FIRST_BUTTON,Held
    bra BoostAlong

    ;; The first button is up.
    FirstIsUp:
    clb FIRST_BUTTON,Held

    ;; The move, in seven bits with its sign.
    BoostAlong:
    and #$7F
    bbc 6,A,BoostDown
    cmp #(-2) & $7F
    bcs SendMove
    sec
    sbc MouseBoost
    bra SendMove

    ;; Down.
    BoostDown:
    cmp #3
    bcc SendMove
    clc
    adc MouseBoost

    ;; Gives the 65C816 both.
    SendMove:
    seb 7,A
    jsr NoteMouseMove
    jsr SendMouse
    .else
    lda FirstByte
    jsr \WriteMouseY
    lda SecondByte
    dey
    jsr \WriteGlu
    .endif

    ;; The keyboard is next if a device has asked for service, and the 65C816 otherwise.
    MouseAsked:
    seb ASKS_KEYBOARD,ProgramState
    bbs STATUS_REQUEST,StatusByte,EndPass

    ;; The bus's turn is over.
    EndTurn:
    seb SERVES_COMMANDS,ProgramState

    ;; Goes on while the stack is what it was.
    EndPass:
    tsx
    cpx #STACK_TOP
    .if ROM_VERSION = 3
    bne Interrupted
    lda StackMark
    cmp #STACK_TOP
    bne Interrupted
    jmp MainLoop
    .else
    beq MainLoop
    .endif
.endproc

;; Where the program comes when it has lost its way, by the watchdog's interrupt or by any other. It tells the
;; 65C816, and starts again.
.proc Interrupted
    ldy #STATUS_ABORTED

    ;; Again, while it is taken. The bytes after the first are $17, which <SendByte> leaves in Y.
    SendAgain:
    jsr \SendByte
    bcc SendAgain
.endproc

;; Starts the program again.
.proc Restart
    jmp StartProgram
.endproc

;; The 65C816's turn: an answer that waits, or a command, or else the status byte.
.proc ServeCommands
    clb SERVES_COMMANDS,ProgramState
    clb ASKS_KEYBOARD,ProgramState
    bbc HAS_RESPONSE,ProgramState,CheckCommand
    jsr SendResponse
    bra MainLoop::EndPass

    ;; Sees whether the 65C816 has sent one.
    CheckCommand:
    jsr \TestCommand
    bcs HasCommand
    jsr SendResponse::SendStatus
    bra MainLoop::EndPass

    ;; Does it.
    HasCommand:
    jsr DoCommand
    bra MainLoop::EndPass
.endproc

;; Asks the keyboard for its keys. While the queue is full, it asks for the modifier keys' register instead, so that no
;; key is lost and the ones that flush the queue and reset the machine still work. Returns to <MainLoop::EndTurn>.
.proc PollKeyboard
    bbs MODE_KEYBOARD_OFF,Modes,EndPoll
    clb RESET_IN_REGISTER,Held
    lda Addresses
    jsr \SwapLowHalf
    bbc QUEUE_FULL,QueueTail,AskKeys
    ora #KEYBOARD_REGISTER_2
    jsr \Talk
    bcc EndPoll
    lda FirstByte
    and #REGISTER_2_FLUSH
    bne CheckReset
    jsr \FlushQueue

    ;; Reset alone, or with Control.
    CheckReset:
    lda #REGISTER_2_RESET
    bbs MODE_RESET_ALONE,Modes,CheckKeys
    ora #REGISTER_2_CONTROL

    ;; Each key's bit is 0 while it is down.
    CheckKeys:
    and FirstByte
    bne ResetIsUp
    seb RESET_IN_REGISTER,Held
    bra EndPoll

    ;; Register 0: two keys' codes, with bit 7 set for one that went up. The Reset key has two, both $7F.
    AskKeys:
    jsr \Talk
    bcc EndPoll
    lda FirstByte
    cmp SecondByte
    bne TakeKeys
    cmp #$7F
    bne CheckNone
    seb RESET_DOWN,Held
    bra EndPoll

    ;; Two $FF are Reset going up.
    CheckNone:
    cmp #$FF
    .if ROM_VERSION = 3
    bne TakeFirst
    .else
    bne TakeKeys
    .endif

    ;; Reset is up.
    ResetIsUp:
    clb RESET_DOWN,Held
    bra EndPoll

    .if ROM_VERSION = 3
    ;; The keys, in their order. With the sticky keys, the Delete that flushed the queue is not done again.
    TakeKeys:
    bbc STICKY_KEYS,ProgramState,TakeFirst
    bbc FLUSH_KEY,Disabled,TakeFirst
    clb FLUSH_KEY,Disabled
    cmp #CODE_DELETE
    beq TakeSecond

    ;; The first one.
    TakeFirst:
    jsr DoKeyCode

    ;; The second one.
    TakeSecond:
    .else
    ;; The keys, in their order.
    TakeKeys:
    jsr DoKeyCode
    .endif
    lda SecondByte
    jsr DoKeyCode

    ;; The next poll is the mouse's.
    EndPoll:
    clb ASKS_KEYBOARD,ProgramState
    .if ROM_VERSION = 3
    jmp MainLoop::EndTurn
    .else
    bra MainLoop::EndTurn
    .endif
.endproc
