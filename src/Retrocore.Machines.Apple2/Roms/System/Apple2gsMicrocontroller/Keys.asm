; retrocore: style=strict
;; The keys: from their codes to the queue, and from there to the 65C816, about 120 times a second

;; What happens at each tick: the first chip's built-in keyboard, the queue's next key, the key that went up, and the
;; repeat of the one that is down. Goes on to <MainLoop>.
.proc Tick
    .if ROM_VERSION = 1
    ; The columns, from the last. A key that has changed counts only if it had at the last look too.
    ldm #$FF,Port2
    ldx #9
    jsr \Delay
    ldm #10,Column

    ;; The next column.
    NextColumn:
    dec Column
    bmi KeepNewKeys
    lda Column
    tax
    seb STROBE_BIT,A
    sta Port2
    lda KeyMatrix,X
    eor Port1
    ldm #$FF,Port2
    beq NextColumn
    ldy #8

    ;; The next row, for a key whose bit has changed.
    ;; In: A = the bits of the rows that are left, at the top; Y = how many are left
    NextRow:
    dey
    bmi NextColumn
    asl A
    bcc NextRow
    sta ChangedKeys

    ; Its place is 8 times the column and the row.
    sty KeyPlace
    ldx Column
    txa
    jsr \SwapHalves
    lsr A
    ora KeyPlace
    sta KeyPlace
    lda RowBits,Y
    and KeyMatrix,X
    bne CheckPending
    seb WENT_UP,KeyPlace

    ;; Looks for it among those of the last look.
    CheckPending:
    lda KeyFlags
    lsr A
    lsr A
    and #3
    beq KeepNew
    dec A
    tax
    lda KeyPlace

    ;; The next one of them.
    ComparePending:
    cmp PendingKeys,X
    beq TakeKey
    dex
    bpl ComparePending

    ;; It is new. Three of them are kept.
    KeepNew:
    lda KeyFlags
    and #3
    tax
    cpx #3
    beq KeyDone
    lda KeyPlace
    sta NewKeys,X
    inc KeyFlags

    ;; Goes on.
    KeyDone:
    bra RestoreRows

    ;; It has changed for two looks.
    TakeKey:
    jsr DoBuiltInKey

    ;; Finds the row again, and goes on with the others. A key that went down has left its layout's number in <Layout>,
    ;; which is the same byte as <ChangedKeys>: other keys of the column that changed too can wait for later looks then.
    RestoreRows:
    jsr \FindKey::Row
    lda ChangedKeys
    bra NextRow

    ;; The new keys are the last look's now. <KEY_SENT> goes too.
    KeepNewKeys:
    lda KeyFlags
    and #%10110000
    bbc 0,KeyFlags,CheckCount1
    seb 2,A

    ;; The number's other bit.
    CheckCount1:
    bbc 1,KeyFlags,StoreCount
    seb 3,A

    ;; Keeps the number.
    StoreCount:
    sta KeyFlags
    ldx #2

    ;; Moves them.
    MoveNew:
    lda NewKeys,X
    sta PendingKeys,X
    dex
    bpl MoveNew
    .endif

    ; Without the queue's mode, the buttons are what the keys are now, and otherwise what they were with the key.
    bbs MODE_BUFFER,Modes,CheckQueue
    jsr \GetModifiers
    jsr \ShowButtons

    ;; The next key goes when a program has taken the last one, or at once without the mode.
    CheckQueue:
    jsr \TestQueue
    beq CheckKeyUp
    bbc MODE_BUFFER,Modes,TakeNext
    lda #GLU_KEY_FULL
    jsr \TestFlags
    bcs CheckKeyUp

    ;; A key is down. The key comes from the queue.
    TakeNext:
    lda #$80
    ldy #STROBE | GLU_KEY_DOWN
    jsr \WriteGlu
    ldx QueueHead
    ldy QueueCharacters,X
    lda QueueModifiers,X
    dex
    bpl KeepHead
    ldx #QUEUE_LAST

    ;; The queue has room again.
    KeepHead:
    stx QueueHead
    clb QUEUE_FULL,QueueTail
    seb KEY_SENT,KeyFlags
    cpy #DESK_MANAGER_CHARACTER
    bne SendKey

    ; The keys for the desk accessories go in the status byte.
    seb STATUS_DESK_MANAGER,StatusByte
    .if ROM_VERSION = 3
    jsr UseStickyKeys::Release
    .endif
    bra CheckKeyUp

    ;; Gives the 65C816 the modifier keys, then the character.
    ;; In: A = the modifier keys; Y = the character
    SendKey:
    sta GluData
    bbc MODE_BUFFER,Modes,WriteKey
    jsr \ShowButtons

    ;; The registers, as <WriteGlu> does it.
    WriteKey:
    ldm #STROBE | GLU_MODIFIERS,Port2
    ldm #$FF,GluDirection
    clb STROBE_BIT,Port2
    seb STROBE_BIT,Port2
    sty GluData
    ldm #STROBE | GLU_KEY,Port2
    clb STROBE_BIT,Port2
    seb STROBE_BIT,Port2
    ldm #0,GluDirection
    .if ROM_VERSION = 3
    jsr UseStickyKeys

    ;; Whether the last key is up.
    CheckKeyUp:
    bbc KEY_UP,LastCode,CheckRepeat
    jmp KeyIsUp

    ;; The key is down: counts to its repeat. A key of the keypad's mouse repeats whatever the settings say.
    CheckRepeat:
    bbs REPEATS,RepeatSettings,CountRepeat
    bbs MOUSE_KEY_DOWN,Held,CountDelay
    bbs REPEAT_OFF,RepeatSettings,Done

    ;; The delay.
    CountDelay:
    dec RepeatCount
    bne Done
    seb REPEATS,RepeatSettings
    bbc MOUSE_KEY_DOWN,Held,RepeatNow
    ldx MouseAcceleration
    lda MouseIntervals,X
    sta MouseInterval
    clb MOVES_3,ProgramState2
    clb MOVES_2,ProgramState2

    ;; The keypad's mouse speeds up: each move comes a tick sooner than the one before, down to the highest speed's
    ;; time. The two highest speeds have none, and then move farther each time.
    SpeedMouse:
    lda MouseInterval
    ldx MouseSpeed
    cpx #9
    bcs SpeedTo3
    cpx #8
    bcs SpeedTo2
    cmp MouseTimes,X
    bcc KeepInterval

    ;; A tick less.
    Sooner:
    dec MouseInterval

    ;; The time is the interval.
    KeepInterval:
    lda MouseInterval

    ;; Until the next move.
    SetCount:
    sta RepeatCount
    bra DoRepeat

    ;; The highest speed moves 3 at a time, once there is no time left.
    SpeedTo3:
    tax
    bne Sooner
    seb MOVES_3,ProgramState2
    bra SetCount

    ;; The one below it moves 2.
    SpeedTo2:
    tax
    bne Sooner
    seb MOVES_2,ProgramState2
    bra SetCount

    ;; Repeats a character.
    RepeatNow:
    jsr SetRepeatTime

    ;; Repeats the key.
    DoRepeat:
    jsr RepeatKey

    ;; Goes on.
    Done:
    jmp MainLoop

    ;; The delay is over.
    CountRepeat:
    dec RepeatCount
    bpl Done
    lda LastCharacter
    clb 7,A
    bbs MOUSE_KEY_DOWN,Held,SpeedMouse

    ; Control speeds it up.
    bbs CONTROL_KEY,BusModifiers,CheckFast
    bbs CONTROL_KEY + 4,StickyModifiers,CheckFast
    bbs CONTROL_KEY,StickyModifiers,CheckFast
    bbc FAST_REPEAT,KeyFlags,RepeatNow
    clb FAST_REPEAT,KeyFlags
    bra RepeatNow
    .else

    ;; Whether the last key is up: of the bus's, or else all of the built-in keyboard's.
    CheckKeyUp:
    bbc BUILT_IN_KEY_DOWN,Held,CheckBusKey
    ldx #10 - 1
    lda #$FF

    ;; The next column.
    CompareColumn:
    cmp KeyMatrix,X
    bne CheckRepeat
    dex
    bpl CompareColumn

    ;; No key is down. The 65C816 learns it once it has all the keys.
    KeyIsUp:
    jsr StopRepeat
    bbs KEY_SENT,KeyFlags,Done
    jsr \TestQueue
    bne Done
    lda #$7F
    ldy #STROBE | GLU_KEY_DOWN
    jsr \WriteGlu
    lda #GLU_KEY_FULL
    jsr \TestFlags
    bcs Done

    ; The modifier keys as they are now, for a program that looks at them without a key.
    jsr \GetModifiers
    seb MODIFIERS_CHANGED,A
    ldy #STROBE | GLU_MODIFIERS
    jsr \WriteGlu
    bbc MODE_BUFFER,Modes,Done
    jsr \ShowButtons
    bra Done

    ;; The bus's last key.
    CheckBusKey:
    bbs KEY_UP,LastCode,KeyIsUp

    ;; The key is down: counts to its repeat.
    CheckRepeat:
    bbs REPEATS,RepeatSettings,CountRepeat
    bbs REPEAT_OFF,RepeatSettings,Done
    dec RepeatCount
    bne Done
    seb REPEATS,RepeatSettings

    ;; Repeats it.
    RepeatNow:
    jsr SetRepeatTime

    ;; Repeats the key.
    DoRepeat:
    jsr RepeatKey

    ;; Goes on.
    Done:
    jmp MainLoop

    ;; The delay is over. Control speeds it up, unless the speed's setting has bit 3, which no document has.
    CountRepeat:
    dec RepeatCount
    bpl Done
    bbs 3,RepeatSettings,RepeatNow
    bbc BUILT_IN_CONTROL,Port3,CheckFast
    bbs BUS_CONTROL,BusModifiers,CheckFast
    bbc FAST_REPEAT,KeyFlags,RepeatNow
    clb FAST_REPEAT,KeyFlags
    clb CONTROL_KEY,LastModifiers
    bra RepeatNow
    .endif

    ;; Looks whether the character is one of those that it speeds up: the arrows, and the space bar and Delete with a
    ;; mode.
    CheckFast:
    .if ROM_VERSION = 1
    lda LastCharacter
    clb 7,A
    .endif
    ldx #4 - 1
    bbc MODE_FAST_SPACE,Modes,CompareFast
    inx
    inx

    ;; The next one.
    CompareFast:
    cmp FastCharacters,X
    beq RepeatFast
    dex
    bpl CompareFast
    bmi RepeatNow

    ;; Half the time, or a quarter of it with a mode, but two ticks at least.
    RepeatFast:
    jsr SetRepeatTime
    lsr A
    bbc MODE_FOUR_TIMES,Modes,CheckLeast
    lsr A

    ;; Not less than two ticks, which is a count of 1.
    CheckLeast:
    cmp #1
    bcs KeepFast
    lda #1

    ;; Keeps the time. The character's modifier keys show Control with ROM 03, and Shift with the others.
    KeepFast:
    sta RepeatCount
    seb FAST_REPEAT,KeyFlags
    .if ROM_VERSION = 3
    seb CONTROL_KEY,LastModifiers
    .else
    seb SHIFT_KEY,LastModifiers
    .endif
    bra DoRepeat
