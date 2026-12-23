; retrocore: style=strict
;; Macintosh Plus and SE ROMs: a hierarchical volume's catalog ($406044-$4066DB and $407B12-$4081A5)
;;
;; The catalog has a <FileRecord> or a <DirectoryRecord> for each file and directory, under a key with the number of the
;; directory that it is in and its name. A directory also has a <ThreadRecord>, under its own number and an empty name:
;; that is before the records of what is in it, and tells where its own record is. The routines of the trees
;; (<FindTreeRecord>) keep the records in the keys' order.
;;
;; The routines that use a key and a record take room for them on the second stack, the File Manager's own at A6, by
;; <TakeCatalogWork>.
;;
;; *Inside Macintosh*, Volume IV (INSIDEMAC4), has the records.

;; The result when the catalog has no such record: above 0, so the File Manager's own.
ERROR_NOT_IN_CATALOG = 48

;; The result when the catalog has a record with that key already: the File Manager's own.
ERROR_IN_CATALOG = 49

;; The result for removing a directory that isn't empty: the File Manager's own.
ERROR_NOT_EMPTY = 50

;; The result for removing the root directory: the File Manager's own.
ERROR_REMOVES_ROOT = 51

;; The result for moving a directory into itself or into one that is in it, or for moving something into a file.
;; Also: badMovErr (INSIDEMAC4)
ERROR_BAD_MOVE = -122

;; Where in the room at A4 the record is, after the key.
WORK_RECORD = 38

;; The bytes of the room.
CATALOG_WORK_BYTES = 140

;; The bytes of a <FileRecord>.
FILE_RECORD_BYTES = 102

;; The bytes of a <ThreadRecord>.
THREAD_RECORD_BYTES = 46

;; The length that a key without a name has.
SHORT_KEY_LENGTH = 6

;; What is added to a key's length for its length byte.
KEY_LENGTH_BYTES = 1

