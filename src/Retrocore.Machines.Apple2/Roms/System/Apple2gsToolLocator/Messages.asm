; retrocore: style=strict
;; The Tool Locator's messages ($BFB5-$C2D6): blocks of data with a number, which a program leaves for another one.
;; They are a list that starts at the work area of the system's tool set <MESSAGE_TOOL_SET>.

;; MessageByName: finds the message with the caller's name, or adds one.
;; Out: A = 0 or the error, carry = set for an error
.proc MessageByName
    ;; The messages with a name.
    NamedCount = $01

    ;; The handle of a message.
    MessageHandle = $03

    ;; The highest number of a message with a name, or 0.
    HighestId = $07

    ;; A message's address.
    Message = $09

    ;; The address of the name in the caller's record.
    Name = $0D

    ;; The caller's record: its length, the name and the data.
    Record = $19

    ;; The caller's flag: not 0 to add a message, or to replace one with this name.
    CreateIt = $1D

    ;; The message's number, for the caller.
    ResultId = $1F

    ;; $FFFF when the message has been made, and 0 when there was one, for the caller.
    WasCreated = $21

    phd
    tsc
    sec
    sbc #$10
    tcs
    tcd
    stz NamedCount
    stz HighestId
    clc

    ; The name comes after the record's length.
    lda Record
    adc #2
    sta Name
    lda Record + 2
    adc #0
    sta Name + 2
    jsl IncrementBusyVector
    lda [Name]
    and #$00FF
    cmp #MESSAGE_NAME_LIMIT
    bcc LengthIsFine
    lda #ERROR_MESSAGE_NAME_TOO_LONG
    bra Finish

    ;; Finds it, or adds it.
    LengthIsFine:
    jsr FindOrAdd

    ;; Ends the call with the error in A.
    Finish:
    tax
    tsc
    clc
    adc #$10
    tcs
    pld
    ldy #6
    jml ToBusyStrip
.endproc

