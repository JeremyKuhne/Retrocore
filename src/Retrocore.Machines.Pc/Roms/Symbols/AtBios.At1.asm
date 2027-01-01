; rom: $F0000-$FFFFF sha256=4e4fb8c315fbdd06576328f7b3e3dff005c0ce09e5e95e6de3fc83c874624edc
; gap: $F6000-$FDFFF
; data: $F0000-$F002B
; data: $F0158-$F016D
; data: $F05DE-$F05E5
; data: $F1F68-$F1FEF
; data: $F205F-$F20A4
; data: $F2AC2-$F2AEB
; data: $F2F60-$F2F68
; data: $F2FC1-$F2FC7
; data: $F31DD-$F3200
; data: $F35DD-$F3604
; data: $F3DB4-$F3DBB
; data: $F4283-$F4388
; data: $F4752-$FE05A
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
; port: Timer0
; port: Timer1
; port: Timer2
; port: TimerControl
; number: ClockAlarmHours
; number: ClockHours
; number: ClockMinutes
; number: ClockMonth
; number: ClockSeconds
; number: ClockStatusA
; number: ClockStatusB
; number: ClockStatusD
; number: CmosAddedMemory
; number: CmosAddedMemoryHigh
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
; number: CmosMemoryInfo
; number: CmosShutdown
;; The names of the PC AT's BIOS of January 10, 1984, $F0000-$FFFFF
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

;; The segment of the stack that the startup and the start of the system use.
;; Also: STACK (PCAT86)
STARTUP_STACK = 48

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

;; The segment of <PrintScreenState>.
;; Also: XXDATA (PCAT84)
PRINT_SCREEN_DATA = 80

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

;; 1 while the screen is being printed, and $FF after an error, in segment <PRINT_SCREEN_DATA>.
;; Also: STATUS_BYTE (PCAT86)
PrintScreenState = $00

;; The first port of each of up to four serial adapters, a word each, or 0.
;; Also: RS232_BASE (PCAT86)
SerialPorts = $00

;; The alarm's seconds.
;; Also: CMOS_SEC_ALARM (PCAT86)
ClockAlarmSeconds = $01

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

;; The alarm's hours.
;; Also: CMOS_HR_ALARM (PCAT86)
ClockAlarmHours = $05

;; In a descriptor: what the segment is, as <DATA_ACCESS>.
;; Also: DATA_ACC_RIGHTS (PCAT86)
DescriptorAccess = $05

;; Channel 2's count, less 1.
DmaCount2 = $05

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

;; Which interrupts came, in bits 4 to 7. Reading it clears them.
;; Also: CMOS_REG_C (PCAT86)
ClockStatusC = $0C

;; Any write makes the next byte of an address or count the low one.
DmaByteOrder = $0C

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

;; The part numbers and the copyright, each character twice, so that each of the two ROMs has them in full.
Copyright = $F0000

;; Loads a program that the factory's device sends in place of a keyboard, and runs it: two bytes with its length, the
;; low one first, and the program, to <FactoryProgram>.
;; Also: MFG_BOOT (PCAT86)
RunFactoryProgram = $F002C

.scope RunFactoryProgram

;; Also: MFG_B (PCAT84)
NextVector = $F0041

;; Also: MFG_C (PCAT84)
NextSecondVector = $F0055

;; Also: MFG_1 (PCAT84)
NextFactoryByte = $F008B

.endscope


;; Waits for a byte from the factory's device, up to CX times.
;; Out: AL = the byte, or what was there before, CX = changed
;; Also: MFG_2 (PCAT84)
ReadFactoryByte = $F009D

;; Starts the machine: the 80286 comes here from <PowerOn>, and so does Ctrl, Alt and Del. There is no stack yet. A
;; fault that a test finds before the display and the speaker work halts the machine. Each test writes its number to
;; <Checkpoint> first, for a card with lights.
;;
;; This part tests the flags.
;; Also: START_1 (PCAT86)
TestProcessor = $F00A6

.scope TestProcessor

;; Also: ERR02 (PCAT86)
Halt = $F00D6

.endscope


;; Finds out why the 80286 was reset, as only a reset ends its protected mode. After the power came on, all the tests
;; follow. Otherwise the clock's memory has in <CmosShutdown> which place of <AfterShutdown> to go on at.
;; Also: C7A (PCAT86)
ResumeAfterReset = $F00D9

;; Where to go on after a reset, by the number in <CmosShutdown>.
;;
;; - 0: an ordinary start.
;; - 1: the size of the memory is known.
;; - 2 and 3: the test of the memory ended, or failed.
;; - 4: start the system from a disk.
;; - 5: a program's own place, at <FarPointer>, with the keyboard's byte read and its interrupt ended.
;; - 6, 7 and 8: a test of the protected mode ended, failed, or failed in <SizeMemory>.
;; - 9: <MoveBlock> is done.
;; - 10: a program's own place, as for 5, without the keyboard's byte and the end of an interrupt.
;; Also: BRANCH (PCAT86)
AfterShutdown = $F0158

;; Shutdown 0: starts over, with all the tests.
;; Also: SHUT0 (PCAT84)
ToRegisterTest = $F016E

;; Shutdown 5: ends the keyboard's interrupt, and goes on where <FarPointer> says.
;; Also: SHUT5 (PCAT86)
ResumeProgramAfterInterrupt = $F0171

.scope ResumeProgramAfterInterrupt

;; Also: SHUT5B (PCAT84)
HaveByte = $F0179

.endscope


;; Shutdown 10: goes on where <FarPointer> says.
;; Also: SHUTA (PCAT86)
ResumeProgram = $F017D

;; Passes all ones through every register, and then all zeros. CS is left out.
;; Also: C7 (PCAT84)
TestRegisters = $F0181

.scope TestRegisters

;; Also: C8 (PCAT86)
WriteRegisters = $F018B

;; Also: C9 (PCAT86)
CheckZeros = $F01A8

;; Also: ERR01 (PCAT86)
Halt = $F01AC

.endscope


;; Turns off what might disturb the tests, and adds up the bytes of the ROMs.
;; Also: C10A (PCAT86)
TestRom = $F01AD

.scope TestRom

;; Also: SFT_RST (PCAT84)
DisplaysDone = $F01E6

;; Also: C10 (PCAT86)
ShutdownByteGood = $F020F

;; Also: C11 (PCAT86)
HaveSum = $F0222

.endscope


;; Tests the timer's counter 1, which asks for the memory's refresh: that each bit of its count is 1 at some time, and 0
;; at some time.
TestTimer1 = $F0225

.scope TestTimer1

;; Also: C12 (PCAT86)
WaitForOnes = $F0242

;; Also: C13 (PCAT86)
AllOnes = $F0258

;; Also: C14 (PCAT86)
WaitForZeros = $F0264

.endscope


;; Tests the first DMA controller: writes $FFFF, 0, $5555 and $AAAA to the addresses and counts of its four channels,
;; and reads them back.
;; Also: C15 (PCAT86)
TestDma = $F027B

;; Tests the second DMA controller, as <TestDma> does the first. Its registers are two ports apart.
;; Also: C20 (PCAT86)
TestSecondDma = $F02C2

;; Starts the refresh of the memory and the DMA controllers.
StartRefresh = $F0302

;; Tests the page registers, from <DmaPage2> to the one before <RefreshPage>, with 255 rounds of values, each 1 higher
;; than the last round's, and then <RefreshPage> with $CC, $33 and 0.
TestPageRegisters = $F0337

.scope TestPageRegisters

;; Also: C26 (PCAT86)
Halt = $F0389

.endscope


;; Sees that the memory's refresh comes: its bit in <BoardControl> has to become 1, and then 0.
;; Also: C27 (PCAT86)
TestRefresh = $F038A

;; Has the keyboard's controller test itself, reads its inputs, and gives it its command byte. There is still no stack,
;; so SP is set to a word in the ROM that has the address to return to, before each jump to <SendToController> or
;; <WaitForController>.
TestKeyboardController = $F03A2

.scope TestKeyboardController

;; Also: TST1 (PCAT86)
Empty = $F03A8

;; Also: TST2 (PCAT86)
NoByte = $F03B3

;; Also: ERR0 (PCAT86)
Halt = $F03BA

;; Also: TST4 (PCAT86)
SelfTest = $F03BB

;; Also: TST4_B (PCAT86)
TestSent = $F03C7

;; Also: TST4_A (PCAT86)
WaitForResult = $F03CD

;; Also: TST4_C (PCAT86)
HaveResult = $F03D3

;; Also: TST4_D (PCAT86)
CommandSent = $F03F7

;; Also: TST4_D1 (PCAT86)
WriteCommandByte = $F03FE

.endscope


;; Sends a command to the keyboard's controller, and waits until it has taken it.
;; In: AL = the command
;; Out: zero = set when it was taken, CX = 0 if it wasn't, interrupt = clear
;; Also: C8042 (PCAT86)
SendToController = $F0405

;; Waits for a byte from the keyboard's controller.
;; Out: zero = clear when there is one, AL = <KeyboardController>, BL and CX = changed
;; Also: OBF_42 (PCAT86)
WaitForController = $F0411

;; Tests the first 64K of memory. After a warm start it only clears them.
;; Also: E30A (PCAT86)
TestLowMemory = $F0422

;; Shows that the first 64K of memory are bad, though there is no memory for a stack or for the display's services:
;; `000000 xxxx 201`, where the four digits are the bits that were wrong. Writes it for both of IBM's first displays. An
;; adapter with a ROM of its own gets nothing.
;; In: BX = the bits that were wrong
;; Also: C31 (PCAT86)
ShowLowMemoryError = $F045B

.scope ShowLowMemoryError

;; Also: M1 (PCAT86)
LookForRom = $F0466

;; Also: Z_2 (PCAT86)
SetCrtc = $F0496

;; Also: M10 (PCAT86)
NextRegister = $F049B

;; Also: Z_3 (PCAT86)
ClearDisplays = $F04BB

;; Also: Z_0 (PCAT86)
NextDisplay = $F04F3

;; Also: Z (PCAT86)
NextZero = $F04FA

;; Also: Z_1 (PCAT86)
ShowBits = $F0511

;; Also: Z1 (PCAT86)
ShowDigit2 = $F0526

;; Also: Z2 (PCAT86)
ShowDigit3 = $F0530

;; Also: Z3 (PCAT86)
ShowDigit4 = $F053C

.endscope


;; Shows a hexadecimal digit on both displays.
;; In: AL = the digit, 0 to 15, DS and ES = the displays' memory, DI = the place
;; Out: DI = the next place
;; Also: PR (PCAT86)
ShowErrorDigit = $F0543

;; Shows ` 201` on both displays, the end of <ShowLowMemoryError>.
;; In: DS and ES = the displays' memory, DI = the place
;; Also: Z4 (PCAT86)
ShowLowMemoryNumber = $F0551

;; Writes and reads the first word of memory for ever, for a technician's instruments. <Checkpoint> has $DD, then the
;; high byte of the wrong bits, and then the low one.
;; Also: C31_0 (PCAT86)
SignalLowMemoryError = $F0573

.scope SignalLowMemoryError

;; Also: C31_A (PCAT86)
Signal1 = $F057B

;; Also: C31_B (PCAT86)
Signal2 = $F058A

;; Also: C31_C (PCAT86)
Signal3 = $F0590

;; Also: C31_D (PCAT86)
Signal4 = $F0596

;; Also: C31_E (PCAT86)
Signal5 = $F059C

;; Also: C31_G (PCAT86)
Bits1 = $F05A6

;; Also: C31_H (PCAT86)
Bits2 = $F05AF

;; Also: C31_I (PCAT86)
Bits3 = $F05B5

;; Also: C31_K (PCAT86)
LowBits1 = $F05C2

;; Also: C31_L (PCAT86)
LowBits2 = $F05CA

;; Also: C31_M (PCAT86)
LowBits3 = $F05D0

;; Also: C31_N (PCAT86)
LowBits4 = $F05D6

.endscope


;; Where <ShowErrorDigit> returns to in <ShowLowMemoryError>: this and the three words below.
;; Also: Z1_0 (PCAT86)
ShowDigit2Return = $F05DE

;; After the second digit.
;; Also: Z2_0 (PCAT86)
ShowDigit3Return = $F05E0

;; After the third.
;; Also: Z3_0 (PCAT86)
ShowDigit4Return = $F05E2

;; After the fourth.
;; Also: Z4_0 (PCAT86)
ShowErrorReturn = $F05E4

;; Clears the first 64K after a warm start, whose mark it keeps.
;; In: CX = $8000 words, AX = 0, ES:DI = 0, BX = the mark
;; Also: CLR_STG (PCAT86)
ClearLowMemory = $F05E6

;; Sets up a stack, and keeps what <TestKeyboardController> read of the switches and jumpers.
;; Also: C33 (PCAT86)
SetUpStack = $F05F1

;; Tests that the 80286 isn't in protected mode, and that the registers for its tables of descriptors and of interrupts
;; keep what is written. Tests the two flags for the direction and the interrupts too.
TestProtectedRegisters = $F060D

;; A fault of the 80286 that has no message.
;; Also: ERR_PROT (PCAT86)
HaltProtected = $F064C

;; Writes a pattern to the two registers, reads both back, and halts if they differ.
;; In: AX = the pattern, ES = the segment of <TestIdt>, DS = the same
;; Keeps: AX
;; Also: WRT_PAT (PCAT86)
CheckTablePointers = $F064F

;; Sets up both interrupt controllers, with all their interrupts held off, points 120 vectors at <UnexpectedInterrupt>,
;; and those from $10 to $1F at the services.
;; Also: C37A (PCAT86)
StartInterrupts = $F0689

