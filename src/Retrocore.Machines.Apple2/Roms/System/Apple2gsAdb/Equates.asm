; retrocore: style=strict
;; The tools' memory, and what they use of the hardware and of the rest of the firmware.

; The microcontroller's registers. What it sends is a status byte, or the bytes of an answer.

;; Inherit: <Apple2gsFunctions:AdbData>
AdbData = $C026

;; Inherit: <Apple2gsFunctions:ADB_RESPONSE>
ADB_RESPONSE = %10000000

;; Inherit: <Apple2gsFunctions:ADB_ABORT>
ADB_ABORT = %01000000

;; Inherit: <Apple2gsFunctions:ADB_FLUSH>
ADB_FLUSH = %00010000

;; Inherit: <Apple2gsFunctions:ADB_DATA_FULL>
ADB_DATA_FULL = %00100000

;; The count from which a wait for a byte to come or to be taken counts down, by one before each look. At 0 it gives up.
ADB_LOOKS = 7500

.if ROM_VERSION != 3
;; The same for <ResetAdb>'s start.
RESET_LOOKS = 6000
.endif

; The microcontroller's commands.

;; Aborts the command that it does.
ADB_COMMAND_ABORT = $01

;; Sets the modes whose bits the next byte has set.
ADB_COMMAND_SET_MODES = $04

;; Clears them.
ADB_COMMAND_CLEAR_MODES = $05

;; Sets the configuration, three bytes.
ADB_COMMAND_CONFIGURE = $06

;; Starts the microcontroller again. The modes' byte and the configuration's three come after it.
ADB_COMMAND_SYNC = $07

;; Writes a byte of its memory: the address and the byte come after it.
ADB_COMMAND_WRITE_MEMORY = $08

;; Reads a byte of its memory: the two bytes of the address come after it.
ADB_COMMAND_READ_MEMORY = $09

;; Reads the numbers of the character sets, after their count.
ADB_COMMAND_READ_LANGUAGES = $0E

;; Reads the numbers of the keyboard layouts, after their count.
ADB_COMMAND_READ_LAYOUTS = $0F

;; Lets the device with the address in bits 0-3 ask for service.
ADB_COMMAND_LET_REQUESTS = $50

;; Stops that.
ADB_COMMAND_STOP_REQUESTS = $70

;; Sends two bytes to a register of the device with the address in bits 0-3. The register is in bits 4-5.
ADB_COMMAND_LISTEN = $80

;; Asks for the bytes of a register of the device with the address in bits 0-3. The register is in bits 4-5.
ADB_COMMAND_TALK = $C0

;; Register 3 for the last two commands: the device's address and its handler.
ADB_REGISTER_3 = $30

;; The keyboard's address on the bus.
KEYBOARD_ADDRESS = 2

;; The mouse's.
MOUSE_ADDRESS = 3

.if ROM_VERSION = 0
;; The bank whose bytes <LetAbsoluteDevice>, <StopAbsoluteDevice> and <GetAbsoluteState> use, and not bank $E1's.
WRONG_BANK = $C2
.endif

; The errors.

;; The high byte of the errors: the tool set's number.
ADB_ERRORS = $0900

;; The microcontroller did not take the command or did not answer, or the completion routine's address is not valid.
ADB_ERROR_INCOMPLETE = $0910

.if ROM_VERSION = 0
;; The microcontroller did not start: a fatal error.
ADB_ERROR_NO_SYNC = $0400
.else
;; The microcontroller did not start: a fatal error.
ADB_ERROR_NO_SYNC = $0911
.endif

;; Another command waits for its answer.
ADB_ERROR_BUSY = $0982

;; No device has the address.
ADB_ERROR_NO_DEVICE = $0983

;; The list for <PollDevice> is full.
ADB_ERROR_LIST_FULL = $0984

; The page zero of a function, which <OpenFrame> makes on the stack.

;; The count of an answer's bytes, less one. 0 is for no bytes at all.
ResponseCount = $00

;; Where <PollDevice> has its answer: <ResponseCount> there, and the bytes after it.
PollResponse = $0A

;; The bytes of the function's arguments.
ArgumentSize = $14

;; The return addresses of the dispatcher and of the program, 3 bytes each.
ReturnAddresses = $1A

;; The function's last argument: a command, or a device's address with its register in bits 4-5. For <SetAbsoluteScale>
;; and <GetAbsoluteScale>, a record's address, 4 bytes.
Command = $20

;; The argument before it: an address, 4 bytes.
ArgumentPointer = $22

;; The first argument: the count of bytes, <Receive>'s byte, or the address for <ReadMicroMemory>'s.
ArgumentCount = $26

;; The bytes of the page before the return address of <OpenFrame>, less one.
FRAME_SIZE = 19

; The tools' memory in bank $E1.

;; The state: <ADB_WAITS>, <ADB_ABSOLUTE> and <ADB_ANSWERED>.
AdbState = $E10FD6

;; The bit of <AdbState> for a command whose answer comes with an interrupt.
ADB_WAITS = %10000000

;; The bit of <AdbState> that lets an absolute device be polled.
ADB_ABSOLUTE = %01000000

;; The bit of <AdbState> for an answer that <TakeWaitingResponse> read.
ADB_ANSWERED = %00100000

;; The bits of the status bytes that came while a function waited.
AdbEvents = $E10FD7

