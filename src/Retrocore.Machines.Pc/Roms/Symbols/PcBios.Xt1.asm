; rom: $FE000-$FFFFF sha256=85575936cff6bf92f74ef175b3c4dfaef6305b3385296476e96b3b5256ee234a
; data: $FE000-$FE020
; data: $FE059-$FE05A
; data: $FE2B5-$FE2C2
; data: $FE6EF-$FE6F1
; data: $FE726-$FE738
; data: $FE809-$FE82D
; data: $FE87E-$FE986
; data: $FEA87-$FEAAA
; data: $FEC4C-$FEC58
; data: $FEFC5-$FEFD1
; data: $FF041-$FF064
; data: $FF0A1-$FF0FB
; data: $FF794-$FF79B
; data: $FF83A-$FF840
; data: $FF84B-$FF84C
; data: $FF857-$FF858
; data: $FF8FF-$FF93B
; data: $FF9A3-$FF9A8
; data: $FFA61-$FFE6D
; data: $FFEA1-$FFEA4
; data: $FFEED-$FFF22
; data: $FFF4C-$FFF52
; data: $FFFEF-$FFFEF
; data: $FFFF5-$FFFFF
; port: BoardControl
; port: BoardModes
; port: BoardStatus
; port: ColorMode
; port: ColorStatus
; port: DisketteControl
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
; port: ExpansionEnable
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
; number: KeyBufferLimit
; number: TickVector
;; The names of the IBM PC XT's BIOS of August 16, 1982, $FE000-$FFFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8086

;; There is no such function.
;; Also: BAD_CMD (PCTR83)
ERROR_COMMAND = 1

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

;; In <ShiftKeysDown>: Ctrl and Num Lock have stopped the machine until another key.
;; Also: HOLD_STATE (PCTR83)
PAUSED = 8

;; The data would cross a boundary of 64K, which the DMA controller can't.
;; Also: DMA_BOUNDARY (PCTR83)
ERROR_64K = 9

;; Goes to the next line.
LINE_FEED = 10

;; Goes to the line's start.
CARRIAGE_RETURN = 13

;; The segment of the stack that the startup uses.
;; Also: STACK (PCTR83)
STARTUP_STACK = 48

;; The segment of the BIOS's variables.
;; Also: DATA (PCTR83)
BIOS_DATA = 64

;; For <DmaMode>: channel 2 writes the diskette's bytes to memory.
DMA_DISKETTE_READ = 70

;; The segment of <PrintScreenState>.
;; Also: XXDATA (PCTR83)
PRINT_SCREEN_DATA = 80

;; In <DrivesAtHome>: the diskette controller has interrupted.
;; Also: INT_FLAG (PCTR83)
DISKETTE_INTERRUPT = 128

;; The adapter or the drive didn't answer.
;; Also: TIME_OUT (PCTR83)
ERROR_TIME_OUT = 128

;; In <ShiftState>: Ins has turned inserting on.
;; Also: INS_STATE (PCTR83)
INSERT_ON = 128

;; In <MotorsOn>: the operation writes, so the motor has to be at speed first.
WRITING = 128

;; In <RestartFlag>: start again without testing the memory.
WARM_START = 4660

;; The segment of the color adapter's memory.
COLOR_MEMORY = 47104

;; The segment that the ROMs are in.
;; Also: CODE (PCTR83)
BIOS_SEGMENT = 61440

;; The address of the segment that the ROMs are in. A label less this is its offset there.
ROM_BASE = 983040

;; Channel 0's address: the refresh of the memory.
;; Also: DMA (PCTR83)
DmaAddress0 = $00

;; 1 while the screen is being printed, and $FF after an error, in segment <PRINT_SCREEN_DATA>.
;; Also: STATUS_BYTE (PCTR83)
PrintScreenState = $00

;; The first port of each of up to four serial adapters, a word each, or 0.
;; Also: RS232_BASE (PCTR83)
SerialPorts = $00

;; Channel 0's count, less 1.
DmaCount0 = $01

;; Channel 2's address: the diskette.
DmaAddress2 = $04

;; Channel 2's count, less 1.
DmaCount2 = $05

;; The command register, and the status when it is read.
;; Also: DMA08 (PCTR83)
DmaCommand = $08

;; The vector of the interrupt that can't be masked, which the memory's parity check raises.
;; Also: NMI_PTR (PCTR83)
NmiVector = $08

;; The first port of each of up to four printers, a word each, or 0.
;; Also: PRINTER_BASE (PCTR83)
PrinterPorts = $08

;; Turns a channel, in bits 0 and 1, on, or off with bit 2.
DmaMask = $0A

;; A channel's mode, with the channel in bits 0 and 1.
DmaMode = $0B

;; Any write makes the next byte of an address or count the low one.
DmaByteOrder = $0C

;; Any write resets the controller.
DmaReset = $0D

;; What the machine has, as interrupt $11 answers: bit 0, diskette drives; 2 and 3, the board's memory; 4 and 5, the
;; display; 6 and 7, the number of drives, less 1; 9 to 11, serial adapters; 12, the game adapter; 14 and 15,
;; printers.
;; Also: EQUIP_FLAG (PCTR83)
Equipment = $10

;; 1 when the factory's plug is there. A PC then runs its tests over and over. An XT leaves
;; out the keyboard's and the beep, blinks a light, and stops at a fault.
;; Also: MFG_TST (PCTR83)
FactoryTest = $12

;; The memory's size in kilobytes.
;; Also: MEMORY_SIZE (PCTR83)
MemorySize = $13

;; The vector of the interrupt that prints the screen.
;; Also: INT5_PTR (PCTR83)
PrintScreenVector = $14

;; The number of the test that failed, or the high byte of the bad memory's segment, for the factory's equipment.
;; Also: MFG_ERR_FLAG (XTTR83)
FactoryError = $15

;; The shift keys that are down and the locks that are on: <INSERT_ON> and those after it.
;; Also: KB_FLAG (PCTR83)
ShiftState = $17

;; The lock keys that are down now, and <PAUSED>.
;; Also: KB_FLAG_1 (PCTR83)
ShiftKeysDown = $18

;; The character code typed so far with the Alt key and the keypad's digits.
;; Also: ALT_INPUT (PCTR83)
KeypadCode = $19

;; Where the next key's code is taken from <KeyBuffer>. The buffer is empty when this is <KeyBufferTail>.
;; Also: BUFFER_HEAD (PCTR83)
KeyBufferHead = $1A

;; Where the next key's code goes into <KeyBuffer>.
;; Also: BUFFER_TAIL (PCTR83)
KeyBufferTail = $1C

;; The keys typed ahead, up to 15: a word each, the character and then the scan code.
;; Also: KB_BUFFER (PCTR83)
KeyBuffer = $1E

;; The controller's commands.
;; Also: INTA00 (PCTR83)
InterruptControl = $20

;; The vector of the timer's interrupt, the first of the interrupt controller's eight.
;; Also: INT_PTR (PCTR83)
TimerVector = $20

;; A 1 for each of the eight interrupts that is held off: bit 0, the timer; 1, the keyboard; 4, the first serial
;; adapter; 6, the diskette.
;; Also: INTA01 (PCTR83)
InterruptMask = $21

;; The vector of the keyboard's interrupt.
KeyboardVector = $24

