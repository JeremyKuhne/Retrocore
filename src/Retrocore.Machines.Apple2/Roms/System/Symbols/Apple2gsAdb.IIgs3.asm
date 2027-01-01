; rom: $D6B2-$DBDE sha256=01f137cae08ca2660bf78d7c5f92892ad89a8f8ad8a87ef6c1d9ea7611982239
; bank: $FC
; a16: $D714-$D77D
; a16: $D7CA-$D7D9
; a16: $D941-$D943
; a16: $DA0B-$DA0D
; a16: $DB92-$DBD2
; i16: $D787-$D866
; i16: $D962-$DA3F
; i16: $DA99-$DBA1
; data: $D6B2-$D70D
; data: $DAAC-$DAB5
;; The names of the Apple IIgs's Adb, ROM 03, $D6B2-$DBDE
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

.include "../IIeEquates.asm"

;; Aborts the command that it does.
ADB_COMMAND_ABORT = 1

;; Inherit: <Apple2gsSelfTest:MICRO_VERSION_1_MB>
MICRO_VERSION_1_MB = 6

;; Writes a byte of its memory: the address and the byte come after it.
ADB_COMMAND_WRITE_MEMORY = 8

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; Reads a byte of its memory: the two bytes of the address come after it.
ADB_COMMAND_READ_MEMORY = 9

;; Inherit: <Apple2gsFunctions:ADB_FLUSH>
ADB_FLUSH = 16

;; The bit of <AdbState> for an answer that <TakeWaitingResponse> read.
ADB_ANSWERED = 32

;; Inherit: <Apple2gsFunctions:ADB_DATA_FULL>
ADB_DATA_FULL = 32

;; Inherit: <Apple2gsFunctions:ADB_ABORT>
ADB_ABORT = 64

;; The bit of <AdbState> that lets an absolute device be polled.
ADB_ABSOLUTE = 64

;; <OutputState>: the next character printed turns 80 columns on instead.
TURN_ON_80 = 64

;; Inherit: <Apple2gsFunctions:JML_OPCODE>
JML_OPCODE = 92

;; Sends two bytes to a register of the device with the address in bits 0-3. The register is in bits 4-5.
ADB_COMMAND_LISTEN = 128

;; Inherit: <Apple2gsFunctions:ADB_RESPONSE>
ADB_RESPONSE = 128

;; The bit of <AdbState> for a command whose answer comes with an interrupt.
ADB_WAITS = 128

;; The bit of <SpeedRegister> that picks the fast speed.
SPEED_FAST = 128

;; <OutputState>: the next character becomes the cursor.
TAKE_CURSOR = 129

;; The microcontroller did not take the command or did not answer, or the completion routine's address is not valid.
ADB_ERROR_INCOMPLETE = 2320

;; The microcontroller did not start: a fatal error.
ADB_ERROR_NO_SYNC = 2321

;; The count from which a wait for a byte to come or to be taken counts down, by one before each look. At 0 it gives up.
ADB_LOOKS = 7500

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16515072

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

;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; Inherit: <Apple2gsFunctions:AdbData>
AdbData = $C026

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

;; Starts the machine from the AppleTalk network, with the network on the printer port, slot 1.
StartFromNetwork1 = $C1E0

;; Starts the machine from the AppleTalk network, with the network on the modem port, slot 2.
StartFromNetwork2 = $C2E0

;; Byte 5 of slot 3's ROM, $38 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature1 = $C305

;; Byte 7 of slot 3's ROM, $18 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature2 = $C307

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

;; Inherit: <Apple2gsFunctions:ResponseVector>
ResponseVector = $E10040

;; Inherit: <Apple2gsFunctions:ServiceRequestVector>
ServiceRequestVector = $E10044

;; Inherit: <Apple2gsFunctions:FlushVector>
FlushVector = $E1004C

;; Inherit: <Apple2gsFunctions:MicroVector>
MicroVector = $E10050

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

;; Inherit: <Apple2gsFunctions:AccessoryFlags>
AccessoryFlags = $E1017D

