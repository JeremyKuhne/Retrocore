; retrocore: style=strict
;; SmartPort's memory, the bus's packets, and what this source uses of the rest of the firmware.

; The banks, and the registers' bits.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FF0000

;; The bank of the firmware's memory, where the switches are too.
MEMORY_BANK = $E10000

;; X for the built-in IWM's switches: slot 6 times 16.
IWM_SWITCHES = $60

;; The bit of <SpeedRegister> that makes the machine slow while slot 6's motor is on.
SPEED_SLOT_6_MOTOR = %00000100

.if ROM_VERSION = 0
;; The bits of <SpeedRegister> that make the machine slow while a disk drive's motor is on, for slots 4-7.
SPEED_MOTORS = %00001111
.endif

;; The bits of <SlotRomSelect> that show cards' ROMs in slots 5 and 6.
SLOTS_5_6_ROMS = %01100000
.if ROM_VERSION = 3

;; The bit of <SlotRomSelect> that shows the ROM of slot 6's card.
SLOT_6_ROM = %01000000

;; The jump to the slots' arbiter, which says whether a slot has what a caller needs. The ROM's own only looks at the
;; switches.
;; In: A = the slot in bits 0-2, bit 3 set for its card and clear for what is built in; <ARBITER_PUT_BACK> puts back
;; Out: X = the slots as they were, for the call that puts them back; carry = set when the slot is not as
;;   asked
SlotArbiterVector = $E10208

;; What asks <SlotArbiterVector> for the disk port in slot 6.
ARBITER_INTERNAL_SLOT_6 = 6

;; What has <SlotArbiterVector> put the slots of X back.
ARBITER_PUT_BACK = $0300

;; Bit 15: whether the RAM disk has a directory.
;; See: <Apple2gsMemory:RamDiskFormatted>
RamDiskFormatted = $E1164A

;; Inherit: <Apple2gsFunctions:PRODOS_ENTRY>
PRODOS_ENTRY = $BF00
.endif

;; The bit of <StateRegister> that reads auxiliary memory from $0200 to $BFFF.
STATE_AUX_READ = %00100000

;; The bit of <StateRegister> that writes auxiliary memory from $0200 to $BFFF.
STATE_AUX_WRITE = %00010000

;; The two bits together.
STATE_AUX_READ_WRITE = STATE_AUX_READ | STATE_AUX_WRITE

;; The processor's status bit that leaves interrupts out.
STATUS_NO_INTERRUPTS = %00000100

;; The processor's status bit for a zero.
STATUS_ZERO = %00000010

; The IWM.

;; The IWM's mode for the bus: latched data, an asynchronous handshake, no delay for the motor and 4-microsecond bits.
IWM_MODE_BUS = $07

;; The mode that <ReleaseIwm> writes before the mode 0: latched data, an asynchronous handshake, a delay for the motor,
;; 2-microsecond bits, and bit 5, the IWM's test mode.
IWM_MODE_RELEASE = $2B

;; The bits of the status register that have the mode.
IWM_MODE_BITS = %00011111

;; The bit of the status register that is set while a drive is on.
IWM_MOTOR_ON = %00100000

;; The bit of the handshake register that is clear once the IWM has nothing more to write.
IWM_WRITING = %01000000

; The rest of the firmware.

.if ROM_VERSION = 3
;; Inherit: <Apple2gsDisk35:CallDrives>
CallDrives = $3C00
.elseif ROM_VERSION = 0
;; Inherit: <Apple2gsDisk35:CallDrives>
CallDrives = $6500
.else
;; Inherit: <Apple2gsDisk35:CallDrives>
CallDrives = $5600
.endif