;; Checks the clock's battery and the sum of the machine's settings, and keeps what is wrong in <CmosDiagnostics>.
CheckSettings = $F06F3

.scope CheckSettings

;; Also: CMOS1A (PCAT86)
BatteryDead = $F0715

;; Also: CMOS1 (PCAT86)
BatteryGood = $F0733

;; Also: CMOS1_A (PCAT86)
Clear = $F0752

;; Also: CMOS1_B (PCAT86)
Write = $F0754

;; Also: CMOS2 (PCAT86)
NextByte = $F075E

;; Also: CMOS3 (PCAT86)
BadSum = $F078A

;; Also: CMOS4 (PCAT86)
SettingsChecked = $F07A1

.endscope


;; Finds out how much memory there is, in blocks of 64K, and clears it. For the memory above the first megabyte this
;; takes the protected mode, so the 80286 is reset at the end, and goes on at <ChooseDisplay>.
SizeMemory = $F07A1

.scope SizeMemory

;; Also: SHUT_8 (PCAT86)
FailProtected = $F07EA

;; Also: SHUT8 (PCAT86)
HaltAfterFailure = $F07F7

;; Also: VIR_OK (PCAT86)
InProtectedMode = $F07FA

;; Also: NOT_DONE (PCAT86)
NextBlock = $F0817

;; Also: NOT_FIN (PCAT86)
BlockGood = $F0824

.endscope


;; Finds out whether there are 64K of memory at ES, and clears them. At the first block without any it keeps the size.
;; In: ES = the block, BX = the kilobytes below it, DS = <GDT_SELECTOR>
;; Out: zero = set when there is, DS = <DATA_SELECTOR> if not
;; Keeps: BX
;; Also: HOW_BIG (PCAT86)
CheckBlock = $F0838

.scope CheckBlock

;; Also: HOW_BIG_2 (PCAT86)
Clear = $F0883

.endscope


;; Keeps the size of the memory from address 0, and whether it is more than 512K.
;; In: BX = the kilobytes
;; Out: DS = <DATA_SELECTOR>
;; Keeps: BX, FLAGS
;; Also: HOW_BIG_END (PCAT86)
KeepMemorySize = $F088B

;; Goes on from $100000 to $FDFFFF.
;; Also: DONE (PCAT86)
SizeAddedMemory = $F08B7

.scope SizeAddedMemory

;; Also: NOT_DONE1 (PCAT86)
NextBlock = $F08CD

;; Also: DONEA (PCAT86)
BlockGood = $F08DA

;; Also: NOT_END_BASE (PCAT84)
NextOne = $F08E1

.endscope


;; Finds out whether there are 64K of memory at ES, as <CheckBlock> does.
;; In: ES = the block, BX = the kilobytes below it, from the first megabyte, DS = <GDT_SELECTOR>
;; Out: zero = set when there is
;; Keeps: BX
;; Also: HOW_BIG1 (PCAT86)
CheckAddedBlock = $F08EE

.scope CheckAddedBlock

;; Also: HOW_BIG_2A (PCAT86)
Clear = $F092B

.endscope


;; Keeps the size of the memory above the first megabyte.
;; In: BX = the kilobytes
;; Keeps: BX
;; Also: HOW_BIG_END1 (PCAT86)
KeepAddedMemorySize = $F0933

;; Tests that address lines 19 to 23 work: a word of 0 at each of their addresses has to leave the $FFFF at address 0.
;; Also: DONE1 (PCAT86)
TestAddressLines = $F094E

;; Writes a word at a segment, and reads address 0.
;; In: <ES_SELECTOR>'s descriptor = the segment, DX = the word, DS = <GDT_SELECTOR>
;; Also: SD0 (PCAT86)
CheckAddressLine = $F098A

.scope CheckAddressLine

;; Also: SD1 (PCAT86)
Good = $F09A8

;; Also: SD2 (PCAT86)
Done = $F09A9

.endscope


;; Shutdown 1, after <SizeMemory>. Finds out what display to use: the settings say it, and have to agree with the switch
;; on the board and with the adapters' ROMs. If they don't, an adapter's ROM counts, and without one the switch.
;; Also: SHUT1 (PCAT86)
ChooseDisplay = $F09B0

.scope ChooseDisplay

;; Also: M_OK (PCAT86)
SettingsGood = $F09D0

.endscope


;; Looks for a ROM of a display adapter, from $C0000 to $C7800.
;; Out: zero = set when there is one, CX = its segment, or $C800
;; Keeps: AX, DX, SI, DI, DS
;; Also: CHK_VIDEO (PCAT86)
FindDisplayRom = $F09FB

.scope FindDisplayRom

;; Also: CHK_VIDEO1 (PCAT86)
Look = $F09FE

;; Also: CHK_VIDEO2 (PCAT86)
Done = $F0A19

;; Also: MOS_OK_1 (PCAT86)
HasDisplay = $F0A1A

;; Also: MOS_OK_2 (PCAT86)
SwitchForColor = $F0A33

;; Also: MOS_OK (PCAT86)
Agrees = $F0A3B

;; Also: BAD_MOS (PCAT86)
BadSettings = $F0A46

;; Also: BAD_MOS1 (PCAT86)
Guess = $F0A60

;; Also: NORMAL_CONFIG (PCAT86)
KeepEquipment = $F0A72

;; Also: NORM1 (PCAT86)
NoFactory = $F0A7B

;; Also: TST6 (PCAT86)
WaitForByte = $F0A99

.endscope


;; Sets up both of IBM's first displays, and tests the one to use: its memory, and that two status bits come and go.
;; Also: E6 (PCAT86)
TestDisplay = $F0AB4

;; Looks for ROMs on display adapters, from $C0000 to $C7FFF, and lets each set itself up.
;; Also: E18_1 (PCAT86)
StartDisplayRoms = $F0B68

;; The display failed: a long beep and two short ones. Tries the other of IBM's first displays then.
;; Also: E17 (PCAT86)
ReportDisplayError = $F0B92

.scope ReportDisplayError

;; Also: E19 (PCAT86)
TryOther = $F0BAE

;; Also: TRY_COLOR (PCAT86)
TryColor = $F0BE9

.endscope


;; Tests that both interrupt controllers' masks keep what is written, and that no interrupt comes while all are held
;; off.
;;
;; From here on, what a test finds wrong shows as a message with IBM's number for the error, and BP keeps the last one's
;; offset.
;; Also: POST2 (PCAT86), C21 (PCAT86)
TestInterruptControllers = $F0C3F

;; Tests that the board makes two writes of one of a word, with two of the page registers.
;; Also: D7 (PCAT86)
TestWordOutput = $F0C93

;; Tests that nothing raises the interrupt that can't be masked, which here is let through for a moment. Its vector
;; isn't <NmiInterrupt>'s yet, so that the test sees none.
;; Also: D7_A (PCAT86)
TestNmi = $F0CAE

.scope TestNmi

;; Also: D7_B (PCAT84)
Wait = $F0CB9

.endscope


;; Tests that the timer's counter 2 keeps the count that is written, while its gate holds it.
;; Also: D7_C (PCAT86)
TestTimer2 = $F0CCE

;; Tests that the timer's counter 0 interrupts, and neither too early nor too late.
;; Also: D7_D (PCAT86)
TestTimer0 = $F0D01

.scope TestTimer0

;; Also: D8_A (PCAT86)
WrongSpeed = $F0D26

;; Also: D11 (PCAT84)
WaitForSecond = $F0D50

.endscope


;; Tests all of the memory but the first 64K, in protected mode, and shows how far it is. A warm start leaves this out.
;;
;; The memory to test is what <SizeMemory> found, or what the settings say if that is more, so that memory that has
;; failed altogether is told of.
TestMemory = $F0D86

.scope TestMemory

;; Also: E20B0 (PCAT86)
SettingsGood = $F0E0C

;; Also: E20B1 (PCAT86)
CompareWithSettings = $F0E40

;; Also: NO_640 (PCAT86)
KeepCounts = $F0E5F

;; Also: SET_MEM1 (PCAT86)
TakeLarger = $F0EA1

;; Also: SET_MEM (PCAT86)
AddIt = $F0EA7

.endscope


;; The first pass: tests each block of 64K, and leaves the kilobytes below it in its first word.
;; Also: E21 (PCAT86)
TestNextBlock = $F0EF8

.scope TestNextBlock

;; Also: E12_A (PCAT84)
Check640K = $F0F35

;; Also: E12_B (PCAT84)
Check512K = $F0F43

;; Also: E12_C (PCAT84)
GoAboveMegabyte = $F0F4A

;; Also: NEXT1 (PCAT84)
CheckLast = $F0F54

;; Also: NEXT (PCAT86)
TestIt = $F0F63

;; Also: N1 (PCAT86)
Good = $F0F7C

.endscope


;; Shows how many kilobytes have been tested.
;; Also: PRT_SIZ (PCAT84)
ShowTested = $F0F86

.scope ShowTested

;; Also: DECIMAL_LOOP (PCAT84)
NextDigit = $F0F8F

;; Also: PRT_DEC_LOOP (PCAT84)
ShowDigit = $F0F9C

;; Also: KB_LOOP (PCAT84)
ShowText = $F0FA9

;; Also: KB_LOOP1 (PCAT84)
Shown = $F0FBC

;; Also: KB_LOOP2 (PCAT84)
GoOn = $F0FC3

.endscope


;; The second pass: reads the word that each block got, which tells whether two blocks are one memory, and clears it.
;; Also: KB_LOOP3 (PCAT86)
TestAddresses = $F0FC8

.scope TestAddresses

;; Also: E21_A (PCAT86)
NextBlock = $F0FF9

;; Also: NEXT_A1 (PCAT84)
Check512K = $F101A

;; Also: NEXT_A2 (PCAT86)
GoAboveMegabyte = $F1022

;; Also: NEXT_A (PCAT86)
ReadIt = $F102C

;; Also: NEXT_B (PCAT84)
ReadWord = $F103D

Wait = $F1050

;; Also: DEC_LOOP (PCAT84)
NextDigit = $F106C

;; Also: PRT_DEC (PCAT86)
ShowDigit = $F1079

;; Also: KB_LOOP_1 (PCAT84)
ShowText = $F1086

;; Also: KB_LOOP_2 (PCAT84)
GoOn = $F10B0

;; Also: KB_LOOP_3 (PCAT86)
Done = $F10B5

.endscope


;; Keeps what is wrong with the memory in page registers, takes the size to be what was good, and resets the 80286.
;; <Checkpoint> says which test it was.
;; In: AX = the bits that were wrong, or what the word was, SI = the offset, the stack = the blocks left and the
;;     kilobytes, but not from the last look for parity errors
;; Also: E21A (PCAT86)
KeepMemoryError = $F10BC

.scope KeepMemoryError

Above512K = $F1117

;; Also: M2 (PCAT84)
KeepAdded = $F111F

;; Also: M3 (PCAT84)
KeepBase = $F113A

.endscope


;; Shutdown 3: shows where the memory is bad and the bits that were wrong, or for 203 the word, as `aaaaaa bbbb 20x`.
;; The message is error 203 when two blocks are one memory, 202 when a block's own address lines failed, and 201
;; otherwise.
;; Also: SHUT3 (PCAT86)
ReportMemoryError = $F114A

.scope ReportMemoryError

;; Also: ERR2 (PCAT86)
Show = $F1194

.endscope


;; Shutdown 2, after <TestMemory>.
;; Also: SHUT2 (PCAT86), NMI_M2 (PCAT86)
EndMemoryTest = $F1197

;; Shutdown 7: a test of the protected mode failed, error 104, or, if <Checkpoint> is $35, the memory of the first
;; megabyte showed again above it, error 109.
;; Also: SHUT7 (PCAT86)
ReportProtectedError = $F119A

.scope ReportProtectedError

;; Also: SHUT7A (PCAT86)
Protected = $F11A6

;; Also: SHUT7B (PCAT86)
LowMemoryAgain = $F11B4

.endscope


;; Shutdown 6, after <TestProtectedMode>: clears the variables and page registers that the tests used.
;; Also: SHUT6 (PCAT86)
ClearCheckResults = $F11BC

.scope ClearCheckResults

;; Also: CLR_LOOP (PCAT86)
Clear = $F11CA

;; Also: F7_A (PCAT86)
NotFactory = $F11DE

.endscope


;; Tests the keyboard: the line of its clock, its own test, and that no key is stuck. The factory's machines have none.
;; Also: F7_B (PCAT86)
TestKeyboard = $F11E8

.scope TestKeyboard

;; Also: LOOP1 (PCAT86)
WaitForFirst = $F1203

;; Also: G11 (PCAT86)
ResetIt = $F122C

.endscope


;; Sets the interrupts' vectors that the tests used to the services, and lets the keyboard work.
;; Also: F7 (PCAT86)
StartVectors = $F1290

.scope StartVectors

;; Also: F7A1 (PCAT86)
NextSecond = $F12CA

;; Also: F7A2 (PCAT86)
ClearVector = $F12EB

;; Also: F9_A (PCAT86)
WaitForReset = $F131A

.endscope


;; Tests the first diskette drive, if there is one: the controller's reset, and that the head goes to track 1 and to
;; track 34. The factory's machines don't.
;; Also: F9A (PCAT86)
TestDiskette = $F131F

;; Sets up the keyboard's buffer and the times to wait for printers and serial adapters, and lets the timer interrupt.
;; Also: F15 (PCAT86)
StartBuffers = $F137F

;; Shows what was found wrong with the settings: errors 161 to 164. Sees whether the clock goes: an update of its time
;; has to begin and to end.
;; Also: B1_OK (PCAT86)
ReportSettings = $F13BB

.scope ReportSettings

;; Also: B2_OK (PCAT84)
BadSettings = $F13D4

