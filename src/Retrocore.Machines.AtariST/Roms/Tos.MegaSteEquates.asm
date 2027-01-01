; retrocore: style=strict
;; TOS 2.05 AND 2.06: CONSTANTS OF ITS OWN
;;
;; The hardware and the constants that only TOS 2.05 and 2.06 know. Hardware.asm and Tos.Equates.asm have the others.

; The Mega STE's hardware, and what its drivers need.

;; Which clock the floppy controller has, and which density the drive is told of, <HIGH_DENSITY> or 0: a word.
FloppyDensity = $FFFF860E

;; <DriveState::DENSITY> and <FloppyDensity>: a disk with 18 sectors per track. 0 is one with 9 or 10.
HIGH_DENSITY = 3

;; The fewest sectors per track with which <FormatFloppy> takes a disk for one of <HIGH_DENSITY>.
HIGH_DENSITY_SECTORS = 13

;; The <GAP_BYTE>s before the first sector of a track with <HIGH_DENSITY>.
HIGH_DENSITY_START_GAP = 120

;; The <GAP_BYTE>s after the last sector of a track with <HIGH_DENSITY>.
HIGH_DENSITY_END_GAP = 2801

;; <TRACK_BUFFER_SECTORS> in a version that knows <HIGH_DENSITY>.
.if TOS_VERSION >= $206
HIGH_DENSITY_BUFFER_SECTORS = $60
.else
HIGH_DENSITY_BUFFER_SECTORS = $30
.endif

;; How long the floppy driver waits for a command's end, in <_hz_200>'s ticks.
MEGA_STE_FDC_TICKS = 300

;; How long it waits when the motor has to start first, in <_hz_200>'s ticks.
MEGA_STE_FDC_TICKS_MOTOR = 2 * MEGA_STE_FDC_TICKS

;; How long <EndFloppy> has the drives stay selected at most, in <_hz_200>'s ticks.
TICKS_TO_DESELECT = 5 * 200

;; Has a command that moves the head not wait until the motor runs at its speed.
FDC_NO_SPIN_UP = $08

;; <SetStepRate>'s code to have the drive's commands not wait for the motor.
RATE_WITHOUT_SPIN_UP = -2

;; <SetStepRate>'s code to have the drive's commands wait for the motor.
RATE_WITH_SPIN_UP = -3

;; <SetStepRate>'s code to ask whether the drive's commands wait for the motor.
RATE_GET_SPIN_UP = -4

;; The end of the memory that the DMA chip's address reaches.
LOW_MEMORY_END = $400000

;; The shift that makes groups of 16 bytes of sectors.
SECTOR_LINES_SHIFT = 5

;; The call can't reach its buffer, and there is no other for it.
ERROR_NO_BUFFER = -12

;; Gives the DMA chip time for a change of its mode, however fast the processor is: each look at the 68901 takes a
;; while.
.macro PauseDma
    tst.b [Mfp].w
    tst.b [Mfp].w
    tst.b [Mfp].w
    tst.b [Mfp].w
.endmacro

; Cookies.

;; The cookie `_FRB`: the address of a 64 KB buffer in memory that the DMA chip reaches, on a machine that has other
;; memory too.
COOKIE_LOW_BUFFER = $5F465242

;; The cookie `_FDC`: what the floppy drives can do.
COOKIE_FLOPPIES = $5F464443

;; <COOKIE_FLOPPIES>: drives for <HIGH_DENSITY>, and Atari's mark, "ATC".
FLOPPIES_1_44_MB = $01415443

;; The cookie `_FPU`: the coprocessor for floating point.
COOKIE_COPROCESSOR = $5F465055

;; <COOKIE_COPROCESSOR>: one that takes the line-F instructions. Bit 16 is for one at <PeripheralCoprocessor>.
COPROCESSOR_ON_LINE_F = $00020000

;; The number of cookies that there is room for.
MEGA_STE_COOKIES = 16

;; <COOKIE_MACHINE>, the low word: a Mega STE, which has a system control unit.
MACHINE_MEGA_STE = $10

;; <COOKIE_MACHINE>, the low word: an STE with an IDE port.
MACHINE_IDE = $08

; The system control unit of the Mega STE.

;; Which levels of the board's own interrupts reach the processor, a bit for each: a byte.
SystemLevels = $FFFF8E01

