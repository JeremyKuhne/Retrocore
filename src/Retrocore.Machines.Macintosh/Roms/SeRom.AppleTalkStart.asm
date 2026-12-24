; retrocore: style=strict
;; Macintosh Classic ROM: starting from an AppleTalk server, the network ($41E30A-$41EECD)
;;
;; The driver `.ATBOOT`, which `.netBOOT` (SeRom.NetStart.asm) opens and calls to start the computer from a server on
;; AppleTalk. This module has the driver's routines, the icon that shows how far it is, and the exchange with the
;; server, which sends one program. SeRom.StartImage.asm has the driver's calls, and checks that program and runs it.
;;
;; The computer looks for the servers by the type "BootServer" and the name in the settings, a number, and asks each one
;; that it finds with a <UserRequest>. The first server that answers with a <ServerReply> is the one. The reply has the
;; computer's startup blocks, and says how long the program is. The computer then asks for the program's blocks with an
;; <ImageRequest>, a bit for each block that it hasn't got, and the server sends them all, each with its number in an
;; <ImageBlock>. When none has come for a while, the computer asks again for those that are left.
;;
;; All of these are datagrams of the type <START_DATAGRAM>, whose first byte is a <StartPacket> and whose second one is
;; <START_VERSION>.

;; How many bytes the startup blocks have.
STARTUP_BLOCK_BYTES = 1024

;; The type of the resource 'lmgr', which chooses the network's link.
LINK_MANAGER_TYPE = $6C6D6772

;; The variables of `.ATBOOT`, as offsets.
.enum AppleTalkStartVariable
    ;; The reference number of `.netBOOT`: a word.
    NET_START = 0
    ;; What a call gives that has nothing else to give: a word. The ROM only clears it.
    RESULT = 2
    ;; The address of the server's program, or 0.
    PROGRAM = 4
    ;; The program's digest, as <GetProgram> makes it: <DIGEST_BYTES>.
    DIGEST = 8
    ;; The server's address: a word for its network, and bytes for its node and socket.
    SERVER = $18
    ;; The server's <ServerReply>.
    REPLY = $1C
    ;; The address of the <NetStartSettings>, or 0.
    SETTINGS = $026A
    ;; How many calls have failed since the settings were last taken away for it: a word.
    FAILURES = $026E
    ;; The error of the one that did it: a word.
    ERROR = $0270
    ;; How many bytes there are.
    SIZE = $0272
.endenum

;; The type of the datagrams, as <DatagramHeader::TYPE>.
START_DATAGRAM = 10

;; What they have in their second byte. A packet with a higher number isn't taken.
START_VERSION = 1

;; Their first byte.
.enum StartPacket
    ;; The computer asks a server to start it: a <UserRequest>.
    USER_REQUEST = 1
    ;; The server answers: a <ServerReply>.
    SERVER_REPLY = 2
    ;; The computer asks for blocks of the program: an <ImageRequest>.
    IMAGE_REQUEST = 3
    ;; A block of the program: an <ImageBlock>.
    IMAGE_BLOCK = 4
    ;; Nothing is known of this one: the computer reads its first bytes, and leaves the rest unread.
    UNUSED = 7
.endenum

;; A <StartPacket::USER_REQUEST>, as offsets.
.enum UserRequest
    TYPE = 0 ;; <StartPacket>
    VERSION = 1 ;; <START_VERSION>
    ;; What the computer wants to start, <NetStartSettings::SYSTEM>: a word.
    SYSTEM = 2
    ;; The ticks at which it was sent. The reply has them again.
    TICKS = 4
    ;; The user's name, with its length before it.
    NAME = 8
    ;; How many bytes there are.
    SIZE = 42
.endenum

;; A <StartPacket::SERVER_REPLY>, as offsets.
.enum ServerReply
    TYPE = 0 ;; <StartPacket>
    VERSION = 1 ;; <START_VERSION>
    ;; <UserRequest::SYSTEM>, and <UserRequest::TICKS>.
    SYSTEM = 2
    TICKS = 4
    ;; How many bytes a block of the program has: a word.
    BLOCK_BYTES = 8
    ;; The program's number, which its blocks have: a word.
    IMAGE = 10
    ;; 0, or why the server refuses: a word.
    REFUSAL = 12
    ;; How many blocks the program has: a long.
    BLOCKS = 14
    ;; The computer's startup blocks.
    STARTUP_BLOCKS = $9E
    ;; How many bytes there can be: as many as a datagram takes.
    SIZE = 586
.endenum

;; A <StartPacket::IMAGE_REQUEST>, as offsets.
.enum ImageRequest
    TYPE = 0 ;; <StartPacket>
    VERSION = 1 ;; <START_VERSION>
    ;; <ServerReply::IMAGE>.
    IMAGE = 2
    ;; Two bytes that are cleared.
    UNUSED = 4
    ;; A bit for each block that is wanted, from bit 0 of the first byte on.
    BLOCKS = 8
.endenum

;; A <StartPacket::IMAGE_BLOCK>, as offsets.
.enum ImageBlock
    TYPE = 0 ;; <StartPacket>
    VERSION = 1 ;; <START_VERSION>
    ;; <ServerReply::IMAGE>, and the block's number, from 0 on: words.
    IMAGE = 2
    BLOCK = 4
    ;; The block, of <ServerReply::BLOCK_BYTES>.
    DATA = 6
.endenum

;; What the computer keeps while the program comes, as offsets. The routine for the datagrams, <TakeStartPacket>, finds
;; it by <StartTransferInUse>.
.enum StartTransfer
    ;; The program's number, a word, or <NO_IMAGE> until there is a server.
    IMAGE = 0
    ;; What the computer wants to start: a word.
    SYSTEM = 2
    ;; The address of the bits for the blocks that are there.
    BITS = 4
    ;; The last block's number: a word.
    LAST_BLOCK = 8
    ;; How many blocks are there: a word.
    RECEIVED = 10
    ;; The program's address, or 0 until it has one.
    PROGRAM = 12
    ;; How many bytes a block has: a word.
    BLOCK_BYTES = 16
    ;; The ticks of the last packet, and those of the last block that was a new one.
    PACKET_TICKS = 18
    BLOCK_TICKS = 22
    ;; How many ticks without a packet it takes until the computer asks again.
    PATIENCE = 26
    ;; The ticks that the server took to answer, four times as many, and by what they are multiplied for
    ;; <StartTransfer::PATIENCE>: words.
    ANSWER_TICKS = 30
    FACTOR = 32
    ;; The ticks at which the computer asked for blocks, or 0 since a new one came.
    REQUEST_TICKS = 34
    ;; The server's address.
    SERVER = 38
    ;; What it answered, a <ServerReply>.
    REPLY = 46
.endenum

;; As <StartTransfer::IMAGE>, that no server has answered.
NO_IMAGE = $FFFF

;; The address of the <StartTransfer> that is under way.
StartTransferInUse = $0B50

;; The errors of the driver's own. Its caller, <GetNetBlocks>, makes one of all of them.
ERROR_START_MEMORY = -2
ERROR_NO_SERVER_ANSWER = -3
ERROR_BLOCKS_MISSING = -4
ERROR_WRONG_PROGRAM = -5
ERROR_NO_PROGRAM = -6

;; What <OpenStartScreen> gets ready for drawing, as offsets.
.enum StartScreen
    ;; QuickDraw's variables, the <QuickDrawGlobals> before this and the port's address.
    QUICKDRAW = $CA
    ;; What A5 leads to: the address of that.
    GLOBALS = $CE
    ;; The <DrawingPort>.
    PORT = $D2
    ;; Which icon comes next: a word.
    STAGE = $013E
    ;; How many bytes there are.
    SIZE = $0140
.endenum

;; A call that sends a datagram of the driver's own, as offsets: the <IoParam> with <MppParam>, then these.
.enum StartDatagram
    ;; The datagram's parts, as <MppParam::ADDRESS> takes them: the first word for the driver's own use, the headers and
    ;; the packet, each a word for its length and its address, and a word of 0.
    PARTS = $2C
    ;; The packet.
    PACKET = $3E
.endenum