;; Bits 0 to 3 are 1 for a drive whose head has been to track 0 since the last reset. Bit 7 is <DISKETTE_INTERRUPT>.
;; Also: SEEK_STATUS (PCTR83)
DrivesAtHome = $3E

;; The end of <KeyBuffer>.
;; Also: KB_BUFFER_END (PCTR83)
KeyBufferLimit = $3E

;; Bits 0 to 3 are 1 for a drive whose motor is on. Bit 7 is <WRITING>.
;; Also: MOTOR_STATUS (PCTR83)
MotorsOn = $3F

;; The vector of the display's services, and the first of those of the BIOS.
;; Also: VIDEO_INT (PCTR83)
DisplayVector = $40

;; The timer's ticks until the motors go off.
;; Also: MOTOR_COUNT (PCTR83)
MotorCount = $40

;; The counter whose end is the timer's interrupt.
;; Also: TIMER0 (PCTR83)
Timer0 = $40

;; How the last operation ended: 0, or one of the codes from <ERROR_TIME_OUT>.
;; Also: DISKETTE_STATUS (PCTR83)
DisketteStatus = $41

;; The counter that asks for each refresh of the memory.
Timer1 = $41

;; Up to seven bytes of status from the diskette controller.
;; Also: NEC_STATUS (PCTR83)
ControllerStatus = $42

;; The counter for the speaker and the cassette.
Timer2 = $42

;; The counters' modes.
;; Also: TIM_CTL (PCTR83)
TimerControl = $43

;; The mode, 0 to 7.
;; Also: CRT_MODE (PCTR83)
DisplayMode = $49

;; The characters in a line, a word.
;; Also: CRT_COLS (PCTR83)
Columns = $4A

;; The bytes of display memory that a page takes.
;; Also: CRT_LEN (PCTR83)
PageLength = $4C

;; The offset of the shown page in display memory.
;; Also: CRT_START (PCTR83)
PageStart = $4E

;; The cursor's place in each of eight pages, a word each: the column, then the row.
;; Also: CURSOR_POSN (PCTR83)
CursorPositions = $50

;; The vector of Cassette BASIC.
;; Also: BASIC_PTR (PCTR83)
BasicVector = $60

;; The cursor's last and first scan lines, in that order.
;; Also: CURSOR_MODE (PCTR83)
CursorShape = $60

;; The keyboard's scan code, or on a PC the first block of switches when bit 7 of <BoardControl> is 1.
;; Also: PORT_A (PCTR83)
KeyboardData = $60

;; What the startup tests now, or the fault that stopped it: the same port, which the XT's board can also write to.
StartupCode = $60

;; Bit 0, counter 2 counts; 1, it drives the speaker; 2, which switches <BoardStatus> shows; 3, the cassette's motor
;; is off; 4 and 5, no parity checks of the board's memory and of the expansion bus; 6, the keyboard's clock may run;
;; 7, clear the keyboard. On the XT, bit 3 is which switches <BoardStatus> shows, and bit 2 has no use.
;; Also: PORT_B (PCTR83)
BoardControl = $61

;; Bits 0 to 3, switches; 4, the cassette's input; 5, counter 2's output; 6, a parity error on the expansion bus; 7,
;; one on the board. On the XT bit 4 is the speaker's line.
;; Also: PORT_C (PCTR83)
BoardStatus = $62

;; The page that shows.
;; Also: ACTIVE_PAGE (PCTR83)
DisplayPage = $62

;; The 8255's control register.
;; Also: CMD_PORT (PCTR83)
BoardModes = $63

;; The port of the display adapter's 6845: $3D4, or $3B4 for the monochrome one.
;; Also: ADDR_6845 (PCTR83)
CrtcPort = $63

;; What was last written to the adapter's mode register.
;; Also: CRT_MODE_SET (PCTR83)
ModeRegister = $65

;; What was last written to the color adapter's color register.
;; Also: CRT_PALETTE (PCTR83)
ColorRegister = $66

;; The address that <StartRom> calls, an offset and then a segment.
;; Also: IO_ROM_INIT (XTTR83)
RomEntry = $67

;; What <UnexpectedInterrupt> found: a 1 for the hardware's interrupt that came, or $FF when it was no such interrupt.
;; Also: INTR_FLAG (XTTR83)
InterruptSeen = $6B

;; The timer's ticks since midnight, or since the machine started: 32 bits, of which this is the low word.
;; Also: TIMER_LOW (PCTR83)
Ticks = $6C

;; The high word of <Ticks>.
;; Also: TIMER_HIGH (PCTR83)
TicksHigh = $6E

;; 1 when midnight has passed since the time was last read or set.
;; Also: TIMER_OFL (PCTR83)
MidnightPassed = $70

;; The vector that <TimerInterrupt> calls, for programs to take.
TickVector = $70

;; Bit 7 is 1 after Ctrl and Break.
;; Also: BIOS_BREAK (PCTR83)
BreakPressed = $71

;; <WARM_START> when Ctrl, Alt and Del restart the machine.
;; Also: RESET_FLAG (PCTR83)
RestartFlag = $72

;; Where <ModeTables> is.
;; Also: PARM_PTR (PCTR83)
ModeTableVector = $74

;; Where the diskette drives' table is, like <DisketteTable>.
;; Also: DISK_POINTER (PCTR83)
DisketteTableVector = $78

;; How long to wait for each of four printers, a byte each.
;; Also: PRINT_TIM_OUT (PCTR83)
PrinterTimeouts = $78

;; Where the shapes of characters 128 to 255 are, for the graphics modes.
;; Also: EXT_PTR (PCTR83)
FontVector = $7C

;; How long to wait for each of four serial adapters, a byte each.
;; Also: RS232_TIM_OUT (PCTR83)
SerialTimeouts = $7C

;; The offset of the keyboard buffer's start.
;; Also: BUFFER_START (PCTR83)
KeyBufferStart = $80

;; Bits 16 to 19 of channel 2's addresses.
DmaPage2 = $81

;; The offset of the keyboard buffer's end.
;; Also: BUFFER_END (PCTR83)
KeyBufferEnd = $82

;; Bits 16 to 19 of channel 1's addresses.
DmaPage1 = $83

;; Bit 7 lets the interrupt that can't be masked through.
NmiMask = $A0

;; The game adapter: the sticks in bits 0 to 3, and the buttons in 4 to 7.
GamePort = $0201

;; The expansion unit's data latch.
ExpansionData = $0210

;; Bit 0 turns the expansion unit on.
ExpansionEnable = $0213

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

;; The diskette adapter's register: bits 0 and 1, a drive; 2, no reset; 3, interrupts and DMA; 4 to 7, the drives'
;; motors.
DisketteControl = $03F2

;; The diskette controller's status: bit 4, busy; 6, the next byte comes from it; 7, it is ready to pass a byte.
DisketteState = $03F4

;; The diskette controller's data.
DisketteData = $03F5

;; Where the factory's test device puts its program, in segment 0.
;; Also: MFG_TEST_RTN (XTTR83)
FactoryProgram = $0500

;; Where a diskette's first sector goes, in segment 0.
;; Also: BOOT_LOCN (PCTR83)
BootSector = $7C00

;; The ROM's part number and the copyright.
Copyright = $FE000

;; Where <ChecksumRom> returns to when <TestRom> has gone to it, before there is memory for a stack.
;; Also: C1 (XTTR83)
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
NextByte = $FE042

