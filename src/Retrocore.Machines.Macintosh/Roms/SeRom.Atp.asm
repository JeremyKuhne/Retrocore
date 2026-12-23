; retrocore: style=strict
;; Macintosh SE ROM: AppleTalk's transactions ($4324A2-$433121)
;;
;; The driver .ATP, resource 'DRVR' 10, for the AppleTalk Transaction Protocol. A program sends a request to a socket
;; and gets an answer of up to 8 packets, and the driver asks again for those that are lost. The other side opens a
;; socket, waits for requests, and sends answers. For a request that must be done exactly once, it keeps the answer
;; until the first side releases it.
;;
;; The packets go through the driver .MPP (PlusRom.Mpp.asm). This driver calls it with one of five <AtpPacket>s, and
;; goes on when that is done: <CallMpp> returns to its caller only then, and to its caller's caller at once.
;;
;; The driver's calls stay unfinished for long, so it keeps their parameter blocks in lists of its own, and tells the
;; Device Manager that it can have the next one (<TakeRequest>).
;;
;; The Macintosh Plus's ROM has places for fewer calls and sockets, and always opens a socket for a request. Here a
;; program can send several from a socket of its own (<SendRequestFrom>).
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls and the records, and Volume V (INSIDEMAC5) the new
;; calls.

;; The driver's variables, as offsets from <MppVariable::ATP>. There are <ATP_PLACES> places for the driver's own
;; requests, and <ATP_SOCKETS> for sockets.
.enum AtpVariable
    ;; <ATP_PLACES>, <ATP_SOCKETS>, <REPLY_PLACES> and <PACKET_PLACES>: bytes. Nothing uses them.
    PLACES = 0
    ;; For each of the driver's own requests, the socket that waits for its answer, or 0 for a free place: bytes.
    REQUEST_SOCKETS = 4
    ;; Their parameter blocks.
    REQUESTS = $10
    ;; How many seconds there are until each is sent again, or 0: bytes.
    SECONDS_LEFT = $40
    ;; The sockets that are open for requests of others, or 0: bytes.
    SOCKETS = $4C
    ;; For each, the first of the calls that wait for a request, or 0.
    WAITING = $6C
    ;; For each, the first of the calls that have sent a request from it and wait for the answer, or 0.
    SENT = $EC
    ;; For each, the address that it takes requests from, with 0 for any network, node or socket.
    TAKES_FROM = $16C
    ;; The <REPLY_PLACES> <AtpReply>s.
    REPLIES = $1EC
    ;; The driver's <DeviceEntry>.
    ENTRY = $2AC
    ;; The next request's transaction ID: a word.
    NEXT_ID = $2B0
    ;; The <Task> that runs once a second, <WatchTransactions>.
    TASK = $2B2
    ;; The <PACKET_PLACES> <AtpPacket>s.
    PACKETS = $2C0
    ;; <WATCHING_BIT>: a byte.
    WATCHING = $4C8
    ;; The processor's speed, <TimeDBRA> divided by 100, or 5 for a ROM that hasn't measured it: a byte.
    SPEED = $4C9
    ;; How many requests can wait for an answer at one socket of a program's, for this speed: a word.
    MOST_SENT = $4CA
    ;; How many bytes the variables have.
    SIZE = $4CC
.endenum

;; Of <AtpVariable::WATCHING>, set while <WatchTransactions> works.
WATCHING_BIT = 7

;; How many of the driver's own requests there can be, and how many sockets.
ATP_PLACES = 12
ATP_SOCKETS = 32

;; How many <AtpReply>s and <AtpPacket>s there are, how many packets an answer has at the most, and how many bytes one
;; has of a program's.
REPLY_PLACES = 16
PACKET_PLACES = 5
MOST_ANSWERS = 8
MOST_ATP_BYTES = 578

;; <AtpVariable::SPEED> of a processor at 7.8 MHz that hasn't been measured.
USUAL_SPEED = 5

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
    ;; A bit for each packet of the answer that is missing yet. <SendRequestFrom> first gets its socket here.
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
    ;; For <SendRequestFrom>, how many seconds there are until it is sent again: a byte.
    ;; Also: intBuff (INSIDEMAC5)
    SECONDS_LEFT = $30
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
    ;; For <AtpControl::END_AWAIT> and <AtpControl::END_ANY_REQUEST>, the address of the call to end.
    ;; Also: aKillQEl (INSIDEMAC5)
    CALL = $2C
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
    ;; Sends a request from a socket of the program's, and waits for the answer.
    ;; Also: PNSendRequest (INSIDEMAC5)
    SEND_REQUEST_FROM = 248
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
    ;; Gives up a request that was sent with <AtpControl::SEND_REQUEST>, by its ID.
    ;; Also: relTCB (INSIDEMAC3)
    END_REQUEST = 256
    ;; Ends a call that waits for a request.
    ;; Also: PKillGetReq (INSIDEMAC5)
    END_AWAIT = 257
    ;; Gives up a request that was sent, by its call.
    ;; Also: PKillSendReq (INSIDEMAC5)
    END_ANY_REQUEST = 258
