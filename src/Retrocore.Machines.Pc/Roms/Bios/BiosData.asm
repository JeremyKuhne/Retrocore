; retrocore: style=strict

;; The data areas of an IBM PC's BIOS, in the lowest memory.
;;
;; A program reaches the BIOS's variables in segment <BIOS_DATA>, and the names here are their offsets in it.

;; The segment of the BIOS's variables.
;; Also: DATA (PCTR83)
BIOS_DATA = $0040

; The adapters, as offsets in the segment of the BIOS's variables. The startup fills these in.

.if VERSION >= 3
;; The first port of each of up to four serial adapters, a word each, or 0.
;; Also: RS232_BASE (PCTR83)
SerialPorts = $0000
.endif

.if VERSION >= 3
;; The first port of each of up to four printers, a word each, or 0.
;; Also: PRINTER_BASE (PCTR83)
PrinterPorts = $0008
.endif

;; What the machine has, as interrupt $11 answers: bit 0, diskette drives; 2 and 3, the board's memory; 4 and 5, the
;; display; 6 and 7, the number of drives, less 1; 9 to 11, serial adapters; 12, the game adapter; 14 and 15,
;; printers.
;; Also: EQUIP_FLAG (PCTR83)
Equipment = $0010

;; 1 when the factory's plug is there. A PC then runs its tests over and over. An XT leaves
;; out the keyboard's and the beep, blinks a light, and stops at a fault.
;; Also: MFG_TST (PCTR83)
FactoryTest = $0012

;; The memory's size in kilobytes.
;; Also: MEMORY_SIZE (PCTR83)
MemorySize = $0013

.if VERSION <= 3
;; The kilobytes of memory on the expansion bus, which the startup takes from the switches.
;; Also: IO_RAM_SIZE (PCTR83)
AddedMemory = $0015
.else
;; The number of the test that failed, or the high byte of the bad memory's segment, for the factory's equipment.
;; Also: MFG_ERR_FLAG (XTTR83)
FactoryError = $0015
.endif

; The keyboard.

;; The shift keys that are down and the locks that are on: <INSERT_ON> and those after it.
;; Also: KB_FLAG (PCTR83)
ShiftState = $0017

;; The lock keys that are down now, and <PAUSED>.
;; Also: KB_FLAG_1 (PCTR83)
ShiftKeysDown = $0018

;; The character code typed so far with the Alt key and the keypad's digits.
;; Also: ALT_INPUT (PCTR83)
KeypadCode = $0019

;; Where the next key's code is taken from <KeyBuffer>. The buffer is empty when this is <KeyBufferTail>.
;; Also: BUFFER_HEAD (PCTR83)
KeyBufferHead = $001A

;; Where the next key's code goes into <KeyBuffer>.
;; Also: BUFFER_TAIL (PCTR83)
KeyBufferTail = $001C

;; The keys typed ahead, up to 15: a word each, the character and then the scan code.
;; Also: KB_BUFFER (PCTR83)
KeyBuffer = $001E

;; The end of <KeyBuffer>.
;; Also: KB_BUFFER_END (PCTR83)
KeyBufferLimit = $003E

; The diskette drives.

;; Bits 0 to 3 are 1 for a drive whose head has been to track 0 since the last reset. Bit 7 is <DISKETTE_INTERRUPT>.
;; Also: SEEK_STATUS (PCTR83)
DrivesAtHome = $003E

;; Bits 0 to 3 are 1 for a drive whose motor is on. Bit 7 is <WRITING>.
;; Also: MOTOR_STATUS (PCTR83)
MotorsOn = $003F

;; The timer's ticks until the motors go off.
;; Also: MOTOR_COUNT (PCTR83)
MotorCount = $0040

;; How the last operation ended: 0, or one of the codes from <ERROR_TIME_OUT>.
;; Also: DISKETTE_STATUS (PCTR83)
DisketteStatus = $0041

;; Up to seven bytes of status from the diskette controller.
;; Also: NEC_STATUS (PCTR83)
ControllerStatus = $0042

; The display.

;; The mode, 0 to 7.
;; Also: CRT_MODE (PCTR83)
DisplayMode = $0049

;; The characters in a line, a word.
;; Also: CRT_COLS (PCTR83)
Columns = $004A

;; The bytes of display memory that a page takes.
;; Also: CRT_LEN (PCTR83)
PageLength = $004C

;; The offset of the shown page in display memory.
;; Also: CRT_START (PCTR83)
PageStart = $004E