;; Also: TST1 (XTTR83)
WaitForByte = $FE049

.endscope


;; Starts the machine: the 8088 comes here from <PowerOn>, and Ctrl, Alt and Del from <KeyboardInterrupt>. There is no
;; stack yet. A fault that a test finds before the display and the speaker work halts the machine, and one in the first
;; 16K of memory shows there for ever.
;;
;; This part tests the flags and the registers.
;; Also: START (XTTR83), RESET (XTTR83)
TestProcessor = $FE05B

.scope TestProcessor

;; Also: ERR01 (XTTR83)
Halt = $FE0AD

.endscope


;; Turns off what might disturb the tests, and adds up this ROM's bytes.
;; Also: C10 (XTTR83)
TestRom = $FE0AE

;; Tests the timer's counter 1 and the DMA controller, and starts the refresh of the memory, which takes both.
;; Also: C11 (XTTR83)
TestDma = $FE0D7

.scope TestDma

;; Also: C12 (XTTR83)
WaitForOnes = $FE0E9

;; Also: C13 (XTTR83)
AllOnes = $FE0F9

;; Also: C14 (XTTR83)
WaitForZeros = $FE0FF

;; Also: C15 (XTTR83)
TestRegisters = $FE10E

;; Also: C16 (XTTR83)
NextPattern = $FE116

;; Also: C17 (XTTR83)
NextRegister = $FE120

;; Also: C18 (XTTR83)
RegisterGood = $FE12E

;; Also: C18C (XTTR83)
SetOthers = $FE15D

.endscope


;; Tests the first 16K of memory, or only clears them after a warm start.
TestLowMemory = $FE165

;; Comes from the test of the first 16K of memory. When they are bad, shows 4 and then the wrong bits at
;; <StartupCode>, over and over.
;; In: zero = set when they are good, AL = the bits that were wrong
;; Also: C24 (XTTR83)
FindMemory = $FE17E

.scope FindMemory

;; Also: C24A (XTTR83)
ShowFault = $FE184

;; Also: C24B (XTTR83)
Wait = $FE188

.endscope


;; Clears the first 16K of memory, after a warm start.
;; Also: CLR_STG (XTTR83)
ClearLowMemory = $FE18E

;; Finds how much memory there is, by writing to each 16K of it, and clears it, as its parity bits are random until
;; then.
;; In: BX = what <RestartFlag> was after a warm start, or else what <TestMemory> left, which isn't <WARM_START>
;; Also: HOW_BIG (XTTR83)
FindSize = $FE192

.scope FindSize

;; Also: FILL_LOOP (XTTR83)
NextBlock = $FE19C

;; Also: HOW_BIG_END (XTTR83)
SetSize = $FE1C2

.endscope


;; Sets up the interrupt controller, the vectors and the switches' settings. If the keyboard's plug has the factory's
;; test device, runs the program that it sends.
;; Also: C25 (XTTR83)
StartInterrupts = $FE1CE

.scope StartInterrupts

;; Also: D3 (XTTR83)
NextVector = $FE1E6

;; Also: D3A (XTTR83)
NextService = $FE1FD

;; Also: D3B (XTTR83)
TryFactoryPlug = $FE232

.endscope


;; Sets both display adapters up, whichever are there, and tests the one that the switches tell of: its memory, and that
;; its two status bits come and go.
;; Also: E6 (XTTR83)
TestDisplay = $FE242

.scope TestDisplay

;; Also: E7 (XTTR83)
HasDisplay = $FE26A

;; Also: E8 (XTTR83)
SetMode = $FE276

;; Also: E9 (XTTR83)
TestDisplayMemory = $FE298

;; Also: E10 (XTTR83)
ShowBar = $FE2AA

;; Also: E10A (XTTR83)
WriteBar = $FE2C6

;; Also: E11 (XTTR83)
TestStatus = $FE2DA

;; Also: E12 (XTTR83)
NextBit = $FE2DC

;; Also: E13 (XTTR83)
WaitForOn = $FE2DE

;; Also: E14 (XTTR83)
IsOn = $FE2E7

;; Also: E15 (XTTR83)
WaitForOff = $FE2E9

;; Also: E17 (XTTR83)
DisplayError = $FE2F0

;; Also: E16 (XTTR83)
IsOff = $FE2FF

;; Also: E18 (XTTR83)
ShowCursor = $FE305

.endscope


;; Looks for ROMs on display adapters, from $C0000 to $C7FFF, and lets each set itself up.
;; Also: E18_1 (XTTR83)
StartDisplayRoms = $FE30A

.scope StartDisplayRoms

;; Also: E18A (XTTR83)
NextRom = $FE30D

;; Also: E18B (XTTR83)
Skip = $FE31F

;; Also: E18C (XTTR83)
IsLast = $FE323

.endscope


;; Tests the interrupt controller.
;; Also: C21 (XTTR83)
TestInterrupts = $FE329

.scope TestInterrupts

;; Also: D4 (XTTR83)
Wait = $FE349

;; Also: D5 (XTTR83)
WaitMore = $FE34B

;; Also: D6 (XTTR83)
BoardError = $FE354

.endscope


;; Tests that the timer's counter 0 is neither too slow nor too fast, and starts the time of day.
;; Also: D7 (XTTR83)
TestTimer = $FE35D

.scope TestTimer

;; Also: D8 (XTTR83)
WaitForTick = $FE371

;; Also: D9 (XTTR83)
Ticked = $FE37C

;; Also: D10 (XTTR83)
WaitWithoutTick = $FE38B

.endscope


;; Tests the keyboard, and sets the hardware's interrupts up.
;; Also: TST12 (XTTR83)
TestKeyboard = $FE3A2

.scope TestKeyboard

;; Also: F5 (XTTR83)
Wait = $FE3CC

;; Also: F6 (XTTR83)
KeyboardError = $FE3D7

;; Also: F7 (XTTR83)
SetVectors = $FE3DE

;; Also: F7A (XTTR83)
NextVector = $FE3EF

.endscope


;; Tests the bus to an expansion unit, if there is one.
;; Also: EXP_IO (XTTR83)
TestExpansionUnit = $FE418

.scope TestExpansionUnit

;; Also: EXP2 (XTTR83)
TestAddress = $FE430

;; Also: EXP3 (XTTR83)
NextAddress = $FE439

;; Also: EXP4 (XTTR83)
NextData = $FE453

;; Also: EXP_ERR (XTTR83)
ExpansionError = $FE463

.endscope


;; Tests the memory above the first 16K, unless this is a warm start, and shows how far it is.
;; Also: E19 (XTTR83)
TestAddedMemory = $FE46A

.scope TestAddedMemory

;; Also: E20 (XTTR83)
CheckRestart = $FE46E

;; Also: E20A (XTTR83)
ShowFirst = $FE479

;; Also: E20B (XTTR83)
FirstShown = $FE47E

;; Also: E21 (XTTR83)
NextBlock = $FE48E

;; Also: PRT_SIZ (XTTR83)
ShowSize = $FE4A6

;; Also: DECIMAL_LOOP (XTTR83)
NextDigit = $FE4AD

;; Also: PRT_DEC_LOOP (XTTR83)
ShowDigit = $FE4BA

;; Also: KB_LOOP (XTTR83)
ShowCharacter = $FE4C6

;; Also: E21A (XTTR83)
MemoryError = $FE4EE

.endscope


