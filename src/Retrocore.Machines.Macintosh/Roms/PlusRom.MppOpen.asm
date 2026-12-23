; retrocore: style=strict
;; Macintosh Plus and SE ROMs: opening and closing AppleTalk ($41AE6E-$41B13F and $433B34-$433F21)
;;
;; <OpenMpp> takes the printer port, and finds a number for this computer that no other in the network has: it takes one
;; by chance, or the last one, and asks many times whether another has it. In the Macintosh SE's ROM a server can ask
;; for a number from 128 on, and that ROM works out how long to wait for things from the processor's speed.

;; How often <WatchLink> runs, in ticks.
LINK_TICKS = 20

;; How many times <OpenMpp> tries a node's number.
NODE_TRIES = 20
.if SE_ROM

;; How many times it tries a server's.
SERVER_NODE_TRIES = 120

;; The bit of <SPATalkB>, and of the byte at <IoParam::MISCELLANEOUS>, for a server's number, 128 or more.
SERVER_NODE_BIT = 7

;; Of the trap word's high byte at <IoParam::TRAP>, set if the call to open the driver says at <IoParam::MISCELLANEOUS>
;; which kind of number it wants.
EXTENDED_OPEN_BIT = 1

;; The low byte of the ROM's version, 9 bytes after <ROMBase>, from which on the ROM measures <TimeDBRA> and
;; <TimeSCCDB>: this ROM's.
TIMED_ROM_VERSION = $76
.endif

;; The places of the drivers in <UTableBase>, as offsets: the printer port's serial drivers, and .ATP.
SERIAL_INPUT_UNIT = 7 * 4
SERIAL_OUTPUT_UNIT = 8 * 4
ATP_UNIT = 10 * 4

;; The reference number of the driver .ATP.
ATP_REFERENCE = -11

;; The interrupt routines in <Lvl2DT>, as an offset, for a character of channel B. The next one is for its errors.
SCC_CHARACTER_B = 8

;; The SCC's register for the node whose frames a channel receives.
SCC_FRAME_ADDRESS = 6

;; The socket that bridges use, and the question that asks which network this is: its type and its size with the
;; headers.
BRIDGE_SOCKET = 1
BRIDGE_REQUEST_TYPE = 5
BRIDGE_REQUEST_BYTES = 9

;; Closes the driver: also .ATP, and gives the port back.
;; Out: d0-d2, a0-a4 = changed, d3 = changed in the Macintosh SE
.proc CloseMpp
    movea.l [UTableBase].w,a4
    adda.w #ATP_UNIT,a4
    movea.l [ABusVars].w,a2
    move.l a2,d0
    .if SE_ROM
    beq NotOpen
    .else
    beq.w NotOpen
    .endif
    st [MppVariable::ATP,a2]
    suba.w #IO_PARAM_BYTES,a7
    movea.l a7,a0
    move.w #ATP_REFERENCE,[IoParam::REFERENCE,a0]
    Trap Close
    adda.w #IO_PARAM_BYTES,a7
    .if SE_ROM

    ; Ends the calls about names, as when a program's heap is made anew.
    moveq #0,d3
    movea.l [MppVariable::MORE_CALLS,a2],a0
    jsr [a0]
    .endif
    move sr,-[a7]
    move #APPLETALK_HELD,sr
    lea [SccClosed,pc],a0
    bsr WriteScc
    lea [MppVariable::TASK,a2],a0
    Trap VRemove
    lea [MppVariable::SAVED_ROUTINES,a2],a0
    lea [Lvl2DT + SCC_CHARACTER_B].w,a3
    move.l [a0]+,[a3]+
    move.l [a0]+,[a3]+
    move.l [a0]+,[ExtStsDT].w
    movea.l -[a4],a0 ; Only moves A4 to this driver's own entry.
    move.l [MppVariable::SERIAL_OUTPUT,a2],d0
    beq OutputDone
    move.l d0,[SERIAL_OUTPUT_UNIT - ATP_UNIT + 4,a4]
    OutputDone:
    move.l [MppVariable::SERIAL_INPUT,a2],d0
    beq InputDone
    move.l d0,[SERIAL_INPUT_UNIT - ATP_UNIT + 4,a4]
    InputDone:
    move [a7]+,sr
    .if SE_ROM
    movea.l [MppVariable::ECHO,a2],a0
    Trap DisposPtr
    movea.l [MppVariable::NAMES,a2],a0
    Trap DisposPtr
    move.l [MppVariable::LOOKUP,a2],d0
    beq NoLookup
    moveq #NamesLookup::CODE,d1
    sub.l d1,d0
    movea.l d0,a0
    Trap DisposPtr
    NoLookup:
    .endif
    movea.l a2,a0
    Trap DisposPtr
    NotOpen:
    st [PortBUse].w
    Done:
    rts