;; Puts a new file or directory in the catalog, with the volume's next number.
;; In: d0 = the number of the directory that it is in, d1 = <DIRECTORY_RECORD> or <FILE_RECORD>, a byte, and a file's
;;   version in the high word, a0 = its name, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or <ERROR_IN_CATALOG> or another error, zero = set when there is none, d1 = a new directory's number,
;;   d2 = where the record was put. Adding a directory's <ThreadRecord> may have moved it since
;; Keeps: d3-d7, a0-a7
.proc AddToCatalog
    move.l [a7]+,-[a6]
    movem.l d3-d7/a0-a4,-[a6]
    bsr.w TakeCatalogWork
    clr.l [MountedVolume::LISTED_DIRECTORY,a2]
    move.l d1,d5
    move.l d0,d3
    movea.l a0,a3
    suba.l a0,a0
    moveq #0,d2
    jsr [FindExactRecord,pc]
    bne.w Return
    move.l d3,d0
    movea.l a3,a0
    lea [a4],a1
    jsr [MakeCatalogKey,pc]
    lea [WORK_RECORD,a4],a1
    movea.l a1,a0
    move.w #FILE_RECORD_BYTES / 2 - 1,d0
    Clear:
    clr.w [a0]+
    dbf d0,Clear
    move.b d5,[a1]
    move.l [Time].w,d2
    cmpi.b #DIRECTORY_RECORD,d5
    bne IsFile
    move.l [MountedVolume::NEXT_NUMBER,a2],d6
    move.l d6,[DirectoryRecord::DIRECTORY,a1]
    addq.l #1,[MountedVolume::NEXT_NUMBER,a2]
    move.l d2,[DirectoryRecord::CREATED,a1]
    move.l d2,[DirectoryRecord::CHANGED,a1]
    moveq #CATALOG_RECORD_BYTES,d1
    bra Add
    IsFile:
    move.l d2,[FileRecord::CREATED,a1]
    move.l d2,[FileRecord::CHANGED,a1]
    move.l [MountedVolume::NEXT_NUMBER,a2],[FileRecord::FILE,a1]
    addq.l #1,[MountedVolume::NEXT_NUMBER,a2]
    swap d5
    move.b d5,[FileRecord::VERSION,a1]
    swap d5
    moveq #FILE_RECORD_BYTES,d1
    Add:
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    lea [a4],a0
    jsr [AddTreeRecord,pc]
    beq Added
    cmpi.w #ERROR_SAME_RECORD,d0
    bne.w Return
    moveq #ERROR_IN_CATALOG,d0
    bra.w Return
    Added:
    move.l d2,d7
    cmpi.b #DIRECTORY_RECORD,d5
    bne CountIt

    ; A directory also gets its <ThreadRecord>.
    move.l d6,d0
    suba.l a0,a0
    lea [a4],a1
    jsr [MakeCatalogKey,pc]
    lea [WORK_RECORD,a4],a1
    move.w #THREAD_RECORD_BYTES / 2 - 1,d0
    ClearThread:
    clr.w [a1]+
    dbf d0,ClearThread
    lea [WORK_RECORD,a4],a1
    move.b #THREAD_RECORD,[a1]
    move.l d3,[ThreadRecord::DIRECTORY,a1]
    movea.l a3,a0
    lea [ThreadRecord::NAME,a1],a1
    jsr [CopyName,pc]
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    move.w #THREAD_RECORD_BYTES,d1
    lea [a4],a0
    lea [WORK_RECORD,a4],a1
    jsr [AddTreeRecord,pc]
    beq CountIt

    ; Without it, the directory's record goes again.
    move.l d0,-[a6]
    move.l d3,d0
    movea.l a3,a0
    lea [a4],a1
    jsr [MakeCatalogKey,pc]
    movea.l a1,a0
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [RemoveTreeRecord,pc]
    move.l [a6]+,d0
    cmpi.w #ERROR_SAME_RECORD,d0
    bne Return
    moveq #ERROR_IN_CATALOG,d0
    bra Return

    ; The directory that it is in has one more, and so has the volume.
    CountIt:
    move.l d3,d0
    suba.l a0,a0
    moveq #0,d2
    jsr [FindRecord,pc]
    bne Return
    addq.w #1,[DirectoryRecord::ENTRIES,a1]
    move.l [Time].w,[DirectoryRecord::CHANGED,a1]
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [UpdateTreeRecord,pc]
    bne Return
    move.b d5,d0
    move.l d3,d1
    moveq #1,d2
    bsr.w CountEntry
    clr.w d0
    move.l d6,d1
    move.l d7,d2
    jsr [DateVolume,pc]
    jsr [FlushCatalog,pc]
    Return:
    adda.w #CATALOG_WORK_BYTES,a6
    movem.l [a6]+,d3-d7/a0-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Takes a file or an empty directory out of the catalog.
;; In: d0 = the number of the directory that it is in, a0 = its name, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NOT_IN_CATALOG>, <ERROR_NOT_EMPTY>, <ERROR_REMOVES_ROOT> or another error, zero = set when
;;   there is none
;; Keeps: d1-d7, a0-a7
.proc RemoveFromCatalog
    move.l [a7]+,-[a6]
    movem.l d1-d6/a0-a1/a3-a4,-[a6]
    bsr.w TakeCatalogWork
    clr.l [MountedVolume::LISTED_DIRECTORY,a2]
    move.l d0,d3
    movea.l a0,a3
    moveq #0,d2
    jsr [FindRecord,pc]
    bne.w Return
    move.b [a1],d4
    move.l [KEY_DIRECTORY,a0],d6
    cmpi.b #DIRECTORY_RECORD,d4
    bne Remove
    move.l [DirectoryRecord::DIRECTORY,a1],d5
    cmpi.l #ROOT_DIRECTORY,d5
    bne NotRoot
    moveq #ERROR_REMOVES_ROOT,d0
    .if SE_ROM
    bra Return
    .else
    bra.w Return
    .endif
    NotRoot:
    tst.w [DirectoryRecord::ENTRIES,a1]
    beq Remove
    moveq #ERROR_NOT_EMPTY,d0
    bra Return
    Remove:
    lea [a4],a0
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [RemoveTreeRecord,pc]
    bne Return
    cmpi.b #DIRECTORY_RECORD,d4
    bne CountIt
    suba.l a0,a0
    move.l d5,d0
    lea [a4],a1
    jsr [MakeCatalogKey,pc]
    lea [a4],a0
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [RemoveTreeRecord,pc]
    bne Return
    CountIt:
    move.l d6,d0
    suba.l a0,a0
    moveq #0,d2
    jsr [FindRecord,pc]
    bne Return
    subq.w #1,[DirectoryRecord::ENTRIES,a1]
    move.l [Time].w,[DirectoryRecord::CHANGED,a1]
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [UpdateTreeRecord,pc]
    bne Return
    move.b d4,d0
    move.l d6,d1
    moveq #-1,d2
    bsr.w CountEntry
    clr.w d0
    jsr [DateVolume,pc]
    jsr [FlushCatalog,pc]
    Return:
    adda.w #CATALOG_WORK_BYTES,a6
    movem.l [a6]+,d1-d6/a0-a1/a3-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Finds a file or a directory in the catalog. Its record is in a buffer of the cache, which isn't held.