.endenum

;; The bit of <PortBUse> for this driver.
;; Also: atpLoadedBit (INSIDEMAC3)
ATP_OPEN_BIT = 4

;; The versions of the drivers .MPP and .ATP, which go into their <DeviceEntry>s.
APPLETALK_VERSION = 48
ATP_VERSION = 46

;; Holds off the interrupts that AppleTalk's own routines run in, up to level 6.
APPLETALK_HELD = $2600

    RomBlock 6, AtpDriver, MppDriver

;; The driver .ATP, from its <DriverHeader> on.
AtpDriver:
    DriverStart AtpDriver, RomDriver::CONTROLS, OpenAtp, AtpNotDone, ControlAtp, AtpNotDone, CloseAtp
    .byte 4, ".ATP", " ", ATP_VERSION, 0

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
    bne Done
    bset #ATP_OPEN_BIT,[PortBUse].w

    ; The address's high byte is 0 until <CloseMpp> sets it, for <CloseAtp> to leave the sockets.
    move.l a0,[MppVariable::ATP,a3]
    clr.b [MppVariable::ATP,a3]
    move.b #ATP_VERSION,[DeviceEntry::REQUESTS + 1,a1]
    move.w #ATP_PLACES << 8 | ATP_SOCKETS,[a0]
    move.w #REPLY_PLACES << 8 | PACKET_PLACES,[2,a0]

    ; The entry, the first ID, and the task.
    lea [AtpVariable::ENTRY,a0],a2
    move.l a1,[a2]+
    move.w [Ticks + 2].w,[a2]+

    ; How many requests a socket can have: (120 * the speed - 142) / 48, which is 14 for the Macintosh SE.
    moveq #USUAL_SPEED,d0
    movea.l [ROMBase].w,a3
    cmpi.b #TIMED_ROM_VERSION,[9,a3]
    blt SpeedKnown
    move.w [TimeDBRA].w,d0
    divu #100,d0
    SpeedKnown:
    move.b d0,[AtpVariable::SPEED,a0]
    mulu #120,d0
    subi.w #142,d0
    divu #48,d0
    move.w d0,[AtpVariable::MOST_SENT,a0]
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
    ; A program can have a routine that is called first.
    movea.l [ROMBase].w,a2
    cmpi.b #TIMED_ROM_VERSION,[9,a2]
    blt NoHook
    movea.l [XppHandle].w,a2
    move.l a2,d3
    addq.l #1,d3
    beq NoHook
    movea.l [a2],a2
    move.l [XppMaster::ATP_HOOK,a2],d3
    beq NoHook
    movea.l d3,a2
    jsr [a2]
    NoHook:
    tst.l [ABusVars].w
    bne MppOpen
    moveq #ERROR_CONTROL,d0
    GoToDone:
    bra.w CloseAtpSocket::EndWithEntry
    MppOpen:
    move.w [IoParam::CONTROL_CODE,a0],d2
    subq.w #1,d2
    bne NotKill ; <CONTROL_KILL> doesn't finish anything.
    rts
    NotKill:
    moveq #ERROR_CONTROL,d0
    subi.w #AtpControl::SEND_REQUEST_FROM - 1,d2
    blt GoToDone
    cmpi.w #AtpControl::END_ANY_REQUEST - AtpControl::SEND_REQUEST_FROM,d2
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

    ; The first six calls need a socket that is open. D2 becomes its place.
    subi.w #(AtpControl::OPEN_SOCKET - AtpControl::SEND_REQUEST_FROM) * 2,d2
    bpl Go
    move.w #ERROR_ANSWER_SOCKET,d0
    tst.b d1
    beq.w CloseAtpSocket::End
    moveq #ATP_SOCKETS - 1,d2
    NextPlace:
    cmp.b [AtpVariable::SOCKETS,a2,d2.w],d1
    dbeq d2,NextPlace
    bne.w CloseAtpSocket::End
    Go:
    move.l [AtpAnswer::ADDRESS,a0],d3
    andi.b #$3F,[AtpAnswer::FLAGS,a0] ; The packet's kind is the driver's to set.
    jmp [a3]
.endproc

