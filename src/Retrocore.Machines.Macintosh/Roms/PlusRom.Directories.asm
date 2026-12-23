; retrocore: style=strict
;; Macintosh Plus and SE ROMs: finding volumes, and working directories ($4035FC-$403DA9 and $405082-$405843)
;;
;; A call says which volume or directory it is about in one of these ways:
;;
;; - by name, when the name starts with a volume's and a colon. <SplitVolumeName> takes that off;
;; - by a number in <IoParam::VOLUME>: above 0 a drive, 0 the default directory, a working directory from
;;   <LAST_WORKING_DIRECTORY> down, and a volume from there up to -1.
;;
;; A working directory is a number for a directory, so that programs from before there were directories can use one
;; where they expect a volume. The table at <WorkingDirectories> has one entry for each, a <WorkingDirectory>. The first
;; is the default directory and the second the File Manager's own, for the directory in which it is looking for a file.
;; That can be one after the other of those at <SearchPath>, which <SetUpSearch> lists.
;;
;; *Inside Macintosh*, Volume IV (INSIDEMAC4), has the calls.

;; The result when a directory isn't there, or is a file.
;; Also: dirNFErr (INSIDEMAC4)
ERROR_NO_DIRECTORY = -120

;; The result when the table of working directories is full.
;; Also: tmwdoErr (INSIDEMAC4)
ERROR_TOO_MANY_DIRECTORIES = -121

;; The bytes of a working directory's entry, <WorkingDirectory>.
DIRECTORY_ENTRY_BYTES = 16

;; The place of the second working directory's entry, for the directory in which the File Manager looks for a file.
SEARCHED_DIRECTORY = DEFAULT_DIRECTORY + DIRECTORY_ENTRY_BYTES

;; Before <SearchPath>'s table, where the search is: the place of the directory, a word, or not above 0 before the table
;; is made.
SEARCH_PLACE = -2

;; Before <SearchPath>'s table, a routine that a program gave <SetSearchPath> to change the table, or 0.
SEARCH_ROUTINE = -6

;; Where the first directory is in <SearchPath>'s table, after the word with its size.
FIRST_SEARCH = 2

;; The words of <SearchPath>'s table for eight directories.
SEARCH_WORDS = 24

;; Of the call that sets a search path, <IoParam::DIRECTORY_INDEX>'s bit to have files looked for along it.
SEARCH_BIT = 0

;; In <VolumeParam::ATTRIBUTES>, set for the default volume.
DEFAULT_VOLUME_BIT = 5

;; The most characters of a volume's name.
VOLUME_NAME_LENGTH = 27

;; The most blocks that a call of the flat file system's tells, for programs that work out the bytes from them.
FLAT_CALL_BLOCKS = $7C00

;; The number of the system trap that has <FindVolumeByNumber>, in <SystemTable>.
FIND_VOLUME_TRAP = $DE

;; The bytes of what the Finder keeps with a volume.
FINDER_BYTES = 32

;; Writes out what of a volume and its files has changed: the FlushVol trap. <UnmountVolume> is the same, but closes
;; them.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc FlushVolumeCall
    bsr.w StartFileCall
    st [KeepsOpen].w
    Flush:
    bsr FindCallVolume
    bne Finish
    bsr CheckOwnVolume
    bne Finish
    bsr FlushVolumeFiles
    bne Finish
    bsr.w IsHierarchical
    beq Hierarchical
    bsr.w FlushFlatVolume
    bra Finish
    Hierarchical:
    tst.w [MountedVolume::DRIVE,a2]
    beq Written
    bsr.w FlushVolume
    bne Finish
    Written:
    tst.b [KeepsOpen].w
    bne Good
    bsr.w RemoveVolume
    Good:
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Is a volume one of the ROM's own file systems?
;; In: a2 = the volume
;; Out: d0 = 0, or <ERROR_EXTERNAL>, zero = set when it is
;; Keeps: d1-d7, a0-a7
.proc CheckOwnVolume
    .if SE_ROM
    move.l [CheckOwnVolumeVector].w,-[a7]
    rts
    Routine:
    .endif
    move.w [MountedVolume::FILE_SYSTEM,a2],d0
    beq Done
    moveq #ERROR_EXTERNAL,d0
    Done:
    rts
.endproc

;; Finds the volume, and the directory, that a call names or gives the number of. <CallVolume> has it too. Unless the
;; name had the volume's, <SearchPath> is set up for the call.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, zero = set when there is none, a2 = the volume, a3 = the entry of the directory to look in,
;;   which is <SEARCHED_DIRECTORY>'s when there is a search, or 0 for the volume's root, d3 = the length of the volume's
;;   name when the call has it, and 0 when it went by the number, a4 = what of the name is left, d2 = its length, a
;;   word. Without a name, or with an empty one, A4 and D2 are both <IoParam::NAME>
;; Keeps: d1, d4-d7, a0, a1, a5-a7
.proc FindCallVolume
    .if SE_ROM
    move.l [FindCallVolumeVector].w,-[a7]
    rts
    Routine:
    .endif
    move.l [IoParam::NAME,a0],d2
    movea.l d2,a4
    beq ByNumber
    tst.b [a4]
    bne.w SplitCallName

    ; Through the dispatch table's entry for <FindVolumeByNumber>, so that a program can put its own in front.
    ByNumber:
    move.l [SystemTable + 4 * FIND_VOLUME_TRAP].w,-[a7]
    rts
.endproc

