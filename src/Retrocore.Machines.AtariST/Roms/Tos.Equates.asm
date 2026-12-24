; retrocore: style=strict
;; TOS: THE CONSTANTS
;;
;; What TOS's own code and data agree on. The hardware's names are in Hardware.asm, and the system's variables in
;; SystemVariables.asm. Tos.asm describes the system as a whole.

.cpu M68000

; The version.

;; <VERSION_COUNTRY> for the United States.
COUNTRY_US = 0

;; <VERSION_COUNTRY> for Britain, whose television has 50 pictures a second. The date has the day before the month
;; there, and the keyboard some other keys.
COUNTRY_BRITAIN = 3 << 1 | 1

.if TOS_VERSION = $106

;; The ROM's date, as its digits: the month, the day and the year.
VERSION_DATE = $07291989

;; The ROM's date as GEMDOS keeps it: the year since 1980 from bit 9 on, the month from bit 5 on, and the day.
VERSION_DAY = $12FD

;; Twice the number of the country that this edition of the ROM is for, and in bit 0 whether its television has 50
;; pictures a second.
VERSION_COUNTRY = COUNTRY_US

.elseif TOS_VERSION = $162

;; The ROM's date, as its digits: the month, the day and the year.
VERSION_DATE = $01011990

;; The ROM's date as GEMDOS keeps it: the year since 1980 from bit 9 on, the month from bit 5 on, and the day.
VERSION_DAY = $1421

;; Twice the number of the country that this edition of the ROM is for, and in bit 0 whether its television has 50
;; pictures a second. No American edition of TOS 1.62 is known.
VERSION_COUNTRY = COUNTRY_BRITAIN

.elseif TOS_VERSION = $205

;; The ROM's date, as its digits: the month, the day and the year.
VERSION_DATE = $12051990

;; The ROM's date as GEMDOS keeps it: the year since 1980 from bit 9 on, the month from bit 5 on, and the day.
VERSION_DAY = $1585

;; Twice the number of the country that this edition of the ROM is for, and in bit 0 whether its television has 50
;; pictures a second.
VERSION_COUNTRY = COUNTRY_US

.elseif TOS_VERSION = $206

;; The ROM's date, as its digits: the month, the day and the year.
VERSION_DATE = $11141991

;; The ROM's date as GEMDOS keeps it: the year since 1980 from bit 9 on, the month from bit 5 on, and the day.
VERSION_DAY = $176E

;; Twice the number of the country that this edition of the ROM is for, and in bit 0 whether its television has 50
;; pictures a second.
VERSION_COUNTRY = COUNTRY_US

.elseif TOS_VERSION = $100

;; The ROM's date, as its digits: the month, the day and the year.
VERSION_DATE = $11201985

;; The ROM's date as GEMDOS keeps it: the year since 1980 from bit 9 on, the month from bit 5 on, and the day.
VERSION_DAY = $0B74

;; Twice the number of the country that this edition of the ROM is for, and in bit 0 whether its television has 50
;; pictures a second.
VERSION_COUNTRY = COUNTRY_US

.elseif TOS_VERSION = $102

;; The ROM's date, as its digits: the month, the day and the year.
VERSION_DATE = $04221987

;; The ROM's date as GEMDOS keeps it: the year since 1980 from bit 9 on, the month from bit 5 on, and the day.
VERSION_DAY = $0E96

;; Twice the number of the country that this edition of the ROM is for, and in bit 0 whether its television has 50
;; pictures a second.
VERSION_COUNTRY = COUNTRY_US

.else

;; The ROM's date, as its digits: the month, the day and the year.
VERSION_DATE = $04061989

;; The ROM's date as GEMDOS keeps it: the year since 1980 from bit 9 on, the month from bit 5 on, and the day.
VERSION_DAY = $1286

;; Twice the number of the country that this edition of the ROM is for, and in bit 0 whether its television has 50
;; pictures a second.
VERSION_COUNTRY = COUNTRY_US

.endif

; The processor and the memory.

;; 2 to the 32nd. With a 0 in the register, `[Mfp - ADDRESSES,a5]` reaches the end of the memory as a distance below 0.
ADDRESSES = $100000000

;; The address that the 68000 starts at.
ResetVector = 4

;; The vector of the trap 1, for GEMDOS.
GemdosVector = $84

;; The vector of the instructions that start with %1010, which the VDI's lowest part uses.
LineAVector = 10 * 4

;; The vector of the first of the 68000's seven interrupts, those that no device answers.
FirstInterruptVector = $64

;; The status register's value that lets interrupts in from level 4 on: those of the blanking and the MFP, and not the
;; horizontal blanking's.
INTERRUPTS_ON = $2300

;; Where the screen is while the memory's size isn't known.
TemporaryScreen = $010000

;; Where the stack is while the memory's size is being found.
TemporaryStack = $8000

;; Where the pattern that <SizeMemory> writes starts in a bank.
PATTERN_START = 8

;; What <SizeMemory>'s pattern goes up by from each word to the next.
PATTERN_STEP = $FA54

;; How far on the pattern shows again in the smallest bank, of 128 KB.
SMALLEST_REPEAT = $0200

;; How far on <SizeMemory> looks for the pattern in the smallest bank of an STE, of 256 KB. The configuration for 128 KB
;; stands for it, and <FindMemoryEnd> then finds how much there is.
STE_SMALLEST_REPEAT = $040000

;; What <FindMemoryEnd>'s pattern goes up by from each word to the next.
END_PATTERN_STEP = $FB55

;; The words of <FindMemoryEnd>'s pattern.
END_PATTERN_WORDS = 43

;; The first byte that a cold start clears.
FirstCleared = $0400

;; The end of the memory that every start clears.
SYSTEM_MEMORY_END = $010000

;; The first long of the AES's block (<GemBlock>).
GEM_MAGIC = $87654321

;; The vectors of the character devices, from <xconstat> on.
CHARACTER_VECTORS = 32

;; The bytes of <KeyboardReset>.
RESET_COMMAND_BYTES = 2

;; The bit of <Application::INITIALIZE> for a call before the screen is set up.
CARTRIDGE_BEFORE_SCREEN = 2

; The hard disk's port.

;; <DmaMode>: the hard disk's port, and not the floppy controller.
DMA_DISK = $88

;; <DmaMode> with <DMA_DISK>: the line that tells a command's first byte from the others is high.
DMA_NOT_FIRST = $02

;; <DmaMode> as the command's last byte is sent: from now on the hard disk's port asks for the transfers, and not the
;; floppy controller.
DMA_HARD_DISK_GO = $0A

;; How many times `ReadHardDiskSector` tries.
HARD_DISK_TRIES = 2

;; The hard disk's command to read sectors.
HARD_DISK_READ = $08

;; How long `SendHardDiskByte` waits for an answer, in <_hz_200>'s ticks, or at least waits from TOS 1.06 on.
HARD_DISK_BYTE_PATIENCE = $0A

;; How long `ReadHardDiskSector` waits for a command's end, in <_hz_200>'s ticks, or at least waits from TOS 1.06 on.
HARD_DISK_PATIENCE = $190

.if TOS_VERSION >= $106

;; When `ReadHardDiskSector` stops waiting for the answer to a byte, in <_hz_200>'s ticks since the start: ten seconds.
HARD_DISK_START = 10 * 200

;; When `ReadHardDiskSector` stops waiting for a command's end, in <_hz_200>'s ticks since the start: forty seconds.
HARD_DISK_DATA_START = 40 * 200

; The STE's volume and tone chip.

;; <MicrowireMask> for the volume and tone chip: its 2 bits of address and 9 of data go out from bit 11 on, so that a
;; command has a bit 0 that isn't sent.
VOLUME_CHIP_MASK = $0FFE

;; The volume and tone chip's address, above its 9 bits of data: 3 for what to set, and 6 for the value.
VOLUME_CHIP = 2 << 9

;; What the start sends to the volume and tone chip: the mask, which has the 11 bits that are sent, then the commands
;; with bit 0 below them, and the end.
.macro Volumes
    .dbyt VOLUME_CHIP_MASK
    .dbyt (VOLUME_CHIP | 3 << 6 | 40) << 1 | 1 ; the master volume: 0 dB
    .dbyt (VOLUME_CHIP | 5 << 6 | 20) << 1 | 1 ; the left channel: 0 dB
    .dbyt (VOLUME_CHIP | 4 << 6 | 20) << 1 | 1 ; the right channel: 0 dB
    .dbyt (VOLUME_CHIP | 2 << 6 | 6) << 1 | 1 ; the treble: flat
    .dbyt (VOLUME_CHIP | 1 << 6 | 6) << 1 | 1 ; the bass: flat
    .dbyt (VOLUME_CHIP | 1) << 1 | 1 ; the sound chip is mixed in
    .dbyt 0
