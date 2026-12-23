; retrocore: style=strict
;; Macintosh Plus and SE ROMs: finding, opening, making and changing files ($403FF2-$404ECD and $405A8C-$40696F)
;;
;; The calls about files and directories by name. <FindFile> finds what a call names, on a hierarchical volume in the
;; catalog and on a flat one in its list of files. An open file is an <OpenFileEntry>; one that is open more than once
;; has an entry for each time, and what they share is kept the same (<ShareFileState>).
;;
;; Many of these routines come in two halves. The first goes to <SystemTable>'s entry for the second, so that a patch
;; can put its own routine in the place of the ROM's.
;;
;; *Inside Macintosh*, Volumes II and IV (INSIDEMAC2, INSIDEMAC4), have the calls. As in <MountVolume>'s source, "the
;; second stack" is the File Manager's own at A6.

;; The result when a file or a directory is locked.
;; Also: fLckdErr (INSIDEMAC4)
ERROR_FILE_LOCKED = -45

;; The result when a file is open, a directory has files, or a working directory's number is for it.
;; Also: fBsyErr (INSIDEMAC4)
ERROR_FILE_BUSY = -47

;; The result when there is a file with the name already.
;; Also: dupFNErr (INSIDEMAC4)
ERROR_SAME_NAME = -48

;; The result when a file is open for writing already, and may be only once.
;; Also: opWrErr (INSIDEMAC4)
ERROR_OPEN_TO_WRITE = -49

;; The result when a program wants to write a locked file.
;; Also: permErr (INSIDEMAC4)
ERROR_NO_PERMISSION = -54

;; The result when a flat volume's file could be put neither under its new name nor back under the old one.
;; Also: fsRnErr (INSIDEMAC4)
ERROR_RENAMING = -59

;; The result for a directory on a flat volume.
;; Also: wrgVolTypErr (INSIDEMAC4)
ERROR_NOT_HIERARCHICAL = -123

;; In <IoParam::PERMISSION>, for only reading the file. 0 is for whatever the file and its volume allow.
;; Also: fsRdPerm (INSIDEMAC4)
OPEN_TO_READ = 1

;; Of <IoParam::PERMISSION>, set when others may write the file at the same time.
OPEN_SHARED_BIT = 2

;; Of <FileParam::ATTRIBUTES>, the bits that tell which of a file's forks are open.
FORK_OPEN_BITS = 1 << FILE_OPEN_BIT | 1 << DATA_FORK_OPEN_BIT | 1 << RESOURCE_FORK_OPEN_BIT

;; What <CheckOpenPermission> has in D3 of <OpenFileEntry::FLAGS>, a word, is that many bits further up.
FLAGS_SHIFT = 8

;; Of <FileFlags>, set for <GetCatInfo>, which tells about directories too and more about a file.
CATALOG_INFO_BIT = 0

;; Of <FileFlags>, set for a call that makes or deletes a directory.
DIRECTORY_CALL_BIT = 1

;; The most characters of a file's or a directory's name.
FILE_NAME_LENGTH = 31

;; The number of the directory that a root directory is in, which isn't there.
ROOT_PARENT = 1

;; The place of the first entry in the open files' table, after the table's size.
FIRST_FILE_ENTRY = 2

;; The bytes of a flat volume's entry before the name's characters, and one to round the length up.
FLAT_ENTRY_BYTES = 52

;; Where in a block of a flat volume's directory no entry can start any more.
FLAT_ENTRIES_END = DISK_BLOCK_BYTES - FLAT_ENTRY_BYTES

;; Goes to the first entry of the open files' table.
;; Out: a1 = the table, at <FCBSPtr>, d1 = the entry's place in it
;; Keeps: d0, d2-d7, a0, a2-a7
.proc FirstFileEntry
    movea.l [FCBSPtr].w,a1
    moveq #FIRST_FILE_ENTRY,d1
    rts
.endproc

;; Goes to the next entry of the open files' table.
;; In: a1 = the table, d1 = an entry's place in it, a word
;; Out: d1 = the next one's, carry = set while there is one
;; Keeps: d0, d2-d7, a0-a7
.proc NextFileEntry
    addi.w #FILE_CONTROL_BYTES,d1
    cmp.w [a1],d1
    rts
.endproc

;; Finds the first entry for a file in the open files' table.
;; In: d2 = the file's number, a2 = its volume
;; Out: zero = set when there is one, d1 = its place, a word, a1 = the table
;; Keeps: d0, d2-d7, a0, a2-a7
.proc FindOpenFile
    bsr FirstFileEntry
    Compare:
    cmp.l [OpenFileEntry::FILE,a1,d1.w],d2
    bne FindNextOpenFile
    cmpa.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    beq FindNextOpenFile::Done
.endproc

;; Finds the next entry for a file, after <FindOpenFile>.
;; In: d1 = an entry's place, a word, a1 = the table, d2 = the file's number, a2 = its volume
;; Out: zero = set when there is one, d1 = its place, a word
;; Keeps: d0, d2-d7, a0-a7
.proc FindNextOpenFile
    bsr NextFileEntry
    bcs FindOpenFile::Compare
    move #0,ccr
    Done:
    rts
.endproc

;; Opens a file's resource fork: the OpenRF trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too, and <IoParam::REFERENCE> the file
.proc OpenResourceFork
    bsr.w StartFileCall
    clr.b [OpensDataFork].w
    bra OpenFile::OpenFork
.endproc

;; Opens a file's data fork, for the Open trap when the name isn't a driver's.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too, and <IoParam::REFERENCE> the file
.proc OpenFile
    move.l [OpenFileVector].w,-[a7]
    rts
    Routine:
    bsr.w StartFileCall
    st [OpensDataFork].w
    OpenFork:
    bsr FirstFileEntry
    NextEntry:
    tst.l [OpenFileEntry::FILE,a1,d1.w]
    beq FoundEntry
    bsr NextFileEntry
    bcs NextEntry
    moveq #ERROR_TOO_MANY_FILES,d0
    Fail:
    clr.w [IoParam::REFERENCE,a0]
    Finish:
    bra.w FinishFileCall
    FoundEntry:
    move.w d1,[IoParam::REFERENCE,a0]
    add.l a1,d1
    bsr.w FindFile
    bne Fail
    move.l a0,-[a7]
    movea.l d1,a0
    moveq #FILE_CONTROL_BYTES / 2 - 1,d0
    Clear:
    clr.w [a0]+
    dbf d0,Clear
    movea.l [a7]+,a0
    bsr.w IsHierarchical
    bne.w OpenFlatFile
    moveq #ERROR_NO_FILE,d0
    cmpi.b #FILE_RECORD,[a5]
    bne Fail
    movea.l d1,a3
    move.l d7,[OpenFileEntry::HINT,a3]
    move.l [FileRecord::FINDER,a5],d0
    move.l d0,[OpenFileEntry::FINDER_TYPE,a3]
    move.l d6,[OpenFileEntry::DIRECTORY,a3]
    moveq #0,d0
    move.w [FileRecord::CLUMP_BLOCKS,a5],d0
    beq VolumeClump
    mulu [MountedVolume::BLOCK_BYTES + 2,a2],d0
    bset #OWN_CLUMP_BIT,[OpenFileEntry::FLAGS,a3]
    bra SetClump
    VolumeClump:
    move.l [MountedVolume::CLUMP_BYTES,a2],d0
    bclr #OWN_CLUMP_BIT,[OpenFileEntry::FLAGS,a3]
    SetClump:
    move.l d0,[OpenFileEntry::CLUMP_BYTES,a3]
    movem.l a0-a1,-[a7]
    moveq #EXTENTS_BYTES,d0
    lea [FileRecord::EXTENTS,a5],a0
    tst.b [OpensDataFork].w
    bne CopyExtents
    lea [FileRecord::RESOURCE_EXTENTS,a5],a0
    CopyExtents:
    lea [OpenFileEntry::EXTENTS,a3],a1
    Trap BlockMove
    moveq #0,d0
    move.w d2,d0
    movea.l a4,a0
    lea [OpenFileEntry::NAME,a3],a1
    move.b d0,[a1]+
    Trap BlockMove
    movem.l [a7]+,a0-a1
    clr.w d7

    ; D3 is the entry's flags in the high byte. A locked file's bit becomes both <FILE_LOCKED_BIT> and <WRITABLE_BIT>,
    ; for <CheckOpenPermission>.
    move.w [FileRecord::FLAGS,a5],d3
    andi.w #1 << FLAGS_SHIFT,d3
    beq GetForks
    bset #FLAGS_SHIFT + FILE_LOCKED_BIT,d3

    ; The file's number, and the data fork's first block, end and space, or the resource fork's, which follow.
    GetForks:
    lea [FileRecord::FILE,a5],a5
    move.l [a5]+,d2
    move.w [a5]+,d4
    move.l [a5]+,d5
    move.l [a5]+,d6
    tst.b [OpensDataFork].w
    bne CheckPermission
    bset #FLAGS_SHIFT + RESOURCE_FORK_BIT,d3
    move.w [a5]+,d4
    move.l [a5]+,d5
    move.l [a5]+,d6
    CheckPermission:
    bsr CheckOpenPermission
    beq FillEntry
    moveq #FILE_CONTROL_BYTES / 2 - 1,d1
    ClearAgain:
    clr.w [a3]+
    dbf d1,ClearAgain
    bra.w Finish

    ;; Fills the entry of a file that may be opened, for flat volumes too.
    FillEntry:
    move.l d2,[a3]+
    move.w d3,[a3]+
    move.w d4,[a3]+
    move.l d5,[a3]+
    move.l d6,[a3]+
    clr.l [a3]+
    move.l a2,[a3]+
    movea.l [IoParam::MISCELLANEOUS,a0],a4
    move.l a4,d0
    beq SetBuffer

    ; The program's own buffer starts with the last 10 bytes of a <CacheBuffer>. It is free.
    clr.l [a4]+
    clr.l [a4]+
    clr.w [a4]
    bset #BUFFER_FREE_BIT,[a4]
    addq.w #2,a4
    SetBuffer:
    move.l a4,[a3]+
    move.w d7,[a3]+
    addq.l #4,a3 ; over the bytes to grow by
    clr.l [a3]+
    bset #7,[Task::TYPE + 1,a2] ; nothing in the ROM reads this bit
    move.w [IoParam::REFERENCE,a0],d4

    ; When the file was open already, takes what may have changed since it was written out from an entry of the same
    ; fork. But the ROM compares with D3's low byte, which has the version and not the flags, so it takes the first
    ; entry of a data fork, whichever fork this is.
    bsr.w FindOpenFile
    NextEntryOfFile:
    cmp.w d1,d4
    beq Skip
    move.b [OpenFileEntry::FLAGS,a1,d1.w],d5
    move.b d5,d6
    eor.b d3,d6
    lsr.b #RESOURCE_FORK_BIT + 1,d6
    bcc Share
    Skip:
    bsr.w FindNextOpenFile
    beq NextEntryOfFile
    bra Good
    Share:
    jsr [ShareFileState,pc]
    move.b d5,[OpenFileEntry::FLAGS,a1,d1.w]
    Good:
    moveq #0,d0
    bra.w FinishFileCall
