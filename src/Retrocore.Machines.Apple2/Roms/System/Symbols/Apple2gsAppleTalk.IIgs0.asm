; rom: $1C00-$3DFF sha256=f8e0b50739fea1c9c4d04a50ea277849704f7d34354bc91cf69304116d465601
; bank: $FF
; a16: $1C73-$1C75
; a16: $1C99-$1DCA
; a16: $1E39-$1F51
; a16: $1FBD-$1FCC
; a16: $2009-$202B
; a16: $206A-$2077
; a16: $20D9-$20DB
; a16: $2139-$213E
; a16: $216B-$225E
; a16: $2296-$2298
; a16: $22BE-$22C0
; a16: $2391-$2486
; a16: $24E4-$253D
; a16: $256F-$26DE
; a16: $26FA-$26FC
; a16: $2723-$273F
; a16: $275E-$2808
; a16: $2833-$28D7
; a16: $28F9-$2907
; a16: $2A26-$2A8B
; a16: $2B05-$2B10
; a16: $2B4A-$2B4C
; a16: $2C3F-$2D53
; a16: $2E2F-$2E41
; a16: $2F60-$2F87
; a16: $30C2-$30C4
; a16: $310E-$3122
; a16: $31A0-$31A2
; a16: $32D5-$32D7
; a16: $3350-$33BE
; a16: $33FA-$359B
; a16: $35E1-$3740
; a16: $3760-$37E6
; a16: $3807-$3809
; a16: $386A-$3881
; a16: $38FE-$3972
; a16: $39AE-$39B0
; a16: $39DA-$3A65
; a16: $3A95-$3B4D
; a16: $3B7B-$3BFB
; a16: $3C6A-$3CBF
; a16: $3CE2-$3D0D
; a16: $3D5E-$3DA8
; i16: $1C96-$1CCA
; i16: $1D05-$1DBA
; i16: $1FC4-$1FC9
; i16: $1FF0-$2033
; i16: $2072-$2074
; i16: $2091-$2093
; i16: $20DE-$20E0
; i16: $2130-$2132
; i16: $2183-$21C9
; i16: $21E6-$222C
; i16: $2250-$2252
; i16: $2290-$2292
; i16: $22E9-$22F4
; i16: $2378-$2382
; i16: $239C-$239E
; i16: $23BA-$23C8
; i16: $23E6-$23E8
; i16: $2412-$243F
; i16: $2474-$2491
; i16: $24FE-$252B
; i16: $2572-$25C8
; i16: $25EC-$273C
; i16: $2764-$27F7
; i16: $28AA-$28CE
; i16: $2914-$2919
; i16: $2A31-$2B02
; i16: $2B28-$3451
; i16: $357D-$3591
; i16: $35BF-$35C6
; i16: $35EF-$367A
; i16: $36AA-$36C7
; i16: $3717-$37A9
; i16: $37E7-$380C
; i16: $3872-$3890
; i16: $3936-$396F
; i16: $39AB-$39AD
; i16: $3A12-$3A14
; i16: $3B8E-$3BFE
; i16: $3C95-$3CA7
; i16: $3CEE-$3CF3
; i16: $3D58-$3D5D
; i16: $3D9C-$3DCA
; data: $1C0A-$1C71
; data: $1DD5-$1DF4
; data: $2963-$2A24
; data: $2BE7-$2C04
; data: $3DCF-$3DFF
;; The names of the Apple IIgs's AppleTalk, ROM 00, $1C00-$3DFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; Inherit: <Apple2gsSerial:SCC_INTERRUPTS>
SCC_INTERRUPTS = 1

;; Inherit: <Apple2gsSerial:SCC_RECEIVED>
SCC_RECEIVED = 1

;; The socket for names, and the kind of its datagrams.
SOCKET_NAMES = 2

;; Inherit: <Apple2gsFunctions:SCC_INTERRUPT_PENDING>
SCC_INTERRUPT_PENDING = 3

;; Inherit: <Apple2gsSerial:SCC_RECEIVE>
SCC_RECEIVE = 3

;; Inherit: <Apple2gsSerial:SCC_CAN_SEND>
SCC_CAN_SEND = 4

;; Inherit: <Apple2gsSerial:SCC_TRANSMIT>
SCC_TRANSMIT = 5

;; Register 6, written: the address of the packets that the chip takes, besides those for $FF.
SCC_ADDRESS = 6

;; The most responses.
RESPONSES = 8

;; Inherit: <Apple2gsSerial:SCC_MASTER>
SCC_MASTER = 9

;; Inherit: <Apple2gsSerial:SCC_MASTER_ON>
SCC_MASTER_ON = 10

;; The bit for a transaction that is to happen exactly once.
EXACTLY_ONCE = 32

;; How often a packet is tried after collisions, and after a line in use.
LINK_TRIES = 32

;; Inherit: <Apple2gsSerial:SCC_UNDERRUN>
SCC_UNDERRUN = 64

;; Inherit: <Apple2gsFunctions:MVN_OPCODE>
MVN_OPCODE = 84

;; Inherit: <Apple2gsFunctions:JML_OPCODE>
JML_OPCODE = 92

;; Inherit: <Apple2gsFunctions:RTL_OPCODE>
RTL_OPCODE = 107

;; The high bit of a normal character on the screen.
ASCII_HIGH_BIT = 128

;; The bit for a field of <TransactionHeader>.
FIELD_IN_HEADER = 128

;; The first of the sockets that <OpenSocket> chooses itself. The search starts after the last one.
FIRST_ANY_SOCKET = 128

;; The first of the numbers for servers.
FIRST_SERVER_NODE = 128

;; Inherit: <Apple2gsMonitor:SPEED_FAST>
SPEED_FAST = 128

;; Asks whether a node has a number.
LINK_ENQUIRY = 129

;; What a call returns in A when the result in its list is an error.
NETWORK_ERROR = 136

;; The bits of the first byte for the kind.
TRANSACTION_KIND = 192

;; The kind for every packet that has no other routine.
ANY_PROTOCOL = 255

;; The end of a table.
FIELDS_END = 255

;; The tries of a request that does not give up.
FOREVER = 255

;; What <SendTransactionPacket> gets for a request.
SEND_REQUEST_BUFFER = 255

;; The quarter-seconds after which a bridge is forgotten: 90 seconds and one more.
BRIDGE_TICKS = 361

;; The number is not a socket's that a program can choose, or a socket's at all.
ERROR_BAD_SOCKET = 772

;; The socket is not one for transactions.
ERROR_BAD_TRANSACTION_SOCKET = 1282

;; The request was cancelled.
ERROR_REQUEST_CANCELLED = 1287

;; The socket was closed.
ERROR_SOCKET_CLOSED = 1289

;; No socket could be opened.
ERROR_NO_TRANSACTION_SOCKET = 1292

;; Inherit: <Apple2gsSound:TOOL_SET_VECTOR>
TOOL_SET_VECTOR = 4099

;; The bit that drops the packet, in a count for <ReadPacketBuffer::ReadPacketBytes>.
READ_AND_DROP = 32768

;; The bit of a socket's entry in <SocketRoutines> for an open one.
SOCKET_IS_OPEN = 32768

;; The end of a list of buffers.
BUFFERS_END = 65535

;; The memory for the packets that wait.
PACKET_MEMORY = 14809216

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16711680

;; The offset of the address of the next packet, or 0 for the end.
PacketNext = $00

;; The offset of the link to the next one, 4 bytes.
TransactionLink = $00

;; A list's offset of the call's number.
ListCall = $01

;; The high byte of the slot's page, for <StartNextSlot>.
StartSlot = $01

;; A response's buffer: the offset of its address, after its length.
BufferAddress = $02

