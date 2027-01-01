; rom: $FE0000-$FE3FFF sha256=4eb245a5a133a202cb07757a7430437a996d91acddfba2c1a3b787e8b5b9d8f5
; data: $FE0000-$FE002F
; data: $FE0052-$FE007F
; data: $FE0D58-$FE0D5B
; data: $FE1038-$FE1047
; data: $FE10CA-$FE10CF
; data: $FE127A-$FE128B
; data: $FE29DC-$FE29F3
; data: $FE37BA-$FE3FFF
;; The names of the Lisa 2's boot ROM, revision H, $FE0000-$FE3FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M68000

;; A limit register's value for a segment of read-write memory, all 128K of it: control bits 7, limit 0.
MMU_MEMORY = 1792

;; A limit register's value for a segment that maps the I/O space.
MMU_IO = 2304

;; A limit register's value for a segment with no access.
MMU_INVALID = 3072

;; A limit register's value for a segment that maps special I/O space.
MMU_SPECIAL_IO = 3840

;; The bits an MMU register holds: the twelve low bits of its word.
MMU_REGISTER_BITS = 4095

;; The distance between one segment's registers and the next's, which is also a segment's size: 128K.
MMU_SEGMENT_SIZE = 131072

.scope StatusBit

;; An MMU register test failed.
MMU_ERROR = 0

;; The floppy controller failed.
FLOPPY_ERROR = 17

;; The tests are looping: each repeats until the machine is reset.
LOOPING = 31

.endscope


;; The bus error vector, which the ROM points at a handler before touching an address that may not answer.
BusErrorVector = $08

;; The address error vector.
AddressErrorVector = $0C

;; The illegal instruction vector.
IllegalInstructionVector = $10

;; The vector for an opcode starting with %1010 (line A).
LineAVector = $28

;; The vector for an opcode starting with %1111 (line F).
LineFVector = $2C

;; The level 7 interrupt's autovector: the processor board's nonmaskable interrupt, which a hard memory error
;; (a parity error) requests.
NmiVector = $7C

;; The screen's base address, which the ROM sets after testing the screen memory; the display routines draw
;; relative to it.
ScreenBase = $0110

;; The power-up status: a bit set for each error the tests found, as appendix B lists them (bit 0 MMU, 5 bus error,
;; 6 address error, 21 memory, 23 keyboard disconnected, and so on).
PowerUpStatus = $0180

;; The memory sizing test's error bits.
MemorySizingErrors = $0184

;; The memory read/write tests' error bits, a word for each 128K of memory.
MemoryTestResults = $0186

;; The memory address of a parity error.
ParityErrorAddress = $01A6

;; The memory error address latch, as read on a parity error.
MemoryErrorLatch = $01AA

;; D7 as it was when an exception stopped the tests.
ExceptionD7 = $01AC

;; The MMU tests' results: the context in error and a mask of the bits in error.
MmuTestResults = $01B0

;; The keyboard's ID, from the COPS.
KeyboardId = $01B2

;; The device the ROM boots from or tried to: 0 the upper Twiggy drive or a built-in hard disk, 1 the lower Twiggy or
;; the Sony drive, 2 the ProFile on the parallel port or a built-in hard disk, 3 and 4 slot 1's ports, 6 and 7 slot
;; 2's, 9 and 10 slot 3's, 15 power cycling and 16 the ROM monitor.
BootDevice = $01B3

;; The boot device's error code. The ProFile's reads use it as a long word, for the drive's four status bytes, so
;; they reach into <DeviceErrorData>.
DeviceError = $01B4

;; The boot device's error data.
DeviceErrorData = $01B5

;; The clock's setting as the ROM last read it, a nibble each after an $E: the year, three of days, two each of hours,
;; minutes and seconds, and tenths.
ClockSetting = $01BA

;; D0-D7 and A0-A5 as <SaveRegisters> found them, from D0 up.
SavedRegisters = $01C0

;; A6 as <SaveRegisters> found it.
SavedA6 = $01F8

;; The user stack pointer as <SaveRegisters> found it.
SavedUserStack = $01FC

;; The system's serial number, from the video PROM.
SerialNumber = $0240

;; Where the next code from the COPS goes in <CopsResetCodes>: the ROM's use of the scratch area's first long word.
CopsCodeNext = $0260

;; Scratch bytes.
Scratch = $0260

;; Where the parity test suspects an error.
ParitySuspectAddress = $0268

;; What the parity test wrote there.
ParityWrittenData = $026C

;; Where the parity test's search found the error.
ParityFoundAddress = $0270

;; What the parity test's search read there.
ParityReadData = $0274

;; The physical address the error latch held.
ParityLatchAddress = $0278

;; The memory row of a failed parity chip, 0 to 7.
ParityErrorRow = $027C

;; The column of a failed parity chip, 9 or 14 written as BCD: $09 or $14.
ParityErrorColumn = $027D

;; A bus or address error's function code word, from the exception's stack frame.
ExceptionFunctionCode = $0280

;; A bus or address error's access address, from the exception's stack frame.
ExceptionAddress = $0282

;; A bus or address error's instruction register, from the exception's stack frame.
ExceptionInstruction = $0286

;; The status register an exception stacked.
ExceptionStatus = $0288

;; The program counter an exception stacked.
ExceptionPc = $028A

;; D0's low word when an exception stopped the tests. The manual lists the word as reserved.
ExceptionD0 = $028E

;; The supervisor stack pointer as <SaveRegisters> found it.
SavedSupervisorStack = $0290

;; The highest physical memory address, plus 1.
MemoryTop = $0294

;; The I/O slots' card IDs, a word each.
SlotCardIds = $0298

;; The floppy controller's ROM ID.
DiskRomId = $02A1

;; The ROM's flags. The manual lists the word as reserved.
RomFlags = $02A2

;; The lowest physical memory address.
MemoryBottom = $02A4

;; The amount of memory.
MemorySize = $02A8

;; The serial controller test's results.
SccTestResult = $02AC

;; The memory board in error.
MemoryBoardInError = $02AD

;; The floppy controller's self-test result, 0 for none.
DiskSelfTestResult = $02AE

;; The system type: 0 a Lisa 1, 1 a Lisa 2 with the old I/O board, 2 with the new one, 3 a Lisa 2/10.
SystemType = $02AF

;; The COPS's reset codes and keyboard input.
CopsResetCodes = $02B0

;; The service mode's input line, the characters <ReadLine> reads.
InputLine = $02C0

;; The scan line of the service mode's output, which <NewLine> moves on.
OutputLine = $0300

;; The byte column of the service mode's output.
OutputColumn = $0302

;; The clock's reading, as the monitor's input last read it from the COPS: the reset code's $Ex and the five bytes
;; after it.
ClockData = $0480

;; The top of the supervisor stack at reset; the ROM's variables start here and go up.
InitialStack = $0480

;; The mouse's place across, in pixels, which <MovePointer> moves.
MouseX = $0486

;; The mouse's place down, in pixels.
MouseY = $0488

;; The mouse's last move across, a signed byte from the COPS.
MouseDeltaX = $048A

;; The mouse's last move down, a signed byte.
MouseDeltaY = $048B

;; The most a move across and down together can be and still be slow, for <MovePointer>.
MouseFastMove = $048E

;; The pointer's hot spot across from its left, in pixels.
PointerHotX = $0490

;; The pointer's hot spot down from its top, in lines.
PointerHotY = $0492

;; The pointer's height, in lines.
PointerHeight = $0494

;; The pointer's place across, in pixels: where its hot spot is.
PointerX = $0496

;; The pointer's place down, in lines.
PointerY = $0498

;; The screen under the pointer, a long word a line, which <ShowPointer> saves and <HidePointer> puts back.
PointerSave = $04A2

;; Where <ShowPointer> saved the screen under the pointer: the pixel across its 32 pixels start at, a multiple of 16.
PointerSaveX = $0522

;; The line it starts at.
PointerSaveY = $0524

;; The lines saved.
PointerSaveLines = $0526

;; The screen address of its first long word, a long word.
PointerSaveAddress = $0528

;; The offset from <ScreenBase> of the byte to the right of the last button's bottom line, which <DrawButton> sets.
ButtonCorner = $052C

;; The lowest column <BackColumn> goes back to: <Prompt> sets it to the prompt's length plus 3, though the prompt
;; starts at column 24; the count of characters read keeps a backspace from going past the input anyway.
InputColumn = $052E

;; The screen offset of the next boot menu item's box.
MenuItemBox = $0530

;; The screen offset of the next boot menu item's icon.
MenuItemIcon = $0532

;; The floppy drive the ROM is booting from, $00 the upper Twiggy, $80 the lower drive.
FloppyBootDrive = $0535

;; The menu's items: a count word, then five words for each, its ID (bit 15 set while it is highlighted) and its box's
;; left, top, right and bottom in pixels.
MenuItems = $053A

;; Segment 0's limit register, context 0.
Segment0Limit = $8000

;; Segment 0's origin register, context 0.
Segment0Origin = $8008

;; Where the ROM loads boot code to run it: a boot block, its header just below, or an I/O slot card's boot code.
BootLoad = $20000

;; Segment 126's limit register: segment 126 ($FC0000) maps the I/O space.
IoSegmentLimit = $FC8000

;; Segment 126's origin register.
IoSegmentOrigin = $FC8008

;; The shared memory's first byte, byte 0.
FloppyShared = $FCC001

;; The floppy controller's ROM ID, which its ROM leaves in byte $18 of the shared memory.
FloppyRomId = $FCC031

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

;; Channel B's control register.
SccControlB = $FCD241

;; The parallel port's VIA, which also sets the contrast: its registers are at every eighth byte from here.
ParallelVia = $FCD901

;; The keyboard VIA, which talks to the keyboard COPS and drives the speaker: its registers are at every second
;; byte from here.
KeyboardVia = $FCDD81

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

;; The memory error address latch.
ErrorLatch = $FCF000

;; The status register, whose low byte has the memory error, retrace and video bits.
Status = $FCF800

;; The exception vectors the 68000 reads at reset, when setup mode puts the ROM at address 0: the supervisor stack
;; and the reset entry, then vectors 2 to 11 (bus error to line F), which restart the tests.
Vectors = $FE0000

;; An exception before the ROM has set its own handlers: restarts the tests from the ROM checksum, with no errors
;; noted.
UnexpectedException = $FE0030

;; Saves the registers in low memory: D0-D7 and A0-A5 at <SavedRegisters>, A6 at <SavedA6>, the user stack pointer at
;; <SavedUserStack> and, from the start, the supervisor stack pointer at <SavedSupervisorStack>.
;; Entry:
;;   KeepStack = saves all but the supervisor stack pointer
SaveRegisters = $FE003A

.scope SaveRegisters

KeepStack = $FE003E

.endscope


;; The title of the service mode's screen.
ServiceModeText = $FE0052

;; The spurious interrupt's vector and the autovectors, which an interrupt in setup mode reads from the ROM, as reset
;; reads <Vectors>: all restart the tests but level 7's, the nonmaskable interrupt.
Autovectors = $FE0060

;; The routines other software calls, at fixed addresses: each entry is four bytes, a jump or, where reserved, NOP and
;; RTS. The manual's table
;; (LBRM84, section 5.0) starts at the second entry, $FE0084; the first, which restarts the tests, it doesn't list.
JumpTable = $FE0080

;; Where the tests stop when the ROM's checksum is wrong: a loop the manual gives at this address (LBRM84, section
;; 2.2).
ChecksumFailed = $FE00C8

;; The nonmaskable interrupt's handler in setup mode: on a hard memory error, saves the error latch at
;; <MemoryErrorLatch> and clears the error. It leaves setup mode meanwhile, since in setup mode low memory's addresses
;; reach special I/O, not memory, and enters it again before it returns.
NonMaskableInterrupt = $FE00CA

