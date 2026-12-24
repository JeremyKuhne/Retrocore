; retrocore: style=strict
;; The names of the sockets ($379F-$3D57).

;; RegisterName, call $0E: gives a socket a name, after a look on the network that nobody has it.
;; In: CallList = the list
;; Out: A = 16 bits wide
.proc RegisterName
.if ROM_VERSION = 3
    ldy #NameOwnSocket
    lda [CallList],y
    jsr CheckSocket
    bcc FindIt

    ;; The socket is not open, or no socket has the number.
    NotOpen:
    lda #ERROR_OTHER_SOCKET
    brl Finish

    ;; Looks for the socket.
    FindIt:
    jsr FindSocket
    beq NotOpen
.endif
    ldy #NameAddress
    lda [CallList],y
    clc
    adc #NameEntityName
    sta NamePointer
    ldy #NameAddress + 2
    lda [CallList],y
.if ROM_VERSION = 3
    adc #0
    sta NamePointer + 2
    jsr CheckName
    rep #%00110000
    bcc CheckOwn
.else
    sta NamePointer + 2
    sep #%00110000
    .a8
    .i8
    ldy #0
    ldx #2
    jsr FindTupleEnd::SkipStrings
    tay
    rep #%00110000
    .a16
    .i16

    ; The zone has to be "*".
    lda [NamePointer],y
    cmp #EVERY_ZONE
    beq CheckOwn
.endif
    lda #ERROR_BAD_NAME
    bra Finish

    ;; The name is good.
    CheckOwn:
    sep #%00110000
    .a8
    .i8
    ldy #NameNoCheck
    lda [CallList],y
    rep #%00110000
    .a16
    .i16
    beq CheckNetwork
.if ROM_VERSION = 3
    jsr FindOwnName
    bne NameExists
    jsr AddName
.else
    jsr AddName
    lda #0
.endif
    bra Finish

    ;; Looks for the name in this node, and then on the network.
    CheckNetwork:
    jsr FindOwnName
    beq LookUpName::StartLookup
.if ROM_VERSION = 3

    ;; This node has the name.
    NameExists:
.endif
    lda #ERROR_NAME_EXISTS
    bra Finish

    ;; Another lookup is on its way.
    Busy:
    rep #%00110000
    lda #ERROR_TOO_MANY_LOOKUPS

    ;; Sets the result.
    Finish:
    ldy #ListResult
    sta [CallList],y
    jmp TimeLookup::RunNameCompletion
.endproc

.if ROM_VERSION = 3
;; Looks whether a string has 1 to 32 letters.
;; In: NamePointer = the name, Y = the string's offset, A = 8 bits wide, X = 8 bits wide
;; Out: carry = set when it has not, A = the string's length
.proc CheckString
    .a8
    .i8
    lda [NamePointer],y
    beq NotGood
    cmp #LETTERS_MOST + 1
    bcs NotGood
    clc
    rts

    ;; It has none, or too many.
    NotGood:
    sec
    rts
.endproc

;; Looks at the lengths of a name's three strings. The zone may be empty.
;; In: NamePointer = the name
;; Out: carry = set when one is wrong, A = 8 bits wide, X = 8 bits wide
.proc CheckStrings
    sep #%00110000
    ldy #0
    jsr CheckString
    bcs Return
    ldx #1
    ldy #0
    jsr FindTupleEnd::SkipStrings
    jsr CheckString
    bcs Return
    ldx #1
    jsr FindTupleEnd::SkipStrings
    lda [NamePointer],y
    cmp #LETTERS_MOST + 1

    ;; Returns.
    Return:
    rts
.endproc

;; Looks whether a name is one for a socket of this node: its zone has to be "*".
;; In: NamePointer = the name
;; Out: carry = set when it is not
.proc CheckName
    sep #%00110000
    ldy #0
    ldx #2
    jsr FindTupleEnd::SkipStrings
    tay
    rep #%00110000
    .a16
    .i16
    lda [NamePointer],y
    cmp #EVERY_ZONE
    bne NotGood
    jsr CheckStrings
    bcc Return

    ;; It is not.
    NotGood:
    sec

    ;; Returns.
    Return:
    rts
