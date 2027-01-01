; rom: $D8F0-$FFFF sha256=5bc79462d5e2b1bdadae49c6a3f7ecf41f0177c278c58e2acb21a8d14cb54c53
; bank: $FD
; a16: $D8F5-$DA8D
; a16: $DAD3-$DC3A
; a16: $DC5A-$DCEE
; a16: $DD30-$DD40
; a16: $DD76-$DDC2
; a16: $DDEF-$DE06
; a16: $DE89-$DF03
; a16: $DF3F-$DF41
; a16: $DF6B-$DFFA
; a16: $E02A-$E0F4
; a16: $E122-$E1BD
; a16: $E22C-$E284
; a16: $E2A7-$E2D2
; a16: $E32D-$E476
; a16: $E49F-$E624
; a16: $E6A9-$E7C1
; a16: $E826-$E82D
; a16: $E83C-$E84B
; a16: $E894-$E896
; a16: $E8D5-$E8E2
; a16: $E944-$E946
; a16: $E9A7-$E9AC
; a16: $E9D9-$EACC
; a16: $EB04-$EB06
; a16: $EB2C-$EB2E
; a16: $EBFF-$ECF4
; a16: $ED52-$EDAB
; a16: $EDDD-$EFBE
; a16: $EFDA-$EFDC
; a16: $F003-$F041
; a16: $F068-$F115
; a16: $F140-$F1E8
; a16: $F20A-$F218
; a16: $F339-$F340
; a16: $F388-$F3C1
; a16: $F43F-$F44A
; a16: $F484-$F486
; a16: $F577-$F579
; a16: $F5B9-$F6F0
; a16: $F7CC-$F7DE
; a16: $F983-$F9AA
; a16: $FB1D-$FB1F
; a16: $FB69-$FB7D
; a16: $FBFB-$FBFD
; a16: $FD67-$FD69
; a16: $FDDC-$FE4A
; a16: $FEC3-$FEED
; a16: $FF81-$FF83
; i16: $D8F0-$D926
; i16: $DA6F-$DA83
; i16: $DAB1-$DAB8
; i16: $DAE1-$DB6E
; i16: $DBA4-$DBC1
; i16: $DC11-$DCB8
; i16: $DCEF-$DCF1
; i16: $DD43-$DD7B
; i16: $DDF7-$DE1B
; i16: $DEC7-$DF00
; i16: $DF3C-$DF3E
; i16: $DFA3-$DFA5
; i16: $E143-$E1C0
; i16: $E25A-$E26C
; i16: $E2B3-$E2B8
; i16: $E31A-$E361
; i16: $E3A0-$E4D0
; i16: $E51B-$E621
; i16: $E821-$E823
; i16: $E843-$E848
; i16: $E86F-$E89E
; i16: $E8DD-$E8DF
; i16: $E8FC-$E8FE
; i16: $E949-$E94B
; i16: $E99E-$E9A0
; i16: $E9F1-$EA37
; i16: $EA54-$EA9A
; i16: $EABE-$EAC0
; i16: $EAFE-$EB00
; i16: $EB57-$EB62
; i16: $EBE6-$EBF0
; i16: $EC0A-$EC0C
; i16: $EC28-$EC36
; i16: $EC54-$EC56
; i16: $EC80-$ECAD
; i16: $ECE2-$ECFF
; i16: $ED6C-$ED99
; i16: $EDE0-$EE43
; i16: $EE67-$F03E
; i16: $F071-$F104
; i16: $F1B7-$F1DF
; i16: $F225-$F22A
; i16: $F344-$F43C
; i16: $F462-$FF3F
; data: $E3D3-$E3FC
; data: $E403-$E472
; data: $E645-$E664
; data: $F276-$F337
; data: $F52D-$F54A
; data: $FFC3-$FFFF
;; The names of the Apple IIgs's AppleTalk, ROM 03, $D8F0-$FFFF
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

;; CancelTimer's, <StopTimer>, which gives the timer a result.
CALL_CANCEL_TIMER = 69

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

;; The least bytes of the stack to keep, less 1.
LEAST_KEPT = 160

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

;; Where the network's stack starts for a program whose own is below it.
LOW_STACK = 416

;; The quarter-seconds after which a bridge is forgotten: 180 seconds.
BRIDGE_TICKS = 720

;; The number is not a socket's that a program can choose, or a socket's at all.
ERROR_BAD_SOCKET = 772

;; The lookup was stopped by <CancelLookup>.
ERROR_LOOKUP_CANCELLED = 1033

;; The socket is not one for transactions.
ERROR_BAD_TRANSACTION_SOCKET = 1282

;; The request was cancelled.
ERROR_REQUEST_CANCELLED = 1287

;; The socket was closed.
ERROR_SOCKET_CLOSED = 1289

;; No socket could be opened.
ERROR_NO_TRANSACTION_SOCKET = 1292

;; `ReadTimeHex`, of the Miscellaneous Tools: reads the clock.
TOOL_READ_TIME = 3331

;; Inherit: <Apple2gsSound:TOOL_SET_VECTOR>
TOOL_SET_VECTOR = 4099

;; The bit that drops the packet, in a count for <ReadPacketBuffer::ReadPacketBytes>.
READ_AND_DROP = 32768

;; The bit of a socket's entry in <SocketRoutines> for an open one.
SOCKET_IS_OPEN = 32768

;; The end of a list of buffers.
BUFFERS_END = 65535

;; The memory for the packets that wait.
PACKET_MEMORY = 14802944

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16580608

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

;; <CancelLookup>: the offset of the address of the lookup's list, 4 bytes.
LookupToCancel = $04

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

;; The address of a buffer that goes past the end of its bank, 3 bytes.
CopyPointer = $84

;; The same for a datagram.
DatagramBufferEntry = $84

;; The address of <GetPacketHeaders>'s buffer, 3 bytes.
HeadersPointer = $84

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

;; The page of the slot whose expansion ROM is at $C800.
SlotInUse = $07F8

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

