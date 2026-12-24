; retrocore: style=strict
;; The Event Manager's calls for the queue ($C207-$C58C). It is a list of entries of 18 bytes, whose first word is the
;; offset of the next one. The others are the event.

;; PostEvent: puts an event in the queue, with the time and the mouse's place. The caller's result is 1 if the event
;; mask does not let it through. When the queue is full, the oldest event is lost.
;; Out: A = 0 or the error, carry = set for an error
.proc PostEvent
    phd
    tcd
    bne CheckKind
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return6::PullPageWithError

    ;; Is there such a kind?
    CheckKind:
.if ROM_VERSION = 0
    php
    sei

    ; A bug of Apple's: with a bad kind the flags stay on the stack, so the return goes wrong.
    lda 14,s
.else
    lda 13,s
.endif
    cmp #EVENT_KINDS
    bcc CheckMask
    ldx #ERROR_BAD_EVENT
    jmp Return6::PullPageWithError

    ;; Does the mask let it through?
    CheckMask:
.if ROM_VERSION != 0
    php
    sei
.endif
    asl a
    tax
    lda FIRMWARE_BANK + EventBits,x
    and EventMask
.if ROM_VERSION = 0
    bne FindEntry
.else
    bne CheckRepeat
.endif

    ;; It does not go in the queue.
    Refuse:
    lda #1
    sta 16,s
    plp
    jmp Return6::PullPage

.if ROM_VERSION != 0
    ;; A repeated key only goes into an empty queue, or in ROM 03 into one with no more events than the limit.
    CheckRepeat:
    lda 14,s
    cmp #EVENT_AUTO_KEY
    bne FindEntry
    lda FirstEntry
.endif
.if ROM_VERSION = 3
    beq FindEntry
    jsr LockQueue
    ldx #0
    ldy FirstEntry

    ;; Counts the entries in the queue.
    CountNext:
    inx
    lda [Queue],y
    tay
    bne CountNext
    cpx AutoKeyLimit
    bcs Refuse
    bra HaveQueue
.elseif ROM_VERSION = 1
    bne Refuse
.endif

    ;; Looks for a free entry.
    FindEntry:
    jsr LockQueue
.if ROM_VERSION = 3

    ;; The queue is locked.
    HaveQueue:
.endif
    ldy #ENTRY_KIND
    ldx QueueCount

    ;; Is the entry free?
    NextEntry:
    lda [Queue],y
    cmp #ENTRY_FREE
    beq HaveEntry
    clc
    tya
    adc #ENTRY_SIZE
    tay
    dex
    bne NextEntry

    ; All are taken, so the first one goes.
    ldy FirstEntry
    lda [Queue],y
    sta FirstEntry
    iny
    iny

    ;; Fills it.
    HaveEntry:
    clc
    tya
    adc Queue
    sta EventPlace
    lda #0
    adc Queue + 2
    sta EventPlace + 2
    dey
    dey
    sty QueueEntry
    lda 14,s
    sta [EventPlace]
    ldy #EVENT_MESSAGE
    lda 10,s
    sta [EventPlace],y
    iny
    iny
    lda 12,s
    sta [EventPlace],y
    jsr FillEvent
    jsr AddEntry
    jsr UnlockQueue
    plp
    lda #0
    sta 15,s
    jmp Return6::PullPage
.endproc

;; FlushEvents: takes the events of a mask out of the queue, up to one of a second mask. The caller's result is that
;; one's kind, or 0.
;; Out: A = 0 or the error, carry = set for an error
.proc FlushEvents
    phd
    tcd
    bne Start
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return4::PullPageWithError

    ;; Starts with the oldest one.
    Start:
    php
    sei
    jsr LockQueue
    lda FirstEntry
    sta QueueEntry
    tay
    beq Finish

    ;; Has an entry.
    NextEntry:
    iny
    iny
    lda [Queue],y
    cmp #EVENT_KINDS
    bcc CheckEntry
    pea ERROR_QUEUE_DAMAGED
    pea 0
    pea 0
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher

    ;; Is it one to stop at?
    CheckEntry:
    asl a
    tax
    lda FIRMWARE_BANK + EventBits,x
    tax
    and 10,s
    bne Stop
    txa
    and 12,s
    beq GoOn
    lda #ENTRY_FREE
    sta [Queue],y
    jsr RemoveEntry

    ;; Goes to the next entry.
    GoOn:
    ldy QueueEntry
    lda [Queue],y
    sta QueueEntry
    tay
    bne NextEntry
    bra Finish

    ;; Stops here.
    Stop:
    lda [Queue],y

    ;; Gives the result.
    Finish:
    sta 14,s
    jsr UnlockQueue
    plp
    jmp Return4::PullPage