.endproc

;; Ends a lookup of a name whose strings are not good.
.proc RefuseName
    rep #%00110000
    lda #ERROR_BAD_NAME
    bra RegisterName::Finish
.endproc

.endif
;; LookupName, call $10: finds the sockets with a name, on the network.
;; In: CallList = the list
;; Out: A = 16 bits wide
;; Entry:
;;   ConfirmName = ConfirmName, call $11: asks a node whether a socket has a name
;;   StartLookup = the look for <RegisterName>
.proc LookUpName
    ldy #LookupFound
    bra ClearResult

    ;; The entry of call $11.
    ConfirmName:
    ldy #ConfirmSocket

    ;; Clears the list's result: the count of names, or the socket.
    ClearResult:
.if ROM_VERSION = 3
    phy
    ldy #NameAddress
    lda [CallList],y
    sta NamePointer
    iny
    iny
    lda [CallList],y
    sta NamePointer + 2
    ply
.endif
    sep #%00110000
    .a8
    .i8
    lda #0
    sta [CallList],y
    rep #%00110000

    ;; Starts the lookup, one at a time.
    StartLookup:
    .a16
    .i16
.if ROM_VERSION = 3
    sep #%00110000
    jsr CheckStrings
    bcs RefuseName
    rep #%00110000
    lda LookupList + 1
    beq HoldWork
    jmp RegisterName::Busy

    ;; None is on its way.
    HoldWork:
.else
    lda LookupList + 1
    bne RegisterName::Busy
.endif
    jsr HoldNetworkWork
    lda #CALL_IS_LOOKING
    ldy #ListResult
    sta [CallList],y
    sep #%00110000
    .a8
    .i8
    inc LookupPacket + 1
    ldy #LookupRetries
    lda [CallList],y
    ldy #LookupRetriesLeft
    sta [CallList],y
    jsr SendLookup
    rep #%00110000
    .a16
    .i16
    lda CallList
    sta LookupList
    lda CallList + 2
    sta LookupList + 2
    jsr ReleaseNetworkWork
    rtl
.endproc

;; Sends a lookup again when its time is up, or ends it after the last time: a timer's routine. Far: a jsl calls it.
;; Entry:
;;   EndLookup = ends it with the result in A
;;   RunNameCompletion = runs the program's routine
.proc TimeLookup
    pea .bankbyte(NETWORK_BANK) << 8 | .bankbyte(NETWORK_BANK)
    plb
    plb
    rep #%00100000
    lda LookupList + 1
    sta CallList + 1
    beq Return
    sep #%00110000
    .a8
    .i8
    lda LookupList
    sta CallList
.if ROM_VERSION = 3
    rep #%00110000
    .a16
    lda LookupTimer + ListResult
    cmp #ERROR_TIMER_CANCELLED
    bne CountTry

    ; <CancelLookup> stopped the timer.
    stz LookupTimer
    lda #ERROR_LOOKUP_CANCELLED
    bra EndLookup

    ;; Counts one try less.
    CountTry:
    sep #%00110000
    .a8
.endif
    ldy #LookupRetriesLeft
    lda [CallList],y
    beq LastTime
    sec
    sbc #1
    sta [CallList],y
    jsr SendLookup

    ;; Returns.
    Return:
    rep #%00110000
    .a16
    .i16
    rtl

    ;; The last time is over.
    LastTime:
    .a8
    .i8
    stz LookupTimer
    stz LookupTimer + 1
    ldy #ListCall
    lda [CallList],y

    ; A name to register is free when nobody answered. A lookup has what came. A socket was not confirmed.
    cmp #CALL_LOOK_UP_NAME
    rep #%00110000
    .a16
    .i16
    beq Good
    bcs NotFound
    jsr AddName
.if ROM_VERSION = 3
    bra EndLookup
