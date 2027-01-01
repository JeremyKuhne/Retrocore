; rom: $5600-$63FF sha256=8db0bd32520c84a65b4f492b0bffb5fc71e2f1fb1dbd5618470e48f59316b623
; bank: $FF
; a16: $5BD9-$5BDB
; a16: $6034-$604F
; a16: $6066-$60A1
; a16: $61D8-$61DA
; i16: $5BD6-$5BE0
; i16: $6037-$60A7
; i16: $61FC-$61FE
; data: $5A67-$5A7B
; data: $6165-$616A
; data: $625B-$63FF
;; The names of the Apple IIgs's SmartPort, ROM 03, $5600-$63FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

.include "../IIeEquates.asm"

;; There is no such command.
;; Also: BADCMD (IIGSFR87)
ERROR_BAD_COMMAND = 1

;; The command `WriteBlock`.
COMMAND_WRITE_BLOCK = 2

;; The bit of <SpeedRegister> that makes the machine slow while slot 6's motor is on.
SPEED_SLOT_6_MOTOR = 4

;; The command `Init`.
COMMAND_INIT = 5

;; The command `Read`. `Write` comes after it.
COMMAND_READ = 8

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; <ReceivePacket>'s error for a packet with a wrong checksum.
BAD_CHECKSUM = 16

;; The bit of <StateRegister> that writes auxiliary memory from $0200 to $BFFF.
STATE_AUX_WRITE = 16

;; Unit 0 does not have the command. In ROM 03 also for a unit from $7F on, and for Init of another unit than 0.
;; Also: BADUNIT (IIGSFR87)
ERROR_BAD_UNIT = 17

;; <ReceivePacket>'s error for a packet that does not end where it should.
NO_PACKET_END = 32

;; The bit of <StateRegister> that reads auxiliary memory from $0200 to $BFFF.
STATE_AUX_READ = 32

;; Unit 0 does not have the control or status code.
;; Also: BADCTL (IIGSFR87)
ERROR_BAD_CONTROL = 33

;; The device failed: ProDOS's error for every one that it does not have.
;; Also: IOERROR (IIGSFR87)
ERROR_IO = 39

;; There is no such unit.
;; Also: NODRIVE (IIGSFR87)
ERROR_NO_DRIVE = 40

;; The disk cannot be written.
;; Also: NOWRITE (IIGSFR87)
ERROR_WRITE_PROTECTED = 43

;; There is no disk.
;; Also: OFFLINE (IIGSFR87)
ERROR_OFFLINE = 47

;; The bit of a command for an extended call, with addresses of 4 bytes.
COMMAND_EXTENDED = 64

;; Errors from here on count as not fatal: ProDOS gets none.
ERROR_SOFT = 64

;; <OutputState>: the next character printed turns 80 columns on instead.
TURN_ON_80 = 64

;; ProDOS's number of slot 5's first unit.
PRODOS_UNIT = 80

;; X for the built-in IWM's switches: slot 6 times 16.
IWM_SWITCHES = 96

;; What <FindDevices> gives Init after a packet that no device on the bus took.
BUS_FAILED = 128

;; The bit of <CommandCounts> for a command that sends data to the device.
COMMAND_SENDS = 128

;; The bit of <SpeedRegister> that picks the fast speed.
SPEED_FAST = 128

;; <OutputState>: the next character becomes the cursor.
TAKE_CURSOR = 129

;; <SmartPortValid> while the devices have their units.
SMARTPORT_VALID = 165

;; The bytes of a block.
BLOCK_SIZE = 512

;; What has <SlotArbiterVector> put the slots of X back.
ARBITER_PUT_BACK = 768

;; The tries to send a packet.
SEND_TRIES = 1000

;; A bit for each command, from bit 0 for `Status`: set when the RAM disk takes something from the buffer, and clear for
;; `Status`, `ReadBlock` and `Read`, which put something there.
RAM_DISK_TAKES = 7932

;; Inherit: <Apple2gsFunctions:PRODOS_ENTRY>
PRODOS_ENTRY = 48896

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16711680

;; The pointer to the page the sector goes to, low byte first.
BootPointer = $26

;; The slot times 16, for the switches' addresses.
SlotTimes16 = $2B

;; The byte that is tried for a nibble.
BootScratch = $3C

