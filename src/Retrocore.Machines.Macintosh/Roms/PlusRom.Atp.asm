; retrocore: style=strict
;; Macintosh Plus ROM: AppleTalk's transactions ($419D98-$41A6F1)
;;
;; The driver .ATP, resource 'DRVR' 10, for the AppleTalk Transaction Protocol. A program sends a request to a socket
;; and gets an answer of up to 8 packets, and the driver asks again for those that are lost. The other side opens a
;; socket, waits for requests, and sends answers. For a request that must be done exactly once, it keeps the answer
;; until the first side releases it.
;;
;; The packets go through the driver .MPP (PlusRom.Mpp.asm). This driver calls it with one of three <AtpPacket>s, and
;; goes on when that is done: <CallMpp> returns to its caller only then, and to its caller's caller at once.
;;
;; The driver's calls stay unfinished for long, so it keeps their parameter blocks in lists of its own, and tells the
;; Device Manager that it can have the next one (<TakeRequest>).
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls and the records.

;; The driver's variables, as offsets from <MppVariable::ATP>. There are 6 places for the driver's own requests, and 6
;; for sockets that wait for others'.
.enum AtpVariable
    ;; For each of the driver's own requests, the socket that waits for its answer, or 0 for a free place: bytes.
    REQUEST_SOCKETS = 0
    ;; Their parameter blocks.
    REQUESTS = 6
    ;; Their transaction IDs: words.
    REQUEST_IDS = $1E
    ;; How many seconds there are until each is sent again, or 0: bytes.
    SECONDS_LEFT = $2A
    ;; The sockets that are open for requests of others, or 0: bytes.
    SOCKETS = $30
    ;; For each, the first of the calls that wait for a request, or 0.
    WAITING = $36
    ;; For each, the address that it takes requests from, with 0 for any network, node or socket.
    TAKES_FROM = $4E
    ;; The eight <AtpReply>s.
    REPLIES = $66
    ;; The driver's <DeviceEntry>.
    ENTRY = $C6
    ;; The next request's transaction ID: a word.
    NEXT_ID = $CA
    ;; The <Task> that runs once a second, <WatchTransactions>.
    TASK = $CC
    ;; The three <AtpPacket>s.
    PACKET_1 = $DA
    PACKET_2 = $142
    PACKET_3 = $1AA
    ;; How many bytes the variables have.
    SIZE = $212
.endenum

;; How many of the driver's own requests there can be, and how many sockets for others'.
ATP_PLACES = 6

;; How many <AtpReply>s there are, how many packets an answer has at the most, and how many bytes one has of a
;; program's.
REPLY_PLACES = 8
MOST_ANSWERS = 8
MOST_ATP_BYTES = 578

;; What the driver keeps of a request that must be done exactly once, as offsets.
.enum AtpReply
    ;; The socket that the request came to, or 0 for a free place: a byte.
    SOCKET = 0
    ;; How many seconds ago something was last heard or sent: a byte.
    AGE = 1
    ;; Who sent the request: its network, node and socket.
    ADDRESS = 2
    ;; The request's transaction ID: a word.
    ID = 6
    ;; The call that sent the answer, <AtpAnswer>, or 0.
    CALL = 8
    ;; How many bytes this has.
    SIZE = 12
.endenum

;; After how many seconds an <AtpReply> isn't kept any more.
REPLY_SECONDS = 30

;; A parameter block for calls of the driver .MPP with what it sends: as offsets, besides those of <IoParam>.
.enum AtpPacket
    ;; The call's result.
    RESULT = $10
    ;; The reference number of .MPP, or 0 if this isn't used now: a word.
    IN_USE = $18
    ;; The call's code, one of <MppControl>.
    CODE = $1A
    ;; The socket's number: a byte.
    SOCKET = $1C
    ;; Whether the datagram gets a checksum: a byte.
    CHECKSUM = $1D
    ;; The socket's listener, or the address of <AtpPacket::PARTS>.
    LISTENER = $1E
    ;; D1 to D3, A0 and A1 of <CallMpp>'s caller, and where it goes on.
    REGISTERS = $22
    CALLER = $36
    ;; The datagram's parts, each with a length and an address: the headers, this driver's header and the program's
    ;; data. A length of 0 ends them.
    PARTS = $3A
    ;; The headers of the datagram, of which <AtpPacket::ADDRESS> on is this driver's to fill.
    HEADERS = $4F
    ADDRESS = $56
    ;; This driver's header: <AtpHeader>.
    CONTROL = $60
    SEQUENCE = $61
    ID = $62
    USER_BYTES = $64
    ;; How many bytes this has.
    SIZE = $68
.endenum

;; The header of the driver's packets, as offsets.
.enum AtpHeader
    ;; What the packet is, in the top two bits, <ATP_REQUEST> and the others, and some of the flags of
    ;; <AtpRequest::FLAGS>.
    ;; Also: atpControl (INSIDEMAC3)
    CONTROL = 0
    ;; In a request a bit for each packet that is wanted, in an answer the packet's number.
    ;; Also: atpBitMap (INSIDEMAC3), atpRespNo (INSIDEMAC3)
    SEQUENCE = 1
    ;; The transaction's ID: a word.
    ;; Also: atpTransID (INSIDEMAC3)
    ID = 2
    ;; Four bytes for the programs.
    ;; Also: atpUserData (INSIDEMAC3)
    USER_BYTES = 4
    ;; How many bytes this has.
    ;; Also: atpHdSz (INSIDEMAC3)
    SIZE = 8
.endenum

;; Of <AtpHeader::CONTROL>: a request.
;; Also: atpReqCode (INSIDEMAC3)
ATP_REQUEST = $40

;; Of <AtpHeader::CONTROL>: a packet of an answer.
;; Also: atpRspCode (INSIDEMAC3)
ATP_ANSWER = $80

;; Of <AtpHeader::CONTROL>: the answer has come, and needn't be kept.
;; Also: atpRelCode (INSIDEMAC3)
ATP_RELEASE = $C0

;; The protocol type of the driver's datagrams.
;; Also: atp (INSIDEMAC3)
ATP_TYPE = 3

;; The flags' bits in <AtpRequest::FLAGS> and <AtpHeader::CONTROL>: send with a checksum.
;; Also: sendChk (INSIDEMAC3)
ATP_CHECKSUM_BIT = 0

;; Of <AtpRequest::FLAGS>, set by the driver when <AtpRequest::ID> has the transaction's ID.
;; Also: tidValid (INSIDEMAC3)
ATP_ID_VALID_BIT = 1

;; Set in an answer's packet to ask which packets are still missing.
;; Also: atpSTSBit (INSIDEMAC3)
ATP_SEND_STATUS_BIT = 3

;; Set in an answer's last packet.
;; Also: atpEOMBit (INSIDEMAC3)
ATP_END_BIT = 4

;; Set in a request that must be done exactly once.
;; Also: atpXOBit (INSIDEMAC3)
ATP_ONCE_BIT = 5

