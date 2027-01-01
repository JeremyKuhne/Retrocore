; rom: $7140-$7FFF sha256=ff9766decb8d8fbdb4cd323695236f2715ef7058ef4d83f5c7e5b6bbabd30bc6
; bank: $FF
; a16: $7171-$7173
; a16: $71D1-$71F9
; a16: $7404-$7438
; a16: $7A03-$7AA5
; a16: $7B0D-$7B89
; a16: $7C03-$7C38
; a16: $7C49-$7C4B
; a16: $7D3D-$7D3F
; a16: $7ECB-$7ED4
; i16: $7160-$7207
; i16: $729B-$729D
; i16: $7355-$7392
; i16: $73FE-$7431
; i16: $7513-$763B
; i16: $79F5-$7B04
; i16: $7B55-$7B61
; i16: $7B84-$7B86
; i16: $7C2B-$7C2D
; i16: $7CA2-$7CBA
; i16: $7CD3-$7E28
; i16: $7FA5-$7FB6
; data: $7142-$715C
; data: $72A3-$72AF
; data: $7343-$7352
; data: $7492-$749D
; data: $7787-$7796
; data: $7806-$7831
; data: $7B7E-$7B83
; data: $7D31-$7D34
; data: $7DD1-$7DD8
; data: $7E79-$7E80
; data: $7FFC-$7FFF
;; The names of the Apple IIgs's SelfTest, ROM 01, $7140-$7FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

.include "../IIeEquates.asm"

;; The bit of an oscillator's control register that stops it.
OSCILLATOR_HALTED = 1

;; The bit of register 0 that is set when a byte has come.
SCC_RECEIVED = 1

;; The bit of <ShadowRegister> that stops the shadowing of text page 1.
SHADOW_TEXT_PAGE_1_OFF = 1

;; Inherit: <Apple2gsFunctions:STATE_LANGUAGE_CARD_BANK>
STATE_LANGUAGE_CARD_BANK = 4

;; The volume that <SoundControl> gets for the test.
TEST_VOLUME = 4

;; Inherit: <Apple2gsFunctions:VGC_SECOND_ENABLE>
VGC_SECOND_ENABLE = 4

;; The bit of an oscillator's control register for an interrupt at the end of its wave.
OSCILLATOR_INTERRUPT = 8

;; The bit of <StateRegister> that shows ROM in the language card area.
STATE_LANGUAGE_CARD_ROM = 8

;; The register that resets the chip.
SCC_RESET = 9

;; Inherit: <Apple2gsFunctions:QUARTER_SECOND_INTERRUPT>
QUARTER_SECOND_INTERRUPT = 16

;; Inherit: <Apple2gsFunctions:CLOCK_HOLD>
CLOCK_HOLD = 32

;; The sound chip's oscillators.
OSCILLATORS = 32

;; The bit of <SoundControl> that makes <SoundAddress> go up after each byte.
SOUND_ADDRESS_STEP = 32

;; The first of the registers for the pitches' high bytes.
SOUND_CHIP_PITCHES_HIGH = 32

;; Inherit: <Apple2gsFunctions:CLOCK_COMMAND_MEMORY>
CLOCK_COMMAND_MEMORY = 56

;; Y for channel A.
SCC_CHANNEL_A = 60

;; Inherit: <Apple2gsFunctions:CLOCK_READ>
CLOCK_READ = 64

;; The first of the registers for the oscillators' volumes. The two rows before them are the pitches.
SOUND_CHIP_VOLUMES = 64

;; The bit of <SoundControl> for the sound RAM. Without it <SoundData> is the sound chip's registers.
SOUND_MEMORY = 64

;; <OutputState>: the next character printed turns 80 columns on instead.
TURN_ON_80 = 64

;; Inherit: <Apple2gsFunctions:VGC_SECOND>
VGC_SECOND = 64

;; Inherit: <Apple2gsFunctions:CLOCK_COMMAND_READ>
CLOCK_COMMAND_READ = 128

;; Inherit: <Apple2gsFunctions:CLOCK_START>
CLOCK_START = 128

;; The first of the registers for the waves' addresses.
SOUND_CHIP_WAVES = 128

;; The bit of <SpeedRegister> that picks the fast speed.
SPEED_FAST = 128

;; <OutputState>: the next character becomes the cursor.
TAKE_CURSOR = 129

;; The first of the registers that start and stop the oscillators.
SOUND_CHIP_CONTROLS = 160

;; The first of the registers for the waves' sizes and the resolutions.
SOUND_CHIP_WAVE_SIZES = 192