.endproc

;; Sets the time to the key's next repeat, from the speed's setting.
;; Out: A, RepeatCount = the ticks, less one
.proc SetRepeatTime
    lda RepeatSettings
    .if ROM_VERSION = 3
    and #$0F
    tax
    lda RepeatTimes,X
    sta RepeatCount
    rts
    .else
    and #7
    tax
    lda RepeatTimes,X
    bra StopRepeat::SetCount
    .endif
.endproc

.if ROM_VERSION = 3
;; What happens at each tick while no key is down, besides what the queue has: the modifier keys, by themselves. Goes on
;; to <MainLoop>.
.proc KeyIsUp
    jsr StopRepeat
    bbc KEY_SENT,KeyFlags,LookAtModifiers
    clb KEY_SENT,KeyFlags
    bra Done

    ;; The 65C816 learns that no key is down once it has them all. The sticky keys work without that.
    LookAtModifiers:
    bbs STICKY_KEYS,ProgramState,CountModifiers
    jsr \TestQueue
    bne Done
    lda #$7F
    ldy #STROBE | GLU_KEY_DOWN
    jsr \WriteGlu
    lda #GLU_KEY_FULL
    jsr \TestFlags
    bcs Done

    ;; Counts how often each modifier key has gone down or up. <Scratch> is what the 65C816 gets, whatever comes of it.
    CountModifiers:
    jsr \GetModifiers
    seb MODIFIERS_CHANGED,A
    sta Scratch
    lda ModifiersNow
    tay
    clc
    eor ModifiersBefore
    beq SendModifiers
    bbc STICKY_KEYS,ProgramState,CountForStart

    ; The sticky keys are on: the count's low bits say what Shift is to do.
    tax
    sty ModifiersBefore
    bbc SHIFT_KEY,A,CheckShiftHeld
    inc ShiftControlCounts
    lda ShiftControlCounts
    and #$0F
    cmp #2
    beq ShiftOnce
    cmp #4
    beq LockShift
    cmp #6
    beq LetShiftGo
    cmp #8
    beq ShiftOnce
    cmp #10
    beq ChangeSticky
    bra CountControl

    ;; The sticky keys are off: Shift, five times down and up by itself, turns them on.
    ;; In: A = the keys that have changed; Y = the ones that are down
    CountForStart:
    and #%11111110
    bne StopCount
    sty ModifiersBefore
    inc ShiftControlCounts
    lda ShiftControlCounts
    cmp #10
    bne SendModifiers

    ;; Turns them on or off.
    ChangeSticky:
    lda ProgramState
    eor #1 << STICKY_KEYS
    sta ProgramState

    ;; Another key has changed: the count starts again.
    StopCount:
    jsr StickyOff::Clear

    ;; Gives the 65C816 the modifier keys, for a program that looks at them without a key.
    SendModifiers:
    lda Scratch
    ldy #STROBE | GLU_MODIFIERS
    jsr \WriteGlu
    bbc MODE_BUFFER,Modes,Done
    jsr \ShowButtons

    ;; Goes on.
    Done:
    jmp MainLoop