;; The sector to read.
BootSectorNumber = $3D

;; The exclusive OR of a packet's bytes.
PacketChecksum = $40

;; The first byte of page zero that SmartPort uses.
SavedPage = $40

;; The track to read.
BootTrack = $41

;; The bits 7 of the next group to send, the first byte's in bit 6, with bit 7 set.
GroupHighBits = $41

;; The bits 7 of the odd bytes still to come.
OddHighBitsLeft = $41

;; The buffer or the list, with its bank, for the drivers and in an extended call.
BufferPointer = $42

;; ProDOS's call: the command, the unit, the buffer and the block.
ProDosCall = $42

;; The command: the first byte of a command packet.
Command = $45

;; The command's count of parameters. It is the unit until <UnitCall> has found the device.
ParameterCount = $46

;; The fourth byte of an extended call's buffer.
BufferTop = $47

;; A standard call's parameters after its unit: the buffer in 2 bytes, then the others.
Parameters = $47

;; The parameters after the buffer, for the drivers and in an extended call. ProDOS's status goes here too.
DeviceParameters = $48

;; A packet's count of groups. The bytes from here to $54 get the header of a packet, last byte first.
PacketGroups = $4E

;; The slot times 16 again, for the boot sector.
BootSlotTimes16 = $4F

;; A packet's count of bytes before the groups.
OddBytes = $4F

;; The next group to send.
GroupBytes = $50

;; The size of a packet to send, low byte first.
PacketSize = $50

;; The status of the packet received, and a driver's error. A driver's count of bytes comes after it.
PacketStatus = $50

;; The return address, and then the call's list of parameters.
ListPointer = $57

;; The contents of a packet.
PacketPointer = $57

;; The groups in the contents: those after <GroupBytes>, for a packet to send.
GroupPointer = $5B

;; The bits of the size still to divide.
BitsLeft = $5F

;; The first byte of the checksum received.
ChecksumBits = $5F

;; The bits 7 of the group being received.
GroupBits = $5F

;; The bits 7 of the odd bytes to send, the first byte's in bit 6, with bit 7 set.
OddHighBits = $5F

;; The list's count of parameters, until <UnitCall> puts it in <ParameterCount>.
ListCount = $60

;; The unit of the device, in place of <ListCount>.
Unit = $60

;; The type of the packet to send.
PacketType = $61

;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; The six bits of each nibble, indexed by the nibble: only from $96, at $036C.
ReadTranslate = $02D6

;; Where the boot sector and a boot block go.
BootSector = $0800

;; Inherit: <Apple2gsDisk35:CallDrives>
CallDrives = $3C00

;; The keyboard's interrupt and mode register (KMSTATUS): bit 4 lets the ADB microcontroller's data interrupt.
KeyboardMouseStatus = $C027

;; The video graphics controller's register: bit 7 shows Super Hi-Res, and bit 0 lets the bank address choose the
;; auxiliary memory.
VideoMode = $C029

;; The slot register: a bit for each slot but 3, set when it has the card's ROM, clear for the built-in device's.
SlotRomSelect = $C02D

;; The speed register: bit 7 is the fast speed, and bits 0-3 slow the machine down while the disk motors of slots 4-7
;; run.
SpeedRegister = $C036

;; The Mega II's interrupt enables: bit 3 is the vertical blanking's.
MegaInterruptEnable = $C041

;; The Mega II's interrupt flags, whose bit 5 is annunciator 3.
MegaInterruptFlags = $C046

;; The state register: the language card's and the auxiliary memory's switches in one byte.
StateRegister = $C068

;; Goes to the firmware's BRK handler, in native mode.
NativeBreakEntry = $C071

;; Goes to the firmware's interrupt handler, for an IRQ in either mode or a BRK in emulation mode.
InterruptEntry = $C074

;; Goes to the firmware's ABORT handler.
AbortEntry = $C079

;; Goes to the firmware's COP handler.
CoprocessorEntry = $C07B

;; Turns stepper phase 0 off; Phase0Off + n * 2 turns phase n off (n = 0-3).
;;
;; The head moves when the phase next to the one that holds it is turned on and the old one off, half a track at a
;; time: DOS's seek routine (<Dos33:DiskII::MoveHead>) steps it so, and the boot ROM (<Boot16:Boot>) drives it out to
;; track 0 this way.
;; See: <Phase0On>, <Dos33:DiskII::MoveHead>, <Boot16:Boot>
;; Also: PHASEOFF (DOS33, DOS31)
Phase0Off = $C080

