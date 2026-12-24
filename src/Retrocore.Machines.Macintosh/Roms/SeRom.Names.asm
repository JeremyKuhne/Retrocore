; retrocore: style=strict
;; Macintosh SE ROM: names in an AppleTalk network ($433F22-$434677)
;;
;; The Name-Binding Protocol, a part of the driver .MPP. A program gives a name to one of its sockets, with three parts:
;; the object, the type and the zone. Other computers look for names by asking all at once, and each one answers for its
;; own.
;;
;; The calls here are a program's: they send the question several times, collect the answers, and finish at the end of
;; the time. Unlike the Macintosh Plus's ROM, this one can have <NAMES_CALLS> of them at once: while a call waits for
;; answers, it isn't in the driver's queue, so that the driver can take the next one. The answers to others' questions
;; are in <LookUpOwnNames>, for which the listener has the driver call itself.
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls and the records.

;; How many calls about names can be on at once.
NAMES_CALLS = 6

;; The variables for the programs' calls about names, as offsets from <MppVariable::NAMES>.
.enum NamesVariable
    ;; <NAMES_CALLS>, a byte. Nothing uses it.
    PLACES = 0
    ;; The number of each call's questions, or 0 for a free place: bytes.
    IDS = 2
    ;; The calls: a <WaitingCall> for each place.
    CALLS = 8
    ;; The socket that the questions come from: a byte.
    SOCKET = $74
    ;; The number that the last call got: a byte.
    ID = $75
    ;; The datagram's parts: its headers, the question's start, and the name.
    PARTS = $76
    ;; The question: a <NamesPacket> with one address.
    PACKET = $8A
    ;; The datagram's headers: a <DatagramHeader>.
    HEADERS = $91
    ;; How many bytes these are.
    SIZE = $A1
.endenum

;; A call that waits for answers, as offsets.
.enum WaitingCall
    ;; The address of its parameter block, a <NamesCall>.
    CALL = 0
    ;; The <Task> that runs at the end of the time for the answers, <AskAgain>.
    TASK = 4
    ;; How many bytes these are.
    SIZE = 18
.endenum

;; A packet of the Name-Binding Protocol, as offsets, with its first <NameEntry> from its address on.
.enum NamesPacket
    ;; What it is, <NamesQuestion>, in the high four bits, and how many names it has in the low ones.
    ;; Also: nbpControl (INSIDEMAC3), nbpTCount (INSIDEMAC3)
    CONTROL = 0
    ;; The question's number, the same in the answer.
    ;; Also: nbpID (INSIDEMAC3)
    ID = 1
    ;; The first name's network, a word, node and socket, and a byte that tells the names of a socket from each other.
    ;; Also: nbpTuple (INSIDEMAC3)
    NETWORK = 2
    NODE = 4
    SOCKET = 5
    ENUMERATOR = 6
    ;; The name: three strings.
    NAME = 7
.endenum

;; <NamesPacket::CONTROL>, with one name.
.enum NamesQuestion
    ;; Has a bridge ask in all of a zone.
    ;; Also: brRq (INSIDEMAC3)
    BRIDGE = $11
    ;; Asks this network's computers.
    ;; Also: lkUp (INSIDEMAC3)
    LOOK_UP = $21
.endenum

;; <NamesPacket::CONTROL> of an answer, without the number of its names.
;; Also: lkUpReply (INSIDEMAC3)
NAMES_ANSWER = $30

;; How many names an answer has at the most.
;; Also: tupleMax (INSIDEMAC3)
MOST_NAMES = 15

;; The protocol type of the datagrams for names.
;; Also: nbp (INSIDEMAC3)
NAMES_TYPE = 2

;; The socket that the questions for a computer's names go to.
;; Also: nis (INSIDEMAC3)
NAMES_SOCKET = 2

;; A name of this computer, as offsets.
.enum NameEntry
    ;; The next one, or 0.
    ;; Also: ntLink (INSIDEMAC3)
    NEXT = 0
    ;; The network, a word, node and socket.
    ;; Also: ntTuple (INSIDEMAC3)
    NETWORK = 4
    NODE = 6
    ;; Also: ntSocket (INSIDEMAC3)
    SOCKET = 7
    ;; A byte that tells the names of a socket from each other.
    ENUMERATOR = 8
    ;; The name: three strings, the object, the type and the zone.
    ;; Also: ntEntity (INSIDEMAC3)
    NAME = 9
.endenum

;; The parameters of the control calls about names, as offsets. Not all of them have all.
.enum NamesCall
    ;; The call's code, one of <MppControl>, at <IoParam::CONTROL_CODE>: a word.
    CODE = $1A
    ;; How long to wait for answers each time, in 8 ticks: a byte.
    ;; Also: interval (INSIDEMAC3)
    INTERVAL = $1C
    ;; How many times to ask: a byte, counted down.
    ;; Also: count (INSIDEMAC3)
    COUNT = $1D
    ;; The name, or for <MppControl::REGISTER_NAME> its <NameEntry>.
    ;; Also: entityPtr (INSIDEMAC3), ntQElPtr (INSIDEMAC3)
    NAME = $1E
    ;; For <MppControl::REGISTER_NAME>, a byte that isn't 0 to ask whether another has the name; for
    ;; <MppControl::CONFIRM_NAME>, the address; for <MppControl::LOOK_UP_NAME>, the buffer for the names.
    ;; Also: verifyFlag (INSIDEMAC3), confirmAddr (INSIDEMAC3), retBuffPtr (INSIDEMAC3)
    ADDRESS = $22
    ;; For <MppControl::CONFIRM_NAME>, the name's socket now, a byte; for <MppControl::LOOK_UP_NAME>, the buffer's size:
    ;; a word.
    ;; Also: newSocket (INSIDEMAC3), retBuffSize (INSIDEMAC3)
    SIZE = $26
    ;; For <MppControl::LOOK_UP_NAME> while it waits, where in the buffer the next names go, a long, and how many bytes
    ;; there are yet, a word: over the queue's link and the block's name.
    PLACE = 0
    ROOM = $12
    ;; How many names are wanted, and how many have come: words.
    ;; Also: maxToGet (INSIDEMAC3)
    MOST = $28
    ;; Also: numGotten (INSIDEMAC3)
    FOUND = $2A
