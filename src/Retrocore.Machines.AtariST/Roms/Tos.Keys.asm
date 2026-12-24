; retrocore: style=strict
;; TOS: THE KEYS, THE MOUSE'S SETTINGS AND THE SYSTEM TIMER
;;
;; What the keys' numbers from the keyboard become: the shift keys' state, characters, and mouse movements with Alt; the
;; calls that set the mouse, the keys and the sound; and the system timer, with the keys' repeat and the sound lists.
;; Tos.asm describes the system as a whole.

;; Takes a key's number from the keyboard: 1 to $72 as a key goes down, and with bit 7 set as it goes up.
;; In: d0 = the number, a0 = <KeyQueue>'s address, a5 = 0
.proc TakeKey
    ; The shift keys change <ShiftKeys>.
    move.b [ShiftKeys,a5],d1
    cmpi.b #LEFT_SHIFT,d0
    bne NotLeftDown
    bset #LEFT_SHIFT_BIT,d1
    bra SetShiftKeys
    NotLeftDown:
    cmpi.b #LEFT_SHIFT | KEY_UP,d0
    bne NotLeftUp
    bclr #LEFT_SHIFT_BIT,d1
    bra SetShiftKeys
    NotLeftUp:
    cmpi.b #RIGHT_SHIFT,d0
    bne NotRightDown
    bset #RIGHT_SHIFT_BIT,d1
    bra SetShiftKeys
    NotRightDown:
    cmpi.b #RIGHT_SHIFT | KEY_UP,d0
    bne NotRightUp
    bclr #RIGHT_SHIFT_BIT,d1
    bra SetShiftKeys
    NotRightUp:
    cmpi.b #CONTROL,d0
    bne NotControlDown
    bset #CONTROL_BIT,d1
    bra SetShiftKeys
    NotControlDown:
    cmpi.b #CONTROL | KEY_UP,d0
    bne NotControlUp
    bclr #CONTROL_BIT,d1
    bra SetShiftKeys
    NotControlUp:
    cmpi.b #ALTERNATE,d0
    bne NotAlternateDown
    bset #ALTERNATE_BIT,d1
    bra SetShiftKeys
    NotAlternateDown:
    cmpi.b #ALTERNATE | KEY_UP,d0
    bne NotAlternateUp
    bclr #ALTERNATE_BIT,d1
    bra SetShiftKeys
    NotAlternateUp:
    cmpi.b #CAPS_LOCK,d0
    bne IsKey
    btst #CLICK_BIT,[conterm,a5]
    beq Flip
    move.l #KeySound,[SoundPlace,a5]
    move.b #0,[SoundDelay,a5]
    Flip:
    bchg #CAPS_LOCK_BIT,d1
    SetShiftKeys:
    move.b d1,[ShiftKeys,a5]
    rts

    ; Another key: it repeats from now on. Up to TOS 1.02 only the first key that is held does.
    IsKey:
    btst #KEY_UP_BIT,d0
    bne GoesUp
    .if TOS_VERSION < $104
    tst.b [RepeatedKey,a5]
    bne IsSecond
    .endif
    move.b d0,[RepeatedKey,a5]
    move.b [RepeatDelay],[DelayLeft,a5]
    move.b [RepeatRate],[RateLeft,a5]
    bra MakeKey

    .if TOS_VERSION < $104

    ; While a key is held, another one holds up its repeat: the counts are 0, so the timer needs 256 calls, about five
    ; seconds, to get to the next.
    IsSecond:
    move.b #0,[DelayLeft,a5]
    move.b #0,[RateLeft,a5]
    bra MakeKey
    .endif

    ; A key that goes up ends its repeat, or up to TOS 1.02 that of any other. Only Home and Insert count as they go up,
    ; with Alt, as the mouse's buttons.
    GoesUp:
    .if TOS_VERSION < $104
    tst.b [RepeatedKey,a5]
    beq IsOther
    .else
    move.b d0,d1
    bclr #KEY_UP_BIT,d1
    cmp.b [RepeatedKey,a5],d1
    bne IsOther
    .endif
    moveq #0,d1
    move.b d1,[RepeatedKey,a5]
    move.b d1,[DelayLeft,a5]
    move.b d1,[RateLeft,a5]
    IsOther:
    cmpi.b #HOME | KEY_UP,d0
    beq IsButton
    cmpi.b #INSERT | KEY_UP,d0
    bne.w KeyDone
    IsButton:
    btst #ALTERNATE_BIT,[ShiftKeys,a5]
    beq.w KeyDone