.endif

    ;; No error: the name is free, or the names that came are all.
    Good:
    lda #0
    bra EndLookup

    ;; Nobody confirmed the name.
    NotFound:
    lda #ERROR_NO_NAME

    ;; Sets the result, and stops the timer.
    EndLookup:
    ldy #ListResult
    sta [CallList],y
    stz LookupList + 1
    lda LookupTimer
    beq RunNameCompletion
    lda #CALL_STOP_TIMER << 8
    sta LookupTimer
    ldx #LookupTimer
    ldy #.bankbyte(NETWORK_BANK)
    jsr CallNetwork

    ;; Runs the program's routine.
    RunNameCompletion:
.if ROM_VERSION = 3
    ; Only for a call that goes on alone. The two exchanges look at the low byte.
    lda [CallList]
    xba
    xba
    bpl NoRoutine
.endif
    ldy #ListCompletion
    lda [CallList],y
    sta NetworkRoutine
    iny
    iny
    lda [CallList],y
    sta NetworkRoutine + 2
    ora NetworkRoutine
    beq NoRoutine
    jmp RunRoutine

    ;; There is none.
    NoRoutine:
    rtl
.endproc

;; Sends the lookup, and starts the timer for the next.
;; In: CallList = the list, A = 8 bits wide, X = 8 bits wide
;; Out: A = 8 bits wide, X = 8 bits wide
.proc SendLookup
    .a8
    .i8
    ldy #LookupInterval
    lda [CallList],y
    ldy #LookupTicks
    sta [CallList],y
    lda #NAMES_LOOKUP | 1
    sta LookupPacket
    ldy #ListCall
    lda [CallList],y
    cmp #CALL_CONFIRM_NAME
    rep #%00100000
    .a16
    beq ToOneNode
    stz NameDatagram + DatagramNetwork
    ldx BridgeNode
    bne ToBridge
    dex
    bra SetAddress

    ;; Asks the bridge to send it to every network.
    ToBridge:
    ldy #NAMES_BROADCAST | 1
    sty LookupPacket

    ;; Sets the node.
    SetAddress:
    stx NameDatagram + DatagramNode
    bra SetPacket

    ;; Asks the node that the list has.
    ToOneNode:
    ldy #ConfirmNetwork
    lda [CallList],y
    sta NameDatagram + DatagramNetwork
    ldy #ConfirmNode
    lda [CallList],y
    tay
    sty NameDatagram + DatagramNode

    ;; Sets the rest of the lookup.
    SetPacket:
    ldy #SOCKET_NAMES
    sty NameDatagram + DatagramKind
    sty NameDatagram + DatagramFromSocket
    sty NameDatagram + DatagramToSocket
    sty LookupPacket + 5
    lda ThisNetwork
    sta LookupPacket + 2
    lda [CallList]
    xba
    tax
    ldy #NameAddress
    lda [CallList],y

    ; Carry is set for RegisterName, whose name comes after 9 bytes.
    cpx #CALL_REGISTER_NAME
.if ROM_VERSION = 3
    bne ClearCarry
    adc #NameEntityName - 1
    bra SetName

    ;; The address stays as it is.
    ClearCarry:
    clc
.else
    bne SetName
    adc #NameEntityName - 1
.endif

    ;; Sets the name.
    SetName:
    sta NamePointer
    sta LookupBuffers + 14
    ldy #NameAddress + 2
    lda [CallList],y
.if ROM_VERSION = 3
    adc #0
.endif
    sta NamePointer + 2
    sta LookupBuffers + 16
    sep #%00110000
    .a8
    ldy #0
    jsr FindTupleEnd::FindNameEnd
    sta LookupBuffers + 12
    stz LookupBuffers + 13
    lda ThisNode
    sta LookupPacket + 4
    stz LookupPacket + 6
    stz NameDatagram + DatagramWantsSum
    rep #%00110000
    .a16
    .i16
    lda #LookupBuffers
    sta NameDatagram + DatagramBuffers
    lda #.bankbyte(NETWORK_BANK)
    sta NameDatagram + DatagramBuffers + 2
    ldx #NameDatagram
    ldy #.bankbyte(NETWORK_BANK)
    jsr SendDatagramOfList
    ldy #LookupInterval
    lda [CallList],y
    and #$00FF
    sta LookupTimer + TimerTicks
    lda #CALL_START_TIMER << 8 | GOES_ON_ALONE
    sta LookupTimer
    lda #TimeLookup
    sta LookupTimer + ListCompletion
    lda #.bankbyte(FIRMWARE_BANK)
    sta LookupTimer + ListCompletion + 2
    ldx #LookupTimer
    ldy #.bankbyte(NETWORK_BANK)
    jsr CallNetwork
    sep #%00110000
    .a8
    .i8
    rts