.endenum

;; A block for the answers to other computers' questions, as offsets. It is the parameter block of the call that
;; <NamesListener> makes. The question is read into it, and its answer sent from it.
.enum NamesLookup
    ;; The call's code, or 0 while there is no question: a word. <MppVariable::LOOKUP> is the address of this.
    CODE = $1A
    ;; The question, a <NamesPacket>, of which the first two bytes become the answer's.
    PACKET = $1C
    ;; The address that the question comes from, and that the answer goes to.
    NETWORK = $1E
    NODE = $20
    SOCKET = $21
    ;; The answer's <DatagramHeader>, over the question's name.
    HEADERS = $1F
    ;; The name that is looked for.
    NAME = $23
    ;; Set when the answer is sent.
    SENT = $2F
    ;; The answer's parts.
    PARTS = $30
    ;; How many bytes this has.
    SIZE = $98
.endenum

;; The most bytes of a question that are read.
MOST_QUESTION_BYTES = NamesLookup::SIZE - NamesLookup::PACKET

;; In a name that is looked for, any object or type; and in one of this computer's, its zone.
;; Also: equals (INSIDEMAC3)
ANY_NAME = '='
;; Also: star (INSIDEMAC3)
OWN_ZONE = '*'

;; The control calls about names: <MppVariable::MORE_CALLS>.
;; In: d3 = the call's code, counted from <MppControl::ANSWER_LOOKUP>, a word, or below 0 for a heap that is made anew,
;;   a0 = the parameter block, d1 = its <NamesCall::INTERVAL>, a byte, a1 = its <NamesCall::NAME>, a2 = <MppVariable>
.proc NamesControl
    subq.w #MppControl::LOAD_NAMES - MppControl::ANSWER_LOOKUP,d3
    bmi GoodbyeToNames
    add.w d3,d3
    lea [NamesCalls,pc],a3
    adda.w d3,a3
    move.w [a3],d3
    lea [NamesControl,pc],a3
    adda.w d3,a3
    move.l a3,-[a7]
    movea.l [MppVariable::NAMES,a2],a3
    rts
.endproc

;; The routines for the calls from <MppControl::LOAD_NAMES> on, as offsets from <NamesControl>. Each gets
;; <NamesVariable> in A3.
NamesCalls:
    .dbyt MakeNamesVariables - NamesControl, ConfirmName - NamesControl, LookUpName - NamesControl
    .dbyt ForgetName - NamesControl, RegisterName - NamesControl, EndNamesCall - NamesControl
    .dbyt RegisterName::NoError - NamesControl, SetSelfSend - NamesControl

;; Ends all calls that wait when a program's heap is made anew: takes away their tasks, but doesn't free their places.
;; In: a2 = <MppVariable>
;; Out: d0, d2-d3, a0, a3 = changed
.proc GoodbyeToNames
    movea.l [MppVariable::NAMES,a2],a3
    moveq #NAMES_CALLS - 1,d2
    NextCall:
    tst.b [NamesVariable::IDS,a3,d2.w]
    beq NoCall
    move.w d2,d3
    mulu #WaitingCall::SIZE,d3
    lea [NamesVariable::CALLS + WaitingCall::TASK,a3,d3.w],a0
    Trap VRemove
    NoCall:
    subq.w #1,d2
    bpl NextCall
    Done:
    rts
.endproc

;; Makes the <NamesVariable>s, and opens a socket for the questions of this computer.
;; In: a2 = <MppVariable>
;; Out: d0 = the result, a word, d1-d2, a0-a1, a3 = changed
.proc MakeNamesVariables
    move.l #NamesVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne Done
    lea [AnswerListener,pc],a1
    movea.l [MppVariable::DATAGRAMS,a2],a3
    clr.w d1
    jsr [DatagramRoutines::Second - DatagramRoutines,a3]
    tst.w d0
    bne NoSocket
    move.b d1,[NamesVariable::SOCKET,a0]
    move.b #NAMES_CALLS,[a0]
    move.l a0,[MppVariable::NAMES,a2]
    Done:
    rts
    NoSocket:
    move.w d0,d1
    Trap DisposPtr
    move.w d1,d0
    rts
.endproc

;; Ends a call that waits: <MppControl::END_NAMES_CALL>.
.proc EndNamesCall
    movea.l [IoParam::CONTROL_PARAMETERS,a0],a0
    move.w #ERROR_REQUEST_ENDED & $FFFF,d0
    bsr.w FinishNamesCall::WithResult
    bra RegisterName::GiveResult