.endproc

;; Clicks, and makes a character of a key, or a mouse movement. The timer comes here too, to repeat a key.
;; In: d0 = the key's number, a0 = <KeyQueue>'s address, a5 = 0
.proc MakeKey
    btst #CLICK_BIT,[conterm,a5]
    beq Clicked
    .if TOS_VERSION >= $106
    movem.l d0-d2/a0-a2,-[a7]
    movea.l [kcl_hook,a5],a1
    jsr [a1]
    movem.l [a7]+,d0-d2/a0-a2
    .else
    move.l #KeySound,[SoundPlace,a5]
    move.b #0,[SoundDelay,a5]
    .endif

    ; The table, by Caps Lock and Shift. Shift makes other numbers of the function keys.
    Clicked:
    move.l a0,-[a7]
    moveq #0,d1
    move.b d0,d1
    movea.l [Keys,a5],a0
    andi.w #~KEY_UP & $7F,d0
    btst #CAPS_LOCK_BIT,[ShiftKeys,a5]
    beq HasTable
    movea.l [Keys + KeyTables::CAPS_LOCK,a5],a0
    HasTable:
    btst #RIGHT_SHIFT_BIT,[ShiftKeys,a5]
    bne IsShifted
    btst #LEFT_SHIFT_BIT,[ShiftKeys,a5]
    beq HasCharacter
    IsShifted:
    cmpi.b #F1,d0
    bcs UseShifted
    cmpi.b #F10,d0
    bhi UseShifted
    addi.w #SHIFTED_F1 - F1,d1
    moveq #0,d0
    bra.w PutKey
    UseShifted:
    movea.l [Keys + KeyTables::SHIFTED,a5],a0
    HasCharacter:
    move.b [0,a0,d0.w],d0
    btst #CONTROL_BIT,[ShiftKeys,a5]
    beq TestAlternate

    ; With Control, Return, Home, the arrows across, 2, 6 and the minus sign are special.
    cmpi.b #RETURN,d0
    bne NotReturn
    moveq #LINE_FEED,d0
    beq NotRight
    NotReturn:
    cmpi.b #HOME,d1
    bne NotHome
    addi.w #CONTROL_HOME - HOME,d1
    bra.w PutKey
    NotHome:
    cmpi.b #LEFT_ARROW,d1
    bne NotLeft
    moveq #CONTROL_LEFT,d1
    moveq #0,d0
    bra.w PutKey
    NotLeft:
    cmpi.b #RIGHT_ARROW,d1
    bne NotRight
    moveq #CONTROL_RIGHT,d1
    moveq #0,d0
    bra.w PutKey
    NotRight:
    cmpi.b #'2',d0
    bne Not2
    moveq #0,d0
    bra.w PutKey
    Not2:
    cmpi.b #'6',d0
    bne Not6
    moveq #$1E,d0
    bra.w PutKey
    Not6:
    cmpi.b #'-',d0
    .if TOS_VERSION < $104
    bne MakeControl
    .else
    bne TestAlternate
    .endif
    moveq #$1F,d0
    bra.w PutKey
    .if TOS_VERSION < $104
    MakeControl:
    andi.w #$1F,d0
    bra.w PutKey
    .endif

    ; With Alt, Help prints the screen, and the arrows, Home and Insert are the mouse.
    TestAlternate:
    btst #ALTERNATE_BIT,[ShiftKeys,a5]
    .if TOS_VERSION < $104
    beq.w PutKey
    .else
    beq.w TestControl
    .endif
    cmpi.b #HELP,d1
    bne NotHelp
    addq.w #1,[_prt_cnt,a5]
    movea.l [a7]+,a0
    bra.w KeyDone
    NotHelp:
    lea [ButtonKeys],a2
    moveq #4 - 1,d2
    NextButton:
    cmp.b [0,a2,d2.w],d1
    beq.w PressButton
    dbf d2,NextButton

    ; The arrows move the mouse by eight dots, or with Shift by one.
    cmpi.b #UP_ARROW,d1
    bne NotUp
    move.b #0,d1
    move.b #-MOUSE_STEP & $FFFF,d2
    move.b [ShiftKeys,a5],d0
    andi.b #SHIFT_KEYS,d0
    beq.w MoveMouse
    move.b #-1 & $FFFF,d2
    bra.w MoveMouse
    NotUp:
    cmpi.b #LEFT_ARROW,d1
    bne NotLeftArrow
    move.b #0,d2
    move.b #-MOUSE_STEP & $FFFF,d1
    move.b [ShiftKeys,a5],d0
    andi.b #SHIFT_KEYS,d0
    beq.w MoveMouse
    move.b #-1 & $FFFF,d1
    bra.w MoveMouse
    NotLeftArrow:
    cmpi.b #RIGHT_ARROW,d1
    bne NotRightArrow
    move.b #MOUSE_STEP,d1
    move.b #0,d2
    move.b [ShiftKeys,a5],d0
    andi.b #SHIFT_KEYS,d0
    beq.w MoveMouse
    move.b #1,d1
    bra.w MoveMouse
    NotRightArrow:
    cmpi.b #DOWN_ARROW,d1
    bne NotDown
    move.b #0,d1
    move.b #MOUSE_STEP,d2
    move.b [ShiftKeys,a5],d0
    andi.b #SHIFT_KEYS,d0
    beq.w MoveMouse
    move.b #1,d2
    bra.w MoveMouse

    ; With Alt, the digits have numbers of their own, and neither they nor the letters have a character.
    NotDown:
    .if TOS_VERSION >= $104
    btst #CONTROL_BIT,[ShiftKeys,a5]
    bne MakeControl
    .endif
    cmpi.b #KEY_1,d1
    bcs TestCapital
    cmpi.b #KEY_EQUALS,d1
    bhi TestCapital
    addi.b #ALTERNATE_1 - KEY_1,d1
    bra NoCharacter
    TestCapital:
    cmpi.b #'A',d0
    bcs TestSmall
    cmpi.b #'Z',d0
    bhi TestSmall
    NoCharacter:
    moveq #0,d0
    bra PutKey
    TestSmall:
    cmpi.b #'a',d0
    bcs PutKey
    cmpi.b #'z',d0
    bhi PutKey
    bra NoCharacter
    .if TOS_VERSION >= $104
    TestControl:
    btst #CONTROL_BIT,[ShiftKeys,a5]
    beq PutKey
    MakeControl:
    andi.w #$1F,d0
    .endif

    ; Puts the key in the queue: its number, the shift keys and the character.
    PutKey:
    asl.w #8,d1
    add.w d1,d0
    movea.l [a7]+,a0
    move.w [SerialBuffer::TAIL,a0],d1
    addq.w #KEY_BYTES,d1
    cmp.w [SerialBuffer::SIZE_BYTES,a0],d1
    bcs HasPlace
    moveq #0,d1
    HasPlace:
    cmp.w [6,a0],d1
    beq KeyDone
    movea.l [0,a0],a2
    swap d0
    move.w #0,d0
    move.b [ShiftKeys,a5],d0
    swap d0
    lsl.l #8,d0
    lsr.w #8,d0
    .if TOS_VERSION >= $104

    ; Control, Alt and Delete start the machine anew, and with the right Shift key they also clear its memory.
    move.l d0,d2
    bclr #CAPS_LOCK_BIT + 24,d2
    swap d2
    cmp.w #RESTART_KEYS,d2
    beq.w Restart
    cmp.w #CLEAR_KEYS,d2
    beq.w ClearMachine
    .endif
    btst #SHIFT_STATE_BIT,[conterm,a5]
    bne Store
    andi.l #KEY_WITHOUT_SHIFT,d0
    Store:
    .if TOS_VERSION < $104
    move.l d0,[0,a2,d1.w]
    .else
    and.l #$FFFF,d1
    move.l d0,[0,a2,d1.l]
    .endif
    move.w d1,[8,a0]
