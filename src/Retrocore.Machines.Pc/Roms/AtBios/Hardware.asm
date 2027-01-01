; retrocore: style=strict

;; The ports of an IBM PC AT's board and adapters, and the values that the BIOS writes to them and to the 80286.

;; The address of the segment that the ROMs are in. A label less this is its offset there.
ROM_BASE = $F0000

;; The segment that the ROMs are in.
;; Also: CODE (PCAT86)
BIOS_SEGMENT = ROM_BASE>>4

;; A byte times this is in both halves of a word: a number of the clock's memory that is to be read in AL, and then
;; written with its number in AH.
;; Also: X (PCAT86)
BOTH = $0101

;; A byte times this is in the high half of a word.
;; Also: H (PCAT86)
HIGH = $0100

; The first DMA controller, an 8237, for bytes. Each address and count takes two bytes, the low one first.

;; Channel 0's address.
;; Also: DMA (PCAT86)
DmaAddress0 = $00

;; Channel 2's address: the diskette.
DmaAddress2 = $04

;; Channel 2's count, less 1.
DmaCount2 = $05

;; The command register, and the status when it is read.
;; Also: DMA08 (PCAT86)
DmaCommand = $08

;; Turns a channel, in bits 0 and 1, on, or off with bit 2.
DmaMask = $0A

;; A channel's mode, with the channel in bits 0 and 1.
DmaMode = $0B

;; Any write makes the next byte of an address or count the low one.
DmaByteOrder = $0C

;; Any write resets the controller.
DmaReset = $0D

;; For <DmaMode>: channel 2 writes the diskette's bytes to memory.
DMA_DISKETTE_READ = $46

; The second DMA controller, for words, whose channels are 4 to 7. Its registers are two ports apart.

;; Channel 4's address.
;; Also: DMA1 (PCAT86)
DmaAddress4 = $C0

;; The command register.
;; Also: DMA18 (PCAT86)
SecondDmaCommand = $D0

;; Turns a channel on, or off with bit 2.
SecondDmaMask = $D4

;; A channel's mode.
SecondDmaMode = $D6

;; Any write resets the controller.
SecondDmaReset = $DA

; The page registers, which hold the high bits of the DMA channels' addresses. The startup keeps bytes in those that it
; doesn't use yet.

;; The number of the test that is going on, for a card with lights: a page register that no channel has. The services
;; for the extended memory keep their answer here.
;; Also: MFG_PORT (PCAT86)
Checkpoint = $80

;; Bits 16 to 23 of channel 2's addresses.
;; Also: DMA_PAGE (PCAT86)
DmaPage2 = $81

;; Bits 16 to 23 of channel 3's addresses.
DmaPage3 = $82

;; Bits 16 to 23 of channel 1's addresses.
DmaPage1 = $83

;; Bits 16 to 23 of channel 0's addresses. The tests have here which parity errors count.
DmaPage0 = $87

;; One that no channel has. The memory's test has bits 16 to 23 of its address here.
SpareBank = $84

;; Another one: bits 8 to 15 of the address of an error.
SpareOffsetHigh = $85

;; Another one: bits 0 to 7 of it.
SpareOffset = $86

;; Another one: <BoardControl> at the time of an error.
SpareStatus = $88

;; The high bits of the addresses of the memory's refresh, and the last page register.
;; Also: LAST_DMA_PAGE (PCAT86)
RefreshPage = $8F

; The interrupt controllers, two 8259s. The second's interrupts come through the first's number 2.

;; The first controller's commands.
;; Also: INTA00 (PCAT86)
InterruptControl = $20

;; A 1 for each of the first controller's eight interrupts that is held off: bit 0, the timer; 1, the keyboard; 2, the
;; second controller; 4, the first serial adapter; 6, the diskette.
;; Also: INTA01 (PCAT86)
InterruptMask = $21

;; The second controller's commands.
;; Also: INTB00 (PCAT86)
SecondInterruptControl = $A0

;; A 1 for each of the second controller's eight interrupts that is held off: bit 0, the clock; 5, the 80287; 6, the
;; fixed disk.
;; Also: INTB01 (PCAT86)
SecondInterruptMask = $A1

;; For <InterruptControl>: the interrupt is dealt with, and the next may come.
;; Also: EOI (PCAT86)
END_OF_INTERRUPT = $20

