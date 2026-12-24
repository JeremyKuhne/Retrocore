; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE KEYBOARD, THE MOUSE'S SETTINGS AND THE SYSTEM TIMER
;;
;; What comes from the keyboard's and the MIDI port's lines: the keyboard's reports, and what the keys' numbers become:
;; the shift keys' state, characters, and mouse movements with Alt; the calls that set the mouse, the keys and the
;; sound; and the system timer, with the keys' repeat and the sound lists. Tos.asm describes the system as a whole.

;; The interrupt that the keyboard's and the MIDI port's lines share: has both looked at until neither has anything.
.proc TakeInput
    movem.l d0-d3/a0-a3,-[a7]
    Again:
    movea.l [MidiSystem].w,a2
    jsr [a2]
    movea.l [KeyboardSystem].w,a2
    jsr [a2]
    btst #KEYBOARD_BIT,[Mfp].w
    beq Again
    move.b #~(1 << SERIAL_BIT),[MfpInServiceB].w
    movem.l [a7]+,d0-d3/a0-a3
    rte
.endproc

;; <MidiSystem>'s routine: takes a byte from the MIDI port, if there is one.
.proc LookAtMidi
    lea [Midi].w,a0
    lea [MidiControl].w,a1
    movea.l [MidiErrorRoutine].w,a2
    bra LookAtLine
.endproc

;; <KeyboardSystem>'s routine: takes a byte from the keyboard, if there is one.
.proc LookAtKeyboard
    lea [KeyQueue].w,a0
    lea [KeyboardControl].w,a1
    movea.l [KeyboardErrorRoutine].w,a2
.endproc

;; Takes a byte from a line, and goes to the line's error routine if one was lost.
;; In: a0 = the line's queue, a1 = the address of its chip, a2 = its error routine
.proc LookAtLine
    move.b [a1],d2
    btst #INTERRUPTS_BIT,d2
    beq NoErrorRoutine
    btst #RECEIVED_BIT,d2
    beq NoByte
    movem.l d2/a0-a2,-[a7]
    bsr TakeLineByte
    movem.l [a7]+,d2/a0-a2
    NoByte:
    andi.b #LOST_BYTE,d2
    beq NoErrorRoutine
    move.b [SerialChip::DATA,a1],d0
    jmp [a2]
.endproc

;; The routine for a lost byte that does nothing.
.proc NoErrorRoutine
    rts
.endproc

;; Takes a byte from the keyboard's or the MIDI port's line.
;; In: a0 = the line's queue, a1 = the address of its chip
.proc TakeLineByte
    move.b [SerialChip::DATA,a1],d0
    cmpa.l #KeyQueue,a0
    bne.w PassMidiByte

    ; The byte belongs to a report, or starts one, or is a key.
    tst.b [ReportKind].w
    bne TakeReportByte
    cmpi.b #STATUS_REPORT,d0
    bcc IsReport
    move.l [KeyRoutine].w,-[a7]
    rts
    IsReport:
    subi.b #STATUS_REPORT,d0
    andi.l #$FF,d0
    lea [ReportKinds],a3
    move.b [0,a3,d0.w],[ReportKind].w
    lea [ReportLengths],a3
    move.b [0,a3,d0.w],[ReportLeft].w

    ; A mouse report's or joystick report's first byte also belongs to the report.
    addi.w #STATUS_REPORT,d0
    cmpi.b #MOUSE_REPORT,d0
    blt NotMouse
    cmpi.b #LAST_MOUSE_REPORT,d0
    bgt NotMouse
    move.b d0,[MouseReport].w
    rts
    NotMouse:
    cmpi.b #JOYSTICKS_REPORT,d0
    blt Done
    move.b d0,[JoystickReport].w
    Done:
    rts
.endproc

;; The kinds of the reports, from <STATUS_REPORT> on.
ReportKinds:
    .byte $01, $02, $03, $03, $03, $03, $04, $05, $06, $07

;; Their lengths, without the first byte.
ReportLengths:
    .byte $07, $05, $02, $02, $02, $02, $06, $02, $01, $01