;; The parameters of a call that sends a request, as offsets.
.enum AtpRequest
    ;; The program's four bytes, sent and received.
    ;; Also: userData (INSIDEMAC3)
    USER_BYTES = $12
    ;; The transaction's ID, which the driver gives: a word.
    ;; Also: reqTID (INSIDEMAC3)
    ID = $16
    ;; A bit for each packet of the answer that is missing yet.
    ;; Also: currBitMap (INSIDEMAC3)
    MISSING = $1C
    ;; Bits like <ATP_ONCE_BIT>.
    ;; Also: atpFlags (INSIDEMAC3)
    FLAGS = $1D
    ;; To whom it goes: network, node and socket.
    ;; Also: addrBlock (INSIDEMAC3)
    ADDRESS = $1E
    ;; How many bytes it has, a word, and their address.
    ;; Also: reqLength (INSIDEMAC3)
    LENGTH = $22
    ;; Also: reqPointer (INSIDEMAC3)
    DATA = $24
    ;; The <AnswerBuffer>s for the answer.
    ;; Also: bdsPointer (INSIDEMAC3)
    BUFFERS = $28
    ;; How many packets the answer may have.
    ;; Also: numOfBuffs (INSIDEMAC3)
    COUNT = $2C
    ;; After how many seconds the request is sent again.
    ;; Also: timeOutVal (INSIDEMAC3)
    SECONDS = $2D
    ;; How many packets have come.
    ;; Also: numOfResps (INSIDEMAC3)
    RECEIVED = $2E
    ;; How often it is sent again, or <TRY_FOREVER>.
    ;; Also: retryCount (INSIDEMAC3)
    TRIES = $2F
.endenum

;; Of <AtpRequest::TRIES>: until there is an answer.
TRY_FOREVER = $FF

;; The parameters of the calls for sockets, for requests of others and for answers, as offsets. Not all of them have
;; all. The documents have the names of <AtpRequest>'s members for those that are there too.
.enum AtpAnswer
    ;; The program's four bytes.
    USER_BYTES = $12
    ;; The socket: a byte.
    ;; Also: atpSocket (INSIDEMAC3)
    SOCKET = $1C
    ;; Bits like <ATP_ONCE_BIT>.
    FLAGS = $1D
    ;; Who sent the request, or gets the answer: network, node and socket.
    ADDRESS = $1E
    ;; How many bytes the request, or the answer's packet, has: a word.
    LENGTH = $22
    ;; The address.
    DATA = $24
    ;; The <AnswerBuffer>s with the answer.
    BUFFERS = $28
    ;; How many packets are sent, or in a request that has come, a bit for each that is wanted, or the packet's number.
    ;; Also: rspNum (INSIDEMAC3)
    COUNT = $2C
    ;; How many <AnswerBuffer>s there are.
    ;; Also: bdsSize (INSIDEMAC3)
    PLACES = $2D
    ;; The transaction's ID: a word.
    ;; Also: transID (INSIDEMAC3)
    ID = $2E
.endenum

;; One packet of an answer, as offsets.
.enum AnswerBuffer
    ;; How many bytes to send, or how many there is room for: a word.
    ;; Also: bdsBuffSz (INSIDEMAC3)
    LENGTH = 0
    ;; The bytes' address.
    ;; Also: bdsBuffAddr (INSIDEMAC3)
    DATA = 2
    ;; How many have come: a word. When an answer is sent, $FFFF if this packet is a part of it, or else 0.
    ;; Also: bdsDataSz (INSIDEMAC3)
    RECEIVED = 6
    ;; The program's four bytes.
    ;; Also: bdsUserData (INSIDEMAC3)
    USER_BYTES = 8
    ;; How many bytes this has.
    ;; Also: bdsEntrySz (INSIDEMAC3)
    SIZE = 12
.endenum

;; The codes of the driver's control calls, from the first one on.
.enum AtpControl
    ;; Gives up the answer that is kept for a request.
    ;; Also: relRspCB (INSIDEMAC3)
    FORGET_ANSWER = 249
    ;; Closes a socket.
    ;; Also: closeATPSkt (INSIDEMAC3)
    CLOSE_SOCKET = 250
    ;; Sends one more packet of an answer.
    ;; Also: addResponse (INSIDEMAC3)
    ADD_ANSWER = 251
    ;; Sends an answer.
    ;; Also: sendResponse (INSIDEMAC3)
    SEND_ANSWER = 252
    ;; Waits for a request.
    ;; Also: getRequest (INSIDEMAC3)
    GET_REQUEST = 253
    ;; Opens a socket for requests.
    ;; Also: openATPSkt (INSIDEMAC3)
    OPEN_SOCKET = 254
    ;; Sends a request and waits for the answer.
    ;; Also: sendRequest (INSIDEMAC3)
    SEND_REQUEST = 255
    ;; Gives up a request that was sent.
    ;; Also: relTCB (INSIDEMAC3)
    END_REQUEST = 256
.endenum

;; The bit of <PortBUse> for this driver.
;; Also: atpLoadedBit (INSIDEMAC3)
ATP_OPEN_BIT = 4

;; The version of the AppleTalk drivers, which goes into their <DeviceEntry>s.
APPLETALK_VERSION = 19

;; How many ticks a second has, about.
TICKS_IN_SECOND = 60

;; Holds off the interrupts that AppleTalk's own routines run in, up to level 6.
APPLETALK_HELD = $2600

    RomBlock 3, AtpDriver, MppDriver

;; The driver .ATP, from its <DriverHeader> on.
AtpDriver:
    DriverStart AtpDriver, RomDriver::CONTROLS, OpenAtp, AtpNotDone, ControlAtp, AtpNotDone, CloseAtp
    .byte 4, ".ATP", $20

;; Opens the driver: makes its variables, which the driver .MPP must have a place for. If .MPP isn't open, or this
;; driver is already, it does nothing.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0-d1, a0-a3 = changed
.proc OpenAtp
    movea.l [ABusVars].w,a3
    move.l a3,d1
    beq Done
    tst.l [MppVariable::ATP,a3]
    bne Done
    move.w #AtpVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR

    ; This is jumped over.
    bra Made
    Trap NewPtr, CLEAR
    Made:
    bne Done
    bset #ATP_OPEN_BIT,[PortBUse].w

    ; The address's high byte is 0 until <CloseMpp> sets it, for <CloseAtp> to leave the sockets.
    move.l a0,[MppVariable::ATP,a3]
    clr.b [MppVariable::ATP,a3]
    move.b #APPLETALK_VERSION,[DeviceEntry::REQUESTS + 1,a1]

    ; The entry, the first ID, and the task.
    lea [AtpVariable::ENTRY,a0],a2
    move.l a1,[a2]+
    move.w [Ticks + 2].w,[a2]+
    movea.l a2,a0
    addq.w #4,a2
    move.w #VERTICAL_BLANKING_TASK,[a2]+
    lea [WatchTransactions,pc],a1
    move.l a1,[a2]+
    move.w #TICKS_IN_SECOND,[a2]+
    Trap VInstall
    Done:
    rts
.endproc