;; The number of the interrupt that is the second controller's first.
;; Also: INT_TYPE (PCAT86)
FIRST_SECOND_INTERRUPT = $70

;; The number of the interrupt for the display's services.
;; Also: INT_VIDEO (PCAT86)
DISPLAY_INTERRUPT = $10

; The timer, an 8254 that counts 1,193,182 times a second.

;; The counter whose end is the timer's interrupt.
;; Also: TIMER (PCAT86), TIMER0 (PCAT84)
Timer0 = $40

;; The counter that asks for each refresh of the memory.
Timer1 = $41

;; The counter for the speaker.
Timer2 = $42

;; The counters' modes.
;; Also: TIM_CTL (PCAT84)
TimerControl = $43

.if VERSION = 3

;; What the test of the speed has left of 65,536 loops when the machine is as fast as can be: 8 MHz, and a little more.
;; With <ANY_SPEED>, no number is lower.
;; Also: RATE_UPPER (PCAT86)
.if ANY_SPEED
SPEED_FASTEST = 0
.else
SPEED_FASTEST = $F600
.endif

.endif

.if VERSION = 2

;; What the test of the speed has left of 65,536 loops when the machine is as fast as can be: 6 MHz, and a little more.
;; Also: RATE_UPPER (PCAT86)
SPEED_FASTEST = $F8A7

.endif

.if VERSION >= 2

;; What it has left when the machine is as slow as it may be. With <ANY_SPEED>, no number is higher.
;; Also: RATE_LOWER (PCAT86)
.if ANY_SPEED
SPEED_SLOWEST = $FFFF
.else
SPEED_SLOWEST = $F9FD
.endif

.endif

;; Times what IBM counts, the loops of the waits that would end too early on a faster processor: enough for one of up to
;; 32 MHz. Those are of a time out or of a chip's time, which may be longer.
.if ANY_SPEED
WAIT_SCALE = 4
.else
WAIT_SCALE = 1
.endif

; The keyboard's controller, an 8042, and the board's register.

;; A byte from the keyboard or its controller, and one to them.
;; Also: PORT_A (PCAT86), KBD_IN (PCAT84), KB_DATA (PCAT84)
KeyboardData = $60

;; Bit 0, counter 2 counts; 1, it drives the speaker; 2 and 3, no parity checks of the board's memory and of the
;; adapters'. When read, bit 4 turns with each refresh of the memory; 5 is counter 2's output; 6, a parity error on an
;; adapter; 7, one on the board.
;; Also: PORT_B (PCAT86), KB_CTL (PCAT84)
BoardControl = $61

;; The keyboard controller's status: <OUTPUT_FULL> and those after it. A write is a command to it, as <READ_INPUTS>.
;; Also: STATUS_PORT (PCAT86)
KeyboardController = $64

;; In <BoardControl>: neither parity check, which also clears what they found.
;; Also: RAM_PAR_OFF (PCAT86)
PARITY_CHECKS_OFF = %00001100

;; In <BoardControl>: all but the bits of <PARITY_CHECKS_OFF>.
;; Also: RAM_PAR_ON (PCAT86)
PARITY_CHECKS_ON = %11110011

;; In <BoardControl>: either parity error.
;; Also: PARITY_ERR (PCAT86)
PARITY_ERRORS = %11000000

;; In <BoardControl>: a parity error on an adapter.
;; Also: IO_CHECK (PCAT86), IO_CHK (PCAT84)
ADAPTER_PARITY_ERROR = $40

;; In <BoardControl>: a parity error on the board.
;; Also: PARITY_CHECK (PCAT86), PRTY_CHK (PCAT84)
BOARD_PARITY_ERROR = $80

;; In <BoardControl>: turns with each refresh of the memory, every 15 microseconds.
;; Also: REFRESH_BIT (PCAT86)
REFRESH_TOGGLE = $10

;; In <BoardControl>: counter 2 counts.
;; Also: GATE2 (PCAT86)
TIMER2_GATE = $01

;; In <BoardControl>: counter 2 drives the speaker.
;; Also: SPK2 (PCAT86)
SPEAKER_ON = $02