;; The driver `.ATBOOT`, a <DriverHeader>. It is all in its control calls, <NetStartCall>.
AtBootDriver:
    DriverStart AtBootDriver, RomDriver::CONTROLS, OpenAtBoot, IgnoreAtBoot, ControlAtBoot, IgnoreAtBoot, CloseAtBoot
    .byte 7, ".ATBOOT", 1, 0

;; Opens `.ATBOOT`: makes its variables, and opens AppleTalk's driver `.MPP`. If the ROM or its additions have a manager
;; for links, that one is started first. The Control key stops it.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, or <ERROR_OPEN>, a word, d1, d3, a0-a1, a3 = changed
.proc OpenAtBoot
    move.l [DeviceEntry::STORAGE,a1],d3
    bgt HaveVariables
    move.l #AppleTalkStartVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,d3
    beq.w Failed
    move.l d3,[DeviceEntry::STORAGE,a1]

    ; This opens `.netBOOT` again, only for its reference number. An error would be below 0, so that none is seen.
    HaveVariables:
    suba.w #IO_PARAM_BYTES,a7
    movea.l a7,a0
    clr.b [IoParam::PERMISSION,a0]
    lea [NetStartName,pc],a1
    move.l a1,[IoParam::NAME,a0]
    Trap Open
    tst.w [IoParam::RESULT,a0]
    adda.w #IO_PARAM_BYTES,a7
    bgt.w Failed
    movea.l d3,a3
    move.w [IoParam::REFERENCE,a0],[a3]
    btst #CONTROL_KEY_BIT,[ControlKeyHeld].w
    bne.w Failed
    movem.l d2-d7/a0-a6,-[a7]

    ; The manager for links comes with a later AppleTalk. No ROM has one.
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    subq.w #4,a7
    move.l #LINK_MANAGER_TYPE,-[a7]
    clr.w -[a7]
    Trap GetResource
    move.l [a7]+,d5
    beq OpenAppleTalk
    bsr.w LoadLinks

    ; It wants a system of version 6.0.5, and none is there yet that would say what it is.
    move.w #Traps::SysEnvirons,d0
    Trap GetTrapAddress, CLEAR
    movea.l a0,a5
    move.w #Traps::SysEnvirons,d0
    lea [SayLaterSystem,pc],a0
    Trap SetTrapAddress, CLEAR
    OpenAppleTalk:
    suba.w #IO_PARAM_BYTES,a7
    movea.l a7,a0
    clr.b [IoParam::PERMISSION,a0]
    lea [AppleTalkName,pc],a1
    move.l a1,[IoParam::NAME,a0]
    Trap Open
    move.w [IoParam::RESULT,a0],d1
    adda.w #IO_PARAM_BYTES,a7
    tst.l d5
    beq Opened
    movea.l a5,a0
    move.w #Traps::SysEnvirons,d0
    Trap SetTrapAddress, CLEAR
    Opened:
    movem.l [a7]+,d2-d7/a0-a6
    tst.w d1
    bne Failed
    moveq #0,d0
    rts
    Failed:
    move.w #ERROR_OPEN,d0
    rts
    AppleTalkName:
    .byte 4, ".MPP", 0
    NetStartName:
    .byte 8, ".netBoot", 0
    ; This routine's name, for debuggers.
    .byte 11, "ATBoot Open", 0, 0
.endproc

;; Closes `.ATBOOT`: gives back the server's program and the variables. The routine then clears a long in the variables,
;; where the entry's <DeviceEntry::STORAGE> was meant.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, d1-d3, a0, a3 = changed
.proc CloseAtBoot
    move.l [DeviceEntry::STORAGE,a1],d3
    beq Return
    movea.l d3,a3
    move.l [AppleTalkStartVariable::PROGRAM,a3],d0
    beq NoProgram
    movea.l d0,a0
    Trap DisposPtr
    NoProgram:
    movea.l a3,a0
    Trap DisposPtr
    clr.l [DeviceEntry::STORAGE,a3]
    Return:
    moveq #0,d0
.endproc

;; The driver's routine for reading, writing and status calls, which it doesn't take.
;; Keeps: d0-d7, a0-a7
.proc IgnoreAtBoot
    rts

    ; The name of <CloseAtBoot>, for debuggers.
    .byte 12, "ATBoot Close", 0
    ; Nothing comes here.
    rts
.endproc

;; The routine for control calls, <NetStartCall>. Without the driver's variables it takes 4 bytes too many off the
;; stack, and the request's results go into the driver's entry.
;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, or an error, a word, d1-d2, a3 = changed, d4, a5 as by <GetServerProgram>, and a0-a1 = changed without
;;   the variables
.proc ControlAtBoot
    move.l a1,-[a7]
    move.l a0,-[a7]
    moveq #-1,d0
    move.l [DeviceEntry::STORAGE,a1],-[a7]
    beq.w Called
    move.l a0,-[a7]
    jsr [DoNetStartCall,pc]
    Called:
    addq.l #8,a7
    movea.l [a7]+,a0
    move.l #STARTUP_BLOCK_BYTES,[IoParam::ACTUAL,a0]
    move.w d0,[IoParam::RESULT,a0]
    movea.l [a7]+,a1
    movea.l [JIODone].w,a3
    jmp [a3]

    ; The routine's name, for debuggers.
    .byte 14, "ATBoot Control", 0
.endproc

;; Where <Traps::SysEnvirons> says the system's version, a word, and what <SayLaterSystem> gives there.
SYSTEM_VERSION = 4
LATER_SYSTEM = $0605

;; In place of the trap <Traps::SysEnvirons> while AppleTalk is opened: says that the system is version 6.0.5, and
;; nothing else.
;; In: a0 = where to say it
;; Out: d0 = 0
;; Keeps: d1-d7, a0-a7
.proc SayLaterSystem
    move.w #LATER_SYSTEM,[SYSTEM_VERSION,a0]
    moveq #0,d0
    rts
.endproc

;; Starts QuickDraw, and opens a port for all of the screen.
;; In: 4(a7) = the address of the <StartScreen>
;; Out: a5 = <StartScreen::GLOBALS>, d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a4, a6-a7
.proc OpenStartScreen
    move.l a3,-[a7]
    movea.l [8,a7],a3
    pea [StartScreen::GLOBALS,a3]
    jsr [SetGlobals,pc]
    pea [StartScreen::QUICKDRAW,a3]
    Trap InitGraf
    pea [StartScreen::PORT,a3]
    Trap OpenPort
    addq.l #4,a7
    movea.l [a7]+,a3
    rts
.endproc

;; Closes the port of <OpenStartScreen>.
;; In: 4(a7) = the address of the <StartScreen>
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc CloseStartScreen
    move.l a3,-[a7]
    movea.l [8,a7],a3
    pea [StartScreen::PORT,a3]
    Trap ClosePort
    movea.l [a7]+,a3
    rts
.endproc

;; How many points <PlaceIcon> puts it above the middle.
ICON_RISE = 10

;; Makes a rectangle of a size in the middle of another, 10 points higher.
;; In: 4(a7) = the address of the <Rectangle>, 8(a7), 12(a7) = half the width and half the height, longs
;; Out: d0-d1 = changed
;; Keeps: d2-d7, a0-a7
.proc PlaceIcon
    movem.l d6-d7/a3,-[a7]
    move.w [$1A,a7],d6
    move.w [$16,a7],d7
    movea.l [$10,a7],a3
    move.w [Rectangle::BOTTOM,a3],d0
    sub.w [a3],d0
    ext.l d0
    asr.l #1,d0
    ext.l d6
    sub.l d6,d0
    moveq #ICON_RISE,d1
    sub.l d1,d0
    add.w d0,[a3]
    move.w [Rectangle::RIGHT,a3],d0
    sub.w [Rectangle::LEFT,a3],d0
    ext.l d0
    asr.l #1,d0
    ext.l d7
    sub.l d7,d0
    add.w d0,[Rectangle::LEFT,a3]
    move.w d6,d0
    add.w [a3],d0
    add.w d6,d0
    move.w d0,[Rectangle::BOTTOM,a3]
    move.w d7,d0
    add.w [Rectangle::LEFT,a3],d0
    add.w d7,d0
    move.w d0,[Rectangle::RIGHT,a3]
    movem.l [a7]+,d6-d7/a3
    rts
