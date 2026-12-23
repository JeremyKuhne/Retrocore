; retrocore: style=strict
;; Macintosh 64K ROM: the Resource Manager ($40D724-$40E435)
;;
;; A resource file has a header, the resources' data, and a map (<ResourceMap>): a list of the types (<ResourceType>),
;; for each type a list of its resources (<ResourceEntry>), and the resources' names. The maps of the open files are in
;; memory, in a list that starts with the file opened last (<TopMapHndl>) and ends with the System file. A file can also
;; have references, which are entries for resources of the System file (<ENTRY_REFERENCE_BIT>).
;;
;; In most routines here A4 is a map's handle, A3 and A2 are addresses in it, and D6 is its file's number.
;;
;; *Inside Macintosh*, Volume I (INSIDEMAC1), lists the calls, the attributes and the errors.

;; Of a handle's master pointer, whose high byte has flags, set for a resource's block.
RESOURCE_BLOCK_BIT = 5

;; There is no such resource.
;; Also: resNotFound (INSIDEMAC3)
ERROR_NO_RESOURCE = -192

;; There is no open resource file of that number.
;; Also: resFNotFound (INSIDEMAC3)
ERROR_NO_RESOURCE_FILE = -193

;; The resource couldn't be added.
;; Also: addResFailed (INSIDEMAC3)
ERROR_NOT_ADDED = -194

;; The reference couldn't be added.
;; Also: addRefFailed (INSIDEMAC1)
ERROR_REFERENCE_NOT_ADDED = -195

;; The resource couldn't be removed.
;; Also: rmvResFailed (INSIDEMAC3)
ERROR_NOT_REMOVED = -196

;; The reference couldn't be removed.
;; Also: rmvRefFailed (INSIDEMAC1)
ERROR_REFERENCE_NOT_REMOVED = -197

;; The header of a resource file, which is also the start of its map, and what the map has in memory.
.enum ResourceMap
    ;; Where the resources' data starts in the file.
    DATA = 0
    ;; Where the map starts in the file.
    MAP = 4
    ;; How many bytes of data there are.
    DATA_LENGTH = 8
    ;; How many bytes the map has.
    MAP_LENGTH = 12
    ;; In memory, the handle of the next file's map, or 0. In a file, anything.
    NEXT = 16
    ;; In memory, the file's number: a word.
    REFERENCE = 20
    ;; The file's attributes, <MAP_CHANGED_BIT> and those after it: a byte.
    ATTRIBUTES = 22
    ;; Where the list of types is in the map: a word. The list starts with a word, the number of types less 1.
    TYPES = 24
    ;; Where the names are in the map: a word.
    NAMES = 26
.endenum

;; The bytes of a file's header.
MAP_HEADER_BYTES = 16

;; Of a map's attributes: the map is written when the file is brought up to date.
;; Also: mapChanged (INSIDEMAC3)
MAP_CHANGED_BIT = 5

;; Of a map's attributes: the file is compacted then.
;; Also: mapCompact (INSIDEMAC3)
MAP_COMPACT_BIT = 6

;; Of a map's attributes: the file isn't written to.
;; Also: mapReadOnly (INSIDEMAC3)
MAP_READ_ONLY_BIT = 7

;; Both to write the map and to compact the file.
COMPACT_AND_WRITE = 1 << MAP_COMPACT_BIT | 1 << MAP_CHANGED_BIT

;; A type of resource in a map.
.enum ResourceType
    ;; The type, four characters.
    TYPE = 0
    ;; How many resources of it there are, less 1: a word.
    LAST = 4
    ;; Where their entries are, from the start of the list of types: a word.
    ENTRIES = 6
.endenum

;; The bytes of a <ResourceType>.
RESOURCE_TYPE_BYTES = 8

;; A resource in a map.
.enum ResourceEntry
    ;; Its number: a word.
    NUMBER = 0
    ;; Where its name is in the map's names, or -1 for none: a word.
    NAME = 2
    ;; Its attributes, <ENTRY_CHANGED_BIT> and those after it: a byte.
    ATTRIBUTES = 4
    ;; Where its data is from the start of the file's data, in a long's low three bytes. The highest is
    ;; <ResourceEntry::ATTRIBUTES>.
    PLACE = 4
    ;; In memory, its handle, or 0.
    HANDLE = 8
    ;; For a reference (<ENTRY_REFERENCE_BIT>), the number and the name of the System file's resource, two words like
    ;; the first two here.
    REFERRED = 8
.endenum

;; The bytes of a <ResourceEntry>.
RESOURCE_ENTRY_BYTES = 12

;; Of a resource's attributes: its data has to be written to the file.
;; Also: resChanged (INSIDEMAC3)
ENTRY_CHANGED_BIT = 1

;; Of a resource's attributes: it is loaded when the file is opened.
;; Also: resPreload (INSIDEMAC3)
ENTRY_PRELOAD_BIT = 2

;; Of a resource's attributes: it can't be changed or removed.
;; Also: resProtected (INSIDEMAC3)
ENTRY_PROTECTED_BIT = 3

;; Of a resource's attributes: its block is locked.
;; Also: resLocked (INSIDEMAC3)
ENTRY_LOCKED_BIT = 4

;; Of a resource's attributes: its block can be purged.
;; Also: resPurgeable (INSIDEMAC3)
ENTRY_PURGEABLE_BIT = 5

;; Of a resource's attributes: it is loaded into the system heap.
;; Also: resSysHeap (INSIDEMAC3)
ENTRY_IN_SYSTEM_BIT = 6

;; Of a resource's attributes: it is a reference to a resource of the System file.
;; Also: resSysRef (INSIDEMAC1)
ENTRY_REFERENCE_BIT = 7

;; What a new resource's entry has for its attributes and its place.
NEW_ENTRY = 1 << (24 + ENTRY_CHANGED_BIT)

;; A type of resource, 'STR ': a string.
STRING_RESOURCE = 'S' << 24 | 'T' << 16 | 'R' << 8 | ' '

;; How much more than it needs <CheckRoom> looks for.
SPARE_BYTES = 280

;; Where <CreateResFile> puts the map of a new file.
NEW_MAP_PLACE = 256

;; The bytes of that map.
EMPTY_MAP_BYTES = 30

;; The frame that <BeginCall> makes, from A6. The parameters are those of the call.
.enum ResourceCall
    LOCALS = -50
    ;; A block for the File Manager, an <IoParam>.
    BLOCK = -50
    ;; The last of the parameters, or the result of a call without any.
    PARAMETERS = 8
    ;; The result of a call with a word for its parameter, or the parameter before a word.
    AFTER_WORD = 10
    ;; The result of a call with a long for its parameter, or the parameter before a long.
    AFTER_LONG = 12
    ;; The result of a call with a long and a word for its parameters.
    AFTER_SIX = 14
.endenum

;; The frame of <GetNamedResourceRoutine>, from A6.
.enum NamedCall
    LOCALS = -50
    ;; The address of the name.
    NAME = 8
    ;; The type.
    TYPE = 12
    ;; The result: the resource's handle, or 0.
    RESULT = 16
.endenum

;; The frame of <LoadResourceRoutine>, from A6. It is one return address and two registers longer than others.
.enum LoadCall
    LOCALS = -50
    ;; The resource's handle.
    HANDLE = 20
.endenum

;; The frame of <GetResInfoRoutine>, from A6.
.enum GetInfoCall
    LOCALS = -50
    ;; Where to put the name.
    NAME = 8
    ;; Where to put the type.
    TYPE = 12
    ;; Where to put the number.
    NUMBER = 16
    ;; The resource's handle.
    HANDLE = 20
.endenum

;; The frame of <SetResInfo>, from A6.
.enum SetInfoCall
    LOCALS = -50
    ;; The address of the new name, or 0 to keep the name.
    NAME = 8
    ;; The new number: a word.
    NUMBER = 12
    ;; The resource's handle.
    HANDLE = 14
.endenum

;; The frame of <AddResource>, from A6.
.enum AddCall
    LOCALS = -50
    ;; The address of the name.
    NAME = 8
    ;; The number: a word.
    NUMBER = 12
    ;; The type.
    TYPE = 14
    ;; The handle of the data.
    HANDLE = 18
.endenum

;; An empty resource file: its header, and the map, which starts the same way. Its first byte also serves <GetName> as
;; an empty name.
EmptyResourceFile:
    .dbyt $0000, $0100, $0000, $0100, $0000, $0000, $0000, $001E
    .dbyt $0000, $0000, $0000, $0000, $001C, $001E, $FFFF, $0000

;; Sets up the Resource Manager and opens the System file: the InitResources trap.
;; Out: (a7) = the System file's number, a word that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc InitResourcesRoutine
    bsr.w BeginCall

    ; The System file, with its map in the system heap.
    lea [TheZone].w,a3
    move.l [a3],-[a7]
    move.l [SysZone].w,[a3]
    lea [SysResName].w,a1
    bsr OpenResourceMap
    move.l [a7]+,[a3]
    move.w d6,[ResourceCall::PARAMETERS,a6]
    tst.l d0
    ble Done
    lea [TopMapHndl].w,a0
    move.l a2,[a0]+
    move.l a2,[a0]+
    move.w d6,[a0]+
    move.w d6,[a0]
    bsr PrepareMap
    Done:
    bra.w CountTypes::DropNothing
.endproc

;; Clears the handles in a map that was just read, and loads the resources that are to be loaded at once. For that it
;; sets <ResLoad>, and leaves it set.
;; In: CurMap = the file's number, a word, a6 = <ResourceCall>'s frame
.proc PrepareMap
    st [ResLoad].w
    bsr.w CurrentMap
    bsr.w FindInFileOrder
    bmi Done
    NextResource:
    clr.l [ResourceEntry::HANDLE,a2]
    btst #ENTRY_PRELOAD_BIT,[ResourceEntry::ATTRIBUTES,a2]
    beq NotNow
    bsr.w LoadData
    NotNow:
    bsr.w FindInFileOrder::Next
    beq NextResource
    Done:
    rts
.endproc

