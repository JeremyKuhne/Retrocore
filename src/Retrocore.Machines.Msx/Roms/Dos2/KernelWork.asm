; retrocore: style=strict

;; The variables of MSX-DOS2's kernel, in its own segment of RAM, which is in page 2 while the kernel runs. The memory
;; below them, from <HeapStart> on, is a heap for the drives, handles, environment items and sector buffers.

; The console.

;; The lowest block of the heap, which grows down.
HeapStart = $B064
;; Where <HeapStart> points before there is anything in the heap.
HEAP_TOP = HeapStart - 2
;; The text that shows the cursor again.
CursorOnText = $B066
;; The text that hides the cursor. It comes right before <PrintBuffer>, to be printed with it.
CursorOffText = $B069
;; Characters for the screen, which are printed together.
PrintBuffer = $B06C
;; The lines typed before, a ring of 256 bytes, each ending with a return.
LineRing = $B0D0
;; The line that the device CON is reading.
ConsoleLine = $B1D0
;; Records read ahead for the functions with file control blocks, 1024 bytes, or the path from the item APPEND.
RecordBuffer = $B2D4
;; The error of the first search while the one with APPEND is made.
FirstError = $B400

; Names.

;; A sector of a disk that is checked or formatted.
DiskSector = $B6D4
;; A copy of the <DirectoryEntry> that moves.
MovedEntry = $B8D4
;; The name in a file control block as text.
BlockName = $B8F4
;; An item for <WholePath>: <PATH_SEPARATOR>, a name's text of up to 12 characters, and a 0.
NameText = $B901
;; A name taken from the path of the current directory, of 11 characters.
DirectoryName = $B910
;; A name with wildcards to fill in, of 11 characters.
PatternName = $B91B
;; The name taken from a path last, of 11 characters.
PathName = $B926
;; The whole path of what was found last, after a byte 0. The byte <PATH_END> is after its end.
WholePath = $B932
;; The byte after <WholePath>.
WholePathEnd = $B973
;; What the search functions for file control blocks answer, or the new name for renaming, as text.
SearchAnswer = $B975
;; The error of the functions for blocks, and the address where their transfer ended.
BlockError = $B976
BlockEnd = $B977
;; The <FileInfo> of the search for file control blocks at hand.
SearchInfo = $B99A
;; A <FileInfo> for the kernel's own use.
OwnFileInfo = $B9DA

; Drives and segments.

;; A drive.
.struct DriveUnit
    ;; The slot of its driver.
    SLOT .byte
    ;; The low byte of the address of the driver's first entry, in page 1.
    ENTRIES .byte
    ;; The address of its table of parameters for the driver.
    TABLE .word
    ;; Nothing uses it.
    UNUSED .word
    ;; The drive's number for its driver.
    NUMBER .byte
    ;; Nothing uses it.
    UNUSED2 .byte
    ;; The drive's letter, from 1.
    LETTER .byte
    ;; What is known of the disk: <DISK_UNKNOWN>, <DISK_UNSURE>, or from <DISK_OLD> to <DISK_CHECKED>, which it counts
    ;; down with the time.
    STATE .byte
    ;; The sectors in a cluster, minus 1.
    SECTOR_MASK .byte
    ;; By how many places a cluster is shifted for sectors, plus 1.
    SECTOR_SHIFT .byte
    ;; The first sector of the FAT.
    FIRST_FAT .word
    ;; The number of FATs.
    FAT_COUNT .byte
    ;; The entries in the last sector of the root directory, or 0 for 16.
    LAST_ENTRIES .byte
    ;; The whole sectors of the root directory.
    ROOT_SECTORS .byte
    ;; The sectors of a FAT.
    FAT_SECTORS .byte
    ;; The first sector of the root directory.
    FIRST_ROOT .word
    ;; The first sector of the clusters.
    FIRST_DATA .word
    ;; The number of the last cluster.
    LAST_CLUSTER .word
    ;; Whether deleted files can be brought back, in bit 0: the second FAT then has the clusters as they were.
    UNDELETE .byte
    ;; The disk's number, 4 bytes, or $FF four times.
    VOLUME .res 4
    ;; The media descriptor.
    MEDIA .byte
    ;; The first cluster of the current directory, a number with bit 15 set for the root, or 0 if it must be
    ;; looked for by its path.
    DIRECTORY .word
    ;; The path of the current directory.
    PATH .res 64