.endproc

;; The frame of <DrawStartIcon>.
.enum StartIconFrame
    ;; The icon and what it covers, each a <BitMap>.
    ICON = -$24
    MASK = -$16
    ;; Where on the screen it goes, a <Rectangle>.
    PLACE = -8
    ;; The arguments: the <StartScreen>, the icon, and a long that is 0 if the place isn't to be made gray first.
    SCREEN = 8
    POINTS = 12
    CLEARS = 16
    ;; Where the registers are kept.
    SAVED = -$2C
.endenum

;; Draws an icon in the middle of the screen.
;; In: 4(a7) = the arguments, as <StartIconFrame> has them
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc DrawStartIcon
    link a6,#StartIconFrame::ICON
    movem.l a3-a4,-[a7]
    movea.l [StartIconFrame::POINTS,a6],a4
    movea.l [StartIconFrame::SCREEN,a6],a3
    lea [StartIconFrame::PLACE,a6],a0
    lea [StartScreen::PORT + DrawingPort::RECTANGLE,a3],a1
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    moveq #ICON_POINTS / 2,d0
    move.l d0,-[a7]
    move.l d0,-[a7]
    pea [StartIconFrame::PLACE,a6]
    jsr [PlaceIcon,pc]
    pea [StartScreen::PORT,a3]
    Trap SetPort
    move.l a4,[StartIconFrame::ICON,a6]
    move.w #ICON_POINTS / 8,[StartIconFrame::ICON + BitMap::ROW_BYTES,a6]
    pea [StartIconFrame::ICON + BitMap::BOUNDS,a6]
    moveq #0,d0
    move.w d0,-[a7]
    move.w d0,-[a7]
    moveq #ICON_POINTS,d1
    move.w d1,-[a7]
    move.w d1,-[a7]
    Trap SetRect
    lea [FindStartIcon::StartIconMask,pc],a0
    move.l a0,[StartIconFrame::MASK,a6]
    move.w #ICON_POINTS / 8,[StartIconFrame::MASK + BitMap::ROW_BYTES,a6]
    pea [StartIconFrame::MASK + BitMap::BOUNDS,a6]
    moveq #0,d0
    move.w d0,-[a7]
    move.w d0,-[a7]
    moveq #ICON_POINTS,d1
    move.w d1,-[a7]
    move.w d1,-[a7]
    Trap SetRect
    tst.l [StartIconFrame::CLEARS,a6]
    lea [$0C,a7],a7
    beq Draw
    pea [StartIconFrame::PLACE,a6]
    pea [StartScreen::QUICKDRAW + QuickDrawGlobals::GRAY,a3]
    Trap FillRect
    Draw:
    pea [StartIconFrame::ICON,a6]
    pea [StartIconFrame::MASK,a6]
    pea [StartScreen::PORT + DrawingPort::BITS,a3]
    pea [StartIconFrame::ICON + BitMap::BOUNDS,a6]
    pea [StartIconFrame::MASK + BitMap::BOUNDS,a6]
    pea [StartIconFrame::PLACE,a6]
    Trap CopyMask
    movem.l [StartIconFrame::SAVED,a6],a3-a4
    unlk a6
    rts
.endproc

;; How many icons <ShowStartProgress> has.
START_ICONS = 3

;; Draws the next one of the <FindStartIcon::StartIcons>, if there is one left.
;; In: 4(a7) = the address of the <StartScreen>
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc ShowStartProgress
    movem.l d7/a3-a4,-[a7]
    movea.l [$10,a7],a3
    moveq #0,d7
    moveq #START_ICONS,d0
    cmp.w [StartScreen::STAGE,a3],d0
    ble Return
    tst.w [StartScreen::STAGE,a3]
    bne Draw
    moveq #1,d7
    Draw:
    move.w [StartScreen::STAGE,a3],d0
    ext.l d0
    move.l d0,-[a7]
    jsr [FindStartIcon,pc]
    movea.l d0,a4
    addq.w #1,[StartScreen::STAGE,a3]
    move.l d7,-[a7]
    move.l a4,-[a7]
    move.l a3,-[a7]
    jsr [DrawStartIcon,pc]
    lea [$10,a7],a7
    Return:
    movem.l [a7]+,d7/a3-a4
    rts
.endproc

;; The frame of <AskServer>, and of <AskForBlocks>.
.enum AskFrame
    ;; The datagram's headers.
    HEADERS = -$12
    ;; The arguments: the <StartDatagram>, the server's address, and for <AskForBlocks> the <StartTransfer>.
    DATAGRAM = 8
    SERVER = 12
    TRANSFER = 16
    ;; Where the registers are kept.
    SAVED = -$1A
.endenum

;; Sends a <UserRequest> to a server, with the time.
;; In: 4(a7) = the arguments, as <AskFrame> has them
;; Out: d0 = the driver's result, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc AskServer
    link a6,#AskFrame::HEADERS
    movem.l a3-a4,-[a7]
    lea [AskFrame::HEADERS,a6],a4
    movea.l [AskFrame::DATAGRAM,a6],a3
    subq.l #4,a7
    Trap TickCount
    move.l [a7]+,[StartDatagram::PACKET + UserRequest::TICKS,a3]
    pea [StartDatagram::PARTS,a3]
    move.l a4,-[a7]
    pea [StartDatagram::PACKET,a3]
    move.l [AskFrame::SERVER,a6],-[a7]
    moveq #START_DATAGRAM,d0
    move.w d0,-[a7]
    moveq #UserRequest::SIZE,d1
    move.w d1,-[a7]
    jsr [MakeDatagramParts,pc]
    subq.l #2,a7
    move.l a3,-[a7]
    moveq #0,d0
    move.b d0,-[a7]
    jsr [AppleTalkCalls::WriteDatagram,pc]
    move.w [a7]+,d0
    movem.l [AskFrame::SAVED,a6],a3-a4
    unlk a6
    rts
.endproc

;; What looking for a name takes, as offsets.
.enum StartLookup
    ;; The name that is looked for, its type and its zone, each with its length before it.
    NAME = 0
    ;; The call, a <NamesCall>.
    CALL = $38
.endenum

;; How many bytes the servers' names can take.
FOUND_NAMES_BYTES = $DE

;; The frame of <LookForServers>.
.enum LookupFrame
    ;; The arguments: the type and the name to look for, where to put the ones that are found, the <StartLookup>,
    ;; and the low part of longs: how many to find at the most, a word, and bytes for whether not to wait, for the
    ;; time between the looks, in units of 8 ticks, and for how many looks.
    TYPE = 8
    NAME = 12
    FOUND = 16
    LOOKUP = 20
    MOST = 26
    GOES_ON = 31
    INTERVAL = 35
    LOOKS = 39
    ;; Where the registers are kept.
    SAVED = -8
.endenum

;; Looks for names on the network, in the computer's own zone.
;; In: 4(a7) = the arguments, as <LookupFrame> has them
;; Out: d0 = the driver's result, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc LookForServers
    link a6,#0
    movem.l a3-a4,-[a7]
    movea.l [LookupFrame::LOOKUP,a6],a4
    lea [StartLookup::CALL,a4],a3
    move.l a4,-[a7]
    move.l [LookupFrame::NAME,a6],-[a7]
    move.l [LookupFrame::TYPE,a6],-[a7]
    pea [OwnZone,pc]
    jsr [PackName,pc]
    move.l a4,[NamesCall::NAME,a3]
    move.b [LookupFrame::INTERVAL,a6],[NamesCall::INTERVAL,a3]
    move.b [LookupFrame::LOOKS,a6],[NamesCall::COUNT,a3]
    move.l [LookupFrame::FOUND,a6],[NamesCall::ADDRESS,a3]
    move.w #FOUND_NAMES_BYTES,[NamesCall::SIZE,a3]
    move.w [LookupFrame::MOST,a6],[NamesCall::MOST,a3]
    moveq #0,d0
    move.l d0,[IoParam::COMPLETION,a3]
    subq.l #2,a7
    pea [StartLookup::CALL,a4]
    move.b [LookupFrame::GOES_ON,a6],-[a7]
    jsr [AppleTalkCalls::LookUpName,pc]
    move.w [a7]+,d0
    movem.l [LookupFrame::SAVED,a6],a3-a4
    unlk a6
    rts
    OwnZone:
    .byte 1, "*", 0, 0
