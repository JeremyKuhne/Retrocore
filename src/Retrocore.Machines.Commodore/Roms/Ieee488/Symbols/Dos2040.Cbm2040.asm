; rom: $E000-$FFFF sha256=b6a05b015b2e9bad4784a148f11b5bf00818dbb6509cab366e3663852e8bc753
; data: $E000-$E03F
; data: $E540-$E541
; data: $E5BD-$E66E
; data: $EECE-$EEDC
; data: $F28A-$F298
; data: $F66E-$F679
; data: $FE22-$FE33
; data: $FEAF-$FEB1
; data: $FFEA-$FFFF
; runs: $E040-$E180 at $0500
; label: $E040 Format::Execute
; label: $E078 Format::Execute::NextTrack
; label: $E07E Format::OneTrack
; label: $E083 Format::OneTrack::Retry
;; The names of the 2040's DOS 1, $E000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; Not ready.
CHANNEL_NOT_READY = 0

;; ATNA, the acknowledgement of ATN, which the board's gates compare with ATN.
IEEE_ATN_ACKNOWLEDGE = 1

;; A job code's bit 0, as <JobQueue> and <LastJobs> hold it: the drive.
JOB_DRIVE = 1

;; A sequential file.
TYPE_SEQUENTIAL = 1

;; The file names a command has room for.
FILE_NAME_COUNT = 5

;; The command channel.
COMMAND_CHANNEL = 6

;; The error channel.
MESSAGE_CHANNEL = 7

;; The channels.
CHANNEL_COUNT = 8

;; Set while more bytes follow; the bit is EOI's in <Riot2PortA>, so EOI stays high.
CHANNEL_MORE = 8

;; EOI out.
IEEE_EOI_OUT = 8

;; The bytes of a job's header in <JobHeaders>.
JOB_HEADER_SIZE = 8

;; Drive 1's LED.
LED_DRIVE1 = 8

;; Drive 0's BAM buffer; drive 1's is the next.
BAM_BUFFER = 13

;; The data buffers, 0-12.
BUFFER_COUNT = 13

;; RETURN.
CARRIAGE_RETURN = 13

;; The last secondary address with entries in <SecondaryChannels>.
LAST_SECONDARY = 16

;; Drive 0's LED.
LED_DRIVE0 = 16

;; 20 READ ERROR, which <Jobs::Run> gives for a job whose track is 0 or past 35, before the controller sees it. DOS 2.0
;; reports such a block as 66 ILLEGAL TRACK OR SECTOR.
ERROR_TRACK_OFF_DISK = 32

;; EOI in.
IEEE_EOI_IN = 32

;; The error LED.
LED_ERROR = 32

;; The longest command, in characters.
COMMAND_LENGTH_MAX = 40

;; 30 SYNTAX ERROR.
ERROR_SYNTAX = 48

;; 33 SYNTAX ERROR: a pattern or a drive where a name is needed.
ERROR_INVALID_NAME = 51

;; NDAC in.
IEEE_NDAC_IN = 64

;; 60 WRITE FILE OPEN.
ERROR_FILE_OPEN = 96

;; 61 FILE NOT OPEN.
ERROR_FILE_NOT_OPEN = 97

;; 62 FILE NOT FOUND.
ERROR_FILE_NOT_FOUND = 98

;; 63 FILE EXISTS.
ERROR_FILE_EXISTS = 99

;; 64 FILE TYPE MISMATCH.
ERROR_FILE_TYPE_MISMATCH = 100

;; 70 NO CHANNEL.
ERROR_NO_CHANNEL = 112

;; 71 DIR ERROR.
ERROR_DIRECTORY = 113

;; 72 DISK FULL.
ERROR_DISK_FULL = 114

;; Ready to talk, the last byte.
CHANNEL_TALK_LAST = 128

;; ATN in, inverted.
IEEE_ATN_IN = 128

;; NRFD in.
IEEE_NRFD_IN = 128

;; Reads a block.
JOB_READ = 128

;; Ready to talk.
CHANNEL_TALK = 136

;; A direct channel: ready to talk and listen.
CHANNEL_RANDOM = 137

;; Writes a block.
JOB_WRITE = 144

;; Steps the head out against the stop, to find track 1.
JOB_BUMP = 192

;; Seeks the job's track and runs the job's buffer.
JOB_EXECUTE = 224

;; The controller's build whose names the format routine uses, as it runs on that controller: the 2040's 901466-01. The
;; controller's equates follow it (Controller.Equates.asm).
MODEL = 2040

;; The block availability maps: finding a free block for a file, marking blocks used and free, building an empty BAM
;; for NEW, and reading, checking and writing a drive's BAM. Its locations are the free-block search's.
.scope Bam

;; The speed zones, each with its own count of sectors a track.
ZONE_COUNT = 4

.endscope

;; The command channel: the parser that splits a command into names and numbers, and the commands (the file commands,
;; the block and memory commands, the user commands, and the one that formats). Its locations are the parser's and the
;; user commands' table.
.scope Commands

;; The first command that the parser tags with names (C, R, S and N, indexes 6-9 of the command table).
FIRST_PARSED = 6

;; The command number LOAD "$" parses its pattern as: S's.
LOAD_STRUCTURE = 8

;; The tries a pass of <ReadCopyBlocks> allows its failed reads between them, before it gives up.
COPY_RETRIES = 10

.endscope

;; The controller: the 6504 that runs the two mechanisms for the DOS, through the job queue they share.
;;
;; The 2040 and the 4040 have two processors. The DOS processor talks to the IEEE-488 bus and keeps the files; the
;; controller, a 6504 (a 6502 with 13 address lines and no NMI input), steps the heads, runs the motors, and reads and
;; writes the sectors. They share four 1 KB buffers, which the DOS sees at $1000, $2000, $3000 and $4000 and the
;; controller at $0400-$13FF. The DOS asks for work by putting a job's code in <Controller::JobQueue> and its track and
;; sector in <Controller::JobHeaders> (and, for the 2040, its track in `JobTracks` too); the controller does the job
;; with the buffer of the same number and replaces the code with a result, 1 for success. The 6530's timer interrupts
;; about every 15.4 ms, and each interrupt runs the motors' timers and steps the heads; the rest of the time the
;; controller scans the queue. docs/Pet.md describes the drive.
.scope Controller

;; <ViaAuxiliaryControl>'s bit 0: port A latches the byte as READY falls.
ACR_LATCH_A = 1

;; A job queue byte's bit 0: the drive.
JOB_DRIVE = 1

;; <MiotPortB>'s bit 0: which drive's head the read/write logic uses.
MIOT_DRIVE = 1

;; The job succeeded.
RESULT_OK = 1

;; The sectors that pass under the head between finding a job's place and being ready for the next: the 2040's
;; controller chooses the next job from the sector after the last one passed.
SECTOR_LEAD = 1

;; <ViaPortB>'s drive 1 stepper phases, bits 0-1.
DRIVE1_STEPPER = 3

;; No sync came within about 20 ms (message 21).
RESULT_NO_SYNC = 3

;; The block after the sector's header was not a data block (message 22).
RESULT_NO_DATA_BLOCK = 4

;; <MiotPortB>'s bits 1-2: the speed zone, 3 for the fastest bits (tracks 1-17) to 0 for the slowest (31-35).
MIOT_ZONE = 6

;; <MiotPortB>'s bit 3: high when the drive's disk is write protected, or it has none.
MIOT_WRITE_PROTECT = 8

;; <ViaPortB>'s drive 0 stepper phases, bits 2-3.
DRIVE0_STEPPER = 12

;; The format routine failed: DOS 2.0's after ten tries on a track, DOS 1.2's after 48 failed reads of the headers or
;; with a gap it can't fit at the end of a track.
RESULT_FORMAT = 12

;; The last job slot: the queue has 15.
LAST_JOB = 14

;; What the controller puts in <ControllerId>: $0F, which tells DOS 2.0 it is a 2040 or 4040 controller, and is the
;; 6530 timer's count, so a tick is 15 x 1024 cycles (about 15.4 ms with the interrupt's own time).
IDENTIFICATION = 15

;; A byte read was no GCR code (message 24): the value of <VIA_ERROR>, which the check ends with.
RESULT_DECODING = 16

;; The VIA's CB1 bit: ERROR rose, the bits read were no GCR code.
VIA_ERROR = 16

;; <DriveStates>' bits 0-5: the head's track, 0 when unknown.
STATE_TRACK = 63

;; A track byte's bits 0-5: the track.
TRACK_BITS = 63

;; <MiotPortB>'s bit 6, SYNC: low while the read/write logic holds a sync's ten 1 bits, so `BIT` sets overflow while
;; there is none.
MIOT_NO_SYNC = 64

;; <DriveStates>' bit 6: the head is stepping, and jobs on the drive wait.
STATE_STEPPING = 64

;; A job queue byte's bits 4-6: the job's type, one of the TYPE_ constants.
JOB_TYPE = 112

;; A job queue byte's bit 7: set while the job waits for the controller, clear once it holds a result.
JOB_PENDING = 128

;; <DriveStates>' bit 7: the drive is not ready, with its motor off or spinning up, and jobs on it wait.
STATE_NOT_READY = 128

;; <ViaInterruptFlags>' bit 7: some flag that <ViaInterruptEnable> lets through is set, so a byte is ready, or
;; (where enabled) ERROR came.
VIA_ANY_FLAG = 128

;; The VIA's timer 1 high byte that times the wait for a sync: its bit 7 clears $5000 cycles (about 20 ms) after
;; it starts at $D000.
SYNC_TIMEOUT = 208

.endscope

.scope Controller continued
.scope Header

;; The disk ID, the two characters the DOS gave the disk when it formatted it.
ID = 0

;; The track, 1 to 35. The 2040's controller takes only the track's low six bits as the track, and compares bits
;; 6-7 with the job's, as it does the <ID>.
TRACK = 2

.endscope
.endscope

;; The directory: searching it for file names, listing it as a program and the entries' bookkeeping. Its locations are
;; the search's and the listing's.
.scope Directory

;; The most characters a file's name has.
NAME_LENGTH = 16

;; The offset of the first block (track, then sector) of the chain that replaces the file's, when OPEN's name starts
;; with "@", until the file is closed (<CloseEntry>).
ENTRY_REPLACEMENT = 26

;; The offset of the file's size in blocks in an entry, a word, low byte first.
ENTRY_BLOCKS = 28

;; Where the disk's name starts in the BAM block.
DISK_LABEL_OFFSET = 144

;; The shifted space ($A0) that pads a name to its 16 characters, which the PET shows as a space.
NAME_PADDING = 160

.endscope

.scope Directory continued
.scope BuildLine

;; The place where the search for the name's end and the unshifting stop: 32, five past the line's 27 bytes.
SCAN_END = 32

.endscope
.endscope

.scope Directory continued
.scope CloseEntry

;; The offset from the type byte of the replacement's first track and sector, for a save with "@".
ENTRY_REPLACEMENT = 26

.endscope
.endscope

;; The format routine, as the controller runs it from buffers 0 and 1.
;;
;; DOS 1.2's format writes only the sectors' headers: each sector's data block is written the first time a write job
;; reaches it, and reading a sector nothing has written fails (<Controller::RESULT_NO_DATA_BLOCK>). DOS 2.0's routine,
;; its descendant, writes the data blocks too, and measures the track before it writes.
.scope Format
.using Controller

;; The gap after each header, in bytes, that a track's writing starts from.
FIRST_GAP = 25

;; How many bytes more than <END_MINIMUM> may pass before the sync: the track fits with 250 to 290.
END_RANGE = 40

;; The gap that is too large: the format fails when a track needs it.
GAP_LIMIT = 48

;; The failed read-backs, over the whole format, that end it.
TRY_LIMIT = 48

;; The fewest bytes that may pass between the end of a track's writing and the next sync, sector 0's.
END_MINIMUM = 250

;; <FormatTrack> when no format is under way: the next run of the routine starts with a bump.
NO_FORMAT = 255

.endscope

;; The DOS's side of the job queue: setting up a job's header, queueing a job for the controller, waiting for it and
;; retrying it when it fails.
.scope Jobs

;; The tries <Run> gives a job, and the count <Files::WriteFileBlock> gives <Poll>.
TRIES = 10

.endscope

;; Start-up: the reset, the self-test of the zero page and the ROMs, the hand-over to an expansion ROM, and the
;; initialization of the tables and the channels.
.scope Startup

;; The pages of a 4 KB ROM chip, which <SumRom> adds.
ROM_PAGES = 16

;; What the expansion ROM's first byte, <ExpansionRom>, holds; <HasExpansionRom> reads it 256 times.
EXPANSION_ROM_SIGNATURE = 85

.endscope


;; The command channel's text, and an OPEN's name: <COMMAND_LENGTH_MAX> characters and a RETURN. The buffer's 41st
;; byte is <BamPointer>'s first.
CommandBuffer = $00

.scope Controller continued

;; The interrupts counted so far, one each tick of about 15.4 ms; the drives' timers are values of it.
Ticks = $00

;; Each drive's timer, a byte per drive: the value of <Ticks> at which its spin-up ends or, while it is ready, its
;; motor stops. While it is ready, a job waiting for the drive and each step of its head move the timer to <Ticks>
;; itself, which comes round again only after 256 ticks.
DriveTimers = $01

;; Each drive's state, a byte per drive: <STATE_NOT_READY>, <STATE_STEPPING> and the track the head is on
;; (<STATE_TRACK>, 0 when unknown).
DriveStates = $03

.endscope

.scope Commands continued

;; The place in the command of M-W's count, after M-, the letter and the address's two bytes; the bytes follow it.
MEMORY_COUNT = $05

.endscope

.scope Controller continued

;; Each drive's half-track steps still to take, a byte per drive, signed: positive steps inward (up the tracks),
;; negative outward. The interrupt takes one step a tick and counts it toward 0.
StepsToGo = $05

;; The interrupt's copy of <ViaPortB> without the stepping drive's stepper bits.
KeptPortBits = $07

;; A block's checksum as it is read or written, the exclusive OR of its bytes. The job scan uses the byte for the
;; nearest track distance, and the start of a job on its track for the zone bits.
Checksum = $08

.endscope

.scope Format continued
.scope OneTrack

;; The sector whose header was just written.
LastSector = $08

;; The lead's pages still to write.
PagesLeft = $08

.endscope
.endscope

.scope Controller continued

;; The signed track difference (the head's track less the job's) of the nearest job found so far.
NearestDifference = $09

;; The signed track difference of the job being looked at, the head's track less the job's.
TrackDifference = $0A

.endscope

.scope Format continued
.scope OneTrack continued

;; The gap after each header, in bytes of $08.
GapLength = $0A

.endscope
.endscope

.scope Controller continued

;; The sector distance of the job being looked at, from <LeadSector> forward.
SectorDistance = $0B

;; The sector distance of the nearest job found so far, $7F before any.
NearestSectorDistance = $0C

;; The last header read from the disk, laid out as a `Header`: the disk gives its bytes last first, and the controller
;; stores them from the end. After a job that succeeds, the controller puts the job's sector in its sector byte, as
;; the last one passed.
DiskHeader = $0D

;; The drive of the job being served, 0 or 1.
JobDrive = $12

;; The track the drive's head was on when the job scan found the job, the track whose jobs are served in turn.
HeadTrack = $13

;; The sector that will be under the head when the next job can start: <SECTOR_LEAD> after the last one passed, or 0
;; past the track's last (on the 2040, only at exactly the sector count).
LeadSector = $14

;; The sectors on the job's track, from its zone in the ROM's or the DOS's table (`SectorsPerTrack`).
SectorCount = $15

;; The job's buffer: the low byte is always 0, the high byte the buffer's page.
BufferPointer = $16

;; The job's header in <JobHeaders>: the high byte is always $04.
HeaderPointer = $18

;; The job queue entry being looked at or served, 0 to <LAST_JOB>; while the next sector is chosen, the nearest job
;; found, $FF before any.
JobSlot = $1A

;; The track the format routine (DOS 1.2's) is on, from 1 to 35; $FF once a format has ended or failed, so the next one
;; starts with a bump, except after a write-protected disk's failure, which leaves the track (Dos2040.Format.asm).
FormatTrack = $1B

;; Bit 7 set while the format routine reads a track's headers back: a job's end then counts a failure in
;; <FormatTries> and has the routine write the track again, at <FormatRetry>, instead of ending the job.
FormatVerifying = $1E

;; The format routine's failed reads of a track's headers, over the whole format: a job's end counts them while
;; <FormatVerifying> is set, and DOS 1.2's format gives up at 48.
FormatTries = $1F

.endscope


;; A pointer to the BAM of the drive being allocated on or freed, in its drive's BAM buffer.
BamPointer = $28

;; The error channel: the error messages, the message the error channel reads, and how a failure ends the command. Its
;; constants are the message table's.
.scope Errors

;; The message being built: a pointer to <ErrorBuffer>, in <Temporary>.
MessagePointer = $2A

.endscope

;; The idle loop, which the DOS runs when the bus has nothing for it: it runs the command channel's commands and lights
;; each drive's LED while it has a file open or a job running. Its locations are the LEDs' scan's.
.scope Idle

;; Two bytes, one a drive: the files open and the jobs running on drive 0 and on drive 1, counted for its LED.
DriveUse = $2A

.endscope


;; The temporaries every family uses, six bytes from $2A, to hold a value between nearby instructions.
Temporary = $2A

.scope Commands continued

;; The length of the name <FindNameEnd> found, in a temporary.
NameLength = $2D

.endscope

.scope Idle continued

;; The index into <SecondaryChannels> the scan looks at.
SecondaryIndex = $2D

.endscope


;; A general pointer, two bytes: the start-up's ROM test, NEW's and V's BAM, and the user commands' jump.
Pointer = $30

;; The IEEE-488 bus, as a device on it: the ATN interrupt that takes the PET's commands (LISTEN, TALK, UNLISTEN, UNTALK
;; and the secondary addresses), and the three-wire handshake by which the drive receives bytes as a listener and sends
;; them as a talker.
.scope Ieee

;; The drive's LISTEN command, $20 plus the device number.
ListenAddress = $32

;; The drive's TALK command, $40 plus the device number.
TalkAddress = $33

.endscope


;; Non-zero while the drive is addressed to listen.
Listening = $34

;; Non-zero while the drive is addressed to talk.
Talking = $35

.scope Ieee continued

;; Non-zero while the drive is the one addressed by the last LISTEN or TALK.
Addressed = $36

.endscope


;; The directory search's last match, the file name's number, or $FF.
EntryFound = $37

;; Set while a channel reads the directory as a program.
ListingActive = $38