;; <PacketHeader>'s offset of the link's kind, after the two nodes.
HeaderLinkKind = $02

;; The offset of the result, a word: 0, an error, or a value with $FF in the low byte while the call is busy.
ListResult = $02

;; The offset of the length of the data.
PacketLength = $02

;; The offset of the length, the high byte first.
HeaderLength = $03

;; <SendDatagram>: the offset of a byte that is not 0 for a checksum.
DatagramWantsSum = $04

;; GetGlobal: the offset of where to put the headers, 4 bytes.
HeadersAddress = $04

;; The offset of the address that a routine ends at, 4 bytes. After it come the network's number, the bridge's node, the
;; machine's kind and the firmware's version, and in ROM 03 this node's number.
InfoReturn = $04

;; LAPWrite: the offset of the node.
LinkNode = $04

;; The offset of the address of the routine to run at the end, 4 bytes, or 0.
ListCompletion = $04

;; The offset of the network.
OwnNameNetwork = $04

;; The offset of the checksum of the data.
PacketSum = $04

;; AttachProt and RemoveProt: the offset of the kind of packet.
ProtocolKind = $04

;; ReadBuffer: the offset of the count of bytes to read.
ReadLength = $04

;; <RemoveName>: the offset of the name's address, 4 bytes.
RemoveAddress = $04

;; <OpenSocket> and <CloseSocket>: the offset of the socket.
SocketNumber = $04

;; The offset of a byte whose top bit asks for a node's number.
StartNew = $04

;; The offset of the address of its <SendResponse> list, 4 bytes, or 0. The socket and the rest follow, as in a list.
TransactionList = $04

;; The offset of the network, the high byte first.
DatagramNetwork = $05

;; The offset of the checksum, the high byte first.
HeaderSum = $05

;; The offset of the kind of packet.
LinkKind = $05

;; The offset of the routine's address, 4 bytes.
ProtocolRoutine = $05

;; The offset of the routine's address, 4 bytes.
SocketRoutine = $05

;; The offset of the four bytes that go with the response.
BufferUserBytes = $06

;; The offset of the address of the list of buffers: for each a length and an address, 4 bytes, and then <BUFFERS_END>.
LinkBuffers = $06

;; The offset of the node.
OwnNameNode = $06

;; The offset of the link's header, 3 bytes: the node that the packet is for, the one that sends it, and the kind. The
;; data follows.
PacketLinkHeader = $06

;; The offset of where to put them, 4 bytes.
ReadBufferAddress = $06

;; The offset of the node.
DatagramNode = $07

;; The offset of the network that it is for.
HeaderToNetwork = $07

;; The offset of the socket, and of the number after it.
OwnNameSocket = $07

;; The offset of the node's socket.
DatagramToSocket = $08

;; The offset of the packet's length, a word.
HeadersLength = $08

;; <RegisterName> and the lookups: the offset of the name's address, 4 bytes.
NameAddress = $08

;; The offset of the own socket.
RequestSocket = $08

;; The offset of <TickCount> at the start, a word, and then at the end.
TimerStart = $08

;; The offset of the socket that sends.
DatagramFromSocket = $09

;; The offset of the network that sends it.
HeaderFromNetwork = $09

;; The offset of the name in <RegisterName>'s name, whose first bytes are for the entry.
NameEntityName = $09

;; The offset of the name: three strings, each with its length first.
OwnNameText = $09

;; The offset of the other end's network, node and socket, 4 bytes.
RequestNetwork = $09

;; The offset of the number to try first, and then of the node's number.
StartNode = $09

;; The offset of the count of bytes that came.
BufferCount = $0A

;; The offset of the kind of datagram.
DatagramKind = $0A

;; The offset of a byte that is not 0 to drop the rest of the packet.
ReadDrop = $0A

;; The offset of the quarter-seconds that are left, a word.
TimerTicks = $0A

;; The offset of the address of the list of buffers, whose first six bytes are for the header.
DatagramBuffers = $0B

;; The offset of the node that it is for.
HeaderToNode = $0B

;; The offset of the count that was read, a word.
ReadCount = $0B

;; The offset of the node that sends it.
HeaderFromNode = $0C

;; The offset of the quarter-seconds between two tries.
LookupInterval = $0C

;; The offset of the link to the next timer, 4 bytes.
TimerLink = $0C

;; The offset of the socket that it is for, and of the one that sends it after it.
HeaderToSocket = $0D

;; The offset of how often to try again.
LookupRetries = $0D

;; The offset of the transaction's number, the high byte first.
RequestNumber = $0D

;; The offset of a copy of <LookupInterval>, which nothing reads.
LookupTicks = $0E

;; The offset of the kind of datagram.
HeaderKind = $0F

;; The offset of the tries that are left.
LookupRetriesLeft = $0F

;; SendATPReq and GetATPReq: the offset of the length of the request's data, and of its address after it.
RequestBufferLength = $0F

;; SendATPResp: the offset of the count of responses in the list.
ResponseCount = $0F

;; The offset of the quarter-seconds until it is forgotten.
TransactionTicks = $0F

;; ConfirmName: the offset of the network.
ConfirmNetwork = $10

;; LookupName: the offset of the buffer's length, a word.
LookupBufferLength = $10

;; <RegisterName>: the offset of the socket.
NameOwnSocket = $10

;; The offset of the count of responses in all.
ResponseTotal = $10

;; The offset of a byte that is not 0 to leave out the look for the name.
NameNoCheck = $11

;; The offset of the address of their buffers, 4 bytes.
ResponseBuffers = $11

;; The offset of the node. The byte after it has the socket.
ConfirmNode = $12

;; The offset of the buffer's address, 4 bytes.
LookupBuffer = $12

;; The offset of the socket that has the name.
ConfirmSocket = $14

;; The offset of the four bytes that go with it.
RequestUserBytes = $15

;; The offset of the flags.
ResponseFlags = $15

;; The offset of a bit for each response that the other end wants.
ResponseWanted = $16

;; The offset of the count of names that came. The byte before it has the most to take.
LookupFound = $17

;; The offset of the address of a routine to run when some of the responses have arrived, 4 bytes. The guide says that
;; it has to be 0.
ResponseRoutine = $17

;; SendATPReq: the offset of the count of responses that are wanted.
RequestBufferCount = $19

;; The offset of the address of the responses' buffers, 4 bytes.
RequestBuffers = $1A

;; GetATPReq: the offset of the request's <TRANSACTION_KIND> and flags.
ListenFlags = $1B

;; The offset of a bit for each response that has arrived since the last time.
ResponseArrived = $1B

;; The offset of the bits of the responses that it wants.
ListenWanted = $1C

;; The offset of the link to the next listener, 4 bytes.
ListenLink = $1D

;; The offset of the flags, with <EXACTLY_ONCE>.
RequestFlags = $1E

;; The offset of the quarter-seconds between two tries.
RequestInterval = $1F

;; The offset of how often to try again, or <FOREVER>.
RequestRetries = $20

;; The offset of a bit for each response that is still wanted.
RequestWanted = $21

;; The offset of the count of responses that came.
RequestReceived = $22

;; The offset of the link to the next request, 4 bytes.
RequestLink = $23

;; The offset of the quarter-seconds that are left.
RequestTicks = $27

;; The offset of the tries that are left.
RequestRetriesLeft = $28

;; The address of the call's list of parameters, 3 bytes.
CallList = $80

;; The sum of the packet's bytes, a word, while the link receives it.
DatagramSum = $80

;; For the protocols' routines: the address of the packet, from <PacketNext> on, or for a socket's routine the address
;; of <PacketHeader>.
PacketEntry = $80

;; A letter of a name as a capital.
FoldedLetter = $83

;; <ReadPacketBuffer>'s mvn and rtl.
CopyCode = $84