;; Finds the volume of a call by the number in <IoParam::VOLUME>, and sets up <SearchPath>. Goes on into <SetUpSearch>.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, zero = set when there is none, a2 = the volume, a3 = the entry of the directory to look in,
;;   which is <SEARCHED_DIRECTORY>'s when there is a search, or 0 for the volume's root, d3 = 0
;; Keeps: d2, d4-d7, a0, a1, a4-a7
.proc FindVolumeByNumber
    moveq #0,d3
    suba.l a3,a3
    move.w [IoParam::VOLUME,a0],d0
    beq Default
    bmi Negative
    bsr.w FindVolumeInDrive
    bra Found
    Negative:
    cmpi.w #LAST_WORKING_DIRECTORY,d0
    ble WorkingNumber
    bsr.w FindVolume
    bra Found
    WorkingNumber:
    bsr.w FindVolumeOfDirectory
    Found:
    beq SetUpSearch
    NoVolume:
    moveq #ERROR_NO_VOLUME,d0
    rts
    Default:
    move.l [DefVCBPtr].w,d0
    beq NoVolume
    movea.l d0,a2
    movea.l [WorkingDirectories].w,a3
    addq.l #DEFAULT_DIRECTORY,a3
.endproc

;; Makes the list of the directories in which a call looks for its file, and has <SEARCHED_DIRECTORY> be the one that it
;; is to look at now. The call comes here again for each: <SEARCH_PLACE> tells which is next. The directories are the
;; call's own, that of <BootDrive> if it is on the same volume, and the one with the System.
;; In: a0 = the parameter block, a2 = the volume, a3 = the working directory's entry, or 0 for the volume's root
;; Out: d0 = 0, or <ERROR_NO_VOLUME> when the volume of the directory in the list isn't there, zero = set when there is
;;   none, a2, a3 = as they were, or the volume and <SEARCHED_DIRECTORY>'s entry when there is a search
;; Keeps: d1-d7, a0, a1, a4-a7
.proc SetUpSearch
    moveq #0,d0
    move.l a2,[CallVolume].w
    btst #NO_SEARCH_BIT,[FileFlags].w
    bne Clear
    btst #NO_SEARCH_NOW_BIT,[FileFlags].w
    beq CheckCall

    ; No search: clears the table.
    Clear:
    move.l a4,-[a7]
    movea.l [SearchPath].w,a4
    addq.l #FIRST_SEARCH,a4
    moveq #SEARCH_WORDS - 1,d0
    ClearWord:
    clr.w [a4]+
    dbf d0,ClearWord
    movea.l [a7]+,a4
    NoSearch:
    moveq #0,d0
    rts

    ; A call of the hierarchical file system that says which directory gets no search.
    CheckCall:
    btst #HIERARCHICAL_BIT,[IoParam::TRAP,a0]
    beq Search
    tst.l [IoParam::DIRECTORY,a0]
    bne NoSearch
    Search:
    movem.l d2/d4/a1/a4,-[a7]
    movea.l [SearchPath].w,a4
    move.w [SEARCH_PLACE,a4],d4
    bgt TakeDirectory
    moveq #FIRST_SEARCH,d4
    move.w [MountedVolume::NUMBER,a2],d2
    move.l a3,d0
    beq Root
    move.l [WorkingDirectory::DIRECTORY,a3],d0
    bra AddOwn
    Root:
    moveq #ROOT_DIRECTORY,d0
    AddOwn:
    bsr AddSearchDirectory
    bsr.w IsHierarchical
    bne EndTable
    move.w [BootDrive].w,d0
    bge AddSystem
    cmpi.w #LAST_WORKING_DIRECTORY,d0
    bgt AddSystem
    bsr.w FindVolumeOfDirectory
    bne AddSystem
    cmp.w [MountedVolume::NUMBER,a2],d2
    bne AddSystem
    move.l [WorkingDirectory::DIRECTORY,a3],d0
    bsr AddSearchDirectory
    AddSystem:
    movea.l [CallVolume].w,a2
    move.l [MountedVolume::FINDER,a2],d0
    beq EndTable
    bsr AddSearchDirectory

    ; A 0 ends the table. The program's routine may change it.
    EndTable:
    clr.w [0,a4,d4.w]
    moveq #FIRST_SEARCH,d4
    move.w d4,[SEARCH_PLACE,a4]
    move.l [SEARCH_ROUTINE,a4],d0
    beq TakeDirectory
    movea.l d0,a1
    jsr [a1]
    TakeDirectory:
    move.w [0,a4,d4.w],d0
    bsr.w FindVolume
    bne Return
    movea.l [WorkingDirectories].w,a3
    adda.w #SEARCHED_DIRECTORY,a3
    move.l a2,[a3]
    move.l [2,a4,d4.w],[WorkingDirectory::DIRECTORY,a3]
    clr.l [WorkingDirectory::HINT,a3]
    clr.l [WorkingDirectory::OWNER,a3]
    moveq #0,d0
    Return:
    movem.l [a7]+,d2/d4/a1/a4
    rts
.endproc