.endmacro

; The cookie jar's cookies, by their names: longs of four characters.

;; `_CPU`: the processor, 0, 10, 20 or 30 for a 68000 to 68030.
COOKIE_PROCESSOR = $5F435055

;; `_VDO`: the Shifter, with the major number in the high word.
COOKIE_SHIFTER = $5F56444F

;; `_MCH`: the machine, with the major number in the high word.
COOKIE_MACHINE = $5F4D4348

;; `_SND`: the sound, as bits: <SOUND_CHIP> and <SOUND_DMA>.
COOKIE_SOUND = $5F534E44

;; `_SWI`: the switches on the board.
COOKIE_SWITCHES = $5F535749

;; <COOKIE_SHIFTER> and <COOKIE_MACHINE>: an STE's.
STE_COOKIE = $00010000

;; <COOKIE_SOUND>: the ST's sound chip.
SOUND_CHIP = $01

;; <COOKIE_SOUND>: the STE's sound from the memory.
SOUND_DMA = $02

;; The switch that is on, as a 0, when the machine has no sound from the memory.
SOUND_SWITCH_BIT = 7

;; How many cookies fit into <CookieJar>, with the end.
COOKIES = 8

; Newer processors.

;; The cache control register's bit in its second byte that freezes a 68030's data cache.
FREEZE_DATA_BIT = 9

;; The cache control register's bits that empty the data cache and the instruction cache of a 68030.
EMPTY_CACHES = $0808

;; The bits of `move sr,ea` and of `move ccr,ea` that aren't the operand's.
EFFECTIVE_ADDRESS_MASK = $FFC0

;; The instruction `move sr,ea`, with nothing in the operand's bits.
MOVE_FROM_STATUS = $40C0

;; The instruction `move ccr,ea`, with nothing in the operand's bits.
MOVE_FROM_FLAGS = $42C0

;; The number of the exception for a privileged instruction.
PRIVILEGE_ERROR = 8

; The AES.

;; The first object of the title, whose colors the Desktop's background gets: a green area, with borders and texts in
;; black. A long.
GREEN_AREA = $1173

.endif

; The calls and the interrupts.

;; The bit of a call's address in <BiosCalls> that makes it the address of a vector.
THROUGH_VECTOR = $80000000

;; The turns of <BlankInterrupt>'s wait after a monochrome monitor was put in.
MONITOR_WAIT = $7D0

;; The bits of an ST's <Palette> words that are colors.
COLOR_BITS = $0777

;; The bits of an STE's <Palette> words that are colors.
STE_COLOR_BITS = $0FFF

;; The words of the supervisor's stack that <ReportCrash> keeps.
CRASH_WORDS = 16

;; <proc_lives>: what a crash has kept is there.
CRASH_VALID = $12345678

;; The lines of <Bomb>.
BOMB_LINES = 16

;; The MFP's timer B: how it counts.
TimerBControl = $FFFFFA1B

;; The MFP's timer B: its count.
TimerBData = $FFFFFA21

;; A timer's control register: stops the timer, and takes its output low.
TIMER_RESET = $10

;; A timer's control register: it counts the events on its input, which for timer B are the picture's lines.
TIMER_EVENTS = $08

;; What <WaitForLine> has timer B count down from.
LINES_TO_COUNT = 240

;; How often <WaitForLine> must find the same count before the picture's end is certain.
LINE_LOOKS = $268

;; Where <RunResidentPrograms> stops looking.
ResidentsEnd = $0400

;; The first long of a program that a reset is to run.
RESIDENT_VALID = $12123456

;; What the 256 words of a program that a reset is to run add up to.
RESIDENT_CHECKSUM = $5678

;; The bytes of the ROM's header.
HEADER_BYTES = $30

; GEMDOS, whose calls the BIOS uses too.

;; The call `Fsetdta`: sets the address of what `Fsfirst` finds.
GEMDOS_FSETDTA = $1A

;; The call `Super`: goes to supervisor mode or back.
GEMDOS_SUPER = $20

;; The call `Mshrink`: makes a block of memory smaller.
GEMDOS_MSHRINK = $4A

;; The call `Pexec`: loads or starts a program.
GEMDOS_PEXEC = $4B

;; The call `Pterm`: ends the program.
GEMDOS_PTERM = $4C

;; The call `Fsfirst`: finds the first file that matches a pattern.
GEMDOS_FSFIRST = $4E

;; The call `Fsnext`: finds the next.
GEMDOS_FSNEXT = $4F

;; `Pexec`'s mode that runs a base page.
PEXEC_RUN = 4

;; `Pexec`'s mode that only makes a base page.
PEXEC_BASE_PAGE = 5

;; The bytes of a base page.
BASE_PAGE_BYTES = $100

;; `Fsfirst`'s attributes to find files that are read-only, hidden or the system's too.
EVERY_PROGRAM = $07

; The floppy drives.

;; <DriveState::TRACK>: where the drive's head is isn't known.
TRACK_UNKNOWN = -$100

;; The floppy controller's code for 3 ms a step.
STEP_RATE_3_MS = 3

;; The floppy controller's command to read one sector.
FDC_READ_SECTOR = $80

;; The floppy controller's command to write one sector.
FDC_WRITE_SECTOR = $A0

;; The floppy controller's command to write a whole track, with everything between the sectors.
FDC_WRITE_TRACK = $F0

;; The status after a write: the bits that mean an error.
WRITE_ERRORS = $5C

;; The status after <FDC_WRITE_TRACK>: the bits that mean an error.
TRACK_WRITE_ERRORS = $44

;; <RetriesLeft>, for the try after which the head is moved anew.
LAST_RETRY = 1

;; The BIOS's error for a write that failed.
ERROR_WRITE = -10

;; What `Flopfmt` must be given, as <FloppyFrame::MAGIC>.
FORMAT_MAGIC = $87654321

;; What fills a track's gaps.
GAP_BYTE = $4E

;; Has <FDC_WRITE_TRACK> write a mark that no data can have, and start the check bytes anew.
SYNC_MARK = $F5

;; Has <FDC_WRITE_TRACK> write the two check bytes.
CHECK_BYTES = $F7

;; The byte after the marks before a sector's header.
HEADER_MARK = $FE

;; The byte after the marks before a sector's data.
DATA_MARK = $FB

;; A sector header's code for 512 bytes.
SECTOR_SIZE_512 = 2

;; The <GAP_BYTE>s before a track's first sector.
TRACK_START_GAP = 60

;; The zeros before each set of marks.
ZERO_GAP = 12

;; The marks before a header and before data.
MARKS = 3

;; The <GAP_BYTE>s after a header.
HEADER_GAP = 22

;; The <GAP_BYTE>s after a sector's data.
SECTOR_GAP = 40

;; The <GAP_BYTE>s after the last sector.
TRACK_END_GAP = 1401

;; The count for the DMA chip as a track is written, in sectors of 512 bytes: more than a track has.
TRACK_BUFFER_SECTORS = $1F

; Texts.

;; The character that goes to the next line.
LINE_FEED = $0A

;; The code of a new page, for a printer.
FORM_FEED = $0C

;; The character that goes to the line's start.
RETURN = $0D

;; The character that starts a control sequence.
ESCAPE = $1B

; The serial port.

;; The character that asks the other side to go on.
XON = $11

;; The character that asks the other side to wait.
XOFF = $13

;; <SerialPort::FLOW_CONTROL>: with <XON> and <XOFF>.
FLOW_XON = 1

;; <SerialPort::FLOW_CONTROL>: with the lines RTS and CTS.
FLOW_RTS = 2

; The printer (`Setprt`).

;; The bits of <PrinterSettings> that make an entry of <PrinterKinds>.
PRINTER_KIND_BITS = $07

;; <PrintJob::PRINTER>: Atari's matrix printer.
PRINTER_MONOCHROME = 0

;; <PrintJob::PRINTER>: Atari's color printer.
PRINTER_COLOR = 1

;; <PrintJob::PRINTER>: Atari's daisy wheel printer.
PRINTER_DAISY_WHEEL = 2

;; <PrintJob::PRINTER>: an Epson, or one like it.
PRINTER_EPSON = 3

; Disks.

;; The bytes of <Bpb::SERIAL>.
BPB_SERIAL_BYTES = 3

;; `Rwabs`'s direction: from here on, a change of the disk doesn't matter.
ANY_DISK = 2