;; Inherit: <Apple2gsFunctions:SOUND_CHIP_INTERRUPT>
SOUND_CHIP_INTERRUPT = 224

;; The register that has the count of oscillators, less one, times 2.
SOUND_CHIP_ENABLE = 225

;; Inherit: <Apple2gsFunctions:TEXT_PAGE_SIZE>
TEXT_PAGE_SIZE = 1024

;; The sum of the ROM's words, which its makers set.
ROM_SUM = 4660

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16711680

;; The interrupts that have come.
SoundInterrupts = $00

;; The loops that are left for an interrupt.
SoundWait = $02

;; The bank that is tested, from address 0: 3 bytes.
CellPointer = $04

;; 0 when the next oscillator is to start, and otherwise $FF. First it counts the oscillators' pitches.
SoundStarted = $06

;; <TestRange>'s value for every third byte.
TestPattern = $07

;; The bits that a register should give.
SoundExpected = $08

;; The place of the third byte: 2, 1 and 0.
ThirdPlace = $09

;; The text page of the shadowing's test: 3 bytes, and one more that the bank's word writes.
TextPointer = $0A

;; <TestRange>'s value for the other bytes.
OtherPattern = $0B

;; Where <ReadBattery> puts the bytes: 3 bytes.
BatteryPointer = $10

;; Where <AdbTest>'s next byte goes.
MicroPointer = $10

;; The address of slot 1's first routine.
PortInitialize = $10

;; The address of slot 1's output routine.
PortWrite = $12

;; The first endpoint of a lo-res line, in AppleSoft's page zero.
BasicLineStart = $F0

;; The bank that is tested.
TestedBank = $F0

;; The byte after a range.
RangeEnd = $F2

;; A range's first byte.
RangeStart = $F4

;; A pointer into <SelfTestTable>.
TestPointer = $F9

;; The address of the test that runs.
TestAddress = $FB

;; The bytes that <SumWords> adds up.
SumPointer = $FD

;; The last failure: the test's number and its three codes.
BurnInFailure = $0300

;; The record: 22 bytes. The last is <TestNumber>, which nothing needs from the record.
BurnInRecord = $0300

;; The passes that are done.
BurnInPasses = $0306

;; The passes without a failure.
BurnInGood = $0308

;; The passes with one.
BurnInBad = $030A

;; The number of passes before the last with a failure.
BurnInLastBad = $030C

;; The passes to do.
BurnInWanted = $030E

;; <BurnInMarkBytes>, for a record that is there.
BurnInMark = $0310

;; The tests to run: a bit for each from test 1 in bit 0.
BurnInTests = $0313

;; The number of the test that runs, from 1.
TestNumber = $0315

;; The first code of a failure.
TestCode = $0316

;; The second code of a failure.
TestDetail = $0317

;; The third code of a failure.
TestDetail2 = $0318

;; $FF once a test of the pass has failed.
PassFailed = $031B

;; $FF for a failure that ends the self-test, which <ShowCharacter> shows on the first lines too.
TestFailed = $031D

;; The tests to run, with the next one's bit in bit 0.
TestMask = $031F

;; The passes that a burn-in still has.
PassesLeft = $0321

;; The tests after this one.
TestsLeft = $0323

;; The count of tests, less one.
TestsAfterFirst = $0325

;; The number of <BatteryTest>'s pattern.
PatternsLeft = $0327

;; The column of the next character.
ShowColumn = $0327

;; $FF when a character goes to the printer too.
PrintToo = $0329

;; The first line, less the 15 columns that <ShowTestNumber> starts at.
StaggeredLine1 = $03F1

;; The same for the second line, one column further right.
StaggeredLine2 = $0472

;; The same for the third line, one more column further right.
StaggeredLine3 = $04F3

;; The place for "RM", at the start of the third line.
RomMessage = $0500

;; The screen's last line.
LastLine = $07D0

;; The loops that are left for an interrupt, low byte first: 2 bytes, or 3 for the clock's.
InterruptWaits = $0800

;; The battery RAM's contents.
SavedBattery = $0800

;; The loops that are left, low byte first.
SerialWaits = $0800

;; <CheckTextPage>'s value.
ShadowValue = $0800

;; The value that goes out, or to a register.
SerialValue = $080C

;; The register that is tested.
SccRegister = $080D

;; The bits that the register has.
SccMask = $080E

;; What the register should give.
SccExpected = $080F

;; What the test writes to the battery RAM.
BatteryPattern = $0900

;; The clock's time, in bank $E1.
SavedTime = $0900

;; What it reads back.
BatteryRead = $0A00

;; The address of the microcontroller's next byte.
MicroAddress = $0B00