;; Set when the command channel's text is complete, for the idle loop to run.
CommandWaiting = $3A

.scope Directory continued

;; The buffer a new directory block was put in; nothing reads it.
NewBlockBuffer = $3B

.endscope


;; A bit per channel, set while it is free.
FreeChannels = $3C

;; A pointer per buffer, 17 of them, whose low byte is the position in it: the data buffers, the BAMs, then the command
;; buffer and the error message.
BufferPositions = $3D

.scope Controller continued

;; The VIA's port B: drive 1's stepper phases in bits 0-1 (<DRIVE1_STEPPER>), drive 0's in bits 2-3
;; (<DRIVE0_STEPPER>), drive 1's motor in bit 4 and drive 0's in bit 5 (each runs while its bit is low), and bits 6-7,
;; which the 2040's ROM switches with the motors (`DRIVE1_MOTOR_COPY`, `DRIVE0_MOTOR_COPY`) and the 4040's pulses as it
;; finds a header (`HEADER_FOUND_PULSE`, bit 7). Reading it clears ERROR's interrupt flag.
ViaPortB = $40

;; The VIA's port A, latched as READY falls: the byte the read/write logic decoded through the GCR PROM. Reading it
;; clears READY's interrupt flag, so the next wait waits for the next byte.
ViaPortA = $41

;; The VIA's port B direction register: all outputs.
ViaDirectionB = $42

;; The VIA's timer 1, low byte: written once, 0, as the latch for the sync timeout.
ViaTimer1 = $44

;; The VIA's timer 1, high byte: writing it starts the count down from it and the latch, and its bit 7 going clear is
;; the sync timeout (<SYNC_TIMEOUT>).
ViaTimer1High = $45

;; The VIA's auxiliary control register: <ACR_LATCH_A>.
ViaAuxiliaryControl = $4B

;; The VIA's peripheral control register: how CA2 and CB2 drive MODE SEL and R/W SEL, which is how the controller
;; reads, writes and writes syncs (the PCR_ constants).
ViaPeripheralControl = $4C

;; The VIA's interrupt flags. The controller polls bit 7 (<VIA_ANY_FLAG>) with `BIT` and `BPL` to wait for a byte,
;; and reads <VIA_ERROR> for a bad GCR code. The VIA's IRQ line drives nothing.
ViaInterruptFlags = $4D

;; The VIA's interrupt enable register: which flags count in <VIA_ANY_FLAG>.
ViaInterruptEnable = $4E

.endscope


;; <BufferPositions>' entry for the command buffer, the parser's place in it; the next pointer, the error message's, is
;; used as CommandPointer+2.
CommandPointer = $5B

;; Each channel's buffer, two bytes a channel (the index is twice the channel): bit 7 set while inactive or none.
ChannelBuffer = $5F

;; Each channel's second buffer, for double buffering, the byte after its <ChannelBuffer> entry.
ChannelSecondBuffer = $60

;; Each channel's count of the blocks written, low byte, two bytes a channel as <ChannelBuffer>.
ChannelBlocks = $6F

;; <ChannelBlocks>' high byte, the byte after its low byte.
ChannelBlocksHigh = $70

;; The channels and the files on them: OPEN and CLOSE, the channels' buffers, and the sequential and program files'
;; reading and writing. Its locations are OPEN's and the last program's.
.scope Files

;; The first track of the last program loaded, times 2, with its drive in bit 0, for LOAD "*"; 0 for none.
LastProgramTrack = $7F

.endscope

.scope Controller continued

;; The 6530's port A: the byte to write, which the GCR PROM encodes as it goes to the head.
MiotPortA = $80

.endscope


;; The drive the DOS is working on, 0 or 1.
DriveNumber = $80

.scope Controller continued

;; The 6530's port A direction register: the 4040's reset makes port A all outputs for good; the 2040's leaves it
;; inputs, and its ROM makes it outputs as a write starts and inputs again as the write ends.
MiotDirectionA = $81

.endscope


;; The track of the block being worked on.
Track = $81

.scope Controller continued

;; The 6530's port B: the drive the read/write logic serves (<MIOT_DRIVE>), the speed zone (<MIOT_ZONE>) out; write
;; protect (<MIOT_WRITE_PROTECT>) and sync (<MIOT_NO_SYNC>) in. Bit 7 is the timer's interrupt, the 6504's IRQ.
MiotPortB = $82

.endscope


;; The sector of the block being worked on.
Sector = $82

;; The channel being worked on, 0-7: the index into the tables with an entry per channel.
Channel = $83

.scope Controller continued

;; The 6530's port B direction register: <MIOT_DRIVE> and <MIOT_ZONE> out.
MiotDirectionB = $83

.endscope


;; The secondary address being worked on: 0-15 from the bus, 32 until one is sent, or the internal one, 16.
SecondaryAddress = $84

;; The secondary byte as received under ATN: the address with $60 for data, $E0 for CLOSE or $F0 for OPEN.
SecondaryCommand = $85

.scope Files continued

;; OPEN's secondary address, kept while it parses.
SavedSecondary = $86

.endscope


;; The byte being received, sent or moved.
DataByte = $87

;; The EOI line's state with the byte received: 0 for the last byte.
MoreBytes = $88

;; The job code being set up, and the free-block search's count of sectors left.
JobCommand = $89

.scope Bam continued

;; The free-block search's limit on the track: its count of sectors, one past the highest (the search tries that sector
;; too, which doesn't exist).
LastSector = $8A

.endscope


;; A bit per buffer, two bytes, set while in use: buffer n is bit n.
BuffersInUse = $8B

;; The buffer, and job, being worked on.
JobNumber = $8D

;; Each drive's disk ID, two bytes a drive, which the jobs' headers take.
DiskId = $8E

.scope Controller continued

;; The 6530's timer, written to count down in units of 1024 cycles with its interrupt on: each tick writes
;; <ControllerId>'s <IDENTIFICATION>, 15, which also clears the interrupt.
MiotTimer1024 = $8F

.endscope


;; The sectors between a file's blocks that the free-block search skips; 10 from the start-up.
SectorInterleave = $92

;; A pointer into a buffer: a directory entry, the BAM sector's name.
BufferPointer = $93

;; The length of the command in the command buffer.
CommandLength = $95

;; The command's index in the command table.
CommandNumber = $96

.scope Commands continued

;; The command letter, or the character the parser looks for.
Character = $97

.endscope


;; The end of a name in the command buffer, its last index plus one.
StringEnd = $98

;; The number of names before "=".
FirstStreamEnd = $99

.scope Commands continued

;; B-A's count of the sectors on the track, in <SecondStreamEnd>.
SectorLimit = $9A

.endscope


;; The number of names in all.
SecondStreamEnd = $9A

.scope Commands continued

;; The file name being set up, or the block command's next parameter.
NameIndex = $9B

.endscope

.scope Directory continued

;; A pointer to the entry being closed, two bytes: <Commands::NameIndex> and the byte after it.
EntryPointer = $9B

.endscope


;; The number of the first name after "=".
SecondStreamStart = $9C

;; For each file name, where it starts in the command buffer, 5 entries.
FileNameStart = $9D

;; For each file name, where its directory entry was found: its offset's top three bits and its block's sector.
FileNameEntry = $A2

;; For each file name, its drive in bit 0, bit 7 set when it was the default, with the entry's type and flags once
;; found.
FileNameDrive = $A7

;; For each file name, the track of its file's first block once found, 0 if none; the block commands' numbers' high
;; bytes.
FileNameTrack = $AC

;; For each file name, its file's first sector; the block commands' numbers.
FileNameSector = $B1

;; Each channel's drive in bit 0 and file type in bits 1-3.
ChannelFileType = $B6

;; Each channel's readiness, one of the CHANNEL_ values.
ChannelStatus = $BE

;; Each channel's last byte's place in its buffer, 0 while the file goes on past the buffer.
ChannelLastByte = $C6

;; Counts "*" and "?" while a name is parsed.
PatternFlag = $CE

.scope Commands continued

;; The command's shape as parsed, checked against its pattern in <CommandPatterns>; $FF after <FindDrive> found no
;; drive.
Structure = $CF

.endscope


;; The drives still to search.
DriveSearches = $D0

.scope Directory continued

;; Set while the search goes on to the other drive.
DriveSearchFlag = $D1

.endscope


;; The last drive used without an error, the default.
LastDrive = $D2

.scope Directory continued

;; Set once every name has been found.
Found = $D3

;; The directory sector being searched.
SearchSector = $D4

.endscope


;; The sector of the first free directory entry seen, 0 if none.
FreeEntrySector = $D5

;; That entry's offset.
FreeEntryIndex = $D6

.scope Directory continued

;; 0 at the directory's last block.
LastBlock = $D7

.endscope


;; The offset of the directory entry being looked at.
EntryOffset = $D8

.scope Directory continued

;; The entries left in the directory sector.
EntriesLeft = $D9

.endscope


;; The file type a search must match, 0 for any.
MatchType = $DA

.scope Files continued

;; OPEN's mode, R 0, W 1 or M 2.
Mode = $DB

.endscope


;; The file type of the file being opened.
FileType = $DC

.scope Commands continued

;; A pointer to the U commands' jump table, <UserCommandVectors> from the start-up and U0.
UserVectorsPointer = $DD

.endscope


;; The bus's data lines in, inverted.
Riot1PortA = $0200

;; Port A's direction register, which the DOS leaves as inputs.
Riot1DirectionA = $0201

;; The bus's data lines out, inverted; $FF lets them go.
Riot1PortB = $0202

;; Port B's direction register: all outputs.
Riot1DirectionB = $0203

;; The bus's handshake lines, the IEEE_ bits.
Riot2PortA = $0280

;; Port A's direction register: ATNA, NDAC, NRFD, EOI and DAV out.
Riot2DirectionA = $0281

;; The device number in (PB0-PB2), the LEDs out (the LED_ bits), and NDAC and NRFD in (PB6-PB7).
Riot2PortB = $0282

;; Port B's direction register: the LEDs out.
Riot2DirectionB = $0283

;; The edge detect control: falling edge on PA7, interrupt off.
Riot2FallingEdge = $0284

;; The edge detect control: rising edge on PA7, interrupt off.
Riot2RisingEdge = $0285

;; The edge detect control: falling edge on PA7, interrupt on.
Riot2FallingEdgeInterrupt = $0286

;; The edge detect control: rising edge on PA7, interrupt on; ATN's falling edge, as PA7 reads it inverted. Reading it
;; clears the interrupt's flag.
Riot2RisingEdgeInterrupt = $0287

.scope Controller continued

;; The controller's identification: <IDENTIFICATION> once it has started, which DOS 2.0 reads at $1000 (its
;; `ControllerId`) to choose its tables; DOS 1.2 never reads it. The 4040's controller puts $3F here while it starts,
;; which DOS 2.0 takes for no controller, and its halt loop at $FC04 waits for the DOS to clear it. Every tick reloads
;; the 6530's timer from it.
ControllerId = $0400

;; The ticks a motor takes to spin up, which the controller sets to 50 (about 0.77 s); neither DOS changes it.
SpinUpTicks = $0401

;; The ticks a motor runs on after a job before it stops, which the controller sets to 255 (about 3.9 s).
RunOnTicks = $0402

;; The job queue, a byte for each of the 15 jobs (the DOS's job queue at $1003). The DOS writes a code with bit 7 set
;; (<JOB_PENDING>), the job's type in bits 4-6 (<JOB_TYPE>) and its drive in bit 0 (<JOB_DRIVE>); the controller
;; replaces it with a result (the RESULT_ constants), bit 7 clear. Job n uses the header at <JobHeaders> + 8 x n and
;; the buffer at <Buffers> + $100 x n.
JobQueue = $0403

;; The track each job's head goes to, a byte for each of the 15 jobs (DOS 1.2's at $1012): the job scan steps the head
;; toward it, and the choice of the next sector takes the jobs whose track, in its <TRACK_BITS>, the head is on. The
;; header that a read, write or verify then finds is the one in <JobHeaders>.
JobTracks = $0412

;; The jobs' headers, a `Header` of 8 bytes for each job (the DOS's at $1021): the disk ID, the track and the sector
;; the DOS wants. The controller computes the checksum, and a seek fills the header from the disk.
JobHeaders = $0421

;; The jobs' buffers, a page each for jobs 0 to 14 (the DOS's at $1100): job n's at $0500 + $100 x n.
Buffers = $0500

.endscope

.scope Format continued
.using Controller

;; The format routine's entry, which the controller runs for the execute job once the head is on the job's track in
;; <Controller::JobTracks> and the drive is ready.
;;
;; The first time, with no format under way (<FormatTrack> is <NO_FORMAT>), it bumps the head to track 1 and waits for
;; the steps with interrupts on, which leaves the drive not ready. It points <HeaderPointer> at the job's header,
;; clears <FormatTries>, puts track 1 in <FormatTrack>, in the header (keeping its `TRACK_ID_BITS`) and in the job's
;; <Controller::JobTracks> byte, and goes back to the job scan, which runs it again once the drive is ready. Every
;; later run goes to <OneTrack>, which uses the header pointer set here: the 2040's controller doesn't set it for an
;; execute job, and the DOS queues nothing else while it waits for the format.
;;
;; It never returns: it goes back to the job scan, or <OneTrack> ends the job.
;; In: X = the drive, Y = the job, JobSlot = the job, FormatTrack = the track, or <NO_FORMAT>
;; Entry:
;;   NextTrack = puts the track in A in the job's <Controller::JobTracks> byte (Y = the job) and goes back to the job
;;     scan, which steps the head there
Execute = $0500

.endscope

.scope Format continued
.scope Execute

NextTrack = $0538

.endscope
.endscope

.scope Format continued
.using Controller

