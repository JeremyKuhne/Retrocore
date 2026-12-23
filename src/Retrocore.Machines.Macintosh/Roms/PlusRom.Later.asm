; retrocore: style=strict
;; The routines and tables of the Macintosh Plus's ROM that its source doesn't have yet
;;
;; Each moves to its own module as the source reaches it.

;; Goes to the first entry of the open files' table.
;; Out: a1 = the table, at <FCBSPtr>, d1 = the entry's place in it
;; Keeps: d0, d2-d7, a0, a2-a7
FirstFileEntry = $403FF2

;; Goes to the next entry of the open files' table.
;; In: a1 = the table, d1 = an entry's place in it, a word
;; Out: d1 = the next one's, carry = set while there is one
;; Keeps: d0, d2-d7, a0-a7
NextFileEntry = $403FFA

;; Opens a file.
OpenFile = $404024

;; Makes a directory.
DirCreate = $4041D6

;; Goes to the next file in a block of a flat volume's directory.
;; In: d0 = the place of a file's entry in the block, a word, a5 = the block
;; Out: d0 = the next one's, carry = set while there can be one
;; Keeps: d1-d5, d7, a0-a7
NextFlatEntry = $40438A

;; Goes to the first entry of the working directories' table, the default directory's.
;; Out: a1 = the table, at <WorkingDirectories>, d1 = the entry's place in it
;; Keeps: d0, d2-d7, a0, a2-a7
FirstDirectoryEntry = $4043A0

;; Goes to the next entry of the working directories' table.
;; In: a1 = the table, d1 = an entry's place in it, a word
;; Out: d1 = the next one's, carry = set while there is one
;; Keeps: d0, d2-d7, a0-a7
NextDirectoryEntry = $4043A8

;; Goes to the first of a volume's working directories.
;; In: a2 = the volume
;; Out: a1 = the table, at <WorkingDirectories>, d1 = the entry's place in it, zero = set when there is one
;; Keeps: d0, d2-d7, a0, a2-a7
FirstVolumeDirectory = $4043B0

;; Goes to the next of a volume's working directories.
;; In: a1 = the table, a2 = the volume, d1 = an entry's place in the table, a word
;; Out: d1 = the next one's, zero = set when there is one
;; Keeps: d0, d2-d7, a0-a7
NextVolumeDirectory = $4043B8

;; Moves a file or a directory to another directory.
CatMove = $404630

;; Changes what the catalog has about a file or a directory.
SetCatInfo = $404908

;; Finds the file or the directory that a call names.
;; In: a0 = the parameter block, a6 = the File Manager's own stack
;; Out: d0 = 0, or an error, zero = set when there is none, d2 = what is left of the name, its length, a2 = the volume,
;;   a5 = what the catalog has about it, a <CatalogRecord>, or a flat volume's directory's block
FindFile = $404990

;; Is a volume the ROM's own, and its disk in a drive?
;; In: a2 = the volume
;; Out: d0 = 0, or <ERROR_EXTERNAL> or <ERROR_VOLUME_OFFLINE>, zero = set when it is
;; Keeps: d1-d7, a0-a7
CheckOnline = $404ABA

;; Gets what the catalog has about a file or a directory.
GetCatInfo = $404AD0

;; Does a volume have the hierarchical file system?
;; In: a2 = the volume
;; Out: zero = set when it has
;; Keeps: d0-d7, a0-a7
IsHierarchical = $404EC6

;; Reads from a file.
ReadFile = $404F18

;; Writes to a file.
WriteFile = $40502A

;; Gets the first block of a flat volume's directory.
;; In: a2 = the volume, a6 = the File Manager's own stack
;; Out: d0 = 0, or an error, zero = set when there is none, d3 = the block's number, a word, a5 = the block
FirstDirectoryBlock = $4050FC

;; Gets the next block of a flat volume's directory, after the one that was got last.
;; In: a2 = the volume, a6 = the File Manager's own stack
;; Out: d0 = 0, or an error, <ERROR_DIRECTORY_FULL> after the last one, zero = set when there is none, d3 = the block's
;;   number, a word, a5 = the block
NextDirectoryBlock = $40510C

;; Gets a block of a flat volume's directory.
;; In: d3 = the block's number, a word, a2 = the volume, a6 = the File Manager's own stack
;; Out: d0 = 0, or an error, zero = set when there is none, a5 = the block
GetDirectoryBlock = $40511C

;; Gets a block of a volume, by way of <VolumeCache>.
;; In: d3 = the block's number, a word, a2 = the volume, a6 = the File Manager's own stack
;; Out: d0 = 0, or an error, zero = set when there is none, a5 = the block
GetVolumeBlock = $40512A

;; Gets the buffer for a block of a volume that is to be written whole, so that it isn't read.
;; In: d3 = the block's number, a word, a2 = the volume, a6 = the File Manager's own stack
;; Out: d0 = 0, or an error, zero = set when there is none, a5 = the buffer
GetVolumeBlockToWrite = $405130

;; Closes a file.
CloseFile = $40514E