;; Inherit: <Apple2gsFunctions:PrintMessage>
PrintMessage = $C080

;; Turns stepper phase 0 on; Phase0On + n * 2 turns phase n on (n = 0-3).
;; See: <Phase0Off>
;; Also: PHASEON (DOS33, DOS31)
Phase0On = $C081

;; Turns stepper phase 1 off.
Phase1Off = $C082

;; Turns stepper phase 1 on.
Phase1On = $C083

;; Turns stepper phase 2 off.
Phase2Off = $C084

;; Turns stepper phase 2 on.
Phase2On = $C085

;; Turns stepper phase 3 off.
Phase3Off = $C086

;; Turns stepper phase 3 on.
Phase3On = $C087

;; Turns off the motor of the card's selected drive.
;;
;; The Disk II keeps the motor running for about a second after this, so a call that follows soon finds it still
;; turning.
;; See: <MotorOn>
;; Also: MOTOROFF (DOS33)
MotorOff = $C088

;; Turns on the motor of the card's selected drive: <SelectDrive1> and <SelectDrive2> choose which.
;;
;; A motor that was off takes a moment to come up to speed, which <Dos33:Rwts> waits for (<Dos33:MotorTime>).
;; See: <MotorOff>, <SelectDrive1>, <SelectDrive2>, <Dos33:Rwts>
;; Also: MOTORON (DOS33)
MotorOn = $C089

;; Selects drive 1 of the card; while the motor is on (<MotorOn>), the selected drive runs.
;; See: <SelectDrive2>
;; Also: DRV1EN (DOS33)
SelectDrive1 = $C08A

;; Selects drive 2 of the card.
;; See: <SelectDrive1>
;; Also: DRV2EN (DOS33)
SelectDrive2 = $C08B

;; Turns Q6 off and returns the data latch: in read mode, the nibble being read.
;;
;; With Q6 and Q7 off, the controller shifts bits from the disk into the latch, and a nibble is complete when bit 7
;; is set, so a reader reads it until bit 7 is 1. In write mode, Q6 off shifts the loaded nibble out to the disk. A
;; stopped disk leaves the latch unchanged, which RWTS reads to tell whether a drive is turning.
;; See: <LoadLatch>, <ReadMode>, <WriteMode>
;; Also: Q6L (DOS33, DOS31)
DataLatch = $C08C

;; Turns Q6 on: load mode in write mode, or sense write protect in read mode.
;;
;; In write mode, storing a nibble here loads it into the latch for the controller to write. In read mode, with Q6
;; on, reading <ReadMode> returns the write-protect switch in bit 7.
;; See: <DataLatch>, <ReadMode>, <WriteMode>
;; Also: Q6H (DOS33, DOS31)
LoadLatch = $C08D

;; Turns Q7 off: read mode.
;;
;; With Q6 off as well, the controller reads nibbles into the latch at <DataLatch>. With Q6 on, it returns the
;; write-protect switch in bit 7.
;; See: <WriteMode>, <DataLatch>, <LoadLatch>
;; Also: Q7L (DOS33, DOS31)
ReadMode = $C08E

;; Turns Q7 on: write mode.
;;
;; With Q6 on as well, the value stored is loaded into the latch; then each read of <DataLatch> shifts it out to the
;; disk, one bit every 4 cycles.
;; See: <ReadMode>, <LoadLatch>, <DataLatch>
;; Also: Q7H (DOS33, DOS31)
WriteMode = $C08F

;; Starts the machine from the AppleTalk network, with the network on the printer port, slot 1.
StartFromNetwork1 = $C1E0

;; Starts the machine from the AppleTalk network, with the network on the modem port, slot 2.
StartFromNetwork2 = $C2E0

;; Byte 5 of slot 3's ROM, $38 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature1 = $C305

;; Byte 7 of slot 3's ROM, $18 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature2 = $C307

;; Inherit: <Apple2gsSlots:SmartPortSlot::ClearForMessage>
ClearForMessage = $C585

;; Inherit: <Apple2gsSlots:SmartPortSlot::CommandCounts>
CommandCounts = $C59B