;; The byte that it gave.
MicroByte = $0B02

;; Its ROM.
MicroRom = $0B04

;; Where <PrinterCalls> runs.
PrinterCode = $2000

;; The interrupts that have come.
InterruptCount = $7000

;; The flags at the last one.
FlagsSeen = $7002

;; The scan line whose interrupt <SecondInterrupt> turns off.
ScanLine = $7004

;; Not 0 to have <ScanLine>'s interrupt turned off. It is always 0.
ScanLineUsed = $7006

;; The third byte of the interrupt vector, its address's high byte.
SavedVector2 = $7008

;; The fourth byte, its bank.
SavedVector3 = $700A

;; The second byte, its address's low byte.
SavedVector1 = $700C

;; The command registers, less the channel.
SccCommands = $BFFD

;; The data registers, less the channel.
SccBytes = $BFFF

;; Inherit: <Apple2gsFunctions:MonochromeSelect>
MonochromeSelect = $C021

;; Inherit: <Apple2gsFunctions:VgcInterrupts>
VgcInterrupts = $C023

;; The keyboard's interrupt and mode register (KMSTATUS): bit 4 lets the ADB microcontroller's data interrupt.
KeyboardMouseStatus = $C027

;; The video graphics controller's register: bit 7 shows Super Hi-Res, and bit 0 lets the bank address choose the
;; auxiliary memory.
VideoMode = $C029

;; The slot register: a bit for each slot but 3, set when it has the card's ROM, clear for the built-in device's.
SlotRomSelect = $C02D

;; The video's vertical counter, without its lowest bit: it changes every two lines.
;; Also: VERTCNT (IIGSFR87)
VerticalCounter = $C02E

;; Inherit: <Apple2gsFunctions:VgcInterruptsOff>
VgcInterruptsOff = $C032

;; Inherit: <Apple2gsFunctions:ClockData>
ClockData = $C033

;; Inherit: <Apple2gsFunctions:ClockControl>
ClockControl = $C034

;; Inherit: <Apple2gsFunctions:ShadowRegister>
ShadowRegister = $C035

;; The speed register: bit 7 is the fast speed, and bits 0-3 slow the machine down while the disk motors of slots 4-7
;; run.
SpeedRegister = $C036

;; The serial ports' chip: the command register of channel B, the modem port.
SccCommandB = $C038

;; Inherit: <Apple2gsFunctions:SccDataB>
SccDataB = $C03A

;; Inherit: <Apple2gsFunctions:SoundControl>
SoundControl = $C03C

;; Inherit: <Apple2gsFunctions:SoundData>
SoundData = $C03D

;; Inherit: <Apple2gsFunctions:SoundAddress>
SoundAddress = $C03E

;; The Mega II's interrupt enables: bit 3 is the vertical blanking's.
MegaInterruptEnable = $C041

;; The Mega II's interrupt flags, whose bit 5 is annunciator 3.
MegaInterruptFlags = $C046

;; Inherit: <Apple2gsFunctions:MegaInterruptsOff>
MegaInterruptsOff = $C047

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

;; The offsets of the routines of slot 1's ROM, by the Pascal 1.1 protocol: the start is the first and the output the
;; third.
Slot1Pascal = $C10D

;; Byte 5 of slot 3's ROM, $38 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature1 = $C305

;; Byte 7 of slot 3's ROM, $18 when it follows the Pascal 1.1 firmware protocol.
Slot3Signature2 = $C307

;; Starts the machine from the AppleTalk network, in slot 7's built-in ROM.
StartFromNetwork = $C7E0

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

;; The control bytes of Super Hi-Res's lines, in the auxiliary memory that shadows them.
ScanLineControl = $19D00

;; The Toolbox's dispatcher: calls the function whose number is in X, in native mode with 16-bit registers.
;; Also: DISPATCH1 (IIGSFR87)
ToolDispatcher = $E10000

;; Inherit: <Apple2gsFunctions:InterruptVectors>
InterruptVectors = $E10010

;; Inherit: <Apple2gsFunctions:SystemDeathVector>
SystemDeathVector = $E1001C

;; Inherit: <Apple2gsFunctions:FirmwareVectors>
FirmwareVectors = $E10080

;; Inherit: <Apple2gsFunctions:WriteSettingsVector>
WriteSettingsVector = $E10080

;; The vector for reading the battery RAM into <Settings>.
;; Also: TOREADBR (IIGSFR87)
ReadSettingsVector = $E10084

;; The vector for setting the clock to <ClockNewTime>.
;; Also: TOWRITETIME (IIGSFR87)
WriteTimeVector = $E10088