;; Also: C_OK (PCAT86)
TestClock = $F13DD

;; Also: D_OK (PCAT86)
WaitAgain = $F13DF

;; Also: E_OK (PCAT86)
WaitForUpdate = $F13E1

;; Also: F_OK (PCAT86)
ClockError = $F13F3

;; Also: G_OK (PCAT86)
UpdateBegan = $F1412

;; Also: I_OK (PCAT86)
WaitForEnd = $F1415

;; Also: H_OK (PCAT86)
CheckMemorySize = $F1423

.endscope


;; Shows that the display failed, which <ReportDisplayError> knew: error 401 or 501.
;; Also: H_OK1A (PCAT86)
ReportDisplay = $F1435

.scope ReportDisplay

;; Also: H_OK1B (PCAT86)
Show = $F1449

.endscope


;; Looks for the fixed disks' part of the adapter, whose registers keep $55 and $AA, or stay busy without data. Without
;; it there is no message.
;; Also: J_OK (PCAT86)
TestDiskAdapter = $F144C

.scope TestDiskAdapter

;; Also: J_OK1 (PCAT86)
WaitWhileBusy = $F1453

;; Also: J_OK2 (PCAT86)
TestRegister = $F1465

;; Also: J_OK3 (PCAT86)
Found = $F147C

.endscope


;; Sets up the fixed disks if the settings are good and have any.
;; Also: F15C (PCAT86)
StartDisks = $F1497

;; Looks for ROMs on adapters, from $C8000 to $DFFFF, and lets each set itself up.
;; Also: ROM_SCAN1 (PCAT86), ROM_SCAN (PCAT86)
StartRoms = $F14B6

.scope StartRoms

;; Also: ROM_SCAN2 (PCAT86)
NextRom = $F14CE

;; Also: NEXT_ROM (PCAT86)
Skip = $F14E1

;; Also: ARE_WE_DONE (PCAT86)
IsLast = $F14E5

;; Also: KEY1 (PCAT86)
KeyboardLocked = $F14F7

.endscope


;; Finds the printer adapters, which keep a byte that is written, and the serial adapters, whose 8250s have five bits
;; that are 0.
;; Also: KEY10 (PCAT86)
FindPorts = $F1502

;; Clears the state of the keys, and lets the keyboard interrupt.
;; Also: K_OK (PCAT84)
StartKeyboard = $F1553

;; Beeps twice, and waits for F1 after an error.
;; Also: ERR_WAIT (PCAT86)
WaitForF1 = $F1579

.scope WaitForF1

;; Also: ERR_WAIT2 (PCAT86)
ShowResume = $F1591

;; Also: ERR_WAIT1 (PCAT86)
WaitForKey = $F159A

.endscope


;; Starts the tests again on the factory's machines. Otherwise it beeps once, clears the screen and what the tests used,
;; and starts the system.
;; Also: F15A_0 (PCAT86)
EndTests = $F15A7

.scope EndTests

;; Also: F20_A (PCAT86)
ClearNext = $F15CF

;; Also: NO_287 (PCAT86)
CompareSettings = $F162B

;; Also: END_287 (PCAT86)
LastRom = $F1639

.endscope


;; Shutdown 4: starts the system from a disk.
;; Also: SHUT4 (PCAT86)
StartSystem = $F169B

;; Adds up the bytes of a ROM of 64K.
;; In: DS = the ROM's segment, BX = where to start
;; Out: zero = set when the sum is 0, CX = 0, BX = after the ROM
;; Also: ROM_CHECKSUM (PCAT86)
ChecksumRom = $F16AD

;; Adds up bytes, as <ChecksumRom> does.
;; In: DS:BX = the bytes, CX = their number
;; Out: zero = set when the sum is 0, CX = 0, BX = after them
;; Also: ROM_CHECKSUM_CNT (PCAT86)
ChecksumBytes = $F16AF

.scope ChecksumBytes

;; Also: ROM_L (PCAT86)
Next = $F16B1

.endscope


;; The timer's interrupt in the factory's tests: turns a light on or off, which hangs on bit 6 of <Checkpoint>.
;; Also: BLINK_INT (PCAT86)
BlinkInterrupt = $F16B9

;; Checks the sum of an adapter's ROM, and calls its fourth byte, which is after its two marks and its length.
;; In: DS = the ROM's segment, DX = the same, BX = 0
;; Out: DX = the segment after the ROM
;; Also: ROM_CHECK (PCAT86)
StartRom = $F16D0

.scope StartRom

;; Also: ROM_CHECK_1 (PCAT86)
Good = $F16F4

;; Also: ROM_CHECK_END (PCAT86)
Done = $F1707

.endscope


;; Shows a byte as two hexadecimal digits.
;; In: AL = the byte
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XPC_BYTE (PCAT86)
PrintByte = $F1708

;; Shows a hexadecimal digit.
;; In: AL = the digit, 0 to 15
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XLAT_PR (PCAT86)
PrintDigit = $F1713

;; Shows a character on the page that shows, which is page 0 in the tests.
;; In: AL = the character
;; Out: AH = <DisplayMode>, BH = 0
;; Also: PRT_HEX (PCAT86)
PrintCharacter = $F1719

;; Shows a character in protected mode, where interrupt $10 doesn't work: writes it to the memory of all displays that
;; there may be, wherever the display's page starts.
;; In: AL = the character, DI = the place on the screen, from 0
;; Keeps: AX, BX, CX, DX, DI, ES
;; Also: PROT_PRT_HEX (PCAT86)
PrintProtected = $F1720

;; Writes a character to one display's memory.
;; In: AL = the character, DS = the memory's selector, DI = the place on the screen, from 0
;; Keeps: DI
;; Also: PROT_PRT (PCAT84)
PrintAt = $F1745

;; Resets the 80286 by the keyboard's controller. It starts at <PowerOn> again, and <ResumeAfterReset> sees why.
;; Also: PROC_SHUTDOWN (PCAT86)
ResetProcessor = $F174C

.scope ResetProcessor

;; Also: PROC_S (PCAT86)
Halt = $F1750

.endscope


;; Shows a message of an error, and halts if the machine has no diskette drive, as only the factory's machines haven't.
;; In: SI = the message, in the BIOS's segment
;; Out: BP = bits 0 to 13 of the first message's offset, for <WaitForF1>, with bits 14 and 15 as they were, or in the
;;     version of 1984 the last message's offset
;; Also: E_MSG (PCAT86)
ShowError = $F1753

;; Halts, with <FactoryErrors> at the port for the lights.
;; Also: MFG_HALT (PCAT86)
HaltFactoryTest = $F1763

.scope HaltFactoryTest

;; Also: NOT_ON (PCAT84)
Done = $F176A

.endscope


;; Shows a message, up to its <LINE_FEED>.
;; In: SI = the message, in the BIOS's segment
;; Also: P_MSG (PCAT86)
PrintMessage = $F176C

;; Beeps to tell of a fault, or that the startup's tests are over.
;; In: DH = the number of long beeps, DL = the number of short ones
;; Keeps: DS, FLAGS
;; Also: ERR_BEEP (PCAT86)
ErrorBeeps = $F177A

.scope ErrorBeeps

;; Also: G1 (PCAT86)
LongBeep = $F1784

;; Also: G4 (PCAT86)
WaitAfterShort = $F179D

;; Also: G5 (PCAT86)
Wait = $F17A3

.endscope


;; Sounds the speaker for a time.
;; In: BL = how many times 1/64 second, CX = what divides the timer's 1,193,182 Hz. In the version of 1984 BL counts
;;     rounds of 65,536 loops, and the tone is always the same
;; Out: BL = 0, CX = 0, AX = changed
;; Also: BEEP (PCAT86)
Beep = $F17AA

;; Has the keyboard test itself, and reads what it answers.
;; Out: BL = the scan code, <KEYBOARD_WELL> from one that is well, but nothing of use if the keyboard didn't acknowledge
;;     the reset, CX = 0 if none came
;; Also: KBD_RESET (PCAT86)
ResetKeyboard = $F17D2

.scope ResetKeyboard

Wait = $F17EB

.endscope


;; Points DS at the BIOS's variables.
;; Out: DS = <BIOS_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, ES, FLAGS
;; Also: DDS (PCAT86)
SetDataSegment = $F17FD

;; An interrupt that nothing takes: keeps which it was, and holds it off from now on if a device raised it. The tests
;; see by it that an interrupt came.
;; Keeps: AX, BX, DS
UnexpectedInterrupt = $F1805

.scope UnexpectedInterrupt

;; Also: HW_INT (PCAT86)
FromDevice = $F181F

;; Also: NOT_SEC (PCAT86)
FromFirst = $F183B

;; Also: SET_INTR_FLAG (PCAT86)
KeepIt = $F1849

;; Also: DUMMY_RETURN_1 (PCAT86)
Return = $F1851

.endscope


;; Interrupt $75, from the 80287: goes on as interrupt 2, which was the 8087's on a PC.
;; Keeps: AX
;; Also: INT_287 (PCAT86)
MathInterrupt = $F1852

;; Interrupt $71, on the pin that was number 2 of the PC's only controller: ends the second controller's part, and goes
;; on as that interrupt, $0A.
;; Keeps: AX
;; Also: RE_DIRECT (PCAT86)
RedirectInterrupt = $F1861

;; Shows a segment's address, as `xxxx0 `.
;; In: DX = the segment
;; Also: PRT_SEG (PCAT86)
PrintSegment = $F186A

;; Interrupt 0 and the ones up to 31 are the 80286's own. Those that it doesn't make have a gate too. This is a division
;; by 0.
;; Also: EXC_00 (PCAT86)
Exception0 = $F187F

;; Exception 1: a single step.
;; Also: EXC_01 (PCAT86)
Exception1 = $F1884

;; Exception 2: the one that can't be masked.
;; Also: EXC_02 (PCAT86)
Exception2 = $F1889

;; Exception 3: a breakpoint.
;; Also: EXC_03 (PCAT86)
Exception3 = $F188E

;; Exception 4: an overflow.
;; Also: EXC_04 (PCAT86)
Exception4 = $F1893

;; Exception 5: a BOUND outside its limits. The BOUND runs again after it, so this gives it the limits 0 and $7FFF.
;; Also: EXC_05 (PCAT86)
Exception5 = $F1898

;; Exception 6: no such instruction.
;; Also: EXC_06 (PCAT86)
Exception6 = $F18B1

;; Exception 7: no coprocessor.
;; Also: EXC_07 (PCAT86)
Exception7 = $F18B6

;; Exception 8: two exceptions at once.
;; Also: EXC_08 (PCAT86)
Exception8 = $F18BB

;; Exception 9: the coprocessor went past a segment's end.
;; Also: EXC_09 (PCAT86)
Exception9 = $F18C0

;; Exception 10: a bad task state.
;; Also: EXC_10 (PCAT86)
Exception10 = $F18C5

;; Exception 11: a segment that isn't there.
;; Also: EXC_11 (PCAT86)
Exception11 = $F18CA

;; Exception 12: past the stack's end.
;; Also: EXC_12 (PCAT86)
Exception12 = $F18CF

;; Exception 13: a wrong access.
;; Also: EXC_13 (PCAT86)
Exception13 = $F18D4

;; Interrupt 14, which the 80286 doesn't make.
;; Also: EXC_14 (PCAT86)
Exception14 = $F18D9

;; Interrupt 15, which the 80286 doesn't make.
;; Also: EXC_15 (PCAT86)
Exception15 = $F18DE

;; Exception 16: an error of the coprocessor.
;; Also: EXC_16 (PCAT86)
Exception16 = $F18E3

;; Interrupt 17, which the 80286 doesn't make.
;; Also: EXC_17 (PCAT86)
Exception17 = $F18E8

;; Interrupt 18, which the 80286 doesn't make.
;; Also: EXC_18 (PCAT86)
Exception18 = $F18ED

;; Interrupt 19, which the 80286 doesn't make. In the 1984 version its number is one too low, and so are the numbers up
;; to interrupt 38's.
;; Also: EXC_19 (PCAT86)
Exception19 = $F18F2

;; Interrupt 20, which the 80286 doesn't make.
;; Also: EXC_20 (PCAT86)
Exception20 = $F18F7

;; Interrupt 21, which the 80286 doesn't make.
;; Also: EXC_21 (PCAT86)
Exception21 = $F18FC

;; Interrupt 22, which the 80286 doesn't make.
;; Also: EXC_22 (PCAT86)
Exception22 = $F1901

;; Interrupt 23, which the 80286 doesn't make.
;; Also: EXC_23 (PCAT86)
Exception23 = $F1906

;; Interrupt 24, which the 80286 doesn't make.
;; Also: EXC_24 (PCAT86)
Exception24 = $F190B

;; Interrupt 25, which the 80286 doesn't make.
;; Also: EXC_25 (PCAT86)
Exception25 = $F1910

;; Interrupt 26, which the 80286 doesn't make.
;; Also: EXC_26 (PCAT86)
Exception26 = $F1915

;; Interrupt 27, which the 80286 doesn't make.
;; Also: EXC_27 (PCAT86)
Exception27 = $F191A

;; Interrupt 28, which the 80286 doesn't make.
;; Also: EXC_28 (PCAT86)
Exception28 = $F191F

;; Interrupt 29, which the 80286 doesn't make.
;; Also: EXC_29 (PCAT86)
Exception29 = $F1924

;; Interrupt 30, which the 80286 doesn't make.
;; Also: EXC_30 (PCAT86)
Exception30 = $F1929

;; Interrupt 31, which the 80286 doesn't make.
;; Also: EXC_31 (PCAT86)
Exception31 = $F192E

;; Interrupt 32, for the tests' own use.
;; Also: SYS_32 (PCAT86)
TestInterrupt32 = $F1933