;; Looks for ROMs on other adapters, such as the fixed disk's, from $C8000 to $F5FFF, and lets each set itself up.
;; Also: ROM_SCAN (XTTR83)
StartOptionRoms = $FE518

.scope StartOptionRoms

;; Also: ROM_SCAN_1 (XTTR83)
NextRom = $FE51B

;; Also: NEXT_ROM (XTTR83)
Skip = $FE52E

;; Also: ARE_WE_DONE (XTTR83)
IsLast = $FE532

.endscope


;; Adds up the bytes of Cassette BASIC, 8K at a time as in the PC's four ROMs.
;; In: DX = $F600, its segment
;; Also: BASE_ROM_CHK (XTTR83)
TestBasicRoms = $FE53B

.scope TestBasicRoms

;; Also: E4 (XTTR83)
NextRom = $FE53D

;; Also: E5 (XTTR83)
RomGood = $FE549

.endscope


;; Tests the diskette controller and drive 0.
;; Also: F9 (XTTR83)
TestDiskette = $FE552

.scope TestDiskette

;; Also: F10 (XTTR83)
StartDiskettes = $FE559

;; Also: F11 (XTTR83)
Wait = $FE572

;; Also: F12 (XTTR83)
WaitMore = $FE574

;; Also: F13 (XTTR83)
DisketteError = $FE58A

;; Also: F14 (XTTR83)
MotorOff = $FE591

.endscope


;; Sets the keyboard's buffer and the time outs up, and tells how the tests went. After a fault with a message it
;; waits for F1.
;; Also: F15 (XTTR83)
SetBuffer = $FE597

.scope SetBuffer

;; Also: ERR_WAIT (XTTR83)
WaitForF1 = $FE5D9

;; Also: F15A_0 (XTTR83)
TestsGood = $FE5E5

.endscope


;; Looks for printers, serial adapters and the game adapter, and starts the system.
;; Also: F15A (XTTR83)
FindPorts = $FE5F2

.scope FindPorts

;; Also: F15B (XTTR83)
ClearScreen = $FE5FC

;; Also: F15C (XTTR83)
FindPrinters = $FE603

;; Also: F16 (XTTR83)
NextPrinter = $FE60A

;; Also: F17 (XTTR83)
NoPrinter = $FE61D

;; Also: F18 (XTTR83)
SecondSerial = $FE636

;; Also: F19 (XTTR83)
SetEquipment = $FE644

;; Also: F20 (XTTR83)
AllowMemoryErrors = $FE65F

;; Also: F21 (XTTR83)
StartSystem = $FE66D

.endscope


;; Tests memory: writes each number to its first byte, fills it, and goes over it five times, down and up by turns,
;; reading what the last pass wrote and writing something else. The bytes are $AA, $55, $FF, 1 and at last 0.
;; In: CX = the number of words, DS = the memory's segment, ES = the same
;; Out: zero = set when it is good, AL = the bits that were wrong, or 0 after a parity error
;; Also: STGTST_CNT (XTTR83)
TestMemory = $FE66F

.scope TestMemory

;; Also: C2_1 (XTTR83)
NextNumber = $FE674

;; Also: C3 (XTTR83)
PassDown = $FE699

;; Also: C4 (XTTR83)
Pass = $FE69B

;; Also: C5 (XTTR83)
NextByte = $FE69F

;; Also: C6 (XTTR83)
PassUp = $FE6B9

;; Also: C6X (XTTR83)
CheckParity = $FE6C3

;; Also: C7 (XTTR83)
Done = $FE6C9

.endscope


;; Tells of a ROM whose sum is wrong: shows its segment, or for one below $C8000, a display's, beeps once long and twice
;; short.
;; In: DS = the ROM's segment, ES = <BIOS_DATA>, or <FactoryError> isn't set
;; Keeps: AX, DX
;; Also: ROM_ERR (XTTR83)
RomError = $FE6CB

.scope RomError

;; Also: ROM_ERR_END (XTTR83)
Done = $FE6E4

;; Also: ROM_ERR_BEEP (XTTR83)
BeepOnly = $FE6E7

.endscope


;; Interrupt $19: starts the system. Reads the first sector of drive 0's diskette to <BootSector>, and runs it. Without
;; drives, or after four tries, it is Cassette BASIC that starts. The XT always has a drive, and a fixed disk's adapter
;; takes this interrupt over.
;; Also: BOOT_STRAP (PCTR83)
BootServices = $FE6F2

;; Runs the diskette's first sector.
;; Also: H4 (PCTR83)
StartBootSector = $FE721

;; What the 8250 divides its clock of 1.8432 MHz by, for 110, 150, 300, 600, 1,200, 2,400, 4,800 and 9,600 bits a
;; second.
;; Also: A1 (PCTR83)
BaudDivisors = $FE729

;; Interrupt $14: a serial adapter's services. An adapter that isn't there, or another function, gets no answer.
;; In: AH = 0 to set the adapter up, 1 to send, 2 to receive, 3 to read the status, AL = the character to send, or how
;;     to set it up: bits 5 to 7, the speed, as a place in <BaudDivisors>; 0 to 4, the 8250's line control, DX = the
;;     adapter, 0 to 3
;; Out: AH = the line's status, of which a receive gives the errors alone; after a time out, the last status read, the
;;     line's or the modem's, with bit 7 set, AL = the modem's status, or the character sent or received, or 0 after a
;;     receive's time out
;; Keeps: BX, CX, DX, SI, DI, DS
;; Also: RS232_IO (PCTR83)
SerialServices = $FE739

;; Waits until bits of a port are all 1.
;; In: BH = the bits, DX = the port, DI = the adapter, 0 to 3
;; Out: zero = set when they are, AH = what the port gave last
;; Also: WAIT_FOR_STATUS (PCTR83)
WaitForStatus = $FE7F2

.scope WaitForStatus

;; Also: WFS0 (PCTR83)
NextRound = $FE7F5

;; Also: WFS1 (PCTR83)
NextRead = $FE7F7

;; Also: WFS_END (PCTR83)
Done = $FE808

.endscope


;; What the startup shows after a fault, and waits for the key.
;; Also: F3D (XTTR83)
ResumeMessage = $FE809

;; Interrupt $16: the keyboard's services.
;; In: AH = 0 to wait for a key and take it, 1 to look at the next key, 2 to read <ShiftState>
;; Out: AX = the key: AH its scan code, and AL its character, zero = set by function 1 when there is no key, AL =
;;     <ShiftState> for function 2
;; Keeps: BX, DS
;; Also: KEYBOARD_IO (PCTR83)
KeyboardServices = $FE82E

.scope KeyboardServices

;; Also: INT10_END (PCTR83)
Return = $FE86E

.endscope


;; Moves a pointer into the keyboard's buffer on by a key.
;; In: BX = the pointer
;; Out: BX = the next one
;; Also: K4 (PCTR83)
AdvanceKeyPointer = $FE871

;; The scan codes of the shift and lock keys: Ins, Caps Lock, Num Lock, Scroll Lock, Alt, Ctrl, left Shift and right
;; Shift.
;; Also: K6 (PCTR83)
ShiftKeys = $FE87E

;; The bits of <ShiftKeys> in <ShiftState> and <ShiftKeysDown>.
;; Also: K7 (PCTR83)
ShiftBits = $FE886