;; In <KeyboardController>: there is a byte to read from <KeyboardData>.
;; Also: OUT_BUF_FULL (PCAT86)
OUTPUT_FULL = $01

;; In <KeyboardController>: the controller hasn't taken the last byte.
;; Also: INPT_BUF_FULL (PCAT86)
INPUT_FULL = $02

;; In <KeyboardController>: 0 after the power came on, until the controller has tested itself.
;; Also: SYS_FLAG (PCAT86)
SYSTEM_TESTED = $04

;; In <KeyboardController>: the lock lets the keyboard work.
;; Also: KYBD_INH (PCAT86)
CONTROLLER_UNLOCKED = $10

; The keyboard controller's commands, for <KeyboardController>.

;; The next byte is the controller's command byte: bit 0, interrupts; 2, the machine has been tested; 3, the lock
;; doesn't count; 4, the keyboard off; 5 and 6, the older keyboard's ways and scan codes.
;; Also: WRITE_8042_LOC (PCAT86), WRITE_8042_RAM (PCAT84)
WRITE_COMMAND_BYTE = $60

;; Test the controller, which answers $55.
;; Also: SELF_TEST (PCAT86), SELF_8042_TEST (PCAT84)
TEST_CONTROLLER = $AA

;; Test the lines to the keyboard, with 0 as the answer when they are well.
;; Also: INTR_FACE_CK (PCAT86)
TEST_KEYBOARD_LINES = $AB

;; Hold the keyboard off.
;; Also: DIS_KBD (PCAT86)
KEYBOARD_OFF = $AD

;; Let the keyboard send.
;; Also: ENA_KBD (PCAT86)
KEYBOARD_ON = $AE

;; Read the controller's inputs, the bits of <BoardJumpers>.
;; Also: READ_8042_INPUT (PCAT86)
READ_INPUTS = $C0

;; The next byte is the controller's outputs: <A20_ON> or <A20_OFF>.
WRITE_OUTPUTS = $D1

;; Read the keyboard's clock in bit 0 and its data in bit 1.
;; Also: KYBD_CLK_DATA (PCAT86)
READ_TEST_INPUTS = $E0

;; Reset the 80286: pulse the output that is wired to it.
;; Also: SHUT_CMD (PCAT86)
RESET_CPU = $FE

;; For <WRITE_OUTPUTS>: address line 20 works.
;; Also: ENABLE_BIT20 (PCAT86)
A20_ON = $DF

;; For <WRITE_OUTPUTS>: address line 20 is held at 0, so that addresses go round at the first megabyte as an 8088's do.
;; Also: DISABLE_BIT20 (PCAT86)
A20_OFF = $DD

;; In the answer to <READ_TEST_INPUTS>: the keyboard's clock is high.
;; Also: KYBD_CLK (PCAT86)
KEYBOARD_CLOCK = $01

; The keyboard's commands, for <KeyboardData>, and its answers.

;; Ask what the keyboard is.
;; Also: KB_READ_ID (PCAT86)
READ_IDENTITY = $F2

;; The next byte is the lights.
;; Also: LED_CMD (PCAT86)
SET_LIGHTS = $ED

;; Let the keyboard scan its keys.
;; Also: KB_ENABLE (PCAT86)
ENABLE_KEYBOARD = $F4

;; The keyboard has taken a byte.
;; Also: KB_ACK (PCAT86)
KEYBOARD_ACKNOWLEDGES = $FA

;; The keyboard didn't understand a byte.
;; Also: KB_RESEND (PCAT86)
KEYBOARD_WANTS_AGAIN = $FE

;; The keyboard's test found nothing wrong.
;; Also: KB_OK (PCAT86)
KEYBOARD_WELL = $AA

;; The keyboard had more keys than it can hold.
;; Also: KB_OVER_RUN (PCAT86)
KEYBOARD_OVERRUN = $FF

;; The first byte of an enhanced keyboard's identity.
;; Also: ID_1 (PCAT86)
IDENTITY_FIRST = $AB

;; The second byte, after the controller has turned it into the older codes.
;; Also: ID_2 (PCAT86)
IDENTITY_SECOND = $41

;; Another second byte.
;; Also: ID_2A (PCAT86)
IDENTITY_SECOND_OTHER = $85