.endproc

;; Checks whether a file may be opened as the program wants.
;; In: d2 = the file's number, d3 = its entry's flags in the high byte, a word, with <WRITABLE_BIT> set when the file is
;;   locked, a0 = the parameter block, a2 = the volume
;; Out: d0 = 0, or an error, zero = set when there is none, d3 = the flags, with <WRITABLE_BIT> and <SHARED_BIT> as they
;;   are to be. For <ERROR_OPEN_TO_WRITE>, <IoParam::REFERENCE> has the entry that can write
;; Keeps: d2, d4-d7, a0, a2-a7
.proc CheckOpenPermission
    move.l [CheckOpenPermissionVector].w,-[a7]
    rts
    Routine:
    cmpi.b #OPEN_TO_READ,[IoParam::PERMISSION,a0]
    beq ToRead
    bset #FLAGS_SHIFT + WRITABLE_BIT,d3
    beq Unlocked
    tst.b [IoParam::PERMISSION,a0]
    beq ToRead
    clr.w [IoParam::REFERENCE,a0]
    moveq #ERROR_NO_PERMISSION,d0
    bra Return
    Unlocked:
    btst #OPEN_SHARED_BIT,[IoParam::PERMISSION,a0]
    beq ToWrite
    bset #FLAGS_SHIFT + SHARED_BIT,d3
    ToWrite:
    bra FindWriters
    ToRead:
    bclr #FLAGS_SHIFT + WRITABLE_BIT,d3
    moveq #0,d0
    Return:
    rts

    ; Looks for an entry of the same fork that can write. It doesn't matter when both are shared.
    FindWriters:
    bsr.w FindOpenFile
    CheckWriter:
    bne Allowed
    move.w [OpenFileEntry::FLAGS,a1,d1.w],d0
    eor.w d3,d0
    andi.w #(1 << WRITABLE_BIT | 1 << RESOURCE_FORK_BIT) << FLAGS_SHIFT,d0
    bne NextWriter
    btst #FLAGS_SHIFT + SHARED_BIT,d3
    beq OpenAlready
    btst #SHARED_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq OpenAlready
    NextWriter:
    bsr.w FindNextOpenFile
    bra CheckWriter
    OpenAlready:
    move.w d1,[IoParam::REFERENCE,a0]
    moveq #ERROR_OPEN_TO_WRITE,d0
    bra Done
    Allowed:
    moveq #0,d0
    Done:
    rts
.endproc

;; Makes a directory: the DirCreate call.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too, and <IoParam::DIRECTORY> the directory's number
.proc DirCreate
    bsr.w StartFileCall
    bset #DIRECTORY_CALL_BIT,[FileFlags].w
    bra CreateFile::Create
.endproc

;; Makes an empty file: the Create trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc CreateFile
    bsr.w StartFileCall
    bclr #DIRECTORY_CALL_BIT,[FileFlags].w
    Create:
    bsr.w FindFile
    bne NotFound
    moveq #ERROR_SAME_NAME,d0
    bra Finish
    NotFound:
    cmpi.w #ERROR_NO_FILE,d0
    bne Finish
    .if SE_ROM
    bsr.w CheckVolumeWritable
    bne Finish
    .endif
    bsr.w IsHierarchical
    beq CreateInCatalog
    btst #DIRECTORY_CALL_BIT,[FileFlags].w
    beq.w CreateFlatFile
    moveq #ERROR_NOT_HIERARCHICAL,d0
    bra Finish

    ; D1 is the file's version in the high word, and the record's kind.
    CreateInCatalog:
    move.b [IoParam::FILE_VERSION,a0],d1
    swap d1
    move.b #FILE_RECORD,d1
    btst #DIRECTORY_CALL_BIT,[FileFlags].w
    beq Add
    move.b #DIRECTORY_RECORD,d1
    Add:
    move.l a0,-[a6]
    bsr PushName
    move.w d2,-[a6]
    move.l d6,d0
    jsr [AddToCatalog,pc]
    move.w [a6]+,d2
    bsr PopName
    movea.l [a6]+,a0
    tst.w d0
    beq Added
    cmpi.w #ERROR_NOT_IN_CATALOG,d0 ; the directory that it was to be in
    bne Finish
    moveq #ERROR_NO_DIRECTORY,d0
    bra Finish
    Added:
    btst #DIRECTORY_CALL_BIT,[FileFlags].w
    beq Good
    move.l d1,[IoParam::DIRECTORY,a0]
    Good:
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Puts a name on the second stack, with its length before it, for the catalog's routines.
;; In: a4 = the name's characters, d2 = how many, a word, a6 = the second stack
;; Out: a0 = the name there, or 0 without characters, d2 = for <PopName>, a word, which is 0 without characters
;; Keeps: d0, d1, d3-d7, a1-a5, a7
.proc PushName
    movem.l d0/a1,-[a7]
    suba.l a0,a0
    tst.w d2
    beq Done
    movea.w d2,a0
    addq.w #1,d2
    bclr #0,d2
    suba.w d2,a6
    move.w d2,-[a7]
    move.w a0,d2
    movea.l a4,a0
    movea.l a6,a1
    moveq #0,d0
    move.w d2,d0
    Trap BlockMove
    move.w d2,-[a6]
    move.w [a7]+,d2
    movea.l a6,a0
    addq.l #1,a0
    Done:
    movem.l [a7]+,d0/a1
    rts
.endproc

;; Takes the name off the second stack that <PushName> put there.
;; In: d2 = as <PushName> left it, a6 = the second stack
;; Out: d2 = the name's length, a word
;; Keeps: d0, d1, d3-d7, a0-a5, a7
.proc PopName
    tst.w d2
    beq Done
    move.w [a6]+,-[a7]
    adda.w d2,a6
    move.w [a7]+,d2
    Done:
    rts
.endproc

;; Opens a flat volume's file, for <OpenFile>, which it goes back into.
;; In: d1 = the free entry's address, a0 = the parameter block, a2 = the volume, a5 = the file, a <FlatEntry>
.proc OpenFlatFile
    movea.l d1,a3
    move.w [ListBlock].w,d7
    move.w [a5],d3
    andi.w #1 << FLAGS_SHIFT | $FF,d3
    btst #FLAGS_SHIFT + WRITABLE_BIT,d3
    beq SetClump
    bset #FLAGS_SHIFT + FILE_LOCKED_BIT,d3
    SetClump:
    move.l [MountedVolume::CLUMP_BYTES,a2],[OpenFileEntry::CLUMP_BYTES,a3]
    lea [FlatEntry::FILE,a5],a5
    move.l [a5]+,d2
    move.w [a5]+,d4
    move.l [a5]+,d5
    move.l [a5]+,d6
    tst.b [OpensDataFork].w
    bne CheckPermission
    bset #FLAGS_SHIFT + RESOURCE_FORK_BIT,d3
    move.w [a5]+,d4
    move.l [a5]+,d5
    move.l [a5]+,d6
    CheckPermission:
    bsr.w CheckOpenPermission
    bne Finish
    bra.w OpenFile::FillEntry

    ; Nothing gets here.
    clr.w [IoParam::REFERENCE,a0]
    Finish:
    bra.w FinishFileCall
