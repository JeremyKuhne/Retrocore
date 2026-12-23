; retrocore: style=strict
;; Macintosh Plus and SE ROMs: AppleTalk's calls and datagrams ($41A6F2-$41A991 and $433122-$4334F1)
;;
;; The driver .MPP, resource 'DRVR' 9, for a Macintosh's place in an AppleTalk network, on the printer port. This has
;; its control calls, and the Datagram Delivery Protocol: a program opens a socket, sends datagrams from it to a socket
;; of another computer, and gets those that come in a routine of its own, the socket's listener.
;;
;; The packets on the line are for PlusRom.AppleTalkLink.asm, opening and closing for PlusRom.MppOpen.asm, and the
;; Name-Binding Protocol for PlusRom.Names.asm.
;;
;; *Inside Macintosh*, Volume III (INSIDEMAC3), lists the calls and the records.

;; The driver's variables, as offsets from <ABusVars>.
.enum MppVariable
    ;; The computer's node on the network, 1 to 127, or in the Macintosh SE from 128 on for a server: a byte.
    NODE = 0
    ;; What has come of a packet: the node that it is for, the one that sent it, and its type, one of <LinkType> or a
    ;; program's.
    TO = 1
    FROM = 2
    TYPE = 3
    ;; The datagram's header after these, as in <DatagramHeader>. In a short header only the sockets and the type follow
    ;; the length.
    LENGTH = 4
    CHECKSUM = 6
    TO_NETWORK = 8
    FROM_NETWORK = $A
    TO_NODE = $C
    ;; The node of a bridge to other networks, or 0 if none is known: a byte.
    BRIDGE = $19
    ;; This network's number, or 0 if it isn't known: a word.
    NETWORK = $1A
    ;; The status register's value for AppleTalk's work outside the interrupts: a word.
    STATUS_REGISTER = $1C
    ;; The driver .ATP's <AtpVariable>, or 0. <CloseMpp> sets its high byte, for <CloseAtp> to leave the sockets.
    ATP = $1E
    .if SE_ROM
    ;; How many places there are for types and for sockets: bytes. Nothing uses them.
    PLACES = $22
    .endif
    ;; The types of packets that there are routines for, or a negative byte for a free place, and the routines:
    ;; <TYPE_PLACES> of them.
    TYPES = $22 + SE_ROM * 2
    TYPE_ROUTINES = $26 + SE_ROM * 6
    ;; The <SOCKET_PLACES> open sockets, or 0 for a free place, and their listeners. The last one is for what bridges
    ;; send. The Macintosh SE's ROM has only the sockets up to 127 here.
    SOCKETS = $36 + SE_ROM * $16
    LISTENERS = $44 + SE_ROM * $14
    .if SE_ROM
    ;; The <EchoVariable>s.
    ECHO = $88
    ;; The listeners of the sockets from 128 to 254, or 0 for one that isn't open.
    HIGH_LISTENERS = $8C
    .endif
    ;; The <Task> that runs three times a second, <WatchLink>.
    TASK = $7C + SE_ROM * $20C
    ;; The routine for more control calls, <NamesControl>. The high byte's top bit is set if there is one, which only
    ;; the Macintosh Plus's ROM looks at.
    MORE_CALLS = $8A + SE_ROM * $20C
    ;; The address of <NamesRoutines>. The high byte's top bit is set once the socket for names has been asked for, in
    ;; the Macintosh Plus also if that failed.
    NAMES_ROUTINES = $8E + SE_ROM * $20C
    ;; The <NamesVariable>s.
    NAMES = $92 + SE_ROM * $20C
    ;; The two branches at <DatagramRoutines>.
    DATAGRAMS = $96 + SE_ROM * $20C
    ;; The first of the names of this computer, a <NameEntry>, or 0.
    FIRST_NAME = $9A + SE_ROM * $20C
    ;; The <NamesLookup> for the other computers' questions, from its call's code on.
    LOOKUP = $9E + SE_ROM * $20C
    .if SE_ROM
    ;; Nonzero to have a packet that this computer sends to itself, or to all, come here too: a byte.
    SELF_SEND = $2AE
    .endif
    ;; The parts of the packet that is sent, and where to return when that is done.
    PARTS = $A2 + SE_ROM * $20E
    CALLER = $A6 + SE_ROM * $20E
    ;; The last of <RandomByte>'s numbers: a word.
    RANDOM = $AA + SE_ROM * $20E
    ;; The node that the packet goes to: a byte.
    SEND_TO = $AC + SE_ROM * $20E
    ;; Set when the computer has its node's number.
    NODE_SETTLED = $AD + SE_ROM * $20E
    ;; Set when a <LinkType::CLEAR_TO_SEND> has come.
    CLEAR_TO_SEND = $AE + SE_ROM * $20E
    ;; Set when another computer has the node's number that is tried.
    NODE_IN_USE = $AF + SE_ROM * $20E
    ;; Set while a packet that tries a node's number is sent. <AskForBridge> uses it the other way round: it is set when
    ;; its packet has been sent.
    TRYING = $B0 + SE_ROM * $20E
    ;; While a packet waits for the line, how many more times <WatchLink> lets it wait.
    WAITS_LEFT = $B1 + SE_ROM * $20E
    ;; What <RandomByte> is masked with for the next wait, for this packet and for the next.
    WAIT_MASK = $B2 + SE_ROM * $20E
    NEXT_WAIT_MASK = $B3 + SE_ROM * $20E
    ;; A bit for each of the last 8 packets, the latest in bit 0: whether it met another on the line, and whether it had
    ;; to wait.
    COLLISIONS = $B4 + SE_ROM * $20E
    DEFERRALS = $B5 + SE_ROM * $20E
    ;; How many times the packet can still wait, and meet another.
    DEFERRALS_LEFT = $B6 + SE_ROM * $20E
    COLLISIONS_LEFT = $B7 + SE_ROM * $20E
    ;; How many more times <WatchLink> keeps the bridge without hearing from it.
    BRIDGE_AGE = $B8 + SE_ROM * $20E
    ;; How long to keep the line after a packet: a byte, or in the Macintosh SE's ROM a word. This and the next seven,
    ;; which that ROM works out from the processor's speed, are how many times a loop goes round.
    END_WAIT = $B9 + SE_ROM * $20F
    .if SE_ROM
    ;; How long a packet's next byte can take to come, and how long the sender can take for one: words.
    RECEIVE_WAIT = $2CA
    SEND_WAIT = $2CC
    ;; How long the packet can take to come after its <LinkType::REQUEST_TO_SEND>: a word.
    PACKET_WAIT = $2CE
    ;; How long the answer to a <LinkType::REQUEST_TO_SEND> or a <LinkType::ENQUIRY> can take: a word.
    ANSWER_WAIT = $2D0
    ;; How long the frame's start is on the line before a packet: a word.
    START_WAIT = $2D2
    ;; How long to wait before this computer's <LinkType::CLEAR_TO_SEND>: a word.
    REPLY_WAIT = $2D4
    ;; The unit of the waits for a quiet line: a word.
    QUIET_WAIT = $2D6
    .endif
    ;; A4 and A5 of whom a packet interrupts, <DiskResume> and <PolledBytesEnd>.
    SAVED_A4 = $BA + SE_ROM * $21E
    SAVED_RESUME = $C2 + SE_ROM * $21E
    SAVED_BYTES_END = $C6 + SE_ROM * $21E
    ;; The entries of <UTableBase> for the printer port's serial drivers, or 0, for the time that AppleTalk has the
    ;; port.
    SERIAL_INPUT = $CA + SE_ROM * $21E
    SERIAL_OUTPUT = $CE + SE_ROM * $21E
    ;; The three interrupt routines for the printer port before the driver was opened.
    SAVED_ROUTINES = $D2 + SE_ROM * $21E
    ;; Registers.
    SAVED_REGISTERS = $DE + SE_ROM * $21E
    ;; The address of the VIA's port A, whose top bit is clear when the modem port has a character.
    PORT_A = $F2 + SE_ROM * $21E
    ;; Three pairs of bytes for the SCC that end a packet, each a register's number and its value.
    PACKET_END = $F6 + SE_ROM * $21E
    .if SE_ROM
    ;; Counts, longs, that the status call <READ_COUNTS> gets: the packets that have started to come, and those that
    ;; were taken whole.
    STARTED = $31A
    TAKEN = $31E
    ;; The packets that were sent.
    SENT = $322
    ;; Packets that came with a wrong checksum, with a byte that wasn't read in time, broken off, and of a type that has
    ;; no routine.
    WRONG_CHECKSUM = $326
    LOST = $32A
    BROKEN_OFF = $32E
    WITHOUT_ROUTINE = $332
    ;; Packets with another length than they say, and short ones that aren't of <LinkType>.
    WRONG_LENGTH = $336
    WRONG_TYPE = $33A
    ;; How many times a packet met another, or got no answer; how many times it had to wait; and how many times
    ;; <WatchLink> ended a wait.
    MET = $33E
    WAITED = $342
    STUCK = $346
    ;; Datagrams for socket 0.
    WITHOUT_SOCKET = $34A
    ;; How many times no packet came after a <LinkType::REQUEST_TO_SEND>.
    NOTHING_CAME = $34E
    ;; How many <LinkType::CLEAR_TO_SEND> or unknown short packets came after a first <LinkType::CLEAR_TO_SEND>.
    SECOND_ANSWER = $352
    .endif
    ;; How many bytes the variables have.
    SIZE = $FC + SE_ROM * $25A
