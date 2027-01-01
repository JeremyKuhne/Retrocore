; rom: $FE000-$FFFFF sha256=3700c345f3dcb76039986429ade9ff0cffbc2f0cae535b987b95a5de8aa0094f
; data: $FE000-$FE017
; data: $FE05A-$FE05A
; data: $FE2C1-$FE2C2
; data: $FE63D-$FE642
; data: $FE6D7-$FE6DC
; data: $FE6E9-$FE6F1
; data: $FE728-$FE738
; data: $FE87E-$FE986
; data: $FEA87-$FEAAA
; data: $FEFC5-$FEFD1
; data: $FF041-$FF064
; data: $FF0A1-$FF0FB
; data: $FF794-$FF79B
; data: $FF83A-$FF840
; data: $FF84B-$FF84C
; data: $FF857-$FF858
; data: $FFA67-$FFE6D
; data: $FFEA1-$FFEA4
; data: $FFEED-$FFF3D
; data: $FFF46-$FFF46
; data: $FFFDA-$FFFEF
; data: $FFFF5-$FFFFF
; port: BoardControl
; port: BoardModes
; port: BoardStatus
; port: ColorMode
; port: ColorStatus
; port: DisketteControl
; port: DisketteState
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
; port: InterruptControl
; port: InterruptMask
; port: KeyboardData
; port: MonochromeMode
; port: MonochromeStatus
; port: NmiMask
; port: Timer0
; port: Timer1
; port: Timer2
; port: TimerControl
; number: DmaAddress0
; number: KeyBufferLimit
; number: SerialPorts
; number: TickVector
;; The names of the IBM PC's BIOS of October 27, 1982, $FE000-$FFFFF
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

;; The kilobytes of memory on the expansion bus, which the startup takes from the switches.
;; Also: IO_RAM_SIZE (PCTR83)
AddedMemory = $15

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

;; The timer's count at the tape's last edge.
;; Also: EDGE_CNT (PCTR83)
EdgeTime = $67

;; The check of the tape's block so far.
;; Also: CRC_REG (PCTR83)
TapeCrc = $69

;; The tape's level when it was last read, in bit 4.
;; Also: LAST_VAL (PCTR83)
TapeLevel = $6B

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

;; Where a diskette's first sector goes, in segment 0.
;; Also: BOOT_LOCN (PCTR83)
BootSector = $7C00

;; The ROM's part number and the copyright.
Copyright = $FE000

;; Where <ChecksumRom> returns to in <TestRom>, before there is memory for a stack.
;; Also: C1 (PCTR83)
ChecksumReturn = $FE016

;; Tests 16K of memory: fills it, and goes over it five times, down and up by turns, reading what the last pass wrote
;; and writing something else. The bytes are $AA, $55, $FF, 1 and at last 0.
;; In: DS = the memory's segment, ES = the same
;; Out: zero = set when it is good, AL = the bits that were wrong, or 0 after a parity error
;; Also: STGTST (PCTR83)
TestMemory16K = $FE018

;; Tests memory, as <TestMemory16K> does.
;; In: CX = the number of bytes, DS = the memory's segment, ES = the same
;; Out: zero = set when it is good, AL = the bits that were wrong, or 0 after a parity error
;; Also: STGTST_CNT (PCTR83)
TestMemory = $FE01B

;; Starts the machine: the 8088 comes here from <PowerOn>, and Ctrl, Alt and Del from <KeyboardInterrupt>. There is no
;; stack yet. A fault that a test finds before the display and the speaker work halts the machine.
;;
;; This part tests the flags and the registers.
;; Also: START (PCTR83), RESET (PCTR83)
TestProcessor = $FE05B

.scope TestProcessor

;; Also: ERR01 (PCTR83)
Halt = $FE0AD

.endscope


;; Turns off what might disturb the tests, and adds up this ROM's bytes.
;; Also: C10 (PCTR83)
TestRom = $FE0AE

;; Tests the timer's counter 1 and the DMA controller, and starts the refresh of the memory, which takes both.
;; Also: C11 (PCTR83)
TestDma = $FE0D1

;; Tests the first 16K of memory, but not after a warm start. <ClearMemory> then clears the memory, whose
;; parity bits are random until then.
TestLowMemory = $FE14B

;; Clears the board's memory, and then the memory on the expansion bus when that is 256K or more.
;; Also: C24 (PCTR83)
ClearMemory = $FE162