;; Puts a byte in the report that it belongs to, and goes to the report's routine after the last. A fault: the entry in
;; <Reports> of the report of both joysticks ends a byte too soon, so that its two bytes go to the places of the first
;; byte and joystick 0.
;; In: d0 = the byte
.proc TakeReportByte
    cmpi.b #ONE_JOYSTICK,[ReportKind].w
    bcc.w TakeJoystickByte

    ; The kind's entry in <Reports>: 12 bytes.
    lea [Reports],a2
    moveq #0,d2
    move.b [ReportKind].w,d2
    subq.b #1,d2
    asl.w #1,d2
    add.b [ReportKind].w,d2
    subq.b #1,d2
    asl.w #2,d2
    movea.l [0,a2,d2.w],a0
    movea.l [ReportBytes::END,a2,d2.w],a1

    ; The place: the report's end, less what is to come.
    movea.l [ReportBytes::ROUTINE,a2,d2.w],a2
    movea.l [a2],a2
    moveq #0,d2
    move.b [ReportLeft].w,d2
    suba.l d2,a1
    move.b d0,[a1]
    subq.b #1,[ReportLeft].w
    tst.b [ReportLeft].w
    bne Done
    CallRoutine:
    move.l a0,-[a7]
    jsr [a2]
    addq.w #4,a7
    clr.b [ReportKind].w
    Done:
    rts
.endproc

;; The kinds of reports, from 1 on, each as <ReportBytes> describes: the report, its end, and the address that has its
;; routine.
Reports:
    Long StatusReport
    Long StatusReport + 7
    Long StatusRoutine

    Long AbsoluteMouseReport
    Long AbsoluteMouseReport + 5
    Long MouseRoutine

    Long MouseReport
    Long MouseReport + 3
    Long MouseRoutine

    Long TimeReport
    Long TimeReport + 6
    Long TimeRoutine

    Long JoystickReport
    Long JoystickReport + 2
    Long JoystickRoutine

;; Takes the byte of a report of one joystick, which goes to that joystick's place.
;; In: d0 = the byte
.proc TakeJoystickByte
    move.l #JoystickReport + 1,d1
    add.b [ReportKind].w,d1
    subq.b #ONE_JOYSTICK,d1
    movea.l d1,a2
    move.b d0,[a2]
    movea.l [JoystickRoutine].w,a2
    lea [JoystickReport].w,a0
    bra TakeReportByte::CallRoutine
.endproc

;; Takes a key's number from the keyboard: 1 to $72 as a key goes down, and with bit 7 set as it goes up.
;; In: d0 = the number, a0 = <KeyQueue>'s address
.proc TakeAnyKey
    ; The shift keys change <ShiftKeys>.
    move.b [ShiftKeys].w,d1
    cmpi.b #LEFT_SHIFT,d0
    bne NotLeftDown
    bset #LEFT_SHIFT_BIT,d1
    .if TOS_VERSION >= $206
    bra.w SetShiftKeys
    .else
    bra SetShiftKeys
    .endif
    NotLeftDown:
    cmpi.b #LEFT_SHIFT | KEY_UP,d0
    bne NotLeftUp
    bclr #LEFT_SHIFT_BIT,d1
    .if TOS_VERSION >= $206
    bra.w SetShiftKeys
    .else
    bra SetShiftKeys
    .endif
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
    .if TOS_VERSION >= $206
    tst.w [TypedNumber]
    bmi SetShiftKeys

    ; The character whose number was typed while Alt was down.
    move.b d1,[ShiftKeys].w
    move.l a0,-[a7]
    moveq #0,d1
    move.w d1,d0
    move.b [TypedNumber + 1],d0
    move.w #NO_NUMBER,[TypedNumber]
    bra.w MakeKey::PutKey
    .else
    bra SetShiftKeys
    .endif
    NotAlternateUp:
    cmpi.b #CAPS_LOCK,d0
    bne IsKey
    btst #CLICK_BIT,[conterm].w
    beq Flip
    movem.l d0-d2/a0-a2,-[a7]
    movea.l [kcl_hook].w,a0
    jsr [a0]
    movem.l [a7]+,d0-d2/a0-a2
    Flip:
    bchg #CAPS_LOCK_BIT,d1
    SetShiftKeys:
    move.b d1,[ShiftKeys].w
    rts

    ; Another key: it repeats from now on.
    IsKey:
    btst #KEY_UP_BIT,d0
    bne GoesUp
    move.b d0,[RepeatedKey].w
    move.b [RepeatDelay],[DelayLeft].w
    move.b [RepeatRate],[RateLeft].w
    bra MakeKey

    ; A key that goes up ends its repeat. Only Home and Insert count as they go up, with Alt, as the mouse's buttons.
    GoesUp:
    move.b d0,d1
    bclr #KEY_UP_BIT,d1
    cmp.b [RepeatedKey].w,d1
    bne IsOther
    moveq #0,d1
    move.b d1,[RepeatedKey].w
    move.b d1,[DelayLeft].w
    move.b d1,[RateLeft].w
    IsOther:
    cmpi.b #HOME | KEY_UP,d0
    beq IsButton
    cmpi.b #INSERT | KEY_UP,d0
    bne.w KeyDone
    IsButton:
    btst #ALTERNATE_BIT,[ShiftKeys].w
    beq.w KeyDone
