; rom: $C000-$FFFF sha256=a6286db635a91d0982242c10fe2832978502d2d6e95f33dd5ec019834cb0c54a
; data: $C000-$C0FF
; data: $C440-$C44E
; data: $C7E4-$C7E4
; data: $C817-$C822
; data: $CC5D-$CC6E
; data: $CCF2-$CCF4
; data: $CE70-$CE70
; data: $E4FC-$E609
; data: $E781-$E7A1
; data: $EA70-$EA70
; data: $EFE9-$EFF0
; data: $F41A-$F41A
; data: $F41D-$F41D
; data: $F504-$F504
; data: $F77F-$F78E
; data: $F8A0-$F8DF
; data: $FE85-$FEE6
; data: $FF36-$FFFF
;; The names of the 1541's DOS, 901229-06, $C000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; <ChannelStatus>: nothing more to send, after the last byte.
;; Also: NOTRDY (D1541)
CHANNEL_NOT_READY = 0

;; Drive 1's LED bit in <DriveControl>: the 1541 has no drive 1, so 0, and the masks that include it change nothing.
;; Also: LED1 (D1541)
LED_DRIVE1 = 0

;; File type 1, SEQ.
;; Also: SEQTYP (D1541)
TYPE_SEQUENTIAL = 1

;; The command channel's channel number, which secondary address 15 writes to.
;; Also: CMDCHN (D1541)
COMMAND_CHANNEL = 4

;; File type 4, REL.
;; Also: RELTYP (D1541)
TYPE_RELATIVE = 4

;; The five data buffers.
;; Also: BFCNT (D1541)
BUFFER_COUNT = 5

;; The length of the file name tables (<FileNameStart> and the others); ScanFor fails at the fourth comma, so a command
;; gives at most MXFILS-1, four, names.
;; Also: MXFILS (D1541)
FILE_NAME_COUNT = 5

;; The error channel's channel number, which reading secondary address 15 reaches (Q6 for the name).
;; Also: ERRCHN (D1541)
MESSAGE_CHANNEL = 5

;; The seventh entry of <ChannelBuffer> and <ChannelSecondBuffer>, which hold the BAM's buffers.
;; Also: BLINDX (D1541)
BAM_CHANNEL = 6

;; The six channels, the <Channel> tables' length.
;; Also: MXCHNS (D1541)
CHANNEL_COUNT = 6

;; <ChannelStatus>'s bit 3: set while the byte to send is not the last, so it goes without EOI.
;; Also: EOISND (D1541), EOI (D1541)
CHANNEL_MORE = 8

;; The activity LED's bit in <DriveControl>, PB3.
;; Also: LED0 (D1541)
LED_DRIVE0 = 8

;; 13, RETURN, which ends a command and a relative record's data.
;; Also: CR (D1541)
CARRIAGE_RETURN = 13

;; The offset in a side sector of its data blocks' track-and-sector pairs, after the links to the six side sectors.
;; Also: SSIOFF (D1541)
SIDE_SECTOR_POINTERS = 16

;; The highest secondary address in <SecondaryChannels>; higher ones are taken modulo 16. (The listing says one above
;; it.)
;; Also: MAXSA (D1541)
LAST_SECONDARY = 18

;; <ChannelFileType>'s flag for a record written past its size.
;; Also: OVRFLO (D1541)
RELATIVE_OVERFLOW = 32

;; The longest command, 41 characters (the buffer has 42).
;; Also: CMDLEN (D1541)
COMMAND_LENGTH_MAX = 41

;; The BIT absolute opcode, as a byte that skips the next two (K-P3-Q4).
;; Also: SKIP2 (D1541)
OPCODE_BIT = 44

;; 30 SYNTAX ERROR: the command's form is wrong.
;; Also: BADSYN (D1541)
ERROR_SYNTAX = 48

;; 33 SYNTAX ERROR: a pattern where a single name is needed.
;; Also: BADFN (D1541)
ERROR_INVALID_NAME = 51

;; <ChannelFileType>'s flag for a relative file whose records changed.
;; Also: DYFILE (D1541)
RELATIVE_DIRTY = 64

;; 50 RECORD NOT PRESENT.
;; Also: NOREC (D1541)
ERROR_RECORD_NOT_PRESENT = 80

;; 51 OVERFLOW IN RECORD.
;; Also: RECOVF (D1541)
ERROR_RECORD_OVERFLOW = 81

;; 60 `WRITE FILE OPEN`.
;; Also: FILOPN (D1541)
ERROR_FILE_OPEN = 96

;; 61 `FILE NOT OPEN`.
;; Also: FILNOP (D1541)
ERROR_FILE_NOT_OPEN = 97

;; 62 `FILE NOT FOUND`.
;; Also: FLNTFD (D1541)
ERROR_FILE_NOT_FOUND = 98

;; 63 `FILE EXISTS`.
;; Also: FLEXST (D1541)
ERROR_FILE_EXISTS = 99

;; 64 `FILE TYPE MISMATCH`.
;; Also: MISTYP (D1541)
ERROR_FILE_TYPE_MISMATCH = 100

;; 66 ILLEGAL TRACK OR SECTOR.
;; Also: BADTS (D1541)
ERROR_ILLEGAL_TRACK_SECTOR = 102

;; 67 ILLEGAL TRACK OR SECTOR, the same message as $66 (the message table holds them together): a track or sector the
;; DOS itself reached is out of range, as in the free-block search past the last track, CLOSE's replace with no new
;; chain, and a side sector's error.
;; Also: SYSTS (D1541)
ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR = 103

;; 70 NO CHANNEL: no free channel or buffer.
;; Also: NOCHNL (D1541)
ERROR_NO_CHANNEL = 112

;; 71 `DIR ERROR`: the BAM's count and map disagree.
;; Also: DIRERR (D1541)
ERROR_DIRECTORY = 113

;; 72 DISK FULL.
;; Also: DSKFUL (D1541)
ERROR_DISK_FULL = 114

;; 73 CBM DOS V2.6 1541 (V170 in the 1540): the start-up message, and the error for writing a disk of another format.
;; Also: CBMV2 (D1541)
ERROR_DOS_VERSION = 115

;; <ChannelStatus>'s bit 7 alone: the channel has one byte left, to send with EOI.
;; Also: EOIOUT (D1541)
CHANNEL_TALK_LAST = 128

;; Job code $80: read the header's block into the buffer.
;; Also: READ (D1541)
JOB_READ = 128

;; <ChannelFileType>'s flag for a relative file at its last record; for any other file it means the file's end is
;; reached, which <Commands::GetInternalByte> sets and the append open and Copy test.
;; Also: LRF (D1541)
RELATIVE_LAST_RECORD = 128

;; <ChannelStatus> for a channel with more to send.
;; Also: RDYTLK (D1541)
CHANNEL_TALK = 136

;; <ChannelStatus> for a channel both ways, more to send.
;; Also: RNDRDY (D1541)
CHANNEL_RANDOM = 137

;; Job code $90: write the buffer to its header's block.
;; Also: WRITE (D1541)
JOB_WRITE = 144

;; Job code $B8: find the header of the job's sector on its track, without reading or writing it; recovery puts it in
;; place of a write.
;; Also: SECSEK (D1541)
JOB_SECTOR_SEEK = 184

;; Job code $C0: knock the head against track 1's stop to find it.
;; Also: BUMP (D1541)
JOB_BUMP = 192

;; Job code $E0: run the code in the buffer once its track is reached.
;; Also: EXEC (D1541)
JOB_EXECUTE = 224

;; The block availability map: which blocks of each disk are free. The BAM is a sector of the disk, held in a buffer of
;; its own; this family reads and writes it, allocates and frees blocks in it, keeps the free counts and swaps the two
;; drives' images of it. Its variables here are the allocation's and the swap's.
.scope Bam

;; The free blocks below which <MarkUsed> reports DISK FULL: two or fewer.
DISK_FULL_LIMIT = 3

;; The passes <AllocateNext>'s search may make: each time it runs off the end of one side of the directory into the
;; other, it counts one in <Temporary>, and at 0 it gives up with DISK FULL.
SEARCH_PASSES = 3

;; <BamWriteDeferred>'s bit 6: <FlushPending> is not to write the BAM, as when <Directory::Validate> is changing it
;; block by block.
WRITE_HOLD = 64

;; <BamWriteDeferred>'s bit 7: a BAM write is waiting, which <FlushPending> may do.
WRITE_PENDING = 128

.endscope

;; The command channel: the parser that splits a command into names and numbers, the commands (the file commands, the
;; block and memory commands, the user commands, and the one that formats), and the status of the LED they control. Its
;; locations are the parser's.
.scope Commands

;; The first command that the parser tags with names (R, S and N, indexes 9-11 of the command table); C, index 8, parses
;; itself when it copies.
;; Also: PCMD (D1541)
FIRST_PARSED = 9

;; The index of LOAD's syntax image in the images after the command table's.
;; Also: LDCMD (D1541)
LOAD_STRUCTURE = 12

;; The disk label's length: the name, padded with shifted spaces, the ID, and the DOS version and format letters, with
;; shifted spaces to this length.
DISK_LABEL_LENGTH = 27

.endscope

;; The drive controller, run by VIA 2's timer interrupt: it takes the jobs from the job queue, steps the head to their
;; tracks, finds their sectors, reads and writes them in GCR, and formats a disk. Its locations are the controller's own
;; zero page and the formatting's variables, and its constants are the GCR codes' masks, the formatting results and the
;; scheduling's distances.
.scope Controller

;; The smallest gap after a data block that formatting accepts.
;; Also: GAP2 (D1541)
MIN_SECTOR_GAP = 4

;; The listing's GAP1: the gap the format writes after a header plus 2, in GCR bytes: 11 from -03 on, 10 in -01, -02 and
;; the 1540. The gap written is <HEADER_GAP> - 2 bytes (9 or 8), and writing a data block counts that many byte-readies
;; after <FindHeader>.
;; Also: GAP1 (D1541)
HEADER_GAP = 11

;; The 69 GCR bytes of a data block beyond 256, kept at the top of the stack page: written from $01BB (256 minus this,
;; 69 bytes); the stack resets load the stack pointer with it. Reading takes 70 bytes, from $01BA (`ldy #255-TOPRD`),
;; one more, the listing's TOPRD name for this value.
;; Also: TOPRD (D1541), TOPWRT (D1541)
OVERFLOW_SIZE = 69

.endscope

;; The directory: searching it for file names, listing it as a program and the entries' bookkeeping. Its locations are
;; the search's and the listing's.
.scope Directory

;; Each byte of a line's link word, which so reads $0101: a placeholder, since the drive cannot know where the computer
;; will put the line. BASIC links the lines again after the load.
LINK_PLACEHOLDER = 1

;; Where the listing loads, written in its first two bytes as a program file's load address does: $0401 is where BASIC
;; keeps its program on a PET (an unexpanded VIC-20 uses $1001), and LOAD "$" relocates the listing anyway.
LISTING_LOAD_ADDRESS = 1025

.endscope

;; The serial bus, to the VIC-20 or 64: the lines on VIA 1's port B, the handshake that sends and receives a byte under
;; the bus's protocol, and the commands under ATN (LISTEN, TALK, UNLISTEN, UNTALK and the secondary addresses).
.scope Serial

;; Timer 1's high byte for the EOI wait: at least $0100 counts, 256 cycles, about a quarter of a millisecond, the low
;; byte being whatever was last latched. A talker that waits longer than that before it sends marks the byte as the last
;; (EOI, End Or Identify).
EOI_TIMER_HIGH = 1

;; The bits that mark a command byte as a secondary address: $60 to $7F for a data channel, $E0 to $FF for a CLOSE or an
;; OPEN, whose high bit is set as well.
SECONDARY_MARK = 96

;; The kind that closes the channel.
SECONDARY_CLOSE = 224

;; The kind that opens the channel; the bytes that follow are the file name.
SECONDARY_OPEN = 240

.endscope

;; Start-up: the reset, the tests of the ROM and the RAM, the initialization of the variables, the VIAs and the
;; channels, and the self-test's failure signals.
.scope Startup

;; <Serial::TalkAddress> with no jumper added: the TALK command, $40, with device number 8, the first disk drive's.
DEFAULT_TALK_ADDRESS = 72

.endscope


;; The job queue, a byte per buffer: the job code with the drive in bit 0, which the controller replaces with a result
;; below $80 when it is done (Q4).
;; Also: JOBS (D1541)
JobQueue = $00

;; The jobs' headers, two bytes a buffer, the track then the sector (Q4).
;; Also: HDRS (D1541)
JobHeaders = $06

;; Each drive's disk ID, two bytes, which the controller checks every header against.
;; Also: DSKID (D1541)
DiskId = $12

;; The last header read, in binary: the ID's two bytes, the track, the sector and the checksum.
;; Also: HEADER (D1541)
LastHeader = $16

;; Each drive's flag, set by the controller when the write-protect sense changes (a disk going in or out); the DOS
;; reinitializes.
;; Also: WPSW (D1541)
DiskChanged = $1C

.scope Controller continued

;; The write-protect sense at the last interrupt, to see it change.
;; Also: LWPT (D1541)
LastWriteProtect = $1E

;; The drive's state: bit 7 the motor coming up to speed, bit 6 stepping, bit 5 on, bit 4 running out before it stops.
;; Also: DRVST (D1541)
DriveStatus = $20

;; Each drive's head track, 0 when unknown; drive 1's byte, which the 1541 has no use for, is the serial bus's speed
;; flag, <SerialNoDelay>.
;; Also: DRVTRK (D1541)
HeadTrack = $22

.endscope


;; Non-zero when the bus may send at the 64's speed, without `Serial::SlowDown`'s 40 microseconds a bit: UI- sets it and
;; UI+ clears it (`Startup::Nmi`, which the 1540 does not have). It is drive 1's <Controller::HeadTrack>, which the
;; listing writes as DRVTRK+1.
SerialNoDelay = $23

.scope Controller continued

;; A header in GCR: as read, for decoding and comparing, and as built for writing.
;; Also: STAB (D1541)
HeaderGcr = $24

;; The buffer being encoded to GCR, kept while <DataPointer> moves to the overflow buffer.
;; Also: SAVPNT (D1541)
SavedPointer = $2E

;; The job's buffer, which the controller reads, writes and converts through.
;; Also: BUFPNT (D1541)
DataPointer = $30

;; The job's header in <JobHeaders>.
;; Also: HDRPNT (D1541)
HeaderPointer = $32

;; The index of the next GCR byte in the buffer being converted.
;; Also: GCRPNT (D1541)
GcrIndex = $34

;; The index of the next binary byte in the buffer being converted.
;; Also: BYTCNT (D1541)
ByteIndex = $36

;; The block ID decoded from a block's first byte, checked against <DataId>.
;; Also: BID (D1541)
BlockId = $38

;; The ID byte that starts a header, $08.
;; Also: HBID (D1541)
HeaderId = $39

;; A data block's checksum, the exclusive OR of its bytes.
;; Also: CHKSUM (D1541)
Checksum = $3A

;; The drive of the job being served.
;; Also: DRIVE (D1541)
Drive = $3D

;; The drive whose motor is on, $FF for none.
;; Also: CDRIVE (D1541)
ActiveDrive = $3E

;; The job queue entry being looked at or served.
;; Also: JOBN (D1541)
JobIndex = $3F

;; The track of the job being served, so jobs on it are taken in turn.
;; Also: TRACC (D1541)
JobTrack = $40

;; The job to seek for next: the last off-track job the scan finds, which is the lowest-numbered since <JobIndex> counts
;; down.
;; Also: NXTJOB (D1541)
SeekJob = $41

;; That job's distance from the head in tracks, signed.
;; Also: NXTRK (D1541)
SeekDistance = $42

;; The sectors on the job's track, from its zone.
;; Also: SECTR (D1541)
SectorCount = $43

;; A work byte: the density bits, then the job code being compared.
;; Also: WORK (D1541)
Work = $44

;; The job's code without its top bit and drive: $00 read, $10 write, $30 seek, $40 bump...
;; Also: JOB (D1541)
JobCode = $45

;; The ID byte that starts a data block, $07.
;; Also: DBID (D1541)
DataId = $47

;; Interrupts until the motor is up to speed (60) or, running out, until it stops (255).
;; Also: ACLTIM (D1541)
MotorTimer = $48

;; The stack pointer at the controller's start, restored when a job ends.
;; Also: SAVSP (D1541)
SavedStack = $49

;; The half-track steps still to take, signed: positive inward.
;; Also: STEPS (D1541)
Steps = $4A

;; A work byte: the headers left to search, the stepper's phase bits.
;; Also: TMP (D1541)
Scratch = $4B

;; The distance in sectors of the best job found on this track.
;; Also: CSECT (D1541)
BestDistance = $4C

;; The sector two after the header just read: the first the head can still serve.
;; Also: NEXTS (D1541)
UpcomingSector = $4D

;; The page decoding goes on in when it reaches the end of the first.
;; Also: NXTBF (D1541)
NextPage = $4E

;; The index it goes on at in that page.
;; Also: NXTPNT (D1541)
NextIndex = $4F

;; Set while the buffer holds GCR, so a job's end converts it back.
;; Also: GCRFLG (D1541)
BufferIsGcr = $50

;; The track being formatted, $FF while no format is under way.
;; Also: FTNUM (D1541)
FormatTrack = $51

;; Four binary bytes, encoded to five GCR bytes or decoded from them.
;; Also: BTAB (D1541)
BinaryBytes = $52

;; Eight bytes with two jobs: encoding builds the five GCR bytes in +0..4, decoding extracts the eight 5-bit codes in
;; +0..7, as indexes into the GCR decode tables.
;; Also: GTAB (D1541)
GcrGroup = $56

;; The steps the stepper takes speeding up, and slowing down (4).
;; Also: AS (D1541)
AccelerationSteps = $5E

;; How much each of those steps shortens or lengthens the step time.
;; Also: AF (D1541)
AccelerationFactor = $5F

;; The steps left in the stepper's phase, or the interrupts left to settle.
;; Also: ACLSTP (D1541)
StepCountdown = $60

;; The steps at full speed between speeding up and slowing down.
;; Also: RSTEPS (D1541)
RunSteps = $61

;; The routine the next interrupt's stepping runs: idle, short steps, speeding up, running, slowing down, settling.
;; Also: NXTST (D1541)
StepperState = $62

;; Below this many steps the stepper doesn't speed up (200). Never true: STEPS is a signed byte, so a job's steps are at
;; most 128 in either direction.
;; Also: MINSTP (D1541)
MinimumAccelerationSteps = $64

.endscope


;; The NMI's vector, which the UI command jumps through.
;; Also: VNMI (D1541)
NmiVector = $65

;; The idle loop, which the DOS runs when the serial bus and the controller have nothing for it: it serves the bus, runs
;; the command channel's commands and flashes the error LED. It has one variable here.
.scope Idle

;; Cleared before each command; nothing reads it.
;; Also: NMIFLG (D1541)
NmiDebounce = $67

.endscope

.scope Bam continued

;; Non-zero to stop a changed disk being initialized on its next use; only a memory write sets it.
;; Also: AUTOFG (D1541)
AutoInitializeOff = $68

.endscope


;; The sectors between a file's blocks that the free-block search skips.
;; Also: SECINC (D1541)
SectorInterleave = $69

;; The DOS's side of the job queue: setting up a job, queueing it for the controller, waiting for it and, when it fails,
;; recovering: retrying, with the head offset from the track and a bump to find track 1.
.scope Jobs

;; A failed job's recovery: bits 0-5 the tries, bit 6 set for no head offsets, bit 7 set to give up without the last
;; bump (CheckBump bumps when it is clear).
;; Also: REVCNT (D1541)
Retries = $6A

.endscope

.scope Commands continued

;; A pointer to <UserCommandVectors>, the U commands' jump table.
;; Also: USRJMP (D1541)
UserVectorsPointer = $6B

.endscope


;; A pointer to the BAM entry of the track being allocated or freed.
;; Also: BMPNT (D1541)
BamPointer = $6D

;; The temporaries every family uses, six bytes from $006F, to hold a value between nearby instructions; routines name
;; their uses by scoped aliases. This is the first, which the listing calls both T0 and TEMP.
;; Also: T0 (D1541), TEMP (D1541)
Temporary = $6F

;; Temporary's second byte.
;; Also: T1 (D1541)
Temporary1 = $70

;; Temporary's third byte.
;; Also: T2 (D1541)
Temporary2 = $71

;; Temporary's fourth byte.
;; Also: T3 (D1541)
Temporary3 = $72

;; Temporary's fifth byte.
;; Also: T4 (D1541)
Temporary4 = $73

;; A general pointer: the start-up's ROM and RAM tests, the block commands' memory access.
;; Also: IP (D1541)
Pointer = $75

.scope Serial continued

;; The drive's LISTEN command, $20 plus the device number from the jumpers.
;; Also: LSNADR (D1541)
ListenAddress = $77

;; The drive's TALK command, $40 plus the device number.
;; Also: TLKADR (D1541)
TalkAddress = $78

.endscope


;; Set while the drive is addressed to listen.
;; Also: LSNACT (D1541)
Listening = $79

;; Set while the drive is addressed to talk.
;; Also: TLKACT (D1541)
Talking = $7A

;; Set by the ATN interrupt for the idle loop to serve the bus.
;; Also: ATNPND (D1541)
AtnPending = $7C

.scope Serial continued

;; Set while serving ATN, so receiving stops when ATN goes.
;; Also: ATNMOD (D1541)
AtnMode = $7D

.endscope

;; The channels and the files on them: OPEN and CLOSE, the channels' buffers and their least-recently-used order, and
;; the sequential and program files' reading and writing. Its locations are OPEN's and the last program's.
.scope Files

;; The first track of the last program loaded, for LOAD "*".
;; Also: PRGTRK (D1541)
LastProgramTrack = $7E

.endscope


;; The drive the DOS is working on, 0 or 1.
;; Also: DRVNUM (D1541)
DriveNumber = $7F

;; The track of the block being worked on.
;; Also: TRACK (D1541)
Track = $80

;; The sector of the block being worked on.
;; Also: SECTOR (D1541)
Sector = $81

;; The channel being worked on, 0-5: the index into the Channel tables (Q5).
;; Also: LINDX (D1541)
Channel = $82

;; The secondary address being worked on, 0-15 or an internal one.
;; Also: SA (D1541)
SecondaryAddress = $83

;; The secondary byte as received: the address with $60 for data, $E0 for CLOSE or $F0 for OPEN.
;; Also: ORGSA (D1541)
SecondaryCommand = $84

;; The byte being received, sent or moved.
;; Also: DATA (D1541)
DataByte = $85

;; The first of five work bytes several families use; routines name their uses by scoped aliases.
;; Also: R0 (D1541)
Work0 = $86

;; The second work byte.
;; Also: R1 (D1541)
Work1 = $87

;; The third work byte.
;; Also: R2 (D1541)
Work2 = $88

;; The fourth work byte.
;; Also: R3 (D1541)
Work3 = $89

;; The fifth work byte.
;; Also: R4 (D1541)
Work4 = $8A

;; The relative files: their side sectors, which list a file's data blocks, and the record arithmetic that finds a
;; record's block and place. Its locations are the arithmetic's and its constants the side sectors' sizes.
.scope Relative

;; Four bytes: the record number times the record size plus the offset, the record's place in the file.
;; Also: RESULT (D1541)
Product = $8B

;; Five bytes the multiplication and division work in.
;; Also: ACCUM (D1541)
Accumulator = $8F

.endscope


;; A pointer into a buffer: a directory entry, a side sector, the BAM sector's name.
;; Also: DIRBUF (D1541)
BufferPointer = $94

.scope Serial continued

;; The bits left to send or receive.
;; Also: CONT (D1541)
BitCount = $98

.endscope


;; A pointer per buffer, 7 of them, whose low byte is the position in it: the five data buffers, the command buffer, the
;; error buffer (Q4).
;; Also: BUFTAB (D1541)
BufferPositions = $99

;; <BufferPositions>' entry for the command buffer, the parser's place in it; the next pointer, the error buffer's, is
;; used as CB+2.
;; Also: CB (D1541)
CommandPointer = $A3

;; Each channel's buffer number, 7 entries; bit 7 set while inactive or none, bit 6 while dirty (Q5).
;; Also: BUF0 (D1541)
ChannelBuffer = $A7

;; Each channel's second buffer, for double buffering, as <ChannelBuffer>; seven bytes after it, so <ActiveBufferSlot>
;; indexes both.
;; Also: BUF1 (D1541)
ChannelSecondBuffer = $AE

;; A sequential or program file's channel: the blocks written, low byte, for its entry. The same bytes are
;; <ChannelRecord> (Q2).
;; Also: NBKL (D1541)
ChannelBlocks = $B5

;; A relative file's channel: its record number, low byte. The same bytes are <ChannelBlocks> for other files (Q2).
;; Also: RECL (D1541)
ChannelRecord = $B5

;; <ChannelBlocks>' high byte. The same bytes are <ChannelRecordHigh>.
;; Also: NBKH (D1541)
ChannelBlocksHigh = $BB

;; <ChannelRecord>'s high byte.
;; Also: RECH (D1541)
ChannelRecordHigh = $BB

;; A relative file's channel: where its next record starts in the buffer, 0 for none.
;; Also: NR (D1541)
ChannelNextRecord = $C1

;; A relative file's channel: its record size.
;; Also: RS (D1541)
ChannelRecordSize = $C7

;; A relative file's channel: its side sector's buffer number, $FF for none.
;; Also: SS (D1541)
ChannelSideSector = $CD

.scope Commands continued

;; The file name being set up, or the block command's next parameter.
;; Also: F1PTR (D1541)
NameIndex = $D3

.endscope


;; The position within the record that P set.
;; Also: RECPTR (D1541)
RecordOffset = $D4

;; Which side sector lists the record's block, 0-5.
;; Also: SSNUM (D1541)
SideSectorNumber = $D5

;; Where in that side sector the block's pointer is.
;; Also: SSIND (D1541)
SideSectorIndex = $D6

;; Where in its data block the record starts.
;; Also: RELPTR (D1541)
BlockOffset = $D7

;; For each file name, the directory sector its entry was found in (Q5).
;; Also: ENTSEC (D1541)
FileNameEntrySector = $D8

;; For each file name, the entry's offset in that sector.
;; Also: ENTIND (D1541)
FileNameEntryIndex = $DD

;; For each file name, its drive in bit 0, bit 7 set when it was the default.
;; Also: FILDRV (D1541)
FileNameDrive = $E2

;; For each file name, bit 7 set if it is a pattern, with the entry's type and flags once found.
;; Also: PATTYP (D1541)
FileNamePattern = $E7

;; Each channel's file type and drive, with the RELATIVE_ flags in bits 5-7.
;; Also: FILTYP (D1541)
ChannelFileType = $EC

;; Each channel's readiness, the CHANNEL_ bits: to talk, to listen, more to send.
;; Also: CHNRDY (D1541)
ChannelStatus = $F2

;; 0 when the byte just received or read was the last (EOI or end of file), non-zero otherwise.
;; Also: EOIFLG (D1541)
MoreBytes = $F8

;; The buffer whose job is being set up or waited for.
;; Also: JOBNUM (D1541)
JobNumber = $F9

.scope Files continued

;; The channels in order of use, most recent first, to pick one whose buffer to take.
;; Also: LRUTBL (D1541)
LeastRecentlyUsed = $FA

.endscope


;; Each drive's flag, set when initializing it failed.
;; Also: NODRV (D1541)
NoDrive = $FF

.scope Controller continued

;; The stack page, at the top of page 1: the last <OVERFLOW_SIZE> bytes hold a data block's GCR beyond 256, written from
;; $01BB (69 bytes) and read from $01BA (70 bytes).
;; Also: OVRBUF (D1541)
OverflowBuffer = $0100

.endscope


;; Each drive's disk format, from the BAM, "A"; writing refuses another.
;; Also: DSKVER (D1541)
DiskVersion = $0101

;; The command channel's text, and an OPEN's name.
;; Also: CMDBUF (D1541)
CommandBuffer = $0200

;; The command's index in the command table.
;; Also: CMDNUM (D1541)
CommandNumber = $022A

;; Each secondary address's channel, bit 7 set for writing, bit 6 for a channel that does both, $FF for none.
;; Also: LINTAB (D1541)
SecondaryChannels = $022B

;; Each channel's next byte to send, fetched ahead.
;; Also: CHNDAT (D1541)
ChannelByte = $023E

;; Each channel's position of the last byte in its buffer, where reading ends.
;; Also: LSTCHR (D1541)
ChannelLastByte = $0244

;; The type of the file being opened.
;; Also: TYPE (D1541)
FileType = $024A

.scope Commands continued

;; The length of the name being moved from the command buffer.
;; Also: STRSIZ (D1541)
StringLength = $024B

.endscope

.scope Files continued

;; OPEN's secondary address, kept while it parses.
;; Also: TEMPSA (D1541)
SavedSecondary = $024C

.endscope


;; The job code being set up, and a sector number meanwhile.
;; Also: CMD (D1541)
JobCommand = $024D

.scope Bam continued

;; The free-block search's highest sector on the track. (Q1 for the scope.)
;; Also: LSTSEC (D1541)
LastSector = $024E

.endscope


;; A bit per buffer, two bytes, set while in use; bits 5-15 are always set, since there are five.
;; Also: BUFUSE (D1541)
BuffersInUse = $024F

;; Each drive's flag, set when its BAM has changed and must be written.
;; Also: MDIRTY (D1541)
BamDirty = $0251

;; The directory search's last match, the file name's number, or $FF.
;; Also: ENTFND (D1541)
EntryFound = $0253

;; Set while a channel reads the directory as a program.
;; Also: DIRLST (D1541)
ListingActive = $0254

;; Set when the command channel's text is complete, for the idle loop to run.
;; Also: CMDWAT (D1541)
CommandWaiting = $0255

;; A bit per channel, set while it is free.
;; Also: LINUSE (D1541)
FreeChannels = $0256

;; Which entry of <ChannelBuffer> or <ChannelSecondBuffer> (its index plus 7) holds the active buffer.
;; Also: LBUSED (D1541)
ActiveBufferSlot = $0257

;; The record size of the relative file being opened or found.
;; Also: REC (D1541)
RecordSize = $0258

;; The track of the relative file's first side sector.
;; Also: TRKSS (D1541)
SideSectorTrack = $0259

;; Its sector.
;; Also: SECSS (D1541)
SideSectorSector = $025A

;; The last job each data buffer was given, for retries and its drive (Q4).
;; Also: LSTJOB (D1541)
LastJobs = $025B

;; Each channel's directory entry, its sector, to update at CLOSE.
;; Also: DSEC (D1541)
ChannelEntrySector = $0260

;; The entry's offset in that sector.
;; Also: DIND (D1541)
ChannelEntryIndex = $0266

;; The error LED's countdown, which the idle loop toggles the LED by; its second job, a command's held error, is
;; <PendingError>.
;; Also: ERWORD (D1541)
ErrorFlash = $026C

;; A command's held error: <ErrorFlash>'s byte, which a command that fails a check can set before it is reported (a
;; relative record's overflow, the parser's clashing bits). It is the same byte as the LED's countdown, which the
;; failure's flashing then sets, so CLOSE takes any non-zero value, a held error or a flashing LED, as an error.
PendingError = $026C

;; The LED bit to flash for the error, 0 for none.
;; Also: ERLED (D1541)
ErrorLed = $026D

.scope Files continued

;; The drive of the last program loaded.
;; Also: PRGDRV (D1541)
LastProgramDrive = $026E

;; Its first sector.
;; Also: PRGSEC (D1541)
LastProgramSector = $026F

.endscope


;; The channel of the file being written.
;; Also: WLINDX (D1541)
WriteChannel = $0270

;; Two bytes: a block count, a file's in the listing or the free total.
;; Also: NBTEMP (D1541)
BlockTotal = $0272

;; The length of the command in the command buffer.
;; Also: CMDSIZ (D1541)
CommandLength = $0274

.scope Commands continued

;; The command letter, or the character the parser looks for.
;; Also: CHAR (D1541)
Character = $0275

.endscope


;; The end of a name in the command buffer, its last index plus one.
;; Also: LIMIT (D1541)
StringEnd = $0276

;; The number of names before "=".
;; Also: F1CNT (D1541)
FirstStreamEnd = $0277

;; The number of names in all.
;; Also: F2CNT (D1541)
SecondStreamEnd = $0278

;; The number of the first name after "=".
;; Also: F2PTR (D1541)
SecondStreamStart = $0279

;; For each file name, where it starts in the command buffer, with the end after the last (6 entries).
;; Also: FILTBL (D1541)
FileNameStart = $027A

;; For each file name, the track of its file's first block once found, 0 if none.
;; Also: FILTRK (D1541)
FileNameTrack = $0280

.scope Commands continued

;; The block commands' numbers (channel, drive, track, sector, and B-P's position), which the parser leaves from here
;; on, one a byte: <FileNameSector>'s bytes, which name parsing uses otherwise.
Parameters = $0285

.endscope


;; Its sector; its second job, the block commands' numbers, is <Commands::Parameters>.
;; Also: FILSEC (D1541)
FileNameSector = $0285

;; Counts "*" and "?" while a name is parsed.
;; Also: PATFLG (D1541)
PatternFlag = $028A

.scope Commands continued

;; The command's shape as parsed, checked against its syntax image: bit 7 a pattern in the first names, bit 6 more than
;; one first name, bit 5 first names given, bits 3, 2 and 1 the same for the second names, bit 0 no second names (bit 4
;; is never set). No bit means a default drive.
;; Also: IMAGE (D1541)
Structure = $028B

.endscope


;; The drives still to search.
;; Also: DRVCNT (D1541)
DriveSearches = $028C

.scope Directory continued

