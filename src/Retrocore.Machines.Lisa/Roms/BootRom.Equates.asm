; retrocore: style=strict
;; LISA BOOT ROM: THE HARDWARE AND THE MEMORY IT USES
;;
;; The addresses the boot ROM reaches by name: the processor board's MMU registers, latches and status, the I/O
;; board's shared floppy memory and parameter memory, the exception vectors, and the low memory where the ROM keeps
;; its test results. The low-memory areas and parameter memory are as the Lisa Boot ROM Manual's appendices B and D
;; give them (LBRM84); the hardware is as the Lisa Hardware Reference Manual gives it (LHRM83).

; Characters.

;; A carriage return, which ends a line of text for <DisplayMessage>.
RETURN = $0D

; Data.

;; A long word in the 68000's big-endian order.
;; Parameters:
;;   value = the long word
.macro Long value
    .dbyt (value) >> 16, (value) & $FFFF
.endmacro

; The power-up status.

;; The bits of the power-up status, which the tests build in D7 and the ROM saves at <PowerUpStatus> (LBRM84,
;; appendix B): a bit set for each error found. The top four bits are the ROM's own, for the tests' state and the
;; keys typed.
.enum StatusBit
    ;; An MMU register test failed.
    MMU_ERROR
    ;; The processor board's selection logic failed.
    CPU_SELECT_ERROR
    ;; The video logic failed.
    VIDEO_ERROR
    ;; Wrong parity couldn't be forced and found.
    PARITY_LOGIC_ERROR
    ;; A nonmaskable interrupt with no hard memory error.
    UNEXPECTED_NMI
    ;; A bus error.
    BUS_ERROR
    ;; An address error.
    ADDRESS_ERROR
    ;; Another exception, such as a divide by zero.
    OTHER_EXCEPTION
    ;; An illegal instruction.
    ILLEGAL_INSTRUCTION
    ;; An opcode starting with %1010 or %1111 (line A or line F).
    LINE_A_OR_F
    ;; The keyboard VIA failed.
    KEYBOARD_VIA_ERROR
    ;; The parallel port's VIA failed.
    PARALLEL_VIA_ERROR
    ;; The I/O board's COPS failed.
    IO_COPS_ERROR
    ;; The keyboard's COPS failed.
    KEYBOARD_COPS_ERROR
    ;; The clock couldn't be read.
    CLOCK_ERROR
    ;; Serial port A failed.
    SERIAL_A_ERROR
    ;; Serial port B failed.
    SERIAL_B_ERROR
    ;; The floppy controller failed.
    FLOPPY_ERROR
    ;; An I/O card access bus-errored.
    IO_CARD_ERROR
    ;; A COPS reset code was wrong.
    COPS_RESET_ERROR
    ;; The I/O board or the keyboard failed, but which isn't known.
    IO_OR_KEYBOARD_ERROR
    ;; A memory read/write error.
    MEMORY_ERROR
    ;; A memory parity error.
    PARITY_ERROR
    ;; The keyboard isn't connected.
    KEYBOARD_DISCONNECTED
    ;; The mouse isn't connected.
    MOUSE_DISCONNECTED
    ;; I/O slot 1's card failed.
    SLOT_1_ERROR
    ;; I/O slot 2's card failed.
    SLOT_2_ERROR
    ;; I/O slot 3's card failed.
    SLOT_3_ERROR
    ;; A key sequence chose the boot device, at <BootDevice>.
    BOOT_KEY
    ;; A key other than Alpha Lock and the mouse button was pressed, which asks for the boot menu.
    MENU_KEY
    ;; A warm start: special I/O's segment still had the ROM's settings at reset, so memory needs only a short test.
    WARM_START = 30
    ;; The tests are looping: each repeats until the machine is reset.
    LOOPING
.endenum

;; The error code the ROM shows for bit 0 of the power-up status: bits 0 to 20 show as this plus the bit (LBRM84,
;; appendix A), as the processor board's MMU error shows as 40.
STATUS_ERROR_CODE = 40

; The test screen.

;; Where the test screen draws the processor board's icon: its offset from <ScreenBase>.
PROCESSOR_ICON = $1DF6

;; Where the test screen draws the memory's icon, which the memory tests mark.
MEMORY_ICON = $1E04