;; `Rwabs`'s direction: set to write.
WRITES_BIT = 0

;; The bit of an address that makes it odd.
ODD_BIT = 0

;; The bytes of an entry of <BootSectorPrototypes>.
PROTOTYPE_BYTES = 19

;; <GetRandomNumber>'s factor.
RANDOM_FACTOR = 3141592621

;; <LoadBootSector>'s answer: the drive has no disk that can be read.
.if TOS_VERSION < $104
BOOT_NOT_READY = 1
.else
BOOT_NOT_READY = 2
.endif

;; <LoadBootSector>'s answer: the disk can't be read.
BOOT_UNREADABLE = 3

;; <LoadBootSector>'s answer: the disk's first sector isn't a program.
BOOT_NOT_A_PROGRAM = 4

;; <LoadBootSector>'s answer: there is no drive to start from.
.if TOS_VERSION < $104
BOOT_NO_DRIVE = 2
.else
BOOT_NO_DRIVE = 1
.endif

; The clock chip.

;; The clock chip, an RP5C15, whose registers are at the odd addresses from here on (<ClockRegister>).
ClockChip = $FFFFFC20

;; The digits of the clock chip's time.
CLOCK_DIGITS = 13

;; <ClockRegister::MODE>: the clock runs.
CLOCK_RUNS = $08

;; <ClockRegister::MODE>: the registers are those of bank 1.
CLOCK_BANK_1 = $01

;; <ClockRegister::RESET>: starts the second anew.
CLOCK_RESETS_FRACTION = $02

;; The condition codes' carry flag.
CARRY_FLAG = $01

; The ports.

;; <_hz_200>'s ticks in a second.
TICKS_PER_SECOND = 200

;; The milliseconds between two calls of <etv_timer>'s routine.
MS_PER_CALL = 20

;; The byte after a text for <SendText>.
PRINTER_TEXT_END = $FF

;; `Setprt`'s bit for a printer on the serial port. <PrinterOutput> tests it in the wrong byte of <PrinterSettings>.
PRINTER_IS_SERIAL_BIT = 4

;; <MfpInputs>: the printer can't take a byte.
PRINTER_BUSY_BIT = 0

;; The sound chip's register of port B, which leads to the printer.
PORT_B = 15

;; The sound chip's <MIXER>: port B is an output.
PORT_B_IS_OUTPUT = $80

;; <AccessSoundChip>: bit 7 has it write the register, and not only read it. It is negative as `MOVEQ` takes a byte with
;; its sign.
SOUND_WRITES = -$80

;; Port A's line that tells the printer to take a byte.
STROBE = $20

;; Port A's line RTS of the serial port, low when the computer can take bytes.
RTS = $08

;; Port A's line DTR of the serial port, low when the computer is there.
DTR = $10

;; <FLOW_XON>'s bit.
FLOW_XON_BIT = 0

;; <FLOW_RTS>'s bit.
FLOW_RTS_BIT = 1

;; <MfpInputs>, <MfpRegister::EDGES> and the interrupt registers of group B: the serial port's line CTS.
CTS_BIT = 2

;; <MfpRegister::IN_SERVICE_A>: a byte was received.
RECEIVED_SERVICE_BIT = 4

;; <MfpRegister::IN_SERVICE_A>: a byte was received wrong.
RECEIVE_ERROR_SERVICE_BIT = 3

;; <MfpRegister::IN_SERVICE_A>: the sender can take a byte.
SENT_SERVICE_BIT = 2

;; <MfpRegister::IN_SERVICE_A>: the sender ran out of bytes.
SEND_ERROR_SERVICE_BIT = 1

;; The first of the serial port's four interrupts.
SEND_ERROR_INTERRUPT = 9

;; The interrupt of the keyboard's and the MIDI port's lines.
KEYBOARD_INTERRUPT = 6

;; The interrupt of the serial port's line CTS.
CTS_INTERRUPT = 2

;; Timer C's interrupt.
TIMER_C_INTERRUPT = 5

;; Timer C's number for <SetTimer>.
TIMER_C = 2

;; Timer D's number for <SetTimer>.
TIMER_D = 3

;; <MfpRegister::TIMERS_C_D>: timer C counts at a 64th of the MFP's clock.
TIMER_C_BY_64 = $50

;; A timer's control bits: it counts at a fourth of the MFP's clock.
TIMER_BY_4 = $01

;; The turns of the pause before a byte for the keyboard.
KEYBOARD_PAUSE = 951

;; <MfpInputs>: low while the keyboard's or the MIDI port's line has something.
KEYBOARD_BIT = 4

;; A serial chip's status: a byte was lost, as the one before hadn't been read.
LOST_BYTE = $20

;; <SetSerialPort>'s speed that only asks for the speed.
ASK_SPEED = -2

;; The keyboard's command to set its clock.
COMMAND_SET_TIME = $1B

;; The keyboard's command to report its clock.
COMMAND_GET_TIME = $1C

;; <ReportKind>: a report of joystick 0. That of joystick 1 is the next.
ONE_JOYSTICK = 6

;; The bytes of a key in the queue <KeyQueue>.
KEY_BYTES = 4

;; <conterm>: Control-G rings the bell.
BELL_BIT = 2

;; <conterm>: a key clicks.
CONSOLE_CLICKS = $01

;; <conterm>: a key that is held repeats.
CONSOLE_REPEATS = $02

;; <conterm>: <BELL_BIT>.
CONSOLE_BELL = $04

; The keys.

;; What a key's number has when the key goes up.
KEY_UP = $80

;; <KEY_UP>'s bit.
KEY_UP_BIT = 7

;; The number of the key Control.
CONTROL = $1D

;; The number of the left Shift key.
LEFT_SHIFT = $2A

;; The number of the right Shift key.
RIGHT_SHIFT = $36

;; The number of the key Alternate.
ALTERNATE = $38

;; The number of the key Caps Lock.
CAPS_LOCK = $3A

;; The number of the key 1, the first of the row with the digits.
KEY_1 = $02

;; The number of the key with the equals sign, the last of that row that has a character.
KEY_EQUALS = $0D

;; The number that <KEY_1> becomes with Alternate, and so on.
ALTERNATE_1 = $78

;; The number of the key F1.
F1 = $3B

;; The number of the key F10.
F10 = $44

;; The number that <F1> becomes with Shift, and so on.
SHIFTED_F1 = $54

;; The number of the key Clr Home.
HOME = $47

;; The number of the arrow up.
UP_ARROW = $48

;; The number of the arrow to the left.
LEFT_ARROW = $4B

;; The number of the arrow to the right.
RIGHT_ARROW = $4D

;; The number of the arrow down.
DOWN_ARROW = $50

;; The number of the key Insert.
INSERT = $52

;; The number of the key Help.
HELP = $62

;; The number that <LEFT_ARROW> becomes with Control.
CONTROL_LEFT = $73

;; The number that <RIGHT_ARROW> becomes with Control.
CONTROL_RIGHT = $74

;; The number that <HOME> becomes with Control.
CONTROL_HOME = $77

;; <ShiftKeys>: the right Shift key.
RIGHT_SHIFT_BIT = 0

;; <ShiftKeys>: the left Shift key.
LEFT_SHIFT_BIT = 1

;; <ShiftKeys>: Control.
CONTROL_BIT = 2

;; <ShiftKeys>: Alternate.
ALTERNATE_BIT = 3

;; <ShiftKeys>: Caps Lock is on.
CAPS_LOCK_BIT = 4

;; <ShiftKeys>: Alternate and Clr Home, the mouse's right button.
RIGHT_BUTTON_BIT = 5

;; <ShiftKeys>: Alternate and Insert, the mouse's left button.
LEFT_BUTTON_BIT = 6

;; <ShiftKeys>: both Shift keys.
SHIFT_KEYS = $03

;; Control, Alternate and Delete, as <MakeKey> sees them.
RESTART_KEYS = $0C53

;; Those with the right Shift key.
CLEAR_KEYS = $0D53

;; How far an arrow with Alternate moves the mouse, in dots.
MOUSE_STEP = 8

;; The bit in which <INSERT> and <HOME> differ: <INSERT> has it.
INSERT_NOT_HOME_BIT = 4

;; <conterm>: <CONSOLE_CLICKS>.
CLICK_BIT = 0

;; <conterm>: <CONSOLE_REPEATS>.
REPEAT_BIT = 1

;; <conterm>: a key in the queue has <ShiftKeys> in its high byte.
SHIFT_STATE_BIT = 3

; The mouse's settings.

;; <SetMouse>'s mode for reports of movements.
MOUSE_RELATIVE = 1

