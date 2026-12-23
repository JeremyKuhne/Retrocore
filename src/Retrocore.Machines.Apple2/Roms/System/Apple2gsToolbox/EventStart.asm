; retrocore: style=strict
;; The Event Manager, tool set 6: its tables, its start and its end ($BAA6-$BECF). The functions get the address of
;; the set's direct page in A, and 0 when it has not started.

;; The bits of <MouseState> for buttons 0 and 1.
ButtonBits:
    .word MOUSE_BUTTON_0_DOWN, MOUSE_BUTTON_1_DOWN

;; The bit of an event mask for each kind of event.
EventBits:
    .word $0001, $0002, $0004, $0008, $0010, $0020, $0040, $0080, $0100, $0200, $0400, $0800, $1000, $2000, $4000, $8000

;; The modifier flags of an event for each bit of <KeyModifiers> from bit 0 up: Shift, Control, Caps Lock, a repeated
;; key, the keypad, a change of these, Option and Apple. The repeat and the change have none.
ModifierBits:
    .word $0200, $1000, $0400, 0, $2000, 0, $0800, $0100

;; The ticks between two clicks for each of the Control Panel's settings.
DoubleClickTimes:
    .dword 50, 40, 30, 20, 10

;; The ticks between two blinks of the caret for each of the Control Panel's settings. The first does not blink.
CaretTimes:
    .dword 0, 60, 30, 15, 10

;; The mode of the ADB microcontroller that <EMStartUp> sets, for a keyboard buffer.
BufferingMode:
    .byte $10

;; The functions of the Event Manager: the count of entries with this one, and each function's address less one.
EventFunctions:
    .dword (EventFunctionsEnd - EventFunctions) / 4
    .dword FIRMWARE_BANK + EMBootInit - 1
    .dword FIRMWARE_BANK + EMStartUp - 1
    .dword FIRMWARE_BANK + EMShutDown - 1
    .dword FIRMWARE_BANK + EMVersion - 1
    .dword FIRMWARE_BANK + EMReset - 1
    .dword FIRMWARE_BANK + EMStatus - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + DoWindows - 1
    .dword FIRMWARE_BANK + GetNextEvent - 1
    .dword FIRMWARE_BANK + EventAvail - 1
    .dword FIRMWARE_BANK + GetMouse - 1
    .dword FIRMWARE_BANK + Button - 1
    .dword FIRMWARE_BANK + StillDown - 1
    .dword FIRMWARE_BANK + WaitMouseUp - 1
    .dword FIRMWARE_BANK + TickCount - 1
    .dword FIRMWARE_BANK + GetDblTime - 1
    .dword FIRMWARE_BANK + GetCaretTime - 1
    .dword FIRMWARE_BANK + SetSwitch - 1
    .dword FIRMWARE_BANK + PostEvent - 1
    .dword FIRMWARE_BANK + FlushEvents - 1
    .dword FIRMWARE_BANK + GetOSEvent - 1
    .dword FIRMWARE_BANK + OSEventAvail - 1
    .dword FIRMWARE_BANK + SetEventMask - 1
    .dword FIRMWARE_BANK + FakeMouse - 1

;; The byte after <EventFunctions>.
EventFunctionsEnd:

;; EMBootInit: does nothing.
;; Out: A = 0, carry = clear
.proc EMBootInit
    jmp Return0
.endproc

