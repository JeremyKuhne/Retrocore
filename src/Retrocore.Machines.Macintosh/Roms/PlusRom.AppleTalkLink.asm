; retrocore: style=strict
;; Macintosh Plus and SE ROMs: AppleTalk's packets on the line ($41A992-$41AE6D and $4334F2-$433B33)
;;
;; The AppleTalk Link Access Protocol, on the SCC's channel B: the port sends and receives frames of SDLC, with a clock
;; in the data (FM0), 230,400 bits a second.
;;
;; All computers share the line. One that has a packet waits until the line has been quiet for a time chosen by chance,
;; sends a short <LinkType::REQUEST_TO_SEND>, and only when the other one has answered with <LinkType::CLEAR_TO_SEND>
;; the packet. To all computers there is no answer, and it only waits whether another one sends too. A packet that finds
;; the line busy waits for an interrupt at the end of the other's, and starts again.
;;
;; A packet that comes interrupts with its first byte. The routine reads all of it with the interrupts off, by asking
;; the SCC for each byte. The modem port's characters would be lost in the meantime, so they are put on the stack, and
;; given to <DiskHook> at the end, as the disks' driver does.
;;
;; A0 and A1 are the SCC's channel B for reading and writing in all of this, and A2 is <MppVariable>.

;; How far the data register of channel A, the modem port, is from the control register of channel B.
SCC_MODEM_DATA = 6

;; The SCC's register for how a channel receives, with values for it: 8 bits a character, looking for a frame's start.
SCC_RECEIVER = 3
RECEIVER_OFF = $D0
RECEIVER_ON = $DD

;; The SCC's register for how a channel sends, with values for it: the line's driver off; on; and also the sender on,
;; with a checksum.
SCC_SENDER = 5
SENDER_OFF = $60
SENDER_DRIVES = $62
SENDER_ON = $6B

;; The SCC's register that has the clock's settings, with the value that forgets that the line's clock was missed.
SCC_CLOCK = 14
FORGET_CLOCK = $41

;; The SCC's register that says in its top bit that the clock was missed: the line was used since <FORGET_CLOCK>.
SCC_CLOCK_STATUS = 10

;; The SCC's register that says how a byte was received, and its bits: more came than there was room for, the checksum
;; is wrong, and the frame has ended.
SCC_BYTE_STATUS = 1
SCC_OVERRUN_BIT = 5
SCC_CHECKSUM_BIT = 6
SCC_FRAME_END_BIT = 7
SCC_ENDED_OR_OVERRUN = $A0

;; Of <SCC_STATUS_INTERRUPTS>, the bit for a frame that is broken off: the line gets quiet.
SCC_ABORT = $80

;; The bits of an SCC control register's read that are set while a channel looks for a frame's start, and when there was
;; nothing more to send.
SCC_HUNTING_BIT = 4
SCC_SENT_ALL_BIT = 6

;; The SCC's commands: wait for the next character's interrupt, forget the errors, start the checksum, and send the
;; checksum when there is nothing more to send.
SCC_NEXT_CHARACTER = $20
SCC_FORGET_ERRORS = $30
SCC_START_CHECKSUM = $80
SCC_END_WITH_CHECKSUM = $C0

;; How often a packet can find the line busy, and how often it can meet another or get no answer.
LINE_TRIES = 32
.if SE_ROM

;; The least <MppVariable::QUIET_WAIT>, of a processor twice as fast, with which a packet to all waits twice.
LONG_QUIET_WAIT = 114
.endif

;; Sends a packet when the line is free. It returns to its caller's caller, and to its caller when the packet is sent,
;; or can't be. In the Macintosh SE, with `MppVariable::SELF_SEND` set, a packet for this computer goes to its own
;; routine for the packet's type instead, and one for all to both.
;; In: a1 = the packet's parts, a2 = <MppVariable>, d2 = the node that it goes to, or $FF for all, a byte
;; Out: d0 = 0, or <ERROR_LINE_BUSY>, a word, d1-d3, a0-a1, a3 = changed
.proc SendPacket
    clr.b [MppVariable::TRYING,a2]
    move.l a1,[MppVariable::PARTS,a2]
    Start:
    move.l [a7]+,[MppVariable::CALLER,a2]
    move.l [AppleTalkSendHook].w,d3
    ble NoHook
    movea.l d3,a3
    jsr [a3]
    NoHook:
    .if SE_ROM
    tst.b [MppVariable::SELF_SEND,a2]
    beq.w OnTheLine
    tst.b [MppVariable::TRYING,a2]
    bne CheckNode
    cmp.b [a2],d2
    beq ToItself
    cmpi.b #$FF,d2
    CheckNode:
    bne.w OnTheLine

    ; The packet is for this computer, or it too: it is handed to the routine for its type, as if it came.
    ToItself:
    movem.l d2/a1-a2/a4-a5,-[a7]
    move sr,-[a7]
    lea [MppVariable::TO,a2],a3
    moveq #MppVariable::CHECKSUM - MppVariable::TO,d3
    suba.l a0,a0
    move #APPLETALK_HELD,sr
    bsr ReadOwnPacket::CopyParts
    move.b [a2],[MppVariable::FROM,a2]
    moveq #TYPE_PLACES - 1,d2
    move.b [MppVariable::TYPE,a2],d0
    move.w [MppVariable::LENGTH,a2],d1
    andi.w #DATAGRAM_LENGTH_MASK,d1
    subq.w #2,d1
    NextType:
    cmp.b [MppVariable::TYPES,a2,d2.w],d0
    dbeq d2,NextType
    bne Handed
    lsl.w #2,d2
    movea.l [MppVariable::TYPE_ROUTINES,a2,d2.w],a5
    lea [ReadOwnPacket,pc],a4
    jsr [a5]
    Handed:
    move [a7]+,sr
    movem.l [a7]+,d2/a1-a2/a4-a5
    cmpi.b #$FF,d2
    beq OnTheLine
    movea.l [MppVariable::CALLER,a2],a0
    moveq #0,d0
    jmp [a0]
    .endif