;; Adds a directory to <SearchPath>'s table, if it isn't 0 and not in it already.
;; In: d0 = the directory's number, d2 = its volume's reference number, a word, d4 = the place after the table's last,
;;   a4 = the table
;; Out: d4 = as it was, or the next place
;; Keeps: d1-d3, d5-d7, a0-a7
.proc AddSearchDirectory
    move.l d4,-[a7]
    moveq #FIRST_SEARCH,d4
    Compare:
    cmp.l [a7],d4
    bcc Add
    cmp.w [0,a4,d4.w],d2
    bne Next
    cmp.l [2,a4,d4.w],d0
    beq Known
    Next:
    addq.w #SEARCH_ENTRY_BYTES,d4
    cmp.w [a4],d4
    bcs Compare
    Known:
    moveq #0,d0
    Add:
    move.l [a7]+,d4
    tst.l d0
    beq Done
    move.w d2,[0,a4,d4.w]
    move.l d0,[2,a4,d4.w]
    addq.w #SEARCH_ENTRY_BYTES,d4
    Done:
    rts
.endproc

;; <SplitVolumeName> with a call's name. Goes on into it.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, and the rest as for <SplitVolumeName>
.proc SplitCallName
    move.l [IoParam::NAME,a0],d2
.endproc

;; Finds the volume that a name starts with, up to a colon. A name without a colon, or that starts with one, has none,
;; and the call's number tells the volume.
;; In: d2 = the name, a0 = the parameter block
;; Out: d0 = 0, or <ERROR_BAD_NAME> when the name is empty, or <ERROR_NO_VOLUME>, zero = set when there is none,
;;   a2 = the volume, a3 = 0 for the volume's root, or as <FindVolumeByNumber> has it, d3 = the length of the volume's
;;   name, or 0 when the number told, a4 = what of the name is left, d2 = its length, a word
;; Keeps: d1, d4-d7, a0, a1, a5-a7
.proc SplitVolumeName
    movem.l d4-d6/a0-a1,-[a7]
    tst.l d2
    beq BadName
    movea.l d2,a4
    moveq #0,d2
    movea.l d2,a3
    move.b [a4]+,d2
    beq BadName
    moveq #0,d3
    NextCharacter:
    move.b [0,a4,d3.w],d4
    cmpi.b #':',d4
    beq Colon
    addq.w #1,d3
    cmp.w d3,d2
    bne NextCharacter
    bra ByNumber
    Colon:
    sub.l d3,d2
    subq.w #1,d2
    movea.l a4,a1
    adda.l d3,a4
    .if SE_ROM
    addq.l #1,a4
    .else
    adda.l #1,a4
    .endif
    tst.w d3
    bgt ByName
    ByNumber:
    bsr.w FindCallVolume::ByNumber
    Return:
    movem.l [a7]+,d4-d6/a0-a1
    tst.w d0
    rts
    BadName:
    moveq #ERROR_BAD_NAME,d0
    bra Return

    ; The volumes with a name as long as that, without regard to capitals.
    ByName:
    move.l [VCBQHdr + Queue::HEAD].w,d0
    Compare:
    beq NoVolume
    movea.l d0,a2
    lea [MountedVolume::NAME,a2],a0
    moveq #0,d0
    move.b [a0]+,d0
    swap d0
    move.w d3,d0
    Trap CmpString
    bne Next
    move.l a2,[CallVolume].w
    bra Return
    Next:
    move.l [a2],d0
    bne Compare
    NoVolume:
    moveq #ERROR_NO_VOLUME,d0
    bra Return
.endproc

;; Has files looked for in <SearchPath>'s directories, or not, and sets the routine that changes them: the SetSearchPath
;; call.
;; In: a0 = the parameter block: <IoParam::DIRECTORY_INDEX>'s <SEARCH_BIT> is set for a search, and
;;   <IoParam::MISCELLANEOUS> has the routine, 0 for none, or less to leave it, d1 = the trap word
;; Out: d0 = 0
.proc SetSearchPath
    bsr.w StartFileCall
    move.l [IoParam::MISCELLANEOUS,a0],d0
    bmi SetFlag
    movea.l [SearchPath].w,a1
    move.l d0,[SEARCH_ROUTINE,a1]
    SetFlag:
    move.w [IoParam::DIRECTORY_INDEX,a0],d0
    bclr #NO_SEARCH_BIT,[FileFlags].w
    btst #SEARCH_BIT,d0
    bne Done
    bset #NO_SEARCH_BIT,[FileFlags].w
    Done:
    moveq #0,d0
    bra.w FinishFileCall
.endproc

