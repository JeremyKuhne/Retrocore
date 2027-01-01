; rom: $F0000-$FFFFF sha256=e7efd254f9835dd43db42bb58743d3b40664e8adf3661189d907fceb8fadc6ff
; gap: $F6000-$FDFFF
; data: $F0000-$F004F
; data: $F0103-$F0118
; data: $F03EC-$F03F7
; data: $F057A-$F0581
; data: $F1668-$F1674
; data: $F197F-$F1980
; data: $F1DF5-$F1EC2
; data: $F20F1-$F2150
; data: $F21A6-$F21D7
; data: $F2E6C-$F2E95
; data: $F3309-$F3311
; data: $F3366-$F336D
; data: $F374B-$F376E
; data: $F3BC8-$F3BEF
; data: $F4351-$F4358
; data: $F475B-$F4860
; data: $F493E-$F494D
; data: $F4BE8-$FE05A
; data: $FE05E-$FE2C2
; data: $FE2C6-$FE6F1
; data: $FE6F5-$FE738
; data: $FE73C-$FE82D
; data: $FE831-$FE986
; data: $FE98A-$FEC58
; data: $FEC5C-$FEF56
; data: $FEF5A-$FEFD1
; data: $FEFD5-$FF064
; data: $FF068-$FF840
; data: $FF844-$FF84C
; data: $FF850-$FF858
; data: $FF85C-$FFE6D
; data: $FFE71-$FFEA4
; data: $FFEA8-$FFF52
; data: $FFF57-$FFF59
; data: $FFF69-$FFFEF
; data: $FFFF5-$FFFFF
; port: BoardControl
; port: Checkpoint
; port: CmosAddress
; port: CmosData
; port: ColorMode
; port: ColorStatus
; port: DiskCommand
; port: DiskControl
; port: DiskCylinder
; port: DiskData
; port: DiskErrors
; port: DiskHead
; port: DiskSectorCount
; port: DisketteControl
; port: DisketteRate
; port: DisketteState
; port: DmaAddress0
; port: DmaAddress2
; port: DmaAddress4
; port: DmaByteOrder
; port: DmaCommand
; port: DmaCount2
; port: DmaMask
; port: DmaMode
; port: DmaPage0
; port: DmaPage1
; port: DmaPage2
; port: DmaPage3
; port: DmaReset
; port: GamePort
; port: InterruptControl
; port: InterruptMask
; port: KeyboardController
; port: KeyboardData
; port: MathClear
; port: MathReset
; port: MonochromeMode
; port: MonochromeStatus
; port: RefreshPage
; port: SecondDmaCommand
; port: SecondDmaMask
; port: SecondDmaMode
; port: SecondDmaReset
; port: SecondInterruptControl
; port: SecondInterruptMask
; port: SpareBank
; port: SpareOffset
; port: SpareOffsetHigh
; port: SpareStatus
; port: Timer0
; port: Timer1
; port: Timer2
; port: TimerControl
; number: ClockAlarmHours
; number: ClockAlarmMinutes
; number: ClockAlarmSeconds
; number: ClockDay
; number: ClockHours
; number: ClockMinutes
; number: ClockMonth
; number: ClockSeconds
; number: ClockStatusA
; number: ClockStatusB
; number: ClockStatusC
; number: ClockStatusD
; number: ClockYear
; number: CmosAddedMemory
; number: CmosAddedMemoryHigh
; number: CmosCentury
; number: CmosChecksum
; number: CmosChecksumLow
; number: CmosDiagnostics
; number: CmosDisk0Type
; number: CmosDisk1Type
; number: CmosDiskettes
; number: CmosDisks
; number: CmosEquipment
; number: CmosFoundMemory
; number: CmosFoundMemoryHigh
; number: CmosMemory
; number: CmosMemoryHigh
; number: CmosShutdown
;; The names of the PC AT's BIOS of November 15, 1985 for a clone of any speed, $F0000-$FFFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I80286

;; In <LastDataRate>, or <DriveKinds> in the 1984 version: one adapter has the diskettes and the fixed disks, and knows
;; the diskettes' data rates.
;; Also: DUAL (PCAT86)
COMBINED_ADAPTER = 1

;; In <DiskErrors>: no data mark after the sector's number.
;; Also: ERR_DAM (PCAT86)
DISK_NO_MARK = 1

;; The drive has 80 tracks.
;; Also: TRK_CAPA (PCAT86)
DRIVE_80_TRACKS = 1

;; There is no such function.
;; Also: BAD_CMD (PCAT86)
ERROR_COMMAND = 1

;; In <FactoryErrors>: the memory, error 201 or 202 or 203.
;; Also: MEM_FAIL (PCAT86)
FAULT_MEMORY = 1

;; In <KeyboardController>: there is a byte to read from <KeyboardData>.
;; Also: OUT_BUF_FULL (PCAT86)
OUTPUT_FULL = 1

;; In <KeyboardController>: the controller hasn't taken the last byte.
;; Also: INPT_BUF_FULL (PCAT86)
INPUT_FULL = 2

;; In <ShiftKeysDown>: the System Request key is down.
;; Also: SYS_SHIFT (PCAT86)
SYSTEM_KEY_DOWN = 4

;; Another diskette may have been put in.
;; Also: MEDIA_CHANGE (PCAT86)
ERROR_CHANGED = 6

;; Sounds the speaker.
BELL = 7

;; Function 8 was asked for the measures of a disk that is neither $80 nor $81.
;; Also: INIT_FAIL (PCAT86)
ERROR_PARAMETERS = 7

;; In <KeyboardLights>: the lights, for Scroll Lock in bit 0, Num Lock in 1 and Caps Lock in 2.
;; Also: KB_LEDS (PCAT86)
LIGHTS = 7

;; Goes back a column.
BACKSPACE = 8

;; The table itself.
;; Also: GDTPTR (PCAT86)
ENTER_GDT = 8

;; <TestGdt>.
;; Also: GDT_PTR (PCAT86)
GDT_SELECTOR = 8

;; The table itself.
;; Also: CGDT_LOC (PCAT86)
MOVE_GDT = 8

;; In <ShiftKeysDown>: Ctrl and Num Lock have stopped the machine until another key.
;; Also: HOLD_STATE (PCAT86)
PAUSED = 8

;; The data would cross a boundary of 64K, which the DMA controller can't.
;; Also: DMA_BOUNDARY (PCAT86)
ERROR_64K = 9

;; Goes to the next line.
;; Also: LF (PCAT86)
LINE_FEED = 10

;; Where the search for track 0 begins, a track at a time.
;; Also: QUIET_SEEK (PCAT86)
SLOW_TRACK = 10

;; In <LastDataRate>: the last rate to try, four bits down from bits 6 and 7. When that has failed too, the operation
;; gives up.
;; Also: STRT_MSK (PCAT86)
LAST_RATE_BITS = 12

;; In <BoardControl>: neither parity check, which also clears what they found.
;; Also: RAM_PAR_OFF (PCAT86)
PARITY_CHECKS_OFF = 12

;; Goes to the line's start.
;; Also: CR (PCAT86)
CARRIAGE_RETURN = 13

;; In <KeyboardLights>: the keyboard has taken a byte.
;; Also: KB_FA (PCAT86)
ACKNOWLEDGED = 16

;; In <KeyboardType>, in the version of November 15, 1985: the keyboard has 101 or 102 keys. In June's that is bit 0.
;; Also: KBX (PCAT86)
ENHANCED_KEYBOARD = 16

;; Where the block comes from.
;; Also: SOURCE (PCAT86)
MOVE_SOURCE = 16

;; The fixed disk's data was wrong, and has been put right.
;; Also: DATA_CORRECTED (PCAT86)
ERROR_CORRECTED = 17

;; The BIOS's variables.
;; Also: RSDA_PTR (PCAT86)
DATA_SELECTOR = 24

;; Where it goes.
;; Also: TARGET (PCAT86)
MOVE_TARGET = 24

;; A command: read.
;; Also: READ_CMD (PCAT86)
DISK_READ = 32

;; A track that a drive with 40 doesn't have, so its head comes to the stop before.
;; Also: TRK_SLAP (PCAT86)
STOP_TRACK = 48

;; The BIOS.
;; Also: BIO_CS (PCAT86)
ENTER_BIOS = 56

;; The segment of the BIOS's variables.
;; Also: DATA (PCAT86)
BIOS_DATA = 64

;; 300,000 bits a second, for 360K diskettes in a 1.2 MB drive, which turns faster.
;; Also: RATE_300 (PCAT86)
RATE_300K = 64

;; The BIOS.
;; Also: SYS_ROM_CS (PCAT86)
ROM_SELECTOR = 64

;; For <DmaMode>: channel 2 writes the diskette's bytes to memory.
DMA_DISKETTE_READ = 70

;; A segment that the tests move about, for ES.
;; Also: ES_TEMP (PCAT86)
ES_SELECTOR = 72

;; The state of the tests' task.
;; Also: POST_TR (PCAT86)
TASK_SELECTOR = 104

;; The table of the task's own descriptors.
;; Also: POST_LDTR (PCAT86)
LOCAL_TABLE_SELECTOR = 120

;; In <CmosMemoryInfo>: there are 640K of memory from address 0, and not 512K.
;; Also: M640K (PCAT86)
CMOS_640K = 128

;; In <CmosDiagnostics>: the battery failed.
;; Also: BAD_BAT (PCAT86)
CMOS_POWER_LOST = 128

;; In <DrivesAtHome>: the diskette controller has interrupted.
;; Also: INT_FLAG (PCAT86)
DISKETTE_INTERRUPT = 128

;; In the status: the controller works.
;; Also: ST_BUSY (PCAT86)
DISK_BUSY = 128

;; The adapter or the drive didn't answer.
;; Also: TIME_OUT (PCAT86)
ERROR_TIME_OUT = 128

;; In <ShiftState>: Ins has turned inserting on.
;; Also: INS_STATE (PCAT86)
INSERT_ON = 128

;; In <BoardJumpers>: the lock lets the keyboard work.
;; Also: KEY_BD_INHIB (PCAT86)
KEYBOARD_UNLOCKED = 128

;; In <CmosAddress>: holds off the interrupt that can't be masked, which the parity checks raise.
;; Also: NMI (PCAT86)
NMI_OFF = 128

;; 250,000 bits a second, for a 360K drive, and in version 3 for 720K diskettes.
;; Also: RATE_250 (PCAT86)
RATE_250K = 128

;; In <KeyboardType>: the two bytes that say what the keyboard is are to come.
;; Also: RD_ID (PCAT86)
READING_IDENTITY = 128

;; In <KeyboardLights>: the keyboard didn't take a byte.
;; Also: KB_ERR (PCAT86)
SEND_FAILED = 128

;; In <MotorsOn>: the operation writes, so the motor has to be at speed first.
WRITING = 128

;; A segment of data that may be written, for the system.
;; Also: CPL0_DATA_ACCESS (PCAT86)
DATA_ACCESS = 147

;; The keyboard's test found nothing wrong.
;; Also: KB_OK (PCAT86)
KEYBOARD_WELL = 170

;; The data rate: 0, <RATE_300K> or <RATE_250K>.
;; Also: RATE_MSK (PCAT86), SEND_MSK (PCAT86)
RATE_BITS = 192

;; Read the controller's inputs, the bits of <BoardJumpers>.
;; Also: READ_8042_INPUT (PCAT86)
READ_INPUTS = 192

;; The next byte is the controller's outputs: <A20_ON> or <A20_OFF>.
WRITE_OUTPUTS = 209

;; For <WRITE_OUTPUTS>: address line 20 is held at 0, so that addresses go round at the first megabyte as an 8088's do.
;; Also: DISABLE_BIT20 (PCAT86)
A20_OFF = 221

;; For <WRITE_OUTPUTS>: address line 20 works.
;; Also: ENABLE_BIT20 (PCAT86)
A20_ON = 223

;; Comes before the code of a key that the first PC's keyboard doesn't have.
;; Also: MC_E0 (PCAT86)
MARK_E0 = 224

;; Read the keyboard's clock in bit 0 and its data in bit 1.
;; Also: KYBD_CLK_DATA (PCAT86)
READ_TEST_INPUTS = 224

;; Comes before the codes of the Pause key.
;; Also: MC_E1 (PCAT86)
MARK_E1 = 225

;; In <RestartFlag>: start again without testing the memory.
WARM_START = 4660

;; The segment that the ROMs are in.
;; Also: CODE (PCAT86)
BIOS_SEGMENT = 61440

;; In `DiskType`: the writing never changes.
NO_CHANGE = 65535

;; The address of the segment that the ROMs are in. A label less this is its offset there.
ROM_BASE = 983040

;; The seconds, in decimal digits as all of the time is.
;; Also: CMOS_SECONDS (PCAT86)
ClockSeconds = $00

;; In a descriptor of eight bytes: the segment's size, less 1.
;; Also: SEG_LIMIT (PCAT86)
DescriptorLimit = $00

;; Channel 0's address.
;; Also: DMA (PCAT86)
DmaAddress0 = $00

;; The first port of each of up to four serial adapters, a word each, or 0.
;; Also: RS232_BASE (PCAT86)
SerialPorts = $00

;; The alarm's seconds.
;; Also: CMOS_SEC_ALARM (PCAT86)
ClockAlarmSeconds = $01

;; The second one: the head's load time.
;; Also: MD_SPEC2 (PCAT86)
MediaSpecify2 = $01

;; The minutes.
;; Also: CMOS_MINUTES (PCAT86)
ClockMinutes = $02

;; In a descriptor: bits 0 to 15 of the segment's address.
;; Also: BASE_LO_WORD (PCAT86)
DescriptorBase = $02

;; The alarm's minutes.
;; Also: CMOS_MIN_ALARM (PCAT86)
ClockAlarmMinutes = $03

;; The hours.
;; Also: CMOS_HOURS (PCAT86)
ClockHours = $04

;; In a descriptor: bits 16 to 23 of the segment's address.
;; Also: BASE_HI_BYTE (PCAT86)
DescriptorBaseHigh = $04

;; Channel 2's address: the diskette.
DmaAddress2 = $04

;; The sectors of a track.
;; Also: MD_SEC_TRK (PCAT86)
MediaSectors = $04

;; The alarm's hours.
;; Also: CMOS_HR_ALARM (PCAT86)
ClockAlarmHours = $05

;; In a descriptor: what the segment is, as <DATA_ACCESS>.
;; Also: DATA_ACC_RIGHTS (PCAT86)
DescriptorAccess = $05

;; Channel 2's count, less 1.
DmaCount2 = $05

;; The gap between two sectors, for reading and writing.
;; Also: MD_GAP (PCAT86)
MediaGap = $05

;; In a descriptor: 0.
;; Also: DATA_RESERVED (PCAT86)
DescriptorReserved = $06

;; The day of the month.
;; Also: CMOS_DAY_MONTH (PCAT86)
ClockDay = $07

;; The month.
;; Also: CMOS_MONTH (PCAT86)
ClockMonth = $08

;; The command register, and the status when it is read.
;; Also: DMA08 (PCAT86)
DmaCommand = $08

;; The vector of the interrupt that can't be masked, which the memory's parity check raises.
;; Also: NMI_PTR (PCAT86)
NmiVector = $08

;; The first port of each of up to four printers, a word each, or 0.
;; Also: PRINTER_BASE (PCAT86)
PrinterPorts = $08

;; The year's last two digits.
;; Also: CMOS_YEAR (PCAT86)
ClockYear = $09

;; Bit 7 is 1 while the time changes. Bits 4 to 6 are the clock's crystal, and 0 to 3 how often its periodic interrupt
;; comes.
;; Also: CMOS_REG_A (PCAT86), CLK_UP (PCAT84)
ClockStatusA = $0A

;; Turns a channel, in bits 0 and 1, on, or off with bit 2.
DmaMask = $0A

;; Bit 7 holds the clock; 6, 5 and 4 let the periodic interrupt, the alarm's and the update's come; 1, 24 hours; 0,
;; summer time.
;; Also: CMOS_REG_B (PCAT86), CMOS_ALARM (PCAT84)
ClockStatusB = $0B

;; A channel's mode, with the channel in bits 0 and 1.
DmaMode = $0B

;; The number of the last track.
;; Also: MD_MAX_TRK (PCAT86)
MediaLastTrack = $0B

;; Which interrupts came, in bits 4 to 7. Reading it clears them.
;; Also: CMOS_REG_C (PCAT86)
ClockStatusC = $0C

;; Any write makes the next byte of an address or count the low one.
DmaByteOrder = $0C

;; The data rate, as in <RATE_BITS>.
;; Also: MD_RATE (PCAT86)
MediaRate = $0C

;; Bit 7 is 1 while the battery is good.
;; Also: CMOS_REG_D (PCAT86), BATTERY_COND_STATUS (PCAT84)
ClockStatusD = $0D

;; Any write resets the controller.
DmaReset = $0D

;; What the startup found wrong: <CMOS_POWER_LOST> and those after it.
;; Also: CMOS_DIAG (PCAT86), DIAG_STATUS (PCAT84), CMOSDSB_ADDR (PCAT84)
CmosDiagnostics = $0E

;; Why the 80286 is reset: the entry of <AfterShutdown> to go on at.
;; Also: CMOS_SHUT_DOWN (PCAT86), SHUT_DOWN (PCAT84)
CmosShutdown = $0F

;; The diskette drives' types, the first drive's in bits 4 to 7: 0, none; 1, 360K; 2, 1.2 MB.
;; Also: CMOS_DISKETTE (PCAT86), CMOSDSK_BYTE (PCAT84), CMOS_BEGIN (PCAT84)
CmosDiskettes = $10

;; What the machine has, as interrupt $11 answers: bit 0, diskette drives; 1, an 80287; 4 and 5, the display; 6 and 7,
;; the number of diskette drives, less 1; 9 to 11, serial adapters; 14 and 15, printers.
;; Also: EQUIP_FLAG (PCAT86)
Equipment = $10

;; The switches and jumpers that the keyboard's controller read when the machine started: <KEYBOARD_UNLOCKED> and those
;; after it.
;; Also: MFG_TST (PCAT86)
BoardJumpers = $12

;; The fixed disks' types, the first one's in bits 4 to 7, or 15 for a type in <CmosDisk0Type> or <CmosDisk1Type>.
;; Also: CMOS_DISK (PCAT86), HD_FILE_TYPE (PCAT84)
CmosDisks = $12

;; The kilobytes of memory from address 0, up to 640.
;; Also: MEMORY_SIZE (PCAT86)
MemorySize = $13

;; What the settings say the machine has, as the low byte of <Equipment>.
;; Also: CMOS_EQUIP (PCAT86), C_EQUIP (PCAT84)
CmosEquipment = $14

;; The vector of the interrupt that prints the screen.
;; Also: INT5_PTR (PCAT86)
PrintScreenVector = $14

;; The kilobytes of memory from address 0 that the settings say, the low byte.
;; Also: CMOS_B_M_S_LO (PCAT86), M1_SIZE_LO (PCAT84)
CmosMemory = $15

;; What the tests found wrong, for the factory: the byte at the next address has a bit for each kind of fault, from
;; <FAULT_MEMORY>.
;; Also: MFG_ERR_FLAG (PCAT86)
FactoryErrors = $15

;; Its high byte.
;; Also: CMOS_B_M_S_HI (PCAT86), M1_SIZE_HI (PCAT84)
CmosMemoryHigh = $16

;; The kilobytes of memory above the first megabyte that the settings say, the low byte.
;; Also: CMOS_E_M_S_LO (PCAT86), M2_SIZE_LO (PCAT84)
CmosAddedMemory = $17

;; The shift keys that are down and the locks that are on: <INSERT_ON> and those after it.
;; Also: KB_FLAG (PCAT86)
ShiftState = $17

;; Its high byte.
;; Also: CMOS_E_M_S_HI (PCAT86), M2_SIZE_HI (PCAT84)
CmosAddedMemoryHigh = $18

;; The lock keys that are down now, <SYSTEM_KEY_DOWN> and <PAUSED>.
;; Also: KB_FLAG_1 (PCAT86)
ShiftKeysDown = $18

;; The first fixed disk's type, from 16.
;; Also: CMOS_DISK_1 (PCAT86)
CmosDisk0Type = $19

;; The character code typed so far with the Alt key and the keypad's digits.
;; Also: ALT_INPUT (PCAT86)
KeypadCode = $19

;; The second fixed disk's type, from 16.
;; Also: CMOS_DISK_2 (PCAT86)
CmosDisk1Type = $1A

;; Where the next key's code is taken from <KeyBuffer>. The buffer is empty when this is <KeyBufferTail>.
;; Also: BUFFER_HEAD (PCAT86)
KeyBufferHead = $1A