;; The driver's control calls, <AtpControl>.
;; In: a0 = the parameter block, <AtpRequest> or <AtpAnswer>, a1 = the driver's <DeviceEntry>
.proc ControlAtp
    tst.l [ABusVars].w
    bne MppOpen
    moveq #ERROR_CONTROL,d0
    GoToDone:
    bra.w CloseAtpSocket::EndWithEntry
    MppOpen:
    move.w [IoParam::CONTROL_CODE,a0],d2
    bmi AtpGoodbye
    subq.w #1,d2
    bne NotKill ; <CONTROL_KILL> doesn't finish anything.
    rts
    NotKill:
    moveq #ERROR_CONTROL,d0
    subi.w #AtpControl::FORGET_ANSWER - 1,d2
    blt GoToDone
    cmpi.w #AtpControl::END_REQUEST - AtpControl::FORGET_ANSWER,d2
    bgt GoToDone
    add.w d2,d2
    lea [AtpRoutines,pc],a3
    adda.w d2,a3
    movea.w [a3],a3
    lea [AtpDriver,pc],a2
    adda.l a2,a3
    movea.l [ABusVars].w,a2
    movea.l [MppVariable::ATP,a2],a2
    move.b [AtpAnswer::SOCKET,a0],d1

    ; The first five calls need a socket that is open. D2 becomes its place.
    subi.w #(AtpControl::OPEN_SOCKET - AtpControl::FORGET_ANSWER) * 2,d2
    bpl Go
    move.w #ERROR_ANSWER_SOCKET,d0
    tst.b d1
    beq AtpGoodbye::Finish
    moveq #ATP_PLACES - 1,d2
    NextPlace:
    cmp.b [AtpVariable::SOCKETS,a2,d2.w],d1
    dbeq d2,NextPlace
    bne AtpGoodbye::Finish
    Go:
    move.l [AtpAnswer::ADDRESS,a0],d3
    andi.b #$3F,[AtpAnswer::FLAGS,a0] ; The packet's kind is the driver's to set.
    jmp [a3]
.endproc

;; The routines for <AtpControl>, as offsets from the driver's start. Each gets the parameter block in A0, <AtpVariable>
;; in A2, the socket's number in D1 and the address in D3, and the first five the socket's place in D2.
AtpRoutines:
    .dbyt ForgetAnswer - AtpDriver, CloseAtpSocket - AtpDriver, AddAnswer - AtpDriver, SendAnswer - AtpDriver
    .dbyt AwaitRequest - AtpDriver, OpenAtpSocket - AtpDriver, SendRequest - AtpDriver, CancelRequest - AtpDriver

;; The control call with a code below 0, when a program's heap is made anew. On a Macintosh with 128 KB it closes the
;; driver. The system doesn't make that call, as the driver's flags don't ask for it.
;; In: a0 = the parameter block, a1 = the driver's <DeviceEntry>
.proc AtpGoodbye
    cmpi.w #2,[MemTop].w
    bgt.w CloseAtpSocket::EndWithEntry
    bsr CloseAtp
    Finish:
    bra.w CloseAtpSocket::End
.endproc

;; Closes the driver: its sockets, its task, and its variables' memory.
;; Out: d0-d2, a0-a3 = changed
.proc CloseAtp
    movea.l [ABusVars].w,a1
    move.l a1,d0
    beq Done
    movea.l [MppVariable::ATP,a1],a2
    move.l a2,d0
    bmi ForgetIt
    WaitForPacket:
    bsr.w GetPacket
    bne WaitForPacket
    moveq #ATP_PLACES,d2

    ; The sockets of both kinds. Each group ends with a wait for the last call.
    lea [a2],a0
    bsr CloseSockets
    WaitForFirst:
    tst.w [AtpPacket::RESULT,a3]
    bgt WaitForFirst
    moveq #ATP_PLACES,d2
    lea [AtpVariable::SOCKETS,a2],a0
    bsr CloseSockets
    WaitForSecond:
    tst.w [AtpPacket::RESULT,a3]
    bgt WaitForSecond

    ; The task. The address of the variables has its high byte cleared.
    ForgetIt:
    pea [AtpVariable::TASK,a2]
    clr.b [a7]
    movea.l [a7]+,a0
    Trap VRemove
    movea.l a2,a0
    Trap DisposPtr
    clr.l [MppVariable::ATP,a1]
    bclr #ATP_OPEN_BIT,[PortBUse].w
    Done:
    rts

    ;; Closes six sockets of a list, one after the other.
    ;; In: a0 = the sockets, bytes, d2 = how many, a word, a3 = an <AtpPacket>
    CloseSockets:
    clr.w [AtpPacket::RESULT,a3]
    NextSocket:
    subq.w #1,d2
    bmi Done
    move.b [a0]+,d1
    beq NextSocket
    move.w #MppControl::CLOSE_SOCKET,d0
    bsr.w CallMpp
    bra NextSocket
.endproc

;; Opens a socket for requests from others: <AtpControl::OPEN_SOCKET>.
.proc OpenAtpSocket
    move.w #ERROR_MANY_SOCKETS,d0
    moveq #ATP_PLACES - 1,d2
    NextPlace:
    tst.b [AtpVariable::SOCKETS,a2,d2.w]
    dbeq d2,NextPlace
    bne CloseAtpSocket::End
    bsr.w GetPacket
    bne CloseAtpSocket::End
    lea [AtpListener,pc],a1
    move.l a1,[AtpPacket::LISTENER,a3]
    move.w #MppControl::OPEN_SOCKET,d0
    bsr.w CallMpp
    move.b [AtpPacket::SOCKET,a3],d1
    bsr.w FreePacket
    tst.w d0
    bne CloseAtpSocket::End
    lsl.w #2,d2
    clr.l [AtpVariable::WAITING,a2,d2.w]
    move.l d3,[AtpVariable::TAKES_FROM,a2,d2.w]
    lsr.w #2,d2
    move.b d1,[AtpVariable::SOCKETS,a2,d2.w]
    move.b d1,[AtpAnswer::SOCKET,a0]
    bra CloseAtpSocket::CallDone ; The socket's number is what .MPP has given it.
.endproc

;; Closes a socket for requests, with the <AtpReply>s for it: <AtpControl::CLOSE_SOCKET>.
.proc CloseAtpSocket
    bsr.w GetPacket
    bne End
    move.w #MppControl::CLOSE_SOCKET,d0
    bsr.w CallMpp
    bsr.w FreePacket
    tst.w d0
    bne End
    clr.b [AtpVariable::SOCKETS,a2,d2.w]
    lea [AtpVariable::REPLIES,a2],a1
    moveq #REPLY_PLACES - 1,d2
    NextReply:
    cmp.b [a1],d1
    bne Other
    clr.b [a1]
    Other:
    adda.w #AtpReply::SIZE,a1
    dbf d2,NextReply
    CallDone:
    moveq #0,d0

    ;; Ends the driver's call.
    ;; In: d0 = the result, a word, a2 = <AtpVariable>
    End:
    movea.l [AtpVariable::ENTRY,a2],a1

    ;; Ends the driver's call.
    ;; In: d0 = the result, a word, a1 = the driver's <DeviceEntry>
    EndWithEntry:
    movea.l [JIODone].w,a0
    jmp [a0]
