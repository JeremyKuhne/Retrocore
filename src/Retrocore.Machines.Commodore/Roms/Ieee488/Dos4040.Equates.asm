; retrocore: style=strict
; COMMODORE 4040 DOS: THE LOCATIONS AND THE CONSTANTS
;
; The DOS processor's map (Cbm4040DosBus.cs): its 6502 decodes 15 address lines. The two 6532 RIOTs' RAM is the zero
; page, $0000-$007F in RIOT 1's and $0080-$00FF in RIOT 2's, and appears again at $0100-$01FF, so the stack shares the
; zero page's top bytes: the zero page's variables end at $C5, and the stack, from $01FF down, has the rest. The RIOTs'
; ports and timers are at $0200 and $0280. The four 1 KB buffer chips the DOS shares with the controller are at $1000,
; $2000, $3000 and $4000 (the controller sees them at $0400, $0800, $0C00 and $1000), and the ROM fills $D000-$FFFF.
; The listing's ROM, the ROM's first address ($D000), is dropped: the root's `.org $D000` gives it.
;
; The buffers hold, besides the DOS's sixteen 256-byte buffers, everything the two processors share and the DOS's own
; variables: the first page of the $1000 chip is the controller's (its ID, the job queue, the jobs' headers, the
; format's table), and the last page of the $4000 chip holds the command buffer, the DOS's variables and the error
; message.

; The first page of the $1000 chip, which the DOS and the controller share: the controller's ID, the job queue and the
; jobs' headers, and the table the controller formats and finds sectors by. The controller's reset clears $1003-$1042
; and writes its ID.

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
; The listing's ACTJOB, the controller's active job, is the next byte, $10A0; the DOS never uses it.

;; The address <Startup::Reinitialize> jumps to, which the start-up sets to <Startup::Reset::Initialize>: UI and U9
;; reach it through <UserCommandVectors>, and a program can point it elsewhere.
;; Also: VNMI (D4040)
NmiVector = $10F0

; The buffers, sixteen of 256 bytes. The data buffers 0-11 are at the pages <BufferPages> lists: $1100-$1300, then
; $2000-$2300, $3000-$3300 and $4000. Buffers 12 and 13 hold the two drives' BAMs, 14 is the command buffer and 15 the
; error message's; each has an entry in the job queue, <LastJobs> and <BufferPositions> as <BufferPages> numbers them.

;; Buffer 0, where the data buffers start. A command that formats copies the controller's format routine here and to the
;; two buffers after it (<Commands::Format>), and the start-up its stop routine (<Format::Stop>), for the controller to
;; run at $0500.
;; Also: BUFS (D4040)
Buffers = $1100
;; Drive 0's BAM, buffer 12: the first sector of track 18.
;; Also: BAM0 (D4040)
Drive0Bam = $4100
;; Drive 1's BAM, buffer 13.
;; Also: BAM1 (D4040)
Drive1Bam = $4200

; The zero page, $0000-$00C5. The families' own bytes are in their scopes below.