;; Formats the track in <FormatTrack> once the head is on it, then goes on to the next track or ends the job.
;;
;; It writes the whole track at once, with interrupts off: a lead of 1024 $00 bytes, then for each sector 256 $00
;; bytes, a sync, the header (its ID, the checksum, the sector, the track and the disk ID) and a gap of $08 bytes,
;; <FIRST_GAP> of them to start with. There are no data blocks: the gap and the $00 bytes after a header are where a
;; write job later puts the sector's data block. The writing runs on past a turn, over its own lead, and the bytes from
;; its end to the next sync, sector 0's, say how well the sectors fill the turn: fewer than <END_MINIMUM> make the gap
;; one byte smaller, and more than <END_MINIMUM> + <END_RANGE> one larger, and the track is written again; a gap of 0
;; or <GAP_LIMIT> fails the format, with <RESULT_FORMAT>.
;;
;; A track that fits is read back with <FormatVerifying> set: each header in turn, found by the ROM (<FindHeaderEntry>).
;; A header not found makes the ROM's job end (<FinishJobEntry>) count a failure in <FormatTries> and come back to
;; <OneTrack::Retry> instead, which writes the track again from a gap of <FIRST_GAP>. The failures count over the whole
;; format; the <TRY_LIMIT>th ends it, with <RESULT_FORMAT>, once the track has been written and fitted again. A track
;; read back puts the next in <FormatTrack> and the header, and goes back to the job scan, which steps the head there;
;; after track 35 the job ends with <RESULT_OK>. A failure or the end leaves <FormatTrack> <NO_FORMAT>, but for a
;; protected disk: that ends the job with `RESULT_WRITE_PROTECTED` leaving <FormatTrack> and <FormatTries> as they were
;; (so the next format skips its bump and its first run's set-up), with the read/write logic left set to write and
;; ERROR left out of the interrupt flags, until a later write ends.
;;
;; Two bugs in the original. The next track goes into <Controller::JobTracks> at the drive's place, not the job's: right
;; on drive 0, whose format is job 0, but on drive 1 it moves job 1's track byte instead, and the format's own is put
;; right only when the scan has run the routine again on the old track (<Execute::NextTrack>). And <FormatVerifying> is
;; still set while a track is written again after a failed read-back, until it fits: a protected disk or a gap that
;; can't fit then also goes through the ROM's job end, which comes back to <OneTrack::Retry> instead of ending the job.
;; A protected (or missing) disk so writes nothing and counts failures, past <TRY_LIMIT> unseen, until it is writable;
;; after a gap that can't fit, <FormatTrack>, already <NO_FORMAT>, counts on from 0 once the track is read back.
;; In: A = <FormatTrack>, X = the drive, Y = the job, JobDrive = the drive, HeaderPointer = the job's header
;; Entry:
;;   Retry = writes the track again from a gap of <FIRST_GAP>: where the ROM's job end comes, with the stack reset
;;     and X = the drive, after a failed read-back (<Controller::FormatRetry>)
OneTrack = $053E

.endscope

.scope Controller continued

;; Where the format routine writes the track again after a failed read of its headers: <FormatVerifying> set, a job's
;; end comes here, with the stack reset and X the drive. DOS 1.2 runs the format as job 0, so it is in buffer 0.
FormatRetry = $0543

.endscope

.scope Format continued
.scope OneTrack continued

Retry = $0543

.endscope
.endscope


;; The job queue, a byte per buffer, 15 of them (the controller sees it at $0403): a job code (`JOB_`) with the drive
;; in bit 0, which the controller replaces with its result, below $80, when it is done: 1 for success.
JobQueue = $1003

;; The track each job's head goes to, a byte per buffer (the controller sees it at $0412).
JobTracks = $1012

;; The jobs' headers, <JOB_HEADER_SIZE> bytes a buffer (the controller sees them at $0421): the disk ID's two bytes,
;; the track, then the sector.
JobHeaders = $1021

;; The last job each buffer was given, 15 entries, for retries and its drive (bit 0).
LastJobs = $1099

.scope Jobs continued

;; Each buffer's tries left for its job, 15 entries: <Jobs::Run> sets 10.
ErrorCounts = $10A8

.endscope


;; Each secondary address's channels, two bytes an address, 0 to 16: the channel it reads, then the channel it writes;
;; $FF for none.
SecondaryChannels = $10B7

;; Each channel's next byte to send.
ChannelByte = $10D9

;; Each channel's directory entry, to update at CLOSE, packed as <FileNameEntry> packs it.
ChannelEntry = $10E1

;; The parser's clashing bits, and B-A's work byte; nothing reports it as an error.
PendingError = $10E9

.scope Files continued

;; The first sector of the last program loaded.
LastProgramSector = $10EA

.endscope

.scope Commands continued

;; Scratch's count of the files scratched, in <WriteChannel>.
FilesScratched = $10EB

.endscope


;; The channel of the file being written.
WriteChannel = $10EB

;; The channel the copy command reads its sources on.
ReadChannel = $10EC

;; Two bytes: a block count, a file's in the listing or the free total.
BlockTotal = $10ED

;; Buffer 0, where the data buffers start.
Buffers = $1100

;; Drive 0's BAM, buffer 13.
Drive0Bam = $4200

.scope Directory continued

;; The listing line being built, in drive 0's BAM buffer after the BAM's own bytes.
ListingLine = $42B4

.endscope


;; Drive 1's BAM, buffer 14.
Drive1Bam = $4300

;; The error message, which the error channel reads, in drive 1's BAM buffer after the BAM's own bytes.
ErrorBuffer = $43B4

;; The first byte of the expansion ROM's socket: <Startup::EXPANSION_ROM_SIGNATURE> when one is fitted.
ExpansionRom = $D000

;; The expansion ROM's error handler, which an error jumps to instead of the DOS's when the ROM is fitted.
ExpansionRomError = $D002

;; The expansion ROM's start, which the reset jumps to instead of the DOS's when the ROM is fitted.
ExpansionRomReset = $D005

;; The expansion ROM's entries for U6, U7 and U8, three bytes apart.
ExpansionRomUser6 = $D008

;; The expansion ROM's NMI entry, the processor's NMI vector and U9's.
ExpansionRomNmi = $D0D5

;; The commands' letters, IVDMBUCRSN; the parser's command number is the index (<Commands::Execute>): I initialize, V
;; validate, D duplicate, M memory, B block, U user, C copy, R rename, S scratch, N new. DOS 1.2 has no P, which DOS
;; 2.0 adds for its relative files.
CommandLetters = $E000

;; The 901468-06 chip's first byte.
LowRom = $E000

;; Each command's routine, low bytes, in <CommandLetters>' order: <Commands::Execute> jumps through the pair.
CommandRoutinesLow = $E00A

;; And high bytes.
CommandRoutinesHigh = $E014

;; Where <CommandPatterns> would start if it held a pattern for command 0, so that the command's number indexes it: the
;; table's address less <Commands::FIRST_PARSED>, copy's number. Its bytes there are the end of <CommandRoutinesHigh>.
PATTERN_ORIGIN = $E018

;; The patterns of the commands that take names: copy, rename, scratch and new; LOAD "$" takes scratch's
;; (<Commands::LOAD_STRUCTURE>). Each byte holds the bits of <Commands::Structure> that the command forbids, which the
;; parser checks (<Commands::ParseNames>). The bits are: 7 a pattern in the first names, 6 more than one first name, 5
;; first names given; 3 a pattern in the second names, 2 more than one second name, 1 second names given; 0 no second
;; names. Bit 4, set in some patterns, is never set in the structure.
;;
;; DOS 1.2 checks the pattern only for a command with "=": without one the parser tests A, which is 0 then, where DOS
;; 2.0 loads the structure first. So `N0:A*`, a pattern where NEW forbids one, passes.
CommandPatterns = $E01E

;; The sectors on a track in each zone, outermost first: 21, 20, 18 and 17, as an empty track's free count in the BAM
;; that NEW builds (<Bam::BuildEmpty>). DOS 2.0 has 19 sectors on tracks 18 to 24, where DOS 1.2 has 20.
ZoneSectorCounts = $E022

;; The last track of each zone, 17, 24, 30 and 35, where <Bam::BuildEmpty> moves on to the next zone's entries.
ZoneLastTracks = $E026

;; The last of an empty track's three BAM bit bytes in each zone, outermost first: the bits of sectors 16 and up, set
;; for the sectors the zone has (16 to 20, 16 to 19, 16 and 17, and 16).
ZoneHighSectorBits = $E02A

;; OPEN's modes, read, write and modify, as the letter after the name's second comma: R, W, M. The index is
;; <Files::Mode>. DOS 1.2 has no A (append), which DOS 2.0 adds.
FileModes = $E02E

;; The types' names' first letters, DSPU (DEL, SEQ, PRG, USR), which OPEN's type letter and the type after "=" are
;; looked up in too; the listing prints each type's three letters from this table and the two after it.
TypeFirstLetters = $E031

;; ...second, EERS...
TypeSecondLetters = $E035

;; ...and third, LQGR.
TypeThirdLetters = $E039

;; Three bytes before the format routine that nothing reads but the start-up's sum of the chip (<Startup::SumRom>):
;; two $AA, as fill, and $DA. The sum must come to 0, and these bytes bring it there; the $DA is likely the chip's
;; checksum byte. The $F000 chip has no spare bytes, and its sum comes to 0 all the same.
LowRomSpare = $E03D

;; The format routine's bytes in the DOS's ROM, which <Commands::Format> copies, with the 191 bytes after them, to
;; buffers 0 and 1 ($1100-$12FF, the controller's $0500-$06FF) for the controller to run as an execute job.
;;
;; Run once per track, it formats the disk from track 1 to 35: it writes each track's headers, fits them to the turn
;; and reads them back. See <Format::Execute>.
FormatCode = $E040

.scope Startup continued

;; Tells whether an expansion ROM is fitted in the $D000 socket: its first byte, <ExpansionRom>, must read
;; <EXPANSION_ROM_SIGNATURE> 256 times running, so that an empty socket's floating bus can't pass by chance.
;; Out: zero = set when the ROM is fitted, A = <EXPANSION_ROM_SIGNATURE>, X = 0 when fitted
;; Keeps: Y
HasExpansionRom = $E181

;; Starts the DOS from power-on, the processor's reset: lets the bus's lines go, lights all three LEDs, tests the zero
;; page (hanging in <ZeroPageFault> at a bad byte), and leaves it clear. Then, with an expansion ROM fitted
;; (<HasExpansionRom>), it jumps to the ROM's start, <ExpansionRomReset>; otherwise it goes on to the ROMs' test and the
;; set-up, <Initialize>. Never returns.
Reset = $E18E

;; Adds the bytes of a 4 KB ROM chip, its <ROM_PAGES> pages from <Pointer>, with ADC, each carry added into the next
;; byte and the last dropped. The chips are made to sum to 0.
;; In: Pointer = the chip's first byte, a page's start
;; Out: A = the sum, X = 0, Y = 0, Pointer+1 = the chip's last page
SumRom = $E1CB

;; Hangs at a zero-page byte that failed the test, storing $FF into it forever, with the three LEDs lit as the reset
;; left them. Never returns.
;; In: X = the byte's address
ZeroPageFault = $E1DE

;; Tests the two ROM chips' sums (<SumRom>), hanging at a bad chip, then sets up the DOS: the device number, the
;; channel tables, the buffers' pointers, the U commands' table, the interleave, and ATN's interrupt. Never returns: it
;; falls into the idle loop (<Idle::Loop>).
;;
;; A bad chip hangs in a loop storing to its first byte, <LowRom> or <HighRom>, which a logic probe can catch, with the
;; error LED lit and drive 0's LED for the $E000 chip or drive 1's for the $F000 chip.
;;
;; The set-up relies on the reset's zero-page test, which left the zero page clear: the command buffer's pointer, the
;; channels' last bytes and the flags start at 0. Unlike DOS 2.0 it sets no start-up message, so until the first
;; command ends the error channel reads whatever the message buffer holds, and it bumps no head.
Initialize = $E1E4

.endscope

.scope Idle continued

;; The idle loop, where the DOS waits for the bus: it runs a command waiting from the command channel, then, forever,
;; lights each drive's LED while a file is open on it (a channel on secondary addresses 0-14, read or write) or a job of
;; the job queue runs on it. The ATN interrupt (<Ieee::AtnInterrupt>) leaves it, and ends by jumping back here, so a
;; command written to the command channel runs after the bus's next ATN, its UNLISTEN. Never returns.
;;
;; A file's drive is that of its channel's active buffer's last job (<LastJobs>). The scan counts the jobs of all 15
;; buffers, the BAMs' too, where DOS 2.0 counts only the data buffers'.
Loop = $E272

.endscope

.scope Ieee continued

;; The ATN interrupt, the IRQ, which takes the PET's commands. It drops whatever the DOS was doing (a new stack), lets
;; the bus's lines go, and takes each byte the PET sends under ATN: its own LISTEN or TALK addresses it (and makes it
;; the listener or the talker), any other LISTEN, TALK, `UNLISTEN` or UNTALK unaddresses it (`UNLISTEN` also stops it
;; listening, and any TALK or UNTALK not its own stops it talking), and a secondary address while addressed sets
;; <SecondaryAddress>, closing the channel when it is CLOSE's (<Files::Close>). When the PET lets ATN go, the drive
;; listens (<Listen>), talks (<Talk>) or does neither, and goes to the idle loop. Never returns: it ends in
;; <Idle::Loop>.
;;
;; DOS 1.2 turns interrupts on before it looks at <Talking>, where DOS 2.0 turns them on only to talk.
;; Out: Listening, Talking, Addressed, SecondaryAddress, SecondaryCommand = as the commands set them
AtnInterrupt = $E2D6

;; Listens: takes each byte the PET sends, as a listener, for the channel the secondary address writes to (or an OPEN's
;; name), and stores it (<Files::AcceptByte>), until ATN interrupts it. Without a channel to write to: on secondary
;; address 1, which SAVE uses, it takes every byte and drops it, until ATN, so that a SAVE whose file didn't open runs
;; to its end; on any other it doesn't take the first byte, holding NDAC low until the PET gives up and lets DAV go, and
;; returns: the only way it returns, as ATN's interrupt ends it otherwise. Interrupts are off from taking a byte to
;; storing it, so an ATN doesn't cut a byte's storing short.
;; In: SecondaryAddress, SecondaryCommand = from the ATN commands
Listen = $E39B

;; Talks: sends the bytes of the channel the secondary address reads, as the talker, each fetched ahead
;; (<Files::NextByte>), the last with EOI, until the channel has no more, ATN interrupts it, or no listener is left. It
;; returns when the channel isn't ready or has sent its last byte, and with no listener left jumps to <Idle::Loop>.
;; In: SecondaryAddress = from the ATN commands
Talk = $E42B

.endscope

.scope Bam continued

;; Finds the next free block for a file after the block in the active buffer's job header, marks it used in the BAM
;; (<MarkUsed>) and returns it in <Track> and <Sector>.
;;
;; It looks on the block's own track first, then track by track away from the directory's track, to the disk's edge;
;; then on the directory's other side, outward from beside it. On a track with free sectors it takes the first free one
;; from the block's sector plus <SectorInterleave>, so that the next block comes round under the head soon after the
;; last.
;;
;; DOS 1.2 allows `SEARCH_PASSES`, 2, where DOS 2.0 allows a third, on the first half from beside the directory: here
;; the tracks between the directory's and the block's are never tried, so a disk whose only free blocks are there (as
;; after a file nearer the directory was scratched) reports 72 DISK FULL.
;; Entry:
;;   Search = with <Track>, <Sector> and <Temporary>, the passes allowed, set (<Directory::NewBlock> allows 1)
;; Out: Track, Sector = the block, now used in the BAM
;; Errors:
;;   72 DISK FULL (<ERROR_DISK_FULL>, through <Commands::Fail>) = no track in the passes has a free sector, or the
;;     block's track is the directory's and it is full
;;   71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = a track's free count disagrees with its bits
;;     (<CheckTrackCount>), or none of the sectors the count says are free is
AllocateNext = $E47C

.endscope

.scope Bam continued
.scope AllocateNext

Search = $E491

.endscope
.endscope

.scope Bam continued

;; Finds the first free block for a new file and marks it used in the BAM: the free track nearest the directory's,
;; trying the track below it before the track the same distance above (17, 19, 16, 20 and so on). It goes on into
;; <AllocateOnTrack>, past <BamPages>, for the track's lowest free sector.
;; Out: Track, Sector = the block, now used in the BAM
;; Errors:
;;   72 DISK FULL (<ERROR_DISK_FULL>, through <Commands::Fail>) = no track has a free sector
;;   71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = as <AllocateOnTrack>
AllocateFirst = $E51B

.endscope


;; Each drive's BAM page: $42 for drive 0 (<Drive0Bam>), $43 for drive 1 (<Drive1Bam>). The table sits between
;; <Bam::AllocateFirst> and the code it branches to, <Bam::AllocateOnTrack>; in DOS 2.0 that code is part of the
;; routine, and the table is with the ROM's others.
BamPages = $E540

.scope Bam continued

;; Takes the lowest free sector of a track with free sectors, and marks it used in the BAM (<MarkUsed>):
;; <AllocateFirst>'s end, where it branches with the track's BAM offset.
;; In: Y = the track's offset in the BAM, four times its number, BamPointer = the drive's BAM
;; Out: Track, Sector = the block, now used in the BAM
;; Errors: 71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = the track's free count disagrees with its bits
;;   (<CheckTrackCount>), or no bit is set on a track whose count says it has free sectors (after 256 tries)
AllocateOnTrack = $E542

;; Points <BamPointer> at the BAM of the drive in <DriveNumber>, the page <BamPages> gives it.
;; In: DriveNumber = the drive, 0 or 1
;; Out: BamPointer = the BAM's start, X = DriveNumber, A = 0
;; Keeps: Y
SetPointer = $E55F

;; Loads the BAM's entry for <Track> into <Temporary> to <Temporary>+3, checks it (<CheckTrackCount>), and shifts the
;; sector bits right <Sector> times, so that the next <LoadTrack::ShiftOnce> gives <Sector>'s bit.
;;
;; The three bit bytes go in reverse, the entry's last first, so that <Temporary> to <Temporary>+2 read as one 24-bit
;; number, high byte first, with sector 0 its lowest bit; with the carry the shifts are a 25-bit rotation, so the bits
;; come round again after 25 shifts. <Temporary>+3 holds the track's free count.
;; Entry:
;;   ShiftOnce = shifts once: carry = the next sector's bit, set if it is free; Y = 0; keeps X
;; In: BamPointer = the drive's BAM, Track = the track, Sector = the sector to start at
;; Out: Temporary..Temporary+2 = the bits, shifted, Temporary+3 = the free count, X = the count of bits set, Y = 0
;; Errors: 71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = the free count disagrees with the bits
LoadTrack = $E56B

.endscope

.scope Bam continued
.scope LoadTrack

ShiftOnce = $E587

.endscope
.endscope

.scope Bam continued

;; Checks a track's BAM entry, as <LoadTrack> loaded it: the bits set in <Temporary> to <Temporary>+2 must number its
;; free count, <Temporary>+3. Bits past the track's last sector count too.
;; In: Temporary..Temporary+2 = the bits, Temporary+3 = the free count
;; Out: X = the count of bits set, Y = $FF, carry = set
;; Errors: 71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = the counts differ
CheckTrackCount = $E593

.endscope


;; Gives the number of sectors on a track, by its speed zone: tracks 1 to 17 have the most, 31 to 35 the fewest. The
;; counts are in <SectorsPerTrack>, whose four entries go from the innermost zone (tracks 31 to 35) out.
;; In: A = the track, 1 to 35 (0 gives 21; a track past 35 compares with the byte before <ZoneLimits>, this routine's
;;   RTS, and gives a wrong count)
;; Out: A = the track's sector count, X = its zone's entry in <SectorsPerTrack>, 0 to 3
;; Keeps: Y
SectorsOnTrack = $E5B1

;; The first track past each speed zone, innermost zone first, for <SectorsOnTrack>: 36 for tracks 31 to 35, 31 for 25
;; to 30, 25 for 18 to 24 and 18 for 1 to 17.
ZoneLimits = $E5BD

;; The sectors on a track in each zone, innermost first, for <SectorsOnTrack>: 17, 18, 20 and 21. The controller's ROM
;; has its own copy; DOS 2.0 has 19 on tracks 18 to 24, and copies its table to the controller.
SectorsPerTrack = $E5C1

.scope Errors continued

;; The error messages, as "nn,TEXT,tt,ss" is built from them: each entry has its BCD number or numbers, then its text,
;; whose first and last bytes have bit 7 set, with tokens (the `WORD_` constants) for words that messages share. The
;; entries for the words themselves come last, from <Words>. <CopyMessage> searches the table from its start for a
;; number.
;;
;; A message may have several numbers (20 to 24 and 27 are all READ ERROR); the numbers before a text are those of its
;; entry. The search compares the number with every byte, text included, so the table relies on no text byte before a
;; message's entry having that message's number. DOS 1.2 has no relative files' messages (50 to 52), no 66 ILLEGAL TRACK
;; OR SECTOR, which it reports as 20 or 22 READ ERROR, and no start-up message, DOS 2.0's 73.
Messages = $E5C5

;; The words that tokens stand for, at the end of <Messages>: <CopyMessage> searches from here for a token, at the
;; offset `WORDS_OFFSET`.
Words = $E641

;; Finds an error's entry in <Messages> and copies its text to the message being built, with each token expanded to a
;; space and its word: it calls itself, from <Words>, for each. It copies nothing when no entry has the number.
;;
;; The search compares the number with each byte from X on, not only with the entries' numbers (see <Messages>).
;; In: A = a BCD error number, or a word token, X = the offset in <Messages> to search from: 0 for a message,
;;   `WORDS_OFFSET` for a token, Y = the offset into <ErrorBuffer> to put it at
;; Out: Y = advanced past the text, X = the offset of the text's last byte, or `MESSAGES_LENGTH` if not found
;; Uses: A, Temporary+3 (the offset, while a token's word is copied)
CopyMessage = $E66F

;; The end of <Messages>, at the offset `MESSAGES_LENGTH`, where <CopyMessage>'s search stops. It shares its address
;; with <CopyMessage>.
MessagesEnd = $E66F

;; Sets the message for a job that failed, then ends the command like <Abort>, into which it falls, so it never returns.
;;
;; The job's track and sector, from its header in <JobHeaders>, go in the message. Its result's low nybble becomes the
;; DOS's number: 2 to 11 are 20 to 29, and 0 (<Controller::RESULT_DECODING>, $10) is 24. The format's failure,
;; <Controller::RESULT_FORMAT>, would be $2A, which has no message; <Commands::Format> reports 21 itself. A job's
;; error ends V in both DOSes, but DOS 2.0 first reads the drive's BAM again, where DOS 1.2 goes straight to <Abort>.
;; In: A = the job's result, X = the job's number
;; Errors: 20 to 29, by the result
JobError = $E6B3

;; Sets the message for an error, with the current track and sector, and ends the command: it never returns. With an
;; expansion ROM fitted (<Startup::HasExpansionRom>) it jumps to the ROM's handler, <ExpansionRomError>, once the
;; message is set. Otherwise it lights the error LED, frees the internal channel, empties the command buffer, and, when
;; <Channel> is a data channel (below <COMMAND_CHANNEL>) and the drive is listening or talking, lets go of the bus
;; handshake the drive was holding. Then it goes to the idle loop. Unlike DOS 2.0's, it leaves the stack as it is (the
;; next ATN resets it).
;;
;; It means to end the failing secondary address's channel too, but <Files::FreeInternalChannels> has left
;; <SecondaryAddress> 16 (and <Channel> the internal channel's, if one was open), so the tests for secondary address 15
;; never match, and the channels it frees again are the internal one's: the data channel stays open. Talking, it sets
;; <Channel>'s status to <CHANNEL_TALK_LAST>, so that channel's next byte goes with EOI. Listening,
;; <Files::FindWriteChannel> finds no write channel for 16 and leaves <Channel> $FF, and the store of
;; <CHANNEL_NOT_READY> wraps in the zero page to the error channel's <ChannelFileType>.
;; In: A = the error's number, in BCD, Y = 0 (as <SetMessage>), Track = the message's track, Sector = its sector
;; Errors: the number in A
Abort = $E6D4

;; Makes a number below 100 BCD by counting up in decimal mode, then puts its digits like <PutBcd>, into which it falls.
;; In: A = a number from 0 to 99, Y = the offset into the message being built, at (<MessagePointer>)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2, decimal = clear
PutDecimal = $E73A

;; Puts a BCD number's two digits, as characters, at the message's end.
;; In: A = the BCD number, Y = the offset into the message being built, at (<MessagePointer>)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2
PutBcd = $E74A

;; Builds the error message "nn,TEXT,tt,ss" and a RETURN in <ErrorBuffer>, with the current track and sector, for the
;; error channel to read.
;;
;; The message's first byte goes to the error channel's byte, to send first, and the channel's read position,
;; (<CommandPointer>+2), to the message's second byte; the RETURN's offset is the channel's last byte. A number with no
;; entry in <Messages> gets no text: "nn,,tt,ss".
;;
;; DOS 1.2 leaves the channel's status as it is, <CHANNEL_TALK> from the start-up, so the error channel never sends EOI:
;; after the RETURN it starts the message again (<Files::NextByte>), and a reader stops at the RETURN, where DOS 2.0
;; sends the RETURN with EOI and resets the message to 00, OK.
;; In: A = the error's number, in BCD, Y = 0: the message's offset in <ErrorBuffer>. A caller that leaves Y otherwise
;;   puts the message that far in, after stale bytes: <Commands::CheckBlock>'s 22 READ ERROR in the block commands that
;;   name a channel (B-R, B-W, B-E, U1, U2), where <Commands::FindBlockChannel> leaves Y the secondary address less 2.
;; Out:
;;   ChannelByte+MESSAGE_CHANNEL = the message's first byte
;;   ChannelLastByte+MESSAGE_CHANNEL = the RETURN's offset in its page
;;   CommandPointer+2 = the message's second byte's offset in its page
;;   Y = the RETURN's offset in the message
;; Uses: A, X, MessagePointer, Temporary+3, ErrorBuffer
SetMessage = $E75D

.endscope

.scope Bam continued

;; Marks a block used in the BAM: its bit is cleared and its track's count of free blocks goes down by one. A block that
;; is used already is left alone: the count, lowered first, is put back.
;; In: BamPointer = the drive's BAM, Track = the block's track, Sector = its sector
;; Out: Temporary = the sector's bit
;; Uses: A, X, Y
MarkUsed = $E7A0

.endscope

.scope Files continued

;; Makes the current channel's other buffer the active one, and waits for that buffer's job.
;;
;; A channel's two buffers (<ChannelBuffer> and <ChannelSecondBuffer>) have bit 7 set on the one that is not active, so
;; flipping bit 7 of both swaps them. A file read or written block by block has the controller read the next block, or
;; write the last, in one buffer while the other is used. The channel must have two buffers: with one, the flip would
;; turn <ChannelSecondBuffer>'s $FF, no buffer, into $7F.
;;
;; Each flip is followed by a BMI to the very next instruction, which does nothing either way.
;; In: Channel = the channel
;; Out: A = the job's result (0, or <Controller::RESULT_OK>), X = the buffer, carry = clear
;; Errors: the job's error, 20 to 29, through <Jobs::Wait>
;; Keeps: Y
SwapBuffers = $E7E3

;; Takes the byte the bus has received for the current secondary address, from <Ieee::Listen>, with interrupts off.
;;
;; The bytes of secondary address 15, the command channel, and those that follow an OPEN (whose secondary command, $Fn,
;; has bit 7 set), go into the command buffer: an OPEN's bytes are the file's name. The command buffer takes bytes until
;; its pointer reaches <COMMAND_LENGTH_MAX> + 1 and drops the rest. Other bytes go into the channel's file: a direct
;; channel's buffer, or a sequential or program file through <WriteByte>.
;;
;; With the last byte (<MoreBytes> 0, the byte sent with EOI), a command for secondary address 15 is left for the idle
;; loop (<CommandWaiting>), but an OPEN's name is opened at once (<Open>), still inside <Ieee::Listen>. DOS 2.0 leaves
;; both to the idle loop.
;; In: DataByte = the byte, SecondaryCommand = the secondary command as the bus received it, MoreBytes = 0 for the last
;;   byte, Channel = the secondary address's write channel, as <FindWriteChannel> found it
;; Errors: error 61, <ERROR_FILE_NOT_OPEN>, from <PutByte> when the channel has no buffer; <WriteByte>'s errors;
;;   <Open>'s errors
AcceptByte = $E7FE

.endscope

.scope Files continued
.scope AcceptByte

ToCommand = $E81D

.endscope
.endscope

.scope Jobs continued

;; Tests job X once, queueing it again if it failed and has tries left.
;;
;; A job's byte in <JobQueue> has bit 7 set while the controller works on it, and then holds its result: 1
;; (<Controller::RESULT_OK>) for success, 2 and up for an error. A 0, a buffer with no job (<Files::GetBuffer> clears
;; its byte), counts as done too: <Files::SetDriveOfBuffers> relies on that, and on 1, when it puts the drive in a new
;; second buffer's byte. A failed job is queued again, as its last job (<LastJobs>), until its count in <ErrorCounts>
;; goes below 0: <Files::WriteFileBlock> sets 10, so 11 tries in all. DOS 2.0 then bumps the head and tries again; DOS
;; 1.2 reports the error.
;; In: X = the job
;; Out: carry = set while the job is still running, or queued again; clear when it is done, with A = 0 or
;;   <Controller::RESULT_OK> and zero = set
;; Errors: the job's error, 20 to 29, reported through <Errors::JobError>, which does not return
;; Keeps: X, Y
Poll = $E83C

;; Waits for job X to finish, through <Poll>.
;; In: X = the job
;; Out: A = 0, or <Controller::RESULT_OK>, zero = set, carry = clear
;; Errors: the job's error, 20 to 29, through <Errors::JobError>
;; Keeps: X, Y
Wait = $E859

;; Waits for the jobs of buffers 14 down to 0, every buffer's. Nothing calls it.
;; Out: X = $FF
;; Errors: a job's error, 20 to 29, through <Errors::JobError>
;; Keeps: Y
WaitAll = $E85F

;; Sets the active buffer's job header: the track and sector, and the disk ID the current drive's disk was read with.
;;
;; Each job has <JOB_HEADER_SIZE> bytes in <JobHeaders>, a `Controller::Header`: the two ID bytes, the track and the
;; sector, the checksum the controller sets, and three unused. The controller checks the ID against the sector headers
;; it reads, so a disk changed since it was initialized is noticed (29, DISK ID MISMATCH). The job's track for the head,
;; in <JobTracks>, is set when the job is started (<Files::WriteFileBlock>, <WriteTrackSector>).
;; In: Channel = the channel, Track = the block's track, Sector = its sector, DriveNumber = the drive
;; Out: X = twice the drive, Y = the job's offset in <JobHeaders>
;; Entry:
;;   ForBuffer = the same for the job of buffer A (<WriteTrackSector>, and <Commands::Format> for N and D, which sets
;;     no sector: the format routine writes its own)
SetHeader = $E868

.endscope

.scope Jobs continued
.scope SetHeader

ForBuffer = $E86B

.endscope
.endscope

.scope Files continued

;; Stores a byte in the active buffer at its pointer, and moves the pointer on.
;; In: A = the byte, Channel = the channel
;; Out: zero = set when the pointer wrapped to 0, the buffer being full, X = twice the buffer's number
;; Errors: error 61, <ERROR_FILE_NOT_OPEN>, through <Commands::Fail>, when the channel has no active buffer
;; Keeps: Y
PutByte = $E889

.endscope

.scope Files continued
.scope PutByte

IntoBuffer = $E895

.endscope
.endscope

.scope Files continued

;; Gets the active buffer of the current channel: <ChannelBuffer>'s byte if its bit 7 is clear, else
;; <ChannelSecondBuffer>'s.
;;
;; A buffer's byte holds its number, 0 to 16, with bit 7 set while it is the inactive one; $FF is no buffer. DOS 1.2 has
;; no dirty bit (DOS 2.0's bit 6), and its tables are indexed by twice the channel.
;; In: Channel = the channel
;; Out: A = the buffer's number, negative = set if the channel has none, X = twice the channel
;; Keeps: Y
GetActiveBuffer = $E89D

.endscope

.scope Commands continued

;; The I command: initializes the drive given or, with none given, the last drive used and then the other. It ends the
;; command with 00, OK.
;; Errors: a job's error, 20 to 29, when a disk can't be read (<Bam::InitializeDrive>)
Initialize = $E8A8

.endscope

.scope Bam continued

;; Initializes the current drive: frees its channels, bumps its head to track 1, seeks track 18 to read the disk's ID,
;; reads the BAM, track 18, sector 0, into the drive's BAM buffer, and keeps the ID in <DiskId>, so that later jobs'
;; headers carry it.
;;
;; The jobs run on the drive's BAM buffer, <BAM_BUFFER> plus the drive (13 or 14, at <Drive0Bam> and <Drive1Bam>),
;; through <Jobs::Run>. The seek finds the first sector header on track 18 and leaves its ID and track in the job's
;; header; the read then takes sector 0 with them. Unlike DOS 2.0's, it bumps the head every time.
;; In: DriveNumber = the drive
;; Out: JobNumber = the drive's BAM buffer, Y = its job's offset in <JobHeaders>, X = twice the drive
;; Errors: a job's error, 20 to 29, through <Jobs::Run>
InitializeDrive = $E8C1

.endscope

.scope Jobs continued

;; Runs job A on buffer X and waits for it, trying it up to <TRIES> times.
;;
;; The job's track, in <JobTracks>, must be 1 to 35: any other is reported as error 20 (<ERROR_TRACK_OFF_DISK>), with
;; that track and the header's sector, and the job is not run. The header in <JobHeaders> is the caller's to set.
;; Unlike <Poll>, which <Wait> uses, it waits on the queue itself.
;; In: A = the job code, with the drive in bit 0, X = the buffer
;; Out: A = <Controller::RESULT_OK>, zero = set, carry = set, JobCommand = the job code
;; Errors: the job's error, 20 to 29, through <Errors::JobError> once the tries have run out; error 20 for a track
;;   outside 1 to 35, through <Errors::Abort>; neither returns
;; Keeps: X, Y
;; Entry:
;;   WithCommand = runs the job code in <JobCommand> (<WriteTrackSector> enters here)
;;   IllegalTrack = reports track A as illegal for buffer X (<Files::WriteFileBlock> enters here)
Run = $E908

.endscope

.scope Jobs continued
.scope Run

WithCommand = $E90A

IllegalTrack = $E932

.endscope
.endscope

.scope Files continued

;; Reads a file's block into the active buffer and, when the file goes on, starts the read of its next block into the
;; channel's other buffer, which <SwapBuffers> later makes active.
;;
;; The first call to <GetActiveBuffer> is wasted: <Jobs::SetHeader> makes it again.
;; In: Channel = the channel, with two buffers, Track = the block's track, Sector = its sector, DriveNumber = the drive
;; Out: Track = the link's track (0 for the file's last block), Sector = its sector (the last byte's place in the last
;;   block), the active buffer's pointer = 2, past the link
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Jobs::Run>)
StartDoubleRead = $E943

;; Starts a read job on the active buffer, without waiting for it, as <WriteFileBlock> starts a write.
;; In: Channel = the channel, the active buffer's header = the block
;; Out: A, X = the buffer, Y = its job's offset in <JobHeaders>
;; Errors: error 20 for a track outside 1 to 35 (<Jobs::Run::IllegalTrack>)
ReadFileBlock = $E96A

;; Starts a write job on the active buffer, without waiting for it: <Jobs::Poll> or <Jobs::Wait> collects it. Its
;; header, the track and sector, is the caller's to set already (<Jobs::SetHeader>).
;;
;; The job's track goes into <JobTracks>, its tries (<Jobs::TRIES>) into <Jobs::ErrorCounts>, and the job to the drive
;; of the buffer's last job (bit 0 of <LastJobs>, which <SetDriveOfBuffers> set when the channel was opened). The
;; buffer's pointer is zeroed, and the channel's block count (<ChannelBlocks>) goes up, for reads as for writes: for a
;; file written it becomes the file's size in its directory entry (<Directory::CloseEntry>).
;; In: Channel = the channel, the active buffer's header = the block
;; Out: A, X = the buffer, Y = its job's offset in <JobHeaders>
;; Errors: error 20 for a track outside 1 to 35 (<Jobs::Run::IllegalTrack>)
;; Entry:
;;   Start = starts the job code in A on the active buffer, with the same effects (<ReadFileBlock> enters here)
WriteFileBlock = $E96E

.endscope

.scope Files continued
.scope WriteFileBlock

Start = $E970

.endscope
.endscope

.scope Files continued

;; Finds the channel a secondary address writes, as <FindReadChannel> finds the one it reads.
;; In: SecondaryAddress = the secondary address
;; Out: A, X, Channel = the channel, or $FF when the address has none, carry = set when it has none
;; Keeps: Y
FindWriteChannel = $E9AD

;; Finds the channel a secondary address reads: its number goes into <Channel>.
;;
;; Each secondary address, 0 to 16, has two entries in <SecondaryChannels>: the channel it reads, then the channel it
;; writes, $FF for none. Secondary address 15 reads the error channel and writes the command channel, and a direct
;; channel is in both of its address's entries. An address above 16, as the 32 a LISTEN or TALK sets until a secondary
;; address comes, is taken modulo 16, so 32 is 0's.
;; In: SecondaryAddress = the secondary address
;; Out: A, X, Channel = the channel, or $FF when the address has none, carry = set when it has none
;; Keeps: Y
;; Entry:
;;   ByCarry = the channel it writes with carry set, reads with carry clear (<FindWriteChannel> enters here)
FindReadChannel = $E9B0

.endscope

.scope Files continued
.scope FindReadChannel

ByCarry = $E9B1

.endscope
.endscope

.scope Files continued

;; Gets the indexes the byte routines use: the active buffer's place in <BufferPositions>, and the channel.
;; In: Channel = the channel
;; Out: A, X = twice the active buffer's number, Y = the channel
BufferIndexes = $E9CC

;; Takes the next byte of the active buffer, and moves its pointer on. In a file's last block, whose last byte's place
;; is known (<ChannelLastByte> not 0), the pointer goes to 0 after that byte, so the zero flag marks it as the buffer's
;; end does.
;; In: Channel = the channel
;; Out: A = the byte, zero = set when the pointer reached 0: the buffer's last byte, or the file's, X = twice the
;;   buffer's number, Y = the channel
GetByte = $E9D4

;; Reads a sequential or program file's next byte.
;;
;; At a buffer's end, the other buffer, which holds the next block, becomes the active one, and the read of the block
;; after it is started in the buffer just emptied. With the file's last byte, the channel is marked to send it with EOI
;; (<CHANNEL_TALK_LAST>).
;; In: Channel = the channel, with two buffers
;; Out: A = the byte
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Jobs::Run>)
ReadByte = $E9F3