;; <SetMouse>'s mode for the mouse's place.
MOUSE_ABSOLUTE = 2

;; <SetMouse>'s mode that makes the mouse the arrows' keys.
MOUSE_AS_KEYS = 4

;; The keyboard's command to set what the buttons do.
COMMAND_MOUSE_BUTTONS = $07

;; The keyboard's command to report movements.
COMMAND_RELATIVE_MOUSE = $08

;; The keyboard's command to keep the mouse's place, with the largest one next.
COMMAND_ABSOLUTE_MOUSE = $09

;; The keyboard's command to report the mouse as the arrows' keys.
COMMAND_MOUSE_AS_KEYS = $0A

;; The keyboard's command to set how far the mouse must move for a report.
COMMAND_MOUSE_THRESHOLD = $0B

;; The keyboard's command to set how many steps make a place.
COMMAND_MOUSE_SCALE = $0C

;; The keyboard's command to set the mouse's place.
COMMAND_MOUSE_PLACE = $0E

;; The keyboard's command to count the lines from the top. The one before counts from the bottom.
COMMAND_TOP_IS_0 = $10

;; The keyboard's command to report no mouse.
COMMAND_NO_MOUSE = $12

;; The bits of the sound chip's registers' numbers.
SOUND_REGISTER_BITS = $0F

;; <MfpInServiceB>, <MfpEnableB>: timer C's interrupt.
TIMER_C_BIT = 5

;; The turns of the wait after the keyboard's reset.
KEYBOARD_START_WAIT = $8000

; GEMDOS.

;; What a negative handle needs added to be a device of the BIOS: -1 is the console, -2 the serial port and -3 the
;; printer.
CHARACTER_DEVICES = 3

;; The BIOS's number of the printer.
PRINTER_DEVICE = 0

;; The BIOS's number of the console.
CONSOLE_DEVICE = 2

;; The BIOS call `Bconstat`.
BIOS_INPUT_STATUS = 1

;; The BIOS call `Bconin`.
BIOS_INPUT = 2

;; The BIOS call `Bconout`.
BIOS_OUTPUT = 3

;; The BIOS call `Rwabs`.
BIOS_SECTORS = 4

;; The BIOS call `Setexc`.
BIOS_EXCEPTION = 5

;; The BIOS call `Getbpb`.
BIOS_DISK_PARAMETERS = 7

;; The BIOS call `Bcostat`.
BIOS_OUTPUT_STATUS = 8

;; The BIOS call `Mediach`.
BIOS_MEDIA_CHANGE = 9

;; The BIOS call `Drvmap`.
BIOS_DRIVES = 10

;; `Rwabs`'s number and its argument to write, as a long.
WRITE_SECTORS = $40001

;; `Bconout`'s number and the console's, as a long.
SHOW_ON_CONSOLE = $30002

;; `Setexc`'s number and that of the vector for a program's end, as a long.
ASK_TERMINATE_VECTOR = $50102

;; GEMDOS's `Fwrite` with handle 1, as a long.
SHOW_CHARACTER_CALL = $400001

;; The number of the vector for a program's end.
TERMINATE_VECTOR = $0102

;; The number of the vector <etv_timer>.
TIMER_VECTOR = $0100

;; The XBIOS call `Settime`.
SET_CLOCK_CALL = 22

;; The characters of a device in <TypedKeys>.
TYPED_LONGS = 80

;; Their bytes.
TYPED_BYTES = 320

;; Control-C, which ends the program.
CONTROL_C = 3

;; Control-Q, which lets the output go on.
CONTROL_Q = $11

;; Control-R.
CONTROL_R = $12

;; Control-S, which stops the output.
CONTROL_S = $13

;; Control-U.
CONTROL_U = $15

;; Control-X.
CONTROL_X = $18

;; The cursor goes one to the left.
BACKSPACE = 8

;; To the next column that divides by eight.
TAB = 9

;; The key Delete's character.
DELETE = $7F

;; `Crawio`'s argument to read a character.
RAW_INPUT = $FF

;; What a program returns that Control-C has ended.
INTERRUPTED = -$20

;; <SectorBuffer::DRIVE>: the buffer is empty.
NO_DRIVE = -1

;; <SectorBuffer::KIND>: a sector of the file allocation table.
TABLE_SECTOR = 0

;; <SectorBuffer::KIND>: a sector of a root directory.
ROOT_SECTOR = 1

;; <SectorBuffer::KIND>: a sector of a file or another directory.
FILE_SECTOR = 2

;; `Mediach`'s answer: the disk may have been changed.
MAYBE_OTHER_DISK = 1

;; `Mediach`'s answer: the disk was changed.
OTHER_DISK = 2

;; The lists of buffers at <_bufl>.
BUFFER_LISTS = 2

;; The drives that GEMDOS can have, A to P.
MOST_DRIVES = 16

;; What GEMDOS puts in the table for a file's last cluster. A fault: only this one is taken for the end, and other marks
;; of it for clusters. Only <RemoveEntry> stops at those too, but then doesn't free the last cluster.
LAST_CLUSTER = -1

;; The number of the first cluster for files.
FIRST_FILE_CLUSTER = 2

;; The numbers from here on, in a table with 12 bits for a cluster, are no clusters.
LAST_CLUSTERS_12 = $0FF0

;; The bits of a cluster in such a table.
CLUSTER_BITS_12 = $0FFF

;; The numbers from here on, in a table with 16 bits, are no clusters.
LAST_CLUSTERS_16 = -$10

;; The entries of <Directories>.
DIRECTORY_COUNT = 40

;; The drives.
DRIVE_COUNT = 16

;; The entries of <Handles>.
HANDLE_COUNT = 75

;; The standard handles of a program: input, output, serial port, printer, and two more for the console.
STANDARD_HANDLES = 6

;; The first handle that isn't a standard one.
FIRST_HANDLE = 6

;; No handle is as high as this.
HANDLE_LIMIT = 81

;; An attribute: the file can't be written.
READ_ONLY = $01

;; An attribute: the file isn't shown.
HIDDEN = $02

;; An attribute: the file belongs to a system.
SYSTEM_FILE = $04

;; An attribute: the entry is the disk's name.
VOLUME = $08

;; An attribute: the entry is a directory.
SUBDIRECTORY = $10

;; An attribute: the file has been written.
ARCHIVE = $20

;; <READ_ONLY>'s bit.
READ_ONLY_BIT = 0

;; <VOLUME>'s bit.
VOLUME_BIT = 3

;; <SUBDIRECTORY>'s bit.
SUBDIRECTORY_BIT = 4

;; The attributes that a file can have: neither a directory's nor a volume's.
FILE_ATTRIBUTES = $27

;; Every entry's attributes match.
ANY_ATTRIBUTES = -1

;; Every entry's but a volume's name.
NOT_VOLUMES = -9

;; The first character of an erased entry's name.
ERASED = $E5

;; The characters of a name.
NAME_CHARACTERS = 8

;; Those of its extension.
EXTENSION_CHARACTERS = 3

;; Both, as a directory has them.
PACKED_NAME_BYTES = 11

;; <CloseFile>: the file leaves its directory's list, as for `Fclose`.
CLOSE_FOR_GOOD = 0

;; <CloseFile>: the entry of a directory, whose size is 0 on the disk.
CLOSE_DIRECTORY = 2

;; `Fseek`: from the file's place.
FROM_HERE = 1

;; `Fseek`: from the file's end.
FROM_END = 2

;; A directory's size, as <OpenDirectory> has it: no end but that of its clusters.
DIRECTORY_BYTES = $7FFFFFFF

;; `Pexec`: loads a program and runs it.
PEXEC_LOAD_AND_RUN = 0

;; `Pexec`: loads a program.
PEXEC_LOAD = 3

;; `Pexec`: runs a program that is in memory, which is freed at its end.
PEXEC_RUN_AND_FREE = 6

;; The most bytes of a command line, with the one for its length.
COMMAND_LINE_BYTES = $7D

;; The first word of a program's file.
PROGRAM_MAGIC = $601A

;; The size of the header of a program's file.
PROGRAM_HEADER_BYTES = $1C

.if TOS_VERSION >= $162
;; The size of <DesktopData::UNUSED_SETTING>, by which the later fields of <DesktopData> moved.
NEW_SETTING_BYTES = 2
.else
NEW_SETTING_BYTES = 0
.endif

