; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: THE LOCATIONS AND THE CONSTANTS
;
; The DOS processor's map is the 4040's (Cbm4040DosBus.cs): the two 6532 RIOTs' RAM is the zero page, $0000-$007F in
; RIOT 1's and $0080-$00FF in RIOT 2's, and appears again at $0100-$01FF, so the stack shares the zero page's top
; bytes: DOS 1.2's variables end at $DE. The RIOTs' ports and timers are at $0200 and $0280, the four 1 KB buffer chips
; the DOS shares with the controller at $1000, $2000, $3000 and $4000, and the ROM fills $E000-$FFFF; the board's first
; ROM socket, UJ1 at $D000, is empty.
;
; Unlike DOS 2.0, DOS 1.2 keeps the command buffer in the zero page, and its own tables in the first page of the $1000
; chip, after the job queue and the jobs' headers.

; The zero page.

;; The command channel's text, and an OPEN's name: <COMMAND_LENGTH_MAX> characters and a RETURN. The buffer's 41st
;; byte is <BamPointer>'s first.
CommandBuffer = $00

;; A pointer to the BAM of the drive being allocated on or freed, in its drive's BAM buffer.
BamPointer = $28

;; The temporaries every family uses, six bytes from $2A, to hold a value between nearby instructions.
Temporary = $2A

;; A general pointer, two bytes: the start-up's ROM test, NEW's and V's BAM, and the user commands' jump.
Pointer = $30

;; Non-zero while the drive is addressed to listen.
Listening = $34

;; Non-zero while the drive is addressed to talk.
Talking = $35

;; The directory search's last match, the file name's number, or $FF.
EntryFound = $37

;; Set while a channel reads the directory as a program.
ListingActive = $38

;; Set when the command channel's text is complete, for the idle loop to run.
CommandWaiting = $3A

;; A bit per channel, set while it is free.
FreeChannels = $3C

;; A pointer per buffer, 17 of them, whose low byte is the position in it: the data buffers, the BAMs, then the command
;; buffer and the error message.
BufferPositions = $3D

;; <BufferPositions>' entry for the command buffer, the parser's place in it; the next pointer, the error message's, is
;; used as CommandPointer+2.
CommandPointer = BufferPositions + COMMAND_BUFFER_SLOT

;; Each channel's buffer, two bytes a channel (the index is twice the channel): bit 7 set while inactive or none.
ChannelBuffer = $5F

;; Each channel's second buffer, for double buffering, the byte after its <ChannelBuffer> entry.
ChannelSecondBuffer = $60

;; Each channel's count of the blocks written, low byte, two bytes a channel as <ChannelBuffer>.
ChannelBlocks = $6F

;; <ChannelBlocks>' high byte, the byte after its low byte.
ChannelBlocksHigh = $70

;; The drive the DOS is working on, 0 or 1.
DriveNumber = $80

;; The track of the block being worked on.
Track = $81

;; The sector of the block being worked on.
Sector = $82

;; The channel being worked on, 0-7: the index into the tables with an entry per channel.
Channel = $83

;; The secondary address being worked on: 0-15 from the bus, 32 until one is sent, or the internal one, 16.
SecondaryAddress = $84

;; The secondary byte as received under ATN: the address with $60 for data, $E0 for CLOSE or $F0 for OPEN.
SecondaryCommand = $85

;; The byte being received, sent or moved.
DataByte = $87

;; The EOI line's state with the byte received: 0 for the last byte.
MoreBytes = $88

;; The job code being set up, and the free-block search's count of sectors left.
JobCommand = $89

;; A bit per buffer, two bytes, set while in use: buffer n is bit n.
BuffersInUse = $8B

;; The buffer, and job, being worked on.
JobNumber = $8D

;; Each drive's disk ID, two bytes a drive, which the jobs' headers take.
DiskId = $8E

;; The sectors between a file's blocks that the free-block search skips; 10 from the start-up.
SectorInterleave = $92

;; A pointer into a buffer: a directory entry, the BAM sector's name.
BufferPointer = $93

;; The length of the command in the command buffer.
CommandLength = $95

;; The command's index in the command table.
CommandNumber = $96

;; The end of a name in the command buffer, its last index plus one.
StringEnd = $98

;; The number of names before "=".
FirstStreamEnd = $99

;; The number of names in all.
SecondStreamEnd = $9A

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

;; The drives still to search.
DriveSearches = $D0

;; The last drive used without an error, the default.
LastDrive = $D2