.endproc

;; Only returns: the end of <MakeKey>, and of keys that put nothing in the queue.
.proc KeyDone
    rts
.endproc

.if TOS_VERSION >= $106
;; <kcl_hook>'s routine: plays the sound of a key.
;; In: a5 = 0
;; Keeps: d0-d7, a0-a6
.proc ClickKey
    move.l #KeySound,[SoundPlace,a5]
    move.b #0,[SoundDelay,a5]
    rts
.endproc
.endif

;; Goes to <MidiRoutine>'s routine with a byte from the MIDI port.
;; In: d0 = the byte, a0 = <Midi>'s address, a5 = 0
.proc PassMidiByte
    movea.l [MidiRoutine,a5],a2
    jmp [a2]
.endproc

;; <MidiRoutine>'s routine: puts the byte in the MIDI port's queue. A byte that finds no room is lost.
;; In: d0 = the byte, a0 = <Midi>'s address
.proc TakeMidiByte
    move.w [SerialBuffer::TAIL,a0],d1
    addq.w #1,d1
    cmp.w [SerialBuffer::SIZE_BYTES,a0],d1
    bcs HasPlace
    moveq #0,d1
    HasPlace:
    cmp.w [SerialBuffer::HEAD,a0],d1
    beq Done
    movea.l [SerialBuffer::BYTES,a0],a2
    .if TOS_VERSION < $104
    move.b d0,[0,a2,d1.w]
    .else
    and.l #$FFFF,d1
    move.b d0,[0,a2,d1.l]
    .endif
    move.w d1,[SerialBuffer::TAIL,a0]
    Done:
    rts