;; In: d0 = the number of the directory that it is in, d2 = where it was found the last time, or 0, a0 = its name, or 0
;;   for the directory's own record, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NOT_IN_CATALOG> or another error, zero = set when there is none, d2 = where it is, a0 = the
;;   record's key, a1 = the record, a <CatalogRecord>
;; Keeps: d1, d3-d7, a2-a7
.proc FindInCatalog
    move.l [a7]+,-[a6]
    movem.l d1/d3/a3-a4,-[a6]
    bsr.w TakeCatalogWork
    clr.l [MountedVolume::LISTED_DIRECTORY,a2]
    jsr [FindRecord,pc]
    adda.w #CATALOG_WORK_BYTES,a6
    movem.l [a6]+,d1/d3/a3-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Finds a directory's file or directory by its place among them. It goes on from the last one that it found, unless
;; another routine has used the catalog since.
;; In: d0 = the directory's number, d1 = the place, from 1 on, a word, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NOT_IN_CATALOG> or another error, zero = set when there is none, d2 = where it is, a0 = the
;;   record's key, a1 = the record, a <CatalogRecord>
;; Keeps: d1, d3-d7, a2-a7
.proc GetCatalogEntry
    move.l [a7]+,-[a6]
    movem.l d1/d3-d4/a4,-[a6]
    bsr.w TakeCatalogWork
    move.l d0,d3
    move.w d1,d4
    move.l [MountedVolume::LISTED_DIRECTORY,a2],d1
    beq FromStart
    cmp.l d3,d1
    beq FromLast
    FromStart:
    clr.l [MountedVolume::LISTED_DIRECTORY,a2]
    move.l d3,d0
    suba.l a0,a0
    jsr [FindExactRecord,pc]
    bne Return
    move.l d3,[MountedVolume::LISTED_DIRECTORY,a2]
    clr.w [MountedVolume::LISTED_RECORD,a2]
    FromLast:
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    move.w d4,d1
    sub.w [MountedVolume::LISTED_RECORD,a2],d1
    jsr [GetTreeRecord,pc]
    beq CheckDirectory
    cmpi.w #ERROR_NO_RECORD,d0
    bne Failed
    NotFound:
    moveq #ERROR_NOT_IN_CATALOG,d0
    Failed:
    clr.l [MountedVolume::LISTED_DIRECTORY,a2]
    bra Return
    CheckDirectory:
    cmp.l [KEY_DIRECTORY,a0],d3
    bne NotFound
    move.w d4,[MountedVolume::LISTED_RECORD,a2]
    Return:
    adda.w #CATALOG_WORK_BYTES,a6
    movem.l [a6]+,d1/d3-d4/a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Moves a file or a directory to another directory.
