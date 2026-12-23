; retrocore: style=strict
;; The Macintosh Plus's hardware, as its ROM reaches it, and the 128K's and 512K's
;;
;; The base addresses of the VIA, the IWM and the SCC and the offsets of their registers, from *Inside Macintosh*,
;; Volume III (INSIDEMAC3), chapter 2. Each chip is on one half of the data bus and decodes only a few address lines, so
;; its registers are 512 bytes (the VIA and the IWM) or 2 bytes (the SCC) apart, at even or at odd addresses. The
;; debugger's variables at the top of memory are only the Plus's.

; The VIA, a 6522, on the high half of the bus: the even addresses.

;; The VIA's first register. <ViaAddress> holds this address while the system runs.
;; Also: vBase (INSIDEMAC3)
ViaBase = $EFE1FE

;; The VIA's registers, as offsets from <ViaBase>.
.enum Via
    ;; Port B: the clock chip, the mouse's button and direction lines, and the sound switch (<PortB>).
    ;; Also: vBufB (INSIDEMAC3)
    BUFFER_B = 0
    ;; Which lines of port B the VIA drives, a 1 for each.
    ;; Also: vDirB (INSIDEMAC3)
    DIRECTION_B = $0400
    ;; Which lines of port A the VIA drives, a 1 for each.
    ;; Also: vDirA (INSIDEMAC3)
    DIRECTION_A = $0600
    ;; Timer 1's count, the low byte.
    ;; Also: vT1C (INSIDEMAC3)
    TIMER_1_LOW = $0800
    ;; Timer 1's count, the high byte. Writing it starts the timer.
    ;; Also: vT1CH (INSIDEMAC3)
    TIMER_1_HIGH = $0A00
    ;; Timer 2's count, the low byte. What is written waits until the high byte is written.
    ;; Also: vT2C (INSIDEMAC3)
    TIMER_2_LOW = $1000
    ;; Timer 2's count, the high byte. Writing it starts the timer.
    ;; Also: vT2CH (INSIDEMAC3)
    TIMER_2_HIGH = $1200
    ;; The shift register, which has the keyboard's data.
    ;; Also: vSR (INSIDEMAC3)
    SHIFT = $1400
    ;; The auxiliary control register, which sets what the shift register and the timers do.
    ;; Also: vACR (INSIDEMAC3)
    AUXILIARY_CONTROL = $1600
    ;; The peripheral control register, which sets the edges that the interrupt lines answer to.
    ;; Also: vPCR (INSIDEMAC3)
    PERIPHERAL_CONTROL = $1800
    ;; The interrupt flags. Writing a 1 clears a flag.
    ;; Also: vIFR (INSIDEMAC3)
    INTERRUPT_FLAGS = $1A00
    ;; The interrupt enables. Bit 7 of what is written says whether its other 1 bits enable or disable.
    ;; Also: vIER (INSIDEMAC3)
    INTERRUPT_ENABLE = $1C00
    ;; Port A: the sound's volume and buffer, the ROM's overlay, the drives' SEL line and the screen's buffer
    ;; (<PortA>).
    ;; Also: vBufA (INSIDEMAC3)
    BUFFER_A = $1E00
.endenum

;; Port A's bits.
.enum PortA
    ;; The sound's volume, 0 to 7.
    ;; Also: vSound (INSIDEMAC3)
    VOLUME_MASK = 7
    ;; 0 plays the alternate sound buffer, 1 the main one.
    ;; Also: vSndPg2 (INSIDEMAC3)
    SOUND_PAGE_BIT = 3
    ;; 1 puts the ROM at address 0, for the 68000's reset vectors.
    ;; Also: vOverlay (INSIDEMAC3)
    OVERLAY_BIT = 4
    ;; The disk drives' SEL line.
    ;; Also: vHeadSel (INSIDEMAC3)
    HEAD_SELECT_BIT = 5
    ;; 0 shows the alternate screen buffer, 1 the main one.
    ;; Also: vPage2 (INSIDEMAC3)
    SCREEN_PAGE_BIT = 6
    ;; The lines the VIA drives: all but bit 7, the SCC's request line.
    ;; Also: vAOut (INSIDEMAC3)
    OUTPUTS = $7F
.endenum