.endproc

;; Turns the sticky keys off.
.proc StickyOff
    clb STICKY_KEYS,ProgramState

    ;; Lets them all go, and forgets the counts.
    Clear:
    lda #0
    sta ModifiersBefore
    sta ShiftControlCounts
    sta OptionCommandCounts
    sta StickyModifiers
    rts
.endproc

;; Shift is down until the next key.
.proc ShiftOnce
    seb SHIFT_KEY,StickyModifiers
    bra CountControl
.endproc

;; Shift stays down.
.proc LockShift
    seb SHIFT_KEY + 4,StickyModifiers
    bra CountControl
.endproc

;; Shift goes up. Its count starts again only if a key has come meanwhile; otherwise it goes on to the five times that
;; turn the sticky keys off.
.proc LetShiftGo
    clb SHIFT_KEY + 4,StickyModifiers
    clb SHIFT_KEY,StickyModifiers
    bbc SHIFT_USED,ProgramState2,CountControl
    clb SHIFT_USED,ProgramState2
    lda ShiftControlCounts
    and #$F0
    sta ShiftControlCounts
    bra CountControl
.endproc

;; Another key has changed. Shift's count starts again unless it is down, sticky or not.
.proc CheckShiftHeld
    bbs 0,ShiftControlCounts,CountControl
    lda StickyModifiers
    and #%00010001
    bne CountControl
    lda ShiftControlCounts
    and #$F0
    sta ShiftControlCounts