;; The vector for reading the clock into <ClockTime>.
;; Also: TOREADTIME (IIGSFR87)
ReadTimeVector = $E1008C

;; The vector of the Monitor's Control-Y command, a JML that a program may change; at first it goes back to
;; <Apple2gsMonitor:Commands::UserFromVector>.
;; Also: CTRLYVECTOR (IIGSFR87)
UserCommandVector = $E100A0

;; The character that Control-^ gave the cursor, or the firmware's own: $FF in 40 columns and 0 in 80.
CursorCharacter = $E10134

;; What the output routine does with the next character.
;;
;; Bit 7 makes it the cursor (<TAKE_CURSOR>), and bit 6 turns 80 columns on instead of printing it (<TURN_ON_80>).
;; It is 1 once a character has become the cursor, until <Apple2gsMonitor:CheckCursorTaken> clears it.
OutputState = $E10136

;; The speed the firmware goes back to when it returns to a program: <SPEED_FAST> or 0.
ProgramSpeed = $E10137

;; What the firmware puts in <SlotRomSelect>, from the Control Panel's slot settings.
SlotRomSettings = $E10138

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

;; Inherit: <Apple2gsFunctions:Settings>
Settings = $E102C0

;; The Control Panel's text width: 0 for 40 columns, and other values for 80.
SettingColumns = $E102D9

;; The Control Panel's startup device: 0 to scan the slots, 1 to 7 for a slot, 8 and up for the RAM disk, the ROM disk
;; and, in ROM 03, the network.
SettingStartup = $E102E8

;; The record in the settings.
BurnInSettings = $E10361

;; Inherit: <Apple2gsFunctions:ClockTime>
ClockTime = $E103E1

;; Inherit: <Apple2gsFunctions:ClockNewTime>
ClockNewTime = $E103E5

;; The state of the Toolbox's set for the keyboard and the mouse.
AdbState = $E10FD6

;; The count of devices that the Toolbox asks, and the word after it.
AdbDevices = $E10FD8

;; Has the AppleTalk network start again after a reset: goes to <Apple2gsAppleTalk:ResetNetwork>.
ResetNetwork = $FF1C03

;; The self-test. The firmware's reset code jumps here, in native mode with 8-bit registers, when Open Apple and Option
;; are down, or when bit 7 of <MegaInterruptFlags> is set, for a burn-in.
SelfTest = $FF7140

;; The self-test's tests, in their order: twice the count of those after the first, and their addresses.
;;
;; In ROM 01 `SelfTestPointer`, at the end of this code, has the table's address. Nothing in the ROM uses it, nor the
;; last word, which is an address in <StartSelfTest>.
SelfTestTable = $FF7142

;; Fills banks $E0 and $E1 from $0800 to $C000 with what A has, sets the machine up, and chooses the tests to run: all
;; of them, or in a burn-in the ones that the battery RAM names. With Open Apple down, the first pass of ROM 00's
;; burn-in takes `BURN_IN_FIRST_TESTS`. ROM 00 does not fill the banks. Falls into <NextTest>.
;;
;; A burn-in is the factory's use of the self-test, with a machine that has bit 7 of <MegaInterruptFlags> set. It runs
;; the tests as many times as <BurnInWanted> says, does not stop for a failure, and keeps a record of the passes in the
;; battery RAM. Its two signals to the outside are annunciator 0 with phase 1 of slot 6, for a good pass, and
;; annunciator 1 with phase 2, for the end.
StartSelfTest = $FF715D

;; Runs the next test of <SelfTestTable>, with an empty stack, and shows the failure when there is one: the message, the
;; test's number and its three codes. After a failure the self-test ends, but for a burn-in.
;; In: TestPointer = the byte before the test's address
NextTest = $FF7201

;; The message for a failure, in characters with bit 7 set. The test's number and codes come after it.
FailureMessage = $FF72A3

;; Goes on after a test, to the next one or to the end. A burn-in counts its passes in the record, and saves it at the
;; end.
TestPassed = $FF72B0

;; Goes back for a test that is not to run, with the carry clear. The caller used a JSL, and its bank stays on the
;; stack, which <NextTest> empties.
SkipTest = $FF7304

;; Shows a test's number and runs it, when its bit of <TestMask> is set. The border's color changes.
;;
;; A test starts with 8-bit registers. It ends with RTL (ROM 00's and ROM 01's <ShadowTest> with RTS), in native mode,
;; with the carry set when it fails.
;; In: TestAddress = the test, A, X, Y = 16 bits wide
;; Out: carry = set when the test failed
;; Out: TestCode, TestDetail, TestDetail2 = the failure's codes
RunTest = $FF7305