.endproc

;; Reads, writes and status calls: only marks the driver as free.
;; In: a1 = the driver's <DeviceEntry>
.proc AtpNotDone
    bclr #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    rts
.endproc

;; Waits for a request from others: <AtpControl::GET_REQUEST>. The call goes to the end of the socket's list, and
;; <AtpListener> finishes it.
.proc AwaitRequest
    lsl.w #2,d2
    lea [AtpVariable::WAITING,a2,d2.w],a3
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    NextWaiting:
    tst.l [a3]
    beq AtEnd
    movea.l [a3],a3
    bra NextWaiting
    AtEnd:
    move.l a0,[a3]
.endproc

;; Takes the parameter block out of the driver's requests, without finishing it, and starts the next one.
;; In: a0 = the parameter block, a2 = <AtpVariable>, (a7) = the status register, interrupts are off
.proc TakeRequest
    movea.l [AtpVariable::ENTRY,a2],a1
    bclr #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    move.l [a0],[DeviceEntry::FIRST_REQUEST,a1]
    bne LastSet
    clr.l [DeviceEntry::LAST_REQUEST,a1]
    LastSet:
    clr.l [a0]
    move.l [DeviceEntry::FIRST_REQUEST,a1],d0
    beq NoMore
    movea.l d0,a0
    moveq #0,d0
    bset #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    move [a7]+,sr
    bra.w ControlAtp
    NoMore:
    move [a7]+,sr
    rts
.endproc

;; Sends an answer: <AtpControl::SEND_ANSWER>. For a request that must be done exactly once, the call isn't finished
;; before the other side says that it has the answer, or that takes too long.
.proc SendAnswer
    movea.l [AtpAnswer::BUFFERS,a0],a1

    ; D1 has the socket in its high word, and how many packets are still to be sent in the low one.
    swap d1
    move.w #ERROR_SEQUENCE_NUMBER,d0
    move.b [AtpAnswer::COUNT,a0],d1
    beq AllSent
    cmpi.b #MOST_ANSWERS,d1
    bhi GoToEnd
    bsr.w GetPacket
    bne GoToEnd
    st [AtpPacket::SEQUENCE,a3]
    NextPacket:
    lea [AtpPacket::CONTROL,a3],a3
    moveq #ATP_ANSWER - 256,d0
    subq.b #1,d1
    bne SetControl
    or.b [AtpAnswer::FLAGS,a0],d0
    SetControl:
    move.b d0,[a3]+
    addq.b #1,[a3]+
    move.w [AtpAnswer::ID,a0],[a3]+
    move.w [a1]+,d0
    move.l [a1]+,d2
    move.w #$FFFF,[a1]+
    move.l [a1]+,[a3]+
    lea [-AtpPacket::SIZE,a3],a3
    swap d1
    bsr.w SendAtpPacket
    cmpi.w #ERROR_LONG_DATAGRAM,d0
    beq Failed
    swap d1
    tst.b d1
    bne NextPacket
    bsr.w FreePacket

    ; The rest of the buffers isn't a part of the answer yet: <AddAnswer> may send it later.
    AllSent:
    swap d1
    move.b [AtpAnswer::PLACES,a0],d2
    sub.b [AtpAnswer::COUNT,a0],d2
    beq FindOnce
    NextRest:
    clr.w [AnswerBuffer::RECEIVED,a1]
    adda.w #AnswerBuffer::SIZE,a1
    subq.b #1,d2
    bne NextRest
    FindOnce:
    move.w [AtpAnswer::ID,a0],d0
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    bsr FindReply
    bne.w AddAnswer::NoError
    move.l a0,[AtpReply::CALL,a1]
    clr.b [AtpReply::AGE,a1]
    bra.w TakeRequest
    Failed:
    bsr.w FreePacket
    GoToEnd:
    bra.w CloseAtpSocket::End
.endproc

;; Finds the <AtpReply> for a request.
;; In: a2 = <AtpVariable>, d0 = its transaction ID, a word, d1 = the socket that it came to, a byte, d3 = who sent it
;; Out: zero = set if there is one, a1 = the reply, d2 = changed
;; Keeps: d0-d1, d3-d7, a0, a2-a7
.proc FindReply
    lea [AtpVariable::REPLIES,a2],a1
    moveq #REPLY_PLACES - 1,d2
    NextReply:
    cmp.b [a1],d1
    bne Other
    addq.w #AtpReply::ADDRESS,a1
    bsr CompareAddress
    subq.w #AtpReply::ADDRESS,a1
    bne Other
    cmp.w [AtpReply::ID,a1],d0
    beq Done
    Other:
    adda.w #AtpReply::SIZE,a1
    dbf d2,NextReply
    Done:
    rts
.endproc

;; Compares two addresses of a network, a node and a socket. A network of 0 is the same as any.
;; In: a1 = one, d3 = the other
;; Out: zero = set if they are the same
;; Keeps: d0-d7, a0-a7
.proc CompareAddress
    cmp.l [a1],d3
    beq Done
    cmp.w [2,a1],d3
    bne Done
    tst.w [a1]
    beq Done
    move.l d3,-[a7]
    tst.w [a7]+
    addq.w #2,a7
    Done:
    rts
.endproc

;; Sends one more packet of an answer: <AtpControl::ADD_ANSWER>. For a request that must be done exactly once, it goes
;; into the answer that is kept. If it is too long, the <AtpPacket> isn't given back: a mistake.
.proc AddAnswer
    move.w #ERROR_SEQUENCE_NUMBER,d0
    move.b [AtpAnswer::COUNT,a0],d2
    cmpi.b #MOST_ANSWERS,d2
    bcc SendAnswer::GoToEnd
    bsr.w GetPacket
    bne SendAnswer::GoToEnd
    moveq #ERROR_LONG_DATAGRAM,d0
    cmpi.w #MOST_ATP_BYTES,[AtpAnswer::LENGTH,a0]
    bhi SendAnswer::GoToEnd
    lea [AtpPacket::CONTROL,a3],a3
    moveq #ATP_ANSWER - 256,d0
    or.b [AtpAnswer::FLAGS,a0],d0
    move.b d0,[a3]+
    move.b d2,[a3]+
    move.w [AtpAnswer::ID,a0],[a3]+
    bsr.w FillRequest::AddData
    bsr.w SendAtpPacket
    bsr.w FreePacket
    move.w [AtpAnswer::ID,a0],d0
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    bsr FindReply
    bne NoError

    ; A3 becomes the <AnswerBuffer> in the call that sent the first packets.
    movea.l [AtpReply::CALL,a1],a3
    move.w #ERROR_NO_ANSWER_YET,d0
    move.l a3,d2
    beq Restore
    move.b [AtpAnswer::FLAGS,a0],d2
    or.b d2,[AtpAnswer::FLAGS,a3]
    clr.w d2
    move.b [AtpAnswer::COUNT,a0],d2
    lea [AtpAnswer::COUNT,a3],a3
    cmp.b [a3],d2
    blt Counted ; The call counts as many packets as the highest number needs.
    move.b d2,[a3]
    addq.b #1,[a3]
    Counted:
    movea.l -[a3],a3
    mulu #AnswerBuffer::SIZE,d2
    adda.w d2,a3
    move.w [AtpAnswer::LENGTH,a0],[a3]+
    move.l [AtpAnswer::DATA,a0],[a3]+
    move.w #$FFFF,[a3]+
    move.l [AtpAnswer::USER_BYTES,a0],[a3]
    clr.b [AtpReply::AGE,a1]
    NoError:
    clr.w d0
    Restore:
    move [a7]+,sr
    GoToEnd:
    bra.w CloseAtpSocket::End
