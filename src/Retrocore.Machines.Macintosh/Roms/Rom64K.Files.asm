; retrocore: style=strict
;; Macintosh 64K ROM: finding, opening, making and changing files ($403EDC-$404449)
;;
;; The calls about files by name. <FindFile> finds what a call names, in the volume's list of files: its directory. An
;; open file is an <OpenFileEntry>, whose first <OPEN_FILE_BYTES> this ROM has; one that is open more than once has an
;; entry for each time, and what they share is kept the same (<ShareFileState>).
;;
;; The directory goes through the volume's buffer, a <BlockBuffer>. What is changed there is only marked, and written
;; when the buffer is wanted for another block or the volume is written out.
;;
;; *Inside Macintosh*, Volume II (INSIDEMAC2), has the calls and what is on the disks.

;; The result when a file is locked.
;; Also: fLckdErr (INSIDEMAC4)
ERROR_FILE_LOCKED = -45

;; The result when a file that is to be deleted is open.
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

;; In <IoParam::PERMISSION>, for only reading the file. Any other value opens it to be written
;; too, which a locked file doesn't allow.
;; Also: fsRdPerm (INSIDEMAC4)
OPEN_TO_READ = 1

;; What <OpenFile> has in D3 of <OpenFileEntry::FLAGS>, a word, is that many bits further up.
FLAGS_SHIFT = 8

;; The place of the first entry in the open files' table, after the table's size.
FIRST_FILE_ENTRY = 2

;; The bytes of a flat volume's entry before the name's characters, and one to round the length up.
FLAT_ENTRY_BYTES = 52

;; Where in a block of a flat volume's directory no entry can start any more.
FLAT_ENTRIES_END = DISK_BLOCK_BYTES - FLAT_ENTRY_BYTES

;; The bytes of an <OpenFileEntry> in this ROM.
OPEN_FILE_BYTES = 30

;; A file in a flat volume's directory, as offsets.
.enum FlatEntry
    ;; A byte: bit 7 is set for a file, and <LOCKED_FILE_BIT>. 0 in all bits ends the block's entries.
    ;; Also: flFlags (INSIDEMAC2)
    FLAGS = 0
    ;; The file's version, a byte.
    ;; Also: flTyp (INSIDEMAC2)
    VERSION = 1
    ;; The Finder's 16 bytes.
    ;; Also: flUsrWds (INSIDEMAC2)
    FINDER = 2
    ;; The file's number.
    ;; Also: flFlNum (INSIDEMAC2)
    FILE = 18
    ;; The data fork's first allocation block, a word, before how many bytes the fork has and how many are set aside for
    ;; it, two longs.
    ;; Also: flStBlk (INSIDEMAC2)
    FIRST_BLOCK = 22
    ;; The resource fork's, as <FlatEntry::FIRST_BLOCK>.
    ;; Also: flRStBlk (INSIDEMAC2)
    RESOURCE_FIRST_BLOCK = 32
    ;; When the file was made.
    ;; Also: flCrDat (INSIDEMAC2)
    CREATED = 42
    ;; When the file was last changed.
    ;; Also: flMdDat (INSIDEMAC2)
    CHANGED = 46
    ;; The file's name.
    ;; Also: flName (INSIDEMAC2)
    NAME = 50
.endenum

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
    addi.w #OPEN_FILE_BYTES,d1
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
    movea.l d1,a3

    ; D7 is the directory's block, and D3 the entry's flags in the high byte, with a locked file's bit, and the version.
    move.w [BlockBuffer::BLOCK,a1],d7
    bclr #BLOCK_CHANGED_BIT + 8,d7
    move.w [a5],d3
    andi.w #1 << FLAGS_SHIFT + LOCKED_FILE_BIT | $FF,d3

    ; The program can give the file its own buffer, a <BlockBuffer>. It has no block yet.
    move.l [IoParam::MISCELLANEOUS,a0],d0
    movea.l d0,a4
    beq GetForks
    addq.l #BLOCK_BUFFER_HEAD + BlockBuffer::BLOCK,a4
    clr.w [a4]+

    ; The file's number, and the data fork's first block, end and space, or the resource fork's.
    GetForks:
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

    ; The locked file's bit is the one that tells that an entry can write.
    CheckPermission:
    cmpi.b #OPEN_TO_READ,[IoParam::PERMISSION,a0]
    bne ToWrite
    bclr #FLAGS_SHIFT + WRITABLE_BIT,d3
    bra FillEntry
    ToWrite:
    moveq #ERROR_NO_PERMISSION,d0
    bchg #FLAGS_SHIFT + WRITABLE_BIT,d3
    bne Fail

    ; Only one entry of a fork can write.
    bsr.w FindOpenFile
    bne FillEntry
    CheckEntry:
    move.w [OpenFileEntry::FLAGS,a1,d1.w],d0
    eor.w d3,d0
    andi.w #(1 << WRITABLE_BIT | 1 << RESOURCE_FORK_BIT) << FLAGS_SHIFT,d0
    bne NextWriter
    move.w d1,[IoParam::REFERENCE,a0]
    moveq #ERROR_OPEN_TO_WRITE,d0
    bra Finish
    NextWriter:
    bsr.w FindNextOpenFile
    beq CheckEntry
    FillEntry:
    move.l d2,[a3]+
    move.w d3,[a3]+
    move.w d4,[a3]+
    move.l d5,[a3]+
    move.l d6,[a3]+
    clr.l [a3]+
    move.l a2,[a3]+
    move.l a4,[a3]+
    move.w d7,[a3]
    moveq #0,d0
    bra CreateFile::Finish