;; A pointer to the BAM entry of the track being allocated or freed, in its drive's BAM buffer.
;; Also: BMPNT (D4040)
BamPointer = $02
;; The temporaries every family uses, six bytes from $04, to hold a value between nearby instructions. This is the
;; first, which the listing calls both TEMP and T0; the start-up's self-test counts its error number in it.
;; Also: TEMP (D4040)
;; Also: T0 (D4040)
Temporary = $04
;; Temporary's second byte.
;; Also: T1 (D4040)
Temporary1 = Temporary + 1
;; Temporary's third byte.
;; Also: T2 (D4040)
Temporary2 = Temporary + 2
;; Temporary's fourth byte.
;; Also: T3 (D4040)
Temporary3 = Temporary + 3
;; Temporary's fifth byte.
;; Also: T4 (D4040)
Temporary4 = Temporary + 4
;; A general pointer, two bytes: the start-up's ROM and RAM tests, and the user commands' jump.
;; Also: IP (D4040)
Pointer = $0A
;; Non-zero while the drive is addressed to listen.
;; Also: LSNACT (D4040)
Listening = $0E
;; Non-zero while the drive is addressed to talk.
;; Also: TLKACT (D4040)
Talking = $0F
;; The drive the DOS is working on, 0 or 1.
;; Also: DRVNUM (D4040)
DriveNumber = $12
;; The track of the block being worked on.
;; Also: TRACK (D4040)
Track = $13
;; The sector of the block being worked on.
;; Also: SECTOR (D4040)
Sector = $14
;; The channel being worked on, 0-7: the index into the tables with an entry per channel (<ChannelBuffer> and on).
;; Also: LINDX (D4040)
Channel = $15
;; The secondary address being worked on: 0-15 from the bus, 32 until one is sent, or an internal one.
;; Also: SA (D4040)
SecondaryAddress = $16
;; The secondary byte as received under ATN: the address with $60 for data, $E0 for CLOSE or $F0 for OPEN.
;; Also: ORGSA (D4040)
SecondaryCommand = $17
;; The byte being received, sent or moved.
;; Also: DATA (D4040)
DataByte = $18
;; The first of five work bytes several families use.
;; Also: R0 (D4040)
Work0 = $19
;; The second work byte.
;; Also: R1 (D4040)
Work1 = $1A
;; The third work byte.
;; Also: R2 (D4040)
Work2 = $1B
;; The fourth work byte.
;; Also: R3 (D4040)
Work3 = $1C
;; The fifth work byte.
;; Also: R4 (D4040)
Work4 = $1D
;; A pointer into a buffer: a directory entry, a side sector, the BAM sector's name.
;; Also: DIRBUF (D4040)
BufferPointer = $27
;; A pointer per buffer, 16 of them, whose low byte is the position in it: the data buffers, the BAMs, then the command
;; buffer and the error message.
;; Also: BUFTAB (D4040)
BufferPositions = $29
;; <BufferPositions>' entry for the command buffer, the parser's place in it; the next pointer, the error message's, is
;; used as CB+2.
;; Also: CB (D4040)
CommandPointer = BufferPositions + COMMAND_BUFFER_SLOT
;; Each channel's buffer number, 8 entries; bit 7 set while inactive or none, bit 6 while dirty.
;; Also: BUF0 (D4040)
ChannelBuffer = $49
;; A buffer number's bit, in <ChannelBuffer> and <ChannelSecondBuffer>, for a buffer changed since it was read:
;; <Files::Flush> writes it back.
BUFFER_DIRTY = $40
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
;; The position within the record that P set.
;; Also: RECPTR (D4040)
RecordOffset = $82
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

; The last page of the $4000 chip, $4300-$43FF: the command buffer, the DOS's variables, as tables with an entry per
; channel or per file name where the comments say so, and at its end the error message. The listing's ERBLKS (blocks
; before an abort, $434A) and RLINDX (the read channel, $4376) are bytes here that the DOS never uses.

;; The command channel's text, and an OPEN's name: <COMMAND_LENGTH_MAX> bytes, which <Commands::ClearBuffer> clears. A
;; command is cut at 41 bytes in revision 1; revision 2 takes up to 59, so that a longer one is reported as too long:
;; the 59th byte lands on <Commands::StringLength>, which the parser never takes as a length: it only compares that byte
;; with a RETURN, and takes the command as 58 characters when it is one, or as 57 when the byte before is one, and
;; otherwise rejects it.
;; Also: CMDBUF (D4040)
CommandBuffer = $4300
;; The job code being set up, and a sector number meanwhile.
;; Also: CMD (D4040)
JobCommand = $433C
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
;; Each channel's directory entry, to update at CLOSE, packed as <FileNameEntry> packs it.
;; Also: DIRENT (D4040)
ChannelEntry = $436B
;; A command's held error, which a command that fails a check can set before it is reported (the parser's clashing
;; bits, a relative record's overflow), and B-A's work byte; the error recovery clears it. The 4040's error LED doesn't
;; flash, so nothing here counts its flashes.
;; Also: ERWORD (D4040)
PendingError = $4373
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
;; The drives still to search.
;; Also: DRVCNT (D4040)
DriveSearches = $4392
;; The last drive used without an error, the default.
;; Also: LSTDRV (D4040)
LastDrive = $4394
;; The sector of the first free directory entry seen, 0 if none.
;; Also: DELSEC (D4040)
FreeEntrySector = $4397
;; That entry's offset.
;; Also: DELIND (D4040)
FreeEntryIndex = $4398
;; The offset of the directory entry being looked at.
;; Also: INDEX (D4040)
EntryOffset = $439A
;; The file type a search must match, 0 for any.
;; Also: TYPFLG (D4040)
MatchType = $439C
;; Set to return a job's error to the caller instead of reporting it.
;; Also: JOBRTN (D4040)
JobErrorReturn = $439E
;; The error message, buffer 15, which the error channel reads: the page's last 36 bytes.
;; Also: ERRBUF (D4040)
ErrorBuffer = $43DC

