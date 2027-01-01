; rom: $E4B7-$FFFF sha256=d762aa333edd15a0ccd70c83998e81408a7c22bed947cb42e49497296ba12b43
; data: $E4B7-$E4D2
; data: $E4EC-$E4FF
; data: $E8DA-$E8E9
; data: $EB79-$EC43
; data: $EC78-$ED08
; data: $ED0B-$ED0B
; data: $EDAF-$EDAF
; data: $EDFD-$EDFD
; data: $EF30-$EF30
; data: $EFC4-$EFC4
; data: $EFC9-$EFC9
; data: $EFCC-$EFCC
; data: $EFCF-$EFCF
; data: $F0BD-$F12A
; data: $F51B-$F51B
; data: $F5A8-$F5A8
; data: $F68C-$F68C
; data: $F6FD-$F6FD
; data: $F700-$F700
; data: $F703-$F703
; data: $F706-$F706
; data: $F709-$F709
; data: $F70C-$F70C
; data: $F70F-$F70F
; data: $F712-$F712
; data: $F9DD-$F9DD
; data: $FD10-$FD14
; data: $FD30-$FD4F
; data: $FD9B-$FDA2
; data: $FEC2-$FED5
; data: $FF80-$FF80
; data: $FFF6-$FFFF
;; The names of the Commodore 64's kernal, 901227-03, $E4B7-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; <IoStatus>: the serial bus's listener did not take a byte in time (the bus's write timeout sets this bit and the
;; next).
STATUS_WRITE_TIMEOUT = 1

;; A header's type: a program that loads where BASIC's program starts, wherever it was saved from.
;; Also: BLF (K64R1, K64R2, K64R3)
TAPE_PROGRAM = 1

;; <IoStatus>: the serial bus's talker sent nothing in time, a read timeout.
STATUS_READ_TIMEOUT = 2

;; A data file's block: the first byte of each block of data after a data file's header.
;; Also: BDF (K64R1, K64R2, K64R3)
TAPE_DATA = 2

;; A header's type: a program that loads at the address it was saved from.
;; Also: PLF (K64R1, K64R2, K64R3)
TAPE_PROGRAM_FIXED = 3

;; <Cia2PortA>, bit 2: RS-232's sent data.
CIA2_RS232_SEND = 4

;; <IoStatus>: a tape block that ended early.
;; Also: SBERR (K64R1, K64R2, K64R3)
STATUS_SHORT_BLOCK = 4

;; A header's type: a data file's header, which its data blocks follow.
;; Also: BDFH (K64R1, K64R2, K64R3)
TAPE_DATA_HEADER = 4

;; A header's type: the end of the tape, which a search stops at.
;; Also: EOT (K64R1, K64R2, K64R3)
TAPE_END_OF_TAPE = 5

;; <Cia2PortA>, bit 3: the serial bus's ATN output (set pulls ATN low).
CIA2_SERIAL_ATN = 8

;; <IoStatus>: a tape block longer than it should be.
;; Also: LBERR (K64R1, K64R2, K64R3)
STATUS_LONG_BLOCK = 8

;; Error 9, `ILLEGAL DEVICE NUMBER`: the device cannot do what was asked, such as LOAD from the screen.
KERNAL_ERROR_ILLEGAL_DEVICE = 9

;; RETURN, the character that ends a line, in PETSCII and the screen editor's input.
;; Also: CR (K64R1, K64R2, K64R3)
CARRIAGE_RETURN = 13

;; <Cia2PortA>, bit 4: the serial bus's CLK output (set pulls CLK low).
CIA2_SERIAL_CLOCK_OUT = 16

;; <ProcessorPort>, bit 4: the cassette's switch sense, an input, clear while a key is down on the Datasette.
PORT_CASSETTE_SWITCH = 16

;; <IoStatus>: bytes that both copies of a tape block had wrong, or that VERIFY found different.
;; Also: SPERR (K64R1, K64R2, K64R3)
STATUS_SECOND_PASS_ERROR = 16

;; <Cia2PortA>, bit 5: the serial bus's DATA output (set pulls DATA low).
CIA2_SERIAL_DATA_OUT = 32

;; <ProcessorPort>, bit 5: set stops the cassette's motor, clear runs it.
PORT_CASSETTE_MOTOR_OFF = 32

;; <IoStatus>: a tape block whose checksum does not match its bytes.
;; Also: CKERR (K64R1, K64R2, K64R3)
STATUS_CHECKSUM_ERROR = 32

;; The 6502's BIT absolute opcode: as a data byte it makes the next two bytes its operand, so it skips the
;; instruction they hold, as the error entries and the serial bus's and RS-232's error codes use it.
OPCODE_BIT = 44

;; <IoStatus>: the end of the file, the serial bus's EOI or a tape data file's last byte.
STATUS_END_OF_FILE = 64

;; About the clock cycles the NMI takes from a start bit's edge to starting CIA 2's timer B: the baud rate tables'
;; half bit times are this much shorter, so that the bits are sampled near their middles, and OPEN adds it back twice
;; for a whole bit's time.
;; Also: CBIT (K64R1, K64R2, K64R3)
START_BIT_LATENCY = 100

;; An interrupt control register's bit 7, written: set, the bits written as 1 turn their sources on; clear, they turn
;; them off. Read, it is set while an enabled source's flag is.
CIA_INTERRUPTS_ON = 128

;; <IoStatus>: no device answered on the serial bus.
STATUS_DEVICE_NOT_PRESENT = 128

;; CIA 1's timer A count for 60 jiffy interrupts a second on an NTSC 64, whose processor runs at 1,022,727 Hz: 17045
;; (901227-01 counted 16667 on both standards).
;; Also: SIXTY (K64R2, K64R3)
JIFFY_TIMER_COUNT = 17045

.scope Channels

;; A tape SAVE's secondary address, bit 0: the program is saved as a fixed one (<TAPE_PROGRAM_FIXED>), which loads where
;; it was saved from.
SECONDARY_TAPE_FIXED = 1

;; A tape file's secondary address, bit 1: an end-of-tape header (<TAPE_END_OF_TAPE>) is written after it.
SECONDARY_TAPE_END = 2

;; The most files open at once: the size of <FileNumbers>, <FileDevices> and <FileSecondaryAddresses>.
OPEN_FILES_LIMIT = 10

;; Added to every secondary address OPEN stores: for the serial bus, the command that names a channel for its data, the
;; channel being the low nibble, as <Serial::SendSecondary> and <Serial::SendTalkSecondary> send it. A secondary address
;; of $FF, none, stays $FF.
SECONDARY_DATA = 96

;; The secondary address the serial bus's LOAD uses: channel 0, from which a disk drive reads a program.
SECONDARY_LOAD = 96

;; The secondary address the serial bus's SAVE uses: channel 1, to which a disk drive writes a program.
SECONDARY_SAVE = 97

;; Bit 7, set on a message's last character.
MESSAGE_END = 128

;; The serial bus's command that closes a channel, ORed with the channel.
SECONDARY_CLOSE = 224

;; The serial bus's command that opens a channel with a file name, ORed with the channel.
SECONDARY_OPEN = 240

.endscope

.scope Clock

;; A day's jiffies, 24 hours of 60 a second: 5,184,000.
JIFFIES_PER_DAY = 5184000

;; The count <Tick> sets the clock back to 0 at: one past <JIFFIES_PER_DAY>, so for one jiffy the clock reads a whole
;; day before it starts again.
CLOCK_WRAP = 5184001

.endscope

;; The screen editor and the keyboard: printing to the screen and its control characters, logical lines of up to two
;; rows, reading a line back from the screen for input, and the keyboard scan.
.scope Editor

;; Jiffies to the cursor's next blink after a character is put on the screen.
BLINK_AFTER_PRINT = 2

;; <VicMemorySetup> at start-up, in <VicSetup>: the screen at <ScreenMemory> (bits 4-7, in steps of 1K), and the
;; character set with upper case and graphics, which the VIC-II sees at $1000 (bits 1-3, in steps of 2K).
VIC_MEMORY_START = 20

;; The matrix code <KeyDown> and <LastKey> hold when no key is down, which each key table maps to $FF.
NO_KEY = 64

;; A screen code's bit 6: the character set's second quarter, the shifted characters ($40-$7F).
SCREEN_SHIFTED = 64

;; A key table's entry for a key with no character, which is not put in the buffer.
NO_CHARACTER = 255

;; Pi, as programs print it and as CHRIN returns it.
PI_CHARACTER = 255

.endscope

.scope Interrupts

;; The cycles from the NMI's read of <Cia2TimerB> to its write of <Cia2ControlB>, which loads the timer from its latch:
;; SBC takes 2, the five instructions to <Cia2TimerBHigh> 4 each (22), then LDA immediate 2 and the STA 4. The timer
;; counts on meanwhile, so they are taken off the new count.
RELOAD_CYCLES = 28

.endscope

;; RS-232 on the user port, done in software: the NMI times each bit with CIA 2's timers, and OPEN gives the input and
;; output buffers 256 bytes each below the top of memory.
.scope Rs232

;; Bit 0: a received byte's parity bit was wrong.
STATUS_PARITY_ERROR = 1

;; Bit 1: a received byte's stop bit was a 0.
STATUS_FRAME_ERROR = 2

;; Bit 2, out: DTR, Data Terminal Ready.
DATA_TERMINAL_READY = 4

;; Bit 2: a byte came in with the input buffer full, and was lost.
STATUS_OVERRUN = 4

;; Bit 3: the input buffer was empty at the last read (<CharacterIn>).
STATUS_BUFFER_EMPTY = 8

;; Bit 4: CTS, Clear To Send, was missing when a byte was to be sent.
STATUS_NO_CTS = 16

;; Bit 6: DSR, Data Set Ready, was missing.
STATUS_NO_DSR = 64

;; Bit 7: a break, a byte and its stop bit all 0s, came in.
STATUS_BREAK = 128

;; What RS-232's OPEN and CLOSE return in A, with carry set: BASIC's I/O error check takes $F0 as a signal, not an
;; error, sets its own top of memory to X and Y and clears its variables (a CLR), since the buffers moved the top.
MEMORY_TOP_MOVED = 240

.endscope

;; The serial bus, which the disk drives and printers are on: its lines, the commands under ATN, and the bytes sent
;; and received with the bus's handshake.
.scope Serial

;; The UNLISTEN command: every listener stops listening.
COMMAND_UNLISTEN = 63

;; The passes of <WaitOneMillisecond>'s loop, 5 cycles each: 184, about 920 cycles, which with the call comes to a
;; little under a millisecond. Commodore's listing writes it as 200 passes, a millisecond at 1 MHz, less 16.
MILLISECOND_LOOPS = 184

.endscope

;; Start-up: the reset, the RAM test that sets the memory's top and bottom, the RAM vectors' defaults, the CIAs' and
;; the 6510's port's set-up, and the calls that read and set the memory's top and bottom.
.scope Startup

;; <ScreenPage>: the screen is always at $0400.
SCREEN_PAGE = 4

;; CIA 2's port A at start-up: bits 0 and 1 high, for the VIC-II's bank at $0000-$3FFF (the bank is their
;; complement); bit 2 high, RS-232's TXD idle; bits 3-5 low, the serial bus's ATN, CLK and DATA released (the bus's
;; lines are driven through inverters).
CIA2_PORT_A_SETUP = 7

;; CIA 2's port A's directions: bits 0-5 outputs, the VIC-II's bank, TXD and the serial bus's three lines out; bits 6
;; and 7 inputs, the bus's CLK and DATA in.
CIA2_PORT_A_DIRECTIONS = 63

;; The RAM test's first pattern, alternate bits set; rotating it left with carry set gives the second, $AB.
TEST_PATTERN = 85

;; The VIC-II's raster compare line in the editor's start-up values from 901227-02, 311 ($137): a PAL screen has 312
;; lines, 0 to 311, and an NTSC one 263, so only a PAL VIC-II reaches it.
PAL_ONLY_LINE = 311

.endscope

;; The Datasette's routines: the headers, the buffer, the motor, and the interrupt routines that read and write the
;; tape's pulses. Most of its variables share bytes with the serial bus's and RS-232's, since only one device runs at a
;; time.
.scope Tape

;; <WriteLeader>, the leader's and trailer's handler.
LEADER_HANDLER = 8

;; <WriteData>, the data's handler.
DATA_HANDLER = 10

;; <ReadInterrupt>, the read's handler.
READ_HANDLER = 14

;; The short pulses (more than long ones) since the last byte that make block sync: a leader.
SYNC_SHORTS = 16

;; How far below its limit a short or a long pulse's ideal length is: <TimingAdjust> adds up each pulse's distance from
;; its ideal.
IDEAL_MARGIN = 19

;; <FirstPassErrors> must be at most this for another bad byte's address to be logged: 31 addresses of two bytes,
;; <BadBytes> to $013D.
BAD_BYTES_LIMIT = 61

;; <ReadMode>'s bit 6: storing (or verifying) the block's data.
READ_LOADING = 64

;; The short pulses after each copy of a block, its trailer; the second copy's countdown follows straight on.
TRAILER_LENGTH = 80

;; Half a short pulse: timer B's count, to which the interrupt's own time adds.
SHORT_HALF = 96

;; The bit set in the first copy's countdown bytes and clear in the second's, so that a reader can tell them apart.
FIRST_COPY = 128

;; <ReadMode>'s bit 7: passing over bytes until the next leader.
READ_IGNORE = 128

.endscope