;; Where the next key's code goes into <KeyBuffer>.
;; Also: BUFFER_TAIL (PCAT86)
KeyBufferTail = $1C

;; The keys typed ahead, up to 15: a word each, the character and then the scan code.
;; Also: KB_BUFFER (PCAT86)
KeyBuffer = $1E

;; The first controller's commands.
;; Also: INTA00 (PCAT86)
InterruptControl = $20

;; The vector of the timer's interrupt, the first of the interrupt controller's eight.
;; Also: INT_PTR (PCAT86)
TimerVector = $20

;; A 1 for each of the first controller's eight interrupts that is held off: bit 0, the timer; 1, the keyboard; 2, the
;; second controller; 4, the first serial adapter; 6, the diskette.
;; Also: INTA01 (PCAT86)
InterruptMask = $21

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

;; Bits 0 and 1 are 1 for a drive whose head has been to track 0 since the last reset. Bit 7 is <DISKETTE_INTERRUPT>.
;; Also: SEEK_STATUS (PCAT86)
DrivesAtHome = $3E

;; Bits 0 and 1 are 1 for a drive whose motor is on. Bits 4 and 5 are the drive that is chosen. Bit 7 is <WRITING>.
;; Also: MOTOR_STATUS (PCAT86)
MotorsOn = $3F

;; The vector of the display's services, and the first of those of the BIOS.
;; Also: VIDEO_INT (PCAT86)
DisplayVector = $40

;; The timer's ticks until the motors go off.
;; Also: MOTOR_COUNT (PCAT86)
MotorCount = $40

;; The counter whose end is the timer's interrupt.
;; Also: TIMER (PCAT86), TIMER0 (PCAT84)
Timer0 = $40

;; How the last operation ended: 0, or one of the codes from <ERROR_TIME_OUT>.
;; Also: DSKETTE_STATUS (PCAT86), DISKETTE_STATUS (PCAT86)
DisketteStatus = $41

;; The counter that asks for each refresh of the memory.
Timer1 = $41

;; Up to seven bytes of status from the diskette controller. In the 1984 version the fixed disk's services keep their
;; commands here too.
;; Also: NEC_STATUS (PCAT86), HD_ERROR (PCAT84)
ControllerStatus = $42

;; The counter for the speaker.
Timer2 = $42

;; The counters' modes.
;; Also: TIM_CTL (PCAT84)
TimerControl = $43

;; The mode, 0 to 7.
;; Also: CRT_MODE (PCAT86)
DisplayMode = $49

;; The characters in a line, a word.
;; Also: CRT_COLS (PCAT86)
Columns = $4A

;; The vector of the services for diskettes and fixed disks.
;; Also: ORG_VECTOR (PCAT86)
DiskVector = $4C

;; The bytes of display memory that a page takes.
;; Also: CRT_LEN (PCAT86)
PageLength = $4C

;; The offset of the shown page in display memory.
;; Also: CRT_START (PCAT86)
PageStart = $4E

;; The cursor's place in each of eight pages, a word each: the column, then the row.
;; Also: CURSOR_POSN (PCAT86)
CursorPositions = $50

;; The vector of Cassette BASIC.
;; Also: BASIC_PTR (PCAT86)
BasicVector = $60

;; The cursor's last and first scan lines, in that order.
;; Also: CURSOR_MODE (PCAT86)
CursorShape = $60

;; A byte from the keyboard or its controller, and one to them.
;; Also: PORT_A (PCAT86), KBD_IN (PCAT84), KB_DATA (PCAT84)
KeyboardData = $60

;; Bit 0, counter 2 counts; 1, it drives the speaker; 2 and 3, no parity checks of the board's memory and of the
;; adapters'. When read, bit 4 turns with each refresh of the memory; 5 is counter 2's output; 6, a parity error on an
;; adapter; 7, one on the board.
;; Also: PORT_B (PCAT86), KB_CTL (PCAT84)
BoardControl = $61

;; The page that shows.
;; Also: ACTIVE_PAGE (PCAT86)
DisplayPage = $62

;; The port of the display adapter's 6845: $3D4, or $3B4 for the monochrome one.
;; Also: ADDR_6845 (PCAT86)
CrtcPort = $63

;; The keyboard controller's status: <OUTPUT_FULL> and those after it. A write is a command to it, as <READ_INPUTS>.
;; Also: STATUS_PORT (PCAT86)
KeyboardController = $64

;; What was last written to the adapter's mode register.
;; Also: CRT_MODE_SET (PCAT86)
ModeRegister = $65

;; What was last written to the color adapter's color register.
;; Also: CRT_PALETTE (PCAT86)
ColorRegister = $66

;; An address, offset and then segment, that the startup calls or goes to: a ROM's first instruction, or where to go on
;; after a shutdown. <MoveBlock> keeps its caller's stack here.
;; Also: IO_ROM_INIT (PCAT86)
FarPointer = $67

;; The segment of <FarPointer>.
;; Also: IO_ROM_SEG (PCAT86)
FarPointerSegment = $69

;; The interrupt that came and that nothing takes: its bit in the interrupt controller, or $FF when it was no
;; hardware's.
;; Also: INTR_FLAG (PCAT86)
StrayInterrupt = $6B

;; The timer's ticks since midnight, or since the machine started: 32 bits, of which this is the low word.
;; Also: TIMER_LOW (PCAT86)
Ticks = $6C

;; The high word of <Ticks>.
;; Also: TIMER_HIGH (PCAT86)
TicksHigh = $6E

;; The number of the clock's byte that <CmosData> is to read or write.
;; Also: CMOS_PORT (PCAT86), CADR_PRT (PCAT84)
CmosAddress = $70

;; 1 when 24 hours have gone by since the time was last read.
;; Also: TIMER_OFL (PCAT86)
MidnightPassed = $70

;; Bit 7 is 1 after Ctrl and Break.
;; Also: BIOS_BREAK (PCAT86)
BreakPressed = $71

;; The clock's byte.
;; Also: CMOS_DATA (PCAT86), CDATA_PRT (PCAT84)
CmosData = $71

;; <WARM_START> when Ctrl, Alt and Del restart the machine.
;; Also: RESET_FLAG (PCAT86)
RestartFlag = $72

;; How the last operation ended: 0, or one of the codes from <ERROR_TIME_OUT>.
;; Also: DISK_STATUS1 (PCAT86)
DiskStatus = $74

;; Where <ModeTables> is.
;; Also: PARM_PTR (PCAT86)
ModeTableVector = $74

;; The number of fixed disks.
;; Also: HF_NUM (PCAT86)
DiskCount = $75

;; The control byte of the last drive's table, with bits 6 and 7, which turn the retries off, kept once they are set.
;; Also: CONTROL_BYTE (PCAT86)
DiskControlByte = $76

;; Always 0. An offset for the fixed disk controller's ports in the IBM PC XT's BIOS.
;; Also: PORT_OFF (PCAT86)
DiskPortOffset = $77

;; Where the diskette drives' table is, like <DisketteParameters>.
;; Also: DISK_POINTER (PCAT86)
DisketteTableVector = $78

;; How long to wait for each of four printers, a byte each.
;; Also: PRINT_TIM_OUT (PCAT86)
PrinterTimeouts = $78

;; Where the shapes of characters 128 to 255 are, for the graphics modes.
;; Also: EXT_PTR (PCAT86)
FontVector = $7C

;; How long to wait for each of four serial adapters, a byte each.
;; Also: RS232_TIM_OUT (PCAT86)
SerialTimeouts = $7C

;; The number of the test that is going on, for a card with lights: a page register that no channel has. The services
;; for the extended memory keep their answer here.
;; Also: MFG_PORT (PCAT86)
Checkpoint = $80

;; The offset of the keyboard buffer's start.
;; Also: BUFFER_START (PCAT86)
KeyBufferStart = $80

;; Bits 16 to 23 of channel 2's addresses.
;; Also: DMA_PAGE (PCAT86)
DmaPage2 = $81

;; Bits 16 to 23 of channel 3's addresses.
DmaPage3 = $82

;; The offset of the keyboard buffer's end.
;; Also: BUFFER_END (PCAT86)
KeyBufferEnd = $82

;; Bits 16 to 23 of channel 1's addresses.
DmaPage1 = $83

;; The number of the screen's last row, 24.
;; Also: ROWS (PCAT86)
LastRow = $84

;; One that no channel has. The memory's test has bits 16 to 23 of its address here.
SpareBank = $84

;; Another one: bits 8 to 15 of the address of an error.
SpareOffsetHigh = $85

;; Another one: bits 0 to 7 of it.
SpareOffset = $86

;; Bits 16 to 23 of channel 0's addresses. The tests have here which parity errors count.
DmaPage0 = $87

;; Another one: <BoardControl> at the time of an error.
SpareStatus = $88

;; The diskette's data rate that was last written to <DisketteRate>, in bits 6 and 7. In the 1985 versions, bit 0 is
;; <COMBINED_ADAPTER>, and bits 2 and 3 are <LAST_RATE_BITS>.
;; Also: LASTRATE (PCAT86)
LastDataRate = $8B

;; The fixed disk controller's last status.
;; Also: HF_STATUS (PCAT86)
DiskState = $8C

;; The fixed disk controller's last error.
;; Also: HF_ERROR (PCAT86)
DiskError = $8D

;; $FF when the fixed disk's interrupt has come.
;; Also: HF_INT_FLAG (PCAT86)
DiskInterrupt = $8E

;; In the 1984 version, bit 0 is <COMBINED_ADAPTER>. In the later ones, what is known of the diskette drives themselves,
;; <DRIVE_80_TRACKS> and the two after it, the second drive's four bits up.
;; Also: HF_CNTRL (PCAT86)
DriveKinds = $8F

;; The high bits of the addresses of the memory's refresh, and the last page register.
;; Also: LAST_DMA_PAGE (PCAT86)
RefreshPage = $8F

;; What is known of each of the two diskette drives and its diskette, a byte each. In the version of 1984 the two bytes
;; that follow are how each drive's operation began.
;; Also: DSK_STATE (PCAT86)
DriveStates = $90

;; The track that each of the two diskette drives' heads is on, a byte each.
;; Also: DSK_TRK (PCAT86)
DriveTracks = $94

;; What the keyboard is, and which marks came before a key: <READING_IDENTITY> and those after it.
;; Also: KB_FLAG_3 (PCAT86)
KeyboardType = $96

;; The keyboard's lights as they are, in bits 0 to 2, and how the last command to it went: <ACKNOWLEDGED> and those
;; after it.
;; Also: KB_FLAG_2 (PCAT86)
KeyboardLights = $97

;; Where the byte is that a program wants set to $80 when its time is over: its offset.
;; Also: USER_FLAG (PCAT86)
WaitFlagOffset = $98

;; The segment of that byte.
;; Also: USER_FLAG_SEG (PCAT86)
WaitFlagSegment = $9A

;; The microseconds that are left, 32 bits, of which this is the low word.
;; Also: RTC_LOW (PCAT86)
WaitTime = $9C

;; The high word of <WaitTime>.
;; Also: RTC_HIGH (PCAT86)
WaitTimeHigh = $9E

;; The second controller's commands.
;; Also: INTB00 (PCAT86)
SecondInterruptControl = $A0

;; Bit 0 is 1 while a wait goes on, and bit 7 is 1 when one is over.
;; Also: RTC_WAIT_FLAG (PCAT86)
WaitState = $A0

;; A 1 for each of the second controller's eight interrupts that is held off: bit 0, the clock; 5, the 80287; 6, the
;; fixed disk.
;; Also: INTB01 (PCAT86)
SecondInterruptMask = $A1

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

;; A write lets the 80287 go on after an error.
;; Also: X287 (PCAT86)
MathClear = $F0

;; A write resets the 80287.
MathReset = $F1

;; The vector of the diskettes' own services, which the fixed disk's services call.
;; Also: DISK_VECTOR (PCAT86)
DisketteVector = $0100

;; 1 while the screen is being printed, and $FF after an error.
;; Also: STATUS_BYTE (PCAT86)
PrintScreenState = $0100

;; Where the first fixed disk's measures are, in <DiskTypes>.
;; Also: HF_TBL_VEC (PCAT86)
Disk0TableVector = $0104

;; Where the second fixed disk's measures are.
;; Also: HF1_TBL_VEC (PCAT86)
Disk1TableVector = $0118

;; The vector of the clock's interrupt, the first of the second interrupt controller's eight.
;; Also: SLAVE_INT_PTR (PCAT86), RTC_INT_VEC (PCAT84)
SecondInterruptsVector = $01C0

;; The vector of the fixed disk's interrupt.
;; Also: HDISK_INT (PCAT86)
DiskInterruptVector = $01D8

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

;; The game adapter: the sticks in bits 0 to 3, and the buttons in 4 to 7.
GamePort = $0201

;; The monochrome adapter's mode register.
MonochromeMode = $03B8

;; The monochrome adapter's status.
MonochromeStatus = $03BA

;; The color adapter's mode register.
ColorMode = $03D8

;; The color adapter's status: bit 0, the memory may be used without snow; 1, the light pen's trigger; 2, the light
;; pen's switch; 3, the vertical retrace.
ColorStatus = $03DA

;; The diskette adapter's register: bits 0 and 1, a drive; 2, no reset; 3, interrupts and DMA; 4 and 5, the drives'
;; motors.
DisketteControl = $03F2

;; The diskette controller's status: bit 4, busy; 6, the next byte comes from it; 7, it is ready to pass
;; a byte.
DisketteState = $03F4

;; Bit 1 holds off the fixed disk's interrupt; 2 resets the controller; 3 lets it use heads 8 to 15. When read, it is
;; the status again, and the interrupt stays.
;; Also: HF_REG_PORT (PCAT86)
DiskControl = $03F6

;; When written, the data rate: 0, 500,000 bits a second; 1, 300,000; 2, 250,000. When read, bit 7 is 1 after the
;; diskette was changed.
DisketteRate = $03F7

;; Where the program goes that a factory's machine sends in place of the keyboard, in segment 0.
;; Also: MFG_TEST_RTN (PCAT86)
FactoryProgram = $0500

;; Where the first sector of a diskette or a fixed disk goes, in segment 0.
;; Also: BOOT_LOCN (PCAT86)
BootSector = $7C00

;; The table of the interrupts' gates, 256 of them, in segment 0.
;; Also: SYS_IDT_LOC (PCAT86)
TestIdt = $D0A0

;; The table of the descriptors that the selectors below are of, in segment 0.
;; Also: GDT_LOC (PCAT86)
TestGdt = $D8A0

;; The part numbers and the copyright: for each of the two ROMs, as a program reads them, and then twice over, so that
;; each ROM has it in full.
Copyright = $F0000

;; Starts the machine: the 80286 comes here from <PowerOn>, and so does Ctrl, Alt and Del. There is no stack yet. A
;; fault that a test finds before the display and the speaker work halts the machine. Each test writes its number to
;; <Checkpoint> first, for a card with lights.
;;
;; This part tests the flags.
;; Also: START_1 (PCAT86)
TestProcessor = $F0050

.scope TestProcessor

;; Also: ERR02 (PCAT86)
Halt = $F0080

.endscope


;; Finds out why the 80286 was reset, as only a reset ends its protected mode. After the power came on, all the tests
;; follow. Otherwise the clock's memory has in <CmosShutdown> which place of <AfterShutdown> to go on at.
;; Also: C7A (PCAT86)
ResumeAfterReset = $F0083

;; Where to go on after a reset, by the number in <CmosShutdown>.
;;
;; - 0: an ordinary start.
;; - 1: the size of the memory is known.
;; - 2 and 3: the test of the memory ended, or failed.
;; - 4: start the system from a disk.
;; - 5: a program's own place, at <FarPointer>, with the keyboard's byte read and its interrupt ended.
;; - 6, 7 and 8: a test of the protected mode ended, failed, or failed in <SizeMemory>.
;; - 9: <MoveBlock> is done.
;; - 10: a program's own place, as for 5, with nothing done before.
;; Also: BRANCH (PCAT86)
AfterShutdown = $F0103

;; Shutdown 5: ends the keyboard's interrupt, and goes on where <FarPointer> says.
;; Also: SHUT5 (PCAT86)
ResumeProgramAfterInterrupt = $F0119

;; Shutdown 10: goes on where <FarPointer> says.
;; Also: SHUTA (PCAT86)
ResumeProgram = $F011F

;; Passes all ones through every register, and then all zeros. CS is left out.
;; Also: SHUT0 (PCAT86)
TestRegisters = $F0123

.scope TestRegisters

;; Also: C8 (PCAT86)
WriteRegisters = $F012D

;; Also: C9 (PCAT86)
CheckZeros = $F014A

;; Also: ERR01 (PCAT86)
Halt = $F014E

.endscope


;; Turns off what might disturb the tests, and adds up the bytes of the ROMs.
;; Also: C10A (PCAT86)
TestRom = $F014F

.scope TestRom

;; Also: C11 (PCAT86)
NextWord = $F0193

.endscope


;; Tests the timer's counter 1, which asks for the memory's refresh: that each bit of its count is 1 at some time, and 0
;; at some time.
TestTimer1 = $F01C0

.scope TestTimer1

;; Also: C12 (PCAT86)
WaitForOnes = $F01DD

;; Also: C13 (PCAT86)
AllOnes = $F01F3

;; Also: C14 (PCAT86)
WaitForZeros = $F01FF

.endscope


;; Tests the first DMA controller: writes $FFFF, 0, $5555 and $AAAA to the addresses and counts of its four channels,
;; and reads them back.
;; Also: C15 (PCAT86)
TestDma = $F0214

;; Tests the second DMA controller, as <TestDma> does the first. Its registers are two ports apart.
;; Also: C20 (PCAT86)
TestSecondDma = $F025B

;; Starts the refresh of the memory and the DMA controllers.
StartRefresh = $F029B

;; Tests the page registers, from <DmaPage2> to the one before <RefreshPage>, with 255 rounds of values, each 1 higher
;; than the last round's, and then <RefreshPage> with $CC, $33 and 0.
TestPageRegisters = $F02D0

.scope TestPageRegisters

;; Also: C26 (PCAT86)
Halt = $F0322

.endscope


;; Sees that the memory's refresh comes: its bit in <BoardControl> has to become 1, and then 0.
;; Also: C27 (PCAT86)
TestRefresh = $F0323

;; Has the keyboard's controller test itself, reads its inputs, and gives it its command byte. There is still no stack,
;; so SP is set to a word in the ROM that has the address to return to, before each jump to <SendToController> or
;; <WaitForController>.
TestKeyboardController = $F0339

.scope TestKeyboardController

;; Also: TST1 (PCAT86)
Empty = $F033F

;; Also: TST2 (PCAT86)
NoByte = $F034A

;; Also: ERR0 (PCAT86)
Halt = $F0351

;; Also: TST4 (PCAT86)
SelfTest = $F0352

;; Also: TST4_B (PCAT86)
TestSent = $F035D

;; Also: TST4_A (PCAT86)
WaitForResult = $F0363

;; Also: TST4_C (PCAT86)
HaveResult = $F0368

;; Also: TST4_D (PCAT86)
CommandSent = $F0389

;; Also: TST4_D1 (PCAT86)
WriteCommandByte = $F0390

.endscope


;; Sends a command to the keyboard's controller, and waits until it has taken it.
;; In: AL = the command
;; Out: zero = set when it was taken, CX = 0 if it wasn't, interrupt = clear
;; Also: C8042 (PCAT86)
SendToController = $F0396

;; Waits for a byte from the keyboard's controller.
;; Out: zero = clear when there is one, AL = <KeyboardController>, BL and CX = changed
;; Also: OBF_42 (PCAT86)
WaitForController = $F03A2

;; Tests the first 64K of memory. After a warm start it only clears them.
;; Also: E30A (PCAT86)
TestLowMemory = $F03B3

;; Where <TestMemoryBlock> returns to in <TestLowMemory>.
;; Also: C2 (PCAT86)
LowMemoryReturn = $F03EC

;; Where <SendToController> and <WaitForController> return to in <TestKeyboardController>: this and the words below.
;; Also: C8042A (PCAT86)
TestSentReturn = $F03EE

;; After the controller's test.
;; Also: OBF_42A (PCAT86)
HaveResultReturn = $F03F0

;; After the command to write the command byte.
;; Also: C8042B (PCAT86)
CommandSentReturn = $F03F2

;; After the command to read the inputs.
;; Also: C8042C (PCAT86)
InputsAskedReturn = $F03F4

;; After the inputs came.
;; Also: OBF_42B (PCAT86)
HaveInputsReturn = $F03F6

