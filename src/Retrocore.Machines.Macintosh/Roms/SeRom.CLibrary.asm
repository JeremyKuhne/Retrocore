; retrocore: style=strict
;; Macintosh Classic ROM: what programs in C call ($421DF0-$4225E9)
;;
;; The network's startup drivers are linked with these parts of the Macintosh Programmer's Workshop's libraries: the C
;; compiler's own routines for long numbers, and those that get arguments from the stack for the Operating System's
;; traps, which want them in registers. Most of them are as *Inside Macintosh* has them in Pascal: the arguments are on
;; the stack in their order, and the routine takes them off and leaves its answer there, in the place that the caller
;; has made for it. The names in it are at each routine's `Also:`.
;;
;; At the end is what makes calls to AppleTalk. Its part for datagrams keeps variables, for which it is written to be
;; in memory. In the ROM they always stay 0, which is enough here, as `.ATBOOT` has its own routine for the datagrams.

;; What the Slot Manager's trap is to do, as a number in D0: find a card of a kind, and get the name of its driver.
;; Also: sNextTypesRsrc (INSIDEMAC5)
SLOT_FIND_TYPE = $15
;; Also: sReadDrvrName (INSIDEMAC5)
SLOT_DRIVER_NAME = $19

;; The bits in the traps for a trap's address: the number is one of the Macintosh Plus's, and one of the Toolbox's.
NEW_NUMBERS = $0200
TOOLBOX_NUMBER = $0400

;; The bit in the <Traps::Open> trap for a card's driver.
OPEN_IN_SLOT = $0200

;; The bit of <PortBUse> that is set while the driver `.XPP` is open.
XPP_IN_USE_BIT = 5

;; The parts of a datagram, as `.MPP` takes them, as offsets.
.enum DatagramParts
    ;; How many bytes the headers have, a word, which the driver sets, and their address.
    HEADERS_LENGTH = 0
    HEADERS = 2
    ;; How many bytes of data there are, a word, and their address.
    LENGTH = 6
    DATA = 8
    ;; A word of 0.
    END = 12
.endenum

;; How far apart <ExtractName> puts the parts of a name, and how many there are.
NAME_PART_BYTES = 34
NAME_PARTS = 3

;; The least bytes that a datagram's listener reads first.
FIRST_DATAGRAM_BYTES = 4

;; How many sockets <OpenDatagramSocket> can listen at.
LISTENED_SOCKETS = 12

;; The variables of <ListenForDatagrams>, as offsets from <ListenedSockets>.
.enum ListenedSocket
    ;; The sockets' numbers, or 0: bytes.
    NUMBER = 0
    ;; $FF for a socket whose last call that waited is done: bytes.
    DONE = LISTENED_SOCKETS
    ;; The calls that wait at each socket, each a <WaitingRead>, or 0: longs.
    READS = 2 * LISTENED_SOCKETS
.endenum

;; The two variables of the datagram that is being read, as offsets.
.enum ReadDatagram
    ;; Where its socket is in <ListenedSocket::READS>, a word.
    PLACE = 0
    ;; The end of its headers.
    HEADERS = 2
.endenum

;; A call that waits for a datagram, as offsets.
.enum WaitingRead
    ;; The next one of the same socket, or 0.
    NEXT = 0
    ;; The handle of its <DatagramRecord>.
    RECORD = 4
    ;; Whether the program goes on meanwhile, and gets an event when it is done: a byte.
    GOES_ON = 8
    ;; Whether to report a wrong checksum, instead of leaving out the datagram: a byte.
    REPORTS_CHECKSUM = 9
    ;; The handle of this.
    HANDLE = 10
.endenum

;; The record that a program gives for a datagram, as offsets.
;; *Inside Macintosh* III calls it ABusRecord.
.enum DatagramRecord
    ;; 0, or the error: a word.
    ;; Also: abResult (INSIDEMAC3)
    RESULT = 2
    ;; Its <DatagramHeader::TYPE>: a word.
    TYPE = 8
    ;; Its sender: a word for the network, and bytes for the node and the socket.
    ;; Also: ddpAddress (INSIDEMAC3)
    ADDRESS = 12
    ;; How many bytes to read at the most, and how many there were: words.
    ;; Also: ddpReqCount (INSIDEMAC3)
    ROOM = 16
    ;; Also: ddpActCount (INSIDEMAC3)
    ACTUAL = 18
    ;; Where to put them.
    ;; Also: ddpDataPtr (INSIDEMAC3)
    DATA = 20
    ;; The node that it was for: a word.
    ;; Also: ddpNodeID (INSIDEMAC3)
    NODE = 24
.endenum

;; The event that says that a call to AppleTalk is done.
;; Also: networkEvt (INSIDEMAC1)
APPLETALK_EVENT = 10

;; The errors of these calls: no name with that number, a datagram's checksum is wrong, and there is more data than
;; room for it.
;; Also: extractErr (INSIDEMAC3)
ERROR_EXTRACT = -3104
;; Also: ckSumErr (INSIDEMAC3)
ERROR_DATAGRAM_CHECKSUM = -3103
;; Also: buf2SmallErr (INSIDEMAC3)
ERROR_DATAGRAM_ROOM = -3101

;; Multiplies two longs, for a caller that has them on the stack; <MultiplyStackLongs::Registers> takes them in D0 and
;; D1.
;; In: 4(a7), 8(a7) = the two longs
;; Out: d0 = the product's low long, d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc MultiplyStackLongs
    move.l [4,a7],d0
    move.l [8,a7],d1
    Registers:
    move.l d2,-[a7]
    move.l d0,d2
    mulu d1,d2
    movea.l d2,a0
    move.l d1,d2
    swap d2
    mulu d0,d2
    swap d0
    mulu d0,d1
    add.w d1,d2
    swap d2
    clr.w d2
    adda.l d2,a0
    move.l a0,d0
    move.l [a7]+,d2
    rts
.endproc

