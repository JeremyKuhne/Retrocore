; rom: $D000-$FFFF sha256=7b5c98f884012173e2c4450b7dd5bde45cf5a63920119f1ffc98e6b29371c2e4
; data: $D29A-$D2F7
; data: $D303-$D303
; data: $D7DE-$D8DA
; data: $DE61-$DE6F
; data: $E1CE-$E1CE
; data: $E201-$E20C
; data: $E7A7-$E7A7
; data: $E8F1-$E902
; data: $E986-$E988
; data: $EB10-$EB10
; data: $EBC9-$EBD0
; data: $F0FF-$F10D
; data: $FFE9-$FFFF
; runs: $D000-$D29F at $0500
; label: $D000 Format::Execute
; label: $D02B Format::Execute::NextTrack
; label: $D033 Format::OneTrack
; label: $D182 Format::OneTrack::Failed
; label: $D184 Format::OneTrack::CountFailure
; label: $D20D Format::StopWriting
; label: $D227 Format::StartWriting
; label: $D22E Format::PutByte
; label: $D237 Format::GetByte
; label: $D23E Format::CountToSync
; label: $D265 Format::SetHeader
; label: $D280 Format::Erase
; label: $D29A Format::StepperMasksCopy
; label: $D29C Format::HeaderSector
; label: $D29D Format::HeaderChecksum
; label: $D29E Format::SpareBytes
; label: $D29F Format::TrackLengthHigh
;; The names of the 4040's DOS 2, revision 2, $D000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; <ChannelStatus>: nothing more to send, after the last byte.
;; Also: NOTRDY (D4040)
CHANNEL_NOT_READY = 0

;; PA0, ATN's acknowledge: the DOS sets it while it serves ATN and clears it once ATN is gone, and the gates hold the
;; handshake until it matches ATN.
;; Also: ATNA (D4040)
IEEE_ATN_ACKNOWLEDGE = 1

;; File type 1, SEQ.
;; Also: SEQTYP (D4040)
TYPE_SEQUENTIAL = 1

;; File type 4, REL.
;; Also: RELTYP (D4040)
TYPE_RELATIVE = 4

;; The length of the file name tables (<FileNameStart> and the others).
;; Also: MXFILS (D4040)
FILE_NAME_COUNT = 5

;; The command channel's channel number, which secondary address 15 writes to.
;; Also: CMDCHN (D4040)
COMMAND_CHANNEL = 6

;; The bytes in each row of <ControllerTables>, as many as <SectorsPerTrack> takes.
;; Also: CTBSIZ (D4040)
CONTROLLER_TABLE_SIZE = 7

;; The error channel's channel number, which reading secondary address 15 reaches.
;; Also: ERRCHN (D4040)
MESSAGE_CHANNEL = 7

;; The eight channels, the length of the tables with an entry per channel: 0-5 for files, then the command channel
;; and the error channel.
;; Also: MXCHNS (D4040)
CHANNEL_COUNT = 8

;; <ChannelStatus>'s bit 3: set while the byte to send is not the last, so it goes without EOI (<IEEE_EOI_OUT>'s bit).
;; Also: EOISND (D4040)
CHANNEL_MORE = 8

;; PA3: clear to pull EOI low, which marks the byte sent as the last. Its value is <CHANNEL_MORE>'s, so a channel's
;; status chooses it.
;; Also: EOIO (D4040)
IEEE_EOI_OUT = 8

;; The bytes of each job's header in <JobHeaders>; the track is at 2 and the sector at 3.
JOB_HEADER_SIZE = 8

;; PB3: drive 1's LED.
;; Also: LED1 (D4040)
LED_DRIVE1 = 8

;; The first BAM buffer's number, 12, after the data buffers; drive 1's is 13.
;; Also: BAMJOB (D4040)
BAM_BUFFER = 12

;; The twelve data buffers.
;; Also: BFCNT (D4040)
BUFFER_COUNT = 12

;; 13, RETURN, which ends a command and a relative record's data.
;; Also: CR (D4040)
CARRIAGE_RETURN = 13

;; <ControllerId> for the 2040's and 4040's controllers (901466-04 writes it).
;; Also: ID2040 (D4040)
CONTROLLER_2040 = 15

;; PB4: drive 0's LED.
;; Also: LED0 (D4040)
LED_DRIVE0 = 16

;; The offset in a side sector of its data blocks' track-and-sector pairs, after its link, its number, the record size
;; and the links to the six side sectors.
;; Also: SSIOFF (D4040)
SIDE_SECTOR_POINTERS = 16

;; The highest secondary address in <SecondaryChannels>; higher ones are taken modulo 16.
;; Also: MAXSA (D4040)
LAST_SECONDARY = 18

;; PA5: EOI, set while high; clear when the byte on the bus is the last.
;; Also: EOII (D4040)
IEEE_EOI_IN = 32

;; PB5: the error LED, lit from a failed command until the next command starts, the error message has been read or the
;; DOS is reinitialized, and with the drive LEDs to blink a self-test's failure.
;; Also: ERRLED (D4040)
LED_ERROR = 32

;; <ChannelFileType>'s flag for a record written past its size.
;; Also: OVRFLO (D4040)
RELATIVE_OVERFLOW = 32

;; The BIT absolute opcode, as a byte that skips the next two: the next instruction becomes BIT's operand.
OPCODE_BIT = 44

;; 30 SYNTAX ERROR: the command's form is wrong.
;; Also: BADSYN (D4040)
ERROR_SYNTAX = 48

;; 33 SYNTAX ERROR: a pattern where a single name is needed.
;; Also: BADFN (D4040)
ERROR_INVALID_NAME = 51

;; The longest command, 58 characters, the command buffer's size; in revision 2, which stores up to 59, a longer one
;; is a 32 SYNTAX ERROR. Revision 1 stops storing a command's text at 41 characters, so it cuts a longer one short.
;; Also: CMDLEN (D4040)
COMMAND_LENGTH_MAX = 58

;; A buffer number's bit, in <ChannelBuffer> and <ChannelSecondBuffer>, for a buffer changed since it was read:
;; <Files::Flush> writes it back.
BUFFER_DIRTY = 64

;; PB6: NDAC, set while high: every listener has accepted the byte. BIT takes it into overflow.
;; Also: NDACI (D4040)
IEEE_NDAC_IN = 64

;; <ChannelFileType>'s flag, set once a relative record has been read from and cleared at the next record and by P.
;; Nothing tests it.
;; Also: GETFLG (D4040)
RELATIVE_READING = 64

;; "A", the format letter of 2040 and 4040 disks, <ControllerTables>' first row's.
;; Also: FM2040 (D4040)
FORMAT_2040 = 65

;; 50 RECORD NOT PRESENT.
;; Also: NOREC (D4040)
ERROR_RECORD_NOT_PRESENT = 80

;; 51 OVERFLOW IN RECORD.
;; Also: RECOVF (D4040)
ERROR_RECORD_OVERFLOW = 81

;; 60 `WRITE FILE OPEN`.
;; Also: FILOPN (D4040)
ERROR_FILE_OPEN = 96

;; 61 `FILE NOT OPEN`.
;; Also: FILNOP (D4040)
ERROR_FILE_NOT_OPEN = 97

;; 62 `FILE NOT FOUND`.
;; Also: FLNTFD (D4040)
ERROR_FILE_NOT_FOUND = 98

;; 63 `FILE EXISTS`.
;; Also: FLEXST (D4040)
ERROR_FILE_EXISTS = 99

;; <ControllerId> for the controller the listing calls the 2030's, which takes <ControllerTables>' second row.
;; Also: ID2030 (D4040)
CONTROLLER_2030 = 100

;; 64 `FILE TYPE MISMATCH`.
;; Also: MISTYP (D4040)
ERROR_FILE_TYPE_MISMATCH = 100

;; 66 ILLEGAL TRACK OR SECTOR.
;; Also: BADTS (D4040)
ERROR_ILLEGAL_TRACK_SECTOR = 102

;; Error 67, ILLEGAL TRACK OR SECTOR as for 66, which <Relative::SideSectorError> and the relative files' set-up
;; report when a file's side sectors or chain do not make sense.
ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR = 103

;; 70 NO CHANNEL: no free channel or buffer.
;; Also: NOCHNL (D4040)
ERROR_NO_CHANNEL = 112

;; 71 `DIR ERROR`: the BAM's count and map disagree.
;; Also: DIRERR (D4040)
ERROR_DIRECTORY = 113

;; 72 DISK FULL.
;; Also: DSKFUL (D4040)
ERROR_DISK_FULL = 114

;; 73 `CBM DOS V2`: the start-up message, and the error for writing a disk of another format.
;; Also: CBMV2 (D4040)
ERROR_DOS_VERSION = 115

;; <ChannelStatus>'s bit 7 alone: the channel has one byte left, to send with EOI.
;; Also: EOIOUT (D4040)
CHANNEL_TALK_LAST = 128

;; PA7: ATN, inverted: set while the PET holds ATN low. BIT takes it into negative, and its rising edge interrupts.
;; Also: ATNI (D4040)
IEEE_ATN_IN = 128

;; PB7: NRFD, set while high: every listener is ready for a byte. BIT takes it into negative.
;; Also: NRFDI (D4040)
IEEE_NRFD_IN = 128

;; Job code $80: read the header's block into the buffer.
;; Also: READ (D4040)
JOB_READ = 128

;; <ChannelFileType>'s flag for a relative file at its last record; for any other file it means the file's end is
;; reached.
;; Also: LRF (D4040)
RELATIVE_LAST_RECORD = 128

;; <ChannelStatus> for a channel with more to send.
;; Also: RDYTLK (D4040)
CHANNEL_TALK = 136

;; <ChannelStatus> for a channel both ways, more to send.
;; Also: RNDRDY (D4040)
CHANNEL_RANDOM = 137

;; Job code $90: write the buffer to its header's block.
;; Also: WRITE (D4040)
JOB_WRITE = 144

;; Job code $C0: knock the head against track 1's stop to find it.
;; Also: BUMP (D4040)
JOB_BUMP = 192

;; Job code $E0: run the code in the buffer once its track is reached.
;; Also: EXEC (D4040)
JOB_EXECUTE = 224

;; The drive whose controller the build is for: 2040 for 901466-01, which DOS 1.2 drives, or 4040 for 901466-04, which
;; DOS 2.0 drives. The `.if MODEL` blocks are the differences (Controller.asm's comment lists them). A source that
;; includes this file without setting it first gets the 4040's.
MODEL = 4040

;; The command channel: the parser that splits a command into names and numbers, and the commands (the file commands,
;; the block and memory commands, the user commands, and the one that formats). Its locations are the parser's and the
;; user commands' table.
.scope Commands

;; The first command that the parser tags with names (R, S and N, indexes 8-10 of the command table); C, index 7, parses
;; itself.
;; Also: PCMD (D4040)
FIRST_PARSED = 8

;; The buffer of the last block a pass of the duplicate command reads: it takes up to 11 blocks at a time, in buffers
;; 10 down to 0.
LAST_COPY_BUFFER = 10

;; The index of LOAD's pattern, after the commands' in <CommandPatterns>.
;; Also: LDCMD (D4040)
LOAD_STRUCTURE = 11

;; The end of the copy of all's source pattern in <CommandBuffer>: the pattern is kept just below it, out of the way of
;; the names copied into the buffer's start.
COPY_ALL_END = 40

;; A carriage return with bit 7 set, which the scan for a command's second names looks for to read the rest of the
;; string: a command line has none, so nothing ends the scan early.
SHIFTED_RETURN = 141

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

;; The sectors that pass under the head between finding a job's place and being ready for the next: the 4040's
;; controller chooses the next job from the second sector on.
SECTOR_LEAD = 2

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

;; Each byte of a listing line's link word, which so reads $0101: a placeholder, since the drive cannot know where the
;; computer will put the line. BASIC links the lines again after the load.
LINK_PLACEHOLDER = 1

;; The most characters a file's name has.
NAME_LENGTH = 16

;; Of a directory entry, from its type byte: the first block, track and sector, of the chain that replaces the file's
;; when it is closed.
ENTRY_REPLACEMENT = 26

;; The offset of the file's size in blocks in an entry, a word, low byte first.
ENTRY_BLOCKS = 28

;; Of a directory entry's type byte: the file is being replaced ("@" in OPEN's name), its new chain's first block in
;; the entry's <ENTRY_REPLACEMENT> bytes until it is closed (<CloseEntry>).
ENTRY_REPLACING = 32

;; A file type's bit for a closed file: an entry without it is a file being written, or one never closed.
ENTRY_CLOSED = 128

;; Where the BAM sector holds the disk's label: its 16-character name, two shifted spaces, its two-character ID, a
;; shifted space, then the DOS version ('2') and the format's letter, 23 bytes in all.
DISK_LABEL_OFFSET = 144

;; Where the listing loads, written in its first two bytes as a program file's load address is: $0401 is where a PET
;; keeps its BASIC program, so LOAD "$" puts the listing where LIST finds it.
LISTING_LOAD_ADDRESS = 1025

.endscope

.scope Directory continued
.scope BuildLine

;; The place where the search for the name's end and the unshifting stop: 32, five past the line's 27 bytes.
SCAN_END = 32

.endscope
.endscope

;; The format routine and the stop routine: 6504 code in the DOS's ROM that runs on the controller. <Commands::Format>
;; copies the format routine to buffers 0 to 2 and runs it as an execute job, once per track (<Format::Execute>); the
;; start-up runs <Format::Stop> there as a jump job before it tests the shared RAM. Its code uses the controller's
;; names.
.scope Format
.using Controller

;; The byte the measuring writes after its sync, and must read back after the sync a turn later.
MARK = 15

;; The bytes of a sector besides its 256 data bytes and the gaps: two syncs of four bytes, the two block IDs, the
;; header's five bytes, the data's checksum and the first byte of the gap after it.
SECTOR_EXTRA = 17

;; How many bytes the gap at the track's end may differ from the one the sums gave, at most 27.
GAP_TOLERANCE = 28

;; The pages of $00 bytes the erase counts, 32: <Erase> writes 16 bytes in the first, since <StartWriting> leaves Y =
;; 16, and 256 in each of the others, 7,952 bytes in all, more than a turn of the disk.
ERASE_PAGES = 32

.endscope

;; The IEEE-488 bus, as a device on it: the ATN interrupt that takes the PET's commands (LISTEN, TALK, UNLISTEN, UNTALK
;; and the secondary addresses), and the three-wire handshake by which the drive receives bytes as a listener and sends
;; them as a talker.
.scope Ieee

;; LISTEN, $20 plus the device number; $3F is <UNLISTEN>.
KIND_LISTEN = 32

;; The bus's UNLISTEN command.
;; Also: UNLSN (D4040)
UNLISTEN = 63

;; TALK, $40 plus the device number; $5F is UNTALK.
KIND_TALK = 64

;; A secondary address, $60 plus the address, with the command in the high four bits: $60 for data,
;; <SECONDARY_CLOSE> or <SECONDARY_OPEN>.
KIND_SECONDARY = 96

;; A secondary address's high four bits for CLOSE.
SECONDARY_CLOSE = 224

;; A secondary address's high four bits for OPEN: the bytes that follow are the file's name.
SECONDARY_OPEN = 240

.endscope

;; The relative files: their side sectors, which list a file's data blocks, and the record arithmetic that finds a
;; record's block and place. Its locations are the arithmetic's and its constants the side sectors' sizes.
.scope Relative

;; The data bytes in a block: its 256 less the two of the link to the next block.
BLOCK_DATA_SIZE = 254

.endscope

.scope Commands continued

;; A pointer to the U commands' jump table, <UserCommandVectors> from the start-up and U0.
;; Also: USRJMP (D4040)
UserVectorsPointer = $00

.endscope

.scope Controller continued

;; The interrupts counted so far, one each tick of about 15.4 ms; the drives' timers are values of it.
Ticks = $00

;; Each drive's timer, a byte per drive: the value of <Ticks> at which its spin-up ends or, while it is ready, its
;; motor stops. While it is ready, a job waiting for the drive and each step of its head move the timer to <Ticks>
;; itself, which comes round again only after 256 ticks.
DriveTimers = $01

.endscope


;; A pointer to the BAM entry of the track being allocated or freed, in its drive's BAM buffer.
;; Also: BMPNT (D4040)
BamPointer = $02

.scope Controller continued

;; Each drive's state, a byte per drive: <STATE_NOT_READY>, <STATE_STEPPING> and the track the head is on
;; (<STATE_TRACK>, 0 when unknown).
DriveStates = $03

.endscope

;; The idle loop, which the DOS runs when the bus has nothing for it: it runs the command channel's commands and lights
;; each drive's LED while it has a file open or a job running. It has one variable here.
.scope Idle

;; Two bytes, one a drive: the files open and the jobs running on drive 0 and on drive 1, counted for its LED.
DriveUse = $04

.endscope

;; Start-up: the reset, the self-test of the zero page, the ROMs, the controller and the shared RAM, the blinking of the
;; LEDs when it fails, the initialization of the tables and the channels, the controller's table, and the first bumps.
.scope Startup

;; The self-test's error number: 0 for the zero page, then one more for each test begun, which <BlinkFault> blinks.
FaultNumber = $04

.endscope


;; The temporaries every family uses, six bytes from $04, to hold a value between nearby instructions. This is the
;; first, which the listing calls both TEMP and T0; the start-up's self-test counts its error number in it.
;; Also: TEMP (D4040)
;; Also: T0 (D4040)
Temporary = $04

.scope Controller continued

;; Each drive's half-track steps still to take, a byte per drive, signed: positive steps inward (up the tracks),
;; negative outward. The interrupt takes one step a tick and counts it toward 0.
StepsToGo = $05

.endscope


;; Temporary's second byte.
;; Also: T1 (D4040)
Temporary1 = $05

;; Temporary's third byte.
;; Also: T2 (D4040)
Temporary2 = $06

.scope Controller continued

;; The interrupt's copy of <ViaPortB> without the stepping drive's stepper bits.
KeptPortBits = $07

.endscope

.scope Idle continued

;; The secondary address the scan looks at.
SecondaryIndex = $07

.endscope


;; Temporary's fourth byte.
;; Also: T3 (D4040)
Temporary3 = $07

.scope Controller continued

;; A block's checksum as it is read or written, the exclusive OR of its bytes. The job scan uses the byte for the
;; nearest track distance, and the start of a job on its track for the zone bits.
Checksum = $08

.endscope


;; Temporary's fifth byte.
;; Also: T4 (D4040)
Temporary4 = $08

.scope Controller continued

;; The signed track difference (the head's track less the job's) of the nearest job found so far.
NearestDifference = $09

;; The signed track difference of the job being looked at, the head's track less the job's.
TrackDifference = $0A

.endscope

.scope Format continued
.using Controller

;; The bytes of a sector besides its data and the gap at its end: <SECTOR_EXTRA> and the <HeaderGap>.
SectorOverhead = $0A

;; The gap after each sector's data block, in $00 bytes, less one.
TailGap = $0A

.endscope


;; A general pointer, two bytes: the start-up's ROM and RAM tests, and the user commands' jump.
;; Also: IP (D4040)
Pointer = $0A

.scope Controller continued

;; The sector distance of the job being looked at, from <LeadSector> forward.
SectorDistance = $0B

;; The sector distance of the nearest job found so far, $7F before any.
NearestSectorDistance = $0C

.endscope

.scope Ieee continued

;; The drive's LISTEN command, $20 plus the device number, 8 plus the jumpers.
;; Also: LSNADR (D4040)
ListenAddress = $0C

.endscope

.scope Controller continued

;; The last header read from the disk, laid out as a `Header`: the disk gives its bytes last first, and the controller
;; stores them from the end. After a job that succeeds, the controller puts the job's sector in its sector byte, as
;; the last one passed.
DiskHeader = $0D

.endscope

.scope Ieee continued

;; The drive's TALK command, $40 plus the device number.
;; Also: TLKADR (D4040)
TalkAddress = $0D

.endscope


;; Non-zero while the drive is addressed to listen.
;; Also: LSNACT (D4040)
Listening = $0E

;; Non-zero while the drive is addressed to talk.
;; Also: TLKACT (D4040)
Talking = $0F

.scope Ieee continued

;; Non-zero while the drive is the one addressed by the last LISTEN or TALK, so the secondary addresses that follow are
;; its own.
;; Also: ADRSED (D4040)
Addressed = $10

.endscope

;; The channels and the files on them: OPEN and CLOSE, the channels' buffers, and the sequential and program files'
;; reading and writing. Its locations are OPEN's and the last program's.
.scope Files

;; The first track of the last program loaded, for LOAD "*".
;; Also: PRGTRK (D4040)
LastProgramTrack = $11

.endscope

.scope Controller continued

;; The drive of the job being served, 0 or 1.
JobDrive = $12

.endscope


;; The drive the DOS is working on, 0 or 1.
;; Also: DRVNUM (D4040)
DriveNumber = $12

.scope Controller continued

;; The track the drive's head was on when the job scan found the job, the track whose jobs are served in turn.
HeadTrack = $13

.endscope


;; The track of the block being worked on.
;; Also: TRACK (D4040)
Track = $13

.scope Controller continued

;; The sector that will be under the head when the next job can start: <SECTOR_LEAD> after the last one passed, or 0
;; past the track's last (on the 2040, only at exactly the sector count).
LeadSector = $14

.endscope


;; The sector of the block being worked on.
;; Also: SECTOR (D4040)
Sector = $14

;; The channel being worked on, 0-7: the index into the tables with an entry per channel (<ChannelBuffer> and on).
;; Also: LINDX (D4040)
Channel = $15

.scope Controller continued

;; The sectors on the job's track, from its zone in the ROM's or the DOS's table (`SectorsPerTrack`).
SectorCount = $15

;; The job's buffer: the low byte is always 0, the high byte the buffer's page.
BufferPointer = $16

.endscope


;; The secondary address being worked on: 0-15 from the bus, 32 until one is sent, or an internal one.
;; Also: SA (D4040)
SecondaryAddress = $16

;; The secondary byte as received under ATN: the address with $60 for data, $E0 for CLOSE or $F0 for OPEN.
;; Also: ORGSA (D4040)
SecondaryCommand = $17

.scope Controller continued

;; The job's header in <JobHeaders>: the high byte is always $04.
HeaderPointer = $18

.endscope


;; The byte being received, sent or moved.
;; Also: DATA (D4040)
DataByte = $18

;; The first of five work bytes several families use.
;; Also: R0 (D4040)
Work0 = $19

.scope Controller continued

;; The track the format routine (DOS 2.0's) is on, from 1 to 35; $FF when no format is under way, so the next one
;; starts with a bump.
FormatTrack = $1A

.endscope


;; The second work byte.
;; Also: R1 (D4040)
Work1 = $1A

;; The third work byte.
;; Also: R2 (D4040)
Work2 = $1B

;; The fourth work byte.
;; Also: R3 (D4040)
Work3 = $1C

.scope Controller continued

;; The format routine's failed tries on the track, up to 10.
FormatTries = $1D

.endscope


;; The fifth work byte.
;; Also: R4 (D4040)
Work4 = $1D

.scope Controller continued

;; The job's type, its code's bits 4-6 (<JOB_TYPE>): one of the TYPE_ constants.
JobType = $1E

.endscope

.scope Relative continued

;; Four bytes: the record number times the record size plus the offset, the record's place in the file.
;; Also: RESULT (D4040)
Product = $1E

.endscope

.scope Controller continued

;; The job queue entry being looked at or served, 0 to <LAST_JOB>.
JobSlot = $1F

.endscope

.scope Relative continued

;; Five bytes the multiplication and division work in.
;; Also: ACCUM (D4040)
Accumulator = $22

.endscope


;; A pointer into a buffer: a directory entry, a side sector, the BAM sector's name.
;; Also: DIRBUF (D4040)
BufferPointer = $27

;; A pointer per buffer, 16 of them, whose low byte is the position in it: the data buffers, the BAMs, then the command
;; buffer and the error message.
;; Also: BUFTAB (D4040)
BufferPositions = $29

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

.endscope


;; <BufferPositions>' entry for the command buffer, the parser's place in it; the next pointer, the error message's, is
;; used as CB+2.
;; Also: CB (D4040)
CommandPointer = $45

.scope Controller continued

;; The VIA's timer 1, high byte: writing it starts the count down from it and the latch, and its bit 7 going clear is
;; the sync timeout (<SYNC_TIMEOUT>).
ViaTimer1High = $45

.endscope


;; Each channel's buffer number, 8 entries; bit 7 set while inactive or none, bit 6 while dirty.
;; Also: BUF0 (D4040)
ChannelBuffer = $49

.scope Controller continued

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


;; Each channel's second buffer, for double buffering, as <ChannelBuffer>; eight bytes after it, so
;; <ActiveBufferSlot> indexes both.
;; Also: BUF1 (D4040)
ChannelSecondBuffer = $51

;; A sequential or program file's channel: the blocks written, low byte, for its entry. The same bytes are
;; <ChannelRecord>.
;; Also: NBKL (D4040)
ChannelBlocks = $59

;; A relative file's channel: its record number, low byte. The same bytes are <ChannelBlocks> for other files.
;; Also: RECL (D4040)
ChannelRecord = $59

;; <ChannelBlocks>' high byte. The same bytes are <ChannelRecordHigh>.
;; Also: NBKH (D4040)
ChannelBlocksHigh = $61

;; <ChannelRecord>'s high byte.
;; Also: RECH (D4040)
ChannelRecordHigh = $61

;; A relative file's channel: where its next record starts in the buffer, 0 for none.
;; Also: NR (D4040)
ChannelNextRecord = $69

;; A relative file's channel: its record size.
;; Also: RS (D4040)
ChannelRecordSize = $71

;; A relative file's channel: its side sector's buffer number, $FF for none.
;; Also: SS (D4040)
ChannelSideSector = $79

.scope Controller continued

;; The 6530's port A: the byte to write, which the GCR PROM encodes as it goes to the head.
MiotPortA = $80

.endscope

.scope Commands continued

;; The file name being set up, or the block command's next parameter.
;; Also: F1PTR (D4040)
NameIndex = $81

.endscope

.scope Controller continued

;; The 6530's port A direction register: the 4040's reset makes port A all outputs for good; the 2040's leaves it
;; inputs, and its ROM makes it outputs as a write starts and inputs again as the write ends.
MiotDirectionA = $81

;; The 6530's port B: the drive the read/write logic serves (<MIOT_DRIVE>), the speed zone (<MIOT_ZONE>) out; write
;; protect (<MIOT_WRITE_PROTECT>) and sync (<MIOT_NO_SYNC>) in. Bit 7 is the timer's interrupt, the 6504's IRQ.
MiotPortB = $82

.endscope


;; The position within the record that P set.
;; Also: RECPTR (D4040)
RecordOffset = $82

.scope Controller continued

;; The 6530's port B direction register: <MIOT_DRIVE> and <MIOT_ZONE> out.
MiotDirectionB = $83

.endscope


;; Which side sector lists the record's block, 0-5.
;; Also: SSNUM (D4040)
SideSectorNumber = $83

;; Where in that side sector the block's pointer is.
;; Also: SSIND (D4040)
SideSectorIndex = $84

;; Where in its data block the record starts, or after a P with a byte position, the wanted byte (the position's
;; offset added).
;; Also: RELPTR (D4040)
BlockOffset = $85

;; For each file name, where its directory entry was found, in one byte: the entry's place in its sector in bits 5-7
;; (its offset divided by 32), the directory sector in bits 0-4.
;; Also: FILENT (D4040)
FileNameEntry = $86

;; For each file name, its drive in bit 0, bit 7 set when it was the default, with the entry's type and flags once
;; found.
;; Also: FILDAT (D4040)
FileNameDrive = $8B

.scope Controller continued

;; The 6530's timer, written to count down in units of 1024 cycles with its interrupt on: each tick writes
;; <ControllerId>'s <IDENTIFICATION>, 15, which also clears the interrupt.
MiotTimer1024 = $8F

.endscope


;; Each channel's drive in bit 0 and file type in bits 1-3, with the RELATIVE_ flags in bits 5-7.
;; Also: FILTYP (D4040)
ChannelFileType = $90

;; Each channel's readiness, the CHANNEL_ bits: to talk, to listen, more to send.
;; Also: CHNRDY (D4040)
ChannelStatus = $98

;; 0 when the byte just received or read was the last (EOI or end of file), non-zero otherwise: a byte taken from the
;; bus leaves <IEEE_EOI_IN>'s bit here.
;; Also: EOIFLG (D4040)
MoreBytes = $A0

;; The buffer whose job is being set up or waited for.
;; Also: JOBNUM (D4040)
JobNumber = $A1

;; Each secondary address's channel, 0-18: bit 7 set for writing, bit 6 for a channel that does both, $FF for none.
;; Also: LINTAB (D4040)
SecondaryChannels = $A2

;; Each channel's next byte to send, fetched ahead.
;; Also: CHNDAT (D4040)
ChannelByte = $B5

;; Each channel's position of the last byte in its buffer, where reading ends.
;; Also: LSTCHR (D4040)
ChannelLastByte = $BD

;; The type of the file being opened.
;; Also: TYPE (D4040)
FileType = $C5

;; RIOT 1's port A: the bus's data lines, read. A line held low reads 0, so a byte is the inverse of what is read.
;; Also: IEEEDI (D4040)
Riot1PortA = $0200

;; RIOT 1's port A direction register: never written, so all inputs from the reset.
;; Also: PADD1 (D4040)
Riot1DirectionA = $0201

;; RIOT 1's port B: the bus's data lines, driven. The DOS writes a byte inverted to send it, and $FF to let the lines
;; go.
;; Also: IEEEDO (D4040)
Riot1PortB = $0202

;; RIOT 1's port B direction register: all outputs, from the start-up.
;; Also: PBDD1 (D4040)
Riot1DirectionB = $0203

;; RIOT 2's port A, the bus's handshakes: the IEEE_ bits from <IEEE_ATN_ACKNOWLEDGE> to <IEEE_ATN_IN>.
;; Also: PAD2 (D4040)
Riot2PortA = $0280

;; RIOT 2's port A direction register: $1F, PA0-PA4 out, from the start-up.
;; Also: PADD2 (D4040)
Riot2DirectionA = $0281

;; RIOT 2's port B: the device number's jumpers on PB0-PB2 (the unit is device 8 plus their number), the LEDs on PB3-PB5
;; (<LED_DRIVE1>, <LED_DRIVE0>, <LED_ERROR>), and NDAC and NRFD read on PB6 and PB7 (<IEEE_NDAC_IN>, <IEEE_NRFD_IN>),
;; which BIT takes into overflow and negative.
;; Also: PBD2 (D4040)
Riot2PortB = $0282

;; RIOT 2's port B direction register: the three LEDs' bits out, from the start-up.
;; Also: PBDD2 (D4040)
Riot2DirectionB = $0283

;; RIOT 2: a write sets PA7's edge detection to falling edges, without its interrupt; a read reads the timer. Not used.
;; Also: ATNND (D4040)
Riot2FallingEdge = $0284

;; RIOT 2: a write sets PA7's edge detection to rising edges, without its interrupt; a read reads the interrupt flags,
;; clearing PA7's. Not used.
;; Also: ATNPD (D4040)
Riot2RisingEdge = $0285

;; RIOT 2: a write sets PA7's edge detection to falling edges, with its interrupt; a read reads the timer. Not used.
;; Also: ATNNE (D4040)
Riot2FallingEdgeInterrupt = $0286

;; RIOT 2: a write sets PA7's edge detection to rising edges, with its interrupt, so ATN being pulled interrupts
;; (<Startup::BumpBothDrives> sets it); a read reads the interrupt flags, which clears PA7's (<Ieee::AtnInterrupt>).
;; Also: ATNPE (D4040)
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

;; The jobs' headers, a `Header` of 8 bytes for each job (the DOS's at $1021): the disk ID, the track and the sector
;; the DOS wants. The controller computes the checksum, and a seek fills the header from the disk.
JobHeaders = $0421

;; The sectors on a track in each speed zone, 4 bytes from zone 0 (tracks 31-35) to zone 3 (tracks 1-17), which
;; DOS 2.0 copies from its table for the controller it finds (its `SectorsPerTrack` at $1099): 17, 18, 19 and 21 for
;; the 4040's (DOS 2.0 calls its format 2040/4040). <HeaderGap>, <TailGapMinimum> and the DOS's format letter follow.
;; The 2040's controller has its own table, 17, 18, 20 and 21, in its ROM.
SectorsPerTrack = $0499

;; The bytes of gap between a header and its data block, 9 for DOS 2.0's format: a write skips all but the last
;; before its sync, and the format writes them as $00 bytes.
HeaderGap = $049D

;; The smallest gap count the format accepts after each sector's data block, 2 for DOS 2.0's format: it writes one
;; byte more than the count, so at least 3 gap bytes.
TailGapMinimum = $049E

;; The job slot the controller last chose on a track, which nothing reads.
ChosenJob = $04A0

;; The jobs' buffers, a page each for jobs 0 to 14 (the DOS's at $1100): job n's at $0500 + $100 x n.
Buffers = $0500

.endscope

.scope Format continued
.using Controller

;; The format routine's entry, which the controller runs for the execute job once the head is on the job's track.
;;
;; The first time, with no format under way (<FormatTrack> $FF), it bumps the head to track 1 and waits for the steps,
;; puts track 1 in the header and goes back to the controller, which waits for the drive and runs it again. Then for
;; each track (<OneTrack>) it erases it, writes its sectors and verifies them, ten tries at most, puts the next track
;; in the header and goes back again, so the controller steps there; after track 35, or a track that fails ten times,
;; it ends the job with <RESULT_OK>, or <RESULT_FORMAT> (or `RESULT_WRITE_PROTECTED` for a protected disk), all of
;; which but the first the DOS reports as message 21.
;;
;; The first time, the header pointer is made from Y as if it held the job, but the controller leaves
;; <Controller::Header::TRACK>, 2, there: so track 1 goes into job 2's header. The controller's own pointer is right
;; the next time, and the DOS had asked for track 1 already.
;; In: X = the drive, Y = <Controller::Header::TRACK>, HeaderPointer = the job's header, FormatTrack = the track
;; Entry:
;;   NextTrack = puts <FormatTrack> in the header and goes back to the controller
Execute = $0500

.endscope

.scope Format continued
.scope Execute

NextTrack = $052B

.endscope
.endscope

.scope Format continued
.using Controller

;; Formats the track in <FormatTrack>, once the head is on it, and goes on to the next or ends the job.
;;
;; A try erases the track and measures it: it writes a sync and <MARK>, and counts the bytes until the sync comes round
;; again. The sectors' bytes, <SectorCount> x (256 + <SectorOverhead>), must fit in that; what is left, divided by the
;; sectors, is the gap after each (<TailGap>, at least <TailGapMinimum>), with the remainder in <SpareBytes>. It
;; erases the track again and writes each sector: a sync, the header block (its ID, the checksum, the sector, the track
;; and the disk ID), <HeaderGap> $00 bytes, a sync, the data block (its ID, 256 $00 bytes and their checksum, 0), and
;; <TailGap> + 1 $00 bytes. Then it reads them back: each header in turn, its checksum, each data block all $00, and
;; the gap at the track's end within <GAP_TOLERANCE> of what the sums gave. A try that fails counts in <FormatTries>,
;; and the tenth ends the job.
;;
;; Interrupts are off for each try, so the motor's and the stepper's ticks wait. The track's length has a borrow slip:
;; when the sectors' total has a low byte of 0, the subtraction takes a borrow it shouldn't, 256 bytes; no zone's
;; sums give one. A count that runs out inside <CountToSync> leaves its return address on the stack, where it stays
;; until a job fails: the controller resets the stack only then.
;; In: A = <FormatTrack>, X = the drive, HeaderPointer = the job's header
;; Entry:
;;   Failed = counts a failed try, with <RESULT_FORMAT>
;;   CountFailure = counts a failed try with the result in A
OneTrack = $0533

.endscope

.scope Format continued
.scope OneTrack

Failed = $0682

CountFailure = $0684

.endscope
.endscope

.scope Format continued
.using Controller

;; Ends a write: writes X once more, then goes back to reading as it starts out, with ERROR counted again, and skips
;; three bytes while the read/write logic settles.
;; In: X = the byte
;; Out: X = 0
StopWriting = $070D

