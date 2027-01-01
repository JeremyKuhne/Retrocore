; rom: $F0000-$FFFFF sha256=fe1fcde6bff5b56b96ec6aec1efd0895fd34d60cc71de86bf37fb8a8959ba2ab
; gap: $F6000-$FDFFF
; data: $F0000-$F0061
; data: $F00B0-$F00E1
; data: $F0F75-$F0F98
; data: $F11C6-$F12DD
; data: $F1446-$F146D
; data: $F1BC3-$F1BCA
; data: $F1D57-$FE020
; data: $FE054-$FE05A
; data: $FE2A3-$FE2C2
; data: $FE696-$FE6F1
; data: $FE726-$FE738
; data: $FE73C-$FE745
; data: $FE769-$FE784
; data: $FE7B0-$FE82D
; data: $FE831-$FE986
; data: $FE98A-$FE994
; data: $FE9B6-$FE9CD
; data: $FE9F9-$FEC58
; data: $FED62-$FEF56
; data: $FEF5A-$FEFD1
; data: $FEFD5-$FF064
; data: $FF068-$FF840
; data: $FF84B-$FF84C
; data: $FF857-$FF858
; data: $FF8D5-$FF911
; data: $FF96F-$FF974
; data: $FFA17-$FFA18
; data: $FFA68-$FFE6D
; data: $FFE71-$FFEA4
; data: $FFEA8-$FFF22
; data: $FFF4A-$FFF52
; data: $FFFEA-$FFFEF
; data: $FFFF5-$FFFFF
; port: AdapterId
; port: BoardControl
; port: BoardModes
; port: BoardStatus
; port: ColorMode
; port: ColorStatus
; port: DisketteControl
; port: DisketteRate
; port: DisketteState
; port: DmaAddress0
; port: DmaAddress2
; port: DmaByteOrder
; port: DmaCommand
; port: DmaCount0
; port: DmaCount2
; port: DmaMask
; port: DmaMode
; port: DmaPage1
; port: DmaPage2
; port: DmaReset
; port: ExpansionBus
; port: ExpansionData
; port: GamePort
; port: InterruptControl
; port: InterruptMask
; port: KeyboardData
; port: MonochromeMode
; port: MonochromeStatus
; port: NmiMask
; port: StartupCode
; port: Timer0
; port: Timer1
; port: Timer2
; port: TimerControl
;; The names of the IBM PC XT's BIOS of May 9, 1986, $F0000-$FFFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8086

;; The drive has 80 tracks.
;; Also: TRK_CAPA (PCAT86)
DRIVE_80_TRACKS = 1

;; There is no such function.
;; Also: BAD_CMD (PCAT86)
ERROR_COMMAND = 1

;; In <DriveKinds>: the diskette adapter knows the diskettes' data rates.
;; Also: DUAL (PCAT86)
MANY_RATES = 1

;; In <ShiftKeysDown>: the System Request key is down.
;; Also: SYS_SHIFT (PCAT86)
SYSTEM_KEY_DOWN = 4

;; Another diskette may have been put in.
;; Also: MEDIA_CHANGE (PCAT86)
ERROR_CHANGED = 6

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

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

;; Goes to the line's start.
;; Also: CR (PCAT86)
CARRIAGE_RETURN = 13

;; In <KeyboardType>: the keyboard has 101 or 102 keys.
;; Also: KBX (PCAT86)
ENHANCED_KEYBOARD = 16

;; The segment of the stack that the startup uses.
;; Also: STACK (PCTR83)
STARTUP_STACK = 48

;; A track that a drive with 40 doesn't have, so its head comes to the stop before.
;; Also: TRK_SLAP (PCAT86)
STOP_TRACK = 48

;; The segment of the BIOS's variables.
;; Also: DATA (PCAT86)
BIOS_DATA = 64

;; 300,000 bits a second, for 360K diskettes in a 1.2 MB drive, which turns faster.
;; Also: RATE_300 (PCAT86)
RATE_300K = 64

;; In <DrivesAtHome>: the diskette controller has interrupted.
;; Also: INT_FLAG (PCAT86)
DISKETTE_INTERRUPT = 128

;; The adapter or the drive didn't answer.
;; Also: TIME_OUT (PCAT86)
ERROR_TIME_OUT = 128

;; In <ShiftState>: Ins has turned inserting on.
;; Also: INS_STATE (PCAT86)
INSERT_ON = 128

;; 250,000 bits a second, for a 360K drive and for 720K diskettes.
;; Also: RATE_250 (PCAT86)
RATE_250K = 128

;; In <KeyboardType>: the two bytes that say what the keyboard is are to come.
;; Also: RD_ID (PCAT86)
READING_IDENTITY = 128

;; In <MotorsOn>: the operation writes, so the motor has to be at speed first.
WRITING = 128

;; What the machine has: bit 7, a fixed disk that uses channel 3 of the DMA controller; 6, a second interrupt
;; controller; 5, a clock with a battery; 4, a call of interrupt $15 for each key. Version 1 has bit 6 in the
;; place of bit 7.
XT_FEATURES = 144

;; The data rate: 0, <RATE_300K> or <RATE_250K>.
;; Also: RATE_MSK (PCAT86), SEND_MSK (PCAT86)
RATE_BITS = 192

;; Comes before the code of a key that the first PC's keyboard doesn't have.
;; Also: MC_E0 (PCAT86)
MARK_E0 = 224

;; Comes before the codes of the Pause key.
;; Also: MC_E1 (PCAT86)
MARK_E1 = 225

;; In <RestartFlag>: start again without testing the memory.
WARM_START = 4660

;; The segment that the ROMs are in.
;; Also: CODE (PCAT86)
BIOS_SEGMENT = 61440

;; The address of the segment that the ROMs are in. A label less this is its offset there.
ROM_BASE = 983040

;; Channel 0's address.
;; Also: DMA (PCAT86)
DmaAddress0 = $00

;; The first port of each of up to four serial adapters, a word each, or 0.
;; Also: RS232_BASE (PCAT86)
SerialPorts = $00

;; Channel 0's count, less 1.
DmaCount0 = $01

;; The second one: the head's load time.
;; Also: MD_SPEC2 (PCAT86)
MediaSpecify2 = $01

;; Channel 2's address: the diskette.
DmaAddress2 = $04

;; The sectors of a track.
;; Also: MD_SEC_TRK (PCAT86)
MediaSectors = $04

;; Channel 2's count, less 1.
DmaCount2 = $05

;; The gap between two sectors, for reading and writing.
;; Also: MD_GAP (PCAT86)
MediaGap = $05

;; The command register, and the status when it is read.
;; Also: DMA08 (PCAT86)
DmaCommand = $08

;; The vector of the interrupt that can't be masked, which the memory's parity check raises.
;; Also: NMI_PTR (PCAT86)
NmiVector = $08

;; The first port of each of up to four printers, a word each, or 0.
;; Also: PRINTER_BASE (PCAT86)
PrinterPorts = $08

;; Turns a channel, in bits 0 and 1, on, or off with bit 2.
DmaMask = $0A

;; A channel's mode, with the channel in bits 0 and 1.
DmaMode = $0B

;; The number of the last track.
;; Also: MD_MAX_TRK (PCAT86)
MediaLastTrack = $0B

;; Any write makes the next byte of an address or count the low one.
DmaByteOrder = $0C

;; The data rate, as in <RATE_BITS>.
;; Also: MD_RATE (PCAT86)
MediaRate = $0C

;; Any write resets the controller.
DmaReset = $0D

;; What the machine has, as interrupt $11 answers: bit 0, diskette drives; 1, an 8087; 4 and 5, the display; 6 and 7,
;; the number of diskette drives, less 1; 9 to 11, serial adapters; 12, a game adapter; 14 and 15, printers.
;; Also: EQUIP_FLAG (PCAT86)
Equipment = $10

;; 1 when the factory's plug is there. The startup then leaves out the keyboard's test and the beep, blinks a light, and
;; stops at a fault.
;; Also: MFG_TST (PCTR83)
FactoryTest = $12

;; The kilobytes of memory from address 0, up to 640.
;; Also: MEMORY_SIZE (PCAT86)
MemorySize = $13

;; The vector of the interrupt that prints the screen.
;; Also: INT5_PTR (PCAT86)
PrintScreenVector = $14

;; The number of the test that failed, or the high byte of the bad memory's segment, for the factory's equipment.
;; Also: MFG_ERR_FLAG (XTTR83)
FactoryError = $15

;; The shift keys that are down and the locks that are on: <INSERT_ON> and those after it.
;; Also: KB_FLAG (PCAT86)
ShiftState = $17

;; The lock keys that are down now, <SYSTEM_KEY_DOWN> and <PAUSED>.
;; Also: KB_FLAG_1 (PCAT86)
ShiftKeysDown = $18

;; The character code typed so far with the Alt key and the keypad's digits.
;; Also: ALT_INPUT (PCAT86)
KeypadCode = $19

;; Where the next key's code is taken from <KeyBuffer>. The buffer is empty when this is <KeyBufferTail>.
;; Also: BUFFER_HEAD (PCAT86)
KeyBufferHead = $1A

;; Where the next key's code goes into <KeyBuffer>.
;; Also: BUFFER_TAIL (PCAT86)
KeyBufferTail = $1C

;; The keys typed ahead, up to 15: a word each, the character and then the scan code.
;; Also: KB_BUFFER (PCAT86)
KeyBuffer = $1E

;; The controller's commands.
;; Also: INTA00 (PCTR83)
InterruptControl = $20

;; The vector of the timer's interrupt, the first of the interrupt controller's eight.
;; Also: INT_PTR (PCAT86)
TimerVector = $20

;; A 1 for each of the first controller's eight interrupts that is held off: bit 0, the timer; 1, the keyboard; 4, the
;; first serial adapter; 6, the diskette.
;; Also: INTA01 (PCAT86)
InterruptMask = $21

;; Bits 0 to 3 are 1 for a drive whose head has been to track 0 since the last reset. Bit 7 is <DISKETTE_INTERRUPT>.
;; Also: SEEK_STATUS (PCAT86)
DrivesAtHome = $3E

;; Bits 0 to 3 are 1 for a drive whose motor is on. Bits 4 and 5 are the drive that is chosen. Bit 7 is <WRITING>.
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

;; Up to seven bytes of status from the diskette controller. The fixed disk adapter's ROM of
;; 1982 keeps its commands here too.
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

;; A key's code from the keyboard.
;; Also: PORT_A (PCAT86), KBD_IN (PCAT84), KB_DATA (PCAT84)
KeyboardData = $60

;; What the startup tests now, or the fault that stopped it: the same port, which the board can also write to.
StartupCode = $60

;; Bit 0, counter 2 counts; 1, it drives the speaker; 2, no use; 3, which switches <BoardStatus> shows; 4 and 5, no
;; parity checks of the board's memory and of the expansion bus; 6, the keyboard's clock may run; 7, clear the keyboard.
;; Also: PORT_B (PCTR83)
BoardControl = $61

;; Bits 0 to 3, switches; 4, the speaker's line; 5, counter 2's output; 6, a parity error on the expansion bus; 7, one
;; on the board.
;; Also: PORT_C (PCTR83)
BoardStatus = $62

;; The page that shows.
;; Also: ACTIVE_PAGE (PCAT86)
DisplayPage = $62

