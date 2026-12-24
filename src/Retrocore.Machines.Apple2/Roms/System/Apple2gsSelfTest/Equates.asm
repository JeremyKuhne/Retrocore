; retrocore: style=strict
;; The self-test's memory, and what it uses of the hardware and of the rest of the firmware.

; The soft switches, and their bits.

;; Inherit: <Apple2gsFunctions:MonochromeSelect>
MonochromeSelect = $C021

;; Inherit: <Apple2gsFunctions:VgcInterrupts>
VgcInterrupts = $C023

;; Inherit: <Apple2gsFunctions:VGC_SECOND_ENABLE>
VGC_SECOND_ENABLE = %00000100

;; Inherit: <Apple2gsFunctions:VGC_SECOND>
VGC_SECOND = %01000000

;; The bit of <VgcInterrupts> for any interrupt of the video graphics controller.
VGC_ANY = %10000000

;; The video's vertical counter, without its lowest bit: it changes every two lines.
;; Also: VERTCNT (IIGSFR87)
VerticalCounter = $C02E

;; Inherit: <Apple2gsFunctions:VgcInterruptsOff>
VgcInterruptsOff = $C032

;; Inherit: <Apple2gsFunctions:ClockData>
ClockData = $C033

;; Inherit: <Apple2gsFunctions:ClockControl>
ClockControl = $C034

;; Inherit: <Apple2gsFunctions:CLOCK_START>
CLOCK_START = %10000000

;; Inherit: <Apple2gsFunctions:CLOCK_READ>
CLOCK_READ = %01000000

;; Inherit: <Apple2gsFunctions:CLOCK_HOLD>
CLOCK_HOLD = %00100000

;; Inherit: <Apple2gsFunctions:CLOCK_COMMAND_MEMORY>
CLOCK_COMMAND_MEMORY = %00111000

;; Inherit: <Apple2gsFunctions:CLOCK_COMMAND_READ>
CLOCK_COMMAND_READ = %10000000

;; Inherit: <Apple2gsFunctions:ShadowRegister>
ShadowRegister = $C035

;; The bit of <ShadowRegister> that stops the shadowing of text page 1.
SHADOW_TEXT_PAGE_1_OFF = %00000001

.if ROM_VERSION = 3
;; The bit of <ShadowRegister> that stops the shadowing of Super Hi-Res.
SHADOW_SUPER_HI_RES_OFF = %00001000

;; The bit of <ShadowRegister> that stops the shadowing of text page 2. Only the 1 MB logic board has it.
SHADOW_TEXT_PAGE_2_OFF = %00100000

;; What stops all the shadowing in <ShadowRegister>, and the language card area and the switches of banks $00 and $01.
SHADOW_ALL_OFF = %01111111

;; The bit of <SpeedRegister> that the 1 MB logic board sets as the power comes on, and that programs can write.
SPEED_POWER_ON = %01000000

;; Inherit: <Apple2gsFunctions:AdbData>
AdbData = $C026

;; The bit of <KeyboardMouseStatus> that says <AdbData> has something from the microcontroller.
ADB_DATA_FULL = %00100000

;; The command that reads a byte of the microcontroller's memory. The address follows it, low byte first.
ADB_COMMAND_READ_MEMORY = $09

;; The command that reads the version of the microcontroller's ROM.
ADB_COMMAND_READ_VERSION = $0D

;; The first version of the microcontroller's ROM that is the 1 MB logic board's.
MICRO_VERSION_1_MB = 6

;; The looks at <KeyboardMouseStatus> for the microcontroller, but one.
MICRO_LOOKS = 7500

;; The bank after the last of the 1 MB logic board.
ADDED_BANKS_END = $10

;; The first byte of text page 2.
TextPage2 = $0800

;; The direct page of <TestLowMemoryOfBank>.
TEST_DIRECT_PAGE = $1000
.else
;; What stops all the shadowing in <ShadowRegister>, and the language card area and the switches of banks $00 and $01.
SHADOW_ALL_OFF = %01011111
.endif

;; The serial ports' chip: the command register of channel B, the modem port.
SccCommandB = $C038