;; Comes before the code of a key that the first PC's keyboard doesn't have.
;; Also: MC_E0 (PCAT86)
MARK_E0 = $E0

;; Comes before the codes of the Pause key.
;; Also: MC_E1 (PCAT86)
MARK_E1 = $E1

; The clock, an MC146818 with 64 bytes of memory that a battery keeps. Bytes from $10 are the machine's settings.

;; The number of the clock's byte that <CmosData> is to read or write.
;; Also: CMOS_PORT (PCAT86), CADR_PRT (PCAT84)
CmosAddress = $70

;; The clock's byte.
;; Also: CMOS_DATA (PCAT86), CDATA_PRT (PCAT84)
CmosData = $71

;; In <CmosAddress>: holds off the interrupt that can't be masked, which the parity checks raise.
;; Also: NMI (PCAT86)
NMI_OFF = $80

;; The seconds, in decimal digits as all of the time is.
;; Also: CMOS_SECONDS (PCAT86)
ClockSeconds = $00

;; The alarm's seconds.
;; Also: CMOS_SEC_ALARM (PCAT86)
ClockAlarmSeconds = $01

;; The minutes.
;; Also: CMOS_MINUTES (PCAT86)
ClockMinutes = $02

;; The alarm's minutes.
;; Also: CMOS_MIN_ALARM (PCAT86)
ClockAlarmMinutes = $03

;; The hours.
;; Also: CMOS_HOURS (PCAT86)
ClockHours = $04

;; The alarm's hours.
;; Also: CMOS_HR_ALARM (PCAT86)
ClockAlarmHours = $05

;; The day of the month.
;; Also: CMOS_DAY_MONTH (PCAT86)
ClockDay = $07

;; The month.
;; Also: CMOS_MONTH (PCAT86)
ClockMonth = $08

;; The year's last two digits.
;; Also: CMOS_YEAR (PCAT86)
ClockYear = $09

;; Bit 7 is 1 while the time changes. Bits 4 to 6 are the clock's crystal, and 0 to 3 how often its periodic interrupt
;; comes.
;; Also: CMOS_REG_A (PCAT86), CLK_UP (PCAT84)
ClockStatusA = $0A

;; Bit 7 holds the clock; 6, 5 and 4 let the periodic interrupt, the alarm's and the update's come; 1, 24 hours; 0,
;; summer time.
;; Also: CMOS_REG_B (PCAT86), CMOS_ALARM (PCAT84)
ClockStatusB = $0B

;; Which interrupts came, in bits 4 to 7. Reading it clears them.
;; Also: CMOS_REG_C (PCAT86)
ClockStatusC = $0C

;; Bit 7 is 1 while the battery is good.
;; Also: CMOS_REG_D (PCAT86), BATTERY_COND_STATUS (PCAT84)
ClockStatusD = $0D

;; What the startup found wrong: <CMOS_POWER_LOST> and those after it.
;; Also: CMOS_DIAG (PCAT86), DIAG_STATUS (PCAT84), CMOSDSB_ADDR (PCAT84)
CmosDiagnostics = $0E

;; Why the 80286 is reset: the entry of <AfterShutdown> to go on at.
;; Also: CMOS_SHUT_DOWN (PCAT86), SHUT_DOWN (PCAT84)
CmosShutdown = $0F

;; The diskette drives' types, the first drive's in bits 4 to 7: 0, none; 1, 360K; 2, 1.2 MB.
;; Also: CMOS_DISKETTE (PCAT86), CMOSDSK_BYTE (PCAT84), CMOS_BEGIN (PCAT84)
CmosDiskettes = $10

;; The fixed disks' types, the first one's in bits 4 to 7, or 15 for a type in <CmosDisk0Type> or <CmosDisk1Type>.
;; Also: CMOS_DISK (PCAT86), HD_FILE_TYPE (PCAT84)
CmosDisks = $12

;; What the settings say the machine has, as the low byte of <Equipment>.
;; Also: CMOS_EQUIP (PCAT86), C_EQUIP (PCAT84)
CmosEquipment = $14

;; The kilobytes of memory from address 0 that the settings say, the low byte.
;; Also: CMOS_B_M_S_LO (PCAT86), M1_SIZE_LO (PCAT84)
CmosMemory = $15