;; Where the test screen draws the I/O board's icon, which the serial, floppy, keyboard and clock tests mark.
IO_BOARD_ICON = $1E12

;; Where the test screen draws the I/O slots' icon, which the slot check marks.
SLOTS_ICON = $1E20

; The 68000's exception vectors in low memory, which the ROM points at its own handlers.

;; The bus error vector, which the ROM points at a handler before touching an address that may not answer.
BusErrorVector = $000008

;; The address error vector.
AddressErrorVector = $00000C

;; The illegal instruction vector.
IllegalInstructionVector = $000010

;; The vector for an opcode starting with %1010 (line A).
LineAVector = $000028

;; The vector for an opcode starting with %1111 (line F).
LineFVector = $00002C

;; The level 7 interrupt's autovector: the processor board's nonmaskable interrupt, which a hard memory error
;; (a parity error) requests.
NmiVector = $00007C

; The ROM's save areas in low memory (LBRM84, appendix B).

;; The screen's base address, which the ROM sets after testing the screen memory; the display routines draw
;; relative to it.
ScreenBase = $000110

;; The power-up status: a bit set for each error the tests found, as appendix B lists them (bit 0 MMU, 5 bus error,
;; 6 address error, 21 memory, 23 keyboard disconnected, and so on).
PowerUpStatus = $000180

;; The memory sizing test's error bits.
MemorySizingErrors = $000184

;; The memory read/write tests' error bits, a word for each 128K of memory.
MemoryTestResults = $000186

;; The memory address of a parity error.
ParityErrorAddress = $0001A6

;; The memory error address latch, as read on a parity error.
MemoryErrorLatch = $0001AA

;; D7 as it was when an exception stopped the tests.
ExceptionD7 = $0001AC

;; The MMU tests' results: the context in error and a mask of the bits in error.
MmuTestResults = $0001B0

;; The keyboard's ID, from the COPS.
KeyboardId = $0001B2

;; The device the ROM boots from or tried to: 0 the upper Twiggy drive or a built-in hard disk, 1 the lower Twiggy or
;; the Sony drive, 2 the ProFile on the parallel port or a built-in hard disk, 3 and 4 slot 1's ports, 6 and 7 slot
;; 2's, 9 and 10 slot 3's, 15 power cycling and 16 the ROM monitor.
BootDevice = $0001B3

;; The boot device's error code. The ProFile's reads use it as a long word, for the drive's four status bytes, so
;; they reach into <DeviceErrorData>.
DeviceError = $0001B4

;; The boot device's error data.
DeviceErrorData = $0001B5

;; The clock's setting as the ROM last read it, a nibble each after an $E: the year, three of days, two each of hours,
;; minutes and seconds, and tenths.
ClockSetting = $0001BA

;; D0-D7 and A0-A5 as <SaveRegisters> found them, from D0 up.
SavedRegisters = $0001C0

;; A6 as <SaveRegisters> found it.
SavedA6 = $0001F8

;; The user stack pointer as <SaveRegisters> found it.
SavedUserStack = $0001FC

;; The system's serial number, from the video PROM.
SerialNumber = $000240

;; Scratch bytes.
Scratch = $000260

;; Where the next code from the COPS goes in <CopsResetCodes>: the ROM's use of the scratch area's first long word.
CopsCodeNext = Scratch

;; Where the parity test suspects an error.
ParitySuspectAddress = $000268

;; What the parity test wrote there.
ParityWrittenData = $00026C

;; Where the parity test's search found the error.
ParityFoundAddress = $000270

;; What the parity test's search read there.
ParityReadData = $000274

;; The physical address the error latch held.
ParityLatchAddress = $000278

;; The memory row of a failed parity chip, 0 to 7.
ParityErrorRow = $00027C

;; The column of a failed parity chip, 9 or 14 written as BCD: $09 or $14.
ParityErrorColumn = $00027D

;; A bus or address error's function code word, from the exception's stack frame.
ExceptionFunctionCode = $000280

;; A bus or address error's access address, from the exception's stack frame.
ExceptionAddress = $000282

;; A bus or address error's instruction register, from the exception's stack frame.
ExceptionInstruction = $000286

;; The status register an exception stacked.
ExceptionStatus = $000288

;; The program counter an exception stacked.
ExceptionPc = $00028A