;; Writes a byte into a file. When the buffer fills, it goes out: a next block is allocated and linked, the full buffer
;; is started writing, and the channel goes on in its other buffer, its header the new block and its pointer 2.
;; In: A = the byte, Channel = the channel, with two buffers
;; Errors: error 61, <ERROR_FILE_NOT_OPEN>, from <PutByte>; error 72, <ERROR_DISK_FULL>, when no block is free, or 71,
;;   <ERROR_DIRECTORY>, for a bad BAM (<Bam::AllocateNext>); a job's error, 20 to 29; error 20 for a track outside 1 to
;;   35 (<Jobs::Run>)
WriteByte = $EA35

.endscope

.scope Files continued
.scope WriteByte

NextBlock = $EA3B

.endscope
.endscope

.scope Files continued

;; Moves the active buffer's pointer on, and <BufferPointer> with it.
;; In: A = the amount, Channel = the channel
;; Out: A = the new pointer, X = twice the buffer's number, BufferPointer = the new place
;; Uses: Temporary
;; Keeps: Y
AdvancePointer = $EA59

;; Sets the current drive to the one the active buffer's last job was for: bit 0 of its <LastJobs> byte, as of every
;; job code.
;; In: Channel = the channel
;; Out: DriveNumber = the drive, A = the same, X = the buffer
;; Keeps: Y
SetDriveFromBuffer = $EA66

;; Opens a read channel with two buffers on the file whose first block is <Track> and <Sector>, reads its first block
;; and starts the read of its second, and readies its first byte for the bus.
;;
;; The channel's type is set to sequential on drive 0 (<TYPE_SEQUENTIAL>, doubled); OPEN and LOAD set it again for
;; another type or drive 1. The internal channel's users leave it, which does no harm: only <Directory::CloseEntry>
;; reads its drive bit, and never for that channel.
;; In: SecondaryAddress = the secondary address, Track = the first block's track, Sector = its sector, DriveNumber = the
;;   drive
;; Out: Channel = the channel, ChannelByte = the file's first byte
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free; a job's error, 20 to 29; error 20 for a
;;   track outside 1 to 35 (<Jobs::Run>)
OpenReadChannel = $EA72

;; Readies a new channel's two buffers for a file: each buffer's last job is the drive (so <WriteFileBlock> starts its
;; jobs on that drive), the second is marked inactive, both pointers are 2, past the link, and the channel's block count
;; and last byte's place are 0.
;;
;; The second buffer's job byte is set to the drive too, 0 or 1, which <Jobs::Poll> takes as done, so the first
;; <SwapBuffers> to it does not wait.
;; In: Channel = the channel, with two buffers, DriveNumber = the drive
;; Out: X = the channel, A = 0
SetDriveOfBuffers = $EA98