;; Inherit: <Apple2gsFunctions:SccDataB>
SccDataB = $C03A

;; Inherit: <Apple2gsFunctions:SoundControl>
SoundControl = $C03C

;; The bit of <SoundControl> for the sound RAM. Without it <SoundData> is the sound chip's registers.
SOUND_MEMORY = %01000000

;; The bit of <SoundControl> that makes <SoundAddress> go up after each byte.
SOUND_ADDRESS_STEP = %00100000

;; The bits of <SoundControl> that are not the volume.
SOUND_CONTROL_BITS = %11110000

;; The volume that <SoundControl> gets for the test.
TEST_VOLUME = 4

;; The volume that `TestSoundInterrupts` leaves in <SoundControl>. `SoundTest` then sets <TEST_VOLUME> again.
NORMAL_VOLUME = 8

;; Inherit: <Apple2gsFunctions:SoundData>
SoundData = $C03D

;; Inherit: <Apple2gsFunctions:SoundAddress>
SoundAddress = $C03E

;; Inherit: <Apple2gsFunctions:MegaInterruptsOff>
MegaInterruptsOff = $C047

;; Inherit: <Apple2gsFunctions:QUARTER_SECOND_INTERRUPT>
QUARTER_SECOND_INTERRUPT = %00010000

;; Inherit: <Apple2gsFunctions:STATE_LANGUAGE_CARD_BANK>
STATE_LANGUAGE_CARD_BANK = %00000100

;; X for slot 6's switches: the slot times 16.
SLOT_6 = $60

;; The offsets of the routines of slot 1's ROM, by the Pascal 1.1 protocol: the start is the first and the output the
;; third.
Slot1Pascal = $C10D

;; The high byte of slot 1's ROM, which its firmware gets in X.
SLOT_1_PAGE = $C1

;; Slot 1 times 16, which its firmware gets in Y.
SLOT_1_TIMES_16 = $10

;; The bit of <VideoMode> that puts Super Hi-Res's bytes in a row in the auxiliary memory, as linear addresses.
VIDEO_LINEAR = %01000000

;; Inherit: <Apple2gsFunctions:TEXT_PAGE_SIZE>
TEXT_PAGE_SIZE = $0400

; The sound chip's registers.

;; The first of the registers for the oscillators' volumes. The two rows before them are the pitches.
SOUND_CHIP_VOLUMES = $40

;; The first of the registers for the pitches' high bytes.
SOUND_CHIP_PITCHES_HIGH = $20

;; The first of the registers for the waves' addresses.
SOUND_CHIP_WAVES = $80

;; The first of the registers that start and stop the oscillators.
SOUND_CHIP_CONTROLS = $A0

;; The first of the registers for the waves' sizes and the resolutions.
SOUND_CHIP_WAVE_SIZES = $C0

;; Inherit: <Apple2gsFunctions:SOUND_CHIP_INTERRUPT>
SOUND_CHIP_INTERRUPT = $E0

;; The register that has the count of oscillators, less one, times 2.
SOUND_CHIP_ENABLE = $E1

;; The sound chip's oscillators.
OSCILLATORS = 32

;; The bit of an oscillator's control register that stops it.
OSCILLATOR_HALTED = %00000001

;; The bit of an oscillator's control register for an interrupt at the end of its wave.
OSCILLATOR_INTERRUPT = %00001000

; The serial ports' chip.

;; Y for channel B, with <SccCommands> and <SccBytes>.
SCC_CHANNEL_B = $3B

;; Y for channel A.
SCC_CHANNEL_A = $3C

;; The command registers, less the channel.
SccCommands = SccCommandB - SCC_CHANNEL_B

;; The data registers, less the channel.
SccBytes = SccDataB - SCC_CHANNEL_B

;; The register that resets the chip.
SCC_RESET = 9

;; What resets both channels in <SCC_RESET>.
SCC_RESET_ALL = %11000000

;; The bit of register 0 that is set when the transmitter can take a byte.
SCC_TRANSMITTER_EMPTY = %00000100

;; The bit of register 0 that is set when a byte has come.
SCC_RECEIVED = %00000001

