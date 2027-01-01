; retrocore: style=strict

;; The segment of the BIOS's variables.
;; Also: DATA (PCAT86)
BIOS_DATA = $0040

;; The first port of each of up to four serial adapters, a word each, or 0.
;; Also: RS232_BASE (PCAT86)
SerialPorts = $0000

;; The first port of each of up to four printers, a word each, or 0.
;; Also: PRINTER_BASE (PCAT86)
PrinterPorts = $0008

;; What the machine has, as interrupt $11 answers: bit 0, diskette drives; 1, an 8087; 4 and 5, the display; 6 and 7,
;; the number of diskette drives, less 1; 9 to 11, serial adapters; 12, a game adapter; 14 and 15, printers.
;; Also: EQUIP_FLAG (PCAT86)
Equipment = $0010

;; The kilobytes of memory from address 0, up to 640.
;; Also: MEMORY_SIZE (PCAT86)
MemorySize = $0013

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

;; Bits 0 to 3 are 1 for a drive whose head has been to track 0 since the last reset. Bit 7 is <DISKETTE_INTERRUPT>.
;; Also: SEEK_STATUS (PCAT86)
DrivesAtHome = $003E

;; Bits 0 to 3 are 1 for a drive whose motor is on. Bits 4 and 5 are the drive that is chosen. Bit 7 is <WRITING>.
;; Also: MOTOR_STATUS (PCAT86)
MotorsOn = $003F

;; The timer's ticks until the motors go off.
;; Also: MOTOR_COUNT (PCAT86)
MotorCount = $0040

;; How the last operation ended: 0, or one of the codes from <ERROR_TIME_OUT>.
;; Also: DSKETTE_STATUS (PCAT86), DISKETTE_STATUS (PCAT86)
DisketteStatus = $0041

;; Up to seven bytes of status from the diskette controller. The fixed disk adapter's ROM of
;; 1982 keeps its commands here too.
;; Also: NEC_STATUS (PCAT86), HD_ERROR (PCAT84)
ControllerStatus = $0042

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

;; The timer's ticks since midnight, or since the machine started: 32 bits, of which this is the low word.
;; Also: TIMER_LOW (PCAT86)
Ticks = $006C

;; The high word of <Ticks>.
;; Also: TIMER_HIGH (PCAT86)
TicksHigh = $006E

;; 1 when 24 hours have gone by since the time was last read.
;; Also: TIMER_OFL (PCAT86)
MidnightPassed = $0070

;; Bit 7 is 1 after Ctrl and Break.
;; Also: BIOS_BREAK (PCAT86)
BreakPressed = $0071

;; <WARM_START> when Ctrl, Alt and Del restart the machine.
;; Also: RESET_FLAG (PCAT86)
RestartFlag = $0072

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

;; The diskette's data rate that was last written to <DisketteRate>, in bits 6 and 7. Bits 2 and 3 are
;; <LAST_RATE_BITS>.
;; Also: LASTRATE (PCAT86)
LastDataRate = $008B

;; What is known of the diskette drives themselves, <DRIVE_80_TRACKS> and the two after it, the second drive's four bits
;; up. Before the drives are looked at, bit 0 is <MANY_RATES>.
;; Also: HF_CNTRL (PCAT86)
DriveKinds = $008F

;; What is known of each diskette drive and its diskette, a byte each: two with the AT's adapter, up to four with the
;; PC's.
;; Also: DSK_STATE (PCAT86)
DriveStates = $0090

;; The track that each of the two diskette drives' heads is on, a byte each.
;; Also: DSK_TRK (PCAT86)
DriveTracks = $0094

;; What the keyboard is, and which marks came before a key: <READING_IDENTITY> and those after it.
;; Also: KB_FLAG_3 (PCAT86)
KeyboardType = $0096

;; The AT's: bit 0 is 1 while a wait by its clock goes on, and bit 7 when one is over. Here <SetUpDiskettes> sets bit
;; 0 for a while, as on the AT, and nothing reads it.
;; Also: RTC_WAIT_FLAG (PCAT86)
WaitState = $00A0

;; 1 while the screen is being printed, and $FF after an error.
;; Also: STATUS_BYTE (PCAT86)
PrintScreenState = $0100

;; In <ShiftState>: Ins has turned inserting on.
;; Also: INS_STATE (PCAT86)
INSERT_ON = $80

;; In <ShiftState>: Caps Lock is on.
;; Also: CAPS_STATE (PCAT86)
CAPS_LOCK_ON = $40

;; In <ShiftState>: Num Lock is on.
;; Also: NUM_STATE (PCAT86)
NUM_LOCK_ON = $20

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

;; In <KeyboardType>: the two bytes that say what the keyboard is are to come.
;; Also: RD_ID (PCAT86)
READING_IDENTITY = $80

;; In <KeyboardType>: the keyboard has 101 or 102 keys.
;; Also: KBX (PCAT86)
ENHANCED_KEYBOARD = $10

