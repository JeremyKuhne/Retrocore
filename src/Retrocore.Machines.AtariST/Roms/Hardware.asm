; retrocore: style=strict
;; The Atari ST's hardware, for the ROMs' sources
;;
;; The chips' registers with their bits, the processor's exceptions, and the errors of the BIOS, which the sources of
;; TOS (Tos.asm) and of the first machines' boot ROM (BootRom.asm) share. The names are Retrocore's.

.cpu M68000

; Data.

;; An address, or another long, with its high word first.
;; Parameters:
;;   value = the value
.macro Long value
    .dbyt (value) >> 16, (value) & $FFFF
.endmacro

; The hardware.

;; The start of a cartridge, which has one of two words: <CARTRIDGE_DIAGNOSTIC> or <CARTRIDGE_APPLICATIONS>.
Cartridge = $FA0000

;; The first word of a cartridge that takes over the machine: a long.
CARTRIDGE_DIAGNOSTIC = $FA52235F

;; Where a cartridge that takes over the machine starts.
CartridgeStart = $FA0004

;; The first word of a cartridge with applications: a long. The applications' headers follow (<Application>).
CARTRIDGE_APPLICATIONS = $ABCDEF42

;; The memory controller's configuration: two bits for each bank, bank 0 in bits 2 and 3. A byte.
MemoryConfiguration = $FFFF8001

;; <MemoryConfiguration>: both banks have 2 MB.
BANKS_2_MB = $0A

;; Bits 16 to 23 of the address of the screen shown: a byte.
ScreenHigh = $FFFF8201

;; Bits 8 to 15 of the address of the screen shown: a byte.
ScreenMiddle = $FFFF8203

;; Bits 0 to 7 of the address of the screen shown, on an STE: a byte. The ST's screen starts at a multiple of 256.
ScreenLow = $FFFF820D

;; The picture's timing: a byte.
SyncMode = $FFFF820A

;; The Shifter's 16 colors: words, each a digit of 0 to 7 for red, green and blue. An STE's levels have a bit more, in
;; bit 3 of the digit: it is the lowest one of the level.
Palette = $FFFF8240

;; Color 15, which is black in the system's colors.
LastColor = Palette + 15 * 2

;; Color 3, the last that the medium resolution has.
FourthColor = Palette + 3 * 2

;; The Shifter's resolution, <LOW_RESOLUTION>, <MEDIUM_RESOLUTION> or <HIGH_RESOLUTION>: a byte.
Resolution = $FFFF8260

;; 320 by 200 dots in 16 colors.
LOW_RESOLUTION = 0

;; 640 by 200 dots in 4 colors.
MEDIUM_RESOLUTION = 1

;; 640 by 400 dots in black and white, which only the monochrome monitor shows.
HIGH_RESOLUTION = 2

;; <Resolution>'s bits.
RESOLUTION_BITS = $03

;; The blitter's 16 words of the half-tone, by the target's lines.
BlitterHalftone = $FFFF8A00

;; What leads from a word of the blitter's source to the next: a word.
BlitterSourceStep = $FFFF8A20

;; What leads from the last word of a line of the blitter's source to the next line: a word.
BlitterSourceSkip = $FFFF8A22

;; The address of the blitter's source: a long.
BlitterSource = $FFFF8A24

;; The bits that the blitter writes of the first word of a line: a word.
BlitterFirstMask = $FFFF8A28

;; The bits that the blitter writes of the words between the first and the last: a word.
BlitterMiddleMask = $FFFF8A2A

;; The bits that the blitter writes of the last word of a line: a word.
BlitterLastMask = $FFFF8A2C

;; What leads from a word of the blitter's target to the next: a word.
BlitterTargetStep = $FFFF8A2E

;; What leads from the last word of a line of the blitter's target to the next line: a word.
BlitterTargetSkip = $FFFF8A30

;; The address of the blitter's target: a long.
BlitterTarget = $FFFF8A32

;; The words of a line that the blitter writes: a word.
BlitterColumns = $FFFF8A36

;; The lines that the blitter still has to write: a word.
BlitterLines = $FFFF8A38

;; What the blitter takes as its source, <BLITTER_HALFTONE> and <BLITTER_SOURCE>: a byte.
BlitterInput = $FFFF8A3A

;; <BlitterInput>: the half-tone. With <BLITTER_SOURCE> it masks the source, and with neither all bits are 1.
BLITTER_HALFTONE = $01