;; Sets up the interrupt controller and a stack. If the keyboard's plug has the factory's test device, runs the program
;; that it sends.
;; Also: C21 (PCTR83)
StartInterrupts = $FE1B4

;; Points the first 32 interrupts at <UnexpectedInterrupt>, and tests the interrupt controller.
;; Also: C25 (PCTR83)
TestInterrupts = $FE1F7

;; Tests that the timer's counter 0 is neither too slow nor too fast, and starts the time of day.
;; Also: D7 (PCTR83)
TestTimer = $FE23F

;; Reads the switches, and takes the display that they tell of.
;; Also: E6 (PCTR83)
ReadSwitches = $FE2AD

;; Interrupt 2: shows a memory's parity error, and halts. The memory on the board and the memory on the expansion bus
;; have a message each.
;; Keeps: AX
;; Also: NMI_INT (PCTR83)
NmiInterrupt = $FE2C3

;; Tests the display adapter: its memory, and that its two status bits come and go.
;; In: AL = the display's switches, bits 4 and 5, AH = 0
;; Also: E7 (PCTR83)
TestDisplay = $FE2E1

;; Looks for ROMs on display adapters, from $C0000 to $C7FFF, and lets each set itself up.
;; Also: E18_1 (PCTR83)
StartDisplayRoms = $FE363

;; Tests the bus to an expansion unit, if there is one.
;; Also: EXP_IO (PCTR83)
TestExpansionUnit = $FE382

.scope TestExpansionUnit

;; Also: EXP1 (PCTR83)
NextPattern = $FE39A

;; Also: EXP_ERR (PCTR83)
ExpansionError = $FE3BD

.endscope


;; Works out the memory's size from the switches, and tests what is above the first 16K, unless this is a warm start.
;; Also: E19 (PCTR83)
TestAddedMemory = $FE3C4

;; Tests the keyboard, and sets the hardware's interrupts up.
;; Also: TST12 (PCTR83)
TestKeyboard = $FE43B

;; Tests the cassette's circuits: with the motor off, its output comes back to its input, where the length of a pulse is
;; measured.
;; Also: TST13 (PCTR83)
TestCassette = $FE483

;; Looks for ROMs on other adapters, from $C8000 to $F5FFF, and lets each set itself up.
;; Also: ROM_SCAN (PCTR83)
StartOptionRoms = $FE4BC

.scope StartOptionRoms

;; Also: ROM_SCAN_1 (PCTR83)
NextRom = $FE4BF

;; Also: NEXT_ROM (PCTR83)
Skip = $FE4CF

;; Also: ARE_WE_DONE (PCTR83)
IsLast = $FE4D3

.endscope


;; Adds up the bytes of Cassette BASIC's four ROMs.
;; In: DX = $F600, their segment
;; Also: BASE_ROM_CHK (PCTR83)
TestBasicRoms = $FE4DC

;; Tests the diskette controller and drive 0, if the switches say that there are drives.
;; Also: F9 (PCTR83)
TestDiskette = $FE4F1

;; Sets the keyboard's buffer up, looks for printers, serial adapters and the game adapter, and starts the system.
;; Also: F15A (PCTR83)
FindPorts = $FE53C

;; Beeps to tell of a fault, or that the startup's tests are over. In the factory's tests, long beeps go on for
;; ever, and the light that blinks stops.
;; In: DH = the number of long beeps, DL = the number of short ones
;; Keeps: DS
;; Also: ERR_BEEP (PCTR83)
ErrorBeeps = $FE5CF

;; Sounds the speaker at 896 Hz for some quarter second at a time.
;; In: BL = how many quarter seconds
;; Out: AL = <BoardControl> as it was, AH = the same, BL = 0, CX = 0
;; Also: BEEP (PCTR83)
Beep = $FE603

;; Shows a byte as two hexadecimal digits.
;; In: AL = the byte
;; Out: AH = <DisplayMode>, BH = 0, CL = 4
;; Also: XPC_BYTE (PCTR83)
PrintByte = $FE625

;; Shows a hexadecimal digit.
;; In: AL = the digit, 0 to 15
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XLAT_PR (PCTR83)
PrintDigit = $FE630

;; Shows a character on the page that shows, which is page 0 in the tests.
;; In: AL = the character
;; Out: AH = <DisplayMode>, BH = 0
;; Also: PRT_HEX (PCTR83)
PrintCharacter = $FE636

;; The ports that a printer can have: on the monochrome adapter, and on a printer adapter set to the first or the
;; second.
;; Also: F4 (PCTR83)
PossiblePrinters = $FE63D