;; What <EnterNetworkStack> keeps of the program's stack.
KeptStack = $10B4

;; How often <EnterNetworkStack> was called without <LeaveNetworkStack>.
StackDepth = $1155

;; The return address of the two.
StackReturn = $1157

;; The bytes in <KeptStack>, less 1.
KeptStackSize = $1159

;; The program's stack pointer, or 0 when it had room enough.
ProgramStack = $115B

;; The registers of the caller of <EnterNetworkStack>: A.
StackAccumulator = $115D

;; X.
StackX = $115F

;; Y.
StackY = $1161

;; The data bank, twice.
StackDataBank = $1163

;; The flags, twice.
StackFlags = $1165

;; The stack pointer that <GiveInterruptPackets> found.
InterruptedStack = $1169

;; The <StateRegister> that it found.
InterruptedState = $116B

;; Bit 7: the stack and page zero are in auxiliary memory.
AuxZeroPageState = $C016

;; Bit 7: page two of the screen stands for auxiliary memory.
Store80State = $C018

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

;; Turns the slots' expansion ROMs at $C800 off.
ExpansionRomOff = $CFFF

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

;; The first count of bytes that is too much for a datagram with its header.
DatagramMost = $D02D

;; What a bridge tells: the network's number, 8 for the bits of a node, and the bridge's node.
RoutingData = $D02F

;; The offset of the socket that <OpenSocket> chose last.
LastSocket = $D033

;; The routine of each socket: its address, its bank, and <SOCKET_IS_OPEN>.
SocketRoutines = $D035

;; The timer that forgets the bridge.
BridgeTimer = $D435

;; The list for a datagram with names.
NameDatagram = $D441

;; The start of a lookup: the kind and count, a number, and where the replies go.
LookupPacket = $D450

;; The address of the lookup's list, or 0.
LookupList = $D457

;; The buffers of a lookup.
LookupBuffers = $D45B

;; The names that are left in a packet.
ReplyNames = $D46F

;; The timer of a lookup.
LookupTimer = $D470

;; The first name of this node, 4 bytes, or 0.
OwnNames = $D480

;; The start of a reply: the kind and count, and the lookup's number.
ReplyPacket = $D484

;; The buffers of a reply.
ReplyBuffers = $D486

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

;; Not 0 after the start of the protocols. <CountTicks> does nothing before it.
ProtocolsStarted = $DE68

;; The low byte of the clock's seconds when <CountTicks> last compared the two. <StartNetwork> sets the second of
;; the minute, but then clears it with the lists before it.
LastSecond = $DE6A

;; The quarter-seconds that interrupts have counted since then.
ClockTicks = $DE6C

;; Inherit: <Apple2gsSlots:StartNextSlot>
StartNextSlot = $FABA

;; The low byte of the emulation mode's stack, which a program that runs in native mode keeps in auxiliary memory.
EmulationStack = $10100

;; The low byte of the auxiliary stack, which an interrupt keeps in auxiliary memory.
AuxiliaryStack = $10101

;; Inherit: <Apple2gsMonitor:ToolDispatcher>
ToolDispatcher = $E10000

;; Inherit: <Apple2gsFunctions:IncrementBusyVector>
IncrementBusyVector = $E10064

;; Inherit: <Apple2gsFunctions:DecrementBusyVector>
DecrementBusyVector = $E10068

;; Inherit: <Apple2gsToolbox:ReadTimeVector>
ReadTimeVector = $E1008C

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

;; The port that the network's line is on: 1 for the printer port, 2 for the modem port, and another number for none.
;; <Apple2gsFunctions:ResetDevices> sets it and <NetworkPort> from the settings of slots 1 and 2.
LinkPort = $E101C0

;; Inherit: <Apple2gsMonitor:NetworkPort>
NetworkPort = $E101C1

;; Inherit: <Apple2gsFunctions:SettingSlots>
SettingSlots = $E102E0

;; Inherit: <Apple2gsFunctions:ClockTime>
ClockTime = $E103E1

;; Inherit: <Apple2gsSlots:NetworkControlVector>
NetworkControlVector = $E11000

;; Inherit: <Apple2gsSlots:NetworkPascalVector>
NetworkPascalVector = $E11008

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

;; The jump to the slot page's `CallNetworkRoutine`, for a routine in <NetworkRoutine>. <PrepareNetwork> makes it, for
;; slot 1 or 2.
NetworkCallRoutine = $E11042

;; The same for its second entry, which goes to the routine in native mode.
NetworkCallNative = $E11046

;; What the network's part of the quarter-second interrupt calls last. It returns at once until a program changes it.
QuarterSecondHook = $E1104A

;; SendDatagram, call $0D: sends a datagram.
;; In: CallList = the list
;; Out: A = 16 bits wide
SendDatagram = $FDD8F0

;; Looks whether a number can be a socket's.
;; In: A = the number, in the low byte
;; Out: A = the number, or <ERROR_BAD_SOCKET>, carry = set for 0 and $FF, which are not
CheckSocket = $FDD92A

;; Sends a datagram: with the short header to a node of the own network, and with the long one through the bridge to
;; another.
;; In: X = the address of a list of <SendDatagram>, Y = its bank
;; Out: A = 0 or the error
SendDatagramOfList = $FDD93B

;; Adds bytes to a datagram's checksum.
;; In: SumPointer = the bytes, A = their count, SentSum = the sum
;; Out: SentSum = the new sum
AddToSum = $FDDA7F

;; OpenSocket, call $0B: opens a socket with a program's routine, or with 0 the next free one from <FIRST_ANY_SOCKET>
;; up.
;; In: CallList = the list
;; Out: A = 16 bits wide
OpenSocket = $FDDA9E

;; CloseSocket, call $0C.
;; In: CallList = the list
;; Out: A = 16 bits wide
CloseSocket = $FDDB06

;; Finds the routine of a socket.
;; In: A = the socket
;; Out: X = the routine's address, Y = its bank in the low byte, zero = set when the socket is not open
FindSocket = $FDDB27