;; Interrupt 33, for the tests' own use.
;; Also: SYS_33 (PCAT86)
TestInterrupt33 = $F1938

;; Interrupt 34, for the tests' own use.
;; Also: SYS_34 (PCAT86)
TestInterrupt34 = $F193D

;; Interrupt 35, for the tests' own use.
;; Also: SYS_35 (PCAT86)
TestInterrupt35 = $F1942

;; Interrupt 36, for the tests' own use.
;; Also: SYS_36 (PCAT86)
TestInterrupt36 = $F1947

;; Interrupt 37, for the tests' own use.
;; Also: SYS_37 (PCAT86)
TestInterrupt37 = $F194C

;; Interrupt 38, for the tests' own use.
;; Also: SYS_38 (PCAT86)
TestInterrupt38 = $F1951

;; Takes any of the interrupts above: if it is the one that is expected, clears the number to expect in the page
;; register $8B, and returns.
;; In: AL = the interrupt's number, from $90, the page register $8B = the one that is expected
;; Out: AX = $0100 if it was expected, ES = a good segment after one of the 80286's own
;; Also: TEST_EXC (PCAT86)
TestException = $F1956

.scope TestException

;; Also: TEST_EXC0 (PCAT86)
Compare = $F197E

;; Also: TEST_EXC1 (PCAT86)
NotExpected = $F1986

;; Also: TEST_EXC2 (PCAT86)
Halt = $F198D

;; Also: TEST_EXC3 (PCAT86)
Expected = $F1994

.endscope


;; Tests a block of memory: moves a bit through its first word, writes that word's bytes one at a time, fills the block
;; with four patterns, and at last with zeros. It looks for parity errors too, those that the page register <DmaPage0>
;; has bits for.
;; In: CX = the block's words, DS = its segment, ES = the same
;; Out: zero = set when it is good, AX = the bits that were wrong, or 0 after a parity error, SI = the place after the
;;     word, or 0 when the first word fails before the patterns (in the version of 1984 only in the test of its bytes),
;;     BX = the words
;; Also: STGTST_CNT (PCAT86)
TestMemoryBlock = $F199C

.scope TestMemoryBlock

;; Also: C1 (PCAT86)
NextBit = $F19B2

;; Also: C1_A (PCAT86)
BitGood = $F19C3

;; Also: C1_B (PCAT86)
HighGood = $F19E2

LastPattern = $F1A58

Pattern0101 = $F1A5C

Done2 = $F1A61

AlternateWords = $F1A62

FillPair = $F1A68

CheckPair = $F1A78

.endscope


;; Tells of an adapter's ROM whose sum is wrong: its address in a message, or beeps if it is a display adapter's.
;; In: DS = the ROM's segment
;; Keeps: AX, DX, ES
;; Also: ROM_ERR (PCAT86)
RomError = $F1AF9

.scope RomError

;; Also: ROM_ERR_END (PCAT86)
Done = $F1B19

;; Also: ROM_ERR_BEEP (PCAT86)
Beeps = $F1B1D

.endscope


;; Sends a byte to the keyboard, and waits for its answer.
;; In: AL = the byte
;; Out: AL = the answer, CX = 0 if none came
;; Also: XMIT_8042 (PCAT86)
SendToKeyboard = $F1B25

.scope SendToKeyboard

;; Also: XMITLOOP (PCAT86)
WaitUntilFree = $F1B29

;; Also: XMIT_1 (PCAT86)
WaitUntilTaken = $F1B37

;; Also: XMIT_2 (PCAT86)
NoByte = $F1B41

;; Also: XMIT_3 (PCAT86)
WaitForAnswer = $F1B4C

;; Also: XMIT_4 (PCAT86)
HaveAnswer = $F1B5C

;; Also: XMIT_5 (PCAT86)
Wait = $F1B5E

;; Also: XMIT_EXIT (PCAT86)
Done = $F1B65

.endscope


;; Interrupt $19: starts the system. Reads the first sector of the first diskette drive, or of the first fixed disk, to
;; <BootSector>, and runs it. Without either it is Cassette BASIC that starts.
;; Also: BOOT_STRAP_1 (PCAT86)
BootServices = $F1B66

.scope BootServices

;; Also: H4_A (PCAT86)
Run = $F1BC1

.endscope


;; Tests the instructions that protected mode has, and the checks that it makes. An interrupt's gate is ready for each
;; of the 32 exceptions; those of the tests go to <TestException>, which has the number to expect in a page register,
;; and clears it when it comes.
;; Also: POST7 (PCAT84)
TestProtectedMode = $F1C2D

.scope TestProtectedMode

WaitForInterrupt = $F1C7C

;; Also: LOOP2 (PCAT86)
WaitForProtection = $F1CB1

;; Also: ERROR (PCAT86)
Fail = $F1CEE

;; Also: LOOPA (PCAT86)
WaitForBound = $F1D26

;; Also: LOOPB (PCAT86)
WaitForSecond = $F1D40

;; Also: LOOPC (PCAT86)
WaitForThird = $F1D64

;; Also: ERROR_EXIT1 (PCAT86)
Fail1 = $F1DC0

;; Also: LOOPD (PCAT86)
WaitForWrite = $F1E08

;; Also: ERROR_EXIT2 (PCAT86)
Fail2 = $F1E72

.endscope


;; All went well: go on at <ClearCheckResults>.
;; Also: NORMAL_EXIT (PCAT86)
PassProtectedTests = $F1F0D

;; Resets the 80286, which goes on where <CmosShutdown> says.
;; Also: ERROR_EXIT (PCAT86)
EndProtectedTests = $F1F17

;; Builds the tables of interrupts and of descriptors for the tests, and goes into protected mode, at the caller in the
;; segment <ROM_SELECTOR>. SS and the other segments stay as they are, with the addresses that they had.
;; Out: DI = after the tables, ES = 0, DS = <BIOS_SEGMENT>, interrupt = clear
;; Keeps: BP
;; Also: SYSINIT1 (PCAT86)
EnterTestMode = $F1F1A

;; What <CopyDescriptors> copies to <TestGdt>: a descriptor for each selector, 8 bytes apart, from selector 0 on.
;; Also: GDT_DATA_START (PCAT86)
TestDescriptors = $F1F68

;; The descriptor <TASK_SELECTOR>, and one of a segment at this offset of segment 0.
;; Also: TR_LOC (PCAT86)
TaskDescriptor = $F1FD0

;; The descriptor <LOCAL_TABLE_SELECTOR>, and one of a segment at this offset of segment 0.
;; Also: LDT_LOC (PCAT86)
LocalTableDescriptor = $F1FE0

;; Copies the tests' descriptors to memory.
;; In: DS = <BIOS_SEGMENT>, ES:DI = the place
;; Out: DI = after them
;; Also: GDT_BLD (PCAT86)
CopyDescriptors = $F1FF0

;; The end of the descriptors.
;; Also: GDT_DATA_END (PCAT86)
TestDescriptorsEnd = $F1FF0

;; Builds the table of the interrupts' gates: 32 for the 80286's own, seven for the tests, and all others to one that
;; does nothing.
;; Out: ES = 0, DI = after the table, DS = <BIOS_SEGMENT>
;; Also: SIDT_BLD (PCAT86)
BuildGates = $F1FF9

.scope BuildGates

;; Also: LOW_IDT (PCAT86)
NextException = $F2011

;; Also: HIGH_IDT (PCAT86)
NextFree = $F2024

.endscope


;; An interrupt that the tests don't expect does nothing.
;; Also: IRET_ADDR (PCAT86)
IgnoreInterrupt = $F205E

;; Where the first 32 interrupts go.
;; Also: SYS_IDT_OFFSETS (PCAT86)
ExceptionOffsets = $F205F

;; The gate of the interrupts that the tests don't use.
;; Also: FREE_INTS (PCAT86)
FreeGate = $F209F

;; Interrupt $40, and $13 when there is no fixed disk: the diskettes' services.
;; In: AH = 0 to reset the adapter, 1 to read the last status, 2 to read sectors, 3 to write, 4 to verify, 5 to format a
;;     track, $15 to read a drive's kind, $16 to see whether the diskette was changed, $17 to set the kind of diskette
;;     to format, AL = the number of sectors, CH = the track, CL = the first sector, DH = the head, DL = the drive, 0 or
;;     1, ES:BX = the memory
;; Out: AH = <DisketteStatus>, or the drive's kind, carry = set after an error, AL = the sectors that were moved, if the
;;     controller gave its results
;; Keeps: BX, CX, DX, SI, DI, BP, DS
;;
;; Inside, BP points at the caller's DX, with BP, DI, SI, DS, CX and BX after it.
;; Also: DISKETTE_IO_1 (PCAT86)
DisketteServices = $F20A5

.scope DisketteServices

;; Also: R5 (PCAT86)
Refuse = $F20BE

;; Also: R4 (PCAT86)
TryAgain = $F20C8

;; Also: OK (PCAT86)
Finish = $F2111

;; Also: RETRY (PCAT86)
NextRate = $F213B

;; Also: R2 (PCAT86)
HaveState = $F2157

;; Also: R3 (PCAT86)
HaveRate = $F2176

;; Also: R9 (PCAT86)
KeepState = $F2182

.endscope


;; Does a function of <DisketteServices>.
;; In: AH, AL, CX, DL, ES and BX as for <DisketteServices>, BP = where DX is on the stack
;; Out: <DisketteStatus>, AL = the number of sectors that were moved, if the controller gave its results
;; Also: J1 (PCAT84)
DoDisketteFunction = $F21B1

;; Function 0: resets the diskette adapter. Each drive's head goes to track 0 before its next use.
;; Also: DISK_RESET (PCAT86)
ResetDiskettes = $F226F

;; Function 1: gives the status of the last operation, which <DisketteServices> does.
;; Also: DISK_STATUS (PCAT86)
ReadDisketteStatus = $F22B1

;; Function 2.
ReadSectors = $F22B2

;; Function 4: reads sectors, and drops the data.
;; Also: DISK_VERF (PCAT86)
VerifySectors = $F22BB

;; Function 5. The memory has four bytes for each sector of the track: its track, head, number, and size.
FormatTrack = $F22BF

;; Function 3.
WriteSectors = $F22E5

;; Starts the motor, moves the head, gives the controller its command, and waits for the end.
;; In: AH = the command, CX = the track and the sector, DL = the drive, BP = where the caller's DX is, carry = set when
;;     <SetUpDma> failed
;; Out: <DisketteStatus>, AL = the number of sectors that were moved, if the controller gave its results
;; Also: RW_OPN (PCAT84)
StartOperation = $F22F1

.scope StartOperation

;; Also: R13 (PCAT86)
TurnOn = $F2316

;; Also: R18 (PCAT86)
Wait2 = $F2352

;; Also: R16 (PCAT86)
Not360K = $F23BE

;; Also: R17 (PCAT86)
Is1200K = $F23C7

;; Also: R15 (PCAT86)
SendGap = $F23C9

.endscope


;; Reads a byte of the table that <DisketteTableVector> points at: 0 and 1, the head's times; 2, how long the motor
;; stays on; 3, the sectors' size; 4, their number in a track; 5, the gap; 6, the data's length; 7, the gap for a
;; format; 8, the byte that fills it; 9, the time for the head to settle; 10, the time for the motor to start.
;; In: BX = twice the byte's number, and 1 more to send it to the diskette controller, BP = where the caller's DX is
;; Out: AH = the byte, BX = the byte's number
;; Also: GET_PARM (PCAT86)
ReadTableByte = $F2427

;; Sends a byte to the diskette controller. After a time out it doesn't return to its caller, but to the address that
;; the caller has on the stack.
;; In: AH = the byte
;; Out: carry = set after a time out, and <DisketteStatus> = <ERROR_TIME_OUT>
;; Keeps: BX, CX, DX
;; Also: NEC_OUTPUT (PCAT86)
SendToDiskette = $F2487

.scope SendToDiskette

;; Also: R11 (PCAT86)
WaitForInput = $F248F

;; Also: R12 (PCAT86)
CanTake = $F24A7

.endscope


;; Moves a drive's head to a track, by way of track 0 the first time.
;; In: DL = the drive, CH = the track
;; Out: carry = set when track 0 wasn't found, or when the controller didn't take the command; only <DisketteStatus>
;;     tells of an error at the seek's end
;; Keeps: CL
;;
;; CH stays too, unless the controller doesn't take the command for a drive that steps twice.
;; Also: SEEK (PCAT86)
MoveHead = $F24C1

.scope MoveHead

;; Also: R7 (PCAT86)
HaveTrack = $F251A

;; Also: RA (PCAT84)
Settle = $F2546

;; Also: RB (PCAT86)
Done = $F256E

.endscope


;; Sets up the DMA controller for the sectors.
;; In: AL = the mode, as <DMA_DISKETTE_READ>, DH = the number of sectors, ES:BX = the memory
;; Out: carry = set when the memory crosses an address of whole 64K, which a DMA channel can't
;; Keeps: CX
;; Also: DMA_SETUP (PCAT86)
SetUpDma = $F256F

;; Waits for the head to arrive, and asks the controller whether it did.
;; Out: carry = set after an error
;; Also: CHK_STAT_2 (PCAT86)
EndMove = $F25BF

;; Waits up to about a second for the diskette's interrupt.
;; Out: carry = set after a time out
;; Also: WAIT_INT (PCAT86)
WaitForDiskette = $F25E0

;; Interrupt $0E: the diskette controller has ended a command.
;; Keeps: AX, DS
;; Also: DISK_INT_1 (PCAT86)
DisketteInterrupt = $F260E

;; Reads the diskette controller's results to <ControllerStatus>.
;; Out: carry = set after an error
;; Keeps: BX, CX, DX
;; Also: RESULTS (PCAT86)
ReadResults = $F2625