;; Opens a write channel with two buffers for a new file, on the first free block (<Bam::AllocateFirst>), which becomes
;; the active buffer's header.
;;
;; The block is allocated before the channel: a NO CHANNEL then leaves it marked used in the BAM in RAM. The channel's
;; type is set to sequential on drive 0, as by <OpenReadChannel>.
;; In: SecondaryAddress = the secondary address, DriveNumber = the drive
;; Out: Channel = the channel, Track = the first block's track, Sector = its sector
;; Errors: error 72, <ERROR_DISK_FULL>, when no block is free, or 71, <ERROR_DIRECTORY>, for a bad BAM; error 70,
;;   <ERROR_NO_CHANNEL>, when no channel or buffer is free
OpenWriteChannel = $EACE

;; Allocates a write channel with A buffers for the current secondary address, freeing the one it had first.
;; In: A = the buffers, 1 or 2, SecondaryAddress = the secondary address
;; Out: Channel = the channel
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free
GetWriteChannel = $EAE6

;; Allocates a read channel with A buffers for the current secondary address, freeing the one it had first.
;;
;; The channel's buffers go into <ChannelBuffer> and, with two, <ChannelSecondBuffer>, both active as taken:
;; <SetDriveOfBuffers> marks the second inactive. When a buffer can't be had, those taken are given back and the
;; command fails.
;; In: A = the buffers, 0 to 2 (OPEN "#n" asks for none and sets its chosen buffer itself), SecondaryAddress = the
;;   secondary address
;; Out: Channel = the channel, Temporary = $FF
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free
;; Entry:
;;   Allocate = a new channel, the read channel with carry clear, the write channel with carry set
;;     (<GetWriteChannel> enters here)
;;   ForChannel = the buffers in <Temporary> for channel A (<GetMessageBuffers> enters here)
GetReadChannel = $EAF3

.endscope

.scope Files continued
.scope GetReadChannel

Allocate = $EAFE

ForChannel = $EB10

.endscope
.endscope

.scope Files continued

;; Frees both of the current secondary address's channels, the one it reads and the one it writes, with their buffers.
;; Secondary address 15's, the command and error channels, are never freed.
;; In: SecondaryAddress = the secondary address
FreeChannel = $EB32

;; Frees the channel in entry X of <SecondaryChannels>, if it has one: the entry becomes $FF, the channel's buffers are
;; freed (<ReleaseBuffers>), and its bit in <FreeChannels> is set.
;;
;; A direct channel is in both of its address's entries, so <FreeChannel> frees it twice, which does no harm.
;; In: X = the entry
;; Out: Channel = the channel freed, unchanged if none
;; Entry:
;;   Done = returns (<ReleaseBuffers> branches here for its RTS)
FreeChannelEntry = $EB3F

.endscope

.scope Files continued
.scope FreeChannelEntry

Done = $EB5E

.endscope
.endscope

.scope Files continued

;; Frees the current secondary address's read channel (<FreeChannelEntry>).
;; In: SecondaryAddress = the secondary address
FreeReadChannel = $EB5F

;; Frees the current secondary address's write channel (<FreeChannelEntry>).
;; In: SecondaryAddress = the secondary address
FreeWriteChannel = $EB66

;; Frees the current channel's buffers in <BuffersInUse>. The channel's <ChannelBuffer> and <ChannelSecondBuffer> keep
;; their numbers: <GetReadChannel> sets them to $FF when the channel is next taken.
;; In: Channel = the channel
ReleaseBuffers = $EB6E

;; Takes a free buffer: the highest-numbered whose bit in <BuffersInUse> is clear, which it sets. The buffer's job byte
;; is cleared, so a wait on it ends at once.
;;
;; <BuffersInUse> has a bit for each of 16 buffers, buffer n's at bit n of the 16-bit word. Buffers 13 to 15 (the BAMs
;; and the command buffer) are marked in use from the start, so only buffers 0 to 12 are given out. The word is rotated
;; with carry, a 17-bit ring, a bit at a time: 17 times when a buffer is found, which brings it back round with that
;; buffer's bit set, but only 16 times when none is, which leaves it one place short. With every bit set, that puts the
;; carry the routine was entered with into buffer 15's bit. A bug, as in DOS 2.0: <GetReadChannel> calls it with carry
;; clear, so after a NO CHANNEL for want of a buffer, buffer 15 is marked free, and the next call takes it, though it is
;; the command buffer, and clears <JobTracks>' first byte as its job byte.
;; Out: A, X = the buffer's number, negative (A = $FF) when there is none
;; Uses: Temporary+1
;; Keeps: Y
GetBuffer = $EB88

;; Marks a buffer free in <BuffersInUse>, by rotating its 16 bits and carry once round, 17 places, and clearing the
;; buffer's bit on the way.
;; In: A = the buffer's number, in bits 0 to 3; the rest, such as the inactive bit 7, are ignored
;; Out: A = the buffer's number, X = $FF, Y = $F0 + the buffer's number
FreeBuffer = $EBB0

;; Frees the channels of secondary addresses 14 down to 1. An OPEN on secondary address 15 does, before it runs the
;; name as a command (<Open>); secondary address 0's channel and the internal ones stay.
;; Out: SecondaryAddress = 0
FreeAllChannels = $EBC2

;; Frees every channel, of secondary addresses 14 down to 0, whose active buffer's last job was for the current drive:
;; the channels of a drive being initialized.
;; In: DriveNumber = the drive
;; Uses: A, X, Y, Temporary+3, SecondaryAddress, Channel
FreeDriveChannels = $EBCE

;; Finds the first free channel in <FreeChannels>, where bit n is set while channel n is free, and marks it used.
;; Out: A = the channel, Y = the same
;; Errors: error 70, <ERROR_NO_CHANNEL>, when all are used
;; Keeps: X
AllocateChannel = $EBF6

;; CLOSE: closes a secondary address's channel. It doesn't end a command: the error channel keeps its message.
;;
;; Secondary address 0, LOAD's, ends the directory listing and frees its channel and the internal channel. Any other but
;; 15, as 1 to 14, closes a file being written, writing its last block, its directory entry and the BAM, or for a direct
;; channel the BAM alone (the block commands may have changed it), and frees the address's channels. 15 closes every
;; file being written, of secondary addresses 0 to 14, and frees their channels.
;;
;; A bug: 15's loop doesn't check the type, so a direct channel, which is in its address's write entry too, is closed
;; as a file: its buffer is written to the block in its header with a link of 0 (or, with no block there, error 20),
;; and <Directory::CloseEntry> works on whatever entry the channel's <ChannelEntry> last named: one already closed is
;; taken for a replace, and its file's chain is freed.
;; In: SecondaryAddress = the secondary address
;; Errors: those of <CloseWrite>, <Directory::CloseEntry> and <Bam::WriteForChannel>
Close = $EC0F

;; Writes a file's last block, and waits for it: its link is 0, with the last byte's place, the pointer less 1.
;;
;; An empty active buffer (its pointer 2) gets a RETURN, so it is never written empty. That is a file with nothing
;; written, but also one whose length is a multiple of 254: <WriteByte::NextBlock> has already allocated the next block
;; and swapped to it, so the file gains a last block holding a single RETURN. DOS 2.0 instead makes the previous block
;; the last.
;; In: Channel = the channel, with two buffers
;; Out: A = the job's result (0, or <Controller::RESULT_OK>), X = the buffer
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Jobs::Run>)
;; Uses: Y, Temporary
CloseWrite = $EC5E

.endscope

.scope Bam continued

;; Writes the BAM of the drive that the active buffer's last job used, after checking each track's count of free
;; sectors against its bits, and waits for it.
;;
;; The BAM is the drive's BAM buffer (13 or 14), whose job track and header still name track 18, sector 0 from
;; <InitializeDrive>.
;; In: Channel = the channel
;; Out: Track = 18, Sector = 0, A = <Controller::RESULT_OK>
;; Errors: error 71, <ERROR_DIRECTORY>, with the track, when a track's count and bits disagree (<CheckTrackCount>); a
;;   job's error, 20 to 29 (<Jobs::Run>)
;; Uses: X, Y, Temporary..Temporary+5
WriteForChannel = $EC87

.endscope

.scope Files continued

;; Makes the current channel's next byte ready for the bus to send: <ChannelByte> gets it and <ChannelStatus> says it is
;; ready.
;;
;; The DOS works a byte ahead: <Ieee::Talk> sends the byte already in <ChannelByte> and then asks for the next. The
;; error channel's comes from the message, a directory listing's from the listing, a file's from its block, and a direct
;; channel's from its buffer. After the last byte, sent with EOI, only a direct channel goes on, from its buffer's byte
;; 1: the pointer wraps to 0 and is stepped before the read, so byte 0 is skipped; other channels become not ready.
;;
;; The error channel's message is sent without EOI. After its RETURN the pointer goes back to the message's start and
;; the error LED goes off, but the message stays: reading on repeats it. DOS 2.0 sends the RETURN with EOI and resets
;; the message to 00, OK.
;; In: Channel = the channel, SecondaryAddress = the secondary address
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<ReadByte>)
;; Entry:
;;   RandomByte = a direct channel's next byte, after its last wrapping to byte 1 (the block commands enter here)
;;   NextRandom = moves a direct channel's pointer on, then takes the byte (the block commands enter here)
;;   RandomAtPointer = takes the byte at a direct channel's pointer, with the channel in Y and twice the buffer's number
;;     in X, and marks it the last at the channel's last byte (<AcceptByte> and the block commands enter here)
NextByte = $ECD6

.endscope

.scope Files continued
.scope NextByte

RandomByte = $ED1A

NextRandom = $ED2C

RandomAtPointer = $ED2E

.endscope
.endscope

.scope Directory continued

;; Closes a written file's directory entry: reads its block into a buffer of its own, sets its closed bit and block
;; count, and writes the block back, waiting for it.
;;
;; The entry is found from the channel's <ChannelEntry>: its block's sector in bits 0-4, and its place in the block in
;; bits 5-7. A new file's entry was added with its closed bit clear. One with the bit already set is a replace (a save
;; with "@"): the entry keeps its old type and closed bit, the new chain's first block, which <Files::Open> put at the
;; entry's <ENTRY_REPLACEMENT>, goes into the entry, and the old chain is freed (<Bam::FreeChain>), which writes the
;; BAM. Unlike DOS 2.0's, it leaves the replacement's bytes in the entry and doesn't check that there is a new chain.
;;
;; It doesn't check that <Files::GetBuffer> found a buffer: with none, it would run its jobs as buffer $FF, on bytes in
;; buffer 0, and wait for a job the controller never sees.
;; In: Channel = the channel, SecondaryAddress = its secondary address
;; Out: WriteChannel = the channel, SecondaryAddress = as it was, DriveNumber = the file's drive
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Jobs::Run>); those of <Bam::FreeChain>
CloseEntry = $ED53

.endscope

.scope Startup continued

;; Points each buffer's entry in <BufferPositions> at the start of its page, from <BufferPages>, up to drive 1's BAM
;; (buffer 14), and the error message's (buffer 16's) at <ErrorBuffer>. The command buffer's entry, buffer 15's
;; (<CommandPointer>), is left as the zero-page test left it, 0: the command buffer is at $0000.
;; Out: X = twice 15, Y = 15
SetBufferPointers = $EDD6

.endscope

.scope Files continued

;; Moves a read channel on to its file's next block, when the active buffer links to one: the pointer goes to the
;; buffer's last byte and <ReadByte> reads it, which passes the buffer's end.
;; In: Channel = the channel, with two buffers
;; Out: A = 0 with zero set, the pointer 0, when the block is the file's last; else the next block's buffer active, its
;;   pointer 2
;; Errors: <ReadByte>'s
FollowLink = $EDF3

;; Gets the block the current secondary address's read channel has in its active buffer, from the buffer's job header.
;; It ignores <FindReadChannel>'s carry: the caller must know the channel exists.
;; In: SecondaryAddress = the secondary address
;; Out: Track = the block's track, Sector = its sector, JobNumber = the buffer, Channel = the channel
;; Keeps: Y
GetChannelBlock = $EE06

.endscope

.scope Jobs continued

;; Reads <Track> and <Sector> into the buffer of <JobNumber>, and waits for it.
;; In: JobNumber = the buffer, Track = the track, Sector = the sector, DriveNumber = the drive
;; Out: X = the buffer, Y = its job's offset in <JobHeaders>, A = <Controller::RESULT_OK>
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Run>)
ReadTrackSector = $EE1D

;; Writes the buffer of <JobNumber> to <Track> and <Sector>, and waits for it: the job's header and track are set, and
;; the job is run through <Run>.
;; In: JobNumber = the buffer, Track = the track, Sector = the sector, DriveNumber = the drive
;; Out: X = the buffer, Y = its job's offset in <JobHeaders>, A = <Controller::RESULT_OK>
;; Errors: a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Run>)
;; Entry:
;;   WithCode = runs the job code in A, on the drive (<ReadTrackSector> enters here)
WriteTrackSector = $EE21

.endscope

.scope Jobs continued
.scope WriteTrackSector

WithCode = $EE23

.endscope
.endscope

.scope Files continued

;; Opens the internal channel, secondary address 16, to read the file whose first block is <Track> and <Sector>, with
;; its pointer at the first data byte, 2: <OpenReadChannel>'s read of the first byte is undone.
;; In: Track = the first block's track, Sector = its sector, DriveNumber = the drive
;; Out: Channel = the channel, SecondaryAddress = 16, BufferPointer = the first data byte
;; Errors: <OpenReadChannel>'s
OpenInternalRead = $EE36

;; Opens the internal channel, secondary address 16, to write a new file (<OpenWriteChannel>).
;; In: DriveNumber = the drive
;; Out: Channel = the channel, SecondaryAddress = 16, Track = the first block's track, Sector = its sector
;; Errors: <OpenWriteChannel>'s
OpenInternalWrite = $EE42

.endscope

.scope Directory continued

;; Adds a block to the directory when its last block is full: allocates a free sector on track 18, links the last
;; block to it and writes that block, then empties the buffer for the new block.
;;
;; The directory never leaves track 18: <Bam::AllocateNext> is entered at its search, after its start, with the
;; directory's interleave, 3, in <SectorInterleave>, and reports DISK FULL when track 18 is full. The buffer is left
;; holding the new block's contents, all 0 but its link (0 and $FF, a last block), with its header still the old
;; block's; the caller adds the entry and writes the block with <Jobs::WriteTrackSector>.
;; In: SecondaryAddress = the address of the channel reading the directory, its last block in the active buffer
;; Out: Track = the new block's track, Sector = its sector, JobNumber = the buffer, the buffer's pointer = 2
;; Errors: error 72, <ERROR_DISK_FULL>, when track 18 is full, or 71, <ERROR_DIRECTORY>, for a bad BAM
;;   (<Bam::AllocateNext>); a job's error, 20 to 29; error 20 for a track outside 1 to 35 (<Jobs::Run>)
NewBlock = $EE49

.endscope

.scope Files continued

;; Sets the active buffer's pointer, and <BufferPointer> with it.
;; In: A = the place in the buffer, Channel = the channel
;; Out: A = the place, X = twice the buffer's number, BufferPointer = the place
;; Uses: Temporary
;; Keeps: Y
SetPointer = $EE89

;; Frees the error channel's buffers and gives it A new ones, as <GetReadChannel> gives a channel. Nothing calls it: the
;; error channel reads the message in <ErrorBuffer>, buffer 16, which is no buffer <Files::GetBuffer> gives, and
;; <ReleaseBuffers> would free buffer 0 for it, as <FreeBuffer> takes only a number's low four bits.
;; In: A = the buffers, 1 or 2
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no buffer is free
GetMessageBuffers = $EE9B

;; Frees the internal channels, secondary address 16's: the one it reads and the one it writes.
;; Out: SecondaryAddress = 16
FreeInternalChannels = $EEA9

;; Gets the active buffer's pointer, and sets <BufferPointer> to the place it points at.
;; In: Channel = the channel
;; Out: A = the pointer, the place in the buffer, X = twice the buffer's number, BufferPointer = the place
;; Keeps: Y
GetPointer = $EEB0

;; Reads byte A of the active buffer, without moving its pointer.
;; In: A = the place in the buffer, Channel = the channel
;; Out: A = the byte, X = the buffer, Y = 0
;; Uses: Temporary+2..Temporary+3
PeekByte = $EEBE

.endscope


;; Each buffer's page, 15 of them, by its number: the data buffers 0-12, in the four buffer chips past the job queue's
;; page, then the BAMs' (<Drive0Bam>, <Drive1Bam>). The command buffer (15) and the error message (16) have none.
BufferPages = $EECE

.scope Bam continued

;; Marks the block <Track> and <Sector> free in the BAM of the current drive: its bit is set and its track's count of
;; free sectors goes up by one.
;;
;; Unlike <MarkUsed>, it doesn't check the block's bit first: freeing a block already free counts it twice, and the
;; next check of the track's count against its bits (<CheckTrackCount>) reports error 71, DIR ERROR.
;; In: DriveNumber = the drive, Track = the track, Sector = the sector
;; Out: BamPointer = the drive's BAM, X = $FF, Y = the offset of the sector's byte in the BAM
;; Uses: A, Temporary
MarkFree = $EEDD

;; Lights the LED of the drive in <DriveNumber> and turns the other's off.
;; In: DriveNumber = the drive
;; Keeps: X, Y
TurnOnActivityLed = $EF0A

.endscope

.scope Directory continued

;; Lists the directory as a BASIC program for LOAD "$", through a read channel with one buffer.
;;
;; The program's first two bytes are its load address, `LISTING_LOAD_ADDRESS`. Then each line is a link word
;; (`LINK_PLACEHOLDER`), its line number, the line's 27 bytes of text from <ListingLine> and a 0: 32 bytes with the line
;; number's two, so a buffer holds eight lines. The first line is the disk's header, which <Files::LoadDirectory> has
;; built with <HeaderLine>; the others come from <NextLine>, until the `BLOCKS FREE.` line, then the zero bytes that
;; end the program. The header's text is two bytes shorter than the others', which makes room for the load address, so
;; the first buffer holds eight lines as well.
;;
;; The header's line number is <DriveNumber> as the listing starts (DOS 2.0 takes it from <BlockTotal>, which its
;; header routine sets): when a search of both drives found nothing on the first, that is the second drive's number,
;; under the first drive's header.
;;
;; A slip: after <Files::SetPointer> has set the buffer's pointer to 0, a second store of 0 goes to <BufferPositions>
;; plus the buffer's number, not twice it, so it lands in the pointer of the buffer numbered half as much (rounded
;; down): in its place for an even buffer, in its page for an odd one. DOS 2.0 dropped the store.
;; In: DriveNumber = the drive, ListingLine = the header's text, with the internal channel's search at the first
;;   matching entry
;; Out: A = <DataByte>, the channel's buffer full, or holding all of the listing, with its pointer at 0, the listing
;;   active and the channel ready to talk
;; Errors: 70, NO CHANNEL, when no channel or buffer is free; and the errors of reading the directory
;; Entry:
;;   FillBuffer = fills the active buffer with the next lines, from the next entry (<NextListingByte> enters here for
;;     each buffer after the first)
StartListing = $EF28