;; The sector of the first free directory entry seen, 0 if none.
FreeEntrySector = $D5

;; That entry's offset.
FreeEntryIndex = $D6

;; The offset of the directory entry being looked at.
EntryOffset = $D8

;; The file type a search must match, 0 for any.
MatchType = $DA

;; The file type of the file being opened.
FileType = $DC

; The first page of the $1000 chip, which the DOS and the controller share: the job queue, the jobs' tracks and
; headers, then the DOS's own tables. The DOS never reads the controller's ID at $1000.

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

;; Each secondary address's channels, two bytes an address, 0 to 16: the channel it reads, then the channel it writes;
;; $FF for none.
SecondaryChannels = $10B7

;; Each channel's next byte to send.
ChannelByte = $10D9

;; Each channel's directory entry, to update at CLOSE, packed as <FileNameEntry> packs it.
ChannelEntry = $10E1

;; The parser's clashing bits, and B-A's work byte; nothing reports it as an error.
PendingError = $10E9

;; The channel of the file being written.
WriteChannel = $10EB

;; The channel the copy command reads its sources on.
ReadChannel = $10EC

;; Two bytes: a block count, a file's in the listing or the free total.
BlockTotal = $10ED

; The buffers, fifteen of 256 bytes, at the pages <BufferPages> lists: the data buffers 0-12 at $1100-$1300,
; $2000-$2300, $3000-$3300, $4000 and $4100, then the two drives' BAMs, 13 and 14. The BAM pages' ends, past the BAM's
; own bytes, hold the listing line and the error message.

;; Buffer 0, where the data buffers start.
Buffers = $1100

;; Drive 0's BAM, buffer 13.
Drive0Bam = $4200

;; Drive 1's BAM, buffer 14.
Drive1Bam = $4300

;; The error message, which the error channel reads, in drive 1's BAM buffer after the BAM's own bytes.
ErrorBuffer = Drive1Bam + $B4

; The ROMs: the chips' first bytes, and the expansion ROM the start-up looks for in the empty socket at $D000.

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

;; The 901468-06 chip's first byte.
LowRom = $E000

;; The 901468-07 chip's first byte.
HighRom = $F000

; RIOT 1, the 6532 the board calls UC1, at $0200: the bus's eight data lines. The bus's lines are low for a 1, so the
; DOS inverts each byte it reads or sends. (Its RAM is the zero page's first half.)

;; The bus's data lines in, inverted.
Riot1PortA = $0200

;; Port A's direction register, which the DOS leaves as inputs.
Riot1DirectionA = $0201

;; The bus's data lines out, inverted; $FF lets them go.
Riot1PortB = $0202

;; Port B's direction register: all outputs.
Riot1DirectionB = $0203

; RIOT 2, the 6532 the board calls UE1, at $0280: the bus's handshake lines, the device number and the LEDs, as on the
; 4040 (Cbm4040.cs has the lines; docs/Pet.md has the bus).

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

; <Riot2PortA>'s bits. Out: a 1 lets the line go high (NDAC's is the other way), and a 0 pulls it low. In: a 1 is the
; line high, except ATN's, which is inverted.

;; ATNA, the acknowledgement of ATN, which the board's gates compare with ATN.
IEEE_ATN_ACKNOWLEDGE = 1

;; NDAC out, inverted: set to pull NDAC low (data not accepted), clear to let it go (accepted).
IEEE_NDAC_OUT = 2

;; NRFD out.
IEEE_NRFD_OUT = 4

;; EOI out.
IEEE_EOI_OUT = 8

;; DAV out.
IEEE_DAV_OUT = 16

;; EOI in.
IEEE_EOI_IN = 32

;; DAV in.
IEEE_DAV_IN = 64

;; ATN in, inverted.
IEEE_ATN_IN = 128

; <Riot2PortB>'s bits.

;; Drive 1's LED.
LED_DRIVE1 = $08

;; Drive 0's LED.
LED_DRIVE0 = $10

;; The error LED.
LED_ERROR = 32

;; NDAC in.
IEEE_NDAC_IN = 64

;; NRFD in.
IEEE_NRFD_IN = 128

; Constants, by kind. A family's own constants are in its scope, further down.

; <ChannelStatus>'s values and bits.

;; Not ready.
CHANNEL_NOT_READY = $00

;; Ready to listen.
CHANNEL_LISTEN = $01