.endproc

;; The socket that the computer sends from and listens at.
START_SOCKET = 10

;; Gets a <UserRequest> ready to send.
;; In: 4(a7) = the address of the request, 8(a7) = that of the <StartDatagram>
;; Out: a0-a1, d0 = changed
;; Keeps: d1-d7, a2-a7
.proc MakeUserRequest
    movem.l a3-a4,-[a7]
    movea.l [$0C,a7],a4
    movea.l [$10,a7],a3
    move.b #START_SOCKET,[MppParam::SOCKET,a3]
    clr.b [MppParam::CHECKSUM,a3]
    lea [StartDatagram::PARTS,a3],a0
    move.l a0,[MppParam::ADDRESS,a3]
    lea [StartDatagram::PACKET,a3],a0
    movea.l a4,a1
    moveq #UserRequest::SIZE / 4 - 1,d0
    NextLong:
    move.l [a1]+,[a0]+
    dbf d0,NextLong
    move.w [a1]+,[a0]+
    movem.l [a7]+,a3-a4
    rts
.endproc

;; Writes a server's number as its name: the hexadecimal digits, with the last one first.
;; In: 4(a7) = the number, the low word of a long, 8(a7) = where to put the name
;; Out: d0-d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc WriteServerNumber
    movem.l d7/a3-a4,-[a7]
    move.w [$12,a7],d7
    movea.l [$14,a7],a3
    lea [Digits,pc],a4
    moveq #$0F,d0
    and.w d7,d0
    ext.l d0
    add.l a4,d0
    movea.l d0,a0
    move.b [a0],[1,a3]
    ext.l d7
    move.l d7,d0
    asr.l #4,d0
    moveq #$0F,d1
    and.l d0,d1
    add.l a4,d1
    movea.l d1,a0
    move.b [a0],[2,a3]
    ext.l d7
    move.l d7,d0
    asr.l #8,d0
    moveq #$0F,d1
    and.l d0,d1
    add.l a4,d1
    movea.l d1,a0
    move.b [a0],[3,a3]
    ext.l d7
    moveq #$0C,d0
    move.l d7,d1
    asr.l d0,d1
    moveq #$0F,d0
    and.l d1,d0
    add.l a4,d0
    movea.l d0,a0
    move.b [a0],[4,a3]
    move.b #4,[a3]
    movem.l [a7]+,d7/a3-a4
    rts
    Digits:
    .byte "0123456789ABCDEF", 0, 0
.endproc

;; The frame of <FindServer>.
.enum FindServerFrame
    ;; How many ticks to wait for an answer.
    TICKS = -$023E
    ;; The <StartDatagram> with the request.
    REQUEST = -$023A
    ;; The <StartLookup>.
    LOOKUP = -$01D2
    ;; An error, a word, which no one looks at.
    ERROR = -$019C
    ;; The server's address.
    SERVER = -$016E
    ;; The name of a server that was found, its type and its zone, and its address.
    FOUND = -$016A
    ADDRESS = -$0104
    ;; The name to look for.
    NAME = -$0100
    ;; The arguments, the first two and the fourth of them the low part of longs: the time between the looks, a byte
    ;; in units of 8 ticks, how many looks, a byte, the servers' type, the number of the one that is wanted, a word,
    ;; the <UserRequest>, and the <StartTransfer>.
    INTERVAL = 11
    LOOKS = 15
    TYPE = 16
    NUMBER = 22
    PACKET = 24
    TRANSFER = 28
    ;; Where the registers are kept.
    SAVED = -$0256
.endenum

;; Looks for servers, and asks one after the other to start this computer until one answers. The last one is then asked
;; again every <FindServerFrame::INTERVAL> times 16 ticks, a number of which only the low byte is taken, until four
;; times that has passed.
;; In: 4(a7) = the arguments, as <FindServerFrame> has them
;; Out: d0 = the server's address, or -1, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc FindServer
    link a6,#FindServerFrame::TICKS
    movem.l d4-d7/a3-a4,-[a7]
    movea.l [FindServerFrame::TRANSFER,a6],a3
    moveq #0,d0
    movea.l d0,a4
    moveq #1,d5
    move.w #$FFFF,[FindServerFrame::SERVER,a6]
    move.b #$FF,[FindServerFrame::SERVER + 2,a6]
    move.b #$FF,[FindServerFrame::SERVER + 3,a6]
    move.l a3,d1
    beq.w Done
    move.w #NO_IMAGE,[a3]
    pea [FindServerFrame::NAME,a6]
    moveq #0,d0
    move.w [FindServerFrame::NUMBER,a6],d0
    move.l d0,-[a7]
    jsr [WriteServerNumber,pc]
    pea [FindServerFrame::REQUEST,a6]
    move.l [FindServerFrame::PACKET,a6],-[a7]
    jsr [MakeUserRequest,pc]
    subq.l #4,a7
    pea [FOUND_NAMES_BYTES].w
    jsr [NewSystemPointer,pc]
    movea.l [a7]+,a4
    move.l a4,d0
    lea [$10,a7],a7
    beq.w Done
    moveq #0,d0
    move.w [a3],d0
    cmpi.l #NO_IMAGE,d0
    bne LookAtAnswer
    moveq #0,d0
    move.b [FindServerFrame::LOOKS,a6],d0
    move.l d0,-[a7]
    moveq #0,d0
    move.b [FindServerFrame::INTERVAL,a6],d0
    move.l d0,-[a7]
    moveq #0,d0
    move.l d0,-[a7]
    moveq #1,d1
    move.l d1,-[a7]
    pea [FindServerFrame::LOOKUP,a6]
    move.l a4,-[a7]
    pea [FindServerFrame::NAME,a6]
    move.l [FindServerFrame::TYPE,a6],-[a7]
    jsr [LookForServers,pc]
    tst.w d0
    lea [$20,a7],a7
    bne.w Done
    bra LookAtAnswer
    AskNext:
    move.l [FindServerFrame::ADDRESS,a6],-[a7]
    pea [FindServerFrame::REQUEST,a6]
    jsr [AskServer,pc]
    addq.l #8,a7
    LookAtAnswer:
    moveq #0,d0
    move.w [a3],d0
    cmpi.l #NO_IMAGE,d0
    bne AskedAll
    cmp.w [FindServerFrame::LOOKUP + StartLookup::CALL + NamesCall::FOUND,a6],d5
    bgt AskedAll

    ; Asks the next of the servers that were found.
    subq.l #2,a7
    move.l a4,-[a7]
    move.w [FindServerFrame::LOOKUP + StartLookup::CALL + NamesCall::FOUND,a6],-[a7]
    move.w d5,-[a7]
    addq.w #1,d5
    pea [FindServerFrame::FOUND,a6]
    pea [FindServerFrame::ADDRESS,a6]
    jsr [ExtractName,pc]
    move.w [a7]+,[FindServerFrame::ERROR,a6]
    beq AskNext

    ; All are asked. Waits for an answer, and asks the last one again.
    AskedAll:
    tst.w [FindServerFrame::LOOKUP + StartLookup::CALL + NamesCall::FOUND,a6]
    ble Done
    subq.l #4,a7
    Trap TickCount
    move.l [a7]+,d6
    move.b [FindServerFrame::INTERVAL,a6],d0
    lsl.b #4,d0
    moveq #0,d1
    move.b d0,d1
    move.l d1,d7
    move.l d6,d4
    move.l d7,d0
    lsl.l #2,d0
    move.l d0,[FindServerFrame::TICKS,a6]
    bra LookAtTime
    StillWaiting:
    subq.l #4,a7
    Trap TickCount
    move.l [a7]+,d0
    sub.l d4,d0
    cmp.l d0,d7
    bcc LookAtTime
    subq.l #4,a7
    Trap TickCount
    move.l [a7]+,d4
    move.l [FindServerFrame::ADDRESS,a6],-[a7]
    pea [FindServerFrame::REQUEST,a6]
    jsr [AskServer,pc]
    addq.l #8,a7
    LookAtTime:
    subq.l #4,a7
    Trap TickCount
    move.l [a7]+,d0
    sub.l d6,d0
    cmp.l [FindServerFrame::TICKS,a6],d0
    bcc Done
    moveq #0,d0
    move.w [a3],d0
    cmpi.l #NO_IMAGE,d0
    beq StillWaiting
    Done:
    moveq #0,d0
    move.w [a3],d0
    cmpi.l #NO_IMAGE,d0
    beq GiveBack

    ; Takes the address from the one that answered.
    move.l [StartTransfer::SERVER,a3],[FindServerFrame::SERVER,a6]
    GiveBack:
    move.l a4,d0
    beq Return
    move.l a4,-[a7]
    jsr [DisposePointer,pc]
    Return:
    move.l [FindServerFrame::SERVER,a6],d0
    movem.l [FindServerFrame::SAVED,a6],d4-d7/a3-a4
    unlk a6
    rts