;; The reset entry, from <Vectors> (LBRM84, sections 2.1 to 2.3). A reset that asks to keep memory enters the monitor;
;; otherwise the tests start: the ROM's checksum, then the MMU's registers in context 0. A failure in context 0's
;; registers stops the ROM in a loop that pulses the reset line, once for a data error and twice for an address
;; error (twice for both when the tests loop after another context's error), and toggles the MMU's lines for a
;; probe.
Reset = $FE00F6

.scope Reset

MmuFailed = $FE01D8

.endscope


;; Writes a bit to MMU registers and reads it back, a step at a time: each step moves the bit to the next data line
;; and the register's address to the next segment line, from segment 1's register up, so that a probe sees each
;; line toggle (LBRM84, section 2.3).
;; In: a0 = the first register, in segment 1; d1 = the bit; d2 = how many steps; a4 = where to return
;; Out: d1 = the next bit
ToggleMmuLines = $FE0200

;; Sets up an MMU test: the first pattern, no bits in error, the step between segments' registers, interrupts
;; masked, and the extend flag set, which <TestMmuData> and <TestMmuAddresses> rotate through the pattern.
;; In: a4 = where to return
;; Out: d0 = the first pattern; d1 = 0; d2 = 0, the bits in error; a2 = <MMU_SEGMENT_SIZE>
StartMmuTest = $FE0216

;; Tests that each of the MMU's registers in the current context holds a pattern, its complement and the pattern
;; again: the limit registers from segment 0 to 127, then the origin registers. The pattern rotates left through
;; the extend flag from one register to the next, and each register is left with its own, for <TestMmuAddresses>.
;; In: d0 = the first pattern; d2 = the bits in error so far; a2 = <MMU_SEGMENT_SIZE>; a6 = where to return
;; Out: d2 = the bits in error, of the registers' twelve; zero = set if there are none
TestMmuData = $FE022A

;; Tests that each of the MMU's registers in the current context kept the pattern <TestMmuData> left in it, so that
;; each address reaches its own register, in the same order and from the same first pattern; then sets each limit
;; register to <MMU_INVALID> and each origin register to 0.
;; In: d0 = the first pattern; d2 = the bits in error so far; a2 = <MMU_SEGMENT_SIZE>; a6 = where to return
;; Out: d2 = the bits in error, of the registers' twelve; zero = set if there are none
TestMmuAddresses = $FE0270

;; Writes a value to an MMU register and reads it back.
;; In: d0 = the value; d2 = the bits in error so far; a0 = the register; a4 = where to return
;; Out: d1 = the bits that read back wrong, of the register's twelve; d2 = with them added
WriteMmuRegister = $FE02B4

;; Sets context 0's map (LBRM84, section 2.4): segments 0 to 15 to the first 2 MB of memory, each to its own 128K,
;; and the I/O and special I/O segments to the I/O space and special I/O space, both from origin 0; the other
;; segments stay invalid, as <TestMmuAddresses> left them. If a register reads back wrong, the ROM stops in
;; <Reset::MmuFailed>'s loop.
;; In: d2 = the bits in error so far
;; Out: d2 = as it was, though <TestContexts>, which follows, clears it
SetContextZero = $FE02C6

;; Tests the MMU's other contexts, 1, 3 and 2, as <Reset> tested context 0 (LBRM84, section 2.3): that the context
;; switches, so that the registers no longer read as context 0's, that each register holds its patterns, then that
;; each kept its own, which leaves every segment invalid. A failure notes the context in the top four bits of D2's
;; low word and <StatusBit::MMU_ERROR>, and goes back to context 0. When the tests loop, they start again from the
;; MMU tests; otherwise memory is sized next.
;; In: d7 = the power-up status
;; Out: d2 = the MMU tests' results: the context in error and the bits in error
TestContexts = $FE0348

;; Tells whether the MMU's registers still read as context 0's: the I/O segment's limit <MMU_IO>, special I/O's
;; <MMU_SPECIAL_IO> and segment 0's <MMU_MEMORY>, as <SetContextZero> set them.
;; In: a4 = where to return
;; Out: zero = set if they all do, as when the context didn't switch
CheckContextZero = $FE0410

;; Sizes memory (LBRM84, section 2.4). Leaves setup mode, so that context 0's map reaches the first 2 MB of memory,
;; and tests 128K blocks for a pattern: the bottom is the first block that holds it, and the top is the end of the
;; last block that holds it below 2 MB; when the bottom is 0, the blocks stop at the first that reads back the word
;; left at address 0, where the addresses wrap. A block where only some bits fail still counts, and those bits are
;; noted. With no memory at all, blinks the LED on the video latch's top bit and reads the keyboard VIA: if the I/O
;; board answers, beeps once and loops writing and reading $0FFFFE, which spans both memory slots, for a probe. The
;; manual says that with no I/O board either, the tests restart, a burn-in loop for the processor board.
;; Out: a0 = the bottom of memory, at most 1 MB; a1 = the top; a6 = the bits in error
SizeMemory = $FE0440

;; Tests a long word of memory with the pattern in one word and its complement in the other, then the other way
;; round. If any bit fails, it tests the next 31 long words too, and notes all the bits that failed.
;; In: a1 = the address; d4 = the pattern, in the low word; d3 = its complement; a4 = where to return
;; Out: d6 = the bits that failed, or 0 if the first long word worked; a1 = after the 32 long words, if any bit
;;      failed
TestMemoryWords = $FE0508

;; Beeps once, low: the alarm when memory fails before the screen can show anything (LBRM84, sections 2.4 and 2.5).
;; In: a2 = where to return
BeepLow = $FE0554

;; Maps memory in context 0 (LBRM84, section 2.4): from segment 0 up, each segment to the next 128K of memory from
;; the bottom, so that memory starts at address 0 and has no gaps, and the segments above it, up to 125, invalid.
;; Then points the video latch at memory's last 32K, where the screen goes.
;; In: a0 = the bottom of memory; a1 = the top
MapMemory = $FE0566

;; Writes a pair of MMU registers in the current context, from setup mode, and steps both addresses (LBRM84,
;; appendix C). Leaves setup mode.
;; In: d0 = the first register's value; d1 = the second's; a2 = the first register; a3 = the second; a5 = the step;
;;     a4 = where to return
;; Out: a2, a3 = stepped
WriteMmuRegisters = $FE05BA

;; Reads a pair of MMU registers in a context, from setup mode, and steps both addresses (LBRM84, appendix C). Ends in
;; context 0, out of setup mode.
;; In: d2 = the context, 0 to 3; a2 = the first register; a3 = the second; a5 = the step; a4 = where to return
;; Out: d0 = the first register's value; d1 = the second's; a2, a3 = stepped; d3 = <MMU_REGISTER_BITS>
ReadMmuRegisters = $FE05D0

;; Tests memory's first 2K (LBRM84, section 2.5), where the ROM keeps its results and its stack. On a failure, points
;; the video latch at the bottom of memory, beeps twice, low, and loops writing and reading address 0 for a probe.
;; Otherwise clears the save areas, saves the earlier tests' results and memory's size, points the exception vectors
;; at the ROM's handlers and goes on to the secondary tests.
;; In: a0 = the bottom of memory; a1 = the top; a6 = the sizing test's bits in error; d2 = the MMU tests' results
TestLowMemory = $FE0620

;; Points the exception vectors at the ROM's handlers: all 64 at <Exceptions::Other>, then the bus error, address error,
;; illegal instruction, nonmaskable interrupt, line A and line F vectors at their own.
SetVectors = $FE06AC

;; Points the bus error vector at <Exceptions::BusError>.
;; Out: a3 = the handler
SetBusErrorHandler = $FE06E2

;; The exception handlers <SetVectors> installs: each saves D7 at <ExceptionD7> and replaces it with its exception's
;; bit of the power-up status, saves what the exception stacked and D0's low word, and goes to <ReportResults>
;; (LBRM84, appendix B).
.scope Exceptions

;; Any exception without a handler of its own.
Other = $FE06EC

;; An illegal instruction.
IllegalInstruction = $FE06F8

;; The nonmaskable interrupt: with a hard memory error, notes a parity error, ends it, leaving detection off, and
;; saves the address the error latch gives at <ParityErrorAddress>; without one, notes an unexpected interrupt.
NonMaskable = $FE0704

;; An opcode starting with %1010 or %1111.
LineAOrF = $FE0736

;; A bus error.
BusError = $FE0742

;; An address error.
AddressError = $FE074E

;; Saves a bus or address error's frame: the function code word, the access address and the instruction register,
;; then the rest as <SaveFrame> does.
SaveLongFrame = $FE0758

;; Saves an exception's frame, the status register and the program counter, and D0's low word, then reports the
;; results.
SaveFrame = $FE0764

.endscope


;; The secondary tests (LBRM84, sections 2.6 to 2.12), from <TestLowMemory>: the I/O board, the screen memory,
;; the keyboard, the rest of the processor board and all of memory, then the rest of the I/O board and the I/O
;; slots. Starts by resetting the serial controller; if the I/O board doesn't answer, <IoBoardMissing> notes it and
;; goes on with what can be tested.
SecondaryTests = $FE0774

;; Tests the parallel port's VIA, which sets the contrast (LBRM84, section 2.6): its timer 1 latches hold every
;; value. When it works, turns the contrast off, so that the screen memory test doesn't show; then tests the screen
;; memory. A bus error notes the VIA's error code.
TestParallelVia = $FE0780

;; Tests that two of a VIA's registers each hold every value from $FF down to 0 without changing the other.
;; In: a0 = the first register; d0 = the distance to the second; a6 = where to return
;; Out: d0 = 1 if a value read back wrong, 0 if not; zero = set if the registers work
TestViaRegisters = $FE07B8

;; Sets the contrast to its default, $80.
;; In: a4 = where to return
SetDefaultContrast = $FE07FA

;; Turns the contrast off, $FF, which hides the screen.
;; In: a4 = where to return
SetContrastOff = $FE0800

;; Sets the contrast (LBRM84, appendix C): puts the value on the parallel port VIA's port A and raises its PB7,
;; which loads the contrast latch, with PB2 high.
;; In: d0 = the contrast, 0 for full on to $FF for off; a4 = where to return
SetContrast = $FE0802

;; Tests the screen memory, the 32K at the top of memory (LBRM84, section 2.7). If it fails, notes a memory error and
;; tries each 32K below it, from the top down to the one above address 0, for one that works, and moves the screen
;; there; if none works, the screen stays where it was. The results note the failing memory. Then goes on to
;; <ScreenTested>.
TestScreenMemory = $FE0822

;; Adds a memory test's failing bits to the results: the word for the 128K the address is in, at <MemoryTestResults>,
;; gets the bits of both halves of the mask.
;; In: d3 = the bits that failed, a long word's; d4 = the address; a3 = <MemoryTestResults>
NoteMemoryErrors = $FE0874

;; Points the video latch at the screen: the physical 32K page of <ScreenBase>, as memory is mapped from its bottom.
ShowScreen = $FE0886

;; The screen memory is tested: redraws the screen, shows the revision, sets the default contrast, and goes on to the
;; keyboard VIA (LBRM84, section 2.8).
ScreenTested = $FE08A2

;; Tests the keyboard VIA (LBRM84, section 2.8): its timer 1 latches hold every value. A bus error goes to
;; <KeyboardViaBusError>.
TestKeyboardVia = $FE08B0

;; Draws the ROM's revision letter at the top right of the screen (LBRM84, section 2.8).
ShowRevision = $FE08DC

;; Sets up the keyboard VIA and sends the COPS its first commands (LBRM84, section 2.8). If a command times out,
;; notes the I/O board's COPS error. Then, with no error in status bits 0 to 20 (a memory error doesn't count),
;; reads the COPS's reset codes; otherwise reports the results. A bus error goes to <CopsBusError>.
StartCops = $FE08EA

