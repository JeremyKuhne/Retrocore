; rom: $E47C-$FFFF sha256=e1b0b1fcd694adcc9dca4682a064ef714ef519c78628594f8bfb3e6dabf08b90
; data: $E47C-$E49F
; data: $E4DA-$E4FF
; data: $E65B-$E671
; data: $E800-$E814
; data: $E81D-$E822
; data: $E921-$E974
; data: $EBED-$EBFF
; data: $EC08-$EC0B
; data: $EC16-$EC37
; data: $EC46-$ED20
; data: $ED69-$EE13
; data: $EE16-$EE16
; data: $EEB6-$EEB6
; data: $EF03-$EF03
; data: $F018-$F018
; data: $F09C-$F09C
; data: $F0A1-$F0A1
; data: $F0A4-$F0A4
; data: $F0A7-$F0A7
; data: $F174-$F1E1
; data: $F5B2-$F5B2
; data: $F640-$F640
; data: $F725-$F725
; data: $F780-$F780
; data: $F783-$F783
; data: $F786-$F786
; data: $F789-$F789
; data: $F78C-$F78C
; data: $F78F-$F78F
; data: $F792-$F792
; data: $F795-$F795
; data: $FA2D-$FA2D
; data: $FD4D-$FD51
; data: $FD6D-$FD8C
; data: $FDF1-$FDF8
; data: $FEA3-$FEA3
; data: $FF5C-$FF71
; data: $FF85-$FF89
; data: $FFF6-$FFFF
;; The names of the VIC-20's kernal, PAL, $E47C-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; <IoStatus>: the serial bus's listener did not take a byte in time (the bus's write timeout sets this bit and the
;; next).
STATUS_WRITE_TIMEOUT = 1

;; A header's type: a program that loads where BASIC's program starts, wherever it was saved from.
;; Also: BLF (KV20)
TAPE_PROGRAM = 1

;; <IoStatus>: the serial bus's talker sent nothing in time, a read timeout.
STATUS_READ_TIMEOUT = 2

;; A data file's block: the first byte of each block of data after a data file's header.
;; Also: BDF (KV20)
TAPE_DATA = 2

;; A header's type: a program that loads at the address it was saved from.
;; Also: PLF (KV20)
TAPE_PROGRAM_FIXED = 3

;; <IoStatus>: a tape block that ended early.
;; Also: SBERR (KV20)
STATUS_SHORT_BLOCK = 4

;; A header's type: a data file's header, which its data blocks follow.
;; Also: BDFH (KV20)
TAPE_DATA_HEADER = 4

;; A header's type: the end of the tape, which a search stops at.
;; Also: EOT (KV20)
TAPE_END_OF_TAPE = 5

;; <IoStatus>: a tape block longer than it should be.
;; Also: LBERR (KV20)
STATUS_LONG_BLOCK = 8

;; Error 9, `ILLEGAL DEVICE NUMBER`: the device cannot do what was asked, such as LOAD from the screen.
KERNAL_ERROR_ILLEGAL_DEVICE = 9

;; RETURN, the character that ends a line, in PETSCII and the screen editor's input.
CARRIAGE_RETURN = 13

;; <IoStatus>: bytes that both copies of a tape block had wrong, or that VERIFY found different.
;; Also: SPERR (KV20)
STATUS_SECOND_PASS_ERROR = 16

;; <IoStatus>: a tape block whose checksum does not match its bytes.
;; Also: CKERR (KV20)
STATUS_CHECKSUM_ERROR = 32

;; The 6502's BIT absolute opcode: as a data byte it makes the next two bytes its operand, so it skips the
;; instruction they hold, as the error entries and the serial bus's TALK and UNTALK use it.
OPCODE_BIT = 44

;; <IoStatus>: the end of the file, the serial bus's EOI or a tape data file's last byte.
STATUS_END_OF_FILE = 64

;; About the clock cycles the NMI takes from a start bit's edge to starting VIA 1's timer 2: <Rs232::BaudRates>' half
;; bit times are this much shorter, so that the bits are sampled near their middles.
;; Also: CBIT (KV20)
START_BIT_LATENCY = 100

;; <IoStatus>: no device answered on the serial bus.
STATUS_DEVICE_NOT_PRESENT = 128

;; VIA 2's timer 1 count for 60 interrupts a second: 18470 ($4826) in the `PAL` kernal, 901486-07, whose processor
;; runs faster than NTSC's (1.108 MHz against 1.023 MHz, where the count is 17033), so the jiffy is a sixtieth of a
;; second on both.
;; Also: SIXTY (KV20)
JIFFY_TIMER_COUNT = 18470

;; The channels and files behind BASIC's OPEN, CLOSE, GET#, INPUT#, PRINT#, CMD, LOAD, SAVE and VERIFY: the RAM
;; vectors' default routines, which send each call to the device the file is on (0 the keyboard, 1 the tape, 2 RS-232,
;; 3 the screen, 4-31 the serial bus), the table of open files, the kernal's messages and its errors.
.scope Channels

;; A tape SAVE's secondary address, bit 0: the program is saved as a fixed one (<TAPE_PROGRAM_FIXED>), which loads
;; where it was saved from.
SECONDARY_TAPE_FIXED = 1

;; A tape file's secondary address, bit 1: an end-of-tape header (<TAPE_END_OF_TAPE>) is written after it.
SECONDARY_TAPE_END = 2

;; The most files open at once: the size of <FileNumbers>, <FileDevices> and <FileSecondaryAddresses>.
OPEN_FILES_LIMIT = 10

;; Added to every secondary address OPEN stores: for the serial bus, the command that names a channel for its data,
;; the channel being the low nibble, as <Serial::SendSecondary> and <Serial::SendTalkSecondary> send it. A secondary
;; address of $FF, none, stays $FF.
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

;; The jiffy clock, <JiffyClock>: three bytes that the IRQ counts up 60 times a second, a jiffy each time, which BASIC
;; reads as TI and TI$.
.scope Clock

;; A day's jiffies, 24 hours of 60 a second: 5,184,000.
JIFFIES_PER_DAY = 5184000

;; The count <Tick> sets the clock back to 0 at: one past <JIFFIES_PER_DAY>, so for one jiffy the clock reads a whole
;; day before it starts again.
CLOCK_WRAP = 5184001

.endscope

;; The screen editor and the keyboard: printing to the screen and its control characters, logical lines of up to four
;; rows, reading a line back from the screen for input, and the keyboard scan.
.scope Editor

;; Jiffies to the cursor's next blink after a character is put on the screen.
BLINK_AFTER_PRINT = 2

;; The matrix code <KeyDown> and <LastKey> hold when no key is down, which each key table maps to $FF.
NO_KEY = 64

;; A screen code's bit 6: the character set's second quarter, the shifted characters ($40-$7F).
SCREEN_SHIFTED = 64

;; A key table's entry for a key with no character, which is not put in the buffer.
NO_CHARACTER = 255

;; Pi, as programs print it and as CHRIN returns it.
PI_CHARACTER = 255

.endscope

;; RS-232 on the user port, done in software: the NMI times each bit with VIA 1's timers, and OPEN gives the input and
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

;; Bit 4: CTS, Clear To Send, was missing when a byte was to be sent.
STATUS_NO_CTS = 16

;; <NextBit> for a 1: bit 5, the bit of <Via1PeripheralControl> that turns CB2, the send line, from low to high.
SEND_LINE_HIGH = 32

;; Timer 1's interrupt: an NMI each bit time while a byte is being sent.
SEND_INTERRUPT = 64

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

;; <Via2PeripheralControl>'s bit 1, CA2's level while CA2 is a manual output: set, the inverter pulls CLK low.
CLOCK_OUT = 2

;; The UNLISTEN command: every listener stops listening.
COMMAND_UNLISTEN = 63

.endscope

;; Start-up: the reset, the RAM test that places the screen and BASIC, the RAM vectors' defaults, the VIAs' set-up,
;; and the calls that read and set the memory's top and bottom.
.scope Startup

;; The RAM test's first pattern, alternate bits set; rotating it right with carry set gives the second, $AA.
TEST_PATTERN = 85

;; VIA 2's peripheral control at start-up: CA1 (the cassette's read line) on a falling edge, CA2 held high (the
;; serial bus's CLK pulled), CB1 (the bus's SRQ) on a rising edge, CB2 held low (the bus's DATA released).
VIA2_PERIPHERAL_SETUP = 222

;; VIA 1's peripheral control at start-up: CA1 (the RESTORE key) on a falling edge, CA2 held high (the cassette's
;; motor off), CB1 (RS-232's received data) on a rising edge, CB2 held high (RS-232's sent data idle).
VIA1_PERIPHERAL_SETUP = 254

.endscope

;; The Datasette's routines: the headers, the buffer, the motor, and the interrupt routines that read and write the
;; tape's pulses. Most of its variables share bytes with the serial bus's and RS-232's, since only one device runs at a
;; time.
.scope Tape

;; <WriteLeader>, the leader's and trailer's handler.
LEADER_HANDLER = 8

;; <WriteData>, the data's handler.
DATA_HANDLER = 10

;; VIA 1's peripheral control bits that make CA2 an output held low, which runs the cassette motor.
MOTOR_OUTPUT = 12

;; <ReadInterrupt>, the read's handler.
READ_HANDLER = 14

;; The short pulses (more than long ones) since the last byte that make block sync: a leader.
SYNC_SHORTS = 16

;; How far below its limit a short or a long pulse's ideal length is: <TimingAdjust> adds up each pulse's distance
;; from its ideal.
IDEAL_MARGIN = 19

;; <FirstPassErrors> must be at most this for another bad byte's address to be logged: 31 addresses of two bytes,
;; <BadBytes> to $013D.
BAD_BYTES_LIMIT = 61

;; VIA 1's PA6, the cassette's sense line: low while one of the Datasette's keys is down.
CASSETTE_SENSE = 64

;; <ReadMode>'s bit 6: storing (or verifying) the block's data.
READ_LOADING = 64

;; The short pulses after each copy of a block, its trailer; the second copy's countdown follows straight on.
TRAILER_LENGTH = 80

;; Half a short pulse: timer 2's count, to which the interrupt's own time adds.
SHORT_HALF = 96

;; The bit set in the first copy's countdown bytes and clear in the second's, so that a reader can tell them apart.
FIRST_COPY = 128

;; <ReadMode>'s bit 7: passing over bytes until the next leader.
READ_IGNORE = 128

.endscope


;; The status of the last input or output: BASIC's ST. The serial bus, the tape and LOAD set its bits (the STATUS_*
;; constants) through <Channels::ReadStatus::SetStatus>, and READST returns it.
;; Also: STATUS (KV20, MTV)
IoStatus = $90

;; The keyboard's rows in STOP's column, as the jiffy clock last read them.
;;
;; <Clock::Tick> reads them each jiffy, with the keyboard scan having left column 3 driven; it is $FE while STOP is
;; down, which <Channels::TestStopKey> tests.
;; Also: STKEY (KV20, MTV)
StopKeyRow = $91

.scope Tape continued

;; Reading: how far the last dipole's time was from what it should be, which moves <Tape::TimeCorrection>.
;; Also: SVXT (KV20, MTV)
TimingAdjust = $92

.endscope


;; 0 for LOAD, 1 for VERIFY: the tape's and the serial bus's load routines compare the bytes with memory instead of
;; storing them.
;; Also: VERCK (KV20, MTV)
VerifyFlag = $93

.scope Serial continued

;; Bit 7 set while a character waits in <Serial::BufferedCharacter>: each is sent when the next comes, so that the
;; last can go with EOI.
;; Also: C3P0 (KV20, MTV)
CharacterWaiting = $94

;; The character, or the command, waiting to be sent on the bus.
;; Also: BSOUR (KV20, MTV)
BufferedCharacter = $95

.endscope

.scope Tape continued

;; Reading: the count of zeros, 16 or more, once a block's leader has been found; the byte marker that starts the
;; data clears it.
;; Also: SYNO (KV20)
BlockSync = $96

.endscope


;; A byte the kernal keeps a register in while it calls another routine.
;;
;; CHRIN, GETIN and CHROUT keep X or Y here across the tape's and RS-232's routines. <Startup::TestMemory> uses it
;; as a flag: 0 while it looks for the first RAM, then that RAM's page.
;; Also: XSAV (KV20, MTV)
SavedX = $97

;; How many files are open: the entries in <FileNumbers>, <FileDevices> and <FileSecondaryAddresses>, at most ten.
;; Also: LDTND (KV20, MTV)
OpenFileCount = $98

;; The device CHRIN and GETIN read from: 0 the keyboard, 1 the tape, 2 RS-232, 3 the screen, 4-31 the serial bus.
;;
;; CHKIN sets it, and CLRCHN puts it back to 0.
;; Also: DFLTN (KV20, MTV)
InputDevice = $99

;; The device CHROUT writes to, numbered as <InputDevice>'s: CHKOUT sets it, and CLRCHN puts it back to 3, the
;; screen.
;; Also: DFLTO (KV20, MTV)
OutputDevice = $9A

.scope Tape continued

;; The parity of the byte being read or written, bit 0, from each bit as it goes.
;; Also: PRTY (KV20, MTV)
Parity = $9B

;; Reading: set by a byte marker, so that the next pulse finishes the byte and starts the next.
;; Also: DPSW (KV20, MTV)
ByteMarkerSeen = $9C

.endscope


;; Which messages the kernal prints: bit 7 its control messages (SEARCHING, LOADING), bit 6 its I/O error messages.
;;
;; SETMSG sets it. BASIC turns bit 7 on in direct mode and off while a program runs.
;; Also: MSGFLG (KV20, MTV)
MessageMode = $9D

.scope Tape continued

;; Reading: the index in <Tape::BadBytes> of its next entry: two bytes for each byte the first copy of a block had
;; wrong, at most 31 (to $013D).
;; Also: PTR1 (KV20, MTV)
FirstPassErrors = $9E

.endscope


;; A temporary of the channel routines and the tape's file routines: a character on its way to the tape buffer, or a
;; register kept across a call.
;; Also: T1 (KV20)
Temporary1 = $9E

.scope Tape continued

;; Reading: how far the second copy of a block has come through <Tape::BadBytes>, correcting the logged bytes.
;; Also: PTR2 (KV20, MTV)
SecondPassErrors = $9F

;; A temporary of the tape's file routines: the index in the tape buffer while a file name is copied into a header
;; or compared with one. The listing's TMPC, a third name for the byte, is not used.
;; Also: T2 (KV20)
Temporary2 = $9F

.endscope


;; The time of day in jiffies, sixtieths of a second, in three bytes from the highest: BASIC's TI.
;;
;; <Clock::Tick> counts it each jiffy, and puts it back to 0 after 24 hours.
;; Also: TIME (KV20, MTV, V20PRG)
JiffyClock = $A0

.scope Serial continued

;; Bit 7 set to send the next byte with EOI, as the last of the file.
;; Also: R2D2 (KV20)
EndOfFile = $A3

.endscope

.scope Tape continued