.endproc

;; The same for Control, whose count is the high half: down until the next key, locked, and up.
;; In: X = the keys that have changed
.proc CountControl
    txa
    bbc CONTROL_KEY,A,CountOption
    lda ShiftControlCounts
    clc
    adc #$10
    sta ShiftControlCounts
    and #$F0
    cmp #$20
    beq Once
    cmp #$40
    beq Lock
    cmp #$60
    bne CountOption
    clb CONTROL_KEY + 4,StickyModifiers
    clb CONTROL_KEY,StickyModifiers
    lda ShiftControlCounts
    and #$0F
    sta ShiftControlCounts
    bra CountOption

    ;; Down until the next key.
    Once:
    seb CONTROL_KEY,StickyModifiers
    bra CountOption

    ;; Stays down.
    Lock:
    seb CONTROL_KEY + 4,StickyModifiers
.endproc

;; The same for Option, whose count is the low half.
;; In: X = the keys that have changed
.proc CountOption
    txa
    bbc OPTION_KEY,A,CountCommand
    lda OptionCommandCounts
    inc A
    sta OptionCommandCounts
    and #$0F
    cmp #2
    beq Once
    cmp #4
    beq Lock
    cmp #6
    bne CountCommand
    clb OPTION_KEY,StickyModifiers
    clb OPTION_KEY - 4,StickyModifiers
    lda OptionCommandCounts
    and #$F0
    sta OptionCommandCounts
    bra CountCommand

    ;; Down until the next key.
    Once:
    seb OPTION_KEY - 4,StickyModifiers
    bra CountCommand

    ;; Stays down.
    Lock:
    seb OPTION_KEY,StickyModifiers
.endproc

;; The same for Command, whose count is the high half.
;; In: X = the keys that have changed
.proc CountCommand
    txa
    bbc COMMAND_KEY,A,GoDone
    lda OptionCommandCounts
    clc
    adc #$10
    sta OptionCommandCounts
    and #$F0
    cmp #$20
    beq Once
    cmp #$40
    beq Lock
    cmp #$60
    bne Done
    clb COMMAND_KEY,StickyModifiers
    clb COMMAND_KEY - 4,StickyModifiers
    lda OptionCommandCounts
    and #$0F
    sta OptionCommandCounts
    bra Done

    ;; Down until the next key.
    Once:
    seb COMMAND_KEY - 4,StickyModifiers

    ;; Nothing more to count.
    GoDone:
    bra Done

    ;; Stays down.
    Lock:
    seb COMMAND_KEY,StickyModifiers

    ;; Goes on.
    Done:
    jmp KeyIsUp::SendModifiers
.endproc

;; Forgets the count for the sticky keys when the mouse moves between two of Shift's.
;; In: A = one of the mouse's two bytes
;; Out: A = the same
.proc NoteMouseMove
    tay
    and #$3F
    beq PlainReturn

    ;; The same, for a key of the keypad's mouse. While the sticky keys are on, it does nothing.
    ;; In: Y = the byte
    ;; Out: A = the byte
    Forget:
    bbs STICKY_KEYS,ProgramState,PlainReturn
    jsr StickyOff::Clear

    ;; Gives the byte back.
    PlainReturn:
    tya
    rts
.endproc

;; Lets the sticky keys go that are down until the next key, because one has gone. A modifier key that is held while the
;; other goes turns them all off.
.proc UseStickyKeys
    bbc STICKY_KEYS,ProgramState,TurnOff
    lda ModifiersNow
    beq Release

    ;; Off, or never on.
    TurnOff:
    jmp StickyOff

    ;; Each one goes, with its count, unless it is locked.
    Release:
    bbs COMMAND_KEY,StickyModifiers,ReleaseOption
    clb COMMAND_KEY - 4,StickyModifiers
    clb 5,OptionCommandCounts

    ;; Option.
    ReleaseOption:
    bbs OPTION_KEY,StickyModifiers,ReleaseControl
    clb OPTION_KEY - 4,StickyModifiers
    clb 1,OptionCommandCounts

    ;; Control.
    ReleaseControl:
    bbs CONTROL_KEY + 4,StickyModifiers,ReleaseShift
    clb CONTROL_KEY,StickyModifiers
    clb 5,ShiftControlCounts

    ;; Shift.
    ReleaseShift:
    bbs SHIFT_KEY + 4,StickyModifiers,KeepShift
    clb SHIFT_KEY,StickyModifiers
    lda ShiftControlCounts
    and #$F0
    sta ShiftControlCounts
    rts

    ;; It is locked: once it goes up, its count starts again.
    KeepShift:
    seb SHIFT_USED,ProgramState2
    rts