;; The routines for <AtpControl>, as offsets from the driver's start. Each gets the parameter block in A0, <AtpVariable>
;; in A2, the socket's number in D1 and the address in D3, and the first six the socket's place in D2.
AtpRoutines:
    .dbyt SendRequestFrom - AtpDriver, ForgetAnswer - AtpDriver, CloseAtpSocket - AtpDriver, AddAnswer - AtpDriver
    .dbyt SendAnswer - AtpDriver, AwaitRequest - AtpDriver, OpenAtpSocket - AtpDriver, SendRequest - AtpDriver
    .dbyt CancelRequest - AtpDriver, CancelAwait - AtpDriver, CancelAnyRequest - AtpDriver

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

    ; The sockets of both kinds. Each group ends with a wait for the last call.
    moveq #ATP_PLACES,d2
    lea [AtpVariable::REQUEST_SOCKETS,a2],a0
    bsr CloseSockets
    WaitForFirst:
    tst.w [AtpPacket::RESULT,a3]
    bgt WaitForFirst
    moveq #ATP_SOCKETS,d2
    lea [AtpVariable::SOCKETS,a2],a0
    bsr CloseSockets
    WaitForSecond:
    tst.w [AtpPacket::RESULT,a3]
    bgt WaitForSecond

    ; The task. Its address has its high byte cleared.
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

    ;; Closes the sockets of a list, one after the other.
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
    moveq #ATP_SOCKETS - 1,d2
    NextPlace:
    tst.b [AtpVariable::SOCKETS,a2,d2.w]
    dbeq d2,NextPlace
    bne CloseAtpSocket::End
    bsr.w GetPacket
    bne CloseAtpSocket::End
    lea [AtpListener,pc],a1
    lsl.w #2,d2
    adda.w d2,a1
    move.l a1,[AtpPacket::LISTENER,a3]
    move.w #MppControl::OPEN_SOCKET,d0
    bsr.w CallMpp
    move.b [AtpPacket::SOCKET,a3],d1
    bsr.w FreePacket
    tst.w d0
    bne CloseAtpSocket::End
    adda.w d2,a2
    clr.l [AtpVariable::WAITING,a2]
    clr.l [AtpVariable::SENT,a2]
    move.l d3,[AtpVariable::TAKES_FROM,a2]
    suba.w d2,a2
    lsr.w #2,d2
    adda.w d2,a2
    move.b d1,[AtpVariable::SOCKETS,a2]
    suba.w d2,a2
    move.b d1,[AtpAnswer::SOCKET,a0]
    bra CloseAtpSocket::CallDone ; The socket's number is what .MPP has given it.
.endproc

;; Closes a socket for requests, with the <AtpReply>s for it: <AtpControl::CLOSE_SOCKET>. Calls that wait there are
;; forgotten, and never end.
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
    lea [AtpVariable::WAITING,a2,d2.w],a1

    ;; Adds the call to the end of a list, and starts the driver's next one.
    ;; In: a0 = the parameter block, a1 = the list, a2 = <AtpVariable>
    AddToList:
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    NextWaiting:
    tst.l [a1]
    beq AtEnd
    movea.l [a1],a1
    bra NextWaiting
    AtEnd:
    move.l a0,[a1]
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
    bset #7,[DeviceEntry::STATE,a1]
    move [a7]+,sr
    movem.l d1-d3/a0/a2-a3,-[a7]
    movea.l d0,a0
    moveq #0,d0
    bsr.w ControlAtp
    movem.l [a7]+,d1-d3/a0/a2-a3
    moveq #0,d0
    rts
    NoMore:
    move [a7]+,sr
    rts
.endproc

;; Ends a call that waits for a request: <AtpControl::END_AWAIT>.
.proc CancelAwait
    movea.l [AtpAnswer::CALL,a0],a1
    move.w #ERROR_NO_TRANSACTION & $FFFF,d0
    move.b [AtpAnswer::SOCKET,a1],d1
    beq NotFound
    moveq #ATP_SOCKETS - 1,d2
    NextSocket:
    cmp.b [AtpVariable::SOCKETS,a2,d2.w],d1
    dbeq d2,NextSocket
    bne NotFound
    asl.w #2,d2
    lea [AtpVariable::WAITING,a2,d2.w],a3
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    NextWaiting:
    move.l [a3],d3
    beq NotWaiting
    sub.l a1,d3
    and.l [Lo3Bytes].w,d3
    beq Found
    movea.l [a3],a3
    bra NextWaiting
    Found:
    move.l [a1],[a3]
    move [a7]+,sr
    movea.l a1,a0
    move.w #ERROR_REQUEST_ENDED & $FFFF,d0
    bsr.w FinishCall
    bra.w CloseAtpSocket::CallDone
    NotWaiting:
    move [a7]+,sr
    NotFound:
    bra.w CloseAtpSocket::End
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

