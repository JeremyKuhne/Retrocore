; retrocore: style=strict

;; The data areas of an IBM PC AT's BIOS, in the lowest memory.
;;
;; A program reaches the BIOS's variables in segment <BIOS_DATA>, and the names here are their offsets in it.

;; The segment of the BIOS's variables.
;; Also: DATA (PCAT86)
BIOS_DATA = $0040

; The adapters, as offsets in the segment of the BIOS's variables. The startup fills these in.

;; The first port of each of up to four serial adapters, a word each, or 0.
;; Also: RS232_BASE (PCAT86)
SerialPorts = $0000

;; The first port of each of up to four printers, a word each, or 0.
;; Also: PRINTER_BASE (PCAT86)
PrinterPorts = $0008

;; What the machine has, as interrupt $11 answers: bit 0, diskette drives; 1, an 80287; 4 and 5, the display; 6 and 7,
;; the number of diskette drives, less 1; 9 to 11, serial adapters; 14 and 15, printers.
;; Also: EQUIP_FLAG (PCAT86)
Equipment = $0010

;; The switches and jumpers that the keyboard's controller read when the machine started: <KEYBOARD_UNLOCKED> and those
;; after it.
;; Also: MFG_TST (PCAT86)
BoardJumpers = $0012

;; The kilobytes of memory from address 0, up to 640.
;; Also: MEMORY_SIZE (PCAT86)
MemorySize = $0013

;; What the tests found wrong, for the factory: the byte at the next address has a bit for each kind of fault, from
;; <FAULT_MEMORY>.
;; Also: MFG_ERR_FLAG (PCAT86)
FactoryErrors = $0015

; The keyboard.

;; The shift keys that are down and the locks that are on: <INSERT_ON> and those after it.
;; Also: KB_FLAG (PCAT86)
ShiftState = $0017

;; The lock keys that are down now, <SYSTEM_KEY_DOWN> and <PAUSED>.
;; Also: KB_FLAG_1 (PCAT86)
ShiftKeysDown = $0018

;; The character code typed so far with the Alt key and the keypad's digits.
;; Also: ALT_INPUT (PCAT86)
KeypadCode = $0019

;; Where the next key's code is taken from <KeyBuffer>. The buffer is empty when this is <KeyBufferTail>.
;; Also: BUFFER_HEAD (PCAT86)
KeyBufferHead = $001A

;; Where the next key's code goes into <KeyBuffer>.
;; Also: BUFFER_TAIL (PCAT86)
KeyBufferTail = $001C

;; The keys typed ahead, up to 15: a word each, the character and then the scan code.
;; Also: KB_BUFFER (PCAT86)
KeyBuffer = $001E

; The diskette drives.

;; Bits 0 and 1 are 1 for a drive whose head has been to track 0 since the last reset. Bit 7 is <DISKETTE_INTERRUPT>.
;; Also: SEEK_STATUS (PCAT86)
DrivesAtHome = $003E

;; Bits 0 and 1 are 1 for a drive whose motor is on. Bits 4 and 5 are the drive that is chosen. Bit 7 is <WRITING>.
;; Also: MOTOR_STATUS (PCAT86)
MotorsOn = $003F

;; The timer's ticks until the motors go off.
;; Also: MOTOR_COUNT (PCAT86)
MotorCount = $0040

;; How the last operation ended: 0, or one of the codes from <ERROR_TIME_OUT>.
;; Also: DSKETTE_STATUS (PCAT86), DISKETTE_STATUS (PCAT86)
DisketteStatus = $0041

;; Up to seven bytes of status from the diskette controller. In the 1984 version the fixed disk's services keep their
;; commands here too.
;; Also: NEC_STATUS (PCAT86), HD_ERROR (PCAT84)
ControllerStatus = $0042

; The display.

;; The mode, 0 to 7.
;; Also: CRT_MODE (PCAT86)
DisplayMode = $0049

;; The characters in a line, a word.
;; Also: CRT_COLS (PCAT86)
Columns = $004A