;; Shows that the first 64K of memory are bad, though there is no memory for a stack or for the display's services:
;; `000000 xxxx 201`, where the four digits are the bits that were wrong. Writes it for both of IBM's first displays. An
;; adapter with a ROM of its own gets nothing.
;; In: BX = the bits that were wrong
;; Also: C31 (PCAT86)
ShowLowMemoryError = $F03F8

.scope ShowLowMemoryError

;; Also: M1 (PCAT86)
LookForRom = $F0403

;; Also: Z_2 (PCAT86)
SetCrtc = $F0435

;; Also: M10 (PCAT86)
NextRegister = $F043A

;; Also: Z_3 (PCAT86)
ClearDisplays = $F045A

;; Also: Z_0 (PCAT86)
NextDisplay = $F0492

;; Also: Z (PCAT86)
NextZero = $F0499

;; Also: Z_1 (PCAT86)
ShowBits = $F04B0

;; Also: Z1 (PCAT86)
ShowDigit2 = $F04C4

;; Also: Z2 (PCAT86)
ShowDigit3 = $F04CD

;; Also: Z3 (PCAT86)
ShowDigit4 = $F04D8

.endscope


;; Shows a hexadecimal digit on both displays.
;; In: AL = the digit, 0 to 15, DS and ES = the displays' memory, DI = the place
;; Out: DI = the next place
;; Also: PR (PCAT86)
ShowErrorDigit = $F04DF

;; Shows ` 201` on both displays, the end of <ShowLowMemoryError>.
;; In: DS and ES = the displays' memory, DI = the place
;; Also: Z4 (PCAT86)
ShowLowMemoryNumber = $F04ED

;; Writes and reads the first word of memory for ever, for a technician's instruments. <Checkpoint> has $DD, then the
;; high byte of the wrong bits, and then the low one.
;; Also: C31_0 (PCAT86)
SignalLowMemoryError = $F050F

.scope SignalLowMemoryError

;; Also: C31_A (PCAT86)
Signal1 = $F0517

;; Also: C31_B (PCAT86)
Signal2 = $F0526

;; Also: C31_C (PCAT86)
Signal3 = $F052C

;; Also: C31_D (PCAT86)
Signal4 = $F0532

;; Also: C31_E (PCAT86)
Signal5 = $F0538

;; Also: C31_G (PCAT86)
Bits1 = $F0542

;; Also: C31_H (PCAT86)
Bits2 = $F054B

;; Also: C31_I (PCAT86)
Bits3 = $F0551

;; Also: C31_K (PCAT86)
LowBits1 = $F055E

;; Also: C31_L (PCAT86)
LowBits2 = $F0566

;; Also: C31_M (PCAT86)
LowBits3 = $F056C

;; Also: C31_N (PCAT86)
LowBits4 = $F0572

.endscope


;; Where <ShowErrorDigit> returns to in <ShowLowMemoryError>: this and the three words below.
;; Also: Z1_0 (PCAT86)
ShowDigit2Return = $F057A

;; After the second digit.
;; Also: Z2_0 (PCAT86)
ShowDigit3Return = $F057C

;; After the third.
;; Also: Z3_0 (PCAT86)
ShowDigit4Return = $F057E

;; After the fourth.
;; Also: Z4_0 (PCAT86)
ShowErrorReturn = $F0580

;; Clears the first 64K after a warm start, whose mark it keeps.
;; In: CX = $8000 words, AX = 0, ES:DI = 0, BX = the mark
;; Also: CLR_STG (PCAT86)
ClearLowMemory = $F0582

;; Sets up a stack, and counts loops against the memory's refresh, which the timer makes and not the 80286, to see that
;; the machine runs at the speed it was made for. It halts after a long beep and a short one when it is faster or
;; slower.
;; Also: C33 (PCAT86)
TestSpeed = $F058D

;; Tests that the 80286 isn't in protected mode, and that the registers for its tables of descriptors and of interrupts
;; keep what is written. Tests the two flags for the direction and the interrupts too.
TestProtectedRegisters = $F05D6

;; A fault of the 80286 that has no message.
;; Also: ERR_PROT (PCAT86)
HaltProtected = $F0612

;; Writes a pattern to the two registers, reads both back, and halts if they differ.
;; In: AX = the pattern, ES = the segment of <TestIdt>, DS = the same
;; Keeps: AX
;; Also: WRT_PAT (PCAT86)
CheckTablePointers = $F0615

;; Sets up both interrupt controllers, with all their interrupts held off, points 120 vectors at <UnexpectedInterrupt>,
;; and those from $10 to $1F at the services.
;; Also: C37A (PCAT86)
StartInterrupts = $F064F

;; Checks the clock's battery and the sum of the machine's settings, and keeps what is wrong in <CmosDiagnostics>.
CheckSettings = $F06B7

.scope CheckSettings

;; Also: CMOS1A (PCAT86)
BatteryDead = $F06D2

;; Also: CMOS1 (PCAT86)
BatteryGood = $F06E5

;; Also: CMOS1_A (PCAT86)
Clear = $F06F7

;; Also: CMOS1_B (PCAT86)
Write = $F06F9

;; Also: CMOS2 (PCAT86)
NextByte = $F0706

;; Also: CMOS3 (PCAT86)
BadSum = $F0729

;; Also: CMOS4 (PCAT86)
StartClock = $F0736

.endscope


;; Finds out how much memory there is, in blocks of 64K, and clears it. For the memory above the first megabyte this
;; takes the protected mode, so the 80286 is reset at the end, and goes on at <ChooseDisplay>.
SizeMemory = $F0747

.scope SizeMemory

;; Also: SHUT_8 (PCAT86)
FailProtected = $F0788

;; Also: SHUT8 (PCAT86)
HaltAfterFailure = $F0791

;; Also: VIR_OK (PCAT86)
InProtectedMode = $F0794

;; Also: NOT_DONE (PCAT86)
NextBlock = $F07B1

;; Also: NOT_FIN (PCAT86)
BlockGood = $F07BC

.endscope


;; Finds out whether there are 64K of memory at ES, and clears them. At the first block without any it keeps the size.
;; In: ES = the block, BX = the kilobytes below it, DS = <GDT_SELECTOR>
;; Out: zero = set when there is, DS = <DATA_SELECTOR> if not
;; Keeps: BX
;; Also: HOW_BIG (PCAT86)
CheckBlock = $F07D0

.scope CheckBlock

;; Also: HOW_BIG_2 (PCAT86)
Clear = $F0829

.endscope


;; Keeps the size of the memory from address 0, and whether it is more than 512K.
;; In: BX = the kilobytes
;; Out: DS = <DATA_SELECTOR>
;; Keeps: BX, FLAGS
;; Also: HOW_BIG_END (PCAT86)
KeepMemorySize = $F084B

;; Goes on from $100000 to $FDFFFF.
;; Also: DONE (PCAT86)
SizeAddedMemory = $F086E

.scope SizeAddedMemory

;; Also: NOT_DONE1 (PCAT86)
NextBlock = $F0882

;; Also: DONEA (PCAT86)
BlockGood = $F088D

.endscope


;; Finds out whether there are 64K of memory at ES, as <CheckBlock> does.
;; In: ES = the block, BX = the kilobytes below it, from the first megabyte, DS = <GDT_SELECTOR>
;; Out: zero = set when there is
;; Keeps: BX
;; Also: HOW_BIG1 (PCAT86)
CheckAddedBlock = $F08A1

.scope CheckAddedBlock

;; Also: HOW_BIG_2A (PCAT86)
Clear = $F08F3

.endscope


;; Keeps the size of the memory above the first megabyte.
;; In: BX = the kilobytes
;; Keeps: BX
;; Also: HOW_BIG_END1 (PCAT86)
KeepAddedMemorySize = $F0915

;; Tests that address lines 19 to 23 work: a word of 0 at each of their addresses has to leave the $FFFF at address 0.
;; Also: DONE1 (PCAT86)
TestAddressLines = $F0928

;; Writes a word at a segment, and reads address 0.
;; In: <ES_SELECTOR>'s descriptor = the segment, DX = the word, DI = 0, DS = <GDT_SELECTOR>
;; Also: SD0 (PCAT86)
CheckAddressLine = $F0965

.scope CheckAddressLine

;; Also: SD1 (PCAT86)
Good = $F097C

;; Also: SD2 (PCAT86)
Done = $F097D

.endscope


;; Shutdown 1, after <SizeMemory>. Finds out what display to use: the settings say it, and have to agree with the switch
;; on the board and with the adapters' ROMs. If they don't, an adapter's ROM counts, and
;; without one the switch.
;; Also: SHUT1 (PCAT86)
ChooseDisplay = $F098E

.scope ChooseDisplay

;; Also: M_OK (PCAT86)
SettingsGood = $F09B2

;; Also: M_OK_64 (PCAT86)
ReadEquipment = $F09D1

.endscope


;; Looks for a ROM of a display adapter, from $C0000 to $C7800.
;; Out: zero = set when there is one, CX = its segment, or $C800
;; Keeps: AX, DX, SI, DI, DS
;; Also: CHK_VIDEO (PCAT86)
FindDisplayRom = $F09EA

.scope FindDisplayRom

;; Also: CHK_VIDEO1 (PCAT86)
Look = $F09ED

;; Also: CHK_VIDEO2 (PCAT86)
Done = $F0A0C

;; Also: MOS_OK_1 (PCAT86)
HasDisplay = $F0A0D

;; Also: MOS_OK_2 (PCAT86)
SwitchForColor = $F0A25

;; Also: MOS_OK (PCAT86)
Agrees = $F0A2D

;; Also: BAD_MOS (PCAT86)
BadSettings = $F0A38

;; Also: BAD_MOS1 (PCAT86)
Guess = $F0A45

;; Also: NORMAL_CONFIG (PCAT86)
KeepEquipment = $F0A57

;; Also: NORM1 (PCAT86)
NoFactory = $F0A60

;; Also: TST6 (PCAT86)
WaitForByte = $F0A7E

.endscope


;; Sets up both of IBM's first displays, and tests the one to use: its memory, and that two status bits come and go.
;; Also: E6 (PCAT86)
TestDisplay = $F0A99

;; Looks for ROMs on display adapters, from $C0000 to $C7FFF, and lets each set itself up.
;; Also: E18_1 (PCAT86)
StartDisplayRoms = $F0B4D

;; The display failed: a long beep and two short ones. Tries the other of IBM's first displays then.
;; Also: E17 (PCAT86)
ReportDisplayError = $F0B79

.scope ReportDisplayError

;; Also: E19 (PCAT86)
TryOther = $F0B95

;; Also: TRY_COLOR (PCAT86)
TryColor = $F0BCF

.endscope


;; Loads a program that the factory's device sends in place of a keyboard, and runs it: two bytes with its length, the
;; low one first, and the program, to <FactoryProgram>.
;; Also: MFG_BOOT (PCAT86)
RunFactoryProgram = $F0C25

.scope RunFactoryProgram

;; Also: MFG_B1 (PCAT86)
NextVector = $F0C3B

;; Also: MFG_B2 (PCAT86)
NextSecond = $F0C48

;; Also: MFG_B3 (PCAT86)
NextByte = $F0C79

.endscope


;; Waits for a byte from the factory's device, up to CX times.
;; Out: AL = the byte, or what was there before, CX = changed
;; Also: MFG_B4 (PCAT86)
ReadFactoryByte = $F0C8B

;; Tests that both interrupt controllers' masks keep what is written, and that no interrupt comes while all are held
;; off.
;;
;; From here on, what a test finds wrong shows as a message with IBM's number for the error, and BP keeps which messages
;; there were.
;; Also: POST2 (PCAT86), C21 (PCAT86)
TestInterruptControllers = $F0C94

;; Tests that the board makes two writes of one of a word, with two of the page registers.
;; Also: D7 (PCAT86)
TestWordOutput = $F0CEA

;; Tests that nothing raises the interrupt that can't be masked, which here is let through for a moment.
;; Also: D7_A (PCAT86)
TestNmi = $F0D03

;; Tests that the timer's counter 2 keeps the count that is written, while its gate holds it.
;; Also: D7_C (PCAT86)
TestTimer2 = $F0D21

;; Tests that the timer's counter 0 interrupts, and neither too early nor too late.
;; Also: D7_D (PCAT86)
TestTimer0 = $F0D52

.scope TestTimer0

;; Also: D8_A (PCAT86)
WrongSpeed = $F0D77

.endscope


;; Tests all of the memory but the first 64K, in protected mode, and shows how far it is. A warm start leaves this out.
;;
;; The memory to test is what <SizeMemory> found, or what the settings say if that is more, so that memory that has
;; failed altogether is told of.
TestMemory = $F0DD7

.scope TestMemory

;; Also: E20B0 (PCAT86)
SettingsGood = $F0E45

;; Also: E20B1 (PCAT86)
AsMuchAsSettings = $F0E69

;; Also: SET_MEM1 (PCAT86)
TakeLarger = $F0E98

;; Also: SET_MEM (PCAT86)
AddIt = $F0E9E

;; Also: NO_640 (PCAT86)
KeepCounts = $F0EB3

.endscope


;; The first pass: tests each block of 64K, and leaves the kilobytes below it in its first word.
;; Also: E21 (PCAT86)
TestNextBlock = $F0F07

.scope TestNextBlock

;; Also: NEXT (PCAT86)
TestIt = $F0F3A

;; Also: N1 (PCAT86)
Good = $F0F5B

.endscope


;; The second pass: reads the word that each block got, which tells whether two blocks are one memory, and clears it.
;; Also: KB_LOOP3 (PCAT86)
TestAddresses = $F0F6F

.scope TestAddresses

;; Also: E21_A (PCAT86)
NextBlock = $F0F91

;; Also: NEXT_A2 (PCAT86)
GoAboveMegabyte = $F0FB0

;; Also: NEXT_A (PCAT86)
ReadIt = $F0FB6

;; Also: KB_LOOP_3 (PCAT86)
Done = $F0FF4

.endscope


;; Keeps what is wrong with the memory in page registers, takes the size to be what was good, and resets the 80286.
;; <Checkpoint> says which test it was.
;; In: AX = the bits that were wrong, or what the word was, SI = the offset, the stack = the pass's three words
;; Also: E21A (PCAT86)
KeepMemoryError = $F0FFB

;; Shutdown 3: shows where the memory is bad and the bits that were wrong, or for 203 the word, as `aaaaaa bbbb 20x`.
;; The message is error 203 when two blocks are one memory, 202 when a block's own address lines failed, and 201
;; otherwise. Messages about parity errors follow.
;; Also: SHUT3 (PCAT86)
ReportMemoryError = $F1050

.scope ReportMemoryError

;; Also: ERR2 (PCAT86)
Show = $F1093

;; Also: NMI_M1 (PCAT86)
CheckAdapter = $F10A7

.endscope


;; Shutdown 2, after <TestMemory>.
;; Also: SHUT2 (PCAT86), NMI_M2 (PCAT86)
EndMemoryTest = $F10B4

;; Shutdown 7: a test of the protected mode failed, error 104, or, if <Checkpoint> is $35, the memory of the first
;; megabyte showed again above it, error 109.
;; Also: SHUT7 (PCAT86)
ReportProtectedError = $F10B7

.scope ReportProtectedError

;; Also: SHUT7A (PCAT86)
Protected = $F10C3

;; Also: SHUT7B (PCAT86)
LowMemoryAgain = $F10D0

.endscope


;; Shutdown 6, after <TestProtectedMode>: clears the variables and page registers that the tests used.
;; Also: SHUT6 (PCAT86)
ClearCheckResults = $F10D8

.scope ClearCheckResults

;; Also: CLR_LOOP (PCAT86)
Clear = $F10E6

;; Also: F7_A (PCAT86)
NotFactory = $F10FA

.endscope


;; Tests the keyboard: the line of its clock, its own test, and that no key is stuck. The factory's machines have none.
;; Also: F7_B (PCAT86)
TestKeyboard = $F1104

.scope TestKeyboard

;; Also: LOOP1 (PCAT86)
WaitForFirst = $F111F

;; Also: G11 (PCAT86)
ResetIt = $F1147

.endscope


;; Sets the interrupts' vectors that the tests used to the services, and lets the keyboard work.
;; Also: F7 (PCAT86)
StartVectors = $F11AA

.scope StartVectors

;; Also: F7A1 (PCAT86)
NextSecond = $F11E4

;; Also: F7A2 (PCAT86)
ClearVector = $F120B

;; Also: F9_A (PCAT86)
WaitForReset = $F123B

.endscope


;; Tests the first diskette drive, if there is one: the controller's reset, and that the head goes to track 1 and to
;; track 34. The factory's machines don't.
;; Also: F9A (PCAT86)
TestDiskette = $F1240

;; Sets up the keyboard's buffer and the times to wait for printers and serial adapters, and lets the timer interrupt.
;; Also: F15 (PCAT86)
StartBuffers = $F12A6

;; Shows what was found wrong with the settings: errors 161 to 164. Sees whether the clock goes: an update of its time
;; has to begin and to end.
;; Also: B1_OK (PCAT86)
ReportSettings = $F12E2

.scope ReportSettings

;; Also: B1_ER (PCAT86)
ShowSettingsError = $F12F5

;; Also: C_OK (PCAT86)
TestClock = $F12FE

;; Also: D_OK (PCAT86)
WaitAgain = $F1300

;; Also: E_OK (PCAT86)
WaitForUpdate = $F1302

;; Also: F_OK (PCAT86)
ClockError = $F1311

;; Also: G_OK (PCAT86)
UpdateBegan = $F1326

;; Also: I_OK (PCAT86)
WaitForEnd = $F1329

;; Also: H_OK (PCAT86)
CheckMemorySize = $F1334

.endscope


;; Shows that the display failed, which <ReportDisplayError> knew: error 401 or 501.
;; Also: H_OK1A (PCAT86)
ReportDisplay = $F1343

.scope ReportDisplay

;; Also: H_OK1B (PCAT86)
Show = $F1357

.endscope


;; Looks for the adapter for diskettes and fixed disks. It has an identity at one port. The registers of a fixed disk's
;; controller keep $55 and $AA, too. Without such an adapter, or when it fails, there is error 601.
;; Also: J_OK (PCAT86)
TestDiskAdapter = $F135A

.scope TestDiskAdapter

;; Also: J_OK1 (PCAT86)
WaitWhileBusy = $F1375

;; Also: J_OK2 (PCAT86)
TestRegister = $F1386

;; Also: J_FAIL (PCAT86)
DiskAdapterError = $F139D

;; Also: J_OK3 (PCAT86)
Found = $F13AA

.endscope


;; Compares the second diskette drive with the settings, and sets up the fixed disks if the settings have any.
;; In: AH = $FF when there is a second diskette drive, or 0. Coming from <StartBuffers> or after error
;;     601, AH has neither
;; Also: F15C (PCAT86)
StartDisks = $F13C8

;; Looks for ROMs on adapters, from $C8000 to $DFFFF, and lets each set itself up.
;; Also: ROM_SCAN1 (PCAT86), ROM_SCAN (PCAT86)
StartRoms = $F13F3

.scope StartRoms

;; Also: ROM_SCAN2 (PCAT86)
NextRom = $F140B

;; Also: NEXT_ROM (PCAT86)
Skip = $F141F

;; Also: ARE_WE_DONE (PCAT86)
IsLast = $F1423

;; Also: KEY1 (PCAT86)
KeyboardLocked = $F1434

.endscope


;; Finds the printer adapters, which keep a byte that is written, and the serial adapters, whose 8250s have five bits
;; that are 0.
;; Also: KEY10 (PCAT86)
FindPorts = $F143F

;; Finds an 80287, by the words that it writes for its control and its status after a reset.
TestMath = $F1493

.scope TestMath

;; Also: NO_287 (PCAT86)
CompareSettings = $F14C3

;; Also: OK_287 (PCAT86)
AsSettings = $F14D4

.endscope


;; Beeps, and waits for F1 after an error.
;; In: DL = the short beeps, BP = which messages there were
;; Also: ERR_WAIT (PCAT86)
WaitForF1 = $F1532

.scope WaitForF1

;; Also: ERR_WKEY (PCAT86)
CheckLock = $F154A

;; Also: ERR_WAIT2 (PCAT86)
ShowResume = $F1556

;; Also: ERR_WAIT1 (PCAT86)
WaitForKey = $F1562

.endscope


;; Starts the tests again on the factory's machines. Otherwise it beeps once, clears the screen and what the tests used,
;; and starts the system.
;; Also: F15A_0 (PCAT86)
EndTests = $F156F

.scope EndTests

;; Also: F20_A (PCAT86)
ClearNext = $F159A