;; Opens a resource file and reads its map.
;; In: a1 = the file's name, a6 = <ResourceCall>'s frame
;; Out: d0 = 1, 0 if the file was open for writing already, or -1 for an error, d6 = the file's number, or -1 in a word
;;   for an error, a2 = the map's handle and a1 = its address if D0 is 1
.proc OpenResourceMap
    moveq #MAP_HEADER_BYTES,d0
    Trap NewHandle
    bmi Failed
    movea.l a0,a2
    bsr.w SetFileBlock
    bsr.w OpenByName
    beq Opened
    cmpi.w #ERROR_OPEN_TO_WRITE,d0
    bne FreeMap

    ; It is in the list already, and its map isn't read again.
    clr.w [ResErr].w
    movea.l a2,a0
    Trap DisposHandle
    rts

    ; The file's end is <IoParam::MISCELLANEOUS>.
    Opened:
    Trap GetEOF
    move.w #ERROR_END_OF_FILE,[ResErr].w
    tst.l [IoParam::MISCELLANEOUS,a0]
    beq Close

    ; The header, for the map's place and length. The map goes over it.
    moveq #MAP_HEADER_BYTES,d0
    movea.l [a2],a1
    move.l a1,d1
    moveq #0,d2
    bsr.w ReadResourceFile
    bmi Close

    ; The map, except for the first 16 bytes, which it shares with the header.
    moveq #MAP_HEADER_BYTES,d1
    move.l [ResourceMap::MAP,a1],d2
    add.l d1,d2
    move.l [ResourceMap::MAP_LENGTH,a1],d4
    move.l d4,d0
    movea.l a2,a0
    Trap SetHandleSize
    move.w d0,[ResErr].w
    bne Close
    movea.l [a2],a1
    move.l d4,d0
    sub.l d1,d0
    add.l a1,d1
    bsr.w ReadResourceFile
    bmi Close
    clr.l [ResourceMap::NEXT,a1]
    move.w d6,[ResourceMap::REFERENCE,a1]
    moveq #1,d0
    rts
    Close:
    bsr.w SetFileBlock
    Trap Close
    FreeMap:
    movea.l a2,a0
    Trap DisposHandle
    Failed:
    moveq #-1,d6
    moveq #-1,d0
    rts
.endproc

;; Closes all resource files but the System's, and forgets the resources that were in the application's heap: the
;; RsrcZoneInit trap.
;; Keeps: d1-d7, a1-a6
.proc RsrcZoneInitRoutine
    bsr.w BeginCall
    tst.w [SysMap].w
    bmi Done
    bsr CloseProgramFiles
    bsr.w CurrentMap
    bsr.w FirstEntry
    bmi Done
    NextResource:
    btst #ENTRY_IN_SYSTEM_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne InSystemHeap
    clr.l [ResourceEntry::HANDLE,a2]
    InSystemHeap:
    bsr.w NextEntry
    bpl NextResource
    Done:
    bra.w CountTypes::DropNothing
.endproc

;; Closes the resource files that were opened after the System file.
.proc CloseProgramFiles
    movea.l [TopMapHndl].w,a0
    cmpa.l [SysMapHndl].w,a0
    beq OpenByName::Done
    movea.l [a0],a0
    move.w [ResourceMap::REFERENCE,a0],-[a7]
    Trap CloseResFile
    bra CloseProgramFiles
.endproc

;; Opens a file's resource fork, on the default volume.
;; In: a0 = the block for the File Manager, a1 = the name's address
;; Out: d0 = 0 or the error, a word that <ResErr> has too, and the flags for it, d6 = the file's number, a word
;; Keeps: d1-d5, a0-a6
.proc OpenByName
    move.l a1,[IoParam::NAME,a0]
    clr.w [IoParam::FILE_VERSION,a0] ; and <IoParam::PERMISSION>, for reading and writing if that is allowed
    clr.l [IoParam::MISCELLANEOUS,a0]
    clr.w [IoParam::VOLUME,a0]
    Trap OpenRF
    move.w [IoParam::REFERENCE,a0],d6
    move.w d0,[ResErr].w
    Done:
    rts
.endproc

;; Makes a file into an empty resource file, and the file too if there is none: the CreateResFile trap. If its resource
;; fork isn't empty, the error is <ERROR_SAME_NAME>.
;; In: 4(a7) = the name's address
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc CreateResFile
    bsr.w BeginCall
    movea.l [a0],a1
    bsr.w SetFileBlock
    bsr OpenByName
    beq Opened
    cmpi.w #ERROR_NO_FILE,d0
    bne Done
    Trap Create
    bsr OpenByName
    bmi Done
    Opened:
    Trap GetEOF
    move.w #ERROR_SAME_NAME,[ResErr].w
    tst.l [IoParam::MISCELLANEOUS,a0]
    bne Close
    moveq #MAP_HEADER_BYTES,d0
    lea [EmptyResourceFile,pc],a1
    move.l a1,d1
    bsr.w WriteResourceFile
    moveq #EMPTY_MAP_BYTES,d0
    moveq #NEW_MAP_PLACE >> 2,d2
    asl.w #2,d2
    bsr.w WriteResourceFile::AtPlace
    Close:
    Trap Close
    Done:
    bra OpenResFileRoutine::DropLong
.endproc

;; Opens a resource file, which becomes the current one: the OpenResFile trap. It leaves <ResLoad> set if it reads a
;; map.
;; In: 4(a7) = the name's address
;; Out: a7 = without the parameter, (a7) = the file's number, or -1 for an error, a word that the caller has made room
;;   for
;; Keeps: d1-d7, a1-a6
.proc OpenResFileRoutine
    bsr.w BeginCall
    movea.l [a0],a1
    bsr.w OpenResourceMap
    move.w d6,[ResourceCall::AFTER_LONG,a6]
    bmi DropLong
    move.w d6,[CurMap].w

    ; A file that was open already is only made the current one.
    tst.w d0
    beq DropLong
    move.l [TopMapHndl].w,[ResourceMap::NEXT,a1]
    move.l a2,[TopMapHndl].w
    bsr.w PrepareMap
    DropLong:
    bra.w GetResAttrsRoutine::DropLong
.endproc

;; Makes a file the current one, in which a search starts: the UseResFile trap.
;; In: 4(a7) = the file's number, or 0 for the System file, a word
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc UseResFile
    bsr BeginForFile
    move.w d6,[CurMap].w
    bra BeginForFile::DropWord
.endproc

;; Gets a resource file's attributes: the GetResFileAttrs trap.
;; In: 4(a7) = the file's number, or 0 for the System file, a word
;; Out: a7 = without the parameter, (a7) = the attributes (<ResourceMap::ATTRIBUTES>), in the low byte of a word that
;;   the caller has made room for, and that stays as it is if there is no such file
;; Keeps: d1-d7, a1-a6
.proc GetResFileAttrs
    bsr BeginForFile
    move.b [ResourceMap::ATTRIBUTES,a3],[ResourceCall::AFTER_WORD + 1,a6]
    bra BeginForFile::DropWord
.endproc

;; Sets a resource file's attributes: the SetResFileAttrs trap. It gives no error if there is no such file.
;; In: 4(a7) = the attributes (<ResourceMap::ATTRIBUTES>), the low byte of a word, 6(a7) = the file's number, or 0 for
;;   the System file, a word
;; Out: a7 = without the parameters
;; Keeps: d1-d7, a1-a6
.proc SetResFileAttrs
    bsr.w BeginCall
    move.w [ResourceCall::AFTER_WORD,a6],d6
    bsr.w FindMap
    bmi Done
    move.b [ResourceCall::PARAMETERS + 1,a6],[ResourceMap::ATTRIBUTES,a3]
    Done:
    bra OpenResFileRoutine::DropLong
.endproc

;; Begins a call whose last parameter is a file's number. If there is no such file, it ends the call with
;; <ERROR_NO_RESOURCE_FILE> and drops that word.
;; Out: a6 = <ResourceCall>'s frame, a4 = the map's handle, a3 = the map's address, d6 = the file's number
.proc BeginForFile
    move.l [a7]+,d0
    bsr.w BeginCall
    move.l d0,-[a7]
    move.w [a0],d6
    bsr.w FindMap
    bmi NoFile
    rts
    NoFile:
    addq.w #4,a7
    move.w #ERROR_NO_RESOURCE_FILE,[ResErr].w
    DropWord:
    bra.w UpdateResFileRoutine::DropWord
.endproc

;; Finds the resource of a map whose data comes next in the file, whichever type it has. This entry finds the first.
;; References don't count.
;; In: a4 = the map's handle
;; Out: a2 = the entry (<ResourceEntry>), d0 = where its data is, zero = set, or negative = set if there is none
;; Keeps: d1-d7, a1, a3-a7
.proc FindInFileOrder
    moveq #-1,d0
    bra Find

    ;; Finds the next one.
    ;; In: a2 = the last one's entry
    Next:
    move.l [ResourceEntry::PLACE,a2],d0
    and.l [Lo3Bytes].w,d0
    Find:
    movem.l d2-d7/a3-a4,-[a7]
    move.l d0,d2
    bsr.w FirstEntry
    bmi Done

    ; No entry yet: one whose place is -1, and an impossibly great one.
    lea [MinusOne].w,a0
    subq.l #ResourceEntry::PLACE,a0
    move.l a0,d6
    moveq #-1,d7
    lsr.l #1,d7
    NextToCheck:
    tst.b [ResourceEntry::ATTRIBUTES,a2]
    bmi NotNearer
    move.l [ResourceEntry::PLACE,a2],d0
    and.l [Lo3Bytes].w,d0
    cmp.l d0,d2
    bge NotNearer
    cmp.l d0,d7
    ble NotNearer
    move.l d0,d7
    move.l a2,d6
    NotNearer:
    bsr.w NextEntry
    bpl NextToCheck

    ; If there was one, its place is the one in D7.
    movea.l d6,a2
    move.l d7,d0
    move.l [ResourceEntry::PLACE,a2],d7
    and.l [Lo3Bytes].w,d7
    cmp.l d0,d7
    Done:
    movem.l [a7]+,d2-d7/a3-a4
    rts
