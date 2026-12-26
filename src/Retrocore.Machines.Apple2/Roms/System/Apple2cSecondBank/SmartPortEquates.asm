; retrocore: style=strict
;; SmartPort's memory and values in the later IIc ROMs' second bank, the IIc Plus's too, by ROM_VERSION where they
;; differ.

.scope SmartPort

; The disk controller.
.if ROM_VERSION = 5

;; The controller's mode for the bus: an asynchronous handshake, no delay for the motor and 4-microsecond bits.
IWM_MODE_BUS = $06
.else

;; The controller's mode for the bus: latched data, an asynchronous handshake, no delay for the motor and 4-microsecond
;; bits.
IWM_MODE_BUS = $07

;; The mode that is written before the mode 0 when a call ends: latched data, an asynchronous handshake, a delay for the
;; motor, 2-microsecond bits, and bit 5, the controller's test mode.
IWM_MODE_RELEASE = $2B
.endif

;; The bits of the status register that have the mode.
IWM_MODE_BITS = %00011111

;; The bit of the status register that is set while a drive is on.
IWM_MOTOR_ON = %00100000

;; The bit of the handshake register that is clear once the controller has nothing more to write.
IWM_WRITING = %01000000

;; X for the disk port's switches: slot 6 times 16.
DISK_SWITCHES = $60

; The commands.

;; The command `Status`.
COMMAND_STATUS = 0

;; The command `ReadBlock`.
COMMAND_READ_BLOCK = 1

;; The command `WriteBlock`.
COMMAND_WRITE_BLOCK = 2

;; The command `Control`.
COMMAND_CONTROL = 4

;; The command `Init`.
COMMAND_INIT = 5

;; The command `Read`.
COMMAND_READ = 8

;; The command `Write`.
COMMAND_WRITE = 9

;; The bytes of a block.
BLOCK_SIZE = 512

;; The bytes that `Status` with code 0 gives for unit 0.
STATUS_SIZE = 8

; The errors.

;; There is no such command.
;; Also: BADCMD (IIGSFR87)
ERROR_BAD_COMMAND = $01

;; The count of parameters is wrong.
;; Also: BADPCNT (IIGSFR87)
ERROR_BAD_PARAMETER_COUNT = $04

;; The device on the bus does not answer.
;; Also: BUSERR (IIGSFR87)
ERROR_BUS = $06

;; The unit does not have the command.
;; Also: BADUNIT (IIGSFR87)
ERROR_BAD_UNIT = $11

;; The unit does not have the control or status code.
;; Also: BADCTL (IIGSFR87)
ERROR_BAD_CONTROL = $21

;; The device failed: ProDOS's error for every one that it does not have.
;; Also: IOERROR (IIGSFR87)
ERROR_IO = $27

;; There is no such unit.
;; Also: NODRIVE (IIGSFR87)
ERROR_NO_DRIVE = $28

;; The disk cannot be written.
;; Also: NOWRITE (IIGSFR87)
ERROR_WRITE_PROTECTED = $2B

;; The disk doesn't have the block.
;; Also: BADBLOCK (IIGSFR87)
ERROR_BAD_BLOCK = $2D

;; There is no disk.
;; Also: OFFLINE (IIGSFR87)
ERROR_OFFLINE = $2F

;; Errors from here on count as not fatal: ProDOS gets none.
ERROR_SOFT = $40

; The bus's packets.

;; The byte that starts a packet, after the sync bytes.
PACKET_BEGIN = $C3

;; The byte that ends a packet.
PACKET_END = $C8

;; The bytes of a packet's header: the units that it goes to and comes from, its type, its auxiliary type, its status,
;; its count of odd bytes and its count of groups.
HEADER_SIZE = 7

;; The bytes of a group, which come after a byte of their bits 7.
GROUP_SIZE = 7

;; A packet's type: a command.
TYPE_COMMAND = $80

;; A packet's type: data.
TYPE_DATA = $82

;; The bits that are set in the two bytes of a checksum, which have four of its bits each.
CHECKSUM_FILL = %10101010

;; The contents of a command packet: the command, its count of parameters, and 7 bytes of them.
COMMAND_PACKET_SIZE = 9

;; <SmartPort::ReceivePacket>'s error for a packet with a wrong checksum.
BAD_CHECKSUM = $10

;; <SmartPort::ReceivePacket>'s error for a packet that does not end where it should.
NO_PACKET_END = $20

;; The tries to send a packet.
SEND_TRIES = 3000

;; The tries to receive a packet.
RECEIVE_TRIES = 5

; Page zero in a call. The caller's comes back at its end.
.if ROM_VERSION = 5

;; The low byte of the first group's address.
GroupIndex = $3A

;; The return address, and then the call's list of parameters.
ListPointer = $3B