.endproc

;; Makes a file, with nothing in it: the Create trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc CreateFile
    bsr.w StartFileCall
    bsr.w FindFile
    bne CheckMissing
    moveq #ERROR_SAME_NAME,d0
    CheckMissing:
    cmpi.w #ERROR_NO_FILE,d0
    beq NotFound
    Finish:
    bra.w FinishFileCall
    NotFound:
    moveq #ERROR_BAD_NAME,d0
    tst.w d2
    beq Finish
    bsr.w CheckVolumeWritable
    bne Finish
    bsr FindListRoom
    bne Finish

    ; Fills the entry in, and has the buffer written later.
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
    beq Named
    CopyName:
    move.b [a4]+,[a5]+
    subq.b #1,d2
    bhi CopyName
    Named:
    st [MountedVolume::FLAGS,a2]
    addq.w #1,[MountedVolume::ROOT_FILES,a2]
    moveq #0,d0
    bra Finish
.endproc

;; Finds room for a file in a volume's directory.
;; In: d2 = the name's length, a word, a2 = the volume
;; Out: d0 = 0, or an error, <ERROR_DIRECTORY_FULL> when there is none, zero = set when there is, a5 = the room, in the
;;   volume's buffer, which is marked as changed, d5 = the bytes that the entry takes, a word, a3 = the return address
;; Keeps: d1, d2, d7, a0, a1, a4
.proc FindListRoom
    movea.l [a7]+,a3
    moveq #FLAT_ENTRY_BYTES,d5
    add.w d2,d5
    bclr #0,d5
    bsr.w FirstListBlock
    bra CheckBlock
    NextBlock:
    bsr.w NextListBlock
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
    bcc NextBlock
    bset #BLOCK_CHANGED_BIT,[BlockBuffer::BLOCK,a5]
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

;; Is a file open nowhere?
;; In: a0 = the parameter block, a2 = the volume, a5 = the file, a <FlatEntry>
;; Out: d0 = 0, or <ERROR_FILE_BUSY>, with the open file in <IoParam::REFERENCE>, zero = set when it is closed, d1 = the
;;   open file, a word, d2 = the file's number
;; Keeps: d3-d7, a0-a7
.proc CheckFileClosed
    move.l a1,-[a7]
    move.l [FlatEntry::FILE,a5],d2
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

;; Deletes a file: the Delete trap.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc DeleteFile
    bsr.w StartFileCall
    bsr.w FindFileToChange
    moveq #ERROR_FILE_LOCKED,d0
    btst #LOCKED_FILE_BIT,[a5]
    bne Finish
    bsr CheckFileClosed
    bne Finish
    subq.w #1,[MountedVolume::ROOT_FILES,a2]
    st [MountedVolume::FLAGS,a2]
    move.w [FlatEntry::FIRST_BLOCK,a5],d3
    bsr.w FreeBlockChain
    move.w [FlatEntry::RESOURCE_FIRST_BLOCK,a5],d3
    bsr.w FreeBlockChain
    bsr RemoveFlatEntry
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

;; Takes a file out of a block of a volume's directory: moves the entries after it down, and clears the rest.
;; In: a1 = the block, in the volume's buffer, a2 = the volume, a5 = the file, a <FlatEntry> there
;; Keeps: d0-d7, a0-a7
.proc RemoveFlatEntry
    movem.l d0/a0-a1/a5,-[a7]
    bset #BLOCK_CHANGED_BIT,[BlockBuffer::BLOCK,a1]
    clr.l [MountedVolume::LISTED_INDEX,a2] ; and <MountedVolume::LISTED_BLOCK>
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