;; <BlitterInput>: the words from <BlitterSource>.
BLITTER_SOURCE = $02

;; The 16 ways to combine the bits of a source and a target, by the blitter's numbers, which the VDI uses too.
.enum LogicRules
    ;; 0.
    CLEAR = 0
    ;; Source and target.
    AND = 1
    ;; Source and inverted target.
    AND_INVERTED_TARGET = 2
    ;; The source.
    COPY = 3
    ;; Inverted source and target.
    ERASE = 4
    ;; The target.
    KEEP = 5
    ;; Source or target, not both.
    XOR = 6
    ;; Source or target.
    OR = 7
    ;; Neither of the two.
    NOR = 8
    ;; Both or neither.
    EQUAL = 9
    ;; The inverted target.
    INVERT = $A
    ;; Source or inverted target.
    OR_INVERTED_TARGET = $B
    ;; The inverted source.
    COPY_INVERTED = $C
    ;; Inverted source or target.
    OR_INVERTED = $D
    ;; Not both.
    NAND = $E
    ;; 1.
    SET = $F
.endenum

;; How the blitter combines the source and the target, one of 16 rules (<LogicRules>): a byte.
BlitterRule = $FFFF8A3B

;; The blitter's state: a byte. Bit 7 starts it, and is set while it works; with bit 6 it keeps the bus until it is
;; done; with bit 5 the skewed source says which line of the half-tone counts, instead of bits 0 to 3.
BlitterControl = $FFFF8A3C

;; How far the blitter moves its source to the right, 0 to 15: a byte. Bit 7 has it read a word more at the start of
;; each line, and bit 6 a word less at the end.
BlitterSkew = $FFFF8A3D

;; What <DmaMode> has selected: a register of the floppy controller, or the count of sectors. A word.
DmaData = $FFFF8604

;; Written, what <DmaData> reaches and the direction of the transfer; read, the DMA chip's state: a word.
DmaMode = $FFFF8606

;; <DmaMode> read: 0 after an error in the transfer.
DMA_OK_BIT = 0

;; <DmaMode>: the floppy controller's command register, or its status when read. The transfer is from the disk.
DMA_COMMAND = $80

;; <DmaMode>: the floppy controller's track register.
DMA_TRACK = $82

;; <DmaMode>: the floppy controller's sector register.
DMA_SECTOR = $84

;; <DmaMode>: the floppy controller's data register.
DMA_VALUE = $86

;; <DmaMode>: the DMA chip's count of sectors.
DMA_COUNT = $90

;; <DmaMode>: the transfer is to the disk. Changing this bit empties the chip's buffer and clears its state.
DMA_WRITE = $100

;; Bits 16 to 23 of the address that the next bytes from a disk go to: a byte.
DmaHigh = $FFFF8609

;; Bits 8 to 15 of the address that the next bytes from a disk go to: a byte.
DmaMiddle = $FFFF860B

;; Bits 0 to 7 of the address that the next bytes from a disk go to: a byte. The three are written from here up.
DmaLow = $FFFF860D

;; The sound chip's register number when written, and the register's value when read: a byte.
SoundSelect = $FFFF8800

;; Where a value for the sound chip's selected register is written: a byte.
SoundWrite = $FFFF8802

;; The distance from <SoundSelect> to <SoundWrite>.
SOUND_WRITE = SoundWrite - SoundSelect

;; The sound chip's register that mixes the voices and makes the ports inputs or outputs.
MIXER = 7

;; <MIXER>: both ports are outputs.
PORTS_ARE_OUTPUTS = $C0

;; The sound chip's register for port A.
PORT_A = 14

;; Port A: the floppy disk's side (bit 0) and the two drives' select lines (bits 1 and 2), all 0 when they apply.
DRIVE_LINES = $07

;; The STE's control of the sound that comes from the memory: a word, 0 for none.
SoundDmaControl = $FFFF8900

;; <SoundDmaControl>'s low byte: the sound plays.
SOUND_PLAYS_BIT = 0

;; The word that goes out on the STE's Microwire bus as it is written, bit 15 first.
MicrowireData = $FFFF8922

;; The bits of <MicrowireData> that go out: a word.
MicrowireMask = $FFFF8924

;; The STE's switches on the board, in the high byte: a word.
Switches = $FFFF9200

;; The start of the 68901's registers, which are at odd addresses.
Mfp = $FFFFFA01

;; The 68901's inputs.
MfpInputs = Mfp