.endproc
.a16
.i16

;; Takes a datagram for socket 2: another node's lookup, or the replies to this one's. Far: a jsl calls it.
;; Entry:
;;   LeaveNames = drops the packet and puts page zero back
.proc ReceiveNames
    pea .bankbyte(NETWORK_BANK) << 8 | .bankbyte(NETWORK_BANK)
    plb
    plb
    ldx #NamePointer
    lda #6
    jsr PushZeroBytes
    sep #%00110000
    .a8
    .i8
    lda #DATAGRAM_NAMES
    cmp PacketHeader + HeaderKind
    bne LeaveNames
    rep #%00110000
    .a16
    .i16
    lda DatagramData
    sta NamePointer
    sep #%00110000
    .a8
    .i8
    lda #.bankbyte(NETWORK_BANK)
    sta NamePointer + 2
    ldy #0
    lda (NamePointer),y
    tax
    and #%00001111
    beq LeaveNames
    sta ReplyNames
    txa
    and #%11110000
    cmp #NAMES_REPLY
    beq TakeReply
    cmp #NAMES_LOOKUP
    bne LeaveNames
    jsr AnswerLookup

    ;; Drops the packet.
    LeaveNames:
    rep #%00110000
    .a16
    .i16
    jsr DropRest
    ldy #NamePointer
    lda #6
    jsr PullZeroBytes
    rtl

    ;; Looks whether the reply is to the last lookup.
    TakeReply:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    lda LookupList + 1
    sta CallList + 1
    sep #%00110000
    .a8
    .i8
    beq LeaveNames

    ; The number says which lookup the reply is for.
    lda LookupPacket + 1
    ldy #1
    cmp (NamePointer),y
    bne LeaveNames
    lda LookupList
    sta CallList
    ldy #ListCall
    lda [CallList],y
    cmp #CALL_LOOK_UP_NAME
    beq TakeNames
    bcs Confirm

    ; Somebody has the name that a program registers.
    rep #%00110000
    .a16
    .i16
    lda #ERROR_NAME_EXISTS
    bra EndIt

    ;; Takes the socket that has the name.
    Confirm:
    .a8
    .i8
    ldy #2 + 3
    lda (NamePointer),y
    ldy #ConfirmSocket
    sta [CallList],y
    dey
    cmp [CallList],y
    rep #%00110000
    .a16
    .i16
    bne OtherSocket
    lda #0
    bra EndIt

    ;; It is another socket.
    OtherSocket:
    lda #ERROR_OTHER_SOCKET

    ;; Ends the lookup with the result in A.
    EndIt:
    pha
    jsl l:FIRMWARE_BANK + ReceiveNames::LeaveNames
    pla
    jmp TimeLookup::EndLookup

    ;; Adds the names to the program's buffer.
    TakeNames:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    clc
    lda NamePointer
    adc #2
    sta NamePointer
    sep #%00110000

    ;; Goes on with the reply's next name.
    NextName:
    .a8
    .i8
    dec ReplyNames
    bmi LeaveNames
    rep #%00110000
    .a16
    .i16
    ldy #LookupBuffer
    lda [CallList],y
    sta ResultPointer
    sep #%00110000
    .a8
    .i8
    ldy #LookupBuffer + 2
    lda [CallList],y
    sta ResultPointer + 2
    ldy #LookupFound
    lda [CallList],y
    tax
    inx
    stx KeptNames

    ;; Goes on with the buffer's next name.
    NextKept:
    dec KeptNames
    beq AddIt
    ldy #4

    ;; Compares the socket's address.
    CompareAddress:
    lda [ResultPointer],y
    cmp (NamePointer),y
    bne Differs
    dey
    bpl CompareAddress
    jsr FindTupleEnd

    ;; Goes past the name.
    SkipName:
    clc
    adc NamePointer
    sta NamePointer
    bcc NextName
    inc NamePointer + 1
    bra NextName

    ;; Finds the end of the name in the buffer.
    Differs:
    ldy #5
    ldx #3

    ;; Goes past a string.
    SkipString:
    sec
    tya
    adc [ResultPointer],y
    tay
    dex
    bne SkipString
    clc
    adc ResultPointer
    sta ResultPointer
    bcc NextKept
    inc ResultPointer + 1