.endproc

;; Clicks, and makes a character of a key, or a mouse movement. The timer comes here too, to repeat a key.
;; In: d0 = the key's number, a0 = <KeyQueue>'s address
.proc MakeKey
    btst #CLICK_BIT,[conterm].w
    beq Clicked
    movem.l d0-d2/a0-a2,-[a7]
    movea.l [kcl_hook].w,a1
    jsr [a1]
    movem.l [a7]+,d0-d2/a0-a2

    ; The table, by Caps Lock and Shift. Shift makes other numbers of the function keys.
    Clicked:
    move.l a0,-[a7]
    moveq #0,d1
    move.b d0,d1
    movea.l [Keys].w,a0
    andi.w #~KEY_UP & $7F,d0
    btst #CAPS_LOCK_BIT,[ShiftKeys].w
    beq HasTable
    movea.l [Keys + KeyTables::CAPS_LOCK].w,a0
    HasTable:
    btst #RIGHT_SHIFT_BIT,[ShiftKeys].w
    bne IsShifted
    btst #LEFT_SHIFT_BIT,[ShiftKeys].w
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
    movea.l [Keys + KeyTables::SHIFTED].w,a0
    HasCharacter:
    move.b [0,a0,d0.w],d0
    btst #CONTROL_BIT,[ShiftKeys].w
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
    bne TestAlternate
    moveq #$1F,d0
    bra.w PutKey

    ; With Alt, in TOS 2.06, the keypad's digits are the number of a character, which comes when Alt goes up.
    TestAlternate:
    btst #ALTERNATE_BIT,[ShiftKeys].w
    beq.w TestControl
    .if TOS_VERSION >= $206
    cmp.b #KEYPAD_7,d1
    bcs NotDigit
    cmp.b #KEYPAD_0,d1
    bhi NotDigit
    move.w [TypedNumber],d0
    bpl HasNumber
    moveq #0,d0
    HasNumber:
    mulu #10,d0
    ext.w d1
    move.b [0,a0,d1.w],d1
    sub.b #'0',d1
    add.b d1,d0
    move.w d0,[TypedNumber]
    movea.l [a7]+,a0
    rts
    .endif

    ; With Alt, Help prints the screen, and the arrows, Home and Insert are the mouse.
    NotDigit:
    cmpi.b #HELP,d1
    bne NotHelp
    addq.w #1,[_prt_cnt].w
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
    move.b [ShiftKeys].w,d0
    andi.b #SHIFT_KEYS,d0
    beq.w MoveMouse
    move.b #-1 & $FFFF,d2
    bra.w MoveMouse
    NotUp:
    cmpi.b #LEFT_ARROW,d1
    bne NotLeftArrow
    move.b #0,d2
    move.b #-MOUSE_STEP & $FFFF,d1
    move.b [ShiftKeys].w,d0
    andi.b #SHIFT_KEYS,d0
    beq.w MoveMouse
    move.b #-1 & $FFFF,d1
    bra.w MoveMouse
    NotLeftArrow:
    cmpi.b #RIGHT_ARROW,d1
    bne NotRightArrow
    move.b #MOUSE_STEP,d1
    move.b #0,d2
    move.b [ShiftKeys].w,d0
    andi.b #SHIFT_KEYS,d0
    beq.w MoveMouse
    move.b #1,d1
    bra.w MoveMouse
    NotRightArrow:
    cmpi.b #DOWN_ARROW,d1
    bne NotDown
    move.b #0,d1
    move.b #MOUSE_STEP,d2
    move.b [ShiftKeys].w,d0
    andi.b #SHIFT_KEYS,d0
    beq.w MoveMouse
    move.b #1,d2
    bra.w MoveMouse

    ; With Alt, the digits have numbers of their own, and neither they nor the letters have a character.
    NotDown:
    btst #CONTROL_BIT,[ShiftKeys].w
    bne MakeControl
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
    TestControl:
    btst #CONTROL_BIT,[ShiftKeys].w
    beq PutKey
    MakeControl:
    andi.w #$1F,d0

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
    movea.l [a0],a2
    swap d0
    .if TOS_VERSION >= $206
    clr.w d0
    .else
    move.w #0,d0
    .endif
    move.b [ShiftKeys].w,d0
    swap d0
    lsl.l #8,d0
    lsr.w #8,d0

    ; Control, Alt and Delete start the machine anew, and with the right Shift key they also clear its memory.
    move.l d0,d2
    bclr #CAPS_LOCK_BIT + 24,d2
    swap d2
    cmp.w #RESTART_KEYS,d2
    beq.w Restart
    cmp.w #CLEAR_KEYS,d2
    beq.w ClearMachine
    btst #SHIFT_STATE_BIT,[conterm].w
    bne Store
    andi.l #KEY_WITHOUT_SHIFT,d0
    Store:
    and.l #$FFFF,d1
    move.l d0,[0,a2,d1.l]
    move.w d1,[8,a0]