;; The bytes of display memory that a page takes.
;; Also: CRT_LEN (PCAT86)
PageLength = $004C

;; The offset of the shown page in display memory.
;; Also: CRT_START (PCAT86)
PageStart = $004E

;; The cursor's place in each of eight pages, a word each: the column, then the row.
;; Also: CURSOR_POSN (PCAT86)
CursorPositions = $0050

;; The cursor's last and first scan lines, in that order.
;; Also: CURSOR_MODE (PCAT86)
CursorShape = $0060

;; The page that shows.
;; Also: ACTIVE_PAGE (PCAT86)
DisplayPage = $0062

;; The port of the display adapter's 6845: $3D4, or $3B4 for the monochrome one.
;; Also: ADDR_6845 (PCAT86)
CrtcPort = $0063

;; What was last written to the adapter's mode register.
;; Also: CRT_MODE_SET (PCAT86)
ModeRegister = $0065

;; What was last written to the color adapter's color register.
;; Also: CRT_PALETTE (PCAT86)
ColorRegister = $0066

; The startup, and what it leaves for others.

;; An address, offset and then segment, that the startup calls or goes to: a ROM's first instruction, or where to go on
;; after a shutdown. <MoveBlock> keeps its caller's stack here.
;; Also: IO_ROM_INIT (PCAT86)
FarPointer = $0067

;; The segment of <FarPointer>.
;; Also: IO_ROM_SEG (PCAT86)
FarPointerSegment = $0069

;; The interrupt that came and that nothing takes: its bit in the interrupt controller, or $FF when it was no
;; hardware's.
;; Also: INTR_FLAG (PCAT86)
StrayInterrupt = $006B

; The time.

;; The timer's ticks since midnight, or since the machine started: 32 bits, of which this is the low word.
;; Also: TIMER_LOW (PCAT86)
Ticks = $006C

;; The high word of <Ticks>.
;; Also: TIMER_HIGH (PCAT86)
TicksHigh = $006E

;; 1 when 24 hours have gone by since the time was last read.
;; Also: TIMER_OFL (PCAT86)
MidnightPassed = $0070

; The system.

;; Bit 7 is 1 after Ctrl and Break.
;; Also: BIOS_BREAK (PCAT86)
BreakPressed = $0071

;; <WARM_START> when Ctrl, Alt and Del restart the machine.
;; Also: RESET_FLAG (PCAT86)
RestartFlag = $0072

; The fixed disks.

;; How the last operation ended: 0, or one of the codes from <ERROR_TIME_OUT>.
;; Also: DISK_STATUS1 (PCAT86)
DiskStatus = $0074

;; The number of fixed disks.
;; Also: HF_NUM (PCAT86)
DiskCount = $0075

;; The control byte of the last drive's table, with bits 6 and 7, which turn the retries off, kept once they are set.
;; Also: CONTROL_BYTE (PCAT86)
DiskControlByte = $0076

; How long to wait for an answer.

;; How long to wait for each of four printers, a byte each.
;; Also: PRINT_TIM_OUT (PCAT86)
PrinterTimeouts = $0078

;; How long to wait for each of four serial adapters, a byte each.
;; Also: RS232_TIM_OUT (PCAT86)
SerialTimeouts = $007C

;; The offset of the keyboard buffer's start.
;; Also: BUFFER_START (PCAT86)
KeyBufferStart = $0080

;; The offset of the keyboard buffer's end.
;; Also: BUFFER_END (PCAT86)
KeyBufferEnd = $0082

;; The number of the screen's last row, 24.
;; Also: ROWS (PCAT86)
LastRow = $0084

; The disk adapter and the drives.

;; Always 0. An offset for the fixed disk controller's ports in the IBM PC XT's BIOS.
;; Also: PORT_OFF (PCAT86)
DiskPortOffset = $0077

;; The diskette's data rate that was last written to <DisketteRate>, in bits 6 and 7. In the 1985 versions, bit 0 is
;; <COMBINED_ADAPTER>, and bits 2 and 3 are <LAST_RATE_BITS>.
;; Also: LASTRATE (PCAT86)
LastDataRate = $008B