.endproc

;; Sends a request: <AtpControl::SEND_REQUEST>. <AtpListener> or <WatchTransactions> finishes the call.
.proc SendRequest
    move.w #ERROR_MANY_REQUESTS,d0
    moveq #ATP_PLACES - 1,d2
    NextPlace:
    tst.b [AtpVariable::REQUEST_SOCKETS,a2,d2.w]
    dbeq d2,NextPlace
    bne AddAnswer::GoToEnd
    moveq #ERROR_LONG_DATAGRAM,d0
    cmpi.w #MOST_ATP_BYTES,[AtpRequest::LENGTH,a0]
    bhi AddAnswer::GoToEnd
    clr.b d1
    bsr.w GetPacket
    bne AddAnswer::GoToEnd
    lea [AtpListener,pc],a1
    move.l a1,[AtpPacket::LISTENER,a3]
    move.w #MppControl::OPEN_SOCKET,d0
    bsr.w CallMpp
    beq SocketOpen
    bsr.w FreePacket
    bra AddAnswer::GoToEnd
    SocketOpen:
    move.b [AtpPacket::SOCKET,a3],d1

    ; A bit for each packet that is wanted.
    lea [AtpRequest::FLAGS,a0],a1
    bclr #ATP_END_BIT,[a1]
    clr.b -[a1]
    move.b [AtpRequest::COUNT,a0],d0
    beq MissingSet
    subq.b #1,d0
    NextBit:
    bset d0,[a1]
    subq.b #1,d0
    bpl NextBit
    MissingSet:
    clr.b [AtpRequest::RECEIVED,a0]
    lsl.w #2,d2
    move.l a0,[AtpVariable::REQUESTS,a2,d2.w]
    lsr.w #1,d2
    lea [AtpVariable::NEXT_ID,a2],a1
    move.w [a1],[AtpVariable::REQUEST_IDS,a2,d2.w]
    move.w [a1],[AtpRequest::ID,a0]
    bset #ATP_ID_VALID_BIT,[AtpRequest::FLAGS,a0]
    addq.w #1,[a1]
    lsr.w #1,d2
    move.b d1,[AtpVariable::REQUEST_SOCKETS,a2,d2.w]
    lea [AtpVariable::SECONDS_LEFT,a2,d2.w],a1

    ; <WatchTransactions> leaves the request alone until it is sent.
    clr.b [a1]
    lsl.w #1,d2
    bsr.w FillRequest
    bsr SendAtpPacket
    bsr.w FreePacket
    move.b [AtpRequest::SECONDS,a0],[a1]
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    bra.w TakeRequest
.endproc

;; Sends a packet, and goes on when it is out.
;; In: a3 = the <AtpPacket>, with <AtpPacket::CONTROL> on, d0 = how many bytes of data, a word, d1 = the socket that
;;   sends it, a byte, d2 = their address, d3 = to whom it goes, a0 = the call, for <ATP_CHECKSUM_BIT>
;; Out: d0 = the result, a word, a2 = <AtpVariable>
;; Keeps: d1-d3, a0-a1, a3
.proc SendAtpPacket
    movem.l a0-a1,-[a7]
    btst #ATP_CHECKSUM_BIT,[AtpRequest::FLAGS,a0]
    sne [AtpPacket::CHECKSUM,a3]
    andi.b #~7 & $FF,[AtpPacket::CONTROL,a3]

    ; The parts.
    lea [AtpPacket::PARTS,a3],a1
    move.l a1,[AtpPacket::LISTENER,a3]
    addq.w #2,a1
    lea [AtpPacket::HEADERS,a3],a0
    move.l a0,[a1]+
    move.b #ATP_TYPE,[DatagramHeader::TYPE,a0]
    addq.w #DatagramHeader::TO_NETWORK,a0

    ; Network, node and socket have others between them in the header, which are filled in later.
    move.l d3,[a0]+
    move.w d3,[a0]+
    move.b d3,[a0]
    move.w #AtpHeader::SIZE,[a1]+
    lea [AtpPacket::CONTROL,a3],a0
    move.l a0,[a1]+
    move.w d0,[a1]+
    move.l d2,[a1]+
    clr.w [a1]+
    movem.l [a7]+,a0-a1
    move.w #MppControl::WRITE_DATAGRAM,d0
.endproc

;; Calls the driver .MPP without waiting, returns to the caller's caller, and goes on with the caller when the call is
;; done.
;; In: a3 = the <AtpPacket>, d0 = one of <MppControl>, a word, d1 = the socket, a byte
;; Out: d0 = the result, a word, zero = set for 0, a2 = <AtpVariable>
;; Keeps: d1-d3, a0-a1, a3
.proc CallMpp
    movem.l d1-d3/a0-a1,[AtpPacket::REGISTERS,a3]
    move.l [a7]+,[AtpPacket::CALLER,a3]
    lea [MppDone,pc],a0
    move.l a0,[IoParam::COMPLETION,a3]
    movea.l a3,a0
    move.b d1,[AtpPacket::SOCKET,a0]
    move.w d0,[AtpPacket::CODE,a0]
    Trap Control, ASYNCHRONOUS
    rts
.endproc

;; Goes on with the caller of <CallMpp>.
;; In: a0 = the <AtpPacket>, d0 = the result, a word
.proc MppDone
    movea.l a0,a3
    move.l [AtpPacket::CALLER,a0],-[a7]
    movem.l [AtpPacket::REGISTERS,a0],d1-d3/a0-a1
    movea.l [ABusVars].w,a2
    movea.l [MppVariable::ATP,a2],a2
    tst.w d0
    rts
.endproc

;; Writes a request's header into a packet.
;; In: a0 = the <AtpRequest>, a2 = <AtpVariable>, a3 = the <AtpPacket>, d2 = twice the request's place, a word
;; Out: d0-d3 = what <SendAtpPacket> needs, but for D1
;; Keeps: d1, d4-d7, a0-a7
.proc FillRequest
    lea [AtpPacket::CONTROL,a3],a3
    moveq #ATP_REQUEST,d0
    or.b [AtpRequest::FLAGS,a0],d0
    bclr #ATP_END_BIT,d0
    move.b d0,[a3]+
    move.b [AtpRequest::MISSING,a0],[a3]+
    move.w [AtpVariable::REQUEST_IDS,a2,d2.w],[a3]+
    move.l [AtpRequest::ADDRESS,a0],d3

    ;; Adds the program's bytes to a packet's header.
    ;; In: a0 = the call, a3 = <AtpPacket::USER_BYTES> in the packet
    ;; Out: d0 = how many bytes of data there are, a word, d2 = their address, a3 = the <AtpPacket>
    AddData:
    move.l [AtpRequest::USER_BYTES,a0],[a3]
    move.w [AtpRequest::LENGTH,a0],d0
    move.l [AtpRequest::DATA,a0],d2
    suba.w #AtpPacket::USER_BYTES,a3
    rts