.endproc

;; Finds how many bytes of the file a resource has: those up to the next one's place or the data's end, with its length.
;; In: a2 = its <ResourceEntry>, a4 = the map's handle
;; Out: d0 = how many, negative = set if it is the last one
;; Keeps: d1-d7, a0-a7
.proc GetPlaceBytes
    movem.l d7/a0-a2,-[a7]
    move.l [ResourceEntry::PLACE,a2],d0
    and.l [Lo3Bytes].w,d0
    move.l d0,d7
    bsr FindInFileOrder::Next
    bpl BeforeAnother
    movea.l [a4],a0
    move.l [ResourceMap::MAP,a0],d0
    sub.l d7,d0
    sub.l [a0],d0
    moveq #-1,d7 ; for the flag
    bra Done
    BeforeAnother:
    sub.l d7,d0
    Done:
    movem.l [a7]+,d7/a0-a2
    rts
.endproc

;; Writes a resource file's changes: the UpdateResFile trap. With <MAP_COMPACT_BIT>, the data that no resource has any
;; more is taken out.
;; In: 4(a7) = the file's number, or 0 for the System file, a word
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc UpdateResFileRoutine
    bsr.w BeginForFile
    bsr.w IsReadOnly
    bne.w DropWord
    bsr.w FindInFileOrder
    bmi Compact
    NextChanged:
    btst #ENTRY_CHANGED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    beq NotChanged
    bsr.w WriteData
    NotChanged:
    bsr.w FindInFileOrder::Next
    beq NextChanged

    ; With a compaction, each resource is loaded and written again where the one before it ends. D7 is how far the next
    ; one goes, and is less than 0. If no resource is left, D7 is still what the caller had in it, but the data's length
    ; changes by it all the same: a mistake.
    Compact:
    bclr #MAP_COMPACT_BIT,[ResourceMap::ATTRIBUTES,a3]
    beq WriteMap
    st [ResLoad].w
    bsr.w FindInFileOrder
    bne EndKnown
    move.l d0,d7
    neg.l d7
    NextToMove:
    tst.l d7
    beq InPlace
    bsr.w LoadData

    ; Its place, but not the attributes, which share the place's highest byte.
    lea [ResourceEntry::PLACE,a2],a0
    move.b [a0],d0
    clr.b [a0]
    add.l d7,[a0]
    move.b d0,[a0]
    bsr.w WriteData
    InPlace:
    bsr GetPlaceBytes
    bmi EndKnown
    move.l d0,d7
    neg.l d7
    bsr.w ReadLength
    addq.l #4,d0
    add.l d0,d7
    bsr.w FindInFileOrder::Next
    bra NextToMove
    EndKnown:
    add.l d7,[ResourceMap::DATA_LENGTH,a3]

    ; The map after the data, then the header, and the file's end.
    WriteMap:
    bclr #MAP_CHANGED_BIT,[ResourceMap::ATTRIBUTES,a3]
    beq DropWord
    move.l [ResourceMap::DATA_LENGTH,a3],d2
    add.l [a3],d2
    move.l d2,[ResourceMap::MAP,a3]
    move.l [ResourceMap::MAP_LENGTH,a3],d0
    move.l a3,d1
    bsr.w WriteResourceFile::AtPlace
    moveq #MAP_HEADER_BYTES,d0
    bsr.w WriteResourceFile
    bsr.w SetResourceFileEnd
    DropWord:
    moveq #2,d0
    bra.w EndCall
.endproc

;; Writes a resource file's changes and closes it, and frees its resources: the CloseResFile trap. For the number 0, all
;; others are closed first.
;; In: 4(a7) = the file's number, or 0 for the System file, a word
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc CloseResFileRoutine
    tst.w [4,a7]
    bne OthersClosed
    bsr.w CloseProgramFiles
    OthersClosed:
    bsr.w BeginForFile
    move.w d6,-[a7]
    Trap UpdateResFile

    ; It isn't checked if there are any.
    bsr.w FirstEntry
    NextResource:
    tst.b [ResourceEntry::ATTRIBUTES,a2]
    bmi NotLoaded
    move.l [ResourceEntry::HANDLE,a2],d0
    beq NotLoaded
    move.l d0,-[a7]
    Trap ReleaseResource
    NotLoaded:
    bsr.w NextEntry
    bpl NextResource

    ; <FindMap> gives the map before this one, or 0 if it is the first.
    bsr.w FindMap
    movea.l [ResourceMap::NEXT,a3],a0
    tst.l d0
    bne NotFirst
    move.l a0,[TopMapHndl].w
    bra Unlinked
    NotFirst:
    movea.l d0,a1
    movea.l [a1],a1
    move.l a0,[ResourceMap::NEXT,a1]
    Unlinked:
    cmpa.l [SysMapHndl].w,a4
    bne NotSystem

    ; Without the System file there is no other: the lists' handles become 0, and <SysMap> -1.
    lea [TopMapHndl].w,a0
    clr.l [a0]+
    clr.l [a0]+
    st [a0]+
    st [a0]+
    bra CloseIt
    NotSystem:
    cmp.w [CurMap].w,d6
    bne CloseIt
    movea.l [a0],a0
    move.w [ResourceMap::REFERENCE,a0],[CurMap].w
    CloseIt:
    bsr.w SetFileBlock
    Trap Close
    move.w d0,[ResErr].w
    movea.l a4,a0
    Trap DisposHandle
    bra UpdateResFileRoutine::DropWord
.endproc

;; Chooses whether changed resources are written before they are purged: the SetResPurge trap. It is for the
;; application's heap.
;; In: 4(a7) = whether, a Boolean in the high byte of a word
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc SetResPurge
    movea.l [ApplZone].w,a0
    move.l [a7]+,d0
    tst.b [a7]+
    pea [WriteBeforePurge,pc]
    bne SetWarning
    clr.l [a7]
    SetWarning:
    move.l [a7]+,[Zone::PURGE_WARNING,a0]
    move.l d0,-[a7]
    rts
.endproc

;; Writes a changed resource before its block is purged: what <SetResPurge> gives a zone as <Zone::PURGE_WARNING>.
;; In: 4(a7) = the block's handle
;; Out: a7 = without the parameter
WriteBeforePurge:
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    btst #RESOURCE_BLOCK_BIT,[a0]
    beq ReturnFromWarning
    move.l a0,-[a7]
    Trap WriteResource

ReturnFromWarning:
    jmp [a1]

;; Chooses whether getting a resource loads its data: the SetResLoad trap.
;; In: 4(a7) = whether, a Boolean in the high byte of a word
;; Out: a7 = without the parameter
.proc SetResLoadRoutine
    movea.l [a7]+,a0
    move.b [a7]+,[ResLoad].w
    jmp [a0]
.endproc

;; Counts the open files' resources of a type: the CountResources trap.
;; In: 4(a7) = the type
;; Out: a7 = without the parameter, (a7) = how many there are, a word that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc CountResourcesRoutine
    bsr.w BeginCall
    move.l [a0],d1
    moveq #0,d7 ; no index: all are counted, below 0
    bsr FindByIndex
    neg.w d7
    move.w d7,[ResourceCall::AFTER_LONG,a6]
    bra.w GetResAttrsRoutine::DropLong
.endproc

;; Goes through the open files' resources of a type until a number of them is reached. References don't count.
;; In: d1 = the type, d7 = the number, a word, or 0 to go through all
;; Out: d0 = -1, negative = set and d7 = the number less how many there are, a word, or negative = clear, a2 = the
;;   <ResourceEntry>, and a3, a4 and d3-d6 as for <FindHandleEntry>
.proc FindByIndex
    bsr.w FirstMap
    NextFile:
    move.l d1,d3
    bsr.w FindType
    bmi AfterFile
    bsr.w GetEntries
    CountThis:
    tst.b [ResourceEntry::ATTRIBUTES,a2]
    bmi NotCounted
    subq.w #1,d7
    beq Done
    NotCounted:
    bsr.w NextEntry
    beq CountThis
    AfterFile:
    bsr.w NextMap
    beq NextFile
    Done:
    rts
.endproc

;; Gets the open files' resource of a type by its index: the GetIndResource trap. The files are counted through from the
;; one opened last.
;; In: 4(a7) = the index, from 1, a word, 6(a7) = the type
;; Out: a7 = without the parameters, (a7) = the resource's handle, or 0, a long that the caller has made room for, and
;;   that stays as it is for an index less than 1
;; Keeps: d1-d7, a1-a6
.proc GetIndResourceRoutine
    bsr.w BeginCall
    move.w [a0]+,d7
    ble DropSixBytes
    move.l [a0]+,d1
    clr.l [a0]+
    bsr FindByIndex
    bmi DropSixBytes

    ;; Loads the resource that was found, and ends the call with it.
    Found:
    bsr.w LoadData
    move.l a0,[ResourceCall::AFTER_SIX,a6]
    DropSixBytes:
    moveq #6,d0
    bra CountTypes::DropBytes
.endproc

;; Counts the types of the open files' resources: the CountTypes trap.
;; Out: (a7) = how many there are, a word that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc CountTypes
    bsr.w BeginCall
    bsr CollectTypes
    unlk a6
    move.w d7,[ResourceCall::PARAMETERS,a6]
    DropNothing:
    moveq #0,d0
    DropBytes:
    bra.w EndCall
.endproc

;; Puts each type that there is on the stack once, under a frame of its own.
;; Out: d7 = how many there are, a word, a7 = the address of the last one, a6 = the frame, which UNLK takes away with
;;   them
.proc CollectTypes
    movea.l [a7]+,a0
    link a6,#0
    moveq #0,d7
    bsr.w FirstMap
    NextFile:
    bsr.w GetTypes
    bmi AfterFile
    NextType:
    move.l [a2],d3
    movea.l a7,a1
    move.w d7,d0
    subq.w #1,d0
    bmi IsNew
    Compare:
    cmp.l [a1]+,d3
    beq Known
    dbf d0,Compare
    IsNew:
    move.l d3,-[a7]
    addq.w #1,d7
    Known:
    addq.l #RESOURCE_TYPE_BYTES,a2
    dbf d5,NextType
    AfterFile:
    bsr.w NextMap
    beq NextFile
    jmp [a0]