.endproc
.else
;; Takes a key of the built-in keyboard.
;; In: KeyPlace = the key's place, with <WENT_UP>
.proc DoBuiltInKey
    jsr \FindKey
    bbc WENT_UP,KeyPlace,GoesDown
    ora KeyMatrix,X
    sta KeyMatrix,X
    rts

    ;; It goes down. While the queue is full, it is left as new, for the next look.
    GoesDown:
    seb BUILT_IN_KEY_DOWN,Held
    bbs QUEUE_FULL,QueueTail,GetKeys
    eor #$FF
    and KeyMatrix,X
    sta KeyMatrix,X

    ;; Goes on as with the bus's keys.
    GetKeys:
    jsr \GetModifiers
.endproc
.endif

;; Takes a key by its place: the keys that do something with Control and Command, and the others' characters.
;; In: A = the modifier keys; KeyPlace = the key's place
.proc DoPlace
    bbc CONTROL_KEY,A,DoCharacter
    bbc COMMAND_KEY,A,DoCharacter
    ldx KeyPlace
    cpx #PLACE_DELETE
    beq Flush
    cpx #PLACE_ESCAPE
    bne DoCharacter

    ; Escape asks for the desk accessories. The bit marks it as repeated in the queue; <QueueKey> does not keep it, so
    ; the character repeats while the key is down.
    ldy #DESK_MANAGER_CHARACTER
    seb NO_REPEAT,A
    .if ROM_VERSION = 3
    jmp AddCharacter::Queue
    .else
    bra AddCharacter::Queue
    .endif

    ;; A place that comes from the bus.
    ;; In: A = the place; Y = the bus's code
    FromBus:
    sta KeyPlace
    jsr \KeepCode
    bra DoPlace

    ;; Delete flushes the queue.
    Flush:
    seb NO_REPEAT,LastModifiers
    .if ROM_VERSION = 3
    bbc STICKY_KEYS,ProgramState,FlushNow
    seb FLUSH_KEY,Disabled
    jsr UseStickyKeys::Release

    ;; Flushes it.
    FlushNow:
    .endif
    jmp FlushQueue
.endproc

.if ROM_VERSION = 3
;; Finds the character of a place, and puts it in the queue. With Shift and Command, two of the keys 1 to 9 pulse port
;; 1's outputs instead, as its inputs do.
;; In: A = the modifier keys; KeyPlace = the key's place
.proc DoCharacter
    pha
    bbc COMMAND_KEY,A,FindIt
    bbc SHIFT_KEY,A,FindIt
    ldx PulseSettings
    lda PulseKeys,X
    cmp KeyPlace
    bne CheckKey1
    pla
    jsr UseStickyKeys

    ;; Pulses <PULSE_2>.
    Pulse2:
    bbs NO_PULSE_2,Disabled,PulsesUp
    clb PULSE_2,Port1
    bra PulsesUp

    ;; The other one.
    CheckKey1:
    ldx PulseSettings + 1
    lda PulseKeys,X
    cmp KeyPlace
    bne FindIt
    pla
    jsr UseStickyKeys

    ;; Pulses <PULSE_1>.
    Pulse1:
    bbs NO_PULSE_1,Disabled,PulsesUp
    clb PULSE_1,Port1

    ;; Both are 1 again.
    PulsesUp:
    seb PULSE_2,Port1
    seb PULSE_1,Port1
    rts

    ;; Another key.
    FindIt:
    jsr FindCharacter
    pla
.endproc

;; Puts a character in the queue, or does what the key does for the keypad's mouse. The bus's two codes that have no
;; place count as the keypad's.
;; In: A = the modifier keys; Character = the character, with bit 7 set for a key of the keypad
.proc AddCharacter
    ldy Character
    bpl Queue
    seb KEYPAD_KEY,A
    sta LastModifiers
    clb 7,Character
    ldy Character
    sty LastCharacter

    ; Clear turns the keypad's mouse off, and with Shift and Command it turns it on.
    cpy #$18
    bne CheckMouseKeys
    bbc MOUSE_KEYS,ProgramState,CheckMouseStart
    clb MOUSE_KEYS,ProgramState
    bra ClearDone

    ;; Turns it on.
    CheckMouseStart:
    bbc COMMAND_KEY,A,Queue
    bbc SHIFT_KEY,A,Queue
    lda ProgramState
    eor #1 << MOUSE_KEYS
    sta ProgramState

    ;; The key does nothing else.
    ClearDone:
    seb NO_REPEAT,LastModifiers
    jsr UseStickyKeys
    jmp StopRepeat

    ;; The keypad's mouse: period, slash and minus, equals and star, and the digits.
    CheckMouseKeys:
    bbc MOUSE_KEYS,ProgramState,Queue
    seb MOUSE_KEY_DOWN,Held
    pha
    jsr NoteMouseMove::Forget
    pla
    cpy #'.'
    beq LetFirstGo
    bcs CheckSecond
    cpy #','
    beq LetFirstGo
    cpy #'*'
    beq StartStep
    cpy #'-'
    bne CheckDigit

    ;; Holds the second button down: minus until it goes up, and equals for longer.
    HoldSecond:
    seb SECOND_LOCK,ProgramState
    bra ClickMouse::Buttons

    ;; Star says that the next digit is the step, and the second one makes the step 1.
    StartStep:
    bbs SETS_STEP,MouseStep,UseOneStep
    seb SETS_STEP,MouseStep
    rts

    ;; The step is 1.
    UseOneStep:
    ldm #1,MouseStep
    rts

    ;; Period, or comma, lets the first button go.
    LetFirstGo:
    clb FIRST_LOCK,ProgramState
    bra ClickMouse::Buttons

    ;; Slash lets the second one go.
    LetSecondGo:
    clb SECOND_LOCK,ProgramState
    bra ClickMouse::Buttons

    ;; Slash and equals.
    CheckSecond:
    cpy #'/'
    beq LetSecondGo
    cpy #'='
    beq HoldSecond

    ;; The digits.
    CheckDigit:
    cpy #'0'
    bcc Queue
    cpy #'9' + 1
    bcs Queue
    jsr StopRepeat
    bbc SETS_STEP,MouseStep,MoveMouse
    tya
    and #$0F
    bne SetStep
    ora #10

    ;; The digit is the step, and 0 is 10.
    SetStep:
    sta MouseStep
    rts

    ;; Puts it in the queue.
    ;; In: A = the modifier keys; Y = the character
    Queue:
    clb MOUSE_KEY_DOWN,Held
    jsr QueueKey