;; Sends a request: <AtpControl::SEND_REQUEST>. <AnswerToRequest> or <WatchTransactions> finishes the call.
.proc SendRequest
    move.w #ERROR_MANY_REQUESTS,d0
    moveq #ATP_PLACES - 1,d2
    NextPlace:
    tst.b [AtpVariable::REQUEST_SOCKETS,a2,d2.w]
    dbeq d2,NextPlace
    bne AddAnswer::GoToEnd
    bsr.w PrepareRequest
    bne AddAnswer::GoToEnd
    clr.b d1
    lea [AnswerToRequest,pc],a1
    move.l a1,[AtpPacket::LISTENER,a3]
    move.w #MppControl::OPEN_SOCKET,d0
    bsr.w CallMpp
    beq SocketOpen
    bsr.w FreePacket
    bra AddAnswer::GoToEnd
    SocketOpen:
    move.b [AtpPacket::SOCKET,a3],d1
    bsr.w SetMissing
    move.l a0,[AtpVariable::REQUESTS,a2,d2.w]
    lea [AtpVariable::NEXT_ID,a2],a1
    move.w [a1],[AtpRequest::ID,a0]
    bset #ATP_ID_VALID_BIT,[AtpRequest::FLAGS,a0]
    addq.w #1,[a1]
    lsr.w #2,d2
    move.b d1,[AtpVariable::REQUEST_SOCKETS,a2,d2.w]
    lea [AtpVariable::SECONDS_LEFT,a2,d2.w],a1

    ; <WatchTransactions> leaves the request alone until it is sent.
    clr.b [a1]
    bsr.w FillRequest
    bsr.w SendAtpPacket
    bsr.w FreePacket
    move.b [AtpRequest::SECONDS,a0],[a1]
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    bra.w TakeRequest
.endproc

;; Sends a request from a socket of the program's: <AtpControl::SEND_REQUEST_FROM>. <AtpListener> or <WatchTransactions>
;; finishes the call. If the socket has too many already, the <AtpPacket> isn't given back.
.proc SendRequestFrom
    bsr PrepareRequest
    bne GoToEnd
    bsr SetMissing
    move sr,-[a7]
    move #APPLETALK_HELD,sr

    ; Counts the socket's requests, and finds an ID that none of them has.
    CheckId:
    lea [AtpVariable::SENT,a2],a1
    adda.w d2,a1
    move.w [AtpVariable::NEXT_ID,a2],d3
    moveq #0,d0
    NextSent:
    tst.l [a1]
    beq AllChecked
    addq.w #1,d0
    movea.l [a1],a1
    cmp.w [AtpRequest::ID,a1],d3
    bne NextSent
    addq.w #1,[AtpVariable::NEXT_ID,a2]
    bra CheckId
    AllChecked:
    move [a7]+,sr
    cmp.w [AtpVariable::MOST_SENT,a2],d0
    bcs HasRoom
    move.w #ERROR_MANY_REQUESTS & $FFFF,d0
    GoToEnd:
    bra.w CloseAtpSocket::End
    HasRoom:
    move.w d3,[AtpRequest::ID,a0]
    bset #ATP_ID_VALID_BIT,[AtpRequest::FLAGS,a0]
    addq.w #1,[AtpVariable::NEXT_ID,a2]
    move.b [AtpRequest::SECONDS,a0],[AtpRequest::SECONDS_LEFT,a0]
    lea [AtpVariable::SENT,a2],a1
    adda.w d2,a1
    bsr.w AwaitRequest::AddToList
    bsr.w FillRequest
    bsr SendAtpPacket
    moveq #0,d0
    bra.w FreePacket
.endproc

;; Checks a request's length, and gets a packet for it.
;; In: a0 = the <AtpRequest>, a2 = <AtpVariable>
;; Out: d0 = 0, <ERROR_LONG_DATAGRAM> or <ERROR_ATP_BUSY>, a word, with the flags for it, a3 = the <AtpPacket>
;; Keeps: d1-d7, a0-a2, a4-a7
.proc PrepareRequest
    moveq #ERROR_LONG_DATAGRAM,d0
    cmpi.w #MOST_ATP_BYTES,[AtpRequest::LENGTH,a0]
    bhi Checked
    bsr.w GetPacket
    Checked:
    tst.w d0
    rts
.endproc

;; Sets a bit in <AtpRequest::MISSING> for each packet that is wanted.
;; In: a0 = the <AtpRequest>, d2 = its place, a word
;; Out: d0, a1 = changed, d2 = four times the place, a word
;; Keeps: d1, d3-d7, a0, a2-a7
.proc SetMissing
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
    rts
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
    moveq #0,d0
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
;; In: a0 = the <AtpRequest>, a3 = the <AtpPacket>
;; Out: d0-d3 = what <SendAtpPacket> needs, but for D1
;; Keeps: d1, d4-d7, a0-a7
.proc FillRequest
    lea [AtpPacket::CONTROL,a3],a3
    moveq #ATP_REQUEST,d0
    or.b [AtpRequest::FLAGS,a0],d0
    bclr #ATP_END_BIT,d0
    move.b d0,[a3]+
    move.b [AtpRequest::MISSING,a0],[a3]+
    move.w [AtpRequest::ID,a0],[a3]+
    move.l [AtpRequest::ADDRESS,a0],d3

    ;; Adds the program's bytes to a packet's header.
    ;; In: a0 = the call, a3 = <AtpPacket::USER_BYTES> in the packet
    ;; Out: d0 = how many bytes of data there are, a word, d2 = their address, a3 = the <AtpPacket>
    AddData:
    move.l [AtpRequest::USER_BYTES,a0],[a3]
    move.w [AtpRequest::LENGTH,a0],d0
    move.l [AtpRequest::DATA,a0],d2
    suba.w #AtpPacket::USER_BYTES,a3
    Done:
    rts
