; retrocore: style=strict

;; The data areas of the IBM PCjr's BIOS, in the lowest memory.
;;
;; A program reaches the BIOS's variables in segment <BIOS_DATA>, and the names here are their offsets in it. Those
;; that a register is added to are at the end of the main file.

;; The segment of the BIOS's variables.
;; Also: DATA (PCJR83)
BIOS_DATA = $0040

; The adapters, as offsets in the segment of the BIOS's variables. The startup fills these in.

;; What the machine has, as interrupt $11 answers: bit 0, diskette drives; 2 and 3, the memory; 4 and 5, the display;
;; 6 and 7, the number of drives, less 1; 8, no DMA; 9 to 11, serial ports; 12, the joysticks; 13, a serial printer;
;; 14 and 15, printers.
;; Also: EQUIP_FLAG (PCJR83)
Equipment = $0010

;; Counts the errors in what the keyboard sends.
;; Also: KBD_ERR (PCJR83)
KeyboardErrors = $0012

;; The size of the first 64K or 128K of the memory in kilobytes, without the display's 16K. Memory above 128K is only in
;; <AllMemory>.
;; Also: MEMORY_SIZE (PCJR83)
MemorySize = $0013

;; The memory's size in kilobytes, with the display's.
;; Also: TRUE_MEM (PCJR83)
AllMemory = $0015

; The keyboard.

;; The shift keys that are down and the locks that are on: <INSERT_ON> and those after it.
;; Also: KB_FLAG (PCJR83)
ShiftState = $0017

;; The lock keys that are down now, <PAUSED>, and how the keyboard sounds.
;; Also: KB_FLAG_1 (PCJR83)
ShiftKeysDown = $0018

;; The character code typed so far with the Alt key and digits.
;; Also: ALT_INPUT (PCJR83)
KeypadCode = $0019

;; Where the next key's code is taken from the buffer. The buffer is empty when this is <KeyBufferTail>.
;; Also: BUFFER_HEAD (PCJR83)
KeyBufferHead = $001A

;; Where the next key's code goes into the buffer.
;; Also: BUFFER_TAIL (PCJR83)
KeyBufferTail = $001C

;; The keys typed ahead, up to 15: a word each, the character and then the scan code. <KeyBufferStart> can put the
;; buffer elsewhere.
;; Also: KB_BUFFER (PCJR83)
KeyBuffer = $001E

; The diskette drives.

;; Bits 0 to 2 are 1 for a drive whose head has been to track 0 since the last reset.
;; Also: SEEK_STATUS (PCJR83)
DrivesAtHome = $003E

;; Bits 0 to 3 are 1 for a drive whose motor is on. Bit 7 is <WRITING>.
;; Also: MOTOR_STATUS (PCJR83)
MotorsOn = $003F

;; The timer's ticks until the motors go off.
;; Also: MOTOR_COUNT (PCJR83)
MotorCount = $0040

;; How the last operation ended: 0, or one of the codes from <ERROR_TIME_OUT>.
;; Also: DISKETTE_STATUS (PCJR83)
DisketteStatus = $0041

; The display.

;; The mode, 0 to 6 or 8 to $0A.
;; Also: CRT_MODE (PCJR83)
DisplayMode = $0049

;; The characters in a line, a word.
;; Also: CRT_COLS (PCJR83)
Columns = $004A

;; The bytes of display memory that a page takes.
;; Also: CRT_LEN (PCJR83)
PageLength = $004C

;; The offset of the shown page in display memory.
;; Also: CRT_START (PCJR83)
PageStart = $004E

;; The cursor's last and first scan lines, in that order after function 1 of interrupt $10. <SetMode> leaves them the
;; other way around.
;; Also: CURSOR_MODE (PCJR83)
CursorShape = $0060

;; The page that shows.
;; Also: ACTIVE_PAGE (PCJR83)
DisplayPage = $0062