.endproc

;; Writes settings to the SCC's channel B, each made by <SccPair>, up to a word of 0.
;; In: a0 = the settings
;; Out: d0 = 0, a word, a0 = after them, a3 = channel B for writing
;; Keeps: d1-d7, a1-a2, a4-a7
.proc WriteScc
    movea.l [SCCWr].w,a3
    NextPair:
    move.w [a0]+,d0
    beq CloseMpp::Done
    move.b d0,[a3]
    ror.w #8,d0
    move.b d0,[a3]
    bra NextPair
.endproc

;; What the SCC's channel B gets when the driver is closed: it is reset, and interrupts only for DCD, the
;; mouse's in the Macintosh Plus.
SccClosed:
    SccPair 9, $4A
    SccPair 10, 0
    SccPair 0, SCC_RESET_STATUS
    SccPair SCC_STATUS_INTERRUPTS, SCC_CARRIER_DETECT
    SccPair 1, 1 ; interrupts for the lines
    .dbyt 0

;; Opens the driver, if the printer port is free.
;; In: a1 = the driver's <DeviceEntry>, a0 = the parameter block
;; Out: d0 = 0, <ERROR_PORT_IN_USE>, <ERROR_PORT_NOT_SET>, or an error of <NewPtrRoutine>'s, a word, d1-d4, a0-a3 =
;;   changed
.proc OpenMpp
    .if SE_ROM
    btst #EXTENDED_OPEN_BIT + 8,[IoParam::TRAP,a0]
    beq UsualNode
    tst.b [IoParam::MISCELLANEOUS,a0]
    bpl UsualNode
    bset #SERVER_NODE_BIT,[SPATalkB].w
    bra NodeKindKnown
    UsualNode:
    bclr #SERVER_NODE_BIT,[SPATalkB].w
    NodeKindKnown:
    .endif
    moveq #ERROR_PORT_IN_USE,d0
    tst.b [PortBUse].w
    bpl CloseMpp::Done
    moveq #ERROR_PORT_NOT_SET,d0
    move.b [SPConfig].w,d1
    andi.b #$0F,d1
    subq.b #1,d1
    bgt CloseMpp::Done
    clr.l [ABusVars].w
    move.l #MppVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne CloseMpp::Done
    move.b #USE_APPLETALK,[PortBUse].w
    movea.l a0,a2
    move.l a2,[ABusVars].w
    move.l a1,[PortBInput].w

    ; Takes the serial drivers' entries out if the drivers have no version. The ROM's have one.
    movea.l [UTableBase].w,a0
    movea.l [SERIAL_OUTPUT_UNIT,a0],a3
    move.l a3,d0
    beq OutputDone
    movea.l [a3],a3
    tst.b [DeviceEntry::REQUESTS + 1,a3]
    bne OutputDone
    move.l d0,[MppVariable::SERIAL_OUTPUT,a2]
    clr.l [SERIAL_OUTPUT_UNIT,a0]
    OutputDone:
    movea.l [SERIAL_INPUT_UNIT,a0],a3
    move.l a3,d0
    beq InputDone
    movea.l [a3],a3
    tst.b [DeviceEntry::REQUESTS + 1,a3]
    bne InputDone
    move.l d0,[MppVariable::SERIAL_INPUT,a2]
    clr.l [SERIAL_INPUT_UNIT,a0]
    InputDone:
    .if SE_ROM
    move.w #TYPE_PLACES << 8 | SOCKET_PLACES,[MppVariable::PLACES,a2]
    .endif
    moveq #TYPE_PLACES - 1,d0
    NextType:
    st [MppVariable::TYPES,a2,d0.w]
    dbf d0,NextType
    .if SE_ROM
    lea [MppStart,pc],a0
    movea.l [ViaAddress].w,a1
    adda.w #Via::BUFFER_A,a1
    move.l a1,[MppVariable::PORT_A,a2]
    move.l [a0]+,[MppVariable::PACKET_END,a2]
    move.w [a0]+,[MppVariable::PACKET_END + 4,a2]
    move.w [a0]+,[MppVariable::STATUS_REGISTER,a2]

    ; The eight times from <MppVariable::END_WAIT> on, in turns of a loop: from <WaitTimes>, or, if the ROM hasn't
    ; measured the processor's speed, those that follow in <MppStart>. D0 counts the bytes.
    lea [MppVariable::END_WAIT,a2],a1
    moveq #WAIT_TIMES * 2,d0
    movea.l [ROMBase].w,a3
    cmpi.b #TIMED_ROM_VERSION,[9,a3]
    blt NotMeasured
    moveq #0,d1
    move.w [TimeDBRA].w,d1
    divu #100,d1
    lea [WaitTimes,pc],a3
    NextTime:
    move.w [a3]+,d3
    moveq #0,d2
    move.b [a3]+,d2
    divu d1,d2
    sub.w d2,d3
    tst.b [a3]+
    bmi WithScc
    mulu [TimeDBRA].w,d3
    SetTime:
    divu #1000,d3
    subq.w #1,d3
    move.w d3,[a1]+
    subq.w #2,d0
    bne NextTime
    bra TimesSet
    WithScc:
    mulu [TimeSCCDB].w,d3
    bra SetTime
    NotMeasured:
    Trap BlockMove
    TimesSet:
    .else
    lea [MppStart,pc],a1
    lea [ViaBase + Via::BUFFER_A],a0
    move.l a0,[MppVariable::PORT_A,a2]
    move.l [a1]+,[MppVariable::PACKET_END,a2]
    move.w [a1]+,[MppVariable::PACKET_END + 4,a2]
    move.w [a1]+,[MppVariable::STATUS_REGISTER,a2]
    move.b [a1]+,[MppVariable::END_WAIT,a2]
    .endif
    move sr,-[a7]
    move #APPLETALK_HELD,sr

    ; The interrupt routines.
    lea [Lvl2DT + SCC_CHARACTER_B].w,a3
    lea [MppVariable::SAVED_ROUTINES,a2],a1
    lea [PacketComes,pc],a0
    move.l [a3],[a1]+
    move.l a0,[a3]+
    lea [BadPacket,pc],a0
    move.l [a3],[a1]+
    move.l a0,[a3]+
    lea [LineChanged,pc],a0
    move.l [ExtStsDT].w,[a1]
    move.l a0,[ExtStsDT].w
    lea [MppVariable::TASK,a2],a0
    move.w #VERTICAL_BLANKING_TASK,[Task::TYPE,a0]
    lea [WatchLink,pc],a1
    move.l a1,[Task::ROUTINE,a0]
    move.w #LINK_TICKS,[Task::COUNT,a0]
    Trap VInstall
    bsr.w SetSccForPackets
    move.w [Ticks + 2].w,[MppVariable::RANDOM,a2]
    move [a7]+,sr

    ; The node's number: the last one that this computer had, or one by chance.
    move.b [SPATalkB].w,d0
    .if SE_ROM
    CheckNumber:
    tst.b d0
    .else
    bgt HasNumber
    TryAnother:
    bsr.w RandomByte
    HasNumber:
    andi.w #$007F,d0
    .endif
    beq TryAnother
    .if SE_ROM
    cmpi.b #$FF,d0
    bne HasNumber
    TryAnother:
    bsr.w RandomByte
    bclr #SERVER_NODE_BIT,d0
    tst.b [SPATalkB].w
    bpl CheckNumber
    bset #SERVER_NODE_BIT,d0
    bra CheckNumber
    HasNumber:
    .endif
    moveq #NODE_TRIES - 1,d4
    .if SE_ROM
    tst.b d0
    bpl TriesKnown
    moveq #SERVER_NODE_TRIES - 1,d4
    TriesKnown:
    .endif
    move.b d0,[a2]
    clr.b [MppVariable::NODE_SETTLED,a2]
    movea.l [SCCWr].w,a1
    move.b #SCC_FRAME_ADDRESS,[a1]
    clr.b [MppVariable::NODE_IN_USE,a2]
    move.b [a2],[a1]
    NextTry:
    st [MppVariable::TRYING,a2]
    move.b [a2],d2
    bsr.w TryNode
    WaitForTry:
    tst.b [MppVariable::TRYING,a2]
    bne WaitForTry
    tst.b [MppVariable::NODE_IN_USE,a2]
    bne TryAnother
    dbf d4,NextTry

    ; No one has it. It is kept for the next time.
    move.b [a2],[SPATalkB].w
    st [MppVariable::NODE_SETTLED,a2]
    lea [SPValid].w,a0
    moveq #-1,d0
    Trap WriteParam

    ; The routines for datagrams, and the socket for the bridges' packets.
    lea [TakeShortDatagram,pc],a3
    lea [MppVariable::SOCKETS,a2],a0
    move.l a3,-[a0]
    lea [TakeLongDatagram,pc],a3
    move.l a3,-[a0]
    lea [MppVariable::TYPE_ROUTINES,a2],a0
    move.b #LinkType::SHORT_DATAGRAM,-[a0]
    move.b #LinkType::LONG_DATAGRAM,-[a0]
    lea [BridgeListener,pc],a0
    move.l a0,[MppVariable::LISTENERS + (SOCKET_PLACES - 1) * 4,a2]
    move.b #BRIDGE_SOCKET,[MppVariable::SOCKETS + SOCKET_PLACES - 1,a2]

    ; Asks for a bridge, opens .ATP, and makes the variables for names.
    bsr.w AskForBridge
    .if SE_ROM

    ; What answers <ECHO_SOCKET>, with the parameters of its call to send a datagram.
    move.l #EchoVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne NoEcho
    move.l a0,[MppVariable::ECHO,a2]
    movea.l [PortBInput].w,a1
    move.w [DeviceEntry::REFERENCE,a1],[IoParam::REFERENCE,a0]
    lea [MppParam::CODE,a0],a1
    move.w #MppControl::WRITE_DATAGRAM,[a1]+
    move.w #ECHO_SOCKET << 8,[a1]+
    lea [EchoVariable::PARTS,a0],a3
    move.l a3,[a1]+
    lea [EchoVariable::HEADERS,a0],a1
    move.l a1,[2,a3]
    move.b #ECHO_TYPE,[DatagramHeader::TYPE,a1]
    lea [EchoVariable::DATA,a0],a1
    move.l a1,[6 + 2,a3]
    lea [EchoListener,pc],a1
    move.l a1,[MppVariable::LISTENERS + (SOCKET_PLACES - 2) * 4,a2]
    move.b #ECHO_SOCKET,[MppVariable::SOCKETS + SOCKET_PLACES - 2,a2]
    NoEcho:
    .endif
    lea [DatagramRoutines,pc],a0
    move.l a0,[MppVariable::DATAGRAMS,a2]
    lea [NamesRoutines,pc],a3
    move.l a3,[MppVariable::NAMES_ROUTINES,a2]
    suba.w #IO_PARAM_BYTES,a7
    lea [AtpDriverName,pc],a0
    move.l a0,[IoParam::NAME,a7]
    movea.l a7,a0
    clr.b [IoParam::PERMISSION,a0]
    Trap Open
    adda.w #IO_PARAM_BYTES,a7
    moveq #MppControl::LOAD_NAMES - MppControl::ANSWER_LOOKUP,d3
    bsr.w StartNames
    tst.w [MppVariable::NETWORK,a2]
    bne BridgeAsked
    bsr AskForBridge
    BridgeAsked:
    movea.l [PortBInput].w,a1
    move.b #APPLETALK_VERSION,[DeviceEntry::REQUESTS + 1,a1]
    moveq #0,d0
    rts