;; Port B's bits.
.enum PortB
    ;; The clock chip's data line.
    ;; Also: rTCData (INSIDEMAC3)
    CLOCK_DATA_BIT = 0
    ;; The clock chip's shift clock.
    ;; Also: rTCClk (INSIDEMAC3)
    CLOCK_SHIFT_BIT = 1
    ;; 0 selects the clock chip.
    ;; Also: rTCEnb (INSIDEMAC3)
    CLOCK_ENABLE_BIT = 2
    ;; 0 while the mouse's button is down.
    ;; Also: vSW (INSIDEMAC3)
    MOUSE_BUTTON_BIT = 3
    ;; The mouse's second line for its movement across.
    ;; Also: vX2 (INSIDEMAC3)
    MOUSE_X2_BIT = 4
    ;; The mouse's second line for its movement down and up.
    ;; Also: vY2 (INSIDEMAC3)
    MOUSE_Y2_BIT = 5
    ;; 0 while the sound is on.
    ;; Also: vSndEnb (INSIDEMAC3)
    SOUND_OFF_BIT = 7
    ;; The lines the VIA drives: the clock chip's three and the sound switch.
    ;; Also: vBOut (INSIDEMAC3)
    OUTPUTS = $87
.endenum

;; The bit of the VIA's interrupt flags and enables that timer 2 sets when it has counted down.
TIMER_2_BIT = 5

;; The bit of the VIA's interrupt flags and enables that the screen's vertical blanking sets, once a frame.
VERTICAL_BLANKING_BIT = 1

; The IWM, the disk controller, on the low half of the bus: the odd addresses. Any access to one of its addresses turns
; one of its lines on or off.

;; The IWM's first address.
;; Also: dBase (INSIDEMAC3)
IwmBase = $DFE1FF

;; The IWM's lines, as offsets from <IwmBase>.
.enum Iwm
    ;; Turns CA0 off, the first of the three lines that choose what the drive answers or does (<DriveLine>).
    ;; Also: ph0L (INSIDEMAC3)
    CA0_OFF = 0
    ;; Turns CA0 on.
    ;; Also: ph0H (INSIDEMAC3)
    CA0_ON = $0200
    ;; Turns CA1 off.
    ;; Also: ph1L (INSIDEMAC3)
    CA1_OFF = $0400
    ;; Turns CA1 on.
    ;; Also: ph1H (INSIDEMAC3)
    CA1_ON = $0600
    ;; Turns CA2 off.
    ;; Also: ph2L (INSIDEMAC3)
    CA2_OFF = $0800
    ;; Turns CA2 on.
    ;; Also: ph2H (INSIDEMAC3)
    CA2_ON = $0A00
    ;; Turns LSTRB off.
    ;; Also: ph3L (INSIDEMAC3)
    STROBE_OFF = $0C00
    ;; Turns LSTRB on, which has the drive do what the lines say (<DriveCommand>).
    ;; Also: ph3H (INSIDEMAC3)
    STROBE_ON = $0E00
    ;; Turns the drive's motor off.
    ;; Also: mtrOff (INSIDEMAC3)
    MOTOR_OFF = $1000
    ;; Turns the drive on, so that it answers.
    ;; Also: mtrOn (INSIDEMAC3)
    DRIVE_ON = $1200
    ;; Chooses the internal drive.
    ;; Also: intDrive (INSIDEMAC3)
    INTERNAL = $1400
    ;; Chooses the external drives.
    ;; Also: extDrive (INSIDEMAC3)
    EXTERNAL = $1600
    ;; Turns Q6 off.
    ;; Also: q6L (INSIDEMAC3)
    Q6_OFF = $1800
    ;; Turns Q6 on.
    ;; Also: q6H (INSIDEMAC3)
    Q6_ON = $1A00
    ;; Turns Q7 off. A read with Q6 on gives the IWM's status.
    ;; Also: q7L (INSIDEMAC3)
    Q7_OFF = $1C00
    ;; Turns Q7 on. A write with Q6 on and the motor off sets the IWM's mode.
    ;; Also: q7H (INSIDEMAC3)
    Q7_ON = $1E00
.endenum

;; The IWM's mode for the Macintosh's drives: an 8 MHz clock, 2 microseconds a bit, no wait before the motor stops, an
;; asynchronous handshake and data that stays latched. The IWM's status shows it in the same five bits.
IWM_MODE = $1F

;; The IWM's mode in the Macintosh SE: as <IWM_MODE>, for a clock of 16 MHz.
SE_IWM_MODE = $17

;; The bit of the IWM's status that is set while a drive is on.
IWM_DRIVE_ON_BIT = 5

; The SCC, the serial controller: reads at the even addresses, writes at the odd ones.