;; Tells about a volume: the GetVolInfo trap. The numbers of blocks that a call of the flat file system's gets are at
;; most <FLAT_CALL_BLOCKS>. <OldGetVolumeInformation> is an earlier version.
;; In: a0 = the parameter block. <IoParam::VOLUME_INDEX> above 0 is for the volume in that place in the queue, 0 to go
;;   by the number in <IoParam::VOLUME>, and below 0 by the name too, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too, and the parameter block as in <VolumeParam>
.proc GetVolumeInformation
    bsr.w StartFileCall
    move.w [IoParam::VOLUME_INDEX,a0],d2
    bgt ByIndex
    beq ByNumber
    bsr.w FindCallVolume
    bra Found
    ByNumber:
    bsr.w FindCallVolume::ByNumber
    Found:
    bne.w Finish
    bra Copy
    ByIndex:
    moveq #0,d3
    clr.w [IoParam::VOLUME,a0]
    move.l [VCBQHdr + Queue::HEAD].w,d1
    NextVolume:
    beq.w GetVolume::NoVolume
    subq.w #1,d2
    movea.l d1,a2
    beq Copy
    move.l [a2],d1
    bra NextVolume
    Copy:
    moveq #MountedVolume::FREE_BLOCKS - MountedVolume::CREATED,d0
    CopyWord:
    move.w [MountedVolume::CREATED,a2,d0.w],[VolumeParam::CREATED,a0,d0.w]
    subq.w #2,d0
    bpl CopyWord

    ; Are files of the volume's open, other than the hierarchical one's own two?
    bset #FILES_OPEN_BIT,[VolumeParam::ATTRIBUTES + 1,a0]
    bsr.w FirstFileEntry
    CheckFile:
    cmpa.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    bne NextFile
    bsr.w IsHierarchical
    bne CheckDefault
    move.l [OpenFileEntry::FILE,a1,d1.w],d0
    cmpi.l #FIRST_FILE_NUMBER,d0
    .if SE_ROM
    bcc CheckDefault
    .else
    bcc.w CheckDefault
    .endif
    NextFile:
    bsr.w NextFileEntry
    bcs CheckFile
    bclr #FILES_OPEN_BIT,[VolumeParam::ATTRIBUTES + 1,a0]
    CheckDefault:
    bclr #DEFAULT_VOLUME_BIT,[VolumeParam::ATTRIBUTES + 1,a0]
    cmpa.l [DefVCBPtr].w,a2
    bne CheckDirectory
    bset #DEFAULT_VOLUME_BIT,[VolumeParam::ATTRIBUTES + 1,a0]

    ; For a working directory's number, the entries are that directory's. They stay the root's when that isn't in the
    ; catalog.
    CheckDirectory:
    suba.l a3,a3
    tst.w [IoParam::VOLUME_INDEX,a0]
    bgt SetNumber
    tst.w d3
    bne SetNumber
    move.w [IoParam::VOLUME,a0],d1
    bgt SetNumber
    blt Negative
    moveq #DEFAULT_DIRECTORY,d1
    bra CountDirectory
    Negative:
    cmpi.w #LAST_WORKING_DIRECTORY,d1
    bgt SetNumber
    subi.w #WORKING_DIRECTORY_BASE,d1
    CountDirectory:
    movea.l [WorkingDirectories].w,a3
    adda.w d1,a3
    bsr.w CheckOnline
    bne SetNumber
    movem.l a0-a1,-[a6]
    movea.l [WorkingDirectories].w,a1
    move.l [WorkingDirectory::DIRECTORY,a1,d1.w],d0
    cmpi.l #ROOT_DIRECTORY,d0
    beq KeepCount
    move.l [WorkingDirectory::HINT,a1,d1.w],d2
    suba.l a0,a0
    jsr [FindInCatalog,pc]
    bne KeepCount
    move.w [DirectoryRecord::ENTRIES,a1],d0
    movem.l [a6]+,a0-a1
    move.w d0,[VolumeParam::ROOT_FILES,a0]
    bra SetNumber
    KeepCount:
    movem.l [a6]+,a0-a1
    SetNumber:
    tst.w d3
    bne VolumeNumber
    tst.w [IoParam::VOLUME,a0]
    blt CopyName
    VolumeNumber:
    move.w [MountedVolume::NUMBER,a2],[IoParam::VOLUME,a0]
    CopyName:
    bsr.w CopyVolumeName
    bsr.w IsHierarchical
    bne CheckCall
    move.w [MountedVolume::EXTENTS_BLOCKS,a2],d0
    sub.w d0,[VolumeParam::BLOCKS,a0]
    move.w [MountedVolume::CATALOG_BLOCKS,a2],d0
    sub.w d0,[VolumeParam::BLOCKS,a0]
    CheckCall:
    btst #HIERARCHICAL_BIT,[IoParam::TRAP,a0]
    bne Hierarchical
    move.w #FLAT_CALL_BLOCKS,d0
    cmp.w [VolumeParam::BLOCKS,a0],d0
    bhi Checked
    move.w d0,[VolumeParam::BLOCKS,a0]
    cmp.w [VolumeParam::FREE_BLOCKS,a0],d0
    bhi Checked
    move.w d0,[VolumeParam::FREE_BLOCKS,a0]
    Checked:
    bra CheckOwner
    Hierarchical:
    move.w [MountedVolume::NUMBER,a2],[IoParam::VOLUME,a0]
    move.w [MountedVolume::KIND,a2],[VolumeParam::KIND,a0]
    move.w [MountedVolume::DRIVE,a2],[VolumeParam::DRIVE,a0]
    move.w [MountedVolume::DRIVER,a2],[VolumeParam::DRIVER,a0]
    move.w [MountedVolume::FILE_SYSTEM,a2],[VolumeParam::FILE_SYSTEM,a0]
    clr.l [VolumeParam::FILES,a0]
    move.w [MountedVolume::ROOT_FILES,a2],[VolumeParam::FILES + 2,a0]
    clr.l [VolumeParam::DIRECTORIES,a0]
    move.w #1,[VolumeParam::DIRECTORIES + 2,a0]
    bsr.w IsHierarchical
    bne Good
    move.l [MountedVolume::BACKED_UP,a2],[VolumeParam::BACKED_UP,a0]
    move.w [MountedVolume::SEQUENCE,a2],[VolumeParam::SEQUENCE,a0]
    move.l [MountedVolume::WRITES,a2],[VolumeParam::WRITES,a0]
    move.l [MountedVolume::FILES,a2],[VolumeParam::FILES,a0]
    move.l [MountedVolume::DIRECTORIES,a2],[VolumeParam::DIRECTORIES,a0]
    move.l a0,-[a7]
    lea [IoParam::SYSTEM_DIRECTORY,a0],a1
    lea [MountedVolume::FINDER,a2],a0
    moveq #FINDER_BYTES,d0
    Trap BlockMove
    movea.l [a7]+,a0
    CheckOwner:
    move.l a2,[CallVolume].w
    bsr.w IsHierarchical
    bne Good
    bsr.w CheckOwnVolume
    bne Finish
    Good:
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Changes when a volume was made, whether it is locked, which it can't undo, and its name, and for a hierarchical one
;; the clump's size, the backup's date and number and what the Finder keeps: the SetVolInfo call. The volume goes by its
;; number. The date of the last change that the call has is lost, as it becomes now.
;; In: a0 = the parameter block, as in <VolumeParam>, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc SetVolInfo
    bsr.w StartFileCall
    bsr.w FindCallVolume::ByNumber
    bne Finish
    bsr.w CheckVolumeWritable
    bne Finish
    bsr.w CheckOnline
    bne Finish
    move.l [VolumeParam::CREATED,a0],[MountedVolume::CREATED,a2]
    move.l [VolumeParam::CHANGED,a0],[MountedVolume::CHANGED,a2]
    move.w [VolumeParam::ATTRIBUTES,a0],d0
    andi.w #1 << LOCKED_BY_SOFTWARE_BIT,d0
    move.w [MountedVolume::ATTRIBUTES,a2],d1
    andi.w #(1 << LOCKED_BY_SOFTWARE_BIT) - 1,d1
    or.w d0,d1
    move.w d1,[MountedVolume::ATTRIBUTES,a2]
    bsr.w IsHierarchical
    bne SetName
    move.l [VolumeParam::CLUMP_BYTES,a0],[MountedVolume::CLUMP_BYTES,a2]
    move.l [VolumeParam::BACKED_UP,a0],[MountedVolume::BACKED_UP,a2]
    move.w [VolumeParam::SEQUENCE,a0],[MountedVolume::SEQUENCE,a2]
    move.l a0,-[a7]
    lea [IoParam::SYSTEM_DIRECTORY,a0],a0
    lea [MountedVolume::FINDER,a2],a1
    moveq #FINDER_BYTES,d0
    Trap BlockMove
    movea.l [a7]+,a0
    SetName:
    move.l [IoParam::NAME,a0],d0
    beq Mark
    movea.l d0,a1
    bsr SetVolumeName
    Mark:
    bsr.w MarkVolumeChanged
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Gives a volume another name, up to a colon and <VOLUME_NAME_LENGTH> characters, in its information.
;; In: a1 = the name, a2 = the volume
;; Out: d0 = the length, a word
;; Keeps: d1-d7, a0-a7
.proc SetVolumeName
    movem.l a1-a2,-[a7]
    lea [MountedVolume::NAME,a2],a2
    moveq #1,d0
    Next:
    cmp.b [a1],d0
    bgt End
    cmpi.b #':',[0,a1,d0.w]
    beq End
    cmpi.b #VOLUME_NAME_LENGTH,d0
    bgt End
    move.b [0,a1,d0.w],[0,a2,d0.w]
    addq.w #1,d0
    bra Next
    End:
    subq.w #1,d0
    move.b d0,[a2]
    movem.l [a7]+,a1-a2
    bsr.w MarkVolumeChanged
    rts