;; Reads bytes of a packet to the network's memory. A packet that is too short is dropped.
;; In: A = the count of bytes, X = the address in bank $E1
;; Out: carry = set for an error
ReadHeaderBytes = $FDDB41

;; Drops the packet, with what is left of it. The widths of the registers stay as they were.
DropRest = $FDDB51

;; Takes a datagram with the short header, from the own network. Far: a jsl calls it.
;; In: PacketEntry = the packet
ReceiveShortDatagram = $FDDB58

;; Takes a datagram with the long header, for this node or for all. Far: a jsl calls it.
;; In: PacketEntry = the packet
;; Entry:
;;   GiveToSocket = gives a datagram to its socket's routine, for <ReceiveShortDatagram>
;;   DropDatagram = drops it
ReceiveLongDatagram = $FDDB9F

.scope ReceiveLongDatagram

;; Goes to the socket's routine.
GiveToSocket = $FDDBE4

;; Drops it.
DropDatagram = $FDDC08

.endscope


;; Makes $E1 the data bank, keeps the nodes of a packet, and compares the length in the datagram's header with the count
;; of bytes that came.
;; In: PacketEntry = the packet
;; Out: zero = clear when they differ
CheckLength = $FDDC0C

;; Takes a datagram for socket 1: a bridge tells the number of this network. Far: a jsl calls it.
ReceiveRouting = $FDDC28

;; Forgets the bridge when it has not told of itself for <BRIDGE_TICKS>: a timer's routine. Far: a jsl calls it.
ForgetBridge = $FDDC86

;; RegisterName, call $0E: gives a socket a name, after a look on the network that nobody has it.
;; In: CallList = the list
;; Out: A = 16 bits wide
RegisterName = $FDDC96

;; Looks whether a string has 1 to 32 letters.
;; In: NamePointer = the name, Y = the string's offset, A = 8 bits wide, X = 8 bits wide
;; Out: carry = set when it has not, A = the string's length
CheckString = $FDDCF7

;; Looks at the lengths of a name's three strings. The zone may be empty.
;; In: NamePointer = the name
;; Out: carry = set when one is wrong, A = 8 bits wide, X = 8 bits wide
CheckStrings = $FDDD03

;; Looks whether a name is one for a socket of this node: its zone has to be "*".
;; In: NamePointer = the name
;; Out: carry = set when it is not
CheckName = $FDDD22

;; Ends a lookup of a name whose strings are not good.
RefuseName = $FDDD3C

;; LookupName, call $10: finds the sockets with a name, on the network.
;; In: CallList = the list
;; Out: A = 16 bits wide
;; Entry:
;;   ConfirmName = ConfirmName, call $11: asks a node whether a socket has a name
;;   StartLookup = the look for <RegisterName>
LookUpName = $FDDD43

.scope LookUpName

;; The entry of call $11.
ConfirmName = $FDDD48

;; Starts the lookup, one at a time.
StartLookup = $FDDD62

.endscope


;; Sends a lookup again when its time is up, or ends it after the last time: a timer's routine. Far: a jsl calls it.
;; Entry:
;;   EndLookup = ends it with the result in A
;;   RunNameCompletion = runs the program's routine
TimeLookup = $FDDD9E

.scope TimeLookup

;; Sets the result, and stops the timer.
EndLookup = $FDDDF7

;; Runs the program's routine.
RunNameCompletion = $FDDE13

.endscope


;; Sends the lookup, and starts the timer for the next.
;; In: CallList = the list, A = 8 bits wide, X = 8 bits wide
;; Out: A = 8 bits wide, X = 8 bits wide
SendLookup = $FDDE2E

;; Takes a datagram for socket 2: another node's lookup, or the replies to this one's. Far: a jsl calls it.
;; Entry:
;;   LeaveNames = drops the packet and puts page zero back
ReceiveNames = $FDDEF9

.scope ReceiveNames

;; Drops the packet.
LeaveNames = $FDDF37

.endscope


;; Finds the end of a name in a packet, from the address before it.
;; In: NamePointer = the name's address, 5 bytes
;; Entry:
;;   FindNameEnd = finds the end of the name at <NamePointer> + Y
;;   SkipStrings = skips the count of strings that X has
;; Out: A = the offset of what follows
FindTupleEnd = $FDE038

.scope FindTupleEnd

;; Goes past three strings.
FindNameEnd = $FDE03A

;; Goes past a string.
SkipStrings = $FDE03C

.endscope


;; Puts a name in <OwnNames>, with a number that no other name of the same socket has.
;; In: CallList = the list of <RegisterName>
;; Out: A = in ROM 03 0 or the error
AddName = $FDE045

;; Finds a name in <OwnNames>. Small letters are to be the same as capitals, but ROM 00 compares them with the wrong
;; bytes.
;; In: NamePointer = the name
;; Out: NameEntry = its entry, zero = set when there is none
FindOwnName = $FDE0CF

;; RemoveName, call $0F: takes a name of this node away.
;; In: CallList = the list
;; Out: A = 16 bits wide
RemoveName = $FDE152

;; Answers another node's lookup with the names of this node that match.
;; In: NamePointer = the packet
;; Out: A = 8 bits wide, X = 8 bits wide
AnswerLookup = $FDE1C7

;; Sends the names that <AnswerLookup> found to the address in the lookup.
;; In: NamePointer = the packet, ReplyOffset = the end of the reply's buffers
;; Out: A = 16 bits wide, X = 8 bits wide
SendNames = $FDE282

;; Starts a new reply, without names.
EmptyReply = $FDE2C2

;; Compares a string of a lookup with one of an own name, and goes to the next strings. "=" matches any.
;; In: LookupOffset = the string in the packet, EntryOffset = the one in the entry
;; Out: zero = set when they match, A = 16 bits wide, X = 8 bits wide
MatchString = $FDE2CC