;; The same for a datagram.
DatagramBufferEntry = $84

;; The address of an entry of <OwnNames>, 3 bytes.
NameEntry = $84

;; Inherit: <Apple2gsSlots:NetworkRoutine>
NetworkRoutine = $84

;; The address of a name in the program's buffer, 3 bytes.
ResultPointer = $84

;; The address of the list for a datagram, 3 bytes.
DatagramList = $88

;; The address of a name or of a packet with names, 3 bytes.
NamePointer = $88

;; The address of the port's command and status register.
PortCommand = $88

;; The entry of the list before <ThisEntry>, 3 bytes.
PreviousEntry = $88

;; The address of bytes for the checksum, 3 bytes.
SumPointer = $88

;; The address of its data register.
PortData = $8A

;; The end of what is in <ReplyBuffers>.
ReplyOffset = $8B

;; Not 0 to put a checksum in the datagram.
WantsSum = $8B

;; The names in the buffer that are left to compare.
KeptNames = $8C

;; A string of the lookup, as an offset in its packet.
LookupOffset = $8C

;; The bytes of a name.
NameLength = $8C

;; The socket of a new name.
NameSocket = $8C

;; An address for the packet, 3 bytes: the end of the buffer that receives one, or the list of buffers to send.
PacketPointer = $8C

;; The checksum, a word.
SentSum = $8C

;; The entry of the list that <WalkList> has come to, 3 bytes.
ThisEntry = $8C

;; A string of an own name, as an offset in its entry.
EntryOffset = $8D

;; The number that tells its names apart, after the socket.
NameNumber = $8D

;; The address of the bytes to send, 3 bytes.
SendPointer = $8F

;; The one after it, 3 bytes.
NextEntry = $90

;; The offset of the next entry in the list of buffers.
BufferOffset = $92

;; The parts of <WatchLine>'s time that are left.
QuietParts = $92

;; The next byte to send.
ByteToSend = $94

;; One more address, 3 bytes: a table of fields, or a transaction.
OtherEntry = $94

;; The socket that <CloseResponder> closes.
ClosingSocket = $98

;; <FindEntry>'s return address.
WalkReturn = $9C

;; The address of the fields to look for, 3 bytes: a list, or the datagram's header.
FieldSource = $A0

;; The address of an entry of a list of buffers, 3 bytes.
BufferEntry = $A4

;; The second line of text page one.
TextLine = $0480

;; Where the server's blocks go, and start.
StartCode = $0800

;; A bit for each of the last 8 packets that had a collision.
CollisionHistory = $104E

;; A bit for each of the last 8 packets that found the line in use.
WaitHistory = $104F

;; The bits of a random number that a packet waits for.
WaitMask = $1050

;; Not 0 while the interrupt handler receives a packet with data, and after one that found no room.
ReceivingData = $1051

;; The number of this node, or 0.
NodeNumber = $1052

;; How many routines want the network's work held.
HeldWork = $1053

;; The error of the packet that was received last.
LineError = $1054

;; The quarter-seconds that <CountTicks> has not counted.
WaitingTicks = $1055

;; Not 0 while the newest packets are at the start of <PACKET_MEMORY>, below the older ones.
QueueWraps = $1056

;; Where the packet is read next, a word, or 0 for no packet.
ReadPlace = $1057

;; The address of the routine for <ANY_PROTOCOL>, or 0.
AnyRoutine = $1059

;; Its bank, a word.
AnyRoutineBank = $105B

;; The kinds of packets that have routines, a word for each with the kind in the low byte.
ProtocolKinds = $105D

;; The addresses of the routines.
ProtocolRoutines = $106D

;; Their banks, a word for each.
ProtocolBanks = $107D

;; The address of the count that shows a change on the line: <MouseDeltaY> or the byte before it.
LineWatch = $108D

;; The random number, a word.
RandomNumber = $108F

;; Not 0 when another node was seen with the number that this one tries.
NodeSeen = $1091

;; Not 0 when the other node said that it can receive.
ClearToSend = $1092

;; Not 0 for a packet that is worth keeping.
PacketStored = $1093

;; The packet to send: the node that it is for.
PacketTo = $1094

;; This node.
PacketFrom = $1095

;; The kind.
PacketKind = $1096

;; <WaitMask> for this packet.
PacketWaitMask = $1097

;; The collisions that it may still have.
CollisionsLeft = $1098

;; How often it may still find the line in use.
WaitsLeft = $1099

;; The address of its list of buffers, 3 bytes.
SendBuffers = $109C

;; The address of the port's command register.
PortRegister = $10A0

;; The checksum of the packet that was received.
ReceivedSum = $10A2

;; The offset of a free place in <ProtocolKinds>.
FreeProtocol = $10A4

;; The link's header of the packet that was received.
ReceivedHeader = $10A6

;; The address of the first packet in the queue.
FirstPacket = $10A9

;; The bytes of the packet that are left to read.
BytesLeft = $10AB

;; The address of the next packet to receive.
NewPacket = $10AD

;; The bytes of data that it has room for, less than 0, or 0 when there is no room.
BufferRoom = $10AF

;; The address of its end less $10000, 3 bytes: the offset from it goes up from <BufferRoom> to 0.
BufferEnd = $10B1

;; Inherit: <Apple2gsMonitor:SpeedRegister>
SpeedRegister = $C036

;; Inherit: <Apple2gsSelfTest:SccCommandB>
SccCommandB = $C038

;; Inherit: <Apple2gsFunctions:SccCommandA>
SccCommandA = $C039

;; Inherit: <Apple2gsMonitor:MegaInterruptEnable>
MegaInterruptEnable = $C041

;; The Mega II's count of the changes of one mouse input; the byte before it has the other's. The link reads it to see
;; whether something moves on the network's line: it takes a second read of 0 as quiet, so a read clears the count.
MouseDeltaY = $C045

;; Inherit: <Apple2gsFunctions:MegaInterruptsOff>
MegaInterruptsOff = $C047

;; Inherit: <Apple2gsMonitor:StateRegister>
StateRegister = $C068

;; Reads the ROM from $D000, and writes the language card's RAM after two reads.
RomReadRamWrite = $C081

;; Reads and writes the language card's RAM, with its bank 2, after two reads.
RamBank2 = $C083

;; The slot page's `CallNetworkRoutine`: goes to the routine at <NetworkRoutine>, with its bank as the data bank.
;; In: carry = set for emulation mode
;; In: D = 0
NetworkCallRoutine = $C7A0

;; Goes to the routine at <NetworkRoutine> in native mode: the second entry of `CallNetworkRoutine`.
NetworkCallNative = $C7A1

;; The slot page's `EmptyNetworkRoutine`, for the end of a call, which does nothing but go back to native mode.
NetworkEmptyRoutine = $C7A8

;; The slot page's `NoNetworkPascal`, Pascal's entry while there is no network.
;; Out: X = $FF
NetworkNoPascal = $C7AB

;; The headers of the datagram that was received, as GetGlobal has them.
PacketHeader = $D000

;; This network's number, the high byte first, or 0.
ThisNetwork = $D010

;; This node's number.
ThisNode = $D012

;; A bridge's node, or 0.
BridgeNode = $D013

;; The address of the datagram's data in the packet.
DatagramData = $D014

;; The header of a datagram to send.
HeaderToSend = $D016

;; The list for <WriteLink>.
LinkList = $D023

;; What a bridge tells: the network's number, 8 for the bits of a node, and the bridge's node.
RoutingData = $D02D

;; The offset of the socket that <OpenSocket> chose last.
LastSocket = $D031

;; The routine of each socket: its address, its bank, and <SOCKET_IS_OPEN>.
SocketRoutines = $D033

;; The timer that forgets the bridge.
BridgeTimer = $D433