; RIOT 1, the 6532 the board calls UC1, at $0200: the bus's eight data lines. The bus's lines are low for a 1, so the
; DOS inverts each byte it reads or sends. (Its RAM is the zero page's first half.)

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

; RIOT 2, the 6532 the board calls UE1, at $0280: the bus's handshake lines, the device number and the LEDs. Port A has
; the handshakes: ATNA, NDAC, NRFD, EOI and DAV out on PA0-PA4, and EOI, DAV and inverted ATN in on PA5-PA7. Its port B
; reads the device number on PB0-PB2 and NDAC and NRFD on PB6-PB7, and lights the LEDs from PB3-PB5. Gates on the board
; answer ATN in hardware: while ATNA doesn't match ATN they hold NRFD low, and NDAC low too while ATN is the one held,
; so the PET waits until the DOS has seen ATN; once they match, NRFD and NDAC follow PA2 and PA1. (Cbm4040.cs has the
; lines; docs/Pet.md has the bus.)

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

; <Riot2PortA>'s bits. Out: a 1 lets the line go high (DACO's is the other way), and a 0 pulls it low. In: a 1 is the
; line high, except ATN's, which is inverted.

;; PA0, ATN's acknowledge: the DOS sets it while it serves ATN and clears it once ATN is gone, and the gates hold the
;; handshake until it matches ATN.
;; Also: ATNA (D4040)
IEEE_ATN_ACKNOWLEDGE = 1
;; PA1, inverted: set to pull NDAC low (data not accepted), clear to let it go (accepted).
;; Also: DACO (D4040)
IEEE_NDAC_OUT = 2
;; PA2: set to let NRFD go (ready for data), clear to pull it low (not ready).
;; Also: RFDO (D4040)
IEEE_NRFD_OUT = 4
;; PA3: clear to pull EOI low, which marks the byte sent as the last. Its value is <CHANNEL_MORE>'s, so a channel's
;; status chooses it.
;; Also: EOIO (D4040)
IEEE_EOI_OUT = 8
;; PA4: clear to pull DAV low (data valid), set to let it go.
;; Also: DAVO (D4040)
IEEE_DAV_OUT = 16
;; PA5: EOI, set while high; clear when the byte on the bus is the last.
;; Also: EOII (D4040)
IEEE_EOI_IN = 32
;; PA6: DAV, set while high; clear while the talker has a byte on the bus. BIT takes it into overflow.
;; Also: DAVI (D4040)
IEEE_DAV_IN = 64
;; PA7: ATN, inverted: set while the PET holds ATN low. BIT takes it into negative, and its rising edge interrupts.
;; Also: ATNI (D4040)
IEEE_ATN_IN = 128

; <Riot2PortB>'s bits.

;; PB3: drive 1's LED.
;; Also: LED1 (D4040)
LED_DRIVE1 = $08
;; PB4: drive 0's LED.
;; Also: LED0 (D4040)
LED_DRIVE0 = $10
;; PB5: the error LED, lit from a failed command until the next command starts, the error message has been read or the
;; DOS is reinitialized, and with the drive LEDs to blink a self-test's failure.
;; Also: ERRLED (D4040)
LED_ERROR = 32
;; PB6: NDAC, set while high: every listener has accepted the byte. BIT takes it into overflow.
;; Also: NDACI (D4040)
IEEE_NDAC_IN = 64
;; PB7: NRFD, set while high: every listener is ready for a byte. BIT takes it into negative.
;; Also: NRFDI (D4040)
IEEE_NRFD_IN = 128