.endproc

;; The driver's task, once a second: sends requests again that have no answer yet, or ends them, and frees the
;; <AtpReply>s of those that are too old.
;; In: a0 = the <Task>
.proc WatchTransactions
    move.w #TICKS_IN_SECOND,[Task::COUNT,a0]
    lea [-AtpVariable::TASK,a0],a2
    bsr.w GetPacket
    bne CheckReplies
    moveq #ATP_PLACES,d2
    NextRequest:
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    CheckRequest:
    subq.w #1,d2
    bmi RequestsDone
    move.b [AtpVariable::REQUEST_SOCKETS,a2,d2.w],d1
    beq CheckRequest
    lea [AtpVariable::SECONDS_LEFT,a2,d2.w],a1
    tst.b [a1]
    beq CheckRequest
    subq.b #1,[a1]
    bne CheckRequest
    move.w d2,d3
    lsl.w #2,d3
    movea.l [AtpVariable::REQUESTS,a2,d3.w],a0
    cmpi.b #TRY_FOREVER,[AtpRequest::TRIES,a0]
    beq SendAgain
    subq.b #1,[AtpRequest::TRIES,a0]
    bcs TooOften
    SendAgain:
    move.b [AtpRequest::SECONDS,a0],[a1]
    movea.w d2,a1
    lsl.w #1,d2
    bsr FillRequest
    move [a7]+,sr
    bsr.w SendAtpPacket
    move.w a1,d2
    bra NextRequest
    TooOften:
    move [a7]+,sr
    clr.b [AtpVariable::REQUEST_SOCKETS,a2,d2.w]
    move.w #MppControl::CLOSE_SOCKET,d0
    bsr.w CallMpp
    move.w #ERROR_REQUEST_FAILED,d0
    bsr.w FinishCall
    bra NextRequest
    RequestsDone:
    move [a7]+,sr
    bsr.w FreePacket
    CheckReplies:
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    moveq #REPLY_PLACES,d2
    lea [AtpVariable::REPLIES,a2],a3
    NextReply:
    subq.w #1,d2
    bmi RepliesDone
    tst.b [a3]+
    beq Kept
    addq.b #1,[a3]
    cmpi.b #REPLY_SECONDS,[a3]
    bne Kept
    movea.l [AtpReply::CALL - AtpReply::AGE,a3],a0
    clr.b [AtpReply::SOCKET - AtpReply::AGE,a3]
    move.l a0,d0
    beq Kept
    move.w #ERROR_NO_RELEASE,d0
    bsr FinishCall
    Kept:
    adda.w #AtpReply::SIZE - AtpReply::AGE,a3
    bra NextReply
    RepliesDone:
    move [a7]+,sr
    rts
.endproc

;; Finishes a program's call: sets the result and calls the completion routine.
;; In: a0 = the parameter block, d0 = the result, a word
;; Keeps: d1-d3, a0-a3
.proc FinishCall
    move.w d0,[IoParam::RESULT,a0]
    movem.l d1-d3/a0-a3,-[a7]
    move.l [IoParam::COMPLETION,a0],d1
    beq NoRoutine
    movea.l d1,a1
    tst.w d0
    jsr [a1]
    NoRoutine:
    movem.l [a7]+,d1-d3/a0-a3
    rts
.endproc

;; Ends a request that a program has sent, by its ID: <AtpControl::END_REQUEST>.
;; In: a0 = the parameter block, d3 = to whom the request went
.proc CancelRequest
    move.w [AtpAnswer::ID,a0],d1
    moveq #ATP_PLACES - 1,d2
    NextRequest:
    tst.b [AtpVariable::REQUEST_SOCKETS,a2,d2.w]
    beq Other
    move.w d2,d0
    lsl.w #1,d0
    cmp.w [AtpVariable::REQUEST_IDS,a2,d0.w],d1
    bne Other
    lsl.w #1,d0
    movea.l [AtpVariable::REQUESTS,a2,d0.w],a0
    lea [AtpRequest::ADDRESS,a0],a1
    bsr.w CompareAddress
    beq Found
    Other:
    dbf d2,NextRequest
    NoTransaction:
    move.w #ERROR_NO_TRANSACTION,d0
    bra.w CloseAtpSocket::End
    Found:
    bsr.w GetPacket
    bne.w CloseAtpSocket::End
    move.b [AtpVariable::REQUEST_SOCKETS,a2,d2.w],d1
    clr.b [AtpVariable::REQUEST_SOCKETS,a2,d2.w]
    move.w #MppControl::CLOSE_SOCKET,d0
    bsr.w CallMpp
    bsr.w FreePacket
    move.w #ERROR_REQUEST_ENDED,d0
    bsr FinishCall
    GoToDone:
    bra.w CloseAtpSocket::CallDone
.endproc

;; Gives up the answer that is kept for a request: <AtpControl::FORGET_ANSWER>.
.proc ForgetAnswer
    move.w [AtpAnswer::ID,a0],d0
    bsr.w FindReply
    bne CancelRequest::NoTransaction
    movea.l [AtpReply::CALL,a1],a0
    clr.b [a1]
    move.l a0,d0
    beq Done
    clr.w d0
    bsr.w FinishCall
    Done:
    bra CancelRequest::GoToDone
.endproc

;; Skips the rest of a packet for a routine that <AtpListener> has called, and returns to <AtpListener>'s caller.
.proc SkipTwo
    clr.w d3
    addq.w #4,a7 ; The packet's place.
    jmp [REST_OF_PACKET,a4]
.endproc

;; <AtpListener>'s part for a request: reads its data into the buffer of the first call that waits for one.
;; In: d2 = <AtpHeader::CONTROL>, a byte, d0 = the socket, a byte, a5 = <AtpVariable>, (a7) = the packet's place, a
;;   long, which it takes; a0-a2, a4, d1 = as <AtpListener> gets them
.proc TakeAtpRequest
    add.b d2,d2
    bpl SkipTwo
    moveq #ATP_PLACES - 1,d2
    NextSocket:
    cmp.b [AtpVariable::SOCKETS,a5,d2.w],d0
    dbeq d2,NextSocket
    bne SkipTwo
    lsl.w #2,d2
    movea.l [AtpVariable::WAITING,a5,d2.w],a5
    move.l a5,d0
    beq ReadIt
    move.w [AtpAnswer::LENGTH,a5],d3
    movea.l [AtpAnswer::DATA,a5],a3
    ReadIt:
    jsr [REST_OF_PACKET,a4]
    bsr.w CheckDatagram
    movea.l [a7]+,a3
    beq.w RequestRead
    ListenerDone:
    rts
    ToSkip:
    bra SkipTwo
.endproc