;; Starts writing, with ERROR left out of the interrupt flags.
;; In: A = the <ViaPeripheralControl> value
;; Out: Y = <VIA_ERROR>
;; Keeps: A, X
StartWriting = $0727

;; Waits until the byte before is on its way to the head, then gives the read/write logic the next one.
;; In: X = the byte
;; Keeps: A, X, Y
PutByte = $072E

;; Waits for the next byte read, and reads it.
;; Out: A = the byte
;; Keeps: X, Y
GetByte = $0737

;; Counts the bytes that pass until a sync, into <TrackLengthHigh> and <TrackLengthLow>; the flags are cleared so the
;; next byte read is the first after the sync. With no sync in 65536 bytes, it fails the try (<OneTrack::Failed>),
;; leaving its return address on the stack.
;; Out: TrackLengthHigh = the count's high byte, TrackLengthLow = its low byte, Y = the same
;; Keeps: X
CountToSync = $073E

;; Sets the job's header to <FormatTrack> and sector 0, with its checksum, and starts <HeaderSector> and
;; <HeaderChecksum> from it.
;; In: HeaderPointer = the job's header
;; Out: A = the checksum
;; Keeps: X
SetHeader = $0765

;; Erases the track: writes <ERASE_PAGES> pages of $00 bytes, the first only 16 bytes long (the LDY #0 before
;; <StartWriting> is undone by it), more than a turn, and stays writing.
;; Out: X = 0, Y = 0
Erase = $0780

;; Each drive's stepper phase bits in <ViaPortB>, as the controller's ROM has them, for the bump.
StepperMasksCopy = $079A

;; The sector being written or checked; the ROM's $48 is never used.
HeaderSector = $079C

;; The checksum of the header being written, or the one read; the ROM's $53 is never used.
HeaderChecksum = $079D

;; The remainder of the division of the gaps' bytes by the sectors; the ROM's $50 is never used.
SpareBytes = $079E

.endscope

.scope Format continued
.scope Erase

;; The pages left to write.
PagesLeft = $079F

.endscope
.endscope

.scope Format continued
.using Controller

;; The high byte of a count of bytes, from <CountToSync>: the track's length when it is measured; <Erase> counts its
;; pages in it. The ROM's $AA is never used.
TrackLengthHigh = $079F

;; The low byte of a count of bytes, from <CountToSync>: the byte after the routine, where the copy puts the DOS's
;; <LowRomChecksum>, which the routine overwrites.
TrackLengthLow = $07A0

.endscope


;; The controller's ID byte, which the controller writes at its reset (it sees it as $0400): <CONTROLLER_2040> for the
;; 2040's and 4040's controllers, <CONTROLLER_2030> for the controller the listing calls the 2030's. The start-up
;; chooses the controller's table by it (<Startup::SetControllerTables>). While it is non-zero, the controller code the
;; reset leaves running (<Format::Stop>) waits; the start-up's RAM test clears it, and the controller restarts.
;; Also: ID (D4040)
ControllerId = $1000

;; The job queue, a byte per buffer, 15 of them (the controller sees it at $0403): a job code (`JOB_`) with the drive in
;; bit 0, which the controller replaces with its result, below $80, when it is done: 1 for success, 2 and up for an
;; error, which the DOS reports as messages 20 to 29.
;; Also: JOBS (D4040)
JobQueue = $1003

;; The jobs' headers, eight bytes a buffer (the controller sees them at $0421): the disk ID's two bytes, the track, then
;; the sector; the rest is the controller's.
;; Also: HDRS (D4040)
JobHeaders = $1021

;; The controller's table, which the start-up copies from <ControllerTables> (the controller sees it at $0499): the
;; sectors on a track in each of the four zones, innermost first (17, 18, 19 and 21 for tracks 31-35, 25-30, 18-24 and
;; 1-17), then the gap the format writes after a header, the smallest gap count it accepts after each sector, and the
;; format's letter (<FormatType>).
;; Also: NUMSEC (D4040)
SectorsPerTrack = $1099

;; The format's letter, the controller table's last byte: "A" (<FORMAT_2040>), which NEW writes in the BAM and a disk
;; must have to be written.
;; Also: VERNUM (D4040)
FormatType = $109F

;; The address <Startup::Reinitialize> jumps to, which the start-up sets to <Startup::Reset::Initialize>: UI and U9
;; reach it through <UserCommandVectors>, and a program can point it elsewhere.
;; Also: VNMI (D4040)
NmiVector = $10F0

.scope Idle continued

;; Cleared before each command; nothing reads it.
;; Also: NMIFLG (D4040)
NmiDebounce = $10F2

.endscope

;; The block availability map: which blocks of each disk are free. Each drive's BAM, the first sector of track 18, is
;; held in a buffer of its own (<Drive0Bam>, <Drive1Bam>); this family reads and writes it, allocates and frees blocks
;; in it and keeps the free counts. Its variables here are the allocation's.
.scope Bam

;; Non-zero to stop a changed disk being initialized on its next use; the start-up's RAM test clears it, and only a
;; memory write sets it.
;; Also: AUTOFG (D4040)
AutoInitializeOff = $10F3

.endscope


;; Buffer 0, where the data buffers start. A command that formats copies the controller's format routine here and to the
;; two buffers after it (<Commands::Format>), and the start-up its stop routine (<Format::Stop>), for the controller to
;; run at $0500.
;; Also: BUFS (D4040)
Buffers = $1100

;; Drive 0's BAM, buffer 12: the first sector of track 18.
;; Also: BAM0 (D4040)
Drive0Bam = $4100

.scope Directory continued

;; The listing line being built, 36 bytes in drive 0's BAM buffer after the BAM's own (from its byte 180).
;; Also: NAMBUF (D4040)
ListingLine = $41B4

.endscope


;; Drive 1's BAM, buffer 13.
;; Also: BAM1 (D4040)
Drive1Bam = $4200

;; The command channel's text, and an OPEN's name: <COMMAND_LENGTH_MAX> bytes, which <Commands::ClearBuffer> clears. A
;; command is cut at 41 bytes in revision 1; revision 2 takes up to 59, so that a longer one is reported as too long:
;; the 59th byte lands on <Commands::StringLength>, which the parser never takes as a length: it only compares that byte
;; with a RETURN, and takes the command as 58 characters when it is one, or as 57 when the byte before is one, and
;; otherwise rejects it.
;; Also: CMDBUF (D4040)
CommandBuffer = $4300

.scope Commands continued

;; The length of the name being moved from the command buffer.
;; Also: STRSIZ (D4040)
StringLength = $433A

.endscope

.scope Files continued

;; OPEN's secondary address, kept while it parses.
;; Also: TEMPSA (D4040)
SavedSecondary = $433B

.endscope


;; The job code being set up, and a sector number meanwhile.
;; Also: CMD (D4040)
JobCommand = $433C

.scope Bam continued

;; The free-block search's limit on the track: its count of sectors, one past the highest (the search tries that
;; sector too, which doesn't exist).
;; Also: LSTSEC (D4040)
LastSector = $433D

.endscope


;; A bit per buffer, two bytes, set while in use: buffer n is bit n. The start-up sets bits 12-15, the BAMs', the
;; command buffer's and the error message's, so only the data buffers are handed out.
;; Also: BUFUSE (D4040)
BuffersInUse = $433E

;; Each drive's disk ID, two bytes a drive, which the jobs' headers take.
;; Also: DSKID (D4040)
DiskId = $4340

;; The sectors between a file's blocks that the free-block search skips; 10 from the start-up.
;; Also: SECINC (D4040)
SectorInterleave = $4344

;; The directory search's last match, the file name's number, or $FF.
;; Also: ENTFND (D4040)
EntryFound = $4345

;; Set while a channel reads the directory as a program.
;; Also: DIRLST (D4040)
ListingActive = $4346

;; Set when the command channel's text is complete, for the idle loop to run.
;; Also: CMDWAT (D4040)
CommandWaiting = $4347

;; A bit per channel, set while it is free.
;; Also: LINUSE (D4040)
FreeChannels = $4348

;; Which entry of <ChannelBuffer> or <ChannelSecondBuffer> (its index plus 8) holds the active buffer.
;; Also: LBUSED (D4040)
ActiveBufferSlot = $4349

;; The record size of the relative file being opened or found.
;; Also: REC (D4040)
RecordSize = $434B

;; The track of the relative file's first side sector.
;; Also: TRKSS (D4040)
SideSectorTrack = $434C

;; Its sector.
;; Also: SECSS (D4040)
SideSectorSector = $434D

;; The last job each buffer was given, 14 entries (the data buffers and the BAMs), for retries and its drive (bit 0).
;; Also: LSTJOB (D4040)
LastJobs = $434E

;; The DOS's side of the job queue: setting up a job, queueing it for the controller, waiting for it and, when it fails,
;; retrying it and bumping the head.
.scope Jobs

;; A failed job's recovery: bits 0-4 the tries of a job, bits 0-5 the recoveries after a bump, bit 7 set for none. 10
;; from the start-up.
;; Also: REVCNT (D4040)
Retries = $435C

;; Each buffer's tries left for its job, 14 entries.
;; Also: ERRCNT (D4040)
ErrorCounts = $435D

.endscope


;; Each channel's directory entry, to update at CLOSE, packed as <FileNameEntry> packs it.
;; Also: DIRENT (D4040)
ChannelEntry = $436B

;; A command's held error, which a command that fails a check can set before it is reported (the parser's clashing
;; bits, a relative record's overflow), and B-A's work byte; the error recovery clears it. The 4040's error LED doesn't
;; flash, so nothing here counts its flashes.
;; Also: ERWORD (D4040)
PendingError = $4373

.scope Files continued

;; The first sector of the last program loaded.
;; Also: PRGSEC (D4040)
LastProgramSector = $4374

.endscope


;; The channel of the file being written.
;; Also: WLINDX (D4040)
WriteChannel = $4375

;; Two bytes: a block count, a file's in the listing or the free total.
;; Also: NBTEMP (D4040)
BlockTotal = $4377

;; The length of the command in the command buffer.
;; Also: CMDSIZ (D4040)
CommandLength = $4379

;; The command's index in the command table.
;; Also: CMDNUM (D4040)
CommandNumber = $437A

.scope Commands continued

;; The command letter, or the character the parser looks for.
;; Also: CHAR (D4040)
Character = $437B

.endscope


;; The end of a name in the command buffer, its last index plus one.
;; Also: LIMIT (D4040)
StringEnd = $437C

;; The number of names before "=".
;; Also: F1CNT (D4040)
FirstStreamEnd = $437D

;; The number of names in all.
;; Also: F2CNT (D4040)
SecondStreamEnd = $437E

;; The number of the first name after "=".
;; Also: F2PTR (D4040)
SecondStreamStart = $437F

;; For each file name, where it starts in the command buffer, with the end after the last (6 entries).
;; Also: FILTBL (D4040)
FileNameStart = $4380

;; For each file name, the track of its file's first block once found, 0 if none.
;; Also: FILTRK (D4040)
FileNameTrack = $4386

;; For each file name, its file's first sector; the block commands' numbers too.
;; Also: FILSEC (D4040)
FileNameSector = $438B

;; Counts "*" and "?" while a name is parsed.
;; Also: PATFLG (D4040)
PatternFlag = $4390

.scope Commands continued

;; The command's shape as parsed, checked against its pattern in <CommandPatterns>: bit 7 a pattern in the first
;; names, bit 6 more than one first name, bit 5 first names given, bits 3, 2 and 1 the same for the second names, bit 0
;; no second names (bit 4 is never set).
;; Also: IMAGE (D4040)
Structure = $4391

.endscope


;; The drives still to search.
;; Also: DRVCNT (D4040)
DriveSearches = $4392

.scope Directory continued

;; Set while the search goes on to the other drive.
;; Also: DRVFLG (D4040)
DriveSearchFlag = $4393

.endscope


;; The last drive used without an error, the default.
;; Also: LSTDRV (D4040)
LastDrive = $4394

.scope Directory continued

;; Set once every name has been found.
;; Also: FOUND (D4040)
Found = $4395

;; The directory sector being searched.
;; Also: DIRSEC (D4040)
SearchSector = $4396

.endscope


;; The sector of the first free directory entry seen, 0 if none.
;; Also: DELSEC (D4040)
FreeEntrySector = $4397

;; That entry's offset.
;; Also: DELIND (D4040)
FreeEntryIndex = $4398

.scope Directory continued

;; 0 at the directory's last block.
;; Also: LSTBUF (D4040)
LastBlock = $4399

.endscope


;; The offset of the directory entry being looked at.
;; Also: INDEX (D4040)
EntryOffset = $439A

.scope Directory continued

;; The entries left in the directory sector.
;; Also: FILCNT (D4040)
EntriesLeft = $439B

.endscope


;; The file type a search must match, 0 for any.
;; Also: TYPFLG (D4040)
MatchType = $439C

.scope Files continued

;; OPEN's mode, one of MODE_ (read 0).
;; Also: MODE (D4040)
Mode = $439D

.endscope


;; Set to return a job's error to the caller instead of reporting it.
;; Also: JOBRTN (D4040)
JobErrorReturn = $439E

;; The error message, buffer 15, which the error channel reads: the page's last 36 bytes.
;; Also: ERRBUF (D4040)
ErrorBuffer = $43DC

;; The format routine's bytes in the DOS's ROM, which <Commands::Format> copies, with the 96 bytes after them, to
;; buffers 0 to 2 ($1100-$13FF, the controller's $0500-$07FF) for the controller to run as an execute job.
;;
;; Run once per track, it formats the disk from track 1 to 35: it erases the track, measures it, writes the sectors
;; with the gaps that make them fill it, and reads them back. See <Format::Execute>.
;; Also: CODE (D4040)
FormatCode = $D000

;; The $D000 chip's checksum byte, chosen so that the start-up's sum of the chip's bytes (<Startup::Reset::TestRom>)
;; comes to the chip's first page, $D0. Each revision's chip has its own.
;; Also: DCHKSM (D4040)
LowRomChecksum = $D2A0

;; The commands' letters, IVDMBUPCRSN; the parser's command number is the index: I initialize, V validate, D
;; duplicate, M memory, B block, U user, P position, C copy, R rename, S scratch, N new.
;; Also: CMDTBL (D4040)
CommandLetters = $D2A1

;; Each command's routine, low bytes.
;; Also: CJUMPL (D4040)
CommandRoutinesLow = $D2AC

;; And high bytes.
;; Also: CJUMPH (D4040)
CommandRoutinesHigh = $D2B7

;; Where <CommandPatterns> would start if it held a pattern for command 0, so that the command's number indexes the
;; table (LOAD's is <Commands::LOAD_STRUCTURE>, 11): the table's address less 7, copy's number. The listing's STRUCT
;; is this address, the byte after copy's pattern less <Commands::FIRST_PARSED>; its bytes are the end of
;; <CommandRoutinesHigh>.
;; Also: STRUCT (D4040)
PATTERN_ORIGIN = $D2BB

;; The patterns of the commands that take names: copy, rename, scratch and new, then LOAD's. Each byte holds the bits of
;; <Commands::Structure> that the command forbids, which the parser checks (<Commands::ParseNames>). The bits are: 7 a
;; pattern in the first names, 6 more than one first name, 5 first names given; 3 a pattern in the second names, 2 more
;; than one second name, 1 second names given; 0 no second names. Bit 4, set in some patterns, is never set in the
;; structure. <PATTERN_ORIGIN> indexes the table by the command's number.
CommandPatterns = $D2C2

;; The last track of each zone, 17, 24, 30 and 35. Nothing reads it; <SectorsOnTrack> uses <ZoneLimits>.
;; Also: TRKTBL (D4040)
ZoneLastTracks = $D2C7

;; OPEN's modes: R, W, A, M.
;; Also: MODLST (D4040)
FileModes = $D2CB

;; The types OPEN takes: D, S, P, U, L.
;; Also: TPLST (D4040)
OpenTypeLetters = $D2CF

;; The types' names' first letters, DSPUR (DEL, SEQ, PRG, USR, REL)...
;; Also: TYPLST (D4040)
TypeFirstLetters = $D2D4

;; ...second, EERSE...
;; Also: TP1LST (D4040)
TypeSecondLetters = $D2D9

;; ...and third, LQGRL.
;; Also: TP2LST (D4040)
TypeThirdLetters = $D2DE

;; 0: BIT clears negative and overflow and sets zero.
;; Also: ER00 (D4040)
BitZero = $D2E3

;; $3F: BIT clears negative and overflow.
;; Also: ER0 (D4040)
BitNeither = $D2E4

;; $7F: overflow set, negative clear.
;; Also: ER1 (D4040)
BitOverflow = $D2E5

;; $BF: negative set, overflow clear.
;; Also: ER2 (D4040)
BitNegative = $D2E6

;; $FF: negative and overflow set.
;; Also: ER3 (D4040)
BitBoth = $D2E7

;; Each drive's BAM page: $41 for drive 0 (<Drive0Bam>), $42 for drive 1 (<Drive1Bam>).
;; Also: IPBM (D4040)
BamPages = $D2E8

;; The controllers' tables, a row of <CONTROLLER_TABLE_SIZE> bytes each, one of which the start-up copies to
;; <SectorsPerTrack> (<Startup::SetControllerTables>): the sectors on a track in each zone, innermost first, then the
;; gap after a header, the smallest gap count after each sector, and the format's letter. The first row is the 2040's
;; and 4040's (17, 18, 19 and 21 sectors, "A"), the second for the controller the listing calls the 2030's (14, 15, 16
;; and 18, "B").
;; Also: SECTRK (D4040)
ControllerTables = $D2EA

.scope Format continued
.using Controller

;; The controller's stop: 6504 code that <Startup::Reset> copies, with the bytes after it, to buffer 0 and runs as a
;; jump job before it tests the shared RAM. It clears job 0's queue byte, which tells the DOS the controller answered,
;; then waits with interrupts off in the controller ROM's halt loop (<Controller::HaltEntry>) until the RAM test leaves
;; <Controller::ControllerId> 0, when the controller falls into its reset and starts afresh. <Commands::Format>'s copy
;; puts its first eight bytes at $07F8 too (the copy ends before its last), where nothing runs it.
;; Also: TABJMP (D4040), ROM1 (D4040)
Stop = $D2F8

.endscope

.scope Startup continued

;; Shows a self-test's failure, forever: it blinks all three LEDs (the error LED and both drives') the error number plus
;; one times, a third of a second on and a third off at 1 MHz, stays dark three periods more, and blinks it again. The
;; stack pointer holds the number, so the blinking uses no RAM, which may be what failed. Never returns. The blinks:
;; - 1: the zero page.
;; - 2, 3 and 4: the ROM at $F000, $E000 and $D000 (its checksum).
;; - 5: the controller, which didn't answer.
;; - 6, 7, 8 and 9: the shared RAM at $1000, $2000, $3000 and $4000.
;; - 10: a controller whose ID is neither of the two known. After UI or U9, which skip the self-test, the blinks are
;;   two more than whatever <Temporary> held instead.
;; In: Y = the first delay's count (any)
;; Entry:
;;   Numbered = blinks <FaultNumber>
;; Also: PEZRO (D4040)
BlinkFault = $D301

.endscope

.scope Startup continued
.scope BlinkFault

;; Blinks <FaultNumber>.
;; Also: PERR (D4040)
Numbered = $D304

;; The number again, for each round.
;; Also: PE20 (D4040)
Again = $D307

;; One blink: all three LEDs on for 256 counts of 256.
;; Also: PE30 (D4040)
Blink = $D308

;; Counts A up to 0, Y times (256 once Y is 0).
;; Also: PD10 (D4040)
OnOuter = $D30E

;; The count up.
;; Also: PD20 (D4040)
OnInner = $D30F

;; Then as long off.
;; Also: PE40 (D4040)
Pause = $D319

;; Counts A up to 0, 256 times.
;; Also: PD11 (D4040)
OffOuter = $D31A

;; The count up.
;; Also: PD21 (D4040)
OffInner = $D31B

.endscope
.endscope

.scope Startup continued

;; Starts the DOS from power-on, the processor's reset: sets the RIOTs' ports, tests the zero page, the ROMs, the
;; controller and the shared RAM (blinking the LEDs forever at a failure, <BlinkFault>), then sets up the DOS's
;; tables. The controller starts on its own at the same time, from its own ROM, so the test of the controller is a
;; handshake: the DOS copies the controller's stop routine (<Format::Stop>) to buffer 0 and gives it a jump job; the
;; routine ends the job and parks the controller in its ROM, where it waits while <ControllerId> is non-zero. The test
;; of the first shared RAM leaves it zero, which lets the controller restart from its reset, clearing the job queue and
;; writing its ID, which <SetControllerTables> then checks. Never returns: it falls through the set-up into the idle
;; loop (<Idle::Loop>).
;; Entry:
;;   Initialize = sets up the tables without the self-test; <NmiVector> points here, for UI and U9
;; Also: DSKINT (D4040)
Reset = $D32B

.endscope

.scope Startup continued
.scope Reset

;; The zero page test: each byte is first set to its own address...
;; Also: PU10 (D4040)
FillZeroPage = $D348

;; ...then counted up to $FF, checked, and one more to 0, so the zero page ends clear (<FaultNumber> 0 with it).
;; Also: PU20 (D4040)
CheckZeroPageByte = $D34E

;; Increments the byte until Y, one ahead of it, wraps.
;; Also: PU30 (D4040)
CountUp = $D351

;; Tests a 4 KB ROM chip, from the one at $F000 down to $D000: sums its bytes from its last page down, adding each
;; carry back in, and the sum must be the chip's first page (its checksum byte makes it so).
;; In: X = the page after the chip, 0 for the first
;; Also: RM10 (D4040)
TestRom = $D362

;; The chip's next page down.
;; Also: RT10 (D4040)
NextPage = $D36E

;; Adds the page's bytes.
;; Also: RT20 (D4040)
AddByte = $D370

;; Blinks <FaultNumber> if not equal.
;; Also: PERR2 (D4040)
ToBlinkFault = $D37D

;; The controller's test: <Format::Stop>'s page to buffer 0 (Y is 0)...
;; Also: RCON1 (D4040)
CopyStop = $D383

;; Waits about a tenth of a second for the job's byte to clear: X counts from $D0 (the last ROM's page) down past
;; $80, a pass of 256 counts each.
;; Also: CDELAY (D4040)
WaitForController = $D393

;; The shared RAM's test, its four 1 KB chips from $1000.
;; Also: CR20 (D4040)
TestRam = $D3A0

;; Tests the chip at page A.
;; Also: CR30 (D4040)
NextChip = $D3A2

;; Fills its four pages with each byte's offset plus its page...
;; Also: RAMTST (D4040)
FillChip = $D3A6

;; Fills a byte, and the next page after 256.
;; Also: RA10 (D4040)
FillRam = $D3A8

;; ...then, from the top down, checks each byte, writes its inverse and checks that, and leaves it 0.
;; Also: RA30 (D4040)
CheckRamPage = $D3B8

;; Checks a byte, downward.
;; Also: RA40 (D4040)
CheckRamByte = $D3BA

;; The set-up, which UI and U9 enter through <NmiVector>: a new stack, and the LEDs off.
;; Also: DIAGOK (D4040)
Initialize = $D3DC

;; Sets <BufferPositions>: each data and BAM buffer's pointer to its page's start, from <BufferPages>...
;; Also: INTTAB (D4040)
SetBufferPointers = $D3F4

;; Sets buffer Y's pointer, at X.
;; Also: INTT1 (D4040)
NextBuffer = $D3F8

;; Clears an entry of <SecondaryChannels>.
;; Also: DSKIN1 (D4040)
ClearChannelTable = $D41F

;; Frees a channel's buffers and side sector.
;; Also: DSKIN2 (D4040)
FreeBuffers = $D426

.endscope
.endscope

.scope Startup continued

;; Copies the controller's table for the controller's ID to <SectorsPerTrack>, and sets the start-up message, 73, with
;; <Track> and <Sector> 0. A controller that wrote neither ID blinks a fault forever (<BlinkFault>). After the power-on
;; self-test it is error 9, ten blinks. After UI or U9, which skip the test, it is one more than whatever <Temporary>
;; held, so two more blinks. Never returns: it falls into <BumpBothDrives> and the idle loop.
;; Also: SETSEC (D4040)
SetControllerTables = $D46B

.endscope

.scope Startup continued
.scope SetControllerTables

;; Or the 2030's, the second row.
;; Also: SETS10 (D4040)
Check2030 = $D474

;; Neither: blinks the next error number.
;; Also: SETS20 (D4040)
Unknown = $D47A

;; Copies the row from X.
;; Also: SETS30 (D4040)
Known = $D47F

;; Copies a byte.
;; Also: SETS40 (D4040)
CopyTable = $D481

;; The start-up message, 73, `CBM DOS V2`, for the error channel.
;; Also: SETERR (D4040)
PowerOnMessage = $D48D

.endscope
.endscope

.scope Startup continued

;; Bumps both drives' heads, to find track 1 (each job's header's track is set to 1), and lets ATN interrupt; the
;; bumps run while the idle loop waits. Never returns: it falls into the idle loop (<Idle::Loop>).
;; Also: PONBMP (D4040)
BumpBothDrives = $D492

.endscope

.scope Idle continued

;; The idle loop, where the DOS waits for the bus: it runs a command waiting from the command channel or an OPEN's name,
;; then, forever, lights each drive's LED while a file is open on it (on secondary addresses 0-14) or a job of the job
;; queue runs on it. The ATN interrupt (<Ieee::AtnInterrupt>) leaves it, and ends by jumping back here, so a command
;; written to the command channel runs after the bus's next ATN, its UNLISTEN.
;; Also: IDLE (D4040)
Loop = $D4A6

.endscope

.scope Idle continued
.scope Loop

;; The LEDs' scan, with ATN's interrupt on.
;; Also: IDLE2 (D4040)
Scan = $D4B7

;; Counts a secondary address's open file on its drive: the drive of its active buffer's last job.
;; Also: FILO1 (D4040)
CheckSecondary = $D4C2

;; The next secondary address down.
;; Also: FILO2 (D4040)
NextSecondary = $D4DA

;; Counts each job still running, on its drive, in the data buffers' entries.
;; Also: TSTFIL (D4040)
ScanJobs = $D4DE

;; Counts buffer Y's job if it is running (bit 7 set).
;; Also: FIL5 (D4040)
CheckJob = $D4E0

;; The next buffer down.
;; Also: FIL6 (D4040)
NextJob = $D4EA

;; Drive 1's LED.
;; Also: FILO3 (D4040)
CheckDrive1 = $D4FB

;; Writes the LEDs, and scans again.
;; Also: FILO4 (D4040)
SetLeds = $D503

.endscope
.endscope

.scope Ieee continued

;; The ATN interrupt, the IRQ, which takes the PET's commands. It drops whatever the DOS was doing (a new stack), lets
;; the bus's lines go, and takes each byte the PET sends under ATN: its own LISTEN or TALK addresses it (and makes it
;; the listener or the talker), any other LISTEN, TALK, <UNLISTEN> or UNTALK unaddresses it (<UNLISTEN> also stops it
;; listening, and any TALK or UNTALK not its own stops it talking), and a secondary address while addressed sets
;; <SecondaryAddress>, closing the channel when it is CLOSE's. When the PET lets ATN go, the drive listens (<Listen>),
;; talks (<Talk>) or does neither, and goes to the idle loop. Never returns: it ends in <Idle::Loop>.
;; Out: Listening, Talking, Addressed, SecondaryAddress, SecondaryCommand = as the commands set them
;; Also: ATNIRQ (D4040)
AtnInterrupt = $D50A

.endscope

.scope Ieee continued
.scope AtnInterrupt

;; Ready for a command byte: ATNA set to match ATN, NRFD let go (ready), NDAC held low (not yet accepted).
;; Also: ATN10 (D4040)
Acknowledge = $D51D

;; Waits for a byte (DAV low) while ATN is held; when ATN goes, the commands are over.
;; Also: ATN20 (D4040)
WaitForCommand = $D525

;; Takes the byte: NRFD low (busy), EOI's state, the byte inverted from the data lines, then NDAC let go
;; (accepted).
;; Also: ATN30 (D4040)
NextCommand = $D52E

;; Decodes the command by its kind, bits 5 and 6 (Y is 0 for the flags cleared).
;; Also: DCDE (D4040)
DecodeCommand = $D549

;; LISTEN: its own makes it the listener; <UNLISTEN> stops it listening; any other only unaddresses it.
;; Also: DCDE20 (D4040)
ListenCommand = $D55D

;; No longer addressed: the secondary addresses that follow aren't its.
;; Also: DCDE30 (D4040)
Unaddressed = $D569

;; Its own LISTEN: listening, not talking.
;; Also: DCDE40 (D4040)
OwnListen = $D56E

;; Addressed, with no secondary address yet.
;; Also: DCDE50 (D4040)
DefaultSecondary = $D572

;; TALK: any TALK or UNTALK stops it talking; its own makes it the talker, and stops it listening.
;; Also: DCDE60 (D4040)
TalkCommand = $D57C

;; A secondary address, its own once addressed: the byte, its address, and CLOSE's at once.
;; Also: DCDE70 (D4040)
SecondaryByte = $D58A

;; Waits for the PET to let DAV go, then takes the next command.
;; Also: DCDE80 (D4040)
;; Also: ATN40 (D4040)
CommandDone = $D5A1

;; ATN is gone. The listener: ATNA cleared to match, NRFD held low until <Listen> is ready, and interrupts on.
;; Also: ATN50 (D4040)
AtnReleased = $D5A9

;; Otherwise ATNA cleared and NDAC let go, and the talker talks.
;; Also: ATN60 (D4040)
NotListening = $D5BC

;; Also: ATN70 (D4040)
ToIdle = $D5CC

.endscope
.endscope

.scope Ieee continued

;; Listens: takes each byte the PET sends, as a listener, for the channel the secondary address writes to (or an OPEN's
;; name), and stores it (<Files::AcceptByte>), until ATN interrupts it. Without a channel to write to: on secondary
;; address 1, which SAVE uses, it takes every byte and drops it, until ATN, so that a SAVE whose file didn't open runs
;; to its end; on any other it doesn't take the first byte, holding NDAC low until the PET gives up and lets DAV
;; go, and returns: the only way it returns, as ATN's interrupt ends it otherwise. Interrupts are off from taking a byte
;; to storing it, so an ATN doesn't cut a byte's storing short.
;; In: SecondaryAddress, SecondaryCommand = from the ATN commands
;; Also: LISTEN (D4040)
Listen = $D5CF

.endscope

.scope Ieee continued
.scope Listen

;; Waits for the byte (DAV low).
;; Also: LSN10 (D4040)
WaitForByte = $D5D7

;; So does an OPEN's name.
;; Also: LSN15 (D4040)
NotWriting = $D5E6

;; No channel: secondary address 1's bytes are dropped.
;; Also: LSN20 (D4040)
NoChannel = $D5EE

;; Any other's byte is refused: waits for the PET to let DAV go, then lets NDAC go, and returns.
;; Also: LSN21 (D4040)
Refuse = $D5F4

;; Drops bytes until ATN: NRFD low and NDAC let go (accepted)...
;; Also: LSN25 (D4040)
Discard = $D602

;; ...then, once DAV is high, NDAC low and NRFD let go (ready).
;; Also: LSN26 (D4040)
DiscardReady = $D612

;; Waits for DAV high, as it already is, so the loop runs freely: NDAC is let go again at once, before the PET has
;; put the next byte, which the PET then finds accepted as soon as it pulls DAV. The bytes are dropped all the same.
;; Also: LSN28 (D4040)
DiscardNext = $D627

;; Takes the byte: NRFD low (busy), EOI's state, the byte inverted from the data lines, then, with interrupts off,
;; NDAC let go (accepted).
;; Also: LSN30 (D4040)
NextByte = $D62F

;; Waits for the PET to let DAV go, holds NDAC low for the next byte, and stores this one.
;; Also: LSN40 (D4040)
WaitForRelease = $D64B

;; Interrupts on, and the next byte.
;; Also: LSTRTN (D4040)
ToListen = $D65B

.endscope
.endscope

.scope Ieee continued

;; Talks: sends the bytes of the channel the secondary address reads, as the talker, each fetched ahead
;; (<Files::NextByte>), the last with EOI, until the channel has no more, ATN interrupts it, or no listener is left.
;; It returns when the channel isn't ready or has sent its last byte, and with no listener left jumps to <Idle::Loop>.
;; In: SecondaryAddress = from the ATN commands
;; Also: TALK (D4040)
Talk = $D65F

.endscope

.scope Ieee continued
.scope Talk

;; Sends the channel's next byte, if it has one (status bit 7).
;; Also: TALK1 (D4040)
NextByte = $D664

;; Also: NOTLK (D4040)
NotReady = $D66A

;; Waits for every listener to be ready (NRFD high), puts the byte on the data lines, and pulls DAV, with EOI unless
;; the status's <CHANNEL_MORE> bit, EOI's own bit, is set.
;; Also: TLK10 (D4040)
WaitForListeners = $D66B

;; Waits for the listeners to start taking it (NRFD low). NRFD and NDAC both high means no listener: DAV and EOI
;; are let go, and the drive goes idle.
;; Also: TLK20 (D4040)
WaitForTaken = $D681

;; Fetches the next byte meanwhile.
;; Also: TLK30 (D4040)
FetchNext = $D693

;; Waits for every listener to accept it (NDAC high).
;; Also: TLK35 (D4040)
WaitForAccepted = $D696

;; Lets the data lines, DAV and EOI go.
;; Also: TLKRTN (D4040)
ReleaseLines = $D69B

;; Waits for the listeners to pull NDAC low again, then sends the next.
;; Also: TLK40 (D4040)
WaitForNextCycle = $D6A8

.endscope
.endscope

.scope Bam continued

;; Finds the next free block for a file after the active buffer's block, marks it used in the BAM (<MarkUsed>) and
;; returns it in <Track> and <Sector>.
;;
;; It looks on the block's own track first, then track by track away from the directory's track, to the disk's edge;
;; then from the directory's other side, outward; then on the first half again, from beside the directory. On a track
;; with free sectors it takes the first free one from the block's sector plus <SectorInterleave>, so that the next
;; block comes round under the head soon after the last.
;; Entry:
;;   Search = with <Track>, <Sector> and <Temporary>, the passes allowed, set (<Directory::NewBlock> allows 1)
;; Out: Track, Sector = the block, now used in the BAM
;; Errors:
;;   72 DISK FULL (<ERROR_DISK_FULL>, through <Commands::Fail>) = no track in the passes has a free sector, or the
;;     block's track is the directory's and it is full
;;   71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = a track's free count disagrees with its bits
;;     (<CheckTrackCount>), or none of the sectors the count says are free is
;; Also: NXTTS (D4040)
AllocateNext = $D6AF

.endscope

.scope Bam continued
.scope AllocateNext

;; Points <BamPointer> at the drive's BAM: revision 1 does it here, revision 2 calls <SetPointer>, which does the
;; same.
;; Also: NXTDS (D4040)
Search = $D6B6

;; Does the track have a free sector? If not, the next track away from the directory: on the directory's track
;; itself the disk is full.
;; Also: NXT1 (D4040)
TestTrack = $D6B9

;; 72 DISK FULL. It does not return.
;; Also: NXTERR (D4040)
DiskFull = $D6DE

;; Below the directory: the track before, until track 0; then on from the track after the directory's, upward, as
;; the next pass.
;; Also: NXT2 (D4040)
Downward = $D6E3

;; The track has free sectors: the first sector to try is <SectorInterleave> past the block's. <LastSector> is the
;; track's sector count, and <JobCommand>, borrowed, counts the sectors tried.
;;
;; Past the track's end the sector wraps round, but not exactly: a sector equal to the count is kept (and tried,
;; though the track has no such sector), and one past it gives its excess less 1, or 0.
;; Also: FNDNXT (D4040)
TrackHasRoom = $D6F5

;; From sector 0.
;; Also: FNDN3 (D4040)
FromSectorZero = $D71A

;; The track's bits, shifted to just before <Sector> (<LoadTrack>).
;; Also: FNDN0 (D4040)
FindSector = $D71E

;; Is the sector free? If so it is taken. When <JobCommand> goes below 0, one more sector than the count tried
;; without a free one, it is 71 DIR ERROR.
;; Also: FNDN1 (D4040)
TestSector = $D721