.endproc

;; The frame of <TakeServerReply>.
.enum ReplyFrame
    ;; The arguments: the server's address, and the <StartTransfer>.
    SERVER = 8
    TRANSFER = 12
    ;; Where the register is kept.
    SAVED = -4
.endenum

;; The least of <StartTransfer::ANSWER_TICKS>.
LEAST_ANSWER_TICKS = 4

;; Takes the server that has answered, if it has what the computer wants and doesn't refuse it.
;; In: 4(a7) = the arguments, as <ReplyFrame> has them
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc TakeServerReply
    link a6,#0
    move.l a3,-[a7]
    movea.l [ReplyFrame::TRANSFER,a6],a3
    move.w [StartTransfer::REPLY + ServerReply::SYSTEM,a3],d0
    cmp.w [StartTransfer::SYSTEM,a3],d0
    bne Return
    tst.w [StartTransfer::REPLY + ServerReply::REFUSAL,a3]
    bne Return
    move.w [StartTransfer::REPLY + ServerReply::IMAGE,a3],[a3]
    move.l [ReplyFrame::SERVER,a6],[StartTransfer::SERVER,a3]
    subq.l #4,a7
    Trap TickCount
    move.l [a7]+,d0
    sub.l [StartTransfer::REPLY + ServerReply::TICKS,a3],d0
    lsl.l #2,d0
    move.w d0,[StartTransfer::ANSWER_TICKS,a3]
    moveq #LEAST_ANSWER_TICKS,d0
    cmp.w [StartTransfer::ANSWER_TICKS,a3],d0
    ble Keep
    moveq #LEAST_ANSWER_TICKS,d0
    bra Set
    Keep:
    move.w [StartTransfer::ANSWER_TICKS,a3],d0
    ext.l d0
    Set:
    move.w d0,[StartTransfer::ANSWER_TICKS,a3]
    Return:
    movea.l [ReplyFrame::SAVED,a6],a3
    unlk a6
    rts
.endproc

;; The frame of <NoteBlock>.
.enum NoteBlockFrame
    ;; The arguments: the <StartTransfer>, and a long, 0 for a new block.
    TRANSFER = 8
    KNOWN = 12
    ;; Where the registers are kept.
    SAVED = -8
.endenum

;; Notes the time when a block came, and counts a new one.
;; In: 4(a7) = the arguments, as <NoteBlockFrame> has them
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc NoteBlock
    link a6,#0
    movem.l d7/a3,-[a7]
    movea.l [NoteBlockFrame::TRANSFER,a6],a3
    subq.l #4,a7
    Trap TickCount
    move.l [a7]+,d7
    tst.l [NoteBlockFrame::KNOWN,a6]
    bne NoteTime
    tst.l [StartTransfer::REQUEST_TICKS,a3]
    beq NoRequest
    moveq #0,d0
    move.l d0,[StartTransfer::REQUEST_TICKS,a3]
    NoRequest:
    move.l d7,[StartTransfer::BLOCK_TICKS,a3]
    addq.w #1,[StartTransfer::RECEIVED,a3]
    NoteTime:
    move.l d7,[StartTransfer::PACKET_TICKS,a3]
    movem.l [NoteBlockFrame::SAVED,a6],d7/a3
    unlk a6
    rts
.endproc

;; Gets an <ImageRequest> for all of the program's blocks ready to send. It counts the bits by the last block's number,
;; and with 9 blocks or more sets the last byte twice, by the loop and after it. For 8 blocks or fewer it asks for none.
;; In: 4(a7) = the address of the <StartDatagram>, 8(a7) = that of the <StartTransfer>
;; Out: d0-d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc MakeImageRequest
    movem.l d5-d7/a3-a4,-[a7]
    movea.l [$1C,a7],a4
    movea.l [$18,a7],a3
    clr.w d5
    move.b #START_SOCKET,[MppParam::SOCKET,a3]
    clr.b [MppParam::CHECKSUM,a3]
    lea [StartDatagram::PARTS,a3],a0
    move.l a0,[MppParam::ADDRESS,a3]
    move.b #StartPacket::IMAGE_REQUEST,[StartDatagram::PACKET,a3]
    move.b #START_VERSION,[StartDatagram::PACKET + ImageRequest::VERSION,a3]
    move.w [a4],[StartDatagram::PACKET + ImageRequest::IMAGE,a3]
    clr.b [StartDatagram::PACKET + ImageRequest::UNUSED,a3]
    clr.b [StartDatagram::PACKET + ImageRequest::UNUSED + 1,a3]
    moveq #0,d0
    move.w [StartTransfer::LAST_BLOCK,a4],d0
    divs #8,d0
    move.w d0,d6
    moveq #0,d0
    move.w [StartTransfer::LAST_BLOCK,a4],d0
    move.l d0,d5
    lsr.l #3,d5
    beq HaveBytes
    addq.w #1,d6
    HaveBytes:
    clr.w d7
    bra LookAtByte
    NextByte:
    moveq #0,d0
    move.w d7,d0
    move.b #$FF,[StartDatagram::PACKET + ImageRequest::BLOCKS,a3,d0.l]
    addq.w #1,d7
    LookAtByte:
    cmp.w d7,d6
    bhi NextByte
    tst.w d5
    beq Return
    move.w d6,d0
    subq.w #1,d0
    moveq #0,d1
    move.w d0,d1
    move.b #$FF,[StartDatagram::PACKET + ImageRequest::BLOCKS,a3,d1.l]
    Return:
    movem.l [a7]+,d5-d7/a3-a4
    rts
.endproc

;; Turns the bits of the blocks that are there into those of the ones that are missing, or none of them for 8 blocks or
;; fewer.
;; In: 4(a7) = the address of the bits, 8(a7) = where to put the others, 12(a7) = the last block's number, the low word
;;   of a long
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc FindMissingBlocks
    movem.l d6-d7/a3-a4,-[a7]
    move.w [$1E,a7],d6
    movea.l [$18,a7],a4
    movea.l [$14,a7],a3
    ext.l d6
    move.l d6,d0
    divs #8,d0
    move.w d0,d7
    bra LookAtByte
    NextByte:
    move.b [a3]+,d0
    not.b d0
    move.b d0,[a4]+
    LookAtByte:
    move.w d7,d0
    subq.w #1,d7
    tst.w d0
    bne NextByte
    ext.l d6
    move.l d6,d0
    asr.l #3,d0
    beq Return
    move.b [a3],d0
    not.b d0
    move.b d0,[a4]
    Return:
    movem.l [a7]+,d6-d7/a3-a4
    rts
.endproc