.endproc

;; Only returns: the end of <MakeKey>, and of keys that put nothing in the queue.
.proc KeyDone
    rts
.endproc

;; <kcl_hook>'s routine: plays the sound of a key.
;; Keeps: d0-d7, a0-a6
.proc ClickKey
    move.l #KeySound,[SoundPlace].w
    move.b #0,[SoundDelay].w
    rts
.endproc

;; Goes to <MidiRoutine>'s routine with a byte from the MIDI port.
;; In: d0 = the byte, a0 = <Midi>'s address
.proc PassMidiByte
    movea.l [MidiRoutine].w,a2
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
    movea.l [a0],a2
    and.l #$FFFF,d1
    move.b d0,[0,a2,d1.l]
    move.w d1,[SerialBuffer::TAIL,a0]
    Done:
    rts
.endproc

;; Makes a mouse's button of Home or Insert with Alt.
;; In: d1 = the key's number, with a0's value on the stack
.proc PressButton
    ; D3: the button's bit in <ShiftKeys>.
    moveq #RIGHT_BUTTON_BIT,d3
    btst #INSERT_NOT_HOME_BIT,d1
    beq HasButton
    moveq #LEFT_BUTTON_BIT,d3
    HasButton:
    btst #KEY_UP_BIT,d1
    beq GoesDown
    bclr d3,[ShiftKeys].w
    bra NoMovement
    GoesDown:
    bset d3,[ShiftKeys].w
    NoMovement:
    moveq #0,d1
    moveq #0,d2
.endproc

;; Reports a movement of the mouse that comes from the keys.
;; In: d1 = the movement across, d2 = the movement down, with a0's value on the stack
.proc MoveMouse
    lea [KeyMouseReport].w,a0
    movea.l [MouseRoutine].w,a2
    clr.l d0
    move.b [ShiftKeys].w,d0
    lsr.b #RIGHT_BUTTON_BIT,d0
    addi.b #MOUSE_REPORT,d0
    move.b d0,[a0]
    move.b d1,[1,a0]
    move.b d2,[2,a0]
    jsr [a2]
    movea.l [a7]+,a0
    rts
.endproc

;; The keys that are the mouse's buttons with Alt.
ButtonKeys:
    .byte HOME, HOME | KEY_UP, INSERT, INSERT | KEY_UP