;; A bus error reaching the keyboard VIA while the COPS is set up or read: notes the I/O board COPS's error code.
CopsBusError = $FE0916

;; A bus error reaching the I/O board: notes it, then saves the exception's frame and reports the results.
;; In: d0 = the error code of the device that failed
IoBoardBusError = $FE0918

;; Sets up the keyboard VIA, with port A latched and its interrupts off and clear, then sends the COPS the commands
;; that turn its I/O port on, turn the mouse off, and set the NMI key's code to 0 (LHRM83, figure 2-14 and the
;; mouse's commands).
;; Out: carry = set if a command timed out
SendFirstCommands = $FE0920

;; Sends the COPS a command byte, with interrupts masked (LBRM84, appendix C): puts the byte on the keyboard VIA's
;; port A, waits for the COPS to pull PB6 low, twice with a pause between, drives port A until PB6 goes high, then
;; releases port A and enables the CA1 interrupt.
;; In: d0 = the command
;; Out: carry = set if the COPS didn't answer in time, otherwise as it was
;; Keeps: d0-d4, a0-a2
SendCopsCommand = $FE0956

;; Reads the COPS's reset codes (LBRM84, section 2.8; LHRM83, figure 2-16) into <CopsResetCodes>: first those
;; already waiting, then those after a reset of the COPS. Each code that follows $80 says something: $FF the
;; keyboard's COPS failed, $FE the I/O board's, $FD the keyboard unplugged, $DF or less the keyboard's ID, saved at
;; <KeyboardId>. $87 says the mouse is plugged in, and $07 that it isn't. With neither $FD nor an ID, notes the
;; keyboard disconnected; when the last mouse code is $07, notes the mouse disconnected (no mouse code notes
;; nothing). The codes already waiting are only kept, not read for these. A COPS error ends the tests; otherwise the
;; speaker clicks and the processor board's tests go on.
ReadResetCodes = $FE09C2

;; Reads a code from the COPS into a buffer, waiting a while for the keyboard VIA's CA1 flag.
;; In: a1 = where it goes; a2 = the buffer's end
;; Out: d0 = the code; a1 = after it; carry = set if none came or the buffer is full
ReadCopsCode = $FE0A7E

;; Holds the COPS in reset, with the keyboard VIA's PB0 low, and waits.
;; Out: a0 = <KeyboardVia>
HoldCopsReset = $FE0AAA

;; Releases the COPS from reset, with PB0 high, and waits for it to start.
;; In: a0 = <KeyboardVia>
ReleaseCopsReset = $FE0AC4

;; Waits 25,000 loops of <Delay>.
DelayShort = $FE0ACC

;; Waits 1,250,000 loops of <Delay>.
DelayLong = $FE0AD4

;; Waits 425,000 loops of <Delay>, for the COPS to start.
DelayForCops = $FE0ADC

;; Waits, counting down.
;; In: d0 = how many loops
;; Out: d0 = 0
Delay = $FE0AE2

;; The keyboard is ready: clicks the speaker, which also sets the volume, then tests the video (LBRM84, section
;; 2.8).
KeyboardReady = $FE0AE8

;; Clicks the speaker: a beep of the shortest length, at volume 8, which puts 4 in PB1 to PB3 (LBRM84's default
;; volume, 4).
Click = $FE0AEE

;; Beeps the speaker (LBRM84, appendix C).
;; In: d0 = the tone's period, up to $AA for 333 Hz; d1 = the length, in half milliseconds after the first; d2 = the
;;     volume, 0 to $E in steps of 2
;; Keeps: d3, a0, a4
Beep = $FE0AF6

;; Sounds a tone on the speaker, as <Beep> does: sets the volume on the keyboard VIA's PB1 to PB3, then shifts a
;; square wave out of its shift register at timer 2's rate for the length, and stops it. With a floppy controller ROM
;; whose ID has bit 7 set and bit 5 clear, the period is a quarter longer.
;; In: d0 = the tone's period; d1 = the length; d2 = the volume, in bits 1 to 3; a4 = where to return
;; Out: d1 = -1, in the low word
SoundTone = $FE0B06

;; The handlers for bus errors while the I/O board is tested: with no serial controller, notes serial port B's error
;; and tests the parallel port VIA; with no parallel port VIA, notes its error, reads the keyboard VIA and tests the
;; screen memory. A bus error from that read, or from setting the contrast through the missing parallel port VIA,
;; notes an error of the processor board's selection logic and reports the results.
IoBoardMissing = $FE0B5A

;; Shows the testing alert, marks the processor board's icon, then tests the video.
TestVideo = $FE0B96

;; Tests the video (LBRM84, section 2.9): the vertical retrace interrupt latches, in time, and clears; then the serial
;; number reads from the video PROM, at <SerialNumber>. A failure notes a video error.
TestRetrace = $FE0BA2

;; Reads the system's serial number from the video PROM (LBRM84, appendix C). The PROM gives a bit of it in bit 15 of
;; each MMU register read, as the video scans; the routine waits for the vertical retrace, reads 14 runs of 8 words,
;; timed, into a frame on the stack, then finds the number in each half: a byte of $FF, then 6 more bytes. Each byte
;; is saved as two nibbles, a word. The digits at bytes $18 to $1A, a decimal number, must match the sum of the
;; nibbles at bytes 0 to $17 and $1B, less the two $FF bytes'. Masks interrupts meanwhile.
;; In: a0 = where the number goes: 28 bytes, a nibble each
;; Out: carry = set if the number read and matched its check
;; Keeps: d7, a0
ReadSerialNumber = $FE0BF6

;; Finds the start of the serial number in a half of the runs: shifts in bit 15 of each word, going round the half
;; at most twice, until the last eight bits are all set, and saves that byte as two nibbles.
;; In: a3 = the half's start; a4 = its end; a0 = where the byte goes
;; Out: a0 = after it; a3 = after the byte's last word; d4 = 0 if the start wasn't found
FindSerialStart = $FE0D0A

;; Reads the serial number's six bytes after its start, a bit from bit 15 of each word, going round the half, and
;; saves each byte as two nibbles.
;; In: a3 = after the start; a4 = the half's end; a0 = where the bytes go
;; Out: a0 = after them
ReadSerialBytes = $FE0D34

;; The text KAS, which <ReadSerialNumber> points A4 at but doesn't read.
KasText = $FE0D58

;; Tests the parity logic (LBRM84, section 2.9): writes a word with wrong parity at $0300, then reads it, which must
;; latch a hard memory error, raise the nonmaskable interrupt, and give the word's physical address in the error
;; latch. Then writes $FFFF there with good parity, checks off the processor board's icon, and goes on to the
;; memory test. A failure notes a parity logic error.
TestParityLogic = $FE0D5C

;; A bus error reaching the keyboard VIA, from <TestKeyboardVia>: notes its error code.
KeyboardViaBusError = $FE0DF8

;; The memory tests (LBRM84, section 2.10): marks the memory's icon, then tests all of memory below the screen, in
;; passes with parity checking off and then on: one pass with it on for a warm start; otherwise one of each, or two of
;; each with parameter memory's option for the extended memory test, when its checksum is good. A parity error meanwhile
;; goes to <FindParityError>. With no error, checks off the memory's icon and goes on to the I/O board's tests; with
;; one, reports the results.
MemoryTests = $FE0E02

;; Tests memory from $800 to the screen, 128K at a time with <TestMemory>, and adds each block's failing bits to its
;; word of <MemoryTestResults>. A failure notes a memory error.
;; Out: zero = clear if a memory error is noted, from this pass or an earlier one
TestAllMemory = $FE0E6A

;; Sets the registers a memory test's results are noted with.
;; Out: d4 = <ScreenBase>; a3 = <MemoryTestResults>; d2 = a1 = 128K; a0 = $800
PrepareMemoryTest = $FE0E84

;; Adds a block's failing bits to its word of the results, both halves of the mask in one word, and moves on to the
;; next block: the next 128K, or what is left of it below the screen.
;; In: d3 = the bits that failed; a3 = the block's word; a1 = the block's end; d2 = 128K; d4 = the screen's start
;; Out: a3 = the next block's word; a0 = the next block's start; a1 = its end; zero = set if the block ended at the
;;      screen, or if the next one would end exactly at it, which leaves that one untested; when the block ended at
;;      the screen, a0 and a1 are left as they were
NextMemoryBlock = $FE0E98

;; Tests memory (LBRM84, appendix C): writes each long word with a pseudo-random value and then its complement,
;; checking each, then reads all of it back from the start, checking the complements, and fills it with ones as it
;; goes (after a failure, with the failing bits instead).
;; In: a0 = the start; a1 = the end, a multiple of 4 bytes after the start; a4 = where to return
;; Out: d3 = the bits that failed, ORed together; zero = set if none failed; a0 = the end; a5 = the start
TestMemory = $FE0EB0

;; The nonmaskable interrupt while memory is tested: with a hard memory error, notes a parity error and its address
;; (LBRM84, section 2.10), then reads each byte near the address the error latch gives, with detection on again, to
;; find the byte in error: the 64 bytes from the latch's address, or for the video's access, its whole 32K. The read
;; that interrupts goes to <ParityErrorFound>; if none does, saves the frame. Without a hard error, the interrupt is
;; unexpected.
;; In: d0 = the value being tested; a0 = its address
FindParityError = $FE0F14

;; Tells whether a hard memory error is latched.
;; Out: zero = set if one is
CheckHardError = $FE0F68

;; The nonmaskable interrupt from <FindParityError>'s search, at the byte in error: saves the latch, the byte's
;; address and what it read. If the byte's data bits differ from what was written there, adds them to the memory
;; test's results; if they match, the parity chip failed, and saves its row and column. For the video's access, saves
;; only the latch, the address and the data. Then turns detection off and saves the frame. What was written is taken
;; to be the byte at the address's place in the long word being tested when the parity error came.
;; In: a1 = after the byte; d4 = what it read; d0 = the long word being tested when the parity error came (at
;;     <ParitySuspectAddress>)
ParityErrorFound = $FE0F72

;; Reads the memory error latch, saves it at <MemoryErrorLatch>, and shifts it to the physical address it gives.
;; Out: d1 = the latch, shifted left five bits
ReadErrorLatch = $FE0FF0

;; Marks the I/O board's icon, then tests the serial controller.
TestIoBoard = $FE1000

;; Tests the serial controller (LBRM84, section 2.11): channel A's interrupt vector register holds every value; then,
;; set up for asynchronous data at its top rate in local loopback, channel B sends and receives every value. Saves
;; the result at <SccTestResult>: 1 for the vector register, or 2 for a send timeout, 4 for a receive timeout or 8
;; for a wrong byte. Bit 0 notes serial port A's error and the others port B's. A bus error goes to
;; <SerialBusError>. Then resets the controller and goes on to the floppy controller's test, or with an error,
;; reports the results.
TestSerial = $FE1008

;; Writes settings to a serial controller channel's registers: reads its control register first, which points it at
;; register 0, then writes the bytes, each register's number and then its value.
;; In: a0 = the channel's control register; a2 = the bytes; d1 = how many
;; Out: a2 = after them; d1 = -1, in the low word
WriteSccRegisters = $FE10BE

;; The settings that reset the serial controller: register 2, the interrupt vector, to 0, then register 9's
;; hardware reset.
SccReset = $FE10CA

;; The setting after the reset: register 5 with DTR and RTS on.
SccStarted = $FE10CE

;; Resets the serial controller, through its channel B's control register.
;; Out: a0 = channel B's control register
ResetScc = $FE10D0

;; A bus error while the serial controller is tested: notes port B's error code if A0 held channel B's control register,
;; through which the test also reaches its data register, otherwise port A's; while the tests loop, tests the controller
;; again.
SerialBusError = $FE10EE