.endproc
.if SE_ROM

;; The two routines that a type's routine and a socket's listener get in A4 for a packet of this computer's own, as
;; <PacketRoutines> for others: the first reads some bytes, and the second, at <REST_OF_PACKET>, the rest.
;; In: a0 = how much of the part at A1 has been read, a1 = the packet's part that is read, a3 = where to, d1 = how many
;;   bytes there are, a word, d3 = for the first, how many to read, and for the second, how many there is room for, a
;;   word
;; Out: d0 = 0, or -4 if there aren't as many, with the flags for it, a0-a1, a3 = after them, d1 = for the first, how
;;   many are left, d3 = for the second, how much room is left, a word, or below 0 if there wasn't enough
;; Keeps: d2, d4-d7, a2, a4-a7
.proc ReadOwnPacket
    bra Some
    tst.w d3
    beq RestRead
    sub.w d3,d1
    bsr CopyParts
    RestRead:
    move.w d1,d3
    neg.w d3
    moveq #0,d0
    rts
    Some:
    sub.w d3,d1
    bsr CopyParts
    beq Done
    moveq #-4,d0
    Done:
    rts

    ;; Copies bytes from a packet's parts, each a word for its length and its address, with a word of 0 after them.
    ;; In: a1 = the part, a0 = how much of it has been copied, a3 = where to, d3 = how many bytes, a word
    ;; Out: d0 = how many weren't there, a word, with the flags for it, d3 = the same, a0-a1, a3 = after them
    ;; Keeps: d1-d2, d4-d7, a2, a4-a7
    CopyParts:
    moveq #0,d0
    move.w [a1],d0
    sub.w a0,d0
    bne HasSome
    addq.w #6,a1
    suba.l a0,a0
    move.w [a1],d0
    beq NoMore
    HasSome:
    cmp.w d0,d3
    bcc SizeKnown
    move.w d3,d0
    SizeKnown:
    movem.l d0/a0-a1,-[a7]
    adda.l [2,a1],a0
    movea.l a3,a1
    Trap BlockMove
    movem.l [a7]+,d0/a0-a1
    adda.w d0,a0
    adda.w d0,a3
    sub.w d0,d3
    bne CopyParts
    NoMore:
    move.w d3,d0
    rts
.endproc
.endif

;; Sends a packet to the line: the rest of <SendPacket>.
;; In: a2 = <MppVariable>, d2 = the node that it goes to, a byte
.proc OnTheLine
    ; The longest wait doubles if more than two of the last 8 packets met another, and is halved if fewer than two had
    ; to wait.
    move.b d2,[MppVariable::SEND_TO,a2]
    lea [MppVariable::NEXT_WAIT_MASK,a2],a3
    move.b [a3]+,d3
    move.b [a3],d2
    add.b d2,[a3]+
    bsr CountBits
    ble FewCollisions
    add.b d3,d3
    addq.b #1,d3
    andi.w #$000F,d3
    clr.b [-1,a3]
    bra MaskFound

    ;; Counts the bits of a byte that are set, less two.
    ;; In: d2 = the byte, a byte
    ;; Out: d0 = how many more than two there are, with the flags for it, a byte, d1 = -1, a word
    ;; Keeps: d2-d7, a0-a7
    CountBits:
    moveq #0,d0
    moveq #7,d1
    NextBit:
    btst d1,d2
    beq BitClear
    addq.w #1,d0
    BitClear:
    dbf d1,NextBit
    subq.b #2,d0
    rts
    FewCollisions:
    move.b [a3],d2
    bsr CountBits
    bge MaskFound
    lsr.b #1,d3
    st [a3]
    MaskFound:
    move.b [a3],d2
    add.b d2,[a3]+
    moveq #LINE_TRIES,d0
    move.b d0,[a3]+
    move.b d0,[a3]
    subq.w #MppVariable::COLLISIONS_LEFT - MppVariable::WAIT_MASK,a3
    move.b d3,[a3]+
    move.b d3,[a3]+
    movem.l [SCCRd].w,a0-a1