;; The port of the display's 6845, $3D4.
;; Also: ADDR_6845 (PCJR83)
CrtcPort = $0063

;; What the video gate array's first mode register has.
;; Also: CRT_MODE_SET (PCJR83)
ModeRegister = $0065

;; The border's color that <SetMode> or function 11 of interrupt $10 set last. Function 16 changes the gate array's
;; register 2, but not this.
;; Also: CRT_PALETTE (PCJR83)
ColorRegister = $0066

; The cassette.

;; The timer's count at the tape's last edge.
;; Also: EDGE_CNT (PCJR83)
EdgeTime = $0067

;; The check of the tape's block so far.
;; Also: CRC_REG (PCJR83)
TapeCrc = $0069

;; The tape's level when it was last read, in bit 4.
;; Also: LAST_VAL (PCJR83)
TapeLevel = $006B

; The time.

;; The timer's ticks since midnight, or since the machine started: 32 bits, of which this is the low word.
;; Also: TIMER_LOW (PCJR83)
Ticks = $006C

;; The high word of <Ticks>.
;; Also: TIMER_HIGH (PCJR83)
TicksHigh = $006E

;; 1 when midnight has passed since the time was last read or set.
;; Also: TIMER_OFL (PCJR83)
MidnightPassed = $0070

; The system.

;; Bit 7 is 1 after Fn and Break.
;; Also: BIOS_BREAK (PCJR83)
BreakPressed = $0071

;; <WARM_START> when Ctrl, Alt and Del restart the machine, or <START_TESTS> for the ROM's tests.
;; Also: RESET_FLAG (PCJR83)
RestartFlag = $0072

; More of the diskette drives.

;; The track that each of three drives' heads is at, a byte each.
;; Also: TRACK0 (PCJR83)
DriveTracks = $0074

; More of the keyboard.

;; Where the keys' buffer begins.
;; Also: BUFFER_START (PCJR83)
KeyBufferStart = $0080

;; Where it ends.
;; Also: BUFFER_END (PCJR83)
KeyBufferEnd = $0082

; The PCjr's own.

;; The bit of the last interrupt that nothing expected, or $FF when no hardware made it.
;; Also: INTR_FLAG (PCJR83)
LastInterrupt = $0084

;; The scan code of the key that repeats.
;; Also: CUR_CHAR (PCJR83)
RepeatingKey = $0085

;; Bits 0 to 3 are the times that the held key has to come before it repeats. Bits 4 to 7 are how far Ctrl, Alt and
;; the arrow keys have moved the picture.
;; Also: VAR_DELAY (PCJR83)
RepeatDelay = $0086

;; What the last key that was pressed with Fn does: <FN_ECHO> and those after it, or a key's code.
;; Also: CUR_FUNC (PCJR83)
FnFunction = $0087

;; How the Fn key stands, and how the keys repeat: <FN_FLAG> and those after it.
;; Also: KB_FLAG_2 (PCJR83)
FnState = $0088

;; The value of the 6845's register 2: where the picture is in the line.
;; Also: HORZ_POS (PCJR83)
PictureColumn = $0089

;; What was last written to <PageRegister>.
;; Also: PAGDAT (PCJR83)
PageRegisterValue = $008A

; The bits of the keyboard's bytes.

;; In <ShiftState>: Ins has turned inserting on.
INSERT_ON = $80

;; In <ShiftState>: Caps Lock is on.
;; Also: CAPS_STATE (PCJR83)
CAPS_LOCK_ON = $40

;; In <ShiftState>: Num Lock is on.
;; Also: NUM_STATE (PCJR83)
NUM_LOCK_ON = $20

;; In <ShiftState>: Scroll Lock is on.
SCROLL_LOCK_ON = $10

;; In <ShiftState>: Alt is down.
;; Also: ALT_SHIFT (PCJR83)
ALT_DOWN = $08