.if VERSION >= 3
;; The cursor's place in each of eight pages, a word each: the column, then the row.
;; Also: CURSOR_POSN (PCTR83)
CursorPositions = $0050
.endif

;; The cursor's last and first scan lines, in that order.
;; Also: CURSOR_MODE (PCTR83)
CursorShape = $0060

;; The page that shows.
;; Also: ACTIVE_PAGE (PCTR83)
DisplayPage = $0062

;; The port of the display adapter's 6845: $3D4, or $3B4 for the monochrome one.
;; Also: ADDR_6845 (PCTR83)
CrtcPort = $0063

;; What was last written to the adapter's mode register.
;; Also: CRT_MODE_SET (PCTR83)
ModeRegister = $0065

;; What was last written to the color adapter's color register.
;; Also: CRT_PALETTE (PCTR83)
ColorRegister = $0066

.if VERSION <= 3
; The cassette.

;; The timer's count at the tape's last edge.
;; Also: EDGE_CNT (PCTR83)
EdgeTime = $0067

;; The check of the tape's block so far.
;; Also: CRC_REG (PCTR83)
TapeCrc = $0069

;; The tape's level when it was last read, in bit 4.
;; Also: LAST_VAL (PCTR83)
TapeLevel = $006B
.else
; The XT has no cassette, and the startup uses its variables.

;; The address that <StartRom> calls, an offset and then a segment.
;; Also: IO_ROM_INIT (XTTR83)
RomEntry = $0067

;; What <UnexpectedInterrupt> found: a 1 for the hardware's interrupt that came, or $FF when it was no such interrupt.
;; Also: INTR_FLAG (XTTR83)
InterruptSeen = $006B
.endif

; The time.

;; The timer's ticks since midnight, or since the machine started: 32 bits, of which this is the low word.
;; Also: TIMER_LOW (PCTR83)
Ticks = $006C

;; The high word of <Ticks>.
;; Also: TIMER_HIGH (PCTR83)
TicksHigh = $006E

;; 1 when midnight has passed since the time was last read or set.
;; Also: TIMER_OFL (PCTR83)
MidnightPassed = $0070

; The system.

;; Bit 7 is 1 after Ctrl and Break.
;; Also: BIOS_BREAK (PCTR83)
BreakPressed = $0071

;; <WARM_START> when Ctrl, Alt and Del restart the machine.
;; Also: RESET_FLAG (PCTR83)
RestartFlag = $0072

;; How long to wait for each of four printers, a byte each.
;; Also: PRINT_TIM_OUT (PCTR83)
PrinterTimeouts = $0078

;; How long to wait for each of four serial adapters, a byte each.
;; Also: RS232_TIM_OUT (PCTR83)
SerialTimeouts = $007C

;; The offset of the keyboard buffer's start.
;; Also: BUFFER_START (PCTR83)
KeyBufferStart = $0080

;; The offset of the keyboard buffer's end.
;; Also: BUFFER_END (PCTR83)
KeyBufferEnd = $0082

; The bits of the variables above.

;; In <ShiftState>: Ins has turned inserting on.
;; Also: INS_STATE (PCTR83)
INSERT_ON = $80

;; In <ShiftState>: Caps Lock is on.
;; Also: CAPS_STATE (PCTR83)
CAPS_LOCK_ON = $40

;; In <ShiftState>: Num Lock is on.
;; Also: NUM_STATE (PCTR83)
NUM_LOCK_ON = $20

;; In <ShiftState>: Scroll Lock is on.
;; Also: SCROLL_STATE (PCTR83)
SCROLL_LOCK_ON = $10

;; In <ShiftState>: Alt is down.
;; Also: ALT_SHIFT (PCTR83)
ALT_DOWN = $08

;; In <ShiftState>: Ctrl is down.
;; Also: CTL_SHIFT (PCTR83)
CTRL_DOWN = $04

;; In <ShiftState>: the left Shift is down.
;; Also: LEFT_SHIFT (PCTR83)
LEFT_SHIFT_DOWN = $02

;; In <ShiftState>: the right Shift is down.
;; Also: RIGHT_SHIFT (PCTR83)
RIGHT_SHIFT_DOWN = $01

;; In <ShiftKeysDown>: Ins is down.
;; Also: INS_SHIFT (PCTR83)
INSERT_DOWN = $80

;; In <ShiftKeysDown>: Caps Lock is down.
;; Also: CAPS_SHIFT (PCTR83)
CAPS_LOCK_DOWN = $40