;; Divides two longs with their signs, for a caller that has them on the stack; <DivideLongs::Registers> takes them in
;; D0, the number, and D1, by what to divide.
;; In: 4(a7) = by what to divide, 8(a7) = the number
;; Out: d0-d1 = the quotient
;; Keeps: d2-d7, a0-a7
.proc DivideLongs
    move.l [4,a7],d1
    move.l [8,a7],d0
    Registers:
    jsr [FindRemainder::Registers,pc]
    move.l d1,d0
    rts
.endproc

;; Divides two longs with their signs, for a caller that has them on the stack; <FindRemainder::Registers> takes them in
;; D0, the number, and D1, by what to divide.
;; In: 4(a7) = by what to divide, 8(a7) = the number
;; Out: d0 = the remainder, with the number's sign, d1 = the quotient
;; Keeps: d2-d7, a0-a7
.proc FindRemainder
    move.l [4,a7],d1
    move.l [8,a7],d0
    Registers:
    movem.l d5-d6,-[a7]
    move.l d0,d5
    bpl PositiveNumber
    neg.l d0
    PositiveNumber:
    move.l d1,d6
    bpl PositiveDivisor
    neg.l d1
    PositiveDivisor:
    jsr [DivideUnsignedLongs::Registers,pc]
    tst.l d5
    bpl HaveRemainder
    neg.l d0
    HaveRemainder:
    eor.l d5,d6
    bpl HaveQuotient
    neg.l d1
    HaveQuotient:
    movem.l [a7]+,d5-d6
    rts
.endproc

;; Divides two longs without signs, for a caller that has them on the stack; <DivideUnsignedLongs::Registers> takes them
;; in D0, the number, and D1, by what to divide. By more than a word it compares with signs, so that its results can be
;; wrong for a divisor over $40000000.
;; In: 4(a7) = by what to divide, 8(a7) = the number
;; Out: d0 = the remainder, d1 = the quotient
;; Keeps: d2-d7, a0-a7
.proc DivideUnsignedLongs
    move.l [4,a7],d1
    move.l [8,a7],d0
    Registers:
    movem.l d2-d4,-[a7]
    move.l d1,d2
    swap d2

    ; By a word: divides the high word, and then the rest with the low word.
    tst.w d2
    bne LongDivisor
    move.w d0,d3
    clr.w d0
    swap d0
    beq DivideLowWord
    divu d1,d0
    move.w d0,d2
    DivideLowWord:
    swap d2
    move.w d3,d0
    divu d1,d0
    move.w d0,d2
    move.l d2,d1
    clr.w d0
    swap d0
    bra Return

    ; By more than a word: the quotient has 16 bits.
    LongDivisor:
    move.l d0,d2
    clr.w d0
    swap d0
    swap d2
    clr.w d2
    move.l d1,d3
    moveq #0,d1
    moveq #15,d4
    NextBit:
    add.l d2,d2
    addx.l d0,d0
    add.l d1,d1
    cmp.l d3,d0
    blt SmallerRest
    sub.l d3,d0
    addq.b #1,d1
    SmallerRest:
    dbf d4,NextBit
    Return:
    movem.l [a7]+,d2-d4
    rts
.endproc

;; Moves the current zone's blocks together, and goes on to clear the error.
;; In: 4(a7) = how many bytes are wanted, a long
;; Out: a7 = without the parameters, (a7) = how many bytes the largest free block has, d0 = 0, a0-a1 = changed
;; Keeps: d1-d7, a2-a6
;; Also: CompactMem (INSIDEMAC2)
.proc CompactMemory
    movea.l [a7]+,a1
    move.l [a7]+,d0
    Trap CompactMem
    move.l d0,[a7]
    nop

    ;; The end of the calls of the Memory Manager that can't fail.
    SetNoError:
    moveq #0,d0

    ;; The end of the calls: puts the trap's result, D0, into <MemErr>, and returns to A1.
    SetError:
    move.l a1,-[a7]
    KeepError:
    move.w d0,[MemErr].w
    rts
    ClearError:
    moveq #0,d0
    bra KeepError
.endproc

;; Gets a block of memory in the current zone.
;; In: 4(a7) = how many bytes, a long
;; Out: a7 = without the parameters, (a7) = its address, or 0, d0 = 0, or the error, a word, which is also at <MemErr>,
;;   a0-a1 = changed
;; Keeps: d1-d7, a2-a6
;; Also: NewPtr (INSIDEMAC2)
.proc NewPointer
    movea.l [a7]+,a1
    move.l [a7]+,d0
    Trap NewPtr
    move.l a0,[a7]
    jmp [CompactMemory::SetError,pc]
.endproc

;; Gets a block of memory in the system's zone.
;; In: 4(a7) = how many bytes, a long
;; Out: a7 = without the parameters, (a7) = its address, or 0, d0 = 0, or the error, a word, which is also at <MemErr>,
;;   a0-a1 = changed
;; Keeps: d1-d7, a2-a6
.proc NewSystemPointer
    movea.l [a7]+,a1
    move.l [a7]+,d0
    Trap NewPtr, IN_SYSTEM
    move.l a0,[a7]
    jmp [CompactMemory::SetError,pc]
.endproc

;; Gets a block of memory in the system's zone, and clears it.
;; In: 4(a7) = how many bytes, a long
;; Out: a7 = without the parameters, (a7) = its address, or 0, d0 = 0, or the error, a word, which is also at <MemErr>,
;;   a0-a1 = changed
;; Keeps: d1-d7, a2-a6
.proc NewClearSystemPointer
    movea.l [a7]+,a1
    move.l [a7]+,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,[a7]
    jmp [CompactMemory::SetError,pc]
.endproc

;; Gives back a block of memory.
;; In: 4(a7) = its address
;; Out: a7 = without the parameters, d0 = 0, or the error, a word, which is also at <MemErr>, a0-a1 = changed
;; Keeps: d1-d7, a2-a6
;; Also: DisposPtr (INSIDEMAC2)
.proc DisposePointer
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    Trap DisposPtr
    jmp [CompactMemory::SetError,pc]