;; Reading and writing: the bits left of the byte, then the parity bit (negative once the byte's bits are done).
;; Also: PCNTR (KV20, MTV)
BitCount = $A3

.endscope

.scope Serial continued

;; The byte coming in on the bus, a bit at a time.
;; Also: BSOUR1 (KV20)
ReceivedByte = $A4

.endscope

.scope Tape continued

;; Reading and writing: which half of the bit's dipole is being timed, 0 or 1.
;; Also: FIRT (KV20, MTV)
Dipole = $A4

.endscope

.scope Serial continued

;; The bits left to send or receive, and the count of timeouts while waiting for a byte.
;; Also: COUNT (KV20, MTV)
BitCount = $A5

.endscope

.scope Tape continued

;; Writing: the countdown bytes still to write before a block's data, from 9.
;; Also: CNTDN (KV20, MTV)
SyncCountdown = $A5

;; The index of the next byte in the tape buffer, for the character reads and writes of a data file.
;; Also: BUFPT (KV20)
BufferIndex = $A6

.endscope

.scope Rs232 continued

;; Receiving: the last bit sampled from the line.
;; Also: INBIT (KV20, MTV)
ReceivedBit = $A7

.endscope

.scope Tape continued

;; Reading: the block's copies still to read, which steers the byte handler.
;; The listing's name for the byte, SHCNL, is <Tape::ShortCountLow>'s.
CopiesLeft = $A7

;; Writing: the short pulses still to write in a leader or trailer, low byte. Reading, the same byte is
;; <Tape::CopiesLeft>.
;; Also: SHCNL (KV20)
ShortCountLow = $A7

.endscope

.scope Rs232 continued

;; Receiving: the bits still to come in the word.
;; Also: BITCI (KV20, MTV)
ReceiveBitCount = $A8

.endscope

.scope Tape continued

;; Writing: set once the byte marker's long half is written.
;; The listing's name for the byte, RER, is <Tape::ReadError>'s.
MarkerLongWritten = $A8

;; Reading: set when a pulse goes wrong in the byte being read. Writing, the same byte is
;; <Tape::MarkerLongWritten>.
;; Also: RER (KV20)
ReadError = $A8

.endscope

.scope Rs232 continued

;; Receiving: set while waiting for a start bit.
;; Also: RINONE (KV20, MTV)
WaitingForStart = $A9

.endscope

.scope Tape continued

;; Writing: set once the byte marker's second half is written.
;; The listing's name for the byte, REZ, is <Tape::ZeroesCount>'s.
MarkerOneWritten = $A9

;; Reading: the zeros counted less the ones, for finding a leader. Writing, the same byte is
;; <Tape::MarkerOneWritten>.
;; Also: REZ (KV20)
ZeroesCount = $A9

.endscope

.scope Rs232 continued

;; Receiving: the byte the bits are shifted into.
;; Also: RIDATA (KV20, MTV)
ReceivedByte = $AA

.endscope

.scope Tape continued

;; Reading: what the byte handler does with each byte: $80 ignores bytes to the next leader, $40 loads them, 1-15
;; counts the countdown down, and 0 waits for the countdown.
;; Also: RDFLG (KV20)
ReadMode = $AA

.endscope

.scope Rs232 continued

;; Receiving: the parity of the bits received so far.
;; Also: RIPRTY (KV20, MTV)
ReceivedParity = $AB

.endscope

.scope Tape continued

;; Reading: the exclusive or of a block's bytes, checked against the checksum at the block's end. Writing keeps its
;; checksum in <Tape::WriteChecksum>.
;; The listing's name for the byte, SHCNH, is <Tape::ShortCountHigh>'s.
LoadChecksum = $AB

;; Writing: the leader's short pulses still to write, high byte. Reading, the same byte is <Tape::LoadChecksum>.
;; Also: SHCNH (KV20)
ShortCountHigh = $AB

.endscope


;; The address being loaded or saved, which steps through the memory; the screen editor uses the pair as a pointer
;; when it moves rows.
;; Also: SAL (KV20, MTV)
StartAddress = $AC

;; <StartAddress>'s high byte.
;; Also: SAH (KV20)
StartAddressHigh = $AD

;; The end of the memory being loaded or saved; the screen editor uses the pair as a second pointer, into the colour
;; RAM.
;; Also: EAL (KV20, MTV)
EndAddress = $AE

;; <EndAddress>'s high byte.
;; Also: EAH (KV20)
EndAddressHigh = $AF

.scope Tape continued

;; Reading: the correction to the pulses' expected lengths, which follows the tape's speed.
;; Also: CMP0 (KV20)
TimeCorrection = $B0

;; Reading: the pulse's length, in units of 4 cycles, while <ReadInterrupt> classifies it (<Temporary>).
PulseLength = $B1

;; Reading and writing: a temporary of the pulse timing.
;; Also: TEMP (KV20)
Temporary = $B1

.endscope


;; A pointer to the tape buffer, <TapeBufferArea>, which <Startup::TestMemory> sets: the tape routines reach the
;; buffer through it.
;; Also: TAPE1 (KV20, MTV)
TapeBuffer = $B2

.scope Rs232 continued

;; Sending: the bits still to go out.
;; Also: BITTS (KV20)
SendBitCount = $B4

.endscope

.scope Tape continued

;; Reading: set once the block's byte sync has been found, so that bytes are assembled.
;; Also: SNSW1 (KV20)
SyncFound = $B4

.endscope

.scope Rs232 continued

;; Sending: the next bit to put on the line.
;; Also: NXTBIT (KV20, MTV)
NextBit = $B5

.endscope

.scope Tape continued

;; Reading: <Tape::BlockSync> as the last byte marker found it, for the byte handler.
;; Also: DIFF (KV20)
BlockSyncSaved = $B5

.endscope

.scope Rs232 continued

;; Sending: the byte being shifted out.
;; Also: RODATA (KV20, MTV)
SendByte = $B6

.endscope

.scope Tape continued

;; Reading: the byte's error flag and zero count together; non-zero means the byte was read wrong.
;; Also: PRP (KV20)
ByteErrors = $B6

.endscope


;; The current file name's length, which SETNAM sets; 0 for no name.
;; Also: FNLEN (KV20, MTV)
FileNameLength = $B7

;; The current logical file number, which SETLFS sets.
;; Also: LA (KV20, MTV)
LogicalFile = $B8

;; The current secondary address, which SETLFS sets: $FF for none.
;; Also: SA (KV20)
SecondaryAddress = $B9

;; The current device number, which SETLFS sets, numbered as <InputDevice>'s.
;; Also: FA (KV20, MTV)
Device = $BA

;; A pointer to the current file name, which SETNAM sets.
;; Also: FNADR (KV20, MTV)
FileName = $BB

.scope Rs232 continued

;; Sending: the parity of the bits sent so far.
;; Also: ROPRTY (KV20, MTV)
SendParity = $BD

.endscope

.scope Tape continued

;; Reading: the byte just finished, for the byte handler. Writing: the byte being written.
;; Also: OCHAR (KV20)
OutputCharacter = $BD

;; Reading and writing: the copies of the block still to come, 2, 1, then 0.
;; Also: FSBLK (KV20, MTV)
BlockCount = $BE

;; Reading: the byte being put together from the bits, shifted in from the top.
;; Also: MYCH (KV20, MTV)
ByteBuffer = $BF

.endscope


;; 0 while the jiffy interrupt may run the cassette's motor by the PLAY key; non-zero while a tape routine runs it.
;; Also: CAS1 (KV20, MTV)
CassetteMotorMode = $C0

.scope Startup continued

;; The RAM test's pointer, the byte being tested. <Tape::LoadAddress> is the same byte.
;; Also: TMP0 (KV20)
Pointer = $C1

.endscope

.scope Tape continued

;; The address a save starts from, which <Channels::SaveRange> sets for every device, or a tape program loads at,
;; low byte.
;; Also: STAL (KV20, MTV)
LoadAddress = $C1

;; <Tape::LoadAddress>'s high byte.
;; Also: STAH (KV20)
LoadAddressHigh = $C2

.endscope


;; The address LOAD was given in X and Y; a tape program saved to load at a fixed address replaces it with that
;; address from its header.
;; Also: MEMUSS (KV20, MTV)
LoadAddress = $C3

.scope Startup continued

;; <Startup::RestoreVectors::Copy>'s pointer to the caller's 32 bytes of vectors. <::LoadAddress> (MEMUSS) is the
;; same byte.
;; Also: TMP2 (KV20)
Temporary = $C3

.endscope

.scope Editor continued

;; The keyboard matrix's code of the key down at the last scan, 64 for none: a key the same as it repeats.
;; Also: LSTX (KV20, MTV)
LastKey = $C5

.endscope


;; How many characters are waiting in <KeyboardBuffer>, 0 to <KeyboardBufferSize>.
;; Also: NDX (KV20, MTV)
KeyboardBufferCount = $C6

.scope Editor continued

;; Non-zero while characters print reversed, after RVS ON.
;; Also: RVS (KV20, MTV)
Reverse = $C7

;; The column of the last character of the line being read back from the screen.
;; Also: INDX (KV20, MTV)
LineEnd = $C8

;; The row the cursor was on when keyboard input started, so that the line read back starts there; the scroll moves
;; it up with the screen.
;; Also: LSXP (KV20)
InputRow = $C9

;; The column the cursor was at when keyboard input started.
;; Also: LSTP (KV20)
InputColumn = $CA

;; The matrix code of the key this scan found, 64 for none.
;; Also: SFDX (KV20, MTV)
KeyDown = $CB

;; 0 while the cursor blinks: input sets it from <KeyboardBufferCount>, so it blinks while no key waits.
;; Also: BLNSW (KV20)
BlinkOff = $CC

;; Jiffies until the cursor next blinks, counted down from 20.
;; Also: BLNCT (KV20)
BlinkCountdown = $CD

;; The character the cursor covers, put back when it stops blinking.
;; Also: GDBLN (KV20)
CharacterUnderCursor = $CE

;; 1 while the cursor's reversed phase shows.
;; Also: BLNON (KV20)
CursorShown = $CF

;; Non-zero while CHRIN reads a line back from the screen; 0 while it waits for keys.
;; Also: CRSW (KV20, MTV)
InputFromScreen = $D0

;; A pointer to the start of the cursor's logical line in screen memory.
;; Also: PNT (KV20, MTV)
Line = $D1

;; The cursor's column in its logical line, 0 to 87.
;; Also: PNTR (KV20, MTV)
Column = $D3

;; Non-zero inside quotes, where the cursor and colour keys print as reversed characters instead of acting.
;; Also: QTSW (KV20, MTV)
QuoteMode = $D4

;; The logical line's last column: 21, 43, 65 or 87.
;; Also: LNMX (KV20, MTV)
LineLength = $D5

;; The cursor's row, 0 to 22.
;; Also: TBLX (KV20, MTV)
Row = $D6

;; The character being printed; the tape routines use the byte for theirs too (a dipole's first half, or the
;; checksum being written).
;; Also: DATA (KV20, MTV)
Character = $D7

.endscope

.scope Tape continued

;; Reading: the bit's first pulse, 0 for a short and 1 for a long, to compare with the second; the screen editor's
;; <Editor::Character>.
FirstPulse = $D7

;; Writing: the exclusive or of the block's bytes so far, written after them as the checksum; the screen editor's
;; <Editor::Character>.
WriteChecksum = $D7

.endscope

.scope Editor continued

;; How many inserted spaces are still open: until they are filled, the cursor and colour keys print as characters.
;; Also: INSRT (KV20, MTV)
Inserts = $D8

;; The rows' links, one for each row and one more, then $FF at $F1 to end them.
;;
;; A link's bit 7 is set on a row that starts a logical line, clear on one that continues the row above; its low
;; bits, with <ScreenPage>'s, are the high byte of the row's address.
;; Also: LDTB1 (KV20, MTV)
LineLinks = $D9

;; A row the scroll and the line insert keep while they move rows and their links.
;; Also: LINTMP (KV20)
LinkSave = $F2

;; A pointer to the cursor's logical line in the colour RAM.
;; Also: USER (KV20, MTV)
ColourLine = $F3

;; A pointer to the keyboard table for the shift keys down: unshifted, SHIFT, the Commodore key or CTRL.
;; Also: KEYTAB (KV20, MTV)
KeyTable = $F5

.endscope

.scope Rs232 continued

;; A pointer to the 256-byte input buffer, which OPEN takes from the top of memory; a high byte of 0 means none.
;; Also: RIBUF (KV20, MTV)
InputBuffer = $F7

;; A pointer to the 256-byte output buffer, taken the same way.
;; Also: ROBUF (KV20, MTV)
OutputBuffer = $F9

.endscope

.scope Tape continued

;; Reading: the log of the bytes the first copy of a block had wrong, two bytes each, at the bottom of the stack page.
;; Also: BAD (KV20, MTV)
BadBytes = $0100

.endscope

.scope Interrupts

;; The P that the IRQ or BRK pushed, seen as `StackedFlags,x` after <Irq> has pushed A, X and Y and taken S into X.
StackedFlags = $0104

.endscope


;; The 89-byte buffer BASIC reads a typed line into. The kernal only uses its page, in <Tape::BufferAddress>, as the
;; lowest a tape buffer may be.
;; Also: BUF (KV20, MTV)
InputBuffer = $0200

;; Each open file's logical file number, ten entries.
;; Also: LAT (KV20, MTV), LOT (MTV)
FileNumbers = $0259

;; Each open file's device number, beside its entry in <FileNumbers>.
;; Also: FAT (KV20, MTV)
FileDevices = $0263

;; Each open file's secondary address, beside its entry in <FileNumbers>.
;; Also: SAT (KV20, MTV)
FileSecondaryAddresses = $026D

;; The ten-character keyboard buffer: the keyboard scan adds to its end, and GETIN and CHRIN take from its start.
;; Also: KEYD (KV20, MTV)
KeyboardBuffer = $0277

;; The bottom of the RAM for BASIC, which <Startup::TestMemory> finds: $1000 unexpanded, $0400 with 3K of RAM at
;; $0400, $1200 with RAM in block 1. MEMBOT reads and sets it.
;; Also: MEMSTR (KV20, MTV)
MemoryStart = $0281

;; The top of the RAM for BASIC, plus one: $1E00 unexpanded, below the screen, or the end of the RAM in blocks 1-3.
;;
;; <Startup::TestMemory> sets it, MEMTOP reads and sets it, and OPEN and CLOSE move it down and back up for RS-232's
;; buffers.
;; Also: MEMSIZ (KV20, MTV), MEMHIGH (MTV)
MemoryEnd = $0283

.scope Serial continued

;; The PET's IEEE-488 timeout switch, which SETTMO sets; the VIC-20's serial routines never read it.
;; Also: TIMOUT (KV20, MTV)
TimeoutFlag = $0285

.endscope


;; The colour the screen editor gives each character it prints, 0 to 7: blue, 6, from start-up. The colour keys set
;; it.
;; Also: COLOR (KV20, MTV)
TextColour = $0286

.scope Editor continued

;; The colour of the character the cursor covers, put back with it.
;; Also: GDCOL (KV20, MTV)
ColourUnderCursor = $0287

.endscope


;; The page the screen starts at, which <Startup::TestMemory> chooses: $1E unexpanded, $10 with RAM in block 1.
;; Also: HIBASE (KV20, MTV)
ScreenPage = $0288

;; The most characters <KeyboardBuffer> may hold, 10 from start-up.
;; Also: XMAX (KV20, MTV)
KeyboardBufferSize = $0289

;; Which keys repeat while held: bit 7 set, every key; bit 6 set, none; both clear, as at start-up, only space,
;; INST/DEL and the cursor keys.
;; Also: RPTFLG (KV20, MTV)
KeyRepeat = $028A

.scope Editor continued

;; Jiffies between the repeats of a held key, counted down from 4.
;; Also: KOUNT (KV20)
RepeatInterval = $028B

;; Jiffies before a held key starts to repeat: 16 from each new key.
;; Also: DELAY (KV20)
RepeatDelay = $028C

.endscope


;; The shift keys down at the last scan: bit 0 SHIFT, bit 1 the Commodore key, bit 2 CTRL.
;; Also: SHFLAG (KV20, MTV)
ShiftKeys = $028D

.scope Editor continued

;; The shift keys at the last scan, so that holding SHIFT with the Commodore key switches the character set once.
;; Also: LSTSHF (KV20, MTV)
LastShiftKeys = $028E

.endscope


;; The vector of the routine that picks the keyboard table for the shift keys down, <Editor::SelectKeyTable> from
;; start-up; a program can put its own here.
;; Also: KEYLOG (KV20, MTV)
KeyTableSetup = $028F

;; Whether SHIFT with the Commodore key may switch the character set: 0 lets it, $80 locks it. Printing CHR$(8)
;; locks it and CHR$(9) unlocks it.
;; Also: MODE (KV20)
CaseSwitchLock = $0291

.scope Editor continued

;; Non-zero, as once input has a key to echo (it is 0 while input waits for one), lets a line that grows past its
;; row push the rows below it down; 0, as for output from a program, makes it take the row below instead. Despite its
;; name, non-zero is the one that scrolls.
;; Also: AUTODN (KV20, MTV)
ScrollDownOff = $0292

.endscope

.scope Rs232 continued

;; Like a 6551's control register, the first byte of OPEN's file name: bits 0-3 the baud rate, bits 5-6 the word
;; length (8 to 5 bits), bit 7 two stop bits.
;; Also: M51CTR (KV20, MTV)
Control = $0293

;; Like a 6551's command register, the second byte of OPEN's file name: bit 0 the full handshake, bit 4 half duplex,
;; bits 5-7 the parity.
;; Also: M51CDR (KV20, MTV)
Command = $0294

;; RS-232's status: bit 0 a parity error, bit 1 a framing error, bit 2 the input buffer full, bit 4 CTS missing, bit
;; 6 DSR missing, bit 7 a break. READST clears it.
;; Also: RSSTAT (KV20, MTV)
Status = $0297

;; The word's data bits plus one, 6 to 9, which OPEN works out from <Rs232::Control>: the count each byte starts from.
;; Also: BITNUM (KV20, MTV)
WordBits = $0298

;; A bit's time in clock cycles for the baud rate, two bytes, which OPEN works out from <Rs232::BaudRates>.
;; Also: BAUDOF (KV20, MTV, V20PRG)
BitTime = $0299

;; The index in the input buffer where the next byte received goes.
;; Also: RIDBE (KV20, MTV)
InputEnd = $029B

;; The index in the input buffer of the next byte to read.
;; Also: RIDBS (KV20)
InputStart = $029C

;; The index in the output buffer of the next byte to send.
;; Also: RODBS (KV20, MTV)
OutputStart = $029D

;; The index in the output buffer where the next byte to send goes.
;; Also: RODBE (KV20, MTV)
OutputEnd = $029E

.endscope

.scope Tape continued

;; The IRQ vector the tape routines keep while they have the interrupt, put back when they finish.
;; Also: IRQTMP (KV20)
SavedIrq = $029F

.endscope


;; The IRQ's RAM vector, <Interrupts::Jiffy> from start-up; the tape routines point it at their own interrupt
;; routines while they run.
;; Also: CINV (KV20, MTV)
IrqVector = $0314

;; The BRK instruction's RAM vector, <Interrupts::NmiHandler::Break> from start-up, which puts the vectors, the I/O
;; and the screen back and starts BASIC warm, as STOP-RESTORE does.
;; Also: CBINV (KV20, MTV)
BreakVector = $0316

;; The NMI's RAM vector, <Interrupts::NmiHandler> from start-up: the RESTORE key, and RS-232's bit timers.
;; Also: NMINV (KV20, MTV)
NmiVector = $0318

;; OPEN's RAM vector, which <KernalOpen> goes through: <Channels::Open> from start-up.
;; Also: IOPEN (KV20, MTV)
OpenVector = $031A

;; CLOSE's RAM vector, which <KernalClose> goes through: <Channels::Close> from start-up.
;; Also: ICLOSE (KV20, MTV)
CloseVector = $031C

;; CHKIN's RAM vector, which <KernalSelectInput> goes through: <Channels::SelectInput> from start-up.
;; Also: ICHKIN (KV20, MTV)
SelectInputVector = $031E

;; CHKOUT's RAM vector, which <KernalSelectOutput> goes through: <Channels::SelectOutput> from start-up.
;; Also: ICKOUT (KV20, MTV)
SelectOutputVector = $0320

;; CLRCHN's RAM vector, which <KernalResetChannels> goes through: <Channels::ResetChannels> from start-up.
;; Also: ICLRCH (KV20, MTV)
ResetChannelsVector = $0322

;; CHRIN's RAM vector, which <KernalCharacterIn> goes through: <Channels::CharacterIn> from start-up.
;; Also: IBASIN (KV20, MTV)
CharacterInVector = $0324

;; CHROUT's RAM vector, which <KernalCharacterOut> goes through: <Channels::CharacterOut> from start-up.
;; Also: IBSOUT (KV20, MTV)
CharacterOutVector = $0326

;; STOP's RAM vector, which <KernalTestStopKey> goes through: <Channels::TestStopKey> from start-up.
;; Also: ISTOP (KV20, MTV)
TestStopKeyVector = $0328

;; GETIN's RAM vector, which <KernalGetInput> goes through: <Channels::GetInput> from start-up.
;; Also: IGETIN (KV20, MTV)
GetInputVector = $032A

;; CLALL's RAM vector, which <KernalCloseAll> goes through: <Channels::CloseAll> from start-up.
;; Also: ICLALL (KV20, MTV)
CloseAllFilesVector = $032C

;; LOAD's RAM vector, which <KernalLoad> goes through once it has kept the address: <Channels::Load> from start-up.
;; Also: ILOAD (KV20, MTV)
LoadVector = $0330

;; SAVE's RAM vector, which <KernalSave> goes through once it has kept the range: <Channels::Save> from start-up.
;; Also: ISAVE (KV20, MTV)
SaveVector = $0332

;; The tape buffer, 192 bytes from $033C: a file's header, or a data file's block, on its way to or from the tape.
;; <TapeBuffer> points at it.
;; Also: TBUFFR (KV20, MTV)
TapeBufferArea = $033C

;; The screen's place with RAM in block 1, $1000; unexpanded it is at $1E00, which has the same low byte.
;;
;; <ScreenPage> says which page it is at; the editor makes its table of the rows' low bytes from this address.
;; Also: VICSCN (KV20)
ScreenMemory = $1000

;; Bits 0-6: the screen's left edge, in steps of 4 pixels; bit 7: interlace.
;; Also: VICCR0 (MTV)
VicHorizontalOrigin = $9000

;; The VIC's first register, which the editor's start-up table is loaded into, all 16 at once.
;; Also: VICREG (KV20)
VicRegisters = $9000

;; The screen's top edge, in steps of 2 lines.
;; Also: VICCR1 (MTV)
VicVerticalOrigin = $9001

;; Bits 0-6: the screen's columns; bit 7: bit 9 of the screen's and the colour RAM's addresses.
;; Also: VICCR2 (MTV)
VicColumns = $9002

;; Bit 0: characters 8 by 16 pixels, not 8 by 8; bits 1-6: the screen's rows; bit 7: bit 0 of the raster line.
;; Also: VICCR3 (MTV)
VicRows = $9003

;; Bits 1-8 of the line the VIC is drawing, read only.
;; Also: VICCR4 (MTV)
VicRaster = $9004

;; Bits 0-3: where the character patterns are; bits 4-7: where the screen is. Bit 1 picks the character set the
;; editor switches between, upper case and graphics or lower and upper case.
;; Also: VICCR5 (MTV)
VicScreenAndCharacters = $9005

;; The light pen's horizontal position, read only.
;; Also: VICCR6 (MTV)
VicLightPenX = $9006

;; The light pen's vertical position, read only.
;; Also: VICCR7 (MTV)
VicLightPenY = $9007

;; The first paddle's position, read only.
;; Also: VICCR8 (MTV)
VicPaddleX = $9008

;; The second paddle's position, read only.
;; Also: VICCR9 (MTV)
VicPaddleY = $9009

;; The lowest voice: bit 7 turns it on, bits 0-6 set its pitch.
;; Also: VICCRA (MTV)
VicVoice1 = $900A

;; The middle voice, as <VicVoice1>.
;; Also: VICCRB (MTV)
VicVoice2 = $900B

;; The highest voice, as <VicVoice1>.
;; Also: VICCRC (MTV)
VicVoice3 = $900C

;; The noise voice, as <VicVoice1>.
;; Also: VICCRD (MTV)
VicNoise = $900D

;; Bits 0-3: the volume; bits 4-7: the auxiliary colour of multicolour characters.
;; Also: VICCRE (MTV)
VicVolume = $900E

;; Bits 0-2: the border's colour; bit 3: clear for reversed characters; bits 4-7: the background's colour.
;; Also: VICCRF (MTV)
VicBackgroundAndBorder = $900F

;; VIA 1's port B: the user port's eight lines, which RS-232 uses for its received data (PB0) and its handshake
;; signals.
;; Also: D1ORB (KV20), VIA1PB (MTV)
Via1PortB = $9110

;; VIA 1's port A, read with CA1's handshake: reading it clears the RESTORE key's interrupt flag.
;; Also: D1ORAH (KV20), VIA1PA1 (MTV)
Via1PortAHandshake = $9111

;; VIA 1's port B direction register: a bit set makes the user port's line an output.
;; Also: D1DDRB (KV20)
Via1DirectionB = $9112

;; VIA 1's port A direction register: only bit 7, the serial bus's ATN, is an output.
;; Also: D1DDRA (KV20)
Via1DirectionA = $9113

;; VIA 1's timer 1, low byte: RS-232's bit timer for sending.
;; Also: D1T1L (KV20)
Via1Timer1 = $9114

;; VIA 1's timer 1, high byte: writing it starts the timer.
;; Also: D1T1H (KV20)
Via1Timer1High = $9115

;; VIA 1's timer 1 latch, low byte; not used.
;; Also: D1T1LL (KV20)
Via1Timer1Latch = $9116

;; VIA 1's timer 1 latch, high byte; not used.
;; Also: D1T1LH (KV20)
Via1Timer1LatchHigh = $9117

;; VIA 1's timer 2, low byte: RS-232's bit timer for receiving.
;; Also: D1T2L (KV20)
Via1Timer2 = $9118

;; VIA 1's timer 2, high byte: writing it starts the timer.
;; Also: D1T2H (KV20)
Via1Timer2High = $9119

;; VIA 1's shift register; not used.
;; Also: D1SR (KV20)
Via1Shift = $911A

;; VIA 1's auxiliary control register: the timers' modes, the shift register and the ports' latches.
;; Also: D1ACR (KV20)
Via1AuxiliaryControl = $911B

;; VIA 1's peripheral control register: CA1 is the RESTORE key, CA2 drives the cassette's motor (low runs it), CB1
;; is RS-232's received data and CB2 its sent data.
;; Also: D1PCR (KV20)
Via1PeripheralControl = $911C

;; VIA 1's interrupt flags: bit 1 the RESTORE key, bits 4-6 RS-232's received data edge and its two timers.
;; Also: D1IFR (KV20)
Via1InterruptFlags = $911D

;; VIA 1's interrupt enable register, whose sources make NMIs: the RESTORE key, and RS-232's while it runs.
;; Also: D1IER (KV20)
Via1InterruptEnable = $911E

;; VIA 1's port A, without the handshake: bit 0 the serial bus's CLK in, bit 1 DATA in, bits 2-5 the joystick, bit
;; 6 the cassette's PLAY key (clear while down), bit 7 ATN out.
;; Also: D1ORA (KV20), VIA1PA2 (MTV)
Via1PortA = $911F

;; VIA 2's port B by its job in the keyboard scan: the columns, one driven low at a time.
;; Inherit: <Via2PortB>
;; Also: COLM (KV20)
KeyboardColumns = $9120

;; VIA 2's port B: the keyboard's columns out, bit 3 the cassette's write line too, and bit 7 the joystick's right.
;; Also: D2ORB (KV20), VIA2PB (MTV)
Via2PortB = $9120

;; VIA 2's port A by its job in the keyboard scan: the rows, a bit clear for each key down in the driven column.
;; Inherit: <Via2PortAHandshake>
;; Also: ROWS (KV20)
KeyboardRows = $9121

;; VIA 2's port A, read with CA1's handshake: the keyboard's rows; CA1 is the cassette's read line, and reading
;; here clears its flag.
;; Also: D2ORAH (KV20), VIA2PA1 (MTV)
Via2PortAHandshake = $9121

;; VIA 2's port B direction register: every bit an output, for the keyboard's columns.
;; Also: D2DDRB (KV20)
Via2DirectionB = $9122

;; VIA 2's port A direction register: every bit an input, for the keyboard's rows.
;; Also: D2DDRA (KV20)
Via2DirectionA = $9123

;; VIA 2's timer 1, low byte: the jiffy interrupt, 60 times a second, and while the tape runs its pulse timer.
;; Reading it clears the timer's interrupt flag.
;; Also: D2T1L (KV20)
Via2Timer1 = $9124

;; VIA 2's timer 1, high byte: writing it starts the timer.
;; Also: D2T1H (KV20)
Via2Timer1High = $9125

;; VIA 2's timer 1 latch, low byte; not used.
;; Also: D2T1LL (KV20)
Via2Timer1Latch = $9126

;; VIA 2's timer 1 latch, high byte; not used.
;; Also: D2T1LH (KV20)
Via2Timer1LatchHigh = $9127

;; VIA 2's timer 2, low byte: the tape's pulses are measured on it, and the serial bus's waits and timeouts.
;; Also: D2T2L (KV20)
Via2Timer2 = $9128

;; VIA 2's timer 2, high byte: writing it starts the timer.
;; Also: D2T2H (KV20)
Via2Timer2High = $9129

;; VIA 2's shift register; not used.
;; Also: D2SR (KV20)
Via2Shift = $912A

;; VIA 2's auxiliary control register: the timers' modes, the shift register and the ports' latches.
;; Also: D2ACR (KV20)
Via2AuxiliaryControl = $912B

;; VIA 2's peripheral control register: CA1 is the cassette's read line, CA2 drives the serial bus's CLK and CB2 its
;; DATA (high pulls the line low), and CB1 is the bus's SRQ.
;; Also: D2PCR (KV20)
Via2PeripheralControl = $912C

;; VIA 2's interrupt flags: bit 6 timer 1, bit 5 timer 2, bit 1 the cassette's read line.
;; Also: D2IFR (KV20)
Via2InterruptFlags = $912D

;; VIA 2's interrupt enable register, whose sources make IRQs: timer 1 for the jiffy, and the tape's while it runs.
;; Also: D2IER (KV20)
Via2InterruptEnable = $912E

;; VIA 2's port A, without the handshake: the keyboard's rows, which <Clock::Tick> reads for the STOP key.
;; Also: D2ORA (KV20), VIA2PA2 (MTV)
Via2PortA = $912F

;; The colour RAM, $9400-$97FF, four bits for each screen byte: a character's colour is at this address plus the
;; character's place in the screen's kilobyte, $9400 for the screen at $1000 and $9600 for the one at $1E00.
;; Also: VICCOL (KV20)
ColourMemory = $9400

;; A cartridge's cold-start address, its first word at $A000: <Startup::Reset> jumps through it when
;; <Startup::FindCartridge> finds the cartridge's signature.
CartridgeColdStart = $A000

;; A cartridge's warm-start address, its second word: the NMI handler jumps through it for the RESTORE key when the
;; cartridge's signature is there.
CartridgeWarmStart = $A002

;; Where a cartridge has the five bytes of <Startup::CartridgeSignature>, after its two start addresses.
CartridgeSignatureArea = $A004

;; BASIC's cold-start address, the first word of its ROM: <Startup::Reset> starts BASIC through it.
BasicColdStart = $C000

;; BASIC's warm-start address, the second word of its ROM, which STOP-RESTORE and BRK start BASIC through.
BasicWarmStart = $C002

.scope Serial continued

;; Releases the serial bus's DATA line, so it goes high unless a device holds it low: VIA 2's CB2 low. It was moved to
;; the patch area at $E4A0 for room.
;; Keeps: X, Y
;; Also: DATAHI (KV20)
ReleaseData = $E4A0

;; Pulls the serial bus's DATA line low: VIA 2's CB2 high.
;; Out: zero = clear, always (the byte stored has `DATA_OUT` set), so a caller can follow it with BNE
;; Keeps: X, Y
;; Also: DATALO (KV20)
PullData = $E4A9

;; Reads the serial bus's lines on VIA 1's port A, again until two reads agree so a line changing mid-read is not
;; taken, and shifts them right once, so CLK lands in carry and DATA in bit 0.
;; Out: carry = set while CLK is released (high), A = port A shifted right once: bit 0 set while DATA is released
;; Keeps: X, Y
;; Also: DEBPIA (KV20)
ReadLines = $E4B2

.endscope

.scope Channels continued

;; Patches the serial bus's LOAD: keeps the caller's secondary address in X, before <Load> replaces it with its own,
;; for <LoadAddressPatch>; then SEARCHING through <PrintSearching>.
;; In: SecondaryAddress = the caller's, 0 to load at <LoadAddress>
;; Out: X = the secondary address
;; Also: PATCH2 (KV20)
LoadSearchPatch = $E4BC

;; Patches the serial bus's LOAD: with the caller's secondary address 0, the program loads at <LoadAddress> rather
;; than at the address its first two bytes give; then LOADING or VERIFYING through <PrintLoading>.
;; In: X = the caller's secondary address, from <LoadSearchPatch>, EndAddress = the file's own address
;; Out: EndAddress = where the bytes go, carry = clear
;; Keeps: X
;; Also: PATCH3 (KV20)
LoadAddressPatch = $E4C1

.endscope

.scope Channels continued
.scope LoadAddressPatch

;; LOADING or VERIFYING.
;; Also: PATCH4 (KV20)
Print = $E4CC

.endscope
.endscope

.scope Channels continued

;; The ROMs' fix to <Close> (901486-06 and -07 alike), which jumps here once a tape file's end-of-file zero is in
;; the buffer: writes the buffer as the file's last block, and goes back to <Close::LastBlockWritten>.
;;
;; <Close> comes here by JMP with the file's table index on the stack. If STOP gives the write up, the patch drops
;; that index, so <Close> returns at once with A = 0 and carry set, its stack balanced, and leaves the file in the
;; tables. No listing names this patch: at $E4CF Commodore's listing has a STOP-key patch to the clock instead, which
;; the ROMs do not have (see <Clock::Tick::ReadStopRow>).
;; Out: carry = set after STOP, A = 0 after STOP
CloseTapePatch = $E4CF

.endscope

.scope Editor continued

;; The kernal call IOBASE: X and Y are the address of VIA 1, $9110, so a program finds the I/O through the call
;; rather than by a fixed address.
;; Commodore's listing and *Mapping the VIC* name it IOBASE (KV20, MTV), the name of <KernalIoBase>.
;; Out:   X = $10, the low byte, Y = $91, the high byte
;; Keeps: A
IoBase = $E500

;; The kernal call SCREEN: the screen's size, 22 columns by 23 rows.
;; Out:   X = 22, the columns, Y = 23, the rows
;; Keeps: A
;; Also: SCRORG (KV20)
ScreenSize = $E505

;; The kernal call PLOT: reads the cursor's place, or moves the cursor.
;;
;; With carry clear the cursor moves to row X, column Y, which are not checked, and returns them as <Plot::Read>
;; does, so Y then is the column in the logical line: Y plus 22 for each row of the line above row X.
;; Commodore's listing and *Mapping the VIC* name it PLOT (KV20, MTV), the name of <KernalPlot>.
;; In:    carry = set to read the place, clear to move the cursor, X = the row, Y = the column (to move)
;; Out:   X = the cursor's row, 0-22, Y = its column in its logical line, 0-87
;; Keeps: carry
Plot = $E50A

.endscope

.scope Editor continued
.scope Plot

;; Reads the cursor's place back.
;; Also: PLOT10 (KV20)
Read = $E513

.endscope
.endscope

.scope Editor continued

;; CINT, as Commodore's listing calls it (the VIC-20's jump table has no entry for it): resets the VIC, points it at
;; the screen <ScreenPage> says, sets the editor's variables, and clears the screen.
;;
;; <Startup::Reset> and the BRK and RESTORE handling call it.
;; In:    ScreenPage = the screen's page, $10 or $1E
;; Also: CINT (KV20)
Initialize = $E518

.endscope

.scope Editor continued
.scope Initialize

;; The editor's variables; a screen on a kilobyte's boundary comes straight here, with bit 9 left clear.
;; Also: NOHALF (KV20)
WholeKilobyte = $E536

.endscope
.endscope

.scope Editor continued

;; Clears the screen: makes every row a line of its own, fills every row with spaces in white, and homes the cursor.
;;
;; Called by CLR, shifted HOME.
;; In:    ScreenPage = the screen's page
;; Also: CLSR (KV20, MTV)
ClearScreen = $E55F

.endscope

.scope Editor continued
.scope ClearScreen

;; Each row's link: a line's start, in the page the row starts in. 24 links, the last for a row just below the
;; screen, where the cursor may be for a moment before the screen scrolls.
;; Also: LPS1 (KV20)
NextLink = $E568

;; The next row starts in the same page as this one.
;; Also: LPS2 (KV20)
SamePage = $E570

;; Clears the rows, from the bottom one up.
;; Also: CLEAR1 (KV20)
NextRow = $E57B

.endscope
.endscope

.scope Editor continued

;; HOME: moves the cursor to the top left.
;; Out:   Row = 0, Column = 0, Line = the top row's address, LineLength = the line's last column
;; Also: NXTD (KV20)
Home = $E581

;; Finds the logical line the cursor is in, from <Row> and <Column>: the line's first row, the cursor's column in the
;; line, and the line's length.
;; In:    Row = the cursor's row, Column = its column in that row, or in the line from that row
;; Out:   Line = the line's first row's address, Column = the cursor's column in the line, LineLength = the line's
;;          last column, 21, 43, 65 or 87, A = <LineLength>, X = the row after the line, negative = set, zero = clear
;; Also: STUPT (KV20)
PlaceCursor = $E587