;; The 8255's control register.
;; Also: CMD_PORT (PCTR83)
BoardModes = $63

;; The port of the display adapter's 6845: $3D4, or $3B4 for the monochrome one.
;; Also: ADDR_6845 (PCAT86)
CrtcPort = $63

;; What was last written to the adapter's mode register.
;; Also: CRT_MODE_SET (PCAT86)
ModeRegister = $65

;; What was last written to the color adapter's color register.
;; Also: CRT_PALETTE (PCAT86)
ColorRegister = $66

;; The address that <StartRom> calls, an offset and then a segment.
;; Also: IO_ROM_INIT (XTTR83)
RomEntry = $67

;; What <UnexpectedInterrupt> found: a 1 for the hardware's interrupt that came, or $FF when it was no such interrupt.
;; Also: INTR_FLAG (XTTR83)
InterruptSeen = $6B

;; The timer's ticks since midnight, or since the machine started: 32 bits, of which this is the low word.
;; Also: TIMER_LOW (PCAT86)
Ticks = $6C

;; The high word of <Ticks>.
;; Also: TIMER_HIGH (PCAT86)
TicksHigh = $6E

;; 1 when 24 hours have gone by since the time was last read.
;; Also: TIMER_OFL (PCAT86)
MidnightPassed = $70

;; The vector that <TimerInterrupt> calls, for programs to take.
TickVector = $70

;; Bit 7 is 1 after Ctrl and Break.
;; Also: BIOS_BREAK (PCAT86)
BreakPressed = $71

;; <WARM_START> when Ctrl, Alt and Del restart the machine.
;; Also: RESET_FLAG (PCAT86)
RestartFlag = $72

;; Where <ModeTables> is.
;; Also: PARM_PTR (PCAT86)
ModeTableVector = $74

;; Where the diskette drives' table is, like <DisketteTable>.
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

;; The offset of the keyboard buffer's start.
;; Also: BUFFER_START (PCAT86)
KeyBufferStart = $80

;; Bits 16 to 19 of channel 2's addresses.
;; Also: DMA_PAGE (PCAT86)
DmaPage2 = $81

;; The offset of the keyboard buffer's end.
;; Also: BUFFER_END (PCAT86)
KeyBufferEnd = $82

;; Bits 16 to 19 of channel 1's addresses.
DmaPage1 = $83

;; The number of the screen's last row, 24.
;; Also: ROWS (PCAT86)
LastRow = $84

;; The diskette's data rate that was last written to <DisketteRate>, in bits 6 and 7. Bits 2 and 3 are
;; <LAST_RATE_BITS>.
;; Also: LASTRATE (PCAT86)
LastDataRate = $8B

;; What is known of the diskette drives themselves, <DRIVE_80_TRACKS> and the two after it, the second drive's four bits
;; up. Before the drives are looked at, bit 0 is <MANY_RATES>.
;; Also: HF_CNTRL (PCAT86)
DriveKinds = $8F

;; What is known of each diskette drive and its diskette, a byte each: two with the AT's adapter, up to four with the
;; PC's.
;; Also: DSK_STATE (PCAT86)
DriveStates = $90

;; The track that each of the two diskette drives' heads is on, a byte each.
;; Also: DSK_TRK (PCAT86)
DriveTracks = $94

;; What the keyboard is, and which marks came before a key: <READING_IDENTITY> and those after it.
;; Also: KB_FLAG_3 (PCAT86)
KeyboardType = $96

;; Bit 7 lets the interrupt that can't be masked through.
NmiMask = $A0

;; The AT's: bit 0 is 1 while a wait by its clock goes on, and bit 7 when one is over. Here <SetUpDiskettes> sets bit
;; 0 for a while, as on the AT, and nothing reads it.
;; Also: RTC_WAIT_FLAG (PCAT86)
WaitState = $A0

;; The days since the machine started, or since they were set: one more at each midnight.
;; Also: DAY_COUNT (XTTR86)
Days = $CE

;; 1 while the screen is being printed, and $FF after an error.
;; Also: STATUS_BYTE (PCAT86)
PrintScreenState = $0100

;; The game adapter: the sticks in bits 0 to 3, and the buttons in 4 to 7.
GamePort = $0201

;; The expansion unit's data latch.
ExpansionData = $0210

;; What the expansion unit saw on the bus: the data, and at the next two ports the address's high and low bytes.
ExpansionBus = $0214

;; The monochrome adapter's mode register.
MonochromeMode = $03B8

;; The monochrome adapter's status.
MonochromeStatus = $03BA

;; The color adapter's mode register.
ColorMode = $03D8

;; The color adapter's status: bit 0, the memory may be used without snow; 1, the light pen's trigger; 2, the light
;; pen's switch; 3, the vertical retrace.
ColorStatus = $03DA

;; What kind of diskette adapter there is: $50 in the high five bits is one that has several data rates.
AdapterId = $03F1

;; The diskette adapter's register: bits 0 and 1, a drive; 2, no reset; 3, interrupts and DMA; 4 to 7, the drives'
;; motors.
DisketteControl = $03F2

;; The diskette controller's status: bit 4, busy; 6, the next byte comes from it; 7, it is ready to pass
;; a byte.
DisketteState = $03F4

;; When written, the data rate: 0, 500,000 bits a second; 1, 300,000; 2, 250,000. When read, bit 7 is 1 after the
;; diskette was changed.
DisketteRate = $03F7

;; Where the program goes that a factory's machine sends in place of the keyboard, in segment 0.
;; Also: MFG_TEST_RTN (PCAT86)
FactoryProgram = $0500

;; Where the first sector of a diskette or a fixed disk goes, in segment 0.
;; Also: BOOT_LOCN (PCAT86)
BootSector = $7C00

;; The chips' part numbers, which in the later version come with the numbers that they replace, and the copyright.
PartNumbers = $F0000

;; Which media each type of drive takes: the type, as the settings have it, with bit 7 when it isn't the usual medium
;; of the drive, and where the medium's parameters are.
;; Also: DR_TYPE (PCAT86)
DriveMedia = $F0050

;; Interrupt $40, and $13 when there is no fixed disk: the diskettes' services.
;; In: AH = 0 to reset the adapter, 1 to read the last status, 2 to read sectors, 3 to write, 4 to verify, 5 to format a
;;     track, 8 to read a drive's parameters, $15 to read its kind, $16 to see whether the diskette was changed, $17 to
;;     set the kind of diskette to format, $18 to set the medium to format, AL = the number of sectors, CH = the track,
;;     CL = the first sector, DH = the head, DL = the drive, 0 to 3, ES:BX = the memory
;; Out: AH = <DisketteStatus>, or the drive's kind for function $15, carry = set after an error, AL = the sectors that
;;     were moved
;; Keeps: SI, BP, DS
;;
;; BX, CX, DX, DI and ES stay too, unless <ReadDriveParameters> or <SetFormatMedium> gives something back in them.
;;
;; Inside, BP points at the caller's CX, BX, DX, DI and BP, in this order, DI is the drive, and SI has the number of
;; sectors in its low byte and the head in its high one.
;; Also: DISKETTE_IO_1 (PCAT86)
DisketteServices = $F0062

.scope DisketteServices

;; Also: OK_FUNC (PCAT86)
HaveFunction = $F0076

;; Also: OK_DRV (PCAT86)
HaveDrive = $F0087

.endscope


;; What <DisketteServices> calls, by AH.
;; Also: FNC_TAB (PCAT86)
DisketteFunctions = $F00B0

;; Function 0: resets the diskette adapter. Each drive's head goes to track 0 before its next use.
;; <DisketteServices> says what comes back.
;; Keeps: DI
;; Also: DISK_RESET (PCAT86)
ResetDiskettes = $F00E2

.scope ResetDiskettes

;; Also: NXT_DRV (PCAT86)
NextDrive = $F0109

;; Also: RESBAC (PCAT86)
Done = $F012A

;; Also: DR_POP_ERR (PCAT86)
PopAndFail = $F0132

;; Also: DR_ERR (PCAT86)
Fail = $F0133

.endscope


;; Function 1: gives the status of the last operation.
;; Also: DISK_STATUS (PCAT86)
ReadDisketteStatus = $F013A

;; Function 2.
;; Also: DISK_READ (PCAT86)
ReadSectors = $F0146

;; Function 3.
;; Also: DISK_WRITE (PCAT86)
WriteSectors = $F0152

;; Function 4: reads sectors, and drops the data.
;; Also: DISK_VERF (PCAT86)
VerifySectors = $F015E

;; Function 5. The memory has four bytes for each sector of the track: its track, head, number, and size.
;; Also: DISK_FORMAT (PCAT86)
FormatTrack = $F016A

.scope FormatTrack

;; Also: NO_CHG_CHECK (XTTR86)
Specify = $F0181

;; Also: FM_WR (PCAT86)
RateGood = $F018C

;; Also: FM_DON (PCAT86)
Done = $F01C2

.endscope


;; There is no such function.
;; Also: FNC_ERR (PCAT86)
RefuseFunction = $F01CD

;; Function 8.
;; Out: AX = 0, BL = the drive's type, or 0 when the settings don't have one, CH = the last track, CL = the sectors of a
;;     track, DH = the last head, DL = the number of drives, ES:DI = the parameters for <DisketteTableVector>; all but
;;     DL 0 when the drive isn't there
;;
;; With the PC's adapter, a number up to 3 counts as a drive that is there as soon as the machine has one.
;;
;; A fixed disk's number is an error, which <DisketteStatus> doesn't get.
;; Also: DISK_PARMS (PCAT86)
ReadDriveParameters = $F01D7

.scope ReadDriveParameters

;; Also: DISK_P2 (PCAT86)
IsDiskette = $F01E3

;; Also: DPI_CONT (XTTR86)
KnowsDrive = $F0209

;; Also: CHK_EST (PCAT86)
TryState = $F022D

;; Also: USE_EST (PCAT86)
UseState = $F0236

;; Also: PARM144 (PCAT86), PARM_HDR_80T (XTTR86)
Use1440K = $F0252

;; Also: STO_CX (PCAT86)
KeepSize = $F025F

;; Also: ES_DI (PCAT86)
KeepTable = $F0262

;; Also: DP_OUT (PCAT86)
Done = $F0269

;; Also: NON_DRV (PCAT86)
NoDrives = $F0270

;; Also: NON_DRV1 (PCAT86)
NotThere = $F0274

;; Also: NON_DRV2 (PCAT86)
GiveZeros = $F0283

;; Also: USE_EST2 (PCAT86)
HighRate = $F0292

;; Also: DET_PARMS (XTTR86)
BySwitches = $F02A6

;; Also: SET_TYP1 (XTTR86)
HaveKind = $F02BC

.endscope


;; Function $15.
;; Out: AH = 0 when there is no such drive, 1 for one that doesn't know that its diskette was changed, 2 for one that
;;     does
;;
;; A fault of version 1, which version 2 corrects: with the PC's adapter, AH = 1 for every number up to 3 as soon as
;; there is one drive.
;; Also: DISK_TYPE (PCAT86)
ReadDriveKind = $F02CC

.scope ReadDriveKind

;; Also: DT_BACK (PCAT86)
Done = $F02E8

;; Also: DISK_TYPE_EX (XTTR86)
Give = $F02ED