;; Also: END_287 (PCAT86)
LastRom = $F15BB

.endscope


;; Shutdown 4: starts the system from a disk.
;; Also: SHUT4 (PCAT86)
StartSystem = $F1617

;; Shows 15 spaces and a dash, before a message.
;; Also: PADING (PCAT86)
ShowDash = $F1629

.scope ShowDash

;; Also: PAD1 (PCAT86)
Next = $F162C

.endscope


;; Shows how many kilobytes have been tested, at the screen's top.
;; In: AX = the kilobytes
;; Keeps: AX
;; Also: PRT_OK (PCAT86)
ShowTested = $F1639

.scope ShowTested

;; Also: PRT_DIV (PCAT86)
NextDigit = $F1642

;; Also: PRT_DEC (PCAT86)
ShowDigit = $F164F

;; Also: PRT_LOOP (PCAT86)
ShowText = $F165C

.endscope


;; What follows the kilobytes.
;; Also: F3B (PCAT86)
KbOkText = $F1668

;; The ports that a printer can have: on the monochrome adapter, and on a printer adapter set to the first or the
;; second.
;; Also: F4 (PCAT86)
PossiblePrinters = $F166F

;; Tests the instructions that protected mode has, and the checks that it makes. An interrupt's gate is ready for each
;; of the 32 exceptions; those of the tests go to <TestException>, which has the number to expect in a page register,
;; and clears it when it comes.
;; Also: POST3 (PCAT86)
TestProtectedMode = $F1675

.scope TestProtectedMode

WaitForInterrupt = $F16C0

;; Also: LOOP2 (PCAT86)
WaitForProtection = $F16F3

;; Also: ERROR (PCAT86)
Fail = $F1730

;; Also: LOOPA (PCAT86)
WaitForBound = $F1766

;; Also: LOOPB (PCAT86)
WaitForSecond = $F1780

;; Also: LOOPC (PCAT86)
WaitForThird = $F17A4

;; Also: ERROR_EXIT1 (PCAT86)
Fail1 = $F17FD

;; Also: LOOPD (PCAT86)
WaitForWrite = $F1845

;; Also: ERROR_EXIT2 (PCAT86)
Fail2 = $F18AF

.endscope


;; All went well: go on at <ClearCheckResults>.
;; Also: NORMAL_EXIT (PCAT86)
PassProtectedTests = $F193C

;; Resets the 80286, which goes on where <CmosShutdown> says.
;; Also: ERROR_EXIT (PCAT86)
EndProtectedTests = $F1942

;; Reads a byte of the clock's memory, with the interrupt that can't be masked held off meanwhile.
;; In: AL = the byte's number, with <NMI_OFF> to hold the interrupt off afterwards too
;; Out: AL = the byte
;; Keeps: AH, FLAGS
;; Also: CMOS_READ (PCAT86)
ReadCmos = $F1945

;; Returns with the flags from the stack.
;; Also: CMOS_POPF (PCAT86)
ReturnWithFlags = $F195E

;; Writes a byte of the clock's memory, as <ReadCmos> reads one.
;; In: AL = the byte's number, with <NMI_OFF> as for <ReadCmos>, AH = the byte
;; Keeps: AX, FLAGS
;; Also: CMOS_WRITE (PCAT86)
WriteCmos = $F195F

;; Points DS at the BIOS's variables.
;; Out: DS = <BIOS_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, ES, FLAGS
;; Also: DDS (PCAT86)
SetDataSegment = $F1979

;; The segment of the BIOS's variables, for <SetDataSegment> to load without a register.
;; Also: DDSDATA (PCAT86)
DataSegment = $F197F

;; Shows a message of an error, and halts if the machine has no diskette drive, as only the factory's machines haven't.
;; In: SI = the message, in the BIOS's segment
;; Out: BP = bits 0 to 13 of the first message's offset, for <WaitForF1>, with bits 14 and 15 as they were, or in the
;;     version of 1984 the last message's offset
;; Also: E_MSG (PCAT86)
ShowError = $F1981

.scope ShowError

;; Also: E_MSG1 (PCAT86)
Show = $F198F

.endscope


;; Halts, with <FactoryErrors> at the port for the lights.
;; Also: MFG_HALT (PCAT86)
HaltFactoryTest = $F199F

;; Shows a message, up to its <LINE_FEED>.
;; In: SI = the message, in the BIOS's segment
;; Also: P_MSG (PCAT86)
PrintMessage = $F19A8

;; Beeps to tell of a fault, or that the startup's tests are over.
;; In: DH = the number of long beeps, DL = the number of short ones
;; Keeps: DS, FLAGS
;; Also: ERR_BEEP (PCAT86)
ErrorBeeps = $F19B6

.scope ErrorBeeps

;; Also: G1 (PCAT86)
LongBeep = $F19BC

.endscope


;; Sounds the speaker for a time.
;; In: BL = how many times 1/64 second, CX = what divides the timer's 1,193,182 Hz. In the version of 1984 BL counts
;;     rounds of 65,536 loops, and the tone is always the same
;; Out: BL = 0, CX = 0, AX = changed
;; Also: BEEP (PCAT86)
Beep = $F19F4

;; Waits for a time, measured by the memory's refresh.
;; In: CX = how many times 15.09 microseconds, or 0 for 65,536, which is a second
;; Out: CX = 0
;; Keeps: AX
;; Also: WAITF (PCAT86)
WaitForRefreshes = $F1A3A

.scope WaitForRefreshes

;; Also: WAITF1 (PCAT86)
Wait = $F1A3B

.endscope


;; Keeps that the settings aren't what the machine has, for error 162.
;; Out: BP = bit 14 set
;; Keeps: AX
;; Also: CONFIG_BAD (PCAT86)
MarkBadSettings = $F1A49

;; Shows a byte as two hexadecimal digits.
;; In: AL = the byte
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XPC_BYTE (PCAT86)
PrintByte = $F1A5D

;; Shows a hexadecimal digit.
;; In: AL = the digit, 0 to 15
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XLAT_PR (PCAT86)
PrintDigit = $F1A67

;; Shows a character on the page that shows, which is page 0 in the tests.
;; In: AL = the character
;; Out: AH = <DisplayMode>, BH = 0
;; Also: PRT_HEX (PCAT86)
PrintCharacter = $F1A6D

;; Shows a segment's address, as `xxxx0 `.
;; In: DX = the segment
;; Also: PRT_SEG (PCAT86)
PrintSegment = $F1A74

;; Shows a character in protected mode, where interrupt $10 doesn't work: writes it to the memory of all displays that
;; there may be, wherever the display's page starts.
;; In: AL = the character, DI = the place on the screen, from 0
;; Keeps: AX, BX, CX, DX, DI, ES
;; Also: PROT_PRT_HEX (PCAT86)
PrintProtected = $F1A89

.scope PrintProtected

;; Also: PROT_S (PCAT86)
WaitForRetrace = $F1AA8

.endscope


;; Adds up the bytes of a ROM of 64K.
;; In: DS = the ROM's segment, BX = where to start
;; Out: zero = set when the sum is 0, CX = 0, BX = after the ROM
;; Also: ROM_CHECKSUM (PCAT86)
ChecksumRom = $F1AB5

;; Adds up bytes, as <ChecksumRom> does.
;; In: DS:BX = the bytes, CX = their number
;; Out: zero = set when the sum is 0, CX = 0, BX = after them
;; Also: ROM_CHECKSUM_CNT (PCAT86)
ChecksumBytes = $F1AB7

.scope ChecksumBytes

;; Also: ROM_L (PCAT86)
Next = $F1AB9

.endscope


;; Checks the sum of an adapter's ROM, and calls its fourth byte, which is after its two marks and its length.
;; In: DS = the ROM's segment, DX = the same, BX = 0
;; Out: DX = the segment after the ROM
;; Also: ROM_CHECK (PCAT86)
StartRom = $F1AC1

.scope StartRom

;; Also: ROM_CHECK_1 (PCAT86)
Good = $F1ADF

;; Also: ROM_CHECK_END (PCAT86)
Done = $F1AF2

.endscope


;; Has the keyboard test itself, and reads what it answers.
;; Out: BL = the scan code, <KEYBOARD_WELL> from one that is well, but nothing of use if the keyboard didn't acknowledge
;;     the reset, CX = 0 if none came
;; Also: KBD_RESET (PCAT86)
ResetKeyboard = $F1AF3

.scope ResetKeyboard

Wait = $F1B0C

.endscope


;; The timer's interrupt in the factory's tests: turns a light on or off, which hangs on bit 6 of <Checkpoint>.
;; Also: BLINK_INT (PCAT86)
BlinkInterrupt = $F1B1E

;; Sets the timer's ticks since midnight by the clock, unless the clock doesn't go. A time that can't be is error 163.
;; Only version 3 leaves it when the settings say that the clock has no good time: version 2 tests them, and then loses
;; the flag.
;; Also: SET_TOD (PCAT86)
SetTimeOfDay = $F1B2C

.scope SetTimeOfDay

;; Also: UIP (PCAT86)
WaitForUpdate = $F1B49

;; Also: UIPOFF (PCAT86)
WaitForEnd = $F1B5C

;; Also: POD_DONE (PCAT86)
Done = $F1BB5

.endscope


;; Shows error 163, and keeps that the clock has no good time.
;; Also: TOD_ERROR (PCAT86)
ReportBadTime = $F1BB8

;; Turns two decimal digits into a number.
;; In: AL = the digits, one in each half
;; Out: AX = the number
;; Also: CVT_BINARY (PCAT86)
DecimalToBinary = $F1BCE

;; An interrupt that nothing takes: keeps which it was, and holds it off from now on if a device raised it. The tests
;; see by it that an interrupt came.
;; Keeps: AX, BX, DS
;; Also: D11 (PCAT86)
UnexpectedInterrupt = $F1BD8

.scope UnexpectedInterrupt

;; Also: HW_INT (PCAT86)
FromDevice = $F1BEC

;; Also: NOT_SEC (PCAT86)
FromFirst = $F1C0A

;; Also: IS_SEC (PCAT86)
EndFirst = $F1C17

;; Also: SET_INTR_FLAG (PCAT86)
KeepIt = $F1C1B

;; Also: DUMMY_RETURN_1 (PCAT86)
Return = $F1C26

.endscope


;; Interrupt $71, on the pin that was number 2 of the PC's only controller: ends the second controller's part, and goes
;; on as that interrupt, $0A.
;; Keeps: AX
;; Also: RE_DIRECT (PCAT86)
RedirectInterrupt = $F1C27

;; Interrupt $75, from the 80287: goes on as interrupt 2, which was the 8087's on a PC.
;; Keeps: AX
;; Also: INT_287 (PCAT86)
MathInterrupt = $F1C30

;; Resets the 80286 by the keyboard's controller. It starts at <PowerOn> again, and <ResumeAfterReset> sees why.
;; Also: PROC_SHUTDOWN (PCAT86)
ResetProcessor = $F1C3F

.scope ResetProcessor

;; Also: PROC_S (PCAT86)
Halt = $F1C43

.endscope


;; Interrupt 0 and the ones up to 31 are the 80286's own. Those that it doesn't make have a gate too. This is a division
;; by 0.
;; Also: EXC_00 (PCAT86)
Exception0 = $F1C46

;; Exception 1: a single step.
;; Also: EXC_01 (PCAT86)
Exception1 = $F1C4B

;; Exception 2: the one that can't be masked.
;; Also: EXC_02 (PCAT86)
Exception2 = $F1C50

;; Exception 3: a breakpoint.
;; Also: EXC_03 (PCAT86)
Exception3 = $F1C55

;; Exception 4: an overflow.
;; Also: EXC_04 (PCAT86)
Exception4 = $F1C5A

;; Exception 5: a BOUND outside its limits. The BOUND runs again after it, so this gives it the limits 0 and $7FFF.
;; Also: EXC_05 (PCAT86)
Exception5 = $F1C5F

;; Exception 6: no such instruction.
;; Also: EXC_06 (PCAT86)
Exception6 = $F1C76

;; Exception 7: no coprocessor.
;; Also: EXC_07 (PCAT86)
Exception7 = $F1C7A

;; Exception 8: two exceptions at once.
;; Also: EXC_08 (PCAT86)
Exception8 = $F1C7E

;; Exception 9: the coprocessor went past a segment's end.
;; Also: EXC_09 (PCAT86)
Exception9 = $F1C82

;; Exception 10: a bad task state.
;; Also: EXC_10 (PCAT86)
Exception10 = $F1C86

;; Exception 11: a segment that isn't there.
;; Also: EXC_11 (PCAT86)
Exception11 = $F1C8A

;; Exception 12: past the stack's end.
;; Also: EXC_12 (PCAT86)
Exception12 = $F1C8E

;; Exception 13: a wrong access.
;; Also: EXC_13 (PCAT86)
Exception13 = $F1C92

;; Interrupt 14, which the 80286 doesn't make.
;; Also: EXC_14 (PCAT86)
Exception14 = $F1C96

;; Interrupt 15, which the 80286 doesn't make.
;; Also: EXC_15 (PCAT86)
Exception15 = $F1C9A

;; Exception 16: an error of the coprocessor.
;; Also: EXC_16 (PCAT86)
Exception16 = $F1C9E

;; Interrupt 17, which the 80286 doesn't make.
;; Also: EXC_17 (PCAT86)
Exception17 = $F1CA2

;; Interrupt 18, which the 80286 doesn't make.
;; Also: EXC_18 (PCAT86)
Exception18 = $F1CA6

;; Interrupt 19, which the 80286 doesn't make. In the 1984 version its number is one too low, and so are the numbers up
;; to interrupt 38's.
;; Also: EXC_19 (PCAT86)
Exception19 = $F1CAA

;; Interrupt 20, which the 80286 doesn't make.
;; Also: EXC_20 (PCAT86)
Exception20 = $F1CAE

;; Interrupt 21, which the 80286 doesn't make.
;; Also: EXC_21 (PCAT86)
Exception21 = $F1CB2

;; Interrupt 22, which the 80286 doesn't make.
;; Also: EXC_22 (PCAT86)
Exception22 = $F1CB6

;; Interrupt 23, which the 80286 doesn't make.
;; Also: EXC_23 (PCAT86)
Exception23 = $F1CBA

;; Interrupt 24, which the 80286 doesn't make.
;; Also: EXC_24 (PCAT86)
Exception24 = $F1CBE

;; Interrupt 25, which the 80286 doesn't make.
;; Also: EXC_25 (PCAT86)
Exception25 = $F1CC2

;; Interrupt 26, which the 80286 doesn't make.
;; Also: EXC_26 (PCAT86)
Exception26 = $F1CC6

;; Interrupt 27, which the 80286 doesn't make.
;; Also: EXC_27 (PCAT86)
Exception27 = $F1CCA

;; Interrupt 28, which the 80286 doesn't make.
;; Also: EXC_28 (PCAT86)
Exception28 = $F1CCE

;; Interrupt 29, which the 80286 doesn't make.
;; Also: EXC_29 (PCAT86)
Exception29 = $F1CD2

;; Interrupt 30, which the 80286 doesn't make.
;; Also: EXC_30 (PCAT86)
Exception30 = $F1CD6

;; Interrupt 31, which the 80286 doesn't make.
;; Also: EXC_31 (PCAT86)
Exception31 = $F1CDA

;; Interrupt 32, for the tests' own use.
;; Also: SYS_32 (PCAT86)
TestInterrupt32 = $F1CDE

;; Interrupt 33, for the tests' own use.
;; Also: SYS_33 (PCAT86)
TestInterrupt33 = $F1CE2

;; Interrupt 34, for the tests' own use.
;; Also: SYS_34 (PCAT86)
TestInterrupt34 = $F1CE6

;; Interrupt 35, for the tests' own use.
;; Also: SYS_35 (PCAT86)
TestInterrupt35 = $F1CEA

;; Interrupt 36, for the tests' own use.
;; Also: SYS_36 (PCAT86)
TestInterrupt36 = $F1CEE

;; Interrupt 37, for the tests' own use.
;; Also: SYS_37 (PCAT86)
TestInterrupt37 = $F1CF2

;; Interrupt 38, for the tests' own use.
;; Also: SYS_38 (PCAT86)
TestInterrupt38 = $F1CF6

;; Takes any of the interrupts above: if it is the one that is expected, clears the number to expect in the page
;; register $8B, and returns.
;; In: AL = the interrupt's number, from $90, the page register $8B = the one that is expected
;; Out: AX = $0100 if it was expected, ES = a good segment after one of the 80286's own
;; Also: TEST_EXC (PCAT86)
TestException = $F1CF8

.scope TestException

;; Also: TEST_EXC0 (PCAT86)
Compare = $F1D1A

;; Also: TEST_EXC1 (PCAT86)
NotExpected = $F1D22

;; Also: TEST_EXC2 (PCAT86)
Halt = $F1D29

;; Also: TEST_EXC3 (PCAT86)
Expected = $F1D30

.endscope


;; Builds the tables of interrupts and of descriptors for the tests, and goes into protected mode, at the caller in the
;; segment <ROM_SELECTOR>. SS and the other segments stay as they are, with the addresses that they had.
;; Out: DI = after the tables, ES = 0, DS = <BIOS_SEGMENT>, interrupt = clear
;; Keeps: BP
;; Also: SYSINIT1 (PCAT86)
EnterTestMode = $F1D38

;; Copies the tests' descriptors to memory.
;; In: DS = <BIOS_SEGMENT>, ES:DI = the place
;; Out: DI = after them
;; Also: GDT_BLD (PCAT86)
CopyDescriptors = $F1D86

;; Builds the table of the interrupts' gates: 32 for the 80286's own, seven for the tests, and all others to one that
;; does nothing.
;; Out: ES = 0, DI = after the table, DS = <BIOS_SEGMENT>
;; Also: SIDT_BLD (PCAT86)
BuildGates = $F1D8F

.scope BuildGates

;; Also: LOW_IDT (PCAT86)
NextException = $F1DA7

;; Also: HIGH_IDT (PCAT86)
NextFree = $F1DBA

.endscope


;; An interrupt that the tests don't expect does nothing.
;; Also: IRET_ADDR (PCAT86)
IgnoreInterrupt = $F1DF4

;; What <CopyDescriptors> copies to <TestGdt>: a descriptor for each selector, 8 bytes apart, from selector 0 on.
;; Also: GDT_DATA_START (PCAT86)
TestDescriptors = $F1DF5

;; The descriptor <TASK_SELECTOR>, and one of a segment at this offset of segment 0.
;; Also: TR_LOC (PCAT86)
TaskDescriptor = $F1E5D

;; The descriptor <LOCAL_TABLE_SELECTOR>, and one of a segment at this offset of segment 0.
;; Also: LDT_LOC (PCAT86)
LocalTableDescriptor = $F1E6D

;; Where the first 32 interrupts go.
;; Also: SYS_IDT_OFFSETS (PCAT86)
ExceptionOffsets = $F1E7D

;; The end of the descriptors.
;; Also: GDT_DATA_END (PCAT86)
TestDescriptorsEnd = $F1E7D

;; The gate of the interrupts that the tests don't use.
;; Also: FREE_INTS (PCAT86)
FreeGate = $F1EBD

;; Tests a block of memory: moves a bit through its first word, writes that word's bytes one at a time, fills the block
;; with four patterns, and at last with zeros. It looks for parity errors too, those that the page register <DmaPage0>
;; has bits for.
;; In: CX = the block's words, DS = its segment, ES = the same
;; Out: zero = set when it is good, AX = the bits that were wrong, or 0 after a parity error, SI = the place after the
;;     word, or 0 when the first word fails before the patterns (in the version of 1984 only in the test of its bytes),
;;     BX = the words
;; Also: STGTST_CNT (PCAT86)
TestMemoryBlock = $F1EC3

.scope TestMemoryBlock

;; Also: C1 (PCAT86)
NextBit = $F1ED9

Pattern0101 = $F1F46

;; Also: C10 (PCAT86)
AlternateWords = $F1F4C

FillPair = $F1F58

CheckPair = $F1F6A

.endscope


;; Tells of an adapter's ROM whose sum is wrong: its address in a message, or beeps if it is a display adapter's.
;; In: DS = the ROM's segment
;; Keeps: AX, DX, ES
;; Also: ROM_ERR (PCAT86)
RomError = $F1FC3

.scope RomError

;; Also: ROM_ERR_END (PCAT86)
Done = $F1FE3

;; Also: ROM_ERR_BEEP (PCAT86)
Beeps = $F1FE7

.endscope


;; Sends a byte to the keyboard, and waits for its answer.
;; In: AL = the byte
;; Out: AL = the answer, CX = 0 if none came
;; Also: XMIT_8042 (PCAT86)
SendToKeyboard = $F1FEF