;; A byte that keeps what is written to it. The start only looks whether it is there.
ControlUnitNote = $FFFF8E09

;; Which levels of the interrupts of the bus and the serial chips reach the processor, a bit for each: a byte.
BusLevels = $FFFF8E0D

;; <SystemLevels>: the horizontal and the vertical blanking, levels 2 and 4.
BLANKING_LEVELS = 1 << 2 | 1 << 4

;; <BusLevels>: the MFP's.
MFP_LEVEL = 1 << 6

;; <BusLevels>: the serial controller's.
CONTROLLER_INTERRUPT_BIT = 5

;; The status of a coprocessor on the bus and not on the processor's lines: a word.
PeripheralCoprocessor = $FFFFFA40

; The serial controller, a Z85C30.

;; The control register of the serial controller's port A, whose first byte is the number of the register that the next
;; one is for: a byte.
SerialControlA = $FFFF8C81

;; The data register of the serial controller's port A: a byte.
SerialDataA = $FFFF8C83

;; The control register of the serial controller's port B: a byte.
SerialControlB = $FFFF8C85

;; The serial controller's register 0: the state of the port when it is read, and commands when it is written.
SCC_STATUS = 0

;; The serial controller's register 1, read: what was wrong with the last byte.
SCC_ERRORS = 1

;; The serial controller's register 3: the receiver.
SCC_RECEIVER = 3

;; The serial controller's register 4: the stop bits, the parity and the clock.
SCC_FORMAT = 4

;; The serial controller's register 5: the sender, and the lines `RTS` and `DTR`.
SCC_SENDER = 5

;; The serial controller's register 8: the bytes themselves.
SCC_DATA = 8

;; The serial controller's register 9: the interrupts, and the resets.
SCC_INTERRUPTS = 9

;; The serial controller's register 12: the low byte of the speed's count.
SCC_SPEED_LOW = 12

;; The serial controller's register 13: the high byte of the speed's count.
SCC_SPEED_HIGH = 13

;; <SCC_STATUS>, read: the port can take a byte to send.
SCC_CAN_SEND_BIT = 2

;; <SCC_STATUS>, read: the line CTS lets the port send.
SCC_CTS_BIT = 5

;; <SCC_STATUS>, written: ends an interrupt of the lines.
SCC_RESET_LINES = $10

;; <SCC_STATUS>, written: ends the sender's interrupt.
SCC_RESET_SENDER = $28

;; <SCC_STATUS>, written: forgets an error of the receiver.
SCC_RESET_ERROR = $30

;; <SCC_STATUS>, written: the interrupt that is in service is done.
SCC_END_INTERRUPT = $38

;; <SCC_RECEIVER>: the receiver is on.
SCC_RECEIVER_ON = $01

;; <SCC_FORMAT>: the clock runs at 16 times the speed.
SCC_CLOCK_16 = $40

;; <SCC_SENDER>: the line RTS, by which the other side can send.
SCC_RTS_BIT = 1

;; <SCC_SENDER>: sends a break.
SCC_BREAK_BIT = 4

;; <SCC_SENDER>: the bits of a byte.
SCC_SENDER_BITS = $60

;; <SCC_SENDER> at the start: the lines `RTS` and `DTR`, eight bits, and the sender on.
SCC_SENDER_START = $EA

;; <SCC_INTERRUPTS>: resets the whole chip.
SCC_RESET = $C0

;; <MfpRegister::SERIAL_CONTROL>: the bits of a byte, 0 for eight to 3 for five.
MFP_BITS = $60

;; <MfpRegister::SERIAL_CONTROL>: the stop bits.
MFP_STOP_BITS = $18

;; <MfpRegister::SERIAL_CONTROL>: whether there is a parity, and which.
MFP_PARITY_BITS = $06

;; <MfpRegister::SENDER>: sends a break.
MFP_BREAK_BIT = 3

;; The last of `Rsconf`'s speeds.
LAST_SPEED = 15

;; The number that `Bconmap` has for the first of the serial devices.
FIRST_SERIAL_DEVICE = 6

;; The sound chip's port A: the serial controller's port A has the connector of the second serial port, and not the
;; network's.
SERIAL_2_LINE_BIT = 7

;; What <WaitForTimerA> gets to wait for about 7 microseconds: the timer's clock divided by 4, and 4 of its ticks.
SHORT_WAIT = 1 << 8 | 4

; The hard disks.