;; <MfpInputs>: the disk controllers' interrupt line, 0 when a command is done.
DISK_DONE_BIT = 5

;; <MfpInputs>: 0 when the monitor is a monochrome one.
MONOCHROME_BIT = 7

;; The 68901's interrupts B that are in service: a 0 ends one.
MfpInServiceB = $FFFFFA11

;; The registers of the 68901, as distances from <Mfp>.
.enum MfpRegister
    ;; The inputs, or what goes out on lines that are outputs.
    INPUTS = $00
    ;; Which edge of an input interrupts.
    EDGES = $02
    ;; Which lines are outputs.
    DIRECTIONS = $04
    ;; Which interrupts of group A can happen.
    ENABLE_A = $06
    ;; Which interrupts of group B can happen.
    ENABLE_B = $08
    ;; The interrupts of group A that wait.
    PENDING_A = $0A
    ;; The interrupts of group B that wait.
    PENDING_B = $0C
    ;; The interrupts of group A that are in service.
    IN_SERVICE_A = $0E
    ;; The interrupts of group B that are in service.
    IN_SERVICE_B = $10
    ;; The interrupts of group A that reach the processor.
    MASK_A = $12
    ;; The interrupts of group B that reach the processor.
    MASK_B = $14
    ;; The high four bits of the interrupts' vectors, and <SOFTWARE_END>.
    VECTORS = $16

    ;; How timer A counts.
    TIMER_A = $18

    ;; How timer B counts.
    TIMER_B = $1A

    ;; How timers C and D count, C in the high four bits.
    TIMERS_C_D = $1C

    ;; Timer A's count.
    COUNT_A = $1E

    ;; Timer B's count.
    COUNT_B = $20

    ;; Timer C's count.
    COUNT_C = $22

    ;; Timer D's count.
    COUNT_D = $24

    ;; The serial port's character that lines up a synchronous line.
    SYNC_CHARACTER = $26

    ;; The serial port's kind of line.
    SERIAL_CONTROL = $28

    ;; The serial receiver's status.
    RECEIVER = $2A

    ;; The serial sender's status.
    SENDER = $2C

    ;; The serial port's byte, received or to send.
    SERIAL_DATA = $2E
.endenum

;; <MfpRegister::VECTORS>: the program ends each interrupt itself.
SOFTWARE_END = $08

;; The first of the 68901's 16 vectors.
MFP_VECTORS = $40

;; The bit of group B's registers for the keyboard's and the MIDI port's serial chips.
SERIAL_BIT = 6

;; The vector of the serial chips' interrupt.
SerialVector = (MFP_VECTORS + SERIAL_BIT) * 4

;; The keyboard's serial chip: its control register when written, and its status when read. A byte.
KeyboardControl = $FFFFFC00

;; The byte received from the keyboard, or to send to it.
KeyboardData = $FFFFFC02

;; The MIDI port's serial chip: its control register when written.
MidiControl = $FFFFFC04

;; <KeyboardControl>'s status: a byte has come.
RECEIVED_BIT = 0

;; <KeyboardControl>'s status: there is room for a byte to send.
SEND_READY_BIT = 1

;; <KeyboardControl>'s status: the chip interrupts.
INTERRUPTS_BIT = 7

;; <KeyboardControl>'s status: every bit but <RECEIVED_BIT>, <SEND_READY_BIT> and <INTERRUPTS_BIT>. The program takes
;; any of them for an error.
SERIAL_ERRORS = $7C

;; A serial chip's control register: reset the chip.
SERIAL_RESET = $03

;; The keyboard's line: 8 bits and a stop bit at a 64th of the clock's rate, with interrupts for received bytes.
KEYBOARD_LINE = $96

;; The MIDI port's line: 8 bits and a stop bit at a 16th of the clock's rate, without interrupts.
MIDI_LINE = $15

;; The 24 lines of an address on the 68000's bus. A register's address is $FFFFxxxx in most of the program, where a word
;; reaches it, and $00FFxxxx in some places: the same address, as the processor has no lines for the other eight bits.
BUS_LINES = $00FFFFFF

; The floppy controller's commands and its status.

;; Moves the head to track 0.
FDC_RESTORE = $00

;; Moves the head to the track in the data register.
FDC_SEEK = $10

;; Moves the head as <FDC_SEEK>, and reads a sector's header to see that it is the right track.
FDC_SEEK_VERIFY = $14

;; Reads sectors until it is stopped.
FDC_READ_SECTORS = $90

