; retrocore: style=strict
; COMMODORE 4040 DOS: THE LOCATIONS AND THE CONSTANTS

;; TODO
;; Also: LRF (D4040)
RELATIVE_LAST_RECORD = $80
;; TODO
;; Also: GETFLG (D4040)
RELATIVE_READING = $40
;; TODO
;; Also: OVRFLO (D4040)
RELATIVE_OVERFLOW = $20
;; TODO
;; Also: SSIOFF (D4040)
SIDE_SECTOR_POINTERS = 4 + Relative::SIDE_SECTOR_COUNT + Relative::SIDE_SECTOR_COUNT
;; TODO
;; Also: MXCHNS (D4040)
CHANNEL_COUNT = 8
;; TODO
;; Also: ID (D4040)
ControllerId = $1000
;; TODO
;; Also: MAXSA (D4040)
LAST_SECONDARY = 18
;; TODO
;; Also: CR (D4040)
CARRIAGE_RETURN = $0D
;; TODO
;; Also: MAXTRK (D4040)
TrackLimit = 36
;; TODO
;; Also: BFCNT (D4040)
BUFFER_COUNT = 12
;; TODO
;; Also: BAMJOB (D4040)
BAM_BUFFER = BUFFER_COUNT
;; TODO
;; Also: BAM0 (D4040)
Drive0Bam = $4100
;; TODO
;; Also: BAM1 (D4040)
Drive1Bam = $4200
;; TODO
;; Also: CBPTR (D4040)
COMMAND_BUFFER_SLOT = BAM_BUFFER + BAM_BUFFER + 4
;; TODO
;; Also: ERRCHN (D4040)
MESSAGE_CHANNEL = CHANNEL_COUNT - 1
;; TODO
;; Also: ERRSA (D4040)
MESSAGE_SECONDARY = 16
;; TODO
;; Also: CMDCHN (D4040)
COMMAND_CHANNEL = CHANNEL_COUNT - 2
;; TODO
;; Also: CMDSA (D4040)
COMMAND_SECONDARY = 15
;; TODO
;; Also: RELTYP (D4040)
TYPE_RELATIVE = 4
;; TODO
;; Also: DIRTYP (D4040)
TYPE_DIRECT = 7
;; TODO
;; Also: SEQTYP (D4040)
TYPE_SEQUENTIAL = 1
;; TODO
;; Also: PRGTYP (D4040)
TYPE_PROGRAM = 2
;; TODO
;; Also: USRTYP (D4040)
TYPE_USER = 3
;; TODO
;; Also: TYPMSK (D4040)
TYPE_MASK = $0E
;; TODO
;; Also: IRSA (D4040)
INTERNAL_READ_SECONDARY = 17
;; TODO
;; Also: IWSA (D4040)
INTERNAL_WRITE_SECONDARY = 18
;; TODO
;; Also: ID2040 (D4040)
CONTROLLER_2040 = $0F
;; TODO
;; Also: ID2030 (D4040)
CONTROLLER_2030 = $64
;; TODO
;; Also: FM2040 (D4040)
FORMAT_2040 = $41
;; TODO
;; Also: FM2030 (D4040)
FORMAT_2030 = $42
;; TODO
;; Also: READ (D4040)
JOB_READ = $80
;; TODO
;; Also: WRITE (D4040)
JOB_WRITE = $90
;; TODO
;; Also: WVERFY (D4040)
JOB_VERIFY = $A0
;; TODO
;; Also: SEEK (D4040)
JOB_SEEK = $B0
;; TODO
;; Also: BUMP (D4040)
JOB_BUMP = $C0
;; TODO
;; Also: JUMPC (D4040)
JOB_JUMP = $D0
;; TODO
;; Also: EXEC (D4040)
JOB_EXECUTE = $E0
;; TODO
;; Also: MXFILS (D4040)
FILE_NAME_COUNT = 5
;; TODO
;; Also: CTBSIZ (D4040)
CONTROLLER_TABLE_SIZE = 7
;; TODO
;; Also: CMDLEN (D4040)
COMMAND_LENGTH_MAX = 58
;; TODO
;; Also: NOTRDY (D4040)
CHANNEL_NOT_READY = $00
;; TODO
;; Also: EOIOUT (D4040)
CHANNEL_TALK_LAST = $80
;; TODO
;; Also: EOISND (D4040)
CHANNEL_MORE = $08
;; TODO
;; Also: RDYTLK (D4040)
CHANNEL_TALK = $88
;; TODO
;; Also: RDYLST (D4040)
CHANNEL_LISTEN = $01
;; TODO
;; Also: RNDRDY (D4040)
CHANNEL_RANDOM = CHANNEL_TALK + CHANNEL_LISTEN
;; TODO
;; Also: RNDEOI (D4040)
CHANNEL_RANDOM_LAST = CHANNEL_TALK_LAST + CHANNEL_LISTEN
;; TODO
;; Also: IEEEDI (D4040)
Riot1PortA = $0200
;; TODO
;; Also: PADD1 (D4040)
Riot1DirectionA = $0201
;; TODO
;; Also: IEEEDO (D4040)
Riot1PortB = $0202
;; TODO
;; Also: PBDD1 (D4040)
Riot1DirectionB = $0203
;; TODO
;; Also: PAD2 (D4040)
Riot2PortA = $0280
;; TODO
;; Also: ATNA (D4040)
IEEE_ATN_ACKNOWLEDGE = 1
;; TODO
;; Also: DACO (D4040)
IEEE_NDAC_OUT = 2
;; TODO
;; Also: RFDO (D4040)
IEEE_NRFD_OUT = 4
;; TODO
;; Also: EOIO (D4040)
IEEE_EOI_OUT = 8
;; TODO
;; Also: DAVO (D4040)
IEEE_DAV_OUT = 16
;; TODO
;; Also: EOII (D4040)
IEEE_EOI_IN = 32
;; TODO
;; Also: DAVI (D4040)
IEEE_DAV_IN = 64
;; TODO
;; Also: ATNI (D4040)
IEEE_ATN_IN = 128
;; TODO
;; Also: PADD2 (D4040)
Riot2DirectionA = $0281
;; TODO
;; Also: PBD2 (D4040)
Riot2PortB = $0282
;; TODO
;; Also: LED1 (D4040)
LED_DRIVE1 = $08
;; TODO
;; Also: LED0 (D4040)
LED_DRIVE0 = $10
;; TODO
;; Also: ERRLED (D4040)
LED_ERROR = 32
;; TODO
;; Also: NDACI (D4040)
IEEE_NDAC_IN = 64
;; TODO
;; Also: NRFDI (D4040)
IEEE_NRFD_IN = 128
;; TODO
;; Also: PBDD2 (D4040)
Riot2DirectionB = $0283
;; TODO
;; Also: ATNND (D4040)
Riot2FallingEdge = $0284
;; TODO
;; Also: ATNPD (D4040)
Riot2RisingEdge = $0285
;; TODO
;; Also: ATNNE (D4040)
Riot2FallingEdgeInterrupt = $0286
;; TODO
;; Also: ATNPE (D4040)
Riot2RisingEdgeInterrupt = $0287
;; TODO
;; Also: JOBS (D4040)
JobQueue = $1003
;; TODO
;; Also: HDRS (D4040)
JobHeaders = $1021
;; TODO
;; Also: NUMSEC (D4040)
SectorsPerTrack = $1099
;; TODO
;; Also: VERNUM (D4040)
FormatType = $109F
;; TODO
;; Also: VNMI (D4040)
NmiVector = $10F0
;; TODO
;; Also: BUFS (D4040)
Buffers = $1100
;; TODO
;; Also: BMPNT (D4040)
BamPointer = $02
;; TODO
;; Also: TEMP (D4040)
;; Also: T0 (D4040)
Temporary = $04
;; TODO
;; Also: IP (D4040)
Pointer = $0A
;; TODO
;; Also: LSNACT (D4040)
Listening = $0E
;; TODO
;; Also: TLKACT (D4040)
Talking = $0F
;; TODO
;; Also: DRVNUM (D4040)
DriveNumber = $12
;; TODO
;; Also: TRACK (D4040)
Track = $13
;; TODO
;; Also: SECTOR (D4040)
Sector = $14
;; TODO
;; Also: LINDX (D4040)
Channel = $15
;; TODO
;; Also: SA (D4040)
SecondaryAddress = $16
;; TODO
;; Also: ORGSA (D4040)
SecondaryCommand = $17
;; TODO
;; Also: DATA (D4040)
DataByte = $18
;; TODO
;; Also: T1 (D4040)
Temporary1 = Temporary + 1
;; TODO
;; Also: T2 (D4040)
Temporary2 = Temporary + 2
;; TODO
;; Also: T3 (D4040)
Temporary3 = Temporary + 3
;; TODO
;; Also: T4 (D4040)
Temporary4 = Temporary + 4
;; TODO
;; Also: R0 (D4040)
Work0 = $19
;; TODO
;; Also: R1 (D4040)
Work1 = $1A
;; TODO
;; Also: R2 (D4040)
Work2 = $1B
;; TODO
;; Also: R3 (D4040)
Work3 = $1C
;; TODO
;; Also: R4 (D4040)
Work4 = $1D
;; TODO
;; Also: DIRBUF (D4040)
BufferPointer = $27
;; TODO
;; Also: BUFTAB (D4040)
BufferPositions = $29
;; TODO
;; Also: CB (D4040)
CommandPointer = BufferPositions + COMMAND_BUFFER_SLOT
;; TODO
;; Also: BUF0 (D4040)
ChannelBuffer = $49
;; TODO
;; Also: BUF1 (D4040)
ChannelSecondBuffer = $51
;; TODO
;; Also: NBKL (D4040)
ChannelBlocks = $59
;; TODO
;; Also: RECL (D4040)
ChannelRecord = $59
;; TODO
;; Also: NBKH (D4040)
ChannelBlocksHigh = $61
;; TODO
;; Also: RECH (D4040)
ChannelRecordHigh = $61
;; TODO
;; Also: NR (D4040)
ChannelNextRecord = $69
;; TODO
;; Also: RS (D4040)
ChannelRecordSize = $71
;; TODO
;; Also: SS (D4040)
ChannelSideSector = $79
;; TODO
;; Also: RECPTR (D4040)
RecordOffset = $82
;; TODO
;; Also: SSNUM (D4040)
SideSectorNumber = $83
;; TODO
;; Also: SSIND (D4040)
SideSectorIndex = $84
;; TODO
;; Also: RELPTR (D4040)
BlockOffset = $85
;; TODO
;; Also: FILENT (D4040)
FileNameEntry = $86
;; TODO
;; Also: FILDAT (D4040)
FileNameDrive = $8B
;; TODO
;; Also: FILTYP (D4040)
ChannelFileType = $90
;; TODO
;; Also: CHNRDY (D4040)
ChannelStatus = $98
;; TODO
;; Also: EOIFLG (D4040)
MoreBytes = $A0
;; TODO
;; Also: JOBNUM (D4040)
JobNumber = $A1
;; TODO
;; Also: LINTAB (D4040)
SecondaryChannels = $A2
;; TODO
;; Also: CHNDAT (D4040)
ChannelByte = $B5
;; TODO
;; Also: LSTCHR (D4040)
ChannelLastByte = $BD
;; TODO
;; Also: TYPE (D4040)
FileType = $C5
;; TODO
;; Also: CMDBUF (D4040)
CommandBuffer = $4300
;; TODO
;; Also: CMD (D4040)
JobCommand = $433C
;; TODO
;; Also: BUFUSE (D4040)
BuffersInUse = $433E
;; TODO
;; Also: DSKID (D4040)
DiskId = $4340
;; TODO
;; Also: SECINC (D4040)
SectorInterleave = $4344
;; TODO
;; Also: ENTFND (D4040)
EntryFound = $4345
;; TODO
;; Also: DIRLST (D4040)
ListingActive = $4346
;; TODO
;; Also: CMDWAT (D4040)
CommandWaiting = $4347
;; TODO
;; Also: LINUSE (D4040)
FreeChannels = $4348
;; TODO
;; Also: LBUSED (D4040)
ActiveBufferSlot = $4349
;; TODO
;; Also: REC (D4040)
RecordSize = $434B
;; TODO
;; Also: TRKSS (D4040)
SideSectorTrack = $434C
;; TODO
;; Also: SECSS (D4040)
SideSectorSector = $434D
;; TODO
;; Also: LSTJOB (D4040)
LastJobs = $434E
;; TODO
;; Also: DIRENT (D4040)
ChannelEntry = $436B
;; TODO
;; Also: ERWORD (D4040)
ErrorFlash = $4373
;; TODO
;; Also: WLINDX (D4040)
WriteChannel = $4375
;; TODO
;; Also: NBTEMP (D4040)
BlockTotal = $4377
;; TODO
;; Also: CMDSIZ (D4040)
CommandLength = $4379
;; TODO
;; Also: CMDNUM (D4040)
CommandNumber = $437A
;; TODO
;; Also: LIMIT (D4040)
StringEnd = $437C
;; TODO
;; Also: F1CNT (D4040)
FirstStreamEnd = $437D
;; TODO
;; Also: F2CNT (D4040)
SecondStreamEnd = $437E
;; TODO
;; Also: F2PTR (D4040)
SecondStreamStart = $437F
;; TODO
;; Also: FILTBL (D4040)
FileNameStart = $4380
;; TODO
;; Also: FILTRK (D4040)
FileNameTrack = $4386
;; TODO
;; Also: FILSEC (D4040)
FileNameSector = $438B
;; TODO
;; Also: PATFLG (D4040)
PatternFlag = $4390
;; TODO
;; Also: DRVCNT (D4040)
DriveSearches = $4392
;; TODO
;; Also: LSTDRV (D4040)
LastDrive = $4394
;; TODO
;; Also: DELSEC (D4040)
FreeEntrySector = $4397
;; TODO
;; Also: DELIND (D4040)
FreeEntryIndex = $4398
;; TODO
;; Also: INDEX (D4040)
EntryOffset = $439A
;; TODO
;; Also: TYPFLG (D4040)
MatchType = $439C
;; TODO
;; Also: JOBRTN (D4040)
JobErrorReturn = $439E
;; TODO
;; Also: ERRBUF (D4040)
ErrorBuffer = $43DC
;; TODO
;; Also: STRUCT (D4040)
PATTERN_ORIGIN = $D2BB
;; TODO
;; Also: NTYPES (D4040)
TYPE_COUNT = $0005
;; TODO
;; Also: BADSYN (D4040)
ERROR_SYNTAX = $30
;; TODO
;; Also: BADCMD (D4040)
ERROR_INVALID_COMMAND = $31
;; TODO
;; Also: LONGLN (D4040)
ERROR_LINE_TOO_LONG = $32
;; TODO
;; Also: BADFN (D4040)
ERROR_INVALID_NAME = $33
;; TODO
;; Also: NOFILE (D4040)
ERROR_NO_NAME = $34
;; TODO
;; Also: NOREC (D4040)
ERROR_RECORD_NOT_PRESENT = $50
;; TODO
;; Also: RECOVF (D4040)
ERROR_RECORD_OVERFLOW = $51
;; TODO
;; Also: BIGFIL (D4040)
ERROR_FILE_TOO_LARGE = $52
;; TODO
;; Also: FILOPN (D4040)
ERROR_FILE_OPEN = $60
;; TODO
;; Also: FILNOP (D4040)
ERROR_FILE_NOT_OPEN = $61
;; TODO
;; Also: FLNTFD (D4040)
ERROR_FILE_NOT_FOUND = $62
;; TODO
;; Also: FLEXST (D4040)
ERROR_FILE_EXISTS = $63
;; TODO
;; Also: MISTYP (D4040)
ERROR_FILE_TYPE_MISMATCH = $64
;; TODO
;; Also: NOBLK (D4040)
ERROR_NO_BLOCK = $65
;; TODO
;; Also: BADTS (D4040)
ERROR_ILLEGAL_TRACK_SECTOR = $66
;; TODO
;; Also: NOCHNL (D4040)
ERROR_NO_CHANNEL = $70
;; TODO
;; Also: DIRERR (D4040)
ERROR_DIRECTORY = $71
;; TODO
;; Also: DSKFUL (D4040)
ERROR_DISK_FULL = $72
;; TODO
;; Also: CBMV2 (D4040)
ERROR_DOS_VERSION = $73
;; TODO the Bam family.
.scope Bam
;; TODO
;; Also: AUTOFG (D4040)
AutoInitializeOff = $10F3
;; TODO
;; Also: LSTSEC (D4040)
LastSector = $433D
.endscope