;; Also: NO_CHNG (XTTR86)
BySwitches = $F02F3

.endscope


;; Function $16: sees whether the diskette was changed, which a drive with 40 tracks can't say, so that it always was.
;; Also: DISK_CHANGE (PCAT86)
ReadChanged = $F030A

.scope ReadChanged

;; Also: SETIT (PCAT86)
Changed = $F0328

;; Also: FINIS (PCAT86)
Done = $F032D

;; Also: DC_NON (PCAT86)
NoDrive = $F0338

.endscope


;; Function $17: says what diskette is to be formatted, and in what drive.
;; In: AL = 1 for 360K in a 360K drive, 2 for 360K in a 1.2 MB drive, 3 for 1.2 MB, 4 for 720K
;; Also: FORMAT_SET (PCAT86)
SetFormatKind = $F033F

.scope SetFormatKind

;; Also: NOT_320 (PCAT86)
TryMixed = $F0358

;; Also: NOT_320_12 (PCAT86)
Try1200K = $F0373

;; Also: NOT_12 (PCAT86)
Try720K = $F037D

;; Also: ASSUME (PCAT86)
At250K = $F0390

;; Also: OR_IT_IN (PCAT86)
KeepState = $F0392

;; Also: FS_ERR (PCAT86)
Refuse = $F03A0

.endscope


;; Function $18: finds the medium for a drive by its size, for the format that follows.
;; In: CH = the last track, CL = the sectors of a track
;; Out: ES:DI = the parameters for <DisketteTableVector>, as they were when no medium fits
;; Also: SET_MEDIA (PCAT86)
SetFormatMedium = $F03A7

.scope SetFormatMedium

;; Also: MD_SET (PCAT86)
HaveRate = $F03EB

;; Also: SM_RTN (PCAT86)
Done = $F03FD

.endscope


;; Finds the usual medium of a type of drive.
;; In: AL = the type
;; Out: BX = the medium's parameters, carry = set when there is no such type
;; Keeps: AX, CX
;; Also: DR_TYPE_CHECK (PCAT86)
FindMedium = $F040B

.scope FindMedium

;; Also: TYPE_CHK (PCAT86)
NextType = $F0412

;; Also: DR_TYPE_VALID (PCAT86)
Found = $F0423

;; Also: TYPE_RTN (PCAT86)
Done = $F0428

.endscope


;; Gives the diskette controller the times for the head, from the table at <DisketteTableVector>.
;; Also: SEND_SPEC (PCAT86)
SendSpecify = $F042B

.scope SendSpecify

;; Also: SPECBAC (PCAT86)
Done = $F0445

.endscope


;; Gives the diskette controller the times for the head, from a medium's parameters.
;; In: CS:BX = the parameters
;; Also: SEND_SPEC_MD (PCAT86)
SendMediumSpecify = $F0446

.scope SendMediumSpecify

;; Also: SPEC_ESBAC (PCAT86)
Done = $F045D

.endscope


;; Changes a drive's byte in <DriveStates> from what programs see to what the services use, whose bits 0 to 2 are from
;; <DriveKinds>. Finds out what the drive is when nothing is known.
;; In: DI = the drive
;; Also: XLAT_NEW (PCAT86)
UnpackState = $F045E

.scope UnpackState

;; Also: XN_OUT (PCAT86)
Done = $F0487

;; Also: DO_DET (PCAT86)
Detect = $F0488

.endscope


;; Changes a drive's byte in <DriveStates> back to what programs see, and keeps what the drive is in <DriveKinds>.
;; In: DI = the drive
;; Keeps: DI
;; Also: XLAT_OLD (PCAT86)
PackState = $F048C

.scope PackState

;; Also: SAVE_SET (PCAT86)
HaveKind = $F04C5

;; Also: UNKNO (PCAT86)
Other = $F04DF

;; Also: CHK_144 (PCAT86), CHK_HDR_80T (XTTR86)
At500K = $F04E3

;; Also: CHK_250 (PCAT86)
At250K = $F04F0

;; Also: TST_DET (PCAT86)
IsKnown = $F04FC

;; Also: AL_SET (PCAT86)
Keep = $F0503

;; Also: XO_OUT (PCAT86)
Done = $F050C

.endscope


;; Reads, writes or verifies sectors, and tries the diskette's data rates in turn until one works. <DisketteServices>
;; says what comes back.
;; In: AH = the controller's command, AL = the DMA controller's mode
;; Also: RD_WR_VF (PCAT86)
MoveSectors = $F050D

.scope MoveSectors

;; Also: DO_AGAIN (PCAT86)
TryAgain = $F0515

;; Also: RWV (PCAT86)
SameDiskette = $F0526

;; Also: RWV_DR_SEARCH (PCAT86)
NextMedium = $F0540

;; Also: RWV_DR_FND (PCAT86)
HaveTable = $F054C

;; Also: RWV_NXT_MD (PCAT86)
TryNext = $F0557

;; Also: RWV_ASSUME (PCAT86)
Assume = $F0564

;; Also: RWV_MD_FND (PCAT86)
Found = $F0574

;; Also: RWV_MD_FND1 (PCAT86)
HaveMedium = $F0577

;; Also: RWV_DBL (PCAT86)
RateGood = $F0582

;; Also: CHK_RET (PCAT86)
Ended = $F05A3

;; Also: RWV_END (PCAT86)
Finish = $F05AC

;; Also: RWV_BAC (PCAT86)
Done = $F05B2

.endscope


;; Chooses the data rate to try first, and the one to end with, when the diskette isn't known.
;; In: DI = the drive
;; Also: SETUP_STATE (PCAT86)
ChooseFirstRate = $F05BB

.scope ChooseFirstRate

;; Also: AX_SET (PCAT86)
Keep = $F05DF

.endscope


;; Chooses the data rate for a format, unless the diskette is known already. The AT does it by the drive's type, which
;; most of this is for. But <ReadDriveType> never gives one where there is more than one rate, so here the drive's
;; <DriveStates> only becomes 0.
;; In: DI = the drive
;; Also: FMT_INIT (PCAT86)
ChooseFormatRate = $F05FA

.scope ChooseFormatRate

;; Also: N_360 (PCAT86)
Try1200K = $F0621

;; Also: F1_RATE (PCAT86)
At500K = $F0625

;; Also: N_12 (PCAT86)
Try720K = $F062A

;; Also: N_720 (PCAT86)
Try1440K = $F063D

;; Also: ISNT_12 (PCAT86)
At250K = $F0643

;; Also: SKP_STATE (PCAT86)
Keep = $F0646

;; Also: F1_OUT (PCAT86)
Done = $F064A

;; Also: CL_DRV (PCAT86)
BadType = $F064B

.endscope


;; Sees whether the diskette was changed. If so nothing is known of it, and the drive is made to forget the change,
;; which takes a step of its head.
;; In: DI = the drive
;; Out: carry = set when it was changed, and <DisketteStatus> = <ERROR_CHANGED>, or <ERROR_TIME_OUT> when there is no
;;     diskette
;; Also: MED_CHANGE (PCAT86)
CheckChange = $F064F

.scope CheckChange

;; Also: OK_4 (PCAT86)
NoDiskette = $F0688

;; Also: OK_2 (PCAT86)
Changed = $F068D

;; Also: MC_OUT (PCAT86)
Same = $F068F

.endscope


;; Sets the diskettes' data rate to the drive's.
;; In: DI = the drive
;; Keeps: DI
;; Also: SEND_RATE (PCAT86)
SendRate = $F0691

.scope SendRate

;; Also: C_S_OUT (XTTR86)
Return = $F06B1

.endscope


;; Sees whether the data rate is the drive's already.
;; In: DI = the drive
;; Out: zero = set when it is
;; Keeps: AX
;; Also: CHK_LASTRATE (PCAT86)
IsRateSet = $F06B2

;; Sets up the DMA controller for the sectors.
;; In: AL = the controller's mode, $46 to read a diskette, $4A to write it, and $42 to drop what it reads
;; Out: carry = set when the memory crosses an address of whole 64K, which a DMA channel can't, interrupt = set
;; Also: DMA_SETUP (PCAT86)
SetUpDma = $F06C2

.scope SetUpDma

;; Also: NOT_VERF (PCAT86)
NotVerify = $F06D1

;; Also: NO_BAD (PCAT86)
Done = $F0724

.endscope


;; Starts the motor, moves the head, and sends the first two bytes of a command.
;; In: AH = the command
;; Out: carry = set after an error
;; Also: NEC_INIT (PCAT86)
StartCommand = $F0725

.scope StartCommand

;; Also: ER_1 (PCAT86)
Done = $F074A

.endscope


;; Sends the rest of a command to read or write: the track, head, sector, size, the track's last sector, the gap, and
;; the data's length for sectors of 128 bytes.
;; In: CS:BX = the medium's parameters
;; Out: carry = set after an error
;; Also: RWV_COM (PCAT86)
SendSectorCommand = $F074B

.scope SendSectorCommand

;; Also: R15 (PCAT86)
SendGap = $F0774

;; Also: ER_2 (PCAT86)
Done = $F0780

.endscope


;; Waits for the end of a command, reads its results, and turns them into <DisketteStatus>.
;; Out: carry = set after an error
;; Also: NEC_TERM (PCAT86)
EndCommand = $F0781

.scope EndCommand

;; Also: SET_END (PCAT86)
Done = $F07CA

;; Also: SET_END_POP (PCAT86)
PopAndEnd = $F07D2

.endscope


;; Keeps, after an operation without an error, that the diskette is known, and the drive by the rate that worked.
;; In: DI = the drive
;; Also: DSTATE (PCAT86)
KeepWhatWorked = $F07D5

.scope KeepWhatWorked

;; Also: M_12 (PCAT86)
ManyRates = $F0812

;; Also: SETBAC (PCAT86)
Done = $F0817

.endscope


;; After an error with a diskette that isn't known, chooses the next data rate.
;; In: DI = the drive
;; Out: carry = set when there is one to try
;; Also: RETRY (PCAT86)
TryNextRate = $F0818

.scope TryNextRate

;; Also: NO_RETRY (PCAT86)
GiveUp = $F085D

.endscope


;; Counts the sectors that were moved, by where the controller stopped.
;; Out: AL = the number, 0 after an error
;; Also: NUM_TRANS (PCAT86)
CountSectors = $F085F

.scope CountSectors

;; Also: DIF_HD (PCAT86)
OneTrackMore = $F0884

;; Also: SAME_TRK (PCAT86)
Subtract = $F0886

;; Also: NT_OUT (PCAT86)
Done = $F088B

.endscope


;; Sets how long the motor stays on, and gives the status.
;; Out: AH = <DisketteStatus>, AL = 0 after an error, carry = set after an error
;; Also: SETUP_END (PCAT86)
EndService = $F088C

.scope EndService

;; Also: NUN_ERR (PCAT86)
NoError = $F08A1

.endscope


;; Finds out, when the diskette isn't known, whether it has 40 tracks in a drive of 80: reads the track's number in a
;; sector's mark, and compares it with where the head is.
;; In: DI = the drive
;; Out: carry = set after an error
;; Also: SETUP_DBL (PCAT86)
CheckTracks = $F08A6

.scope CheckTracks

;; Also: CNT_OK (PCAT86)
NextSide = $F08D4