.endenum

;; How many sockets there are, and how many types of packets with routines.
SOCKET_PLACES = 14 - SE_ROM * 2
TYPE_PLACES = 4 + SE_ROM * 4
.if SE_ROM

;; The first socket of <MppVariable::HIGH_LISTENERS>, and the last.
FIRST_HIGH_SOCKET = 128
LAST_HIGH_SOCKET = 254

;; The code of the driver's status call for <MppVariable::STARTED> and the counts after it, and how many these are.
READ_COUNTS = 400
COUNTS = 15

;; What answers the packets to socket 4, <ECHO_SOCKET>, as offsets from <MppVariable::ECHO>. It is the parameter block
;; of the call that sends the answer, and what that sends.
.enum EchoVariable
    ;; The datagram's parts: its headers and what was sent here.
    PARTS = $22
    ;; The headers, a <DatagramHeader>.
    HEADERS = $31
    ;; The packet's data. Its first byte is <ECHO_REQUEST> or <ECHO_ANSWER>.
    DATA = $41
    ;; How many bytes these are.
    SIZE = $28B
.endenum

;; The Echo Protocol's socket and its type of datagram.
ECHO_SOCKET = 4
ECHO_TYPE = 4

;; What an echo datagram's first byte is: a question, or 1 more, the answer.
ECHO_REQUEST = 1
ECHO_ANSWER = 2
.endif