;; The list for a datagram with names.
NameDatagram = $D43F

;; The start of a lookup: the kind and count, a number, and where the replies go.
LookupPacket = $D44E

;; The address of the lookup's list, or 0.
LookupList = $D455

;; The buffers of a lookup.
LookupBuffers = $D459

;; The names that are left in a packet.
ReplyNames = $D46D

;; The timer of a lookup.
LookupTimer = $D46E

;; The first name of this node, 4 bytes, or 0.
OwnNames = $D47E

;; The start of a reply: the kind and count, and the lookup's number.
ReplyPacket = $D482

;; The buffers of a reply.
ReplyBuffers = $D484

;; The address and the bank of each call's routine, and the bytes of page zero from <PreviousEntry> on that it uses.
CallVectors = $D600

;; A count of quarter-seconds, a word. Nothing sets it at the start: only differences count.
TickCount = $DA00

;; Where the next bytes go that <PushZeroBytes> keeps.
NetworkStack = $DA04

;; The header of a transaction's packet: the kind and flags, the responses' bits or a response's number, the
;; transaction's number and the user bytes.
TransactionHeader = $DA0A

;; Not 0 when <FindEntry> or <RemoveEntry> found the entry.
EntryFound = $DA14

;; Not 0 for <CopyFields>.
CopyingFields = $DA16

;; The list for the calls that the transactions make.
WorkList = $DA18

;; The buffers of a transaction's packet.
PacketBuffers = $DA2C

;; The quarter-seconds that <CountTicks> counts.
ElapsedTicks = $DA40

;; The error of the packet that a socket's routine reads.
PacketError = $DA42

;; The offset of the link of the list that is walked.
WalkOffset = $DA44

;; The column of the last dot of the start.
StartColumn = $DA46

;; The dot, normal or inverse.
StartDot = $DA48

;; The entries that <GuardWalk> keeps, 4 bytes each, from offset 4 on.
WalkGuards = $DA48

;; The <StateRegister> that <EnterNetworkMemory> found.
SavedState = $DA4A

;; The <SpeedRegister> that it found.
SavedSpeed = $DA4B

;; The memory for the transactions.
TransactionMemory = $DA74

;; The reply of the lookup for the server: its network, node and socket first.
StartServer = $DD74

;; The list of call 1, from <StartLists>.
StartList = $DDD8

;; The list for the lookup.
ServerLookup = $DDEE

;; The list for the request of a block.
BlockRequest = $DE06

;; The buffer for the block.
BlockBuffer = $DE2F

;; The list that reads <TransactionHeader>, from <ReadHeaderStart>.
ReadHeaderList = $DE3D

;; The first request that waits for responses, 4 bytes, or 0.
Requests = $DE4A

;; The first free place for a transaction, 4 bytes, or 0.
FreeTransactions = $DE4E

;; The first transaction, 4 bytes, or 0.
Transactions = $DE52

;; The first <ListenForRequest> that waits, 4 bytes, or 0.
Listeners = $DE56

;; The first timer, 4 bytes, or 0.
Timers = $DE5A

;; The number of the last request.
LastRequest = $DE62

;; The offset of the last of them, or 0.
GuardDepth = $DE64

;; 1 after the start of the protocols in ROM 01, which nothing reads. ROM 00 does not use it.
ProtocolsStarted = $DE68

;; Inherit: <Apple2gsSlots:StartNextSlot>
StartNextSlot = $FABA

;; The low byte of the emulation mode's stack, which a program that runs in native mode keeps in auxiliary memory.
EmulationStack = $10100

;; Inherit: <Apple2gsMonitor:ToolDispatcher>
ToolDispatcher = $E10000

;; Inherit: <Apple2gsFunctions:MegaInterruptsSeen>
MegaInterruptsSeen = $E100C3

;; Inherit: <Apple2gsFunctions:InterruptDepth>
InterruptDepth = $E100CB

;; Inherit: <Apple2gsFunctions:NetworkInterrupts>
NetworkInterrupts = $E10103

;; Inherit: <Apple2gsFunctions:NetworkData>
NetworkData = $E10105

;; Inherit: <Apple2gsFunctions:BreakAccumulator>
BreakAccumulator = $E10108

;; Inherit: <Apple2gsFunctions:SettingSlots>
SettingSlots = $E102E0

;; Inherit: <Apple2gsSlots:NetworkControlVector>
NetworkControlVector = $E11000

;; The jump for Control-Reset.
NetworkResetVector = $E11010

;; Inherit: <Apple2gsSlots:NetworkCallVector>
NetworkCallVector = $E11014

;; Inherit: <Apple2gsSlots:NetworkEnterVector>
NetworkEnterVector = $E11018

;; Inherit: <Apple2gsSlots:NetworkLeaveVector>
NetworkLeaveVector = $E1101C

;; The jump to <GivePackets>, for the packets that have come. ROM 03's goes to `GivePacketsFar`.
NetworkPacketVector = $E11036

;; The entries of the network's code: the jump to <PrepareNetwork>, which the start of the machine calls, and what
;; follows it.
;; Entry:
;;   ResetEntry = the same for <ResetNetwork>, which Control-Reset calls
NetworkEntries = $FF1C00

.scope NetworkEntries

;; The entry for Control-Reset.
ResetEntry = $FF1C03

.endscope


;; The calls: for each number the address of its routine with its bank, and the bytes of page zero from <PreviousEntry>
;; on that it uses. <CallNetwork> keeps the 8 bytes before them for each call. The calls that are 0 here are in the code
;; that AppleShare's software loads.
CallTable = $FF1C0A

;; Makes one of the network's calls, as <CallTable> has them. It keeps the part of page zero that the call uses, and
;; waits for the end of a call that is not to go on alone.
;; In: X = the list's address, Y = its bank
;; Out: A = 0 or <NETWORK_ERROR> in both bytes, carry = set for an error
;; The data bank stays as it was.
;; Keeps: D
CallNetwork = $FF1C72

;; Ends a call that the table does not have.
ReportUnknownCall = $FF1D1C

;; Goes to the call's routine, which returns with an rtl.
RunCall = $FF1D2A

;; <CallNetwork> for the jump at <NetworkCallVector>.
;; In: X = the list's address, Y = its bank
;; Out: A = 0 or <NETWORK_ERROR> in both bytes, carry = set for an error
CallNetworkFar = $FF1D2D

;; <PushZeroBytes> for bytes of bank $E1.
;; In: A = the count of bytes, X = the first
PushSlowBytes = $FF1D31

;; Keeps bytes of page zero, or of what is at that address in bank 0, at <NetworkStack>.
;; In: A = the count of bytes, X = the first
;; Entry:
;;   PushBytes = overflow is set for bytes of bank $E1
;; Out: A = 16 bits wide, X = 16 bits wide
PushZeroBytes = $FF1D35

.scope PushZeroBytes

;; The entry with overflow for the bank.
PushBytes = $FF1D36

.endscope


;; <PullZeroBytes> for bytes of bank $E1.
;; In: A = the count of bytes, Y = the first
PullSlowBytes = $FF1D58

;; Puts back bytes that <PushZeroBytes> kept.
;; In: A = the count of bytes, Y = the first
;; Entry:
;;   PullBytes = overflow is set for bytes of bank $E1
;; Out: A = 16 bits wide, X = 16 bits wide
PullZeroBytes = $FF1D5C

.scope PullZeroBytes

;; The entry with overflow for the bank.
PullBytes = $FF1D5D

.endscope


;; Makes the network's memory ready for its first call: <NetworkStack>, <CallVectors>, <StartList> and the jumps at
;; $E11000. The network itself starts with call 1. It is far in ROM 03 alone, where a jsl gets to it.
;; The data bank and the widths of the registers stay as they were.
PrepareNetwork = $FF1D7E