.endproc

;; Gets one of the types of the open files' resources: the GetIndType trap.
;; In: 4(a7) = the index, from 1, a word, 6(a7) = where to put the type, or a long 0 if there is none
;; Out: a7 = without the parameters
;; Keeps: d1-d7, a1-a6
.proc GetIndType
    bsr.w BeginCall
    move.w [a0]+,d2
    move.l [a0],d1
    bsr CollectTypes
    movea.l d1,a0
    clr.l [a0]
    subq.w #1,d2
    bmi Done
    cmp.w d2,d7
    ble Done
    asl.w #2,d2
    move.l [0,a7,d2.w],[a0]
    Done:
    unlk a6
    bra GetIndResourceRoutine::DropSixBytes
.endproc

;; Finds a number that none of the open files' resources of a type has: the UniqueID trap.
;; In: 4(a7) = the type
;; Out: a7 = without the parameter, (a7) = the number, 0 to 32767, a word that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc UniqueID
    bsr.w BeginCall
    move.w [Ticks + 2].w,d7
    NextNumber:
    bsr.w FirstMap
    subq.w #2,a7
    Trap Random
    add.w [a7]+,d7
    andi.w #$7FFF,d7
    move.l [ResourceCall::PARAMETERS,a6],d3
    move.w d7,d2
    NextFile:
    bsr.w FindType
    bmi AfterFile
    bsr.w GetEntries
    bsr.w FindNumber
    beq NextNumber
    AfterFile:
    bsr.w NextMap
    beq NextFile
    move.w d2,[ResourceCall::AFTER_LONG,a6]
    bra.w GetResAttrsRoutine::DropLong
.endproc

;; Gets a resource by its type and number: the GetResource trap. The search starts with the current file and goes on
;; with those opened before it. If there is none, <ResErr> stays 0.
;; In: 4(a7) = the number, a word, 6(a7) = the type
;; Out: a7 = without the parameters, (a7) = the resource's handle, or 0, a long that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc GetResourceRoutine
    bsr.w BeginCall
    bsr.w CurrentMap
    move.w [a0]+,d2
    move.l [a0]+,d3
    clr.l [a0]
    NextFile:
    bsr.w FindType
    bmi AfterFile
    bsr.w GetEntries
    bsr.w FindNumber
    beq.w GetIndResourceRoutine::Found
    AfterFile:
    bsr.w NextMap
    beq NextFile
    bra.w GetIndResourceRoutine::DropSixBytes
.endproc

;; Gets a resource by its type and name: the GetNamedResource trap. The search goes from the current file on, and
;; capitals count as small letters.
;; In: 4(a7) = the name's address, 8(a7) = the type
;; Out: a7 = without the parameters, (a7) = the resource's handle, or 0, a long that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc GetNamedResourceRoutine
    bsr.w BeginCall
    bsr CurrentMap
    movea.l [a0],a1
    clr.l [NamedCall::RESULT,a6]
    NextFile:
    move.l [NamedCall::TYPE,a6],d3
    bsr.w FindType
    bmi AfterFile
    bsr.w GetEntries
    NextResource:
    bsr.w GetName
    bmi NotThis

    ; The lengths of the two, for <CmpString>.
    moveq #0,d0
    move.b [a0]+,d0
    swap d0
    move.b [a1]+,d0
    Trap CmpString
    subq.w #1,a1
    beq Found
    NotThis:
    bsr.w NextEntry
    beq NextResource
    AfterFile:
    bsr NextMap
    beq NextFile
    bra Done
    Found:
    bsr.w LoadData
    move.l a0,[NamedCall::RESULT,a6]
    Done:
    moveq #4 + 4,d0
    bra.w EndCall
.endproc

;; Gets the first map to search: that of the file opened last.
;; Out: a4 = the map's handle, a3 = its address, a2 = its address, d6 = the file's number, a word
;; Keeps: d0-d5, d7, a0-a1, a5-a7
.proc FirstMap
    movea.l [TopMapHndl].w,a4
    movea.l [a4],a3
    move.w [ResourceMap::REFERENCE,a3],d6
    bra FindMap::Found
.endproc

;; Gets the current file's map. Gives back the same as <FindMap>.
.proc CurrentMap
    move.w [CurMap].w,d6
.endproc

;; Finds a file's map.
;; In: d6 = the file's number, or 0 for the System file, a word
;; Out: a4 = the map's handle, a3 = its address, a2 = its address, d0 = the handle of the one before it in the list, 0
;;   for the first, zero = set, or d0 = -1 and negative = set if there is none
;; Keeps: d1-d5, d7, a0-a1, a5-a7
.proc FindMap
    tst.w d6
    bmi.w GiveFailure
    bne NumberKnown
    move.w [SysMap].w,d6
    NumberKnown:
    movea.l [TopMapHndl].w,a4
    moveq #0,d0
    bra Check
    Next:
    move.l [ResourceMap::NEXT,a3],d0
    beq.w GiveFailure
    exg d0,a4
    Check:
    movea.l [a4],a3
    cmp.w [ResourceMap::REFERENCE,a3],d6
    bne Next
    Found:
    movea.l a3,a2
    rts
.endproc

;; Gets the next map to search.
;; In: a4 = the last one's handle
;; Out: d0 = 0, a4 = the map's handle, a3 = its address, d6 = the file's number, a word, or d0 = -1 and a4 = 0 if there
;;   is none, and the flags for D0
;; Keeps: d1-d5, d7, a0-a2, a5-a7
.proc NextMap
    movea.l [a4],a3
    movea.l [ResourceMap::NEXT,a3],a4
    move.l a4,d0
    beq GiveFailure
    movea.l [a4],a3
    move.w [ResourceMap::REFERENCE,a3],d6
    bra GiveSuccess
.endproc

;; Finds a map's list of types.
;; In: a4 = the map's handle
;; Out: a3 = the list's address, a2 = its first <ResourceType>, d5 = how many there are less 1, a word, and the flags
;;   for it
;; Keeps: d0-d4, d6-d7, a0-a1, a4-a7
.proc GetTypes
    movea.l [a4],a3
    adda.w [ResourceMap::TYPES,a3],a3
    movea.l a3,a2
    move.w [a2]+,d5
    rts
.endproc

;; Finds a map's first entry.
;; In: a4 = the map's handle
;; Out: a3 = the list of types, a2 = the first type's first <ResourceEntry>, d3 = that type, d4 = how many entries it
;;   has less 1, d5 = how many types there are less 1, a word, and the flags for that
.proc FirstEntry
    bsr GetTypes
    move.l [a2],d3
    bsr GetEntries
    tst.w d5
    rts
.endproc

;; Finds the entry of a number.
;; In: d2 = the number, a word, a2 = a type's first <ResourceEntry>, d4 = how many there are less 1, a word
;; Out: d0 = 0 and a2 = the entry, d4 = how many follow it, or d0 = -1 for none, and the flags for D0
;; Keeps: d1-d3, d5-d7, a0-a1, a3-a7
.proc FindNumber
    cmp.w [a2],d2
    beq GiveSuccess
    adda.w #RESOURCE_ENTRY_BYTES,a2
    dbf d4,FindNumber
    bra GiveFailure
.endproc

;; Finds a type in a map.
;; In: d3 = the type, a4 = the map's handle
;; Out: a3 = the list of types, d0 = 0, a2 = the <ResourceType>, d5 = how many follow it, or d0 = -1 for none, and the
;;   flags for D0
;; Keeps: d1-d4, d6-d7, a0-a1, a4-a7
.proc FindType
    bsr GetTypes
    bmi GiveFailure
    Next:
    cmp.l [a2],d3
    beq GiveSuccess
    addq.w #RESOURCE_TYPE_BYTES,a2
    dbf d5,Next
    bra GiveFailure
.endproc

;; Finds a type's entries.
;; In: a3 = the list of types, a2 = the <ResourceType>
;; Out: a2 = its first <ResourceEntry>, d4 = how many there are less 1, a word
;; Keeps: d0-d3, d5-d7, a0-a1, a3-a7
.proc GetEntries
    move.w [ResourceType::LAST,a2],d4
    movea.w [ResourceType::ENTRIES,a2],a2
    adda.l a3,a2
    rts
.endproc

;; Gives 0.
;; Out: d0 = 0
;; Keeps: d1-d7, a0-a7
.proc GiveSuccess
    moveq #0,d0
    rts
.endproc

;; Begins a call: makes its frame.
;; In: 4(a7) = the call's return address, over its parameters
;; Out: a6 = <ResourceCall>'s frame, a0 = the address of the last parameter, (a7) = registers that <EndCall> restores,
;;   ResErr = 0
;; Keeps: d0-d7, a1-a5
.proc BeginCall
    clr.w [ResErr].w
    movea.l [a7]+,a0
    link a6,#ResourceCall::LOCALS
    movem.l d1-d7/a1-a4,-[a7]
    move.l a0,-[a7]
    lea [ResourceCall::PARAMETERS,a6],a0
    rts
.endproc

;; Ends a call that <BeginCall> began: takes its parameters off the stack, and returns to its caller, or if there was an
;; error to the program's routine for them.
;; In: d0 = how many bytes of parameters there are, a long, a6 = <ResourceCall>'s frame, ResErr = the error or 0
;; Out: d0 = <ResErr>, a word, d1-d7 = as before the call, a1-a4 = as before the call
.proc EndCall
    movem.l [a7]+,d1-d7/a1-a4
    unlk a6
    movea.l [a7]+,a0
    adda.l d0,a7
    move.l a0,-[a7]
    move.w [ResErr].w,d0
    beq Done

    ; RTS goes to the routine, whose own goes back to the caller.
    move.l [ResErrProc].w,-[a7]
    bne Done
    addq.w #4,a7
    Done:
    rts
.endproc

;; Gives -1.
;; Out: d0 = -1
;; Keeps: d1-d7, a0-a7
.proc GiveFailure
    moveq #-1,d0
    rts
.endproc