.endproc

;; Sends a packet when the line is free: the rest of <SendPacket>, which starts here again after each wait.
.proc WaitForLine
    move sr,-[a7]

    ; D3 is the time to wait, and D0 what is left of it.
    Again:
    move.w d0,d3
    btst #SCC_HUNTING_BIT,[a0]
    beq CheckLine
    bsr.w RandomByte
    and.b [MppVariable::WAIT_MASK,a2],d0
    andi.w #$000F,d0
    move.w d0,d3
    beq LineQuiet
    NextWait:
    bsr WaitABit
    beq CheckLine
    subq.w #1,d0
    bne NextWait

    ; Has another computer started in the last moment?
    LineQuiet:
    move #APPLETALK_HELD,sr
    move.b #SCC_CLOCK,[a1]
    moveq #3,d0
    addq.w #3,d3
    move.b #FORGET_CLOCK,[a1]
    NextCheck:
    bsr WaitABit
    dbeq d0,NextCheck
    CheckLine:
    beq.w LineBusy
    move.b #SCC_CLOCK_STATUS,[a1]
    move.b [MppVariable::SEND_TO,a2],d2
    tst.b [a0]
    bmi.w LineBusy

    ; Drives the line for a moment, so that the others see that it is used, and sends the short packet.
    move.b #SCC_SENDER,[a1]
    moveq #LinkType::REQUEST_TO_SEND - 256,d0
    move.b #SENDER_DRIVES,[a1]
    tst.b [MppVariable::TRYING,a2]
    beq TypeFound
    moveq #LinkType::ENQUIRY - 256,d0
    TypeFound:
    move.b #SCC_SENDER,[a1]
    nop
    move.b [MppVariable::PACKET_END + 1,a2],[a1] ; <SENDER_OFF>
    bsr.w SendShortPacket
    addq.b #1,d2
    beq ToAll
    clr.b [MppVariable::CLEAR_TO_SEND,a2]
    bsr.w PollPacket
    tst.b [MppVariable::TRYING,a2]
    beq CheckAnswer
    tst.b [MppVariable::NODE_IN_USE,a2]
    beq Collided
    bra NoError
    CheckAnswer:
    tst.b [MppVariable::CLEAR_TO_SEND,a2]
    .if SE_ROM
    st [MppVariable::CLEAR_TO_SEND,a2]
    .endif
    beq Collided
    bra SendIt

    ;; Waits, and checks whether the line is quiet.
    ;; Out: zero = set if there is a frame on the line, d1 = -1, a word
    ;; Keeps: d0, d2-d7, a0-a7
    WaitABit:
    .if SE_ROM
    move.w [MppVariable::QUIET_WAIT,a2],d1
    bra ToTurns
    .else
    moveq #$3C,d1
    .endif
    NextTurn:
    dbf d1,NextTurn
    .if SE_ROM
    bra Waited

    ; Jumps back here only to take time.
    ToTurns:
    bra NextTurn
    Waited:
    .endif
    btst #SCC_HUNTING_BIT,[a0]
    rts
    ToAll:
    .if SE_ROM
    bsr WaitABit
    beq Collided
    cmpi.w #LONG_QUIET_WAIT,[MppVariable::QUIET_WAIT,a2]
    bcs SendIt
    .endif
    bsr WaitABit
    beq Collided
    SendIt:
    bsr.w SendFrame
    NoError:
    moveq #0,d0
    .if SE_ROM
    addq.l #1,[MppVariable::SENT,a2]
    .endif
    End:
    move [a7]+,sr
    movea.l [MppVariable::CALLER,a2],a0
    jmp [a0]

    ; The other's packet was there at the same time, or it didn't answer.
    Collided:
    .if SE_ROM
    addq.l #1,[MppVariable::MET,a2]
    .endif
    move [a7],sr
    bset #0,[MppVariable::COLLISIONS,a2]
    move.b [MppVariable::WAIT_MASK,a2],d0
    add.b d0,d0
    addq.b #1,d0
    move.b d0,[MppVariable::WAIT_MASK,a2]
    moveq #ERROR_LINE_BUSY,d0
    subq.b #1,[MppVariable::COLLISIONS_LEFT,a2]
    beq End
    bra.w Again

    ; Counts it as a wait if the line was quiet for a while.
    LineBusy:
    sub.w d0,d3
    subq.w #4,d3
    blt WaitForEnd
    .if SE_ROM
    addq.l #1,[MppVariable::WAITED,a2]
    .endif
    moveq #ERROR_LINE_BUSY,d0
    subq.b #1,[MppVariable::DEFERRALS_LEFT,a2]
    beq End
    bset #0,[MppVariable::WAIT_MASK,a2]
    bset #0,[MppVariable::DEFERRALS,a2]
    WaitForEnd:
    move #APPLETALK_HELD,sr
    move.b #SCC_STATUS_INTERRUPTS,[a1]
    moveq #(SCC_ABORT | SCC_CARRIER_DETECT) - 256,d0
    move.b d0,[a1]
    addq.b #2,[MppVariable::WAITS_LEFT,a2]
    moveq #0,d0
    move [a7]+,sr
    rts