;; EMStartUp: starts the Event Manager for a program, with its handlers for the interrupts of the mouse and the
;; keyboard. A mouse that gives no interrupts has a heartbeat task.
;; Out: A = 0 or the error, carry = set for an error
.proc EMStartUp
    cmp #0
    beq ClearPage
    ldx #ERROR_EVENTS_STARTED
    jmp Return14::WithError

    ;; Clears the direct page.
    ClearPage:
    phd
    lda 21,s
    tcd
    ldx #256 - 2

    ;; Clears a word.
    NextWord:
    stz $00,x
    dex
    dex
    bpl NextWord
    lda #0
    ldx #10

    ;; Clears the mouse's state and the journal's.
    NextState:
    sta JournalFlag,x
    dex
    dex
    bpl NextState

    ; The program's ID, and then the count of the entries.
    lda 9,s
    sta EventOwner
    lda 19,s
    bne CheckSize
    lda #DEFAULT_QUEUE_COUNT

    ;; Makes the queue.
    CheckSize:
    cmp #MAXIMUM_QUEUE_COUNT + 1
    bcc MakeQueue
    ldx #ERROR_QUEUE_TOO_LARGE
    jmp Return14::PullPageWithError

    ;; Asks for the memory: an entry has 18 bytes, and the first is not used.
    MakeQueue:
    inc a
    sta QueueCount
    asl a
    asl a
    asl a

    ; Nine times the count, twice.
    clc
    adc QueueCount
    asl a
    ldx EventOwner
    ldy #ATTRIBUTE_PAGE
    jsr MakeHandle
    bcc HaveQueue
    ldx #ERROR_NO_QUEUE_MEMORY
    jmp Return14::PullPageWithError

    ;; Has the memory.
    HaveQueue:
    stx QueueHandle
    sty QueueHandle + 2
    jsr LockQueue
    ldx QueueCount
    ldy #ENTRY_KIND

    ;; Marks an entry free.
    NextEntry:
    lda #ENTRY_FREE
    sta [Queue],y
    tya
    clc
    adc #ENTRY_SIZE
    tay
    dex
    bne NextEntry
    lda #$EEEE
    ldy #ENTRY_KIND
    sta [Queue],y
    jsr UnlockQueue
    lda #$FFFF
    sta EventMask
    php
    php
    pla
    sta OldStatus
    sei
    pha
    ldx #TOOL_GET_IRQ_ENABLE
    jsl ToolDispatcher
    pla
    xba
    rol a
    rol KeyboardWasOn
    rol a
    rol BlankWasOn

    ; The handlers of the program.
    pha
    pha
    pea VECTOR_MOUSE
    jsl FIRMWARE_BANK + GetVectorFromRom
    pla
    sta OldMouseHandler
    pla
    sta OldMouseHandler + 2
    pha
    pha
    pea VECTOR_KEYBOARD
    jsl FIRMWARE_BANK + GetVectorFromRom
    pla
    sta OldKeyboardHandler
    pla
    sta OldKeyboardHandler + 2
    pha
    pha
    pea DESK_MANAGER_VECTOR
    jsl FIRMWARE_BANK + GetVectorFromRom
    pla
    sta OldDeskHandler
    pla
    sta OldDeskHandler + 2
    pha
    pha
    pea VECTOR_FLUSH
    jsl FIRMWARE_BANK + GetVectorFromRom
    pla
    sta OldFlushHandler
    pla
    sta OldFlushHandler + 2
    pha
    pha
    pea VECTOR_VERTICAL_BLANK
    jsl FIRMWARE_BANK + GetVectorFromRom
    pla
    sta OldBlankHandler
    pla
    sta OldBlankHandler + 2
    pea VECTOR_MOUSE
    pea FIRMWARE_BANK >> 16
    pea MouseInterrupt
    jsl FIRMWARE_BANK + SetVectorFromRom
    pea VECTOR_KEYBOARD
    pea FIRMWARE_BANK >> 16
    pea KeyboardInterrupt
    jsl FIRMWARE_BANK + SetVectorFromRom
    pea DESK_MANAGER_VECTOR
    pea FIRMWARE_BANK >> 16
    pea DeskInterrupt
    jsl FIRMWARE_BANK + SetVectorFromRom
    pea VECTOR_FLUSH
    pea FIRMWARE_BANK >> 16
    pea FlushInterrupt
    jsl FIRMWARE_BANK + SetVectorFromRom
    pea VECTOR_VERTICAL_BLANK
    pea FIRMWARE_BANK >> 16
    pea HeartBeatInterrupt
    jsl FIRMWARE_BANK + SetVectorFromRom
    pha
    pea SETTING_KEYBOARD_BUFFER
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    pla
    sta KeyboardBuffered
    bne TurnOn
    pea 1
    pea FIRMWARE_BANK >> 16
    pea BufferingMode
    pea ADB_SET_MODES
    ldx #TOOL_SEND_INFO
    jsl ToolDispatcher

    ;; Turns on the interrupts of vertical blanking, of the keyboard and of the Apple Desktop Bus.
    TurnOn:
    pea SOURCE_VERTICAL_BLANK_ON
    ldx #TOOL_INT_SOURCE
    jsl ToolDispatcher
    pea SOURCE_KEYBOARD_ON
    ldx #TOOL_INT_SOURCE
    jsl ToolDispatcher
    pea SOURCE_ADB_ON
    ldx #TOOL_INT_SOURCE
    jsl ToolDispatcher
    lda MouseSlot - 1
    bmi FindMouse

    ; The word's high byte is the slot.
    xba
    and #$FF
    tax
    lda l:MouseMode,x
    and #MOUSE_MODES
    sta OldMouseMode

    ;; Starts the mouse.
    FindMouse:
    pea 0
    ldx #TOOL_INIT_MOUSE
    jsl ToolDispatcher
    bcs SetLimits
    inc HaveMouse

    ; The built-in mouse in slot 4 has interrupts.
    lda MouseSlot
    and #$FF
    cmp #4
    bne PollMouse
    sep #%00110000
    .a8
    .i8
    lda l:SlotRomSelect
    rep #%00110000
    .a16
    .i16
    and #SLOT_4_CARD
    bne PollMouse
    pea MOUSE_ON_WITH_INTERRUPTS
    ldx #TOOL_SET_MOUSE
    jsl ToolDispatcher
    bra SetLimits

    ;; The mouse is on a card, or in another slot: a heartbeat task reads it.
    PollMouse:
    pea MOUSE_ON
    ldx #TOOL_SET_MOUSE
    jsl ToolDispatcher
    lda #1
    sta MousePolled
    sta MouseHeartBeat + 4
    lda #HEARTBEAT_SIGNATURE
    sta MouseHeartBeat + 6
    lda #MouseTask
    pha
    xba
    and #$FF00
    ora #JML_OPCODE
    sta MouseHeartBeat + 8
    pla
    and #$FF00
    ora #FIRMWARE_BANK >> 16
    xba
    sta MouseHeartBeat + 10
    pea MouseHeartBeat >> 16
    pea MouseHeartBeat & $FFFF
    ldx #TOOL_SET_HEART_BEAT
    jsl ToolDispatcher

    ;; Sets the limits of the mouse and of an absolute device.
    SetLimits:
    ; X's low and high limit, and then Y's. Each push moves the next one to the same place.
    lda 17,s
    pha
    sta MousePlaceX
    lda 17,s
    sec
    sbc #1
    pha
    lda 17,s
    pha
    sta MousePlaceY
    lda 17,s
    sec
    sbc #1
    pha
    ldx #TOOL_CLAMP_MOUSE
    jsl ToolDispatcher
    lda 17,s
    pha
    lda 17,s
    sec
    sbc #1
    pha
    lda 17,s
    pha
    lda 17,s
    sec
    sbc #1
    pha
    ldx #TOOL_SET_ABS_CLAMP
    jsl ToolDispatcher
    ldx #TOOL_HOME_MOUSE
    jsl ToolDispatcher
    bcs ShowCursor
    pha
    pha
    pha
    ldx #TOOL_READ_MOUSE
    jsl ToolDispatcher
    pla
    sta MouseState
    pla
    sta MousePlaceY
    pla
    sta MousePlaceX

    ;; Tells QuickDraw where the cursor is.
    ShowCursor:
    lda MousePlaceX
    pha
    lda MousePlaceY
    pha
    jsl CursorVector

    ; The direct page is the set's work area.
    lda 21,s
    pea 0
    pea EVENT_MANAGER
    pea 0
    pha
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    cli
    jmp Return14::PullPage