;; The version of the microcontroller's ROM.
MicroVersion = $E1018E

;; Bits 7-6 of a byte of the ADB microcontroller's memory, $E8, which ROM 03 reads at power-up.
MicrocontrollerFlags = $E101A5

;; Where the AppleTalk network is: 0 for nowhere, 1 for the printer port and 2 for the modem port.
NetworkPort = $E101C1

;; The Control Panel's text width: 0 for 40 columns, and other values for 80.
SettingColumns = $E102D9

;; The Control Panel's startup device: 0 to scan the slots, 1 to 7 for a slot, 8 and up for the RAM disk, the ROM disk
;; and, in ROM 03, the network.
SettingStartup = $E102E8

;; The scale for absolute devices.
AbsoluteScale = $E103D0

;; A far jump to the completion routine of the command that waits.
CompletionJump = $E103DC

;; The state: <ADB_WAITS>, <ADB_ABSOLUTE> and <ADB_ANSWERED>.
AdbState = $E10FD6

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

;; The devices that <PollDevice> put in the list, 4 bytes each: the address and the register, and the completion
;; routine's address.
DeviceList = $E1154A

;; Inherit: <Apple2gsFunctions:ToolsLoadedFlag>
ToolsLoadedFlag = $E115FF

;; The functions of the Toolbox's set for the keyboard and the mouse, tool set 9: the count of entries with this one,
;; and each function's address less one.
AdbFunctions = $FCD6B2

;; The byte after <AdbFunctions>.
AdbFunctionsEnd = $FCD70E

;; ADBBootInit: the state starts with absolute devices let and with no scale, no command waits, and the list of
;; <PollDevice> is not touched but its count. The vectors of the response and of a request for service jump to
;; <ResponseHandler> and <ServiceRequestHandler>.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
BootAdbTools = $FCD70E

;; ADBVersion: puts the version in the caller's result.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
GetAdbVersion = $FCD747

;; ADBStatus: puts true in the caller's result, $FFFF or in ROM 00 1: the tools are always there.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
GetAdbStatus = $FCD74D

;; AbsOn: lets an absolute device, as a tablet, be polled. ROM 00 changes the byte in bank `WRONG_BANK`, so nothing
;; happens.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
LetAbsoluteDevice = $FCD753

;; AbsOff: stops what <LetAbsoluteDevice> lets. ROM 00 changes the byte in bank `WRONG_BANK`, so nothing stops.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
StopAbsoluteDevice = $FCD75F

;; ReadAbs: puts 1 in the caller's result when an absolute device may be polled, and otherwise 0. ROM 00 looks at the
;; byte in bank `WRONG_BANK`, so its answer says nothing.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
;; Entry:
;;   StoreResult = puts A in the caller's result
;;   RestoreBank = pulls the data bank, and returns without an error
;;   Succeed = returns without an error
GetAbsoluteState = $FCD76B

.scope GetAbsoluteState

;; Puts A in the caller's result.
;; In: A = the result
StoreResult = $FCD778

;; Pulls the data bank. The stack has the data bank.
RestoreBank = $FCD77A

;; No error.
Succeed = $FCD77B

.endscope


;; GetAbsScale: copies <AbsoluteScale> to the caller's record.
;; The stack has the record's address.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
GetAbsoluteScale = $FCD780

;; SetAbsScale: copies the caller's record to <AbsoluteScale>.
;; The stack has the record's address.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
;; Entry:
;;   Return = returns without an error, for a function with 4 bytes of arguments
SetAbsoluteScale = $FCD794

.scope SetAbsoluteScale

;; Returns without an error, for a function with 4 bytes of arguments.
Return = $FCD7A6

.endscope


;; SRQPoll: puts a device in the list for <ServiceRequestHandler>, after its register 3 has answered.
;;
;; When the microcontroller does not answer in time, the page zero of the function is one byte too high as it returns,
;; and the call does not come back to the caller.
;; The stack has the completion routine's address, then the device's address and register.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
PollDevice = $FCD7AC