;; Clears the whole memory and restarts, as after power-on: Control, Alt, the right Shift key and Delete. The code goes
;; to address $C to run, as it clears all that is behind it, and then a bus error ends it.
.proc ClearMachine
    move #NO_INTERRUPTS,sr
    move.w #6 - 1,d0
    lea [ClearAll,pc],a0
    movea.w #BusErrorVector + 4,a1
    NextLong:
    move.l [a0]+,[a1]+
    dbf d0,NextLong
    jmp [BusErrorVector + 4].w
.endproc

;; The part that <ClearMachine> copies: clears from its own end on.
.proc ClearAll
    move.l [ResetVector].w,[BusErrorVector].w ; the start's address, as after a reset
    lea [ClearedFrom,pc],a0
    Clear:
    moveq #0,d0
    NextLongs:
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.l d0,[a0]+
    bra NextLongs
.endproc

;; In <ClearAll>'s copy, the memory from here on is cleared.
ClearedFrom:
    nop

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
    lea [SoundSelect].w,a0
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

;; Sets the serial port's line <DTR> to say that the computer is there.
.proc RaiseTerminalReady
    move.b #~DTR,d2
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
    move.b #SOUND_WRITES | PORT_A,d1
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
    move.b #SOUND_WRITES | PORT_A,d1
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
    move.l [Frame::ROUTINE,a7],[MouseRoutine].w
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
    move.l #SetMfpTimer::Done,[MouseRoutine].w
    bra Done

    ; The movements: the thresholds, where the top is, and the buttons.
    SetRelative:
    lea [MouseCommand].w,a2
    move.b #COMMAND_RELATIVE_MOUSE,[a2]+
    move.b #COMMAND_MOUSE_THRESHOLD,[a2]+
    bsr PutMouseSettings
    moveq #7 - 1,d3
    lea [MouseCommand].w,a2
    bsr.w SendKeyboardBytes
    bra Done

    ; The place: the largest one, the scale, and the place now.
    SetAbsolute:
    lea [MouseCommand].w,a2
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
    lea [MouseCommand].w,a2
    bsr.w SendKeyboardBytes
    bra Done

    ; The mouse as the arrows' keys.
    SetKeys:
    lea [MouseCommand].w,a2
    move.b #COMMAND_MOUSE_AS_KEYS,[a2]+
    bsr PutMouseSettings
    moveq #6 - 1,d3
    lea [MouseCommand].w,a2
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
    sub.b [a3],d1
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
    lea [TimerInterrupts,pc],a1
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
    move.l [Frame::PLAIN,a7],[Keys].w
    PlainDone:
    tst.l [Frame::SHIFTED,a7]
    bmi ShiftedDone
    move.l [Frame::SHIFTED,a7],[Keys + KeyTables::SHIFTED].w
    ShiftedDone:
    tst.l [Frame::CAPS_LOCK,a7]
    bmi CapsLockDone
    move.l [Frame::CAPS_LOCK,a7],[Keys + KeyTables::CAPS_LOCK].w
    CapsLockDone:
    move.l #Keys,d0
    rts
.endproc

;; The XBIOS call `Bioskeys`: goes back to the ROM's tables.
.proc ResetKeyTables
    move.l #PlainKeys,[Keys].w
    move.l #ShiftedKeys,[Keys + KeyTables::SHIFTED].w
    move.l #CapsLockKeys,[Keys + KeyTables::CAPS_LOCK].w
    .if TOS_VERSION >= $206
    clr.b [RepeatedKey].w
    .endif
    rts
.endproc

;; The XBIOS call `Dosound`: has the system timer play a sound list, unless the address is negative.
;; Out: d0 = the address of what was playing, or 0
.proc PlaySound
    .enum Frame
        LIST = 4
    .endenum
    move.l [SoundPlace].w,d0
    move.l [Frame::LIST,a7],d1
    bmi Done
    move.l d1,[SoundPlace].w
    clr.b [SoundDelay].w
    Done:
    rts
.endproc

