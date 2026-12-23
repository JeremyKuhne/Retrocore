; retrocore: style=strict
;; Macintosh Plus ROM: AppleTalk's calls and datagrams ($41A6F2-$41A991)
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
    ;; The computer's node on the network, 1 to 127: a byte.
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
    ;; The four types of packets that there are routines for, or a negative byte for a free place, and the routines.
    TYPES = $22
    TYPE_ROUTINES = $26
    ;; The 14 open sockets, or 0 for a free place, and their listeners. The last one is for what bridges send.
    SOCKETS = $36
    LISTENERS = $44
    ;; The <Task> that runs three times a second, <WatchLink>.
    TASK = $7C
    ;; The routine for more control calls, <NamesControl>. The high byte's top bit is set if there is one.
    MORE_CALLS = $8A
    ;; The address of <NamesRoutines>. The high byte's top bit is set once the socket for names has been asked for, also
    ;; if that failed.
    NAMES_ROUTINES = $8E
    ;; The <NamesVariable>s.
    NAMES = $92
    ;; The two branches at <DatagramRoutines>.
    DATAGRAMS = $96
    ;; The first of the names of this computer, a <NameEntry>, or 0.
    FIRST_NAME = $9A
    ;; The <NamesLookup> for the other computers' questions, from its call's code on.
    LOOKUP = $9E
    ;; The parts of the packet that is sent, and where to return when that is done.
    PARTS = $A2
    CALLER = $A6
    ;; The last of <RandomByte>'s numbers: a word.
    RANDOM = $AA
    ;; The node that the packet goes to: a byte.
    SEND_TO = $AC
    ;; Set when the computer has its node's number.
    NODE_SETTLED = $AD
    ;; Set when a <LinkType::CLEAR_TO_SEND> has come.
    CLEAR_TO_SEND = $AE
    ;; Set when another computer has the node's number that is tried.
    NODE_IN_USE = $AF
    ;; Set while a packet that tries a node's number is sent. <AskForBridge> uses it the other way round: it is set when
    ;; its packet has been sent.
    TRYING = $B0
    ;; While a packet waits for the line, how many more times <WatchLink> lets it wait.
    WAITS_LEFT = $B1
    ;; What <RandomByte> is masked with for the next wait, for this packet and for the next.
    WAIT_MASK = $B2
    NEXT_WAIT_MASK = $B3
    ;; A bit for each of the last 8 packets, the latest in bit 0: whether it met another on the line, and whether it had
    ;; to wait.
    COLLISIONS = $B4
    DEFERRALS = $B5
    ;; How many times the packet can still wait, and meet another.
    DEFERRALS_LEFT = $B6
    COLLISIONS_LEFT = $B7
    ;; How many more times <WatchLink> keeps the bridge without hearing from it.
    BRIDGE_AGE = $B8
    ;; How long to keep the line after a packet: a byte.
    END_WAIT = $B9
    ;; A4 and A5 of whom a packet interrupts, <DiskResume> and <PolledBytesEnd>.
    SAVED_A4 = $BA
    SAVED_RESUME = $C2
    SAVED_BYTES_END = $C6
    ;; The entries of <UTableBase> for the printer port's serial drivers, or 0, for the time that AppleTalk has the
    ;; port.
    SERIAL_INPUT = $CA
    SERIAL_OUTPUT = $CE
    ;; The three interrupt routines for the printer port before the driver was opened.
    SAVED_ROUTINES = $D2
    ;; Registers.
    SAVED_REGISTERS = $DE
    ;; The address of the VIA's port A, whose top bit is clear when the modem port has a character.
    PORT_A = $F2
    ;; Three pairs of bytes for the SCC that end a packet, each a register's number and its value.
    PACKET_END = $F6
    ;; How many bytes the variables have.
    SIZE = $FC
.endenum

;; How many sockets there are, and how many types of packets with routines.
SOCKET_PLACES = 14
TYPE_PLACES = 4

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
    ;; Ends a call that looks for names.
    ;; Also: killNBP (INSIDEMAC3)
    END_NAMES_CALL = 254
    ;; Does the same as <MppControl::END_NAMES_CALL>.
    ;; Also: unloadNBP (INSIDEMAC3)
    UNLOAD_NAMES = 255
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

    RomBlock 4, MppDriver, SerialDrivers

;; The driver .MPP, from its <DriverHeader> on.
MppDriver:
    DriverStart MppDriver, MPP_TAKES, OpenMpp, MppNotDone, ControlMpp, MppNoStatus, CloseMpp
    .byte 4, ".MPP", " (", APPLETALK_VERSION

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
    cmpi.w #MppControl::UNLOAD_NAMES - MppControl::ANSWER_LOOKUP,d3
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
    bpl MoreCalls
    movea.l d1,a3
    jsr [NamesRoutines::Second - NamesRoutines,a3]

    ;; Goes to the routine for the control calls about names.
    ;; In: d3 = the call's code, counted from <MppControl::ANSWER_LOOKUP>, a word, or below 0 for a heap that is made
    ;;   anew, a0 = the parameter block, a1 = <NamesCall::NAME>, d1 = <NamesCall::INTERVAL>, a byte, a2 = <MppVariable>
    MoreCalls:
    move.l [MppVariable::MORE_CALLS,a2],d2
    bpl LoadNames::ToDone
    movea.l d2,a3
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

;; Opens a socket: <MppControl::OPEN_SOCKET>. Without a number it gets one from 128 on, chosen by chance.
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
    FindPlace:
    moveq #SOCKET_PLACES - 1,d2
    NextPlace:
    tst.b [MppVariable::SOCKETS,a2,d2.w]
    dbeq d2,NextPlace
    bne Done
    tst.b d1
    bne HasNumber
    bsr.w RandomByte

    ; The place is a part of the number, so that no two are the same.
    andi.b #$F0,d0
    or.b d2,d0
    bset #7,d0
    move.b d0,d1
    HasNumber:
    move.b d1,[MppVariable::SOCKETS,a2,d2.w]
    lsl.w #2,d2
    move.l a1,[MppVariable::LISTENERS,a2,d2.w]
    clr.w d0
    Done:
    move [a7]+,sr
    rts
.endproc

;; Closes a socket: <MppControl::CLOSE_SOCKET>.
.proc CloseSocket
    moveq #ERROR_SOCKET,d0
    tst.b d1
    beq End
    bsr Find
    bne End
    clr.b [MppVariable::SOCKETS,a2,d2.w]
    clr.w d0
    End:
    bra LoadNames::ToDone

    ;; Finds an open socket.
    ;; In: d1 = its number, a byte, a2 = <MppVariable>
    ;; Out: zero = set if it is open, d2 = its place, a word
    ;; Keeps: d0-d1, d3-d7, a0-a7
    Find:
    moveq #SOCKET_PLACES - 1,d2
    NextPlace:
    cmp.b [MppVariable::SOCKETS,a2,d2.w],d1
    dbeq d2,NextPlace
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
    bra OpenSocket::Open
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
    bsr CloseSocket::Find
    bne Done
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
    beq Skip
    NextPlace:
    cmp.b [MppVariable::SOCKETS,a2,d2.w],d0
    dbeq d2,NextPlace
    bne Skip
    lsl.w #2,d2
    movea.l [MppVariable::LISTENERS,a2,d2.w],a5
    jmp [a5]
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

;; Status calls: there are none.
.proc MppNoStatus
    moveq #ERROR_STATUS,d0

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