.endproc

;; Asks all computers which network this is. A bridge answers, and <BridgeListener> takes it. Waits until the question
;; is sent.
;; In: a2 = <MppVariable>
;; Out: d0-d3, a0-a1, a3 = changed
.proc AskForBridge
    ; The packet is made on the stack: its parts, and the headers with a type of 5 and a byte of 1.
    clr.w -[a7]
    subq.w #4,a7
    move.w #BRIDGE_REQUEST_BYTES,-[a7]
    movea.l a7,a1
    move.w #BRIDGE_REQUEST_TYPE << 8 | 1,-[a7]
    move.w #BRIDGE_SOCKET << 8 | BRIDGE_SOCKET,-[a7]
    move.w #BRIDGE_REQUEST_BYTES - DatagramHeader::LENGTH,-[a7]
    move.w #LinkType::SHORT_DATAGRAM,-[a7]
    st d2
    move.w d2,-[a7]
    lea [1,a7],a3
    move.l a3,[$000B,a3]
    bsr Send
    Wait:
    tst.b [MppVariable::TRYING,a2]
    beq Wait
    adda.w #$0012,a7
    rts

    ;; Sends the packet, and says when that is done.
    Send:
    bsr.w SendPacket
    st [MppVariable::TRYING,a2]
    rts