;; The fixed disk controller's last status.
;; Also: HF_STATUS (PCAT86)
DiskState = $008C

;; The fixed disk controller's last error.
;; Also: HF_ERROR (PCAT86)
DiskError = $008D

;; $FF when the fixed disk's interrupt has come.
;; Also: HF_INT_FLAG (PCAT86)
DiskInterrupt = $008E

;; In the 1984 version, bit 0 is <COMBINED_ADAPTER>. In the later ones, what is known of the diskette drives themselves,
;; <DRIVE_80_TRACKS> and the two after it, the second drive's four bits up.
;; Also: HF_CNTRL (PCAT86)
DriveKinds = $008F

;; What is known of each of the two diskette drives and its diskette, a byte each. In the version of 1984 the two bytes
;; that follow are how each drive's operation began.
;; Also: DSK_STATE (PCAT86)
DriveStates = $0090

;; The track that each of the two diskette drives' heads is on, a byte each.
;; Also: DSK_TRK (PCAT86)
DriveTracks = $0094

; More of the keyboard.

;; What the keyboard is, and which marks came before a key: <READING_IDENTITY> and those after it.
;; Also: KB_FLAG_3 (PCAT86)
KeyboardType = $0096

;; The keyboard's lights as they are, in bits 0 to 2, and how the last command to it went: <ACKNOWLEDGED> and those
;; after it.
;; Also: KB_FLAG_2 (PCAT86)
KeyboardLights = $0097

; Waiting by the clock.

;; Where the byte is that a program wants set to $80 when its time is over: its offset.
;; Also: USER_FLAG (PCAT86)
WaitFlagOffset = $0098

;; The segment of that byte.
;; Also: USER_FLAG_SEG (PCAT86)
WaitFlagSegment = $009A

;; The microseconds that are left, 32 bits, of which this is the low word.
;; Also: RTC_LOW (PCAT86)
WaitTime = $009C

;; The high word of <WaitTime>.
;; Also: RTC_HIGH (PCAT86)
WaitTimeHigh = $009E

;; Bit 0 is 1 while a wait goes on, and bit 7 is 1 when one is over.
;; Also: RTC_WAIT_FLAG (PCAT86)
WaitState = $00A0

; The printing of the screen.

.if VERSION = 1

;; The segment of <PrintScreenState>.
;; Also: XXDATA (PCAT84)
PRINT_SCREEN_DATA = $0050

.endif

.if VERSION >= 2

;; 1 while the screen is being printed, and $FF after an error.
;; Also: STATUS_BYTE (PCAT86)
PrintScreenState = $0100

.endif

.if VERSION = 1

;; 1 while the screen is being printed, and $FF after an error, in segment <PRINT_SCREEN_DATA>.
;; Also: STATUS_BYTE (PCAT86)
PrintScreenState = $0000

.endif

; The bits of the variables above.

;; In <BoardJumpers>: the lock lets the keyboard work.
;; Also: KEY_BD_INHIB (PCAT86)
KEYBOARD_UNLOCKED = $80

;; In <BoardJumpers>: the switch says that the first display is the monochrome one.
;; Also: DSP_JMP (PCAT86)
MONOCHROME_SWITCH = $40

;; In <BoardJumpers>: the jumper is out that makes the machine run its tests over and over.
;; Also: MFG_LOOP (PCAT86), MFG_JMP (PCAT84), LOOP_POST (PCAT84)
NO_FACTORY_JUMPER = $20

;; In <BoardJumpers>: the board has 512K of memory, and not 256K.
;; Also: BASE_MEM (PCAT86), BASE_RAM (PCAT84)
BOARD_MEMORY_512K = $10

;; In <BoardJumpers>: a bit for the board's memory that the board leaves without use.
;; Also: BASE_MEM8 (PCAT86)
BOARD_MEMORY_640K = $08

;; In <FactoryErrors>: the memory, error 201 or 202 or 203.
;; Also: MEM_FAIL (PCAT86)
FAULT_MEMORY = $01