.endproc

;; Gets the first call of a socket that waits for an answer.
;; In: d2 = the socket's place, a word, a2 = <AtpVariable>
;; Out: a0 = the call, an <AtpRequest>, or 0, d0 = the same, zero = set for 0
;; Keeps: d1-d7, a1-a7
.proc FirstSent
    move.w d2,d0
    lsl.w #2,d0
    adda.w d0,a2
    movea.l [AtpVariable::SENT,a2],a0
    suba.w d0,a2
    move.l a0,d0
    rts
.endproc

;; Finishes a call that has asked too often: its result is <ERROR_REQUEST_FAILED>.
;; In: a0 = the parameter block
;; Out: d0 = changed
.proc FinishFailed
    move.w #ERROR_REQUEST_FAILED & $FFFF,d0
    bra.w FinishCall
.endproc

;; Counts one more time that a request is sent again.
;; In: a0 = the <AtpRequest>
;; Out: carry = set if that was once too often
;; Keeps: d0-d7, a0-a7
.proc CountTry
    cmpi.b #TRY_FOREVER,[AtpRequest::TRIES,a0]
    beq Done
    subq.b #1,[AtpRequest::TRIES,a0]
    Done:
    rts
.endproc

;; Takes a call out of the list of those that wait for an answer at a socket.
;; In: a0 = the call, d2 = the socket's place, a word, a2 = <AtpVariable>
;; Out: d0 = 0, or <ERROR_NO_TRANSACTION> if it isn't there, a word, with the flags for it, a1 = changed
;; Keeps: d1-d7, a0, a2-a7
.proc RemoveSent
    move.w d2,d0
    lsl.w #2,d0
    lea [AtpVariable::SENT,a2],a1
    adda.w d0,a1
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    NextSent:
    move.l [a1],d0
    beq NotThere
    sub.l a0,d0
    and.l [Lo3Bytes].w,d0
    beq Found
    movea.l [a1],a1
    bra NextSent
    Found:
    move.l [a0],[a1]
    Restore:
    move [a7]+,sr
    tst.w d0
    rts
    NotThere:
    move.w #ERROR_NO_TRANSACTION & $FFFF,d0
    bra Restore
.endproc

;; The driver's task, once a second: sends requests again that have no answer yet, or ends them, and frees the
;; <AtpReply>s of those that are too old. If the last time isn't over yet, it tries again at the next tick.
;; In: a0 = the <Task>
.proc WatchTransactions
    lea [-AtpVariable::TASK,a0],a2
    move.w #1,[Task::COUNT,a0]
    bset #WATCHING_BIT,[AtpVariable::WATCHING,a2]
    bne FillRequest::Done
    move.w #TICKS_IN_SECOND,[Task::COUNT,a0]
    bsr.w GetPacket
    bne.w CheckReplies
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
    bsr.w CountTry
    bcs TooOften
    SendAgain:
    move.b [AtpRequest::SECONDS,a0],[a1]
    movea.w d2,a1
    bsr.w FillRequest
    move [a7]+,sr
    bsr.w SendAtpPacket
    move.w a1,d2
    bra NextRequest
    TooOften:
    move [a7]+,sr
    clr.b [AtpVariable::REQUEST_SOCKETS,a2,d2.w]
    move.w #MppControl::CLOSE_SOCKET,d0
    bsr.w CallMpp
    bsr.w FinishFailed
    bra NextRequest

    ; Then those from the programs' sockets: counts a second for all of a socket, and then looks for one with 0 left,
    ; from the start each time, as the list can change while a packet is sent.
    RequestsDone:
    moveq #ATP_SOCKETS,d2
    NextSocket:
    subq.w #1,d2
    bmi SocketsDone
    move.b [AtpVariable::SOCKETS,a2,d2.w],d1
    beq NextSocket
    bsr.w FirstSent
    beq NextSocket
    NextSecond:
    subq.b #1,[AtpRequest::SECONDS_LEFT,a0]
    movea.l [a0],a0
    move.l a0,d0
    bne NextSecond
    CheckSent:
    bsr.w FirstSent
    beq NextSocket
    NextSent:
    tst.b [AtpRequest::SECONDS_LEFT,a0]
    beq TimeOver
    movea.l [a0],a0
    move.l a0,d0
    bne NextSent
    bra NextSocket
    TimeOver:
    bsr.w CountTry
    bcs GiveUp
    move.b [AtpRequest::SECONDS,a0],[AtpRequest::SECONDS_LEFT,a0]
    movea.w d2,a1
    bsr.w FillRequest
    move [a7]+,sr
    bsr.w SendAtpPacket
    move.w a1,d2
    CheckAgain:
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    bra CheckSent
    GiveUp:
    bsr.w RemoveSent
    move [a7]+,sr
    bsr.w FinishFailed
    bra CheckAgain
    SocketsDone:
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
    bclr #WATCHING_BIT,[AtpVariable::WATCHING,a2]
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