.scope SendToKeyboard

;; Also: XMITLOOP (PCAT86)
WaitUntilFree = $F1FF3

;; Also: XMIT_1 (PCAT86)
WaitUntilTaken = $F2001

;; Also: XMIT_2 (PCAT86)
NoByte = $F200B

;; Also: XMIT_3 (PCAT86)
WaitForAnswer = $F2016

;; Also: XMIT_4 (PCAT86)
HaveAnswer = $F2026

;; Also: XMIT_5 (PCAT86)
Wait = $F2028

;; Also: XMIT_EXIT (PCAT86)
Done = $F202F

.endscope


;; Interrupt $19: starts the system. Reads the first sector of the first diskette drive, or of the first fixed disk, to
;; <BootSector>, and runs it. Without either it is Cassette BASIC that starts.
;; Also: BOOT_STRAP_1 (PCAT86)
BootServices = $F2030

.scope BootServices

;; Also: H4_A (PCAT86)
Run = $F208A

.endscope


;; Which media each type of drive takes: the type, as the settings have it, with bit 7 when it isn't the usual medium
;; of the drive, and where the medium's parameters are.
;; Also: DR_TYPE (PCAT86)
DriveMedia = $F20F1

;; The parameters of the 360K diskette in its own drive: the bytes that <DisketteTableVector> points at, the number of
;; the last track, and the data rate.
;; Also: MD_TBL1 (PCAT86)
Medium360K = $F2103

;; The parameters of the 360K diskette in a 1.2 MB drive.
;; Also: MD_TBL2 (PCAT86)
Medium360KIn1200K = $F2110

;; The parameters of the 1.2 MB diskette.
;; Also: MD_TBL3 (PCAT86)
Medium1200K = $F211D

;; The parameters of the 720K diskette.
;; Also: MD_TBL4 (PCAT86)
Medium720K = $F212A

;; The parameters of the 720K diskette in a 1.44 MB drive.
;; Also: MD_TBL5 (PCAT86)
Medium720KIn1440K = $F2137

;; The parameters of the 1.44 MB diskette.
;; Also: MD_TBL6 (PCAT86)
Medium1440K = $F2144

;; Interrupt $40, and $13 when there is no fixed disk: the diskettes' services.
;; In: AH = 0 to reset the adapter, 1 to read the last status, 2 to read sectors, 3 to write, 4 to verify, 5 to format a
;;     track, 8 to read a drive's parameters, $15 to read its kind, $16 to see whether the diskette was changed, $17 to
;;     set the kind of diskette to format; in the version of November 15, 1985 also $18 to set the medium to format, AL
;;     = the number of sectors, CH = the track, CL = the first sector, DH = the head, DL = the drive, 0 or 1, ES:BX =
;;     the memory
;; Out: AH = <DisketteStatus>, or the drive's kind for function $15, carry = set after an error, AL = the sectors that
;;     were moved
;; Keeps: SI, BP, DS
;;
;; BX, CX, DX, DI and ES stay too, unless <ReadDriveParameters> or <SetFormatMedium> gives something back in them.
;;
;; Inside, BP points at the caller's CX, BX, DX, DI and BP, in this order, DI is the drive, and SI has the number of
;; sectors in its low byte and the head in its high one.
;; Also: DISKETTE_IO_1 (PCAT86)
DisketteServices = $F2151

.scope DisketteServices

;; Also: OK_FUNC (PCAT86)
HaveFunction = $F2165

;; Also: OK_DRV (PCAT86)
HaveDrive = $F2176

.endscope


;; What <DisketteServices> calls, by AH.
;; Also: FNC_TAB (PCAT86)
DisketteFunctions = $F21A6

;; Function 0: resets the diskette adapter. Each drive's head goes to track 0 before its next use.
;; <DisketteServices> says what comes back.
;; Keeps: DI
;; Also: DISK_RESET (PCAT86)
ResetDiskettes = $F21D8

.scope ResetDiskettes

;; Also: NXT_DRV (PCAT86)
NextDrive = $F21FC

;; Also: RESBAC (PCAT86)
Done = $F221D

;; Also: DR_POP_ERR (PCAT86)
PopAndFail = $F2225

;; Also: DR_ERR (PCAT86)
Fail = $F2226

.endscope


;; Function 1: gives the status of the last operation.
;; Also: DISK_STATUS (PCAT86)
ReadDisketteStatus = $F222D

;; Function 2.
ReadSectors = $F2239

;; Function 3.
WriteSectors = $F2245

;; Function 4: reads sectors, and drops the data.
;; Also: DISK_VERF (PCAT86)
VerifySectors = $F2251

;; Function 5. The memory has four bytes for each sector of the track: its track, head, number, and size.
FormatTrack = $F225D

.scope FormatTrack

;; Also: FM_WR (PCAT86)
RateGood = $F2278

;; Also: FM_DON (PCAT86)
Done = $F22AE

.endscope


;; There is no such function.
;; Also: FNC_ERR (PCAT86)
RefuseFunction = $F22B9

;; Function 8.
;; Out: AX = 0, BL = the drive's type, or 0 when the settings don't have one, CH = the last track, CL = the sectors of a
;;     track, DH = the last head, DL = the number of drives, ES:DI = the parameters for <DisketteTableVector>; all but
;;     DL 0 when the drive isn't there
;;
;; A fixed disk's number is an error.
;; Also: DISK_PARMS (PCAT86)
ReadDriveParameters = $F22C3

.scope ReadDriveParameters

;; Also: STO_DL (PCAT86)
KeepCount = $F22DC

;; Also: CHK_EST (PCAT86)
TryState = $F2303

;; Also: USE_EST (PCAT86)
UseState = $F230C

;; Also: PARM144 (PCAT86)
Use1440K = $F2328

;; Also: STO_CX (PCAT86)
KeepSize = $F2335

;; Also: ES_DI (PCAT86)
KeepTable = $F2338

;; Also: DP_OUT (PCAT86)
Done = $F233F

;; Also: NON_DRV (PCAT86)
NoDrives = $F2346

;; Also: NON_DRV1 (PCAT86)
NotThere = $F234A

;; Also: NON_DRV2 (PCAT86)
GiveZeros = $F2359

;; Also: USE_EST2 (PCAT86)
HighRate = $F2368

.endscope


;; Function $15.
;; Out: AH = 0 when there is no such drive, 1 for one that doesn't know that its diskette was changed, 2 for one that
;;     does
;; Also: DISK_TYPE (PCAT86)
ReadDriveKind = $F237C

.scope ReadDriveKind

;; Also: DT_BACK (PCAT86)
Done = $F238F

;; Also: NO_DRV (PCAT86)
NoDrive = $F239A

.endscope


;; Function $16: sees whether the diskette was changed, which a drive with 40 tracks can't say, so that it always was.
;; Also: DISK_CHANGE (PCAT86)
ReadChanged = $F239E

.scope ReadChanged

;; Also: SETIT (PCAT86)
Changed = $F23B2

;; Also: FINIS (PCAT86)
Done = $F23B7

;; Also: DC_NON (PCAT86)
NoDrive = $F23C2

.endscope


;; Function $17: says what diskette is to be formatted, and in what drive.
;; In: AL = 1 for 360K in a 360K drive, 2 for 360K in a 1.2 MB drive, 3 for 1.2 MB, 4 for 720K
;; Also: FORMAT_SET (PCAT86)
SetFormatKind = $F23C9

.scope SetFormatKind

;; Also: NOT_320 (PCAT86)
TryMixed = $F23E2

;; Also: NOT_320_12 (PCAT86)
Try1200K = $F23F6

;; Also: NOT_12 (PCAT86)
Try720K = $F2400

;; Also: ASSUME (PCAT86)
At250K = $F2413

;; Also: OR_IT_IN (PCAT86)
KeepState = $F2415

;; Also: FS_ERR (PCAT86)
Refuse = $F2423

.endscope


;; Function $18: finds the medium for a drive by its size, for the format that follows.
;; In: CH = the last track, CL = the sectors of a track
;; Out: ES:DI = the parameters for <DisketteTableVector>, as they were when no medium fits
;; Also: SET_MEDIA (PCAT86)
SetFormatMedium = $F242A

.scope SetFormatMedium

;; Also: DR_SEARCH (PCAT86)
NextMedium = $F2441

;; Also: DR_FND (PCAT86)
HaveTable = $F244D

;; Also: NXT_MD (PCAT86)
TryNext = $F2464

;; Also: SM_ASSUME (PCAT86)
Begin360K = $F2471

;; Also: MD_FND (PCAT86)
Found = $F2479

;; Also: MD_SET (PCAT86)
HaveRate = $F2483

;; Also: SM_RTN (PCAT86)
Done = $F2496

.endscope


;; Finds the usual medium of a type of drive.
;; In: AL = the type
;; Out: BX = the medium's parameters, carry = set when there is no such type
;; Keeps: AX, CX
;; Also: DR_TYPE_CHECK (PCAT86)
FindMedium = $F249D

.scope FindMedium

;; Also: TYPE_CHK (PCAT86)
NextType = $F24A4

;; Also: DR_TYPE_VALID (PCAT86)
Found = $F24B5

;; Also: TYPE_RTN (PCAT86)
Done = $F24BA

.endscope


;; Gives the diskette controller the times for the head, from the table at <DisketteTableVector>.
;; Keeps: AX
;; Also: SEND_SPEC (PCAT86)
SendSpecify = $F24BD

.scope SendSpecify

;; Also: SPECBAC (PCAT86)
Done = $F24D8

.endscope


;; Gives the diskette controller the times for the head, from a medium's parameters.
;; In: CS:BX = the parameters
;; Keeps: AX
;; Also: SEND_SPEC_MD (PCAT86)
SendMediumSpecify = $F24DA

.scope SendMediumSpecify

;; Also: SPEC_ESBAC (PCAT86)
Done = $F24F2

.endscope


;; Changes a drive's byte in <DriveStates> from what programs see to what the services use, whose bits 0 to 2 are from
;; <DriveKinds>. Finds out what the drive is when nothing is known.
;; In: DI = the drive
;; Also: XLAT_NEW (PCAT86)
UnpackState = $F24F4

.scope UnpackState

;; Also: XN_OUT (PCAT86)
Done = $F2515

;; Also: DO_DET (PCAT86)
Detect = $F2516

.endscope


;; Changes a drive's byte in <DriveStates> back to what programs see, and keeps what the drive is in <DriveKinds>.
;; In: DI = the drive
;; Keeps: DI
;; Also: XLAT_OLD (PCAT86)
PackState = $F251A

.scope PackState

;; Also: SAVE_SET (PCAT86)
HaveKind = $F254B

;; Also: UNKNO (PCAT86)
Other = $F2565

;; Also: CHK_144 (PCAT86)
At500K = $F2569

;; Also: CHK_250 (PCAT86)
At250K = $F2576

;; Also: TST_DET (PCAT86)
IsKnown = $F2582

;; Also: AL_SET (PCAT86)
Keep = $F2589

;; Also: XO_OUT (PCAT86)
Done = $F2592

.endscope


;; Reads, writes or verifies sectors, and tries the diskette's data rates in turn until one works. <DisketteServices>
;; says what comes back.
;; In: AH = the controller's command, AL = the DMA controller's mode
;; Also: RD_WR_VF (PCAT86)
MoveSectors = $F2593

.scope MoveSectors

;; Also: DO_AGAIN (PCAT86)
TryAgain = $F259B

;; Also: RWV (PCAT86)
SameDiskette = $F25A5

;; Also: RWV_1 (PCAT86)
NotType1 = $F25C1

;; Also: RWV_2 (PCAT86)
HaveType = $F25CC

;; Also: RWV_DR_SEARCH (PCAT86)
NextMedium = $F25DB

;; Also: RWV_DR_FND (PCAT86)
HaveTable = $F25E7

;; Also: RWV_NXT_MD (PCAT86)
TryNext = $F25F2

;; Also: RWV_ASSUME (PCAT86)
Assume = $F25F8

;; Also: RWV_MD_FND (PCAT86)
Found = $F2608

;; Also: RWV_MD_FND1 (PCAT86)
HaveMedium = $F260B

;; Also: RWV_DBL (PCAT86)
RateGood = $F2616

;; Also: CHK_RET (PCAT86)
Ended = $F2637

;; Also: RWV_END (PCAT86)
Finish = $F2640

;; Also: RWV_BAC (PCAT86)
Done = $F2646

.endscope


;; Chooses the data rate to try first, and the one to end with, when the diskette isn't known.
;; In: DI = the drive
;; Also: SETUP_STATE (PCAT86)
ChooseFirstRate = $F264F

.scope ChooseFirstRate

;; Also: AX_SET (PCAT86)
Keep = $F266A

.endscope


;; Chooses the data rate for a format by the drive's type, unless the diskette is known already.
;; In: DI = the drive
;; Also: FMT_INIT (PCAT86)
ChooseFormatRate = $F2680

.scope ChooseFormatRate

;; Also: N_360 (PCAT86)
Try1200K = $F26A0

;; Also: F1_RATE (PCAT86)
At500K = $F26A4

;; Also: N_12 (PCAT86)
Try720K = $F26A9

;; Also: N_720 (PCAT86)
Try1440K = $F26BC

;; Also: ISNT_12 (PCAT86)
At250K = $F26C2

;; Also: SKP_STATE (PCAT86)
Keep = $F26C5

;; Also: F1_OUT (PCAT86)
Done = $F26C9

;; Also: CL_DRV (PCAT86)
BadType = $F26CA

.endscope


;; Sees whether the diskette was changed. If so nothing is known of it, and the drive is made to forget the change,
;; which takes a step of its head.
;; In: DI = the drive
;; Out: carry = set when it was changed, and <DisketteStatus> = <ERROR_CHANGED>, or <ERROR_TIME_OUT> when there is no
;;     diskette
;; Also: MED_CHANGE (PCAT86)
CheckChange = $F26CE

.scope CheckChange

;; Also: OK_4 (PCAT86)
NoDiskette = $F2700

;; Also: OK_2 (PCAT86)
Changed = $F2705

;; Also: MC_OUT (PCAT86)
Same = $F2707

.endscope


;; Sets the diskettes' data rate to the drive's.
;; In: DI = the drive
;; Keeps: DI
;; Also: SEND_RATE (PCAT86)
SendRate = $F2709

;; Sees whether the data rate is the drive's already.
;; In: DI = the drive
;; Out: zero = set when it is
;; Keeps: AX
;; Also: CHK_LASTRATE (PCAT86)
IsRateSet = $F2722

;; Sets up the DMA controller for the sectors.
;; In: AL = the mode, as <DMA_DISKETTE_READ>
;; Out: carry = set when the memory crosses an address of whole 64K, which a DMA channel can't, interrupt = set
;; Also: DMA_SETUP (PCAT86)
SetUpDma = $F2732

.scope SetUpDma

;; Also: NOT_VERF (PCAT86)
NotVerify = $F2741

;; Also: NO_BAD (PCAT86)
Done = $F2791

.endscope


;; Starts the motor, moves the head, and sends the first two bytes of a command.
;; In: AH = the command
;; Out: carry = set after an error
;; Also: NEC_INIT (PCAT86)
StartCommand = $F2792

.scope StartCommand

;; Also: ER_1 (PCAT86)
Done = $F27B6

.endscope


;; Sends the rest of a command to read or write: the track, head, sector, size, the track's last sector, the gap, and
;; the data's length for sectors of 128 bytes.
;; In: CS:BX = the medium's parameters, in the version of November 15, 1985
;; Out: carry = set after an error
;; Also: RWV_COM (PCAT86)
SendSectorCommand = $F27B7

.scope SendSectorCommand

;; Also: R15 (PCAT86)
SendGap = $F27E0

;; Also: ER_2 (PCAT86)
Done = $F27EC

.endscope


;; Waits for the end of a command, reads its results, and turns them into <DisketteStatus>.
;; Out: carry = set after an error
;; Also: NEC_TERM (PCAT86)
EndCommand = $F27ED

.scope EndCommand

;; Also: SET_END (PCAT86)
Done = $F2834

;; Also: SET_END_POP (PCAT86)
PopAndEnd = $F283C

.endscope


;; Keeps, after an operation without an error, that the diskette is known, and the drive by the rate that worked.
;; In: DI = the drive
;; Also: DSTATE (PCAT86)
KeepWhatWorked = $F283F

.scope KeepWhatWorked

;; Also: M_12 (PCAT86)
ManyRates = $F2871

;; Also: SETBAC (PCAT86)
Done = $F2876

.endscope


;; After an error with a diskette that isn't known, chooses the next data rate.
;; In: DI = the drive
;; Out: carry = set when there is one to try
;; Also: RETRY (PCAT86)
TryNextRate = $F2877

.scope TryNextRate

;; Also: NO_RETRY (PCAT86)
GiveUp = $F28B7

.endscope


;; Counts the sectors that were moved, by where the controller stopped.
;; Out: AL = the number, 0 after an error
;; Also: NUM_TRANS (PCAT86)
CountSectors = $F28B9

.scope CountSectors

;; Also: DIF_HD (PCAT86)
OneTrackMore = $F28DE

;; Also: SAME_TRK (PCAT86)
Subtract = $F28E0

;; Also: NT_OUT (PCAT86)
Done = $F28E5

.endscope


;; Sets how long the motor stays on, and gives the status.
;; Out: AH = <DisketteStatus>, AL = 0 after an error, carry = set after an error
;; Also: SETUP_END (PCAT86)
EndService = $F28E6

.scope EndService

;; Also: NUN_ERR (PCAT86)
NoError = $F28FB

.endscope


;; Finds out, when the diskette isn't known, whether it has 40 tracks in a drive of 80: reads the track's number in a
;; sector's mark, and compares it with where the head is.
;; In: DI = the drive
;; Out: carry = set after an error
;; Also: SETUP_DBL (PCAT86)
CheckTracks = $F2900

.scope CheckTracks

;; Also: CNT_OK (PCAT86)
NextSide = $F2927

;; Also: SD_ERR (PCAT86)
Fail = $F294D

;; Also: DO_CHK (PCAT86)
Found = $F294F

;; Also: NO_DBL (PCAT86)
Done = $F2962

.endscope


;; Reads the next sector's mark at the head: its track, head, number and size, to the end of <ControllerStatus>.
;; In: DI = the drive, and the head in bit 2
;; Out: carry = set after an error
;; Also: READ_ID (PCAT86)
ReadSectorMark = $F2964

.scope ReadSectorMark

;; Also: ER_3 (PCAT86)
Done = $F2978

.endscope


;; Reads a diskette drive's type from the settings.
;; In: DI = the drive
;; Out: AL = the type: 0 for no drive, 1 for 360K, 2 for 1.2 MB, 3 for 720K, 4 for 1.44 MB, carry = set when the
;;     settings are bad
;; Also: CMOS_TYPE (PCAT86)
ReadDriveType = $F2979

.scope ReadDriveType

;; Also: TB (PCAT86)
IsLow = $F298F

;; Also: BAD_CM (PCAT86)
Done = $F2991

.endscope


;; Reads a byte of the table that <DisketteTableVector> points at: 0 and 1, the head's times; 2, how long the motor
;; stays on; 3, the sectors' size; 4, their number in a track; 5, the gap; 6, the data's length; 7, the gap for a
;; format; 8, the byte that fills it; 9, the time for the head to settle; 10, the time for the motor to start.
;; In: DL = the byte's number
;; Out: AH = the byte, AL = 0, DH = 0
;; Keeps: BX, CX, DL
;; Also: GET_PARM (PCAT86)
ReadTableByte = $F2992

;; Turns a drive's motor on, and waits for its speed when it was off.
;; In: DI = the drive
;; Also: MOTOR_ON (PCAT86)
StartMotor = $F29A7

.scope StartMotor

;; Also: M_WAIT (PCAT86)
WaitForSpeed = $F29C1

;; Also: MOT_IS_ON (PCAT86)
Done = $F29F0

.endscope


;; Turns a drive's motor on, and chooses the drive.
;; In: DI = the drive
;; Out: carry = clear when the motor was off, so that it needs time
;; Also: TURN_ON (PCAT86)
TurnMotorOn = $F29F2

.scope TurnMotorOn

;; Also: TURN_IT_ON (PCAT86)
TurnOn = $F2A12

;; Also: NO_MOT_WAIT (PCAT86)
IsOn = $F2A3E

.endscope


;; Waits for the head to settle after a move. For writing, a time of 0 in the table counts as 15 milliseconds, or 20
;; at 250,000 bits a second.
;; In: DI = the drive
;; Also: HD_WAIT (PCAT86)
WaitForHead = $F2A41