;; Used only by the directory code (lookup and trnsfr's listing half): set while the search goes on to the other drive.
;; Also: DRVFLG (D1541)
DriveSearchFlag = $028D

.endscope


;; The last drive used without an error, the default.
;; Also: LSTDRV (D1541)
LastDrive = $028E

.scope Directory continued

;; Set once every name has been found.
;; Also: FOUND (D1541)
Found = $028F

;; The directory sector being searched.
;; Also: DIRSEC (D1541)
SearchSector = $0290

.endscope


;; The sector of the first free directory entry seen, 0 if none.
;; Also: DELSEC (D1541)
FreeEntrySector = $0291

;; That entry's offset.
;; Also: DELIND (D1541)
FreeEntryIndex = $0292

.scope Directory continued

;; 0 at the directory's last block.
;; Also: LSTBUF (D1541)
LastBlock = $0293

.endscope


;; The offset of the directory entry being looked at.
;; Also: INDEX (D1541)
EntryOffset = $0294

.scope Directory continued

;; The entries left in the directory sector.
;; Also: FILCNT (D1541)
EntriesLeft = $0295

.endscope


;; The file type a search must match, 0 for any.
;; Also: TYPFLG (D1541)
MatchType = $0296

.scope Files continued

;; OPEN's mode, one of MODE_ (read 0).
;; Also: MODE (D1541)
Mode = $0297

.endscope


;; Set to return a job's error to the caller instead of reporting it.
;; Also: JOBRTN (D1541)
JobErrorReturn = $0298

.scope Jobs continued

;; Recovery: the next entry of the head offset table.
;; Also: EPTR (D1541)
OffsetIndex = $0299

;; Recovery: the head's offset so far, to step it back.
;; Also: TOFF (D1541)
TotalOffset = $029A

.endscope

.scope Bam continued

;; Each drive's BAM image last used, so the other is swapped out.
;; Also: UBAM (D1541)
LastImage = $029B

;; The track of each of the four BAM images, two a drive, 0 for none.
;; Also: TBAM (D1541)
ImageTracks = $029D

;; Four tracks' BAM entries, four bytes each, held out of the BAM's buffer while they are worked on.
;; Also: BAM (D1541)
Images = $02A1

.endscope

.scope Directory continued

;; The listing line being built. (Q1 for the scope.)
;; Also: NAMBUF (D1541)
ListingLine = $02B1

.endscope


;; The error message, buffer 6, which the error channel reads.
;; Also: ERRBUF (D1541)
ErrorBuffer = $02D5

;; Non-zero to hold off writing the BAM; bit 7 then marks a write pending.
;; Also: WBAM (D1541)
BamWriteDeferred = $02F9

;; Each drive's free blocks, low byte.
;; Also: NDBL (D1541)
FreeBlocks = $02FA

;; The high bytes.
;; Also: NDBH (D1541)
FreeBlocksHigh = $02FC

;; Each drive's request to the controller to step the head a half track: 1 inward, $FF outward. The controller sets 2
;; when it accepts the request and starts the step; the step routine waits for the change, then clears it to 0. (The
;; listing's comment is wrong.)
;; Also: PHASE (D1541)
StepRequest = $02FE

;; Buffer 0, where formatting builds the headers.
;; Also: BUFF0 (D1541)
Buffer0 = $0300

;; The data buffers, buffer n at Buffers + $100 x n (Q4). Defined in both `lccvar` and `ramvarsf`.
;; Also: BUFS (D1541)
Buffers = $0300

;; Buffer 2, where formatting builds a sector's data.
;; Also: BUFF2 (D1541)
Buffer2 = $0500

.scope Controller continued

;; Formatting: the errors still allowed for the whole format, set to 10 once as it starts and counted down by each
;; error.
;; Also: CNT (D1541)
FormatRetries = $0620

;; Formatting's variables, in buffer 3; the rows after it are its bytes.
;; Also: FMTVAR (D1541)
FormatVariables = $0620

;; Formatting: the bytes of sync, and then of non-sync, written to time the track, adjusted until they match.
;; Also: NUM (D1541)
SegmentLength = $0621

;; Formatting: the tries left to read back a header.
;; Also: TRYS (D1541)
VerifyRetries = $0623

;; Formatting: the bytes the track holds, high byte first.
;; Also: TRAL (D1541)
TrackLength = $0624

;; Formatting: the smallest sector's size, then the gap each sector gets.
;; Also: DTRCK (D1541)
SectorGap = $0626

;; Formatting: the bytes left over when the track is divided into sectors. Nothing reads it; they are not put anywhere.
;; Also: REMDR (D1541)
GapRemainder = $0627

;; Formatting: the sector being built or checked.
;; Also: SECT (D1541)
FormatSector = $0628

.endscope


;; VIA 1's port B, the serial bus: data, clock and ATN in and out, ATN's acknowledge, and the device number's jumpers on
;; PB5-PB6.
;; Also: PB (D1541)
Via1PortB = $1800

;; VIA 1's port A, with CA1's handshake: read only to clear the ATN interrupt.
;; Also: PA1 (D1541)
Via1PortAHandshake = $1801

;; VIA 1's port B direction register.
;; Also: DDRB1 (D1541)
Via1DirectionB = $1802

;; VIA 1's port A direction register.
;; Also: DDRA1 (D1541)
Via1DirectionA = $1803

;; VIA 1's timer 1, low byte: read to clear its flag while formatting times the track.
;; Also: T1LC1 (D1541)
Via1Timer1 = $1804

;; VIA 1's timer 1, high byte: the format's 100 microseconds timer, the EOI wait, the LED's flash and the read's sync
;; timeout.
;; Also: T1HC1 (D1541), TIMER1 (D1541)
Via1Timer1High = $1805

;; VIA 1's timer 1 latch, low byte.
;; Also: T1LL1 (D1541)
Via1Timer1Latch = $1806

;; VIA 1's timer 1 latch, high byte.
;; Also: T1HL1 (D1541)
Via1Timer1LatchHigh = $1807

;; VIA 1's timer 2, low byte (not used).
;; Also: T2LC1 (D1541)
Via1Timer2 = $1808

;; VIA 1's timer 2, high byte (not used).
;; Also: T2HC1 (D1541)
Via1Timer2High = $1809

;; VIA 1's shift register (not used).
;; Also: SR1 (D1541)
Via1Shift = $180A

;; VIA 1's auxiliary control register: the format sets timer 1 free-running.
;; Also: ACR1 (D1541)
Via1AuxiliaryControl = $180B

;; VIA 1's peripheral control register: CA1, the ATN interrupt's edge.
;; Also: PCR1 (D1541)
Via1PeripheralControl = $180C

;; VIA 1's interrupt flags: ATN, and timer 1's timeouts.
;; Also: IFR1 (D1541)
Via1InterruptFlags = $180D

;; VIA 1's interrupt enable register: ATN's interrupt.
;; Also: IER1 (D1541)
Via1InterruptEnable = $180E

;; VIA 1's port A, without handshake (not used; the listing's photo sensor is not read).
;; Also: POTA1 (D1541)
Via1PortA = $180F

;; VIA 2's port B, as the drive's lines: stepper phase in bits 0-1, motor 2, LED 3, write protect 4, density 5-6, sync
;; 7.
;; Also: DSKCNT (D1541), LEDPRT (D1541)
DriveControl = $1C00

;; VIA 2's port A, with handshaking, as the GCR byte read from or written to the disk.
;; Also: DATA2 (D1541)
DiskData = $1C01

;; VIA 2's port B direction register.
;; Also: DDRB2 (D1541), LEDOUT (D1541)
Via2DirectionB = $1C02

;; VIA 2's port A direction register: all out to write, all in to read.
;; Also: DDRA2 (D1541)
Via2DirectionA = $1C03

;; VIA 2's timer 1, low byte: read to clear the controller's interrupt.
;; Also: T1LC2 (D1541)
Via2Timer1 = $1C04

;; VIA 2's timer 1, high byte: the stepper's speeding up and slowing down set the next interrupt's time.
;; Also: T1HC2 (D1541)
Via2Timer1High = $1C05

;; VIA 2's timer 1 latch, low byte.
;; Also: T1LL2 (D1541)
Via2Timer1Latch = $1C06

;; VIA 2's timer 1 latch, high byte: the interrupt's period, IRQ_PERIOD.
;; Also: T1HL2 (D1541)
Via2Timer1LatchHigh = $1C07

;; VIA 2's timer 2, low byte (not used; the listing calls it a latch).
;; Also: T2LL2 (D1541)
Via2Timer2 = $1C08

;; VIA 2's timer 2, high byte (not used).
;; Also: T2LH2 (D1541)
Via2Timer2High = $1C09

;; VIA 2's shift register (not used).
;; Also: SR2 (D1541)
Via2Shift = $1C0A

;; VIA 2's auxiliary control register: timer 1 free-running, port A latched.
;; Also: ACR2 (D1541)
Via2AuxiliaryControl = $1C0B

;; VIA 2's peripheral control register: CA2 lets byte ready reach the 6502's SO pin, CB2 selects reading or writing.
;; Also: PCR2 (D1541)
Via2PeripheralControl = $1C0C

;; VIA 2's interrupt flags: timer 1's, the controller's interrupt.
;; Also: IFR2 (D1541)
Via2InterruptFlags = $1C0D

;; VIA 2's interrupt enable register.
;; Also: IER2 (D1541)
Via2InterruptEnable = $1C0E

;; The $C000 chip's first byte, $97, chosen so that the start-up's sum of the chip's bytes comes to the chip's first
;; page, $C0.
;; Also: CCHKSM (D1541)
LowerRomChecksum = $C000

;; The $C000 chip's unused bytes to $C0FF, filled with $AA.
;; Also: FREEC0 (D1541)
PatchSpace = $C001

;; Lights the activity LED of the drive in <DriveNumber> in <DriveControl> and clears the other's, with interrupts off
;; meanwhile. The 1541 has one drive, so drive 1's LED bit is 0 and the lit one is always drive 0's.
;; In: DriveNumber = the drive, 0 or 1
;; Out: DriveControl = the drive's LED bit set and the other's cleared, with interrupts enabled
;; Keeps: X, Y
;; Also: SETLDS (D1541)
TurnOnActivityLed = $C100

.scope TurnOnActivityLed

;; Drive 0: lights its LED bit.
;; Also: LEDS0 (D1541)
Drive0 = $C110

;; Writes the new LED bits to <DriveControl>.
;; Also: LEDS1 (D1541)
Store = $C113

.endscope

;; The error channel: building and setting its message (number, text, track and sector), reporting errors and aborting
;; the command that caused one, and the activity LED's flashing while an error is held.
.scope Errors

;; Stops the error LED's flashing: clears <ErrorFlash> and <ErrorLed>. The LED itself is left as it is.
;; Out: ErrorFlash = 0, ErrorLed = 0
;; Keeps: X, Y
;; Also: ERROFF (D1541)
StopFlashing = $C123

;; Starts the error LED's flashing: <ErrorFlash> = 80 and <ErrorLed> = drive 0's LED bit from <LedMasks>, with that LED
;; on in <DriveControl>. Interrupts are off meanwhile, and enabled on return.
;; Out: ErrorFlash = $50, ErrorLed = the LED bit
;; Keeps: X, Y
;; Also: ERRON (D1541)
StartFlashing = $C12C

.endscope

.scope Commands continued

;; Runs the command in <CommandBuffer>. It clears <BamWriteDeferred>, takes <DriveNumber> from <LastDrive> and sets the
;; error channel to 00, OK. A string that arrived with an OPEN on a data channel (bit 7 of <SecondaryCommand> set,
;; channel not 15) is a file name, and goes to <Files::Open>. Any other is a command: its first letter is looked up in
;; <CommandLetters>, R, S and N have their names parsed first, and the handler is reached through <CommandRoutinesLow>
;; and <CommandRoutinesHigh>. Each handler ends the command itself.
;; Errors: 31 = SYNTAX ERROR, the letter is not a command's, through <Fail>
;; Also: PARSXQ (D1541)
Execute = $C146

.endscope

.scope Commands continued
.scope Execute

;; A command: the tables are cleared and the length set (<Prepare>), and the first letter goes to <Character>.
;; Also: PS05 (D1541)
CommandChannel = $C160

;; Looks for the letter in <CommandLetters>, from the last; none matches, and the command is a 31 SYNTAX ERROR.
;; Also: PS10 (D1541)
Search = $C16A

;; Found: <CommandNumber> = the command's index. From <FIRST_PARSED> on (R, S, N) the names are parsed first.
;; Also: PS20 (D1541)
Found = $C17A

;; Jumps to the handler's address from <CommandRoutinesLow> and <CommandRoutinesHigh>, through <Temporary>.
;; Also: PS30 (D1541)
Dispatch = $C184

.endscope
.endscope

.scope Commands continued

;; Ends a command successfully. It clears <BamWriteDeferred>, then ends as <Finish::KeepBamFlag> does.
;; Entry:
;;   KeepBamFlag = OPEN ends here, with <BamWriteDeferred> left as it is
;;   Report = the scratch command ends here, with its message number in A and the count in <Track>
;;   NoMessage = CLOSE ends here, with no message
;; Errors: <Fail> runs instead when <PendingError> holds an error
;; Also: ENDCMD (D1541)
Finish = $C194

.endscope

.scope Commands continued
.scope Finish

;; OPEN ends here: as <Finish>, but <BamWriteDeferred> is left as it is. If <PendingError> holds an error, <Fail>
;; ends the command; otherwise the message is 00, OK, with track 0 and sector 0.
;; Also: ENDSAV (D1541)
KeepBamFlag = $C199

;; The scratch command ends here: message A (1, `FILES SCRATCHED`) with <Track> as the count and Y as the sector.
;; The error LED stops flashing.
;; Also: SCREND (D1541)
Report = $C1A3

;; CLOSE ends here, with no message: <LastDrive> = <DriveNumber>, that drive's <NoDrive> flag is cleared,
;; <CommandBuffer> is cleared and both internal channels are freed.
;; Also: SCREN1 (D1541)
NoMessage = $C1AD

.endscope
.endscope

.scope Commands continued

;; Zeroes the <CommandBuffer>'s bytes, all <COMMAND_LENGTH_MAX> of them.
;; Out: CommandBuffer = 0 throughout
;; Keeps: X
;; Also: CLRCB (D1541)
ClearBuffer = $C1BD

.endscope

.scope Commands continued
.scope ClearBuffer

;; Each byte, from the last.
;; Also: CLRB2 (D1541)
Loop = $C1C1

.endscope
.endscope

.scope Commands continued

;; Ends a command with error A: track and sector 0 in the message, then the error channel's handling in <Errors::Abort>.
;; In: A = the error number
;; Errors: the error channel is set to A, through <Errors::Abort>, which does not return
;; Also: CMDERR (D1541)
Fail = $C1C8

;; Finds the drive of a string that names at most a drive (I, V, OPEN of "$"). <FileNameStart> is the place before the
;; ':', or 0 when there is none; then <FindDrive> sets <DriveNumber>.
;; Out: DriveNumber = the drive, Structure = $FF when none was given
;; Also: SIMPRS (D1541)
ParseDriveOnly = $C1D1

.endscope

.scope Commands continued
.scope ParseDriveOnly

;; Jumps to <FindDrive>.
;; Also: SP10 (D1541)
ToFindDrive = $C1E2

.endscope
.endscope

.scope Commands continued

;; Scans the string from its start for ':' (<ScanFor>).
;; Out: Y = the place just past it, or 0 with zero set when there is none; X = the commas before it
;; Also: PRSCLN (D1541)
FindColon = $C1E5

;; Works out the names of a string with ':' and perhaps '=': each name's start in <FileNameStart>, the counts in
;; <FirstStreamEnd> and <SecondStreamEnd>, <SecondStreamStart>, and <Structure>, the string's shape. Structure's bit 7
;; means a pattern in the first names, bit 6 more than one first name, bit 5 first names given; bits 3, 2 and 1 are the
;; same for the second names, and bit 0 means no second names. A bit that the command's byte of <CommandPatterns>
;; forbids is a syntax error.
;; Entry:
;;   AfterColon = with Y past the ':' and X its commas, as <FindColon> leaves them (C comes here)
;;   Equals = with <FileNameStart> set (<Files::LoadDirectory> comes here)
;; Errors:
;;   30 = SYNTAX ERROR, the shape is forbidden for the command; <PendingError> holds the clashing bits until the
;;     failure's flashing sets it
;;   34 = SYNTAX ERROR, no ':' or a ',' before it
;; Also: TAGCMD (D1541)
ParseNames = $C1EE

.endscope

.scope Commands continued
.scope ParseNames

;; No ':', or a ',' before it: 34 SYNTAX ERROR, no file given.
;; Also: TC25 (D1541)
NoName = $C1F3

;; With Y past the ':' and X its commas, as <FindColon> leaves them (C comes here): <FileNameStart> = the place
;; before the ':', where the drive is.
;; Also: TC30 (D1541)
AfterColon = $C1F8

;; With <FileNameStart> set (<Files::LoadDirectory> comes here): scans on for '='.
;; Also: TC35 (D1541)
Equals = $C200

;; Sets <Structure>'s bit 5 and bit 0, and bit 6 too if there is more than one name. <FirstStreamEnd> and
;; <SecondStreamEnd> are the names' count, so no second names yet. Bit 7 is set if any had a pattern, and
;; <PatternFlag> is cleared.
;; Also: TC40 (D1541)
FirstNames = $C20A

;; Y = 0 means no '='. Otherwise the second names' start goes into <FileNameStart>, <SecondStreamStart> =
;; <FirstStreamEnd>, and the rest of the string is scanned (for shifted RETURN, which ends it); <SecondStreamEnd> =
;; the names in all.
;; Also: TC50 (D1541)
SecondNames = $C228

;; Bit 2 if there is more than one second name.
;; Also: TC60 (D1541)
CountSecond = $C245

;; Bit 1 set and bit 0 cleared (one EOR does both), with bits 3 and 2.
;; Also: TC70 (D1541)
SecondGiven = $C24C

;; <Structure> against the command's byte of <CommandPatterns>: a bit in both is a syntax error. Otherwise returns.
;; Also: TC75 (D1541)
Check = $C254

;; <PendingError> = the clashing bits; 30 SYNTAX ERROR.
;; Also: TC80 (D1541)
BadSyntax = $C260

.endscope
.endscope

.scope Commands continued

;; Scans <CommandBuffer> from Y to <CommandLength> for the character A. On the way it puts the start of each name after
;; a ',' into <FileNameStart>+1,X and marks in <FileNamePattern> the names with '*' or '?' (<PatternFlag> counts them).
;; Each ',' passed adds 1 to X; when X reaches <FILE_NAME_COUNT>-1 the scan stops as if the character were not there.
;; <FileNameStart>+1,X = <CommandLength>, the end of the last name.
;; In: A = the character to find, X = the index of the name being scanned, Y = where to start
;; Out: Y = the place just past the character, or 0 with zero set when it was not found; X = X in + the commas passed
;; Also: PARSE (D1541)
ScanFor = $C268

.endscope

.scope Commands continued
.scope ScanFor

;; The next character; the string's end is the not-found case.
;; Also: PR10 (D1541)
Next = $C26B

;; '*' or '?': <PatternFlag> counts it.
;; Also: PR20 (D1541)
Pattern = $C280

;; A ',' ends a name: the next one's start goes into <FileNameStart>+1,X.
;; Also: PR25 (D1541)
Comma = $C283

;; X on; at <FILE_NAME_COUNT>-1 names it stops as not found.
;; Also: PR28 (D1541)
NextName = $C299

;; Not found: Y = 0.
;; Also: PR30 (D1541)
NotFound = $C29E

;; The last name's end, <CommandLength>, goes into <FileNameStart>+1,X, with its pattern mark.
;; Also: PR35 (D1541)
Found = $C2A0

;; A = Y, with zero set if it is 0.
;; Also: PR40 (D1541)
Return = $C2B1

.endscope
.endscope

.scope Commands continued

;; Sets <CommandLength> from the command buffer's count (<CommandPointer>), without a RETURN at the end (or one before
;; the last character). More than <COMMAND_LENGTH_MAX> characters is a 32 SYNTAX ERROR, line too long, with
;; <CommandNumber> = $FF. Then falls into <Prepare::ClearTables>.
;; Entry:
;;   ClearTables = clears the buffer's count, the record size, file type and match type, the name counters,
;;   <PatternFlag> and <PendingError>, and the file name tables; <Files::LoadDirectory> enters here to search by
;;   name alone
;; Out: Y = 0 at ClearTables, A = 0
;; Errors: 32 = SYNTAX ERROR, the command is too long, through <Fail>
;; Also: CMDSET (D1541)
Prepare = $C2B3

.endscope

.scope Commands continued
.scope Prepare

;; No RETURN: the whole count.
;; Also: CS07 (D1541)
Whole = $C2CA

;; <CommandLength> = Y, and the length is checked.
;; Also: CS08 (D1541)
SetSize = $C2CB

;; Clears the buffer's count, <RecordSize>, <FileType>, <MatchType>, <NameIndex>, <SecondStreamStart>,
;; <FirstStreamEnd>, <SecondStreamEnd>, <PatternFlag> and <PendingError>, and the <FILE_NAME_COUNT> entries of each
;; file name table (<FileNameStart>, <FileNameEntrySector>, <FileNameEntryIndex>, <FileNameDrive>,
;; <FileNamePattern>, <FileNameTrack> and <FileNameSector>). <Files::LoadDirectory> enters here to search by name
;; alone.
;; Also: CMDRST (D1541)
ClearTables = $C2DC

;; Each table's entry X-1, from the last.
;; Also: CS10 (D1541)
ClearEntry = $C2FD

.endscope
.endscope

.scope Commands continued

;; Takes only the first name: <FirstStreamEnd> = <SecondStreamEnd>, and <SecondStreamEnd> and <SecondStreamStart> = 1.
;; Falls into <SetDrives>.
;; Also: ONEDRV (D1541)
SetFirstDrive = $C312

;; Sets each name's drive, for names 0 to <SecondStreamEnd>-1: <DriveOfName>'s drive goes into <FileNameDrive>, bit 7
;; set if it was not given, and <FileNameStart> is moved past its ':'. The defaults are drive 0, whatever <LastDrive>
;; holds.
;; Out: FileNameDrive, FileNameStart = for every name
;; Also: ALLDRS (D1541)
SetDrives = $C320

.endscope

.scope Commands continued
.scope SetDrives

;; Each name, <NameIndex> keeping the index.
;; Also: AD10 (D1541)
Next = $C325

.endscope
.endscope

.scope Commands continued

;; Finds the drive in a name. A "0:" or "1:" there gives its drive; a ':' alone, or a letter before ':', gives drive 0;
;; a name with no ':' gives drive 0 with bit 7 set, defaulted. The listing says Y comes in as the default drive, but the
;; code sets it to 0, so only the defaults are forced to drive 0.
;; In: A = the place of a name in <CommandBuffer>
;; Out: Y = the drive, A = the place past the ':' when there is one, else the place as it came in
;; Also: SETDRV (D1541)
DriveOfName = $C33C

.endscope

.scope Commands continued
.scope DriveOfName

;; Drive 0, not marked as defaulted.
;; Also: SD20 (D1541)
Default = $C34C

;; Bit 0 is the drive ('0' or '1', or 0).
;; Also: SD22 (D1541)
Number = $C34D

;; Y = the drive, A = the place.
;; Also: SD24 (D1541)
Return = $C34F

;; A ':' after the first character: the character before it, '0' or '1', is the drive.
;; Also: SD40 (D1541)
Colon = $C352

;; No ':' after the name: drive 0 with bit 7 set, defaulted. The listing writes it as an equate (`=*`), but it is a
;; label.
;; Also: SD50 (D1541)
NoColon = $C361

.endscope
.endscope

.scope Commands continued

;; Sets <DriveNumber> for a command with at most a drive, from the character at <FileNameStart> or else the string's
;; last character, '0' or '1'. With neither, the drive is 0 and <Structure> = $FF. Then lights the drive's LED
;; (<TurnOnActivityLed>), which returns to the caller.
;; Out: DriveNumber = the drive
;; Also: SETANY (D1541)
FindDrive = $C368

.endscope

.scope Commands continued
.scope FindDrive

;; Tests the character at Y; the next try is the last character.
;; Also: SA05 (D1541)
Try = $C370

;; No drive given: <Structure> = $FF, drive 0.
;; Also: SA10 (D1541)
Default = $C383

;; <DriveNumber> = bit 0, and the LED.
;; Also: SA20 (D1541)
Found = $C388

.endscope
.endscope

.scope Directory continued

;; Changes <DriveNumber> to the other drive, 0 or 1.
;; In: DriveNumber = the drive
;; Out: DriveNumber = the other drive
;; Keeps: X, Y
;; Also: TOGDRV (D1541)
ToggleDrive = $C38F

.endscope

.scope Commands continued

;; Takes the file type off the names. With second names, the last is taken off (<SecondStreamEnd> down one) as a file
;; type: its first letter is looked up in <TypeFirstLetters> and <MatchType> = the type's number. Without second names,
;; or for a letter not there, <MatchType> = 0 (S0:name=P scratches only programs).
;; Out: MatchType = the type, or 0
;; Also: FS1SET (D1541)
TakeType = $C398

.endscope

.scope Commands continued
.scope TakeType

;; Each type letter but the first (D), from the last.
;; Also: FS10 (D1541)
Search = $C3B0

;; <MatchType> = Y.
;; Also: FS15 (D1541)
Store = $C3B8

.endscope
.endscope

.scope Commands continued

;; Tells whether a character is '0' or '1'.
;; In: A = a character
;; Out: A = 0 or 1 for '0' or '1' with negative clear; any other character comes back with bit 7 set and negative set
;; Also: TST0V1 (D1541)
DriveDigit = $C3BD

.endscope

.scope Commands continued
.scope DriveDigit

;; Keeps bits 7 and 0.
;; Also: T0V1 (D1541)
Mask = $C3C7

.endscope
.endscope

.scope Directory continued

;; Sets <DriveSearches> and <DriveNumber>, the drives to search for the stream's names, from the drives they name
;; (<FileNameDrive>, through <SearchOrder>). Each drive is checked for a new disk (<Bam::AutoInitialize>) and left out
;; if it has none; when neither has one, the error is 74, DRIVE NOT READY. Ends by turning on the LED.
;; Errors: 74 = DRIVE NOT READY, no drive searched has a disk, through <Commands::Fail>
;; Also: OPTSCH (D1541)
ChooseDrives = $C3CA

.endscope

.scope Directory continued
.scope ChooseDrives

;; Each name, from the last: adds its drive bit to the mask on the stack.
;; Also: OS10 (D1541)
NextName = $C3D5

;; Drive 1's bit is the one for drive 0 shifted once.
;; Also: OS15 (D1541)
DriveBit = $C3E8

;; The mask picks <SearchOrder>'s entry; <DriveSearches> is its bits 0 and 1.
;; Also: OS30 (D1541)
Choose = $C3EF

;; <DriveNumber> = bit 0 of A. With one drive to search, it is checked alone.
;; Also: OS35 (D1541)
SetDrive = $C400

;; 74 DRIVE NOT READY.
;; Also: OS45 (D1541)
NotReady = $C41B

;; The first drive has a disk: the other is checked too (<DriveNumber> put back), and left out of the search if it
;; has none.
;; Also: OS50 (D1541)
CheckOther = $C420

;; One drive: error 74 if it has no disk.
;; Also: OS60 (D1541)
OneDrive = $C434

;; On to <TurnOnActivityLed>, which returns to the caller.
;; Also: OS70 (D1541)
Done = $C439

;; Bit 6 clear: the entry's bit 7 is the drive to start on.
;; Also: OS40 (D1541)
FixedDrive = $C43C

.endscope
.endscope

.scope Directory continued

;; For each mask of drives the names ask for (bits 0 and 1 name them, bits 2 and 3 by default): bits 0 and 1 are the
;; drives after the first to search, bit 6 set means start on the first name's drive, else bit 7 is the drive.
;; Also: SCHTBL (D1541)
SearchOrder = $C440

;; Looks up every name of the stream on the drives <ChooseDrives> picks, filling the tables (<FileNameTrack>,
;; <FileNameSector>, <FileNamePattern>, <FileNameEntrySector>, <FileNameEntryIndex>) for each found. <Found> is nonzero
;; once all are.
;; Out: Found = nonzero when every name was found
;; Also: LOOKUP (D1541)
FindAll = $C44F

.endscope

.scope Directory continued
.scope FindAll

;; A search from the drive's first directory block (<FreeEntryIndex> = 0: entries in use only).
;; Also: LK05 (D1541)
SearchDrive = $C452

;; The directory is used up: on to the other drive, if <DriveSearches> says so.
;; Also: LK10 (D1541)
NextDrive = $C45C

;; <DriveSearchFlag> set, the drive toggled and its LED on.
;; Also: LK15 (D1541)
OtherDrive = $C462

;; The next entry in use; zero set at the directory's end.
;; Also: LK20 (D1541)
NextEntry = $C470

;; The entry against the names not yet found.
;; Also: LK25 (D1541)
Compare = $C475

;; When no name matched (<EntryFound> negative) the next entry follows; otherwise the same entry again, for the
;; other names.
;; Also: LK26 (D1541)
NotAllFound = $C47E

;; The end of the directory: if not all are found, the other drive.
;; Also: LK30 (D1541)
EndOfDirectory = $C485

.endscope
.endscope

.scope Directory continued

;; Finds the next entry that matches any name of the stream, after the one last found, whose sector (<SearchSector>) is
;; read again; its details go into the tables. The three find routines share one body.
;; Entry:
;;   First = finds the first matching entry, from the start of the directory (<Files::Open> and the scratch command
;;   enter here)
;;   Next = goes on with the search without reading the sector again (the transfer code enters here)
;; Out: EntryFound = the matching name's index, or negative for none
;; Also: FFRE (D1541)
FindFile = $C48B

.endscope

.scope Directory continued
.scope FindFile

;; <DriveSearchFlag> set, the drive toggled and its LED on, then a search from its start.
;; Also: FF15 (D1541)
OtherDrive = $C492

;; Finds the first matching entry, from the start of the directory (<Files::Open> and the scratch command enter
;; here).
;; Also: FFST (D1541)
First = $C49D

;; Done if <Found> says so, else the other drive, if <DriveSearches> has one left.
;; Also: FF10 (D1541)
EndOfDirectory = $C4AA

;; Finds the next matching entry, going on with the search without reading the sector again (the transfer code
;; enters here).
;; Also: FNDFIL (D1541)
Next = $C4B5

;; The entry against the names; no match, and not all found: the next entry.
;; Also: FF25 (D1541)
Compare = $C4BA

;; A match: with <MatchType> set, its type must be that one, or the search goes on.
;; Also: FF30 (D1541)
CheckType = $C4C9

;; Returns.
;; Also: FF40 (D1541)
Done = $C4D7

.endscope
.endscope

.scope Directory continued

;; Compares the entry at <BufferPointer> with each name of the stream not yet found, on its drive, with '?' and '*' as
;; patterns. On a match <EntryFound> = the name's index, and the name's tables get the entry's type, track, sector,
;; place and record size. Falls into <NextUnfound>.
;; Out: EntryFound = the matching name's index, or $FF for none
;; Also: COMPAR (D1541)
MatchEntry = $C4D8

.endscope

.scope Directory continued
.scope MatchEntry

;; Every name found: returns.
;; Also: CP02 (D1541)
Done = $C4E6

;; The next name not yet found.
;; Also: CP05 (D1541)
NextName = $C4E7

;; The name's drive must be this one, or a default drive while both are searched.
;; Also: CP10 (D1541)
CheckDrive = $C4EC

;; From the name's start (<FileNameStart>, <StringEnd> for its end) and the entry's byte 3.
;; Also: CP20 (D1541)
CompareName = $C4FE

;; A character that differs fails, unless it is '?' and the entry's name has not ended (shifted space).
;; Also: CP30 (D1541)
CompareCharacter = $C50A

;; Both indexes on.
;; Also: CP32 (D1541)
NextCharacter = $C51B

;; At the pattern's end (<StringEnd>), or a '*' that matches the rest.
;; Also: CP33 (D1541)
CheckPattern = $C51D

;; The pattern ended: the entry's name must end there too (16 characters or a shifted space).
;; Also: CP34 (D1541)
EndOfPattern = $C52B

;; A match: <EntryFound>, <PatternFlag>, <FileNameEntryIndex> and <FileNameEntrySector> for it.
;; Also: CP40 (D1541)
Matched = $C535

;; <FileNamePattern> = the entry's type with its locked bit, bit 5 set for a file not closed, and the name's pattern
;; bit kept; then the drive, the first track and sector, and the record size if <RecordSize> has none.
;; Also: CP42 (D1541)
StoreType = $C55C

.endscope
.endscope

.scope Directory continued

;; Sets <Found> to 0 if some name of the stream is still unfound, else leaves it $FF. Starts from the last name;
;; <NextUnfound::Continue> goes on from the one before the current. <MatchEntry> falls in here at the end of its
;; comparison.
;; Entry:
;;   Continue = from the name before <SecondStreamStart> (<MatchEntry> enters here for its next name)
;; Out: Found = 0 if a name is unfound, else $FF; zero set at Continue when no name is left
;; Also: CP50 (D1541), CMPCHK (D1541)
NextUnfound = $C589

.endscope

.scope Directory continued
.scope NextUnfound

;; From the name before <SecondStreamStart>.
;; Also: CC10 (D1541)
Continue = $C594

;; A pattern always counts as not found; a name with a track is found.
;; Also: CC15 (D1541)
Check = $C59A

;; Not found: <Found> = 0.
;; Also: CC20 (D1541)
NotFound = $C5A6

.endscope
.endscope

.scope Directory continued

;; Starts a search at the directory's first block (track <DirectoryTrack>, sector 1) through the internal read channel,
;; and returns the first entry. That is one in use (zero clear, <EntryOffset> and <SearchSector> set) or, with
;; <FreeEntryIndex> set to ask for them, the first deleted one; zero is set at the directory's end. <FreeEntrySector> =
;; the first deleted entry's sector.
;; Entry:
;;   Again = reads the sector of the entry last returned again, and goes on from it (<Directory::Validate> and
;;   <FindFile> enter here)
;;   Next = the entry after the last returned, <EntryFound> cleared (<FindAll>, <FindFile> and <AddEntry> enter here)
;; Out: zero = clear when an entry is returned, BufferPointer = the entry
;; Also: SRCHST (D1541)
Search = $C5AC

.endscope

.scope Directory continued
.scope Search

;; Zero set (the end) when the last block (<LastBlock> 0) is used up.
;; Also: SR10 (D1541)
NextBlock = $C5C4

;; Eight entries; <LastBlock> = the block's link track.
;; Also: SR15 (D1541)
ReadBlock = $C5CA

;; The entry at the pointer: type 0 is a deleted one, noted in <FreeEntrySector> the first time, and returned if
;; <FreeEntryIndex> asks for deleted entries.
;; Also: SR20 (D1541)
NextEntry = $C5D7

;; An entry in use: returned, unless <FreeEntryIndex> = 1 asks only for deleted ones.
;; Also: SR30 (D1541)
InUse = $C5FB

;; Reads the sector of the entry last returned (<SearchSector>) again, and goes on from it (<EntryOffset>); Validate
;; and <FindFile> enter here.
;; Also: SRRE (D1541)
Again = $C604

;; The entry after the last returned, <EntryFound> cleared (<FindAll>, <FindFile> and <Directory::AddEntry> enter
;; here).
;; Also: SEARCH (D1541)
Next = $C617

;; The block's eighth entry was the last: the next block (<Files::FollowLink>).
;; Also: SR40 (D1541)
EndOfBlock = $C629

;; <EntryOffset> and <SearchSector> = the entry's place; zero clear.
;; Also: SR50 (D1541)
Found = $C62F

.endscope
.endscope

.scope Bam continued

;; Initializes a drive whose disk has changed (bit 0 of <DiskChanged>), unless <AutoInitializeOff> turns it off. A drive
;; whose seek finds no disk (job results 2, 3 and $0F: no header, no sync, not ready; the listing's comments swap the
;; first two) is marked in <NoDrive> instead.
;; In: DriveNumber = the drive
;; Out: A = the drive's <NoDrive> flag, zero set when it has a disk
;; Also: AUTOI (D1541)
AutoInitialize = $C63D

.endscope

.scope Bam continued
.scope AutoInitialize

;; <NoDrive> = Y; a drive with a disk is initialized.
;; Also: AUTO1 (D1541)
SetNoDrive = $C65F

;; A = <NoDrive> for <DriveNumber>.
;; Also: AUTO2 (D1541)
Done = $C669

.endscope
.endscope

.scope Commands continued

;; Copies the name at X in <CommandBuffer> (to ',' or '=', at most 16 characters) into buffer Y at its pointer, then
;; pads it with shifted spaces ($A0) to A characters.
;; In: A = the field's length, X = the name's place, Y = the buffer's number
;; Also: TRNAME (D1541)
CopyName = $C66E

.endscope

.scope Commands continued
.scope CopyName

;; Each shifted space.
;; Also: TN10 (D1541)
Pad = $C681

;; Returns; the name filled the field.
;; Also: TN20 (D1541)
Return = $C687

.endscope
.endscope

.scope Commands continued

;; Sets <BufferPointer> to the pointer of buffer Y and copies <CommandBuffer> from X up to <StringEnd> there, stopping
;; at the buffer's end.
;; In: X = the place in <CommandBuffer>, Y = the buffer's number
;; Out: Y = the characters copied
;; Also: TRCMBF (D1541)
CopyToBuffer = $C688

.endscope

.scope Commands continued
.scope CopyToBuffer

;; Each character.
;; Also: TR10 (D1541)
Loop = $C697

;; Returns.
;; Also: TR20 (D1541)
Return = $C6A5

.endscope
.endscope

.scope Commands continued

;; Finds where the name at X ends: <StringEnd> = the place of the ',' or '=' that ends it, or the string's end, at most
;; 16 characters on; <StringLength> = its length.
;; In: X = the name's place in <CommandBuffer>
;; Keeps: X
;; Also: FNDLMT (D1541)
FindNameEnd = $C6A6

.endscope

.scope Commands continued
.scope FindNameEnd

;; Each character.
;; Also: FL05 (D1541)
Next = $C6AD

;; <StringEnd> set; X back.
;; Also: FL10 (D1541)
Done = $C6C8

.endscope
.endscope

.scope Directory continued

;; Builds the directory listing's next line in <ListingLine> (<BuildLine>), keeping <SecondaryAddress> and <Channel>
;; across it.
;; Out: carry = clear after the last line
;; Also: GETNAM (D1541)
NextLine = $C6CE

;; Builds the next line on the internal read channel: the next entry's line or, after the last, the blocks-free line
;; (carry clear). <DriveSearchFlag> steps a two-drive listing through a drive's free line and the next drive's header.
;; Out: carry = clear after the last line
;; Also: GNSUB (D1541)
BuildLine = $C6DE

.endscope

.scope Directory continued
.scope BuildLine

;; An entry: <DriveSearchFlag> 0 means its line.
;; Also: GN05 (D1541)
More = $C6F7

;; <DriveSearchFlag> counts down: at 0, this drive's blocks-free line (the other drive's <DriveNumber> for the
;; count) and carry set; otherwise the next header.
;; Also: GN050 (D1541)
Pending = $C6FC

;; A drive's header line (<HeaderLine>), with <DriveSearchFlag> and the line number's high byte cleared; carry set.
;; Also: GN051 (D1541)
Header = $C70E

;; A file's line: the blocks (entry bytes 28 and 29) as its line number in <BlockTotal>, and X where the name ends,
;; one place less for 10 or more blocks and another for 100 or more, so the names line up.
;; Also: GN10 (D1541)
Entry = $C71B

;; The low byte of the block count.
;; Also: GN12 (D1541)
Low = $C728

;; <ListingLine> blanked; the entry's type byte: '<' after a locked file (bit 6), then its three letters from
;; <TypeFirstLetters>, <TypeSecondLetters> and <TypeThirdLetters>.
;; Also: GN14 (D1541)
Type = $C73C

;; The type's three letters, backwards.
;; Also: GN15 (D1541)
TypeLetters = $C74A

;; A '*' before the type of a file never closed (bit 7 clear), a space, then the 16 characters of the name,
;; backwards.
;; Also: GN20 (D1541)
Name = $C76B

;; Each character, from the 16th.
;; Also: GN22 (D1541)
NameCharacters = $C773

;; A '"' before the name, then a search for its end: a shifted space, a '"' or the line's end.
;; Also: GN30 (D1541)
Quote = $C783

;; The closing '"'.
;; Also: GN35 (D1541)
CloseQuote = $C793

;; Bit 7 off for the rest, so shifted spaces print as spaces.
;; Also: GN37 (D1541)
Unshift = $C798

;; The next matching entry (<FindFile::Next>); carry set.
;; Also: GN40 (D1541)
NextEntry = $C7A7

.endscope
.endscope

.scope Directory continued

;; Fills <ListingLine>'s `LISTING_TEXT_LENGTH` bytes with spaces.
;; Also: BLKNB (D1541)
BlankLine = $C7AC

.endscope

.scope Directory continued
.scope BlankLine

;; Each byte, from the last.
;; Also: BLKNB1 (D1541)
Loop = $C7B0

.endscope
.endscope

.scope Directory continued

;; Builds the listing's header line from the BAM, read first: the drive as the line number, reverse on ($12), then the
;; disk name in quotes, its ID and its format, shifted spaces shown as spaces. A missing last format character is shown
;; as '1'.
;; Also: NEWDIR (D1541)
HeaderLine = $C7B7

.endscope

.scope Directory continued
.scope HeaderLine

;; Each byte down to the first: a shifted space becomes a space.
;; Also: ND15 (D1541)
Next = $C7E5

;; Into <ListingLine>+2 on.
;; Also: ND20 (D1541)
Store = $C7ED

.endscope
.endscope

.scope Directory continued

;; Builds the line `BLOCKS FREE.` in <ListingLine>, with the free count as its line number (<Bam::CopyFreeBlocks>).
;; Also: MSGFRE (D1541)
FreeLine = $C806

.endscope

.scope Directory continued
.scope FreeLine

;; Each character, from the last.
;; Also: MSG1 (D1541)
Loop = $C80B

.endscope
.endscope

.scope Directory continued

;; The text `BLOCKS FREE.`, `BLOCKS_FREE_LENGTH` characters.
;; Also: FREMSG (D1541)
FreeText = $C817

.endscope

.scope Commands continued

;; S: scratches (deletes) files. A type filter (<TakeType>), the drives, then each matching entry, unless its file is
;; open or locked (bit 6): the entry is cleared and written, a relative file's side-sector chain freed, then the file's
;; chain, unless the file was never closed. Ends with message 01, `FILES SCRATCHED`, <Track> the count. Reached through
;; the command table.
;; Also: SCRTCH (D1541)
Scratch = $C823

.endscope

.scope Commands continued
.scope Scratch

;; An entry that matches: open or locked is left.
;; Also: SC15 (D1541)
Match = $C835

;; The file's own chain from <FileNameTrack> and <FileNameSector>, unless <FileNamePattern>'s bit 5 says it was
;; never closed.
;; Also: SC17 (D1541)
Chain = $C855

;; <Work0>, the count, up one.
;; Also: SC20 (D1541)
Count = $C86B

;; The next match (<Directory::FindFile>).
;; Also: SC25 (D1541)
NextMatch = $C86D

;; <Track> = the count; to <Finish::Report> with message 1.
;; Also: SC30 (D1541)
Done = $C872

.endscope
.endscope

.scope Bam continued

;; Frees a file's blocks from <Track> and <Sector> along their links: each is freed in the BAM and read for the next
;; link, on the internal read channel, with <BamWriteDeferred>'s bit 6 set while the BAM is in memory. At the last block
;; the BAM is written out and the channel freed. CLOSE uses it for a replaced file.
;; In: Track, Sector = the file's first block
;; Also: DELFIL (D1541)
FreeChain = $C87D

.endscope

.scope Bam continued
.scope FreeChain

;; Each block: the link at its start goes into <Track> and <Sector>; track 0 is the last. One address with the
;; listing's DEL2, so both names are given.
;; Also: DEL10 (D1541), DEL2 (D1541)
Next = $C894

;; Frees the next block and reads it.
;; Also: DEL1 (D1541)
FreeNext = $C8AD

.endscope
.endscope

.scope Directory continued

;; Gives the directory entry at <BufferPointer> type 0 (deleted), and writes its sector and waits for it.
;; In: BufferPointer = the entry
;; Also: DELDIR (D1541)
DeleteEntry = $C8B6

.endscope

.scope Commands continued

;; D: there is no second drive to copy to, so it is always a 31 SYNTAX ERROR. A C without ':' comes here too. Reached
;; through the command table.
;; Errors: 31 = SYNTAX ERROR, through <Fail>
;; Also: DUPLCT (D1541)
Duplicate = $C8C1

;; Formats the disk of <DriveNumber>. It puts a JMP to the controller's format routine (<Controller::Format>) at the
;; start of buffer 3 ($0600), gives buffer 3 the execute job for the drive and waits for it. A result of 2 or more is
;; reported as error 3 whatever the job's code, 21 READ ERROR. The ROM's vector at $FFE6 (<FormatVector>) points here
;; too.
;; In: DriveNumber = the drive
;; Errors: 21 = READ ERROR, the job's result is 2 or more, through <Errors::JobError>
;; Also: FORMAT (D1541)
Format = $C8C6