;; Writes out what an open file has changed, and closes it when <KeepsOpen> is 0.
;; In: d1 = the file's place in the open files' table, a word, a1 = the table, a2 = the file's volume, a6 = the File
;;   Manager's own stack
;; Out: d0 = 0, or an error, zero = set when there is none
FlushOpenFile = $405168

;; Gets information about an open file.
GetFCBInfo = $4053B2

;; Locks a part of a file, or unlocks it, for a volume on a file server. The ROM does nothing for its own volumes.
LockRange = $405466

;; Looks up an allocation block in a flat volume's map.
;; In: d3 = the block's number, a word, a2 = the volume
;; Out: d5 = its entry in the map, a word: 0 for a free block, 1 for a file's last one, or the file's next, zero = set
;;   for 0
;; Keeps: d0-d4, d6, d7, a0-a7
GetNextAllocationBlock = $40566E

;; Marks the allocation blocks of three extents as used in a volume's bit map.
;; In: a0 = the extents, a2 = the volume, a6 = the File Manager's own stack
;; Out: d0 = 0 when they were, -1 when some weren't, or an error, zero = set for 0
MarkExtents = $405978

;; Counts the free allocation blocks in a volume's bit map, for <MountedVolume::FREE_BLOCKS>.
;; In: a2 = the volume, a6 = the File Manager's own stack
CountFreeBlocks = $4059D2

;; Compares two keys of the extents' file, for the trees' routines.
CompareExtentKeys = $405CDE

;; Finds a file or a directory in a hierarchical volume's catalog.
;; In: d0 = the number of the directory that it is in, d2 = where it was found the last time, or 0, a0 = its name, or 0
;;   for the directory's own entry, a2 = the volume, a6 = the File Manager's own stack
;; Out: d0 = 0, or an error, zero = set when there is none, d2 = where it is, a0 = the record's key, a1 = the record, a
;;   <CatalogRecord>
FindInCatalog = $406238

;; Gives a file or a directory in a hierarchical volume's catalog another name.
;; In: d0 = the number of the directory that it is in, a0 = its name, a1 = the new one, a2 = the volume, a6 = the File
;;   Manager's own stack
;; Out: d0 = 0, or an error, zero = set when there is none
RenameInCatalog = $406462

;; Compares two keys of the catalog's file, for the trees' routines.
CompareCatalogKeys = $40663A

;; Gets a record of a hierarchical volume's extents' or catalog's file by its place.
;; In: d0 = the file's place in the open files' table, d1 = which record, relative to the current one, a6 = the File
;;   Manager's own stack
;; Out: d0 = 0, or <ERROR_NO_RECORD> or another error, zero = set when there is none, a0 = the record's key, a1 = the
;;   record
GetTreeRecord = $406928

;; Opens the tree in a hierarchical volume's extents' or catalog's file.
OpenTree = $406C8A

;; Finds a record of a hierarchical volume's extents' or catalog's file by its key.
;; Out: d0 = 0, or <ERROR_NO_RECORD> or another error, zero = set when there is none
FindTreeRecord = $406D4A

;; Writes the changed blocks of a volume or a file in a cache.
;; In: d0 = the volume's reference number, or the file's place in the open files' table, a word, d1 = <CACHE_FORGET> to
;;   have the cache forget them too, or 0, a1 = the cache, a6 = the File Manager's own stack
;; Out: d0 = 0, or an error, zero = set when there is none
FlushCache = $4076C6

;; Gets a block of a volume or a file, from a cache or the disk, and holds its buffer until <ReleaseCacheBlock>.
;; In: d0 = the volume's reference number, or the file's place in the open files' table, a word, d1 = 0, or bits:
;;   <CACHE_DONT_HOLD_BIT> and those for how to read, d2 = the block, a1 = the cache, a6 = the File Manager's own stack
;; Out: d0 = 0, or an error, zero = set when there is none, a0 = the block
GetCacheBlock = $4077B0

;; Makes a cache.
;; In: d0 = its buffers, d1 = the bytes in each, a6 = a second stack, which it saves registers on
;; Out: d0 = 0, or an error, zero = set when there is none, a1 = the cache
MakeCache = $40799A

;; Notes that a cache's block has to be written.
;; In: a0 = the block
;; Keeps: d0-d7, a0-a7
MarkCacheBlockChanged = $4079F4

;; <MarkCacheBlockChanged> for a block that A5 has.
;; In: a5 = the block
;; Keeps: d0-d7, a0-a7
MarkBlockChanged = $407A02

;; Ends the use of a cache's block.
;; In: d1 = 0, or bits: <CACHE_WRITE>, <CACHE_FORGET>, and one for a changed block, a0 = the block, a6 = the File
;;   Manager's own stack
;; Out: d0 = 0, or an error, a word, zero = set when there is none
;; Keeps: d1-d7, a0-a7
ReleaseCacheBlock = $407A0A

;; Has a cache forget the blocks of a volume, without writing the changed ones.
;; In: a1 = the cache, a2 = the volume
ForgetCache = $407A5C

;; Looks for SCSI disks and starts their drivers.
StartScsiDisks = $407D40

;; The addresses of the traps' routines, packed (see <StartSystem>).
PackedTraps = $407E58

;; Sets up the SCSI Manager, and starts the disks' drivers.
InitScsi = $41FFC0