;; Shows "System Good", and goes on to <EndSelfTest>.
AllPassed = $FF7322

;; The message for no failure, in characters with bit 7 set.
PassedMessage = $FF7343

;; The mark of a burn-in's record.
BurnInMarkBytes = $FF7350

;; Beeps for the end, and stops the processor after a failure. Otherwise waits for Open Apple and Option, and starts the
;; self-test again.
EndSelfTest = $FF7353

;; Shows text page 1 in 40 columns, and fills it with spaces, with one more at $0800.
;; Out: A = 8 bits, X, Y = 16 bits wide
ClearTextPage = $FF737B

;; Shows a character on the last line, at <ShowColumn>, which goes up by one. After a failure the character goes on the
;; first three lines too, each time one column further right, and to the printer when <PrintToo> is set.
;;
;; Bad RAM can spoil a character on one line: the others have it at other addresses.
;; In: A = the character
ShowCharacter = $FF739C

;; Shows a byte as two hexadecimal digits. The second one ends in <ShowCharacter>.
;; In: A = the byte
ShowHexByte = $FF73CA

;; Shows the test's number and its three codes, from column 15 of the last line.
;; In: TestNumber, TestCode, TestDetail, TestDetail2 = the four bytes
ShowTestNumber = $FF73DF

;; Reads the battery RAM, and copies the burn-in's record from it.
;; Out: BurnInRecord = the record, A, X, Y = 16 bits wide, DBR = 0
ReadBurnInRecord = $FF73F6

;; Puts the burn-in's record in the settings, and writes them to the battery RAM unless Open Apple is down.
;; In: A, X, Y = 16 bits wide
;; Out: DBR = $E1
SaveBurnInRecord = $FF740B

;; Makes the data bank 0.
;; Keeps: A, X, Y
SetBank0 = $FF7425

;; A fatal error of the system comes here while the self-test runs: it counts as the test's failure, with <TestDetail2>
;; = 1.
FailOnSystemDeath = $FF742B

;; Sets the printer up in slot 1's built-in port, for the failure's codes, and prints a "*".
;;
;; The port's firmware is called through the Pascal 1.1 protocol's offsets, by <PrinterCalls> in bank 0.
StartPrinter = $FF7442

;; Sends a character to the printer.
;; In: A = the character
PrintCharacter = $FF7489

;; The settings that slot 1's port gets for the printer: 12 bytes, but <StartPrinter> takes one more.
PrinterSettings = $FF7492

;; Calls the port's firmware. <StartPrinter> copies this to <PrinterCode>, since the port's routines end with RTS and
;; run in bank 0.
PrinterCalls = $FF749E

;; Test 2: the RAM of banks $00, $01, $E0 and $E1, but not the added memory. The screen shows the high-resolution page
;; of banks $00 and $E0, and the Super Hi-Res one of $01 and $E1.
;; Out: TestCode = the bank, TestDetail = the bits that are wrong
MemoryTest = $FF74AC

;; Tests a bank from $0400 to $BFFE, and both banks of its language card.
;; In: A = the bank
;; Out: carry = set for bad RAM, with TestDetail = the bits
;; Out: A = 8 bits wide; X, Y = 16 bits wide, but 8 in ROM 03
TestBank = $FF750D

;; Tests a range of memory with 0 and $FF: all of it gets one value and every third byte the other, and then all of it
;; is read. That happens three times, once for each place of the third byte, and again with the values changed over, but
;; for the last time, which is not read.
;; In: X = the first byte, Y = the byte after the last, TestedBank = the bank, A = 8 bits, X, Y = 16 bits wide
;; Out: carry = set for bad RAM, with TestDetail = the bits; ROM 03 also has TestCode = the bank then
TestRange = $FF753F

;; Tests bank 0 from $0000 to $03FF, one byte at a time and with its contents kept: a 0 that moves through eight ones,
;; and a 1 that moves through zeros. The stack is in it.
;;
;; Bad RAM does not come back to the caller: the byte's old value is still on the stack, and RTS takes it as part of the
;; address. The bits in <TestDetail> are right only below $0100, since Y loses its high byte before they are taken.
;; Out: carry = clear
;; Out: X, Y = 8 bits wide
TestLowMemory = $FF75AB

;; Ends <TestLowMemoryOfBank> for bad RAM, but does not come back to its caller, as in <TestLowMemory>.
;; Out: carry = set, TestCode = the bank, TestDetail = the bits, right only below $0100
;; Out: X, Y = 8 bits wide
LowMemoryFailed = $FF75F9