;; Finds the current file's reference to a resource of the System file.
;; In: a1 = the resource's handle, or 0
;; Out: d0 = 0, a2 = the reference's <ResourceEntry>, or d0 = -1 if there is none, and the flags for D0; a3, a4 and
;;   d3-d6 are as for <FindHandleEntry>
;; Keeps: d1, d7, a0-a1
.proc FindReference
    bsr FindHandleEntry
    bmi GiveFailure
    cmp.w [SysMap].w,d6
    bne GiveFailure

    ; The current file's resources of the same type.
    move.w [a2],d2
    bsr.w CurrentMap
    bsr FindType
    bmi GiveFailure
    bsr GetEntries
    NextResource:
    tst.b [ResourceEntry::ATTRIBUTES,a2]
    bpl NotThis
    cmp.w [ResourceEntry::REFERRED + ResourceEntry::NUMBER,a2],d2
    beq GiveSuccess
    NotThis:
    bsr NextEntry
    beq NextResource
    bra GiveFailure
.endproc

;; Finds the entry of a resource's handle.
;; In: a1 = the handle, or 0
;; Out: d0 = 0, a2 = the <ResourceEntry>, a3 = the list of types, a4 = the map's handle, d3 = the type, d4 = how many
;;   entries of the type follow it, d5 = how many types follow, d6 = the file's number, or d0 = -1 if there is none, and
;;   the flags for D0
;; Keeps: d1-d2, d7, a0-a1
.proc FindHandleEntry
    move.l a1,d0
    beq GiveFailure
    bsr.w FirstMap
    NextFile:
    bsr.w FirstEntry
    bmi AfterFile
    NextResource:
    tst.b [ResourceEntry::ATTRIBUTES,a2]
    bmi NotThis
    cmpa.l [ResourceEntry::HANDLE,a2],a1
    beq GiveSuccess
    NotThis:
    bsr NextEntry
    bpl NextResource
    AfterFile:
    bsr.w NextMap
    beq NextFile
    bra GiveFailure
.endproc

;; Finds a resource's name.
;; In: a2 = the <ResourceEntry>, a4 = the map's handle
;; Out: a0 = the name's address, d0 = 0, or a0 = the address of an empty name and d0 = -1 if it has none, and the flags
;;   for D0
;; Keeps: d1-d7, a1-a7
.proc GetName
    move.w [ResourceEntry::NAME,a2],d0
    bmi NoName
    movea.l [a4],a0
    adda.w [ResourceMap::NAMES,a0],a0
    adda.w d0,a0
    bra.w GiveSuccess
    NoName:
    lea [EmptyResourceFile,pc],a0
    bra GiveFailure
.endproc

;; Goes to a map's next entry.
;; In: a2 = the last one, a3 = the list of types, d4 = how many of the type follow it, d5 = how many types follow, words
;; Out: a2 = the <ResourceEntry>, d0 = 0, or 1 if it is of the next type, with d3 = that type, or -1 if there is none,
;;   d4 and d5 = as before for this one, and the flags for D0
;; Keeps: d1-d2, d6-d7, a0-a1, a3-a7
.proc NextEntry
    adda.w #RESOURCE_ENTRY_BYTES,a2
    subq.w #1,d4
    bpl.w GiveSuccess
    subq.w #1,d5
    bmi GiveFailure

    ; The place of the type in the list: 8 bytes for each, after the count.
    move.w [a3],d0
    sub.w d5,d0
    asl.w #3,d0
    move.l [2 + ResourceType::TYPE,a3,d0.w],d3
    move.w [2 + ResourceType::LAST,a3,d0.w],d4
    moveq #1,d0
    rts
.endproc

;; Gets a resource's handle, and with <ResLoad> its data, from the file if it isn't in memory.
;; In: a2 = its <ResourceEntry>, d3 = its type, a3 = the list of types, a4 = the map's handle, a6 = <ResourceCall>'s
;;   frame, d6 = the file's number
;; Out: a0 = the handle, or 0 for an error, which <ResErr> has, or for a reference whose resource isn't there, a2 =
;;   the <ResourceEntry> and a3 = the list of types, both elsewhere if the map moved, but for a reference A2 is behind
;;   its first 8 bytes
;; Keeps: d3-d7, a1, a4-a6
.proc LoadData
    move.b [ResourceEntry::ATTRIBUTES,a2],d1
    bpl InFile

    ; A reference: gets the System file's resource by the name that the reference has for it, or else by the number.
    bsr SwitchFiles
    addq.w #ResourceEntry::REFERRED,a2
    move.w [a2],d1
    bsr GetName
    bmi ByNumber
    subq.w #4,a7
    move.l d3,-[a7]
    move.l a0,-[a7]
    Trap GetNamedResource
    movea.l [a7]+,a0
    move.l a0,d0
    bne SwitchFiles
    ByNumber:
    subq.w #4,a7
    move.l d3,-[a7]
    move.w d1,-[a7]
    Trap GetResource
    movea.l [a7]+,a0

    ;; Makes the System file the current one, and the current one the System file, or back.
    ;; Keeps: d1-d7, a0-a7
    SwitchFiles:
    move.w [CurMap].w,d0
    move.w [SysMap].w,[CurMap].w
    move.w d0,[SysMap].w
    rts
    InFile:
    move.l [TheZone].w,-[a7]
    btst #ENTRY_IN_SYSTEM_BIT,d1
    beq ZoneKnown
    move.l [SysZone].w,[TheZone].w
    ZoneKnown:
    movea.l [ResourceEntry::HANDLE,a2],a0
    suba.l [a4],a3 ; the map may move, so A2 and A3 become offsets in it
    tst.b [ResLoad].w
    beq NotLoaded

    ; The first time, a new block.
    move.l a0,d0
    bne CheckPurged
    bsr MeasureIt
    Trap NewHandle
    beq ReadIt
    bra Failed

    ;; Finds how long its data is, and if it is to be locked, makes room for it low in the heap.
    ;; Out: d0 = the length, a2 = its place in the map, d2 = the length too, if the block is to be locked
    MeasureIt:
    bsr ReadLength
    suba.l [a4],a2
    btst #ENTRY_LOCKED_BIT,d1
    beq NotLocked
    move.l d0,d2
    Trap ResrvMem
    move.l d2,d0
    NotLocked:
    rts

    ; Or one for a purged block's handle.
    CheckPurged:
    tst.l [a0]
    bne CheckHandle
    bsr MeasureIt
    Trap ReallocHandle
    bmi Failed
    ReadIt:
    adda.l [a4],a2
    move.l a0,[ResourceEntry::HANDLE,a2]
    bsr ReadData
    bsr SetHandleFlags
    move.w [ResErr].w,d0
    beq CheckHandle
    suba.l [a4],a2
    Failed:
    move.w d0,[ResErr].w
    suba.l a0,a0
    bra HandleMade

    ; Without <ResLoad>, only a handle for later.
    NotLoaded:
    move.l a0,d0
    bne CheckHandle
    suba.l [a4],a2
    moveq #4,d0
    Trap NewHandle
    Trap EmptyHandle
    HandleMade:
    adda.l [a4],a2
    CheckHandle:
    move.l a0,d0
    beq Done
    move.l a0,[ResourceEntry::HANDLE,a2]
    Done:
    adda.l [a4],a3
    move.l [a7]+,[TheZone].w
    rts
.endproc

;; Gives a master pointer the flags for a resource's attributes.
;; In: a0 = the handle, d1 = the attributes, a byte
;; Out: d1 = changed
;; Keeps: d0, d2-d7, a0-a7
.proc SetHandleFlags
    ; <ENTRY_PURGEABLE_BIT> goes to extend and <ENTRY_LOCKED_BIT> to the sign.
    lsl.b #3,d1
    bpl NotLocked
    moveq #-$80 | 1,d1
    bra Turn
    NotLocked:
    moveq #-$80,d1

    ; They come out as <PURGEABLE_BIT> and <LOCKED_BIT>, and the 1 that was bit 7 as <RESOURCE_BLOCK_BIT>.
    Turn:
    roxr.b #2,d1
    andi.b #(1 << RESOURCE_BLOCK_BIT) - 1,[a0]
    or.b d1,[a0]
    rts
.endproc

;; Reads how long a resource's data is in the file. The resource is then no longer marked as changed.
;; In: a2 = its <ResourceEntry>, a4 = the map's handle, a6 = <ResourceCall>'s frame, d6 = the file's number
;; Out: d0 = the length
;; Keeps: d1-d7, a0-a7
.proc ReadLength
    movem.l d1-d2/a0-a1,-[a7]
    bsr GetFilePlace
    subq.l #4,a7
    move.l a7,d1
    moveq #4,d0
    bsr ReadResourceFile
    move.l [a7]+,d0
    movem.l [a7]+,d1-d2/a0-a1
    rts
.endproc

;; Reads a resource's data into its block, whose handle its entry has. Takes the same as <ReadLength>.
;; Keeps: d0-d7, a0-a7
.proc ReadData
    movem.l d0-d2/a0-a1,-[a7]
    bsr GetFilePlace
    bsr ReadLength
    addq.l #4,d2
    move.l [a1],d1
    bsr ReadResourceFile
    Done:
    movem.l [a7]+,d0-d2/a0-a1
    rts
.endproc

;; Finds where a resource is in the file, and takes it as no longer changed.
;; In: a2 = its <ResourceEntry>, a4 = the map's handle
;; Out: d2 = the place of its length, which is before the data, a1 = its handle, a0 = the map's address
;; Keeps: d0-d1, d3-d7, a2-a7
.proc GetFilePlace
    andi.b #$FF - (1 << ENTRY_CHANGED_BIT),[ResourceEntry::ATTRIBUTES,a2]
    movea.l [a4],a0
    move.l [ResourceEntry::PLACE,a2],d2
    and.l [Lo3Bytes].w,d2
    add.l [a0],d2
    movea.l [ResourceEntry::HANDLE,a2],a1
    rts
.endproc