;; D0's low word when an exception stopped the tests. The manual lists the word as reserved.
ExceptionD0 = $00028E

;; The supervisor stack pointer as <SaveRegisters> found it.
SavedSupervisorStack = $000290

;; The highest physical memory address, plus 1.
MemoryTop = $000294

;; The I/O slots' card IDs, a word each.
SlotCardIds = $000298

;; The floppy controller's ROM ID.
DiskRomId = $0002A1

;; The ROM's flags. The manual lists the word as reserved.
RomFlags = $0002A2

;; The lowest physical memory address.
MemoryBottom = $0002A4

;; The amount of memory.
MemorySize = $0002A8

;; The serial controller test's results.
SccTestResult = $0002AC

;; The memory board in error.
MemoryBoardInError = $0002AD

;; The floppy controller's self-test result, 0 for none.
DiskSelfTestResult = $0002AE

;; The system type: 0 a Lisa 1, 1 a Lisa 2 with the old I/O board, 2 with the new one, 3 a Lisa 2/10.
SystemType = $0002AF

;; The COPS's reset codes and keyboard input.
CopsResetCodes = $0002B0

;; The service mode's input line, the characters <ReadLine> reads.
InputLine = $0002C0

;; The input line's size.
INPUT_LINE_SIZE = 64

;; The scan line of the service mode's output, which <NewLine> moves on.
OutputLine = $000300

;; The byte column of the service mode's output.
OutputColumn = $000302

;; The top of the supervisor stack at reset; the ROM's variables start here and go up.
InitialStack = $000480

; The ROM's variables above its stack.

;; The clock's reading, as the monitor's input last read it from the COPS: the reset code's $Ex and the five bytes
;; after it.
ClockData = $000480

;; The clock's reading's size.
CLOCK_DATA_SIZE = 6

;; The mouse's place across, in pixels, which <MovePointer> moves.
MouseX = $000486

;; The mouse's place down, in pixels.
MouseY = $000488

;; The mouse's last move across, a signed byte from the COPS.
MouseDeltaX = $00048A

;; The mouse's last move down, a signed byte.
MouseDeltaY = $00048B

;; The most a move across and down together can be and still be slow, for <MovePointer>.
MouseFastMove = $00048E

;; The pointer's hot spot across from its left, in pixels.
PointerHotX = $000490

;; The pointer's hot spot down from its top, in lines.
PointerHotY = $000492

;; The pointer's height, in lines.
PointerHeight = $000494

;; The pointer's place across, in pixels: where its hot spot is.
PointerX = $000496

;; The pointer's place down, in lines.
PointerY = $000498

;; The screen under the pointer, a long word a line, which <ShowPointer> saves and <HidePointer> puts back.
PointerSave = $0004A2

;; Where <ShowPointer> saved the screen under the pointer: the pixel across its 32 pixels start at, a multiple of 16.
PointerSaveX = $000522

;; The line it starts at.
PointerSaveY = $000524

;; The lines saved.
PointerSaveLines = $000526

;; The screen address of its first long word, a long word.
PointerSaveAddress = $000528

;; The offset from <ScreenBase> of the byte to the right of the last button's bottom line, which <DrawButton> sets.
ButtonCorner = $00052C

;; The lowest column <BackColumn> goes back to: <Prompt> sets it to the prompt's length plus 3, though the prompt
;; starts at column 24; the count of characters read keeps a backspace from going past the input anyway.
InputColumn = $00052E

;; The screen offset of the next boot menu item's box.
MenuItemBox = $000530

;; The screen offset of the next boot menu item's icon.
MenuItemIcon = $000532

;; The floppy drive the ROM is booting from, $00 the upper Twiggy, $80 the lower drive.
FloppyBootDrive = $000535

;; The menu's items: a count word, then five words for each, its ID (bit 15 set while it is highlighted) and its box's
;; left, top, right and bottom in pixels.
MenuItems = $00053A

; Memory the ROM loads code into.

;; Where the ROM loads boot code to run it: a boot block, its header just below, or an I/O slot card's boot code.
BootLoad = $020000

; The MMU's registers' values.

;; The bits an MMU register holds: the twelve low bits of its word.
MMU_REGISTER_BITS = $0FFF

;; A limit register's value for a segment of read-write memory, all 128K of it: control bits 7, limit 0.
MMU_MEMORY = $0700