;; Tests the first 1 KB of a bank, one byte at a time and with its contents kept: a 0 that moves through eight ones, and
;; a 1 that moves through zeros. In ROM 03 that can be bank 0, which has the stack and page zero there, so
;; <CellPointer> is in page $10 meanwhile. ROM 00 and ROM 01 have the first byte in X, and get 1 from <TestBank>.
;;
;; Bad RAM does not come back to the caller in ROM 00 and ROM 01: see `LowMemoryFailed`.
;; In: TestedBank = the bank
;; Out: carry = clear, or set for bad RAM in ROM 03 with TestCode = the bank and TestDetail = 0
;; Out: X, Y = 8 bits wide
TestLowMemoryOfBank = $FF7607

;; Test 6: the serial ports' chip.
;; Out: TestCode = 1 for a register, or <TestChannel>'s error
SerialTest = $FF7642

;; Writes the chip's registers that can be read back: 2, 12, 13 and 15.
;; Out: carry = set for an error, with TestCode = 1
TestSccRegisters = $FF764B

;; Tests a register in both channels.
;; In: SccRegister = the register, SccMask = the bits that it has
;; Out: A = 0, or $80 with the N flag set for an error
TestBothChannels = $FF768E

;; Writes each value to a register, and reads it back.
;; In: Y = the channel, SccRegister = the register, SccMask = the bits that it has
;; Out: A = 0, or $80 with the N flag set for an error
TestSccRegister = $FF769F

;; Sends bytes through both channels, with the chip's own loopback.
;; Out: carry = set for an error, with TestCode = <TestChannel>'s error
TestLoopback = $FF76C9

;; Sends each value of a byte through a channel, and waits until it comes back.
;; In: Y = the channel
;; Out: A = 0, or the error: 5 when the transmitter stays full, 6 when the byte is not sent, 7 when none comes, 8 when
;;   it is another, 9 for a receiver's error
TestChannel = $FF76E8

;; Writes <SccInitialValues> to a channel.
;; In: Y = the channel
InitializeChannel = $FF7763

;; Resets the serial ports' chip.
;; Out: Y = <SCC_CHANNEL_A>
ResetScc = $FF777A

;; The registers for <TestLoopback> and their values: asynchronous bytes of 8 bits with 2 stop bits, about 1,200 baud
;; from the chip's baud rate generator, and the loopback.
SccInitialValues = $FF7787

;; Test 3: the soft switches and their status, and the state register's bits for seven of them.
;; Out: TestCode = the bit of the state register or 0, TestDetail = the low byte of the status switch
SwitchTest = $FF7797

;; The soft switches, from the last: the low bytes of the one that turns it off, of the one that turns it on, and of its
;; status. The first eight tried are the state register's bits from 0 up, but the language card's two have each other's
;; bit. The byte $FF stands for bit 1, which has no switch, and the byte after it is not used.
SwitchTable = $FF7806

;; Test 5: the processor's two speeds, by the video's counter.
;; Out: TestCode = 1 for the fast speed or 2 for the slow one, TestDetail = the count
SpeedTest = $FF7832

;; Counts loops of the processor while <VerticalCounter> has one value, which is two lines of the screen.
;; Out: X = the count
MeasureSpeed = $FF785C

;; Test 11: the interrupts of the Mega II and of the clock's second.
;; Out: TestCode = the error: <TestMegaInterrupts> has 1 to 4, and <TestSecondInterrupt> 5 and 6
InterruptTest = $FF7874

;; Waits for an interrupt of the vertical blanking, and one of the quarter second.
;; Out: carry = set for an error, with TestCode = 1 when the blanking has none, 2 when its flag is clear, 3 when the
;;   quarter second has none, 4 when its flag is clear
TestMegaInterrupts = $FF787D

;; Takes <TestMegaInterrupts>'s interrupts: turns them off, and keeps the flags.
MegaInterrupt = $FF7928

;; Waits for an interrupt of the clock's second.
;; Out: carry = set for an error, with TestCode = 5 when there is none, 6 when its flags are wrong
TestSecondInterrupt = $FF7935

;; Takes <TestSecondInterrupt>'s interrupt: keeps the flags, and turns it off. It can turn a scan line's interrupt off
;; too, which nothing uses.
SecondInterrupt = $FF79C8

;; Test 1: the sum of banks $FE and $FF, and in ROM 03 also of $FC and $FD, 16 bits at a time and with each carry
;; added, is <ROM_SUM>. Tests the low memory first, since the test needs it.
;; Out: carry = set for a wrong sum
;; Out: TestCode, TestDetail = the sum
RomTest = $FF79E7