;; The first of the jumps at $E11000. The first two return until AppleShare's software puts its code there.
NetworkVectors = $FF1DD5

;; Makes $E1 the data bank, with the fast speed, and bank 2 of its language card RAM to read and write.
;; Out: A = 8 bits wide, X = 8 bits wide
EnterNetworkMemory = $FF1DF5

;; Puts the speed and the state back that <EnterNetworkMemory> kept.
;; Out: A = 8 bits wide, X = 8 bits wide
LeaveNetworkMemory = $FF1E13

;; Has the network's protocols start again after Control-Reset, by the jump at <NetworkResetVector>. Far: a jsl calls
;; it.
;; The data bank and the widths of the registers stay as they were.
ResetNetwork = $FF1E22

;; Calls a routine for each entry of a list, until it returns with carry set.
;; The stack has the address of the list's head less Y, and then the routine; <WalkList> takes both. The routine gets
;; the entry in <ThisEntry>, the one before it in <PreviousEntry> and the one after it in <NextEntry>, and may take the
;; entry out of the list with <UnlinkEntry>.
;; In: Y = the offset of the link in an entry
;; Out: Y = the offset
WalkList = $FF1E33

;; Takes <ThisEntry> out of its list. The entry before it is then <ThisEntry>.
;; In: Y = the offset of the link
;; Keeps: Y
UnlinkEntry = $FF1E8B

;; <UnlinkEntry> for a jsl. Nothing in the ROM calls it.
;; In: Y = the offset of the link
UnlinkEntryFar = $FF1EC3

;; Keeps <ThisEntry> in <WalkGuards>, where the changes of a list correct it while a program's routine runs.
GuardWalk = $FF1EC7

;; Takes <ThisEntry> back, with <NextEntry>.
;; In: Y = the offset of the link
;; Keeps: Y
UnguardWalk = $FF1EDC

;; Puts an entry first in a list.
;; The stack has the address of the list's head less Y, and then the entry's address with its bank; <LinkEntry> takes
;; both.
;; In: Y = the offset of the link in an entry
LinkEntry = $FF1EFD

;; Finds the entry of a list whose fields match, and makes it the call's list. Its fields start at offset 8.
;; The stack has the address of the list's head less Y, and then the table that says for each field what it has to
;; match; <FindEntry> takes both. A byte of the table is an offset in <FieldSource>, or 0 for a field that may have any
;; value. From a byte with <FIELD_IN_HEADER> on, the bytes are offsets in <TransactionHeader>. <FIELDS_END> ends the
;; table.
;; In: Y = the offset of the link in an entry
;; Out: CallList = the entry, zero = set when there is none
FindEntry = $FF1F41

;; Copies fields to <ThisEntry>, from where a table for <FindEntry> says. <OtherEntry> has the table's address less 8.
;; Entry:
;;   MatchFields = compares them, for <WalkList>, when <CopyingFields> is 0
;; Out: carry = set for an entry that matches
CopyFields = $FF1F65

.scope CopyFields

;; <WalkList>'s routine: compares, when <CopyingFields> is 0.
MatchFields = $FF1F6C

.endscope


;; SendATPReq, call $12: sends a request for a transaction, and gets the responses.
;; In: CallList = the list
SendRequest = $FF1FAE

;; Takes a datagram for a socket that <SendRequest> opened: a response. Far: a jsl calls it.
;; In: PacketEntry = the header, <PacketHeader>
;; Entry:
;;   LeaveListener = puts page zero back, for <ReceiveRequest>
ReceiveResponse = $FF201F

.scope ReceiveResponse

;; Puts page zero back.
LeaveListener = $FF2070

.endscope


;; Ends the first part of a call that waits for a packet or a timer: the result says that it is busy. It returns with
;; the call's own rtl.
MarkBusy = $FF20D7

;; Ends a call: sets the result, lets the network's work go on, and runs the program's routine. Far: a jsl calls it.
;; In: A = the result, CallList = the list
;; Entry:
;;   RunCompletion = the result is in the list already
EndCall = $FF20DC

.scope EndCall

;; Runs the program's routine when the call goes on alone and is not busy.
RunCompletion = $FF20ED

.endscope


;; Runs a program's routine if the list has one. <ThisEntry> stays, or becomes the entry before it when the routine
;; takes it out of its list. Far: a jsl calls it.
;; In: Y = the offset of the routine's address in the list, CallList = the list
RunListRoutine = $FF20FB

;; Runs the routine at <NetworkRoutine>: in emulation mode when it is in bank 0, on the stack that the program's
;; emulation mode had, and else in native mode with 16-bit registers. Far: a jsl calls it.
;; The data bank stays as it was.
RunRoutine = $FF211C

;; Sends a request, or sends it again, and starts its time.
;; In: CallList = the list of <SendRequest>
;; Entry:
;;   SendControl = sends a packet with the kind in A, for <CompleteRequest>
;; Out: A = 8 bits wide, X = 8 bits wide
SendRequestPacket = $FF2149

.scope SendRequestPacket

;; Sends the packet with the kind in A.
SendControl = $FF215B

.endscope


;; CancelATPReq, call $13: ends a request. The request's own result is then <ERROR_REQUEST_CANCELLED>.
;; In: CallList = the list
CancelRequest = $FF217E

;; Ends a request: takes it out of its list, sends the release when the transaction is to happen exactly once, and
;; closes the socket. Far: a jsl calls it.
;; In: A = the result, CallList = the request's list
CompleteRequest = $FF21B2

;; Closes a request's socket, sets its result and runs the program's routine. Far: a jsl calls it.
;; In: A = the result, CallList = the request's list
EndRequest = $FF21D9

;; Takes the call's list out of a list of lists.
;; The stack has the address of the head less Y, which <RemoveEntry> takes.
;; In: Y = the offset of the link
;; Out: A = 0 when it was not there, zero = set then
RemoveEntry = $FF21EE

;; <RemoveEntry>'s routine for <WalkList>.
;; Out: carry = set for the entry
RemoveIfSame = $FF2202

;; Counts the time that has gone by for the requests and the transactions.
;; In: ElapsedTicks = the quarter-seconds
TimeTransactions = $FF2218

;; Counts a transaction's time, for <WalkList>. At its end the transaction is forgotten, and a response that waited for
;; the release fails.
;; Out: carry = clear
TimeTransaction = $FF2231

;; Counts a request's time, for <WalkList>. At its end the request is sent again, or fails after the last time.
;; Out: carry = clear
TimeRequest = $FF2265

;; SendATPResp, call $17: sends the responses to a request.
;; In: CallList = the list
SendResponse = $FF229F

;; Sends the responses that the list says are wanted.
;; In: CallList = the list of <SendResponse>
;; Out: A = 0 or the error, 16 bits wide; with nothing to send only its low byte is 0
SendWanted = $FF22CF

;; Finds the transaction that a response belongs to, gives it the list, and starts its 30 seconds.
;; In: CallList = the list of <SendResponse>
;; Out: zero = set when there is none
FindTransactionOfList = $FF22D9

;; Sends responses, up to the first that gives an error.
;; In: A = a bit for each to send, CallList = the list of <SendResponse>
;; Out: A = 0 or the error, 16 bits wide; with nothing to send only its low byte is 0
SendResponses = $FF2313

;; OpenATPSocket, call $14: opens a socket that takes requests.
;; In: CallList = the list
OpenResponder = $FF2375

;; CloseATPSocket, call $15: closes such a socket, and ends the calls that wait on it.
;; In: CallList = the list
CloseResponder = $FF2397

;; Ends a <ListenForRequest> on the socket that closes, for <WalkList>.
;; Entry:
;;   EndClosed = ends the call, for <CloseIfResponding>
;; Out: carry = clear
CloseIfListening = $FF23D0