.if ROM_VERSION = 3
    bne NextKept
    inc ResultPointer + 2
.endif
    bra NextKept

    ;; Adds the name when there is room.
    AddIt:
    ; Nobody had the address yet.
    jsr FindTupleEnd
    tax
    rep #%00100000
    .a16
    and #$00FF
    clc
    adc ResultPointer
    sec
    ldy #LookupBuffer
    sbc [CallList],y
    ldy #LookupBufferLength
    cmp [CallList],y
    sep #%00110000
    .a8
    beq CopyName
    bcs BufferFull

    ;; Copies it.
    CopyName:
    txy

    ;; Copies a byte.
    CopyNext:
    dey
    bmi CountName
    lda (NamePointer),y
    sta [ResultPointer],y
    bra CopyNext

    ;; Counts it.
    CountName:
    ldy #LookupFound
    clc
    lda [CallList],y
    adc #1
    sta [CallList],y
    dey
    cmp [CallList],y
    beq Enough
    txa
    bra SkipName

    ;; The buffer has the most names that the program wants.
    Enough:
    rep #%00110000
    .a16
    .i16
    lda #0
    jmp EndIt

    ;; The name does not fit.
    BufferFull:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    lda #ERROR_NAMES_BUFFER_FULL
    jmp EndIt
.endproc

;; Finds the end of a name in a packet, from the address before it.
;; In: NamePointer = the name's address, 5 bytes
;; Entry:
;;   FindNameEnd = finds the end of the name at <NamePointer> + Y
;;   SkipStrings = skips the count of strings that X has
;; Out: A = the offset of what follows
.proc FindTupleEnd
    .a8
    .i8
    ldy #5

    ;; Goes past three strings.
    FindNameEnd:
    ldx #3

    ;; Goes past a string.
    SkipStrings:
    sec
    tya
    adc [NamePointer],y
    tay
    dex
    bne SkipStrings
    rts
.endproc
.a16
.i16

;; Puts a name in <OwnNames>, with a number that no other name of the same socket has.
;; In: CallList = the list of <RegisterName>
;; Out: A = in ROM 03 0 or the error
.proc AddName
    jsr HoldNetworkWork
    sep #%00110000
    .a8
    .i8
    ldy #NameOwnSocket
    lda [CallList],y
    sta NameSocket
    stz NameNumber
    rep #%00100000

    ;; Tries the next number, from the first name on.
    NextNumber:
    .a16
    ldx NameNumber
    inx
    stx NameNumber
    lda OwnNames
    sta NameEntry
    lda OwnNames + 2
    sta NameEntry + 2

    ;; Looks at an entry.
    CheckEntry:
    lda NameEntry + 1
    beq SetEntry
    ldy #OwnNameSocket
    lda [NameEntry],y
    tax
    cpx NameSocket
    bne NextEntryOfNames
    ldx NameNumber

    ; The number is in use when both are the same: tries the next.
.if ROM_VERSION = 3
    bne CheckSocketOfEntry
    lda #ERROR_TOO_MANY_NAMES
    brl ReleaseWork

    ;; Looks at the socket.
    CheckSocketOfEntry:
.else
    beq CheckEntry
