; retrocore: style=strict
;; Constants and names of the AppleTalk code.

; The machine.

.if ROM_VERSION = 3
;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FD0000
.else
;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FF0000
.endif

;; The bank of the network's memory: the language card's bank 2 from $D000, the packets from $E000, and less than two
;; pages at $1000.
NETWORK_BANK = $E10000

;; Inherit: <Apple2gsMonitor:SpeedRegister>
SpeedRegister = $C036

;; Inherit: <Apple2gsMonitor:SPEED_FAST>
SPEED_FAST = %10000000

;; Inherit: <Apple2gsMonitor:MegaInterruptEnable>
MegaInterruptEnable = $C041

;; The bit of <MegaInterruptEnable> that has the Mega II count the movement of its mouse inputs.
MOUSE_COUNTS = %00000001

;; The Mega II's count of the changes of one mouse input; the byte before it has the other's. The link reads it to see
;; whether something moves on the network's line: it takes a second read of 0 as quiet, so a read clears the count.
MouseDeltaY = $C045

;; Inherit: <Apple2gsFunctions:MegaInterruptsOff>
MegaInterruptsOff = $C047

;; Inherit: <Apple2gsMonitor:StateRegister>
StateRegister = $C068

.if ROM_VERSION = 3
;; The bit of <StateRegister> that writes auxiliary memory from $0200 to $BFFF.
WRITE_AUXILIARY = %00010000

;; The bit that reads it.
READ_AUXILIARY = %00100000

;; Bit 7: the stack and page zero are in auxiliary memory.
AuxZeroPageState = $C016

;; Bit 7: page two of the screen stands for auxiliary memory.
Store80State = $C018

;; The bit of <StateRegister> that has the ROM from $D000 on.
STATE_READ_ROM = %00001000

;; The bit that shows page two of the screen, or with <Store80State> stands for auxiliary memory.
STATE_PAGE_TWO = %01000000

;; Turns the slots' expansion ROMs at $C800 off.
ExpansionRomOff = $CFFF

;; The first slot's ROM.
FIRST_SLOT_ROM = $C100

;; The page of the slot whose expansion ROM is at $C800.
SlotInUse = $07F8

;; The low byte of the auxiliary stack, which an interrupt keeps in auxiliary memory.
AuxiliaryStack = $010101
.endif

;; Reads the ROM from $D000, and writes the language card's RAM after two reads.
RomReadRamWrite = $C081

;; Reads and writes the language card's RAM, with its bank 2, after two reads.
RamBank2 = $C083

;; The end of the emulation mode's stack.
STACK_END = $0200

;; Its page.
STACK_PAGE = $0100

;; The low byte of the emulation mode's stack, which a program that runs in native mode keeps in auxiliary memory.
EmulationStack = $010100

;; The high bit of a normal character on the screen.
ASCII_HIGH_BIT = %10000000

;; The columns of the screen.
LINE_WIDTH = 40

;; The second line of text page one.
TextLine = $0480

.if ROM_VERSION != 3
;; The high byte of slot 7's ROM page.
NETWORK_SLOT_PAGE = $C7
.endif

; The serial chip.

;; Inherit: <Apple2gsSelfTest:SccCommandB>
SccCommandB = $C038

;; Inherit: <Apple2gsFunctions:SccCommandA>
SccCommandA = $C039

;; Inherit: <Apple2gsFunctions:SCC_INTERRUPT_PENDING>
SCC_INTERRUPT_PENDING = 3

;; Inherit: <Apple2gsSerial:SCC_INTERRUPTS>
SCC_INTERRUPTS = 1

;; Inherit: <Apple2gsSerial:SCC_RECEIVE>
SCC_RECEIVE = 3

;; Inherit: <Apple2gsSerial:SCC_TRANSMIT>
SCC_TRANSMIT = 5

;; Inherit: <Apple2gsSerial:SCC_MASTER>
SCC_MASTER = 9

;; Inherit: <Apple2gsSerial:SCC_MASTER_ON>
SCC_MASTER_ON = %00001010

;; Inherit: <Apple2gsSerial:SCC_RECEIVED>
SCC_RECEIVED = %00000001

;; Inherit: <Apple2gsSerial:SCC_CAN_SEND>
SCC_CAN_SEND = %00000100

;; Inherit: <Apple2gsSerial:SCC_UNDERRUN>
SCC_UNDERRUN = %01000000

;; <SCC_MASTER>'s bits that reset channel B.
SCC_RESET_B = %01000000

;; <SCC_MASTER>'s bits that reset channel A.
SCC_RESET_A = %10000000

;; Register 6, written: the address of the packets that the chip takes, besides those for $FF.
SCC_ADDRESS = 6

;; <SCC_RECEIVE>'s value that stops receiving: bytes of 8 bits, and a look for the next flag.
SCC_RECEIVE_OFF = %11010000

;; <SCC_RECEIVE>'s value for the network: also receives, checks the packets, and takes those for <SCC_ADDRESS> and for
;; all.
SCC_LINK_RECEIVE = %11011101