.endproc

;; Channel B's routine for its lines: the packet's end that <WaitForLine> waits for, or in the Macintosh Plus the mouse.
;; In: d1 = which lines have changed, a byte, a0-a1 = the SCC
.proc LineChanged
    movea.l [ABusVars].w,a2
    tst.b [MppVariable::WAITS_LEFT,a2]
    bne TryAgain
    btst #3,d1 ; <SCC_CARRIER_DETECT>
    beq PollPacket::Done
    movea.l [MouseLinesRoutine].w,a3
    jmp [a3]
    TryAgain:
    clr.b [MppVariable::WAITS_LEFT,a2]
    Retry:
    move.b #SCC_STATUS_INTERRUPTS,[a1]
    moveq #SCC_CARRIER_DETECT,d0
    move.b d0,[a1]
    move [MppVariable::STATUS_REGISTER,a2],sr
    bra.w WaitForLine
.endproc

;; The driver's task, three times a second: forgets a bridge that hasn't been heard for long, and ends a wait for the
;; line's end that has taken too long.
;; In: a0 = the <Task>
.proc WatchLink
    move.w #LINK_TICKS,[Task::COUNT,a0]
    movea.l [ABusVars].w,a2
    subq.b #1,[MppVariable::BRIDGE_AGE,a2]
    bne BridgeChecked
    clr.b [MppVariable::BRIDGE,a2]
    BridgeChecked:
    tst.b [MppVariable::WAITS_LEFT,a2]
    beq PollPacket::Done
    subq.b #1,[MppVariable::WAITS_LEFT,a2]
    bne PollPacket::Done
    movem.l [SCCRd].w,a0-a1
    move #APPLETALK_HELD,sr
    bsr.w EndPacket::ResetReceiver
    .if SE_ROM
    addq.l #1,[MppVariable::STUCK,a2]
    .endif
    bra LineChanged::Retry
.endproc

;; Waits a short time for a packet, and takes it.
;; In: a0-a1 = the SCC, a2 = <MppVariable>
;; Keeps: d4-d7, a0-a2, a4-a7
.proc PollPacket
    movem.l a0-a2,-[a7]
    .if SE_ROM
    move.w [MppVariable::ANSWER_WAIT,a2],d1
    .else
    moveq #$7D,d1
    .endif
    NextTurn:
    btst #SCC_RECEIVED_BIT,[a0]
    dbne d1,NextTurn
    beq Restore
    bsr.w PacketComes::TakeIt
    Restore:
    movem.l [a7]+,a0-a2
    Done:
    rts
.endproc

;; Makes the next number of a row that looks like chance.
;; In: a2 = <MppVariable>
;; Out: d0 = the number, a word
;; Keeps: d1-d7, a0-a7
.proc RandomByte
    move.w [MppVariable::RANDOM,a2],d0
    mulu #$0305,d0
    addq.w #1,d0
    move.w d0,-[a7]
    lsl.w #8,d0
    move.b [a7]+,d0
    move.w d0,[MppVariable::RANDOM,a2]
    rts
.endproc

;; The SCC's settings for a packet that is sent: the sender on, the receiver off.
SenderStart:
    SccWrite SCC_SENDER, SENDER_ON
    SccWrite SCC_RECEIVER, RECEIVER_OFF

;; Sends a byte as soon as the SCC can take it.
;; In: a0-a1 = the SCC, d3 = the byte, a byte, in the Macintosh SE a2 = <MppVariable>
;; Out: d1 = -1 if it couldn't be sent, else 0 or more, a word, with the flags for it
;; Keeps: d0, d2-d7, a0-a7
.proc SendLinkByte
    .if SE_ROM
    move.w [MppVariable::SEND_WAIT,a2],d1
    .else
    moveq #$1E,d1
    .endif
    NextTurn:
    btst #SCC_SEND_READY_BIT,[a0]
    dbne d1,NextTurn
    beq Done
    move.b d3,[SCC_DATA,a1]
    Done:
    tst.w d1
    rts
.endproc