;; In <FactoryErrors>: the 80286's protected mode, error 104.
;; Also: PRO_FAIL (PCAT86)
FAULT_PROTECTED_MODE = $02

;; In <FactoryErrors>: the first megabyte shows at another address too, error 109.
;; Also: LMCS_FAIL (PCAT86)
FAULT_LOW_MEMORY = $04

;; In <FactoryErrors>: the keyboard's clock is held, error 304.
;; Also: KYCLK_FAIL (PCAT86)
FAULT_KEYBOARD_CLOCK = $08

;; In <FactoryErrors>: the keyboard or the board's controller of it, error 303.
;; Also: KY_SYS_FAIL (PCAT86)
FAULT_KEYBOARD_OR_SYSTEM = $10

;; In <FactoryErrors>: the keyboard, error 301.
;; Also: KYBD_FAIL (PCAT86)
FAULT_KEYBOARD = $20

;; In <FactoryErrors>: the diskette drives, error 601.
;; Also: DSK_FAIL (PCAT86)
FAULT_DISKETTE = $40

;; In <FactoryErrors>: the keyboard is locked, error 302.
;; Also: KEY_FAIL (PCAT86)
FAULT_KEYBOARD_LOCKED = $80

;; In <ShiftState>: Ins has turned inserting on.
;; Also: INS_STATE (PCAT86)
INSERT_ON = $80

;; In <ShiftState>: Caps Lock is on.
;; Also: CAPS_STATE (PCAT86)
CAPS_LOCK_ON = $40

;; In <ShiftState>: Num Lock is on.
;; Also: NUM_STATE (PCAT86)
NUM_LOCK_ON = $20

;; In <ShiftState>: Scroll Lock is on.
;; Also: SCROLL_STATE (PCAT86)
SCROLL_LOCK_ON = $10

;; In <ShiftState>: Alt is down.
;; Also: ALT_SHIFT (PCAT86)
ALT_DOWN = $08

;; In <ShiftState>: Ctrl is down.
;; Also: CTL_SHIFT (PCAT86)
CTRL_DOWN = $04

;; In <ShiftState>: the left Shift is down.
;; Also: LEFT_SHIFT (PCAT86)
LEFT_SHIFT_DOWN = $02

;; In <ShiftState>: the right Shift is down.
;; Also: RIGHT_SHIFT (PCAT86)
RIGHT_SHIFT_DOWN = $01

;; In <ShiftKeysDown>: Ins is down.
;; Also: INS_SHIFT (PCAT86)
INSERT_DOWN = $80

;; In <ShiftKeysDown>: Caps Lock is down.
;; Also: CAPS_SHIFT (PCAT86)
CAPS_LOCK_DOWN = $40

;; In <ShiftKeysDown>: Num Lock is down.
;; Also: NUM_SHIFT (PCAT86)
NUM_LOCK_DOWN = $20

;; In <ShiftKeysDown>: Scroll Lock is down.
;; Also: SCROLL_SHIFT (PCAT86)
SCROLL_LOCK_DOWN = $10

;; In <ShiftKeysDown>: Ctrl and Num Lock have stopped the machine until another key.
;; Also: HOLD_STATE (PCAT86)
PAUSED = $08

;; In <ShiftKeysDown>: the System Request key is down.
;; Also: SYS_SHIFT (PCAT86)
SYSTEM_KEY_DOWN = $04

;; In <KeyboardLights>: the lights, for Scroll Lock in bit 0, Num Lock in 1 and Caps Lock in 2.
;; Also: KB_LEDS (PCAT86)
LIGHTS = $07

;; In <KeyboardLights>: the keyboard has taken a byte.
;; Also: KB_FA (PCAT86)
ACKNOWLEDGED = $10

;; In <KeyboardLights>: the keyboard wants a byte again.
;; Also: KB_FE (PCAT86)
RESEND_ASKED = $20

;; In <KeyboardLights>: the lights are being changed.
;; Also: KB_PR_LED (PCAT86)
LIGHTS_CHANGING = $40