;; <SCC_TRANSMIT>'s value with the port's driver off.
SCC_LINK_QUIET = %11100001

;; <SCC_TRANSMIT>'s value with the driver on, and nothing to send: the line gets ones.
SCC_LINK_DRIVER = %11100011

;; <SCC_TRANSMIT>'s value that sends.
SCC_LINK_SEND = %11101011

;; The command that has the chip interrupt for the next byte, with a register's number.
SCC_NEXT_INTERRUPT = %00100000

;; The command that clears the errors.
SCC_END_ERROR = %00110000

;; The command that starts the check bytes of what is sent.
SCC_START_SEND_CHECK = %10000000

;; The command that clears <SCC_UNDERRUN>, so that the chip sends the check bytes when it has no more bytes.
SCC_CLEAR_UNDERRUN = %11000000

;; The bit of <SCC_INTERRUPTS>, read, for the end of a packet.
SCC_FRAME_END = %10000000

;; The bit of <SCC_INTERRUPTS>, read, for a packet with wrong check bytes.
SCC_CHECK_ERROR = %01000000

;; The bit of <SCC_INTERRUPTS>, read, for a byte that was lost.
SCC_OVERRUN = %00100000

;; The bit of <SCC_INTERRUPT_PENDING> for a byte that channel B received.
PORT_B_INTERRUPT = %00000100

;; The bit of <SCC_INTERRUPT_PENDING> for a byte that channel A received.
PORT_A_INTERRUPT = %00100000

; The memory of the firmware in bank $E1.

;; Inherit: <Apple2gsFunctions:MegaInterruptsSeen>
MegaInterruptsSeen = $E100C3

;; Inherit: <Apple2gsFunctions:InterruptDepth>
InterruptDepth = $E100CB

.if ROM_VERSION = 3
;; Inherit: <Apple2gsMonitor:NetworkPort>
NetworkPort = $E101C1

;; The port that the network's line is on: 1 for the printer port, 2 for the modem port, and another number for none.
;; <Apple2gsFunctions:ResetDevices> sets it and <NetworkPort> from the settings of slots 1 and 2.
LinkPort = $E101C0

;; Inherit: <Apple2gsFunctions:IncrementBusyVector>
IncrementBusyVector = $E10064

;; Inherit: <Apple2gsFunctions:DecrementBusyVector>
DecrementBusyVector = $E10068

;; Inherit: <Apple2gsToolbox:ReadTimeVector>
ReadTimeVector = $E1008C

;; Inherit: <Apple2gsFunctions:ClockTime>
ClockTime = $E103E1
.endif

;; Inherit: <Apple2gsFunctions:NetworkInterrupts>
NetworkInterrupts = $E10103

;; Inherit: <Apple2gsFunctions:NetworkData>
NetworkData = $E10105

;; Inherit: <Apple2gsFunctions:BreakAccumulator>
BreakAccumulator = $E10108

;; Inherit: <Apple2gsFunctions:SettingSlots>
SettingSlots = $E102E0

;; The bytes from <MegaInterruptsSeen> that <KeepInterruptState> keeps.
INTERRUPT_BYTES = 9

;; The bytes from <BreakAccumulator> that it keeps.
BREAK_BYTES = 19

; The jumps in bank $E1, which <PrepareNetwork> copies from <NetworkVectors>.

;; Inherit: <Apple2gsSlots:NetworkControlVector>
NetworkControlVector = $E11000

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:NetworkPascalVector>
NetworkPascalVector = $E11008
.endif

;; Inherit: <Apple2gsSlots:NetworkCallVector>
NetworkCallVector = $E11014

;; Inherit: <Apple2gsSlots:NetworkEnterVector>
NetworkEnterVector = $E11018

;; Inherit: <Apple2gsSlots:NetworkLeaveVector>
NetworkLeaveVector = $E1101C

;; The jump for Control-Reset.
NetworkResetVector = $E11010

;; The jump to <GivePackets>, for the packets that have come. ROM 03's goes to `GivePacketsFar`.
NetworkPacketVector = $E11036
.if ROM_VERSION = 3

;; What the network's part of the quarter-second interrupt calls last. It returns at once until a program changes it.
QuarterSecondHook = $E1104A
.endif

; The slot page's routines.

;; Inherit: <Apple2gsSlots:NetworkRoutine>
NetworkRoutine = $84

.if ROM_VERSION = 3
;; The jump to the slot page's `CallNetworkRoutine`, for a routine in <NetworkRoutine>. <PrepareNetwork> makes it, for
;; slot 1 or 2.
NetworkCallRoutine = $E11042

;; The same for its second entry, which goes to the routine in native mode.
NetworkCallNative = $E11046

;; The low byte of `CallNetworkRoutine`'s address in the page.
SLOT_CALL_ROUTINE = $A0

;; That of its second entry.
SLOT_CALL_NATIVE = $A1