;; What the keys with scan codes 1 to 58 are with Ctrl, or $FF for nothing.
;; Also: K8 (PCTR83)
CtrlCharacters = $FE88E

;; What the keys from scan code 59 on give with Ctrl in place of a character: F1 to F10, Num Lock, Scroll Lock, and then
;; the keypad.
;; Also: K9 (PCTR83)
CtrlScanCodes = $FE8C8

;; What the keys with scan codes 1 to 58 are without Shift.
;; Also: K10 (PCTR83)
LowerCharacters = $FE8E1

;; What the keys with scan codes 1 to 58 are with Shift.
;; Also: K11 (PCTR83)
UpperCharacters = $FE91B

;; What F1 to F10 give with Shift.
;; Also: K12 (PCTR83)
ShiftScanCodes = $FE955

;; What F1 to F10 give with Alt.
;; Also: K13 (PCTR83)
AltScanCodes = $FE95F

;; What the keypad's keys are with Num Lock, from scan code 71 on.
;; Also: K14 (PCTR83)
KeypadCharacters = $FE969

;; What the keypad's keys give without Num Lock.
;; Also: K15 (PCTR83)
KeypadScanCodes = $FE976

;; Interrupt 9: a key went down, or up, which bit 7 of its scan code says. Puts what it means into the keyboard's
;; buffer, or changes the shift state. Ctrl, Alt and Del start the machine again.
;; Keeps: AX, BX, CX, DX, SI, DI, DS, ES
;; Also: KB_INT (PCTR83)
KeyboardInterrupt = $FE987

;; The scan codes of the keypad's digits, from 0 to 9.
;; Also: K30 (PCTR83)
KeypadDigits = $FEA87

;; The scan codes of the letters, from Q to P, from A to L and from Z to M.
Letters = $FEA91

;; A key while Alt is down, in <KeyboardInterrupt>.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment
;; Also: K31 (PCTR83)
AltKey = $FEAAB

;; A key that is no shift key, without Alt, in <KeyboardInterrupt>. Turns it into a character and a scan code, and puts
;; them into the keyboard's buffer.
;; In: AL = the scan code, AH = the same, ES = the BIOS's segment
;; Also: K38 (PCTR83)
OtherKeys = $FEB02

;; The keyboard is bad.
;; Also: F1 (XTTR83)
KeyboardMessage = $FEC4C

;; The diskette controller or drive 0 is bad.
;; Also: F3 (XTTR83)
DisketteMessage = $FEC52

;; Interrupt $13: the diskette drives' services. A drive's motor may still be starting when a read fails, so a caller
;; should reset and try again, up to three times.
;; In: AH = 0 to reset the controller, 1 to read the status, 2 to read sectors, 3 to write them, 4 to verify them, 5 to
;;     format a track; for functions 2 to 5: DL = the drive, 0 to 3, DH = the head, CH = the track, CL = the first
;;     sector, AL = the number of sectors, ES:BX = the memory, and for function 5 the track, the head, the sector and
;;     its size for each sector on the track, a byte each
;; Out: AH = <DisketteStatus>, carry = set when that is not 0, AL = 0, as <ReadTable> clears what <DoFunction>
;;     gives there
;; Keeps: BX, CX, DX, SI, DI, BP, DS
;; Also: DISKETTE_IO (PCTR83)
DisketteServices = $FEC59

;; Does a function of <DisketteServices>.
;; In: AH = the function, AL = the number of sectors, CX = the track and the sector, DL = the drive, ES:BX = the memory,
;;     BP = where DX is on the stack
;; Out: DisketteStatus = how it went, AL = the number of sectors that were moved, when the controller got to the end
;; Also: J1 (PCTR83)
DoFunction = $FEC85

;; Resets the diskette controller, and gives it the step rate and the head's times of <DisketteTable>.
;; Also: DISK_RESET (PCTR83)
ResetController = $FECB7

;; Out: AL = <DisketteStatus>
;; Also: DISK_STATUS (PCTR83)
ReadDisketteStatus = $FED07

;; In: ES:BX = where the sectors go, DH = how many
;; Also: DISK_READ (PCTR83)
ReadSectors = $FED0B

;; Reads sectors, and leaves the bytes out.
;; In: ES:BX = any memory that doesn't cross a boundary of 64K, DH = how many
;; Also: DISK_VERF (PCTR83)
VerifySectors = $FED14

;; In: ES:BX = four bytes for each sector on the track, DH = how many bytes to move, in the size of a sector
;; Also: DISK_FORMAT (PCTR83)
FormatTrack = $FED18

;; In: ES:BX = the sectors, DH = how many
;; Also: DISK_WRITE (PCTR83)
WriteSectors = $FED3E

;; Starts the motor, moves the head, gives the controller its command, and waits for the end.
;; In: AH = the command, CX = the track and the sector, DL = the drive, BP = where DX is on the stack, carry = set when
;;     <SetUpDma> failed
;; Out: DisketteStatus = how it went, AL = the number of sectors that were moved, when the controller got to the end
;; Also: RW_OPN (PCTR83)
StartOperation = $FED4A

;; Gives the diskette controller a byte. After a time out it returns to its caller's caller.
;; In: AH = the byte
;; Out: carry = clear when the controller took it, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
;; Also: NEC_OUTPUT (PCTR83)
SendByte = $FEE41

;; Reads a byte of the diskette table that <DisketteTableVector> has.
;; In: BX = twice the byte's place in the table, and 1 more to give the byte to the controller as well
;; Out: AH = the byte
;; Keeps: CX, DX, DS
;; Also: GET_PARM (PCTR83)
ReadTable = $FEE6C

;; Moves a drive's head to a track, after a move to track 0 if there was none since the last reset.
;; In: DL = the drive, CH = the track
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: CX, DX
;; Also: SEEK (PCTR83)
MoveToTrack = $FEE7D

;; Sets channel 2 of the DMA controller up.
;; In: AL = <DMA_DISKETTE_READ> or one of those after it, ES:BX = the memory, DH = the number of sectors
;; Out: carry = set when the memory crosses a boundary of 64K, AL = 2
;; Keeps: CX, DX
;; Also: DMA_SETUP (PCTR83)
SetUpDma = $FEEC8

;; Waits for the interrupt after a reset or a move of the head, and asks the controller how it went.
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Also: CHK_STAT_2 (PCTR83)
CheckMove = $FEF12

;; Waits about a second for the diskette's interrupt.
;; Out: carry = set after a time out, DisketteStatus = the errors so far
;; Keeps: AX, BX, CX
;; Also: WAIT_INT (PCTR83)
WaitForInterrupt = $FEF33

;; Interrupt $0E: the diskette controller is done.
;; Keeps: AX, DS
;; Also: DISK_INT (PCTR83)
DisketteInterrupt = $FEF57

;; Reads what the diskette controller has to say into <ControllerStatus>.
;; Out: carry = set when it failed, DisketteStatus = the errors so far
;; Keeps: BX, CX, DX
;; Also: RESULTS (PCTR83)
ReadResults = $FEF69

;; Works out how many sectors were moved, from where the controller stopped.
;; In: CH = the track, CL = the first sector
;; Out: AL = how many
;; Keeps: CX, DX
;; Also: NUM_TRANS (PCTR83)
CountSectors = $FEFAE

;; The table for the diskette drives, which <DisketteTableVector> has unless a program changes it.
;; Also: DISK_BASE (PCTR83)
DisketteTable = $FEFC7