.endproc

;; Can a volume be written?
;; In: a2 = the volume
;; Out: d0 = 0, or <ERROR_LOCKED_VOLUME> or <ERROR_LOCKED_DISK>, zero = set when it can
;; Keeps: d1-d7, a0-a7
.proc CheckVolumeWritable
    moveq #ERROR_LOCKED_VOLUME,d0
    tst.w [MountedVolume::ATTRIBUTES,a2]
    bmi Done
    moveq #ERROR_LOCKED_DISK,d0
    tst.b [MountedVolume::ATTRIBUTES + 1,a2]
    bmi Done
    moveq #0,d0
    Done:
    rts
.endproc

;; Tells the default volume's name and number: the GetVol trap, which is <GetDefaultDirectory> with the trap word's
;; <HIERARCHICAL_BIT>.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or <ERROR_NO_VOLUME>, which <IoParam::RESULT> has too
.proc GetVolume
    btst #HIERARCHICAL_BIT,d1
    bne.w GetDefaultDirectory
    bsr.w StartFileCall
    move.l [DefVCBPtr].w,d0
    beq NoVolume
    movea.l d0,a2
    move.w [DefaultNumber].w,[IoParam::VOLUME,a0]
    bsr CopyVolumeName
    Finish:
    bra.w FinishFileCall
    NoVolume:
    moveq #ERROR_NO_VOLUME,d0
    bra Finish
.endproc

;; Copies a volume's name to where the caller wants it, if it does and that is in memory below <BufPtr>, or in the
;; Macintosh SE below <MemTop>.
;; In: a0 = the parameter block, a2 = the volume
;; Out: d0 = 0, zero = set
;; Keeps: d1-d7, a0-a7
.proc CopyVolumeName
    movem.l a1-a2,-[a7]
    lea [MountedVolume::NAME,a2],a2
    move.l [IoParam::NAME,a0],d0
    beq Done
    and.l [Lo3Bytes].w,d0
    .if SE_ROM
    cmp.l [MemTop].w,d0
    .else
    cmp.l [BufPtr].w,d0
    .endif
    bgt Done
    movea.l d0,a1
    moveq #0,d0
    move.b [a2],d0
    Next:
    move.b [a2]+,[a1]+
    dbf d0,Next
    Done:
    movem.l [a7]+,a1-a2
    moveq #0,d0
    rts