;; That of `EmptyNetworkRoutine`.
SLOT_EMPTY_ROUTINE = $A8

;; That of `NoNetworkPascal`.
SLOT_NO_PASCAL = $AB

;; The pages of the slots' ROMs, with the slot's number to add.
SLOT_PAGES = $00C0
.else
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
.endif

;; Inherit: <Apple2gsSlots:StartNextSlot>
StartNextSlot = $FABA

; The Toolbox.

;; Inherit: <Apple2gsMonitor:ToolDispatcher>
ToolDispatcher = $E10000

;; Inherit: <Apple2gsSound:TOOL_SET_VECTOR>
TOOL_SET_VECTOR = $1003

;; The number of <Apple2gsFunctions:NetworkVector>.
VECTOR_NETWORK = $0008

;; The number of <Apple2gsFunctions:QuarterSecondVector>.
VECTOR_QUARTER_SECOND = $000E

;; <IntSource>, of the Miscellaneous Tools: turns a source of interrupts on or off.
TOOL_SET_INTERRUPT_SOURCE = $2303

;; Its number that turns the quarter-second timer's on.
INTERRUPT_QUARTER_SECOND_ON = $0004

;; <ReadBParam>, of the Miscellaneous Tools: reads a byte of the battery RAM.
TOOL_READ_SETTING = $0C03

.if ROM_VERSION = 3
;; <ReadTimeHex>, of the Miscellaneous Tools: reads the clock.
TOOL_READ_TIME = $0D03
.endif

;; <WriteBParam>: writes one.
TOOL_WRITE_SETTING = $0B03

;; The number of the battery RAM's byte with the node's number.
SETTING_NODE = $0080

; Opcodes.

;; Inherit: <Apple2gsFunctions:RTL_OPCODE>
RTL_OPCODE = $6B

;; Inherit: <Apple2gsFunctions:MVN_OPCODE>
MVN_OPCODE = $54

;; Inherit: <Apple2gsFunctions:JML_OPCODE>
JML_OPCODE = $5C

; Page zero, whose old contents the network keeps while it works.

;; The high byte of the slot's page, for <StartNextSlot>.
StartSlot = $01

;; The address of the call's list of parameters, 3 bytes.
CallList = $80

;; For the protocols' routines: the address of the packet, from <PacketNext> on, or for a socket's routine the address
;; of <PacketHeader>.
PacketEntry = $80

;; The sum of the packet's bytes, a word, while the link receives it.
DatagramSum = $80

;; A letter of a name as a capital.
FoldedLetter = $83

;; The entry of the list before <ThisEntry>, 3 bytes.
PreviousEntry = $88

;; The entry of the list that <WalkList> has come to, 3 bytes.
ThisEntry = $8C

;; The one after it, 3 bytes.
NextEntry = $90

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

;; The same for a datagram.
DatagramBufferEntry = $84

;; The address of the port's command and status register.
PortCommand = $88

;; The address of its data register.
PortData = $8A

;; An address for the packet, 3 bytes: the end of the buffer that receives one, or the list of buffers to send.
PacketPointer = $8C

.if ROM_VERSION = 3
;; The address of a buffer that goes past the end of its bank, 3 bytes.
CopyPointer = $84

;; The address of <GetPacketHeaders>'s buffer, 3 bytes.
HeadersPointer = $84
.endif

;; <ReadPacketBuffer>'s mvn and rtl.
CopyCode = $84

;; The address of the bytes to send, 3 bytes.
SendPointer = $8F

;; The offset of the next entry in the list of buffers.
BufferOffset = $92

;; The next byte to send.
ByteToSend = $94

;; The parts of <WatchLine>'s time that are left.
QuietParts = $92

;; The address of the list for a datagram, 3 bytes.
DatagramList = $88

;; The address of bytes for the checksum, 3 bytes.
SumPointer = $88

;; Not 0 to put a checksum in the datagram.
WantsSum = $8B

;; The checksum, a word.
SentSum = $8C

;; The address of a name or of a packet with names, 3 bytes.
NamePointer = $88

;; The address of an entry of <OwnNames>, 3 bytes.
NameEntry = $84

;; The address of a name in the program's buffer, 3 bytes.
ResultPointer = $84

;; The names in the buffer that are left to compare.
KeptNames = $8C

;; The socket of a new name.
NameSocket = $8C

;; The number that tells its names apart, after the socket.
NameNumber = $8D

;; The bytes of a name.
NameLength = $8C

;; The end of what is in <ReplyBuffers>.
ReplyOffset = $8B

;; A string of the lookup, as an offset in its packet.
LookupOffset = $8C

;; A string of an own name, as an offset in its entry.
EntryOffset = $8D

; The calls.

;; The calls that <CallVectors> has room for.
CALL_COUNT = 256

;; The bytes of <CallTable>.
CALL_TABLE_SIZE = 104

;; The bytes of <NetworkVectors>.
NETWORK_VECTORS_SIZE = 32
.if ROM_VERSION = 3