.endproc

;; Makes a file on a flat volume, for <CreateFile>.
;; In: d2 = the name's length, a word, a0 = the parameter block, a2 = the volume, a4 = the name's characters
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc CreateFlatFile
    tst.w d2
    beq BadName
    move.w d2,d0
    CheckCharacter:
    subq.w #1,d0
    blt NameGood
    cmpi.b #':',[0,a4,d0.w]
    bne CheckCharacter
    BadName:
    moveq #ERROR_BAD_NAME,d0
    Finish:
    bra.w FinishFileCall
    NameGood:
    .if SE_ROM = 0
    bsr.w CheckVolumeWritable
    bne Finish
    .endif
    bsr FindListRoom
    bne Finish
    move.w d5,d0
    movea.l a5,a1
    Clear:
    clr.w [a1]+
    subq.w #2,d0
    bhi Clear
    bset #7,[a5]
    move.b [IoParam::FILE_VERSION,a0],[FlatEntry::VERSION,a5]
    move.l [MountedVolume::NEXT_NUMBER,a2],[FlatEntry::FILE,a5]
    addq.l #1,[MountedVolume::NEXT_NUMBER,a2]
    lea [FlatEntry::CREATED,a5],a5

    ; When it was made and when it was last changed are the same.
    move.l [Time].w,[a5]
    move.l [a5]+,[a5]+
    move.b d2,[a5]+
    beq Added
    CopyName:
    move.b [a4]+,[a5]+
    subq.b #1,d2
    bhi CopyName
    Added:
    bsr.w MarkVolumeChanged
    addq.w #1,[MountedVolume::ROOT_FILES,a2]
    bsr FlushVolumeCatalog
    moveq #0,d0
    bra Finish
.endproc

;; Has <FlushCache> write the changed blocks of a volume's directory, or its catalog, in <CatalogCache>.
;; In: a2 = the volume, a6 = the second stack
;; Out: d0 = 0, zero = set, a1 = the cache, d1 = 0
;; Keeps: d2-d7, a0, a2-a5, a7
.proc FlushVolumeCatalog
    move.w [MountedVolume::NUMBER,a2],d0
    movea.l [CatalogCache].w,a1
    moveq #0,d1
    jmp [FlushCache,pc]
.endproc

;; Finds room for a file in a flat volume's directory, and has the block written.
;; In: d2 = the name's length, a word, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, <ERROR_DIRECTORY_FULL> when there is none, zero = set when there is, a5 = the room, d5 =
;;   the bytes that the entry takes, a word, a3 = the return address
;; Keeps: d1, d2, d7, a0, a1, a4, a6
.proc FindListRoom
    movea.l [a7]+,a3
    moveq #FLAT_ENTRY_BYTES,d5
    add.w d2,d5
    bclr #0,d5
    bsr.w FirstDirectoryBlock
    bra CheckBlock
    NextListBlock:
    bsr.w NextDirectoryBlock
    CheckBlock:
    bne Return
    moveq #0,d0
    CheckEntry:
    tst.b [0,a5,d0.w]
    beq EntriesEnd
    bsr NextFlatEntry
    bcs CheckEntry
    EntriesEnd:
    move.w d0,d4
    add.w d5,d4
    cmpi.w #DISK_BLOCK_BYTES,d4
    bcc NextListBlock
    jsr [MarkBlockChanged,pc]
    lea [0,a5,d0.w],a5
    clr.l [MountedVolume::LISTED_INDEX,a2] ; and <MountedVolume::LISTED_BLOCK>
    moveq #0,d0
    Return:
    jmp [a3]
.endproc

;; Goes to the next file in a block of a flat volume's directory.
;; In: d0 = the place of a file's entry in the block, a word, a5 = the block
;; Out: d0 = the next one's, carry = set while there can be one, d6 = the length of the first one's name
;; Keeps: d1-d5, d7, a0-a7
.proc NextFlatEntry
    moveq #0,d6
    move.b [FlatEntry::NAME,a5,d0.w],d6
    add.w d6,d0
    addi.w #FLAT_ENTRY_BYTES,d0
    bclr #0,d0
    cmpi.w #FLAT_ENTRIES_END,d0
    rts
.endproc

;; Goes to the first entry of the working directories' table, the default directory's.
;; Out: a1 = the table, at <WorkingDirectories>, d1 = the entry's place in it
;; Keeps: d0, d2-d7, a0, a2-a7
.proc FirstDirectoryEntry
    movea.l [WorkingDirectories].w,a1
    moveq #DEFAULT_DIRECTORY,d1
    rts
.endproc

;; Goes to the next entry of the working directories' table.
;; In: a1 = the table, d1 = an entry's place in it, a word
;; Out: d1 = the next one's, carry = set while there is one
;; Keeps: d0, d2-d7, a0-a7
.proc NextDirectoryEntry
    addi.w #DIRECTORY_ENTRY_BYTES,d1
    cmp.w [a1],d1
    rts
.endproc

;; Goes to the first of a volume's working directories.
;; In: a2 = the volume
;; Out: a1 = the table, at <WorkingDirectories>, d1 = the entry's place in it, zero = set when there is one
;; Keeps: d0, d2-d7, a0, a2-a7
.proc FirstVolumeDirectory
    bsr FirstDirectoryEntry
    Compare:
    cmpa.l [WorkingDirectory::VOLUME,a1,d1.w],a2
    beq NextVolumeDirectory::Done
.endproc

;; Goes to the next of a volume's working directories.
;; In: a1 = the table, a2 = the volume, d1 = an entry's place in the table, a word
;; Out: d1 = the next one's, zero = set when there is one
;; Keeps: d0, d2-d7, a0-a7
.proc NextVolumeDirectory
    bsr NextDirectoryEntry
    bcs FirstVolumeDirectory::Compare
    move #0,ccr
    Done:
    rts
.endproc

;; Is there no working directory's number for a directory?
;; In: a0 = the parameter block, a2 = the volume, a5 = the directory, a <DirectoryRecord>
;; Out: d0 = 0, or <ERROR_FILE_BUSY>, with the place of the working directory's entry in <IoParam::REFERENCE>,
;;   zero = set when there is none
;; Keeps: d2-d7, a0-a7
.proc CheckDirectoryUnused
    movem.l d2/a1,-[a7]
    move.l [DirectoryRecord::DIRECTORY,a5],d2
    bsr FirstVolumeDirectory
    Check:
    bne Unused
    cmp.l [WorkingDirectory::DIRECTORY,a1,d1.w],d2
    beq Used
    bsr NextVolumeDirectory
    bra Check
    Unused:
    moveq #0,d0
    Return:
    movem.l [a7]+,d2/a1
    rts
    Used:
    move.w d1,[IoParam::REFERENCE,a0]
    moveq #ERROR_FILE_BUSY,d0
    bra Return
.endproc

;; Is a file open nowhere?
;; In: a0 = the parameter block, a2 = the volume, a5 = the file, a <FileRecord>, or a <FlatEntry> on a flat volume
;; Out: d0 = 0, or <ERROR_FILE_BUSY>, with the open file in <IoParam::REFERENCE>, zero = set when it is closed, d2 = its
;;   number
;; Keeps: d3-d7, a0-a7
.proc CheckFileClosed
    move.l a1,-[a7]
    move.l [FileRecord::FILE,a5],d2
    bsr.w IsHierarchical
    beq FindFirst
    move.l [FlatEntry::FILE,a5],d2
    FindFirst:
    bsr.w FindOpenFile
    beq Open
    moveq #0,d0
    Return:
    movea.l [a7]+,a1
    rts
    Open:
    move.w d1,[IoParam::REFERENCE,a0]
    moveq #ERROR_FILE_BUSY,d0
    bra Return
.endproc