.endproc

;; Makes a volume or a working directory the default one: the SetVol trap, which is <ChangeDirectory> with the trap
;; word's <HIERARCHICAL_BIT>.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc SetVolume
    btst #HIERARCHICAL_BIT,d1
    bne ChangeDirectory
    bsr.w StartFileCall
    bsr.w FindCallVolume
    bne Finish
    move.w [MountedVolume::NUMBER,a2],d0
    tst.w d3
    bne SetNumber
    tst.w [IoParam::VOLUME,a0]
    bgt SetNumber
    move.w [IoParam::VOLUME,a0],d0
    beq SetDirectory
    SetNumber:
    move.w d0,[DefaultNumber].w
    SetDirectory:
    moveq #ROOT_DIRECTORY,d6
    move.l a3,d7
    beq Set
    move.l [WorkingDirectory::DIRECTORY,a3],d6
    move.l [WorkingDirectory::HINT,a3],d7
    Set:
    bsr.w SetDefaultDirectory
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Makes a directory the default one: the SetVol trap of the hierarchical file system.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc ChangeDirectory
    bsr.w StartFileCall
    bsr.w FindFile
    beq FoundRecord

    ; A name with nothing after the volume's is that of the root directory.
    cmpi.w #ERROR_BAD_NAME,d0
    bne Finish
    tst.b d2
    bne Finish
    moveq #ROOT_DIRECTORY,d6
    bra Set
    FoundRecord:
    moveq #ERROR_NO_DIRECTORY,d0
    cmpi.b #DIRECTORY_RECORD,[a5]
    bne Finish
    move.l [DirectoryRecord::DIRECTORY,a5],d6
    Set:
    move.w [MountedVolume::NUMBER,a2],[DefaultNumber].w
    moveq #0,d7
    bsr SetDefaultDirectory
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Tells the default directory, its volume and that one's name: the GetVol trap of the hierarchical file system.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or <ERROR_NO_VOLUME>, which <IoParam::RESULT> has too
.proc GetDefaultDirectory
    bsr.w StartFileCall
    bsr.w FirstDirectoryEntry
    moveq #ERROR_NO_VOLUME,d0
    tst.l [WorkingDirectory::VOLUME,a1,d1.w]
    beq Finish
    bsr.w ReportDirectory
    bsr.w CopyVolumeName
    move.w [DefaultNumber].w,[IoParam::VOLUME,a0]
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Gets a working directory's number for a directory: the OpenWD call. For the root it is the volume's.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too, and <IoParam::VOLUME> the number
.proc OpenWD
    bsr.w StartFileCall
    bsr.w FindFile
    beq FoundRecord
    cmpi.w #ERROR_BAD_NAME,d0
    bne Finish
    tst.b d2
    bne Finish
    bra Root
    FoundRecord:
    moveq #ERROR_NO_DIRECTORY,d0
    cmpi.b #DIRECTORY_RECORD,[a5]
    bne Finish
    move.l [DirectoryRecord::DIRECTORY,a5],d6
    cmpi.l #ROOT_DIRECTORY,d6
    beq Root
    moveq #0,d7
    bsr MakeWorkingDirectory
    bra Finish
    Root:
    move.w [MountedVolume::NUMBER,a2],[IoParam::VOLUME,a0]
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Makes a directory the default one. Goes on into <SetWorkingDirectory>.
;; In: d6 = the directory's number, d7 = where in the catalog it is, or 0, a0 = the parameter block, with the owner,
;;   a2 = the volume
;; Out: d1 = the working directory's number, a word, a1 = <WorkingDirectories>' table
;; Keeps: d2-d7, a0, a2-a7
.proc SetDefaultDirectory
    move.l a2,[DefVCBPtr].w
    moveq #DEFAULT_DIRECTORY,d1
.endproc

;; Sets a working directory's entry.
;; In: d1 = the entry's place, a word, d6 = the directory's number, d7 = where in the catalog it is, or 0, a0 = the
;;   parameter block, with the owner, a2 = the volume
;; Out: d1 = the working directory's number, a word, a1 = <WorkingDirectories>' table
;; Keeps: d2-d7, a0, a2-a7
.proc SetWorkingDirectory
    movea.l [WorkingDirectories].w,a1
    move.l a2,[WorkingDirectory::VOLUME,a1,d1.w]
    move.l d6,[WorkingDirectory::DIRECTORY,a1,d1.w]
    move.l d7,[WorkingDirectory::HINT,a1,d1.w]
    move.l [IoParam::DIRECTORY_OWNER,a0],d0
    move.l d0,[WorkingDirectory::OWNER,a1,d1.w]
    addi.w #WORKING_DIRECTORY_BASE,d1
    rts
.endproc