;; The bytes of <CancelCalls>.
CANCEL_CALLS_SIZE = 8
.endif

;; The bytes of page zero from <CallList> on that a socket's or a timer's routine keeps.
KEPT_ZERO_BYTES = 40

;; InstallTimer's number, <StartTimer>.
CALL_START_TIMER = $04

;; RemoveTimer's, <StopTimer>.
CALL_STOP_TIMER = $05

;; LAPWrite's, <WriteLink>.
CALL_WRITE_LINK = $07

;; ReadBuffer's, <ReadPacketBuffer>.
CALL_READ_BUFFER = $08

;; <OpenSocket>'s.
CALL_OPEN_SOCKET = $0B

;; <CloseSocket>'s.
CALL_CLOSE_SOCKET = $0C

;; <SendDatagram>'s.
CALL_SEND_DATAGRAM = $0D

;; <RegisterName>'s.
CALL_REGISTER_NAME = $0E

;; LookupName's, <LookUpName>.
CALL_LOOK_UP_NAME = $10

;; ConfirmName's, <LookUpName::ConfirmName>.
CALL_CONFIRM_NAME = $11
.if ROM_VERSION = 3
;; CancelTimer's, <StopTimer>, which gives the timer a result.
CALL_CANCEL_TIMER = $45
.endif

;; The bit of a list's first byte for a call that returns before its end.
GOES_ON_ALONE = %10000000

;; A list's offset of the call's number.
ListCall = 1

;; The offset of the result, a word: 0, an error, or a value with $FF in the low byte while the call is busy.
ListResult = 2

;; The offset of the address of the routine to run at the end, 4 bytes, or 0.
ListCompletion = 4

;; What a call returns in A when the result in its list is an error.
NETWORK_ERROR = $88

; The values of a result while a call is busy.

;; A timer runs.
CALL_IS_TIMING = $01FF

.if ROM_VERSION = 0
;; A lookup of names is on its way.
CALL_IS_LOOKING = $03FF
.else
;; A lookup of names is on its way.
CALL_IS_LOOKING = $04FF
.endif

;; A transaction is on its way.
CALL_IS_BUSY = $05FF

; Errors.

;; There is no such call.
ERROR_UNKNOWN_CALL = $0101

;; There is no memory left.
ERROR_NO_MEMORY = $0102

;; The timer does not run.
ERROR_NO_TIMER = $0103
.if ROM_VERSION = 3
;; The timer was stopped by <CALL_CANCEL_TIMER>.
ERROR_TIMER_CANCELLED = $0106
.endif

;; The high byte of the link's errors.
LINK_ERRORS = $0200

;; The low byte for a read without a packet.
LINK_NO_PACKET = $01

;; For a read past the packet's end.
LINK_END_OF_PACKET = $02

;; For a packet that is too long.
LINK_DATA_LENGTH = $03

;; For a node that does not answer, or a line that is not free.
LINK_NO_ANSWER = $04

;; For a kind of packet that programs cannot have.
LINK_BAD_KIND = $05

;; For a kind that has a routine.
LINK_KIND_IN_USE = $06

;; For more kinds than there is room for.
LINK_TOO_MANY_KINDS = $07

;; For a kind that has no routine.
LINK_NO_KIND = $08

;; For a packet that was dropped before its end.
LINK_DATA_LOST = $09

;; For a machine without the network: slot 7 has a card, or in ROM 03 no port has it.
LINK_NO_NODE = $0A

;; A read past the packet's end.
ERROR_END_OF_PACKET = LINK_ERRORS | LINK_END_OF_PACKET

;; A packet that was dropped before its end.
ERROR_DATA_LOST = LINK_ERRORS | LINK_DATA_LOST

;; Every socket is open.
ERROR_NO_SOCKET = $0301

;; The socket is not open.
ERROR_SOCKET_NOT_OPEN = $0302

;; The socket is open already.
ERROR_SOCKET_IN_USE = $0303

;; The number is not a socket's that a program can choose, or a socket's at all.
ERROR_BAD_SOCKET = $0304

;; The datagram is too long.
ERROR_DATAGRAM_LENGTH = $0305

;; No bridge is known for another network.
ERROR_NO_BRIDGE = $0306

.if ROM_VERSION = 3
;; The socket has a name with every number.
ERROR_TOO_MANY_NAMES = $0401
.endif
;; The name is taken.
ERROR_NAME_EXISTS = $0402

;; The name was not found.
ERROR_NO_NAME = $0403

;; The buffer is too small for the names.
ERROR_NAMES_BUFFER_FULL = $0404

;; The name's zone is not "*". In ROM 03 also: its object or its type has no letter or more than 32.
ERROR_BAD_NAME = $0406

;; Another socket has the name. ROM 03's <RegisterName> gives it for a socket that is not open, and for a
;; number that no socket has.
ERROR_OTHER_SOCKET = $0407