;; In <ShiftState>: Ctrl is down.
;; Also: CTL_SHIFT (PCJR83)
CTRL_DOWN = $04

;; In <ShiftState>: the left Shift is down.
;; Also: LEFT_SHIFT (PCJR83)
LEFT_SHIFT_DOWN = $02

;; In <ShiftState>: the right Shift is down.
;; Also: RIGHT_SHIFT (PCJR83)
RIGHT_SHIFT_DOWN = $01

;; In <ShiftKeysDown>: Ins is down.
;; Also: INS_SHIFT (PCJR83)
INSERT_DOWN = $80

;; In <ShiftKeysDown>: Caps Lock is down.
;; Also: CAPS_SHIFT (PCJR83)
CAPS_LOCK_DOWN = $40

;; In <ShiftKeysDown>: Num Lock is down.
;; Also: NUM_SHIFT (PCJR83)
NUM_LOCK_DOWN = $20

;; In <ShiftKeysDown>: Scroll Lock is down.
;; Also: SCROLL_SHIFT (PCJR83)
SCROLL_LOCK_DOWN = $10

;; In <ShiftKeysDown>: Fn and Pause have stopped the machine until another key.
;; Also: HOLD_STATE (PCJR83)
PAUSED = $08

;; In <ShiftKeysDown>: each key clicks.
CLICK_ON = $04

;; In <ShiftKeysDown>: Ctrl, Alt and Caps Lock, which turn the click on and off, are still down.
;; Also: CLICK_SEQUENCE (PCJR83)
CLICK_KEYS_DOWN = $02

;; In <FnState>: Fn is on.
FN_FLAG = $80

;; In <FnState>: Fn has been let go.
FN_BREAK = $40

;; In <FnState>: Fn has gone down, and no key with it has gone up yet.
FN_PENDING = $20

;; In <FnState>: Fn stays on.
FN_LOCK = $10

;; In <FnState>: keys don't repeat.
;; Also: TYPE_OFF (PCJR83)
REPEAT_OFF = $08

;; In <FnState>: keys repeat at half the rate.
HALF_RATE = $04

;; In <FnState>: keys wait longer before they repeat.
;; Also: INIT_DELAY (PCJR83)
LONG_DELAY = $02

;; In <FnState>: with <HALF_RATE>, this repeat goes through. It changes with each.
;; Also: PUTCHAR (PCJR83)
REPEAT_NOW = $01

;; How many more times a held key comes before it repeats, with <LONG_DELAY>.
;; Also: DELAY_RATE (PCJR83)
REPEAT_DELAY = $0F

;; In <FnFunction>: Fn and Echo, which prints each line too.
;; Also: ECHO (PCJR83)
FN_ECHO = $01

;; In <FnFunction>: Fn and Break.
;; Also: BREAK (PCJR83)
FN_BREAK_KEY = $02

;; In <FnFunction>: Fn and Pause.
;; Also: PAUSE (PCJR83)
FN_PAUSE = $03

;; In <FnFunction>: Fn and Print Screen.
;; Also: PRT_SCREEN (PCJR83)
FN_PRINT_SCREEN = $04

;; A picture that is farther than this to one side can't be moved on to that side.
;; Also: RANGE (PCJR83)
PICTURE_RANGE = 4

; Scan codes: those of the PC's keys that the keyboard's 62 keys send too.

;; The Q.
Q_KEY = $10

;; The E.
E_KEY = $12

;; The P.
P_KEY = $19

;; The S.
S_KEY = $1F

;; The B.
B_KEY = $30

;; The N.
N_KEY = $31

;; The minus.
;; Also: MINUS (PCJR83)
MINUS_KEY = $0C

;; The equals sign.
;; Also: EQUALS (PCJR83)
EQUALS_KEY = $0D

;; The 0 in the row of digits.
;; Also: NUM_0 (PCJR83)
ZERO_KEY = $0B