;; Looks through all messages for the name, and does what the caller wants.
;; Out: A = 0 or the error
.proc FindOrAdd
    jsr FirstMessage
    beq IsFirst

    ;; Does it have a name?
    LookNext:
    jsr ReadMessage
    tax
    bpl StepMessage

    ; It does. Its address is kept, as <CompareNames> changes it.
    inc MessageByName::NamedCount
    lda MessageByName::Message + 2
    pha
    lda MessageByName::Message
    pha
    jsr CompareNames
    tay
    pla
    sta MessageByName::Message
    pla
    sta MessageByName::Message + 2
    tya
    bne OtherName
    stx MessageByName::ResultId
    lda MessageByName::CreateIt
    beq WasThere
    jsr Add

    ;; It is there already.
    WasThere:
    stz MessageByName::WasCreated
    rts

    ;; Keeps the highest number.
    OtherName:
    cpx MessageByName::HighestId
    bcc StepMessage
    stx MessageByName::HighestId

    ;; Goes on to the next one.
    StepMessage:
    jsr NextMessage
    bne LookNext
    lda MessageByName::HighestId
    bpl IsFirst
    and #$7FFF
    inc a
    cmp MessageByName::NamedCount
    beq TakeNext
    jmp FindFree

    ;; There are no numbers left.
    IsFull:
    lda #ERROR_MESSAGES_FULL
    rts

    ;; It is the first message with a name.
    IsFirst:
    lda #$8000
    sta MessageByName::ResultId
    jmp Add

    ;; None is free below, so it gets the next one.
    TakeNext:
    lda MessageByName::HighestId
    inc a
    beq IsFull
    sta MessageByName::ResultId
    jmp Add

    ;; Adds the message, if the caller wants that. Its number is in <MessageByName::ResultId>.
    Add:
    lda MessageByName::CreateIt
    bne MakeBlock
    lda #ERROR_MESSAGE_NOT_FOUND
    rts

    ;; Allocates a block for the record and what comes before it.
    MakeBlock:
    pha
    pha
    clc
    lda [MessageByName::Record]
    adc #MESSAGE_DATA
    tax
    lda #0
    rol a
    pha
    phx
    pea MESSAGE_OWNER
    pea 0
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    tax
    pla
    sta MessageByName::MessageHandle
    pla
    sta MessageByName::MessageHandle + 2
    bcc HaveBlock
    txa
    rts

    ;; Copies the caller's record.
    HaveBlock:
    jsr ReadMessage
    lda #MESSAGE_DATA
    jsr AddToMessage
    lda [MessageByName::Record]
    tay
    dey
    sep #%00100000

    ;; Copies a byte.
    CopyByte:
    .a8
    lda [MessageByName::Record],y
    sta [MessageByName::Message],y
    dey
    bpl CopyByte
    rep #%00100000
    .a16
    pea MESSAGE_ADD
    lda MessageByName::ResultId
    pha
    lda MessageByName::MessageHandle + 2
    pha
    lda MessageByName::MessageHandle
    pha
    ldx #TOOL_MESSAGE_CENTER
    jsl ToolDispatcher

    ; <MessageCenter> has made a copy of the block.
    pha
    lda #$FFFF
    sta MessageByName::WasCreated
    lda MessageByName::MessageHandle + 2
    pha
    lda MessageByName::MessageHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    pla
    rts

    ;; Compares a message's name with the caller's, without regard to bit 7. Y = 0 when they are the same.
    CompareNames:
    lda #MESSAGE_NAME
    jsr AddToMessage
    lda #0
    sep #%00100000
    .a8
    lda [MessageByName::Name]
    cmp [MessageByName::Message]
    bne HaveAnswer
    tay

    ;; Compares a character, from the last one down.
    NextCharacter:
    lda [MessageByName::Name],y
    eor [MessageByName::Message],y
    and #$7F
    bne HaveAnswer
    dey
    bne NextCharacter

    ;; Returns.
    HaveAnswer:
    rep #%00100000
    .a16
    rts

    ;; A number is free below the highest one: tries each from the first one up.
    FindFree:
    lda #MESSAGE_FIRST_NAMED - 1
    sta MessageByName::ResultId

    ;; Tries the next number.
    TryNumber:
    jsr FirstMessage
    inc MessageByName::ResultId

    ;; Does a message have it?
    LookAt:
    jsr ReadMessage
    bpl StepOver
    cmp MessageByName::ResultId
    beq TryNumber

    ;; No, not this one.
    StepOver:
    jsr NextMessage
    bne LookAt
    jmp Add
.endproc

;; Finds the first message.
;; Out: MessageByName::MessageHandle = its handle, or 0, zero = set when there is none
.proc FirstMessage
    pha
    pha
    pea 0
    pea MESSAGE_TOOL_SET
    ldx #TOOL_GET_WAP
    jsl ToolDispatcher
    pla
    sta MessageByName::MessageHandle
    pla
    sta MessageByName::MessageHandle + 2
    ora MessageByName::MessageHandle
    rts
.endproc

;; Gets a message's address and its number.
;; In: MessageByName::MessageHandle = its handle
;; Out: MessageByName::Message = its address, A = its number, negative = set for one with a name
.proc ReadMessage
    lda [MessageByName::MessageHandle]
    sta MessageByName::Message
    ldy #HANDLE_ADDRESS + 2
    lda [MessageByName::MessageHandle],y
    sta MessageByName::Message + 2
    ldy #MESSAGE_ID
    lda [MessageByName::Message],y
    rts
.endproc

;; Adds A to <MessageByName::Message>.
.proc AddToMessage
    clc
    adc MessageByName::Message
    sta MessageByName::Message
    bcc Done
    inc MessageByName::Message + 2

    ;; Returns.
    Done:
    rts
.endproc

;; Gets the handle of the message after <MessageByName::Message>.
;; Out: MessageByName::MessageHandle = the handle, or 0, zero = set when there is none
.proc NextMessage
    lda [MessageByName::Message]
    sta MessageByName::MessageHandle
    ldy #MESSAGE_NEXT + 2
    lda [MessageByName::Message],y
    sta MessageByName::MessageHandle + 2
    ora MessageByName::MessageHandle
    rts