;; Writes a resource's length and data to its place in the file. If its block was purged, that is a length of 0. So it
;; is, by mistake, if bit 15 of the length is set, as for 32768 to 65535 bytes: the flags after the trap are those of
;; the low word only. Takes the same as <ReadLength>.
;; Keeps: d0-d7, a0-a7
.proc WriteData
    movem.l d0-d2/a0-a1,-[a7]
    bsr GetFilePlace
    movea.l a1,a0
    Trap GetHandleSize
    bpl LengthKnown
    moveq #0,d0
    LengthKnown:
    move.l d0,-[a7]
    move.l a7,d1
    moveq #4,d0
    bsr WriteResourceFile::AtPlace
    addq.l #4,d2
    move.l [a1],d1
    move.l [a7]+,d0
    bsr WriteResourceFile::AtPlace
    bra ReadData::Done
.endproc

;; Fills in the block for the File Manager.
;; In: d6 = the file's number, d1 = the buffer's address, d0 = how many bytes, d2 = the place in the file, a6 =
;;   <ResourceCall>'s frame
;; Out: a0 = the block
;; Keeps: d0-d7, a1-a7
.proc SetFileBlock
    lea [ResourceCall::BLOCK + IoParam::REFERENCE,a6],a0
    move.w d6,[a0]+
    addq.w #IoParam::BUFFER - (IoParam::REFERENCE + 2),a0
    move.l d1,[a0]+
    move.l d0,[a0]+
    addq.w #IoParam::POSITION_MODE - IoParam::ACTUAL,a0
    move.w #FROM_START,[a0]+
    move.l d2,[a0]+
    lea [ResourceCall::BLOCK,a6],a0
    rts
.endproc

;; Reads from a resource file.
;; In: d6 = the file's number, d1 = the buffer's address, d0 = how many bytes, d2 = the place in the file, a6 =
;;   <ResourceCall>'s frame
;; Out: ResErr = the error or 0, and the flags for it
;; Keeps: d0-d7, a0-a7
.proc ReadResourceFile
    movem.l d0/a0-a1,-[a7]
    bsr SetFileBlock
    Trap Read
    bra WriteResourceFile::SetError
.endproc

;; Writes to a resource file. This entry writes at its start. Takes the same as <ReadResourceFile>, but the place. Gives
;; back the same as <ReadResourceFile>.
;; Keeps: d0-d1, d3-d7, a0-a7
.proc WriteResourceFile
    moveq #0,d2

    ;; Writes at the place in D2.
    AtPlace:
    movem.l d0/a0-a1,-[a7]
    bsr SetFileBlock
    Trap Write
    SetError:
    move.w d0,[ResErr].w
    Restore:
    movem.l [a7]+,d0/a0-a1
    rts
.endproc

;; Sets a resource file's end behind its map, unless it isn't written to. Gives back the same as <ReadResourceFile>, but
;; <ResErr> stays if the file isn't written to.
;; In: a4 = the map's handle, d6 = the file's number, a6 = <ResourceCall>'s frame
;; Keeps: d0-d7, a0-a7
.proc SetResourceFileEnd
    movem.l d0/a0-a1,-[a7]
    bsr IsReadOnly
    bne WriteResourceFile::Restore
    bsr SetFileBlock
    movea.l [a4],a1
    move.l [ResourceMap::MAP,a1],d0
    add.l [ResourceMap::MAP_LENGTH,a1],d0
    move.l d0,[IoParam::MISCELLANEOUS,a0]
    Trap SetEOF
    bra WriteResourceFile::SetError
.endproc

;; Gives a changed resource another place in the file, behind all others, if it no longer fits where it is.
;; In: a2 = its <ResourceEntry>, a4 = the map's handle, d6 = the file's number, a6 = <ResourceCall>'s frame
.proc GivePlace
    bsr GetNeededBytes
    bsr.w GetPlaceBytes
    bpl BeforeAnother

    ; The last one: the data only becomes longer.
    sub.l d0,d1
    ble Done
    bsr LengthenData
    bra MapChanged

    ; Finds how many bytes of the file it needs, with its length: D0 and D1.
    GetNeededBytes:
    movea.l [ResourceEntry::HANDLE,a2],a0
    Trap GetHandleSize
    addq.w #4,d0
    move.l d0,d1
    rts

    ; Makes the file's data D1 bytes longer. D0 gets where it ended, and A0 is the map's address.
    LengthenData:
    movea.l [a4],a0
    addq.l #ResourceMap::MAP,a0
    add.l d1,[a0]+
    move.l [a0],d0
    add.l d1,[a0]
    subq.l #ResourceMap::DATA_LENGTH,a0
    rts
    BeforeAnother:
    cmp.l d0,d1
    ble Done
    movea.l [a4],a0
    bset #MAP_COMPACT_BIT,[ResourceMap::ATTRIBUTES,a0]

    ;; Gives it that whether it fits or not.
    AtEnd:
    bsr GetNeededBytes
    bsr LengthenData

    ; The attributes, which share the place's highest byte.
    move.b [ResourceEntry::ATTRIBUTES,a2],-[a7]
    move.l d0,[ResourceEntry::PLACE,a2]
    move.b [a7]+,[ResourceEntry::ATTRIBUTES,a2]
    MapChanged:
    bset #MAP_CHANGED_BIT,[ResourceMap::ATTRIBUTES,a0]
    Done:
    bra SetResourceFileEnd
.endproc

;; Finds if a resource file isn't written to.
;; In: a4 = the map's handle
;; Out: a0 = the map's address, zero = clear if it isn't
;; Keeps: d0-d7, a1-a7
.proc IsReadOnly
    movea.l [a4],a0
    btst #MAP_READ_ONLY_BIT,[ResourceMap::ATTRIBUTES,a0]
    rts
.endproc

;; Finds if there is room for a change: in memory for the map to grow by <SPARE_BYTES>, and on the disk for those and
;; the resource's data. The map and the file are as long as before then.
;; In: a1 = the resource's handle, or 0 for no data, a4 = the map's handle, d6 = the file's number, a2 = an address in
;;   the map, a3 = an address in the map, a6 = <ResourceCall>'s frame
;; Out: a2 = the address after the map moved, a3 = the address after the map moved, ResErr = the error or 0, and the
;;   flags for it
;; Keeps: d0-d7, a0-a1, a4-a7
.proc CheckRoom
    movem.l d0-d2/a0-a1,-[a7]
    suba.l [a4],a3
    suba.l [a4],a2
    moveq #SPARE_BYTES >> 2,d1
    asl.w #2,d1
    movea.l a4,a0
    Trap GetHandleSize
    move.l d0,d2
    add.l d1,d0
    Trap SetHandleSize
    exg d0,d2
    Trap SetHandleSize
    tst.w d2
    bmi SetError
    bsr IsReadOnly
    bne SetError
    move.l a1,d0
    beq BytesKnown
    movea.l a1,a0
    Trap GetHandleSize
    move.l d0,d2
    bmi SetError
    add.l d0,d1
    BytesKnown:
    bsr.w SetFileBlock
    lea [IoParam::MISCELLANEOUS,a0],a1
    Trap GetEOF
    move.l [a1],d2
    add.l d1,[a1]
    Trap SetEOF
    exg d0,d2
    move.l d0,[a1]
    Trap SetEOF
    SetError:
    move.w d2,[ResErr].w
    adda.l [a4],a3
    adda.l [a4],a2
    movem.l [a7]+,d0-d2/a0-a1
    rts
.endproc

;; Loads a resource's data if it isn't in memory, whatever <ResLoad> says: the LoadResource trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter, d0 = kept, a0 = kept
;; Keeps: d0-d7, a0-a6
.proc LoadResourceRoutine
    movem.l d0/a0,-[a7]

    ; The call ends at <LoadResourceRoutine::RestoreRegisters>, which does the rest.
    pea [RestoreRegisters,pc]
    bsr.w BeginCall
    movea.l [LoadCall::HANDLE,a6],a1
    tst.l [a1]
    bne EndIt
    bsr.w FindHandleEntry
    beq LoadIt
    move.w #ERROR_NO_RESOURCE,[ResErr].w
    bra EndIt
    LoadIt:
    move.b [ResLoad].w,-[a7]
    st [ResLoad].w
    bsr.w LoadData
    move.b [a7]+,[ResLoad].w
    EndIt:
    bra.w CountTypes::DropNothing
    RestoreRegisters:
    movem.l [a7]+,d0/a0
    move.l [a7]+,[a7]
    rts
.endproc

;; Frees a resource's block, unless it was changed: the ReleaseResource trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc ReleaseResourceRoutine
    bsr BeginForHandle
    btst #ENTRY_CHANGED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne DetachResourceRoutine::DropLong
    movea.l a1,a0
    Trap DisposHandle
    bra DetachResourceRoutine::ForgetHandle
.endproc

;; Makes a resource's block an ordinary one, which the Resource Manager no longer knows, unless it was changed: the
;; DetachResource trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc DetachResourceRoutine
    bsr BeginForHandle
    btst #ENTRY_CHANGED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne DropLong
    bclr #RESOURCE_BLOCK_BIT,[a1]
    ForgetHandle:
    clr.l [ResourceEntry::HANDLE,a2]
    DropLong:
    bra ChangedResource::DropLong
.endproc

;; Marks a resource as changed, so that it is written to the file later: the ChangedResource trap. It gets another place
;; in the file now if it needs one.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc ChangedResource
    bsr BeginForHandle

    ; It can't be purged meanwhile.
    move.b [a1],d7
    bclr #PURGEABLE_BIT,[a1]
    btst #ENTRY_PROTECTED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne Done
    bsr.w CheckRoom
    bmi Done
    bset #ENTRY_CHANGED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bsr.w GivePlace
    Done:
    move.b d7,[a1]
    DropLong:
    bra GetResAttrsRoutine::DropLong
.endproc

;; Writes a resource's data to the file if it was changed: the WriteResource trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc WriteResourceRoutine
    bsr BeginForHandle
    bsr.w IsReadOnly
    bne Done
    btst #ENTRY_CHANGED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    beq Done
    bsr.w WriteData
    Done:
    bra GetResAttrsRoutine::DropLong
.endproc