.scope ReadResults

;; Also: R10 (PCAT86)
NextByte = $F262E

.endscope


;; Counts the sectors that were moved, by where the controller stopped.
;; In: CH = the track, CL = the first sector
;; Out: AL = the number
;; Also: NUM_TRANS (PCAT86)
CountSectors = $F2670

;; The end of <DoDisketteFunction> when the diskette was changed: nothing is known of it, and the drive is made to
;; forget the change, which takes a step of its head.
;; In: BX = the drive, BP = where the caller's DX is, the stack = the registers that <DoDisketteFunction> saved
;; Also: J1F (PCAT84)
ForgetDiskette = $F2687

;; Reads the line that a drive has for a change of its diskette, with its motor on.
;; In: DL = the drive
;; Out: zero = clear when it was changed, BX = the drive
;; Also: READ_DSKCHNG (PCAT86)
ReadChange = $F26A9

.scope ReadChange

;; Also: R8 (PCAT86)
IsOn = $F26D2

.endscope


;; Function $16: sees whether the diskette was changed, which a drive with 40 tracks can't say, so that it always was.
;; Also: DISK_CHANGE (PCAT86)
ReadChanged = $F26EB

.scope ReadChanged

;; Also: SETIT (PCAT86)
Changed = $F2707

;; Also: FINIS (PCAT86)
Done = $F270C

.endscope


;; Function $15.
;; Out: AL = 0 when there is no such drive, 1 for one that doesn't know that its diskette was changed, 2 for one that
;;     does
;; Also: DISK_TYPE (PCAT86)
ReadDriveKind = $F273D

.scope ReadDriveKind

;; Also: T5 (PCAT86)
NotKnown = $F275C

;; Also: TA (PCAT84)
ReadSettings = $F2768

;; Also: TB (PCAT86)
HaveNibble = $F2784

;; Also: T1 (PCAT84)
NoDrive = $F278A

;; Also: TC (PCAT84)
Done = $F278C

;; Also: T2 (PCAT84)
OldAdapter = $F278D

;; Also: T3 (PCAT84)
HaveNibble2 = $F27A9

;; Also: T6 (PCAT86)
Done2 = $F27B1

.endscope


;; Function $17: says what diskette is to be formatted, and in what drive.
;; In: AL = 1 for 360K in a 360K drive, 2 for 360K in a 1.2 MB drive, 3 for 1.2 MB
;; Also: FORMAT_SET (PCAT86)
SetFormatKind = $F27B2

.scope SetFormatKind

;; Also: S1 (PCAT86)
TryChange = $F27C7

;; Also: S3 (PCAT86)
SameDiskette = $F27FB

;; Also: S2 (PCAT86)
Try1200K = $F2806

;; Also: SE (PCAT84)
Refuse = $F2810

.endscope


;; Finds out what the two diskette drives are, for the startup. Moves the head to <STOP_TRACK>, which a drive with 40
;; tracks doesn't reach, and back to <SLOW_TRACK>, and then a track at a time. It is at home too early if it had fewer.
;; Keeps: all
;; Also: DSKETTE_SETUP (PCAT86)
SetUpDiskettes = $F2816

.scope SetUpDiskettes

;; Also: SUP0 (PCAT86)
TryDrive = $F2845

;; Also: SUP2 (PCAT84)
IsOn = $F286B

;; Also: SUP3 (PCAT84)
NextTrack = $F288D

;; Also: SUP4 (PCAT84)
IsHome = $F28AE

;; Also: NXT_DRV (PCAT86)
NextDrive = $F28BE

;; Also: SUP1 (PCAT84)
Done = $F28C7

.endscope


;; Asks the diskette controller for a drive's state.
;; In: AH = the command, 4, DL = the drive
;; Also: SUP5 (PCAT84)
AskDriveState = $F28D1

;; Sets up the fixed disks' interrupts, finds out from the settings what the disks are, and tries them, for the startup.
;; Also: DISK_SETUP (PCAT86)
SetUpDisks = $F28DA

.scope SetUpDisks

;; Also: POD_DONE (PCAT86)
Done = $F29B2

;; Also: CTL_ERRX (PCAT86)
BadController = $F29BB

.endscope


;; Moves a fixed disk's heads to cylinder 0, and verifies a sector of the last track that programs can use. Keeps
;; trying until it is time to stop.
;; In: DL = the disk, $80 or $81, BX = the ticks at the start, CX = the ticks to stop at
;; Keeps: BX, CX
;; Also: HD_RESET_1 (PCAT86)
TryDisk = $F29C9

.scope TryDisk

;; Also: RES_1 (PCAT86)
TryAgain = $F29CB

;; Also: RES_2 (PCAT86)
WaitMore = $F29D7

;; Also: RES_FL (PCAT86)
Failed = $F29DC

;; Also: RES_CK (PCAT86)
FindLastTrack = $F29EC

;; Also: RES_3 (PCAT86)
TrySector = $F29F6

;; Also: RES_ER (PCAT86)
ReadFailed = $F2A27

;; Also: RES_E1 (PCAT86)
Show = $F2A32

;; Also: RES_OK (PCAT86)
Done = $F2A38

.endscope


;; Marks in the settings that the first fixed disk or the controller doesn't work, so that the system isn't started from
;; it.
;; Keeps: SI
;; Also: SET_FAIL (PCAT86)
MarkDiskFailed = $F2A3B

;; Sees whether it is time to stop. The ticks may pass midnight, and begin at 0 again. The caller has pushed the ticks
;; at the start and then the ticks to stop at.
;; Out: carry = set when it is time, BX = the ticks at the start, CX = the ticks to stop at
;; Also: POD_TCHK (PCAT86)
IsTimeLeft = $F2A52

.scope IsTimeLeft

;; Also: TCHK1 (PCAT86)
SameDay = $F2A65

;; Also: TCHK2 (PCAT86)
BeforeEnd = $F2A69

;; Also: TCHKNG (PCAT86)
TimeOver = $F2A6D

;; Also: TCHKG (PCAT86)
TimeLeft = $F2A6F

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
DiskServices = $F2A71

.scope DiskServices

;; Also: RET_2 (PCAT86)
Return = $F2A78

;; Also: HARD_DISK (PCAT84)
IsDisk = $F2A7B

;; Also: A2 (PCAT86)
TryMeasures = $F2A89

;; Also: A3 (PCAT86)
TryKind = $F2A91

;; Also: A4 (PCAT86)
Other = $F2A99

;; Also: A5 (PCAT86)
HaveDisk = $F2AA6

.endscope


;; What <DiskServices> calls, by AH.
DiskFunctions = $F2AC2

;; Makes a command up from the registers, and does a function of <DiskServices>.
;; Also: DISK_IO_CONT (PCAT86)
DoDiskFunction = $F2AEC

.scope DoDiskFunction

;; Also: BAD_COMMAND_POP (PCAT86)
PopAndRefuse = $F2B83

;; Also: BAD_COMMAND (PCAT86)
Refuse = $F2B85

.endscope


;; Functions 0 and 13: resets the controller, gives it each disk's measures, and moves the heads to cylinder 0.
ResetDisks = $F2B8D

.scope ResetDisks

;; Also: DRD (PCAT86)
Wait = $F2B9E

;; Also: DRE (PCAT86)
Done = $F2BD5

;; Also: DRERR (PCAT86)
Failed = $F2BDB

.endscope


;; Function 1.
;; Out: AL = the status of the last operation, DiskStatus = 0
;; Also: RETURN_STATUS (PCAT86)
ReadDiskStatus = $F2BE1

;; Function 2.
ReadDiskSectors = $F2BEA

;; Function 3.
WriteDiskSectors = $F2BF2

;; Function 4: has the controller read sectors and check them.
VerifyDiskSectors = $F2BFA

.scope VerifyDiskSectors

;; Also: VERF_EXIT (PCAT86)
Done = $F2C0C

.endscope


;; Function 5. The memory has two bytes for each sector of the track: $80 for a bad one or else 0, and its number.
;; Also: FMT_TRK (PCAT86)
FormatDiskTrack = $F2C0D

;; Function 21.
;; Out: AH = 3 for a fixed disk, with CX and DX = the number of its sectors, CX the high word, AX, CX and DX = 0 when
;;     there is no such disk, carry = clear
;; Also: READ_DASD_TYPE (PCAT86), READ_D_T (PCAT86)
ReadDiskKind = $F2C23

.scope ReadDiskKind

;; Also: RDT2 (PCAT86)
Done = $F2C56

;; Also: RDT_NOT_PRESENT (PCAT86)
NoDisk = $F2C5D

.endscope


;; Function 8.
;; Out: CH and CL = the last cylinder and the sectors of a track, as in <DiskServices>, DH = the last head, DL = the
;;     number of disks, AX = 0, after an error, carry = set, AH = <ERROR_PARAMETERS>, and CX and DX = 0
;; Also: GET_PARM_N (PCAT86)
ReadDiskMeasures = $F2C65

.scope ReadDiskMeasures

HaveTable = $F2C7B

Done = $F2CAE

NoDisk = $F2CB4

.endscope


;; Function 9: gives the controller a disk's measures, the heads and the sectors of a track.
;; Also: INIT_DRV (PCAT86)
SetDiskMeasures = $F2CC4

.scope SetDiskMeasures

;; Also: INIT_EXIT (PCAT86)
Done = $F2CF8

.endscope


;; Function 10: reads sectors, each with the 4 bytes of its check.
;; Also: RD_LONG (PCAT86)
ReadWithCheck = $F2CF9

;; Function 11: writes sectors, each with 4 bytes for its check.
;; Also: WR_LONG (PCAT86)
WriteWithCheck = $F2D01

;; Function 12.
SeekCylinder = $F2D09

.scope SeekCylinder

;; Also: DS_EXIT (PCAT86)
Done = $F2D27

.endscope


;; Function 16.
;; Out: zero = set when it is ready
;; Also: TST_RDY (PCAT86)
IsDiskReady = $F2D28

.scope IsDiskReady

;; Also: TR_EX (PCAT86)
Done = $F2D3E

.endscope


;; Function 17.
;; Out: zero = clear after an error
;; Also: HDISK_RECAL (PCAT86)
GoToCylinder0 = $F2D3F

.scope GoToCylinder0

;; Also: RECAL_EXIT (PCAT86)
Done = $F2D5D

.endscope


;; Function 20: has the controller test itself.
;; Also: CTLR_DIAGNOSTIC (PCAT86)
TestController = $F2D63

.scope TestController

;; Also: CD_ERR (PCAT86)
Bad = $F2D8E

;; Also: CD_EXIT (PCAT86)
Done = $F2D90

.endscope


;; Does a command that reads.
;; In: ES:BX = the memory
;; Out: zero = clear after an error, but for a time out of <WaitForData>, after which only <DiskStatus> tells
;; Also: COMMANDI (PCAT86)
ReadToMemory = $F2D95

.scope ReadToMemory

;; Also: CMD_I1 (PCAT86)
NextSector = $F2DA1

;; Also: CMD_I2 (PCAT86)
NextCheckByte = $F2DC1

;; Also: CMD_I3 (PCAT86)
SectorDone = $F2DC8

;; Also: CMD_ABORT (PCAT86)
Done = $F2DD4

.endscope


;; Does a command that writes.
;; In: ES:BX = the memory
;; Out: zero = clear after an error, but for a time out of <WaitForData>, after which only <DiskStatus> tells
;; Also: COMMANDO (PCAT86)
WriteFromMemory = $F2DD5

.scope WriteFromMemory

;; Also: CMD_OF (PCAT86)
StartWrite = $F2DDA

;; Also: CMD_O1 (PCAT86)
NextSector = $F2DE6

;; Also: CMD_O2 (PCAT86)
NextCheckByte = $F2E05

;; Also: CMD_O3 (PCAT86)
SectorDone = $F2E0C

.endscope


;; Waits for the disk to be ready, and sends the command to the controller.
;; Out: zero = clear after an error
;; Keeps: BX, DI
;; Also: COMMAND (PCAT86)
SendDiskCommand = $F2E1E

.scope SendDiskCommand

;; Also: COMMAND1 (PCAT86)
WaitForReady = $F2E22

;; Also: COMMAND2 (PCAT86)
Ready = $F2E34

;; Also: COMMAND3 (PCAT86)
NextPort = $F2E66

;; Also: CMD_TIMEOUT (PCAT86)
TimeOut = $F2E73

;; Also: COMMAND4 (PCAT86)
Failed = $F2E78

.endscope


;; Waits for the fixed disk's interrupt.
;; Out: zero = clear after a time out
WaitForDisk = $F2E7F

.scope WaitForDisk

;; Also: WTX (PCAT84)
Done = $F2EAC

.endscope


;; Waits until the controller isn't busy.
;; Out: zero = clear after a time out
;; Keeps: BX
;; Also: NOT_BUSY (PCAT86)
WaitWhileBusy = $F2EB9

.scope WaitWhileBusy

;; Also: NBX (PCAT84)
Done = $F2ED4

.endscope


;; Waits until the controller wants or has data.
;; Out: carry = set after a time out
;; Also: WAIT_DRQ (PCAT86)
WaitForData = $F2EE2

.scope WaitForData

;; Also: WQ_1 (PCAT86)
Wait = $F2EE8

;; Also: WQ_OK (PCAT86)
Ready = $F2EF6

.endscope


;; Turns the controller's status and error into <DiskStatus>.
;; Out: zero = clear after an error
;; Also: CHECK_STATUS (PCAT86)
CheckDisk = $F2EF8

.scope CheckDisk

;; Also: CHECK_S1 (PCAT86)
Done = $F2F04

.endscope