;; TODO the Commands family.
.scope Commands
;; TODO
;; Also: DOSVER (D4040)
DOS_VERSION = 2
;; TODO
;; Also: USRJMP (D4040)
UserVectorsPointer = $00
;; TODO
;; Also: F1PTR (D4040)
NameIndex = $81
;; TODO
;; Also: STRSIZ (D4040)
StringLength = $433A
;; TODO
;; Also: CHAR (D4040)
Character = $437B
;; TODO
;; Also: IMAGE (D4040)
Structure = $4391
;; TODO
;; Also: NCMDS (D4040)
COUNT = $000B
;; TODO
;; Also: VAL (D4040)
VALIDATE = 1
;; TODO
;; Also: PCMD (D4040)
FIRST_PARSED = 8
;; TODO
;; Also: LDCMD (D4040)
LOAD_STRUCTURE = $000B
;; TODO
;; Also: NBCMDS (D4040)
BLOCK_SUBCOMMAND_COUNT = $0006
.endscope

;; TODO the Directory family.
.scope Directory
;; TODO
;; Also: DIRLEN (D4040)
BLOCK_COUNT_END = 24
;; TODO
;; Also: NBSIZ (D4040)
LISTING_TEXT_LENGTH = 27
;; TODO
;; Also: DRVFLG (D4040)
DriveSearchFlag = $4393
;; TODO
;; Also: FOUND (D4040)
Found = $4395
;; TODO
;; Also: DIRSEC (D4040)
SearchSector = $4396
;; TODO
;; Also: LSTBUF (D4040)
LastBlock = $4399
;; TODO
;; Also: FILCNT (D4040)
EntriesLeft = $439B
;; TODO
;; Also: NAMBUF (D4040)
ListingLine = $41B4
;; TODO
;; Also: MSGLEN (D4040)
BLOCKS_FREE_LENGTH = $000C
.endscope