;; Adds up words from the last to the first, with each carry in the next sum.
;; In: Y = the last byte's offset, SumPointer = the first byte's address, DBR = its bank
;; In: A, X, Y = 16 bits wide
;; Out: A = the sum
;; Entry:
;;   Continue = goes on with a sum in A, and the carry
SumWords = $FF7A22

.scope SumWords

;; Goes on with a sum in A, and the carry.
Continue = $FF7A26

.endscope


;; Test 7: sets the clock to 32 times, each with only one bit set, and reads each back. When all are right the true time
;; comes back, without the time that the test took.
;; Out: carry = set for an error, without a code
ClockTest = $FF7A32

;; Sets the clock to <ClockNewTime> and reads it.
;; Out: A, X, Y = 16 bits wide, zero flag = set when the low word is right
SetAndReadClock = $FF7A84

;; Test 10: writes to text page 1 in banks $00 and $01 go to banks $E0 and $E1 too, until <SHADOW_TEXT_PAGE_1_OFF> stops
;; them.
;;
;; It ends with RTS, though <RunTest> calls it from bank $FF with a JSL: the bank stays on the stack, which <NextTest>
;; empties.
;; Out: carry = set for an error, without a code
ShadowTest = $FF7A97

;; Tests the shadowing of a text page: in ROM 00 and ROM 01 of page 1, and in ROM 03 of the page that the caller gives
;; in A, with the bits for <ShadowRegister> that stop it in `ShadowBits`.
;; Out: carry = set for an error
;; Out: A, X, Y = 8 bits wide
TestShadowing = $FF7A9A

;; Fills a text page of a bank, or the even bytes of it when A is 8 bits wide.
;; In: A = the value, TextPointer = the page, X, Y = 16 bits wide
FillTextPage = $FF7AE9

;; Compares the even bytes of a text page of a bank.
;; In: ShadowValue = the value, TextPointer = the page, A = 8 bits, X, Y = 16 bits wide
;; Out: carry = set when one is another
CheckTextPage = $FF7AF6

;; Test 8: the battery RAM, with each byte's own address and then with six patterns. Its contents come back when it
;; passes, and stay lost when it does not.
;; Out: TestCode = 1 for the addresses or 2 for a pattern, TestDetail = the value, TestDetail2 = the byte's number, from
;;   1
BatteryTest = $FF7B0B

;; Writes <BatteryPattern> to the battery RAM, reads it back, and compares all but the checksum's four bytes.
;; Out: carry = set for an error, with A = the value, Y = the byte's number, from 1
;; Out: A, X, Y = 8 bits wide
CheckBattery = $FF7B5D

;; The battery RAM's patterns, from the last.
BatteryPatterns = $FF7B7E

;; Writes 256 bytes to the battery RAM as the settings, which gives them a new checksum.
;; In: X = their address in bank 0, A, X, Y = 16 bits wide
;; Out: DBR = 0
WriteBattery = $FF7B84

;; Reads the battery RAM's 256 bytes from the clock chip, without the firmware's own code for that.
;; In: BatteryPointer = where they go
;; Out: A, X, Y = 8 bits wide
ReadBattery = $FF7B99

;; Reads or writes a byte of the battery RAM: sends the two bytes of the command, and gets or sends the byte.
;; In: Y = the byte's address, overflow = set to read, A = the byte to write
;; Out: A = the byte that was read
TransferBatteryByte = $FF7BB5

;; Sends a byte to the clock chip, or gets one, and waits for the end of it.
;; In: A = the byte
;; Out: A = the byte that came
;; Entry:
;;   Either = sends or gets the byte, as the overflow flag says
TransferClockByte = $FF7BE4

.scope TransferClockByte

;; Sends or gets the byte, as the overflow flag says.
Either = $FF7BE5

.endscope


;; Test 9: the ROM of the microcontroller that runs the keyboard and the mouse, which has one of two sums.
;; Out: TestCode, TestDetail = the sum, or 1 with TestDetail2 = 1 when it does not answer. ROM 00 runs into a brk then
AdbTest = $FF7C01

;; Reads a byte of the microcontroller's memory with the Toolbox's `ReadKeyMicroMem`, called without its dispatcher: the
;; stack gets three bytes for the program's return address, and the return address here for the dispatcher's.
;; In: MicroAddress = the byte's address
;; Out: A = the byte, carry = set for an error
;; Out: A, X, Y = 8 bits wide
ReadMicroByte = $FF7C47