;; Deletes a file, or an empty directory: the Delete trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc DeleteFile
    bsr.w StartFileCall
    bsr.w FindFileToChange
    bsr.w IsHierarchical
    bne.w DeleteFlatFile
    moveq #ERROR_FILE_LOCKED,d0
    btst #LOCKED_FILE_BIT,[FileRecord::FLAGS,a5]
    bne Finish
    bclr #DIRECTORY_CALL_BIT,[FileFlags].w
    cmpi.b #DIRECTORY_RECORD,[a5]
    bne NotDirectory
    bset #DIRECTORY_CALL_BIT,[FileFlags].w
    bsr CheckDirectoryUnused
    bra Checked
    NotDirectory:
    cmpi.b #FILE_RECORD,[a5]
    bne Delete
    move.l d2,-[a6]
    bsr CheckFileClosed
    move.l [a6]+,d2
    tst.w d0
    Checked:
    bne Finish
    Delete:
    bsr.w PushName
    move.l d2,-[a6]
    move.l d7,d2
    cmpi.b #FILE_RECORD,[a5]
    bne Remove

    ; Forgets a file's blocks in the cache, and frees them on the volume.
    move.l [FileRecord::FILE,a5],d0
    jsr [ForgetFile,pc]
    move.l d6,d0
    jsr [FreeFileExtents,pc]
    bne Finish
    Remove:
    move.l d6,d0
    jsr [RemoveFromCatalog,pc]
    move.l [a6]+,d2
    bsr.w PopName
    cmpi.w #ERROR_NOT_EMPTY,d0
    bne Finish
    moveq #ERROR_FILE_BUSY,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Gives a file, a directory or a volume another name: the Rename trap. The new name is in <IoParam::MISCELLANEOUS>.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc RenameFile
    bsr.w StartFileCall
    move.l [IoParam::MISCELLANEOUS,a0],d2
    bsr.w SplitVolumeName
    bne.w NoVolume

    ; A new name with nothing after a volume's is one for a volume.
    tst.w d2
    beq.w RenameVolume
    movea.l a2,a1
    move.w d3,d7
    movem.l d2/a4,[NewName].w
    bsr.w FindCallVolume
    bne Fail
    cmpa.l a1,a2
    beq SameVolume
    tst.w d7
    beq SameVolume
    BadName:
    moveq #ERROR_BAD_NAME,d0
    Fail:
    cmpi.w #ERROR_SAME_RECORD,d0
    bne Finish
    moveq #ERROR_SAME_NAME,d0
    Finish:
    bra.w FinishFileCall
    SameVolume:
    bsr.w CheckVolumeWritable
    bne Fail
    bsr.w IsHierarchical
    bne.w RenameFlatFile
    bsr.w FindFile
    bne Fail
    moveq #ERROR_FILE_LOCKED,d0
    btst #LOCKED_FILE_BIT,[FileRecord::FLAGS,a5]
    bne Fail

    ; Keeps where the file is, and looks for the new name.
    move.l d6,d4
    move.l d7,d5
    movem.l d2/d4-d5/a4,-[a6]
    move.l [IoParam::NAME,a0],-[a6]
    move.l [IoParam::MISCELLANEOUS,a0],d2
    move.l d2,[IoParam::NAME,a0]
    bsr.w FindFile
    movem.l d2/a4,[NewName].w
    move.l [a6]+,[IoParam::NAME,a0]
    movem.l [a6]+,d2/d4-d5/a4
    tst.w d0
    bne CheckMissing

    ; There is one: that is all right if it is the file itself, whose name can change in its capitals.
    move.l a0,-[a7]
    movem.l d2/a4,-[a6]
    move.w d2,d0
    movea.l a4,a0
    swap d0
    movem.l [NewName].w,d2/a4
    move.w d2,d0
    movea.l a4,a1
    Trap CmpString
    movem.l [a6]+,d2/a4
    movea.l [a7]+,a0
    bne Exists
    cmp.l d4,d6
    beq Rename
    Exists:
    moveq #ERROR_SAME_NAME,d0
    CheckMissing:
    cmpi.w #ERROR_NO_FILE,d0
    bne Fail
    cmp.l d4,d6
    bne.w BadName

    ; Both names go on the second stack, with what <PopName> needs for each above them.
    Rename:
    bsr.w PushName
    move.l d2,-[a7]
    movea.l a0,a1
    movem.l [NewName].w,d2/a4
    bsr.w PushName
    move.l [a7]+,-[a6]
    move.l d2,-[a6]
    exg a0,a1
    move.l d4,d0
    move.l d5,d2
    jsr [RenameInCatalog,pc]
    move.l d2,d7
    tst.w d0
    bne Renamed

    ; The root directory's name is the volume's too. It is in <ROOT_PARENT> under its name, and in itself without one.
    cmpi.l #ROOT_PARENT,d4
    beq RenamedRoot
    cmpi.l #ROOT_DIRECTORY,d4
    bne Renamed
    tst.l [4,a6]
    bgt Renamed
    RenamedRoot:
    bsr.w SetVolumeName
    moveq #0,d0
    moveq #ROOT_PARENT,d6
    Renamed:
    move.l [a6]+,d2
    move.l [a6]+,-[a7]
    bsr.w PopName
    move.l [a7]+,d2
    bsr.w PopName
    tst.w d0
    bne.w Fail
    cmpi.l #ROOT_PARENT,d6
    beq.w Fail

    ; Puts the new name, and where it is in the catalog, in the entries of the open file.
    movem.l [NewName].w,d2/a4
    bsr.w PushName
    move.l d2,-[a6]
    move.l d6,d0
    move.l d7,d2
    jsr [FindInCatalog,pc]
    move.l [a6]+,d2
    bsr.w PopName
    tst.w d0
    bne.w Fail
    move.b d2,d3
    movea.l a1,a5
    movea.l a4,a0
    move.l [FileRecord::FILE,a5],d2
    bsr.w FindOpenFile
    bne.w Fail
    NextOpen:
    move.l d7,[OpenFileEntry::HINT,a1,d1.w]
    lea [OpenFileEntry::NAME,a1,d1.w],a1
    move.b d3,[a1]+
    moveq #0,d0
    move.b d3,d0
    Trap BlockMove
    movea.l [FCBSPtr].w,a1
    bsr.w FindNextOpenFile
    beq NextOpen
    .if SE_ROM
    NotHierarchical:
    .endif
    moveq #0,d0
    ToFail:
    bra.w Fail
    NoVolume:
    cmpi.w #ERROR_NO_VOLUME,d0
    bne ToFail
    tst.w d2 ; something follows a volume's name that nothing has
    bne.w BadName

    ; The new name has to have a volume's. Whether the old one is only that isn't looked at.
    RenameVolume:
    tst.w d3
    beq ToFail
    bsr.w FindCallVolume
    bne ToFail
    bsr.w CheckVolumeWritable
    bne ToFail
    .if SE_ROM
    cmpi.w #HIERARCHICAL_VOLUME,[MountedVolume::KIND,a2]
    beq Check
    .endif
    tst.w [MountedVolume::DRIVE,a2]
    beq ToFail
    .if SE_ROM
    bra SetName
    Check:
    bsr.w CheckOnline
    bne ToFail
    SetName:
    .endif
    movea.l [IoParam::MISCELLANEOUS,a0],a1
    bsr.w SetVolumeName
    bsr.w IsHierarchical
    .if SE_ROM
    bne NotHierarchical
    .else
    bne.w Fail
    .endif

    ; The root directory's record is found under its own number and no name.
    moveq #0,d2
    moveq #ROOT_DIRECTORY,d0
    movea.l d2,a0
    lea [MountedVolume::NAME,a2],a1
    jsr [RenameInCatalog,pc]
    bra.w Fail
.endproc

;; Moves a file or a directory to another directory of the volume, in the catalog only: the CatMove call, with a
;; <MoveParam>.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc CatMove
    bsr.w StartFileCall
    move.l [IoParam::NAME,a0],-[a6]
    move.l [MoveParam::NEW_NAME,a0],[IoParam::NAME,a0]
    bsr.w FindCallVolume
    move.l [a6]+,[IoParam::NAME,a0]
    movea.l a2,a1
    move.w d3,d7
    bsr.w FindCallVolume
    bne Finish
    cmpa.l a1,a2
    beq SameVolume
    tst.w d7
    beq SameVolume
    BadName:
    moveq #ERROR_BAD_NAME,d0
    Finish:
    bra.w FinishFileCall
    SameVolume:
    bsr.w CheckVolumeWritable
    bne Finish
    bsr.w CheckOnline
    bne Finish
    moveq #ERROR_PARAMETERS,d0
    bsr.w IsHierarchical
    bne Finish
    bsr.w FindFile
    bne Finish
    moveq #0,d3
    cmpi.b #FILE_RECORD,[a5]
    bne FindTarget
    move.l [FileRecord::FILE,a5],d3

    ; Looks for the directory as if the call named it, and then puts the call's own name back.
    FindTarget:
    move.l d6,d4
    move.l d7,d5
    movem.l d2/a4,[NewName].w
    move.l [IoParam::NAME,a0],-[a6]
    move.l [IoParam::DIRECTORY,a0],-[a6]
    move.l [MoveParam::NEW_NAME,a0],[IoParam::NAME,a0]
    move.l [MoveParam::NEW_DIRECTORY,a0],[IoParam::DIRECTORY,a0]
    movem.l d3-d5,-[a6]
    bsr.w FindFile
    movem.l [a6]+,d3-d5
    move.l [a6]+,[IoParam::DIRECTORY,a0]
    move.l [a6]+,[IoParam::NAME,a0]
    tst.w d0
    beq FoundTarget
    cmpi.w #ERROR_BAD_NAME,d0
    bne Finish
    tst.w d2 ; nothing of the name is left: only a flat volume gives that
    bne BadName
    bra Move
    FoundTarget:
    cmpi.b #DIRECTORY_RECORD,[a5]
    bne BadName
    move.l [DirectoryRecord::DIRECTORY,a5],d6
    moveq #0,d7
    Move:
    movem.l [NewName].w,d2/a4
    cmp.l d4,d6
    beq Good
    bsr.w PushName
    move.l d2,-[a6]
    move.l d3,-[a6]
    move.l d4,d0
    move.l d5,d2
    move.l d6,d1
    move.l d7,d3
    suba.l a1,a1
    jsr [MoveInCatalog,pc]
    move.l d2,d7
    move.l [a6]+,d3
    move.l [a6]+,d2
    bsr.w PopName
    tst.w d0
    beq Moved
    cmpi.w #ERROR_IN_CATALOG,d0
    bne ToFinish
    moveq #ERROR_SAME_NAME,d0
    ToFinish:
    bra.w Finish
    Moved:
    move.l d3,d2
    beq Good
    bsr.w FindOpenFile
    .if SE_ROM
    bne Good
    .else
    bne.w Good
    .endif
    NextOpen:
    move.l d7,[OpenFileEntry::HINT,a1,d1.w]
    move.l d6,[OpenFileEntry::DIRECTORY,a1,d1.w]
    bsr.w FindNextOpenFile
    beq NextOpen
    Good:
    moveq #0,d0
    bra.w Finish