;; NBPKill, call $46: stops a lookup of names before its end, with <ERROR_LOOKUP_CANCELLED>.
;; In: CallList = the list, with the address of the lookup's list at <LookupToCancel>
;; Out: A = 16 bits wide
CancelLookup = $FDE31A

;; Starts the protocols of the datagrams and the names: clears their memory, attaches the datagrams, opens sockets 1 and
;; 2, and asks the bridges for the network's number.
;; In: CallList = the list of <StartNetwork>
StartDatagrams = $FDE359

;; <OpenSocket>'s list for socket 1, where the bridges tell of themselves.
OpenRoutingList = $FDE3D3

;; <OpenSocket>'s list for <SOCKET_NAMES>.
OpenNamesList = $FDE3DC

;; LAPWrite's list for the question for the bridges.
AskBridgesList = $FDE3E5

;; Its buffers.
AskBridgesBuffers = $FDE3EF

;; The datagram with the question: from socket 1 to socket 1, of kind 5, with one byte of 1.
AskBridges = $FDE3F7

;; The entries of the network's code: the jump to <PrepareNetwork>, which the start of the machine calls, and what
;; follows it.
;; Entry:
;;   ResetEntry = the same for <ResetNetwork>, which Control-Reset calls
NetworkEntries = $FDE3FD

.scope NetworkEntries

;; The entry for Control-Reset.
ResetEntry = $FDE400

.endscope


;; The calls: for each number the address of its routine with its bank, and the bytes of page zero from <PreviousEntry>
;; on that it uses. <CallNetwork> keeps the 8 bytes before them for each call. The calls that are 0 here are in the code
;; that AppleShare's software loads.
CallTable = $FDE403

;; The two calls that stop what another call has started, from $45 on, as <CallTable> has the rest.
CancelCalls = $FDE46B

;; Makes one of the network's calls, as <CallTable> has them. It keeps the part of page zero that the call uses, and
;; waits for the end of a call that is not to go on alone.
;; In: X = the list's address, Y = its bank
;; Out: A = 0 or <NETWORK_ERROR> in both bytes, carry = set for an error
;; The data bank stays as it was.
;; Keeps: D
CallNetwork = $FDE473

;; Ends a call that the table does not have.
ReportUnknownCall = $FDE532

;; Goes to the call's routine, which returns with an rtl.
RunCall = $FDE540

;; <CallNetwork> for the jump at <NetworkCallVector>.
;; In: X = the list's address, Y = its bank
;; Out: A = 0 or <NETWORK_ERROR> in both bytes, carry = set for an error
CallNetworkFar = $FDE543

;; <PushZeroBytes> for bytes of bank $E1.
;; In: A = the count of bytes, X = the first
PushSlowBytes = $FDE547

;; Keeps bytes of page zero, or of what is at that address in bank 0, at <NetworkStack>.
;; In: A = the count of bytes, X = the first
;; Entry:
;;   PushBytes = overflow is set for bytes of bank $E1
;; Out: A = 16 bits wide, X = 16 bits wide
PushZeroBytes = $FDE54B

.scope PushZeroBytes

;; The entry with overflow for the bank.
PushBytes = $FDE54C

.endscope


;; <PullZeroBytes> for bytes of bank $E1.
;; In: A = the count of bytes, Y = the first
PullSlowBytes = $FDE56E

;; Puts back bytes that <PushZeroBytes> kept.
;; In: A = the count of bytes, Y = the first
;; Entry:
;;   PullBytes = overflow is set for bytes of bank $E1
;; Out: A = 16 bits wide, X = 16 bits wide
PullZeroBytes = $FDE572

.scope PullZeroBytes

;; The entry with overflow for the bank.
PullBytes = $FDE573

.endscope


;; Makes the network's memory ready for its first call: <NetworkStack>, <CallVectors>, <StartList> and the jumps at
;; $E11000. The network itself starts with call 1. It is far in ROM 03 alone, where a jsl gets to it.
;; The data bank and the widths of the registers stay as they were.
PrepareNetwork = $FDE594

;; The jump that <PrepareNetwork> puts at <NetworkPacketVector>.
PacketJump = $FDE641

;; The first of the jumps at $E11000. The first two return until AppleShare's software puts its code there.
NetworkVectors = $FDE645

;; Makes $E1 the data bank, with the fast speed, and bank 2 of its language card RAM to read and write.
;; Out: A = 8 bits wide, X = 8 bits wide
EnterNetworkMemory = $FDE665

;; Puts the speed and the state back that <EnterNetworkMemory> kept.
;; Out: A = 8 bits wide, X = 8 bits wide
LeaveNetworkMemory = $FDE683

;; Has the network's protocols start again after Control-Reset, by the jump at <NetworkResetVector>. Far: a jsl calls
;; it.
;; The data bank and the widths of the registers stay as they were.
ResetNetwork = $FDE692

;; Calls a routine for each entry of a list, until it returns with carry set.
;; The stack has the address of the list's head less Y, and then the routine; <WalkList> takes both. The routine gets
;; the entry in <ThisEntry>, the one before it in <PreviousEntry> and the one after it in <NextEntry>, and may take the
;; entry out of the list with <UnlinkEntry>.
;; In: Y = the offset of the link in an entry
;; Out: Y = the offset
WalkList = $FDE6A3

;; Takes <ThisEntry> out of its list. The entry before it is then <ThisEntry>.
;; In: Y = the offset of the link
;; Keeps: Y
UnlinkEntry = $FDE6FB

;; <UnlinkEntry> for a jsl. Nothing in the ROM calls it.
;; In: Y = the offset of the link
UnlinkEntryFar = $FDE733

;; Keeps <ThisEntry> in <WalkGuards>, where the changes of a list correct it while a program's routine runs.
GuardWalk = $FDE737

;; Takes <ThisEntry> back, with <NextEntry>.
;; In: Y = the offset of the link
;; Keeps: Y
UnguardWalk = $FDE74C

;; Puts an entry first in a list.
;; The stack has the address of the list's head less Y, and then the entry's address with its bank; <LinkEntry> takes
;; both.
;; In: Y = the offset of the link in an entry
LinkEntry = $FDE76D