;; In <KeyboardType>: the last code was <MARK_E0>.
;; Also: LC_E0 (PCAT86)
SEEN_E0 = $02

;; In <KeyboardType>: the last code was <MARK_E1>.
;; Also: LC_E1 (PCAT86)
SEEN_E1 = $01

;; In <DrivesAtHome>: the diskette controller has interrupted.
;; Also: INT_FLAG (PCAT86)
DISKETTE_INTERRUPT = $80

;; In <MotorsOn>: the operation writes, so the motor has to be at speed first.
WRITING = $80

;; In <RestartFlag>: start again without testing the memory.
WARM_START = $1234

;; The drive has 80 tracks.
;; Also: TRK_CAPA (PCAT86)
DRIVE_80_TRACKS = $01

;; The drive reads and writes diskettes of more than one kind: it is a 1.2 MB one.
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

;; 500,000 bits a second, for 1.2 MB diskettes.
;; Also: RATE_500 (PCAT86)
RATE_500K = $00

;; 300,000 bits a second, for 360K diskettes in a 1.2 MB drive, which turns faster.
;; Also: RATE_300 (PCAT86)
RATE_300K = $40

;; 250,000 bits a second, for a 360K drive and for 720K diskettes.
;; Also: RATE_250 (PCAT86)
RATE_250K = $80

;; In <LastDataRate>: the last rate to try, four bits down from bits 6 and 7. When that has failed too, the operation
;; gives up.
;; Also: STRT_MSK (PCAT86)
LAST_RATE_BITS = $0C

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

;; The adapter or the drive didn't answer.
;; Also: TIME_OUT (PCAT86)
ERROR_TIME_OUT = $80

;; The head didn't get to its track.
;; Also: BAD_SEEK (PCAT86)
ERROR_SEEK = $40

;; The controller failed.
;; Also: BAD_NEC (PCAT86)
ERROR_CONTROLLER = $20

;; The data doesn't match its check.
;; Also: BAD_CRC (PCAT86), BAD_ECC (PCAT86)
ERROR_CRC = $10

;; The diskette is of a kind that can't be found out.
;; Also: MED_NOT_FND (PCAT86)
ERROR_MEDIUM = $0C

;; The data would cross a boundary of 64K, which the DMA controller can't.
;; Also: DMA_BOUNDARY (PCAT86)
ERROR_64K = $09

;; The DMA controller was too late.
;; Also: BAD_DMA (PCAT86)
ERROR_DMA = $08

;; Another diskette may have been put in.
;; Also: MEDIA_CHANGE (PCAT86)
ERROR_CHANGED = $06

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

;; The vector of Cassette BASIC.
;; Also: BASIC_PTR (PCAT86)
BasicVector = $18*4

;; Where <ModeTables> is.
;; Also: PARM_PTR (PCAT86)
ModeTableVector = $1D*4

;; Where the diskette drives' table is, like <DisketteTable>.
;; Also: DISK_POINTER (PCAT86)
DisketteTableVector = $1E*4

;; Where the shapes of characters 128 to 255 are, for the graphics modes.
;; Also: EXT_PTR (PCAT86)
FontVector = $1F*4

;; The segment of the stack that the startup uses.
;; Also: STACK (PCTR83)
STARTUP_STACK = $0030

;; The end of the startup's stack.
;; Also: TOS (PCTR83)
STARTUP_STACK_TOP = $0100

;; Where the program goes that a factory's machine sends in place of the keyboard, in segment 0.
;; Also: MFG_TEST_RTN (PCAT86)
FactoryProgram = $0500

;; Where the first sector of a diskette or a fixed disk goes, in segment 0.
;; Also: BOOT_LOCN (PCAT86)
BootSector = $7C00

;; 1 when the factory's plug is there. The startup then leaves out the keyboard's test and the beep, blinks a light, and
;; stops at a fault.
;; Also: MFG_TST (PCTR83)
FactoryTest = $0012

;; The number of the test that failed, or the high byte of the bad memory's segment, for the factory's equipment.
;; Also: MFG_ERR_FLAG (XTTR83)
FactoryError = $0015

;; The address that <StartRom> calls, an offset and then a segment.
;; Also: IO_ROM_INIT (XTTR83)
RomEntry = $0067

;; What <UnexpectedInterrupt> found: a 1 for the hardware's interrupt that came, or $FF when it was no such interrupt.
;; Also: INTR_FLAG (XTTR83)
InterruptSeen = $006B

;; The vector that <TimerInterrupt> calls, for programs to take.
TickVector = $1C*4

;; The days since the machine started, or since they were set: one more at each midnight.
;; Also: DAY_COUNT (XTTR86)
Days = $00CE

;; In <DriveKinds>: the diskette adapter knows the diskettes' data rates.
;; Also: DUAL (PCAT86)
MANY_RATES = $01