;; Another lookup is on its way.
ERROR_TOO_MANY_LOOKUPS = $0408
.if ROM_VERSION = 3
;; The lookup was stopped by <CancelLookup>.
ERROR_LOOKUP_CANCELLED = $0409
;; The lookup to stop is not on its way.
ERROR_NOT_LOOKING = $040A
.endif

;; The data is too long.
ERROR_TRANSACTION_LENGTH = $0501

;; The socket is not one for transactions.
ERROR_BAD_TRANSACTION_SOCKET = $0502

;; There is no such transaction.
ERROR_NO_TRANSACTION = $0503

;; The other end did not say that it has the responses.
ERROR_NO_RELEASE = $0505

;; The request was cancelled.
ERROR_REQUEST_CANCELLED = $0507

;; Not all the responses came after the last try.
ERROR_NO_RESPONSE = $0508

;; The socket was closed.
ERROR_SOCKET_CLOSED = $0509

;; More than <RESPONSES> are asked for.
ERROR_TOO_MANY_RESPONSES = $050B

;; No socket could be opened.
ERROR_NO_TRANSACTION_SOCKET = $050C

;; The transaction was forgotten.
ERROR_RESPONSE_RELEASED = $050D

; The list of call 1.

;; The offset of a byte whose top bit asks for a node's number.
StartNew = 4

;; The offset of the number to try first, and then of the node's number.
StartNode = 9

; The list of GetInfo.

;; The offset of the address that a routine ends at, 4 bytes. After it come the network's number, the bridge's node, the
;; machine's kind and the firmware's version, and in ROM 03 this node's number.
InfoReturn = 4

.if ROM_VERSION = 3
;; The version, a word.
FIRMWARE_VERSION = $1020
.else
;; The version.
FIRMWARE_VERSION = $10
.endif

; The list of a timer.

;; The offset of <TickCount> at the start, a word, and then at the end.
TimerStart = 8

;; The offset of the quarter-seconds that are left, a word.
TimerTicks = 10

;; The offset of the link to the next timer, 4 bytes.
TimerLink = 12

; The lists of the link.

;; LAPWrite: the offset of the node.
LinkNode = 4

;; The offset of the kind of packet.
LinkKind = 5

;; The offset of the address of the list of buffers: for each a length and an address, 4 bytes, and then <BUFFERS_END>.
LinkBuffers = 6

;; The end of a list of buffers.
BUFFERS_END = $FFFF

;; ReadBuffer: the offset of the count of bytes to read.
ReadLength = 4

;; The offset of where to put them, 4 bytes.
ReadBufferAddress = 6

;; The offset of a byte that is not 0 to drop the rest of the packet.
ReadDrop = 10

;; The offset of the count that was read, a word.
ReadCount = 11

;; The bit that drops the packet, in a count for <ReadPacketBuffer::ReadPacketBytes>.
READ_AND_DROP = $8000

;; GetGlobal: the offset of where to put the headers, 4 bytes.
HeadersAddress = 4

;; The offset of the packet's length, a word.
HeadersLength = 8

;; AttachProt and RemoveProt: the offset of the kind of packet.
ProtocolKind = 4

;; The offset of the routine's address, 4 bytes.
ProtocolRoutine = 5

;; The kind for every packet that has no other routine.
ANY_PROTOCOL = $FF

; The lists of the datagrams.

;; <OpenSocket> and <CloseSocket>: the offset of the socket.
SocketNumber = 4

;; The offset of the routine's address, 4 bytes.
SocketRoutine = 5

;; The socket that asks for any that is free.
ANY_SOCKET = 0

;; <SendDatagram>: the offset of a byte that is not 0 for a checksum.
DatagramWantsSum = 4

;; The offset of the network, the high byte first.
DatagramNetwork = 5

;; The offset of the node.
DatagramNode = 7

;; The offset of the node's socket.
DatagramToSocket = 8

;; The offset of the socket that sends.
DatagramFromSocket = 9

;; The offset of the kind of datagram.
DatagramKind = 10

;; The offset of the address of the list of buffers, whose first six bytes are for the header.
DatagramBuffers = 11

; The lists of the names.

;; <RegisterName> and the lookups: the offset of the name's address, 4 bytes.
NameAddress = 8

;; The offset of the name in <RegisterName>'s name, whose first bytes are for the entry.
NameEntityName = 9

;; The offset of the quarter-seconds between two tries.
LookupInterval = 12

;; The offset of how often to try again.
LookupRetries = 13

;; The offset of a copy of <LookupInterval>, which nothing reads.
LookupTicks = 14

;; The offset of the tries that are left.
LookupRetriesLeft = 15

;; <RegisterName>: the offset of the socket.
NameOwnSocket = 16

;; The offset of a byte that is not 0 to leave out the look for the name.
NameNoCheck = 17

;; LookupName: the offset of the buffer's length, a word.
LookupBufferLength = 16

;; The offset of the buffer's address, 4 bytes.
LookupBuffer = 18

;; The offset of the count of names that came. The byte before it has the most to take.
LookupFound = 23