.endproc

;; Deletes a flat volume's file, for <DeleteFile>.
;; In: a0 = the parameter block, a1 = the block of the directory, a2 = the volume, a5 = the file, a <FlatEntry> there
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc DeleteFlatFile
    moveq #ERROR_FILE_LOCKED,d0
    btst #LOCKED_FILE_BIT,[a5]
    bne Finish
    bsr.w CheckFileClosed
    bne Finish
    subq.w #1,[MountedVolume::ROOT_FILES,a2]
    bsr.w MarkVolumeChanged
    move.w [FlatEntry::FIRST_BLOCK,a5],d3
    bsr.w FreeBlockChain
    move.w [FlatEntry::RESOURCE_FIRST_BLOCK,a5],d3
    bsr.w FreeBlockChain
    move.l [FlatEntry::FILE,a5],d0
    bsr RemoveFlatEntry
    jsr [ForgetFile,pc]
    bsr.w FlushVolumeCatalog
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Tells the bytes of a file's entry in a flat volume's directory.
;; In: a5 = the file, a <FlatEntry>
;; Out: d0 = the bytes
;; Keeps: d1-d7, a0-a7
.proc GetFlatEntryBytes
    moveq #0,d0
    move.b [FlatEntry::NAME,a5],d0
    addi.w #FLAT_ENTRY_BYTES,d0
    bclr #0,d0
    rts
.endproc

;; Takes a file out of a block of a flat volume's directory: moves the entries after it down, and clears the rest.
;; In: a1 = the block, a2 = the volume, a5 = the file, a <FlatEntry> there
;; Keeps: d0-d7, a0-a7
.proc RemoveFlatEntry
    movem.l d0/a0-a1/a5,-[a7]
    movea.l a1,a0
    jsr [MarkCacheBlockChanged,pc]
    clr.l [MountedVolume::LISTED_INDEX,a2]
    movea.l a5,a0
    bsr GetFlatEntryBytes
    adda.l d0,a5
    adda.w #DISK_BLOCK_BYTES,a1
    Copy:
    cmpa.l a1,a5
    bcc Clear
    move.w [a5]+,[a0]+
    bra Copy
    Clear:
    clr.w [a0]+
    cmpa.l a1,a0
    bcs Clear
    movem.l [a7]+,d0/a0-a1/a5
    rts
.endproc

;; Gives a flat volume's file another name, for <RenameFile>: takes its entry out and puts it where there is room, as
;; the names' lengths can differ.
;; In: d2 = the old name's length, a word, a0 = the parameter block, a2 = the volume, a4 = the old name's characters,
;;   and the new one's in <NewName>
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc RenameFlatFile
    move.l a0,-[a7]
    move.w d2,d0
    movea.l a4,a0
    movem.l [NewName].w,d2/a4
    swap d0
    move.w d2,d0
    movea.l a4,a1
    Trap CmpString
    movea.l [a7]+,a0
    beq Rename
    bsr.w FindFile::FindName
    bne CheckMissing
    moveq #ERROR_SAME_NAME,d0
    CheckMissing:
    cmpi.w #ERROR_NO_FILE,d0
    bne Finish
    Rename:
    bsr.w FindFile
    bne Finish
    moveq #ERROR_FILE_LOCKED,d0
    btst #LOCKED_FILE_BIT,[a5]
    bne Finish

    ; Keeps the entry on the second stack.
    movea.l a6,a4
    movea.l a5,a3
    bsr GetFlatEntryBytes
    Keep:
    move.w [-2,a3,d0.w],-[a6]
    subq.w #2,d0
    bgt Keep
    bsr RemoveFlatEntry
    move.l [NewName].w,d2
    bsr.w FindListRoom
    bne PutBack

    ; All but the name goes back, and the new name after it.
    movea.l a5,a3
    moveq #FlatEntry::NAME / 2 - 1,d0
    Copy:
    move.w [a6]+,[a5]+
    dbf d0,Copy
    movea.l a4,a6
    movem.l [NewName].w,d2/a4
    move.b d2,[a5]+
    CopyName:
    move.b [a4]+,[a5]+
    subq.w #1,d2
    bgt CopyName
    bsr SetListBlock
    bsr.w DateVolume
    bsr.w FlushVolumeCatalog
    moveq #0,d0
    Finish:
    bra.w FinishFileCall

    ; Without room for the new name, the old entry goes back, which can only fail when the disk does.
    PutBack:
    move.b [FlatEntry::NAME,a6],d2
    bsr.w FindListRoom
    beq PutBackHere
    movea.l a4,a6
    moveq #ERROR_RENAMING,d0
    bra Finish
    PutBackHere:
    movea.l a5,a3
    CopyBack:
    move.w [a6]+,[a5]+
    cmpa.l a6,a4
    bne CopyBack
    bsr SetListBlock
    moveq #ERROR_DIRECTORY_FULL,d0
    bra Finish
.endproc

;; Notes in the entries of an open file which block of a flat volume's directory has the file now: <ListBlock>.
;; In: a2 = the volume, a3 = the file, a <FlatEntry>
;; Keeps: d3-d7, a0, a2-a7
.proc SetListBlock
    move.l [FlatEntry::FILE,a3],d2
    move.w [ListBlock].w,d0
    bsr.w FindOpenFile
    bne Done
    Next:
    move.w d0,[OpenFileEntry::DIRECTORY_BLOCK,a1,d1.w]
    bsr.w FindNextOpenFile
    beq Next
    Done:
    rts
.endproc

;; Gives a flat volume's file another version, which is part of its name there: the SetFilType trap. On a hierarchical
;; volume it is an error.
;; In: a0 = the parameter block, with the new version at <IoParam::MISCELLANEOUS>, a byte, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc SetFileType
    bsr.w StartFileCall
    move.b [IoParam::FILE_VERSION,a0],d1
    move.b [IoParam::MISCELLANEOUS,a0],[IoParam::FILE_VERSION,a0]
    bsr.w FindFile
    move.b d1,[IoParam::FILE_VERSION,a0]
    tst.w d0
    bne CheckMissing
    bsr.w IsHierarchical
    beq NotFlat
    moveq #ERROR_SAME_NAME,d0
    CheckMissing:
    cmpi.w #ERROR_NO_FILE,d0
    bne UnlockFile::Finish
    bsr.w FindFileToChange
    bsr.w IsHierarchical
    bne.w SetFlatFileType
    NotFlat:
    moveq #ERROR_PARAMETERS,d0
    bra UnlockFile::Finish
.endproc

;; Locks a file: the SetFilLock trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc LockFile
    bsr.w StartFileCall
    st [LocksFile].w
    bra UnlockFile::SetLock
.endproc

;; Unlocks a file: the RstFilLock trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc UnlockFile
    bsr.w StartFileCall
    clr.b [LocksFile].w
    SetLock:
    bsr.w FindFileToChange
    bsr.w IsHierarchical
    bne.w SetFlatFileLock
    moveq #ERROR_NO_FILE,d0
    cmpi.b #FILE_RECORD,[a5]
    bne Finish
    tst.b [LocksFile].w
    beq Unlock
    bset #LOCKED_FILE_BIT,[FileRecord::FLAGS,a5]
    bne Good
    bra Update
    Unlock:
    bclr #LOCKED_FILE_BIT,[FileRecord::FLAGS,a5]
    beq Good
    Update:
    move.l d7,d2
    jsr [UpdateInCatalog,pc]
    bra Finish
    Good:
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Sets what the Finder keeps with a file, and when it was made and changed: the SetFileInfo trap, with a <FileParam>.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc SetFileInformation
    bsr.w StartFileCall
    bsr.w FindFileToChange
    bsr.w IsHierarchical
    bne.w SetFlatFileInformation
    moveq #ERROR_NO_FILE,d0
    cmpi.b #FILE_RECORD,[a5]
    bne UnlockFile::Finish
    movem.l [FileParam::FINDER,a0],d1-d4
    movem.l d1-d4,[FileRecord::FINDER,a5]
    movem.l [FileParam::CREATED,a0],d1-d2
    movem.l d1-d2,[FileRecord::CREATED,a5]
    bra UnlockFile::Update