;; Inherit: <Apple2gsFunctions:PrintMessage>
PrintMessage = $C080

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:SmartPortSlot::ClearForMessage>
ClearForMessage = $C585
.elseif ROM_VERSION = 0
;; Inherit: <Apple2gsSlots:SmartPortSlot::ClearForMessage>
ClearForMessage = $C593
.else
;; Inherit: <Apple2gsSlots:SmartPortSlot::ClearForMessage>
ClearForMessage = $C587
.endif

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:SmartPortSlot::CommandCounts>
CommandCounts = $C59B
.elseif ROM_VERSION = 0
;; Inherit: <Apple2gsSlots:SmartPortSlot::CommandCounts>
CommandCounts = $C5A9
.else
;; Inherit: <Apple2gsSlots:SmartPortSlot::CommandCounts>
CommandCounts = $C59D
.endif

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit1>
TopBit1 = $C5A8
.elseif ROM_VERSION = 0
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit1>
TopBit1 = $C5B3
.else
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit1>
TopBit1 = $C5A7
.endif

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit2>
TopBit2 = $C5B8
.elseif ROM_VERSION = 0
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit2>
TopBit2 = $C5C3
.else
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit2>
TopBit2 = $C5B7
.endif

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit3>
TopBit3 = $C5C8
.elseif ROM_VERSION = 0
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit3>
TopBit3 = $C5D3
.else
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit3>
TopBit3 = $C5C7
.endif

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit4>
TopBit4 = $C5D8
.elseif ROM_VERSION = 0
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit4>
TopBit4 = $C5E3
.else
;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit4>
TopBit4 = $C5D7
.endif

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:SmartPortSlot::PacketStart>
PacketStart = $C5E8
.elseif ROM_VERSION = 0
;; Inherit: <Apple2gsSlots:SmartPortSlot::PacketStart>
PacketStart = $C5F3
.else
;; Inherit: <Apple2gsSlots:SmartPortSlot::PacketStart>
PacketStart = $C5E7
.endif

;; The bytes of <PacketStart>.
PACKET_START_SIZE = 6

;; The bit of <CommandCounts> for a command that sends data to the device.
COMMAND_SENDS = %10000000

;; <PrintMessage>'s number for "I/O error!".
MESSAGE_IO_ERROR = 0

;; <PrintMessage>'s number for "Not a startup disk!".
MESSAGE_NOT_STARTUP = 1

;; <PrintMessage>'s number for "No device connected!".
MESSAGE_NO_DEVICE = 2

;; <PrintMessage>'s number for "Check startup device!".
MESSAGE_CHECK_STARTUP = 3

;; <ToolDispatcher>'s number for a command of the RAM disk: function $0A of tool set $0D.
TOOL_RAM_DISK = $0A0D

;; A bit for each command, from bit 0 for `Status`: set when the RAM disk takes something from the buffer, and clear for
;; `Status`, `ReadBlock` and `Read`, which put something there.
.if ROM_VERSION = 3
RAM_DISK_TAKES = %0001111011111100
.else
RAM_DISK_TAKES = %0000001011111100
.endif

;; What a ROM disk starts with: <RomDiskName>.
RomDisk = $F00000

;; The bytes of <RomDiskName>.
ROM_DISK_NAME_SIZE = 6

;; The code of a ROM disk.
RomDiskEntry = $F00007

; The commands.

;; The bit of a command for an extended call, with addresses of 4 bytes.
COMMAND_EXTENDED = %01000000

;; The command `WriteBlock`.
COMMAND_WRITE_BLOCK = 2

;; The command `Control`.
COMMAND_CONTROL = 4

;; The command `Init`.
COMMAND_INIT = 5

;; The command `Read`. `Write` comes after it.
COMMAND_READ = 8

.if ROM_VERSION = 3
;; The count of commands.
COMMAND_COUNT = 13
.else
;; The count of commands.
COMMAND_COUNT = 10
.endif

;; The bytes of a block.
BLOCK_SIZE = 512

;; The bytes that `Status` with code 0 gives for unit 0.
STATUS_SIZE = 8

;; <SettingStartup> for the RAM disk.
STARTUP_RAM_DISK = 8

;; <SettingStartup> for the ROM disk.
STARTUP_ROM_DISK = 9

;; ProDOS's number of slot 5's first unit.
PRODOS_UNIT = $50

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

;; Unit 0 does not have the command. In ROM 03 also for a unit from $7F on, and for Init of another unit than 0.
;; Also: BADUNIT (IIGSFR87)
ERROR_BAD_UNIT = $11

;; The devices do not interrupt.
;; Also: NOINT (IIGSFR87)
ERROR_NO_INTERRUPTS = $1F

;; Unit 0 does not have the control or status code.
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

;; A packet's type: a command. <COMMAND_EXTENDED> is set for an extended one.
TYPE_COMMAND = $80

;; A packet's type: data.
TYPE_DATA = $82