;; TODO the Errors family.
.scope Errors
;; TODO
;; Also: ERRTOK (D4040)
WORDS_OFFSET = $00C4
;; TODO
;; Also: ERREND (D4040)
MESSAGES_LENGTH = $00F9
.endscope

;; TODO the Files family.
.scope Files
;; TODO
;; Also: APMODE (D4040)
MODE_APPEND = 2
;; TODO
;; Also: MDMODE (D4040)
MODE_MODIFY = 3
;; TODO
;; Also: WTMODE (D4040)
MODE_WRITE = 1
;; TODO
;; Also: PRGTRK (D4040)
LastProgramTrack = $11
;; TODO
;; Also: TEMPSA (D4040)
SavedSecondary = $433B
;; TODO
;; Also: PRGSEC (D4040)
LastProgramSector = $4374
;; TODO
;; Also: MODE (D4040)
Mode = $439D
;; TODO
;; Also: NMODES (D4040)
MODE_COUNT = $0004
.endscope

;; TODO the Idle family.
.scope Idle
;; TODO
;; Also: NMIFLG (D4040)
NmiDebounce = $10F2
.endscope

;; TODO the Ieee family.
.scope Ieee
;; TODO
;; Also: UNLSN (D4040)
UNLISTEN = $3F
;; TODO
;; Also: LSNADR (D4040)
ListenAddress = $0C
;; TODO
;; Also: TLKADR (D4040)
TalkAddress = $0D
;; TODO
;; Also: ADRSED (D4040)
Addressed = $10
.endscope

;; TODO the Jobs family.
.scope Jobs
;; TODO
;; Also: REVCNT (D4040)
Retries = $435C
;; TODO
;; Also: ERRCNT (D4040)
ErrorCounts = $435D
.endscope

;; TODO the Relative family.
.scope Relative
;; TODO
;; Also: NSSL (D4040)
SIDE_SECTOR_COUNT = 6
;; TODO
;; Also: NSSP (D4040)
POINTERS_PER_SIDE_SECTOR = 120
;; TODO
;; Also: RESULT (D4040)
Product = $1E
;; TODO
;; Also: ACCUM (D4040)
Accumulator = $22
.endscope

;; TODO the Startup family.
.scope Startup
;; TODO
;; Also: LXINT (D4040)
FREE_CHANNELS = $3F
.endscope

;; TODO the Format family.
.scope Format
.endscope