;; Its high byte.
;; Also: CMOS_B_M_S_HI (PCAT86), M1_SIZE_HI (PCAT84)
CmosMemoryHigh = $16

;; The kilobytes of memory above the first megabyte that the settings say, the low byte.
;; Also: CMOS_E_M_S_LO (PCAT86), M2_SIZE_LO (PCAT84)
CmosAddedMemory = $17

;; Its high byte.
;; Also: CMOS_E_M_S_HI (PCAT86), M2_SIZE_HI (PCAT84)
CmosAddedMemoryHigh = $18

;; The first fixed disk's type, from 16.
;; Also: CMOS_DISK_1 (PCAT86)
CmosDisk0Type = $19

;; The second fixed disk's type, from 16.
;; Also: CMOS_DISK_2 (PCAT86)
CmosDisk1Type = $1A

;; The sum of the bytes from $10 to $2D, the high byte first.
;; Also: CMOS_CKSUM_HI (PCAT86)
CmosChecksum = $2E

;; Its low byte.
;; Also: CMOS_CKSUM_LO (PCAT86)
CmosChecksumLow = $2F

;; The kilobytes of memory above the first megabyte that the startup found, the low byte.
;; Also: CMOS_U_M_S_LO (PCAT86), M_SIZE_LO (PCAT84)
CmosFoundMemory = $30

;; Its high byte.
;; Also: CMOS_U_M_S_HI (PCAT86), M_SIZE_HI (PCAT84)
CmosFoundMemoryHigh = $31

;; The century, 19 or 20.
;; Also: CMOS_CENTURY (PCAT86)
CmosCentury = $32

;; Bit 7, <CMOS_640K>. The settings program uses bit 6.
;; Also: CMOS_INFO128 (PCAT86), INFO_STATUS (PCAT84)
CmosMemoryInfo = $33

;; In <CmosDiagnostics>: the battery failed.
;; Also: BAD_BAT (PCAT86)
CMOS_POWER_LOST = $80

;; In <CmosDiagnostics>: the settings' sum is wrong.
;; Also: BAD_CKSUM (PCAT86)
CMOS_BAD_SUM = $40

;; In <CmosDiagnostics>: the settings aren't what the machine has.
;; Also: BAD_CONFIG (PCAT86)
CMOS_BAD_SETTINGS = $20

;; In <CmosDiagnostics>: the memory isn't as large as the settings say.
;; Also: W_MEM_SIZE (PCAT86)
CMOS_WRONG_MEMORY = $10

;; In <CmosDiagnostics>: the fixed disk failed, so don't start the system from it.
;; Also: HF_FAIL (PCAT86)
CMOS_DISK_FAILED = $08

;; In <CmosDiagnostics>: the clock stands still or its time can't be.
;; Also: CMOS_CLK_FAIL (PCAT86)
CMOS_BAD_TIME = $04

;; In <CmosMemoryInfo>: there are 640K of memory from address 0, and not 512K.
;; Also: M640K (PCAT86)
CMOS_640K = $80

; The 80287's ports.

;; A write lets the 80287 go on after an error.
;; Also: X287 (PCAT86)
MathClear = $F0

;; A write resets the 80287.
MathReset = $F1

; The fixed disk's controller.

;; The data, a word at a time.
;; Also: HF_PORT (PCAT86)
DiskData = $01F0

;; What went wrong, a bit for each error, as <DISK_NO_MARK>. When written, the cylinder where the writing changes, over
;; 4.
DiskErrors = $01F1

;; The number of sectors.
DiskSectorCount = $01F2

;; The cylinder's low byte. The high one goes to the next port.
DiskCylinder = $01F4

;; The head in bits 0 to 3, the drive in bit 4, and $A0 for sectors of 512 bytes with ECC.
DiskHead = $01F6

;; The controller's commands, as <DISK_READ>, and its status: <DISK_BUSY> and those after it.
DiskCommand = $01F7

;; Bit 1 holds off the fixed disk's interrupt; 2 resets the controller; 3 lets it use heads 8 to 15. When read, it is
;; the status again, and the interrupt stays.
;; Also: HF_REG_PORT (PCAT86)
DiskControl = $03F6

;; In the status: the controller works.
;; Also: ST_BUSY (PCAT86)
DISK_BUSY = $80