; Constants, by kind. A family's own constants are in its scope, further down.
;
; <ChannelStatus>'s values and bits: each channel's readiness. Talk sends a channel's status into <Riot2PortA>'s bits,
; so CHANNEL_MORE, bit 3, is EOI's: set, EOI stays high. The listing's TALKER ($80) and LISNER (1), the bus's talker
; and listener flags, are these bits by other names, and the DOS never uses them.

;; <ChannelStatus>: nothing more to send, after the last byte.
;; Also: NOTRDY (D4040)
CHANNEL_NOT_READY = $00
;; <ChannelStatus>'s bit 0: the channel accepts bytes.
;; Also: RDYLST (D4040)
CHANNEL_LISTEN = $01
;; <ChannelStatus>'s bit 3: set while the byte to send is not the last, so it goes without EOI (<IEEE_EOI_OUT>'s bit).
;; Also: EOISND (D4040)
CHANNEL_MORE = $08
;; <ChannelStatus>'s bit 7 alone: the channel has one byte left, to send with EOI.
;; Also: EOIOUT (D4040)
CHANNEL_TALK_LAST = $80
;; <ChannelStatus> for a channel with more to send.
;; Also: RDYTLK (D4040)
CHANNEL_TALK = $88
;; <ChannelStatus> for a channel both ways, more to send.
;; Also: RNDRDY (D4040)
CHANNEL_RANDOM = CHANNEL_TALK + CHANNEL_LISTEN
;; <ChannelStatus> for a channel both ways whose next byte is the last.
;; Also: RNDEOI (D4040)
CHANNEL_RANDOM_LAST = CHANNEL_TALK_LAST + CHANNEL_LISTEN

; File types, as a directory entry's low bits hold them.

;; File type 1, SEQ.
;; Also: SEQTYP (D4040)
TYPE_SEQUENTIAL = 1
;; File type 2, PRG.
;; Also: PRGTYP (D4040)
TYPE_PROGRAM = 2
;; File type 3, USR.
;; Also: USRTYP (D4040)
TYPE_USER = 3
;; File type 4, REL.
;; Also: RELTYP (D4040)
TYPE_RELATIVE = 4
;; The file type of a direct-access channel, opened on "#".
;; Also: DIRTYP (D4040)
TYPE_DIRECT = 7
;; The type's bits as <ChannelFileType> holds them, bits 1-3, past the drive's.
;; Also: TYPMSK (D4040)
TYPE_MASK = $0E
;; The five letters of the type tables, D, S, P, U and R or L.
;; Also: NTYPES (D4040)
TYPE_COUNT = $0005

; The channels, buffers and tables' sizes, and the command buffer's limits. The listing's CMDIND (30), an index into
; the command buffer, is not used.

;; The eight channels, the length of the tables with an entry per channel: 0-5 for files, then the command channel
;; and the error channel.
;; Also: MXCHNS (D4040)
CHANNEL_COUNT = 8
;; The command channel's channel number, which secondary address 15 writes to.
;; Also: CMDCHN (D4040)
COMMAND_CHANNEL = CHANNEL_COUNT - 2
;; The error channel's channel number, which reading secondary address 15 reaches.
;; Also: ERRCHN (D4040)
MESSAGE_CHANNEL = CHANNEL_COUNT - 1
;; The twelve data buffers.
;; Also: BFCNT (D4040)
BUFFER_COUNT = 12
;; The first BAM buffer's number, 12, after the data buffers; drive 1's is 13.
;; Also: BAMJOB (D4040)
BAM_BUFFER = BUFFER_COUNT
;; The command buffer's pointer's offset in <BufferPositions>, 2 x 14: two bytes for each data buffer and BAM, then
;; the command buffer's.
;; Also: CBPTR (D4040)
COMMAND_BUFFER_SLOT = BAM_BUFFER + BAM_BUFFER + 4
;; The length of the file name tables (<FileNameStart> and the others).
;; Also: MXFILS (D4040)
FILE_NAME_COUNT = 5
;; The longest command, 58 characters, the command buffer's size; in revision 2, which stores up to 59, a longer one
;; is a 32 SYNTAX ERROR. Revision 1 stops storing a command's text at 41 characters, so it cuts a longer one short.
;; Also: CMDLEN (D4040)
COMMAND_LENGTH_MAX = 58
;; The bytes in each row of <ControllerTables>, as many as <SectorsPerTrack> takes.
;; Also: CTBSIZ (D4040)
CONTROLLER_TABLE_SIZE = 7
;; One more than the last track, 35.
;; Also: MAXTRK (D4040)
TRACK_LIMIT = 36