.endproc

;; Makes a mouse's button of Home or Insert with Alt.
;; In: d1 = the key's number, a5 = 0, with a0's value on the stack
.proc PressButton
    ; D3: the button's bit in <ShiftKeys>.
    moveq #RIGHT_BUTTON_BIT,d3
    btst #INSERT_NOT_HOME_BIT,d1
    beq HasButton
    moveq #LEFT_BUTTON_BIT,d3
    HasButton:
    btst #KEY_UP_BIT,d1
    beq GoesDown
    bclr d3,[ShiftKeys,a5]
    bra NoMovement
    GoesDown:
    bset d3,[ShiftKeys,a5]
    NoMovement:
    moveq #0,d1
    moveq #0,d2
.endproc

;; Reports a movement of the mouse that comes from the keys.
;; In: d1 = the movement across, d2 = the movement down, a5 = 0, with a0's value on the stack
.proc MoveMouse
    lea [KeyMouseReport,a5],a0
    movea.l [MouseRoutine,a5],a2
    clr.l d0
    move.b [ShiftKeys,a5],d0
    lsr.b #RIGHT_BUTTON_BIT,d0
    addi.b #MOUSE_REPORT,d0
    move.b d0,[0,a0]
    move.b d1,[1,a0]
    move.b d2,[2,a0]
    jsr [a2]
    movea.l [a7]+,a0
    rts
.endproc

;; The keys that are the mouse's buttons with Alt.
ButtonKeys:
    .byte HOME, HOME | KEY_UP, INSERT, INSERT | KEY_UP

.if TOS_VERSION >= $104

;; Clears the whole memory and restarts, as after power-on: Control, Alt, the right Shift key and Delete. The code goes
;; to address 8 to run, as it clears all that is behind it, and then a bus error ends it.
.proc ClearMachine
    move #NO_INTERRUPTS,sr
    lea [ClearAll,pc],a0
    move.w #16 - 1,d0
    movea.w #BusErrorVector,a1
    NextLong:
    move.l [a0]+,[a1]+
    dbf d0,NextLong
    suba.l a5,a5
    jmp [BusErrorVector,a5]
.endproc

;; The part that <ClearMachine> copies: clears from its own end on.
.proc ClearAll
    lea [Ends,pc],a0
    move.l a0,[BusErrorVector,a5]
    lea [ClearedFrom,pc],a0
    Clear:
    moveq #0,d0
    move.l d0,d1
    move.l d0,d2
    move.l d0,d3
    move.l d0,d4
    move.l d0,d5
    move.l d0,d6
    move.l d0,d7
    NextLongs:
    movem.l d0-d7,[a0]
    adda.w #8 * 4,a0
    bra NextLongs
    Ends:
    movea.l [ResetVector,a5],a0 ; the start's address, as after a reset
    jmp [a0]
.endproc

.endif