;; The next sector, up to the one numbered as the count; after it, round to sector 0 (where the bits are loaded
;; again).
;; Also: FNDN5 (D4040)
NextSector = $D730

;; Free: marked used (<MarkUsed>), which returns.
;; Also: FNDN2 (D4040)
Found = $D73B

.endscope
.endscope

.scope Bam continued

;; Finds the first free block for a new file, marks it used in the BAM (<MarkUsed>) and returns it in <Track> and
;; <Sector>: the lowest free sector on the free track nearest the directory's, trying the track below it before the
;; track the same distance above (17, 19, 16, 20 and so on).
;; Out: Track, Sector = the block, now used in the BAM
;; Errors:
;;   72 DISK FULL (<ERROR_DISK_FULL>, through <Commands::Fail>) = no track has a free sector
;;   71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = a track's free count disagrees with its bits
;;     (<CheckTrackCount>), or no bit is set on a track whose count says it has free sectors
;; Also: INTTS (D4040)
AllocateFirst = $D73E

.endscope

.scope Bam continued
.scope AllocateFirst

;; The track below, then its mirror above the directory (36 less it): the first with a free sector, its BAM
;; offset in Y, is used.
;; Also: LOOP (D4040)
TestPair = $D745

;; The track, from its BAM offset; its bits loaded from sector 0 (<LoadTrack>).
;; Also: FNDSEC (D4040)
FindSector = $D763

;; Each sector in turn, until one is free; after 256 tries, 71 DIR ERROR.
;; Also: FND1 (D4040)
TestSector = $D76F

;; Free: marked used (<MarkUsed>), which returns.
;; Also: FND3 (D4040)
Found = $D77D

.endscope
.endscope

.scope Bam continued

;; Points <BamPointer> at the BAM of the drive in <DriveNumber>, the page <BamPages> gives it.
;; In: DriveNumber = the drive, 0 or 1
;; Out: BamPointer = the BAM's start, X = DriveNumber, A = 0
;; Keeps: Y
;; Also: SETBMP (D4040)
SetPointer = $D780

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
;; Also: AVAIL (D4040)
LoadTrack = $D78C

.endscope

.scope Bam continued
.scope LoadTrack

;; Each bit byte, to <Temporary>+2 down to <Temporary>.
;; Also: AV1 (D4040)
CopyBits = $D797

;; One shift, through the carry.
;; Also: AV2 (D4040)
ShiftOnce = $D7A8

;; Y shifts.
;; Also: AV3 (D4040)
Shift = $D7AA

;; Done.
;; Also: AV4 (D4040)
Done = $D7B3

.endscope
.endscope

.scope Bam continued

;; Checks a track's BAM entry, as <LoadTrack> loaded it: the bits set in <Temporary> to <Temporary>+2 must number its
;; free count, <Temporary>+3. Bits past the track's last sector count too.
;; In: Temporary..Temporary+2 = the bits, Temporary+3 = the free count
;; Out: X = the count of bits set, Y = $FF, carry = set
;; Errors: 71 DIR ERROR (<ERROR_DIRECTORY>, through <Errors::Abort>) = the counts differ
;; Also: AVCK (D4040)
CheckTrackCount = $D7B4

.endscope

.scope Bam continued
.scope CheckTrackCount

;; A bit set: counted.
;; Also: AVCK3 (D4040)
CountBit = $D7BA

;; Each bit of the byte, until none is left.
;; Also: AVCK4 (D4040)
NextBit = $D7BB

;; The next byte, <Temporary>+2 down to <Temporary>. (The last pass loads the byte before <Temporary> too, and does
;; not count it.)
;; Also: AVCK5 (D4040)
NextByte = $D7C0

;; The counts agree.
;; Also: AVCK6 (D4040)
Done = $D7D1

.endscope
.endscope


;; Gives the number of sectors on a track, by its speed zone: tracks 1 to 17 have the most, 31 to 35 the fewest. The
;; counts are the controller's, in <SectorsPerTrack>, whose four entries go from the innermost zone (tracks 31 to 35)
;; out.
;; In: A = the track, 1 to 35 (a track past 35 is not checked, and gives a wrong count)
;; Out: A = the track's sector count, X = its zone's entry in <SectorsPerTrack>, 0 to 3
;; Keeps: Y
;; Also: MAXSEC (D4040)
SectorsOnTrack = $D7D2

.scope SectorsOnTrack

;; Each zone's end, from the outermost zone in: the track is in the first zone whose end it is below.
;; Also: MAX1 (D4040)
Zone = $D7D4

.endscope


;; The first track past each speed zone, innermost zone first, for <SectorsOnTrack>: 36 for tracks 31 to 35, 31 for 25
;; to 30, 25 for 18 to 24 and 18 for 1 to 17.
;; Also: TRKNUM (D4040)
ZoneLimits = $D7DE

;; The error channel: the error messages, the message the error channel reads, and the job errors' reporting and
;; recovery. Its constants are the message table's.
.scope Errors

;; The error messages, as "nn, text,tt,ss" is built from them: each entry has its BCD number or numbers, then its text,
;; whose first and last bytes have bit 7 set, with tokens (the `WORD_` constants) for words that messages share. The
;; entries for the words themselves come last, from <Words>. <CopyMessage> searches the table from its start for a
;; number.
;;
;; A message may have several numbers (20 to 24 and 27 are all READ ERROR); the numbers before a text are those of its
;; entry. The search compares the number with every byte, text included, so the table relies on no text byte before a
;; message's entry having that message's number: the letters P, Q and R are the numbers 50 to 52, and no text before
;; their entries has them. Message 73 is the version the DOS reports at start-up, CBM DOS V2.
;; Also: ERRTAB (D4040)
Messages = $D7E2

;; The words that tokens stand for, at the end of <Messages>: <CopyMessage> searches from here for a token, at the
;; offset `WORDS_OFFSET`.
Words = $D8A6

;; Finds an error's entry in <Messages> and copies its text to the message being built, with each token expanded to a
;; space and its word: it calls itself, from <Words>, for each. It copies nothing when no entry has the number.
;;
;; The search compares the number with each byte from X on, not only with the entries' numbers (see <Messages>).
;; In: A = a BCD error number, or a word token, X = the offset in <Messages> to search from: 0 for a message,
;;   `WORDS_OFFSET` for a token, Y = the offset into the message, at (<CommandPointer>+2)
;; Out: Y = advanced past the text, X = the offset of the text's last byte, or `MESSAGES_LENGTH` if not found
;; Uses: A, Temporary+3 (the offset, while a token's word is copied)
;; Also: MOVERR (D4040)
CopyMessage = $D8DB

;; The end of <Messages>, at the offset `MESSAGES_LENGTH`, where <CopyMessage>'s search stops. It shares its address
;; with <CopyMessage>.
MessagesEnd = $D8DB

.endscope

.scope Errors continued
.scope CopyMessage

;; Found: past the entry's other numbers, to its text's first byte, which has bit 7 set.
;; Also: MER5 (D4040)
Found = $D8E6

;; Each byte of the text but the last, bit 7 off: a token is expanded, a character put as it is.
;; Also: MER6 (D4040)
PutByte = $D8EE

;; The next byte; the last, with bit 7 set, is kept on the stack while it is put, as the sign to stop.
;; Also: MER65 (D4040)
NextByte = $D8F5

;; A token that is not the last byte: kept on the stack with bit 7 clear, as the sign to go on after its word.
;; Also: MER70 (D4040)
Token = $D907

;; A space, then the token's word, copied by a call to this routine from <Words>, with X kept in <Temporary>+3.
;; Then the byte kept on the stack says whether the text goes on.
;; Also: MER7 (D4040)
ExpandToken = $D908

.endscope
.endscope

.scope Errors continued

;; Sets the message for a job that failed, then ends the command like <Abort>, so it never returns.
;;
;; The job's track and sector, from its header in <JobHeaders>, go in the message. Its error code, the low nybble of A,
;; becomes the DOS's number: codes 2 to 11 are 20 to 29, and code 0 (the controller's $10, a decoding error) is 24.
;; While the VALIDATE command runs, it instead sets <CommandNumber> to $FF, sets the message, initializes the drive
;; again (<Bam::InitializeDrive>) and goes straight to <Recover>.
;; In: A = the job's error code, X = the job's number
;; Errors: 20 to 29, by the code
;; Also: ERROR (D4040)
JobError = $D91C

.endscope

.scope Errors continued
.scope JobError

;; The code plus $20, less 2: 20 to 29 in BCD.
;; Also: ERR1 (D4040)
Convert = $D935

;; Not validating: the number back, and on into <Abort>.
;; Also: ERR2 (D4040)
NotValidating = $D952

.endscope
.endscope

.scope Errors continued

;; Sets the message for an error, with the current track and sector, and ends the command with <Recover>: it never
;; returns.
;; In: A = the error's number, in BCD
;; Errors: the number in A
;; Also: CMDER2 (D4040)
Abort = $D953

;; Ends a failed command and goes idle: it never returns. It clears the command buffer and the command's held
;; error (<PendingError>), lights the error LED, frees the internal channels, and resets the command buffer's pointer
;; and the stack. Then, unless the command came on the command channel, it lets go of the bus handshake the drive
;; was holding as a talker or a listener, and frees that channel unless its file is relative or direct.
;;
;; The channel freed is the one <Files::FindReadChannel> or <Files::FindWriteChannel> finds; when it finds none,
;; <Channel> is left as it was, and the channel in it is freed instead.
;; Also: CMDER3 (D4040)
Recover = $D956

.endscope

.scope Errors continued
.scope Recover

;; Talking: the read channel, and DAV let go, so the computer does not take another byte.
;; Also: TLKERR (D4040)
WhileTalking = $D983

;; Listening: the write channel, NRFD let go and the ATN acknowledge cleared, so the bus is not left waiting on the
;; drive and the hardware answers the next ATN.
;; Also: LSNERR (D4040)
WhileListening = $D990

;; Frees the channel in <Channel> unless its file is a relative or direct one, whose type <Files::ChannelType>
;; gives as <TYPE_RELATIVE> or above.
;; Also: TLERR (D4040)
FreeChannel = $D99D

;; On to the idle loop, which never returns.
;; Also: ERR10 (D4040)
ToIdle = $D9A5

.endscope
.endscope

.scope Errors continued

;; Makes a number below 100 BCD by counting up in decimal mode, then puts its digits like <PutBcd>.
;; In: A = a number from 0 to 99, Y = the offset into the message being built, at (<CommandPointer>+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2, decimal = clear
;; Also: HEXDEC (D4040)
PutDecimal = $D9A8

.endscope

.scope Errors continued
.scope PutDecimal

;; One count up, for each unit of the number.
;; Also: HEX0 (D4040)
Count = $D9AC

;; The count is done: binary mode again.
;; Also: HEX5 (D4040)
Converted = $D9B7

.endscope
.endscope

.scope Errors continued

;; Puts a BCD number's two digits, as characters, at the message's end.
;; In: A = the BCD number, Y = the offset into the message being built, at (<CommandPointer>+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2
;; Also: BCDDEC (D4040)
PutBcd = $D9B8

;; Puts a digit's character at the message's end.
;; In: A = the digit, in the low nybble, Y = the offset into the message being built, at (<CommandPointer>+2)
;; Out: A = the character, Y = advanced by 1
;; Keeps: X
;; Also: BCD2 (D4040)
PutDigit = $D9C1

;; Turns the error LED off (<TurnOffErrorLed>) and sets the message 00, OK,00,00, as <SetMessage> does.
;; Also: OKERR (D4040)
SetOk = $D9C9

;; Sets the message for an error with no block: its track and sector are 0.
;; In: A = the error's number, in BCD
;; Also: ERRTS0 (D4040)
SetMessageWithoutBlock = $D9CE

;; Builds the error message "nn,TEXT,tt,ss" in <ErrorBuffer>, with the current track and sector, and makes the error
;; channel ready to talk it.
;;
;; The message's first byte goes to the channel's byte, its last byte's offset to the channel's last, and the channel's
;; status is set to <CHANNEL_TALK>. The channel's read position, (<CommandPointer>+2), the error buffer's pointer, is
;; left at the message's second byte. A number with no entry in <Messages> gets no text: "nn,,tt,ss".
;; In: A = the error's number, in BCD
;; Out:
;;   ChannelByte+MESSAGE_CHANNEL = the message's first byte
;;   ChannelLastByte+MESSAGE_CHANNEL = the offset of the message's end
;;   ChannelStatus+MESSAGE_CHANNEL = <CHANNEL_TALK>
;; Uses: A, X, Y, Temporary+3, CommandPointer+2, CommandPointer+3, ErrorBuffer
;; Also: ERRMSG (D4040)
SetMessage = $D9D4

.endscope

.scope Errors continued
.scope SetMessage

;; The track, then the sector, each after a comma.
;; Also: ERMSG2 (D4040)
TrackAndSector = $D9F1

.endscope
.endscope

.scope Bam continued

;; Marks the block <Track> and <Sector> free in <DriveNumber>'s BAM: sets its bit and adds 1 to the track's count of
;; free blocks. A block already free is left as it is, so a chain freed twice is counted once.
;;
;; The BAM is the block allocation map, track 18 sector 0, which the DOS keeps in RAM for each drive (<BamPages>) and
;; writes back to the disk later (<Bam::WriteForChannel>). For each track it holds four bytes from the track times 4:
;; the count of free sectors, then three bytes of bits, one a sector, set when the sector is free.
;; In: DriveNumber = the drive, Track = the block's track, Sector = its sector
;; Out: carry = set when the block was already free, clear when it was marked free; BamPointer = the drive's BAM,
;;   X = the sector's bit in <BitMasks>, Y = the offset of the track's count, or of the bit's byte when the block was
;;   already free
;; Also: FRETS (D4040)
MarkFree = $DA13

.endscope

.scope Bam continued
.scope MarkFree

;; Returns: carry set when the block was already free, clear after the count's ADC.
;; Also: FRERTS (D4040)
Done = $DA2B

.endscope
.endscope


;; Lights the activity LED of the drive in <DriveNumber> and turns the other drive's off, in RIOT 2's port B
;; (<Riot2PortB>), whose bits 3 and 4 drive the two LEDs on the 4040's front panel. The error LED, bit 5, is left as it
;; is.
;; In: DriveNumber = the drive, 0 or 1
;; Out: Riot2PortB = the drive's LED on and the other's off
;; Keeps: X, Y
;; Also: SETLDS (D4040)
TurnOnActivityLed = $DA2C

.scope TurnOnActivityLed

;; Drive 0: lights its LED.
;; Also: LEDS0 (D4040)
Drive0 = $DA3B

;; Writes the LED bits to <Riot2PortB>.
;; Also: LEDS1 (D4040)
Store = $DA3E

.endscope

.scope Errors continued

;; Turns the error LED off: clears its bit in RIOT 2's port B (<Riot2PortB>). On the 4040 the LED does not flash: an
;; error lights it (<Errors::Recover>), and it stays lit until the next command starts (<Errors::SetOk>), the
;; error channel's message has been read, or UI or U9 reinitializes the DOS.
;; Out: Riot2PortB = the error LED's bit clear
;; Keeps: X, Y
;; Also: ERROFF (D4040)
TurnOffErrorLed = $DA42

.endscope

.scope Directory continued

;; Lists the directory as a BASIC program for LOAD "$", through a read channel with one buffer.
;;
;; The program's first two bytes are its load address, <LISTING_LOAD_ADDRESS>. Then each line is a link word
;; (<LINK_PLACEHOLDER>), its line number, the line's 27 bytes of text from <ListingLine> and a 0: 32 bytes with the line
;; number's two, so a buffer holds eight lines. The first line is the disk's header, with the drive as its number, which
;; <Files::LoadDirectory> has built with <HeaderLine>; the others come from <NextLine>, until the `BLOCKS FREE` line,
;; then the zero bytes that end the program. The header's text is two bytes shorter than the others', which makes room
;; for the load address, so the first buffer holds eight lines as well.
;; In: BlockTotal = the header line's number, ListingLine = its text, with the first matching entry already found
;; Out: A = <DataByte>, the channel's first buffer full, or holding all of the listing, with its pointer at 0, the
;;   listing active and the channel ready to talk
;; Errors: 70, NO CHANNEL, when no channel or buffer is free, and the errors of reading the directory
;; Entry:
;;   FillBuffer = fills the active buffer with the next lines, from the next entry (<NextListingByte> enters here for
;;     each buffer after the first)
;; Also: STDIR (D4040)
StartListing = $DA4B

.endscope

.scope Directory continued
.scope StartListing

;; Puts the lines of the next entries into the active buffer, until it is full or the entries end.
;;
;; <Files::PutByte> sets zero when it fills the buffer, so a line's last byte, the 0, ends the loop at the end of
;; the eighth line.
;; Also: DIR1 (D4040)
FillBuffer = $DA96

;; Makes the filled buffer ready to read: its pointer goes back to 0, the listing is marked active and the channel
;; is ready to talk, and A is <DataByte>. The buffer is full, or has the end of the listing in it.
;; Also: DIR10 (D4040)
BufferFull = $DAB9

;; Puts in the last line, `BLOCKS FREE` with the drive's free blocks as its number, then the program's end, three
;; zeros: the line's own, and the zero link that no next line follows. The channel's last byte is the one before the
;; buffer's pointer, so reading stops there, with EOI. Ends in <BufferFull>.
;; Also: DIR3 (D4040)
LastLine = $DACF

.endscope
.endscope

.scope Directory continued

;; Puts the 27 bytes of the listing line's text, from <ListingLine>, into the active buffer.
;; Out: Y = `LISTING_TEXT_LENGTH`
;; Errors: 61, FILE NOT OPEN, when there is no active buffer
;; Also: MOVBUF (D4040)
PutLineText = $DB03

.endscope

.scope Directory continued
.scope PutLineText

;; Puts each byte.
;; Also: MOVB1 (D4040)
Loop = $DB05

.endscope
.endscope

.scope Directory continued

;; Gives the listing's next byte, from the active buffer, and when that was the buffer's last, makes the buffer ready
;; for the lines after it.
;;
;; At the end of the last buffer the channel's status becomes <CHANNEL_TALK_LAST>, so the byte goes out with EOI; before
;; it, <StartListing::FillBuffer> refills the buffer, whose pointer has wrapped to 0.
;; Out: A = the byte (but see Refill for revision 1)
;; Errors: 61, FILE NOT OPEN, with no active buffer, and the errors of reading the directory for the next lines
;; Also: GETDIR (D4040)
NextListingByte = $DB11

.endscope

.scope Directory continued
.scope NextListingByte

;; The byte was the buffer's last: if the listing ends in this buffer, its status says the byte is the last, and
;; otherwise the next lines are put in.
;; Also: GETD3 (D4040)
BufferEnd = $DB17

;; Puts the next lines in the buffer, and gives the byte.
;;
;; Revision 1 jumps to the refill, whose end returns the byte as <DataByte>. But the refill reads the
;; directory, and when it goes on to the next directory block, <Files::FollowLink> reads through
;; <Files::ReadByte>, which stores the last byte of the block just left (the high byte of its eighth entry's block
;; count) in <DataByte>. The listing's byte, the 0 that ends the buffer's last line, is then replaced by that
;; byte: harmless while it is 0, but a file of 256 blocks or more in that place corrupts the line BASIC loads.
;; Revision 2 pushes A across the refill: the 0 the test above left, which is the byte, since a full buffer always
;; ends with a line's 0.
;; Also: GD1 (D4040)
Refill = $DB28

.endscope
.endscope

.scope Bam continued

;; Adds up the free blocks of <DriveNumber>'s disk, from the free count of each track in its BAM (<BamPages>), and puts
;; the sum in <BlockTotal>. The directory track, 18, is left out, as the directory's own: the listing's `BLOCKS FREE`
;; counts only the blocks a file can have.
;; In: DriveNumber = the drive
;; Out: BlockTotal = the free blocks, low byte then high; A = the low byte, X = the high, Temporary = the BAM's address
;; Also: NUMFRE (D4040)
CopyFreeBlocks = $DB2E

.endscope

.scope Bam continued
.scope CopyFreeBlocks

;; Adds the track's count, carrying into X.
;; Also: NUMF1 (D4040)
Add = $DB3C

;; On to the next track's count, past the directory track, to the last track.
;; Also: NUMF2 (D4040)
NextTrack = $DB42

.endscope
.endscope

.scope Commands continued

;; Runs the string in <CommandBuffer>, which the PET sent to the command channel, or which came with an OPEN as a file
;; name. It first sets the error channel to 00, OK. A string that came with an OPEN on a data channel (bit 7 of
;; <SecondaryCommand> set, and a secondary address other than 15) is a file name, and goes to <Files::Open>. Any other
;; is a command: its first letter is looked up in <CommandLetters>, R, S and N have their names parsed first
;; (<ParseNames>), and the handler is reached through <CommandRoutinesLow> and <CommandRoutinesHigh>. Each handler ends
;; the command itself, usually with <Finish>.
;; In: CommandPointer = the string's length (its low byte, the command buffer's count)
;; Errors: 31 = SYNTAX ERROR, the letter is not a command's, through <Fail>; and each command's own
;; Also: PARSXQ (D4040)
Execute = $DB55

.endscope

.scope Commands continued
.scope Execute

;; A command: the tables are cleared and the length set (<Prepare>), and the first letter goes to <Character>.
;; Also: PS05 (D4040)
CommandChannel = $DB65

;; Looks for the letter in <CommandLetters>, from the last; none matches, and the command is a 31 SYNTAX ERROR.
;; Also: PS10 (D4040)
Search = $DB6F

;; Found: <CommandNumber> = the command's index. From <FIRST_PARSED> on (R, S, N) the names are parsed first.
;; Also: PS20 (D4040)
Found = $DB7F

;; Jumps to the handler's address from <CommandRoutinesLow> and <CommandRoutinesHigh>, through <Temporary>.
;; Also: PS30 (D4040)
Dispatch = $DB89

.endscope
.endscope

.scope Commands continued

;; Ends a command successfully. If <PendingError> holds an error that a command left pending, <Fail> ends it with that
;; error instead; otherwise the message is 00, OK, with track 0 and sector 0. The error LED goes off, <LastDrive> =
;; <DriveNumber>, so that the next name without a drive goes to this drive, <CommandBuffer> is cleared and both internal
;; channels are freed.
;; Entry:
;;   Report = the scratch command ends here, with its message number in A (1, `FILES SCRATCHED`), the count in <Track>
;;     and Y as the sector
;; Errors: the error in <PendingError>, when there is one, through <Fail>
;; Also: ENDCMD (D4040)
Finish = $DB99

.endscope

.scope Commands continued
.scope Finish

;; The scratch command ends here: message A with <Track> as the count and Y as the sector. The command buffer's
;; count is cleared too.
;; Also: SCREND (D4040)
Report = $DBA3

.endscope
.endscope

.scope Commands continued

;; Zeroes the <CommandBuffer>'s bytes, all <COMMAND_LENGTH_MAX> of them.
;; Out: CommandBuffer = 0 throughout, A = 0, Y = $FF
;; Keeps: X
;; Also: CLRCB (D4040)
ClearBuffer = $DBB8

.endscope

.scope Commands continued
.scope ClearBuffer

;; Each byte, from the last.
;; Also: CLRB2 (D4040)
Loop = $DBBC

.endscope
.endscope

.scope Commands continued

;; Ends a command with error A: track and sector 0 in the message, then the error channel's handling in
;; <Errors::Abort>, which lights the error LED, frees the internal channels and goes back to the idle loop. It never
;; returns.
;; In: A = the error number, in BCD
;; Also: CMDERR (D4040)
Fail = $DBC3

;; Finds the drive of a string that names at most a drive (I, V, and OPEN of "$" read as a file). <FileNameStart> is the
;; place before the ':', where a drive's digit is, or 0 when there is no ':'; then <FindDrive> sets <DriveNumber>.
;; Out: DriveNumber = the drive, Structure = $FF when none was given, else 0
;; Also: SIMPRS (D4040)
ParseDriveOnly = $DBCC

.endscope

.scope Commands continued
.scope ParseDriveOnly

;; Jumps to <FindDrive>.
;; Also: SP10 (D4040)
ToFindDrive = $DBDD

.endscope
.endscope

.scope Commands continued

;; Scans the string from its start for ':' (<ScanFor>).
;; Out: Y = the place just past it, or 0 with zero set when there is none; X = the commas before it
;; Also: PRSCLN (D4040)
FindColon = $DBE0

;; Works out the names of a string with ':' and perhaps '=': each name's start in <FileNameStart>, the counts in
;; <FirstStreamEnd> and <SecondStreamEnd>, <SecondStreamStart>, and <Structure>, the string's shape. A command's names
;; are two lists ("streams"): those before the '=' and those after it, as in C0:NEW=0:OLD1,0:OLD2.
;;
;; <Structure>'s bit 7 means a pattern ('*' or '?') in the first names, bit 6 more than one first name, bit 5 first
;; names given; bits 3, 2 and 1 are the same for the second names, and bit 0 means no second names. A bit that the
;; command's byte of <CommandPatterns> forbids is a syntax error.
;; Entry:
;;   AfterColon = with Y past the ':' and X its commas, as <FindColon> leaves them (C comes here)
;;   Equals = with <FileNameStart> set (<Files::LoadDirectory> comes here)
;; Out: X = the command's number, A = 0
;; Errors:
;;   30 = SYNTAX ERROR, the shape is forbidden for the command; <PendingError> holds the clashing bits until
;;     <Errors::Recover> clears it
;;   34 = SYNTAX ERROR, no ':' or a ',' before it
;; Also: TAGCMD (D4040)
ParseNames = $DBE9

.endscope

.scope Commands continued
.scope ParseNames

;; No ':', or a ',' before it: 34 SYNTAX ERROR, no file given.
;; Also: TC25 (D4040)
NoName = $DBEE

;; With Y past the ':' and X its commas, as <FindColon> leaves them (C comes here): <FileNameStart> = the place
;; before the ':', where the drive is.
;; Also: TC30 (D4040)
AfterColon = $DBF3

;; With <FileNameStart> set (<Files::LoadDirectory> comes here): scans on for '='. Bit 6 if there is more than one
;; first name.
;; Also: TC35 (D4040)
Equals = $DBFB

;; Sets <Structure>'s bit 5 and bit 0, with bit 6. <FirstStreamEnd> and <SecondStreamEnd> are the names' count, so
;; no second names yet. Bit 7 is set if any had a pattern, and <PatternFlag> is cleared for the second names.
;; Also: TC40 (D4040)
FirstNames = $DC05

;; Y = 0 means no '='. Otherwise the second names' start goes into <FileNameStart>, <SecondStreamStart> =
;; <FirstStreamEnd>, and the rest of the string is scanned (for <SHIFTED_RETURN>, which is not there);
;; <SecondStreamEnd> = the names in all. Bit 3 if they had a pattern.
;; Also: TC50 (D4040)
SecondNames = $DC23

;; Bit 2 if there is more than one second name.
;; Also: TC60 (D4040)
CountSecond = $DC40

;; Bit 1 set and bit 0 cleared (one EOR does both), with bits 3 and 2.
;; Also: TC70 (D4040)
SecondGiven = $DC47

;; <Structure> against the command's byte of <CommandPatterns>: a bit in both is a syntax error. Otherwise returns.
;; Also: TC75 (D4040)
Check = $DC4F

;; <PendingError> = the clashing bits; 30 SYNTAX ERROR.
;; Also: TC80 (D4040)
BadSyntax = $DC5B

.endscope
.endscope

.scope Commands continued

;; Scans <CommandBuffer> from Y to <CommandLength> for the character A. On the way it puts the start of each name after
;; a ',' into <FileNameStart>+1,X, and marks the names with '*' or '?' by setting bit 7 of their <FileNameTrack> entry
;; (<PatternFlag> counts the pattern characters, and becomes $80 once one is marked). Each ',' passed adds 1 to X; when
;; X reaches <FILE_NAME_COUNT>-1 the scan stops as if the character were not there. Then <FileNameStart>+1,X =
;; <CommandLength>, the end of the last name.
;; In: A = the character to find, X = the index of the name being scanned, Y = where to start
;; Out: Y = the place just past the character, or 0 with zero set when it was not found; X = X in + the commas passed;
;;   A = Y
;; Also: PARSE (D4040)
ScanFor = $DC63

.endscope

.scope Commands continued
.scope ScanFor

;; The next character; the string's end is the not-found case.
;; Also: PR10 (D4040)
Next = $DC66

;; '*' or '?': <PatternFlag> counts it.
;; Also: PR20 (D4040)
Pattern = $DC7B

;; A ',' ends a name: the next one's start goes into <FileNameStart>+1,X, and the name just ended is marked if it
;; had a pattern.
;; Also: PR25 (D4040)
Comma = $DC7E

;; X on; at <FILE_NAME_COUNT>-1 names it stops as not found.
;; Also: PR28 (D4040)
NextName = $DC95

;; Not found: Y = 0.
;; Also: PR30 (D4040)
NotFound = $DC9A

;; The last name's end, <CommandLength>, goes into <FileNameStart>+1,X, with its pattern mark.
;; Also: PR35 (D4040)
Found = $DC9C

;; A = Y, with zero set if it is 0.
;; Also: PR40 (D4040)
Return = $DCAE

.endscope
.endscope

.scope Commands continued

;; Sets <CommandLength> from the command buffer's count (the low byte of <CommandPointer>), without a RETURN at the end
;; (or one before the last character). More than <COMMAND_LENGTH_MAX> characters is a 32 SYNTAX ERROR, line too long,
;; with <CommandNumber> = $FF; only revision 2 can get one, since revision 1 stores no more than 41 bytes of a command
;; (<Files::AcceptByte>). Then falls into <Prepare::ClearTables>.
;; Entry:
;;   ClearTables = clears the buffer's count, the record size, file type and match type, the name counters,
;;     <PatternFlag> and <PendingError>, and the file name tables; <Files::LoadDirectory> enters here to search by name
;;     alone
;; Out: A = 0, X = 0, Y = 0, CommandPointer = the start of <CommandBuffer> (its low byte cleared)
;; Errors: 32 = SYNTAX ERROR, the command is too long, through <Fail> (in revision 2 only)
;; Also: CMDSET (D4040)
Prepare = $DCB0

.endscope

.scope Commands continued
.scope Prepare

;; No RETURN: the whole count.
;; Also: CS07 (D4040)
Whole = $DCC7

;; <CommandLength> = Y, and the length is checked.
;; Also: CS08 (D4040)
SetSize = $DCC8

;; Clears the buffer's count, <RecordSize>, <FileType>, <MatchType>, <NameIndex>, <SecondStreamStart>,
;; <FirstStreamEnd>, <SecondStreamEnd>, <PatternFlag> and <PendingError>, and the <FILE_NAME_COUNT> entries of each
;; file name table (<FileNameStart>, <FileNameEntry>, <FileNameDrive>, <FileNameTrack> and <FileNameSector>).
;; <Files::LoadDirectory> enters here to search by name alone.
;; Also: CMDRST (D4040)
ClearTables = $DCD9

;; Each table's entry X-1, from the last.
;; Also: CS10 (D4040)
ClearEntry = $DCF9

.endscope
.endscope

.scope Commands continued

;; Takes only the first name, for N and OPEN, whose ',' parts are not names: <FirstStreamEnd> = <SecondStreamEnd>, and
;; <SecondStreamEnd> and <SecondStreamStart> = 1. Falls into <SetDrives>, for that one name.
;; Out: FileNameDrive, FileNameStart = for the first name
;; Also: ONEDRV (D4040)
SetFirstDrive = $DD0A

;; Sets each name's drive, for names 0 to <SecondStreamEnd>-1: <DriveOfName>'s drive goes into <FileNameDrive>, bit
;; 7 set if it was not given, and <FileNameStart> is moved past its ':'. A name without a drive takes the drive of the
;; name before it, and the first <LastDrive>, the drive of the last command: so in C1:NEW=OLD1,0:OLD2,OLD3, OLD1 takes
;; drive 1 and OLD3 drive 0, each marked as defaulted.
;; Out: FileNameDrive, FileNameStart = for every name; NameIndex = the last name's index; Y = its drive
;; Also: ALLDRS (D4040)
SetDrives = $DD18

.endscope

.scope Commands continued
.scope SetDrives

;; Each name, <NameIndex> keeping the index, and Y the drive it defaults to.
;; Also: AD10 (D4040)
Next = $DD1D

.endscope
.endscope

.scope Commands continued

;; Finds the drive in a name. A "0:" or "1:" there gives its drive; a ':' alone, or another character before the ':',
;; gives the default drive; a name with no ':' gives the default drive with bit 7 set, as defaulted.
;; In: A = the place of a name in <CommandBuffer>, Y = the default drive (bit 0; bit 7 is ignored)
;; Out: Y = the drive, with bit 7 set when it was not given; A = X = the place past the ':' when there is one, else the
;;   place as it came in
;; Also: SETDRV (D4040)
DriveOfName = $DD34

.endscope

.scope Commands continued
.scope DriveOfName

;; The default drive, not marked as defaulted.
;; Also: SD20 (D4040)
Default = $DD42

;; Bit 0 is the drive ('0' or '1', or the default).
;; Also: SD22 (D4040)
Number = $DD43

;; Y = the drive, A = the place.
;; Also: SD24 (D4040)
Return = $DD45

;; A ':' after the first character: the character before it, '0' or '1', is the drive.
;; Also: SD40 (D4040)
Colon = $DD48

;; No ':' after the name: the default drive with bit 7 set, defaulted. The listing writes it as an equate (`=*`),
;; but it is a label.
;; Also: SD50 (D4040)
NoColon = $DD57

.endscope
.endscope

.scope Commands continued

;; Sets <DriveNumber> for a command with at most a drive, from the character at <FileNameStart> or else the string's
;; last character, '0' or '1'. With neither, the drive is <LastDrive>, the last command's, and <Structure> = $FF. Then
;; lights the drive's LED (<TurnOnActivityLed>), which returns to the caller.
;; In: FileNameStart = where the drive's digit may be
;; Out: DriveNumber = the drive, Structure = $FF when none was given, else 0
;; Also: SETANY (D4040)
FindDrive = $DD5E

.endscope

.scope Commands continued
.scope FindDrive

;; Tests the character at Y; the next try is the last character.
;; Also: SA05 (D4040)
Try = $DD66

;; No drive given: <Structure> = $FF, and the last command's drive.
;; Also: SA10 (D4040)
Default = $DD79

;; <DriveNumber> = bit 0, and the LED.
;; Also: SA20 (D4040)
Found = $DD7F

.endscope
.endscope

.scope Directory continued

;; Changes <DriveNumber> to the other drive, 0 or 1: a search of both drives goes on to the other one.
;; In: DriveNumber = the drive
;; Out: DriveNumber = the other drive, A = it, with zero set for drive 0
;; Keeps: X, Y
;; Also: TOGDRV (D4040)
ToggleDrive = $DD86

.endscope

.scope Commands continued

;; Takes the file type off the names. With second names, the last is taken off (<SecondStreamEnd> down one) as a file
;; type: its first letter is looked up in <TypeFirstLetters> and <MatchType> = the type's number times 2, the way the
;; type sits in a found name's <FileNameDrive> (bits 1 to 4). Without second names, or for a letter not there (D is not
;; looked for), <MatchType> = 0, any type: S0:*=P scratches only the programs.
;; Out: MatchType = the type times 2, or 0
;; Also: FS1SET (D4040)
TakeType = $DD8F

.endscope

.scope Commands continued
.scope TakeType

;; Each type letter but the first (D), from the last.
;; Also: FS10 (D4040)
Search = $DDA7

;; <MatchType> = Y times 2.
;; Also: FS15 (D4040)
Store = $DDAF

.endscope
.endscope

.scope Commands continued

;; Tells whether a character is '0' or '1', a drive's digit.
;; In: A = a character
;; Out: A = 0 or 1 for '0' or '1' with negative clear; any other character comes back with bit 7 set and negative set
;; Keeps: X, Y
;; Also: TST0V1 (D4040)
DriveDigit = $DDB5

.endscope

.scope Commands continued
.scope DriveDigit

;; Keeps bits 7 and 0.
;; Also: T0V1 (D4040)
Mask = $DDBF

.endscope
.endscope

.scope Commands continued