.endproc

;; Finds how many bytes a block of memory has.
;; In: 4(a7) = its address
;; Out: a7 = without the parameters, (a7) = how many, or 0 for an error, d0 = 0, or the error, a long, whose low word is
;;   also at <MemErr>, a0-a1 = changed
;; Keeps: d1-d7, a2-a6
.proc GetPointerSize
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    Trap GetPtrSize
    move.l d0,[a7]
    bpl HaveSize
    clr.l [a7]
    jmp [CompactMemory::SetError,pc]
    HaveSize:
    jmp [CompactMemory::SetNoError,pc]
.endproc

;; Copies bytes.
;; In: 4(a7) = how many, a long, 8(a7) = to where, 12(a7) = from where
;; Out: a7 = without the parameters, d0 = 0, d1, a0-a1 = changed
;; Keeps: d2-d7, a2-a6
;; Also: BlockMove (INSIDEMAC2)
.proc MoveBytes
    move.l [a7]+,d1
    move.l [a7]+,d0
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    Trap BlockMove
    movea.l d1,a1
    jmp [CompactMemory::SetError,pc]
.endproc

;; Finds the address of a trap's routine, by the numbers of the first Macintosh.
;; In: 4(a7) = the trap's number, a word
;; Out: a7 = without the parameters, (a7) = the address, d0, a0-a1 = changed
;; Keeps: d1-d7, a2-a6
.proc FindTrapAddress
    movea.l [a7]+,a1
    move.w [a7]+,d0
    Trap GetTrapAddress
    move.l a0,[a7]
    jmp [a1]
.endproc

;; Finds the address of a trap's routine, by the numbers from the Macintosh Plus on.
;; In: 4(a7) = not 0 for a trap of the Toolbox, a byte in a word, 6(a7) = the trap's number, a word
;; Out: a7 = without the parameters, (a7) = the address, d0-d1, a0-a1 = changed
;; Keeps: d2-d7, a2-a6
;; Also: NGetTrapAddress (INSIDEMAC4)
.proc FindNewTrapAddress
    movea.l [a7]+,a1
    move.b [a7]+,d1
    move.w [a7]+,d0
    move.l a1,-[a7]
    tst.b d1
    beq SystemTrap
    Trap GetTrapAddress, TOOLBOX_NUMBER | NEW_NUMBERS
    bra Return
    SystemTrap:
    Trap GetTrapAddress, NEW_NUMBERS
    Return:
    move.l a0,[4,a7]
    rts
.endproc

;; Takes an entry out of a queue.
;; In: 4(a7) = the queue, 8(a7) = the entry
;; Out: a7 = without the parameters, (a7) = 0, or the error, d0, a0-a1 = changed
;; Keeps: d1-d7, a2-a6
.proc RemoveFromQueue
    movea.l [4,a7],a1
    movea.l [8,a7],a0
    Trap Dequeue
    move.w d0,[$0C,a7]
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Closes a driver or a file.
;; In: 4(a7) = not 0 to go on meanwhile, a byte in a word, 6(a7) = the <IoParam>
;; Out: a7 = without the parameters, (a7) = the result, d0, a0-a1 = changed
;; Keeps: d1-d7, a2-a6
;; Also: PBClose (INSIDEMAC2)
.proc CallDriverClose
    movea.l [a7]+,a1
    move.b [a7]+,d0
    movea.l [a7]+,a0
    bne GoOn
    Trap Close
    bra Return
    GoOn:
    Trap Close, ASYNCHRONOUS
    Return:
    move.w d0,[a7]
    jmp [a1]
.endproc

;; Has a driver do a control call.
;; In: 4(a7) = not 0 to go on meanwhile, a byte in a word, 6(a7) = the <IoParam>
;; Out: a7 = without the parameters, (a7) = the result, d0, a0-a1 = changed
;; Keeps: d1-d7, a2-a6
;; Also: PBControl (INSIDEMAC2)
.proc CallDriverControl
    movea.l [a7]+,a1
    move.b [a7]+,d0
    movea.l [a7]+,a0
    bne GoOn
    Trap Control
    bra Return
    GoOn:
    Trap Control, ASYNCHRONOUS
    Return:
    move.w d0,[a7]
    jmp [a1]
.endproc

;; Finds the next card of a kind.
;; In: 4(a7) = the <SlotParam>
;; Out: a7 = without the parameters, (a7) = the result, d0, a0-a1 = changed
;; Keeps: d1-d7, a2-a6
;; Also: SNextTypesRsrc (INSIDEMAC5)
.proc FindSlotType
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    moveq #SLOT_FIND_TYPE,d0
    Trap SlotManager
    move.w d0,[a7]
    jmp [a1]
.endproc

;; Reads the name of a card's driver.
;; In: 4(a7) = the <SlotParam>
;; Out: a7 = without the parameters, (a7) = the result, d0, a0-a1 = changed
;; Keeps: d1-d7, a2-a6
;; Also: SReadDrvrName (INSIDEMAC5)
.proc ReadSlotDriverName
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    moveq #SLOT_DRIVER_NAME,d0
    Trap SlotManager
    move.w d0,[a7]
    jmp [a1]
.endproc

;; Opens a driver of a card.
;; In: 4(a7) = not 0 to go on meanwhile, a byte in a word, 6(a7) = the <IoParam>
;; Out: a7 = without the parameters, (a7) = the result, d0, a0-a1 = changed
;; Keeps: d1-d7, a2-a6
;; Also: OpenSlot (INSIDEMAC5)
.proc OpenSlotDriver
    movea.l [a7]+,a1
    move.b [a7]+,d0
    movea.l [a7]+,a0
    bne GoOn
    Trap Open, OPEN_IN_SLOT
    bra Return
    GoOn:
    Trap Open, ASYNCHRONOUS | OPEN_IN_SLOT
    Return:
    move.w d0,[a7]
    jmp [a1]