.if TOS_VERSION >= $104
;; In <ClearAll>'s copy, the memory from here on is cleared.
ClearedFrom:
    .dbyt 0
.endif

;; The XBIOS call `Giaccess`: reads or writes one of the sound chip's registers.
;; Out: d0 = the register's value
.proc AccessSound
    .enum Frame
        VALUE = 4
        REGISTER = 6
    .endenum
    move.w [Frame::VALUE,a7],d0
    move.w [Frame::REGISTER,a7],d1
    ; Falls into AccessSoundChip.
.endproc

;; Reads or writes one of the sound chip's registers.
;; In: d1 = the register, with <SOUND_WRITES> to write it, d0 = the value to write
;; Out: d0 = the register's value
;; Keeps: d1, d2, a0
.proc AccessSoundChip
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    movem.l d1-d2/a0,-[a7]
    lea [SoundSelect],a0
    move.b d1,d2
    andi.b #SOUND_REGISTER_BITS,d1
    move.b d1,[a0]
    asl.b #1,d2
    bcc Read
    move.b d0,[SoundChip::WRITE,a0]
    Read:
    moveq #0,d0
    move.b [a0],d0
    movem.l [a7]+,d1-d2/a0
    move [a7]+,sr
    rts
.endproc

.if TOS_VERSION < $102

;; Sets the serial port's line <RTS> to say that no more bytes are to come.
.proc LowerRequest
    moveq #RTS,d2
    bra SetPortA
.endproc

;; Sets the serial port's line <RTS> to say that bytes can come.
.proc RaiseRequest
    moveq #~RTS,d2
    bra ClearPortA

    ; Nothing comes here: it would set <DTR> to say that the computer isn't there.
    moveq #DTR,d2
    bra SetPortA
.endproc

.endif

;; Sets the serial port's line <DTR> to say that the computer is there.
.proc RaiseTerminalReady
    moveq #~DTR,d2
    bra ClearPortA
.endproc

;; The XBIOS call `Ongibit`: sets bits of port A.
.proc SetPortBits
    .enum Frame
        BITS = 4
    .endenum
    moveq #0,d2
    move.w [Frame::BITS,a7],d2
    ; Falls into SetPortA.
.endproc

;; Sets bits of port A.
;; In: d2 = the bits
;; Keeps: d0-d2
.proc SetPortA
    movem.l d0-d2,-[a7]
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    moveq #PORT_A,d1
    move.l d2,-[a7]
    bsr AccessSoundChip
    move.l [a7]+,d2
    or.b d2,d0
    moveq #SOUND_WRITES | PORT_A,d1
    bsr AccessSoundChip
    move [a7]+,sr
    movem.l [a7]+,d0-d2
    rts
.endproc

;; The XBIOS call `Offgibit`: clears bits of port A.
.proc ClearPortBits
    .enum Frame
        MASK = 4
    .endenum
    moveq #0,d2
    move.w [Frame::MASK,a7],d2
    ; Falls into ClearPortA.
.endproc

;; Clears bits of port A.
;; In: d2 = the bits to keep
;; Keeps: d0-d2
.proc ClearPortA
    movem.l d0-d2,-[a7]
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    moveq #PORT_A,d1
    move.l d2,-[a7]
    bsr AccessSoundChip
    move.l [a7]+,d2
    and.b d2,d0
    moveq #SOUND_WRITES | PORT_A,d1
    bsr AccessSoundChip
    move [a7]+,sr
    movem.l [a7]+,d0-d2
    rts
.endproc