; Secondary addresses, the bus's and the DOS's own.

;; Secondary address 15, the command and error channel.
;; Also: CMDSA (D4040)
COMMAND_SECONDARY = 15
;; The internal secondary address the error channel is entered under: reading 15 is switched to it.
;; Also: ERRSA (D4040)
MESSAGE_SECONDARY = 16
;; The secondary address of the DOS's own read channel (directory and copying).
;; Also: IRSA (D4040)
INTERNAL_READ_SECONDARY = 17
;; The secondary address of the DOS's own write channel.
;; Also: IWSA (D4040)
INTERNAL_WRITE_SECONDARY = 18
;; The highest secondary address in <SecondaryChannels>; higher ones are taken modulo 16.
;; Also: MAXSA (D4040)
LAST_SECONDARY = 18

; The flags in <ChannelFileType>'s top bits.

;; <ChannelFileType>'s flag for a record written past its size.
;; Also: OVRFLO (D4040)
RELATIVE_OVERFLOW = $20
;; <ChannelFileType>'s flag, set once a relative record has been read from and cleared at the next record and by P.
;; Nothing tests it.
;; Also: GETFLG (D4040)
RELATIVE_READING = $40
;; <ChannelFileType>'s flag for a relative file at its last record; for any other file it means the file's end is
;; reached.
;; Also: LRF (D4040)
RELATIVE_LAST_RECORD = $80

; Characters, an opcode, the jobs' headers, the controllers and the disk formats.

;; 13, RETURN, which ends a command and a relative record's data.
;; Also: CR (D4040)
CARRIAGE_RETURN = $0D
;; The BIT absolute opcode, as a byte that skips the next two: the next instruction becomes BIT's operand.
OPCODE_BIT = $2C
;; The bytes of each job's header in <JobHeaders>; the track is at 2 and the sector at 3.
JOB_HEADER_SIZE = 8
;; The offset in a side sector of its data blocks' track-and-sector pairs, after its link, its number, the record size
;; and the links to the six side sectors.
;; Also: SSIOFF (D4040)
SIDE_SECTOR_POINTERS = 4 + Relative::SIDE_SECTOR_COUNT + Relative::SIDE_SECTOR_COUNT
;; <ControllerId> for the 2040's and 4040's controllers (901466-04 writes it).
;; Also: ID2040 (D4040)
CONTROLLER_2040 = $0F
;; <ControllerId> for the controller the listing calls the 2030's, which takes <ControllerTables>' second row.
;; Also: ID2030 (D4040)
CONTROLLER_2030 = $64
;; "A", the format letter of 2040 and 4040 disks, <ControllerTables>' first row's.
;; Also: FM2040 (D4040)
FORMAT_2040 = $41
;; "B", the second row's format letter, for the 2030's controller.
;; Also: FM2030 (D4040)
FORMAT_2030 = $42

; The job codes the controller runs, as <JobQueue> holds them, with the drive in bit 0. The listing's VERERR (7), the
; verify's error result, and CTBAD ($FF) are not used.

;; Job code $80: read the header's block into the buffer.
;; Also: READ (D4040)
JOB_READ = $80
;; Job code $90: write the buffer to its header's block.
;; Also: WRITE (D4040)
JOB_WRITE = $90
;; Job code $A0: compare the header's block with the buffer, after a write.
;; Also: WVERFY (D4040)
JOB_VERIFY = $A0
;; Job code $B0: find the track and read a header there.
;; Also: SEEK (D4040)
JOB_SEEK = $B0
;; Job code $C0: knock the head against track 1's stop to find it.
;; Also: BUMP (D4040)
JOB_BUMP = $C0
;; Job code $D0: run the code in the buffer at once.
;; Also: JUMPC (D4040)
JOB_JUMP = $D0
;; Job code $E0: run the code in the buffer once its track is reached.
;; Also: EXEC (D4040)
JOB_EXECUTE = $E0