.endproc

;; Opens the driver `.XPP`. Only with the first 64K ROM it looks first whether it is open already. No one calls it.
;; In: 4(a7) = the address of a word for its reference number
;; Out: a7 = without the parameters, (a7) = the result, d0-d1, a0-a1 = changed
;; Keeps: d2-d7, a2-a6
;; Also: OpenXPP (INSIDEMAC5)
.proc OpenXppDriver
    move.w [ROM85].w,d0
    bpl Open
    btst #XPP_IN_USE_BIT,[PortBUse].w
    beq Open
    move.w #XPP_REFERENCE,d1
    moveq #0,d0
    bra Return
    Open:
    suba.w #IO_PARAM_BYTES,a7
    movea.l a7,a0
    lea [AppleTalkCalls::XppDriverName,pc],a1
    move.l a1,[IoParam::NAME,a0]
    clr.b [IoParam::PERMISSION,a0]
    Trap Open
    move.w [IoParam::REFERENCE,a0],d1
    adda.w #IO_PARAM_BYTES,a7
    Return:
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.w d1,[a1]
    move.w d0,[a7]
    jmp [a0]
.endproc

;; The calls of AppleTalk's drivers. Each one is a control call with its own number. Those of `.MPP` and `.ATP` also set
;; the driver, and those of `.XPP` leave it to the caller. Only <AppleTalkCalls::WriteDatagram> and
;; <AppleTalkCalls::LookUpName> are used here.
;; In: 4(a7) = not 0 to go on meanwhile, a byte in a word, 6(a7) = the <IoParam>
;; Out: a7 = without the parameters, (a7) = the result, d0-d1, a0-a1 = changed
;; Keeps: d2-d7, a2-a6
;; Also: PAttachPH (INSIDEMAC5)
.proc AppleTalkCalls
    ; `.MPP`'s calls.
    move.w #MppControl::ADD_TYPE,d0
    bra.w CallMpp

    ;; Also: PDetachPH (INSIDEMAC5)
    RemoveType:
    move.w #MppControl::REMOVE_TYPE,d0
    bra.w CallMpp

    ;; Also: PWriteLAP (INSIDEMAC5)
    WritePacket:
    move.w #MppControl::WRITE_PACKET,d0
    bra.w CallMpp

    ;; Also: POpenSkt (INSIDEMAC5)
    OpenSocket:
    move.w #MppControl::OPEN_SOCKET,d0
    bra.w CallMpp

    ;; Also: PCloseSkt (INSIDEMAC5)
    CloseSocket:
    move.w #MppControl::CLOSE_SOCKET,d0
    bra.w CallMpp

    ;; Also: PWriteDDP (INSIDEMAC5)
    WriteDatagram:
    move.w #MppControl::WRITE_DATAGRAM,d0
    bra.w CallMpp

    ;; Also: PRegisterName (INSIDEMAC5)
    RegisterName:
    move.w #MppControl::REGISTER_NAME,d0
    bra.w CallMpp

    ;; Also: PLookupName (INSIDEMAC5)
    LookUpName:
    move.w #MppControl::LOOK_UP_NAME,d0
    bra.w CallMpp

    ;; Also: PConfirmName (INSIDEMAC5)
    ConfirmName:
    move.w #MppControl::CONFIRM_NAME,d0
    bra.w CallMpp

    ;; Also: PRemoveName (INSIDEMAC5)
    RemoveName:
    move.w #MppControl::REMOVE_NAME,d0
    bra.w CallMpp

    ;; What *Inside Macintosh* V calls PSetSelfSend.
    SendToSelf:
    move.w #MppControl::SEND_TO_SELF,d0
    bra.w CallMpp

    ;; What *Inside Macintosh* V calls PKillNBP.
    EndNamesCall:
    move.w #MppControl::END_NAMES_CALL,d0
    bra CallMpp

    ; `.ATP`'s calls.

    ;; Also: POpenATPSkt (INSIDEMAC5)
    OpenAtpSocket:
    move.w #AtpControl::OPEN_SOCKET,d0
    bra.w CallAtp

    ;; Also: PCloseATPSkt (INSIDEMAC5)
    CloseAtpSocket:
    move.w #AtpControl::CLOSE_SOCKET,d0
    bra CallAtp

    ;; Also: PSendRequest (INSIDEMAC5)
    SendRequest:
    move.w #AtpControl::SEND_REQUEST,d0
    bra CallAtp

    ;; Also: PGetRequest (INSIDEMAC5)
    GetRequest:
    move.w #AtpControl::GET_REQUEST,d0
    bra CallAtp

    ;; Also: PSendResponse (INSIDEMAC5)
    SendAnswer:
    move.w #AtpControl::SEND_ANSWER,d0
    bra CallAtp

    ;; Also: PAddResponse (INSIDEMAC5)
    AddAnswer:
    move.w #AtpControl::ADD_ANSWER,d0
    bra CallAtp

    ;; Also: PRelTCB (INSIDEMAC5)
    EndRequest:
    move.w #AtpControl::END_REQUEST,d0
    bra CallAtp

    ;; Also: PRelRspCB (INSIDEMAC5)
    ForgetAnswer:
    move.w #AtpControl::FORGET_ANSWER,d0
    bra CallAtp

    ;; What *Inside Macintosh* V calls PNSendRequest.
    SendRequestFrom:
    move.w #AtpControl::SEND_REQUEST_FROM,d0
    bra CallAtp

    ;; What *Inside Macintosh* V calls PKillSendReq.
    EndAnyRequest:
    move.w #AtpControl::END_ANY_REQUEST,d0
    bra CallAtp

    ;; What *Inside Macintosh* V calls PKillGetReq.
    EndAwait:
    move.w #AtpControl::END_AWAIT,d0
    bra CallAtp

    ; `.XPP`'s calls.

    ;; Also: ASPOpenSession (INSIDEMAC5)
    OpenSession:
    move.w #XppControl::OPEN,d0
    bra CallDriver

    ;; Also: ASPCloseSession (INSIDEMAC5)
    CloseSession:
    move.w #XppControl::CLOSE,d0
    bra CallDriver

    ;; Also: ASPAbortOS (INSIDEMAC5)
    CancelOpen:
    move.w #XppControl::CANCEL_OPEN,d0
    bra CallDriver

    ;; Also: ASPGetParms (INSIDEMAC5)
    GetLimits:
    move.w #XppControl::GET_LIMITS,d0
    bra CallDriver

    ;; Also: ASPCloseAll (INSIDEMAC5)
    CloseAllSessions:
    move.w #XppControl::CLOSE_ALL,d0
    bra CallDriver

    ;; Also: ASPUserWrite (INSIDEMAC5)
    WriteInSession:
    move.w #XppControl::WRITE,d0
    bra CallDriver

    ;; Also: ASPUserCommand (INSIDEMAC5)
    CommandInSession:
    move.w #XppControl::COMMAND,d0
    bra CallDriver

    ;; Also: ASPGetStatus (INSIDEMAC5)
    GetServerStatus:
    move.w #XppControl::GET_STATUS,d0
    bra CallDriver

    ;; Also: AFPCommand (INSIDEMAC5)
    AfpCommand:
    move.w #XppControl::AFP_COMMAND,d0
    bra CallDriver

    ; Calls the driver.
    CallMpp:
    movea.l [6,a7],a0
    move.w #MPP_REFERENCE,[IoParam::REFERENCE,a0]
    bra CallDriver
    CallAtp:
    movea.l [6,a7],a0
    move.w #ATP_REFERENCE,[IoParam::REFERENCE,a0]
    CallDriver:
    movea.l [a7]+,a1
    move.b [a7]+,d1
    movea.l [a7]+,a0
    move.w d0,[IoParam::CONTROL_CODE,a0]
    tst.b d1
    bne GoOn
    Trap Control
    bra Return
    GoOn:
    Trap Control, ASYNCHRONOUS
    Return:
    move.w d0,[a7]
    jmp [a1]

    ;; The driver's name.
    XppDriverName:
    .byte 4, ".XPP", 0