.scope WaitForHead

;; Also: ISNT_WRITE (PCAT86)
Reading = $F2A61

;; Also: DO_WAT (PCAT86)
Wait = $F2A65

;; Also: HW_DONE (PCAT86)
Done = $F2A84

.endscope


;; Sends a byte to the diskette controller. After a time out it doesn't return to its caller, but to the address that
;; the caller has on the stack.
;; In: AH = the byte
;; Out: carry = set after a time out, and <DisketteStatus> = <ERROR_TIME_OUT>, AH = changed after a time out
;; Also: NEC_OUTPUT (PCAT86)
SendToDiskette = $F2A85

;; Moves a drive's head to a track, by way of track 0 the first time.
;; In: DI = the drive, CH = the track
;; Out: carry = set after an error
;; Also: SEEK (PCAT86)
MoveHead = $F2AB1

.scope MoveHead

;; Also: AFT_RECAL (PCAT86)
IsHome = $F2AD4

;; Also: R7 (PCAT86)
HaveTrack = $F2AE6

;; Also: DO_WAIT (PCAT86)
Settle = $F2B0A

;; Also: RB (PCAT86)
Done = $F2B0F

;; Also: NEC_ERR (PCAT86)
Failed = $F2B0F

.endscope


;; Moves a drive's head to track 0.
;; In: DI = the drive
;; Out: carry = set after an error
;; Keeps: CX
;; Also: RECAL (PCAT86)
GoHome = $F2B10

.scope GoHome

;; Also: RC_BACK (PCAT86)
Done = $F2B25

.endscope


;; Waits for the head to arrive, and asks the controller whether it did.
;; Out: carry = set after an error
;; Also: CHK_STAT_2 (PCAT86)
EndMove = $F2B27

.scope EndMove

;; Also: CS_BACK (PCAT86)
Done = $F2B45

.endscope


;; Waits up to about a second for the diskette's interrupt.
;; Out: carry = set after a time out
;; Also: WAIT_INT (PCAT86)
WaitForDiskette = $F2B4E

;; Reads the diskette controller's results to <ControllerStatus>.
;; Out: carry = set after an error
;; Keeps: DI
;; Also: RESULTS (PCAT86)
ReadResults = $F2B76

.scope ReadResults

;; Also: R10 (PCAT86)
NextByte = $F2B7F

;; Also: POPRES (PCAT86)
Done = $F2BB3

.endscope


;; Reads the line that a drive has for a change of its diskette.
;; In: DI = the drive
;; Out: zero = clear when it was changed
;; Also: READ_DSKCHNG (PCAT86)
ReadChange = $F2BB5

;; Finds out whether a drive has 40 tracks or 80. Moves the head from track 0 to <STOP_TRACK>, which one with 40 doesn't
;; reach, and back to <SLOW_TRACK>, and then a track at a time. It is at home too early if it had fewer.
;; In: DI = the drive
;; Also: DRIVE_DET (PCAT86)
DetectDrive = $F2BBF

.scope DetectDrive

;; Also: SK_GIN (PCAT86)
NextTrack = $F2BD0

;; Also: IS_80 (PCAT86)
Has80Tracks = $F2BFE

;; Also: DD_BAC (PCAT86)
Done = $F2C03

;; Also: POP_BAC (PCAT86)
PopAndEnd = $F2C04

.endscope


;; Interrupt $0E: the diskette controller has ended a command.
;; Keeps: AX, DS
;; Also: DISK_INT_1 (PCAT86)
DisketteInterrupt = $F2C06

;; Finds out what the two diskette drives are, for the startup.
;; Keeps: AX, BX, CX, DX, DI, DS
;; Also: DSKETTE_SETUP (PCAT86)
SetUpDiskettes = $F2C1D

.scope SetUpDiskettes

;; Also: SUP0 (PCAT86)
NextDrive = $F2C51

.endscope


;; Sets up the fixed disks' interrupts, finds out from the settings what the disks are, and tries them, for the startup.
;; Also: DISK_SETUP (PCAT86)
SetUpDisks = $F2C71

.scope SetUpDisks

Done = $F2D69

;; Also: CTL_ERRX (PCAT86)
BadController = $F2D6A

.endscope


;; Moves a fixed disk's heads to cylinder 0, and verifies a sector of the last track that programs can use. Keeps
;; trying until it is time to stop.
;; In: DL = the disk, $80 or $81, BX = the ticks at the start, CX = the ticks to stop at
;; Keeps: BX, CX
;; Also: HD_RESET_1 (PCAT86)
TryDisk = $F2D75

.scope TryDisk

;; Also: RES_1 (PCAT86)
TryAgain = $F2D77

;; Also: RES_2 (PCAT86)
WaitMore = $F2D83

;; Also: RES_FL (PCAT86)
Failed = $F2D88

;; Also: RES_RS (PCAT86)
Reset = $F2D98

;; Also: RES_CK (PCAT86)
FindLastTrack = $F2D9C

;; Also: RES_3 (PCAT86)
TrySector = $F2DAA

;; Also: RES_ER (PCAT86)
ReadFailed = $F2DDC

;; Also: RES_E1 (PCAT86)
Show = $F2DE7

;; Also: RES_OK (PCAT86)
Done = $F2DEA

.endscope


;; Marks in the settings that the first fixed disk or the controller doesn't work, so that the system isn't started from
;; it.
;; Keeps: SI
;; Also: SET_FAIL (PCAT86)
MarkDiskFailed = $F2DED

;; Sees whether it is time to stop. The ticks may pass midnight, and begin at 0 again. The caller has pushed the ticks
;; at the start and then the ticks to stop at.
;; Out: carry = set when it is time, BX = the ticks at the start, CX = the ticks to stop at
;; Also: POD_TCHK (PCAT86)
IsTimeLeft = $F2DFB

.scope IsTimeLeft

;; Also: TCHK1 (PCAT86)
SameDay = $F2E0E

;; Also: TCHK2 (PCAT86)
BeforeEnd = $F2E12

;; Also: TCHKNG (PCAT86)
TimeOver = $F2E16

;; Also: TCHKG (PCAT86)
TimeLeft = $F2E18

.endscope


;; Interrupt $13 when there is a fixed disk: the disks' services. A diskette drive's number goes on to interrupt $40,
;; <DisketteServices>.
;; In: AH = 0 to reset the controller and the diskettes, 1 to read the last status, 2 to read sectors, 3 to write, 4 to
;;     verify, 5 to format a track, 8 to read a disk's measures, 9 to give them to the controller, 10 to read with the
;;     check bytes, 11 to write with them, 12 to seek, 13 to reset the disks, 16 to see whether a disk is ready, 17 to
;;     move the heads to cylinder 0, 20 to test the controller, 21 to read a disk's kind, AL = the number of sectors, CH
;;     = the cylinder's low byte, CL = the first sector, with the cylinder's bits 8 and 9 in bits 6 and 7, DH = the
;;     head, DL = the disk, $80 or $81, ES:BX = the memory
;; Out: AH = <DiskStatus>, or the disk's kind from <ReadDiskKind>, carry = set after an error
;; Keeps: SI, DS
;;
;; BX, CX, DX, DI and ES stay too, unless <ReadDiskMeasures>, <ReadDiskKind> or a diskette's <DisketteServices> gives
;; something back in them.
;; Also: DISK_IO (PCAT86)
DiskServices = $F2E1A

.scope DiskServices

;; Also: RET_2 (PCAT86)
Return = $F2E21

;; Also: A1 (PCAT86)
IsDisk = $F2E24

;; Also: A2 (PCAT86)
TryMeasures = $F2E32

;; Also: A3 (PCAT86)
TryKind = $F2E3A

;; Also: A4 (PCAT86)
Other = $F2E42

;; Also: A5 (PCAT86)
HaveDisk = $F2E53

.endscope


;; What <DiskServices> calls, by AH.
DiskFunctions = $F2E6C

;; Makes a command up from the registers, and does a function of <DiskServices>.
;; Also: DISK_IO_CONT (PCAT86)
DoDiskFunction = $F2E96

.scope DoDiskFunction

;; Also: BAD_COMMAND_POP (PCAT86)
PopAndRefuse = $F2F28

;; Also: BAD_COMMAND (PCAT86)
Refuse = $F2F2A

.endscope


;; Functions 0 and 13: resets the controller, gives it each disk's measures, and moves the heads to cylinder 0.
ResetDisks = $F2F32

.scope ResetDisks

;; Also: DRD (PCAT86)
Wait = $F2F45

;; Also: DRE (PCAT86)
Done = $F2F7A

;; Also: DRERR (PCAT86)
Failed = $F2F80

.endscope


;; Function 1.
;; Out: AL = the status of the last operation, DiskStatus = 0
;; Also: RETURN_STATUS (PCAT86)
ReadDiskStatus = $F2F86

;; Function 2.
ReadDiskSectors = $F2F8F

;; Function 3.
WriteDiskSectors = $F2F96

;; Function 4: has the controller read sectors and check them.
VerifyDiskSectors = $F2F9D

.scope VerifyDiskSectors

;; Also: VERF_EXIT (PCAT86)
Done = $F2FAE

.endscope


;; Function 5. The memory has two bytes for each sector of the track: $80 for a bad one or else 0, and its number.
;; Also: FMT_TRK (PCAT86)
FormatDiskTrack = $F2FAF

;; Function 21.
;; Out: AH = 3 for a fixed disk, with CX and DX = the number of its sectors, CX the high word, AX, CX and DX = 0 when
;;     there is no such disk, carry = clear
;; Also: READ_DASD_TYPE (PCAT86), READ_D_T (PCAT86)
ReadDiskKind = $F2FC4

.scope ReadDiskKind

;; Also: RDT2 (PCAT86)
Done = $F2FF5

;; Also: RDT_NOT_PRESENT (PCAT86)
NoDisk = $F2FFC

.endscope


;; Function 8.
;; Out: CH and CL = the last cylinder and the sectors of a track, as in <DiskServices>, DH = the last head, DL = the
;;     number of disks, AX = 0, after an error, carry = set, AH = <ERROR_PARAMETERS>, and CX and DX = 0
;; Also: GET_PARM_N (PCAT86)
ReadDiskMeasures = $F3004

.scope ReadDiskMeasures

HaveTable = $F301B

;; Also: G5 (PCAT86)
Done = $F304C

;; Also: G4 (PCAT86)
NoDisk = $F3052

.endscope


;; Function 9: gives the controller a disk's measures, the heads and the sectors of a track.
;; Also: INIT_DRV (PCAT86)
SetDiskMeasures = $F3062

.scope SetDiskMeasures

;; Also: INIT_EXIT (PCAT86)
Done = $F3093

.endscope


;; Function 10: reads sectors, each with the 4 bytes of its check.
;; Also: RD_LONG (PCAT86)
ReadWithCheck = $F3094

;; Function 11: writes sectors, each with 4 bytes for its check.
;; Also: WR_LONG (PCAT86)
WriteWithCheck = $F309B

;; Function 12.
SeekCylinder = $F30A2

.scope SeekCylinder

;; Also: DS_EXIT (PCAT86)
Done = $F30BF

.endscope


;; Function 16.
;; Out: zero = set when it is ready
;; Also: TST_RDY (PCAT86)
IsDiskReady = $F30C0

.scope IsDiskReady

;; Also: TR_EX (PCAT86)
Done = $F30D6

.endscope


;; Function 17.
;; Out: zero = clear after an error
;; Also: HDISK_RECAL (PCAT86)
GoToCylinder0 = $F30D7

.scope GoToCylinder0

;; Also: RECAL_X (PCAT86)
Arrived = $F30EA

;; Also: RECAL_EXIT (PCAT86)
Done = $F30F9

.endscope


;; Function 20: has the controller test itself.
;; Also: CTLR_DIAGNOSTIC (PCAT86)
TestController = $F30FF

.scope TestController

;; Also: CD_ERR (PCAT86)
Bad = $F3130

;; Also: CD_EXIT (PCAT86)
Done = $F3132

.endscope


;; Does a command that reads.
;; In: ES:BX = the memory
;; Out: zero = clear after an error, but for a time out of <WaitForData>, after which only <DiskStatus> tells
;; Also: COMMANDI (PCAT86)
ReadToMemory = $F3137

.scope ReadToMemory

;; Also: CMD_I1 (PCAT86)
NextSector = $F3143

;; Also: CMD_I2 (PCAT86)
NextCheckByte = $F3164

;; Also: CMD_I3 (PCAT86)
SectorDone = $F316B

;; Also: CMD_ABORT (PCAT86)
Done = $F3175

.endscope


;; Does a command that writes.
;; In: ES:BX = the memory
;; Out: zero = clear after an error, but for a time out of <WaitForData>, after which only <DiskStatus> tells
;; Also: COMMANDO (PCAT86)
WriteFromMemory = $F3176

.scope WriteFromMemory

;; Also: CMD_OF (PCAT86)
StartWrite = $F317B

;; Also: CMD_O1 (PCAT86)
NextSector = $F3187

;; Also: CMD_O2 (PCAT86)
NextCheckByte = $F31A7

;; Also: CMD_O3 (PCAT86)
SectorDone = $F31AE

;; Also: CMD_O4 (PCAT86)
Done = $F31CC

.endscope


;; Waits for the disk to be ready, and sends the command to the controller.
;; Out: zero = clear after an error
;; Keeps: BX, DI
;; Also: COMMAND (PCAT86)
SendDiskCommand = $F31CD

.scope SendDiskCommand

;; Also: COMMAND1 (PCAT86)
WaitForReady = $F31D1

;; Also: COMMAND2 (PCAT86)
Ready = $F31E3

;; Also: COMMAND3 (PCAT86)
NextPort = $F3219

;; Also: CMD_TIMEOUT (PCAT86)
TimeOut = $F3227

;; Also: COMMAND4 (PCAT86)
Failed = $F322C

.endscope


;; Waits for the fixed disk's interrupt.
;; Out: zero = clear after a time out
WaitForDisk = $F3233

;; Waits until the controller isn't busy.
;; Out: zero = clear after a time out
;; Keeps: BX
;; Also: NOT_BUSY (PCAT86)
WaitWhileBusy = $F3264

;; Waits until the controller wants or has data.
;; Out: carry = set after a time out
;; Also: WAIT_DRQ (PCAT86)
WaitForData = $F328B

.scope WaitForData

;; Also: WQ_1 (PCAT86)
Wait = $F3291

;; Also: WQ_OK (PCAT86)
Ready = $F329F

.endscope


;; Turns the controller's status and error into <DiskStatus>.
;; Out: zero = clear after an error
;; Also: CHECK_STATUS (PCAT86)
CheckDisk = $F32A1

.scope CheckDisk

;; Also: CHECK_S1 (PCAT86)
Done = $F32AD

.endscope


;; Turns the controller's status into <DiskStatus>.
;; Out: AL = the status, AH = <DiskStatus>, zero = set when that is 0 or <ERROR_CORRECTED>
;; Also: CHECK_ST (PCAT86)
CheckDiskState = $F32B3

.scope CheckDiskState

;; Also: CKST_EXIT (PCAT86)
HaveStatus = $F32DA

;; Also: CKST_EX1 (PCAT86)
Done = $F32E6

.endscope


;; Turns the controller's error into <DiskStatus>.
;; Out: AH = <DiskStatus>, zero = clear after an error
;; Keeps: BX
;; Also: CHECK_ER (PCAT86)
CheckDiskError = $F32E7

;; The status for each bit of <DiskErrors>, from bit 0, after the one for no bit at all.
;; Also: ERR_TBL (PCAT86)
DiskErrorStatus = $F3309

;; Sees whether the sectors fit in the 64K from ES, which the address counter needs, as with a DMA channel.
;; In: BX = the offset, less than 16
;; Out: carry = set and <DiskStatus> = <ERROR_64K> when they don't
;; Keeps: AX
;; Also: CHECK_DMA (PCAT86)
CheckMemorySize = $F3312

.scope CheckMemorySize

;; Also: CKD1 (PCAT86)
HaveLimit = $F331F

;; Also: CKDOK (PCAT86)
Fits = $F332A

;; Also: CKDERR (PCAT86)
TooMany = $F332D

.endscope


;; Finds a fixed disk's measures.
;; In: DL = the disk
;; Out: ES:BX = its entry in <DiskTypes>, or in a table of the disk's own
;; Also: GET_VEC (PCAT86)
FindDiskTable = $F3335

.scope FindDiskTable

;; Also: GV_0 (PCAT86)
Disk0 = $F3345

;; Also: GV_EXIT (PCAT86)
Done = $F334A

.endscope


;; Interrupt $76: the fixed disk's controller has ended a command, or is ready for data.
;; Keeps: AX, DS
;; Also: HD_INT (PCAT86)
DiskInterruptService = $F334B

;; The date of these services.
DiskServicesDate = $F3366

;; Interrupt $16: the keyboard's services.
;; In: AH = 0 to wait for a key and take it, 1 to look at the next key, 2 to read <ShiftState>; in the version of
;;     November 15, 1985 also 3 to set how fast keys repeat, 5 to put a key into the buffer, and $10 to $12, which are 0
;;     to 2 for all of the enhanced keyboard's keys, AL = 5 for function 3, BH = the time before a key repeats, 0 to 3;
;;     BL = how fast it repeats, 0 to 31, CX = the key for function 5
;; Out: AX = the key: AH its scan code, and AL its character, zero = set by function 1 when there is no key; AL =
;;     <ShiftState> for function 2, or 0 for function 5, or 1 when the buffer is full
;; Keeps: BX, DS
;; Also: KEYBOARD_IO_1 (PCAT86)
KeyboardServices = $F336E

.scope KeyboardServices

;; Also: K10_EXIT (PCAT86)
Return = $F339A

.endscope


;; Waits for a key and takes it from the keyboard's buffer.
;; Out: AX = the key, BX = <KeyBufferHead>
;; Also: K1S (PCAT86)
WaitForKey = $F3435

;; Looks at the next key in the keyboard's buffer.
;; Out: AX = the key, zero = set when there is none, BX = changed
;; Also: K2S (PCAT86)
PeekKey = $F3471

;; Makes a key of the buffer what the functions $10 and $11 give: a character $F0, the mark of a key that only they
;; give, becomes 0.
;; In: AX = the key
;; Out: AX = the key
;; Also: K10_E_XLAT (PCAT86)
MakeEnhancedKey = $F3493

.scope MakeEnhancedKey

;; Also: K10_E_RET (PCAT86)
Done = $F349D

.endscope


;; Makes a key of the buffer what the functions 0 and 1 give, as an older keyboard would.
;; In: AX = the key
;; Out: AX = the key, carry = set when there is no such key, and it must be left out
;; Also: K10_S_XLAT (PCAT86)
MakeStandardKey = $F349E

.scope MakeStandardKey

;; Also: K10_S1 (PCAT86)
KeypadEnter = $F34B0

;; Also: K10_S2 (PCAT86)
TryNewKey = $F34B5

;; Also: K10_S3 (PCAT86)
TryMarked = $F34C5

;; Also: K10_USE (PCAT86)
Use = $F34D2

;; Also: K10_DIS (PCAT86)
LeaveOut = $F34D4

.endscope


;; Moves a pointer into the keyboard's buffer on by a key.
;; In: BX = the pointer
;; Out: BX = the next one
;; Also: K4 (PCAT86)
AdvanceKeyPointer = $F34D6

;; Interrupt 9: a key went down, or up, which bit 7 of its scan code says. Puts what it means into the keyboard's
;; buffer, or changes the shift state. Ctrl, Alt and Del start the machine again. The keyboard's answers to what the
;; BIOS sends it come here too.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: KB_INT_1 (PCAT86)
KeyboardInterrupt = $F34E3

.scope KeyboardInterrupt

;; Also: KB_INT_01 (PCAT86)
WaitUntilTaken = $F34F9

;; Also: KB_INT_02 (PCAT86)
TakeCode = $F350B

;; Also: KB_INT_4 (PCAT86)
AskedAgain = $F351D

;; Also: KB_INT_2 (PCAT86)
CheckLights = $F3526

;; Also: RST_RD_ID (PCAT86)
EndIdentity = $F3558

;; Also: TST_ID_2 (PCAT86)
SecondIdentity = $F355F

;; Also: KX_BIT (PCAT86)
IsEnhanced = $F3579

;; Also: ID_EX (PCAT86)
IdentityDone = $F357E

;; Also: NOT_ID (PCAT86)
NotIdentity = $F3581

;; Also: TEST_E1 (PCAT86)
TryE1 = $F358C

;; Also: EXIT (PCAT86)
EndMark = $F3595