.if TOS_VERSION >= $162
;; The screen's resolutions as GEM counts them from TOS 1.62 on (<NextResolution>). The three of the TT, whose TOS this
;; code is shared with, are never found on an ST or STE.
.enum GemResolution
    ;; 320 by 200 pixels.
    LOW = 1
    ;; 640 by 200.
    MEDIUM = 2
    ;; 640 by 400.
    HIGH = 3
    ;; 640 pixels wide and any other height: the TT's 640 by 480.
    TT_MEDIUM = 4
    ;; Any other size: the TT's 1280 by 960.
    TT_HIGH = 5
    ;; 320 pixels wide and any other height: the TT's 320 by 480.
    TT_LOW = 6
.endenum
.endif

;; In a program's list of addresses to change: nothing is to be changed here, and the next is <RELOCATION_STEP> further.
NEXT_RELOCATION_FAR = 1

;; How far <NEXT_RELOCATION_FAR> goes.
RELOCATION_STEP = $FE

;; The least memory to run a program in: its base page.
SMALLEST_PROGRAM_MEMORY = $0100

;; <MemoryBlock::OWNER>: the record describes nothing.
FREE_RECORD = 1

;; <RecordGroup::USE>: four records of <MemoryBlock>.
GROUP_OF_BLOCKS = 1

;; <RecordGroup::USE>: one record of 64 bytes.
GROUP_OF_ONE = $FF

;; The records of <MemoryBlock> in a group.
BLOCKS_IN_GROUP = 4

;; The status register: supervisor mode.
SUPERVISOR = $2000

;; The number of GEMDOS's call `Super`.
SUPER_CALL = $20

;; The trap 2's D0 for the VDI.
VDI_CALL = $73

;; The trap 2's D0 to ask for the VDI's address.
VDI_ADDRESS_CALL = -1

;; <GemdosCall::KIND>: the call takes a handle, which may stand for a character device.
USES_HANDLE = $80

;; <USES_HANDLE>'s bit.
USES_HANDLE_BIT = 7

;; <GemdosCall::KIND> of `Fseek`, whose handle comes after a long.
HANDLE_AFTER_LONG = $81

;; <GemdosCall::KIND> without <USES_HANDLE>.
KIND_BITS = $7F

;; The highest number of a GEMDOS call.
LAST_CALL = $57

;; The number of `Crawio`.
CALL_RAW_IO = 6

;; The number of `Cconws`.
CALL_PRINT_LINE = 9

;; The number of `Cconrs`.
CALL_READ_LINE = $0A

;; The number of `Cconos`, the first of the four calls that ask whether a device is ready.
CALL_OUTPUT_STATUS = $10

;; The number of `Cauxos`, the last of them.
CALL_SERIAL_STATUS = $13

;; The number of `Fcreate`.
CALL_CREATE = $3C

;; The number of `Fopen`.
CALL_OPEN = $3D

;; The number of `Fread`.
CALL_READ = $3F

;; The number of `Fwrite`.
CALL_WRITE = $40

.if TOS_VERSION >= $206
;; GEMDOS's version, its low byte first: 0.32.
VERSION = $2000
.elseif TOS_VERSION >= $200
;; GEMDOS's version, its low byte first: 0.25.
VERSION = $1900
.elseif TOS_VERSION >= $162
;; GEMDOS's version, its low byte first: 0.23.
VERSION = $1700
.elseif TOS_VERSION >= $104
;; GEMDOS's version, its low byte first: 0.21.
VERSION = $1500
.else
;; GEMDOS's version, its low byte first: 0.19.
VERSION = $1300
.endif

.if VERSION_COUNTRY = COUNTRY_BRITAIN
;; The pound sign's number.
POUND_SIGN = $9C

;; The number of the line at the top of a character.
MACRON = $FF
.endif

;; Two seconds, which is what <CurrentTime> counts by.
TWO_SECONDS = $07D0

;; <CurrentTime>'s seconds, by two.
SECONDS_BITS = $1F

;; What they never reach.
SECONDS_END = $1E

;; <CurrentTime>'s minute.
MINUTE_BITS = $07E0

;; What it never reaches: 60.
MINUTE_END = $0780

;; A minute.
MINUTE_STEP = $20

;; <CurrentTime>'s hour.
HOUR_BITS = -$0800

;; An hour.
HOUR_STEP = $0800

;; What it never reaches: 24.
HOUR_END = $C000

;; <CurrentDate>'s day.
DAY_BITS = $1F

;; <CurrentDate>'s month.
MONTH_BITS = $01E0

;; The month December.
DECEMBER = $0180

;; <CurrentDate>: these are 0 in a leap year.
LEAP_YEAR_BITS = $0600

;; The last year that `Tsetdate` is meant to take: 2099. A fault: the date's sign makes the later ones negative, so that
;; they pass too.
LAST_YEAR = $77

; GEMDOS's errors.

;; There is no such call.
ERROR_NOT_A_CALL = -$20

;; There is no such file.
ERROR_NO_FILE = -$21

;; There is no such directory.
ERROR_NO_PATH = -$22

;; Too many files are open.
ERROR_NO_HANDLE_LEFT = -$23

;; The file can't be used so.
ERROR_NO_ACCESS = -$24

;; The handle stands for nothing.
ERROR_BAD_HANDLE = -$25

;; There isn't enough memory.
ERROR_NO_MEMORY = -$27

;; No memory was given out at this address.
ERROR_BAD_BLOCK = -$28

;; There is no such drive.
ERROR_NO_DRIVE = -$2E

;; A file can't be renamed to another drive.
ERROR_OTHER_DRIVE = -$30

;; No more file matches.
ERROR_NO_MORE_FILES = -$31

;; There is no such place in the file.
ERROR_BAD_PLACE = -$40

;; GEMDOS's records don't fit together.
ERROR_INTERNAL = -$41

;; The file isn't a program.
ERROR_BAD_PROGRAM = -$42

;; A block can't become larger.
ERROR_CANT_GROW = -$43

;; The name, or the attributes for a new file, can't be used; from TOS 2.05 on, also: the root directory can't be
;; deleted.
ERROR_BAD_NAME = -5

;; The BIOS's error for a disk that was changed.
ERROR_DISK_CHANGED = -$0E

;; <FileMatch::PLACE>: the bits with the drive.
DRIVE_BITS = $0F

;; What is between the names of a path.
BACKSLASH = $5C

;; The registers that a call puts on the stack: D1 to D7 and A0 to A2.
STACKED_REGISTERS = 10

;; The bit that a small letter has and its large one hasn't.
SMALL_LETTER_BIT = 5

;; What <GemdosTrap> puts on the caller's stack: the other stack's address, the status register, the return address and
;; <STACKED_REGISTERS>.
SAVED_BYTES = $32

;; The last call with an entry in <HandleCalls>.
LAST_HANDLE_CALL = $13

;; <CurrentDate>: a month.
MONTH_STEP = $20

;; <CurrentDate>: a year.
YEAR_STEP = $0200

;; <SUPERVISOR>'s bit in the status register's high byte.
SUPERVISOR_BYTE_BIT = 5

;; The bytes of <DirectoryEntry> from <DirectoryEntry::TIME> on: the time, the date, the first cluster and the size.
DETAILS_BYTES = 10

;; Up to TOS 1.04, how many characters <WatchKeys> takes from a device before it goes on. Later it takes all there are.
KEYS_AT_ONCE = 16

;; The character that rings the bell.
BELL = 7

;; The bytes of a device's name with its 0, as `CON:`.
DEVICE_NAME_BYTES = 5

;; One more than the largest word: from here on <DivideLongs> divides bit by bit.
WORD_LIMIT = $10000

;; The bits of a random number, and the largest serial number for a disk.
RANDOM_BITS = $00FFFFFF

;; The bits of a key in <KeyQueue> without the shift keys' state.
KEY_WITHOUT_SHIFT = $00FFFFFF

; The VDI.

;; The most points that a VDI call works on, but in TOS 1.00, which has 128.
MOST_POINTS = $0200

;; The handle of <FirstWorkstation>.
SCREEN_HANDLE = 1

;; 22.5 degrees, in tenths.
ANGLE_22_5 = $E1

;; 45 degrees.
ANGLE_45 = $01C2

;; 67.5 degrees.
ANGLE_67_5 = $02A3

;; 90 degrees.
ANGLE_90 = $0384

;; 180 degrees.
ANGLE_180 = $0708

;; 270 degrees.
ANGLE_270 = $0A8C

;; 360 degrees.
ANGLE_360 = $0E10

;; What <GetSine> answers for 1.
WHOLE = $7FFF

;; The number of a word's last pixel, and the bits of a column that are its place in the word.
LAST_PIXEL = $0F

;; <ScaleStep> for text of twice the size.
DOUBLE_SIZE = $FFFF

