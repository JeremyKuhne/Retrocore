; retrocore: style=strict
;; The calls of the link, and its start ($2A29-$2E5F).

;; Ends a call of the link: makes a result of the error's low byte, and sets it. Far: a jsl calls it.
;; The stack has the caller's flags.
;; In: A = 0 or the error's low byte
;; Entry:
;;   SetLinkResult = A is the result, and the flags are on the stack
;;   SetResult = A is the result, 16 bits wide
.proc EndLinkCall
    .a8
    plp
    .a16
    and #$00FF
    beq SetResult

    ;; Makes the error one of the link's.
    LinkError:
    ora #LINK_ERRORS
    bra SetResult

    ;; Sets a whole result.
    SetLinkResult:
    plp

    ;; Sets it, with 16-bit registers.
    SetResult:
    ldy #ListResult
    sta [CallList],y
    rtl
.endproc

;; LAPWrite, call 7: sends a packet to a node of the network's own cable.
;; In: CallList = the list
;; Out: A = 16 bits wide
.proc WriteLink
    jsr HoldNetworkWork
    php
    ldy #LinkBuffers
    lda [CallList],y
    sta SendBuffers
    iny
    iny
    lda [CallList],y
    sta SendBuffers + 2
    sep #%00100000
    .a8
    ldy #LinkNode
    lda [CallList],y
    sta PacketTo
    ldy #LinkKind
    lda [CallList],y
.if ROM_VERSION = 3
    beq BadKind
    bmi BadKind
.endif
    sta PacketKind
    jsr SendPacket
    jsr ReleaseNetworkWork
.if ROM_VERSION = 3

    ;; Ends the call.
    EndIt:
    jmp EndLinkCall

    ;; The kind is 0 or one of the link's own.
    BadKind:
    ; A bug of Apple's: the network's work stays held.
    lda #LINK_BAD_KIND
    bra EndIt
.else
    jmp EndLinkCall
.endif
.endproc
.a16

;; GetInfo, call 2: tells about the network and the firmware.
;; In: CallList = the list
;; Out: A = 16 bits wide
.proc GetNetworkInfo
    php
    ldy #InfoReturn
.if ROM_VERSION = 3
    ; The page of the slot that has the network.
    lda l:NetworkCallRoutine + 1
    and #$FF00
    ora #SLOT_EMPTY_ROUTINE
.else
    lda #NetworkEmptyRoutine
.endif
    sta [CallList],y
    lda #0
    iny
    iny
    sta [CallList],y
    iny
    iny
    lda ThisNetwork
    sta [CallList],y
    iny
    iny
    lda BridgeNode
    sta [CallList],y
    iny
.if ROM_VERSION = 3
    lda #0
    sta [CallList],y
    iny
    lda #FIRMWARE_VERSION
    sta [CallList],y
    lda PacketFrom
    and #$00FF
    iny
    iny
    sep #%00100000
    sta [CallList],y
    rep #%00100000
.else
    lda #FIRMWARE_VERSION << 8
    sta [CallList],y
.endif
    lda #0
    jmp EndLinkCall
.endproc

;; Starts the link with carry clear, when call 1's list asks for it, and gives the list the node's number. With carry
;; set it does the same without a list: it sets up the serial port, takes a number that no other node has, and turns the
;; interrupts on.
;; In: A = the number to try first, 0 for the last one, in ROM 03 without the bit
;;   <FIRST_SERVER_NODE>, or $FF for one from <FIRST_SERVER_NODE> up: any in ROM 00 and ROM 01, and in ROM 03 the last
;;   one with that bit
;; Entry:
;;   StartPort = the part for carry set
;; Out: A = the node's number, 0 when slot 7 has a card (in ROM 03, when no port has the network), or $FF when no number
;;   was free. With carry clear it is call 1's result
.proc StartLink
    php
    sep #%00100000
    .a8
    rep #%00010000
    bcs StartPort
    ldy #StartNew
    lda [CallList],y
    bpl Good
    ldy #StartNode
    phy
    lda [CallList],y
    sec
    jsr StartLink
    ora #0
    bne SetNode
    lda #LINK_NO_NODE
    ply
    bra Finish

    ;; Tells the list the number.
    SetNode:
    ply
    sta [CallList],y

    ;; No error.
    Good:
    lda #0

    ;; Ends the call.
    Finish:
    jmp EndLinkCall

    ;; Starts the port, if the network has one.
    StartPort:
    pha