.endproc
.else
;; Finds the character of a place, and puts it in the queue.
;; In: A = the modifier keys; KeyPlace = the key's place
.proc DoCharacter
    pha
    jsr FindCharacter
    pla
.endproc

;; Puts a character in the queue.
;; In: A = the modifier keys; Character = the character, with bit 7 set for a key of the keypad
.proc AddCharacter
    ldy Character
    bpl Queue
    seb KEYPAD_KEY,A
    clb 7,Character
    ldy Character

    ;; Puts it there.
    ;; In: A = the modifier keys; Y = the character
    Queue:
    jsr QueueKey
.endproc
.endif

;; Starts the delay before the repeat again.
.proc StopRepeat
    clb REPEATS,RepeatSettings
    clb FAST_REPEAT,KeyFlags
    .if ROM_VERSION = 3
    bbs MOUSE_KEY_DOWN,Held,UseMouseDelay
    lda RepeatSettings
    bra FindDelay

    ;; The keypad's mouse has its own delay.
    UseMouseDelay:
    lda MouseSettings

    ;; Finds the ticks.
    FindDelay:
    .else
    lda RepeatSettings
    .endif
    jsr \SwapHalves
    and #7
    tax
    lda RepeatDelays,X

    ;; Sets the count.
    ;; In: A = the ticks to the first repeat, or those to a later one, less one
    SetCount:
    sta RepeatCount
    rts
.endproc

.if ROM_VERSION = 3
;; Holds the mouse's first button down, for the keypad's 5 until it goes up, and for its 0 for longer.
.proc ClickMouse
    seb FIRST_LOCK,ProgramState

    ;; Gives the 65C816 the buttons alone, without a move.
    Buttons:
    seb NO_REPEAT,LastModifiers
    lda #NO_MOVE
    tax
.endproc

;; Gives the 65C816 a move of the mouse, with the buttons: the mouse's own, and the keypad's while it has the mouse.
;; In: A = the vertical move, with bit 7 set; X = the horizontal one, with bit 7 set
.proc SendMouse
    ; The first button. Its bit is 0 while it is down.
    bbc FIRST_LOCK,ProgramState,CheckFirst
    bbs MOUSE_KEYS,ProgramState,FirstDown
    clb FIRST_LOCK,ProgramState

    ;; The mouse's own.
    CheckFirst:
    bbc FIRST_BUTTON,Held,SendAlong

    ;; It is down.
    FirstDown:
    clb 7,A

    ;; The vertical move, and the second button.
    SendAlong:
    jsr \WriteMouseY
    txa
    bbc SECOND_LOCK,ProgramState,CheckSecond
    bbs MOUSE_KEYS,ProgramState,SecondDown
    clb SECOND_LOCK,ProgramState

    ;; The mouse's own.
    CheckSecond:
    bbc SECOND_BUTTON,Held,SendAcross

    ;; It is down.
    SecondDown:
    clb 7,A

    ;; The horizontal move.
    SendAcross:
    dey
    jmp WriteGlu
.endproc