;; Interrupt $17: a printer's services. A printer that isn't there, or another function, gets no answer.
;; In: AH = 0 to print a character, 1 to reset the printer, 2 to read its status, AL = the character, DX = the printer,
;;     0 to 2
;; Out: AH = the status: bit 0, a time out; 3, an error; 4, it is selected; 5, out of paper; 6, it acknowledges; 7, it
;;     is not busy
;; Keeps: AL, BX, CX, DX, SI, DS
;; Also: PRINTER_IO (PCTR83)
PrinterServices = $FEFD2

;; What <DisplayServices> jumps to, by AH. Each gets the caller's AL, BX, CX and DX, the mode in AH, the switches of the
;; display in DI, <BIOS_DATA> in DS and the display's memory in ES. They end at <ReturnFromDisplay>, or by themselves
;; when they give something back in BX, CX or DX.
;; Also: M1 (PCTR83)
DisplayFunctions = $FF045

;; Interrupt $10: the display's services. An AH above 15 does nothing. BX, CX and DX are kept too, except by functions
;; 3, 4 and 15, which give something back in them.
;; In: AH = 0 to set a mode, 1 to set the cursor's shape, 2 to move the cursor, 3 to read where it is, 4 to read the
;;     light pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write one with its
;;     attribute, 10 to write one alone, 11 to set colors, 12 to write a dot, 13 to read a dot, 14 to write like a
;;     terminal, 15 to read the mode
;; Keeps: SI, DI, DS, ES
;; Also: VIDEO_IO (PCTR83)
DisplayServices = $FF065

;; The values of the 6845's 16 registers: for modes 0 and 1, for modes 2 and 3, for the graphics modes 4 to 6, and for
;; the monochrome adapter's mode 7. <ModeTableVector> has this table unless a program changes it.
;; Also: VIDEO_PARMS (PCTR83)
ModeTables = $FF0A4

;; The bytes of a page, for each two modes.
;; Also: M5 (PCTR83)
PageLengths = $FF0E4

;; The characters in a line, for each mode.
;; Also: M6 (PCTR83)
ModeColumns = $FF0EC

;; What goes into <ColorMode>, or <MonochromeMode>, for each mode: bit 0, 80 columns; 1, graphics; 2, no colors; 3, the
;; display on; 4, 640 dots; 5, the attribute's bit 7 blinks.
;; Also: M7 (PCTR83)
ModeRegisters = $FF0F4

;; Sets the display's mode, and clears its memory. With the monochrome adapter it is always mode 7.
;; In: AL = the mode: 0 and 1, 40 columns; 2 and 3, 80 columns; 4 and 5, 320 by 200 dots; 6, 640 by 200 dots; 7, the
;;     monochrome adapter. Modes 0, 2, 5 and 6 send no color burst
;; Also: SET_MODE (PCTR83)
SetMode = $FF0FC

;; The end of <DisplayServices>.
;; Also: VIDEO_RETURN (PCTR83)
ReturnFromDisplay = $FF1C5

;; In: CH = the cursor's first scan line, CL = the last one
;; Also: SET_CTYPE (PCTR83)
SetCursorShape = $FF1CD

;; Writes a word to two registers of the 6845.
;; In: AH = the first register, CH = its value, CL = the value of the next
;; Out: AL = CL, DX = the port of the 6845's data
;; Also: M16 (PCTR83)
WriteCrtc = $FF1D8

;; In: DH = the row, DL = the column, BH = the page
;; Also: SET_CPOS (PCTR83)
MoveCursor = $FF1EE

;; Puts the cursor at a place on the page that shows.
;; In: AH = the row, AL = the column
;; Also: M18 (PCTR83)
ShowCursorAt = $FF206

;; In: AL = the page
;; Also: ACT_DISP_PAGE (PCTR83)
ShowPage = $FF217

;; In: BH = the page
;; Out: DH = the row, DL = the column, CX = <CursorShape>
;; Also: READ_CURSOR (PCTR83)
ReadCursor = $FF239

;; In: BH = 0 to set the background's color, or the border's in text, to BL, 0 to 31; else, BL's bit 0 is the palette of
;;     modes 4 and 5: 0 for green, red and brown, 1 for cyan, magenta and white
;; Also: SET_COLOR (PCTR83)
SetColors = $FF24E

;; Out: AL = <DisplayMode>, AH = the characters in a line, BH = <DisplayPage>
;; Also: VIDEO_STATE (PCTR83)
ReadMode = $FF274

;; In: AH = the row, AL = the column
;; Out: AX = its offset in a page of text
;; Keeps: BX, CX, DX
;; Also: POSITION (PCTR83)
FindCharacter = $FF285

;; Moves lines up in a window of the page that shows, and clears those below.
;; In: AH = the mode, AL = the number of lines, or 0 to clear the window, CH = its top row, CL = its left column, DH =
;;     its bottom row, DL = its right column, BH = the attribute of the cleared lines
;; Also: SCROLL_UP (PCTR83)
ScrollUp = $FF296

;; Prepares to scroll text. With 80 columns the color adapter would show snow, so the display goes off, at a vertical
;; retrace.
;; In: AX = a corner of the window, its row and its column, CX = the top left one, DX = the bottom right one, BL = the
;;     number of lines
;; Out: DI = where the corner is, SI = the same, AX = the bytes in BL lines, BP = the bytes in a line, DH = the window's
;;     rows, DL = its columns, CH = 0, DS = ES, zero = set when BL is 0
;; Also: SCROLL_POSITION (PCTR83)
PrepareScroll = $FF2E2

;; In: DS:SI = a row, ES:DI = where it goes, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: N10 (PCTR83)
MoveRow = $FF328

;; In: ES:DI = the row, AX = the blank and its attribute, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: N11 (PCTR83)
ClearRow = $FF331

;; Moves lines down in a window of the page that shows, and clears those above.
;; Inherit: <ScrollUp> In
;; Also: SCROLL_DOWN (PCTR83)
ScrollDown = $FF338

;; In: AH = the mode, BH = the page
;; Out: AL = the character at the cursor, AH = its attribute, in text
;; Also: READ_AC_CURRENT (PCTR83)
ReadCharacter = $FF374

;; In: BH = the page
;; Out: BX = the offset of its cursor in the display's memory, CX = 0
;; Also: FIND_POSITION (PCTR83)
FindCursor = $FF39E

;; In: AH = the mode, AL = the character, BL = its attribute, or its color in graphics, BH = the page, CX = how many to
;;     write, from the cursor on
;; Also: WRITE_AC_CURRENT (PCTR83)
WriteWithAttribute = $FF3B9

;; Writes characters, and leaves the attributes as they are.
;; In: AH = the mode, AL = the character, BL = its color in graphics, BH = the page, CX = how many to write, from the
;;     cursor on
;; Also: WRITE_C_CURRENT (PCTR83)
WriteCharacter = $FF3EC

;; In: DX = the row, CX = the column
;; Out: AL = the dot's color
;; Also: READ_DOT (PCTR83)
ReadDot = $FF41E

;; In: DX = the row, CX = the column, AL = the color, and bit 7 to combine it with what is there by an exclusive or
;; Also: WRITE_DOT (PCTR83)
WriteDot = $FF42F