;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit1>
TopBit1 = $C5A8

;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit2>
TopBit2 = $C5B8

;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit3>
TopBit3 = $C5C8

;; Inherit: <Apple2gsSlots:SmartPortSlot::TopBit4>
TopBit4 = $C5D8

;; Inherit: <Apple2gsSlots:SmartPortSlot::PacketStart>
PacketStart = $C5E8

;; Releases the $C800 expansion ROM: reading or writing it deselects every slot's.
;; Also: CLRROM (A2RM79, IIEROM82, IIETRM85)
ExpansionRomOff = $CFFF

;; AppleSoft's CHKCOM: takes a comma from the program, or stops with a syntax error.
;; <Apple2gsMonitor:ReadHorizontalLine> calls it.
BasicTakeComma = $DEBE

;; BASIC's cold start, which clears its program.
;; Also: BASIC (A2RM78, A2RM79, IIEROM82, IIETRM85)
BasicColdStart = $E000

;; BASIC's warm start, <BasicColdStart>'s second entry: it keeps the program in memory.
;; Also: BASIC2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
BasicWarmStart = $E003

;; AppleSoft's GETBYT: evaluates an expression into X, a byte. <Apple2gsMonitor:ReadHorizontalLine> calls it.
BasicReadByte = $E6F8

;; AppleSoft's jump to its ILLEGAL QUANTITY error, near its lo-res statements.
BasicRejectLine = $F206

;; Where AppleSoft puts a lo-res line's endpoints in order and reads its row.
BasicOrderLine = $F20C

;; The Toolbox's dispatcher: calls the function whose number is in X, in native mode with 16-bit registers.
;; Also: DISPATCH1 (IIGSFR87)
ToolDispatcher = $E10000

;; The vector of the Monitor's Control-Y command, a JML that a program may change; at first it goes back to
;; <Apple2gsMonitor:Commands::UserFromVector>.
;; Also: CTRLYVECTOR (IIGSFR87)
UserCommandVector = $E100A0

;; The character that Control-^ gave the cursor, or the firmware's own: $FF in 40 columns and 0 in 80.
CursorCharacter = $E10135

;; What the output routine does with the next character.
;;
;; Bit 7 makes it the cursor (<TAKE_CURSOR>), and bit 6 turns 80 columns on instead of printing it (<TURN_ON_80>).
;; It is 1 once a character has become the cursor, until <Apple2gsMonitor:CheckCursorTaken> clears it.
OutputState = $E10137

;; The speed the firmware goes back to when it returns to a program: <SPEED_FAST> or 0.
ProgramSpeed = $E10138

;; What the firmware puts in <SlotRomSelect>, from the Control Panel's slot settings.
SlotRomSettings = $E10139

;; The bank of the address before a command's "<", or of the number just typed.
TypedBank = $E1013E

;; The bank of a command's destination, which "<" sets: the bank of <Address4>.
DestinationBank = $E1013F

;; Bit 7: whether the Option key was down when the firmware reset the keyboard.
;;
;; The Monitor's commands use the byte for a number's fourth byte later.
OptionKeyAtPowerUp = $E10141

;; The heartbeat task that copies text page two, for <Apple2gsMonitor:ToggleTextPage2Copy>. The firmware builds it in
;; memory at reset.
TextPage2Task = $E10170

;; Bits 7-6 of a byte of the ADB microcontroller's memory, $E8, which ROM 03 reads at power-up.
MicrocontrollerFlags = $E101A5

;; Where the AppleTalk network is: 0 for nowhere, 1 for the printer port and 2 for the modem port.
NetworkPort = $E101C1

;; The jump to the slots' arbiter, which says whether a slot has what a caller needs. The ROM's own only looks at the
;; switches.
;; In: A = the slot in bits 0-2, bit 3 set for its card and clear for what is built in; <ARBITER_PUT_BACK> puts back
;; Out: X = the slots as they were, for the call that puts them back; carry = set when the slot is not as
;;   asked
SlotArbiterVector = $E10208

;; The Control Panel's text width: 0 for 40 columns, and other values for 80.
SettingColumns = $E102D9

;; The Control Panel's startup device: 0 to scan the slots, 1 to 7 for a slot, 8 and up for the RAM disk, the ROM disk
;; and, in ROM 03, the network.
SettingStartup = $E102E8

