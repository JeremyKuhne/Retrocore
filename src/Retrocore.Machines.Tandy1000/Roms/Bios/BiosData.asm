; retrocore: style=strict

;; The data areas of a Tandy 1000's BIOS, in the lowest memory. Most are an IBM PC's.
;;
;; A program reaches the BIOS's variables in segment <BIOS_DATA>, and the names here are their offsets in it.

;; The segment of the BIOS's variables.
BIOS_DATA = $0040

; The adapters, as offsets in the segment of the BIOS's variables. The startup fills these in.

;; What the machine has, as interrupt $11 answers: bit 0, diskette drives; 1, an 8087; 2 and 3, always 1; 4 and 5, the
;; display; 6 and 7, the number of drives, less 1; 8, no DMA controller; 9 to 11, serial ports; 12, the joysticks; 14
;; and 15, printers.
Equipment = $0010

;; The memory's size in kilobytes, without the 16 that the display keeps.
MemorySize = $0013

;; The memory's size in kilobytes, with the display's.
TotalMemory = $0015

; The keyboard.

;; The shift keys that are down and the locks that are on: <INSERT_ON> and those after it.
ShiftState = $0017

;; The lock keys that are down now, and <PAUSED>.
ShiftKeysDown = $0018

;; The character code typed so far with the Alt key and the keypad's digits.
KeypadCode = $0019

;; Where the next key's code is taken from <KeyBuffer>. The buffer is empty when this is <KeyBufferTail>.
KeyBufferHead = $001A

;; Where the next key's code goes into <KeyBuffer>.
KeyBufferTail = $001C

;; The keys typed ahead, up to 15: a word each, the character and then the scan code.
KeyBuffer = $001E

; The diskette drives.

;; Bits 0 to 3 are 1 for a drive whose head has been to track 0 since the last reset. Bit 7 is <DISKETTE_INTERRUPT>.
DrivesAtHome = $003E

;; Bits 0 to 3 are 1 for a drive whose motor is on.
MotorsOn = $003F

;; The timer's ticks until the motors go off.
MotorCount = $0040

;; How the last operation ended: 0, or one of the codes from <ERROR_TIME_OUT>.
DisketteStatus = $0041

;; Up to seven bytes of status from the diskette controller.
ControllerStatus = $0042

; The display.

;; The mode, 0 to 10.
DisplayMode = $0049

;; The characters in a line, a word.
Columns = $004A

;; The bytes of display memory that a page takes.
PageLength = $004C

;; The offset of the shown page in display memory.
PageStart = $004E

;; The cursor's last and first scan lines, in that order.
CursorShape = $0060

;; The page that shows.
DisplayPage = $0062

;; The port of the display adapter's 6845: $3D4, or $3B4 for the monochrome one.
CrtcPort = $0063

;; What was last written to the adapter's mode register.
ModeRegister = $0065

;; What was last written to <ColorPort>.
ColorRegister = $0066

;; Where a far call goes: the offset of the start of an adapter's ROM, and then its segment.
RomEntry = $0067

;; The segment of <RomEntry>.
RomEntrySegment = $0069

;; The unexpected interrupt that came last: its bit in the interrupt controller, or $FF for a program's.
LastInterrupt = $006B


; The time.

;; The timer's ticks since midnight, or since the machine started: 32 bits, of which this is the low word.
Ticks = $006C

;; The high word of <Ticks>.
TicksHigh = $006E

;; Not 0 when midnight has passed since the time was last read or set: how many times it did.
MidnightPassed = $0070

; The system.

;; Bit 7 is 1 after Ctrl and Break.
BreakPressed = $0071

;; <WARM_START> when Ctrl, Alt and Del restart the machine.
RestartFlag = $0072

;; The offset of the keyboard buffer's start.
KeyBufferStart = $0080

;; The offset of the keyboard buffer's end.
KeyBufferEnd = $0082

;; What was last written to <PageRegister>.
ShownPages = $008A

;; A far routine that gets each key of Tandy's keyboard but Break's 0, in AX, before <KeyBuffer> does, or 0. With carry
;; set the key goes no further.
KeyRoutine = $00B0

;; $FF when F1 was down at the start: the palette is grays, for a monochrome monitor.
GrayPalette = $00B4

.if VERSION >= 2
;; What the startup found on the board and its bus: <DRIVE_A_80_TRACKS> and those after it.
BoardFlags = $00B5

;; What was last written to <HighPageRegister>.
HighPages = $00B7
.endif

; The bits of the variables above.

;; In <ShiftState>: Ins has turned inserting on.
INSERT_ON = $80

;; In <ShiftState>: Caps Lock is on.
CAPS_LOCK_ON = $40

;; In <ShiftState>: Num Lock is on.
NUM_LOCK_ON = $20

;; In <ShiftState>: Scroll Lock is on.
SCROLL_LOCK_ON = $10

;; In <ShiftState>: Alt is down.
ALT_DOWN = $08

;; In <ShiftState>: Ctrl is down.
CTRL_DOWN = $04