;; In: d0 = the number of the directory that it is in, a0 = its name, d1 and a1 = the number and the name for the
;;   directory that it goes to, with a1 = 0 when d1 is that one's own number, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NOT_IN_CATALOG>, <ERROR_IN_CATALOG>, <ERROR_BAD_MOVE> or another error, zero = set when there
;;   is none, d2 = where the record is now
;; Keeps: d1, d3-d7, a0-a7
.proc MoveInCatalog
    move.l [a7]+,-[a6]
    movem.l d1/d3-d7/a0-a1/a3-a4,-[a6]
    bsr.w TakeCatalogWork
    clr.l [MountedVolume::LISTED_DIRECTORY,a2]
    move.l d1,d5
    move.l a1,d6
    move.l d0,d3
    movea.l a0,a3
    moveq #0,d2
    jsr [FindRecord,pc]
    bne.w Return

    ; D4 becomes the number of a directory that moves, or 0 for a file, and D7 the number of the one that it goes to.
    moveq #0,d4
    cmpi.b #DIRECTORY_RECORD,[a1]
    bne FindTarget
    move.l [DirectoryRecord::DIRECTORY,a1],d4
    FindTarget:
    move.l d5,d0
    movea.l d6,a0
    moveq #0,d2
    jsr [FindRecord,pc]
    bne.w Return
    cmpi.b #DIRECTORY_RECORD,[a1]
    beq IsDirectory
    move.w #ERROR_BAD_MOVE,d0
    bra.w Return

    ; Going up from there may not lead to the directory that moves.
    IsDirectory:
    move.l [DirectoryRecord::DIRECTORY,a1],d7
    tst.l d4
    beq Allowed
    cmpi.l #ROOT_DIRECTORY,d4
    beq IntoItself
    cmp.l d4,d7
    beq IntoItself
    GoUp:
    move.l [KEY_DIRECTORY,a0],d0
    cmp.l d4,d0
    beq IntoItself
    cmpi.l #ROOT_DIRECTORY,d0
    ble Allowed
    suba.l a0,a0
    moveq #0,d2
    jsr [FindRecord,pc]
    bne.w Return
    bra GoUp
    IntoItself:
    move.w #ERROR_BAD_MOVE,d0
    bra.w Return
    Allowed:
    move.l d3,d0
    movea.l a3,a0
    moveq #0,d2
    jsr [FindRecord,pc]
    bne.w Return
    cmp.l [KEY_DIRECTORY,a0],d7
    bne Copy
    move.l d2,d7
    bra.w Done

    ; Makes a copy of the record under the new key.
    Copy:
    move.l a1,-[a7]
    lea [a4],a1
    moveq #KEY_LENGTH_BYTES,d0
    add.b [a0],d0
    Trap BlockMove
    movea.l [a7]+,a0
    lea [WORK_RECORD,a4],a1
    move.w d1,d0
    ext.l d0
    Trap BlockMove
    lea [a4],a0
    move.l [KEY_DIRECTORY,a0],d4
    move.l d7,[KEY_DIRECTORY,a0]
    lea [WORK_RECORD,a4],a1
    moveq #FILE_RECORD_BYTES,d1
    cmpi.b #FILE_RECORD,[a1]
    beq Add
    moveq #CATALOG_RECORD_BYTES,d1
    move.l [Time].w,[DirectoryRecord::CHANGED,a1]
    Add:
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [AddTreeRecord,pc]
    beq Added
    cmpi.w #ERROR_SAME_RECORD,d0
    bne.w Return
    moveq #ERROR_IN_CATALOG,d0
    bne.w Return ; always

    ; D5 becomes the new directory's number, whose record is found by the number and the name that the call has.
    Added:
    move.l d2,d7
    move.l [KEY_DIRECTORY,a0],d0
    exg d5,d0
    movea.l d6,a0
    moveq #0,d2
    jsr [FindRecord,pc]
    bne.w Return
    addq.w #1,[DirectoryRecord::ENTRIES,a1]
    move.l [Time].w,[DirectoryRecord::CHANGED,a1]
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [UpdateTreeRecord,pc]
    bne.w Return
    lea [WORK_RECORD,a4],a1
    move.b [a1],d0
    move.l d5,d1
    moveq #1,d2
    bsr.w CountEntry::InRoot

    ; The old record goes.
    move.l d3,d0
    movea.l a3,a0
    moveq #0,d2
    jsr [FindRecord,pc]
    bne Return
    lea [a4],a0
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [RemoveTreeRecord,pc]
    bne Return
    lea [WORK_RECORD,a4],a1
    cmpi.b #DIRECTORY_RECORD,[a1]
    bne CountOld
    move.l [DirectoryRecord::DIRECTORY,a1],d0
    suba.l a0,a0
    moveq #0,d2
    jsr [FindExactRecord,pc]
    bne Return
    move.l d5,[ThreadRecord::DIRECTORY,a1]
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [UpdateTreeRecord,pc]
    bne Return
    CountOld:
    move.l d4,d0
    suba.l a0,a0
    moveq #0,d2
    jsr [FindRecord,pc]
    bne Return
    subq.w #1,[DirectoryRecord::ENTRIES,a1]
    move.l [Time].w,[DirectoryRecord::CHANGED,a1]
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [UpdateTreeRecord,pc]
    bne Return
    lea [WORK_RECORD,a4],a1
    move.b [a1],d0
    move.l d4,d1
    moveq #-1,d2
    bsr.w CountEntry::InRoot
    Done:
    clr.w d0
    move.l d7,d2
    jsr [DateVolume,pc]
    jsr [FlushCatalog,pc]
    Return:
    adda.w #CATALOG_WORK_BYTES,a6
    movem.l [a6]+,d1/d3-d7/a0-a1/a3-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Gives a file or a directory another name. One that only differs in its letters' case changes in place.