;; Moves the mouse for one of the keypad's digits, away from the 5 in the middle: by <MouseStep> as the key goes down,
;; and by 1, 2 or 3 as it repeats. 5 and 0 are the button instead.
;; In: Y = the digit's character
.proc MoveMouse
    tya
    and #$0F
    asl A
    tay
    beq ClickMouse
    cpy #5 * 2
    beq ClickMouse
    clc
    bbs REPEATS,RepeatSettings,Repeated

    ; The horizontal move: the table has 1, 0 or -1.
    lda MouseMoves,Y
    tax
    and #$7F
    beq GetAlong
    lda MouseStep
    and #$0F
    sta Scratch
    txa
    and #%11000000
    adc Scratch
    bbc 6,A,KeepAcross
    eor #%00111111
    inc A

    ;; Keeps it.
    KeepAcross:
    tax

    ;; The vertical one.
    GetAlong:
    dey
    lda MouseMoves,Y
    tay
    and #$7F
    bne StepAlong
    tya
    bra SendMouse

    ;; By the step.
    StepAlong:
    lda MouseStep
    and #$0F
    sta Scratch
    tya
    and #%11000000
    adc Scratch
    bbc 6,A,SendMouse
    eor #%00111111
    inc A
    bra SendMouse

    ;; The key repeats: a move of 1, and 1 or 2 more at the two highest speeds.
    Repeated:
    lda MouseMoves,Y
    tax
    and #$7F
    beq GetAlongRepeated
    bbc MOVES_3,ProgramState2,CheckAcross2
    bbc 6,A,Right2
    dex
    bra Left1

    ;; One more.
    CheckAcross2:
    bbc MOVES_2,ProgramState2,GetAlongRepeated
    bbc 6,A,Right1

    ;; To the left.
    Left1:
    dex
    bra GetAlongRepeated

    ;; To the right, by two more.
    Right2:
    inx

    ;; By one more.
    Right1:
    inx

    ;; The vertical move.
    GetAlongRepeated:
    dey
    lda MouseMoves,Y
    tay
    and #$7F
    beq SendRepeated
    bbc MOVES_3,ProgramState2,CheckAlong2
    bbc 6,A,Down2
    dey
    bra Up1

    ;; One more.
    CheckAlong2:
    bbc MOVES_2,ProgramState2,SendRepeated
    bbc 6,A,Down1

    ;; Up.
    Up1:
    dey
    bra SendRepeated

    ;; Down, by two more.
    Down2:
    iny

    ;; By one more.
    Down1:
    iny

    ;; Gives the 65C816 both.
    SendRepeated:
    tya
    jmp SendMouse
.endproc

;; A mouse's byte without a move or a button.
NO_MOVE = $80

;; A mouse's byte for a move of 1 to the right or down.
MOVE_ON = $81

;; A mouse's byte for a move of 1 to the left or up.
MOVE_BACK = $FF

;; The moves of the keypad's digits, two bytes each: the vertical one, at twice the digit less one, and the horizontal
;; one after it.
MouseMoves:
    .byte 0
    .byte MOVE_ON, MOVE_BACK, MOVE_ON, NO_MOVE, MOVE_ON, MOVE_ON
    .byte NO_MOVE, MOVE_BACK, NO_MOVE, NO_MOVE, NO_MOVE, MOVE_ON
    .byte MOVE_BACK, MOVE_BACK, MOVE_BACK, NO_MOVE, MOVE_BACK, MOVE_ON
.endif

;; Takes a key of the bus that has gone down.
;; In: Y = its code
.proc KeyGoesDown
    jsr \GetModifiers
    lda Languages
    and #$0F
    tax

    ; A code past the table is its own character.
    tya
    cmp #KEY_CODES_SIZE
    bcs IsKeypad
    cpy #FIRST_CHARACTER_CODE
    lda KeyCodes,Y
    bcs KeypadCharacter
    .if ROM_VERSION = 3
    bmi NotAPlace
    jmp DoPlace::FromBus

    ;; A character, or a modifier key.
    NotAPlace:
    bbc 6,A,HasCharacter
    clb 6,A
    clb 7,A
    tay
    cpy #MODIFIER_CAPS_LOCK
    beq CapsLockDown
    lda ModifierBits,Y
    ora BusModifiers

    ;; Keeps them.
    ;; In: A = the modifier keys
    KeepModifiers:
    sta BusModifiers
    rts

    ;; Caps Lock turns its light on, with the lights' bits: 0 is on.
    CapsLockDown:
    seb CAPS_LOCK_KEY,BusModifiers
    ldm #%11111101,BusData
    bra SendLights

    ;; It turns the light off.
    CapsLockUp:
    clb CAPS_LOCK_KEY,BusModifiers
    ldm #%11111111,BusData

    ;; Has the keyboard take them, in register 2.
    SendLights:
    lda Addresses
    and #$0F
    ora #LISTEN_REGISTER_2
    jmp DoCommand::SendTwo
    .else
    bpl DoPlace::FromBus
    clb 7,A
    bbc 6,A,HasCharacter

    ; A modifier key: one more of its kind, unless their number has no room.
    clb 6,A
    tax
    lda ModifierSteps,X
    adc BusModifiers
    tay
    and ModifierMasks,X

    ;; Keeps the numbers.
    ;; In: Y = the numbers; zero = they are out of their range, and stay as they were
    KeepModifiers:
    beq PlainReturn
    tya
    sta BusModifiers

    ;; Done.
    PlainReturn:
    rts
    .endif

    ;; A key of the keypad. The two that have a period and a comma in the table are exchanged by the layout, by the
    ;; languages' top bit and by Shift, each one again.
    ;; In: A = the character, with bit 7 set for those two
    KeypadCharacter:
    bpl IsKeypad
    asl LayoutTraits,X
    bcc CheckLanguages
    eor #'.' ^ ','

    ;; By the languages.
    CheckLanguages:
    bbc 7,Languages,CheckShift
    eor #'.' ^ ','

    ;; By Shift.
    CheckShift:
    bbc SHIFT_KEY,Modifiers,IsKeypad
    eor #'.' ^ ','

    ;; Bit 7 says that it is on the keypad.
    IsKeypad:
    seb 7,A

    ;; Puts it in the queue.
    HasCharacter:
    sta Character
    jsr \KeepCode
    .if ROM_VERSION = 3
    jmp AddCharacter
    .else
    bra AddCharacter
    .endif