;; Finds the working directory of an owner's for a directory, or makes one.
;; In: d6 = the directory's number, d7 = where in the catalog it is, or 0, a0 = the parameter block, with the owner,
;;   a2 = the volume
;; Out: d0 = 0, or <ERROR_TOO_MANY_DIRECTORIES>, zero = set when there is none, d1 = its number, a word, which is in
;;   <IoParam::VOLUME> too
;; Keeps: d4-d7, a0, a2-a7
.proc MakeWorkingDirectory
    move.l [IoParam::DIRECTORY_OWNER,a0],d3
    moveq #0,d2
    bsr.w FirstDirectoryEntry
    bsr.w NextDirectoryEntry
    Next:
    bsr.w NextDirectoryEntry
    bcc NotFound
    tst.l [WorkingDirectory::VOLUME,a1,d1.w]
    bne Compare
    tst.w d2
    bne Next
    move.w d1,d2
    bra Next
    Compare:
    cmpa.l [WorkingDirectory::VOLUME,a1,d1.w],a2
    bne Next
    cmp.l [WorkingDirectory::DIRECTORY,a1,d1.w],d6
    bne Next
    cmp.l [WorkingDirectory::OWNER,a1,d1.w],d3
    bne Next
    addi.w #WORKING_DIRECTORY_BASE,d1
    bra Found
    NotFound:
    move.w d2,d1
    beq Full
    bsr SetWorkingDirectory
    Found:
    move.w d1,[IoParam::VOLUME,a0]
    moveq #0,d0
    rts
    Full:
    moveq #ERROR_TOO_MANY_DIRECTORIES,d0
    rts
.endproc

;; Gives a working directory's number back: the CloseWD call. A volume's number does nothing.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or <ERROR_BAD_REFERENCE>, or <ERROR_EXTERNAL> with d1 = the entry for one of another file system
.proc CloseWD
    bsr.w StartFileCall
    moveq #0,d1
    move.w [IoParam::VOLUME,a0],d1
    bsr.w CheckDirectoryNumber
    beq Close
    cmpi.w #LAST_WORKING_DIRECTORY,d1
    bhi Good
    bra Finish
    Close:
    subi.w #WORKING_DIRECTORY_BASE,d1
    movea.l [WorkingDirectory::VOLUME,a1,d1.w],a2
    tst.w [MountedVolume::FILE_SYSTEM,a2]
    beq Free
    move.l a2,[CallVolume].w
    add.l a1,d1
    moveq #ERROR_EXTERNAL,d0
    bra Finish
    Free:
    clr.l [WorkingDirectory::VOLUME,a1,d1.w]
    Good:
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Tells about a working directory: the GetWDInfo call. <FindWorkingDirectory> has the parameters.
;; In: a0 = the parameter block, d1 = the trap word, with 0 in the high word, as for <FindWorkingDirectory>
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too, d1 = the entry
.proc GetWDInfo
    bsr.w StartFileCall
    bsr FindWorkingDirectory
    bne Finish
    ext.l d1
    add.l a1,d1
    move.l a2,[CallVolume].w
    bsr.w CheckOwnVolume
    bne Finish
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Finds a working directory and tells its number, its directory, volume and owner, and the volume's name.
;; In: d1 = in the Macintosh Plus, 0 in the high word, or a right number may count as a wrong one, a0 = the parameter
;;   block. With <IoParam::DIRECTORY_INDEX> not above 0 it is the one with the number in <IoParam::VOLUME>; otherwise
;;   the one in that place of those of the volume that the call names, or of all when <IoParam::VOLUME> is 0, and of
;;   <IoParam::DIRECTORY_OWNER>, or of all owners when that is 0
;; Out: d0 = 0, or an error, zero = set when there is none, d1 = the place of its entry, a word, or 0 when the number
;;   was a volume's or a drive's, a1 = <WorkingDirectories>' table, a2 = the volume
;; Keeps: d5-d7, a0, a5-a7
.proc FindWorkingDirectory
    tst.w [IoParam::DIRECTORY_INDEX,a0]
    bgt ByIndex
    .if SE_ROM
    moveq #0,d1
    .endif
    move.w [IoParam::VOLUME,a0],d1
    bsr.w CheckDirectoryNumber
    beq ByNumber
    bsr.w FindCallVolume::ByNumber
    bne Done
    clr.l [IoParam::DIRECTORY_OWNER,a0]
    moveq #ROOT_DIRECTORY,d0
    move.l d0,[IoParam::DIRECTORY,a0]
    move.w [MountedVolume::NUMBER,a2],[IoParam::DIRECTORY_VOLUME,a0]
    move.w [MountedVolume::NUMBER,a2],[IoParam::VOLUME,a0]
    moveq #0,d1
    bra CopyName
    ByNumber:
    moveq #ERROR_NO_VOLUME,d0
    subi.w #WORKING_DIRECTORY_BASE,d1
    tst.l [WorkingDirectory::VOLUME,a1,d1.w]
    beq Done
    bra Report
    ByIndex:
    moveq #ERROR_NO_VOLUME,d0
    moveq #0,d2
    tst.w [IoParam::VOLUME,a0]
    beq Search
    bsr.w FindCallVolume
    bne Done
    move.l a2,d2
    Search:
    move.w [IoParam::DIRECTORY_INDEX,a0],d4
    move.l [IoParam::DIRECTORY_OWNER,a0],d3
    moveq #ERROR_NO_VOLUME,d0
    bsr.w FirstDirectoryEntry
    bsr.w NextDirectoryEntry
    Next:
    bsr.w NextDirectoryEntry
    bcc Done
    tst.l [WorkingDirectory::VOLUME,a1,d1.w]
    beq Next
    tst.l d3
    beq CompareVolume
    cmp.l [WorkingDirectory::OWNER,a1,d1.w],d3
    bne Next
    CompareVolume:
    tst.l d2
    beq Count
    cmp.l [WorkingDirectory::VOLUME,a1,d1.w],d2
    bne Next
    Count:
    subq.w #1,d4
    bgt Next
    Report:
    bsr ReportOwner
    CopyName:
    bsr.w CopyVolumeName
    Done:
    tst.w d0
    rts