;; Checks that the disk in <DriveNumber> is the one whose BAM the DOS holds, and reads the BAM again if the disk was
;; changed: the initialization (I) a command would otherwise need, done for every directory search.
;;
;; A seek to track 18 (<Bam::ReadDiskId>) makes the controller read the first header it finds there, whose disk ID it
;; leaves in the job's header in <JobHeaders>. The same ID as the one in <DiskId> means the same disk, and the job's
;; header is set back to the drive's own; a different one means a new disk, and the BAM is read
;; (<Bam::InitializeDrive>).
;; A drive with no disk (job code 3, no sync: 21, READ ERROR) is passed over while the search may take both drives
;; (<DriveSearches> nonzero): <DriveSearches> = 0, and the other drive is checked instead, so only it is searched.
;; <JobErrorReturn> is set so that the seek's error comes back here instead of aborting the command.
;; In: DriveNumber = the drive, DriveSearches = nonzero when the other drive may be searched instead
;; Out: DriveNumber = the drive with the disk, DriveSearches = 0 when the first had none
;; Errors: the seek's error (21, READ ERROR, when neither drive allowed has a disk), through <Errors::JobError>; and
;;   those of reading the BAM
;; Also: AUTOIT (D4040)
AutoInitialize = $DDC2

.endscope

.scope Commands continued
.scope AutoInitialize

;; Any other code: 0 or 1 is a header found.
;; Also: CATID5 (D4040)
CheckCode = $DDCE

;; Any other error ends the command.
;; Also: CATID2 (D4040)
ToJobError = $DDD2

;; No disk: an error unless the other drive may be searched instead; then the other drive is checked, and the search
;; keeps to it. Revision 1 flips the drive itself; revision 2 calls <Directory::ToggleDrive>, which does the same
;; for a drive of 0 or 1 in three fewer bytes.
;; Also: CATID3 (D4040)
NoDisk = $DDD5

;; A header found: its ID (the job's header, X being the job's buffer) against the drive's <DiskId>. The same ID
;; puts the drive's own header back in the job (<Jobs::SetHeader::ForBuffer>) and returns.
;; Also: CATID4 (D4040)
CheckId = $DDE5

;; Another disk: its BAM is read, by <Bam::InitializeDrive>, which returns to the caller.
;; Also: CATID1 (D4040)
ToInitializeDrive = $DE04

.endscope
.endscope

.scope Directory continued

;; Chooses the drives to search for the stream's names: <DriveNumber>, the drive to search first, and <DriveSearches>,
;; how many more passes the search makes, each on the other drive. Each name adds a bit to a mask, which picks an entry
;; of <SearchOrder>: bit 0 for a name on drive 0 and bit 1 on drive 1, or bits 2 and 3 for a drive only defaulted.
;; Names that give their drives search only those (both, for names on both); a defaulted drive searches it first and
;; then the other.
;;
;; Unless <Bam::AutoInitializeOff> is set (no routine of the DOS sets it), each drive to search is checked for a
;; changed disk (<Commands::AutoInitialize>), and a drive with no disk is left out of a search of both. Ends by
;; lighting the drive's LED.
;; Out: DriveNumber = the drive to search first, DriveSearches = 0, 1 or 2, DriveSearchFlag = 0
;; Errors: those of <Commands::AutoInitialize>: 21, READ ERROR, when no drive searched has a disk
;; Also: OPTSCH (D4040)
ChooseDrives = $DE07

.endscope

.scope Directory continued
.scope ChooseDrives

;; Each name, from the last: adds the last name's drive bit to the mask on the stack, then works out this name's in
;; <Temporary>: 1, shifted twice for a defaulted drive.
;; Also: OS10 (D4040)
NextName = $DE12

;; Drive 1's bit is the one for drive 0 shifted once.
;; Also: OS15 (D4040)
DriveBit = $DE25

;; The mask picks <SearchOrder>'s entry; <DriveSearches> is its bits 0 and 1, and its bit 6 or 7 the drive.
;; Also: OS30 (D4040)
Choose = $DE2C

;; <DriveNumber> = bit 0 of A. Unless automatic initialization is off, the drive's disk is checked, and with
;; another pass to make, the other drive's too, <DriveNumber> put back after it.
;; Also: OS35 (D4040)
SetDrive = $DE3D

;; On to <TurnOnActivityLed>, which returns to the caller.
;; Also: OX0000 (D4040)
Done = $DE5A

;; Bit 6 clear: the entry's bit 7, now in carry, is the drive to start on.
;; Also: OS40 (D4040)
FixedDrive = $DE5D

.endscope
.endscope

.scope Directory continued

;; For each mask of drives the names ask for, 1 to 15 (bits 0 and 1 name drives 0 and 1, bits 2 and 3 the same drives
;; by default): bits 0 and 1 are the passes after the first, each on the other drive; bit 6 set means start on the first
;; name's drive, else bit 7 is the drive. Two passes after the first, for defaulted names on both drives, make a first
;; pass that matches each name only on its own drive (<MatchEntry>).
;; Also: SCHTBL (D4040)
SearchOrder = $DE61

;; Looks up every name of the stream on the drives <ChooseDrives> picks, filling the tables (<FileNameTrack>,
;; <FileNameSector>, <FileNameDrive>, <FileNameEntry>) for each found, until all are or the passes end.
;;
;; A name with a pattern is never found (<NextUnfound>), so it would match the same entry again and again: the callers,
;; R and C, allow none.
;; Out: Found = nonzero when every name was found
;; Errors: those of <ChooseDrives> and of reading the directory
;; Also: LOOKUP (D4040)
FindAll = $DE70

.endscope

.scope Directory continued
.scope FindAll

;; A search from the drive's first directory block (<FreeEntryIndex> = 0: entries in use only).
;; Also: LK05 (D4040)
SearchDrive = $DE73

;; The directory is used up: on to the other drive, if <DriveSearches> says so.
;; Also: LK10 (D4040)
NextDrive = $DE7D

;; <DriveSearchFlag> set, the drive toggled and its LED on, then its search.
;; Also: LK15 (D4040)
OtherDrive = $DE83

;; The next entry in use; zero set at the directory's end.
;; Also: LK20 (D4040)
NextEntry = $DE92

;; The entry against the names not yet found.
;; Also: LK25 (D4040)
Compare = $DE97

;; When no name matched (<EntryFound> negative) the next entry follows; otherwise the same entry again, for the
;; other names.
;; Also: LK26 (D4040)
NotAllFound = $DEA0

;; The end of the directory: if not all are found, the other drive.
;; Also: LK30 (D4040)
EndOfDirectory = $DEA7

.endscope
.endscope

.scope Directory continued

;; Finds the next entry that matches any name of the stream, after the one last found, whose block (<SearchSector>) is
;; read again; its details go into the name's tables. With <MatchType> set, only a file of that type matches. A search
;; that ends on one drive goes on to the other while <DriveSearches> allows.
;; Entry:
;;   First = finds the first matching entry, from the start of the directory (OPEN, LOAD "$", S and C enter here)
;;   Next = goes on with the search without reading the block again (the directory listing enters here)
;; Out: negative = clear when an entry matched, set when no entry is left to match; X = the matching name's index, as
;;   in <EntryFound>
;; Errors: those of reading the directory
;; Also: FFRE (D4040)
FindFile = $DEAD

.endscope

.scope Directory continued
.scope FindFile

;; <DriveSearchFlag> set, the drive toggled and its LED on, then a search from its start.
;; Also: FF15 (D4040)
OtherDrive = $DEB4

;; Finds the first matching entry, from the start of the directory (OPEN, LOAD "$", S and C enter here).
;; Also: FFST (D4040)
First = $DEBF

;; Done if <Found> says so, else the other drive, if <DriveSearches> has one left.
;; Also: FF10 (D4040)
EndOfDirectory = $DECC

;; Finds the next matching entry, going on with the search without reading the block again (the directory listing
;; enters here).
;; Also: FNDFIL (D4040)
Next = $DED7

;; The entry against the names; no match, and not all found: the next entry.
;; Also: FF25 (D4040)
Compare = $DEDC

;; A match: with <MatchType> set, its type must be that one, or the search goes on.
;; Also: FF30 (D4040)
CheckType = $DEEB

;; Returns.
;; Also: FF40 (D4040)
Done = $DEF9

.endscope
.endscope

.scope Directory continued

;; Compares the entry at <BufferPointer> with each name of the stream not yet found, on its drive, with '?' (any
;; character) and '*' (any rest) as patterns. On a match <EntryFound> = the name's index, and the name's tables get the
;; entry's place (<FileNameEntry>: its offset's top three bits and its block's sector), its file's type and state
;; (<FileNameDrive>), its first block (<FileNameTrack>, keeping the pattern bit, and <FileNameSector>), and
;; <RecordSize>, if not yet set, its record size. Falls into <NextUnfound>.
;;
;; A name's drive must be this drive; a defaulted name matches on the other drive too, except on the first pass of a
;; search of both drives for defaulted names (<DriveSearches> = 2), which keeps to each name's own drive.
;; Out: EntryFound = the matching name's index, or $FF for none; Found = as <NextUnfound> leaves it
;; Also: COMPAR (D4040)
MatchEntry = $DEFA

.endscope

.scope Directory continued
.scope MatchEntry

;; Every name found: returns.
;; Also: CP02 (D4040)
Done = $DF08

;; The next name not yet found.
;; Also: CP05 (D4040)
NextName = $DF09

;; The name's drive must be this one, or a default drive (bit 7, shifted to bit 6), unless this is the first of two
;; more passes.
;; Also: CP10 (D4040)
CheckDrive = $DF0E

;; From the name's start (<FileNameStart>, <StringEnd> for its end) and the entry's name, its byte 3.
;; Also: CP20 (D4040)
CompareName = $DF20

;; A character: equal, or a '?' against anything but the name's padding.
;; Also: CP30 (D4040)
CompareCharacter = $DF2C

;; Both on.
;; Also: CP32 (D4040)
NextCharacter = $DF3D

;; The name given ended, or has a '*', which matches the rest.
;; Also: CP33 (D4040)
CheckPattern = $DF3F

;; The name given has ended: so must the entry's, at its 16th character or its padding.
;; Also: CP34 (D4040)
EndOfPattern = $DF4D

;; A match: <EntryFound> = the name's index, and its tables. <FileNameTrack> keeps only its pattern bit, also in
;; <PatternFlag>, for the track to go in; <FileNameEntry> = the entry's place and the block's sector.
;; Also: CP40 (D4040)
Matched = $DF57

;; <FileNameDrive> = the name's defaulted bit, this drive, and the type and state; then the file's first block, and
;; the record size if not set yet.
;; Also: CP42 (D4040)
StoreType = $DF87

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
;; Also: CP50 (D4040)
;; Also: CMPCHK (D4040)
NextUnfound = $DFAF

.endscope

.scope Directory continued
.scope NextUnfound

;; The name below; none left returns, with zero clear.
;; Also: CC10 (D4040)
Continue = $DFBA

;; A found name (track set, no pattern) is skipped.
;; Also: CC15 (D4040)
Check = $DFC0

;; This one: <Found> = 0, and zero set.
;; Also: CC20 (D4040)
NotFound = $DFCA

.endscope
.endscope

.scope Directory continued

;; Searches <DriveNumber>'s directory, track 18 from sector 1, through the internal read channel, for an entry in use
;; or, with <FreeEntryIndex> nonzero, a free one. Each block holds eight entries of 32 bytes, and links to the next; a
;; link to track 0 ends the directory. A search for entries in use notes the first free entry it passes, in
;; <FreeEntrySector> and <FreeEntryIndex>, for a new file to take.
;; Entry:
;;   Again = reads the block of the entry last found (<SearchSector>) again, and goes on after it
;;   Next = goes on with the entry after the last one found, in the block in the channel
;; In: DriveNumber = the drive, FreeEntryIndex = 0 to find entries in use, 1 to find a free one
;; Out: zero = clear when an entry was found, set at the directory's end; BufferPointer = the entry found, EntryOffset =
;;   its offset in its block, SearchSector = its block's sector (for a free entry, FreeEntryIndex = its offset
;;   instead); EntryFound = $FF
;; Errors: those of reading the directory
;; Also: SRCHST (D4040)
Search = $DFD0

.endscope

.scope Directory continued
.scope Search

;; The next block, unless the last one's link was to track 0, which returns with zero set.
;; Also: SR10 (D4040)
NextBlock = $DFE7

;; A block: eight entries, and its link's track, 0 for the last block, in <LastBlock>.
;; Also: SR15 (D4040)
ReadBlock = $DFED

;; The entry at the channel's pointer: a type of 0 is a free entry. The first free one is noted, its block's sector
;; and its offset; a search for a free entry returns there, with A its offset.
;; Also: SR20 (D4040)
NextEntry = $DFFA

;; An entry in use: found, unless the search is for a free entry.
;; Also: SR30 (D4040)
InUse = $E01E

;; Reads the block of the entry last found again (track 18, sector <SearchSector>), with the pointer at the entry.
;; Falls into <Next>.
;; Also: SRRE (D4040)
Again = $E027

;; The entry after the one at the pointer: 32 bytes on, or the next block after the eighth.
;; Also: SEARCH (D4040)
Next = $E039

;; The block's eighth entry is past: reads the block it links to, if any.
;; Also: SR40 (D4040)
EndOfBlock = $E04B

;; Found: <EntryOffset> and <SearchSector> keep its place; A = the sector, never 0, so zero is clear.
;; Also: SR50 (D4040)
Found = $E051

.endscope
.endscope

.scope Commands continued

;; Copies a name from <CommandBuffer> into a buffer at its pointer, and pads it with shifted spaces ($A0) to a field of
;; A bytes: a directory entry's 16-character name (R), or the 27 bytes of a disk's label (N). A name is at most 16
;; characters (<FindNameEnd>); one longer than the field is copied whole, without padding.
;; In: A = the field's length, X = the name's place in <CommandBuffer>, Y = the buffer's number
;; Out: BufferPointer = the buffer's pointer, the field's start; Y = the bytes written
;; Also: TRNAME (D4040)
CopyName = $E05F

.endscope

.scope Commands continued
.scope CopyName

;; Pads the rest of the field.
;; Also: TN10 (D4040)
Pad = $E072

;; Returns.
;; Also: TN20 (D4040)
Return = $E078

.endscope
.endscope

.scope Commands continued

;; Copies the bytes of <CommandBuffer> from X up to <StringEnd> (at least one) into buffer Y, from its pointer
;; (<BufferPositions>) on, stopping after 256 bytes (the buffer's end only from a pointer of 0).
;; In: X = the place of the first byte, Y = the buffer's number, StringEnd = the place after the last
;; Out: BufferPointer = the buffer's pointer, Y = the bytes copied, X = StringEnd (unless the 256 bytes ran out)
;; Also: TRCMBF (D4040)
CopyToBuffer = $E079

.endscope

.scope Commands continued
.scope CopyToBuffer

;; Each byte.
;; Also: TR10 (D4040)
Loop = $E088

;; Returns.
;; Also: TR20 (D4040)
Return = $E096

.endscope
.endscope

.scope Commands continued

;; Finds where the name at X in <CommandBuffer> ends: at a ',' or '=', the command's end, or after 16 characters, the
;; most a file's name has (<Directory::NAME_LENGTH>).
;; In: X = the name's place
;; Out: StringEnd = the place after the name, StringLength = its length, A = X
;; Keeps: X, Y
;; Also: FNDLMT (D4040)
FindNameEnd = $E097

.endscope

.scope Commands continued
.scope FindNameEnd

;; Each character, until a ',' or '='; the 16th or the command's last ends the name too.
;; Also: FL05 (D4040)
Next = $E09E

;; <StringEnd> = X, and X back.
;; Also: FL10 (D4040)
Done = $E0B9

.endscope
.endscope

.scope Directory continued

;; Builds the directory listing's next line in <ListingLine> (<BuildLine>), keeping <SecondaryAddress> and <Channel>
;; across it: the listing's own channel is the one being read.
;; Out: carry = clear after the last line, BlockTotal = the line's number
;; Errors: those of reading the directory
;; Also: GETNAM (D4040)
NextLine = $E0BF

;; Builds the next line on the internal read channel: the next entry's line or, after the last, the blocks-free line
;; (carry clear). The line's number goes in <BlockTotal>: a file's blocks, or the drive for a header.
;;
;; A listing of both drives steps through <DriveSearchFlag>: <FindFile> sets it to 1 when the search moves to the other
;; drive, and then the first drive's blocks-free line comes next ($FF after it), then the other drive's header (0 after
;; it), then its entries.
;; Out: carry = clear after the last line
;; Errors: those of reading the directory
;; Also: GNSUB (D4040)
BuildLine = $E0CF

.endscope

.scope Directory continued
.scope BuildLine continued

;; An entry: <DriveSearchFlag> 0 means its line.
;; Also: GN05 (D4040)
More = $E0EA

;; <DriveSearchFlag> counts down: from 1, the first drive's blocks-free line (<DriveNumber> toggled back for the
;; count) and carry set; otherwise the next drive's header.
;; Also: GN050 (D4040)
Pending = $E0EF

;; A drive's header line (<HeaderLine>), with <DriveSearchFlag> and the line number's high byte cleared; carry set.
;; Also: GN051 (D4040)
Header = $E101

;; A file's line: the blocks (the entry's <ENTRY_BLOCKS>) as its line number in <BlockTotal>, and X where the type
;; ends, one place less for 10 or more blocks and another for 100 or more (two for 256 or more), so the names line
;; up after the number BASIC lists.
;; Also: GN10 (D4040)
Entry = $E10E

;; The low byte of the block count.
;; Also: GN12 (D4040)
Low = $E11B

;; <ListingLine> blanked (Y = 0); the entry's type byte: '<' after a locked file's type (bit 6), and bit 7, closed,
;; into carry.
;; Also: GN14 (D4040)
Type = $E12F

;; The type's three letters, backwards, from <TypeFirstLetters>, <TypeSecondLetters> and <TypeThirdLetters>
;; (DEL, SEQ, PRG, USR, REL; a type above 4 reads past the tables). A '*' before them for a file never closed.
;; Also: GN15 (D4040)
TypeLetters = $E13D

;; A shifted space, then the 16 characters of the name, backwards.
;; Also: GN20 (D4040)
Name = $E15E

;; Each character, from the 16th; then the '"' before the name.
;; Also: GN22 (D4040)
NameCharacters = $E166

;; A search for the name's end: a shifted space, a '"' or <SCAN_END>.
;; Also: GN30 (D4040)
Quote = $E176

;; The closing '"'.
;; Also: GN35 (D4040)
CloseQuote = $E186

;; Bit 7 off for the rest, so the shifted spaces print as spaces. The loop goes on to place 31, past the line's 27
;; bytes, into bytes of drive 0's BAM page that the BAM does not use.
;; Also: GN37 (D4040)
Unshift = $E18B

;; The next matching entry (<FindFile::Next>), found now for the next line; carry set.
;; Also: GN40 (D4040)
NextEntry = $E19A

;; Returns.
;; Also: GN45 (D4040)
Return = $E19E

.endscope
.endscope

.scope Directory continued

;; Fills <ListingLine>'s `LISTING_TEXT_LENGTH` bytes with spaces. The line is kept in the end of drive 0's BAM page
;; (<BamPages>), past the bytes the BAM sector uses.
;; Out: A = a space, Y = 0
;; Keeps: X
;; Also: BLKNB (D4040)
BlankLine = $E19F

.endscope

.scope Directory continued
.scope BlankLine

;; Each byte, from the last.
;; Also: BLKNB1 (D4040)
Loop = $E1A3

.endscope
.endscope

.scope Directory continued

;; Builds the listing's header line from the drive's BAM in RAM: the drive as the line number, reverse on, then the
;; disk's name in quotes, its ID, the DOS version and the format's letter, shifted spaces shown as spaces. The format's
;; letter shows as '1' when it is a shifted space.
;; In: DriveNumber = the drive
;; Out: BlockTotal = the drive, BufferPointer = the drive's label, Temporary = $FF
;; Also: NEWDIR (D4040)
HeaderLine = $E1AA

.endscope

.scope Directory continued
.scope HeaderLine

;; The format's letter, the label's last byte shown: a shifted space shows as '1'.
;; Also: ND10 (D4040)
FormatLetter = $E1C6

;; Each byte down to the first: a shifted space becomes a space.
;; Also: ND15 (D4040)
Next = $E1CF

;; Into <ListingLine>+2 on. Then reverse on and the quotes around the name, and a space after it.
;; Also: ND20 (D4040)
Store = $E1D7

.endscope
.endscope

.scope Directory continued

;; Builds the line `BLOCKS FREE.` in <ListingLine>, with the drive's free blocks as its number
;; (<Bam::CopyFreeBlocks>).
;; In: DriveNumber = the drive
;; Out: BlockTotal = the free blocks
;; Also: MSGFRE (D4040)
FreeLine = $E1F0

.endscope

.scope Directory continued
.scope FreeLine

;; Each character, from the last.
;; Also: MSG1 (D4040)
Loop = $E1F5

.endscope
.endscope

.scope Directory continued

;; The text `BLOCKS FREE.`, `BLOCKS_FREE_LENGTH` characters.
;; Also: FREMSG (D4040)
FreeText = $E201

.endscope

.scope Commands continued

;; The N command: formats a disk and gives it a name and an ID (N0:NAME,ID), or clears the directory and BAM of a disk
;; already formatted, keeping its ID (N0:NAME).
;;
;; A command with no ':' fails in the parser with 34, SYNTAX ERROR (no name). The drive is the digit before the ':'; a
;; ':' with no digit before it means <LastDrive>. (The 33 the code checks for, a name whose drive was defaulted,
;; cannot happen: the parser's first name always has its ':'.) With an ID after the name's ',', the ID goes into the
;; drive's <DiskId> and the disk is formatted from track 1 (<Format>); without one, the BAM is read (which frees the
;; drive's channels), and the disk must have this DOS's format letter, else 73. Either way the BAM's page is cleared and
;; written to 18/1 as the directory's empty first block, then a new BAM is built in it (every block free but 18/0 and
;; 18/1, the format letter, and the label: the name, the ID, the DOS version and the format letter) and written to
;; 18/0. The command ends by jumping to <Finish>, which returns to the caller.
;;
;; With an ID, no channel is freed first, so a channel open on the drive keeps its buffers, and <Format> takes buffers
;; 0 to 2 whoever holds them.
;; In: CommandBuffer = the command, with the drive, the name and perhaps the ID
;; Errors: 73, CBM DOS V2, when no ID is given and the disk's format letter is not <FormatType>; the errors of
;;   <Format>, of reading the BAM, and of writing the two blocks (26, WRITE PROTECT ON, for one)
;; Also: NEW (D4040)
New = $E20D

.endscope

.scope Commands continued
.scope New

;; Takes the drive's number, turns on its LED, points <BamPointer> at its BAM, and looks for the ID after the name's
;; comma: with one, the ID goes to <DiskId> for the drive, and the disk is formatted from track 1.
;; Also: N101 (D4040)
Drive = $E219

;; No ID: only the directory is cleared, after reading the BAM (<Bam::InitializeDrive>), and the disk's format
;; letter (the BAM's byte 2) must be the DOS's, else error 73, which <Jobs::VersionError> reports.
;; Also: N108 (D4040)
Clear = $E245

;; Clears the BAM's page, all 256 bytes.
;; Also: N110 (D4040)
Build = $E254

;; Each byte.
;; Also: N111 (D4040)
ClearPage = $E257

.endscope
.endscope

.scope Commands continued

;; The S command: scratches (deletes) files, S0:NAME1,NAME2..., with patterns, and with =P (or S, U, R) after the
;; names to scratch only files of that type (<TakeType>). Each matching entry is skipped if its file is open or locked
;; (bit 6 of its type); otherwise the entry's type is cleared and its block written at once, a relative file's
;; side-sector chain is freed, then the file's own chain, unless the file was never closed (its blocks stay used until a
;; V). Ends with message 01, `FILES SCRATCHED`, its track the count of files. Reached through the command table.
;; Errors: those of the search and of reading and writing the directory, the chains and the BAM
;; Also: SCRTCH (D4040)
Scratch = $E2B7

.endscope

.scope Commands continued
.scope Scratch

;; An entry that matches: an open or locked file is left.
;; Also: SC15 (D4040)
Match = $E2C9

;; The file's own chain from <FileNameTrack> (without its pattern bit) and <FileNameSector>, unless the file was
;; never closed.
;; Also: SC17 (D4040)
Chain = $E2E9

;; <Work0>, the count, up one.
;; Also: SC20 (D4040)
Count = $E301

;; The next match (<Directory::FindFile>), which reads the directory block again.
;; Also: SC25 (D4040)
NextMatch = $E303

;; <Track> = the count; to <Finish::Report> with message 1.
;; Also: SC30 (D4040)
Done = $E308

.endscope
.endscope

.scope Bam continued

;; Frees a chain of blocks from <Track> and <Sector> along their links: each block is freed in the BAM (<MarkFree>) and
;; read, on the internal read channel, for its link to the next. At the last block (a link to track 0), the BAM is
;; checked and written (<WriteForChannel>) and the channel freed. S uses it for a file's blocks and for a relative
;; file's side sectors.
;; In: DriveNumber = the drive, Track = the first block's track, Sector = its sector
;; Errors: those of reading the chain, 71, DIR ERROR, when a track's count of free blocks does not match its bits, and
;;   those of writing the BAM
;; Also: DELFIL (D4040)
FreeChain = $E313

.endscope

.scope Bam continued
.scope FreeChain

;; Each block: the link at its start goes into <Track> and <Sector>; track 0 is the last.
;; Also: DEL2 (D4040)
Next = $E319

;; Frees the next block and reads it.
;; Also: DEL1 (D4040)
FreeNext = $E332

.endscope
.endscope

.scope Directory continued

;; Gives the directory entry at <BufferPointer> type 0, deleted, and writes its block back and waits for it.
;; In: BufferPointer = the entry, in the internal read channel's buffer
;; Errors: those of writing the block
;; Also: DELDIR (D4040)
DeleteEntry = $E33B

.endscope

.scope Commands continued