;; Ctrl.
;; Also: CTL_KEY (PCJR83)
CTRL_KEY = $1D

;; The left Shift.
;; Also: LEFT_KEY (PCJR83)
LEFT_SHIFT_KEY = $2A

;; The right Shift.
;; Also: RIGHT_KEY (PCJR83)
RIGHT_SHIFT_KEY = $36

;; Alt.
ALT_KEY = $38

;; Caps Lock.
;; Also: CAPS_KEY (PCJR83)
CAPS_LOCK_KEY = $3A

;; The up arrow.
UP_ARROW = $48

;; The left arrow.
LEFT_ARROW = $4B

;; The right arrow.
RIGHT_ARROW = $4D

;; The down arrow.
DOWN_ARROW = $50

;; Ins.
;; Also: INS_KEY (PCJR83)
INSERT_KEY = $52

;; Del.
;; Also: DEL_KEY (PCJR83)
DELETE_KEY = $53

;; Fn, which the PC hasn't got.
FN_KEY = $54

;; What the keyboard sends when three keys look like a fourth.
;; Also: PHK (PCJR83)
PHANTOM_KEY = $55

;; The first scan code of another device than the keyboard.
;; Also: EXT_SCAN (PCJR83)
OTHER_DEVICE_KEYS = $56

; Scan codes that the 62 keys only make with Fn.

;; Num Lock.
;; Also: NUM_KEY (PCJR83), NUM_LOCK (PCJR83)
NUM_LOCK_KEY = $45

;; Scroll Lock.
;; Also: SCROLL_KEY (PCJR83), SCROLL_LOCK (PCJR83)
SCROLL_LOCK_KEY = $46

;; Home.
;; Also: HOME (PCJR83)
HOME_KEY = $47

;; Page Up.
;; Also: PAGE_UP (PCJR83)
PAGE_UP_KEY = $49

;; The keypad's minus.
;; Also: KEYPAD_MINUS (PCJR83)
KEYPAD_MINUS_KEY = $4A

;; The keypad's plus.
;; Also: KEYPAD_PLUS (PCJR83)
KEYPAD_PLUS_KEY = $4E

;; End.
END_KEY = $4F

;; Page Down.
;; Also: PAGE_DOWN (PCJR83)
PAGE_DOWN_KEY = $51

;; In a scan code: the key went up.
;; Also: BREAK_BIT (PCJR83)
KEY_UP = $80

; The diskette drives.

;; In <MotorsOn>: the operation writes.
WRITING = $80

;; The ticks that a motor goes on for, two seconds.
;; Also: MOTOR_WAIT (PCJR83)
MOTOR_TICKS = 37

;; The count of timer 0 from which its tick is not too near.
;; Also: THRESHOLD (PCJR83)
SAFE_COUNT = 300

; What <RestartFlag> has.

;; Start again without testing the memory.
WARM_START = $1234

;; Start again without testing the memory, and go to the ROM's tests.
START_TESTS = $4321

; What ended a diskette operation, in <DisketteStatus>.

;; The adapter or the drive didn't answer.
;; Also: TIME_OUT (PCJR83)
ERROR_TIME_OUT = $80

;; The head didn't get to its track.
;; Also: BAD_SEEK (PCJR83)
ERROR_SEEK = $40

;; The controller failed.
;; Also: BAD_NEC (PCJR83)
ERROR_CONTROLLER = $20

;; The data doesn't match its check.
;; Also: BAD_CRC (PCJR83)
ERROR_CRC = $10

;; The processor was too late for a byte.
;; Also: BAD_DMA (PCJR83)
ERROR_DMA = $08

;; The sector isn't on the track.
;; Also: RECORD_NOT_FND (PCJR83)
ERROR_NO_SECTOR = $04

;; The diskette is protected against writing.
;; Also: WRITE_PROTECT (PCJR83)
ERROR_WRITE_PROTECT = $03