;; Finds the entry of a list whose fields match, and makes it the call's list. Its fields start at offset 8.
;; The stack has the address of the list's head less Y, and then the table that says for each field what it has to
;; match; <FindEntry> takes both. A byte of the table is an offset in <FieldSource>, or 0 for a field that may have any
;; value. From a byte with <FIELD_IN_HEADER> on, the bytes are offsets in <TransactionHeader>. <FIELDS_END> ends the
;; table.
;; In: Y = the offset of the link in an entry
;; Out: CallList = the entry, zero = set when there is none
FindEntry = $FDE7B1

;; Copies fields to <ThisEntry>, from where a table for <FindEntry> says. <OtherEntry> has the table's address less 8.
;; Entry:
;;   MatchFields = compares them, for <WalkList>, when <CopyingFields> is 0
;; Out: carry = set for an entry that matches
CopyFields = $FDE7D5

.scope CopyFields

;; <WalkList>'s routine: compares, when <CopyingFields> is 0.
MatchFields = $FDE7DC

.endscope


;; SendATPReq, call $12: sends a request for a transaction, and gets the responses.
;; In: CallList = the list
SendRequest = $FDE81E

;; Takes a datagram for a socket that <SendRequest> opened: a response. Far: a jsl calls it.
;; In: PacketEntry = the header, <PacketHeader>
;; Entry:
;;   LeaveListener = puts page zero back, for <ReceiveRequest>
ReceiveResponse = $FDE88A

.scope ReceiveResponse

;; Puts page zero back.
LeaveListener = $FDE8DB

.endscope


;; Ends the first part of a call that waits for a packet or a timer: the result says that it is busy. It returns with
;; the call's own rtl.
MarkBusy = $FDE942

;; Ends a call: sets the result, lets the network's work go on, and runs the program's routine. Far: a jsl calls it.
;; In: A = the result, CallList = the list
;; Entry:
;;   RunCompletion = the result is in the list already
EndCall = $FDE947

.scope EndCall

;; Runs the program's routine when the call goes on alone and is not busy.
RunCompletion = $FDE958

.endscope


;; Runs a program's routine if the list has one. <ThisEntry> stays, or becomes the entry before it when the routine
;; takes it out of its list. Far: a jsl calls it.
;; In: Y = the offset of the routine's address in the list, CallList = the list
RunListRoutine = $FDE966

;; Runs the routine at <NetworkRoutine>: in emulation mode when it is in bank 0, on the stack that the program's
;; emulation mode had, and else in native mode with 16-bit registers. Far: a jsl calls it.
;; The data bank stays as it was.
RunRoutine = $FDE98A

;; Sends a request, or sends it again, and starts its time.
;; In: CallList = the list of <SendRequest>
;; Entry:
;;   SendControl = sends a packet with the kind in A, for <CompleteRequest>
;; Out: A = 8 bits wide, X = 8 bits wide
SendRequestPacket = $FDE9B7

.scope SendRequestPacket

;; Sends the packet with the kind in A.
SendControl = $FDE9C9

.endscope


;; CancelATPReq, call $13: ends a request. The request's own result is then <ERROR_REQUEST_CANCELLED>.
;; In: CallList = the list
CancelRequest = $FDE9EC

;; Ends a request: takes it out of its list, sends the release when the transaction is to happen exactly once, and
;; closes the socket. Far: a jsl calls it.
;; In: A = the result, CallList = the request's list
CompleteRequest = $FDEA20

;; Closes a request's socket, sets its result and runs the program's routine. Far: a jsl calls it.
;; In: A = the result, CallList = the request's list
EndRequest = $FDEA47

;; Takes the call's list out of a list of lists.
;; The stack has the address of the head less Y, which <RemoveEntry> takes.
;; In: Y = the offset of the link
;; Out: A = 0 when it was not there, zero = set then
RemoveEntry = $FDEA5C

;; <RemoveEntry>'s routine for <WalkList>.
;; Out: carry = set for the entry
RemoveIfSame = $FDEA70

;; Counts the time that has gone by for the requests and the transactions.
;; In: ElapsedTicks = the quarter-seconds
TimeTransactions = $FDEA86

;; Counts a transaction's time, for <WalkList>. At its end the transaction is forgotten, and a response that waited for
;; the release fails.
;; Out: carry = clear
TimeTransaction = $FDEA9F

;; Counts a request's time, for <WalkList>. At its end the request is sent again, or fails after the last time.
;; Out: carry = clear
TimeRequest = $FDEAD3

;; SendATPResp, call $17: sends the responses to a request.
;; In: CallList = the list
SendResponse = $FDEB0D

;; Sends the responses that the list says are wanted.
;; In: CallList = the list of <SendResponse>
;; Out: A = 0 or the error, 16 bits wide; with nothing to send only its low byte is 0
SendWanted = $FDEB3D

;; Finds the transaction that a response belongs to, gives it the list, and starts its 30 seconds.
;; In: CallList = the list of <SendResponse>
;; Out: zero = set when there is none
FindTransactionOfList = $FDEB47

;; Sends responses, up to the first that gives an error.
;; In: A = a bit for each to send, CallList = the list of <SendResponse>
;; Out: A = 0 or the error, 16 bits wide; with nothing to send only its low byte is 0
SendResponses = $FDEB81

;; OpenATPSocket, call $14: opens a socket that takes requests.
;; In: CallList = the list
OpenResponder = $FDEBE3

;; CloseATPSocket, call $15: closes such a socket, and ends the calls that wait on it.
;; In: CallList = the list
CloseResponder = $FDEC05

;; Ends a <ListenForRequest> on the socket that closes, for <WalkList>.
;; Entry:
;;   EndClosed = ends the call, for <CloseIfResponding>
;; Out: carry = clear
CloseIfListening = $FDEC3E

.scope CloseIfListening

;; Ends the call with <ERROR_SOCKET_CLOSED>.
EndClosed = $FDEC5A

.endscope