;; The words that the contour fill's queue may have.
QUEUE_WORDS = $0780

;; What <FillQueue> has as the line of a free place.
QUEUE_FREE = $FFFF

;; <FillLine>: the bit that says which way the fill goes from this piece, down when it is set.
COMES_FROM_ABOVE = $8000

;; <BlitterControl>: starts the blitter, and is set while it works.
BLITTER_BUSY = $80

;; <BlitterControl> with <BLITTER_BUSY>, and the skew 0 in <BlitterSkew>.
BLITTER_GO = $8000

;; The escape function that moves the text screen down.
ESCAPE_SET_OFFSET = $65

;; The escape function that gives the text screen a font.
ESCAPE_SET_FONT = $66

;; The XBIOS's call `Scrdmp`.
SCREEN_DUMP_CALL = $14

;; <BlitterSkew>: a word more is read at the start of each line.
BLITTER_READ_AHEAD = $80

;; <BlitterControl>: the blitter keeps the bus until it is done.
BLITTER_KEEPS_BUS = $4000

;; The XBIOS's call `Initmous`.
START_MOUSE_CALL = 0

;; The XBIOS's call `Logbase`.
SCREEN_ADDRESS_CALL = 3

;; The XBIOS's call `Getrez`.
GET_RESOLUTION_CALL = 4

;; The XBIOS's call `Setscreen`.
SET_SCREEN_CALL = 5

;; The XBIOS's call `Setpalette`.
SET_PALETTE_CALL = 6

;; The XBIOS's call `Setcolor`.
SET_COLOR_CALL = 7

;; The BIOS call `Tickcal`.
BIOS_TICK_LENGTH = 6

;; The status register's bits for the interrupt level 7, which keep all of the ST's interrupts out.
HIGHEST_LEVEL = $0700

;; The extend flag among the condition codes. Set before `roxr`, it puts a 1 into the highest bit.
EXTEND_FLAG = $10

;; The bit of <PlainTextJob::SHIFT> for pixels that move to the left.
MOVES_LEFT = $8000

;; <WriteMode> for <LogicRules::CLEAR>. The other rules follow, so that text can also be drawn by any of them.
LOGIC_MODES = 4

;; The values of <PatternMask> with which a pattern repeats within 16 lines, as the numbers of bits: 0, 1, 3, 7 and 15.
SHORT_PATTERNS = $808B

;; <BlitterSkew>: the last word of each line of the source isn't read.
BLITTER_SKIPS_LAST = $40

;; The bit of a word's first pixel.
FIRST_PIXEL = $8000

;; <MouseState>: the bit that is set when the mouse has moved.
MOUSE_MOVED = 5

;; <PointerSaveState>: the bit that is set when <PointerSave> holds a piece of the screen.
POINTER_IS_SAVED = 0

;; <PointerSaveState>: the bit that is set when that is a long wide instead of a word.
POINTER_IS_WIDE = 1

;; The bit of <CopyRaster>'s rule that has the pattern mask the source.
PATTERN_RULE = 4

;; Of a color's 1000, what the eight levels of the ST's palette are apart: up to TOS 1.04, and in TOS 2.06 on an ST.
COLOR_STEP = $8F

.if TOS_VERSION >= $106
;; What `Getrez` answers for the TT's 640 by 480 dots in 16 colors, which an ST or STE doesn't have.
TT_MEDIUM_RESOLUTION = 4
.endif

;; The levels that a part of a color has in the STE's palette.
STE_LEVELS = 16

;; The colors of an ST's palette. In TOS 2.06, <DeviceBackgrounds> tells the palettes apart by them.
ST_COLORS = 512

;; The colors of an STE's palette.
STE_COLORS = 4096

; The AES and the Desktop: ends of routines, for <ReturnGem>.

;; <ReturnGem>: D3 was kept.
SAVED_D3 = 1 << 1

;; <ReturnGem>: D4 was kept.
SAVED_D4 = 1 << 2

;; <ReturnGem>: D5 was kept.
SAVED_D5 = 1 << 3

;; <ReturnGem>: D6 was kept.
SAVED_D6 = 1 << 4

;; <ReturnGem>: D7 was kept.
SAVED_D7 = 1 << 5

;; <ReturnGem>: A0 was kept.
SAVED_A0 = 1 << 6

;; <ReturnGem>: A1 was kept.
SAVED_A1 = 1 << 7

;; <ReturnGem>: A2 was kept.
SAVED_A2 = 1 << 8

;; <ReturnGem>: A3 was kept.
SAVED_A3 = 1 << 9

;; <ReturnGem>: A4 was kept.
SAVED_A4 = 1 << 10

;; <ReturnGem>: A5 was kept.
SAVED_A5 = 1 << 11

; The AES and the Desktop.

;; The call `Malloc`: takes memory.
GEMDOS_MALLOC = $48

;; How many words are copied for `GemCallTrap`, up to TOS 1.04. It has 31; the others are the start of <GemCalls>, which
;; the copy doesn't use.
VECTOR_CODE_WORDS = 50

;; The bit of the drive C.
DRIVE_C_BIT = %100

;; The letters `PATH`.
EnvironmentPath = $50415448

;; An equals sign, a 0, and `A:`.
EnvironmentRoot = $3D00413A

;; A backslash and three zeros.
EnvironmentEnd = $5C000000

;; The vector of the trap 2.
GemTrapVector = $88

;; The <ProcessRecord> records of <GemMemory::PROCESSES>.
PROCESS_COUNT = 3

;; The <EventBlock> records of <GemMemory::EVENTS>.
EVENT_COUNT = 15

;; The memory below <CallStack>.
CALL_STACK_BYTES = 1024

;; The bytes of <GemMemory::DESKTOP_TEXT>, and of <DesktopData::SETTINGS>.
SETTINGS_ROOM = 4192

;; <FindResource>: the address of a tree.
TREE_RESOURCE = 0

;; <FindResource>: the address of a <PictureDetails>.
PICTURE_RESOURCE = 4

;; <FindResource>: the address of a text.
TEXT_RESOURCE = 5

;; <FindResource>: the place with the address of a picture without a header.
SHAPE_RESOURCE = 14

;; <ChooseResource>: the AES's own.
GEM_RESOURCE = 0

;; <ChooseResource>: the Desktop's.
DESKTOP_RESOURCE = 1

;; <ChooseResource>: copies the DESKTOP.INF of the ROM.
SETTINGS_RESOURCE = 3

;; The picture of the arrow among the AES's resource.
ARROW_POINTER = 3

;; The picture of the bee among the AES's resource.
BUSY_POINTER = 5

;; The AES's resource: the file selector.
FILE_SELECTOR_TREE = 0

;; The AES's resource: the line at the top with a program's name.
TITLE_TREE = 2

;; The AES's resource: the text for <SelectorTitle>.
SELECTOR_TEXT = 13

;; The XBIOS's call `Getrez`.
GET_RESOLUTION = 4

;; The XBIOS's call `Blitmode`.
BLITTER_CALL = $40

;; The memory for what is under a menu: up to TOS 1.04 at least this much, from TOS 1.06 on just this much.
SMALLEST_SAVE = $3400

;; The normal font, for <DrawLettersAt> and <EditedText::FONT>.
NORMAL_FONT = 3

;; The small font.
SMALL_FONT = 5

;; The VDI's way of drawing that replaces what was there.
REPLACE_MODE = 1

;; The VDI's way of drawing that leaves the background.
TRANSPARENT_MODE = 2

;; The VDI's way of drawing that inverts what was there.
INVERT_MODE = 3

;; <FillKind>: none.
HOLLOW_FILL = 0

;; The VDI's function 23, `vsf_interior`.
VDI_FILL_KIND = $17

;; The VDI's function 24, `vsf_style`.
VDI_FILL_PATTERN = $18

;; The VDI's function 25, `vsf_color`.
VDI_FILL_COLOR = $19

;; The VDI's function 32, `vswr_mode`.
VDI_WRITE_MODE = $20

;; The VDI's function 22, `vst_color`.
VDI_TEXT_COLOR = $16

;; The VDI's function 17, `vsl_color`.
VDI_LINE_COLOR = $11

;; The VDI's function 15, `vsl_type`.
VDI_LINE_STYLE = 15

;; The VDI's function 113, `vsl_udsty`.
VDI_LINE_PATTERN = $71

;; The VDI's function 38, `vqt_attributes`.
VDI_TEXT_FACTS = $26

;; The VDI's function 8, `v_gtext`.
VDI_TEXT = 8

;; The VDI's function 31, `vrq_string` and `vsm_string`.
VDI_KEY = $1F