.endproc

;; Makes a datagram's headers, and its <DatagramParts>.
;; In: 4(a7) = how many bytes of data there are, a word, 6(a7) = its <DatagramHeader::TYPE>, a word, 8(a7) = where it
;;   goes, a word for the network and bytes for the node and the socket, 12(a7) = the data, 16(a7) = where to put the
;;   headers, after a byte more, 20(a7) = where to put the parts
;; Out: a7 = without the parameters
;; Keeps: d0-d7, a0-a6
;; Also: BuildDDPwds (INSIDEMAC5)
.proc MakeDatagramParts
    movem.l d1-d2/a0-a2,-[a7]
    movem.l [$18,a7],d1-d2/a0-a2
    pea [1,a1]
    move.l [a7]+,[DatagramParts::HEADERS,a2]
    move.l a0,[DatagramParts::DATA,a2]
    clr.w [DatagramParts::END,a2]
    swap d2
    move.w d2,[DatagramHeader::TO_NETWORK + 1,a1]
    swap d2
    move.b d2,[DatagramHeader::TO_SOCKET + 1,a1]
    asr.w #8,d2
    move.b d2,[DatagramHeader::TO_NODE + 1,a1]
    move.b d1,[DatagramHeader::TYPE + 1,a1]
    swap d1
    move.w d1,[DatagramParts::LENGTH,a2]

    ; Takes the arguments off the stack.
    movem.l [a7]+,d1-d2/a0-a2
    move.l [a7],[$14,a7]
    adda.w #$14,a7
    rts
.endproc

;; Puts the three parts of an AppleTalk name together, each with its length before it.
;; In: 4(a7) = its zone, 8(a7) = its type, 12(a7) = the name, 16(a7) = where to put it
;; Out: a7 = without the parameters
;; Keeps: d0-d7, a0-a6
;; Also: NBPSetEntity (INSIDEMAC5)
.proc PackName
    movem.l d0/a0-a1,-[a7]
    moveq #$1C,d0
    bsr PackNamePart
    move.w #$18,d0
    bsr PackNamePart
    move.w #$14,d0
    bsr PackNamePart
    movem.l [a7]+,d0/a0-a1
    move.l [a7],[$10,a7]
    adda.w #$10,a7
    rts
.endproc

;; Copies a part of a name for <PackName>, and moves the place on.
;; In: d0 = where the part's address is, from A7 in this routine on, a word
;; Out: a0-a1, d0 = changed
;; Keeps: d1-d7, a2-a7
.proc PackNamePart
    movea.l [0,a7,d0.w],a0
    moveq #0,d0
    move.b [a0],d0
    addq.l #1,d0
    movea.l [$20,a7],a1
    add.l d0,[$20,a7]
    Trap BlockMove
    rts
.endproc

; The variables of the calls for datagrams, which would be here if this weren't in a ROM.

;; The handles of the <WaitingRead>s that are done, each with the next one in the block, until they are given back.
DoneReads:
    .res 4
    ; Nothing uses these.
    .res 24

;; The sockets, <ListenedSocket>.
ListenedSockets:
    .res LISTENED_SOCKETS * 6

;; The datagram that is being read, a <ReadDatagram>.
DatagramRead:
    .res 6
    ; Nothing uses these.
    .res 20

;; The names of AppleTalk's drivers, of which the second one isn't used.
DriverNames:
    .byte 4, ".MPP "
    .byte 4, ".ATP "
    ; Nothing uses these.
    .res 102