.endproc

;; Sets whether this computer gets its own packets: <MppControl::SEND_TO_SELF>.
.proc SetSelfSend
    move.b [MppVariable::SELF_SEND,a2],[IoParam::CONTROL_PARAMETERS + 1,a0]
    move.b [IoParam::CONTROL_PARAMETERS,a0],[MppVariable::SELF_SEND,a2]
    bra RegisterName::NoError
.endproc

;; Asks whether a name is still at an address: <MppControl::CONFIRM_NAME>.
.proc ConfirmName
    bra.w AskForName
.endproc

;; Gives this computer a name: <MppControl::REGISTER_NAME>. The first one opens <NAMES_SOCKET>.
.proc RegisterName
    move.l a0,d3
    tst.l [MppVariable::NAMES_ROUTINES,a2]
    bmi SocketOpen
    move.l #NamesLookup::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne GoToFailed
    adda.w #NamesLookup::CODE,a0
    move.l a0,[MppVariable::LOOKUP,a2]
    movem.l d1/a1/a3,-[a7]
    moveq #NAMES_SOCKET,d1
    movea.l [MppVariable::NAMES_ROUTINES,a2],a1
    addq.w #NamesRoutines::Third - NamesRoutines,a1
    movea.l [MppVariable::DATAGRAMS,a2],a3
    jsr [DatagramRoutines::Second - DatagramRoutines,a3]
    movem.l [a7]+,d1/a1/a3
    tst.w d0
    beq SocketOpened
    move.w #ERROR_NAME_SOCKET,d0
    bra GoToFailed
    SocketOpened:
    bset #7,[MppVariable::NAMES_ROUTINES,a2]
    movea.l d3,a0
    SocketOpen:
    tst.b [NamesCall::ADDRESS,a0]
    beq Add
    adda.w #NameEntry::NAME,a1
    bsr.w IsNameWaiting
    bne Taken
    bsr FindName
    beq.w AskForName
    Taken:
    move.w #ERROR_NAME_TAKEN,d0
    GoToFailed:
    bra GiveResult
    Add:
    bsr AddNameEntry

    ;; Ends the driver's call without an error.
    NoError:
    clr.w d0

    ;; Ends the driver's call.
    ;; In: d0 = the result, a word
    GiveResult:
    movea.l [PortBInput].w,a1
    movea.l [JIODone].w,a0
    jmp [a0]
.endproc

;; Adds a name to this computer's. The names of a socket get numbers from 1 on.
;; In: a1 = the <NameEntry>, a2 = <MppVariable>
;; Out: d1-d2, a3 = changed
;; Keeps: d0, d3-d7, a0-a2, a4-a7
.proc AddNameEntry
    clr.w d2
    move.b [NameEntry::SOCKET,a1],d1
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    NextNumber:
    addq.w #1,d2
    lea [MppVariable::FIRST_NAME,a2],a3
    NextName:
    tst.l [a3]
    beq NumberFree
    movea.l [a3],a3
    cmp.b [NameEntry::SOCKET,a3],d1
    bne NextName
    tst.b d2
    beq NextName
    cmp.b [NameEntry::ENUMERATOR,a3],d2
    beq NextNumber
    bra NextName
    NumberFree:
    move.b [a2],[NameEntry::NODE,a1]
    move.b d2,[NameEntry::ENUMERATOR,a1]
    clr.l [a1]
    move.l a1,[a3]
    move [a7]+,sr
    rts
.endproc

;; Removes a name of this computer: <MppControl::REMOVE_NAME>.
.proc ForgetName
    move.w #ERROR_NAME_NOT_FOUND,d0
    bsr FindName
    beq RegisterName::GiveResult
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    lea [MppVariable::FIRST_NAME,a2],a0
    NextName:
    cmp.l [a0],d3
    beq Found
    movea.l [a0],a0
    bra NextName
    Found:
    movea.l d3,a1
    move.l [a1],[a0]
    move [a7]+,sr
    bra RegisterName::NoError
.endproc

;; Finds one of this computer's names.
;; In: a1 = the name, a2 = <MppVariable>
;; Out: d3 = its <NameEntry>, or 0, a long, zero = set for 0
;; Keeps: d0-d2, d4-d7, a0-a7
.proc FindName
    movem.l d0-d1/a0-a3,-[a7]
    movea.l a1,a3
    lea [MppVariable::FIRST_NAME,a2],a2
    moveq #0,d3
    NextName:
    tst.l [a2]
    beq Done
    movea.l [a2],a2
    movea.l a2,a0
    movea.l a3,a1
    bsr CompareEntry
    bne NextName
    move.l a2,d3
    Done:
    movem.l [a7]+,d0-d1/a0-a3
    rts
.endproc

;; Compares a name with one of this computer's.
;; In: a0 = the <NameEntry>, a1 = the name
;; Out: zero = set if the object and the type are the same, d0-d1, a0 = changed
;; Keeps: d2-d7, a2-a7
.proc CompareEntry
    clr.w d0
    move.b [a1],d0
    add.b [1,a1,d0.w],d0
    addq.w #2,d0 ; The object and the type: the string of both is compared as one.
    move.w d0,d1
    swap d0
    move.w d1,d0
    adda.w #NameEntry::NAME,a0
    Trap CmpString
    tst.w d0
    rts