.endproc

;; Sets the same for a file or a directory, and when it was backed up and the Finder's other bytes: the SetCatInfo call.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc SetCatInfo
    bsr.w StartFileCall
    bsr FindFileToChange
    bsr.w IsHierarchical
    bne.w SetFlatFileInformation
    cmpi.b #2,[a5]
    bne Directory
    movem.l [FileParam::FINDER,a0],d0-d3
    movem.l d0-d3,[FileRecord::FINDER,a5]
    movem.l [FileParam::MORE_FINDER,a0],d0-d3
    movem.l d0-d3,[FileRecord::MORE_FINDER,a5]
    movem.l [FileParam::CREATED,a0],d0-d1
    movem.l d0-d1,[FileRecord::CREATED,a5]
    move.l [FileParam::BACKED_UP,a0],[FileRecord::BACKED_UP,a5]
    bra Good
    Directory:
    moveq #ERROR_BAD_NAME,d0
    cmpi.b #DIRECTORY_RECORD,[a5]
    bne Finish
    movem.l [FileParam::FINDER,a0],d1-d4
    movem.l d1-d4,[DirectoryRecord::FINDER,a5]
    movem.l [FileParam::MORE_FINDER,a0],d0-d3
    movem.l d0-d3,[DirectoryRecord::MORE_FINDER,a5]
    movem.l [FileParam::CREATED,a0],d0-d2
    movem.l d0-d2,[DirectoryRecord::CREATED,a5]
    Good:
    moveq #0,d0
    Finish:
    bra.w UnlockFile::Update
.endproc

;; Finds the file or the directory that a call names, when its volume can be written. Otherwise it ends the call.
;; In: a0 = the parameter block, a6 = the second stack
;; Out: d0 = 0, zero = set, and the rest as <FindFile>
.proc FindFileToChange
    move.l [a7]+,-[a6]
    bsr FindFile
    bne Fail
    bsr.w CheckVolumeWritable
    bne Fail
    move.l [a6]+,-[a7]
    rts
    Fail:
    addq.w #4,a6
    bra.w FinishFileCall
.endproc

;; Finds the file or the directory that a call names. The name can lead to it through directories, with a colon after
;; each; two colons go up by one.
;; In: a0 = the parameter block, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a2 = the volume, a3 = as <FindCallVolume> has it on a
;;   hierarchical one, a5 = the file, a record in the catalog, or a <FlatEntry> on a flat volume, whose block A1 has
;;   then; on a hierarchical volume D6 is the number of the directory that it is in, or that it would be in for
;;   <ERROR_NO_FILE>, or its own for a directory without a name, and when the name ends by going up, by a mistake, the
;;   one that it went up from, d7 = where in the catalog it is, or where to start looking, a4 = the last part of the
;;   name, its characters, d2 = how many, a word. For a flat volume that a call names without a file, D0 is
;;   <ERROR_BAD_NAME> and D2 is 0
;; Keeps: d1, a0, a7
.proc FindFile
    move.l [FindFileVector].w,-[a7]
    rts
    Routine:
    bsr.w FindCallVolume
    beq FindStart
    Return:
    rts
    FindStart:
    moveq #ROOT_DIRECTORY,d6
    move.l a3,d7
    beq CheckNumber
    move.l [WorkingDirectory::DIRECTORY,a3],d6
    move.l [WorkingDirectory::HINT,a3],d7

    ; The call's directory number doesn't count when the name starts with a volume's: when what is left of it starts
    ; more than 2 bytes, the length and a colon, after the start.
    CheckNumber:
    move.l a4,d0
    beq NoVolumeName
    sub.l [IoParam::NAME,a0],d0
    subq.l #2,d0
    bgt FindName
    NoVolumeName:
    btst #HIERARCHICAL_BIT,[IoParam::TRAP,a0]
    beq FindName
    move.l [IoParam::DIRECTORY,a0],d0
    beq FindName
    move.l d0,d6
    moveq #0,d7

    ;; Finds a name on a volume.
    ;; In: d2 = the name's length, a word, d6 = the number of the directory to start in, d7 = where in the catalog it
    ;;   is, or 0, a0 = the parameter block, a2 = the volume, a4 = the name's characters, a6 = the second stack
    ;; Out: d0 = 0, or an error, zero = set when there is none, d2 = what is left of the name, its length, and the rest
    ;;   as <FindFile>
    FindName:
    bsr.w CheckOnline
    bne Return
    bsr.w IsHierarchical
    bne.w FindFlatFile
    move.l [a7]+,-[a6]
    movem.l d1/a0-a1,-[a6]
    move.l d2,d1
    move.l d2,d4

    ; D0 is the error when this part isn't there: another when only the last part is missing.
    NextPart:
    moveq #ERROR_NO_DIRECTORY,d0
    moveq #0,d1
    NextCharacter:
    moveq #0,d3
    cmp.w d4,d1
    bge LastPart
    cmpi.b #':',[0,a4,d1.w]
    beq Colon
    cmpi.w #FILE_NAME_LENGTH,d1
    blt Count
    moveq #ERROR_BAD_NAME,d0
    bra.w Finish
    Count:
    addq.w #1,d1
    bra NextCharacter

    ; D3 becomes how much follows the colon, and nonzero in the other word for no name before it, which goes up.
    Colon:
    bset #NO_SEARCH_NOW_BIT,[FileFlags].w
    tst.w d1
    seq d3
    swap d3
    move.w d4,d3
    sub.w d1,d3
    subq.w #1,d3
    bgt FindPart
    LastPart:
    moveq #ERROR_NO_FILE,d0

    ; Puts the part on the second stack with its length before it.
    FindPart:
    swap d3
    movem.l d6-d7,-[a6]
    movem.l d0/a1,-[a7]
    movea.l d1,a0
    addq.w #1,d1
    lsr.w #1,d1
    lsl.w #1,d1
    suba.l d1,a6
    move.l d1,-[a7]
    move.l a0,d1
    movea.l a4,a0
    movea.l a6,a1
    move.l d1,d0
    Trap BlockMove
    move.w d1,-[a6]
    move.l [a7]+,d1
    movea.l a6,a0
    addq.l #1,a0
    movem.l [a7]+,d0/a1
    exg d6,d0
    move.l d7,d2
    jsr [FindInCatalog,pc]
    move.w [a6]+,-[a7]
    adda.l d1,a6
    moveq #0,d1
    move.w [a7]+,d1
    tst.w d0
    bne Failed
    tst.b d3
    beq CheckLast
    moveq #ERROR_NO_DIRECTORY,d0
    cmpi.l #ROOT_PARENT,[KEY_DIRECTORY,a0]
    beq Failed

    ; Without a name, the record found is that of the directory itself. Now the same for the one that it is in.
    move.l [KEY_DIRECTORY,a0],d0
    moveq #0,d2
    suba.l a0,a0
    jsr [FindInCatalog,pc]
    bne Failed
    move.l [KEY_DIRECTORY,a0],d0
    moveq #0,d2
    CheckLast:
    cmpi.w #ERROR_NO_FILE,d6
    beq Found
    movem.l [a6]+,d6-d7
    move.l [DirectoryRecord::DIRECTORY,a1],d6
    move.l d2,d7
    addq.w #1,d1
    adda.l d1,a4
    sub.w d1,d4
    bra.w NextPart
    Found:
    moveq #0,d0
    movea.l a1,a5
    move.l d2,[4,a6] ; becomes D7
    bra Restore
    Failed:
    cmpi.w #ERROR_NOT_IN_CATALOG,d0
    bne Restore
    move.l d6,d0
    Restore:
    movem.l [a6]+,d6-d7
    move.l d1,d2
    Finish:
    movem.l [a6]+,d1/a0-a1
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Is a volume the ROM's own, and its disk in a drive? <CallVolume> becomes the volume.
;; In: a2 = the volume
;; Out: d0 = 0, or <ERROR_EXTERNAL> or <ERROR_VOLUME_OFFLINE>, zero = set when it is
;; Keeps: d1-d7, a0-a7
.proc CheckOnline
    bsr.w CheckOwnVolume
    bne Return
    tst.w [MountedVolume::DRIVE,a2]
    bne Return
    moveq #ERROR_VOLUME_OFFLINE,d0
    Return:
    move.l a2,[CallVolume].w
    tst.w d0
    rts
.endproc

;; Tells about a file or a directory: the GetCatInfo call. <FileParam::INDEX> above 0 has it tell about the file or
;; directory in that place of the directory that the call has a number for, and below 0 about that directory itself.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc GetCatInfo
    bsr.w StartFileCall
    bset #CATALOG_INFO_BIT,[FileFlags].w
    tst.w [FileParam::INDEX,a0]
    bmi GetFileInformation::OnlyDirectory
    bra GetFileInformation::Get