;; The bit of register 1 that is set when the last byte is out.
SCC_ALL_SENT = %00000001

;; The bits of register 1 for a parity error, an overrun and a framing error.
SCC_RECEIVE_ERRORS = %01110000

; The rest of the firmware.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FF0000

;; Inherit: <Apple2gsFunctions:InterruptVectors>
InterruptVectors = $E10010

;; Inherit: <Apple2gsFunctions:SystemDeathVector>
SystemDeathVector = $E1001C

;; Inherit: <Apple2gsFunctions:FirmwareVectors>
FirmwareVectors = $E10080

;; Inherit: <Apple2gsFunctions:WriteSettingsVector>
WriteSettingsVector = FirmwareVectors

;; Inherit: <Apple2gsFunctions:Settings>
Settings = $E102C0

;; Inherit: <Apple2gsFunctions:ClockTime>
ClockTime = $E103E1

;; Inherit: <Apple2gsFunctions:ClockNewTime>
ClockNewTime = $E103E5

;; The vector for reading the battery RAM into <Settings>.
;; Also: TOREADBR (IIGSFR87)
ReadSettingsVector = FirmwareVectors + 4

;; The vector for setting the clock to <ClockNewTime>.
;; Also: TOWRITETIME (IIGSFR87)
WriteTimeVector = FirmwareVectors + 8

;; The vector for reading the clock into <ClockTime>.
;; Also: TOREADTIME (IIGSFR87)
ReadTimeVector = FirmwareVectors + 12

.if ROM_VERSION != 3
;; The table of the functions of the Toolbox's set for the keyboard and the mouse: 4 bytes for each, the address less
;; one.
AdbFunctions = $FF8000

;; The place of `ReadKeyMicroMem` in <AdbFunctions>.
READ_MICRO_MEMORY = 11

;; The command that `ReadKeyMicroMem` takes for the microcontroller's memory.
ADB_READ_MICRO_MEMORY = 9

;; The state of the Toolbox's set for the keyboard and the mouse.
AdbState = $E10FD6

;; The count of devices that the Toolbox asks, and the word after it.
AdbDevices = $E10FD8
.endif

;; The sum of the ROM's words, which its makers set.
ROM_SUM = $1234

;; Where the microcontroller has its ROM.
MICRO_ROM = $1400

.if ROM_VERSION = 3
;; Where the 1 MB logic board's microcontroller has its ROM.
MICRO_ROM_4_KB = $1000
.endif

;; The byte after it.
MICRO_ROM_END = $2000

;; The sum of its words.
MICRO_ROM_SUM = $F772

;; The sum of its words in the other version.
MICRO_ROM_SUM_2 = $2672

; The self-test's memory in page zero, whose bytes the tests share.

;; The bank that is tested, from address 0: 3 bytes.
CellPointer = $04

;; <TestRange>'s value for every third byte.
TestPattern = $07

;; The place of the third byte: 2, 1 and 0.
ThirdPlace = $09

.if ROM_VERSION = 0
;; Which of <AddressTestBanks> <AddressTest> has.
BankIndex = $0A
.endif

;; <TestRange>'s value for the other bytes.
OtherPattern = $0B

;; The text page of the shadowing's test: 3 bytes, and one more that the bank's word writes.
TextPointer = $0A

.if ROM_VERSION = 3
;; What <TestShadowing> gives <ShadowRegister> to stop the shadowing.
ShadowBits = $0E
.endif

;; Where <ReadBattery> puts the bytes: 3 bytes.
BatteryPointer = $10

;; Where <AdbTest>'s next byte goes.
MicroPointer = $10

;; The address of slot 1's first routine.
PortInitialize = $10

;; The address of slot 1's output routine.
PortWrite = $12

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

; The sound test's memory, in the page zero that it has on the stack.

;; The interrupts that have come.
SoundInterrupts = $00

;; The loops that are left for an interrupt.
SoundWait = $02

;; 0 when the next oscillator is to start, and otherwise $FF. First it counts the oscillators' pitches.
SoundStarted = $06

.if ROM_VERSION = 3
;; The bit that is tested.
SoundBit = $07
.endif