;; The handler of a request for service: asks the next device of the list for its data, without a wait. <DeviceAnswered>
;; goes on when the answer is there.
;;
;; The request does not say which device it comes from. So the handler tries one after another, one for each request.
;; When all of the list have had their turn since the last one that had data, the request is from a device that is not
;; in the list: then no device but the keyboard may ask for service any more, until those in the list may again.
;;
;; While a command waits for its answer, the handler does nothing.
;; Out: carry = clear
ServiceRequestHandler = $FCD83A

;; What <ResponseHandler> calls for the handler's command: calls the device's completion routine when it sent data.
;; In: D = the response's bytes, as <ResponseCount> has them, with the pointer to them on the stack for the completion
;;   routine
;; In: A, X, Y = 8 bits wide
;; Out: carry = clear
DeviceAnswered = $FCD8C7

;; SRQRemove: takes a device out of the list. A bug of Apple's in ROM 00: when a command waits, X and Y still have 16
;; bits, so what follows runs as other instructions, and no error comes back. The stack has the device's address and
;; register.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
RemoveDevice = $FCD8EE

;; ClearSRQTable: takes all the devices out of the list.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
ClearDevices = $FCD941

;; SendInfo: sends a command to the microcontroller, and the bytes that go with it.
;; The stack has the count of bytes, their address, then the command.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Succeed = ends the command, and returns without an error
;;   Fail = ends the command, and returns with <ADB_ERROR_INCOMPLETE>
SendMicroCommand = $FCD94E

.scope SendMicroCommand

;; Ends the command.
Succeed = $FCD95F

;; Ends the command that failed.
Fail = $FCD967

.endscope


;; ReadKeyMicroData: sends a command, and reads the bytes that the microcontroller answers.
;; The stack has the count of bytes, the address for them, then the command.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
ReadMicroData = $FCD96F

;; ReadKeyMicroMem: reads a byte of the microcontroller's memory.
;; The stack has the address for the byte, the address of the two bytes with its place, then the command,
;; <ADB_COMMAND_READ_MEMORY>.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Return = returns without an error, for a function with X bytes of arguments; ROM 01 and ROM 03 have
;;     `ReturnIncomplete` too, which returns with <ADB_ERROR_INCOMPLETE>
ReadMicroMemory = $FCD98C

.scope ReadMicroMemory

;; Returns without an error.
;; In: X = the count of bytes of the arguments
Return = $FCD9B6

.endscope


;; AsyncADBReceive: sends a command to a device, and returns. The completion routine gets the answer from
;; <ResponseHandler>.
;; The stack has the completion routine's address, then the command.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
StartReceive = $FCD9C5

;; SyncADBReceive: sends a command and a byte. As with <StartReceive>, the completion routine would get the answer from
;; <ResponseHandler>.
;;
;; It cannot work: it says that a command waits before it sends its own, so <StartCommand> first waits for an answer
;; that no one sends, and gives up with <ADB_ERROR_INCOMPLETE>. With a completion routine's address that is not valid,
;; it returns to the wrong place. ROM 03's sends the command.
;; The stack has the byte, the completion routine's address, then the command.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
Receive = $FCDA0F

;; Sends the command of a function's arguments, after the answer that still waits.
;; In: Command = the command, A = 8 bits, X, Y = 16 bits wide
;; Out: carry = set when the microcontroller did not take it
;; Entry:
;;   Send = sends the command in A
StartCommand = $FCDA4B

.scope StartCommand

;; Sends a command, and keeps a status byte that is there.
;; In: A = the command
Send = $FCDA52

.endscope


;; Reads the answer to the command that <StartReceive> or <ServiceRequestHandler> sent, when there is one. <EndCommand>
;; calls its completion routine later.
;; In: A = 8 bits, X, Y = 16 bits wide
;; Out: carry = set when it does not come, ResponseCount = the answer, with its bytes after it
TakeWaitingResponse = $FCDA62