;; The number of the disk on the IDE port. Those before it are on the DMA port.
IDE_DEVICE = 16

;; The last device of the DMA port.
LAST_DMA_DEVICE = 7

;; What <DrawBombs> looks at of <sshiftmd>. TOS 2.05 allows for the TT's resolutions, up to 7.
.if TOS_VERSION >= $206
BOMB_RESOLUTION_BITS = RESOLUTION_BITS
.else
BOMB_RESOLUTION_BITS = $07
.endif

;; The command that writes sectors of a hard disk.
HARD_DISK_WRITE = $0A

;; The bytes of a command for a hard disk on the DMA port.
DISK_COMMAND_BYTES = 6

;; How long <WaitForLastAnswer> waits, in <_hz_200>'s ticks.
DISK_STATUS_PATIENCE = 3 * 200

;; How long <WaitForDiskAnswer> waits, in <_hz_200>'s ticks.
DISK_BYTE_PATIENCE = 200 / 10

;; The sectors couldn't be read.
ERROR_READ_FAULT = -11

;; The sectors couldn't be written.
ERROR_WRITE_FAULT = -10

.if TOS_VERSION >= $206
;; The IDE disk's data: a word.
IdeData = $FFF00000

;; What went wrong on the IDE disk: a byte.
IdeError = $FFF00005

;; How many sectors the IDE disk moves: a byte.
IdeCount = $FFF00009

;; The sector's number in its track, from 1 on: a byte.
IdeSector = $FFF0000D

;; The low byte of the cylinder's number.
IdeCylinderLow = $FFF00011

;; The high byte of the cylinder's number.
IdeCylinderHigh = $FFF00015

;; The disk (bit 4) and the head (bits 0 to 3): a byte.
IdeHead = $FFF00019

;; Written, a command for the IDE disk; read, its status (<IdeStatus>), which ends its interrupt: a byte.
IdeCommand = $FFF0001D

;; Written, what the IDE disk is allowed, 0 for its interrupts; read, its status, which leaves the interrupt: a byte.
IdeControl = $FFF00039
.endif

;; The bits of <IdeCommand>'s status, by their numbers.
.enum IdeStatus
    ;; The command failed.
    ERROR = 0
    ;; The disk has or wants data.
    DATA = 3
.endenum

;; The status of an IDE disk that has nothing to do: it is ready, and its head is in place.
IDE_READY = $50

;; Reads sectors.
IDE_READ = $20

;; Writes sectors.
IDE_WRITE = $30

;; Has the disk say what it is.
IDE_IDENTIFY = $EC

;; How long <WaitForIdeDisk> waits, in <_hz_200>'s ticks.
IDE_PATIENCE = 10 * 200

;; Where the answer to <IDE_IDENTIFY> has the cylinders.
IDE_CYLINDERS = 2

;; Where the answer to <IDE_IDENTIFY> has the heads.
IDE_HEADS = 6

;; Where the answer to <IDE_IDENTIFY> has the sectors of a track.
IDE_TRACK_SECTORS = 12

;; Where the answer to <IDE_IDENTIFY> has the model's number in the name of a Conner disk: 26 letters after the name's
;; start.
IDE_MODEL = $50

; The clock chip.

;; <ClockRegister::MODE>: bank 1.
CLOCK_BANK_BIT = 0

;; <ClockRegister::MODE>: the alarm is on.
CLOCK_ALARM_BIT = 2

;; <ClockRegister::MODE>: the clock runs.
CLOCK_RUNS_BIT = 3

;; <ClockRegister::RESET>: resets the alarm.
CLOCK_RESETS_ALARM = $01

;; <ClockRegister::RESET>: the chip's pulses, of 1 Hz and 16 Hz, stay off.
CLOCK_NO_PULSES = $0C

;; GEMDOS's time without its seconds: the bits of the low byte.
WHOLE_MINUTES = $E0

;; GEMDOS's date and time without the month and the year.
WITHOUT_MONTH = $001FFFFF

;; GEMDOS's date and time without the day.
WITHOUT_DAY = $FFE0FFFF

; The start.

;; `_hz_200` counts from 0 after the power came on. Before this many ticks, 80 seconds or in TOS 2.05 90,
;; <StartFromHardDisk> waits for the disks.
.if TOS_VERSION >= $206
COLD_START_TICKS = 80 * 200
.else
COLD_START_TICKS = 90 * 200
.endif