.if ROM_VERSION != 3
    lda a:SettingSlots + 7
    beq ChoosePort
    pla
    lda #0
    plp
    rts
.endif

    ;; Chooses the modem port, and goes on to the printer port if that is the network's.
    ChoosePort:
    ldx #SccCommandB
    ldy #MouseDeltaY
    lda #PORT_B_INTERRUPT
    pha
    lda #SCC_RESET_B | SCC_MASTER_ON
    pha
.if ROM_VERSION = 3
    lda l:LinkPort
    cmp #2
    beq SetPort
    cmp #1
    beq SetPrinterPort

    ; The network has no port.
    pla
    pla
    pla
    lda #0
    plp
    rts

    ;; Sets the printer port.
    SetPrinterPort:
.else

    ; Slot 1's setting is 0 for the built-in port, and then the network has the modem port.
    lda a:SettingSlots + 1
    beq SetPort
.endif
    inx
    dey
    lda #PORT_A_INTERRUPT
    sta 2,s
    lda #SCC_RESET_A | SCC_MASTER_ON
    sta 1,s

    ;; Keeps the port's registers, and resets it.
    SetPort:
    stx PortRegister
    sty LineWatch
    stx PortCommand
    inx
    inx
    stx PortData
    php
    sei

    ; A write of 0 makes the next one a register's number.
    lda #0
    sta (PortCommand)
    lda #SCC_MASTER
    sta (PortCommand)
    lda 2,s
    sta (PortCommand)
    plp
    pla
    php

    ; Clears the memory of the link to <ProtocolKinds>, and fills the three tables with $FF.
    rep #%00100000
    .a16
    stz CollisionHistory
    ldx #CollisionHistory
    txy
    iny
    lda #14
    mvn .bankbyte(NETWORK_BANK), .bankbyte(NETWORK_BANK)
    dec ProtocolKinds
    lda #46
    mvn .bankbyte(NETWORK_BANK), .bankbyte(NETWORK_BANK)
    sep #%00110100
    .a8
    .i8
    ldx #0
    ldy #LINK_REGISTERS_SIZE

    ;; Writes a byte of <LinkRegisters>.
    WriteNext:
    lda l:FIRMWARE_BANK + LinkRegisters,x
    sta (PortCommand)
    inx
    dey
    bne WriteNext
    plp
    .i16
    jsr StartReceiver
    ldx #.loword(PACKET_MEMORY + PACKET_ROOM)
    stx BufferEnd
    lda #.bankbyte(PACKET_MEMORY - $10000)
    sta BufferEnd + 2
    ldx #.loword(PACKET_MEMORY)
    stx NewPacket
    stx FirstPacket
    rep #%00100000
    .a16
    stz a:PacketNext,x
    ldx #-PACKET_DATA_ROOM & $FFFF
    stx BufferRoom

    ; The arguments of three calls: SetVector for both interrupts, and IntSource. After the last comes a 0.
    phk
    phk
    pla
    and #$00FF
    pea 0
    pea INTERRUPT_QUARTER_SECOND_ON
    pea TOOL_SET_INTERRUPT_SOURCE
    pea VECTOR_NETWORK
    pha
    pea HandleLinkInterrupt
    ldx #TOOL_SET_VECTOR
    phx
    pea VECTOR_QUARTER_SECOND
    pha
    pea HandleQuarterSecond

    ;; Makes the three calls whose arguments are on the stack.
    CallNext:
    jsl ToolDispatcher
    plx
    bne CallNext
    sep #%00100000
    .a8
    pla
    sta a:NetworkInterrupts
    pla
.if ROM_VERSION = 3
    beq ReadSetting
    cmp #$FF
    bne NumberIsSet

    ;; Zero or $FF: takes the number that the machine had last.
    ReadSetting:
    pha
.else
    bne ChooseNode
.endif

    ; Reads the number that the machine had last.
    rep #%00110000
    .a16
    pea 0
    pea SETTING_NODE
    ldx #TOOL_READ_SETTING
    jsl ToolDispatcher
    pla
.if ROM_VERSION = 3
    sep #%00110000
    .a8

    ; $FF asks for a server's number.
    plx
    bmi SetServer
    and #~FIRST_SERVER_NODE & $FF
    bra NumberIsSet

    ;; Makes it a server's.
    SetServer:
    ora #FIRST_SERVER_NODE

    ;; A is the number to try, or 0 or $FF for none of its own.
    NumberIsSet:
    rep #%00010000