.endproc

;; Tells about a file: the GetFileInfo trap. <FileParam::INDEX> above 0 has it tell about the file in that place of
;; those of the directory that the call has a number for.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc GetFileInformation
    bsr.w StartFileCall
    bclr #CATALOG_INFO_BIT,[FileFlags].w
    Get:
    move.w [FileParam::INDEX,a0],d1
    bgt ByNumber
    bsr.w FindFile
    beq FoundByName
    cmpi.w #ERROR_BAD_NAME,d0
    bne.w Finish
    tst.b d2
    bne.w Finish
    bra FlatRoot
    FoundByName:
    bsr.w IsHierarchical
    bne.w GetFlatFileInformation::Tell
    move.l d6,d1
    .if SE_ROM = 0
    moveq #0,d0
    move.w d0,[MountedVolume::LISTED_INDEX,a2]
    .endif
    bra.w Tell
    OnlyDirectory:
    moveq #0,d1
    ByNumber:
    bset #NO_SEARCH_NOW_BIT,[FileFlags].w
    bsr.w FindCallVolume::ByNumber
    bne.w Finish
    bsr CheckOnline
    bne.w Finish
    moveq #ROOT_DIRECTORY,d6
    move.l a3,d7
    beq CheckNumber
    move.l [WorkingDirectory::DIRECTORY,a3],d6
    move.l [WorkingDirectory::HINT,a3],d7
    CheckNumber:
    btst #HIERARCHICAL_BIT,[IoParam::TRAP,a0]
    beq CheckKind
    tst.l [IoParam::DIRECTORY,a0]
    beq CheckKind
    move.l [IoParam::DIRECTORY,a0],d6
    moveq #0,d7
    CheckKind:
    bsr.w IsHierarchical
    beq CatalogDirectory
    moveq #ERROR_NO_DIRECTORY,d0
    cmpi.l #ROOT_DIRECTORY,d6
    bne.w Finish
    tst.w d1
    bgt.w GetFlatFileInformation

    ; A flat volume's only directory gets what a root directory would have. First everything is cleared from
    ; <FileParam::ATTRIBUTES> to <FileParam::CLUMP_BYTES>.
    FlatRoot:
    lea [FileParam::ATTRIBUTES,a0],a1
    moveq #(FileParam::CLUMP_BYTES + 4 - FileParam::ATTRIBUTES) / 2 - 1,d0
    Clear:
    clr.w [a1]+
    dbf d0,Clear
    bset #IS_DIRECTORY_BIT,[FileParam::ATTRIBUTES,a0]
    move.l #ROOT_DIRECTORY,[FileParam::NUMBER,a0]
    move.l #ROOT_PARENT,[FileParam::PARENT,a0]
    move.w [MountedVolume::ROOT_FILES,a2],[DirectoryParam::ENTRIES,a0]
    move.l [MountedVolume::CREATED,a2],[FileParam::CREATED,a0]
    move.l [MountedVolume::CHANGED,a2],[FileParam::CHANGED,a0]
    move.l [IoParam::NAME,a0],d0
    beq Good
    tst.w [FileParam::INDEX,a0]
    beq Good
    movea.l d0,a1
    lea [MountedVolume::NAME,a2],a0
    moveq #1,d0
    add.b [a0],d0
    Trap BlockMove
    Good:
    moveq #0,d0
    .if SE_ROM
    bra Finish
    .else
    bra.w Finish
    .endif
    CatalogDirectory:
    moveq #ROOT_PARENT,d0
    cmp.l d0,d6
    beq NoFile
    tst.w d1
    bne InDirectory
    movem.l a0-a1,-[a6]
    move.l d6,d0
    move.l d7,d2
    suba.l a0,a0
    jsr [FindInCatalog,pc]
    bne NotFound
    move.l d2,d7
    bra FoundByIndex
    InDirectory:
    btst #CATALOG_INFO_BIT,[FileFlags].w
    bne AnyKind

    ; Only files count. From the file that was told about last, it goes on where that was.
    move.w d1,d5
    move.w [MountedVolume::LISTED_RECORD,a2],d1
    cmp.l [MountedVolume::LISTED_DIRECTORY,a2],d6
    bne FromStart
    cmp.w [MountedVolume::LISTED_INDEX,a2],d5
    bcs FromStart
    move.w [MountedVolume::LISTED_INDEX,a2],d0
    move.w d5,[MountedVolume::LISTED_INDEX,a2]
    sub.w d0,d5
    bra Walk
    FromStart:
    moveq #1,d1
    move.w d5,[MountedVolume::LISTED_INDEX,a2]
    subq.w #1,d5
    Walk:
    movem.l a0-a1,-[a6]
    NextRecord:
    move.l d6,d0
    move.l d7,d2
    suba.l a0,a0
    jsr [GetCatalogEntry,pc]
    bne NotFound
    move.l d2,d7
    addq.w #1,d1
    cmpi.b #FILE_RECORD,[a1]
    bne NextRecord
    dbf d5,NextRecord
    bra FoundByIndex
    NotFound:
    movem.l [a6]+,a0-a1
    cmpi.w #ERROR_NOT_IN_CATALOG,d0
    bne Finish
    NoFile:
    moveq #ERROR_NO_FILE,d0
    Finish:
    bra.w FinishFileCall
    AnyKind:
    movem.l a0-a1,-[a6]
    .if SE_ROM
    move.w #-1 & $FFFF,[MountedVolume::LISTED_INDEX,a2]
    .endif
    move.l d6,d0
    move.l d7,d2
    suba.l a0,a0
    jsr [GetCatalogEntry,pc]
    bne NotFound
    FoundByIndex:
    lea [KEY_NAME,a0],a3
    move.l [KEY_DIRECTORY,a0],d1
    movea.l a1,a5
    movem.l [a6]+,a0-a1
    move.l [IoParam::NAME,a0],d0
    beq Tell
    movea.l d0,a4
    move.b [a3],d0
    CopyName:
    move.b [a3]+,[a4]+
    subq.b #1,d0
    bcc CopyName

    ; A5 is the record, and D1 the number of the directory that it is in.
    Tell:
    btst #CATALOG_INFO_BIT,[FileFlags].w
    bne TellCatalog
    cmpi.b #FILE_RECORD,[a5]
    bne NoFile
    lea [FileParam::ATTRIBUTES,a0],a4
    moveq #(FileRecord::BACKED_UP - FileRecord::FLAGS) / 2 - 1,d0
    lea [FileRecord::FLAGS,a5],a3
    CopyFile:
    move.w [a3]+,[a4]+
    dbf d0,CopyFile
    bclr #IS_DIRECTORY_BIT,[FileParam::ATTRIBUTES,a0]

    ;; Tells whether the file is open, and for an open one its length now.
    ;; In: a0 = the parameter block, a2 = the volume, a5 = the file
    TellOpen:
    andi.b #~FORK_OPEN_BITS & $FF,[FileParam::ATTRIBUTES,a0]
    clr.w [IoParam::REFERENCE,a0]
    move.l [FileRecord::FILE,a5],d2
    bsr.w IsHierarchical
    beq FindFirst
    move.l [FlatEntry::FILE,a5],d2
    FindFirst:
    bsr.w FindOpenFile
    bne Told
    OpenEntry:
    btst #RESOURCE_FORK_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq DataFork
    bset #RESOURCE_FORK_OPEN_BIT,[FileParam::ATTRIBUTES,a0]
    bra SetReference
    DataFork:
    bset #DATA_FORK_OPEN_BIT,[FileParam::ATTRIBUTES,a0]
    SetReference:
    bset #FILE_OPEN_BIT,[FileParam::ATTRIBUTES,a0]
    bne SetLength
    move.w d1,[IoParam::REFERENCE,a0]
    SetLength:
    lea [FileParam::FORKS,a0],a3
    bsr.w CopyForkEnds
    bsr.w FindNextOpenFile
    beq OpenEntry
    Told:
    moveq #0,d0
    bra.w Finish
    TellCatalog:
    lea [FileParam::ATTRIBUTES,a0],a4
    cmpi.b #FILE_RECORD,[a5]
    bne TellDirectory
    moveq #(FileRecord::CLUMP_BLOCKS - FileRecord::FLAGS) / 2 - 1,d0
    lea [FileRecord::FLAGS,a5],a3
    CopyMore:
    move.w [a3]+,[a4]+
    dbf d0,CopyMore
    moveq #0,d0
    move.w [FileRecord::CLUMP_BLOCKS,a5],d0
    mulu [MountedVolume::BLOCK_BYTES + 2,a2],d0
    move.l d0,[FileParam::CLUMP_BYTES,a0]
    move.l d1,[FileParam::PARENT,a0]
    bclr #IS_DIRECTORY_BIT,[FileParam::ATTRIBUTES,a0]
    bra.w TellOpen
    TellDirectory:
    cmpi.b #DIRECTORY_RECORD,[a5]
    bne.w NoFile
    move.w [DirectoryRecord::FLAGS,a5],[FileParam::ATTRIBUTES,a0]
    move.w [DirectoryRecord::ENTRIES,a5],[DirectoryParam::ENTRIES,a0]
    move.l [DirectoryRecord::DIRECTORY,a5],[FileParam::NUMBER,a0]
    move.l d1,[FileParam::PARENT,a0]
    movem.l [DirectoryRecord::CREATED,a5],d0-d2
    movem.l d0-d2,[FileParam::CREATED,a0]
    movem.l [DirectoryRecord::FINDER,a5],d0-d3
    movem.l d0-d3,[FileParam::FINDER,a0]
    movem.l [DirectoryRecord::MORE_FINDER,a5],d0-d3
    movem.l d0-d3,[FileParam::MORE_FINDER,a0]
    bclr #FILE_OPEN_BIT,[FileParam::ATTRIBUTES,a0]
    bset #IS_DIRECTORY_BIT,[FileParam::ATTRIBUTES,a0]
    moveq #0,d0
    bra.w Finish