;; The headers of a datagram, as offsets: three bytes of the Link Access Protocol, and thirteen of the Datagram Delivery
;; Protocol, of which the short header leaves out the checksum, the networks and the nodes.
.enum DatagramHeader
    ;; The node that the packet goes to on this network.
    ;; Also: lapDstAdr (INSIDEMAC3)
    LINK_TO = 0
    ;; The node that sends it.
    ;; Also: lapSrcAdr (INSIDEMAC3)
    LINK_FROM = 1
    ;; One of <LinkType>.
    ;; Also: lapType (INSIDEMAC3)
    LINK_TYPE = 2
    ;; How many bytes the datagram has from here on, a word with other bits above.
    ;; Also: ddpLength (INSIDEMAC3)
    LENGTH = 3
    ;; The checksum, or 0 for none: a word.
    ;; Also: ddpChecksum (INSIDEMAC3)
    CHECKSUM = 5
    ;; The networks of the one that gets it and the one that sends it: words.
    ;; Also: ddpDstNet (INSIDEMAC3)
    TO_NETWORK = 7
    ;; Also: ddpSrcNet (INSIDEMAC3)
    FROM_NETWORK = 9
    ;; Their nodes.
    ;; Also: ddpDstNode (INSIDEMAC3)
    TO_NODE = 11
    ;; Also: ddpSrcNode (INSIDEMAC3)
    FROM_NODE = 12
    ;; Their sockets.
    ;; Also: ddpDstSkt (INSIDEMAC3)
    TO_SOCKET = 13
    ;; Also: ddpSrcSkt (INSIDEMAC3)
    FROM_SOCKET = 14
    ;; The protocol that the datagram is for.
    ;; Also: ddpType (INSIDEMAC3)
    TYPE = 15
    ;; How many bytes both have.
    SIZE = 16
.endenum

;; The size of the headers when the datagram's is a short one.
SHORT_HEADERS = 8

;; The bits of <DatagramHeader::LENGTH> that are the length.
;; Also: ddpLenMask (INSIDEMAC3)
DATAGRAM_LENGTH_MASK = $03FF

;; How many bytes a datagram has at the most after its headers.
;; Also: ddpMaxData (INSIDEMAC3)
MOST_DATAGRAM_BYTES = 586

;; <DatagramHeader::LINK_TYPE>, the packets' types. Those from $80 on have only the three bytes of the Link Access
;; Protocol.
.enum LinkType
    ;; A datagram with a short header.
    ;; Also: shortDDP (INSIDEMAC3)
    SHORT_DATAGRAM = 1
    ;; A datagram with a long header.
    ;; Also: longDDP (INSIDEMAC3)
    LONG_DATAGRAM = 2
    ;; Asks whether another computer has the node that this goes to.
    ENQUIRY = $81
    ;; The answer of the one that has it.
    ACKNOWLEDGE = $82
    ;; Asks whether a packet can be sent.
    REQUEST_TO_SEND = $84
    ;; The answer: it can.
    CLEAR_TO_SEND = $85
.endenum

;; How far the second of the routines is, in the two that a listener gets in A4. The first reads some bytes of a packet,
;; and the second its rest: <ReadBytes> and <ReadRest>.
REST_OF_PACKET = 2

;; The codes of the driver's control calls, from the first one on.
.enum MppControl
    ;; Answers another computer that looks for names. <NamesListener> calls this itself.
    ANSWER_LOOKUP = 242
    ;; Sends a packet as it is.
    ;; Also: writeLAP (INSIDEMAC3)
    WRITE_PACKET = 243
    ;; Takes away the routine for a type of packets.
    ;; Also: detachPH (INSIDEMAC3)
    REMOVE_TYPE = 244
    ;; Gives a routine for a type of packets.
    ;; Also: attachPH (INSIDEMAC3)
    ADD_TYPE = 245
    ;; Sends a datagram.
    ;; Also: writeDDP (INSIDEMAC3)
    WRITE_DATAGRAM = 246
    ;; Closes a socket.
    ;; Also: closeSkt (INSIDEMAC3)
    CLOSE_SOCKET = 247
    ;; Opens a socket.
    ;; Also: openSkt (INSIDEMAC3)
    OPEN_SOCKET = 248
    ;; Does nothing: <OpenMpp> has loaded what is for names.
    ;; Also: loadNBP (INSIDEMAC3)
    LOAD_NAMES = 249
    ;; Asks whether a name is still at an address.
    ;; Also: confirmName (INSIDEMAC3)
    CONFIRM_NAME = 250
    ;; Looks for names in the network.
    ;; Also: lookupName (INSIDEMAC3)
    LOOK_UP_NAME = 251
    ;; Removes a name of this computer.
    ;; Also: removeName (INSIDEMAC3)
    REMOVE_NAME = 252
    ;; Gives this computer a name.
    ;; Also: registerName (INSIDEMAC3)
    REGISTER_NAME = 253
    ;; Ends a call that looks for names. In the Macintosh SE's ROM, which can have several at once, its address is at
    ;; <IoParam::CONTROL_PARAMETERS>.
    ;; Also: killNBP (INSIDEMAC3), PKillNBP (INSIDEMAC5)
    END_NAMES_CALL = 254
    ;; Does the same as <MppControl::END_NAMES_CALL>, or nothing in the Macintosh SE's ROM.
    ;; Also: unloadNBP (INSIDEMAC3)
    UNLOAD_NAMES = 255
    .if SE_ROM
    ;; Sets <MppVariable::SELF_SEND> from the byte at <IoParam::CONTROL_PARAMETERS>, and puts what it was in the next
    ;; one.
    ;; Also: PSetSelfSend (INSIDEMAC5)
    SEND_TO_SELF = 256
    .endif