;; Channel B's control register for reads, the lowest address the SCC reads at.
;; Also: sccRBase (INSIDEMAC3)
SccReadBase = $9FFFF8

;; Channel B's control register for writes, the lowest address the SCC writes at.
;; Also: sccWBase (INSIDEMAC3)
SccWriteBase = $BFFFF9

;; How far channel A's control register is from channel B's.
;; Also: aCtl (INSIDEMAC3)
SCC_CHANNEL_A = 2

;; A setting for one of the SCC's registers, in the order that the tables of settings have.
;; Parameters:
;;   register = the register's number
;;   value = what to write to it
.macro SccPair register, value
    .byte value, register
.endmacro

; Memory.

;; Where the ROM is.
RomStart = $400000

;; The address after the ROM's 128K: nothing on the Macintosh Plus's board, and the ROM again on the 512K enhanced's.
PastRom = $420000

;; The address 256K after the ROM's start, where the ROM is again on both boards.
FurtherPastRom = $440000

;; Three words that all give the phase between the computer's clocks, in bit 0: 0 when they are in step.
PhaseRead = $F00000

;; Where a tester's ROM can take over: the first long is <TEST_ROM_PRESENT>, the next where to go at reset.
TestRomReset = $F80000

;; A tester's ROM's second entry, a mark and an address like <TestRomReset>'s, called once memory has passed.
TestRomAfterMemory = $F80080

;; A tester's ROM's third entry, a mark and an address like <TestRomReset>'s, called once the system is set up.
TestRomAfterSetup = $F80088

;; What a tester's ROM has in front of each address it wants called.
TEST_ROM_PRESENT = $55AAAA55

; The top of memory's use before the ROM knows how much there is. Memory repeats up to $400000. The 64K ROM takes the
; last copy below $080000, the most that its machines have, and the Plus's the one below $400000, so that these reach
; the last of it in every size.

;; Where the last 32K of those start.
.if ROM_BYTES = $010000
TOP_MEMORY = $078000
.else
TOP_MEMORY = $3F8000
.endif

;; The screen's first byte.
TopScreen = TOP_MEMORY + $2700

;; The bytes in a line of the screen.
SCREEN_ROW_BYTES = 64

;; The bytes in the screen: 342 lines.
SCREEN_BYTES = 342 * SCREEN_ROW_BYTES

;; Where a system error saves the registers, above the screen and below the sound's words: D0 to D7 and A0 to A7.
ErrorRegisters = TOP_MEMORY + $7C80

;; Of <ErrorRegisters>, A7.
ErrorStackPointer = TOP_MEMORY + $7CBC

;; The program counter that a system error saves, where the program goes on.
ErrorProgramCounter = TOP_MEMORY + $7CC0

;; The status register that a system error saves: a word.
ErrorStatus = TOP_MEMORY + $7CC4

;; The bytes in the message of <TellDebugger>: a word.
MessageBytes = $3FFCCA

;; The other four words that a 68000 pushes for a bus or an address error: what it did, the address, a long, and the
;; instruction.
ErrorAccess = $3FFCCC

;; The serial port that the serial debugger uses, <MODEM_PORT> or <PRINTER_PORT>: a word.
DebuggerPort = $3FFCD4

;; The trap handler that `StopAtTrap` took the place of.
CaughtTrapHandler = $3FFCDA

;; The first trap number that `StopAtTrap` takes: a word.
FirstCaughtTrap = $3FFCDE

;; The last trap number that `StopAtTrap` takes: a word.
LastCaughtTrap = $3FFCE0

;; The end of the screen debugger's command, which grows from <LINE_CHARACTERS> below it: over the serial debugger's
;; variables.
CommandLineEnd = $3FFCF6

;; While <ParseNumber> takes a number, whether a minus is before it: a byte. It is at <CommandLineEnd>.
NumberNegative = $3FFCF6

;; The address that the screen debugger's last command for memory started at, `.` in a command.
DotAddress = $3FFCF8

;; The address after the memory that the screen debugger showed last.
NextAddress = $3FFCFC

;; Where the sound's words start, whose high bytes are the samples and low bytes the 400K drive's speed.
TopSound = TOP_MEMORY + $7D00

;; How far the sound's words are below the end of memory.
SOUND_FROM_TOP = $0300

;; The words of sound that play in a frame, one a line.
SOUND_WORDS = 370

;; How far the screen's first byte is below the end of memory.
SCREEN_FROM_TOP = $5900
