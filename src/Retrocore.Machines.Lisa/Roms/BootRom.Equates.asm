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

; Memory the ROM loads code into.

;; Where the ROM loads boot code to run it: a boot block, its header just below, or an I/O slot card's boot code.
BootLoad = $020000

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

; The floppy controller's shared memory: its RAM, which the 68000 sees at the odd bytes of $FCC001-$FCC7FF.

;; The floppy controller's ROM ID, which its ROM leaves in byte $18 of the shared memory.
FloppyRomId = $FCC031

; Parameter memory: the floppy controller's shared memory at $FCC181-$FCC1FF, odd bytes, which the battery keeps
; (LBRM84, appendices B and D).

;; The boot device, in the high four bits: 15 while power cycling.
ParameterBootDevice = $FCC189

;; The options: bit 7 set if a mouse should be connected, bit 6 to test all of memory.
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

;; The video address latch: which 32K of memory the screen shows.
VideoLatch = $FCE800

;; The memory error address latch.
ErrorLatch = $FCF000

;; The status register, whose low byte has the memory error, retrace and video bits.
Status = $FCF800
