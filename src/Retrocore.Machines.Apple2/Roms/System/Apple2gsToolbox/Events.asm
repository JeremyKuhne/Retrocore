; retrocore: style=strict
;; The Event Manager's calls for a program that waits for events ($BED0-$C206).

;; GetNextEvent: gives the next event that the mask lets through, and takes it. The order is: activate, switch, the
;; queue's events and update. The Desk Manager sees each event first, and may keep it.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Look = is <EventAvail>, which looks without taking
.proc GetNextEvent
    phd
    tcd
    bne Take
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return6::PullPageWithError

    ;; Takes the event.
    Take:
    inc TakeEvent

    ;; Fills the record, and looks for an event.
    Look:
    lda 9,s
    sta EventRecord
    lda 11,s
    sta EventRecord + 2
    jsr FillRecord
    jsr GetActivate
    bne HaveEvent
    jsr GetSwitch
    bne HaveEvent
    jsr GetQueued
    bne HaveEvent
    jsr GetUpdate
    bne HaveEvent
    lda JournalFlag
    beq Finish

    ; A journal's driver gets the mouse's place at each call without an event.
    pea 0
    clc
    tdc
    adc #ScratchEvent
    pha
    jsl FIRMWARE_BANK + CallGetMouse
    bra NoEvent

    ;; Shows the event to the Desk Manager if it is taken.
    HaveEvent:
    lda TakeEvent
    beq GiveIt
    pea 0
    ldy #EVENT_SIZE - 2

    ;; Pushes the record.
    NextWord:
    lda [EventRecord],y
    pha
    dey
    dey
    bpl NextWord
    ldx #TOOL_SYSTEM_EVENT
    jsl ToolDispatcher
    pla
    beq GiveIt

    ;; There is no event for the program.
    NoEvent:
    lda #0
    bra Finish

    ;; There is one.
    GiveIt:
    lda #1

    ;; Sets the caller's result.
    Finish:
    sta 15,s
    stz TakeEvent
    jmp Return6::PullPage
.endproc

;; Fills the caller's record as an event of kind 0, by asking for no kind of event.
;; Out: A = 0
.proc FillRecord
    lda #0
    jsr CallQueue
    rts
.endproc

;; Looks for a window to deactivate, and then for one to activate.
;; In: 15,s = the event mask
;; Out: zero = clear if there is one
.proc GetActivate
    lda 15,s
    and #1 << EVENT_ACTIVATE
    beq Finish
    lda DeactivatePending
    bne Deactivate
    lda ActivatePending
    beq Finish
    ldy #EVENT_MESSAGE
    lda ActiveWindow
    sta [EventRecord],y
    iny
    iny
    lda ActiveWindow + 2
    sta [EventRecord],y
    lda #ACTIVATE_FLAG
    sta ActivateFlags

    ;; If one window belongs to the system and the other to the program, the event says so.
    CheckKinds:
    lda InactiveWindow
    beq SetFlags
    lda ActiveWindow
    beq SetFlags
    ldy #4
    lda [ActiveWindow],y
    eor InactiveKind
    bpl SetFlags
    lda ActivateFlags
    ora #ACTIVATE_CHANGE
    sta ActivateFlags

    ;; Sets the event's flags.
    SetFlags:
    ldy #EVENT_MODIFIERS
    lda [EventRecord],y
    ora ActivateFlags
    sta [EventRecord],y
    lda TakeEvent
    beq SetKind
    lda DeactivatePending
    beq TakeActivate
    stz DeactivatePending
    bra SetKind

    ;; It was the activate event.
    TakeActivate:
    stz ActivatePending

    ;; Sets the event's kind.
    SetKind:
    lda #EVENT_ACTIVATE
    sta [EventRecord]
    lda #1

    ;; Returns.
    Finish:
    rts

    ;; A window has to be deactivated.
    Deactivate:
    stz ActivateFlags
    ldy #EVENT_MESSAGE
    lda InactiveWindow
    sta [EventRecord],y
    iny
    iny
    lda InactiveWindow + 2
    sta [EventRecord],y
    bra CheckKinds
.endproc

;; Looks for a switch event. An update event goes before it.
;; In: 15,s = the event mask
;; Out: zero = clear if there is one
.proc GetSwitch
    lda 15,s
    and #1 << EVENT_SWITCH
    beq Finish
    lda SwitchPending
    beq Finish
    lda 15,s
    jsr GetUpdate::WithMask
    bne Finish
    lda TakeEvent
    beq SetKind
    stz SwitchPending

    ;; Sets the event's kind.
    SetKind:
    lda #EVENT_SWITCH
    sta [EventRecord]
    lda #1

    ;; Returns.
    Finish:
    rts
.endproc

;; Looks for an event in the queue. A journal's driver can change or replace it.
;; In: 15,s = the event mask
;; Out: A = the event's kind, zero = clear if there is one
.proc GetQueued
    inc KeepRecord
    lda 15,s
    jsr CallQueue
    stz KeepRecord
    lda JournalFlag
    beq GetKind
    lda EventRecord
    sta JournalData
    lda EventRecord + 2
    sta JournalData + 2
    ldx #JOURNAL_EVENT
    jsr CallJournal

    ;; Gets the kind from the record.
    GetKind:
    lda [EventRecord]
    rts