;; Sends an <ImageRequest> to the server. It has no bits for 8 blocks or fewer.
;; In: 4(a7) = the arguments, as <AskFrame> has them
;; Out: d0 = the driver's result, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc AskForBlocks
    link a6,#AskFrame::HEADERS
    movem.l a3-a4,-[a7]
    movea.l [AskFrame::TRANSFER,a6],a4
    movea.l [AskFrame::DATAGRAM,a6],a3
    pea [StartDatagram::PARTS,a3]
    pea [AskFrame::HEADERS,a6]
    pea [StartDatagram::PACKET,a3]
    move.l [AskFrame::SERVER,a6],-[a7]
    moveq #START_DATAGRAM,d0
    move.w d0,-[a7]
    moveq #0,d1
    move.w [StartTransfer::LAST_BLOCK,a4],d1
    move.l d1,d0
    moveq #8,d1
    jsr [DivideLongs::Registers,pc]
    addq.l #ImageRequest::BLOCKS,d0
    moveq #0,d1
    move.w [StartTransfer::LAST_BLOCK,a4],d1
    lsr.l #3,d1
    beq NoMore
    moveq #1,d1
    bra HaveLength
    NoMore:
    moveq #0,d1
    HaveLength:
    add.l d0,d1
    move.w d1,-[a7]
    jsr [MakeDatagramParts,pc]
    subq.l #2,a7
    move.l a3,-[a7]
    moveq #0,d0
    move.b d0,-[a7]
    jsr [AppleTalkCalls::WriteDatagram,pc]
    move.w [a7]+,d0
    movem.l [AskFrame::SAVED,a6],a3-a4
    unlk a6
    rts
.endproc

;; How many bytes there are for the bits of the program's blocks.
IMAGE_BITS_BYTES = $0200

;; The frame of <GetServerProgram>.
.enum ProgramFrame
    TRANSFER = -$080C ;; <StartTransfer>
    ;; <StartTransfer::REPLY> in it, a <ServerReply>.
    ANSWER = TRANSFER + StartTransfer::REPLY
    ;; An error, a word.
    ERROR = -$0594
    ;; The socket that the computer listens at, a word, or 0.
    SOCKET = -$0592
    ;; The server's address, or -1.
    SERVER = -$0590
    ;; How to look for servers: the time between the looks, in units of 8 ticks, and how many looks: bytes.
    INTERVAL = -$058C
    LOOKS = -$058B
    ;; The <StartDatagram> with the <ImageRequest>.
    REQUEST = -$058A
    ;; The bits for the blocks that are there, <IMAGE_BITS_BYTES>.
    BITS = -$0344
    ;; What A5 was.
    GLOBALS = -$0144
    SCREEN = -$0140 ;; <StartScreen>
    ;; The arguments: how many ticks to wait at the most, the server's number, the low word of a long, the
    ;; <UserRequest>, <NetStartSettings::LOOKS>, the low byte of a long, and where to put the program's address, the
    ;; server's address and the <ServerReply>.
    MOST_TICKS = 8
    NUMBER = 14
    PACKET = 16
    SETTINGS_LOOKS = 23
    PROGRAM = 24
    SERVER_PLACE = 28
    REPLY = 32
    ;; Where the registers are kept.
    SAVED = -$0824
.endenum

;; How to look for servers if the settings don't say it: a look, and its time in units of 8 ticks.
USUAL_LOOKS = 1
USUAL_INTERVAL = 4

;; How many times <StartTransfer::PATIENCE> can pass with packets but no new block.
NEW_BLOCK_PATIENCE = 50

