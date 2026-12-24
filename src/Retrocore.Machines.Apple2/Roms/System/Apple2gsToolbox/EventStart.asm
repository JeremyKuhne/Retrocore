; retrocore: style=strict
;; The Event Manager, tool set 6: its tables, its start and its end ($BAA6-$BECF). The functions get the address of
;; the set's direct page in A, and 0 when it has not started.

;; Gets the handler of a vector, whose number and the room for the address are on the stack.
.macro GetHandler
    .if ROM_VERSION = 0
        ldx #TOOL_GET_VECTOR
        jsl ToolDispatcher
    .else
        jsl FIRMWARE_BANK + GetVectorFromRom
    .endif
.endmacro

;; Sets the handler of a vector. The vector's number and the address are on the stack.
.macro SetHandler
    .if ROM_VERSION = 0
        ldx #TOOL_SET_VECTOR
        jsl ToolDispatcher
    .else
        jsl FIRMWARE_BANK + SetVectorFromRom
    .endif
.endmacro

.if ROM_VERSION = 3
.include "EventFunctions.asm"
.include "EventTables.asm"
.else
.include "EventTables.asm"
.include "EventFunctions.asm"
.endif

;; EMBootInit: does nothing.
;; Out: A = 0, carry = clear
.proc EMBootInit
    jmp Return0
.endproc

;; EMStartUp: starts the Event Manager for a program, with its handlers for the interrupts of the mouse and the
;; keyboard. In ROM 00 and ROM 01 a mouse that gives no interrupts has a heartbeat task.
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
.if ROM_VERSION = 0
    PushRoom
    pea 0
    pha
    lda EventOwner
    pha
    pea ATTRIBUTE_PAGE
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc HaveQueue
    pla
    pla
.else
    ldx EventOwner
    ldy #ATTRIBUTE_PAGE
    jsr MakeHandle
    bcc HaveQueue
.endif
    ldx #ERROR_NO_QUEUE_MEMORY
    jmp Return14::PullPageWithError

    ;; Has the memory.
    HaveQueue:
.if ROM_VERSION = 0
    pla
    sta QueueHandle
    pla
    sta QueueHandle + 2
.else
    stx QueueHandle
    sty QueueHandle + 2
.endif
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
.if ROM_VERSION = 0
    pea 0
.else
    pha
.endif
    ldx #TOOL_GET_IRQ_ENABLE
    jsl ToolDispatcher
    pla
    xba
    rol a
    rol KeyboardWasOn
    rol a
    rol BlankWasOn

    ; The handlers of the program.
    PushRoom
    pea VECTOR_MOUSE
    GetHandler
    pla
    sta OldMouseHandler
    pla
    sta OldMouseHandler + 2
    PushRoom
    pea VECTOR_KEYBOARD
    GetHandler
    pla
    sta OldKeyboardHandler
    pla
    sta OldKeyboardHandler + 2
    PushRoom
    pea DESK_MANAGER_VECTOR
    GetHandler
    pla
    sta OldDeskHandler
    pla
    sta OldDeskHandler + 2
    PushRoom
    pea VECTOR_FLUSH
    GetHandler
    pla
    sta OldFlushHandler
    pla
    sta OldFlushHandler + 2
    PushRoom
    pea VECTOR_VERTICAL_BLANK
    GetHandler
    pla
    sta OldBlankHandler
    pla
    sta OldBlankHandler + 2
    pea VECTOR_MOUSE
    pea FIRMWARE_BANK >> 16
    pea MouseInterrupt
    SetHandler
    pea VECTOR_KEYBOARD
    pea FIRMWARE_BANK >> 16
    pea KeyboardInterrupt
    SetHandler
    pea DESK_MANAGER_VECTOR
    pea FIRMWARE_BANK >> 16
    pea DeskInterrupt
    SetHandler
    pea VECTOR_FLUSH
    pea FIRMWARE_BANK >> 16
    pea FlushInterrupt
    SetHandler
    pea VECTOR_VERTICAL_BLANK
    pea FIRMWARE_BANK >> 16
    pea HeartBeatInterrupt
    SetHandler
.if ROM_VERSION = 0
    pea 0
.else
    pha
.endif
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

.if ROM_VERSION = 3
    lda ToolMouseMode
.else
    ; The word's high byte is the slot.
    xba
    and #$FF
    tax
    lda l:MouseMode,x
.endif
    and #MOUSE_MODES
    sta OldMouseMode

    ;; Starts the mouse.
    FindMouse:
    pea 0
    ldx #TOOL_INIT_MOUSE
    jsl ToolDispatcher
    bcs SetLimits
    inc HaveMouse

.if ROM_VERSION != 3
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
.endif
    pea MOUSE_ON_WITH_INTERRUPTS
    ldx #TOOL_SET_MOUSE
    jsl ToolDispatcher
    bra SetLimits

.if ROM_VERSION != 3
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
.endif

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
.if ROM_VERSION = 0
    pea 0
    pea 0
    pea 0
.else
    pha
    pha
    pha
.endif
.if ROM_VERSION = 3
    ldx #TOOL_READ_MOUSE2
.else
    ldx #TOOL_READ_MOUSE
.endif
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
.if ROM_VERSION = 3
    jsr StartKeyTranslation
.endif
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

    ;; Takes <MouseTask> out of the heartbeat, if it is there. ROM 03 never puts it there.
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
    SetHandler
    pea VECTOR_KEYBOARD
    lda OldKeyboardHandler + 2
    pha
    lda OldKeyboardHandler
    pha
    SetHandler
    pea DESK_MANAGER_VECTOR
    lda OldDeskHandler + 2
    pha
    lda OldDeskHandler
    pha
    SetHandler
    pea VECTOR_FLUSH
    lda OldFlushHandler + 2
    pha
    lda OldFlushHandler
    pha
    SetHandler
    pea VECTOR_VERTICAL_BLANK
    lda OldBlankHandler + 2
    pha
    lda OldBlankHandler
    pha
    SetHandler
    lda QueueHandle + 2
    pha
    lda QueueHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
.if ROM_VERSION = 3
    ; Releases the keystroke translation table.
    pha
    lda #SETTING_KEY_TABLE
    pha
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    pla
    beq DropWorkArea
    and #$00FF
    ora #KEY_TABLE_ID
    tax
    pea KEY_TABLE_TYPE
    pea KEY_TABLE_ID_HIGH
    phx
    ldx #TOOL_RELEASE_ROM_RESOURCE
    jsl ToolDispatcher

    ;; The tool set has no work area any more.
    DropWorkArea:
.endif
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

;; EMVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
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