;; Set while more bytes follow; the bit is EOI's in <Riot2PortA>, so EOI stays high.
CHANNEL_MORE = $08

;; Ready to talk, the last byte.
CHANNEL_TALK_LAST = $80

;; Ready to talk.
CHANNEL_TALK = $88

;; A direct channel: ready to talk and listen.
CHANNEL_RANDOM = CHANNEL_TALK + CHANNEL_LISTEN

;; A direct channel at its last byte.
CHANNEL_RANDOM_LAST = CHANNEL_TALK_LAST + CHANNEL_LISTEN

; File types, as a directory entry's low bits hold them; a channel's <ChannelFileType> holds them times 2.

;; A sequential file.
TYPE_SEQUENTIAL = 1

;; A program file.
TYPE_PROGRAM = 2

;; A direct-access channel's type.
TYPE_DIRECT = 4

;; <ChannelFileType>'s type bits.
TYPE_MASK = $0E

;; The type letters' count: D, S, P, U.
TYPE_COUNT = 4

; The channels, buffers and tables' sizes, and the command buffer's limits.

;; The channels.
CHANNEL_COUNT = 8

;; The command channel.
COMMAND_CHANNEL = CHANNEL_COUNT - 2

;; The error channel.
MESSAGE_CHANNEL = CHANNEL_COUNT - 1

;; The data buffers, 0-12.
BUFFER_COUNT = 13

;; Drive 0's BAM buffer; drive 1's is the next.
BAM_BUFFER = BUFFER_COUNT

;; The command buffer's entry in <BufferPositions>: buffer 15's.
COMMAND_BUFFER_SLOT = (BUFFER_COUNT + 2) * 2

;; The file names a command has room for.
FILE_NAME_COUNT = 5

;; The longest command, in characters.
COMMAND_LENGTH_MAX = 40

;; One past the last track, 35.
TRACK_LIMIT = 36

; Secondary addresses, the bus's and the DOS's own.

;; The command channel's (written) and the error channel's (read).
COMMAND_SECONDARY = 15

;; The DOS's own channel, which it reads and writes files through.
INTERNAL_SECONDARY = 16

;; The last secondary address with entries in <SecondaryChannels>.
LAST_SECONDARY = INTERNAL_SECONDARY

; Characters and the jobs' headers.

;; RETURN.
CARRIAGE_RETURN = $0D

;; The bytes of a job's header in <JobHeaders>.
JOB_HEADER_SIZE = 8

; The job codes the controller runs, as <JobQueue> holds them, with the drive in bit 0.

;; A job code's bit 0, as <JobQueue> and <LastJobs> hold it: the drive.
JOB_DRIVE = $01

;; Reads a block.
JOB_READ = $80

;; Writes a block.
JOB_WRITE = $90

;; Seeks a track, reading a header there into the job's header.
JOB_SEEK = $B0

;; Steps the head out against the stop, to find track 1.
JOB_BUMP = $C0

;; Seeks the job's track and runs the job's buffer.
JOB_EXECUTE = $E0

; The error messages' numbers, in BCD as the error channel prints them.

;; 01 FILES SCRATCHED, with the count of files in the track's place: not an error, scratch's report.
ERROR_FILES_SCRATCHED = $01

;; 20 READ ERROR, which <Jobs::Run> gives for a job whose track is 0 or past 35, before the controller sees it. DOS 2.0
;; reports such a block as 66 ILLEGAL TRACK OR SECTOR.
ERROR_TRACK_OFF_DISK = $20

;; 22 READ ERROR, which the block commands give for a track or sector that isn't on the disk (<Commands::CheckBlock>).
;; DOS 2.0 reports it as 66 ILLEGAL TRACK OR SECTOR.
ERROR_BLOCK_OFF_DISK = $22

;; 30 SYNTAX ERROR.
ERROR_SYNTAX = $30

;; 31 SYNTAX ERROR: no such command.
ERROR_INVALID_COMMAND = $31

;; 32 SYNTAX ERROR: the command is too long.
ERROR_LINE_TOO_LONG = $32

;; 33 SYNTAX ERROR: a pattern or a drive where a name is needed.
ERROR_INVALID_NAME = $33

;; 34 SYNTAX ERROR: no name.
ERROR_NO_NAME = $34

;; 60 WRITE FILE OPEN.
ERROR_FILE_OPEN = $60

;; 61 FILE NOT OPEN.
ERROR_FILE_NOT_OPEN = $61