.else
    sep #%00100000
    .a8
    inc a
    beq ChooseNode
    dec a
.endif

    ;; Chooses the first number to try.
    ChooseNode:
    ; The numbers below $80 are for users, and those from $80 on for servers.
    stz NodeNumber
    ldx #127
    inc a
    bne CheckRandom
    jsr NextRandomNumber
    lda RandomNumber + 1
    ora #FIRST_SERVER_NODE
    cmp #$FF
    bne TryNext
    dec a
    bra TryNext

    ;; A number of 0 means one for a user's node.
    CheckRandom:
    dec a
    bne TryNext
    jsr NextRandomNumber
    lda RandomNumber + 1
    and #~FIRST_SERVER_NODE & $FF
    bne TryNext
    inc a

    ;; Asks whether a node has the number.
    TryNext:
    phx
    pha
    jsr TryNode
    pla
    plx
    bcs Taken
    sta NodeNumber

    ; Keeps the number for the next start.
    rep #%00110000
    .a16
    pha
    pha
    pea SETTING_NODE
    ldx #TOOL_WRITE_SETTING
    jsl ToolDispatcher
    pla
    plp
    .a8
    rts

    ;; Goes on with the next number.
    Taken:
    inc a
    cmp #$FF
    bne CheckTop
    lda #FIRST_SERVER_NODE
    bra CountDown

    ;; After the last number for users comes the first.
    CheckTop:
    cmp #FIRST_SERVER_NODE
    bne CountDown
    lda #1

    ;; Counts the numbers that were tried.
    CountDown:
    dex
    bne TryNext
    lda #$FF
    plp
    rts
.endproc
.a16

;; What <StartLink> writes to the serial chip: numbers of registers with their values, and two commands.
LinkRegisters:
    ; No interrupts yet.
    .byte SCC_INTERRUPTS, 0
    .byte 15, 0
    ; Frames with flags, at the clock's own speed.
    .byte 4, %00100000
    .byte SCC_RECEIVE, SCC_RECEIVE_OFF
    ; The sender on, for the commands that clear its state.
    .byte SCC_TRANSMIT, SCC_LINK_QUIET | %00001000
    .byte SCC_CLEAR_UNDERRUN, SCC_START_SEND_CHECK
    .byte SCC_TRANSMIT, SCC_LINK_QUIET
    ; The flag.
    .byte 7, %01111110
    ; FM0, with check bytes that start as ones.
    .byte 10, %11100000
    ; The receiver's clock from the line, and the sender's from the baud rate generator.
    .byte 11, %11110010
    ; The generator's count: 3.6864 MHz over 2 times 8 is 230,400 a second.
    .byte 12, 6
    .byte 13, 0
    ; The clock from the line: for FM, and then a search for it.
    .byte 14, %11000001
    .byte 14, %00100001
    ; An interrupt for a packet's first byte.
    .byte SCC_INTERRUPTS, %00001000
    .assert * = LinkRegisters + LINK_REGISTERS_SIZE, "The table has LINK_REGISTERS_SIZE bytes."

.if ROM_VERSION = 3
;; Empties the queue of the packets, and clears the memory of <EnterNetworkStack>.
;; The data bank is $E1. The widths of the registers stay as they were.
.proc EmptyPacketQueue
    php
    rep #%00010000
    sep #%00100000
    .a8
    ldx #.loword(PACKET_MEMORY + PACKET_ROOM)
    stx BufferEnd
    lda #.bankbyte(PACKET_MEMORY - $10000)
    sta BufferEnd + 2
    ldx #.loword(PACKET_MEMORY)
    stx NewPacket
    stx FirstPacket
    rep #%00100000
    .a16
    stz a:PacketNext,x
    ldx #-PACKET_DATA_ROOM & $FFFF
    stx BufferRoom
    stz StackDepth
    ldx #StackDepth
    txy
    iny
    lda #STACK_MEMORY_SIZE - 2
    mvn .bankbyte(NETWORK_BANK), .bankbyte(NETWORK_BANK)
    plp
    rts
.endproc