;; Forgets a transaction on the socket that closes, for <WalkList>, and ends its <SendResponse>.
;; Out: carry = clear
CloseIfResponding = $FDEC66

;; RelATPCB, call $19: forgets a transaction, as when the release comes. A response that waits ends with an error.
;; In: CallList = the list
ReleaseTransaction = $FDEC90

;; GetATPReq, call $16: waits for a request on a socket that <OpenResponder> opened.
;; In: CallList = the list
ListenForRequest = $FDECC8

;; Takes a datagram for a socket that <OpenResponder> opened: a request or a release. Far: a jsl calls it.
;; In: PacketEntry = the header, <PacketHeader>
ReceiveRequest = $FDECEB

;; Takes the call's list, which is a transaction, out of <Transactions>, and frees it.
;; Entry:
;;   FreeTransaction = only frees it, for <TimeTransaction>, which takes it out of the list itself
;; Out: CallList = the list that it had, zero = set for none
ForgetTransaction = $FDED67

.scope ForgetTransaction

;; Frees the call's list, a transaction.
FreeTransaction = $FDED72

.endscope


;; Ends a program's call from <ReceiveRequest>, with the result in <PacketError>.
EndReceived = $FDED81

;; Gives a new request to the program that waits for one, and keeps it as a transaction when it is to happen exactly
;; once.
;; In: TransactionHeader = the request's header, FieldSource = the datagram's
TakeRequest = $FDED8F

;; Copies what says which request it is to a list or a transaction.
;; The stack has the address and the bank, which <CopyRequestFields> takes.
CopyRequestFields = $FDEE17

;; Finds the transaction that a packet belongs to.
;; Out: CallList = the transaction, A = 8 bits wide, zero = set when there is none
FindTransaction = $FDEE2E

;; Goes from a transaction to the list of its <SendResponse>.
;; In: CallList = the transaction
;; Out: CallList = the list, zero = set when it has none
TakeTransactionList = $FDEE3F

;; Puts the responses that the other end no longer asks for in the list, and runs the program's routine for them.
;; In: A = a bit for each response, CallList = the list of <SendResponse>
ReportArrived = $FDEE53

;; Puts a transaction's memory first in <FreeTransactions>.
;; In: OtherEntry = its address
FreeEntry = $FDEE60

;; Makes <FreeTransactions> of all the memory for transactions.
FreeAllTransactions = $FDEE7A

;; Takes memory for a transaction.
;; Out: OtherEntry = its address, zero = set when there is none
TakeFreeEntry = $FDEE9F

;; <TakeFreeEntry>'s routine for <WalkList>.
;; Out: carry = set
TakeFirstEntry = $FDEEB6

;; InstallTimer, call 4: waits for some quarter-seconds.
;; In: CallList = the list
StartTimer = $FDEEC3

;; RemoveTimer, call 5: stops a timer without its end. In ROM 03 also CancelTimer, call $45, which runs its routine too.
;; In: CallList = the list
StopTimer = $FDEEEA

;; Counts the time that has gone by, for the timers and the transactions.
;; In: A = the quarter-seconds, in the low byte
CountTicks = $FDEF1E

;; Counts a timer's time, for <WalkList>, and ends the call at its end.
;; Out: carry = clear
TimeTimer = $FDEF92

;; Opens a socket for transactions.
;; In: A = the socket or 0 for any, X = its routine, Y = the routine's bank
;; Out: A = 0 or <ERROR_NO_TRANSACTION_SOCKET>, X = the socket, zero = clear for an error
OpenTransactionSocket = $FDEFC5

;; Makes a call with <WorkList>.
;; Out: A = its result, X = the socket in the list, zero = set for no error
CallWithWorkList = $FDEFDE

;; Closes a socket.
;; In: A = the socket
;; Out: A = 0 or <ERROR_BAD_TRANSACTION_SOCKET>, zero = clear for an error
CloseTransactionSocket = $FDEFF4

;; Init, call 1: starts the network's protocols.
;; In: CallList = the list
;; Entry:
;;   StartProtocols = without the jump for Control-Reset, for <RestartNetwork>
StartNetwork = $FDF007

.scope StartNetwork

;; Starts the protocols.
StartProtocols = $FDF017

.endscope


;; The jump that <StartNetwork> puts at <NetworkResetVector>.
RestartJump = $FDF064

;; Starts the protocols again after Control-Reset, with <StartList>. Far: a jsl calls it.
RestartNetwork = $FDF068

;; Reads the first 8 bytes of a datagram's data to <TransactionHeader>.
;; Out: A = the error, zero = set for none
ReadTransactionHeader = $FDF095

;; Reads the rest of a packet into the buffer that an entry of the list's buffers says, with its header's four bytes for
;; the user.
;; In: A = the entry's offset, Y = the offset of the buffers' address in the list
;; Entry:
;;   ReadIntoBuffer = <BufferEntry> has the entry's address
;; Out: A = <PacketError>, zero = set for no error
ReadIntoResponseBuffer = $FDF0A4

.scope ReadIntoResponseBuffer

;; Reads into <BufferEntry>.
ReadIntoBuffer = $FDF0B3

.endscope


;; Sends a packet of a transaction, with <TransactionHeader>.
;; In: A = <SEND_REQUEST_BUFFER> for a request, whose buffer is <BufferEntry>'s, or the offset of a response's entry in
;;   the list's buffers
;; In: CallList = the list, TransactionHeader = the kind and the responses' bits or number
;; Out: A = 8 bits wide, X = 8 bits wide
SendTransactionPacket = $FDF110

;; Looks whether a socket is one that <OpenResponder> opened.
;; In: A = the socket
;; Out: zero = set when it is one, A = <ERROR_BAD_TRANSACTION_SOCKET> when it is not
CheckResponder = $FDF1B2

;; Boot, call 6: starts the machine from the network. It looks for the server <StartServerName>, and reads its blocks to
;; $0800 until the server says that one was the last. A dot on the second line shows each block. When no
;; server answers, the machine tries the next slot.
StartFromNetwork = $FDF1CA