;; In <KeyboardLights>: the keyboard didn't take a byte.
;; Also: KB_ERR (PCAT86)
SEND_FAILED = $80

;; In <KeyboardType>: the two bytes that say what the keyboard is are to come.
;; Also: RD_ID (PCAT86)
READING_IDENTITY = $80

;; In <KeyboardType>: the first of the two bytes has come.
;; Also: LC_AB (PCAT86)
FIRST_IDENTITY_SEEN = $40

;; In <KeyboardType>: turn Num Lock on when the keyboard is an enhanced one.
;; Also: SET_NUM_LK (PCAT86)
NUM_LOCK_WANTED = $20

;; In <KeyboardType>, in the version of November 15, 1985: the keyboard has 101 or 102 keys. In June's that is bit 0.
;; Also: KBX (PCAT86)
ENHANCED_KEYBOARD = $10

;; In <KeyboardType>: the last code was <MARK_E0>.
;; Also: LC_E0 (PCAT86)
SEEN_E0 = $02

;; In <KeyboardType>, in the version of November 15, 1985: the last code was <MARK_E1>.
;; Also: LC_E1 (PCAT86)
SEEN_E1 = $01

;; In <LastDataRate>, or <DriveKinds> in the 1984 version: one adapter has the diskettes and the fixed disks, and knows
;; the diskettes' data rates.
;; Also: DUAL (PCAT86)
COMBINED_ADAPTER = $01

;; In <DrivesAtHome>: the diskette controller has interrupted.
;; Also: INT_FLAG (PCAT86)
DISKETTE_INTERRUPT = $80

;; In <MotorsOn>: the operation writes, so the motor has to be at speed first.
WRITING = $80

;; In <RestartFlag>: start again without testing the memory.
WARM_START = $1234

; The bits of a drive in <DriveStates>, from 1985.

;; The drive has 80 tracks.
;; Also: TRK_CAPA (PCAT86)
DRIVE_80_TRACKS = $01

;; The drive reads and writes diskettes of more than one kind: it is a 1.2 MB one, or in version 3 a 1.44 MB one.
;; Also: FMT_CAPA (PCAT86)
DRIVE_HIGH_CAPACITY = $02

;; What the drive is has been found out.
;; Also: DRV_DET (PCAT86)
DRIVE_KNOWN = $04

;; What the diskette is has been found out.
;; Also: MED_DET (PCAT86), DETERMINED (PCAT86)
MEDIUM_KNOWN = $10

;; The diskette has 40 tracks and the drive 80, so the head takes two steps a track.
;; Also: DBL_STEP (PCAT86)
DOUBLE_STEP = $20

;; The data rate: 0, <RATE_300K> or <RATE_250K>.
;; Also: RATE_MSK (PCAT86), SEND_MSK (PCAT86)
RATE_BITS = $C0

;; 500,000 bits a second, for 1.2 MB diskettes, and in version 3 for 1.44 MB ones.
;; Also: RATE_500 (PCAT86)
RATE_500K = $00

;; 300,000 bits a second, for 360K diskettes in a 1.2 MB drive, which turns faster.
;; Also: RATE_300 (PCAT86)
RATE_300K = $40

;; 250,000 bits a second, for a 360K drive, and in version 3 for 720K diskettes.
;; Also: RATE_250 (PCAT86)
RATE_250K = $80

;; In <LastDataRate>: the last rate to try, four bits down from bits 6 and 7. When that has failed too, the operation
;; gives up.
;; Also: STRT_MSK (PCAT86)
LAST_RATE_BITS = $0C

; The same byte as programs read it: bits 0 to 2 say the diskette and the drive.

;; A 360K diskette is being tried in a 360K drive.
;; Also: M3D3U (PCAT86)
SHOWN_360K_UNKNOWN = $00

;; A 360K diskette is being tried in a 1.2 MB drive.
;; Also: M3D1U (PCAT86)
SHOWN_360K_IN_1200K_UNKNOWN = $01