.endif
;; Asks the network whether a node has a number, with 20 calls of <SendPacket>, or 120 for a server's, each with
;; <LINK_TRIES> tries.
;; In: A = the number
;; Out: carry = set when one has it
.proc TryNode
    .a8
    ldx #120
    ora #0
    bmi Ask
    ldx #20

    ;; Sends the question.
    Ask:
    sta PacketTo
    sta PacketFrom
    php
    pha
    sei
    lda #SCC_ADDRESS
    sta (PortCommand)
    pla
    sta (PortCommand)
    plp
    lda #LINK_ENQUIRY
    sta PacketKind
    stz NodeSeen

    ;; Sends it once more.
    AskAgain:
    phx
    jsr SendPacket
    plx
    lda NodeSeen
    beq NoAnswer
    sec
    rts

    ;; Nobody answered.
    NoAnswer:
    dex
    bne AskAgain
    clc
    rts
.endproc
.a16

;; Makes the next of the random numbers.
;; Out: RandomNumber = the number
;; Keeps: X, Y
.proc NextRandomNumber
    .a8
    php
    rep #%00100000
    .a16
    lda RandomNumber - 1
    and #$FF00
    pha
    asl a
    clc
    adc 1,s
    clc
    adc RandomNumber
    sta 1,s
    lda RandomNumber
    asl a
    asl a
    clc
    adc 1,s
    inc a
    sta RandomNumber
    pla
    plp
    .a8
    rts
.endproc
.a16

;; ReadBuffer, call 8: copies the next bytes of the packet that a protocol's routine was called for. With carry set it
;; takes the registers, and with carry clear the call's list.
;; In: A = the count of bytes with <READ_AND_DROP>, X = the address, Y = its bank
;; Entry:
;;   ReadPacketBytes = the part for carry set
;; Out: A = 0 or the error's low byte (with carry set), X = the count of bytes that were there; without a packet X is
;; the count asked for
.proc ReadPacketBuffer
    php
    bcs ReadPacketBytes
    ldy #ReadBufferAddress
    lda [CallList],y
    tax
    iny
    iny
    lda [CallList],y
    pha
    ldy #ReadLength
    lda [CallList],y
    pha
    ldy #ReadDrop
    lda [CallList],y
    and #$00FF
    beq SetCount
    lda #READ_AND_DROP

    ;; Makes the count and the drop one number.
    SetCount:
    ora 1,s
    ply
    ply
    sec
    jsr ReadPacketBuffer
    pha
    txa
    ldy #ReadCount
    sta [CallList],y
    pla
    jmp EndLinkCall

    ;; The part for the registers.
    ReadPacketBytes:
    jsr HoldNetworkWork
    rep #%00110000
    pha
    lda ReadPlace
    bne HavePacket
    lda #LINK_NO_PACKET
    plx
    plp
    jmp ReleaseNetworkWork

    ;; Takes the bytes that are left, when they are fewer.
    HavePacket:
    pla
    pea 0
    pha
    and #~READ_AND_DROP & $FFFF
    pha
    lda BytesLeft
    cmp 1,s
    bcs CheckRest
    sta 1,s
    lda #LINK_END_OF_PACKET
    sta 5,s
    bra CopyBytes

    ;; Looks whether a drop loses bytes.
    CheckRest:
    beq CopyBytes
    lda 3,s
    bpl CopyBytes
    lda #LINK_DATA_LOST
    sta 5,s

    ;; Copies the bytes with code in page zero, whose banks are those that it needs.
    CopyBytes:
.if ROM_VERSION = 3
    txa
    clc
    adc 1,s
    bcc CopyInBank

    ; The buffer goes past the end of its bank, where mvn would go back to its start: copies words from the end.
    lda 1,s
    beq Copied
    stx CopyPointer
    sty CopyPointer + 2
    tay
    clc
    phy
    lda ReadPlace
    adc 1,s
    plx
    tax
    tya
    lsr a
    bcc NextWord

    ; An odd count: one byte first.
    dey
    dex
    sep #%00100000
    lda a:0,x
    sta [CopyPointer],y
    rep #%00100000

    ;; Copies a word.
    NextWord:
    dey
    dey
    bmi Copied
    dex
    dex
    lda a:0,x
    sta [CopyPointer],y
    bra NextWord

    ;; The buffer is in one bank.
    CopyInBank:
.endif
    lda #MVN_OPCODE

    ; mvn from the packet to the program's bank, and rtl.
    sta CopyCode
    sty CopyCode + 1
    lda #RTL_OPCODE << 8 | .bankbyte(NETWORK_BANK)
    sta CopyCode + 2
    txy
    ldx ReadPlace
    lda 1,s
    beq Copied
    dec a
    phb
    jsl l:CopyCode
    plb

    ;; Counts the bytes.
    Copied:
    lda BytesLeft
    sec
    sbc 1,s
    sta BytesLeft
    lda ReadPlace
    clc
    adc 1,s
    sta ReadPlace
    plx
    pla
    bpl Finish
    stz ReadPlace
    phx
    sep #%00100000
    .a8
    jsr DropPacket
    rep #%00100000
    .a16
    plx

    ;; Returns the error.
    Finish:
    pla
    plp
    jmp ReleaseNetworkWork
.endproc

;; GetGlobal, call 3: copies the first 16 bytes of the packet and its length, and leaves the packet as it was. In ROM 00
;; and ROM 01 it does not return: it pulls its flags twice, and the second time takes a byte of the return address. ROM
;; 03 copies <PacketHeader>, with the length after it.
;; In: CallList = the list
.proc GetPacketHeaders
    php
.if ROM_VERSION = 3
    lda ReadPlace
    bne HavePacket
    lda #LINK_ERRORS | LINK_NO_PACKET
    jmp EndLinkCall::SetLinkResult

    ;; There is a packet.
    HavePacket:
.endif
    ldy #HeadersAddress
    lda [CallList],y
    tax
    iny
    iny
    lda [CallList],y
    tay
    jsr HoldNetworkWork
.if ROM_VERSION = 3
    stx HeadersPointer
    sty HeadersPointer + 2
    ldx FirstPacket
.else
    lda ReadPlace
    pha
    lda BytesLeft
    pha
    phx
    lda FirstPacket
    tax
    clc

    ; Reads from the link's header on, whose 3 bytes the length leaves out.
    adc #PacketLinkHeader
    sta ReadPlace
.endif
    lda a:PacketLength,x
    adc #3
.if ROM_VERSION = 3
    ldy #16
    sta [HeadersPointer],y

    ;; Copies a word of <PacketHeader>.
    NextWord:
    dey
    dey
    bmi AllCopied
    lda PacketHeader,y
    sta [HeadersPointer],y
    bra NextWord

    ;; No error.
    AllCopied:
    lda #0
.else
    sta BytesLeft
    phy
    ldy #HeadersLength
    sta [CallList],y
    ply
    plx

    ; A packet that is shorter than 16 bytes is no error.
    lda #16
    sec
    jsr ReadPacketBuffer
    cmp #LINK_END_OF_PACKET
    bne SetError
    lda #0

    ;; A short packet is no error. Another error gets $01 as its high byte, and not the link's.
    SetError:
    ora #0
    beq Restore
    ora #$0100

    ;; Puts the place in the packet back.
    Restore:
    ply
    sty BytesLeft
    ply
    sty ReadPlace
    plp

    ; A bug of Apple's: the flags are off the stack, and <EndLinkCall::SetLinkResult> pulls them again.
.endif
    jsr ReleaseNetworkWork
    jmp EndLinkCall::SetLinkResult
.endproc

;; AttachProt, call 9: gives a kind of packet a routine. With carry set it takes the registers, and with carry clear the
;; call's list.
;; In: A = the kind or <ANY_PROTOCOL>, X = the routine's address, Y = its bank
;; Entry:
;;   AttachRoutine = the part for carry set
;; Out: A = 0 or the error in its low byte alone (with carry set)
.proc AttachProtocol
    php
    bcs AttachRoutine
    ldy #ProtocolRoutine
    lda [CallList],y
    tax
    iny
    iny
    lda [CallList],y
    pha
    ldy #ProtocolKind
    lda [CallList],y
    ply
    sec
    jsr AttachProtocol
    jmp EndLinkCall

    ;; The part for the registers.
    AttachRoutine:
    sep #%00100000
    .a8
    phx
    phy
    jsr HoldNetworkWork
    cmp #ANY_PROTOCOL
    bne FindPlace
    ldx AnyRoutine
    bne InUse
    ldx AnyRoutineBank
    bne InUse
    ply
    sty AnyRoutineBank
    plx
    stx AnyRoutine
    bra Good

    ;; Finds a place for the kind.
    FindPlace:
    jsr FindProtocol
    bcs InUse
    ldx FreeProtocol
    bpl CheckKind
    lda #LINK_TOO_MANY_KINDS
    bra Fail

    ;; The kinds go from 1 to 127.
    CheckKind:
    ; The sign and the zero of the kind.
    ora #0
    beq BadKind
    bpl SetPlace

    ;; It is not a kind.
    BadKind:
    lda #LINK_BAD_KIND
    bra Fail

    ;; Takes the place.
    SetPlace:
    sta ProtocolKinds,x
    rep #%00100000
    .a16
    pla
    sta ProtocolBanks,x
    pla
    sta ProtocolRoutines,x

    ;; No error. After <SetPlace> A is 16 bits wide here, and the nop is then the high byte that it loads.
    Good:
    .a8
    lda #0
    nop

    ;; Returns the error.
    Finish:
    plp
    .a16
    jmp ReleaseNetworkWork

    ;; The kind has a routine.
    InUse:
    .a8
    lda #LINK_KIND_IN_USE

    ;; Takes the address off the stack.
    Fail:
    ply
    plx
    bra Finish