;; Finds a server, and gets its program into memory in the system's zone.
;;
;; It takes the argument of <SetStartTransfer> off the stack again, which that did itself, so that what it calls later
;; writes over the D4 that it kept. Without AppleTalk, or its socket, A5 stays the start's screen's.
;; In: 4(a7) = the arguments, as <ProgramFrame> has them
;; Out: d0 = 0, or an error, d1-d2, d4, a0-a1, a5 = changed
;; Keeps: d3, d5-d7, a2-a4, a6-a7
.proc GetServerProgram
    link a6,#ProgramFrame::TRANSFER
    movem.l d4-d7/a3-a4,-[a7]
    movea.l [ProgramFrame::PACKET,a6],a4
    move.l [ProgramFrame::MOST_TICKS,a6],d5
    lea [ProgramFrame::BITS,a6],a3
    clr.w [ProgramFrame::SOCKET,a6]
    moveq #0,d4
    pea [StartScreen::SIZE].w
    moveq #0,d0
    move.l d0,-[a7]
    pea [ProgramFrame::SCREEN,a6]
    jsr [FillBytes,pc]
    jsr [GetGlobals,pc]
    move.l d0,[ProgramFrame::GLOBALS,a6]
    pea [ProgramFrame::SCREEN,a6]
    jsr [OpenStartScreen,pc]
    move.w #NO_IMAGE,[ProgramFrame::TRANSFER,a6]
    move.w #1,[ProgramFrame::TRANSFER + StartTransfer::SYSTEM,a6]
    move.l a3,[ProgramFrame::TRANSFER + StartTransfer::BITS,a6]
    clr.w [ProgramFrame::TRANSFER + StartTransfer::LAST_BLOCK,a6]
    clr.w [ProgramFrame::TRANSFER + StartTransfer::RECEIVED,a6]
    moveq #0,d0
    move.l d0,[ProgramFrame::TRANSFER + StartTransfer::PROGRAM,a6]
    clr.w [ProgramFrame::TRANSFER + StartTransfer::BLOCK_BYTES,a6]
    move.l d0,[ProgramFrame::TRANSFER + StartTransfer::PACKET_TICKS,a6]
    move.l d0,[ProgramFrame::TRANSFER + StartTransfer::BLOCK_TICKS,a6]
    move.l d5,d1
    asr.l #3,d1
    move.l d1,[ProgramFrame::TRANSFER + StartTransfer::PATIENCE,a6]
    move.w #LEAST_ANSWER_TICKS,[ProgramFrame::TRANSFER + StartTransfer::ANSWER_TICKS,a6]
    move.w #1,[ProgramFrame::TRANSFER + StartTransfer::FACTOR,a6]
    move.l d0,[ProgramFrame::TRANSFER + StartTransfer::REQUEST_TICKS,a6]
    moveq #-1,d1
    move.l d1,[ProgramFrame::TRANSFER + StartTransfer::SERVER,a6]
    pea [ProgramFrame::TRANSFER,a6]
    jsr [SetStartTransfer,pc]
    subq.l #2,a7
    jsr [OpenAppleTalk,pc]
    move.w [a7]+,[ProgramFrame::ERROR,a6]
    lea [$14,a7],a7
    beq HaveAppleTalk
    move.w [ProgramFrame::ERROR,a6],d0
    ext.l d0
    bra.w Return

    ; <NetStartSettings::LOOKS> has the number of looks in its high half, and in its low one the time between them, in
    ; units of 32 ticks.
    HaveAppleTalk:
    tst.b [ProgramFrame::SETTINGS_LOOKS,a6]
    beq UsualLooks
    moveq #$0F,d0
    and.b [ProgramFrame::SETTINGS_LOOKS,a6],d0
    moveq #0,d1
    move.b d0,d1
    asl.w #2,d1
    move.b d1,[ProgramFrame::INTERVAL,a6]
    move.w #$F0,d0
    and.b [ProgramFrame::SETTINGS_LOOKS,a6],d0
    moveq #0,d1
    move.b d0,d1
    lsr.l #4,d1
    move.b d1,[ProgramFrame::LOOKS,a6]
    bra Listen
    UsualLooks:
    move.b #USUAL_INTERVAL,[ProgramFrame::INTERVAL,a6]
    move.b #USUAL_LOOKS,[ProgramFrame::LOOKS,a6]

    ; Listens at the socket.
    Listen:
    move.w #START_SOCKET,[ProgramFrame::SOCKET,a6]
    subq.l #2,a7
    pea [ProgramFrame::SOCKET,a6]
    pea [TakeStartPacket,pc]
    jsr [OpenDatagramSocket,pc]
    move.w [a7]+,[ProgramFrame::ERROR,a6]
    beq Ask
    move.w [ProgramFrame::ERROR,a6],d0
    ext.l d0
    bra.w Return

    ; Looks for a server.
    Ask:
    move.b #StartPacket::USER_REQUEST,[a4]
    move.b #START_VERSION,[UserRequest::VERSION,a4]
    moveq #0,d0
    move.l d0,[UserRequest::TICKS,a4]
    move.w #NO_IMAGE,[ProgramFrame::SERVER,a6]
    move.b #$FF,[ProgramFrame::SERVER + 2,a6]
    move.b #$FF,[ProgramFrame::SERVER + 3,a6]
    pea [ProgramFrame::TRANSFER,a6]
    move.l a4,-[a7]
    moveq #0,d1
    move.w [ProgramFrame::NUMBER,a6],d1
    move.l d1,-[a7]
    pea [ServerType,pc]
    moveq #0,d1
    move.b [ProgramFrame::LOOKS,a6],d1
    move.l d1,-[a7]
    moveq #0,d1
    move.b [ProgramFrame::INTERVAL,a6],d1
    move.l d1,-[a7]
    jsr [FindServer,pc]
    move.l d0,[ProgramFrame::SERVER,a6]
    moveq #0,d0
    move.w [ProgramFrame::TRANSFER,a6],d0
    cmpi.l #NO_IMAGE,d0
    lea [$18,a7],a7
    beq.w NoAnswer
    moveq #-1,d0
    cmp.l [ProgramFrame::SERVER,a6],d0
    beq.w NoAnswer

    ; There is one. Its program may have not quite <IMAGE_BITS_BYTES> times 8 blocks, and take a quarter of the memory
    ; below the screen.
    move.w [ProgramFrame::ANSWER + ServerReply::BLOCK_BYTES,a6],[ProgramFrame::TRANSFER + StartTransfer::BLOCK_BYTES,a6]
    move.l [ProgramFrame::ANSWER + ServerReply::BLOCKS,a6],d0
    subq.l #1,d0
    move.w d0,[ProgramFrame::TRANSFER + StartTransfer::LAST_BLOCK,a6]
    moveq #0,d0
    move.w [ProgramFrame::TRANSFER + StartTransfer::LAST_BLOCK,a6],d0
    moveq #8,d1
    jsr [DivideLongs::Registers,pc]
    cmpi.l #IMAGE_BITS_BYTES - 1,d0
    bge TooLarge
    move.w [ProgramFrame::TRANSFER + StartTransfer::BLOCK_BYTES,a6],d0
    mulu [ProgramFrame::TRANSFER + StartTransfer::LAST_BLOCK,a6],d0
    move.l d0,-[a7]
    move.l [BufPtr].w,d0
    moveq #4,d1
    jsr [DivideLongs::Registers,pc]
    move.l d0,d1
    move.l [a7]+,d0
    cmp.l d0,d1
    bcc GetMemory
    TooLarge:
    moveq #ERROR_START_MEMORY,d4
    bra.w End
    GetMemory:
    subq.l #4,a7
    moveq #0,d0
    move.w [ProgramFrame::ANSWER + ServerReply::BLOCK_BYTES,a6],d0
    move.l d0,d1
    move.l [ProgramFrame::ANSWER + ServerReply::BLOCKS,a6],d0
    jsr [MultiplyStackLongs::Registers,pc]
    move.l d0,-[a7]
    jsr [NewSystemPointer,pc]
    move.l [a7]+,[ProgramFrame::TRANSFER + StartTransfer::PROGRAM,a6]
    bne HaveMemory
    moveq #ERROR_START_MEMORY,d4
    bra.w End
    HaveMemory:
    pea [ProgramFrame::TRANSFER,a6]
    pea [ProgramFrame::REQUEST,a6]
    jsr [MakeImageRequest,pc]
    clr.w d6
    addq.l #8,a7
    bra LookAtBits
    NextBits:
    clr.b [0,a3,d6.w]
    addq.w #1,d6
    LookAtBits:
    ext.l d6
    moveq #0,d0
    move.w [ProgramFrame::TRANSFER + StartTransfer::LAST_BLOCK,a6],d0
    moveq #8,d1
    jsr [DivideLongs::Registers,pc]
    addq.l #1,d0
    cmp.l d6,d0
    bgt NextBits
    bra.w LookAtBlocks

    ; Shows how far it is, in thirds of the program.
    Wait:
    subq.l #4,a7
    Trap TickCount
    move.l [a7]+,d7
    moveq #0,d0
    move.w [ProgramFrame::TRANSFER + StartTransfer::RECEIVED,a6],d0
    move.l d0,d1
    add.l d0,d0
    add.l d1,d0
    moveq #0,d1
    move.w [ProgramFrame::TRANSFER + StartTransfer::LAST_BLOCK,a6],d1
    jsr [DivideLongs::Registers,pc]
    move.w [ProgramFrame::SCREEN + StartScreen::STAGE,a6],d1
    ext.l d1
    cmp.l d0,d1
    bgt LookAtTime
    pea [ProgramFrame::SCREEN,a6]
    jsr [ShowStartProgress,pc]
    addq.l #4,a7

    ; Asks for the missing blocks when no packet came for <StartTransfer::PATIENCE>, or no new block for 50 times that.
    LookAtTime:
    move.l d7,d0
    sub.l [ProgramFrame::TRANSFER + StartTransfer::PACKET_TICKS,a6],d0
    cmp.l [ProgramFrame::TRANSFER + StartTransfer::PATIENCE,a6],d0
    bgt AskAgain
    move.l d7,d0
    sub.l [ProgramFrame::TRANSFER + StartTransfer::BLOCK_TICKS,a6],d0
    move.l [ProgramFrame::TRANSFER + StartTransfer::PATIENCE,a6],d2
    move.l d2,d1
    mulu #NEW_BLOCK_PATIENCE,d2
    swap d1
    mulu #NEW_BLOCK_PATIENCE,d1
    swap d1
    clr.w d1
    add.l d1,d2
    cmp.l d0,d2
    bge LookAtBlocks

    ; After another request without a new block, waits longer: <StartTransfer::ANSWER_TICKS> times a factor that
    ; doubles, 2 the first time.
    AskAgain:
    tst.l [ProgramFrame::TRANSFER + StartTransfer::REQUEST_TICKS,a6]
    beq SendRequest
    move.w [ProgramFrame::TRANSFER + StartTransfer::FACTOR,a6],d0
    add.w d0,[ProgramFrame::TRANSFER + StartTransfer::FACTOR,a6]
    move.w [ProgramFrame::TRANSFER + StartTransfer::ANSWER_TICKS,a6],d0
    muls [ProgramFrame::TRANSFER + StartTransfer::FACTOR,a6],d0
    move.l d0,[ProgramFrame::TRANSFER + StartTransfer::PATIENCE,a6]
    SendRequest:
    moveq #0,d0
    move.w [ProgramFrame::TRANSFER + StartTransfer::LAST_BLOCK,a6],d0
    move.l d0,-[a7]
    pea [ProgramFrame::REQUEST + StartDatagram::PACKET + ImageRequest::BLOCKS,a6]
    move.l a3,-[a7]
    jsr [FindMissingBlocks,pc]
    move.l d7,[ProgramFrame::TRANSFER + StartTransfer::REQUEST_TICKS,a6]
    move.l d7,[ProgramFrame::TRANSFER + StartTransfer::BLOCK_TICKS,a6]
    move.l d7,[ProgramFrame::TRANSFER + StartTransfer::PACKET_TICKS,a6]
    pea [ProgramFrame::TRANSFER,a6]
    move.l [ProgramFrame::SERVER,a6],-[a7]
    pea [ProgramFrame::REQUEST,a6]
    jsr [AskForBlocks,pc]
    lea [$18,a7],a7
    LookAtBlocks:
    move.w [ProgramFrame::TRANSFER + StartTransfer::RECEIVED,a6],d0
    cmp.w [ProgramFrame::TRANSFER + StartTransfer::LAST_BLOCK,a6],d0
    bhi End
    cmp.l [ProgramFrame::TRANSFER + StartTransfer::PATIENCE,a6],d5
    bgt.w Wait
    bra End
    NoAnswer:
    moveq #ERROR_NO_SERVER_ANSWER,d4
    End:
    pea [ProgramFrame::SCREEN,a6]
    jsr [CloseStartScreen,pc]
    move.l [ProgramFrame::GLOBALS,a6],-[a7]
    jsr [SetGlobals,pc]
    tst.w [ProgramFrame::SOCKET,a6]
    addq.l #8,a7
    beq SocketClosed
    subq.l #2,a7
    move.w [ProgramFrame::SOCKET,a6],-[a7]
    jsr [CloseDatagramSocket,pc]
    move.w [a7]+,[ProgramFrame::ERROR,a6]
    SocketClosed:
    tst.l [ProgramFrame::TRANSFER + StartTransfer::PROGRAM,a6]
    beq GiveProgram
    tst.l d4
    beq GiveProgram
    move.l [ProgramFrame::TRANSFER + StartTransfer::PROGRAM,a6],-[a7]
    jsr [DisposePointer,pc]
    bra LookAtError
    GiveProgram:
    movea.l [ProgramFrame::PROGRAM,a6],a0
    move.l [ProgramFrame::TRANSFER + StartTransfer::PROGRAM,a6],[a0]
    LookAtError:
    tst.l d4
    beq CheckBlocks
    move.l d4,d0
    bra Return
    CheckBlocks:
    move.w [ProgramFrame::TRANSFER + StartTransfer::RECEIVED,a6],d0
    cmp.w [ProgramFrame::TRANSFER + StartTransfer::LAST_BLOCK,a6],d0
    bhi CheckServer
    moveq #ERROR_BLOCKS_MISSING,d0
    bra Return
    CheckServer:
    moveq #-1,d0
    cmp.l [ProgramFrame::SERVER,a6],d0
    bne HaveAll
    moveq #ERROR_NO_SERVER_ANSWER,d0
    bra Return
    HaveAll:
    movea.l [ProgramFrame::SERVER_PLACE,a6],a0
    move.l [ProgramFrame::SERVER,a6],[a0]
    pea [ProgramFrame::ANSWER,a6]
    move.l [ProgramFrame::REPLY,a6],-[a7]
    pea [ServerReply::SIZE].w
    jsr [MoveBytes,pc]
    move.l d4,d0
    Return:
    movem.l [ProgramFrame::SAVED,a6],d4-d7/a3-a4
    unlk a6
    rts

    ;; The type of the servers' names.
    ServerType:
    .byte 10, "BootServer", 0