.endproc

;; Gives a flat volume's file another version, for <SetFileType>.
;; In: a0 = the parameter block, a1 = the block of the directory, a2 = the volume, a5 = the file, a <FlatEntry> there
;; Out: d0 = 0, which <IoParam::RESULT> has too
.proc SetFlatFileType
    move.b [IoParam::MISCELLANEOUS,a0],[FlatEntry::VERSION,a5]
    bra SetFlatFileLock::Write
.endproc

;; Locks or unlocks a flat volume's file by <LocksFile>, for <LockFile> and <UnlockFile>.
;; In: a0 = the parameter block, a1 = the block of the directory, a2 = the volume, a5 = the file, a <FlatEntry> there
;; Out: d0 = 0, which <IoParam::RESULT> has too
.proc SetFlatFileLock
    tst.b [LocksFile].w
    beq Unlock
    bset #LOCKED_FILE_BIT,[a5]
    bne Good
    bra Write
    Unlock:
    bclr #LOCKED_FILE_BIT,[a5]
    beq Good
    Write:
    movea.l a1,a0
    jsr [MarkCacheBlockChanged,pc]
    bsr.w FlushVolumeCatalog
    Good:
    moveq #0,d0
    bra.w FinishFileCall
.endproc

;; Sets what the Finder keeps with a flat volume's file, and when it was made and changed.
;; In: a0 = the parameter block, a1 = the block of the directory, a2 = the volume, a5 = the file, a <FlatEntry> there
;; Out: d0 = 0, which <IoParam::RESULT> has too
.proc SetFlatFileInformation
    movem.l [FileParam::FINDER,a0],d1-d4
    movem.l d1-d4,[FlatEntry::FINDER,a5]
    movem.l [FileParam::CREATED,a0],d1-d2
    movem.l d1-d2,[FlatEntry::CREATED,a5]
    bra SetFlatFileLock::Write
.endproc

;; Finds a file in a flat volume's directory by its name and version, for <FindFile>, to whose caller it goes back.
;; In: d2 = the name's length, a word, a0 = the parameter block, a2 = the volume, a4 = the name's characters, a6 = the
;;   second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a1 = the block of the directory, a5 = the file, a
;;   <FlatEntry> there, a3 = the return address
;; Keeps: d1, d2, a0, a2, a4, a6
.proc FindFlatFile
    movea.l [a7]+,a3
    tst.b d2
    bne HasName
    moveq #ERROR_BAD_NAME,d0
    bra Return
    HasName:
    move.w [MountedVolume::ROOT_FILES,a2],d7
    beq NoFile
    bsr.w FirstDirectoryBlock
    CheckBlock:
    beq SearchBlock
    cmpi.w #ERROR_DIRECTORY_FULL,d0
    bne Return
    NoFile:
    moveq #ERROR_NO_FILE,d0
    bra Return
    SearchBlock:
    moveq #0,d0
    movea.l a4,a1 ; for CmpString
    NextEntry:
    move.w d0,d4
    tst.b [0,a5,d4.w]
    beq NextListBlock
    move.b [FlatEntry::VERSION,a5,d4.w],d6
    cmp.b [IoParam::FILE_VERSION,a0],d6
    bne Skip
    move.l a0,-[a7]
    lea [FlatEntry::NAME,a5,d4.w],a0
    moveq #0,d0
    move.b [a0]+,d0
    swap d0
    move.w d2,d0
    Trap CmpString
    movea.l [a7]+,a0
    beq Found
    Skip:
    subq.w #1,d7
    beq NoFile
    move.w d4,d0
    bsr.w NextFlatEntry
    bcs NextEntry
    NextListBlock:
    bsr.w NextDirectoryBlock
    bra CheckBlock
    Found:
    movea.l a5,a1
    lea [0,a5,d4.w],a5
    Return:
    jmp [a3]
.endproc

;; Tells about the file in a place of a flat volume's directory, for <GetFileInformation> and <GetCatInfo>. It goes on
;; from the block with the file that was told about last, when that is no further.
;; In: d1 = the place, a word from 1 on, a0 = the parameter block, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc GetFlatFileInformation
    cmp.w [MountedVolume::ROOT_FILES,a2],d1
    bhi NoFile
    move.w [MountedVolume::SEARCH_START,a2],d5
    move.w [MountedVolume::MAP_START,a2],d3
    add.w d3,d5
    move.w [MountedVolume::LISTED_INDEX,a2],d7
    beq FromStart
    cmp.w d7,d1
    bcs FromStart
    move.w [MountedVolume::LISTED_BLOCK,a2],d3
    bra NextListBlock
    FromStart:
    moveq #1,d7

    ; <MountedVolume::LISTED_INDEX> becomes the place of the block's first file.
    NextListBlock:
    cmp.w d5,d3
    bcc NoFile
    move.w d3,[MountedVolume::LISTED_BLOCK,a2]
    move.w d7,[MountedVolume::LISTED_INDEX,a2]
    bsr.w GetDirectoryBlock
    bne NoFile
    moveq #0,d0
    NextEntry:
    moveq #0,d6
    tst.b [0,a5,d0.w]
    beq BlockDone
    cmp.w d7,d1
    beq Found
    addq.w #1,d7
    bsr.w NextFlatEntry
    bcs NextEntry
    BlockDone:
    addq.w #1,d3
    bra NextListBlock
    NoFile:
    moveq #ERROR_NO_FILE,d0
    bra.w FinishFileCall
    Found:
    lea [0,a5,d0.w],a5
    lea [FlatEntry::NAME,a5],a3
    move.l [IoParam::NAME,a0],d0
    beq Tell
    movea.l d0,a4
    move.b [a3],d0
    CopyName:
    move.b [a3]+,[a4]+
    subq.b #1,d0
    bcc CopyName

    ;; In: a0 = the parameter block, a2 = the volume, a5 = the file, a <FlatEntry>
    Tell:
    lea [FileParam::ATTRIBUTES,a0],a4
    moveq #FlatEntry::NAME / 2 - 1,d0
    lea [a5],a3
    Copy:
    move.w [a3]+,[a4]+
    dbf d0,Copy
    bclr #IS_DIRECTORY_BIT,[FileParam::ATTRIBUTES,a0]
    btst #CATALOG_INFO_BIT,[FileFlags].w
    beq Done
    move.l #ROOT_DIRECTORY,[FileParam::PARENT,a0]
    clr.l [FileParam::BACKED_UP,a0]
    move.l a0,-[a7]
    lea [FileParam::MORE_FINDER,a0],a0
    moveq #4 - 1,d0
    Clear:
    clr.l [a0]+
    dbf d0,Clear
    movea.l [a7]+,a0
    Done:
    bra.w GetFileInformation::TellOpen
.endproc

;; Does the call's trap word have <HIERARCHICAL_BIT>?
;; In: a0 = the parameter block
;; Out: d0 = the trap word, a word, or in the Macintosh SE as it was, zero = set when it hasn't
;; Keeps: d1-d7, a0-a7
.proc HasLongForm
    .if SE_ROM
    btst #9,[IoParam::TRAP,a0]
    .else
    move.w [IoParam::TRAP,a0],d0
    btst #HIERARCHICAL_BIT,d0
    .endif
    rts
.endproc

;; Does an open file's volume have the hierarchical file system? Goes on into <IsHierarchical>.
;; In: d1 = the file's place in the open files' table, a word, a1 = the table
;; Out: zero = set when it has, a2 = the volume
;; Keeps: d0-d7, a0, a1, a3-a7
.proc IsFileHierarchical
    movea.l [OpenFileEntry::VOLUME,a1,d1.w],a2
.endproc

;; Does a volume have the hierarchical file system?
;; In: a2 = the volume
;; Out: zero = set when it has
;; Keeps: d0-d7, a0-a7
.proc IsHierarchical
    cmpi.w #HIERARCHICAL_VOLUME,[MountedVolume::KIND,a2]
    rts
.endproc