.scope CloseIfListening

;; Ends the call with <ERROR_SOCKET_CLOSED>.
EndClosed = $FF23EC

.endscope


;; Forgets a transaction on the socket that closes, for <WalkList>, and ends its <SendResponse>.
;; Out: carry = clear
CloseIfResponding = $FF23F8

;; RelATPCB, call $19: forgets a transaction, as when the release comes. A response that waits ends with an error.
;; In: CallList = the list
ReleaseTransaction = $FF2422

;; GetATPReq, call $16: waits for a request on a socket that <OpenResponder> opened.
;; In: CallList = the list
ListenForRequest = $FF245A

;; Takes a datagram for a socket that <OpenResponder> opened: a request or a release. Far: a jsl calls it.
;; In: PacketEntry = the header, <PacketHeader>
ReceiveRequest = $FF247D

;; Takes the call's list, which is a transaction, out of <Transactions>, and frees it.
;; Entry:
;;   FreeTransaction = only frees it, for <TimeTransaction>, which takes it out of the list itself
;; Out: CallList = the list that it had, zero = set for none
ForgetTransaction = $FF24F9

.scope ForgetTransaction

;; Frees the call's list, a transaction.
FreeTransaction = $FF2504

.endscope


;; Ends a program's call from <ReceiveRequest>, with the result in <PacketError>.
EndReceived = $FF2513

;; Gives a new request to the program that waits for one, and keeps it as a transaction when it is to happen exactly
;; once.
;; In: TransactionHeader = the request's header, FieldSource = the datagram's
TakeRequest = $FF2521

;; Copies what says which request it is to a list or a transaction.
;; The stack has the address and the bank, which <CopyRequestFields> takes.
CopyRequestFields = $FF259C

;; Finds the transaction that a packet belongs to.
;; Out: CallList = the transaction, A = 8 bits wide, zero = set when there is none
FindTransaction = $FF25B3

;; Goes from a transaction to the list of its <SendResponse>.
;; In: CallList = the transaction
;; Out: CallList = the list, zero = set when it has none
TakeTransactionList = $FF25C4

;; Puts the responses that the other end no longer asks for in the list, and runs the program's routine for them.
;; In: A = a bit for each response, CallList = the list of <SendResponse>
ReportArrived = $FF25D8

;; Puts a transaction's memory first in <FreeTransactions>.
;; In: OtherEntry = its address
FreeEntry = $FF25E5

;; Makes <FreeTransactions> of all the memory for transactions.
FreeAllTransactions = $FF25FF

;; Takes memory for a transaction.
;; Out: OtherEntry = its address, zero = set when there is none
TakeFreeEntry = $FF2624

;; <TakeFreeEntry>'s routine for <WalkList>.
;; Out: carry = set
TakeFirstEntry = $FF263B

;; InstallTimer, call 4: waits for some quarter-seconds.
;; In: CallList = the list
StartTimer = $FF2648

;; RemoveTimer, call 5: stops a timer without its end. In ROM 03 also CancelTimer, call $45, which runs its routine too.
;; In: CallList = the list
StopTimer = $FF2668

;; Counts the time that has gone by, for the timers and the transactions.
;; In: A = the quarter-seconds, in the low byte
CountTicks = $FF2683

;; Counts a timer's time, for <WalkList>, and ends the call at its end.
;; Out: carry = clear
TimeTimer = $FF26B2

;; Opens a socket for transactions.
;; In: A = the socket or 0 for any, X = its routine, Y = the routine's bank
;; Out: A = 0 or <ERROR_NO_TRANSACTION_SOCKET>, X = the socket, zero = clear for an error
OpenTransactionSocket = $FF26E5

;; Makes a call with <WorkList>.
;; Out: A = its result, X = the socket in the list, zero = set for no error
CallWithWorkList = $FF26FE

;; Closes a socket.
;; In: A = the socket
;; Out: A = 0 or <ERROR_BAD_TRANSACTION_SOCKET>, zero = clear for an error
CloseTransactionSocket = $FF2714

;; Init, call 1: starts the network's protocols.
;; In: CallList = the list
;; Entry:
;;   StartProtocols = without the jump for Control-Reset, for <RestartNetwork>
StartNetwork = $FF2727

.scope StartNetwork

;; Starts the protocols.
StartProtocols = $FF2735

.endscope


;; Starts the protocols again after Control-Reset, with <StartList>. Far: a jsl calls it.
RestartNetwork = $FF275E

;; Reads the first 8 bytes of a datagram's data to <TransactionHeader>.
;; Out: A = the error, zero = set for none
ReadTransactionHeader = $FF2788

;; Reads the rest of a packet into the buffer that an entry of the list's buffers says, with its header's four bytes for
;; the user.
;; In: A = the entry's offset, Y = the offset of the buffers' address in the list
;; Entry:
;;   ReadIntoBuffer = <BufferEntry> has the entry's address
;; Out: A = <PacketError>, zero = set for no error
ReadIntoResponseBuffer = $FF2797

.scope ReadIntoResponseBuffer

;; Reads into <BufferEntry>.
ReadIntoBuffer = $FF27A6

.endscope


;; Sends a packet of a transaction, with <TransactionHeader>.
;; In: A = <SEND_REQUEST_BUFFER> for a request, whose buffer is <BufferEntry>'s, or the offset of a response's entry in
;;   the list's buffers
;; In: CallList = the list, TransactionHeader = the kind and the responses' bits or number
;; Out: A = 8 bits wide, X = 8 bits wide
SendTransactionPacket = $FF2803

;; Looks whether a socket is one that <OpenResponder> opened.
;; In: A = the socket
;; Out: zero = set when it is one, A = <ERROR_BAD_TRANSACTION_SOCKET> when it is not
CheckResponder = $FF28A5

;; Boot, call 6: starts the machine from the network. It looks for the server <StartServerName>, and reads its blocks to
;; $0800 until the server says that one was the last. A dot on the second line shows each block. When no
;; server answers, the machine tries the next slot.
StartFromNetwork = $FF28BD

;; The lists of the calls that start the machine from the network, which <PrepareNetwork> copies to <StartList>.
StartLists = $FF2963

;; What <StartNetwork> copies to <ReadHeaderList>: ReadBuffer for <TransactionHeader>.
ReadHeaderStart = $FF29C6

;; For <FindEntry> on <Requests>: the request that a response is for. Its socket is the datagram's, its other end's node
;; and socket are the sender's, and the numbers are the same. The network may be another.
ResponseFields = $FF29D3

;; The transaction that a request or a release is for. The network counts too.
TransactionFields = $FF29DB

;; The listener for a request: its socket alone.
ListenFields = $FF29E3

;; The request that <CancelRequest> gets the number of, at offset 4.
CancelFields = $FF29E5

;; The transaction of a <SendResponse>, whose list has its fields at the same offsets.
ResponseListFields = $FF29ED

;; The same table as <ReleaseFields>. Nothing uses it.
SpareFields = $FF29F5

;; The transaction that <ReleaseTransaction> gets, whose list has the fields from offset 4 on.
ReleaseFields = $FF29FD

;; The bit of each response.
ResponseBits = $FF2A05

;; The bits of the responses below each number.
LowResponses = $FF2A0D

;; The name of the server that starts the machine: any object of the type "Apple //gs", in the own zone.
StartServerName = $FF2A16

;; Ends a call of the link: makes a result of the error's low byte, and sets it. Far: a jsl calls it.
;; The stack has the caller's flags.
;; In: A = 0 or the error's low byte
;; Entry:
;;   SetLinkResult = A is the result, and the flags are on the stack
;;   SetResult = A is the result, 16 bits wide
EndLinkCall = $FF2A25