;; Also: SD_ERR (PCAT86)
Fail = $F08FD

;; Also: DO_CHK (PCAT86)
Found = $F08FF

;; Also: NO_DBL (PCAT86)
Done = $F0912

.endscope


;; Reads the next sector's mark at the head: its track, head, number and size, to the end of <ControllerStatus>.
;; In: DI = the drive, and the head in bit 2
;; Out: carry = set after an error
;; Also: READ_ID (PCAT86)
ReadSectorMark = $F0914

.scope ReadSectorMark

;; Also: ER_3 (PCAT86)
Done = $F0928

.endscope


;; Finds a diskette drive's type: whether it is there by the switches, and its tracks by <DriveStates>.
;; In: DI = the drive
;; Out: AL = the type: 0 for no drive, 1 for 360K, 3 for 720K, carry = set when the adapter has more than one rate, so
;;     that the type isn't known, and then AL = the last drive's number
;; Also: CMOS_TYPE (PCAT86)
ReadDriveType = $F0929

.scope ReadDriveType

;; Also: TYP_ZERO (XTTR86)
NoDrive = $F0952

;; Also: CR1 (XTTR86)
Return = $F0954

;; Also: CR2 (XTTR86)
Unknown = $F0955

.endscope


;; Reads a byte of the table that <DisketteTableVector> points at: 0 and 1, the head's times; 2, how long the motor
;; stays on; 3, the sectors' size; 4, their number in a track; 5, the gap; 6, the data's length; 7, the gap for a
;; format; 8, the byte that fills it; 9, the time for the head to settle; 10, the time for the motor to start.
;; In: DL = the byte's number
;; Out: AH = the byte, AL = 0, DH = 0
;; Keeps: BX, CX, DL
;; Also: GET_PARM (PCAT86)
ReadTableByte = $F0958

;; Turns a drive's motor on, and waits for its speed when it was off.
;; In: DI = the drive
;; Also: MOTOR_ON (PCAT86)
StartMotor = $F096D

.scope StartMotor

;; Also: M_WAIT (PCAT86)
WaitForSpeed = $F0987

;; Also: GP2 (XTTR86)
HaveTime = $F0996

;; Also: MOT_IS_ON (PCAT86)
Done = $F09B6

.endscope


;; Turns a drive's motor on, and chooses the drive.
;; In: DI = the drive
;; Out: carry = clear when the motor was off, so that it needs time
;; Also: TURN_ON (PCAT86)
TurnMotorOn = $F09B8

.scope TurnMotorOn

;; Also: TURN_IT_ON (PCAT86)
TurnOn = $F09DD

;; Also: NO_MOT_WAIT (PCAT86)
IsOn = $F0A0E

.endscope


;; Waits for the head to settle after a move. For writing, a time below 15 milliseconds in the table counts as 15.
;; Also: HD_WAIT (PCAT86)
WaitForHead = $F0A11

.scope WaitForHead

;; Also: ISNT_WRITE (PCAT86)
Reading = $F0A26

;; Also: DO_WAT (PCAT86)
Wait = $F0A2A

;; Also: HW_DONE (PCAT86)
Done = $F0A49

.endscope


;; Sends a byte to the diskette controller. After a time out it doesn't return to its caller, but to the address that
;; the caller has on the stack.
;; In: AH = the byte
;; Out: carry = set after a time out, and <DisketteStatus> = <ERROR_TIME_OUT>, AH = changed after a time out
;; Also: NEC_OUTPUT (PCAT86)
SendToDiskette = $F0A4A

;; Moves a drive's head to a track, by way of track 0 the first time.
;; In: DI = the drive, CH = the track
;; Out: carry = set after an error
;; Also: SEEK (PCAT86)
MoveHead = $F0A6E

.scope MoveHead

;; Also: AFT_RECAL (PCAT86)
IsHome = $F0A95

;; Also: R7 (PCAT86)
HaveTrack = $F0AB1

;; Also: DO_WAIT (PCAT86)
Settle = $F0ACF

;; Also: RB (PCAT86)
Done = $F0AD4

;; Also: NEC_ERR (PCAT86)
Failed = $F0AD5

.endscope


;; Moves a drive's head to track 0.
;; In: DI = the drive
;; Out: carry = set after an error
;; Keeps: CX
;; Also: RECAL (PCAT86)
GoHome = $F0AD6

.scope GoHome

;; Also: RC_BACK (PCAT86)
Done = $F0AEB

.endscope


;; Waits for the head to arrive, and asks the controller whether it did.
;; Out: carry = set after an error
;; Also: CHK_STAT_2 (PCAT86)
EndMove = $F0AED

.scope EndMove

;; Also: CS_BACK (PCAT86)
Done = $F0B0B

.endscope


;; Waits up to about two seconds for the diskette's interrupt.
;; Out: carry = set after a time out
;; Also: WAIT_INT (PCAT86)
WaitForDiskette = $F0B14

;; Reads the diskette controller's results to <ControllerStatus>.
;; Out: carry = set after an error
;; Keeps: DI
;; Also: RESULTS (PCAT86)
ReadResults = $F0B3C

.scope ReadResults

;; Also: R10 (PCAT86)
NextByte = $F0B45

;; Also: POPRES (PCAT86)
Done = $F0B79

.endscope


;; Reads the line that a drive has for a change of its diskette.
;; In: DI = the drive
;; Out: zero = clear when it was changed
;; Also: READ_DSKCHNG (PCAT86)
ReadChange = $F0B7B

;; Finds out whether a drive has 40 tracks or 80. Moves the head from track 0 to <STOP_TRACK>, which one with 40 doesn't
;; reach, and back to <SLOW_TRACK>, and then a track at a time. It is at home too early if it had fewer.
;; In: DI = the drive
;; Also: DRIVE_DET (PCAT86)
DetectDrive = $F0B85

.scope DetectDrive

;; Also: SK_GIN (PCAT86)
NextTrack = $F0B96

;; Also: IS_80 (PCAT86)
Has80Tracks = $F0BC6

;; Also: DD_BAC (PCAT86)
Done = $F0BCB

;; Also: POP_BAC (PCAT86)
PopAndEnd = $F0BCC

.endscope


;; Interrupt $0E: the diskette controller has ended a command.
;; Keeps: AX, DS
;; Also: DISK_INT_1 (PCAT86)
DisketteInterrupt = $F0BCE

;; Finds out what the diskette drives are, for the startup.
;; Out: carry = set after an error, or when a drive has no track 0
;; Keeps: AX, BX, CX, DX, SI, DI, DS
;; Also: DSKETTE_SETUP (PCAT86)
SetUpDiskettes = $F0BE5

.scope SetUpDiskettes

;; Also: SUP0 (PCAT86)
NextDrive = $F0C28

;; Also: SUP1 (XTTR86)
HaveState = $F0C34

;; Also: HOME_OK (XTTR86)
Return = $F0C59

.endscope


;; Interrupt $16: the keyboard's services.
;; In: AH = 0 to wait for a key and take it, 1 to look at the next key, 2 to read <ShiftState>, 5 to put a key into the
;;     buffer, $10 to $12, which are 0 to 2 for all of the enhanced keyboard's keys, CX = the key for function 5
;; Out: AX = the key: AH its scan code, and AL its character, zero = set by function 1 when there is no key; AL =
;;     <ShiftState> for function 2, or 0 for function 5, or 1 when the buffer is full
;; Keeps: BX, CX, DS
;; Also: KEYBOARD_IO_1 (PCAT86)
KeyboardServices = $F0C61

.scope KeyboardServices

;; Also: K10_EXIT (PCAT86)
Return = $F0C86

.endscope


;; Waits for a key and takes it from the keyboard's buffer.
;; Out: AX = the key, BX = <KeyBufferHead>
;; Also: K1S (PCAT86)
WaitForKey = $F0CFF

;; Looks at the next key in the keyboard's buffer.
;; Out: AX = the key, zero = set when there is none, BX = changed
;; Also: K2S (PCAT86)
PeekKey = $F0D25

;; Makes a key of the buffer what the functions $10 and $11 give: a character $F0, the mark of a key that only they
;; give, becomes 0.
;; In: AX = the key
;; Out: AX = the key
;; Also: K10_E_XLAT (PCAT86)
MakeEnhancedKey = $F0D32

.scope MakeEnhancedKey

;; Also: K10_E_RET (PCAT86)
Done = $F0D3C

.endscope


;; Makes a key of the buffer what the functions 0 and 1 give, as an older keyboard would.
;; In: AX = the key
;; Out: AX = the key, carry = set when there is no such key, and it must be left out
;; Also: K10_S_XLAT (PCAT86)
MakeStandardKey = $F0D3D

.scope MakeStandardKey

;; Also: K10_S1 (PCAT86)
KeypadEnter = $F0D4F

;; Also: K10_S2 (PCAT86)
TryNewKey = $F0D54

;; Also: K10_S3 (PCAT86)
TryMarked = $F0D64

;; Also: K10_USE (PCAT86)
Use = $F0D71

;; Also: K10_DIS (PCAT86)
LeaveOut = $F0D73

.endscope


;; Moves a pointer into the keyboard's buffer on by a key.
;; In: BX = the pointer
;; Out: BX = the next one
;; Also: K4 (PCAT86)
AdvanceKeyPointer = $F0D75

;; Interrupt 9: a key went down, or up, which bit 7 of its scan code says. Puts what it means into the keyboard's
;; buffer, or changes the shift state. Ctrl, Alt and Del start the machine again.
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
;; Also: KB_INT_1 (PCAT86)
KeyboardInterrupt = $F0D82

.scope KeyboardInterrupt

;; Also: KB_INT_02 (PCAT86), KB_INT_PC (XTTR86)
TakeCode = $F0DA9

;; Also: TEST_E1 (PCAT86)
TryE1 = $F0DC3

;; Also: EXIT (PCAT86)
EndMark = $F0DCC

;; Also: NOT_HC (PCAT86)
NotMark = $F0DCF

;; Also: NOT_LC_E0 (PCAT86)
NoE0 = $F0DE2

;; Also: T_SYS_KEY (PCAT86)
TrySystemKey = $F0E04

.endscope


;; The scan codes of the keypad's digits, from 0 to 9, and then those of the letters: from Q to P, from A to L and from
;; Z to M.
;; Also: K30 (PCAT86)
KeypadDigits = $F0F75

;; A key while Alt is down, in <KeyboardInterrupt>.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment, BL = <ShiftState>, BH = <KeyboardType>
;; Also: K31 (PCAT86)
AltKey = $F0F99

;; A key that is no shift key, without Alt, in <KeyboardInterrupt>. Turns it into a character and a scan code, and puts
;; them into the keyboard's buffer.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment, BL = <ShiftState>, BH = <KeyboardType>
;; Also: K38 (PCAT86)
OtherKeys = $F1034

;; The scan codes of the shift and lock keys: Ins, Caps Lock, Num Lock, Scroll Lock, Alt, Ctrl, left Shift and right
;; Shift.
;; Also: K6 (PCAT86)
ShiftKeys = $F11C6

;; The bits of <ShiftKeys> in <ShiftState> and <ShiftKeysDown>.
;; Also: K7 (PCAT86)
ShiftBits = $F11CE