.endscope

.scope Editor continued
.scope PlaceCursor

;; Back up to the line's first row, adding 22 to the column for each row above the cursor's.
;; Also: FNDSTR (KV20)
FindLineStart = $E58B

;; The line's first row is row X: <Line> = its address, from the page in its link and the low byte in <RowStarts>.
;; Also: STOK (KV20)
LineStartFound = $E597

;; On down the rows that continue the line, adding 22 to its length for each.
;; Also: FNDEND (KV20)
FindLineEnd = $E5A8

;; <LineLength> = the line's last column.
;; Also: STDONE (KV20)
Done = $E5B2

.endscope
.endscope

.scope Editor continued

;; Resets the devices and the VIC and homes the cursor, without clearing the screen.
;;
;; Nothing in the ROM calls it; the listing calls it the 'PANIC NMI ENTRY'.
;; Also: VPAN (KV20)
ResetScreen = $E5B5

;; Makes the screen the output device and the keyboard the input device, and resets the VIC's registers.
;; Out:   OutputDevice = 3, the screen, InputDevice = 0, the keyboard, X = 0
;; Keeps: Y
;; Also: PANIC (KV20)
ResetDevices = $E5BB

;; Loads the VIC's 16 registers from <VicSetup>.
;; Out:   X = 0
;; Keeps: Y
;; Also: INITV (KV20)
InitializeVic = $E5C3

.endscope

.scope Editor continued
.scope InitializeVic

;; Each register, from the last.
;; Also: PX4 (KV20)
Next = $E5C5

.endscope
.endscope

.scope Editor continued

;; Takes the first key from the keyboard buffer and moves the others up.
;;
;; The buffer must hold a key. The caller masks interrupts, so the keyboard scan does not add a key meanwhile; this
;; enables them again.
;; In:    KeyboardBufferCount = the keys in the buffer, 1 or more, interrupt = set
;; Out:   A = the key, Y = the key, carry = clear, interrupt = clear
;; Also: LP2 (KV20, MTV)
TakeKey = $E5CF

.endscope

.scope Editor continued
.scope TakeKey

;; Moves each key up one.
;; Also: LP1 (KV20)
Shift = $E5D4

.endscope
.endscope

.scope Editor continued

;; CHRIN from the keyboard: the screen editor's line input.
;;
;; It prints each key typed (moving the cursor, editing the screen), until RETURN; then it reads the logical line the
;; cursor is in back from the screen, a character each call. The routine starts at the echo of a typed key; callers
;; enter at <Input::NextCharacter>, which saves X and Y for the return. When the cursor's line starts on <InputRow>,
;; as when INPUT's prompt is on it, the line is read from <InputColumn>, past the prompt; otherwise from its start.
;; Trailing spaces are left off. With the screen as the input device, <Channels::CharacterIn> sets <LineEnd> to the
;; line's last column, so that column comes back as RETURN.
;; In:    A = the key to print (at the start), InputRow = the row input started on, InputColumn = the column
;; Out:   A = the character, RETURN at the line's end, carry = clear
;; Keeps: X, Y
;; Entry:
;;   NextCharacter = CHRIN's entry: the line's next character, after waiting for the line to be typed if none is
;;     being read (<InputFromScreen> = 0).
;; Also: LOOP4 (KV20)
Input = $E5E5

.endscope

.scope Editor continued
.scope Input

;; Waits for a key in the buffer, with the cursor blinking; while it waits <ScrollDownOff> is 0, and with a key it
;; is non-zero, so a line typed past a row's end opens a new row below.
;; Also: LOOP3 (KV20)
WaitForKey = $E5E8

;; The cursor is off: takes the key.
;; Also: LP21 (KV20)
CursorRestored = $E602

;; Copies <RunKeyText> into the buffer, from its last character, and waits again.
;; Also: LP23 (KV20)
TypeRun = $E60E

;; Any key but RETURN is printed, and the wait goes on.
;; Also: LP22 (KV20)
NotRun = $E619

;; RETURN: back from the line's last column past the trailing spaces. Column 0 is not looked at.
;; Also: CLP5 (KV20)
FindLineEnd = $E621

;; <LineEnd> = the column after the last character. The line is then read from its start, or from <InputColumn> if
;; it is the line input started on.
;; Also: CLP6 (KV20)
LineEndFound = $E62A

;; CHRIN's entry: saves Y and X, then waits for a line unless one is being read.
;; Also: LOOP5 (KV20)
NextCharacter = $E64F

;; Reads the screen code at <Column> and converts it to a character code.
;; Also: LOP5 (KV20)
ReadScreen = $E657

;; Inside quotes, a reversed screen code skips the letters' bit: $00-$1F come back as the control codes $00-$1F,
;; and $40-$5F as $80-$9F.
;; Also: LOP54 (KV20)
CheckShift = $E67E

;; Screen codes with bit 5 clear are the letters: $00-$1F become $40-$5F, and the shifted $40-$5F become $C0-$DF.
;; Codes with bit 5 set, $20-$3F and $60-$7F, become $20-$3F and $A0-$BF.
;; Also: LOP52 (KV20)
CheckGraphic = $E684

;; The cursor moves on a column, and a quote turns quote mode on or off. The column at <LineEnd> comes back as
;; RETURN.
;; Also: LOP53 (KV20)
Converted = $E688

;; The line's end: reading from the screen is over. RETURN is printed if the screen is the input device, or if the
;; output goes elsewhere: not when the keyboard is the input and the screen the output.
;; Also: CLP2 (KV20)
LineDone = $E691

;; Prints RETURN.
;; Also: CLP2A (KV20)
EchoReturn = $E6A3

;; A = RETURN, to return.
;; Also: CLP21 (KV20)
EndOfLine = $E6A6

;; Restores X and Y and returns the character, with pi as <PI_CHARACTER>.
;; Also: CLP1 (KV20)
Return = $E6A8

;; Carry clear, and returns.
;; Also: CLP7 (KV20)
NotPi = $E6B6

.endscope
.endscope

.scope Editor continued

;; A quote turns quote mode on or off.
;; In:    A = the character
;; Out:   QuoteMode = toggled, for a quote
;; Keeps: A, X, Y
;; Also: QTSWC (KV20)
ToggleQuote = $E6B8

.endscope

.scope Editor continued
.scope ToggleQuote

;; Returns.
;; Also: QTSWL (KV20)
Done = $E6C4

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
;; Also: NXT33 (KV20)
ShowCharacter = $E6C5

.endscope

.scope Editor continued
.scope ShowCharacter

;; Shows the screen code as it is, reversed after RVS ON.
;; Also: NXT3 (KV20)
Unshifted = $E6C7

;; Shows the screen code reversed: a control code in quote mode or in an insert.
;; Also: NC3 (KV20)
Reversed = $E6CB

;; A character typed into an insert uses one of the spaces it opened.
;; Also: NVS (KV20)
UseInsert = $E6CD

;; Puts it at the cursor in <TextColour>, and moves the cursor on.
;; Also: NVS1 (KV20)
Show = $E6D3

;; <ScreenOut>'s return: restores Y, X and A, with carry clear and interrupts enabled; while inserts are open, quote
;; mode is turned off. <ScreenOut> and the routines it jumps to end here.
;; Also: LOOP2 (KV20)
Finish = $E6DC

;; Restores X and A.
;; Also: LOP2 (KV20)
RestoreRegisters = $E6E4

.endscope
.endscope

.scope Editor continued

;; Moves the cursor on after a character is put on the screen, growing the line by a row past its last column.
;;
;; A line grows up to four rows: while typing (<ScrollDownOff> non-zero) <InsertLine> opens a new row below;
;; otherwise, as when a program prints, the row below joins the line as it is, and the screen scrolls first if the
;; line is at the bottom. A line already 88 long ends, and the cursor goes to the next line.
;; In:    Column = the cursor's column, LineLength = the line's last column
;; Out:   Column = the cursor's new column, Row = its row, Line = its line's address, LineLength = the line's last
;;          column
;; Entry:
;;   JoinRow = Joins row X to the line above and makes the row below a line's start (<InsertLine> enters here).
;;   PatchReturn = <EndRowPatch>'s return: adds a row to <LineLength>, with A = <LineLength> and carry clear.
;;   FindLineStart = Points <Line> at the first row of row X's line (<Input> calls it).
;; Also: WLOGIC (KV20)
AdvanceCursor = $E6EA

.endscope

.scope Editor continued
.scope AdvanceCursor

;; The line takes the row below as it is; if the cursor has gone below the bottom row (to row 23), the screen
;; scrolls up first.
;; Also: WLOG20 (KV20)
GrowLine = $E701

;; Joins row X to the line above and makes the row below a line's start (<InsertLine> enters here).
;; Also: WLOG30 (KV20)
JoinRow = $E70E

;; <EndRowPatch>'s return: adds a row to <LineLength>.
;; Also: PATOUT (KV20)
PatchReturn = $E715

;; Back to the first row of row X's line, which <SetLinePointer> points <Line> at (<Input> calls it). Row 0 is taken
;; as a start without looking at its link.
;; Also: FINDST (KV20)
FindLineStart = $E719

;; <Line> = that row's address.
;; Also: FINX (KV20)
LineStartFound = $E720

;; The line is already 88 characters: the cursor goes to the next line's start.
;; Also: WLOG10 (KV20)
LineFull = $E723

;; Returns.
;; Also: WLGRTS (KV20)
Done = $E72C

.endscope
.endscope

.scope Editor continued

;; Cursor left, or DEL, from the first column of a logical line: to the last column of the line above.
;;
;; On the top row it stays at column 0 and ends <ScreenOut>, dropping the caller's return.
;; In:    Row = the cursor's row
;; Out:   Row = the row above, Line = its line's address, LineLength = that line's last column, Column = the same,
;;          Y = the same
;; Also: BKLN (KV20)
BackUpRow = $E72D

.endscope

.scope Editor continued
.scope BackUpRow

;; The row above, at its line's last column.
;; Also: BKLN1 (KV20)
Previous = $E737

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
;; Also: PRT (KV20)
ScreenOut = $E742

.scope ScreenOut

;; Not RETURN: a code below a space is a control code; the others print.
;; Also: NJT1 (KV20)
NotReturn = $E75D

;; $20-$5F become the screen codes $20-$3F and $00-$1F.
;; Also: NJT8 (KV20)
ToScreenCode = $E769

;; A quote turns quote mode on or off, and the character is shown.
;; Also: NJT9 (KV20)
Show = $E76B

;; A control code: with an insert open it prints reversed.
;; Also: NTCN (KV20)
Control = $E771

;; DEL, or another control code. DEL from the line's first column goes to the end of the line above.
;;
;; There the space goes in that line's last column, but its colour goes through <Editor::ColourLine>, which
;; <Editor::BackUpRow> does not move: it still points where it last did, normally at the line the cursor left, so
;; the colour lands in that line. This looks like a slip in the original.
;; Also: CNC3X (KV20)
NoInserts = $E778

;; DEL: the cursor goes back one, up a row from a row's first column, and the rest of the line closes up.
;; Also: BAK1UP (KV20)
Delete = $E785

;; Moves each character and its colour one left, to the line's end.
;; Also: BK15 (KV20)
CloseUp = $E78E

;; A space in <TextColour> at the line's end.
;; Also: BK2 (KV20)
BlankLast = $E79F

;; Any other control code, in quote mode, prints reversed.
;; Also: NTCN1 (KV20)
NotDelete = $E7AA

;; RVS ON turns <Editor::Reverse> on. Each test below fails for a code that one before it carried out.
;; Also: NC3W (KV20)
NotQuoted = $E7B1

;; HOME. <Editor::Home> leaves A = the line's length, which none of the codes tested after it is.
;; Also: NC1 (KV20)
NotReverseOn = $E7B7

;; Cursor right: a column on, or past the line's end to the next line's start.
;; Also: NC2 (KV20)
NotHome = $E7BE

;; <Editor::Column> = Y.
;; Also: JPL4 (KV20)
SetColumn = $E7D4

;; Cursor right is done.
;; Also: NCZ2 (KV20)
RightDone = $E7D6

;; Cursor down: a row on in the line, or from its last row to the same column of the next line's first row.
;; Also: NCX2 (KV20)
NotRight = $E7D9

;; The column in its row: the column less 22 until it would go below 0.
;; Also: CURS10 (KV20)
DownColumn = $E7EC

;; To the next logical line.
;; Also: GOTDWN (KV20)
DownToNextLine = $E7F4

;; Cursor down is done.
;; Also: JPL3 (KV20)
DownDone = $E7F7

;; A colour code sets the colour; any code, through <Editor::CaseCodes>, may be one of the character set's.
;; Also: COLR1 (KV20)
Colour = $E7FA

;; A character with bit 7 set: a shifted character, or a shifted control code.
;; Also: NXTX (KV20)
Shifted = $E800

;; `PI_CHARACTER` prints as its screen code. $A0-$FE print as the shifted screen codes, $40-$7F; $80-$9F are
;; control codes.
;; Also: NXTX1 (KV20)
NotPi = $E81D

;; Shifted RETURN goes to the next line too, as RETURN does, even in quote mode.
;; Also: UHUH (KV20)
ShiftedControl = $E82A

;; In quote mode a shifted control code prints reversed. INST opens a space at the cursor.
;; Also: UP5 (KV20)
ShiftedNotReturn = $E831

;; The line's last column holds a character, or the cursor is on it: the line grows a row first, unless it already
;; has four, when INST does nothing.
;; Also: INS3 (KV20)
InsertRow = $E845

;; Moves the rest of the line one right, from its end.
;; Also: INS1 (KV20)
OpenGap = $E84C

;; Each character and its colour, from the line's end back to the cursor.
;; Also: INS2 (KV20)
MoveRight = $E851

;; INST is done.
;; Also: INSEXT (KV20)
InsertDone = $E86D

;; With inserts open, a shifted control code prints reversed too.
;; Also: UP9 (KV20)
NotInsert = $E870

;; Prints it reversed, as the shifted screen code it is under.
;; Also: UP6 (KV20)
ShowShifted = $E874

;; Cursor up: a row up in the line, or from its first row to the line above. Nothing on the top row.
;; Also: UP2 (KV20)
NotInsertMode = $E879

;; Up past the line's first row: <Editor::PlaceCursor> finds the line above and the column in it.
;; Also: UPALIN (KV20)
UpToPreviousLine = $E88E

;; RVS OFF.
;; Also: NXT2 (KV20)
NotUp = $E893

;; Cursor left: a column back, up a row from a row's first column, or from the line's first column to the line
;; above's end.
;; Also: NXT6 (KV20)
NotReverseOff = $E89B

;; From the line's first column, to the end of the line above.
;; Also: BAKBAK (KV20)
LeftToPreviousRow = $E8AB

;; CLR clears the screen.
;; Also: NXT61 (KV20)
NotLeft = $E8B1

;; The shifted code is done.
;; Also: JPL2 (KV20)
ShiftedDone = $E8B8

;; With bit 7 back, a colour code sets the colour; any code, through <Editor::CaseCodes::Shifted>, may be one of the
;; character set's.
;; Also: SCCL (KV20)
ShiftedColour = $E8BB

.endscope

.scope Editor continued

;; Moves the cursor to the first row of the next logical line, scrolling the screen up when there is none below.
;;
;; <InputRow> is halved on the way (LSR), which turns a row that has scrolled off ($FF) into one no line starts on
;; ($7F); it halves an input row on the screen too, which looks unintended.
;; In:    Row = the cursor's row, Column = its column in its row (the callers set it)
;; Out:   Row = the next line's first row, Line = its address, LineLength = its last column, as <PlaceCursor> sets them
;; Also: NXLN (KV20)
NextLine = $E8C3

.endscope

.scope Editor continued
.scope NextLine

;; The next row; past the bottom, the screen scrolls up and X is the row after the cursor's line.
;; Also: NXLN2 (KV20)
NextRow = $E8C7

;; On until a row that starts a line.
;; Also: NXLN1 (KV20)
CheckRow = $E8CF

.endscope
.endscope

.scope Editor continued

;; RETURN, and shifted RETURN: ends inserts, reverse and quote mode, and goes to the next line's start; then ends
;; <ScreenOut>.
;; It is entered with <ScreenOut>'s A, X and Y still on the stack.
;; Also: NXT1 (KV20)
CarriageReturn = $E8D8

;; When the cursor is on the first column of one of its line's rows (0, 22, 44 or 66), <Row> moves up one, for a
;; cursor about to move back a column.
;; In:    Column = the cursor's column in its line
;; Out:   Row = one less at a row's first column
;; Keeps: Y
;; Also: CHKBAK (KV20)
CheckRowBack = $E8E8

.endscope

.scope Editor continued
.scope CheckRowBack

;; Each row's first column.
;; Also: CHKLUP (KV20)
Next = $E8EC

;; Up a row.
;; Also: BACK (KV20)
Back = $E8F7

.endscope
.endscope

.scope Editor continued

;; When the cursor is on the last column of one of its line's rows (21, 43, 65 or 87), <Row> moves down one, for a
;; cursor about to move on a column.
;;
;; From the bottom row it goes to 23, below the screen, which the caller scrolls
;; or steps back from; from 23 it stays.
;; In:    Column = the cursor's column in its line
;; Out:   Row = one more at a row's last column
;; Keeps: Y
;; Also: CHKDWN (KV20)
CheckRowForward = $E8FA

.endscope

.scope Editor continued
.scope CheckRowForward

;; Each row's last column.
;; Also: DWNCHK (KV20)
Next = $E8FE

;; Down a row, unless already below the screen.
;; Also: DNLINE (KV20)
Down = $E909

;; Returns.
;; Also: DWNBYE (KV20)
Done = $E911

.endscope
.endscope

.scope Editor continued

;; A colour code sets <TextColour> to its colour; any other code is left alone.
;; In:    A = the code
;; Out:   TextColour = the colour, 0-7, for a colour code, X = the colour, or $FF for another code
;; Keeps: A, Y
;; Also: CHKCOL (KV20)
CheckColour = $E912

.endscope

.scope Editor continued
.scope CheckColour

;; Each of the eight codes, from yellow's.
;; Also: CHK1A (KV20)
Next = $E914

;; <TextColour> = the code's place in the table, which is its colour.
;; Also: CHK1B (KV20)
Found = $E91D

.endscope
.endscope

.scope Editor continued

;; The eight colour codes, by colour: black, white, red, cyan, purple, green, blue and yellow, which CTRL with 1 to 8
;; types.
;;
;; The Japanese version's conversion table follows, 38 pairs of character codes that nothing reads now.
;; Also: COLTAB (KV20)
ColourCodes = $E921

;; Scrolls the screen up by the top logical line, characters, colours and links, and clears the rows it frees.
;;
;; <InputRow> moves up with the text; <Row> and <LinkSave> move up one row less, so a one-row scroll leaves them as
;; they were, and a caller on row 23, below the screen, steps back to the bottom row itself. Holding CTRL slows the
;; scroll and empties the keyboard buffer.
;; In:    Row = the cursor's row
;; Out:   X = <Row>, KeyboardColumns = only the STOP key's column driven
;; Keeps: StartAddress, StartAddressHigh, EndAddress, EndAddressHigh
;; Also: SCROL (KV20)
ScrollUp = $E975

.endscope

.scope Editor continued
.scope ScrollUp

;; Up one row; again while the new top row continues a line.
;; Also: SCRO0 (KV20)
Again = $E981

;; Copies each row from the row below it.
;; Also: SCR10 (KV20)
NextRow = $E989

;; Clears the bottom row.
;; Also: SCR41 (KV20)
ClearBottom = $E99D

;; Moves each row's line start bit up a row; its page bits stay.
;; Also: SCRL5 (KV20)
NextLink = $E9A2

;; Stores the link.
;; Also: SCRL3 (KV20)
StoreLink = $E9AC

;; CTRL is down: a delay of about 256 by 256 loops, and the keyboard buffer emptied.
;; Also: MLP4 (KV20)
Delay = $E9D6

;; Restores the pointers the copies used.
;; Also: MLP42 (KV20)
Done = $E9DF

.endscope
.endscope

.scope Editor continued

;; Opens a new row below the cursor's logical line, for the line to grow into: the rows below move down a row, the
;; bottom line falling off the screen, and the new row joins the line.
;;
;; When the line ends on the bottom row, the screen scrolls up instead.
;; In:    Row = the cursor's row
;; Out:   Line = the line's first row's address, LineLength = 22 more, LinkSave = the new row
;; Keeps: StartAddress, StartAddressHigh, EndAddress, EndAddressHigh
;; Entry:
;;   FindLastRow = Opens the row below the line row X is in (<AdvanceCursor> enters here, with X = <Row> less one,
;;     the row the cursor has just left).
;; Also: NEWLIN (KV20)
InsertLine = $E9EE

.endscope

.scope Editor continued
.scope InsertLine

;; Down to the row after the line's last: the row to open, in <LinkSave> (<AdvanceCursor> enters here).
;; Also: BMT1 (KV20)
FindLastRow = $E9F0

;; Saves the pointers the copies use, then moves the rows below down.
;; Also: NEWLX (KV20)
ScrollDown = $EA08

;; Each row from the row above it, from the bottom up to the row to open.
;; Also: SCD10 (KV20)
NextRow = $EA16

;; Clears the opened row.
;; Also: SCR40 (KV20)
ClearOpenedRow = $EA2C

;; Moves each row's line start bit down a row, from the bottom, to the opened row; its page bits stay.
;; Also: SCRD21 (KV20)
NextLink = $EA31

;; Stores the link.
;; Also: SCRD19 (KV20)
StoreLink = $EA3F

;; Joins the opened row to the line, and restores the pointers.
;; Also: SCRD22 (KV20)
Done = $EA44

.endscope
.endscope

.scope Editor continued

;; Copies a row's 22 characters and their colours to the row <Line> points at.
;; In:    A = the source row's link, StartAddress = the low byte of its address, Line = the destination's address
;; Out:   StartAddress = the source row's address, EndAddress = its colour's address, ColourLine = the
;;          destination's colour address, Y = $FF, negative = set
;; Keeps: X
;; Also: SCRLIN (KV20)
CopyRow = $EA56

.endscope

.scope Editor continued
.scope CopyRow

;; Each column, from the last.
;; Also: SCD20 (KV20)
Next = $EA62

.endscope
.endscope

.scope Editor continued

;; Points <ColourLine> and <EndAddress> at the colour RAM for <Line> and for <StartAddress>, for a row copy.
;; In:    Line = the destination row's address, StartAddress = the source row's
;; Out:   ColourLine = the colour RAM address for <Line>, EndAddress = the one for <StartAddress>
;; Keeps: X, Y
;; Also: TOFROM (KV20)
ColourPointers = $EA6E

;; Points <Line> at row X: the low byte from <RowStarts>, the page from the row's link.
;; In:    X = the row
;; Out:   Line = the row's address
;; Keeps: X, Y
;; Also: SETPNT (KV20)
SetLinePointer = $EA7E

;; Clears row X to spaces in white.
;; In:    X = the row
;; Out:   Line = the row's address, ColourLine = its colour's address, Y = $FF
;; Keeps: X
;; Also: CLRLN (KV20)
ClearRow = $EA8D

.endscope

.scope Editor continued
.scope ClearRow

;; Each column, from the last.
;; Also: CLR10 (KV20)
Next = $EA95

.endscope
.endscope

.scope Editor continued

;; Puts a screen code at the cursor in a colour, and restarts the cursor's blink, which comes back
;; <BLINK_AFTER_PRINT> jiffies later.
;; In:    A = the screen code, X = the colour, Line = the cursor's line, Column = the cursor's column
;; Out:   ColourLine = the line's colour RAM address, A = the colour, Y = <Column>
;; Keeps: X
;; Entry:
;;   AtCursor = Puts it there without touching the blink, with <ColourLine> already set (<Interrupts::Jiffy> blinks
;;     the cursor through it).
;; Also: DSPP (KV20)
Display = $EAA1

.endscope

.scope Editor continued
.scope Display

;; Puts it there without touching the blink, with <ColourLine> already set (<Interrupts::Jiffy> blinks the cursor
;; through it).
;; Also: DSPP2 (KV20)
AtCursor = $EAAA

.endscope
.endscope

.scope Editor continued

;; Points <ColourLine> at the colour RAM for <Line>: the same offset, in the colour RAM's page for the screen's.
;; In:    Line = a row's address in screen memory
;; Out:   ColourLine = its colour's address
;; Keeps: X, Y
;; Also: SCOLOR (KV20)
SetColourPointer = $EAB2

.endscope

.scope Interrupts continued

;; <IrqVector>'s default, the IRQ routine, 60 times a second from VIA 2's timer 1: it ticks the clock, blinks the
;; cursor, runs or stops the cassette motor as the Datasette's keys say, and scans the keyboard.
;;
;; <Interrupts::Irq> pushed A, X and Y before coming here through the vector; this restores them and returns from
;; the interrupt. A program that takes the vector over can end with a jump here, to keep the kernal's work.
;; Out:   A = the interrupted program's A, X = its X, Y = its Y, from the stack
;; Also: KEY (KV20)
Jiffy = $EABF

.endscope

.scope Interrupts continued
.scope Jiffy

;; Reverses the character under the cursor: reversed to show the cursor, or back, in its own colour, to hide it.
;; Also: KEY5 (KV20)
Blink = $EAEA

;; The cassette: with none of its keys down, <CassetteMotorMode> is cleared and the motor turned off.
;; Also: KEY4 (KV20)
Cassette = $EAEF

;; A key is down: the motor runs, unless a tape routine has it (<CassetteMotorMode> non-zero).
;; Also: KEY3 (KV20)
PlayDown = $EB01