.endproc

;; Finds out whether a call that gives this computer a name still waits for answers.
;; In: a1 = the name, a3 = <NamesVariable>
;; Out: d3 = -1 if so, or 0, a word, with the flags for it
;; Keeps: d0-d2, d4-d7, a0-a7
.proc IsNameWaiting
    movem.l d0-d2/a0-a1,-[a7]
    moveq #0,d3
    moveq #NAMES_CALLS - 1,d2
    NextCall:
    tst.b [NamesVariable::IDS,a3,d2.w]
    dbne d2,NextCall
    beq Done
    move.w d2,d1
    mulu #WaitingCall::SIZE,d1
    movea.l [NamesVariable::CALLS + WaitingCall::CALL,a3,d1.w],a0
    cmpi.w #MppControl::REGISTER_NAME,[NamesCall::CODE,a0]
    bne Other
    movea.l [NamesCall::NAME,a0],a0
    move.l a1,-[a7]
    bsr CompareEntry
    movea.l [a7]+,a1
    bne Other
    moveq #-1,d3
    Done:
    movem.l [a7]+,d0-d2/a0-a1
    tst.w d3
    rts
    Other:
    subq.w #1,d2
    bmi Done
    bra NextCall
.endproc

;; Looks for names in the network: <MppControl::LOOK_UP_NAME>.
.proc LookUpName
    clr.w [NamesCall::FOUND,a0]
.endproc

;; Sends the question for a name, and starts the time for the answers. The call leaves the driver's queue then, and the
;; driver takes the next one.
;; In: a0 = the <NamesCall>, a1 = the name, a2 = <MppVariable>, a3 = <NamesVariable>, d1 = <NamesCall::INTERVAL>, a byte
.proc AskForName
    move.w #ERROR_MANY_REQUESTS & $FFFF,d0
    moveq #NAMES_CALLS - 1,d2
    NextPlace:
    tst.b [NamesVariable::IDS,a3,d2.w]
    dbeq d2,NextPlace
    bne.w RegisterName::GiveResult
    NextId:
    addq.b #1,[NamesVariable::ID,a3]
    beq NextId ; 0 is a free place.
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    move.b [NamesVariable::ID,a3],[NamesVariable::IDS,a3,d2.w]
    mulu #WaitingCall::SIZE,d2
    lea [NamesVariable::CALLS,a3,d2.w],a2
    move.l a0,[a2]+
    move [a7]+,sr
    movea.l a2,a0
    addq.w #Task::TYPE,a2
    move.w #VERTICAL_BLANKING_TASK,[a2]+
    pea [AskAgain,pc]
    move.l [a7]+,[a2]+
    lsl.w #3,d1
    andi.w #$03FF,d1 ; the interval's low seven bits, times 8, in ticks
    move.w d1,[a2]+
    Trap VInstall
    movea.l [ABusVars].w,a2
    bsr BuildQuestion
    lea [NamesVariable::PARTS,a3],a1
    movea.l [MppVariable::DATAGRAMS,a2],a0
    clr.b d3
    jsr [a0]

    ; Takes the call out of the driver's queue.
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    movea.l [PortBInput].w,a1
    bclr #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    movea.l [DeviceEntry::FIRST_REQUEST,a1],a0
    move.l [a0],[DeviceEntry::FIRST_REQUEST,a1]
    bne NotLast
    clr.l [DeviceEntry::LAST_REQUEST,a1]
    NotLast:
    cmpi.w #MppControl::LOOK_UP_NAME,[NamesCall::CODE,a0]
    bne StartNext
    move.l [NamesCall::ADDRESS,a0],[a0] ; <NamesCall::PLACE>
    move.w [NamesCall::SIZE,a0],[NamesCall::ROOM,a0]

    ; Has the driver start the next call, if there is one.
    ; In: a1 = the driver's <DeviceEntry>, and the status register on the stack
    StartNext:
    move.l [DeviceEntry::FIRST_REQUEST,a1],d0
    beq NoNext
    movea.l d0,a0
    moveq #0,d0
    bset #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    move [a7]+,sr
    jsr [ControlMpp,pc]
    moveq #0,d0
    rts
    NoNext:
    move [a7]+,sr
    rts
.endproc