;; What the keys with scan codes 1 to 58 are with Ctrl, and then, from 59 on, what F1 to F10, Num Lock, Scroll Lock and
;; the keypad give in place of a character, as Tab and the keypad's * do before, or $FF for nothing. The last two are
;; F11 and F12.
;; Also: K8 (PCAT86)
CtrlCharacters = $F11D6

;; What the keys with scan codes 1 to 58 are without Shift, or $FF for nothing, and then what F1 to F10 give in place of
;; a character. <KeypadScanCodes> goes on with scan code 71.
;; Also: K10 (PCAT86)
LowerCharacters = $F122E

;; What the keypad's keys give without Num Lock, and then the key beside the left Shift of a keyboard with 102 keys, F11
;; and F12.
;; Also: K15 (PCAT86)
KeypadScanCodes = $F1274

;; What the keys with scan codes 1 to 58 are with Shift, or $FF for nothing. <ShiftScanCodes> and <KeypadCharacters> go
;; on with those from 59.
;; Also: K11 (PCAT86)
UpperCharacters = $F1286

;; What F1 to F10 give with Shift in place of a character.
;; Also: K12 (PCAT86)
ShiftScanCodes = $F12C0

;; What the keypad's keys are with Num Lock, and then the key beside the left Shift, F11 and F12 with Shift.
;; Also: K14 (PCAT86)
KeypadCharacters = $F12CC

;; Interrupt $17: a printer's services. A printer that isn't there, or another function, gives AH the status $29.
;; In: AH = 0 to print a character, 1 to reset the printer, 2 to read its status, AL = the character, DX = the printer,
;;     0 to 3
;; Out: AH = the status: bit 0, a time out; 3, an error; 4, it is selected; 5, out of paper; 6, it acknowledges; 7, it
;;     is not busy
;; Keeps: AL, BX, CX, DX, SI, DS
;; Also: PRINTER_IO_1 (PCAT86)
PrinterServices = $F12DE

;; Interrupt $14: a serial adapter's services. An adapter that isn't there, or another function, gives AH the status
;; $80.
;; In: AH = 0 to set the adapter up, 1 to send, 2 to receive, 3 to read the status, AL = how to set it up, or the
;;     character to send: bits 5 to 7, the speed, as a place in <BaudDivisors>; 0 to 4, the 8250's line control, DX =
;;     the adapter, 0 to 3
;; Out: AH = the line's status, with bit 7 set after a time out, or the modem's when it was the modem that wasn't ready,
;;     AL = the modem's status, or the character received
;; Keeps: BX, CX, DX, SI, DI, DS
;; Also: RS232_IO_1 (PCAT86)
SerialServices = $F1364

.scope SerialServices

;; Also: A2 (PCAT86)
Status = $F138D

;; Also: A3 (PCAT86)
Return = $F1396

;; Also: A4 (PCAT86)
SetUp = $F139D

;; Also: A5 (PCAT86)
Send = $F13D4

.endscope


;; Waits until bits of a port are all 1.
;; In: BH = the bits, DX = the port, DI = the adapter, 0 to 3
;; Out: zero = set when they are, AH = what the port gave last
;; Also: WAIT_FOR_STATUS (PCAT86)
WaitForStatus = $F142E

.scope WaitForStatus

;; Also: WFS0 (PCAT86)
NextRound = $F1432

;; Also: WFS1 (PCAT86)
NextRead = $F1434

;; Also: WFS_END (PCAT86)
Done = $F1445

.endscope


;; What <DisplayServices> jumps to, by AH. Each gets the caller's AL, BX, CX and DX, the mode in AH,
;; <BIOS_DATA> in DS and the segment of the display's memory in DI and ES. They end at
;; <ReturnFromDisplay>, or by themselves when they give something back in BX, CX or DX.
;; Also: M1 (PCAT86)
DisplayFunctions = $F1446

;; Interrupt $10: the display's services. An AH above 19 does nothing, and neither do 16 to 18.
;; In: AH = 0 to set a mode, 1 to set the cursor's shape, 2 to move the cursor, 3 to read where it is, 4 to read the
;;     light pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write one with its
;;     attribute, 10 to write one alone, 11 to set colors, 12 to write a dot, 13 to read a dot, 14 to write like a
;;     terminal, 15 to read the mode, 19 to write a string
;; Keeps: SI, DI, BP, DS, ES
;;
;; BX, CX and DX stay too, except by functions 3, 4 and 15, which give something back in them.
;; Also: VIDEO_IO_1 (PCAT86)
DisplayServices = $F146E

.scope DisplayServices

;; Also: M3 (PCAT86)
HaveSegment = $F1493

.endscope


;; Sets the display's mode, and clears its memory. With the monochrome adapter it is always mode 7. Mode 7 on the color
;; adapter becomes mode 0 when <Equipment> says 40 columns, and else mode 2. Version 1 has these two the wrong way
;; round.
;; In: AL = the mode: 0 and 1, 40 columns; 2 and 3, 80 columns; 4 and 5, 320 by 200 dots; 6, 640 by 200 dots; 7, the
;;     monochrome adapter. Modes 0, 2, 5 and 6 send no color burst
;; Also: SET_MODE (PCAT86)
SetMode = $F14A5

.scope SetMode

;; Also: M10 (PCAT86)
NextRegister = $F1517

.endscope


;; The end of <DisplayServices>.
;; Also: VIDEO_RETURN (PCAT86)
ReturnFromDisplay = $F1583

;; In: CH = the cursor's first scan line, CL = the last one
;; Also: SET_CTYPE (PCAT86)
SetCursorShape = $F158C

;; Writes a word to two registers of the 6845.
;; In: AH = the first register, CH = its value, CL = the value of the next
;; Out: AL = CL, DX = the port of the 6845's data
;; Also: M16 (PCAT86)
WriteCrtc = $F1597

;; In: DH = the row, DL = the column, BH = the page
;; Also: SET_CPOS (PCAT86)
MoveCursor = $F15AD

;; Puts the cursor at a place on the page that shows.
;; In: AH = the row, AL = the column
;; Also: M18 (PCAT86)
ShowCursorAt = $F15C4

;; In: BH = the page
;; Out: DH = the row, DL = the column, CX = <CursorShape>
;; Also: READ_CURSOR (PCAT86)
ReadCursor = $F15D5

;; In: AL = the page
;; Also: ACT_DISP_PAGE (PCAT86)
ShowPage = $F15EC

;; In: BH = 0 to set the background's color, or the border's in text, to BL, 0 to 31; else, BL's bit 0 is the palette of
;;     modes 4 and 5: 0 for green, red and brown, 1 for cyan, magenta and white
;; Also: SET_COLOR (PCAT86)
SetColors = $F160E

;; Out: AL = <DisplayMode>, AH = the characters in a line, BH = <DisplayPage>
;; Also: VIDEO_STATE (PCAT86)
ReadMode = $F1634

;; In: AH = the row, AL = the column
;; Out: AX = its offset in a page of text
;; Keeps: BX, CX, DX
;; Also: POSITION (PCAT86)
FindCharacter = $F1646

;; Moves lines up in a window of the page that shows, and clears those below.
;; In: AH = the mode, AL = the number of lines, or 0 to clear the window, CH = its top row, CL = its left column; DH =
;;     its bottom row, DL = its right column, BH = the attribute of the cleared lines
;; Also: SCROLL_UP (PCAT86)
ScrollUp = $F1655

.scope ScrollUp

;; Also: N1 (PCAT86)
Text = $F1665

.endscope


;; Prepares to scroll text. With 80 columns the color adapter would show snow, so the display goes off, at a vertical
;; retrace.
;; In: AX = a corner of the window, its row and its column, CX = the top left one, DX = the bottom right one, BL = the
;;     number of lines
;; Out: DI = where the corner is, SI = the same, AX = the bytes in BL lines, BP = the bytes in a line, DH = the window's
;;     rows, DL = its columns, CH = 0, DS = ES, zero = set when BL is 0
;; Also: SCROLL_POSITION (PCAT86)
PrepareScroll = $F16A2

;; In: DS:SI = a row, ES:DI = where it goes, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: N10 (PCAT86)
MoveRow = $F16E3

;; In: ES:DI = the row, AX = the blank and its attribute, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: N11 (PCAT86)
ClearRow = $F16EC

;; Moves lines down in a window of the page that shows, and clears those above.
;; <ScrollUp> says what it takes.
;; Also: SCROLL_DOWN (PCAT86)
ScrollDown = $F16F3

;; Makes the number of lines to scroll 0, which clears the window, when it is all of the window's lines.
;; In: AL = the number, CH and DH = the window's top and bottom rows
;; Out: BL = the number
;; Keeps: AX
;; Also: TEST_LINE_COUNT (PCAT86)
CheckLineCount = $F1730

.scope CheckLineCount

;; Also: BL_SET (PCAT86)
Done = $F1744

.endscope


;; In: AH = the mode, BH = the page
;; Out: AL = the character at the cursor, AH = its attribute
;; Also: READ_AC_CURRENT (PCAT86)
ReadCharacter = $F1745

;; In: BH = the page, AH = the mode, AL = a character, BL = its attribute
;; Out: DI = the offset of the page's cursor in the display's memory, BP = the character and its attribute, BX = 0 in
;;     the lower half when the color adapter would show snow, DX = the port of the display's status
;; Also: FIND_POSITION (PCAT86)
FindCursor = $F176E

;; In: AH = the mode, AL = the character, BL = its attribute, or its color in graphics, BH = the page, CX = how many to
;;     write, from the cursor on
;; Also: WRITE_AC_CURRENT (PCAT86)
WriteWithAttribute = $F17A2

;; Writes characters, and leaves the attributes as they are.
;; In: AH = the mode, AL = the character, BL = its color in graphics, BH = the page, CX = how many to write, from the
;;     cursor on
;; Also: WRITE_C_CURRENT (PCAT86)
WriteCharacter = $F17D4

;; Writes a string, each character as <WriteTerminal> does when it is <BELL>, <BACKSPACE>, <LINE_FEED> or
;; <CARRIAGE_RETURN>, and else with its attribute.
;; In: AL = 0 to leave the cursor, 1 to move it, 2 and 3 as those two when each character has its attribute after it,
;;     ES:BP = the string; CX = its characters; DX = where it goes, row and column; BH = the page; BL = the attribute
;;     for AL = 0 and 1
;; Also: WRITE_STRING (PCAT86)
WriteString = $F1801

;; In: DX = the row, CX = the column
;; Out: AL = the dot's color
;; Also: READ_DOT (PCAT86)
ReadDot = $F1885

;; In: DX = the row, CX = the column, AL = the color, and bit 7 to combine it with what is there by an exclusive or
;; Also: WRITE_DOT (PCAT86)
WriteDot = $F1896

.scope WriteDot

;; Also: R2 (PCAT86)
Combine = $F18B5

.endscope


;; In: DX = the row, CX = the column, AL = a color
;; Out: SI = the dot's offset, AH = the mask of its bits, CL = how far they are from the top, DH = how many there are,
;;     AL = the color at the top
;; Also: R3 (PCAT86)
FindDot = $F18B9

.scope FindDot

;; Also: R4 (PCAT86)
HaveRow = $F18C5

;; Also: R5 (PCAT86)
HaveMode = $F18DB

.endscope