;; ConfirmName: the offset of the network.
ConfirmNetwork = 16

;; The offset of the node. The byte after it has the socket.
ConfirmNode = 18

;; The offset of the socket that has the name.
ConfirmSocket = 20

;; <RemoveName>: the offset of the name's address, 4 bytes.
RemoveAddress = 4

.if ROM_VERSION = 3
;; <CancelLookup>: the offset of the address of the lookup's list, 4 bytes.
LookupToCancel = 4
.endif

; The lists of the transactions. A request, a listener for one and a response have the socket, the other end's address
; and the transaction's number at the same offsets, and so has a transaction.

;; The offset of the own socket.
RequestSocket = 8

;; The offset of the other end's network, node and socket, 4 bytes.
RequestNetwork = 9

;; The offset of the transaction's number, the high byte first.
RequestNumber = 13

;; SendATPReq and GetATPReq: the offset of the length of the request's data, and of its address after it.
RequestBufferLength = 15

;; The offset of the four bytes that go with it.
RequestUserBytes = 21

;; SendATPReq: the offset of the count of responses that are wanted.
RequestBufferCount = 25

;; The offset of the address of the responses' buffers, 4 bytes.
RequestBuffers = 26

;; The offset of the flags, with <EXACTLY_ONCE>.
RequestFlags = 30

;; The offset of the quarter-seconds between two tries.
RequestInterval = 31

;; The offset of how often to try again, or <FOREVER>.
RequestRetries = 32

;; The offset of a bit for each response that is still wanted.
RequestWanted = 33

;; The offset of the count of responses that came.
RequestReceived = 34

;; The offset of the link to the next request, 4 bytes.
RequestLink = 35

;; The offset of the quarter-seconds that are left.
RequestTicks = 39

;; The offset of the tries that are left.
RequestRetriesLeft = 40

;; The tries of a request that does not give up.
FOREVER = $FF

.if ROM_VERSION = 3
;; The most bytes of a request that <SendRequest> takes. The protocol has 578, and the number here is $0578.
TRANSACTION_MOST = $0578
.endif

;; The most responses.
RESPONSES = 8

;; GetATPReq: the offset of the request's <TRANSACTION_KIND> and flags.
ListenFlags = 27

;; The offset of the bits of the responses that it wants.
ListenWanted = 28

;; The offset of the link to the next listener, 4 bytes.
ListenLink = 29

;; SendATPResp: the offset of the count of responses in the list.
ResponseCount = 15

;; The offset of the count of responses in all.
ResponseTotal = 16

;; The offset of the address of their buffers, 4 bytes.
ResponseBuffers = 17

;; The offset of the flags.
ResponseFlags = 21

;; The offset of a bit for each response that the other end wants.
ResponseWanted = 22

;; The offset of the address of a routine to run when some of the responses have arrived, 4 bytes. The guide says that
;; it has to be 0.
ResponseRoutine = 23

;; The offset of a bit for each response that has arrived since the last time.
ResponseArrived = 27

;; A response's buffer: the offset of its address, after its length.
BufferAddress = 2

;; The offset of the four bytes that go with the response.
BufferUserBytes = 6

;; The offset of the count of bytes that came.
BufferCount = 10

;; The bit of <BufferCount> for a response that was longer than its buffer.
BYTES_LOST = $8000

; A transaction, 16 bytes in <TransactionMemory>, which this end keeps when a request is to happen exactly once.

;; The offset of the link to the next one, 4 bytes.
TransactionLink = 0

;; The offset of the address of its <SendResponse> list, 4 bytes, or 0. The socket and the rest follow, as in a list.
TransactionList = 4

;; The offset of the quarter-seconds until it is forgotten.
TransactionTicks = 15

;; The quarter-seconds that a response waits for the release: 30 seconds.
RELEASE_TICKS = 120

;; The bytes of one.
TRANSACTION_SIZE = 16

;; How many there is memory for.
TRANSACTION_COUNT = 32

; The tables for <FindEntry>.

;; The offset of a list's first field.
FIELDS_START = 8

;; The bit for a field of <TransactionHeader>.
FIELD_IN_HEADER = %10000000

;; The end of a table.
FIELDS_END = $FF

; A packet of a transaction.

;; The bits of the first byte for the kind.
TRANSACTION_KIND = %11000000

;; A request.
KIND_REQUEST = %01000000

;; A response.
KIND_RESPONSE = %10000000

;; The release: the other end has all the responses.
KIND_RELEASE = %11000000

;; The bit for a transaction that is to happen exactly once.
EXACTLY_ONCE = %00100000

;; The bit for the last response.
END_OF_MESSAGE = %00010000

;; The bit that asks for the request again, to see which responses came.
SEND_STATUS = %00001000

;; The bytes of the header.
TRANSACTION_HEADER_SIZE = 8

;; What <SendTransactionPacket> gets for a request.
SEND_REQUEST_BUFFER = $FF

; A packet with names.