.endproc

;; Asks the Window Manager for an update event.
;; In: 15,s = the event mask
;; Out: zero = clear if there is one
;; Entry:
;;   WithMask = A is the event mask
.proc GetUpdate
    lda 15,s

    ;; Has the mask.
    WithMask:
    and #1 << EVENT_UPDATE
    beq Finish
    lda HaveWindows
    beq Finish
    pea 0
    lda EventRecord + 2
    pha
    lda EventRecord
    pha
    ldx #TOOL_CHECK_UPDATE
    jsl ToolDispatcher
    pla

    ;; Returns.
    Finish:
    rts
.endproc

;; Calls <GetOSEvent> or <OSEventAvail> for the caller's record.
;; In: A = the event mask
;; Out: A = the call's result
.proc CallQueue
    pea 0
    pha
    lda EventRecord + 2
    pha
    lda EventRecord
    pha
    lda TakeEvent
    beq OnlyLook
    jsl FIRMWARE_BANK + CallGetOSEvent
    bra Finish

    ;; The event stays.
    OnlyLook:
    jsl FIRMWARE_BANK + CallOSEventAvail

    ;; Gets the result.
    Finish:
    pla
    rts
.endproc

;; Calls <GetMouse> without the dispatcher.
.proc CallGetMouse
    tdc
    jsl FIRMWARE_BANK + GetMouse
    rtl
.endproc

;; Calls <GetOSEvent> without the dispatcher.
.proc CallGetOSEvent
    tdc
    jsl FIRMWARE_BANK + GetOSEvent
    rtl
.endproc

;; Calls <OSEventAvail> without the dispatcher.
.proc CallOSEventAvail
    tdc
    jsl FIRMWARE_BANK + OSEventAvail
    rtl
.endproc

.if ROM_VERSION = 3
;; Starts without a keystroke translation table, and gets that of the setting.
.proc StartKeyTranslation
    stz KeyTableHandle
    stz KeyTableHandle + 2
    stz DeadKey
    pea $FFFF
    ldx #TOOL_SET_KEY_TRANSLATION
    jsl ToolDispatcher
    rts
.endproc
.endif

;; EventAvail: does as <GetNextEvent>, but the event stays, and the Desk Manager does not see it.
;; Out: A = 0 or the error, carry = set for an error
.proc EventAvail
    phd
    tcd
    bne Look
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return6::PullPageWithError

    ;; Looks for the event.
    Look:
    jmp GetNextEvent::Look
.endproc

;; GetMouse: gives the mouse's place in the current port's coordinates.
;; Out: A = 0 or the error, carry = set for an error
.proc GetMouse
    phd
    tcd
    bne GetIt
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return4::PullPageWithError

    ;; Gets the place on the screen.
    GetIt:
    php
    sei
    lda 10,s
    sta EventPlace
    lda 12,s
    sta EventPlace + 2
    ldy #0
    jsr StoreMousePlace
    lda JournalFlag
    beq MakeLocal
    lda EventPlace
    sta JournalData
    lda EventPlace + 2
    sta JournalData + 2
    ldx #JOURNAL_MOUSE
    jsr CallJournal

    ;; Changes it to the port's coordinates.
    MakeLocal:
    lda EventPlace + 2
    pha
    lda EventPlace
    pha
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    plp
    jmp Return4::PullPage
.endproc

;; Button: tells whether a mouse button is down.
;; Out: A = 0 or the error, carry = set for an error
.proc Button
    phd
    tcd
    bne CheckNumber
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return2::PullPageWithError

    ;; Is there such a button?
    CheckNumber:
    lda 9,s
    cmp #2
    bcc GetIt
    ldx #ERROR_BAD_BUTTON
    jmp Return2::PullPageWithError

    ;; Gets its state.
    GetIt:
    asl a
    tax
    lda MouseState
    and FIRMWARE_BANK + ButtonBits,x
    beq GiveIt
    lda #1

    ;; Gives the result, which a journal's driver can change.
    GiveIt:
    sta 11,s
    lda JournalFlag
    beq Finish
    stz JournalData + 2
    clc
    tsc
    adc #11
    sta JournalData
    ldx #JOURNAL_BUTTON
    jsr CallJournal

    ;; Ends.
    Finish:
    jmp Return2::PullPage
.endproc

;; StillDown: tells whether a mouse button is still down after its event: it is down, and the queue has no other event
;; of it.
;; Out: A = 0 or the error, carry = set for an error
.proc StillDown
    phd
    tcd
    bne CheckNumber
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return2::PullPageWithError

    ;; Is there such a button?
    CheckNumber:
    lda 9,s
    cmp #2
    bcc GetIt
    ldx #ERROR_BAD_BUTTON
    jmp Return2::PullPageWithError

    ;; Asks <Button>.
    GetIt:
    pea 0
    pha
    jsl FIRMWARE_BANK + CallButton
    pla
    beq GiveIt
    inc OneButton
    lda 9,s
    sta WantedButton
    pea 0
    pea MOUSE_EVENTS
    pea 0
    tdc
    clc
    adc #ScratchEvent
    pha
    jsl FIRMWARE_BANK + CallEventAvail
    stz OneButton
    pla
    bne Released
    lda #1
    bra GiveIt

    ;; It was up in between.
    Released:
    lda #0

    ;; Gives the result.
    GiveIt:
    sta 11,s
    jmp Return2::PullPage