;; <AtpListener>'s part for a release: finishes the call that sent the answer.
;; In: d0 = the socket, a byte, a5 = <AtpVariable>, (a7) = the packet's place, a long, which it takes; a0-a2, a4,
;;   d1 = as <AtpListener> gets them
.proc TakeRelease
    move.b d0,d2
    movea.l [a7]+,a3
    jsr [REST_OF_PACKET,a4]
    bsr.w CheckDatagram
    bne TakeAtpRequest::ListenerDone
    move.l d1,d3
    move.w [AtpHeader::ID - AtpHeader::SIZE,a3],d0
    move.b d2,d1
    movea.l [MppVariable::ATP,a2],a2
    bsr.w FindReply
    bne TakeAtpRequest::ListenerDone
    clr.b [a1]
    move.l [AtpReply::CALL,a1],d0
    beq TakeAtpRequest::ListenerDone
    movea.l d0,a0
    move.l -[a3],[AtpAnswer::USER_BYTES,a0]
    clr.w d0
    bra.w FinishCall
.endproc

;; The listener of the driver's sockets.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, a3 = after the datagram's header, a4 = the routines that read a packet,
;;   d1 = how many bytes there are yet, a word
.proc AtpListener
    moveq #AtpHeader::SIZE,d3
    subq.w #1,a3 ; The header starts at an even address, over the datagram's type.
    jsr [a4]
    CheckRead:
    bne TakeAtpRequest::ListenerDone
    movea.l [MppVariable::ATP,a2],a5
    move.l a3,-[a7]
    subq.w #AtpHeader::SIZE,a3
    move.b [-2,a3],d0
    move.b [a3]+,d2
    bpl TakeAtpRequest
    add.b d2,d2
    bmi TakeRelease

    ; An answer. Which request is it for?
    moveq #ATP_PLACES - 1,d2
    NextRequest:
    cmp.b [AtpVariable::REQUEST_SOCKETS,a5,d2.w],d0
    dbeq d2,NextRequest
    bne TakeAtpRequest::ToSkip
    lsl.w #2,d2
    movea.l [AtpVariable::REQUESTS,a5,d2.w],a5
    move.b [a3],d3
    cmp.b [AtpRequest::COUNT,a5],d3
    bcc TakeAtpRequest::ToSkip

    ; Its <AnswerBuffer>, by its number.
    asl.w #2,d3
    move.w d3,d0
    add.w d0,d3
    add.w d0,d3
    movea.l [AtpRequest::BUFFERS,a5],a3
    adda.w d3,a3
    move.w [a3]+,d3
    movea.l [a3]+,a3
    jsr [REST_OF_PACKET,a4]
    bsr.w CheckDatagram
    movea.l [a7]+,a3
    bne CheckRead
    movea.l [MppVariable::ATP,a2],a2
    movea.l [AtpVariable::REQUESTS,a2,d2.w],a0
    lea [AtpRequest::ADDRESS,a0],a1
    exg d1,d3
    bsr.w CompareAddress
    exg d1,d3
    bne CheckRead

    ; Is it for the same transaction, and of a packet that there can be?
    lsr.w #1,d2
    move.l -[a3],d1
    move.w -[a3],d0
    cmp.w [AtpVariable::REQUEST_IDS,a2,d2.w],d0
    bne CheckRead
    move.b -[a3],d0
    cmpi.b #MOST_ANSWERS - 1,d0
    bhi CheckRead
    ext.w d0
    mulu #AnswerBuffer::SIZE,d0
    movea.l [AtpRequest::BUFFERS,a0],a1
    adda.w d0,a1
    move.w [a1],d0
    addq.w #AnswerBuffer::RECEIVED,a1
    sub.w d3,d0
    move.w d0,[a1]+
    move.l d1,[a1]+

    ; It isn't missing any more. After the last one no others are.
    lea [AtpRequest::MISSING,a0],a1
    move.b [a3],d3
    subq.w #1,a3
    bclr d3,[a1]
    beq AnswerNoted
    addq.b #1,[AtpRequest::RECEIVED,a0]
    moveq #ATP_END_BIT,d1
    btst d1,[a3]
    beq AnswerNoted
    NextBit:
    bclr d3,[a1]
    addq.b #1,d3
    cmpi.b #MOST_ANSWERS,d3
    bne NextBit
    bset d1,[AtpRequest::FLAGS,a0]
    AnswerNoted:
    move.b [-2,a3],d1
    btst #ATP_SEND_STATUS_BIT,[a3]
    beq CheckAll

    ; It asks which packets are missing: sends the request again.
    bsr.w GetPacket
    bne CheckAll
    movea.w d2,a1
    bsr.w FillRequest
    bsr LetSccIn
    bsr.w SendAtpPacket
    bsr.w FreePacket
    move.w a1,d2
    CheckAll:
    tst.b [AtpRequest::MISSING,a0]
    bne LetSccIn::Done

    ; All have come. A request that must be done exactly once is released.
    bsr.w GetPacket
    bne LetSccIn::Done
    move.w [AtpVariable::REQUEST_IDS,a2,d2.w],[AtpPacket::ID,a3]
    lsr.w #1,d2
    clr.b [AtpVariable::REQUEST_SOCKETS,a2,d2.w]
    bsr LetSccIn
    btst #ATP_ONCE_BIT,[AtpRequest::FLAGS,a0]
    beq CloseIt
    move.l [AtpRequest::ADDRESS,a0],d3
    move.b #ATP_RELEASE,[AtpPacket::CONTROL,a3]
    clr.w d0
    bsr.w SendAtpPacket
    CloseIt:
    move.w #MppControl::CLOSE_SOCKET,d0
    bsr.w CallMpp
    bsr.w FreePacket
    clr.w d0
    bra.w FinishCall
.endproc

;; Lets the SCC's interrupts through again, in a routine that has read its packet.
;; Keeps: d0-d7, a0-a7
.proc LetSccIn
    move.l a1,-[a7]
    movea.l [ABusVars].w,a1
    move [MppVariable::STATUS_REGISTER,a1],sr
    movea.l [a7]+,a1
    Done:
    rts
.endproc