;; Tests the floppy controller (LBRM84, section 2.11): shows its ROM's ID after the boot ROM's revision letter, saves
;; it at <DiskRomId> and the system type it gives; waits for the controller to finish its self-test, with DSKDIAG
;; (the parallel port VIA's PB6) high; then checks that the self-test found no error, that the shared memory holds
;; a byte written to it, and that the controller takes the command that turns both drives' interrupts off. A failure
;; notes the floppy controller's error and reports the results; a bus error goes to <FloppyBusError>. Then scans
;; the keyboard.
TestFloppyController = $FE110C

;; A bus error reaching the floppy controller, while it is tested or the ROM boots from it: notes its error code;
;; while the tests loop, tests the controller again.
FloppyBusError = $FE1186

;; Saves the system type at <SystemType>, from the floppy controller's ROM ID: 0, a Lisa 1, if its bit 7 is clear;
;; otherwise 1 if its bit 5 is set, 2 if its bit 6 is, and 3 if neither is.
;; Out: d0 = the type; d1 = the ID
SetSystemType = $FE1198

;; Clicks the speaker to say the keyboard is about to be scanned (LBRM84, section 2.11), sets the keyboard VIA's
;; control lines (CA1's interrupt on a rising edge, CA2 the handshake, CB2 held low), reads what was typed, and
;; tests the clock. A bus error goes to <CopsBusError>.
ScanKeyboard = $FE11C0

;; Reads the codes the COPS has waiting into <CopsResetCodes>, after those already there, looking for a key sequence
;; (LBRM84, section 3.0): Apple and the code after it, other than Shift, choose a boot device through
;; <ChooseBootDevice>, even a code no boot key sends; Apple, Shift and P choose power cycling, boot device 15, noting a
;; boot key; another key down, other than Alpha Lock and the mouse button, notes a key for the boot menu. The mouse
;; button down sets bit 2 of <RomFlags>; the mouse button up clears bit 4, and Apple up bit 3.
;; Out: a1 = after the codes
ReadKeyboard = $FE11E2

;; Chooses the boot device a key typed with Apple gives, by its place in <BootKeys>, and notes a boot key; a key not
;; in the table gives $7F, which no device has.
;; In: d0 = the key's code
;; Out: d2 = the device
ChooseBootDevice = $FE125E

;; The key down code that chooses each boot device with Apple (LBRM84, section 3.0), by device number; $01, not a
;; down code, for a device no key chooses.
BootKeys = $FE127A

;; The end of <BootKeys>: a 0, where <ChooseBootDevice> stops.
BootKeysEnd = $FE128B

;; Reads the clock (LBRM84, section 2.11), noting a clock error if it can't; with none, checks off the I/O board's
;; icon and tests the I/O slots. With an error, reports the results.
TestClock = $FE128C

;; Reads the clock (LBRM84, appendix C): asks the COPS for it, then reads codes until $80 and a code of $Ex, then
;; five more, into <ClockSetting>, with interrupts masked. Notes a clock error if the COPS doesn't answer.
;; Out: carry = set on an error, otherwise as it was
ReadClock = $FE12A0

;; Marks the I/O slots' icon, then checks the slots.
TestSlots = $FE12EE

;; Checks the I/O slots (LBRM84, section 2.12): reads each card's ID, checks its ROM and runs its status routine;
;; then checks off the slots' icon and reports the results.
TestSlotCards = $FE12F6

;; Reads the ID of each I/O slot's card into <SlotCardIds> (LBRM84, section 2.12), 0 for none, and checks each that
;; is bootable or has a status routine, through <NoteSlotCard>, noting a slot's error if it fails. A bus error
;; reading an ID means no card. Leaves interrupts masked.
;; In: d4 = nonzero to run the cards' status routines
;; Keeps: d1, a1-a3
ReadSlotCards = $FE1306

;; Saves a slot card's ID, 0 for $FFFF (no card), and if the card is bootable (bit 15) or has a status routine (bit
;; 14), checks its ROM's checksum and, if asked, runs the routine.
;; In: d1 = the ID; a1 = where it goes; a2 = the card's first byte; d4 = nonzero to run the status routine
;; Out: a1 = after the ID; carry = set if the card failed
NoteSlotCard = $FE1380

;; Where the tests end, when they finish or on an exception (LBRM84, section 4.0 and appendix A): saves the registers,
;; notes the system type, shows the screen and redraws its background. With an error, shows the icon of the part
;; that failed, with its error code, sounds its error tone, and enters the monitor's customer mode (memory's and
;; the slots' icons are numbered; the others go through <ReportResults::ShowError>). With none but a disconnected
;; keyboard, or a disconnected mouse that parameter memory asks for, warns of it through <WarnDisconnected> and
;; boots; with none at all, boots. A selection error of the processor board or an error of the keyboard VIA instead
;; shows the error, with no tone, sets the tests looping, and repeats the test that failed; so does an error of the
;; I/O board's COPS, after the I/O board's tone, when the parallel port VIA has none.
ReportResults = $FE139A

.scope ReportResults

ShowError = $FE15C0

.endscope


;; Shows an error code below the icon the results show, in decimal.
;; In: d0 = the code, its low word
;; Out: d5 = the line below the code; d6 = 1
;; Keeps: d0-d3
ShowErrorCode = $FE1622

;; Shows an error code in decimal (LBRM84, appendix C), at a place on the screen, then moves to the next line.
;; In: d0 = the code, its low word; d5 = the scan line above the characters' cells; d6 = the byte column
;; Out: d5 = 10 lines lower; d6 = 1
;; Keeps: d0-d3
DisplayErrorCode = $FE1630

;; Shows a number's last hex digits, as <ShowHex> does, then moves to the next line.
;; In: d0 = the number; d1 = how many digits; d5 = the scan line above the characters' cells; d6 = the byte column
;; Out: d5 = 10 lines lower; d6 = 1
;; Keeps: d0-d2
ShowHexLine = $FE166E

;; Shows a number's last hex digits, the first first, a byte column each.
;; In: d0 = the number; d1 = how many digits, 1 to 8; d5 = the scan line above the characters' cells; d6 = the byte
;;     column
;; Out: d6 = after the digits
;; Keeps: d0-d2
ShowHex = $FE1678

;; Shows a hex digit.
;; In: d0 = the digit, in the low nibble; d5 = the scan line above the character's cell; d6 = the byte column
;; Out: d6 = the next column
;; Keeps: d0
ShowHexDigit = $FE1696

;; Warns of a disconnected keyboard or mouse (LBRM84, appendix A): sounds high, high, low, waits, redraws the
;; screen's background, and boots, keeping the power-up status.
WarnDisconnected = $FE16B8

;; Sounds the error tones' high tone, then waits.
HighTone = $FE16C8

;; Sounds the error tones' low tone, then waits.
LowTone = $FE16CC

;; Sounds an error tone, an eighth of a second, with 4 for <Beep>'s volume (2 on the keyboard VIA's PB1 to PB3),
;; then waits.
;; In: d0 = the tone's period, as <Beep> takes it
Tone = $FE16CE

;; Boots (LBRM84, section 3.0): clears the power-up status, then chooses the boot device and boots from it.
StartBoot = $FE16DE

;; Checks parameter memory's checksum, over its 32 words at the odd bytes of $FCC181 to $FCC1FF.
;; Out: carry = set if it is bad
;; Keeps: d0, d1, a0
CheckParameterMemory = $FE1836

;; Saves a boot device in parameter memory's high nibble of <ParameterBootDevice>, sets its option for the extended
;; memory test, and writes its checksum again.
;; In: d0 = the device, 0 to 15
;; Keeps: d0, d1, a0
SetParameterBootDevice = $FE184E

;; Writes the checksum of an area of shared memory, at its odd bytes, in its last word (LBRM84, appendix C): the
;; word that makes <VerifyChecksum>'s sum 0.
;; In: a0 = the area; d0 = its words, less 2
;; Out: a0 = its last word; d3 = the checksum written
WriteChecksum = $FE187E

;; Checks the checksum of an area of memory (LBRM84, appendix C): adds each word to a sum and rotates it left a bit,
;; the last word included, which the sum must leave 0.
;; In: a0 = the area; d0 = its words, less 1; d1 = 0 for memory's words, nonzero for shared memory's odd bytes
;; Out: carry = set if the sum isn't 0; d2 = the last word; d3 = the sum; a0 = after the area
VerifyChecksum = $FE188C

;; Finds the key code that chooses a boot device, from <BootKeys>.
;; In: d0 = the device
;; Out: d0 = the key's down code in the low byte, $01 there for a device no key chooses, or 2 for a device past the
;;      table
;; Keeps: d2, a2, a3
BootKeyFor = $FE18B0

;; Finds the first slot whose card's ID, masked, matches, in <SlotCardIds>.
;; In: d1 = the ID to match; d4 = the mask
;; Out: zero = set if found; d2 = the slot, 1 to 3 (3 if none matched); a0 = after its ID
;; Keeps: d0, d3
FindSlotCard = $FE18D6

;; The boot menu (LBRM84, section 3.0): counts the devices it can boot from, the drives built in, a hard disk on the
;; parallel port if it answers (waiting for one warming up) and the icons of the bootable slot cards, at most 10, and
;; draws a box that tall titled <StartupFromText>; then adds an item for each, with its icon and its boot key, and
;; boots from the one chosen with the mouse or a key. An error reading the choice shows the I/O board's error.
BootMenu = $FE18F8

;; Finds a hard disk on the parallel port (LBRM84, section 3.0): one attached and not busy, or busy and, with D2
;; nonzero, done warming up while <WaitImage> shows (LBRM84: at most 100 seconds), that then answers the handshake's
;; $01 (the ROM answers $00).
;; In: d2 = nonzero to wait for a drive warming up
;; Out: zero = set if one answered
;; Keeps: d0, d2, d4, d6, a0
FindHardDisk = $FE1A36

;; Adds a boot menu item for a device, chosen by its boot key, through <AddMenuItem> at <MenuItemBox>.
;; In: d1 = the drive's number, for a Lisa 1's floppy icon; d2 = the device; d3 = negative if the
;;     icon is compressed; a2 = the icon
;; Keeps: d0, a1
AddBootMenuItem = $FE1A94

;; Adds a menu item to <MenuItems>, its box 144 pixels wide and 34 lines tall, and draws its icon at <MenuItemIcon>
;; (with the drive's number on a Lisa 1's floppy icon) and, 12 lines down and 13 bytes in, Apple and the key's
;; character; then moves both a box down.
;; In: d0 = the item's ID, its key's code; d1 = the drive's number; d3 = negative if the icon is compressed, otherwise
;;     it is 6 bytes by 32 lines; a1 = the box's screen offset; a2 = the icon
;; Keeps: d0-d4, a0, a2, a5
AddMenuItem = $FE1AAA

;; Adds a bootable slot card's boot menu items: one with <SlotCardImage> and the slot's number for a card without
;; icons, otherwise one for its first icon and one for its second unless its count's low two bits are 1, from its
;; ROM's icon table (<CountSlotIcons>), as the slot's devices in order. A card whose ROM fails its check adds none.
;; In: d0 = the card's ID; d1 = the slot; d2 = the slot's first device; a2 = the slot's card
;; Keeps: d0-d4, a0-a2
AddSlotMenuItems = $FE1B44

;; Counts a slot card's icons for the boot menu: 1 for a card without icons (ID bit 13 clear); otherwise checks its
;; ROM, copying it to $1FFFC, and reads the count from its icon table, at the offset its ROM's fifth word gives with
;; bit 0 set, the icons' offsets following.
;; In: d0 = the card's ID; a2 = the slot's card
;; Out: carry = set if its ROM failed the check; d3 = 1, or the icon table's first byte, the count in bits 0-1 and
;;      bit 7 set if the icons are compressed; a2 = the icons' offsets, for a card with icons
;; Keeps: d0, d2
CountSlotIcons = $FE1B9A