;; A limit register's value for a segment that maps the I/O space.
MMU_IO = $0900

;; The I/O segment's limit that asks a reset to keep memory and enter the monitor: <MMU_IO> with its limit's low bit
;; set (LBRM84, section 2.1).
MMU_KEEP_MEMORY = $0901

;; A limit register's value for a segment with no access.
MMU_INVALID = $0C00

;; A limit register's value for a segment that maps special I/O space.
MMU_SPECIAL_IO = $0F00

;; The distance between one segment's registers and the next's, which is also a segment's size: 128K.
MMU_SEGMENT_SIZE = $020000

;; A segment's size in an origin register's units, the 512-byte page.
MMU_SEGMENT_PAGES = $0100

;; The shift from an address to its 512-byte page, an origin register's unit.
MMU_PAGE_SHIFT = 9

; The MMU's segment registers, as special I/O space reaches them in setup mode (LHRM83, section 2.4): each segment's
; limit register is at its segment's base plus $8000, and its origin register at plus $8008.

;; Segment 0's limit register, context 0.
Segment0Limit = $008000

;; Segment 0's origin register, context 0.
Segment0Origin = $008008

;; Segment 126's limit register: segment 126 ($FC0000) maps the I/O space.
IoSegmentLimit = $FC8000

;; Segment 126's origin register.
IoSegmentOrigin = $FC8008

;; Segment 127's limit register: segment 127 ($FE0000) maps special I/O space, the ROM and the MMU registers.
SpecialSegmentLimit = $FE8000

;; Segment 127's origin register.
SpecialSegmentOrigin = $FE8008

; The I/O board's VIAs (6522s).

;; The keyboard VIA, which talks to the keyboard COPS and drives the speaker: its registers are at every second
;; byte from here.
KeyboardVia = $FCDD81

;; The parallel port's VIA, which also sets the contrast: its registers are at every eighth byte from here.
ParallelVia = $FCD901

;; The distance between the keyboard VIA's registers.
KEYBOARD_VIA_STRIDE = 2

;; The distance between the parallel port VIA's registers.
PARALLEL_VIA_STRIDE = 8

;; A 6522 VIA's registers, by number: each is at its VIA's base plus its number times the VIA's stride.
.enum Via
    ;; Port B's output and input.
    PORT_B
    ;; Port A's output and input, with the handshake.
    PORT_A
    ;; Port B's data direction: a bit set for an output.
    DIRECTION_B
    ;; Port A's data direction.
    DIRECTION_A
    ;; Timer 1's counter, low byte.
    TIMER_1_LOW
    ;; Timer 1's counter, high byte.
    TIMER_1_HIGH
    ;; Timer 1's latch, low byte.
    TIMER_1_LATCH_LOW
    ;; Timer 1's latch, high byte.
    TIMER_1_LATCH_HIGH
    ;; Timer 2's counter, low byte; writing sets its latch.
    TIMER_2_LOW
    ;; Timer 2's counter, high byte.
    TIMER_2_HIGH
    ;; The shift register.
    SHIFT
    ;; The auxiliary control register: the timers', the shift register's and the ports' latching modes.
    AUXILIARY_CONTROL
    ;; The peripheral control register: the CA and CB lines' modes.
    PERIPHERAL_CONTROL
    ;; The interrupt flags.
    INTERRUPT_FLAGS
    ;; The interrupt enables.
    INTERRUPT_ENABLE
    ;; Port A's output and input, without the handshake.
    PORT_A_NO_HANDSHAKE
.endenum

;; The contrast the ROM sets once the screen can be shown: mid-range (LBRM84, section 2.8).
DEFAULT_CONTRAST = $80

; The I/O board's serial controller (a Z8530), on the low byte: address bit 1 selects channel A, and bit 2 the data
; register.

;; Channel B's control register.
SccControlB = $FCD241

;; The distance from a channel B register to its channel A one.
SCC_CHANNEL_A = 2

;; The distance from a channel's control register to its data register.
SCC_DATA = 4

;; A serial controller register's setting, as a channel's control register takes it: the register's number, then the
;; value.
;; Parameters:
;;   register = the write register's number
;;   value = what it gets
.macro SccWrite register, value
    .byte register, value
.endmacro