.endenum

;; The parameters of the driver's control calls, as offsets. Not all of them have all.
.enum MppParam
    ;; The call's code, one of <MppControl>, at <IoParam::CONTROL_CODE>: a word.
    CODE = $1A
    ;; The socket, or the packets' type: a byte.
    ;; Also: socket (INSIDEMAC3), protType (INSIDEMAC3)
    SOCKET = $1C
    ;; Whether a datagram gets a checksum: a byte.
    ;; Also: checksumFlag (INSIDEMAC3)
    CHECKSUM = $1D
    ;; The socket's listener, the routine for a type, or the packet's parts, each a word for its length and its address,
    ;; with a word of 0 after them.
    ;; Also: listener (INSIDEMAC3), handler (INSIDEMAC3), wdsPointer (INSIDEMAC3)
    ADDRESS = $1E
.endenum

;; What the driver .MPP takes, of <RomDriver>.
MPP_TAKES = RomDriver::CONTROLS | RomDriver::ANSWERS | RomDriver::GOODBYE

    .if SE_ROM
    RomBlock 7, MppDriver, SonyDriver
    .else
    RomBlock 4, MppDriver, SerialDrivers
    .endif

;; The driver .MPP, from its <DriverHeader> on.
MppDriver:
    DriverStart MppDriver, MPP_TAKES, OpenMpp, MppNotDone, ControlMpp, MppNoStatus, CloseMpp
    .if SE_ROM
    .byte 4, ".MPP", " ", APPLETALK_VERSION, 4
    .else
    .byte 4, ".MPP", " (", APPLETALK_VERSION
    .endif

;; The driver's control calls, <MppControl>.
;; In: a0 = the parameter block, <MppParam>, a1 = the driver's <DeviceEntry>
.proc ControlMpp
    move.l [AppleTalkCallHook].w,d3
    ble NoHook
    movea.l d3,a2
    jsr [a2]
    NoHook:
    movea.l [ABusVars].w,a2
    move.l a2,d0
    bne Opened
    moveq #ERROR_CONTROL,d0
    bra.w MppNoStatus::DoneWithEntry
    Opened:
    move.w [MppParam::CODE,a0],d3
    bmi MppGoodbye ; The call is for a program's heap that is made anew.
    subq.w #1,d3
    bne NotKill
    rts ; <CONTROL_KILL> doesn't finish anything.
    NotKill:
    moveq #ERROR_CONTROL,d0
    subi.w #MppControl::ANSWER_LOOKUP - 1,d3
    blt.w MppNoStatus::DoneWithEntry
    .if SE_ROM
    cmpi.w #MppControl::SEND_TO_SELF - MppControl::ANSWER_LOOKUP,d3
    .else
    cmpi.w #MppControl::UNLOAD_NAMES - MppControl::ANSWER_LOOKUP,d3
    .endif
    bgt.w MppNoStatus::DoneWithEntry
    move.b [MppParam::SOCKET,a0],d1
    movea.l [MppParam::ADDRESS,a0],a1
    cmpi.w #MppControl::LOAD_NAMES - MppControl::ANSWER_LOOKUP,d3
    bgt MppGoodbye::MoreCalls
    lea [MppRoutines,pc],a3
    adda.w d3,a3
    adda.w d3,a3
    movea.w [a3],a3
    pea [MppDriver,pc]
    adda.l [a7]+,a3
    jmp [a3]
.endproc

;; The routines for the first codes of <MppControl>, as offsets from the driver's start. Each gets the parameter block
;; in A0, <MppVariable> in A2, and <MppParam::SOCKET> and <MppParam::ADDRESS> in D1 and A1.
MppRoutines:
    .dbyt AnswerLookup - MppDriver, WritePacket - MppDriver, RemoveType - MppDriver, AddType - MppDriver
    .dbyt WriteDatagram - MppDriver, CloseSocket - MppDriver, OpenSocket - MppDriver, LoadNames - MppDriver