.endscope

.scope Commands continued
.scope Format

;; Until the job's bit 7 clears.
;; Also: FMT105 (D1541)
Wait = $C8E0

;; Done.
;; Also: FMT110 (D1541)
Return = $C8EF

.endscope
.endscope

.scope Commands continued

;; C: copies files. The BAM's buffer and the channels are freed (the BAM marked out of memory), the ':' is found
;; (without one, <Duplicate>'s error), the names are parsed with their drives; one destination name without patterns is
;; needed, else error 30; then <CopyFiles>. When none of <Structure>'s bits 6, 4, 2 and 0 is set (one destination, one
;; source) it also tests whether the destination name starts with '*'. A '*' sets bit 7, which the check at NoPatterns
;; (AND #%11011001) rejects anyway, so that test is redundant. Reached through the command table.
;; Errors:
;;   30 = SYNTAX ERROR, the names' shape is wrong, through <Fail>
;;   31 = SYNTAX ERROR, no ':', through <Duplicate>
;;   34 = SYNTAX ERROR, a ',' before the ':', through <ParseNames::AfterColon> and <ParseNames::NoName>
;; Also: DSKCPY (D1541)
Copy = $C8F0

.endscope

.scope Commands continued
.scope Copy

;; The names (<ParseNames::AfterColon>) and their drives.
;; Also: DX0000 (D1541)
Parse = $C90C

;; 30 SYNTAX ERROR.
;; Also: DX0010 (D1541)
BadSyntax = $C923

;; <Structure>: no pattern, one destination, second names given; then <CopyFiles>.
;; Also: DX0020 (D1541)
NoPatterns = $C928

.endscope
.endscope

.scope Commands continued

;; Not reached: what is left of copying a whole disk (the rest is commented out in the listing). It clears <RecordSize>,
;; <DriveSearches> and the first two <FileNameTrack> entries, sets <DriveNumber> from the second name's drive and
;; <FreeEntrySector> nonzero, and moves the second name's place to the first. Kept, since its bytes are in the ROM.
;; Also: PUPS1 (D1541)
SetUpCopyAll = $C932

;; Looks the names up. With two or more sources, the first of which is the destination itself (same drive, entry sector
;; and index), the rest are appended to it; a relative file or a program cannot be (64 `FILE TYPE MISMATCH`). Otherwise
;; <CreateCopy> makes a new file. Then <Finish>.
;; Errors:
;;   62 = `FILE NOT FOUND`, a source is missing, through <CheckSources>
;;   63 = `FILE EXISTS`, a destination exists, through <CheckFiles>
;;   64 = `FILE TYPE MISMATCH`, the destination to append to is a relative file or a program
;; Also: COPY (D1541)
CopyFiles = $C952

.endscope

.scope Commands continued
.scope CopyFiles

;; 64 `FILE TYPE MISMATCH`.
;; Also: COP01 (D1541)
Mismatch = $C982

;; APPEND: the destination's channel is moved from the internal read address to the write one, positioned at its
;; end, then <CreateCopy::CopySources> goes on from the second source.
;; Also: COP05 (D1541)
Append = $C987

;; An ordinary copy: <CreateCopy>, then <Finish>.
;; Also: COP10 (D1541)
ToNew = $C9A1

.endscope
.endscope

.scope Commands continued

;; Makes a new file from the sources. The sources must exist and the destination not (<CheckFiles>); the destination is
;; opened on the internal write channel and added to the directory; then each source is copied.
;; Entry:
;;   CopySources = for each source from X (<SecondStreamStart>) to <SecondStreamEnd>-1
;; In: X = the first source, at CopySources
;; Also: CY (D1541)
CreateCopy = $C9A7

.endscope

.scope Commands continued
.scope CreateCopy

;; For each source from X to <SecondStreamEnd>-1: it is opened (<OpenSource>), a relative one's records are made
;; first (<CopyRelative>), then its bytes are put to the write channel; the write channel is closed after the last.
;; Also: CY10 (D1541)
CopySources = $C9B9

;; <MoreBytes> = 'not the end'.
;; Also: CY10A (D1541)
Start = $C9CE

;; The byte to the write channel.
;; Also: CY15 (D1541)
Put = $C9D5

;; The next byte (<GetInternalByte>), until the last-record flag is set.
;; Also: CY20 (D1541)
NextByte = $C9D8

;; The next source, if any; else the copy's channel and file are closed.
;; Also: CY30 (D1541)
NextFile = $C9EA

.endscope
.endscope

.scope Commands continued

;; Opens source <SecondStreamStart> for reading on the internal channel: its drive, its entry (the directory track,
;; <FileNameEntrySector>, <FileNameEntryIndex>), <FileType> from <FileNamePattern>, then <Files::OpenRead>. The pointer
;; is set to its first data byte (1 for a relative file, 2 for others).
;; Also: OPIRFL (D1541)
OpenSource = $C9FA

.endscope

.scope Commands continued
.scope OpenSource

;; The pointer to Y.
;; Also: OPIR10 (D1541)
SetPointer = $CA31

.endscope
.endscope

.scope Commands continued

;; Reads the next byte of the internal read channel into <DataByte>; falls into AnyChannel.
;; Entry:
;;   AnyChannel = the same from the channel <SecondaryAddress> selects (APPEND comes here)
;; Out: DataByte = the byte, MoreBytes = 0 if it was the last
;; Also: GIBYTE (D1541)
GetInternalByte = $CA35

.endscope

.scope Commands continued
.scope GetInternalByte

;; The same from the channel <SecondaryAddress> selects (APPEND comes here): <DataByte> = the byte, <MoreBytes> = 0
;; if it was the last, and then, for a file that is not relative, the channel's last-record flag is set.
;; Also: GCBYTE (D1541)
AnyChannel = $CA39

;; Returns.
;; Also: GIB20 (D1541)
Return = $CA52

.endscope
.endscope

.scope Commands continued

;; A relative source: finds the last side sector of the source and of the copy, then adds records to the copy
;; (<Relative::AddBlocks::CheckRoom>) until it is as long as the source.
;; Also: CYEXT (D1541)
CopyRelative = $CA53

;; R: renames a file. Both names' drives (both drives are searched if they differ) are looked up; the old name must
;; exist and the new not (<CheckFiles>). The old entry's sector is read, the new name written over the old (16
;; characters, padded), and the sector written back. Reached through the command table.
;; Errors:
;;   62 = `FILE NOT FOUND`, the old name does not exist, through <CheckFiles>
;;   63 = `FILE EXISTS`, the new name does, through <CheckFiles>
;; Also: RENAME (D1541)
Rename = $CA88

.endscope

.scope Commands continued
.scope Rename

;; <FileNameDrive> set; both names looked up.
;; Also: RN10 (D1541)
LookUp = $CA97

.endscope
.endscope

.scope Commands continued

;; Checks the sources of a copy or rename. <FileType> = the first source's type; each source, <SecondStreamEnd>-1 down
;; to <FirstStreamEnd>, must have been found (<FileNameTrack> not 0).
;; Out: X = <FirstStreamEnd> - 1
;; Errors: 62 = `FILE NOT FOUND`, a source was not found, through <Fail>
;; Also: CHKIN (D1541)
CheckSources = $CACC

.endscope

.scope Commands continued
.scope CheckSources

;; Each source.
;; Also: CK10 (D1541)
Next = $CAD6

;; All found.
;; Also: CK20 (D1541)
Return = $CAE6

.endscope
.endscope

.scope Commands continued

;; Checks the sources (<CheckSources>), then each destination name, <FirstStreamEnd>-1 down to 0, which must not exist.
;; Errors: 62 = `FILE NOT FOUND`, a source was not found; 63 = `FILE EXISTS`, a destination exists; both through <Fail>
;; Also: CHKIO (D1541)
CheckFiles = $CAE7

.endscope

.scope Commands continued
.scope CheckFiles

;; A name found is the error.
;; Also: CK25 (D1541)
Test = $CAEA

;; The next name down.
;; Also: CK30 (D1541)
Next = $CAF4

.endscope
.endscope

.scope Commands continued

;; M-R, M-W and M-E: reads, writes or executes drive memory. The '-' must be character 1, else 31 SYNTAX ERROR; the
;; address comes from characters 3 and 4 into <Temporary>. M-R reads, M-W writes from character 6 on (character 5 is the
;; count), M-E jumps to the address. None of them ends through <Finish>. M-W returns to the idle loop with the error
;; channel as <Execute> set it, 00 OK. M-R with a count points the error channel at the memory (<CommandPointer>+2 and
;; +3, <ChannelLastByte>+<MESSAGE_CHANNEL>, through <Files::NextByte::ErrorReady>); with one byte it sends <DataByte>
;; and then a RETURN. M-E returns only if the user's code does. Reached through the command table.
;; Errors: 31 = SYNTAX ERROR, no '-' or a letter other than R, W or E, through <Fail>
;; Also: MEM (D1541)
Memory = $CAF8

.endscope

.scope Commands continued
.scope Memory

;; M-R: the byte at the address goes into <DataByte>. With a count (character 5) of 0 or 2 or more, the error
;; channel's pointer is set to the address plus one (the first byte goes through <DataByte>; only the low byte
;; moves, so an address ending $FF wraps in its page) and its last byte to the address plus the count less one (0
;; gives 256 bytes), so the bytes are read on channel 15 straight from memory. A count of 1, or none, takes
;; <OneByte>.
;; Also: MEMRD (D1541)
Read = $CB20

;; One byte: <Files::NextByte::ErrorEnd> resets the error channel's pointer to its buffer less one, and
;; <Files::NextByte::ErrorReady> makes <DataByte> ready to talk.
;; Also: M30 (D1541)
OneByte = $CB45

;; 31 SYNTAX ERROR.
;; Also: MEMERR (D1541)
BadSyntax = $CB4B

;; M-W: copies the bytes of the command from character 6 on to the address, as many as character 5 says (a count of
;; 0 writes one, the loop being a do-while). Then returns to the idle loop without <Finish>. The listing's second
;; name, MEMWRT, is the same address as M10.
;; Also: MEMWRT (D1541), M10 (D1541)
Write = $CB50

.endscope
.endscope

.scope Commands continued

;; U: U0 falls into <User::Reset> and returns by its RTS, without <Finish>; any other runs its entry (<UserJump>), then
;; <Finish>. Reached through the command table.
;; Entry:
;;   Reset = <UserVectorsPointer> = <UserCommandVectors>, the ROM's table
;; Also: USER (D1541)
User = $CB5C

.endscope

.scope Commands continued
.scope User

;; Sets <UserVectorsPointer> to <UserCommandVectors>, the ROM's table. Start-up calls it.
;; Also: USRINT (D1541)
Reset = $CB63

;; The entry for the character, then <Finish>.
;; Also: US10 (D1541)
Run = $CB6C

.endscope
.endscope

.scope Commands continued

;; Jumps through entry ((Y-1) and 15) of the table at <UserVectorsPointer>, by the command's character: U1 or UA the
;; first, U2 the second, up to U9 or UI the ninth, U: or UJ the tenth.
;; In: Y = the command's second character
;; Also: USREXC (D1541)
UserJump = $CB72

.endscope

.scope Files continued

;; OPEN "#": makes a direct-access channel for the block commands. The disk is initialized if needed (<SecondaryAddress>
;; kept across it); "#" alone takes any free buffer, "#n" buffer n if it is free (fewer than <BUFFER_COUNT>, 5: the
;; listing's comment says 13), else 70 NO CHANNEL. <Files::Open> jumps here; it ends through <Commands::Finish>.
;; Errors: 70 = NO CHANNEL, the buffer is taken or does not exist, through <Commands::Fail>
;; Also: OPNBLK (D1541)
OpenDirect = $CB84

.endscope

.scope Files continued
.scope OpenDirect

;; 70 NO CHANNEL.
;; Also: OB05 (D1541)
NoChannel = $CBA0

;; '#n': n from character 1 (parsed by <Commands::BlockParameters::FromY>) into <Commands::Parameters>; marked used
;; in <BuffersInUse> if it was free, and given the drive's job.
;; Also: OB10 (D1541)
Requested = $CBA5

;; The buffer's bit in <Temporary>.
;; Also: OB15 (D1541)
Bit = $CBB8

;; The channel is set up: <SecondaryChannels>' bit 6 (reads and writes), <ChannelLastByte> $FF, ready to talk and
;; listen, the buffer's number as the first byte to read, the pointer at 1, the direct type. Then
;; <Commands::Finish>.
;; Also: OB30 (D1541)
SetChannel = $CBF1

.endscope
.endscope

.scope Commands continued

;; B-: the block commands. It finds the '-', looks the next letter up in <Block::Subcommands> (no ',' before it, else 30
;; SYNTAX ERROR; not there, 31), sets <CommandNumber> to its index with bit 7, parses the parameters
;; (<BlockParameters>), and jumps to its handler. Reached through the command table.
;; Entry:
;;   BadSyntax = 30 SYNTAX ERROR, which <BlockParameters> reaches too
;; Errors:
;;   30 = SYNTAX ERROR, a ',' before the '-' or too many numbers, through <Fail>
;;   31 = SYNTAX ERROR, no '-' or an unknown letter, through <Fail>
;; Also: BLOCK (D1541)
Block = $CC1B

.endscope

.scope Commands continued
.scope Block

;; 31 SYNTAX ERROR (no '-' or an unknown letter).
;; Also: BLK10 (D1541)
BadCommand = $CC26

;; 30 SYNTAX ERROR. An entry of <Block>, since <BlockParameters> (BCS at $CC9F, outside <Block>) comes here with too
;; many numbers.
;; Also: BLK30 (D1541)
BadSyntax = $CC2B

;; The '-': no ',' before it, then the letter after.
;; Also: BLK40 (D1541)
Dash = $CC30

;; Each letter, from the last.
;; Also: BLK50 (D1541)
Search = $CC38

;; The handler from <SubcommandHandlers> into <Temporary>, and jumps there.
;; Also: BLK60 (D1541)
Dispatch = $CC42

;; The block commands' letters: A, F, R, W, E, P.
;; Also: BCTAB (D1541)
Subcommands = $CC5D

;; Their handlers, in <Subcommands>' order: <BlockAllocate>, <BlockFree>, <BlockRead>, <BlockWrite>, <BlockExecute>,
;; <SetBufferPosition>.
;; Also: BCJMP (D1541)
SubcommandHandlers = $CC63

.endscope
.endscope

.scope Commands continued

;; Parses the numbers after ':', or from character 3 without one, separated by spaces, commas or cursor-rights ($1D),
;; each into the parameter list (<ParseNumber>); <FirstStreamEnd> counts them. A fifth number is 30 SYNTAX ERROR.
;; Entry:
;;   FromY = from character Y (<Files::OpenDirect> comes here for "#n")
;; Errors: 30 = SYNTAX ERROR, too many numbers, through <Block::BadSyntax>
;; Also: BLKPAR (D1541)
BlockParameters = $CC6F

.endscope

.scope Commands continued
.scope BlockParameters

;; From character Y (<Files::OpenDirect> comes here for "#n").
;; Also: BP05 (D1541)
FromY = $CC7C

;; Past a separator; at the string's end, returns.
;; Also: BP10 (D1541)
Skip = $CC8B

;; A number, then the next.
;; Also: BP20 (D1541)
Number = $CC92

.endscope
.endscope

.scope Commands continued

;; Reads the decimal number at Y (its last three digits count; any of $30-$3F is a digit, by its low four bits) into
;; <Commands::Parameters>,X (low) and <FileNameTrack>,X (high) at X = <FirstStreamEnd>; <SecondStreamStart> = the place
;; after it.
;; In: Y = the number's place in <CommandBuffer>
;; Also: ASCHEX (D1541)
ParseNumber = $CCA1

.endscope

.scope Commands continued
.scope ParseNumber

;; Each digit, the earlier ones moved up through <Temporary>, <Temporary1> and <Temporary2>.
;; Also: AH10 (D1541)
Digit = $CCAB

;; <SecondStreamStart> = Y; the digits times their place values are summed.
;; Also: AH20 (D1541)
Convert = $CCCA

;; Each place, units first (X from $FF; the first INX gives 0, <PlaceValues> entry 0 is 1; <Temporary> holds the
;; last digit), then tens and hundreds.
;; Also: AH30 (D1541)
Place = $CCD0

;; Adds the place value once per unit of the digit, carrying into <Temporary3>.
;; Also: AH35 (D1541)
Add = $CCD7

;; Into the parameter list at <FirstStreamEnd>.
;; Also: AH40 (D1541)
Store = $CCE4

.endscope
.endscope

.scope Commands continued

;; 1, 10, 100: the decimal places.
;; Also: DECTAB (D1541)
PlaceValues = $CCF2

;; B-F drive track sector: checks the block (<CheckBlock>), frees it in the BAM, then <Finish>. Five bytes after it, LDA
;; #1 and STA <BamWriteDeferred>, are reached by nothing.
;; Also: BLKFRE (D1541)
BlockFree = $CCF5

;; B-A drive track sector: a free block is allocated; a used one is 65 NO BLOCK with the next free block after it in the
;; message, or track and sector 0 when none is left.
;; Errors: 65 = NO BLOCK, the block is in use, through <Errors::Abort> with the next free block, or <Fail> with none
;; Also: BLKALC (D1541)
BlockAllocate = $CD03

.endscope

.scope Commands continued
.scope BlockAllocate

;; None free above it on this track: the sector off the stack.
;; Also: BA15 (D1541)
NextTrack = $CD19

;; Sector 0 of each later track, up to <TrackLimit>, for a free one.
;; Also: BA20 (D1541)
Search = $CD1A

;; 65 NO BLOCK, with the free block's track and sector (<Errors::Abort> keeps them).
;; Also: BA30 (D1541)
Taken = $CD2C

;; 65 NO BLOCK, track and sector 0.
;; Also: BA40 (D1541)
Full = $CD31

.endscope
.endscope

.scope Commands continued

;; Checks the channel and the block (<CheckChannelBlock>), and reads it into the channel's buffer
;; (<Jobs::ReadTrackSector>).
;; Also: BLKRD2 (D1541)
FetchBlock = $CD36

;; Returns the channel's byte at its pointer, without moving it; Y = <Channel>.
;; Out: A = the byte
;; Also: GETSIM (D1541)
PeekByte = $CD3C

;; Fetches the block (<FetchBlock>), then puts the block's first byte into <ChannelLastByte>, the last byte to read, and
;; makes the channel ready.
;; Also: BLKRD3 (D1541)
FetchCountedBlock = $CD42

;; B-R channel drive track sector: reads the block, from byte 1 to the count in byte 0. Then <Finish>.
;; Also: BLKRD (D1541)
BlockRead = $CD56

;; U1 (the first entry of <UserCommandVectors>): the parameters (<User> does not parse them), the block, and all 256
;; bytes to read from byte 0, <ChannelLastByte> $FF. Then <Finish>.
;; Also: UBLKRD (D1541)
UserRead = $CD5F

;; B-W channel drive track sector: byte 0 = the channel's pointer less one (the bytes written, at least 1), the block
;; written, the channel's next byte made ready. Then <Finish>.
;; Also: BLKWT (D1541)
BlockWrite = $CD73

.endscope

.scope Commands continued
.scope BlockWrite

;; The count into byte 0.
;; Also: BW10 (D1541)
SetCount = $CD81

.endscope
.endscope

.scope Commands continued

;; U2 (the second entry of <UserCommandVectors>): the parameters, then the buffer written as it is. Then <Finish>.
;; Also: UBLKWT (D1541)
UserWrite = $CD97

;; B-E channel drive track sector: the block is read into the channel's buffer and called at its first byte; then
;; <Finish>.
;; Also: BLKEXC (D1541)
BlockExecute = $CDA3

.endscope

.scope Commands continued
.scope BlockExecute

;; JMP (<Temporary>), which the JSR before it makes a call.
;; Also: BE10 (D1541)
Call = $CDBA

.endscope
.endscope

.scope Commands continued

;; B-P channel position: sets the channel's buffer pointer to the position and makes its byte ready to read. Then
;; <Finish>.
;; Also: BLKPTR (D1541)
SetBufferPosition = $CDBD

;; Takes the next parameter (<NameIndex>, moved on) as a channel: 2 to 13 with an open channel, else 70 NO CHANNEL.
;; <SecondaryAddress> and <JobNumber>, its buffer, are set.
;; Errors: 70 = NO CHANNEL, through <Fail>
;; Also: BUFTST (D1541)
FindBlockChannel = $CDD2

.endscope

.scope Commands continued
.scope FindBlockChannel

;; 70 NO CHANNEL.
;; Also: BT15 (D1541)
NoChannel = $CDE0

;; <SecondaryAddress> set and the channel found.
;; Also: BT20 (D1541)
Valid = $CDE5

.endscope
.endscope

.scope Commands continued

;; Finds the block command's channel (<FindBlockChannel>); falls into <CheckBlock>.
;; Also: BKOTST (D1541)
CheckChannelBlock = $CDF2

;; Reads the block's place from the parameters at <NameIndex>: <DriveNumber>, <Track> and <Sector>; the track and sector
;; are checked (<Jobs::CheckTrackSector>), then the LED is lit.
;; Errors: 66 = ILLEGAL TRACK OR SECTOR, through <Jobs::CheckTrackSector>
;; Also: BLKTST (D1541)
CheckBlock = $CDF5

.endscope

.scope Relative continued

;; Works out where the current channel's record lies in its relative file: its block, and the side sector and entry that
;; list that block.
;;
;; The record's byte offset in the file's data (<FindOffset>) is divided by 254, the data bytes in a block: the
;; remainder, plus 2 for the block's link, is the place in the block (<BlockOffset>). The quotient, the block's number,
;; is divided by 120, the blocks a side sector lists: the quotient is the side sector (<SideSectorNumber>), and the
;; remainder, doubled and added to 16, the entry in it (<SideSectorIndex>).
;; In: Channel = the channel, ChannelRecord = the record, ChannelRecordSize = its size, RecordOffset = the byte in it
;; Out: BlockOffset, SideSectorNumber, SideSectorIndex
;; Uses: A, X, Product, Accumulator, Temporary
;; Also: FNDREL (D1541)
FindRecord = $CE0E

;; Multiplies out where the current channel's record starts: (record - 1) x record size + <RecordOffset>, the byte's
;; offset in the file's data. Records 0 and 1 are both the first, offset 0.
;;
;; It is a shift-and-add multiplication: each bit of the record size, low first, adds the record number, doubled once
;; for each bit passed, to the product.
;; In: Channel = the channel, ChannelRecord = the record, ChannelRecordSize = its size, RecordOffset = the byte in it
;; Out: Product = the offset, three bytes
;; Uses: A, X, Accumulator, Temporary
;; Also: MULPLY (D1541)
FindOffset = $CE2C

.endscope

.scope Relative continued
.scope FindOffset

;; Takes 1 from the record number.
;; Also: MUL25 (D1541)
CountFromZero = $CE41

;; The record size into <Temporary>, the multiplier.
;; Also: MUL50 (D1541)
Multiply = $CE4C

;; Each bit of the size, low first: a 1 adds the shifted record number to <Product>.
;; Also: MUL100 (D1541)
NextBit = $CE50

;; Doubles the record number for the next bit.
;; Also: MUL200 (D1541)
Double = $CE57

;; The byte in the record is added: done.
;; Also: MUL400 (D1541)
Done = $CE6D

.endscope
.endscope

.scope Relative continued

;; Divides <Product> by 254, the data bytes in a block: the quotient goes into <Product>, the remainder into
;; <Accumulator>+1.
;;
;; It loads the divisor and skips <DivideBy120>'s own load of 120 with a BIT, which is why <DivideBy120> must follow
;; (D-P5-Q6).
;; In: Product = the dividend, three bytes
;; Out: Product = the quotient, Accumulator+1 = the remainder
;; Uses: A, X, Accumulator, Temporary
;; Also: DIV254 (D1541)
DivideBy254 = $CE6E

;; Divides <Product> by 120, the blocks a side sector lists, or by the 254 that <DivideBy254> has already stored: the
;; quotient goes into <Product>, the remainder into <Accumulator>+1.
;;
;; Each pass moves the dividend's whole 256s (or, for 120, its 128s) into the quotient and adds back what they were
;; short of the divisor, 2 each (or 8), until under 256 is left; the divisor is then taken off once more if it fits.
;; In: Product = the dividend, three bytes
;; Out: Product = the quotient, Accumulator+1 = the remainder
;; Uses: A, X, Accumulator, Temporary
;; Also: DIV120 (D1541)
DivideBy120 = $CE71

.endscope

.scope Relative continued
.scope DivideBy120

;; Swaps <Product> with <Accumulator>+1-3: the dividend into the accumulator.
;; Also: DIV100 (D1541)
Swap = $CE77

;; Each step: the accumulator divided by 256...
;; Also: DIV150 (D1541)
NextStep = $CE87

;; ...a byte at a time, leaving the low byte in <Accumulator>.
;; Also: DIV200 (D1541)
ShiftDown = $CE89

;; Adds the step's quotient to <Product>, and makes it the leftover: times 2 for 254, times 8 for 120.
;; Also: DIV300 (D1541)
AddQuotient = $CEA3

;; Adds the low byte back in.
;; Also: DIV400 (D1541)
AddRemainder = $CEB0

;; Another step while what is left is 256 or more.
;; Also: DIV500 (D1541)
TestSize = $CEBF

;; Under 256 but not under the divisor: one more in <Product>, the divisor off the remainder.
;; Also: DIV600 (D1541)
SetRemainder = $CED6

;; Done.
;; Also: DIV700 (D1541)
Done = $CED8

.endscope
.endscope

.scope Relative continued

;; Clears <Product>'s three bytes.
;; Out: A = 0, Product = 0
;; Keeps: X, Y
;; Also: ZERRES (D1541)
ClearProduct = $CED9

;; Multiplies <Accumulator>+1 to +3 by 4, by doubling twice.
;; Out: carry = the bit shifted out of the top byte
;; Also: ACCX4 (D1541)
Quadruple = $CEE2

;; Multiplies <Accumulator>+1 to +3 by 2: clears carry, then rotates them left through it.
;; Out: carry = the bit shifted out of the top byte
;; Also: ACCX2 (D1541)
Double = $CEE5

;; Rotates <Accumulator>+1 to +3 left through carry, as a 24-bit shift.
;; In: carry = the bit that enters the low byte
;; Out: carry = the bit shifted out of the top byte
;; Also: ACC200 (D1541)
RotateLeft = $CEE6

;; Adds <Accumulator>+1 to +3 to <Product>, a byte at a time, as a 24-bit sum.
;; Out: carry = set when the sum overflows three bytes, X = 0
;; Uses: A
;; Also: ADDRES (D1541)
AddToProduct = $CEED

.endscope

.scope Relative continued
.scope AddToProduct

;; Each byte, X counting up from $FD.
;; Also: ADD100 (D1541)
NextByte = $CEF0

.endscope
.endscope

.scope Files continued

;; Starts the list of channels in order of use afresh: channels 0 to 3, and the BAM's channel last, five entries, which
;; <StealBuffer> reads.
;; Out: X = <COMMAND_CHANNEL>
;; Uses: A
;; Keeps: Y
;; Also: LRUINT (D1541)
ResetUseOrder = $CEFA

.endscope

.scope Files continued
.scope ResetUseOrder

;; Each entry.
;; Also: LRUILP (D1541)
Loop = $CEFC

.endscope
.endscope

.scope Files continued

;; Makes the current channel the most recently used, by moving it to the end of <LeastRecentlyUsed> and shifting the
;; others down. A channel the list does not hold resets it (<ResetUseOrder>), which ends the routine.
;; In: Channel = the channel
;; Uses: A, X, Y
;; Also: LRUUPD (D1541)
MarkMostRecent = $CF09

.endscope

.scope Files continued
.scope MarkMostRecent

;; Each entry, from the end, until <Channel>'s.
;; Also: LRULP1 (D1541)
Loop = $CF0D

;; Returns.
;; Also: LRUEXT (D1541)
Done = $CF1D

.endscope
.endscope

.scope Files continued

;; Makes the current channel's other buffer the active one, and waits for that buffer's job.
;;
;; A channel with one buffer first gets a second, error 70 if none is free. The block the active buffer links to is then
;; read into the second buffer, so that it is ready, unless the buffer was last written (a file being written only
;; swaps) or the file's last block has no link. Relative files use this throughout.
;; In: Channel = the channel
;; Out: A = the job's result code
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no buffer is free for the second one
;; Keeps: Track, Sector
;; Entry:
;;   NoBuffers = Reports error 70, NO CHANNEL (<AddSecondBuffer> comes here too)
;; Also: DBLBUF (D1541)
SwapBuffers = $CF1E

.endscope

.scope Files continued
.scope SwapBuffers

;; Relative, or reading: the swap, and a read of the linked block into the new active buffer.
;; Also: DBL05 (D1541)
ReadAhead = $CF57

;; The saved track and sector are put back.
;; Also: DBL08 (D1541)
RestoreBlock = $CF5D

;; No link: <Track> and <Sector> back, and the swap alone.
;; Also: DBL10 (D1541)
LastBlock = $CF66

;; Swaps the two.
;; Also: DBL15 (D1541)
Swap = $CF6C

;; Waits for the active buffer's job.
;; Also: DBL20 (D1541)
Wait = $CF6F

;; Error 70, NO CHANNEL (<AddSecondBuffer> comes here too).
;; Also: DBL30 (D1541)
NoBuffers = $CF76

.endscope
.endscope

.scope Files continued

;; Marks the current channel as used and gives it an inactive buffer if it has none: <SwapBuffers> without the swap.
;; Relative files (<Relative::AddBlocks>) use it.
;; In: Channel = the channel
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no buffer is free
;; Also: DBSET (D1541)
AddSecondBuffer = $CF7B

.endscope

.scope Files continued
.scope AddSecondBuffer

;; Returns.
;; Also: DBS10 (D1541)
Done = $CF8B

.endscope
.endscope

.scope Files continued

;; Swaps which of the current channel's two buffers is the active one, by flipping the inactive flag, bit 7, of both
;; buffer numbers.
;; In: Channel = the channel
;; Out: X = the channel
;; Uses: A
;; Also: TGLBUF (D1541)
FlipBuffers = $CF8C

;; Takes a byte for the internal write channel, secondary address 18, and turns the drive's LED on. A relative file's
;; overflow flag is cleared first, which the copy command relies on.
;; In: DataByte = the byte
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Also: PIBYTE (D1541)
AcceptInternalByte = $CF9B

.endscope

.scope Files continued
.scope AcceptInternalByte

;; On to <AcceptByte>'s command or file path, by secondary address.
;; Also: PBYTE (D1541)
ToChannel = $CFAF

.endscope
.endscope

.scope Files continued

;; Takes the byte the bus has received for the current secondary address. Bytes for secondary address 15 go into the
;; command buffer, until it is full, and the last of them (<MoreBytes> clear) tells the main loop a command is waiting.
;; Other bytes go into the file: a sequential file's, a relative file's record or a direct channel's buffer.
;; In: DataByte = the byte, SecondaryCommand = the secondary address as the bus received it, MoreBytes = 0 for the last
;;   byte
;; Entry:
;;   ToFile = A file's byte, by type (<AcceptInternalByte> enters here)
;;   ToCommand = Into the command buffer, unless it is full (<AcceptInternalByte> enters here)
;; Uses: A, X, Y, Channel
;; Also: PUT (D1541)
AcceptByte = $CFB7

.endscope

.scope Files continued
.scope AcceptByte

;; A file's byte, by type (<AcceptInternalByte> enters here).
;; Also: L40 (D1541)
ToFile = $CFBF

;; Relative: <Relative::WriteByte>.
;; Also: L41 (D1541)
NotSequential = $CFC9

;; Direct: stored, and the next byte made ready (<NextByte::RandomAtPointer>).
;; Also: L46 (D1541)
Direct = $CFCE

;; Into the command buffer, unless it is full (<AcceptInternalByte> enters here).
;; Also: L42 (D1541)
ToCommand = $CFD8

;; <MoreBytes> is not yet 0: more bytes are to come.
;; Also: L50 (D1541)
CheckEnd = $CFE8

;; The last byte: <CommandWaiting> up, a command to run.
;; Also: L45 (D1541)
CommandReady = $CFED

.endscope
.endscope

.scope Files continued

;; Stores a byte in the active buffer at its pointer, and moves the pointer on.
;; In: A = the byte
;; Out: zero = set when the pointer wrapped to 0, the buffer being full, X = twice the buffer's number
;; Errors: error 61, <ERROR_FILE_NOT_OPEN>, when the channel has no active buffer
;; Entry:
;;   IntoBuffer = Stores the byte on the stack into buffer A (<Relative::PutSideSectorByte>, the side sector's writer,
;;     enters here)
;; Also: PUTBYT (D1541)
PutByte = $CFF1

.endscope

.scope Files continued
.scope PutByte

;; Stores the byte on the stack into buffer A (PutSideSectorByte enters here for the side sector's buffer).
;; Also: PUTB1 (D1541)
IntoBuffer = $CFFD

.endscope
.endscope

.scope Commands continued

;; The I command, in the command table: parses the drive number and initializes that drive, which ends the command.
;; Also: INTDRV (D1541)
Initialize = $D005

.endscope

.scope Bam continued

;; Gives the BAM its buffer if it has none, and seeks to the directory track, which reads the disk's ID into
;; <LastHeader>.
;; Out: A = the job's result code
;; Errors: when no buffer is free, <ERROR_NO_CHANNEL> (70) is loaded, but <Errors::Recover> never reads A: the command
;; ends with the error LED flashing and no message, and the 70 is dead.
;; Also: ITRIAL (D1541)
SeekHeader = $D00E

.endscope

.scope Bam continued
.scope SeekHeader

;; The buffer, marked inactive, as the BAM's.
;; Also: IT20 (D1541)
Buffered = $D024

;; The buffer becomes the job, with the header 18/0, and the seek is run.
;; Also: IT30 (D1541)
Seek = $D02C

.endscope
.endscope

.scope Bam continued

;; Initializes the current drive: forgets its BAM images, closes its channels, seeks the directory track and keeps the
;; disk's ID, reads the BAM, notes its DOS version, and clears the drive's changed and not-ready flags.
;; In: DriveNumber = the drive
;; Errors: any a job's error gives
;; Also: INITDR (D1541)
InitializeDrive = $D042

;; Counts the blocks the BAM shows free, leaving out the directory track's, into <FreeBlocks> and <FreeBlocksHigh> for
;; the drive. <Bam::BuildEmpty> jumps here after it builds a BAM.
;; In: DriveNumber = the drive
;; Also: NFCALC (D1541)
CountFreeBlocks = $D075

.endscope

.scope Bam continued
.scope CountFreeBlocks

;; Each track's count.
;; Also: NUMF1 (D1541)
Add = $D07D

;; Four bytes on; track 18's entry ($48) skipped.
;; Also: NUMF2 (D1541)
NextTrack = $D083

.endscope
.endscope

.scope Files continued

;; Reads the block at <Track> and <Sector> into the active buffer, waits for it, and leaves its link in <Track> and
;; <Sector>.
;; In: Track, Sector = the block
;; Out: Track, Sector = the block's link; Track is 0 for the file's last block
;; Also: STRRD (D1541)
StartRead = $D09B

;; Reads a file's block as <StartRead> does and, when the file goes on, starts the read of its next block into a second
;; buffer. Relative files use it.
;; In: Track, Sector = the block
;; Out: Track, Sector = the first block's link
;; Also: STRDBL (D1541)
StartDoubleRead = $D0AF

.endscope

.scope Files continued
.scope StartDoubleRead

;; The second buffer, and the read started in it.
;; Also: STR1 (D1541)
ReadNext = $D0B7

.endscope
.endscope

.scope Files continued

;; Starts a read job on the active buffer. Its header, the track and sector, is the caller's to set already, unlike
;; <ReadBlock>'s. The buffer's pointer is zeroed.
;; Out: X = the buffer
;; Also: RDBUF (D1541)
ReadFileBlock = $D0C3

;; Starts a write job on the active buffer. Its header is the caller's to set already, unlike <WriteBlock>'s. The
;; buffer's pointer is zeroed and, for a channel of a type below relative, the channel's block count goes up.
;; Out: X = the buffer
;; Entry:
;;   Start = Starts the job in A on the active buffer, with the same effects (<ReadFileBlock> enters here)
;; Also: WRTBUF (D1541)
WriteFileBlock = $D0C7

.endscope

.scope Files continued
.scope WriteFileBlock

;; Starts the job in A on the active buffer and zeroes its pointer; for types below relative the channel's block
;; count (<ChannelBlocks>) goes up. X = the buffer (<ReadFileBlock> enters here).
;; Also: STRTIT (D1541)
Start = $D0C9

;; X = the buffer.
;; Also: WRTC1 (D1541)
Done = $D0E8

.endscope
.endscope

.scope Files continued

;; Finds the channel a secondary address reads: its number goes into <Channel>. Secondary address 15 reads the error
;; channel; addresses above 18 are taken modulo 16.
;; In: SecondaryAddress = the secondary address
;; Out: X = the channel, or the address's index in <SecondaryChannels> when it has none, carry = set when the
;;   address has no read channel; clear, with <Channel> = the channel, when it has
;; Uses: A
;; Also: FNDRCH (D1541)
FindReadChannel = $D0EB

.endscope

.scope Files continued
.scope FindReadChannel

;; secondary address 15 reads the error channel (secondary address 16).
;; Also: FNDC20 (D1541)
InRange = $D0F3

;; The secondary address's entry in <SecondaryChannels>: bit 7 is clear for a read channel.
;; Also: FNDC25 (D1541)
Lookup = $D0F9

;; Returns.
;; Also: FNDC30 (D1541)
Done = $D106

.endscope
.endscope

.scope Files continued

;; Finds the channel a secondary address writes: bit 7 of its entry in <SecondaryChannels> marks a write channel, and
;; bit 6 a relative file's, which is written too. Addresses above 18 are taken modulo 16.
;; In: SecondaryAddress = the secondary address
;; Out: X = the channel, or the address's index in <SecondaryChannels> when it has none, carry = set when the
;;   address has no write channel; clear, with <Channel> = the channel, when it has
;; Uses: A, Y
;; Also: FNDWCH (D1541)
FindWriteChannel = $D107

.endscope

.scope Files continued
.scope FindWriteChannel

;; The secondary address's entry in <SecondaryChannels>, by its two top bits.
;; Also: FNDW13 (D1541)
Lookup = $D10F

;; The channel is found: <Channel> = it, and carry is clear.
;; Also: FNDW10 (D1541)
Found = $D119

;; Bit 7 clear: a write channel only if bit 6 is set.
;; Also: FNDW15 (D1541)
ReadOnly = $D121

;; Carry set.
;; Also: FNDW20 (D1541)
None = $D123

.endscope
.endscope

.scope Files continued

;; Gets the current channel's file type, and compares it with the relative type.
;; In: Channel = the channel
;; Out: A = the file type, X = the channel, zero = set for relative, carry = set for relative or above
;; Also: TYPFIL (D1541)
ChannelType = $D125

;; Gets the indexes the byte routines use: the active buffer's place in the pointer table, and the channel. The relative
;; files' routines use it too.
;; In: Channel = the channel
;; Out: X = twice the active buffer's number, Y = the channel
;; Uses: A
;; Also: GETPRE (D1541)
BufferIndexes = $D12F

;; Takes the next byte of the active buffer, and moves its pointer on. In a file's last block, whose last byte's place
;; is known (<ChannelLastByte>), the pointer goes to 0 after that byte, so the zero flag marks it as the buffer's end
;; does.
;; In: Channel = the channel
;; Out: A = the byte, zero = set when the pointer reached 0: the buffer's last byte, or the file's, X = twice the
;;   buffer's number, Y = the channel
;; Also: GETBYT (D1541)
GetByte = $D137

.endscope

.scope Files continued
.scope GetByte

;; Pointer on.
;; Also: GETB2 (D1541)
Next = $D14D

;; No <ChannelLastByte>: Z set when the pointer wraps.
;; Also: GETB1 (D1541)
NotLastBlock = $D151

.endscope
.endscope

.scope Files continued

;; Reads a sequential file's next byte. At a buffer's end the next block becomes the active one and the block after it
;; is started reading; with the file's last byte the channel is marked as ready to send it with EOI.
;; In: Channel = the channel
;; Out: A = the byte
;; Errors: any a read job's error gives
;; Also: RDBYT (D1541)
ReadByte = $D156

.endscope

.scope Files continued
.scope ReadByte

;; The other buffer: its link, and a read of the block after into this one.
;; Also: RD1 (D1541)
NextBlock = $D16A

;; Returns.
;; Also: RD3 (D1541)
Done = $D191

;; Link track 0: <ChannelLastByte> = the last byte's place.
;; Also: RD4 (D1541)
LastBlock = $D192

.endscope
.endscope

.scope Files continued

;; Writes a byte into a file. When the buffer fills, it goes out: a next block is allocated, linked and started writing.
;; In: A = the byte
;; Errors: error 72, <ERROR_DISK_FULL>, when no block is free
;; Entry:
;;   NextBlock = Allocates the next block, links the full buffer to it, starts its write and swaps to the other
;;     buffer with its pointer at 2 (<Append> enters here)
;; Also: WRTBYT (D1541)
WriteByte = $D19D

.endscope

.scope Files continued
.scope WriteByte

;; Allocates the next block, links the full buffer to it and starts its write, and swaps to the other buffer, its
;; pointer 2 (<Append> enters here).
;; Also: WRT0 (D1541)
NextBlock = $D1A3

.endscope
.endscope

.scope Files continued

;; Moves the active buffer's pointer on, and <BufferPointer> with it.
;; In: A = the amount
;; Out: A = the new pointer, X = twice the buffer's number
;; Also: INCPTR (D1541), INCPNT (D1541)
AdvancePointer = $D1C6

;; Sets the current drive to the one the active buffer's last job was for.
;; Out: DriveNumber = the drive, X = the buffer
;; Uses: A
;; Also: SETDRN (D1541)
SetDriveFromBuffer = $D1D3

;; Allocates a write channel: <GetReadChannel> with carry set.
;; In: A = the number of buffers wanted, 0 to 2
;; Errors: error 70, <ERROR_NO_CHANNEL>
;; Also: GETWCH (D1541)
GetWriteChannel = $D1DF

;; Frees the secondary address's old channel and gives it a new one, with the buffers asked for. <SecondaryChannels>
;; records it, with bit 7 set for a write channel, and the channel's buffer slots are emptied.
;; In: A = the number of buffers wanted, 0 to 2, SecondaryAddress = the secondary address, carry = set for a write
;;   channel
;; Out: Channel = the channel
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free; the buffers taken are released
;; Entry:
;;   Allocate = Carry set for a write channel (<GetWriteChannel> enters here)
;;   NoBuffer = Releases the buffers and reports error 70 (<OpenReadChannel> and <OpenWriteChannel> come here when they
;;     have no buffer for the side sector)
;; Also: GETRCH (D1541)
GetReadChannel = $D1E2

.endscope

.scope Files continued
.scope GetReadChannel

;; Carry set for a write channel (<GetWriteChannel> enters here).
;; Also: GETR2 (D1541)
Allocate = $D1E3

;; The secondary address's entry in <SecondaryChannels> = the channel.
;; Also: GETR55 (D1541)
SetEntry = $D1F5

;; Releases the buffers and gives error 70, NO CHANNEL (<OpenReadChannel> and <OpenWriteChannel> come here without a
;; side-sector buffer).
;; Also: GBERR (D1541)
NoBuffer = $D20F

;; The first buffer is the channel's <ChannelBuffer>; the second, if wanted, comes next.
;; Also: GETR5 (D1541)
Second = $D217

;; Returns.
;; Also: GETR4 (D1541)
Done = $D226

.endscope
.endscope

.scope Files continued

;; Frees a secondary address's channel, except for 15's, which is never freed: its entry is cleared, its status set not
;; ready, its buffers released and its place marked free in <FreeChannels>.
;; In: SecondaryAddress = the secondary address
;; Uses: A, X, Y, Channel
;; Also: FRECHN (D1541)
FreeChannel = $D227

.endscope

.scope Files continued
.scope FreeChannel

;; Releases the channel, whether it was a read or a write channel.
;; Also: FRECO (D1541), FRERD (D1541), FREWRT (D1541)
Free = $D22E

;; The channel's bit in <FreeChannels>.
;; Also: REL15 (D1541)
Shift = $D24D

;; Set: free.
;; Also: REL10 (D1541)
SetFree = $D253

;; Returns.
;; Also: FRE25 (D1541)
Done = $D259

.endscope
.endscope

.scope Files continued

;; Frees the current channel's buffers, its two data buffers and its side sector's, and empties their slots.
;; In: Channel = the channel
;; Uses: A, X, Y
;; Also: RELBUF (D1541)
ReleaseBuffers = $D25A

.endscope

.scope Files continued
.scope ReleaseBuffers

;; The second buffer.
;; Also: REL1 (D1541)
Second = $D26B

;; SS.
;; Also: REL2 (D1541)
SideSector = $D27C

;; Returns.
;; Also: REL3 (D1541)
Done = $D28D

.endscope
.endscope

.scope Files continued

;; Takes a free buffer, looking in the second byte of <BuffersInUse> first, then the first, and stealing an inactive one
;; (<StealBuffer>) when none is free. Once the buffer's last job is done it is given the current drive's, and its
;; pointer is set to 2.
;; In: DriveNumber = the drive
;; Out: A, X = the buffer's number, negative (A = $FF) when there is none
;; Keeps: Y
;; Also: GETBUF (D1541)
GetBuffer = $D28E

.endscope

.scope Files continued
.scope GetBuffer

;; Waits for its job, then sets it up.
;; Also: GBF1 (D1541)
Found = $D2A3

;; Y back; A = X.
;; Also: GBF2 (D1541)
Done = $D2B6

.endscope
.endscope

.scope Files continued

;; Finds the first free buffer in a byte of <BuffersInUse> and marks it used.
;; In: Y = 0 for buffers 0 to 7, 1 for buffers 8 to 15
;; Out: X = the buffer's number, negative when the byte has none free
;; Uses: A, Y
;; Entry:
;;   Return = The return, which <FreeInactiveBuffer> ends at when there is nothing to free
;; Also: FNDBUF (D1541)
FindFreeBuffer = $D2BA

.endscope

.scope Files continued
.scope FindFreeBuffer

;; Each bit, from 7.
;; Also: FB1 (D1541)
Loop = $D2BC

;; The bit set.
;; Also: FB2 (D1541)
Found = $D2C8

;; X = it.
;; Also: FB3 (D1541)
SetX = $D2D8

;; Returns (<FreeInactiveBuffer> ends here when there is nothing to free).
;; Also: FRI20 (D1541)
Return = $D2D9

.endscope
.endscope

.scope Files continued

;; Frees the current channel's inactive buffer, if it has one, which empties its slot. Relative files use it.
;; In: Channel = the channel
;; Uses: A, X, Y
;; Also: FREIAC (D1541)
FreeInactiveBuffer = $D2DA

.endscope

.scope Files continued
.scope FreeInactiveBuffer

;; A buffer, if not empty: its slot cleared.
;; Also: FRI10 (D1541)
Found = $D2E9

.endscope
.endscope

.scope Files continued

;; Marks a buffer free in <BuffersInUse>, by rotating its 16 bits once round and clearing the buffer's on the way.
;; In: A = the buffer's number
;; Uses: A, X, Y
;; Also: FREBUF (D1541)
FreeBuffer = $D2F3

.endscope

.scope Files continued
.scope FreeBuffer

;; Rotates <BuffersInUse>'s 16 bits once round, the buffer's bit cleared on the way.
;; Also: FREB1 (D1541)
Loop = $D2F9

;; The count.
;; Also: FREB2 (D1541)
Next = $D303

.endscope
.endscope

.scope Files continued

;; Frees the channels of secondary addresses 14 down to 1. The NEW command uses it.
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Also: CLRCHN (D1541)
FreeAllChannels = $D307

.endscope

.scope Files continued
.scope FreeAllChannels

;; Each one.
;; Also: CLRC1 (D1541)
Loop = $D30B

.endscope
.endscope

.scope Files continued

;; Frees every channel, of secondary addresses 14 down to 0, whose active buffer's last job was for the current drive.
;; In: DriveNumber = the drive
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Also: CLDCHN (D1541)
FreeDriveChannels = $D313

.endscope

.scope Files continued
.scope FreeDriveChannels

;; Each secondary address.
;; Also: CLSD (D1541)
Next = $D317

;; The next.
;; Also: CLD2 (D1541)
Skip = $D334

.endscope
.endscope

.scope Files continued

;; Takes an inactive buffer from a channel, trying the least recently used channels first (<LeastRecentlyUsed>). Only a
;; buffer whose job finished without an error is taken; its slot is emptied.
;; Out: A = the buffer's number, negative (A = $FF) when there is none
;; Keeps: Temporary
;; Also: STLBUF (D1541)
StealBuffer = $D339

.endscope

.scope Files continued
.scope StealBuffer

;; Each channel's <ChannelBuffer>.
;; Also: STL05 (D1541)
EachChannel = $D33E

;; Its <ChannelSecondBuffer>.
;; Also: STL10 (D1541)
OtherSlot = $D348

;; The next in <LeastRecentlyUsed>.
;; Also: STL20 (D1541)
NextChannel = $D355

;; An inactive buffer: T0 = its slot.
;; Also: STL30 (D1541)
Inactive = $D35E

;; Its job done; one with an error is passed over.
;; Also: STL40 (D1541)
WaitJob = $D363

;; Its slot cleared.
;; Also: STL50 (D1541)
Take = $D373

;; T0 back; A = the buffer.
;; Also: STL60 (D1541)
Done = $D37A

.endscope
.endscope

.scope Files continued

;; Finds the first free channel in <FreeChannels> and marks it used.
;; Out: A = the channel
;; Errors: error 70, <ERROR_NO_CHANNEL>, when all are used
;; Also: FNDLNX (D1541)
AllocateChannel = $D37F

.endscope

.scope Files continued
.scope AllocateChannel

;; Each bit.
;; Also: FND10 (D1541)
Loop = $D383

;; Marked used.
;; Also: FND30 (D1541)
Found = $D391

.endscope
.endscope

.scope Files continued

;; Takes the next byte of a secondary address's read channel, with the drive's LED on. The copy command uses it.
;; In: SecondaryAddress = the secondary address
;; Out: A = the byte
;; Also: GBYTE (D1541)
ReadChannelByte = $D39B

;; Makes the current channel's next byte ready for the bus to send: <ChannelByte> gets it and <ChannelStatus> says it is
;; ready. A relative file's comes from its record, the error channel's from the message, a directory listing's from the
;; listing, and a file's from its block, or the direct channel's buffer. After the last byte only a direct channel goes
;; on.
;; In: Channel = the channel, SecondaryAddress = the secondary address
;; Entry:
;;   NextRandom = Moves the pointer on, then takes the byte (the block commands enter here)
;;   RandomAtPointer = Takes the byte at the pointer, and marks it the last at the channel's last byte (<AcceptByte> and
;;     the block commands enter here)
;;   ErrorEnd = The message's last byte went: the pointer goes back before the message, so that a RETURN comes next
;;   ErrorReady = Marks the channel ready to talk (the memory-read command enters here)
;; Also: GET (D1541)
NextByte = $D3AA

.endscope

.scope Files continued
.scope NextByte

;; Not relative: secondary address 15 is the error channel.
;; Also: GET00 (D1541)
NotRelative = $D3B4

;; The last byte went with EOI: the channel is marked not ready.
;; Also: GET0 (D1541)
NotReady = $D3CE

;; Not after EOI: secondary address 0, a load, is the listing or the file; others by type.
;; Also: GET1 (D1541)
More = $D3D3

;; A direct channel's next byte; after the last the pointer wraps. Only the direct type (7) gets here: a user
;; channel (type 3) takes <Sequential>.
;; Also: RNDGET (D1541)
RandomByte = $D3DE

;; The pointer on, then the byte (the block commands enter here).
;; Also: RNGET1 (D1541)
NextRandom = $D3EC

;; The byte at the pointer goes into <ChannelByte>, and the channel is marked ready, with EOI at <ChannelLastByte>
;; (<AcceptByte> and the block commands enter here).
;; Also: RNGET2 (D1541)
RandomAtPointer = $D3EE

;; Returns.
;; Also: RNGET3 (D1541)
RandomDone = $D3FF

;; A sequential file's byte, through <ReadByte>.
;; Also: SEQGET (D1541)
Sequential = $D400

;; The byte in A goes into <ChannelByte>.
;; Also: GET3 (D1541)
Store = $D403

;; With the directory listing active, the listing's next byte.
;; Also: GET6 (D1541)
Load = $D409

;; The error channel: after the message's last byte comes a RETURN with EOI, and the error is reset to 00, OK.
;; Also: GETERC (D1541)
ErrorChannel = $D414

;; The message's next byte.
;; Also: GE10 (D1541)
ErrorByte = $D433

;; The message's last byte went: the pointer goes back before <ErrorBuffer>, so a RETURN comes next (the memory-read
;; command enters here).
;; Also: GE15 (D1541)
ErrorEnd = $D43A