;; Turns the sender on, and waits until the frame's start is on the line.
;; In: a0-a1 = the SCC, in the Macintosh SE a2 = <MppVariable>
;; Out: d3, a3 = changed
;; Keeps: d0-d2, d4-d7, a0-a2, a4-a7
.proc StartSender
    lea [SenderStart,pc],a3
    moveq #4,d3
    bsr.w EndFrame::WriteRegisters
    .if SE_ROM
    move.w [MppVariable::START_WAIT,a2],d3
    .else
    moveq #$28,d3
    .endif
    NextTurn:
    dbf d3,NextTurn
    move.b #SCC_START_CHECKSUM,[a1]
    rts
.endproc

;; Sends the packet of <MppVariable::PARTS>.
;; In: a0-a1 = the SCC, a2 = <MppVariable>
;; Out: d0-d3, a3 = changed
;; Keeps: d4-d7, a0-a2, a4-a7
.proc SendFrame
    movem.l a0-a1/a4-a6,[MppVariable::SAVED_REGISTERS,a2]
    move.l [DiskResume].w,-[a7]
    move.l [PolledBytesEnd].w,-[a7]
    move.l a7,[PolledBytesEnd].w

    ; A5 is the VIA's port A, and A6 the modem port's data. The stack takes what comes there.
    movea.l [MppVariable::PORT_A,a2],a5
    lea [SCC_MODEM_DATA,a0],a6
    movea.l [MppVariable::PARTS,a2],a4
    bsr StartSender
    move.w [a4]+,d3
    movea.l [a4]+,a3
    move.b [a3]+,[SCC_DATA,a1]
    subq.w #1,d3
    move.b [a2],[a3] ; The node that sends it.
    NextByte:
    .if SE_ROM
    move.w [MppVariable::SEND_WAIT,a2],d0
    .else
    moveq #$1E,d0
    .endif
    NextTurn:
    btst #SCC_SEND_READY_BIT,[a0]
    dbne d0,NextTurn
    bne Ready
    .if SE_ROM
    bsr.w EndFrame::StopSender
    .else
    bsr EndFrame::StopSender
    .endif
    bra GiveCharacters
    Ready:
    move.b [a3]+,[SCC_DATA,a1]
    tst.b [a5]
    bmi NoCharacter
    move.b [a6],-[a7]
    NoCharacter:
    subq.w #1,d3
    bgt NextByte
    move.w [a4]+,d3
    beq AllSent
    movea.l [a4]+,a3
    bra NextByte
    AllSent:
    bsr EndFrame
    GiveCharacters:
    move.l [DiskHook].w,d3
    beq Restore
    movea.l d3,a4
    jsr [a4]
    movea.l [ABusVars].w,a2
    Restore:
    movem.l [MppVariable::SAVED_REGISTERS,a2],a0-a1/a4-a6
    movea.l [PolledBytesEnd].w,a7
    move.l [a7]+,[PolledBytesEnd].w
    move.l [a7]+,[DiskResume].w
    rts
.endproc

;; Sends a packet of only three bytes.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, d0 = its type, a byte, <LinkType>, d2 = the node that it goes to, a byte
;; Out: d1, d3, a3 = changed
;; Keeps: d0, d2, d4-d7, a0-a2, a4-a7
.proc SendShortPacket
    bsr.w StartSender
    move.b d2,[SCC_DATA,a1]
    move.b [a2],d3
    bsr.w SendLinkByte
    .if SE_ROM
    bmi EndFrame::StopSender
    .else
    beq EndFrame::StopSender
    .endif
    move.b d0,d3
    bsr.w SendLinkByte
    .if SE_ROM
    bmi EndFrame::StopSender
    .else
    beq EndFrame::StopSender
    .endif
.endproc

;; Ends a frame that is sent: the checksum, the end, and a while of ones, by which the others see that it is over.
;; In: a0-a1 = the SCC, a2 = <MppVariable>
;; Out: d3, a3 = changed
;; Keeps: d0-d2, d4-d7, a0-a2, a4-a7
.proc EndFrame
    move.b #SCC_END_WITH_CHECKSUM,[a1]
    lsl.w #1,d3 ; Gives the SCC time.
    WaitForChecksum:
    btst #SCC_SENT_ALL_BIT,[a0]
    beq WaitForChecksum
    WaitForEnd:
    btst #SCC_SEND_READY_BIT,[a0]
    beq WaitForEnd
    move.b #SCC_SENDER,[a1]
    moveq #0,d3
    move.b #SENDER_DRIVES,[a1]
    .if SE_ROM
    move.w [MppVariable::END_WAIT,a2],d3
    .else
    move.b [MppVariable::END_WAIT,a2],d3
    .endif
    NextTurn:
    dbf d3,NextTurn

    ;; Lets the line go, and receives again.
    StopSender:
    lea [MppVariable::PACKET_END,a2],a3
    moveq #6,d3

    ;; Writes to the SCC.
    ;; In: a3 = register numbers and values, d3 = how many bytes, a word
    WriteRegisters:
    move.b [a3]+,[a1]
    subq.w #1,d3
    bne WriteRegisters
    rts