;; Turns the controller's status into <DiskStatus>.
;; Out: AL = the status, AH = <DiskStatus>, zero = set when that is 0 or <ERROR_CORRECTED>
;; Also: CHECK_ST (PCAT86)
CheckDiskState = $F2F0A

.scope CheckDiskState

;; Also: CKST_EXIT (PCAT86)
HaveStatus = $F2F31

;; Also: CKST_EX1 (PCAT86)
Done = $F2F3D

.endscope


;; Turns the controller's error into <DiskStatus>.
;; Out: AH = <DiskStatus>, zero = clear after an error
;; Keeps: BX
;; Also: CHECK_ER (PCAT86)
CheckDiskError = $F2F3E

;; The status for each bit of <DiskErrors>, from bit 0, after the one for no bit at all.
;; Also: ERR_TBL (PCAT86)
DiskErrorStatus = $F2F60

;; Sees whether the sectors fit in the 64K from ES, which the address counter needs, as with a DMA channel.
;; In: BX = the offset, less than 16
;; Out: carry = set and <DiskStatus> = <ERROR_64K> when they don't
;; Keeps: AX
;; Also: CHECK_DMA (PCAT86)
CheckMemorySize = $F2F69

.scope CheckMemorySize

;; Also: CKD1 (PCAT86)
HaveLimit = $F2F77

;; Also: CKDOK (PCAT86)
Fits = $F2F83

;; Also: CKDERR (PCAT86)
TooMany = $F2F86

.endscope


;; Finds a fixed disk's measures.
;; In: DL = the disk
;; Out: ES:BX = its entry in <DiskTypes>, or in a table of the disk's own
;; Also: GET_VEC (PCAT86)
FindDiskTable = $F2F8E

.scope FindDiskTable

;; Also: GV_0 (PCAT86)
Disk0 = $F2F9E

;; Also: GV_EXIT (PCAT86)
Done = $F2FA3

.endscope


;; Interrupt $76: the fixed disk's controller has ended a command, or is ready for data.
;; Keeps: AX, DS
;; Also: HD_INT (PCAT86)
DiskInterruptService = $F2FA4

;; The date of these services.
DiskServicesDate = $F2FC1

;; Interrupt $16: the keyboard's services.
;; In: AH = 0 to wait for a key and take it, 1 to look at the next key, 2 to read <ShiftState>
;; Out: AX = the key: AH its scan code, and AL its character, zero = set by function 1 when there is no key; AL =
;;     <ShiftState> for function 2
;; Keeps: BX, DS
;; Also: KEYBOARD_IO_1 (PCAT86)
KeyboardServices = $F2FC8

;; Moves a pointer into the keyboard's buffer on by a key.
;; In: BX = the pointer
;; Out: BX = the next one
;; Also: K4 (PCAT86)
AdvanceKeyPointer = $F3047

;; Interrupt 9: a key went down, or up, which bit 7 of its scan code says. Puts what it means into the keyboard's
;; buffer, or changes the shift state. Ctrl, Alt and Del start the machine again. The keyboard's answers to what the
;; BIOS sends it come here too.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: KB_INT_1 (PCAT86)
KeyboardInterrupt = $F3054

.scope KeyboardInterrupt

;; Also: KB_INT_01 (PCAT86)
WaitUntilTaken = $F306A

;; Also: KB_INT_4 (PCAT86)
AskedAgain = $F3084

;; Also: KB_INT_2 (PCAT86)
CheckLights = $F308D

;; Also: K22A0 (PCAT86)
Toggle = $F3153

.endscope


;; The scan codes of the keypad's digits, from 0 to 9, and then those of the letters: from Q to P, from A to L and from
;; Z to M.
;; Also: K30 (PCAT86)
KeypadDigits = $F31DD

;; A key while Alt is down, in <KeyboardInterrupt>.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment
;; Also: K31 (PCAT86)
AltKey = $F3201

;; A key that is no shift key, without Alt, in <KeyboardInterrupt>. Turns it into a character and a scan code, and puts
;; them into the keyboard's buffer.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment
;; Also: K38 (PCAT86)
OtherKeys = $F3258

;; Sends a byte to the keyboard, three times if it must, and waits for <KeyboardInterrupt> to get the answer.
;; In: AL = the byte
;; Out: KeyboardLights = with <SEND_FAILED> when it didn't take the byte, interrupt = set
;; Keeps: AX, BX, CX
;; Also: SND_DATA (PCAT86)
SendToKeys = $F33C5

.scope SendToKeys

Again = $F33CC

WaitForAnswer = $F33E2

NoAnswer = $F33EB

.endscope


;; Ends the keyboard's interrupt, and makes the lights show <ShiftState>, for <KeyboardInterrupt>.
;; Out: interrupt = set, AX = changed
;; Also: SND_LED (PCAT86)
EndAndSetLights = $F3401

;; Makes the keyboard's lights show <ShiftState>.
;; Out: interrupt = set, AX = changed
;; Also: SND_LED1 (PCAT86)
SetLights = $F3414

;; Makes the keyboard's lights from <ShiftState>.
;; Out: AL = the lights, as in <LIGHTS>
;; Also: MAKE_LED (PCAT86)
GetLights = $F3452

;; Sends a command to the keyboard's controller, once it has taken what came before.
;; In: AL = the command
;; Out: CX = what is left of 65,536 tries, interrupt = set
;; Keeps: AX
;; Also: SHIP_IT (PCAT86)
SendKeyboardCommand = $F3460

.scope SendKeyboardCommand

;; Also: S10 (PCAT86)
WaitUntilTaken = $F3464

.endscope


;; Interrupt $17: a printer's services. A printer that isn't there, or another function, gets no answer.
;; In: AH = 0 to print a character, 1 to reset the printer, 2 to read its status, AL = the character, DX = the printer,
;;     0 to 3
;; Out: AH = the status: bit 0, a time out; 3, an error; 4, it is selected; 5, out of paper; 6, it acknowledges; 7, it
;;     is not busy
;; Keeps: AL, BX, CX, DX, SI, DS
;; Also: PRINTER_IO_1 (PCAT86)
PrinterServices = $F346F

.scope PrinterServices

;; Also: B2_A (PCAT84)
StartWaiting = $F34A8

.endscope


;; Interrupt $14: a serial adapter's services. An adapter that isn't there, or another function, gets no answer.
;; In: AH = 0 to set the adapter up, 1 to send, 2 to receive, 3 to read the status, AL = how to set it up, or the
;;     character to send: bits 5 to 7, the speed, as a place in <BaudDivisors>; 0 to 4, the 8250's line control, DX =
;;     the adapter, 0 to 3, or in the version of November 15, 1985 only 0 or 1
;; Out: AH = the line's status, with bit 7 set after a time out, or the modem's when it was the modem that wasn't ready,
;;     AL = the modem's status, or the character received
;; Keeps: BX, CX, DX, SI, DI, DS
;; Also: RS232_IO_1 (PCAT86)
SerialServices = $F34F5

.scope SerialServices

Status = $F3519

Return = $F3520

SetUp = $F3527

Send = $F3560

.endscope


;; Waits until bits of a port are all 1.
;; In: BH = the bits, DX = the port, DI = the adapter, 0 to 3
;; Out: zero = set when they are, AH = what the port gave last
;; Also: WAIT_FOR_STATUS (PCAT86)
WaitForStatus = $F35BA

.scope WaitForStatus

;; Also: WFS0 (PCAT86)
NextRound = $F35C9

;; Also: WFS1 (PCAT86)
NextRead = $F35CB

;; Also: WFS_END (PCAT86)
Done = $F35DB

.endscope


;; What <DisplayServices> jumps to, by AH. Each gets the caller's AL, BX, CX and DX, the mode in AH, the switches of the
;; display in DI, <BIOS_DATA> in DS and the display's memory in ES, but <WriteString> the caller's ES. They end at
;; <ReturnFromDisplay>, or by themselves when they give something back in BX, CX or DX.
DisplayFunctions = $F35DD

;; Interrupt $10: the display's services. An AH above 19 does nothing, and neither do 16 to 18.
;; In: AH = 0 to set a mode, 1 to set the cursor's shape, 2 to move the cursor, 3 to read where it is, 4 to read the
;;     light pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write one with its
;;     attribute, 10 to write one alone, 11 to set colors, 12 to write a dot, 13 to read a dot, 14 to write like a
;;     terminal, 15 to read the mode, 19 to write a string
;; Keeps: SI, DI, BP, DS, ES
;;
;; BX, CX and DX stay too, except by functions 3, 4 and 15, which give something back in them.
;; Also: VIDEO_IO_1 (PCAT86)
DisplayServices = $F3605

.scope DisplayServices

FindSegment = $F3621

HaveSegment = $F3636

.endscope


;; Sets the display's mode, and clears its memory. With the monochrome adapter it is always mode 7. In the version of
;; November 15, 1985 mode 7 on the color adapter becomes mode 0 when <Equipment> says 80 columns, and else mode 2.
;; In: AL = the mode: 0 and 1, 40 columns; 2 and 3, 80 columns; 4 and 5, 320 by 200 dots; 6, 640 by 200 dots; 7, the
;;     monochrome adapter. Modes 0, 2 and 5 send no color burst
;; Also: SET_MODE (PCAT86)
SetMode = $F364E

.scope SetMode

NextRegister = $F36A5

.endscope


;; The end of <DisplayServices>.
;; Also: VIDEO_RETURN (PCAT86)
ReturnFromDisplay = $F3721

;; In: CH = the cursor's first scan line, CL = the last one
;; Also: SET_CTYPE (PCAT86)
SetCursorShape = $F372A

;; Writes a word to two registers of the 6845.
;; In: AH = the first register, CH = its value, CL = the value of the next
;; Out: AL = CL, DX = the port of the 6845's data
;; Also: M16 (PCAT86)
WriteCrtc = $F3735

;; In: DH = the row, DL = the column, BH = the page
;; Also: SET_CPOS (PCAT86)
MoveCursor = $F3751

;; Puts the cursor at a place on the page that shows.
;; In: AH = the row, AL = the column
;; Also: M18 (PCAT86)
ShowCursorAt = $F376A

;; In: BH = the page
;; Out: DH = the row, DL = the column, CX = <CursorShape>
;; Also: READ_CURSOR (PCAT86)
ReadCursor = $F377B

;; In: AL = the page
;; Also: ACT_DISP_PAGE (PCAT86)
ShowPage = $F3792

;; In: BH = 0 to set the background's color, or the border's in text, to BL, 0 to 31; else, BL's bit 0 is the palette of
;;     modes 4 and 5: 0 for green, red and brown, 1 for cyan, magenta and white
;; Also: SET_COLOR (PCAT86)
SetColors = $F37B6

;; Out: AL = <DisplayMode>, AH = the characters in a line, BH = <DisplayPage>
;; Also: VIDEO_STATE (PCAT86)
ReadMode = $F37DC

;; In: AH = the row, AL = the column
;; Out: AX = its offset in a page of text
;; Keeps: BX, CX, DX
;; Also: POSITION (PCAT86)
FindCharacter = $F37EE

;; Moves lines up in a window of the page that shows, and clears those below.
;; In: AH = the mode, AL = the number of lines, or 0 to clear the window, CH = its top row, CL = its left column; DH =
;;     its bottom row, DL = its right column, BH = the attribute of the cleared lines
;; Also: SCROLL_UP (PCAT86)
ScrollUp = $F37FF

.scope ScrollUp

Text = $F380F

.endscope


;; Prepares to scroll text. With 80 columns the color adapter would show snow, so the display goes off, at a vertical
;; retrace.
;; In: AX = a corner of the window, its row and its column, CX = the top left one, DX = the bottom right one, BL = the
;;     number of lines
;; Out: DI = where the corner is, SI = the same, AX = the bytes in BL lines, BP = the bytes in a line, DH = the window's
;;     rows, DL = its columns, CH = 0, DS = ES, zero = set when BL is 0
;; Also: SCROLL_POSITION (PCAT86)
PrepareScroll = $F384C

;; In: DS:SI = a row, ES:DI = where it goes, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: N10 (PCAT86)
MoveRow = $F3893

;; In: ES:DI = the row, AX = the blank and its attribute, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: N11 (PCAT86)
ClearRow = $F389C

;; Moves lines down in a window of the page that shows, and clears those above.
;; <ScrollUp> says what it takes.
;; Also: SCROLL_DOWN (PCAT86)
ScrollDown = $F38A3

;; Makes the number of lines to scroll 0, which clears the window, when it is all of the window's lines.
;; In: AL = the number, CH and DH = the window's top and bottom rows
;; Out: BL = the number
;; Keeps: AX
;; Also: TEST_LINE_COUNT (PCAT86)
CheckLineCount = $F38E0

.scope CheckLineCount

;; Also: BL_SET (PCAT86)
Done = $F38F4

.endscope


;; In: AH = the mode, BH = the page
;; Out: AL = the character at the cursor, AH = its attribute
;; Also: READ_AC_CURRENT (PCAT86)
ReadCharacter = $F38F5

;; In: BH = the page, in the versions of 1985 also AH = the mode, AL = a character, BL = its attribute
;; Out: in the versions of 1985 DI = the offset of the page's cursor in the display's memory, BP = the character and its
;;     attribute, BX = 0 in the lower half when the color adapter would show snow, DX = the port of the display's
;;     status; in the one of 1984 BX = the offset, CX = 0
;; Also: FIND_POSITION (PCAT86)
FindCursor = $F391F

;; In: AH = the mode, AL = the character, BL = its attribute, or its color in graphics, BH = the page, CX = how many to
;;     write, from the cursor on
;; Also: WRITE_AC_CURRENT (PCAT86)
WriteWithAttribute = $F393B