;; Makes the datagram with a call's question in <NamesVariable>. It goes to the address that a call for
;; <MppControl::CONFIRM_NAME> has, or to a bridge, which asks in all of the zone, or without one to all computers of
;; this network.
;; In: d2 = the <WaitingCall>, as an offset from the first, a long, a1 = the name, a2 = <MppVariable>, a3 =
;;   <NamesVariable>
;; Out: d1 = the socket that sends it, a byte, d0, d2-d3, a0-a1 = changed
;; Keeps: d4-d7, a2-a7
.proc BuildQuestion
    movea.l [NamesVariable::CALLS + WaitingCall::CALL,a3,d2.w],a0
    divu #WaitingCall::SIZE,d2
    move.b [NamesVariable::IDS,a3,d2.w],[NamesVariable::PACKET + NamesPacket::ID,a3]
    moveq #NamesQuestion::LOOK_UP,d3
    cmpi.w #MppControl::CONFIRM_NAME,[NamesCall::CODE,a0]
    bne ToAll
    move.l [NamesCall::ADDRESS,a0],d2
    lsr.w #8,d2
    bra AddressKnown

    ; D2 is the network, a word, and the node, a word.
    ToAll:
    moveq #0,d2
    st d2
    move.b [MppVariable::BRIDGE,a2],d0
    beq AddressKnown
    moveq #NamesQuestion::BRIDGE,d3
    move.b d0,d2
    AddressKnown:
    move.l a1,d0
    lea [NamesVariable::PARTS + 2,a3],a1
    lea [NamesVariable::HEADERS,a3],a0
    move.l a0,[a1]+
    move.b #NAMES_SOCKET,[DatagramHeader::TO_SOCKET,a0]
    move.b d2,[DatagramHeader::TO_NODE,a0]
    swap d2
    move.w d2,[DatagramHeader::TO_NETWORK,a0]
    move.b #NAMES_TYPE,[DatagramHeader::TYPE,a0]
    move.w #NamesPacket::NAME,[a1]+
    lea [NamesVariable::PACKET,a3],a0
    move.l a0,[a1]+
    move.b d3,[a0]
    addq.w #NamesPacket::NETWORK,a0
    move.w [MppVariable::NETWORK,a2],[a0]+
    move.b [a2],[a0]+
    move.b [NamesVariable::SOCKET,a3],d1
    move.b d1,[a0]
    movea.l d0,a0
    clr.w d2
    move.b [a0],d2
    add.b [1,a0,d2.w],d2 ; The three strings' lengths.
    add.b [2,a0,d2.w],d2
    addq.b #3,d2
    move.w d2,[a1]+
    move.l a0,[a1]+
    clr.w [a1]
    rts
.endproc

;; The task at the end of the time for answers: asks again, or finishes the call.
;; In: a0 = the <Task>
.proc AskAgain
    movea.l [ABusVars].w,a2
    movea.l [PortBInput].w,a3
    lea [-WaitingCall::TASK,a0],a1
    move.l a1,d2
    movea.l [a1],a1
    subq.b #1,[NamesCall::COUNT,a1]
    beq TimeOver
    bset #ACTIVE_BIT,[DeviceEntry::STATE,a3]
    beq Ask

    ; The driver is at work: tries it again at the next tick.
    Later:
    move.w #1,[Task::COUNT,a0]
    addq.b #1,[NamesCall::COUNT,a1]
    rts
    Ask:
    movea.l [MppVariable::NAMES,a2],a3
    clr.w d0
    move.b [NamesCall::INTERVAL,a1],d0
    lsl.w #3,d0
    move.w d0,[Task::COUNT,a0]
    move.w [NamesCall::CODE,a1],d3
    movea.l [NamesCall::NAME,a1],a1
    cmpi.w #MppControl::REGISTER_NAME,d3
    bne NameKnown
    adda.w #NameEntry::NAME,a1
    NameKnown:
    lea [NamesVariable::CALLS,a3],a0
    sub.l a0,d2
    ext.l d2
    bsr.w BuildQuestion
    lea [NamesVariable::PARTS,a3],a1
    movea.l [MppVariable::DATAGRAMS,a2],a0
    clr.b d3
    jsr [a0]
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    movea.l [PortBInput].w,a1
    bclr #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    bra.w AskForName::StartNext

    ; Not while <AskForName> still works on the call.
    TimeOver:
    btst #ACTIVE_BIT,[DeviceEntry::STATE,a3]
    beq Finish
    cmpa.l [DeviceEntry::FIRST_REQUEST,a3],a1
    beq Later

    ; Without an answer, a new name is free, and an old one isn't confirmed.
    Finish:
    movea.l [MppVariable::NAMES,a2],a3
    move.w [NamesCall::CODE,a1],d0
    movea.l a1,a0
    movea.l [NamesCall::NAME,a1],a1
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    tst.w [IoParam::RESULT,a0]
    ble Finished
    cmpi.w #MppControl::REGISTER_NAME,d0
    beq AddIt
    cmpi.w #MppControl::CONFIRM_NAME,d0
    bne NoError
    move.w #ERROR_NAME_NOT_CONFIRMED,d0
    bra WithResult
    AddIt:
    bsr.w AddNameEntry
    NoError:
    moveq #0,d0
    WithResult:
    bsr FinishNamesCall::WithResult
    Finished:
    move [a7]+,sr
    rts
.endproc

;; Finishes a call that waits, without an error: gives it its result, frees its place, and calls its completion routine.
;; In: a0 = the <NamesCall>, a2 = <MppVariable>
;; Out: d0 = 0, or <ERROR_NO_TRANSACTION> if it doesn't wait, a word, d1-d3, a0-a1, a3 = changed
.proc FinishNamesCall
    moveq #0,d0

    ;; Finishes a call that waits.
    ;; In: a0 = the <NamesCall>, a2 = <MppVariable>, d0 = its result, a word
    ;; Out: d0 = 0, or <ERROR_NO_TRANSACTION> if it doesn't wait, a word, d1-d3, a0-a1, a3 = changed
    WithResult:
    movea.l [MppVariable::NAMES,a2],a3
    moveq #NAMES_CALLS - 1,d2
    NextCall:
    tst.b [NamesVariable::IDS,a3,d2.w]
    dbne d2,NextCall
    beq NotFound
    move.w d2,d3
    mulu #WaitingCall::SIZE,d3
    move.l [NamesVariable::CALLS + WaitingCall::CALL,a3,d3.w],d1
    sub.l a0,d1
    and.l [Lo3Bytes].w,d1
    bne Other
    move.w d0,[IoParam::RESULT,a0]

    ; A task with a count of 0 is the one that runs now.
    lea [NamesVariable::CALLS + WaitingCall::TASK,a3,d3.w],a1
    tst.w [Task::COUNT,a1]
    beq TaskGone
    exg a0,a1
    move.w d0,d1
    Trap VRemove
    move.w d1,d0
    movea.l a1,a0
    TaskGone:
    clr.b [NamesVariable::IDS,a3,d2.w]
    move.l [IoParam::COMPLETION,a0],d1
    beq Finished
    movea.l d1,a1
    tst.w d0
    jsr [a1]
    Finished:
    moveq #0,d0
    rts
    Other:
    subq.w #1,d2
    bpl NextCall
    NotFound:
    move.w #ERROR_NO_TRANSACTION & $FFFF,d0
    rts