;; A 1.2 MB diskette is being tried in a 1.2 MB drive.
;; Also: M1D1U (PCAT86)
SHOWN_1200K_UNKNOWN = $02

;; None of these.
;; Also: MED_UNK (PCAT86)
SHOWN_OTHER = $07

; The same byte in the 1984 version: bits 0 to 2 are a state, from 0 while the diskette isn't known.

.if VERSION = 1

;; The state.
;; Also: STATE_MSK (PCAT84)
STATE_BITS = $07

;; All but the state.
;; Also: REV_STATE (PCAT84)
KEPT_BITS = $F8

;; A 360K diskette in a 360K drive, known.
;; Also: M326D326 (PCAT84)
STATE_360K = $93

;; A 360K diskette in a 1.2 MB drive, known.
;; Also: M326D12 (PCAT84)
STATE_360K_IN_1200K = $74

;; A 1.2 MB diskette in a 1.2 MB drive, known.
;; Also: M12D12 (PCAT84)
STATE_1200K = $15

;; A 1.2 MB drive's state after the startup, which begins with a 360K diskette.
;; Also: POA_DUAL (PCAT84)
STATE_START_1200K = $61

;; What a drive begins with when nothing is known of it, and has after every rate has failed: a 360K diskette in a 360K
;; drive, to be tried.
;; Also: POA_START (PCAT84)
STATE_GUESS_360K = $80

;; The rate of 250,000 bits a second in bits 0 and 1.
;; Also: XRATE (PCAT84)
RATE_250K_LOW = $02

;; The rate when it is in bits 0 and 1.
;; Also: TRAN_MSK (PCAT84)
RATE_LOW_BITS = $03

.endif

; What ended an operation, in <DisketteStatus> or <DiskStatus>.

;; The adapter or the drive didn't answer.
;; Also: TIME_OUT (PCAT86)
ERROR_TIME_OUT = $80

;; The head didn't get to its track.
;; Also: BAD_SEEK (PCAT86)
ERROR_SEEK = $40

;; The controller failed.
;; Also: BAD_NEC (PCAT86)
ERROR_CONTROLLER = $20

;; The fixed disk's data was wrong, and has been put right.
;; Also: DATA_CORRECTED (PCAT86)
ERROR_CORRECTED = $11

;; The data doesn't match its check.
;; Also: BAD_CRC (PCAT86), BAD_ECC (PCAT86)
ERROR_CRC = $10

;; The diskette is of a kind that can't be found out.
;; Also: MED_NOT_FND (PCAT86)
ERROR_MEDIUM = $0C

;; The fixed disk's sector is marked as bad.
;; Also: BAD_SECTOR (PCAT86)
ERROR_BAD_SECTOR = $0A

;; The data would cross a boundary of 64K, which the DMA controller can't.
;; Also: DMA_BOUNDARY (PCAT86)
ERROR_64K = $09

;; The DMA controller was too late.
;; Also: BAD_DMA (PCAT86)
ERROR_DMA = $08

;; Function 8 was asked for the measures of a disk that is neither $80 nor $81.
;; Also: INIT_FAIL (PCAT86)
ERROR_PARAMETERS = $07

;; Another diskette may have been put in.
;; Also: MEDIA_CHANGE (PCAT86)
ERROR_CHANGED = $06

;; The fixed disk's controller didn't reset.
;; Also: BAD_RESET (PCAT86)
ERROR_RESET = $05

;; The sector isn't on the track.
;; Also: RECORD_NOT_FND (PCAT86)
ERROR_NO_SECTOR = $04

;; The diskette is protected against writing.
;; Also: WRITE_PROTECT (PCAT86)
ERROR_WRITE_PROTECT = $03

;; There is no address mark.
;; Also: BAD_ADDR_MARK (PCAT86)
ERROR_NO_MARK = $02

;; There is no such function.
;; Also: BAD_CMD (PCAT86)
ERROR_COMMAND = $01

;; The fixed disk isn't ready.
;; Also: NOT_RDY (PCAT86)
ERROR_NOT_READY = $AA