.endif
    cmp NameSocket
    beq NextNumber

    ;; Goes on with the next entry.
    NextEntryOfNames:
    ldy #2
    lda [NameEntry],y
    pha
    lda [NameEntry]
    sta NameEntry
    pla
    sta NameEntry + 2
    bra CheckEntry

    ;; The number is free: sets the entry and puts it first.
    SetEntry:
    ldy #NameAddress + 2
    lda [CallList],y
    sta NameEntry + 2
    ldy #NameAddress
    lda [CallList],y
    sta NameEntry
    lda OwnNames
    sta [NameEntry]
    lda OwnNames + 2
    ldy #2
    sta [NameEntry],y
    lda NameEntry
    sta OwnNames
    lda NameEntry + 2
    sta OwnNames + 2
    lda ThisNetwork
    ldy #OwnNameNetwork
    sta [NameEntry],y
    lda NameSocket
    ldy #OwnNameSocket
    sta [NameEntry],y
    sep #%00110000
    .a8
    lda ThisNode
    ldy #OwnNameNode
    sta [NameEntry],y
    rep #%00110000
    .a16
    .i16
.if ROM_VERSION = 3
    lda #0

    ;; Returns with A.
    ReleaseWork:
    rep #%00110000
.endif
    jsr ReleaseNetworkWork
    rts
.endproc

;; Finds a name in <OwnNames>. Small letters are to be the same as capitals, but ROM 00 compares them with the wrong
;; bytes.
;; In: NamePointer = the name
;; Out: NameEntry = its entry, zero = set when there is none
.proc FindOwnName
    sep #%00110000
    .a8
    .i8
    ldy #0
    jsr FindTupleEnd::FindNameEnd
    sta NameLength
    rep #%00110000
    .a16
    .i16
    lda OwnNames
    sta NameEntry
    lda OwnNames + 2
    sta NameEntry + 2

    ;; Looks at an entry.
    NextOwnName:
    lda NameEntry + 1
    beq NoneLeft
    clc
    lda NameEntry
    adc #OwnNameText
    sta NameEntry
.if ROM_VERSION = 3
    lda NameEntry + 2
    adc #0
    sta NameEntry + 2
.endif
    sep #%00110000
    .a8
    .i8

    ; The whole name with its lengths, from the end.
    ldy NameLength
    dey

    ;; Compares from the last letter down.
    CompareLetter:
    lda [NameEntry],y
.if ROM_VERSION = 0
    ; A mistake here and below: this compares with bytes of page zero, not with the letters.
    cmp 'a'
    bcc KeepLetter
    cmp 'z' + 1
.else
    cmp #'a'
    bcc KeepLetter
    cmp #'z' + 1
.endif
    bcs KeepLetter
    and #CAPITAL_LETTER

    ;; Keeps the entry's letter.
    KeepLetter:
    sta FoldedLetter
    lda [NamePointer],y
.if ROM_VERSION = 0
    cmp 'a'
    bcc CheckLetter
    cmp 'z' + 1
.else
    cmp #'a'
    bcc CheckLetter
    cmp #'z' + 1
.endif
    bcs CheckLetter
    and #CAPITAL_LETTER

    ;; Compares it with the name's.
    CheckLetter:
    cmp FoldedLetter
    bne Differs
    dey
    bpl CompareLetter
    rep #%00110000
    .a16
    .i16
    sec
    lda NameEntry
    sbc #OwnNameText
    sta NameEntry
.if ROM_VERSION = 3
    lda NameEntry + 2
    sbc #0
    sta NameEntry + 2
.endif
    lda #1
    rts

    ;; Goes on with the next entry.
    Differs:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    sec
    lda NameEntry
    sbc #OwnNameText
    sta NameEntry
.if ROM_VERSION = 3
    lda NameEntry + 2
    sbc #0
    sta NameEntry + 2
.endif
    ldy #2
    lda [NameEntry],y
    tax
    lda [NameEntry]
    sta NameEntry
    stx NameEntry + 2
    bra NextOwnName

    ;; No name matches.
    NoneLeft:
    rts
.endproc

;; RemoveName, call $0F: takes a name of this node away.
;; In: CallList = the list
;; Out: A = 16 bits wide
.proc RemoveName
    jsr HoldNetworkWork
    ldy #RemoveAddress
    lda [CallList],y
    sta NamePointer
    ldy #RemoveAddress + 2
    lda [CallList],y
    sta NamePointer + 2