;; In: d0 = the number of the directory that it is in, d2 = where it was found the last time, or 0, a0 = its name,
;;   a1 = the new one, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NOT_IN_CATALOG>, <ERROR_IN_CATALOG> or another error, zero = set when there is none,
;;   d2 = where the record is now
;; Keeps: d1, d3-d7, a0-a7
.proc RenameInCatalog
    move.l [a7]+,-[a6]
    movem.l d1/d3-d7/a0-a1/a3-a4,-[a6]
    bsr.w TakeCatalogWork
    clr.l [MountedVolume::LISTED_DIRECTORY,a2]
    move.l d0,d3
    movea.l a0,a3
    move.l a1,d5
    jsr [FindRecord,pc]
    bne.w Return
    move.l d2,d4
    move.w d1,d6
    movea.l a1,a0
    lea [WORK_RECORD,a4],a1
    move.w d6,d0
    ext.l d0
    Trap BlockMove
    lea [a4],a1
    move.l [KEY_DIRECTORY,a1],d0
    movea.l d5,a0
    jsr [MakeCatalogKey,pc]
    movea.l a1,a0
    lea [WORK_RECORD,a4],a1
    move.w d6,d1
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [AddTreeRecord,pc]
    beq RemoveOld
    cmpi.w #ERROR_SAME_RECORD,d0
    bne.w Return

    ; There is one with the new name. Is it this one?
    lea [a4],a1
    move.l [KEY_DIRECTORY,a1],d0
    movea.l d5,a0
    moveq #0,d2
    jsr [FindRecord,pc]
    bne.w Return
    move.l d2,d7
    move.l a0,d6
    lea [WORK_RECORD,a4],a0
    move.b [a0],d0
    cmp.b [a1],d0
    bne Other
    cmpi.b #DIRECTORY_RECORD,d0
    bne CompareFiles
    move.l [DirectoryRecord::DIRECTORY,a1],d1
    cmp.l [DirectoryRecord::DIRECTORY,a0],d1
    beq IsSame
    bra Other
    CompareFiles:
    move.l [FileRecord::FILE,a1],d1
    cmp.l [FileRecord::FILE,a0],d1
    beq IsSame
    Other:
    moveq #ERROR_IN_CATALOG,d0
    bra Return
    IsSame:
    movea.l d6,a1
    lea [KEY_NAME,a1],a1
    movea.l d5,a0
    jsr [CopyName,pc]
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [UpdateTreeRecord,pc]
    bra RenameThread
    RemoveOld:
    move.l d2,d7
    move.l d3,d0
    movea.l a3,a0
    move.l d4,d2
    jsr [FindRecord,pc]
    .if SE_ROM
    bne Return
    .else
    bne.w Return
    .endif
    lea [a4],a0
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    moveq #0,d2
    jsr [RemoveTreeRecord,pc]
    bne Return
    RenameThread:
    lea [WORK_RECORD,a4],a1
    cmpi.b #DIRECTORY_RECORD,[a1]
    bne Done
    move.l [DirectoryRecord::DIRECTORY,a1],d0
    suba.l a0,a0
    .if SE_ROM
    moveq #0,d2
    .else
    clr.l d2
    .endif
    jsr [FindExactRecord,pc]
    bne Return
    movea.l d5,a0
    lea [ThreadRecord::NAME,a1],a1
    jsr [CopyName,pc]
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [UpdateTreeRecord,pc]
    Done:
    clr.w d0
    move.l d7,d2
    jsr [DateVolume,pc]
    jsr [FlushCatalog,pc]
    Return:
    adda.w #CATALOG_WORK_BYTES,a6
    movem.l [a6]+,d1/d3-d7/a0-a1/a3-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Notes that a record of the catalog has changed in the cache's buffer, and has <FlushCatalog> write it: where