;; Boots from a floppy drive (LBRM84, section 3.0): shows <WaitImage>, enables the drive's interrupts, clears any
;; pending, and reads track 0, sector 0's header and data to <BootLoad>; then, if the header holds the boot file ID
;; $AAAA, runs it, an exception while it starts going to <FloppyBootFault> or <FloppyBootException>. After a read that
;; fails other than by timing out, or a header without the ID, it reads track 1 and then track 0 again; a failure there,
;; or still no ID (error 38, a bad header), goes to <FloppyBootError>, as does the first read timing out, the controller
;; not taking the interrupt mask command or its interrupt staying pending, as error 39. A bus error reaching the
;; controller goes to <FloppyBusError>.
;; In: d0 = the drive, $00 the upper Twiggy, $80 the lower drive (a Twiggy or the Sony drive)
BootFromFloppy = $FE1BCC

;; Runs loaded boot code: resets the COPS, clearing <CopsResetCodes>' first byte, and jumps to it, D0 and A0 as they
;; were.
;; In: a2 = the code
RunBootCode = $FE1C82

;; A floppy boot's error: notes it in <DeviceError>; then, unless the error is 39 (a timeout), clears the controller's
;; interrupts, notes three of its bytes (shared memory bytes $5D, $62 and $2C) in <DeviceErrorData> if that worked, and
;; either way ejects the disk and turns the drives' interrupts off. Then, for error 7 (no disk), shows
;; <InsertDisketteImage>; otherwise shows <DisketteImage> for errors 23 (a read error), 38 (a bad header) and 75 (the
;; boot code failed), or <IoBoardImage>, and the error code; on a Lisa 1 a diskette's icon has the drive's number.
;; Either way it sounds three high tones and goes on to the monitor. Entered here, the error is 39, the controller
;; timing out.
FloppyBootError = $FE1C98

;; While floppy boot code starts, a bus or address error: saves its extra words, then as <FloppyBootException>.
FloppyBootFault = $FE1D0E

;; While floppy boot code starts, another exception: saves it and notes error 75 (the boot failed), then
;; <FloppyBootFailed>.
FloppyBootException = $FE1D14

;; Floppy boot code failed: ejects the disk and shows the error. A0 still holds what <SetVectors> left
;; (<Exceptions::LineAOrF>), not <FloppyShared>, so the command clearing the controller's interrupts goes there, not to
;; the controller; the wait that follows sets A0 for the rest.
FloppyBootFailed = $FE1D1A

;; Saves a bus or address error's extra words, its function code, address and instruction, from the stack, then goes
;; on.
;; In: a4 = where to go on
SaveFaultWords = $FE1D1C

;; Saves an exception from the stack, its status and PC, and the registers; resets the stack and the vectors; and notes
;; error 75 (the boot failed) in <DeviceError>; then goes on.
;; In: a4 = where to go on
BootCodeFailed = $FE1D2A

;; Turns both floppy drives' interrupts off, clearing interrupt mask bits $88 (command $87).
;; Out: carry = set if the controller didn't take the command; a0 = <FloppyShared>
DisableFloppyInterrupts = $FE1D46

;; The icon for a floppy boot's error and the drive's number, 1 for the upper drive, 2 for the lower.
;; Out: d1 = the number; a2 = <DisketteImage>
FloppyErrorIcon = $FE1D5C

;; Reads a floppy sector as <ReadFloppySector> does, with the boot's timeout, $C00000 polls.
ReadBootSector = $FE1D70

;; Reads a floppy sector (LBRM84, appendix C), interrupts masked: clears a pending interrupt, has the controller read
;; (RWTS command $81, read $00), waits for its interrupt, takes its error status and clears its interrupts ($CC);
;; then, without an error, copies the sector's 12-byte header (shared memory bytes $1F4 on) and 512 bytes of data
;; (bytes $200 on).
;; In: d0 = the speed; d1 = the drive, side, sector and track, a byte each from the high one; d2 = the timeout, in
;;     polls; a0 = <FloppyShared>; a1 = where the header goes; a2 = where the data goes
;; Out: carry = set if it failed; d0 = 0, the controller's error, or 39 if it timed out
;; Keeps: d1-d3, a1-a4
ReadFloppySector = $FE1D76

;; Waits for the floppy controller to take a command, its byte 0 back to 0, at most $120000 polls, polling byte 0 only
;; while DSKDIAG (the parallel port VIA's PB6, made an input) is high.
;; Out: carry = set if it timed out; a0 = <FloppyShared>
;; Keeps: d3, a3
WaitFloppyCommand = $FE1E04

;; Waits for the floppy controller's interrupt, the keyboard VIA's PB4 high.
;; In: d2 = the timeout, in polls
;; Out: carry = set if it timed out (left as it was if PB4 is already high); a3 = <KeyboardVia>
WaitFloppyInterrupt = $FE1E3E

;; Ejects the disk: clears the controller's interrupts, has it unclamp the disk (RWTS command $81, unclamp $02), waits
;; for its interrupt, $180000 polls, and clears its interrupts again.
;; In: a0 = <FloppyShared>
;; Out: carry = set if it failed
EjectFloppy = $FE1E56

;; Clears all the floppy controller's interrupts (command $85, $FF), then waits, 25 polls, for the keyboard VIA's PB4
;; to go low; whether the controller took the command isn't checked.
;; In: a0 = <FloppyShared>
;; Out: carry = set if PB4 stayed high; a3 = <KeyboardVia>
ClearFloppyInterrupts = $FE1E72

;; Clears the floppy controller's interrupts if one is pending (the keyboard VIA's PB4 high).
;; In: a0 = <FloppyShared>
ClearPendingFloppyInterrupts = $FE1E96

;; Shows <WaitImage>.
;; Out: a2 = <WaitImage>
ShowWait = $FE1EA6

;; Points the exception vectors at boot handlers while boot code starts: bus and address errors (vectors 2 and 3) at
;; one, vectors 4 to 23 and 32 to 63 (the traps and those after) at another.
;; In: a3 = the bus and address error handler; a4 = the other handler
SetBootVectors = $FE1EB0

;; Boots from the hard disk (LBRM84, section 3.0), a ProFile on the parallel port or a Lisa 2/10's built-in one:
;; shows <WaitImage> and reads block 0's 20-byte header and data to <BootLoad> (waiting up to $1200000 polls for the
;; drive to be ready, 10 retries, sparing threshold 3); then, if the header holds the boot file ID $AAAA, runs it, an
;; exception while it starts going to <HardDiskBootFault> or <HardDiskBootException>. A failed read, or a header
;; without the ID (error 84), goes to <HardDiskBootError>.
BootFromHardDisk = $FE1ECE

;; A hard disk boot's error: with no drive attached (error 80) and no boot key, restores the gray background, beeps and
;; shows the boot menu (<StartBoot>); otherwise shows <ProFileImage>, or <BuiltInDiskImage> on a Lisa 2/10, and the
;; error.
;; In: d0 = the error
HardDiskBootError = $FE1F10

;; Shows a boot error's code, then sounds three high tones, clears the top of the screen and goes to the monitor in
;; customer mode (<RomFlags> bit 0 set, bit 1 clear).
;; In: d0 = the error
ShowBootError = $FE1F3A

;; While hard disk boot code starts, a bus or address error: saves its extra words, then as <HardDiskBootException>.
HardDiskBootFault = $FE1F5E

;; While hard disk boot code starts, another exception: saves it and notes error 75 (the boot failed), then
;; <HardDiskBootFailed>.
HardDiskBootException = $FE1F66

;; Hard disk boot code failed: shows the error.
HardDiskBootFailed = $FE1F6E

;; Reads a hard disk block from a ProFile on the parallel port (LBRM84, appendix C), interrupts masked: checks one is
;; attached (error 80) and waits for it to be ready (error 81); sends the read command, then again after waiting for the
;; drive, then again after resetting it, failing after the third (the waits change D4, so the tries after a wait send
;; what is left of a wait's count as the sparing threshold); sends it once more if the status says the drive was reset
;; (status byte 3, bit 7); fails with error 83 if the status has an error bit ($C140C000); then reads the block's
;; 20-byte header and 512 bytes of data.
;; In: d1 = the block; d2 = the polls to wait for the drive to be ready; d3 = the retry count; d4 = the sparing
;;     threshold; a1 = where the header goes; a2 = where the data goes
;; Out: carry = set if it failed; d0 = 0 or the error (80 to 83, or 85); d1 = the 4 status bytes, if any is nonzero;
;;      a0 = <ParallelVia>; the status in <DeviceError> and <DeviceErrorData>
;; Keeps: d2-d7, a1-a6
ReadHardDiskBlock = $FE1F70

;; Sets the parallel port up for a hard disk: the keyboard VIA's PB5 and PB7 (CRES/, the drive's reset) high outputs;
;; on the parallel port VIA, the handshake modes, port A an input, PB2 (DEN/) low and PB3 (DR/W) and PB4 (CMD/)
;; high, outputs, and PB0 (OCD) and PB1 (BSY/) inputs.
;; Out: zero = set if a drive is attached (OCD low); d0 = 0; a0 = <ParallelVia>; a3 = <KeyboardVia>
SetUpParallelPort = $FE1FF0

;; Reads bytes from the parallel port, port A with its handshake, four at a time.
;; In: d0 = the groups of four, less 1; a0 = <ParallelVia>; a1 = where they go
;; Out: a1 = after them
ReadParallelBytes = $FE2032

;; Sends a hard disk a command, the 6 bytes at $0304 (the command and block, the retry count, the sparing threshold),
;; through <SendHardDiskCommandBytes>; then a second handshake, expecting $02, and reads the 4 status bytes into
;; <DeviceError> and <DeviceErrorData>.
;; In: d1 = the command in the high byte and the block; d3 = the retry count; d4 = the sparing threshold;
;;     a0 = <ParallelVia>
;; Out: carry = set if it failed; d0 = the error; a3 = after the status, after the command bytes, or at them if the
;;      first handshake failed
SendHardDiskCommand = $FE2048

;; The command handshake, expecting $01; then writes the 6 command bytes to port A, with its handshake. A failed
;; handshake fails it: the second try after a short wait is never reached, as D0 still holds the first one's error.
;; In: a0 = <ParallelVia>; a3 = the bytes
;; Out: carry = set if it failed; d0 = the error
;; Keeps: d2, d4
SendHardDiskCommandBytes = $FE2076

;; A handshake with the hard disk: lowers CMD/, waits for BSY/ to go low, reads the drive's response and answers $55
;; if it is the one expected, otherwise $00 (error 82), raising CMD/; then, if it was, waits for the drive to be ready.
;; In: d2 = the response expected; a0 = <ParallelVia>
;; Out: carry = set if it failed; d0 = 0, 82, or 85 for a timeout
;; Keeps: d1-d4
HardDiskHandshake = $FE20BC

;; Waits, $FFFF polls, for the hard disk's BSY/ (the parallel port VIA's PB1) to go low.
;; In: a0 = <ParallelVia>
;; Out: zero = set if it did; d0 = 85 if it timed out
WaitHardDiskBusy = $FE20FC

;; Answers the hard disk: lowers DR/W (PB3) and CMD/ (PB4), makes port A an output with the answer on it, and raises
;; CMD/.
;; In: d3 = the answer; a0 = <ParallelVia>
AnswerHardDisk = $FE210E

;; Waits, $180000 polls, for the hard disk to be ready, as <PollHardDiskReady>.
WaitHardDiskReady = $FE2122

;; Waits, $1200000 polls, for a hard disk warming up to be ready, as <PollHardDiskReady>.
WaitHardDiskWarmUp = $FE212A

;; Waits briefly, $500 polls, for the hard disk to be ready, as <PollHardDiskReady>.
CheckHardDiskReady = $FE2132