.endproc

;; The driver .ATP's name.
AtpDriverName:
    .byte 4, ".ATP", " "

;; Asks whether another computer has a node's number, and says when that is done.
;; In: a2 = <MppVariable>, d2 = the number, a byte
.proc TryNode
    bsr.w SendPacket::Start
    clr.b [MppVariable::TRYING,a2]
    rts
.endproc

;; Sets the SCC's channel B for AppleTalk's packets.
;; Out: d0 = 0, a word, a0, a3 = changed
;; Keeps: d1-d7, a1-a2, a4-a7
.proc SetSccForPackets
    lea [SccPackets,pc],a0
    bsr.w WriteScc
    lea [SccClock,pc],a0
    bra.w WriteScc
.endproc

;; What the SCC's channel B gets for AppleTalk: frames of SDLC with a clock in the data, FM0.
SccPackets:
    SccPair 9, $40                     ; resets the channel
    SccPair 4, $20                     ; SDLC
    SccPair SCC_CLOCK_STATUS, $E0      ; FM0, and the checksum starts with ones
    SccPair SCC_FRAME_ADDRESS, 0       ; the computer's node, not known yet
    SccPair 7, $7E                     ; a frame's start and end
    SccPair 12, 6                      ; the bits' rate: 3.672 MHz / (2 * (6 + 2)), some 230 kHz
    SccPair 13, 0
    SccPair SCC_CLOCK, $C0             ; FM for the clock's recovery
    SccPair SCC_RECEIVER, RECEIVER_ON
    SccPair 2, 0                       ; the interrupts' vector
    SccPair SCC_STATUS_INTERRUPTS, SCC_CARRIER_DETECT
    SccPair 1, 9                       ; interrupts for the lines and for a frame's first character
    SccPair 9, $0A                     ; interrupts on, and no vector of the SCC on the bus
    .dbyt 0