; The error messages' numbers, in BCD as the error channel prints them. The listing's OUTRAN ($50) is message 50 by
; another name, and not used.

;; 30 SYNTAX ERROR: the command's form is wrong.
;; Also: BADSYN (D4040)
ERROR_SYNTAX = $30
;; 31 SYNTAX ERROR: no such command.
;; Also: BADCMD (D4040)
ERROR_INVALID_COMMAND = $31
;; 32 SYNTAX ERROR: the command is too long.
;; Also: LONGLN (D4040)
ERROR_LINE_TOO_LONG = $32
;; 33 SYNTAX ERROR: a pattern where a single name is needed.
;; Also: BADFN (D4040)
ERROR_INVALID_NAME = $33
;; 34 SYNTAX ERROR: no file name, or a comma before the colon.
;; Also: NOFILE (D4040)
ERROR_NO_NAME = $34
;; 50 RECORD NOT PRESENT.
;; Also: NOREC (D4040)
ERROR_RECORD_NOT_PRESENT = $50
;; 51 OVERFLOW IN RECORD.
;; Also: RECOVF (D4040)
ERROR_RECORD_OVERFLOW = $51
;; 52 `FILE TOO LARGE`: the side sectors are full.
;; Also: BIGFIL (D4040)
ERROR_FILE_TOO_LARGE = $52
;; 60 `WRITE FILE OPEN`.
;; Also: FILOPN (D4040)
ERROR_FILE_OPEN = $60
;; 61 `FILE NOT OPEN`.
;; Also: FILNOP (D4040)
ERROR_FILE_NOT_OPEN = $61
;; 62 `FILE NOT FOUND`.
;; Also: FLNTFD (D4040)
ERROR_FILE_NOT_FOUND = $62
;; 63 `FILE EXISTS`.
;; Also: FLEXST (D4040)
ERROR_FILE_EXISTS = $63
;; 64 `FILE TYPE MISMATCH`.
;; Also: MISTYP (D4040)
ERROR_FILE_TYPE_MISMATCH = $64
;; 65 NO BLOCK: B-A's block is in use.
;; Also: NOBLK (D4040)
ERROR_NO_BLOCK = $65
;; 66 ILLEGAL TRACK OR SECTOR.
;; Also: BADTS (D4040)
ERROR_ILLEGAL_TRACK_SECTOR = $66
;; Error 67, ILLEGAL TRACK OR SECTOR as for 66, which <Relative::SideSectorError> and the relative files' set-up
;; report when a file's side sectors or chain do not make sense.
ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR = $67
;; 70 NO CHANNEL: no free channel or buffer.
;; Also: NOCHNL (D4040)
ERROR_NO_CHANNEL = $70
;; 71 `DIR ERROR`: the BAM's count and map disagree.
;; Also: DIRERR (D4040)
ERROR_DIRECTORY = $71
;; 72 DISK FULL.
;; Also: DSKFUL (D4040)
ERROR_DISK_FULL = $72
;; 73 `CBM DOS V2`: the start-up message, and the error for writing a disk of another format.
;; Also: CBMV2 (D4040)
ERROR_DOS_VERSION = $73

;; The block availability map: which blocks of each disk are free. Each drive's BAM, the first sector of track 18, is
;; held in a buffer of its own (<Drive0Bam>, <Drive1Bam>); this family reads and writes it, allocates and frees blocks
;; in it and keeps the free counts. Its variables here are the allocation's.
.scope Bam
;; Non-zero to stop a changed disk being initialized on its next use; the start-up's RAM test clears it, and only a
;; memory write sets it.
;; Also: AUTOFG (D4040)
AutoInitializeOff = $10F3
;; The free-block search's limit on the track: its count of sectors, one past the highest (the search tries that
;; sector too, which doesn't exist).
;; Also: LSTSEC (D4040)
LastSector = $433D
.endscope