;; 62 FILE NOT FOUND.
ERROR_FILE_NOT_FOUND = $62

;; 63 FILE EXISTS.
ERROR_FILE_EXISTS = $63

;; 64 FILE TYPE MISMATCH.
ERROR_FILE_TYPE_MISMATCH = $64

;; 65 NO BLOCK.
ERROR_NO_BLOCK = $65

;; 70 NO CHANNEL.
ERROR_NO_CHANNEL = $70

;; 71 DIR ERROR.
ERROR_DIRECTORY = $71

;; 72 DISK FULL.
ERROR_DISK_FULL = $72

; The families. Each scope opens here with its own locations and constants; its code is in the files that follow.

;; The block availability maps: finding a free block for a file, marking blocks used and free, building an empty BAM
;; for NEW, and reading, checking and writing a drive's BAM. Its locations are the free-block search's.
.scope Bam
;; The free-block search's limit on the track: its count of sectors, one past the highest (the search tries that sector
;; too, which doesn't exist).
LastSector = $8A
;; How many halves of the disk <AllocateNext> may try: the rest of the block's half, then the other half. DOS 2.0
;; allows 3.
SEARCH_PASSES = 2
.endscope

;; The command channel: the parser that splits a command into names and numbers, and the commands (the file commands,
;; the block and memory commands, the user commands, and the one that formats). Its locations are the parser's and the
;; user commands' table.
.scope Commands
;; A pointer to the U commands' jump table, <UserCommandVectors> from the start-up and U0.
UserVectorsPointer = $DD
;; The file name being set up, or the block command's next parameter.
NameIndex = $9B
;; The command letter, or the character the parser looks for.
Character = $97
;; The command's shape as parsed, checked against its pattern in <CommandPatterns>; $FF after <FindDrive> found no
;; drive.
Structure = $CF
;; Scratch's count of the files scratched, in <WriteChannel>.
FilesScratched = WriteChannel
;; B-A's count of the sectors on the track, in <SecondStreamEnd>.
SectorLimit = SecondStreamEnd
;; The command table's ten letters.
COUNT = 10
;; The first command that the parser tags with names (C, R, S and N, indexes 6-9 of the command table).
FIRST_PARSED = 6
;; The command number LOAD "$" parses its pattern as: S's.
LOAD_STRUCTURE = 8
;; The six letters of the block commands' table, A, F, R, W, E and P.
BLOCK_SUBCOMMAND_COUNT = 6
;; RETURN with its high bit set, the end the parser scans for.
SHIFTED_RETURN = $8D
;; The PET's cursor right, which may separate the block commands' numbers.
CURSOR_RIGHT = $1D
;; The copy's last buffer: D copies through buffers 0 to 10.
LAST_COPY_BUFFER = 10
.endscope

;; The directory: searching it for file names, listing it as a program and the entries' bookkeeping. Its locations are
;; the search's and the listing's.
.scope Directory
;; The directory's track, 18, in the middle of the disk.
DIRECTORY_TRACK = 18
;; The load address of the directory listing as a program, $0401, the PET's BASIC start.
LISTING_LOAD_ADDRESS = $0401
;; A listing line's link, any non-zero word: the PET relinks the program as it loads.
LINK_PLACEHOLDER = $01
;; The listing line's text that is blanked before each entry.
LISTING_TEXT_LENGTH = 27
;; The length of the listing's last line, `BLOCKS FREE.`.
BLOCKS_FREE_LENGTH = 12
;; Where the disk's name starts in the BAM block.
DISK_LABEL_OFFSET = $90
;; Set while the search goes on to the other drive.
DriveSearchFlag = $D1
;; Set once every name has been found.
Found = $D3
;; The directory sector being searched.
SearchSector = $D4
;; 0 at the directory's last block.
LastBlock = $D7
;; The entries left in the directory sector.
EntriesLeft = $D9
;; The buffer a new directory block was put in; nothing reads it.
NewBlockBuffer = $3B
;; The listing line being built, in drive 0's BAM buffer after the BAM's own bytes.
ListingLine = Drive0Bam + $B4
;; A pointer to the entry being closed, two bytes: <Commands::NameIndex> and the byte after it.
EntryPointer = Commands::NameIndex
.endscope