.scope EndLinkCall

;; Sets a whole result.
SetLinkResult = $FF2A30

;; Sets it, with 16-bit registers.
SetResult = $FF2A31

.endscope


;; LAPWrite, call 7: sends a packet to a node of the network's own cable.
;; In: CallList = the list
;; Out: A = 16 bits wide
WriteLink = $FF2A37

;; GetInfo, call 2: tells about the network and the firmware.
;; In: CallList = the list
;; Out: A = 16 bits wide
GetNetworkInfo = $FF2A65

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
StartLink = $FF2A8F

.scope StartLink

;; Starts the port, if the network has one.
StartPort = $FF2AB8

.endscope


;; What <StartLink> writes to the serial chip: numbers of registers with their values, and two commands.
LinkRegisters = $FF2BE7

;; Asks the network whether a node has a number, with 20 calls of <SendPacket>, or 120 for a server's, each with
;; <LINK_TRIES> tries.
;; In: A = the number
;; Out: carry = set when one has it
TryNode = $FF2C05

;; Makes the next of the random numbers.
;; Out: RandomNumber = the number
;; Keeps: X, Y
NextRandomNumber = $FF2C39

;; ReadBuffer, call 8: copies the next bytes of the packet that a protocol's routine was called for. With carry set it
;; takes the registers, and with carry clear the call's list.
;; In: A = the count of bytes with <READ_AND_DROP>, X = the address, Y = its bank
;; Entry:
;;   ReadPacketBytes = the part for carry set
;; Out: A = 0 or the error's low byte (with carry set), X = the count of bytes that were there; without a packet X is
;; the count asked for
ReadPacketBuffer = $FF2C5C

.scope ReadPacketBuffer

;; The part for the registers.
ReadPacketBytes = $FF2C90

.endscope


;; GetGlobal, call 3: copies the first 16 bytes of the packet and its length, and leaves the packet as it was. In ROM 00
;; and ROM 01 it does not return: it pulls its flags twice, and the second time takes a byte of the return address. ROM
;; 03 copies <PacketHeader>, with the length after it.
;; In: CallList = the list
GetPacketHeaders = $FF2D09

;; AttachProt, call 9: gives a kind of packet a routine. With carry set it takes the registers, and with carry clear the
;; call's list.
;; In: A = the kind or <ANY_PROTOCOL>, X = the routine's address, Y = its bank
;; Entry:
;;   AttachRoutine = the part for carry set
;; Out: A = 0 or the error in its low byte alone (with carry set)
AttachProtocol = $FF2D63

.scope AttachProtocol

;; The part for the registers.
AttachRoutine = $FF2D7E

;; Takes the place.
SetPlace = $FF2DB5

.endscope


;; Finds a kind of packet in <ProtocolKinds>.
;; In: A = the kind
;; Out: X = its offset, carry = set when it is there, FreeProtocol = the offset of a free place or $FFFF
FindProtocol = $FF2DCF

;; RemoveProt, call $0A: takes a kind of packet's routine away.
;; In: CallList = the list
;; Out: A = 16 bits wide
DetachProtocol = $FF2DED

;; Keeps the 16 bytes of page zero that the link uses in an interrupt.
;; The widths of the registers stay as they were.
;; Keeps: X
KeepLinkPage = $FF2E28

;; Puts back what <KeepLinkPage> kept.
;; The widths of the registers stay as they were.
;; Keeps: X
RestoreLinkPage = $FF2E38

;; Puts bank 2 of the language card's RAM in place, to read and write, and leaves <StateRegister> on the stack.
EnterLinkMemory = $FF2E48

;; Puts <StateRegister> back from the stack.
LeaveLinkMemory = $FF2E55

;; Takes the interrupt of the port with the network, whose first two bytes the interrupt handler has read. It answers a
;; node that asks for this number or wants to send, takes the packet, and gives it to its protocol. Far: a jsl calls it.
;; In: NetworkData = the packet's two first bytes: the node it is for, and the node that sends it
;; Out: A = 8 bits wide, carry = clear
HandleLinkInterrupt = $FF2E5C

;; Takes the interrupt of the quarter-second timer: counts the time and gives the packets that wait to their protocols,
;; unless a program forbids it. Far: a jsl calls it.
;; Out: carry = clear
HandleQuarterSecond = $FF2F16

;; Keeps the interrupt handler's memory in bank $E1, so that another interrupt can come. The handler sees none before
;; it.
KeepInterruptState = $FF2F5A

;; Puts back what <KeepInterruptState> kept.
RestoreInterruptState = $FF2F76

;; <HoldNetworkWork> for the jump at <NetworkEnterVector>. Far: a jsl calls it.
ForbidNetworkWork = $FF2F8D

;; <ReleaseNetworkWork> for the jump at <NetworkLeaveVector>. Far: a jsl calls it.
PermitNetworkWork = $FF2F91

;; Has the interrupts leave the packets and the time for later, until <ReleaseNetworkWork>. The two nest.
;; Keeps: A, X, Y
HoldNetworkWork = $FF2F95

;; Ends one <HoldNetworkWork>. After the last it does the work that waits: the packets first, and then the
;; time. In ROM 03 the time that waits goes before the packets.
;; Keeps: A, X
ReleaseNetworkWork = $FF2FA5

;; Reads a packet from the serial chip: its header, then the bytes of its data into the buffer, or the end of one
;; without data.
;; Out: PacketStored = not 0 for a packet with data, ClearToSend = not 0 for a node that is ready for one, LineError =
;;   the error
ReceivePacket = $FF2FF7

;; Reads a byte from the serial chip and adds it to <DatagramSum>, or with carry set only reads it. With carry clear it
;; goes on until the packet ends.
;; In: carry = clear to read the rest to <PacketPointer>, from Y on
;; Entry:
;;   ReadLineByte = the entry for all others
;;   WrapSum = goes on after a bit went out of the sum's top
;; Out: A = the byte, carry = set while the packet goes on, LineError = its errors
ReadLine = $FF3090

.scope ReadLine

;; Puts the bit from the top of the sum at its end.
WrapSum = $FF3090

;; Waits for the next byte.
ReadLineByte = $FF3097

.endscope


;; Sends a packet, or asks for a node's number. It waits for a quiet line, for a random time that grows with the
;; collisions, and asks the other node first. It does not wait for an answer when the packet is for all.
;; In: PacketTo = the node, PacketKind = the kind or <LINK_ENQUIRY>, SendBuffers = the buffers' list
;; Entry:
;;   WaitTime = returns: an rts that <SendPacket> calls to pass time
;; Out: A = 0 or the error's low byte, or <NodeSeen> for an answered <LINK_ENQUIRY>
SendPacket = $FF30F8

.scope SendPacket

;; An rts that is called to pass time.
WaitTime = $FF3206

.endscope


;; Sends a packet of the link's own: three bytes.
;; In: A = the kind, X = the node
SendControlPacket = $FF3207

;; Turns the port's driver on, and starts a frame with its flags and the first byte.
;; In: X = the node, the first byte
StartFrame = $FF3217

;; Waits until the serial chip takes a byte, and sends it.
;; In: X = the byte
SendByte = $FF3248

;; Counts the bits that are set.
;; In: A = the byte
;; Out: carry = set for 2 or more, zero = set for 2
CountBits = $FF3252

;; Waits while the line is quiet.
;; In: Y = how long
;; Out: carry = set as soon as it is not
WatchLine = $FF3263

;; Sends a packet with its data.
;; In: SendBuffers = the buffers' list
;; Entry:
;;   EndFrame = sends the last byte, in X, and ends the frame
SendDataPacket = $FF3281

.scope SendDataPacket

;; Sends the last byte, and has the chip add the check bytes and the flag.
EndFrame = $FF32FD