;; <Switches>' high byte, when the machine has none.
NO_SWITCHES = $7F

;; <Switches>' high byte: 0 when the drives are for <HIGH_DENSITY>.
FLOPPY_SWITCH_BIT = 6

;; The bytes of each of the ROM's two chips.
ROM_CHIP_BYTES = $20000

;; The lines of `AtariLogo`.
LOGO_LINES = 86

;; The words of each of `AtariLogo`'s lines.
LOGO_WORDS = 6

;; <WaitForTimerA>'s wait before the start resets the keyboard, about 5 milliseconds: the timer's clock divided by 50,
;; and 256 of its ticks.
WAIT_BEFORE_RESET = 4 << 8

;; <WaitForTimerA>'s wait after it, about 21 milliseconds: the clock divided by 200, and 256 ticks.
WAIT_AFTER_RESET = 7 << 8

;; How often the start waits for <WAIT_AFTER_RESET>.
WAITS_AFTER_RESET = 15

;; <SyncMode>: 50 pictures a second.
PICTURES_50 = $02

;; The instructions `move.w d0,d0` and `nop`, for <StatusMove>.
MOVE_AND_NOP = $30004E71

;; The instructions `nop` and `rts`, for <StatusMove>.
NOP_AND_RTS = $4E714E75

;; `Cconws`: shows a text.
GEMDOS_CCONWS = 9

; The memory test.

;; The memory that a step of `TestMemory` tests.
TEST_BLOCK = $20000

;; Where a TT has the memory that is its own.
TT_MEMORY = $01000000

;; Where the processor goes when a coprocessor gives a wrong answer, as one that isn't there does.
CoprocessorVector = 13 * 4

;; Where the processor goes at an interrupt that nothing can hold off.
Level7Vector = 31 * 4

;; The first of the serial controller's vectors.
ControllerVector = $180

;; The bit of the MFP's registers of group A for timer A.
TIMER_A_BIT = 5

;; What is left of the interrupt level's bits so that the vertical blanking, of level 4, can interrupt: a mask for `sr`.
.if TOS_VERSION >= $206
BLANK_ALLOWED = $FBFF
.else
BLANK_ALLOWED = $F8FF
.endif

;; The BIOS call `Kbshift`.
BIOS_SHIFT_KEYS = 11

;; How long <DrawBombs> leaves the bombs on the screen, in pictures.
BOMB_PICTURES = 30

;; Where the bombs are on the TT's own screens, as a distance from their start: the middle.
TT_BOMB_PLACE = 480 * 160

;; How many steps of timer C's count <SendKeyboardByte> waits for, each 26 microseconds: a tick's worth.
KEYBOARD_PAUSE_STEPS = 192

;; The count under which <SendKeyboardByte> begins to wait for timer C's next round, in TOS 2.05.
KEYBOARD_PAUSE_START = 190

;; `Rsconf`'s number for 9600 bits a second.
SPEED_9600 = 1

;; <MfpRegister::TIMERS_C_D>: timer C's bits.
TIMER_C_BITS = $70

;; <TypedNumber> while no digit was typed.
NO_NUMBER = $FFFF

;; The first of the keypad's keys that are digits: 7. After it come 8 and 9, 4 to 6, 1 to 3, and <KEYPAD_0>.
KEYPAD_7 = $67

;; The keypad's 0, the last of its digits.
KEYPAD_0 = $70

; The disks.

;; The first sectors of a disk whose sums <CheckDisk> compares.
SUMMED_SECTORS = 6

;; The bytes of <BootSector::VOLUME_SERIAL>.
VOLUME_SERIAL_BYTES = 4

;; <Bpb::FLAGS>: the disk has only one file allocation table.
BPB_ONE_TABLE = 1 << 1

;; The number of formats in <BootSectorPrototypes>.
PROTOTYPES = 6

;; The polynomial of `ChecksumTable`, that of CRC-CCITT: x^16 + x^12 + x^5 + 1.
CHECKSUM_POLYNOMIAL = $1021

;; `DMAr` in D3: what a hard disk's first program finds there.
DISK_CODE = $444D4172

; GEMDOS's memory.

;; `Mxalloc`: only memory that is not the fast one.
MEMORY_OTHER = 0

;; `Mxalloc`: only fast memory.
MEMORY_FAST = 1