;; What the call is: bit 7 is set for one with ProDOS's parameters in page zero, which a start makes too, and bit 6 for
;; a start. Slot 5's ROM page sets it.
SmartPortCallKind = $E10FB0

;; The error of the call, before <ReturnedError> makes it ProDOS's. The message for a disk that does not start goes by
;; it.
DiskError = $E10FB1

;; The tries that are left to receive.
ReceiveTries = $E10FB1

;; The tries that are left to send, low byte first: the high byte is two bytes on.
SendTries = $E10FB1

;; The error that the caller gets.
ReturnedError = $E10FB2

;; What the caller gets in X and Y, the count of bytes, or of blocks for ProDOS's status. It starts as a SmartPort
;; call's return address, which a call that ends before it gets to a device leaves there.
ReturnedCounts = $E10FB4

;; <SMARTPORT_VALID> while the devices have their units. The 3.5-inch drives' code looks for its drives again when it is
;; not.
SmartPortValid = $E10FB6

;; <SmartPortValid> with all bits turned over.
SmartPortValidCheck = $E10FB7

;; The count of devices.
DeviceCount = $E10FB8

;; <PacketSize> during the tries to send.
SavedSize = $E10FB9

;; What <FindDevices> gives Init. 0 is for the start of the machine.
InitParameter = $E10FBB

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

;; The caller's <SlotRomSelect>.
SavedSlotRoms = $E10FC6

;; The slots as <SlotArbiterVector> says they were, a word.
SavedArbiterSlots = $E10FC7

;; The caller's processor status, for <ServeInterrupts>.
CallerStatus = $E10FC9

;; The <SettingStartup> that <UnitMap> was made for.
StartupUsed = $E10FCA

;; The tries that are left for a call to a device on the bus. Slot 5's ROM page sets it.
SmartPortTries = $E10FCB

;; The caller's speed register.
SmartPortSpeed = $E10FCC

;; Two bytes that the start of SmartPort clears, and that nothing else in the ROM uses.
ClearedAtStart = $E10FCD

;; The caller's page zero, from <SavedPage> on.
SavedZeroPage = $E114E2

;; SmartPort's own page zero, while the interrupts have the caller's.
OwnZeroPage = $E11512

;; Bit 15: whether the RAM disk has a directory.
;; See: <Apple2gsMemory:RamDiskFormatted>
RamDiskFormatted = $E1164A

;; What a ROM disk starts with: <RomDiskName>.
RomDisk = $F00000

;; The code of a ROM disk.
RomDiskEntry = $F00007

;; Has the AppleTalk network start again after a reset: goes to <Apple2gsAppleTalk:ResetNetwork>.
ResetNetwork = $FE0010

;; Inherit: <InitializeSmartPort>
;; The power-up code comes here.
StartDiskPort = $FF5600

;; Inherit: <ServeInterrupts>
;; The 3.5-inch disk firmware comes here after each side of a track that it formats.
SmartPortService = $FF5603

;; Inherit: <SmartPortCall>
CallSmartPort = $FF5606

;; Turns drive 1 on in slot 6, moves its head to track 0, waits for a nibble, and makes <ReadTranslate> as the Disk II's
;; ROM does.
;;
;; Slot 6's ROM page calls it in emulation mode, with the data bank 0.
;; In: Y = 0
;; Out: carry = set when no nibble came
;; Out: BootPointer = <BootSector>, BootSectorNumber = 0, BootTrack = 0, Y = $7F
StartDisk525 = $FF5609

;; Shows the message "Not a startup disk!" for slot 6's ROM page, as <ShowStartError> does.
;; Out: A = <ERROR_IO>, carry = set
;; Out: DBR = 0 after a message, and otherwise the caller's
ShowNoDisk = $FF5671

;; Sends a packet to a device on the bus: waits for its ACK, raises REQ, writes the packet, and waits for ACK to fall.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device was not there (clear for that in ROM 03), or did not take the packet
SendPacket = $FF567A

.scope SendPacket

;; The device did not take the packet, or did not send one.
Fail = $FF57E4

.endscope


;; Waits a few cycles. Nothing calls this.
UnusedDelay = $FF57F3

;; No packet came: ends <ReceivePacket> with REQ low and the carry set.
NoPacket = $FF57FA