.endproc

;; Goes on for <AnswerListener> with a call that takes only one answer: any to <MppControl::REGISTER_NAME> says that
;; another computer has the name, and one to <MppControl::CONFIRM_NAME> where the name is now.
;; In: a5 = the <NamesCall>, the rest as for <AnswerListener>
.proc TakeOneAnswer
    move.l a5,d2
    cmpi.w #MppControl::REGISTER_NAME,[NamesCall::CODE,a5]
    beq Taken
    moveq #4,d3 ; The address.
    jsr [REST_OF_PACKET,a4]
    bne Done
    move.b -[a3],d0
    movea.l [MppVariable::NAMES,a2],a3
    movea.l d2,a0
    move.b d0,[NamesCall::SIZE,a0]
    cmp.b [NamesCall::ADDRESS + 3,a0],d0
    beq FinishNamesCall
    move.w #ERROR_NAME_MOVED,d0
    bra.w FinishNamesCall::WithResult
    Taken:
    jsr [REST_OF_PACKET,a4]
    bne Done
    movea.l d2,a0
    move.w #ERROR_NAME_TAKEN,d0
    bra.w FinishNamesCall::WithResult
    Done:
    rts
    Skip:
    clr.w d3
    jmp [REST_OF_PACKET,a4]
.endproc

;; The listener of <NamesVariable::SOCKET>: takes the answers to this computer's question.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, a3 = after the datagram's header, a4 = the routines that read a packet,
;;   d1 = how many bytes there are yet, a word
.proc AnswerListener
    moveq #NamesPacket::NETWORK,d3
    jsr [a4]
    bne TakeOneAnswer::Done
    movea.l [MppVariable::NAMES,a2],a5

    ; Which call is it for? The search goes back from the last number.
    lea [NamesVariable::IDS + NAMES_CALLS,a5],a5
    moveq #NAMES_CALLS - 1,d2
    move.b -[a3],d0
    beq TakeOneAnswer::Skip
    NextCall:
    cmp.b -[a5],d0
    dbeq d2,NextCall
    bne TakeOneAnswer::Skip
    suba.w d2,a5
    mulu #WaitingCall::SIZE,d2
    addq.w #NamesVariable::CALLS - NamesVariable::IDS,a5
    movea.l [WaitingCall::CALL,a5,d2.w],a5
    move.b -[a3],d2
    cmpi.w #MppControl::LOOK_UP_NAME,[NamesCall::CODE,a5]
    bne TakeOneAnswer

    ; Reads the names into the program's buffer, behind those that are there.
    movea.l [a5],a3
    move.w [NamesCall::ROOM,a5],d3
    move.l a5,-[a7]
    jsr [REST_OF_PACKET,a4]
    movea.l [a7]+,a1
    bne TakeOneAnswer::Done
    subi.b #NAMES_ANSWER,d2
    ble TakeOneAnswer::Done
    cmpi.b #MOST_NAMES,d2
    bgt TakeOneAnswer::Done
    move.l a3,d1
    movea.l [MppVariable::NAMES,a2],a3
    clr.w d0

    ; If the buffer is too small, only the names that are there whole count.
    tst.w d3
    bpl NamesCounted
    clr.w d2
    movea.l [a1],a0
    NextWhole:
    addq.w #5,a0
    cmp.l a0,d1
    ble WholeCounted
    move.b [a0]+,d0
    adda.w d0,a0
    cmp.l a0,d1
    ble WholeCounted
    move.b [a0]+,d0
    adda.w d0,a0
    cmp.l a0,d1
    ble WholeCounted
    move.b [a0]+,d0
    adda.w d0,a0
    cmp.l a0,d1
    blt WholeCounted
    addq.w #1,d2
    bra NextWhole
    WholeCounted:
    tst.w d2
    beq.w TakeOneAnswer::Done
    NamesCounted:
    movem.l a2/a4-a6,-[a7]

    ; Drops the names that are there already, with the same address and <NamesPacket::ENUMERATOR>. A4 goes over the old
    ; ones, A5 over the new ones, and A6 is where the next one that is kept goes.
    clr.w d1
    move.l [NamesCall::ADDRESS,a1],d3
    movea.l [a1],a5
    movea.l a5,a6
    NextNew:
    movea.l d3,a4
    NextOld:
    cmpa.l [a1],a4
    beq New
    movea.l a4,a0
    movea.l a5,a2
    cmpm.b [a0]+,[a2]+
    bne NotSame
    cmpm.b [a0]+,[a2]+
    bne NotSame
    cmpm.b [a0]+,[a2]+
    bne NotSame
    cmpm.b [a0]+,[a2]+
    bne NotSame
    cmpm.b [a0]+,[a2]+
    beq Same
    NotSame:
    addq.w #5,a4
    move.b [a4],d0
    add.b [1,a4,d0.w],d0
    add.b [2,a4,d0.w],d0
    addq.w #3,d0
    adda.w d0,a4
    bra NextOld
    New:
    move.b [5,a5],d0
    add.b [6,a5,d0.w],d0
    add.b [7,a5,d0.w],d0
    addq.w #8,d0
    movea.l a5,a0
    adda.w d0,a5
    cmpa.l a0,a6
    beq InPlace
    movea.l a6,a1 ; A mistake: the rest still needs the call's address, which was here.
    adda.w d0,a6
    Trap BlockMove
    bra Kept
    InPlace:
    movea.l a5,a6
    Kept:
    addq.w #1,d1
    NextAnswer:
    subq.b #1,d2
    bne NextNew
    move.l a6,[a1]
    suba.l [NamesCall::ADDRESS,a1],a6
    move.w [NamesCall::SIZE,a1],d0
    sub.w a6,d0
    movem.l [a7]+,a2/a4-a6

    ; With as many as are wanted, or no room, the call is done, unless <AskForName> still works on it.
    movea.l a1,a0
    add.w [NamesCall::FOUND,a1],d1
    move.w d1,[NamesCall::FOUND,a1]
    cmp.w [NamesCall::MOST,a1],d1
    bpl EnoughFound
    move.w d0,[NamesCall::ROOM,a1]
    bne GoOn
    EnoughFound:
    movea.l [PortBInput].w,a3
    btst #ACTIVE_BIT,[DeviceEntry::STATE,a3]
    beq.w FinishNamesCall
    cmpa.l [DeviceEntry::FIRST_REQUEST,a3],a1
    bne.w FinishNamesCall
    GoOn:
    rts
    Same:
    addq.w #5,a5
    move.b [a5],d0
    add.b [1,a5,d0.w],d0
    add.b [2,a5,d0.w],d0
    addq.w #3,d0
    adda.w d0,a5
    bra NextAnswer