;; The D command, D1=0: duplicates the disk in one drive (after the '=') onto the disk in the other, track by track.
;; Unlike the 1541's, the 4040's D really copies: both drives are real, so it formats the destination disk with the
;; source's ID and then copies every block of every track, 1 to 35, the BAM and directory with the rest.
;;
;; Both drives' LEDs are lit. The source's BAM is read (<Bam::InitializeDrive>, which frees the source's channels), and
;; its disk must have this DOS's format letter, else 73. The source's ID becomes the destination's in <DiskId>, so that
;; the blocks read and the headers written carry it; the destination's BAM in RAM gets the format letter, so that the
;; writes pass <Jobs::Start>'s check; the destination's channels are freed, and the disk is formatted from track 1
;; (<Format>). Each track is then read and written (<CopyTrack>), up to 11 blocks at a time, through buffers 0 to 10.
;; At the end the destination's new BAM is read, and the command ends with <Finish>, which returns to the caller.
;; Errors: 30, SYNTAX ERROR, for a command without '=' or two drive digits (<ParseEquals>); 73, CBM DOS V2, for a
;;   source of another format; the errors of reading the BAM, of <Format>, and of reading and writing each block (a
;;   READ ERROR, 20 to 24 or 27, for a source block that cannot be read, which ends the copy part way)
;; Also: DUPLCT (D4040)
Duplicate = $E346

.endscope

.scope Commands continued
.scope Duplicate

;; The destination (<Directory::ToggleDrive>): the source's ID copied to its <DiskId>, the format letter put in its
;; BAM, its channels freed, and its disk formatted.
;; Also: DUP1 (D4040)
Destination = $E367

;; Each track from 1 to 35, its sectors from the last down. Then the new BAM is read.
;; Also: CPYD1 (D4040)
NextTrack = $E38F

.endscope
.endscope

.scope Commands continued

;; Copies <Track> from the other drive to <DriveNumber>'s, from <Sector> down to sector 0: up to 11 blocks at a time
;; are read into buffers (<SetCopyHeaders>, <ReadCopyBlocks>), then written (<WriteCopyBlocks>).
;; In: Track = the track, Sector = its last sector, DriveNumber = the destination
;; Out: Sector = $FF
;; Errors: those of reading and writing the blocks
;; Also: CPYTRK (D4040)
CopyTrack = $E3A9

;; Sets the headers of the next blocks to copy: buffer <LAST_COPY_BUFFER> gets <Sector>, the buffer below it the sector
;; below, and so on, until sector 0 or buffer 0. <JobCommand> = the source's drive, for <ReadCopyBlocks>. Each header
;; has <Track>, the sector and the destination's ID, the source's too.
;; In: Track = the track, Sector = the first sector to copy, DriveNumber = the destination
;; Out: Temporary2 = the lowest buffer used, Sector = the next sector to copy, $FF when the track is done
;; Also: SETRH (D4040)
SetCopyHeaders = $E3B7

.endscope

.scope Commands continued
.scope SetCopyHeaders

;; From the last buffer.
;; Also: SETR5 (D4040)
FirstBuffer = $E3BE

;; The buffer's header, then the sector and the buffer below; past buffer 0, <Temporary2> goes back to 0.
;; Also: SETR3 (D4040)
NextSector = $E3C2

;; Returns.
;; Also: SETR6 (D4040)
Return = $E3D1

.endscope
.endscope

.scope Commands continued

;; Reads the blocks whose headers <SetCopyHeaders> set, from the source drive: a read job is started for each buffer
;; from <Temporary2> to <LAST_COPY_BUFFER> (<Jobs::Start>), all queued at once for the controller, then each is waited
;; for (<Jobs::Wait>).
;; In: Temporary2 = the lowest buffer, JobCommand = the source's drive
;; Out: JobCommand = the read job's command, X = <LAST_COPY_BUFFER>
;; Errors: those of reading the blocks, through <Jobs::Wait>
;; Also: READS (D4040)
ReadCopyBlocks = $E3D2

.endscope

.scope Commands continued
.scope ReadCopyBlocks

;; Starts each buffer's read.
;; Also: READS1 (D4040)
StartNext = $E3DC

;; Then waits for each, from the lowest buffer.
;; Also: READS8 (D4040)
WaitAll = $E3E9

;; Waits for the buffer's read.
;; Also: READS3 (D4040)
WaitNext = $E3EB

;; The last buffer done returns.
;; Also: READ10 (D4040)
CheckLast = $E3EE

;; Returns.
;; Also: READ15 (D4040)
Return = $E3F5

.endscope
.endscope

.scope Commands continued

;; Writes the blocks <ReadCopyBlocks> read to the destination drive, <DriveNumber>: a write job is started for each
;; buffer from <Temporary2> to <LAST_COPY_BUFFER>, then each is waited for. The headers are the same as the reads', the
;; ID included.
;; In: Temporary2 = the lowest buffer, DriveNumber = the destination
;; Out: JobCommand = the write job's command, X = <LAST_COPY_BUFFER>
;; Errors: those of writing the blocks (26, WRITE PROTECT ON, for one), through <Jobs::Wait>
;; Also: WRITES (D4040)
WriteCopyBlocks = $E3F6

.endscope

.scope Commands continued
.scope WriteCopyBlocks

;; Starts each buffer's write; A is still the command, as <Jobs::Start> leaves it.
;; Also: WRIT0 (D4040)
StartNext = $E3FF

;; Up to the last buffer.
;; Also: WRIT30 (D4040)
CheckLastStarted = $E402

;; Then waits for each, from the lowest buffer.
;; Also: WRIT5 (D4040)
WaitAll = $E409

;; Waits for the buffer's write.
;; Also: WRIT10 (D4040)
WaitNext = $E40B

;; The last buffer done returns.
;; Also: WRIT15 (D4040)
CheckLast = $E40E

;; Returns.
;; Also: WRIT20 (D4040)
Return = $E415

.endscope
.endscope

.scope Commands continued

;; Formats the disk in <DriveNumber>: the controller does it, with code the DOS gives it. The three pages of
;; <FormatCode> are copied to <Buffers>, buffers 0 to 2 (which the controller sees at $0500, where the code is built to
;; run); buffer 0's header gets <Track> and the drive's <DiskId>, the ID every header will carry; and an execute job
;; (<JOB_EXECUTE>) for the drive is put in buffer 0's place in <JobQueue> directly, with no retries. The DOS waits for
;; the controller to finish. Buffers 0 to 2 are overwritten whatever holds them, but a channel gets the highest free
;; buffer (<Files::GetBuffer>), so one of them is in use only when nine others are, or when OPEN "#0" to "#2" asked for
;; it.
;; In: DriveNumber = the drive, Track = 1, the first track
;; Errors: a job code other than 1, OK, ends the command as code 3 would, 21, READ ERROR, with buffer 0's header's
;;   track and sector, through <Errors::JobError>
;; Also: FORMAT (D4040)
Format = $E416

.endscope

.scope Commands continued
.scope Format

;; Copies the code, a byte of each page at a time.
;; Also: FMT102 (D4040)
CopyCode = $E418

;; Waits while the job's bit 7 says it is being done; then 1 is done well.
;; Also: FMT105 (D4040)
Wait = $E439

;; Returns.
;; Also: FMT110 (D4040)
Return = $E449

.endscope
.endscope

.scope Commands continued

;; The C command, which copies files on and between the drives.
;;
;; C0:NEW=1:OLD copies a file; C0:NEW=0:OLD1,1:OLD2 joins several into a new file (<CopyFiles>), or, when the new name
;; is also the first old one, appends the others to it. With a single source name and a destination name beginning with
;; '*', as in C1:*=0:A*, every file the source pattern matches is copied with its own name (<CopyAllFiles>). With no
;; ':', as in C1=0, every file on one drive (after the '=') is copied to the other. Patterns are allowed only in a copy
;; of all. Reached through the command table.
;; Errors:
;;   30 = SYNTAX ERROR, the names' shape is wrong (or, without ':', the drives are), through <Fail>
;;   34 = SYNTAX ERROR, a ',' before the ':', through <ParseNames::AfterColon>
;;   and those of the copy
;; Also: DSKCPY (D4040)
Copy = $E44A

.endscope

.scope Commands continued
.scope Copy

;; The names (<ParseNames::AfterColon>, which checks them against C's pattern).
;; Also: DX0000 (D4040)
Parse = $E46C

;; Their drives. One source name, with a destination starting with '*': a copy of all the files it matches.
;; Also: DX0005 (D4040)
CheckCopyAll = $E46F

;; 30 SYNTAX ERROR.
;; Also: DX0010 (D4040)
BadSyntax = $E48F

;; A copy of named files: no pattern (bits 7 and 3), one destination and second names given; then <CopyFiles>.
;; Also: DX0020 (D4040)
NoPatterns = $E494

.endscope
.endscope

.scope Commands continued

;; Reads the two drives of a command such as D1=0 or C1=0: the digit after the '=' is the source's, in
;; <FileNameDrive>+1, and the digit before it the destination's, in <FileNameDrive>. They must be '0' or '1', and
;; differ.
;; In: X = the name index for the scan (<ScanFor>), Y = where to scan from
;; Out: FileNameDrive = the destination drive, FileNameDrive+1 = the source drive
;; Errors: 30 = SYNTAX ERROR, no '=', a character that is not a drive's digit, or the same drive twice
;; Also: PRSEQ (D4040)
ParseEquals = $E49E

.endscope

.scope Commands continued
.scope ParseEquals

;; 30 SYNTAX ERROR.
;; Also: X0015 (D4040)
BadSyntax = $E4A5

;; The digit after the '=', then the one before it.
;; Also: X0020 (D4040)
Drives = $E4AA

.endscope
.endscope

.scope Commands continued

;; Copies every file the source pattern (name 1) matches from its drive to the drive of name 0, each with its own name.
;;
;; The pattern is first moved to end at <COPY_ALL_END>-1, since each file's name is copied into the buffer at 3 for the
;; copy (<CopyEntryName>). For each matching entry the search's state (the place in the directory, <Directory::Found>
;; and the rest) is pushed, the name is looked up on the destination (<Directory::FindAll>), which must not have it, and
;; the file is copied (<CreateCopy>); then the state is pulled and the search goes on (<Directory::FindFile>). The first
;; name that exists on the destination ends the command with 63, FILE EXISTS. The command ends with <Finish>.
;; Entry:
;;   FirstFile = with the pattern already in place (a C without ':' comes here)
;; In: FileNameStart+1 = the pattern's place, FileNameDrive = the destination drive, FileNameDrive+1 = the source's
;; Errors: 63, FILE EXISTS, and those of the search and of <CreateCopy>
;; Also: CPYDTD (D4040)
CopyAllFiles = $E4C5

.endscope

.scope Commands continued
.scope CopyAllFiles

;; Moves the pattern, from its last character, to end at <COPY_ALL_END>-1.
;; Also: MOVLP1 (D4040)
MoveName = $E4D2

;; The first match: the drives, then the search from the start (a C without ':' comes here).
;; Also: MOVLP2 (D4040)
FirstFile = $E4E1

;; After a copy: the search's state pulled, in the reverse of the order <CopyFile> pushed it.
;; Also: EXLP0 (D4040)
NextFile = $E4EE

;; The next match, the search going on after the last.
;; Also: EXLP1 (D4040)
FindNext = $E50E

;; No more: the command ends.
;; Also: ENDIT (D4040)
Done = $E516

;; A match: the search's state is pushed, since the copy searches the directories too.
;; Also: FIXIT (D4040)
CopyFile = $E519

;; The entry's name as name 0, looked up on the destination alone; then the copy, from name 1, the entry found.
;; Also: EXLP2 (D4040)
MakeCopy = $E539

.endscope
.endscope

.scope Commands continued

;; Copies the 16 characters of the name of the entry at <BufferPointer>, padding included, to <CommandBuffer> at the
;; same places, 3 to 18, and makes it name 0.
;; In: BufferPointer = the entry
;; Out: FileNameStart = 3, Y = 19
;; Keeps: X
;; Also: TRFNME (D4040)
CopyEntryName = $E557

.endscope

.scope Commands continued
.scope CopyEntryName

;; Each character.
;; Also: TRF0 (D4040)
Loop = $E55C

.endscope
.endscope

.scope Commands continued

;; Sets up the copy of all's search for the next file: one pass, on the source's drive (name 1's), for the pattern,
;; which becomes name 0's as well; both names not yet found; and <FreeEntrySector> nonzero, so that the searches that
;; go on from an entry pass free entries without noting them in <FreeEntryIndex>, which is part of the search's state
;; (the first file's search sets it back to 0, harmlessly).
;;
;; Revision 2 also clears <RecordSize>. <Directory::MatchEntry> takes an entry's record size only while it is 0, and
;; <Files::OpenRead> leaves the last source's in it, so in revision 1 a relative file found after another relative file
;; was copied with that one's record size.
;; Out: DriveNumber = the source drive, DriveSearches = 0, FileNameStart = the pattern's place
;; Also: PUPS1 (D4040)
SetUpCopyAll = $E567

;; Copies named files: looks the names up (<Directory::FindAll>). With two or more sources, the first of which is the
;; destination itself (the same drive, state, type and entry), the rest are appended to it; a relative file or a program
;; cannot be (64, FILE TYPE MISMATCH). Otherwise <CreateCopy> makes a new file. Then <Finish>.
;; Errors:
;;   62 = FILE NOT FOUND, a source is missing, through <CheckSources>
;;   63 = FILE EXISTS, the destination exists, through <CheckFiles>
;;   64 = FILE TYPE MISMATCH, the file to append to is a relative file or a program
;;   and those of the search and the copy
;; Also: COPY (D4040)
CopyFiles = $E587

.endscope

.scope Commands continued
.scope CopyFiles

;; 64 FILE TYPE MISMATCH (<Fail> does not return).
;; Also: COP01 (D4040)
Mismatch = $E5B1

;; The append: the destination's channel is moved from the internal read address to the write one and positioned
;; at its end (<Files::Append>), then <CreateCopy::CopySources> goes on from the second source.
;; Also: COP05 (D4040)
Append = $E5B6

;; An ordinary copy: <CreateCopy>, then <Finish>.
;; Also: COP10 (D4040)
ToNew = $E5CD

.endscope
.endscope

.scope Commands continued

;; Makes a new file from the sources: they must exist and the destination not (<CheckFiles>, which also gives the new
;; file the first source's type); the destination is opened on the internal write channel on name 0's drive and added
;; to the directory; then each source's bytes are copied to it, and the channel is closed, which writes its last block,
;; closes its entry and writes the BAM.
;;
;; A source's last byte comes with the channel's <RELATIVE_LAST_RECORD> flag set (<GetInternalByte> sets it for a file
;; that is not relative): it is copied too, except from a relative file.
;; Entry:
;;   CopySources = copies the sources from X to <SecondStreamEnd>-1 (the append enters here)
;; In: X = the first source, at CopySources
;; Errors: 62, FILE NOT FOUND, and 63, FILE EXISTS, through <CheckFiles>; and those of the channels, the directory and
;;   the blocks
;; Also: CY (D4040)
CreateCopy = $E5D3

.endscope

.scope Commands continued
.scope CreateCopy

;; Each source from X: it is opened (<OpenSource>), and <MoreBytes> set, for more to come.
;; Also: CY10 (D4040)
CopySources = $E5E5

;; The byte to the write channel.
;; Also: CY15 (D4040)
Put = $E5F2

;; The next byte (<GetInternalByte>), until the source's last.
;; Also: CY20 (D4040)
NextByte = $E5F5

;; The next source, if any; else the copy's channel and file are closed.
;; Also: CY30 (D4040)
NextFile = $E607

.endscope
.endscope

.scope Commands continued

;; Opens source <SecondStreamStart> for reading on the internal read channel: its drive, its entry's block (track 18,
;; the sector in <FileNameEntry>) and place, <FileType> from <FileNameDrive>, and any record size, then
;; <Files::OpenRead>. The pointer is set to its first data byte (1 for a relative file, 2 for others).
;; In: SecondStreamStart = the source's index
;; Out: DriveNumber = the source's drive, RecordSize = its entry's record size
;; Errors: those of reading the blocks and of opening the channel
;; Also: OPIRFL (D4040)
OpenSource = $E617

.endscope

.scope Commands continued
.scope OpenSource

;; The pointer to Y.
;; Also: OPIR10 (D4040)
SetPointer = $E653

.endscope
.endscope

.scope Commands continued

;; Reads the next byte of the internal read channel (secondary address 17) into <DataByte>; falls into AnyChannel.
;; Entry:
;;   AnyChannel = the same from the channel <SecondaryAddress> selects (APPEND comes here)
;; Out: DataByte = the byte, MoreBytes = 0 if it was the last, X = the channel; a last byte of a file that is not
;;   relative sets the channel's <RELATIVE_LAST_RECORD> flag
;; Errors: those of reading the next block
;; Also: GIBYTE (D4040)
GetInternalByte = $E657

.endscope

.scope Commands continued
.scope GetInternalByte

;; The same from the channel <SecondaryAddress> selects (APPEND comes here): <DataByte> = the byte, <MoreBytes> = 0
;; if it was the last, and then, for a file that is not relative, the channel's last-record flag is set.
;; Also: GCBYTE (D4040)
AnyChannel = $E65B

;; Returns.
;; Also: GIB20 (D4040)
Return = $E674

.endscope
.endscope

.scope Commands continued

;; The R command, R0:NEW=OLD: renames a file. The new name goes on the old name's drive: unless it gave that drive
;; itself, it is marked as defaulted, so the search for it takes both drives. The old name must exist and the new not
;; (<CheckFiles>). The old entry's block (track 18, still in <Track> from the search) is read, the new name written over
;; the old (16 characters, padded), and the block written back. Reached through the command table.
;; Errors:
;;   62 = FILE NOT FOUND, the old name does not exist, through <CheckFiles>
;;   63 = FILE EXISTS, the new name does, through <CheckFiles>
;;   and those of the search and of reading and writing the block
;; Also: RENAME (D4040)
Rename = $E675

.endscope

.scope Commands continued
.scope Rename

;; Both names looked up, the old one's drive and entry's block read.
;; Also: RN10 (D4040)
LookUp = $E684

.endscope
.endscope

.scope Commands continued

;; Checks that every source (names <FirstStreamEnd> to <SecondStreamEnd>-1) was found: its <FileNameTrack>, less the
;; pattern bit, is not 0. <FileType> = the first source's type.
;; Out: X = the last destination's index, one less than <FirstStreamEnd>, FileType = the first source's type
;; Errors: 62 = FILE NOT FOUND, through <Fail>
;; Also: CHKIN (D4040)
CheckSources = $E6BC

.endscope

.scope Commands continued
.scope CheckSources

;; Each source, from the last.
;; Also: CK10 (D4040)
Next = $E6C6

;; Returns.
;; Also: CK20 (D4040)
Return = $E6D8

.endscope
.endscope

.scope Commands continued

;; Checks the sources (<CheckSources>), then that no destination (names 0 to <FirstStreamEnd>-1) exists.
;; Out: X = $FF, FileType = the first source's type
;; Errors: 62 = FILE NOT FOUND, through <CheckSources>; 63 = FILE EXISTS, through <Fail>
;; Also: CHKIO (D4040)
CheckFiles = $E6D9

.endscope

.scope Commands continued
.scope CheckFiles

;; Each destination, from the last.
;; Also: CK25 (D4040)
Test = $E6DC

;; The next.
;; Also: CK30 (D4040)
Next = $E6E8

.endscope
.endscope

.scope Directory continued

;; The V command, V0: the BAM is rebuilt from the directory. Every block is marked free, then used for each closed
;; file's chain, for a relative file's side sectors too, and for the directory's own chain, from the BAM's block, 18/0.
;; An entry of a file that was never closed is deleted, so its blocks stay free. The BAM is then checked
;; (<Bam::WriteForChannel::ForDrive>) and written.
;;
;; A read error during the rebuild leaves the drive's BAM as it was: <Errors::JobError> reads it again for this
;; command. A 66, which <Jobs::Start> reports before any job runs, does not: the half-rebuilt BAM stays in RAM, to be
;; written with the next write of the BAM. The command ends by jumping to <Commands::Finish>, which returns to the
;; caller.
;; Errors: 66, ILLEGAL TRACK OR SECTOR, for a link off the disk; 71, DIR ERROR, for a track whose count does not
;;   match its bits; and the errors of reading the directory and the chains and of writing the BAM
;; Also: VERDIR (D4040)
;; Also: VALDAT (D4040)
Validate = $E6EC

.endscope

.scope Directory continued
.scope Validate

;; The directory's end: its own chain, from 18/0, is marked used, then the BAM is checked and written for the
;; drive.
;; Also: VD10 (D4040)
Finish = $E6FF

;; A closed file: its first block is kept on the stack while a relative file's side sectors are marked.
;; Also: VD15 (D4040)
ClosedFile = $E712

;; The file's own chain.
;; Also: VD17 (D4040)
DataBlocks = $E72A

;; The next entry in use, the block read again; the directory's end finishes.
;; Also: VD20 (D4040)
NextFile = $E733

;; An entry: closed (bit 7 of its type), or deleted.
;; Also: VD25 (D4040)
CheckEntry = $E738

.endscope
.endscope

.scope Directory continued

;; Marks a chain of blocks used in <DriveNumber>'s BAM (<Bam::MarkUsed>), from <Track> and <Sector> along their links,
;; read on the internal read channel, which is freed at the end. A block already used is not counted again.
;; In: DriveNumber = the drive, Track = the first block's track, Sector = its sector
;; Errors: 66, ILLEGAL TRACK OR SECTOR, for a link off the disk, and the errors of reading the blocks
;; Also: MRKBAM (D4040)
MarkFileBlocks = $E744

.endscope

.scope Directory continued
.scope MarkFileBlocks

;; Each block: its link, track 0 for the last, when the channel is freed.
;; Also: MRK2 (D4040)
Next = $E74D

;; The next block used, and read.
;; Also: MRK1 (D4040)
Mark = $E763

.endscope
.endscope

.scope Bam continued

;; Points <BamPointer> at <DriveNumber>'s BAM (<SetPointer>), then falls into <BuildEmpty>.
;; In: DriveNumber = the drive
;; Also: NEWMPV (D4040)
SetPointerAndBuildEmpty = $E76C

;; Builds an empty BAM at <BamPointer>: the link to the directory's first block, 18/1, then for each track from 1 to
;; 35 its count of sectors (<SectorsOnTrack>) and a bit set for each, every block free, the directory's included. The
;; format letter (byte 2), byte 3 and the label are left as they are.
;; In: BamPointer = the BAM
;; Out: Y = the end of the tracks' entries, X = 3, the bytes of bits
;; Also: NEWMAP (D4040)
BuildEmpty = $E76F

.endscope

.scope Bam continued
.scope BuildEmpty

;; A track's entry, at Y: its count of sectors, then as many bits set, from bit 0 of the first byte, shifted into
;; <Temporary> to <Temporary2>.
;; Also: NM10 (D4040)
NextTrack = $E77C

;; A bit for each sector.
;; Also: NM20 (D4040)
SetBits = $E78E

;; The three bytes of bits; then the next track, up to the last.
;; Also: NM30 (D4040)
StoreBits = $E798

.endscope
.endscope


;; The $E000 chip's checksum byte, chosen so that the start-up's sum of the chip's bytes (<Startup::Reset::TestRom>)
;; comes to the chip's first page, $E0. Each revision's chip has its own.
;; Also: ECHKSM (D4040)
MiddleRomChecksum = $E7A7

.scope Commands continued

;; M-R, M-W and M-E: reads, writes or executes the DOS processor's memory (M-R then the address and the count). The '-'
;; must be character 1, else 31 SYNTAX ERROR; the address comes from characters 3 and 4, as binary bytes, low first,
;; into <Temporary>. M-R reads, M-W writes from character 6 on (character 5 is the count), M-E jumps to the address.
;; None of them ends through <Finish>. M-W returns to the idle loop with the error channel as <Execute> set it, 00, OK.
;; M-R with a count points the error channel at the memory (<CommandPointer>+2 and +3,
;; <ChannelLastByte>+<MESSAGE_CHANNEL>, through <Files::NextByte::ErrorReady>), so the bytes are read on channel 15;
;; with one byte it sends <DataByte>, then a RETURN with EOI that ends the read, and the message is reset to 00, OK. M-E
;; returns only if the code it calls does. Reached through the command table.
;; Errors: 31 = SYNTAX ERROR, no '-' or a letter other than R, W or E, through <Fail>
;; Also: MEM (D4040)
Memory = $E7A8

.endscope

.scope Commands continued
.scope Memory

;; M-E: jumps to the address; the code's RTS returns to the idle loop.
;; Also: MEMEX (D4040)
Jump = $E7CA

;; M-R: the byte at the address goes into <DataByte>. With a count (character 5) of 0 or 2 or more, the error
;; channel's pointer is set to the address plus one (the first byte goes through <DataByte>; only the low byte
;; moves, so an address ending $FF wraps in its page) and its last byte to the address plus the count less one (0
;; gives 256 bytes), so the bytes are read on channel 15 straight from memory, within the address's page. A count of
;; 1, or none, takes <OneByte>.
;; Also: MEMRD (D4040)
Read = $E7CD

;; One byte: <Files::NextByte::ErrorEnd> resets the error channel's pointer to its buffer less one, and
;; <Files::NextByte::ErrorReady> makes <DataByte> ready to talk.
;; Also: M30 (D4040)
OneByte = $E7F1

;; 31 SYNTAX ERROR.
;; Also: MEMERR (D4040)
BadSyntax = $E7F7

;; M-W: copies the bytes of the command from character 6 on to the address, as many as character 5 says (a count of
;; 0 writes one, the loop testing at its end). Then returns to the idle loop without <Finish>. The listing's second
;; name, MEMWRT, is the same address as M10.
;; Also: MEMWRT (D4040)
;; Also: M10 (D4040)
Write = $E7FC

.endscope
.endscope

.scope Commands continued

;; U: U0 falls into <User::Reset> and returns by its RTS, without <Finish>; any other runs its entry (<UserJump>), then
;; <Finish>. Reached through the command table.
;; Entry:
;;   Reset = <UserVectorsPointer> = <UserCommandVectors>, the ROM's table (start-up calls it)
;; Also: USER (D4040)
User = $E808

.endscope

.scope Commands continued
.scope User

;; Sets <UserVectorsPointer> to <UserCommandVectors>, the ROM's table. Start-up calls it.
;; Also: USRINT (D4040)
Reset = $E80F

;; The entry for the character, then <Finish>.
;; Also: US10 (D4040)
Run = $E818

.endscope
.endscope

.scope Commands continued

;; Jumps through entry ((Y-1) and 15) of the table at <UserVectorsPointer>, by the command's character: U1 or UA the
;; first (<UserRead>), U2 or UB the second (<UserWrite>), U3 to U8 (UC to UH) the six jumps into buffer 2 at $1300, U9
;; or UI the processor's NMI vector, U: or UJ its reset vector and U; or UK its interrupt vector, the ROM's table
;; ending with the 6502's own vectors. U< to U? (UL to UO) take an address from past the table's end, which wraps round
;; to the start of zero page. M-W can point <UserVectorsPointer> at a table of the user's own; U0 puts it back.
;; In: Y = the command's second character
;; Also: USREXC (D4040)
UserJump = $E81E

.endscope

.scope Files continued

;; OPEN "#": makes a direct-access channel, a buffer the block commands (B-R, B-W, B-P, U1, U2) read and write through.
;; "#" alone takes any free buffer; "#n" takes buffer n if it is free and below <BAM_BUFFER> (0 to 11), else 70, NO
;; CHANNEL. The channel can be read and written, its first byte is the buffer's number (which the computer reads to know
;; it), and its pointer is at 1. <Files::Open> jumps here; it ends through <Commands::Finish>.
;; In: CommandLength = the name's length, SecondaryAddress = the channel's secondary address
;; Errors: 70 = NO CHANNEL, the buffer is taken or does not exist, or no channel is free, through <Commands::Fail>
;; Also: OPNBLK (D4040)
OpenDirect = $E830

.endscope

.scope Files continued
.scope OpenDirect

;; 70 NO CHANNEL.
;; Also: OB05 (D4040)
NoChannel = $E83E

;; '#n': n from character 1 (parsed by <Commands::BlockParameters::FromY>) into <FileNameSector>; its bit is made in
;; <Temporary> and <Temporary1>.
;; Also: OB10 (D4040)
Requested = $E843

;; The buffer's bit, carried up n places.
;; Also: OB15 (D4040)
Bit = $E856

;; The channel is set up: <SecondaryChannels>' bit 6 (reads and writes), <ChannelLastByte> $FF, ready to talk and
;; listen, the buffer's number as the first byte to read, the pointer at 1, the direct type. Then
;; <Commands::Finish>.
;; Also: OB30 (D4040)
SetChannel = $E887

.endscope
.endscope

.scope Commands continued

;; B-: the block commands, B-A, B-F, B-R, B-W, B-E and B-P. It finds the '-', looks the next letter up in
;; <Block::Subcommands> (no ',' before it, else 30 SYNTAX ERROR; not there, 31), sets <CommandNumber> to its index with
;; bit 7 set, parses the numbers that follow (<BlockParameters>), and jumps to its handler. Reached through the command
;; table.
;; Entry:
;;   BadSyntax = 30 SYNTAX ERROR, which <BlockParameters> reaches too
;; Errors:
;;   30 = SYNTAX ERROR, a ',' before the '-' or too many numbers, through <Fail>
;;   31 = SYNTAX ERROR, no '-' or an unknown letter, through <Fail>
;; Also: BLOCK (D4040)
Block = $E8AF

.endscope

.scope Commands continued
.scope Block

;; 31 SYNTAX ERROR (no '-' or an unknown letter).
;; Also: BLK10 (D4040)
BadCommand = $E8BA

;; 30 SYNTAX ERROR. An entry of <Block>, since <BlockParameters> comes here with too many numbers.
;; Also: BLK30 (D4040)
BadSyntax = $E8BF

;; The '-': no ',' before it, then the letter after.
;; Also: BLK40 (D4040)
Dash = $E8C4

;; Each letter, from the last.
;; Also: BLK50 (D4040)
Search = $E8CC

;; <CommandNumber> = the index with bit 7 set; the numbers; then the handler from <SubcommandHandlers> into
;; <Temporary>, and jumps there.
;; Also: BLK60 (D4040)
Dispatch = $E8D6

;; The block commands' letters: A, F, R, W, E, P.
;; Also: BCTAB (D4040)
Subcommands = $E8F1

;; Their handlers, in <Subcommands>' order: <BlockAllocate>, <BlockFree>, <BlockRead>, <BlockWrite>, <BlockExecute>,
;; <SetBufferPosition>.
;; Also: BCJMP (D4040)
SubcommandHandlers = $E8F7

.endscope
.endscope

.scope Commands continued

;; Parses the numbers after ':', or from character 3 without one, separated by spaces, commas or cursor-rights, each
;; into the parameter list (<ParseNumber>): <FileNameSector> the low bytes, <FileNameTrack> the high, and
;; <FirstStreamEnd> counts them. A fifth number is 30 SYNTAX ERROR.
;; Entry:
;;   FromY = from character Y (<Files::OpenDirect> comes here for "#n")
;; Out: FirstStreamEnd = the numbers, FileNameSector = their low bytes, FileNameTrack = their high
;; Errors: 30 = SYNTAX ERROR, too many numbers, through <Block::BadSyntax>
;; Also: BLKPAR (D4040)
BlockParameters = $E903

.endscope

.scope Commands continued
.scope BlockParameters

;; From character Y (<Files::OpenDirect> comes here for "#n"): a separator is skipped.
;; Also: BP05 (D4040)
FromY = $E910

;; Past a separator; at the string's end, returns.
;; Also: BP10 (D4040)
Skip = $E91F

;; A number, then the next; the fifth is a syntax error.
;; Also: BP20 (D4040)
Number = $E926

.endscope
.endscope

.scope Commands continued

;; Reads the decimal number at Y into the parameter list at X = <FirstStreamEnd>: <FileNameSector>,X the low byte and
;; <FileNameTrack>,X the high. Only its last three digits count, and any character from $30 to $3F is taken as a digit,
;; by its low four bits (so ':' counts as 10). <SecondStreamStart> = the place after it.
;; In: Y = the number's place in <CommandBuffer>
;; Out: X = the list's index, <FirstStreamEnd>; SecondStreamStart = the place after the number, Temporary3 = the
;;   high byte
;; Also: ASCHEX (D4040)
ParseNumber = $E935

.endscope

.scope Commands continued
.scope ParseNumber

;; Each digit, the earlier ones moved up through <Temporary>, <Temporary1> and <Temporary2>.
;; Also: AH10 (D4040)
Digit = $E93F

;; <SecondStreamStart> = Y; the digits times their place values are summed.
;; Also: AH20 (D4040)
Convert = $E95E

;; Each place, units first (X from $FF; the first INX gives 0, <PlaceValues> entry 0 is 1; <Temporary> holds the
;; last digit), then tens and hundreds.
;; Also: AH30 (D4040)
Place = $E964

;; Adds the place value once per unit of the digit, carrying into <Temporary3>.
;; Also: AH35 (D4040)
Add = $E96B

;; Into the parameter list at <FirstStreamEnd>.
;; Also: AH40 (D4040)
Store = $E978

.endscope
.endscope

.scope Commands continued

;; 1, 10, 100: the decimal places.
;; Also: DECTAB (D4040)
PlaceValues = $E986

;; B-F drive track sector: checks the block (<CheckBlock>), frees it in the drive's BAM in RAM (<Bam::MarkFree>),
;; then <Finish>. The BAM goes to the disk when it is next written.
;; Errors: 66 = ILLEGAL TRACK OR SECTOR, through <CheckBlock>
;; Also: BLKFRE (D4040)
BlockFree = $E989

;; B-A drive track sector: allocates a block in the drive's BAM in RAM. A free block is marked used and the command ends
;; well; a used one is 65, NO BLOCK, with the next free block after it in the message (the rest of its track, then the
;; following tracks to 35, the directory's included), not allocated, or track and sector 0 when none is left.
;; <PendingError> is used as a flag: nonzero once the block asked for was found used.
;; Errors: 65 = NO BLOCK, the block is in use, through <Errors::Abort>; 66 = ILLEGAL TRACK OR SECTOR, through
;;   <CheckBlock>; 71, DIR ERROR, for a track whose count does not match its bits (<Bam::LoadTrack>)
;; Also: BLKALC (D4040)
BlockAllocate = $E992

.endscope

.scope Commands continued
.scope BlockAllocate

;; The track's bits (<Bam::LoadTrack>), shifted down to the sector's.
;; Also: BA10 (D4040)
NextTrack = $E99C

;; The sector's bit into carry: set is free. A used one: the next sector, with <PendingError> set, and after the
;; track's last, sector 0 of the next track.
;; Also: BA20 (D4040)
Search = $E99F

;; None left: track 0, with sector 0.
;; Also: BA30 (D4040)
Taken = $E9C3

;; 65 NO BLOCK, with <Track> and <Sector>.
;; Also: BA35 (D4040)
NoBlock = $E9C5

;; A free block: the one asked for is allocated; another is reported.
;; Also: BA40 (D4040)
Free = $E9CA

.endscope
.endscope

.scope Commands continued

;; Checks the channel and the block (<CheckChannelBlock>), and reads it into the channel's buffer
;; (<Jobs::ReadTrackSector>).
;; Errors: 70, NO CHANNEL, 66, ILLEGAL TRACK OR SECTOR, and the errors of reading the block
;; Also: BLKRD2 (D4040)
FetchBlock = $E9D5

;; Returns the channel's byte at its pointer, without moving it.
;; Out: A = the byte, X = twice the active buffer's number, Y = <Channel>
;; Also: GETSIM (D4040)
PeekByte = $E9DB

;; Fetches the block (<FetchBlock>), then puts the block's first byte into <ChannelLastByte>, the last byte to read, and
;; makes the channel ready to talk and listen, its pointer at 0.
;; Out: Y = the channel
;; Errors: as <FetchBlock>'s
;; Also: BLKRD3 (D4040)
FetchCountedBlock = $E9E1

;; B-R channel drive track sector: reads the block, whose bytes are then read from byte 1 to the count in byte 0. Then
;; <Finish>.
;; Errors: as <FetchBlock>'s
;; Also: BLKRD (D4040)
BlockRead = $E9F5

;; U1 (the first entry of <UserCommandVectors>), U1:channel drive track sector: the parameters (<User> does not parse
;; them), the block, and all 256 bytes to read from byte 0, <ChannelLastByte> $FF. Then <Finish>.
;; Errors: as <FetchBlock>'s, and 30, SYNTAX ERROR, for too many numbers
;; Also: UBLKRD (D4040)
UserRead = $E9FE

;; B-W channel drive track sector: byte 0 = the channel's pointer less one (the last byte written, at least 1), the
;; block written, the channel's next byte made ready. Then <Finish>.
;;
;; Revision 1 makes the byte ready with Y as <Jobs::WriteTrackSector> leaves it, the buffer's number times 8 (from
;; <Jobs::SetHeader::ForBuffer>), not the channel, so the byte and the channel's status are stored at another channel's
;; place, or past the tables. Revision 2 loads Y with <Channel> first.
;; Errors: 70, NO CHANNEL, 66, ILLEGAL TRACK OR SECTOR, and the errors of writing the block
;; Also: BLKWT (D4040)
BlockWrite = $EA12

.endscope

.scope Commands continued
.scope BlockWrite

;; The count into byte 0; X, the buffer's place in <BufferPositions>, kept on the stack.
;; Also: BW10 (D4040)
SetCount = $EA20

;; The block written; then the channel's byte at its pointer, 1.
;; Also: BW20 (D4040)
Write = $EA2B

.endscope
.endscope

.scope Commands continued

;; U2 (the second entry of <UserCommandVectors>), U2:channel drive track sector: the parameters, then the buffer
;; written as it is. Then <Finish>.
;; Errors: 70, NO CHANNEL, 66, ILLEGAL TRACK OR SECTOR, 30, SYNTAX ERROR, and the errors of writing the block
;; Also: UBLKWT (D4040)
UserWrite = $EA38

;; B-E channel drive track sector: the block is read into the channel's buffer and called at its first byte; then
;; <Finish>.
;; Errors: as <FetchBlock>'s, and those of the code called
;; Also: BLKEXC (D4040)
BlockExecute = $EA44

.endscope

.scope Commands continued
.scope BlockExecute

;; <Temporary> = the buffer's address, page and low byte A.
;; Also: BE05 (D4040)
SetAddress = $EA49

;; JMP (<Temporary>), which the JSR before it makes a call.
;; Also: BE10 (D4040)
Call = $EA58

.endscope
.endscope

.scope Commands continued

;; B-P channel position: sets the channel's buffer pointer to the position and makes its byte ready to read. Then
;; <Finish>.
;; Errors: 70 = NO CHANNEL, through <FindBlockChannel>
;; Also: BLKPTR (D4040)
SetBufferPosition = $EA5B

;; Takes the next parameter (<NameIndex>, moved on) as a channel's secondary address: 2 to 13 with an open channel, else
;; 70 NO CHANNEL. <SecondaryAddress> and <JobNumber>, its buffer, are set.
;; Out: SecondaryAddress = the secondary address, Channel = its channel, JobNumber = A = its active buffer
;; Errors: 70 = NO CHANNEL, through <Fail>
;; Also: BUFTST (D4040)
FindBlockChannel = $EA70

.endscope

.scope Commands continued
.scope FindBlockChannel

;; 70 NO CHANNEL.
;; Also: BT15 (D4040)
NoChannel = $EA7E

;; <SecondaryAddress> set and the channel found.
;; Also: BT20 (D4040)
Valid = $EA83

.endscope
.endscope

.scope Commands continued

;; Finds the block command's channel (<FindBlockChannel>); falls into <CheckBlock>.
;; Errors: 70 = NO CHANNEL, through <FindBlockChannel>; as <CheckBlock>'s
;; Also: BKOTST (D4040)
CheckChannelBlock = $EA90

;; Reads the block's place from the parameters at <NameIndex>: <DriveNumber>, <Track> and <Sector>; the track and
;; sector are checked (<Jobs::CheckTrackSector>), then the drive's LED is lit.
;; Entry:
;;   CheckTrack = checks <Track> and <Sector> as they are (<BlockAllocate> comes here for each new track)
;; Out: Work0 = the track's count of sectors
;; Errors: 66 = ILLEGAL TRACK OR SECTOR, through <Jobs::CheckTrackSector>
;; Also: BLKTST (D4040)
CheckBlock = $EA93

.endscope

.scope Commands continued
.scope CheckBlock

;; The track and sector checked; <Work0> = the track's sectors; the LED.
;; Also: BT05 (D4040)
CheckTrack = $EAA6

.endscope
.endscope

.scope Relative continued

;; Works out where the current channel's record lies in its relative file: its block, and the side sector and entry that
;; list that block.
;;
;; The record's byte offset in the file's data (<FindOffset>) is divided by <BLOCK_DATA_SIZE>: the remainder, plus 2 for
;; the block's link, is the place in the block (<BlockOffset>). The quotient, the block's number in the file, is divided
;; by `POINTERS_PER_SIDE_SECTOR`, the blocks a side sector lists: the quotient is the side sector
;; (<SideSectorNumber>), and the remainder, doubled and added to <SIDE_SECTOR_POINTERS>, the place in it of the block's
;; track and sector (<SideSectorIndex>).
;; In: Channel = the channel, ChannelRecord = the record, ChannelRecordSize = its size, RecordOffset = the byte in it
;; Out: BlockOffset, SideSectorNumber, SideSectorIndex
;; Uses: A, X, Product, Accumulator, Temporary
;; Also: FNDREL (D4040)
FindRecord = $EAAE

;; Multiplies out where the current channel's record starts: (record - 1) x record size + <RecordOffset>, the byte's
;; offset in the file's data. Records 0 and 1 are both the first, offset 0.
;;
;; It is a shift-and-add multiplication: each bit of the record size, low first, adds the record number, doubled once
;; for each bit passed, to the product.
;; In: Channel = the channel, ChannelRecord = the record, ChannelRecordSize = its size, RecordOffset = the byte in it
;; Out: Product = the offset, three bytes
;; Uses: A, X, Accumulator, Temporary
;; Also: MULPLY (D4040)
FindOffset = $EACC

.endscope

.scope Relative continued
.scope FindOffset

;; Takes 1 from the record number, as the records count from 1.
;; Also: MUL25 (D4040)
CountFromZero = $EAE1

;; The record size into <Temporary>, the multiplier.
;; Also: MUL50 (D4040)
Multiply = $EAEC

;; Each bit of the size, low first: a 1 adds the shifted record number to <Product>.
;; Also: MUL100 (D4040)
NextBit = $EAF0

;; Doubles the record number for the next bit, until no bit of the size is left; then adds the byte in the record.
;; Also: MUL200 (D4040)
Double = $EAF7

;; Returns.
;; Also: MUL400 (D4040)
Done = $EB0D

.endscope
.endscope

.scope Relative continued

;; Divides <Product> by <BLOCK_DATA_SIZE>, the data bytes in a block: the quotient goes into <Product>, the remainder
;; into <Accumulator>+1.
;;
;; It loads the divisor and skips <DivideBy120>'s own load of 120 with a BIT, which is why <DivideBy120> must follow.
;; In: Product = the dividend, three bytes
;; Out: Product = the quotient, Accumulator+1 = the remainder
;; Uses: A, X, Accumulator, Temporary
;; Also: DIV254 (D4040)
DivideBy254 = $EB0E

;; Divides <Product> by `POINTERS_PER_SIDE_SECTOR`, the blocks a side sector lists, or by the 254 that <DivideBy254>
;; has already loaded: the quotient goes into <Product>, the remainder into <Accumulator>+1.
;;
;; Each pass moves the dividend's whole 256s (or, for 120, its 128s) into the quotient and adds back what they were
;; short of the divisor, 2 each (or 8), until under 256 is left; the divisor is then taken off once more if it fits.
;; The divisor's top bit tells the two apart: 254 has it, 120 does not.
;; In: Product = the dividend, three bytes
;; Out: Product = the quotient, Accumulator+1 = the remainder
;; Uses: A, X, Accumulator, Temporary
;; Also: DIV120 (D4040)
DivideBy120 = $EB11

.endscope

.scope Relative continued
.scope DivideBy120

;; Swaps <Product> with <Accumulator>+1 to +3: the dividend into the accumulator.
;; Also: DIV100 (D4040)
Swap = $EB17

;; Each step: the accumulator divided by 256...
;; Also: DIV150 (D4040)
NextStep = $EB27

;; ...a byte at a time, leaving the low byte in <Accumulator>; for 120, by 128, a bit more of it moved back.
;; Also: DIV200 (D4040)
ShiftDown = $EB29

;; Adds the step's quotient to <Product>, and makes it the leftover: times 2 for 254, times 8 for 120.
;; Also: DIV300 (D4040)
AddQuotient = $EB43

;; Adds the low byte back in.
;; Also: DIV400 (D4040)
AddRemainder = $EB50

;; Another step while what is left is 256 or more.
;; Also: DIV500 (D4040)
TestSize = $EB5F

;; Under 256 but not under the divisor: one more in <Product>, the divisor off the remainder.
;; Also: DIV600 (D4040)
SetRemainder = $EB76

;; Returns.
;; Also: DIV700 (D4040)
Done = $EB78

.endscope
.endscope

.scope Relative continued

;; Clears <Product>'s three bytes.
;; Out: A = 0, Product = 0
;; Keeps: X, Y
;; Also: ZERRES (D4040)
ClearProduct = $EB79

;; Multiplies <Accumulator>+1 to +3 by 4, by doubling twice.
;; Out: carry = the bit shifted out of the top byte
;; Keeps: X, Y
;; Also: ACCX4 (D4040)
Quadruple = $EB82

;; Multiplies <Accumulator>+1 to +3 by 2: clears carry, then rotates them left through it.
;; Out: carry = the bit shifted out of the top byte
;; Keeps: X, Y
;; Also: ACCX2 (D4040)
Double = $EB85

;; Rotates <Accumulator>+1 to +3 left through carry, as a 24-bit shift.
;; In: carry = the bit that enters the low byte
;; Out: carry = the bit shifted out of the top byte
;; Keeps: X, Y
;; Also: ACC200 (D4040)
RotateLeft = $EB86

;; Adds <Accumulator>+1 to +3 to <Product>, a byte at a time, as a 24-bit sum.
;; Out: carry = set when the sum overflows three bytes, X = 0
;; Uses: A
;; Keeps: Y
;; Also: ADDRES (D4040)
AddToProduct = $EB8D

.endscope

.scope Relative continued
.scope AddToProduct

;; Each byte, low first, X counting up from $FD to 0.
;; Also: ADD100 (D4040)
NextByte = $EB90

.endscope
.endscope

.scope Bam continued

;; Marks a block used in the BAM: its bit is cleared and its track's count of free blocks goes down by one. A block that
;; is used already is left alone.
;;
;; The count goes down by a subtract of 0 with carry clear: <FindBit>'s addition, which never passes 255, leaves carry
;; clear, and the BAM's bytes are stored without touching it. Unlike the 1541's, it keeps no count of the whole disk's
;; free blocks and reports no DISK FULL: <AllocateNext> does that when it finds no free block.
;; In: BamPointer = the drive's BAM, Track = the block's track, Sector = its sector
;; Out: zero = set when the block was used already and nothing was done, or when the track's count drops to 0;
;;   Temporary = the offset of the track's count,
;;   X = the sector's bit
;; Uses: A, Y
;; Also: USEDTS (D4040)
MarkUsed = $EB9A

.endscope

.scope Bam continued
.scope MarkUsed

;; Returns.
;; Also: USERTS (D4040)
Done = $EBAE

.endscope
.endscope

.scope Bam continued

;; Finds where a sector's bit is in the BAM, and whether the sector is free.
;;
;; The BAM in RAM (<Drive0Bam> or <Drive1Bam>, the block at track 18, sector 0) gives each track four bytes, from
;; the track times 4: the track's count of free sectors, then three bytes of bits, one a sector, set when the sector is
;; free. So the sector's byte is the track times 4, plus its sector divided by 8, plus 1.
;; In: BamPointer = the drive's BAM, Track = the track, Sector = the sector
;; Out: Y = the offset in the BAM of the byte with the sector's bit, X = the bit's number, Temporary = the offset of the
;;   track's count, A = the byte's value at that bit: zero = set when the sector is used, carry = clear
;; Also: FREUSE (D4040)
FindBit = $EBAF

.endscope


;; The eight single-bit masks, 1 to 128, by the bit's number. The BAM's routines test and flip a sector's bit with them,
;; so do the commands that mark blocks, and so the table is not in one family.
;; Also: BMASK (D4040)
BitMasks = $EBC9

.scope Files continued

;; Makes the current channel's other buffer the active one, and waits for that buffer's job.
;;
;; A channel's two buffers (<ChannelBuffer> and <ChannelSecondBuffer>) have bit 7 set on the one that is not active, so
;; flipping bit 7 of both swaps them. A file read or written block by block reads the next block, or writes the last, in
;; one buffer while the other is used. Unlike the 1541's, it never gets a second buffer or starts a read: the channel
;; must have two buffers already, and the caller starts the jobs.
;; In: Channel = the channel
;; Out: A = the job's result code (after a recovery that worked, the Y <Jobs::Wait> was called with), X = the buffer
;; Errors: the job's error, through <Jobs::Wait>
;; Also: DBLBUF (D4040)
SwapBuffers = $EBD1

.endscope

.scope Files continued
.scope SwapBuffers

;; The second buffer's bit flipped too.
;; Also: DBL1 (D4040)
FlipSecond = $EBD9

;; Waits for the buffer that is now active.
;; Also: DBL2 (D4040)
WaitForActive = $EBDF

.endscope
.endscope

.scope Files continued

;; Takes a byte for the internal write channel, secondary address 18, which the copy command writes its new file
;; through, and turns the current drive's LED on.
;; In: DataByte = the byte, DriveNumber = the drive
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Entry:
;;   ToChannel = takes the byte for <SecondaryAddress> as it is
;; Also: PIBYTE (D4040)
AcceptInternalByte = $EBE6

.endscope

.scope Files continued
.scope AcceptInternalByte

;; On to <AcceptByte>'s command or file path, by secondary address.
;; Also: PBYTE (D4040)
ToChannel = $EBEA

.endscope
.endscope

.scope Files continued

;; Takes the byte the bus has received for the current secondary address.
;;
;; The bytes of secondary address 15, the command channel, and those that follow an OPEN (whose secondary command,
;; $Fn, has bit 7 set), go into the command buffer: an OPEN's bytes are the file's name. The last of them (<MoreBytes>
;; 0, the byte sent with EOI) tells the main loop a command is waiting. Other bytes go into the file: a sequential
;; file's, a relative file's record or a direct channel's buffer.
;;
;; The command buffer takes bytes until its pointer reaches the limit, and drops the rest. In revision 1 the limit is
;; 41 bytes, so a longer command is cut short. Revision 2 takes <COMMAND_LENGTH_MAX> + 1 bytes, one more than the
;; parser accepts, so that the parser sees a command too long and reports error 32, LINE TOO LONG.
;; In: DataByte = the byte, SecondaryCommand = the secondary command as the bus received it, MoreBytes = 0 for the last
;;   byte
;; Errors: error 61, <ERROR_FILE_NOT_OPEN>, from <PutByte> when the channel has no buffer; the writers' errors
;; Uses: A, X, Y, Channel
;; Entry:
;;   ToFile = a file's byte, by type (<AcceptInternalByte> enters here)
;;   ToCommand = into the command buffer, unless it is full (<AcceptInternalByte> enters here)
;; Also: PUT (D4040)
AcceptByte = $EBF8

.endscope

.scope Files continued
.scope AcceptByte

;; A file's byte, by type: sequential, program and user files through <WriteByte>.
;; Also: L40 (D4040)
ToFile = $EC00

;; Relative: <Relative::WriteByte>.
;; Also: L41 (D4040)
NotSequential = $EC0A

;; Direct: stored, and the next byte made ready (<NextByte::RandomAtPointer>).
;; Also: L46 (D4040)
Direct = $EC0F

;; Into the command buffer, unless it is full.
;; Also: L42 (D4040)
ToCommand = $EC19

;; <MoreBytes> is not yet 0: more bytes are to come.
;; Also: L50 (D4040)
CheckEnd = $EC29

;; The last byte: <CommandWaiting> up, a command to run.
;; Also: L45 (D4040)
CommandReady = $EC2E

.endscope
.endscope

.scope Jobs continued

;; Tests job X once, retrying it or recovering from its error if it has one.
;;
;; A job's byte in <JobQueue> has bit 7 set while the controller works on it, and then holds its result: 1 for success,
;; 2 and up for an error (2 for error 20, READ ERROR, 3 for 21, and so on). A failed job is first queued again, as its
;; last job (<LastJobs>), until its count of tries (<ErrorCounts>) runs out. Then, unless <JobErrorReturn> asks for the
;; error back or <Retries> bit 7 forbids it, the drive's head is bumped to track 1 (<JOB_BUMP>) and the job tried again
;; up to <Retries> bits 0 to 5 times before the error is reported.
;; In: X = the job
;; Out: carry = set while the job is still running, or queued again; clear when it is done, A = the job's result code,
;;   except after a recovery that worked, when A is the caller's Y
;; Errors: the job's error, reported through <Errors::JobError>, which does not return; <JobErrorReturn> bit 7 set
;;   returns it in A instead, once the tries have run out
;; Keeps: X, Y
;; Also: TSTJOB (D4040)
Poll = $EC32

.endscope

.scope Jobs continued
.scope Poll

;; The tries have run out: unless <Retries> bit 7 says not to, bumps the head of the job's drive to track 1.
;; Also: RECOV (D4040)
Recover = $EC45

;; Waits for the bump, then takes the count of tries again from <Retries>.
;; Also: REC1 (D4040)
WaitForBump = $EC56

;; Runs the job again...
;; Also: REC2 (D4040)
Retry = $EC61

;; ...and waits for it: success ends the recovery, an error tries again until the count runs out.
;; Also: REC3 (D4040)
WaitForRetry = $EC67

;; Reports the job's error.
;; Also: REC4 (D4040)
GiveUp = $EC73

;; The job worked: Y back.
;; Also: REC5 (D4040)
Recovered = $EC76

;; Carry clear: done.
;; Also: OK (D4040)
Finished = $EC78

;; Queues the job again, as it was.
;; Also: AGAIN (D4040)
Again = $EC7A

;; Carry set: still running.
;; Also: NOTYET (D4040)
Busy = $EC80

.endscope
.endscope

.scope Jobs continued

;; Waits for job X to finish, recovering from its errors, and then clears <JobErrorReturn>.
;; In: X = the job
;; Out: A = the job's result code, except after a recovery that worked, when A is the caller's Y
;; Errors: as <Poll>'s: the job's error, reported through <Errors::JobError>, or returned in A when <JobErrorReturn>
;;   bit 7 asks
;; Keeps: X, Y
;; Also: WATJOB (D4040)
Wait = $EC82

;; Sets the active buffer's job header: the track and sector, and the disk ID the current drive's disk was read with.
;;
;; Each job has eight bytes in <JobHeaders>: the two ID bytes, the track and the sector, the checksum the controller
;; sets, and three unused. The controller checks the ID against the sector headers it reads, so a disk changed since it
;; was initialized is noticed.
;; In: Channel = the channel, Track = the block's track, Sector = its sector, DriveNumber = the drive
;; Out: X = twice the drive, Y = the job's offset in <JobHeaders>
;; Uses: A
;; Entry:
;;   ForBuffer = the same for the job of buffer A
;; Also: SETHDR (D4040)
SetHeader = $EC8F

.endscope

.scope Jobs continued
.scope SetHeader

;; The header of buffer A's job, eight bytes from <JobHeaders>.
;; Also: SETH (D4040)
ForBuffer = $EC92

.endscope
.endscope

.scope Files continued

;; Stores a byte in the active buffer at its pointer, and moves the pointer on.
;; In: A = the byte, Channel = the channel
;; Out: zero = set when the pointer wrapped to 0, the buffer being full, X = twice the buffer's number
;; Errors: error 61, <ERROR_FILE_NOT_OPEN>, when the channel has no active buffer
;; Keeps: Y
;; Entry:
;;   IntoBuffer = stores the byte on the stack into buffer A (<Relative::PutSideSectorByte> enters here)
;; Also: PUTBYT (D4040)
PutByte = $ECB1

.endscope

.scope Files continued
.scope PutByte

;; Stores the byte on the stack into buffer A, through its pointer in <BufferPositions>.
;; Also: PUTB1 (D4040)
IntoBuffer = $ECBD

.endscope
.endscope

.scope Commands continued

;; The I command: parses the drive number and initializes that drive, or, with none given, the last drive used and then
;; the other. It ends the command.
;; Errors: any a job's error gives
;; Also: INTDRV (D4040)
Initialize = $ECC5

.endscope

.scope Commands continued
.scope Initialize

;; Ends the command.
;; Also: ID20 (D4040)
Done = $ECDC

.endscope
.endscope

.scope Bam continued

;; Seeks the current drive's directory track, track 18, with the drive's BAM buffer, which reads the disk's ID into the
;; job's header.
;;
;; The BAM buffers are buffers 12 and 13 (<BAM_BUFFER> plus the drive), at <Drive0Bam> and <Drive1Bam>. A seek job
;; finds a sector header on its track and leaves that header's disk ID in the job's header.
;; In: DriveNumber = the drive
;; Out: JobNumber = the drive's BAM buffer, X = the same, Y = its job's offset in <JobHeaders>, Track = 18, Sector = 0
;; Errors: any a job's error gives
;; Also: INITSU (D4040)
ReadDiskId = $ECDF

;; Initializes the current drive: closes its channels, reads its disk's ID (<ReadDiskId>), reads the BAM, track 18,
;; sector 0, into the drive's BAM buffer, and keeps the ID in <DiskId>, so that later jobs' headers carry it.
;; In: DriveNumber = the drive
;; Errors: any a job's error gives
;; Also: INITDR (D4040)
InitializeDrive = $ECFA

.endscope

.scope Files continued

;; Reads a file's block into the active buffer and, when the file goes on, starts the read of its next block into the
;; channel's other buffer, which <SwapBuffers> later makes active. Relative files use it.
;; In: Channel = the channel, with two buffers, Track = the block's track, Sector = its sector
;; Out: Track = the link's track, Sector = its sector, the active buffer's pointer = 2, past the link
;; Errors: any a job's error gives
;; Also: STRDBL (D4040)
StartDoubleRead = $ED1D

.endscope

.scope Files continued
.scope StartDoubleRead

;; The other buffer: its header set to the link, and its read started; the first buffer active again.
;; Also: STR1 (D4040)
ReadNext = $ED35

.endscope
.endscope

.scope Files continued

;; Starts a read job on the active buffer, without waiting for it. Its header, the track and sector, is the caller's to
;; set already. The buffer's pointer is zeroed, and for a channel of a type below relative its block count goes up.
;; In: Channel = the channel
;; Out: X = the buffer
;; Errors: <Jobs::Start>'s error 66
;; Also: RDBUF (D4040)
ReadFileBlock = $ED41

;; Starts a write job on the active buffer, without waiting for it. Its header is the caller's to set already. The
;; buffer's pointer is zeroed and, for a channel of a type below relative, the channel's block count goes up: it becomes
;; the file's size in its directory entry.
;;
;; The job goes to the drive of the buffer's last job, which <GetBuffer> set to the drive the buffer was taken for.
;; In: Channel = the channel
;; Out: X = the buffer
;; Errors: <Jobs::Start>'s errors 66, and 73 for a write
;; Entry:
;;   Start = starts the job in A on the active buffer, with the same effects (<ReadFileBlock> enters here)
;; Also: WRTBUF (D4040)
WriteFileBlock = $ED45

.endscope

.scope Files continued
.scope WriteFileBlock

;; Starts job A on the active buffer, and zeroes its pointer.
;; Also: STRTIT (D4040)
Start = $ED47

;; X = the buffer.
;; Also: WRTC1 (D4040)
Done = $ED66

.endscope
.endscope

.scope Files continued

;; Finds the channel a secondary address reads: its number goes into <Channel>. Secondary address 15 reads the error
;; channel (16); addresses above 18 are taken modulo 16.
;;
;; Each secondary address's entry in <SecondaryChannels> holds its channel in bits 0 to 3, with bit 7 set for a write
;; channel and bit 6 for a relative file's channel, which is read and written; $FF is no channel.
;; In: SecondaryAddress = the secondary address
;; Out: X = the channel, or the address's index in <SecondaryChannels> when it has none, carry = set when the address
;;   has no read channel; clear, with <Channel> = the channel, when it has
;; Uses: A
;; Keeps: Y
;; Also: FNDRCH (D4040)
FindReadChannel = $ED69

.endscope

.scope Files continued
.scope FindReadChannel

;; Secondary address 15 reads the error channel.
;; Also: FNDC20 (D4040)
InRange = $ED71

;; The secondary address's entry in <SecondaryChannels>: bit 7 is clear for a read channel.
;; Also: FNDC25 (D4040)
Lookup = $ED77

;; Returns.
;; Also: FNDC30 (D4040)
Done = $ED83

.endscope
.endscope

.scope Files continued

;; Finds the channel a secondary address writes: bit 7 of its entry in <SecondaryChannels> marks a write channel, and
;; bit 6 a relative file's, which is written too; both bits set is no channel. Addresses above 18 are taken modulo 16.
;; In: SecondaryAddress = the secondary address
;; Out: X = the channel, or the address's index in <SecondaryChannels> when it has none, carry = set when the address
;;   has no write channel; clear, with <Channel> = the channel, when it has
;; Uses: A, Y
;; Also: FNDWCH (D4040)
FindWriteChannel = $ED84

.endscope

.scope Files continued
.scope FindWriteChannel

;; The secondary address's entry in <SecondaryChannels>, by its two top bits.
;; Also: FNDW13 (D4040)
Lookup = $ED8C

;; The channel is found: <Channel> = it, and carry is clear.
;; Also: FNDW10 (D4040)
Found = $ED95

;; Bit 7 clear: a write channel only if bit 6 is set.
;; Also: FNDW15 (D4040)
ReadOnly = $ED9D

;; Carry set: none.
;; Also: FNDW20 (D4040)
None = $ED9F

.endscope
.endscope

.scope Files continued

;; Gets the current channel's file type, and compares it with the relative type. <ChannelFileType> holds the type in
;; bits 1 to 3.
;; In: Channel = the channel
;; Out: A = the file type, X = the channel, zero = set for relative, carry = set for relative or above
;; Keeps: Y
;; Also: TYPFIL (D4040)
ChannelType = $EDA1

;; Gets the indexes the byte routines use: the active buffer's place in the pointer table, and the channel. The relative
;; files' routines use it too.
;; In: Channel = the channel
;; Out: X = twice the active buffer's number, Y = the channel
;; Uses: A
;; Also: GETPRE (D4040)
BufferIndexes = $EDAB

;; Takes the next byte of the active buffer, and moves its pointer on. In a file's last block, whose last byte's place
;; is known (<ChannelLastByte> not 0), the pointer goes to 0 after that byte, so the zero flag marks it as the buffer's
;; end does.
;; In: Channel = the channel
;; Out: A = the byte, zero = set when the pointer reached 0: the buffer's last byte, or the file's, X = twice the
;;   buffer's number, Y = the channel
;; Also: GETBYT (D4040)
GetByte = $EDB3

.endscope

.scope Files continued
.scope GetByte

;; Pointer on.
;; Also: GETB2 (D4040)
Next = $EDC9

;; Not the last block: zero is set when the pointer wraps.
;; Also: GETB1 (D4040)
NotLastBlock = $EDCD

.endscope
.endscope

.scope Files continued

;; Reads a sequential file's next byte.
;;
;; At a buffer's end, the other buffer, which holds the next block, becomes the active one, and the read of the block
;; after it is started in the buffer just emptied. With the file's last byte, the channel is marked to send it with EOI
;; (<CHANNEL_TALK_LAST>).
;; In: Channel = the channel, with two buffers
;; Out: A = the byte
;; Errors: any a read job's error gives
;; Also: RDBYT (D4040)
ReadByte = $EDD2

.endscope

.scope Files continued
.scope ReadByte

;; The buffer's end: in the last block, it is the file's.
;; Also: RD0 (D4040)
CheckLast = $EDD9

;; The channel's status, and the byte back.
;; Also: RD01 (D4040)
SetStatus = $EDE0

;; The other buffer: its link, and a read of the block after into this one.
;; Also: RD1 (D4040)
NextBlock = $EDE6

;; Returns.
;; Also: RD3 (D4040)
Done = $EE0D

;; A link track of 0: the link's sector is the last byte's place, <ChannelLastByte>.
;; Also: RD4 (D4040)
LastBlock = $EE0E

.endscope
.endscope

.scope Files continued

;; Writes a byte into a file. When the buffer fills, it goes out: a next block is allocated, linked and started writing,
;; and the channel goes on in its other buffer.
;; In: A = the byte, Channel = the channel, with two buffers
;; Errors: error 72, <ERROR_DISK_FULL>, when no block is free; any a job's error gives
;; Entry:
;;   NextBlock = allocates the next block, links the full buffer to it, starts its write and swaps to the other buffer,
;;     its header the new block and its pointer 2 (<Append> enters here)
;; Also: WRTBYT (D4040)
WriteByte = $EE19

.endscope

.scope Files continued
.scope WriteByte

;; Allocates the next block after the active buffer's, links the full buffer to it and starts its write, and swaps
;; to the other buffer, its pointer 2 (<Append> enters here).
;; Also: WRT0 (D4040)
NextBlock = $EE1F

.endscope
.endscope

.scope Files continued

;; Moves the active buffer's pointer on, and <BufferPointer> with it.
;; In: A = the amount, Channel = the channel
;; Out: A = the new pointer, X = twice the buffer's number, BufferPointer = the new place
;; Uses: Temporary
;; Keeps: Y
;; Also: INCPTR (D4040)
;; Also: INCPNT (D4040)
AdvancePointer = $EE42

;; Sets the current drive to the one the active buffer's last job was for: bit 0 of its <LastJobs> byte, as of every
;; job code.
;; In: Channel = the channel
;; Out: DriveNumber = the drive, A = the same, X = the buffer
;; Keeps: Y
;; Also: SETDRN (D4040)
SetDriveFromBuffer = $EE4F

;; Allocates a write channel: <GetReadChannel> with carry set.
;; In: A = the number of buffers wanted, 0 to 2, SecondaryAddress = the secondary address
;; Out: Channel = the channel, Y = the same
;; Errors: error 70, <ERROR_NO_CHANNEL>
;; Also: GETWCH (D4040)
GetWriteChannel = $EE5B

;; Frees the secondary address's old channel and gives it a new one, with the buffers asked for. <SecondaryChannels>
;; records it, with bit 7 set for a write channel, and the channel's buffers are taken, the rest of its two slots
;; emptied ($FF).
;; In: A = the number of buffers wanted, 0 to 2, SecondaryAddress = the secondary address, carry = set for a write
;;   channel, DriveNumber = the drive the buffers are for
;; Out: Channel = the channel, Y = the same
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free; the buffers taken are released
;; Entry:
;;   Allocate = carry set for a write channel (<GetWriteChannel> enters here)
;;   NoBuffer = releases the current channel's buffers and reports error 70 (<OpenReadChannel> and <OpenWriteChannel>
;;     come here when they have no buffer for the side sector)
;; Also: GETRCH (D4040)
GetReadChannel = $EE5E