;; The command channel: the parser that splits a command into names and numbers, and the commands (the file commands,
;; the block and memory commands, the user commands, and the one that formats). Its locations are the parser's and the
;; user commands' table.
.scope Commands
;; The DOS version, 2, which NEW writes in the BAM beside the format's letter.
;; Also: DOSVER (D4040)
DOS_VERSION = 2
;; A pointer to the U commands' jump table, <UserCommandVectors> from the start-up and U0.
;; Also: USRJMP (D4040)
UserVectorsPointer = $00
;; The file name being set up, or the block command's next parameter.
;; Also: F1PTR (D4040)
NameIndex = $81
;; The length of the name being moved from the command buffer.
;; Also: STRSIZ (D4040)
StringLength = $433A
;; The command letter, or the character the parser looks for.
;; Also: CHAR (D4040)
Character = $437B
;; The command's shape as parsed, checked against its pattern in <CommandPatterns>: bit 7 a pattern in the first
;; names, bit 6 more than one first name, bit 5 first names given, bits 3, 2 and 1 the same for the second names, bit 0
;; no second names (bit 4 is never set).
;; Also: IMAGE (D4040)
Structure = $4391
;; The command table's eleven letters.
;; Also: NCMDS (D4040)
COUNT = $000B
;; V's index in the command table, which the error handler checks.
;; Also: VAL (D4040)
VALIDATE = 1
;; The first command that the parser tags with names (R, S and N, indexes 8-10 of the command table); C, index 7, parses
;; itself.
;; Also: PCMD (D4040)
FIRST_PARSED = 8
;; The index of LOAD's pattern, after the commands' in <CommandPatterns>.
;; Also: LDCMD (D4040)
LOAD_STRUCTURE = $000B
;; The six letters of the block commands' table, A, F, R, W, E and P.
;; Also: NBCMDS (D4040)
BLOCK_SUBCOMMAND_COUNT = $0006
.endscope

;; The directory: searching it for file names, listing it as a program and the entries' bookkeeping. Its locations are
;; the search's and the listing's.
.scope Directory
;; <ListingLine>'s starting column for the spacing after a line's block count: 24 for a count below 10, 23 for 10 to 99,
;; and 22 for 100 or more, so the names line up.
;; Also: DIRLEN (D4040)
BLOCK_COUNT_END = 24
;; The listing line's text that is blanked before each entry.
;; Also: NBSIZ (D4040)
LISTING_TEXT_LENGTH = 27
;; Set while the search goes on to the other drive.
;; Also: DRVFLG (D4040)
DriveSearchFlag = $4393
;; Set once every name has been found.
;; Also: FOUND (D4040)
Found = $4395
;; The directory sector being searched.
;; Also: DIRSEC (D4040)
SearchSector = $4396
;; 0 at the directory's last block.
;; Also: LSTBUF (D4040)
LastBlock = $4399
;; The entries left in the directory sector.
;; Also: FILCNT (D4040)
EntriesLeft = $439B
;; The listing line being built, 36 bytes in drive 0's BAM buffer after the BAM's own (from its byte 180).
;; Also: NAMBUF (D4040)
ListingLine = $41B4
;; The length of the listing's last line, `BLOCKS FREE`.
;; Also: MSGLEN (D4040)
BLOCKS_FREE_LENGTH = $000C
.endscope

;; The error channel: the error messages, the message the error channel reads, and the job errors' reporting and
;; recovery. Its constants are the message table's.
.scope Errors
;; Where the words' texts start in the message table, which the copy searches from to expand a word's token.
;; Also: ERRTOK (D4040)
WORDS_OFFSET = $00C4
;; The message table's length, where the search for a message or a word stops.
;; Also: ERREND (D4040)
MESSAGES_LENGTH = $00F9
.endscope

;; The channels and the files on them: OPEN and CLOSE, the channels' buffers, and the sequential and program files'
;; reading and writing. Its locations are OPEN's and the last program's.
.scope Files
;; OPEN's mode W, write.
;; Also: WTMODE (D4040)
MODE_WRITE = 1
;; OPEN's mode A, append.
;; Also: APMODE (D4040)
MODE_APPEND = 2
;; OPEN's mode M, modify (read a file not closed).
;; Also: MDMODE (D4040)
MODE_MODIFY = 3
;; The four letters of the mode table, R, W, A and M. The listing's RDMODE, R's 0, is not used.
;; Also: NMODES (D4040)
MODE_COUNT = $0004
;; The first track of the last program loaded, for LOAD "*".
;; Also: PRGTRK (D4040)
LastProgramTrack = $11
;; OPEN's secondary address, kept while it parses.
;; Also: TEMPSA (D4040)
SavedSecondary = $433B
;; The first sector of the last program loaded.
;; Also: PRGSEC (D4040)
LastProgramSector = $4374
;; OPEN's mode, one of MODE_ (read 0).
;; Also: MODE (D4040)
Mode = $439D
.endscope