.endproc

;; Takes a key's code from the bus.
;; In: A = the code, with bit 7 set for a key that went up; $7F and $FF are none
.proc DoKeyCode
    tax
    asl A
    cmp #$7F << 1
    bcs PlainReturn
    lsr A
    tay

    ; With the mode, the keys around the space bar are where the IIe has them.
    bbc MODE_IIE_LAYOUT,Modes,CheckUp
    cmp #CODE_OPTION
    bne CheckCommand
    ldy #CODE_GRAVE

    ;; Command.
    CheckCommand:
    cmp #CODE_COMMAND
    bne CheckGrave
    ldy #CODE_BACKSLASH

    ;; The grave accent's key.
    CheckGrave:
    cmp #CODE_GRAVE
    bne CheckBackslash
    ldy #CODE_COMMAND

    ;; The backslash's key.
    CheckBackslash:
    cmp #CODE_BACKSLASH
    bne CheckUp
    ldy #CODE_OPTION

    ;; Down or up.
    CheckUp:
    txa
    .if ROM_VERSION = 3
    bmi GoesUp
    jmp KeyGoesDown

    ;; It goes up: a modifier key, whose bits are both set in the table, or another.
    GoesUp:
    cpy #KEY_CODES_SIZE
    bcs CheckLast
    lda KeyCodes,Y
    bpl CheckMouse
    bbs 6,A,ModifierUp

    ;; The two keys that click the keypad's mouse let the button go.
    CheckMouse:
    bbc MOUSE_KEYS,ProgramState,CheckLast
    cpy #CODE_KEYPAD_5
    beq LetFirstGo
    cpy #CODE_KEYPAD_MINUS
    bne CheckLast
    clb SECOND_LOCK,ProgramState
    bra SendButtons

    ;; 5 is the first button.
    LetFirstGo:
    clb FIRST_LOCK,ProgramState

    ;; Gives the 65C816 the buttons.
    SendButtons:
    cpy LastCode
    bne ToButtons
    seb KEY_UP,LastCode

    ;; The branch does not reach.
    ToButtons:
    jmp ClickMouse::Buttons

    ;; Only the last key that went down matters.
    CheckLast:
    .else
    bpl KeyGoesDown

    ; It goes up: a modifier key, whose bits are both set in the table, or another.
    lda KeyCodes,Y
    bpl CheckLast
    bbs 6,A,ModifierUp

    ;; Only the last key that went down matters.
    CheckLast:
    .endif
    cpy LastCode
    bne PlainReturn
    seb KEY_UP,LastCode

    ;; Done.
    PlainReturn:
    rts

    ;; A modifier key goes up.
    ;; In: A = its byte in the table
    ModifierUp:
    clb 7,A
    clb 6,A
    .if ROM_VERSION = 3
    tay
    cpy #MODIFIER_CAPS_LOCK
    bne ClearModifier
    jmp KeyGoesDown::CapsLockUp

    ;; Its bit goes.
    ClearModifier:
    lda ModifierBits,Y
    eor #$FF
    and BusModifiers
    jmp KeyGoesDown::KeepModifiers
    .else
    tax

    ; One less of its kind, unless there was none.
    sec
    lda BusModifiers
    sbc ModifierSteps,X
    tay
    and ModifierMasks,X
    cmp ModifierMasks,X
    bra KeyGoesDown::KeepModifiers
    .endif
.endproc

;; Repeats the last key, if it may and the queue is empty.
.proc RepeatKey
    bbs NO_REPEAT,LastModifiers,QueueKey::PlainReturn
    jsr \TestQueue
    bne QueueKey::PlainReturn
    ldy LastCharacter
    lda LastModifiers
    seb KEY_REPEATED,A
    .if ROM_VERSION = 3
    bbc MOUSE_KEY_DOWN,Held,QueueKey

    ; A key of the keypad's mouse moves it again. Star does nothing more.
    cpy #'*'
    beq QueueKey::PlainReturn
    jmp MoveMouse
    .endif
.endproc

;; Puts a key in the queue. A full queue loses it, and leaves the last key as it was.
;; In: A = the modifier keys; Y = the character
;; Out: LastCharacter = the character; LastModifiers = the modifier keys, without <NO_REPEAT>
.proc QueueKey
    ldx QueueTail
    bmi PlainReturn
    sty QueueCharacters,X
    sta QueueModifiers,X
    clb NO_REPEAT,A
    sty LastCharacter
    sta LastModifiers
    dex
    txa
    bpl CheckFull
    lda #QUEUE_LAST

    ;; It is full when the next place is the one that goes first.
    CheckFull:
    cmp QueueHead
    bne KeepTail
    seb QUEUE_FULL,A

    ;; Keeps the place.
    KeepTail:
    sta QueueTail

    ;; Done.
    PlainReturn:
    rts
.endproc