;; The exclusive OR of a packet's bytes.
PacketChecksum = $40

;; The bits 7 of the next group to send, the first byte's in bit 6, with bit 7 set.
GroupHighBits = $41

;; The bits 7 of the odd bytes still to come.
OddHighBitsLeft = $41

;; The command: ProDOS's, and the first byte of a command packet.
Command = $42

;; The unit, ProDOS's or the list's.
CalledUnit = $43

;; The command's count of parameters, in a command packet. It takes the unit's place.
ParameterCount = $43

;; The caller's buffer.
Buffer = $44

;; The parameters after the buffer: a block, a size or a code.
Parameters = $46

;; A packet's count of groups. The bytes from here to $51 get the header of a packet, last byte first.
PacketGroups = $4B

;; A packet's count of bytes before the groups.
OddBytes = $4C

;; The size of a packet to send, low byte first.
PacketSize = $4D

;; The status of the packet received.
PacketStatus = $4D

;; The contents of a packet.
PacketPointer = $52

;; The groups in the contents.
GroupPointer = $54

;; The port, 5.
Port = $56

;; The bits 7 of the odd bytes to send, the first byte's in bit 6, with bit 7 set.
OddHighBits = $57

;; The bits of the size still to divide.
BitsLeft = $57

;; The bits 7 of the group being received, and then the first byte of the checksum.
GroupBits = $57

;; The unit of the device. Until <SmartPort::DeviceCall> makes the command packet, its count of parameters.
Unit = $58

;; The type of the packet to send.
PacketType = $59

;; The next group to send.
NextGroupPointer = $5A
.else

;; The first byte of page zero that SmartPort uses.
SavedPage = $40

;; The bytes of page zero that a call saves, from <SmartPort::SavedPage>.
SAVED_PAGE_SIZE = 28

;; The exclusive OR of a packet's bytes.
PacketChecksum = $40

;; The bits 7 of the next group to send, the first byte's in bit 6, with bit 7 set.
GroupHighBits = $41

;; The bits 7 of the odd bytes still to come.
OddHighBitsLeft = $41

;; The command: ProDOS's, and the first byte of a command packet.
Command = $42

;; The unit, ProDOS's or the list's, and then the command's count of parameters.
ParameterCount = $43

;; The caller's buffer.
Buffer = $44

;; The parameters after the buffer: a block, a size or a code.
Parameters = $46

;; A packet's count of groups. The bytes from here to $51 get the header of a packet, last byte first.
PacketGroups = $4B

;; A packet's count of bytes before the groups.
OddBytes = $4C

;; The size of a packet to send, low byte first.
PacketSize = $4D

;; The status of the packet received.
PacketStatus = $4D

;; The next group to send.
GroupBytes = $4D

;; The return address, and then the call's list of parameters.
ListPointer = $54

;; The contents of a packet.
PacketPointer = $54

;; The groups in the contents: those after <SmartPort::GroupBytes>, for a packet to send.
GroupPointer = $56

;; The port, 5.
Port = $58

;; The bits 7 of the odd bytes to send, the first byte's in bit 6, with bit 7 set.
OddHighBits = $59

;; The bits of the size still to divide.
BitsLeft = $59

;; The bits 7 of the group being received.
GroupBits = $59

;; The first byte of the checksum received.
ChecksumBits = $59

;; A place for Y while a byte goes out.
SavedY = $59

;; The list's count of parameters, until <SmartPort::DeviceCall> puts it in <SmartPort::ParameterCount>.
ListCount = $5A

;; The unit of the device, in place of <SmartPort::ListCount>.
Unit = $5A

;; The type of the packet to send.
PacketType = $5B
.endif

; The bytes in the screen holes. Those up to <SmartPort::DeviceCount> are indexed by the port, which is always 5.

;; The kind of call: bit 7 is set for ProDOS's, and in the ROMs before the IIc Plus's
;; bit 6 for one from this bank.
CallKind = $0473

;; The tries that are left, the low byte's to send. At the end the error, before ProDOS's takes its place.
TriesLeft = $04F3

;; The high byte of the tries that are left to send, and then the error that the caller gets.
ReturnedError = $0573

;; What the caller gets in X. All but the IIc Plus first have the return address's low byte here.
ReturnedX = $05F3

;; What the caller gets in Y, and before it in all but the IIc Plus the return address's high byte.
ReturnedY = $0673

;; How many devices there are.
DeviceCount = $06F9

;; Port 5's <SmartPort::CallKind>.
Port5CallKind = CallKind + 5

;; <SmartPort::PacketSize> while a packet goes out, low byte.
SavedSize = $06F8

;; The high byte of <SmartPort::SavedSize>.
SavedSizeHigh = $0778

.endscope