;; Writes a byte to the bus once the IWM can take it, without the checksum.
;; In: A = the byte, X = <IWM_SWITCHES>
;; Keeps: A, X, Y
SendByte = $FF57FD

;; Receives a packet from the bus: waits for the device's ACK, raises REQ, reads the packet, and lowers REQ once ACK has
;; fallen. After a bad packet REQ stays high. Interrupts are let in while it waits.
;; In: PacketPointer = where the contents go
;; Out: carry = set for an error, with A = <BAD_CHECKSUM> or <NO_PACKET_END>, or without a packet
;; Out: PacketStatus = the device's error or 0
;; Out: PacketGroups, OddBytes = the size of the contents, divided by seven
ReceivePacket = $FF5806

;; Reads the next byte from the bus.
;; Out: A = the byte, with bit 7 set
;; Keeps: X, Y
ReadByte = $FF5944

;; Lets the interrupts in for a moment, when the caller had them on, with the caller's page zero and speed.
;; In: DBR = $E1
;; Keeps: DBR
ServeInterrupts = $FF594F

;; Writes a 0, as $80, to the bus, with the checksum. Falls into <SendChecked>.
;; In: X = <IWM_SWITCHES>
;; Keeps: X
SendZero = $FF597B

;; Writes a byte to the bus once the IWM can take it, and adds it to the checksum.
;; In: A = the byte with bit 7 set, X = <IWM_SWITCHES>
;; Keeps: X
SendChecked = $FF597D

;; Resets the devices on the bus, which lose their units: phases 0 and 2 on for 80 ms, then none for 10 ms. Falls into
;; <WaitMilliseconds>.
ResetBus = $FF598A

;; Waits.
;; In: Y = the milliseconds
WaitMilliseconds = $FF59A2

;; Waits about a millisecond, at the normal speed.
;; Out: X = 0
;; Keeps: A, Y
WaitMillisecond = $FF59A9

;; Enables the bus: turns phases 1 and 3 on.
;; Out: X = <IWM_SWITCHES>
EnableBus = $FF59C4

;; Turns the four phases off: the bus is not enabled, and REQ is low.
;; Out: X = <IWM_SWITCHES>
IdleBus = $FF59D2

;; Sends the contents of a write or of a control list, in up to 1,000 tries. When none succeeds, finds the bus's devices
;; again.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
;; Out: DBR = $FF, or $E1 when the device did not take it
SendData = $FF59E6

.scope SendData

;; The device took it.
Return = $FF59F4

.endscope


;; Sends a command packet, in up to 1,000 tries. When none succeeds, finds the bus's devices again and falls into
;; <SendWithTries> for as many more.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
SendCommand = $FF59F5

;; Sends a packet, in up to 1,000 tries.
;; In: PacketPointer = the contents, PacketSize = their size
;; In: Unit = the unit, PacketType = the packet's type
;; Out: carry = set when the device did not take it
SendWithTries = $FF5A0B

;; Receives a packet, in up to 5 tries.
;; In: PacketPointer = where the contents go
;; Out: carry = set without a good packet
;; Out: PacketStatus = the device's error or 0
;; Out: PacketGroups, OddBytes = the size of the contents, divided by seven
ReceiveWithTries = $FF5A48

;; The whole sevens in the first 0, 256 or 512 bytes of a size, by its high byte.
PageQuotients = $FF5A67

;; What is left of them.
PageRemainders = $FF5A6A

;; The whole sevens in each bit of a size's low byte, from bit 3 at 1 to bit 7 at 5. The first is for the low bits.
BitQuotients = $FF5A6D

;; What is left of them.
BitRemainders = $FF5A73

;; The last byte of each half of the whole pages, by the count of pages. Nothing reads the first.
PageLastBytes = $FF5A79

;; Works out what <SendPacket> needs of a packet before the first byte goes out: its groups and odd bytes, its checksum,
;; and the bits 7 of the odd bytes and of the first group.
;;
;; The size is divided by seven with tables: the high byte gives the first quotient and remainder, and each bit of the
;; low byte from bit 7 to bit 3 adds its own. Its three low bits are a remainder already.
;; In: PacketPointer = the contents, PacketSize = their size, up to 767
;; Out: PacketGroups, OddBytes = the size divided by seven, PacketChecksum = the checksum of the contents
;; Out: OddHighBits, GroupHighBits, GroupBytes = the first bytes to go out, GroupPointer = the second group
PreparePacket = $FF5A7C