;; The lists of the calls that start the machine from the network, which <PrepareNetwork> copies to <StartList>.
StartLists = $FDF276

;; What <StartNetwork> copies to <ReadHeaderList>: ReadBuffer for <TransactionHeader>.
ReadHeaderStart = $FDF2D9

;; For <FindEntry> on <Requests>: the request that a response is for. Its socket is the datagram's, its other end's node
;; and socket are the sender's, and the numbers are the same. The network may be another.
ResponseFields = $FDF2E6

;; The transaction that a request or a release is for. The network counts too.
TransactionFields = $FDF2EE

;; The listener for a request: its socket alone.
ListenFields = $FDF2F6

;; The request that <CancelRequest> gets the number of, at offset 4.
CancelFields = $FDF2F8

;; The transaction of a <SendResponse>, whose list has its fields at the same offsets.
ResponseListFields = $FDF300

;; The same table as <ReleaseFields>. Nothing uses it.
SpareFields = $FDF308

;; The transaction that <ReleaseTransaction> gets, whose list has the fields from offset 4 on.
ReleaseFields = $FDF310

;; The bit of each response.
ResponseBits = $FDF318

;; The bits of the responses below each number.
LowResponses = $FDF320

;; The name of the server that starts the machine: any object of the type "Apple //gs", in the own zone.
StartServerName = $FDF329

;; Ends a call of the link: makes a result of the error's low byte, and sets it. Far: a jsl calls it.
;; The stack has the caller's flags.
;; In: A = 0 or the error's low byte
;; Entry:
;;   SetLinkResult = A is the result, and the flags are on the stack
;;   SetResult = A is the result, 16 bits wide
EndLinkCall = $FDF338

.scope EndLinkCall

;; Sets a whole result.
SetLinkResult = $FDF343

;; Sets it, with 16-bit registers.
SetResult = $FDF344

.endscope


;; LAPWrite, call 7: sends a packet to a node of the network's own cable.
;; In: CallList = the list
;; Out: A = 16 bits wide
WriteLink = $FDF34A

;; GetInfo, call 2: tells about the network and the firmware.
;; In: CallList = the list
;; Out: A = 16 bits wide
GetNetworkInfo = $FDF380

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
StartLink = $FDF3C5

.scope StartLink

;; Starts the port, if the network has one.
StartPort = $FDF3EE

.endscope


;; What <StartLink> writes to the serial chip: numbers of registers with their values, and two commands.
LinkRegisters = $FDF52D

;; Empties the queue of the packets, and clears the memory of <EnterNetworkStack>.
;; The data bank is $E1. The widths of the registers stay as they were.
EmptyPacketQueue = $FDF54B

;; Asks the network whether a node has a number, with 20 calls of <SendPacket>, or 120 for a server's, each with
;; <LINK_TRIES> tries.
;; In: A = the number
;; Out: carry = set when one has it
TryNode = $FDF57F

;; Makes the next of the random numbers.
;; Out: RandomNumber = the number
;; Keeps: X, Y
NextRandomNumber = $FDF5B3

;; ReadBuffer, call 8: copies the next bytes of the packet that a protocol's routine was called for. With carry set it
;; takes the registers, and with carry clear the call's list.
;; In: A = the count of bytes with <READ_AND_DROP>, X = the address, Y = its bank
;; Entry:
;;   ReadPacketBytes = the part for carry set
;; Out: A = 0 or the error's low byte (with carry set), X = the count of bytes that were there; without a packet X is
;; the count asked for
ReadPacketBuffer = $FDF5D6

.scope ReadPacketBuffer

;; The part for the registers.
ReadPacketBytes = $FDF60A

.endscope


;; GetGlobal, call 3: copies the first 16 bytes of the packet and its length, and leaves the packet as it was. In ROM 00
;; and ROM 01 it does not return: it pulls its flags twice, and the second time takes a byte of the return address. ROM
;; 03 copies <PacketHeader>, with the length after it.
;; In: CallList = the list
GetPacketHeaders = $FDF6B7

;; AttachProt, call 9: gives a kind of packet a routine. With carry set it takes the registers, and with carry clear the
;; call's list.
;; In: A = the kind or <ANY_PROTOCOL>, X = the routine's address, Y = its bank
;; Entry:
;;   AttachRoutine = the part for carry set
;; Out: A = 0 or the error in its low byte alone (with carry set)
AttachProtocol = $FDF6F7

.scope AttachProtocol

;; The part for the registers.
AttachRoutine = $FDF712

;; Takes the place.
SetPlace = $FDF749

.endscope


;; Finds a kind of packet in <ProtocolKinds>.
;; In: A = the kind
;; Out: X = its offset, carry = set when it is there, FreeProtocol = the offset of a free place or $FFFF
FindProtocol = $FDF763

;; RemoveProt, call $0A: takes a kind of packet's routine away.
;; In: CallList = the list
;; Out: A = 16 bits wide
DetachProtocol = $FDF781

;; Keeps the 16 bytes of page zero that the link uses in an interrupt.
;; The widths of the registers stay as they were.
;; Keeps: X
KeepLinkPage = $FDF7C5

;; Puts back what <KeepLinkPage> kept.
;; The widths of the registers stay as they were.
;; Keeps: X
RestoreLinkPage = $FDF7D5

;; Puts bank 2 of the language card's RAM in place, to read and write, and leaves <StateRegister> on the stack.
EnterLinkMemory = $FDF7E5

;; Puts <StateRegister> back from the stack.
LeaveLinkMemory = $FDF7F2

;; Takes the interrupt of the port with the network, whose first two bytes the interrupt handler has read. It answers a
;; node that asks for this number or wants to send, takes the packet, and gives it to its protocol. Far: a jsl calls it.
;; In: NetworkData = the packet's two first bytes: the node it is for, and the node that sends it
;; Out: A = 8 bits wide, carry = clear
HandleLinkInterrupt = $FDF7F9