;; The XBIOS call `Setprt`: sets the printer's settings, unless the new ones are negative.
;; Out: d0 = the settings before
.proc SetPrinter
    .enum Frame
        SETTINGS = 4
    .endenum
    move.w [PrinterSettings].w,d0
    tst.w [Frame::SETTINGS,a7]
    bmi Done
    move.w [Frame::SETTINGS,a7],[PrinterSettings].w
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
    move.w [RepeatDelay].w,d0
    tst.w [Frame::DELAY,a7]
    bmi Done
    move.w [Frame::DELAY,a7],d1
    move.b d1,[RepeatDelay].w
    tst.w [Frame::RATE,a7]
    bmi Done
    move.w [Frame::RATE,a7],d1
    move.b d1,[RepeatRate].w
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
    bsr GoOnWithSound

    ; The key that is held repeats, after a delay.
    btst #REPEAT_BIT,[conterm].w
    beq NoRepeat
    tst.b [RepeatedKey].w
    beq NoRepeat
    tst.b [DelayLeft].w
    beq CountRate
    subq.b #1,[DelayLeft].w
    bne NoRepeat
    CountRate:
    subq.b #1,[RateLeft].w
    bne NoRepeat
    move.b [RepeatRate].w,[RateLeft].w
    move.b [RepeatedKey].w,d0
    lea [KeyQueue].w,a0
    bsr.w MakeKey

    ; The other routine gets the time since its last call, in milliseconds.
    NoRepeat:
    move.w [_timr_ms].w,-[a7]
    movea.l [etv_timer].w,a0
    jsr [a0]
    addq.w #2,a7
    movem.l [a7]+,d0-d7/a0-a6
    Done:
    move.b #~(1 << TIMER_C_BIT),[MfpInServiceB].w
    rte
.endproc

;; Goes on with the sound list. The commands are a register's number and its value, or one of <SOUND_SET>, <SOUND_SWEEP>
;; and <SOUND_WAIT>.
;; Keeps: d0, d1, a0
.proc GoOnWithSound
    movem.l d0-d1/a0,-[a7]
    move.l [SoundPlace].w,d0
    beq Done
    movea.l d0,a0
    move.b [SoundDelay].w,d0
    beq NextCommand
    subq.b #1,d0
    move.b d0,[SoundDelay].w
    bra Done
    NextCommand:
    move.b [a0]+,d0
    bmi IsCommand

    ; A register. The mixer's directions of the ports stay as they are.
    move.b d0,[SoundSelect].w
    cmpi.b #MIXER,d0
    bne NotMixer
    move.b [a0]+,d1
    andi.b #~PORTS_ARE_OUTPUTS & $FF,d1
    move.b [SoundSelect].w,d0
    andi.b #PORTS_ARE_OUTPUTS,d0
    or.b d1,d0
    move.b d0,[SoundWrite].w
    bra NextCommand
    NotMixer:
    move.b [a0]+,[SoundWrite].w
    bra NextCommand

    ; The bytes from $80 on, more by 1 here.
    IsCommand:
    addq.b #1,d0
    bpl IsWait
    cmpi.b #SOUND_SET + 1,d0
    bne NotSet
    move.b [a0]+,[SoundValue].w
    bra NextCommand
    NotSet:
    cmpi.b #SOUND_SWEEP + 1,d0
    bne IsWait

    ; A sweep: one step at each call, until the last value.
    move.b [a0]+,[SoundSelect].w
    move.b [a0]+,d0
    add.b d0,[SoundValue].w
    move.b [a0]+,d0
    move.b [SoundValue].w,[SoundWrite].w
    cmp.b [SoundValue].w,d0
    beq SetPlace
    subq.w #SWEEP_BYTES,a0
    bra SetPlace

    ; A wait, or with 0 the end.
    IsWait:
    move.b [a0]+,[SoundDelay].w
    bne SetPlace
    movea.w #0,a0
    SetPlace:
    move.l a0,[SoundPlace].w
    Done:
    movem.l [a7]+,d0-d1/a0
    rts
.endproc

;; Rings the bell through <bell_hook>, unless <conterm> says no.
.proc RingBell
    btst #BELL_BIT,[conterm].w
    beq PlayBell::Done
    movea.l [bell_hook],a0
    jsr [a0]
    rts
.endproc

;; <bell_hook>'s routine: plays the bell's sound.
;; Keeps: d0-d7, a0-a6
.proc PlayBell
    move.l #BellSound,[SoundPlace].w
    move.b #0,[SoundDelay].w
    Done:
    rts
.endproc
