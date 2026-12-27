; retrocore: style=strict

;; The variables and buffers of +3DOS, in page 7, from $DB00 to $E601. The programs that call it keep that page free.

; Memory.

;; What was in <Window>, while bytes go through it.
WindowCopy = $DB00

; Questions.

;; The routine that asks what to do about an error, or 0 for none.
AskRoutine = $DB20
;; The keys that the question takes.
AskKeys = $DB22
;; The text of the question, up to <FileBlocks>.
AskText = $DB29

; Files.

;; The <FileBlock>s of files 0 to 15.
FileBlocks = $DBA0
;; A <FileBlock> for a name without an open file.
NameBlock = $DF20
;; Another one, for the old name in <RenameFile>.
OldNameBlock = $DF58
;; The highest record of a file that <NoteFileEnd> has found, and one more, in three bytes.
HighestRecord = $DF90
;; The user area for names without one.
DefaultUser = $DF93
;; The drive for names without one.
DefaultDrive = $DF94
;; $FF when an entry of the directory was changed.
EntryWasChanged = $DF95
;; The attributes that are to be taken away.
ClearedAttributes = $DF96
;; The attributes that are to be set.
SetAttributeBits = $DF97

; The catalog.

;; Where the entries go.
CatalogAddress = $DF98
;; Bit 0 is set if files with the attribute `S` count.
CatalogFilter = $DF9A
;; How many entries there is room for, with the first one.
CatalogSize = $DF9B
;; How many there are.
CatalogCount = $DF9C

;; The routine for each entry of the directory.
EntryRoutine = $DFA0
;; The entry that it gets.
EntryBuffer = $DFA2

; Reading and writing.

;; The page at $C000 for the caller's data.
DataPage = $DFD0
;; The address of the data.
DataAddress = $DFD1

; The cache.

;; The <CacheBuffer>s.
CacheBuffers = $DFE0
;; The first sector's buffer, which is always there.
FirstCacheSector = $E090
;; How many buffers there are in the RAM's pages, and in the next byte the number of the first.
CacheSize = $E290
;; The first buffer that has a sector.
UsedBuffers = $E292
;; The first one that has none.
FreeBuffers = $E294

; Drives.

;; The addresses of the drives' <DriveBlock>s, or 0, from A on.
DriveTable = $E2A0
;; The <DriveBlock> of A.
DriveA = $E2C0
;; The sums of A's directory.
DriveAChecksums = $E2F0
;; The map of A's blocks.
DriveABlockMap = $E300
;; The <DriveBlock> of B.
DriveB = $E32D
;; The sums of B's directory.
DriveBChecksums = $E35D
;; The map of B's blocks.
DriveBBlockMap = $E36D
;; The <DriveBlock> of M.
DriveM = $E39A
;; The map of M's blocks.
DriveMBlockMap = $E3CA
;; The drive whose disk is in unit 0, `A` or `B`.
DiskInUnit0 = $E3EA
;; The routine that asks for the other disk.
ChangeDiskRoutine = $E3EB
;; The routine for a sector that is tried now.
SectorRoutine = $E3ED
;; The specification of drive M's format, as <MakeShortDriveBlock> takes it.
DriveMFormat = $E3EF
;; Its number of tracks: the buffers before M's first one, and M's.
DriveMEnd = $E3F1
;; Its number of reserved tracks: the buffers before M's first one.
DriveMStart = $E3F4

; The disk driver.

;; The controller's command, a <ControllerBlock>.
CommandBlock = $E400
;; The start of the first sector, for its format.
FormatBuffer = $E40F
;; The routine that changes sectors' identifiers, or 0 for none.
EncodeRoutine = $E419
;; Two bytes for each unit, from <HAS_ONE_SIDE> on.
UnitStates = $E420
;; How long the motor takes to run, in tenths of a second.
MotorOnTime = $E428
;; How long the motor goes on, in units of two interrupts, a 25th of a second. The manual says tenths of a second.
MotorOffTime = $E429
;; How long the head goes on after it has written, in hundredths of a millisecond.
WriteOffTime = $E42A
;; How long the head takes to settle, in milliseconds.
SettleTime = $E42B
;; How long a step takes, in milliseconds.
StepTime = $E42C
;; How often a sector is tried.
RetryCount = $E42D
;; The controller's results: their number, and then the bytes.
ResultCount = $E430
;; The first status byte.
ResultStatus0 = $E431
;; The second.
ResultStatus1 = $E432
;; The third.
ResultStatus2 = $E433
;; The track in the sector's identifier.
ResultTrack = $E434
;; The head in it.
ResultHead = $E435
;; The sector's number.
ResultSector = $E436

;; The bytes just below $C000 that go to and from pages above it.
Window = $BFE0