.endscope

.scope Directory continued
.scope StartListing

;; Puts the lines of the next entries into the active buffer, until it is full or the entries end.
;;
;; <Files::PutByte> sets zero when it fills the buffer, so a line's last byte, the 0, ends the loop at the end of
;; the eighth line.
FillBuffer = $EF76

;; Makes the filled buffer ready to read: its pointer goes back to 0, the listing is marked active and the channel
;; is ready to talk, and A is <DataByte>. The buffer is full, or has the end of the listing in it.
BufferFull = $EF99

.endscope
.endscope

.scope Directory continued

;; Puts the 27 bytes of the listing line's text, from <ListingLine>, into the active buffer.
;; Out: Y = `LISTING_TEXT_LENGTH`
;; Errors: 61, FILE NOT OPEN, when there is no active buffer
PutLineText = $EFE2

;; Gives the listing's next byte, from the active buffer, and when that was the buffer's last, makes the buffer ready
;; for the lines after it.
;;
;; At the end of the last buffer the channel's status becomes <CHANNEL_TALK_LAST>, so the byte goes out with EOI; before
;; it, <StartListing::FillBuffer> refills the buffer, whose pointer has wrapped to 0.
;; Out: A = the byte (but see Refill)
;; Errors: 61, FILE NOT OPEN, from the refill's <Files::PutByte>, and the errors of reading the directory for the next
;;   lines
NextListingByte = $EFF0

.endscope


;; The 901468-07 chip's first byte.
HighRom = $F000

.scope Bam continued

;; Adds up the free blocks of <DriveNumber>'s disk, from the free count of each track in its BAM (<BamPages>), and puts
;; the sum in <BlockTotal>. The directory track, 18, is left out, as the directory's own: the listing's `BLOCKS FREE.`
;; counts only the blocks a file can have.
;;
;; DOS 2.0 counts up to the last track; this one counts the 34 tracks down in <Temporary>+2.
;; In: DriveNumber = the drive
;; Out: BlockTotal = the free blocks, low byte then high; X = the drive, Y = 0
CopyFreeBlocks = $F00A

.endscope

.scope Commands continued

;; Runs the string in <CommandBuffer>, which the PET sent to the command channel, or which came with an OPEN of
;; secondary address 15 (<Files::Open>). Its first letter is looked up in <CommandLetters>; C, R, S and N have their
;; names parsed first (<ParseNames>), and the handler is reached through <CommandRoutinesLow> and
;; <CommandRoutinesHigh>. Each handler ends the command itself, usually with <Finish>, which returns to this routine's
;; caller, or with <Fail>, which never returns.
;;
;; DOS 2.0 sets the error channel to OK first, and sends a file name that came with an OPEN here too; DOS 1.2's
;; <Files::AcceptByte> sends one to <Files::Open> itself.
;; In: CommandPointer = the string's length (the low byte of the command buffer's pointer: the buffer starts at 0)
;; Errors: 31, SYNTAX ERROR, when the letter is not a command's, through <Fail>; those of <Prepare> and
;;   <ParseNames>; and each command's own
Execute = $F044

.endscope

.scope Commands continued
.scope Execute

;; Found: <CommandNumber> = the command's index. From <FIRST_PARSED> on (C, R, S, N) the names are parsed first.
Found = $F05D

.endscope
.endscope

.scope Commands continued

;; Ends a command successfully: the message 00, OK, with track 0 and sector 0, and the command buffer's count cleared.
;; The error LED goes off, <LastDrive> = <DriveNumber>, so that the next name without a drive goes to this drive, and
;; the internal channel is freed (<Files::FreeInternalChannels>), whose return ends the command: the handlers jump
;; here, so it returns to the command's caller.
;;
;; DOS 2.0 first ends the command with an error that a command left in <PendingError>; DOS 1.2 never reports one.
;; Entry:
;;   Report = ends with message A, <Track> as its first number and Y as its sector (<Scratch> comes here with 1,
;;     `FILES SCRATCHED`, and the count in <Track>); Y also goes into the command buffer's count
Finish = $F075

.endscope

.scope Commands continued
.scope Finish

;; Ends with message A: <Track> and Y as its numbers, and Y the command buffer's count.
Report = $F07A

.endscope
.endscope

.scope Commands continued

;; Ends a command with error A: track and sector 0 in the message, then the error channel's handling in
;; <Errors::Abort>, which lights the error LED, frees the internal channel and goes back to the idle loop. It never
;; returns.
;; In: A = the error number, in BCD
Fail = $F090

;; Finds the drive of a string that names at most a drive (I, V, and OPEN of "$" read as a file). <FileNameStart> is the
;; place before the ':', where a drive's digit is, or 0 when there is no ':'; then <FindDrive> sets <DriveNumber>.
;; In: Y = 0, as <Prepare> leaves it
;; Out: DriveNumber = the drive, Structure = $FF when none was given, else 0
ParseDriveOnly = $F099

;; Works out the names of a string with ':' and perhaps '=': each name's start in <FileNameStart>, the counts in
;; <FirstStreamEnd> and <SecondStreamEnd>, <SecondStreamStart>, and <Structure>, the string's shape. A command's names
;; are two lists ("streams"): those before the '=' and those after it, as in C0:NEW=0:OLD1,0:OLD2.
;;
;; <Structure>'s bit 7 means a pattern ('*' or '?') in the first names, bit 6 more than one first name, bit 5 first
;; names given; bits 3, 2 and 1 are the same for the second names, and bit 0 means no second names. A bit that the
;; command's byte of <CommandPatterns> forbids is a syntax error.
;;
;; A bug DOS 2.0 put right: the check takes A as <Structure>, which it is only after second names. Without an '=', A
;; is 0 there, and nothing is forbidden: C and R without '=' and N with a pattern get past the parser.
;; Entry:
;;   Equals = with <FileNameStart> set, scans for '=' from Y (<Files::LoadDirectory> comes here)
;; Out: X = the command's number, A = 0
;; Errors:
;;   30 = SYNTAX ERROR, the shape is forbidden for the command; <PendingError> holds the clashing bits, which no
;;     routine reports (B-A uses the byte as a flag of its own)
;;   34 = SYNTAX ERROR, no ':' or a ',' before it
ParseNames = $F0AB

.endscope

.scope Commands continued
.scope ParseNames

;; No ':', or a ',' before it: 34 SYNTAX ERROR, no file given.
NoName = $F0B6

;; Y is past the ':' and X its commas: <FileNameStart> = the place before the ':', where the drive is.
AfterColon = $F0BB

;; With <FileNameStart> set (<Files::LoadDirectory> comes here): scans on for '='. Bit 6 if there is more than one
;; first name.
Equals = $F0C2

.endscope
.endscope

.scope Commands continued

;; Scans <CommandBuffer> from Y to <CommandLength> for the character A. On the way it puts the start of each name after
;; a ',' into <FileNameStart>+1,X, and marks the names with '*' or '?' by setting bit 7 of their <FileNameTrack> entry
;; (<PatternFlag> counts the pattern characters, and becomes $80 once one is marked). Each ',' passed adds 1 to X; when
;; X reaches <FILE_NAME_COUNT>-1 the scan stops as if the character were not there. Then <FileNameStart>+1,X =
;; <CommandLength>, the end of the last name: with X at 4, the fifth name's end goes past the table, into
;; <FileNameEntry>'s first byte.
;; In: A = the character to find, X = the index of the name being scanned, Y = where to start
;; Out: Y = the place just past the character, or 0 with zero set when it was not found; X = X in + the commas passed;
;;   A = Y
ScanFor = $F117

.endscope

.scope Commands continued
.scope ScanFor

;; The next character; the string's end is the not-found case.
Next = $F119

;; The last name's end, <CommandLength>, goes into <FileNameStart>+1,X, with its pattern mark.
Found = $F149

.endscope
.endscope

.scope Commands continued

;; Sets <CommandLength> from the command buffer's count (<CommandPointer>, the low byte of its pointer), without a
;; RETURN at the end (or one before the last character). More than <COMMAND_LENGTH_MAX> characters is a 32 SYNTAX
;; ERROR, line too long, with <CommandNumber> = $FF: <Files::AcceptByte> stores up to 41. Then clears the parser's
;; tables.
;;
;; DOS 2.0 also clears <FileType> here.
;; Entry:
;;   ClearTables = with Y = 0, clears the buffer's count, <MatchType>, the name counters, <PatternFlag> and
;;     <PendingError>, and the file name tables (<Files::LoadDirectory> enters here to search by name alone)
;; Out: A = 0, X = 0, Y = 0, CommandPointer = 0
;; Errors: 32 = SYNTAX ERROR, the command is too long, through <Fail>
Prepare = $F159

.endscope

.scope Commands continued
.scope Prepare

;; Clears the buffer's count, <MatchType>, <NameIndex>, <SecondStreamStart>, <FirstStreamEnd>, <SecondStreamEnd>,
;; <PatternFlag> and <PendingError> to Y, 0, and the <FILE_NAME_COUNT> entries of each file name table
;; (<FileNameStart>, <FileNameEntry>, <FileNameDrive>, <FileNameTrack> and <FileNameSector>). <Files::LoadDirectory>
;; enters here to search by name alone.
ClearTables = $F181

.endscope
.endscope

.scope Commands continued

;; Takes only the first name, for N and OPEN, whose ',' parts are not names: <FirstStreamEnd> = <SecondStreamEnd>, and
;; <SecondStreamEnd> and <SecondStreamStart> = 1. Falls into <SetDrives>, for that one name.
;; Out: FileNameDrive, FileNameStart = for the first name
SetFirstDrive = $F1A3

;; Sets each name's drive, for names 0 to <SecondStreamEnd>-1: <DriveOfName>'s drive goes into <FileNameDrive>, bit
;; 7 set if it was not given, and <FileNameStart> is moved past its ':'. A name without a drive takes the drive of the
;; name before it, and the first <LastDrive>, the drive of the last command: so in C1:NEW=OLD1,0:OLD2,OLD3, OLD1 takes
;; drive 1 and OLD3 drive 0, each marked as defaulted.
;; Out: FileNameDrive, FileNameStart = for every name; NameIndex = the last name's index; Y = its drive
SetDrives = $F1AD

.endscope

.scope Commands continued
.scope SetDrives

;; Each name, <NameIndex> keeping the index, and Y the drive it defaults to.
Next = $F1B1

.endscope
.endscope

.scope Commands continued

;; Finds the drive in a name. A "0:" or "1:" there gives its drive; a ':' alone, or another character before the ':',
;; gives the default drive; a name with no ':' gives the default drive with bit 7 set, as defaulted.
;; In: A = the place of a name in <CommandBuffer>, Y = the default drive (bit 0; bit 7 is ignored)
;; Out: Y = the drive, with bit 7 set when it was not given; A = X = the place past the ':' when there is one, else the
;;   place as it came in
DriveOfName = $F1C5

;; Sets <DriveNumber> for a command with at most a drive, from the character at <FileNameStart> or else the string's
;; last character, '0' or '1'. With neither, the drive is <LastDrive>, the last command's, and <Structure> = $FF. Then
;; lights the drive's LED (<Bam::TurnOnActivityLed>), which returns to the caller.
;;
;; DOS 2.0 tests each character with <DriveDigit>; DOS 1.2 compares it here.
;; In: FileNameStart = where the drive's digit may be
;; Out: DriveNumber = the drive, Structure = $FF when none was given, else 0
FindDrive = $F1EC

.endscope

.scope Commands continued
.scope FindDrive

;; <DriveNumber> = bit 0, and the LED.
Found = $F20B

.endscope
.endscope

.scope Directory continued

;; Changes <DriveNumber> to the other drive, 0 or 1: a search of both drives goes on to the other one.
;; In: DriveNumber = the drive
;; Out: DriveNumber = the other drive, A = it, with zero set for drive 0
;; Keeps: X, Y
ToggleDrive = $F212

.endscope

.scope Commands continued

;; Takes the file type off the names. With second names, the last is taken off (<SecondStreamEnd> down one) as a file
;; type: its first letter is looked up in <TypeFirstLetters> and <MatchType> = the type's number times 2, the way the
;; type sits in a found name's <FileNameDrive> (bits 1 to 4). Without second names, or for a letter not there (D is not
;; looked for), <MatchType> = 0, any type: S0:*=P scratches only the programs.
;; Out: MatchType = the type times 2, or 0
TakeType = $F21B

;; Tells whether a character is '0' or '1', a drive's digit.
;; In: A = a character
;; Out: A = 0 or 1 for '0' or '1' with negative clear; any other character comes back with bit 7 set and negative set
;; Keeps: X, Y
DriveDigit = $F23D

.endscope

.scope Directory continued

;; Chooses the drives to search for the stream's names: <DriveNumber>, the drive to search first, and <DriveSearches>,
;; how many more passes the search makes, each on the other drive. Each name adds a bit to a mask, which picks an entry
;; of <SearchOrder>: bit 0 for a name on drive 0 and bit 1 on drive 1, or bits 2 and 3 for a drive only defaulted.
;; Names that give their drives search only those (both, for names on both); a defaulted drive searches it first and
;; then the other. Ends by lighting the drive's LED.
;;
;; DOS 2.0 also checks each drive to search for a changed disk and reads its BAM again; DOS 1.2 leaves that to the I
;; command.
;; Out: DriveNumber = the drive to search first, DriveSearches = 0, 1 or 2, DriveSearchFlag = 0
;; Keeps: Y
ChooseDrives = $F24A

;; For each mask of drives the names ask for, 1 to 15 (bits 0 and 1 name drives 0 and 1, bits 2 and 3 the same drives
;; by default): bits 0 and 1 are the passes after the first, each on the other drive; bit 6 set means start on the first
;; name's drive, else bit 7 is the drive. Two passes after the first, for defaulted names on both drives, make a first
;; pass that matches each name only on its own drive (<MatchEntry>).
SearchOrder = $F28A

;; Looks up every name of the stream on the drives <ChooseDrives> picks, filling the tables (<FileNameTrack>,
;; <FileNameSector>, <FileNameDrive>, <FileNameEntry>) for each found, until all are or the passes end. C and R use it.
;;
;; A name with a pattern is never found (<NextUnfound>), so it would match the same entry again and again. The parser
;; checks patterns only in a command with "=" (<Commands::ParseNames>), so C0:X* or R0:X* reaches here with one, and
;; with a file that matches it the drive hangs (seen in the emulator).
;; Out: Found = nonzero when every name was found
;; Errors: those of reading the directory
FindAll = $F299

;; Finds the next entry that matches any name of the stream, after the one last found, whose block (<SearchSector>) is
;; read again; its details go into the name's tables. With <MatchType> set, only a file of that type matches. A search
;; that ends on one drive goes on to the other while <DriveSearches> allows, and leaves <DriveNumber> there.
;; Entry:
;;   First = finds the first matching entry, from the start of the directory (OPEN, LOAD "$" and S enter here)
;;   Next = goes on with the search without reading the block again (the directory listing enters here)
;; Out: negative = clear when an entry matched, set when no entry is left to match; X = the matching name's index, as
;;   in <EntryFound>
;; Errors: those of reading the directory
FindFile = $F2D0

.endscope

.scope Directory continued
.scope FindFile

;; Finds the first matching entry, from the start of the directory (OPEN, LOAD "$" and S enter here).
First = $F2E1

;; Finds the next matching entry, going on with the search without reading the block again (the directory listing
;; enters here).
Next = $F2F5

.endscope
.endscope

.scope Directory continued

;; Compares the entry at <BufferPointer> with each name of the stream not yet found, on its drive, with '?' (any
;; character) and '*' (any rest) as patterns. On a match <EntryFound> = the name's index, and the name's tables get the
;; entry's place (<FileNameEntry>: its offset's top three bits and its block's sector), its file's type and state
;; (<FileNameDrive>), and its first block (<FileNameTrack>, keeping the pattern bit, and <FileNameSector>); then
;; <NextUnfound> runs again. <PatternFlag> is cleared, then set to the matched name's pattern bit.
;;
;; A name's drive must be this drive; a defaulted name matches on the other drive too, except on the first pass of a
;; search of both drives for defaulted names (<DriveSearches> = 2), which keeps to each name's own drive.
;;
;; DOS 1.2 walks the entry's name and DOS 2.0 the name given, with the same result but for a '*' that meets a '*' in
;; the entry's name: here it is an equal character, not the rest.
;; Out: EntryFound = the matching name's index, or $FF for none; Found = as <NextUnfound> leaves it
MatchEntry = $F314

.endscope

.scope Directory continued
.scope MatchEntry

;; Characters that differ: a match only if the name given has a '*' there, which matches the rest.
NotEqual = $F3AB

.endscope
.endscope

.scope Directory continued

;; Finds a name of the stream still to be found, from the last down: one whose <FileNameTrack> is 0 (not found yet) or
;; has bit 7 set (a pattern, which may match more entries, so is never done). <Found> = 0 when there is one, and $FF
;; when every name is found; through `Continue`, <Found> is left as it was when none is left.
;; Entry:
;;   Continue = goes on below the name at <SecondStreamStart>, leaving <Found> as it is
;; Out: zero = set when a name is left, clear when none is; SecondStreamStart = the name's index ($FF for none), and X
;;   the same when a name is left
NextUnfound = $F3B4

.endscope

.scope Directory continued
.scope NextUnfound

;; The name below; none left returns, with zero clear.
Continue = $F3BC

.endscope
.endscope

.scope Directory continued

;; Searches <DriveNumber>'s directory, track 18 from sector 1, through the internal channel, for an entry in use or,
;; with <FreeEntryIndex> 1, a free one. Each block holds eight entries of 32 bytes, and links to the next; a link to
;; track 0 ends the directory. A search notes the first free entry it passes, in <FreeEntrySector> and
;; <FreeEntryIndex>, for a new file to take; a search for a free entry returns there.
;; Entry:
;;   Again = reads the block of the entry last found (<SearchSector>) again, and goes on after it
;;   Next = goes on with the entry after the last one found, in the block in the channel
;; In: DriveNumber = the drive, FreeEntryIndex = 0 to find entries in use, 1 to find a free one
;; Out: zero = clear when an entry was found, set at the directory's end; BufferPointer = the entry found; for an entry
;;   in use, EntryOffset = its offset in its block and SearchSector = its block's sector; for a free one,
;;   FreeEntrySector = its block's sector and A = FreeEntryIndex = its offset; EntryFound = $FF
;; Errors: those of reading the directory
Search = $F3CE