;; There is no address mark.
;; Also: BAD_ADDR_MARK (PCJR83)
ERROR_NO_MARK = $02

;; There is no such function.
;; Also: BAD_CMD (PCJR83)
ERROR_COMMAND = $01

; Other places in the lowest memory.

;; The segment of the interrupts' vectors, four bytes each: an offset, then a segment.
;; Also: ABS0 (PCJR83)
INTERRUPT_VECTORS = $0000

;; The vector of the interrupt that can't be masked, which the keyboard raises.
;; Also: NMI_PTR (PCJR83)
NmiVector = $02*4

;; The vector of the interrupt that prints the screen.
;; Also: INT5_PTR (PCJR83)
PrintScreenVector = $05*4

;; The vector of the timer's interrupt, the first of the interrupt controller's eight.
;; Also: INT_PTR (PCJR83)
TimerVector = $08*4

;; The vector of the keyboard's second interrupt, which takes a PC's scan code.
KeyboardVector = $09*4

;; The vector of the display's services, and the first of those of the BIOS.
;; Also: VIDEO_INT (PCJR83)
DisplayVector = $10*4

;; The vector of BASIC.
;; Also: BASIC_PTR (PCJR83)
BasicVector = $18*4

;; Where interrupt $1B goes, which the BIOS makes for Fn and Break.
BreakVector = $1B*4

;; The vector of the interrupt that a program may take for each tick.
;; Also: INT1C_PTR (PCJR83)
TickVector = $1C*4

;; Where <ModeTables> is.
;; Also: PARM_PTR (PCJR83)
ModeTableVector = $1D*4

;; Where the diskette drives' table is, like <DisketteTable>.
;; Also: DISK_POINTER (PCJR83)
DisketteTableVector = $1E*4

;; Where the shapes of characters 128 to 255 are, for the graphics modes.
;; Also: EXT_PTR (PCJR83)
FontVector = $1F*4

;; Where the shapes of characters 0 to 127 are, for the graphics modes.
;; Also: CSET_PTR (PCJR83)
LowFontVector = $44*4

;; The vector of the interrupt with the keyboard's scan code, which makes it a PC's.
;; Also: KEY62_PTR (PCJR83)
KeyboardMapVector = $48*4

;; Where <OtherDeviceKeys> is.
;; Also: EXST (PCJR83)
OtherKeysVector = $49*4

;; The vectors of the interrupts of the ROM's tests.
TestVectors = $80*4

;; Where a diskette's first sector goes, in segment 0.
;; Also: BOOT_LOCN (PCJR83)
BootSector = $7C00

;; The segment of the stack that the startup uses.
;; Also: STACK (PCJR83)
STARTUP_STACK = $0030

;; The end of the startup's stack.
;; Also: TOS (PCJR83)
STARTUP_STACK_TOP = $0100

;; The segment of <PrintScreenState> and of the tests' variables.
;; Also: XXDATA (PCJR83)
TEST_DATA = $0050

;; In segment <TEST_DATA>: 1 while the screen is being printed, and $FF after an error.
;; Also: STATUS_BYTE (PCJR83)
PrintScreenState = $0000

;; In segment <TEST_DATA>: the number of the next test, which counts down.
;; Also: MFG_TST (PCJR83)
TestNumber = $0005

;; In segment <TEST_DATA>: the address of a ROM's first instruction, an offset and then a segment.
;; Also: IO_ROM_INIT (PCJR83)
RomEntry = $0114

;; In segment <TEST_DATA>: the segment of <RomEntry>.
;; Also: IO_ROM_SEG (PCJR83)
RomEntrySegment = $0116

;; In segment <TEST_DATA>: not 0 after an error in the startup's tests.
;; Also: POST_ERR (PCJR83)
AnyErrors = $0018

;; In segment <TEST_DATA>: the address of <SendError>, for programs from a diskette.
;; Also: MFG_RTN (PCJR83)
FactoryReturn = $0022