;; Gives the packets to the protocols in an interrupt, with the main memory's stack and page zero, and
;; bank 2 of the language card's RAM.
;; Out: A = 8 bits wide, X = 16 bits wide
GiveInterruptPackets = $FDF8A7

;; Takes the interrupt of the quarter-second timer: counts the time and gives the packets that wait to their protocols,
;; unless a program forbids it. Far: a jsl calls it.
;; Out: carry = clear
HandleQuarterSecond = $FDF923

;; Keeps the interrupt handler's memory in bank $E1, so that another interrupt can come. The handler sees none before
;; it.
KeepInterruptState = $FDF97D

;; Puts back what <KeepInterruptState> kept.
RestoreInterruptState = $FDF999

;; <HoldNetworkWork> for the jump at <NetworkEnterVector>. Far: a jsl calls it.
ForbidNetworkWork = $FDF9B0

;; <ReleaseNetworkWork> for the jump at <NetworkLeaveVector>. Far: a jsl calls it.
PermitNetworkWork = $FDF9B4

;; Has the interrupts leave the packets and the time for later, until <ReleaseNetworkWork>. The two nest.
;; Keeps: A, X, Y
HoldNetworkWork = $FDF9B8

;; Ends one <HoldNetworkWork>. After the last it does the work that waits: the packets first, and then the
;; time. In ROM 03 the time that waits goes before the packets.
;; Keeps: A, X
ReleaseNetworkWork = $FDF9E0

;; Reads a packet from the serial chip: its header, then the bytes of its data into the buffer, or the end of one
;; without data.
;; Out: PacketStored = not 0 for a packet with data, ClearToSend = not 0 for a node that is ready for one, LineError =
;;   the error
ReceivePacket = $FDFA52

;; Reads a byte from the serial chip and adds it to <DatagramSum>, or with carry set only reads it. With carry clear it
;; goes on until the packet ends.
;; In: carry = clear to read the rest to <PacketPointer>, from Y on
;; Entry:
;;   ReadLineByte = the entry for all others
;;   WrapSum = goes on after a bit went out of the sum's top
;; Out: A = the byte, carry = set while the packet goes on, LineError = its errors
ReadLine = $FDFAEB

.scope ReadLine

;; Puts the bit from the top of the sum at its end.
WrapSum = $FDFAEB

;; Waits for the next byte.
ReadLineByte = $FDFAF2

.endscope


;; Sends a packet, or asks for a node's number. It waits for a quiet line, for a random time that grows with the
;; collisions, and asks the other node first. It does not wait for an answer when the packet is for all.
;; In: PacketTo = the node, PacketKind = the kind or <LINK_ENQUIRY>, SendBuffers = the buffers' list
;; Entry:
;;   WaitTime = returns: an rts that <SendPacket> calls to pass time
;; Out: A = 0 or the error's low byte, or <NodeSeen> for an answered <LINK_ENQUIRY>
SendPacket = $FDFB53

.scope SendPacket

;; An rts that is called to pass time.
WaitTime = $FDFC66

.endscope


;; Sends a packet of the link's own: three bytes.
;; In: A = the kind, X = the node
SendControlPacket = $FDFC67

;; Sends a packet of the link's own as an answer: without the pulse and the wait of <StartFrame>.
;; In: A = the kind, X = the node
SendAnswerPacket = $FDFC77

;; Turns the port's driver on, and starts a frame with its flags and the first byte.
;; In: X = the node, the first byte
StartFrame = $FDFCA7

;; Waits until the serial chip takes a byte, and sends it.
;; In: X = the byte
SendByte = $FDFCD8

;; Counts the bits that are set.
;; In: A = the byte
;; Out: carry = set for 2 or more, zero = set for 2
CountBits = $FDFCE2

;; Waits while the line is quiet.
;; In: Y = how long
;; Out: carry = set as soon as it is not
WatchLine = $FDFCF3

;; Sends a packet with its data.
;; In: SendBuffers = the buffers' list
;; Entry:
;;   EndFrame = sends the last byte, in X, and ends the frame
SendDataPacket = $FDFD11

.scope SendDataPacket

;; Sends the last byte, and has the chip add the check bytes and the flag.
EndFrame = $FDFD8F

.endscope


;; Has the serial chip wait for the next packet, and interrupt when it comes.
;; Keeps: X, Y
StartReceiver = $FDFDBA

;; Puts the packet that <ReceivePacket> read in the queue: its length, what is left of its checksum, and its header.
;; Then it finds room for the next one.
;; In: Y = the end of the data
;; Entry:
;;   FindRoom = finds room, for <DropPacket>
;; Out: A = 8 bits wide
StorePacket = $FDFDCC

.scope StorePacket

;; Finds room for the next packet.
FindRoom = $FDFE18

.endscope


;; Takes the first packet out of the queue.
DropPacket = $FDFE51

;; <GivePackets> for the jump at <NetworkPacketVector>, on the network's stack. It keeps the slot whose expansion ROM a
;; program has at $C800. Far: a jsl calls it.
GivePacketsFar = $FDFE68

;; Calls <GivePackets> between <EnterNetworkStack> and <LeaveNetworkStack>.
GivePacketsOnStack = $FDFE8A

;; Makes room for the network's work on the stack: when the stack is below <LOW_STACK>, keeps what is on it from there
;; up in bank $E1, and starts again at <LOW_STACK>. The calls nest, and the first does the work.
;; Entry:
;;   Return = goes back to the caller of this routine or of <LeaveNetworkStack>
;; Keeps: A, X, Y
EnterNetworkStack = $FDFE95

.scope EnterNetworkStack

;; Returns with all registers as they were.
Return = $FDFEEF

.endscope


;; Ends one <EnterNetworkStack>. The last puts the program's stack back.
;; Keeps: A, X, Y
LeaveNetworkStack = $FDFF0D

;; Gives each packet in the queue to its protocol's routine, unless the work is held. The routine takes the packet out.
;; Far: a jsl calls it.
GivePackets = $FDFF4D