;; The port's direction register: a bit set makes the line an output. Start-up writes %00101111, so that of the six
;; lines only the cassette's switch sense, bit 4, is an input.
;; Also: D6510 (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
ProcessorPortDirection = $00

;; The port's lines: bits 0-2 pick what the processor sees at $A000, $D000 and $E000 (bit 0, with bit 1, BASIC's ROM
;; rather than RAM; bit 1 the kernal's ROM; bit 2 the I/O rather than the character ROM), bit 3 is the cassette's write
;; line, bit 4 its switch sense and bit 5 its motor (the PORT_CASSETTE_* constants). Start-up writes %11100111: BASIC,
;; the I/O and the kernal in, and the motor off.
;; Also: R6510 (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
ProcessorPort = $01

;; The status of the last input or output: BASIC's ST. The serial bus, the tape and LOAD set its bits (the STATUS_*
;; constants) through <Channels::ReadStatus::SetStatus>, and READST returns it.
;; Also: STATUS (K64R1, K64R2, K64R3, M64, M64C)
IoStatus = $90

;; The keyboard's rows in STOP's column, as the jiffy interrupt last read them.
;;
;; <Clock::Tick::ReadStopRow> reads them each jiffy, with the keyboard scan having left column 7 driven: $7F while STOP
;; is down, which <Channels::TestStopKey> tests, and $FF while no key in the column is. While STOP is down with a key in
;; column 1 or 6 (either SHIFT among them), it leaves the byte as it was.
;; Also: STKEY (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
StopKeyRow = $91

.scope Tape continued

;; Reading: how far the last dipole's time was from what it should be, which moves <TimeCorrection>.
;; Also: SVXT (K64R1, K64R2, K64R3, M64, M64C)
TimingAdjust = $92

.endscope


;; 0 for LOAD, 1 for VERIFY: the tape's and the serial bus's load routines compare the bytes with memory instead of
;; storing them.
;; Also: VERCK (K64R1, K64R2, K64R3, M64, M64C)
VerifyFlag = $93

.scope Serial continued

;; Bit 7 set while a character waits in <BufferedCharacter>: each is sent when the next comes, so that the last can go
;; with EOI.
;; Also: C3P0 (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
CharacterWaiting = $94

;; The character, or the command, waiting to be sent on the bus.
;; Also: BSOUR (K64R1, K64R2, K64R3, M64, M64C)
BufferedCharacter = $95

.endscope

.scope Tape continued

;; Reading: the count of zeros, 16 or more, once a block's leader has been found; the byte marker that starts the
;; data clears it.
;; Also: SYNO (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
BlockSync = $96

.endscope


;; A byte the kernal keeps a register in while it calls another routine: GETIN keeps Y here across RS-232's read,
;; and CHRIN keeps X across the tape's.
;; Also: XSAV (K64R1, K64R2, K64R3, M64, M64C)
SavedX = $97

;; How many files are open: the entries in <FileNumbers>, <FileDevices> and <FileSecondaryAddresses>, at most ten.
;; Also: LDTND (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
OpenFileCount = $98

;; The device CHRIN and GETIN read from: 0 the keyboard, 1 the tape, 2 RS-232, 3 the screen, 4-30 the serial bus.
;;
;; CHKIN sets it, and CLRCHN puts it back to 0.
;; Also: DFLTN (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
InputDevice = $99

;; The device CHROUT writes to, numbered as <InputDevice>'s: CHKOUT sets it, and CLRCHN puts it back to 3, the
;; screen.
;; Also: DFLTO (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
OutputDevice = $9A

.scope Tape continued

;; The parity of the byte being read or written, bit 0, from each bit as it goes.
;; Also: PRTY (K64R1, K64R2, K64R3, M64, M64C)
Parity = $9B

;; Reading: set by a byte marker, so that the next pulse finishes the byte and starts the next.
;; Also: DPSW (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
ByteMarkerSeen = $9C

.endscope


;; Which messages the kernal prints: bit 7 its control messages (SEARCHING, LOADING), bit 6 its I/O error messages.
;;
;; SETMSG sets it. BASIC turns bit 7 on in direct mode and off while a program runs.
;; Also: MSGFLG (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
MessageMode = $9D

.scope Tape continued

;; Reading: the index in <BadBytes> of its next entry: two bytes for each byte the first copy of a block had wrong, at
;; most 31 (to $013D).
;; Also: PTR1 (K64R1, K64R2, K64R3, M64, M64C)
FirstPassErrors = $9E

.endscope


;; A temporary of the channel routines, RS-232's and the tape's file routines: a character on its way to the tape
;; buffer or RS-232's output buffer, or a header's type while the tape's header is built.
;; Also: T1 (K64R1, K64R2, K64R3)
Temporary1 = $9E

.scope Tape continued

;; Reading: how far the second copy of a block has come through <BadBytes>, correcting the logged bytes.
;; Also: PTR2 (K64R1, K64R2, K64R3, M64, M64C)
SecondPassErrors = $9F

;; A temporary of the tape's file routines: the index in the tape buffer while a file name is copied into a header
;; or compared with one. The listings' TMPC, a third name for the byte, is not used.
;; Also: T2 (K64R1, K64R2, K64R3)
Temporary2 = $9F

.endscope


;; The time of day in jiffies, in three bytes from the highest: BASIC's TI.
;;
;; The jiffy interrupt counts it, and puts it back to 0 after 24 hours' worth. A jiffy is a sixtieth of a second from
;; 901227-02; 901227-01's timer (<JIFFY_TIMER_COUNT>) gives about 61.4 a second on an NTSC 64 and 59.1 on a PAL one, so
;; its clock runs fast or slow.
;; Also: TIME (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
JiffyClock = $A0

.scope Serial continued

;; Bit 7 set to send the next byte with EOI, as the last of the file.
;; Also: R2D2 (K64R1, K64R2, K64R3)
EndOfFile = $A3

.endscope

.scope Tape continued

;; Reading and writing: the bits left of the byte, then the parity bit (negative once the byte's bits are done).
;; Also: PCNTR (K64R1, K64R2, K64R3)
BitCount = $A3

.endscope

.scope Serial continued

;; The byte coming in on the bus, a bit at a time.
;; Also: BSOUR1 (K64R1, K64R2, K64R3)
ReceivedByte = $A4

.endscope

.scope Tape continued

;; Reading and writing: which half of the bit's dipole is being timed, 0 or 1.
;; Also: FIRT (K64R1, K64R2, K64R3)
Dipole = $A4

.endscope

.scope Serial continued

;; The bits left to send or receive, and the count of timeouts while waiting for a byte.
;; Also: COUNT (K64R1, K64R2, K64R3)
BitCount = $A5

.endscope

.scope Tape continued

;; Writing: the countdown bytes still to write before a block's data, from 9.
;; Also: CNTDN (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
SyncCountdown = $A5

;; The index of the next byte in the tape buffer, for the character reads and writes of a data file.
;; Also: BUFPT (K64R1, K64R2, K64R3), BUFPNT (M64, M64C, C64PRG)
BufferIndex = $A6

.endscope

.scope Rs232 continued

;; Receiving: the last bit sampled from the line.
;; Also: INBIT (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
ReceivedBit = $A7

.endscope

.scope Tape continued

;; Reading: the block's copies still to read, which steers the byte handler.
;; The listings' name for the byte, SHCNL, is <ShortCountLow>'s.
CopiesLeft = $A7

;; Writing: the short pulses still to write in a leader or trailer, low byte. Reading, the same byte is
;; <CopiesLeft>.
;; Also: SHCNL (K64R1, K64R2, K64R3)
ShortCountLow = $A7

.endscope

.scope Rs232 continued

;; Receiving: the bits still to come in the word.
;; Also: BITCI (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
ReceiveBitCount = $A8

.endscope

.scope Tape continued

;; Writing: set once the byte marker's long half is written.
;; The listings' name for the byte, RER, is <ReadError>'s.
MarkerLongWritten = $A8

;; Reading: set when a pulse goes wrong in the byte being read. Writing, the same byte is
;; <MarkerLongWritten>.
;; Also: RER (K64R1, K64R2, K64R3)
ReadError = $A8

.endscope

.scope Rs232 continued

;; Receiving: set while waiting for a start bit.
;; Also: RINONE (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
WaitingForStart = $A9

.endscope

.scope Tape continued

;; Writing: set once the byte marker's second half is written.
;; The listings' name for the byte, REZ, is <ZeroesCount>'s.
MarkerOneWritten = $A9

;; Reading: the zeros counted less the ones, for finding a leader. Writing, the same byte is
;; <MarkerOneWritten>.
;; Also: REZ (K64R1, K64R2, K64R3)
ZeroesCount = $A9

.endscope

.scope Rs232 continued

;; Receiving: the byte the bits are shifted into.
;; Also: RIDATA (K64R1, K64R2, K64R3, M64, C64PRG)
ReceivedByte = $AA

.endscope

.scope Tape continued

;; Reading: what the byte handler does with each byte: $80 ignores bytes to the next leader, $40 loads them, 1-15
;; counts the countdown down, and 0 waits for the countdown.
;; Also: RDFLG (K64R1, K64R2, K64R3)
ReadMode = $AA

.endscope

.scope Rs232 continued

;; Receiving: the parity of the bits received so far.
;; Also: RIPRTY (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
ReceivedParity = $AB

.endscope

.scope Tape continued

;; Reading: the exclusive or of a block's bytes, checked against the checksum at the block's end. Writing keeps its
;; checksum in <Editor::Character>'s byte.
;; The listings' name for the byte, SHCNH, is <ShortCountHigh>'s.
LoadChecksum = $AB

;; Writing: the leader's short pulses still to write, high byte. Reading, the same byte is <LoadChecksum>.
;; Also: SHCNH (K64R1, K64R2, K64R3)
ShortCountHigh = $AB

.endscope


;; The address being loaded or saved, which steps through the memory; the screen editor uses the pair as a pointer
;; when it moves rows.
;; Also: SAL (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
StartAddress = $AC

;; <StartAddress>'s high byte.
;; Also: SAH (K64R1, K64R2, K64R3)
StartAddressHigh = $AD

;; The end of the memory being loaded or saved; the screen editor uses the pair as a second pointer, into the colour
;; RAM.
;; Also: EAL (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
EndAddress = $AE

;; <EndAddress>'s high byte.
;; Also: EAH (K64R1, K64R2, K64R3)
EndAddressHigh = $AF

.scope Tape continued

;; Reading: the correction to the pulses' expected lengths, which follows the tape's speed.
;; Also: CMP0 (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
TimeCorrection = $B0

;; Reading: the pulse's length, in units of 4 cycles, while <ReadInterrupt> classifies it (<Temporary>).
PulseLength = $B1

;; Reading and writing: a temporary of the pulse timing.
;; Also: TEMP (K64R1, K64R2, K64R3)
Temporary = $B1

.endscope


;; A pointer to the tape buffer, <TapeBufferArea>, which <Startup::TestMemory> sets: the tape routines reach the buffer
;; through it.
;; Also: TAPE1 (K64R1, K64R2, K64R3, M64C, C64PRG)
TapeBuffer = $B2

.scope Rs232 continued

;; Sending: the bits still to go out.
;; Also: BITTS (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
SendBitCount = $B4

.endscope

.scope Tape continued

;; Reading: set once the block's byte sync has been found, so that bytes are assembled.
;; Also: SNSW1 (K64R1, K64R2, K64R3)
SyncFound = $B4

.endscope

.scope Rs232 continued

;; Sending: the next bit to put on the line.
;; Also: NXTBIT (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
NextBit = $B5

.endscope

.scope Tape continued

;; Reading: <BlockSync> as the last byte marker found it, for the byte handler.
;; Also: DIFF (K64R1, K64R2, K64R3)
BlockSyncSaved = $B5

.endscope

.scope Rs232 continued

;; Sending: the byte being shifted out.
;; Also: RODATA (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
SendByte = $B6

.endscope

.scope Tape continued

;; Writing: bit 7 set once the block's last byte, its checksum, is written, so that the next marker ends the block
;; (<ByteErrors>, the read's errors for a byte).
BlockEnding = $B6

;; Reading: the byte's error flag and zero count together; non-zero means the byte was read wrong.
;; Also: PRP (K64R1, K64R2, K64R3)
ByteErrors = $B6

.endscope


;; The current file name's length, which SETNAM sets; 0 for no name.
;; Also: FNLEN (K64R1, K64R2, K64R3, M64, M64C)
FileNameLength = $B7

;; The current logical file number, which SETLFS sets.
;; Also: LA (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
LogicalFile = $B8

;; The current secondary address, which SETLFS sets: $FF for none.
;; Also: SA (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
SecondaryAddress = $B9

;; The current device number, which SETLFS sets, numbered as <InputDevice>'s.
;; Also: FA (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
Device = $BA

;; A pointer to the current file name, which SETNAM sets.
;; Also: FNADR (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
FileName = $BB

.scope Rs232 continued

;; Sending: the parity of the bits sent so far.
;; Also: ROPRTY (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
SendParity = $BD

.endscope

.scope Tape continued

;; Reading: the byte just finished, for the byte handler. Writing: the byte being written.
;; Also: OCHAR (K64R1, K64R2, K64R3)
OutputCharacter = $BD

;; Reading and writing: the copies of the block still to come, 2, 1, then 0.
;; Also: FSBLK (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
BlockCount = $BE

;; Reading: the byte being put together from the bits, shifted in from the top.
;; Also: MYCH (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
ByteBuffer = $BF

.endscope


;; Non-zero while a tape routine runs the cassette's motor; 0 lets the jiffy interrupt run it by the Datasette's
;; keys. The jiffy interrupt stops the motor and puts this back to 0 whenever no key is down on the Datasette.
;; Also: CAS1 (K64R1, K64R2, K64R3, M64, M64C)
CassetteMotorMode = $C0

.scope Startup continued

;; The RAM test's pointer, the byte being tested. <Tape::LoadAddress> is the same byte.
;; Also: TMP0 (K64R1, K64R2, K64R3)
Pointer = $C1

.endscope

.scope Tape continued

;; The address a save starts from, which <Channels::SaveRange> sets for every device, or a tape program loads at, low
;; byte.
;; Also: STAL (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
LoadAddress = $C1

;; <Tape::LoadAddress>'s high byte.
;; Also: STAH (K64R1, K64R2, K64R3)
LoadAddressHigh = $C2

.endscope


;; The address LOAD was given in X and Y; a tape program saved to load at a fixed address replaces it with that
;; address from its header.
;; Also: MEMUSS (K64R1, K64R2, K64R3, M64, M64C)
LoadAddress = $C3

.scope Startup continued

;; <RestoreVectors::Copy>'s pointer to the caller's 32 bytes of vectors. <::LoadAddress> is the same byte.
;; Also: TMP2 (K64R1, K64R2, K64R3)
Temporary = $C3

.endscope

.scope Editor continued

;; The keyboard matrix's code of the key down at the last scan, 64 for none: a key the same as it repeats.
;; Also: LSTX (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
LastKey = $C5

.endscope


;; How many characters are waiting in <KeyboardBuffer>, 0 to <KeyboardBufferSize>.
;; Also: NDX (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KeyboardBufferCount = $C6

.scope Editor continued

;; Non-zero while characters print reversed, after RVS ON.
;; Also: RVS (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
Reverse = $C7

;; The column of the last character of the line being read back from the screen.
;; Also: INDX (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
LineEnd = $C8

;; The row the cursor was on when keyboard input started, so that the line read back starts there; the scroll moves
;; it up with the screen.
;; Also: LSXP (K64R1, K64R2, K64R3), LXSP (M64, M64C, C64PRG)
InputRow = $C9

;; The column the cursor was at when keyboard input started.
;; Also: LSTP (K64R1, K64R2, K64R3)
InputColumn = $CA

;; The matrix code of the key this scan found, 64 for none.
;; Also: SFDX (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KeyDown = $CB

;; 0 while the cursor blinks: input sets it from <KeyboardBufferCount>, so it blinks while no key waits.
;; Also: BLNSW (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
BlinkOff = $CC

;; Jiffies until the cursor next blinks, counted down from 20.
;; Also: BLNCT (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
BlinkCountdown = $CD

;; The character the cursor covers, put back when it stops blinking.
;; Also: GDBLN (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
CharacterUnderCursor = $CE

;; 1 while the cursor's reversed phase shows.
;; Also: BLNON (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
CursorShown = $CF

;; Non-zero while CHRIN reads a line back from the screen; 0 while it waits for keys.
;; Also: CRSW (K64R1, K64R2, K64R3, M64, M64C)
InputFromScreen = $D0

;; A pointer to the start of the cursor's logical line in screen memory.
;; Also: PNT (K64R1, K64R2, K64R3, M64, M64C)
Line = $D1

;; The cursor's column in its logical line, 0 to 79.
;; Also: PNTR (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
Column = $D3

;; Non-zero inside quotes, where the cursor and colour keys print as reversed characters instead of acting.
;; Also: QTSW (K64R1, K64R2, K64R3, C64PRG)
QuoteMode = $D4

;; The logical line's last column: 39 or 79.
;; Also: LNMX (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
LineLength = $D5

;; The cursor's row, 0 to 24.
;; Also: TBLX (K64R1, K64R2, K64R3, M64, M64C)
Row = $D6

;; The character being printed; the tape routines use the byte for theirs too (a dipole's first half, or the
;; checksum being written).
;; Also: DATA (K64R1, K64R2, K64R3, M64, M64C)
Character = $D7

.endscope

.scope Tape continued

;; Reading: the bit's first pulse, 0 for a short and 1 for a long, to compare with the second (<Editor::Character>).
FirstPulse = $D7

;; Writing: the exclusive or of the block's bytes so far, written after them as the checksum (<Editor::Character>).
WriteChecksum = $D7

.endscope

.scope Editor continued

;; How many inserted spaces are still open: until they are filled, the cursor and colour keys print as characters.
;; Also: INSRT (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
Inserts = $D8

;; The rows' links, one for each row and one more, 26 bytes to $F2.
;;
;; A link's bit 7 is set on a row that starts a logical line, clear on one that continues the row above; its low bits,
;; with <ScreenPage>'s, are the high byte of the row's address. The screen clear writes $FF after the links, as the
;; VIC-20's does to end them, but on the 64 that byte, $F3, is <ColourLine>'s low byte, which the clear sets again as it
;; clears the rows.
;; Also: LDTB1 (K64R1, K64R2, K64R3, M64, M64C)
LineLinks = $D9

;; A pointer to the cursor's logical line in the colour RAM.
;; Also: USER (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
ColourLine = $F3

;; A pointer to the keyboard table for the shift keys down: unshifted, SHIFT, the Commodore key or CTRL.
;; Also: KEYTAB (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KeyTable = $F5

.endscope

.scope Rs232 continued

;; A pointer to the 256-byte input buffer, which OPEN takes from the top of memory; a high byte of 0 means none.
;; Also: RIBUF (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
InputBuffer = $F7

;; A pointer to the 256-byte output buffer, taken the same way.
;; Also: ROBUF (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
OutputBuffer = $F9

.endscope

.scope Tape continued

;; Reading: the log of the bytes the first copy of a block had wrong, two bytes each, at the bottom of the stack page.
;; Also: BAD (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
BadBytes = $0100

.endscope

.scope Interrupts continued

;; The P that the IRQ or BRK pushed, seen as `StackedFlags,x` after <Irq> has pushed A, X and Y and taken S into X.
StackedFlags = $0104

.endscope


;; The 89-byte buffer BASIC reads a typed line into. The kernal only uses its page, in <Tape::BufferAddress>, as the
;; lowest a tape buffer may be.
;; Also: BUF (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
InputBuffer = $0200

;; Each open file's logical file number, ten entries.
;; Also: LAT (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
FileNumbers = $0259

;; Each open file's device number, beside its entry in <FileNumbers>.
;; Also: FAT (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
FileDevices = $0263

;; Each open file's secondary address, beside its entry in <FileNumbers>.
;; Also: SAT (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
FileSecondaryAddresses = $026D

;; The ten-character keyboard buffer: the keyboard scan adds to its end, and GETIN and CHRIN take from its start.
;; Also: KEYD (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KeyboardBuffer = $0277

;; The bottom of the RAM for BASIC, which <Startup::TestMemory> sets to $0800, after the screen. MEMBOT reads and sets
;; it.
;; Also: MEMSTR (K64R1, K64R2, K64R3, M64C)
MemoryStart = $0281

;; The top of the RAM for BASIC, plus one: the first byte from $0400 up that <Startup::TestMemory> cannot write and read
;; back, $A000 on a 64 without a cartridge, where reads find BASIC's ROM over the RAM.
;;
;; MEMTOP reads and sets it, and OPEN and CLOSE move it down and back up for RS-232's buffers.
;; Also: MEMSIZ (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
MemoryEnd = $0283

.scope Serial continued

;; The PET's IEEE-488 timeout switch, which SETTMO sets; the 64's serial routines never read it.
;; Also: TIMOUT (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
TimeoutFlag = $0285

.endscope


;; The colour the screen editor gives each character it prints, 0 to 15 (the COLOUR_* constants): light blue, 14,
;; from start-up. The colour keys set it.
;; Also: COLOR (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
TextColour = $0286

.scope Editor continued

;; The colour of the character the cursor covers, put back with it.
;; Also: GDCOL (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
ColourUnderCursor = $0287

.endscope


;; The page the screen starts at, which <Startup::TestMemory> sets to $04, for <ScreenMemory>.
;; Also: HIBASE (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
ScreenPage = $0288

;; The most characters <KeyboardBuffer> may hold, 10 from start-up.
;; Also: XMAX (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KeyboardBufferSize = $0289

;; Which keys repeat while held: bit 7 set, every key; bit 6 set, none; both clear, as at start-up, only space,
;; INST/DEL and the cursor keys.
;; Also: RPTFLG (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KeyRepeat = $028A

.scope Editor continued

;; Jiffies between the repeats of a held key, counted down from 4.
;; Also: KOUNT (K64R1, K64R2, K64R3, M64, M64C)
RepeatInterval = $028B

;; Jiffies before a held key starts to repeat: 16 from each new key.
;; Also: DELAY (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
RepeatDelay = $028C

.endscope


;; The shift keys down at the last scan: bit 0 SHIFT, bit 1 the Commodore key, bit 2 CTRL.
;; Also: SHFLAG (K64R1, K64R2, K64R3, M64, M64C)
ShiftKeys = $028D

.scope Editor continued

;; The shift keys at the last scan, so that holding SHIFT with the Commodore key switches the character set once.
;; Also: LSTSHF (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
LastShiftKeys = $028E

.endscope


;; The vector of the routine that picks the keyboard table for the shift keys down, <Editor::SelectKeyTable> from
;; start-up; a program can put its own here.
;; Also: KEYLOG (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KeyTableSetup = $028F

;; Whether SHIFT with the Commodore key may switch the character set: 0 lets it, $80 locks it. Printing CHR$(8)
;; locks it and CHR$(9) unlocks it.
;; Also: MODE (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
CaseSwitchLock = $0291

.scope Editor continued

;; Non-zero, as once input has a key to echo (it is 0 while input waits for one), lets a line that grows past its
;; row push the rows below it down; 0, as for output from a program, makes it take the row below instead. Despite its
;; name, non-zero is the one that scrolls.
;; Also: AUTODN (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
ScrollDownOff = $0292

.endscope

.scope Rs232 continued

;; Like a 6551's control register, the first byte of OPEN's file name: bits 0-3 the baud rate (0 for the rate in
;; <HalfBitTime>), bits 5-6 the word length (8 to 5 bits), bit 7 two stop bits.
;; Also: M51CTR (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
Control = $0293

;; Like a 6551's command register, the second byte of OPEN's file name: bit 0 the full handshake, bit 4 half duplex,
;; bits 5-7 the parity.
;; Also: M51CDR (K64R1, K64R2, K64R3, M64, M64C)
Command = $0294

;; Half a bit's time in clock cycles less <START_BIT_LATENCY>, two bytes: the count CIA 2's timer B starts from at a
;; start bit's edge, so that it runs out near the middle of the start bit.
;;
;; For a user-defined baud rate, 0 in <Control>, it is the third and fourth bytes of OPEN's file name. In 901227-01 the
;; standard rates take their counts from the baud rate table instead, and only the user-defined rate uses this; -02 and
;; -03 fill it from the table for the standard rates too (from the PAL table on a PAL 64), and work out <BitTime> from
;; it for every rate.
;; Also: M51AJB (K64R1, K64R2, K64R3, M64, M64C)
HalfBitTime = $0295

;; RS-232's status: bit 0 a parity error, bit 1 a framing error, bit 2 a byte lost to a full input buffer, bit 3 the
;; input buffer empty, bit 4 CTS missing, bit 6 DSR missing, bit 7 a break. READST clears it.
;; Also: RSSTAT (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
Status = $0297

;; The word's data bits plus one, 6 to 9, which OPEN works out from <Control>: the count each byte starts from.
;; Also: BITNUM (K64R1, K64R2, K64R3, M64, M64C)
WordBits = $0298

;; A bit's time in clock cycles for the baud rate, two bytes, which OPEN works out: twice a half bit's time from the
;; table or <HalfBitTime>, plus twice <START_BIT_LATENCY>.
;; Also: BAUDOF (K64R1, K64R2, K64R3, M64, M64C)
BitTime = $0299

;; The index in the input buffer where the next byte received goes.
;; Also: RIDBE (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
InputEnd = $029B

;; The index in the input buffer of the next byte to read.
;; Also: RIDBS (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
InputStart = $029C

;; The index in the output buffer of the next byte to send.
;; Also: RODBS (K64R1, K64R2, K64R3, M64, M64C)
OutputStart = $029D

;; The index in the output buffer where the next byte to send goes.
;; Also: RODBE (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
OutputEnd = $029E

.endscope

.scope Tape continued

;; The IRQ vector the tape routines keep while they have the interrupt, put back when they finish.
;; Also: IRQTMP (K64R1, K64R2, K64R3, C64PRG)
SavedIrq = $029F

.endscope

.scope Rs232 continued

;; The CIA 2 interrupts RS-232 has on, with bit 7 set to write to <Cia2InterruptControl>: bit 0 timer A (sending),
;; bit 1 timer B (receiving a byte's bits), bit 4 FLAG (waiting for a start bit). The 6526's mask cannot be read
;; back, as the VIC-20's 6522 could, so the routines keep it here; 0 once RS-232 is closed or paused for the tape.
;; Also: ENABL (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
EnabledInterrupts = $02A1

.endscope

.scope Tape continued

;; The value the tape routines write to <Cia1ControlA> to start timer A for a bit's timeout: loaded, started and
;; reloading, with the time-of-day clock's 50 Hz bit kept as <Run> found it.
;; Also: CASTON (K64R1, K64R2, K64R3)
TimerAControl = $02A2

;; Reading: <Cia1InterruptControl>'s flags as the read interrupt found them at the last pulse. Reading the register
;; clears them, so they are kept here for the test of bit 0, timer A's timeout.
;; Also: KIKA26 (K64R1, K64R2, K64R3)
InterruptFlags = $02A3

;; Reading: non-zero from when <SetTimeout> starts timer A until a pulse handles its timeout. The read interrupt goes on
;; to the timeout's handling when <InterruptFlags> shows that timer A has run out, or when this is 0.
;; Also: STUPID (K64R1, K64R2, K64R3)
TimeoutPending = $02A4

.endscope

.scope Editor continued

;; A row the scroll and the line insert keep while they move rows and their links. The VIC-20 keeps it in zero page;
;; the 64's longer links take that byte.
;; Also: LINTMP (K64R1, K64R2, K64R3)
LinkSave = $02A5

.endscope


;; 1 on a PAL 64, 0 on an NTSC one, which <Startup::InitializeEditor> finds at start-up from whether the VIC-II reached
;; raster line 311: only a PAL VIC-II draws that many lines. The jiffy timer's count and RS-232's bit times are chosen
;; by it, for the PAL 64's slower processor clock (985,248 Hz against NTSC's 1,022,727 Hz). 901227-01 has no such byte,
;; and times both standards as if the processor ran at 1 MHz.
;; Also: PALNTS (K64R2, K64R3)
PalSystem = $02A6

;; The IRQ's RAM vector, <Interrupts::Jiffy> from start-up; the tape routines point it at their own interrupt routines
;; while they run.
;; Also: CINV (K64R1, K64R2, K64R3, M64, M64C)
IrqVector = $0314

;; The BRK instruction's RAM vector, <Interrupts::NmiHandler::Break> from start-up, which puts the vectors, the I/O and
;; the screen back and starts BASIC warm, as STOP-RESTORE does.
;; Also: CBINV (K64R1, K64R2, K64R3, M64, M64C)
BreakVector = $0316

;; The NMI's RAM vector, <Interrupts::NmiHandler> from start-up: the RESTORE key, and CIA 2's interrupts for RS-232.
;; Also: NMINV (K64R1, K64R2, K64R3, M64, M64C)
NmiVector = $0318

;; OPEN's RAM vector, which <KernalOpen> goes through: <Channels::Open> from start-up.
;; Also: IOPEN (K64R1, K64R2, K64R3, M64, M64C)
OpenVector = $031A

;; CLOSE's RAM vector, which <KernalClose> goes through: <Channels::Close> from start-up.
;; Also: ICLOSE (K64R1, K64R2, K64R3, M64, M64C)
CloseVector = $031C

;; CHKIN's RAM vector, which <KernalSelectInput> goes through: <Channels::SelectInput> from start-up.
;; Also: ICHKIN (K64R1, K64R2, K64R3, M64, M64C)
SelectInputVector = $031E

;; CHKOUT's RAM vector, which <KernalSelectOutput> goes through: <Channels::SelectOutput> from start-up.
;; Also: ICKOUT (K64R1, K64R2, K64R3, M64, M64C)
SelectOutputVector = $0320

;; CLRCHN's RAM vector, which <KernalResetChannels> goes through: <Channels::ResetChannels> from start-up.
;; Also: ICLRCH (K64R1, K64R2, K64R3, M64, M64C)
ResetChannelsVector = $0322

;; CHRIN's RAM vector, which <KernalCharacterIn> goes through: <Channels::CharacterIn> from start-up.
;; Also: IBASIN (K64R1, K64R2, K64R3, M64, M64C)
CharacterInVector = $0324

;; CHROUT's RAM vector, which <KernalCharacterOut> goes through: <Channels::CharacterOut> from start-up.
;; Also: IBSOUT (K64R1, K64R2, K64R3, M64, M64C)
CharacterOutVector = $0326

;; STOP's RAM vector, which <KernalTestStopKey> goes through: <Channels::TestStopKey> from start-up.
;; Also: ISTOP (K64R1, K64R2, K64R3, M64, M64C)
TestStopKeyVector = $0328

;; GETIN's RAM vector, which <KernalGetInput> goes through: <Channels::GetInput> from start-up.
;; Also: IGETIN (K64R1, K64R2, K64R3, M64, M64C)
GetInputVector = $032A

;; CLALL's RAM vector, which <KernalCloseAll> goes through: <Channels::CloseAll> from start-up.
;; Also: ICLALL (K64R1, K64R2, K64R3, M64, M64C)
CloseAllFilesVector = $032C

;; LOAD's RAM vector, which <Channels::LoadThroughVector> goes through once <Channels::LoadToAddress> has kept the
;; address: <Channels::Load> from start-up.
;; Also: ILOAD (K64R1, K64R2, K64R3, M64, M64C)
LoadVector = $0330

;; SAVE's RAM vector, which <Channels::SaveThroughVector> goes through once <Channels::SaveRange> has kept the range:
;; <Channels::Save> from start-up.
;; Also: ISAVE (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
SaveVector = $0332

;; The tape buffer, 192 bytes from $033C: a file's header, or a data file's block, on its way to or from the tape.
;; <TapeBuffer> points at it.
;; Also: TBUFFR (K64R1, K64R2, K64R3), TBUFFER (M64, M64C)
TapeBufferArea = $033C

;; The screen, 1000 bytes from $0400, a row of 40 after another; <ScreenPage> says which page it starts at, and the
;; editor makes its table of the rows' low bytes from this address. The listings' RAMLOC, $0800, the first byte after
;; the screen's kilobyte, is declared but not used: <Startup::TestMemory> sets <MemoryStart> to it by number.
;; Also: VICSCN (K64R1, K64R2, K64R3, M64, M64C)
ScreenMemory = $0400

;; A cartridge's cold-start address, its first word at $8000: the reset jumps through it when <Startup::FindCartridge>
;; finds the cartridge's signature.
CartridgeColdStart = $8000

;; A cartridge's warm-start address, its second word: the NMI handler jumps through it for the RESTORE key when the
;; cartridge's signature is there.
CartridgeWarmStart = $8002

;; Where a cartridge has the five bytes of its signature, `CBM` with the letters' high bits set and then `80`, after
;; its two start addresses.
CartridgeSignatureArea = $8004

;; BASIC's cold-start address, the first word of its ROM: the reset starts BASIC through it.
BasicColdStart = $A000

;; BASIC's warm-start address, the second word of its ROM, which STOP-RESTORE and BRK start BASIC through.
BasicWarmStart = $A002

;; The VIC-II's first register, which the editor's start-up table is loaded into, all 47 at once.
;; Also: VICREG (K64R1, K64R2, K64R3)
VicRegisters = $D000

;; The eight sprites' positions, two bytes each: sprite n's X (its low eight bits) at this address plus 2n, and its Y
;; at plus 2n + 1. *Mapping the Commodore 64* names them SP0X and SP0Y to SP7X and SP7Y (M64, M64C).
VicSpritePositions = $D000

;; Bit n: bit 8 of sprite n's X.
;; Also: MSIGX (M64)
VicSpritesXHigh = $D010

;; Bits 0-2: the vertical scroll; bit 3: 25 rows, not 24; bit 4: the display on (clear shows only the border's
;; colour, and the VIC-II takes no cycles from the processor for the screen, which the tape routines need while they
;; run); bit 5: bitmap mode; bit 6: extended background colour mode; bit 7: bit 8 of the raster line, read, or of the
;; raster interrupt's line, written.
;; Also: SCROLY (M64, M64C)
VicControl1 = $D011

;; Read, bits 0-7 of the line the VIC-II is drawing; written, bits 0-7 of the line that raises the raster interrupt.
;; Also: RASTER (M64, M64C)
VicRaster = $D012

;; The light pen's horizontal position, in steps of 2 pixels, read only.
;; Also: LPENX (M64, M64C)
VicLightPenX = $D013

;; The light pen's vertical position, read only.
;; Also: LPENY (M64, M64C)
VicLightPenY = $D014

;; Bit n: sprite n shown.
;; Also: SPENA (M64, M64C)
VicSpritesOn = $D015

;; Bits 0-2: the horizontal scroll; bit 3: 40 columns, not 38; bit 4: multicolour mode.
;; Also: SCROLX (M64, M64C)
VicControl2 = $D016

;; Bit n: sprite n twice as tall.
;; Also: YXPAND (M64, M64C)
VicSpritesTall = $D017

;; Bits 1-3: where the character patterns are in the VIC-II's 16K, in steps of 2K; bits 4-7: where the screen is, in
;; steps of 1K. Start-up writes <Editor::VIC_MEMORY_START>, $14, the screen at $0400 and the upper case and graphics
;; set; bit 1 switches to the lower and upper case set.
;; Also: VMCSB (M64, M64C)
VicMemorySetup = $D018

;; The interrupt flags: bit 0 the raster line, bit 1 a sprite meeting the foreground, bit 2 two sprites meeting, bit
;; 3 the light pen; bit 7 set while an enabled one is. Writing a bit as 1 clears it.
;; Also: VICIRQ (M64)
VicInterruptFlags = $D019

;; The interrupt enable bits, as <VicInterruptFlags>'s bits 0-3, whose sources make IRQs. The kernal leaves them off.
;; Also: IRQMSK (M64)
VicInterruptEnable = $D01A

;; Bit n: sprite n behind the foreground.
;; Also: SPBGPR (M64, M64C)
VicSpritesBehind = $D01B

;; Bit n: sprite n in multicolour.
;; Also: SPMC (M64, M64C)
VicSpritesMulticolour = $D01C

;; Bit n: sprite n twice as wide.
;; Also: XXPAND (M64, M64C)
VicSpritesWide = $D01D

;; Bit n: sprite n has met another sprite; reading clears it.
;; Also: SPSPCL (M64, M64C)
VicSpriteCollisions = $D01E

;; Bit n: sprite n has met the foreground; reading clears it.
;; Also: SPBGCL (M64, M64C)
VicSpriteForegroundCollisions = $D01F

;; The border's colour, light blue (14) from start-up.
;; Also: EXTCOL (M64, M64C)
VicBorderColour = $D020

;; The background's colour, blue (6) from start-up.
;; Also: BGCOL0 (M64, M64C)
VicBackgroundColour = $D021

;; The first other background colour, for multicolour and extended background colour modes.
;; Also: BGCOL1 (M64, M64C)
VicBackgroundColour1 = $D022

;; The second other background colour.
;; Also: BGCOL2 (M64, M64C)
VicBackgroundColour2 = $D023

;; The third other background colour, for extended background colour mode.
;; Also: BGCOL3 (M64, M64C)
VicBackgroundColour3 = $D024

;; The first colour all multicolour sprites share.
;; Also: SPMC0 (M64, M64C)
VicSpriteMulticolour0 = $D025

;; The second colour all multicolour sprites share.
;; Also: SPMC1 (M64, M64C)
VicSpriteMulticolour1 = $D026

;; The eight sprites' own colours, sprite n's at this address plus n. *Mapping the Commodore 64* names them SP0COL to
;; SP7COL (M64, M64C).
VicSpriteColours = $D027

;; The SID's first register, its first voice's.
;; Also: SIDREG (K64R1, K64R2, K64R3)
SidRegisters = $D400

;; The first voice's registers, a `SidVoice`. *Mapping the Commodore 64* names them FRELO1, FREHI1, PWLO1, PWHI1,
;; VCREG1, ATDCY1 and SUREL1 (M64, M64C).
SidVoice1 = $D400

;; The second voice's registers, a `SidVoice`. *Mapping the Commodore 64* names them FRELO2, FREHI2, PWLO2, PWHI2,
;; VCREG2, ATDCY2 and SUREL2 (M64, M64C).
SidVoice2 = $D407

;; The third voice's registers, a `SidVoice`. *Mapping the Commodore 64* names them FRELO3, FREHI3, PWLO3, PWHI3,
;; VCREG3, ATDCY3 and SUREL3 (M64, M64C).
SidVoice3 = $D40E

;; Bits 0-2 of the filter's cutoff frequency.
;; Also: CUTLO (M64, M64C)
SidFilterCutoff = $D415

;; Bits 3-10 of the filter's cutoff frequency.
;; Also: CUTHI (M64, M64C)
SidFilterCutoffHigh = $D416

;; Bits 0-2 and 3: the voices and the external input that go through the filter; bits 4-7: its resonance.
;; Also: RESON (M64, M64C)
SidFilterRouting = $D417

;; Bits 0-3: the volume, which start-up sets to 0; bits 4-6: the filter's low-pass, band-pass and high-pass modes; bit
;; 7: the third voice off.
;; Also: SIGVOL (M64, M64C)
SidVolume = $D418

;; The first paddle's position, read only.
;; Also: POTX (M64, M64C)
SidPaddleX = $D419

;; The second paddle's position, read only.
;; Also: POTY (M64, M64C)
SidPaddleY = $D41A

;; The top eight bits of the third voice's waveform, read only.
;; Also: RANDOM (M64, M64C)
SidVoice3Output = $D41B

;; The third voice's envelope, read only.
;; Also: ENV3 (M64, M64C)
SidVoice3Envelope = $D41C

;; The colour RAM, $D800-$DBFF, four bits for each screen byte: a character's colour is at this address plus the
;; character's place in the screen. The editor makes a row's colour pointer from the row's screen address, keeping its
;; low ten bits.
;; Also: VICCOL (K64R1, K64R2, K64R3)
ColourMemory = $D800

;; CIA 1's port A: the keyboard's columns out, and joystick 2's lines in (bits 0-4, clear while pressed).
;; Also: D1PRA (K64R1, K64R2, K64R3), CIAPRA (M64, M64C)
Cia1PortA = $DC00

;; CIA 1's port A by its job in the keyboard scan: the columns, one driven low at a time.
;; Inherit: <Cia1PortA>
;; Also: COLM (K64R1, K64R2, K64R3)
KeyboardColumns = $DC00

;; CIA 1's port B: the keyboard's rows in, and joystick 1's lines (bits 0-4, clear while pressed).
;; Also: D1PRB (K64R1, K64R2, K64R3), CIAPRB (M64, M64C)
Cia1PortB = $DC01

;; CIA 1's port B by its job in the keyboard scan: the rows, a bit clear for each key down in the driven columns.
;; Inherit: <Cia1PortB>
;; Also: ROWS (K64R1, K64R2, K64R3)
KeyboardRows = $DC01

;; CIA 1's port A direction register: every bit an output, for the keyboard's columns.
;; Also: D1DDRA (K64R1, K64R2, K64R3), CIDDRA (M64, M64C)
Cia1DirectionA = $DC02

;; CIA 1's port B direction register: every bit an input, for the keyboard's rows.
;; Also: D1DDRB (K64R1, K64R2, K64R3), CIDDRB (M64, M64C)
Cia1DirectionB = $DC03

;; CIA 1's timer A, low byte: the jiffy interrupt, about 60 times a second, and while the tape reads its pulse timeouts.
;; Reading gives the count; writing sets the latch it is loaded from.
;; Also: D1T1L (K64R1, K64R2, K64R3), TIMALO (M64, M64C)
Cia1TimerA = $DC04

;; CIA 1's timer A, high byte.
;; Also: D1T1H (K64R1, K64R2, K64R3), TIMAHI (M64, M64C)
Cia1TimerAHigh = $DC05

;; CIA 1's timer B, low byte: the tape's reading measures the time between pulses on it, and its writing times each
;; pulse with it; the serial bus times its timeouts with it.
;; Also: D1T2L (K64R1, K64R2, K64R3), TIMBLO (M64, M64C)
Cia1TimerB = $DC06

;; CIA 1's timer B, high byte.
;; Also: D1T2H (K64R1, K64R2, K64R3), TIMBHI (M64, M64C)
Cia1TimerBHigh = $DC07

;; CIA 1's time-of-day clock, tenths of a second in BCD; not used.
;; Also: D1TOD1 (K64R1, K64R2, K64R3), TODTEN (M64, M64C)
Cia1TimeOfDayTenths = $DC08

;; CIA 1's time-of-day clock, seconds in BCD; not used.
;; Also: D1TODS (K64R1, K64R2, K64R3), TODSEC (M64, M64C)
Cia1TimeOfDaySeconds = $DC09

;; CIA 1's time-of-day clock, minutes in BCD; not used.
;; Also: D1TODM (K64R1, K64R2, K64R3), TODMIN (M64, M64C)
Cia1TimeOfDayMinutes = $DC0A

;; CIA 1's time-of-day clock, hours in BCD with bit 7 for PM; not used.
;; Also: D1TODH (K64R1, K64R2, K64R3), TODHRS (M64, M64C)
Cia1TimeOfDayHours = $DC0B

;; CIA 1's serial data register, its shift register; not used.
;; Also: D1SDR (K64R1, K64R2, K64R3), CIASDR (M64, M64C)
Cia1SerialData = $DC0C

;; CIA 1's interrupt control register. Read, the flags (the CIA_INTERRUPT_* bits: timer A, timer B, and FLAG, the
;; cassette's read line), with bit 7 set while an enabled one is; reading clears them. Written, it turns sources on
;; or off.
;; Also: D1ICR (K64R1, K64R2, K64R3), CIAICR (M64, M64C)
Cia1InterruptControl = $DC0D

;; CIA 1's control register A: timer A's start, one-shot and load bits (the CIA_TIMER_* constants), and bit 7, the
;; time-of-day clock's 50 Hz input.
;; Also: D1CRA (K64R1, K64R2, K64R3), CIACRA (M64, M64C)
Cia1ControlA = $DC0E

;; CIA 1's control register B: timer B's start, one-shot and load bits.
;; Also: D1CRB (K64R1, K64R2, K64R3), CIACRB (M64, M64C)
Cia1ControlB = $DC0F

;; CIA 2's port A: bits 0-1 the VIC-II's 16K bank, inverted (%11 picks the first, $0000-$3FFF), bit 2 RS-232's sent
;; data, bits 3-5 the serial bus's ATN, CLK and DATA out, bits 6-7 its CLK and DATA in (the CIA2_* constants).
;; Also: D2PRA (K64R1, K64R2, K64R3), CI2PRA (M64, M64C)
Cia2PortA = $DD00

;; CIA 2's port B: the user port's eight lines, which RS-232 uses for its received data (bit 0) and its handshake
;; signals: RTS (bit 1) and DTR (bit 2) out, and RI (bit 3), DCD (bit 4), CTS (bit 6) and DSR (bit 7) in.
;; Also: D2PRB (K64R1, K64R2, K64R3), CI2PRB (M64, M64C)
Cia2PortB = $DD01

;; CIA 2's port A direction register: start-up makes bits 0-5 outputs and the bus's two inputs inputs.
;; Also: D2DDRA (K64R1, K64R2, K64R3), C2DDRA (M64C)
Cia2DirectionA = $DD02

;; CIA 2's port B direction register: every line an input from start-up; RS-232 makes RTS and DTR outputs.
;; Also: D2DDRB (K64R1, K64R2, K64R3), C2DDRB (M64C)
Cia2DirectionB = $DD03

;; CIA 2's timer A, low byte: RS-232's bit timer for sending.
;; Also: D2T1L (K64R1, K64R2, K64R3), TI2ALO (M64, M64C)
Cia2TimerA = $DD04

;; CIA 2's timer A, high byte.
;; Also: D2T1H (K64R1, K64R2, K64R3), TI2AHI (M64, M64C)
Cia2TimerAHigh = $DD05

;; CIA 2's timer B, low byte: RS-232's bit timer for receiving.
;; Also: D2T2L (K64R1, K64R2, K64R3), TI2BLO (M64, M64C)
Cia2TimerB = $DD06

;; CIA 2's timer B, high byte.
;; Also: D2T2H (K64R1, K64R2, K64R3), TI2BHI (M64, M64C)
Cia2TimerBHigh = $DD07

;; CIA 2's time-of-day clock, tenths of a second in BCD; not used.
;; Also: D2TOD1 (K64R1, K64R2, K64R3), TO2TEN (M64, M64C)
Cia2TimeOfDayTenths = $DD08

;; CIA 2's time-of-day clock, seconds in BCD; not used.
;; Also: D2TODS (K64R1, K64R2, K64R3), TO2SEC (M64, M64C)
Cia2TimeOfDaySeconds = $DD09

;; CIA 2's time-of-day clock, minutes in BCD; not used.
;; Also: D2TODM (K64R1, K64R2, K64R3), TO2MIN (M64, M64C)
Cia2TimeOfDayMinutes = $DD0A

;; CIA 2's time-of-day clock, hours in BCD with bit 7 for PM; not used.
;; Also: D2TODH (K64R1, K64R2, K64R3), TO2HRS (M64, M64C)
Cia2TimeOfDayHours = $DD0B

;; CIA 2's serial data register, its shift register; not used.
;; Also: D2SDR (K64R1, K64R2, K64R3), CI2SDR (M64, M64C)
Cia2SerialData = $DD0C

;; CIA 2's interrupt control register, as <Cia1InterruptControl>: RS-232's timer A (sending), timer B (receiving)
;; and FLAG (a start bit's edge on the received data). The RESTORE key's NMI does not come through it, so the NMI
;; handler tells the two apart by bit 7.
;; Also: D2ICR (K64R1, K64R2, K64R3), CI2ICR (M64, M64C)
Cia2InterruptControl = $DD0D

;; CIA 2's control register A, as <Cia1ControlA>.
;; Also: D2CRA (K64R1, K64R2, K64R3), CI2CRA (M64, M64C)
Cia2ControlA = $DD0E

;; CIA 2's control register B, as <Cia1ControlB>.
;; Also: D2CRB (K64R1, K64R2, K64R3), CI2CRB (M64, M64C)
Cia2ControlB = $DD0F

.scope Rs232 continued

;; Takes a good start bit, in 901227-03: stops waiting for start bits, and starts the byte's parity at 1.
;;
;; <ReceiveBit::StartBit>, which takes a start bit, jumps here in -03, where -01 and -02 only clear <WaitingForStart>
;; and return. Those never set <ReceivedParity>, the parity worked out from the bits received, so each byte's was worked
;; out on top of what the bytes before it left there; -03 starts each byte's at 1.
;; In: A = 0, the start bit's level
;; Out: WaitingForStart = 0, ReceivedParity = 1, A = 1
;; Keeps: X, Y
;; Also: PRTYP (K64R3)
BeginByte = $E4D3

.endscope

.scope Editor continued

;; Gives a cleared character its colour in the colour RAM, in 901227-02 and -03: <ClearRow>, which clears a screen line,
;; calls it for each column.
;;
;; In 901227-02 the colour is the background's, from <VicBackgroundColour>, so that a character poked into a cleared
;; line stays invisible until it is given a colour. 901227-03 uses the cursor's colour, <TextColour>. Commodore's -02
;; and -03 listings both say the patch prevents a white flash, against 901227-01, which stores white in <ClearRow>
;; itself.
;; In: Y = the column, ColourLine = the line's address in the colour RAM
;; Out: A = the colour, (ColourLine),Y = A
;; Keeps: X, Y
;; Also: CPATCH (K64R2, K64R3)
ClearCharacterColour = $E4DA

.endscope

.scope Tape continued

;; Waits, in 901227-02 and -03, after the tape's FOUND message has shown a file's name: until a key in the STOP key's
;; column is down (the space bar, C=, CTRL, Q, 1, 2, the left arrow or STOP) or the jiffy clock's middle byte reaches
;; A + 2 + carry.
;;
;; The middle byte, <JiffyClock> + 1, counts once every 256 jiffies, about 4.3 seconds. The tape calls this with that
;; byte in A and carry set, so the wait is between 8.5 and 12.8 seconds, the listing's "8 to 13 sec". 901227-01 waits
;; for the key with no time limit.
;; In: A = the clock's middle byte now, carry = set to wait one count more, StopKeyRow = the rows of the STOP key's
;;   column, as the IRQ reads them
;; Out: zero = clear for a key, set for the time, Y = <StopKeyRow> plus 1 (0 for the time)
;; Keeps: X
;; Also: FPATCH (K64R2, K64R3)
WaitForKeyOrTimeout = $E4E0

.endscope

.scope Tape continued
.scope WaitForKeyOrTimeout

;; Until a key or the time.
;; Also: FPAT00 (K64R2, K64R3)
Wait = $E4E2

;; Returns.
;; Also: FPAT01 (K64R2, K64R3)
Done = $E4EB

.endscope
.endscope

.scope Rs232 continued

;; Half a bit's time, in clock cycles, for each of the baud rates <Control> can ask for, 50 to 2400 (codes 1 to 10), on
;; a PAL 64, in 901227-02 and -03, less <START_BIT_LATENCY>; <BaudRates> has the NTSC ones. RS-232's OPEN copies the
;; entry for the standard <PalSystem> gives into <HalfBitTime>, and <SetBitTime> works the bit time out from it.
;;
;; The PAL 64's processor runs at 985248 Hz, and each entry is that clock over twice the baud rate, as Commodore's
;; listing rounds it. A code of 11 to 15 reads the code after the table, the screen editor's first routines.
;; Also: BAUDOP (K64R2, K64R3)
PalBaudRates = $E4EC

.endscope

.scope Editor continued

;; The kernal call IOBASE: X and Y are the address of CIA 1, $DC00, so a program finds the I/O through the call
;; rather than by a fixed address.
;; Commodore's listings and *Mapping the Commodore 64* name it IOBASE (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalIoBase>.
;; Out:   X = $00, the low byte, Y = $DC, the high byte
;; Keeps: A
IoBase = $E500

;; The kernal call SCREEN: the screen's size, 40 columns by 25 rows.
;; *Mapping the Commodore 64* names it SCREEN (M64, M64C), the name of <KernalScreenSize>.
;; Out:   X = 40, the columns, Y = 25, the rows
;; Keeps: A
;; Also: SCRORG (K64R1, K64R2, K64R3)
ScreenSize = $E505

;; The kernal call PLOT: reads the cursor's place, or moves the cursor.
;;
;; With carry clear the cursor moves to row X, column Y, which are not checked, and returns them as <Plot::Read>
;; does, so Y then is the column in the logical line: Y plus 40 when row X continues the line above.
;; Commodore's listings and *Mapping the Commodore 64* name it PLOT (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalPlot>.
;; In:    carry = set to read the place, clear to move the cursor, X = the row, Y = the column (to move)
;; Out:   X = the cursor's row, 0-24, Y = its column in its logical line, 0-79
;; Keeps: carry
Plot = $E50A

.endscope

.scope Editor continued
.scope Plot

;; Reads the cursor's place back.
;; Also: PLOT10 (K64R1, K64R2, K64R3)
Read = $E513

.endscope
.endscope

.scope Editor continued

;; CINT: resets the devices and the VIC-II, sets the editor's variables, and clears the screen.
;;
;; The reset and the jump table's CINT entry call it, directly in -01 and through start-up's PAL test in -02 and -03;
;; BRK and RUN/STOP with RESTORE call it directly.
;; Commodore's listings and *Mapping the Commodore 64* name it CINT (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalInitializeEditor>.
;; In:    ScreenPage = the screen's page, $04 from the RAM test at start-up
Initialize = $E518

;; Clears the screen: makes every row a line of its own, fills every row with spaces, and homes the cursor.
;;
;; The rows' colour is white in -01, the background colour in -02, and the text colour in -03 (<ClearRow>). Called
;; by CLR, shifted HOME.
;;
;; The 64's 26 links fill $D9-$F2, so the end marker this writes after them lands in <ColourLine>'s low byte, $F3, which
;; the first <ClearRow> overwrites: a slip from the VIC-20's code, where the marker follows its 24 links. The searches
;; down the links stop at the 26th, a line's start that nothing clears, before they would reach it.
;; In:    ScreenPage = the screen's page
;; Also: CLSR (K64R1, K64R2, K64R3)
ClearScreen = $E544

.endscope

.scope Editor continued
.scope ClearScreen

;; Each row's link: a line's start, in the page the row starts in. 26 links, the last for a row just below the
;; screen, where the cursor may be for a moment before the screen scrolls.
;; Also: LPS1 (K64R1, K64R2, K64R3)
NextLink = $E54D

;; The next row starts in the same page as this one.
;; Also: LPS2 (K64R1, K64R2, K64R3)
SamePage = $E555

;; Clears the rows, from the bottom one up.
;; Also: CLEAR1 (K64R1, K64R2, K64R3)
NextRow = $E560

.endscope
.endscope

.scope Editor continued

;; HOME: moves the cursor to the top left.
;; Out:   Row = 0, Column = 0, Line = the top row's address, LineLength = the line's last column, ColourLine = the
;;          line's colour address (-03 only)
;; Also: NXTD (K64R1, K64R2, K64R3)
Home = $E566

;; Finds the logical line the cursor is in, from <Row> and <Column>: the line's first row, the cursor's column in the
;; line, and the line's length.
;;
;; -03 points <ColourLine> at the line's colour too, through <SetColourPointer>, so that DEL from a line's first column
;; colours the line it goes to (<ScreenOut::NoInserts>); -01 and -02 leave <ColourLine> as it was, and return with
;; A = <LineLength>. To make room, -03 sets <Line> through <SetLinePointer>, the same code -01 and -02 have here.
;; In:    Row = the cursor's row, Column = its column in that row, or in the line from that row
;; Out:   Line = the line's first row's address, Column = the cursor's column in the line, LineLength = the line's last
;;          column, 39 or 79, ColourLine = the line's colour address (-03 only), A = <LineLength> (-01 and -02) or
;;          <ColourLine>'s high byte (-03), X = the row after the line, negative = set, zero = clear
;; Also: STUPT (K64R1, K64R2, K64R3)
PlaceCursor = $E56C

.endscope

.scope Editor continued
.scope PlaceCursor

;; Back up to the line's first row, adding 40 to the column for each row above the cursor's.
;; Also: FNDSTR (K64R1, K64R2, K64R3)
FindLineStart = $E570

;; The line's first row is row X: <Line> = its address, from the page in its link and the low byte in <RowStarts>.
;; Also: STOK (K64R1, K64R2, K64R3)
LineStartFound = $E57C

;; On down the rows that continue the line, adding 40 to its length for each.
;; Also: FNDEND (K64R1, K64R2, K64R3)
FindLineEnd = $E582

;; <LineLength> = the line's last column; -03 then points <ColourLine> at the line's colour.
;; Also: STDONE (K64R1, K64R2, K64R3)
Done = $E58C

.endscope
.endscope

.scope Editor continued

;; -03's patch for keyboard input: leaves X alone when it is the input row, <InputRow>, and otherwise backs it up to the
;; first row of its line, for <Input> to compare with the input row.
;;
;; -01 and -02 always back up (<AdvanceCursor::FindLineStart>), so when input started on a line's second row, after a
;; prompt longer than a row, the row they find is never the input row, and the answer is read from the line's start,
;; prompt and all. Commodore's listing calls it the fix for INPUT with a prompt past 40 characters.
;; In:    X = the cursor's row
;; Out:   X = the cursor's row, if it is <InputRow>, or the first row of its line, with Line = that row's address
;; Keeps: Y
;; Also: FINPUT (K64R3)
FindInputRow = $E591

.endscope

.scope Editor continued
.scope FindInputRow

;; The cursor is on the input row: returns.
;; Also: FINPUX (K64R3)
Done = $E598

.endscope
.endscope

.scope Editor continued

;; Resets the devices and the VIC-II and homes the cursor, without clearing the screen.
;;
;; Nothing in the ROM calls it; the listing calls it the 'PANIC NMI ENTRY'.
;; Also: VPAN (K64R1, K64R2, K64R3)
ResetScreen = $E59A

;; Makes the screen the output device and the keyboard the input device, and resets the VIC-II's registers.
;; Out:   OutputDevice = 3, the screen, InputDevice = 0, the keyboard, X = 0
;; Keeps: Y
;; Also: PANIC (K64R1, K64R2, K64R3)
ResetDevices = $E5A0

;; Loads the VIC-II's 47 registers from <VicSetup>.
;;
;; The table has 46 bytes, so the last register, sprite 7's colour, takes the byte after it: <RunKeyText>'s L, $4C,
;; which makes the colour 12, grey. A slip; no sprite is on at start-up.
;; Out:   X = 0
;; Keeps: Y
;; Also: INITV (K64R1, K64R2, K64R3)
InitializeVic = $E5A8

.endscope

.scope Editor continued
.scope InitializeVic

;; Each register, from the last.
;; Also: PX4 (K64R1, K64R2, K64R3)
Next = $E5AA

.endscope
.endscope

.scope Editor continued

;; Takes the first key from the keyboard buffer and moves the others up.
;;
;; The buffer must hold a key. The caller masks interrupts, so the keyboard scan does not add a key meanwhile; this
;; enables them again. GETIN from the keyboard comes here.
;; In:    KeyboardBufferCount = the keys in the buffer, 1 or more, interrupt = set
;; Out:   A = the key, Y = the key, carry = clear, interrupt = clear
;; Also: LP2 (K64R1, K64R2, K64R3, M64, M64C)
TakeKey = $E5B4

.endscope

.scope Editor continued
.scope TakeKey

;; Moves each key up one.
;; Also: LP1 (K64R1, K64R2, K64R3)
Shift = $E5B9

.endscope
.endscope

.scope Editor continued

;; CHRIN from the keyboard: the screen editor's line input.
;;
;; It prints each key typed (moving the cursor, editing the screen), until RETURN; then it reads the logical line the
;; cursor is in back from the screen, a character each call. The routine starts at the echo of a typed key; callers
;; enter at <Input::NextCharacter>, which saves X and Y for the return. When the cursor's line starts on <InputRow>, as
;; when INPUT's prompt is on it, the line is read from <InputColumn>, past the prompt; otherwise from its start. -03
;; also takes the line from <InputColumn> when the cursor is on <InputRow> itself, the line's second row when a prompt
;; filled the first (`FindInputRow`). Trailing spaces are left off. With the screen as the input device, CHRIN sets
;; <LineEnd> to the line's last column, so that column comes back as RETURN.
;; In:    A = the key to print (at the start), InputRow = the row input started on, InputColumn = the column
;; Out:   A = the character, RETURN at the line's end, carry = clear
;; Keeps: X, Y
;; Entry:
;;   NextCharacter = CHRIN's entry: the line's next character, after waiting for the line to be typed if none is
;;     being read (<InputFromScreen> = 0).
;; Also: LOOP4 (K64R1, K64R2, K64R3)
Input = $E5CA

.endscope

.scope Editor continued
.scope Input

;; Waits for a key in the buffer, with the cursor blinking; while it waits <ScrollDownOff> is 0, and with a key it
;; is non-zero, so a line typed past a row's end opens a new row below.
;; Also: LOOP3 (K64R1, K64R2, K64R3)
WaitForKey = $E5CD

;; The cursor is off: takes the key.
;; Also: LP21 (K64R1, K64R2, K64R3)
CursorRestored = $E5E7

;; Copies <RunKeyText> into the buffer, from its last character, and waits again.
;; Also: LP23 (K64R1, K64R2, K64R3)
TypeRun = $E5F3

;; Any key but RETURN is printed, and the wait goes on.
;; Also: LP22 (K64R1, K64R2, K64R3)
NotRun = $E5FE

;; RETURN: back from the line's last column past the trailing spaces. Column 0 is not looked at.
;; Also: CLP5 (K64R1, K64R2, K64R3)
FindLineEnd = $E606

;; <LineEnd> = the column after the last character. The line is then read from its start, or from <InputColumn> if
;; it is the line input started on.
;; Also: CLP6 (K64R1, K64R2, K64R3)
LineEndFound = $E60F

;; CHRIN's entry: saves Y and X, then waits for a line unless one is being read.
;; Also: LOOP5 (K64R1, K64R2, K64R3)
NextCharacter = $E632

;; Reads the screen code at <Column> and converts it to a character code.
;; Also: LOP5 (K64R1, K64R2, K64R3)
ReadScreen = $E63A

;; Keeps the screen code in <Character>, whose bits 5-7 the conversion tests.
;; Also: NOTONE (K64R1, K64R2, K64R3)
SaveScreenCode = $E63E

;; The code's bits 0-5 stay. Shifted, <Character> gives the code's bit 7 (reversed) in carry, its bit 6 (shifted) in
;; negative and its bit 5 in overflow; a shifted screen code is a shifted character.
;; Also: LOP51 (K64R1, K64R2, K64R3)
Convert = $E640

;; Inside quotes, a reversed screen code skips the letters' bit: $00-$1F come back as the control codes $00-$1F,
;; and $40-$5F as $80-$9F.
;; Also: LOP54 (K64R1, K64R2, K64R3)
CheckShift = $E64A

;; Screen codes with bit 5 clear are the letters: $00-$1F become $40-$5F, and the shifted $40-$5F become $C0-$DF.
;; Codes with bit 5 set, $20-$3F and $60-$7F, become $20-$3F and $A0-$BF.
;; Also: LOP52 (K64R1, K64R2, K64R3)
CheckGraphic = $E650

;; The cursor moves on a column, and a quote turns quote mode on or off. The column at <LineEnd> comes back as
;; RETURN.
;; Also: LOP53 (K64R1, K64R2, K64R3)
Converted = $E654

;; The line's end: reading from the screen is over. RETURN is printed if the screen is the input device, or if the
;; output goes elsewhere: not when the keyboard is the input and the screen the output.
;; Also: CLP2 (K64R1, K64R2, K64R3)
LineDone = $E65D

;; Prints RETURN.
;; Also: CLP2A (K64R1, K64R2, K64R3)
EchoReturn = $E66F

;; A = RETURN, to return.
;; Also: CLP21 (K64R1, K64R2, K64R3)
EndOfLine = $E672

;; Restores X and Y and returns the character, with pi as <PI_CHARACTER>.
;; Also: CLP1 (K64R1, K64R2, K64R3)
Return = $E674

;; Carry clear, and returns.
;; Also: CLP7 (K64R1, K64R2, K64R3)
NotPi = $E682

.endscope
.endscope

.scope Editor continued

;; A quote turns quote mode on or off.
;; In:    A = the character
;; Out:   QuoteMode = toggled, for a quote
;; Keeps: A, X, Y
;; Also: QTSWC (K64R1, K64R2, K64R3)
ToggleQuote = $E684

.endscope

.scope Editor continued
.scope ToggleQuote

;; Returns.
;; Also: QTSWL (K64R1, K64R2, K64R3)
Done = $E690

.endscope
.endscope

.scope Editor continued

;; <ScreenOut>'s last step for a character with bit 7 set: adds <SCREEN_SHIFTED> to its screen code, then shows it as
;; <ShowCharacter::Unshifted> does.
;;
;; It is jumped to, inside <ScreenOut>, with its A, X and Y on the stack, and returns from it through
;; <ShowCharacter::Finish>.
;; In:    A = the character without bit 7, $20-$7F (at <ShowCharacter::Unshifted> and <ShowCharacter::Reversed>,
;;          the screen code)
;; Out:   A = the character <ScreenOut> was given, X = its X, Y = its Y, carry = clear, interrupt = clear
;; Entry:
;;   Unshifted = Shows the screen code as it is, reversed after RVS ON.
;;   Reversed = Shows the screen code reversed: a control code in quote mode or in an insert.
;;   Finish = <ScreenOut>'s return: restores Y, X and A, with carry clear and interrupts enabled; while inserts are
;;     open, quote mode is turned off. <ScreenOut> and the routines it jumps to end here.
;; Also: NXT33 (K64R1, K64R2, K64R3)
ShowCharacter = $E691

.endscope

.scope Editor continued
.scope ShowCharacter

;; Shows the screen code as it is, reversed after RVS ON.
;; Also: NXT3 (K64R1, K64R2, K64R3)
Unshifted = $E693

;; Shows the screen code reversed: a control code in quote mode or in an insert.
;; Also: NC3 (K64R1, K64R2, K64R3)
Reversed = $E697

;; A character typed into an insert uses one of the spaces it opened.
;; Also: NVS (K64R1, K64R2, K64R3)
UseInsert = $E699

;; Puts it at the cursor in <TextColour>, and moves the cursor on.
;; Also: NVS1 (K64R1, K64R2, K64R3)
Show = $E69F

;; <ScreenOut>'s return: restores Y, X and A, with carry clear and interrupts enabled; while inserts are open, quote
;; mode is turned off. <ScreenOut> and the routines it jumps to end here.
;; Also: LOOP2 (K64R1, K64R2, K64R3)
Finish = $E6A8

;; Restores X and A.
;; Also: LOP2 (K64R1, K64R2, K64R3)
RestoreRegisters = $E6B0

.endscope
.endscope

.scope Editor continued

;; Moves the cursor on after a character is put on the screen, growing the line by a row past its last column.
;;
;; A line grows to two rows: while typing (<ScrollDownOff> non-zero) <InsertLine> opens a new row below; otherwise, as
;; when a program prints, the row below joins the line as it is, and the screen scrolls first if the line is at the
;; bottom. A line already 80 long ends, and the cursor goes to the next line.
;; In:    Column = the cursor's column, LineLength = the line's last column
;; Out:   Column = the cursor's new column, Row = its row, Line = its line's address,
;;   LineLength = the line's last column
;; Entry:
;;   JoinRow = Joins row X to the line above, makes the row below a line's start, and adds a row to <LineLength>
;;     (<InsertLine> enters here).
;;   FindLineStart = Points <Line> at the first row of row X's line (<Input> calls it in -01 and -02).
;; Also: WLOGIC (K64R1, K64R2, K64R3)
AdvanceCursor = $E6B6

.endscope

.scope Editor continued
.scope AdvanceCursor

;; The line takes the row below as it is; if the cursor has gone below the bottom row (to row 25), the screen
;; scrolls up first.
;; Also: WLOG20 (K64R1, K64R2, K64R3)
GrowLine = $E6CD

;; Joins row X to the line above, and makes the row below a line's start, in case it continued the line row X
;; belonged to (<InsertLine> enters here). The VIC-20 does the second step in a patch; the 64 has it in place.
;; Also: WLOG30 (K64R1, K64R2, K64R3)
JoinRow = $E6DA

;; Back to the first row of row X's line, which <SetLinePointer> points <Line> at (<Input> calls it in -01 and -02,
;; `FindInputRow` in -03). Row 0 is taken as a start without looking at its link.
;; Also: FINDST (K64R1, K64R2, K64R3)
FindLineStart = $E6ED

;; <Line> = that row's address.
;; Also: FINX (K64R1, K64R2, K64R3)
LineStartFound = $E6F4

;; The line is already 80 characters: the cursor goes to the next line's start.
;; Also: WLOG10 (K64R1, K64R2, K64R3)
LineFull = $E6F7

;; Returns.
;; Also: WLGRTS (K64R1, K64R2, K64R3)
Done = $E700

.endscope
.endscope

.scope Editor continued

;; Cursor left, or DEL, from the first column of a logical line: to the last column of the line above.
;;
;; On the top row it stays at column 0 and ends <ScreenOut>, dropping the caller's return.
;; In:    Row = the cursor's row
;; Out:   Row = the row above, Line = its line's address, LineLength = that line's last column, Column = the same,
;;          Y = the same, ColourLine = the line's colour address (-03 only)
;; Also: BKLN (K64R1, K64R2, K64R3)
BackUpRow = $E701

.endscope

.scope Editor continued
.scope BackUpRow

;; The row above, at its line's last column.
;; Also: BKLN1 (K64R1, K64R2, K64R3)
Previous = $E70B

.endscope
.endscope


;; CHROUT to the screen: prints a character at the cursor, or carries out a control code: the cursor keys, HOME and
;; CLR, DEL and INST, RVS ON and OFF, the colours and the character sets.
;;
;; Inside quotes, and in the spaces INST opens, the control codes print as reversed characters instead, so a program
;; line can hold them. RETURN and shifted RETURN always act, and end quote mode, reverse and the inserts; DEL acts in
;; quote mode but not in an insert, and INST in an insert but not in quote mode.
;; It and the routines it jumps to end through <Editor::ShowCharacter::Finish>.
;; In:    A = the character
;; Out:   Editor::InputFromScreen = 0, carry = clear, interrupt = clear
;; Keeps: A, X, Y
;; Also: PRT (K64R1, K64R2, K64R3)
ScreenOut = $E716

.scope ScreenOut

;; Not RETURN: a code below a space is a control code; the others print.
;; Also: NJT1 (K64R1, K64R2, K64R3)
NotReturn = $E731

;; $20-$5F become the screen codes $20-$3F and $00-$1F.
;; Also: NJT8 (K64R1, K64R2, K64R3)
ToScreenCode = $E73D

;; A quote turns quote mode on or off, and the character is shown.
;; Also: NJT9 (K64R1, K64R2, K64R3)
Show = $E73F

;; A control code: with an insert open it prints reversed.
;; Also: NTCN (K64R1, K64R2, K64R3)
Control = $E745

;; DEL, or another control code. DEL from the line's first column goes to the end of the line above.
;;
;; There the space goes in that line's last column, and its colour through <Editor::ColourLine>. In -01 and -02
;; <Editor::BackUpRow> does not move <Editor::ColourLine>: it still points where it last did, normally at the line
;; the cursor left, so the colour lands in that line, a slip the VIC-20 has too. -03's <Editor::PlaceCursor> points
;; it at the new line.
;; Also: CNC3X (K64R1, K64R2, K64R3)
NoInserts = $E74C

;; DEL: the cursor goes back one, up a row from a row's first column, and the rest of the line closes up.
;; Also: BAK1UP (K64R1, K64R2, K64R3)
Delete = $E759

;; Points <Editor::ColourLine> at the line's colour.
;; Also: BK1 (K64R1, K64R2, K64R3)
PointColours = $E75F

;; Moves each character and its colour one left, to the line's end.
;; Also: BK15 (K64R1, K64R2, K64R3)
CloseUp = $E762

;; A space in <TextColour> at the line's end.
;; Also: BK2 (K64R1, K64R2, K64R3)
BlankLast = $E773

;; Any other control code, in quote mode, prints reversed.
;; Also: NTCN1 (K64R1, K64R2, K64R3)
NotDelete = $E77E

;; In quote mode: reversed.
;; Also: CNC3 (K64R1, K64R2, K64R3)
Quoted = $E782

;; RVS ON turns <Editor::Reverse> on. Each test below fails for a code that one before it carried out.
;; Also: NC3W (K64R1, K64R2, K64R3)
NotQuoted = $E785

;; HOME. <Editor::Home> leaves A = the line's length, or in -03 the colour RAM's page, which none of the codes
;; tested after it is.
;; Also: NC1 (K64R1, K64R2, K64R3)
NotReverseOn = $E78B

;; Cursor right: a column on, or past the line's end to the next line's start.
;; Also: NC2 (K64R1, K64R2, K64R3)
NotHome = $E792

;; <Editor::Column> = Y.
;; Also: JPL4 (K64R1, K64R2, K64R3)
SetColumn = $E7A8

;; Cursor right is done.
;; Also: NCZ2 (K64R1, K64R2, K64R3)
RightDone = $E7AA

;; Cursor down: a row on in the line, or from its last row to the same column of the next line's first row.
;; Also: NCX2 (K64R1, K64R2, K64R3)
NotRight = $E7AD

;; The column in its row: the column less 40 until it would go below 0.
;; Also: CURS10 (K64R1, K64R2, K64R3)
DownColumn = $E7C0

;; To the next logical line.
;; Also: GOTDWN (K64R1, K64R2, K64R3)
DownToNextLine = $E7C8

;; Cursor down is done.
;; Also: JPL3 (K64R1, K64R2, K64R3)
DownDone = $E7CB

;; A colour code sets the colour; any code, through <Editor::CaseCodes>, may be one of the character set's.
;; Also: COLR1 (K64R1, K64R2, K64R3)
Colour = $E7CE

;; A character with bit 7 set: a shifted character, or a shifted control code. `PI_CHARACTER` prints as its screen
;; code.
;; Also: NXTX (K64R1, K64R2, K64R3), KEEPIT (K64R1, K64R2, K64R3)
Shifted = $E7D4

;; $A0-$FE print as the shifted screen codes, $40-$7F; $80-$9F are control codes.
;; Also: NXTX1 (K64R1, K64R2, K64R3), NXTXA (K64R1, K64R2, K64R3)
NotPi = $E7DC

;; Shifted RETURN goes to the next line too, as RETURN does, even in quote mode.
;; Also: UHUH (K64R1, K64R2, K64R3)
ShiftedControl = $E7E3

;; In quote mode a shifted control code prints reversed. INST opens a space at the cursor.
;; Also: UP5 (K64R1, K64R2, K64R3)
ShiftedNotReturn = $E7EA

;; The line's last column holds a character, or the cursor is on it: the line grows a row first, unless it already
;; has two, when INST does nothing.
;; Also: INS3 (K64R1, K64R2, K64R3)
InsertRow = $E7FE

;; Moves the rest of the line one right, from its end.
;; Also: INS1 (K64R1, K64R2, K64R3)
OpenGap = $E805

;; Each character and its colour, from the line's end back to the cursor.
;; Also: INS2 (K64R1, K64R2, K64R3)
MoveRight = $E80A

;; INST is done.
;; Also: INSEXT (K64R1, K64R2, K64R3)
InsertDone = $E826

;; With inserts open, a shifted control code prints reversed too.
;; Also: UP9 (K64R1, K64R2, K64R3)
NotInsert = $E829

;; Prints it reversed, as the shifted screen code it is under.
;; Also: UP6 (K64R1, K64R2, K64R3)
ShowShifted = $E82D

;; Cursor up: a row up in the line, or from its first row to the line above. Nothing on the top row.
;; Also: UP2 (K64R1, K64R2, K64R3)
NotInsertMode = $E832

;; Up past the line's first row: <Editor::PlaceCursor> finds the line above and the column in it.
;; Also: UPALIN (K64R1, K64R2, K64R3)
UpToPreviousLine = $E847

;; RVS OFF.
;; Also: NXT2 (K64R1, K64R2, K64R3)
NotUp = $E84C

;; Cursor left: a column back, up a row from a row's first column, or from the line's first column to the line
;; above's end.
;; Also: NXT6 (K64R1, K64R2, K64R3)
NotReverseOff = $E854

;; From the line's first column, to the end of the line above.
;; Also: BAKBAK (K64R1, K64R2, K64R3)
LeftToPreviousRow = $E864

;; CLR clears the screen.
;; Also: NXT61 (K64R1, K64R2, K64R3)
NotLeft = $E86A

;; The shifted code is done.
;; Also: JPL2 (K64R1, K64R2, K64R3)
ShiftedDone = $E871

;; With bit 7 back, a colour code sets the colour; any code, through <Editor::CaseCodes::Shifted>, may be one of the
;; character set's.
;; Also: SCCL (K64R1, K64R2, K64R3)
ShiftedColour = $E874

.endscope

.scope Editor continued

;; Moves the cursor to the first row of the next logical line, scrolling the screen up when there is none below.
;;
;; <InputRow> is halved on the way (LSR), which turns a row that has scrolled off ($FF) into one no line starts on
;; ($7F); it halves an input row on the screen too, which looks unintended.
;; In:    Row = the cursor's row, Column = its column in its row (the callers set it)
;; Out:   Row = the next line's first row, Line = its address, LineLength = its last column, as <PlaceCursor> sets them
;; Also: NXLN (K64R1, K64R2, K64R3)
NextLine = $E87C

.endscope

.scope Editor continued
.scope NextLine

;; The next row; past the bottom, the screen scrolls up and X is the row after the cursor's line.
;; Also: NXLN2 (K64R1, K64R2, K64R3)
NextRow = $E880

;; On until a row that starts a line.
;; Also: NXLN1 (K64R1, K64R2, K64R3)
CheckRow = $E888

.endscope
.endscope

.scope Editor continued

;; RETURN, and shifted RETURN: ends inserts, reverse and quote mode, and goes to the next line's start; then ends
;; <ScreenOut>.
;; It is entered with <ScreenOut>'s A, X and Y still on the stack.
;; Also: NXT1 (K64R1, K64R2, K64R3)
CarriageReturn = $E891

.endscope

.scope Editor continued
.scope CarriageReturn

;; Ends <ScreenOut>.
;; Also: JPL5 (K64R1, K64R2, K64R3)
Done = $E89E

.endscope
.endscope

.scope Editor continued

;; When the cursor is on the first column of one of its line's rows (0 or 40), <Row> moves up one, for a cursor about to
;; move back a column.
;; In:    Column = the cursor's column in its line
;; Out:   Row = one less at a row's first column
;; Keeps: Y
;; Also: CHKBAK (K64R1, K64R2, K64R3)
CheckRowBack = $E8A1

.endscope

.scope Editor continued
.scope CheckRowBack

;; Each row's first column.
;; Also: CHKLUP (K64R1, K64R2, K64R3)
Next = $E8A5

;; Up a row.
;; Also: BACK (K64R1, K64R2, K64R3)
Back = $E8B0

.endscope
.endscope

.scope Editor continued

;; When the cursor is on the last column of one of its line's rows (39 or 79), <Row> moves down one, for a cursor about
;; to move on a column.
;;
;; From the bottom row it goes to 25, below the screen, which the caller scrolls or steps back from; from 25 it
;; stays.
;; In:    Column = the cursor's column in its line
;; Out:   Row = one more at a row's last column
;; Keeps: Y
;; Also: CHKDWN (K64R1, K64R2, K64R3)
CheckRowForward = $E8B3

.endscope

.scope Editor continued
.scope CheckRowForward

;; Each row's last column.
;; Also: DWNCHK (K64R1, K64R2, K64R3)
Next = $E8B7

;; Down a row, unless already below the screen.
;; Also: DNLINE (K64R1, K64R2, K64R3)
Down = $E8C2

;; Returns.
;; Also: DWNBYE (K64R1, K64R2, K64R3)
Done = $E8CA

.endscope
.endscope

.scope Editor continued

;; A colour code sets <TextColour> to its colour; any other code is left alone.
;; In:    A = the code
;; Out:   TextColour = the colour, 0-15, for a colour code, X = the colour, or $FF for another code
;; Keeps: A, Y
;; Also: CHKCOL (K64R1, K64R2, K64R3)
CheckColour = $E8CB

.endscope

.scope Editor continued
.scope CheckColour

;; Each of the sixteen codes, from light grey's.
;; Also: CHK1A (K64R1, K64R2, K64R3)
Next = $E8CD

;; <TextColour> = the code's place in the table, which is its colour.
;; Also: CHK1B (K64R1, K64R2, K64R3)
Found = $E8D6

.endscope
.endscope

.scope Editor continued

;; The sixteen colour codes, by colour: black, white, red, cyan, purple, green, blue and yellow, which CTRL with 1 to
;; 8 types, then orange, brown, light red, dark grey, grey, light green, light blue and light grey, which C= with 1 to
;; 8 types.
;; Also: COLTAB (K64R1, K64R2, K64R3)
ColourCodes = $E8DA

;; Scrolls the screen up by the top logical line, characters, colours and links, and clears the rows it frees.
;;
;; <InputRow> moves up with the text; <Row> and <LinkSave> move up one row less, so a one-row scroll leaves them as they
;; were, and a caller on row 25, below the screen, steps back to the bottom row itself. Holding CTRL slows the scroll
;; and empties the keyboard buffer.
;; In:    Row = the cursor's row
;; Out:   X = <Row>, KeyboardColumns = only the STOP key's column driven
;; Keeps: StartAddress, StartAddressHigh, EndAddress, EndAddressHigh
;; Entry:
;;   RestorePointers = Restores the pointers from the stack and returns (<InsertLine> ends here).
;; Also: SCROL (K64R1, K64R2, K64R3)
ScrollUp = $E8EA

.endscope

.scope Editor continued
.scope ScrollUp

;; Up one row; again while the new top row continues a line.
;; Also: SCRO0 (K64R1, K64R2, K64R3)
Again = $E8F6

;; Copies each row from the row below it.
;; Also: SCR10 (K64R1, K64R2, K64R3)
NextRow = $E8FF

;; Clears the bottom row.
;; Also: SCR41 (K64R1, K64R2, K64R3)
ClearBottom = $E913

;; Moves each row's line start bit up a row; its page bits stay.
;; Also: SCRL5 (K64R1, K64R2, K64R3)
NextLink = $E918

;; Stores the link.
;; Also: SCRL3 (K64R1, K64R2, K64R3)
StoreLink = $E922

;; CTRL is down: a delay of about 256 by 256 loops, and the keyboard buffer emptied.
;; Also: MLP4 (K64R1, K64R2, K64R3)
Delay = $E94D

;; X = the cursor's row.
;; Also: MLP42 (K64R1, K64R2, K64R3)
Done = $E956

;; Restores the pointers the copies used, and returns (<InsertLine> ends here).
;; Also: PULIND (K64R1, K64R2, K64R3)
RestorePointers = $E958

.endscope
.endscope

.scope Editor continued

;; Opens a new row below the cursor's logical line, for the line to grow into: the rows below move down a row, the
;; bottom line falling off the screen, and the new row joins the line.
;;
;; When the line ends on the bottom row, the screen scrolls up instead.
;; In:    Row = the cursor's row
;; Out:   Line = the line's first row's address, LineLength = 40 more, LinkSave = the new row
;; Keeps: StartAddress, StartAddressHigh, EndAddress, EndAddressHigh
;; Entry:
;;   FindLastRow = Opens the row below the line row X is in (<AdvanceCursor> enters here, with X = <Row> less one, the
;;     row the cursor has just left).
;; Also: NEWLIN (K64R1, K64R2, K64R3)
InsertLine = $E965

.endscope

.scope Editor continued
.scope InsertLine

;; Down to the row after the line's last: the row to open, in <LinkSave> (<AdvanceCursor> enters here).
;; Also: BMT1 (K64R1, K64R2, K64R3)
FindLastRow = $E967

;; The row to open is X.
;; Also: BMT2 (K64R1, K64R2, K64R3)
LastRowFound = $E96C

;; Saves the pointers the copies use, then moves the rows below down.
;; Also: NEWLX (K64R1, K64R2, K64R3)
ScrollDown = $E981

;; Each row from the row above it, from the bottom up to the row to open.
;; Also: SCD10 (K64R1, K64R2, K64R3)
NextRow = $E98F

;; Clears the opened row.
;; Also: SCR40 (K64R1, K64R2, K64R3)
ClearOpenedRow = $E9A6

;; Moves each row's line start bit down a row, from the bottom, to the opened row; its page bits stay.
;; Also: SCRD21 (K64R1, K64R2, K64R3)
NextLink = $E9AB

;; Stores the link.
;; Also: SCRD19 (K64R1, K64R2, K64R3)
StoreLink = $E9BA

;; Joins the opened row to the line, and restores the pointers through <ScrollUp::RestorePointers>.
;; Also: SCRD22 (K64R1, K64R2, K64R3)
Done = $E9BF

.endscope
.endscope

.scope Editor continued

;; Copies a row's 40 characters and their colours to the row <Line> points at.
;; In:    A = the source row's link, StartAddress = the low byte of its address, Line = the destination's address
;; Out:   StartAddressHigh = the source row's page, EndAddress = its colour's address, ColourLine = the destination's
;;          colour address, Y = $FF, negative = set
;; Keeps: X
;; Also: SCRLIN (K64R1, K64R2, K64R3)
CopyRow = $E9C8

.endscope

.scope Editor continued
.scope CopyRow

;; Each column, from the last.
;; Also: SCD20 (K64R1, K64R2, K64R3)
Next = $E9D4

.endscope
.endscope

.scope Editor continued

;; Points <ColourLine> and <EndAddress> at the colour RAM for <Line> and for <StartAddress>, for a row copy.
;; In:    Line = the destination row's address, StartAddress = the source row's
;; Out:   ColourLine = the colour RAM address for <Line>, EndAddress = the one for <StartAddress>
;; Keeps: X, Y
;; Also: TOFROM (K64R1, K64R2, K64R3)
ColourPointers = $E9E0

;; Points <Line> at row X: the low byte from <RowStarts>, the page from the row's link.
;; In:    X = the row
;; Out:   Line = the row's address
;; Keeps: X, Y
;; Also: SETPNT (K64R1, K64R2, K64R3)
SetLinePointer = $E9F0

;; Clears row X to spaces, in a colour each revision chooses differently.
;;
;; -01 makes the row white, whatever the text colour. -02 makes it the background colour, through the patch area's
;; `ClearCharacterColour`, so a character a program then pokes into screen memory there, without its colour, is
;; invisible. -03 makes it the text colour (<TextColour>), through `ClearCharacterColour` too, and writes each column's
;; colour before its space.
;; In:    X = the row
;; Out:   Line = the row's address, ColourLine = its colour's address, Y = $FF
;; Keeps: X
;; Also: CLRLN (K64R1, K64R2, K64R3)
ClearRow = $E9FF

.endscope

.scope Editor continued
.scope ClearRow

;; Each column, from the last.
;; Also: CLR10 (K64R1, K64R2, K64R3)
Next = $EA07

.endscope
.endscope

.scope Editor continued

;; Puts a screen code at the cursor in a colour, and restarts the cursor's blink, which comes back
;; <BLINK_AFTER_PRINT> jiffies later.
;; In:    A = the screen code, X = the colour, Line = the cursor's line, Column = the cursor's column
;; Out:   ColourLine = the line's colour RAM address, A = the colour, Y = <Column>
;; Keeps: X
;; Entry:
;;   AtCursor = Puts it there without touching the blink, with <ColourLine> already set (<Interrupts::Jiffy> blinks the
;;     cursor through it).
;; Also: DSPP (K64R1, K64R2, K64R3)
Display = $EA13

.endscope

.scope Editor continued
.scope Display

;; Puts it there without touching the blink, with <ColourLine> already set (<Interrupts::Jiffy> blinks the cursor
;; through it).
;; Also: DSPP2 (K64R1, K64R2, K64R3)
AtCursor = $EA1C

.endscope
.endscope

.scope Editor continued

;; Points <ColourLine> at the colour RAM for <Line>: the same offset, in the colour RAM's page for the screen's.
;; In:    Line = a row's address in screen memory
;; Out:   ColourLine = its colour's address
;; Keeps: X, Y
;; Also: SCOLOR (K64R1, K64R2, K64R3)
SetColourPointer = $EA24

.endscope

.scope Interrupts continued

;; The IRQ routine, <IrqVector>'s default, about 60 times a second from CIA 1's timer A: it ticks the clock, blinks the
;; cursor, runs or stops the cassette motor as the Datasette's keys say, and scans the keyboard.
;;
;; The IRQ's entry pushed A, X and Y before coming here through the vector; this restores them and returns from the
;; interrupt. A program that takes the vector over can end with a jump here, to keep the kernal's work.
;; Out:   A = the interrupted program's A, X = its X, Y = its Y, from the stack
;; Also: KEY (K64R1, K64R2, K64R3)
Jiffy = $EA31

.endscope

.scope Interrupts continued
.scope Jiffy

;; Restarts the countdown to the next blink.
;; Also: REPDO (K64R1, K64R2, K64R3)
SetCountdown = $EA3E

;; Reverses the character under the cursor: reversed to show the cursor, or back, in its own colour, to hide it.
;; Also: KEY5 (K64R1, K64R2, K64R3)
Blink = $EA5C

;; The cassette: with none of its keys down, <CassetteMotorMode> is cleared and the motor turned off.
;; Also: KEY4 (K64R1, K64R2, K64R3)
Cassette = $EA61

;; A key is down: the motor runs, unless a tape routine has it (<CassetteMotorMode> non-zero).
;; Also: KEY3 (K64R1, K64R2, K64R3)
PlayDown = $EA71

;; Writes the motor's bit.
;; Also: KL24 (K64R1, K64R2, K64R3)
SetMotor = $EA79

;; Scans the keyboard.
;; Also: KL2 (K64R1, K64R2, K64R3)
Scan = $EA7B

;; Clears CIA 1's interrupt flags by reading them, which ends its IRQ, restores the registers and returns from the
;; interrupt.
;; Also: KPREND (K64R1, K64R2, K64R3)
Return = $EA7E

.endscope
.endscope

.scope Editor continued

;; The kernal call SCNKEY: scans the keyboard's matrix and puts a new key, or a held key's repeat, in the keyboard
;; buffer.
;;
;; It finds the shift keys down (<ShiftKeys>) and the last other key down (<KeyDown>), then jumps through
;; <KeyTableSetup>, normally to <SelectKeyTable>, which picks the key table for the shift keys and comes back at
;; <ScanKeyboard::Decode>. A new key starts the delay before repeating; a held key repeats as <KeyRepeat> says: bit 7
;; set, every key; bit 6 set, none; otherwise only the space, DEL and INST, and the cursor keys. A repeat goes in only
;; when the buffer is empty, and no key goes in a full buffer. <Interrupts::Jiffy> calls it each jiffy; a program that
;; turns the IRQ off can call it through the jump table.
;; Commodore's listings and *Mapping the Commodore 64* name it SCNKEY (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalScanKeyboard>.
;; Out:   LastKey = this scan's key and LastShiftKeys = its shift keys, written at <ScanKeyboard::StoreKey>: with no
;;          key, a new key, a held key with no character (<NO_CHARACTER>, unless <KeyRepeat>'s bit 7 or 6 is set), and a
;;          repeat that comes due with the buffer empty; every other scan, SHIFT with C= held among them, leaves them as
;;          they were, KeyboardColumns = only the STOP key's column driven
;; Entry:
;;   Decode = Looks the key up in <KeyTable> and buffers it, as new or repeating (<SelectKeyTable> comes back here).
;;   Done = Drives the STOP key's column for the clock's STOP test, and returns (<SelectKeyTable> ends here while SHIFT
;;     and C= stay down).
ScanKeyboard = $EA87

.endscope

.scope Editor continued
.scope ScanKeyboard

;; The next column: its pattern waits on the stack while the rows are read.
;; Also: SCN20 (K64R1, K64R2, K64R3)
NextColumn = $EAA8

;; Reads the column's rows, until two reads agree.
;; Also: SCN22 (K64R1, K64R2, K64R3)
ReadRows = $EAAB

;; Each row, from row 0: a bit low is a key down. A shift key adds its bit to <ShiftKeys>; the STOP key and the
;; codes above CTRL's are keys.
;; Also: SCN30 (K64R1, K64R2, K64R3)
NextRow = $EAB3

;; A key that isn't a shift key: <KeyDown> = its code; the last found wins.
;; Also: SPCK2 (K64R1, K64R2, K64R3)
KeyFound = $EAC9

;; Takes the rows back.
;; Also: CKUT (K64R1, K64R2, K64R3)
RowDone = $EACB

;; The next of the 64 keys, and the next column after a column's eighth row: its pattern from the stack, shifted
;; left with a 1 in. The scan stops at code 65, a row into a ninth pass that drives no column.
;; Also: CKIT (K64R1, K64R2, K64R3)
NextKey = $EACC

;; Drops the column's pattern, and goes through <KeyTableSetup> to pick the table for the shift keys.
;; Also: CKIT1 (K64R1, K64R2, K64R3)
Shifts = $EADC

;; The key's character from <KeyTable>. A new key starts the delay before it repeats, and goes in the buffer.
;; Also: REKEY (K64R1, K64R2, K64R3)
Decode = $EAE0

;; The same key as at the last scan: it repeats if <KeyRepeat> says every key does, never if it says none do.
;; Also: RPT10 (K64R1, K64R2, K64R3)
SameKey = $EAF0

;; No key at all, still: on to <StoreKey>, which forgets the last key. Otherwise only the space, DEL and INST, and
;; the cursor keys repeat, shifted or not.
;; Also: SCNOUT (K64R1, K64R2, K64R3)
ToStoreKey = $EAFB

;; A held key that repeats: first the delay counts down.
;; Also: RPT20 (K64R1, K64R2, K64R3)
Repeat = $EB0D

;; Then <RepeatInterval> counts down, and at 0 the key goes in again, if the buffer is empty.
;; Also: RPT40 (K64R1, K64R2, K64R3)
CountInterval = $EB17

;; Remembers the key and the shift keys.
;; Also: CKIT2 (K64R1, K64R2, K64R3)
StoreKey = $EB26

;; Puts the character in the buffer, if it is one and there is room.
;; Also: CKIT3 (K64R1, K64R2, K64R3)
BufferKey = $EB30

;; Into the buffer, at its end.
;; Also: PUTQUE (K64R1, K64R2, K64R3)
PutInBuffer = $EB3C

;; Drives the STOP key's column, for the clock's STOP test, and returns.
;; Also: SCNRTS (K64R1, K64R2, K64R3)
Done = $EB42

.endscope
.endscope

.scope Editor continued

;; <KeyTableSetup>'s default, which <ScanKeyboard> jumps to: SHIFT with C= switches the character set, once each time
;; they go down, unless <CaseSwitchLock> locks it; otherwise the shift keys pick <KeyTable>.
;;
;; It ends with a jump to <ScanKeyboard::Decode>, or to <ScanKeyboard::Done> while SHIFT and C= stay down, as a
;; replacement must. CTRL picks <ControlKeys> whatever else is down. With SHIFT and C= down, the key is looked up
;; unshifted.
;; In:    ShiftKeys = the shift keys down, LastShiftKeys = those at the last scan, KeyTable = <UnshiftedKeys>
;; Out:   KeyTable = the table for the shift keys
;; Also: SHFLOG (K64R1, K64R2, K64R3)
SelectKeyTable = $EB48

.endscope

.scope Editor continued
.scope SelectKeyTable

;; Switches the character set.
;; Also: SWITCH (K64R1, K64R2, K64R3)
SwitchCase = $EB59

;; The table's entry is the shift keys times 2; with CTRL down, it is CTRL's, the fourth.
;; Also: KEYLG2 (K64R1, K64R2, K64R3)
NotCaseSwitch = $EB64

;; The table's address goes in <KeyTable>.
;; Also: NCTRL (K64R1, K64R2, K64R3), NOTKAT (K64R1, K64R2, K64R3)
NotControl = $EB6B

;; Back to <ScanKeyboard::Decode>.
;; Also: SHFOUT (K64R1, K64R2, K64R3)
Done = $EB76

.endscope
.endscope

.scope Editor continued

;; The key tables, by the shift keys down (<ShiftKeys> times 2): none, SHIFT, C=, and CTRL's.
;;
;; <SelectKeyTable> reaches all four: SHIFT with C= switches the character set and looks the key up unshifted, and
;; CTRL with any others picks the fourth.
;; Also: KEYCOD (K64R1, K64R2, K64R3)
KeyTables = $EB79

;; The 64 keys' characters with no shift key down, by matrix code: a line for each column, its rows 0 to 7, then
;; <NO_CHARACTER> for <NO_KEY>.
;;
;; The shift keys hold their bits, and RUN/STOP its code, as <ScanKeyboard> reads them. Column 0 is DEL, RETURN, the
;; cursor keys and the function keys; column 7 holds 1, 2, Q, the space, CTRL, C= and RUN/STOP.
;; Also: MODE1 (K64R1, K64R2, K64R3)
UnshiftedKeys = $EB81

;; The characters with SHIFT down, laid out as <UnshiftedKeys>.
;; Also: MODE2 (K64R1, K64R2, K64R3)
ShiftedKeys = $EBC2

;; The characters with C= down, laid out as <UnshiftedKeys>: the graphics on the keys' left, and on 1 to 8 the
;; second eight colours.
;; Also: MODE3 (K64R1, K64R2, K64R3)
CommodoreKeys = $EC03

;; The character set codes, from <ScreenOut>, which jumps here with every control code it has not carried out:
;; CHR$(14) switches the screen to the set with lower case.
;;
;; Each code, and any other, ends <ScreenOut>. The codes act whether or not <CaseSwitchLock> locks SHIFT with C=. The
;; listing notes that the VIC-20's Japanese version had its kana table, CCTTA2, here.
;; In:    A = the code, the stack = <ScreenOut>'s A, X and Y
;; Entry:
;;   Shifted = CHR$(142) switches back to the set with upper case and graphics; CHR$(8) locks the switch and CHR$(9)
;;     unlocks it (<ScreenOut> enters here with a shifted code).
;; Also: LOWER (K64R1, K64R2, K64R3)
CaseCodes = $EC44

.endscope

.scope Editor continued
.scope CaseCodes

;; CHR$(142) switches back to the set with upper case and graphics; CHR$(8) locks the switch and CHR$(9) unlocks it
;; (<ScreenOut> enters here with a shifted code).
;; Also: UPPER (K64R1, K64R2, K64R3)
Shifted = $EC4F

;; Writes <VicMemorySetup>.
;; Also: ULSET (K64R1, K64R2, K64R3)
SetCharacterSet = $EC58

;; Ends <ScreenOut>, through <ShowCharacter::Finish>.
;; Also: OUTHRE (K64R1, K64R2, K64R3)
Done = $EC5B

;; CHR$(8): <CaseSwitchLock>'s bit 7 set, locking the switch.
;; Also: LOCK (K64R1, K64R2, K64R3)
Lock = $EC5E

;; CHR$(9): its bit 7 cleared.
;; Also: UNLOCK (K64R1, K64R2, K64R3)
Unlock = $EC69

;; Writes <CaseSwitchLock>, and ends <ScreenOut>.
;; Also: LEXIT (K64R1, K64R2, K64R3)
StoreLock = $EC72

.endscope
.endscope

.scope Editor continued

;; The characters with CTRL down, laid out as <UnshiftedKeys>: a letter's control code, $01-$1A; on 1 to 8 the first
;; eight colours, on 9 and 0 RVS ON and OFF.
;;
;; @, :, the pound sign, ;, the up arrow and = give $00 and $1B-$1F, so CTRL with ; moves the cursor right and with
;; the pound sign, the up arrow and = sets red, green and blue; the left arrow gives $06, which the editor does nothing
;; with. The other keys give none, the shift keys among them, which the scan reads from <UnshiftedKeys>.
;; Also: CONTRL (K64R1, K64R2, K64R3)
ControlKeys = $EC78

;; The VIC-II's registers at start-up, for <InitializeVic>: no sprites, the screen on with 25 rows of 40 columns,
;; the screen at $0400 with the characters from $1000 (the set with upper case and graphics), no VIC-II interrupts,
;; and a light blue border round a blue background.
;;
;; -02 and -03 set the raster compare to line 311 and clear the VIC-II's interrupt flags, for start-up's test of
;; PAL: only a PAL VIC-II, with 312 lines, reaches line 311 and flags it. The table is one byte short of the 47
;; registers; <InitializeVic> says what the last one gets.
;; Also: TVIC (K64R1, K64R2, K64R3)
VicSetup = $ECB9

;; What shifted RUN/STOP types: LOAD, RETURN, RUN, RETURN.
;;
;; Its first byte is also the VIC-II's register 46 at start-up (<InitializeVic>).
;; Also: RUNTB (K64R1, K64R2, K64R3)
RunKeyText = $ECE7

;; The low byte of each row's address in screen memory; the row's link in <LineLinks> has its page.
;;
;; A screen anywhere on a kilobyte's boundary starts at a page's start, as $0400 does, so the same low bytes serve it.
;; Commodore's listing builds the table from LINZ0 to LINZ24, each row's address.
;; Also: LDTB2 (K64R1, K64R2, K64R3)
RowStarts = $ECF0

.endscope

.scope Serial continued

;; Sends the TALK command for the device in A, under ATN, so that it sends to the 64; ATN stays pulled.
;;
;; It skips <Listen>'s first instruction to share its code: the byte waiting in <BufferedCharacter> goes first, with
;; EOI, then the command. Follow it with <SendTalkSecondary>, or with <TurnAround> when there is no secondary address.
;; Commodore's listings and *Mapping the Commodore 64* name it TALK (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalTalk>.
;; In: A = the device, 4 to 30
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when a device does not answer
;; Keeps: X, Y
Talk = $ED09

;; Sends the LISTEN command for the device in A, under ATN, so that it takes the bytes that follow; ATN stays
;; pulled.
;;
;; It first stops RS-232 (<Rs232::Pause>: it waits until RS-232 has nothing left to send and no byte half received, and
;; turns off its start-bit interrupt), whose NMIs would upset the bus's timing and write the port the bus is on. Then it
;; sends any byte still waiting in <BufferedCharacter>, with EOI, since it was the last of what went before. Follow it
;; with <SendSecondary>, or release ATN with <ReleaseAtn>.
;; *Mapping the Commodore 64* names it LISTEN (M64, M64C), the name of <KernalListen>.
;; In: A = the device, 4 to 30
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when a device does not answer
;; Keeps: X, Y
;; Entry:
;;   SendCommand = sends the command in A as it is (<Unlisten> and <Untalk> come here)
;; Also: LISTN (K64R1, K64R2, K64R3)
Listen = $ED0C

.endscope

.scope Serial continued
.scope Listen

;; Sends the command in A, first sending a byte still waiting, with EOI.
;; Also: LIST1 (K64R1, K64R2, K64R3)
SendCommand = $ED11

;; Puts the command in <BufferedCharacter>, turns interrupts off and releases DATA.
;;
;; The compare that follows was meant to release CLK too before UNLISTEN, but <ReleaseData> has just loaded A with
;; CIA 2's port A, less <CIA2_SERIAL_DATA_OUT>, so A is never <COMMAND_UNLISTEN>, which has that bit set, and CLK
;; stays pulled. Nothing is lost: CLK would be pulled again at once, and <Unlisten> releases every line when the
;; command is sent.
;; Also: LIST2 (K64R1, K64R2, K64R3)
NoneWaiting = $ED20

;; Pulls ATN, so that every device listens for the command.
;; Also: LIST5 (K64R1, K64R2, K64R3)
PullAtn = $ED2E

.endscope
.endscope

.scope Serial continued

;; Sends <BufferedCharacter> as the first byte under ATN: turns interrupts off, pulls CLK, releases DATA and gives the
;; devices a millisecond to answer ATN by pulling DATA.
;; In: BufferedCharacter = the byte, EndOfFile = bit 7 set to send it with EOI
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when a device does not answer
;; Keeps: X, Y
;; Also: ISOURA (K64R1, K64R2, K64R3)
SendCommandByte = $ED36

;; Sends <BufferedCharacter> to the listeners, with EOI if <EndOfFile>'s bit 7 is set, with interrupts off meanwhile.
;;
;; It finds no device when DATA is high (no listener holds it), waits for the listeners to be ready, clocks the eight
;; bits out, low bit first, and waits up to a millisecond on CIA 1's timer B for a listener to accept the byte. It
;; ends with interrupts on, on every path, and <BufferedCharacter> shifted out (a byte of 1s).
;;
;; Reading <Cia1InterruptControl> for timer B clears all of CIA 1's interrupt flags, not only timer B's: a jiffy-clock
;; interrupt (timer A's) that comes due while interrupts are off, before the last read, is lost.
;; In: BufferedCharacter = the byte, EndOfFile = bit 7 set to send it with EOI
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> ORed in with no device, both timeout bits when a listener pulls DATA
;;   during the byte or does not accept it; the lines are then released
;; Keeps: X, Y
;; Also: ISOUR (K64R1, K64R2, K64R3)
SendBufferedByte = $ED40

.endscope

.scope Serial continued
.scope SendBufferedByte

;; EOI: waits for the listeners to release DATA, ready for the byte, and then hold back, so they see the wait...
;; Also: ISR02 (K64R1, K64R2, K64R3)
EoiReleased = $ED50

;; ...and for a listener to pull DATA again, which acknowledges the EOI.
;; Also: ISR03 (K64R1, K64R2, K64R3)
EoiAcknowledged = $ED55

;; Waits for the listeners to release DATA, ready for the byte, then pulls CLK to start it.
;; Also: NOEOI (K64R1, K64R2, K64R3)
WaitReady = $ED5A

;; Each bit, low bit first. DATA must be released when a bit starts: a listener pulling it is a timeout.
;; Also: ISR01 (K64R1, K64R2, K64R3)
NextBit = $ED66

;; A 1: DATA released.
;; Also: ISRHI (K64R1, K64R2, K64R3)
BitOne = $ED7A

;; Releases CLK while the bit is valid, then in one write releases DATA and pulls CLK for the next.
;; Also: ISRCLK (K64R1, K64R2, K64R3)
ClockBit = $ED7D

;; Waits up to a millisecond for a listener to pull DATA, which accepts the byte.
;; Also: ISR04 (K64R1, K64R2, K64R3)
WaitAccepted = $ED9F

.endscope
.endscope

.scope Serial continued

;; The serial routines' error exit for a device that is not there: ORs <STATUS_DEVICE_NOT_PRESENT> into <IoStatus>,
;; turns interrupts on and releases every line, with carry clear.
;;
;; The routines report a failed transfer in <IoStatus> alone, never in carry, so that the channel routines can go on
;; and test the status when the commands are done.
;; In: A = the status bits, at <BusError::SetStatus>
;; Out: carry = clear
;; Keeps: X, Y
;; Entry:
;;   Timeout = ORs in both timeout bits, <STATUS_WRITE_TIMEOUT> and <STATUS_READ_TIMEOUT>: a listener did not answer
;;   SetStatus = ORs in the bits in A (<ReceiveByte> comes here with <STATUS_READ_TIMEOUT>)
;; Also: NODEV (K64R1, K64R2, K64R3)
BusError = $EDAD

.endscope

.scope Serial continued
.scope BusError

;; ORs in both timeout bits: a listener did not answer. Commodore's listings call it a framing error.
;; Also: FRMERR (K64R1, K64R2, K64R3)
Timeout = $EDB0

;; ORs the bits in A into <IoStatus> (through <Channels::ReadStatus::SetStatus>) and releases the lines.
;; Also: CSBERR (K64R1, K64R2, K64R3)
SetStatus = $EDB2

.endscope
.endscope

.scope Serial continued

;; Sends a secondary address after <Listen>, still under ATN, and then releases ATN.
;;
;; The secondary address picks the device's channel: $60 ORed with it for data, $E0 to close the channel and $F0 to
;; open it; the caller makes the byte.
;; *Mapping the Commodore 64* names it SECOND (M64, M64C), the name of <KernalSendSecondary>.
;; In: A = the secondary address byte
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when the device does not answer
;; Keeps: X, Y
;; Also: SECND (K64R1, K64R2, K64R3)
SendSecondary = $EDB9

;; Releases ATN, ending the commands.
;; Out: A = CIA 2's port A without <CIA2_SERIAL_ATN>; the channel routines branch on it as nonzero, which it is while
;;   CLK is still pulled after a byte sent (<CIA2_SERIAL_CLOCK_OUT>)
;; Keeps: X, Y, carry
;; Also: SCATN (K64R1, K64R2, K64R3)
ReleaseAtn = $EDBE

;; Sends a secondary address after <Talk>, still under ATN, and then makes the device the talker with
;; <TurnAround>.
;;
;; <TurnAround> follows even when the address was not taken, and then waits for a talker for ever if no device
;; answers.
;; Commodore's listings and *Mapping the Commodore 64* name it TKSA (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSendTalkSecondary>.
;; In: A = the secondary address byte, $60 ORed with the channel
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when the device does not answer; the
;;   lines are released before <TurnAround>
;; Keeps: X, Y
SendTalkSecondary = $EDC7

;; Makes the device that was told to talk the talker: the 64 pulls DATA as a listener, releases ATN and CLK, and
;; waits for the device to pull CLK, which it holds as the talker.
;;
;; It has no timeout: it waits for as long as CLK stays high, for ever if no device is talking.
;; Out: carry = clear (DATA, which it holds low)
;; Keeps: X, Y
;; Also: TKATN (K64R1, K64R2, K64R3)
TurnAround = $EDCC

.endscope

.scope Serial continued
.scope TurnAround

;; Waits for the talker to pull CLK low.
;; Also: TKATN1 (K64R1, K64R2, K64R3)
WaitForTalker = $EDD6

.endscope
.endscope

.scope Serial continued

;; Sends a byte to the listeners, one byte late: it keeps A in <BufferedCharacter> and sends the byte kept before, so
;; that the last byte, still kept at <Unlisten>, can go with EOI.
;; Commodore's listings and *Mapping the Commodore 64* name it CIOUT (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSendByte>.
;; In: A = the byte
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when the earlier byte is not taken
;; Keeps: A, X, Y
SendByte = $EDDD

.endscope

.scope Serial continued
.scope SendByte

;; Sends the byte already waiting.
;; Also: CI2 (K64R1, K64R2, K64R3)
SendPrevious = $EDE6

;; Keeps A in <BufferedCharacter>, until the next byte or <Unlisten>.
;; Also: CI4 (K64R1, K64R2, K64R3)
Buffer = $EDEB

.endscope
.endscope

.scope Serial continued

;; Sends the UNTALK command, under ATN, and releases every line: the talker stops.
;;
;; It turns interrupts off and pulls CLK and ATN itself, then skips <Unlisten>'s first instruction to send its own
;; command through <Listen::SendCommand>.
;; Commodore's listings and *Mapping the Commodore 64* name it UNTLK (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalUntalk>.
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when no device answers
;; Keeps: X, Y
Untalk = $EDEF

;; Sends the UNLISTEN command, under ATN, after the byte still waiting, with EOI, and releases every line: the
;; listeners stop.
;; Commodore's listings and *Mapping the Commodore 64* name it UNLSN (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalUnlisten>.
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when no device answers
;; Keeps: X, Y
Unlisten = $EDFE

;; Releases ATN, waits about 55 microseconds, and releases CLK and DATA, leaving the bus idle.
;; Keeps: X, Y, carry
;; Entry:
;;   ClockAndData = leaves ATN as it is: the wait, then CLK and DATA (<ReceiveByte> comes here)
;; Also: DLABYE (K64R1, K64R2, K64R3)
ReleaseLines = $EE03

.endscope

.scope Serial continued
.scope ReleaseLines

;; The wait, then CLK and DATA released.
;; Also: DLADLH (K64R1, K64R2, K64R3)
ClockAndData = $EE06

;; The wait.
;; Also: DLAD00 (K64R1, K64R2, K64R3)
Delay = $EE09

.endscope
.endscope

.scope Serial continued

;; Receives a byte from the talker, with interrupts off meanwhile.
;;
;; It releases CLK and waits for the talker to release CLK (ready to send), then starts CIA 1's timer B and releases
;; DATA (ready to take the byte). If the talker then waits more than 256 counts of the timer before pulling CLK, the
;; byte is the last: it acknowledges by pulling DATA for about 85 cycles, until the timer is started again and DATA
;; released, ORs <STATUS_END_OF_FILE> into <IoStatus> meanwhile, and waits again. Each bit is read when the talker
;; releases CLK, low bit first, and at the end it pulls DATA to accept the byte; if <IoStatus>'s end-of-file bit is set
;; by then, as after EOI (or left set from before), it releases CLK and DATA again.
;;
;; Reading <Cia1InterruptControl> for timer B clears all of CIA 1's interrupt flags, not only timer B's: a jiffy-clock
;; interrupt (timer A's) that comes due while interrupts are off, before the last read, is lost.
;; Commodore's listings and *Mapping the Commodore 64* name it ACPTR (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalReceiveByte>.
;; Out: A = the byte, carry = clear
;; Errors: IoStatus = <STATUS_READ_TIMEOUT> ORed in when the talker does not send after the EOI wait; the lines are
;;   then released and A is not a byte
;; Keeps: X, Y
ReceiveByte = $EE13

.endscope

.scope Serial continued
.scope ReceiveByte

;; Waits for the talker to release CLK: ready to send.
;; Also: ACP00A (K64R1, K64R2, K64R3)
WaitForTalker = $EE1B

;; Times the talker's wait, 256 counts at least, releases DATA (ready for the byte) and clears the timer's flags.
;; Also: EOIACP (K64R1, K64R2, K64R3)
StartTimer = $EE20

;; Until the talker pulls CLK or the time is up.
;; Also: ACP00 (K64R1, K64R2, K64R3)
WaitForClock = $EE30

;; Out of time a second time: a read timeout.
;; Also: ACP00B (K64R1, K64R2, K64R3)
TimedOut = $EE3E

;; Out of time the first time: EOI. Acknowledges it by pulling DATA, which <ReceiveByte::StartTimer> releases again,
;; and waits for the byte again. Releasing CLK, which is already released, only lengthens the pulse.
;; Also: ACP00C (K64R1, K64R2, K64R3)
Eoi = $EE47

;; The talker has pulled CLK: eight bits follow.
;; Also: ACP01 (K64R1, K64R2, K64R3)
ReadBits = $EE56

;; Each bit, as the talker releases CLK: DATA, into <ReceivedByte>'s top.
;; Also: ACP03 (K64R1, K64R2, K64R3)
WaitClockHigh = $EE5A

;; And CLK pulled again, before the next bit.
;; Also: ACP03A (K64R1, K64R2, K64R3)
WaitClockLow = $EE67

;; Returns the byte, with interrupts on.
;; Also: ACP04 (K64R1, K64R2, K64R3)
Done = $EE80

.endscope
.endscope

.scope Serial continued

;; Releases CLK, letting it go high unless a device holds it: clears <CIA2_SERIAL_CLOCK_OUT>, so the inverter stops
;; pulling.
;; Out: A = CIA 2's port A as written
;; Keeps: X, Y, carry
;; Also: CLKHI (K64R1, K64R2, K64R3)
ReleaseClock = $EE85

;; Pulls CLK low: sets <CIA2_SERIAL_CLOCK_OUT>, so the inverter pulls the line.
;; Out: A = CIA 2's port A as written
;; Keeps: X, Y, carry
;; Also: CLKLO (K64R1, K64R2, K64R3)
PullClock = $EE8E

;; Releases DATA, letting it go high unless a device holds it: clears <CIA2_SERIAL_DATA_OUT>, so the inverter stops
;; pulling.
;; Out: A = CIA 2's port A as written, never <COMMAND_UNLISTEN>
;; Keeps: X, Y, carry
;; Also: DATAHI (K64R1, K64R2, K64R3)
ReleaseData = $EE97

;; Pulls DATA low: sets <CIA2_SERIAL_DATA_OUT>, so the inverter pulls the line.
;; Out: A = CIA 2's port A as written, zero = clear, always (the byte has <CIA2_SERIAL_DATA_OUT> set), so a caller can
;;   follow it with BNE
;; Keeps: X, Y, carry
;; Also: DATALO (K64R1, K64R2, K64R3)
PullData = $EEA0

;; Reads the serial bus's lines on CIA 2's port A, again until two reads agree so a line changing mid-read is not
;; taken, and shifts them left once, so DATA lands in carry and CLK in the negative flag.
;; Out: carry = set while DATA is released (high), negative = set while CLK is released (high), A = port A shifted
;;   left once
;; Keeps: X, Y
;; Also: DEBPIA (K64R1, K64R2, K64R3)
ReadLines = $EEA9

;; Waits a little under a millisecond in a loop of <MILLISECOND_LOOPS> passes; the VIC-20's waits on a timer.
;; Out: A = X
;; Keeps: X, Y, carry
;; Also: W1MS (K64R1, K64R2, K64R3)
WaitOneMillisecond = $EEB3

.endscope

.scope Serial continued
.scope WaitOneMillisecond

;; The loop, 5 cycles a pass.
;; Also: W1MS1 (K64R1, K64R2, K64R3)
Wait = $EEB6

.endscope
.endscope

.scope Rs232 continued

;; Works out the next bit to send, for the NMI to put on the line at the next tick of timer A: called from the NMI
;; just after it has sent <NextBit>.
;;
;; The bits of a byte are the start bit (which <StartByte> sets), the data bits from the low bit up, the parity bit
;; <Command> asks for, and one or two stop bits as <Control> says. <SendBitCount> counts them down: from <WordBits> to 0
;; through the data bits, then negative for the stop bits, and at 0 again the next byte starts, through <StartByte>. The
;; data bits' parity builds up in <SendParity>, as $00 or $FF.
;; In: SendBitCount = the bits left, SendByte = the data bits not yet sent, SendParity = their parity so far
;; Out: NextBit = 0 or <CIA2_RS232_SEND>, the send line's bit, which the NMI ORs into <Cia2PortA>
;; Also: RSTRAB (K64R1, K64R2, K64R3)
SendNextBit = $EEBB

.endscope

.scope Rs232 continued
.scope SendNextBit

;; Adds the bit to the parity; after the data, goes on to the parity bit.
;; Also: RST005 (K64R1, K64R2, K64R3)
Parity = $EEC8

;; Sets <NextBit> from the bit in X.
;; Also: RSTEXT (K64R1, K64R2, K64R3)
SetBit = $EED1

;; After the data, the parity bit <Command> asks for: none, odd, even, mark or space. X is a 0 here, which becomes a
;; 1 at <SendNextBit::Flip>, but only if the byte's bits past the word are 0s: the count's last shift takes the next
;; bit, and adds it to the parity too, so a word shorter than 8 bits needs its unused bits clear.
;; Also: RST010 (K64R1, K64R2, K64R3)
ParityBit = $EED7

;; The bit is a 1.
;; Also: RSWEXT (K64R1, K64R2, K64R3)
Flip = $EEE6

;; The parity bit, then one or two stop bits, as <Control>'s bit 7 says.
;; Also: RSPEXT (K64R1, K64R2, K64R3)
StopBits = $EEE7

;; No parity: the first stop bit, a 1, takes the parity bit's place.
;; Also: RSPNO (K64R1, K64R2, K64R3)
NoParity = $EEF2

;; Even: a 1 when the data has an odd number of 1s.
;; Also: RST030 (K64R1, K64R2, K64R3)
Even = $EEF6

;; Mark, always a 1, or space, always a 0.
;; Also: RST040 (K64R1, K64R2, K64R3)
Fixed = $EEFC

;; A stop bit: a 1.
;; Also: RST050 (K64R1, K64R2, K64R3)
StopBit = $EF00

.endscope
.endscope

.scope Rs232 continued

;; Starts the next byte from the output buffer: a start bit, with the parity and the count reset, or, with the
;; buffer empty, an end to sending.
;;
;; With x-line handshaking (<Command>'s bit 0) it first needs DSR and CTS, else it reports the one missing in <Status>
;; and stops sending. It reads them from <Cia2PortB>, the user port; the VIC-20's kernal read them from the keyboard's
;; VIA, by what looks like a slip.
;; In: OutputStart = the next byte's index, OutputEnd = the end's, WordBits = the bits to count
;; Out: NextBit = 0, the start bit, SendBitCount = <WordBits>, SendByte = the byte,
;;   OutputStart = the next index
;; Errors: Status = <STATUS_NO_DSR> or <STATUS_NO_CTS> ORed in, and sending stopped
;; Also: RSTBGN (K64R1, K64R2, K64R3)
StartByte = $EF06

.endscope

.scope Rs232 continued
.scope StartByte

;; The parity cleared, and a start bit next.
;; Also: RST060 (K64R1, K64R2, K64R3)
NoHandshake = $EF13

;; The word's bits to count.
;; Also: RST070 (K64R1, K64R2, K64R3)
SetCount = $EF1C

;; The byte, if there is one; with the buffer empty, sending stops.
;; Also: RST080 (K64R1, K64R2, K64R3)
NextByte = $EF1E

.endscope
.endscope

.scope Rs232 continued

;; Reports DSR missing: ORs <STATUS_NO_DSR> into <Status>, and stops sending by turning timer A's interrupt off.
;; Out: A = <EnabledInterrupts>, EnabledInterrupts = timer A's interrupt off
;; Keeps: X, Y
;; Entry:
;;   ClearToSendLost = reports CTS missing, <STATUS_NO_CTS>, instead
;;   StopSending = only stops sending (<StartByte> comes here when the buffer is empty)
;; Also: DSRERR (K64R1, K64R2, K64R3)
SendError = $EF2E

.endscope

.scope Rs232 continued
.scope SendError

;; CTS missing: <STATUS_NO_CTS>.
;; Also: CTSERR (K64R1, K64R2, K64R3)
ClearToSendLost = $EF31

;; Turns timer A's interrupt off: nothing more is sent.
;; Also: RSODNE (K64R1, K64R2, K64R3)
StopSending = $EF39

.endscope
.endscope

.scope Rs232 continued

;; Turns CIA 2's RS-232 interrupts on or off, in <Cia2InterruptControl> and in <EnabledInterrupts>, its copy of the
;; mask.
;;
;; A's bit 7 says which: set, A's other bits are turned on in the CIA, clear, they are turned off. In
;; <EnabledInterrupts> they are flipped, not set or cleared, so each must be in the other state there already; then
;; <EnabledInterrupts> is written back to the CIA with <CIA_INTERRUPTS_ON>, which turns on again whatever it says is on.
;;
;; The flip goes wrong in <SelectInput>, which turns FLAG's interrupt on without checking that it is off. In x-line half
;; duplex, a CHKIN turns it on, a CHKOUT raises RTS and leaves it on, and the next CHKIN, finding RTS raised, flips it
;; off in <EnabledInterrupts> while the CIA keeps it on. The next start bit's NMI then finds it missing from
;; <EnabledInterrupts> and ignores it, and the NMI's end writes <EnabledInterrupts> back without it, so the receiver is
;; off; the CHKIN after the next CHKOUT flips it on again. As written, the receiver works only every other time CHKIN
;; turns the line round.
;; In: A = the interrupts to switch, with <CIA_INTERRUPTS_ON> to turn them on
;; Out: A = <EnabledInterrupts>, with <CIA_INTERRUPTS_ON>
;; Keeps: X, Y, carry
;; Also: OENABL (K64R1, K64R2, K64R3)
SwitchInterrupts = $EF3B

;; Works out <WordBits>, the bits counted for a word, from <Control>'s word length: the data bits plus one, so 9, 8, 7
;; or 6 for 8, 7, 6 or 5 data bits.
;; In: Control = the word length in bits 5 and 6
;; Out: X = the bits
;; Keeps: Y
;; Also: BITCNT (K64R1, K64R2, K64R3)
CountWordBits = $EF4A

.endscope

.scope Rs232 continued
.scope CountWordBits

;; Bit 6 takes two more off.
;; Also: BIT010 (K64R1, K64R2, K64R3)
NotSeven = $EF54

;; Returns.
;; Also: BIT020 (K64R1, K64R2, K64R3)
Done = $EF58

.endscope
.endscope

.scope Rs232 continued

;; Takes one received bit, called from the NMI in the middle of each bit with it in <ReceivedBit>: the start bit
;; checked, a data bit shifted into <ReceivedByte>, the byte stored, its parity bit checked, its stop bits checked.
;;
;; <ReceiveBitCount> counts the bits down from <WordBits>, set at the start bit's edge: at 0, after the data bits, the
;; byte goes into the input buffer and the bit is the parity bit (or with no parity the first stop bit), and then it
;; goes negative for the stop bits. A byte that ends, well or not, waits for the next start bit (<ReceiveBit::Rearm>).
;; Errors go into <Status>: a full buffer, a wrong parity bit, a 0 stop bit (a break if the byte is all 0s, else a frame
;; error).
;;
;; The parity check is wrong in 901227-01 and -02, as in the VIC-20's kernal. <ReceivedParity> builds up the data bits'
;; parity, but they never set it to a start value, so each byte starts from the last byte's, or from what the tape last
;; left in the same byte. And from 0, the check would report a byte whose parity is right: with odd parity, data and
;; parity bit together with an odd number of 1s set <STATUS_PARITY_ERROR>, and an even number pass. 901227-03 fixes
;; both: at each start bit, its patch `BeginByte` sets <ReceivedParity> to 1, so each byte's check starts afresh, with
;; the right sense.
;; In: ReceivedBit = the bit, 0 or 1, WaitingForStart = nonzero for the start bit
;; Also: RSRCVR (K64R1, K64R2, K64R3)
ReceiveBit = $EF59

.endscope

.scope Rs232 continued
.scope ReceiveBit

;; Returns.
;; Also: RSREXT (K64R1, K64R2, K64R3)
Return = $EF6D

;; No parity bit: this bit is the first stop bit.
;; Also: RSR018 (K64R1, K64R2, K64R3)
NoParity = $EF6E

;; A stop bit must be a 1; a 0 is a break or a frame error. With two stop bits (<Control>'s bit 7, into carry), the
;; first returns, and the second waits for the next byte.
;; Also: RSR020 (K64R1, K64R2, K64R3)
StopBit = $EF70

;; Waits for the next start bit: FLAG's interrupt on, in the CIA and in <EnabledInterrupts>, with <WaitingForStart>
;; set.
;; Also: RSRABL (K64R1, K64R2, K64R3)
Rearm = $EF7E

;; Timer B's interrupt off: no more sampling until the next start bit.
;; Also: RSRSXT (K64R1, K64R2, K64R3)
StopSampling = $EF8B

;; The start bit's middle: still a 1 there was noise, so wait again; a 0 starts the byte.
;; Also: RSRTRT (K64R1, K64R2, K64R3)
StartBit = $EF90

;; The data bits are in: the byte goes in at <InputEnd>, unless the buffer is full.
;; Also: RSR030 (K64R1, K64R2, K64R3)
StoreByte = $EF97

;; Shifts a shorter word down to bit 0, since its bits came in at the top.
;; Also: RSR031 (K64R1, K64R2, K64R3)
Align = $EFA9

;; Into the buffer; then the parity bit, as <Command> asks.
;; Also: RSR032 (K64R1, K64R2, K64R3)
Store = $EFB1

;; The parity bit and <ReceivedParity> come to 0: right for odd parity, as 901227-03 starts <ReceivedParity>; for
;; even, an error.
;; Also: RSR050 (K64R1, K64R2, K64R3)
Even = $EFC5

;; The buffer is full: <STATUS_OVERRUN>, and the byte is lost.
;; Also: RECERR (K64R1, K64R2, K64R3)
Overrun = $EFCA

;; A break: <STATUS_BREAK>.
;; Also: BREAKE (K64R1, K64R2, K64R3)
Break = $EFCD

;; A frame error: <STATUS_FRAME_ERROR>.
;; Also: FRAMEE (K64R1, K64R2, K64R3)
FrameError = $EFD0

;; Every error ORs its bit into <Status> here and waits for the next byte.
;; Also: ERR232 (K64R1, K64R2, K64R3)
RecordError = $EFD2

;; A 0 stop bit: a break if the byte is all 0s, otherwise a frame error.
;; Also: RSR060 (K64R1, K64R2, K64R3)
CheckStop = $EFDB

.endscope
.endscope

.scope Rs232 continued

;; CHKOUT's work for device 2: makes RS-232 the output, and with x-line handshaking makes the line ready to send.
;;
;; With x-line handshaking (<Command>'s bit 0), it needs DSR. If RTS is already raised it is done; otherwise it waits
;; for a byte being received to end, then for CTS to drop, raises RTS and waits for CTS. Losing DSR on the way reports
;; it. Unlike the VIC-20's, it waits only for timer B's interrupt to be off, not FLAG's too, so the wait ends; the
;; receiver stays on, waiting for a start bit.
;; In: A = the device, 2
;; Out: OutputDevice = A, carry = clear
;; Errors: Status = <STATUS_NO_DSR>, with carry still clear
;; Keeps: X, Y
;; Entry:
;;   DsrError = sets <Status> to DSR missing and returns with carry clear (<SelectInput> and OPEN come here)
;; Also: CKO232 (K64R1, K64R2, K64R3)
SelectOutput = $EFE1

.endscope

.scope Rs232 continued
.scope SelectOutput

;; Until no byte is being received.
;; Also: CKO020 (K64R1, K64R2, K64R3)
WaitInputDone = $EFF2

;; Until CTS is off; then RTS raised.
;; Also: CKO030 (K64R1, K64R2, K64R3)
WaitClearToSendOff = $EFF9

;; Waits for CTS, as long as DSR holds.
;; Also: CKO040 (K64R1, K64R2, K64R3)
WaitClearToSend = $F006

;; DSR missing: <Status> becomes <STATUS_NO_DSR> alone, its other bits cleared; unlike the VIC-20's, this doesn't
;; stop sending.
;; Also: CKDSRX (K64R1, K64R2, K64R3)
DsrError = $F00D

;; Carry clear.
;; Also: CKO100 (K64R1, K64R2, K64R3)
Done = $F012

.endscope
.endscope

.scope Rs232 continued

;; The full buffer's wait in <CharacterOut>: makes sure the sender is running, which empties the buffer, and tries
;; again.
;; In: Temporary1 = the byte
;; Also: BSOBAD (K64R1, K64R2, K64R3)
WaitForRoom = $F014

;; CHROUT's work for device 2: puts <Temporary1> in the output buffer, waiting while the buffer is full, and starts
;; sending if nothing is being sent.
;;
;; The wait for room has no limit: it ends only as the NMI sends bytes, so with the buffer full and DSR or CTS
;; missing it lasts until they come back.
;; In: Temporary1 = the byte
;; Entry:
;;   StartSending = starts the sender unless it is running
;; Also: BSO232 (K64R1, K64R2, K64R3)
CharacterOut = $F017

.endscope

.scope Rs232 continued
.scope CharacterOut

;; Unless timer A's interrupt is on: sending.
;; Also: BSO100 (K64R1, K64R2, K64R3)
StartSending = $F028

;; Starts timer A at the bit time, free-running, with its interrupt on, and the first byte. The timer is stopped and
;; loaded first, and started only once the byte is ready, so that its first tick doesn't come early.
;; Also: BSO110 (K64R1, K64R2, K64R3)
StartSender = $F02E

;; Returns.
;; Also: BSO120 (K64R1, K64R2, K64R3)
Done = $F04C

.endscope
.endscope

.scope Rs232 continued

;; CHKIN's work for device 2: makes RS-232 the input, and turns the receiver on to wait for a start bit.
;;
;; With x-line handshaking and half duplex (<Command>'s bits 0 and 4), it needs DSR. If RTS is already low it is done,
;; without turning the receiver on; otherwise it waits for sending to end, drops RTS, waits for the carrier, and turns
;; the receiver on, without checking that it is off (<SwitchInterrupts> says what that does). Otherwise it turns the
;; receiver on unless it is already on, waiting or receiving.
;;
;; The carrier's wait tests <DATA_TERMINAL_READY>, bit 2, DTR, which is an output that OPEN raised, so it ends at
;; once; DCD, the carrier, is bit 4.
;; In: A = the device, 2
;; Out: InputDevice = A, carry = clear
;; Errors: Status = <STATUS_NO_DSR>, with carry still clear
;; Keeps: X, Y
;; Also: CKI232 (K64R1, K64R2, K64R3)
SelectInput = $F04D

.endscope

.scope Rs232 continued
.scope SelectInput

;; Until nothing is being sent; then RTS dropped.
;; Also: CKI010 (K64R1, K64R2, K64R3)
WaitOutputDone = $F062

;; Until the carrier, as the code tests it.
;; Also: CKI020 (K64R1, K64R2, K64R3)
WaitCarrier = $F070

;; FLAG's interrupt on: the receiver waits for a start bit.
;; Also: CKI080 (K64R1, K64R2, K64R3)
EnableStartBit = $F077

;; Turns the receiver on unless it is already on, waiting or receiving.
;; Also: CKI100 (K64R1, K64R2, K64R3)
FullDuplex = $F07D

;; Carry clear.
;; Also: CKI110 (K64R1, K64R2, K64R3)
Done = $F084

.endscope
.endscope

.scope Rs232 continued

;; CHRIN's and GETIN's work for device 2: the next byte from the input buffer, or 0 if it is empty, with
;; <STATUS_BUFFER_EMPTY> in <Status> saying which.
;; Out: A = the byte, or 0, Status = <STATUS_BUFFER_EMPTY> set for 0 and cleared for a byte
;; Keeps: X
;; Also: BSI232 (K64R1, K64R2, K64R3)
CharacterIn = $F086

.endscope

.scope Rs232 continued
.scope CharacterIn

;; A = 0.
;; Also: BSI010 (K64R1, K64R2, K64R3)
Empty = $F09C

.endscope
.endscope

.scope Rs232 continued

;; Before the serial bus or the tape, whose timing its NMIs would upset: if any of RS-232's interrupts is on, waits
;; for it to finish sending and receiving, then turns its start bit's interrupt off, so that no new byte is received,
;; and clears <EnabledInterrupts>. The receiver stays off until a CHKIN turns it on again (<SelectInput>).
;; Keeps: A, X, Y
;; Also: RSP232 (K64R1, K64R2, K64R3)
Pause = $F0A4

.endscope

.scope Rs232 continued
.scope Pause

;; Until timers A and B are idle: nothing being sent or received.
;; Also: RSPOFF (K64R1, K64R2, K64R3)
WaitDone = $F0AA

;; Restores A.
;; Also: RSPOK (K64R1, K64R2, K64R3)
Done = $F0BB

.endscope
.endscope

.scope Channels continued

;; The kernal's messages, one table: the code picks one by its offset from here, in Y, for <PrintControlMessage>, and
;; each one's last character has bit 7 set (<MESSAGE_END>). The first is the start of the error message, I/O ERROR #.
;; Also: MS1 (K64R1, K64R2, K64R3)
Messages = $F0BD

;; SEARCHING, before the tape or the serial bus looks for a file.
;; Also: MS5 (K64R1, K64R2, K64R3)
SearchingMessage = $F0C9

;; FOR, between SEARCHING and the file name.
;; Also: MS6 (K64R1, K64R2, K64R3)
ForMessage = $F0D4

;; PRESS PLAY ON TAPE, the tape's prompt for reading.
;; Also: MS7 (K64R1, K64R2, K64R3)
PressPlayMessage = $F0D8

;; PRESS RECORD & PLAY ON TAPE, the tape's prompt for writing.
;; Also: MS8 (K64R1, K64R2, K64R3)
PressRecordMessage = $F0EB

;; LOADING, before a program is read.
;; Also: MS10 (K64R1, K64R2, K64R3)
LoadingMessage = $F106

;; SAVING, before the file name, when a program is written.
;; Also: MS11 (K64R1, K64R2, K64R3)
SavingMessage = $F10E

;; VERIFYING, before a program is compared.
;; Also: MS21 (K64R1, K64R2, K64R3)
VerifyingMessage = $F116

;; FOUND, before the name of a tape header found.
;; Also: MS17 (K64R1, K64R2, K64R3)
FoundMessage = $F120

;; OK, once the tape's key is down.
;; Also: MS18 (K64R1, K64R2, K64R3)
OkMessage = $F127

;; Prints the message at offset Y in <Messages>, through <KernalCharacterOut>, if <MessageMode>'s bit 7 lets the
;; kernal's control messages through (SEARCHING, LOADING and the like).
;; In: Y = the message's offset from <Messages>
;; Out: carry = clear, Y = the offset past the message, if it was printed
;; Keeps: X
;; Entry:
;;   Always = prints the message whatever <MessageMode> says (the tape's prompts and the error message come here)
;; Also: SPMSG (K64R1, K64R2, K64R3)
PrintControlMessage = $F12B

.endscope

.scope Channels continued
.scope PrintControlMessage

;; Prints the message at offset Y whatever <MessageMode> says, a character at a time to the one with bit 7 set.
;; Also: MSG (K64R1, K64R2, K64R3)
Always = $F12F

;; Carry clear.
;; Also: MSG10 (K64R1, K64R2, K64R3)
Done = $F13C

.endscope
.endscope

.scope Channels continued

;; <GetInputVector>'s default, GETIN: a character from the input device, without waiting for one.
;;
;; From the keyboard it is the keyboard buffer's first key, or 0 when the buffer is empty; from RS-232, the input
;; buffer's next byte, or 0 when it is empty. Every other device is read as <CharacterIn> reads it, which waits.
;; *Mapping the Commodore 64* names it GETIN (M64, M64C), the name of <KernalGetInput>.
;; In: InputDevice = the device
;; Out: A = the character, or 0 for none, carry = clear (but see <CharacterIn> for the tape)
;; Entry:
;;   FromRs232 = RS-232's next byte, or 0, with Y kept (<CharacterIn> comes here too)
;; Also: NGETIN (K64R1, K64R2, K64R3)
GetInput = $F13E

.endscope

.scope Channels continued
.scope GetInput

;; Not the keyboard: RS-232 here, the other devices through <CharacterIn>.
;; Also: GN10 (K64R1, K64R2, K64R3)
NotKeyboard = $F14A

;; RS-232's next byte, or 0 when the input buffer is empty (<Rs232::CharacterIn> then sets bit 3 of
;; <Rs232::Status>), with Y kept in <SavedX> meanwhile.
;; Also: GN232 (K64R1, K64R2, K64R3)
FromRs232 = $F14E

;; Carry clear.
;; Also: GN20 (K64R1, K64R2, K64R3)
Done = $F155

.endscope
.endscope

.scope Channels continued

;; <CharacterInVector>'s default, CHRIN: the next character from the input device, waiting for it.
;;
;; From the keyboard, the first call waits, with the cursor blinking, while a line is typed and RETURN pressed; each
;; call then returns the next character of that line as the screen shows it, from where the cursor was, and RETURN at
;; its end. From the screen, the logical line is read the same way from the cursor's column, with nothing typed. From
;; the tape, it is the buffer's next byte, the file's next block being read when the buffer is used up; the 0 after the
;; file's last character sets the end-of-file bit in <IoStatus>. From RS-232, the next byte that isn't 0, or RETURN once
;; <Rs232::Status> says DSR is missing. From the serial bus, the byte <Serial::ReceiveByte> brings, or RETURN once
;; <IoStatus> is not 0: after the last byte, or an error.
;; *Mapping the Commodore 64* names it CHRIN (M64, M64C), the name of <KernalCharacterIn>.
;; In: InputDevice = the device
;; Out: A = the character, carry = clear
;; Errors: carry = set, A = 0, from the tape when STOP is pressed while a block is wanted
;; Keeps: X
;; Entry:
;;   NotKeyboard = any device but the keyboard, by its number in A (<GetInput> comes here for all but the keyboard
;;     and RS-232)
;; Also: NBASIN (K64R1, K64R2, K64R3)
CharacterIn = $F157

.endscope

.scope Channels continued
.scope CharacterIn

;; Any device but the keyboard, by its number in A: the screen reads the logical line from the cursor's column to
;; its last column (<GetInput> comes here for all but the keyboard and RS-232).
;; Also: BN10 (K64R1, K64R2, K64R3)
NotKeyboard = $F166

;; The serial bus (carry set by the compare with 3), RS-232, or the tape, which reads a character and looks at the
;; byte after it, with X kept in <SavedX>.
;; Also: BN20 (K64R1, K64R2, K64R3)
NotScreen = $F173

;; Puts back the byte looked at, for the next call, and returns the character with X restored; carry clear.
;; Also: JTG35 (K64R1, K64R2, K64R3)
TapeCharacter = $F18D

;; STOP while looking at the next byte: the character is dropped, and A = the 0 that came back.
;; Also: JTG36 (K64R1, K64R2, K64R3)
TapeError = $F193

;; Returns carry set, with X restored.
;; Also: JTG37 (K64R1, K64R2, K64R3)
TapeReturn = $F196

;; The tape buffer's next byte. When the buffer is used up, the file's next block is read into it and the index
;; starts again past the block's type byte; carry set and A = 0 if STOP gives that up.
;; Also: JTGET (K64R1, K64R2, K64R3)
NextTapeByte = $F199

;; A = the byte at Y, <Tape::BufferIndex>, with zero set if it is 0; carry clear.
;; Also: JTG10 (K64R1, K64R2, K64R3)
FromBuffer = $F1A9

;; The serial bus: once <IoStatus> is not 0 (the last byte has come, with EOI, or there was an error), A = RETURN,
;; and nothing more is asked for.
;; Also: BN30 (K64R1, K64R2, K64R3)
FromSerial = $F1AD

;; A = RETURN, the end of the input (RS-232 comes here once DSR is missing too).
;; Also: BN31 (K64R1, K64R2, K64R3)
EndOfInput = $F1B1

;; Carry clear.
;; Also: BN32 (K64R1, K64R2, K64R3)
Done = $F1B3

;; Returns.
;; Also: BN33 (K64R1, K64R2, K64R3)
Return = $F1B4

;; On to <Serial::ReceiveByte>, which returns the byte.
;; Also: BN35 (K64R1, K64R2, K64R3)
ReceiveByte = $F1B5

;; RS-232: waits for a byte that isn't 0, since 0 is what an empty input buffer gives (so a real 0 is passed over),
;; unless <Rs232::Status> says DSR (or DCD, which nothing sets) is missing: then A = RETURN.
;; Also: BN50 (K64R1, K64R2, K64R3)
FromRs232 = $F1B8

.endscope
.endscope

.scope Channels continued

;; <CharacterOutVector>'s default, CHROUT: sends A to the output device.
;;
;; The screen prints it or carries out its control code (<ScreenOut>); the serial bus buffers it, sending the byte
;; before it (<Serial::SendByte>); the tape puts it in the tape buffer, writing the buffer as a block when it is full;
;; RS-232 puts it in the output buffer, starting the sender if it is idle (<Rs232::CharacterOut>), and waits while the
;; buffer is full. A, X and Y are kept, except that STOP on the tape returns A = 0.
;;
;; Device 0, the keyboard, which CHKOUT refuses, would go to RS-232: the tape and RS-232 are told apart by the device
;; number's bit 0.
;; *Mapping the Commodore 64* names it CHROUT (M64, M64C), the name of <KernalCharacterOut>.
;; In: A = the character, OutputDevice = the device
;; Out: A = the character, carry = clear
;; Errors: carry = set, A = 0, from the tape when STOP is pressed while a full buffer is written
;; Keeps: X, Y
;; Entry:
;;   ToTape = into the tape buffer with carry set, to RS-232 with carry clear (<Close> comes here for the end of file's
;;     0)
;; Also: NBSOUT (K64R1, K64R2, K64R3)
CharacterOut = $F1CA

.endscope

.scope Channels continued
.scope CharacterOut

;; Not the screen: a serial device (carry set by the compare with 3) gets it through <Serial::SendByte>.
;; Also: BO10 (K64R1, K64R2, K64R3)
NotScreen = $F1D5

;; The tape or RS-232: carry = the device's bit 0, set for the tape (1) and clear for RS-232 (2).
;; Also: BO20 (K64R1, K64R2, K64R3)
NotSerial = $F1DB

;; Into the tape buffer with carry set, or to RS-232 with carry clear, with X and Y saved; the character waits in
;; <Temporary1> (<Close> comes here for the end of file's 0).
;; Also: CASOUT (K64R1, K64R2, K64R3)
ToTape = $F1DD

;; Stores the character at Y, <Tape::BufferIndex>.
;; Also: JTP10 (K64R1, K64R2, K64R3)
Store = $F1F8

;; Carry clear (RS-232 comes here too).
;; Also: RSTOA (K64R1, K64R2, K64R3)
Success = $F1FC

;; Restores X and Y, and A = the character from <Temporary1>; after STOP, A = 0 with carry set.
;; Also: RSTOR (K64R1, K64R2, K64R3)
Restore = $F1FD

;; Returns.
;; Also: RSTOR1 (K64R1, K64R2, K64R3)
Done = $F207

;; RS-232: <Rs232::CharacterOut> takes the character from <Temporary1>.
;; Also: BO50 (K64R1, K64R2, K64R3)
ToRs232 = $F208

.endscope
.endscope

.scope Channels continued

;; <SelectInputVector>'s default, CHKIN: makes logical file X the input for CHRIN and GETIN, and the current file.
;;
;; A serial device is told to talk, with the file's secondary address; RS-232 is <Rs232::SelectInput>'s, which sets
;; <InputDevice> and waits as its handshake needs; the keyboard and the screen need nothing; a tape file must have been
;; opened for reading.
;; *Mapping the Commodore 64* names it CHKIN (M64, M64C), the name of <KernalSelectInput>.
;; In: X = the logical file
;; Out: InputDevice = the file's device, carry = clear
;; Errors: carry = set, A = 3 if the file is not open, 6 for a tape file being written, 5 if a serial device does not
;;   answer, the channels reset by <Error>
;; Also: NCHKIN (K64R1, K64R2, K64R3)
SelectInput = $F20E

.endscope

.scope Channels continued
.scope SelectInput

;; The file is open: it becomes the current file. The keyboard and the screen need nothing more.
;; Also: JX310 (K64R1, K64R2, K64R3)
Found = $F216

;; The tape: the file must have been opened for reading, with secondary address 0.
;; Also: JX315 (K64R1, K64R2, K64R3)
OnTape = $F22A

;; <InputDevice> = A, the device; carry clear.
;; Also: JX320 (K64R1, K64R2, K64R3)
SetDevice = $F233

;; The serial bus: TALK, then the secondary address, which also turns the bus around, or with none just the
;; turnaround.
;; Also: JX330 (K64R1, K64R2, K64R3)
SerialDevice = $F237

;; The secondary address, through <Serial::SendTalkSecondary>.
;; Also: JX340 (K64R1, K64R2, K64R3)
SendSecondary = $F245

;; A = the device again: `DEVICE NOT PRESENT` if <IoStatus>'s bit 7 says nothing answered.
;; Also: JX350 (K64R1, K64R2, K64R3)
CheckPresent = $F248

.endscope
.endscope

.scope Channels continued

;; <SelectOutputVector>'s default, CHKOUT: makes logical file X the output for CHROUT, and the current file.
;;
;; A serial device is told to listen, with the file's secondary address; RS-232 is <Rs232::SelectOutput>'s, which sets
;; <OutputDevice> and waits as its handshake needs; the screen needs nothing; the keyboard can't be written, and a tape
;; file must have been opened for writing.
;; *Mapping the Commodore 64* names it CHKOUT (M64, M64C), the name of <KernalSelectOutput>.
;; In: X = the logical file
;; Out: OutputDevice = the file's device, carry = clear
;; Errors: carry = set, A = 3 if the file is not open, 7 for the keyboard or a tape file being read, 5 if a serial
;;   device does not answer, the channels reset by <Error>
;; Also: NCKOUT (K64R1, K64R2, K64R3)
SelectOutput = $F250

.endscope

.scope Channels continued
.scope SelectOutput

;; The file is open: it becomes the current file. The keyboard can't be written.
;; Also: CK5 (K64R1, K64R2, K64R3)
Found = $F258

;; `NOT OUTPUT FILE`: the keyboard, or a tape file opened for reading.
;; Also: CK20 (K64R1, K64R2, K64R3)
NotOutputFile = $F25F

;; The screen needs nothing; RS-232 goes to <Rs232::SelectOutput>.
;; Also: CK10 (K64R1, K64R2, K64R3)
NotKeyboard = $F262

;; The tape: the file must have been opened for writing, with a secondary address other than 0.
;; Also: CK15 (K64R1, K64R2, K64R3)
OnTape = $F26F

;; <OutputDevice> = A, the device; carry clear.
;; Also: CK30 (K64R1, K64R2, K64R3)
SetDevice = $F275

;; The serial bus: LISTEN, then the secondary address, or with none ATN released.
;;
;; The BNE after <Serial::ReleaseAtn> counts on CIA 2's port A not reading 0 once ATN's bit is cleared: its bits 0
;; and 1, which pick the VIC-II's 16K bank, are both 1 for the bank start-up chooses, and bit 2, RS-232's send line,
;; is high while idle. Were they all 0, it would fall through and send A = 0 to the device as a secondary address.
;; Also: CK40 (K64R1, K64R2, K64R3)
SerialDevice = $F279

;; The secondary address, through <Serial::SendSecondary>, which releases ATN after it.
;; Also: CK50 (K64R1, K64R2, K64R3)
SendSecondary = $F286

;; A = the device again: `DEVICE NOT PRESENT` if <IoStatus>'s bit 7 says nothing answered.
;; Also: CK60 (K64R1, K64R2, K64R3)
CheckPresent = $F289

.endscope
.endscope

.scope Channels continued

;; <CloseVector>'s default, CLOSE: closes logical file A and takes it out of the file tables.
;;
;; A tape file being written gets its end-of-file 0 and its last block, and an end-of-tape header after it when it
;; was opened with secondary address 2; a serial file gets its close command (<CloseSerialFile>); RS-232 turns its
;; NMIs off (<Rs232::ResetPort>) and gives its buffers' pages back to the top of memory, returning as <Rs232::Open>
;; does: carry set, A = <Rs232::MEMORY_TOP_MOVED>, X and Y = the new top. A file that isn't open is no error.
;; *Mapping the Commodore 64* names it CLOSE (M64, M64C), the name of <KernalClose>.
;; In: A = the logical file
;; Out: carry = clear (set for RS-232, as above)
;; Errors: carry = set, A = 0, after STOP while a tape file's last block is written; the file stays in the tables
;; Entry:
;;   Remove = removes table entry A, moving the last entry into its place (RS-232 comes here)
;; Also: NCLOSE (K64R1, K64R2, K64R3)
Close = $F291

.endscope

.scope Channels continued
.scope Close

;; The file is open: it becomes the current file, and its table index goes on the stack. Then by the device: the
;; keyboard and the screen need nothing.
;; Also: JX050 (K64R1, K64R2, K64R3)
Found = $F298

;; The input buffer's page is back, if it had one; now the output buffer's.
;; Also: CLS010 (K64R1, K64R2, K64R3)
InputFreed = $F2BA

;; Both buffers' pointers cleared, and the top of memory set to X and Y through <Rs232::Open::LowerMemoryTop>.
;; Also: CLS020 (K64R1, K64R2, K64R3)
Deallocate = $F2BF

;; The tape: a file being read needs nothing; one being written gets its end-of-file 0 in the buffer, through
;; <CharacterOut::ToTape> with carry set, and its last block. <Tape::BufferAddress>'s answer, whether the buffer has
;; been taken away, is not looked at.
;; Also: JX115 (K64R1, K64R2, K64R3)
OnTape = $F2C8

;; The last block is written: a file opened with secondary address 2 gets an end-of-tape header after it.
;; Also: JX117 (K64R1, K64R2, K64R3)
LastBlockWritten = $F2E0

;; The serial bus: <CloseSerialFile>.
;; Also: JX120 (K64R1, K64R2, K64R3)
SerialDevice = $F2EE

;; Takes the file's table index back off the stack.
;; Also: JX150 (K64R1, K64R2, K64R3)
RemoveEntry = $F2F1

;; Removes table entry A: <OpenFileCount> goes down one, and unless the entry was the last, the last one moves into
;; its place (RS-232 comes here).
;; Also: JXRMV (K64R1, K64R2, K64R3)
Remove = $F2F2

;; Carry clear.
;; Also: JX170 (K64R1, K64R2, K64R3)
Done = $F30D

;; Returns.
;; Also: JX175 (K64R1, K64R2, K64R3)
Return = $F30E

.endscope
.endscope

.scope Channels continued

;; Clears <IoStatus> and looks logical file X up in <FileNumbers>, from the last entry down.
;; In: X = the logical file
;; Out: zero = set if found, X = its index, or $FF if not found, A = the logical file
;; Keeps: Y
;; Entry:
;;   FileInA = looks up logical file A, leaving <IoStatus> as it is (<Close> enters here)
;; Also: LOOKUP (K64R1, K64R2, K64R3)
FindFile = $F30F

.endscope

.scope Channels continued
.scope FindFile

;; Looks up logical file A, leaving <IoStatus> as it is (<Close> enters here).
;; Also: JLTLK (K64R1, K64R2, K64R3)
FileInA = $F314

;; Each entry, from the last: zero is clear when X goes below 0.
;; Also: JX600 (K64R1, K64R2, K64R3)
Next = $F316

.endscope
.endscope

.scope Channels continued

;; Makes table entry X the current file: <LogicalFile>, <Device> and <SecondaryAddress> = the entry's.
;; In: X = the entry's index
;; Out: A = the secondary address
;; Keeps: X, Y
;; Entry:
;;   Done = returns (<FindFile> ends here when the file is not found)
;; Also: JZ100 (K64R1, K64R2, K64R3)
FetchFile = $F31F

.endscope

.scope Channels continued
.scope FetchFile

;; Returns (<FindFile> ends here when the file is not found).
;; Also: JZ101 (K64R1, K64R2, K64R3)
Done = $F32E

.endscope
.endscope

.scope Channels continued

;; <CloseAllFilesVector>'s default, CLALL: forgets every open file, sending no device its close command, and falls into
;; <ResetChannels>.
;; *Mapping the Commodore 64* names it CLALL (M64, M64C), the name of <KernalCloseAll>.
;; Out: OpenFileCount = 0, OutputDevice = 3, InputDevice = 0, A = 0, X = 3
;; Keeps: Y
;; Also: NCLALL (K64R1, K64R2, K64R3)
CloseAll = $F32F

;; <ResetChannelsVector>'s default, CLRCHN: puts input back on the keyboard and output on the screen, first sending
;; UNLISTEN to a serial device that was the output and UNTALK to one that was the input.
;; *Mapping the Commodore 64* names it CLRCHN (M64, M64C), the name of <KernalResetChannels>.
;; Out: OutputDevice = 3, the screen, InputDevice = 0, the keyboard, A = 0, X = 3
;; Keeps: Y
;; Also: NCLRCH (K64R1, K64R2, K64R3)
ResetChannels = $F333

.endscope

.scope Channels continued
.scope ResetChannels

;; The input device: UNTALK if it is on the serial bus.
;; Also: JX750 (K64R1, K64R2, K64R3)
CheckInput = $F33C

;; <OutputDevice> = 3, the screen, and <InputDevice> = 0, the keyboard.
;; Also: CLALL2 (K64R1, K64R2, K64R3)
Defaults = $F343

.endscope
.endscope

.scope Channels continued

;; <OpenVector>'s default, OPEN: opens the current file, as SETLFS and SETNAM set it, and adds it to the file tables.
;;
;; The secondary address is stored with <SECONDARY_DATA> added. A serial file with a secondary address and a name gets
;; its open command (<OpenSerialFile>); RS-232 is set up by <Rs232::Open>; the tape asks for PLAY and finds the file,
;; or with a secondary address other than 0 asks for RECORD and writes a data file's header; the keyboard and the
;; screen need nothing.
;;
;; The file stays in the tables when its device then fails, and STOP while a tape header is written is not reported. On
;; the tape, an end-of-tape header ends the search as STOP does, carry set with no error and A = 5; and since
;; <Tape::FindHeader> loads <VerifyFlag> back into A, STOP during the search reports `FILE NOT FOUND` when the last LOAD
;; was a VERIFY.
;; *Mapping the Commodore 64* names it OPEN (M64, M64C), the name of <KernalOpen>.
;; In: LogicalFile = the file's number, Device = its device, SecondaryAddress = 0-15, or $FF for none, FileName = the
;;   name, FileNameLength = its length
;; Out: carry = clear (set for RS-232: see <Rs232::Open>)
;; Errors: carry = set, A = 6 for logical file 0, 2 if the file is open, 1 if ten are, 9 if <TapeBuffer> has been taken
;;   away, 4 if the tape has no such file, 5 if a serial device does not answer, 0 after STOP on the tape
;; Entry:
;;   Success = carry clear (<OpenSerialFile> returns here when it sends nothing)
;; Also: NOPEN (K64R1, K64R2, K64R3)
Open = $F34A

.endscope

.scope Channels continued
.scope Open

;; Not logical file 0, which is refused as `NOT INPUT FILE`: `FILE OPEN` if this one is open already.
;; Also: OP98 (K64R1, K64R2, K64R3)
NotKeyboard = $F351

;; Not open yet: `TOO MANY FILES` if <OPEN_FILES_LIMIT> are.
;; Also: OP100 (K64R1, K64R2, K64R3)
NotOpen = $F359

;; The new table entry, with <SECONDARY_DATA> added to the secondary address. Then by the device: the keyboard and
;; the screen are done, and a serial file gets <OpenSerialFile>.
;; Also: OP110 (K64R1, K64R2, K64R3)
AddEntry = $F362

;; RS-232, through <Rs232::Open>, or the tape.
;; Also: OP150 (K64R1, K64R2, K64R3)
OnTape = $F384

;; The tape: `ILLEGAL DEVICE NUMBER` if <TapeBuffer> has been taken away (moved below $0200).
;; Also: OP152 (K64R1, K64R2, K64R3)
NotRs232 = $F38B

;; Secondary address 0 reads: PRESS PLAY ON TAPE, SEARCHING, and the file by its name, or the next header with none.
;; Also: OP155 (K64R1, K64R2, K64R3)
Buffer = $F393

;; `FILE NOT FOUND`.
;; Also: OP160 (K64R1, K64R2, K64R3)
NotFound = $F3AC

;; No name: the next header, of any kind.
;; Also: OP170 (K64R1, K64R2, K64R3)
AnyFile = $F3AF

;; Any other secondary address writes: PRESS RECORD & PLAY ON TAPE, then a data file's header with the name.
;; Also: OP200 (K64R1, K64R2, K64R3)
Write = $F3B8

;; The buffer index: at the buffer's end for a file being read, so that the first CHRIN reads a block; after the
;; block's type byte, <TAPE_DATA>, for one being written.
;; Also: OP171 (K64R1, K64R2, K64R3)
SetBuffer = $F3C2

;; <Tape::BufferIndex> = A.
;; Also: OP172 (K64R1, K64R2, K64R3)
SetIndex = $F3D1

;; Carry clear (<OpenSerialFile> returns here when it sends nothing).
;; Also: OP175 (K64R1, K64R2, K64R3)
Success = $F3D3

;; Returns.
;; Also: OP180 (K64R1, K64R2, K64R3)
Done = $F3D4

.endscope
.endscope

.scope Channels continued

;; Sends a serial file's open command: LISTEN, the secondary address with <SECONDARY_OPEN>, the file name, UNLISTEN.
;; A file with no secondary address ($FF) or no name gets nothing, and <IoStatus> is left as it is; otherwise it is
;; cleared first.
;;
;; If the device does not answer, it drops its own return address and goes to <Error::DeviceNotPresent>, so its
;; caller (<Open>, <Load> or <Save>) returns with the error. The length is checked again at
;; <OpenSerialFile::SendName>, where it can't be 0.
;; In: Device = the device, SecondaryAddress = with <SECONDARY_DATA> added, FileName = the name, FileNameLength = its
;;   length
;; Out: carry = clear
;; Errors: carry = set, A = 5, DEVICE NOT PRESENT, returned from the caller's caller
;; Keeps: X
;; Also: OPENI (K64R1, K64R2, K64R3)
OpenSerialFile = $F3D5

.endscope

.scope Channels continued
.scope OpenSerialFile

;; The name, if it has one.
;; Also: OP35 (K64R1, K64R2, K64R3)
SendName = $F3F6

;; Each character, through <Serial::SendByte>.
;; Also: OP40 (K64R1, K64R2, K64R3)
NextCharacter = $F3FC

;; UNLISTEN, which sends the last character with EOI, and carry clear, through <CloseSerialFile::Unlisten>.
;; Also: OP45 (K64R1, K64R2, K64R3)
Unlisten = $F406

.endscope
.endscope

.scope Rs232 continued

;; Opens RS-232 on the user port, device 2, for <Channels::Open>: its lines reset (<ResetPort>), the file name's first
;; four bytes as the settings, the bit time for the baud rate, and a 256-byte buffer each way, taken from the top of
;; memory.
;;
;; The name's bytes go to <Control> (the baud rate, word length and stop bits) and <Command> (parity, duplex and
;; handshake), as a 6551's registers have them, and to the two bytes of <HalfBitTime>, a rate of the caller's own. The
;; bit time, <Rs232::BitTime>, is twice a half bit's time less <START_BIT_LATENCY> plus twice <START_BIT_LATENCY>: a
;; whole bit's time, in clock cycles.
;;
;; In 901227-01 the half bit's time is the baud rate's entry in <BaudRates>, worked out for a 1 MHz clock, or
;; <HalfBitTime> for rate 0. 901227-02 and -03 take the entry from <BaudRates> on an NTSC machine and from the PAL table
;; they add in the patch area on a PAL one (as the TV standard flag they add says), for the two machines' clocks, and
;; keep it in <HalfBitTime>, from which the NMI also times the start bit; rate 0 still uses <HalfBitTime> as given. In
;; every revision, rates 11 to 15 read past the tables' ten entries.
;;
;; With x-line handshaking (<Command>'s bit 0), DSR (bit 7 of <Cia2PortB>) must be on. In 901227-01 it returns at once
;; if it isn't, through <SelectOutput::DsrError>, with <Status> = <STATUS_NO_DSR>, carry clear and no buffers: a buffer
;; pointer still 0 would then put RS-232's bytes in page 0 once the file is used. 901227-02 and -03 call
;; <SelectOutput::DsrError> and go on, so the buffers are always there.
;; In: FileName = the settings, FileNameLength = how many, up to 4
;; Out: carry = set, A = <MEMORY_TOP_MOVED>, X = the new top of memory's low byte, Y = its high byte
;; Errors: carry = clear, A = <STATUS_NO_DSR>, in 901227-01 when x-line handshaking finds DSR off
;; Entry:
;;   LowerMemoryTop = sets the top of memory to X and Y and returns carry set with A = <MEMORY_TOP_MOVED>, which BASIC
;;     takes as the signal to use the new top (<Channels::Close> comes here to raise it again)
;; Also: OPN232 (K64R1, K64R2, K64R3)
Open = $F409

.endscope

.scope Rs232 continued
.scope Open

;; Up to four bytes of the file name, into <Control> and on.
;; Also: OPN020 (K64R1, K64R2, K64R3)
CopyParameters = $F40F

;; <WordBits> = <CountWordBits>'s count: the word's bits plus one. Then the baud rate.
;; Also: OPN025 (K64R1, K64R2, K64R3)
Bits = $F41D

;; PAL: the rate's entry in <PalBaudRates>.
;; Also: OPN026 (K64R2, K64R3)
PalRate = $F43A

;; <HalfBitTime> = the rate's entry, the half bit's time less <START_BIT_LATENCY>.
;; Also: OPN027 (K64R2, K64R3)
StoreRate = $F440

;; <Rs232::BitTime> = twice <HalfBitTime> plus twice <START_BIT_LATENCY>, the doubling started here and finished by
;; <SetBitTime>.
;; Also: OPN028 (K64R2, K64R3)
BitTime = $F446

;; With x-line handshaking (<Command>'s bit 0), DSR (<Cia2PortB>'s bit 7) must be on, or <SelectOutput::DsrError>
;; records it missing.
;; Also: OPN030 (K64R1, K64R2, K64R3)
CheckDsr = $F44D

;; Both buffers empty.
;; Also: OPN050 (K64R1, K64R2, K64R3)
ResetBuffers = $F45C

;; The input buffer, if it has no page yet, gets the one below the top of memory, which <Startup::MemoryTop::Read>
;; leaves in X and Y.
;; Also: OPN055 (K64R1, K64R2, K64R3)
TakeInputPage = $F468

;; The output buffer, if it has no page yet, gets the one below that.
;; Also: OPN060 (K64R1, K64R2, K64R3)
TakeOutputPage = $F474

;; Sets the top of memory to X and Y, and returns carry set with A = <MEMORY_TOP_MOVED>, which BASIC takes as the
;; signal to use the new top (<Channels::Close> comes here to raise it again).
;; Also: MEMTCF (K64R1, K64R2, K64R3)
LowerMemoryTop = $F47D

.endscope
.endscope

.scope Rs232 continued

;; Puts RS-232's lines at rest, for OPEN and CLOSE: CIA 2's NMIs all off and none enabled in <EnabledInterrupts>, RTS
;; and DTR made outputs and raised, and the send line high.
;; Out: Y = 0
;; Keeps: X
;; Also: CLN232 (K64R1, K64R2, K64R3)
ResetPort = $F483

.endscope

.scope Channels continued

;; The jump table's LOAD, at $FFD5: <LoadAddress> = X and Y, where a program loads when the secondary address is 0, then
;; on through <LoadVector>, falling into <LoadThroughVector>.
;; *Mapping the Commodore 64* names it LOAD (M64, M64C), the name of <KernalLoad>.
;; In: A = 0 to load, otherwise to verify, X = the load address's low byte, Y = its high byte
;; Also: LOADSP (K64R1, K64R2, K64R3)
LoadToAddress = $F49E

;; Goes on through <LoadVector>: to <Load>, unless a program has pointed the vector at its own code.
;; Commodore's listings name it LOAD (K64R1, K64R2, K64R3), the name of <KernalLoad>.
LoadThroughVector = $F4A2

;; <LoadVector>'s default: LOAD or VERIFY of the current file from the tape or the serial bus, into memory at
;; <LoadAddress> or at the file's own address.
;;
;; With secondary address 0 a program loads at <LoadAddress>, otherwise at the address it was saved from; on the tape, a
;; fixed program (<TAPE_PROGRAM_FIXED>) always does. VERIFY compares instead of storing, and a byte that differs sets
;; <STATUS_SECOND_PASS_ERROR> in <IoStatus>. The serial bus needs a name: it reads the file on channel 0
;; (<SECONDARY_LOAD>), its address first, then the bytes until EOI, asking again for a byte that times out, and STOP
;; ends it. The tape finds the first program whose name starts with the one given, or with no name the next program, and
;; reads it as one block; read errors are left in <IoStatus>.
;;
;; On the tape, an end-of-tape header ends the search as STOP does, carry set with no error and A = 5; and since
;; <Tape::FindHeader> loads <VerifyFlag> back into A, STOP during a VERIFY's search reports `FILE NOT FOUND`.
;; In: A = 0 to load, otherwise to verify, Device = the device, SecondaryAddress = 0 to load at <LoadAddress>,
;;   LoadAddress = where to load, FileName = the name, FileNameLength = its length
;; Out: carry = clear, X = the low byte of the address after the last byte loaded, Y = its high byte
;; Errors: carry = set, A = 9 for the keyboard, the screen or RS-232, or if <TapeBuffer> has been taken away, 8 for the
;;   serial bus with no name, 4 if the file is not found, 5 if a serial device does not answer, 16 if the tape's header
;;   could not be read, 0 after STOP
;; Also: NLOAD (K64R1, K64R2, K64R3)
Load = $F4A5

.endscope

.scope Channels continued
.scope Load

;; `ILLEGAL DEVICE NUMBER`: the keyboard or the screen.
;; Also: LD10 (K64R1, K64R2, K64R3)
BadDevice = $F4AF

;; Not the keyboard: the screen can't load either, the tape and RS-232 go on at <Load::OnTape>, and the serial bus
;; needs a name.
;; Also: LD20 (K64R1, K64R2, K64R3)
NotKeyboard = $F4B2

;; The serial bus: the secondary address kept in X, SEARCHING, the file opened on channel 0, TALK, and the file's
;; first two bytes, its address; a read timeout on the first is `FILE NOT FOUND`.
;; Also: LD25 (K64R1, K64R2, K64R3)
SerialDevice = $F4BF

;; LOADING or VERIFYING.
;; Also: LD30 (K64R1, K64R2, K64R3)
Loading = $F4F0

;; Each byte until EOI: the read timeout bit cleared, and STOP checked, which closes the file.
;; Also: LD40 (K64R1, K64R2, K64R3)
NextByte = $F4F3

;; A byte; one that timed out is asked for again. VERIFY compares it with memory, and sets
;; <STATUS_SECOND_PASS_ERROR> in <IoStatus> when it differs.
;; Also: LD45 (K64R1, K64R2, K64R3)
Receive = $F501

;; Stores the byte (Y = 0, from <VerifyFlag>).
;; Also: LD50 (K64R1, K64R2, K64R3)
Store = $F51C

;; On to the next address.
;; Also: LD60 (K64R1, K64R2, K64R3)
Advance = $F51E

;; Until the byte that came with EOI: then UNTALK, and the file's close command.
;; Also: LD64 (K64R1, K64R2, K64R3)
CheckEnd = $F524

;; `FILE NOT FOUND`.
;; Also: LD90 (K64R1, K64R2, K64R3)
NotFound = $F530

;; Device 1 or 2: carry = its bit 0, so RS-232 (2) can't load, `ILLEGAL DEVICE NUMBER`.
;; Also: LD100 (K64R1, K64R2, K64R3)
OnTape = $F533

;; The tape: `ILLEGAL DEVICE NUMBER` if <TapeBuffer> has been taken away.
;; Also: LD102 (K64R1, K64R2, K64R3)
NotRs232 = $F539

;; PRESS PLAY ON TAPE, then SEARCHING.
;; Also: LD104 (K64R1, K64R2, K64R3)
Buffer = $F541

;; The next header, by the name if there is one: the end of the tape and STOP return (as above), and any other
;; failure is `FILE NOT FOUND`.
;; Also: LD112 (K64R1, K64R2, K64R3)
Search = $F549

;; No name: the next header of any kind.
;; Also: LD150 (K64R1, K64R2, K64R3)
AnyHeader = $F556

;; A header, of type X: if it could not be read, carry set with A = <STATUS_SECOND_PASS_ERROR>; a data file's is
;; passed over.
;; Also: LD170 (K64R1, K64R2, K64R3)
HeaderFound = $F55D

;; A fixed program, or a secondary address other than 0: <LoadAddress> = the address it was saved from, the header's
;; bytes 1 and 2.
;; Also: LD177 (K64R1, K64R2, K64R3)
Fixed = $F56C

;; A relocatable program loads at <LoadAddress>, unless the secondary address asks for its own.
;; Also: LD178 (K64R1, K64R2, K64R3)
Relocatable = $F579

;; <EndAddress> = <LoadAddress> plus the program's length, the header's end address less its start, and
;; <Tape::LoadAddress> = <LoadAddress>; then LOADING or VERIFYING, and the program, as one block, through
;; <Tape::ReadBlock>.
;; Also: LD179 (K64R1, K64R2, K64R3)
SetEnd = $F57D

;; Carry clear; X and Y = the address after the last byte.
;; Also: LD180 (K64R1, K64R2, K64R3)
Success = $F5A9

;; Returns.
;; Also: LD190 (K64R1, K64R2, K64R3)
Done = $F5AE

.endscope
.endscope

.scope Channels continued

;; Prints SEARCHING, and FOR and the file name when there is one, if <MessageMode> lets the control messages through.
;; In: FileName = the name, FileNameLength = its length
;; Keeps: X
;; Entry:
;;   PrintName = prints the file name, if there is one, whatever <MessageMode> says (<PrintSaving> comes here)
;; Also: LUKING (K64R1, K64R2, K64R3)
PrintSearching = $F5AF

.endscope

.scope Channels continued
.scope PrintSearching

;; Prints the file name, if there is one, whatever <MessageMode> says (<PrintSaving> comes here).
;; Also: OUTFN (K64R1, K64R2, K64R3)
PrintName = $F5C1

;; Each character, through <KernalCharacterOut>.
;; Also: LD110 (K64R1, K64R2, K64R3)
NextCharacter = $F5C7

;; Returns.
;; Also: LD115 (K64R1, K64R2, K64R3)
Done = $F5D1

.endscope
.endscope

.scope Channels continued

;; Prints LOADING, or VERIFYING when <VerifyFlag> is set, if <MessageMode> lets the control messages through.
;; In: VerifyFlag = 0 for LOAD
;; Out: carry = clear
;; Keeps: X
;; Also: LODING (K64R1, K64R2, K64R3)
PrintLoading = $F5D2

.endscope

.scope Channels continued
.scope PrintLoading

;; Prints the message in Y through <PrintControlMessage>.
;; Also: LD410 (K64R1, K64R2, K64R3)
Print = $F5DA

.endscope
.endscope

.scope Channels continued

;; The jump table's SAVE, at $FFD8: the memory from the address the zero-page pointer at A holds up to X and Y. It
;; sets <Tape::LoadAddress> and <EndAddress>, and falls into <SaveThroughVector>.
;; *Mapping the Commodore 64* names it SAVE (M64, M64C), the name of <KernalSave>.
;; In: A = the zero-page address of a pointer to the first byte, X = the low byte of the address after the last byte,
;;   Y = its high byte
;; Also: SAVESP (K64R1, K64R2, K64R3)
SaveRange = $F5DD

;; Goes on through <SaveVector>: to <Save>, unless a program has pointed the vector at its own code.
;; Commodore's listings name it SAVE (K64R1, K64R2, K64R3), the name of <KernalSave>.
SaveThroughVector = $F5EA

;; <SaveVector>'s default: saves the memory from <Tape::LoadAddress> up to <EndAddress> as the current file, to the tape
;; or the serial bus.
;;
;; The serial bus needs a name: the file is opened on channel 1 (<SECONDARY_SAVE>) and gets the start address, then
;; the bytes; STOP closes it. The tape is <SaveToTape>'s.
;; In: Tape::LoadAddress = the first byte, EndAddress = the address after the last, Device = the device,
;;   SecondaryAddress = for the tape, <SECONDARY_TAPE_FIXED> and <SECONDARY_TAPE_END>, FileName = the name,
;;   FileNameLength = its length
;; Out: carry = clear
;; Errors: carry = set, A = 9 for the keyboard, the screen or RS-232, or if <TapeBuffer> has been taken away, 8 for the
;;   serial bus with no name, 5 if a serial device does not answer, 0 after STOP
;; Entry:
;;   BadDevice = ILLEGAL DEVICE NUMBER (<SaveToTape> comes here when <TapeBuffer> has been taken away)
;;   Break = STOP: closes the serial file and returns A = 0, carry set (<Load> comes here too)
;; Also: NSAVE (K64R1, K64R2, K64R3)
Save = $F5ED

.endscope

.scope Channels continued
.scope Save

;; `ILLEGAL DEVICE NUMBER`: the keyboard or the screen.
;; Also: SV10 (K64R1, K64R2, K64R3)
BadDevice = $F5F1

;; Not the keyboard: the screen can't be saved to either, the tape and RS-232 are <SaveToTape>'s, and the serial bus
;; uses channel 1 and needs a name.
;; Also: SV20 (K64R1, K64R2, K64R3)
NotKeyboard = $F5F4

;; The serial bus: the file opened, SAVING, LISTEN on channel 1, and the start address's two bytes first.
;; Also: SV25 (K64R1, K64R2, K64R3)
SerialDevice = $F605

;; Each byte up to <EndAddress>, with STOP checked after each.
;; Also: SV30 (K64R1, K64R2, K64R3)
NextByte = $F624

;; STOP: closes the file; A = 0, carry set (<Load> comes here too).
;; Also: BREAK (K64R1, K64R2, K64R3)
Break = $F633

;; On to the next address (only a wrap to $0000 falls through).
;; Also: SV40 (K64R1, K64R2, K64R3)
Advance = $F63A

;; UNLISTEN, which sends the last byte with EOI, then falls into <CloseSerialFile>.
;; Also: SV50 (K64R1, K64R2, K64R3)
Unlisten = $F63F

.endscope
.endscope

.scope Channels continued

;; Sends a serial file's close command: LISTEN, the secondary address with <SECONDARY_CLOSE>, UNLISTEN. A file with no
;; secondary address gets nothing.
;; In: Device = the device, SecondaryAddress = with <SECONDARY_DATA> added
;; Out: carry = clear
;; Keeps: X, Y
;; Entry:
;;   Unlisten = UNLISTEN, and carry clear (<OpenSerialFile> ends here)
;; Also: CLSEI (K64R1, K64R2, K64R3)
CloseSerialFile = $F642

.endscope

.scope Channels continued
.scope CloseSerialFile

;; UNLISTEN (<OpenSerialFile> ends here).
;; Also: CUNLSN (K64R1, K64R2, K64R3)
Unlisten = $F654

;; Carry clear.
;; Also: CLSEI2 (K64R1, K64R2, K64R3)
Done = $F657

.endscope
.endscope

.scope Channels continued

;; <Save>'s tape half: RS-232 can't save; RECORD and PLAY, SAVING, a program header, the program as a block, and an
;; end-of-tape header after it when the secondary address has <SECONDARY_TAPE_END>.
;;
;; The header is a relocatable program's (<TAPE_PROGRAM>), or a fixed one's (<TAPE_PROGRAM_FIXED>) when the secondary
;; address has <SECONDARY_TAPE_FIXED>.
;; In: A = the device, 1 or 2, SecondaryAddress = the secondary address as SETLFS set it
;; Out: carry = clear
;; Errors: carry = set, A = 9 for RS-232, or if <TapeBuffer> has been taken away, 0 after STOP
;; Entry:
;;   Done = returns (<PrintSaving> comes here with the messages off)
;; Also: SV100 (K64R1, K64R2, K64R3)
SaveToTape = $F659

.endscope

.scope Channels continued
.scope SaveToTape

;; The tape (device 1, carry set by its bit 0): `ILLEGAL DEVICE NUMBER` if <TapeBuffer> has been taken away; then
;; PRESS RECORD & PLAY ON TAPE, and SAVING.
;; Also: SV102 (K64R1, K64R2, K64R3)
NotRs232 = $F65F

;; The header's type in X: a fixed program's if the secondary address asks for one, otherwise a relocatable one's.
;; Also: SV105 (K64R1, K64R2, K64R3)
ChooseHeader = $F66C

;; The header, then the program; then the end-of-tape header if it is asked for.
;; Also: SV106 (K64R1, K64R2, K64R3)
WriteHeader = $F676

;; Carry clear.
;; Also: SV110 (K64R1, K64R2, K64R3)
Success = $F68D

;; Returns (<PrintSaving> comes here with the messages off).
;; Also: SV115 (K64R1, K64R2, K64R3)
Done = $F68E

.endscope
.endscope

.scope Channels continued

;; Prints SAVING and the file name, if <MessageMode> lets the control messages through.
;; In: FileName = the name, FileNameLength = its length
;; Keeps: X
;; Also: SAVING (K64R1, K64R2, K64R3)
PrintSaving = $F68F

.endscope

.scope Clock continued

;; Counts a jiffy on <JiffyClock>, setting the clock back to 0 at <CLOCK_WRAP>, and copies the keyboard's rows for
;; column 7 into <StopKeyRow> for the STOP test, unless STOP is down with a key of the SHIFT keys' columns.
;;
;; The IRQ calls it every jiffy, through the jump table at $FFEA, before the keyboard scan, which leaves column 7
;; selected in <KeyboardColumns>. With STOP down, it selects the SHIFT keys' columns instead and reads the rows: any key
;; down there, not only a SHIFT, leaves <StopKeyRow> as it was, so that SHIFT with STOP (RUN) isn't taken for STOP. It
;; then puts back in <KeyboardColumns> the rows it read for column 7, which is column 7's selection, $7F, only when STOP
;; is the one key of that column down; with another one too (CTRL, the Commodore key, Q, 1, 2, the space bar or the left
;; arrow) it selects that key's column as well, until the next scan sets <KeyboardColumns> again.
;; Commodore's listings and *Mapping the Commodore 64* name it UDTIM (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalTickClock>.
;; Out: A = the keyboard's rows for column 7
;; Keeps: Y
;; Entry:
;;   ReadStopRow = reads the STOP key's column into <StopKeyRow>, without counting a jiffy (the NMI, for RESTORE, and
;;     the tape's wait for the end of an operation come here)
Tick = $F69B

.endscope

.scope Clock continued
.scope Tick

;; One jiffy more on the clock.
;; Also: UD20 (K64R1, K64R2, K64R3)
Count = $F69D

;; At <CLOCK_WRAP>, back to 0: the clock, less the count, without a borrow.
;; Also: UD30 (K64R1, K64R2, K64R3)
CheckWrap = $F6A7

;; Reads <KeyboardRows> until two reads agree; bit 7 set means STOP is up, and the rows go to <StopKeyRow>.
;; Also: UD60 (K64R1, K64R2, K64R3)
ReadStopRow = $F6BC

;; Reads <KeyboardRows> until two reads agree; then <KeyboardColumns> gets column 7's rows back, and any key down
;; leaves <StopKeyRow> alone.
;; Also: UD70 (K64R1, K64R2, K64R3)
ReadShiftRows = $F6CC

;; <StopKeyRow> = the rows for column 7.
;; Also: UD80 (K64R1, K64R2, K64R3)
StoreRow = $F6DA

;; Returns.
;; Also: UD90 (K64R1, K64R2, K64R3)
Done = $F6DC

.endscope
.endscope

.scope Clock continued

;; Reads the jiffy clock into A, X and Y, lowest byte first, with interrupts off so the IRQ can't count between the
;; bytes; it falls into <Set>, which stores the same bytes back and turns interrupts on.
;;
;; So it returns with interrupts on, even if they were off when it was called. The jump table's RDTIM, at $FFDE,
;; comes here.
;; Commodore's listings and *Mapping the Commodore 64* name it RDTIM (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalReadClock>.
;; Out: A = the lowest byte, X = the middle byte, Y = the highest, interrupt = clear
Read = $F6DD

;; Sets the jiffy clock from A, X and Y, lowest byte first, with interrupts off meanwhile; it returns with them on.
;; The jump table's SETTIM, at $FFDB, comes here.
;; Commodore's listings and *Mapping the Commodore 64* name it SETTIM (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSetClock>.
;; In: A = the lowest byte, X = the middle byte, Y = the highest
;; Out: interrupt = clear
;; Keeps: A, X, Y
Set = $F6E4

.endscope

.scope Channels continued

;; <TestStopKeyVector>'s default, STOP: whether STOP was down at the last jiffy, from <StopKeyRow>. If it was, the
;; channels are reset (<KernalResetChannels>) and the keyboard buffer emptied.
;; *Mapping the Commodore 64* names it STOP (M64, M64C), the name of <KernalTestStopKey>.
;; Out: zero = set if STOP is down, A = <StopKeyRow> if it isn't, 0 if it is
;; Keeps: Y
;; Also: NSTOP (K64R1, K64R2, K64R3)
TestStopKey = $F6ED

.endscope

.scope Channels continued
.scope TestStopKey

;; Returns.
;; Also: STOP2 (K64R1, K64R2, K64R3)
Done = $F6FA

.endscope
.endscope

.scope Channels continued

;; The kernal's errors: each entry loads its number (one of the KERNAL_ERROR_* constants) and skips the entries after it
;; with <OPCODE_BIT>, so all of them reach the same end: the channels reset (<KernalResetChannels>), I/O ERROR # and the
;; number printed if <MessageMode>'s bit 6 lets the error messages through, and A = the number with carry set.
;;
;; A routine jumps to its error, so the error returns to that routine's caller.
;; Out: A = the error number, carry = set
;; Entry:
;;   TooManyFiles = error 1, `TOO MANY FILES`, at the start
;;   FileOpen = error 2, `FILE OPEN`
;;   FileNotOpen = error 3, `FILE NOT OPEN`
;;   FileNotFound = error 4, `FILE NOT FOUND`
;;   DeviceNotPresent = error 5, `DEVICE NOT PRESENT`
;;   NotInputFile = error 6, `NOT INPUT FILE`
;;   NotOutputFile = error 7, `NOT OUTPUT FILE`
;;   MissingFileName = error 8, `MISSING FILE NAME`
;;   IllegalDevice = error 9, `ILLEGAL DEVICE NUMBER`, which every error goes on from
Error = $F6FB

.endscope

.scope Channels continued
.scope Error

;; `TOO MANY FILES`, error 1: OPEN with ten files open. <Error> itself starts here.
;; Also: ERROR1 (K64R1, K64R2, K64R3)
TooManyFiles = $F6FB

;; `FILE OPEN`, error 2: OPEN of a logical file that is open already.
;; Also: ERROR2 (K64R1, K64R2, K64R3)
FileOpen = $F6FE

;; `FILE NOT OPEN`, error 3: CHKIN or CHKOUT of a logical file that isn't open.
;; Also: ERROR3 (K64R1, K64R2, K64R3)
FileNotOpen = $F701

;; `FILE NOT FOUND`, error 4: LOAD or OPEN found no such file.
;; Also: ERROR4 (K64R1, K64R2, K64R3)
FileNotFound = $F704

;; `DEVICE NOT PRESENT`, error 5: nothing answered on the serial bus.
;; Also: ERROR5 (K64R1, K64R2, K64R3)
DeviceNotPresent = $F707

;; `NOT INPUT FILE`, error 6: CHKIN of a tape file being written, or OPEN of logical file 0.
;; Also: ERROR6 (K64R1, K64R2, K64R3)
NotInputFile = $F70A

;; `NOT OUTPUT FILE`, error 7: CHKOUT of the keyboard or of a tape file being read.
;; Also: ERROR7 (K64R1, K64R2, K64R3)
NotOutputFile = $F70D

;; `MISSING FILE NAME`, error 8: LOAD or SAVE on the serial bus with no name.
;; Also: ERROR8 (K64R1, K64R2, K64R3)
MissingFileName = $F710

;; `ILLEGAL DEVICE NUMBER`, error 9: LOAD or SAVE on the keyboard, the screen or RS-232, or the tape with its buffer
;; taken away. Every error goes on from here: the channels reset, I/O ERROR # and the number printed if the error
;; messages are on, and A = the number with carry set.
;; Also: ERROR9 (K64R1, K64R2, K64R3)
IllegalDevice = $F713

;; A = the error number, carry set.
;; Also: EREXIT (K64R1, K64R2, K64R3)
Return = $F729

.endscope
.endscope

.scope Tape continued

;; Reads blocks until a header: a program's, a fixed program's or a data file's, or the end of the tape. With messages
;; on, prints FOUND and the first 16 characters of the header's name, then pauses.
;;
;; Every block is read as a load, whatever <VerifyFlag> says, and <VerifyFlag> is put back after each. Data blocks, and
;; blocks of any other type, are passed over.
;;
;; The pause, after the name, waits for a key in the STOP key's column (STOP, the space bar, C=, CTRL, Q, 1, 2 or the
;; left arrow), as the jiffy interrupt reads that column's rows into <StopKeyRow>. In 901227-01 it has no end without
;; one; 901227-02 and -03 also end it when the jiffy clock's middle byte has gone three steps on (in their patch at
;; $E4E0), after about 8.5 to 12.8 seconds.
;; In: TapeBuffer = the tape buffer
;; Out: carry = clear, X = the header's type (<TAPE_PROGRAM>, <TAPE_PROGRAM_FIXED> or <TAPE_DATA_HEADER>), the header in
;;   the tape buffer
;; Errors: carry = set at the end of the tape (A = <TAPE_END_OF_TAPE>) or for STOP (A = <VerifyFlag>, 0 or 1)
;; Keeps: VerifyFlag
;; Also: FAH (K64R1, K64R2, K64R3)
FindHeader = $F72C

.endscope

.scope Tape continued
.scope FindHeader

;; A header: X = its type; FOUND and its name, when <MessageMode> lets the control messages through.
;; Also: FAH50 (K64R1, K64R2, K64R3)
Found = $F74B

;; Prints the header's first 16 characters of name.
;; Also: FAH55 (K64R1, K64R2, K64R3)
PrintName = $F757

;; The pause after the name: until a key in the STOP key's column is down, or (901227-02 and -03) the time is up.
;; Also: FAH56 (K64R1, K64R2, K64R3)
Pause = $F761

;; Returns carry clear, for a header.
;; Also: FAH45 (K64R1, K64R2, K64R3)
Success = $F767

;; Returns.
;; Also: FAH40 (K64R1, K64R2, K64R3)
Done = $F769

.endscope
.endscope

.scope Tape continued

;; Writes a header of type A: the tape buffer filled with the type, the start and end addresses and the file name,
;; padded with spaces, written as a block with a long leader. <Tape::LoadAddress> and <EndAddress> are the file's
;; addresses on entry and again on return; the block is written from the buffer meanwhile.
;;
;; When <TapeBuffer> no longer points at a buffer (<BufferAddress>), nothing is written, and carry comes back clear.
;; In: A = the header's type, Tape::LoadAddress = the file's start, EndAddress = its end, FileName = the name,
;;   FileNameLength = its length, TapeBuffer = the tape buffer
;; Out: carry = clear, A = 0 (the type when there is no buffer)
;; Errors: carry = set if STOP was pressed (A = 0)
;; Keeps: Tape::LoadAddress, LoadAddressHigh, EndAddress, EndAddressHigh
;; Also: TAPEH (K64R1, K64R2, K64R3)
WriteHeader = $F76A

.endscope

.scope Tape continued
.scope WriteHeader

;; Fills the buffer with spaces, from its end down to byte 1.
;; Also: BLNK2 (K64R1, K64R2, K64R3)
Blank = $F781

;; Copies the file name after the addresses: <Temporary1> indexes the name, <Temporary2> the buffer.
;; Also: TH20 (K64R1, K64R2, K64R3)
CopyName = $F7A5

;; Writes the buffer as a block, with the header's long leader, then puts the file's addresses back.
;; Also: TH30 (K64R1, K64R2, K64R3)
Write = $F7B7

;; Returns.
;; Also: TH40 (K64R1, K64R2, K64R3)
Done = $F7CF

.endscope
.endscope

.scope Tape continued

;; Loads the tape buffer's address, and checks that there is one: a <TapeBuffer> whose high byte is 0 or 1 (in zero page
;; or the stack) means a program has taken the buffer away, and the tape routines then do nothing.
;; In: TapeBuffer = the tape buffer
;; Out: X = its low byte, Y = its high byte, carry = clear if the buffer has been taken away
;; Keeps: A
;; Also: ZZZ (K64R1, K64R2, K64R3)
BufferAddress = $F7D0

;; Sets <Tape::LoadAddress> and <EndAddress> to the tape buffer's start and its end (plus one), to read or write the
;; buffer as a block.
;; In: TapeBuffer = the tape buffer
;; Out: Tape::LoadAddress = the buffer's start, EndAddress = its end, X = its low byte, Y = its high byte
;; Also: LDAD1 (K64R1, K64R2, K64R3)
BufferBounds = $F7D7

;; Reads headers until one whose name starts with the current file name: the name's characters are compared with the
;; header's first ones, so a name of no length matches the first header found.
;; In: FileName = the name, FileNameLength = its length
;; Out: carry = clear, X = the header's type, the header in the tape buffer
;; Errors: carry = set as <FindHeader> reports it: at the end of the tape or for STOP
;; Keeps: VerifyFlag
;; Also: FAF (K64R1, K64R2, K64R3)
FindFile = $F7EA

.endscope

.scope Tape continued
.scope FindFile

;; Compares each character of the name: <Temporary1> indexes the name, <Temporary2> the header.
;; Also: FAF20 (K64R1, K64R2, K64R3)
Compare = $F7F7

;; Returns carry clear, for the file.
;; Also: FAF30 (K64R1, K64R2, K64R3)
Found = $F80B

;; Returns.
;; Also: FAF40 (K64R1, K64R2, K64R3)
Done = $F80C

.endscope
.endscope

.scope Tape continued

;; Moves <BufferIndex> to the next byte of the tape buffer, for the channel routines' reads and writes.
;; In: BufferIndex = the byte last used
;; Out: Y = the new index, carry = set when it has reached the buffer's end, X = <TapeBuffer>'s low byte
;; Keeps: A
;; Also: JTP20 (K64R1, K64R2, K64R3)
NextBufferByte = $F80D

;; Waits for the Datasette's PLAY: prints PRESS PLAY ON TAPE (whatever <MessageMode> says) and waits until a key is
;; down, then prints OK. Returns at once, printing nothing, when a key is already down.
;;
;; The cassette's sense line cannot tell PLAY from the other keys, so any key that closes it ends the wait.
;; Out: carry = clear
;; Errors: carry = set if STOP was pressed (A = 0, the channels reset by <KernalTestStopKey>)
;; Entry:
;;   Prompt = prints message Y (<WaitForRecord>'s) instead, and waits the same way
;; Also: CSTE1 (K64R1, K64R2, K64R3)
WaitForPlay = $F817

.endscope

.scope Tape continued
.scope WaitForPlay

;; Prints message Y, and waits; <WaitForRecord> enters here with its own.
;; Also: CS30 (K64R1, K64R2, K64R3)
Prompt = $F81E

;; Watches STOP and the cassette's keys; then OK.
;; Also: CS40 (K64R1, K64R2, K64R3)
Wait = $F821

.endscope
.endscope

.scope Tape continued

;; Checks the Datasette's keys: the cassette's sense line, bit 4 of the 6510's port, is low while one is down. It
;; reads the line a second time before it decides, so a key must still be down.
;; Out: zero = set while a key is down, carry = clear, A = <PORT_CASSETTE_SWITCH>
;; Keeps: X, Y
;; Entry:
;;   Done = returns carry clear (the prompts return through it when a key is already down)
;; Also: CS10 (K64R1, K64R2, K64R3)
KeysDown = $F82E

.endscope

.scope Tape continued
.scope KeysDown

;; Returns carry clear (the prompts return through it when a key is already down).
;; Also: CS25 (K64R1, K64R2, K64R3)
Done = $F836

.endscope
.endscope

.scope Tape continued

;; Waits for the Datasette's RECORD and PLAY, as <WaitForPlay> does for PLAY: prints PRESS RECORD & PLAY ON TAPE and
;; waits until a key is down. The sense line cannot tell whether RECORD is down too.
;; Out: carry = clear
;; Errors: carry = set if STOP was pressed (A = 0)
;; Also: CSTE2 (K64R1, K64R2, K64R3)
WaitForRecord = $F838

;; Reads a block into the tape buffer, as a load: clears <IoStatus> and <VerifyFlag>, sets the buffer's bounds and falls
;; into <ReadBlock>.
;; In: TapeBuffer = the tape buffer
;; Out: carry = clear, A = 0, the block in the tape buffer, IoStatus = the read's errors
;; Errors: carry = set if STOP was pressed (A = 0), IoStatus = the block's errors, as <ReadBlock> reports them
;; Also: RBLK (K64R1, K64R2, K64R3)
ReadHeader = $F841

;; Reads a block to <Tape::LoadAddress> up to <EndAddress>, or verifies memory against it: asks for PLAY, then runs
;; <ReadInterrupt> until both copies are read (the second read through even when nothing is needed from it).
;; In: Tape::LoadAddress = where the block goes, EndAddress = its end, VerifyFlag = 1 to verify
;; Out: carry = clear, A = 0, IoStatus = the read's errors
;; Errors: carry = set if STOP was pressed (A = 0), IoStatus = <STATUS_SHORT_BLOCK>, <STATUS_LONG_BLOCK>,
;;   <STATUS_SECOND_PASS_ERROR> or <STATUS_CHECKSUM_ERROR>
;; Also: TRD (K64R1, K64R2, K64R3)
ReadBlock = $F84A

;; Writes the tape buffer as a block: sets its bounds and falls into <WriteBlock>.
;; In: TapeBuffer = the tape buffer
;; Out: carry = clear, A = 0
;; Errors: carry = set if STOP was pressed (A = 0)
;; Also: WBLK (K64R1, K64R2, K64R3)
WriteBuffer = $F864

;; Writes <Tape::LoadAddress> up to <EndAddress> as a block, twice, with a data block's leader: asks for RECORD and PLAY
;; first.
;; In: Tape::LoadAddress = the block's start, EndAddress = its end (plus one)
;; Out: carry = clear, A = 0
;; Errors: carry = set if STOP was pressed (A = 0)
;; Entry:
;;   WithLeader = with the leader the caller has put in <ShortCountHigh> (<WriteHeader>'s is longer)
;;   Begin = with carry set, returns (<ReadBlock> comes here when STOP ended its prompt); clear, starts writing
;; Also: TWRT (K64R1, K64R2, K64R3)
WriteBlock = $F867

.endscope

.scope Tape continued
.scope WriteBlock

;; With the leader the caller has put in <ShortCountHigh> (<WriteHeader>'s is longer).
;; Also: TWRT2 (K64R1, K64R2, K64R3)
WithLeader = $F86B

;; With carry set (STOP at the prompt), returns; <ReadBlock> comes here for that too. Otherwise starts writing:
;; timer B's interrupts, through the leader's handler.
;; Also: TWRT3 (K64R1, K64R2, K64R3)
Begin = $F86E

.endscope
.endscope

.scope Tape continued

;; Runs a tape operation: takes CIA 1's interrupts and the IRQ over (keeping the vector in <SavedIrq>), blanks the
;; screen, turns the motor on, and waits until the handler has finished and put the vector back (<Finish>), or STOP
;; is pressed.
;;
;; Timer B is started here, one-shot from whatever its latch holds: writing, its first interrupt begins the leader;
;; reading, the first edge starts it again for the first pulse. Timer A's control, with its 50 Hz bit, is kept in
;; <TimerAControl> for <SetTimeout>. (Timer B's control gets timer A's bits too, its 50 Hz bit there the alarm bit,
;; until the first half pulse or edge writes it again.)
;;
;; The jiffy interrupt is off meanwhile, so the jiffy clock stands still for the whole operation (the VIC-20's ticks it
;; in this wait). The wait reads the STOP key's column itself (<Clock::Tick::ReadStopRow>), for <CheckStop>. It compares
;; only the vector's high byte, which the tape's handlers ($F92C-$FC92) never share with the kernal's IRQ, $EA31.
;; In: A = the CIA 1 interrupts to turn on, X = the handler (<READ_HANDLER> or <LEADER_HANDLER>), interrupt = set
;;   (masked)
;; Out: carry = clear, A = 0
;; Errors: carry = set if STOP was pressed (A = 0)
;; Also: TAPE (K64R1, K64R2, K64R3)
Run = $F875

.endscope

.scope Tape continued
.scope Run

;; A delay while the motor comes up to speed.
;; Also: TP32 (K64R1, K64R2, K64R3)
Delay = $F8B5

;; The delay's inner loop.
;; Also: TP35 (K64R1, K64R2, K64R3)
DelayInner = $F8B7

;; Waits until the IRQ vector is back, watching STOP.
;; Also: TP40 (K64R1, K64R2, K64R3)
WaitDone = $F8BE

.endscope
.endscope

.scope Tape continued

;; Stops the tape if STOP is down: <Finish>es the operation and returns from the routine that called this one, to its
;; caller, with carry set. Otherwise returns at once with carry clear.
;;
;; The STOP test (<KernalTestStopKey>) also resets the channels and empties the keyboard buffer when STOP is down.
;; Out: carry = clear, A = <StopKeyRow>, when STOP is not down
;; Errors: carry = set, A = 0, when STOP stopped the tape: the return skips the caller
;; Entry:
;;   ReleaseIrq = marks <SavedIrq> as holding no vector (its high byte 0), A = 0, carry as it was (<Run> and
;;     <WriteBlock> return through it)
;; Also: TSTOP (K64R1, K64R2, K64R3)
CheckStop = $F8D0

.endscope

.scope Tape continued
.scope CheckStop

;; Marks <SavedIrq> as holding no vector (its high byte 0); A = 0, carry as it was. <Run> and <WriteBlock> return
;; through it.
;; Also: STOP3 (K64R1, K64R2, K64R3)
ReleaseIrq = $F8DC

;; Returns.
;; Also: STOP4 (K64R1, K64R2, K64R3)
Done = $F8E1

.endscope
.endscope

.scope Tape continued

;; Sets CIA 1's timer A to run out when the next bit (or the marker's end) is overdue: (X + 5 times <TimeCorrection>)
;; times 4 cycles after <ReadInterrupt> started timer B again, just after the edge. It works from timer B's count: timer
;; B started from $FFFF, so its count plus the time is the time left.
;;
;; Timer A is started again running continuously from that time, and <TimeoutPending> set to say it has not run out yet.
;; Its read of the interrupt flags clears the timer's old flag, and with it the flag of any edge that came meanwhile;
;; for such an edge it calls the IRQ handler itself (<Interrupts::SimulateIrq>), as if the edge had interrupted, so that
;; it is not lost.
;;
;; It ends with interrupts on, so the rest of the handler that called it can itself be interrupted.
;; In: X = the time, in units of 4 cycles, TimeCorrection = the correction for the tape's speed (signed)
;; Out: interrupt = clear (enabled)
;; Keeps: Y
;; Also: STT1 (K64R1, K64R2, K64R3)
SetTimeout = $F8E2

.endscope

.scope Tape continued
.scope SetTimeout

;; Times four: A and <Temporary> are the time in cycles, high and low.
;; Also: STT2 (K64R1, K64R2, K64R3)
Scale = $F8F7

;; Waits while timer B's low byte is about to roll over, so that its high byte read next goes with it; then timer A
;; = timer B's count plus the time, started.
;; Also: STT3 (K64R1, K64R2, K64R3)
WaitTimer = $F8FE

;; Interrupts on, and returns; the simulated interrupt's return comes here.
;; Also: STT4 (K64R1, K64R2, K64R3)
Resume = $F92A

.endscope
.endscope

.scope Tape continued

;; The IRQ handler while reading: times each pulse on CIA 1's timer B, classifies it as noise, a short, a long or a
;; marker, pairs the pulses into bits and the bits into bytes, and hands each byte to the byte handler (from
;; <HandleByte at ReadInterrupt::HandleByte>), which follows the block's countdown, stores or verifies its data, and
;; checks it.
;;
;; The first byte of a block (the countdown) is found by block sync, <SYNC_SHORTS> short pulses from a leader, then byte
;; sync, the first marker after it. The first copy's bad bytes are logged in <BadBytes>, and only they are taken from
;; the second copy. Errors go to <IoStatus>. When the block is done, <Finish> puts the IRQ vector back, which ends
;; <Run>'s wait.
;;
;; It runs for timer A's interrupt as well as for the read line's edges, and times either as a pulse; reading the
;; interrupt flags clears them, so it keeps them in <InterruptFlags> to tell later whether timer A has run out. It runs
;; from the kernal's IRQ entry, which has pushed A, X and Y, while <IrqVector> points here, or from <SetTimeout>'s
;; simulated interrupt, and <Interrupts::NmiHandler::Return> ends it, pulling them back. Its low byte's subtraction from
;; timer B uses whatever carry it was entered with, so a length can be one count off.
;; Also: READ (K64R1, K64R2, K64R3)
ReadInterrupt = $F92C

.endscope

.scope Tape continued
.scope ReadInterrupt

;; Classifies the pulse by its length: a short (X = 0), a long (X = 1), or a marker, against limits that each add
;; <TimeCorrection> once more. After the parity bit, any pulse is taken as a marker.
;; Also: RJDJ (K64R1, K64R2, K64R3)
ClassifyPulse = $F969

;; On to <LongLong>, out of a branch's reach.
;; Also: JRAD2 (K64R1, K64R2, K64R3)
ToLongLong = $F988

;; A pulse longer than a marker: once byte sync is found, the byte's <ReadError> is set.
;; Also: SRER (K64R1, K64R2, K64R3)
SetError = $F98B

;; A short pulse: <ZeroesCount> up.
;; Also: RADX2 (K64R1, K64R2, K64R3)
Short = $F993

;; A long pulse: <ZeroesCount> down.
;; Also: RADL (K64R1, K64R2, K64R3)
One = $F997

;; Adds the pulse's distance from its ideal (its limit less <IDEAL_MARGIN>) to <TimingAdjust>, and moves to the
;; dipole's other pulse. After the first, keeps its kind in <FirstPulse>.
;; Also: RAD5 (K64R1, K64R2, K64R3)
Servo = $F999

;; Once byte sync is found, checks whether timer A has run out, the bit's time up: its flag in this interrupt's
;; flags (<InterruptFlags>), or <TimeoutPending> still 0 from the last time out. Otherwise returns.
;; Also: RDBK (K64R1, K64R2, K64R3)
CheckTimer = $F9AC

;; The bit's time is up: it ends with what came, X as its second pulse (a pulse out of range has set <ReadError>);
;; after the parity bit, on to <LongLong>, for the marker. <TimeoutPending> is cleared until <SetTimeout> sets the
;; timer again.
;; Also: RADKX (K64R1, K64R2, K64R3)
TimedOut = $F9BC

;; After the parity bit: timer A set for the marker, and the parity, over the nine bits' second pulses, must come to
;; 0, or the byte's <ReadError> is set.
;; Also: RADP (K64R1, K64R2, K64R3)
CheckParity = $F9C9

;; Returns from the interrupt.
;; Also: RADBK (K64R1, K64R2, K64R3)
Return = $F9D2

;; The dipole's second pulse: moves <TimeCorrection> one step by <TimingAdjust>'s sign, down for pulses that came
;; short, up for long ones.
;; Also: RAD3 (K64R1, K64R2, K64R3)
SecondHalf = $F9D5

;; The pulses came long: each limit later.
;; Also: ROUT2 (K64R1, K64R2, K64R3)
Slower = $F9DE

;; Compares the dipole's two pulses. Unlike, they are a data bit. Two longs are an error; two shorts are a leader's,
;; and once <ZeroesCount> has counted <SYNC_SHORTS> more short pulses than long (about 8 dipoles), they set
;; <BlockSync>.
;; Also: ROUT1 (K64R1, K64R2, K64R3)
CompareHalves = $F9E0

;; A data bit: the second pulse added to the parity; once byte sync is found, the first pulse's kind (the bit's
;; value) shifted into <ByteBuffer>, and timer A set for the next bit. The ninth is the parity bit.
;; Also: RAD4 (K64R1, K64R2, K64R3)
DataBit = $F9F7

;; A marker-length pulse: with block sync but not yet byte sync, the marker that starts the block; otherwise see
;; <EndOfByte>.
;; Also: RAD2 (K64R1, K64R2, K64R3)
LongLong = $FA10

;; Within a byte's bits, a marker-length pulse is taken as a long; after the parity bit, it is the next byte's
;; marker. (On the way to <One>, A holds <BitCount>, not a limit, so <Servo> adds a wrong distance to
;; <TimingAdjust>.)
;; Also: RAD2Y (K64R1, K64R2, K64R3)
EndOfByte = $FA18

;; A marker: timer A set from its length, and the next edge (the marker's long) finishes the byte. The first marker
;; after a leader is byte sync: timer A's interrupt goes on, and the nothing read before it is marked bad.
;; Also: RAD2X (K64R1, K64R2, K64R3)
ByteMarker = $FA1F

;; Keeps <BlockSync> in <BlockSyncSaved> for the byte handler. Block sync while synchronized is the next leader, the
;; block's end: byte sync is dropped, and timer A's interrupt goes off.
;; Also: RADQ2 (K64R1, K64R2, K64R3)
PassByte = $FA44

;; Hands the byte just read on: <OutputCharacter> = it, <ByteErrors> = its errors and short pulses counted.
;; Also: RADK (K64R1, K64R2, K64R3)
HandBack = $FA53

;; Returns; the byte is handled at the marker's next edge.
;; Also: RDBK2 (K64R1, K64R2, K64R3)
ReturnFromMarker = $FA5D

;; The edge after a marker: a new byte begins, timer A is set for its first bit, and the byte handed on is handled.
;; While copies are left, <ShortCountLow> follows <BlockCount>.
;; Also: RADJ (K64R1, K64R2, K64R3)
FinishByte = $FA60

;; The byte handler, by <ReadMode>: passing over bytes until a leader (<READ_IGNORE>), loading (<READ_LOADING>),
;; counting the countdown down (a count), or waiting for the countdown (0).
;;
;; Passing over: a leader means a countdown comes next. Without one, after the first copy (<BlockCount> 1), the
;; bytes go on past the block's end: <STATUS_LONG_BLOCK>.
;; Also: RD15 (K64R1, K64R2, K64R3)
HandleByte = $FA70

;; A leader: waits for the countdown.
;; Also: RD12 (K64R1, K64R2, K64R3)
WaitForSync = $FA86

;; Returns from the interrupt.
;; Also: RD10 (K64R1, K64R2, K64R3)
Exit = $FA8A

;; Not passing over: loading, counting down, or waiting for the countdown. A good byte while waiting is the
;; countdown's first; its bit 7 says which copy it is, against <ShortCountLow> (even for the first copy, odd for the
;; second).
;; Also: RD20 (K64R1, K64R2, K64R3)
Mode = $FA8D

;; Carry set here is the wrong copy, passed over; the right one's count goes into <ReadMode>.
;; Also: RD22 (K64R1, K64R2, K64R3)
CheckBlock = $FAA3

;; Counts the countdown down (its later bytes are not checked); at its end, loading begins, at <Tape::LoadAddress>.
;; Also: RD200 (K64R1, K64R2, K64R3)
Countdown = $FAA9

;; Not the copy wanted: passes over bytes until the next leader.
;; Also: RD40 (K64R1, K64R2, K64R3)
IgnoreBytes = $FABA

;; While loading, a leader in the data means the block ended early, <STATUS_SHORT_BLOCK>, and the next countdown is
;; waited for.
;; Also: RD60 (K64R1, K64R2, K64R3)
Loading = $FAC0

;; At <EndAddress>, the block is done (the byte is its checksum). Otherwise, on the first copy, a verify that finds
;; memory different marks the byte bad.
;; Also: RD70 (K64R1, K64R2, K64R3)
CheckEnd = $FACE

;; The first copy: a bad byte's address is logged in <BadBytes>, while the log has room (<BAD_BYTES_LIMIT>); a bad
;; byte past it is <STATUS_SECOND_PASS_ERROR> at once, and is not stored. A logged byte is stored all the same.
;; Also: RD80 (K64R1, K64R2, K64R3)
LogError = $FAEB

;; The second copy: only the next logged address is taken again; verifying, it is compared with memory instead.
;; Also: RD58 (K64R1, K64R2, K64R3)
SecondPass = $FB08

;; A byte the second copy also got wrong is a second pass error; a good one is stored.
;; Also: RD52 (K64R1, K64R2, K64R3)
CheckRetry = $FB2F

;; <IoStatus> gets <STATUS_SECOND_PASS_ERROR>.
;; Also: RD55 (K64R1, K64R2, K64R3)
SecondPassError = $FB33

;; Stores the byte at <StartAddress>, unless verifying.
;; Also: RD59 (K64R1, K64R2, K64R3)
StoreByte = $FB3A

;; On to the next address; only an address that wraps to $0000 falls into the block's end.
;; Also: RD90 (K64R1, K64R2, K64R3)
Advance = $FB43

;; The block's end: passes over bytes until the next leader.
;; Also: RD160 (K64R1, K64R2, K64R3)
BlockEnd = $FB48

;; <ReadMode> = A; timer A's interrupt off and the interrupt flags cleared, with interrupts masked (until the
;; interrupt returns); one copy fewer in <BlockCount> (not below 0).
;; Also: RD161 (K64R1, K64R2, K64R3)
SetMode = $FB4A

;; A copy fewer left in <ShortCountLow>; with none, the read is done. With no bad bytes on the first copy,
;; <BlockCount> goes to 0: the second copy is still read through, but nothing is taken from it.
;; Also: RD167 (K64R1, K64R2, K64R3)
NextPass = $FB5C

;; Both copies read: <Finish> stops the tape and puts the IRQ vector back, and the checksum is worked out over
;; memory.
;; Also: RD175 (K64R1, K64R2, K64R3)
AllRead = $FB68

;; The exclusive or of every byte in memory from <Tape::LoadAddress> to <EndAddress>, in <ShortCountHigh>, against
;; the block's checksum, the last byte read; a difference is <STATUS_CHECKSUM_ERROR>. Verifying, memory was not
;; loaded, so this checks it.
;; Also: VPRTY (K64R1, K64R2, K64R3)
Checksum = $FB72

;; On to the interrupt's end.
;; Also: RD180 (K64R1, K64R2, K64R3)
ToReturn = $FB8B

.endscope
.endscope

.scope Tape continued

;; Points <StartAddress> back at the block's start, <Tape::LoadAddress>.
;; In: Tape::LoadAddress = the block's start
;; Out: StartAddress = it, A = its low byte
;; Keeps: X, Y
;; Also: RD300 (K64R1, K64R2, K64R3)
ResetAddress = $FB8E

;; Clears the counters for a new byte: 8 bits to come, the first pulse of a dipole, no error, even parity and no pulses
;; counted. Writing, <ReadError> and <ZeroesCount> say the marker's halves are written, so it clears those too.
;; Out: A = 0, zero = set, BitCount = 8, Dipole = 0, ReadError = 0, Parity = 0,
;;   ZeroesCount = 0
;; Keeps: X, Y
;; Also: NEWCH (K64R1, K64R2, K64R3)
NewByte = $FB97

;; Writes half a pulse: loads and starts timer B, whose interrupt ends the half, and toggles the cassette's write line.
;; The half is a short's or a long's by <OutputCharacter>'s bit 0 (0 short, 1 long). Reading the interrupt flags
;; acknowledges the timer's last interrupt.
;;
;; The line is low between operations, so it is low again when a pulse is done, unless STOP ended a write in a pulse's
;; first half: <Finish> leaves the line as it is (the VIC-20's sets it low).
;; In: OutputCharacter = the bit in bit 0
;; Out: zero = set when the line went low (the pulse is done), A = the line's bit, X = 0
;; Keeps: Y
;; Entry:
;;   Long = a long's half, whatever the bit
;;   Time = a half of A counts
;;   TimeHigh = a half of X times 256 plus A counts; X is kept
;; Also: WRITE (K64R1, K64R2, K64R3)
WritePulse = $FBA6

.endscope

.scope Tape continued
.scope WritePulse

;; A long's half, whatever the bit.
;; Also: WRTW (K64R1, K64R2, K64R3)
Long = $FBAD

;; A half of A counts.
;; Also: WRT1 (K64R1, K64R2, K64R3)
Time = $FBAF

;; A half of X times 256 plus A counts.
;; Also: WRTX (K64R1, K64R2, K64R3)
TimeHigh = $FBB1

.endscope
.endscope

.scope Tape continued

;; The IRQ handler while writing a block's bytes, at each half pulse's end. Each byte is a marker and a long, then its
;; eight bits from bit 0 and a parity bit that makes the number of 1s odd, each bit a dipole of two pulses, the second
;; the complement of the first. The countdown comes first, then the data, then the checksum.
;;
;; The routine's first part, which <DataByte at WriteData::DataByte> comes to past the checksum, marks the block's
;; end in <BlockEnding>'s bit 7: the next marker is the last, and the trailer follows it (the VIC-20's marks it in the
;; address's high byte). It runs from the kernal's IRQ entry, which has pushed A, X and Y, while <IrqVector> points at
;; <Interrupt at WriteData::Interrupt>, and each path ends through <Interrupts::NmiHandler::Return>, pulling them back.
;; Entry:
;;   Interrupt = the vector's target: the marker's halves, then the bits'
;;   NextByte = starts a copy's next byte, from the countdown while it lasts (<WriteLeader> comes here, with
;;     <SyncCountdown> set, when a leader ends)
;;   ToReturn = ends the interrupt (<WriteLeader> and <AllWritten> come here)
;; Also: WRTL3 (K64R1, K64R2, K64R3)
WriteData = $FBC8

.endscope

.scope Tape continued
.scope WriteData

;; The vector's target: the marker's halves first, then the long's, then the bits'. Past the block's end, the
;; marker's second half goes on to <BlockDone>.
;; Also: WRTN (K64R1, K64R2, K64R3)
Interrupt = $FBCD

;; The long after the marker.
;; Also: WRTN1 (K64R1, K64R2, K64R3)
NotLong = $FBE3

;; A bit: its dipole's two pulses, the second with <OutputCharacter>'s bit 0 turned over, which is added to the
;; parity.
;; Also: WRTN2 (K64R1, K64R2, K64R3)
DataBit = $FBF0

;; Returns from the interrupt.
;; Also: WRT3 (K64R1, K64R2, K64R3)
Return = $FC09

;; The next bit; after the eighth the parity bit, and after that a new byte.
;; Also: WRT2 (K64R1, K64R2, K64R3)
NextBit = $FC0C

;; A new byte: from the countdown while it lasts (clearing the checksum), then the data. Interrupts go back on.
;; Also: WRTS (K64R1, K64R2, K64R3)
NextByte = $FC16

;; The countdown's next byte: its count, A, one fewer left in <SyncCountdown>.
;; Also: WRTS1 (K64R1, K64R2, K64R3)
NextCount = $FC22

;; A countdown byte, 9 to 1, with <FIRST_COPY> set on the first copy.
;; Also: WRT61 (K64R1, K64R2, K64R3)
CountByte = $FC2C

;; At <EndAddress>, the checksum is next, marked by one past <StartAddressHigh>; past it, the block's end.
;; Also: WRT6 (K64R1, K64R2, K64R3)
DataByte = $FC30

;; The next data byte, added to the checksum. Only an address that wraps to $0000 falls into <ParityBit>.
;; Also: WRT7 (K64R1, K64R2, K64R3)
FetchByte = $FC3F

;; The parity bit: 1 when the byte's 1s are even, so that they come out odd.
;; Also: WRT4 (K64R1, K64R2, K64R3)
ParityBit = $FC4E

;; On to the interrupt's end.
;; Also: WRTBK (K64R1, K64R2, K64R3)
ToReturn = $FC54

;; A copy is written. After the last, the motor goes off first, so the last trailer goes out as the tape stops.
;; Also: WRNC (K64R1, K64R2, K64R3)
BlockDone = $FC57

;; The trailer: <TRAILER_LENGTH> short pulses through <WriteLeader>.
;; Also: WREND (K64R1, K64R2, K64R3)
Trailer = $FC5E

.endscope
.endscope

.scope Tape continued

;; The IRQ handler while writing a leader or a trailer of short pulses, counted in <ShortCountLow> and <ShortCountHigh>.
;; At its end, the data's handler takes over with a new countdown, or after the last copy's trailer <AllWritten> ends
;; the operation.
;;
;; <ShortCountLow> is not set for a leader, so its first count runs from what the byte holds (0 after a tape operation,
;; so 256). It runs from the kernal's IRQ entry, as <WriteData> does.
;; Also: WRTZ (K64R1, K64R2, K64R3)
WriteLeader = $FC6A

;; Ends a tape operation: the screen shown again, the motor off, CIA 1's interrupts off and then the jiffy timer and its
;; interrupt started again (<Startup::InitializeIo::StartJiffyTimer>, which also sets the serial bus's clock line as
;; start-up does), and the IRQ vector put back from <SavedIrq> if it holds one. Interrupts are masked meanwhile, and the
;; status register is put back. The write line is left as it is.
;; In: SavedIrq = the vector to put back, or a high byte of 0 for none
;; Out: IrqVector = the vector kept in <SavedIrq>, if any
;; Keeps: X, Y, P
;; Also: TNIF (K64R1, K64R2, K64R3)
Finish = $FC93

.endscope

.scope Tape continued
.scope Finish

;; Puts the status register back and returns.
;; Also: TNIQ (K64R1, K64R2, K64R3)
Done = $FCB6

.endscope
.endscope

.scope Tape continued

;; The last trailer is written: <Finish>es the operation, then ends the interrupt. <WriteLeader> comes here after the
;; last copy, though it sits after <Finish> in the ROM.
;; Also: STKY (K64R1, K64R2, K64R3)
AllWritten = $FCB8

;; Points <IrqVector> at the tape's handler X names in <InterruptHandlers>: <LEADER_HANDLER>, <DATA_HANDLER>, 12 for the
;; kernal's own IRQ, or <READ_HANDLER>.
;; In: X = the handler's number
;; Out: IrqVector = the handler, A = its high byte, zero = clear
;; Keeps: X, Y
;; Also: BSIV (K64R1, K64R2, K64R3)
SetIrqVector = $FCBD

;; Turns the cassette motor off: its line, bit 5 of the 6510's port, high.
;; Out: A = the port's value
;; Keeps: X, Y
;; Also: TNOF (K64R1, K64R2, K64R3)
MotorOff = $FCCA

;; Compares <StartAddress> with <EndAddress>: SAVE and the tape's read and write use it to find the end of a block.
;; In: StartAddress = the address reached, EndAddress = the end
;; Out: carry = set when <StartAddress> has reached <EndAddress>, zero = set when the high bytes' difference is 0 (at
;;   the end itself, clear past it)
;; Keeps: X, Y
;; Also: CMPSTE (K64R1, K64R2, K64R3)
CompareAddresses = $FCD1

;; Moves <StartAddress> up one.
;; In: StartAddress = the address
;; Out: StartAddress = the next, zero = set only when it wrapped to $0000
;; Keeps: A, X, Y, carry
;; Also: INCSAL (K64R1, K64R2, K64R3)
NextAddress = $FCDB

.endscope

.scope Tape continued
.scope NextAddress

;; Returns.
;; Also: INCR (K64R1, K64R2, K64R3)
Done = $FCE1

.endscope
.endscope

.scope Startup continued

;; The processor's reset vector's target: starts an auto-start cartridge, or else the 64 itself and BASIC.
;;
;; The stack is emptied, interrupts are held off and binary arithmetic is set. A cartridge whose signature
;; <FindCartridge> finds is started at once through <CartridgeColdStart>, with nothing else set up: it must call
;; <InitializeIo>, <TestMemory>, <RestoreVectors> and the screen editor's set-up itself. Otherwise the VIC-II is let
;; run, those run here, in that order (the listing moved the I/O first in 1982 to cure a problem with the disk drive),
;; and then the screen editor's set-up: <Editor::Initialize> in 901227-01, and `InitializeEditor`, which also finds out
;; whether the 64 is a PAL or an NTSC one, in -02 and -03. Then interrupts are let in and BASIC starts cold through
;; <BasicColdStart>. Neither returns.
;; Also: START (K64R1, K64R2, K64R3)
Reset = $FCE2

.endscope

.scope Startup continued
.scope Reset

;; No cartridge: the 64's own start-up, at $FCEF, which a program can jump to to start again without the cartridge
;; test.
;;
;; X is the place of the signature's byte that differed, 1 to 5, and goes to <VicControl2>, so that its bit 5 is
;; clear: set, it stops the VIC-II, which refreshes the RAM, on the first VIC-IIs.
;; Also: START1 (K64R1, K64R2, K64R3)
NoCartridge = $FCEF

.endscope
.endscope

.scope Startup continued

;; Tells whether an auto-start cartridge is at $8000: zero set when the five bytes at <CartridgeSignatureArea> are
;; <CartridgeSignature>'s.
;;
;; <Reset> asks at start-up, and the NMI handler when the RESTORE key is pressed.
;; Out: zero = set when the signature is there, X = 0 then, or else the place (5 to 1) of the first byte that
;;   differs, counting from the last
;; Keeps: Y
;; Also: A0INT (K64R1, K64R2, K64R3)
FindCartridge = $FD02

.endscope

.scope Startup continued
.scope FindCartridge

;; Compares each byte, from the last.
;; Also: A0IN1 (K64R1, K64R2, K64R3)
Next = $FD04

;; Returns: zero set if every byte matched, clear at the first that differs.
;; Also: A0IN2 (K64R1, K64R2, K64R3)
Done = $FD0F

.endscope
.endscope

.scope Startup continued

;; The signature of an auto-start cartridge, at $8004 after its two start addresses: CBM with each letter's high bit
;; set, then 80 ($C3 $C2 $CD $38 $30).
;; Also: TBLA0R (K64R1, K64R2, K64R3)
CartridgeSignature = $FD10

;; RESTOR's target: puts every RAM vector back to the kernal's own routine, from <DefaultVectors>, falling into
;; <RestoreVectors::Copy> with carry clear.
;;
;; Start-up comes here, and so do STOP-RESTORE and BRK before BASIC's warm start.
;; Commodore's listings and *Mapping the Commodore 64* name it RESTOR (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalRestoreVectors>.
;; Out: IrqVector..SaveVector+1 = <DefaultVectors>
;; Entry:
;;   Copy = VECTOR's target: with carry set, reads the 16 RAM vectors into the 32 bytes at X/Y; with carry clear,
;;     sets them from those bytes.
RestoreVectors = $FD15

.endscope

.scope Startup continued
.scope RestoreVectors

;; VECTOR's target: copies the 16 RAM vectors, <IrqVector> to <SaveVector>, to or from the 32 bytes at X/Y.
;;
;; With carry set the vectors are read into the bytes at X/Y, and written back to themselves unchanged; with carry
;; clear the bytes at X/Y are written into the vectors, and back to themselves. A program changes a vector by
;; reading them all, changing its copy, and setting them all from it. Interrupts are not held off: with them on, an
;; IRQ that comes between the writes of <IrqVector>'s two bytes goes through a vector half changed.
;; Commodore's listings and *Mapping the Commodore 64* name it VECTOR (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalCopyVectors>.
;; In: carry = set to read the vectors, clear to set them, X/Y = the address of the 32 bytes
;; Keeps: X, carry
Copy = $FD1A

;; Each byte, from the last: from the RAM vectors with carry set, from the bytes at X/Y with carry clear.
;; Also: MOVOS1 (K64R1, K64R2, K64R3)
Next = $FD20

;; Stores the byte both at X/Y and in the RAM vectors.
;; Also: MOVOS2 (K64R1, K64R2, K64R3)
Store = $FD27

.endscope
.endscope

.scope Startup continued

;; The RAM vectors' defaults, in their order from <IrqVector> to <SaveVector>: the jiffy interrupt, BRK, the NMI, the
;; channel routines, BRK's again for the 14th vector at $032E, which the kernal does not use, then LOAD and SAVE.
;; Also: VECTSS (K64R1, K64R2, K64R3)
DefaultVectors = $FD30

;; RAMTAS's target: clears the system's pages and finds the top of the RAM, for BASIC.
;;
;; $0002-$0101 (page 0 but the 6510's port, and the stack's first two bytes), page 2 and page 3 are cleared, the RAM
;; vectors with them (<RestoreVectors> sets those next), and <TapeBuffer> is pointed at the tape buffer. The test then
;; writes <TEST_PATTERN> and its rotation to each byte from $0400 up, putting the byte back after, until one does not
;; hold them: the first that fails, $A000 on a 64 with BASIC's ROM in, is the top of BASIC's RAM, plus one. That
;; byte keeps the pattern written to it; at $A000 it goes to the RAM under BASIC's ROM. Commodore's listing calls the
;; test "a $55,$AA test", but the second pattern is $AB, since it is rotated left with the carry the equal compare
;; set. The bottom is always $0800, and the screen always at $0400.
;; Commodore's listings and *Mapping the Commodore 64* name it RAMTAS (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalTestMemory>.
;; Out: MemoryStart = $0800, MemoryEnd = the first byte that failed, ScreenPage = <SCREEN_PAGE>, TapeBuffer =
;;   <TapeBufferArea>
TestMemory = $FD50

.endscope

.scope Startup continued
.scope TestMemory

;; Zeroes $0002-$0101, page 2 and page 3.
;; Also: RAMTZ0 (K64R1, K64R2, K64R3)
ClearPages = $FD53

;; The top of the RAM: from $0400, with Y = 0 and the pointer's low byte cleared with page 0.
;; Also: RAMTBT (K64R1, K64R2, K64R3)
SeekTop = $FD67

;; The next page.
;; Also: RAMTZ1 (K64R1, K64R2, K64R3)
NextPage = $FD6C

;; Tests the byte at (<Pointer>),Y with $55 and $AB, and puts its value back if it holds them.
;; Also: RAMTZ2 (K64R1, K64R2, K64R3)
Check = $FD6E

;; The byte failed: it is the top of BASIC's RAM, plus one; then the bottom and the screen, which are fixed.
;; Also: SIZE (K64R1, K64R2, K64R3)
TopFound = $FD88

.endscope
.endscope

.scope Tape continued

;; The interrupt routines the tape points <IrqVector> at, as <SetIrqVector> picks them by X: <WriteLeader> for a leader
;; or trailer, <WriteData::Interrupt> for a block's bytes, <Interrupts::Jiffy> again at the end, and <ReadInterrupt> for
;; reading.
;; Also: BSIT (K64R1, K64R2, K64R3)
InterruptHandlers = $FD9B

.endscope

.scope Startup continued

;; IOINIT's target: sets both CIAs, the SID and the 6510's port up for the 64's devices, and starts the jiffy
;; interrupt.
;;
;; Every CIA interrupt source is turned off and every timer stopped, in one-shot mode; CIA 1's port A drives the
;; keyboard's columns, all outputs, with the STOP key's column selected, and its port B reads the rows; CIA 2's port B,
;; the user port, is all inputs, and its port A set as <CIA2_PORT_A_SETUP> and <CIA2_PORT_A_DIRECTIONS> say. The
;; SID's volume goes to 0, and the 6510's port maps BASIC, the kernal and the I/O in, with the tape's motor off. Then
;; <InitializeIo::StartJiffyTimer> follows, which ends with the serial bus's CLK pulled.
;;
;; In 901227-02 and -03 the timer's count depends on `PalSystem`, which at power-on this reads before anything has set
;; it; <Reset> runs <TestMemory>, which clears it, and `InitializeEditor`, which sets it and starts the timer again,
;; after.
;; Commodore's listings and *Mapping the Commodore 64* name it IOINIT (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalInitializeIo>.
;; Keeps: Y
;; Entry:
;;   StartJiffyTimer = sets CIA 1's timer A to interrupt 60 times a second (about 61.4 on an NTSC 64 and 59.1 on a PAL
;;     one in 901227-01), starts it with its interrupt on, and pulls the serial bus's CLK; keeps X, Y
InitializeIo = $FDA3

.endscope

.scope Startup continued
.scope InitializeIo

;; Sets CIA 1's timer A to interrupt 60 times a second, from <JIFFY_TIMER_COUNT>, or in 901227-02 and -03 from
;; `JIFFY_TIMER_COUNT_PAL` on a PAL 64 (`PalSystem` not 0); then turns its interrupt on, starts it and pulls the
;; serial bus's CLK, through `StartJiffyInterrupt` in -02 and -03. The tape routines come here when they finish.
;; 901227-01's count is a sixtieth of a second at 1 MHz, so its interrupt comes about 61.4 times a second on an NTSC
;; 64 and 59.1 on a PAL one.
;;
;; Commodore's listings say the last step releases the CLK line, but it jumps to <Serial::PullClock>, which pulls
;; it: the -03 listing jumps to <Serial::ReleaseClock> instead, which would release it, but the -03 chip, like the
;; others, has <Serial::PullClock>'s address.
;; Keeps: X, Y
;; Also: IOKEYS (K64R1, K64R2, K64R3)
StartJiffyTimer = $FDDD

;; An NTSC 64's count.
;; Also: IO010 (K64R2, K64R3)
NtscTimer = $FDEC

;; The count's high byte.
;; Also: IO020 (K64R2, K64R3)
SetTimerHigh = $FDF3

.endscope
.endscope

.scope Channels continued

;; SETNAM's target: sets the file name for the next OPEN, LOAD or SAVE.
;; Commodore's listings and *Mapping the Commodore 64* name it SETNAM (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSetFileName>.
;; In: A = the name's length, 0 for none, X/Y = its address
;; Out: FileNameLength = A, FileName = X/Y
;; Keeps: A, X, Y
SetFileName = $FDF9

;; SETLFS's target: sets the logical file number, the device and the secondary address for the next OPEN, LOAD or
;; SAVE.
;; Commodore's listings and *Mapping the Commodore 64* name it SETLFS (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSetFile>.
;; In: A = the logical file number, X = the device, Y = the secondary address, $FF for none
;; Out: LogicalFile = A, Device = X, SecondaryAddress = Y
;; Keeps: A, X, Y
SetFile = $FE00

;; READST's target: returns the status of the last input or output, <IoStatus>, or for device 2 RS-232's,
;; <Rs232::Status>, which it then clears.
;;
;; The VIC-20's kernal loads 0 over RS-232's status before it returns; the 64's keeps it on the stack while it clears
;; the byte, and returns it. <IoStatus> is not cleared.
;; *Mapping the Commodore 64* names it READST (M64, M64C), the name of <KernalReadStatus>.
;; In: Device = the current device
;; Out: A = <IoStatus>, or <Rs232::Status> for device 2, zero = set when A is 0, negative = A's bit 7
;; Keeps: X, Y
;; Entry:
;;   SetMessages = SETMSG's target: sets <MessageMode> from A, then returns <IoStatus> in A
;;   SetStatus = adds A's bits to <IoStatus> and returns the result in A: how the serial bus, the tape and LOAD report
;;     what went wrong
;; Also: READSS (K64R1, K64R2, K64R3)
ReadStatus = $FE07

.endscope

.scope Channels continued
.scope ReadStatus

;; SETMSG's target: sets which messages the kernal prints, and falls into <ReadStatus::ReadIoStatus>.
;; Commodore's listings and *Mapping the Commodore 64* name it SETMSG (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSetMessages>.
;; In: A = the messages: bit 7 the control messages, bit 6 the error messages
;; Out: MessageMode = A, A = <IoStatus>
;; Keeps: X, Y
SetMessages = $FE18

;; Returns <IoStatus> in A, through <ReadStatus::SetStatus> with its own bits.
;; Commodore's listings name it READST (K64R1, K64R2, K64R3), the name of <KernalReadStatus>.
;; Out: A = <IoStatus>
;; Keeps: X, Y
ReadIoStatus = $FE1A

;; Adds A's bits to <IoStatus>: the serial bus, the tape and LOAD report what went wrong here.
;; In: A = the bits to add
;; Out: IoStatus = IoStatus or A, A = IoStatus
;; Keeps: X, Y
;; Also: UDST (K64R1, K64R2, K64R3)
SetStatus = $FE1C

.endscope
.endscope

.scope Serial continued

;; SETTMO's target: stores A in <TimeoutFlag>, the PET's IEEE-488 timeout switch, which the 64's serial routines never
;; read.
;; Commodore's listings and *Mapping the Commodore 64* name it SETTMO (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSetTimeout>.
;; In: A = the switch
;; Keeps: A, X, Y
SetTimeout = $FE21

.endscope

.scope Startup continued

;; MEMTOP's target: reads or sets the top of BASIC's RAM, <MemoryEnd>.
;; Commodore's listings and *Mapping the Commodore 64* name it MEMTOP (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalMemoryTop>.
;; In: carry = set to read, clear to set, X/Y = the new top, to set it
;; Out: X/Y = <MemoryEnd>
;; Keeps: A, carry
;; Entry:
;;   Read = reads <MemoryEnd> into X/Y, and stores it back (RS-232's OPEN and CLOSE use it for its buffers)
;;   SetTop = sets <MemoryEnd> from X/Y (the RAM test and RS-232's OPEN use it)
MemoryTop = $FE25

.endscope

.scope Startup continued
.scope MemoryTop

;; Reads <MemoryEnd> into X/Y, falling into <MemoryTop::SetTop>, which stores it back (RS-232's OPEN and CLOSE use
;; it for its buffers).
;; Out: X/Y = <MemoryEnd>
;; Keeps: A, carry
;; Also: GETTOP (K64R1, K64R2, K64R3)
Read = $FE27

;; Sets <MemoryEnd> from X/Y.
;; In: X/Y = the top of BASIC's RAM, plus one
;; Out: MemoryEnd = X/Y
;; Keeps: A, X, Y, carry
;; Also: SETTOP (K64R1, K64R2, K64R3)
SetTop = $FE2D

.endscope
.endscope

.scope Startup continued

;; MEMBOT's target: reads or sets the bottom of BASIC's RAM, <MemoryStart>.
;; Commodore's listings and *Mapping the Commodore 64* name it MEMBOT (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalMemoryBottom>.
;; In: carry = set to read, clear to set, X/Y = the new bottom, to set it
;; Out: X/Y = <MemoryStart>
;; Keeps: A, carry
MemoryBottom = $FE34

.endscope

.scope Startup continued
.scope MemoryBottom

;; Sets <MemoryStart> from X/Y.
;; Also: SETBOT (K64R1, K64R2, K64R3)
SetBottom = $FE3C

.endscope
.endscope

.scope Interrupts continued

;; The target of the processor's NMI vector: turns IRQs off, so that the jiffy routine and the tape's interrupts
;; wait, and goes on through <NmiVector>, which a program may point at its own code.
;;
;; The NMI comes from CIA 2, for RS-232, and from the RESTORE key. The default handler is <NmiHandler>.
;; Calls: <NmiVector>
;; Also: NMI (K64R1, K64R2, K64R3, M64, M64C)
Nmi = $FE43

;; The default handler of <NmiVector>, which takes CIA 2's NMIs, RS-232's bits, and the RESTORE key's, and returns with
;; A, X and Y restored.
;;
;; CIA 2's interrupts are turned off first, so that its NMI line goes high again, and its interrupt control register
;; read, which clears it. If CIA 2 did not raise the NMI, the RESTORE key did: with a cartridge in it goes to the
;; cartridge's warm start (<CartridgeWarmStart>), and without one, if STOP is down too, restores the system and
;; warm-starts BASIC (<NmiHandler::Break>). RESTORE alone goes on as for CIA 2, finding no bits of its own.
;;
;; RS-232's interrupts, those <Rs232::EnabledInterrupts> has on: timer A puts <Rs232::NextBit> on the send line, turns
;; the interrupts on again and, after taking a timer B or FLAG interrupt that came with it as a subroutine, works out
;; the next bit (<Rs232::SendNextBit>); otherwise timer B samples the received bit (<SampleBit>), or FLAG, a start bit's
;; edge, starts timer B (<StartBitTimer>). Turning CIA 2's interrupts off and then on again from
;; <Rs232::EnabledInterrupts> lets its NMI line fall again for one still pending, since the 6502 takes an NMI on the
;; line's edge.
;; Entry:
;;   Break = the default of <BreakVector>, and RESTORE with STOP: restores the RAM vectors, the I/O and the screen, and
;;     warm-starts BASIC through <BasicWarmStart>; it does not return
;;   Return = restores Y, X and A and returns from the interrupt; the tape's interrupt routines end here too
;; Also: NNMI (K64R1, K64R2, K64R3)
NmiHandler = $FE47

.endscope

.scope Interrupts continued
.scope NmiHandler

;; CIA 2's interrupts off, and its flags read into Y.
;; Also: NNMI10 (K64R1, K64R2, K64R3)
ReadFlags = $FE4C

;; RESTORE: a cartridge's warm start, if there is one.
;; Also: NNMI18 (K64R1, K64R2, K64R3)
RestoreKey = $FE56

;; RESTORE without a cartridge: only with STOP down does the warm start follow. <Clock::Tick::ReadStopRow> reads the
;; STOP key's column without counting a jiffy, and neither it nor STOP changes Y.
;; Also: NNMI19 (K64R1, K64R2, K64R3)
StopKey = $FE5E

;; The default of <BreakVector>, and RESTORE with STOP: restores the RAM vectors, the I/O and the screen, and
;; warm-starts BASIC. The screen is set up by <Editor::Initialize>, so it does not find the television standard
;; again; in -02 and -03, `PalSystem` keeps it.
;; Also: TIMB (K64R1, K64R2, K64R3)
Break = $FE66

;; RS-232's NMIs: the flags of the interrupts <Rs232::EnabledInterrupts> has on go to X; then timer A's, sending.
;; (Named so as not to shadow the Rs232 scope.)
;; Also: NNMI20 (K64R1, K64R2, K64R3)
Rs232Bits = $FE72

;; FLAG with timer A: a start bit.
;; Also: NNMI22 (K64R1, K64R2, K64R3)
StartBit = $FE9A

;; Works out the bit to send at timer A's next interrupt.
;; Also: NNMI25 (K64R1, K64R2, K64R3)
NextBit = $FE9D

;; Timer B without timer A: samples the received bit.
;; Also: NNMI30 (K64R1, K64R2, K64R3)
ReceiveTimer = $FEA3

;; FLAG alone: a start bit's edge.
;; Also: NNMI40 (K64R1, K64R2, K64R3)
StartBitEdge = $FEAE

;; Turns CIA 2's interrupts on again, those <Rs232::EnabledInterrupts> has on, and returns.
;; Also: NMIRTI (K64R1, K64R2, K64R3)
EnableAndReturn = $FEB6

;; Restores Y, X and A, as the NMI handler or the kernal's IRQ entry pushed them, and returns from the interrupt.
;; The tape's interrupt routines end here too.
;; Also: PREND (K64R1, K64R2, K64R3)
Return = $FEBC

.endscope
.endscope

.scope Rs232 continued

;; Half a bit's time, in clock cycles, for each of the baud rates <Control> can ask for, 50 to 2400 (codes 1 to 10),
;; less <START_BIT_LATENCY>, the cycles the NMI takes to start timer B at a start bit's edge, so that it samples each
;; bit at its middle.
;;
;; In 901227-01 the entries are 1 MHz over twice the baud rate, and <Interrupts::StartBitTimer> reads the table at each
;; start bit (a code of 11 to 15 reads the code after it). In -02 and -03 they are the NTSC 64's clock, 1022727 Hz, over
;; twice the baud rate, and RS-232's OPEN copies the entry, or `PalBaudRates`' on a PAL 64, into <HalfBitTime> once,
;; from which `SetBitTime` works out the bit time. Commodore's figures are rounded, so each entry is written as its
;; figure. One is not: -02's and -03's 50-baud entry is 10277 where the clock gives 10227, one digit off,
;; so 50 baud is about 0.5% slow.
;; Also: BAUDO (K64R1, K64R2, K64R3)
BaudRates = $FEC2

.endscope

.scope Interrupts continued

;; Timer B's NMI, in the middle of a received bit: samples the bit, starts the timer again to reach the next bit's
;; middle, one bit time from this one, and takes the bit through <Rs232::ReceiveBit>.
;;
;; The timer counts down from $FFFF after it runs out, so its count says how long ago that was; the new count is
;; <Rs232::BitTime>, the bit time, less that and the <RELOAD_CYCLES> the reload takes (one more with carry clear, as the
;; interrupted code left it). The interrupts are turned on again before the bit is taken.
;; In: carry = as the interrupted code left it
;; Out: Rs232::ReceivedBit = the bit, 0 or 1
;; Also: T2NMI (K64R1, K64R2, K64R3)
SampleBit = $FED6

;; FLAG's NMI, at a start bit's edge: starts timer B to reach the start bit's middle, half a bit's time less
;; <START_BIT_LATENCY>, switches <Rs232::EnabledInterrupts> from FLAG's interrupt to timer B's, and sets the bits to
;; count.
;;
;; The half bit's time is <Rs232::HalfBitTime>, which RS-232's OPEN set; in 901227-01 that is only for a baud rate code
;; of 0, the rate a program gives, and the other codes read <Rs232::BaudRates> here.
;; Out: Rs232::ReceiveBitCount = <Rs232::WordBits>, Rs232::EnabledInterrupts = timer B's interrupt on and FLAG's off
;; Keeps: Y
;; Also: FLNMI (K64R1, K64R2, K64R3)
StartBitTimer = $FF07

.endscope

.scope Rs232 continued

;; Works out the bit time, <BitTime>, in 901227-02 and -03: twice <HalfBitTime>, the half bit's time less
;; <START_BIT_LATENCY>, plus twice <START_BIT_LATENCY>. RS-232's OPEN calls it with the low byte doubled.
;; In: A = <HalfBitTime> shifted left, carry = its bit 7
;; Out: BitTime = the bit time, in clock cycles
;; Also: POPEN (K64R2, K64R3)
SetBitTime = $FF2E

.endscope

.scope Interrupts continued

;; Runs the IRQ handler as if an IRQ had come, for the tape: the caller pushes the address to return to, and the
;; handler's RTI returns there.
;;
;; PHP pushes P with the break flag set, as BRK's would be; clearing it makes <Irq> take this for an IRQ. Falls into
;; <Irq>.
;; Calls: <IrqVector>
;; Also: SIMIRQ (K64R1, K64R2, K64R3)
SimulateIrq = $FF43

;; The target of the processor's IRQ vector, which BRK shares: saves A, X and Y, then goes on through <BreakVector> for
;; a BRK, or through <IrqVector> for an IRQ, telling them apart by the break flag in the P the processor pushed.
;;
;; The kernal's IRQ handlers end by restoring Y, X and A and returning from the interrupt, as <NmiHandler::Return> does.
;; The default IRQ handler is <Jiffy>, about 60 times a second (60 from 901227-02; in -01 about 61.4 on an NTSC 64 and
;; 59.1 on a PAL one); the default for BRK is <NmiHandler::Break>.
;; Calls: <BreakVector>, <IrqVector>
;; Also: PULS (K64R1, K64R2, K64R3)
Irq = $FF48

.endscope

.scope Interrupts continued
.scope Irq

;; An IRQ: through <IrqVector>.
;; Also: PULS1 (K64R1, K64R2, K64R3)
NotBreak = $FF58

.endscope
.endscope

.scope Startup continued

;; CINT's target, and the reset's, in 901227-02 and -03: sets the screen editor up through <Editor::Initialize>, finds
;; whether the VIC-II is a PAL or an NTSC one, and sets the jiffy timer for it.
;;
;; <Editor::Initialize> sets the VIC-II's raster compare to <PAL_ONLY_LINE> and clears its interrupt flags, and then
;; clears the screen. This waits for a raster line whose low byte is 0, and takes the raster interrupt's flag as
;; <PalSystem>: 1 if the raster has reached line 311, on a PAL 64, 0 on an NTSC one. The VIC-II's interrupts are off, so
;; the flag raises no IRQ. Then <InitializeIo::StartJiffyTimer> starts the jiffy timer at the standard's count.
;; *Mapping the Commodore 64* names it CINT (M64, M64C), the name of <KernalInitializeEditor>.
;; Out: PalSystem = 1 for PAL, 0 for NTSC
;; Also: PCINT (K64R2, K64R3)
InitializeEditor = $FF5B

.endscope

.scope Startup continued
.scope InitializeEditor

;; Waits for line 0 or 256.
;; Also: P0010 (K64R2, K64R3)
WaitForLine = $FF5E

.endscope
.endscope

.scope Startup continued

;; Turns CIA 1's timer A interrupt on and starts the timer, free-running, keeping the time of day clock's 50 Hz bit;
;; then pulls the serial bus's CLK, in 901227-02 and -03 (-01 does the same in <InitializeIo::StartJiffyTimer>).
;;
;; Commodore's -02 listing jumps to <Serial::PullClock> here, saying it releases the clock line, which it pulls, as the
;; -01 listing's <InitializeIo::StartJiffyTimer> does; the -03 listing jumps to <Serial::ReleaseClock>, which would
;; release it, marking the change "901227-03". The -03 chip still jumps to <Serial::PullClock>, at $FF7D, so all three
;; pull CLK.
;; Keeps: X, Y
;; Also: PIOKEY (K64R2, K64R3)
StartJiffyInterrupt = $FF6E

.endscope


;; The kernal's release number, at $FF80: 0 in 901227-02 and 3 in -03, so that a program can tell them apart.
;; 901227-01 has $AA, the unused bytes' fill, there.
KernalVersion = $FF80

;; $FF81: sets the screen editor up, clears the screen, finds whether the 64 is a PAL or an NTSC one, and sets the
;; jiffy timer for it.
;; Inherit: <Startup::InitializeEditor> In, Out, Errors, Keeps
;; Also: CINT (M64, M64C, C64PRG)
KernalInitializeEditor = $FF81

;; $FF84: sets the CIAs, the SID and the 6510's port up, and starts the jiffy interrupt.
;; Inherit: <Startup::InitializeIo> In, Out, Errors, Keeps
;; Also: IOINIT (M64, M64C, C64PRG)
KernalInitializeIo = $FF84

;; $FF87: clears the system's pages and finds the top of the RAM, for BASIC.
;; Inherit: <Startup::TestMemory> In, Out, Errors, Keeps
;; Also: RAMTAS (M64, M64C, C64PRG)
KernalTestMemory = $FF87

;; $FF8A: puts every RAM vector back to the kernal's own routine.
;; Inherit: <Startup::RestoreVectors> In, Out, Errors, Keeps
;; Also: RESTOR (M64, M64C, C64PRG)
KernalRestoreVectors = $FF8A

;; $FF8D: reads the RAM vectors into a 32-byte table at X/Y, with carry set, or sets them from one, with carry clear.
;; Inherit: <Startup::RestoreVectors::Copy> In, Out, Errors, Keeps
;; Also: VECTOR (M64, M64C, C64PRG)
KernalCopyVectors = $FF8D

;; $FF90: sets which messages the kernal prints, from A's bits 7 (control) and 6 (errors).
;; Inherit: <Channels::ReadStatus::SetMessages> In, Out, Errors, Keeps
;; Also: SETMSG (M64, M64C, C64PRG)
KernalSetMessages = $FF90

;; $FF93: sends a secondary address to the device told to listen.
;; Inherit: <Serial::SendSecondary> In, Out, Errors, Keeps
;; Also: SECOND (M64, M64C, C64PRG)
KernalSendSecondary = $FF93

;; $FF96: sends a secondary address to the device told to talk, and lets it talk.
;; Inherit: <Serial::SendTalkSecondary> In, Out, Errors, Keeps
;; Also: TKSA (M64, M64C, C64PRG)
KernalSendTalkSecondary = $FF96

;; $FF99: reads the top of BASIC's RAM into X/Y, with carry set, or sets it from X/Y, with carry clear.
;; Inherit: <Startup::MemoryTop> In, Out, Errors, Keeps
;; Also: MEMTOP (M64, M64C, C64PRG)
KernalMemoryTop = $FF99

;; $FF9C: reads the bottom of BASIC's RAM into X/Y, with carry set, or sets it from X/Y, with carry clear.
;; Inherit: <Startup::MemoryBottom> In, Out, Errors, Keeps
;; Also: MEMBOT (M64, M64C, C64PRG)
KernalMemoryBottom = $FF9C

;; $FF9F: scans the keyboard once and buffers the key, for a program that runs with the jiffy interrupt off.
;; Inherit: <Editor::ScanKeyboard> In, Out, Errors, Keeps
;; Also: SCNKEY (M64, M64C, C64PRG)
KernalScanKeyboard = $FF9F

;; $FFA2: sets the IEEE-488 timeout switch, a leftover of the PET that the 64 never reads.
;; Inherit: <Serial::SetTimeout> In, Out, Errors, Keeps
;; Also: SETTMO (M64, M64C, C64PRG)
KernalSetTimeout = $FFA2

;; $FFA5: receives a byte from the device talking on the serial bus.
;; Inherit: <Serial::ReceiveByte> In, Out, Errors, Keeps
;; Also: ACPTR (M64, M64C, C64PRG)
KernalReceiveByte = $FFA5

;; $FFA8: sends a byte to the devices listening on the serial bus.
;; Inherit: <Serial::SendByte> In, Out, Errors, Keeps
;; Also: CIOUT (M64, M64C)
KernalSendByte = $FFA8

;; $FFAB: tells the device talking on the serial bus to stop.
;; Inherit: <Serial::Untalk> In, Out, Errors, Keeps
;; Also: UNTLK (M64, M64C, C64PRG)
KernalUntalk = $FFAB

;; $FFAE: tells the devices listening on the serial bus to stop, after the last byte, sent with EOI.
;; Inherit: <Serial::Unlisten> In, Out, Errors, Keeps
;; Also: UNLSN (M64, M64C, C64PRG)
KernalUnlisten = $FFAE

;; $FFB1: tells device A on the serial bus to listen.
;; Inherit: <Serial::Listen> In, Out, Errors, Keeps
;; Also: LISTEN (M64, M64C, C64PRG)
KernalListen = $FFB1

;; $FFB4: tells device A on the serial bus to talk.
;; Inherit: <Serial::Talk> In, Out, Errors, Keeps
;; Also: TALK (M64, M64C, C64PRG)
KernalTalk = $FFB4

;; $FFB7: returns the status of the last input or output in A.
;; Inherit: <Channels::ReadStatus> In, Out, Errors, Keeps
;; Also: READST (M64, M64C, C64PRG)
KernalReadStatus = $FFB7

;; $FFBA: sets the logical file number, the device and the secondary address for OPEN, LOAD and SAVE.
;; Inherit: <Channels::SetFile> In, Out, Errors, Keeps
;; Also: SETLFS (M64, M64C, C64PRG)
KernalSetFile = $FFBA

;; $FFBD: sets the file name for OPEN, LOAD and SAVE.
;; Inherit: <Channels::SetFileName> In, Out, Errors, Keeps
;; Also: SETNAM (M64, M64C, C64PRG)
KernalSetFileName = $FFBD

;; $FFC0: opens the logical file SETLFS and SETNAM described, through <OpenVector>.
;; Inherit: <Channels::Open> In, Out, Errors
;; Also: OPEN (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalOpen = $FFC0

;; $FFC3: closes logical file A, through <CloseVector>.
;; Inherit: <Channels::Close> In, Out, Errors
;; Also: CLOSE (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalClose = $FFC3

;; $FFC6: makes logical file X the input channel, through <SelectInputVector>.
;; Inherit: <Channels::SelectInput> In, Out, Errors
;; Also: CHKIN (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalSelectInput = $FFC6

;; $FFC9: makes logical file X the output channel, through <SelectOutputVector>.
;; Inherit: <Channels::SelectOutput> In, Out, Errors
;; Also: CKOUT (K64R1, K64R2, K64R3), CHKOUT (M64, M64C, C64PRG)
KernalSelectOutput = $FFC9

;; $FFCC: puts input back to the keyboard and output to the screen, through <ResetChannelsVector>.
;; Inherit: <Channels::ResetChannels> In, Out, Errors
;; Also: CLRCH (K64R1, K64R2, K64R3), CLRCHN (M64, M64C, C64PRG)
KernalResetChannels = $FFCC

;; $FFCF: reads a character from the input channel, through <CharacterInVector>.
;; Inherit: <Channels::CharacterIn> In, Out, Errors
;; Also: BASIN (K64R1, K64R2, K64R3), CHRIN (M64, M64C, C64PRG)
KernalCharacterIn = $FFCF

;; $FFD2: writes the character in A to the output channel, through <CharacterOutVector>.
;; Inherit: <Channels::CharacterOut> In, Out, Errors
;; Also: BSOUT (K64R1, K64R2, K64R3), CHROUT (M64, M64C, C64PRG)
KernalCharacterOut = $FFD2

;; $FFD5: loads, or verifies, a file into memory: <Channels::LoadToAddress> keeps the address in X/Y, then goes through
;; <LoadVector>.
;; Inherit: <Channels::LoadToAddress> In, Out, Errors
;; Also: LOAD (M64, M64C, C64PRG)
KernalLoad = $FFD5

;; $FFD8: saves memory to a file: <Channels::SaveRange> keeps the range, from the address in the zero-page pair A points
;; at to X/Y, then goes through <SaveVector>.
;; Inherit: <Channels::SaveRange> In, Out, Errors
;; Also: SAVE (M64, M64C, C64PRG)
KernalSave = $FFD8

;; $FFDB: sets the jiffy clock.
;; Inherit: <Clock::Set> In, Out, Errors, Keeps
;; Also: SETTIM (M64, M64C, C64PRG)
KernalSetClock = $FFDB

;; $FFDE: reads the jiffy clock.
;; Inherit: <Clock::Read> In, Out, Errors, Keeps
;; Also: RDTIM (M64, M64C, C64PRG)
KernalReadClock = $FFDE

;; $FFE1: tells whether the STOP key is down, through <TestStopKeyVector>.
;; Inherit: <Channels::TestStopKey> In, Out, Errors
;; Also: STOP (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalTestStopKey = $FFE1

;; $FFE4: gets a character from the input channel without waiting for one, through <GetInputVector>.
;; Inherit: <Channels::GetInput> In, Out, Errors
;; Also: GETIN (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalGetInput = $FFE4

;; $FFE7: forgets every open file and resets the channels, through <CloseAllFilesVector>.
;; Inherit: <Channels::CloseAll> In, Out, Errors
;; Also: CLALL (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalCloseAll = $FFE7

;; $FFEA: counts a jiffy on the clock and reads the STOP key's column, for a program that takes the IRQ over.
;; Inherit: <Clock::Tick> In, Out, Errors, Keeps
;; Also: UDTIM (M64, M64C, C64PRG)
KernalTickClock = $FFEA

;; $FFED: returns the screen's size, its columns in X and its rows in Y.
;; Inherit: <Editor::ScreenSize> In, Out, Errors, Keeps
;; Also: JSCROG (K64R1, K64R2, K64R3), SCREEN (M64, M64C, C64PRG)
KernalScreenSize = $FFED

;; $FFF0: reads the cursor's row and column into X and Y, with carry set, or moves the cursor there, with carry
;; clear.
;; Inherit: <Editor::Plot> In, Out, Errors, Keeps
;; Also: JPLOT (K64R1, K64R2, K64R3), PLOT (M64, M64C, C64PRG)
KernalPlot = $FFF0

;; $FFF3: returns the I/O's address, CIA 1's at $DC00, in X/Y.
;; Inherit: <Editor::IoBase> In, Out, Errors, Keeps
;; Also: JIOBAS (K64R1, K64R2, K64R3), IOBASE (M64, M64C, C64PRG)
KernalIoBase = $FFF3