;; Begins a call whose only parameter is a resource's handle. If there is no such resource, it ends the call with
;; <ERROR_NO_RESOURCE> and drops that long.
;; Out: a6 = <ResourceCall>'s frame, a1 = the handle, and the rest as for <FindHandleEntry>
.proc BeginForHandle
    move.l [a7]+,d0
    bsr.w BeginCall
    move.l d0,-[a7]
    movea.l [a0],a1
    bsr.w FindHandleEntry
    beq CurResFile::Return
    addq.w #4,a7
    move.w #ERROR_NO_RESOURCE,[ResErr].w
    bra GetResAttrsRoutine::DropLong
.endproc

;; Finds which file a resource is from: the HomeResFile trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter, (a7) = the file's number, 0 for the System file, or -1 for an error, a word that the
;;   caller has made room for
;; Keeps: d1-d7, a1-a6
.proc HomeResFile
    move.w [MinusOne].w,[8,a7]
    bsr BeginForHandle
    cmp.w [SysMap].w,d6
    bne NumberKnown
    moveq #0,d6
    NumberKnown:
    move.w d6,[ResourceCall::AFTER_LONG,a6]
    bra GetResAttrsRoutine::DropLong
.endproc

;; Gets the current file's number: the CurResFile trap.
;; Out: (a7) = the number, a word that the caller has made room for
;; Keeps: d0-d7, a0-a6
.proc CurResFile
    move.w [CurMap].w,[4,a7]
    Return:
    rts
.endproc

;; Gets a resource's attributes: the GetResAttrs trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter, (a7) = the attributes (<ResourceEntry::ATTRIBUTES>), in the low byte of a word that
;;   the caller has made room for, and that stays as it is after an error
;; Keeps: d1-d7, a1-a6
.proc GetResAttrsRoutine
    bsr.w BeginCall
    movea.l [a0],a1
    bsr FindFirstReference
    bmi DropLong
    move.b [ResourceEntry::ATTRIBUTES,a2],[ResourceCall::AFTER_LONG + 1,a6]

    ;; Ends a call that has a long, or 4 bytes, of parameters.
    DropLong:
    moveq #4,d0
    bra GetResInfoRoutine::DropBytes
.endproc

;; Sets a resource's attributes: the SetResAttrs trap. The map isn't marked as changed by that.
;; In: 4(a7) = the attributes (<ResourceEntry::ATTRIBUTES>), the low byte of a word, 6(a7) = the resource's handle
;; Out: a7 = without the parameters
;; Keeps: d1-d7, a1-a6
.proc SetResAttrs
    bsr.w BeginCall
    movea.l [ResourceCall::AFTER_WORD,a6],a1
    bsr FindFirstReference
    bmi Done
    move.b [ResourceCall::PARAMETERS + 1,a6],[ResourceEntry::ATTRIBUTES,a2]
    Done:
    bra.w GetIndResourceRoutine::DropSixBytes
.endproc

;; Finds the current file's reference to a resource, or if it has none the resource, by going on into <FindOrFail>.
;; In: a1 = the handle
;; Out: d0 = 0 and a2 = the <ResourceEntry>, or d0 = -1 if there is neither, and the flags for D0
.proc FindFirstReference
    bsr.w FindReference
    beq FindOrFail::Done
.endproc

;; Finds the entry of a resource's handle, and sets <ERROR_NO_RESOURCE> if there is none. Gives back the same as
;; <FindHandleEntry>.
;; In: a1 = the handle
.proc FindOrFail
    bsr.w FindHandleEntry
    beq Done
    move.w #ERROR_NO_RESOURCE,[ResErr].w
    Done:
    rts
.endproc

;; Gets a resource's number, type and name: the GetResInfo trap. If there is no such resource, they are -1, 0 and empty.
;; In: 4(a7) = where to put the name, 8(a7) = where to put the type, 12(a7) = where to put the number, a word, 16(a7) =
;;   the resource's handle
;; Out: a7 = without the parameters
;; Keeps: d1-d7, a1-a6
.proc GetResInfoRoutine
    bsr.w BeginCall
    movea.l [GetInfoCall::HANDLE,a6],a1
    bsr FindFirstReference
    beq EntryKnown
    lea [MinusOne].w,a2
    moveq #0,d3
    EntryKnown:
    lea [GetInfoCall::NUMBER,a6],a0
    movea.l [a0],a1
    move.w [a2],[a1]
    movea.l -[a0],a1
    move.l d3,[a1]
    movea.l -[a0],a1
    clr.b [a1]
    bsr.w GetName
    bmi NameGiven
    bsr CopyResourceName
    NameGiven:
    moveq #4 * 4,d0
    DropBytes:
    bra.w EndCall
.endproc

;; Copies a string.
;; In: a0 = its address, a1 = where to
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc CopyResourceName
    moveq #0,d0
    move.b [a0],d0
    addq.l #1,d0
    Trap BlockMove
    rts
.endproc

;; Changes a resource's number and name: the SetResInfo trap. The map isn't marked as changed by that.
;; In: 4(a7) = the address of the new name, or 0 to keep the name, 8(a7) = the new number, a word, 10(a7) = the
;;   resource's handle
;; Out: a7 = without the parameters
;; Keeps: d1-d7, a1-a6
.proc SetResInfo
    bsr.w BeginCall
    movea.l [SetInfoCall::HANDLE,a6],a1
    bsr FindFirstReference
    bmi DropTenBytes
    btst #ENTRY_PROTECTED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne DropTenBytes
    suba.l a1,a1
    bsr.w CheckRoom
    bmi DropTenBytes
    move.w [SetInfoCall::NUMBER,a6],[a2]
    move.l [SetInfoCall::NAME,a6],d0
    beq DropTenBytes
    movea.l d0,a0
    bsr.w RemoveName
    bsr.w AddName
    DropTenBytes:
    moveq #4 + 2 + 4,d0
    bra GetResInfoRoutine::DropBytes
.endproc

;; Makes a block a resource of the current file: the AddResource trap. Its data is written later.
;; In: 4(a7) = the name's address, 8(a7) = the number, a word, 10(a7) = the type, 14(a7) = the block's handle
;; Out: a7 = without the parameters
;; Keeps: d1-d7, a1-a6
.proc AddResource
    bsr.w BeginCall
    move.w #ERROR_NOT_ADDED,[ResErr].w
    movea.l [AddCall::HANDLE,a6],a1
    move.l a1,d0
    beq Done

    ; One that is a resource already isn't added.
    bsr.w FindHandleEntry
    beq Done
    bsr.w CurrentMap
    bsr.w CheckRoom
    bmi Done
    move.l [AddCall::TYPE,a6],d3
    bsr AddEntry
    move.w [AddCall::NUMBER,a6],[a2]+
    move.w [MinusOne].w,[a2]+
    move.l #NEW_ENTRY,[a2]+
    movea.l [AddCall::HANDLE,a6],a0
    bset #RESOURCE_BLOCK_BIT,[a0]
    move.l a0,[a2]
    subq.l #ResourceEntry::HANDLE,a2
    movea.l [AddCall::NAME,a6],a0
    bsr.w AddName
    bsr.w GivePlace::AtEnd
    Done:
    moveq #4 + 2 + 4 + 4,d0
    bra.w GetResInfoRoutine::DropBytes
.endproc

;; Makes room in a map for a resource of a type, in front of those of the type, or with a new type at the lists' end.
;; In: a4 = the map's handle, a3 = the map's address, d3 = the type, d6 = the file's number, a6 =
;;   <ResourceCall>'s frame
;; Out: a2 = the new <ResourceEntry>
.proc AddEntry
    bset #MAP_CHANGED_BIT,[ResourceMap::ATTRIBUTES,a3]
    bsr.w FindType
    beq HasType
    moveq #RESOURCE_TYPE_BYTES + RESOURCE_ENTRY_BYTES,d0
    bsr.w ChangeListsEnd
    bsr.w GetTypes
    bmi TypesEnd
    bsr.w GetEntries

    ; The entries go up by 8, and the new type goes in front of them.
    TypesEnd:
    movea.l a2,a3
    movea.l [a4],a2
    adda.w [ResourceMap::NAMES,a2],a2
    suba.w #RESOURCE_TYPE_BYTES + RESOURCE_ENTRY_BYTES,a2
    moveq #RESOURCE_TYPE_BYTES,d0
    movea.l a3,a0
    movea.l a2,a1
    bsr.w ShiftBytes
    movea.l [a4],a0
    adda.w [ResourceMap::TYPES,a0],a0
    addq.w #1,[a0]

    ; Its <ResourceType>: one resource, where the entries ended.
    move.l d3,[a3]+
    clr.w [a3]+
    suba.l a0,a1
    move.w a1,[a3]
    addq.l #RESOURCE_TYPE_BYTES,a2
    move.w [a0]+,d5
    bra MoveTypes
    HasType:
    moveq #RESOURCE_ENTRY_BYTES,d0
    bsr.w ChangeListsEnd
    movea.l [a4],a1
    adda.w [ResourceMap::NAMES,a1],a1
    suba.w d0,a1
    bsr.w FindType

    ; The type's entries and those after them go up by 12.
    move.l a2,-[a7]
    addq.w #1,[ResourceType::LAST,a2]
    movea.w [ResourceType::ENTRIES,a2],a2
    adda.l a3,a2
    movea.l a2,a0
    moveq #RESOURCE_ENTRY_BYTES,d0
    bsr.w ShiftBytes
    movea.l [a7]+,a0
    bra NextToMove

    ;; Corrects where types' entries are.
    ;; In: a0 = the first <ResourceType>, d5 = how many there are less 1, a word, d0 = how far the entries went up, a
    ;;   word
    MoveTypes:
    add.w d0,[ResourceType::ENTRIES,a0]
    NextToMove:
    addq.w #RESOURCE_TYPE_BYTES,a0
    dbf d5,MoveTypes
    rts
.endproc