;; Turns the IWM's motor line off, and writes its mode until it has it.
;; In: Y = the mode
;; Out: DBR = $FF
;; Keeps: X, Y
WriteIwmMode = $FF5B4C

;; Waits until the IWM's motor line is off, and then about a millisecond more, for a program that used a drive just
;; before.
;; Out: DBR = $FF
;; Keeps: Y
WaitMotorOff = $FF5B66

;; Gives the size of the packet that came, 7 * <PacketGroups> + <OddBytes>.
;; Out: A = the low byte, Y = the high byte
GetPacketSize = $FF5B8B

;; Slot 5's ROM page comes here, in native mode with 8-bit registers, and gets back with RTL.
;; In: carry = set to start from the disk
;; In: SmartPortCallKind = the kind of call
;; Out: A = the error or 0, carry = set for an error, or what <StartFromDisk> gives for a start
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first
;; Out: DBR = $E1, or 0 after a start's message
SmartPortCall = $FF5BAD

;; Runs a call: reads its parameters into page zero, in the order that a device gets them in a command packet, and goes
;; on to <ControllerCall> for unit 0 and to <UnitCall> for a device.
;;
;; A SmartPort call has its command after the jsr, then the address of its list, 2 bytes or an extended call's 4. ProDOS
;; has its parameters in page zero. The caller's page zero from <SavedPage> on is put back at the end, but in ROM 00 and
;; ROM 01 a SmartPort call has changed <ListPointer>'s 4 bytes before it is saved.
;; In: SmartPortCallKind = the kind of call
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first
;; Out: DBR = $E1
RunCall = $FF5BB4

.scope RunCall

;; Ends with the error in A.
Error = $FF5C4E

.endscope


;; A call to unit 0, SmartPort itself: Status with code 0, Init, and Control with codes 0 and 1, which it refuses since
;; no device here interrupts.
;; Out: DBR = $E1
ControllerCall = $FF5C9E

;; A call to a device: finds which it is by <UnitMap> and calls the RAM disk's, the ROM disk's or the 3.5-inch drives'
;; code, or goes on to <BusCall>.
;; In: ParameterCount = the caller's unit, ListCount = the list's count of parameters
;; Out: DBR = $E1
UnitCall = $FF5D01

;; A call to a device on the bus: sends the command, the contents that go with it, and receives the answer. Without a
;; good answer the call starts again, up to 3 times.
;; In: Command = the command, ParameterCount = its count, and the parameters
;; In: Unit = the unit, PacketPointer = <Command>'s address, PacketSize = 9
;; Out: DBR = $E1
BusCall = $FF5D8F

;; Ends a call: gives ProDOS a status in its own terms, and one of its own errors for every other, or none for those
;; from <ERROR_SOFT> on; gives the disk port, page zero and the interrupts back to the caller.
;; In: PacketStatus = the error or 0, DBR = $E1
;; Out: A = the error or 0, carry = set for an error
;; Out: X, Y = the count of bytes given, or of blocks for ProDOS's status, low byte first
;; Out: DBR = $E1
;; Entry:
;;   SetError = with the error in A
;;   Finish = with the error in A that the caller gets, and DBR = $E1
EndCall = $FF5E41

.scope EndCall

;; Keeps the error in A, and makes it ProDOS's for its calls.
SetError = $FF5E67

;; Gives the error in A to the caller.
Finish = $FF5E8D

.endscope


;; Puts a standard call's parameters where an extended call's are, for the code that is not on the bus.
;; In: Parameters = the list from its third byte
;; Out: BufferPointer = the buffer, with bank 0, and the rest from <DeviceParameters>, with zeros after them
MoveParameters = $FF5EAB

;; Leaves the IWM for the 5.25-inch drives: the motor line off, the bus not enabled, and the mode 0.
;; Out: DBR = $FF
ReleaseIwm = $FF5ED0

;; Gives the devices their units: the RAM disk first, the ROM disk, the 3.5-inch drives, and those on the bus, each when
;; it takes Init. After a failure of the bus only the devices on the bus get theirs again.
;; In: A = 0, <BUS_FAILED> after a failure, or in ROM 03 $40 when the devices may have changed: Init's parameter
;; Out: DeviceCount = the count of devices, SmartPortValid = <SMARTPORT_VALID>
;; Out: DBR = $E1
FindDevices = $FF5F03