;; The idle loop, which the DOS runs when the bus has nothing for it: it runs the command channel's commands and lights
;; each drive's LED while it has a file open or a job running. It has one variable here.
.scope Idle
;; Cleared before each command; nothing reads it.
;; Also: NMIFLG (D4040)
NmiDebounce = $10F2
.endscope

;; The IEEE-488 bus, as a device on it: the ATN interrupt that takes the PET's commands (LISTEN, TALK, UNLISTEN, UNTALK
;; and the secondary addresses), and the three-wire handshake by which the drive receives bytes as a listener and sends
;; them as a talker.
.scope Ieee
;; The bits of a byte sent under ATN that say which kind of command it is: <KIND_LISTEN>, <KIND_TALK> or
;; <KIND_SECONDARY> (bits 5 and 6). Bytes with neither bit, the bus's universal commands, are ignored.
COMMAND_KIND = %01100000
;; LISTEN, $20 plus the device number; $3F is <UNLISTEN>.
KIND_LISTEN = $20
;; TALK, $40 plus the device number; $5F is UNTALK.
KIND_TALK = $40
;; A secondary address, $60 plus the address, with the command in the high four bits: $60 for data,
;; <SECONDARY_CLOSE> or <SECONDARY_OPEN>.
KIND_SECONDARY = $60
;; A secondary address's high four bits for CLOSE.
SECONDARY_CLOSE = $E0
;; A secondary address's high four bits for OPEN: the bytes that follow are the file's name.
SECONDARY_OPEN = $F0
;; The bus's lowest disk device number: the jumpers add 0-7 to it.
FIRST_DEVICE = 8
;; The bus's UNLISTEN command.
;; Also: UNLSN (D4040)
UNLISTEN = $3F
;; The drive's LISTEN command, $20 plus the device number, 8 plus the jumpers.
;; Also: LSNADR (D4040)
ListenAddress = $0C
;; The drive's TALK command, $40 plus the device number.
;; Also: TLKADR (D4040)
TalkAddress = $0D
;; Non-zero while the drive is the one addressed by the last LISTEN or TALK, so the secondary addresses that follow are
;; its own.
;; Also: ADRSED (D4040)
Addressed = $10
.endscope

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

;; The relative files: their side sectors, which list a file's data blocks, and the record arithmetic that finds a
;; record's block and place. Its locations are the arithmetic's and its constants the side sectors' sizes.
.scope Relative
;; The most side sectors a relative file has.
;; Also: NSSL (D4040)
SIDE_SECTOR_COUNT = 6
;; The 120 data blocks one side sector lists.
;; Also: NSSP (D4040)
POINTERS_PER_SIDE_SECTOR = 120
;; Four bytes: the record number times the record size plus the offset, the record's place in the file.
;; Also: RESULT (D4040)
Product = $1E
;; Five bytes the multiplication and division work in.
;; Also: ACCUM (D4040)
Accumulator = $22
.endscope

;; Start-up: the reset, the self-test of the zero page, the ROMs, the controller and the shared RAM, the blinking of the
;; LEDs when it fails, the initialization of the tables and the channels, the controller's table, and the first bumps.
.scope Startup
;; <FreeChannels> at reset: channels 0-5 free, the command and error channels taken.
;; Also: LXINT (D4040)
FREE_CHANNELS = $3F
.endscope

;; The format routine and the stop routine: 6504 code in the DOS's ROM that runs on the controller. <Commands::Format>
;; copies the format routine to buffers 0 to 2 and runs it as an execute job, once per track (<Format::Execute>); the
;; start-up runs <Format::Stop> there as a jump job before it tests the shared RAM. Its code uses the controller's
;; names.
.scope Format
.endscope