;; <ScrollUp> in the graphics modes.
;; In: AL = the number of lines, or 0 to clear the window, CX = its top left corner, DX = its bottom right one, BH = the
;;     byte to clear with
;; Also: GRAPHICS_UP (PCAT86)
ScrollGraphicsUp = $F18F2

.scope ScrollGraphicsUp

HaveSize = $F1910

;; Also: R8 (PCAT86)
NextRows = $F1926

;; Also: R9 (PCAT86)
FillRows = $F1935

NextClear = $F1937

;; Also: R11 (PCAT86)
ClearWindow = $F1945

.endscope


;; <ScrollDown> in the graphics modes.
;; Inherit: <ScrollGraphicsUp> In
;; Also: GRAPHICS_DOWN (PCTR83)
ScrollGraphicsDown = $F1949

.scope ScrollGraphicsDown

;; Also: R12 (PCAT86)
HaveSize = $F1969

;; Also: R13 (PCAT86)
NextRows = $F1983

NextClear = $F1994

;; Also: R16 (PCAT86)
ClearWindow = $F19A2

.endscope


;; Moves a pair of dot rows, an even and an odd one.
;; In: DS:SI = the even one, ES:DI = where it goes, DL = the bytes in a row, CH = 0
;; Out: SI = the odd one, DI = where that went, CX = 0
;; Also: R17 (PCAT86)
MoveRows = $F19A6

;; Fills a pair of dot rows, an even and an odd one.
;; In: ES:DI = the even one, AL = the byte, DL = the bytes in a row, CH = 0
;; Out: DI = the odd one, CX = 0
;; Also: R18 (PCAT86)
ClearRows = $F19BF

;; Draws a character at page 0's cursor in the graphics modes, once or more in a row.
;; In: AL = the character, BL = its color, and bit 7 to combine it with what is there by an exclusive or, CX = how many
;; Also: GRAPHICS_WRITE (PCAT86)
WriteGraphicsCharacter = $F19D0

.scope WriteGraphicsCharacter

;; Also: S1 (PCAT86)
UpperHalf = $F19E3

;; Also: S2 (PCAT86)
HaveFont = $F19FB

;; Also: S3 (PCAT86)
NextWide = $F1A0B

;; Also: S10 (PCAT86)
StoreEven = $F1A5A

.endscope


;; Finds the character that is drawn at page 0's cursor in the graphics modes.
;; Out: AL = the character, or 0 when none looks like that
;; Also: GRAPHICS_READ (PCAT86)
ReadGraphicsCharacter = $F1A84

;; In: AL = eight bits
;; Out: AX = each of them twice
;; Keeps: BX, CX, DX
;; Also: S21 (PCAT86)
DoubleBits = $F1B06

;; Turns eight dots of modes 4 and 5 into a byte of a font: 1 for each dot that isn't 0.
;; In: DS:SI = the two bytes, SS:BP = where the byte goes
;; Out: BP = the byte after it
;; Also: S23 (PCAT86)
ReadMediumRow = $F1B15

;; Out: AX = the offset of page 0's cursor in the graphics memory, half of it with 320 dots
;; Also: S26 (PCAT86)
FindGraphicsCursor = $F1B2F

;; In: AH = a row, AL = a column
;; Out: AX = its offset in the graphics memory, half of it with 320 dots
;; Keeps: BX, CX, DX
;; Also: GRAPH_POSN (PCAT86)
FindGraphicsCharacter = $F1B32

;; Writes a character at the cursor of the page that shows, and moves the cursor on, to a new line when it has to. The
;; last line's end scrolls the page. <BELL>, <BACKSPACE>, <LINE_FEED> and <CARRIAGE_RETURN> do what they say.
;; In: AL = the character, BL = its color in graphics
;; Also: WRITE_TTY (PCAT86)
WriteTerminal = $F1B44

;; How many characters the light pen's address is too high, for each mode.
;; Also: V1 (PCAT86)
PenCorrections = $F1BC3

;; Reads where the light pen is, and readies it for the next time.
;; Out: AH = 1 when it saw the display with its switch on, else 0, and then DH = the row, DL = the column, CH = the row
;;     of dots, BX = the column of dots
;; Also: READ_LPEN (PCAT86)
ReadPen = $F1BCB

.scope ReadPen

;; Also: V6_A (PCAT86)
IsOn = $F1BDC

.endscope


;; Interrupt $15, which is the cassette in the IBM PC. Of the PC AT's functions it has those that don't need an 80286 or
;; the AT's clock.
;; In: AH = $80, $81 or $82 to open a device, close it, or end a program; $84 to read the joysticks; $85 for a press of
;;     the SysRq key; $88 to read how much memory there is over 1 MB, which is none; $90 for a device that a program
;;     begins to wait for, $91 for one that is done; $C0 for where <SystemDescription> is
;; Out: carry = set after an error, AH = $86 when there is no such function
;;
;; Nothing in the BIOS does more for $80, $81, $82, $85, $90 and $91 than return. An operating system that runs several
;; programs takes them over.
;; Also: CASSETTE_IO_1 (PCAT86)
SystemServices = $F1C6F

.scope SystemServices

;; Also: C1 (PCAT86)
BadFunction = $F1C75

;; Also: C1_F (PCAT86)
Return = $F1C78

.endscope


;; Function $C0.
;; Out: ES:BX = <SystemDescription>, AH = 0
;; Also: CONF_PARMS (PCAT86)
FindDescription = $F1CAE

;; Function $88: how much memory there is over 1 MB. An 8088 can't have any.
;; Out: AX = 0
;; Also: EXT_MEMORY (PCAT86)
ReadMemorySizeAbove = $F1CB7

;; Function $84.
;; In: DX = 0 for the buttons, 1 for the sticks
;; Out: AL = the buttons in bits 4 to 7, 0 for one that is down, or AX, BX, CX and DX = the first stick's X and Y, and
;;     the second one's, 0 when there is none
;; Also: JOY_STICK (PCAT86)
ReadJoysticks = $F1CBA

.scope ReadJoysticks

;; Also: JOY_1 (PCAT86)
Done = $F1CCA

;; Also: JOY_2 (PCAT86)
Buttons = $F1CCD

;; Also: JOY_3 (PCAT86)
Sticks = $F1CD2

.endscope


;; Measures one of the sticks' resistors, by how long its line of <GamePort> stays 1.
;; In: BL = the line's bit
;; Out: CX = the time
;; Keeps: DX
;; Also: TEST_CORD (PCAT86)
ReadStick = $F1CF0

.scope ReadStick

;; Also: TEST_CORD_1 (PCAT86)
WaitForEnd = $F1D09

;; Also: TEST_CORD_2 (PCAT86)
HasEnded = $F1D18

;; Also: TEST_CORD_4 (PCAT86)
NoWrap = $F1D37

;; Also: TEST_CORD_5 (PCAT86)
HaveTime = $F1D39

;; Also: TEST_CORD_3 (PCAT86)
HaveValue = $F1D45

;; Also: TEST_CORD_6 (PCAT86)
WaitForAll = $F1D4E

.endscope


;; The 8K part's number and the copyright.
Copyright = $FE000

;; Where <ChecksumRom> returns to when <TestRom> has gone to it, before there is memory for a stack.
ChecksumReturn = $FE016

;; Where <TestMemory> returns to when <TestLowMemory> has gone to it, before there is memory for a stack.
;; Also: C2 (XTTR83)
MemoryReturn = $FE018

;; What follows the kilobytes that have been tested so far. It goes back to the line's start, for the next number.
;; Also: F3B (XTTR83)
MemoryGoodMessage = $FE01A

;; Loads a program from the factory's test device on the keyboard's plug, and runs it. First comes its length, the low
;; byte before the high one.
;; Also: MFG_BOOT (XTTR83)
LoadFactoryTest = $FE021

.scope LoadFactoryTest

;; Also: TST (XTTR83)
NextByte = $FE03D

;; Also: TST1 (XTTR83)
WaitForByte = $FE044

.endscope


;; Starts the machine: the 8088 comes here from <PowerOn>, and Ctrl, Alt and Del from <KeyboardInterrupt>. There is no
;; stack yet. A fault that a test finds before the display and the speaker work halts the machine, and one in the first
;; 64K of memory shows at <StartupCode> for ever.
;;
;; This part tests the flags and the registers.
;; Also: START (XTTR83), RESET (XTTR83)
TestProcessor = $FE05B

.scope TestProcessor

;; Also: ERR01 (XTTR83)
Halt = $FE0AB

.endscope


;; Turns off what might disturb the tests, and adds up this ROM's bytes.
;; Also: C10 (XTTR83)
TestRom = $FE0AC

;; Tests the timer's counter 1 and the DMA controller, and starts the refresh of the memory, which takes both.
;; Also: C11 (XTTR83)
TestDma = $FE0D5

.scope TestDma

;; Also: C12 (XTTR83)
WaitForOnes = $FE0E7

;; Also: C13 (XTTR83)
AllOnes = $FE0F7

;; Also: C14 (XTTR83)
WaitForZeros = $FE0FD

;; Also: C15 (XTTR83)
TestRegisters = $FE10C

;; Also: C16 (XTTR83)
NextPattern = $FE114

;; Also: C17 (XTTR83)
NextRegister = $FE11E

;; Also: C18 (XTTR83)
RegisterGood = $FE12C

;; Also: C18C (XTTR83)
SetOthers = $FE15E

.endscope


;; Tests the first 64K of memory, or only clears them after a warm start.
TestLowMemory = $FE166

;; Comes from the test of the first 64K of memory. When they are bad, shows the wrong bits and 4 at
;; <StartupCode> by turns, for ever.
;; In: zero = set when they are good, AL = the bits that were wrong
;; Also: C24 (XTTR83)
FindMemory = $FE18F

.scope FindMemory

;; Also: C24A (XTTR83)
ShowFault = $FE193

;; Also: C24B (XTTR83)
Wait = $FE197

.endscope


;; Finds how much memory there is, by writing to each 16K of it, and clears it, as its parity bits are random until
;; then.
;; In: BX = what <RestartFlag> was after a warm start, or else what <TestMemory> left, which isn't <WARM_START>
;; Also: HOW_BIG (XTTR83)
FindSize = $FE19C

.scope FindSize

;; Also: FILL_LOOP (XTTR83)
NextBlock = $FE1AC

;; Also: HOW_BIG_END (XTTR83)
SetSize = $FE1CE

.endscope


;; Sets up the interrupt controller, the vectors and the switches' settings. If the keyboard's plug has the factory's
;; test device, runs the program that it sends.
;; Also: C25 (XTTR83)
StartInterrupts = $FE1DA

.scope StartInterrupts

;; Also: D3 (XTTR83)
NextVector = $FE1F2

;; Also: D3A (XTTR83)
NextService = $FE206

;; Also: D3B (XTTR83)
TryFactoryPlug = $FE24D

.endscope


;; Sets both display adapters up, whichever are there, and tests the one that the switches tell of: its memory, and that
;; its two status bits come and go.
;; Also: E6 (XTTR83)
TestDisplay = $FE261

.scope TestDisplay

;; Also: E7 (XTTR83)
HasDisplay = $FE289

;; Also: E8 (XTTR83)
SetMode = $FE295

.endscope


;; Where the PC's BIOS has <NmiInterrupt>, for programs that go there.
OldNmi = $FE2C3