.endproc

;; Channel B's routine for a character: the first of a packet.
;; In: a0-a1 = the SCC
.proc PacketComes
    movea.l [ABusVars].w,a2
    .if SE_ROM
    addq.l #1,[MppVariable::STARTED,a2]
    .endif

    ;; Takes a packet whose first byte has come: does what a short packet asks for, or calls the routine for the
    ;; packet's type.
    ;; In: a0-a1 = the SCC, a2 = <MppVariable>
    TakeIt:
    lea [MppVariable::TO,a2],a3
    move.b [SCC_DATA,a0],[a3]+
    .if SE_ROM
    move.w [MppVariable::RECEIVE_WAIT,a2],d1
    add.w d1,d1
    .else
    moveq #$28,d1
    .endif
    NextTurn:
    btst #SCC_RECEIVED_BIT,[a0]
    dbne d1,NextTurn
    beq CheckTime
    move.b [SCC_DATA,a0],[a3]+
    NextTurn2:
    btst #SCC_RECEIVED_BIT,[a0]
    dbne d1,NextTurn2
    beq CheckTime
    move.b [SCC_DATA,a0],d0
    move.b d0,[a3]+
    bmi ShortPacket
    moveq #TYPE_PLACES - 1,d2
    NextType:
    cmp.b [MppVariable::TYPES,a2,d2.w],d0
    dbeq d2,NextType
    lsl.w #2,d2

    ; D2 becomes negative if there is no routine. The length is two bits of the first byte, and the second.
    .if SE_ROM
    move.w [MppVariable::RECEIVE_WAIT,a2],d0
    add.w d0,d0
    .else
    moveq #$28,d0
    .endif
    NextTurn3:
    btst #SCC_RECEIVED_BIT,[a0]
    dbne d0,NextTurn3
    beq CheckTime
    move.b [SCC_DATA,a0],[a3]
    moveq #3,d1
    and.b [a3]+,d1
    lsl.w #8,d1
    movem.l a4-a5,[MppVariable::SAVED_A4,a2]
    NextTurn4:
    btst #SCC_RECEIVED_BIT,[a0]
    dbne d0,NextTurn4
    CheckTime:
    .if SE_ROM
    beq.w BrokenOff
    .else
    beq BadPacket
    .endif
    move.b [SCC_DATA,a0],d1
    move.b d1,[a3]+
    subq.w #2,d1 ; What is left without the length's own two bytes.
    tst.w d2
    bmi NoRoutine
    movea.l [MppVariable::TYPE_ROUTINES,a2,d2.w],a5
    .if SE_ROM
    lea [PacketRoutines::Both,pc],a4
    .else
    lea [PacketRoutines,pc],a4
    .endif
    jmp [a5]
    NoRoutine:
    move.b #SCC_BYTE_STATUS,[a1]
    moveq #SCC_ENDED_OR_OVERRUN - 256,d0
    and.b [a0],d0
    .if SE_ROM
    bne.w EndPacket::HasEnded
    addq.l #1,[MppVariable::WITHOUT_ROUTINE,a2]
    .else
    bne.w EndPacket::Failed
    .endif
    clr.w d3
    bra.w ReadRest
    ShortPacket:
    moveq #$7F,d2
    and.b d0,d2
    cmpi.b #LinkType::CLEAR_TO_SEND & $7F,d2
    .if SE_ROM
    bgt WrongType
    .else
    bgt BadPacket
    .endif
    bsr EndPacket
    bne Done
    cmpi.b #$FF,[MppVariable::TO,a2]
    seq d1
    beq ForUs
    tst.b [MppVariable::NODE_SETTLED,a2]
    bne ForUs ; While a node's number is tried, any packet to it says that another has it.
    st [MppVariable::NODE_IN_USE,a2]
    Done:
    rts
    ForUs:
    subq.b #1,d2
    beq Enquiry
    subq.b #LinkType::REQUEST_TO_SEND - LinkType::ENQUIRY,d2
    beq CheckRequest
    .if SE_ROM
    tst.b [MppVariable::CLEAR_TO_SEND,a2]
    beq AnswerCounted
    addq.l #1,[MppVariable::SECOND_ANSWER,a2]
    AnswerCounted:
    .endif
    subq.b #1,d2
    seq [MppVariable::CLEAR_TO_SEND,a2]
    rts

    ; A request to send for all has no answer: the packet comes next.
    CheckRequest:
    tst.b d1
    bne TakeNext
    .if SE_ROM
    move.w [MppVariable::REPLY_WAIT,a2],d0
    .else
    moveq #$14,d0
    .endif
    NextWait:
    dbf d0,NextWait
    moveq #LinkType::CLEAR_TO_SEND - 256,d0
    bsr Answer
    TakeNext:
    .if SE_ROM
    move.w [MppVariable::PACKET_WAIT,a2],d1
    NextLook:
    btst #SCC_RECEIVED_BIT,[a0]
    dbne d1,NextLook
    bne.w TakeIt
    addq.l #1,[MppVariable::NOTHING_CAME,a2]
    rts
    .else
    bra.w PollPacket
    .endif
    Enquiry:
    moveq #LinkType::ACKNOWLEDGE - 256,d0
    Answer:
    move.b [MppVariable::FROM,a2],d2
    bra.w SendShortPacket
    .if SE_ROM

    ; Nothing gets here.
    addq.l #1,[MppVariable::WITHOUT_ROUTINE,a2]
    bra BadPacket
    WrongType:
    addq.l #1,[MppVariable::WRONG_TYPE,a2]
    bra BadPacket
    BrokenOff:
    addq.l #1,[MppVariable::BROKEN_OFF,a2]
    .endif