;; The error channel: the error messages, the message the error channel reads, and how a failure ends the command. Its
;; constants are the message table's.
.scope Errors
;; Where the words' texts start in the message table, which the copy searches from to expand a word's token.
WORDS_OFFSET = Words - Messages
;; The message table's length, where the search for a message or a word stops.
MESSAGES_LENGTH = MessagesEnd - Messages
;; A message text's byte below this, once bit 7 is off, is a word token, not a character.
TOKEN_LIMIT = $10
;; The token for the word `FILE`.
WORD_FILE = $03
;; The token for the word OPEN.
WORD_OPEN = $04
;; The token for the word `MISMATCH`.
WORD_MISMATCH = $05
;; The token for the word NOT.
WORD_NOT = $06
;; The token for the word FOUND.
WORD_FOUND = $07
;; The token for the word DISK.
WORD_DISK = $08
;; The token for the word ERROR.
WORD_ERROR = $09
;; The token for the word WRITE.
WORD_WRITE = $0A
;; The message being built: a pointer to <ErrorBuffer>, in <Temporary>.
MessagePointer = Temporary
.endscope

;; The channels and the files on them: OPEN and CLOSE, the channels' buffers, and the sequential and program files'
;; reading and writing. Its locations are OPEN's and the last program's.
.scope Files
;; OPEN's mode M, read a file not closed.
MODE_MODIFY = 2
;; The three letters of the mode table, R, W and M.
MODE_COUNT = 3
;; The first track of the last program loaded, times 2, with its drive in bit 0, for LOAD "*"; 0 for none.
LastProgramTrack = $7F
;; OPEN's secondary address, kept while it parses.
SavedSecondary = $86
;; The first sector of the last program loaded.
LastProgramSector = $10EA
;; OPEN's mode, R 0, W 1 or M 2.
Mode = $DB
.endscope

;; The idle loop, which the DOS runs when the bus has nothing for it: it runs the command channel's commands and lights
;; each drive's LED while it has a file open or a job running. Its locations are the LEDs' scan's.
.scope Idle
;; Two bytes, one a drive: the files open and the jobs running on drive 0 and on drive 1, counted for its LED.
DriveUse = Temporary
;; The index into <SecondaryChannels> the scan looks at.
SecondaryIndex = Temporary + 3
.endscope

;; The IEEE-488 bus, as a device on it: the ATN interrupt that takes the PET's commands (LISTEN, TALK, UNLISTEN, UNTALK
;; and the secondary addresses), and the three-wire handshake by which the drive receives bytes as a listener and sends
;; them as a talker.
.scope Ieee
;; The bits of a byte sent under ATN that say which kind of command it is.
COMMAND_KIND = %01100000
;; LISTEN, $20 plus the device number.
KIND_LISTEN = $20
;; TALK, $40 plus the device number.
KIND_TALK = $40
;; A secondary address, $60 plus the address.
KIND_SECONDARY = $60
;; A secondary address's high four bits for CLOSE.
SECONDARY_CLOSE = $E0
;; A secondary address's high four bits for OPEN.
SECONDARY_OPEN = $F0
;; The bus's lowest disk device number: the jumpers add 0-7 to it.
FIRST_DEVICE = 8
;; <Riot2PortB>'s bits 0-2, the device number's jumpers.
DEVICE_JUMPERS = %00000111
;; The bus's UNLISTEN command.
UNLISTEN = $3F
;; The secondary address a LISTEN or TALK sets until a secondary address follows: above <LAST_SECONDARY>, so
;; <Files::FindReadChannel> takes it modulo 16, as 0, and a data byte, not OPEN or CLOSE.
DEFAULT_SECONDARY = 32
;; The drive's LISTEN command, $20 plus the device number.
ListenAddress = $32
;; The drive's TALK command, $40 plus the device number.
TalkAddress = $33
;; Non-zero while the drive is the one addressed by the last LISTEN or TALK.
Addressed = $36
.endscope

;; The DOS's side of the job queue: setting up a job's header, queueing a job for the controller, waiting for it and
;; retrying it when it fails.
.scope Jobs
;; Each buffer's tries left for its job, 15 entries: <Jobs::Run> sets 10.
ErrorCounts = $10A8
.endscope

;; Start-up: the reset, the self-test of the zero page and the ROMs, the hand-over to an expansion ROM, and the
;; initialization of the tables and the channels.
.scope Startup
;; <FreeChannels> at reset: channels 0-5 free, the command and error channels taken.
FREE_CHANNELS = $3F
;; What the expansion ROM's first byte, <ExpansionRom>, holds; <HasExpansionRom> reads it 256 times.
EXPANSION_ROM_SIGNATURE = $55
.endscope