;; As <FindListRoom>, but it waits for the disk, and so can be called with something on the stack.
;; In: d2 = the name's length, a word, a2 = the volume
;; Out: d0 = 0, or an error, <ERROR_DIRECTORY_FULL> when there is none, a word, zero = set when there is, a5 = the room,
;;   in the volume's buffer, a3 = the same
.proc FindRoomAndWait
    bsr Look
    Wait:
    move.w [RoomResult].w,d0
    movea.l [FileKept].w,a5
    movea.l a5,a3
    bgt Wait
    rts

    ; <FindListRoom> comes back here after the disk has worked, and the call above returns when it starts to.
    Look:
    move.w #1,[RoomResult].w
    bsr.w FindListRoom
    move.w d0,[RoomResult].w
    move.l a5,[FileKept].w
    rts
.endproc

;; Gives a file or a volume another name: the Rename trap. The new name is in <IoParam::MISCELLANEOUS>.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc RenameFile
    bsr.w StartFileCall
    move.l [IoParam::MISCELLANEOUS,a0],d2
    bsr.w FindNamedVolume::OfName
    bne.w RenameVolume

    ; A new name with nothing after a volume's is one for a volume.
    tst.w d2
    beq.w RenameVolume::Rename
    movea.l a2,a1
    move.w d3,d7
    movem.l d2/a4,[NewName].w
    bsr.w FindNamedVolume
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
.endproc

;; Gives a file another name, for <RenameFile>: takes its entry out and puts it where there is room, as the names'
;; lengths can differ. The entry is on the stack meanwhile.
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
    bsr.w FindFile::OnVolume
    bne CheckMissing
    moveq #ERROR_SAME_NAME,d0
    CheckMissing:
    cmpi.w #ERROR_NO_FILE,d0
    bne RenameFile::Finish
    Rename:
    bsr.w FindFile
    bne RenameFile::Finish
    movea.l a7,a4
    movea.l a5,a3
    bsr.w GetFlatEntryBytes
    PushWord:
    move.w [-2,a3,d0.w],-[a7]
    subq.w #2,d0
    bgt PushWord
    bsr.w RemoveFlatEntry
    move.l [NewName].w,d2
    bsr.w FindRoomAndWait
    bne PutBack
    moveq #FlatEntry::NAME / 2 - 1,d0
    CopyEntry:
    move.w [a7]+,[a5]+
    dbf d0,CopyEntry
    movea.l a4,a7
    movem.l [NewName].w,d2/a4
    move.b d2,[a5]+
    CopyName:
    move.b [a4]+,[a5]+
    subq.w #1,d2
    bgt CopyName
    bsr SetListBlock
    Good:
    moveq #0,d0
    Finish:
    bra RenameFile::Finish

    ; There is no room under the new name: puts the entry back as it was.
    PutBack:
    move.b [FlatEntry::NAME,a7],d2
    bsr.w FindRoomAndWait
    beq PopWord
    movea.l a4,a7
    moveq #ERROR_RENAMING,d0
    bra Finish
    PopWord:
    move.w [a7]+,[a5]+
    cmpa.l a7,a4
    bne PopWord
    bsr SetListBlock
    moveq #ERROR_DIRECTORY_FULL,d0
    bra Finish
.endproc

;; Notes in the entries of an open file which block of the volume's directory has the file now, the one in the buffer.
;; In: a2 = the volume, a3 = the file, a <FlatEntry>
;; Out: a5 = the volume's buffer
;; Keeps: d3-d7, a0, a2-a4, a6, a7
.proc SetListBlock
    move.l [FlatEntry::FILE,a3],d2
    bsr.w GetBufferBlock
    bsr.w FindOpenFile
    bne Done
    Next:
    move.w d0,[OpenFileEntry::DIRECTORY_BLOCK,a1,d1.w]
    bsr.w FindNextOpenFile
    beq Next
    Done:
    rts
.endproc

;; The part of <RenameFile> for a new name with nothing after a volume's, or whose volume wasn't found.
;; In: d0 = the error, or 0, a word, d2 = how many characters come after the volume's name, a word, d3 = how many that
;;   has, a word, a0 = the parameter block, a2 = the volume
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc RenameVolume
    cmpi.w #ERROR_NO_VOLUME,d0
    bne RenameFlatFile::Finish
    tst.w d2 ; something follows a volume's name that nothing has
    bne.w RenameFile::BadName

    ; The new name has to have a volume's. Whether the old one is only that isn't looked at.
    Rename:
    tst.w d3
    beq RenameFlatFile::Finish
    bsr.w FindNamedVolume
    bne RenameFlatFile::Finish
    bsr.w CheckVolumeWritable
    bne RenameFlatFile::Finish
    tst.w [MountedVolume::DRIVE,a2]
    beq RenameFlatFile::Finish
    st [MountedVolume::FLAGS,a2]
    lea [MountedVolume::NAME,a2],a2

    ; The new name has a colon at its end, which the volume's hasn't.
    movea.l [IoParam::MISCELLANEOUS,a0],a1
    move.b [a1]+,d0
    subq.b #1,d0
    cmpi.b #VOLUME_NAME_LENGTH,d0
    bls SetLength
    moveq #VOLUME_NAME_LENGTH,d0
    SetLength:
    move.b d0,[a2]+
    CopyName:
    move.b [a1]+,[a2]+
    subq.b #1,d0
    bhi CopyName
    bra RenameFlatFile::Good