;; Test 4: the RAM's address lines. Every word of the four banks from $0400 to $BFFC and from $D000 to $FFFC gets its
;; own address plus the word at <TestedBank> before the first is read. Shadowing is off, and the language card shows its
;; first bank. On the 1 MB logic board ROM 03 tests banks $02 to $0F too, from $0000 to $FFFC.
;;
;; When the microcontroller does not answer, ROM 03 pulls <ShadowRegister>'s value without having pushed it: a byte of
;; the return address, so that RTL goes elsewhere.
;; Out: carry = set for bad RAM. In ROM 01 the codes go to bank $E1, where <ShowTestNumber> does not look.
AddressTest = $FF7C86

;; Writes to each word its address plus the bank.
;; In: Y = the first word, X = the word after the last, CellPointer = 0 in the bank, TestedBank = the bank
;; In: A, X, Y = 16 bits wide
FillAddresses = $FF7D02

;; Compares what <FillAddresses> wrote.
;; In: Y = the first word, X = the word after the last, CellPointer = 0 in the bank, TestedBank = the bank
;; In: A, X, Y = 16 bits wide
;; Out: carry = set for bad RAM, with TestCode = the right value's low byte
;; Out: TestDetail, TestDetail2 = the address
CheckAddresses = $FF7D13

;; The banks that <AddressTest> tests, from the last.
AddressTestBanks = $FF7D31

;; Test 12: the sound chip and its RAM. Page zero is on the stack while it runs.
;; Out: TestDetail2 = the error: 1 for the RAM, 2 for its addresses, 3 for a register, 4 for the control register, 5 for
;;   the interrupts
SoundTest = $FF7D35

;; Writes a 1 in each bit of each byte of the sound RAM, and reads it.
;; Out: carry = set for an error
;; Out: A, X, Y = 8 bits wide
TestSoundMemory = $FF7D94

;; Reads a byte through the sound registers: the first read only has it fetched.
;; Out: A = the byte
ReadSoundData = $FF7DCA

;; A byte for each bit.
BitValues = $FF7DD1

;; Writes one byte at each address that has one bit set, and looks for it in all of the sound RAM: it must not be at
;; another address. When it is nowhere, that is no error.
;; Out: carry = set for an error
;; Out: A, X, Y = 8 bits wide
TestSoundAddresses = $FF7DD9

;; Clears the sound RAM.
;; In: SoundControl = the RAM, with the address going up by itself, X, Y = 16 bits wide
;; Keeps: X, Y
ClearSoundMemory = $FF7E25

;; Writes a 1 in each bit of the sound chip's registers, up to $DF, and compares the bits that <SoundRegisterMasks> has.
;; Out: carry = set for an error
TestSoundRegisters = $FF7E37

;; The bits that <TestSoundRegisters> compares in each row of 32 registers: the pitches' two bytes, the volumes, the
;; current values, which only read, the waves' addresses, the controls and the sizes. The last row has none of them.
SoundRegisterMasks = $FF7E79

;; Writes a register and a byte of the RAM with the same address, and reads both back.
;; Out: carry = set for an error
TestSoundControl = $FF7E81

;; Starts the 32 oscillators, each after the one before has made its interrupt.
;; In: DBR = 0
;; Out: A = 0, or 5 when an interrupt does not come
;; Out: carry = set for an error
TestSoundInterrupts = $FF7EB6

;; Sets the sound chip's registers: all 32 oscillators on but halted, no volume, and no interrupt left. The border's
;; color changes.
ResetSound = $FF7F2D

;; Writes one value to a row of the sound chip's registers.
;; In: A = the value, X = the first register, Y = their count
;; Keeps: A, X
FillSoundRegisters = $FF7F7A

;; Reads a register of the sound chip.
;; In: X = the register
;; Out: A = its value
ReadSoundRegister = $FF7F8F

;; Writes a register of the sound chip.
;; In: A = the value, X = the register
;; Keeps: A, X, P
SetSoundRegister = $FF7FA2

;; Fills the sound RAM with values that go up by one. A 0, which stops an oscillator, is a 1.
;; Keeps: A, X
FillSoundMemory = $FF7FAD

;; Takes the sound chip's interrupts: halts the oscillator that made one, counts it, and has <TestSoundInterrupts> start
;; the next.
SoundInterrupt = $FF7FD5

;; The address of <SelfTestTable>, which nothing in the ROM uses.
SelfTestPointer = $FF7FFE

;; The table of the functions of the Toolbox's set for the keyboard and the mouse: 4 bytes for each, the address less
;; one.
AdbFunctions = $FF8000

;; Shows the menu that the Option key asks for at power-up.
ShowStartupMenu = $FF9212