.endstruct

;; The place of an entry in a directory.
.struct DirectoryPlace
    ;; The entries in the root directory's last sector, or 0 once they were counted.
    LAST_ENTRIES .byte
    ;; The entries in this sector.
    ENTRIES .byte
    ;; Those left, with the one at hand.
    LEFT .byte
    ;; The sectors left in the cluster, with the one at hand.
    SECTORS .byte
    ;; The sector.
    SECTOR .word
    ;; The next cluster, or a number with bit 15 set if there is none.
    NEXT .word
    ;; The cluster, or a number with bit 15 set in the root directory.
    CLUSTER .word
    ;; The directory's first cluster, or $FFFF for the root.
    DIRECTORY .word
.endstruct

;; A sector buffer.
.struct Buffer
    ;; The next one, or 0.
    NEXT .word
    ;; The drive's letter, or 0 while it is empty.
    DRIVE .byte
    ;; <BUFFER_CHANGED_BIT>, <BUFFER_LAST_FAT_BIT>, <BUFFER_DATA_BIT> and <BUFFER_MARKED_BIT>.
    FLAGS .byte
    ;; The sector.
    SECTOR .word
    ;; The number of its copies on the disk.
    COPIES .byte
    ;; How many sectors each copy is after the one before.
    DISTANCE .byte
    ;; Not used.
    UNUSED .byte
    ;; The address of the <DriveUnit>.
    UNIT .word
    ;; The sector's bytes.
    DATA .res 512
.endstruct

;; For each drive as programs see it, from 1 to 8, the drive it means. The byte before the first is 0, for
;; numbers that are no drive's.
DriveAssignments = $BA1A
;; For each drive from A to H the address of its <DriveUnit>, or 0. The word before the first is 0,
;; for numbers that are no drive's.
DriveUnits = $BA23
;; Drive H's entry of <DriveUnits>, for the RAM disk.
RamDiskEntry = $BA33
;; For each slot two addresses, both 0 without a mapper: that of <Mapper::SEGMENTS> in its entry of <MapperTable>, and
;; that of its map, with a byte for each segment.
SlotSegments = $BA35
;; The capital letter of each of the 256 characters.
CapitalLetters = $BA75
;; Whether the byte printed last is the first of a Kanji, in bit 0.
PrintsKanji = $BB76
;; The number of characters in <PrintBuffer>.
PrintCount = $BB77
;; The place of the device CON in <ConsoleLine>.
ConsolePlace = $BB78

; The rest is what IY points into, from KernelState.

;; Whether the line read is for the device CON, whose output doesn't go through a handle.
LineForDevice = $BB7A
;; Whether typed characters go in before those of the old line.
LineInsertMode = $BB7B
;; The length of an old line that was put into the line, or 0.
RecalledLength = $BB7C
;; The column furthest right that the line reached on the screen.
LineRight = $BB7D
;; 0 until a line was typed, so that there is one before.
HasLines = $BB7F
;; The place in <LineRing> for the next line. IY points here in the whole kernel.
RingEnd = $BB80
KernelState = RingEnd
;; The place in <LineRing> of the line shown.
RingPlace = $BB82
;; The start of the line's text, after its size.
LineText = $BB84
;; The number of characters in the line.
LineCount = $BB86
;; The column where the line starts.
LineColumn = $BB87
;; Which of standard input and output are redirected to files: bit 0 for input, bit 1 for output.
Redirection = $BB89
;; Whether the console's output also goes to the printer, in bit 0.
PrinterEcho = $BB8A
;; The column of the cursor, counted from the program's start.
Column = $BB8B
;; A character that a check found and nobody has read, or 0.
KeyAhead = $BB8D

; File control blocks.

;; The first cluster of the file in <RecordBuffer>.
RecordsFile = $BB8E
;; Its drive, $FF while the buffer has nothing.
RecordsDrive = $BB90
;; The number of records there.
RecordsCount = $BB91
;; The number of the first one, 3 bytes.
RecordsFirst = $BB92
;; The extent in the file control block of a search.
SearchExtent = $BB95
;; The address of the program's <FileBlock>.
BlockPlace = $BB96
;; $FF if the file was found by the environment's item APPEND, else 0.
FoundByAppend = $BB98