.endscope

.scope Files continued
.scope GetReadChannel

;; Carry set for a write channel (<GetWriteChannel> enters here).
;; Also: GETR2 (D4040)
Allocate = $EE5F

;; A write channel: bit 7 set.
;; Also: GETR52 (D4040)
Write = $EE6F

;; The secondary address's entry in <SecondaryChannels> = the channel.
;; Also: GETR55 (D4040)
SetEntry = $EE71

;; Both buffer slots emptied.
;; Also: GETBF (D4040)
EmptySlots = $EE73

;; The first buffer, if wanted.
;; Also: GETR3 (D4040)
First = $EE7E

;; Releases the buffers and gives error 70, NO CHANNEL (<OpenReadChannel> and <OpenWriteChannel> come here without a
;; side-sector buffer).
;; Also: GBERR (D4040)
NoBuffer = $EE87

;; The first buffer is the channel's <ChannelBuffer>; the second, if wanted, <ChannelSecondBuffer>.
;; Also: GETR5 (D4040)
Second = $EE8F

;; Returns.
;; Also: GETR4 (D4040)
Done = $EE9E

.endscope
.endscope

.scope Files continued

;; Frees a secondary address's channel, except for 15's, which is never freed: its entry is cleared, its buffers
;; released and its bit set in <FreeChannels>.
;; In: SecondaryAddress = the secondary address
;; Uses: A, X, Y, Channel
;; Also: FRECHN (D4040)
FreeChannel = $EE9F

.endscope

.scope Files continued
.scope FreeChannel

;; Releases the channel, whether it was a read or a write channel.
;; Also: FRECO (D4040)
;; Also: FRERD (D4040)
;; Also: FREWRT (D4040)
Free = $EEA6

;; The channel's bit in <FreeChannels>: 1 shifted left by the channel.
;; Also: RELINX (D4040)
SetBit = $EEB9

;; Each place.
;; Also: REL15 (D4040)
Shift = $EEBD

;; Set: free.
;; Also: REL10 (D4040)
SetFree = $EEC3

;; Returns.
;; Also: FRE25 (D4040)
Done = $EEC9

.endscope
.endscope

.scope Files continued

;; Frees the current channel's buffers, its two data buffers and its side sector's, and empties their slots ($FF).
;; In: Channel = the channel
;; Uses: A, X, Y
;; Also: RELBUF (D4040)
ReleaseBuffers = $EECA

.endscope

.scope Files continued
.scope ReleaseBuffers

;; The second buffer.
;; Also: REL1 (D4040)
Second = $EEDB

;; The side sector's buffer, which only a relative file's channel has.
;; Also: REL2 (D4040)
SideSector = $EEEC

;; Returns.
;; Also: REL3 (D4040)
Done = $EEFD

.endscope
.endscope

.scope Files continued

;; Takes a free buffer: the highest-numbered whose bit in <BuffersInUse> is clear, which it sets. The buffer's job is
;; cleared and its last job given the current drive, so that the jobs <WriteFileBlock> starts on it go to that drive.
;;
;; <BuffersInUse> has a bit for each of 16 buffers, buffer n's at bit n of the 16-bit word. Buffers 12 to 15 (the BAMs,
;; the command buffer and the error buffer) are marked in use from the start, so only buffers 0 to 11 are given out.
;; The word is rotated with carry, a 17-bit ring, a bit at a time: 17 times when a buffer is found, which brings it back
;; round with that buffer's bit set, but only 16 times when none is, which leaves it one place short. With every bit
;; set, that puts the carry the routine was entered with into buffer 15's bit; a read channel's <GetReadChannel> enters
;; with carry clear, so buffer 15, the error channel's, is then marked free, and the next call takes it, though it is
;; no file buffer and has no page in <BufferPages>.
;;
;; Revision 2 first waits for the buffer's last job to finish: a buffer freed while its job was still running would
;; otherwise have that job's byte in <JobQueue> cleared under the controller.
;; In: DriveNumber = the drive
;; Out: A, X = the buffer's number, negative (A = $FF) when there is none
;; Keeps: Y
;; Also: GETBUF (D4040)
GetBuffer = $EEFE

.endscope

.scope Files continued
.scope GetBuffer

;; Each buffer's bit, from buffer 15 down, rotated out into carry.
;; Also: GETBU1 (D4040)
NextBit = $EF04

;; In use: the next.
;; Also: GETBU2 (D4040)
InUse = $EF11

;; The buffer found, if any: its job cleared, and its last job the current drive.
;; Also: GETBU4 (D4040)
Take = $EF14

;; A = the buffer.
;; Also: GETB5 (D4040)
Done = $EF27

;; Found: the buffer's bit set, from carry, and the ring rotated the rest of the way round.
;; Also: GETBU3 (D4040)
Mark = $EF29

.endscope
.endscope

.scope Files continued

;; Marks a buffer free in <BuffersInUse>, by rotating its 16 bits and carry once round, 17 places, and clearing the
;; buffer's bit on the way.
;; In: A = the buffer's number, in bits 0 to 3; the rest are ignored
;; Out: X = $FF
;; Uses: A, Y
;; Also: FREBUF (D4040)
FreeBuffer = $EF34

.endscope

.scope Files continued
.scope FreeBuffer

;; Rotates the ring a place: after the buffer's number plus 1 places, its bit is in carry, and is cleared.
;; Also: FREB1 (D4040)
Loop = $EF3A

;; The count.
;; Also: FREB2 (D4040)
Next = $EF44

.endscope
.endscope

.scope Files continued

;; Frees the channels of secondary addresses 14 down to 1. Nothing in this DOS calls it.
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Also: CLRCHN (D4040)
FreeAllChannels = $EF48

.endscope

.scope Files continued
.scope FreeAllChannels

;; Each one.
;; Also: CLRC1 (D4040)
Loop = $EF4C

.endscope
.endscope

.scope Files continued

;; Frees every channel, of secondary addresses 14 down to 0, whose active buffer's last job was for the current drive:
;; the channels of a drive being initialized.
;; In: DriveNumber = the drive
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Also: CLDCHN (D4040)
FreeDriveChannels = $EF54

.endscope

.scope Files continued
.scope FreeDriveChannels

;; Each secondary address with a channel.
;; Also: CLSD (D4040)
Next = $EF58

;; The next.
;; Also: CLD2 (D4040)
Skip = $EF74

.endscope
.endscope

.scope Files continued

;; Finds the first free channel in <FreeChannels>, where bit n is set while channel n is free, and marks it used.
;; Out: A = the channel, Y = the same
;; Errors: error 70, <ERROR_NO_CHANNEL>, when all are used
;; Keeps: X
;; Also: FNDLNX (D4040)
AllocateChannel = $EF79

.endscope

.scope Files continued
.scope AllocateChannel

;; Each bit.
;; Also: FND10 (D4040)
Loop = $EF7D

;; Marked used.
;; Also: FND30 (D4040)
Found = $EF8B

.endscope
.endscope

.scope Files continued

;; Takes the next byte of a secondary address's read channel, with the current drive's LED on. The copy command reads
;; its source files with it.
;; In: SecondaryAddress = the secondary address
;; Out: A = the byte, X = the channel
;; Errors: as <NextByte>'s
;; Also: GBYTE (D4040)
ReadChannelByte = $EF95

;; Makes the current channel's next byte ready for the bus to send: <ChannelByte> gets it and <ChannelStatus> says it is
;; ready.
;;
;; The DOS works a byte ahead: the bus sends the byte already in <ChannelByte> and then asks for the next. A relative
;; file's comes from its record, the error channel's from the message, a directory listing's from the listing, and a
;; file's from its block, or the direct channel's buffer. After the last byte, sent with EOI, only a direct channel goes
;; on, from its buffer's byte 1: the pointer wraps to 0 and is stepped before the next read, so byte 0 is skipped.
;; In: Channel = the channel, SecondaryAddress = the secondary address
;; Errors: any a read job's error gives
;; Entry:
;;   NextRandom = moves a direct channel's pointer on, then takes the byte (the block commands enter here)
;;   RandomAtPointer = takes the byte at a direct channel's pointer, and marks it the last at the channel's last byte
;;     (<AcceptByte> and the block commands enter here)
;;   ErrorEnd = the message's last byte went: the pointer goes back before the message, so that a RETURN comes next
;;   ErrorReady = marks the error channel ready to talk the byte in <DataByte> (the memory-read command enters here)
;; Also: GET (D4040)
NextByte = $EFA3

.endscope

.scope Files continued
.scope NextByte

;; Not relative: secondary address 15 is the error channel.
;; Also: GET00 (D4040)
NotRelative = $EFAD

;; The last byte went with EOI: the channel is marked not ready.
;; Also: GET0 (D4040)
NotReady = $EFC7

;; Not after EOI: secondary address 0, a load, is the listing or the file; others by type.
;; Also: GET1 (D4040)
More = $EFCC

;; By type: below relative, a file read a block at a time; above it, the direct channel.
;; Also: GET2 (D4040)
ByType = $EFD0

;; A direct channel's next byte; after the last the pointer wraps to 0, then steps to byte 1 before the read. Only
;; the direct type (7) gets here: a user file (type 3) takes <Sequential>.
;; Also: RNDGET (D4040)
RandomByte = $EFD7

;; The pointer on, then the byte (the block commands enter here).
;; Also: RNGET1 (D4040)
NextRandom = $EFE5

;; The byte at the pointer (<AcceptByte> and the block commands enter here)...
;; Also: RNGET2 (D4040)
RandomAtPointer = $EFE7

;; ...goes into <ChannelByte>, and the channel is marked ready, with EOI at <ChannelLastByte>.
;; Also: RNGET4 (D4040)
StoreRandom = $EFE9

;; Returns.
;; Also: RNGET3 (D4040)
RandomDone = $EFF8

;; A sequential file's byte, through <ReadByte>.
;; Also: SEQGET (D4040)
Sequential = $EFF9

;; The byte in A goes into <ChannelByte>.
;; Also: GET3 (D4040)
Store = $EFFC

;; With the directory listing active, the listing's next byte.
;; Also: GET6 (D4040)
Load = $F001

;; The error channel: after the message's last byte comes a RETURN with EOI, and the message is reset to 00, OK, its
;; pointer at its first byte, which comes after the RETURN.
;; Also: GETERC (D4040)
ErrorChannel = $F00C

;; The message's next byte.
;; Also: GE10 (D4040)
ErrorByte = $F02B

;; The message's last byte went: the pointer goes back before <ErrorBuffer>, so a RETURN comes next.
;; Also: GE15 (D4040)
ErrorEnd = $F032

;; The channel is marked ready to talk (the memory-read command enters here).
;; Also: GE20 (D4040)
ErrorReady = $F03B

;; The error channel's <ChannelStatus> and <ChannelByte>.
;; Also: GE30 (D4040)
SetError = $F03D

.endscope
.endscope

.scope Files continued

;; Moves to the file's next block when the active buffer links to one: the pointer is set to the buffer's last byte,
;; and <ReadByte> takes it, which swaps to the next block and starts the read of the one after.
;; In: Channel = the channel, with two buffers
;; Out: zero = set when there is no next block, A = 0 then; otherwise A = the buffer's last byte, and zero says nothing
;; Errors: any a read job's error gives
;; Also: NXTBUF (D4040)
FollowLink = $F044

.endscope

.scope Files continued
.scope FollowLink

;; Returns.
;; Also: NXTB1 (D4040)
Done = $F056

.endscope
.endscope

.scope Jobs continued

;; Reads <Track> and <Sector> of the current drive into the buffer of <JobNumber>, and waits for it.
;; In: JobNumber = the job, Track = the block's track, Sector = its sector, DriveNumber = the drive
;; Out: A = the job's result code (after a recovery that worked, the Y <Jobs::Wait> was called with), X = the job,
;;   JobCommand = the command
;; Errors: <Start>'s error 66, and the job's error, as <Wait>'s
;; Also: DRTRD (D4040)
ReadTrackSector = $F057

;; Writes the buffer of <JobNumber> to <Track> and <Sector> of the current drive, and waits for it.
;; In: JobNumber = the job, Track = the block's track, Sector = its sector, DriveNumber = the drive
;; Out: A = the job's result code (after a recovery that worked, the Y <Jobs::Wait> was called with), X = the job,
;;   JobCommand = the command
;; Errors: <Start>'s errors 66 and 73, and the job's error, as <Wait>'s
;; Entry:
;;   Start = runs the job in A for the current drive, with its header set, and waits (<ReadTrackSector> enters here)
;; Also: DRTWRT (D4040)
WriteTrackSector = $F05B

.endscope

.scope Jobs continued
.scope WriteTrackSector

;; The job for <DriveNumber>, its header set, run and waited for.
;; Also: DRT (D4040)
Start = $F05D

.endscope
.endscope

.scope Files continued

;; Opens the internal read channel, secondary address 17, on <Track> and <Sector> as a sequential file, and sets its
;; pointer to 2, past the first block's link. The directory search, the freeing of a chain, the copy command and the
;; others that read a chain of blocks use it.
;; In: Track = the first block's track, Sector = its sector, DriveNumber = the drive
;; Errors: as <OpenReadChannel>'s
;; Also: OPNIRD (D4040)
OpenInternalRead = $F06C

;; Opens the internal write channel, secondary address 18, which the copy command writes its new file through.
;; In: Track = the first block's track, Sector = its sector, DriveNumber = the drive, FileType = the type
;; Errors: as <OpenWriteChannel>'s
;; Also: OPNIWR (D4040)
OpenInternalWrite = $F07C

.endscope

.scope Directory continued

;; Adds a block to the directory: allocates the next free block on the directory track, three sectors on from the
;; current one, links the current one to it and writes it, then clears the buffer for the new block, whose link is 0 and
;; $FF: a last block, used to its end.
;; In: SecondaryAddress = the directory channel's secondary address, whose channel it finds again and whose active
;;   buffer holds the directory's last block
;; Out: Track = the new block's track, Sector = its sector, the buffer's pointer = 2
;; Errors: error 72, <ERROR_DISK_FULL>, when the directory track has no free block; error 71, <ERROR_DIRECTORY>,
;;   when its count says it has one but no bit agrees; any a job's error gives
;; Also: NXDRBK (D4040)
NewBlock = $F083

.endscope

.scope Directory continued
.scope NewBlock

;; Zeros to the buffer's end, and then the link: 0 and $FF.
;; Also: NXDB1 (D4040)
Clear = $F0B4

.endscope
.endscope

.scope Files continued

;; Sets the active buffer's pointer, and <BufferPointer> with it.
;; In: A = the pointer, Channel = the channel
;; Out: A = the pointer, X = twice the buffer's number, BufferPointer = the buffer's place
;; Uses: Temporary
;; Keeps: Y
;; Also: SETPNT (D4040)
SetPointer = $F0C1

;; Frees the internal read and write channels, secondary addresses 17 and 18. Every command ends with it.
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Also: FREICH (D4040)
FreeInternalChannels = $F0D3