.endproc

;; Calls <Button> without the dispatcher.
.proc CallButton
    tdc
    jsl FIRMWARE_BANK + Button
    rtl
.endproc

;; Calls <EventAvail> without the dispatcher.
.proc CallEventAvail
    tdc
    jsl FIRMWARE_BANK + EventAvail
    rtl
.endproc

;; WaitMouseUp: does as <StillDown>, and takes the button's event when it is up.
;; Out: A = 0 or the error, carry = set for an error
.proc WaitMouseUp
    phd
    tcd
    bne CheckNumber
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return2::PullPageWithError

    ;; Is there such a button?
    CheckNumber:
    lda 9,s
    cmp #2
    bcc GetIt
    ldx #ERROR_BAD_BUTTON
    jmp Return2::PullPageWithError

    ;; Asks <StillDown>.
    GetIt:
    pea 0
    pha
    jsl FIRMWARE_BANK + CallStillDown
    pla
    bne GiveIt
    inc OneButton
    lda 9,s
    sta WantedButton
    pea 0
    pea 1 << EVENT_MOUSE_UP
    pea 0
    tdc
    clc
    adc #ScratchEvent
    pha
    jsl FIRMWARE_BANK + CallGetNextEvent
    stz OneButton
    pla
    lda #0

    ;; Gives the result.
    GiveIt:
    sta 11,s
    jmp Return2::PullPage
.endproc

;; Calls <StillDown> without the dispatcher.
.proc CallStillDown
    tdc
    jsl FIRMWARE_BANK + StillDown
    rtl
.endproc

;; Calls <GetNextEvent> without the dispatcher.
.proc CallGetNextEvent
    tdc
    jsl FIRMWARE_BANK + GetNextEvent
    rtl
.endproc

;; TickCount: gives the count of ticks. A journal's driver can change it.
;;
;; A bug of Apple's in ROM 00 and ROM 01: the function does not set its direct page, so with a journal it uses
;; <JournalData> in the caller's direct page. ROM 03 does, but then the caller's D is on the stack too, and the address
;; that the journal gets for the count is two bytes too low.
;; Out: A = 0 or the error, carry = set for an error
.proc TickCount
    cmp #0
    bne GetIt
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return0::WithError

    ;; Gets the count.
    GetIt:
.if ROM_VERSION = 3
    phd
    tcd
    php
    sei
.endif
.if ROM_VERSION = 3
    lda TickCounter
    sta 10,s
    lda TickCounter + 2
    sta 12,s
.else
    lda TickCounter
    sta 7,s
    lda TickCounter + 2
    sta 9,s
.endif
.if ROM_VERSION = 3
    plp
.endif
    lda JournalFlag
    beq Finish
    stz JournalData + 2
    clc
    tsc
    adc #7
    sta JournalData
    ldx #JOURNAL_TICKS
    jsr CallJournal

    ;; Ends.
    Finish:
.if ROM_VERSION = 3
    jmp Return0::PullPage
.else
    jmp Return0
.endif
.endproc

;; GetDblTime: gives the most ticks between the clicks of a double click, from the Control Panel's setting.
;; Out: A = 0 or the error, carry = set for an error
.proc GetDblTime
    cmp #0
    bne GetIt
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return0::WithError

    ;; Gets the setting.
    GetIt:
    pea 0
    pea SETTING_DOUBLE_CLICK
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    pla
    asl a
    asl a
    tax
    lda FIRMWARE_BANK + DoubleClickTimes,x
    sta 7,s
    inx
    inx
    lda FIRMWARE_BANK + DoubleClickTimes,x
    sta 9,s
    jmp Return0
.endproc

;; GetCaretTime: gives the ticks between two blinks of the caret, from the Control Panel's setting.
;; Out: A = 0 or the error, carry = set for an error
.proc GetCaretTime
    cmp #0
    bne GetIt
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return0::WithError

    ;; Gets the setting.
    GetIt:
    pea 0
    pea SETTING_CARET_BLINK
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    pla
    asl a
    asl a
    tax
    lda FIRMWARE_BANK + CaretTimes,x
    sta 7,s
    inx
    inx
    lda FIRMWARE_BANK + CaretTimes,x
    sta 9,s
    jmp Return0
.endproc

;; SetSwitch: has <GetNextEvent> give a switch event.
;; Out: A = 0 or the error, carry = set for an error
.proc SetSwitch
    phd
    tcd
    bne SetIt
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return0::PullPageWithError

    ;; Sets it.
    SetIt:
    lda #1
    sta SwitchPending
    jmp Return0::PullPage
.endproc