.if ROM_VERSION = 3
    jsr CheckName
    rep #%00110000
    bcc FindName
    lda #ERROR_BAD_NAME
    jmp Finish

    ;; Looks for it.
    FindName:
.endif
    jsr FindOwnName
    beq NotFound
    lda OwnNames
    sta NamePointer
    cmp NameEntry
    php
    lda OwnNames + 2
    sta NamePointer + 2
    plp
    bne FindBefore
    cmp NameEntry + 2
    beq UnlinkFirst

    ;; Finds the entry before it.
    FindBefore:
    lda [NamePointer]
    tax
    ldy #2
    lda [NamePointer],y
    cmp NameEntry + 2
    bne GoToNext
    cpx NameEntry
    beq Unlink

    ;; Goes on with the next entry.
    GoToNext:
    stx NamePointer
    sta NamePointer + 2
    bra FindBefore

    ;; Takes the entry out.
    Unlink:
    lda [NameEntry]
    sta [NamePointer]
    lda [NameEntry],y
    sta [NamePointer],y
    bra Good

    ;; Takes the first entry out.
    UnlinkFirst:
    ldy #2
    lda [NameEntry],y
    sta OwnNames + 2
    lda [NameEntry]
    sta OwnNames

    ;; No error.
    Good:
    lda #0
    bra Finish

    ;; There is no such name.
    NotFound:
    lda #ERROR_NO_NAME

    ;; Ends the call.
    Finish:
    ldy #ListResult
    sta [CallList],y
    jsr ReleaseNetworkWork
    rtl
.endproc

;; Answers another node's lookup with the names of this node that match.
;; In: NamePointer = the packet
;; Out: A = 8 bits wide, X = 8 bits wide
.proc AnswerLookup
    .a8
    .i8
    ldy #1
    lda (NamePointer),y
    sta ReplyPacket + 1
    ldy #4
    lda (NamePointer),y
    cmp ThisNode
    rep #%00100000
    .a16
    bne StartReply
    ldy #2
    lda (NamePointer),y
    beq Ignore
    cmp ThisNetwork
    bne StartReply

    ;; The lookup is this node's own.
    Ignore:
    sep #%00110000
    .a8
    rts

    ;; Starts a reply, and goes through the names.
    StartReply:
    .a16
    jsr EmptyReply
    lda OwnNames
    sta NameEntry
    lda OwnNames + 2
    sta NameEntry + 2

    ;; Compares the object and the type with an entry's.
    CheckName:
    lda NameEntry + 1
    beq SendLast
    ldy #2 + 5
    sty LookupOffset
    ldy #OwnNameText
    sty EntryOffset
    jsr MatchString
    bne NextOwnName

    ; The zone is not compared.
    jsr MatchString
    beq AddName

    ;; Goes on with the next entry.
    NextOwnName:
    ldy #2
    lda [NameEntry],y
    pha
    lda [NameEntry]
    sta NameEntry
    pla
    sta NameEntry + 2
    bra CheckName

    ;; Adds the entry's address, number and name to the reply.
    AddName:
    lda ThisNetwork
    ldy #OwnNameNetwork
    sta [NameEntry],y
    sep #%00110000
    .a8
    sec
    ldy EntryOffset
    tya
    adc [NameEntry],y
    sec
    sbc #OwnNameNetwork
    rep #%00100000
    .a16
    and #$00FF
    ldx ReplyOffset
    sta ReplyBuffers,x
    inx
    inx
    clc
    lda NameEntry
    adc #OwnNameNetwork
    sta ReplyBuffers,x
    inx
    inx
    lda NameEntry + 2
.if ROM_VERSION = 3
    adc #0