;; Sets <BufferPointer> to the active buffer's place.
;; In: Channel = the channel
;; Out: A = its low byte, the buffer's pointer, X = twice the buffer's number
;; Keeps: Y
;; Entry:
;;   OfBuffer = the same for the buffer in A (the side sectors' routines enter here)
;; Also: GETPNT (D4040)
GetPointer = $F0E1

.endscope

.scope Files continued
.scope GetPointer

;; The pointer of the buffer in A: <BufferPointer> gets its place and its page.
;; Also: SETDIR (D4040)
;; Also: GP1 (D4040)
OfBuffer = $F0E4

.endscope
.endscope

.scope Files continued

;; Reads a byte of the active buffer, without moving its pointer.
;; In: A = the byte's place in the buffer, Channel = the channel
;; Out: A = the byte, X = the buffer, Y = 0
;; Uses: Temporary+2, Temporary+3
;; Also: DRDBYT (D4040)
PeekByte = $F0EF

.endscope


;; Each buffer's page, by its number: buffers 0 to 11 for files and channels, at $1100 to $1300, $2000 to $2300,
;; $3000 to $3300 and $4000, the RAM the DOS shares with the controller; 12 and 13 the BAMs of drives 0 and 1
;; (<Drive0Bam>, <Drive1Bam>); and 14 the command buffer (<CommandBuffer>). Buffer 15, the error channel's, is
;; <ErrorBuffer>, in the command buffer's page, and has no entry.
;; Also: BUFIND (D4040)
BufferPages = $F0FF

.scope Jobs continued

;; Starts job X's command <JobCommand> on the drive of that job's last job: sets the command's drive bit from it, and
;; falls into <Start>.
;; In: X = the job, JobCommand = the command
;; Errors: as <Start>'s
;; Also: SETLJB (D4040)
StartOnLastDrive = $F10E

;; Starts a job: checks its header and queues its command, without waiting for it.
;;
;; The header's track must be 1 to 35, and its sector below the track's count (<SectorsOnTrack>). A write's disk must
;; also be of this DOS's format: the format byte of the drive's BAM (its byte 2) must be <FormatType>, or 0, none read
;; yet. <JobCommand> holds the header's sector while it is checked. Bit 0 of every job code is the drive.
;; In: A = the command, with its drive bit, X = the job
;; Out: JobNumber = the job, X = the same, JobCommand = the command
;; Errors: error 66, <ERROR_ILLEGAL_TRACK_SECTOR>, for a bad header; error 73, <ERROR_DOS_VERSION>, for a write to
;;   a disk of another format. Neither returns.
;; Keeps: Y
;; Also: SETJOB (D4040)
Start = $F116

.endscope

.scope Jobs continued
.scope Start

;; A = drive 1's format byte.
;; Also: SJB2 (D4040)
SecondDriveVersion = $F140

;; A format byte of 0 (no BAM read yet) passes; any other must be <FormatType>.
;; Also: SJB3 (D4040)
CheckVersion = $F143

;; The sector must be below the track's sector count; past it, this falls into <TrackSectorError>.
;; Also: SJB4 (D4040)
CheckSector = $F14A

.endscope
.endscope

.scope Jobs continued

;; Reports error 66, ILLEGAL TRACK OR SECTOR, for the job's header, which goes into <Track> and <Sector> for the
;; message. It ends in <Errors::Abort>, which does not return.
;; In: JobNumber = the job
;; Errors: error 66, <ERROR_ILLEGAL_TRACK_SECTOR>
;; Entry:
;;   Report = reports error 66 with <Track> and <Sector> as they are
;; Also: TSERR (D4040)
TrackSectorError = $F155

.endscope

.scope Jobs continued
.scope TrackSectorError

;; Reports 66 with <Track> and <Sector> as they are; <CheckTrackSector> branches here.
;; Also: TSER1 (D4040)
Report = $F158

.endscope
.endscope

.scope Jobs continued

;; Sets <Track> and <Sector> to the header of <JobNumber>'s job.
;; In: JobNumber = the job
;; Out: Track = its header's track, Sector = its sector, A = the sector, X = the job's offset in <JobHeaders>
;; Keeps: Y
;; Also: HED2TS (D4040)
LoadTrackSector = $F15D

;; Checks <Track>, 1 to 35, and <Sector>, below the track's sector count, and returns if they are good.
;; In: Track = the block's track, Sector = its sector
;; Errors: error 66, <ERROR_ILLEGAL_TRACK_SECTOR>, which does not return
;; Uses: A, X
;; Keeps: Y
;; Also: TSCHK (D4040)
CheckTrackSector = $F16E

;; Reports error 73, DOS VERSION (the disk's format is not this DOS's), for the job's header. The NEW command without
;; an ID and the duplicate command jump here too, for a disk whose BAM is of another format. It ends in
;; <Errors::Abort>, which does not return.
;; In: JobNumber = the job
;; Errors: error 73, <ERROR_DOS_VERSION>
;; Also: VNERR (D4040)
VersionError = $F180

;; Queues a job: the tail of <Start>, reached by a branch with the command on the stack. The job's count of tries
;; (<ErrorCounts>) is set from <Retries>, and the command goes into <JobCommand>, into <JobQueue>, where the controller
;; finds it and starts it, and into <LastJobs>, from which it is tried again.
;; In: JobNumber = the job, the stack = the command
;; Out: X = the job, A = the command
;; Keeps: Y
;; Entry:
;;   WithDrive = starts command A, which already has its drive bit, for job X, and waits for it
;;   Repeat = starts <JobCommand> again for job X, after a caller has set a new header, and waits for it
;; Also: SJB1 (D4040)
Queue = $F188

.endscope

.scope Jobs continued
.scope Queue

;; Starts command A, which already has its drive bit, for job X, and waits.
;; Also: DOIT (D4040)
WithDrive = $F19D

;; Starts <JobCommand> for job X, and waits.
;; Also: DOIT2 (D4040)
Repeat = $F1A0

.endscope
.endscope

.scope Directory continued

;; Writes the directory entry of the file being opened for writing, in the first free slot or, when there is none, in a
;; new block: its type, first track and sector and name, and for a relative file its side sector and record size. The
;; file name table and the channel then hold the entry's place.
;;
;; The OPEN's search of the directory, through the internal read channel (secondary address 17), noted the first free
;; slot it passed (<FreeEntrySector>, <FreeEntryIndex>). When that search was on the file's drive, the slot is used, or
;; the search goes on for one; on the other drive, the directory is searched from its start. A relative file's entry is
;; closed (bit 7 of its type, <Directory::ENTRY_CLOSED>) from the start; the others are closed when the file is
;; (<CloseEntry>).
;; In: Track = the file's first track, Sector = its first sector, FileType = its type, FileNameDrive = its drive in bit
;;   0, FileNameStart = its name's place in the command buffer, Channel = its channel, SecondaryAddress = its secondary
;;   address, SideSectorTrack = a relative file's side sector's track, SideSectorSector = its sector, RecordSize = its
;;   record size
;; Out: FileNameTrack = the file's first track, FileNameSector = its first sector, ChannelEntry = the entry's place,
;;   FileNameEntry = the entry's place (its offset's top three bits and its block's sector), FileNameDrive = the type
;;   times 2 and the drive, DriveNumber = the drive, X = the channel
;; Errors: error 72, <ERROR_DISK_FULL>, or 71, <ERROR_DIRECTORY>, from <NewBlock>; any a job's error gives
;; Keeps: Channel, SecondaryAddress
;; Also: ADDFIL (D4040)
AddEntry = $F1A9

.endscope

.scope Directory continued
.scope AddEntry

;; The search was on this drive: its first free slot, its block read in if need be.
;; Also: AF08 (D4040)
SameDrive = $F1D9

;; No free slot noted: the search goes on for one (<FreeEntryIndex> 1 asks for a free slot).
;; Also: AF10 (D4040)
SearchOn = $F1EA

;; None: a new block, its first slot.
;; Also: AF15 (D4040)
AddBlock = $F1F4

;; The entry at <FreeEntryIndex>: its type, closed for a relative file.
;; Also: AF20 (D4040)
WriteEntry = $F201

;; The type, the first block, and the name, padded to 16 characters (<Commands::CopyName>, which leaves
;; <BufferPointer> at the name).
;; Also: AF25 (D4040)
StoreType = $F210

;; The rest of the entry cleared, from the name's end to the block count, 11 bytes; a relative file's side sector
;; and record size then set.
;; Also: AF30 (D4040)
ClearRest = $F232

;; The block written; the secondary address and channel back; the entry's place and the file's type and drive.
;; Also: AF50 (D4040)
WriteSector = $F252

.endscope
.endscope

.scope Files continued

;; OPEN, for a secondary address other than 15: takes the name sent, looks it up in the directory and opens a channel
;; for it, by the mode and type the name gives, then ends the command (<Commands::Finish>).
;;
;; The name is in the command buffer, as <AcceptByte> took it: "[@][drive:]name[,type[,mode]]", or for a relative file
;; "name,L,size", the size a byte. "*" with secondary address 0 loads the last program loaded or saved (not one saved
;; with "@"), or with none yet the first program on drive 0; "$" lists the directory (secondary address 0) or reads it
;; as a file (others); "#" opens a direct channel (<OpenDirect>). Secondary addresses 0 and 1, LOAD and SAVE, read and
;; write, of a program file unless the name says otherwise; the others read unless the name gives a mode: W writes, A
;; appends, M modifies (reads a file that was never closed). A file to write must not exist, unless the name starts with
;; "@", which replaces it; one never closed is deleted first, though the blocks it holds are not given back.
;; In: SecondaryAddress = the secondary address, CommandBuffer = the name, as sent, CommandPointer = its end
;; Errors: error 30, <ERROR_SYNTAX>, for a comma before the colon; error 33, <ERROR_INVALID_NAME>, for a
;;   pattern to write; error 50, <ERROR_RECORD_NOT_PRESENT>, for a record size that differs; error 60,
;;   <ERROR_FILE_OPEN>, for a file not closed, to read; error 62, <ERROR_FILE_NOT_FOUND>, for a file to read that is
;;   not there; error 63, <ERROR_FILE_EXISTS>; error 64, <ERROR_FILE_TYPE_MISMATCH>; and any the directory search,
;;   the drives' initialization or the channel's opening gives
;; Also: OPEN (D4040)
Open = $F279

.endscope

.scope Files continued
.scope Open

;; "*" loads the last program: <LastProgramTrack> holds its track times 2 and its drive.
;; Also: OP02 (D4040)
LastProgram = $F294

;; The channel's type and drive, A; Y is the channel, as <OpenReadChannel> leaves it (the X loaded here goes
;; unused). The command ends.
;; Also: ENDRD (D4040)
SetType = $F2AD

;; "$": a load lists the directory, another secondary address reads it as a sequential file.
;; Also: OP021 (D4040)
NotLastProgram = $F2B5

;; The directory track's blocks, from the BAM's, as a sequential file.
;; Also: OP04 (D4040)
DirectoryAsFile = $F2C1

;; "#": a direct channel.
;; Also: OP041 (D4040)
NotDirectory = $F2D6

;; "*" with no last program: the first program on drive 0, which is initialized.
;; Also: OP0415 (D4040)
NoLastProgram = $F2DD

;; The name: from the drive's digit before a colon, or from the start without one.
;; Also: OP042 (D4040)
ParseName = $F2EC

;; A colon: no comma may come before it.
;; Also: OP049 (D4040)
HasColon = $F2F5

;; Error 30, SYNTAX ERROR.
;; Also: OP05 (D4040)
SyntaxError = $F2F8

;; The name starts at the place before the colon, its drive's digit, or at the colon itself, the first character.
;; Also: OP10 (D4040)
BeforeColon = $F2FD

;; Counts the parts the commas divide (name, type, mode), takes the name's drive, and looks it up; then the type and
;; mode, or a relative file's record size, from the parts after the name.
;; Also: OP20 (D4040)
SetName = $F301

;; Secondary addresses 0 and 1, LOAD and SAVE, read and write, of a program file unless a type was given.
;; Also: OP40 (D4040)
SetMode = $F336

;; No type given: the type of the file found, or sequential for a new one.
;; Also: OP45 (D4040)
DefaultType = $F34A

;; Write, or read (append and modify read first).
;; Also: OP50 (D4040)
ByMode = $F360

;; A relative file: the byte after "L," is its record size. A file not there yet is created: written.
;; Also: OP60 (D4040)
SetRecordSize = $F36A

;; Writing: a pattern in the name (bit 7 of <FileNameTrack>) is refused, unless replacing.
;; Also: OP75 (D4040)
ForWrite = $F381

;; A file of the name that was never closed: its entry is deleted, and the file written anew.
;; Also: OP77 (D4040)
NotPattern = $F389

;; A file not there is written.
;; Also: OP80 (D4040)
CheckExists = $F395

;; There, or a pattern: "@" replaces it; otherwise error 63, FILE EXISTS, or 33 for a pattern.
;; Also: OP81 (D4040)
Exists = $F39F

;; Error 33, SYNTAX ERROR (invalid name).
;; Also: OP815 (D4040)
PatternName = $F3AE

;; "@": replaces a file of the same type, not relative. A write channel is opened on a new chain, and the old entry
;; is marked as being replaced (bit 5 of its type) with the new chain's first block in its bytes 26 and 27 past its
;; type (<Directory::ENTRY_REPLACEMENT>; 28 and 29 of the entry), until <Directory::CloseEntry> swaps the chains
;; when the file is closed.
;; Also: OP82 (D4040)
Replace = $F3B3

;; Reading: the file must be there...
;; Also: OP90 (D4040)
ForRead = $F3F9

;; ...or it is error 62, FILE NOT FOUND.
;; Also: OP95 (D4040)
NotFound = $F400

;; ...and closed, except to modify; otherwise error 60, WRITE FILE OPEN.
;; Also: OP100 (D4040)
Found = $F405

;; The type must be the one asked for.
;; Also: OP110 (D4040)
CheckType = $F417

;; Error 64, FILE TYPE MISMATCH.
;; Also: OP115 (D4040)
TypeMismatch = $F420

;; To append, not to a relative file: the entry is marked not closed (its closed and replace bits cleared) and
;; written back, as the file is being written again.
;; Also: OP120 (D4040)
TypeMatches = $F425

;; The file opened to read; to append, read to its end and turned into a write channel.
;; Also: OP125 (D4040)
ReadIt = $F44B

.endscope
.endscope

.scope Files continued

;; Opens a read channel on the file the search found: the side sector and record size from its directory entry, and
;; the entry's place for the channel. A record size given that differs from the entry's is an error.
;; In: BufferPointer = the entry, SecondStreamStart = the name's place in the file name tables, RecordSize = the size
;;   asked, 0 for none, FileType = the type, SecondaryAddress = the secondary address
;; Out: SideSectorTrack = the entry's side sector's track, SideSectorSector = its sector, RecordSize = its record size,
;;   Track = the link's track, Sector = its sector, Y = the channel
;; Errors: error 50, <ERROR_RECORD_NOT_PRESENT>, when the record size differs; as <OpenReadChannel>'s
;; Also: OPREAD (D4040)
OpenRead = $F45B

.endscope

.scope Files continued
.scope OpenRead

;; The channel on the file's first block, and the entry's place for it.
;; Also: OP130 (D4040)
OpenChannel = $F47E

.endscope
.endscope

.scope Files continued

;; Opens a write channel on the drive of the name, and adds its directory entry; it falls into its `Finish`, which
;; <Open> enters too.
;; In: FileNameDrive = the drive in bit 0, FileType = the type, RecordSize = a relative file's record size,
;;   SecondaryAddress = the secondary address, FileNameStart = the name's place
;; Errors: as <OpenWriteChannel>'s and <Directory::AddEntry>'s
;; Entry:
;;   Finish = a LOAD or SAVE (secondary address 0 or 1) keeps the file's first block, for "*" to load the last program,
;;     and the command ends (<Open> enters here); a SAVE with "@" comes here with the internal read secondary address,
;;     so it isn't kept
;; Also: OPWRIT (D4040)
OpenWrite = $F49B

.endscope

.scope Files continued
.scope OpenWrite

;; A LOAD or SAVE keeps the file's first block in <LastProgramTrack> (its track times 2, and its drive) and
;; <LastProgramSector>, for "*"; the command ends (<Open> enters here).
;; Also: OPFIN (D4040)
Finish = $F4A7

;; On to the command's end.
;; Also: OPF1 (D4040)
Done = $F4BC

.endscope
.endscope

.scope Files continued

;; Reads one part of the name, after its first, as a mode letter (R, W, A, M, in <FileModes>) or a file type letter
;; (D, S, P, U, L, in <OpenTypeLetters>), and sets the mode or the type when it is one. Only the part's first letter
;; counts: "SEQ" is S.
;; In: X = the part's place in the file name tables
;; Out: Files::Mode, FileType = set when the letter is one, Y = the type, or $FF when the letter is no type
;; Keeps: X
;; Also: CKTM (D4040)
ParseTypeAndMode = $F4BF

.endscope

.scope Files continued
.scope ParseTypeAndMode

;; Each mode letter.
;; Also: CKM1 (D4040)
Mode = $F4C7

;; Then the types.
;; Also: CKM2 (D4040)
NoMode = $F4D2

;; Each type letter.
;; Also: CKT1 (D4040)
Type = $F4D4

;; Returns.
;; Also: CKT2 (D4040)
Done = $F4DE

.endscope
.endscope

.scope Files continued

;; Prepares to append to a file opened to read: reads on to its end, then turns the channel into a write channel at the
;; file's end, in a new block if the last is full.
;;
;; The bytes are read through <Commands::GetInternalByte::AnyChannel>, which sets the channel's end flag
;; (<RELATIVE_LAST_RECORD> in <ChannelFileType>) with the last. The last block's link then gives the last byte's place.
;; In: Channel = the channel, SecondaryAddress = its secondary address
;; Errors: any a job's error gives; error 72, <ERROR_DISK_FULL>, when a new block is needed and none is free
;; Also: APPEND (D4040)
Append = $F4DF

.endscope

.scope Files continued
.scope Append

;; The pointer past the last byte; <ChannelStatus> ready to listen, <SecondaryChannels> marked for writing.
;; Also: AP30 (D4040)
SetEnd = $F4F7

.endscope
.endscope

.scope Files continued

;; Opens the directory for a LOAD, secondary address 0: parses the pattern ("$", "$0" or "$:name", with "=type") and
;; starts the listing, a BASIC program the PET lists, leaving its first byte ready.
;;
;; "$" alone lists every file on the last drive used and then the other; "$0" or "$1" every file on that drive, which
;; is initialized first; a name lists the files that match it.
;; In: CommandBuffer = the command, CommandLength = its length
;; Errors: those of searching the directory, of initializing the drive, and of the listing (<Directory::StartListing>)
;; Also: LOADIR (D4040)
LoadDirectory = $F509

.endscope

.scope Files continued
.scope LoadDirectory

;; Two characters: "$" and a drive's digit, or a one-letter name.
;; Also: LD01 (D4040)
TwoOrMore = $F52B

;; A drive alone: the pattern "*" on that drive, which is initialized.
;; Also: LD02 (D4040)
AllFiles = $F536

;; A name, after a colon or not.
;; Also: LD03 (D4040)
ByName = $F554

;; The name is parsed into the file name tables, from the drive's digit before the colon, or after the "$"; then
;; the type to list, and the drives.
;; Also: LD05 (D4040)
SetName = $F55E

;; The drives to search, the header line, the first match.
;; Also: LD10 (D4040)
Search = $F56C

;; The listing started, its first byte ready to talk; the channel a program file's, on the drive; the command buffer
;; emptied.
;; Also: LD20 (D4040)
Listing = $F575

.endscope
.endscope

.scope Files continued

;; CLOSE: closes a secondary address's channel.
;;
;; Secondary address 0 ends the directory listing and frees its channel and the internal channels; 1 closes its channel
;; and frees the internal channels; neither ends a command. 15 closes every channel, 14 down to 0, and 2 to 14 their
;; own; both then end the command (<Commands::Finish>), which sets the error channel's message to OK unless an error
;; is waiting.
;; In: SecondaryAddress = the secondary address
;; Errors: any closing a channel gives
;; Also: CLOSE (D4040)
Close = $F58D

.endscope

.scope Files continued
.scope Close

;; The internal channels.
;; Also: CLS05 (D4040)
FreeInternal = $F599

;; Not secondary address 0: 15 closes every channel; others their own, and 1 the internal ones too.
;; Also: CLS10 (D4040)
NotLoad = $F59C

;; Secondary address 15: 14 down to 0, each closed.
;; Also: CLSALL (D4040)
CommandChannel = $F5AC

;; The next.
;; Also: CLS20 (D4040)
Next = $F5B0

.endscope
.endscope

.scope Files continued

;; Closes a secondary address's channel by its type, and frees it. A direct channel writes its drive's BAM; a relative
;; file counts its blocks and closes its directory entry; a channel written writes its last block, closes its directory
;; entry and writes the BAM. A channel only read is just freed.
;; In: SecondaryAddress = the secondary address
;; Errors: any a job's error gives; those of <Directory::CloseEntry> and <Bam::WriteForChannel>
;; Also: CLSCHN (D4040)
CloseChannel = $F5BA

.endscope

.scope Files continued
.scope CloseChannel

;; The channel, by type.
;; Also: CLSC28 (D4040)
Open = $F5C3

;; The BAM is written out, through <Bam::WriteForChannel>.
;; Also: CLSC30 (D4040)
WriteBam = $F5DD

;; The channel is then freed.
;; Also: CLSC31 (D4040)
Free = $F5E0

;; A relative file: its record written if changed, its last side sector found, and the block count worked out:
;; 120 for each full side sector, the entries of the last, and the side sectors' own blocks. Its entry is closed;
;; the BAM is not written.
;; Also: CLSREL (D4040)
RelativeFile = $F5E3

.endscope
.endscope

.scope Files continued

;; Writes a file's last block, and waits for it.
;;
;; A file with nothing written gets a RETURN. When the active buffer is empty (its pointer 2, just after
;; <WriteByte::NextBlock> moved on), the other buffer, the previous block, becomes the last: its link is rewritten as 0
;; and $FF and it is written again, the block count taken down by one first, as the write counts it again. The block
;; allocated for the empty buffer stays marked used in the BAM, though no file holds it. Otherwise the last block's link
;; is 0, with the last byte's place.
;; In: Channel = the channel, with two buffers
;; Errors: any a job's error gives
;; Also: CLSWRT (D4040)
CloseWrite = $F612

.endscope

.scope Files continued
.scope CloseWrite

;; The buffer's pointer: 2 is an empty buffer.
;; Also: CLSW10 (D4040)
NotEmpty = $F626

;; One block fewer.
;; Also: CLSW15 (D4040)
CountDown = $F638

;; The last byte's place = the pointer - 1 (with an empty buffer, 0 - 1 = $FF: the previous block is full).
;; Also: CLSW20 (D4040)
SetLast = $F63C

.endscope
.endscope

.scope Bam continued

;; Writes the BAM of the drive that the active buffer's last job used, after checking each track's count of free
;; sectors against its bits, and waits for it.
;;
;; The BAM is the drive's BAM buffer (12 or 13), whose job header still names track 18, sector 0 from
;; <ReadDiskId>; the write is refused, error 73, if the BAM's format byte is not this DOS's (<Jobs::Start>).
;; In: Channel = the channel
;; Out: Track = 18, Sector = 0, for an error's message
;; Errors: error 71, <ERROR_DIRECTORY>, when a track's count and bits disagree (<CheckTrackCount>); <Jobs::Start>'s
;;   error 73; any a job's error gives
;; Uses: A, X, Y, Temporary..Temporary+5
;; Entry:
;;   ForDrive = writes the BAM of drive A, in bit 0 (the validate command enters here)
;; Also: MAPOUT (D4040)
WriteForChannel = $F655

.endscope

.scope Bam continued
.scope WriteForChannel

;; The BAM of drive A, from track 1.
;; Also: MO10 (D4040)
ForDrive = $F65C

;; Each track's four bytes, its count and bits, checked (<CheckTrackCount>).
;; Also: MAPCHK (D4040)
CheckTrack = $F671

.endscope
.endscope

.scope Directory continued