;; In <ShiftKeysDown>: Num Lock is down.
;; Also: NUM_SHIFT (PCTR83)
NUM_LOCK_DOWN = $20

;; In <ShiftKeysDown>: Scroll Lock is down.
;; Also: SCROLL_SHIFT (PCTR83)
SCROLL_LOCK_DOWN = $10

;; In <ShiftKeysDown>: Ctrl and Num Lock have stopped the machine until another key.
;; Also: HOLD_STATE (PCTR83)
PAUSED = $08

;; In <DrivesAtHome>: the diskette controller has interrupted.
;; Also: INT_FLAG (PCTR83)
DISKETTE_INTERRUPT = $80

;; In <MotorsOn>: the operation writes, so the motor has to be at speed first.
WRITING = $80

;; In <RestartFlag>: start again without testing the memory.
WARM_START = $1234

; What ended a diskette operation, in <DisketteStatus>.

;; The adapter or the drive didn't answer.
;; Also: TIME_OUT (PCTR83)
ERROR_TIME_OUT = $80

;; The head didn't get to its track.
;; Also: BAD_SEEK (PCTR83)
ERROR_SEEK = $40

;; The controller failed.
;; Also: BAD_NEC (PCTR83)
ERROR_CONTROLLER = $20

;; The data doesn't match its check.
;; Also: BAD_CRC (PCTR83)
ERROR_CRC = $10

;; The data would cross a boundary of 64K, which the DMA controller can't.
;; Also: DMA_BOUNDARY (PCTR83)
ERROR_64K = $09

;; The DMA controller was too late.
;; Also: BAD_DMA (PCTR83)
ERROR_DMA = $08

;; The sector isn't on the track.
;; Also: RECORD_NOT_FND (PCTR83)
ERROR_NO_SECTOR = $04

;; The diskette is protected against writing.
;; Also: WRITE_PROTECT (PCTR83)
ERROR_WRITE_PROTECT = $03

;; There is no address mark.
;; Also: BAD_ADDR_MARK (PCTR83)
ERROR_NO_MARK = $02

;; There is no such function.
;; Also: BAD_CMD (PCTR83)
ERROR_COMMAND = $01

; Other places in the lowest memory.

;; The segment of the interrupts' vectors, four bytes each: an offset, then a segment.
;; Also: ABS0 (PCTR83)
INTERRUPT_VECTORS = $0000

;; The vector of the interrupt that can't be masked, which the memory's parity check raises.
;; Also: NMI_PTR (PCTR83)
NmiVector = $02*4

;; The vector of the interrupt that prints the screen.
;; Also: INT5_PTR (PCTR83)
PrintScreenVector = $05*4

;; The vector of the timer's interrupt, the first of the interrupt controller's eight.
;; Also: INT_PTR (PCTR83)
TimerVector = $08*4

;; The vector of the keyboard's interrupt.
KeyboardVector = $09*4

;; The vector of the display's services, and the first of those of the BIOS.
;; Also: VIDEO_INT (PCTR83)
DisplayVector = $10*4

;; The vector of Cassette BASIC.
;; Also: BASIC_PTR (PCTR83)
BasicVector = $18*4

;; The vector that <TimerInterrupt> calls, for programs to take.
TickVector = $1C*4

;; Where <ModeTables> is.
;; Also: PARM_PTR (PCTR83)
ModeTableVector = $1D*4

;; Where the diskette drives' table is, like <DisketteTable>.
;; Also: DISK_POINTER (PCTR83)
DisketteTableVector = $1E*4

;; Where the shapes of characters 128 to 255 are, for the graphics modes.
;; Also: EXT_PTR (PCTR83)
FontVector = $1F*4

;; The segment of the stack that the startup uses.
;; Also: STACK (PCTR83)
STARTUP_STACK = $0030

;; The end of the startup's stack.
;; Also: TOS (PCTR83)
STARTUP_STACK_TOP = $0100

.if VERSION >= 4
;; Where the factory's test device puts its program, in segment 0.
;; Also: MFG_TEST_RTN (XTTR83)
FactoryProgram = $0500
.endif

;; Where a diskette's first sector goes, in segment 0.
;; Also: BOOT_LOCN (PCTR83)
BootSector = $7C00

;; The segment of <PrintScreenState>.
;; Also: XXDATA (PCTR83)
PRINT_SCREEN_DATA = $0050

;; 1 while the screen is being printed, and $FF after an error, in segment <PRINT_SCREEN_DATA>.
;; Also: STATUS_BYTE (PCTR83)
PrintScreenState = $0000