;; In: DX = the row, CX = the column, AL = a color
;; Out: SI = the dot's offset, AH = the mask of its bits, CL = how far they are from the top, DH = how many there are,
;;     AL = the color at the top
;; Also: R3 (PCTR83)
FindDot = $FF452

;; <ScrollUp> in the graphics modes.
;; In: AL = the number of lines, or 0 to clear the window, CX = its top left corner, DX = its bottom right one, BH = the
;;     byte to clear with
;; Also: GRAPHICS_UP (PCTR83)
ScrollGraphicsUp = $FF495

;; <ScrollDown> in the graphics modes.
;; Inherit: <ScrollGraphicsUp> In
;; Also: GRAPHICS_DOWN (PCTR83)
ScrollGraphicsDown = $FF4EE

;; Moves a pair of dot rows, an even and an odd one.
;; In: DS:SI = the even one, ES:DI = where it goes, DL = the bytes in a row, CH = 0
;; Out: SI = the odd one, DI = where that went, CX = 0
;; Also: R17 (PCTR83)
MoveRows = $FF54E

;; Fills a pair of dot rows, an even and an odd one.
;; In: ES:DI = the even one, AL = the byte, DL = the bytes in a row, CH = 0
;; Out: DI = the odd one, CX = 0
;; Also: R18 (PCTR83)
ClearRows = $FF567

;; Draws a character at page 0's cursor in the graphics modes, once or more in a row.
;; In: AL = the character, BL = its color, and bit 7 to combine it with what is there by an exclusive or, CX = how many
;; Also: GRAPHICS_WRITE (PCTR83)
WriteGraphicsCharacter = $FF578

;; Finds the character that is drawn at page 0's cursor in the graphics modes.
;; Out: AL = the character, or 0 when none looks like that
;; Also: GRAPHICS_READ (PCTR83)
ReadGraphicsCharacter = $FF629

;; In: BL = a color, 0 to 3
;; Out: BX = the color for eight dots
;; Keeps: CX
;; Also: S19 (PCTR83)
ExpandColor = $FF6AE

;; In: AL = eight bits
;; Out: AX = each of them twice
;; Keeps: BX, CX, DX
;; Also: S21 (PCTR83)
DoubleBits = $FF6C3

;; Turns eight dots of modes 4 and 5 into a byte of a font: 1 for each dot that isn't 0.
;; In: DS:SI = the two bytes, SS:BP = where the byte goes
;; Out: BP = the byte after it
;; Also: S23 (PCTR83)
ReadMediumRow = $FF6E5

;; Out: AX = the offset of page 0's cursor in the graphics memory, half of it with 320 dots
;; Also: S26 (PCTR83)
FindGraphicsCursor = $FF702

;; In: AH = a row, AL = a column
;; Out: AX = its offset in the graphics memory, half of it with 320 dots
;; Keeps: BX, CX, DX
;; Also: GRAPH_POSN (PCTR83)
FindGraphicsCharacter = $FF705

;; Writes a character at the cursor of the page that shows, and moves the cursor on, to a new line when it has to. The
;; last line's end scrolls the page. <BELL>, <BACKSPACE>, <LINE_FEED> and <CARRIAGE_RETURN> do what they say.
;; In: AL = the character, BL = its color in graphics, BH = the page that shows, in the 1981 versions, which take the
;;     cursor's place from page BH
;; Also: WRITE_TTY (PCTR83)
WriteTerminal = $FF718

;; How many characters the light pen's address is too high, for each mode.
;; Also: V1 (PCTR83)
PenCorrections = $FF794

;; Reads where the light pen is, and readies it for the next time.
;; Out: AH = 1 when it saw the display with its switch on, else 0; and then DH = the row, DL = the column, CH = the row
;;     of dots, BX = the column of dots
;; Also: READ_LPEN (PCTR83)
ReadPen = $FF79C

;; Interrupt $12.
;; Out: AX = <MemorySize>
;; Keeps: DS
;; Also: MEMORY_SIZE_DET (PCTR83)
ReadMemorySize = $FF841

;; Interrupt $11.
;; Out: AX = <Equipment>
;; Keeps: DS
;; Also: EQUIPMENT (PCTR83)
ReadEquipment = $FF84D

;; Interrupt $15: the cassette's services on the PC. The XT has no cassette, and answers that there is no such function.
;; Out: carry = set, AH = $86
;; Keeps: AL, BX, CX, DX, DS
;; Also: CASSETTE_IO (XTTR83)
CassetteServices = $FF859

;; Interrupt 2: shows a memory's parity error, looks for the 16K that has it, and halts. After the address it shows S
;; for the system unit's memory, or E for the expansion unit's.
;; Keeps: AX
;; Also: NMI_INT (XTTR83)
NmiInterrupt = $FF85F

.scope NmiInterrupt

;; Also: NMI_1 (XTTR83)
ParityError = $FF869

;; Also: D13 (XTTR83)
Show = $FF87A

;; Also: NMI_LOOP (XTTR83)
NextBlock = $FF899

;; Also: PRT_NMI (XTTR83)
Found = $FF8BC

;; Also: SYS_BOX_ERR (XTTR83)
InSystemUnit = $FF8E4

;; Also: HLT_NMI (XTTR83)
Halt = $FF8E9

;; Also: D14 (XTTR83)
Done = $FF8F0

.endscope


;; Adds up the 8K of a ROM.
;; In: DS:BX = the ROM
;; Out: zero = set when the sum is 0, AL = the sum, BX = after the ROM, CX = 0
;; Keeps: AH, DX
;; Also: ROS_CHECKSUM (XTTR83)
ChecksumRom = $FF8F2

;; Adds up bytes, as <ChecksumRom> does.
;; In: DS:BX = the bytes, CX = how many
;; Out: zero = set when the sum is 0, AL = the sum, BX = after the bytes, CX = 0
;; Keeps: AH, DX
;; Also: ROS_CHECKSUM_CNT (XTTR83)
ChecksumBytes = $FF8F5

.scope ChecksumBytes

;; Also: C26 (XTTR83)
NextByte = $FF8F7

.endscope


;; The board is bad: its interrupt controller, its timer, or the refresh.
;; Also: E0 (XTTR83)
BoardMessage = $FF8FF

;; What follows the segment of bad memory, and the bits that were wrong.
;; Also: E1 (XTTR83)
MemoryMessage = $FF904

;; What follows the segment of a ROM whose sum is wrong.
;; Also: F3A (XTTR83)
RomMessage = $FF90A

;; The expansion unit is bad.
;; Also: F3C (XTTR83)
ExpansionMessage = $FF90F

;; A parity error in the memory on the expansion bus.
;; Also: D1 (XTTR83)
ExpansionParityMessage = $FF915

;; A parity error in the board's memory.
;; Also: D2 (XTTR83)
BoardParityMessage = $FF925

;; A parity error that didn't come again.
;; Also: D2A (XTTR83)
UnknownAddressMessage = $FF935

;; The timer's interrupt in the factory's tests, by its own vector in version 4 and by <TickVector> in 5: turns a
;; light that hangs on the keyboard's clock on or off.
;; Keeps: AX
;; Also: BLINK_INT (XTTR83)
BlinkInterrupt = $FF93C

;; Checks the sum of an adapter's ROM, and calls its first instruction, which is after its two marks and its length.
;; In: DS = the ROM's segment, DX = the same, BX = 0
;; Out: DX = the segment after the ROM, ES = <BIOS_DATA>, if the ROM leaves it
;; Also: ROM_CHECK (XTTR83)
StartRom = $FF953