;; The control call with a code below 0, when a program's heap is made anew: takes the names away whose memory was in
;; it.
.proc MppGoodbye
    move.l [MppVariable::NAMES_ROUTINES,a2],d1
    .if SE_ROM
    bpl NoCalls
    .else
    bpl MoreCalls
    .endif
    movea.l d1,a3
    jsr [NamesRoutines::Second - NamesRoutines,a3]
    .if SE_ROM
    NoCalls:
    bra LoadNames::ToDone
    .endif

    ;; Goes to the routine for the control calls about names.
    ;; In: d3 = the call's code, counted from <MppControl::ANSWER_LOOKUP>, a word, or below 0 for a heap that is made
    ;;   anew, a0 = the parameter block, a1 = <NamesCall::NAME>, d1 = <NamesCall::INTERVAL>, a byte, a2 = <MppVariable>
    MoreCalls:
    .if SE_ROM
    movea.l [MppVariable::MORE_CALLS,a2],a3
    .else
    move.l [MppVariable::MORE_CALLS,a2],d2
    bpl LoadNames::ToDone
    movea.l d2,a3
    .endif
    jmp [a3]
.endproc

;; Answers another computer that looks for names: <MppControl::ANSWER_LOOKUP>.
.proc AnswerLookup
    move.l [MppVariable::NAMES_ROUTINES,a2],d2
    bpl LoadNames::ToDone
    movea.l d2,a3
    jmp [a3]
.endproc

;; Has nothing left to do: <MppControl::LOAD_NAMES>.
.proc LoadNames
    clr.w d0
    ToDone:
    bra.w MppNoStatus::Done
.endproc

;; Sets the routine for the control calls about names, and has it make its variables.
;; In: d3 = 7, for its first call, a word, a2 = <MppVariable>
;; Out: d0-d3, a0-a1, a3 = changed
.proc StartNames
    lea [NamesControl,pc],a3
    move.l a3,[MppVariable::MORE_CALLS,a2]
    bset #7,[MppVariable::MORE_CALLS,a2]
    jmp [a3]
.endproc

;; Opens a socket: <MppControl::OPEN_SOCKET>. Without a number it gets one from 128 on, chosen by chance,
;; or in the Macintosh SE the highest that is free.
.proc OpenSocket
    bsr Open
    move.b d1,[MppParam::SOCKET,a0]
    bra CloseSocket::End

    ;; Opens a socket.
    ;; In: a1 = its listener, a2 = <MppVariable>, d1 = its number, 1 to 127, or 0 for a new one, a byte
    ;; Out: d0 = 0, or <ERROR_SOCKET>, a word, d1 = the number, a byte, d2 = changed
    ;; Keeps: d3-d7, a0-a7
    Open:
    moveq #ERROR_SOCKET,d0
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    tst.b d1
    beq FindPlace
    bmi Done
    bsr CloseSocket::Find
    beq Done
    .if SE_ROM = 0
    FindPlace:
    .endif
    moveq #SOCKET_PLACES - 1,d2
    NextPlace:
    tst.b [MppVariable::SOCKETS,a2,d2.w]
    dbeq d2,NextPlace
    bne Done
    .if SE_ROM = 0
    tst.b d1
    bne HasNumber
    bsr.w RandomByte

    ; The place is a part of the number, so that no two are the same.
    andi.b #$F0,d0
    or.b d2,d0
    bset #7,d0
    move.b d0,d1
    .endif
    HasNumber:
    move.b d1,[MppVariable::SOCKETS,a2,d2.w]
    lsl.w #2,d2
    move.l a1,[MppVariable::LISTENERS,a2,d2.w]
    .if SE_ROM
    NoError:
    .endif
    clr.w d0
    Done:
    move [a7]+,sr
    rts
    .if SE_ROM

    ; A new number: the highest one from <FIRST_HIGH_SOCKET> on that is free. D1 keeps A3 meanwhile.
    FindPlace:
    move.w #(LAST_HIGH_SOCKET - FIRST_HIGH_SOCKET) * 4,d2
    move.l a3,d1
    lea [MppVariable::HIGH_LISTENERS + (LAST_HIGH_SOCKET - FIRST_HIGH_SOCKET + 1) * 4,a2],a3
    NextNumber:
    tst.l -[a3]
    beq IsFree
    subq.w #4,d2
    bpl NextNumber
    movea.l d1,a3
    bra Done
    IsFree:
    move.l a1,[a3]
    movea.l d1,a3
    lsr.w #2,d2
    addi.b #FIRST_HIGH_SOCKET,d2
    move.b d2,d1
    bra NoError
    .endif
.endproc