PossiblePrintersEnd = $FE643

;; Resets the keyboard, and reads what it answers.
;; Out: BL = the scan code, $AA from a keyboard that is well, CX = 0 if none came
;; Also: KBD_RESET (PCTR83)
ResetKeyboard = $FE643

;; Waits up to a third of a second for a scan code, with only the keyboard's interrupt on.
;; Out: BL = the scan code, CX = 0 if none came
;; Also: SP_TEST (PCTR83)
ReadScanCode = $FE650

;; The timer's interrupt in the factory's tests: turns a light that hangs on the keyboard's clock on or off. In the 1981
;; versions it only goes on for a moment.
;; Also: BLINK_INT (PCTR83)
BlinkInterrupt = $FE66D

;; Checks the sum of an adapter's ROM, and calls its first instruction, which is after its two marks and its length.
;; In: DS = the ROM's segment, DX = the same, BX = 0
;; Out: DX = the segment after the ROM
;; Also: ROM_CHECK (PCTR83)
StartRom = $FE684

.scope StartRom

;; Also: ROM_CHECK_1 (PCTR83)
Good = $FE6A6

;; Also: ROM_CHECK_END (PCTR83)
Done = $FE6B9

.endscope


;; Shows a message, up to its <LINE_FEED>. In the factory's tests it beeps instead. The 1981 versions take the message's
;; length, and end the line themselves.
;; In: SI = the message, in the BIOS's segment, CX = its length, in the 1981 versions
;; Out: DS = <BIOS_DATA>
;; Also: P_MSG (PCTR83)
PrintMessage = $FE6BA

;; What follows the segment of a ROM whose sum is wrong.
;; Also: F3A (PCTR83)
RomMessage = $FE6D7

;; The hardware's interrupts that no service takes.
;; Keeps: AX
;; Also: D_EOI (PCTR83)
EndInterrupt = $FE6DD

;; Runs the diskette's first sector.
;; Also: H4 (PCTR83)
StartBootSector = $FE6E4

;; Interrupt $19: starts the system. Reads the first sector of drive 0's diskette to <BootSector>, and runs it. Without
;; drives, or after four tries, it is Cassette BASIC that starts. The XT always has a drive, and a fixed disk's adapter
;; takes this interrupt over.
;; Also: BOOT_STRAP (PCTR83)
BootServices = $FE6F2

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


;; Tells of a ROM whose sum is wrong: shows its segment, or for one at $C8000 or below, a display's, beeps once long and
;; twice short.
;; In: DS = the ROM's segment
;; Keeps: AX, DX
;; Also: ROM_ERR (PCTR83)
RomError = $FE809

.scope RomError

;; Also: ROM_ERR_END (PCTR83)
Done = $FE823

;; Also: ROM_ERR_BEEP (PCTR83)
BeepOnly = $FE826

.endscope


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

;; Adds up the bytes of a ROM of 8K.
;; In: DS = its segment, BX = its offset
;; Out: zero = set when the sum is 0, AL = the sum, BX = the byte after it, CX = 0
;; Also: ROS_CHECKSUM (PCTR83)
ChecksumRom = $FEC4C

;; Adds up bytes, as <ChecksumRom> does.
;; In: CX = the number of bytes, DS = their segment, BX = their offset
;; Out: zero = set when the sum is 0, AL = the sum, BX = the byte after them, CX = 0
;; Also: ROS_CHECKSUM_CNT (PCTR83)
ChecksumBytes = $FEC4F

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

;; Where the test of the first 16K of memory returns to, before there is memory for a stack. IBM's listing calls it C2,
;; as the XT's calls its own, which is in `StartupXt.asm`.
ClearReturn = $FF041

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

;; Interrupt $15: the cassette's services.
;; In: AH = 0 to start the motor, 1 to stop it, 2 to read CX bytes to ES:BX, 3 to write CX bytes from ES:BX
;; Out: carry = set after an error, AH = 0, or 1 when the data doesn't match its check, 2 when it breaks off, 4 when
;;     none was found, $80 when there is no such function, BX = after the last byte, DX = the number of bytes read, CX =
;;     0 after writing
;; Keeps: DS
;; Also: CASSETTE_IO (PCTR83)
CassetteServices = $FF859

;; Does a function of <CassetteServices>.
;; Also: W1 (PCTR83)
DoCassette = $FF86A