;; Gives the current file a reference to a resource of the System file: the AddReference trap. It fails if the current
;; file is the System file or has one already.
;; In: 4(a7) = the reference's name, 8(a7) = its number, a word, 10(a7) = the resource's handle
;; Out: a7 = without the parameters
;; Keeps: d1-d7, a1-a6
.proc AddReference
    bsr.w BeginCall
    move.w #ERROR_REFERENCE_NOT_ADDED,[ResErr].w
    move.w [CurMap].w,d0
    cmp.w [SysMap].w,d0
    beq DropTenBytes
    movea.l [ResourceCall::AFTER_SIX,a6],a1
    bsr.w FindReference
    beq DropTenBytes
    bsr.w FindHandleEntry
    bmi DropTenBytes
    cmp.w [SysMap].w,d6
    bne DropTenBytes
    bsr.w GetName
    move.l a0,-[a7]
    move.w [a2],-[a7]
    bsr.w CurrentMap
    suba.l a1,a1
    bsr.w CheckRoom
    beq HasRoom
    addq.w #6,a7 ; the name's address and the number
    bra.w DropTenBytes
    HasRoom:
    bsr.w AddEntry
    movea.l [ResourceCall::PARAMETERS,a6],a0
    bsr.w AddName
    move.w [ResourceCall::AFTER_LONG,a6],[a2]
    clr.l [ResourceEntry::PLACE,a2]
    bset #ENTRY_REFERENCE_BIT,[ResourceEntry::ATTRIBUTES,a2]

    ; And the number and the name that the resource has.
    addq.w #ResourceEntry::REFERRED,a2
    move.w [a7]+,[a2]
    movea.l [a7]+,a0
    bsr.w AddName
    DropTenBytes:
    bra.w SetResInfo::DropTenBytes
.endproc

;; Takes a resource out of the current file, but leaves its block: the RmveResource trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc RmveResource
    bsr.w BeginCall
    move.w #ERROR_NOT_REMOVED,[ResErr].w
    movea.l [a0],a1
    bsr.w FindHandleEntry
    bmi DropLong
    btst #ENTRY_PROTECTED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne DropLong
    cmp.w [CurMap].w,d6
    bne DropLong
    bclr #RESOURCE_BLOCK_BIT,[a1]
    moveq #COMPACT_AND_WRITE,d0

    ;; Takes an entry out of a map, and ends the call.
    ;; In: a2 = the <ResourceEntry>, d0 = the bits to set in <ResourceMap::ATTRIBUTES>, a byte, d3 = the type, a4 = the
    ;;   map's handle, d6 = the file's number, a6 = <ResourceCall>'s frame
    Remove:
    movea.l [a4],a0
    or.b d0,[ResourceMap::ATTRIBUTES,a0]
    bsr.w RemoveName
    moveq #-RESOURCE_ENTRY_BYTES,d7
    movea.l a2,a0
    suba.w d7,a0
    bsr.w FindType
    movea.l [a4],a1
    adda.w [ResourceMap::NAMES,a1],a1
    move.l d7,d0
    bsr.w ShiftBytes
    movea.l a2,a0
    addq.w #RESOURCE_TYPE_BYTES,a0
    subq.w #1,d5
    bmi TypesMoved
    bsr.w AddEntry::MoveTypes

    ; If it was the only one of its type, the type goes too, 8 more bytes.
    TypesMoved:
    subq.w #1,[ResourceType::LAST,a2]
    bpl Shorten
    addq.w #RESOURCE_TYPE_BYTES,a2
    movea.l a2,a0
    adda.w d0,a1
    moveq #-RESOURCE_TYPE_BYTES,d0
    add.l d0,d7
    bsr.w ShiftBytes
    movea.l [a4],a0
    adda.w [ResourceMap::TYPES,a0],a0
    subq.w #1,[a0]
    move.w [a0]+,d5
    bmi Shorten
    bsr.w AddEntry::MoveTypes
    Shorten:
    move.l d7,d0
    bsr.w ChangeListsEnd
    clr.w [ResErr].w
    DropLong:
    bra.w GetResAttrsRoutine::DropLong
.endproc

;; Takes a reference out of the current file: the RmveReference trap.
;; In: 4(a7) = the handle of the resource that it is for
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc RemoveReference
    bsr.w BeginCall
    move.w #ERROR_REFERENCE_NOT_REMOVED,[ResErr].w
    movea.l [a0],a1
    bsr.w FindReference
    bmi RmveResource::DropLong
    btst #ENTRY_PROTECTED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne RmveResource::DropLong
    addq.w #ResourceEntry::REFERRED,a2
    bsr.w RemoveName
    subq.w #ResourceEntry::REFERRED,a2
    moveq #1 << MAP_CHANGED_BIT,d0
    bra.w RmveResource::Remove
.endproc

;; Gets the last call's error: the ResError trap.
;; Out: (a7) = the error, or 0, a word that the caller has made room for
;; Keeps: d0-d7, a0-a6
.proc ResError
    move.w [ResErr].w,[4,a7]
    rts
.endproc

;; Puts a name behind the others in a map, and gives it to an entry.
;; In: a0 = the name's address, a2 = the <ResourceEntry>, a4 = the map's handle, a3 = an address in the map, d6 =
;;   the file's number, a6 = <ResourceCall>'s frame
;; Out: a2 = the address after the map moved, a3 = the address after the map moved
;; Keeps: d0-d7, a0-a1, a4-a7
.proc AddName
    movem.l d0-d2/a0-a1,-[a7]
    moveq #-1,d2
    tst.b [a0]
    beq SetName
    movea.l [a4],a1
    move.l [ResourceMap::MAP_LENGTH,a1],d1
    move.l d1,d2
    moveq #0,d0
    move.b [a0],d0
    addq.l #1,d0
    bsr.w ChangeMapLength
    movea.l [a4],a1
    move.w [ResourceMap::NAMES,a1],d0
    sub.w d0,d2
    adda.l d1,a1
    bsr.w CopyResourceName
    SetName:
    move.w d2,[ResourceEntry::NAME,a2]
    movem.l [a7]+,d0-d2/a0-a1
    rts
.endproc

;; Makes room in a map before the names, or takes it away there.
;; In: d0 = how many bytes, less than 0 to take them away, a4 = the map's handle, a2 = an address in the map, a3 =
;;   another, d6 = the file's number, a6 = <ResourceCall>'s frame
;; Out: a2 = the address after the map moved, a3 = the address after the map moved
;; Keeps: d0-d7, a0-a1, a4-a7
.proc ChangeListsEnd
    movem.l d0-d1/a0-a1,-[a7]
    movea.l [a4],a0
    move.l [ResourceMap::MAP_LENGTH,a0],d1
    tst.l d0
    bmi MapLongEnough
    bsr ChangeMapLength
    movea.l [a4],a0
    MapLongEnough:
    movea.l a0,a1
    adda.w [ResourceMap::NAMES,a0],a0
    add.w d0,[ResourceMap::NAMES,a1]
    adda.l d1,a1
    bsr ShiftBytes
    tst.l d0
    bpl Done
    bsr ChangeMapLength
    Done:
    movem.l [a7]+,d0-d1/a0-a1
    rts
.endproc

;; Makes a map longer or shorter at its end, and sets the file's end by it.
;; In: d0 = how many bytes, less than 0 for shorter, a4 = the map's handle, d6 = the file's number, a2 = an address in
;;   the map, a3 = an address in the map, a6 = <ResourceCall>'s frame
;; Out: a2 = the address after the map moved, a3 = the address after the map moved
;; Keeps: d0-d7, a0-a1, a4-a7
.proc ChangeMapLength
    suba.l [a4],a3
    suba.l [a4],a2
    movem.l d0/a0,-[a7]
    movea.l [a4],a0
    add.l [ResourceMap::MAP_LENGTH,a0],d0
    move.l d0,[ResourceMap::MAP_LENGTH,a0]
    movea.l a4,a0
    Trap SetHandleSize
    bsr.w SetResourceFileEnd
    movem.l [a7]+,d0/a0
    adda.l [a4],a3
    adda.l [a4],a2
    rts
.endproc

;; Moves bytes up or down in memory.
;; In: a0 = their address, a1 = their end, d0 = how far up, less than 0 for down
;; Keeps: d0-d7, a0-a7
.proc ShiftBytes
    movem.l d0/a0-a1,-[a7]
    exg d0,a1
    sub.l a0,d0
    and.l [Lo3Bytes].w,d0
    adda.l a0,a1
    Trap BlockMove
    movem.l [a7]+,d0/a0-a1
    rts
.endproc

;; Takes a resource's name out of the map.
;; In: a2 = the <ResourceEntry>, a4 = the map's handle, d6 = the file's number, a6 = <ResourceCall>'s frame
;; Keeps: d0-d7, a0-a1, a4-a7
.proc RemoveName
    movem.l d0-d2/a0-a1,-[a7]
    move.w [ResourceEntry::NAME,a2],d2
    bmi SetNone
    movea.l [a4],a0
    movea.l a0,a1
    adda.w [ResourceMap::NAMES,a0],a0
    adda.w d2,a0
    adda.l [ResourceMap::MAP_LENGTH,a1],a1
    moveq #0,d0
    move.b [a0],d0
    addq.l #1,d0
    adda.l d0,a0
    neg.l d0
    move.l d0,d1
    bsr ShiftBytes
    bsr ChangeMapLength

    ; The names behind it are now nearer. A reference has two names, for itself and for the resource.
    movem.l d3-d7/a2-a4,-[a7]
    bsr.w FirstEntry
    NextResource:
    lea [ResourceEntry::NAME,a2],a1
    move.b [ResourceEntry::ATTRIBUTES,a2],d0
    NextName:
    tst.w [a1]
    bmi NotBehind
    cmp.w [a1],d2
    bge NotBehind
    add.w d1,[a1]
    NotBehind:
    addq.w #ResourceEntry::REFERRED,a1
    bclr #ENTRY_REFERENCE_BIT,d0
    bne NextName
    bsr.w NextEntry
    bpl NextResource
    movem.l [a7]+,d3-d7/a2-a4
    SetNone:
    movem.l [a7]+,d0-d2/a0-a1
    move.w [MinusOne].w,[ResourceEntry::NAME,a2]
    rts
.endproc