;; The channel is marked ready to talk (the memory-read command enters here).
;; Also: GE20 (D1541)
ErrorReady = $D443

;; The error channel's <ChannelStatus> and <ChannelByte>.
;; Also: GE30 (D1541)
SetError = $D445

.endscope
.endscope

.scope Files continued

;; Moves to the file's next block when the active buffer links to one, through <ReadByte>.
;; Out: zero = set when there is no next block (only that case is meaningful: the other path ends in a load of
;; <DataByte>, which may set it too)
;; Also: NXTBUF (D1541)
FollowLink = $D44D

.endscope

.scope Files continued
.scope FollowLink

;; Returns.
;; Also: NXTB1 (D1541)
Done = $D45F

.endscope
.endscope

.scope Jobs continued

;; Reads <Track> and <Sector> into the buffer of <JobNumber>, and waits for it.
;; In: JobNumber = the job, <Track>, Sector = the block
;; Also: DRTRD (D1541)
ReadTrackSector = $D460

;; Writes the buffer of <JobNumber> to <Track> and <Sector>, and waits for it.
;; In: JobNumber = the job, <Track>, Sector = the block
;; Entry:
;;   Start = Runs the job in A for the current drive, with its header set, and waits (<ReadTrackSector> enters here)
;; Also: DRTWRT (D1541)
WriteTrackSector = $D464

.endscope

.scope Jobs continued
.scope WriteTrackSector

;; The job for <DriveNumber>, its header set, run and waited for; <ReadTrackSector> enters here.
;; Also: DRT (D1541)
Start = $D466

.endscope
.endscope

.scope Files continued

;; Opens the internal read channel, secondary address 17, on <Track> and <Sector> as a file, and sets its pointer to 2.
;; In: Track, Sector = the first block
;; Entry:
;;   WithType = Opens it as a file of the type in A (the utility loader enters here)
;; Also: OPNIRD (D1541)
OpenInternalRead = $D475

.endscope

.scope Files continued
.scope OpenInternalRead

;; Of type A (the utility loader enters here).
;; Also: OPNTYP (D1541)
WithType = $D477

.endscope
.endscope

.scope Files continued

;; Opens the internal write channel, secondary address 18.
;; Also: OPNIWR (D1541)
OpenInternalWrite = $D486

.endscope

.scope Directory continued

;; Adds a block to the directory: allocates the next block, three sectors on from the last on track 18, links the
;; current one to it and writes it, then clears the buffer for the new block, whose link is 0 and $FF.
;; Errors: error 72, DISK FULL, when no block is free
;; Also: NXDRBK (D1541)
NewBlock = $D48D

.endscope

.scope Directory continued
.scope NewBlock

;; Zeros to the buffer's end.
;; Also: NXDB1 (D1541)
Clear = $D4BB

.endscope
.endscope

.scope Files continued

;; Sets the active buffer's pointer, and <BufferPointer> with it.
;; In: A = the pointer
;; Out: A = the pointer, X = twice the buffer's number
;; Also: SETPNT (D1541)
SetPointer = $D4C8

;; Frees the internal read and write channels, secondary addresses 17 and 18.
;; Uses: A, X, Y, SecondaryAddress, Channel
;; Also: FREICH (D1541)
FreeInternalChannels = $D4DA

;; Sets <BufferPointer> to the active buffer's pointer.
;; Out: A = its low byte, X = twice the buffer's number
;; Entry:
;;   OfBuffer = The same for the buffer in A (the side sector routines enter here)
;; Also: GETPNT (D1541)
GetPointer = $D4E8

.endscope

.scope Files continued
.scope GetPointer

;; Loads the pointer of the buffer in A, not the active buffer's: <BufferPointer> gets its position and its page.
;; Also: SETDIR (D1541), GP1 (D1541)
OfBuffer = $D4EB

.endscope
.endscope

.scope Files continued

;; Reads a byte of the active buffer, without moving its pointer.
;; In: A = the byte's place in the buffer
;; Out: A = the byte, X = the buffer, Y = 0
;; Also: DRDBYT (D1541)
PeekByte = $D4F6

.endscope

.scope Jobs continued

;; Starts job X's command <JobCommand> on the drive of that job's last job. It sets the command's drive bit and falls
;; into <Start>.
;; In: X = the job, JobCommand = the command
;; Also: SETLJB (D1541)
StartOnLastDrive = $D506

;; Starts a job: checks its header against the disk and queues its command. The header's track must be 1 to the last
;; track, and its sector below the track's count; a write's disk must also be of this DOS's version, or none is read
;; yet. <JobCommand> holds the header's sector while it is checked.
;; In: A = the command, with its drive bit, X = the job
;; Out: JobNumber = the job
;; Errors: error 66, <ERROR_ILLEGAL_TRACK_SECTOR>, for a bad header; error 73, <ERROR_DOS_VERSION>, for a write to
;;   a disk of another version
;; Also: SETJOB (D1541)
Start = $D50E

.endscope

.scope Jobs continued
.scope Start

;; A = drive 1's <DiskVersion>.
;; Also: SJB2 (D1541)
SecondDriveVersion = $D535

;; A version of 0 (none read yet) passes; any other must be <FormatType>.
;; Also: SJB3 (D1541)
CheckVersion = $D538

;; The sector must be below the track's sector count.
;; Also: SJB4 (D1541)
CheckSector = $D53F

.endscope
.endscope

.scope Jobs continued

;; Reports error 66, ILLEGAL TRACK OR SECTOR, for the job's header, which goes into <Track> and <Sector> for the
;; message. It ends in <Errors::Abort>, which does not return.
;; Errors: error 66, <ERROR_ILLEGAL_TRACK_SECTOR>
;; Entry:
;;   Report = Reports error 66 with <Track> and <Sector> as they are
;; Also: TSERR (D1541)
TrackSectorError = $D54A

.endscope

.scope Jobs continued
.scope TrackSectorError

;; Reports 66 with <Track> and <Sector> as they are; <CheckTrackSector> branches here.
;; Also: TSER1 (D1541)
Report = $D54D

.endscope
.endscope

.scope Jobs continued

;; Sets <Track> and <Sector> to the header of <JobNumber>'s job, a track and a sector byte per job.
;; In: JobNumber = the job
;; Out: Track, Sector = its header
;; Uses: A, X
;; Also: HED2TS (D1541)
LoadTrackSector = $D552

;; Checks <Track>, 1 to the last track, and <Sector>, below the track's sector count, and returns if they are good.
;; In: Track, Sector = the block
;; Errors: error 66, <ERROR_ILLEGAL_TRACK_SECTOR>
;; Also: TSCHK (D1541)
CheckTrackSector = $D55F

;; Reports error 73 (the disk's DOS version is not this one's) for the job's header. NEW jumps here too.
;; Errors: error 73, <ERROR_DOS_VERSION>
;; Also: VNERR (D1541)
VersionError = $D572

;; The tail of <Start>, reached by a branch with the command on the stack: puts the command in <JobCommand> and for job
;; <JobNumber> in the job queue and in its last-job entry, which starts the job.
;; In: JobNumber = the job, the stack = the command
;; Also: SJB1 (D1541)
Queue = $D57A

;; Reads the job's sector and waits, by branching to <Run> with the read command.
;; In: JobNumber = the job, <Track>, Sector = the block
;; Also: DOREAD (D1541)
Read = $D586

;; Writes the job's sector and waits: <Run> with the write command.
;; In: JobNumber = the job, <Track>, Sector = the block
;; Also: DOWRIT (D1541)
Write = $D58A

;; Runs the job command in A, for the current drive and <JobNumber>'s job, and waits for it. It falls into <Wait>.
;; In: A = the command, without its drive bit, DriveNumber = the drive, JobNumber = the job
;; Out: A = the job's result code
;; Errors: the job's error, reported through <Errors::JobError>. Only the codes that are not retried (8, 11, 15) and the
;;   bump path return it instead when <JobErrorReturn> bit 7 asks. With <Retries> bit 7 set the error is reported
;;   whatever the flag says (<Poll::Fail>), and so is a write retried after a working sector seek that fails
;; Entry:
;;   WithDrive = Runs command A, which has its drive bit already, for job X
;;   Repeat = Runs <JobCommand> again for job X, after the caller has set a new header
;; Also: DOJOB (D1541)
Run = $D58C

.endscope

.scope Jobs continued
.scope Run

;; Runs command A, which already has its drive bit, for job X.
;; Also: DOIT (D1541)
WithDrive = $D590

;; Runs <JobCommand> again for job X, after a caller has set a new header.
;; Also: DOIT2 (D1541)
Repeat = $D593

.endscope
.endscope

.scope Jobs continued

;; Waits for job X to finish, recovering from its errors, and then clears <JobErrorReturn>.
;; In: X = the job
;; Out: A = the job's result code
;; Errors: the job's error, reported through <Errors::JobError>. Only the codes that are not retried (8, 11, 15) and the
;;   bump path return it instead when <JobErrorReturn> bit 7 asks. With <Retries> bit 7 set the error is reported
;;   whatever the flag says (<Poll::Fail>), and so is a write retried after a working sector seek that fails
;; Also: WATJOB (D1541)
Wait = $D599

;; Tests job X once, recovering from its error if it has one.
;; In: X = the job
;; Out: carry = set while the job is still running, clear when it is done, A = the job's result code
;; Errors: the job's error, reported through <Errors::JobError>. Only the codes that are not retried (8, 11, 15) and the
;;   bump path return it instead when <JobErrorReturn> bit 7 asks. With <Retries> bit 7 set the error is reported
;;   whatever the flag says (<Poll::Fail>), and so is a write retried after a working sector seek that fails
;; Also: TSTJOB (D1541)
Poll = $D5A6

.endscope

.scope Jobs continued
.scope Poll

;; Write protect (8), ID mismatch (11) and no drive (15) are not retried: returned if <JobErrorReturn> asks, else
;; reported.
;; Also: TJ10 (D1541)
NotRetried = $D5BA

;; Carry clear: done.
;; Also: OK (D1541)
Finished = $D5C2

;; Carry set: still running.
;; Also: NOTYET (D1541)
Busy = $D5C4

;; Error recovery: selects the job's drive and its LED mask, and retries the job <Retries> times.
;; Also: RECOV (D1541)
Recover = $D5C6

;; Keeps the job's type, and turns a write into a sector seek (<JOB_SECTOR_SEEK>) for the rest of the recovery, so
;; nothing is written while the head is off.
;; Also: REC01 (D1541)
RetriesFailed = $D5E3

;; Unless <Retries> bit 6 turns them off, retries with the head offset by each entry of <RecoveryOffsets> in turn.
;; Also: REC0 (D1541)
TryOffsets = $D5F4

;; Moves the head by the next offset, keeps the total in <TotalOffset>, and retries; a 0 ends the table.
;; Also: REC1 (D1541)
NextOffset = $D600

;; Moves the head back by the total offset.
;; Also: REC3 (D1541)
Recentre = $D625

;; <Retries> bit 7 clear: tries a bump.
;; Also: REC5 (D1541)
CheckBump = $D631

;; Recovery failed: restores a write job in <LastJobs>.
;; Also: QUIT (D1541)
Fail = $D635

;; Reports the job's code as a DOS error through <Errors::JobError>, which does not return.
;; Also: QUIT2 (D1541)
ReportError = $D63F

;; Returns the error if <JobErrorReturn> asks; else queues a bump on the drive.
;; Also: REC7 (D1541)
Bump = $D644

;; Waits for the bump, then retries the job once more.
;; Also: REC8 (D1541)
WaitBump = $D651

;; The job, or its sector seek, worked: a write is put back and retried for real.
;; Also: REC9 (D1541)
Recovered = $D65C

;; Restores <DriveNumber> and Y; A = the job's code, carry clear.
;; Also: REC95 (D1541)
Restore = $D66D

.endscope
.endscope

.scope Jobs continued

;; Moves the head by half-tracks, one <StepHead> at a time: inward for a positive count, outward for a negative one (the
;; listing's comments have the directions the other way).
;; In: A = the half-tracks, signed
;; Out: A = 0
;; Also: HEDOFF (D1541)
OffsetHead = $D676

.endscope

.scope Jobs continued
.scope OffsetHead

;; One half-track inward (Y = 1).
;; Also: HOF1 (D1541)
StepIn = $D67C

;; One half-track outward (Y = $FF).
;; Also: HOF2 (D1541)
StepOut = $D688

;; Returns.
;; Also: HOF3 (D1541)
Done = $D692

.endscope
.endscope

.scope Jobs continued

;; Asks the controller for one half-track step, by putting it in the drive's <StepRequest> for the end of the pass to
;; act on, and waits until the controller has taken it.
;; In: Y = 1 to step in, $FF to step out
;; Keeps: A
;; Also: MOVHED (D1541)
StepHead = $D693

.endscope

.scope Jobs continued
.scope StepHead

;; Waits for the controller to change <StepRequest>.
;; Also: MH10 (D1541)
Wait = $D69A

.endscope
.endscope

.scope Jobs continued

;; Requeues the job's last command up to <Retries> bits 0 to 5 times, flashing the drive's LED on each try, until it
;; works, and leaves the LED on.
;; In: X = the job
;; Out: A = the job's result code
;; Uses: Y
;; Also: DOREC (D1541)
Retry = $D6A6

.endscope

.scope Jobs continued
.scope Retry

;; Toggles the LED and requeues the job.
;; Also: DOREC1 (D1541)
Again = $D6AB

;; Waits for the job; below 2 is success.
;; Also: DOREC2 (D1541)
Wait = $D6B9

;; Turns the LED back on and returns the code.
;; Also: DOREC3 (D1541)
Done = $D6C4

.endscope
.endscope

.scope Jobs continued

;; Sets the active buffer's job header to <Track> and <Sector>.
;; In: Track, Sector = the block
;; Out: X = twice the current drive
;; Entry:
;;   ForBuffer = The same for buffer A. It leaves X = twice <DriveNumber>, what is left of the disk ID copy the 4/12
;;     patch commented out
;; Also: SETHDR (D1541)
SetHeader = $D6D0

.endscope

.scope Jobs continued
.scope SetHeader

;; The same for buffer A. Leaves X = <DriveNumber> x 2, which is what is left of the ID copy the 4/12 patch
;; commented out.
;; Also: SETH (D1541)
ForBuffer = $D6D3

.endscope
.endscope

.scope Directory continued

;; Writes the directory entry for the file being opened, in the first deleted slot or, when there is none, in a new
;; block: its type, first track and sector, name, side sector and record size. The file name table and the channel then
;; hold its place in the directory.
;; In: Track, Sector = the file's first block, FileType = its type, SecondaryAddress = its secondary address, Channel =
;;   its channel
;; Out: FileNameTrack, FileNameSector = the file's first block, <FileNameEntrySector>, <FileNameEntryIndex>, and the
;;   channel's <ChannelEntrySector>, ChannelEntryIndex = the entry's place
;; Keeps: Channel, SecondaryAddress
;; Also: ADDFIL (D1541)
AddEntry = $D6E4

.endscope

.scope Directory continued
.scope AddEntry

;; The last search's sector is the drive's: its first deleted slot, read in if need be.
;; Also: AF08 (D1541)
SameDrive = $D715

;; No deleted slot noted: the search goes on for one.
;; Also: AF10 (D1541)
SearchOn = $D726

;; None: a new block, its first slot.
;; Also: AF15 (D1541)
NewBlock = $D730

;; The entry at <FreeEntryIndex>.
;; Also: AF20 (D1541)
WriteEntry = $D73D

;; The type.
;; Also: AF25 (D1541)
StoreType = $D74D

;; Bytes 16-26 cleared.
;; Also: AF30 (D1541)
ClearRest = $D76F

;; The sector written; the variables back.
;; Also: AF50 (D1541)
WriteBlock = $D790

.endscope
.endscope

.scope Files continued

;; OPEN, for a secondary address other than 15: takes the name sent, looks it up in the directory and opens a channel
;; for it, by the mode and type the name gives. "*" loads the last program, "$" the directory and "#" a direct channel;
;; anything else is read, write, replace (with "@"), append or modify. The command ends through <Commands::Finish>.
;; In: SecondaryAddress = the secondary address, CommandBuffer = the name, as sent
;; Errors: error 30, <ERROR_SYNTAX>, for more than a drive before the colon; error 33, <ERROR_INVALID_NAME>, for a
;;   pattern to write; error 50, <ERROR_RECORD_NOT_PRESENT>, for a record size that differs; error 60,
;;   <ERROR_FILE_OPEN>, for a file not closed; error 62, <ERROR_FILE_NOT_FOUND>, for a file to read that is not there;
;;   error 63, <ERROR_FILE_EXISTS>; error 64, <ERROR_FILE_TYPE_MISMATCH>; and any the directory search or the channel's
;;   opening gives
;; Also: OPEN (D1541)
Open = $D7B4

.endscope

.scope Files continued
.scope Open

;; Stores the file type in A, and ends the command. (The store indexes with Y, which the read leaves as the channel;
;; the code loads X, which has the channel too.)
;; Also: ENDRD (D1541)
SetType = $D7EB

;; "$": the directory.
;; Also: OP021 (D1541)
NotLastProgram = $D7F3

;; Not secondary address 0: the directory as a sequential file.
;; Also: OP04 (D1541)
DirectoryAsFile = $D7FF

;; "#": a direct channel (the block command's).
;; Also: OP041 (D1541)
NotDirectory = $D815

;; No program loaded yet: drive 0 initialized, and its first program.
;; Also: OP0415 (D1541)
NoLastProgram = $D81C

;; The name, after a colon if there is one.
;; Also: OP042 (D1541)
ParseName = $D82B

;; More than a drive before it is error 30, SYNTAX ERROR.
;; Also: OP049 (D1541)
HasColon = $D834

;; Back to the drive number, if any.
;; Also: OP10 (D1541)
BeforeColon = $D83C

;; The name is parsed into the file name tables and looked up; then the type and mode, if given.
;; Also: OP20 (D1541)
SetName = $D840

;; secondary address back; secondary address 0 or 1, a load or save, is read or write mode, program type.
;; Also: OP40 (D1541)
SetMode = $D876

;; The type given, else the file's, else sequential.
;; Also: OP45 (D1541)
DefaultType = $D891

;; Write mode, or read.
;; Also: OP50 (D1541)
ByMode = $D8A7

;; A relative file: its record size follows; one that is not there is opened for writing.
;; Also: OP60 (D1541)
SetRecordSize = $D8B1

;; A pattern or an existing file needs @; a file not closed has its entry deleted first.
;; Also: OP75 (D1541)
ForWrite = $D8C6

;; A closed entry: there, it needs @; not there, it is written.
;; Also: OP80 (D1541)
CheckExists = $D8D9

;; There: error 63, `FILE EXISTS`, unless @; for a pattern, error 33.
;; Also: OP81 (D1541)
Exists = $D8E1

;; Error 33, SYNTAX ERROR (a pattern).
;; Also: OP815 (D1541)
PatternName = $D8F0

;; @: same type, not relative; a write channel, and the old entry marked for replace, with the new chain's start in
;; bytes 26-27.
;; Also: OP82 (D1541)
Replace = $D8F5

;; Reading: error 62, `FILE NOT FOUND`, if not there.
;; Also: OP90 (D1541)
ForRead = $D940

;; Unless modifying, a file not closed is error 60, `WRITE FILE OPEN`.
;; Also: OP100 (D1541)
Found = $D94A

;; Its type must be the one asked.
;; Also: OP110 (D1541)
CheckType = $D95C

;; Error 64, `FILE TYPE MISMATCH`.
;; Also: OP115 (D1541)
TypeMismatch = $D965

;; Append (not relative): the entry marked not closed, and written.
;; Also: OP120 (D1541)
TypeMatches = $D96A

;; Opens the file for reading; append then goes on to <Append>.
;; Also: OP125 (D1541)
ReadIt = $D990

.endscope
.endscope

.scope Files continued

;; Opens a read channel on the file the search found: the side sector and record size from its directory entry, and the
;; entry's place for the channel. A record size given that differs from the entry's is an error.
;; In: BufferPointer = the entry, SecondStreamStart = the name's place in the file name tables, RecordSize = the size
;;   asked, 0 for none
;; Errors: error 50, <ERROR_RECORD_NOT_PRESENT>, when the record size differs
;; Also: OPREAD (D1541)
OpenRead = $D9A0

.endscope

.scope Files continued
.scope OpenRead

;; The channel on its first block.
;; Also: OP130 (D1541)
OpenChannel = $D9C3

.endscope
.endscope

.scope Files continued

;; Opens a write channel on the drive of the name, and adds its directory entry; it falls into the end of <Open>.
;; Entry:
;;   Finish = A load or save keeps the file's start, for "*" to load the last program, and the command ends (<Open>
;;     enters here)
;; Also: OPWRIT (D1541)
OpenWrite = $D9E3

.endscope

.scope Files continued
.scope OpenWrite

;; A load or save keeps the file's start (<LastProgramTrack>, <LastProgramSector>, <LastProgramDrive>) for "*"; the
;; command ends (<Open> enters here).
;; Also: OPFIN (D1541)
Finish = $D9EF

;; On to the command's end.
;; Also: OPF1 (D1541)
Done = $DA06

.endscope
.endscope

.scope Files continued

;; Reads one parameter of the name, after its first, as a mode letter (R, W, A, M) or a file type letter, and sets the
;; mode or the type if it is one.
;; In: X = the parameter's place in the file name tables
;; Out: Files::Mode, FileType = set when the letter is one
;; Uses: A, Y
;; Also: CKTM (D1541)
ParseTypeAndMode = $DA09

.endscope

.scope Files continued
.scope ParseTypeAndMode

;; Each mode letter.
;; Also: CKM1 (D1541)
Mode = $DA11

;; Then the types.
;; Also: CKM2 (D1541)
NoMode = $DA1C

;; Each type letter.
;; Also: CKT1 (D1541)
Type = $DA1E

;; Returns.
;; Also: CKT2 (D1541)
Done = $DA29

.endscope
.endscope

.scope Files continued

;; Prepares to append to a file: reads on to its last block, then turns the channel into a write channel at the file's
;; end, in a new block if the last is full.
;; Errors: any a read job's error gives
;; Also: APPEND (D1541)
Append = $DA2A

.endscope

.scope Files continued
.scope Append

;; The pointer; <ChannelStatus> ready to listen, <SecondaryChannels> marked for writing.
;; Also: AP30 (D1541)
SetEnd = $DA42

.endscope
.endscope

.scope Files continued

;; Opens the directory for a load, secondary address 0: parses the pattern ("$", "$0" or "$:name") and starts the
;; listing, leaving its first byte ready.
;; In: CommandBuffer = the command, CommandLength = its length
;; Also: LOADIR (D1541)
LoadDirectory = $DA55

.endscope

.scope Files continued
.scope LoadDirectory

;; No name: the pattern "*".
;; Also: LD02 (D1541)
AllFiles = $DA6D

;; A name, after a colon or not.
;; Also: LD03 (D1541)
ByName = $DA86

;; The name is parsed into the file name tables, for both drives.
;; Also: LD05 (D1541)
SetName = $DA90

;; The drives, the header, the first match, the listing.
;; Also: LD10 (D1541)
Search = $DA9E

.endscope
.endscope

.scope Files continued

;; CLOSE: closes a secondary address's channel. Address 0 closes the directory listing and the internal channels, 1 the
;; internal channels too, and 15 every channel. Of those from 2 up, the command's status is reported at the end: the
;; last error, or the command's end. The command ends through <Commands::Finish>.
;; In: SecondaryAddress = the secondary address
;; Errors: any a write channel's last block gives
;; Also: CLOSE (D1541)
Close = $DAC0

.endscope

.scope Files continued
.scope Close

;; The internal channels.
;; Also: CLS05 (D1541)
FreeInternal = $DAD1

;; Not secondary address 0: secondary address 15 closes every channel; others their own, secondary address 1 the
;; internal ones too.
;; Also: CLS10 (D1541)
NotLoad = $DAD4

;; The last command's error.
;; Also: CLS15 (D1541)
Error = $DAE9

;; secondary address 15: secondary address 14 down to 0, each closed.
;; Also: CLSALL (D1541)
CommandChannel = $DAEC

;; The next.
;; Also: CLS20 (D1541)
Next = $DAF0

;; The last command's error.
;; Also: CLS25 (D1541)
AllError = $DAFF

.endscope
.endscope

.scope Files continued

;; Closes a secondary address's channel by its type: a direct channel writes the BAM, a relative file goes through its
;; own steps, and a write channel writes its last block and closes its directory entry. The channel is then freed.
;; In: SecondaryAddress = the secondary address
;; Also: CLSCHN (D1541)
CloseChannel = $DB02

.endscope

.scope Files continued
.scope CloseChannel

;; The channel, by type.
;; Also: CLSC28 (D1541)
Open = $DB0C

;; The BAM is written out, through <Bam::WriteForChannel>.
;; Also: CLSC30 (D1541)
WriteBam = $DB26

;; The channel is then freed.
;; Also: CLSC31 (D1541)
Free = $DB29

;; A relative file: its record written, its last side sector found, the block count worked out; a changed file
;; closes its entry.
;; Also: CLSREL (D1541)
RelativeFile = $DB2C

;; The channel is then freed.
;; Also: CLSR1 (D1541)
RelativeDone = $DB5F

.endscope
.endscope

.scope Files continued

;; Writes a sequential file's last block: a file with nothing in it gets a RETURN. When the last buffer is empty it
;; counts the block out of <ChannelBlocks> and rewrites the previous block's link as 0 and $FF, but does not give the
;; block back: the one <WriteByte::NextBlock> allocated stays marked used in the BAM (a slip in the code). The link is
;; set to 0, with the last byte's place, and the block is written and waited for.
;; In: Channel = the channel
;; Also: CLSWRT (D1541)
CloseWrite = $DB62

.endscope

.scope Files continued
.scope CloseWrite

;; The buffer's pointer.
;; Also: CLSW10 (D1541)
NotEmpty = $DB76

;; One block fewer.
;; Also: CLSW15 (D1541)
CountDown = $DB88

;; The last byte's place = pointer - 1.
;; Also: CLSW20 (D1541)
SetLast = $DB8C

.endscope
.endscope

.scope Directory continued

;; Closes a written file's directory entry: sets its closed bit and block count. A replace (the entry's replace bit)
;; swaps the new chain in and deletes the old one.
;; In: Channel = the channel, SecondaryAddress = the secondary address
;; Errors: error 67, <ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR>, when a replaced file has no new chain
;; Also: CLSDIR (D1541)
CloseEntry = $DBA5