;; The first byte's kind for a lookup that a node asks its bridge to send to every network. The low bits are the count
;; of names.
NAMES_BROADCAST = %00010000

;; The kind for a lookup.
NAMES_LOOKUP = %00100000

;; The kind for a reply.
NAMES_REPLY = %00110000

;; The most names in a reply of this node.
REPLY_NAMES = 4

;; The socket for names, and the kind of its datagrams.
SOCKET_NAMES = 2

;; A string with "*", the zone of the own network, as a word.
EVERY_ZONE = $2A01

;; A string with "=", which matches any, as a word.
ANY_STRING = $3D01

.if ROM_VERSION = 3
;; The most letters of a string.
LETTERS_MOST = 32
.endif

;; The mask that makes a capital of a small letter.
CAPITAL_LETTER = %11011111

; An entry of <OwnNames>: a link of 4 bytes first.

;; The offset of the network.
OwnNameNetwork = 4

;; The offset of the node.
OwnNameNode = 6

;; The offset of the socket, and of the number after it.
OwnNameSocket = 7

;; The offset of the name: three strings, each with its length first.
OwnNameText = 9

; A packet of the link: the kinds of its own packets, which have three bytes.

;; Asks whether a node has a number.
LINK_ENQUIRY = $81

;; Says that this node has it.
LINK_ACKNOWLEDGE = $82

;; Asks a node to receive a packet.
LINK_REQUEST = $84

;; Says that the node can send it.
LINK_CLEAR = $85

;; The node's number for a packet for all.
EVERY_NODE = $FF

;; The first of the numbers for servers.
FIRST_SERVER_NODE = $80

;; The most bytes of a packet's data.
LINK_DATA_MOST = 600

;; How often a packet is tried after collisions, and after a line in use.
LINK_TRIES = 32

;; <LineError> for a packet that ended well.
LINE_GOOD = %00000001

;; For a byte that did not come.
LINE_TIMEOUT = 8

;; For a packet that is longer than the buffer.
LINE_TOO_LONG = 16

;; The bit for every error.
LINE_DAMAGED = %10000000

; A packet in <PACKET_MEMORY>.

.if ROM_VERSION = 0
;; The memory for the packets that wait.
PACKET_MEMORY = $E1F880
.else
;; The memory for the packets that wait.
PACKET_MEMORY = $E1E000
.endif

;; The bytes that the biggest packet takes there.
PACKET_ROOM = 611

;; Those for its data with its two check bytes.
PACKET_DATA_ROOM = 602

;; The offset of the address of the next packet, or 0 for the end.
PacketNext = 0

;; The offset of the length of the data.
PacketLength = 2

;; The offset of the checksum of the data.
PacketSum = 4

;; The offset of the link's header, 3 bytes: the node that the packet is for, the one that sends it, and the kind. The
;; data follows.
PacketLinkHeader = 6

; The headers of a datagram.

;; <PacketHeader>'s offset of the link's kind, after the two nodes.
HeaderLinkKind = 2

;; The offset of the length, the high byte first.
HeaderLength = 3

;; The offset of the checksum, the high byte first.
HeaderSum = 5

;; The offset of the network that it is for.
HeaderToNetwork = 7

;; The offset of the network that sends it.
HeaderFromNetwork = 9

;; The offset of the node that it is for.
HeaderToNode = 11

;; The offset of the node that sends it.
HeaderFromNode = 12

;; The offset of the socket that it is for, and of the one that sends it after it.
HeaderToSocket = 13

;; The offset of the kind of datagram.
HeaderKind = 15

;; The bytes of the header without networks: the length, the sockets and the kind.
SHORT_HEADER_SIZE = 5

;; The bytes of the header with them.
LONG_HEADER_SIZE = 13

;; The link's kind for the short header.
DATAGRAM_SHORT = 1

;; The kind for the long header.
DATAGRAM_LONG = 2

.if ROM_VERSION = 3
;; The most bytes of a datagram with the short header: 586 of data.
DATAGRAM_MOST_SHORT = 591
;; The most with the long header.
DATAGRAM_MOST_LONG = 599
.else
;; The most bytes of a datagram, with its header.
DATAGRAM_MOST = 586
.endif

;; The bits of <HeaderLength> with the length.
DATAGRAM_LENGTH_BITS = %0000001111111111

;; The kind of datagram that tells of a bridge.
DATAGRAM_ROUTING = 1

;; The kind with names.
DATAGRAM_NAMES = 2

;; The kind of a transaction.
DATAGRAM_TRANSACTION = 3

;; The first of the sockets that <OpenSocket> chooses itself. The search starts after the last one.
FIRST_ANY_SOCKET = $80

;; The last.
LAST_ANY_SOCKET = $FE

;; The bit of a socket's entry in <SocketRoutines> for an open one.
SOCKET_IS_OPEN = $8000

.if ROM_VERSION = 3
;; The quarter-seconds after which a bridge is forgotten: 180 seconds.
BRIDGE_TICKS = 720
.else
;; The quarter-seconds after which a bridge is forgotten: 90 seconds and one more.
BRIDGE_TICKS = 361
.endif