;; Closes a socket: <MppControl::CLOSE_SOCKET>.
.proc CloseSocket
    moveq #ERROR_SOCKET,d0
    tst.b d1
    beq End
    .if SE_ROM
    bmi HighSocket
    .endif
    bsr Find
    bne End
    clr.b [MppVariable::SOCKETS,a2,d2.w]
    .if SE_ROM
    NoError:
    .endif
    clr.w d0
    End:
    .if SE_ROM
    bra.w LoadNames::ToDone

    ; One from <FIRST_HIGH_SOCKET> on.
    HighSocket:
    bsr FindHigh
    tst.w d2
    bmi End
    adda.w d2,a2
    clr.l [MppVariable::HIGH_LISTENERS,a2]
    suba.w d2,a2
    bra NoError
    .else
    bra LoadNames::ToDone
    .endif

    ;; Finds an open socket.
    ;; In: d1 = its number, a byte, a2 = <MppVariable>
    ;; Out: zero = set if it is open, d2 = its place, a word
    ;; Keeps: d0-d1, d3-d7, a0-a7
    Find:
    moveq #SOCKET_PLACES - 1,d2
    NextPlace:
    cmp.b [MppVariable::SOCKETS,a2,d2.w],d1
    dbeq d2,NextPlace
    .if SE_ROM
    rts

    ;; Finds an open socket from <FIRST_HIGH_SOCKET> on.
    ;; In: d1 = its number, a byte, a2 = <MppVariable>
    ;; Out: d2 = the place of its listener in <MppVariable::HIGH_LISTENERS>, a word, or below 0 if it isn't open
    ;; Keeps: d0-d1, d3-d7, a0-a7
    FindHigh:
    moveq #0,d2
    move.b d1,d2
    cmpi.w #LAST_HIGH_SOCKET,d2
    bhi NotOpen
    subi.w #FIRST_HIGH_SOCKET,d2
    lsl.w #2,d2
    adda.w d2,a2
    tst.l [MppVariable::HIGH_LISTENERS,a2]
    suba.w d2,a2
    bne Return
    NotOpen:
    moveq #-1,d2
    Return:
    .endif
    rts
.endproc

;; Sends a datagram: <MppControl::WRITE_DATAGRAM>.
.proc WriteDatagram
    move.b [MppParam::CHECKSUM,a0],d3
    bsr DatagramRoutines
    bra CloseSocket::End
.endproc

;; Two branches, for the parts of AppleTalk that send datagrams and open sockets without a control call:
;; <MppVariable::DATAGRAMS>.
.proc DatagramRoutines
    bra SendDatagram
    Second:
    .if SE_ROM
    bra.w OpenSocket::Open
    .else
    bra OpenSocket::Open
    .endif
.endproc

;; Sends a datagram, with a short header if it stays on this network, and returns as <SendPacket> does. It fills in both
;; headers, but for the address that it goes to and <DatagramHeader::TYPE>, which are where a long header has them.
;; In: a1 = its parts, the first being the headers, a2 = <MppVariable>, d1 = the socket that sends it, a byte, d3 = 0
;;   for no checksum, a byte
;; Out: d0 = the result, a word, d1-d3, a0-a1, a3 = changed
.proc SendDatagram
    moveq #ERROR_SOCKET,d0
    tst.b d1
    beq Done
    .if SE_ROM
    bsr CloseSocket::FindHigh
    tst.w d2
    bpl IsOpen
    .endif
    bsr CloseSocket::Find
    bne Done
    .if SE_ROM
    IsOpen:
    .endif
    move.l a1,-[a7]
    addq.w #2,a1
    movea.l [a1]+,a3
    addq.w #DatagramHeader::TO_NETWORK,a3
    move.b d1,[DatagramHeader::FROM_SOCKET - DatagramHeader::TO_NETWORK,a3]
    move.w [a3],d0
    beq ShortHeader
    cmp.w [MppVariable::NETWORK,a2],d0
    beq ShortHeader
    move.w [MppVariable::NETWORK,a2],[DatagramHeader::FROM_NETWORK - DatagramHeader::TO_NETWORK,a3]
    move.b [a2],[DatagramHeader::FROM_NODE - DatagramHeader::TO_NETWORK,a3]
    move.b [DatagramHeader::TO_NODE - DatagramHeader::TO_NETWORK,a3],d1

    ; The checksum is of the rest of the header, and of the other parts.
    movea.l a3,a0
    clr.w -[a3]
    tst.b d3
    beq SumSet
    moveq #DatagramHeader::SIZE - DatagramHeader::TO_NETWORK,d0
    clr.w d3
    .if SE_ROM
    clr.w d2
    .endif
    bsr AddToSum
    NextPart:
    move.w [a1]+,d0
    beq AllSummed
    movea.l [a1]+,a0
    bsr AddToSum
    bra NextPart
    AllSummed:
    move.w d3,[a3]
    bne SumSet
    subq.w #1,[a3] ; 0 would be no checksum.
    SumSet:
    moveq #LinkType::LONG_DATAGRAM,d3
    moveq #DatagramHeader::SIZE,d0

    ; It goes to a bridge, which knows the way. If none is known, it can only be for this network, if that has no
    ; number.
    move.b [MppVariable::BRIDGE,a2],d2
    bne SetLength
    move.b d1,d2
    tst.w [MppVariable::NETWORK,a2]
    beq SetLength
    moveq #ERROR_NO_BRIDGE,d0
    addq.w #4,a7
    rts

    ;; Adds bytes to a checksum: each is added, and then the sum is shifted around by one bit.
    ;; In: a0 = the bytes, d0 = how many, a word, d3 = the sum, a word, d2's second byte = 0
    ;; Out: d3 = the sum, a word, a0 = after them, d0 = 0, a word
    AddToSum:
    move.b [a0]+,d2
    add.w d2,d3
    rol.w #1,d3
    subq.w #1,d0
    bne AddToSum
    Done:
    rts

    ; Moves the type and the sockets to where a short header has them, right after the length: 8 bytes before their
    ; places in a long one.
    ShortHeader:
    movea.l a3,a0
    addq.w #DatagramHeader::TYPE - DatagramHeader::TO_NETWORK,a0
    move.b [a0],[a3]
    move.w -[a0],-[a3]
    subq.w #2,a0
    move.b [a0],d2
    moveq #LinkType::SHORT_DATAGRAM,d3
    moveq #SHORT_HEADERS,d0
    SetLength:
    movea.l [a7]+,a1
    move.w d0,[a1]
    clr.w d1
    movea.l a1,a0
    NextLength:
    tst.w [a0]
    beq LengthKnown
    bmi TooLong
    add.w [a0],d1
    addq.w #6,a0
    bra NextLength
    LengthKnown:
    move.w d1,-[a3]
    subq.w #DatagramHeader::LENGTH,[a3]
    sub.w d0,d1
    cmpi.w #MOST_DATAGRAM_BYTES,d1
    bhi TooLong
    move.b d3,-[a3]
    subq.w #2,a3 ; The node that sends it isn't filled in yet.
    move.b d2,[a3]
    bra.w SendPacket
    TooLong:
    moveq #ERROR_LONG_DATAGRAM,d0
    bra Done