;; `Mxalloc`: any memory, but if possible not the fast one.
MEMORY_OTHER_FIRST = 2

;; `Mxalloc`: any memory, but if possible the fast one.
MEMORY_FAST_FIRST = 3

;; <ProgramHeader::FLAGS>: the program may be loaded in the fast memory.
LOADS_IN_FAST_BIT = 1

;; <ProgramHeader::FLAGS>: `Malloc` may give the program fast memory.
ALLOCATES_FAST_BIT = 2

;; `Pexec`: makes a base page as <PEXEC_BASE_PAGE> does, for a program with the flags that are given for its name.
PEXEC_BASE_PAGE_FLAGS = 7

;; What <Execute> wants to be free beside a program's parts and its base page: 2 Kbytes, for its stack.
SMALLEST_STACK = $800

;; GEMDOS's call `Sversion`.
GEMDOS_SVERSION = $30

;; The version of GEMDOS, 0.24, from which on `Pexec` has <PEXEC_BASE_PAGE_FLAGS>.
FLAGS_VERSION = $18

;; The program flags that the AES asks for, all that there are, and also the number of <PEXEC_BASE_PAGE_FLAGS>.
GEM_PROGRAM_FLAGS = 7

;; What the 68030's cache register gets when the settings in the Desktop's file want the caches: both on, cleared, and
;; filled in bursts.
CACHES_ON = $3919

;; The BIOS's call `Kbshift`.
KBSHIFT_CALL = 11

;; `Getrez`: the resolution of a TT's large monitor.
TT_HIGH_RESOLUTION = 6

;; The number of the text of the alert that <BadCallAlert> has in the other versions.
BAD_CALL_ALERT = 26

; The Desktop's calls of GEMDOS, and other things that it needs.

;; `Tgetdate`: tells the date.
GEMDOS_TGETDATE = $2A

;; `Tgettime`: tells the time.
GEMDOS_TGETTIME = $2C

;; What the register has after <CACHES_ON>: the bits that empty the caches read as 0.
CACHES_ARE_ON = $3111

;; How many bytes the Desktop asks for to keep the paths of its icons and programs.
KEPT_PATHS_ROOM = $1000

;; How many <InstalledProgram> records the Desktop adds at a time.
PROGRAMS_MORE = $30

;; How many function keys can start a program: ten, also with Shift.
FUNCTION_KEYS = 20

;; The length from which on the path of a program to start by itself is too long.
AUTO_PATH_ROOM = 124

;; The flags of a dialog's button that is one of a group.
GROUP_BUTTON = ObjectFlag::SELECTABLE | ObjectFlag::ONE_OF_GROUP

;; How many menu items can have a key.
MENU_KEYS = 30

;; How many windows the Desktop can have.
DESKTOP_WINDOWS = 8

;; The key Help with nothing else, as the AES gives it: its number in the high byte.
HELP_KEY = $6200

;; The parts of a <DesktopWindow> that the AES gives it: all but one, the menu bar.
EVERY_WINDOW_PART = $0FFF

;; How many letters a file's name takes in a path, with its period and the backslash.
PATH_LEVEL_BYTES = 13

;; How many boxes wide and high a window of the Desktop is at least.
SMALLEST_WINDOW_BOXES = 7

;; How many colors and patterns the settings have: for 2, 4 and more colors.
BACKGROUNDS = 3

;; The last <NextResolution> whose screen the menu can print: the TT's own ones are after it.
RESOLUTIONS_TO_PRINT = 3

;; `Fsfirst`: files that aren't hidden or the system's, also read-only ones, and folders.
READABLE_FILES = $31

;; How many letters of drives the Desktop has room for.
DRIVE_LETTERS = 32

;; How many resolutions the preferences dialog has buttons for, from low resolution on.
RESOLUTIONS_TO_CHOOSE = 6

;; How far below the first folder a search and copying go.
MOST_FOLDERS_DEEP = 12

;; What <PrepareWindows> sets <FolderLevels> to. <SetFolderLevels> doubles it before the first paths get their memory,
;; so they have room for 8 levels of folders.
FIRST_FOLDER_LEVELS = 4

;; How many bytes there is room for in the path and in the command line that a program is started with.
START_TEXT_ROOM = 128

;; How many letters of a path copying counts for a folder's or file's name.
COPY_NAME_LETTERS = 12

;; How many bytes copying gets for a path at first.
COPY_PATH_ROOM = 500