.endproc

;; Gives a file another version, which is part of its name here: the SetFilType trap.
;; In: a0 = the parameter block, with the new version at <IoParam::MISCELLANEOUS>, a byte, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc SetFileType
    bsr.w StartFileCall
    move.b [IoParam::FILE_VERSION,a0],d1
    move.b [IoParam::MISCELLANEOUS,a0],[IoParam::FILE_VERSION,a0]
    bsr.w FindFile
    bne CheckMissing
    moveq #ERROR_SAME_NAME,d0
    CheckMissing:
    move.b d1,[IoParam::FILE_VERSION,a0]
    cmpi.w #ERROR_NO_FILE,d0
    bne SetFlatFileLock::Finish
    bsr FindFileToChange
    move.b [IoParam::MISCELLANEOUS,a0],[FlatEntry::VERSION,a5]
    bra.w SetFlatFileLock::Changed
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
    bsr FindFileToChange
.endproc

;; Locks or unlocks a file by <LocksFile>, for <LockFile> and <UnlockFile>.
;; In: a0 = the parameter block, a1 = the block of the directory, in the volume's buffer, a2 = the volume, a5 = the
;;   file, a <FlatEntry> there
;; Out: d0 = 0, which <IoParam::RESULT> has too
.proc SetFlatFileLock
    tst.b [LocksFile].w
    beq Unlock
    bset #LOCKED_FILE_BIT,[a5]
    bne Good
    bra Changed
    Unlock:
    bclr #LOCKED_FILE_BIT,[a5]
    beq Good
    Changed:
    bset #BLOCK_CHANGED_BIT,[BlockBuffer::BLOCK,a1]
    Good:
    moveq #0,d0
    Finish:
    bra.w FinishFileCall
.endproc

;; Sets what the Finder keeps with a file: the SetFileInfo trap, with a <FileParam>. This ROM leaves the times when the
;; file was made and changed as they are.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc SetFileInformation
    bsr.w StartFileCall
    bsr FindFileToChange
    movem.l [FileParam::FINDER,a0],d1-d4
    movem.l d1-d4,[FlatEntry::FINDER,a5]
    bra SetFlatFileLock::Changed
.endproc

;; Finds a call's file, for a call that changes it. Ends the call when there is an error.
;; In: a0 = the parameter block
;; Out: a1 = the block of the directory, in the volume's buffer, a2 = the volume, a5 = the file, a <FlatEntry> there
.proc FindFileToChange
    move.l [a7]+,[FileKept].w
    bsr FindFile
    bne SetFlatFileLock::Finish
    bsr.w CheckVolumeWritable
    bne SetFlatFileLock::Finish
    movea.l [FileKept].w,a3
    jmp [a3]
.endproc

;; Gets the first block of a volume's directory to look at: the one in the volume's buffer, if it is one, or else the
;; first of all.
;; In: a2 = the volume
;; Out: d0 = 0, or an error, zero = set when there is none, a5 = the block, d3 = its number, a word, unless it was in
;;   the buffer
;; Keeps: d1, d2, d5, d7, a0, a1, a3, a4
.proc FirstListBlock
    move.w [MountedVolume::SEARCH_START,a2],d4
    move.w [MountedVolume::MAP_START,a2],d3
    add.w d3,d4
    bsr GetBufferBlock
    cmp.w d3,d0
    bcs NotHere
    cmp.w d4,d0
    bcs Start
    NotHere:
    moveq #0,d0
    Start:
    move.w d3,[ListNext].w
    move.w d4,[ListEnd].w
    move.w d0,[ListBlock].w
    beq NextListBlock
    moveq #0,d0
    rts
.endproc