;; The bits that a register should give.
SoundExpected = $08

; The burn-in's record, which the battery RAM keeps.

;; The record: 22 bytes. The last is <TestNumber>, which nothing needs from the record.
BurnInRecord = $0300

;; The bytes of <BurnInRecord>.
BURN_IN_RECORD_SIZE = 22

;; The record in the settings.
BurnInSettings = Settings + $A1

;; The last failure: the test's number and its three codes.
BurnInFailure = $0300

.if ROM_VERSION = 3
;; The tests that have failed: a bit for each from test 1 in bit 0.
BurnInFailed = $0304
.endif

;; The passes that are done.
BurnInPasses = $0306

;; The passes without a failure.
BurnInGood = $0308

.if ROM_VERSION = 3
;; The number of passes before the first with a failure. 0 stands for none yet, so a failure in the first pass is not
;; kept.
BurnInFirstBad = $030A
.else
;; The passes with one.
BurnInBad = $030A
.endif

;; The number of passes before the last with a failure.
BurnInLastBad = $030C

;; The passes to do.
BurnInWanted = $030E

;; <BurnInMarkBytes>, for a record that is there.
BurnInMark = $0310

;; The tests to run: a bit for each from test 1 in bit 0.
BurnInTests = $0313

; The self-test's memory.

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

;; The column of the next character.
ShowColumn = $0327

;; The number of <BatteryTest>'s pattern.
PatternsLeft = $0327

;; $FF when a character goes to the printer too.
PrintToo = $0329

.if ROM_VERSION = 3
;; The version of the microcontroller's ROM.
MicroVersion = $032B
.endif

;; The place for "RM", at the start of the third line.
RomMessage = $0500

;; The screen's last line.
LastLine = $07D0

;; The first line, less the 15 columns that <ShowTestNumber> starts at.
StaggeredLine1 = $03F1

;; The same for the second line, one column further right.
StaggeredLine2 = $0472

;; The same for the third line, one more column further right.
StaggeredLine3 = $04F3

;; Where <PrinterCalls> runs.
PrinterCode = $2000

;; The loops that are left, low byte first.
SerialWaits = $0800

;; The value that goes out, or to a register.
SerialValue = $080C

;; The register that is tested.
SccRegister = $080D

;; The bits that the register has.
SccMask = $080E

;; What the register should give.
SccExpected = $080F

;; The loops that are left for an interrupt, low byte first: 2 bytes, or 3 for the clock's.
InterruptWaits = $0800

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

;; The control bytes of Super Hi-Res's lines, in the auxiliary memory that shadows them.
ScanLineControl = $019D00

;; The clock's time, in bank $E1.
SavedTime = $0900

;; <CheckTextPage>'s value.
ShadowValue = $0800

;; The battery RAM's contents.
SavedBattery = $0800

;; What the test writes to the battery RAM.
BatteryPattern = $0900

;; What it reads back.
BatteryRead = $0A00

;; The bytes of the battery RAM before its checksum.
BATTERY_TESTED = 252

;; The address of the microcontroller's next byte.
MicroAddress = $0B00

;; The byte that it gave.
MicroByte = $0B02

;; Its ROM.
MicroRom = $0B04

; The ends of the self-test.

;; Bit 7, which the screen's normal characters have.
TEXT_NORMAL = $80

;; The half cycles of the beep when all is well.
BEEP_GOOD_TURNS = 1000

;; <Delay>'s value for one.
BEEP_GOOD_DELAY = 17

;; The half cycles of the beep for a failure.
BEEP_BAD_TURNS = 10000

;; <Delay>'s value for one.
BEEP_BAD_DELAY = 5

; Speeds, by <MeasureSpeed>'s count.

;; The count at the fast speed, which can be one more.
FAST_COUNT = $19

;; The count at the slow speed, which can be one more.
SLOW_COUNT = $0C

.if ROM_VERSION = 0
;; <TestMask> for a burn-in with Open Apple down: all but <ClockTest> and <BatteryTest>.
BURN_IN_FIRST_TESTS = $FF3F
.endif
