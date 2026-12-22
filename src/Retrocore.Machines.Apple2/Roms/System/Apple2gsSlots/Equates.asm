; retrocore: style=strict
;; What the slots' pages use of the rest of the firmware, and their memory.

; The pages' signatures.

;; The byte at $Cn0B that says the page has Pascal 1.1's entries.
PASCAL_SIGNATURE = $01

;; The kind of device at $Cn0C: an X-Y pointing device.
PASCAL_POINTING_DEVICE = $20

;; The kind of device at $Cn0C: a serial or parallel card.
PASCAL_SERIAL_CARD = $31

;; The byte at $CnFB that says the page is a mouse's.
MOUSE_CARD = $D6

;; A character's bits without bit 7.
ASCII_BITS = %01111111

; The mouse.

;; Pascal's error for a call that a device does not have.
PASCAL_BAD_MODE = 3

;; What <KeyboardMouseStatus> has clear while the mouse has nothing new: bit 7, which BIT and LDA put in N.
MOUSE_DATA_FULL = %10000000

;; The bit of <KeyboardMouseStatus> that turns the mouse's interrupt on.
MOUSE_INTERRUPT_ENABLE = %01000000

;; The bit of <KeyboardMouseStatus> that is clear when <MouseData> has X's byte next, and set when it has Y's.
MOUSE_Y_NEXT = %00000010

;; The mouse's data register: X's movement and button 1, then Y's movement and button 0.
MouseData = $C024

;; The mouse's mode, <MouseMode> for slot 4. Bits 7 and 6 are <MouseLimitsX>'s.
MouseSlotMode = MouseMode + 4

;; The bits of the mouse's mode: on, and an interrupt for a movement, a button, and the vertical blanking.
MOUSE_MODES = %00001111

;; The bits of the mouse's mode for its own interrupts, a movement's and a button's.
MOUSE_MODE_INTERRUPTS = %00000110

;; The bit of the mouse's mode, and of <MouseStatus>, for the vertical blanking's interrupt.
MOUSE_VERTICAL_BLANK = %00001000

;; Inherit: <Apple2gsFunctions:MouseCall>
MouseCall = $9C51

;; The offset in <MouseCall::Calls> of INITMOUSE's call.
MOUSE_CALL_INITIALIZE = 0

;; The offset in <MouseCall::Calls> of CLAMPMOUSE's call.
MOUSE_CALL_CLAMP = 2

;; The offset in <MouseCall::Calls> of READMOUSE's call.
MOUSE_CALL_READ = 4

;; The offset in <MouseCall::Calls> of BASIC's call.
MOUSE_CALL_BASIC = 6

;; The offset in <MouseCall::Calls> of HOMEMOUSE's call.
MOUSE_CALL_HOME = 8

;; Inherit: <Apple2gsFunctions:PrintMessage>
PrintMessage = $C080

;; <PrintMessage> for a number of 16 bits. The registers have 16 bits before it and 8 after it.
PrintMessage16 = $C085

; SmartPort.

;; Inherit: <Apple2gsMonitor:Startup::PowerUp::NextSlot>
StartNextSlot = $FABA

;; Inherit: <Apple2gsMonitor:SetText>
SetText = $FB39

;; What the SmartPort code was called for: <CALL_PRODOS> and <CALL_START>.
SmartPortCallKind = $E10FB0

;; The bit of <SmartPortCallKind> for a call in ProDOS's page zero, not after the JSR. A start makes such a call too.
CALL_PRODOS = %10000000

;; The bit of <SmartPortCallKind> for a start from the disk.
CALL_START = %01000000

;; The error that chooses the message for a disk that does not start.
DiskError = $E10FB1

;; What the SmartPort code counts down as it tries a call again.
SmartPortTries = $E10FC7

;; What <SmartPortTries> starts as.
SMARTPORT_TRIES = 4

;; The speed register before a SmartPort call.
SmartPortSpeed = $E10FC8

;; The bit of <SpeedRegister> that makes the machine slow while slot 6's motor is on.
SPEED_SLOT_6_MOTOR = %00000100

;; The bit of <ShadowRegister> that stops the copy of Super Hi-Res.
SHADOW_NO_SUPER_HI_RES = %00001000

;; The SmartPort code: runs a call, or starts from the disk.
;; In: carry = set to start from the disk
;; In: SmartPortCallKind = the kind of call
;; Out: A = the error, carry = set for one
SmartPortCall = $FF6AB5

;; The byte at $CnFB of SmartPort's page: it takes extended calls.
SMARTPORT_EXTENDED = %10000000