;; Waits for the hard disk's BSY/ (the parallel port VIA's PB1) to go high.
;; In: d4 = the polls; a0 = <ParallelVia>
;; Out: d0 = 85 if it timed out, otherwise as it was
PollHardDiskReady = $FE2138

;; Resets the hard disk, pulsing CRES/ (the keyboard VIA's PB7) low.
;; Out: a3 = <KeyboardVia>
ResetHardDisk = $FE2146

;; Boots from an I/O slot card (LBRM84, section 3.0): a bus error reading it is error 90, an ID that isn't bootable or
;; no card error 91; otherwise shows <WaitImage>, checks its ROM, running its status routine if its ID has one (bit 14),
;; and runs its boot code, the ROM's word 3 at <BootLoad> + 2, with D0 the boot device. An error shows <SlotCardImage>
;; with the slot's number and the error.
;; In: d0 = the boot device, 3 to 10; a1 = the slot's card
BootFromSlot = $FE215E

;; Checks a slot card's ROM (LBRM84, section 2.12): copies its words, as many as its word 1 gives plus 2 (a sum past
;; $FFF, as a word, is error 92), to $1FFFC on, so that word 2 is at <BootLoad>, where the ROM runs a status routine,
;; summing them add-then-rotate, then adds the next word, which must give 0 (error 92); then, with D4 nonzero and ID bit
;; 14 set, runs its status routine at <BootLoad>, which returns 0 or an error that goes in <DeviceErrorData> (error 93).
;; An error goes in <DeviceError>.
;; In: d1 = the card's ID; d4 = nonzero to run its status routine; a2 = the slot's card
;; Out: carry = set if it failed; d0 = the error
;; Keeps: d1-d3, a0, a1
CheckSlotRom = $FE21CC

;; Power cycling (LBRM84, appendix D), boot device 15, a pass at a time: each pass runs the power-up tests, then comes
;; here. The first pass clears power cycling's parameter memory, sets the interval to 60 minutes and sets the clock to
;; day 1, 00:00:00. Each pass then toggles the interval between 60 and 3 minutes if the mouse button was down
;; (<RomFlags> bit 2), every 2 minutes tests the floppy drive, shows the interval, counts the pass and shows the run
;; time, and waits about 5 seconds. Before the interval is up, it restarts for the next pass, keeping power cycling as
;; the boot device and waiting first for a hard disk attached to warm up; then it powers the Lisa off, the COPS's alarm
;; set to power it on again after the interval. The clock failing is error 61 (setting it) or 62 (the alarm), shown with
;; <IoBoardImage>; the floppy controller timing out notes a floppy error in the power-up status and reports the results.
PowerCycle = $FE223A

;; Sends nibbles to the clock, in set mode, each as a COPS command $1n, from D1's high nibble down.
;; In: d1 = the nibbles; d2 = how many
;; Out: carry = set if the COPS didn't take one; d1 = rotated past them
SendClockNibbles = $FE2466

;; Reads tracks of a floppy disk, a sector each, one track after another: enables both drives' interrupts (command
;; $86, $88), then for each has the controller read (RWTS command $81, read $00), waits $C00000 polls for its
;; interrupt, takes its error status and clears its interrupts.
;; In: d1 = the drive, side, sector and first track, a byte each from the high one; d4 = the tracks;
;;     a0 = <FloppyShared>; a3 = <KeyboardVia>
;; Out: carry = set if it failed; d0 = the controller's error, 39 if it timed out, or as it was if the controller
;;      didn't take the interrupt command; d1 = the track that failed, or past the last track
TestFloppyTracks = $FE247E

;; Shows <TimeText> and the run time from the clock: the day's last digit, then hours, minutes and seconds; saving the
;; clock in <ParameterLastClock>.
;; In: d5 = the scan line above the characters' cells
;; Out: d5 = 10 lines lower; d6 = 12
ShowRunTime = $FE24CA

;; Shows <FloppyErrorCountText> and power cycling's count of floppy errors, in hexadecimal.
;; In: d5 = the scan line above the characters' cells
;; Out: d5 = 10 lines lower; d6 = 12
;; Keeps: d0, d1, a3
ShowFloppyErrorCount = $FE2510

;; The monitor's entry for other software (LBRM84, section 5.0 and appendix C): saves the registers, clears the
;; power-up status and the ROM's flags, and enters the monitor without the Continue button (<RomFlags> bit 1).
;; In: d0 = an error code to show, its low word, or 0; a2 = an icon to show, or 0; a3 = a message to show, or 0
Monitor = $FE2534

;; The monitor (LBRM84, section 4.0), with the registers saved: turns the floppy controller's interrupts off, resets
;; the COPS, turns the mouse on with its pointer at the screen's middle, then draws the customer mode's alert box with
;; the icon, the error code and the message, and enters the customer mode.
;; In: d0 = an error code to show, its low word, or 0; a2 = an icon to show, or 0; a3 = a message to show, or 0
EnterMonitor = $FE2544

;; The monitor's customer mode (LBRM84, section 4.1): masks interrupts, sets the vectors, and offers the alert's
;; buttons as the menu's items: <Restart> (Apple-1) unless <RomFlags> bit 0 is set; Continue (Apple-2)
;; unless bit 1 is, or a fatal error is in the power-up status (a bit in $001E3FFA) or the memory test found an error
;; in the boot area (the second 128K); and Startup From... (Apple-3). Then waits for a choice, with Apple needed for
;; a key (bit 5); Startup From... goes to the boot menu.
CustomerMode = $FE259C

;; Restarts the power-up tests from the start, in setup mode, with the power-up status cleared: the jump table's first
;; entry, and the customer mode's Restart button.
Restart = $FE2652

;; The customer mode's other choices. Continue (Apple-2), when offered, redraws the desktop, keeps only the boot key,
;; menu key and warm start bits of the status, and goes on from the power-up status: an MMU error (bit 0) goes on at
;; the parallel VIA's test; with none of bits 0 to 19 and 23 it boots; otherwise, under the testing alert with the
;; mouse off ($70), a video error (bit 2) goes on at the parity logic's test, bits 7 to 14 (of which only the clock's
;; can be set with Continue offered) at the I/O slots', bits 15 and 16 (the serial ports) at the floppy controller's,
;; and any other (such as the keyboard disconnected) at the I/O board's. Apple-S enters the service mode; anything
;; else beeps.
;; In: d0 = the choice
ContinueTests = $FE265E

;; Fills the screen, 32,760 bytes from <ScreenBase>, with a long word.
;; In: d0 = the long word
;; Out: a0 = after the screen
FillScreen = $FE26F2

;; Waits for a key, or the mouse button, to go down.
;; Out: d0 = the key's code
WaitKeyDown = $FE2702

;; Beeps for a choice or an input the monitor doesn't take.
ErrorBeep = $FE270C

;; The character a key gives, from <KeyCharacters>.
;; In: d0 = the key's code, up or down
;; Out: d0 = the character, in the low byte, 0 for a key that gives none; or 2 for a code whose low 7 bits are below $20
;; Keeps: d1, a0
KeyCharacter = $FE271A

;; The monitor's service mode (LBRM84, section 4.2), from the customer mode's Apple-S: the service mode's window and
;; the options menu, then each choice by its key or the mouse.
ServiceMode = $FE273C

;; Shows the service mode's options menu: <OptionsText>'s pull-down menu with <OptionTexts>, its items keyed by
;; <OptionKeys>.
ShowOptions = $FE27A0

;; Draws a pull-down menu: clears the menu bar, the top 16 lines, draws the menu's box below it and its title at the
;; bar's left, inverted; notes a menu in <RomFlags> bit 7, which highlighting an item follows.
;; In: d0 = the box's width, in bytes; d1 = its height, in lines, less 2; a3 = the title
;; Keeps: d0, d1
PullDownMenu = $FE27D0

;; Draws the service mode's window, titled <ServiceModeText>, and starts its output at its top line.
ShowServiceWindow = $FE2814

;; The service mode's Display Mem option (LBRM84, section 4.2.1): asks for an address, rounded down to even, and a
;; count of bytes, 4 hex digits after a space or after <CountPrompt>, 16 if none; then shows 16 bytes a line, the
;; address and eight words, until the count is used. An empty address ends it.
DisplayMemory = $FE2836

;; The service mode's Set Memory option (LBRM84, section 4.2.2): asks for an address, then values of up to 8 hex digits
;; after a space or after <DataPrompt>, each written to the next address: a byte for up to 2 digits, a word for up to
;; 4 and a long word for more, the address first rounded down to even for those.
SetMemory = $FE28A2

;; The service mode's Call Program option (LBRM84, section 4.2.3): asks for an address, rounded down to even, loads
;; D0-D7 and A0-A5 from <SavedRegisters> and calls it, with A6 the address; then saves the registers there again.
CallProgram = $FE2908

;; The service mode's Loop On Test option (LBRM84, section 4.2.4): lists <TestMenuText> and asks for one hex digit, 1
;; to C; then shows the testing alert with the icon of the board under test (tests 1 to 4 the processor board's, 5 to
;; 10 the I/O board's, 11 memory's, 12 the slots'), notes the tests looping and goes to the test through
;; <LoopTests>.
LoopOnTest = $FE2934

;; Loops on the MMU test, from the service mode's loop-on-test option: enters setup mode for it.
LoopMmuTest = $FE29C0

;; Loops on the memory test, from the service mode's loop-on-test option: first sets parameter memory's option for
;; the extended memory test and its boot device to 2, the ProFile, with a new checksum.
LoopMemoryTest = $FE29CA

;; The tests the service mode's loop-on-test option runs, in the order <TestMenuText> numbers them, 1 to C.
LoopTests = $FE29DC

;; The service mode's Adjust Video option (LBRM84, section 4.2.5): a crosshatch of white lines on black, lines 0 and
;; every 28 from 27 to 363, and pixels 0 and every 45 from 44 to 719, so on all four edges; until a key or the mouse
;; button goes down.
AdjustVideo = $FE29F4

;; Clears a line of the screen, 90 bytes.
;; In: d0 = the line
;; Keeps: d0, d1, a0
ClearScreenLine = $FE2A26

;; Clears a column of pixels down the screen, 364 lines.
;; In: d0 = the pixel's column
;; Keeps: d0-d3, a0
ClearScreenColumn = $FE2A40

;; The service mode's Power Cycle option (LBRM84, section 4.2.6): redraws the desktop and starts power cycling at
;; its first pass.
ServicePowerCycle = $FE2A6C

;; Answers input the service mode doesn't take: beeps, shows <WhatPrompt> and goes back to the options menu.
What = $FE2A74

;; Ends a service mode option: clears the dialog box, then shows the options menu again and waits for the next.
OptionDone = $FE2A82

;; Asks for input: draws the dialog box, shows a prompt in it below scan line 24, at column 24, and reads a line after
;; it.
;; In: a3 = the prompt
;; Out: d3 = the characters read; a0 = <InputLine>; a1 = after the characters
;; Keeps: d5, d6, a2
Prompt = $FE2A92

;; Reads a line from the keyboard into <InputLine>, showing it as it is typed, up to Return: Backspace takes back the
;; last character; a 49th character beeps instead.
;; In: d5 = the scan line the line shows at; d6 = its byte column
;; Out: d3 = the characters read; a0 = <InputLine>; a1 = after the characters
ReadLine = $FE2ABA

;; Scrolls the service mode's window's text up a line of text, 10 scan lines: 270 lines of 66 bytes from column 24,
;; each from 10 lines below, from below scan line 72 on.
;; Out: d5 = 332, the window's last line of text; d6 = 24, its first column
;; Keeps: d0-d2, a0
ScrollServiceWindow = $FE2B08

;; Moves the service mode's output to the start of its next line, scrolling the window at its bottom.
;; Out: d5 = the line, in <OutputLine>; d6 = 24, in <OutputColumn>
NewLine = $FE2B50

;; Moves back a column, but not before <InputColumn>.
;; In: d6 = the column
;; Out: d6 = the column before, or <InputColumn>
BackColumn = $FE2B6C

;; Erases the character at the column, drawing a space there, and stays at it.
;; In: d5 = the scan line; d6 = the column
;; Out: d0 = a space
EraseCharacter = $FE2B7A

;; Stores a character in <InputLine>, unless it is full.
;; In: d0 = the character; a1 = where it goes
;; Out: a1 = after it
StoreCharacter = $FE2B86

;; Takes the next character of the line read.
;; In: a0 = the next character; a1 = after the last
;; Out: carry = set at the end; d0 = the character; a0 = after it
NextCharacter = $FE2B96

;; Asks for an address, with <AddressPrompt>: up to 8 hex digits.
;; Out: carry = set if the input isn't hex; d2 = the address; d3 = its digits, 0 for none; a0 = after them, at a space
;;      if one ends them; a1 = after the line
AskAddress = $FE2BA4

;; Reads a hex number from the line read, up to a space, the line's end or a number of digits; a space it leaves next.
;; In: d1 = the most digits; a0 = the next character; a1 = after the last
;; Out: carry = set for a character neither a digit, A to F, nor a space; d2 = the number; d3 = its digits; a0 = after
;;      them
ParseHex = $FE2BB2

;; The value of a hex digit, 0 to 9 or A to F.
;; In: d0 = the digit
;; Out: d0 = its value
HexDigitValue = $FE2BF4

;; Draws the dialog box and shows a message in it, below scan line 24, at column 24.
;; In: a3 = the message
;; Keeps: d0, d5, d6
ShowDialogMessage = $FE2C0A

;; Clears the dialog box: paints the desktop's gray over lines 17 to 40, under the menu bar.
ClearDialog = $FE2C28

;; Waits for a choice from the keyboard or the mouse, following the mouse with the pointer: a key down, with Apple
;; held if <RomFlags> bit 5 says so, toggles the highlight of the menu's item with the key's code as its ID, if any,
;; and is the choice; the mouse button down on an item highlights it, and up on it chooses it, the highlight
;; following the pointer while the button is held. <RomFlags> bit 3 notes Apple held and bit 4 the mouse button.
;; Out: d0 = the item's ID (bit 15 as <ItemAtPointer> gives it) or the key's code, the low byte the code; carry =
;;      clear: a COPS failure's error, 52 or 53, is skipped like a key up's code
WaitForChoice = $FE2C46

;; Reads the next key's code from the COPS, or stops after a mouse move or a COPS failure: a mouse move ($00, then X
;; and Y) moves the pointer's place; after a reset code ($80), a keyboard ID ($00-$DF) goes in <KeyboardId>, the
;; clock's reading ($E0-$EF and five bytes) in <ClockData>, the power switch ($FB) turns the power off, and the COPS
;; failing ($FE the I/O board's, $FF the keyboard's) is an error; other reset codes are skipped.
;; Out: d0 = the key's code, up or down, or 0 after a mouse move, or the error, 52 or 53; carry = set for the error,
;;      and for a key up's code too ($01 to $7F)
ReadInputCode = $FE2D38