;; <FindInCatalog> found it.
;; In: d2 = where it is, a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a2, a5-a7
.proc UpdateInCatalog
    move.l [a7]+,-[a6]
    movem.l d1-d2/a0-a1,-[a6]
    .if SE_ROM
    bsr TakeCatalogWork
    .else
    bsr.w TakeCatalogWork
    .endif
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [UpdateTreeRecord,pc]
    beq Good
    cmpi.w #ERROR_NO_RECORD,d0
    bne Return
    moveq #ERROR_NOT_IN_CATALOG,d0
    bra Return
    Good:
    jsr [DateVolume,pc]
    jsr [FlushCatalog,pc]
    Return:
    adda.w #CATALOG_WORK_BYTES,a6
    movem.l [a6]+,d1-d2/a0-a1
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Makes room on the second stack for a key and a record, <CATALOG_WORK_BYTES>.
;; In: a6 = the second stack
;; Out: a4 = the room, a6 = the same
;; Keeps: d0-d7, a0-a3, a5
.proc TakeCatalogWork
    move.l [TakeCatalogWorkVector].w,-[a7]
    rts
    Routine:
    suba.w #CATALOG_WORK_BYTES,a6
    movea.l a6,a4
    rts
.endproc

;; Counts a file or a directory that comes or goes, in what the volume has.
;; In: d0 = <DIRECTORY_RECORD> or <FILE_RECORD>, a byte, d1 = the number of the directory that it is in, d2 = 1, or -1
;;   for one that goes, a2 = the volume
;; Keeps: d0-d7, a0-a7
.proc CountEntry
    cmpi.b #DIRECTORY_RECORD,d0
    bne IsFile
    add.l d2,[MountedVolume::DIRECTORIES,a2]
    bra InRoot
    IsFile:
    add.l d2,[MountedVolume::FILES,a2]

    ;; The same for only those in the root directory, for one that moves.
    InRoot:
    cmpi.l #ROOT_DIRECTORY,d1
    bne Done
    cmpi.b #DIRECTORY_RECORD,d0
    bne FileInRoot
    add.w d2,[MountedVolume::ROOT_DIRECTORIES,a2]
    bra Done
    FileInRoot:
    add.w d2,[MountedVolume::ROOT_FILES,a2]
    Done:
    rts
.endproc

;; Makes a key for the catalog.
;; In: d0 = a directory's number, a0 = a name, or 0 for an empty one, a1 = where the key goes
;; Keeps: d0-d7, a0-a7
.proc MakeCatalogKey
    movem.l d0/a0-a1,-[a7]
    move.b #SHORT_KEY_LENGTH,[a1]
    clr.b [1,a1]
    move.l d0,[KEY_DIRECTORY,a1]
    clr.b [KEY_NAME,a1]
    move.l a0,d0
    beq Done
    move.l a1,-[a7]
    lea [KEY_NAME,a1],a1
    bsr.w CopyName
    move.b [a1],d0
    movea.l [a7]+,a1
    add.b d0,[a1]
    Done:
    movem.l [a7]+,d0/a0-a1
    rts
.endproc