.scope StartRom

;; Also: ROM_CHECK_1 (XTTR83)
Good = $FF977

;; Also: ROM_CHECK_END (XTTR83)
Done = $FF98A

.endscope


;; Shows a byte as two hexadecimal digits.
;; In: AL = the byte
;; Out: AH = <DisplayMode>, BH = 0, CL = 4
;; Also: XPC_BYTE (XTTR83)
PrintByte = $FF98B

;; Shows a hexadecimal digit.
;; In: AL = the digit, 0 to 15
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XLAT_PR (XTTR83)
PrintDigit = $FF996

;; Shows a character on the page that shows, which is page 0 in the tests.
;; In: AL = the character
;; Out: AH = <DisplayMode>, BH = 0
;; Also: PRT_HEX (XTTR83)
PrintCharacter = $FF99C

;; The ports that a printer can have: on the monochrome adapter, and on a printer adapter set to the first or the
;; second.
;; Also: F4 (XTTR83)
PossiblePrinters = $FF9A3

PossiblePrintersEnd = $FF9A9

;; Shows a fault's message. With switch 1 on it halts then, with <FactoryError> at <StartupCode>.
;; In: SI = the message, in the BIOS's segment
;; Out: BP = not 0, which tells <SetBuffer> that there was a fault
;; Keeps: DS
;; Also: E_MSG (XTTR83)
PrintMessage = $FF9A9

.scope PrintMessage

;; Also: MFG_HALT (XTTR83)
Halt = $FF9B9

;; Also: G12 (XTTR83)
Done = $FF9C8

.endscope


;; Shows text, up to its <LINE_FEED>.
;; In: SI = the text, in the BIOS's segment
;; Out: AL = <LINE_FEED>, SI = after the text
;; Keeps: DS
;; Also: P_MSG (XTTR83)
PrintText = $FF9CA

.scope PrintText

;; Also: G12A (XTTR83)
NextCharacter = $FF9CA

.endscope


;; Beeps to tell of a fault, or that the startup's tests are over. In the factory's tests, it halts after the long
;; beeps as <PrintMessage> does.
;; In: DH = the number of long beeps, DL = the number of short ones
;; Keeps: DS
;; Also: ERR_BEEP (XTTR83)
ErrorBeeps = $FF9D8

.scope ErrorBeeps

;; Also: G1 (XTTR83)
LongBeep = $FF9E2

;; Also: G2 (XTTR83)
WaitAfterLong = $FF9E7

;; Also: G3 (XTTR83)
ShortBeep = $FF9F6

;; Also: G4 (XTTR83)
WaitAfterShort = $FF9FB

;; Also: G5 (XTTR83)
Wait = $FFA01

;; Also: G6 (XTTR83)
WaitMore = $FFA03

.endscope


;; Sounds the speaker at 896 Hz for some quarter second at a time.
;; In: BL = how many quarter seconds
;; Out: AL = <BoardControl> as it was, AH = the same, BL = 0, CX = 0
;; Also: BEEP (XTTR83)
Beep = $FFA08

.scope Beep

;; Also: G7 (XTTR83)
Wait = $FFA1F

.endscope


;; Resets the keyboard, and reads what it answers.
;; In: DS = 0
;; Out: BL = the scan code, $AA from a keyboard that is well, CX = 0 if none came
;; Also: KBD_RESET (XTTR83)
ResetKeyboard = $FFA2A

.scope ResetKeyboard

;; Also: G8 (XTTR83)
Hold = $FFA31

.endscope


;; Waits up to half a second for a scan code, with only the keyboard's interrupt on.
;; In: DS = 0
;; Out: BL = the scan code, CX = 0 if none came
;; Also: SP_TEST (XTTR83)
ReadScanCode = $FFA37

.scope ReadScanCode

;; Also: G9 (XTTR83)
Wait = $FFA47

;; Also: G10 (XTTR83)
Read = $FFA50

.endscope


;; Out: DS = <BIOS_DATA>
;; Keeps: AX
;; Also: DDS (XTTR83)
SetDataSegment = $FFA59

;; Characters 0 to 127, with 8 bytes each, a row each from the top. The diamond of April 1981, for which
;; `FIRST_FONT` is defined, has a stray dot below it.
;; Also: CRT_CHAR_GEN (PCTR83)
Font = $FFA6E

;; Interrupt $1A: the time of day, in ticks of which there are 18.2 a second.
;; In: AH = 0 to read it, 1 to set it to CX and DX
;; Out: CX = <TicksHigh>, DX = <Ticks>, AL = <MidnightPassed>, for function 0
;; Keeps: DS
;; Also: TIME_OF_DAY (PCTR83)
TimeServices = $FFE6E

;; Interrupt 8: a tick of the timer. Counts the time, turns the diskette drives' motors off when their time is up, and
;; calls interrupt $1C, which a program may take.
;; Keeps: AX, DX, DS
;; Also: TIMER_INT (PCTR83)
TimerInterrupt = $FFEA5

;; The services for interrupts 8 to $1F. The startup puts them into the vectors.
;; Also: VECTOR_TABLE (PCTR83)
VectorTable = $FFEF3

;; An interrupt that nothing expects: turns it off, when it is one of the hardware's, and keeps which it was in
;; <InterruptSeen>.
;; Keeps: AX, DX, DS
;; Also: D11 (XTTR83)
UnexpectedInterrupt = $FFF23

.scope UnexpectedInterrupt

;; Also: HW_INT (XTTR83)
Mask = $FFF3A

;; Also: SET_INTR_FLAG (XTTR83)
Keep = $FFF44

;; The interrupts that a program may take have only this, until it does.
;; Also: DUMMY_RETURN (XTTR83)
Return = $FFF4B

.endscope


;; The interrupts that a program may take, until it does. The XT's vectors have <UnexpectedInterrupt::Return> for them,
;; and this is there only because the PC's BIOS has it here.
DoNothing = $FFF53

;; Interrupt 5: prints the page that shows, unless that is going on already. <PrintScreenState> tells how it went.
;; Keeps: AX, BX, CX, DX, DS
;; Also: PRINT_SCREEN (PCTR83)
PrintScreen = $FFF54

.scope PrintScreen

;; Also: PRI10 (PCTR83)
NextCharacter = $FFF7F

;; Also: PRI15 (PCTR83)
HaveCharacter = $FFF8D

;; Also: ERR10 (PCTR83)
Failed = $FFFBB

;; Also: EXIT (PCTR83)
Done = $FFFC5

.endscope


;; Starts a new line on the first printer.
;; Out: AH = the printer's status, DX = 0
;; Also: CRLF (PCTR83)
PrintNewLine = $FFFCB

;; Shows a segment as an address, with a 0 and a blank after it.
;; In: DX = the segment
;; Out: AH = <DisplayMode>, BH = 0, CL = 4
;; Keeps: DX
;; Also: PRT_SEG (XTTR83)
PrintSegment = $FFFDA

;; The first instruction, at the address where the 8088 starts.
PowerOn = $FFFF0

ReleaseDate = $FFFF5

;; Which machine it is, for programs: $FF, a PC, or $FE, an XT. The first version has the PC's.
MachineModel = $FFFFE

;; Makes the sum of the ROM's bytes 0, with the bytes before it.
RomChecksum = $FFFFF