;; Also: NOT_HC (PCAT86)
NotMark = $F3598

;; Also: NOT_LC_E0 (PCAT86)
NoE0 = $F35AB

;; Also: T_SYS_KEY (PCAT86)
TrySystemKey = $F35C6

.endscope


;; The scan codes of the keypad's digits, from 0 to 9, and then those of the letters: from Q to P, from A to L and from
;; Z to M.
;; Also: K30 (PCAT86)
KeypadDigits = $F374B

;; A key while Alt is down, in <KeyboardInterrupt>.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment; in the version of November 15, 1985 also BL =
;;     <ShiftState>, BH = <KeyboardType>
;; Also: K31 (PCAT86)
AltKey = $F376F

;; A key that is no shift key, without Alt, in <KeyboardInterrupt>. Turns it into a character and a scan code, and puts
;; them into the keyboard's buffer.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment; in the version of November 15, 1985 also BL =
;;     <ShiftState>, BH = <KeyboardType>
;; Also: K38 (PCAT86)
OtherKeys = $F380A

;; Sends a command to the keyboard's controller, once it has taken what came before.
;; In: AL = the command
;; Out: CX = what is left of 65,536 tries, interrupt = set
;; Keeps: AX
;; Also: SHIP_IT (PCAT86)
SendKeyboardCommand = $F39A3

.scope SendKeyboardCommand

;; Also: S10 (PCAT86)
WaitUntilTaken = $F39A7

.endscope


;; Sends a byte to the keyboard, three times if it must, and waits for <KeyboardInterrupt> to get the answer.
;; In: AL = the byte
;; Out: KeyboardLights = with <SEND_FAILED> when it didn't take the byte, interrupt = set
;; Keeps: AX, BX, CX
;; Also: SND_DATA (PCAT86)
SendToKeys = $F39B2

.scope SendToKeys

Again = $F39B9

WaitForAnswer = $F39CF

NoAnswer = $F39D8

.endscope


;; Ends the keyboard's interrupt, and makes the lights show <ShiftState>.
;; Out: interrupt = set, AX = changed
;; Also: SND_LED (PCAT86)
EndAndSetLights = $F39EE

;; Makes the keyboard's lights show <ShiftState>.
;; Out: interrupt = set, AX = changed
;; Also: SND_LED1 (PCAT86)
SetLights = $F3A01

;; Makes the keyboard's lights from <ShiftState>.
;; Out: AL = the lights, as in <LIGHTS>
;; Also: MAKE_LED (PCAT86)
GetLights = $F3A3F

;; Interrupt $17: a printer's services. A printer that isn't there, or another function, gets no answer.
;; In: AH = 0 to print a character, 1 to reset the printer, 2 to read its status, AL = the character, DX = the printer,
;;     0 to 3
;; Out: AH = the status: bit 0, a time out; 3, an error; 4, it is selected; 5, out of paper; 6, it acknowledges; 7, it
;;     is not busy
;; Keeps: AL, BX, CX, DX, SI, DS
;; Also: PRINTER_IO_1 (PCAT86)
PrinterServices = $F3A4D

;; Interrupt $14: a serial adapter's services. An adapter that isn't there, or another function, gets no answer.
;; In: AH = 0 to set the adapter up, 1 to send, 2 to receive, 3 to read the status, AL = how to set it up, or the
;;     character to send: bits 5 to 7, the speed, as a place in <BaudDivisors>; 0 to 4, the 8250's line control, DX =
;;     the adapter, 0 to 3, or in the version of November 15, 1985 only 0 or 1
;; Out: AH = the line's status, with bit 7 set after a time out, or the modem's when it was the modem that wasn't ready,
;;     AL = the modem's status, or the character received
;; Keeps: BX, CX, DX, SI, DI, DS
;; Also: RS232_IO_1 (PCAT86)
SerialServices = $F3ADC

.scope SerialServices

Status = $F3B04

Return = $F3B0B

SetUp = $F3B12

Send = $F3B4B

.endscope


;; Waits until bits of a port are all 1.
;; In: BH = the bits, DX = the port, DI = the adapter, 0 to 3
;; Out: zero = set when they are, AH = what the port gave last
;; Also: WAIT_FOR_STATUS (PCAT86)
WaitForStatus = $F3BA5

.scope WaitForStatus

;; Also: WFS0 (PCAT86)
NextRound = $F3BB4

;; Also: WFS1 (PCAT86)
NextRead = $F3BB6

;; Also: WFS_END (PCAT86)
Done = $F3BC6

.endscope


;; What <DisplayServices> jumps to, by AH. Each gets the caller's AL, BX, CX and DX, the mode in AH, the switches of the
;; display in DI, <BIOS_DATA> in DS and the display's memory in ES, but <WriteString> the caller's ES. They end at
;; <ReturnFromDisplay>, or by themselves when they give something back in BX, CX or DX.
DisplayFunctions = $F3BC8

;; Interrupt $10: the display's services. An AH above 19 does nothing, and neither do 16 to 18.
;; In: AH = 0 to set a mode, 1 to set the cursor's shape, 2 to move the cursor, 3 to read where it is, 4 to read the
;;     light pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write one with its
;;     attribute, 10 to write one alone, 11 to set colors, 12 to write a dot, 13 to read a dot, 14 to write like a
;;     terminal, 15 to read the mode, 19 to write a string
;; Keeps: SI, DI, BP, DS, ES
;;
;; BX, CX and DX stay too, except by functions 3, 4 and 15, which give something back in them.
;; Also: VIDEO_IO_1 (PCAT86)
DisplayServices = $F3BF0

.scope DisplayServices

;; Also: M2 (PCAT86)
FindSegment = $F3C10

;; Also: M3 (PCAT86)
HaveSegment = $F3C17

.endscope


;; Sets the display's mode, and clears its memory. With the monochrome adapter it is always mode 7. In the version of
;; November 15, 1985 mode 7 on the color adapter becomes mode 0 when <Equipment> says 80 columns, and else mode 2.
;; In: AL = the mode: 0 and 1, 40 columns; 2 and 3, 80 columns; 4 and 5, 320 by 200 dots; 6, 640 by 200 dots; 7, the
;;     monochrome adapter. Modes 0, 2 and 5 send no color burst
;; Also: SET_MODE (PCAT86)
SetMode = $F3C2F

.scope SetMode

NextRegister = $F3CA1

.endscope


;; The end of <DisplayServices>.
;; Also: VIDEO_RETURN (PCAT86)
ReturnFromDisplay = $F3D0D

;; In: CH = the cursor's first scan line, CL = the last one
;; Also: SET_CTYPE (PCAT86)
SetCursorShape = $F3D16

;; Writes a word to two registers of the 6845.
;; In: AH = the first register, CH = its value, CL = the value of the next
;; Out: AL = CL, DX = the port of the 6845's data
;; Also: M16 (PCAT86)
WriteCrtc = $F3D21

;; In: DH = the row, DL = the column, BH = the page
;; Also: SET_CPOS (PCAT86)
MoveCursor = $F3D3B

;; Puts the cursor at a place on the page that shows.
;; In: AH = the row, AL = the column
;; Also: M18 (PCAT86)
ShowCursorAt = $F3D52

;; In: BH = the page
;; Out: DH = the row, DL = the column, CX = <CursorShape>
;; Also: READ_CURSOR (PCAT86)
ReadCursor = $F3D63

;; In: AL = the page
;; Also: ACT_DISP_PAGE (PCAT86)
ShowPage = $F3D7A

;; In: BH = 0 to set the background's color, or the border's in text, to BL, 0 to 31; else, BL's bit 0 is the palette of
;;     modes 4 and 5: 0 for green, red and brown, 1 for cyan, magenta and white
;; Also: SET_COLOR (PCAT86)
SetColors = $F3D9E

;; Out: AL = <DisplayMode>, AH = the characters in a line, BH = <DisplayPage>
;; Also: VIDEO_STATE (PCAT86)
ReadMode = $F3DC4

;; In: AH = the row, AL = the column
;; Out: AX = its offset in a page of text
;; Keeps: BX, CX, DX
;; Also: POSITION (PCAT86)
FindCharacter = $F3DD6

;; Moves lines up in a window of the page that shows, and clears those below.
;; In: AH = the mode, AL = the number of lines, or 0 to clear the window, CH = its top row, CL = its left column; DH =
;;     its bottom row, DL = its right column, BH = the attribute of the cleared lines
;; Also: SCROLL_UP (PCAT86)
ScrollUp = $F3DE7

.scope ScrollUp

Text = $F3DF7

.endscope


;; Prepares to scroll text. With 80 columns the color adapter would show snow, so the display goes off, at a vertical
;; retrace.
;; In: AX = a corner of the window, its row and its column, CX = the top left one, DX = the bottom right one, BL = the
;;     number of lines
;; Out: DI = where the corner is, SI = the same, AX = the bytes in BL lines, BP = the bytes in a line, DH = the window's
;;     rows, DL = its columns, CH = 0, DS = ES, zero = set when BL is 0
;; Also: SCROLL_POSITION (PCAT86)
PrepareScroll = $F3E34

;; In: DS:SI = a row, ES:DI = where it goes, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: N10 (PCAT86)
MoveRow = $F3E76

;; In: ES:DI = the row, AX = the blank and its attribute, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: N11 (PCAT86)
ClearRow = $F3E7F

;; Moves lines down in a window of the page that shows, and clears those above.
;; <ScrollUp> says what it takes.
;; Also: SCROLL_DOWN (PCAT86)
ScrollDown = $F3E86

;; Makes the number of lines to scroll 0, which clears the window, when it is all of the window's lines.
;; In: AL = the number, CH and DH = the window's top and bottom rows
;; Out: BL = the number
;; Keeps: AX
;; Also: TEST_LINE_COUNT (PCAT86)
CheckLineCount = $F3EC3

.scope CheckLineCount

;; Also: BL_SET (PCAT86)
Done = $F3ED7

.endscope


;; In: AH = the mode, BH = the page
;; Out: AL = the character at the cursor, AH = its attribute
;; Also: READ_AC_CURRENT (PCAT86)
ReadCharacter = $F3ED8

;; In: BH = the page, in the versions of 1985 also AH = the mode, AL = a character, BL = its attribute
;; Out: in the versions of 1985 DI = the offset of the page's cursor in the display's memory, BP = the character and its
;;     attribute, BX = 0 in the lower half when the color adapter would show snow, DX = the port of the display's
;;     status; in the one of 1984 BX = the offset, CX = 0
;; Also: FIND_POSITION (PCAT86)
FindCursor = $F3F01

;; In: AH = the mode, AL = the character, BL = its attribute, or its color in graphics, BH = the page, CX = how many to
;;     write, from the cursor on
;; Also: WRITE_AC_CURRENT (PCAT86)
WriteWithAttribute = $F3F32

;; Writes characters, and leaves the attributes as they are.
;; In: AH = the mode, AL = the character, BL = its color in graphics, BH = the page, CX = how many to write, from the
;;     cursor on
;; Also: WRITE_C_CURRENT (PCAT86)
WriteCharacter = $F3F64

;; Writes a string, each character as <WriteTerminal> does when it is <BELL>, <BACKSPACE>, <LINE_FEED> or
;; <CARRIAGE_RETURN>, and else with its attribute.
;; In: AL = 0 to leave the cursor, 1 to move it, 2 and 3 as those two when each character has its attribute after it,
;;     ES:BP = the string; CX = its characters; DX = where it goes, row and column; BH = the page; BL = the attribute
;;     for AL = 0 and 1
;; Also: WRITE_STRING (PCAT86)
WriteString = $F3F91

;; In: DX = the row, CX = the column
;; Out: AL = the dot's color
;; Also: READ_DOT (PCAT86)
ReadDot = $F4014

;; In: DX = the row, CX = the column, AL = the color, and bit 7 to combine it with what is there by an exclusive or
;; Also: WRITE_DOT (PCAT86)
WriteDot = $F4025

.scope WriteDot

;; Also: R2 (PCAT86)
Combine = $F4044

.endscope


;; In: DX = the row, CX = the column, AL = a color
;; Out: SI = the dot's offset, AH = the mask of its bits, CL = how far they are from the top, DH = how many there are,
;;     AL = the color at the top
;; Also: R3 (PCAT86)
FindDot = $F4048

.scope FindDot

;; Also: R4 (PCAT86)
HaveRow = $F4054

;; Also: R5 (PCAT86)
HaveMode = $F406B

.endscope


;; <ScrollUp> in the graphics modes.
;; In: AL = the number of lines, or 0 to clear the window, CX = its top left corner, DX = its bottom right one, BH = the
;;     byte to clear with
;; Also: GRAPHICS_UP (PCAT86)
ScrollGraphicsUp = $F4082

.scope ScrollGraphicsUp

HaveSize = $F409F

;; Also: R8 (PCAT86)
NextRows = $F40B6

;; Also: R9 (PCAT86)
FillRows = $F40C5

NextClear = $F40C7

;; Also: R11 (PCAT86)
ClearWindow = $F40D5

.endscope


;; <ScrollDown> in the graphics modes.
;; <ScrollGraphicsUp> says what it takes.
;; Also: GRAPHICS_DOWN (PCAT86)
ScrollGraphicsDown = $F40D9

.scope ScrollGraphicsDown

;; Also: R12 (PCAT86)
HaveSize = $F40F8

;; Also: R13 (PCAT86)
NextRows = $F4113

NextClear = $F4124

;; Also: R16 (PCAT86)
ClearWindow = $F4133

.endscope


;; Moves a pair of dot rows, an even and an odd one.
;; In: DS:SI = the even one, ES:DI = where it goes, DL = the bytes in a row, CH = 0
;; Out: SI = the odd one, DI = where that went, CX = 0
;; Also: R17 (PCAT86)
MoveRows = $F4137

;; Fills a pair of dot rows, an even and an odd one.
;; In: ES:DI = the even one, AL = the byte, DL = the bytes in a row, CH = 0
;; Out: DI = the odd one, CX = 0
;; Also: R18 (PCAT86)
ClearRows = $F4150

;; Draws a character at page 0's cursor in the graphics modes, once or more in a row.
;; In: AL = the character, BL = its color, and bit 7 to combine it with what is there by an exclusive or, CX = how many
;; Also: GRAPHICS_WRITE (PCAT86)
WriteGraphicsCharacter = $F4161

.scope WriteGraphicsCharacter

;; Also: S1 (PCAT86)
UpperHalf = $F4174

;; Also: S2 (PCAT86)
HaveFont = $F418C

;; Also: S3 (PCAT86)
NextWide = $F4199

StoreEven = $F41E8

.endscope


;; Finds the character that is drawn at page 0's cursor in the graphics modes.
;; Out: AL = the character, or 0 when none looks like that
;; Also: GRAPHICS_READ (PCAT86)
ReadGraphicsCharacter = $F4212

;; In: AL = eight bits
;; Out: AX = each of them twice
;; Keeps: BX, CX, DX
;; Also: S21 (PCAT86)
DoubleBits = $F4295

;; Turns eight dots of modes 4 and 5 into a byte of a font: 1 for each dot that isn't 0.
;; In: DS:SI = the two bytes, SS:BP = where the byte goes
;; Out: BP = the byte after it
;; Also: S23 (PCAT86)
ReadMediumRow = $F42A4

;; Out: AX = the offset of page 0's cursor in the graphics memory, half of it with 320 dots
;; Also: S26 (PCAT86)
FindGraphicsCursor = $F42BD

;; In: AH = a row, AL = a column
;; Out: AX = its offset in the graphics memory, half of it with 320 dots
;; Keeps: BX, CX, DX
;; Also: GRAPH_POSN (PCAT86)
FindGraphicsCharacter = $F42C0

;; Writes a character at the cursor of the page that shows, and moves the cursor on, to a new line when it has to. The
;; last line's end scrolls the page. <BELL>, <BACKSPACE>, <LINE_FEED> and <CARRIAGE_RETURN> do what they say.
;; In: AL = the character, BL = its color in graphics
;; Also: WRITE_TTY (PCAT86)
WriteTerminal = $F42D2

;; How many characters the light pen's address is too high, for each mode.
;; Also: V1 (PCAT86)
PenCorrections = $F4351

;; Reads where the light pen is, and readies it for the next time.
;; Out: AH = 1 when it saw the display with its switch on, else 0, and then DH = the row, DL = the column, CH = the row
;;     of dots, BX = the column of dots
;; Also: READ_LPEN (PCAT86)
ReadPen = $F4359

.scope ReadPen

;; Also: V6_A (PCAT86)
IsOn = $F436A

.endscope


;; Interrupt $12.
;; Out: AX = <MemorySize>
;; Keeps: DS
;; Also: MEMORY_SIZE_DET_1 (PCAT86)
ReadMemorySize = $F43FE

;; Interrupt $11.
;; Out: AX = <Equipment>
;; Keeps: DS
;; Also: EQUIPMENT_1 (PCAT86)
ReadEquipment = $F4408

;; Interrupt 2: shows a memory's parity error, finds its segment if it can, and halts. The memory on the board and the
;; memory on the expansion bus have a message each. The segment has `(S)` after it, and `?????` stands for one that
;; isn't found.
;; Keeps: AX
;; Also: NMI_INT_1 (PCAT86)
NmiInterrupt = $F4412

.scope NmiInterrupt

;; Also: NMI_1 (PCAT86)
IsParity = $F4420

;; Also: NMI_2 (PCAT86)
TryAdapter = $F4441

;; Also: NMI_3 (PCAT86)
Search = $F444B

;; Also: NMI_4 (PCAT86)
NextBlock = $F4464

;; Also: NMI_5 (PCAT86)
NotFound = $F4479

;; Also: NMI_6 (PCAT86)
ShowSegment = $F4481

.endscope


;; Interrupt $15.
;; In: AH = $80, $81 or $82 to open a device, close it, or end a program; $83 to have a byte marked when a time is over,
;;     $84 to read the joysticks; $85 for a press of the SysRq key; $86 to wait; $87 to move a block of memory; $88 to
;;     read how much memory there is over 1 MB; $89 to enter protected mode; $90 for a device that a program begins to
;;     wait for, $91 for one that is done; in the versions of 1985 also $C0 for where <SystemDescription> is
;; Out: carry = set after an error, AH = $86 when there is no such function
;;
;; Nothing in the BIOS does more for $80, $81, $82, $85, $90 and $91 than return. An operating system that runs several
;; programs takes them over.
;; Also: CASSETTE_IO_1 (PCAT86)
SystemServices = $F4495

.scope SystemServices

;; Also: NOT_JOYSTICK (PCAT86)
NotJoystick = $F44BA

;; Also: C1_A (PCAT86)
Wait = $F44C9

;; Also: C1_B (PCAT86)
TryMemorySize = $F44CC

;; Also: C1_C (PCAT86)
TryProtectedMode = $F44D3

;; Also: C1_D (PCAT86)
TryDevice = $F44DA

;; Also: C1_E (PCAT86)
TryDeviceDone = $F44E2

BadFunction = $F44E9

;; Also: C1_F (PCAT86)
Return = $F44EC

;; Also: DEV_CLOSE (PCAT86)
CloseDevice = $F44EF

;; Also: PROG_TERM (PCAT86)
EndProgram = $F44EF

;; Also: DEV_OPEN (PCAT86)
OpenDevice = $F44EF

;; Also: SYS_REQ (PCAT86)
SysRqKey = $F44EF

.endscope


;; Function $C0.
;; Out: ES:BX = <SystemDescription>, AH = 0
;; Also: CONF_PARMS (PCAT86)
FindDescription = $F44F1

;; Function $83: has the clock's interrupt set a byte to $80 when a time is over, and returns at once.
;; In: CX:DX = the microseconds, 32 bits, which count by 976, but 65,536 fewer in the version of 1984, ES:BX = the byte,
;;     in the versions of 1985 AL = 0, or 1 to stop a wait that was asked for
;; Out: carry = set when another wait goes on
;; Also: EVENT_WAIT (PCAT86)
MarkLater = $F44FA

.scope MarkLater

;; Also: EVENT_WAIT_2 (PCAT86)
Start = $F450A

;; Also: EVENT_WAIT_1 (PCAT86)
IsFree = $F4517

;; Also: EVENT_WAIT_3 (PCAT86)
Stop = $F454B

.endscope


;; Function $84.
;; In: DX = 0 for the buttons, 1 for the sticks
;; Out: AL = the buttons in bits 4 to 7, 0 for one that is down, or AX, BX, CX and DX = the first stick's X and Y, and
;;     the second one's, 0 when there is none
;; Also: JOY_STICK (PCAT86)
ReadJoysticks = $F4565

.scope ReadJoysticks