.endproc

;; GetOSEvent: gives the oldest event in the queue that the mask lets through, and takes it.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Look = is <OSEventAvail>, which looks without taking
.proc GetOSEvent
    phd
    tcd
    bne Take
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return6::PullPageWithError

    ;; Takes the event.
    Take:
    inc TakeEntry

    ;; Starts with the oldest one.
    Look:
    php
    sei
    jsr LockQueue
    lda 14,s
    beq NoEvent
    lda FirstEntry
    sta QueueEntry
    tay
    beq NoEvent

    ;; Has an entry.
    NextEntry:
    iny
    iny
    lda [Queue],y
    cmp #EVENT_KINDS
    bcc CheckEntry
    pea ERROR_QUEUE_DAMAGED
    pea 0
    pea 0
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher

    ;; Does the mask let it through?
    CheckEntry:
.if ROM_VERSION = 3
    ; Does nothing.
    phy
    pha
    pla
    ply
.endif
    asl a
    tax
    lda FIRMWARE_BANK + EventBits,x
    and 14,s
    beq GoOn
    lda OneButton
    beq GiveIt
    lda [Queue],y
    cmp #EVENT_KEY_DOWN
    bcs GiveIt

    ; The message of a mouse event is its button.
    clc
    tya
    adc #EVENT_MESSAGE
    tay
    lda [Queue],y
    cmp WantedButton
    beq GiveIt

    ;; Goes to the next entry.
    GoOn:
    ldy QueueEntry
    lda [Queue],y
    sta QueueEntry
    tay
    bne NextEntry

    ;; There is none, so the record gets an event of kind 0.
    NoEvent:
    lda KeepRecord
    bne GiveNone
    lda 10,s
    sta EventPlace
    lda 12,s
    sta EventPlace + 2
    lda #0
    sta [EventPlace]
    ldy #EVENT_MESSAGE
    sta [EventPlace],y
    iny
    iny
    sta [EventPlace],y
    jsr FillEvent

    ;; The caller's result is 0.
    GiveNone:
    lda #0
    bra Finish

    ;; Copies the event.
    GiveIt:
    lda 10,s
    sta EventRecord
    lda 12,s
    sta EventRecord + 2
    clc
    lda QueueEntry
    adc #ENTRY_KIND
    adc Queue
    sta EventPlace
    lda #0
    adc Queue + 2
    sta EventPlace + 2
    ldy #EVENT_SIZE - 2

    ;; Copies a word.
    NextWord:
    lda [EventPlace],y
    sta [EventRecord],y
    dey
    dey
    bpl NextWord
    lda TakeEntry
    beq GiveTrue
    lda #ENTRY_FREE
    ldy QueueEntry
    iny
    iny
    sta [Queue],y
    jsr RemoveEntry

    ;; The caller's result is 1.
    GiveTrue:
    lda #1

    ;; Gives the result.
    Finish:
    sta 16,s
    stz TakeEntry
    jsr UnlockQueue
    plp
    jmp Return6::PullPage
.endproc

;; OSEventAvail: does as <GetOSEvent>, but the event stays in the queue.
;; Out: A = 0 or the error, carry = set for an error
.proc OSEventAvail
    phd
    tcd
    bne Look
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return6::PullPageWithError

    ;; Looks for the event.
    Look:
    jmp GetOSEvent::Look
.endproc