;; In the status: the drive is ready.
;; Also: ST_READY (PCAT86)
DISK_READY = $40

;; In the status: the drive can't write.
;; Also: ST_WRT_FLT (PCAT86)
DISK_WRITE_FAULT = $20

;; In the status: the heads are at the cylinder.
;; Also: ST_SEEK_COMPL (PCAT86)
DISK_SEEK_DONE = $10

;; In the status: the controller has data to give, or wants it.
;; Also: ST_DRQ (PCAT86)
DISK_DATA_WANTED = $08

;; In the status: the data was wrong, and has been put right.
;; Also: ST_CORRCTD (PCAT86)
DISK_CORRECTED = $04

;; In the status: <DiskErrors> says what went wrong.
;; Also: ST_ERROR (PCAT86)
DISK_FAILED = $01

;; In <DiskErrors>: no data mark after the sector's number.
;; Also: ERR_DAM (PCAT86)
DISK_NO_MARK = $01

;; A command: go to track 0.
;; Also: RECAL_CMD (PCAT86)
DISK_HOME = $10

;; A command: read.
;; Also: READ_CMD (PCAT86)
DISK_READ = $20

;; A command: write.
;; Also: WRITE_CMD (PCAT86)
DISK_WRITE = $30

;; A command: read, and only check.
;; Also: VERIFY_CMD (PCAT86)
DISK_VERIFY = $40

;; A command: format a track.
;; Also: FMTTRK_CMD (PCAT86)
DISK_FORMAT = $50

;; A command: go to a cylinder.
;; Also: SEEK_CMD (PCAT86)
DISK_SEEK = $70

;; A command: test the controller.
;; Also: DIAG_CMD (PCAT86)
DISK_TEST = $90

;; A command: take the drive's heads and sectors.
;; Also: SET_PARM_CMD (PCAT86)
DISK_SET_MEASURES = $91

;; With a command: don't try again.
;; Also: NO_RETRIES (PCAT86)
DISK_NO_RETRIES = $01

;; With a command: the four bytes of the check too.
;; Also: ECC_MODE (PCAT86)
DISK_WITH_CHECK = $02

; The other adapters.

;; The game adapter: the sticks in bits 0 to 3, and the buttons in 4 to 7.
GamePort = $0201

;; The monochrome adapter's 6845: the number of a register. Its value goes to the next port.
MONOCHROME_CRTC = $03B4

;; The monochrome adapter's mode register.
MonochromeMode = $03B8

;; The monochrome adapter's status.
MonochromeStatus = $03BA

;; The color adapter's 6845: the number of a register. Its value goes to the next port.
COLOR_CRTC = $03D4

;; The color adapter's mode register.
ColorMode = $03D8

;; The color adapter's status: bit 0, the memory may be used without snow; 1, the light pen's trigger; 2, the light
;; pen's switch; 3, the vertical retrace.
ColorStatus = $03DA

;; In <ColorStatus>: the vertical retrace.
;; Also: RVRT (PCAT86)
RETRACE = $08

;; In <ColorStatus>: the display's memory may be used without snow.
;; Also: RHRZ (PCAT86)
NO_SNOW = $01

;; The diskette adapter's register: bits 0 and 1, a drive; 2, no reset; 3, interrupts and DMA; 4 and 5, the drives'
;; motors.
DisketteControl = $03F2

;; The diskette controller's status: bit 4, busy; 6, the next byte comes from it; 7, it is ready to pass
;; a byte.
DisketteState = $03F4

;; When written, the data rate: 0, 500,000 bits a second; 1, 300,000; 2, 250,000. When read, bit 7 is 1 after the
;; diskette was changed.
DisketteRate = $03F7

;; In <DisketteRate>: the drive's door has been open.
;; Also: DSK_CHG (PCAT86)
DISKETTE_CHANGED = $80

.if VERSION >= 2

;; In the 1985 versions, where the fixed disk's services keep a command, by BP: the eight bytes for <DiskErrors> to
;; <DiskCommand>, of which the last isn't used.
;; Also: CMD_BLOCK (PCAT86)
CommandBlock = -8

.endif

;; In the first of <ControllerStatus> after the command 4: the head is at track 0.
;; Also: HOME (PCAT86)
DRIVE_AT_HOME = $10