;; Goes on with a request whose data has been read.
;; In: a2 = <MppVariable>, a3 = after the request's header, d1 = who sent it, d2 = four times the socket's place, a
;;   word, d3 = how much of the buffer is left, a word
.proc RequestRead
    movea.l [MppVariable::ATP,a2],a2
    movea.l -[a3],a1
    move.w -[a3],d0
    btst #ATP_ONCE_BIT,[-2,a3]
    beq ToGive

    ; It must be done exactly once: is it the first time that it comes?
    movem.l d0-d4/a1/a3,-[a7]
    move.l d1,d3
    move.b [-4,a3],d1
    move.w d2,d4
    bsr.w FindReply
    beq Again
    tst.l [AtpVariable::WAITING,a2,d4.w]
    beq NotAgain

    ; Makes an <AtpReply>, if there is a place.
    lea [AtpVariable::REPLIES,a2],a1
    moveq #REPLY_PLACES - 1,d2
    NextPlace:
    tst.b [a1]
    beq PlaceFound
    adda.w #AtpReply::SIZE,a1
    dbf d2,NextPlace
    movem.l [a7]+,d0-d4/a1/a3
    rts
    PlaceFound:
    move.b d1,[a1]+
    clr.b [a1]+
    move.l d3,[a1]+
    move.w d0,[a1]+
    clr.l [a1]+
    NotAgain:
    movem.l [a7]+,d0-d4/a1/a3
    ToGive:
    bra Give

    ; The answer has been sent: sends the packets again that are missing. D1 has the socket in its high word and a bit
    ; for each packet that is wanted.
    Again:
    movea.l a1,a0
    movem.l [a7]+,d0-d4/a1/a3
    move.l d1,d3
    move.b [-4,a3],d1
    clr.b [AtpReply::AGE,a0]
    move.l [AtpReply::CALL,a0],d2
    beq Done
    swap d1
    move.b -[a3],d1
    movea.l d2,a0
    movea.l [AtpAnswer::BUFFERS,a0],a1
    move.w d0,d2
    bsr.w GetPacket
    bne Done
    move.b #ATP_ANSWER,[AtpPacket::CONTROL,a3]
    st [AtpPacket::SEQUENCE,a3]
    move.w d2,[AtpPacket::ID,a3]
    bsr.w LetSccIn
    NextPacket:
    addq.b #1,[AtpPacket::SEQUENCE,a3]
    move.b [AtpPacket::SEQUENCE,a3],d0
    sub.b [AtpAnswer::COUNT,a0],d0
    bge.w FreePacket
    addq.b #1,d0
    bne NotLast
    move.b [AtpAnswer::FLAGS,a0],d0
    or.b d0,[AtpPacket::CONTROL,a3]
    NotLast:
    move.w [a1]+,d0
    move.l [a1]+,d2
    addq.w #AnswerBuffer::USER_BYTES - AnswerBuffer::RECEIVED,a1
    move.l [a1]+,[AtpPacket::USER_BYTES,a3]
    lsr.w #1,d1
    bcc NextPacket
    tst.w [AnswerBuffer::RECEIVED - AnswerBuffer::SIZE,a1]
    beq NextPacket
    swap d1
    bsr.w SendAtpPacket
    swap d1
    bra NextPacket
    Done:
    rts

    ; Gives it to the first call that waits, if it takes requests from there.
    Give:
    move.l [AtpVariable::WAITING,a2,d2.w],-[a7]
    movea.l [a7]+,a0
    beq Done
    move.l a1,[AtpAnswer::USER_BYTES,a0]
    move.b -[a3],[AtpAnswer::COUNT,a0]
    move.w d0,[AtpAnswer::ID,a0]
    lea [AtpAnswer::FLAGS,a0],a1
    move.b -[a3],[a1]+
    move.l d1,[a1]
    lea [AtpVariable::TAKES_FROM,a2,d2.w],a3
    cmpm.w [a1]+,[a3]+
    beq NetworkRight
    tst.w [-2,a3]
    bne Done
    NetworkRight:
    moveq #2,d0
    NextByte:
    cmpm.b [a1]+,[a3]+
    beq ByteRight
    tst.b [-1,a3]
    bne Done
    ByteRight:
    subq.w #1,d0
    bne NextByte
    sub.w d3,[a1]
    move.l [a0],[AtpVariable::WAITING,a2,d2.w]
    bra.w FinishCall
.endproc

;; Checks a datagram that has been read, and finds who sent it.
;; In: a2 = <MppVariable>, a3 = after the data, zero = clear if it couldn't be read, d0 = 0 in its second byte
;; Out: zero = set if it is right, d0 = 0 for that, a word, d1 = its sender's network, node and socket, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc CheckDatagram
    bne Done

    ; D1 is the sender's node, and D0 its socket, if the header is a short one.
    moveq #0,d1
    lea [MppVariable::FROM,a2],a0
    move.b [MppVariable::CHECKSUM + 1,a2],d0
    move.b [a0]+,d1
    subq.b #1,[a0]+
    beq Short
    movem.l d2-d4,-[a7]

    ; A long header has a checksum: that of the header's rest, whose last byte, <ATP_TYPE>, <AtpListener> has written
    ; over, of <AtpHeader> there, and of the data.
    move.w [a0]+,d1
    move.w [a0]+,d4
    beq NoSum
    moveq #DatagramHeader::TYPE - DatagramHeader::TO_NETWORK,d2
    clr.w d3
    bsr AddToSum
    addq.w #3,d3
    rol.w #1,d3
    moveq #AtpHeader::SIZE,d2
    bsr AddToSum
    andi.w #DATAGRAM_LENGTH_MASK,d1
    subi.w #DatagramHeader::SIZE - DatagramHeader::LENGTH + AtpHeader::SIZE,d1
    beq DataSummed
    movea.l a3,a0
    suba.w d1,a0
    move.w d1,d2
    bsr AddToSum
    DataSummed:
    tst.w d3
    bne Compare
    subq.w #1,d3
    Compare:
    cmp.w d4,d3
    NoSum:
    movem.l [a7]+,d2-d4
    bne Done
    move.l [MppVariable::FROM_NETWORK,a2],d1
    move.b [MppVariable::TO_NODE + 1,a2],d1
    move.b [MppVariable::TO_NODE + 3,a2],d0
    Short:
    lsl.w #8,d1
    move.b d0,d1
    clr.w d0
    Done:
    rts
.endproc

;; Adds bytes to a datagram's checksum: each is added, and then the sum is shifted around by one bit.
;; In: a0 = the bytes, d2 = how many, a word, d3 = the sum, a word, d0's second byte = 0
;; Out: d3 = the sum, a word, a0 = after them, d2 = 0, a word, d0 = changed
;; Keeps: d1, d4-d7, a1-a7
.proc AddToSum
    move.b [a0]+,d0
    add.w d0,d3
    rol.w #1,d3
    subq.w #1,d2
    bne AddToSum
    rts
.endproc

;; Finds an <AtpPacket> that isn't used.
;; In: a2 = <AtpVariable>
;; Out: d0 = 0, or <ERROR_ATP_BUSY>, a word, zero = set for 0, a3 = the packet
;; Keeps: d1-d7, a0-a2, a4-a7
.proc GetPacket
    movea.l [PortBInput].w,a3
    move.w [DeviceEntry::REFERENCE,a3],d0
    lea [AtpVariable::PACKET_1,a2],a3
    tst.w [AtpPacket::IN_USE,a3]
    beq Found
    lea [AtpVariable::PACKET_2,a2],a3
    tst.w [AtpPacket::IN_USE,a3]
    beq Found
    lea [AtpVariable::PACKET_3,a2],a3
    tst.w [AtpPacket::IN_USE,a3]
    beq Found
    move.w #ERROR_ATP_BUSY,d0
    rts
    Found:
    move.w d0,[AtpPacket::IN_USE,a3]
    clr.w d0
    rts
.endproc

;; Gives an <AtpPacket> back.
;; In: a3 = the packet
;; Keeps: d0-d7, a0-a7
.proc FreePacket
    clr.w [AtpPacket::IN_USE,a3]
    rts
.endproc