.endproc

;; For <MppVariable::NAMES_ROUTINES>: branches to the answer to another computer's question and to what is done when a
;; program's heap is made anew, and right after them the listener of <NAMES_SOCKET>.
.proc NamesRoutines
    bra GoToOwnNames
    Second:
    bra RemoveProgramNames
    Third:
.endproc

;; The listener for other computers' questions: reads one, and has the driver called to answer it, if none is on.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, a3 = after the datagram's header, a4 = the routines that read a packet,
;;   d1 = how many bytes there are yet, a word
.proc NamesListener
    movea.l [MppVariable::LOOKUP,a2],a3
    tst.w [a3]+
    bne Busy
    moveq #MOST_QUESTION_BYTES,d3
    jsr [REST_OF_PACKET,a4]
    bne Done

    ; This computer's own questions aren't answered, unless it sends to itself.
    movea.l [MppVariable::LOOKUP,a2],a0
    tst.b [MppVariable::SELF_SEND,a2]
    bne NotOwn
    move.b [NamesLookup::NODE - NamesLookup::CODE,a0],d0
    cmp.b [a2],d0
    bne NotOwn
    move.w [NamesLookup::NETWORK - NamesLookup::CODE,a0],d0
    cmp.w [MppVariable::NETWORK,a2],d0
    beq Done
    NotOwn:
    move.w #MppControl::ANSWER_LOOKUP,[a0]
    suba.w #NamesLookup::CODE,a0
    lea [LookupDone,pc],a1
    move.l a1,[IoParam::COMPLETION,a0]
    movea.l [PortBInput].w,a1
    move.w [DeviceEntry::REFERENCE,a1],[IoParam::REFERENCE,a0]
    Trap Control, ASYNCHRONOUS
    Done:
    rts
    Busy:
    clr.w d3
    jmp [REST_OF_PACKET,a4]
.endproc

;; Branches to <LookUpOwnNames>.
.proc GoToOwnNames
    bra LookUpOwnNames
.endproc

;; Takes away the names whose entries are between the system's heap and <BufPtr>, when a program's heap is made anew.
;; In: a2 = <MppVariable>
;; Out: d1, a0-a1, a3 = changed
.proc RemoveProgramNames
    lea [MppVariable::FIRST_NAME,a2],a3
    movea.l [SysZone].w,a0
    NextName:
    move.l [a3],d1
    beq Done
    and.l [Lo3Bytes].w,d1
    movea.l d1,a1
    cmpa.l [a0],a1
    bcs Keep
    cmpa.l [BufPtr].w,a1
    bcc Keep
    move.l [a1],[a3]
    bra NextName
    Keep:
    movea.l a1,a3
    bra NextName
    Done:
    rts
.endproc