;; Stops a command.
FDC_STOP = $D0

;; The commands' step rate.
STEP_RATE_BITS = $03

;; The status after <FDC_RESTORE>: the head is on track 0.
TRACK_0_BIT = 2

;; The status after a read: the data is wrong by its check bytes.
CHECK_BIT = 3

;; The status after a read: the sector isn't there.
NO_SECTOR_BIT = 4

;; The status: the disk is write protected.
PROTECTED_BIT = 6

;; The status: the motor runs.
MOTOR_BIT = 7

;; The status after a read: the bits that mean an error. The third is a byte that was lost.
READ_ERRORS = $1C

; The processor.

;; The status register's value for the supervisor mode without interrupts.
NO_INTERRUPTS = $2700

;; The status register's interrupt level: all of its bits.
INTERRUPT_BITS = $0700

;; The status register's interrupt level: the 68901's interrupts and those below it are kept out.
SERIAL_LEVEL = $0600

;; The number of the status register's bit for the supervisor mode.
SUPERVISOR_BIT = 13

;; The condition codes' bit for a result of zero.
ZERO_FLAG = $04

;; The vector of a bus error, the first after the two of a reset.
BusErrorVector = 2 * 4

;; The vector of an instruction that the processor doesn't have.
IllegalVector = 4 * 4

;; The vector of a division by zero.
DivideVector = 5 * 4

;; The vector of an instruction that only the supervisor mode allows.
PrivilegeVector = 8 * 4

;; The vector of the horizontal blanking interrupt.
LineVector = $68

;; The vector of the vertical blanking interrupt.
BlankVector = $70

;; The vector of `trap #2`, which GEM's calls use.
GemVector = $88

;; The vector of `trap #13`, the BIOS's calls.
BiosVector = $B4

;; The vector of `trap #14`, the XBIOS's calls.
XbiosVector = $B8

;; How many vectors a start fills in: from the bus error's to the last before the 68901's.
VECTORS = 62

;; The step between the high bytes of two vectors, which tell which exception came.
VECTOR_NUMBER = $01000000

; The memory.

;; The smallest bank: 128 KB.
SMALLEST_BANK = $20000

;; <resvalid>'s value.
RESET_VALID = $31415926

;; <memvalid>'s value.
MEMORY_VALID = $752019F3

;; <memval2>'s value.
MEMORY_VALID_2 = $237698AA

;; <ramvalid>, from TOS 1.06 on: <ramtop> is right.
RAM_VALID = $1357BD13

;; The size of the screen.
SCREEN_BYTES = $8000

; Cartridges.

;; The header of an application in a cartridge.
.enum Application
    ;; The address of the next application's header, or 0 after the last: a long.
    NEXT = 0
    ;; The address of the routine that sets the application up: a long. Its high byte tells when to call it: bit
    ;; <CARTRIDGE_BEFORE_INTERRUPTS>, <CARTRIDGE_AFTER_START> or <CARTRIDGE_BEFORE_BOOT>.
    INITIALIZE = 4
    ;; The address where the application starts: a long.
    ;;
    ;; Also: CA_RUN (HITCHHIKER90)
    START = 8
    ;; The file's time, in GEMDOS's form: a word.
    ;;
    ;; Also: CA_TIME (HITCHHIKER90)
    TIME = $C
    ;; The file's date, in GEMDOS's form: a word.
    ;;
    ;; Also: CA_DATE (HITCHHIKER90)
    DATE = $E
    ;; The size of the application: a long.
    ;;
    ;; Also: CA_SIZE (HITCHHIKER90)
    SIZE_BYTES = $10
    ;; The file's name, which ends with a 0.
    ;;
    ;; Also: CA_NAME (HITCHHIKER90)
    NAME = $14
.endenum

;; <Application::INITIALIZE>: the bit for a call before the interrupts are allowed.
CARTRIDGE_BEFORE_INTERRUPTS = 0

;; <Application::INITIALIZE>: the bit for a call once the interrupts are allowed.
CARTRIDGE_AFTER_START = 1

;; <Application::INITIALIZE>: the bit for a call before each attempt to start from a disk.
CARTRIDGE_BEFORE_BOOT = 3

; The BIOS's errors, which `etv_critic` gets.

;; Any error without a code of its own.
ERROR_GENERAL = -1

;; The drive doesn't answer.
ERROR_NOT_READY = -2

;; The data read is wrong by its check bytes.
ERROR_CHECK = -4