.endproc

;; <FindWorkingDirectory> for <GetWDInfo>'s calls that don't wait for the File Manager's queue.
;; In: d1 = as for <FindWorkingDirectory>, a0 = the parameter block, whose <IoParam::TRAP> nothing
;;   sets, as for <OpenDirectoryAtOnce>
;; Out: d0 = 0, or an error, a word, which <IoParam::RESULT> has too
;; Keeps: d3-d7, a0-a7
.proc GetDirectoryAtOnce
    movem.l d3-d7/a1-a6,-[a7]
    movea.l [FileStack].w,a6
    bsr.w FindWorkingDirectory
    movem.l [a7]+,d3-d7/a1-a6
    move.w d0,[IoParam::RESULT,a0]
    rts
.endproc

;; Tells about a working directory in the parameter block, its owner first. Goes on into <ReportDirectory>.
;; In: d1 = the place of its entry, a word, a0 = the parameter block, a1 = <WorkingDirectories>' table
;; Out: d0 = its number, a word, a2 = the volume
;; Keeps: d1-d7, a0, a1, a3-a7
.proc ReportOwner
    move.l [WorkingDirectory::OWNER,a1,d1.w],[IoParam::DIRECTORY_OWNER,a0]
.endproc

;; Tells about a working directory in the parameter block: its volume, directory and number.
;; In: d1 = the place of its entry, a word, a0 = the parameter block, a1 = <WorkingDirectories>' table
;; Out: d0 = its number, a word, a2 = the volume
;; Keeps: d1-d7, a0, a1, a3-a7
.proc ReportDirectory
    movea.l [WorkingDirectory::VOLUME,a1,d1.w],a2
    move.w [MountedVolume::NUMBER,a2],[IoParam::DIRECTORY_VOLUME,a0]
    move.l [WorkingDirectory::DIRECTORY,a1,d1.w],[IoParam::DIRECTORY,a0]
    move.w d1,d0
    addi.w #WORKING_DIRECTORY_BASE,d0
    move.w d0,[IoParam::VOLUME,a0]
    rts
.endproc

;; Is a number one that a working directory can have? Its entry may be free, but not in the Macintosh SE.
;; In: d1 = the number, with 0 in the high word
;; Out: d0 = 0, or <ERROR_BAD_REFERENCE>, zero = set when it is, a1 = <WorkingDirectories>' table
;; Keeps: d1-d7, a0, a2-a7
.proc CheckDirectoryNumber
    move.l d1,-[a7]
    moveq #ERROR_BAD_REFERENCE,d0
    subi.w #WORKING_DIRECTORY_BASE,d1
    movea.l [WorkingDirectories].w,a1
    cmp.w [a1],d1
    bcc Done
    subq.w #DEFAULT_DIRECTORY,d1
    divu #DIRECTORY_ENTRY_BYTES,d1
    swap d1
    tst.w d1
    bne Done
    .if SE_ROM
    move.l [a7],d1
    subi.w #WORKING_DIRECTORY_BASE,d1
    tst.l [WorkingDirectory::VOLUME,a1,d1.w]
    beq Done
    .endif
    moveq #0,d0
    Done:
    move.l [a7]+,d1
    tst.w d0
    rts
.endproc

;; Gets a working directory's number for a directory by the directory's number, for <OpenWD>'s calls that don't wait for
;; the File Manager's queue. Whether there is such a directory isn't checked.
;; In: a0 = the parameter block. Nothing sets its <IoParam::TRAP> here: without <HIERARCHICAL_BIT> there, <SetUpSearch>
;;   may take the volume of the last call's search instead
;; Out: d0 = 0, or an error, a word, which <IoParam::RESULT> has too, and <IoParam::VOLUME> the number
;; Keeps: d3-d7, a0-a7
.proc OpenDirectoryAtOnce
    movem.l d3-d7/a1-a6,-[a7]
    movea.l [FileStack].w,a6
    bsr.w FindCallVolume::ByNumber
    bne Return
    move.l [IoParam::DIRECTORY,a0],d6
    moveq #0,d7
    bsr.w MakeWorkingDirectory
    bne Return
    move.w d1,[IoParam::VOLUME,a0]
    Good:
    moveq #0,d0
    Return:
    movem.l [a7]+,d3-d7/a1-a6
    move.w d0,[IoParam::RESULT,a0]
    rts
.endproc

;; Makes a directory the default one by its number, for <ChangeDirectory>'s calls that don't wait for the File Manager's
;; queue. Whether there is such a directory isn't checked.
;; In: a0 = the parameter block. Nothing sets its <IoParam::TRAP> here: without <HIERARCHICAL_BIT> there, <SetUpSearch>
;;   may take the volume of the last call's search instead
;; Out: d0 = 0, or an error, a word, which <IoParam::RESULT> has too
;; Keeps: d3-d7, a0-a7
.proc SetDirectoryAtOnce
    movem.l d3-d7/a1-a6,-[a7]
    movea.l [FileStack].w,a6
    bsr.w FindCallVolume::ByNumber
    bne OpenDirectoryAtOnce::Return
    move.w [MountedVolume::NUMBER,a2],[DefaultNumber].w
    move.l [IoParam::DIRECTORY,a0],d6
    moveq #0,d7
    bsr.w SetDefaultDirectory
    bra OpenDirectoryAtOnce::Good
.endproc