;; Waits for a byte from the COPS, the keyboard VIA's CA1 flag, and reads it from port A.
;; Out: d0 = the byte
;; Keeps: a0
ReadCopsByte = $FE2DBE

;; The power switch was pressed: unless the floppy controller failed (<StatusBit::FLOPPY_ERROR>), turns both drives'
;; interrupts on, ejects the upper and the lower drive's disks and sets the controller looping in its ROM (command
;; $89); then turns the contrast off, waits 250,000 loops of <Delay> and has the COPS turn the power off ($21). If the
;; power stays on, beeps and reports error 52, the I/O board's COPS, with the I/O board's icon.
SwitchPowerOff = $FE2DD8

;; Turns both floppy drives' interrupts on, setting interrupt mask bits $88 (command $86), and makes the keyboard
;; VIA's PB4, the controller's interrupt, an input.
;; In: a0 = <FloppyShared>
;; Out: carry = set if the controller didn't take the command; a3 = <KeyboardVia>
EnableFloppyInterrupts = $FE2E2A

;; Finds the menu's item under the pointer, highlighting it if it isn't; a highlighted item the pointer is outside of
;; is toggled off as it is passed, and after an item it highlights, the next highlighted one is.
;; Out: d0 = the item's ID as it was before, bit 15 set if it was already highlighted, 0 with the zero flag set for
;;      none
;; Keeps: d1-d7, a0
ItemAtPointer = $FE2E46

;; Toggles the highlight of the menu's item whose ID's low byte is a key's code, if there is one.
;; In: d0 = the key's code
;; Keeps: d0-d6, a0
HighlightKey = $FE2EA2

;; Toggles a menu item's highlight, bit 15 of its ID, and inverts its box, a line lower and shorter in a menu
;; (<RomFlags> bit 7); then redraws a button's outline (bit 6) or a menu's sides, which the inverting crossed, with the
;; pointer hidden meanwhile.
;; In: d2 = the box's left, d3 its top, d4 its right and d5 its bottom, in pixels; a0 = after the item's entry
;; Keeps: d0-d4, a1
ToggleItem = $FE2EC2

;; Moves the pointer's place by the mouse's last move: a slow move, X and Y together no more than <MouseFastMove>,
;; moves it X across and 5/8 of Y down; a faster one 3/2 of X across and Y down; kept on the screen, 0 to 720 across
;; and 0 to 364 down.
;; Out: d0 = the new <PointerX>, also in <MouseX>; <PointerY> and <MouseY> the new Y
;; Keeps: d1-d5
MovePointer = $FE2F2A

;; Puts the mouse's place at the screen's middle, 360 across and 182 down, sets <MouseFastMove> to 8, and turns the
;; mouse on, a move each 16 milliseconds at most (COPS command $7C).
CenterMouse = $FE2FB2

;; Sets up the pointer: its hot spot at its top left, 16 lines high, at the screen's middle; then centers the mouse.
ResetPointer = $FE2FCC

;; Hides the pointer: puts back the screen under it from <PointerSave>.
;; Keeps: d0, d1, a0, a1
HidePointer = $FE2FEA

;; Draws the pointer, <Pointer> as its own mask, its hot spot at <PointerX> and <PointerY>, clipped at the screen's
;; edges: first saves the screen under it, a long word a line, in <PointerSave>, and where in <PointerSaveX>,
;; <PointerSaveY>, <PointerSaveLines> and <PointerSaveAddress>, for <HidePointer>.
;; Keeps: d0-d5, a0-a3
ShowPointer = $FE300E

;; Clears the screen's first 363 lines and draws the desktop.
ShowDesktop = $FE30D6

;; Draws the desktop: a black line under the menu bar, line 16, and gray from line 17 to the screen's end.
DrawDesktop = $FE30DA

;; Fills lines with gray, alternate pixels set, each line the other way round from the one above.
;; In: d0 = 90, a line's bytes, which is also the step to the next line; a5 = the offset, from <ScreenBase>, to stop
;;     at; a6 = the first line's offset from <ScreenBase>
FillGray = $FE30EE

;; Fills the screen's first 363 lines with a word.
;; In: d2 = the word
FillScreenTop = $FE3108

;; Clears the menu bar, the screen's first 16 lines.
;; Keeps: d0-d2, a1
ClearMenuBar = $FE3114

;; Fills a box with a word, as <DrawBox> does.
FillBox = $FE3128

;; Inverts a box with a word, as <DrawBox> does.
InvertBox = $FE312E

;; Stores or exclusive-ors a word into each word of a box, the routine at A4 doing it; at AtAddress, A1 is the box's
;; address instead of its offset.
;; In: d0 = the box's width in bytes, even; d1 = its height in lines; d2 = the word; a1 = its top left's offset from
;;     <ScreenBase>; a4 = Store or Invert
;; Out: a1 = the address of the line below the box, at its left; d1 = 0; d3 = 90 less the width
;; Keeps: d0, d2, a2
DrawBox = $FE3132

;; Draws the alert box, setting the place for its text.
;; Out: d5 = 89, the text's line; d6 = 12, its column
StartAlert = $FE3164

;; Draws the alert box: 78 bytes wide and 164 lines high, at line 49, column 6, with a shadow.
;; Keeps: d0-d1, a1
DrawAlertBox = $FE3168

;; Draws the testing alert box, 70 bytes wide and 84 lines high at line 49, column 10, with "testing..." in the
;; keyboard's language and the processor board's, the I/O board's, the memory's and the I/O slots' icons.
;; Keeps: d0-d1, a1
ShowTestingAlert = $FE3180

;; Draws the dialog box: 66 bytes wide and 20 lines high, at line 20, column 22, with a shadow.
;; Keeps: d0-d1, a1
DrawDialogBox = $FE31B2

;; Draws a window: a box with a shadow, a black line 16 lines down under its title bar, and its title.
;; In: d0 = its width in bytes, even; d1 = its height in lines; a1 = its top left's offset from <ScreenBase>;
;;     a3 = its title
;; Keeps: d0-d1, a1
DrawWindow = $FE31C6

;; Clears a box and draws its outline, one pixel wide, with a shadow along its right and below it.
;; In: d0 = its width in bytes, even; d1 = its height in lines; a1 = its top left's offset from <ScreenBase>
;; Keeps: d0-d4, a1-a4
DrawShadowBox = $FE31E6

;; Stores a word into a column of lines.
;; In: d0 = the first word's offset from A1; d1 = the lines, at least 1; d2 = the word; a1 = an address
;; Out: d0 = the last word's offset from A1; d1 = 0
FillColumnWords = $FE325A

;; Sets a bit in a column of lines.
;; In: d0 = the first byte's offset from A1; d1 = the lines, at least 1; d2 = the bit, 7 the leftmost pixel;
;;     a1 = an address
;; Out: d0 = the last byte's offset from A1; d1 = 0
SetColumnBits = $FE326A

;; Draws an alert's button, 80 by 28 pixels, with Apple and the key's character in its middle and its label at A2,
;; and adds it to <MenuItems>, its ID the key's code.
;; In: d0 = the key's code; d1 = nonzero to follow the label with an ellipsis; a1 = the button's top left's offset
;;     from <ScreenBase>; a2 = the label's; a3 = the label, in the languages <ShowLocalized> takes
;; Keeps: d1
AddButton = $FE327A

;; Draws a button's outline, its right side in the byte after it, and sets <ButtonCorner>.
;; In: d0 = its width in bytes, even; d1 = its height in lines; a1 = its top left's offset from <ScreenBase>
;; Keeps: d0-d4, a1-a3
DrawButton = $FE32F8

;; Draws a menu's left and right sides, the outer pixels of its first and last bytes.
;; In: d0 = its width in bytes; d1 = its height in lines; a1 = its top left's offset from <ScreenBase>
;; Keeps: d0-d1, a1
DrawMenuSides = $FE3342

;; Draws a menu's items' texts, 11 lines apart, and adds the items to <MenuItems>, each with its bottom 11 lines below
;; its top; the entries are written from the list's first, so the list should be empty.
;; In: d0 = the items' width in bytes; d4 = how many; a1 = the first item's top left's offset from <ScreenBase>;
;;     a2 = its text's; a3 = the texts, each ending in a zero; a4 = the items' IDs, a byte each
;; Out: a3, a4 = after them
;; Keeps: d0-d3, a0
AddMenuItems = $FE336A

;; Draws a window's title, centered four lines down, and inverts the title bar around it, 15 lines high.
;; In: d0 = the window's width in bytes; a1 = its top left's offset from <ScreenBase>; a3 = the title
;; Keeps: d0-d6, a0-a6
ShowTitle = $FE33B8

;; Finds the line and the column of an offset from <ScreenBase>.
;; In: a1 = the offset
;; Out: d5 = the line; d6 = the column, in bytes
;; Keeps: d2
PlaceOf = $FE3406