;; Writes characters, and leaves the attributes as they are.
;; In: AH = the mode, AL = the character, BL = its color in graphics, BH = the page, CX = how many to write, from the
;;     cursor on
;; Also: WRITE_C_CURRENT (PCAT86)
WriteCharacter = $F396E

;; Writes a string, each character as <WriteTerminal> does when it is <BELL>, <BACKSPACE>, <LINE_FEED> or
;; <CARRIAGE_RETURN>, and else with its attribute.
;; In: AL = 0 to leave the cursor, 1 to move it, 2 and 3 as those two when each character has its attribute after it,
;;     ES:BP = the string; CX = its characters; DX = where it goes, row and column; BH = the page; BL = the attribute
;;     for AL = 0 and 1
;; Also: WRITE_STRING (PCAT86)
WriteString = $F39A0

.scope WriteString

;; Also: WRITE_CHAR (PCAT84)
NextCharacter = $F39C2

;; Also: DO_TTY (PCAT84)
Control = $F39DD

;; Also: GET_ATTRIBUTE (PCAT84)
Show = $F39F0

;; Also: GOT_IT (PCAT84)
HaveAttribute = $F39FD

;; Also: ROWS_SET (PCAT84)
MoveCursor = $F3A21

Done = $F3A38

.endscope


;; In: DX = the row, CX = the column
;; Out: AL = the dot's color
;; Also: READ_DOT (PCAT86)
ReadDot = $F3A3B

;; In: DX = the row, CX = the column, AL = the color, and bit 7 to combine it with what is there by an exclusive or
;; Also: WRITE_DOT (PCAT86)
WriteDot = $F3A4C

.scope WriteDot

Combine = $F3A6B

.endscope


;; In: DX = the row, CX = the column, AL = a color
;; Out: SI = the dot's offset, AH = the mask of its bits, CL = how far they are from the top, DH = how many there are,
;;     AL = the color at the top
FindDot = $F3A6F

.scope FindDot

HaveRow = $F3A82

HaveMode = $F3A9A

.endscope


;; <ScrollUp> in the graphics modes.
;; In: AL = the number of lines, or 0 to clear the window, CX = its top left corner, DX = its bottom right one, BH = the
;;     byte to clear with
;; Also: GRAPHICS_UP (PCAT86)
ScrollGraphicsUp = $F3AB2

.scope ScrollGraphicsUp

HaveSize = $F3AD0

NextRows = $F3AE8

FillRows = $F3AF7

NextClear = $F3AF9

ClearWindow = $F3B07

.endscope


;; <ScrollDown> in the graphics modes.
;; <ScrollGraphicsUp> says what it takes.
;; Also: GRAPHICS_DOWN (PCAT86)
ScrollGraphicsDown = $F3B0B

.scope ScrollGraphicsDown

HaveSize = $F3B2B

NextRows = $F3B47

NextClear = $F3B58

ClearWindow = $F3B67

.endscope


;; Moves a pair of dot rows, an even and an odd one.
;; In: DS:SI = the even one, ES:DI = where it goes, DL = the bytes in a row, CH = 0
;; Out: SI = the odd one, DI = where that went, CX = 0
MoveRows = $F3B6B

;; Fills a pair of dot rows, an even and an odd one.
;; In: ES:DI = the even one, AL = the byte, DL = the bytes in a row, CH = 0
;; Out: DI = the odd one, CX = 0
ClearRows = $F3B84

;; Draws a character at page 0's cursor in the graphics modes, once or more in a row.
;; In: AL = the character, BL = its color, and bit 7 to combine it with what is there by an exclusive or, CX = how many
;; Also: GRAPHICS_WRITE (PCAT86)
WriteGraphicsCharacter = $F3B95

.scope WriteGraphicsCharacter

UpperHalf = $F3BA8

HaveFont = $F3BB7

NextWide = $F3BC7

StoreEven = $F3C10

.endscope


;; Finds the character that is drawn at page 0's cursor in the graphics modes.
;; Out: AL = the character, or 0 when none looks like that
;; Also: GRAPHICS_READ (PCAT86)
ReadGraphicsCharacter = $F3C46

;; In: BL = a color, 0 to 3
;; Out: BX = the color for eight dots
;; Keeps: CX
;; Also: S19 (PCAT84)
ExpandColor = $F3CCE

;; In: AL = eight bits
;; Out: AX = each of them twice
;; Keeps: BX, CX, DX
;; Also: S21 (PCAT86)
DoubleBits = $F3CE3

;; Turns eight dots of modes 4 and 5 into a byte of a font: 1 for each dot that isn't 0.
;; In: DS:SI = the two bytes, SS:BP = where the byte goes
;; Out: BP = the byte after it
;; Also: S23 (PCAT86)
ReadMediumRow = $F3D05

;; Out: AX = the offset of page 0's cursor in the graphics memory, half of it with 320 dots
;; Also: S26 (PCAT86)
FindGraphicsCursor = $F3D22

;; In: AH = a row, AL = a column
;; Out: AX = its offset in the graphics memory, half of it with 320 dots
;; Keeps: BX, CX, DX
;; Also: GRAPH_POSN (PCAT86)
FindGraphicsCharacter = $F3D25

;; Writes a character at the cursor of the page that shows, and moves the cursor on, to a new line when it has to. The
;; last line's end scrolls the page. <BELL>, <BACKSPACE>, <LINE_FEED> and <CARRIAGE_RETURN> do what they say.
;; In: AL = the character, BL = its color in graphics
;; Also: WRITE_TTY (PCAT86)
WriteTerminal = $F3D38

;; How many characters the light pen's address is too high, for each mode.
;; Also: V1 (PCAT86)
PenCorrections = $F3DB4

;; Reads where the light pen is, and readies it for the next time.
;; Out: AH = 1 when it saw the display with its switch on, else 0, and then DH = the row, DL = the column, CH = the row
;;     of dots, BX = the column of dots
;; Also: READ_LPEN (PCAT86)
ReadPen = $F3DBC

.scope ReadPen

;; Also: V6_A (PCAT86)
IsOn = $F3DCD

.endscope


;; Interrupt $12.
;; Out: AX = <MemorySize>
;; Keeps: DS
;; Also: MEMORY_SIZE_DET_1 (PCAT86)
ReadMemorySize = $F3E62

;; Interrupt $11.
;; Out: AX = <Equipment>
;; Keeps: DS
;; Also: EQUIPMENT_1 (PCAT86)
ReadEquipment = $F3E6C

;; Interrupt 2: shows a memory's parity error, finds its segment if it can, and halts. The memory on the board and the
;; memory on the expansion bus have a message each. The segment has `(S)` after it, and `?????` stands for one that
;; isn't found.
;; Keeps: AX
;; Also: NMI_INT_1 (PCAT86)
NmiInterrupt = $F3E76

.scope NmiInterrupt

;; Also: NMI_1 (PCAT86)
HaveError = $F3E8A

;; Also: NMI_2 (PCAT86)
HaveMessage = $F3EAD

;; Also: NMI_LOOP (PCAT84)
NextBlock = $F3ED0

;; Also: NMI_3 (PCAT86)
OnBoard = $F3EF1

;; Also: NMI_4 (PCAT86)
OnAdapter = $F3EF7

;; Also: NMI_5 (PCAT86)
CheckBlock = $F3EFA

;; Also: PRT_NMI (PCAT84)
ShowSegment = $F3F0D

.endscope


;; Sets the timer's ticks since midnight by the clock, unless the clock doesn't go or the settings say that its time
;; isn't good. A time that can't be is error 163.
;; Also: SET_TOD (PCAT86)
SetTimeOfDay = $F3F2F

.scope SetTimeOfDay

;; Also: UIP (PCAT86)
WaitForUpdate = $F3F4F

;; Also: READ_SEC (PCAT84)
ReadTime = $F3F60

Done = $F3FAE

.endscope


;; Shows error 163, and keeps that the clock has no good time.
;; Also: TOD_ERROR (PCAT86)
ReportBadTime = $F3FB9

;; Turns two decimal digits into a number.
;; In: AL = the digits, one in each half
;; Out: AX = the number
;; Also: CVT_BINARY (PCAT86)
DecimalToBinary = $F3FD8

;; Interrupt $15.
;; In: AH = $80, $81 or $82 to open a device, close it, or end a program; $83 to have a byte marked when a time is over,
;;     $84 to read the joysticks; $85 for a press of the SysRq key; $86 to wait; $87 to move a block of memory; $88 to
;;     read how much memory there is over 1 MB; $89 to enter protected mode; $90 for a device that a program begins to
;;     wait for, $91 for one that is done; in the versions of 1985 also $C0 for where `SystemDescription` is
;; Out: carry = set after an error, AH = $86 when there is no such function
;;
;; Nothing in the BIOS does more for $80, $81, $82, $85, $90 and $91 than return. An operating system that runs several
;; programs takes them over.
;; Also: CASSETTE_IO_1 (PCAT86)
SystemServices = $F3FE2

.scope SystemServices

Wait = $F400E

TryMemorySize = $F4011

;; Also: C1_C (PCAT86)
TryProtectedMode = $F4018

;; Also: C1_D (PCAT86)
TryDevice = $F401F

;; Also: C1_E (PCAT86)
TryDeviceDone = $F4027

BadFunction = $F402E

;; Also: C1_F (PCAT86)
Return = $F4031

;; Also: DEV_CLOSE (PCAT86)
CloseDevice = $F4034

;; Also: PROG_TERM (PCAT86)
EndProgram = $F4034

;; Also: DEV_OPEN (PCAT86)
OpenDevice = $F4034

;; Also: SYS_REQ (PCAT86)
SysRqKey = $F4034

.endscope


;; Function $83: has the clock's interrupt set a byte to $80 when a time is over, and returns at once.
;; In: CX:DX = the microseconds, 32 bits, which count by 976, but 65,536 fewer in the version of 1984, ES:BX = the byte,
;;     in the versions of 1985 AL = 0, or 1 to stop a wait that was asked for
;; Out: carry = set when another wait goes on
;; Also: EVENT_WAIT (PCAT86)
MarkLater = $F4036

.scope MarkLater

;; Also: EVENT_WAIT_1 (PCAT86)
IsFree = $F4045

.endscope


;; Function $84.
;; In: DX = 0 for the buttons, 1 for the sticks
;; Out: AL = the buttons in bits 4 to 7, 0 for one that is down, or AX, BX, CX and DX = the first stick's X and Y, and
;;     the second one's, 0 when there is none
;; Also: JOY_STICK (PCAT86)
ReadJoysticks = $F4077

.scope ReadJoysticks

;; Also: JOY_1 (PCAT86)
Done = $F4087

;; Also: JOY_2 (PCAT86)
Buttons = $F408A

;; Also: JOY_3 (PCAT86)
Sticks = $F408F

.endscope


;; Measures one of the sticks' resistors, by how long its line of <GamePort> stays 1.
;; In: BL = the line's bit
;; Out: CX = the time
;; Keeps: DX
;; Also: TEST_CORD (PCAT86)
ReadStick = $F40AD

.scope ReadStick

;; Also: TEST_CORD_1 (PCAT86)
WaitForEnd = $F40C6

;; Also: TEST_CORD_2 (PCAT86)
HasEnded = $F40D5

;; Also: TEST_CORD_4 (PCAT86)
NoWrap = $F40F4

;; Also: TEST_CORD_5 (PCAT86)
HaveTime = $F40F6

;; Also: TEST_CORD_3 (PCAT86)
HaveValue = $F4102

;; Also: TEST_CORD_6 (PCAT86)
WaitForAll = $F410B

.endscope


;; Function $86: waits.
;; In: CX:DX = the microseconds, 32 bits, which count by 976, but 65,536 fewer in the version of 1984
;; Out: carry = set when another wait goes on
;; Also: WAIT (PCAT86)
WaitForTime = $F4114

.scope WaitForTime

;; Also: WAIT_1 (PCAT86)
IsFree = $F4124

;; Also: WAIT_2 (PCAT86)
Wait = $F4155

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
MoveBlock = $F4165

.scope MoveBlock

;; Also: VIRT (PCAT86)
IsProtected = $F4218

LeaveProtectedMode = $F424F

;; Also: SHUT9 (PCAT86)
MovedBlock = $F4252

;; Also: DONE3 (PCAT86)
HaveStatus = $F4269

.endscope


;; What LIDT takes: the size of <MoveInterrupts>, and its address, 24 bits.
;; Also: ROM_IDT_LOC (PCAT86)
MoveInterruptTable = $F4283

;; The interrupts' gates while <MoveBlock> is in protected mode: all 32 go to <MoveInterrupt>.
;; Also: ROM_IDT (PCAT86)
MoveInterrupts = $F4289

;; Ends <MoveBlock> after an interrupt that only an error can have made.
;; Also: EX_INT (PCAT86)
MoveInterrupt = $F4389

.scope MoveInterrupt

;; Also: EX_INT1 (PCAT84)
Forever = $F4390

.endscope


;; Has the keyboard's controller let address line 20 through, or hold it at 0.
;; In: AH = <A20_ON> or <A20_OFF>
;; Out: AL = 0 when it did, interrupt = clear
;; Keeps: AH, BX, CX, DX
;; Also: GATE_A20 (PCAT86)
SetA20 = $F4392

.scope SetA20

;; Also: GATE_A20_RETURN (PCAT86)
Done = $F43A8

.endscope


;; Waits until the keyboard's controller has taken the last byte.
;; Out: AL = 0 and zero = set when it has, <INPUT_FULL> and zero = clear after a time out; in the versions of 1985 CX
;;     changes
;; Keeps: AH
;; Also: EMPTY_8042 (PCAT86)
WaitUntilTaken = $F43A9

.scope WaitUntilTaken