.endscope

.scope Directory continued
.scope CloseEntry

;; The new chain's start into the entry, bytes 26-27 cleared, and the old chain deleted.
;; Also: CLSD4 (D1541)
Swap = $DC06

;; Closed bit set.
;; Also: CLSD5 (D1541)
NotReplace = $DC21

;; The block count, the sector written, secondary address and <Channel> back.
;; Also: CLSD6 (D1541)
SetBlocks = $DC29

.endscope
.endscope

.scope Files continued

;; Opens a read channel with one buffer on <Track> and <Sector>, of file type <FileType>; the first block is read and
;; its first byte made ready. A relative file also gets read-write mode, its record size, its side sector read and its
;; first record.
;; In: Track, Sector = the first block, FileType = the type, RecordSize = the record size for a relative file,
;;   SecondaryAddress = the secondary address
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free
;; Entry:
;;   FirstRecord = Sets the first record up, and <Track> and <Sector> back (<OpenWriteChannel> enters here for a new
;;     relative file)
;; Also: OPNRCH (D1541)
OpenReadChannel = $DC46

.endscope

.scope Files continued
.scope OpenReadChannel

;; In the last block <ChannelLastByte> = the link's sector, the last byte's place.
;; Also: OR10 (D1541)
NotLast = $DC65

;; SS = the buffer; side sector read.
;; Also: OR20 (D1541)
SideSector = $DC81

;; The next record is 2, the first record is set up, and <Track> and <Sector> are put back (<OpenWriteChannel>
;; enters here for a new relative file).
;; Also: OROW (D1541)
FirstRecord = $DC98

;; The first byte into <ChannelByte>, ready to talk.
;; Also: OR30 (D1541)
Sequential = $DCA9

.endscope
.endscope

.scope Files continued

;; Sets both of the current channel's buffers' pointers to 2, makes its second buffer inactive and zeroes its block
;; count and last byte's place.
;; In: Channel = the channel
;; Uses: A, X, Y
;; Also: INITP (D1541)
ResetPointers = $DCB6

;; Opens a write channel with one buffer on the first free block, ready to listen. A relative file also gets its first
;; side sector, and its first block of empty records, written.
;; In: FileType = the type, RecordSize = the record size for a relative file, SecondaryAddress = the secondary address,
;;   DriveNumber = the drive
;; Errors: error 70, <ERROR_NO_CHANNEL>, when no channel or buffer is free; error 72, <ERROR_DISK_FULL>
;; Also: OPNWCH (D1541)
OpenWriteChannel = $DCDA

.endscope

.scope Files continued
.scope OpenWriteChannel

;; Read-write, its record size, a side-sector buffer.
;; Also: OW10 (D1541)
RelativeFile = $DCFD

;; The side sector: its block, its header (link, last byte, number, record size, its own place), the first data
;; block; written; then empty records.
;; Also: OW20 (D1541)
SideSector = $DD16

.endscope
.endscope

.scope Relative continued

;; Puts a byte into the side sector's buffer at its pointer, through <Files::PutByte>. The code of the open routines
;; holds it, though the side sector routines are its users.
;; In: A = the byte
;; Out: zero = set when the pointer wrapped to 0
;; Also: PUTSS (D1541)
PutSideSectorByte = $DD8D

.endscope

.scope Files continued

;; Sets or clears the flag bits in A in the channel's file type: carry set sets them, carry clear clears them. Nothing
;; calls it; it stays because the ROM has it, and falls into <SetFlag> when carry is set.
;; In: A = the bits, carry = set to set them, clear to clear them
;; Also: SCFLG (D1541)
SetOrClearFlag = $DD95

;; Sets bits A in the current channel's file type, which holds the relative files' flags.
;; In: A = the bits
;; Uses: A, X
;; Also: SETFLG (D1541)
SetFlag = $DD97

;; Clears bits A in the current channel's file type, which holds the relative files' flags.
;; In: A = the bits
;; Uses: A, X
;; Entry:
;;   Store = Stores A in the file type (<SetFlag> ends here)
;; Also: CLRFLG (D1541)
ClearFlag = $DD9D

.endscope

.scope Files continued
.scope ClearFlag

;; Stores A in the file type (<SetFlag> ends here).
;; Also: CLRF10 (D1541)
Store = $DDA3

.endscope
.endscope

.scope Files continued

;; Tests bits A of the current channel's file type.
;; In: A = the bits
;; Out: A = the file type ANDed with them, zero = set when they are clear, X = the channel
;; Also: TSTFLG (D1541)
TestFlag = $DDA6

;; Tests whether the active buffer's last job was a write.
;; Out: zero = set for a write
;; Uses: A, X
;; Also: TSTWRT (D1541)
TestWriteJob = $DDAB

;; Looks for a channel, of secondary address 0 up, that has the directory entry found open: the same drive, and the same
;; directory place.
;; In: EntryFound = the entry's place in the file name tables
;; Out: carry = clear when a channel has it, with Y = the channel, set when none has it
;; Also: TSTCHN (D1541)
TestEntryOpen = $DDB7

.endscope

.scope Files continued
.scope TestEntryOpen

;; Each secondary address.
;; Also: TSTC20 (D1541)
Next = $DDB9

;; Not it: the next.
;; Also: TSTC30 (D1541)
Skip = $DDC2

;; The channel's drive, entry sector and entry index against the entry's.
;; Also: TSTC40 (D1541)
Compare = $DDCA

.endscope
.endscope

.scope Files continued

;; Writes the active buffer back to its block if it is dirty, and waits for the write to finish. A clean buffer is left
;; alone.
;; Also: SCRUB (D1541)
Flush = $DDF1

.endscope

.scope Files continued
.scope Flush

;; Clean, or written.
;; Also: SCR1 (D1541)
Clean = $DDFC

.endscope
.endscope

.scope Relative continued

;; Puts <Track> and <Sector> in the active buffer as its link, its first two bytes, and marks the buffer dirty
;; (<MarkDirty>, Q2).
;; In: Track, Sector = the block the link names
;; Also: SETLNK (D1541)
SetLink = $DDFD

;; Reads the active buffer's link into <Track> and <Sector>, leaving the buffer's pointer alone.
;; Out: Track, Sector = the link, BufferPointer = the buffer's start, Y = 1
;; Also: GETLNK (D1541)
GetLink = $DE0C

;; Makes the active buffer the file's last block: track link 0, and sector link <ChannelNextRecord> less 1, the place of
;; its last byte in use.
;; Out: BufferPointer = the buffer's start, Y = 1
;; Also: NULLNK (D1541)
EndLink = $DE19

;; Points <BufferPointer> at the start of the active buffer.
;; Out: BufferPointer = the buffer's start, A = 0, Y = 0, X = twice the buffer's number
;; Also: SET00 (D1541)
PointAtBuffer = $DE2B

.endscope

.scope Files continued

;; Finds the read channel for <SecondaryAddress> (<Files::FindReadChannel>), without looking at whether it found one,
;; and falls into <GetBufferBlock>.
;; In: SecondaryAddress = the channel's secondary address
;; Also: CURBLK (D1541)
GetChannelBlock = $DE3B

;; Reads the block the active buffer holds, from its job header, into <Track> and <Sector>.
;; Out: Track, Sector = the block, JobNumber = the buffer's number
;; Also: GETHDR (D1541)
GetBufferBlock = $DE3E

;; Starts writing the active buffer to the block at <Track> and <Sector>, through <StartBlockJob>; the caller waits
;; (<Jobs::Wait>).
;; In: Track, Sector = the block
;; Also: WRTAB (D1541)
WriteBlock = $DE50

;; Starts reading the block at <Track> and <Sector> into the active buffer, through <StartBlockJob>; the caller waits
;; (<Jobs::Wait>).
;; In: Track, Sector = the block
;; Also: RDAB (D1541)
ReadBlock = $DE57

;; Starts writing the active buffer out to the block its header names, whether or not it is dirty (<Flush> tests that
;; first), and clears its dirty bit (<StartBlockJob::ClearDirty>); the caller waits (<Jobs::Wait>).
;; Also: WRTOUT (D1541)
WriteBuffer = $DE5E

.endscope

.scope Relative continued

;; Starts writing the side-sector buffer to the block its header names; the caller waits (<Jobs::Wait>). It branches to
;; <ReadSideSector::SetCommand>, which takes the command from A.
;; Also: WRTSS (D1541)
WriteSideSector = $DE6C

;; Starts reading the side-sector buffer from the block its header names; the caller waits (<Jobs::Wait>). It falls into
;; SetCommand, and from there starts the job through <Files::StartBlockJob::Start> (Q3).
;; Entry:
;;   SetCommand = the job command in A, the channel's side-sector buffer taken into X
;; Also: RDSS (D1541)
ReadSideSector = $DE73

.endscope

.scope Relative continued
.scope ReadSideSector

;; Puts the command in A in <JobCommand>, takes the channel's side-sector buffer into X and, if the channel has one,
;; starts the job (<Files::StartBlockJob::Start>). <WriteSideSector> branches here, and <ReadSideSector> falls into
;; it. A channel with none has $FF, which is negative, so the branch is not taken and the routine falls on into
;; <Files::StartBlockJob>, which would use the active buffer's header instead.
;; In: A = <JOB_READ> or <JOB_WRITE>
;; Also: RDS5 (D1541)
SetCommand = $DE75

.endscope
.endscope

.scope Files continued

;; The tail of the block-job starters (Q3): sets the active buffer's header from <Track> and <Sector>, and notes the
;; drive in its <LastJobs> entry...
;; Entry:
;;   ClearDirty = ...clears the buffer's dirty bit (<MarkClean>), X = the buffer...
;;   Start = ...and starts the job in <JobCommand> on buffer X, with its last job's drive (<Jobs::StartOnLastDrive>)
;; In: JobCommand = the job, Track = the block's track, Sector = its sector, DriveNumber = the drive
;; Also: SJ10 (D1541)
StartBlockJob = $DE7F

.endscope

.scope Files continued
.scope StartBlockJob

;; ...clears its dirty bit (<MarkClean>) and takes the buffer's number into X...
;; Also: SJ20 (D1541)
ClearDirty = $DE8B

;; ...and starts the job in <JobCommand> on buffer X, with the drive of its last job (<Jobs::StartOnLastDrive>).
;; Also: SJ30 (D1541)
Start = $DE92

.endscope
.endscope

.scope Files continued

;; Reads the active buffer's link into <Track> and <Sector> through its pointer, which is left at 2, past the link.
;; Out: Track, Sector = the link
;; Also: RDLNK (D1541)
ReadLink = $DE95

.endscope

.scope Relative continued

;; Copies A bytes (counting down) from the start of buffer Y to the start of buffer X. A count of 1 to 129 copies that
;; many bytes; 0 and 130 to 255 copy one, as the loop ends with `bpl` (Q11). Its one caller copies 16.
;; In: A = the count, Y = the source buffer's number, X = the destination's
;; Uses: A, Y, Temporary, Temporary1, Temporary2, Temporary3
;; Also: B0TOB0 (D1541)
CopyBuffer = $DEA5

.endscope

.scope Relative continued
.scope CopyBuffer

;; Each byte, last first.
;; Also: B02 (D1541)
NextByte = $DEB9

.endscope
.endscope

.scope Relative continued

;; Fills buffer A with zeros.
;; In: A = the buffer's number
;; Out: A = 0, Y = 0
;; Keeps: X
;; Also: CLRBUF (D1541)
ClearBuffer = $DEC1

.endscope

.scope Relative continued
.scope ClearBuffer

;; Each of the 256 bytes.
;; Also: CB10 (D1541)
NextByte = $DECC

.endscope
.endscope

.scope Relative continued

;; Points <BufferPointer> at the start of the channel's side-sector buffer and reads the side sector's own number from
;; it (its byte 2).
;; Out: A = the number of the side sector in the buffer, BufferPointer = the buffer's start, X = the buffer, Y = 2
;; Also: SSSET (D1541)
GetSideSectorNumber = $DED2

;; Points <BufferPointer> at byte A of the channel's side-sector buffer.
;; In: A = the offset
;; Out: BufferPointer = the buffer's start plus A, X = the buffer's number
;; Also: SSDIR (D1541)
PointAtSideSector = $DEDC

;; Points <BufferPointer>, and the side-sector buffer's own pointer (<BufferPositions>), at byte A of the buffer.
;; In: A = the offset
;; Out: BufferPointer, BufferPositions = the buffer's start plus A, A = the offset, X = twice the buffer's number
;; Keeps: Y
;; Also: SETSSP (D1541)
SetSideSectorPointer = $DEE9

;; Puts the side sector <SideSectorNumber> in its buffer, reading it if it exists and is not there, and points at entry
;; <SideSectorIndex>. Past the file's end it points at the file's last entry instead (<SeekEnd>).
;; In: SideSectorNumber, SideSectorIndex = the side sector and the entry wanted
;; Out: overflow = clear when the entry exists and is pointed at, set when it is past the file's end
;; Errors: 67 ILLEGAL TRACK OR SECTOR, when the side sectors' links do not make sense (<SideSectorError>)
;; Also: SSPOS (D1541)
PositionSideSector = $DEF8

.endscope

.scope Relative continued
.scope PositionSideSector

;; Past the end: points at the last entry (<SeekEnd>), V set.
;; Also: SSP10 (D1541)
OutOfRange = $DF0B

;; In the file: the pointer at <SideSectorIndex>, V clear.
;; Also: SSP20 (D1541)
InRange = $DF12

.endscope
.endscope

.scope Relative continued

;; Reads a side sector into buffer A and waits. Its track and sector are at (<BufferPointer>),Y, and it is on the drive
;; of the channel in X.
;; In: A = the buffer's number, X = the channel, <BufferPointer>, Y = where the track and sector are
;; Out: JobNumber = the buffer
;; Also: IBRD (D1541)
ReadLinkedSideSector = $DF1B

.endscope

.scope Relative continued
.scope ReadLinkedSideSector

;; The command, with the drive from the channel's file type, into <JobCommand>, and the track and sector into the
;; buffer's header; then <Jobs::Run::Repeat> starts the job and waits. Only <ReadLinkedSideSector>'s first path
;; reaches it: the write path before it is dead code (Q4).
;; Also: IBOP (D1541)
StartJob = $DF25

.endscope
.endscope

.scope Relative continued

;; Gets the side-sector buffer's pointer, with <BufferPointer> there (<Files::GetPointer::OfBuffer>).
;; Out: A = the pointer's low byte, <BufferPointer>
;; Also: GSSPNT (D1541)
GetSideSectorPointer = $DF45