;; The count of devices in <DeviceList>.
AdbDevices = $E10FD8

;; The devices of the list that still have a turn.
DevicesToTry = $E10FD9

;; The number of the device that has the next turn, from 0.
NextDevice = $E10FDA

;; The number of the last one that had data.
LastDevice = $E10FDB

;; The scale for absolute devices.
AbsoluteScale = $E103D0

;; The bytes of <AbsoluteScale>.
ABSOLUTE_SCALE_SIZE = 12

;; A far jump to the completion routine of the command that waits.
CompletionJump = $E103DC

;; The devices that <PollDevice> put in the list, 4 bytes each: the address and the register, and the completion
;; routine's address.
DeviceList = $E1154A

;; The devices that it has room for.
DEVICE_LIMIT = 16

.if ROM_VERSION = 3
;; The version of the tool set.
ADB_VERSION = $0300
.elseif ROM_VERSION = 0
;; The version of the tool set.
ADB_VERSION = $8100
.else
;; The version of the tool set.
ADB_VERSION = $0200
.endif

.if ROM_VERSION != 3
; The reset.

;; The byte of the microcontroller's memory that says that the machine was on before.
MICRO_MARK = $A5

;; The address of <MICRO_MARK> there.
MICRO_MARK_ADDRESS = $51

;; Where <ResetAdb> reads it to.
MicroMarkRead = $E10168

;; Bit 7: whether the Open Apple key was down as <ResetAdb> ran.
;; The Monitor's commands use the byte for a number's high word later.
OpenAppleAtReset = $E10140
.else
;; The version of the microcontroller's ROM.
MicroVersion = $E1018E

;; Inherit: <Apple2gsSelfTest:MICRO_VERSION_1_MB>
MICRO_VERSION_1_MB = 6
.endif

.if ROM_VERSION != 3
; The settings that the reset sends: the modes', in the order of their bits, and then the others.

;; Whether Shift gives lowercase letters while Caps Lock is down.
SettingShiftLowercase = $E102F0

;; Whether the keyboard has a buffer.
SettingKeyboardBuffer = $E102EB

;; Whether the arrow keys repeat four times as fast with Control, and not twice.
SettingDualSpeedKeys = $E102F2

;; Whether Space and Delete repeat faster with Control too.
SettingFastSpace = $E102F1

;; Whether the mouse has its high speed.
SettingMouseSpeed = $E102F3

;; The number of the keyboard's layout.
SettingLayout = $E102EA

;; The speed of the repeat, from 0 for the slowest to 7.
SettingRepeatSpeed = $E102EC

;; The delay before it.
SettingRepeatDelay = $E102ED

;; Inherit: <Apple2gsFunctions:SettingLanguage>
SettingLanguage = $E102E9

;; Inherit: <Apple2gsFunctions:SettingLanguageCount>
SettingLanguageCount = $E102F8

;; Inherit: <Apple2gsFunctions:SettingLayoutCount>
SettingLayoutCount = $E10301
.endif

; The rest of the firmware.

.if ROM_VERSION = 3
;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FC0000
.else
;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FF0000
.endif

;; Inherit: <Apple2gsFunctions:JML_OPCODE>
JML_OPCODE = $5C

;; Inherit: <Apple2gsFunctions:ResponseVector>
ResponseVector = $E10040

;; Inherit: <Apple2gsFunctions:ServiceRequestVector>
ServiceRequestVector = $E10044

;; Inherit: <Apple2gsFunctions:FlushVector>
FlushVector = $E1004C

;; Inherit: <Apple2gsFunctions:MicroVector>
MicroVector = $E10050

;; Inherit: <Apple2gsFunctions:AccessoryFlags>
AccessoryFlags = $E1017D

;; Inherit: <Apple2gsFunctions:ToolsLoadedFlag>
ToolsLoadedFlag = $E115FF

.if ROM_VERSION != 3
;; Inherit: <Apple2gsMonitor:SetFirmwareDataBank>
SetFirmwareDataBank = $F882

.if ROM_VERSION = 0
;; Inherit: <Apple2gsSelfTest:SelfTest>
SelfTest = $7400
.else
;; Inherit: <Apple2gsSelfTest:SelfTest>
SelfTest = $7140
.endif
.endif

.if ROM_VERSION = 0
;; Inherit: <Apple2gsFunctions:InitVectors>
InitVectors = $A178
.elseif ROM_VERSION = 1
;; Inherit: <Apple2gsFunctions:InitVectors>
InitVectors = $A1B8
.endif

.if ROM_VERSION = 0
;; Inherit: <Apple2gsFunctions:ShowFatalError>
ShowFatalError = $A474
.elseif ROM_VERSION = 1
;; Inherit: <Apple2gsFunctions:ShowFatalError>
ShowFatalError = $A4E6
.endif

.if ROM_VERSION = 0
;; Inherit: <Apple2gsFunctions:PushZeros>
PushZeros = $A613
.elseif ROM_VERSION = 1
;; Inherit: <Apple2gsFunctions:PushZeros>
PushZeros = $A677
.endif

.if ROM_VERSION = 0
;; Inherit: <Apple2gsFunctions:DefaultVector>
DefaultVector = $B498
.elseif ROM_VERSION = 1
;; Inherit: <Apple2gsFunctions:DefaultVector>
DefaultVector = $B5DE
.endif