;; Out: AH = 0, carry = clear
;; Also: MOTOR_ON (PCTR83)
StartMotor = $FF881

;; Out: AH = 0, carry = clear
;; Also: MOTOR_OFF (PCTR83)
StopMotor = $FF88A

;; Reads blocks of 256 bytes, each with a check of 16 bits after it. Before the first there is a leader of 1s, a 0, and
;; a byte of $16.
;; In: ES:BX = where the bytes go, CX = how many
;; Out: carry = set after an error, AH = 0, or the error as <CassetteServices> gives it, BX = after the last byte, DX =
;;     the number of bytes read
;; Also: READ_BLOCK (PCTR83)
ReadTape = $FF890

;; Out: AL = the byte, carry = set when the data breaks off, TapeCrc = the check with the byte in it
;; Keeps: BX, CX
;; Also: READ_BYTE (PCTR83)
ReadTapeByte = $FF94B

;; Waits for the tape's level to change, and measures how long that took.
;; Out: BX = the timer's counts since the last change, CX = 0 when there was none
;; Keeps: DX
;; Also: READ_HALF_BIT (PCTR83)
ReadHalfPeriod = $FF979

;; Writes blocks of 256 bytes, as <ReadTape> reads them. The byte after the last one fills the last block.
;; In: ES:BX = the bytes, CX = how many
;; Out: AX = 0, BX = after the last byte, CX = 0
;; Also: WRITE_BLOCK (PCTR83)
WriteTape = $FF9A1

;; Writes the next 256 bytes and their check, and goes on until all are written, for <WriteTape>.
;; Also: WR_BLOCK (PCTR83)
WriteTapeBlock = $FF9CC

;; In: AL = the byte
;; Out: TapeCrc = the check with the byte in it
;; Keeps: AX, CX
;; Also: WRITE_BYTE (PCTR83)
WriteTapeByte = $FFA10

;; Writes a bit: a period of about a millisecond for a 1, and half of that for a 0.
;; In: carry = the bit
;; Also: WRITE_BIT (PCTR83)
WriteTapeBit = $FFA27

;; In: AX = the count
;; Also: W31 (PCTR83)
SetTimer2 = $FFA3D

;; Adds a bit to <TapeCrc>, whose polynomial is $1021.
;; In: carry = the bit
;; Out: AX = <TapeCrc>
;; Also: CRC_GEN (PCTR83)
AddToCrc = $FFA44

;; Starts the motor, and gives it 0.4 seconds to get up to speed.
;; Out: AH = 0, BL = 0, CX = 0
;; Also: BEGIN_OP (PCTR83)
StartTape = $FFA58

;; What follows the place and the wrong bits of bad memory.
;; Also: E1 (PCTR83)
MemoryMessage = $FFA67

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

;; The expansion unit is bad.
;; Also: F3B (PCTR83)
ExpansionMessage = $FFEED

;; The services for interrupts 8 to $1F. The startup puts them into the vectors.
;; Also: VECTOR_TABLE (PCTR83)
VectorTable = $FFEF3

;; A parity error in the board's memory.
;; Also: D2 (PCTR83)
BoardParityMessage = $FFF23

;; The keyboard is bad.
;; Also: F1 (PCTR83)
KeyboardMessage = $FFF33

;; The cassette's circuits are bad.
;; Also: F2 (PCTR83)
CassetteMessage = $FFF39

;; Out: DS = <BIOS_DATA>
;; Keeps: AX
;; Also: DDS (PCTR83)
SetDataSegment = $FFF3E

;; An interrupt that nothing expects: turns all of the hardware's interrupts off. The startup's tests see by AH that it
;; came.
;; Out: AH = 1
;; Also: D11 (PCTR83)
UnexpectedInterrupt = $FFF47

;; The interrupts that a program may take, until it does. The XT's vectors have `UnexpectedInterrupt::Return` for them,
;; and this is there only because the PC's BIOS has it here.
;; Also: DUMMY_RETURN (PCTR83)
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

;; A parity error in the memory on the expansion bus.
;; Also: D1 (PCTR83)
ExpansionParityMessage = $FFFDA

;; The diskette controller or drive 0 is bad.
;; Also: F3 (PCTR83)
DisketteMessage = $FFFEA

;; The first instruction, at the address where the 8088 starts.
PowerOn = $FFFF0

ReleaseDate = $FFFF5

;; Makes the sum of the ROM's bytes 0, with the bytes before it.
RomChecksum = $FFFFD