;; A track that a drive with 40 doesn't have, so its head comes to the stop before.
;; Also: TRK_SLAP (PCAT86)
STOP_TRACK = 48

;; Where the search for track 0 begins, a track at a time.
;; Also: QUIET_SEEK (PCAT86)
SLOW_TRACK = 10

; A medium's parameters: those that <DisketteTableVector> points at, and then two more.

.if VERSION = 3

;; The second one: the head's load time.
;; Also: MD_SPEC2 (PCAT86)
MediaSpecify2 = 1

;; The sectors of a track.
;; Also: MD_SEC_TRK (PCAT86)
MediaSectors = 4

;; The gap between two sectors, for reading and writing.
;; Also: MD_GAP (PCAT86)
MediaGap = 5

;; The number of the last track.
;; Also: MD_MAX_TRK (PCAT86)
MediaLastTrack = 11

;; The data rate, as in <RATE_BITS>.
;; Also: MD_RATE (PCAT86)
MediaRate = 12

.endif

; The 80286's protected mode. A selector is eight times the number of a segment's descriptor in a table of them.

;; In the machine status word: protected mode, which only a reset ends.
;; Also: VIRTUAL_ENABLE (PCAT86)
PROTECTED_MODE = $0001

;; In a descriptor of eight bytes: the segment's size, less 1.
;; Also: SEG_LIMIT (PCAT86)
DescriptorLimit = 0

;; In a descriptor: bits 0 to 15 of the segment's address.
;; Also: BASE_LO_WORD (PCAT86)
DescriptorBase = 2

;; In a descriptor: bits 16 to 23 of the segment's address.
;; Also: BASE_HI_BYTE (PCAT86)
DescriptorBaseHigh = 4

;; In a descriptor: what the segment is, as <DATA_ACCESS>.
;; Also: DATA_ACC_RIGHTS (PCAT86)
DescriptorAccess = 5

;; In a descriptor: 0.
;; Also: DATA_RESERVED (PCAT86)
DescriptorReserved = 6

;; A segment of data that may be written, for the system.
;; Also: CPL0_DATA_ACCESS (PCAT86)
DATA_ACCESS = %10010011

;; A segment of data that may be written, for any program.
;; Also: CPL3_DATA_ACCESS (PCAT86)
USER_DATA_ACCESS = %11110011

;; A segment of code, for the system.
;; Also: CPL0_CODE_ACCESS (PCAT86)
CODE_ACCESS = %10011011

;; A table of a task's own descriptors.
;; Also: LDT_DESC (PCAT86)
LOCAL_TABLE_ACCESS = %11100010

;; The state of a task that isn't running.
;; Also: FREE_TSS (PCAT86)
TASK_ACCESS = %10000001

;; A gate for an interrupt, which holds off others.
;; Also: INT_GATE (PCAT86)
INTERRUPT_GATE = %10000110

;; A gate for an interrupt that lets others come.
TRAP_GATE = %10000111

;; The size of a segment of 64K, less 1.
;; Also: MAX_SEG_LEN (PCAT86)
SEGMENT_64K = $FFFF

;; Bits 0 to 15 of the ROM's address.
ROM_LOW = $0000

;; Bits 16 to 23 of the ROM's address.
ROM_HIGH = $0F

; The descriptors of the startup's tests, in a table at <TestGdt> in segment 0.

;; The table of the interrupts' gates, 256 of them, in segment 0.
;; Also: SYS_IDT_LOC (PCAT86)
TestIdt = $D0A0

;; The length of <TestIdt>.
;; Also: SYS_IDT_LEN (PCAT86)
IDT_LENGTH = 256*8

;; The table of the descriptors that the selectors below are of, in segment 0.
;; Also: GDT_LOC (PCAT86)
TestGdt = TestIdt+IDT_LENGTH

;; <TestGdt>.
;; Also: GDT_PTR (PCAT86)
GDT_SELECTOR = $08

;; The BIOS's variables.
;; Also: RSDA_PTR (PCAT86)
DATA_SELECTOR = $18

;; The monochrome adapter's memory.
;; Also: C_BWCRT_PTR (PCAT86)
MONOCHROME_SELECTOR = $20

;; The color adapter's memory.
;; Also: C_CCRT_PTR (PCAT86)
COLOR_SELECTOR = $28