;; ProDOS's status byte at $CnFE.
PRODOS_STATUS = %10111111

;; The page of slot 5's ROM.
SMARTPORT_SLOT_PAGE = $C5

;; The bit of <SmartPortSlot::CommandCounts> for a command that sends data to the device.
COMMAND_SENDS = %10000000

; The 5.25-inch disk. The names of the boot's memory are those of the 16-sector Disk II's ROM, Boot16.asm.

;; Turns drive 1 on in slot 6, moves its head to track 0, waits for a nibble, and makes <ReadTranslate>.
;; Out: carry = set when no nibble came
;; Out: BufferPointer = <BootSector>, Sector = 0, Track = 0, Y = $7F
StartDisk525 = $FF6549

;; Clears <DiskError> and shows the message "Not a startup disk!", unless the start of the machine looks at one slot
;; after another.
ShowNoDisk = $FF65B1

;; The page of slot 6's ROM.
DISK_SLOT_PAGE = $C6

;; X for slot 6's switches: the slot times 16.
DISK_SWITCHES = $60

;; The status register's bit that leaves interrupts out.
STATUS_NO_INTERRUPTS = %00000100

;; The searches for a field that are left: it starts at 0, and the boot gives up when the 256th makes it 0 again. Each
;; looks at up to 255 nibbles that do not start a field, and the first, from <StartDisk525>'s Y, at up to 126.
SearchesLeft = $03

;; The pointer to the page the sector goes to, low byte first. It goes on by a page after each sector.
BufferPointer = LowResBase

;; The slot times 16, for the switches' addresses.
SlotTimes16 = ScrollBaseHigh

;; The first nibble of a byte in the address field, or the count of nibbles left in the data field.
Scratch = Address1

;; The sector to read. It goes on by 1 after each.
Sector = Address1High

;; The track in the address field just read.
FoundTrack = Address3

;; The track the sector must be on: 0, until the boot sector changes it.
Track = Address3High

;; The slot times 16 again, for the boot sector.
BootSlotTimes16 = $4F

;; 86 values that have the two low bits of three bytes each.
LowBits = $0300

;; The six bits of each nibble, indexed by the nibble: only from $96, at $036C.
ReadTranslate = $02D6

;; The nibbles of low bits in a data field.
LOW_BITS_SIZE = 86

;; Where the boot sector goes. Its first byte is the count of sectors to read, and its code follows.
BootSector = $0800

;; The processor's status at the start, in slot 6's screen hole.
StartStatus = $07FE

;; The first nibble of every field's prologue.
PROLOGUE_FIRST = $D5

;; The second nibble of every field's prologue.
PROLOGUE_SECOND = $AA

;; The third nibble of an address field's prologue.
ADDRESS_MARK = $96

;; The third nibble of a data field's prologue.
DATA_MARK = $AD

; AppleTalk. The start of the machine copies a table of jumps to $E11000: until the network's code is loaded, the first
; two return at once, and the third goes to <NetworkSlot::NoPascal>.

;; The jump for the page's call at $Cn14.
NetworkControlVector = $E11000

;; The jump for BASIC's characters.
NetworkBasicVector = $E11004

;; The jump for Pascal's calls.
NetworkPascalVector = $E11008

;; The jump for a call to the network with a list of parameters, in native mode with 16-bit registers.
;; In: X = the list's address, Y = its bank
NetworkCallVector = $E11014

;; The jump that says one more routine is not to be interrupted by the network's work.
NetworkEnterVector = $E11018

;; The jump that says such a routine has ended, and does the work that waits.
NetworkLeaveVector = $E1101C

;; The address less 1 that <NetworkRunVector>'s code gives to go to.
NetworkContinuation = $E11020

;; A jump that the start of the machine does not make.
;; Out: overflow = set to go on at <NetworkContinuation>
NetworkRunVector = $E11022

;; The memory for the list of the call that starts from the network.
NetworkStartList = $E11100

;; The first two bytes of the list for the call that starts from the network: 0 and the call's number, 6.
NETWORK_START_CALL = $0600

;; The routine that <NetworkSlot::CallRoutine> goes to, with its bank.
NetworkRoutine = $84

;; Inherit: <Apple2gsSerial:SerialEntries::Basic>
SerialBasic = $FF4800

;; Inherit: <Apple2gsSerial:SerialEntries::Pascal>
SerialPascal = $FF4803

;; The bits of <StateRegister> for text page two, and for auxiliary memory to read and to write: clear for page one and
;; main memory. Page zero's is another.
STATE_PROGRAM_BANKS = %01110000