;; The rest of <TestDisplay>.
;; In: BX = the monochrome adapter's memory, AH = the display's switches
TestDisplayRest = $FE2C6

.scope TestDisplayRest

;; Also: E9 (XTTR83)
TestDisplayMemory = $FE2DC

;; Also: E10 (XTTR83)
ShowBar = $FE2EE

;; Also: E10A (XTTR83)
WriteBar = $FE2F7

;; Also: E11 (XTTR83)
TestStatus = $FE30B

;; Also: E12 (XTTR83)
NextBit = $FE30D

;; Also: E13 (XTTR83)
WaitForOn = $FE30F

;; Also: E14 (XTTR83)
IsOn = $FE318

;; Also: E15 (XTTR83)
WaitForOff = $FE31A

;; Also: E17 (XTTR83)
DisplayError = $FE321

;; Also: E16 (XTTR83)
IsOff = $FE332

;; Also: E18 (XTTR83)
ShowCursor = $FE338

.endscope


;; Looks for ROMs on display adapters, from $C0000 to $C7FFF, and lets each set itself up.
;; Also: E18_1 (XTTR83)
StartDisplayRoms = $FE33D

.scope StartDisplayRoms

;; Also: E18A (XTTR83)
NextRom = $FE340

;; Also: E18B (XTTR83)
Skip = $FE352

;; Also: E18C (XTTR83)
IsLast = $FE356

.endscope


;; Tests the interrupt controller.
;; Also: C21 (XTTR83)
TestInterrupts = $FE35C

.scope TestInterrupts

;; Also: D4 (XTTR83)
Wait = $FE37C

;; Also: D5 (XTTR83)
WaitMore = $FE37E

;; Also: D6 (XTTR83)
BoardError = $FE387

.endscope


;; Tests that the timer's counter 0 is neither too slow nor too fast, and starts the time of day.
;; Also: D7 (XTTR83)
TestTimer = $FE38F

.scope TestTimer

;; Also: D8 (XTTR83)
WaitForTick = $FE3A3

;; Also: D9 (XTTR83)
Ticked = $FE3AE

;; Also: D10 (XTTR83)
WaitWithoutTick = $FE3BD

.endscope


;; Tests the keyboard, and sets the hardware's interrupts up.
;; Also: TST12 (XTTR83)
TestKeyboard = $FE3D4

.scope TestKeyboard

;; Also: F5 (XTTR83)
Wait = $FE3FE

;; Also: F6 (XTTR83)
KeyboardError = $FE409

;; Also: F7 (XTTR83)
SetVectors = $FE40F

;; Also: F7A (XTTR83)
NextVector = $FE41F

.endscope


;; Tests the bus to an expansion unit, if there is one.
;; Also: EXP_IO (XTTR83)
TestExpansionUnit = $FE448

.scope TestExpansionUnit

;; Also: EXP2 (XTTR83)
TestAddress = $FE460

;; Also: EXP3 (XTTR83)
NextAddress = $FE469

;; Also: EXP4 (XTTR83)
NextData = $FE483

;; Also: EXP_ERR (XTTR83)
ExpansionError = $FE493

.endscope


;; Tests the memory above the first 64K, and in version 2 the last 16K of those again, unless this is a warm start, and
;; shows how far it is.
;; Also: E19 (XTTR83)
TestAddedMemory = $FE499

.scope TestAddedMemory

;; Also: E20 (XTTR83)
CheckRestart = $FE49D

;; Also: E20A (XTTR83)
ShowFirst = $FE4A8

;; Also: E21 (XTTR83)
NextBlock = $FE4D1

;; Also: E21A (XTTR83)
MemoryError = $FE514

.endscope


;; Looks for ROMs on other adapters, such as the fixed disk's, from $C8000 to $EFFFF, and lets each set itself up.
;; Also: ROM_SCAN (XTTR83)
StartOptionRoms = $FE53C

.scope StartOptionRoms

;; Also: ROM_SCAN_1 (XTTR83)
NextRom = $FE53F

;; Also: NEXT_ROM (XTTR83)
Skip = $FE551

;; Also: ARE_WE_DONE (XTTR83)
IsLast = $FE555

.endscope


;; Tests the diskette controller and drive 0.
;; Also: F9 (XTTR83)
TestDiskette = $FE55C

.scope TestDiskette

;; Also: F10 (XTTR83)
StartDiskettes = $FE563

;; Also: F11 (XTTR83)
Wait = $FE594

;; Also: F12 (XTTR83)
WaitMore = $FE596

;; Also: F13 (XTTR83)
DisketteError = $FE5A5

;; Also: F14 (XTTR83)
MotorOff = $FE5AC

.endscope


;; Sets the keyboard's buffer and the time outs up, and tells how the tests went. After a fault with a message it
;; waits for F1.
;; Also: F15 (XTTR83)
SetBuffer = $FE5B2

.scope SetBuffer

;; Also: ERR_WAIT (XTTR83)
WaitForF1 = $FE602

;; Also: F15A_0 (XTTR83)
TestsGood = $FE60D

.endscope


;; Looks for printers, serial adapters and the game adapter, and starts the system.
;; Also: F15A (XTTR83)
FindPorts = $FE61A

.scope FindPorts

;; Also: F15B (XTTR83)
ClearScreen = $FE624

;; Also: F15C (XTTR83)
FindPrinters = $FE62B

;; Also: F16 (XTTR83)
NextPrinter = $FE631

;; Also: F17 (XTTR83)
NoPrinter = $FE644

;; Also: F18 (XTTR83)
SecondSerial = $FE65D

;; Also: F19 (XTTR83)
SetEquipment = $FE66B

;; Also: F20 (XTTR83)
AllowMemoryErrors = $FE686

;; Also: F21 (XTTR83)
StartSystem = $FE694

.endscope


;; Interrupt $19: starts the system. Reads the first sector of drive 0's diskette to <BootSector>, and runs it. After
;; four tries it is Cassette BASIC that starts. A fixed disk's adapter takes this interrupt over.
;; Also: BOOT_STRAP (PCTR83)
BootServices = $FE6F2

;; Runs the diskette's first sector.
;; Also: H4 (PCTR83)
StartBootSector = $FE721

;; What the 8250 divides its clock of 1.8432 MHz by, for 110, 150, 300, 600, 1,200, 2,400, 4,800 and 9,600 bits a
;; second.
;; Also: A1 (PCTR83)
BaudDivisors = $FE729

;; Where the PC's BIOS has <SerialServices>, for programs that go there.
OldSerial = $FE739

;; What function $C0 of <SystemServices> gives.
;; Also: CONF_TBL (PCAT86)
SystemDescription = $FE73C

;; Tells of a ROM whose sum is wrong: shows its segment, or for one below $C8000, a display's, beeps once long and twice
;; short.
;; In: DS = the ROM's segment, ES = <BIOS_DATA>, or <FactoryError> isn't set
;; Keeps: AX, DX
;; Also: ROM_ERR (XTTR83)
RomError = $FE746

.scope RomError

;; Also: ROM_ERR_END (XTTR83)
Done = $FE75E

;; Also: ROM_ERR_BEEP (XTTR83)
BeepOnly = $FE761

.endscope


;; What the startup shows after a fault, and waits for the key.
;; Also: F3D (XTTR83)
ResumeMessage = $FE769

;; Shows a number of kilobytes as three digits, and <MemoryGoodMessage>.
;; In: AX = the number
;; Keeps: AX
;; Also: PRT_SIZ (XTTR83)
ShowMemorySize = $FE785

.scope ShowMemorySize

;; Also: DECIMAL_LOOP (XTTR83)
NextDigit = $FE78C

;; Also: PRT_DEC_LOOP (XTTR83)
ShowDigit = $FE799

;; Also: KB_LOOP (XTTR83)
ShowCharacter = $FE7A5

.endscope


;; Where the PC's BIOS has <KeyboardServices>, for programs that go there.
OldKeyboard = $FE82E

;; Where the PC's BIOS has <KeyboardInterrupt>, for programs that go there.
OldKeyboardInterrupt = $FE987

;; The keyboard is bad.
;; Also: F1 (XTTR83)
KeyboardMessage = $FE98A

;; The diskette controller or a drive is bad.
;; Also: F3 (XTTR83)
DisketteMessage = $FE990

;; Interrupt $1A: the ticks since midnight, and the days. The XT has no clock with a battery.
;; In: AH = 0 to read the ticks, 1 to set them, 10 to read the days, 11 to set them; CX and DX as each function has
;;     them
;; Out: carry = set when there is no such function; AH = 0 unless it is over 11; CX and DX as each function has them
;; Keeps: DS
;; Also: TIME_OF_DAY_1 (PCAT86)
ClockServices = $FE995

.scope ClockServices

;; Also: TIME_9 (PCAT86)
Return = $FE9B3

.endscope


;; What <ClockServices> calls, by AH.
;; Also: RTC_TB (PCAT86)
ClockFunctions = $FE9B6

;; Function 0.
;; Out: CX:DX = <TicksHigh> and <Ticks>, AL = <MidnightPassed>, which becomes 0
;; Also: RTC_00 (PCAT86)
ReadTicks = $FE9CE

;; Function 1.
;; In: CX:DX = the ticks
;; Also: RTC_10 (PCAT86)
SetTicks = $FE9DF

;; Functions 2 to 9. Those to 7 are the PC AT's clock's.
;; Out: carry = set
NoFunction = $FE9ED

;; Function 10.
;; Out: CX = <Days>
ReadDays = $FE9EF

;; Function 11.
;; In: CX = the days
SetDays = $FE9F4

;; Where the PC's BIOS has <DisketteServices>, for programs that go there.
OldDiskette = $FEC59

;; Sounds the speaker for a time.
;; In: BL = how many times 1/64 second, CX = what divides the timer's 1,193,182 Hz
;; Out: BL = 0, CX = 0, AX = changed
;; Also: BEEP (PCAT86)
Beep = $FEC5C

.scope Beep

;; Also: G7 (XTTR83)
Wait = $FEC75

.endscope


;; Waits for a time, measured by the memory's refresh, whose channel of the DMA controller counts its addresses up. The
;; address's low byte, without its bit 0, changes at each other one.
;; In: CX = how many times 15.09 microseconds, or 0 for no time
;; Out: CX = 0
;; Keeps: AX
;; Also: WAITF (PCAT86)
WaitForRefreshes = $FECA0

.scope WaitForRefreshes

;; Also: WAITF1 (PCAT86)
Wait = $FECAA

.endscope


;; Shows a segment's address, as `xxxx0 `.
;; In: DX = the segment
;; Also: PRT_SEG (PCAT86)
PrintSegment = $FECBD

;; Tests memory: writes each number (but 0 in version 2) to its first byte, fills it, and goes over it five times,
;; down and up by turns, reading what the last pass wrote and writing something else. The words are $55AA, $AA55,
;; $FFFE, $0201 and at last 0, and in version 1 $FFFF and $0101 in place of the third and the fourth.
;; In: CX = the number of words, DS = the memory's segment, ES = the same
;; Out: zero = set when it is good, AL = the bits that were wrong, or 0 after a parity error
;;
;; A fault of version 1, which version 2 corrects: zero is set too when only a word's high byte was wrong, so the memory
;; is taken for good.
;; Also: STGTST_CNT (XTTR83)
TestMemory = $FECD2