.endproc

;; Channel B's routine for a frame's end or an error, and for a packet that can't be used: gets the receiver ready for
;; the next.
;; In: a0-a1 = the SCC
.proc BadPacket
    bsr EndPacket::ResetReceiver
    bra EndPacket::ResetReceiver
.endproc

;; Takes the end of a packet, whose data has been read: the two bytes of its checksum.
;; In: a0-a1 = the SCC, a2 = <MppVariable>
;; Out: d0 = 0, or -1 for a byte that was lost, -2 for a wrong checksum, -3 for one that is too short, -4 for one that
;;   has another length than it says, with the flags for it, d1 = changed
;; Keeps: d2-d7, a0-a7
.proc EndPacket
    clr.w d0
    .if SE_ROM
    move.w [MppVariable::RECEIVE_WAIT,a2],d1
    .else
    moveq #$10,d1
    .endif
    NextTurn:
    btst #SCC_RECEIVED_BIT,[a0]
    dbne d1,NextTurn
    beq TooShort
    bsr ByteStatus
    bmi Failed
    tst.b [SCC_DATA,a0]
    .if SE_ROM
    move.w [MppVariable::RECEIVE_WAIT,a2],d1
    .else
    moveq #$10,d1
    .endif
    NextTurn2:
    btst #SCC_RECEIVED_BIT,[a0]
    dbne d1,NextTurn2
    beq TooShort
    bsr ByteStatus
    bpl Failed
    lsl.b #1,d1 ; <SCC_CHECKSUM_BIT>.
    bmi BadChecksum

    ;; Gets the receiver ready for the next packet.
    ;; In: a0-a1 = the SCC
    ;; Out: the flags for D0.w, d1 = changed
    ;; Keeps: d0, d2-d7, a0-a7
    ResetReceiver:
    bsr ByteStatus
    btst #SCC_OVERRUN_BIT,d1
    beq NotLost
    bclr #NO_PAUSE_BIT,[DiskPauses].w ; the disks' driver should leave more time
    NotLost:
    moveq #RECEIVER_OFF - 256,d1
    bsr SetReceiver
    moveq #2,d1
    NextOld:
    tst.b [SCC_DATA,a0]
    dbf d1,NextOld
    moveq #RECEIVER_ON - 256,d1
    bsr SetReceiver
    move.b #SCC_FORGET_ERRORS,[a1]
    move.w [a7],[a7] ; Gives the SCC time.
    move.b #SCC_NEXT_CHARACTER,[a1]
    tst.w d0
    rts

    ;; Writes to <SCC_RECEIVER>.
    ;; In: d1 = the value, a byte
    SetReceiver:
    move.b #SCC_RECEIVER,[a1]
    nop
    move.b d1,[a1]
    rts

    ;; Reads <SCC_BYTE_STATUS>.
    ;; Out: d1 = the status, with the flags for it, a byte
    ByteStatus:
    move.b #SCC_BYTE_STATUS,[a1]
    nop
    move.b [a0],d1
    rts
    .if SE_ROM

    ; For <PacketComes>, with the status in D0.
    HasEnded:
    move.b d0,d1
    moveq #0,d0
    .endif
    Failed:
    btst #SCC_OVERRUN_BIT,d1
    bne Lost
    .if SE_ROM
    addq.l #1,[MppVariable::WRONG_LENGTH,a2]
    moveq #-4,d0
    bra ResetReceiver
    TooShort:
    addq.l #1,[MppVariable::BROKEN_OFF,a2]
    moveq #-3,d0
    bra ResetReceiver
    BadChecksum:
    addq.l #1,[MppVariable::WRONG_CHECKSUM,a2]
    moveq #-2,d0
    bra ResetReceiver
    Lost:
    addq.l #1,[MppVariable::LOST,a2]
    .endif
    moveq #-1,d0
    .if SE_ROM = 0
    TooShort:
    subq.w #1,d0
    BadChecksum:
    subq.w #1,d0
    Lost:
    subq.w #1,d0
    .endif
    bra ResetReceiver