;; The XBIOS call `Initmous`: sets how the keyboard reports the mouse, and the routine for its reports.
;; Out: d0 = -1, or 0 for a mode that doesn't exist
.proc SetMouse
    .enum Frame
        MODE = 4
        SETTINGS = 6
        ROUTINE = $A
    .endenum
    tst.w [Frame::MODE,a7]
    beq TurnOff
    move.l [Frame::ROUTINE,a7],[MouseRoutine,a5]
    movea.l [Frame::SETTINGS,a7],a3
    cmpi.w #MOUSE_RELATIVE,[Frame::MODE,a7]
    beq SetRelative
    cmpi.w #MOUSE_ABSOLUTE,[Frame::MODE,a7]
    beq SetAbsolute
    cmpi.w #MOUSE_AS_KEYS,[Frame::MODE,a7]
    beq SetKeys
    moveq #0,d0
    rts
    TurnOff:
    moveq #COMMAND_NO_MOUSE,d1
    bsr.w SendKeyboardByte
    move.l #SetMfpTimer::Done,[MouseRoutine,a5]
    bra Done

    ; The movements: the thresholds, where the top is, and the buttons.
    SetRelative:
    lea [MouseCommand,a5],a2
    move.b #COMMAND_RELATIVE_MOUSE,[a2]+
    move.b #COMMAND_MOUSE_THRESHOLD,[a2]+
    bsr PutMouseSettings
    moveq #7 - 1,d3
    lea [MouseCommand,a5],a2
    bsr.w SendKeyboardBytes
    bra Done

    ; The place: the largest one, the scale, and the place now.
    SetAbsolute:
    lea [MouseCommand,a5],a2
    move.b #COMMAND_ABSOLUTE_MOUSE,[a2]+
    move.b [MouseSettings::LAST_COLUMN,a3],[a2]+
    move.b [MouseSettings::LAST_COLUMN + 1,a3],[a2]+
    move.b [MouseSettings::LAST_LINE,a3],[a2]+
    move.b [MouseSettings::LAST_LINE + 1,a3],[a2]+
    move.b #COMMAND_MOUSE_SCALE,[a2]+
    bsr PutMouseSettings
    move.b #COMMAND_MOUSE_PLACE,[a2]+
    move.b #0,[a2]+
    move.b [MouseSettings::FIRST_COLUMN,a3],[a2]+
    move.b [MouseSettings::FIRST_COLUMN + 1,a3],[a2]+
    move.b [MouseSettings::FIRST_LINE,a3],[a2]+
    move.b [MouseSettings::FIRST_LINE + 1,a3],[a2]+
    moveq #17 - 1,d3
    lea [MouseCommand,a5],a2
    bsr.w SendKeyboardBytes
    bra Done

    ; The mouse as the arrows' keys.
    SetKeys:
    lea [MouseCommand,a5],a2
    move.b #COMMAND_MOUSE_AS_KEYS,[a2]+
    bsr PutMouseSettings
    moveq #6 - 1,d3
    lea [MouseCommand,a5],a2
    bsr.w SendKeyboardBytes
    Done:
    moveq #-1,d0
    rts
.endproc

;; Puts what all modes have in the keyboard's commands: two numbers for the movement, where the top is, and what the
;; buttons do.
;; In: a3 = the <MouseSettings>, a2 = the place
;; Out: a2 = the next place
.proc PutMouseSettings
    move.b [MouseSettings::ACROSS,a3],[a2]+
    move.b [MouseSettings::DOWN,a3],[a2]+
    moveq #COMMAND_TOP_IS_0,d1
    sub.b [MouseSettings::FROM_BOTTOM,a3],d1
    move.b d1,[a2]+
    move.b #COMMAND_MOUSE_BUTTONS,[a2]+
    move.b [MouseSettings::BUTTONS,a3],[a2]+
    rts
.endproc

;; The XBIOS call `Xbtimer`: sets one of the MFP's timers, and the routine of its interrupt unless that is negative.
.proc SetMfpTimer
    .enum Frame
        TIMER = 4
        CONTROL = 6
        COUNT = 8
        ROUTINE = $A
    .endenum
    moveq #0,d0
    moveq #0,d1
    moveq #0,d2
    move.w [Frame::TIMER,a7],d0
    move.w [Frame::CONTROL,a7],d1
    move.w [Frame::COUNT,a7],d2
    bsr.w SetTimer
    tst.l [Frame::ROUTINE,a7]
    bmi Done
    movea.l [Frame::ROUTINE,a7],a2
    moveq #0,d1
    .if TOS_VERSION < $104
    lea [TimerInterrupts],a1
    .else
    lea [TimerInterrupts,pc],a1
    .endif
    andi.l #$FF,d0
    move.b [0,a1,d0.w],d0
    bsr.w SetInterrupt
    Done:
    rts
.endproc

;; The timers' interrupts.
TimerInterrupts:
    .byte $0D, $08, $05, $04