;; Measures a text.
;; In: a3 = the text, ending in a zero
;; Out: d2, a2 = its length plus 1
TextLength = $FE3418

;; Draws an uncompressed icon: 32 lines of 6 bytes.
;; In: a2 = the icon; a6 = the address of its top left
;; Out: a2 = after the icon; d6 = 1 more
DrawIcon = $FE3424

;; Draws a bitmap, rows of bytes.
;; In: d0 = the bytes in a row, less 1; d1 = the rows, less 1; a2 = the bitmap; a6 = the address of its top left
;; Out: a2 = after the bitmap; d1 = -1; d6 = 1 more, the next character's column
;; Keeps: d0, d2-d4, a6
DrawBitmap = $FE342C

;; Draws the alert box with an icon, crossed out from a line above the icon's top, and a number on it.
;; In: d1 = the number, 1, 2 or 3; a2 = the icon, its top bit set if uncompressed
ShowNumberedIcon = $FE3450

;; Draws a small number on an icon, at a place that depends on the icon; on a Lisa 2 (<SystemType>), only on the
;; slot card's and the memory board's.
;; In: d1 = the number, 1, 2 or any other for 3; a2 = the icon; a5 = the offset from <ScreenBase> the number's place
;;     is measured from: the alert's callers pass the line above the icon's top left, the boot menu its top left
;; Keeps: d0
ShowIconNumber = $FE3464

;; Draws the alert box with a compressed icon, crossed out.
;; In: a2 = the icon
ShowCrossedIcon = $FE34DA

;; Crosses out an icon, drawing <CheckMarkImage> and <CrossImage> over it.
;; In: a5 = the address of its top left
CrossIcon = $FE34EC

;; Draws a compressed icon over another: decompresses it to the 6 bytes to the right, ors it in and clears them.
;; In: a2 = the icon to draw; a5 = the address of the other's top left
;; Keeps: d0-d3, a2, a5-a6
OverlayIcon = $FE34FA

;; Draws the alert box with an icon, at line 116, column 16.
;; In: a2 = the icon, its top bit set if uncompressed
;; Out: a6 = the address of its top left, or of its last line for a compressed icon
;; Keeps: d0-d1, a2
ShowAlertIcon = $FE352C

;; Draws the alert box with a compressed icon and <QuestionMarkImage> to its right.
;; In: a2 = the icon
;; Out: a5 = the address of the icon's top left
ShowQuestionedIcon = $FE3556

;; Inverts an icon's place, 6 bytes wide and 32 lines high.
;; In: a1 = its top left's offset from <ScreenBase>
;; Keeps: d0-d2
InvertIcon = $FE3574

;; Draws the test screen's processor board icon.
ShowProcessorIcon = $FE3588

;; Draws the test screen's memory icon.
ShowMemoryIcon = $FE3592

;; Draws the test screen's I/O board icon.
ShowIoBoardIcon = $FE359C

;; Draws the test screen's I/O slots icon.
ShowSlotsIcon = $FE35A6

;; Draws a compressed icon.
;; In: a2 = the icon; a6 = its top left's offset from <ScreenBase>
ShowTestIcon = $FE35AE

;; Draws the test screen's processor board icon with a check mark, the test passed.
CheckProcessorIcon = $FE35B6

;; Draws the test screen's memory icon with a check mark, the test passed.
CheckMemoryIcon = $FE35BE

;; Draws the test screen's I/O board icon with a check mark, the test passed.
CheckIoBoardIcon = $FE35C6

;; Draws the test screen's I/O slots icon with a check mark, the test passed.
CheckSlotsIcon = $FE35CE

;; Draws <CheckMarkImage> over an icon.
;; In: a5 = the icon's top left's offset from <ScreenBase>
CheckTestIcon = $FE35D4

;; Draws a compressed icon, 32 lines of 6 bytes: 24 flag bytes, each followed by the bytes its clear bits take. Each
;; flag byte gives 8 of the icon's bytes, the lowest bit first: a set bit is a zero byte, a clear one the next unused
;; byte after its flag byte; then each line is exclusive-ored with the one above.
;; In: a2 = the icon; a6 = the address of its top left
;; Out: a6 = the address of its last line
;; Keeps: d0-d2, a0, a2
DecompressIcon = $FE35E2

;; Draws a text in the keyboard's language (<KeyboardId>): the text's English, French and German, one after another,
;; English for no keyboard ID and, the ID's low 6 bits, for $00-$0F, $2F and $30-$3F other than $3D; French for $2D
;; and $27; German for $2E and $26; all three for the rest, on three lines from the line above, or on one with slashes
;; between in a menu (<RomFlags> bit 7). <OptionsText> is always in English.
;; In: d1 = nonzero to follow the text with an ellipsis, each of the three on three lines but only the last in a menu;
;;     d5 = the line; d6 = the column; a3 = the text
;; Keeps: d0, d2
ShowLocalized = $FE3634

;; Draws a text, with an ellipsis after it if D1 isn't 0.
;; In: d1 = nonzero for the ellipsis; d5 = the line; d6 = the column; a3 = the text, ending in a zero
;; Out: a3 = after the text
;; Keeps: d5-d6
ShowTextEllipsis = $FE36B8

;; Draws a text and a slash after it.
;; In: d5 = the line; d6 = the column; a3 = the text, ending in a zero
ShowTextSlash = $FE36D2

;; Draws a message to the right of the alert's icon, at line 126, column 24. A carriage return goes to column 126, as
;; the column is set from D5, the line, not D6.
;; In: a3 = the message, ending in a zero
;; Keeps: d4-d6
ShowMessage = $FE36DA

;; Draws a message at a row of text, with the font's characters (LBRM84, section 5.0).
;; In: d4 = the column a carriage return goes to; d5 = the row, 10 lines each; d6 = the column; a3 = the message,
;;     ending in a zero
;; Out: d5 = the line, not the row, the message ends on; d6 = the column after it
DisplayMessage = $FE36EE

;; Draws a text and moves to the next line of text, at column 1.
;; In: d5 = the line; d6 = the column; a3 = the text, ending in a zero
;; Out: d5 = 10 more; d6 = 1
ShowTextLine = $FE36F6

;; Draws a text with <ShowCharacter>, scrolling the service mode's window before a character below line 332.
;; In: d4 = the column a carriage return goes to; d5 = the line; d6 = the column; a3 = the text, ending in a zero
;; Out: a3 = after the text
;; Keeps: d0
ShowText = $FE3700

;; Finds the address of a line's column, a line below the line given; at From, adds it to A6 instead.
;; In: d5 = the line; d6 = the column, in bytes
;; Out: a6 = the address
;; Keeps: d0
ScreenAddress = $FE371A

;; Draws a character, 8 by 6 pixels, from line D5 plus 2, clearing the line above and the second below: <AppleGlyph>
;; for a zero, the <Font>'s space, minus to nine and capital letters, <QuestionMark>, and <InvertedQuestionMark>
;; for the rest; the top bit is ignored. A carriage return moves to the next line of text instead.
;; In: d0 = the character; d4 = the column a carriage return goes to; d5 = the line; d6 = the column
;; Out: d6 = 1 more, or for a carriage return d5 = 10 more and d6 = D4
;; Keeps: d0-d1, a2, a6
ShowCharacter = $FE373A

;; The font the ROM draws text with: space, minus, period, slash, the digits and the capital letters, each six
;; rows of eight pixels, the leftmost pixel in bit 7.
Font = $FE37BA

;; A question mark, in the font's shape, for the monitor's prompts.
QuestionMark = $FE38AA

;; The question mark, inverted, which the ROM draws for a character the font doesn't have.
InvertedQuestionMark = $FE38B0

;; An Apple.
AppleGlyph = $FE38B6

;; The character each key gives, by the key's code less $20.
KeyCharacters = $FE38BC

;; The mouse pointer: sixteen rows of sixteen pixels. The ROM draws it as its own mask, so it is solid.
Pointer = $FE391C

;; A small one, five rows of four pixels.
SmallOne = $FE393C

;; A small two, five rows of four pixels.
SmallTwo = $FE3941

;; A small three, five rows of four pixels.
SmallThree = $FE3946

;; The I/O board's icon.
IoBoardImage = $FE394B

;; The processor board's icon.
ProcessorBoardImage = $FE398B

;; A memory board's icon, which the results number with the board.
MemoryBoardImage = $FE39CE

;; An I/O slot card's icon, which the results number with the slot.
SlotCardImage = $FE3A14

;; The wait icon, an hourglass, shown while the ROM boots or waits for a hard disk.
WaitImage = $FE3A3D

;; A ProFile's icon, for the boot menu and its boot errors.
ProFileImage = $FE3A9F

;; A Lisa 2/10's built-in hard disk's icon, for the boot menu and its boot errors.
BuiltInDiskImage = $FE3ADA

;; A floppy drive's icon, for the boot menu.
FloppyImage = $FE3B1E

;; The icon asking for a diskette: one going into a drive.
InsertDisketteImage = $FE3B56

;; The keyboard's icon.
KeyboardImage = $FE3BA5

;; The mouse's icon.
MouseImage = $FE3C2B

;; A question mark, which <ShowQuestionedIcon> draws to the right of an icon.
QuestionMarkImage = $FE3C65

;; A check mark, which marks a test's icon passed and, with <CrossImage>, crosses out an icon.
CheckMarkImage = $FE3C88

;; A stroke from the top left to the bottom right, which with <CheckMarkImage> crosses out an icon.
CrossImage = $FE3CD6

;; A diskette's icon, for floppy boot errors (LBRM84, appendix A).
DisketteImage = $FE3D1E

;; The whole Lisa, its screen, disk drives and keyboard: the icon the results show for an unexpected exception.
SystemImage = $FE3D54

;; Before the interval, in power cycling.
PowerCyclingText = $FE3DCE

;; Before the run time, in power cycling.
TimeText = $FE3DE0

;; The floppy drive test's title.
DriveTestText = $FE3DE9

;; Before the count of power cycling's passes.
LoopCountText = $FE3DF4

;; The parameter memory bus error's message.
ParameterMemoryErrorText = $FE3E03

;; The floppy drive test's failure.
FloppyTestFailedText = $FE3E10

;; Before the floppy drive test's count of errors.
FloppyErrorCountText = $FE3E23

;; The word for testing in English, French and German.
TestingText = $FE3E3A

;; The restart button's label in English, French and German.
RestartText = $FE3E58

;; The continue button's label in English, French and German.
ContinueText = $FE3E78

;; The startup menu's title and its button's label in English, French and German.
StartupFromText = $FE3E98

;; Three periods.
Ellipsis = $FE3EBD

;; The service mode menu's title.
OptionsText = $FE3EC1

;; The service mode menu: each option and its key.
OptionTexts = $FE3EC9

;; The codes of the keys 1 to 7, which pick <OptionTexts>.
OptionKeys = $FE3F39

;; The tests the service mode's loop-on-test option offers, a line each.
TestMenuText = $FE3F40

;; The monitor's prompt for address.
AddressPrompt = $FE3FBB

;; The monitor's prompt for data.
DataPrompt = $FE3FC5

;; The monitor's prompt for count.
CountPrompt = $FE3FCC

;; The monitor's prompt for test.
TestPrompt = $FE3FD4

;; The service mode's answer to input it doesn't take, from <What>.
WhatPrompt = $FE3FDB

;; The ROM's ID: the copyright year and owner, the version and the revision.
RomId = $FE3FF4

;; The ROM's revision letter, which the screen shows.
RomRevision = $FE3FFD

;; The word that makes the ROM's checksum 0.
Checksum = $FE3FFE

;; Segment 127's limit register: segment 127 ($FE0000) maps special I/O space, the ROM and the MMU registers.
SpecialSegmentLimit = $FE8000

;; Segment 127's origin register.
SpecialSegmentOrigin = $FE8008