;; Ends a request that a program has sent, by its call: <AtpControl::END_ANY_REQUEST>.
.proc CancelAnyRequest
    movea.l [AtpAnswer::CALL,a0],a0
    cmpi.w #AtpControl::SEND_REQUEST_FROM,[IoParam::CONTROL_CODE,a0]
    bne OwnSocket
    moveq #ATP_SOCKETS - 1,d2
    NextSocket:
    tst.b [AtpVariable::SOCKETS,a2,d2.w]
    beq OtherSocket
    bsr.w RemoveSent
    beq CancelRequest::Finish
    OtherSocket:
    dbf d2,NextSocket
    NotFound:
    move.w #ERROR_NO_TRANSACTION & $FFFF,d0
    bra.w CloseAtpSocket::End
    OwnSocket:
    moveq #ATP_PLACES - 1,d2
    NextRequest:
    tst.b [AtpVariable::REQUEST_SOCKETS,a2,d2.w]
    beq OtherRequest
    move.w d2,d3
    lsl.w #2,d3
    move.l [AtpVariable::REQUESTS,a2,d3.w],d3
    sub.l a0,d3
    and.l [Lo3Bytes].w,d3
    beq CancelRequest::Found
    OtherRequest:
    dbf d2,NextRequest
    bra NotFound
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
    lsl.w #2,d0
    movea.l [AtpVariable::REQUESTS,a2,d0.w],a0
    cmp.w [AtpRequest::ID,a0],d1
    bne Other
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
    Finish:
    move.w #ERROR_REQUEST_ENDED,d0
    bsr.w FinishCall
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

;; <AtpListener>'s part for a release: finishes the call that sent the answer.
;; In: a0-a2, a4, d1 = as <AtpListener> gets them, a3 = after the first 3 bytes of <AtpHeader>
.proc TakeRelease
    moveq #AtpHeader::SIZE - 3,d3
    jsr [REST_OF_PACKET,a4]
    bsr.w CheckDatagram
    bne TakeAtpRequest::ListenerDone
    move.l d1,d3
    move.w [AtpHeader::ID - AtpHeader::SIZE,a3],d0
    move.b [-AtpHeader::SIZE - 2,a3],d1 ; The socket that it came to.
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

;; <AtpListener>'s part for a request: reads its data into the buffer of the first call that waits for one.
;; In: d3 = <AtpHeader::CONTROL>, a byte, d2 = four times the socket's place, a word, a5 = <AtpVariable>,
;;   a0-a2, a4, d1 = as <AtpListener> gets them, a3 = after the first 3 bytes of <AtpHeader>
.proc TakeAtpRequest
    add.b d3,d3
    bpl.w TakePacket::Skip
    move.w #AtpHeader::SIZE - 3,d3
    jsr [a4]
    bne ListenerDone
    movea.l [AtpVariable::WAITING,a5,d2.w],a5
    move.l a5,d3
    beq ReadIt
    move.w [AtpAnswer::LENGTH,a5],d3
    movea.l [AtpAnswer::DATA,a5],a3
    ReadIt:
    jsr [REST_OF_PACKET,a4]
    bsr.w CheckDatagram
    beq.w RequestRead
    ListenerDone:
    rts
.endproc

;; The listeners of the sockets for requests, 4 bytes each: the first is for the first place in <AtpVariable::SOCKETS>.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, a3 = after the datagram's header, a4 = the routines that read a packet,
;;   d1 = how many bytes there are yet, a word
.proc AtpListener
    moveq #0,d2
    bra TakePacket
    moveq #4,d2
    bra TakePacket
    moveq #8,d2
    bra TakePacket
    moveq #12,d2
    bra TakePacket
    moveq #16,d2
    bra TakePacket
    moveq #20,d2
    bra TakePacket
    moveq #24,d2
    bra TakePacket
    moveq #28,d2
    bra TakePacket
    moveq #32,d2
    bra TakePacket
    moveq #36,d2
    bra TakePacket
    moveq #40,d2
    bra TakePacket
    moveq #44,d2
    bra TakePacket
    moveq #48,d2
    bra TakePacket
    moveq #52,d2
    bra TakePacket
    moveq #56,d2
    bra TakePacket
    moveq #60,d2
    bra TakePacket
    moveq #64,d2
    bra TakePacket
    moveq #68,d2
    bra TakePacket
    moveq #72,d2
    bra TakePacket
    moveq #76,d2
    bra TakePacket
    moveq #80,d2
    bra TakePacket
    moveq #84,d2
    bra TakePacket
    moveq #88,d2
    bra TakePacket
    moveq #92,d2
    bra TakePacket
    moveq #96,d2
    bra TakePacket
    moveq #100,d2
    bra TakePacket
    moveq #104,d2
    bra TakePacket
    moveq #108,d2
    bra TakePacket
    moveq #112,d2
    bra TakePacket
    moveq #116,d2
    bra TakePacket
    moveq #120,d2
    bra TakePacket
    moveq #124,d2
    nop