.endproc
.a16

;; Finds a kind of packet in <ProtocolKinds>.
;; In: A = the kind
;; Out: X = its offset, carry = set when it is there, FreeProtocol = the offset of a free place or $FFFF
.proc FindProtocol
    .a8
    ldy #$FFFF
    ldx #2 * PROTOCOL_COUNT

    ;; Keeps the free place.
    KeepFree:
    sty FreeProtocol

    ;; Looks at the place before.
    NextKind:
    dex
    dex
    bpl CheckPlace
    clc
    rts

    ;; Compares it.
    CheckPlace:
    cmp ProtocolKinds,x
    bne CheckFree
    sec
    rts

    ;; Looks whether it is free.
    CheckFree:
    ldy ProtocolKinds - 1,x
    bpl NextKind
    txy
    bra KeepFree
.endproc
.a16

;; RemoveProt, call $0A: takes a kind of packet's routine away.
;; In: CallList = the list
;; Out: A = 16 bits wide
.proc DetachProtocol
    php
    sep #%00100000
    .a8
    ldy #ProtocolKind
    lda [CallList],y
    jsr HoldNetworkWork
    cmp #ANY_PROTOCOL
    bne FindIt
    ldx AnyRoutine
    bne DetachAny
    ldx AnyRoutineBank
    beq NotFound

    ;; Takes the routine for any kind away.
    DetachAny:
    ldx #0
    stx AnyRoutine
    stx AnyRoutineBank
    txa
    bra Finish

    ;; Finds the kind.
    FindIt:
.if ROM_VERSION = 3
    cmp #0
    beq BadKind
    bmi BadKind
.endif
    jsr FindProtocol
    bcs FreePlace

    ;; There is no such kind.
    NotFound:
    lda #LINK_NO_KIND
    bra Finish
.if ROM_VERSION = 3

    ;; The kind is 0 or one of the link's own.
    BadKind:
    lda #LINK_BAD_KIND
    bra Finish
.endif

    ;; Frees the place.
    FreePlace:
    lda #PROTOCOL_FREE
    sta ProtocolKinds,x
    inc a

    ;; Ends the call.
    Finish:
.if ROM_VERSION != 3
    ; A bug of Apple's: <EndLinkCall> pulls the flags again.
    plp
.endif
    .a16
    jsr ReleaseNetworkWork
    jmp EndLinkCall
.endproc

;; Keeps the 16 bytes of page zero that the link uses in an interrupt.
;; The widths of the registers stay as they were.
;; Keeps: X
.proc KeepLinkPage
    .a8
    php
    rep #%00110000
    .a16
    phx
    ldx #CallList
    lda #16
    jsr PushZeroBytes
    plx
    plp
    .a8
    rts
.endproc
.a16

;; Puts back what <KeepLinkPage> kept.
;; The widths of the registers stay as they were.
;; Keeps: X
.proc RestoreLinkPage
    .a8
    php
    rep #%00110000
    .a16
    phx
    ldy #CallList
    lda #16
    jsr PullZeroBytes
    plx
    plp
    .a8
    rts
.endproc
.a16

;; Puts bank 2 of the language card's RAM in place, to read and write, and leaves <StateRegister> on the stack.
.proc EnterLinkMemory
    .a8
    lda a:StateRegister
    ply
    pha
    phy
    lda a:RamBank2
    lda a:RamBank2
    rts
.endproc
.a16

;; Puts <StateRegister> back from the stack.
.proc LeaveLinkMemory
    .a8
    ply
    pla
    sta a:StateRegister
    phy
    rts
.endproc
.a16