.endproc

;; The routine for packets of <LinkType::LONG_DATAGRAM>: reads the rest of the header, and calls the socket's listener
;; if it is for this network.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, a3 = after the five bytes that have been read, a4 = the routines that read a
;;   packet, d1 = how many bytes there are yet, a word
.proc TakeLongDatagram
    moveq #DatagramHeader::SIZE - DatagramHeader::CHECKSUM,d3
    move.w [MppVariable::NETWORK,a2],d2
    jsr [a4]
    bne SendDatagram::Done
    cmp.w [MppVariable::TO_NETWORK,a2],d2
    beq TakeShortDatagram::FindSocket
    bra TakeShortDatagram::Skip
.endproc

;; The routine for packets of <LinkType::SHORT_DATAGRAM>: reads the rest of the header, and calls the socket's listener.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, a3 = after the five bytes that have been read, a4 = the routines that read a
;;   packet, d1 = how many bytes there are yet, a word
.proc TakeShortDatagram
    moveq #SHORT_HEADERS - DatagramHeader::CHECKSUM,d3
    jsr [a4]
    bne SendDatagram::Done
    FindSocket:
    moveq #SOCKET_PLACES - 1,d2
    move.b [DatagramHeader::TO_SOCKET - DatagramHeader::SIZE,a3],d0
    .if SE_ROM
    beq NoSocket
    bpl NextPlace
    cmpi.b #LAST_HIGH_SOCKET,d0
    bhi Skip
    moveq #0,d2
    move.b d0,d2
    subi.w #FIRST_HIGH_SOCKET,d2
    lsl.w #2,d2
    lea [MppVariable::HIGH_LISTENERS,a2],a5
    move.l [0,a5,d2.w],d2
    beq Skip
    movea.l d2,a5
    jmp [a5]
    .else
    beq Skip
    .endif
    NextPlace:
    cmp.b [MppVariable::SOCKETS,a2,d2.w],d0
    dbeq d2,NextPlace
    bne Skip
    lsl.w #2,d2
    movea.l [MppVariable::LISTENERS,a2,d2.w],a5
    jmp [a5]
    .if SE_ROM
    NoSocket:
    addq.l #1,[MppVariable::WITHOUT_SOCKET,a2]
    .endif
    Skip:
    jmp [REST_OF_PACKET,a4]
.endproc

;; The listener of socket 1: a bridge says which network this is.
.proc BridgeListener
    subq.b #1,-[a3] ; <DatagramHeader::TYPE>: 1 is what a bridge sends.
    bne TakeShortDatagram::Skip
    moveq #4,d3 ; The network's number, how many bits the bridge's node has, and the node.
    jsr [REST_OF_PACKET,a4]
    bne Done
    move.b -[a3],d2
    subq.b #8,-[a3]
    bne Done
    move.b d2,[MppVariable::BRIDGE,a2]
    st [MppVariable::BRIDGE_AGE,a2]
    move.w -[a3],[MppVariable::NETWORK,a2]
    Done:
    rts
.endproc
.if SE_ROM