;; What it gets then: the clocks.
SccClock:
    SccPair 11, $70                    ; receives by the data's clock, sends by the bit rate generator
    SccPair SCC_CLOCK, $21             ; looks for the data's clock, the bit rate generator on
    SccPair SCC_SENDER, SENDER_OFF
    .dbyt 0

;; What <OpenMpp> puts into the driver's variables: <MppVariable::PACKET_END>, <MppVariable::STATUS_REGISTER> and
;; <MppVariable::END_WAIT>, in the Macintosh SE's ROM with the seven times after it, for a processor at 7.8 MHz.
MppStart:
    SccWrite SCC_SENDER, SENDER_OFF
    SccWrite SCC_CLOCK, FORGET_CLOCK
    SccWrite SCC_RECEIVER, RECEIVER_ON
    .dbyt $2100
    .if SE_ROM
    .dbyt 70, 20, 30, 130, 125, 40, 20, 57

;; How many times there are.
WAIT_TIMES = 8

;; The times from <MppVariable::END_WAIT> on: in microseconds, a word; what is taken off for the code around the loop,
;; as microseconds times a hundredth of <TimeDBRA>, a byte; and 0 for a loop that only counts, or $FF for one that reads
;; the SCC each time.
WaitTimes:
    .dbyt 98
    .byte 58, 0
    .dbyt 100
    .byte 0, $FF
    .dbyt 200
    .byte 0, $FF
    .dbyt 500
    .byte 0, $FF
    .dbyt 400
    .byte 114, $FF
    .dbyt 70
    .byte 44, 0
    .dbyt 30
    .byte 0, 0
    .dbyt 100
    .byte 90, 0
    .else
    .byte 70, 0
    .endif

;; Nothing uses this text.
MppCopyright:
    .byte "COPYRIGHT (C) APPLE COMPUTER"