;; The Enhanced Graphics Adapter's memory, 64K from $A0000.
;; Also: E_CCRT_PTR (PCAT86)
ENHANCED_SELECTOR = $30

;; The next 64K.
;; Also: E_CCRT_PTR2 (PCAT86)
ENHANCED_SELECTOR_2 = $38

;; The BIOS.
;; Also: SYS_ROM_CS (PCAT86)
ROM_SELECTOR = $40

;; A segment that the tests move about, for ES.
;; Also: ES_TEMP (PCAT86)
ES_SELECTOR = $48

;; The stack.
;; Also: SS_TEMP (PCAT86)
SS_SELECTOR = $58

;; A segment that the tests move about, for DS.
;; Also: DS_TEMP (PCAT86)
DS_SELECTOR = $60

;; The state of the tests' task.
;; Also: POST_TR (PCAT86)
TASK_SELECTOR = $68

;; The table of the task's own descriptors.
;; Also: POST_LDTR (PCAT86)
LOCAL_TABLE_SELECTOR = $78

; The descriptors that a program gives to <MoveBlock>, as their selectors.

;; The table itself.
;; Also: CGDT_LOC (PCAT86)
MOVE_GDT = $08

;; Where the block comes from.
;; Also: SOURCE (PCAT86)
MOVE_SOURCE = $10

;; Where it goes.
;; Also: TARGET (PCAT86)
MOVE_TARGET = $18

;; The BIOS.
;; Also: BIOS_CS (PCAT86)
MOVE_CODE = $20

;; The stack.
;; Also: TEMP_SS (PCAT86)
MOVE_STACK = $28

; The descriptors that a program gives to <EnterProtectedMode>, as their selectors.

;; The table itself.
;; Also: GDTPTR (PCAT86)
ENTER_GDT = $08

;; The table of the interrupts' gates.
;; Also: IDTPTR (PCAT86)
ENTER_IDT = $10

;; The program's data.
;; Also: USER_DS (PCAT86)
ENTER_DS = $18

;; More of the program's data.
;; Also: USER_ES (PCAT86)
ENTER_ES = $20

;; The program's stack.
;; Also: USER_SS (PCAT86)
ENTER_SS = $28

;; The program.
;; Also: USER_CS (PCAT86)
ENTER_CS = $30

;; The BIOS.
;; Also: BIO_CS (PCAT86)
ENTER_BIOS = $38

; What <ModelByte> and <SystemDescription> say.

;; An IBM PC AT.
AT_MODEL = $FC

; Characters.

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

;; Goes to the next line.
;; Also: LF (PCAT86)
LINE_FEED = 10

;; Goes to the line's start.
;; Also: CR (PCAT86)
CARRIAGE_RETURN = 13

; The scan codes of the keys that the BIOS treats by themselves. A key that goes up sends its code with bit 7 set.

;; Ctrl.
;; Also: CTL_KEY (PCAT86)
CTRL_KEY = 29

;; The left Shift.
;; Also: LEFT_KEY (PCAT86)
LEFT_SHIFT_KEY = 42

;; The right Shift.
;; Also: RIGHT_KEY (PCAT86)
RIGHT_SHIFT_KEY = 54

;; Alt.
ALT_KEY = 56

;; Caps Lock.
;; Also: CAPS_KEY (PCAT86)
CAPS_LOCK_KEY = 58

;; Num Lock, and Pause with Ctrl.
;; Also: NUM_KEY (PCAT86)
NUM_LOCK_KEY = 69

;; Scroll Lock, and Break with Ctrl.
;; Also: SCROLL_KEY (PCAT86)
SCROLL_LOCK_KEY = 70

;; Ins, and 0 on the keypad.
;; Also: INS_KEY (PCAT86)
INSERT_KEY = 82

;; Del, and the period on the keypad.
;; Also: DEL_KEY (PCAT86)
DELETE_KEY = 83

;; System Request, which PrtSc is with Alt on an enhanced keyboard.
;; Also: SYS_KEY (PCAT86)
SYSTEM_KEY = 84

;; F11.
;; Also: F11_M (PCAT86)
F11_KEY = 87

;; F12.
;; Also: F12_M (PCAT86)
F12_KEY = 88