;; The listener of <ECHO_SOCKET>: sends what comes back to where it is from, unless the last answer isn't sent yet.
.proc EchoListener
    cmpi.b #ECHO_TYPE,-[a3]
    bne NotTaken
    move.l a3,d2
    movea.l [MppVariable::ECHO,a2],a3
    tst.w [IoParam::RESULT,a3]
    bgt NotTaken
    move.w #EchoVariable::SIZE - EchoVariable::DATA,d3
    lea [EchoVariable::DATA,a3],a3
    jsr [REST_OF_PACKET,a4]
    beq Taken
    rts
    NotTaken:
    clr.w d3
    jmp [REST_OF_PACKET,a4]

    ; Its length is what isn't left of the room.
    Taken:
    move.w #EchoVariable::SIZE - EchoVariable::DATA,d0
    sub.w d3,d0
    beq Done
    movea.l [MppVariable::ECHO,a2],a0
    cmpi.b #ECHO_REQUEST,[EchoVariable::DATA,a0]
    bne Done
    move.w d0,[EchoVariable::PARTS + 6,a0]

    ; Where it is from is where the answer goes.
    movea.l d2,a3
    move.b -[a3],[EchoVariable::HEADERS + DatagramHeader::TO_SOCKET,a0]
    move.b [MppVariable::FROM,a2],d0
    moveq #0,d1
    subq.b #LinkType::SHORT_DATAGRAM,[MppVariable::TYPE,a2]
    beq HasAddress

    ; A long header can have a checksum, and then the answer gets one too.
    movea.l a0,a1
    lea [MppVariable::CHECKSUM,a2],a0
    move.w [a0]+,d1
    sne [MppParam::CHECKSUM,a1]
    beq SumRight
    moveq #DatagramHeader::SIZE - DatagramHeader::TO_NETWORK,d0
    clr.w d3
    clr.w d2
    bsr.w SendDatagram::AddToSum
    lea [EchoVariable::DATA,a1],a0
    move.w [EchoVariable::PARTS + 6,a1],d0
    bsr.w SendDatagram::AddToSum
    tst.w d3
    bne SumKnown
    subq.w #1,d3
    SumKnown:
    cmp.w d3,d1
    bne Done
    SumRight:
    movea.l a1,a0
    move.b [DatagramHeader::FROM_NODE - DatagramHeader::FROM_SOCKET,a3],d0
    move.w [DatagramHeader::FROM_NETWORK - DatagramHeader::FROM_SOCKET,a3],d1
    HasAddress:
    move.b d0,[EchoVariable::HEADERS + DatagramHeader::TO_NODE,a0]
    move.w d1,[EchoVariable::HEADERS + DatagramHeader::TO_NETWORK,a0]
    addq.b #ECHO_ANSWER - ECHO_REQUEST,[EchoVariable::DATA,a0]
    Trap Control, ASYNCHRONOUS
    Done:
    rts
.endproc
.endif

;; Gives a routine for a type of packets: <MppControl::ADD_TYPE>.
.proc AddType
    moveq #ERROR_PROTOCOL,d0
    tst.b d1
    ble End
    bsr Find
    beq End
    moveq #TYPE_PLACES - 1,d2
    NextPlace:
    lea [MppVariable::TYPES,a2,d2.w],a3
    tst.b [a3] ; A free place has a minus.
    dbmi d2,NextPlace
    bpl End
    lsl.w #2,d2
    move.l a1,[MppVariable::TYPE_ROUTINES,a2,d2.w]
    move.b d1,[a3]
    NoError:
    clr.w d0
    End:
    bra MppNoStatus::Done

    ;; Finds the routine for a type of packets.
    ;; In: d1 = the type, a byte, a2 = <MppVariable>
    ;; Out: zero = set if there is one, d2 = its place, a word
    ;; Keeps: d0-d1, d3-d7, a0-a7
    Find:
    moveq #TYPE_PLACES - 1,d2
    NextType:
    cmp.b [MppVariable::TYPES,a2,d2.w],d1
    dbeq d2,NextType
    rts
.endproc

;; Takes away the routine for a type of packets: <MppControl::REMOVE_TYPE>.
.proc RemoveType
    moveq #ERROR_PROTOCOL,d0
    moveq #TYPE_PLACES - 1,d2
    NextType:
    cmp.b [MppVariable::TYPES,a2,d2.w],d1
    dbeq d2,NextType
    bne AddType::End
    st [MppVariable::TYPES,a2,d2.w]
    bra AddType::NoError
.endproc

;; Sends a packet as it is: <MppControl::WRITE_PACKET>.
.proc WritePacket
    movea.l [2,a1],a0 ; The first part's address.
    moveq #ERROR_PROTOCOL,d0
    tst.b [DatagramHeader::LINK_TYPE,a0]
    ble AddType::End
    move.b [a0],d2
    bsr SendPacket
    bra MppNoStatus::Done
.endproc

;; Status calls: there are none, or in the Macintosh SE's ROM only `READ_COUNTS`.
;; In: a0 = the parameter block
.proc MppNoStatus
    moveq #ERROR_STATUS,d0
    .if SE_ROM
    cmpi.w #READ_COUNTS,[IoParam::CONTROL_CODE,a0]
    bne Done

    ; Copies the counts to the address that the call has, and starts them from 0 again. The result is -1 all the
    ; same, as the loop leaves it.
    movea.l [IoParam::CONTROL_PARAMETERS,a0],a1
    movea.l [ABusVars].w,a2
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    adda.w #MppVariable::STARTED,a2
    moveq #COUNTS - 1,d0
    moveq #0,d1
    NextCount:
    move.l [a2],[a1]+
    move.l d1,[a2]+
    dbf d0,NextCount
    move [a7]+,sr
    .endif

    ;; Ends the driver's call.
    ;; In: d0 = the result, a word
    Done:
    movea.l [PortBInput].w,a1

    ;; Ends the driver's call.
    ;; In: d0 = the result, a word, a1 = the driver's <DeviceEntry>
    DoneWithEntry:
    move.l [JIODone].w,-[a7]
    rts
.endproc

;; Reads and writes: only marks the driver as free.
;; In: a1 = the driver's <DeviceEntry>
.proc MppNotDone
    bclr #ACTIVE_BIT,[DeviceEntry::STATE,a1]
    rts
.endproc