.endscope


;; Has the serial chip wait for the next packet, and interrupt when it comes.
;; Keeps: X, Y
StartReceiver = $FF3328

;; Puts the packet that <ReceivePacket> read in the queue: its length, what is left of its checksum, and its header.
;; Then it finds room for the next one.
;; In: Y = the end of the data
;; Entry:
;;   FindRoom = finds room, for <DropPacket>
;; Out: A = 8 bits wide
StorePacket = $FF3340

.scope StorePacket

;; Finds room for the next packet.
FindRoom = $FF338C

.endscope


;; Takes the first packet out of the queue.
DropPacket = $FF33C5

;; Gives each packet in the queue to its protocol's routine, unless the work is held. The routine takes the packet out.
;; Far: a jsl calls it.
GivePackets = $FF33DC

;; SendDatagram, call $0D: sends a datagram.
;; In: CallList = the list
;; Out: A = 16 bits wide
SendDatagram = $FF3439

;; Sends a datagram: with the short header to a node of the own network, and with the long one through the bridge to
;; another.
;; In: X = the address of a list of <SendDatagram>, Y = its bank
;; Out: A = 0 or the error
SendDatagramOfList = $FF3455

;; Adds bytes to a datagram's checksum.
;; In: SumPointer = the bytes, A = their count, SentSum = the sum
;; Out: SentSum = the new sum
AddToSum = $FF358D

;; OpenSocket, call $0B: opens a socket with a program's routine, or with 0 the next free one from <FIRST_ANY_SOCKET>
;; up.
;; In: CallList = the list
;; Out: A = 16 bits wide
OpenSocket = $FF35AC

;; CloseSocket, call $0C.
;; In: CallList = the list
;; Out: A = 16 bits wide
CloseSocket = $FF3614

;; Finds the routine of a socket.
;; In: A = the socket
;; Out: X = the routine's address, Y = its bank in the low byte, zero = set when the socket is not open
FindSocket = $FF3633

;; Reads bytes of a packet to the network's memory. A packet that is too short is dropped.
;; In: A = the count of bytes, X = the address in bank $E1
;; Out: carry = set for an error
ReadHeaderBytes = $FF364D

;; Drops the packet, with what is left of it. The widths of the registers stay as they were.
DropRest = $FF365D

;; Takes a datagram with the short header, from the own network. Far: a jsl calls it.
;; In: PacketEntry = the packet
ReceiveShortDatagram = $FF3664

;; Takes a datagram with the long header, for this node or for all. Far: a jsl calls it.
;; In: PacketEntry = the packet
;; Entry:
;;   GiveToSocket = gives a datagram to its socket's routine, for <ReceiveShortDatagram>
;;   DropDatagram = drops it
ReceiveLongDatagram = $FF36A5

.scope ReceiveLongDatagram

;; Goes to the socket's routine.
GiveToSocket = $FF36EA

;; Drops it.
DropDatagram = $FF370E

.endscope


;; Makes $E1 the data bank, keeps the nodes of a packet, and compares the length in the datagram's header with the count
;; of bytes that came.
;; In: PacketEntry = the packet
;; Out: zero = clear when they differ
CheckLength = $FF3712

;; Takes a datagram for socket 1: a bridge tells the number of this network. Far: a jsl calls it.
ReceiveRouting = $FF372E

;; Forgets the bridge when it has not told of itself for <BRIDGE_TICKS>: a timer's routine. Far: a jsl calls it.
ForgetBridge = $FF378C

;; RegisterName, call $0E: gives a socket a name, after a look on the network that nobody has it.
;; In: CallList = the list
;; Out: A = 16 bits wide
RegisterName = $FF379C

;; LookupName, call $10: finds the sockets with a name, on the network.
;; In: CallList = the list
;; Out: A = 16 bits wide
;; Entry:
;;   ConfirmName = ConfirmName, call $11: asks a node whether a socket has a name
;;   StartLookup = the look for <RegisterName>
LookUpName = $FF37EF

.scope LookUpName

;; The entry of call $11.
ConfirmName = $FF37F4

;; Starts the lookup, one at a time.
StartLookup = $FF37FF

.endscope


;; Sends a lookup again when its time is up, or ends it after the last time: a timer's routine. Far: a jsl calls it.
;; Entry:
;;   EndLookup = ends it with the result in A
;;   RunNameCompletion = runs the program's routine
TimeLookup = $FF382F

.scope TimeLookup

;; Sets the result, and stops the timer.
EndLookup = $FF3872

;; Runs the program's routine.
RunNameCompletion = $FF388E

.endscope


;; Sends the lookup, and starts the timer for the next.
;; In: CallList = the list, A = 8 bits wide, X = 8 bits wide
;; Out: A = 8 bits wide, X = 8 bits wide
SendLookup = $FF38A3

;; Takes a datagram for socket 2: another node's lookup, or the replies to this one's. Far: a jsl calls it.
;; Entry:
;;   LeaveNames = drops the packet and puts page zero back
ReceiveNames = $FF3968

.scope ReceiveNames

;; Drops the packet.
LeaveNames = $FF39A6

.endscope


;; Finds the end of a name in a packet, from the address before it.
;; In: NamePointer = the name's address, 5 bytes
;; Entry:
;;   FindNameEnd = finds the end of the name at <NamePointer> + Y
;;   SkipStrings = skips the count of strings that X has
;; Out: A = the offset of what follows
FindTupleEnd = $FF3AA3

.scope FindTupleEnd

;; Goes past three strings.
FindNameEnd = $FF3AA5

;; Goes past a string.
SkipStrings = $FF3AA7

.endscope


;; Puts a name in <OwnNames>, with a number that no other name of the same socket has.
;; In: CallList = the list of <RegisterName>
;; Out: A = in ROM 03 0 or the error
AddName = $FF3AB0

;; Finds a name in <OwnNames>. Small letters are to be the same as capitals, but ROM 00 compares them with the wrong
;; bytes.
;; In: NamePointer = the name
;; Out: NameEntry = its entry, zero = set when there is none
FindOwnName = $FF3B2F

;; RemoveName, call $0F: takes a name of this node away.
;; In: CallList = the list
;; Out: A = 16 bits wide
RemoveName = $FF3B9D

;; Answers another node's lookup with the names of this node that match.
;; In: NamePointer = the packet
;; Out: A = 8 bits wide, X = 8 bits wide
AnswerLookup = $FF3C05

;; Sends the names that <AnswerLookup> found to the address in the lookup.
;; In: NamePointer = the packet, ReplyOffset = the end of the reply's buffers
;; Out: A = 16 bits wide, X = 8 bits wide
SendNames = $FF3CBD

;; Starts a new reply, without names.
EmptyReply = $FF3CFD

;; Compares a string of a lookup with one of an own name, and goes to the next strings. "=" matches any.
;; In: LookupOffset = the string in the packet, EntryOffset = the one in the entry
;; Out: zero = set when they match, A = 16 bits wide, X = 8 bits wide
MatchString = $FF3D07

;; Starts the protocols of the datagrams and the names: clears their memory, attaches the datagrams, opens sockets 1 and
;; 2, and asks the bridges for the network's number.
;; In: CallList = the list of <StartNetwork>
StartDatagrams = $FF3D55

;; <OpenSocket>'s list for socket 1, where the bridges tell of themselves.
OpenRoutingList = $FF3DCF

;; <OpenSocket>'s list for <SOCKET_NAMES>.
OpenNamesList = $FF3DD8

;; LAPWrite's list for the question for the bridges.
AskBridgesList = $FF3DE1

;; Its buffers.
AskBridgesBuffers = $FF3DEB

;; The datagram with the question: from socket 1 to socket 1, of kind 5, with one byte of 1.
AskBridges = $FF3DF3