;; The bits that are set in the two bytes of a checksum, which have four of its bits each.
CHECKSUM_FILL = %10101010

;; The contents of a command packet: the command, its count of parameters, and 7 bytes of them.
COMMAND_PACKET_SIZE = 9

;; <ReceivePacket>'s error for a packet with a wrong checksum.
BAD_CHECKSUM = $10

;; <ReceivePacket>'s error for a packet that does not end where it should.
NO_PACKET_END = $20

;; The tries to send a packet.
SEND_TRIES = 1000

;; The tries to receive a packet.
RECEIVE_TRIES = 5

; Page zero in a call.

;; The first byte of page zero that SmartPort uses.
SavedPage = $40

.if ROM_VERSION = 3
;; The bytes of page zero that a call saves, from <SavedPage>.
SAVED_PAGE_SIZE = 35
.else
;; The bytes of page zero that a call saves, from <SavedPage>.
SAVED_PAGE_SIZE = 47
.endif

;; ProDOS's call: the command, the unit, the buffer and the block.
ProDosCall = $42

;; The exclusive OR of a packet's bytes.
PacketChecksum = $40

;; The bits 7 of the next group to send, the first byte's in bit 6, with bit 7 set.
GroupHighBits = $41

;; The bits 7 of the odd bytes still to come.
OddHighBitsLeft = $41

;; The buffer or the list, with its bank, for the drivers and in an extended call.
BufferPointer = $42

;; The command: the first byte of a command packet.
Command = $45

;; The command's count of parameters. It is the unit until <UnitCall> has found the device.
ParameterCount = $46

;; A standard call's parameters after its unit: the buffer in 2 bytes, then the others.
Parameters = $47

;; The fourth byte of an extended call's buffer.
BufferTop = $47

;; The parameters after the buffer, for the drivers and in an extended call. ProDOS's status goes here too.
DeviceParameters = $48

;; A packet's count of groups. The bytes from here to $54 get the header of a packet, last byte first.
PacketGroups = $4E

;; A packet's count of bytes before the groups.
OddBytes = $4F

;; The size of a packet to send, low byte first.
PacketSize = $50

;; The status of the packet received, and a driver's error. A driver's count of bytes comes after it.
PacketStatus = $50

;; The next group to send.
GroupBytes = $50

;; The return address, and then the call's list of parameters.
ListPointer = $57

;; The contents of a packet.
PacketPointer = $57

;; The groups in the contents: those after <GroupBytes>, for a packet to send.
GroupPointer = $5B

;; The bits 7 of the odd bytes to send, the first byte's in bit 6, with bit 7 set.
OddHighBits = $5F

;; The bits of the size still to divide.
BitsLeft = $5F

;; The bits 7 of the group being received.
GroupBits = $5F

;; The first byte of the checksum received.
ChecksumBits = $5F

;; The list's count of parameters, until <UnitCall> puts it in <ParameterCount>.
ListCount = $60

;; The unit of the device, in place of <ListCount>.
Unit = $60

;; The type of the packet to send.
PacketType = $61

; SmartPort's memory. The rest is in bank $E1.

.if ROM_VERSION = 3
;; What <FindDevices> gives Init: the devices may have changed since they got their units.
INIT_AGAIN = $40

;; What <FindDevices> gives Init after a packet that no device on the bus took.
BUS_FAILED = $80

;; What <FindDevices> gives Init. 0 is for the start of the machine.
InitParameter = $E10FBB
.else
;; Slot 5's screen hole, in bank $00: <BUS_READY>, or anything else to have the bus's devices found again.
BusState = $06FD

;; <BusState> while the devices are known.
BUS_READY = $A5

;; <BusState> after a packet that no device took.
BUS_FAILED = $80
.endif

;; What the call is: bit 7 is set for one with ProDOS's parameters in page zero, which a start makes too, and bit 6 for
;; a start. Slot 5's ROM page sets it.
SmartPortCallKind = $E10FB0

;; The error of the call, before <ReturnedError> makes it ProDOS's. The message for a disk that does not start goes by
;; it.
DiskError = $E10FB1

;; The tries that are left to send, low byte first: the high byte is two bytes on.
SendTries = DiskError

;; The tries that are left to receive.
ReceiveTries = DiskError