.endscope

.scope Directory continued
.scope Search

;; Reads the block of the entry last found again (track 18, sector <SearchSector>), with the pointer at the entry.
;; Falls into <Next>.
Again = $F419

;; The entry after the one at the pointer: 32 bytes on, or the next block after the eighth.
Next = $F429

;; Found: <EntryOffset> and <SearchSector> keep its place; A = the sector, never 0, so zero is clear.
Found = $F441

.endscope
.endscope

.scope Commands continued

;; Copies a name from <CommandBuffer> into a buffer at its pointer, and pads it with shifted spaces ($A0) to a field of
;; A bytes: a directory entry's 16-character name (<Directory::AddEntry>, R), or the 27 bytes of a disk's label (N). A
;; name is at most 16 characters (<FindNameEnd>); one longer than the field is copied whole, without padding.
;; In: A = the field's length, X = the name's place in <CommandBuffer>, Y = the buffer's number
;; Out: BufferPointer = the buffer's pointer, the field's start; Y = the bytes written
CopyName = $F44D

;; Copies the bytes of <CommandBuffer> from X up to <StringEnd> (at least one) into buffer Y, from its pointer
;; (<BufferPositions>) on, stopping after 256 bytes (the buffer's end only from a pointer of 0).
;; In: X = the place of the first byte, Y = the buffer's number, StringEnd = the place after the last
;; Out: BufferPointer = the buffer's pointer, Y = the bytes copied, X = StringEnd (unless the 256 bytes ran out)
CopyToBuffer = $F466

.endscope

.scope Directory continued

;; Writes the directory entry of the file being opened for writing, in the first free slot or, when there is none, in a
;; new block: its type, first track and sector and name. The file name tables then hold the entry's place.
;;
;; The OPEN's search of the directory, through the internal channel, noted the first free slot it passed
;; (<FreeEntrySector>, <FreeEntryIndex>). When that search was on the name's drive, the slot is used, or the search goes
;; on for one; on the other drive, the name's drive is searched from its start. The entry's type lacks its closed bit
;; until the file is closed (<CloseEntry>). Of the bytes after the name, those of the replacement block and the block
;; count are cleared; the seven between (three of them DOS 2.0's relative file's) are left as the slot had them.
;; In: Track = the file's first track, Sector = its first sector, FileType = its type, Commands::NameIndex = the name's
;;   index in the file name tables, with its drive in bit 0 of <FileNameDrive> and its place in <FileNameStart>,
;;   Channel = its channel, SecondaryAddress = its secondary address
;; Out: FileNameTrack, FileNameSector = the file's first block, FileNameEntry = the entry's place (its offset's top
;;   three bits and its block's sector), FileNameDrive = the type times 2 and the drive, X = the name's index
;; Errors: 72, DISK FULL, from <NewBlock>; and the errors of reading and writing the directory
;; Keeps: Channel, SecondaryAddress
AddEntry = $F482

.endscope

.scope Commands continued

;; Finds where the name at X in <CommandBuffer> ends: at a ',' or '=', the command's end, or after 16 characters, the
;; most a file's name has (<Directory::NAME_LENGTH>).
;; In: X = the name's place
;; Out: StringEnd = the place after the name, NameLength = its length, A = X
;; Keeps: X, Y
FindNameEnd = $F52F

.endscope

.scope Commands continued
.scope FindNameEnd

;; Each character, until a ',' or '='; the 16th or the command's last ends the name too.
Next = $F535

.endscope
.endscope

.scope Directory continued

;; Builds the directory listing's next line in <ListingLine> (<BuildLine>), keeping <SecondaryAddress> and <Channel>
;; across it: the listing's own channel is the one being read.
;; Out: carry = clear after the last line, BlockTotal = the line's number
;; Errors: those of reading the directory
NextLine = $F551

;; Builds the next line on the internal channel: the next entry's line or, after the last, the blocks-free line (carry
;; clear). The line's number goes in <BlockTotal>: a file's blocks, or the drive for a header.
;;
;; A listing of both drives steps through <DriveSearchFlag>: <FindFile> sets it to 1 when the search moves to the other
;; drive with a match there, and then the first drive's blocks-free line comes next ($FF after it), then the other
;; drive's header (0 after it), then its entries.
;;
;; A bug DOS 2.0 put right: after the last entry the blocks-free line comes at once, without that check. When the second
;; drive has no match, the listing ends with its blocks free alone: the first drive's blocks-free line, and the second
;; drive's header, are left out.
;; Out: carry = clear after the last line
;; Errors: those of reading the directory
BuildLine = $F561

;; Fills <ListingLine>'s `LISTING_TEXT_LENGTH` bytes with spaces. The line is kept in the end of drive 0's BAM page
;; (<BamPages>), past the bytes the BAM sector uses.
;; Out: A = a space, Y = 0
;; Keeps: X
BlankLine = $F623

;; Builds the listing's header line from the drive's BAM in RAM: reverse on, then the disk's name in quotes, a space,
;; and the label's next four bytes, its ID and the two after it. The bytes are copied as they are: the name's padding
;; stays shifted spaces (DOS 2.0 turns them into spaces, and shows the format's letter too). The caller sets the line's
;; number.
;; In: DriveNumber = the drive
;; Out: BufferPointer = the drive's label, X = the drive, Y = $FF, Temporary = $FF
HeaderLine = $F62E

;; Builds the line `BLOCKS FREE.` in <ListingLine>, with the drive's free blocks as its number
;; (<Bam::CopyFreeBlocks>).
;; In: DriveNumber = the drive
;; Out: BlockTotal = the free blocks
FreeLine = $F65D

;; The text `BLOCKS FREE.`, `BLOCKS_FREE_LENGTH` characters.
FreeText = $F66E

.endscope

.scope Files continued

;; OPEN: takes the name sent and opens a channel for it, by the mode and type the name gives, then ends the command
;; (<Commands::Finish>). For secondary address 15 the name is a command: every channel of secondary addresses 1 to 14
;; is freed (<FreeAllChannels>), and the command runs (<Commands::Execute>).
;;
;; The name is in the command buffer, as <AcceptByte> took it: "[@][drive:]name[,type[,mode]]". The replace takes the
;; buffer's first byte as its "@", and without a ':' that stays part of the name. "*" with secondary address 0 loads the
;; last program loaded or saved (not one saved with "@"), or with none yet the first program found; "$" lists the
;; directory (secondary address 0) or reads it as a sequential file (others); "#" opens a direct channel (<OpenDirect>).
;; Secondary addresses 0 and 1, LOAD and SAVE, read and write a program file; the others read a sequential file unless
;; the name's second part gives a type (its first letter: S, P or U; another is S) and its third a mode (R, W or M;
;; another is R). Without a ':' the parts are counted twice, so a two-part name's second part is both its type and its
;; mode: FOO,W is a sequential file opened to write, where 0:FOO,W opens one to read (seen in the emulator). A file to
;; write must not exist, unless the command starts with "@", which replaces it; one never closed is deleted first,
;; though the blocks it holds are not given back.
;;
;; How DOS 1.2 differs from DOS 2.0, apart from relative files and append:
;; - Without a type, a secondary address from 2 on reads only a sequential file: a program needs ",P".
;; - M (modify) takes the way of a write: a file never closed is opened to read, but a closed one is 63, FILE EXISTS
;;   (or replaced, with "@"), and a missing one is created and written.
;; - The pattern a name to write must not have is checked in <PatternFlag>, which the search has reset
;;   (<Directory::MatchEntry>): a name with '*' or '?' is refused only when it matched a file, or when the search
;;   compared no entry; one that matches nothing is created, under its pattern.
;; - The new file's write channel is opened on <DriveNumber>, the drive the search ended on, not set from the name: a
;;   name with a defaulted drive that neither drive has ends the search on the second drive, so the file's blocks are
;;   taken there, while <Directory::AddEntry> writes its entry on the name's own drive.
;; In: SecondaryAddress = the secondary address, CommandBuffer = the name, as sent, CommandPointer = its length
;; Errors: 30, SYNTAX ERROR, for a ',' before the ':'; 33, SYNTAX ERROR, for a pattern to write; 60, WRITE FILE
;;   OPEN, for a file never closed, to read; 62, FILE NOT FOUND, for a file to read that is not there; 63, FILE
;;   EXISTS; 64, FILE TYPE MISMATCH; and any the directory search, the initialization, the channel's opening and the
;;   allocation of its first block give (70, NO CHANNEL, and 72, DISK FULL, among them)
Open = $F67A

.endscope

.scope Files continued
.scope Open

;; ...and closed; otherwise 60, WRITE FILE OPEN.
Found = $F7D4

.endscope
.endscope

.scope Files continued

;; Opens the directory for a LOAD, secondary address 0: parses the pattern ("$", "$0" or "$0:name", with "=type") and
;; starts the listing, a BASIC program the PET lists, leaving its first byte ready. Unlike a command, it does not end
;; through <Commands::Finish>: the error channel's message stays, and the internal channel stays open for the listing.
;;
;; "$" alone lists every file on the last drive used and then the other; "$0" or "$1" every file on that drive (DOS 2.0
;; initializes the drive first); a name lists the files that match it.
;; In: CommandBuffer = the name, CommandLength = its length, Y = 0
;; Errors: those of searching the directory and of the listing (<Directory::StartListing>)
LoadDirectory = $F851

.endscope

.scope Commands continued

;; The N command: formats a disk and gives it a name and an ID (N0:NAME,ID), or clears the directory and BAM of a disk
;; already formatted, keeping its ID (N0:NAME).
;;
;; The drive is the digit before the ':', or <LastDrive> without one (the 33 the code checks for, a name whose drive was
;; defaulted, cannot happen: the parser's first name always has its ':'). With an ID after the name's ',', the ID goes
;; into the drive's <DiskId> and the disk is formatted (<Format>); without one, the drive is initialized
;; (<Bam::InitializeDrive>, which frees its channels and reads its ID). Either way the BAM's page is cleared and written
;; to every block of track 18 from 2 to 19, three sectors apart, then to 18/1 as the directory's empty first block (a
;; link of 0 and $FF); then a new BAM is built in it (<Bam::BuildEmpty>, every block free; then 18/0 and 18/1 marked
;; used) with the label (the name, the ID and two spaces) and written to 18/0. The command ends by jumping to <Finish>,
;; which returns to the caller.
;;
;; Unlike DOS 2.0's, there is no format letter to check or write. With an ID, no channel is freed first, so a channel
;; open on the drive keeps its buffers, and <Format> takes buffers 0 and 1 whoever holds them.
;; In: CommandBuffer = the command, with the drive, the name and perhaps the ID
;; Errors: 21, READ ERROR, for a format that fails (<Format>); those of initializing the drive and of writing the
;;   blocks (26, WRITE PROTECT ON, for one); the parser's 34 and 30 before the command runs
New = $F8C8

;; The S command: scratches (deletes) files, S0:NAME1,NAME2..., with patterns, and with =P (or S or U) after the names
;; to scratch only files of that type (<TakeType>; =D is not looked for, so it scratches every type). Each matching
;; entry is deleted and its block written at once (<Directory::DeleteEntry>), then the file's chain is freed
;; (<Bam::FreeChain>, which writes the BAM), unless the file was never closed (its blocks stay as the BAM has them until
;; a V). Ends with message 01, `FILES SCRATCHED`, its track the count of files, through <Finish>'s entry that takes the
;; message in A, which returns to the caller.
;;
;; Unlike DOS 2.0's, it scratches open files too, and DOS 1.2 has no locked files or side sectors.
;; Errors: those of the search and of reading and writing the directory, the chains and the BAM (71, DIR ERROR, for a
;;   track whose count no longer matches its bits); the parser's 34 and 30 before the command runs
Scratch = $F973

.endscope

.scope Bam continued

;; Frees a chain of blocks from <Track> and <Sector> along their links: each block is freed in the BAM (<MarkFree>) and
;; read, on the internal read channel, for its link to the next. At the last block (a link to track 0), the BAM is
;; checked and written (<WriteForChannel>) and the channel freed. S uses it for a file's blocks.
;;
;; DOS 1.2's <MarkFree> counts a block free whatever its bit was, so a chain with a block already free leaves its
;; track's count one too high, and the BAM's check fails with 71.
;; In: DriveNumber = the drive, Track = the first block's track, Sector = its sector
;; Errors: those of reading the chain (20, READ ERROR, for a link to a track off the disk), 71, DIR ERROR, when a
;;   track's count of free blocks does not match its bits, and those of writing the BAM
FreeChain = $F9B6

.endscope

.scope Directory continued

;; Deletes the directory entry at <BufferPointer> (its type and its first block's track set to 0), and writes its block
;; back and waits for it.
;;
;; The block written is <JobNumber>'s buffer, which the search set; the active buffer the routine looks up is not used.
;; DOS 2.0's clears only the type.
;; In: BufferPointer = the entry, JobNumber = the buffer that holds its block, Track = the block's track,
;;   Sector = its sector, DriveNumber = the drive
;; Errors: those of writing the block
DeleteEntry = $F9DE

.endscope

.scope Commands continued

;; The D command, D1=0: duplicates the disk in one drive onto the disk in the other, track by track: it formats the
;; destination disk (the drive before the '=') with the source's ID and then copies every
;; block of every track, 1 to 35, that the source has written.
;;
;; The digit after the '=' is checked, but not used: the source is always the other drive, so D1=1 copies drive 0
;; onto drive 1. Both drives' LEDs are lit. The source is initialized (<Bam::InitializeDrive>, which frees its channels
;; and reads its ID and BAM); its ID becomes the destination's in <DiskId>, so that the headers written and the blocks
;; copied carry it; the destination is formatted from track 1 (<Format>). Each track is then copied (<CopyTrack>), up to
;; 11 blocks at a time, through buffers 0 to 10, whoever holds them. At the end the destination is initialized, which
;; frees its channels and reads its new BAM, and the command ends with <Finish>, which returns to the caller.
;;
;; A block the source never wrote (DOS 1.2's format writes only headers) is not written to the destination, which
;; keeps the copy's format. Unlike DOS 2.0's, the destination's channels are not freed before the format.
;; Errors: 30, SYNTAX ERROR, for a command without '=' or with a character other than 0 or 1 on either side of it; those
;;   of initializing the drives; 21, READ ERROR, for a format that fails (a write-protected destination among them); a
;;   job's error (20, 21, 23, 24, 27 or 29) for a source block that still fails after the pass's ten retries, which
;;   ends the copy part way. A write that fails after the format is retried for ever (<WriteCopyBlocks>).
Duplicate = $F9ED

;; Copies <Track> from the other drive to <DriveNumber>'s, from <Sector> down to sector 0: every copy buffer's job is
;; given the track (<SetCopyTracks>), then up to 11 blocks at a time are read (<SetCopyHeaders>, <ReadCopyBlocks>) and
;; written (<WriteCopyBlocks>).
;; In: Track = the track, Sector = its last sector, DriveNumber = the destination
;; Out: Sector = $FF
;; Errors: as <ReadCopyBlocks>'
CopyTrack = $FA51

;; Sets the copy buffers' entries of <JobTracks>, 0 to `LAST_COPY_BUFFER`, to <Track>: DOS 1.2 gives the controller
;; each job's track apart from its header.
;; In: Track = the track
;; Out: X = $FF, A = the track
;; Keeps: Y
SetCopyTracks = $FA62

;; Sets the headers of the next blocks to copy: buffer `LAST_COPY_BUFFER` gets <Sector>, the buffer below it the sector
;; below, and so on, until sector 0 or buffer 0. Each header has <DriveNumber>'s ID (the source's, copied), <Track> and
;; the sector. <JobCommand> = the source's drive, for <ReadCopyBlocks>.
;; In: Track = the track, Sector = the first sector to copy, DriveNumber = the destination
;; Out: Temporary+2 = the lowest buffer used, Sector = the next sector to copy, $FF when the track is done,
;;   JobCommand = the source's drive
SetCopyHeaders = $FA6D

;; Reads the blocks whose headers <SetCopyHeaders> set, from the source drive: a read job is put in <JobQueue> for each
;; buffer from <Temporary>+2 to `LAST_COPY_BUFFER`, all queued at once for the controller, then each is waited for. A
;; read that ends with <Controller::RESULT_NO_DATA_BLOCK>, a sector the source never wrote, is taken as done, for
;; <WriteCopyBlocks> to skip; any other failure is queued again, up to <COPY_RETRIES> times for the whole pass.
;; In: Temporary+2 = the lowest buffer, JobCommand = the source's drive
;; Out: JobCommand = the read job's code, X = `LAST_COPY_BUFFER`
;; Errors: a READ ERROR from the failed job's result, with its header's track and sector, through <Errors::JobError>,
;;   once the retries are spent
ReadCopyBlocks = $FAA0

;; Writes the blocks <ReadCopyBlocks> read to the destination drive, <DriveNumber>: a write job is queued for each
;; buffer from <Temporary>+2 to `LAST_COPY_BUFFER`, then each is waited for. A buffer whose read found no data block is
;; not written: its place in <JobQueue> is set to <Controller::RESULT_OK>. The headers are the reads', the ID included.
;;
;; A write that fails is queued again with no limit, so a write that can never succeed hangs the drive here; DOS 2.0
;; reports it. (A destination already write-protected doesn't get here: <Duplicate>'s format fails first, with 21; only
;; one protected after its format does.)
;; In: Temporary+2 = the lowest buffer, DriveNumber = the destination
;; Out: JobCommand = the write job's code, X = `LAST_COPY_BUFFER`
WriteCopyBlocks = $FAD8

;; Formats the disk in <DriveNumber>: the controller does it, with code the DOS gives it. The two pages from
;; <FormatCode> are copied to <Buffers>, buffers 0 and 1 (which the controller sees at $0500, where the code is built
;; to run); buffer 0's header gets <Track> and the drive's <DiskId>, the ID every header will carry, and its entry of
;; <JobTracks> track 1; and an execute job (<JOB_EXECUTE>) for the drive is put in buffer 0's place in <JobQueue>
;; directly, with no retries. The DOS waits for the controller to finish. Buffers 0 and 1 are overwritten whatever holds
;; them.
;; In: DriveNumber = the drive, Track = 1, the first track
;; Out: zero = set (it returns only on success)
;; Errors: a result other than <Controller::RESULT_OK> ends the command as <Controller::RESULT_NO_SYNC> would, 21,
;;   READ ERROR, with buffer 0's header's track and sector, through <Errors::JobError>
Format = $FB14

;; The C command, which copies files on and between the drives: C0:NEW=1:OLD copies a file; C0:NEW=0:OLD1,1:OLD2 joins
;; several into a new file, byte for byte (a program's load address included). The new file gets the first source's
;; type. It is written on the internal write channel (<Files::OpenInternalWrite>, its entry made at once with
;; <Directory::AddEntry>), each source read on the internal read channel, and the new file closed (<Files::Close>, which
;; closes its entry and writes the BAM). Ends with <Finish>, which returns to the caller.
;;
;; DOS 1.2's C has no copy of all files (C1=0) and no patterns; DOS 2.0 adds them.
;; Errors:
;;   62 = FILE NOT FOUND, a source does not exist, through <CheckFiles>
;;   63 = FILE EXISTS, the new name does, through <CheckFiles>
;;   72 = DISK FULL, through the allocation
;;   and those of the search, of reading and writing the files, and the parser's 34 and 30 before the command runs
Copy = $FB47

;; The R command, R0:NEW=OLD: renames a file. The new name goes on the old name's drive: unless it gave that drive
;; itself, it is marked as defaulted, so the search for it takes both drives. The old name must exist and the new not
;; (<CheckFiles>). The old entry's block (track 18, still in <Track> from the search) is read into the search's buffer,
;; the new name written over the old (16 characters, padded), and the block written back. Ends with <Finish>, which
;; returns to the caller.
;; Errors:
;;   62 = FILE NOT FOUND, the old name does not exist, through <CheckFiles>
;;   63 = FILE EXISTS, the new name does, through <CheckFiles>
;;   and those of the search and of reading and writing the block, and the parser's 34 and 30 before the command runs
Rename = $FBD3

;; Checks that every source (names <FirstStreamEnd> to <SecondStreamEnd>-1) was found, its <FileNameTrack> less the
;; pattern bit not 0, and that no destination (names 0 to <FirstStreamEnd>-1) was. DOS 2.0 splits the sources' half
;; off as a routine of its own.
;; Out: X = $FF
;; Errors: 62 = FILE NOT FOUND, 63 = FILE EXISTS, through <Fail>
;; Keeps: Y
CheckFiles = $FC16

.endscope

.scope Directory continued

;; The V command, V0: the BAM is rebuilt from the directory. Every block is marked free, then used for each closed
;; file's chain and for the directory's own chain, from the BAM's block, 18/0. An entry of a file that was never closed
;; is deleted, so its blocks stay free. The BAM is then checked and written (<Bam::WriteForChannel>), and the command
;; ends by jumping to <Commands::Finish>, which returns to the caller.
;;
;; DOS 1.2 does not read the BAM again after an error, so an error part way leaves the half-rebuilt BAM in RAM, to be
;; written with the drive's next BAM write unless the drive is initialized first.
;; Errors: 20, READ ERROR, for a link to a track off the disk (after its bits are changed); 71, DIR ERROR, for a track
;;   whose count does not match its bits; and the errors of initializing the drive, of reading the directory and the
;;   chains and of writing the BAM
Validate = $FC37

.endscope

.scope Controller continued

;; The job scan's address, which the format routine goes back to after setting the next track.
ScanJobsEntry = $FC47

.endscope

.scope Directory continued

;; Marks a chain of blocks used in <DriveNumber>'s BAM (<Bam::MarkUsed>), from <Track> and <Sector> along their links,
;; read on the internal read channel, which is freed at the end. A block already used is not counted again.
;; In: DriveNumber = the drive, Track = the first block's track, Sector = its sector
;; Errors: 20, READ ERROR, for a link to a track off the disk, and the errors of reading the blocks
MarkFileBlocks = $FC79

.endscope

.scope Bam continued

;; Points <Pointer> (not <BamPointer>) at <DriveNumber>'s BAM, then falls into <BuildEmpty>.
;; In: DriveNumber = the drive
;; Out: Y = 3, X = <ZONE_COUNT>
;; Keeps: Sector
SetPointerAndBuildEmpty = $FCA1

;; Builds an empty BAM at <Pointer>: for each track from 1 to 35 its entry of four bytes, the count of its zone's
;; sectors (<ZoneSectorCounts>) and a bit set for each sector, every block free, the directory's included; then the
;; first four bytes, 18 and 1, the link to the directory's first block, 18/1, a 1 (where DOS 2.0 keeps its format
;; letter) and a 0. The label after the entries, at <Directory::DISK_LABEL_OFFSET>, is left as it is.
;; In: Pointer = the BAM
;; Out: Y = 3, X = <ZONE_COUNT>
;; Keeps: Sector
BuildEmpty = $FCAC

.endscope

.scope Commands continued

;; M-R, M-W and M-E: reads, writes or executes the DOS processor's memory. The '-' must be character 1, else 31 SYNTAX
;; ERROR; the address comes from characters 3 and 4, as binary bytes, low first, into <Temporary> (<SetMemoryAddress>).
;;
;; M-R reads one byte, with no count (DOS 2.0's takes one): the byte at the address becomes the error channel's next
;; byte, and the channel's pointer and last byte are set to the message's start, so the computer reads the byte, then
;; the message's first character again and again until the next message. The byte is also stored at
;; <Directory::ListingLine>, a page below <ErrorBuffer>, where nothing reads it for M-R. M-W writes the bytes from
;; character 6 on, as many as character 5 says (0 writes one, the loop testing at its end; a count past the command's
;; end copies the zero page after it). M-E calls the address. None of them ends through <Finish>: the error channel
;; keeps its message, and each returns to the caller after clearing <CommandPointer>. Reached through the command table.
;; Errors: 31 = SYNTAX ERROR, no '-' or a letter other than R, W or E, through <Fail>
Memory = $FCED

;; Takes the M command's address, characters 3 and 4, low byte first, into <Temporary>.
;; Out: Temporary = the address, Y = 0
;; Keeps: X
SetMemoryAddress = $FD38

;; The U command: U0 falls into <User::Reset> and returns by its RTS, without <Finish>; any other runs its entry
;; (<UserJump>), then <Finish>. Reached through the command table.
;; Entry:
;;   Reset = <UserVectorsPointer> = <UserCommandVectors>, the ROM's table (<Startup::Initialize> comes here)
User = $FD43

.endscope

.scope Commands continued
.scope User

Reset = $FD49

.endscope
.endscope

.scope Commands continued

;; Jumps through entry ((Y-1) and 15) of the table at <UserVectorsPointer>, by the command's character: U1 or UA the
;; first (<UserRead>), U2 or UB the second (<UserWrite>), U3 to U5 (UC to UE) the three jumps into buffer 2 at $1300,
;; U6 to U8 (UF to UH) the expansion ROM's three, U9 or UI the processor's NMI vector, U: or UJ its reset vector and U;
;; or UK its interrupt vector, the ROM's table ending with the 6502's own vectors. U< to U? (UL to UO) take an address
;; from past the table's end, which wraps round to the start of the zero page, the command buffer's own characters.
;; M-W can point <UserVectorsPointer> at a table of the user's own; U0 puts it back. The routine jumped to returns to
;; this routine's caller.
;; In: Y = the command's second character
UserJump = $FD58

.endscope

.scope Files continued

;; OPEN "#": makes a direct-access channel, a buffer the block commands (B-R, B-W, B-P, U1, U2) read and write through.
;; "#" alone takes any free buffer (the highest); "#n" takes buffer n if it is free and a data buffer (0 to 12), else
;; 70, NO CHANNEL. The channel is both the secondary address's read and write channel, its first byte to read is the
;; buffer's number (which the computer reads to know it), and its pointer is at 1. <Files::Open> jumps here; it ends
;; through <Commands::Finish>.
;;
;; A write channel already open on the secondary address is not freed, only replaced in <SecondaryChannels>, so its
;; channel and buffers stay taken.
;; In: CommandLength = the name's length, SecondaryAddress = the channel's secondary address
;; Errors: 70 = NO CHANNEL, the buffer is taken or does not exist, or no channel or buffer is free, through
;;   <Commands::Fail>
OpenDirect = $FD6A

.endscope

.scope Commands continued

;; B-: the block commands, B-A, B-F, B-R, B-W, B-E and B-P. It finds the '-', looks the next letter up in
;; <Block::Subcommands> (no ',' before the '-', else 30 SYNTAX ERROR; not there, 31), sets <CommandNumber> to its
;; index, parses the numbers that follow (<BlockParameters>), and jumps to its handler. Reached through the command
;; table.
;; Entry:
;;   BadSyntax = 30 SYNTAX ERROR, which <BlockParameters> reaches too
;; Errors:
;;   30 = SYNTAX ERROR, a ',' before the '-' or too many numbers, through <Fail>
;;   31 = SYNTAX ERROR, no '-' or an unknown letter, through <Fail>
Block = $FDE5

.endscope

.scope Commands continued
.scope Block

BadSyntax = $FDF5

;; The block commands' letters: A, F, R, W, E, P.
Subcommands = $FE22

.endscope
.endscope

.scope Commands continued

;; Parses the numbers after ':', or from character 3 without one, separated by spaces, commas or cursor-rights, each
;; into the parameter list (<ParseNumber>): <FileNameSector> the low bytes, <FileNameTrack> the high, and
;; <FirstStreamEnd> counts them. Any other character is a number, 0 if it is no digit. A fifth number is 30 SYNTAX
;; ERROR.
;; Entry:
;;   FromY = from character Y (<Files::OpenDirect> comes here for "#n")
;; Out: FirstStreamEnd = the numbers, FileNameSector = their low bytes, FileNameTrack = their high
;; Errors: 30 = SYNTAX ERROR, too many numbers, through <Block::BadSyntax>
BlockParameters = $FE34

.endscope

.scope Commands continued
.scope BlockParameters

FromY = $FE41

.endscope
.endscope

.scope Commands continued

;; Reads the decimal number at Y into the parameter list at X = <FirstStreamEnd>: <FileNameSector>,X the low byte and
;; <FileNameTrack>,X the high. Only its last three digits count, and any character from $30 to $3F is taken as a digit,
;; by its low four bits (so ':' counts as 10). <SecondStreamStart> = the place after it.
;; In: Y = the number's place in <CommandBuffer>
;; Out: X = the list's index, <FirstStreamEnd>; A = the low byte, SecondStreamStart = the place after the number,
;;   Temporary+3 = the high byte
ParseNumber = $FE63

;; 1, 10, 100: the decimal places.
PlaceValues = $FEAF

;; B-F drive track sector: checks the block (<CheckBlock>), frees it in the drive's BAM in RAM (<Bam::MarkFree>),
;; then <Finish>. The BAM goes to the disk when it is next written.
;;
;; DOS 1.2's <Bam::MarkFree> counts the block free whatever its bit was, so freeing a free block leaves its track's
;; count one too high, and the next BAM write fails its check with 71, DIR ERROR.
;; Errors: 22 = READ ERROR, the track or sector is off the disk, through <CheckBlock>
BlockFree = $FEB2

;; B-A drive track sector: allocates a block in the drive's BAM in RAM. A free block is marked used and the command ends
;; well; a used one is 65, NO BLOCK, with the next free block after it in the message (the rest of its track, then the
;; following tracks to 35, the directory's included), not allocated, or track and sector 0 when none is left.
;; <PendingError> is used as a flag: nonzero once the block asked for was found used.
;;
;; Only <BamPointer>'s high byte is set; its low byte is trusted to be 0. It is <CommandBuffer>'s 41st byte, so a
;; command whose 41st byte arrives (a 40-character command's RETURN included) stores it there, and a B-A before anything
;; sets the pointer again works on the BAM's bytes from that offset.
;; Errors: 65 = NO BLOCK, the block is in use, through <Errors::Abort>; 22 = READ ERROR, the track or sector is off the
;;   disk, through <CheckBlock>; 71, DIR ERROR, for a track whose count does not match its bits (<Bam::LoadTrack>)
BlockAllocate = $FEBB

.endscope

.scope Controller continued

;; The address that ends the job with <RESULT_OK>.
SucceedJobEntry = $FEC1

;; The address that ends the job with the result in A, a jump to <FinishJobEntry>.
EndJobEntry = $FEC3

;; The address that finds the job's header on the disk, which the format routine calls to read a track's headers back.
FindHeaderEntry = $FECE

;; The address of the routine that ends a job with the result in A.
FinishJobEntry = $FEF9

.endscope

.scope Commands continued

;; Checks the channel and the block (<CheckChannelBlock>), and reads it into the channel's buffer
;; (<Jobs::ReadTrackSector>).
;; Errors: 70, NO CHANNEL, 22, READ ERROR, for a block off the disk, and the errors of reading the block
FetchBlock = $FEFD

;; Returns the channel's byte at its pointer, without moving it.
;; Out: A = the byte, X = twice the active buffer's number, Y = <Channel>
PeekByte = $FF03

;; B-R channel drive track sector: reads the block, whose bytes are then read from byte 1 to the count in byte 0
;; (<SetLastByte>, then <Files::NextByte>'s entry that moves the pointer on and takes the byte). Then <Finish>.
;;
;; <SetLastByte>'s bug leaves the channel's status as it was: after a read to the end of the buffer, its first byte
;; comes with EOI.
;; Errors: as <FetchBlock>'s
BlockRead = $FF09

;; Sets the channel's last byte to A, and meant to make it ready to talk and listen. A bug: <CHANNEL_RANDOM> is stored
;; into <ChannelByte> (the byte to send), not <ChannelStatus>, so the status is not changed.
;; In: A = the last byte's place, Y = the channel
;; Keeps: X, Y
SetLastByte = $FF1D

;; U1 (the first entry of <UserCommandVectors>), U1:channel drive track sector: the parameters (<User> does not parse
;; them), the block, and all 256 bytes to read, <ChannelLastByte> $FF, the pointer at 0. Then <Finish>.
;;
;; The byte to send is set to the channel's old last byte, then <SetLastByte>'s bug overwrites it with $89
;; (<CHANNEL_RANDOM>): the computer reads $89 first, not byte 0, then bytes 1 to 255, the last with EOI. DOS 2.0's U1
;; sends byte 0 first.
;; Errors: as <FetchBlock>'s, and 30, SYNTAX ERROR, for too many numbers
UserRead = $FF26

.endscope

.scope Controller continued

;; The address that waits for a sync or for X bytes, which the format routine uses to measure the gap at the end of
;; the track.
WaitForSyncOrBytesEntry = $FF2D

.endscope

.scope Commands continued

;; B-W channel drive track sector: byte 0 = the channel's pointer less one (the last byte written, at least 1), the
;; block written, the channel's next byte made ready. Then <Finish>.
;;
;; The byte is made ready with Y as <Jobs::WriteTrackSector> leaves it, the buffer's number times 8 (from
;; <Jobs::SetHeader>), not the channel, so the byte and perhaps a status are stored at another channel's place, or past
;; the tables. DOS 2.0's first revision has the same bug.
;; Errors: 70, NO CHANNEL, 22, READ ERROR, for a block off the disk, and the errors of writing the block
BlockWrite = $FF41

.endscope

.scope Controller continued

;; The address that ends a write and goes back to reading.
EndWriteEntry = $FF59

.endscope

.scope Commands continued

;; U2 (the second entry of <UserCommandVectors>), U2:channel drive track sector: the parameters, then the buffer
;; written as it is. Then <Finish>.
;; Errors: 70, NO CHANNEL, 22, READ ERROR, for a block off the disk, 30, SYNTAX ERROR, for too many numbers, and the
;;   errors of writing the block
UserWrite = $FF65

;; B-E channel drive track sector: the block is read into the channel's buffer and called at its first byte; then
;; <Finish>.
;; Errors: as <FetchBlock>'s, and those of the code called
BlockExecute = $FF71

.endscope

.scope Controller continued

;; The address that gives the read/write logic the next byte to write, in X.
WriteByteEntry = $FF7C

.endscope

.scope Commands continued

;; B-P channel position: sets the channel's buffer pointer to the position and makes the byte there ready to read
;; (<Files::NextByte>'s entry for a direct channel, from the position less one). Then <Finish>.
;;
;; A position one past <ChannelLastByte>, such as 0 after U1 (whose last byte is $FF), gives position 1, as the read
;; wraps round from the last byte.
;; Errors: 70 = NO CHANNEL, through <FindBlockChannel>
SetBufferPosition = $FF88

;; Takes the next parameter (<NameIndex>, moved on) as a channel's secondary address: 2 to 14 with a read channel open,
;; else 70 NO CHANNEL. Any channel serves, not only a direct one. <SecondaryAddress> and <JobNumber>, its active buffer,
;; are set.
;; Out: SecondaryAddress = the secondary address, Channel = its channel, JobNumber = A = its active buffer
;; Errors: 70 = NO CHANNEL, through <Fail>
FindBlockChannel = $FF9A

;; Reads the block's place from the parameters at <NameIndex>: <DriveNumber> (its bit 0), <Track> and <Sector>; checks
;; that the track is 1 to 35 and the sector below its count, then lights the drive's LED (<Bam::TurnOnActivityLed>).
;; Only the numbers' low bytes count.
;; Entry:
;;   CheckTrack = checks <Track> and <Sector> as they are (<BlockAllocate> comes here for each new track)
;; Out: SectorLimit = the track's count of sectors, carry = clear
;; Errors: 22 = READ ERROR, the track or sector is off the disk, with them, through <Errors::Abort>
;; Keeps: Y
CheckBlock = $FFB9

.endscope

.scope Commands continued
.scope CheckBlock

CheckTrack = $FFC9

.endscope
.endscope

.scope Commands continued

;; Finds the block command's channel (<FindBlockChannel>), then checks its block (<CheckBlock>).
;; Out: Channel = the channel, JobNumber = its active buffer, SectorLimit = the track's count of sectors
;; Errors: 70 = NO CHANNEL, through <FindBlockChannel>; as <CheckBlock>'s
CheckChannelBlock = $FFE4

.endscope


;; The U commands' table, which <Commands::UserVectorsPointer> points to: U1 to U9, then U: and U;, each the word at
;; the byte offset twice the digit less one (<Commands::UserJump>). U1 and U2 read and write a block, U3 to U5 jump into
;; buffer 2, U6 to U8 into the expansion ROM, and the last three words are the 6502's NMI, reset and IRQ vectors.
UserCommandVectors = $FFEA

.scope Controller continued

;; The ROM's table of each drive's stepper phase bits in <ViaPortB>, which the format routine reads to bump the head.
RomStepperMasks = $FFEF

.endscope