;; Makes the device that the Control Panel starts from unit 1, and moves those before it up by one: the RAM disk or the
;; ROM disk, or the first drive when neither is chosen.
;; In: DBR = $E1
;; Keeps: DBR
MapUnits = $FF5FD9

;; Stores a count for <EndCall> to give the caller in X and Y.
;; In: A = X's, Y = Y's
SetCounts = $FF601C

;; Makes bank 0 the data bank.
;; Out: DBR = 0
;; Keeps: A, X, Y
UseBank0 = $FF6026

;; Makes bank $E1 the data bank, where the firmware's memory and the switches are.
;; Out: DBR = $E1
;; Keeps: A, X, Y
;; Entry:
;;   SetBank = with the bank twice on the stack
UseBankE1 = $FF602B

.scope UseBankE1

;; Takes the bank from the stack, twice.
SetBank = $FF602E

.endscope


;; Saves the caller's page zero from <SavedPage> on, and turns the internal ROM of slot 6 on, and in ROM 00 and ROM 01
;; slot 5's too.
;; Keeps: DBR
SaveZeroPage = $FF6031

;; Puts back what <SaveZeroPage> saved.
;; Keeps: DBR
RestoreZeroPage = $FF6063

;; Saves SmartPort's own page zero while the interrupts have the caller's.
;; Keeps: DBR
SaveOwnZeroPage = $FF6089

;; Puts back what <SaveOwnZeroPage> saved.
;; Keeps: DBR
RestoreOwnZeroPage = $FF609C

;; Gets ready to call the code of a device that is not on the bus. ProDOS's status goes to <DeviceParameters>, for
;; <EndCall>.
;; In: DBR = $E1
;; Keeps: DBR
;; Out: A = the count of parameters, X = the unit
PrepareDriver = $FF60AF

;; Reads block 0 of the first device to $0800, for the start of the machine and `PR#5`. Goes to <ShowStartError> after
;; an error, and when it is not a boot block, whose first byte is 1 and whose second is not 0.
;; Out: carry = clear, with X = <PRODOS_UNIT>, the unit for the boot block; set when nothing starts, with A = <ERROR_IO>
;; Out: DBR = $E1, or 0 after a message
StartFromDisk = $FF60C5

;; Clears the screen and says why no disk starts, unless the start of the machine looks at one slot after another:
;; <SlotPointer> is at the slot's ROM page then.
;; In: DiskError = the error
;; Out: A = <ERROR_IO>, carry = set
;; Out: DBR = 0 after a message, and otherwise the caller's
ShowStartError = $FF6112

;; ProDOS's call to read the first block: `ReadBlock`, slot 5's first unit, the buffer and the block.
StartCall = $FF6165

;; Starts SmartPort as the power comes on, and finds the devices.
;; Keeps: DBR
InitializeSmartPort = $FF616B

;; Runs a command of the RAM disk's, by a function of the Toolbox's RAM disk. The function reads the parameters from
;; page zero.
;; In: Command = the command, and the parameters from <BufferPointer> on
;; Out: PacketStatus = the error or 0, carry = set for an error
;; Keeps: DBR
CallRamDisk = $FF61B4

;; Finds the bank of a buffer in bank 0 or $E0 for a caller that has auxiliary memory turned on: bank 1 or $E1 when the
;; buffer is in the part that switches. The switches are turned off, for the RAM disk's code uses whole banks.
;; In: BufferPointer = the buffer, DBR = $E1
;; Keeps: DBR
FindBufferBank = $FF6211

;; Calls the code of the ROM disk, at <RomDiskEntry>. The machine has none of its own: a card has it. Init looks for its
;; name first.
;; Out: PacketStatus = the error or 0, carry = set for an error
CallRomDisk = $FF622B

;; What a ROM disk starts with, in characters with bit 7 set.
RomDiskName = $FF625B

;; Sets the stack pointers kept for the firmware at $010100, and the JMLs in memory such as
;; <Apple2gsMonitor:DispatchFunction>.
SetFirmwareVectors = $FF7600

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF8F3B