; The floppy controller's shared memory: its RAM, which the 68000 sees at the odd bytes of $FCC001-$FCC7FF.

;; The shared memory's first byte, byte 0.
FloppyShared = $FCC001

;; The floppy controller's ROM ID, which its ROM leaves in byte $18 of the shared memory.
FloppyRomId = $FCC031

; Parameter memory: the floppy controller's shared memory at $FCC181-$FCC1FF, odd bytes, which the battery keeps
; (LBRM84, appendices B and D).

;; Parameter memory's first byte.
ParameterMemory = $FCC181

;; The boot device, in the high four bits: 15 while power cycling.
ParameterBootDevice = $FCC189

;; The options: bit 7 set if a mouse should be connected, bit 6 for the extended memory test, which runs each pass
;; twice (LBRM84, section 2.10).
ParameterOptions = $FCC18D

;; Power cycling's first-pass flag: 1 after the first pass.
ParameterFirstPass = $FCC191

;; Power cycling's last hour read.
ParameterLastHour = $FCC193

;; Power cycling's loop count, high byte.
ParameterLoopCount = $FCC195

;; Power cycling's loop count, low byte.
ParameterLoopCountLow = $FCC197

;; Power cycling's flag for an hour to save: 1 for none.
ParameterHourSaveNeeded = $FCC199

;; Power cycling's last minute read.
ParameterLastMinute = $FCC19B

;; Power cycling's floppy error count, high byte.
ParameterFloppyErrors = $FCC19D

;; Power cycling's floppy error count, low byte.
ParameterFloppyErrorsLow = $FCC19F

;; Power cycling's last clock values read.
ParameterLastClock = $FCC1A1

;; Power cycling's last alarm value sent to the COPS.
ParameterLastAlarm = $FCC1B1

;; Power cycling's minute counter.
ParameterCycleMinutes = $FCC1C1

;; Power cycling's interval, in minutes.
ParameterCycleInterval = $FCC1C3

;; Power cycling's minute counter for floppy testing.
ParameterFloppyMinutes = $FCC1C5

; The processor board's latches (LHRM83, section 4.7.2): reading or writing the first address of a pair clears its
; latch, the second sets it.

;; Clears DIAG1, which forces soft memory errors.
DiagnosticOneOff = $FCE000

;; Sets DIAG1.
DiagnosticOneOn = $FCE002

;; Clears DIAG2, which writes bad parity.
DiagnosticTwoOff = $FCE004

;; Sets DIAG2.
DiagnosticTwoOn = $FCE006

;; Clears SEG1, the low bit of the MMU context.
SegmentOneOff = $FCE008

;; Sets SEG1.
SegmentOneOn = $FCE00A

;; Clears SEG2, the high bit of the MMU context.
SegmentTwoOff = $FCE00C

;; Sets SEG2.
SegmentTwoOn = $FCE00E

;; Enters setup mode, where the MMU is bypassed and special I/O space answers.
SetupOn = $FCE010

;; Leaves setup mode.
SetupOff = $FCE012

;; Disables soft memory error detection.
SoftErrorDetectOff = $FCE014

;; Enables soft memory error detection.
SoftErrorDetectOn = $FCE016

;; Disables the vertical retrace interrupt.
RetraceInterruptOff = $FCE018

;; Enables the vertical retrace interrupt.
RetraceInterruptOn = $FCE01A

;; Masks hard memory error (parity) detection, ending a latched error.
HardErrorDetectOff = $FCE01C

;; Enables hard memory error detection.
HardErrorDetectOn = $FCE01E

;; The video address latch: which 32K of memory the screen shows, as the 32K page's number in its low six bits.
VideoLatch = $FCE800

;; The shift from an address to its 32K page, as the <VideoLatch> takes it.
VIDEO_PAGE_SHIFT = 15

;; The screen's memory: 32K, a page of the <VideoLatch>.
SCREEN_SIZE = $8000

;; The memory error address latch.
ErrorLatch = $FCF000

;; The status register, whose low byte has the memory error, retrace and video bits.
Status = $FCF800

;; The bit of the <Status> register's low byte that is clear while a hard memory error is latched.
STATUS_HARD_ERROR = 1

;; The bit of the <Status> register's low byte that is clear while the vertical retrace interrupt is latched.
STATUS_RETRACE = 2