;; Has <FlushTree> write the changed blocks of a volume's catalog, and writes the volume's information when the catalog
;; has grown.
;; In: a2 = the volume, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a2, a4-a7
.proc FlushCatalog
    move.l [a7]+,-[a6]
    movem.l d1/a1,-[a6]
    move.w [MountedVolume::CATALOG_FILE,a2],d1
    move.w d1,d0
    jsr [FlushTree,pc]
    bne Return
    movea.l [FCBSPtr].w,a1
    btst #FILE_CHANGED_BIT,[OpenFileEntry::FLAGS,a1,d1.w]
    beq Good
    jsr [MarkVolumeChanged,pc]
    jsr [WriteVolumeInformation,pc]
    bne Return
    Good:
    clr.w d0
    Return:
    movem.l [a6]+,d1/a1
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Compares two keys of the catalog, for the trees' routines: by the directory's number, and then the name.
;; In: a0 = one key, a1 = the other
;; Out: d0 = -1 when the first is before the second, 0 when they are the same, or 1, a word, zero and negative = as d0
;; Keeps: d1-d7, a0-a7
.proc CompareCatalogKeys
    movem.l d1-d2/a0-a3,-[a7]
    movea.l a0,a2
    movea.l a1,a3
    move.l [KEY_DIRECTORY,a2],d0
    cmp.l [KEY_DIRECTORY,a3],d0
    bhi After
    .if SE_ROM
    bcs Before
    .else
    bcs.w Before
    .endif
    lea [KEY_NAME,a2],a0
    lea [KEY_NAME,a3],a1
    moveq #0,d0
    move.b [a0]+,d0
    swap d0
    move.b [a1]+,d0
    Trap RelString
    beq Same
    bgt After
    Before:
    moveq #-1,d0
    bra Return
    Same:
    moveq #0,d0
    bra Return
    After:
    moveq #1,d0
    Return:
    movem.l [a7]+,d1-d2/a0-a3
    tst.w d0
    rts
.endproc

;; <FindExactRecord>, but for an empty name it finds the directory's own record, and not its <ThreadRecord>.
;; In: d0 = a directory's number, d2 = where the record was found the last time, or 0, a0 = a name, or 0 for an empty
;;   one, a2 = the volume, a4 = room for a key, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NOT_IN_CATALOG> or another error, zero = set when there is none, d1 = the record's bytes, a
;;   word, d2 = where it is, a0 = its key, a1 = the record
;; Keeps: d3-d7, a2-a7
.proc FindRecord
    move.l [a7]+,-[a6]
    jsr [FindExactRecord,pc]
    bne Return
    cmpi.b #THREAD_RECORD,[a1]
    bne Return
    lea [ThreadRecord::NAME,a1],a0
    move.l [ThreadRecord::DIRECTORY,a1],d0
    .if SE_ROM
    bsr.w FindExactRecord
    .else
    jsr [FindExactRecord,pc]
    .endif
    Return:
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Finds a record of the catalog by its key.
;; In: d0 = a directory's number, d2 = where the record was found the last time, or 0, a0 = a name, or 0 for an empty
;;   one, a2 = the volume, a4 = room for a key, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NOT_IN_CATALOG> or another error, zero = set when there is none, d1 = the record's bytes, a
;;   word, d2 = where it is, a0 = its key, a1 = the record
;; Keeps: d3-d7, a2-a7
.proc FindExactRecord
    .if SE_ROM
    move.l [FindExactRecordVector].w,-[a7]
    rts
    Routine:
    .endif
    move.l [a7]+,-[a6]
    lea [a4],a1
    jsr [MakeCatalogKey,pc]
    move.l a0,d0
    bne Find
    .if SE_ROM
    moveq #0,d2
    .else
    clr.l d2
    .endif
    Find:
    lea [a4],a0
    move.w [MountedVolume::CATALOG_FILE,a2],d0
    jsr [FindTreeRecord,pc]
    beq Return
    cmpi.w #ERROR_NO_RECORD,d0
    bne Return
    moveq #ERROR_NOT_IN_CATALOG,d0
    .if SE_ROM = 0
    nop
    .endif
    Return:
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Copies a name, as much as fits <FILE_NAME_LENGTH>.
;; In: a0 = the name, a1 = where the copy goes
;; Keeps: d0-d7, a0-a7
.proc CopyName
    movem.l d0-d1/a0-a1,-[a7]
    moveq #0,d0
    move.b [a0]+,d0
    moveq #FILE_NAME_LENGTH,d1
    cmp.w d1,d0
    ble Copy
    move.w d1,d0
    Copy:
    move.b d0,[a1]+
    Trap BlockMove
    movem.l [a7]+,d0-d1/a0-a1
    rts
.endproc