;; Gets the next block of a volume's directory. The one that was in the buffer at the start isn't got again.
;; In: a2 = the volume
;; Out: d0 = 0, or an error, <ERROR_DIRECTORY_FULL> after the last one, zero = set when there is none, a5 = the block,
;;   d3 = its number, a word
;; Keeps: d1, d2, d4, d5, d7, a0, a1, a3, a4
.proc NextListBlock
    move.w [ListNext].w,d3
    addq.w #1,[ListNext].w
    cmp.w [ListEnd].w,d3
    bcc AtEnd
    cmp.w [ListBlock].w,d3
    beq NextListBlock
    bra.w ReadVolumeBlock
    AtEnd:
    moveq #ERROR_DIRECTORY_FULL,d0
    rts
.endproc

;; Tells which of the disk's blocks is in a volume's buffer.
;; In: a2 = the volume
;; Out: d0 = the block's number, a word, a5 = the buffer
;; Keeps: d1-d7, a0-a4, a6, a7
.proc GetBufferBlock
    movea.l [MountedVolume::CACHE,a2],a5

    ;; The same for the buffer at A5.
    OfBuffer:
    move.w [BlockBuffer::BLOCK,a5],d0
    andi.w #~(1 << BLOCK_CHANGED_BIT + 8) & $FFFF,d0
    rts
.endproc

;; Finds the file that a call names. Goes on into <FindFlatFile>.
;; In: a0 = the parameter block
;; Out: d0 = 0, or an error, zero = set when there is none, a1 = the block of the directory, in the volume's buffer,
;;   a5 = the file, a <FlatEntry> there, a2 = the volume, a4 = the name's characters, d2 = how many, a word, d3 =
;;   changed
;; Keeps: d1, a0
.proc FindFile
    bsr.w FindNamedVolume
    beq OnVolume
    Return:
    rts

    ;; The same for a name after the volume's.
    ;; In: a0 = the parameter block, a2 = the volume, a4 = the name's characters, d2 = how many, a word
    OnVolume:
    bsr CheckOnline
    bne Return
.endproc

;; Finds a file in a volume's directory by its name and version, for <FindFile>, to whose caller it goes back.
;; In: d2 = the name's length, a word, a0 = the parameter block, a2 = the volume, a4 = the name's characters
;; Out: d0 = 0, or an error, zero = set when there is none, a1 = the block of the directory, a5 = the file, a
;;   <FlatEntry> there, a3 = the return address
;; Keeps: d1, d2, a0, a2, a4
.proc FindFlatFile
    movea.l [a7]+,a3
    move.w [MountedVolume::ROOT_FILES,a2],d7
    beq NoFile
    bsr FirstListBlock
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
    beq LookOn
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
    LookOn:
    bsr.w NextListBlock
    bra CheckBlock
    Found:
    movea.l a5,a1
    lea [0,a5,d4.w],a5
    Return:
    jmp [a3]
.endproc

;; Is a volume the ROM's own, and its disk in a drive?
;; In: a2 = the volume
;; Out: d0 = 0, or <ERROR_EXTERNAL> or <ERROR_VOLUME_OFFLINE>, a word, zero = set when it is
;; Keeps: d1-d7, a0-a7
.proc CheckOnline
    bsr.w CheckOwnVolume
    bne Done
    tst.w [MountedVolume::DRIVE,a2]
    bne Done
    moveq #ERROR_VOLUME_OFFLINE,d0
    Done:
    tst.w d0
    rts
.endproc

;; Tells about a file: the GetFileInfo trap. <FileParam::INDEX> has it tell about the file in that place of the volume's
;; directory, unless it is 0.
;; In: a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc GetFileInformation
    bsr.w StartFileCall
    move.w [FileParam::INDEX,a0],d1
    bne ByIndex
    bsr.w FindFile
    bne GetFlatFileInformation::Finish
    bra GetFlatFileInformation::Tell
    ByIndex:
    bsr.w FindCallVolume::ByNumber
    bne GetFlatFileInformation::Finish
    bsr CheckOnline
    bne GetFlatFileInformation::Finish
.endproc

;; Tells about the file in a place of a volume's directory, for <GetFileInformation>. It goes on from the block with the
;; file that was told about last, when that is no further.
;; In: d1 = the place, a word from 1 on, a0 = the parameter block, a2 = the volume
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
    bsr.w ReadVolumeBlock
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
    Finish:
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
    bsr.w CheckFileClosed
    bne IsOpen
    bclr #FILE_OPEN_BIT,[FileParam::ATTRIBUTES,a0]
    Good:
    moveq #0,d0
    bra Finish

    ; An open file's ends are in its entries.
    IsOpen:
    lea [FileParam::FORKS,a0],a3
    movea.l [FCBSPtr].w,a1
    bsr.w CopyForkEnds
    bsr.w FindNextOpenFile
    beq IsOpen
    bra Good
.endproc