.scope TestMemory

;; Also: C2_1 (XTTR83)
NextNumber = $FECD9

;; Also: C7 (XTTR83)
Return = $FED60

.endscope


;; Where the PC's BIOS has <DisketteInterrupt>, for programs that go there.
OldDisketteInterrupt = $FEF57

;; The parameters of the 360K diskette in its own drive: the bytes that <DisketteTableVector> points at, the number of
;; the last track, and the data rate.
;; Also: MD_TBL1 (PCAT86)
Medium360K = $FEF79

;; The parameters of the 360K diskette in a 1.2 MB drive.
;; Also: MD_TBL2 (PCAT86)
Medium360KIn1200K = $FEF86

;; The parameters of the 1.2 MB diskette.
;; Also: MD_TBL3 (PCAT86)
Medium1200K = $FEF93

;; The parameters of the 720K diskette.
;; Also: MD_TBL4 (PCAT86)
Medium720K = $FEFA0

;; The parameters of the 720K diskette in a 1.44 MB drive.
;; Also: MD_TBL5 (PCAT86)
Medium720KIn1440K = $FEFAD

;; The parameters of the 1.44 MB diskette.
;; Also: MD_TBL6 (PCAT86)
Medium1440K = $FEFBA

;; The table for the diskette drives, which <DisketteTableVector> has unless a program changes it.
;; Also: DISK_BASE (PCTR83)
DisketteTable = $FEFC7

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

;; Interrupt $12.
;; Out: AX = <MemorySize>
;; Keeps: DS
;; Also: MEMORY_SIZE_DET_1 (PCAT86)
ReadMemorySize = $FF841

;; Interrupt $11.
;; Out: AX = <Equipment>
;; Keeps: DS
;; Also: EQUIPMENT_1 (PCAT86)
ReadEquipment = $FF84D

;; Where the PC's BIOS has <SystemServices>, for programs that go there.
OldSystem = $FF859

;; Interrupt 2: shows a memory's parity error, finds its segment if it can, and halts. The memory on the board and the
;; memory on the expansion bus have a message each. `?????` stands for a segment that isn't found.
;; Keeps: AX
;; Also: NMI_INT_1 (PCAT86)
NmiInterrupt = $FF85C

.scope NmiInterrupt

;; Also: NMI_1 (PCAT86)
IsParity = $FF865

;; Also: NMI_2 (PCAT86)
TryAdapter = $FF87F

;; Also: NMI_3 (PCAT86)
Search = $FF889

;; Also: NMI_4 (PCAT86)
NextBlock = $FF8A0

;; Also: NMI_5 (PCAT86)
NotFound = $FF8BB

;; Also: NMI_6 (PCAT86)
ShowSegment = $FF8C3

.endscope


;; Adds up 64K, which is all of this ROM.
;; In: DS:BX = the ROM
;; Out: zero = set when the sum is 0, AL = the sum, BX = after the ROM, CX = 0
;; Keeps: AH, DX
;; Also: ROS_CHECKSUM (XTTR83)
ChecksumRom = $FF8C8

;; Adds up bytes, as <ChecksumRom> does.
;; In: DS:BX = the bytes, CX = how many
;; Out: zero = set when the sum is 0, AL = the sum, BX = after the bytes, CX = 0
;; Keeps: AH, DX
;; Also: ROS_CHECKSUM_CNT (XTTR83)
ChecksumBytes = $FF8CB

.scope ChecksumBytes

;; Also: C26 (XTTR83)
NextByte = $FF8CD

.endscope


;; The board is bad: its interrupt controller, its timer, or the refresh.
;; Also: E0 (XTTR83)
BoardMessage = $FF8D5

;; What follows the segment of bad memory, and the bits that were wrong.
;; Also: E1 (XTTR83)
MemoryMessage = $FF8DA

;; What follows the segment of a ROM whose sum is wrong.
;; Also: F3A (XTTR83)
RomMessage = $FF8E0

;; The expansion unit is bad.
;; Also: F3C (XTTR83)
ExpansionMessage = $FF8E5

;; A parity error in the board's memory.
;; Also: D1 (PCAT86)
ParityCheck1Text = $FF8EB

;; A parity error in the memory on an adapter.
;; Also: D2 (PCAT86)
ParityCheck2Text = $FF8FB

;; In place of the address after a parity error, when it can't be found.
;; Also: D2A (PCAT86)
NoAddressText = $FF90B

;; The timer's interrupt in the factory's tests, by <TickVector>: turns a light that hangs on the keyboard's
;; clock on or off.
;; Keeps: AX
;; Also: BLINK_INT (XTTR83)
BlinkInterrupt = $FF912

;; Checks the sum of an adapter's ROM, and calls its first instruction, which is after its two marks and its length.
;; In: DS = the ROM's segment, DX = the same, BX = 0
;; Out: DX = the segment after the ROM, ES = <BIOS_DATA>, if the ROM leaves it
;; Also: ROM_CHECK (XTTR83)
StartRom = $FF920

.scope StartRom

;; Also: ROM_CHECK_1 (XTTR83)
Good = $FF943

;; Also: ROM_CHECK_END (XTTR83)
Done = $FF956

.endscope


;; Shows a byte as two hexadecimal digits.
;; In: AL = the byte
;; Out: AH = <DisplayMode>, BH = 0, CL = 4
;; Also: XPC_BYTE (XTTR83)
PrintByte = $FF957

;; Shows a hexadecimal digit.
;; In: AL = the digit, 0 to 15
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XLAT_PR (XTTR83)
PrintDigit = $FF962

;; Shows a character on the page that shows, which is page 0 in the tests.
;; In: AL = the character
;; Out: AH = <DisplayMode>, BH = 0
;; Also: PRT_HEX (XTTR83)
PrintCharacter = $FF968

;; The ports that a printer can have: on the monochrome adapter, and on a printer adapter set to the first or the
;; second.
;; Also: F4 (XTTR83)
PossiblePrinters = $FF96F

PossiblePrintersEnd = $FF975

;; Shows a fault's message. With switch 1 on it halts then, with <FactoryError> at <StartupCode>.
;; In: SI = the message, in the BIOS's segment
;; Out: BP = not 0, which tells <SetBuffer> that there was a fault
;; Keeps: DS
;; Also: E_MSG (XTTR83)
PrintMessage = $FF975

.scope PrintMessage

;; Also: MFG_HALT (XTTR83)
Halt = $FF985

;; Also: G12 (XTTR83)
Done = $FF994

.endscope


;; Shows text, up to its <LINE_FEED>.
;; In: SI = the text, in the BIOS's segment
;; Out: AL = <LINE_FEED>, SI = after the text
;; Keeps: DS
;; Also: P_MSG (XTTR83)
PrintText = $FF996

.scope PrintText

;; Also: G12A (XTTR83)
NextCharacter = $FF996

.endscope


;; Beeps to tell of a fault, or that the startup's tests are over. In the factory's tests, it halts after the long
;; beeps as <PrintMessage> does.
;; In: DH = the number of long beeps, DL = the number of short ones
;; Keeps: DS
;; Also: ERR_BEEP (XTTR83)
ErrorBeeps = $FF9A4

.scope ErrorBeeps

;; Also: G1 (PCAT86)
LongBeep = $FF9AA

;; Also: G3 (XTTR83)
ShortBeep = $FF9C8

.endscope


;; Resets the keyboard, and reads what it answers.
;; In: DS = 0
;; Out: BL = the scan code, $AA from a keyboard that is well, CX = 0 if none came
;; Also: KBD_RESET (XTTR83)
ResetKeyboard = $FF9E2

.scope ResetKeyboard

;; Also: G8 (XTTR83)
Hold = $FF9E9

.endscope


;; Waits up to half a second for a scan code, with only the keyboard's interrupt on.
;; In: DS = 0
;; Out: BL = the scan code, CX = 0 if none came
;; Also: SP_TEST (XTTR83)
ReadScanCode = $FF9EF

.scope ReadScanCode

;; Also: G9 (XTTR83)
Wait = $FF9FF

;; Also: G10 (XTTR83)
Read = $FFA08

.endscope


;; Out: DS = <BIOS_DATA>
;; Keeps: AX
;; Also: DDS (PCAT86)
SetDataSegment = $FFA11

;; The segment of the BIOS's variables.
BiosDataSegment = $FFA17

;; Interrupt 8: a tick of the timer. Counts the time and the days, turns the diskette drives' motors off when their time
;; is up, and calls interrupt $1C, which a program may take.
;; Keeps: AX, DX, DS
;; Also: TIMER_INT (PCTR83)
TimerInterrupt = $FFA19

.scope TimerInterrupt

;; Also: T5 (PCAT86)
CountMotor = $FFA4C

.endscope


;; Characters 0 to 127, with 8 bytes each, a row each from the top. The diamond of April 1981, for which
;; `FIRST_FONT` is defined, has a stray dot below it.
;; Also: CRT_CHAR_GEN (PCTR83)
Font = $FFA6E

;; Where the PC's BIOS has <ClockServices>, for programs that go there.
OldClock = $FFE6E

;; Where the PC's BIOS has <TimerInterrupt>, for programs that go there.
OldTimer = $FFEA5

;; The offsets of the vectors of interrupts 8 to $1F, which are in <BIOS_SEGMENT>, or 0 where the BIOS has nothing.
;; Also: VECTOR_TABLE (PCTR83)
VectorTable = $FFEF3

;; An interrupt that nothing expects: turns it off, when it is one of the hardware's, and keeps which it was in
;; <InterruptSeen>.
;; Keeps: AX, DX, DS
;; Also: D11 (XTTR83)
UnexpectedInterrupt = $FFF23

.scope UnexpectedInterrupt

;; Also: HW_INT (XTTR83)
Mask = $FFF39

;; Also: SET_INTR_FLAG (XTTR83)
Keep = $FFF43

;; The interrupts that a program may take have only this, until it does.
;; Also: DUMMY_RETURN (XTTR83)
Return = $FFF49

.endscope


;; Where the PC's BIOS has the interrupt that does nothing.
OldReturn = $FFF53

;; Interrupt 5: prints the screen's text. <PrintScreenState> is 1 meanwhile, 0 when it is done, and $FF after an error.
;; Keeps: all
;; Also: PRINT_SCREEN_1 (PCAT86)
PrintScreen = $FFF54

.scope PrintScreen

;; Also: PRI10 (PCAT86)
NextCharacter = $FFF8F

;; Also: PRI20 (PCAT86)
HaveCharacter = $FFF9D

;; Also: PRI70 (PCAT86)
Failed = $FFFCC

;; Also: PRI80 (PCAT86)
NoPrinter = $FFFD1

;; Also: PRI90 (PCAT86)
Done = $FFFD7

.endscope


;; Goes to a new line on the printer.
;; Keeps: CX
;; Also: CRLF (PCAT86)
PrintNewLine = $FFFDD

;; The first instruction after a reset, where the 8088 starts.
;; Also: P_O_R (XTTR86)
PowerOn = $FFFF0

;; When the BIOS was made, for programs that want to know which one it is.
ReleaseDate = $FFFF5

;; Which machine it is, for programs: an XT with one of the BIOSes of 1986.
MachineModel = $FFFFE

;; Makes the sum of the ROM's bytes 0, together with Cassette BASIC.
RomChecksum = $FFFFF