;; Answers another computer's question with those of this computer's names that it fits: <MppControl::ANSWER_LOOKUP>.
;; In: a0 = the call's parameter block, a <NamesLookup>, a2 = <MppVariable>, d1 = the question's first byte, a word.
;;   Each comparison turns its bits, and those of <NamesQuestion::LOOK_UP> don't get to <MATCH_CASE> and <IGNORE_MARKS>
.proc LookUpOwnNames
    move.l [MppVariable::FIRST_NAME,a2],d2
    beq.w NoNames
    move sr,-[a7]
    move [MppVariable::STATUS_REGISTER,a2],sr
    movem.l a2/a4-a5,-[a7]
    movea.l a0,a4

    ; A2 becomes the routine that compares two strings, and the names that fit go onto the stack.
    move.w [CompareStringsTrap,pc],d0
    Trap GetTrapAddress
    movea.l a0,a2
    clr.w d3
    NextName:
    movea.l d2,a3
    adda.w #NameEntry::NAME,a3
    lea [NamesLookup::NAME,a4],a5
    movea.l a3,a1
    movea.l a5,a0
    cmpi.b #ANY_NAME,[1,a5]
    beq ObjectFits
    bsr.w CompareParts
    bne Other
    ObjectFits:
    clr.w d0
    move.b [a5]+,d0
    adda.w d0,a5
    movea.l a3,a1
    move.b [a1]+,d0
    adda.w d0,a1
    movea.l a5,a0
    cmpi.b #ANY_NAME,[1,a5]
    beq TypeFits
    bsr.w CompareParts
    bne Other
    TypeFits:
    move.l a3,-[a7]
    addq.w #1,d3
    Other:
    move.l [NameEntry::NEXT - NameEntry::NAME,a3],d2
    bne NextName
    tst.w d3
    beq.w End

    ; The answer's headers. They go over the question's name, which isn't needed any more.
    lea [NamesLookup::HEADERS,a4],a1
    lea [NamesLookup::NETWORK,a4],a5
    move.w [a5]+,[DatagramHeader::TO_NETWORK,a1]
    move.b [a5]+,[DatagramHeader::TO_NODE,a1]
    move.b [a5]+,[DatagramHeader::TO_SOCKET,a1]
    move.b #NAMES_TYPE,[DatagramHeader::TYPE,a1]
    move.l a1,[NamesLookup::PARTS + 2,a4]
    movea.l [ABusVars].w,a2

    ; A short header goes over the network's first byte.
    NextPacket:
    move.b [NamesLookup::NETWORK,a4],[NamesLookup::HEADERS + DatagramHeader::TO_NETWORK,a4]
    clr.w d2
    clr.w d1
    lea [NamesLookup::PARTS + 6,a4],a3
    lea [NamesLookup::PACKET,a4],a1
    move.w #2,[a3]+
    move.l a1,[a3]+
    NextAnswer:
    movea.l [a7],a5
    clr.w d0
    move.b [a5],d0
    add.b [1,a5,d0.w],d0

    ; The zone is always the own one: "*".
    move.b #1,[2,a5,d0.w]
    move.b #OWN_ZONE,[3,a5,d0.w]
    addi.w #NamesPacket::NAME - NamesPacket::NETWORK + 4,d0 ; the address, the lengths and the zone
    add.w d0,d2
    cmpi.w #MOST_DATAGRAM_BYTES - 2,d2
    bge PacketFull
    addq.w #4,a7
    move.w d0,[a3]+
    subq.w #NameEntry::NAME - NameEntry::NETWORK,a5
    move.l a5,[a3]+
    move.w [MppVariable::NETWORK,a2],[a5]
    addq.w #1,d1
    subq.w #1,d3
    beq PacketFull
    cmpi.w #MOST_NAMES,d1
    bne NextAnswer
    PacketFull:
    clr.w [a3]+
    ori.w #NAMES_ANSWER,d1
    move.b d1,[a1]
    movea.w d3,a5
    clr.b [NamesLookup::SENT,a4]
    bsr SendAnswer
    WaitForPacket:
    tst.b [NamesLookup::SENT,a4]
    beq WaitForPacket
    move.w a5,d3
    bne NextPacket
    End:
    movem.l [a7]+,a2/a4-a5
    move [a7]+,sr
    NoNames:
    movea.l [JIODone].w,a0
    movea.l [PortBInput].w,a1
    moveq #0,d0
    jmp [a0]

    ;; Sends the answer, and says when that is done.
    SendAnswer:
    moveq #NAMES_SOCKET,d1
    lea [NamesLookup::PARTS,a4],a1
    movea.l [MppVariable::DATAGRAMS,a2],a0
    clr.b d3
    jsr [a0]
    movea.l [MppVariable::LOOKUP,a2],a0
    st [NamesLookup::SENT - NamesLookup::CODE,a0]
    rts
.endproc

;; The trap word of <Traps::CmpString>, for <GetTrapAddress>.
CompareStringsTrap:
    Trap CmpString

;; Compares two strings, in which capital and small letters are the same.
;; In: a0 = one, a1 = the other, a2 = <CmpStringRoutine>, d1 = a word without <MATCH_CASE> and <IGNORE_MARKS>
;; Out: zero = set if they are the same, d1 = its bits are turned, d0, d2, a0-a1 = changed
.proc CompareParts
    moveq #0,d0
    move.b [a0]+,d0
    swap d0
    move.b [a1]+,d0
    jsr [a2]
    tst.w d0
    rts
.endproc

;; Says that the block for others' questions is free: the completion routine of <NamesListener>'s call.
;; In: a0 = the <NamesLookup>
.proc LookupDone
    clr.w [NamesLookup::CODE,a0]
    rts
.endproc