.endif
    sta ReplyBuffers,x
    inx
    inx
    stx ReplyOffset
    ldy ReplyPacket
    iny
    sty ReplyPacket
    cpy #REPLY_NAMES
    bne NextOwnName

    ; A full reply goes out at once.
    rep #%00110000
    .i16
    ldx #NameEntry
    lda #7
    jsr PushZeroBytes
    sep #%00010000
    .i8
    jsr SendNames
    rep #%00110000
    .i16
    ldy #NameEntry
    lda #7
    jsr PullZeroBytes
    sep #%00010000
    .i8
    bra NextOwnName

    ;; Sends the names that are left.
    SendLast:
    ldx ReplyPacket
    beq Return
    jsr SendNames

    ;; Returns.
    Return:
    sep #%00110000
    .a8
    rts
.endproc
.a16
.i16

;; Sends the names that <AnswerLookup> found to the address in the lookup.
;; In: NamePointer = the packet, ReplyOffset = the end of the reply's buffers
;; Out: A = 16 bits wide, X = 8 bits wide
.proc SendNames
    .i8
    lda #BUFFERS_END
    ldx ReplyOffset
    sta ReplyBuffers,x
    ldy #2
    lda (NamePointer),y
    sta NameDatagram + DatagramNetwork
    ldy #4
    lda (NamePointer),y
    sta NameDatagram + DatagramNode
    sep #%00110000
    .a8
    stz NameDatagram + DatagramWantsSum

    ; The sending socket and the kind stay as <SendLookup> left them, or 0 before the first lookup.
    lda ReplyPacket
    ora #NAMES_REPLY
    sta ReplyPacket
    rep #%00110000
    .a16
    .i16
    lda #ReplyBuffers
    sta NameDatagram + DatagramBuffers
    lda #.bankbyte(NETWORK_BANK)
    sta NameDatagram + DatagramBuffers + 2
    ldx #NameDatagram
    ldy #.bankbyte(NETWORK_BANK)
    jsr SendDatagramOfList
    sep #%00010000
    .i8
    jsr EmptyReply
    rts
.endproc
.i16

;; Starts a new reply, without names.
.proc EmptyReply
    .i8
    ldx #12
    stx ReplyOffset
    ldx #0
    stx ReplyPacket
    rts
.endproc
.i16

;; Compares a string of a lookup with one of an own name, and goes to the next strings. "=" matches any.
;; In: LookupOffset = the string in the packet, EntryOffset = the one in the entry
;; Out: zero = set when they match, A = 16 bits wide, X = 8 bits wide
.proc MatchString
    .i8
    ldy LookupOffset
    lda (NamePointer),y
    cmp #ANY_STRING
    beq MatchAny
    sep #%00110000
    .a8
    tax

    ;; Compares a letter, or the length.
    CompareLetter:
    ldy LookupOffset
    inc LookupOffset
    lda (NamePointer),y
.if ROM_VERSION = 0
    ; A mistake here and below, as in <FindOwnName>: these are bytes of page zero, not the letters.
    cmp 'a'
    bcc KeepLetter
    cmp 'z' + 1
.else
    cmp #'a'
    bcc KeepLetter
    cmp #'z' + 1
.endif
    bcs KeepLetter
    and #CAPITAL_LETTER

    ;; Keeps the lookup's letter.
    KeepLetter:
    sta FoldedLetter
    ldy EntryOffset
    inc EntryOffset
    lda [NameEntry],y
.if ROM_VERSION = 0
    cmp 'a'
    bcc CheckLetter
    cmp 'z' + 1
.else
    cmp #'a'
    bcc CheckLetter
    cmp #'z' + 1
.endif
    bcs CheckLetter
    and #CAPITAL_LETTER

    ;; Compares it with the entry's.
    CheckLetter:
    cmp FoldedLetter
    bne Finish
    dex
    bpl CompareLetter

    ; Sets zero alone: the strings match.
    sep #%00000010

    ;; Returns the comparison.
    Finish:
    rep #%00100000
    .a16
    rts

    ;; Goes past both strings.
    MatchAny:
    iny
    iny
    sty LookupOffset
    ldy EntryOffset
    sep #%00110000
    .a8
    lda [NameEntry],y
    sec
    adc EntryOffset
    sta EntryOffset

    ; Sets zero alone.
    sep #%00000010
    rep #%00100000
    .a16
    rts
.endproc
.i16