;; The error that the caller gets.
ReturnedError = $E10FB2

;; What the caller gets in X and Y, the count of bytes, or of blocks for ProDOS's status. It starts as a SmartPort
;; call's return address, which a call that ends before it gets to a device leaves there.
ReturnedCounts = $E10FB4

;; <SMARTPORT_VALID> while the devices have their units. The 3.5-inch drives' code looks for its drives again when it is
;; not.
SmartPortValid = $E10FB6

;; <SmartPortValid> while the devices have their units.
SMARTPORT_VALID = $A5

;; <SmartPortValid> with all bits turned over.
SmartPortValidCheck = $E10FB7

;; The count of devices.
DeviceCount = $E10FB8

;; <PacketSize> during the tries to send.
SavedSize = $E10FB9

;; The RAM disk's unit, or 0 for none.
RamDiskUnit = $E10FBC

;; The ROM disk's unit, or 0 for none.
RomDiskUnit = $E10FBD

;; The unit of the first 3.5-inch drive, or the one that it would have; 1 when there is no drive and nothing on the bus.
FirstDriveUnit = $E10FBE

;; The unit of the first device on the bus, or the one that it would have.
FirstBusUnit = $E10FBF

;; The device of each of the first units that a caller names, by the unit that it was given.
UnitMap = $E10FC0

;; The units of <UnitMap>: the devices that are not on the bus are among them.
MAPPED_UNITS = 4

.if ROM_VERSION = 3
;; The caller's <SlotRomSelect>.
SavedSlotRoms = $E10FC6

;; The slots as <SlotArbiterVector> says they were, a word.
SavedArbiterSlots = $E10FC7

;; Two bytes that the start of SmartPort clears, and that nothing else in the ROM uses.
ClearedAtStart = $E10FCD
.else
;; The caller's <SlotRomSelect>.
SavedSlotRoms = $E10FC4
.endif

.if ROM_VERSION = 3
;; The caller's processor status, for <ServeInterrupts>.
CallerStatus = $E10FC9
.else
;; The caller's processor status, for <ServeInterrupts>.
CallerStatus = $E10FC5
.endif

.if ROM_VERSION = 3
;; The <SettingStartup> that <UnitMap> was made for.
StartupUsed = $E10FCA
.else
;; The <SettingStartup> that <UnitMap> was made for.
StartupUsed = $E10FC6
.endif

.if ROM_VERSION = 0
;; Inherit: <Apple2gsSlots:SMARTPORT_TRIES>
SMARTPORT_TRIES = 4
.endif

.if ROM_VERSION = 3
;; The tries that are left for a call to a device on the bus. Slot 5's ROM page sets it.
SmartPortTries = $E10FCB
.else
;; The tries that are left for a call to a device on the bus. <SmartPortCall> sets it in ROM 00, and slot 5's ROM page
;; in ROM 01.
SmartPortTries = $E10FC7
.endif

.if ROM_VERSION = 3
;; The caller's speed register.
SmartPortSpeed = $E10FCC
.else
;; The caller's speed register.
SmartPortSpeed = $E10FC8
.endif

;; The caller's page zero, from <SavedPage> on.
SavedZeroPage = $E114E2

;; SmartPort's own page zero, while the interrupts have the caller's.
OwnZeroPage = $E11512

; The boot of the 5.25-inch disk. All but <BootSlotTimes16> are Boot.asm's memory, most with `Boot` before the name.

;; The pointer to the page the sector goes to, low byte first.
BootPointer = LowResBase

;; The slot times 16, for the switches' addresses.
SlotTimes16 = ScrollBaseHigh

;; The byte that is tried for a nibble.
BootScratch = Address1

;; The sector to read.
BootSectorNumber = Address1High

;; The track to read.
BootTrack = Address3High

;; The slot times 16 again, for the boot sector.
BootSlotTimes16 = $4F

;; The six bits of each nibble, indexed by the nibble: only from $96, at $036C.
ReadTranslate = $02D6

;; Where the boot sector and a boot block go.
BootSector = $0800

.if ROM_VERSION = 0
;; Where <RunCall> finds the caller's return address on the stack.
CALLER_RETURN = 10
.elseif ROM_VERSION = 1
;; Where <RunCall> finds the caller's return address on the stack.
CALLER_RETURN = 7
.endif