;; SetEventMask: sets the events that <PostEvent> takes.
;; Out: A = 0 or the error, carry = set for an error
.proc SetEventMask
    phd
    tcd
    bne SetIt
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return2::PullPageWithError

    ;; Sets the mask.
    SetIt:
    lda 9,s
    sta EventMask
    jmp Return2::PullPage
.endproc

;; FakeMouse: gives the Event Manager a mouse's state from another device, as if the mouse had it.
;; Out: A = 0 or the error, carry = set for an error
.proc FakeMouse
    phd
    tcd
    bne SetState
    ldx #ERROR_EVENTS_NOT_STARTED
    jmp Return10::PullPageWithError

    ;; Sets the state.
    SetState:
    lda 9,s
    sta MouseState
    lda 11,s
    sta MousePlaceY
    lda 13,s
    sta MousePlaceX
.if ROM_VERSION = 3
    sep #%00110000
    .a8
    .i8
    lda MousePlaceX
    sta ToolMouseX
    lda MousePlaceX + 1
    sta ToolMouseXHigh
    lda MousePlaceY
    sta ToolMouseY
    lda MousePlaceY + 1
    sta ToolMouseYHigh
    rep #%00110000
    .a16
    .i16
.else
    lda MousePolled
    bne SetPolled
    sep #%00110000
    .a8
    .i8
    lda MouseSlot
    bmi Widen
    tax
    lda MousePlaceX
    sta l:MouseX,x
    lda MousePlaceX + 1
    sta l:MouseXHigh,x
    lda MousePlaceY
    sta l:MouseY,x
    lda MousePlaceY + 1
    sta l:MouseYHigh,x

    ;; Goes back to 16 bits.
    Widen:
    rep #%00110000
    .a16
    .i16
    bra PostIt

    ;; A mouse that is polled gets the place from a call.
    SetPolled:
    lda MousePlaceX
    pha
    lda MousePlaceY
    pha
    ldx #TOOL_POS_MOUSE
    jsl ToolDispatcher
.endif

    ;; Posts the events that the state asks for.
    PostIt:
    lda 15,s
    tax
    lda 17,s
    jsl FIRMWARE_BANK + PostMouse
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    jmp Return10::PullPage
.endproc

;; Posts the events for a mouse's state, for <FakeMouse>.
;; In: A = <MOUSE_BUTTON_CHANGED> if the buttons changed, X = the modifiers in the high byte
.proc PostMouse
    pha
    phx
    jmp MouseInterrupt::PostIt
.endproc

;; Puts the entry at <QueueEntry> at the queue's end.
.proc AddEntry
    lda #0
    ldy QueueEntry
    sta [Queue],y
    lda FirstEntry
    bne AfterLast
    lda QueueEntry
    sta FirstEntry
    sta LastEntry
    bra Finish

    ;; The last entry gets it as its next.
    AfterLast:
    lda QueueEntry
    ldy LastEntry
    sta [Queue],y
    sta LastEntry

    ;; Returns.
    Finish:
    rts
.endproc

;; Takes the entry at <QueueEntry> out of the queue.
.proc RemoveEntry
    lda FirstEntry
    cmp QueueEntry
    beq RemoveFirst

    ;; Looks for the entry before it.
    NextEntry:
    tay
    lda [Queue],y
    cmp QueueEntry
    beq RemoveNext
    lda [Queue],y
    bne NextEntry

    ;; Returns.
    Finish:
    rts

    ;; It is the first one.
    RemoveFirst:
    ldy QueueEntry
    lda [Queue],y
    sta FirstEntry
    lda QueueEntry
    cmp LastEntry
    bne Finish
    lda #0
    sta LastEntry
    bra Finish

    ;; Y has the entry before it.
    RemoveNext:
    tyx
    ldy QueueEntry
    lda [Queue],y
    txy
    sta [Queue],y
    lda QueueEntry
    cmp LastEntry
    bne Finish
    stx LastEntry
    bra Finish
.endproc