;; The track isn't there.
ERROR_SEEK = -6

;; The sector isn't there.
ERROR_NO_SECTOR = -8

;; Reading failed for another reason.
ERROR_READ = -11

;; The disk is write protected.
ERROR_PROTECTED = -13

;; The disk was changed.
ERROR_CHANGED = -14

;; There is no such device.
ERROR_NO_DEVICE = -15

;; The sectors read back are bad.
ERROR_BAD_SECTORS = -16

;; Another disk has to be put in the drive, which stands for both drives.
ERROR_OTHER_DISK = -17

;; What `etv_critic` returns to have the disk tried again.
RETRY = $10000

; What both ROMs do in the same way: the floppy driver, the disks, the sound list and the keyboard's reports.

;; Every other line of port A than <DRIVE_LINES>.
OTHER_LINES = $F8

;; <DRIVE_LINES>: the drive's select line follows the side's.
DRIVE_SHIFT = 1

;; The status after <FDC_SEEK_VERIFY>: the bits that mean an error.
SEEK_ERRORS = $18

;; How many times a read is tried again.
FLOPPY_RETRIES = 2

;; How often <RunFdcCommand> and <ReadFloppy> look for a command's end before they give up, up to TOS 1.04.
FDC_PATIENCE = $40000

;; How often <RunFdcCommand> looks when the motor has to start first, up to TOS 1.04.
FDC_PATIENCE_MOTOR = $60000

;; How long <RunFdcCommand> and <ReadFloppy> wait for a command's end from TOS 1.06 on, in <_hz_200>'s ticks.
FDC_TICKS = 200

;; How long <RunFdcCommand> waits when the motor has to start first, in <_hz_200>'s ticks.
FDC_TICKS_MOTOR = 2 * 200

;; The track that <ReseekTrack> goes to on its way: any but 0, to have the head move.
RESEEK_TRACK = 5

;; The track that <ResetDrive> moves the head to before it tries track 0 again.
RESET_TRACK = 10

;; The turns of the wait after the floppy controller is used, less one.
FDC_WAIT = $20

;; The turns of the wait after <FDC_STOP>, less one.
FDC_STOP_WAIT = 15

;; The vertical blanking interrupts between two looks at a drive's write protection, less one: a mask.
PROTECTION_TICKS = $07

;; The shift that makes the drive to look at of the interrupts' count.
PROTECTION_SHIFT = 3

;; A sector's words.
SECTOR_WORDS = $100

;; A sector's bytes.
SECTOR_BYTES = 2 * SECTOR_WORDS

;; The shift that makes bytes of a number of sectors.
SECTOR_SHIFT = 9

;; What the words of a sector that can be started add up to.
BOOT_CHECKSUM = $1234

;; <CheckMediaChange>'s answer: the disk may have been changed.
MAYBE_CHANGED = 1

;; <CheckMediaChange>'s answer: the disk was changed.
SURELY_CHANGED = 2

;; The sectors of a track that a disk has when nothing is known of it.
USUAL_TRACK_SECTORS = 9

;; The largest bank, and the distance between the two banks while their sizes are found: 2 MB.
BANK_BYTES = $200000

;; How many longs the queue of the vertical blanking interrupt's routines has.
BLANK_QUEUE_LONGS = 8

;; A sound list's command: the next byte is the value that a sweep takes its first step from.
SOUND_SET = $80

;; A sound list's command: a register is swept, with the step and the last value next.
SOUND_SWEEP = $81

;; The bytes of a <SOUND_SWEEP> command: itself, the register, the step and the last value.
SWEEP_BYTES = 4

;; A sound list's command: the next byte is the ticks to wait, and 0 ends the list.
SOUND_WAIT = $FF

;; How many floppy drives the ROMs serve: A and B.
FLOPPY_DRIVES = 2

;; <_drvbits> with drives A and B.
DRIVES_A_AND_B = $03

;; The keyboard's state.
STATUS_REPORT = $F6

;; The mouse's place.
ABSOLUTE_MOUSE_REPORT = $F7

;; The mouse's movement, with the buttons in bits 0 (right) and 1 (left).
MOUSE_REPORT = $F8

;; The last of the four bytes that a mouse's movement can start with.
LAST_MOUSE_REPORT = $FB

;; The time.
TIME_REPORT = $FC

;; Both joysticks.
JOYSTICKS_REPORT = $FD

;; Joystick 0. Joystick 1's is the next.
JOYSTICK_REPORT = $FE