;; The XBIOS call `Keytbl`: sets the keys' tables, each unless it is negative.
;; Out: d0 = <Keys>'s address
.proc SetKeyTables
    .enum Frame
        PLAIN = 4
        SHIFTED = 8
        CAPS_LOCK = $C
    .endenum
    tst.l [Frame::PLAIN,a7]
    bmi PlainDone
    move.l [Frame::PLAIN,a7],[Keys,a5]
    PlainDone:
    tst.l [Frame::SHIFTED,a7]
    bmi ShiftedDone
    move.l [Frame::SHIFTED,a7],[Keys + KeyTables::SHIFTED,a5]
    ShiftedDone:
    tst.l [Frame::CAPS_LOCK,a7]
    bmi CapsLockDone
    move.l [Frame::CAPS_LOCK,a7],[Keys + KeyTables::CAPS_LOCK,a5]
    CapsLockDone:
    move.l #Keys,d0
    rts
.endproc

;; The XBIOS call `Bioskeys`: goes back to the ROM's tables.
.proc ResetKeyTables
    move.l #PlainKeys,[Keys,a5]
    move.l #ShiftedKeys,[Keys + KeyTables::SHIFTED,a5]
    move.l #CapsLockKeys,[Keys + KeyTables::CAPS_LOCK,a5]
    rts
.endproc

;; The XBIOS call `Dosound`: has the system timer play a sound list, unless the address is negative.
;; Out: d0 = the address of what was playing, or 0
.proc PlaySound
    .enum Frame
        LIST = 4
    .endenum
    move.l [SoundPlace,a5],d0
    move.l [Frame::LIST,a7],d1
    bmi Done
    move.l d1,[SoundPlace,a5]
    clr.b [SoundDelay,a5]
    Done:
    rts
.endproc

;; The XBIOS call `Setprt`: sets the printer's settings, unless the new ones are negative.
;; Out: d0 = the settings before
.proc SetPrinter
    .enum Frame
        SETTINGS = 4
    .endenum
    move.w [PrinterSettings,a5],d0
    tst.w [Frame::SETTINGS,a7]
    bmi Done
    move.w [Frame::SETTINGS,a7],[PrinterSettings,a5]
    Done:
    rts
.endproc

;; The XBIOS call `Kbrate`: sets how the keys repeat: the delay, and then the rate. A negative delay leaves both, and a
;; negative rate only the rate.
;; Out: d0 = <RepeatDelay> in the high byte, and <RepeatRate> in the low one, as they were
.proc SetKeyRepeat
    .enum Frame
        DELAY = 4
        RATE = 6
    .endenum
    move.w [RepeatDelay,a5],d0
    tst.w [Frame::DELAY,a7]
    bmi Done
    move.w [Frame::DELAY,a7],d1
    move.b d1,[RepeatDelay,a5]
    tst.w [Frame::RATE,a7]
    bmi Done
    move.w [Frame::RATE,a7],d1
    move.b d1,[RepeatRate,a5]
    Done:
    rts
.endproc

;; The XBIOS call `Kbdvbase`: finds the addresses of the keyboard's and the MIDI port's routines.
;; Out: d0 = <MidiRoutine>'s address, the first of nine
.proc GetKeyboardRoutines
    move.l #MidiRoutine,d0
    rts
.endproc

;; Timer C's interrupt, 200 times a second: counts, and at every fourth time goes on with the sound list and the keys'
;; repeat, and calls <etv_timer>'s routine.
.proc SystemTimer
    addq.l #1,[_hz_200]
    rol [TickBits]
    bpl Done
    movem.l d0-d7/a0-a6,-[a7]
    .if TOS_VERSION < $104
    lea [0],a5
    .else
    suba.l a5,a5
    .endif
    bsr GoOnWithSound

    ; The key that is held repeats, after a delay.
    btst #REPEAT_BIT,[conterm,a5]
    beq NoRepeat
    tst.b [RepeatedKey,a5]
    beq NoRepeat
    tst.b [DelayLeft,a5]
    beq CountRate
    subq.b #1,[DelayLeft,a5]
    bne NoRepeat
    CountRate:
    subq.b #1,[RateLeft,a5]
    bne NoRepeat
    move.b [RepeatRate,a5],[RateLeft,a5]
    move.b [RepeatedKey,a5],d0
    lea [KeyQueue,a5],a0
    bsr.w MakeKey

    ; The other routine gets the time since its last call, in milliseconds.
    NoRepeat:
    move.w [_timr_ms,a5],-[a7]
    movea.l [etv_timer,a5],a0
    jsr [a0]
    addq.w #2,a7
    movem.l [a7]+,d0-d7/a0-a6
    Done:
    bclr #TIMER_C_BIT,[MfpInServiceB]
    rte