;; The fixed disk's controller gives no reason.
;; Also: UNDEF_ERR (PCAT86)
ERROR_UNKNOWN = $BB

;; The fixed disk can't write.
;; Also: WRITE_FAULT (PCAT86)
ERROR_WRITE_FAULT = $CC

;; The controller says that there was an error, and that there was none.
;; Also: NO_ERR (PCAT86)
ERROR_NONE_GIVEN = $E0

; Other places in the lowest memory.

;; The segment of the interrupts' vectors, four bytes each: an offset, then a segment.
;; Also: ABS0 (PCAT86)
INTERRUPT_VECTORS = $0000

;; The vector of the interrupt that can't be masked, which the memory's parity check raises.
;; Also: NMI_PTR (PCAT86)
NmiVector = $02*4

;; The vector of the interrupt that prints the screen.
;; Also: INT5_PTR (PCAT86)
PrintScreenVector = $05*4

;; The vector of the timer's interrupt, the first of the interrupt controller's eight.
;; Also: INT_PTR (PCAT86)
TimerVector = $08*4

;; The vector of the display's services, and the first of those of the BIOS.
;; Also: VIDEO_INT (PCAT86)
DisplayVector = $10*4

;; The vector of the services for diskettes and fixed disks.
;; Also: ORG_VECTOR (PCAT86)
DiskVector = $13*4

;; The vector of Cassette BASIC.
;; Also: BASIC_PTR (PCAT86)
BasicVector = $18*4

;; Where <ModeTables> is.
;; Also: PARM_PTR (PCAT86)
ModeTableVector = $1D*4

;; Where the diskette drives' table is, like <DisketteParameters>.
;; Also: DISK_POINTER (PCAT86)
DisketteTableVector = $1E*4

;; Where the shapes of characters 128 to 255 are, for the graphics modes.
;; Also: EXT_PTR (PCAT86)
FontVector = $1F*4

;; The vector of the diskettes' own services, which the fixed disk's services call.
;; Also: DISK_VECTOR (PCAT86)
DisketteVector = $40*4

;; Where the first fixed disk's measures are, in <DiskTypes>.
;; Also: HF_TBL_VEC (PCAT86)
Disk0TableVector = $41*4

;; Where the second fixed disk's measures are.
;; Also: HF1_TBL_VEC (PCAT86)
Disk1TableVector = $46*4

;; The vector of the clock's interrupt, the first of the second interrupt controller's eight.
;; Also: SLAVE_INT_PTR (PCAT86), RTC_INT_VEC (PCAT84)
SecondInterruptsVector = $70*4

;; The vector of the fixed disk's interrupt.
;; Also: HDISK_INT (PCAT86)
DiskInterruptVector = $76*4

.if VERSION = 1

;; The segment of the stack that the startup and the start of the system use.
;; Also: STACK (PCAT86)
STARTUP_STACK = $0030

;; The end of that stack, in segment <STARTUP_STACK>.
;; Also: TOS (PCAT86)
STARTUP_STACK_TOP = $0100

.endif

.if VERSION >= 2

;; The end of the stack that the startup and the start of the system use, in segment 0, over vectors that nothing uses
;; yet.
;; Also: TOS (PCAT86)
STARTUP_STACK_TOP = $0400

.endif

;; The segment of the stack that the tests use.
;; Also: POST_SS (PCAT86)
TEST_STACK = $0000

;; The end of the tests' stack.
;; Also: POST_SP (PCAT86)
TEST_STACK_TOP = $8000

.if VERSION = 1

;; Bits 16 to 23 of the address of the stack that the tests use in protected mode.
;; Also: TEMP_STACK_HI (PCAT84)
PROTECTED_STACK_HIGH = $00

.endif

;; Where the program goes that a factory's machine sends in place of the keyboard, in segment 0.
;; Also: MFG_TEST_RTN (PCAT86)
FactoryProgram = $0500

;; Where the first sector of a diskette or a fixed disk goes, in segment 0.
;; Also: BOOT_LOCN (PCAT86)
BootSector = $7C00