.endproc

;; The two routines that a type's routine and a socket's listener get in A4: the first branches to <ReadBytes>, and the
;; second, at <REST_OF_PACKET>, is <ReadRest>.
.proc PacketRoutines
    .if SE_ROM
    bra.w ReadBytes
    Both:
    bra PacketRoutines
    .else
    bra ReadBytes
    .endif
.endproc

;; Reads the rest of a packet, and ends it.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, a3 = where to, d1 = how many bytes there are, a word, d3 = how many there is
;;   room for, a word: the others are read but not kept
;; Out: d0 = the result of <EndPacket>, a word, with the flags for it, a3 = after the bytes, d3 = how much room is left,
;;   a word, or below 0 if there wasn't enough, a4-a5 = as before the packet, d1, a0-a1 = changed
;; Keeps: d2, d4-d7, a2, a6-a7
.proc ReadRest
    ; A5 is the VIA's port A. The stack takes what comes at the modem port, and A4 keeps its place.
    movea.l [MppVariable::PORT_A,a2],a5
    movea.l a7,a4
    NextByte:
    .if SE_ROM
    move.w [MppVariable::RECEIVE_WAIT,a2],d0
    .else
    moveq #$10,d0
    .endif
    subq.w #1,d1
    bmi AllRead
    NextTurn:
    btst #SCC_RECEIVED_BIT,[a0]
    dbne d0,NextTurn
    beq AllRead
    move.b [SCC_DATA,a0],d0
    tst.b [a5]
    bmi NoCharacter
    move.b [SCC_MODEM_DATA,a0],-[a7]
    NoCharacter:
    subq.w #1,d3
    bmi NextByte
    move.b d0,[a3]+
    bra NextByte
    AllRead:
    bsr.w EndPacket
    move.l [PolledBytesEnd].w,[MppVariable::SAVED_BYTES_END,a2]
    move.l a4,[PolledBytesEnd].w
    move.l [DiskHook].w,d1
    beq Restore
    movem.l d0/d2-d3/a3/a6,[MppVariable::SAVED_REGISTERS,a2]
    lea [SCC_MODEM_DATA,a0],a6
    movea.l d1,a0
    move.l [DiskResume].w,[MppVariable::SAVED_RESUME,a2]
    jsr [a0]
    movea.l [ABusVars].w,a2
    move.l [MppVariable::SAVED_RESUME,a2],[DiskResume].w
    movem.l [MppVariable::SAVED_REGISTERS,a2],d0/d2-d3/a3/a6
    Restore:
    movea.l [PolledBytesEnd].w,a7
    move.l [MppVariable::SAVED_BYTES_END,a2],[PolledBytesEnd].w
    End:
    movem.l [MppVariable::SAVED_A4,a2],a4-a5
    tst.w d0
    .if SE_ROM
    bne NotTaken
    addq.l #1,[MppVariable::TAKEN,a2]
    NotTaken:
    tst.w d0
    .endif
    Done:
    rts
.endproc

;; Reads some bytes of a packet, of which there must be more after them.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, a3 = where to, d1 = how many bytes there are, a word, d3 = how many to read,
;;   a word
;; Out: d0 = 0, a byte, or if it can't, a result as <EndPacket>'s, a word, with A4 and A5 as before the packet; the
;;   flags are for it, a3 = after them, d1 = how many are left, a word
.proc ReadBytes
    sub.w d3,d1
    NextByte:
    .if SE_ROM
    move.w [MppVariable::RECEIVE_WAIT,a2],d0
    .else
    moveq #$10,d0
    .endif
    NextTurn:
    btst #SCC_RECEIVED_BIT,[a0]
    dbne d0,NextTurn
    beq TooShort
    move.b [SCC_DATA,a0],[a3]+
    subq.w #1,d3
    bne NextByte
    move.b #SCC_BYTE_STATUS,[a1]
    moveq #SCC_ENDED_OR_OVERRUN - 256,d0
    and.b [a0],d0
    beq ReadRest::Done
    bmi Ended
    .if SE_ROM
    addq.l #1,[MppVariable::LOST,a2]
    .endif
    moveq #-1,d0
    bra Failed
    TooShort:
    .if SE_ROM
    addq.l #1,[MppVariable::BROKEN_OFF,a2]
    .endif
    moveq #-3,d0
    bra Failed
    Ended:
    .if SE_ROM
    addq.l #1,[MppVariable::WRONG_LENGTH,a2]
    .endif
    moveq #-4,d0
    Failed:
    bsr.w EndPacket::ResetReceiver
    bra ReadRest::End
.endproc