;; The body of the loop (Q5): adds 120 to the count for each whole side sector. Callers enter after it, at Start.
;; Entry:
;;   Start = adds to the count in <Temporary1> and <Temporary2> 120 for each of X side sectors, half of <Temporary3>
;;     (the entries) and <Temporary4> (the side sectors' own blocks): a file's block count. Falls into <AddToCount>.
;; In: X = the number of side sectors, Temporary1/Temporary2 = the count so far, Temporary3 = the entries,
;;   Temporary4 = the side sectors' blocks
;; Out: Temporary1/Temporary2 = the count
;; Also: SCAL1 (D1541)
CountBlocks = $DF4C

.endscope

.scope Relative continued
.scope CountBlocks

;; Where callers enter: counts X down, adding 120 for each, then the entries and the side sectors' blocks.
;; Also: SSCALC (D1541)
Start = $DF51

.endscope
.endscope

.scope Relative continued

;; Adds A to the two-byte count in <Temporary1> and <Temporary2>.
;; In: A = the amount
;; Out: Temporary1, Temporary2 = the count plus A
;; Also: ADDT12 (D1541)
AddToCount = $DF5C

.endscope

.scope Relative continued
.scope AddToCount

;; No carry out of the low byte.
;; Also: ADDRTS (D1541)
Done = $DF65

.endscope
.endscope

.scope Relative continued

;; Tests whether entry <SideSectorIndex> of side sector <SideSectorNumber> is in the buffer and used.
;; In: SideSectorNumber, SideSectorIndex = the entry
;; Out: negative = set when the entry is past the file's end, overflow = set when the side sector exists but is not in
;; the buffer
;;
;; The three exits are: N and V clear, the entry is in the buffer and used; N clear, V set, that side sector exists but
;; is not in the buffer; N set, past the end, with V clear if the side sector is in the buffer (and set if it has no
;; link).
;; Also: SSTEST (D1541)
TestSideSector = $DF66

.endscope

.scope Relative continued
.scope TestSideSector

;; In the buffer, but the entry is empty: past the end.
;; Also: ST10 (D1541)
PastEnd = $DF77

;; Another side sector: looks for its link in the buffer's table of side sectors (byte 4 on). Leaves <BufferPointer>
;; at $xx04 and Y = twice the number, ready for <ReadLinkedSideSector>.
;; Also: ST20 (D1541)
NotLoaded = $DF7B

;; The number is 6 or more, or has no link: past the end.
;; Also: ST30 (D1541)
NoSuchSideSector = $DF8B

;; It exists, but is not in the buffer.
;; Also: ST40 (D1541)
Exists = $DF8F

.endscope
.endscope

.scope Files continued

;; Gets the active buffer of the current channel: <ChannelBuffer>'s byte if its top bit is clear, else
;; <ChannelSecondBuffer>'s, with the dirty bit taken off.
;; Out: A = the buffer's number, negative = set if it has none (Q1), X = Channel
;; Also: GETACT (D1541)
GetActiveBuffer = $DF93

.endscope

.scope Files continued
.scope GetActiveBuffer

;; Takes the dirty bit off.
;; Also: GA1 (D1541)
StripDirty = $DF9B

.endscope
.endscope

.scope Files continued

;; As <GetActiveBuffer>, and notes where the buffer's byte is, for writing it back, and its dirty bit.
;; Out: A = the buffer's number, ActiveBufferSlot = the index of its byte in the channel tables, Temporary1 = the byte
;;
;; Negative and overflow come from the byte's bits 7 and 6; overflow is the dirty bit.
;; Also: GAFLGS (D1541)
GetActiveBufferState = $DF9E

.endscope

.scope Files continued
.scope GetActiveBufferState

;; The buffer number, with N and V from the byte's top bits.
;; Also: GA3 (D1541)
TestFlags = $DFB0

.endscope
.endscope

.scope Files continued

;; Gets the inactive buffer of the current channel, the byte with bit 7 set.
;; Out: A = the byte, zero = set if it has none ($FF), X = Channel
;; Also: GETINA (D1541)
GetInactiveBuffer = $DFB7

.endscope

.scope Files continued
.scope GetInactiveBuffer

;; Compares with $FF, the byte for none.
;; Also: GI10 (D1541)
Test = $DFBF

.endscope
.endscope

.scope Files continued

;; Puts buffer A, with bit 7 set, in the slot the active buffer is not in.
;; In: A = the buffer's number
;; Also: PUTINA (D1541)
SetInactiveBuffer = $DFC2

.endscope

.scope Files continued
.scope SetInactiveBuffer

;; The first slot is the active one: into the second.
;; Also: PI1 (D1541)
SecondSlot = $DFCD

.endscope
.endscope

.scope Relative continued

;; Moves the channel to its next record. The record number goes up, and if the record starts in the next block the
;; buffers move on (<NextBuffer>). The record's first byte goes into <DataByte>, <ChannelNextRecord> is put past the
;; record and its last byte is found (<FindRecordEnd>). At the file's end it sets the last-record flag and gives a
;; carriage return.
;; Entry:
;;   CheckEnd = with A the next record's place and carry set if it is in the next block (<SeekRecord> enters here)
;; In: Channel, ChannelRecord = the channel and its record
;; Out: DataByte = the record's first byte, or <CARRIAGE_RETURN> at the file's end
;; Also: NXTREC (D1541)
NextRecord = $DFD0

.endscope

.scope Relative continued
.scope NextRecord

;; <ChannelNextRecord> 0 means there is no next record (the listing's comment says the opposite; Q10). Otherwise, if
;; the pointer is at or past <ChannelNextRecord>, the next record starts in the next block, and <NextBuffer> gets
;; that block first.
;; Also: NXTR15 (D1541)
CheckNext = $DFE4

;; Puts the pointer at the record's start, its first byte into <DataByte>, and reckons the place after it
;; (<AddRecordSize>).
;; Also: NXTR20 (D1541)
ReadFirstByte = $DFF6

;; With A the next record's place and carry set if it is in the next block: in the last block (track link 0) that
;; place is the file's end; otherwise it is stored in <ChannelNextRecord>. <SeekRecord> enters here.
;; Also: NXOUT (D1541)
CheckEnd = $E009

;; Sets the last-record flag...
;; Also: NXTR45 (D1541)
SetLastRecord = $E018

;; ...and the channel's last character at its pointer, and <DataByte> a carriage return.
;; Also: NXTR40 (D1541)
AtEnd = $E01D

;; The last record ends at the last block's end: its end found, and the next record's place 0.
;; Also: NXTR50 (D1541)
EndsAtBlock = $E02A

;; Not the end: A back...
;; Also: NXTR30 (D1541)
NotLast = $E034

;; ...into <ChannelNextRecord>, and on to <FindRecordEnd>. Called with `jsr` inside the routine, and fallen into.
;; Also: NXTR35 (D1541)
SetNext = $E035

.endscope
.endscope

.scope Relative continued

;; Goes on to the next block of a relative file. It writes the active buffer if it is dirty, swaps to the other buffer,
;; which the read-ahead filled, and reads the block there now if the last job on it was a write. Then it starts reading
;; the block after into the buffer it left: that read-ahead only on the clean path, since after a write it returns once
;; the needed block is in.
;; Also: NRBUF (D1541)
NextBuffer = $E03C

.endscope

.scope Relative continued
.scope NextBuffer

;; Clean: swaps without writing.
;; Also: NRBU50 (D1541)
Clean = $E05D

;; Starts reading the following block into the inactive buffer, unless this is the last.
;; Also: NRBU70 (D1541)
ReadAhead = $E06B

;; Done.
;; Also: NRBU20 (D1541)
Done = $E07B

.endscope
.endscope

.scope Relative continued

;; Puts <DataByte> in the active buffer at its pointer and marks the buffer dirty. At the record's end
;; (<ChannelNextRecord>) it sets the overflow flag, and at the block's end it goes on to <NextBuffer>.
;; In: DataByte = the byte
;; Also: RELPUT (D1541)
PutByte = $E07C

.endscope

.scope Relative continued
.scope PutByte

;; The next place (past the link if the block ended): is it the record's end?
;; Also: RELP05 (D1541)
CompareEnd = $E096

;; It is: the overflow flag.
;; Also: RELP07 (D1541)
Overflow = $E09E

;; Moves the pointer on, to <NextBuffer> if it wraps.
;; Also: RELP10 (D1541)
Advance = $E0A3

;; Done.
;; Also: RELP20 (D1541)
Done = $E0AA

.endscope
.endscope

.scope Relative continued

;; Takes a byte sent to a relative channel. It puts the byte in the record, adding blocks first past the file's end. At
;; EOI it fills the record's rest with zeros, moves to the next record, and reports 51 RECORD OVERFLOW if it was too
;; long. A byte past the record's end without EOI is dropped.
;; In: DataByte = the byte, MoreBytes = 0 at EOI
;; Errors:
;;   51 = RECORD OVERFLOW (<ERROR_RECORD_OVERFLOW>), reported at EOI after a record that was too long
;;   52, 50, 67, 72 and 71 = the errors of adding blocks (<AddBlocks>)
;; Also: WRTREL (D1541)
WriteByte = $E0AB

.endscope

.scope Relative continued
.scope WriteByte

;; Puts <DataByte> (<PutByte>); jumped to after <Extend>. Then at EOI the record is ended.
;; Also: WR10 (D1541)
Put = $E0B2

;; EOI after an overflow: the overflow error into <PendingError>.
;; Also: WR30 (D1541)
CheckOverflow = $E0BC

;; Fills the record's rest (<FillRecord>), moves to the next (<ReadByte::LoadNextRecord>), and reports the error in
;; <PendingError> or OK.
;; Also: WR40 (D1541)
EndRecord = $E0C8

;; No error: <Errors::SetOk>.
;; Also: WR45 (D1541)
Ok = $E0D6

;; The last-record or overflow flag is set: past the last record, extend the file; otherwise drop the byte.
;; Also: WR50 (D1541)
FlagSet = $E0D9

;; Past the last record: <AddBlocks>, keeping <DataByte>, then the flag off and on to <Put>.
;; Also: WR60 (D1541)
Extend = $E0E2

.endscope
.endscope

.scope Relative continued

;; Puts zeros in the rest of the record, until the record overflows and the record is full.
;; Also: CLREC (D1541)
FillRecord = $E0F3

.endscope

.scope Relative continued
.scope FillRecord

;; Done.
;; Also: CLR10 (D1541)
Done = $E104

.endscope
.endscope

.scope Relative continued

;; Sets the channel's flag that the file changed (<RELATIVE_DIRTY>) and the active buffer's dirty bit (Q2).
;; Also: SDIRTY (D1541)
MarkDirty = $E105

.endscope

.scope Files continued

;; Clears the active buffer's dirty bit (Q2).
;; Also: CDIRTY (D1541)
MarkClean = $E115

.endscope

.scope Relative continued

;; Readies a relative channel's next byte in <ChannelByte>, with EOI on the record's last. At a record's end it readies
;; the next record's first byte; past the file's end it reports 50 RECORD NOT PRESENT.
;; Entry:
;;   ReadAtPointer = the byte at the active buffer's pointer, readied
;;   LoadNextRecord = <NextRecord>, then its first byte readied
;;   NoRecord = past the end
;; Errors: 50 RECORD NOT PRESENT (<ERROR_RECORD_NOT_PRESENT>), after a carriage return with EOI is readied
;; Also: RDREL (D1541)
ReadByte = $E120

.endscope

.scope Relative continued
.scope ReadByte

;; The byte at the active buffer's pointer, readied. <SeekRecord> enters here.
;; Also: RD15 (D1541)
ReadAtPointer = $E138

;; Loads the byte...
;; Also: RD20 (D1541)
Load = $E13B

;; ...into <ChannelByte>, ready, or with EOI if it is the record's last (<ChannelLastByte>).
;; Also: RD25 (D1541)
Store = $E13D

;; The record's last: EOI.
;; Also: RD30 (D1541)
LastByte = $E14D

;; <NextRecord>, then its first byte readied.
;; Also: RD40 (D1541)
LoadNextRecord = $E153

;; Past the end: a carriage return with EOI, and 50 RECORD NOT PRESENT. It does not return.
;; Also: RD05 (D1541)
NoRecord = $E15E

.endscope
.endscope

.scope Relative continued

;; Sets the channel's last character, <ChannelLastByte>, to the place of the record's last nonzero byte, looking in the
;; next buffer first if the record runs into it; an all-zero record ends at its first byte.
;; Also: SETLST (D1541)
FindRecordEnd = $E16E

.endscope

.scope Relative continued
.scope FindRecordEnd

;; The bytes to look at, the record size, in <Work2> (<Work1>, the record's last place, <ChannelNextRecord> - 1 or
;; $FF if it ends the block, is set before).
;; Also: SETL01 (D1541)
GetSize = $E17E

;; Nothing in the next buffer: back, from the block's end.
;; Also: SETL05 (D1541)
NotInNext = $E19D

;; Looks in the active buffer.
;; Also: SETL10 (D1541)
SearchThis = $E1A4

;; Into <ChannelLastByte>.
;; Also: SETL40 (D1541)
Store = $E1AC

.endscope
.endscope

.scope Relative continued

;; Looks back from byte <Work1> of the active buffer, down to byte 2 and for at most <Work2> bytes, for one that is not
;; zero.
;; In: Work1 = the place to start, Work2 = how many bytes to look at
;; Out: carry = set if found, with A = its place
;; Also: FNDLST (D1541)
FindLastNonzero = $E1B2

.endscope

.scope Relative continued
.scope FindLastNonzero

;; Each byte.
;; Also: FNDL10 (D1541)
Loop = $E1B7

;; Not found: carry clear.
;; Also: FNDL30 (D1541)
NotFound = $E1C4

;; Found: carry set, A = its place.
;; Also: FNDL20 (D1541)
Found = $E1C8

.endscope
.endscope

.scope Relative continued

;; Finds the file's last side sector from the link table and puts it in the buffer, with <SideSectorNumber> its number,
;; and <SideSectorIndex> and the pointer at its last entry: the last data block.
;; Errors: 67 ILLEGAL TRACK OR SECTOR (<SideSectorError>), when the side sectors' links are not in order
;; Also: SSEND (D1541)
SeekEnd = $E1CB

.endscope

.scope Relative continued
.scope SeekEnd

;; Back a link...
;; Also: SE10 (D1541)
PreviousLink = $E1D8

;; ...until one is used: that side sector is the last, and is read if it is not the one in the buffer.
;; Also: SE20 (D1541)
TestLink = $E1DC

;; Its own link must be 0 (else <SideSectorError>); its byte 1, the last used, less 1, is the last entry.
;; Also: SE30 (D1541)
LastSideSector = $E1EF

.endscope
.endscope

.scope Relative continued

;; Ends a command with error 67, ILLEGAL TRACK OR SECTOR: the side sectors do not make sense. The error is
;; <ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR> (the listing wrote $67; Q9, Q10). It does not return.
;; Errors: 67 ILLEGAL TRACK OR SECTOR
;; Also: BREAK (D1541)
SideSectorError = $E202

;; The P command (Q8): sets the channel on the secondary address in the command to the record and byte given, through
;; the side sectors. The command buffer holds the secondary address at 1, the record number at 2 and 3 and the byte
;; offset at 4. Past the end it reports 50 RECORD NOT PRESENT, and 51 RECORD OVERFLOW for a byte past the record's size.
;; Errors: 70 NO CHANNEL, 64 FILE TYPE MISMATCH, 50 RECORD NOT PRESENT, 51 RECORD OVERFLOW, 67 ILLEGAL TRACK OR SECTOR
;; Also: RECORD (D1541)
PositionCommand = $E207

.endscope

.scope Relative continued
.scope PositionCommand

;; The channel found (else 70 NO CHANNEL); its flags cleared. It is a relative file, or 64 `FILE TYPE MISMATCH`.
;; Also: R20 (D1541)
HaveChannel = $E219

;; A relative file: the drive, record number and ready state set; then the offset.
;; Also: R30 (D1541)
IsRelative = $E228

;; Sets the offset in the record: A, the command's offset less 1 (0 if it gave none or 1) when that is inside the
;; record, else 0 after 51 RECORD OVERFLOW is noted in <PendingError>. Then finds the record and its side sector
;; (<FindRecord>, <PositionSideSector>). The listing labelled this address twice, R35 (reached with an offset inside
;; the record) and R40 (reached with offset 0 or 1); it is one label here (Q7).
;; Also: R35 (D1541), R40 (D1541)
SetOffset = $E253

;; In the file: <SeekRecord>.
;; Also: R50 (D1541)
Found = $E265

;; Ends the command (<Commands::Finish>), which reports the error in <PendingError> if there is one.
;; Also: R60 (D1541)
Done = $E272

.endscope
.endscope

.scope Relative continued

;; With the side sector placed, puts the record's block in the active buffer (<LoadBlocks>), the pointer at
;; <BlockOffset>, <ChannelNextRecord> past the record, and the record's first wanted byte readied
;; (<ReadByte::ReadAtPointer>).
;; In: BufferPointer = the side-sector entry for the record's block, <BlockOffset>, <RecordOffset>
;; Errors: 67 ILLEGAL TRACK OR SECTOR (<SideSectorError>), if the record size is under <RecordOffset>
;; Also: POSITN (D1541)
SeekRecord = $E275

.endscope

.scope Relative continued
.scope SeekRecord

;; The record's end: <BlockOffset> + the record size - <RecordOffset>, plus 2 if it runs into the next block. (A
;; size under the offset cannot happen: <SideSectorError>.)
;; Also: P2 (D1541)
SetNext = $E289

;; <NextRecord::CheckEnd>, then ReadAtPointer.
;; Also: P30 (D1541)
CheckEnd = $E291

.endscope
.endscope

.scope Relative continued

;; Makes the active buffer hold the data block the side-sector pointer names, and the other buffer the block after. If
;; the block is already there nothing is read. If the wanted block is the buffer's next, it swaps buffers and jumps to
;; <Files::FreeInactiveBuffer>, which frees the old one and reads nothing after. Else it reads. The listing's "yes!" is
;; on the branch for the block not being there (Q10).
;; In: BufferPointer = the side-sector entry (the block's track and sector)
;; Also: POSBUF (D1541)
LoadBlocks = $E29C

.endscope

.scope Relative continued
.scope LoadBlocks

;; Not in the buffer: writes it if dirty (<Files::Flush>) and takes its link. If that is 0 (the last block) it goes
;; to <ReadWanted>; else, if the block wanted is that link, it swaps and frees the old buffer
;; (<Files::FreeInactiveBuffer>), reading nothing.
;; Also: P10 (D1541)
NotLoaded = $E2AA

;; Not the next: frees the inactive buffer (<Files::FreeInactiveBuffer>)...
;; Also: P75 (D1541)
NotNext = $E2BF

;; ...and reads the block wanted, and the one after into the other buffer (<Files::StartDoubleRead>).
;; Also: P80 (D1541)
ReadWanted = $E2C2

.endscope
.endscope

.scope Relative continued

;; Tests whether the active buffer holds the block named at (<Work3>): its header's block (<Files::GetBufferBlock>),
;; then <IsSameBlock>.
;; In: Work3 = the address of the track and sector wanted
;; Out: zero = set if it does
;; Also: BHERE (D1541)
IsInBuffer = $E2D0

;; Tests whether <Track> and <Sector> are the block named at (<Work3>).
;; In: Track, Sector, Work3 = the address of the track and sector to compare with
;; Out: zero = set if they are the same
;; Also: BHERE2 (D1541)
IsSameBlock = $E2D3

.endscope

.scope Relative continued
.scope IsSameBlock

;; The track matches: the sector.
;; Also: BH10 (D1541)
TestSector = $E2DC

.endscope
.endscope

.scope Relative continued

;; Makes the active buffer a block of empty records: zeros after the link, with $FF at each record's start, from
;; <ChannelNextRecord> (where the last record ended in the block before). It leaves <ChannelNextRecord> at the last
;; record's place, or 0 if it ends the block.
;; Also: NULBUF (D1541)
FillEmptyRecords = $E2E2

.endscope

.scope Relative continued
.scope FillEmptyRecords

;; Each byte from 2 to the block's end.
;; Also: NB10 (D1541)
ClearByte = $E2E9

;; Each record in the block: $FF at its start (the listing's comment says a carriage return; Q10).
;; Also: NB20 (D1541)
MarkRecord = $E2F1

;; Done.
;; Also: NB30 (D1541)
Done = $E303

.endscope
.endscope

.scope Relative continued

;; Reckons the next record's place: <ChannelNextRecord> + the record size; 0 gives 2.
;; In: Channel
;; Out: A = the place, carry = set if that is in the next block, X = Channel
;;
;; In the next block the place is moved past the link; exactly the block's end gives 2 with zero set.
;; Also: ADDNR (D1541)
AddRecordSize = $E304

.endscope

.scope Relative continued
.scope AddRecordSize

;; In the next block: 2 more, for its link.
;; Also: AN05 (D1541)
NextBlock = $E318

;; Done.
;; Also: AN10 (D1541)
Done = $E31B

.endscope
.endscope

.scope Relative continued

;; Extends the file to the record wanted. It counts the blocks and side sectors needed against the free blocks, then
;; adds blocks of empty records, with new side sectors as they fill, and writes the BAM, and ends at the record
;; (<SeekRecord>).
;; Entry:
;;   CheckRoom = with the end found (<Commands::CopyRelative>, the C command's code, enters here)
;; Errors:
;;   52 = `FILE TOO LARGE`
;;   50 = RECORD NOT PRESENT
;;   67 = ILLEGAL TRACK OR SECTOR, a bad side sector (<SeekEnd>)
;;   72 = DISK FULL, and 71 = `DIR ERROR`, from allocating a block (<Bam::AllocateNext>)
;; Also: ADDREL (D1541)
AddBlocks = $E31C

.endscope

.scope Relative continued
.scope AddBlocks

;; With the end found: counts the free blocks (<Bam::CopyFreeBlocks>) and what is needed.
;; Also: ADDR1 (D1541)
CheckRoom = $E33B

;; The side-sector pointer past the file's last entry.
;; Also: AR10 (D1541)
SetPointer = $E355

;; 52 `FILE TOO LARGE`: more than 6 side sectors, or not enough free blocks. It does not return.
;; Also: AR20 (D1541)
TooBig = $E363

;; The entries needed...
;; Also: AR25 (D1541)
CountNeeded = $E368

;; ...and the side sectors, into <CountBlocks::Start>; <Work2> set if it is one block.
;; Also: AR30 (D1541)
CountSideSectors = $E372

;; Against the free blocks (<BlockTotal>).
;; Also: AR35 (D1541)
CompareFree = $E38F

;; Room: <ChannelNextRecord> from the last block's sector link, and a new block linked to it.
;; Also: AR40 (D1541)
LinkNext = $E39D

;; Each new block but the last: in the other buffer, linked to one more new block, filled with empty records.
;; Also: AR45 (D1541)
NextBlock = $E3B6

;; The last new block: empty records, link ended (<EndLink>).
;; Also: AR50 (D1541)
LastBlock = $E3C8

;; Writes the block and puts its track and sector in the side sector, starting a new side sector (<NewSideSector>)
;; if that one is full.
;; Also: AR55 (D1541)
WriteAndRecord = $E3D4

;; The entry put (<PutSideSectorByte>); on while blocks remain.
;; Also: AR60 (D1541)
PutEntry = $E3F9

;; Ends the side sector (link 0, its last byte), writes it and the BAM, and finds the record again.
;; Also: AR65 (D1541)
Finish = $E418

;; Still not in the file: 50 RECORD NOT PRESENT. It does not return.
;; Also: AR70 (D1541)
NoRecord = $E444

.endscope
.endscope

.scope Relative continued

;; Starts a side sector in a new block. It copies the link table into it, adds itself to the table, writes it, makes it
;; the side-sector buffer, links the old one to it, and adds it to every earlier side sector's table.
;; Also: NEWSS (D1541)
NewSideSector = $E44E

.endscope

.scope Relative continued
.scope NewSideSector

;; The side sector before, read into the active buffer...
;; Also: NS40 (D1541)
ReadEarlier = $E4D1

;; ...the new side sector's track and sector put in its table, and written; on while earlier ones remain.
;; Also: NS50 (D1541)
AddToTable = $E4DE

.endscope
.endscope

.scope Errors continued

;; The error messages, as "nn, text,tt,ss" is built from them: each entry has its BCD number or numbers, then its text,
;; whose first and last bytes have bit 7 set, with tokens (the `WORD_` constants) for words that messages share. The
;; entries for the words themselves come last. <CopyMessage> searches the table from its start for a number.
;;
;; A message may have several numbers (20 to 24 and 27 are all READ ERROR); the numbers before a text are those of its
;; entry. Message 73 differs in the 1540 (`V170`).
;; Also: ERRTAB (D1541)
Messages = $E4FC

;; Sets the message for a job that failed, then ends the command like <Abort>, so it never returns.
;;
;; The job's track and sector, from <JobHeaders>, go in the message. Its error code, the low nybble of A, becomes the
;; DOS's number: codes 2 to 11 are 20 to 29, code 0 (the code $10) is 24, and code $0F is 74, drive not ready. While the
;; VALIDATE command runs, it instead sets <CommandNumber> to $FF, sets the message, reinitializes the drive and goes
;; straight to <Recover>.
;; In: A = the job's error code, X = the job's number
;; Errors: 20 to 29 and 74, by the code
;; Also: ERROR (D1541)
JobError = $E60A

;; The end of <Messages>, which <CopyMessage> stops its search at. It shares its address, `$E60A`, with <JobError>,
;; which owns it.
;;
;; The search stops only once its pointer is past this address, so it still compares the byte at it, <JobError>'s first
;; instruction, with the number it looks for: a one-byte overrun, harmless while no message has that number.
;; Also: ETEND (D1541)
MessagesEnd = $E60A

.endscope

.scope Errors continued
.scope JobError

;; Code 0, which is $10 with its high nybble dropped: error 24.
;; Also: ERR1 (D1541)
DecodingError = $E625

;; The code plus $20, less 2: 20 to 29 in BCD.
;; Also: ERR2 (D1541)
Convert = $E627

;; Validating? Then the message is set without ending the command.
;; Also: ERR3 (D1541)
CheckValidating = $E62D

;; Not validating: the number back, and on into <Abort>.
;; Also: ERR4 (D1541)
NotValidating = $E644

.endscope
.endscope

.scope Errors continued

;; Sets the message for an error, with the current track and sector, and ends the command with <Recover>: it never
;; returns.
;; In: A = the error's number, in BCD
;; Errors: the number in A
;; Also: CMDER2 (D1541)
Abort = $E645

;; Ends a failed command and goes idle: it never returns. It clears the command buffer and the deferred BAM write,
;; starts the error LED flashing, frees the internal channels, and resets the stack pointer to
;; <Controller::OVERFLOW_SIZE> (the stack's top at $0145). For a data channel, in -05 and -06 it then frees the channel,
;; unless it is a relative or direct one, of the listener or talker the bus had; in the earlier builds and the 1540 the
;; channel of the listener or talker is not freed, since the bus error routine called there releases the bus and goes
;; idle without returning.
;; Also: CMDER3 (D1541)
Recover = $E648

.endscope

.scope Errors continued
.scope Recover

;; Talking: the read channel. -01 to -03 and the 1540 call <Serial::BusError> here, which releases the bus and goes
;; idle without returning, so the channel is not freed; -05 and -06 have three NOPs and go on to free it.
;; Also: TLKERR (D1541)
WhileTalking = $E680

;; Listening: the write channel.
;; Also: LSNERR (D1541)
WhileListening = $E688

;; Frees the channel in <Channel> unless its file is a relative or direct one, whose type <Files::ChannelType> gives
;; as <TYPE_RELATIVE> or above.
;; Also: TLERR (D1541)
FreeChannel = $E68E

;; On to the idle loop, which never returns.
;; Also: ERR10 (D1541)
ToIdle = $E698

.endscope
.endscope

.scope Errors continued

;; Makes a number below 100 BCD by counting up in decimal mode, then puts its digits like <PutBcd>.
;; In: A = a number from 0 to 99, Y = the offset into the message being built, at (<CommandPointer>+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2, decimal = clear
;; Also: HEXDEC (D1541)
PutDecimal = $E69B

.endscope

.scope Errors continued
.scope PutDecimal

;; One count up, for each unit of the number.
;; Also: HEX0 (D1541)
Count = $E69F

;; The count is done: binary mode again.
;; Also: HEX5 (D1541)
Converted = $E6AA

.endscope
.endscope

.scope Errors continued

;; Puts a BCD number's two digits, as characters, at the message's end.
;; In: A = the BCD number, Y = the offset into the message being built, at (<CommandPointer>+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2
;; Also: BCDDEC (D1541)
PutBcd = $E6AB

;; Puts a digit's character at the message's end.
;; In: A = the digit, in the low nybble, Y = the offset into the message being built, at (<CommandPointer>+2)
;; Out: A = the character, Y = advanced by 1
;; Keeps: X
;; Also: BCD2 (D1541)
PutDigit = $E6B4

;; Stops the error LED's flashing and sets the message 00, OK,00,00, as <SetMessage> does.
;; Also: OKERR (D1541)
SetOk = $E6BC

;; Sets the message for an error with no block: its track and sector are 0.
;; In: A = the error's number, in BCD
;; Also: ERRTS0 (D1541)
SetMessageWithoutBlock = $E6C1

;; Builds the error message "nn,TEXT,tt,ss" in <ErrorBuffer>, with the current track and sector, and makes the error
;; channel ready to talk it.
;;
;; The message's first byte goes to the channel's byte, its last byte's offset to the channel's last, and the channel's
;; status is set to <CHANNEL_TALK>. The channel's read position, (<CommandPointer>+2), is left at the message's second
;; byte.
;; In: A = the error's number, in BCD
;; Out:
;;   ChannelByte+MESSAGE_CHANNEL = the message's first byte
;;   ChannelLastByte+MESSAGE_CHANNEL = the offset of the message's end
;;   ChannelStatus+MESSAGE_CHANNEL = <CHANNEL_TALK>
;; Uses: A, X, Y, CommandPointer+2, CommandPointer+3, ErrorBuffer
;; Also: ERRMSG (D1541)
SetMessage = $E6C7

;; Finds an error's entry in <Messages> and copies its text to the message being built, with its tokens expanded: it
;; calls itself for each. It copies nothing when no entry has the number.
;; In: A = a BCD error number or a word token, Y = the offset into the message, at (<CommandPointer>+2)
;; Out: X = 0, Y = advanced past the text
;; Keeps: Work0, Work0+1
;; Also: ERMOVE (D1541)
CopyMessage = $E706

.endscope

.scope Errors continued
.scope CopyMessage

;; Does the byte at the pointer match the number?
;; Also: E10 (D1541)
Compare = $E718

;; No: past the entry's text, to its last byte.
;; Also: E20 (D1541)
SkipText = $E722

;; Is the pointer past <MessagesEnd>? Only then it is the table's end: a byte at it is still compared.
;; Also: E30 (D1541)
CheckEnd = $E727

;; The next byte, with the number back.
;; Also: E40 (D1541)
Next = $E735

;; Not in the table.
;; Also: E45 (D1541)
NotFound = $E739

;; The entry: past its other numbers, to its text's first byte, which has bit 7 set.
;; Also: E50 (D1541)
Found = $E73D

;; Each byte of the text, to the last, which has bit 7 set.
;; Also: E55 (D1541)
CopyText = $E742

;; <Work0> back.
;; Also: E90 (D1541)
Done = $E74D

.endscope
.endscope

.scope Errors continued

;; Puts a byte of a message's text at the message's end: a character as it is, a token as a space and then its word.
;; In: A = the byte without bit 7, Y = the offset into the message, at (<CommandPointer>+2)
;; Out: Y = advanced; X = 0 after a token
;; Also: E60 (D1541)
PutMessageByte = $E754

.endscope

.scope Errors continued
.scope PutMessageByte

;; A character: put as it is.
;; Also: E70 (D1541)
Character = $E763

.endscope
.endscope

.scope Errors continued

;; Moves the table pointer on one byte, then reads it as <AdvanceAndRead::Read> does.
;; In: X = 0, Work0 = the pointer
;; Entry:
;;   Read = reads the byte at the pointer without moving it: A = the byte without bit 7, carry = bit 7, which a text's
;;     first and last byte have set
;; Also: EADV1 (D1541)
AdvanceAndRead = $E767

.endscope

.scope Errors continued
.scope AdvanceAndRead

;; Reads the table's byte at the pointer.
;; Also: EA10 (D1541)
Read = $E76D

.endscope
.endscope

.scope Errors continued

;; Reads the byte at the table pointer as <AdvanceAndRead::Read> does, then moves the pointer on one byte.
;; In: X = 0, Work0 = the pointer
;; Out: A = the byte without bit 7, carry = bit 7
;; Also: EADV2 (D1541)
ReadAndAdvance = $E775

.endscope

.scope Errors continued
.scope ReadAndAdvance

;; Returns.
;; Also: EA20 (D1541)
Done = $E77E

.endscope
.endscope

.scope Startup continued

;; Start-up calls it last. Before -05, and in the 1540, it is the boot loader: with CLK and DATA both pulled (a clip on
;; the bus), it waits for the clip to come off, then loads the first utility on the disk, as the `&` command would. -05
;; removed it, because it does not work on the serial bus: there it is an RTS, 33 bytes of NOPs and another RTS.
;; Also: BOOT (D1541)
Boot = $E780

.endscope

.scope Commands continued

;; Loads a utility from the disk and runs it, as the `&` command: it never returns. The command's first name is looked
;; up, and opened as a user file (type 3; the listing's comment says 5). Then each record, a load address, a count, that
;; many bytes and a checksum byte, is stored, and the first record's address is jumped to, with the file count in
;; <SecondStreamEnd> as the command left it for the utility.
;;
;; The older builds' boot loader (before -05, and the 1540's) enters the routine at `AfterName`, after the name scan,
;; with the name `*` set.
;; Errors: 39 = the name is not found, 50 = a record's checksum is wrong, 51 = the file ends within a record
;; Also: UTLODR (D1541)
LoadUtility = $E7A3

.endscope

.scope Commands continued
.scope LoadUtility

;; <SecondStreamEnd> back; the file's first block, from its entry, and opened as a user file.
;; Also: UTLD00 (D1541)
Found = $E7C5

;; The checksum, in <Work1>, cleared; the record's address into <Work2> and <Work3>, kept on the stack for the first
;; record (<Work0> flags it).
;; Also: UTLD10 (D1541)
NextRecord = $E7D8

;; The byte count into <Work4>.
;; Also: UTLD20 (D1541)
ReadCount = $E7FA

;; Each byte to the address, and into the checksum.
;; Also: UTLD30 (D1541)
StoreByte = $E802

;; <Work4> down; after the last byte, the checksum byte is compared with the sum.
;; Also: UTLD35 (D1541)
CountDown = $E817

;; Not the file's end: the next record; at the end, a jump to the first record's address.
;; Also: UTLD50 (D1541)
CheckEnd = $E82C

;; Gets the next byte of the file (<GetInternalByte>). A record's bytes never include the file's last byte, which is
;; read as its checksum with <GetInternalByte> alone: reaching it here (<MoreBytes> 0) is error 51, with the block's
;; track and sector.
;; Out: A = the byte
;; Errors: 51 = the record overran the file
;; Also: GTABYT (D1541)
GetByte = $E839

.endscope
.endscope

.scope Commands continued
.scope LoadUtility continued
.scope GetByte

;; The byte.
;; Also: GTABYE (D1541)
Return = $E848

.endscope
.endscope
.endscope

.scope Commands continued
.scope LoadUtility continued

;; Adds a byte to the checksum, with the carry added back in.
;; In: A = the byte
;; Out: A = <Work1> = the new sum
;; Also: ADDSUM (D1541)
AddToChecksum = $E84B

.endscope
.endscope

.scope Serial continued

;; The IRQ's ATN case, called by the controller's interrupt: reads <Via1PortAHandshake>, which clears CA1's flag, and
;; sets <AtnPending> for the idle loop to serve.
;; Keeps: X, Y
;; Also: ATNIRQ (D1541)
AtnInterrupt = $E853

;; Serves ATN: the computer is sending commands. It abandons what the drive was doing, restarting the stack, answers
;; that a device is here, and takes the command bytes: `UNLISTEN` and `UNTALK`, the drive's own listen and talk
;; addresses, and a secondary address, which for a CLOSE ($Ex) closes the channel at once. When ATN ends it goes on as
;; it was told: <Listen>, or <Talk>, or, with nothing addressed, to <BusError>.
;;
;; It is reached by a jump, from the idle loop when <AtnPending> is set and from <CheckAtn> when a wait finds ATN
;; pulled, and never returns: every way out ends in <Idle::Loop>, or in this routine again at the next ATN.
;; Entry:
;;   AtnEnded = ATN is over, which <CheckAtn> finds in the middle of a receive while the commands are being taken
;; Also: ATNSRV (D1541)
HandleAtn = $E85B

.endscope

.scope Serial continued
.scope HandleAtn

;; Waits for the computer to release CLK, which says that it is sending; or for ATN to end.
;; Also: ATNS15 (D1541)
WaitClockReleased = $E87B

;; Takes a command byte, sent under ATN, with <ReceiveByte>.
;; Also: ATN30 (D1541)
NextCommand = $E884

;; Is it `UNTALK`, which stops the talker?
;; Also: ATN35 (D1541)
NotUnlisten = $E891

;; Is it the drive's talk address? Then it is to talk, and no longer to listen.
;; Also: ATN40 (D1541)
NotUntalk = $E89B

;; Is it the drive's listen address? Then it is to listen, and no longer to talk.
;; Also: ATN45 (D1541)
NotTalk = $E8A9

;; Is it a secondary address? Any byte with <SECONDARY_MARK>'s bits is: $60 to $7F or $E0 to $FF. Its number is kept
;; as <SecondaryAddress> and the whole byte as <SecondaryCommand>, and a CLOSE closes the channel now, with
;; interrupts on. Any other secondary address is the last command byte, so the wait for ATN's end follows. The
;; listing warns that the close may not return in time for that wait.
;; Also: ATN50 (D1541)
NotListen = $E8B7

;; Is ATN still pulled? Then another command byte follows.
;; Also: ATN95 (D1541)
StillAtn = $E8D2

;; ATN has ended: the commands are done, so the drive does what it was told. It leaves ATN mode and releases ATNA,
;; which returns the control of DATA to the hardware, then goes to <Listen> if it was addressed to listen. <Listen>
;; never returns, so the jump after it is not reached.
;; Also: ATNS20 (D1541)
AtnEnded = $E8D7

;; Was it addressed to talk? Then it releases DATA, pulls CLK, which tells the computer that it is not yet sending,
;; and becomes the talker, <Talk>, which returns when the channel has nothing more to send.
;; Also: ATN100 (D1541)
NotListening = $E8ED

;; Nothing addressed, or the talker has finished: releases the lines and goes idle, through <BusError>.
;; Also: ATN110 (D1541)
ToBusError = $E8FA

;; A byte that is not for this drive: no listen, talk or secondary address of its own. Only ATNA stays set, so DATA
;; is released, and with no other device pulling it the computer finds that no one answers.
;; Also: ATN120 (D1541)
NotForUs = $E8FD

;; Waits for ATN to end, with no more command bytes taken.
;; Also: ATN122 (D1541)
WaitAtnEnd = $E902

.endscope
.endscope

.scope Serial continued

;; The drive as talker, once it is addressed to talk: sends the bytes of the channel that the secondary address names,
;; each with the next one got from the file, and the last with EOI, until ATN comes. It returns when that secondary
;; address has no channel ready to talk or the channel has no more to send; ATN, or a bus error, leaves for <HandleAtn>
;; or <BusError> instead.
;;
;; Interrupts are off, except across <Files::NextByte>, which can wait for a disk job that the controller's interrupt
;; runs.
;; In: SecondaryAddress = the channel's secondary address, as <Files::FindReadChannel> takes it
;; Also: TALK (D1541)
Talk = $E909

.endscope

.scope Serial continued
.scope Talk

;; Each byte: is the channel ready to talk, its <ChannelStatus> bit 7 set?
;; Also: TALK1 (D1541)
NextByte = $E90F

;; Nothing to send: returns.
;; Also: NOTLK (D1541)
NotReady = $E915

;; Starts a byte. CLK is pulled; it reads DATA, and releases CLK, which tells the listeners that the talker is ready
;; to send. If DATA was already released then, it goes to the EOI handshake whatever the channel says: the listing's
;; fix, added to correct a verify error.
;; Also: TLK05 (D1541)
ReadyToSend = $E916

;; Waits for the listeners to release DATA, which says that they are ready for the byte. If <CHANNEL_MORE> is set in
;; the channel's <ChannelStatus>, more bytes follow and this one goes without EOI, at <WaitReady>; if it is clear
;; this is the last byte, and the EOI handshake follows.
;; Also: TALK2 (D1541)
WaitListener = $E925

;; The EOI: by holding CLK released for longer than the listener waits, the talker marks the byte as the last. The
;; listener answers by pulsing DATA, so this waits first for DATA to be released...
;; Also: TLK02 (D1541)
EoiReleased = $E937

;; ...and then for it to be pulled again, which is the acknowledgement.
;; Also: TLK03 (D1541)
EoiAcknowledged = $E941

;; Pulls CLK, and waits for the listeners to release DATA again: they are ready for the first bit.
;; Also: NOEOI (D1541)
WaitReady = $E94B

;; Each bit, low bit first. DATA must be released at this point: if a listener holds it, the bus is in error and it
;; goes to <BusError>. The bit goes out on DATA, released for a 1, from the channel's byte, which is shifted down
;; through the carry.
;; Also: ISR01 (D1541)
NextBit = $E95C

;; A 1: DATA released.
;; Also: ISRHI (D1541)
BitOne = $E973

;; Clocks the bit: releases CLK, which says that DATA now holds it.
;;
;; The 1541 then holds it for 40 microseconds more (`SlowDown`) when <SerialNoDelay> is 0, the VIC-20's speed, and
;; not when it is nonzero, the 64's; and pulls CLK and releases DATA again (`PullClockAndReleaseData`). The 1540 has
;; neither the speed test nor the delay.
;; Also: ISRCLK (D1541)
ClockBit = $E976

;; Ends the bit with <PullClockAndReleaseData>: CLK pulled and DATA released, so the next bit can be set up.
;; Also: ISR03 (D1541)
EndBit = $E980

;; The byte is out. Waits for a listener to pull DATA, which accepts it; then gets the file's next byte, with
;; interrupts on, and sends it from the top.
;; Also: ISR04 (D1541)
WaitAccepted = $E987

;; A bus error: on to <BusError>.
;; Also: FRMERX (D1541)
ToBusError = $E999

.endscope
.endscope

.scope Serial continued

;; Releases DATA: clears its output bit in <Via1PortB>, so that the line is pulled up.
;; Out: A = the port B value written
;; Keeps: X, Y
;; Also: DATHI (D1541)
ReleaseData = $E99C

;; Pulls DATA low: sets its output bit in <Via1PortB>.
;; Out: A = the port B value written, zero = clear, which <Talk> takes as an always branch
;; Keeps: X, Y
;; Also: DATLOW (D1541)
PullData = $E9A5

;; Pulls CLK low: sets its output bit in <Via1PortB>.
;; Out: A = the port B value written, zero = clear
;; Keeps: X, Y
;; Also: CLKLOW (D1541)
PullClock = $E9AE

;; Releases CLK: clears its output bit in <Via1PortB>, so that the line is pulled up.
;; Out: A = the port B value written
;; Keeps: X, Y
;; Also: CLKHI (D1541)
ReleaseClock = $E9B7

;; Reads the lines steadily: reads <Via1PortB> until two reads in a row agree. A bit is set while its line is pulled:
;; `DATA_IN`, `CLOCK_IN` and, in bit 7, ATN.
;; Out: A = the port B value
;; Keeps: X, Y
;; Also: DEBNC (D1541)
ReadLines = $E9C0

;; Receives a byte from the talker, as the computer's own receive does from its end: for each of eight bits waits for
;; CLK released, which says that DATA holds the bit, and shifts it in, low bit first. A talker that holds CLK back for
;; more than about 256 microseconds before the first bit marks the byte as the last (EOI), which is acknowledged by
;; pulsing DATA and clears <MoreBytes>. Its waits call <CheckAtn>, so an ATN that comes (or ends, in ATN mode) leaves
;; this routine for good, except two: the wait for each bit's CLK (`WaitClockHigh`) does not, and in -05 and -06 neither
;; does the wait for DATA in `ReceiveBytePatch`.
;; Out: A = the byte, MoreBytes = 0 when the byte was sent with EOI (it is not set here)
;; Keeps: Y
;; Entry:
;;   WaitForClock = Waits for CLK to be pulled, or for the timer to run out, which is an EOI (`ReceiveBytePatch` returns
;;     here)
;; Also: ACPTR (D1541)
ReceiveByte = $E9C9

.endscope

.scope Serial continued
.scope ReceiveByte

;; Waits for the talker to release CLK, which says that it is ready to send; answers by releasing DATA, and starts
;; timer 1 for the wait for the first bit, with <EOI_TIMER_HIGH>. -05 and -06 start it in a patch
;; (`ReceiveBytePatch`).
;; Also: ACP00A (D1541)
WaitForTalker = $E9CD

;; Waits for CLK to be pulled, which starts the first bit, unless timer 1 runs out first: the talker took too long,
;; and this is an EOI.
;; Also: ACP00 (D1541)
WaitForClock = $E9DF

;; An EOI. Acknowledges it by pulling DATA...
;; Also: ACP00B (D1541)
Eoi = $E9F2

;; ...for a short count...
;; Also: ACP02 (D1541)
EoiPulse = $E9F7

;; ...then releases it, waits for the talker to pull CLK, and records the EOI in <MoreBytes>, which is 0 when the
;; byte is the last.
;; Also: ACP02A (D1541)
WaitClockAfterEoi = $E9FD

;; Each bit: waits for the talker to release CLK, which says that DATA now holds the bit, and shifts it into
;; <DataByte>, from the top, so that after eight the first bit is the lowest. The first bit comes here from
;; <WaitForClock>, or after an EOI; the others from <WaitClockLow>.
;;
;; In -01 and the 1540 the CLK wait and the DATA read are two reads. From -02 on one read gives both: the DATA bit
;; goes into the carry as the CLK bit is tested, so the bit is the one that was there when CLK was released.
;; Also: ACP01 (D1541), ACP03 (D1541)
WaitClockHigh = $EA0B

;; Waits for the talker to pull CLK again, which ends the bit; after the eighth, accepts the byte by pulling DATA
;; and returns it.
;; Also: ACP03A (D1541)
WaitClockLow = $EA1A

.endscope
.endscope

.scope Serial continued

;; The drive as listener, once it is addressed to listen: receives each byte the computer sends, and hands it to
;; <Files::AcceptByte>, for the channel the secondary address names. If there is no channel to listen to, and the
;; secondary address is not an OPEN (<SECONDARY_OPEN>), whose bytes are the name of the file, it is a bus error.
;;
;; It never returns: it loops for each byte, and leaves through <BusError> or, when ATN comes, <HandleAtn>.
;; In: SecondaryAddress = the channel's secondary address, SecondaryCommand = the whole byte
;; Also: LISTEN (D1541)
Listen = $EA2E

.endscope

.scope Serial continued
.scope Listen

;; No write channel, or not ready to listen (<ChannelStatus> bit 0 clear): is it an OPEN?
;; Also: LSN15 (D1541)
NotWriting = $EA39

;; Receives a byte, and, with interrupts on, hands it to <Files::AcceptByte>; then starts again with the next, which
;; looks for the channel again.
;; Also: LSN30 (D1541)
NextByte = $EA44

.endscope
.endscope

.scope Serial continued

;; How the drive gives up on the bus: releases DATA, CLK and ATNA, by clearing <Via1PortB>, and goes to the idle loop.
;; The computer sees the lines released and takes it as a device error. The stack is not restarted; the next ATN does
;; that. It is reached by a jump, or a call that does not return, from the talker, the listener and the error channel's
;; routines.
;; Also: ILERR (D1541), FRMERR (D1541), ITERR (D1541)
BusError = $EA4E

;; Checks ATN, for every wait in the bus code, and acts on a change at once. In ATN mode (<AtnMode>), taking the
;; commands, it returns while ATN is pulled and goes to <HandleAtn::AtnEnded> when it ends; otherwise it returns while
;; ATN is released and goes to <HandleAtn> when it is pulled, which drops the caller.
;; Keeps: X, Y
;; Also: TSTATN (D1541)
CheckAtn = $EA59

.endscope

.scope Serial continued
.scope CheckAtn

;; Nothing changed: returns.
;; Also: TSTRTN (D1541)
Done = $EA62

;; Not in ATN mode: is ATN pulled? Then the computer is sending commands.
;; Also: TSTA50 (D1541)
NotAtnMode = $EA63

;; ATN has ended: on to <HandleAtn::AtnEnded>.
;; Also: TATN20 (D1541)
ToAtnEnded = $EA6B

.endscope
.endscope

.scope Startup continued

;; The self-test's failure: blinks the activity LED, for ever. The number of blinks says what failed: one for zero page,
;; two for the upper ROM, three for the lower, four for the RAM. The count is kept in the stack pointer, since the RAM
;; may be bad. After the blinks the LED stays dark for three more off-delays, each half a blink, and it starts again.
;;
;; It never returns: the drive stays here until it is reset. Zero page's failure comes in at the top, with X = 0; the
;; others at `Numbered`, with the failed test's number in <Temporary>.
;; Entry:
;;   Numbered = The failed test's number, from <Temporary>, becomes the count of blinks less one
;;   LedsLit = Where <BlinkFaultPatch> returns, with the LEDs on
;; Also: PEZRO (D1541)
BlinkFault = $EA6E

.endscope

.scope Startup continued
.scope BlinkFault

;; The other tests' entry: the count is the test's number in <Temporary>, and goes into the stack pointer.
;; Also: PERR (D1541)
Numbered = $EA71

;; Starts the blinks again, with the whole count.
;; Also: PE20 (D1541)
Again = $EA74

;; One blink: lights the activity LED (<LED_DRIVE0>; <LED_DRIVE1> is 0 and adds nothing), through <BlinkFaultPatch>,
;; which also makes VIA 2's port B drive the LEDs.
;; Also: PE30 (D1541)
Blink = $EA75

;; Where <BlinkFaultPatch> returns, the LEDs lit: waits with them on, a delay loop in which Y counts the outer
;; passes down to 0 and A the inner ones up to 256.
;; Also: REA7D (D1541)
LedsLit = $EA7D

;; The delay, LEDs on: the first outer pass starts the inner count from Y, the later ones from 0...
;; Also: PD10 (D1541)
OnOuter = $EA7E

;; ...and counts to 256. When the passes are done the LEDs go off.
;; Also: PD20 (D1541)
OnInner = $EA7F

;; The same delay, LEDs off. It counts the blinks down in X as well: another blink while X stays 0 or more, then it
;; waits three more times (X down to $FC) before it starts over.
;; Also: PE40 (D1541)
Pause = $EA8E

;; The delay, LEDs off: each outer pass...
;; Also: PD11 (D1541)
OffOuter = $EA8F

;; ...counts to 256.
;; Also: PD21 (D1541)
OffInner = $EA90

.endscope
.endscope

.scope Startup continued

;; The reset vector's target, which the user command UJ also reaches: sets the processor up, tests the drive, sets its
;; tables up and runs the boot loader, and falls into the idle loop. It never returns.
;;
;; The tests are zero page (each byte takes its own address, counts up 256 times back to it and clears), both 8 KB ROMs
;; (each sums to its own first page) and the RAM to $07FF (an address-sensitive pattern, then its inverse). A failure
;; blinks the activity LED in <BlinkFault>. Then <Reset::Initialize> sets up the drive.
;;
;; With interrupts off and binary mode set it makes VIA 1's port A all outputs. In -05 and -06 that is done in a patch
;; (`ResetPatch`), which also sets up the bus lines for the self-test and returns at `SelfTest`.
;; Entry:
;;   SelfTest = The self-test, after port A's set-up
;;   Initialize = The tests passed, and where the NMI vector points, so <Reinitialize> comes here
;; Also: DSKINT (D1541)
Reset = $EAA0

.endscope

.scope Startup continued
.scope Reset

;; The self-test, after port A's set-up: X is $FF, so it wraps to 0.
;; Also: DKIT10 (D1541)
SelfTest = $EAA7

;; Fills zero page, each byte with its own address.
;; Also: PU10 (D1541)
FillZeroPage = $EAAC

;; Each byte: does it still hold its address? If not, the failure is zero page's, and blinks once.
;; Also: PU20 (D1541)
CheckZeroPageByte = $EAB2

;; Increments the byte 256 times, which must bring it back to the address; then zeroes it, and it must read 0.
;; Also: PU30 (D1541)
CountUp = $EAB7

;; Tests an 8 KB ROM, first the upper one, then the lower: counts <Temporary> up for the failure blinks, then sums
;; the ROM's bytes from the top page down, each carry added into the next byte. The sum, with the last carry, must
;; equal the ROM's first page, $E0 or $C0; the <UpperRomChecksum> byte makes it so for the upper and
;; <LowerRomChecksum> for the lower. After both it goes on.
;; Also: RM10 (D1541)
TestRom = $EAC9

;; Each page, downwards.
;; Also: RT10 (D1541)
NextPage = $EAD5

;; Each byte of the page.
;; Also: RT20 (D1541)
AddByte = $EAD7

;; Fills pages 1 to 7, each byte with its low address plus its page: a pattern in which no two bytes of a page share
;; a value.
;; Also: RA10 (D1541)
FillRam = $EAF2

;; Checks each page, downwards...
;; Also: RA30 (D1541)
CheckRamPage = $EB02

;; ...each byte, from the top: it must hold the pattern; then it gets the pattern's inverse, which must read back;
;; then it is left 0. Any difference blinks four times.
;; Also: RA40 (D1541)
CheckRamByte = $EB04

;; A ROM or RAM failure: on to <BlinkFault::Numbered>, with the test's number in <Temporary>.
;; Also: PERR2 (D1541)
ToBlinkFault = $EB1F

;; The tests passed, and the NMI vector points here (<Reinitialize> jumps through it), so a reinitialization comes
;; with no self-test. It sets up everything the DOS keeps in RAM, in this order:
;;
;; - the stack, the LEDs off, and the ATN interrupt on VIA 1's CA1;
;; - the drive's talk and listen addresses, from the device jumpers: <DEFAULT_TALK_ADDRESS> with the jumpers'
;;   number;
;; - the buffers' pointers, <BufferPositions>, from <BufferPages>, and those of the command and error buffers;
;; - the channels and secondary addresses, free, with the command and error channels taken;
;; - the buffers' use, the disk changed flags, the user commands' vectors and the use order of the channels;
;; - the controller and its mechanism, the NMI vector, the sector interleave and the retries;
;; - message 73, the DOS version, as the error channel's first message;
;; - the bus lines: in -05 and -06 released and then driven, before -05 and in the 1540 driven and then released;
;; - the boot loader, and then the idle loop.
;;
;; It does not return: it falls into the idle loop.
;; Also: DIAGOK (D1541)
Initialize = $EB22

;; Each data buffer's pointer, its page from <BufferPages>; then the command and error buffers' pointers.
;; Also: INTT1 (D1541)
NextBuffer = $EB4F

;; Marks every secondary address as having no channel, $FF in <SecondaryChannels>.
;; Also: DSKIN1 (D1541)
ClearChannelTable = $EB76

;; Frees each channel's buffers: $FF in <ChannelBuffer>, <ChannelSecondBuffer> and <ChannelSideSector>, for the six
;; channels.
;; Also: DSKIN2 (D1541)
FreeBuffers = $EB7E

.endscope
.endscope

.scope Idle continued

;; The idle loop, which the DOS runs when the bus and the controller have nothing for it. Entering it at `Loop` releases
;; CLK, DATA and ATNA and runs a command that is waiting in the command channel. Every pass ends by jumping to
;; <Idle::Loop::NextPass>, so only that entry does those two things. Each pass serves ATN when the interrupt has left it
;; pending (<Serial::HandleAtn>, which ends in this loop again), lights the activity LED for a drive while a file is
;; open or a job runs on it, and flashes the error LED. It never returns.
;; Also: IDLE (D1541)
Loop = $EBE7

.endscope

.scope Idle continued
.scope Loop

;; Each pass starts here: has ATN set <AtnPending>? Then the computer wants the bus.
;; Also: IDL1 (D1541)
NextPass = $EBFF

;; Counts, for each drive, its open files and its running jobs: drive 0's in <Temporary>, drive 1's in <Temporary1>.
;; The secondary addresses go first, 14 down to 0, counted in <Temporary3>.
;; Also: IDL01 (D1541)
CountActive = $EC07

;; Each <SecondaryChannels> entry that is not $FF is a file open: its channel's active buffer's last job
;; (<LastJobs>) says which drive it is on.
;; Also: IDL2 (D1541)
NextChannel = $EC12

;; The next secondary address; then the jobs.
;; Also: IDL3 (D1541)
SkipChannel = $EC2B

;; Each job in the queue with its top bit set is still running: its drive bit says which drive it is for.
;; Also: IDL4 (D1541)
NextJob = $EC31

;; The next job. Then the LEDs, with interrupts off, since an interrupt changes <DriveControl>: the new value is
;; built on the stack, from the current one less the drive's LED, and <DriveNumber> is kept in <Work0>. Drive 0 is
;; busy if <Temporary> is nonzero; if its <DiskChanged> flag is also set, its channels are closed first
;; (<Files::FreeDriveChannels>).
;; Also: IDL5 (D1541)
SkipJob = $EC3B

;; The busy drive's LED on.
;; Also: IDL6 (D1541)
LightDrive0 = $EC58

;; Drive 1, the same with its own counter and flag; its LED bit is 0, since the 1541 has no second drive.
;; Also: IDL7 (D1541)
Drive1 = $EC5C

;; The busy drive's LED on (a bit that is 0).
;; Also: IDL8 (D1541)
LightDrive1 = $EC69

;; Puts <DriveNumber> back, and takes the LEDs from the stack. While <ErrorFlash> is nonzero the error LED is
;; flashing, and the LEDs' current state is used instead, so the flash is not lost. The listing's special case, a
;; count of $80, the flash's first pass, never happens: <Errors::StartFlashing> starts the count at $50, so the test
;; always goes on to the timer.
;; Also: IDL9 (D1541)
CheckFlashing = $EC6D

;; Times one unit of the flash: VIA 1's timer 1, started at $A0xx, takes about 8 milliseconds to fall below $8000.
;; While it is still above, nothing counts; once it has fallen, it is started again and one unit counts.
;; Also: IDL10 (D1541)
Timing = $EC81

;; One unit counted off <ErrorFlash>. When it reaches 0 the error LED's bit (<ErrorLed>) is toggled, and the count
;; starts again from 16 units.
;; Also: IDL11 (D1541)
CountDown = $EC8B

;; Sets the LEDs in <DriveControl>, and starts the next pass.
;; Also: IDL12 (D1541)
SetLeds = $EC98

.endscope
.endscope

.scope Directory continued

;; Lists the directory as a BASIC program for LOAD "$", through a read channel with one buffer.
;;
;; The program's first two bytes are its load address, <LISTING_LOAD_ADDRESS>. Then each line is a link word
;; (<LINK_PLACEHOLDER>), its line number, the line's 27 bytes of text from <ListingLine> and a 0, 32 bytes with the line
;; number's two bytes, so a buffer holds eight lines. The first line is the disk's header, with the drive as its number,
;; which <Files::LoadDirectory> has built with <HeaderLine>; the others come from <NextLine>, until the `BLOCKS FREE`
;; line, then the three zero bytes that end the program. The header's text is two bytes shorter than the others', which
;; makes room for the load address, so the first buffer holds eight lines as well.
;; In: BlockTotal = the header line's number, ListingLine = its text, with the first matching entry already found
;; Out: A = <DataByte>, the channel's first buffer full, or holding all of the listing, with its pointer at 0, the
;;   listing active and the channel ready to talk
;; Errors: 70, NO CHANNEL, when no channel or buffer is free
;; Entry:
;;   FillBuffer = fills the active buffer with the next lines, from the next entry (<NextListingByte> enters here for
;;     each buffer after the first)
;; Also: STDIR (D1541)
StartListing = $EC9E

.endscope

.scope Directory continued
.scope StartListing

;; Puts the lines of the next entries into the active buffer, until it is full or the entries end.
;;
;; <Files::PutByte> sets zero when it fills the buffer, so a line's last byte, the 0, ends the loop at the end of
;; the eighth line.
;; Also: DIR1 (D1541)
FillBuffer = $ECEA

;; Makes the filled buffer ready to read: its pointer goes back to 0, the listing is marked active and the channel
;; is ready to talk, and A is <DataByte>. The buffer is full, or has the end of the listing in it.
;; Also: DIR10 (D1541)
BufferFull = $ED0D

;; Puts in the last line, `BLOCKS FREE` with the drive's free blocks as its number, then the program's end, three
;; zeros: the line's own, and the zero link that no next line follows. The channel's last byte is the one before the
;; buffer's pointer, so reading stops there, with EOI. Ends in <BufferFull>.
;; Also: DIR3 (D1541)
LastLine = $ED23

.endscope
.endscope

.scope Directory continued

;; Puts the 27 bytes of the listing line's text, from <ListingLine>, into the active buffer.
;; Out: Y = `LISTING_TEXT_LENGTH`
;; Errors: 61, FILE NOT OPEN, when there is no active buffer
;; Also: MOVBUF (D1541)
PutLineText = $ED59

.endscope

.scope Directory continued
.scope PutLineText

;; Puts each byte.
;; Also: MOVB1 (D1541)
Loop = $ED5B

.endscope
.endscope

.scope Directory continued

;; Gives the listing's next byte, from the active buffer, and when that was the buffer's last, makes the buffer ready
;; for the lines after it.
;;
;; At the end of the last buffer the channel's status becomes <CHANNEL_TALK_LAST>, so the byte goes out with EOI; before
;; it, <StartListing::FillBuffer> refills the buffer, whose pointer has wrapped to 0.
;; Out: A = the byte
;; Errors: 61, FILE NOT OPEN, with no active buffer, and the errors of reading the directory for the next lines
;; Also: GETDIR (D1541)
NextListingByte = $ED67

.endscope

.scope Directory continued
.scope NextListingByte

;; The byte was the buffer's last: if the listing ends in this buffer, its status says the byte is the last, and
;; otherwise the next lines are put in.
;; Also: GETD3 (D1541)
BufferEnd = $ED6D

;; Puts the next lines in the buffer, and gives the byte again.
;; Also: GD1 (D1541)
Refill = $ED7E

.endscope
.endscope

.scope Directory continued

;; The V command: the BAM is rebuilt from the directory. It marks every block free, then used for the directory's own
;; blocks and for each closed file's, and for a relative file's side sectors too. An entry of a file that was never
;; closed is deleted, so its blocks stay free. Then the BAM is written.
;;
;; The command ends by jumping to <Commands::Finish>, which returns to the caller (to <Commands::Fail> if an error is
;; held).
;; Errors: 66, ILLEGAL TRACK OR SECTOR, for a file's first block, or its first side sector, that is not on the disk
;; Also: VERDIR (D1541), VALDAT (D1541)
Validate = $ED84

.endscope

.scope Directory continued
.scope Validate

;; Marks the directory's own chain, which starts with the BAM sector, 18/0, then writes the BAM and ends the
;; command.
;; Also: VD10 (D1541)
Finish = $ED9C

;; Marks a closed file's blocks. A relative file's side sectors come first, found by the entry's own pointer to
;; them; the file's first block's track and sector are kept on the stack meanwhile.
;; Also: VD15 (D1541)
ClosedFile = $EDB3

;; Marks the file's chain of data blocks.
;; Also: VD17 (D1541)
DataBlocks = $EDCB

;; Goes on to the next entry in use, and finishes when there are none.
;; Also: VD20 (D1541)
NextFile = $EDD4

;; Marks a closed file, whose type byte has bit 7 set; deletes the entry of any other.
;; Also: VD25 (D1541)
CheckEntry = $EDD9

.endscope
.endscope

.scope Directory continued

;; Marks as used in the BAM each block of the chain that starts at <Track> and <Sector>, following the links, which it
;; reads through the internal read channel.
;;
;; The first block is checked to be on the disk. A block's link ends the chain with a track of 0; marking does not
;; notice a block that was already used, so the chain is followed whatever it finds. Ends by jumping to
;; <Files::FreeChannel>, which frees the channel again.
;; In: Track = the first block's track, Sector = its sector
;; Out: Track = 0, Sector = the last link's second byte
;; Errors: 66, ILLEGAL TRACK OR SECTOR, when the first block is not on the disk
;; Also: VMKBAM (D1541)
MarkChain = $EDE5

.endscope

.scope Directory continued
.scope MarkChain

;; Reads the link of the block the channel is at: its first two bytes, the next block's track and sector.
;; Also: MRK2 (D1541)
Next = $EDEE

;; Marks the block the link names, and follows the link to it.
;; Also: MRK1 (D1541)
Mark = $EE04

.endscope
.endscope

.scope Commands continued

;; The N command: formats a disk and gives it a name, or clears the directory of a disk with the same format.
;;
;; A command with no ':' fails in the parser with 34, SYNTAX ERROR (no name); a ':' alone means drive 0. (The 33 the
;; code checks for, a name whose drive was not given, cannot happen: after the ':' the drive is always found.) With an
;; ID after the name, the disk is formatted: every channel is freed, <Format> runs, and the BAM's buffer is cleared.
;; Without one, only the directory is cleared, on a disk that has this DOS's format (73 otherwise). Either way a new BAM
;; follows, with the name and ID, the DOS version and the format letter. Its own sector and the directory's first are
;; marked used, the BAM is written, and an empty directory block is written to 18/1. Then the BAM is read back, and the
;; command ends by jumping to <Finish>, which returns to the caller.
;; In: CommandBuffer = the command, with the drive, the name and the ID
;; Errors: 73 when no ID is given and the disk's format is not <FormatType>,
;;   and the errors of <Format>, which a failed format reports
;; Also: NEW (D1541)
New = $EE0D

.endscope

.scope Commands continued
.scope New

;; Takes the drive's number from the command, turns on its LED, and looks for the ID after the name's comma: with
;; one, the ID goes to <DiskId> for the drive.
;; Also: N101 (D1541)
Drive = $EE19

;; No ID: only the directory is cleared, by initializing the drive, and the disk's format must be the DOS's, else
;; error 73, which <Jobs::VersionError> reports.
;; Also: N108 (D1541)
Clear = $EE46

;; Writes a new BAM and an empty first directory block. The BAM has every block free, the name in the disk label
;; (<DISK_LABEL_LENGTH> bytes), then the ID, the DOS version, '2', and the format letter after it in the label, and
;; the format letter again in the BAM sector's third byte. The BAM sector and the directory's first block are marked
;; used, the BAM is written, and the BAM's buffer is cleared and written to 18/1 as the empty directory block,
;; linked to nothing. The BAM is then read back into its buffer.
;; Also: N110 (D1541)
Build = $EE56

.endscope
.endscope

.scope Bam continued

;; Builds a new BAM in the BAM's buffer, with every block of every track free, the link to the directory's first block
;; and no images of its entries.
;;
;; Each track's entry is its count of free sectors, from <SectorsOnTrack>, and three bytes of bits with one bit set for
;; each of those sectors. Ends by jumping to <CountFreeBlocks>, which counts them for the drive.
;; In: BamPointer = the BAM's buffer, as <SetPointer> gives it
;; Errors: those of <CountFreeBlocks>
;; Also: NEWMAP (D1541), NEWMPV (D1541)
BuildEmpty = $EEB7

.endscope

.scope Bam continued
.scope BuildEmpty

;; Starts a track's entry, with Y at it: its three bytes of bits cleared, and its count of free sectors stored, from
;; the track, which is Y divided by four.
;; Also: NM10 (D1541)
NextTrack = $EEC7

;; Sets one bit for each of the track's sectors, in the three bytes of <Temporary>, low bit first.
;; Also: NM20 (D1541)
SetBits = $EED9

;; Stores the three bytes of bits after the count, with X from 0 to 2, and goes on to the next track, until the
;; entries end.
;; Also: NM30 (D1541)
StoreBits = $EEE3

.endscope
.endscope

.scope Bam continued

;; Writes the BAM of the drive that the active buffer's last job used, as <WriteIfDirty> does.
;; Also: MAPOUT (D1541)
WriteForChannel = $EEF4

;; Writes the drive's BAM when it has changed: the track images go back into the BAM's buffer, each track's count is
;; checked against its bits, and the buffer is written. Does nothing when it has not.
;;
;; Ends by jumping to <Jobs::Write>.
;; In: DriveNumber = the drive
;; Errors: 71, DIR ERROR, when a track's count differs from its bits; 70, NO CHANNEL, when the BAM has no buffer
;; Also: SCRBAM (D1541)
WriteIfDirty = $EEFF

.endscope

.scope Bam continued
.scope WriteIfDirty

;; Clears the drive's flag, finds the BAM's buffer, and puts both of the drive's images back into it.
;; Also: SB10 (D1541)
Dirty = $EF07

;; Checks the count of each track, from 1: its entry is four bytes at the track times four in the buffer.
;; Also: SB20 (D1541)
CheckTrack = $EF24

.endscope
.endscope

.scope Bam continued

;; Points <BamPointer> to the start of the drive's BAM buffer, reading the BAM into one if it has none.
;; Out: BamPointer = the buffer, JobNumber = its number
;; Errors: 70, NO CHANNEL, when the BAM has no buffer and none is free
;; Also: SETBPT (D1541)
SetPointer = $EF3A

;; Copies the drive's count of free blocks into <BlockTotal>, for the directory listing and the messages.
;; Out: BlockTotal = the count, low byte then high
;; Keeps: Y
;; Also: NUMFRE (D1541)
CopyFreeBlocks = $EF4D

;; Does what <FlushPending> does, then frees the block as <MarkFree> does. Nothing calls it: it is the entry of
;; <MarkFree> that the listing has with a flush first, as <FlushAndMarkUsed> has for <MarkUsed>, and the ROM carries its
;; three bytes.
;; In: Track = the block's track, Sector = its sector
;; Errors: those of <FlushPending> and <MarkFree>
;; Also: WFREE (D1541)
FlushAndMarkFree = $EF5C

;; Marks a block free in the BAM: its bit is set, its track's count goes up and, off the directory track, so does the
;; drive's count of free blocks. A block that is free already is left alone.
;;
;; A block on the directory track is a slip, documented and not changed: it branches to <MarkUsed::CountDown> instead,
;; which takes one from the free blocks, where it should leave the count. That count down does not borrow (when the low
;; byte is 0 the high byte stays, so the count is off by 256), and it falls into <MarkUsed::CheckFull>, so with fewer
;; than three blocks left, freeing a block on the directory track can set error 72, DISK FULL.
;; In: Track = the block's track, Sector = its sector
;; Out: carry = set when the block was free already and nothing was done; after a block is freed it is what the
;;   compare left (on the directory's track, <MarkUsed::CheckFull>'s), so it should not be used
;; Errors: <SelectTrack>'s errors; its recovery path sets no message
;; Also: FRETS (D1541)
MarkFree = $EF5F

.endscope

.scope Bam continued
.scope MarkFree

;; Returns.
;; Also: FRE10 (D1541), FRERTS (D1541)
Done = $EF87

.endscope
.endscope

.scope Bam continued

;; Sets the drive's flag that its BAM has changed.
;; Out: X = <DriveNumber>
;; Keeps: Y
;; Also: DTYBAM (D1541)
MarkDirty = $EF88

;; Does what <FlushPending> does, then marks the block used as <MarkUsed> does.
;; In: Track = the block's track, Sector = its sector
;; Errors: those of <FlushPending> and <MarkUsed>
;; Also: WUSED (D1541)
FlushAndMarkUsed = $EF90

;; Marks a block used in the BAM: its bit is cleared, its track's count goes down and, off the directory track, so does
;; the drive's count of free blocks. A block that is used already is left alone. With fewer than <DISK_FULL_LIMIT>
;; blocks left, whichever block it was, it sets error 72, DISK FULL, which the error channel reports while the command
;; goes on.
;; In: Track = the block's track, Sector = its sector
;; Out: zero = set when the block was used already and nothing was done; after a block is marked it is what the count's
;;   last compare left, so it says nothing
;; Errors: <SelectTrack>'s errors; its recovery path sets no message; error 72 is set as a message, not ended with
;; Entry:
;;   CountDown = takes one from the drive's count of free blocks (<MarkFree> enters here for the directory track)
;;   CheckFull = checks the count, as it does after counting down
;; Also: USEDTS (D1541)
MarkUsed = $EF93

.endscope

.scope Bam continued
.scope MarkUsed

;; Takes one from the drive's count of free blocks, the low byte only: <MarkFree> enters here for the directory
;; track, and does not borrow.
;; Also: USE10 (D1541)
CountDown = $EFBA

;; Checks that three or more blocks are free, or sets error 72, DISK FULL.
;; Also: USE20 (D1541)
CheckFull = $EFBD

;; Returns.
;; Also: USERTS (D1541)
Done = $EFCE

.endscope
.endscope

.scope Bam continued

;; Finds where a sector's bit is in the BAM: the track's image is made current, and its byte and bit found.
;;
;; The image's first byte is the track's count, and the bits follow, so the sector's byte is its sector divided by 8,
;; plus 1.
;; In: Track = the track, Sector = the sector
;; Out: BamPointer = the track's image, Y = the offset in it of the byte with the sector's bit, X = the bit's number,
;;   Temporary = the offset of the track's count, 0, A = the byte's value at that bit: zero set when the sector is used
;; Errors: <SelectTrack>'s errors; its recovery path sets no message
;; Entry:
;;   InImage = takes the image as it is, with <BamPointer> and <Temporary> set (<FindFreeSector> enters here for each
;;     sector of a track)
;; Also: FREUSE (D1541)
FindBit = $EFCF

.endscope

.scope Bam continued
.scope FindBit

;; Finds the bit of the sector in <Sector>, in the image that <BamPointer> is at, whose count is at <Temporary>.
;; Also: FREUS3 (D1541)
InImage = $EFD5

.endscope
.endscope


;; The eight single-bit masks, 1 to 128, by the bit's number. The BAM's routines test and flip a sector's bit with them,
;; and so does the buffer allocation (<Files::FindFreeBuffer>), so the table is not in either family.
;; Also: BMASK (D1541)
BitMasks = $EFE9

.scope Bam continued

;; Writes the BAM now, if a write is pending and writes are not held back, clearing <BamWriteDeferred> for it.
;;
;; <BamWriteDeferred>'s bit 7, <WRITE_PENDING>, says a write is waiting, and bit 6, <WRITE_HOLD>, holds it back; a byte
;; of 0, or with only the lower bits, is not a write. Ends by jumping to <Jobs::Write>.
;; Out: BamWriteDeferred = 0 when it wrote
;; Also: FIXBAM (D1541)
FlushPending = $EFF1

.endscope

.scope Bam continued
.scope FlushPending

;; Returns.
;; Also: FBAM10 (D1541)
Done = $F004

.endscope
.endscope

.scope Bam continued

;; Clears the BAM's buffer, all 256 bytes, for the N command.
;; Out: BamPointer = the buffer, A = 0, Y = 0
;; Errors: 70, NO CHANNEL, when the BAM has no buffer and none is free
;; Also: CLRBAM (D1541)
ZeroBuffer = $F005

.endscope

.scope Bam continued
.scope ZeroBuffer

;; Clears each byte.
;; Also: CLB1 (D1541)
Loop = $F00B

.endscope
.endscope

.scope Bam continued

;; Makes the image of the track's entry current and points <BamPointer> to it. The drive keeps two images of its BAM's
;; track entries, outside the BAM buffer, four bytes each, and <LastImage> notes the one used last; when neither has the
;; track, <SwapIn> brings it in.
;; In: Track = the track, DriveNumber = the drive
;; Out: BamPointer = the track's image, Y = 0, LastImage = the image's number
;; Errors: 70, NO CHANNEL, when the BAM has no buffer and none is free. A drive with no disk (<NoDrive> set) goes to
;;   <Errors::Recover> with 74 in A, which ends the command without setting that error's message
;; Keeps: Temporary, Temporary1
;; Also: SETBAM (D1541)
SelectTrack = $F011

.endscope

.scope Bam continued
.scope SelectTrack

;; Finds the BAM's channel index and the drive's two images, <Temporary> and <Temporary1> kept for them, and looks
;; for the track among them.
;; Also: SBM10 (D1541)
HaveDrive = $F022

;; Notes the image used as the drive's last and points <BamPointer> to it, the images being four bytes each, and
;; puts <Temporary> and <Temporary1> back.
;; Also: SBM30 (D1541)
InImage = $F03E

.endscope
.endscope

.scope Bam continued

;; Brings the track's four bytes of the BAM into an image, in place of the one used less recently, which goes back to
;; the BAM's buffer. The track's bytes in the buffer are cleared as they are taken. Then the buffer is written, unless
;; <BamWriteDeferred> is not 0, when the write is only marked pending.
;; In: Track = the track, Temporary = the BAM's channel index (<ChannelIndex>)
;; Out: Temporary1 = the image's number, ImageTracks = the track for it
;; Errors: 70, NO CHANNEL, when the BAM has no buffer and none is free
;; Also: SWAP (D1541)
SwapIn = $F05B

.endscope

.scope Bam continued
.scope SwapIn

;; Moves each of the four bytes into the image, clearing it in the buffer.
;; Also: SWAP3 (D1541)
Copy = $F07F

;; The write is left for later: <WRITE_PENDING> is set.
;; Also: SWAP4 (D1541)
Pending = $F09F

.endscope
.endscope

.scope Bam continued

;; Puts an image back into the BAM's buffer, at its track's place, and empties the image and its track. An image with no
;; track, which is empty, is left alone.
;; In: A = the image's number, 0 to 3, JobNumber = the BAM's buffer
;; Also: PUTBAM (D1541)
PutImage = $F0A5

.endscope

.scope Bam continued
.scope PutImage

;; Moves each of the four bytes into the buffer, clearing it in the image.
;; Also: SWAP1 (D1541)
Copy = $F0BE

;; Returns.
;; Also: SWAP2 (D1541)
Done = $F0D0

.endscope
.endscope

.scope Bam continued

;; Forgets the drive's two images: their tracks are cleared, so nothing is put back for them.
;; In: DriveNumber = the drive
;; Also: CLNBAM (D1541)
ForgetImages = $F0D1

;; Reads the BAM into a buffer, when it has none.
;;
;; The buffer is one that may be taken for another use, being marked inactive. The sector read is the directory track's
;; first.
;; In: X = the BAM's channel index (<ChannelIndex>)
;; Out: JobNumber = the BAM's buffer
;; Errors: 70, NO CHANNEL, when no buffer is free
;; Also: REDBAM (D1541)
ReadIfNeeded = $F0DF

.endscope

.scope Bam continued
.scope ReadIfNeeded

;; The buffer is the BAM's, marked inactive, and the BAM is read into it.
;; Also: RBM10 (D1541)
Got = $F0F2

;; The BAM has its buffer already: its number is the entry's low bits.
;; Also: RBM20 (D1541)
InMemory = $F10A

.endscope
.endscope

.scope Bam continued

;; Gives the BAM's place in <ChannelBuffer> and <ChannelSecondBuffer> for the drive.
;;
;; The BAM's buffer is the seventh entry of one table or the other: <BAM_CHANNEL> for drive 1, and for drive 0 the
;; second table's, <CHANNEL_COUNT> + 1 on, since that table follows the first by seven bytes.
;; In: DriveNumber = the drive
;; Out: A = the index, X = <DriveNumber>
;; Also: BAM2A (D1541)
ChannelIndex = $F10F

.endscope

.scope Bam continued
.scope ChannelIndex

;; Returns.
;; Also: B2X10 (D1541)
Done = $F118

.endscope
.endscope

.scope Bam continued

;; Gives the BAM's channel index in X, as <ChannelIndex> gives it in A.
;; Out: A = X = the index
;; Also: BAM2X (D1541)
ChannelIndexInX = $F119

;; Allocates the free block after the active buffer's block, for a file that grows: the next sector in the same track,
;; the interleave on from the block's, or else the next track outward from the block's that has one.
;;
;; The search is on the block's track first, then tracks outward from it, on the side of the directory it is, to track 1
;; or the last track, then the other side from the directory's neighbour outward. The block is marked used. The BAM's
;; writes are deferred, <BamWriteDeferred>'s bit 0, so the caller writes it. Relative files use it.
;; Out: Track = the block's track, Sector = its sector
;; Errors: 72, DISK FULL, when no track has a free block; 71, DIR ERROR, when the BAM counts a free block that the bits
;;   do not show; and <SelectTrack>'s errors
;; Entry:
;;   Search = looks from <Track> and <Sector> as they stand, with <Temporary> the passes to make, <SEARCH_PASSES> for a
;;     file (<Directory::NewBlock> enters here for a directory block)
;; Also: NXTTS (D1541)
AllocateNext = $F11E

.endscope

.scope Bam continued
.scope AllocateNext

;; Looks at the track for a free block, going to others: the track is the directory's, none free is DISK FULL, a
;; track below it goes down to track 1, then up from the directory's neighbour, a track above goes up to the last,
;; then down from the neighbour; each change of side costs a pass.
;; Also: NXTDS (D1541), NXT1 (D1541)
Search = $F12D

;; Ends the command with error 72, DISK FULL.
;; Also: NXTERR (D1541)
DiskFull = $F15A

;; A track below the directory's: the next one down, and past track 1 the directory's neighbour above, from sector
;; 0, and a pass used; with none left, DISK FULL.
;; Also: NXT2 (D1541)
Downward = $F15F

;; The track has a free block. The next sector is the interleave on from the block's, past the track's last sector
;; wrapping to the start of the track. The track's count of sectors goes in <LastSector>, and in <JobCommand>, which
;; the listing also sets here and nothing reads.
;; Also: FNDNXT (D1541)
NextSector = $F173

;; Looks for a free sector from there on.
;; Also: FNDN0 (D1541)
FindSector = $F195

;; Marks the sector used, which ends the routine.
;; Also: FNDN1 (D1541)
Use = $F19A

;; No free sector from there to the track's end: looks again from sector 0, and none there either, when the count
;; said there was one, is a directory error, 71.
;; Also: FNDN2 (D1541)
FromStart = $F19D

.endscope
.endscope

.scope Bam continued

;; Allocates the first block of a new file: the free block of the track nearest the directory's, from sector 0. The
;; tracks are tried in turn below the directory first and then above it, 17, 19, 16, 20 and on, those that do not exist
;; skipped. The block is marked used.
;;
;; The BAM's writes are deferred, <BamWriteDeferred>'s bit 0, so the caller writes it.
;; Out: Track = the block's track, Sector = its sector
;; Errors: 67, ILLEGAL TRACK OR SECTOR, when the tracks above the directory's run out; 71, DIR ERROR, when the
;;   BAM counts a free block that the bits do not show; and <SelectTrack>'s errors
;; Keeps: Work0
;; Entry:
;;   DirectoryError = ends the command with error 71 (<AllocateNext::FromStart> jumps here)
;; Also: INTTS (D1541)
AllocateFirst = $F1A9

.endscope

.scope Bam continued
.scope AllocateFirst

;; The track below the directory's by the distance, if there is one, and when its count is not 0 the search is done.
;; Also: ITS1 (D1541)
Below = $F1B8

;; The track above the directory's by the distance, which then grows by one; past the last track, error 67.
;; Also: ITS2 (D1541)
Above = $F1CB

;; With free blocks there, the search is done; without, the next distance, below first.
;; Also: ITS3 (D1541)
CheckAbove = $F1DF

;; Gives <Work0> back, and takes the track's first free sector, which is marked used.
;; Also: FNDSEC (D1541)
FindSector = $F1E6

;; Ends the command with error 71, `DIR ERROR`: the BAM counted a free block that the track's bits do not show.
;; Reached when a search for a free sector of a track that has one finds none.
;; Also: FND2 (D1541), DERR (D1541)
DirectoryError = $F1F5

.endscope
.endscope

.scope Bam continued

;; Finds the first free sector of the track from a sector on, after checking that the track's count agrees with its
;; bits.
;; In: Track = the track, Sector = the first sector to look at
;; Out: Sector = the free sector, zero = clear; or, with none, A = 0 and zero = set
;; Errors: 71, DIR ERROR, when the track's count differs from its bits; and <SelectTrack>'s errors
;; Also: GETSEC (D1541)
FindFreeSector = $F1FA

.endscope

.scope Bam continued
.scope FindFreeSector

;; Looks at each sector below the track's last, from <Sector>, until a bit says free.
;; Also: GS10 (D1541)
Loop = $F20D

;; No sector is free: A is 0, which sets zero.
;; Also: GS20 (D1541)
None = $F21D

;; Returns.
;; Also: GS30 (D1541)
Done = $F21F

.endscope
.endscope

.scope Bam continued

;; Checks that the number of bits set in the track's entry is its count.
;; In: BamPointer = the track's entry, or its image
;; Out: Y = 0
;; Errors: 71, DIR ERROR, when the count differs
;; Keeps: Temporary
;; Also: AVCK (D1541)
CheckTrackCount = $F220

.endscope

.scope Bam continued
.scope CheckTrackCount

;; Counts the bits of each byte, from the last.
;; Also: AC10 (D1541)
Byte = $F22B

;; Counts a bit of the byte, from bit 7.
;; Also: AC20 (D1541)
Bit = $F22D

;; On to the next bit, and then the next byte, down to the count.
;; Also: AC30 (D1541)
NextBit = $F236

;; Ends the command with error 71, `DIR ERROR`.
;; Also: AC40 (D1541)
Mismatch = $F246

.endscope
.endscope


;; Gives the number of sectors on a track, from its zone: the zones are those of <ZoneLimits>, and <SectorsPerTrack> has
;; each one's count, 21 on tracks 1 to 17, 19 on 18 to 24, 18 on 25 to 30 and 17 on 31 to 35. Jobs check a track and
;; sector with it, and the BAM's routines size a track, so it is not in either family. It is not
;; <Controller::SectorCount>, the zero page count of the job's track that the controller keeps.
;; In: A = the track, 1 to 35
;; Out: A = the sectors on the track, X = the zone's number
;; Keeps: Y
;; Also: MAXSEC (D1541)
SectorsOnTrack = $F24B

.scope SectorsOnTrack

;; Goes through the zones from the one of tracks 1 to 17 outward, comparing with <ZoneLimits> from its last byte
;; (18, 25, 31, 36), each the first track past its zone, until the track is below one.
;; Also: MAX1 (D1541)
Zone = $F24E

.endscope

.scope Commands continued

;; Does nothing and returns. The block, memory-write, memory-execute and utility-loader commands (every M command but
;; M-R) call it before they run code in the drive. Its name in the listing, KILLP, is "kill protection", and the listing
;; keeps as comments the code that told the controller, by a flag it cleared when it had taken it, to do that; the stub
;; has only the RTS.
;; Also: KILLP (D1541)
DisableProtection = $F258

.endscope

.scope Controller continued

;; Sets the controller up at start-up, and runs its first pass.
;;
;; VIA 2's port B gets its directions (the stepper, motor, LED and density out; the write-protect sense and sync in),
;; with the motor and the LED off. CA1 takes its falling edge, CA2 goes high, which lets byte-ready set the 6502's V
;; flag (the listing's comment says it disables it), and CB2 high, reading. Timer 1 runs free at `IRQ_PERIOD` x 256
;; cycles, and its interrupt is the only one VIA 2 gives. Then no drive is active, no format is under way, the block IDs
;; are set (<HeaderId> $08, <DataId> $07), and the stepper is at rest (<EndPass::StepIdle>), with
;; <MinimumAccelerationSteps> 200 and <AccelerationSteps> and <AccelerationFactor> 4.
;;
;; It has no `RTS`: it falls into <ScanJobs>, so start-up runs one pass of the controller, which returns.
;; Also: CNTINT (D1541)
Initialize = $F259

;; One pass of the controller, which the timer's interrupt calls: finds a job, and turns the motor on, steps toward the
;; job's track or serves a job on the head's track.
;;
;; It saves the stack pointer for <FinishJob>, which comes back to <ScanJobs::Rescan> after each job so that one pass
;; can serve several, clears the timer's interrupt and lets byte-ready set V. The first pending job (bit 7 of its queue
;; byte set), from job 5 down, decides what happens: a jump job runs its buffer at once; a job for drive 1, which the
;; 1541 does not have, fails; with the motor off, it is turned on; while it spins up or the head steps, nothing.
;; Otherwise the first job for the drive on the head's track, or any while the track is unknown, is served by its type
;; (a bump, an execute job, or <Seek> and the handlers it chains to), and with none there the head is sent toward the
;; track of the lowest-numbered job. Every path ends in <EndPass>, which returns from the pass, or in a buffer's code.
;; In: JobQueue = the jobs, JobHeaders = their tracks and sectors
;; Out: JobQueue = the result codes of the jobs served
;; Errors: a job for drive 1 ends with $0F (message 74, DRIVE NOT READY); the handlers' errors
;; Entry:
;;   Rescan = scans the queue again, as <FinishJob> does after each job
;; Also: LCC (D1541)
ScanJobs = $F2B0

.endscope

.scope Controller continued
.scope ScanJobs

;; Scans the queue again from job 5 down; <FinishJob> comes back here after each job, with the stack reset.
;; Also: TOP (D1541)
Rescan = $F2BE

;; Looks at job Y. A jump job runs its buffer at once, whatever the motor and the head are doing.
;; Also: CONT10 (D1541)
FindJob = $F2C0

;; A job for drive 1 ends with $0F, no drive (message 74).
;; Also: CONT30 (D1541)
CheckDrive = $F2CD

;; With the motor not on for the job's drive (<ActiveDrive>), turns it on and ends the pass, leaving it to spin up.
;; Also: CONT35 (D1541)
CheckCurrentDrive = $F2D8

;; Ends the pass while the motor is spinning up or the head is stepping (<DriveStatus>' bits 7 and 6).
;; Also: CONT40 (D1541)
CheckReady = $F2E9

;; Ends the pass.
;; Also: CONT50 (D1541)
ToEndPass = $F2F0

;; The next job down; with none pending, ends the pass.
;; Also: CONT20 (D1541)
NextJob = $F2F3

;; The motor is up to speed and the head still: <DriveStatus> = on alone, which also ends a timeout under way. Looks
;; at every job, from 5 down, for one on the head's track.
;; Also: QUE (D1541)
ScanTrack = $F2F9

;; Loads job <JobIndex>; a pending one is checked.
;; Also: QUE10 (D1541)
ScanTrackNext = $F301

;; The next job down. With none on the head's track, sends the head toward the track of <SeekJob>, the last job
;; found off it, which is the lowest-numbered: <Steps> = twice the distance, in half-tracks, positive inward;
;; <DriveStatus> = stepping; and <HeadTrack> = that track already. The pass ends in <EndPass> (unless a jump job is
;; found first), where <EndPass::CheckStepping> runs <EndPass::StepIdle> and takes the first step; the rest follow
;; in the passes after.
;; Also: QUE05 (D1541)
ScanTrackLoop = $F306

;; A job for this drive is on track when the head's track is unknown (0) or is the job's. Otherwise its distance
;; (<SeekDistance>, the job's track less the head's) and its number (<SeekJob>) are kept.
;; Also: QUE20 (D1541)
CheckTrack = $F320

;; Serves the job: keeps its track (<JobTrack>), finds the track's zone, which gives <SectorCount> from
;; <SectorsPerTrack> and the density bits, and goes by the job's type.
;; Also: GOTU (D1541)
OnTrack = $F33C

;; Counts X down past each zone limit in <ZoneLimits> the track reaches: X = 3 for tracks 1-17, 2 for 18-24, 1 for
;; 25-30 and 0 for 31-35.
;; Also: GOTU10 (D1541)
FindZone = $F342

;; An execute job, on its track: runs its buffer's code.
;; Also: EX (D1541)
Execute = $F36E

;; Jumps to the start of buffer A (<Buffers> + A x 256). The code there ends the job itself, through <FinishJob>, or
;; ends the pass through <EndPass>.
;; Also: EX2 (D1541)
JumpToBuffer = $F370

;; A bump: sets the phase to 0 and the head stepping 92 half-tracks outward (<Steps> = -92), which brings it against
;; the stop at track 1 from anywhere, with <HeadTrack> = 1, and finishes the job with 1 at once; the pass ends in
;; <EndPass> (unless a jump job is found first), where <EndPass::CheckStepping> runs <EndPass::StepIdle> and takes
;; the first step, and the rest follow in the passes after.
;; Also: BMP (D1541)
Bump = $F37C

.endscope
.endscope

.scope Controller continued

;; Loads job <JobIndex>: when it is pending, its type, its header and its buffer.
;;
;; Job n's header is at <JobHeaders> + 2n (the listing's "4/12" patch made headers 2 bytes, track and sector, so there
;; is one `ASL` where there were two) and its buffer at <Buffers> + $100 x n.
;; In: JobIndex = the job, 0 to 5
;; Out: A = its queue byte, negative = pending, Y = 0, DataPointer = 0 in its low byte; when pending, JobCode = its type
;;   ($00 read to $60 execute, the top bit and the drive removed), HeaderPointer = its header, DataPointer+1 = its
;;   buffer's page
;; Keeps: X
;; Entry:
;;   JobInY = the same for job Y, leaving <JobIndex> alone
;; Also: SETJB (D1541)
LoadJob = $F393

.endscope

.scope Controller continued
.scope LoadJob

;; The same for job Y.
;; Also: SETJB1 (D1541)
JobInY = $F395

;; Clears <DataPointer>'s low byte and Y, and returns the queue byte.
;; Also: SETJ10 (D1541)
Finish = $F3AB

.endscope
.endscope

.scope Controller continued

;; Serves a job on the head's track that reads the disk: reads headers until one checks, notes the track the head is on,
;; finishes a seek job, and checks the disk's ID for the others, which go on to <ChooseSector>.
;;
;; A write comes back here after it is written, turned into a verify, so the sector is checked when it comes round
;; again. It never returns: every path ends in <FinishJob> or goes on to <ChooseSector>.
;; In: JobCode = the job's type, ActiveDrive = its drive, DiskId = the disk's ID
;; Errors: the job ends with 2 (message 20, READ ERROR) when 90 syncs bring no header, 3 (21) when no sync comes within
;;   20 ms, 9 (27) for a header whose checksum is wrong, and 11 (29, DISK ID MISMATCH) for another disk's ID
;; Entry:
;;   JobDone = finishes the job with 1, success, as <Verify> and <SectorSeek> do
;; Also: SEAK (D1541)
Seek = $F3B1

.endscope

.scope Controller continued
.scope Seek

;; Waits for a sync and checks the byte after it for $52, the first GCR byte of a header (its block ID, $08).
;; Also: SEEK10 (D1541)
FindHeader = $F3BB

;; Reads the header's next 7 GCR bytes into <HeaderGcr> and decodes them; the last two, the padding's, are not
;; needed.
;; Also: SEEK15 (D1541)
ReadHeader = $F3C8

;; The header's ID, track, sector and checksum must give 0 when exclusive-ORed, or the job ends with 9.
;; Also: SEEK30 (D1541)
Checksum = $F3DC

;; Not a header: tries the next sync, and after 90 ends the job with 2, header not found (<FinishJob> does not
;; return).
;; Also: SEEK20 (D1541)
NotHeader = $F407

;; A seek job: copies the header's ID into <DiskId> (the listing's "harris fix"), which is how initializing a disk
;; learns its ID, and finishes with 1.
;; Also: ESEEK (D1541)
SeekJob = $F410

;; Finishes the job with 1, success.
;; Also: DONE (D1541)
JobDone = $F418

;; Finishes with 11, the disk's ID mismatched.
;; Also: BADID (D1541)
IdMismatch = $F41B

;; Finishes with 9, a header checksum error.
;; Also: CSERR (D1541)
HeaderChecksumError = $F41E

.endscope
.endscope

.scope Controller continued

;; Of the jobs for the active drive on this track, picks the one whose sector comes soonest after <UpcomingSector>, two
;; past the header just read, and serves it through <Read> and the handlers it chains to.
;;
;; A read is taken while its sector is under `READ_DISTANCE` (6) sectors away, and any other type (a write, a verify, a
;; sector seek) only from `WRITE_DISTANCE_MIN` to `WRITE_DISTANCE_MAX` - 1 (9 to 11) away, which leaves time for the
;; buffer to be encoded before its sector comes round. With none in its window, the pass ends, and a later pass tries
;; again. It never returns.
;; In: LastHeader = the header just read, JobTrack = the track, SectorCount = its sectors
;; Also: WSECT (D1541)
ChooseSector = $F423

.endscope

.scope Controller continued
.scope ChooseSector

;; <UpcomingSector> = the header's sector + 2, wrapped; X = $FF, none chosen yet.
;; Also: L460 (D1541)
SetNext = $F432

;; A pending job for this drive and track: its sector's distance from <UpcomingSector>, wrapped. An execute job
;; compares its type, $60, instead, which no window takes, so it is never chosen here.
;; Also: L480 (D1541)
CheckJob = $F43A

;; Takes the job if it is nearer than the best so far (<BestDistance>) and inside its type's window.
;; Also: L465 (D1541)
CompareDistance = $F461

;; The best so far: <BestDistance>, X = its job, and its buffer in <DataPointer>, which <Dispatch> sets again.
;; Also: DOITT (D1541)
Best = $F473

;; A read: under `READ_DISTANCE` sectors away.
;; Also: TSTRDJ (D1541)
ReadWindow = $F47E

;; The next job down; at the end, with none chosen (X = $FF), ends the pass.
;; Also: L470 (D1541)
NextJob = $F483

;; Loads the chosen job and serves it, A = its type.
;; Also: L490 (D1541)
Dispatch = $F48D

.endscope
.endscope

.scope Controller continued

;; Decodes the header read into <HeaderGcr> into <LastHeader>: the disk's ID, the track, the sector and the checksum.
;;
;; The first 8 GCR bytes are enough: the two after them, which <Seek> does not read, hold only the padding. A code that
;; is not GCR is not caught; it decodes to a wrong byte, which the header's checksum may show.
;; In: HeaderGcr = the header's first 8 GCR bytes
;; Out: LastHeader = the ID (in <DiskId>'s order), the track, the sector and the checksum
;; Keeps: DataPointer
;; Also: CNVBIN (D1541)
DecodeHeader = $F497

;; Serves a job if it is a read, else passes it on to <Write>: reads the sector's data block into the buffer, decodes it
;; and checks it.
;;
;; The block's GCR goes to the buffer (256 bytes) and to the overflow buffer from byte 186 (70, one more than the block
;; has), and <DecodeBlock> makes the buffer's 256 bytes of it. It never returns.
;; In: A = <JobCode>, the job's type; DataPointer = its buffer
;; Errors: the job ends with 4 (message 22, READ ERROR) when the block's ID is not a data block's, 5 (23) when its
;;   checksum is wrong, and with <FindHeader>'s and <WaitForSync>'s errors, 2 (20) and 3 (21)
;; Also: REED (D1541)
Read = $F4CA

.endscope

.scope Controller continued
.scope Read

;; Finds the sector's header, then the sync of its data block.
;; Also: READ01 (D1541)
Start = $F4D1

;; The first 256 GCR bytes, into the buffer.
;; Also: READ11 (D1541)
ReadBuffer = $F4D4

;; The other 70, into the overflow buffer from byte 186 to the page's end.
;; Also: READ20 (D1541)
ReadOverflow = $F4E1

;; A data block: compares its checksum with the buffer's, and ends the job with 5 when they differ.
;; Also: READ28 (D1541)
CheckBlock = $F4FB

;; Finishes the job with 1, success.
;; Also: READ40 (D1541)
ReadOk = $F505

.endscope
.endscope

.scope Controller continued

;; Finds the job's header and then the sync of its data block, ready for the block's first byte.
;; In: HeaderPointer = the job's header, Drive = its drive
;; Out: Y = 0, overflow = clear
;; Errors: the job ends with 2 (message 20, READ ERROR) when no header is found, 3 (21) when no sync comes within 20 ms
;; Also: DSTRT (D1541)
FindData = $F50A

;; Finds the job's header: builds the header it should be, encodes it, and compares the 8 GCR bytes after each sync with
;; it.
;;
;; The 8 bytes hold the block ID, the checksum, the sector, the track, the ID and the first padding byte's high nibble,
;; which is 0 both in the $0F the format writes and in the 0 encoded here.
;; In: HeaderPointer = the job's header (its track and sector), Drive = its drive, DiskId = the drive's disk ID
;; Out: LastHeader = the header, HeaderGcr = the header in GCR, Y = 8, with the head past the 8 bytes
;; Errors: the job ends with 2 (message 20, READ ERROR) when 90 syncs bring no match, and 3 (21) when no sync comes
;;   within 20 ms
;; Entry:
;;   ToFinishJob = ends the job with the code in A, through <FinishJob>
;; Also: SRCH (D1541)
FindHeader = $F510

.endscope

.scope Controller continued
.scope FindHeader

;; Waits for the next sync.
;; Also: SRCH20 (D1541)
NextSync = $F538

;; Compares the next GCR byte with <HeaderGcr>'s; all 8 alike is the header.
;; Also: SRCH25 (D1541)
Compare = $F53D

;; Not this header: tries the next sync, and after 90 ends the job with 2.
;; Also: SRCH30 (D1541)
Mismatch = $F54E

;; Ends the job with the code in A; <WaitForSync> branches here on its timeout, with 3.
;; Also: ERR (D1541)
ToFinishJob = $F553

.endscope
.endscope

.scope Controller continued

;; Waits for a sync, for up to 20 ms by VIA 1's timer 1; the next byte-ready is then the first byte after it.
;; Out: Y = 0, overflow = clear
;; Errors: the job ends with 3 (message 21, READ ERROR) when no sync comes in time
;; Keeps: X
;; Also: SYNC (D1541)
WaitForSync = $F556

.endscope

.scope Controller continued
.scope WaitForSync

;; Polls the timer and the sync line (<DriveControl>'s bit 7, clear during a sync); at the sync, reads the port to
;; clear its latch.
;; Also: SYNC10 (D1541)
Wait = $F55D

.endscope
.endscope

.scope Controller continued

;; Serves a job if it is a write, else passes it on to <Verify>: writes the buffer to the sector's data block, then
;; makes the job a verify.
;;
;; It takes the buffer's checksum, fails if the disk is write-protected, encodes the buffer and finds the header. After
;; the header's last 2 GCR bytes and <HEADER_GAP> - 4 bytes of its gap (<FindHeader> returns after 8 of the header's
;; 10), it switches the head to writing and writes the data block's sync (`SYNC_LENGTH` $FF bytes) and its 325 GCR
;; bytes, the overflow buffer's 69 first. Then it switches back to reading, decodes the buffer back to binary, turns the
;; job's queue byte from a write into a verify and goes back to <Seek>, which compares the sector with the buffer when
;; it comes round again. It never returns.
;; In: A = <JobCode>, the job's type; DataPointer = its buffer
;; Errors: the job ends with 8 (message 26, WRITE PROTECT ON) on a protected disk, and with <FindHeader>'s and
;;   <WaitForSync>'s errors, 2 (20) and 3 (21)
;; Also: WRIGHT (D1541)
Write = $F56E

.endscope

.scope Controller continued
.scope Write

;; <Checksum> = the buffer's checksum; a write-protected disk ends the job with 8.
;; Also: WRT05 (D1541)
WriteJob = $F575

;; Encodes the buffer and finds the header.
;; Also: WRT10 (D1541)
NotProtected = $F586

;; Counts <HEADER_GAP> - 2 byte-readies (9 from 901229-03 on, 8 in -01, -02 and the 1540), which are the header's
;; last 2 GCR bytes and <HEADER_GAP> - 4 of the gap's bytes, then switches VIA 2's port A to output and the head to
;; writing, and starts the sync. The format writes the gap as <HEADER_GAP> - 2 bytes (<WriteTrack::WriteHeaderGap>),
;; so the data block's sync starts 2 bytes before the gap ends.
;; Also: WRT20 (D1541)
SkipGap = $F58E

;; The sync, `SYNC_LENGTH` $FF bytes.
;; Also: WRTSNC (D1541)
WriteSync = $F5AB

;; The 69 GCR bytes in the overflow buffer, from byte 187, first.
;; Also: WRT30 (D1541)
WriteOverflow = $F5B3

;; Then the 256 in the buffer. When the last has gone, back to reading; the buffer is decoded, and the job made a
;; verify.
;; Also: WRT40 (D1541)
WriteBuffer = $F5BF

.endscope
.endscope

.scope Controller continued

;; Computes the checksum of the buffer at <DataPointer>: the exclusive OR of its 256 bytes.
;; In: DataPointer = the buffer
;; Out: A = the checksum, Y = 0
;; Keeps: X
;; Also: CHKBLK (D1541)
BlockChecksum = $F5E9

.endscope

.scope Controller continued
.scope BlockChecksum

;; Takes in the next byte.
;; Also: CHKB10 (D1541)
Loop = $F5EC

.endscope
.endscope

.scope Controller continued

;; Decodes a buffer left as a write image, by <EncodeBlock>, back to its 256 bytes, in place.
;;
;; The image is the overflow buffer's 69 GCR bytes and then the buffer's 256. The first bytes decoded fill the overflow
;; buffer behind the GCR being read, and the rest the buffer's start; then the buffer's part moves up 69 bytes and the
;; overflow buffer's is copied in below it, so the bytes are in order. The checksum and the padding are dropped, and
;; nothing is checked.
;; In: DataPointer+1 = the buffer's page
;; Out: BlockId = the block ID, BufferIsGcr = 0, DataPointer = the buffer
;; Also: WTOBIN (D1541)
DecodeWriteImage = $F5F2

.endscope

.scope Controller continued
.scope DecodeWriteImage

;; Decodes groups into the overflow buffer until its index passes the page's end.
;; Also: WTOB14 (D1541)
NextOverflowGroup = $F624

;; The group that crosses into the buffer: its last two bytes go to the buffer's start.
;; Also: WTOB50 (D1541)
CrossToBuffer = $F643

;; Decodes groups into the buffer, until 187 bytes are there.
;; Also: WTOB53 (D1541)
NextBufferGroup = $F64F

;; Moves the buffer's bytes 0 to 186 up 69, from the top down, making room below them.
;; Also: WTOB55 (D1541)
MoveUp = $F678

;; Copies the 69 bytes in the overflow buffer to the buffer's start, and clears <BufferIsGcr> (X is 0).
;; Also: WTOB57 (D1541)
MoveOverflow = $F685

.endscope
.endscope

.scope Controller continued

;; Serves a job if it is a verify, else passes it on to <SectorSeek>: compares the sector's data block with the buffer
;; encoded.
;;
;; It compares the overflow buffer's 69 GCR bytes and the buffer's first 253, all but the last three, which hold the
;; padding and the end of the checksum's code. A write becomes a verify, so this is how a write is checked. The buffer
;; is left in GCR, for <FinishJob> to decode. It never returns.
;; In: A = <JobCode>, the job's type; DataPointer = its buffer
;; Errors: the job ends with 7 (message 25, WRITE ERROR) at a difference, and with <FindHeader>'s and <WaitForSync>'s
;;   errors, 2 (20) and 3 (21)
;; Also: VRFY (D1541)
Verify = $F691

.endscope

.scope Controller continued
.scope Verify

;; Takes the checksum, encodes the buffer, and finds the data block.
;; Also: VRF10 (D1541)
VerifyJob = $F698

;; Compares the overflow buffer's 69 bytes.
;; Also: VRF15 (D1541)
CompareOverflow = $F6A5

;; Then the buffer's, up to byte 252; all alike, the job finishes with 1.
;; Also: VRF30 (D1541)
CompareBuffer = $F6B3

;; Finishes with 7, a verify error.
;; Also: VRF20 (D1541)
Mismatch = $F6C5

.endscope
.endscope

.scope Controller continued

;; Serves the job types left, a sector seek: finds the job's header and finishes with 1. It never returns.
;; Errors: those of <FindHeader> and <WaitForSync>, 2 (message 20) and 3 (21)
;; Also: SECTSK (D1541)
SectorSeek = $F6CA

;; Encodes the 4 bytes in <BinaryBytes> as 5 GCR bytes in the buffer at <DataPointer>, from <GcrIndex>, each nibble as
;; its code from <GcrCodes>.
;;
;; When the index passes the page's end after the fourth byte, the fifth goes to <SavedPointer>'s page. The write
;; images' layout, 69 bytes at the top of the overflow buffer, makes that the only place a group crosses.
;; In: BinaryBytes = the 4 bytes, DataPointer = the buffer, GcrIndex = the index of the first GCR byte, SavedPointer+1 =
;;   the page to go on in
;; Out: GcrIndex = the index after the group
;; Also: PUT4BG (D1541)
EncodeGroup = $F6D0

.endscope

.scope Controller continued
.scope EncodeGroup

;; The fifth GCR byte, in <SavedPointer>'s page if the index passed the end: the seventh code's last 3 bits and the
;; eighth code.
;; Also: BING35 (D1541)
LastByte = $F76F

.endscope
.endscope

.scope Controller continued

;; The 16 five-bit GCR codes, by the nibble they stand for.
;;
;; In any run of them, no more than two 0 bits come together and no more than eight 1 bits, so the read logic always
;; sees a change of the magnetic flux soon enough and no byte reads as a sync (ten 1 bits or more).
;; Also: BGTAB (D1541)
GcrCodes = $F77F

;; Encodes the buffer at <DataPointer> as a data block's write image: the block ID (<DataId>), the 256 bytes, <Checksum>
;; and two padding 0s, 260 bytes as 325 GCR bytes, 69 in the overflow buffer from byte 187 and 256 in the buffer itself.
;;
;; It works in place, the GCR filling the buffer behind the bytes still to be read. <BufferIsGcr> is set, so that
;; <FinishJob> decodes the buffer again.
;; In: DataPointer+1 = the buffer's page, Checksum = the buffer's checksum
;; Out: BufferIsGcr = nonzero, DataPointer = the buffer
;; Also: BINGCR (D1541)
EncodeBlock = $F78F

.endscope

.scope Controller continued
.scope EncodeBlock

;; Encodes the four bytes taken and takes the next four, until the buffer's last.
;; Also: BING07 (D1541)
NextGroup = $F7BA

;; The last group, the buffer's last byte, the checksum and two 0s, encoded by <EncodeGroup>, which returns.
;; Also: BING20 (D1541)
Trailer = $F7D9

.endscope
.endscope

.scope Controller continued

;; Decodes 5 GCR bytes in the buffer at <DataPointer>, from <GcrIndex>, into the 4 bytes in <BinaryBytes>.
;;
;; It splits the 40 bits into eight 5-bit codes in <GcrGroup> and looks them up in <GcrHighNibbles> and <GcrLowNibbles>.
;; A code that is not GCR gives $FF, ORed into the byte, and is not reported: only a checksum shows it (the listing's
;; GCRERR is never set). When the index passes the page's end, after the first byte or the fourth (the read and write
;; images' layouts make those the only places), it goes on in <NextPage> from <NextIndex>.
;; In: DataPointer = the buffer, GcrIndex = the index of the first GCR byte, NextPage/NextIndex = where to go on
;; Out: BinaryBytes = the 4 bytes, GcrIndex = the index after the group
;; Also: GET4GB (D1541)
DecodeGroup = $F7E6

.endscope

.scope Controller continued
.scope DecodeGroup

;; The second GCR byte, in <NextPage> if the index passed the end: the second code's last 2 bits, the third code and
;; the fourth's first bit.
;; Also: XX05 (D1541)
SecondByte = $F802

;; The fifth, likewise: the seventh code's last 3 bits and the eighth code. Then each pair of codes makes a byte.
;; Also: XX06 (D1541)
FifthByte = $F85A

.endscope
.endscope

.scope Controller continued

;; For each 5-bit code, the nibble it stands for in a byte's high half; $FF for the 16 codes that are not GCR, which
;; decode to a wrong byte unnoticed.
;; Also: GCRHI (D1541)
GcrHighNibbles = $F8A0

;; For each 5-bit code, the nibble it stands for in a byte's low half; $FF for the codes that are not GCR.
;; Also: GCRLO (D1541)
GcrLowNibbles = $F8C0

;; Decodes a data block's read image into the buffer: the buffer's 256 GCR bytes and the overflow buffer's from byte
;; 186, back to the block ID, the 256 bytes and the checksum.
;;
;; It works in place, each byte behind the GCR being read, and stops at the checksum, so the padding and the last GCR
;; byte read are left alone. Nothing checks the codes; <Read> checks the block ID and the checksum.
;; In: DataPointer+1 = the buffer's page
;; Out: BlockId = the block ID, Checksum = the checksum read, DataPointer+1 = the buffer's page
;; Also: GCRBIN (D1541)
DecodeBlock = $F8E0

.endscope

.scope Controller continued
.scope DecodeBlock

;; Decodes the next group into the buffer, until its last byte.
;; Also: GCRB10 (D1541)
NextGroup = $F90C

;; Keeps the checksum, the last group's second byte, and points <DataPointer> back at the buffer.
;; Also: GCRB20 (D1541)
Finish = $F92B

.endscope
.endscope

.scope Controller continued

;; Encodes <LastHeader> as a header's GCR in <HeaderGcr>, for <FindHeader> to compare: the block ID (<HeaderId>), the
;; checksum, the sector, the track, the ID's two bytes (its second first) and two 0s, 8 bytes as 10.
;; In: LastHeader = the ID, the track, the sector and the checksum; DataPointer = 0 in its low byte
;; Keeps: DataPointer
;; Also: CONHDR (D1541)
EncodeHeader = $F934

;; Ends job <JobIndex> with the code in A, then scans the queue again; it never returns.
;;
;; The code replaces the job's queue byte: 1 for success, 2 to 11 and $0F for errors, which the DOS reports as messages
;; 20 to 29 and 74. A buffer left in GCR (<BufferIsGcr>) is decoded back first. The motor's timeout starts, and the
;; stack goes back to where <ScanJobs> found it, which drops whatever the job's handler had pushed, before
;; <ScanJobs::Rescan>.
;; In: A = the result code, JobIndex = the job, DataPointer = its buffer
;; Also: ERRR (D1541)
FinishJob = $F969

.endscope

.scope Controller continued
.scope FinishJob

;; Starts the motor's timeout, resets the stack and scans the queue again.
;; Also: ERRR10 (D1541)
Restart = $F975

.endscope
.endscope

.scope Controller continued

;; Turns the motor on: <DriveStatus> = on and spinning up, and <MotorTimer> = 60 interrupts, at least 0.89 s, before
;; jobs are served (the listing's comment says 1.5 s).
;; Keeps: X, Y
;; Also: TURNON (D1541)
MotorOn = $F97E

;; Starts the motor's timeout: sets <DriveStatus>' timing-out bit and <MotorTimer> = 255. <FinishJob> calls this inside
;; a pass whose <EndPass> already counts it down, so the motor stops 254 interrupts later, at least 3.77 s (254 x 14.848
;; ms), unless a job comes first.
;;
;; <MotorOffVector>, the ROM's word at $FFE8, points here. Its load of <ActiveDrive> into X is left from the dual drive;
;; nothing uses it.
;; Out: X = <ActiveDrive>
;; Keeps: Y
;; Also: TRNOFF (D1541)
MotorTimeout = $F98F

;; Ends each pass of the controller, and returns from it.
;;
;; It restarts the timer, so the next interrupt comes `IRQ_PERIOD` x 256 cycles (14.848 ms) from here and every time
;; counted in passes is a minimum. It notes a change of the write-protect sense in <DiskChanged> (a disk going in or
;; out), and takes a half-track step the DOS asks for in <StepRequest> (<Jobs::StepHead>). With the motor on, it counts
;; down the spin-up or the timeout, stopping the motor at the timeout's end, and runs the stepper's state in
;; <StepperState>. Last it turns byte-ready off and returns to <ScanJobs>' caller.
;; Entry:
;;   StepIdle = the stepper's state at rest, which <Initialize> sets
;; Also: END (D1541)
EndPass = $F99C

.endscope

.scope Controller continued
.scope EndPass

;; A step the DOS asked for: 1 (in) or $FF (out) in <StepRequest> is taken now and answered with 2, which
;; <Jobs::StepHead> waits for; a 2 still there at the next pass is cleared to 0, as the DOS clears it too.
;; Also: END002 (D1541)
CheckHeadOffset = $F9B1

;; <Steps> = the step, and <StepRequest> = 2, taken.
;; Also: END003 (D1541)
OffsetStep = $F9C1

;; Nothing more without an active drive, or while the motor is only on, with no spin-up, timeout or step.
;; Also: END40 (D1541)
CheckMotor = $F9CB

;; Ends the pass.
;; Also: END33X (D1541)
ToDone = $F9D6

;; Counts <MotorTimer> down; at 0 the spin-up, or the timeout, is over.
;; Also: END10 (D1541)
CountDown = $F9D9

;; At the end of a timeout: the motor off, no active drive, and <DriveStatus> = 0.
;; Also: END20 (D1541)
CheckTimeout = $F9E4

;; Runs the stepper only while <DriveStatus> says it is stepping.
;; Also: END30 (D1541)
CheckStepping = $F9FA

;; Jumps to the stepper's state, <StepperState>.
;; Also: END30X (D1541)
RunStepState = $FA02

;; The stepper's state at rest, which starts a move: one shorter than <MinimumAccelerationSteps> takes a step each
;; pass (<StepShort>), and a longer one would be accelerated. That never happens with the ROM's settings: <Steps> is
;; a signed byte, so a move is at most 128 half-tracks, and <MinimumAccelerationSteps> is 200, unless a program
;; lowers it.
;; Also: INACT (D1541)
StepIdle = $FA05

;; Compares the move's length with <MinimumAccelerationSteps>.
;; Also: INAC10 (D1541)
CheckDistance = $FA0E

;; <RunSteps> = the length less twice <AccelerationSteps>, and <StepCountdown> = <AccelerationSteps>; the next state
;; is <StepAccelerate>.
;; Also: INAC20 (D1541)
Accelerated = $FA1C

;; One half-track step toward <Steps>' sign, counting it: the phase up, inward, for a positive count (<StepIn>), and
;; down, outward, for a negative one (the listing's STPOUT, not referenced).
;; Also: DOSTEP (D1541)
Step = $FA2E

;; A step each pass until <Steps> is 0, then the settle: 5 passes, at least 74 ms (the listing's comment says 40
;; ms).
;; Also: SHORT (D1541)
StepShort = $FA3B

;; Counts the settle down, then clears <DriveStatus>' stepping bit and goes back to <StepIdle>.
;; Also: SETLE (D1541)
StepSettle = $FA4E

;; One step inward: counts <Steps> down and moves the phase up.
;; Also: STPIN (D1541)
StepIn = $FA63

;; Puts X's low two bits in <DriveControl>'s phase bits.
;; Also: STP (D1541)
SetPhase = $FA69

;; Accelerating: shortens the wait for the next interrupt by <AccelerationFactor> x 256 cycles and steps,
;; <AccelerationSteps> times; then <StepRun>. Never reached with the ROM's <MinimumAccelerationSteps>.
;; Also: SSACL (D1541)
StepAccelerate = $FA7B

;; Takes a step.
;; Also: SSA10 (D1541)
ToStep = $FA94

;; Steps once a pass, <RunSteps> times; then <StepDecelerate>.
;; Also: SSRUN (D1541)
StepRun = $FA97

;; Decelerating: lengthens the wait by <AccelerationFactor> x 256 cycles and steps, <AccelerationSteps> times; then
;; the settle.
;; Also: SSDEC (D1541)
StepDecelerate = $FAA5

;; Turns byte-ready off (CA2 low) and returns from the pass.
;; Also: END33 (D1541)
Done = $FABE

.endscope
.endscope

.scope Controller continued

;; The format, run as an execute job on buffer 3 (<Commands::Format> puts a `JMP` to it at $0600), on each pass where
;; the job's header track is the head's track, the head is still and the motor is not spinning up (while the head steps,
;; <ScanJobs> ends the pass at <ScanJobs::CheckReady>), a track at a time, until it finishes; <FormatTrack> says where
;; it has got to.
;;
;; The first time (<FormatTrack> negative) it bumps the head to track 1, allows 10 errors for the whole format
;; (<FormatRetries>), starts the track's measuring at 4000 bytes (<SegmentLength>) and ends the pass. After that it
;; sends the head to <FormatTrack> by putting it in the job's header, and once there it fails on a write-protected disk,
;; then erases and measures the track. It writes <SegmentLength> bytes of sync and as many of $55, times the two with
;; VIA 1's timer 1 at 100 microseconds, and adjusts <SegmentLength> until they match, half the track each; then it
;; counts the bytes of the $55 half, so that <TrackLength> is the track's length in bytes. Falls into <WriteTrack>.
;; In: JobIndex = 3, HeaderPointer = the job's header, Drive = the drive
;; Errors: through <FormatError>, 8 on a write-protected disk, `FORMAT_NO_SYNC` when a segment does not end and
;;   `FORMAT_TRACK_TOO_LONG` when the count passes 65535; the job ends with 3 (message 21) when no sync comes in time
;; Also: FORMT (D1541)
Format = $FAC7

.endscope

.scope Controller continued
.scope Format

;; Puts <FormatTrack> in the job's header, so that <ScanJobs> steps there, and ends the pass, unless the head is
;; there.
;; Also: L213 (D1541)
Started = $FAF5

;; On the track: a write-protected disk is format error 8.
;; Also: L214 (D1541)
OnTrack = $FB00

;; Fills the track with sync, then writes <SegmentLength> bytes of sync and as many of $55, and starts VIA 1's timer
;; 1 running free at 100 microseconds.
;; Also: TOPP (D1541)
MeasureTrack = $FB0C

;; Waits for a sync...
;; Also: FWAIT (D1541)
WaitSync = $FB39

;; ...and for its end, the start of the $55 segment.
;; Also: FWAIT2 (D1541)
WaitData = $FB3E

;; Counts the $55 segment's ticks in X and Y, until a sync; 65536 ticks is format error `FORMAT_NO_SYNC`.
;; Also: F000 (D1541)
NextDataTick = $FB43

;; Waits for the next tick, or the sync that ends the segment.
;; Also: F001 (D1541)
WaitDataTick = $FB46

;; <Temporary2> = the $55 segment's ticks; then it counts the sync's.
;; Also: F005 (D1541)
TimeSync = $FB5C

;; Counts the sync's ticks until it ends; 65536 is `FORMAT_NO_SYNC` too.
;; Also: F006 (D1541)
NextSyncTick = $FB64

;; Waits for the next tick, or the sync's end.
;; Also: F007 (D1541)
WaitSyncTick = $FB67

;; <Temporary1> = the sync's ticks less the $55 segment's, and X and Y = its size.
;; Also: F009 (D1541)
Compare = $FB7D

;; Under 4 ticks apart, 400 microseconds, is close enough.
;; Also: F013 (D1541)
CheckClose = $FB97

;; Otherwise <SegmentLength> gets twice the difference added (the listing's comment says half), and the track is
;; measured again.
;; Also: F014 (D1541)
Adjust = $FB9E

;; Counts the bytes of the $55 segment by their byte-readys, until the sync; 65536 is format error
;; `FORMAT_TRACK_TOO_LONG`.
;; Also: COUNT (D1541)
CountBytes = $FBB6

;; Counts a byte.
;; Also: CNT10 (D1541)
CountLoop = $FBBB

;; <TrackLength> = twice the count, the track's length in bytes, its high byte first; VIA 1's timer 1 goes back to
;; one shot.
;; Also: CNT20 (D1541)
Counted = $FBCE

.endscope
.endscope

.scope Controller continued

;; Writes the track <Format> measured: sizes the gap after each sector, builds every sector's header and one data block,
;; and writes them all, from wherever the disk is. Falls into <VerifyTrack>.
;;
;; Each sector is counted as 358 bytes (256 + $66, where the listing's comment works out 85) besides the gap after it, a
;; few more than its syncs, header, header gap and data block take. The gap is what <TrackLength> leaves over them,
;; shared out, and must be at least <MIN_SECTOR_GAP>. The headers are built in buffer 0, 8 bytes each, and the data
;; block in buffer 2 (<WriteTrack::FillData>); both are encoded, the headers' GCR gathered at buffer 0's start, 10 bytes
;; each. The track is written as $55 for more than a turn, then straight on, each sector: a sync, the header, the
;; header's gap, a sync, the data block and the gap.
;; In: TrackLength = the track's length in bytes, SectorCount = its sectors, FormatTrack = the track, DiskId = the ID
;; Errors: through <FormatError>, `FORMAT_TRACK_TOO_SHORT` when the sectors do not fit and `FORMAT_GAP_TOO_SMALL` when
;;   the gap is under <MIN_SECTOR_GAP>
;; Also: DS08 (D1541)
WriteTrack = $FBE0

.endscope

.scope Controller continued
.scope WriteTrack

;; Adds a sector's 358 bytes to the total in Y and A: 102 here...
;; Also: DS10 (D1541)
AddSector = $FBEA

;; ...and a page; then the next sector. The spare is then <TrackLength> less the total.
;; Also: DS14 (D1541)
NextSector = $FBF1

;; The spare's high byte; less than nothing is format error `FORMAT_TRACK_TOO_SHORT`.
;; Also: DS15 (D1541)
SpareHigh = $FC03

;; Divides the spare by <SectorCount>, the quotient in X.
;; Also: DS17 (D1541)
Divide = $FC15

;; Takes <SectorCount> off again.
;; Also: DS20 (D1541)
DivideLoop = $FC19

;; Counts it.
;; Also: DS22 (D1541)
CountQuotient = $FC21

;; <SectorGap> = the quotient, the gap after each data block; under <MIN_SECTOR_GAP> is format error
;; `FORMAT_GAP_TOO_SMALL`.
;; Also: DS30 (D1541)
HaveGap = $FC24

;; <GapRemainder> = the remainder, which nothing reads; then the headers, from sector 0.
;; Also: DS32 (D1541)
GapOk = $FC30

;; Sector <FormatSector>'s header in buffer 0, 8 bytes: <HeaderId>, the checksum, the sector, the track, the ID's
;; two bytes (the second first) and two $0F; the checksum is the exclusive OR of the four between.
;; Also: MAK10 (D1541)
MakeHeader = $FC3F

;; Fills buffer 2, the data block every sector gets, from byte X to the end with A: in the 1541 bytes 1 to 255 with
;; $01, though the listing's comment says zero, leaving byte 0 as it was; in the 1540 all 256 with 0.
;; Also: CRTDAT (D1541)
FillData = $FC88

;; Writes the next sector, starting with its header's sync, `SYNC_LENGTH` bytes (the listing's comment says 4).
;; Also: WRTSYN (D1541)
WriteSector = $FCB1

;; Waits out the sync's bytes.
;; Also: WRTS10 (D1541)
WriteHeaderSync = $FCB8

;; The header's 10 GCR bytes, from buffer 0 at <HeaderPointer>.
;; Also: WRTS20 (D1541)
WriteHeader = $FCC2

;; The header's gap, <HEADER_GAP> - 2 bytes of $55 (9 from 901229-03 on, 8 in -01, -02 and the 1540).
;; Also: WRTS30 (D1541)
WriteHeaderGap = $FCD1

;; The data block's sync.
;; Also: DBSYNC (D1541)
WriteDataSync = $FCE0

;; The data block's first 69 GCR bytes, from the overflow buffer.
;; Also: WRTS40 (D1541)
WriteOverflow = $FCEB

;; Its other 256, from buffer 2.
;; Also: WRTS50 (D1541)
WriteData = $FCF9

;; The gap after it, <SectorGap> bytes of $55. Then the next sector, and after the last, two more bytes out and back
;; to reading.
;; Also: WGP2 (D1541)
WriteDataGap = $FD09

.endscope
.endscope

.scope Controller continued

;; Reads the track just written and compares every sector with what was written; then sends the head on to the next
;; track for the next pass, or ends the format after track 35.
;;
;; It starts at whatever sync comes first and expects sector 0's header, so the 200 tries (<VerifyRetries>), one for
;; each sync that does not match, also cover the wait for sector 0; a mismatch starts again from sector 0. A header's 10
;; GCR bytes and the data block's first 321 are compared, all but the last 4 (bytes 321 to 324), which hold the last
;; data byte's final 2 bits, the whole checksum and the padding. It has no name in the listing: its first instruction,
;; at $FD27, comes before <VerifyTrack::Restart>.
;; In: SectorCount = the track's sectors, FormatTrack = the track, Buffer0 = the headers in GCR, 10 bytes each,
;;   Buffer2 = the data block's GCR after its first 69, which are in <OverflowBuffer>
;; Errors: through <FormatError>, `FORMAT_VERIFY_FAILED` after 200 mismatches; the job ends with 3 (message 21) when no
;;   sync comes within 20 ms
VerifyTrack = $FD27

.endscope

.scope Controller continued
.scope VerifyTrack

;; Starts again at sector 0: <DataPointer> = its header's GCR in buffer 0, and <FormatSector> = <SectorCount> to go.
;; Also: COMP (D1541)
Restart = $FD2C

;; Waits for the next sync.
;; Also: CMPR10 (D1541)
NextHeader = $FD39

;; Compares the 10 GCR bytes after it with the header written; alike, the next header's are 10 bytes on.
;; Also: CMPR15 (D1541)
CompareHeader = $FD40

;; A mismatch: starts again, and after 200 is format error `FORMAT_VERIFY_FAILED`.
;; Also: CMPR20 (D1541)
Mismatch = $FD58

;; Waits for the data block's sync.
;; Also: TSTDAT (D1541)
CompareData = $FD62

;; Compares its first 69 GCR bytes, from the overflow buffer.
;; Also: TST05 (D1541)
CompareOverflow = $FD67

;; Then the next 252, from buffer 2. Then the next sector, and after the last, the next track (<FormatTrack> + 1)
;; for the next pass, until all 35 are done.
;; Also: TST10 (D1541)
CompareBuffer = $FD77

;; All 35 tracks: no format under way, <BufferIsGcr> cleared so that <FinishJob> does not decode the write image
;; (<DataPointer>+1 is <Buffer0>'s page here, so it would decode the overflow buffer and buffer 0's page into buffer
;; 0), and the job finished with 1.
;; Also: FMTEND (D1541)
Finished = $FD96

.endscope
.endscope

.scope Controller continued

;; Switches the head to writing and writes sync, $FF, for 10240 bytes, more than a turn of the disk, leaving it writing.
;; Out: DiskData = $FF, still being written
;; Also: SYNCLR (D1541)
EraseWithSync = $FDA3

.endscope

.scope Controller continued
.scope EraseWithSync

;; Counts the bytes.
;; Also: SYC10 (D1541)
Loop = $FDB9

.endscope
.endscope

.scope Controller continued

;; Writes <SegmentLength> more bytes of what the head is writing (256 more when its low byte is 0).
;; In: SegmentLength = the count, DiskData = the byte
;; Also: WRTNUM (D1541)
WriteCount = $FDC3

.endscope

.scope Controller continued
.scope WriteCount

;; Counts the bytes.
;; Also: WRTN10 (D1541)
Loop = $FDC9

.endscope
.endscope

.scope Controller continued

;; A format error, code A: while errors are left in <FormatRetries> (10 for the whole format, the tenth ending it), ends
;; the pass, and the next pass tries the track again; at the last, ends the format and finishes the job with A, which
;; <Commands::Format> reports as message 21, READ ERROR, whatever the code. It never returns.
;; In: A = the code
;; Also: FMTERR (D1541)
FormatError = $FDD3

.endscope

.scope Controller continued
.scope FormatError

;; No format under way (<FormatTrack> = $FF), <BufferIsGcr> cleared, and the job finished with A.
;; Also: FMTE10 (D1541)
GiveUp = $FDDB

.endscope
.endscope

.scope Controller continued

;; Moves buffer 0's bytes 0 to Y up <OVERFLOW_SIZE> bytes, from the top down, to make room for the overflow buffer's.
;; In: Y = the last byte to move
;; Keeps: X
;; Also: MOVUP (D1541)
ShiftBufferUp = $FDE5

;; Copies the overflow buffer's 69 GCR bytes, from its byte 187, to the start of the buffer at <DataPointer>.
;; In: DataPointer = the buffer
;; Keeps: X
;; Also: MOVOVR (D1541)
CopyOverflow = $FDF5

.endscope

.scope Controller continued
.scope CopyOverflow

;; Copies the next byte, from the top down.
;; Also: MOVO10 (D1541)
Loop = $FDF7

.endscope
.endscope

.scope Controller continued

;; Switches the head back to reading (CB2 high) and VIA 2's port A to input.
;; Keeps: X, Y
;; Also: KILL (D1541)
EndWrite = $FE00

;; Switches the head to writing and writes $55 for 10240 bytes, more than a turn of the disk, leaving it writing $55.
;; Out: DiskData = $55, still being written
;; Also: CLEAR (D1541)
EraseTrack = $FE0E

.endscope

.scope Controller continued
.scope EraseTrack

;; Counts the bytes.
;; Also: CLER10 (D1541)
Loop = $FE26

.endscope
.endscope

.scope Controller continued

;; Encodes the format's headers, all 256 bytes of the buffer at <DataPointer> with no block ID, as 320 GCR bytes: 69 in
;; the overflow buffer from byte 187 and the rest in the buffer from its start.
;; In: DataPointer+1 = the buffer's page
;; Out: DataPointer = the buffer
;; Also: FBTOG (D1541)
EncodeHeaders = $FE30

.endscope

.scope Controller continued
.scope EncodeHeaders

;; Takes the next four bytes, and encodes them unless they are the last.
;; Also: FBG10 (D1541)
NextGroup = $FE44

;; Encodes the last four, returning through <EncodeGroup>.
;; Also: FBG15 (D1541)
LastGroup = $FE64

.endscope
.endscope

.scope Controller continued

;; The IRQ handler, which the ROM's IRQ vector points to: passes ATN (VIA 1's CA1) to <Serial::AtnInterrupt>, and VIA
;; 2's timer 1 to <ScanJobs>, a pass of the controller.
;; Keeps: A, X, Y
;; Also: SYSIRQ (D1541)
Interrupt = $FE67

.endscope

.scope Controller continued
.scope Interrupt

;; VIA 2's timer 1, its interrupt flag's bit 6, runs a pass of the controller.
;; Also: IRQ10 (D1541)
CheckTimer = $FE76

;; Restores Y, X and A, and returns from the interrupt.
;; Also: IRQ20 (D1541)
Restore = $FE7F

.endscope
.endscope


;; 18: the directory's and the BAM's track.
;; Also: DIRTRK (D1541)
DirectoryTrack = $FE85

;; 4: the BAM's bytes for each track.
;; Also: BAMSIZ (D1541)
BamEntrySize = $FE86

;; 4: where the BAM starts in its sector; nothing reads it (Q4).
;; Also: MAPOFF (D1541)
BamOffset = $FE87

;; $90: the disk name's offset in the BAM sector.
;; Also: DSKNAM (D1541)
DiskNameOffset = $FE88

;; The commands' letters, VIDMBUP&CRSN; the parser's command number is the index.
;; Also: CMDTBL (D1541)
CommandLetters = $FE89

;; Each command's routine, low bytes.
;; Also: CJUMPL (D1541)
CommandRoutinesLow = $FE95

;; And high bytes.
;; Also: CJUMPH (D1541)
CommandRoutinesHigh = $FEA1

;; Where <CommandPatterns> would start if it held a pattern for command 0: the table's address less 8, the number of its
;; first command (copy), so that the command's number indexes the table (LOAD's is <Commands::LOAD_STRUCTURE>, 12). The
;; listing's STRUCT is this address, which is not a table's: its bytes are the end of <CommandRoutinesHigh> (`$FEA1` to
;; `$FEAC`).
;; Also: STRUCT (D1541)
PATTERN_ORIGIN = $FEA5

;; The patterns of the commands that take names: copy, rename, scratch and new, then LOAD's. Each byte holds the bits of
;; <Commands::Structure> that the command forbids, which the parser checks (<Commands::ParseNames>). The bits are: 7 a
;; pattern in the first names, 6 more than one first name, 5 first names given; 3 a pattern in the second names, 2 more
;; than one second name, 1 second names given; 0 no second names. No bit means a default drive; bit 4 is never set. The
;; table starts at `$FEAD`, and <PATTERN_ORIGIN> indexes it by the command's number.
CommandPatterns = $FEAD

;; OPEN's modes: R, W, A, M.
;; Also: MODLST (D1541)
FileModes = $FEB2

;; The types OPEN takes: D, S, P, U, L.
;; Also: TPLST (D1541)
OpenTypeLetters = $FEB6

;; The types' names' first letters, DSPUR (DEL, SEQ, PRG, USR, REL)...
;; Also: TYPLST (D1541)
TypeFirstLetters = $FEBB

;; ...second, EERSE...
;; Also: TP1LST (D1541)
TypeSecondLetters = $FEC0

;; ...and third, LQGRL.
;; Also: TP2LST (D1541)
TypeThirdLetters = $FEC5

;; Each drive's LED bit: LED0, LED1.
;; Also: LEDMSK (D1541)
LedMasks = $FECA

;; 0: BIT clears N and V and sets Z.
;; Also: ER00 (D1541)
BitZero = $FECC

;; $3F: BIT clears N and V.
;; Also: ER0 (D1541)
BitNeither = $FECD

;; $7F: V set, N clear.
;; Also: ER1 (D1541)
BitOverflow = $FECE

;; $BF: N set, V clear.
;; Also: ER2 (D1541)
BitNegative = $FECF

;; $FF: N and V set.
;; Also: ER3 (D1541)
BitBoth = $FED0

;; Each zone's sectors: 17 for tracks 31-35, 18 for 25-30, 19 for 18-24, 21 for 1-17.
;; Also: NUMSEC (D1541)
SectorsPerTrack = $FED1

;; FM4040, A: the format NEW writes and a disk's header must have.
;; Also: VERNUM (D1541)
FormatType = $FED5

;; 4 zones.
;; Also: NZONES (D1541)
ZoneCount = $FED6

;; 36: one past the last track; <ZoneLimits>' first byte (Q2).
;; Also: MAXTRK (D1541)
TrackLimit = $FED7

;; Each zone's first track past it: 36, 31, 25, 18, searched down to find a track's zone.
;; Also: TRKNUM (D1541)
ZoneLimits = $FED7

;; The head's steps for a job's retries, 1, -1, -1, 1, ended by 0.
;; Also: OFFSET (D1541)
RecoveryOffsets = $FEDB

;; Each buffer's page, $03-$07, by its number (a sixth byte repeats $07).
;; Also: BUFIND (D1541)
BufferPages = $FEE0

.scope Startup continued

;; The byte that makes the `$E000` ROM's checksum come out at `$E0`; each revision has its own.
;; Also: ECHKSM (D1541)
UpperRomChecksum = $FEE6

;; Jumps through <NmiVector>, which holds <Reset::Initialize>, so a plain `UI` command re-initializes the drive without
;; the self-test. The 1540's NMI vector points here. It never returns.
;; Also: NMI (D1541)
Reinitialize = $FEE7

;; The power-on patch, the same in every build: lights the LEDs and sets VIA 2's port B direction, so the LED is an
;; output before the controller's start-up has run, then jumps back to <BlinkFault::LedsLit>.
;; Also: PEA7A (D1541)
BlinkFaultPatch = $FEEA

.endscope

.scope Serial continued

;; Delays about 40 microseconds more for each bit sent, at the VIC-20's speed.
;; Uses: A
;; Keeps: X
;; Also: SLOWD (D1541)
SlowDown = $FEF3

.endscope

.scope Serial continued
.scope SlowDown

;; Five counts.
;; Also: SLOWE (D1541)
Wait = $FEF6

.endscope
.endscope

.scope Serial continued

;; Ends a bit: pulls the clock with <PullClock>, then jumps to <ReleaseData>, which returns.
;; Also: CLKDAT (D1541)
PullClockAndReleaseData = $FEFB

.endscope

.scope Startup continued

;; The NMI vector's target, which the `UI` command reaches through the user table: `UI-` sets <SerialNoDelay> nonzero
;; (the 64's speed), `UI+` zero (the VIC-20's), and `UI` alone goes to <Reinitialize>.
;; Also: NNMI (D1541)
Nmi = $FF01

.endscope

.scope Startup continued
.scope Nmi

;; <SerialNoDelay> = A.
;; Also: NNMI10 (D1541)
SetSpeed = $FF0D

.endscope
.endscope

.scope Startup continued

;; -05's fix: sets VIA 1's port A direction (X is $FF, all outputs), then port B = `$02` and its directions, so CLK is
;; released and DATA pulled during the self-test (the listing's comment says the clock). It jumps back to
;; <Reset::SelfTest>.
;; Also: PATCH5 (D1541)
ResetPatch = $FF10

.endscope

.scope Serial continued

;; -05's fix to EOI's timing: waits until DATA reads released, every listener ready, before starting the 256
;; microseconds timer, then jumps back to <ReceiveByte::WaitForClock>.
;; Also: PATCH6 (D1541)
ReceiveBytePatch = $FF20

.endscope

.scope Commands continued

;; -06's fix: sets <Controller::FormatTrack> to $FF, no format under way, then jumps to <Format>, which NEW calls
;; through it.
FormatPatch = $FF2F

.endscope


;; The format routine's address, for programs that format through the ROM.
FormatVector = $FFE6

;; The motor timeout routine's address.
MotorOffVector = $FFE8

;; The user commands' addresses, U1 and U2 (UBLKRD, UBLKWT), U3-U8 into buffer 2; U9 to U; read on into the processor's
;; vectors (Q5).
;; Also: UBLOCK (D1541)
UserCommandVectors = $FFEA