;; Not while RS-232 is sending (VIA 1's timer 1 interrupt enabled): its NMI rewrites this register for each bit, as
;; CB2 is its send line, and a write here could put back an old bit.
;; Also: KL24 (KV20)
SetMotor = $EB0A

;; Scans the keyboard, clears the timer's interrupt by reading its low byte, restores the registers and returns from
;; the interrupt.
;; Also: KL2 (KV20)
Scan = $EB12

.endscope
.endscope

.scope Editor continued

;; The kernal call SCNKEY: scans the keyboard's matrix and puts a new key, or a held key's repeat, in the keyboard
;; buffer.
;;
;; It finds the shift keys down (<ShiftKeys>) and the last other key down (<KeyDown>), then jumps through
;; <KeyTableSetup>, normally to <SelectKeyTable>, which picks the key table for the shift keys and comes back at
;; <ScanKeyboard::Decode>. A new key starts the delay before repeating; a held key repeats as <KeyRepeat> says:
;; bit 7 set, every key; bit 6 set, none; otherwise only the space, DEL and INST, and the cursor keys. A repeat goes
;; in only when the buffer is empty, and no key goes in a full buffer. <Interrupts::Jiffy> calls it each jiffy; a
;; program that turns the IRQ off can call it through the jump table.
;; Commodore's listing and *Mapping the VIC* name it SCNKEY (KV20, MTV), the name of <KernalScanKeyboard>.
;; Out:   LastKey = this scan's key and LastShiftKeys = its shift keys, written at <ScanKeyboard::StoreKey>: with no
;;          key, a new key, a held key with no character (<NO_CHARACTER>, unless <KeyRepeat>'s bit 7 or 6 is set), and
;;          a repeat that comes due with the buffer empty; every other scan, SHIFT with C= held among them, leaves
;;          them as they were,
;;          KeyboardColumns = only the STOP key's column driven
;; Entry:
;;   Decode = Looks the key up in <KeyTable> and buffers it, as new or repeating (<SelectKeyTable> comes back here).
;;   Done = Drives the STOP key's column for <KernalTickClock>'s test, and returns (<SelectKeyTable> ends here while
;;     SHIFT and C= stay down).
ScanKeyboard = $EB1E

.endscope

.scope Editor continued
.scope ScanKeyboard

;; Reads a column's rows, until two reads agree.
;; Also: SCN20 (KV20)
NextColumn = $EB40

;; Each row, from row 0: a bit low is a key down. A shift key adds its bit to <ShiftKeys>; the STOP key and the
;; codes above CTRL's are keys.
;; Also: SCN30 (KV20)
NextRow = $EB4A

;; A key that isn't a shift key: <KeyDown> = its code; the last found wins.
;; Also: SPCK2 (KV20)
KeyFound = $EB60

;; Takes the rows back.
;; Also: CKUT (KV20)
RowDone = $EB62

;; The next of the 64 keys, and the next column after a column's eighth row. The scan stops at code 65, a row into
;; a ninth pass that drives no column.
;; Also: CKIT (KV20)
NextKey = $EB63

;; Through <KeyTableSetup>, to pick the table for the shift keys.
;; Also: CKIT1 (KV20)
Shifts = $EB71

;; The key's character from <KeyTable>. A new key starts the delay before it repeats, and goes in the buffer.
;; Also: REKEY (KV20)
Decode = $EB74

;; The same key as at the last scan: it repeats if <KeyRepeat> says every key does, never if it says none do.
;; Also: RPT10 (KV20)
SameKey = $EB84

;; No key at all, still: on to <StoreKey>, which forgets the last key. Otherwise only the space, DEL and INST, and
;; the cursor keys repeat, shifted or not.
;; Also: SCNOUT (KV20)
ToStoreKey = $EB8F

;; A held key that repeats: first the delay counts down.
;; Also: RPT20 (KV20)
Repeat = $EBA1

;; Then <RepeatInterval> counts down, and at 0 the key goes in again, if the buffer is empty.
;; Also: RPT40 (KV20)
CountInterval = $EBAB

;; Remembers the key and the shift keys, and puts the character in the buffer, if it is one and there is room.
;; Also: CKIT2 (KV20)
StoreKey = $EBBA

;; Drives the STOP key's column, for <KernalTickClock>'s test, and returns.
;; Also: SCNRTS (KV20)
Done = $EBD6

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
;; Also: SHFLOG (KV20)
SelectKeyTable = $EBDC

.endscope

.scope Editor continued
.scope SelectKeyTable

;; The table's entry is the shift keys times 2; with CTRL down, it is CTRL's, the fourth.
;; Also: KEYLG2 (KV20)
NotCaseSwitch = $EC0F

;; The Japanese version's kana modes were here, NOPs now; then the table's address goes in <KeyTable>.
;; Also: NCTRL (KV20)
NotControl = $EC18

;; Back to <ScanKeyboard::Decode>.
;; Also: SHFOUT (KV20)
Done = $EC43

.endscope
.endscope

.scope Editor continued

;; The key tables, by the shift keys down (<ShiftKeys> times 2): none, SHIFT, C=, and CTRL's, then the Japanese
;; version's eight more.
;;
;; <SelectKeyTable> reaches only the first four: SHIFT with C= switches the character set instead, and CTRL with any
;; others picks the fourth. Of the others, three point at <SpareKeys> and one at <CaseCodes>' code, which the Japanese
;; version had a table at.
;; Also: KEYCOD (KV20)
KeyTables = $EC46

;; The 64 keys' characters with no shift key down, by matrix code: a line for each column, its rows 0 to 7, then
;; <NO_CHARACTER> for <NO_KEY>.
;;
;; The shift keys hold their bits, and RUN/STOP its code, as <ScanKeyboard> reads them.
;; Also: MODE1 (KV20)
UnshiftedKeys = $EC5E

;; The characters with SHIFT down, laid out as <UnshiftedKeys>.
;; Also: MODE2 (KV20)
ShiftedKeys = $EC9F

;; The characters with C= down, laid out as <UnshiftedKeys>: the graphics on the keys' left.
;; Also: MODE3 (KV20)
CommodoreKeys = $ECE0

;; The character set codes, from <ScreenOut>, which jumps here with every control code it has not carried out:
;; CHR$(14) switches the screen to the set with lower case.
;;
;; Each code, and any other, ends <ScreenOut>. The codes act whether or not <CaseSwitchLock> locks SHIFT with C=.
;; The listing also names this address CCTTA2, the Japanese version's kana table, which <KeyTables> still points at.
;; In:    A = the code, the stack = <ScreenOut>'s A, X and Y
;; Entry:
;;   Shifted = CHR$(142) switches back to the set with upper case and graphics; CHR$(8) locks the switch and CHR$(9)
;;     unlocks it (<ScreenOut> enters here with a shifted code).
;; Also: LOWER (KV20)
CaseCodes = $ED21

.endscope

.scope Editor continued
.scope CaseCodes

;; CHR$(142) switches back to the set with upper case and graphics; CHR$(8) locks the switch and CHR$(9) unlocks it
;; (<ScreenOut> enters here with a shifted code).
;; Also: UPPER (KV20)
Shifted = $ED30

;; Ends <ScreenOut>, through <ShowCharacter::Finish>.
;; Also: OUTHRE (KV20)
Done = $ED3C

;; CHR$(8): <CaseSwitchLock>'s bit 7 set, locking the switch.
;; Also: LOCK (KV20)
Lock = $ED3F

;; CHR$(9): its bit 7 cleared.
;; Also: UNLOCK (KV20)
Unlock = $ED4D

.endscope
.endscope

.scope Editor continued

;; A patch to <AdvanceCursor::JoinRow>: the row below the row being joined becomes a line's start, in case it
;; continued the line that row belonged to.
;;
;; Then it goes back to <AdvanceCursor::PatchReturn>.
;; In:    X = the row being joined
;; Out:   A = <LineLength>, carry = clear
;; Also: PATCHX (KV20)
EndRowPatch = $ED5B

;; A key table the Japanese version used, perhaps for its graphics, which <KeyTables>' unreachable entries point at.
;;
;; Nine bytes of $FF fill up to $ED72. From there its lines match the other tables' columns 2 to 7 and their end
;; byte, as if the table started 16 bytes before $ED72, inside <EndRowPatch>; the pointers give $ED69.
;; Also: CCTTA3 (KV20)
SpareKeys = $ED69

;; The characters with CTRL down, laid out as <UnshiftedKeys>: the eight colours on 1 to 8, RVS ON on 9 and R, and
;; RVS OFF on 0.
;;
;; The left-arrow key gives $06, which the editor does nothing with; the other keys give none.
;; Also: CONTRL (KV20)
ControlKeys = $EDA3

;; The VIC's 16 registers at start-up, for <InitializeVic>: the screen's left and top edges for NTSC or `PAL`
;; television, 22 columns and 23 rows of 8 by 8 characters, the screen at $1000 with the characters from $8000 (which
;; <Initialize> then sets from <ScreenPage>), the sound off, and a white background in a cyan border.
;; Also: TVIC (KV20)
VicSetup = $EDE4

;; What shifted RUN/STOP types: LOAD, RETURN, RUN, RETURN.
;; Also: RUNTB (KV20)
RunKeyText = $EDF4

;; The low byte of each row's address in screen memory; the row's link in <LineLinks> has its page.
;;
;; A screen at $1E00 starts at a page's start as one at $1000 does, so the same low bytes serve both. Commodore's
;; listing builds the table from LINZ0 to LINZ22, each row's address.
;; Also: LDTB2 (KV20, MTV)
RowStarts = $EDFD

.endscope

.scope Serial continued

;; Sends the TALK command for the device in A, under ATN, so that it sends to the VIC-20; ATN stays pulled.
;;
;; It skips <Listen>'s first instruction to share its code: the byte waiting in <BufferedCharacter> goes first, with
;; EOI, then the command. Follow it with <SendTalkSecondary>, or with <TurnAround> when there is no secondary
;; address.
;;
;; Commodore's listing and *Mapping the VIC* name it TALK (KV20, MTV), the name of <KernalTalk>.
;; In: A = the device, 4 to 31
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when a device does not answer
;; Keeps: X, Y
Talk = $EE14

;; Sends the LISTEN command for the device in A, under ATN, so that it takes the bytes that follow; ATN stays
;; pulled.
;;
;; It first waits for RS-232 to finish (<Rs232::Pause>), whose interrupts would upset the bus's timing, and sends any
;; byte still waiting in <BufferedCharacter>, with EOI, since it was the last of what went before. Follow it with
;; <SendSecondary>, or release ATN with <ReleaseAtn>.
;; In: A = the device, 4 to 31
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when a device does not answer
;; Keeps: X, Y
;; Entry:
;;   SendCommand = sends the command in A as it is (<Unlisten> and <Untalk> come here)
;; Also: LISTN (KV20)
Listen = $EE17

.endscope

.scope Serial continued
.scope Listen

;; Sends the command in A, first sending a byte still waiting, with EOI.
;; Also: LIST1 (KV20, MTV)
SendCommand = $EE1C

;; Puts the command in <BufferedCharacter> and releases DATA.
;;
;; The compare that follows was meant to release CLK too before UNLISTEN, but <ReleaseData> has just loaded A with
;; VIA 2's peripheral control, so A is never <COMMAND_UNLISTEN> and CLK stays pulled. Nothing is lost: CLK would be
;; pulled again at once, and <Unlisten> releases every line when the command is sent.
;; Also: LIST2 (KV20)
NoneWaiting = $EE2B

;; Pulls ATN, so that every device listens for the command.
;; Also: LIST5 (KV20)
PullAtn = $EE38

.endscope
.endscope

.scope Serial continued

;; Sends <BufferedCharacter> as the first byte under ATN: pulls CLK, releases DATA and gives the devices a
;; millisecond to answer ATN by pulling DATA.
;; In: BufferedCharacter = the byte, EndOfFile = bit 7 set to send it with EOI
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when a device does not answer
;; Keeps: X, Y
;; Also: ISOURA (KV20)
SendCommandByte = $EE40

;; Sends <BufferedCharacter> to the listeners, with EOI if <EndOfFile>'s bit 7 is set, with interrupts off meanwhile.
;;
;; It finds no device when DATA is high (no listener holds it), waits for the listeners to be ready, clocks the eight
;; bits out, low bit first, and waits up to a millisecond for a listener to accept the byte. It ends with interrupts
;; on, on every path, and <BufferedCharacter> shifted out (a byte of 1s).
;; In: BufferedCharacter = the byte, EndOfFile = bit 7 set to send it with EOI
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> ORed in with no device, both timeout bits when a listener pulls DATA
;;   during the byte or does not accept it; the lines are then released
;; Keeps: X, Y
;; Also: ISOUR (KV20)
SendBufferedByte = $EE49

.endscope

.scope Serial continued
.scope SendBufferedByte

;; EOI: waits for the listeners to release DATA, ready for the byte, and then hold back, so they see the wait...
;; Also: ISR02 (KV20)
EoiReleased = $EE5A

;; ...and for a listener to pull DATA again, which acknowledges the EOI.
;; Also: ISR03 (KV20)
EoiAcknowledged = $EE60

;; Waits for the listeners to release DATA, ready for the byte, then pulls CLK to start it.
;; Also: NOEOI (KV20)
WaitReady = $EE66

;; Each bit, low bit first. DATA must be released when a bit starts: a listener pulling it is a timeout.
;; Also: ISR01 (KV20)
NextBit = $EE73

;; A 1: DATA released.
;; Also: ISRHI (KV20)
BitOne = $EE88

;; Releases CLK while the bit is valid, then in one write releases DATA and pulls CLK for the next.
;; Also: ISRCLK (KV20)
ClockBit = $EE8B

;; Waits up to a millisecond for a listener to pull DATA, which accepts the byte.
;; Also: ISR04 (KV20)
WaitAccepted = $EEA5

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
;; Also: NODEV (KV20)
BusError = $EEB4

.endscope

.scope Serial continued
.scope BusError

;; ORs in both timeout bits: a listener did not answer. Commodore's listing calls it a framing error.
;; Also: FRMERR (KV20)
Timeout = $EEB7

;; ORs the bits in A into <IoStatus> and releases the lines.
;; Also: CSBERR (KV20)
SetStatus = $EEB9

.endscope
.endscope

.scope Serial continued

;; Sends a secondary address after <Listen>, still under ATN, and then releases ATN.
;;
;; The secondary address picks the device's channel: $60 ORed with it for data, $E0 to close the channel and $F0 to
;; open it; the caller makes the byte.
;; In: A = the secondary address byte
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when the device does not answer
;; Keeps: X, Y
;; Also: SECND (KV20)
SendSecondary = $EEC0

;; Releases ATN, ending the commands.
;; Out: A = VIA 1's port A without ATN, which the channel routines take as nonzero
;; Keeps: X, Y, carry
;; Also: SCATN (KV20, MTV)
ReleaseAtn = $EEC5

;; Sends a secondary address after <Talk>, still under ATN, and then makes the device the talker with
;; <TurnAround>.
;;
;; Commodore's listing and *Mapping the VIC* name it TKSA (KV20, MTV), the name of <KernalSendTalkSecondary>.
;; In: A = the secondary address byte, $60 ORed with the channel
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when the device does not answer
;; Keeps: X, Y
SendTalkSecondary = $EECE

;; Makes the device that was told to talk the talker: the VIC-20 pulls DATA as a listener, releases ATN and CLK,
;; and waits for the device to pull CLK, which it holds as the talker.
;;
;; It has no timeout: it waits for as long as CLK stays high.
;; Out: carry = clear
;; Keeps: X, Y
;; Also: TKATN (KV20)
TurnAround = $EED3

.endscope

.scope Serial continued
.scope TurnAround

;; Waits for the talker to pull CLK low.
;; Also: TKATN1 (KV20)
WaitForTalker = $EEDD

.endscope
.endscope

.scope Serial continued

;; Sends a byte to the listeners, one byte late: it keeps A in <BufferedCharacter> and sends the byte kept before,
;; so that the last byte, still kept at <Unlisten>, can go with EOI.
;;
;; Commodore's listing and *Mapping the VIC* name it CIOUT (KV20, MTV), the name of <KernalSendByte>.
;; In: A = the byte
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when the earlier byte is not taken
;; Keeps: A, X, Y
SendByte = $EEE4

.endscope

.scope Serial continued
.scope SendByte

;; Sends the byte already waiting.
;; Also: CI2 (KV20)
SendPrevious = $EEED

;; Keeps A in <BufferedCharacter>, until the next byte or <Unlisten>.
;; Also: CI4 (KV20)
Buffer = $EEF2

.endscope
.endscope

.scope Serial continued

;; Sends the UNTALK command, under ATN, and releases every line: the talker stops.
;;
;; It pulls CLK and ATN itself, then skips <Unlisten>'s first instruction to send its own command through
;; <Listen::SendCommand>.
;;
;; Commodore's listing and *Mapping the VIC* name it UNTLK (KV20, MTV), the name of <KernalUntalk>.
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when no device answers
;; Keeps: X, Y
Untalk = $EEF6

;; Sends the UNLISTEN command, under ATN, after the byte still waiting, with EOI, and releases every line: the
;; listeners stop.
;;
;; Commodore's listing and *Mapping the VIC* name it UNLSN (KV20, MTV), the name of <KernalUnlisten>.
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when no device answers
;; Keeps: X, Y
Unlisten = $EF04

;; Releases ATN, waits about 60 microseconds, and releases CLK and DATA, leaving the bus idle.
;; Keeps: X, Y, carry
;; Entry:
;;   ClockAndData = leaves ATN as it is: the wait, then CLK and DATA (<ReceiveByte> comes here)
;; Also: DLABYE (KV20)
ReleaseLines = $EF09

.endscope

.scope Serial continued
.scope ReleaseLines

;; The wait, then CLK and DATA released.
;; Also: DLADLH (KV20)
ClockAndData = $EF0C

;; The wait.
;; Also: DLAD00 (KV20)
Delay = $EF0F

.endscope
.endscope

.scope Serial continued

;; Receives a byte from the talker, with interrupts off meanwhile.
;;
;; It releases CLK, waits for the talker to release CLK (ready to send), and releases DATA (ready to take it). If the
;; talker then waits more than 256 counts of timer 2 before pulling CLK, the byte is the last: it ORs
;; <STATUS_END_OF_FILE> into <IoStatus>, acknowledges by pulsing DATA and waits again. Each bit is read when the
;; talker releases CLK, low bit first, and at the end it pulls DATA to accept the byte; if <IoStatus> has any bit set
;; by then, as after EOI, it releases CLK and DATA again.
;;
;; Commodore's listing and *Mapping the VIC* name it ACPTR (KV20, MTV), the name of <KernalReceiveByte>.
;; Out: A = the byte, carry = clear
;; Errors: IoStatus = <STATUS_READ_TIMEOUT> ORed in when the talker does not send after the EOI wait; the lines are
;;   then released and A is not a byte
;; Keeps: X, Y
ReceiveByte = $EF19

.endscope

.scope Serial continued
.scope ReceiveByte

;; Waits for the talker to release CLK, then releases DATA: ready for the byte.
;; Also: ACP00A (KV20)
WaitForTalker = $EF21

;; Times the talker's wait, 256 counts at least.
;; Also: EOIACP (KV20)
StartTimer = $EF29

;; Until the talker pulls CLK or the time is up.
;; Also: ACP00 (KV20)
WaitForClock = $EF2E

;; Out of time a second time: a read timeout.
;; Also: ACP00B (KV20)
TimedOut = $EF3C

;; Out of time the first time: EOI. Acknowledges it by pulsing DATA, and waits for the byte again.
;; Also: ACP00C (KV20)
Eoi = $EF45

;; The talker has pulled CLK: eight bits follow.
;; Also: ACP01 (KV20)
ReadBits = $EF54

;; Each bit, as the talker releases CLK: DATA, into <ReceivedByte>'s top.
;; Also: ACP03 (KV20)
WaitClockHigh = $EF58

;; And CLK pulled again, before the next bit.
;; Also: ACP03A (KV20)
WaitClockLow = $EF66

;; Returns the byte, with interrupts on.
;; Also: ACP04 (KV20)
Done = $EF7F

.endscope
.endscope

.scope Serial continued

;; Releases CLK, letting it go high unless a device holds it: clears <CLOCK_OUT>, so VIA 2's CA2 goes low and the
;; inverter stops pulling.
;; Keeps: X, Y, carry
;; Also: CLKHI (KV20)
ReleaseClock = $EF84

;; Pulls CLK low: sets <CLOCK_OUT>, so VIA 2's CA2 goes high and the inverter pulls the line.
;; Keeps: X, Y, carry
;; Also: CLKLO (KV20)
PullClock = $EF8D

;; Waits about a millisecond on VIA 2's timer 2.
;; Keeps: X, Y, carry
;; Also: W1MS (KV20)
WaitOneMillisecond = $EF96

.endscope

.scope Serial continued
.scope WaitOneMillisecond

;; Until the timer runs out.
;; Also: W1MS1 (KV20)
Wait = $EF9B

.endscope
.endscope

.scope Rs232 continued

;; Works out the next bit to send, for the NMI to put on the line at the next tick of timer 1: called from the NMI
;; just after it has sent <NextBit>.
;;
;; The bits of a byte are the start bit (which <StartByte> sets), the data bits from the low bit up, the parity bit
;; <Command> asks for, and one or two stop bits as <Control> says. <SendBitCount> counts them down: from <WordBits>
;; to 0 through the data bits, then negative for the stop bits, and at 0 again the next byte starts, through
;; <StartByte>. The data bits' parity builds up in <SendParity>, as $00 or $FF.
;; In: SendBitCount = the bits left, SendByte = the data bits not yet sent, SendParity = their parity so far
;; Out: NextBit = 0 or <SEND_LINE_HIGH>
;; Also: RSTRAB (KV20)
SendNextBit = $EFA3

.endscope

.scope Rs232 continued
.scope SendNextBit

;; Adds the bit to the parity; after the data, goes on to the parity bit.
;; Also: RST005 (KV20)
Parity = $EFB0

;; Sets <NextBit> from the bit in X.
;; Also: RSTEXT (KV20)
SetBit = $EFB9

;; After the data, the parity bit <Command> asks for: none, odd, even, mark or space. X is a 0 here, which becomes
;; a 1 at <SendNextBit::Flip>, but only if the byte's bits past the word are 0s: the count's last shift takes the
;; next bit, and adds it to the parity too, so a word shorter than 8 bits needs its unused bits clear.
;; Also: RST010 (KV20)
ParityBit = $EFBF

;; The bit is a 1.
;; Also: RSWEXT (KV20)
Flip = $EFCE

;; The parity bit, then one or two stop bits, as <Control>'s bit 7 says.
;; Also: RSPEXT (KV20)
StopBits = $EFCF

;; No parity: the first stop bit, a 1, takes the parity bit's place.
;; Also: RSPNO (KV20)
NoParity = $EFDA

;; Even: a 1 when the data has an odd number of 1s.
;; Also: RST030 (KV20)
Even = $EFDE

;; Mark, always a 1, or space, always a 0.
;; Also: RST040 (KV20)
Fixed = $EFE4

;; A stop bit: a 1.
;; Also: RST050 (KV20)
StopBit = $EFE8

.endscope
.endscope

.scope Rs232 continued

;; Starts the next byte from the output buffer: a start bit, with the parity and the count reset, or, with the
;; buffer empty, an end to sending.
;;
;; With x-line handshaking (<Command>'s bit 0) it first needs DSR and CTS, else it reports the one missing in
;; <Status> and stops sending. It reads them from <Via2PortB>, though: VIA 2's port B is the keyboard's column lines,
;; and the user port is <Via1PortB>, where <SelectOutput> reads them. *Mapping the VIC* takes this for a slip (it says
;; the code checks the wrong VIA port); as written, the test depends on the keyboard column last selected.
;; In: OutputStart = the next byte's index, OutputEnd = the end's, WordBits = the bits to count
;; Out: NextBit = 0, the start bit, SendBitCount = <WordBits>, SendByte = the byte, OutputStart = the next index
;; Errors: Status = <STATUS_NO_DSR> or <STATUS_NO_CTS> ORed in, and sending stopped
;; Also: RSTBGN (KV20)
StartByte = $EFEE

.endscope

.scope Rs232 continued
.scope StartByte

;; The parity cleared, a start bit next, and the word's bits to count; then the byte, if there is one.
;; Also: RST060 (KV20)
NoHandshake = $EFFB

.endscope
.endscope

.scope Rs232 continued

;; Reports DSR missing: ORs <STATUS_NO_DSR> into <Status>, and stops sending by turning timer 1's interrupt off.
;; Out: A = <SEND_INTERRUPT>
;; Keeps: X, Y
;; Entry:
;;   ClearToSendLost = reports CTS missing, <STATUS_NO_CTS>, instead
;;   StopSending = only stops sending (<StartByte> comes here when the buffer is empty)
;; Also: DSRERR (KV20)
SendError = $F016

.endscope

.scope Rs232 continued
.scope SendError

;; CTS missing: <STATUS_NO_CTS>.
;; Also: CTSERR (KV20)
ClearToSendLost = $F019

;; Turns timer 1's interrupt off: nothing more is sent.
;; Also: RSODNE (KV20)
StopSending = $F021

.endscope
.endscope

.scope Rs232 continued

;; Works out <WordBits>, the bits counted for a word, from <Control>'s word length: the data bits plus one, so 9, 8,
;; 7 or 6 for 8, 7, 6 or 5 data bits.
;; In: Control = the word length in bits 5 and 6
;; Out: X = the bits
;; Keeps: Y
;; Also: BITCNT (KV20)
CountWordBits = $F027

.endscope

.scope Rs232 continued
.scope CountWordBits

;; Bit 6 takes two more off.
;; Also: BIT010 (KV20)
NotSeven = $F031

;; Returns.
;; Also: BIT020 (KV20)
Done = $F035

.endscope
.endscope

.scope Rs232 continued

;; Takes one received bit, called from the NMI in the middle of each bit with it in <ReceivedBit>: the start bit
;; checked, a data bit shifted into <ReceivedByte>, the byte stored, its parity bit checked, its stop bits checked.
;;
;; <ReceiveBitCount> counts the bits down from <WordBits>, set at the start bit's edge: at 0, after the data bits,
;; the byte goes into the input buffer and the bit is the parity bit (or with no parity the first stop bit), and
;; then it goes negative for the stop bits. A byte that ends, well or not, waits for the next start bit
;; (<ReceiveBit::Rearm>). Errors go into <Status>: a full buffer, a wrong parity bit, a 0 stop bit (a break if the
;; byte is all 0s, else a frame error).
;;
;; The parity check looks wrong. <ReceivedParity> builds up the data bits' parity, but RS-232's code never clears
;; it, so each byte starts from the last byte's, or from what the tape last left in the same byte (the tape reader
;; zeroes it as <Tape::LoadChecksum>, and checksums into it). And from 0, the check would report a byte whose
;; parity is right: with odd parity, data and parity bit together with an odd number of 1s set
;; <STATUS_PARITY_ERROR>, and an even number pass.
;; In: ReceivedBit = the bit, 0 or 1, WaitingForStart = nonzero for the start bit
;; Entry:
;;   Rearm = waits for the next start bit: CB1's interrupt on, timer 2's off
;; Also: RSRCVR (KV20)
ReceiveBit = $F036

.endscope

.scope Rs232 continued
.scope ReceiveBit

;; Returns.
;; Also: RSREXT (KV20)
Return = $F04A

;; No parity bit: this bit is the first stop bit.
;; Also: RSR018 (KV20)
NoParity = $F04B

;; A stop bit must be a 1; a 0 is a break or a frame error. With two stop bits (<Control>'s bit 7, into carry), the
;; first returns, and the second waits for the next byte.
;; Also: RSR020 (KV20)
StopBit = $F04D

;; Waits for the next start bit: CB1's interrupt on, with <WaitingForStart> set, and timer 2's off.
;; Also: RSRABL (KV20)
Rearm = $F05B

;; The start bit's middle: still a 1 there was noise, so wait again; a 0 starts the byte.
;; Also: RSRTRT (KV20)
StartBit = $F068

;; The data bits are in: the byte goes in at <InputEnd>, unless the buffer is full.
;; Also: RSR030 (KV20)
StoreByte = $F06F

;; Shifts a shorter word down to bit 0, since its bits came in at the top.
;; Also: RSR031 (KV20)
Align = $F081

;; Into the buffer; then the parity bit, as <Command> asks.
;; Also: RSR032 (KV20)
Store = $F089

;; Data and parity bit with an even number of 1s.
;; Also: RSR050 (KV20)
Even = $F09D

;; The buffer is full: <STATUS_OVERRUN>, and the byte is lost.
;; Also: RECERR (KV20)
Overrun = $F0A2

;; A break: <STATUS_BREAK>.
;; Also: BREAKE (KV20)
Break = $F0A5

;; A frame error: <STATUS_FRAME_ERROR>. Every error ORs its bit into <Status> here and waits for the next byte.
;; Also: FRAMEE (KV20)
FrameError = $F0A8

;; A 0 stop bit: a break if the byte is all 0s, otherwise a frame error.
;; Also: RSR060 (KV20)
CheckStop = $F0B3

.endscope
.endscope

.scope Rs232 continued

;; LOAD and SAVE on device 2, which RS-232 cannot do: `ILLEGAL DEVICE NUMBER`.
;; Errors: carry = set, A = <KERNAL_ERROR_ILLEGAL_DEVICE>
;; Also: RS232 (KV20)
NoLoadOrSave = $F0B9

;; CHKOUT's work for device 2: makes RS-232 the output, and with x-line handshaking makes the line ready to send.
;;
;; With x-line handshaking (<Command>'s bit 0), it needs DSR. If RTS is already raised it is done; otherwise it
;; waits for the receiver to stop, then for CTS to drop, raises RTS and waits for CTS. Losing DSR on the way reports
;; it through <SendError>, which also stops sending.
;;
;; The receiver's wait looks endless: it waits for timer 2's and CB1's interrupts both to be off, but the receiver
;; turns CB1's on again after every byte (<ReceiveBit::Rearm>), and RTS is low only after <SelectInput> has turned it
;; on. Only <Pause>, <Channels::Close> for the RS-232 file and <Startup::InitializeIo> (at start-up, and for STOP with
;; RESTORE) turn both off; the NMI never leaves both off, since at a start bit it turns CB1's off and timer 2's on.
;; In: A = the device, 2
;; Out: OutputDevice = A, carry = clear
;; Errors: Status = <STATUS_NO_DSR> ORed in, with carry still clear
;; Keeps: X, Y
;; Entry:
;;   DsrError = reports DSR missing through <SendError> and returns with carry clear (<SelectInput> comes here too)
;; Also: CKO232 (KV20)
SelectOutput = $F0BC

.endscope

.scope Rs232 continued
.scope SelectOutput

;; Until nothing is being received.
;; Also: CKO020 (KV20)
WaitInputDone = $F0CD

;; Until CTS is off; then RTS raised.
;; Also: CKO030 (KV20)
WaitClearToSendOff = $F0D4

;; Waits for CTS, as long as DSR holds.
;; Also: CKO040 (KV20)
WaitClearToSend = $F0E1

;; DSR missing: <SendError>.
;; Also: CKDSRX (KV20)
DsrError = $F0E8

;; Carry clear.
;; Also: CKO100 (KV20)
Done = $F0EB

.endscope
.endscope

.scope Rs232 continued

;; CHROUT's work for device 2: puts A in the output buffer, waiting while the buffer is full, and starts sending if
;; nothing is being sent.
;;
;; The wait for room has no limit: it ends only as the NMI sends bytes, so with sending stopped and the buffer full it
;; would never end.
;; In: A = the byte
;; Also: BSO232 (KV20)
CharacterOut = $F0ED

.endscope

.scope Rs232 continued
.scope CharacterOut

;; Starts timer 1 at the bit time, free-running, with its interrupt on, and the first byte.
;; Also: BSO110 (KV20)
StartSender = $F102

.endscope
.endscope

.scope Rs232 continued

;; CHKIN's work for device 2: makes RS-232 the input, and turns the receiver on to wait for a start bit.
;;
;; With x-line handshaking and half duplex (<Command>'s bits 0 and 4), it needs DSR. If RTS is already low it is
;; done, without turning the receiver on; otherwise it waits for sending to end, drops RTS, waits for the carrier,
;; and turns the receiver on. Otherwise it turns the receiver on unless it is already receiving.
;;
;; The carrier's wait tests <DATA_TERMINAL_READY>, bit 2, DTR, which is an output that OPEN raised, so it ends at
;; once; DCD, the carrier, is bit 4.
;; In: A = the device, 2
;; Out: InputDevice = A, carry = clear
;; Errors: Status = <STATUS_NO_DSR> ORed in, with carry still clear
;; Keeps: X, Y
;; Also: CKI232 (KV20)
SelectInput = $F116

.endscope

.scope Rs232 continued
.scope SelectInput

;; Until nothing is being sent; then RTS dropped.
;; Also: CKI010 (KV20)
WaitOutputDone = $F12B

;; Until the carrier, as the code tests it.
;; Also: CKI020 (KV20)
WaitCarrier = $F138

;; CB1's interrupt on: the receiver waits for a start bit.
;; Also: CKI080 (KV20)
EnableStartBit = $F13F

;; Carry clear.
;; Also: CKI090 (KV20)
Done = $F144

;; Turns the receiver on unless it is already on, waiting or receiving.
;; Also: CKI100 (KV20)
FullDuplex = $F146

.endscope
.endscope

.scope Rs232 continued

;; CHRIN's and GETIN's work for device 2: the next byte from the input buffer, or 0 if it is empty.
;; Out: A = the byte, or 0
;; Keeps: X
;; Also: BSI232 (KV20)
CharacterIn = $F14F

.endscope

.scope Rs232 continued
.scope CharacterIn

;; A = 0.
;; Also: BSI010 (KV20)
Empty = $F15D

.endscope
.endscope

.scope Rs232 continued

;; Before the serial bus or the tape, whose timing its NMIs would upset: waits for RS-232 to finish sending and
;; receiving, then turns its start bit's interrupt off, so that no new byte is received.
;;
;; The test for no interrupts at all never passes: a 6522 reads its interrupt enable register's bit 7 as 1.
;; Keeps: A, X, Y
;; Also: RSP232 (KV20)
Pause = $F160

.endscope

.scope Rs232 continued
.scope Pause

;; Until timers 1 and 2 are idle: nothing being sent or received.
;; Also: RSPOFF (KV20)
WaitDone = $F166

;; Restores A.
;; Also: RSPOK (KV20)
Done = $F172

.endscope
.endscope

.scope Channels continued

;; The kernal's messages, one table: the code picks one by its offset from here, in Y, for <PrintControlMessage>, and
;; each one's last character has bit 7 set (<MESSAGE_END>). The first is the start of the error message, I/O ERROR #.
;; Also: MS1 (KV20)
Messages = $F174

;; SEARCHING, before the tape or the serial bus looks for a file.
;; Also: MS5 (KV20)
SearchingMessage = $F180

;; FOR, between SEARCHING and the file name.
;; Also: MS6 (KV20)
ForMessage = $F18B

;; PRESS PLAY ON TAPE, the tape's prompt for reading.
;; Also: MS7 (KV20)
PressPlayMessage = $F18F

;; PRESS RECORD & PLAY ON TAPE, the tape's prompt for writing.
;; Also: MS8 (KV20)
PressRecordMessage = $F1A2

;; LOADING, before a program is read.
;; Also: MS10 (KV20)
LoadingMessage = $F1BD

;; SAVING, before the file name, when a program is written.
;; Also: MS11 (KV20)
SavingMessage = $F1C5

;; VERIFYING, before a program is compared.
;; Also: MS21 (KV20)
VerifyingMessage = $F1CD

;; FOUND, before the name of a tape header found.
;; Also: MS17 (KV20)
FoundMessage = $F1D7

;; OK, once the tape's key is down.
;; Also: MS18 (KV20)
OkMessage = $F1DE

;; Prints the message at offset Y in <Messages>, through <KernalCharacterOut>, if <MessageMode>'s bit 7 lets the
;; kernal's control messages through (SEARCHING, LOADING and the like).
;; In: Y = the message's offset from <Messages>
;; Out: carry = clear, Y = the offset past the message, if it was printed
;; Keeps: X
;; Entry:
;;   Always = prints the message whatever <MessageMode> says (the tape's prompts and the error message come here)
;; Also: SPMSG (KV20, MTV)
PrintControlMessage = $F1E2

.endscope

.scope Channels continued
.scope PrintControlMessage

;; Prints the message at offset Y whatever <MessageMode> says, a character at a time to the one with bit 7 set.
;; Also: MSG (KV20)
Always = $F1E6

;; Carry clear.
;; Also: MSG10 (KV20)
Done = $F1F3

.endscope
.endscope

.scope Channels continued

;; <GetInputVector>'s default, GETIN: a character from the input device, without waiting for one.
;;
;; From the keyboard it is the keyboard buffer's first key, or 0 when the buffer is empty; from RS-232, the input
;; buffer's next byte, or 0 when it is empty. Every other device is read as <CharacterIn> reads it, which waits.
;; In: InputDevice = the device
;; Out: A = the character, or 0 for none, carry = clear (but see <CharacterIn> for the tape)
;; Entry:
;;   FromRs232 = RS-232's next byte, or 0, with Y kept (<CharacterIn> comes here too)
;; Also: NGETIN (KV20)
GetInput = $F1F5

.endscope

.scope Channels continued
.scope GetInput

;; Not the keyboard: RS-232 here, the other devices through <CharacterIn>.
;; Also: GN10 (KV20)
NotKeyboard = $F201

;; RS-232's next byte, or 0 when the input buffer is empty, with Y kept in <SavedX> meanwhile; carry clear.
;; Also: GN232 (KV20)
FromRs232 = $F205

.endscope
.endscope

.scope Channels continued

;; <CharacterInVector>'s default, CHRIN: the next character from the input device, waiting for it.
;;
;; From the keyboard, the first call waits, with the cursor blinking, while a line is typed and RETURN pressed; each
;; call then returns the next character of that line as the screen shows it, from where the cursor was, and RETURN
;; at its end. From the screen, the logical line is read the same way from the cursor's column, with nothing typed.
;; From the tape, it is the buffer's next byte, the file's next block being read when the buffer is used up; the 0
;; after the file's last character sets the end-of-file bit in <IoStatus>. From RS-232, the next byte that isn't 0.
;; From the serial bus, the byte <Serial::ReceiveByte> brings, or RETURN once <IoStatus> is not 0: after the last
;; byte, or an error.
;; In: InputDevice = the device
;; Out: A = the character, carry = clear
;; Errors: carry = set, A = 0, from the tape when STOP is pressed while a block is wanted
;; Keeps: X
;; Entry:
;;   NotKeyboard = any device but the keyboard, by its number in A (<GetInput> comes here for all but the keyboard
;;     and RS-232)
;;   NextTapeByte = the tape buffer's next byte, reading the next block when the buffer is used up
;;   Done = carry clear (<GetInput> comes here with an empty keyboard buffer, A = 0)
;; Also: NBASIN (KV20)
CharacterIn = $F20E

.endscope

.scope Channels continued
.scope CharacterIn

;; Any device but the keyboard, by its number in A: the screen reads the logical line from the cursor's column to
;; its last column (<GetInput> comes here for all but the keyboard and RS-232).
;; Also: BN10 (KV20)
NotKeyboard = $F21D

;; The serial bus (carry set by the compare with 3), RS-232, or the tape, which reads a character and looks at the
;; byte after it, with X kept in <SavedX>.
;; Also: BN20 (KV20)
NotScreen = $F22A

;; Puts back the byte looked at, for the next call, and returns the character with X restored; carry clear.
;; Also: JTG35 (KV20)
TapeCharacter = $F244

;; STOP while looking at the next byte: the character is dropped, and A = the 0 that came back.
;; Also: JTG36 (KV20)
TapeError = $F24A

;; Returns carry set, with X restored.
;; Also: JTG37 (KV20)
TapeReturn = $F24D

;; The tape buffer's next byte. When the buffer is used up, the file's next block is read into it and the index
;; starts again past the block's type byte; carry set and A = 0 if STOP gives that up.
;; Also: JTGET (KV20)
NextTapeByte = $F250

;; A = the byte at Y, <Tape::BufferIndex>, with zero set if it is 0; carry clear.
;; Also: JTG10 (KV20)
FromBuffer = $F260

;; The serial bus: once <IoStatus> is not 0 (the last byte has come, with EOI, or there was an error), A = RETURN,
;; and nothing more is asked for.
;; Also: BN30 (KV20)
FromSerial = $F264

;; Carry clear (<GetInput> comes here with an empty keyboard buffer, A = 0).
;; Also: BN31 (KV20)
Done = $F26A

;; Returns.
;; Also: BN32 (KV20)
Return = $F26B

;; On to <Serial::ReceiveByte>, which returns the byte.
;; Also: BN35 (KV20)
ReceiveByte = $F26C

;; RS-232: waits for a byte that isn't 0, since 0 is what an empty input buffer gives (so a real 0 is passed over).
;; Also: BN50 (KV20)
FromRs232 = $F26F

;; Returns.
;; Also: BN52 (KV20)
Rs232Done = $F279

.endscope
.endscope

.scope Channels continued

;; <CharacterOutVector>'s default, CHROUT: sends A to the output device.
;;
;; The screen prints it or carries out its control code (<ScreenOut>); the serial bus buffers it, sending the byte
;; before it (<Serial::SendByte>); the tape puts it in the tape buffer, writing the buffer as a block when it is full;
;; RS-232 puts it in the output buffer, starting the sender if it is idle (<Rs232::CharacterOut>). A is kept too,
;; except after STOP on the tape and when RS-232's sender is started, which loads A.
;; In: A = the character, OutputDevice = the device
;; Out: carry = clear
;; Errors: carry = set, A = 0, from the tape when STOP is pressed while a full buffer is written
;; Keeps: X, Y
;; Entry:
;;   ToTape = into the tape buffer, whatever the device (<Close> comes here for the end of file's 0)
;; Also: NBSOUT (KV20)
CharacterOut = $F27A

.endscope

.scope Channels continued
.scope CharacterOut

;; Not the screen: a serial device (carry set by the compare with 3) gets it through <Serial::SendByte>.
;; Also: BO10 (KV20)
NotScreen = $F285

;; RS-232, or else the tape (device 1; nothing selects the keyboard for output).
;; Also: BO20 (KV20)
NotSerial = $F28B

;; Into the tape buffer, with A, X and Y saved; the character waits in <Temporary1> (<Close> comes here for the end
;; of file's 0).
;; Also: CASOUT (KV20)
ToTape = $F290

;; Stores the character at Y, <Tape::BufferIndex>; carry clear.
;; Also: JTP10 (KV20)
Store = $F2AA

;; Restores A, X and Y; after STOP, A = 0 with carry set.
;; Also: RSTOR (KV20)
Restore = $F2AF

;; Returns.
;; Also: RSTOR1 (KV20)
Done = $F2B8

;; RS-232: <Rs232::CharacterOut>, with X kept in <SavedX> and Y in <Temporary1>; carry clear.
;; Also: BO50 (KV20)
ToRs232 = $F2B9

.endscope
.endscope

.scope Channels continued

;; <SelectInputVector>'s default, CHKIN: makes logical file X the input for CHRIN and GETIN, and the current file.
;;
;; A serial device is told to talk, with the file's secondary address; RS-232 waits as its handshake needs
;; (<Rs232::SelectInput>); the keyboard and the screen need nothing; a tape file must have been opened for reading.
;; In: X = the logical file
;; Out: InputDevice = the file's device, carry = clear
;; Errors: carry = set, A = 3 if the file is not open, 6 for a tape file being written, 5 if a serial device does not
;;   answer, the channels reset by <Error>
;; Also: NCHKIN (KV20)
SelectInput = $F2C7

.endscope

.scope Channels continued
.scope SelectInput

;; The file is open: it becomes the current file. The keyboard and the screen need nothing more.
;; Also: JX310 (KV20)
Found = $F2CF

;; The tape: the file must have been opened for reading, with secondary address 0.
;; Also: JX315 (KV20)
OnTape = $F2E3

;; <InputDevice> = A, the device; carry clear.
;; Also: JX320 (KV20)
SetDevice = $F2EC

;; The serial bus: TALK, then the secondary address, which also turns the bus around, or with none just the
;; turnaround.
;; Also: JX330 (KV20)
SerialDevice = $F2F0

;; The secondary address, through <Serial::SendTalkSecondary>.
;; Also: JX340 (KV20)
SendSecondary = $F2FE

;; A = the device again: `DEVICE NOT PRESENT` if <IoStatus>'s bit 7 says nothing answered.
;; Also: JX350 (KV20)
CheckPresent = $F301

.endscope
.endscope

.scope Channels continued

;; <SelectOutputVector>'s default, CHKOUT: makes logical file X the output for CHROUT, and the current file.
;;
;; A serial device is told to listen, with the file's secondary address; RS-232 waits as its handshake needs
;; (<Rs232::SelectOutput>); the screen needs nothing; the keyboard can't be written, and a tape file must have been
;; opened for writing.
;; In: X = the logical file
;; Out: OutputDevice = the file's device, carry = clear
;; Errors: carry = set, A = 3 if the file is not open, 7 for the keyboard or a tape file being read, 5 if a serial
;;   device does not answer, the channels reset by <Error>
;; Also: NCKOUT (KV20)
SelectOutput = $F309

.endscope

.scope Channels continued
.scope SelectOutput

;; The file is open: it becomes the current file. The keyboard can't be written.
;; Also: CK5 (KV20)
Found = $F311

;; `NOT OUTPUT FILE`: the keyboard, or a tape file opened for reading.
;; Also: CK20 (KV20)
NotOutputFile = $F318

;; The screen needs nothing; RS-232 goes to <Rs232::SelectOutput>.
;; Also: CK10 (KV20)
NotKeyboard = $F31B

;; The tape: the file must have been opened for writing, with a secondary address other than 0.
;; Also: CK15 (KV20)
OnTape = $F328

;; <OutputDevice> = A, the device; carry clear.
;; Also: CK30 (KV20)
SetDevice = $F32E

;; The serial bus: LISTEN, then the secondary address, or with none ATN released.
;;
;; The BNE after <Serial::ReleaseAtn> counts on <Via1PortA>'s other bits not all being 0, which the joystick's
;; lines, high while it is idle, see to; if they were all 0, A = 0 would be sent to the device as a byte.
;; Also: CK40 (KV20)
SerialDevice = $F332

;; The secondary address, through <Serial::SendSecondary>, which releases ATN after it.
;; Also: CK50 (KV20)
SendSecondary = $F33F

;; A = the device again: `DEVICE NOT PRESENT` if <IoStatus>'s bit 7 says nothing answered.
;; Also: CK60 (KV20)
CheckPresent = $F342

.endscope
.endscope

.scope Channels continued

;; <CloseVector>'s default, CLOSE: closes logical file A and takes it out of the file tables.
;;
;; A tape file being written gets its end-of-file 0 and its last block, and an end-of-tape header after it when it
;; was opened with secondary address 2; a serial file gets its close command (<CloseSerialFile>); RS-232 turns its
;; NMIs off and gives its buffers' pages back to the top of memory, returning as <Rs232::Open> does: carry set, A =
;; <Rs232::MEMORY_TOP_MOVED>, X and Y = the new top. A file that isn't open is no error.
;; In: A = the logical file
;; Out: carry = clear (set for RS-232, as above)
;; Errors: carry = set, A = 0, after STOP while a tape file's last block is written; the file stays in the tables
;; Entry:
;;   LastBlockWritten = a tape file's last block is written (<CloseTapePatch> comes back here, carry set after STOP)
;;   Remove = removes table entry A, moving the last entry into its place (RS-232 comes here)
;; Also: NCLOSE (KV20)
Close = $F34A

.endscope

.scope Channels continued
.scope Close

;; The file is open: it becomes the current file, and its table index goes on the stack. Then by the device: the
;; keyboard and the screen need nothing.
;; Also: JX050 (KV20)
Found = $F351

;; The input buffer's page is back, if it had one; now the output buffer's.
;; Also: CLS010 (KV20)
InputFreed = $F37F

;; Both buffers' pointers cleared, and the top of memory set to X and Y through <Rs232::Open::LowerMemoryTop>.
;; Also: CLS020 (KV20)
Deallocate = $F384

;; The tape: a file being read needs nothing; one being written gets its end-of-file 0 in the buffer, and
;; <CloseTapePatch> writes its last block.
;; Also: JX115 (KV20)
OnTape = $F38D

;; The tape file's last block is written (<CloseTapePatch> comes back here): after STOP, carry is set and <Close>
;; returns at once. A file opened with secondary address 2 gets an end-of-tape header after it. This local and
;; <Close::Return> are the ROMs' own (901486-06 and -07 alike), where their patch returns; no listing names them.
LastBlockWritten = $F39E

;; The serial bus: <CloseSerialFile>.
;; Also: JX120 (KV20)
SerialDevice = $F3AE

;; Takes the file's table index back off the stack.
;; Also: JX150 (KV20)
RemoveEntry = $F3B1

;; Removes table entry A: <OpenFileCount> goes down one, and unless the entry was the last, the last one moves into
;; its place (RS-232 comes here).
;; Also: JXRMV (KV20)
Remove = $F3B2

;; Carry clear.
;; Also: JX170 (KV20)
Done = $F3CD

;; Returns with carry as it is: <Close::LastBlockWritten> comes here with it set, after STOP at a tape file's last
;; block.
Return = $F3CE

.endscope
.endscope

.scope Channels continued

;; Clears <IoStatus> and looks logical file X up in <FileNumbers>, from the last entry down.
;; In: X = the logical file
;; Out: zero = set if found, X = its index, or $FF if not found, A = the logical file
;; Keeps: Y
;; Entry:
;;   FileInA = looks up logical file A, leaving <IoStatus> as it is (<Close> enters here)
;; Also: LOOKUP (KV20)
FindFile = $F3CF

.endscope

.scope Channels continued
.scope FindFile

;; Looks up logical file A, leaving <IoStatus> as it is (<Close> enters here).
;; Also: JLTLK (KV20)
FileInA = $F3D4

;; Each entry, from the last: zero is clear when X goes below 0.
;; Also: JX600 (KV20)
Next = $F3D6

.endscope
.endscope

.scope Channels continued

;; Makes table entry X the current file: <LogicalFile>, <Device> and <SecondaryAddress> = the entry's.
;; In: X = the entry's index
;; Out: A = the secondary address
;; Keeps: X, Y
;; Entry:
;;   Done = returns (<FindFile> ends here when the file is not found)
;; Also: JZ100 (KV20)
FetchFile = $F3DF

.endscope

.scope Channels continued
.scope FetchFile

;; Returns (<FindFile> ends here when the file is not found).
;; Also: JZ101 (KV20)
Done = $F3EE

.endscope
.endscope

.scope Channels continued

;; <CloseAllFilesVector>'s default, CLALL: forgets every open file, sending no device its close command, and falls
;; into <ResetChannels>.
;; Out: OpenFileCount = 0, OutputDevice = 3, InputDevice = 0, A = 0, X = 3
;; Keeps: Y
;; Also: NCLALL (KV20)
CloseAll = $F3EF

;; <ResetChannelsVector>'s default, CLRCHN: puts input back on the keyboard and output on the screen, first sending
;; UNLISTEN to a serial device that was the output and UNTALK to one that was the input.
;; Out: OutputDevice = 3, the screen, InputDevice = 0, the keyboard, A = 0, X = 3
;; Keeps: Y
;; Also: NCLRCH (KV20)
ResetChannels = $F3F3

.endscope

.scope Channels continued
.scope ResetChannels

;; The input device: UNTALK if it is on the serial bus.
;; Also: JX750 (KV20)
CheckInput = $F3FC

;; <OutputDevice> = 3, the screen, and <InputDevice> = 0, the keyboard.
;; Also: CLALL2 (KV20)
Defaults = $F403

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
;; The file stays in the tables when its device then fails, and STOP while a tape header is written is not reported.
;; On the tape, an end-of-tape header ends the search as STOP does, carry set with no error and A = 5; and since
;; <Tape::FindHeader> loads <VerifyFlag> back into A, STOP during the search reports `FILE NOT FOUND` when the last
;; LOAD was a VERIFY.
;; In: LogicalFile = the file's number, Device = its device, SecondaryAddress = 0-15, or $FF for none,
;;   FileName = the name, FileNameLength = its length
;; Out: carry = clear (set for RS-232: see <Rs232::Open>)
;; Errors: carry = set, A = 6 for logical file 0, 2 if the file is open, 1 if ten are, 9 if <TapeBuffer> has been
;;   taken away, 4 if the tape has no such file, 5 if a serial device does not answer, 0 after STOP on the tape
;; Also: NOPEN (KV20)
Open = $F40A

.endscope

.scope Channels continued
.scope Open

;; Not logical file 0, which is refused as `NOT INPUT FILE`: `FILE OPEN` if this one is open already.
;; Also: OP98 (KV20)
NotKeyboard = $F411

;; Not open yet: `TOO MANY FILES` if <OPEN_FILES_LIMIT> are.
;; Also: OP100 (KV20)
NotOpen = $F419

;; The new table entry, with <SECONDARY_DATA> added to the secondary address. Then by the device: the keyboard and
;; the screen are done, and a serial file gets <OpenSerialFile>.
;; Also: OP110 (KV20)
AddEntry = $F422

;; RS-232, through <Rs232::Open>, or the tape.
;; Also: OP150 (KV20)
OnTape = $F444

;; The tape: `ILLEGAL DEVICE NUMBER` if <TapeBuffer> has been taken away (moved below $0200).
;; Also: OP152 (KV20)
NotRs232 = $F44B

;; Secondary address 0 reads: PRESS PLAY ON TAPE, SEARCHING, and the file by its name, or the next header with none.
;; Also: OP155 (KV20)
Buffer = $F453

;; `FILE NOT FOUND`.
;; Also: OP160 (KV20)
NotFound = $F46C

;; No name: the next header, of any kind.
;; Also: OP170 (KV20)
AnyFile = $F46F

;; Any other secondary address writes: PRESS RECORD & PLAY ON TAPE, then a data file's header with the name.
;; Also: OP200 (KV20)
Write = $F478

;; The buffer index: at the buffer's end for a file being read, so that the first CHRIN reads a block; after the
;; block's type byte, <TAPE_DATA>, for one being written.
;; Also: OP171 (KV20)
SetBuffer = $F482

;; <Tape::BufferIndex> = A.
;; Also: OP172 (KV20)
SetIndex = $F491

;; Carry clear.
;; Also: OP175 (KV20)
Success = $F493

;; Returns.
;; Also: OP180 (KV20)
Done = $F494

.endscope
.endscope

.scope Channels continued

;; Sends a serial file's open command: LISTEN, the secondary address with <SECONDARY_OPEN>, the file name, UNLISTEN.
;; A file with no secondary address ($FF) or no name gets nothing.
;;
;; If the device does not answer, it drops its own return address and goes to <Error::DeviceNotPresent>, so its
;; caller (<Open>, <Load> or <Save>) returns with the error. The length is checked again at
;; <OpenSerialFile::SendName>, where it can't be 0.
;; In: Device = the device, SecondaryAddress = with <SECONDARY_DATA> added, FileName = the name,
;;   FileNameLength = its length
;; Out: carry = clear
;; Errors: carry = set, A = 5, DEVICE NOT PRESENT, returned from the caller's caller
;; Keeps: X
;; Also: OPENI (KV20)
OpenSerialFile = $F495

.endscope

.scope Channels continued
.scope OpenSerialFile

;; The name, if it has one.
;; Also: OP35 (KV20)
SendName = $F4B2

;; Each character, through <Serial::SendByte>.
;; Also: OP40 (KV20)
NextCharacter = $F4B8

;; UNLISTEN, which sends the last character with EOI.
;; Also: OP45 (KV20)
Unlisten = $F4C2

;; Carry clear.
;; Also: OP50 (KV20)
Done = $F4C5

.endscope
.endscope

.scope Rs232 continued

;; Opens RS-232 on the user port, device 2, for <Channels::Open>: RTS and DTR raised, the send line idle, the file
;; name's first four bytes as the settings, the bit time for the baud rate, and a 256-byte buffer each way, taken from
;; the top of memory.
;;
;; The name's bytes go to <Control> (the baud rate, word length and stop bits) and <Command> (parity, duplex and
;; handshake), as a 6551's registers have them, and to the two bytes after them, $0295-$0296: the listing's M51AJB, a
;; non-standard bit time, which this code never reads. Baud rate 0 is not handled: its branch lands on the next
;; instruction, so it takes the two bytes before <BaudRates>, and 12 to 15 read past the table's end.
;;
;; With x-line handshaking it checks DSR, but on <Via2PortB>, the keyboard's columns, rather than on <Via1PortB>,
;; where the user port's DSR is; *Mapping the VIC* calls the test erroneous and says it always passes. Were it to
;; fail, OPEN would return through <SendError> with carry clear and no buffers.
;; In: FileName = the settings, FileNameLength = how many, up to 4
;; Out: carry = set, A = <MEMORY_TOP_MOVED>, X = the new top of memory's low byte, Y = its high byte
;; Entry:
;;   LowerMemoryTop = sets the top of memory to X and Y and returns carry set with A = <MEMORY_TOP_MOVED>, which BASIC
;;     takes as the signal to use the new top (<Channels::Close> comes here to raise it again)
;; Also: OPN232 (KV20)
Open = $F4C7

.endscope

.scope Rs232 continued
.scope Open

;; Up to four bytes of the file name, into <Control> and on.
;; Also: OPN020 (KV20)
CopyParameters = $F4D9

;; <WordBits> = <CountWordBits>'s count: the word's bits plus one.
;; Also: OPN025 (KV20)
Bits = $F4E7

;; <BitTime> = twice the rate's <BaudRates> entry plus twice <START_BIT_LATENCY>: a whole bit's time, in clock
;; cycles.
;; Also: OPN010 (KV20)
BaudTime = $F4F4

;; Both buffers empty. The input buffer, if it has no page yet, gets the one below the top of memory, which
;; <Startup::MemoryTop::Read> leaves in X and Y.
;; Also: OPN050 (KV20)
ResetBuffers = $F51B

;; The output buffer, if it has no page yet, gets the one below that.
;; Also: OPN060 (KV20)
TakeOutputPage = $F533

;; Sets the top of memory to X and Y, and returns carry set with A = <MEMORY_TOP_MOVED>, which BASIC takes as the
;; signal to use the new top (<Channels::Close> comes here to raise it again).
;; Also: MEMTCF (KV20)
LowerMemoryTop = $F53C

.endscope
.endscope

.scope Channels continued

;; The jump table's LOAD: <LoadAddress> = X and Y, where a program loads when the secondary address is 0, then on
;; through <LoadVector>, falling into <LoadThroughVector>.
;; In: A = 0 to load, otherwise to verify, X = the load address's low byte, Y = its high byte
;; Also: LOADSP (KV20)
LoadToAddress = $F542

;; Goes on through <LoadVector>: to <Load>, unless a program has pointed the vector at its own code.
;; Commodore's listing names it LOAD (KV20), the name of <KernalLoad>.
LoadThroughVector = $F546

;; <LoadVector>'s default: LOAD or VERIFY of the current file from the tape or the serial bus, into memory at
;; <LoadAddress> or at the file's own address.
;;
;; With secondary address 0 a program loads at <LoadAddress>, otherwise at the address it was saved from; on the tape,
;; a fixed program (<TAPE_PROGRAM_FIXED>) always does. VERIFY compares instead of storing, and a byte that differs sets
;; <STATUS_SECOND_PASS_ERROR> in <IoStatus>. The serial bus needs a name: it reads the file on channel 0
;; (<SECONDARY_LOAD>), its address first, then the bytes until EOI, asking again for a byte that times out, and STOP
;; ends it. The tape finds the first program whose name starts with the one given, or with no name the next program,
;; and reads it as one block; read errors are left in <IoStatus>.
;;
;; On the tape, an end-of-tape header ends the search as STOP does, carry set with no error and A = 5; and since
;; <Tape::FindHeader> loads <VerifyFlag> back into A, STOP during a VERIFY's search reports `FILE NOT FOUND`.
;; In: A = 0 to load, otherwise to verify, Device = the device, SecondaryAddress = 0 to load at <LoadAddress>,
;;   LoadAddress = where to load, FileName = the name, FileNameLength = its length
;; Out: carry = clear, X = the low byte of the address after the last byte loaded, Y = its high byte
;; Errors: carry = set, A = 9 for the keyboard, the screen or RS-232, or if <TapeBuffer> has been taken away, 8 for the
;;   serial bus with no name, 4 if the file is not found, 5 if a serial device does not answer, 16 if the tape's header
;;   could not be read, 0 after STOP
;; Also: NLOAD (KV20)
Load = $F549

.endscope

.scope Channels continued
.scope Load

;; `ILLEGAL DEVICE NUMBER`: the keyboard or the screen.
;; Also: LD10 (KV20)
BadDevice = $F553

;; Not the keyboard: the screen can't load either, the tape and RS-232 go on at <Load::OnTape>, and the serial bus
;; needs a name.
;; Also: LD20 (KV20)
NotKeyboard = $F556

;; The serial bus: SEARCHING, the file opened on channel 0, TALK, and the file's first two bytes, its address; a
;; read timeout on the first is `FILE NOT FOUND`. <LoadAddressPatch> then picks where the bytes go, and prints
;; LOADING.
;; Also: LD25 (KV20)
SerialDevice = $F563

;; Each byte until EOI: the read timeout bit cleared, and STOP checked, which closes the file.
;; Also: LD40 (KV20)
NextByte = $F58A

;; A byte; one that timed out is asked for again. VERIFY compares it with memory, and sets
;; <STATUS_SECOND_PASS_ERROR> in <IoStatus> when it differs.
;; Also: LD45 (KV20)
Receive = $F598

;; Stores the byte (Y = 0, from <VerifyFlag>).
;; Also: LD50 (KV20)
Store = $F5B3

;; On to the next address.
;; Also: LD60 (KV20)
Advance = $F5B5

;; Until the byte that came with EOI: then UNTALK, and the file's close command.
;; Also: LD64 (KV20)
CheckEnd = $F5BB

;; `FILE NOT FOUND`.
;; Also: LD90 (KV20)
NotFound = $F5C7

;; RS-232 can't load: <Rs232::NoLoadOrSave> is `ILLEGAL DEVICE NUMBER`.
;; Also: LD100 (KV20)
OnTape = $F5CA

;; The tape: `ILLEGAL DEVICE NUMBER` if <TapeBuffer> has been taken away.
;; Also: LD102 (KV20)
NotRs232 = $F5D1

;; PRESS PLAY ON TAPE, then SEARCHING.
;; Also: LD104 (KV20)
Buffer = $F5D9

;; The next header, by the name if there is one: the end of the tape and STOP return (as above), and any other
;; failure is `FILE NOT FOUND`.
;; Also: LD112 (KV20)
Search = $F5E1

;; No name: the next header of any kind.
;; Also: LD150 (KV20)
AnyHeader = $F5EE

;; A header, of type X: if it could not be read, carry set with A = <STATUS_SECOND_PASS_ERROR>; a data file's is
;; passed over.
;; Also: LD170 (KV20)
HeaderFound = $F5F5

;; A fixed program, or a secondary address other than 0: <LoadAddress> = the address it was saved from, the header's
;; bytes 1 and 2.
;; Also: LD177 (KV20)
Fixed = $F604

;; A relocatable program loads at <LoadAddress>, unless the secondary address asks for its own.
;; Also: LD178 (KV20)
Relocatable = $F611

;; <EndAddress> = <LoadAddress> plus the program's length, the header's end address less its start; then LOADING or
;; VERIFYING, and the program, as one block, through <Tape::ReadBlock>.
;; Also: LD179 (KV20)
SetEnd = $F615

;; Carry clear; X and Y = the address after the last byte.
;; Also: LD180 (KV20)
Success = $F641

;; Returns.
;; Also: LD190 (KV20)
Done = $F646

.endscope
.endscope

.scope Channels continued

;; Prints SEARCHING, and FOR and the file name when there is one, if <MessageMode> lets the control messages through.
;; In: FileName = the name, FileNameLength = its length
;; Keeps: X
;; Entry:
;;   PrintName = prints the file name, if there is one, whatever <MessageMode> says (<PrintSaving> comes here)
;; Also: LUKING (KV20)
PrintSearching = $F647

.endscope

.scope Channels continued
.scope PrintSearching

;; Prints the file name, if there is one, whatever <MessageMode> says (<PrintSaving> comes here).
;; Also: OUTFN (KV20)
PrintName = $F659

;; Each character, through <KernalCharacterOut>.
;; Also: LD110 (KV20)
NextCharacter = $F65F

;; Returns.
;; Also: LD115 (KV20)
Done = $F669

.endscope
.endscope

.scope Channels continued

;; Prints LOADING, or VERIFYING when <VerifyFlag> is set, if <MessageMode> lets the control messages through.
;; In: VerifyFlag = 0 for LOAD
;; Out: carry = clear
;; Keeps: X
;; Also: LODING (KV20)
PrintLoading = $F66A

.endscope

.scope Channels continued
.scope PrintLoading

;; Prints the message in Y through <PrintControlMessage>.
;; Also: LD410 (KV20)
Print = $F672

.endscope
.endscope

.scope Channels continued

;; The jump table's SAVE: the memory from the address the zero-page pointer at A holds up to X and Y. It sets
;; <Tape::LoadAddress> and <EndAddress>, and falls into <SaveThroughVector>.
;; In: A = the zero-page address of a pointer to the first byte, X = the low byte of the address after the last byte,
;;   Y = its high byte
;; Also: SAVESP (KV20)
SaveRange = $F675

;; Goes on through <SaveVector>: to <Save>, unless a program has pointed the vector at its own code.
;; Commodore's listing names it SAVE (KV20), the name of <KernalSave>.
SaveThroughVector = $F682

;; <SaveVector>'s default: saves the memory from <Tape::LoadAddress> up to <EndAddress> as the current file, to the
;; tape or the serial bus.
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
;;   Break = STOP: closes the serial file and returns A = 0, carry set (<Load> comes here too). MTV and V20PRG spell
;;     BREAK, but not for this code.
;; Also: NSAVE (KV20)
Save = $F685

.endscope

.scope Channels continued
.scope Save

;; `ILLEGAL DEVICE NUMBER`: the keyboard or the screen.
;; Also: SV10 (KV20)
BadDevice = $F689

;; Not the keyboard: the screen can't be saved to either, the tape and RS-232 are <SaveToTape>'s, and the serial bus
;; uses channel 1 and needs a name.
;; Also: SV20 (KV20)
NotKeyboard = $F68C

;; The serial bus: the file opened, SAVING, LISTEN on channel 1, and the start address's two bytes first.
;; Also: SV25 (KV20)
SerialDevice = $F69D

;; Each byte up to <EndAddress>, with STOP checked after each.
;; Also: SV30 (KV20)
NextByte = $F6BC

;; STOP: closes the file; A = 0, carry set (<Load> comes here too). MTV and V20PRG spell BREAK, but not for this
;; code.
;; Also: BREAK (KV20)
Break = $F6CB

;; On to the next address (only a wrap to $0000 falls through).
;; Also: SV40 (KV20)
Advance = $F6D2

;; UNLISTEN, which sends the last byte with EOI, then falls into <CloseSerialFile>.
;; Also: SV50 (KV20)
Unlisten = $F6D7

.endscope
.endscope

.scope Channels continued

;; Sends a serial file's close command: LISTEN, the secondary address with <SECONDARY_CLOSE>, UNLISTEN. A file with no
;; secondary address gets nothing.
;; In: Device = the device, SecondaryAddress = with <SECONDARY_DATA> added
;; Out: carry = clear
;; Keeps: X, Y
;; Also: CLSEI (KV20)
CloseSerialFile = $F6DA

.endscope

.scope Channels continued
.scope CloseSerialFile

;; Carry clear.
;; Also: CLSEI2 (KV20)
Done = $F6EF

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
;; Also: SV100 (KV20)
SaveToTape = $F6F1

.endscope

.scope Channels continued
.scope SaveToTape

;; The tape: `ILLEGAL DEVICE NUMBER` if <TapeBuffer> has been taken away; then PRESS RECORD & PLAY ON TAPE, SAVING,
;; and the header's type in X.
;; Also: SV102 (KV20)
NotRs232 = $F6F8

;; The header, then the program; then the end-of-tape header if it is asked for.
;; Also: SV106 (KV20)
WriteHeader = $F70F

;; Carry clear.
;; Also: SV110 (KV20)
Success = $F726

;; Returns (<PrintSaving> comes here with the messages off).
;; Also: SV115 (KV20)
Done = $F727

.endscope
.endscope

.scope Channels continued

;; Prints SAVING and the file name, if <MessageMode> lets the control messages through.
;; In: FileName = the name, FileNameLength = its length
;; Keeps: X
;; Also: SAVING (KV20, MTV)
PrintSaving = $F728

.endscope

.scope Clock continued

;; Counts a jiffy on <JiffyClock>, setting the clock back to 0 at <CLOCK_WRAP>, and copies VIA 2's port A into
;; <StopKeyRow> for the STOP test: the keyboard's rows for column 3, which the keyboard scan leaves selected.
;;
;; The IRQ calls it every jiffy, and <Tape::Run> while the tape has the IRQ.
;; Commodore's listing and *Mapping the VIC* name it UDTIM (KV20, MTV), the name of <KernalTickClock>.
;; Out: A = <StopKeyRow>, X = 0
;; Keeps: Y
Tick = $F734

.endscope

.scope Clock continued
.scope Tick

;; At <CLOCK_WRAP>, back to 0: the clock, less the count, without a borrow.
;; Also: UD30 (KV20)
CheckWrap = $F740

;; Reads <Via2PortA> until two reads agree, and stores it in <StopKeyRow>.
;;
;; This is the ROMs' code (901486-06 and -07 alike). Commodore's listing jumps from here to its STOP-key patch in
;; the patch area, STPTCH (with its label ITSSET), which told STOP from SHIFT with STOP; the ROMs have no such patch
;; and store the row here themselves, and hold <Channels::CloseTapePatch> at STPTCH's address, $E4CF.
;; Also: UD60 (KV20)
ReadStopRow = $F755

.endscope
.endscope

.scope Clock continued

;; Reads the jiffy clock into A, X and Y, lowest byte first, with interrupts off so the IRQ can't count between the
;; bytes; it falls into <Clock::Set>, which stores the same bytes back and turns interrupts on.
;;
;; So it returns with interrupts on, even if they were off when it was called.
;; Commodore's listing and *Mapping the VIC* name it RDTIM (KV20, MTV), the name of <KernalReadClock>.
;; Out: A = the lowest byte, X = the middle byte, Y = the highest, interrupt = clear
Read = $F760

;; Sets the jiffy clock from A, X and Y, lowest byte first, with interrupts off meanwhile; it returns with them on.
;; Commodore's listing and *Mapping the VIC* name it SETTIM (KV20, MTV), the name of <KernalSetClock>.
;; In: A = the lowest byte, X = the middle byte, Y = the highest
;; Out: interrupt = clear
;; Keeps: A, X, Y
Set = $F767

.endscope

.scope Channels continued

;; <TestStopKeyVector>'s default, STOP: whether STOP was down at the last jiffy, from <StopKeyRow>. If it was, the
;; channels are reset (<KernalResetChannels>) and the keyboard buffer emptied.
;; Out: zero = set if STOP is down, A = <StopKeyRow> if it isn't, 0 if it is
;; Keeps: Y
;; Also: NSTOP (KV20)
TestStopKey = $F770

.endscope

.scope Channels continued
.scope TestStopKey

;; Returns.
;; Also: STOP2 (KV20)
Done = $F77D

.endscope
.endscope

.scope Channels continued

;; The kernal's errors: each entry loads its number (one of the KERNAL_ERROR_* constants) and skips the entries after
;; it with <OPCODE_BIT>, so all of them reach the same end: the channels reset (<KernalResetChannels>), I/O ERROR #
;; and the number printed if <MessageMode>'s bit 6 lets the error messages through, and A = the number with carry set.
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
Error = $F77E

.endscope

.scope Channels continued
.scope Error

;; `TOO MANY FILES`, error 1: OPEN with ten files open. <Error> itself starts here.
;; Also: ERROR1 (KV20)
TooManyFiles = $F77E

;; `FILE OPEN`, error 2: OPEN of a logical file that is open already.
;; Also: ERROR2 (KV20)
FileOpen = $F781

;; `FILE NOT OPEN`, error 3: CHKIN or CHKOUT of a logical file that isn't open.
;; Also: ERROR3 (KV20)
FileNotOpen = $F784

;; `FILE NOT FOUND`, error 4: LOAD or OPEN found no such file.
;; Also: ERROR4 (KV20)
FileNotFound = $F787

;; `DEVICE NOT PRESENT`, error 5: nothing answered on the serial bus.
;; Also: ERROR5 (KV20)
DeviceNotPresent = $F78A

;; `NOT INPUT FILE`, error 6: CHKIN of a tape file being written, or OPEN of logical file 0.
;; Also: ERROR6 (KV20)
NotInputFile = $F78D

;; `NOT OUTPUT FILE`, error 7: CHKOUT of the keyboard or of a tape file being read.
;; Also: ERROR7 (KV20)
NotOutputFile = $F790

;; `MISSING FILE NAME`, error 8: LOAD or SAVE on the serial bus with no name.
;; Also: ERROR8 (KV20)
MissingFileName = $F793

;; `ILLEGAL DEVICE NUMBER`, error 9: LOAD or SAVE on the keyboard, the screen or RS-232, or the tape with its buffer
;; taken
;; away. Every error goes on from here: the channels reset, I/O ERROR # and the number printed if the error messages
;; are on, and A = the number with carry set.
;; Also: ERROR9 (KV20)
IllegalDevice = $F796

;; A = the error number, carry set.
;; Also: EREXIT (KV20)
Return = $F7AC

.endscope
.endscope

.scope Tape continued

;; Reads blocks until a header: a program's, a fixed program's or a data file's, or the end of the tape. With messages
;; on, prints FOUND and the first 16 characters of the header's name.
;;
;; Every block is read as a load, whatever <VerifyFlag> says, and <VerifyFlag> is put back after each. Data blocks,
;; and blocks of any other type, are passed over.
;; In: TapeBuffer = the tape buffer
;; Out: carry = clear, X = the header's type (<TAPE_PROGRAM>, <TAPE_PROGRAM_FIXED> or <TAPE_DATA_HEADER>), the header in
;;   the tape buffer
;; Errors: carry = set at the end of the tape (A = <TAPE_END_OF_TAPE>) or for STOP (A = <VerifyFlag>, 0 or 1)
;; Keeps: VerifyFlag
;; Also: FAH (KV20, MTV)
FindHeader = $F7AF

.endscope

.scope Tape continued
.scope FindHeader

;; A header: X = its type; FOUND and its name, when <MessageMode> lets the control messages through.
;; Also: FAH50 (KV20)
Found = $F7CE

;; Prints the header's first 16 characters of name.
;; Also: FAH55 (KV20)
PrintName = $F7DA

;; Returns carry clear, for a header.
;; Also: FAH45 (KV20)
Success = $F7E4

;; Returns.
;; Also: FAH40 (KV20)
Done = $F7E6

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
;; Keeps: Tape::LoadAddress, Tape::LoadAddressHigh, EndAddress, EndAddressHigh
;; Also: TAPEH (KV20, MTV)
WriteHeader = $F7E7

.endscope

.scope Tape continued
.scope WriteHeader

;; Fills the buffer with spaces, from its end down to byte 1.
;; Also: BLNK2 (KV20)
Blank = $F7FE

;; Copies the file name after the addresses: <Temporary1> indexes the name, <Temporary2> the buffer.
;; Also: TH20 (KV20)
CopyName = $F822

;; Writes the buffer as a block, with the header's long leader, then puts the file's addresses back.
;; Also: TH30 (KV20)
Write = $F834

;; Returns.
;; Also: TH40 (KV20)
Done = $F84C

.endscope
.endscope

.scope Tape continued

;; Loads the tape buffer's address, and checks that there is one: a <TapeBuffer> whose high byte is 0 or 1 (in zero
;; page or the stack) means a program has taken the buffer away, and the tape routines then do nothing.
;; In: TapeBuffer = the tape buffer
;; Out: X = its low byte, Y = its high byte, carry = clear if the buffer has been taken away
;; Keeps: A
;; Also: ZZZ (KV20)
BufferAddress = $F84D

;; Sets <Tape::LoadAddress> and <EndAddress> to the tape buffer's start and its end (plus one), to read or write the
;; buffer as a block.
;; In: TapeBuffer = the tape buffer
;; Out: Tape::LoadAddress = the buffer's start, EndAddress = its end, X = its low byte, Y = its high byte
;; Also: LDAD1 (KV20, MTV)
BufferBounds = $F854

;; Reads headers until one whose name starts with the current file name: the name's characters are compared with the
;; header's first ones, so a name of no length matches the first header found.
;; In: FileName = the name, FileNameLength = its length
;; Out: carry = clear, X = the header's type, the header in the tape buffer
;; Errors: carry = set as <FindHeader> reports it: at the end of the tape or for STOP
;; Keeps: VerifyFlag
;; Also: FAF (KV20)
FindFile = $F867

.endscope

.scope Tape continued
.scope FindFile

;; Compares each character of the name: <Temporary1> indexes the name, <Temporary2> the header.
;; Also: FAF20 (KV20)
Compare = $F874

;; Returns carry clear, for the file.
;; Also: FAF30 (KV20)
Found = $F888

;; Returns.
;; Also: FAF40 (KV20)
Done = $F889

.endscope
.endscope

.scope Tape continued

;; Moves <BufferIndex> to the next byte of the tape buffer, for the channel routines' reads and writes.
;; In: BufferIndex = the byte last used
;; Out: Y = the new index, carry = set when it has reached the buffer's end, X = <TapeBuffer>'s low byte
;; Keeps: A
;; Also: JTP20 (KV20, MTV)
NextBufferByte = $F88A

;; Waits for the Datasette's PLAY: prints PRESS PLAY ON TAPE (whatever <MessageMode> says) and waits until a key is
;; down, then prints OK. Returns at once, printing nothing, when a key is already down.
;;
;; The cassette's sense line cannot tell PLAY from the other keys, so any key that closes it ends the wait.
;; Out: carry = clear
;; Errors: carry = set if STOP was pressed (A = 0, the channels reset by <KernalTestStopKey>)
;; Entry:
;;   Prompt = prints message Y (<WaitForRecord>'s) instead, and waits the same way
;; Also: CSTE1 (KV20)
WaitForPlay = $F894

.endscope

.scope Tape continued
.scope WaitForPlay

;; Prints message Y, and waits; <WaitForRecord> enters here with its own.
;; Also: CS30 (KV20)
Prompt = $F89B

;; Watches STOP and the cassette's keys; then OK.
;; Also: CS40 (KV20)
Wait = $F89E

.endscope
.endscope

.scope Tape continued

;; Checks the Datasette's keys: the cassette's sense line, VIA 1's PA6, is low while one is down. It reads the line a
;; second time before it decides, so a key must still be down.
;; Out: zero = set while a key is down, carry = clear, A = <CASSETTE_SENSE>
;; Keeps: X, Y
;; Entry:
;;   Done = returns carry clear (the prompts return through it when a key is already down)
;; Also: CS10 (KV20, MTV)
KeysDown = $F8AB

.endscope

.scope Tape continued
.scope KeysDown

;; Returns carry clear (the prompts return through it when a key is already down).
;; Also: CS25 (KV20)
Done = $F8B5

.endscope
.endscope

.scope Tape continued

;; Waits for the Datasette's RECORD and PLAY, as <WaitForPlay> does for PLAY: prints PRESS RECORD & PLAY ON TAPE and
;; waits until a key is down. The sense line cannot tell whether RECORD is down too.
;; Out: carry = clear
;; Errors: carry = set if STOP was pressed (A = 0)
;; Also: CSTE2 (KV20)
WaitForRecord = $F8B7

;; Reads a block into the tape buffer, as a load: clears <IoStatus> and <VerifyFlag>, sets the buffer's bounds and
;; falls into <ReadBlock>.
;; In: TapeBuffer = the tape buffer
;; Out: carry = clear, A = 0, the block in the tape buffer, IoStatus = the read's errors
;; Errors: carry = set if STOP was pressed (A = 0), IoStatus = the block's errors, as <ReadBlock> reports them
;; Also: RBLK (KV20, MTV)
ReadHeader = $F8C0

;; Reads a block to <Tape::LoadAddress> up to <EndAddress>, or verifies memory against it: asks for PLAY, then runs
;; <ReadInterrupt> until both copies are read (the second read through even when nothing is needed from it).
;; In: Tape::LoadAddress = where the block goes, EndAddress = its end, VerifyFlag = 1 to verify
;; Out: carry = clear, A = 0, IoStatus = the read's errors
;; Errors: carry = set if STOP was pressed (A = 0), IoStatus = <STATUS_SHORT_BLOCK>, <STATUS_LONG_BLOCK>,
;;   <STATUS_SECOND_PASS_ERROR> or <STATUS_CHECKSUM_ERROR>
;; Also: TRD (KV20)
ReadBlock = $F8C9

;; Writes the tape buffer as a block: sets its bounds and falls into <WriteBlock>.
;; In: TapeBuffer = the tape buffer
;; Out: carry = clear, A = 0
;; Errors: carry = set if STOP was pressed (A = 0)
;; Also: WBLK (KV20, MTV)
WriteBuffer = $F8E3

;; Writes <Tape::LoadAddress> up to <EndAddress> as a block, twice, with a data block's leader: asks for RECORD and
;; PLAY first.
;; In: Tape::LoadAddress = the block's start, EndAddress = its end (plus one)
;; Out: carry = clear, A = 0
;; Errors: carry = set if STOP was pressed (A = 0)
;; Entry:
;;   WithLeader = with the leader the caller has put in <ShortCountHigh> (<WriteHeader>'s is longer)
;;   Begin = with carry set, returns (<ReadBlock> comes here when STOP ended its prompt); clear, starts writing
;; Also: TWRT (KV20)
WriteBlock = $F8E6

.endscope

.scope Tape continued
.scope WriteBlock

;; With the leader the caller has put in <ShortCountHigh> (<WriteHeader>'s is longer).
;; Also: TWRT2 (KV20)
WithLeader = $F8EA

;; With carry set (STOP at the prompt), returns; <ReadBlock> comes here for that too. Otherwise starts writing:
;; timer 2's interrupts, through the leader's handler.
;; Also: TWRT3 (KV20)
Begin = $F8ED

.endscope
.endscope

.scope Tape continued

;; Runs a tape operation: takes the IRQ over (keeping the vector in <SavedIrq>), turns the motor on, and waits until
;; the handler has finished and put the vector back (<Finish>), or STOP is pressed.
;;
;; While it waits, VIA 2's timer 1 flag ticks the jiffy clock. It clears the flag by reading VIA 1's timer 1
;; (<Via1Timer1>), not VIA 2's that it tested, so the clock may be ticked on every pass while VIA 2's flag stays set,
;; as it can while writing. It compares only the vector's high byte, which the tape's handlers ($F98E-$FCA8) never
;; share with the kernal's IRQ, $EABF.
;; In: A = the VIA 2 interrupts to turn on, X = the handler (<READ_HANDLER> or <LEADER_HANDLER>),
;;   interrupt = set (masked)
;; Out: carry = clear, A = 0
;; Errors: carry = set if STOP was pressed (A = 0)
;; Also: TAPE (KV20, MTV)
Run = $F8F4

.endscope

.scope Tape continued
.scope Run

;; A delay while the motor comes up to speed.
;; Also: TP32 (KV20)
Delay = $F923

;; The delay's inner loop.
;; Also: TP35 (KV20)
DelayInner = $F925

;; Waits until the IRQ vector is back, watching STOP and keeping the jiffy clock.
;; Also: TP40 (KV20)
WaitDone = $F92F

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
;; Also: TSTOP (KV20, MTV)
CheckStop = $F94B

.endscope

.scope Tape continued
.scope CheckStop

;; Marks <SavedIrq> as holding no vector (its high byte 0); A = 0, carry as it was. <Run> and <WriteBlock> return
;; through it.
;; Also: STOP3 (KV20)
ReleaseIrq = $F957

;; Returns.
;; Also: STOP4 (KV20)
Done = $F95C

.endscope
.endscope

.scope Tape continued

;; Sets VIA 2's timer 1 to run out when the next bit (or the marker's end) is overdue: (X + 5 times
;; <TimeCorrection>) times 4 cycles after <ReadInterrupt> started timer 2 again, just after the edge. It works from
;; timer 2's count: timer 2 started from $FFFF, so its count plus the time is the time left.
;;
;; It ends with interrupts on, so the rest of the handler that called it can itself be interrupted.
;; In: X = the time, in units of 4 cycles, TimeCorrection = the correction for the tape's speed (signed)
;; Out: interrupt = clear (enabled)
;; Keeps: Y
;; Also: STT1 (KV20, MTV)
SetTimeout = $F95D

.endscope

.scope Tape continued
.scope SetTimeout

;; Times four: A and <Temporary> are the time in cycles, high and low.
;; Also: STT2 (KV20)
Scale = $F972

;; Waits while timer 2's low byte is about to roll over, so that its high byte read next goes with it; then timer 1
;; = timer 2's count plus the time.
;; Also: STT3 (KV20)
WaitTimer = $F979

.endscope
.endscope

.scope Tape continued

;; The IRQ handler while reading: times each pulse on VIA 2's timer 2, classifies it as noise, a short, a long or a
;; marker, pairs the pulses into bits and the bits into bytes, and hands each byte to the byte handler (from
;; <HandleByte at ReadInterrupt::HandleByte>), which follows the block's countdown, stores or verifies its data, and
;; checks it.
;;
;; The first byte of a block (the countdown) is found by block sync, <SYNC_SHORTS> short pulses from a leader, then
;; byte sync, the first marker after it. The first copy's bad bytes are logged in <BadBytes>, and only they are taken
;; from the second copy. Errors go to <IoStatus>. When the block is done, <Finish> puts the IRQ vector back, which ends
;; <Run>'s wait.
;;
;; It runs from the kernal's IRQ entry, which has pushed A, X and Y, while <IrqVector> points here, and
;; <Interrupts::NmiHandler::Return> ends it, pulling them back. Its low byte's subtraction from timer 2 uses whatever
;; carry the interrupted code left, so a length can be one count off.
;; Also: READ (KV20, MTV)
ReadInterrupt = $F98E

.endscope

.scope Tape continued
.scope ReadInterrupt

;; Classifies the pulse by its length: a short (X = 0), a long (X = 1), or a marker, against limits that each add
;; <TimeCorrection> once more. After the parity bit, any pulse is taken as a marker.
;; Also: RJDJ (KV20)
ClassifyPulse = $F9C3

;; On to <LongLong>, out of a branch's reach.
;; Also: JRAD2 (KV20)
ToLongLong = $F9E2

;; A pulse longer than a marker: once byte sync is found, the byte's <ReadError> is set.
;; Also: SRER (KV20)
SetError = $F9E5

;; A short pulse: <ZeroesCount> up.
;; Also: RADX2 (KV20)
Short = $F9ED

;; A long pulse: <ZeroesCount> down.
;; Also: RADL (KV20)
One = $F9F1

;; Adds the pulse's distance from its ideal (its limit less <IDEAL_MARGIN>) to <TimingAdjust>, and moves to the
;; dipole's other pulse. After the first, keeps its kind in <FirstPulse>.
;; Also: RAD5 (KV20)
Servo = $F9F3

;; Once byte sync is found, checks whether timer 1 has run out, the bit's time up. Then the bit ends with what came,
;; X as its second pulse (a pulse out of range has set <ReadError>); after the parity bit, on to <LongLong>, for the
;; marker.
;; Also: RDBK (KV20)
CheckTimer = $FA06

;; After the parity bit: timer 1 set for the marker, and the parity, over the nine bits' second pulses, must come to
;; 0, or the byte's <ReadError> is set.
;; Also: RADP (KV20)
CheckParity = $FA19

;; Returns from the interrupt.
;; Also: RADBK (KV20)
Return = $FA22

;; The dipole's second pulse: moves <TimeCorrection> one step by <TimingAdjust>'s sign, down for pulses that came
;; short, up for long ones.
;; Also: RAD3 (KV20)
SecondHalf = $FA25

;; The pulses came long: each limit later.
;; Also: ROUT2 (KV20)
Slower = $FA2E

;; Compares the dipole's two pulses. Unlike, they are a data bit. Two longs are an error; two shorts are a leader's,
;; and once <ZeroesCount> has counted <SYNC_SHORTS> more short pulses than long (about 8 dipoles), they set
;; <BlockSync>.
;; Also: ROUT1 (KV20)
CompareHalves = $FA30

;; A data bit: the second pulse added to the parity; once byte sync is found, the first pulse's kind (the bit's
;; value) shifted into <ByteBuffer>, and timer 1 set for the next bit. The ninth is the parity bit.
;; Also: RAD4 (KV20)
DataBit = $FA47

;; A marker-length pulse: with block sync but not yet byte sync, the marker that starts the block; otherwise see
;; <EndOfByte>.
;; Also: RAD2 (KV20)
LongLong = $FA60

;; Within a byte's bits, a marker-length pulse is taken as a long; after the parity bit, it is the next byte's
;; marker. (On the way to <One>, A holds <BitCount>, not a limit, so <Servo> adds a wrong distance to
;; <TimingAdjust>.)
;; Also: RAD2Y (KV20)
EndOfByte = $FA68

;; A marker: timer 1 set from its length, and the next edge (the marker's long) finishes the byte. The first marker
;; after a leader is byte sync: timer 1's interrupt goes on, and the nothing read before it is marked bad.
;; Also: RAD2X (KV20)
ByteMarker = $FA6C

;; Keeps <BlockSync> in <BlockSyncSaved> for the byte handler. Block sync while synchronized is the next leader, the
;; block's end: byte sync is dropped, and timer 1's interrupt goes off.
;; Also: RADQ2 (KV20)
PassByte = $FA91

;; Hands the byte just read on: <OutputCharacter> = it, <ByteErrors> = its errors and short pulses counted.
;; Also: RADK (KV20)
HandBack = $FAA0

;; Returns; the byte is handled at the marker's next edge.
;; Also: RDBK2 (KV20)
ReturnFromMarker = $FAAA

;; The edge after a marker: a new byte begins, timer 1 is set for its first bit, and the byte handed on is handled.
;; While copies are left, <CopiesLeft> follows <BlockCount>.
;; Also: RADJ (KV20)
FinishByte = $FAAD

;; The byte handler, by <ReadMode>: passing over bytes until a leader (<READ_IGNORE>), loading (<READ_LOADING>),
;; counting the countdown down (a count), or waiting for the countdown (0).
;;
;; Passing over: a leader means a countdown comes next. Without one, after the first copy (<BlockCount> 1), the
;; bytes go on past the block's end: <STATUS_LONG_BLOCK>.
;; Also: RD15 (KV20)
HandleByte = $FABD

;; A leader: waits for the countdown.
;; Also: RD12 (KV20)
WaitForSync = $FAD3

;; Returns from the interrupt.
;; Also: RD10 (KV20)
Exit = $FAD7

;; Not passing over: loading, counting down, or waiting for the countdown. A good byte while waiting is the
;; countdown's first; its bit 7 says which copy it is, against <CopiesLeft> (even for the first copy, odd for the
;; second).
;; Also: RD20 (KV20)
Mode = $FADA

;; Carry set here is the wrong copy, passed over; the right one's count goes into <ReadMode>.
;; Also: RD22 (KV20)
CheckBlock = $FAF0

;; Counts the countdown down (its later bytes are not checked); at its end, loading begins, at <Tape::LoadAddress>.
;; Also: RD200 (KV20)
Countdown = $FAF6

;; Not the copy wanted: passes over bytes until the next leader.
;; Also: RD40 (KV20)
IgnoreBytes = $FB07

;; While loading, a leader in the data means the block ended early, <STATUS_SHORT_BLOCK>, and the next countdown is
;; waited for.
;; Also: RD60 (KV20)
Loading = $FB0D

;; At <EndAddress>, the block is done (the byte is its checksum). Otherwise, on the first copy, a verify that finds
;; memory different marks the byte bad.
;; Also: RD70 (KV20)
CheckEnd = $FB1B

;; The first copy: a bad byte's address is logged in <BadBytes>, while the log has room (<BAD_BYTES_LIMIT>); a bad
;; byte past it is <STATUS_SECOND_PASS_ERROR> at once, and is not stored. A logged byte is stored all the same.
;; Also: RD80 (KV20)
LogError = $FB38

;; The second copy: only the next logged address is taken again; verifying, it is compared with memory instead.
;; Also: RD58 (KV20)
SecondPass = $FB55

;; A byte the second copy also got wrong is a second pass error; a good one is stored.
;; Also: RD52 (KV20)
CheckRetry = $FB7C

;; <IoStatus> gets <STATUS_SECOND_PASS_ERROR>.
;; Also: RD55 (KV20)
SecondPassError = $FB80

;; Stores the byte at <StartAddress>, unless verifying.
;; Also: RD59 (KV20)
StoreByte = $FB87

;; On to the next address; only an address that wraps to $0000 falls into the block's end.
;; Also: RD90 (KV20)
Advance = $FB90

;; The block's end: passes over bytes until the next leader.
;; Also: RD160 (KV20)
BlockEnd = $FB95

;; <ReadMode> = A; one copy fewer in <BlockCount> (not below 0).
;; Also: RD161 (KV20)
SetMode = $FB97

;; A copy fewer left in <CopiesLeft>; with none, the read is done. With no bad bytes on the first copy, <BlockCount>
;; goes to 0: the second copy is still read through, but nothing is taken from it.
;; Also: RD167 (KV20)
NextPass = $FBA0

;; Both copies read: <Finish> stops the tape and puts the IRQ vector back, and the checksum is worked out over
;; memory.
;; Also: RD175 (KV20)
AllRead = $FBAC

;; The exclusive or of every byte in memory from <Tape::LoadAddress> to <EndAddress>, against the block's checksum,
;; the last byte read; a difference is <STATUS_CHECKSUM_ERROR>. Verifying, memory was not loaded, so this checks it.
;; MTV spells VPRTY.
;; Also: VPRTY (KV20)
Checksum = $FBB6

;; On to the interrupt's end.
;; Also: RD180 (KV20)
ToReturn = $FBCF

.endscope
.endscope

.scope Tape continued

;; Points <StartAddress> back at the block's start, <Tape::LoadAddress>.
;; In: Tape::LoadAddress = the block's start
;; Out: StartAddress = it, A = its low byte
;; Keeps: X, Y
;; Also: RD300 (KV20, MTV)
ResetAddress = $FBD2

;; Clears the counters for a new byte: 8 bits to come, the first pulse of a dipole, no error, even parity and no
;; pulses counted. Writing, <ReadError> and <ZeroesCount> are <MarkerLongWritten> and <MarkerOneWritten>, so it clears
;; those too.
;; Out: A = 0, zero = set, BitCount = 8, Dipole = 0, ReadError = 0, Parity = 0, ZeroesCount = 0
;; Keeps: X, Y
;; Also: NEWCH (KV20, MTV)
NewByte = $FBDB

;; Writes half a pulse: starts timer 2, whose interrupt ends the half, and toggles the cassette's write line. The half
;; is a short's or a long's by <OutputCharacter>'s bit 0 (0 short, 1 long). The line starts low, so it is low again
;; when a pulse is done.
;; In: OutputCharacter = the bit in bit 0
;; Out: zero = set when the line went low (the pulse is done), A = the line's bit, X = 0
;; Keeps: Y
;; Entry:
;;   Long = a long's half, whatever the bit
;;   Time = a half of A counts
;;   TimeHigh = a half of X times 256 plus A counts; X is kept
;; Also: WRITE (KV20, MTV)
WritePulse = $FBEA

.endscope

.scope Tape continued
.scope WritePulse

;; A long's half, whatever the bit.
;; Also: WRTW (KV20)
Long = $FBF1

;; A half of A counts.
;; Also: WRT1 (KV20)
Time = $FBF3

;; A half of X times 256 plus A counts.
;; Also: WRTX (KV20)
TimeHigh = $FBF5

.endscope
.endscope

.scope Tape continued

;; The IRQ handler while writing a block's bytes, at each half pulse's end. Each byte is a marker and a long, then its
;; eight bits from bit 0 and a parity bit that makes the number of 1s odd, each bit a dipole of two pulses, the second
;; the complement of the first. The countdown comes first, then the data, then the checksum.
;;
;; The routine's first part, which <DataByte at WriteData::DataByte> comes to past the checksum, marks the block's
;; end in <StartAddressHigh>'s bit 7: the next marker is the last, and the trailer follows it. It runs from the
;; kernal's IRQ entry, which has pushed A, X and Y, while <IrqVector> points at <Interrupt at WriteData::Interrupt>,
;; and each path ends through <Interrupts::NmiHandler::Return>, pulling them back.
;; Entry:
;;   Interrupt = the vector's target: the marker's halves, then the bits'
;;   NextByte = starts a copy's next byte, from the countdown while it lasts (<WriteLeader> comes here, with
;;     <SyncCountdown> set, when a leader ends)
;;   ToReturn = ends the interrupt (<WriteLeader> and <AllWritten> come here)
;; Also: WRTL3 (KV20)
WriteData = $FC06

.endscope

.scope Tape continued
.scope WriteData

;; The vector's target: the marker's halves first, then the long's, then the bits'. Past the block's end, the
;; marker's second half goes on to <BlockDone>.
;; Also: WRTN (KV20)
Interrupt = $FC0B

;; The long after the marker.
;; Also: WRTN1 (KV20)
NotLong = $FC21

;; A bit: its dipole's two pulses, the second with <OutputCharacter>'s bit 0 turned over, which is added to the
;; parity.
;; Also: WRTN2 (KV20)
DataBit = $FC2E

;; Returns from the interrupt.
;; Also: WRT3 (KV20)
Return = $FC47

;; The next bit; after the eighth the parity bit, and after that a new byte.
;; Also: WRT2 (KV20)
NextBit = $FC4A

;; A new byte: from the countdown while it lasts (clearing the checksum), then the data. Interrupts go back on.
;; Also: WRTS (KV20)
NextByte = $FC54

;; A countdown byte, 9 to 1, with <FIRST_COPY> set on the first copy.
;; Also: WRT61 (KV20)
CountByte = $FC6A

;; At <EndAddress>, the checksum is next, marked by one past <StartAddressHigh>; past it, the block's end.
;; Also: WRT6 (KV20)
DataByte = $FC6E

;; The next data byte, added to the checksum. Only an address that wraps to $0000 falls into <ParityBit>.
;; Also: WRT7 (KV20)
FetchByte = $FC7D

;; The parity bit: 1 when the byte's 1s are even, so that they come out odd.
;; Also: WRT4 (KV20)
ParityBit = $FC8C

;; On to the interrupt's end.
;; Also: WRTBK (KV20)
ToReturn = $FC92

;; A copy is written. After the last, the motor goes off first, so the last trailer goes out as the tape stops.
;; Also: WRNC (KV20)
BlockDone = $FC95

;; The trailer: <TRAILER_LENGTH> short pulses through <WriteLeader>.
;; Also: WREND (KV20)
Trailer = $FC9C

.endscope
.endscope

.scope Tape continued

;; The IRQ handler while writing a leader or a trailer of short pulses, counted in <ShortCountLow> and
;; <ShortCountHigh>. At its end, the data's handler takes over with a new countdown, or after the last copy's trailer
;; <AllWritten> ends the operation.
;;
;; <ShortCountLow> is not set for a leader, so its first count runs from what the byte holds (0 after a tape
;; operation, so 256). It runs from the kernal's IRQ entry, as <WriteData> does.
;; Also: WRTZ (KV20, MTV)
WriteLeader = $FCA8

;; Ends a tape operation: the motor off, VIA 2's interrupts and timers back as the jiffy interrupt has them, the
;; write line low, and the IRQ vector put back from <SavedIrq> if it holds one. Interrupts are masked meanwhile, and
;; the status register is put back.
;; In: SavedIrq = the vector to put back, or a high byte of 0 for none
;; Out: IrqVector = the vector kept in <SavedIrq>, if any
;; Keeps: X, Y, P
;; Also: TNIF (KV20, MTV)
Finish = $FCCF

.endscope

.scope Tape continued
.scope Finish

;; Puts the status register back and returns.
;; Also: TNIQ (KV20)
Done = $FCF4

.endscope
.endscope

.scope Tape continued

;; The last trailer is written: <Finish>es the operation, then ends the interrupt. <WriteLeader> comes here after the
;; last copy, though it sits after <Finish> in the ROM.
;; Also: STKY (KV20)
AllWritten = $FCF6

;; Points <IrqVector> at the tape's handler X names in <InterruptHandlers>: <LEADER_HANDLER>, <DATA_HANDLER>, 12 for
;; the kernal's own IRQ, or <READ_HANDLER>.
;; In: X = the handler's number
;; Out: IrqVector = the handler, A = its high byte, zero = clear
;; Keeps: X, Y
;; Also: BSIV (KV20)
SetIrqVector = $FCFB

;; Turns the cassette motor off: VIA 1's CA2 held high.
;; Out: A = VIA 1's peripheral control
;; Keeps: X, Y
;; Also: TNOF (KV20)
MotorOff = $FD08

;; Compares <StartAddress> with <EndAddress>: SAVE and the tape's read and write use it to find the end of a block.
;; In: StartAddress = the address reached, EndAddress = the end
;; Out: carry = set when <StartAddress> has reached <EndAddress>, zero = set when the high bytes' difference is 0
;;   (at the end itself, clear past it)
;; Keeps: X, Y
;; Also: CMPSTE (KV20)
CompareAddresses = $FD11

;; Moves <StartAddress> up one.
;; In: StartAddress = the address
;; Out: StartAddress = the next, zero = set only when it wrapped to $0000
;; Keeps: A, X, Y, carry
;; Also: INCSAL (KV20)
NextAddress = $FD1B

.endscope

.scope Tape continued
.scope NextAddress

;; Returns.
;; Also: INCR (KV20)
Done = $FD21

.endscope
.endscope

.scope Startup continued

;; The processor's reset vector's target: starts an auto-start cartridge, or else the VIC-20 itself and BASIC.
;;
;; The stack is emptied, interrupts are held off and binary arithmetic is set. A cartridge whose signature
;; <FindCartridge> finds is started at once through <CartridgeColdStart>, with nothing else set up: it must call
;; <TestMemory>, <RestoreVectors>, <InitializeIo> and <Editor::Initialize> itself. Otherwise those four run here, then
;; interrupts are let in and BASIC starts cold through <BasicColdStart>. Neither returns.
;; Also: START (KV20, MTV)
Reset = $FD22

.endscope

.scope Startup continued
.scope Reset

;; No cartridge: the VIC-20's own start-up, at $FD2F (64815), which a program can jump to to start again without the
;; cartridge test.
;; Also: START1 (KV20)
NoCartridge = $FD2F

.endscope
.endscope

.scope Startup continued

;; Tells whether an auto-start cartridge is in block 5: zero set when the five bytes at <CartridgeSignatureArea>
;; are <CartridgeSignature>'s.
;;
;; <Reset> asks at start-up, and the NMI handler when the RESTORE key is pressed.
;; Out: zero = set when the signature is there, X = 0 then, or else the place (5 to 1) of the first byte that
;;   differs, counting from the last
;; Keeps: Y
;; Also: A0INT (KV20)
FindCartridge = $FD3F

.endscope

.scope Startup continued
.scope FindCartridge

;; Compares each byte, from the last.
;; Also: A0IN1 (KV20)
Next = $FD41

;; Returns: zero set if every byte matched, clear at the first that differs.
;; Also: A0IN2 (KV20)
Done = $FD4C

.endscope
.endscope

.scope Startup continued

;; The signature of an auto-start cartridge, at $A004 after its two start addresses: A0, then CBM with each letter's
;; high bit set ($41 $30 $C3 $C2 $CD).
;; Also: TBLA0R (KV20)
CartridgeSignature = $FD4D

;; RESTOR's target: puts every RAM vector back to the kernal's own routine, from <DefaultVectors>, falling into
;; <RestoreVectors::Copy> with carry clear.
;;
;; Start-up comes here, and so do STOP-RESTORE and BRK before BASIC's warm start.
;; Commodore's listing and *Mapping the VIC* name it RESTOR (KV20, MTV), the name of <KernalRestoreVectors>.
;; Out: IrqVector..SaveVector+1 = <DefaultVectors>
;; Entry:
;;   Copy = VECTOR's target: with carry set, reads the 16 RAM vectors into the 32 bytes at X/Y; with carry clear,
;;     sets them from those bytes.
RestoreVectors = $FD52

.endscope

.scope Startup continued
.scope RestoreVectors

;; VECTOR's target: copies the 16 RAM vectors, <IrqVector> to <SaveVector>, to or from the 32 bytes at X/Y.
;;
;; With carry set the vectors are read into the bytes at X/Y, and written back to themselves unchanged; with carry
;; clear the bytes at X/Y are written into the vectors, and back to themselves. A program changes a vector by
;; reading them all, changing its copy, and setting them all from it. Interrupts are not held off: with them on, an
;; IRQ that comes between the writes of <IrqVector>'s two bytes goes through a vector half changed.
;; Commodore's listing and *Mapping the VIC* name it VECTOR (KV20, MTV), the name of <KernalCopyVectors>.
;; In: carry = set to read the vectors, clear to set them, X/Y = the address of the 32 bytes
;; Keeps: X, carry
Copy = $FD57

;; Each byte, from the last: from the RAM vectors with carry set, from the bytes at X/Y with carry clear.
;; Also: MOVOS1 (KV20)
Next = $FD5D

;; Stores the byte both at X/Y and in the RAM vectors.
;; Also: MOVOS2 (KV20)
Store = $FD64

.endscope
.endscope

.scope Startup continued

;; The RAM vectors' defaults, in their order from <IrqVector> to <SaveVector>: the jiffy interrupt, BRK, the NMI, the
;; channel routines, BRK's again for the 14th vector at $032E, which the kernal does not use, then LOAD and SAVE.
;; Also: VECTSS (KV20)
DefaultVectors = $FD6D

;; Clears the system's pages and tests the RAM, to place BASIC's RAM and the screen.
;;
;; Pages 0, 2 and 3 are cleared, the RAM vectors with them (<RestoreVectors> sets those next), and <TapeBuffer> is
;; pointed at the tape buffer. The test then tries each byte from $0401 up with <TestByte>: the first that holds is
;; the bottom of BASIC's RAM, and the first after it that fails is the top. If RAM ends below $2100, the VIC-20 has
;; only its own 4K (and perhaps 3K at $0400): the screen is at $1E00 and BASIC's RAM ends there. If RAM goes on past
;; $2100, there is RAM in block 1: the screen moves to $1000, BASIC's RAM starts at $1200 whatever is below, and it
;; ends at the top found. If the lowest RAM is at $1100 or above, or RAM ends below $2000, the VIC-20's own RAM has
;; failed: the routine sets the VIC up and hangs, with no message.
;; Out: MemoryStart = the bottom of BASIC's RAM, MemoryEnd = its top, plus one, ScreenPage = the screen's page,
;;   TapeBuffer = the tape buffer's address
;; Also: RAMTAS (KV20)
TestMemory = $FD8D

.endscope

.scope Startup continued
.scope TestMemory

;; Zeroes pages 0, 2 and 3.
;; Also: RAMTZ0 (KV20)
ClearPages = $FD90

;; The next byte.
;; Also: RAMTZ1 (KV20)
NextAddress = $FDAF

;; Tests the byte, then goes on by what is sought: the bottom while <SavedX> is 0, the top after.
;; Also: RAMTZ2 (KV20)
Check = $FDB5

;; Sets <MemoryEnd> from X/Y: $1E00, or the first byte that failed.
;; Also: RAMTZ3 (KV20)
SetTop = $FDCF

;; RAM in block 1: the screen at $1000, BASIC from $1200, and its top as found.
;; Also: RAMTZ4 (KV20)
ScreenAtBottom = $FDD2

;; Seeking the bottom: on until a byte holds. Its page is <MemoryStart>'s, and goes in <SavedX> too, so that the top
;; is sought next.
;; Also: RAMTZ5 (KV20)
SeekingBottom = $FDDE

;; The VIC-20's own RAM failed: loads the VIC's registers, again and again, and never returns.
;; Also: BADRAM (KV20)
NoSystemRam = $FDEB

.endscope
.endscope

.scope Tape continued

;; The interrupt routines the tape points <IrqVector> at, as <SetIrqVector> picks them by X: <WriteLeader> for a
;; leader or trailer, <WriteData::Interrupt> for a block's bytes, <Interrupts::Jiffy> again at the end, and
;; <ReadInterrupt> for reading.
;; Also: BSIT (KV20)
InterruptHandlers = $FDF1

.endscope

.scope Startup continued

;; Sets both VIAs up for the VIC-20's devices, and starts the jiffy interrupt.
;;
;; Every interrupt source is turned off first. Both VIAs' timer 1 is set free-running and timer 2 one-shot, and the
;; handshake lines as <VIA1_PERIPHERAL_SETUP> and <VIA2_PERIPHERAL_SETUP> say. VIA 1's port B (the user port) and VIA
;; 2's port A (the keyboard's rows) are inputs, VIA 2's port B (the columns) outputs, and VIA 1's port A all inputs
;; but the serial bus's ATN, which is released. The bus's CLK is released and then pulled again, as the listing has
;; it; the RESTORE key's NMI is turned on; and <InitializeIo::StartJiffyTimer> follows.
;; Keeps: Y
;; Entry:
;;   StartJiffyTimer = turns VIA 2's timer 1 interrupt on and starts it at 60 a second (the tape routines come here
;;     when they finish)
;; Also: IOINIT (KV20)
InitializeIo = $FDF9

.endscope

.scope Startup continued
.scope InitializeIo

;; Turns VIA 2's timer 1 interrupt on and starts the timer at 60 a second, with <JIFFY_TIMER_COUNT> (the tape
;; routines come here when they finish).
;; Keeps: X, Y
;; Also: IOKEYS (KV20)
StartJiffyTimer = $FE39

.endscope
.endscope

.scope Channels continued

;; SETNAM's target: sets the file name for the next OPEN, LOAD or SAVE.
;; Commodore's listing and *Mapping the VIC* name it SETNAM (KV20, MTV), the name of <KernalSetFileName>.
;; In: A = the name's length, 0 for none, X/Y = its address
;; Out: FileNameLength = A, FileName = X/Y
;; Keeps: A, X, Y
SetFileName = $FE49

;; SETLFS's target: sets the logical file number, the device and the secondary address for the next OPEN, LOAD or
;; SAVE.
;; Commodore's listing and *Mapping the VIC* name it SETLFS (KV20, MTV), the name of <KernalSetFile>.
;; In: A = the logical file number, X = the device, Y = the secondary address, $FF for none
;; Out: LogicalFile = A, Device = X, SecondaryAddress = Y
;; Keeps: A, X, Y
SetFile = $FE50

;; READST's target: returns the status of the last input or output, <IoStatus>, or for device 2 RS-232's.
;;
;; For RS-232 it clears <Rs232::Status>, but loads 0 over the status before it returns, so it always returns 0 for
;; device 2 (901486-06 and -07 alike): a program reads <Rs232::Status> itself instead. <IoStatus> is not cleared.
;; In: Device = the current device
;; Out: A = <IoStatus>, or 0 for device 2, zero = set when A is 0, negative = A's bit 7
;; Keeps: X, Y
;; Entry:
;;   SetMessages = SETMSG's target: sets <MessageMode> from A, then returns <IoStatus> in A
;;   SetStatus = adds A's bits to <IoStatus> and returns the result in A: how the serial bus, the tape and LOAD report
;;     what went wrong
;; Also: READSS (KV20)
ReadStatus = $FE57

.endscope

.scope Channels continued
.scope ReadStatus

;; SETMSG's target: sets which messages the kernal prints, and falls into <ReadStatus::ReadIoStatus>.
;; Commodore's listing and *Mapping the VIC* name it SETMSG (KV20, MTV), the name of <KernalSetMessages>.
;; In: A = the messages: bit 7 the control messages, bit 6 the error messages
;; Out: MessageMode = A, A = <IoStatus>
;; Keeps: X, Y
SetMessages = $FE66

;; Returns <IoStatus> in A, through <ReadStatus::SetStatus> with its own bits.
;; Commodore's listing and *Mapping the VIC* name it READST (KV20, MTV), the name of <KernalReadStatus>.
;; Out: A = <IoStatus>
;; Keeps: X, Y
ReadIoStatus = $FE68

;; Adds A's bits to <IoStatus>: the serial bus, the tape and LOAD report what went wrong here, with the STATUS_*
;; bits.
;; In: A = the bits to add
;; Out: IoStatus = IoStatus or A, A = IoStatus
;; Keeps: X, Y
;; Also: UDST (KV20)
SetStatus = $FE6A

.endscope
.endscope

.scope Serial continued

;; SETTMO's target: stores A in <Serial::TimeoutFlag>, the PET's IEEE-488 timeout switch, which the VIC-20's serial
;; routines never read.
;; Commodore's listing and *Mapping the VIC* name it SETTMO (KV20, MTV), the name of <KernalSetTimeout>.
;; In: A = the switch
;; Keeps: A, X, Y
SetTimeout = $FE6F

.endscope

.scope Startup continued

;; MEMTOP's target: reads or sets the top of BASIC's RAM, <MemoryEnd>.
;; Commodore's listing and *Mapping the VIC* name it MEMTOP (KV20, MTV), the name of <KernalMemoryTop>.
;; In: carry = set to read, clear to set, X/Y = the new top, to set it
;; Out: X/Y = <MemoryEnd>
;; Keeps: A, carry
;; Entry:
;;   Read = reads <MemoryEnd> into X/Y, and stores it back (OPEN and CLOSE use it for RS-232's buffers)
;;   SetTop = sets <MemoryEnd> from X/Y (the RAM test and OPEN use it)
MemoryTop = $FE73

.endscope

.scope Startup continued
.scope MemoryTop

;; Reads <MemoryEnd> into X/Y, falling into <MemoryTop::SetTop>, which stores it back (OPEN and CLOSE use it for
;; RS-232's buffers).
;; Out: X/Y = <MemoryEnd>
;; Keeps: A, carry
;; Also: GETTOP (KV20)
Read = $FE75

;; Sets <MemoryEnd> from X/Y.
;; In: X/Y = the top of BASIC's RAM, plus one
;; Out: MemoryEnd = X/Y
;; Keeps: A, X, Y, carry
;; Also: SETTOP (KV20)
SetTop = $FE7B

.endscope
.endscope

.scope Startup continued

;; MEMBOT's target: reads or sets the bottom of BASIC's RAM, <MemoryStart>.
;; Commodore's listing and *Mapping the VIC* name it MEMBOT (KV20, MTV), the name of <KernalMemoryBottom>.
;; In: carry = set to read, clear to set, X/Y = the new bottom, to set it
;; Out: X/Y = <MemoryStart>
;; Keeps: A, carry
MemoryBottom = $FE82

.endscope

.scope Startup continued
.scope MemoryBottom

;; Sets <MemoryStart> from X/Y.
;; Also: SETBOT (KV20)
SetBottom = $FE8A

.endscope
.endscope

.scope Startup continued

;; Tells whether the byte at (<Pointer>),Y is RAM: it must hold <TEST_PATTERN>, $55, and then $AA. The byte's own
;; value is put back either way.
;; In: Pointer = the address, less Y, Y = the index (0 from the RAM test)
;; Out: carry = set if the byte is RAM, A = X = the byte's value, zero and negative = from it
;; Keeps: Y
;; Also: CHKMEM (KV20)
TestByte = $FE91

.endscope

.scope Startup continued
.scope TestByte

;; Not RAM: carry clear. Both paths then put the byte's value back.
;; Also: NOMEM (KV20)
NoRam = $FEA4

.endscope
.endscope

.scope Interrupts continued

;; The target of the processor's NMI vector: turns IRQs off, so that the jiffy routine and the tape's interrupts
;; wait, and goes on through <NmiVector>, which a program may point at its own code.
;;
;; The NMI comes from VIA 1, for RESTORE and for RS-232. The default handler is <NmiHandler>.
;; Calls: <NmiVector>
;; Also: NMI (KV20, MTV)
Nmi = $FEA9

;; The default handler of <NmiVector>, which takes VIA 1's NMIs, the RESTORE key and RS-232's bits, and returns with
;; A, X and Y restored.
;;
;; RESTORE with a cartridge in goes to the cartridge's warm start (<CartridgeWarmStart>), and without one, if STOP is
;; down too, restores the system and warm-starts BASIC (<NmiHandler::Break>); RESTORE alone does nothing more. It
;; reads STOP through <Clock::Tick>, so each RESTORE also adds a jiffy to the clock.
;;
;; Of RS-232's interrupts, it takes one per NMI, in this order: timer 1 puts <Rs232::NextBit> on the send line and
;; works out the next (<Rs232::SendNextBit>); timer 2 samples the received bit, reloads the timer for the next bit's
;; middle and takes the bit (<Rs232::ReceiveBit>); CB1, a start bit's edge, starts timer 2 at half a bit's time from
;; <Rs232::BaudRates>. Meanwhile it turns all of VIA 1's interrupts off and then on again, which lets the VIA's NMI
;; line rise and fall again for one still pending, since the 6502 takes an NMI on the line's edge.
;;
;; If the NMI is from none of these, from an interrupt of VIA 1's the kernal never turns on (CA2, CB2 or the shift
;; register), it goes to <NmiHandler::Return> with the saved enable byte still on the stack, so the registers and the
;; return address come back one byte off, and it leaves every interrupt off. A baud rate of 0 in <Rs232::Control>
;; reads the two bytes before <Rs232::BaudRates>, the last two instructions of <NmiHandler::Return>, and one of 12
;; to 15 reads the code after the table.
;; Entry:
;;   Break = the default of <BreakVector>, and RESTORE with STOP: restores the RAM vectors, the I/O and the screen,
;;     and warm-starts BASIC through <BasicWarmStart>; it does not return
;;   Return = restores Y, X and A and returns from the interrupt; the tape's interrupt routines end here too
;; Also: NNMI (KV20)
NmiHandler = $FEAD

.endscope

.scope Interrupts continued
.scope NmiHandler

;; RESTORE without a cartridge: only with STOP down does the warm start follow.
;; Also: NNMI19 (KV20)
StopKey = $FEC7

;; The default of <BreakVector>, and RESTORE with STOP: restores the RAM vectors, the I/O and the screen, and
;; warm-starts BASIC.
;; Also: TIMB (KV20)
Break = $FED2

;; RS-232's NMIs. The interrupts turned on are saved, to be turned on again, and all are turned off meanwhile; then
;; timer 1's, sending. (Named so as not to shadow the Rs232 scope.)
;; Also: NNMI20 (KV20)
Rs232Bits = $FEDE

;; On to <NmiHandler::Return>.
;; Also: NMIRTN (KV20)
ToReturn = $FEFF

;; Timer 2: samples the received bit, and reloads the timer to reach the next bit's middle, one bit time from this
;; one, less the cycles the reload takes.
;; Also: NNMI30 (KV20)
ReceiveTimer = $FF02

;; CB1's edge, a start bit: timer 2 is started to reach its middle.
;; Also: NNMI40 (KV20)
StartBitEdge = $FF2C

;; Half a bit's time from <Rs232::BaudRates>, for the baud rate's code; then timer 2's interrupt on, CB1's off, and
;; the bits to count.
;; Also: NNMI42 (KV20)
SetBaudTimer = $FF38

;; Restores Y, X and A, as the NMI handler or the kernal's IRQ entry pushed them, and returns from the interrupt.
;; The tape's interrupt routines end here too.
;; Also: NMIRTI (KV20), PREND (KV20)
Return = $FF56

.endscope
.endscope

.scope Rs232 continued

;; Half a bit's time, in clock cycles, for each of the baud rates <Control> can ask for, 50 to 3600 (codes 1 to 11),
;; less <START_BIT_LATENCY>: where the NMI starts timer 2 at a start bit's edge, so that it samples the start bit at
;; its middle. <Open> works the bit time, <BitTime>, out from it.
;;
;; The clock differs with the television standard, 1022727 Hz on an NTSC VIC-20 and 1108405 Hz on a `PAL` one, so
;; each has its own table. Commodore's figures are rounded: the clock over twice the baud rate misses some by up
;; to 3.5, so each entry is written as Commodore's figure.
;; Also: BAUDO (KV20)
BaudRates = $FF5C

.endscope

.scope Interrupts continued

;; The target of the processor's IRQ vector, which BRK shares: saves A, X and Y, then goes on through <BreakVector>
;; for a BRK, or through <IrqVector> for an IRQ, telling them apart by the break flag in the P the processor pushed.
;;
;; The kernal's IRQ handlers end by restoring Y, X and A and returning from the interrupt, as
;; <NmiHandler::Return> does. The default IRQ handler is <Jiffy>, sixty times a second; the default for BRK is
;; <NmiHandler::Break>.
;; Calls: <BreakVector>, <IrqVector>
;; Also: PULS (KV20)
Irq = $FF72

.endscope

.scope Interrupts continued
.scope Irq

;; An IRQ: through <IrqVector>.
;; Also: PULS1 (KV20)
NotBreak = $FF82

.endscope
.endscope


;; $FF8A, RESTOR: puts every RAM vector back to the kernal's own routine.
;; Inherit: <Startup::RestoreVectors> In, Out, Errors, Keeps
;; Also: RESTOR (MTV, V20PRG)
KernalRestoreVectors = $FF8A

;; $FF8D, VECTOR: reads the RAM vectors into a 32-byte table at X/Y, with carry set, or sets them from one, with carry
;; clear.
;; Inherit: <Startup::RestoreVectors::Copy> In, Out, Errors, Keeps
;; Also: VECTOR (MTV, V20PRG)
KernalCopyVectors = $FF8D

;; $FF90, SETMSG: sets which messages the kernal prints, from A's bits 7 (control) and 6 (errors).
;; Inherit: <Channels::ReadStatus::SetMessages> In, Out, Errors, Keeps
;; Also: SETMSG (MTV, V20PRG)
KernalSetMessages = $FF90

;; $FF93, SECOND: sends a secondary address to the device told to listen.
;; Inherit: <Serial::SendSecondary> In, Out, Errors, Keeps
;; Also: SECOND (V20PRG)
KernalSendSecondary = $FF93

;; $FF96, TKSA: sends a secondary address to the device told to talk, and lets it talk.
;; Inherit: <Serial::SendTalkSecondary> In, Out, Errors, Keeps
;; Also: TKSA (V20PRG)
KernalSendTalkSecondary = $FF96

;; $FF99, MEMTOP: reads the top of BASIC's RAM into X/Y, with carry set, or sets it from X/Y, with carry clear.
;; Inherit: <Startup::MemoryTop> In, Out, Errors, Keeps
;; Also: MEMTOP (V20PRG)
KernalMemoryTop = $FF99

;; $FF9C, MEMBOT: reads the bottom of BASIC's RAM into X/Y, with carry set, or sets it from X/Y, with carry clear.
;; Inherit: <Startup::MemoryBottom> In, Out, Errors, Keeps
;; Also: MEMBOT (MTV, V20PRG)
KernalMemoryBottom = $FF9C

;; $FF9F, SCNKEY: scans the keyboard once and buffers the key, for a program that runs with the jiffy interrupt
;; off.
;; Inherit: <Editor::ScanKeyboard> In, Out, Errors, Keeps
;; Also: SCNKEY (V20PRG)
KernalScanKeyboard = $FF9F

;; $FFA2, SETTMO: sets the IEEE-488 timeout switch, a leftover of the PET that the VIC-20 never reads.
;; Inherit: <Serial::SetTimeout> In, Out, Errors, Keeps
;; Also: SETTMO (MTV, V20PRG)
KernalSetTimeout = $FFA2

;; $FFA5, ACPTR: receives a byte from the device talking on the serial bus.
;; Inherit: <Serial::ReceiveByte> In, Out, Errors, Keeps
;; Also: ACPTR (V20PRG)
KernalReceiveByte = $FFA5

;; $FFA8, CIOUT: sends a byte to the devices listening on the serial bus.
;; Inherit: <Serial::SendByte> In, Out, Errors, Keeps
;; Also: CIOUT (V20PRG)
KernalSendByte = $FFA8

;; $FFAB, UNTLK: tells the device talking on the serial bus to stop.
;; Inherit: <Serial::Untalk> In, Out, Errors, Keeps
;; Also: UNTLK (V20PRG)
KernalUntalk = $FFAB

;; $FFAE, UNLSN: tells the devices listening on the serial bus to stop, after the last byte, sent with EOI.
;; Inherit: <Serial::Unlisten> In, Out, Errors, Keeps
;; Also: UNLSN (V20PRG)
KernalUnlisten = $FFAE

;; $FFB1, LISTEN: tells device A on the serial bus to listen. Commodore's listing names the routine LISTN.
;; Inherit: <Serial::Listen> In, Out, Errors, Keeps
;; Also: LISTEN (V20PRG)
KernalListen = $FFB1

;; $FFB4, TALK: tells device A on the serial bus to talk.
;; Inherit: <Serial::Talk> In, Out, Errors, Keeps
;; Also: TALK (MTV, V20PRG)
KernalTalk = $FFB4

;; $FFB7, READST: returns the status of the last input or output in A. Commodore's listing names the routine READSS.
;; Inherit: <Channels::ReadStatus> In, Out, Errors, Keeps
;; Also: READST (MTV, V20PRG)
KernalReadStatus = $FFB7

;; $FFBA, SETLFS: sets the logical file number, the device and the secondary address for OPEN, LOAD and SAVE.
;; Inherit: <Channels::SetFile> In, Out, Errors, Keeps
;; Also: SETLFS (MTV, V20PRG)
KernalSetFile = $FFBA

;; $FFBD, SETNAM: sets the file name for OPEN, LOAD and SAVE.
;; Inherit: <Channels::SetFileName> In, Out, Errors, Keeps
;; Also: SETNAM (MTV, V20PRG)
KernalSetFileName = $FFBD

;; $FFC0, OPEN: opens the logical file SETLFS and SETNAM described, through <OpenVector>.
;; Inherit: <Channels::Open> In, Out, Errors
;; Also: OPEN (KV20, MTV, V20PRG)
KernalOpen = $FFC0

;; $FFC3, CLOSE: closes logical file A, through <CloseVector>.
;; Inherit: <Channels::Close> In, Out, Errors
;; Also: CLOSE (KV20, MTV, V20PRG)
KernalClose = $FFC3

;; $FFC6, CHKIN: makes logical file X the input channel, through <SelectInputVector>.
;; Inherit: <Channels::SelectInput> In, Out, Errors
;; Also: CHKIN (KV20, MTV, V20PRG)
KernalSelectInput = $FFC6

;; $FFC9, CHKOUT: makes logical file X the output channel, through <SelectOutputVector>.
;; Inherit: <Channels::SelectOutput> In, Out, Errors
;; Also: CKOUT (KV20), CHKOUT (MTV, V20PRG)
KernalSelectOutput = $FFC9

;; $FFCC, CLRCHN: puts input back to the keyboard and output to the screen, through <ResetChannelsVector>.
;; Inherit: <Channels::ResetChannels> In, Out, Errors
;; Also: CLRCH (KV20), CLRCHN (MTV, V20PRG)
KernalResetChannels = $FFCC

;; $FFCF, CHRIN: reads a character from the input channel, through <CharacterInVector>.
;; Inherit: <Channels::CharacterIn> In, Out, Errors
;; Also: BASIN (KV20), CHRIN (MTV, V20PRG)
KernalCharacterIn = $FFCF

;; $FFD2, CHROUT: writes the character in A to the output channel, through <CharacterOutVector>.
;; Inherit: <Channels::CharacterOut> In, Out, Errors
;; Also: BSOUT (KV20), CHROUT (V20PRG)
KernalCharacterOut = $FFD2

;; $FFD5, LOAD: loads, or verifies, a file into memory: <Channels::LoadToAddress> keeps the address in X/Y, then
;; goes through <LoadVector>. Commodore's listing names the routine LOADSP.
;; In: A = 0 to load, otherwise to verify, X = the load address's low byte, Y = its high byte, Device = the device,
;;   SecondaryAddress = 0 to load at the address in X and Y, FileName = the name, FileNameLength = its length
;; Inherit: <Channels::Load> Out, Errors
;; Also: LOAD (MTV, V20PRG)
KernalLoad = $FFD5

;; $FFD8, SAVE: saves memory to a file: <Channels::SaveRange> keeps the range, from the address in the zero-page pair
;; A points at to X/Y, then goes through <SaveVector>. Commodore's listing names the routine SAVESP.
;; In: A = the zero-page address of a pointer to the first byte, X = the low byte of the address after the last byte,
;;   Y = its high byte, Device = the device, SecondaryAddress = for the tape, <Channels::SECONDARY_TAPE_FIXED> and
;;   <Channels::SECONDARY_TAPE_END>, FileName = the name, FileNameLength = its length
;; Inherit: <Channels::Save> Out, Errors
;; Also: SAVE (MTV, V20PRG)
KernalSave = $FFD8

;; $FFDB, SETTIM: sets the jiffy clock.
;; Inherit: <Clock::Set> In, Out, Errors, Keeps
;; Also: SETTIM (MTV, V20PRG)
KernalSetClock = $FFDB

;; $FFDE, RDTIM: reads the jiffy clock.
;; Inherit: <Clock::Read> In, Out, Errors, Keeps
;; Also: RDTIM (MTV, V20PRG)
KernalReadClock = $FFDE

;; $FFE1, STOP: tells whether the STOP key is down, through <TestStopKeyVector>.
;; Inherit: <Channels::TestStopKey> In, Out, Errors
;; Also: STOP (KV20, MTV, V20PRG)
KernalTestStopKey = $FFE1

;; $FFE4, GETIN: gets a character from the input channel without waiting for one, through <GetInputVector>.
;; Inherit: <Channels::GetInput> In, Out, Errors
;; Also: GETIN (KV20, MTV, V20PRG)
KernalGetInput = $FFE4

;; $FFE7, CLALL: forgets every open file and resets the channels, through <CloseAllFilesVector>.
;; Inherit: <Channels::CloseAll> In, Out, Errors
;; Also: CLALL (KV20, MTV, V20PRG)
KernalCloseAll = $FFE7

;; $FFEA, UDTIM: counts a jiffy on the clock and reads the STOP key's row, for a program that takes the IRQ over.
;; Inherit: <Clock::Tick> In, Out, Errors, Keeps
;; Also: UDTIM (MTV, V20PRG)
KernalTickClock = $FFEA

;; $FFED, SCREEN: returns the screen's size, its columns in X and its rows in Y.
;; Inherit: <Editor::ScreenSize> In, Out, Errors, Keeps
;; Also: JSCROG (KV20), SCREEN (V20PRG)
KernalScreenSize = $FFED

;; $FFF0, PLOT: reads the cursor's row and column into X and Y, with carry set, or moves the cursor there, with carry
;; clear.
;; Inherit: <Editor::Plot> In, Out, Errors, Keeps
;; Also: JPLOT (KV20), PLOT (MTV, V20PRG)
KernalPlot = $FFF0

;; $FFF3, IOBASE: returns the I/O's address, VIA 1's at $9110, in X/Y.
;; Inherit: <Editor::IoBase> In, Out, Errors, Keeps
;; Also: JIOBAS (KV20), IOBASE (MTV, V20PRG)
KernalIoBase = $FFF3