;; Gives back the memory of the calls that are done.
;; Out: d0, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc DisposeDoneReads
    movem.l a1-a2,-[a7]
    lea [DoneReads,pc],a1
    NextRead:
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    movea.l [a1],a0
    movea.l [a0],a2
    move.l a0,d0
    beq Unlinked
    move.l [a2],[a1]
    Unlinked:
    move [a7]+,sr
    tst.l d0
    beq Return
    Trap DisposHandle
    bra NextRead
    Return:
    movem.l [a7]+,a1-a2
    rts
.endproc

;; The end of the calls: gives the result, and returns.
;; In: d0 = the result, a word, d2 = where to return to, (a7) = D3 as it was, a long, 4(a7) = any, a word
;; Out: (a7) = the result, d3 = as it was, a1 = changed
;; Keeps: d0-d2, d4-d7, a0, a2-a6
.proc ReturnToPascal
    move.l [a7]+,d3
    move.w d0,[a7]
    movea.l d2,a1
    jmp [a1]
.endproc

;; Puts a call that is done with those that <DisposeDoneReads> gives back.
;; In: a0 = the handle of the <WaitingRead>
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc KeepDoneRead
    move.l a1,-[a7]
    Trap HUnlock
    movea.l [a0],a1
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    move.l [DoneReads,pc],[a1]
    lea [DoneReads,pc],a1
    move.l a0,[a1]
    move [a7]+,sr
    movea.l [a7]+,a1
    rts
.endproc

;; What <PortBUse> has in its low half for AppleTalk.
APPLETALK_PORT_USE = 1

;; Says whether AppleTalk has the printer port.
;; In: 4(a7) = any, a byte in a word
;; Out: 4(a7) = 1 if so, or else 0, d0-d1 = changed
;; Keeps: d2-d7, a0-a7
;; Also: IsMPPOpen (INSIDEMAC3)
.proc IsAppleTalkOpen
    moveq #0,d1
    move.b [PortBUse].w,d0
    bmi Return
    andi.b #15,d0
    subq.b #APPLETALK_PORT_USE,d0
    bne Return
    moveq #1,d1
    Return:
    move.b d1,[4,a7]
    rts
.endproc

;; Opens AppleTalk's driver `.MPP`, if it isn't open yet and nothing else uses the printer port.
;; In: 4(a7) = any, a word
;; Out: 4(a7) = 0, <ERROR_PORT_IN_USE>, <ERROR_PORT_NOT_SET>, or the driver's error, d0-d1, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
;; Also: MPPOpen (INSIDEMAC3)
.proc OpenAppleTalk
    clr.w -[a7]
    jsr [IsAppleTalkOpen,pc]
    clr.w d0
    tst.b [a7]+
    bne Return
    move.b [PortBUse].w,d1
    bmi PortFree
    moveq #ERROR_PORT_IN_USE,d0
    bra Return

    ; The settings have to have the port for AppleTalk, or for nothing.
    PortFree:
    move.b [SPConfig].w,d0
    andi.b #15,d0
    subq.b #1,d0
    ble Open
    moveq #ERROR_PORT_NOT_SET,d0
    bra Return
    Open:
    suba.w #IO_PARAM_BYTES,a7
    movea.l a7,a0
    lea [DriverNames,pc],a1
    move.l a1,[IoParam::NAME,a0]
    clr.b [IoParam::PERMISSION,a0]
    Trap Open
    adda.w #IO_PARAM_BYTES,a7
    Return:
    move.w d0,[4,a7]
    rts
.endproc