;; The VDI's function 28, `vrq_locator` and `vsm_locator`.
VDI_MOUSE_PLACE = $1C

;; The VDI's function 33, `vsin_mode`.
VDI_INPUT_MODE = $21

;; The VDI's function 122, `v_show_c`.
VDI_SHOW_POINTER = $7A

;; The VDI's function 123, `v_hide_c`.
VDI_HIDE_POINTER = $7B

;; The VDI's function 124, `vq_mouse`.
VDI_READ_MOUSE = $7C

;; The VDI's function 126, `vex_motv`.
VDI_MOVE_ROUTINE = $7E

;; The VDI's function 127, `vex_curv`.
VDI_POINTER_ROUTINE = $7F

;; The VDI's function 128, `vq_key_s`.
VDI_SHIFT_KEYS = $80

;; <GlobalArray::VERSION> of this AES.
.if TOS_VERSION < $104
AES_VERSION = $0120
.elseif TOS_VERSION = $206
AES_VERSION = $0320
.elseif TOS_VERSION = $205
AES_VERSION = $0310
.else
AES_VERSION = $0140
.endif

;; The AES's function `rsrc_gaddr`.
GET_RESOURCE_CALL = 112

;; What <MatchButtons> takes for the left button alone.
LEFT_CLICK = $01FF01

;; The same for one or two clicks of it.
LEFT_CLICKS = $02FF01

;; The most accessories.
ACCESSORY_LIMIT = 6

.if TOS_VERSION >= $206
;; The memory for an accessory's process.
ACCESSORY_ROOM = $0910

;; The place of the <ProcessInput> in it.
ACCESSORY_INPUT = $0860

;; The place of its five <EventBlock> records.
ACCESSORY_EVENTS = $0884
.else
;; The memory for an accessory's process.
ACCESSORY_ROOM = $08B2

;; The place of the <ProcessInput> in it.
ACCESSORY_INPUT = $0802

;; The place of its five <EventBlock> records.
ACCESSORY_EVENTS = $0826
.endif

;; Where its supervisor stack starts, from its <ProcessContext> on.
ACCESSORY_STACK = $0746

;; A line's pattern with every other pixel.
LINE_DOTS = $5555

;; The end of the stack for the AES's start.
GemStack = At::GemStack

;; The address of <GemMemory>, the AES's own memory.
GemData = At::GemData

;; Where nothing is kept: its address and that of <EventBlock::NEXT> after it only give their distance.
LinkPlaces = At::LinkPlaces

;; The vector of the instructions that start with %1111, which up to TOS 1.04 call the AES's routines.
LineFVector = 11 * 4

;; The XBIOS's call `Vsync`.
WAIT_FOR_FRAME_CALL = $25

;; The XBIOS's call `Setprt`.
PRINTER_KIND_CALL = $21

;; The XBIOS's call `Physbase`.
PHYSICAL_SCREEN_CALL = 2

;; The first bytes of DESKTOP.INF's text, the lines `#a` to `#d`, which the Desktop leaves as they are. The Control
;; Panel keeps its settings there.
OTHERS_BYTES = 128

;; The least distance between two columns of icons on the desktop, on a screen with more than <WIDE_LINES> lines.
GRID_GAP = 8

;; A screen with more lines than this has the <GRID_GAP> between the columns of its icons.
WIDE_LINES = 300

;; The end of a text file: Control and Z.
END_OF_TEXT = $1A

;; The room for DESKTOP.INF's text after which no more items are written.
.if TOS_VERSION < $104
ITEMS_ROOM = $07DD
.else
ITEMS_ROOM = $103D
.endif

;; The colors of the desktop on the monochrome screen, for <SplitColors>: a half pattern in black.
WHITE_DESKTOP = $1143

;; The colors of the desktop on the other screens: all green.
GREEN_DESKTOP = $1173

;; The records of <DesktopData::INSTALLED>.
INSTALLED_COUNT = 32

;; The room for <InstalledItem::NAME>. That for <InstalledItem::DOCUMENT>, behind it, has 6 bytes.
INSTALLED_NAME_BYTES = 121

;; The Desktop's windows.
WINDOW_COUNT = 4

;; The points of <DesktopData::ICON_OUTLINE>.
ICON_OUTLINE_POINTS = 9

;; The places of <DesktopData::DRAGGED>: how many icons can be dragged at a time.
DRAGGED_COUNT = 60

;; How far down the path folders are copied.
FOLDER_DEPTH = 8

;; <HeldKeys>: the bit of the key Control.
CONTROL_KEY = 2

;; `Fsfirst`: files of all kinds and folders.
EVERY_FILE = $37

;; `Fsfirst`: hidden files, those of the system, and folders.
HIDDEN_AND_FOLDERS = $16

;; `Fsfirst`: a folder.
FOLDER_ATTRIBUTE = $10

;; What the BIOS gives for the key Undo.
UNDO_KEY = $610000

;; A search has found nothing more, as the AES's number.
NO_MORE_FILES_ERROR = $12

;; GEMDOS doesn't allow it.
NO_ACCESS_ERROR = -$24

;; How wide a file's line of text is, in characters.
FILE_LINE_LETTERS = 45

;; `Fsfirst`: a file that can't be written.
READ_ONLY_ATTRIBUTE = 1

.if TOS_VERSION >= $200
;; The AES's version that `appl_init` tells programs in TOS 2.05.
GEM_VERSION = $0310

;; The version that <StartDesktopGlobals> gives the Desktop there.
DESKTOP_GEM_VERSION = $0300

;; The most characters of the file selector's pattern.
.if TOS_VERSION >= $206
MOST_PATTERN_LETTERS = 12
.else
MOST_PATTERN_LETTERS = 11
.endif
.else
;; The version that <StartDesktopGlobals> puts into the Desktop's <GlobalArray>, though into the word for the number of
;; programs. `appl_init` tells other programs $0140.
GEM_VERSION = $0120
.endif

;; The call `Fread`: reads from a file.
GEMDOS_FREAD = $3F

;; The call `Fwrite`: writes to a file.
GEMDOS_FWRITE = $40

;; <SetMouseShapeAndYield>: the shape at the other argument's address.
OWN_POINTER = 255

;; <SetMouseShapeAndYield>: hides the pointer.
HIDE_POINTER = 256

;; <SetMouseShapeAndYield>: shows it again.
SHOW_POINTER = 257

.if TOS_VERSION >= $200
;; `graf_mouse`: keeps the mouse pointer's shape in the process's record.
KEEP_POINTER = 258

;; `graf_mouse`: gives the mouse pointer the shape that <KEEP_POINTER> has kept.
KEPT_POINTER = 259

;; `graf_mouse`: gives the mouse pointer the shape from before its last change.
LAST_POINTER = 260
.endif

;; The VDI's `vsc_form`: gives the mouse pointer a shape.
VDI_POINTER_SHAPE = $6F

;; The words of a shape for the mouse pointer.
MOUSE_SHAPE_WORDS = 37

;; The character that marks a folder in a window's text.
FOLDER_CHARACTER = 7

;; What <ReadFolder> leaves in <GemdosAnswer> when there was no memory for even one file, or before TOS 1.04 when there
;; are more files than records.
NO_RECORDS_LEFT = 100

;; The call `Cprnout`: prints a character.
GEMDOS_CPRNOUT = 5

;; The call `Crawio`: reads a key without waiting, or shows a character.
GEMDOS_CRAWIO = 6

;; The call `Dsetdrv`: changes the current drive.
GEMDOS_DSETDRV = $0E

;; The call `Dgetdrv`: tells the current drive.
GEMDOS_DGETDRV = $19

;; The call `Dcreate`: makes a folder.
GEMDOS_DCREATE = $39

;; The call `Ddelete`: deletes a folder.
GEMDOS_DDELETE = $3A

;; The call `Dsetpath`: changes the current folder.
GEMDOS_DSETPATH = $3B

;; The call `Fcreate`: makes a file.
GEMDOS_FCREATE = $3C

;; The call `Fopen`: opens a file.
GEMDOS_FOPEN = $3D

;; The call `Fclose`: closes a file.
GEMDOS_FCLOSE = $3E

;; The call `Fdelete`: deletes a file.
GEMDOS_FDELETE = $41

;; The call `Fseek`: changes the place in a file.
GEMDOS_FSEEK = $42

;; The call `Fattrib`: tells or changes a file's attributes.
GEMDOS_FATTRIB = $43

;; The call `Dgetpath`: tells a drive's current folder.
GEMDOS_DGETPATH = $47

;; The call `Mfree`: gives memory back.
GEMDOS_MFREE = $49