;; Locks the queue, and gets its address. Without a handle the machine stops.
.proc LockQueue
    lda QueueHandle
    ora QueueHandle + 2
    bne LockIt
    pea ERROR_QUEUE_HANDLE
    pea 0
    pea 0
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher

    ;; Locks it.
    LockIt:
    ldy #HandleAttributes
    lda [QueueHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [QueueHandle],y
    ldy #2
    lda [QueueHandle]
    sta Queue
    lda [QueueHandle],y
    sta Queue + 2
    rts
.endproc

;; Unlocks the queue.
.proc UnlockQueue
    lda QueueHandle
    ora QueueHandle + 2
    bne UnlockIt
    pea ERROR_QUEUE_HANDLE
    pea 0
    pea 0
    ldx #TOOL_SYS_FAIL_MGR
    jsl ToolDispatcher

    ;; Unlocks it.
    UnlockIt:
    ldy #HandleAttributes
    lda [QueueHandle],y
    and #~ATTRIBUTE_LOCKED & $FFFF
    sta [QueueHandle],y
    rts
.endproc

;; Gives the event at <EventPlace> its time, the mouse's place and the modifiers. The mouse's and the keyboard's
;; events have the modifiers in the high word of their message, where the handlers put them.
.proc FillEvent
    lda TickCounter
    ldy #EVENT_WHEN
    sta [EventPlace],y
    lda TickCounter + 2
    iny
    iny
    sta [EventPlace],y
    ldy #EVENT_WHERE
    jsr StoreMousePlace
    lda [EventPlace]
    beq GetModifiers
    cmp #EVENT_UPDATE
    bcc TakeModifiers

    ;; Gets them from the keyboard and the mouse.
    GetModifiers:
    sep #%00110000
    .a8
    .i8
    lda l:KeyModifiers
    pha
    lda #0
    pha
    rep #%00110000
    .a16
    .i16
    jsr MakeModifiers
    pla
    tya
    ldy #EVENT_MODIFIERS
    sta [EventPlace],y
    rts

    ;; Takes them from the message.
    TakeModifiers:
    ldy #EVENT_MESSAGE + 2
    lda [EventPlace],y
    ldy #EVENT_MODIFIERS
    sta [EventPlace],y
    lda #0
    ldy #EVENT_MESSAGE + 2
    sta [EventPlace],y
    rts
.endproc

;; Writes the mouse's place as a point.
;; In: Y = the offset from <EventPlace>
.proc StoreMousePlace
    lda MousePlaceY
    sta [EventPlace],y
    iny
    iny
    lda MousePlaceX
    sta [EventPlace],y
    rts
.endproc

;; Makes an event's modifier flags from the mouse's buttons and the keyboard's.
;; In: 3,s = the byte from <KeyModifiers> in the high byte
;; Out: Y = the flags
.proc MakeModifiers
    ldy #0
    ldx #0
    lda MouseState
    and FIRMWARE_BANK + ButtonBits,x
    bne CheckButton1
    tya
    ora #BUTTON_0_UP
    tay

    ;; Sets the flag of button 1 if it is up.
    CheckButton1:
    ldx #2
    lda MouseState
    and FIRMWARE_BANK + ButtonBits,x
    bne CheckKeys
    tya
    ora #BUTTON_1_UP
    tay

    ;; Adds the flags of the keys.
    CheckKeys:
    ldx #14
    lda 3,s
    pha

    ;; Has a bit, from the highest.
    NextBit:
    lda 1,s
    asl a
    sta 1,s
    bcc CountDown
    tya
    ora FIRMWARE_BANK + ModifierBits,x
    tay

    ;; Goes to the next one.
    CountDown:
    dex
    dex
    bpl NextBit
    pla
    rts
.endproc

;; Calls the journal's driver, if there is one.
;; In: X = what the data is, JournalData = the data's address
.proc CallJournal
    lda JournalFlag
    beq Finish
    pha
    phx
    lda JournalData + 2
    pha
    lda JournalData
    pha
    jsl JournalDriver

    ;; Returns.
    Finish:
    rts
.endproc