;; Closes a written file's directory entry: reads its block into the channel's active buffer, sets its closed bit and
;; block count, and writes the block back, waiting for it.
;;
;; The entry is found from the channel's <ChannelEntry>: its block's sector, and its place in the block. A replace (the
;; entry's <ENTRY_REPLACING> bit) instead puts the new chain's first block, from <ENTRY_REPLACEMENT>, in the entry, and
;; frees the old chain (<Bam::FreeChain>), which writes the BAM. The type byte keeps only the type and the closed bit,
;; so a locked file appended to or replaced loses its lock (`ENTRY_LOCKED`).
;; In: Channel = the channel, SecondaryAddress = its secondary address
;; Out: WriteChannel = the channel, SecondaryAddress = as it was, Channel, X = the secondary address's write channel,
;;   as <Files::FindWriteChannel> finds it again
;; Errors: error 67, <ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR>, when a replaced file has no new chain; any a job's
;;   error gives; those of <Bam::FreeChain>
;; Also: CLSDIR (D4040)
CloseEntry = $F6A4

.endscope

.scope Directory continued
.scope CloseEntry

;; The new chain's first block into the entry, the replacement's bytes cleared, and the old chain freed.
;; Also: CLSD4 (D4040)
Swap = $F707

;; Not a replace: the type, with the closed bit set.
;; Also: CLSD5 (D4040)
NotReplace = $F722

;; The block count, the block written and waited for, the secondary address and its channel back.
;; Also: CLSD6 (D4040)
SetBlocks = $F72A

.endscope
.endscope

.scope Files continued

;; Opens a read channel with two buffers on <Track> and <Sector>, of file type <FileType>: the first block is read and
;; the read of the second started. A sequential file's first byte is made ready to talk; a relative file also gets
;; read-write access, its record size, a third buffer with its first side sector, and its first record.
;; In: Track = the first block's track, Sector = its sector, FileType = the type, DriveNumber = the drive,
;;   SecondaryAddress = the secondary address, RecordSize = a relative file's record size, SideSectorTrack = its side
;;   sector's track, SideSectorSector = its sector
;; Out: Channel = the channel, Y = the same for a sequential file
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free; any a job's error gives
;; Entry:
;;   FirstRecord = sets the first record up, and <Track> and <Sector> to the active buffer's block
;;     (<OpenWriteChannel> enters here for a new relative file)
;; Also: OPNRCH (D4040)
OpenReadChannel = $F747

.endscope

.scope Files continued
.scope OpenReadChannel

;; (A one-block file: <ChannelLastByte> = the link's sector, the last byte's place.) Then by type.
;; Also: OR10 (D4040)
NotLast = $F764

;; The side-sector buffer, and the first side sector read into it.
;; Also: OR20 (D4040)
SideSector = $F780

;; The next record is 2, the first record is set up, and <Track> and <Sector> are the active buffer's block
;; (<OpenWriteChannel> enters here for a new relative file).
;; Also: OROW (D4040)
FirstRecord = $F797

;; The first byte into <ChannelByte>, ready to talk.
;; Also: OR30 (D4040)
Sequential = $F7A8

.endscope
.endscope

.scope Files continued

;; Readies a new channel's two buffers: both get the current drive as their last job's drive, and both pointers 2, past
;; the link; the second is made the inactive one, its job marked done (its <JobQueue> byte is the drive, 0 or 1, a
;; result below 2) so that the first swap to it does not wait. The channel's block count and last byte are cleared.
;; In: Channel = the channel, with two buffers, DriveNumber = the drive
;; Out: X = the channel, A = 0
;; Uses: Y
;; Also: INTPNT (D4040)
SetDriveOfBuffers = $F7B4

;; Opens a write channel with two buffers on the first free block (<Bam::AllocateFirst>), ready to listen.
;;
;; A relative file is created whole: its channel gets read-write access, its record size and a third buffer, and its
;; first side sector is built and written (linking nothing, last byte 17, number 0, the record size, its own track and
;; sector as the first of the side sectors, and the first data block as its first entry). The first data block, filled
;; with empty records, is written, and the first record set up. Revision 2 then writes the BAM, so that the two blocks
;; are marked used on the disk too: closing a relative file does not write it, so in revision 1 they were marked used
;; only in memory until another command wrote the BAM.
;; In: FileType = the type, DriveNumber = the drive, SecondaryAddress = the secondary address, RecordSize = a relative
;;   file's record size
;; Out: Channel = the channel, Track = the first block's track, Sector = its sector
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free; error 72, <ERROR_DISK_FULL>; any a job's
;;   error gives, and for a relative file in revision 2 <Bam::WriteForChannel>'s
;; Also: OPNWCH (D4040)
OpenWriteChannel = $F7E6

.endscope

.scope Files continued
.scope OpenWriteChannel

;; Read-write (bit 6 of its <SecondaryChannels> entry, bit 7 cleared), its record size, a side-sector buffer.
;; Also: OW10 (D4040)
RelativeFile = $F808

;; The side sector: a block after the first data block, its header (link, last byte, number, record size, its own
;; place), the first data block's place; written. Then the first block of empty records, written.
;; Also: OW20 (D4040)
SideSector = $F821

.endscope
.endscope

.scope Relative continued

;; Puts a byte into the channel's side-sector buffer at its pointer, through <Files::PutByte::IntoBuffer>. The opening
;; of a relative file uses it, as do the side sectors' own routines.
;; In: A = the byte, Channel = the channel
;; Out: zero = set when the pointer wrapped to 0, X = twice the buffer's number
;; Keeps: Y
;; Also: PUTSS (D4040)
PutSideSectorByte = $F898

.endscope

.scope Files continued

;; Sets or clears the flag bits in A in the channel's <ChannelFileType>: carry set sets them, carry clear clears them.
;; Nothing calls it. It falls into <SetFlag> when carry is set.
;; In: A = the bits, carry = set to set them, clear to clear them, Channel = the channel
;; Uses: A, X
;; Also: SCFLG (D4040)
SetOrClearFlag = $F8A0

;; Sets bits A in the current channel's <ChannelFileType>, whose top bits are the channel's flags
;; (<RELATIVE_LAST_RECORD>, <RELATIVE_READING>, <RELATIVE_OVERFLOW>) above its type and drive.
;;
;; A byte that comes out 0 falls into <ClearFlag> instead of branching to its end, which stores the same 0.
;; In: A = the bits, Channel = the channel
;; Out: A = the new byte, X = the channel
;; Keeps: Y
;; Also: SETFLG (D4040)
SetFlag = $F8A2

;; Clears bits A in the current channel's <ChannelFileType>.
;; In: A = the bits, Channel = the channel
;; Out: A = the new byte, X = the channel
;; Keeps: Y
;; Entry:
;;   Store = stores A as the channel's file type (<SetFlag> ends here)
;; Also: CLRFLG (D4040)
ClearFlag = $F8A8

.endscope

.scope Files continued
.scope ClearFlag

;; Stores A as the channel's file type (<SetFlag> ends here).
;; Also: CLRF10 (D4040)
Store = $F8AE

.endscope
.endscope

.scope Files continued

;; Tests bits A of the current channel's <ChannelFileType>.
;; In: A = the bits, Channel = the channel
;; Out: A = the file type ANDed with them, zero = set when they are all clear, X = the channel
;; Keeps: Y
;; Also: TSTFLG (D4040)
TestFlag = $F8B1

;; Tests whether the active buffer's last job was a write.
;; In: Channel = the channel
;; Out: zero = set for a write, carry = set for a write or a later job code, X = the buffer
;; Uses: A
;; Keeps: Y
;; Also: TSTWRT (D4040)
TestWriteJob = $F8B6

;; Looks for a channel, of secondary addresses 0 to 15, that has the directory entry found open: the same drive, and
;; the same place in the directory (<ChannelEntry>). The scratch command uses it, so as not to delete an open file.
;; In: EntryFound = the entry's place in the file name tables
;; Out: carry = clear when a channel has it, with Y = the channel, set when none has it
;; Uses: A, X, Y, Temporary+1, Temporary+2
;; Also: TSTCHN (D4040)
TestEntryOpen = $F8C2

.endscope

.scope Files continued
.scope TestEntryOpen

;; Each secondary address with a channel.
;; Also: TSTC20 (D4040)
Next = $F8C4

;; Not it: the next.
;; Also: TSTC30 (D4040)
Skip = $F8CC

;; None: carry set.
;; Also: TSTRTS (D4040)
NotOpen = $F8D3

;; The channel's drive and its entry's place against the entry's.
;; Also: TSTC40 (D4040)
Compare = $F8D4

.endscope
.endscope

.scope Files continued

;; Writes the active buffer back to its block if it is dirty, and waits for the write to finish. A clean buffer is left
;; alone.
;; In: Channel = the channel
;; Errors: any a job's error gives
;; Also: SCRUB (D4040)
Flush = $F8F4

.endscope

.scope Files continued
.scope Flush

;; Clean, or written.
;; Also: SCR1 (D4040)
Clean = $F8FF

.endscope
.endscope

.scope Relative continued

;; Puts <Track> and <Sector> in the active buffer as its link, its first two bytes, and marks the buffer dirty
;; (<MarkDirty>).
;; In: Track = the track the link names, Sector = the sector, Channel = the channel
;; Out: Y = 1, X = the buffer's slot in <ChannelBuffer>
;; Also: SETLNK (D4040)
SetLink = $F900

;; Reads the active buffer's link into <Track> and <Sector>, leaving the buffer's pointer alone.
;; In: Channel = the channel
;; Out: Track = the link's track, Sector = its sector, A = the sector, BufferPointer = the buffer's start, Y = 1, X =
;;   twice the buffer's number
;; Also: GETLNK (D4040)
GetLink = $F90F

;; Makes the active buffer the file's last block: its link's track 0, and its sector <ChannelNextRecord> less 1, the
;; place of its last byte in use.
;; In: Channel = the channel
;; Out: BufferPointer = the buffer's start, Y = 1
;; Uses: A, X
;; Also: NULLNK (D4040)
EndLink = $F91C

;; Points <BufferPointer> at the start of the active buffer.
;; In: Channel = the channel
;; Out: BufferPointer = the buffer's start, A = 0, Y = 0, X = twice the buffer's number
;; Also: SET00 (D4040)
PointAtBuffer = $F92E

.endscope

.scope Files continued

;; Finds the read channel for <SecondaryAddress> (<FindReadChannel>), without looking at whether it found one, and falls
;; into <GetBufferBlock>.
;; In: SecondaryAddress = the channel's secondary address
;; Out: as <GetBufferBlock>'s, Channel = the channel
;; Also: CURBLK (D4040)
GetChannelBlock = $F93E

;; Reads the block the active buffer holds, from its job header, into <Track> and <Sector>.
;; In: Channel = the channel
;; Out: Track = the block's track, Sector = its sector, A = the sector, JobNumber = the buffer's number, Y = its job's
;;   offset in <JobHeaders>, X = the channel
;; Also: GETHDR (D4040)
GetBufferBlock = $F941

;; Starts writing the active buffer to the block at <Track> and <Sector> of the current drive, through
;; <StartBlockJob>; the caller waits (<Jobs::Wait>).
;; In: Track = the block's track, Sector = its sector, DriveNumber = the drive, Channel = the channel
;; Errors: as <StartBlockJob>'s
;; Also: WRTAB (D4040)
WriteBlock = $F955

;; Starts reading the block at <Track> and <Sector> of the current drive into the active buffer, through
;; <StartBlockJob>; the caller waits (<Jobs::Wait>).
;; In: Track = the block's track, Sector = its sector, DriveNumber = the drive, Channel = the channel
;; Errors: as <StartBlockJob>'s
;; Also: RDAB (D4040)
ReadBlock = $F95C

;; Starts writing the active buffer out to the block its header names, whether or not it is dirty (<Flush> tests that
;; first), and clears its dirty bit (<StartBlockJob::ClearDirty>); the caller waits (<Jobs::Wait>).
;;
;; After it comes a read of the active buffer from its header the same way, which nothing reaches: the branch before
;; it is always taken.
;; In: Channel = the channel
;; Errors: as <StartBlockJob>'s
;; Also: WRTOUT (D4040)
WriteBuffer = $F963

.endscope

.scope Files continued
.scope WriteBuffer

;; Not reached: would read the active buffer again from its block.
;; Also: RDIN (D4040)
ReadAgain = $F96A

.endscope
.endscope

.scope Relative continued

;; Starts writing the channel's side-sector buffer to the block its header names; the caller waits (<Jobs::Wait>). It
;; branches to <ReadSideSector::SetCommand>, which takes the command from A.
;; In: Channel = the channel
;; Errors: as <Files::StartBlockJob>'s
;; Also: WRTSS (D4040)
WriteSideSector = $F971

;; Starts reading the channel's side-sector buffer from the block its header names; the caller waits (<Jobs::Wait>).
;; In: Channel = the channel
;; Errors: as <Files::StartBlockJob>'s
;; Entry:
;;   SetCommand = starts job A on the channel's side-sector buffer (<WriteSideSector> branches here)
;; Also: RDSS (D4040)
ReadSideSector = $F978

.endscope

.scope Relative continued
.scope ReadSideSector

;; Puts the command in A in <JobCommand>, takes the channel's side-sector buffer into X and, if the channel has one,
;; starts the job (<Files::StartBlockJob::Start>). A channel with none has $FF, which is negative, so the branch is
;; not taken and the routine falls on into <Files::StartBlockJob>, which starts the job on the active buffer
;; instead, with its header set to <Track> and <Sector>.
;; Also: RDS5 (D4040)
SetCommand = $F97A

.endscope
.endscope

.scope Files continued

;; Starts job <JobCommand> on the active buffer at <Track> and <Sector> of the current drive, without waiting: sets the
;; buffer's header, notes the drive in its <LastJobs> entry...
;; In: JobCommand = the job, Track = the block's track, Sector = its sector, DriveNumber = the drive, Channel = the
;;   channel
;; Errors: <Jobs::Start>'s errors 66 and 73
;; Entry:
;;   ClearDirty = ...clears the active buffer's dirty bit and starts the job on its block as its header names it
;;   Start = ...and starts the job on buffer X, with the drive of its last job (<Jobs::StartOnLastDrive>)
;; Also: SJ10 (D4040)
StartBlockJob = $F984

.endscope

.scope Files continued
.scope StartBlockJob

;; ...clears the buffer's dirty bit (<MarkClean>) and takes its number into X...
;; Also: SJ20 (D4040)
ClearDirty = $F990

;; ...and starts the job on buffer X, with the drive of its last job.
;; Also: SJ30 (D4040)
Start = $F997

.endscope
.endscope

.scope Files continued

;; Reads the active buffer's link into <Track> and <Sector> through its pointer, which is left at 2, past the link.
;; In: Channel = the channel
;; Out: Track = the link's track, Sector = its sector, A = the sector, X = twice the buffer's number, Y = the channel
;; Also: RDLNK (D4040)
ReadLink = $F99A

.endscope

.scope Relative continued

;; Copies A bytes from the start of buffer Y to the start of buffer X, the last first. A count of 1 to 129 copies that
;; many bytes; 0 and 130 to 255 copy one, as the loop ends on `bpl`. Its one caller copies 16, a side sector's header
;; and its table of side sectors.
;; In: A = the count, Y = the source buffer's number, X = the destination's
;; Out: Y = $FF for a count of 1 to 129; count - 2 for the others
;; Uses: A, Temporary..Temporary+3
;; Keeps: X
;; Also: B0TOB0 (D4040)
CopyBuffer = $F9AA

.endscope

.scope Relative continued
.scope CopyBuffer

;; Each byte, last first.
;; Also: B02 (D4040)
NextByte = $F9BE

.endscope
.endscope

.scope Relative continued

;; Fills buffer A with zeros.
;; In: A = the buffer's number
;; Out: A = 0, Y = 0
;; Uses: Temporary, Temporary+1
;; Keeps: X
;; Also: CLRBUF (D4040)
ClearBuffer = $F9C6

.endscope

.scope Relative continued
.scope ClearBuffer

;; Each of the 256 bytes.
;; Also: CB10 (D4040)
NextByte = $F9D1

.endscope
.endscope

.scope Relative continued

;; Points <BufferPointer> at the start of the channel's side-sector buffer and reads the side sector's own number from
;; it (its byte 2).
;; In: Channel = the channel
;; Out: A = the number of the side sector in the buffer, BufferPointer = the buffer's start, X = the buffer, Y = 2
;; Also: SSSET (D4040)
GetSideSectorNumber = $F9D7

;; Points <BufferPointer> at byte A of the channel's side-sector buffer.
;; In: A = the offset, Channel = the channel
;; Out: BufferPointer = the buffer's start plus A, X = the buffer's number
;; Keeps: Y
;; Also: SSDIR (D4040)
PointAtSideSector = $F9E1

;; Points <BufferPointer>, and the side-sector buffer's own pointer (<BufferPositions>), at byte A of the buffer.
;; In: A = the offset, Channel = the channel
;; Out: BufferPointer = the buffer's start plus A, BufferPositions = the same, the buffer's pointer, A = the offset, X =
;;   twice the buffer's number
;; Keeps: Y
;; Also: SETSSP (D4040)
SetSideSectorPointer = $F9EE

;; Puts the side sector <SideSectorNumber> in its buffer, reading it if it exists and is not there, and points at entry
;; <SideSectorIndex>. Past the file's end it points at the file's last entry instead (<SeekEnd>).
;; In: SideSectorNumber, SideSectorIndex = the side sector and the entry wanted, Channel = the channel
;; Out: overflow = clear when the entry exists and is pointed at, set when it is past the file's end
;; Errors: 67, <ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR>, when the side sectors' links do not make sense (<SeekEnd>); any a
;;   job's error gives
;; Also: SSPOS (D4040)
PositionSideSector = $F9FD

.endscope

.scope Relative continued
.scope PositionSideSector

;; Past the end: points at the last entry (<SeekEnd>), overflow set.
;; Also: SSP10 (D4040)
OutOfRange = $FA10

;; In the file: the pointer at <SideSectorIndex>, overflow clear.
;; Also: SSP20 (D4040)
InRange = $FA17

.endscope
.endscope

.scope Relative continued

;; Reads a side sector into buffer A and waits. Its track and sector are at (<BufferPointer>),Y, and it is on the drive
;; of the channel in X.
;; In: A = the buffer's number, X = the channel, BufferPointer = the table of blocks, Y = the offset in it of the side
;;   sector's track and sector
;; Out: JobNumber = the buffer, X = the same, DriveNumber = the channel's drive, Track = the side sector's track, Sector
;;   = its sector
;; Errors: <Jobs::Start>'s error 66; any a job's error gives
;; Also: IBRD (D4040)
ReadLinkedSideSector = $FA20

.endscope

.scope Relative continued
.scope ReadLinkedSideSector

;; Not reached: would write buffer A to the side sector's block the same way.
;; Also: IBWT (D4040)
WriteJob = $FA26

;; The command, with the drive from the channel's file type, into <JobCommand>, and the track and sector into the
;; buffer's header; then <Jobs::Queue::Repeat> starts the job and waits.
;; Also: IBOP (D4040)
StartJob = $FA2A

.endscope
.endscope

.scope Relative continued

;; Gets the side-sector buffer's pointer, with <BufferPointer> there (<Files::GetPointer::OfBuffer>).
;; In: Channel = the channel
;; Out: A = the pointer's low byte, BufferPointer = its place, X = twice the buffer's number
;; Keeps: Y
;; Also: GSSPNT (D4040)
GetSideSectorPointer = $FA4A

;; Counts a relative file's blocks: the body of the loop adds `POINTERS_PER_SIDE_SECTOR` for each full side sector.
;; Callers enter after it, at Start.
;; In: X = the number of full side sectors, Temporary1 = the count so far, Temporary2 = its high byte, Temporary3 =
;;   twice the entries of the last side sector, Temporary4 = the side sectors' own blocks
;; Out: Temporary1 = the count, Temporary2 = its high byte
;; Entry:
;;   Start = adds 120 for each of X side sectors, half of <Temporary3> (the entries) and <Temporary4> (the side
;;     sectors' blocks): a file's block count. Falls into <AddToCount>. (<Files::CloseChannel> enters here, as do
;;     the relative files' routines.)
;; Also: SCAL1 (D4040)
CountBlocks = $FA51

.endscope

.scope Relative continued
.scope CountBlocks

;; Where callers enter: counts X down, adding 120 for each, then the entries and the side sectors' blocks.
;; Also: SSCALC (D4040)
Start = $FA56

.endscope
.endscope

.scope Relative continued

;; Adds A to the two-byte count in <Temporary1> and <Temporary2>.
;; In: A = the amount
;; Out: Temporary1 = the count plus A, Temporary2 = its high byte
;; Keeps: X, Y
;; Also: ADDT12 (D4040)
AddToCount = $FA61

.endscope

.scope Relative continued
.scope AddToCount

;; Returns.
;; Also: ADDRTS (D4040)
Done = $FA6A

.endscope
.endscope

.scope Relative continued

;; Tests whether entry <SideSectorIndex> of side sector <SideSectorNumber> is in the buffer and used.
;;
;; The three exits are: negative and overflow clear, the entry is in the buffer and used; negative clear and overflow
;; set, that side sector exists but is not in the buffer; negative set, past the end, with overflow clear when the side
;; sector is in the buffer and set when there is no such side sector.
;; In: SideSectorNumber, SideSectorIndex = the entry, Channel = the channel
;; Out: negative = set when the entry is past the file's end, overflow = set when the side sector is not in the buffer
;; Also: SSTEST (D4040)
TestSideSector = $FA6B

.endscope

.scope Relative continued
.scope TestSideSector

;; In the buffer, but the entry is empty: past the end.
;; Also: ST10 (D4040)
PastEnd = $FA7C

;; Another side sector: looks for its block in the buffer's table of side sectors, from byte 4. Leaves
;; <BufferPointer> at the table and Y = twice the number, ready for <ReadLinkedSideSector>.
;; Also: ST20 (D4040)
NotLoaded = $FA80

;; The number is 6 or more, or the table has no block for it: past the end.
;; Also: ST30 (D4040)
NoSuchSideSector = $FA90

;; It exists, but is not in the buffer.
;; Also: ST40 (D4040)
Exists = $FA94

.endscope
.endscope

.scope Files continued

;; Gets the active buffer of the current channel: <ChannelBuffer>'s byte if its top bit is clear, else
;; <ChannelSecondBuffer>'s, with the dirty bit taken off.
;;
;; A buffer's byte holds its number in bits 0 to 3, bit 6 set when it is dirty (changed since it was read) and bit 7
;; set while it is the inactive one; $FF is no buffer.
;; In: Channel = the channel
;; Out: A = the buffer's number, negative = set if it has none, X = the channel
;; Keeps: Y
;; Also: GETACT (D4040)
GetActiveBuffer = $FA98

.endscope

.scope Files continued
.scope GetActiveBuffer

;; Takes the dirty bit off.
;; Also: GA1 (D4040)
StripDirty = $FAA0

.endscope
.endscope

.scope Files continued

;; As <GetActiveBuffer>, and notes where the buffer's byte is, for writing it back, and its dirty bit.
;; In: Channel = the channel
;; Out: A = the buffer's number, ActiveBufferSlot = the index of its byte from <ChannelBuffer> (the channel, or the
;;   channel plus 8 for <ChannelSecondBuffer>), Temporary1 = the byte, negative = its bit 7, overflow = its bit 6, the
;;   dirty bit, X = the channel
;; Keeps: Y
;; Also: GAFLGS (D4040)
GetActiveBufferState = $FAA3

.endscope

.scope Files continued
.scope GetActiveBufferState

;; The channel's first buffer, or its second when the first is inactive.
;; Also: GA2 (D4040)
ForChannel = $FAA5

;; The buffer's number, with negative and overflow from the byte's top bits.
;; Also: GA3 (D4040)
TestFlags = $FAB5

.endscope
.endscope

.scope Relative continued

;; Moves the channel to its next record. The record number goes up, and if the record starts in the next block the
;; buffers move on (<NextBuffer>). The record's first byte goes into <DataByte>, <ChannelNextRecord> is put past the
;; record and its last byte is found (<FindRecordEnd>). At the file's end it sets the last-record flag and gives a
;; carriage return.
;;
;; It clears <RELATIVE_READING>, which nothing in this DOS tests, and <RELATIVE_OVERFLOW>.
;; Entry:
;;   CheckEnd = with A the next record's place and carry set if it is in the next block (<SeekRecord> enters here)
;; In: Channel, ChannelRecord = the channel and its record
;; Out: DataByte = the record's first byte, or <CARRIAGE_RETURN> at the file's end
;; Errors: 20 to 29 (<Errors::JobError>), from a block read
;; Also: NXTREC (D4040)
NextRecord = $FABC

.endscope

.scope Relative continued
.scope NextRecord

;; <ChannelNextRecord> 0 means there is no next record. Otherwise, if the pointer is at or past
;; <ChannelNextRecord>, the next record starts in the next block, and <NextBuffer> gets that block first.
;; Also: NXTR15 (D4040)
CheckNext = $FAD0

;; Puts the pointer at the record's start, its first byte into <DataByte>, and reckons the place after it
;; (<AddRecordSize>).
;; Also: NXTR20 (D4040)
ReadFirstByte = $FAE2

;; With A the next record's place and carry set if it is in the next block: in the last block (track link 0) that
;; place is the file's end; otherwise it is stored in <ChannelNextRecord>. <SeekRecord> enters here.
;; Also: NXOUT (D4040)
CheckEnd = $FAF5

;; Sets the last-record flag...
;; Also: NXTR45 (D4040)
SetLastRecord = $FB04

;; ...and the channel's last character at its pointer, and <DataByte> a carriage return.
;; Also: NXTR40 (D4040)
AtEnd = $FB09

;; The last record ends at the last block's end: its end found, and the next record's place 0.
;; Also: NXTR50 (D4040)
EndsAtBlock = $FB16

;; Not the end: A back...
;; Also: NXTR30 (D4040)
NotLast = $FB20

;; ...into <ChannelNextRecord>, and on to <FindRecordEnd>. Called with `jsr` inside the routine, and fallen into.
;; Also: NXTR35 (D4040)
SetNext = $FB21

.endscope
.endscope

.scope Relative continued

;; Goes on to the next block of a relative file. It writes the active buffer if it is dirty, swaps to the other buffer,
;; which the read-ahead filled, and reads the block there now if the last job on it was a write. Then it starts reading
;; the block after into the buffer it left: that read-ahead only on the clean path, since after a write it returns once
;; the needed block is in.
;; Errors: 20 to 29 (<Errors::JobError>), from the reads and the write
;; Also: NRBUF (D4040)
NextBuffer = $FB28

.endscope

.scope Relative continued
.scope NextBuffer

;; Clean: swaps without writing.
;; Also: NRBU50 (D4040)
Clean = $FB49

;; Starts reading the following block into the inactive buffer, unless this is the last.
;; Also: NRBU70 (D4040)
ReadAhead = $FB57

;; Done.
;; Also: NRBU20 (D4040)
Done = $FB67

.endscope
.endscope

.scope Relative continued

;; Puts <DataByte> in the active buffer at its pointer and marks the buffer dirty. At the record's end
;; (<ChannelNextRecord>) it sets the overflow flag, and at the block's end it goes on to <NextBuffer>.
;; In: DataByte = the byte
;; Errors: 20 to 29 (<Errors::JobError>), from <NextBuffer>
;; Also: RELPUT (D4040)
PutByte = $FB68

.endscope

.scope Relative continued
.scope PutByte

;; The block is full: the next place is 2, past the next block's link.
;; Also: RELP06 (D4040)
SkipLink = $FB80

;; The next place: is it the record's end?
;; Also: RELP05 (D4040)
CompareEnd = $FB82

;; It is: the overflow flag.
;; Also: RELP07 (D4040)
Overflow = $FB8A

;; Moves the pointer on, to <NextBuffer> if it wraps.
;; Also: RELP10 (D4040)
Advance = $FB8F

;; Done.
;; Also: RELP20 (D4040)
Done = $FB96

.endscope
.endscope

.scope Relative continued

;; Takes a byte sent to a relative channel. It puts the byte in the record, adding blocks first past the file's end. At
;; EOI it fills the record's rest with zeros, moves to the next record, and reports 51 RECORD OVERFLOW if it was too
;; long. A byte past the record's end without EOI is dropped.
;;
;; Unlike the 1541's DOS, it does not set the OK message after a record that fitted: the error channel keeps what it
;; had.
;; In: DataByte = the byte, MoreBytes = 0 at EOI
;; Errors:
;;   51 = RECORD OVERFLOW (<ERROR_RECORD_OVERFLOW>), reported at EOI after a record that was too long
;;   52, 50, 67, 72 and 71 = the errors of adding blocks (<AddBlocks>)
;;   20 to 29 = from a block read or write (<Errors::JobError>)
;; Also: WRTREL (D4040)
WriteByte = $FB97

.endscope

.scope Relative continued
.scope WriteByte

;; Puts <DataByte> (<PutByte>); jumped to after <Extend>.
;; Also: WR10 (D4040)
Put = $FB9E

;; At EOI the record is ended.
;; Also: WR20 (D4040)
CheckEoi = $FBA3

;; EOI after an overflow: the overflow error into <PendingError>, the command's held error.
;; Also: WR30 (D4040)
CheckOverflow = $FBA8

;; Fills the record's rest (<FillRecord>), moves to the next (<ReadByte::LoadNextRecord>), and reports the error in
;; <PendingError>, if there is one.
;; Also: WR40 (D4040)
EndRecord = $FBB4

;; The last-record or overflow flag is set: past the last record, extend the file; otherwise drop the byte.
;; Also: WR50 (D4040)
FlagSet = $FBC2

;; Done.
;; Also: WR51 (D4040)
Done = $FBCA

;; Past the last record: <AddBlocks>, keeping <DataByte>, then the flag off and on to <Put>.
;; Also: WR60 (D4040)
Extend = $FBCB

.endscope
.endscope

.scope Relative continued

;; Puts zeros in the rest of the record, until the record overflows and the record is full.
;; Errors: 20 to 29 (<Errors::JobError>), from <PutByte>
;; Also: CLREC (D4040)
FillRecord = $FBDC

.endscope

.scope Relative continued
.scope FillRecord

;; Done.
;; Also: CLR10 (D4040)
Done = $FBED

.endscope
.endscope

.scope Relative continued

;; Sets the active buffer's dirty bit (<BUFFER_DIRTY>), so that it is written before the buffer is reused.
;; Out: X = the buffer's slot in <ChannelBuffer> (<ActiveBufferSlot>)
;; Also: SDIRTY (D4040)
MarkDirty = $FBEE

.endscope

.scope Files continued

;; Clears the active buffer's dirty bit (<BUFFER_DIRTY>).
;; Out: X = the buffer's slot in <ChannelBuffer> (<ActiveBufferSlot>)
;; Also: CDIRTY (D4040)
MarkClean = $FBF9

.endscope

.scope Controller continued

;; The word at $FC00 that holds the job scan's address, through which code in a buffer goes back to the scan.
ScanJobsVector = $FC00

;; The word at $FC02 that holds the address of the routine that ends a job with the result in A.
FinishJobVector = $FC02

;; The ROM's halt loop, which waits until <ControllerId> is 0 and then starts the controller from its reset.
HaltEntry = $FC04

.endscope

.scope Relative continued

;; Readies a relative channel's next byte in <ChannelByte>, with EOI on the record's last. At a record's end it readies
;; the next record's first byte; past the file's end it reports 50 RECORD NOT PRESENT.
;;
;; It sets <RELATIVE_READING>, which nothing in this DOS tests.
;; Entry:
;;   ReadAtPointer = the byte at the active buffer's pointer, readied
;;   LoadNextRecord = <NextRecord>, then its first byte readied
;;   NoRecord = past the end
;; Errors:
;;   50 RECORD NOT PRESENT (<ERROR_RECORD_NOT_PRESENT>) = past the end, after a carriage return with EOI is readied
;;   20 to 29 = from a block read (<Errors::JobError>)
;; Also: RDREL (D4040)
ReadByte = $FC04

.endscope

.scope Relative continued
.scope ReadByte

;; The pointer: at the record's last byte, on to the next record; else on one byte, to the next block if it wraps.
;; Also: RD10 (D4040)
Advance = $FC0B

;; The byte at the active buffer's pointer, readied. <SeekRecord> enters here.
;; Also: RD15 (D4040)
ReadAtPointer = $FC21

;; Loads the byte...
;; Also: RD20 (D4040)
Load = $FC24

;; ...into <ChannelByte>, ready, or with EOI if it is the record's last (<ChannelLastByte>).
;; Also: RD25 (D4040)
Store = $FC26

;; The record's last: EOI.
;; Also: RD30 (D4040)
LastByte = $FC36

;; <NextRecord>, then its first byte readied.
;; Also: RD40 (D4040)
LoadNextRecord = $FC3C

;; Past the end: a carriage return with EOI, and 50 RECORD NOT PRESENT. It does not return.
;; Also: RD05 (D4040)
NoRecord = $FC47

.endscope
.endscope

.scope Relative continued

;; Sets the channel's last character, <ChannelLastByte>, to the place of the record's last nonzero byte, looking in the
;; next buffer first if the record runs into it; an all-zero record ends at its first byte.
;; In: Channel = the channel, with its pointer at the record's start (or, from <SeekRecord>, at the wanted byte, which
;;   then stands for the start: an all-zero record ends there) and <ChannelNextRecord> past the record
;; Out: ChannelLastByte = the place of the record's last nonzero byte
;; Also: SETLST (D4040)
FindRecordEnd = $FC56

.endscope

.scope Relative continued
.scope FindRecordEnd

;; The bytes to look at, the record size, in <Work2> (<Work1>, the record's last place, <ChannelNextRecord> - 1 or
;; $FF if it ends the block, is set before). A record that runs into the next block is looked for there first.
;; Also: SETL01 (D4040)
GetSize = $FC66

;; Nothing in the next buffer: back, from the block's end.
;; Also: SETL05 (D4040)
NotInNext = $FC84

;; Looks in the active buffer; if all is zero, the record's first byte is its last.
;; Also: SETL10 (D4040)
SearchThis = $FC8B

;; Into <ChannelLastByte>.
;; Also: SETL40 (D4040)
Store = $FC93

.endscope
.endscope

.scope Relative continued

;; Looks back from byte <Work1> of the active buffer, down to byte 2 and for at most <Work2> bytes, for one that is not
;; zero.
;; In: Work1 = the place to start, Work2 = how many bytes to look at
;; Out: carry = set if found, with A = its place; Work2 = counted down by the bytes looked at when Y drops below 2,
;;   by one less when one is found, and to $FF when the count runs out
;; Also: FNDLST (D4040)
FindLastNonzero = $FC98

.endscope

.scope Relative continued
.scope FindLastNonzero

;; Each byte.
;; Also: FNDL10 (D4040)
Loop = $FC9D

;; Not found: carry clear.
;; Also: FNDL30 (D4040)
NotFound = $FCAA

;; Found: carry set, A = its place.
;; Also: FNDL20 (D4040)
Found = $FCAE

.endscope
.endscope

.scope Relative continued

;; Finds the file's last side sector from the table of side sectors, puts it in the side-sector buffer, with
;; <SideSectorNumber> its number, and <SideSectorIndex> and the buffer's pointer at its last entry: the last data
;; block.
;; Out: SideSectorNumber, SideSectorIndex = the last entry, BufferPointer = its address
;; Errors:
;;   67 ILLEGAL TRACK OR SECTOR (<SideSectorError>) = the table is empty, or the last side sector links to another
;;   20 to 29 = from reading the side sector (<Errors::JobError>)
;; Also: SSEND (D4040)
SeekEnd = $FCB1

.endscope

.scope Relative continued
.scope SeekEnd

;; Back a side sector in the table, which starts at byte 4, two bytes to each...
;; Also: SE10 (D4040)
PreviousLink = $FCBE

;; ...until one is used: that side sector is the last, and is read if it is not the one in the buffer.
;; Also: SE20 (D4040)
TestLink = $FCC2

;; Its own link must be 0 (else <SideSectorError>); its byte 1, the last used, less 1, is the last entry.
;; Also: SE30 (D4040)
LastSideSector = $FCD5

.endscope
.endscope

.scope Relative continued

;; Ends a command with error 67, ILLEGAL TRACK OR SECTOR: the side sectors do not make sense. It does not return.
;; Errors: 67 ILLEGAL TRACK OR SECTOR (<ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR>)
;; Also: BREAK (D4040)
SideSectorError = $FCE8

;; The P command: sets the channel on the secondary address in the command to the record and byte given, through the
;; side sectors, and readies that byte. The command buffer holds the secondary address at 1, the record number at 2 and
;; 3 (low byte first) and the byte in the record at 4, counting from 1. Past the file's end it reports 50 RECORD NOT
;; PRESENT, and for a byte past the record's size it goes to the record's first byte and reports 51 RECORD OVERFLOW.
;;
;; Record 0 is found as record 1 is (<FindOffset>), though the channel's record number is left 0.
;; Errors:
;;   70 NO CHANNEL = no channel is open on the secondary address
;;   64 FILE TYPE MISMATCH = its file is not relative
;;   50 RECORD NOT PRESENT = past the file's end
;;   51 RECORD OVERFLOW = the byte is past the record's size
;;   67 ILLEGAL TRACK OR SECTOR = the side sectors do not make sense (<SideSectorError>)
;;   20 to 29 = from a block read or write (<Errors::JobError>)
;; Also: RECORD (D4040)
PositionCommand = $FCED

.endscope

.scope Relative continued
.scope PositionCommand

;; The channel found (else 70 NO CHANNEL); its flags cleared. It is a relative file, or 64 FILE TYPE MISMATCH.
;; Also: R20 (D4040)
HaveChannel = $FCFF

;; A relative file: the drive (bit 0 of its type), record number and ready state set; then the byte in the record.
;; Also: R30 (D4040)
IsRelative = $FD0E

;; Sets the offset in the record: A, the command's byte less 1 (0 if it gave none or 1) when that is inside the
;; record, else 0 after 51 RECORD OVERFLOW is held in <PendingError>. Then finds the record and its side sector
;; (<FindRecord>, <PositionSideSector>). The listing labels this address twice, R35 (reached with an offset inside
;; the record) and R40 (reached with offset 0 or 1).
;; Also: R35 (D4040)
;; Also: R40 (D4040)
SetOffset = $FD39

;; In the file: <SeekRecord>.
;; Also: R50 (D4040)
Found = $FD4B

;; Ends the command (<Commands::Finish>), which reports the error in <PendingError> if there is one.
;; Also: R60 (D4040)
Done = $FD58

.endscope
.endscope

.scope Relative continued

;; With the side sector placed, puts the record's block in the active buffer (<LoadBlocks>), the pointer at
;; <BlockOffset>, <ChannelNextRecord> past the record, and the record's first wanted byte readied
;; (<ReadByte::ReadAtPointer>).
;; In: BufferPointer = the side-sector entry for the record's block, <BlockOffset>, <RecordOffset>
;; Errors:
;;   67 ILLEGAL TRACK OR SECTOR (<SideSectorError>) = the record size is under <RecordOffset>, which the P command
;;     never lets happen
;;   20 to 29 = from a block read or write (<Errors::JobError>)
;; Also: POSITN (D4040)
SeekRecord = $FD5B

.endscope

.scope Relative continued
.scope SeekRecord

;; The record's end: <BlockOffset> + the record size - <RecordOffset>, plus 2 if it runs into the next block.
;; Also: P2 (D4040)
SetNext = $FD6F

;; <NextRecord::CheckEnd>, then <ReadByte::ReadAtPointer>.
;; Also: P30 (D4040)
CheckEnd = $FD77

.endscope
.endscope

.scope Relative continued

;; Makes the active buffer hold the data block the side-sector entry at <BufferPointer> names, and the other buffer the
;; block after it. A block already in the active buffer is left alone. Otherwise the active buffer is written if dirty
;; (<Files::Flush>); a block already in the inactive buffer is swapped in, with the block after it read into the other;
;; failing that, the block and the one after it are read (<Files::StartDoubleRead>). The inactive buffer is looked at
;; only when the active one's block has a next.
;;
;; The two revisions differ. Revision 2 returns through <IsInBuffer::Done>'s RTS, where revision 1 has one of its own,
;; and ends its read-ahead with a jump to <Files::SwapBuffers> where revision 1 calls it and returns: the same work in
;; fewer bytes. And revision 2 swaps the buffers before reading the block wanted, so that it reads into the other buffer
;; of the two: into the inactive buffer when the active one's block is the file's last, and into the one just flushed
;; after the inactive buffer was tried. Revision 1 reads into whichever buffer is active then.
;; In: BufferPointer = the side-sector entry (the block's track and sector)
;; Out: Work3, Work4 = the entry's address
;; Errors: 20 to 29 (<Errors::JobError>), from the reads and the write
;; Also: POSBUF (D4040)
LoadBlocks = $FD7D

.endscope

.scope Relative continued
.scope LoadBlocks

;; Reads the block wanted, and the one after into the other buffer (<Files::StartDoubleRead>); revision 2 swaps
;; the buffers first.
;; Also: P80 (D4040)
ReadWanted = $FDAC

.endscope
.endscope

.scope Relative continued

;; Tests whether the active buffer holds the block named at (<Work3>): its header's block (<Files::GetBufferBlock>),
;; against the track and sector there.
;; In: Work3 = the address of the track and sector wanted
;; Out: Track, Sector = the active buffer's block, zero = set if it is the block wanted
;; Entry:
;;   Done = returns; revision 2's <LoadBlocks> branches here to return
;; Also: BHERE (D4040)
IsInBuffer = $FDBD

.endscope

.scope Relative continued
.scope IsInBuffer

;; The track matches: the sector.
;; Also: BH10 (D4040)
TestSector = $FDC9

;; Returns.
Done = $FDCE

.endscope
.endscope

.scope Relative continued

;; Makes the active buffer a block of empty records: zeros after the link, with $FF at each record's start, from
;; <ChannelNextRecord> (the place of the last record in the block before, to which it adds the record's size). It leaves
;; <ChannelNextRecord> at the last record's place, or 0 if it ends the block.
;; In: Channel = the channel, ChannelNextRecord = the place of the last record in the block before
;; Out: ChannelNextRecord = the place of the block's last record, or 0 if the records end exactly at the block's end
;; Also: NULBUF (D4040)
FillEmptyRecords = $FDCF

.endscope

.scope Relative continued
.scope FillEmptyRecords

;; Each byte from 2 to the block's end.
;; Also: NB10 (D4040)
ClearByte = $FDD6

;; Each record in the block: $FF at its start.
;; Also: NB20 (D4040)
MarkRecord = $FDDE

;; Done.
;; Also: NB30 (D4040)
Done = $FDF0

.endscope
.endscope

.scope Relative continued

;; Reckons the next record's place: <ChannelNextRecord> + the record size; 0 gives 2.
;;
;; In the next block the place is moved past the link; exactly the block's end gives 2 with zero set.
;; In: Channel = the channel
;; Out: A = the place, carry = set if that is in the next block, X = Channel
;; Also: ADDNR (D4040)
AddRecordSize = $FDF1

.endscope

.scope Relative continued
.scope AddRecordSize

;; In the next block: 2 more, for its link (1 and the carry).
;; Also: AN05 (D4040)
NextBlock = $FE05

;; Done.
;; Also: AN10 (D4040)
Done = $FE08

.endscope
.endscope

.scope Relative continued

;; Extends the file to the record wanted. It counts the blocks and side sectors needed against the free blocks, then
;; adds blocks of empty records, with new side sectors as they fill, writes the BAM (<Bam::WriteForChannel>), and ends
;; at the record (<SeekRecord>).
;; In: Channel = the channel, ChannelRecord = the record wanted, past the file's end
;; Errors:
;;   52 = FILE TOO LARGE, more than six side sectors' worth or more blocks than are free
;;   50 = RECORD NOT PRESENT, if the record is still not in the file
;;   67 = ILLEGAL TRACK OR SECTOR, a bad side sector (<SeekEnd>, <SeekRecord>)
;;   72 = DISK FULL, and 71 = DIR ERROR, from allocating a block (<Bam::AllocateNext>)
;;   20 to 29 = from a block read or write (<Errors::JobError>)
;; Also: ADDREL (D4040)
AddBlocks = $FE09

.endscope

.scope Relative continued
.scope AddBlocks

;; The side-sector pointer past the file's last entry.
;; Also: AR10 (D4040)
SetPointer = $FE3F

;; 52 FILE TOO LARGE: more than six side sectors, or not enough free blocks. It does not return.
;; Also: AR20 (D4040)
TooBig = $FE4D

;; The entries needed...
;; Also: AR25 (D4040)
CountNeeded = $FE52

;; ...and the side sectors, into <CountBlocks::Start>; <Work2> set if it is one block.
;; Also: AR30 (D4040)
CountSideSectors = $FE5C

;; Against the free blocks (<BlockTotal>).
;; Also: AR35 (D4040)
CompareFree = $FE79

;; Room: <ChannelNextRecord> from the last block's sector link, and a new block linked to it.
;; Also: AR40 (D4040)
LinkNext = $FE87

;; Each new block but the last: in the other buffer, linked to one more new block, filled with empty records.
;; Also: AR45 (D4040)
NextBlock = $FEA0

;; The last new block: empty records, link ended (<EndLink>).
;; Also: AR50 (D4040)
LastBlock = $FEB2

;; Writes the block and puts its track and sector in the side sector, starting a new side sector (<NewSideSector>)
;; if that one is full.
;; Also: AR55 (D4040)
WriteAndRecord = $FEBE

;; The entry put (<PutSideSectorByte>); on while blocks remain.
;; Also: AR60 (D4040)
PutEntry = $FEE3

;; Ends the side sector (link 0, its last byte), writes it and the BAM, and finds the record again.
;; Also: AR65 (D4040)
Finish = $FF02

;; Still not in the file: 50 RECORD NOT PRESENT. It does not return.
;; Also: AR70 (D4040)
NoRecord = $FF2E

.endscope
.endscope

.scope Relative continued

;; Starts a side sector in a new block. It copies the table of side sectors into it, adds itself to the table, writes
;; it, makes it the side-sector buffer, links the old one to it, and adds it to every earlier side sector's table.
;;
;; The new side sector is built in the channel's inactive buffer, which becomes the side-sector buffer; the old
;; side-sector buffer takes its place as the inactive buffer, where the earlier side sectors are read and written.
;; Errors:
;;   72 DISK FULL, and 71 DIR ERROR = from allocating the block (<Bam::AllocateNext>)
;;   20 to 29 = from a block read or write (<Errors::JobError>)
;; Also: NEWSS (D4040)
NewSideSector = $FF38

.endscope

.scope Relative continued
.scope NewSideSector

;; It becomes the channel's side-sector buffer, and the old one's buffer the inactive one; the old side sector
;; there links to the new.
;; Also: NS20 (D4040)
SwapSideSector = $FF96

;; The side sector before, read into the active buffer...
;; Also: NS40 (D4040)
ReadEarlier = $FFBB

;; ...the new side sector's track and sector put in its table, and written; on while earlier ones remain.
;; Also: NS50 (D4040)
AddToTable = $FFC8

.endscope
.endscope

.scope Startup continued

;; The processor's NMI, which jumps through <NmiVector>: to the set-up without the self-test
;; (<Startup::Reset::Initialize>) unless a program has pointed it elsewhere. The commands UI and U9 reach it through
;; <UserCommandVectors>, the vector it is in. Never returns.
;; Also: NMI (D4040)
Reinitialize = $FFE6

.endscope


;; The $F000 chip's checksum byte, chosen so that the start-up's sum of the chip's bytes (<Startup::Reset::TestRom>)
;; comes to the chip's first page, $F0. Each revision's chip has its own.
;; Also: FCHKSM (D4040)
HighRomChecksum = $FFE9

;; The space left for patches between the code's end and the checksum at $FFE9: none in revision 2, whose code is five
;; bytes longer, and five in revision 1, which hold the text "CBM80".
;; Also: PATCH (D4040)
PatchArea = $FFE9

;; The U commands' table, which <Commands::UserVectorsPointer> points to (a program can point it at its own): U1 to U9,
;; then U:, U; and on, each the word at the byte offset twice the digit less one (the digit is the character's low four
;; bits, so UA is U1 and UI is U9). U1 and U2 read and write a block, U3 to U8 jump into buffer 2, and the last three
;; words, read as U9 (UI), U: (UJ) and U; (UK), are the 6502's NMI, reset and IRQ vectors: UI reinitializes, UJ resets
;; the drive as at power-on, and UK runs the ATN interrupt.
;; Also: UBLOCK (D4040)
UserCommandVectors = $FFEA