;; The routine for the datagrams at the sockets of <OpenDatagramSocket>, for a program that has none of its own.
;; AppleTalk calls it in an interrupt. It gives the datagram to the first <WaitingRead> of the socket. No one uses it
;; here.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, a3 = after the headers, a4 = <ReadBytes>, d0 = the socket, a byte, d1 = how
;;   many bytes are left to read, a word
;; Out: d0-d3, a0-a1, a3, a5 = changed
;; Keeps: d4-d7, a2
.proc ListenForDatagrams
    moveq #FIRST_DATAGRAM_BYTES,d3
    cmp.w d3,d1
    bcc ReadFirst
    move.w d1,d3
    ReadFirst:
    lea [DatagramRead,pc],a5
    move.l a3,[ReadDatagram::HEADERS,a5]

    ; D2 keeps how many bytes this reads, and the socket.
    move.w d3,d2
    swap d2
    move.b d0,d2
    tst.w d3
    beq FindListener
    jsr [a4]
    bne Return
    FindListener:
    lea [ListenedSockets,pc],a3
    moveq #LISTENED_SOCKETS - 1,d3
    NextSocket:
    cmp.b [0,a3,d3.w],d2
    dbeq d3,NextSocket
    bne Ignore
    lsl.w #2,d3
    move.w d3,[a5]
    movea.l [ListenedSocket::READS,a3,d3.w],a3
    move.l a3,d0
    beq Ignore
    movea.l [WaitingRead::RECORD,a3],a3
    movea.l [a3],a3
    move.w [DatagramRecord::ROOM,a3],d3
    movea.l [DatagramRecord::DATA,a3],a3

    ; The rest of the datagram goes after the room for the first bytes.
    swap d2
    adda.w d2,a3
    sub.w d2,d3
    jsr [REST_OF_PACKET,a4]
    bne Return
    bra GiveDatagram
    Return:
    rts
    Ignore:
    moveq #0,d3
    jmp [REST_OF_PACKET,a4]

    ; It is all there. Fills in the program's record.
    GiveDatagram:
    tst.w d3
    bge HaveResult
    move.w #ERROR_DATAGRAM_ROOM,d0
    HaveResult:
    move.l a2,-[a7]
    lea [DatagramRead,pc],a1
    lea [ListenedSockets,pc],a2
    move.w [a1],d1
    movea.l [ListenedSocket::READS,a2,d1.w],a2
    movea.l [WaitingRead::RECORD,a2],a0
    movea.l [a0],a0
    move.w [DatagramRecord::ROOM,a0],d1
    sub.w d3,d1
    move.w d1,[DatagramRecord::ACTUAL,a0]

    ; The first bytes come from after the headers, where `.MPP` has read them.
    movea.l [ReadDatagram::HEADERS,a1],a3
    movea.l [DatagramRecord::DATA,a0],a2
    cmp.w [DatagramRecord::ROOM,a0],d2
    ble NextByte
    move.w [DatagramRecord::ROOM,a0],d2
    NextByte:
    subq.w #1,d2
    blt BytesDone
    move.b [0,a3,d2.w],[0,a2,d2.w]
    bra NextByte
    BytesDone:
    movea.l [a7]+,a2
    move.w d0,[DatagramRecord::RESULT,a0]
    clr.b [DatagramRecord::TYPE,a0]
    move.b [DatagramHeader::TYPE - DatagramHeader::SIZE,a3],[DatagramRecord::TYPE + 1,a0]
    move.b [DatagramHeader::FROM_SOCKET - DatagramHeader::SIZE,a3],[DatagramRecord::ADDRESS + 3,a0]
    clr.b [DatagramRecord::NODE,a0]
    move.b [MppVariable::TO,a2],[DatagramRecord::NODE + 1,a0]
    move.w [a1],d2
    move.w d2,d1
    lsr.w #2,d1
    lea [ListenedSockets,pc],a1
    cmpi.b #LinkType::SHORT_DATAGRAM,[MppVariable::TYPE,a2]
    bne LongHeader
    move.b [MppVariable::FROM,a2],[DatagramRecord::ADDRESS + 2,a0]
    clr.w [DatagramRecord::ADDRESS,a0]
    movea.l [ListenedSocket::READS,a1,d2.w],a3
    bra Done
    LongHeader:
    move.b [DatagramHeader::FROM_NODE - DatagramHeader::SIZE,a3],[DatagramRecord::ADDRESS + 2,a0]
    move.w [DatagramHeader::FROM_NETWORK - DatagramHeader::SIZE,a3],[DatagramRecord::ADDRESS,a0]
    tst.w [DatagramHeader::CHECKSUM - DatagramHeader::SIZE,a3]
    movea.l [ListenedSocket::READS,a1,d2.w],a3
    beq Done
    tst.w d0
    bne Done
    bsr.w SumDatagram
    beq Done
    tst.b [WaitingRead::REPORTS_CHECKSUM,a3]
    beq End
    move.w #ERROR_DATAGRAM_CHECKSUM,[DatagramRecord::RESULT,a0]

    ; Tells the program, by an event or by the socket's flag, and takes the call out of the list.
    Done:
    movea.l [WaitingRead::RECORD,a3],a0
    Trap HUnlock
    tst.b [WaitingRead::GOES_ON,a3]
    beq Waited
    move.l a0,d0
    movea.w #APPLETALK_EVENT,a0
    Trap PostEvent
    bra Unlink
    Waited:
    st [ListenedSocket::DONE,a1,d1.w]
    Unlink:
    move.l [a3],[ListenedSocket::READS,a1,d2.w]
    movea.l [WaitingRead::HANDLE,a3],a0
    jsr [KeepDoneRead,pc]
    End:
    rts
.endproc

;; Makes a datagram's checksum, of its headers from the networks on and of its data.
;; In: a0 = the <DatagramRecord>, a2 = <MppVariable>
;; Out: zero = set if it is the one in the headers, d3 = the difference, d0 = changed
;; Keeps: d1-d2, d4-d7, a0-a7
.proc SumDatagram
    movem.l d1/a1,-[a7]
    clr.w d3
    lea [MppVariable::TO_NETWORK,a2],a1
    moveq #DatagramHeader::SIZE - DatagramHeader::TO_NETWORK,d1
    bsr AddToDatagramSum
    movea.l [DatagramRecord::DATA,a0],a1
    move.w [DatagramRecord::ACTUAL,a0],d1
    bsr AddToDatagramSum
    tst.w d3
    bne HaveSum
    subq.w #1,d3
    HaveSum:
    sub.w [MppVariable::CHECKSUM,a2],d3
    movem.l [a7]+,d1/a1
    rts
.endproc

;; Adds bytes to a checksum. For 0 it adds 65,536 of them.
;; In: d1 = how many, a word, a1 = the bytes, d3 = the checksum, a word
;; Out: d3 = the new one, d0-d1, a1 = changed
;; Keeps: d2, d4-d7, a0, a2-a7
.proc AddToDatagramSum
    clr.w d0
    subq.w #1,d1
    NextByte:
    move.b [a1]+,d0
    add.w d0,d3
    rol.w #1,d3
    dbf d1,NextByte
    rts
.endproc

;; Finds a socket among the <ListenedSockets>.
;; In: d3 = its number, a byte
;; Out: zero = set if it is there, d1 = its place, a word, a1 = <ListenedSockets>
;; Keeps: d0, d2-d7, a0, a2-a7
.proc FindListenedSocket
    lea [ListenedSockets,pc],a1
    moveq #LISTENED_SOCKETS - 1,d1
    NextSocket:
    cmp.b [0,a1,d1.w],d3
    dbeq d1,NextSocket
    rts
.endproc