.endproc

;; Goes on with the sound list. The commands are a register's number and its value, or one of <SOUND_SET>, <SOUND_SWEEP>
;; and <SOUND_WAIT>.
;; In: a5 = 0
;; Keeps: d0, d1, a0
.proc GoOnWithSound
    movem.l d0-d1/a0,-[a7]
    move.l [SoundPlace,a5],d0
    .if TOS_VERSION < $104
    beq.w Done
    .else
    beq Done
    .endif
    movea.l d0,a0
    move.b [SoundDelay,a5],d0
    beq NextCommand
    subq.b #1,d0
    move.b d0,[SoundDelay,a5]
    bra Done
    NextCommand:
    move.b [a0]+,d0
    bmi IsCommand

    ; A register. The mixer's directions of the ports stay as they are.
    .if TOS_VERSION < $104
    move.b d0,[SoundSelect]
    .else
    move.b d0,[SoundSelect - ADDRESSES,a5]
    .endif
    cmpi.b #MIXER,d0
    bne NotMixer
    move.b [a0]+,d1
    andi.b #~PORTS_ARE_OUTPUTS & $FF,d1
    .if TOS_VERSION < $104
    move.b [SoundSelect],d0
    .else
    move.b [SoundSelect - ADDRESSES,a5],d0
    .endif
    andi.b #PORTS_ARE_OUTPUTS,d0
    or.b d1,d0
    .if TOS_VERSION < $104
    move.b d0,[SoundWrite]
    .else
    move.b d0,[SoundWrite - ADDRESSES,a5]
    .endif
    bra NextCommand
    NotMixer:
    .if TOS_VERSION < $104
    move.b [a0]+,[SoundWrite]
    .else
    move.b [a0]+,[SoundWrite - ADDRESSES,a5]
    .endif
    bra NextCommand

    ; The bytes from $80 on, more by 1 here.
    IsCommand:
    addq.b #1,d0
    bpl IsWait
    cmpi.b #SOUND_SET + 1,d0
    bne NotSet
    move.b [a0]+,[SoundValue,a5]
    bra NextCommand
    NotSet:
    cmpi.b #SOUND_SWEEP + 1,d0
    bne IsWait

    ; A sweep: one step at each call, until the last value.
    .if TOS_VERSION < $104
    move.b [a0]+,[SoundSelect]
    .else
    move.b [a0]+,[SoundSelect - ADDRESSES,a5]
    .endif
    move.b [a0]+,d0
    add.b d0,[SoundValue,a5]
    move.b [a0]+,d0
    .if TOS_VERSION < $104
    move.b [SoundValue,a5],[SoundWrite]
    .else
    move.b [SoundValue,a5],[SoundWrite - ADDRESSES,a5]
    .endif
    cmp.b [SoundValue,a5],d0
    beq SetPlace
    subq.w #SWEEP_BYTES,a0
    bra SetPlace

    ; A wait, or with 0 the end.
    IsWait:
    move.b [a0]+,[SoundDelay,a5]
    bne SetPlace
    movea.w #0,a0
    SetPlace:
    move.l a0,[SoundPlace,a5]
    Done:
    movem.l [a7]+,d0-d1/a0
    rts
.endproc

.if TOS_VERSION >= $106
;; Rings the bell through <bell_hook>, unless <conterm> says no.
.proc RingBell
    btst #BELL_BIT,[conterm,a5]
    beq PlayBell::Done
    movea.l [bell_hook],a0
    jsr [a0]
    rts
.endproc

;; <bell_hook>'s routine: plays the bell's sound.
;; In: a5 = 0
;; Keeps: d0-d7, a0-a6
.proc PlayBell
    move.l #BellSound,[SoundPlace,a5]
    move.b #0,[SoundDelay,a5]
    Done:
    rts
.endproc
.endif