.endproc

;; Tells <TakeStartPacket> where the <StartTransfer> is.
;; In: 4(a7) = its address
;; Out: a7 = without it, a0 = changed
;; Keeps: d0-d7, a1-a6
.proc SetStartTransfer
    movea.l [a7]+,a0
    move.l [a7]+,[StartTransferInUse].w
    jmp [a0]
.endproc

;; The routine for the datagrams at the computer's socket. AppleTalk calls it in an interrupt, when it has only read the
;; datagram's headers.
;; In: a0-a1 = the SCC, a2 = <MppVariable>, a3 = after the headers, a4 = <ReadBytes>, d1 = how many bytes are left to
;;   read, a word
;; Out: d0, d2-d3, a3, a5 = changed, and what the rest of the packet's reading changes
;; Keeps: d4-d7
.proc TakeStartPacket
    movem.l d4-d7,-[a7]
    cmpi.b #START_DATAGRAM,[DatagramHeader::TYPE - DatagramHeader::SIZE,a3]
    bne Ignore
    cmpi.w #ImageBlock::DATA,d1
    bmi Ignore
    movea.l [StartTransferInUse].w,a5

    ; Puts the sender's address together. Only a long header has all of it.
    cmpi.b #LinkType::SHORT_DATAGRAM,[MppVariable::TYPE,a2]
    bne LongHeader
    move.b [MppVariable::FROM,a2],d2
    swap d2
    move.w [MppVariable::NETWORK,a2],d2
    bra HaveNode
    LongHeader:
    move.b [DatagramHeader::FROM_NODE - DatagramHeader::SIZE,a3],d2
    swap d2
    move.w [DatagramHeader::FROM_NETWORK - DatagramHeader::SIZE,a3],d2
    HaveNode:
    swap d2
    lsl.w #8,d2
    move.b [DatagramHeader::FROM_SOCKET - DatagramHeader::SIZE,a3],d2

    ; Reads the first bytes, up to where a block starts.
    moveq #ImageBlock::DATA,d3
    suba.l d3,a7
    movea.l a7,a3
    jsr [a4]
    move.w [a7]+,d0
    move.l [a7]+,d5
    swap d5
    tst.w d3
    bne.w Return
    move.b d0,d3
    cmpi.b #START_VERSION,d3
    bgt Ignore
    lsr.w #8,d0
    cmpi.b #StartPacket::IMAGE_BLOCK,d0
    bne NotBlock

    ; A block of the program: it has to be from the server, and of the right program.
    cmp.l [StartTransfer::SERVER,a5],d2
    bne Ignore
    cmp.w [a5],d5
    bne Ignore
    swap d5
    cmp.w [StartTransfer::LAST_BLOCK,a5],d5
    bgt Ignore
    movea.l [StartTransfer::BITS,a5],a3
    move.l a3,d6
    move.w d5,d0
    bsr.w HasBlock
    beq NewBlock

    ; It is there already. What is left is read with D1 and A1, which <NoteBlock> doesn't keep.
    moveq #-1,d0
    move.l a5,d7
    jsr [NoteBlockFromInterrupt,pc]
    Ignore:
    movem.l [a7]+,d4-d7
    moveq #0,d3
    jmp [REST_OF_PACKET,a4]
    NewBlock:
    move.l [StartTransfer::PROGRAM,a5],d0
    beq Ignore
    movea.l d0,a3
    move.w d5,d0
    bsr.w FindBlock
    move.w [StartTransfer::BLOCK_BYTES,a5],d3
    move.l a5,d7
    jsr [REST_OF_PACKET,a4]
    bne Return
    tst.w d3
    bgt Return
    movea.l d6,a0
    move.w d5,d0
    jsr [MarkBlock,pc]
    moveq #0,d0
    jsr [NoteBlockFromInterrupt,pc]
    bra Return
    NotBlock:
    cmpi.b #StartPacket::UNUSED,d0
    beq Return
    cmpi.w #NO_IMAGE,[a5]
    bne Ignore
    cmpi.b #StartPacket::SERVER_REPLY,d0
    bne Ignore

    ; A server's answer: puts back the first bytes, and reads the rest.
    lea [StartTransfer::REPLY,a5],a3
    move.b d0,[a3]+
    move.b d3,[a3]+
    swap d5
    move.l d5,[a3]+
    move.l #ServerReply::SIZE,d3
    move.l a5,d7
    jsr [REST_OF_PACKET,a4]
    bne Return
    move.l d7,-[a7]
    move.l d2,-[a7]
    jsr [TakeServerReply,pc]
    lea [8,a7],a7
    Return:
    movem.l [a7]+,d4-d7
    rts
.endproc

;; Calls <NoteBlock>.
;; In: d0 = 0 for a new block, a long, d7 = the <StartTransfer>
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc NoteBlockFromInterrupt
    move.l d0,-[a7]
    move.l d7,-[a7]
    jsr [NoteBlock,pc]
    lea [8,a7],a7
    rts
.endproc

;; Looks up a block's bit.
;; In: d0 = the block's number, a word, a3 = the bits
;; Out: zero = clear if the block is there, d0 = changed
;; Keeps: d1-d7, a0-a7
.proc HasBlock
    movem.l d1,-[a7]
    move.w d0,d1
    lsr.w #3,d0
    btst d1,[0,a3,d0.w]
    movem.l [a7]+,d1
    rts
.endproc

;; Sets a block's bit.
;; In: d0 = the block's number, a word, a0 = the bits
;; Out: d0, d1 = changed
;; Keeps: d2-d7, a0-a7
.proc MarkBlock
    move.w d0,d1
    lsr.w #3,d0
    bset d1,[0,a0,d0.w]
    rts
.endproc

;; Finds a block's place.
;; In: d0 = the block's number, a word, a3 = the program, a5 = the <StartTransfer>
;; Out: a3 = where the block goes
;; Keeps: d0-d7, a0-a2, a4-a7
.proc FindBlock
    move.l d0,-[a7]
    mulu [StartTransfer::BLOCK_BYTES,a5],d0
    adda.l d0,a3
    move.l [a7]+,d0
    rts
.endproc