;; Also: EMPTY_LOOP (PCAT84)
Wait = $F43AC

.endscope


;; Function $88: reads how much memory there is over 1 MB, which the startup has found.
;; Out: AX = the number of kilobytes
;; Also: EXT_MEMORY (PCAT86)
ReadMemorySizeAbove = $F43B4

;; Function $89: goes into protected mode, and returns there. It is for the program to handle all interrupts then, as
;; the BIOS can't.
;; In: ES:SI = a table of eight descriptors, as in <ENTER_GDT>, of which the first isn't used, and <ENTER_BIOS> is left
;;     for the BIOS, BH = the number of the first of eight interrupts for IRQ 0, BL = the same for IRQ 8
;; Out: AH = 0, or $FF when address line 20 doesn't work, CS, DS, ES and SS = selectors of the table; all of the
;;     interrupts' lines are off
;;
;; AX and BX change.
;; Also: X_VIRTUAL (PCAT86), SET_VMODE (PCAT86)
EnterProtectedMode = $F43C8

.scope EnterProtectedMode

;; Also: BIT20_ON (PCAT86)
HaveA20 = $F43D6

;; Also: VMODE (PCAT86)
IsProtected = $F443F

.endscope


;; Function $90: a program begins to wait for a device. AL says which: 0 is the fixed disk, 1 a diskette, 2 the
;; keyboard, $80 a network, $FD a diskette's motor, $FE a printer. An operating system may run another program until
;; function $91 has the same AL, and return with carry = set when that took too long.
;; Out: carry = clear: nobody waited
;; Also: DEVICE_BUSY (PCAT86)
DeviceBusy = $F4457

;; Function $91: an interrupt says that the device in AL is done.
;; Also: INT_COMPLETE (PCAT86)
DeviceDone = $F445B

;; Interrupt $1A: the ticks since midnight, and the clock that has a battery.
;; In: AH = 0 to read the ticks, 1 to set them, 2 to read the time, 3 to set it, 4 to read the date, 5 to set it, 6 to
;;     set the alarm, 7 to turn it off; CX and DX as each function has them
;; Out: carry = set when the clock doesn't work, when the alarm is set already, or, in the versions of 1985, when there
;;     is no such function; CX and DX as each function has them, in the versions of 1985 AH = 0
;;     unless there is no such function
;; Keeps: DS
;; Also: TIME_OF_DAY_1 (PCAT86)
ClockServices = $F445C

.scope ClockServices

Done = $F4471

;; Also: T1_A (PCAT84)
Failed = $F4474

GetTicks = $F4479

PutTicks = $F448C

;; Also: RTC_0 (PCAT84)
TryClock = $F449C

.endscope


;; Function 2.
;; Out: CH = the hours, CL = the minutes, DH = the seconds, all in BCD, DL = 0, carry = set when the clock doesn't work
;; Also: RTC_GET_TIME (PCAT84), RTC_2 (PCAT84)
ReadTime = $F44A7

.scope ReadTime

;; Also: RTC_2A (PCAT84)
IsRunning = $F44AE

.endscope


;; Function 3.
;; In: CH = the hours, CL = the minutes, DH = the seconds, all in BCD, DL = 1 for summer time to begin and end by itself
;; Also: RTC_SET_TIME (PCAT84), RTC_3 (PCAT84)
SetTime = $F44CA

.scope SetTime

;; Also: RTC_3A (PCAT84)
IsRunning = $F44D2

.endscope


;; Function 4. Functions 5 to 7 come by its end.
;; Out: CH = the century, CL = the year, DH = the month, DL = the day, all in BCD, carry = set when the clock doesn't
;;     work
;; Also: RTC_GET_DATE (PCAT84), RTC_4 (PCAT84)
ReadDate = $F4505

.scope ReadDate

;; Also: RTC_4A (PCAT84)
IsRunning = $F450D

;; Also: RTC_1 (PCAT84)
TryOthers = $F4533

.endscope


;; Function 5.
;; In: CH = the century, CL = the year, DH = the month, DL = the day, all in BCD
;; Also: RTC_SET_DATE (PCAT84), RTC_5 (PCAT84)
SetDate = $F4542

.scope SetDate

;; Also: RTC_5A (PCAT84)
IsRunning = $F454A

.endscope


;; Function 6: has interrupt $4A come every day at a time.
;; In: CH = the hours, CL = the minutes, DH = the seconds, all in BCD
;; Out: carry = set when the alarm is on already
;; Also: RTC_SET_ALARM (PCAT84), RTC_6 (PCAT84)
SetAlarm = $F4584

.scope SetAlarm

;; Also: RTC_6A (PCAT84)
NotSet = $F4594

;; Also: RTC_6B (PCAT84)
IsRunning = $F459C

.endscope


;; Function 7.
;; Also: RTC_RESET_ALARM (PCAT84), RTC_7 (PCAT84)
EndAlarm = $F45D1

;; Chooses the next byte of the clock's memory, for <CmosData>.
;; In: DL = the number of the last one
;; Out: DL = the byte's number
;; Also: RTC_TIMEBIOS_SUBR (PCAT84), PORT_INC (PCAT84)
NextClockByte = $F45E7

;; Chooses the byte after the next one of the clock's memory, for <CmosData>. The alarm's bytes are between the time's.
;; In: DL = the number of the last one
;; Out: DL = the byte's number
;; Also: PORT_INC_2 (PCAT84)
NextButOneClockByte = $F45EE

;; Sets the clock going, stopped for its first setting: a crystal of 32,768 Hz, a periodic interrupt 1,024 times a
;; second, and 24 hours.
;; Keeps: DX
;; Also: INITIALIZE_STATUS (PCAT84)
StartClock = $F45F6

;; Waits until the clock doesn't change, which leaves 244 microseconds.
;; Out: carry = set when that takes too long
;; Keeps: CX, DX
;; Also: UPD_IN_IPR (PCAT84)
WaitForClock = $F4613

.scope WaitForClock

;; Also: UPDATE (PCAT84)
Wait = $F4617

;; Also: UPD_IN_PREND (PCAT84)
Done = $F4628

.endscope


;; Interrupt $70: the clock's. It comes 1,024 times a second for <MarkLater> and <WaitForTime>, and once a day for the
;; alarm.
;; Keeps: AX, DS, DI
;; Also: RTC_INT (PCAT86)
ClockInterrupt = $F462A

.scope ClockInterrupt

;; Also: RTC_INT_9 (PCAT84)
TryAlarm = $F4672

;; Also: RTC_INT_10 (PCAT84)
End = $F4679

.endscope


;; Interrupt 8: the timer's, 18.2 times a second. It counts the ticks since midnight, turns the diskette drives' motors
;; off, and calls interrupt $1C for the programs.
;; Keeps: AX, DX, DS
;; Also: TIMER_INT_1 (PCAT86)
TimerInterrupt = $F4684

.scope TimerInterrupt

CountMotor = $F46B1

CallProgram = $F46C2

.endscope


;; Interrupt 5: prints the screen's text. <PrintScreenState> is 1 meanwhile, 0 when it is done, and $FF after an error.
;; Keeps: all
;; Also: PRINT_SCREEN_1 (PCAT86)
PrintScreen = $F46CC

.scope PrintScreen

;; Also: PRI10 (PCAT86)
NextCharacter = $F46F7

;; Also: PRI20 (PCAT86)
HaveCharacter = $F4705

;; Also: PRI70 (PCAT86)
Failed = $F4733

;; Also: PRI90 (PCAT86)
Done = $F473D

.endscope


;; Goes to a new line on the printer.
;; Keeps: CX
;; Also: CRLF (PCAT86)
PrintNewLine = $F4743

;; The part number of one of the two chips, and the copyright.
CompatibilityCopyright = $FE000

;; The address that the 80286's first jump goes to, and the PC's 8088's. It is also the first instruction of the tests.
;; Also: RESET (PCAT86)
OldStart = $FE05B

;; Where <ChecksumRom> returns to in <TestRom>: the first tests have no stack in memory yet, so SP points at this and at
;; the words below.
ChecksumReturn = $FE05E

;; Where <TestMemoryBlock> returns to in <TestLowMemory>.
;; Also: C2 (PCAT86)
LowMemoryReturn = $FE060

;; Where <SendToController> and <WaitForController> return to in <TestKeyboardController>: this and the words below.
;; Also: C8042A (PCAT86)
TestSentReturn = $FE062

;; After the controller's test.
;; Also: OBF_42A (PCAT86)
HaveResultReturn = $FE064

;; After the command to write the command byte.
;; Also: C8042B (PCAT86)
CommandSentReturn = $FE066

;; After the command to read the inputs.
;; Also: C8042C (PCAT86)
InputsAskedReturn = $FE068

;; After the inputs came.
;; Also: OBF_42B (PCAT86)
HaveInputsReturn = $FE06A

;; Also: E0 (PCAT84)
Error101Text = $FE06C

;; Also: E0_A (PCAT84)
Error102Text = $FE085

;; Also: E0_B (PCAT84)
Error103Text = $FE09E

;; Also: VIR_ERR (PCAT84)
Error104Text = $FE0B7

;; Also: CM4 (PCAT84)
Error105Text = $FE0D0

;; Also: E1 (PCAT84)
Error201Text = $FE0E9

;; Also: E1_B (PCAT84)
Error401Text = $FE0FC

;; Also: E1_C (PCAT84)
Error501Text = $FE10C

;; Also: ADERR1 (PCAT84)
Error202Text = $FE11C

;; Also: ADERR (PCAT84)
Error203Text = $FE137

;; An adapter's ROM whose bytes don't add up to 0. Its address comes before.
;; Also: F3A (PCAT86)
RomErrorText = $FE152

;; What follows the kilobytes of memory that are tested.
;; Also: F3B (PCAT86)
KbOkText = $FE15D

;; A parity error in the memory on an adapter.
;; Also: D1 (PCAT84)
ParityCheck2Text = $FE164

;; A parity error in the board's memory.
;; Also: D2 (PCAT84)
ParityCheck1Text = $FE174

;; In place of the address after a parity error, when it can't be found.
;; Also: D2A (PCAT86)
NoAddressText = $FE184

;; After the errors that need not stop the system.
;; Also: F3D (PCAT86)
ResumeText = $FE18B

;; After error 302.
;; Also: F3D1 (PCAT86)
UnlockText = $FE1A1

;; Also: F1 (PCAT84)
Error301Text = $FE1C2

;; Also: LOCK (PCAT84)
Error302Text = $FE1D7

;; Also: F1_A (PCAT84)
Error303Text = $FE1FB

;; Also: F3 (PCAT84)
Error601Text = $FE21F

;; Also: CM1 (PCAT84)
Error161Text = $FE234

;; Also: CM2 (PCAT84)
Error162Text = $FE25D

;; Also: CM3 (PCAT84)
Error163Text = $FE286

;; The ports that a printer can have: on the monochrome adapter, and on a printer adapter set to the first or the
;; second.
;; Also: F4 (PCAT86)
PossiblePrinters = $FE2AC

;; Where the PC's BIOS has <NmiInterrupt>, for programs that go there.
OldNmi = $FE2C3

;; Also: CM4_A (PCAT84)
Error106Text = $FE2C6

;; Also: CM4_B (PCAT84)
Error107Text = $FE2DF

;; Also: CM4_C (PCAT84)
Error108Text = $FE2F8

;; Also: CM4_D (PCAT84)
Error109Text = $FE311

;; Also: E1_A (PCAT84)
Error164Text = $FE32A

;; Also: F1_B (PCAT84)
Error304Text = $FE34E

;; Also: BOOT_INVA (PCAT84)
Error602Text = $FE372

;; Also: F1780 (PCAT86)
Error1780Text = $FE393

;; Also: F1781 (PCAT86)
Error1781Text = $FE3A8

;; Also: F1782 (PCAT86)
Error1782Text = $FE3BD

;; Also: F1790 (PCAT86)
Error1790Text = $FE3DB

;; Also: F1791 (PCAT86)
Error1791Text = $FE3EE

;; The types of fixed disks, from 1, by the numbers in the clock's memory. The size is that of the whole disk.
;; Also: FD_TBL (PCAT86)
DiskTypes = $FE401

;; Where the PC's BIOS has <BootServices>, for programs that go there.
OldBoot = $FE6F2

;; What the 8250's clock is divided by for each speed: 110, 150, 300, 600, 1200, 2400, 4800 and 9600 baud.
;; Also: A1 (PCAT86)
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

;; What the keys with scan codes 1 to 58 are with Ctrl, or $FF for nothing.
;; Also: K8 (PCAT86)
CtrlCharacters = $FE88E

;; What the keys from scan code 59 on give with Ctrl in place of a character: F1 to F10, Num Lock, Scroll Lock, and then
;; the keypad.
;; Also: K9 (PCAT86)
CtrlScanCodes = $FE8C8

;; What the keys with scan codes 1 to 58 are without Shift.
;; Also: K10 (PCAT86)
LowerCharacters = $FE8E1

;; What the keys with scan codes 1 to 58 are with Shift.
;; Also: K11 (PCAT86)
UpperCharacters = $FE91B

;; What F1 to F10 give with Shift.
;; Also: K12 (PCAT86)
ShiftScanCodes = $FE955

;; What F1 to F10 give with Alt.
;; Also: K13 (PCAT86)
AltScanCodes = $FE95F

;; What the keypad's keys are with Num Lock, from scan code 71 on.
;; Also: K14 (PCAT86)
KeypadCharacters = $FE969

;; What the keypad's keys give without Num Lock.
;; Also: K15 (PCAT86)
KeypadScanCodes = $FE976

;; Where the PC's BIOS has <KeyboardInterrupt>, for programs that go there.
OldKeyboardInterrupt = $FE987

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