; Paths.

;; Whether <WholePath> was too short for the path, $FF if so.
PathTooLong = $BB99
;; The end of <WholePath>.
PathPlace = $BB9A
;; The start of the path's last item.
LastItem = $BB9C
;; The place in the path that is being read.
PathText = $BB9E
;; How to read the path, and what was found in it.
PathFlags = $BBA0
;; What `Capitalize` knows about the characters before.
CharacterFlags = $BBA1

; Clusters and the search of a directory.

;; How many copies the sector that is wanted has: the number of FATs, or 1.
SectorCopies = $BBA2
;; The first cluster that `AllocateClusters` took, $FFFF before.
FirstNewCluster = $BBA3
;; The two bytes of a FAT entry that goes on in the next sector.
SplitEntry = $BBA5
;; The sector with the first of them.
SplitSector = $BBA7
;; <FAT_ENTRY_SPLIT_BIT> and <BUFFERS_MOVED_BIT>.
SectorFlags = $BBA9
;; Whether `AllocateClusters` clears the clusters it takes.
ClearsClusters = $BBAA
;; The cluster of a directory that is moved, which must not be in the path that it goes to.
MovedDirectory = $BBAB
;; The address of the name to look for.
WantedName = $BBAD
;; What to do when a name is found or not.
SearchFlags = $BBAF

; A transfer to or from a file, or of sectors.

;; For a write, the bytes that it goes past the file's old last byte, plus 1, 0 if it doesn't, or $FFFF.
BytesPastEnd = $BBB2
;; The sector at hand.
TransferSector = $BBB4
;; The cluster at hand.
TransferCluster = $BBB6
;; The number of sectors in a cluster.
ClusterSectors = $BBB8
;; The place in the sector where the transfer starts.
SectorOffset = $BBB9
;; The sector at hand in its cluster.
SectorInCluster = $BBBB
;; The number of the cluster at hand in its file.
ClusterIndex = $BBBC
;; The bytes transferred.
BytesDone = $BBBE
;; The bytes left.
BytesLeft = $BBC0
;; The address in memory at hand.
TransferPlace = $BBC2
;; What kind of transfer it is: <TRANSFER_READ_BIT> and the ones after it.
TransferFlags = $BBC4
;; The character that goes to or comes from a handle.
HandleByte = $BBC5
;; A copy of the <DirectoryPlace> of an entry that moves.
MovedPlace = $BBC6
;; The <DirectoryPlace> of the first free entry found.
FreePlace = $BBD2
;; The <DirectoryPlace> of the entry at hand.
EntryPlace = $BBDE

; The rest of the kernel's state.

;; $FF if the driver's call at hand is a write, else 0, for the disk error routine.
DriverWrites = $BBEA
;; The drive that `CheckDisk` was called for.
CheckedDrive = $BBEB
;; Whether the environment's texts come from the kernel's segment, in bit 0.
OwnText = $BBED
;; The first environment item, or 0.
EnvironmentItems = $BBEE
;; The table of the handles of the process at hand, or 0. The tables of its parents follow.
HandleTables = $BBF0
;; The first open file, or 0.
OpenFiles = $BBF2
;; The first device.
Devices = $BBF4
;; The sector buffer used last.
CurrentBuffer = $BBF6
;; The first sector buffer, which is the next to be used for another sector. The one used last is at the end.
Buffers = $BBF8
;; The number of sector buffers.
BufferCount = $BBFA
;; The address of the RAM disk's <DriveUnit>.
RamDiskUnit = $BBFB
;; The code of the last error.
LastError = $BBFD
;; The number of the process at hand.
ProcessNumber = $BBFE
;; Whether a transfer may not go past $FFFF, in bit 0.
ChecksWrap = $BBFF

;; The RAM disk's boot sector.
RamDiskSystem = $BC00
;; The number of the RAM disk's segments, and from two bytes further their numbers and slots.
RamDiskSegments = $BE00