;; In <ShiftState>: the left Shift is down.
LEFT_SHIFT_DOWN = $02

;; In <ShiftState>: the right Shift is down.
RIGHT_SHIFT_DOWN = $01

;; In <ShiftKeysDown>: Ins is down.
INSERT_DOWN = $80

;; In <ShiftKeysDown>: Caps Lock is down.
CAPS_LOCK_DOWN = $40

;; In <ShiftKeysDown>: Num Lock is down.
NUM_LOCK_DOWN = $20

;; In <ShiftKeysDown>: Scroll Lock is down.
SCROLL_LOCK_DOWN = $10

;; In <ShiftKeysDown>: Hold, or Ctrl and Num Lock on a PC's keyboard, has stopped the machine.
PAUSED = $08

.if VERSION >= 2
;; In <ShiftKeysDown>: the Hold key is down.
HOLD_DOWN = $02
.endif

;; In <DrivesAtHome>: the diskette controller has interrupted.
DISKETTE_INTERRUPT = $80

;; In <RestartFlag>: start again with the same locks, and in version 2 without testing the memory.
WARM_START = $1234

.if VERSION >= 2
;; In <BoardFlags>: the first diskette drive has 80 tracks.
DRIVE_A_80_TRACKS = $01

;; In <BoardFlags>: the second diskette drive has 80 tracks.
DRIVE_B_80_TRACKS = $02

;; In <BoardFlags>: the keyboard sends the codes of a PC's, so <PcKeyboardInterrupt> reads it. The BIOS never sets this.
PC_KEYBOARD = $04

;; In <BoardFlags>: the processor runs at 7.16 MHz.
FAST_CLOCK = $08

;; In <BoardFlags>: a color adapter is on the bus, in place of the board's display.
COLOR_CARD = $10

;; In <BoardFlags>: a monochrome adapter is on the bus.
MONOCHROME_CARD = $20

;; In <BoardFlags>, while the machine starts: F3 has made the drives change places.
DRIVES_SWAPPED = $8000
.endif

; What ended a diskette operation, in <DisketteStatus>.

;; The adapter or the drive didn't answer.
ERROR_TIME_OUT = $80

;; The head didn't get to its track.
ERROR_SEEK = $40

;; The controller failed.
ERROR_CONTROLLER = $20

;; The data doesn't match its check.
ERROR_CRC = $10

;; The data would cross a boundary of 64K, which the DMA controller can't.
ERROR_64K = $09

;; The DMA controller was too late.
ERROR_DMA = $08

;; The sector isn't on the track.
ERROR_NO_SECTOR = $04

;; The diskette is protected against writing.
ERROR_WRITE_PROTECT = $03

;; There is no address mark.
ERROR_NO_MARK = $02

;; There is no such function.
ERROR_COMMAND = $01

; Other places in the lowest memory.

;; Where the values of the 6845's registers are, like <ModeTable>.
ModeTableVector = $1D*4

;; Where the diskette drives' table is, like <DisketteTable>.
DisketteTableVector = $1E*4

;; Where the shapes of characters 128 to 255 are, for the graphics modes.
FontVector = $1F*4

;; Where the shapes of characters 0 to 127 are for the graphics modes, like <Font>. An IBM PC has no vector for them.
LowFontVector = $44*4

;; The segment of the stack that the startup uses.
STARTUP_STACK = $0030

;; The end of the startup's stack.
STARTUP_STACK_TOP = $0100

;; The segment of <PrintScreenState>.
PRINT_SCREEN_DATA = $0050

;; 1 while the screen is being printed, and $FF after an error, in segment <PRINT_SCREEN_DATA>.
PrintScreenState = $0000

; The variables of the tests before <StartMachine>, in the display's memory, which is the only one that works for sure.

;; Their segment.
TEST_DATA = $BBE8

;; The segment of their stack, once they have one.
TEST_STACK = $BBF0

.if VERSION = 1
;; The segment after the memory that the sizing found, where the display's memory goes.
TestMemoryEnd = $000B

;; How many times 64K the sizing found.
TestMemoryBlocks = $000D

;; How many of the memory's errors show, up to 15.
TestErrors = $000E

;; 1 while the memory has no error, and what was written where it has one.
TestWritten = $0010

;; <ShiftState>'s locks before the machine started again.
TestShiftState = $0012

;; <RestartFlag> before the tests of the memory.
TestRestartFlag = $0014
.else
;; The segment after the memory that the sizing found, where the display's memory goes.
TestMemoryEnd = $0000

;; How many of the memory's errors show, up to 15.
TestErrors = $0002

;; 1 while the memory has no error, and what was written where it has one.
TestWritten = $0004

;; <ShiftState>'s locks before the machine started again.
TestShiftState = $0006

;; <RestartFlag> before the tests of the memory.
TestRestartFlag = $0008

;; The segment of the display's memory that the tests write to.
TestDisplay = $000A

;; How many times 64K the sizing found.
TestMemoryBlocks = $000E

;; The display adapters on the bus: bit 0, a color one, and bit 1, a monochrome one.
TestCards = $000F
.endif