;; The call `Frename`: gives a file another name.
GEMDOS_FRENAME = $56

;; The call `Fdatime`: tells or changes a file's time.
GEMDOS_FDATIME = $57

;; The bit of the status register for supervisor mode.
SUPERVISOR_STATUS = $2000

;; The number of the vector for critical errors, for the BIOS's call `Setexc`.
ERROR_VECTOR = $101

;; The BIOS's call `Setexc`: changes a vector.
SETEXC_CALL = 5

;; For `Setexc`: only tells the vector.
KEEP_VECTOR = -1

;; The trap 2's D0 for the AES.
AES_CALL = $C8

;; The trap 2's D0 to let the other processes run, and nothing else.
GIVE_WAY_CALL = $C9

;; The last number in <ErrorAlerts>.
LAST_ERROR_ALERT = $11

;; What a routine for critical errors answers to have the disk's work done again.
TRY_AGAIN = $010000

.if TOS_VERSION >= $200
;; What <RunProgramNow> keeps free on the stack above the part that the program's calls of the AES use.
PROCESS_ROOM = $80
.else
;; What <RunProgramNow> keeps free on the stack above the part that the program's calls of the AES use.
PROCESS_ROOM = $40
.endif

;; An attribute for `Fsfirst`: the disk's name.
DISK_NAME_ATTRIBUTE = 8

;; The GEMDOS call `Cconout`.
GEMDOS_CCONOUT = 2

;; The call `Dfree`: tells how much of a disk is free.
GEMDOS_DFREE = $36

;; The 68901's register <MfpRegister::ENABLE_A>.
MfpEnableA = $FFFFFA07

;; The 68901's register <MfpRegister::ENABLE_B>.
MfpEnableB = $FFFFFA09

;; The 68901's register <MfpRegister::IN_SERVICE_A>.
MfpInServiceA = $FFFFFA0F

;; The 68901's register <MfpRegister::MASK_A>.
MfpMaskA = $FFFFFA13

;; <MfpEnableA>, <MfpMaskA>, <MfpInServiceA>: timer B's interrupt.
TIMER_B_BIT = 0

;; Where the grays start in `RainbowColors`.
GRAY_COLORS = 96

;; The bytes of `RainbowColors`.
RAINBOW_BYTES = 116

;; The vector of the MFP's timer C, the 200 Hz clock.
TimerCVector = $114

;; The vector of the MFP's interrupt for the keyboard's and the MIDI's chips.
KeyboardVector = $118

;; The vector of the MFP's timer B.
TimerBVector = $120

;; The key `Esc`: its scan code and its character.
KEY_ESCAPE = $011B

;; The XBIOS call `Blitmode`: whether there is a blitter, and whether the VDI uses it.
XBIOS_BLITMODE = 64

;; The XBIOS call `Getrez`: the screen's resolution.
XBIOS_GET_RESOLUTION = 4

;; The XBIOS call `Gettime`: the date and the time.
XBIOS_GET_TIME = 23

;; The size of <DesktopBuffer>.
DESKTOP_BUFFER_BYTES = 512

;; <TimerBControl>: the timer counts the lines of the picture.
COUNT_LINES = 8

;; The AES's number for a file that isn't there.
GEM_NO_FILE = 2

;; The AES's number for something that GEMDOS doesn't allow.
GEM_NO_ACCESS = 5

;; `RunDiskDialog`: the dialog starts with formatting.
FORMAT_A_DISK = 252

;; `RunDiskDialog`: the dialog starts with copying.
COPY_A_DISK = 251

;; How many windows the Desktop can have.
MOST_WINDOWS = 4

;; How many objects <DesktopData::ITEMS> has.
MOST_ITEMS = 260

;; The AES's number for a drive that isn't there.
GEM_NO_DRIVE = 15

;; The call `Fgetdta`: tells the address of what `Fsfirst` finds.
GEMDOS_FGETDTA = $2F

;; `Fsfirst`: a file that isn't listed.
HIDDEN_ATTRIBUTE = 2

;; `Fsfirst`: a file of the system.
SYSTEM_ATTRIBUTE = 4

;; The VDI's function `v_opnwk`.
VDI_OPEN = 1

;; The VDI's function 6, `v_pline`.
VDI_LINES = 6

;; The VDI's function 2, `v_clswk`.
VDI_CLOSE = 2

;; The VDI's function 5, whose parts <ControlArray::SUBFUNCTION> tells apart.
VDI_ESCAPE = 5

;; The VDI's function 118, `vex_timv`.
VDI_TIMER_ROUTINE = $76

;; The VDI's function 125, `vex_butv`.
VDI_BUTTON_ROUTINE = $7D

;; The VDI's function 110, `vr_trnfm`.
VDI_CONVERT_FORM = $6E

;; <VDI_ESCAPE>: ends the text screen, `v_exit_cur`.
START_GRAPHICS = 2

;; <VDI_ESCAPE>: starts the text screen, `v_enter_cur`.
START_TEXT = 3

;; <VDI_ESCAPE>: prints the screen, `v_hardcopy`.
PRINT_SCREEN = 17

;; <FindResource>: an object. The numbers go on from tree to tree.
OBJECT_RESOURCE = 1

;; <FindResource>: an <EditedText>.
EDITED_TEXT_RESOURCE = 2

;; <FindResource>: an <IconDetails>.
ICON_RESOURCE = 3

;; <FindResource>: the place <EditedText::TEXT>.
TEXT_PLACE_RESOURCE = 8

;; <FindResource>: the place <EditedText::TEMPLATE>.
TEMPLATE_PLACE_RESOURCE = 9

;; <FindResource>: the place <EditedText::ALLOWED>.
ALLOWED_PLACE_RESOURCE = 10

;; <FindResource>: the place <IconDetails::MASK>.
MASK_PLACE_RESOURCE = 11

;; <FindResource>: the place <IconDetails::PICTURE>.
ICON_PLACE_RESOURCE = 12

;; <FindResource>: the place <IconDetails::LABEL>.
LABEL_PLACE_RESOURCE = 13

;; <FindResource>: the place with a text's address.
TEXTS_RESOURCE = 15

;; <FindResource>: the place with a picture's address.
PICTURES_RESOURCE = 16

;; The attributes that `Fsfirst` finds as well: read-only, hidden and system files.
ALL_READABLE_FILES = 7

;; The character of the check mark.
CHECK_MARK = 8

;; What the places and sizes of a window's sliders are parts of.
WHOLE_SLIDER = 1000

;; How many <VisiblePiece> records there are for all windows.
MOST_PIECES = 80

;; The objects of <BorderObjects>.
BORDER_OBJECTS = 19

;; Those of <WindowPart> that need the line with the title.
TITLE_PARTS = 7

;; How many windows there can be, with the desktop.
GEM_WINDOWS = 8

;; The XBIOS's call `Flopfmt`.
FORMAT_TRACK_CALL = $A

;; The XBIOS's call `Protobt`.
MAKE_BOOT_SECTOR_CALL = $12

;; The tracks of a disk that the Desktop formats.
FORMATTED_TRACKS = 80

;; The sectors that it makes on each side of a track.
SECTORS_IN_TRACK = 9

;; The lines of a page of <TypeFile>.
PAGE_LINES = 24

;; How much of a file <TypeFile> reads at a time, and the size of its buffer.
FILE_BUFFER = $1000

.if TOS_VERSION >= $200
;; The size of the two buffers to format a disk.
DISK_BUFFER = $4000
.else
;; The size of the two buffers to format a disk.
DISK_BUFFER = $2000
.endif

;; `Rwabs`'s direction: reads, and a change of the disk doesn't matter.
READ_ANY_DISK = 2

;; `Rwabs`'s direction: writes, in the same way.
WRITE_ANY_DISK = 3

;; For `Protobt`: a serial number that isn't chosen by the caller.
RANDOM_SERIAL = $1000000

;; Formatting doesn't take bad sectors when those so far and the sectors on one side of a track are this many or more.
MOST_BAD_SECTORS = 16

;; The mark for a bad cluster in a table with 12 bits for each.
BAD_CLUSTER = $FF7

;; The details of a bar of <DesktopDialog::FORMAT>, with a pattern.
FULL_BAR = $FF1121

;; Its details without one.
EMPTY_BAR = $FF1101

;; The size of the buffer for a boot sector.
BOOT_BUFFER = 600

;; Control-C.
CTRL_C = 3

;; <ButtonsNow>: the left button is down.
LEFT_PRESSED_BIT = 0

;; <ButtonsNow>: the right button is down.
RIGHT_PRESSED_BIT = 1