.endproc

;; Takes a packet to one of the sockets for requests: a request, a release, or the answer to a <SendRequestFrom>.
;; In: d2 = four times the socket's place, a word, the rest as for <AtpListener>
.proc TakePacket
    moveq #3,d3
    cmpi.b #ATP_TYPE,-[a3]
    bne Skip
    jsr [a4] ; The header starts at an even address, over the datagram's type.
    bne TakeAnswer::Done
    movea.l [MppVariable::ATP,a2],a5
    move.b [-3,a3],d3
    bpl GoToRequest
    add.b d3,d3
    bmi GoToRelease

    ; An answer. Which request is it for?
    adda.w d2,a5
    movea.l [AtpVariable::SENT,a5],a5
    move.l a5,d0
    beq Skip
    moveq #3,d3
    jsr [a4]
    bne TakeAnswer::Done
    move.w [AtpHeader::ID - 6,a3],d0
    NextSent:
    cmp.w [AtpRequest::ID,a5],d0
    beq TakeAnswer
    movea.l [a5],a5
    move.l a5,d3
    bne NextSent
    Skip:
    clr.w d3
    jmp [REST_OF_PACKET,a4]
.endproc

;; Branches to <TakeAtpRequest>.
.proc GoToRequest
    bra.w TakeAtpRequest
.endproc

;; Branches to <TakeRelease>.
.proc GoToRelease
    bra.w TakeRelease
.endproc

;; Takes a packet of an answer: reads it into its place, notes that it has come, and finishes the call after the last.
;; In: a5 = the <AtpRequest>, d2 = four times its place, or its socket's, a word, a0-a2, a4, d1 = as <AtpListener> gets
;;   them, a3 = after the first 6 bytes of <AtpHeader>
.proc TakeAnswer
    moveq #AtpHeader::SIZE - 6,d3
    jsr [a4]
    bne Done
    HeaderRead:
    move.b [AtpHeader::SEQUENCE - AtpHeader::SIZE,a3],d3
    cmp.b [AtpRequest::COUNT,a5],d3
    bcc TakePacket::Skip

    ; Its <AnswerBuffer>, by its number.
    asl.w #2,d3
    move.w d3,d0
    add.w d0,d3
    add.w d0,d3
    movea.l [AtpRequest::BUFFERS,a5],a3
    adda.w d3,a3
    move.w [a3]+,d3
    movea.l [a3]+,a3
    move.l a5,-[a7]
    jsr [REST_OF_PACKET,a4]
    bsr.w CheckDatagram
    movea.l [a7]+,a0
    beq AnswerRead
    Done:
    rts
.endproc

;; The listener of the sockets that <SendRequest> opens.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, a3 = after the datagram's header, a4 = the routines that read a packet,
;;   d1 = how many bytes there are yet, a word
.proc AnswerToRequest
    moveq #AtpHeader::SIZE,d3
    cmpi.b #ATP_TYPE,-[a3]
    bne TakePacket::Skip
    jsr [a4]
    bne TakeAnswer::Done
    movea.l [MppVariable::ATP,a2],a5
    move.b [-AtpHeader::SIZE - 2,a3],d0 ; The socket that it came to.
    move.b [AtpHeader::CONTROL - AtpHeader::SIZE,a3],d2
    bpl TakePacket::Skip
    add.b d2,d2
    bmi TakePacket::Skip
    moveq #ATP_PLACES - 1,d2
    lea [AtpVariable::REQUEST_SOCKETS + ATP_PLACES,a5],a5
    NextRequest:
    cmp.b -[a5],d0
    dbeq d2,NextRequest
    bne TakePacket::Skip
    suba.w d2,a5
    lsl.w #2,d2
    adda.w d2,a5
    movea.l [AtpVariable::REQUESTS - AtpVariable::REQUEST_SOCKETS,a5],a5
    bra TakeAnswer::HeaderRead
.endproc