;; Sends the bytes of <SendMicroCommand>.
;;
;; The 1 MB logic board's microcontroller counts the keyboard's repeat speeds the other way. ROM 03 has it get 9 less
;; the caller's speed, and changes that in the caller's own bytes.
;; In: ArgumentPointer = the bytes, ArgumentCount = their count, A = 8 bits, X, Y = 16 bits wide
;; Out: carry = set when the microcontroller did not take one
SendArguments = $FCDA73

;; The microcontroller's repeat speeds, for the callers' from 0 to 9.
RepeatSpeeds = $FCDAAC

;; Sends a byte to the microcontroller, and waits until it takes it.
;; In: A = the byte, X, Y = 16 bits wide
;; Out: carry = set when it still has another, or does not take this one
;; Out: A = <KeyboardMouseStatus>, one bit to the right, when the byte before was taken, and the byte otherwise
;; Keeps: Y
SendByte = $FCDAB6

;; Ends a function's command: does what the status bytes that came in the meantime ask for, and calls the completion
;; routine of the command whose answer <TakeWaitingResponse> read.
;;
;; Of the status bytes only the abort and the flush count here. The abort alone goes to <MicroVector>. The flush empties
;; the keyboard's latch only when both came.
;; Out: A = 8 bits, X, Y = 16 bits wide
EndCommand = $FCDACE

;; Waits for a byte from the microcontroller.
;; In: A = 8 bits, X, Y = 16 bits wide
;; Out: A = the byte, carry = clear, or carry = set when none comes
;; Keeps: Y
;; Entry:
;;   TimedOut = returns with the carry set
ReadByte = $FCDB22

.scope ReadByte

;; None came.
TimedOut = $FCDB34

.endscope


;; Reads the answer to a command. The status bytes that come before it go to <AdbEvents>.
;; In: D = the place for the answer, A = 8 bits, X, Y = 16 bits wide
;; Out: ResponseCount = the count of bytes less one, or 0 for none, with the bytes after it, in the order that the
;;   device sent them: the microcontroller gives the last first
;; Out: carry = set when it does not come. <ReadResponse::Take> keeps it when there are no bytes.
;; Entry:
;;   Take = reads the bytes after the status byte in A
ReadResponse = $FCDB36

.scope ReadResponse

;; Reads the bytes that the status byte promises.
;; In: A = the status byte
Take = $FCDB47

.endscope


;; The handler of the response's interrupt: reads the answer, and calls the completion routine.
;; In: A = the status byte
;; Out: carry = clear
ResponseHandler = $FCDB65

;; Makes a function's page zero on the stack, with interrupts off and the data bank $E1. The function's first
;; instruction after it takes the stack pointer.
;; The stack has the return address here, then the data bank, P and D that the function pushed.
;; In: A = 16 bits wide
;; Out: D = the page, A = the new stack pointer, with A 8 bits wide
OpenFrame = $FCDB8F

;; Returns from a function without an error.
;; In: X = the count of bytes of its arguments, D = its page
;; Out: A = 0, carry = clear
;; Entry:
;;   ReturnError = returns with the error $0900 + Y
ReturnGood = $FCDB9D

.scope ReturnGood

;; Returns with an error.
;; In: Y = the error's low byte
ReturnError = $FCDBA4

.endscope


;; Returns from a handler.
;; The stack has what <OpenFrame>'s caller left.
;; In: A = 16 bits wide
;; Out: carry = clear
ReturnFromHandler = $FCDBCE

;; Makes bank $E1 the data bank.
;; Out: DBR = $E1
;; Keeps: A, X, Y
SetFirmwareDataBank = $FCDBD9

;; Has the AppleTalk network start again after a reset: goes to <Apple2gsAppleTalk:ResetNetwork>.
ResetNetwork = $FE0010

;; Sets the stack pointers kept for the firmware at $010100, and the JMLs in memory such as
;; <Apple2gsMonitor:DispatchFunction>.
SetFirmwareVectors = $FF7600

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF8F3B