.endproc

;; EMShutDown: gives the program its handlers and interrupts back, and disposes of the queue.
;; Out: A = 0 or the error, carry = set for an error
.proc EMShutDown
    phd
    tcd
    bne Stop
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return0::PullPageWithError

    ;; Takes <MouseTask> out of the heartbeat, if it is there.
    Stop:
    sei
    pea MouseHeartBeat >> 16
    pea MouseHeartBeat & $FFFF
    ldx #TOOL_DEL_HEART_BEAT
    jsl ToolDispatcher
    lda KeyboardBuffered
    bne StopBlank
    pea 1
    pea FIRMWARE_BANK >> 16
    pea BufferingMode
    pea ADB_CLEAR_MODES
    ldx #TOOL_SEND_INFO
    jsl ToolDispatcher

    ;; Turns the interrupt of vertical blanking off, if it was.
    StopBlank:
    lda BlankWasOn
    bne StopKeyboard
    pea SOURCE_VERTICAL_BLANK_OFF
    ldx #TOOL_INT_SOURCE
    jsl ToolDispatcher

    ;; The same for the keyboard's.
    StopKeyboard:
    lda KeyboardWasOn
    bne StopMouse
    pea SOURCE_KEYBOARD_OFF
    ldx #TOOL_INT_SOURCE
    jsl ToolDispatcher

    ;; Gives the mouse its mode.
    StopMouse:
    lda HaveMouse
    beq SetHandlers
    lda OldMouseMode
    pha
    ldx #TOOL_SET_MOUSE
    jsl ToolDispatcher

    ;; Sets the vectors.
    SetHandlers:
    pea VECTOR_MOUSE
    lda OldMouseHandler + 2
    pha
    lda OldMouseHandler
    pha
    jsl FIRMWARE_BANK + SetVectorFromRom
    pea VECTOR_KEYBOARD
    lda OldKeyboardHandler + 2
    pha
    lda OldKeyboardHandler
    pha
    jsl FIRMWARE_BANK + SetVectorFromRom
    pea DESK_MANAGER_VECTOR
    lda OldDeskHandler + 2
    pha
    lda OldDeskHandler
    pha
    jsl FIRMWARE_BANK + SetVectorFromRom
    pea VECTOR_FLUSH
    lda OldFlushHandler + 2
    pha
    lda OldFlushHandler
    pha
    jsl FIRMWARE_BANK + SetVectorFromRom
    pea VECTOR_VERTICAL_BLANK
    lda OldBlankHandler + 2
    pha
    lda OldBlankHandler
    pha
    jsl FIRMWARE_BANK + SetVectorFromRom
    lda QueueHandle + 2
    pha
    lda QueueHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pea 0
    pea EVENT_MANAGER
    pea 0
    pea 0
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    lda OldStatus
    pha
    plp
    plp
    jmp Return0::PullPage
.endproc

;; EMVersion: puts the version in the caller's result: 2.0.
;; Out: A = 0, carry = clear
.proc EMVersion
    lda #EVENT_VERSION
    sta 7,s
    jmp Return0
.endproc

;; EMReset: is an error once the Event Manager has started, because it cannot give the machine its state back.
;; Out: A = 0 or the error, carry = set for an error
.proc EMReset
    cmp #0
    beq Done
    ldx #ERROR_CANNOT_RESET
    jmp Return0::WithError

    ;; It has not started.
    Done:
    jmp Return0
.endproc

;; EMStatus: puts the direct page's address in the caller's result, which is 0 when the Event Manager has not started.
;; Out: A = 0, carry = clear
.proc EMStatus
    sta 7,s
    jmp Return0
.endproc

;; DoWindows: gives the Window Manager the direct page, whose upper half it uses, and has <GetNextEvent> look for
;; update events from now on.
;; Out: A = 0 or the error, carry = set for an error
.proc DoWindows
    phd
    tcd
    bne GiveIt
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return0::PullPageWithError

    ;; Gives the address.
    GiveIt:
    sta 9,s
    lda #1
    sta HaveWindows
    jmp Return0::PullPage
.endproc