;; Goes on for <TakeAnswer> when the packet has been read.
;; In: a0 = the <AtpRequest>, a2 = <MppVariable>, a3 = after the packet's <AtpHeader>, d1 = who sent it, d2 = four times
;;   the request's or the socket's place, a word, d3 = how much of the buffer is left, a word
.proc AnswerRead
    movea.l [MppVariable::ATP,a2],a2
    lea [AtpRequest::ADDRESS,a0],a1
    exg d1,d3
    bsr.w CompareAddress
    exg d1,d3
    bne TakeAnswer::Done

    ; Is it for the same transaction, and of a packet that there can be?
    move.l -[a3],d1
    move.w -[a3],d0
    cmp.w [AtpRequest::ID,a0],d0
    bne TakeAnswer::Done
    move.b -[a3],d0
    cmpi.b #MOST_ANSWERS - 1,d0
    bhi TakeAnswer::Done
    ext.w d0
    mulu #AnswerBuffer::SIZE,d0
    movea.l [AtpRequest::BUFFERS,a0],a1
    adda.w d0,a1
    move.w [a1],d0
    addq.w #AnswerBuffer::RECEIVED,a1
    sub.w d3,d0
    move.w d0,[a1]+
    move.l d1,[a1]+

    ; It isn't missing any more. After the last one no others are. D2 keeps the packet's number in its high word.
    lea [AtpRequest::MISSING,a0],a1
    move.b [a3],d3
    swap d2
    move.b d3,d2
    swap d2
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
    movea.l d2,a1
    bsr.w FillRequest
    bsr LetSccIn
    bsr.w SendAtpPacket
    bsr.w FreePacket
    move.l a1,d2
    CheckAll:
    tst.b [AtpRequest::MISSING,a0]
    bne LetSccIn::Done

    ; All have come. Without a packet to go on with, this one counts as missing again, so that it is asked for once
    ; more.
    bsr.w GetPacket
    beq HasPacket
    swap d2
    bset d2,[AtpRequest::MISSING,a0]
    bra LetSccIn::Done

    ; The call is done. A request that must be done exactly once is released.
    HasPacket:
    move.w [AtpRequest::ID,a0],[AtpPacket::ID,a3]
    lsr.w #2,d2
    cmpi.w #AtpControl::SEND_REQUEST_FROM,[IoParam::CONTROL_CODE,a0]
    bne OwnSocket
    bsr.w RemoveSent
    bra Removed
    OwnSocket:
    clr.b [AtpVariable::REQUEST_SOCKETS,a2,d2.w]
    Removed:
    bsr LetSccIn
    btst #ATP_ONCE_BIT,[AtpRequest::FLAGS,a0]
    beq NoRelease
    move.l [AtpRequest::ADDRESS,a0],d3
    move.b #ATP_RELEASE,[AtpPacket::CONTROL,a3]
    clr.l [AtpPacket::USER_BYTES,a3]
    clr.w d0
    bsr.w SendAtpPacket
    NoRelease:
    cmpi.w #AtpControl::SEND_REQUEST_FROM,[IoParam::CONTROL_CODE,a0]
    beq LeaveOpen
    move.w #MppControl::CLOSE_SOCKET,d0
    bsr.w CallMpp
    LeaveOpen:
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
    lea [AtpVariable::TAKES_FROM,a2],a3
    adda.w d2,a3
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
;; Out: zero = set if it is right, d0 = 0 for that, a word, d1 = its sender's network, node and socket, a3 = after its
;;   <AtpHeader>, a0 = changed
;; Keeps: d2-d7, a1-a2, a4-a7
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

    ; A long header has a checksum: that of the header's rest, whose last byte, <ATP_TYPE>, the socket's listener
    ; has written over, of <AtpHeader> there, and of the data.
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

    ; A3 gets after the <AtpHeader>, which follows the datagram's.
    lea [MppVariable::TO + DatagramHeader::SIZE - 1 + AtpHeader::SIZE,a2],a3
    bra SetAddress
    Short:
    lea [MppVariable::TO + SHORT_HEADERS - 1 + AtpHeader::SIZE,a2],a3
    SetAddress:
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
    lea [AtpVariable::PACKETS,a2],a3
    move.l d1,-[a7]
    moveq #PACKET_PLACES,d1
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    NextPacket:
    tst.w [AtpPacket::IN_USE,a3]
    beq Found
    adda.w #AtpPacket::SIZE,a3
    subq.w #1,d1
    bne NextPacket
    move.w #ERROR_ATP_BUSY,d0
    Restore:
    move [a7]+,sr
    move.l [a7]+,d1
    tst.w d0
    rts
    Found:
    move.w d0,[AtpPacket::IN_USE,a3]
    clr.w d0
    bra Restore
.endproc

;; Gives an <AtpPacket> back.
;; In: a3 = the packet
;; Keeps: d0-d7, a0-a7
.proc FreePacket
    clr.w [AtpPacket::IN_USE,a3]
    rts
.endproc