;; Opens a socket for datagrams.
;; In: 4(a7) = the routine for its datagrams, or 0 for <ListenForDatagrams>, 8(a7) = the address of a word for its
;;   number, with 0 there to get any one
;; Out: a7 = without the parameters, (a7) = 0, or the error, the word of the number = the number, d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
;; Also: DDPOpenSocket (INSIDEMAC3)
.proc OpenDatagramSocket
    jsr [DisposeDoneReads,pc]
    move.l [a7]+,d2
    movea.l [a7]+,a1
    move.l a1,d1
    bne HaveListener
    lea [ListenForDatagrams,pc],a1
    move.l a1,d1
    HaveListener:
    movea.l [a7]+,a1
    move.l d3,-[a7]
    move.b [1,a1],d3
    suba.w #IO_PARAM_BYTES,a7
    movea.l a7,a0
    move.b d3,[MppParam::SOCKET,a0]
    move.l d1,[MppParam::ADDRESS,a0]
    move.w #MppControl::OPEN_SOCKET,[MppParam::CODE,a0]
    move.w #MPP_REFERENCE,[IoParam::REFERENCE,a0]
    Trap Control
    tst.w d0
    bne Return
    move.b [MppParam::SOCKET,a0],d3
    move.b d3,[1,a1]
    lea [ListenForDatagrams,pc],a0
    cmpa.l d1,a0
    bne Return
    lea [ListenedSockets,pc],a1

    ; Puts it into the <ListenedSockets>.
    move.w #LISTENED_SOCKETS - 1,d1
    NextSocket:
    tst.b [0,a1,d1.w]
    dbeq d1,NextSocket
    bne NoRoom
    move.b d3,[0,a1,d1.w]
    clr.b [ListenedSocket::DONE,a1,d1.w]
    lsl.w #2,d1
    clr.l [ListenedSocket::READS,a1,d1.w]
    bra Return
    NoRoom:
    move.w #ERROR_SOCKET,d0
    Return:
    adda.w #IO_PARAM_BYTES,a7
    jmp [ReturnToPascal,pc]
.endproc

;; Closes a socket for datagrams, and ends the calls that wait at it.
;; In: 4(a7) = its number, a word
;; Out: a7 = without the parameters, (a7) = 0, or the error, d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
;; Also: DDPCloseSocket (INSIDEMAC3)
.proc CloseDatagramSocket
    jsr [DisposeDoneReads,pc]
    move.l [a7]+,d2
    move.w [a7]+,d0
    move.l d3,-[a7]
    move.b d0,d3
    suba.w #IO_PARAM_BYTES,a7
    movea.l a7,a0
    move.b d3,[MppParam::SOCKET,a0]
    move.w #MppControl::CLOSE_SOCKET,[MppParam::CODE,a0]
    move.w #MPP_REFERENCE,[IoParam::REFERENCE,a0]
    Trap Control
    adda.w #IO_PARAM_BYTES,a7
    tst.b d0
    bne Return
    jsr [FindListenedSocket,pc]
    bne Return
    clr.b [0,a1,d1.w]
    clr.b [ListenedSocket::DONE,a1,d1.w]
    lsl.w #2,d1
    movea.l [ListenedSocket::READS,a1,d1.w],a0
    clr.l [ListenedSocket::READS,a1,d1.w]
    movea.l a0,a1
    NextRead:
    move.l a1,d0
    beq Return
    movea.l [WaitingRead::RECORD,a1],a0
    Trap HUnlock
    movea.l a1,a0
    Trap RecoverHandle
    movea.l [a1],a1
    jsr [KeepDoneRead,pc]
    bra NextRead
    Return:
    jmp [ReturnToPascal,pc]
.endproc

;; Gets one of the names that <AppleTalkCalls::LookUpName> has found.
;; In: 4(a7) = where to put its address, 8(a7) = where to put its three parts, each <NAME_PART_BYTES> after the other,
;;   12(a7) = which one to get, from 1 on, a word, 14(a7) = how many there are, a word, 16(a7) = the names
;; Out: a7 = without the parameters, (a7) = 0, or <ERROR_EXTRACT>, d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
;; Also: NBPExtract (INSIDEMAC3)
.proc ExtractName
    jsr [DisposeDoneReads,pc]
    lea [$0C,a7],a0
    move.w #ERROR_EXTRACT,d2
    move.w [a0]+,d1
    beq Return
    cmp.w [a0]+,d1
    bhi Return
    movea.l [a0],a1

    ; Goes over the names before it: an address, a byte that tells apart names at one socket, and the three parts.
    NextName:
    subq.w #1,d1
    beq NameFound
    addq.w #5,a1
    clr.w d2
    move.b [a1],d2
    add.b [1,a1,d2.w],d2
    add.b [2,a1,d2.w],d2
    addq.b #3,d2
    adda.w d2,a1
    bra NextName
    NameFound:
    movea.l [4,a7],a0
    move.b [a1]+,[a0]+
    move.b [a1]+,[a0]+
    move.b [a1]+,[a0]+
    move.b [a1]+,[a0]+
    addq.w #1,a1
    moveq #NAME_PARTS,d2
    move.l [8,a7],d0
    NextPart:
    movea.l d0,a0
    move.b [a1],d1
    NextByte:
    move.b [a1]+,[a0]+
    subq.b #1,d1
    bcc NextByte
    addi.l #NAME_PART_BYTES,d0
    subq.w #1,d2
    bne NextPart
    Return:
    movea.l [a7]+,a1
    adda.w #$10,a7
    move.w d2,[a7]
    jmp [a1]
.endproc

;; The frame of <FillBytes>.
.enum FillFrame
    ;; The arguments: the address, the byte, in a long, and how many, a long.
    ADDRESS = 8
    BYTE = 12
    COUNT = 16
    ;; Where the registers are kept.
    SAVED = -$10
.endenum

;; Fills bytes with a value: C's `memset`.
;; In: 4(a7) = the arguments, as <FillFrame> has them
;; Out: d0 = the address
;; Keeps: d1-d7, a0-a7
.proc FillBytes
    link a6,#0
    movem.l d6-d7/a3-a4,-[a7]
    move.l [FillFrame::COUNT,a6],d6
    move.l [FillFrame::BYTE,a6],d7
    movea.l [FillFrame::ADDRESS,a6],a4
    movea.l a4,a3
    bra LookAtCount
    NextByte:
    move.b d7,[a4]+
    LookAtCount:
    move.l d6,d0
    subq.l #1,d6
    tst.l d0
    bhi NextByte
    move.l a3,d0
    movem.l [FillFrame::SAVED,a6],d6-d7/a3-a4
    unlk a6
    rts

    ; The routine's name, for debuggers.
    .byte $80 | 6, "memset", 0, 0, 0
.endproc