;; Also: JOY_1 (PCAT86)
Done = $F4576

;; Also: JOY_2 (PCAT86)
Buttons = $F457A

;; Also: JOY_3 (PCAT86)
Sticks = $F457F

.endscope


;; Measures one of the sticks' resistors, by how long its line of <GamePort> stays 1.
;; In: BL = the line's bit
;; Out: CX = the time
;; Keeps: DX
;; Also: TEST_CORD (PCAT86)
ReadStick = $F459D

.scope ReadStick

;; Also: TEST_CORD_1 (PCAT86)
WaitForEnd = $F45B6

;; Also: TEST_CORD_2 (PCAT86)
HasEnded = $F45C5

;; Also: TEST_CORD_4 (PCAT86)
NoWrap = $F45E4

;; Also: TEST_CORD_5 (PCAT86)
HaveTime = $F45E6

;; Also: TEST_CORD_3 (PCAT86)
HaveValue = $F45ED

;; Also: TEST_CORD_6 (PCAT86)
WaitForAll = $F45F6

.endscope


;; Function $86: waits.
;; In: CX:DX = the microseconds, 32 bits, which count by 976, but 65,536 fewer in the version of 1984
;; Out: carry = set when another wait goes on
;; Also: WAIT (PCAT86)
WaitForTime = $F45FF

.scope WaitForTime

;; Also: WAIT_1 (PCAT86)
IsFree = $F460F

;; Also: WAIT_2 (PCAT86)
Wait = $F4645

;; Also: WAIT_9 (PCAT86)
Done = $F4653

.endscope


;; Function $87: moves a block of memory, also over 1 MB, which takes protected mode. An 80286 only leaves that by a
;; reset, after which <CmosShutdown> has the startup come back to <MoveBlock::MovedBlock>.
;; In: ES:SI = a table of six descriptors, as in <MOVE_GDT>, of which <MOVE_SOURCE> and <MOVE_TARGET> are filled in and
;;     the rest is 0, CX = the number of words, up to $8000
;; Out: AH = 0, or 1 after a parity error, 2 when something else went wrong in protected mode, 3 when address line 20
;;     doesn't work, in the versions of 1985 also carry = set after an error, and zero = set when all is well
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;;
;; No interrupt can come in meanwhile, which is a long time for a large block.
;; Also: BLOCKMOVE (PCAT86)
MoveBlock = $F465F

.scope MoveBlock

;; Also: VIRT (PCAT86)
IsProtected = $F46EF

LeaveProtectedMode = $F471C

;; Also: SHUT9 (PCAT86)
MovedBlock = $F471F

;; Also: DONE3 (PCAT86)
HaveStatus = $F473F

.endscope


;; The end of <MoveBlock>.
;; Also: DONE4 (PCAT86)
EndMoveBlock = $F4751

;; Ends <MoveBlock> after an interrupt that only an error can have made.
;; Also: EX_INT (PCAT86)
MoveInterrupt = $F4754

;; What LIDT takes: the size of <MoveInterrupts>, and its address, 24 bits.
;; Also: ROM_IDT_LOC (PCAT86)
MoveInterruptTable = $F475B

;; The interrupts' gates while <MoveBlock> is in protected mode: all 32 go to <MoveInterrupt>.
;; Also: ROM_IDT (PCAT86)
MoveInterrupts = $F4761

;; Has the keyboard's controller let address line 20 through, or hold it at 0.
;; In: AH = <A20_ON> or <A20_OFF>
;; Out: AL = 0 when it did, interrupt = clear
;; Keeps: AH, BX, CX, DX
;; Also: GATE_A20 (PCAT86)
SetA20 = $F4861

.scope SetA20

;; Also: GATE_A20_RETURN (PCAT86)
Done = $F4878

.endscope


;; Waits until the keyboard's controller has taken the last byte.
;; Out: AL = 0 and zero = set when it has, <INPUT_FULL> and zero = clear after a time out; in the versions of 1985 CX
;;     changes
;; Keeps: AH
;; Also: EMPTY_8042 (PCAT86)
WaitUntilTaken = $F487A

.scope WaitUntilTaken

;; Also: EMPTY_L (PCAT86)
Wait = $F487C

.endscope


;; Function $88: reads how much memory there is over 1 MB, which the startup has found.
;; Out: AX = the number of kilobytes
;; Also: EXT_MEMORY (PCAT86)
ReadMemorySizeAbove = $F4883

;; Function $89: goes into protected mode, and returns there. It is for the program to handle all interrupts then, as
;; the BIOS can't.
;; In: ES:SI = a table of eight descriptors, as in <ENTER_GDT>, of which the first isn't used, and <ENTER_BIOS> is left
;;     for the BIOS, BH = the number of the first of eight interrupts for IRQ 0, BL = the same for IRQ 8
;; Out: AH = 0, or $FF when address line 20 doesn't work, CS, DS, ES and SS = selectors of the table; all of the
;;     interrupts' lines are off
;;
;; AX and BX change.
;; Also: X_VIRTUAL (PCAT86), SET_VMODE (PCAT86)
EnterProtectedMode = $F488F

.scope EnterProtectedMode

;; Also: BIT20_ON (PCAT86)
HaveA20 = $F489D

;; Also: VMODE (PCAT86)
IsProtected = $F4901

.endscope


;; Function $90: a program begins to wait for a device. AL says which: 0 is the fixed disk, 1 a diskette, 2 the
;; keyboard, $80 a network, $FD a diskette's motor, $FE a printer. An operating system may run another program until
;; function $91 has the same AL, and return with carry = set when that took too long.
;; Out: carry = clear: nobody waited
;; Also: DEVICE_BUSY (PCAT86)
DeviceBusy = $F4918

;; Function $91: an interrupt says that the device in AL is done.
;; Also: INT_COMPLETE (PCAT86)
DeviceDone = $F491C

;; Interrupt $1A: the ticks since midnight, and the clock that has a battery.
;; In: AH = 0 to read the ticks, 1 to set them, 2 to read the time, 3 to set it, 4 to read the date, 5 to set it, 6 to
;;     set the alarm, 7 to turn it off; CX and DX as each function has them
;; Out: carry = set when the clock doesn't work, when the alarm is set already, or, in the versions of 1985, when there
;;     is no such function; CX and DX as each function has them, in the versions of 1985 AH = 0
;;     unless there is no such function
;; Keeps: DS
;; Also: TIME_OF_DAY_1 (PCAT86)
ClockServices = $F491D

.scope ClockServices

;; Also: TIME_9 (PCAT86)
Return = $F493B

.endscope


;; What <ClockServices> calls, by AH.
;; Also: RTC_TB (PCAT86)
ClockFunctions = $F493E

;; Function 0.
;; Out: CX:DX = <TicksHigh> and <Ticks>, AL = <MidnightPassed>, which becomes 0
;; Also: RTC_00 (PCAT86)
ReadTicks = $F494E

;; Function 1.
;; In: CX:DX = the ticks
;; Also: RTC_10 (PCAT86)
SetTicks = $F495F

;; Function 2.
;; Out: CH = the hours, CL = the minutes, DH = the seconds, all in BCD, DL = 1 when summer time is on, carry = set when
;;     the clock doesn't work
;; Also: RTC_20 (PCAT86)
ReadTime = $F496D

.scope ReadTime

;; Also: RTC_29 (PCAT86)
Done = $F4991

.endscope


;; Function 3.
;; In: CH = the hours, CL = the minutes, DH = the seconds, all in BCD, DL = 1 for summer time to begin and end by itself
;; Also: RTC_30 (PCAT86)
SetTime = $F4992

.scope SetTime

;; Also: RTC_35 (PCAT86)
IsRunning = $F499A

.endscope


;; Function 4.
;; Out: CH = the century, CL = the year, DH = the month, DL = the day, all in BCD, carry = set when the clock doesn't
;;     work
;; Also: RTC_40 (PCAT86)
ReadDate = $F49C5

.scope ReadDate

;; Also: RTC_49 (PCAT86)
Done = $F49E7

.endscope


;; Function 5.
;; In: CH = the century, CL = the year, DH = the month, DL = the day, all in BCD
;; Also: RTC_50 (PCAT86)
SetDate = $F49E8

.scope SetDate

;; Also: RTC_55 (PCAT86)
IsRunning = $F49F0

.endscope


;; Function 6: has interrupt $4A come every day at a time.
;; In: CH = the hours, CL = the minutes, DH = the seconds, all in BCD
;; Out: carry = set when the alarm is on already
;; Also: RTC_60 (PCAT86)
SetAlarm = $F4A21

.scope SetAlarm

;; Also: RTC_65 (PCAT86)
IsRunning = $F4A33

;; Also: RTC_69 (PCAT86)
Done = $F4A5E

.endscope


;; Function 7.
;; Also: RTC_70 (PCAT86)
EndAlarm = $F4A62

;; Sets the clock going, stopped for its first setting: a crystal of 32,768 Hz, a periodic interrupt 1,024 times a
;; second, and 24 hours.
;; Also: RTC_STA (PCAT86)
StartClock = $F4A71

;; Waits until the clock doesn't change, which leaves 244 microseconds.
;; Out: carry = set when that takes too long, interrupt = clear
;; Keeps: CX
;; Also: UPD_IPR (PCAT86)
WaitForClock = $F4A88

.scope WaitForClock

;; Also: UPD_10 (PCAT86)
Wait = $F4A8C

;; Also: UPD_90 (PCAT86)
Done = $F4A9C

.endscope


;; Interrupt $70: the clock's. It comes 1,024 times a second for <MarkLater> and <WaitForTime>, and once a day for the
;; alarm.
;; Keeps: AX, DS, DI
;; Also: RTC_INT (PCAT86)
ClockInterrupt = $F4A9F

.scope ClockInterrupt

;; Also: RTC_I_1 (PCAT86)
Look = $F4AA2

;; Also: RTC_I_5 (PCAT86)
TryAlarm = $F4AEB

;; Also: RTC_I_7 (PCAT86)
LookAgain = $F4AF9

;; Also: RTC_I_9 (PCAT86)
End = $F4AFB

.endscope


;; Interrupt 5: prints the screen's text. <PrintScreenState> is 1 meanwhile, 0 when it is done, and $FF after an error.
;; Keeps: all
;; Also: PRINT_SCREEN_1 (PCAT86)
PrintScreen = $F4B09

.scope PrintScreen

;; Also: PRI10 (PCAT86)
NextCharacter = $F4B44

;; Also: PRI20 (PCAT86)
HaveCharacter = $F4B52

;; Also: PRI70 (PCAT86)
Failed = $F4B81

;; Also: PRI80 (PCAT86)
NoPrinter = $F4B86

;; Also: PRI90 (PCAT86)
Done = $F4B8C

.endscope


;; Goes to a new line on the printer.
;; Keeps: CX
;; Also: CRLF (PCAT86)
PrintNewLine = $F4B92

;; Interrupt 8: the timer's, 18.2 times a second. It counts the ticks since midnight, turns the diskette drives' motors
;; off, and calls interrupt $1C for the programs.
;; Keeps: AX, DX, DS
;; Also: TIMER_INT_1 (PCAT86)
TimerInterrupt = $F4B9F

;; The part number of one of the two chips, and the copyright.
CompatibilityCopyright = $FE000

;; A parity error in the board's memory.
;; Also: D1 (PCAT86)
ParityCheck1Text = $FE020

;; A parity error in the memory on an adapter.
;; Also: D2 (PCAT86)
ParityCheck2Text = $FE030

;; In place of the address after a parity error, when it can't be found.
;; Also: D2A (PCAT86)
NoAddressText = $FE040

;; The address that the 80286's first jump goes to, and the PC's 8088's. It is also the first instruction of the tests.
;; Also: RESET (PCAT86)
OldStart = $FE05B

;; Also: E101 (PCAT86)
Error101Text = $FE05E

;; Also: E102 (PCAT86)
Error102Text = $FE077

;; Also: E103 (PCAT86)
Error103Text = $FE090

;; Also: E104 (PCAT86)
Error104Text = $FE0A9

;; Also: E105 (PCAT86)
Error105Text = $FE0C2

;; Also: E106 (PCAT86)
Error106Text = $FE0DB

;; Also: E107 (PCAT86)
Error107Text = $FE0F4

;; Also: E108 (PCAT86)
Error108Text = $FE10D

;; Also: E109 (PCAT86)
Error109Text = $FE126

;; Also: E161 (PCAT86)
Error161Text = $FE13F

;; Also: E162 (PCAT86)
Error162Text = $FE168

;; Also: E163 (PCAT86)
Error163Text = $FE191

;; Also: E164 (PCAT86)
Error164Text = $FE1B7

;; Also: E201 (PCAT86)
Error201Text = $FE1DB

;; Also: E202 (PCAT86)
Error202Text = $FE1EE

;; Also: E203 (PCAT86)
Error203Text = $FE209

;; Also: E301 (PCAT86)
Error301Text = $FE224

;; Also: E302 (PCAT86)
Error302Text = $FE239

;; After the errors that need not stop the system.
;; Also: F3D (PCAT86)
ResumeText = $FE25D

;; Where the PC's BIOS has <NmiInterrupt>, for programs that go there.
OldNmi = $FE2C3

;; Also: E303 (PCAT86)
Error303Text = $FE2C6

;; Also: E304 (PCAT86)
Error304Text = $FE2EA

;; Also: E401 (PCAT86)
Error401Text = $FE30E

;; Also: E501 (PCAT86)
Error501Text = $FE31E

;; Also: E601 (PCAT86)
Error601Text = $FE32E

;; Also: E602 (PCAT86)
Error602Text = $FE343

;; Also: F1780 (PCAT86)
Error1780Text = $FE364

;; Also: F1781 (PCAT86)
Error1781Text = $FE379

;; Also: F1782 (PCAT86)
Error1782Text = $FE38E

;; Also: F1790 (PCAT86)
Error1790Text = $FE3AC

;; Also: F1791 (PCAT86)
Error1791Text = $FE3BF

;; An adapter's ROM whose bytes don't add up to 0. Its address comes before.
;; Also: F3A (PCAT86)
RomErrorText = $FE3D2

;; After error 302.
;; Also: F3D1 (PCAT86)
UnlockText = $FE3DF

;; The types of fixed disks, from 1, by the numbers in the clock's memory. The size is that of the whole disk.
;; Also: FD_TBL (PCAT86)
DiskTypes = $FE401

;; Where the PC's BIOS has <BootServices>, for programs that go there.
OldBoot = $FE6F2

;; What function $C0 of <SystemServices> gives.
;; Also: CONF_TBL (PCAT86)
SystemDescription = $FE6F5

;; What the 8250's clock is divided by for each speed: 110, 150, 300, 600, 1200, 2400, 4800 and 9600 baud.
BaudDivisors = $FE729

;; Where the PC's BIOS has <SerialServices>, for programs that go there.
OldSerial = $FE739

;; Where the PC's BIOS has <KeyboardServices>, for programs that go there.
OldKeyboard = $FE82E

;; The scan codes of the shift and lock keys: Ins, Caps Lock, Num Lock, Scroll Lock, Alt, Ctrl, left Shift and right
;; Shift.
;; Also: K6 (PCAT86)
ShiftKeys = $FE87E

;; The bits of <ShiftKeys> in <ShiftState> and <ShiftKeysDown>.
;; Also: K7 (PCAT86)
ShiftBits = $FE886

;; What the keys with scan codes 1 to 58 are with Ctrl, and then, from 59 on, what F1 to F10, Num Lock, Scroll Lock and
;; the keypad give in place of a character, as Tab and the keypad's * do before, or $FF for nothing. The last two are
;; F11 and F12.
;; Also: K8 (PCAT86)
CtrlCharacters = $FE88E

;; What the keys with scan codes 1 to 58 are without Shift, or $FF for nothing, and then what F1 to F10 give in place of
;; a character. <KeypadScanCodes> goes on with scan code 71.
;; Also: K10 (PCAT86)
LowerCharacters = $FE8E6

;; What the keypad's keys give without Num Lock, and then the key beside the left Shift of a keyboard with 102 keys, F11
;; and F12.
;; Also: K15 (PCAT86)
KeypadScanCodes = $FE92C

;; Where the PC's BIOS has <KeyboardInterrupt>, for programs that go there.
OldKeyboardInterrupt = $FE987

;; What the keys with scan codes 1 to 58 are with Shift, or $FF for nothing. <ShiftScanCodes> and <KeypadCharacters> go
;; on with those from 59.
;; Also: K11 (PCAT86)
UpperCharacters = $FE98A

;; What F1 to F10 give with Shift in place of a character.
;; Also: K12 (PCAT86)
ShiftScanCodes = $FE9C4

;; What the keypad's keys are with Num Lock, and then the key beside the left Shift, F11 and F12 with Shift.
;; Also: K14 (PCAT86)
KeypadCharacters = $FE9D0

;; Where the PC's BIOS has <DisketteServices>, for programs that go there.
OldDiskette = $FEC59

;; Where the PC's BIOS has <DisketteInterrupt>, for programs that go there.
OldDisketteInterrupt = $FEF57

;; The parameters of a diskette drive, as the startup sets <DisketteTableVector>: those of a 1.2 MB diskette.
;; Also: DISK_BASE (PCAT86)
DisketteParameters = $FEFC7

;; Where the PC's BIOS has <PrinterServices>, for programs that go there.
OldPrinter = $FEFD2

;; The display's services by AH, as the PC has them. The BIOS itself uses <DisplayFunctions>.
OldDisplayFunctions = $FF045

;; Where the PC's BIOS has <DisplayServices>, for programs that go there.
OldDisplay = $FF065

;; The values of the 6845's 16 registers: for modes 0 and 1, for modes 2 and 3, for the graphics modes 4 to 6, and for
;; the monochrome adapter's mode 7. <ModeTableVector> has this table unless a program changes it.
;; Also: VIDEO_PARMS (PCAT86)
ModeTables = $FF0A4

;; The bytes of a page, for each two modes.
;; Also: M5 (PCAT86)
PageLengths = $FF0E4

;; The characters in a line, for each mode.
;; Also: M6 (PCAT86)
ModeColumns = $FF0EC

;; What goes into <ColorMode>, or <MonochromeMode>, for each mode: bit 0, 80 columns; 1, graphics; 2, no colors; 3, the
;; display on; 4, 640 dots; 5, the attribute's bit 7 blinks.
;; Also: M7 (PCAT86)
ModeRegisters = $FF0F4

;; Where the PC's BIOS has <ReadMemorySize>, for programs that go there.
OldMemorySize = $FF841

;; Where the PC's BIOS has <ReadEquipment>, for programs that go there.
OldEquipment = $FF84D

;; Where the PC's BIOS has <SystemServices>, for programs that go there.
OldSystem = $FF859

;; Characters 0 to 127, with 8 bytes each, a row each from the top. The diamond of April 1981, for which
;; `FIRST_FONT` is defined, has a stray dot below it.
;; Also: CRT_CHAR_GEN (PCTR83)
Font = $FFA6E

;; Where the PC's BIOS has <ClockServices>, for programs that go there.
OldClock = $FFE6E

;; Where the PC's BIOS has <TimerInterrupt>, for programs that go there.
OldTimer = $FFEA5

;; The offsets of the vectors of interrupts 8 to $1F, which are in <BIOS_SEGMENT>, or 0 where the BIOS has nothing.
;; Also: VECTOR_TABLE (PCAT86)
VectorTable = $FFEF3

;; The offsets of the vectors of interrupts $70 to $77, IRQ 8 to 15.
;; Also: SLAVE_VECTOR_TABLE (PCAT86)
SecondVectorTable = $FFF23

;; Where the PC's BIOS has the interrupt that does nothing.
OldReturn = $FFF53

;; Where the PC's BIOS has <PrintScreen>, for programs that go there.
OldPrintScreen = $FFF54

;; Ways to four of the BIOS's routines at addresses that are the same in all versions, three of them for calls from
;; another segment. IBM's listing has none of them, and nothing in the BIOS uses them.
FarSetUpDisks = $FFF5A

;; See <FarSetUpDisks>.
FarSetUpDiskettes = $FFF5E

;; See <FarSetUpDisks>.
FarMoveHead = $FFF62

;; See <FarSetUpDisks>. Goes on with a key as <KeyboardInterrupt> does.
GoToHandleKey = $FFF66

;; The first instruction after a reset, where the 80286 starts.
;; Also: P_O_R (PCAT86)
PowerOn = $FFFF0

;; The date of the BIOS.
ReleaseDate = $FFFF5

;; What the machine is, for programs.
ModelByte = $FFFFE

;; Makes the sum of the ROM's bytes 0, with Cassette BASIC's among them.
RomChecksum = $FFFFF