.endproc

;; MessageCenter: adds a message, gets one, or deletes one.
;; Out: A = 0 or the error, carry = set for an error
.proc MessageCenter
    ;; The address of a message.
    Link = $00

    ;; The handle of a message.
    Handle = $04

    ;; The handle of the message before it, or 0. <GetMessage::CopyMessage> has a size here.
    Before = $08

    ;; The caller's direct page, under the two return addresses.
    KeptPage = $0C

    ;; The two return addresses.
    ReturnAddresses = $0E

    ;; The caller's handle.
    CallerHandle = $14

    ;; The message's number.
    Id = $18

    ;; What to do, from 1 up.
    Action = $1A

    phd
    tsc
    sec
    sbc #$0C
    tcs
    inc a
    tcd
    lda Action
    dec a
    asl a
    tax
    jsr (MessageActions,x)
    tax
    lda ReturnAddresses
    sta CallerHandle + 2
    lda ReturnAddresses + 2
    sta Id
    lda ReturnAddresses + 4
    sta Action
    lda KeptPage
    tcd
    tsc
    clc
    adc #$16
    tcs
    txa
    cmp #1
    rtl
.endproc

;; The routine for each action.
MessageActions:
    .word AddMessage, GetMessage, DeleteMessage

;; Adds a copy of the caller's message at the start of the list. A message with the same number goes.
;; Out: A = 0 or the error, carry = set for an error
.proc AddMessage
    jsr DeleteMessage
    lda MessageCenter::CallerHandle
    sta MessageCenter::Handle
    lda MessageCenter::CallerHandle + 2
    sta MessageCenter::Handle + 2
    pha
    pha
    pea 0
    pea 2
    pea MESSAGE_OWNER
    pea ATTRIBUTE_NO_SPECIAL
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    plx
    stx MessageCenter::CallerHandle
    plx
    stx MessageCenter::CallerHandle + 2
    bcs Return
    jsr GetMessage::CopyMessage
    bcs Return
    jsr FirstLink
    pei (MessageCenter::Handle + 2)
    pei (MessageCenter::Handle)
    lda MessageCenter::CallerHandle
    ldx MessageCenter::CallerHandle + 2
    jsr FirstLink::Follow

    ; The old first message is the second one now.
    pla
    sta [MessageCenter::Link]
    pla
    sta [MessageCenter::Link],y
    iny
    iny
    lda MessageCenter::Id
    sta [MessageCenter::Link],y
    cmp #MESSAGE_DESKTOP
    bne SetFirst

    ; An old program's desktop message has a pattern of 16 bytes only.
    pha
    pha
    pei (MessageCenter::Handle + 2)
    pei (MessageCenter::Handle)
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    pla
    plx
    bne SetFirst
    cmp #MESSAGE_DESKTOP_SIZE
    bcs SetFirst
    pea 0
    pea MESSAGE_DESKTOP_SIZE
    pei (MessageCenter::Handle + 2)
    pei (MessageCenter::Handle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    lda MessageCenter::Handle
    ldx MessageCenter::Handle + 2
    jsr FirstLink::Follow
    ldy #MESSAGE_DESKTOP_PATTERN
    ldx #MESSAGE_DESKTOP_PATTERN + 16

    ;; Repeats its pattern. X, Y = the place to write, and the place to read.
    RepeatPattern:
    lda [MessageCenter::Link],y
    phy
    txy
    sta [MessageCenter::Link],y
    tyx
    ply
    iny
    iny
    inx
    inx
    cpy #MESSAGE_DESKTOP_PATTERN + 16
    bcc RepeatPattern

    ;; Has the message at <MessageCenter::Handle> start the list.
    SetFirst:
    pea 0
    pea MESSAGE_TOOL_SET
    pei (MessageCenter::Handle + 2)
    pei (MessageCenter::Handle)
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher

    ;; Returns with the error or the carry clear.
    Return:
    rts
.endproc

;; Copies a message to the caller's handle.
;; Out: A = 0 or the error, carry = set for an error
.proc GetMessage
    jsr FindMessage
    bcs Return

    ;; Copies the block of <MessageCenter::Handle> to the block of <MessageCenter::CallerHandle>, and gives that its
    ;; size.
    CopyMessage:
    pha
    pha
    pei (MessageCenter::Handle + 2)
    pei (MessageCenter::Handle)
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    ply
    plx
    bcs Return
    sty MessageCenter::Before
    stx MessageCenter::Before + 2
    phx
    phy
    pei (MessageCenter::CallerHandle + 2)
    pei (MessageCenter::CallerHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Return
    pei (MessageCenter::Handle + 2)
    pei (MessageCenter::Handle)
    pei (MessageCenter::CallerHandle + 2)
    pei (MessageCenter::CallerHandle)
    pei (MessageCenter::Before + 2)
    pei (MessageCenter::Before)
    ldx #TOOL_HAND_TO_HAND
    jsl ToolDispatcher

    ;; Returns.
    Return:
    rts
.endproc

;; Takes a message out of the list, and disposes of it.
;; Out: A = 0 or the error, carry = set for an error
.proc DeleteMessage
    jsr FindMessage
    bcs Return

    ; The parameter for <DisposeHandle> below.
    pei (MessageCenter::Handle + 2)
    pei (MessageCenter::Handle)
    lda [MessageCenter::Link]
    sta MessageCenter::Handle
    ldy #MESSAGE_NEXT + 2
    lda [MessageCenter::Link],y
    sta MessageCenter::Handle + 2
    lda MessageCenter::Before
    ora MessageCenter::Before + 2
    bne HasBefore
    jsr AddMessage::SetFirst
    bra Dispose

    ;; The message before it gets its link.
    HasBefore:
    lda [MessageCenter::Before]
    sta MessageCenter::Link
    lda [MessageCenter::Before],y
    sta MessageCenter::Link + 2
    lda MessageCenter::Handle
    sta [MessageCenter::Link]
    lda MessageCenter::Handle + 2
    sta [MessageCenter::Link],y

    ;; Disposes of it.
    Dispose:
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Returns.
    Return:
    rts
.endproc

;; Finds the first message, for <MessageCenter>.
;; Out: MessageCenter::Handle = its handle, or 0, MessageCenter::Link = its address,
;;   MessageCenter::Before = 0, A = 0 when there is none
;; Entry:
;;   Follow = takes the handle in A and X
.proc FirstLink
    stz MessageCenter::Before
    stz MessageCenter::Before + 2
    pha
    pha
    pea 0
    pea MESSAGE_TOOL_SET
    ldx #TOOL_GET_WAP
    jsl ToolDispatcher
    pla
    plx

    ;; Takes the handle in A and X. For the handle 0 it reads the address 0.
    Follow:
    sta MessageCenter::Handle
    stx MessageCenter::Handle + 2
    lda [MessageCenter::Handle]
    sta MessageCenter::Link
    ldy #HANDLE_ADDRESS + 2
    lda [MessageCenter::Handle],y
    sta MessageCenter::Link + 2
    lda MessageCenter::Handle
    ora MessageCenter::Handle + 2
    rts
.endproc

;; Finds the message with the number <MessageCenter::Id>.
;; Out: MessageCenter::Handle = its handle, MessageCenter::Link = its address, MessageCenter::Before = the handle of the
;;   one before it, or 0, carry = set with the error in A when there is none
.proc FindMessage
    jsr FirstLink
    beq NotFound

    ;; Is it this one? Y is 2, the place of the link's high word.
    NextLink:
    lda [MessageCenter::Link],y
    tax
    iny
    iny
    lda [MessageCenter::Link],y
    cmp MessageCenter::Id
    clc
    beq Return
    lda MessageCenter::Handle
    sta MessageCenter::Before
    lda MessageCenter::Handle + 2
    sta MessageCenter::Before + 2
    lda [MessageCenter::Link]
    jsr FirstLink::Follow
    bne NextLink

    ;; There is no such message.
    NotFound:
    lda #ERROR_MESSAGE_NOT_FOUND
    sec

    ;; Returns.
    Return:
    rts
.endproc