; The start from the network.

;; Where the server's blocks go, and start.
StartCode = $000800

;; The first two user bytes of the request for block 0: the first is 1, and the second is the block's number.
START_BLOCK_REQUEST = 1

; The link's memory in bank $E1.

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

;; How many there is room for.
PROTOCOL_COUNT = 8

;; The kind for a free place.
PROTOCOL_FREE = $FF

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
.if ROM_VERSION = 3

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

;; The bytes from <StackDepth> on that <EmptyPacketQueue> clears.
STACK_MEMORY_SIZE = 24

;; Where the network's stack starts for a program whose own is below it.
LOW_STACK = $01A0

;; The least bytes of the stack to keep, less 1.
LEAST_KEPT = $00A0
.endif

; The datagrams' memory, in bank $E1's language card.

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

.if ROM_VERSION = 3
;; The first count of bytes that is too much for a datagram with its header.
DatagramMost = $D02D
;; The bytes of <DatagramMost>, which move what follows it.
MOST_SIZE = 2
.else
;; ROM 03 has a word here, which moves what follows it.
MOST_SIZE = 0
.endif
;; What a bridge tells: the network's number, 8 for the bits of a node, and the bridge's node.
RoutingData = $D02D + MOST_SIZE

;; The offset of the socket that <OpenSocket> chose last.
LastSocket = $D031 + MOST_SIZE

;; The routine of each socket: its address, its bank, and <SOCKET_IS_OPEN>.
SocketRoutines = $D033 + MOST_SIZE

;; The timer that forgets the bridge.
BridgeTimer = $D433 + MOST_SIZE

;; The list for a datagram with names.
NameDatagram = $D43F + MOST_SIZE

;; The start of a lookup: the kind and count, a number, and where the replies go.
LookupPacket = $D44E + MOST_SIZE

;; The address of the lookup's list, or 0.
LookupList = $D455 + MOST_SIZE

;; The buffers of a lookup.
LookupBuffers = $D459 + MOST_SIZE

;; The names that are left in a packet.
ReplyNames = $D46D + MOST_SIZE

;; The timer of a lookup.
LookupTimer = $D46E + MOST_SIZE

;; The first name of this node, 4 bytes, or 0.
OwnNames = $D47E + MOST_SIZE

;; The start of a reply: the kind and count, and the lookup's number.
ReplyPacket = $D482 + MOST_SIZE

;; The buffers of a reply.
ReplyBuffers = $D484 + MOST_SIZE

;; The bytes that <StartDatagrams> clears.
DATAGRAM_MEMORY_SIZE = $04AA + MOST_SIZE

; The memory of the calls and the transactions there.

;; The address and the bank of each call's routine, and the bytes of page zero from <PreviousEntry> on that it uses.
CallVectors = $D600

;; A count of quarter-seconds, a word. Nothing sets it at the start: only differences count.
TickCount = $DA00

;; Where the next bytes go that <PushZeroBytes> keeps.
NetworkStack = $DA04

;; The start of them.
NETWORK_STACK_START = $DC74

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

;; The <StateRegister> that <EnterNetworkMemory> found.
SavedState = $DA4A

;; The <SpeedRegister> that it found.
SavedSpeed = $DA4B

;; The entries that <GuardWalk> keeps, 4 bytes each, from offset 4 on.
WalkGuards = $DA48

;; The offset of the last of them, or 0.
GuardDepth = $DE64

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

;; The bytes of <StartLists>.
START_LISTS_SIZE = 99

;; The bytes of <ReadHeaderStart>.
READ_LIST_SIZE = 13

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

.if ROM_VERSION = 3
;; The bytes from <Requests> that <StartNetwork> clears.
TRANSACTION_LISTS_SIZE = 36
.elseif ROM_VERSION = 0
;; The bytes from <Requests> that <StartNetwork> clears.
TRANSACTION_LISTS_SIZE = 30
.else
;; The bytes from <Requests> that <StartNetwork> clears.
TRANSACTION_LISTS_SIZE = 32
.endif

;; The number of the last request.
LastRequest = $DE62

.if ROM_VERSION = 3
;; Not 0 after the start of the protocols. <CountTicks> does nothing before it.
ProtocolsStarted = $DE68

;; The low byte of the clock's seconds when <CountTicks> last compared the two. <StartNetwork> sets the second of
;; the minute, but then clears it with the lists before it.
LastSecond = $DE6A

;; The quarter-seconds that interrupts have counted since then.
ClockTicks = $DE6C

;; The seconds after which <CountTicks> compares the two.
CLOCK_SECONDS = 10
.else
;; 1 after the start of the protocols in ROM 01, which nothing reads. ROM 00 does not use it.
ProtocolsStarted = $DE68
.endif

; Tables.

;; The bytes of <LinkRegisters>.
LINK_REGISTERS_SIZE = 30
