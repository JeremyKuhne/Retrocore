; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the Resource Manager ($413354-$4148A7 and $40D958-$40EEC9)
;;
;; A resource file has a header, the resources' data, and a map (<ResourceMap>): a list of the types (<ResourceType>),
;; for each type a list of its resources (<ResourceEntry>), and the resources' names. The maps of the open files are in
;; memory, in a list that starts with the file opened last (<TopMapHndl>) and ends with the System file. The ROM has
;; resources too, and a map of them, which a call has before the System file's if <RomMapInsert> says so.
;;
;; In most routines here A4 is a map's handle, A3 and A2 are addresses in it, and D6 is its file's number.
;;
;; *Inside Macintosh*, Volumes III and IV (INSIDEMAC3, INSIDEMAC4), lists the calls, the attributes and the errors.

;; There is no open resource file of that number.
;; Also: resFNotFound (INSIDEMAC3)
ERROR_NO_RESOURCE_FILE = -193

;; The resource couldn't be added.
;; Also: addResFailed (INSIDEMAC3)
ERROR_NOT_ADDED = -194

;; What $A9AC gives, a call to add a reference that this ROM no longer has.
ERROR_REFERENCE_NOT_ADDED = -195

;; The resource couldn't be removed.
;; Also: rmvResFailed (INSIDEMAC3)
ERROR_NOT_REMOVED = -196

;; What $A9AE gives, a call to remove a reference that this ROM no longer has.
ERROR_REFERENCE_NOT_REMOVED = -197

;; The resource's attributes don't allow the call.
;; Also: resAttrErr (INSIDEMAC4)
ERROR_ATTRIBUTES = -198

;; The map isn't right, or doesn't allow the call.
;; Also: mapReadErr (INSIDEMAC4)
ERROR_BAD_MAP = -199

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
    ;; In memory, the handle of the next file's map, or 0. In a file, <QUICK_MARK> or anything else.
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

;; The first bytes of a file that <OpenResourceMap> reads: the header and 20 bytes more, which may have a mark.
FILE_START_BYTES = 36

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

;; The bytes of the buffer on the stack with which the Macintosh SE compacts a file when the file or the largest
;; free block is smaller than that.
SMALL_BUFFER_BYTES = 1024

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

;; What a new resource's entry has for its attributes and its place.
NEW_ENTRY = 1 << (24 + ENTRY_CHANGED_BIT)

;; Where a resource is in a map, as <SavePlace> keeps it.
.enum FoundResource
    ;; Its type.
    TYPE = 0
    ;; Its handle, or 0 if nothing is kept.
    HANDLE = 4
    ;; Where its <ResourceEntry> is in the map.
    ENTRY = 8
    ;; Where the list of types is in the map.
    TYPES = 12
    ;; The map's handle.
    MAP = 16
    ;; How many entries of its type follow it: a word.
    ENTRIES_LEFT = 20
    ;; How many types follow its own: a word.
    TYPES_LEFT = 22
    ;; The file's number: a word.
    REFERENCE = 24
.endenum

;; The ROM's resources, from the place that the ROM's long at <RESOURCES_OFFSET> gives. The map follows, its entries'
;; places are offsets in the ROM, and before each one's data is a long: where its master pointer is in the ROM map's
;; zone.
.enum RomResources
    ;; How many of the resources there are, which is also how many master pointers to make room for: a word.
    COUNT = 0
    ;; The bytes of the map: a word.
    MAP_LENGTH = 2
.endenum

;; Where the ROM has the offset of its resources.
RESOURCES_OFFSET = 26

;; How many longs a zone for the ROM's map needs besides that and one for each resource.
ZONE_LONGS = 26

;; The master pointers that the zone starts with.
ZONE_MASTERS = 4

;; The file number of the ROM's map.
ROM_FILE = 1

;; What a file has in the header's 4 bytes at <ResourceMap::NEXT>, and in its map's at <ResourceMap::MAP_LENGTH>, if its
;; resources are to be read many at a time (<LoadAtOnce>).
QUICK_MARK = $20B7A185

;; A type of resource, 'ROvr': a routine that <InitResourcesRoutine> runs, which puts others in the ROM resources'
;; place.
ROM_OVERRIDE_RESOURCE = 'R' << 24 | 'O' << 16 | 'v' << 8 | 'r'

;; A type of resource, 'STR ': a string.
STRING_RESOURCE = 'S' << 24 | 'T' << 16 | 'R' << 8 | ' '

;; The number of the string that has the name of the printer in use, which is also that of its resource file.
PRINTER_NAME = $E000

;; The most of what <OpenByName> takes from the stack.
OPEN_FRAME_BYTES = 14

;; How much more than it needs <CheckRoom> looks for.
SPARE_BYTES = 280

;; A disk's block, which <FlushBuffer> writes whole.
FILE_BLOCK_BYTES = 512

;; The least buffer for a compaction.
LEAST_BUFFER_BYTES = 4096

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

;; The frame of <GetResInfoRoutine>, from A6. Each address can be 0.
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

;; The frame of <OpenByName>'s look at a name that may be a resource, from A2.
.enum NameFrame
    ;; The resource's type.
    TYPE = -8
    ;; The resource's number: a word.
    NUMBER = -4
.endenum

;; An empty resource file: its header, and the map, which starts the same way. Its first byte also serves <GetName> as
;; an empty name.
EmptyResourceFile:
    .byte $00, $00, $01, $00, $00, $00, $01, $00, $00, $00, $00, $00, $00, $00, $00, $1E
    .dbyt $0000, $0000, $0000, $0000, $001C, $001E, $FFFF
    .byte $00, $00, $00, $01

;; Sets up the Resource Manager: makes the ROM's map if there is none yet, or else opens the System file, and runs its
;; <ROM_OVERRIDE_RESOURCE> number 0: the InitResources trap.
;; Out: (a7) = the System file's number, a word that the caller has made room for, but unchanged for the ROM's map
;; Keeps: d1-d7, a1-a6
.proc InitResourcesRoutine
    clr.l [LastResource + FoundResource::HANDLE].w
    bsr.w BeginCall
    tst.l [TopMapHndl].w
    bgt OpenSystem
    clr.l [ResErrProc].w

    ; The first time, the ROM's map is the only one, and also has the System's place.
    bsr MakeRomMap
    move.l a0,[TopMapHndl].w
    move.l a0,[SysMapHndl].w
    move.l [OneOne].w,[SysMap].w
    bsr.w FillRomMap
    clr.l [ResourceMap::NEXT,a1]
    bra Done

    ; The System file, with its map in the system heap.
    OpenSystem:
    lea [TheZone].w,a3
    move.l [a3],-[a7]
    move.l [SysZone].w,[a3]
    lea [SysResName].w,a1
    bsr.w OpenResourceMap
    move.l [a7]+,[a3]
    move.w d6,[ResourceCall::PARAMETERS,a6]
    tst.l d0
    ble Done
    move.l a4,[TopMapHndl].w
    move.l a4,[SysMapHndl].w
    move.w d6,[CurMap].w
    move.w d6,[SysMap].w
    bsr.w PrepareMap

    ; The ROM's resources again, for those that were replaced.
    bsr.w FillRomMap
    move.l [SysMapHndl].w,[ResourceMap::NEXT,a1]
    movea.l [SysMapHndl].w,a1
    movea.l [a1],a1
    clr.l [ResourceMap::NEXT,a1]
    bsr RunRomOverride
    Done:
    bra.w EndCall::DropNothing
.endproc

;; Runs the System file's <ROM_OVERRIDE_RESOURCE> number 0, if there is one.
.proc RunRomOverride
    subq.w #4,a7
    move.l #ROM_OVERRIDE_RESOURCE,-[a7]
    clr.w -[a7]
    Trap GetResource
    move.l [a7]+,d0
    beq Done
    movea.l d0,a0
    movea.l [a0],a0
    jsr [a0]
    Done:
    rts
.endproc

;; Makes a zone in the system heap for the map of the ROM's resources and their master pointers.
;; Out: a0 = the map's handle
.proc MakeRomMap
    movea.l [ROMBase].w,a0
    adda.l [RESOURCES_OFFSET,a0],a0
    movea.l a0,a2
    .if SE_ROM
    moveq #ZONE_LONGS + 2,d0
    .else
    moveq #ZONE_LONGS,d0
    .endif
    add.w [a0]+,d0
    asl.l #2,d0
    add.w [a0]+,d0
    movea.l d0,a1
    Trap NewPtr, IN_SYSTEM
    move.l [TheZone].w,-[a7]

    ; What <InitZone> needs, from its last parameter to its first.
    clr.l -[a7]
    move.w #ZONE_MASTERS,-[a7]
    adda.l a0,a1
    move.l a1,-[a7]
    move.l a0,-[a7]
    movea.l a0,a1
    movea.l a7,a0
    Trap InitZone
    bset #ZONE_CLOSED_BIT,[Zone::FLAGS,a1]
    move.l a1,[TheZone].w
    adda.w #4 + 2 + 4 + 4,a7
    moveq #0,d0

    ; A place for each resource's address, and the map, locked.
    move.w [a2]+,d0
    asl.l #2,d0
    Trap NewPtr
    moveq #0,d0
    move.w [a2]+,d0
    Trap NewHandle
    .if SE_ROM
    Trap HLock
    .else
    bset #LOCKED_BIT,[a0]
    .endif
    move.l a0,[RomMapHandle].w
    move.l [a7]+,[TheZone].w
    rts
.endproc

;; Copies the map of the ROM's resources to memory, and makes their handles.
;; In: ResLoad = whether to put the addresses of their data in the handles
;; Out: a1 = the map's address
.proc FillRomMap
    movea.l [ROMBase].w,a2
    adda.l [RESOURCES_OFFSET,a2],a2
    move.w [a2]+,d1

    ; <RomResources::MAP_LENGTH>.
    moveq #0,d2
    move.w [a2]+,d2
    move.l d2,d0
    movea.l [RomMapHandle].w,a0
    movea.l a0,a4
    Trap SetHandleSize
    move.l d2,d0
    movea.l [a4],a1
    movea.l a2,a0
    Trap BlockMove
    move.w #ROM_FILE,[ResourceMap::REFERENCE,a1]
    bsr.w CountEntries
    NextResource:
    move.b [ResourceEntry::ATTRIBUTES,a2],d1
    bsr.w TakeFromRom
    adda.w #RESOURCE_ENTRY_BYTES,a2
    dbf d4,NextResource
    rts
.endproc

;; Clears the handles in a map that was just read, and loads the resources that are to be loaded at once.
;; In: d6 = the file's number, a word, LastResource = as for <LoadAtOnce>, a6 = <ResourceCall>'s frame
.proc PrepareMap
    st [ResLoad].w

    ;; Loads them only if <ResLoad> is set.
    KeepLoad:
    bsr.w FindMap
    bmi Done
    bsr.w CountEntries
    bmi Done
    NextHandle:
    addq.w #ResourceEntry::HANDLE,a2
    clr.l [a2]+
    dbf d4,NextHandle
    tst.b [ResLoad].w
    beq Done

    ; In the order of their places in the file, unless <LoadAtOnce> can do it.
    bsr LoadAtOnce
    beq Done
    moveq #ENTRY_PRELOAD_BIT,d1
    bsr.w FindInFileOrder::FirstWith
    bmi Done
    NextToLoad:
    bsr.w LoadData
    moveq #ENTRY_PRELOAD_BIT,d1
    bsr.w FindInFileOrder::NextWith
    beq NextToLoad
    Done:
    rts
.endproc

;; Reads the first part of a file's data at once, and makes the resources that start in it from that. It doesn't work:
;; see <ReadFirstData>.
;; In: a4 = the map's handle, LastResource = more than 0 if the file has the marks for this, d6 = the file's number, a
;;   word, a6 = <ResourceCall>'s frame
;; Out: d0 = 0, or -1 if it wasn't done, which the zero flag says too
.proc LoadAtOnce
    movea.l [LoadAtOnceVector].w,a0
    jmp [a0]

    ;; What <LoadAtOnceVector> holds.
    Standard:
    bsr.w ReadFirstData
    bmi.w GiveFailure
    bsr.w FirstEntry
    movea.l [a4],a1
    NextResource:
    move.l [ResourceEntry::PLACE,a2],d0
    and.l [Lo3Bytes].w,d0
    cmp.l [LastResource].w,d0
    bge NotInBuffer
    move.l [TheZone].w,-[a7]
    btst #ENTRY_IN_SYSTEM_BIT,[ResourceEntry::ATTRIBUTES,a2]
    beq ZoneKnown
    move.l [SysZone].w,[TheZone].w
    ZoneKnown:
    move.l [ResourceEntry::PLACE,a2],d2
    and.l [Lo3Bytes].w,d2
    bsr GetBufferedData
    btst #ENTRY_LOCKED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    suba.l [a4],a2
    suba.l [a4],a3
    beq NotLocked

    ; A locked one goes into a nonrelocatable block, which is then made relocatable, so that it is low in the heap.
    Trap NewPtr
    bmi NoMemory
    movea.l a0,a1
    Trap NewEmptyHandle
    move.l a0,d1
    move.l a1,[a0]

    ; The block's header gets the place of the master pointer in the zone in the zone's stead.
    move.l a0,d0
    sub.l -[a1],d0
    bset #7,[-4,a1]
    bclr #6,[-4,a1]
    move.l d0,[a1]+
    bra Copy
    NotLocked:
    Trap NewHandle
    bmi NoMemory
    move.l a0,d1
    movea.l [a0],a1
    Copy:
    bsr GetBufferedData
    Trap BlockMove
    adda.l [a4],a2
    adda.l [a4],a3
    move.l d1,[ResourceEntry::HANDLE,a2]
    movea.l d1,a0
    move.b [ResourceEntry::ATTRIBUTES,a2],d1
    bsr.w SetHandleFlags
    move.l [a7]+,[TheZone].w
    NotInBuffer:
    bsr.w NextEntry
    bpl NextResource
    movea.l d7,a0
    Trap DisposHandle
    moveq #0,d0
    rts
    NoMemory:
    move.l [a7]+,[TheZone].w
    movea.l d7,a0
    Trap DisposHandle
    bra.w GiveFailure
.endproc

;; Finds a resource's data in what <ReadFirstData> read.
;; In: d7 = the buffer's handle, d2 = where the data's length is in it
;; Out: a0 = the data's address, d0 = its length
;; Keeps: d1-d7, a1-a6
.proc GetBufferedData
    movea.l d7,a0
    movea.l [a0],a0
    adda.l d2,a0

    ;; Gets a long that may be at an odd address.
    ;; In: a0 = its address
    ;; Out: a0 = the address after it, d0 = the long
    GetLong:
    move.b [a0]+,d0
    lsl.w #8,d0
    move.b [a0]+,d0
    swap d0
    move.b [a0]+,d0
    lsl.w #8,d0
    move.b [a0]+,d0
    rts
.endproc

;; Reads the first part of a file's data into a new block.
;;
;; It tries three sizes, but it takes them from addresses 16, 12 and 8. Those are the 68000's vectors for errors, which
;; lead to the ROM, so as sizes they are too large for any room, and nothing is read. The Macintosh SE has them from the
;; same places after <LastResource>, where the file's header has put them.
;; In: a4 = the map's handle, LastResource = 0 not to, d6 = the file's number, a word, a6 = <ResourceCall>'s frame
;; Out: d0 = 0 or more, or -1 if it wasn't read, which the negative flag says too, d7 = the block's handle,
;;   LastResource = how many bytes it has
.proc ReadFirstData
    tst.l [LastResource].w
    beq Failed

    ; D7 is the room there can be: what the heap can still grow, or the largest block.
    moveq #0,d7
    move.l a7,d0
    .if SE_ROM
    Trap StripAddress
    .else
    and.l [Lo3Bytes].w,d0
    .endif
    sub.l [MinStack].w,d0
    cmp.l [ApplLimit].w,d0
    bcs LimitKnown
    move.l [ApplLimit].w,d0
    LimitKnown:
    sub.l [HeapEnd].w,d0
    ble HeapCannotGrow
    cmpi.l #12,d0
    bls HeapCannotGrow
    move.l d0,d7
    HeapCannotGrow:
    Trap MaxBlock
    cmp.l d7,d0
    ble RoomKnown
    move.l d0,d7
    RoomKnown:
    .if SE_ROM
    move.l [LastResource + 16].w,d0
    .else
    move.l [16].w,d0
    .endif
    bsr TrySize
    bpl SizeKnown
    .if SE_ROM
    move.l [LastResource + 12].w,d0
    .else
    move.l [12].w,d0
    .endif
    bsr TrySize
    bpl SizeKnown
    .if SE_ROM
    move.l [LastResource + 8].w,d0
    .else
    move.l [8].w,d0
    .endif
    bsr TrySize
    bmi Failed

    ; It has to fit together with room for the resources themselves. That block is only tried.
    SizeKnown:
    Trap NewHandle
    bmi Failed
    Trap DisposHandle
    move.l d1,d0
    Trap NewHandle
    bmi Failed
    move.l d1,d0
    move.l a0,d7
    move.l [a0],d1
    movea.l [a4],a0
    move.l [a0],d2
    bsr.w ReadResourceFile
    beq Done
    movea.l d7,a0
    Trap DisposHandle
    Failed:
    moveq #-1,d0
    Done:
    rts
.endproc

;; Finds if there is room for twice a size and the map.
;; In: d0 = the size, d7 = the room, a4 = the map's handle
;; Out: d0 = changed, d1 = the size, LastResource = the size, negative = set if there isn't
.proc TrySize
    move.l d0,[LastResource].w
    beq.w GiveFailure
    bmi Done
    move.l d0,d1
    add.l d0,d0
    movea.l [a4],a0
    add.l [ResourceMap::MAP_LENGTH,a0],d0
    cmp.l d0,d7
    Done:
    rts
.endproc

;; Opens a resource file and reads its map.
;; In: a1 = the file's name, a6 = <ResourceCall>'s frame with the volume and the permission in its block
;; Out: d0 = 1, 0 if the file was open for writing already, or -1 for an error, d6 = the file's number, or -1 in a word
;;   for an error, a4 = the map's handle and a1 = its address if D0 is 1
.proc OpenResourceMap
    movea.l [OpenMapVector].w,a0
    jmp [a0]

    ;; What <OpenMapVector> holds.
    Standard:
    clr.l [LastResource].w
    clr.l [LastResource + FoundResource::HANDLE].w
    moveq #FILE_START_BYTES,d0
    Trap NewHandle
    move.w d0,[ResErr].w
    bmi.w Failed
    movea.l a0,a4
    bsr.w SetFileBlock
    bsr.w OpenByName
    beq Opened
    cmpi.w #ERROR_OPEN_TO_WRITE,d0
    bne.w FreeMap

    ; Then its map has to be in the list.
    movem.l d6/a2-a4,-[a7]
    bsr.w FindMap
    movem.l [a7]+,d6/a2-a4
    bne.w FreeMap
    clr.w [ResErr].w
    movea.l a4,a0
    Trap DisposHandle
    rts

    ; The file's end is <IoParam::MISCELLANEOUS>.
    Opened:
    Trap GetEOF
    move.w #ERROR_END_OF_FILE,[ResErr].w
    tst.l [IoParam::MISCELLANEOUS,a0]
    beq Close
    moveq #FILE_START_BYTES,d0
    movea.l [a4],a1
    move.l a1,d1
    moveq #0,d2
    bsr.w ReadResourceFile
    bmi Close

    ; What follows the header, for the mark.
    movea.l a1,a0
    .if SE_ROM
    adda.w #MAP_HEADER_BYTES,a0
    .else
    adda.l #MAP_HEADER_BYTES,a0
    .endif
    lea [LastResource].w,a1
    moveq #FILE_START_BYTES - MAP_HEADER_BYTES,d0
    Trap BlockMove
    movea.l a0,a1
    .if SE_ROM
    suba.w #MAP_HEADER_BYTES,a1
    .else
    suba.l #MAP_HEADER_BYTES,a1
    .endif
    bsr CheckQuickMark

    ; The map, except for the first 12 bytes, which it shares with the header.
    moveq #ResourceMap::MAP_LENGTH,d1
    move.l [ResourceMap::MAP,a1],d2
    add.l d1,d2
    move.l [ResourceMap::MAP_LENGTH,a1],d4
    move.l d4,d0
    movea.l a4,a0
    Trap SetHandleSize
    move.w d0,[ResErr].w
    bne Close
    movea.l [a4],a1
    move.l d4,d0
    sub.l d1,d0
    add.l a1,d1
    bsr.w ReadResourceFile
    bmi Close
    tst.l [LastResource].w
    beq MarkKnown
    move.l [ResourceMap::MAP_LENGTH,a1],[LastResource].w
    bsr CheckQuickMark
    MarkKnown:
    move.l d4,[ResourceMap::MAP_LENGTH,a1]
    bsr.w CheckMap
    bmi Close
    clr.l [ResourceMap::NEXT,a1]
    move.w d6,[ResourceMap::REFERENCE,a1]
    moveq #1,d0
    rts
    Close:
    bsr.w SetFileBlock
    Trap Close
    FreeMap:
    movea.l a4,a0
    Trap DisposHandle
    Failed:
    clr.l [LastResource].w
    clr.l [LastResource + FoundResource::HANDLE].w
    moveq #-1,d6
    moveq #-1,d0
    rts
.endproc

;; Keeps the long that a file has for <QUICK_MARK> only if it is that.
;; In: LastResource = the long
;; Out: d0 = changed, LastResource = 0 if it isn't
;; Keeps: d1-d7, a0-a7
.proc CheckQuickMark
    move.l [LastResource].w,d0
    subi.l #QUICK_MARK,d0
    beq Done
    clr.l [LastResource].w
    Done:
    clr.l [LastResource + FoundResource::HANDLE].w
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
    movea.l [SysMapHndl].w,a4
    bsr.w CountEntries
    bmi Done
    NextResource:
    btst #ENTRY_IN_SYSTEM_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne InSystemHeap
    clr.l [ResourceEntry::HANDLE,a2]
    InSystemHeap:
    adda.w #RESOURCE_ENTRY_BYTES,a2
    dbf d4,NextResource
    Done:
    bra.w EndCall::DropNothing
.endproc

;; Closes the resource files that were opened after the System file.
.proc CloseProgramFiles
    movea.l [TopMapHndl].w,a0
    cmpa.l [SysMapHndl].w,a0
    beq Done
    movea.l [a0],a0
    move.w [ResourceMap::REFERENCE,a0],-[a7]
    Trap CloseResFile
    bra CloseProgramFiles
    Done:
    rts
.endproc

;; Opens a file's resource fork. The name can be the current printer's, <PRINTER_NAME>: then the file is looked for on
;; the startup volume or in its System Folder.
;; In: a0 = the block for the File Manager, a1 = the name's address, or if the high byte has <RESOURCE_BLOCK_BIT>, a
;;   resource's, a6 = <ResourceCall>'s frame
;; Out: d0 = 0 or the error, a word that <ResErr> has too, and the flags for it, d6 = the file's number, a word
;; Keeps: d1-d5, a0-a6
.proc OpenByName
    move.l a1,d0
    btst #0,d0
    bne OpenIt
    btst #24 + RESOURCE_BLOCK_BIT,d0
    beq OpenIt
    movem.l a0-a1,-[a7]
    movea.l a1,a0
    Trap RecoverHandle
    link a2,#-OPEN_FRAME_BYTES
    move.l a0,-[a7]
    pea [NameFrame::NUMBER,a2]
    pea [NameFrame::TYPE,a2]

    ; Its name isn't asked for.
    clr.l -[a7]
    Trap GetResInfo
    cmpi.w #PRINTER_NAME,[NameFrame::NUMBER,a2]
    bne NotPrinter
    cmpi.l #STRING_RESOURCE,[NameFrame::TYPE,a2]
    bne NotPrinter
    move.w [BootDrive].w,[ResourceCall::BLOCK + IoParam::VOLUME,a6]
    NotPrinter:
    unlk a2
    movem.l [a7]+,a0-a1
    OpenIt:
    move.l a1,[IoParam::NAME,a0]
    clr.l [IoParam::MISCELLANEOUS,a0]
    Trap OpenRF
    move.w [IoParam::REFERENCE,a0],d6
    move.w d0,[ResErr].w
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
    move.w d0,[ResErr].w
    bmi Done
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
    bra.w EndCall::DropLong
.endproc

;; Opens a resource file, which becomes the current one: the OpenResFile trap.
;; In: 4(a7) = the name's address
;; Out: a7 = without the parameter, (a7) = the file's number, or -1 for an error, a word that the caller has made room
;;   for
;; Keeps: d1-d7, a1-a6
.proc OpenResFileRoutine
    bsr.w BeginCall
    Open:
    .if SE_ROM
    move.l [MinusOne].w,[LastExtraSpace].w
    .endif
    movea.l [a0],a1
    bsr.w OpenResourceMap
    move.w d6,[ResourceCall::AFTER_LONG,a6]
    bmi Done
    move.w d6,[CurMap].w

    ; A file that was open already is only made the current one.
    tst.w d0
    beq Done
    move.l [TopMapHndl].w,[ResourceMap::NEXT,a1]
    move.l a4,[TopMapHndl].w
    bsr.w PrepareMap::KeepLoad
    Done:
    bra.w EndCall::DropLong
.endproc

;; Opens a resource file on a volume with a permission: the OpenRFPerm trap.
;; In: 4(a7) = the permission, the high byte of a word (<IoParam::PERMISSION>), 6(a7) = the volume's number, a word,
;;   8(a7) = the name's address
;; Out: a7 = without the parameters, (a7) = the file's number, or -1 for an error, a word that the caller has made room
;;   for
;; Keeps: d1-d7, a1-a6
.proc OpenRFPerm
    movea.l [a7]+,a0
    move.b [a7]+,[ResourcePermission].w
    move.w [a7]+,d0
    move.l a0,-[a7]
    bsr.w BeginCall
    move.w d0,[ResourceCall::BLOCK + IoParam::VOLUME,a6]
    bra OpenResFileRoutine::Open
.endproc

;; Makes a file the current one, in which a search starts: the UseResFile trap.
;; In: 4(a7) = the file's number, or 0 for the System file, a word
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc UseResFile
    bsr BeginForFile
    move.w d6,[CurMap].w
    bra.w EndCall::DropWord
.endproc

;; Gets a resource file's attributes: the GetResFileAttrs trap.
;; In: 4(a7) = the file's number, or 0 for the System file, a word
;; Out: a7 = without the parameter, (a7) = the attributes (<ResourceMap::ATTRIBUTES>), in the low byte of a word that
;;   the caller has made room for, and that stays as it is if there is no such file
;; Keeps: d1-d7, a1-a6
.proc GetResFileAttrs
    bsr BeginForFile
    move.b [ResourceMap::ATTRIBUTES,a3],[ResourceCall::AFTER_WORD + 1,a6]
    bra.w EndCall::DropWord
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
    bra.w EndCall::DropLong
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
    bra.w EndCall::DropWord
.endproc

;; Finds the resource of a map whose data comes next in the file, whichever type it has. This entry finds the first.
;; In: a4 = the map's handle
;; Out: a2 = the entry (<ResourceEntry>), d0 = where its data is, zero = set, or negative = set if there is none
;; Keeps: d2-d7, a0-a1, a3-a7
.proc FindInFileOrder
    moveq #0,d1

    ;; Finds the first that has an attribute.
    ;; In: d1 = the attribute's bit, or 0 for any resource
    FirstWith:
    moveq #-1,d0
    bra Find

    ;; Finds the next one.
    ;; In: a2 = the last one's entry
    Next:
    moveq #0,d1

    ;; Finds the next one that has an attribute.
    ;; In: a2 = the last one's entry, d1 = the attribute's bit, or 0 for any resource
    NextWith:
    move.l [ResourceEntry::PLACE,a2],d0
    and.l [Lo3Bytes].w,d0
    Find:
    movem.l d2-d7/a3,-[a7]
    move.l d0,d2
    bsr.w CountEntries
    bmi Done

    ; No entry yet: one whose place is -1 and an impossibly great one.
    lea [MinusOne].w,a3
    subq.l #ResourceEntry::PLACE,a3
    move.l a3,d6
    moveq #-1,d7
    lsr.l #1,d7
    tst.w d1
    beq NextOfAll
    NextToCheck:
    btst d1,[ResourceEntry::ATTRIBUTES,a2]
    beq NotThis
    move.l [ResourceEntry::PLACE,a2],d0
    and.l [Lo3Bytes].w,d0
    cmp.l d0,d2
    bge NotThis
    cmp.l d0,d7
    ble NotThis
    move.l d0,d7
    move.l a2,d6
    NotThis:
    adda.w #RESOURCE_ENTRY_BYTES,a2
    dbf d4,NextToCheck
    bra Compare
    NextOfAll:
    move.l [ResourceEntry::PLACE,a2],d0
    and.l [Lo3Bytes].w,d0
    cmp.l d0,d2
    bge NotNearer
    cmp.l d0,d7
    ble NotNearer
    move.l d0,d7
    move.l a2,d6
    NotNearer:
    adda.w #RESOURCE_ENTRY_BYTES,a2
    dbf d4,NextOfAll
    Compare:
    movea.l d6,a2
    move.l d7,d0
    move.l [ResourceEntry::PLACE,a2],d7
    and.l [Lo3Bytes].w,d7
    cmp.l d0,d7
    Done:
    movem.l [a7]+,d2-d7/a3
    rts
.endproc

.if SE_ROM = 0
;; Finds how large a buffer to use for a compaction: for the whole file, or what there is in one block, but at least
;; <LEAST_BUFFER_BYTES>.
;; In: a4 = the map's handle
;; Out: d3 = the size, d0 = changed
.proc GetBufferSize
    bsr.w GetResourceFileEnd
    move.l d0,d3
    Trap MaxBlock
    bsr TakeGreater
    moveq #LEAST_BUFFER_BYTES >> 6,d3
    asl.w #6,d3

    ;; Puts the greater of two numbers in D3.
    ;; In: d0 = one, d3 = the other
    ;; Out: d0 = the lesser, d3 = the greater
    TakeGreater:
    cmp.l d0,d3
    bge Ordered
    exg d0,d3
    Ordered:
    rts
.endproc
.endif

;; Writes a resource file's changes: the UpdateResFile trap. With <MAP_COMPACT_BIT>, the data that no resource has any
;; more is taken out.
;; In: 4(a7) = the file's number, or 0 for the System file, a word
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc UpdateResFileRoutine
    bsr.w BeginForFile
    bsr.w IsReadOnly
    beq MayWrite
    move.w #ERROR_BAD_MAP,[ResErr].w
    bra.w EndCall::DropWord
    MayWrite:
    btst #MAP_CHANGED_BIT,[ResourceMap::ATTRIBUTES,a0]
    beq.w EndCall::DropWord
    bsr.w SetResourceFileEnd
    bmi.w EndCall::DropWord
    bclr #MAP_COMPACT_BIT,[ResourceMap::ATTRIBUTES,a3]

    ; Without a compaction, each changed resource is written to its place.
    bne Compact
    moveq #ENTRY_CHANGED_BIT,d1
    bsr.w FindInFileOrder::FirstWith
    bmi ToWriteMap
    NextChanged:
    bsr.w WriteData
    bsr.w FindInFileOrder::NextWith
    beq NextChanged
    ToWriteMap:
    bra.w WriteMap
    Compact:
    bsr.w FindInFileOrder
    bmi.w WriteMap

    ; If the map is before the data, the data is to start where the map does now.
    movea.l [a4],a0
    move.l [a0],d7
    sub.l [ResourceMap::MAP,a0],d7
    bcs DataFirst
    bsr.w CountEntries
    NextToMove:
    add.l d7,[ResourceEntry::PLACE,a2]
    adda.w #RESOURCE_ENTRY_BYTES,a2
    dbf d4,NextToMove
    move.l [ResourceMap::MAP,a0],[a0]
    bsr.w FindInFileOrder

    ; Those that are where they belong stay there. D7 is where the next one belongs.
    DataFirst:
    moveq #0,d7
    bra NextPlace
    InPlace:
    btst #ENTRY_CHANGED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    beq NotChanged
    bsr.w WriteData
    movea.l [ResourceEntry::HANDLE,a2],a0
    Trap GetHandleSize
    bra SizeKnown
    NotChanged:
    bsr.w ReadLength
    SizeKnown:
    addq.l #4,d0
    move.l [ResourceEntry::PLACE,a2],d7
    add.l d0,d7
    and.l [Lo3Bytes].w,d7
    bsr.w FindInFileOrder::Next
    .if SE_ROM
    bmi.w DataWritten
    .else
    bmi DataWritten
    .endif
    NextPlace:
    move.l d7,d0
    sub.l [ResourceEntry::PLACE,a2],d0
    and.l [Lo3Bytes].w,d0
    beq InPlace

    ; From here on they are copied, through a buffer.
    suba.l [a4],a2
    .if SE_ROM
    bsr.w GetResourceFileEnd
    move.l d0,d3
    Trap MaxBlock
    cmp.l d3,d0
    bge Smaller
    exg d3,d0
    Smaller:

    ; At least 1 KB. If the file or the largest block is smaller, the buffer is on the stack, and A3 points to its
    ; address as a handle would.
    moveq #SMALL_BUFFER_BYTES >> 4,d0
    asl.w #4,d0
    cmp.l d0,d3
    bge GetBuffer
    move.l d0,d3
    link a3,#-SMALL_BUFFER_BYTES
    move.l a7,[a3]
    bra HasBuffer
    GetBuffer:
    .else
    bsr.w GetBufferSize
    .endif
    move.l d3,d0
    Trap NewHandle
    .if SE_ROM = 0
    adda.l [a4],a2
    .endif
    Trap HLock
    movea.l a0,a3
    .if SE_ROM
    HasBuffer:
    adda.l [a4],a2
    .endif
    move.l [a3],d0
    and.l [Lo3Bytes].w,d0
    add.l d0,d3
    movea.l d0,a1
    move.l a1,d4
    move.l d7,d5
    movea.l [CompactVector].w,a0
    jmp [a0]

    ;; What <CompactVector> holds.
    ;; In: a4 = the map's handle, a3 = the buffer's handle, a2 = the entry, d7 = where the buffer goes in the file's
    ;;   data, a1 = where the buffer is filled to, d3 = its end, d4 = the end of what was read into it, d5 = where in
    ;;   the file's data the bytes at A1 were read from, d6 = the file's number, a word, a6 = <ResourceCall>'s frame
    CopyNext:
    btst #ENTRY_CHANGED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    beq FromFile
    bsr CopyFromMemory
    bpl Copied
    FromFile:
    bsr.w CopyFromFile
    Copied:
    bsr.w FindInFileOrder::Next
    beq CopyNext

    ; The last of the buffer.
    move.l a1,d0
    sub.l [a3],d0
    and.l [Lo3Bytes].w,d0
    move.l [a3],d1
    movea.l [a4],a0
    move.l d7,d2
    add.l [a0],d2
    bsr.w WriteResourceFile::AtPlace
    add.l d0,d7
    .if SE_ROM
    cmpa.l a7,a3
    bhi OnStack
    .endif
    movea.l a3,a0
    Trap DisposHandle
    .if SE_ROM
    bra BufferFreed
    OnStack:
    unlk a3
    BufferFreed:
    .endif
    movea.l [a4],a3
    DataWritten:
    move.l d7,[ResourceMap::DATA_LENGTH,a3]

    ; The map after the data, then the header, and the file's end.
    WriteMap:
    bclr #MAP_CHANGED_BIT,[ResourceMap::ATTRIBUTES,a3]
    beq Done
    move.l [ResourceMap::DATA_LENGTH,a3],d2
    add.l [a3],d2
    move.l d2,[ResourceMap::MAP,a3]
    move.l [ResourceMap::MAP_LENGTH,a3],d0
    move.l a3,d1
    bsr.w WriteResourceFile::AtPlace
    moveq #MAP_HEADER_BYTES,d0
    bsr.w WriteResourceFile
    bsr.w SetResourceFileEnd
    Done:
    bra.w EndCall::DropWord
.endproc

;; Copies a resource to a compaction's buffer from memory, and gives it its new place. Takes the same as
;; <UpdateResFileRoutine::CopyNext>.
;; Out: negative = set if it isn't in memory
.proc CopyFromMemory
    bsr.w FlushBuffer
    movea.l [ResourceEntry::HANDLE,a2],a0
    Trap GetHandleSize
    tst.l d0
    bmi.w GiveFailure
    bsr SetNewPlace
    bsr AppendZero::AppendLong
    move.l d0,d2
    add.l a1,d2
    cmp.l d2,d4
    movea.l [a0],a0
    bge AppendBytes
    move.l d0,d2
    moveq #0,d1

    ; Too long for what was read ahead: in parts, each as long as the buffer has room for.
    NextPart:
    movea.l [ResourceEntry::HANDLE,a2],a0
    movea.l [a0],a0
    adda.l d1,a0
    move.l d3,d0
    sub.l a1,d0
    cmp.l d2,d0
    bge LastPart
    add.l d0,d1
    sub.l d0,d2
    bsr ForgetAhead
    bsr.w FlushBuffer
    bra NextPart
    LastPart:
    move.l d2,d0

    ;; Copies a part over what was read ahead, which is then no longer good.
    ForgetAhead:
    move.l a1,d4
    nop

    ;; Appends bytes to the buffer.
    ;; In: d0 = how many, a0 = their address
    AppendBytes:
    cmpa.l a0,a1
    beq Advance
    move.l d0,-[a7]
    Trap BlockMove
    move.l [a7]+,d0

    ;; Takes bytes that are already there into the buffer.
    ;; In: d0 = how many
    Advance:
    add.l d0,d5
    adda.l d0,a1
    CheckAhead:
    cmp.l a1,d4
    bge Done
    move.l a1,d4
    Done:
    rts
.endproc

;; Gives a resource the place that the buffer is filled to, and takes it as no longer changed.
;; Keeps: d0-d7, a0-a7
.proc SetNewPlace
    movem.l d0-d1/a0,-[a7]
    moveq #~(1 << ENTRY_CHANGED_BIT),d1
    lea [ResourceEntry::ATTRIBUTES,a2],a0
    and.b [a0],d1
    move.l a1,d0
    sub.l [a3],d0
    add.l d7,d0
    move.l d0,[a0]
    move.b d1,[a0]
    movem.l [a7]+,d0-d1/a0
    rts
.endproc

;; Appends an empty resource's length to the buffer.
.proc AppendZero
    moveq #0,d0

    ;; Appends a long.
    ;; In: d0 = the long
    AppendLong:
    move.l d1,-[a7]
    moveq #3,d1
    NextByte:
    rol.l #8,d0
    move.b d0,[a1]+
    dbf d1,NextByte
    addq.l #4,d5
    move.l [a7]+,d1
    bra CopyFromMemory::CheckAhead
.endproc

;; Copies a resource to a compaction's buffer from the file, and gives it its new place.
;;
;; If it is longer than what the buffer has of it, and has moved, the rest is read from the wrong place: the ROM works
;; that out from the entry after that has the new place. The Macintosh SE works it out right. Takes the same as
;; <UpdateResFileRoutine::CopyNext>.
.proc CopyFromFile
    move.l [ResourceEntry::PLACE,a2],d0
    and.l [Lo3Bytes].w,d0
    sub.l d5,d0

    ; One whose place was already passed, as another's was the same, becomes empty.
    bge NotPassed
    bsr.w FlushBuffer
    bsr SetNewPlace
    bra AppendZero
    NotPassed:
    add.l a1,d0
    addq.l #4,d0
    cmp.l d0,d4
    bge LengthRead

    ; Its length isn't in the buffer: reads on from it.
    bsr.w FlushBuffer
    move.l [ResourceEntry::PLACE,a2],d0
    and.l [Lo3Bytes].w,d0
    move.l d0,d5
    bsr ReadAhead

    ; A0 is where the resource is in the buffer now.
    LengthRead:
    move.l [ResourceEntry::PLACE,a2],d0
    bsr SetNewPlace
    sub.l d5,d0
    and.l [Lo3Bytes].w,d0
    movea.l a1,a0
    adda.l d0,a0
    .if SE_ROM
    bsr.w GetBufferedData::GetLong
    addq.l #4,d0
    subq.l #4,a0
    .else
    moveq #4,d0
    bsr.w CopyFromMemory::AppendBytes
    bsr.w GetBufferedData::GetLong
    .endif
    move.l d0,d2
    add.l a0,d2
    cmp.l d2,d4
    bge.w CopyFromMemory::AppendBytes

    ; The part that is there, and then the rest.
    .if SE_ROM
    add.l a0,d5
    sub.l a1,d5
    .else
    move.l [ResourceEntry::PLACE,a2],d5
    addq.l #4,d5
    .endif
    and.l [Lo3Bytes].w,d5
    move.l d0,d2
    move.l d4,d0
    sub.l a0,d0
    bsr.w CopyFromMemory::AppendBytes
    move.l a1,d4
    NextPart:
    bsr FlushBuffer
    bsr ReadAhead
    beq Failed
    sub.l d0,d2
    movea.l a1,a0
    adda.l d2,a0
    cmp.l a0,d4
    bge LastPart
    move.l d4,d0
    sub.l a1,d0
    bsr.w CopyFromMemory::Advance
    bra NextPart
    LastPart:
    move.l a0,d0
    sub.l a1,d0
    bra.w CopyFromMemory::Advance
    Failed:
    move.w #ERROR_BAD_MAP,[ResErr].w
    bra.w CopyFromMemory::CheckAhead
.endproc

;; Fills the rest of the buffer from the file's data, or as much of it as there is. Takes the same as
;; <UpdateResFileRoutine::CopyNext>.
;; Out: d4 = the end of what was read, zero = set if there was nothing to read
;; Keeps: d0-d3, d5-d7, a0-a7
.proc ReadAhead
    movem.l d0-d2/a0,-[a7]
    bsr.w GetResourceFileEnd
    movea.l [a4],a0
    sub.l d5,d0
    sub.l [a0],d0
    and.l [Lo3Bytes].w,d0
    move.l d3,d1
    sub.l a1,d1
    cmp.l d1,d0
    ble LengthKnown
    move.l d1,d0
    LengthKnown:
    move.l a1,d1
    move.l d5,d2
    add.l [a0],d2
    move.l a1,d4
    add.l d0,d4
    and.l [Lo3Bytes].w,d4
    bsr.w ReadResourceFile
    tst.l d0
    movem.l [a7]+,d0-d2/a0
    rts
.endproc

;; Writes what the buffer has up to the last whole block of the file, and moves the rest down. Takes the same as
;; <UpdateResFileRoutine::CopyNext>.
;; Out: a1 = where the buffer is filled to, d4 = the end of what was read, d7 = where the buffer goes now
;; Keeps: d0-d3, d5-d6, a2-a7
.proc FlushBuffer
    movem.l d0-d2,-[a7]
    move.l a1,d0
    sub.l [a3],d0
    and.l [Lo3Bytes].w,d0
    beq Done
    movea.l [a4],a0
    move.l d7,d2
    add.l [a0],d2
    add.l d2,d0
    andi.w #-FILE_BLOCK_BYTES,d0
    sub.l d2,d0
    ble Done
    move.l [a3],d1
    bsr.w WriteResourceFile::AtPlace
    add.l d0,d7
    suba.l d0,a1
    sub.l d0,d4
    move.l a1,-[a7]
    movea.l [a3],a1
    movea.l [a3],a0
    adda.l d0,a0
    add.l d4,d0
    sub.l a0,d0
    and.l [Lo3Bytes].w,d0
    Trap BlockMove
    movea.l [a7]+,a1
    Done:
    movem.l [a7]+,d0-d2
    rts
.endproc

;; Writes a resource file's changes and closes it, and frees its resources: the CloseResFile trap. For the number 0, all
;; others are closed first.
;; In: 4(a7) = the file's number, or 0 for the System file, a word
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc CloseResFileRoutine
    .if SE_ROM
    move.l [MinusOne].w,[LastExtraSpace].w
    .else
    move.w #-1,[LastFamily].w
    clr.l [LastFOND].w
    .endif
    move.w [LastResource + FoundResource::REFERENCE].w,d0
    cmp.w [4,a7],d0
    bne PlaceForgotten
    clr.l [LastResource + FoundResource::HANDLE].w
    PlaceForgotten:
    tst.w [4,a7]
    bne OthersClosed
    bsr.w CloseProgramFiles
    OthersClosed:
    bsr.w BeginForFile
    move.w d6,-[a7]
    Trap UpdateResFile

    ; DisposHandle's routine is called itself, once for each resource.
    moveq #Traps::DisposHandle & $FF,d0
    Trap GetTrapAddress
    bsr.w CountEntries
    bmi Unlink
    movea.l a0,a4
    addq.w #ResourceEntry::HANDLE,a2
    NextResource:
    move.l [a2]+,d0
    beq NotLoaded
    movea.l d0,a0
    jsr [a4]
    NotLoaded:
    addq.w #ResourceEntry::HANDLE,a2
    dbf d4,NextResource

    ; <FindMap> gives the map before this one, or 0 if it is the first.
    Unlink:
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

    ; The ROM's map takes the System's place.
    lea [TopMapHndl].w,a0
    move.l [RomMapHandle].w,[a0]+
    move.l [RomMapHandle].w,[a0]+
    move.l [OneOne].w,[a0]+
    movea.l [RomMapHandle].w,a0
    movea.l [a0],a0
    clr.l [ResourceMap::NEXT,a0]
    bra CloseIt
    NotSystem:
    cmp.w [CurMap].w,d6
    bne CloseIt
    movea.l [a0],a0
    move.w [ResourceMap::REFERENCE,a0],[CurMap].w
    CloseIt:
    bsr.w SetFileBlock
    Trap Close
    beq Closed
    move.w d0,[ResErr].w
    Closed:
    movea.l a4,a0
    Trap DisposHandle
    bra.w EndCall::DropWord
.endproc

;; Counts the current file's resources of a type: the Count1Resources trap.
;; In: 4(a7) = the type
;; Out: a7 = without the parameter, (a7) = how many there are, a word that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc Count1Resources
    st [OneFileOnly].w
.endproc

;; Counts the open files' resources of a type: the CountResources trap.
;; In: 4(a7) = the type
;; Out: a7 = without the parameter, (a7) = how many there are, a word that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc CountResourcesRoutine
    bsr.w BeginCall::AsSet
    move.l [a0],d3
    moveq #0,d1
    bsr.w FirstMap
    NextFile:
    bsr.w FindType
    bmi NoneHere
    add.w [ResourceType::LAST,a2],d1
    addq.w #1,d1
    NoneHere:
    bsr.w NextMap
    beq NextFile
    move.w d1,[ResourceCall::AFTER_LONG,a6]
    bra.w EndCall::DropLong
.endproc

;; Gets the current file's resource of a type by its index: the Get1IxResource trap.
;; In: 4(a7) = the index, from 1, a word, 6(a7) = the type
;; Out: a7 = without the parameters, (a7) = the resource's handle, or 0, a long that the caller has made room for, and
;;   that stays as it is for an index less than 1
;; Keeps: d1-d7, a1-a6
.proc Get1IxResource
    st [OneFileOnly].w
.endproc

;; Gets the open files' resource of a type by its index: the GetIndResource trap. The files are counted through from the
;; one opened last.
;; In: 4(a7) = the index, from 1, a word, 6(a7) = the type
;; Out: a7 = without the parameters, (a7) = the resource's handle, or 0, a long that the caller has made room for, and
;;   that stays as it is for an index less than 1
;; Keeps: d1-d7, a1-a6
.proc GetIndResourceRoutine
    bsr.w BeginCall::AsSet
    move.w [a0]+,d7
    ble.w NotFound
    move.l [a0]+,d3
    clr.l [a0]+

    ; If it follows the last one that was got this way, the search goes on from there.
    move.b [OneFileOnly].w,d0
    cmp.b [LastOneFileOnly].w,d0
    bne FromStart
    tst.l [LastResource + FoundResource::HANDLE].w
    beq FromStart
    cmp.l [LastResource].w,d3
    bne FromStart
    cmp.w [LastIndex].w,d7
    bne FromStart
    addq.w #1,[LastIndex].w
    bsr.w RecallPlace
    tst.w d4
    beq NextFile
    subq.w #1,d4
    adda.w #RESOURCE_ENTRY_BYTES,a2
    bra Found
    NextFile:
    moveq #0,d7
    bra AfterFile
    FromStart:
    move.b d0,[LastOneFileOnly].w
    move.w d7,[LastIndex].w
    addq.w #1,[LastIndex].w
    subq.w #1,d7
    bsr.w FirstMap
    InFile:
    bsr.w FindType
    bmi AfterFile
    bsr.w GetEntries
    cmp.w d7,d4
    bmi NotInFile

    ; 12 bytes for each entry before it.
    sub.w d7,d4
    add.w d7,d7
    add.w d7,d7
    adda.w d7,a2
    add.w d7,d7
    adda.w d7,a2
    bra Found
    NotInFile:
    sub.w d4,d7
    subq.w #1,d7
    AfterFile:
    bsr.w NextMap
    beq InFile
    bmi NotFound
    Found:
    bsr.w SavePlace::WithIndex
    bsr.w LoadData
    move.l a0,[ResourceCall::AFTER_SIX,a6]
    move.l a0,[LastResource + FoundResource::HANDLE].w
    bra Done
    NotFound:
    move.w #ERROR_NO_RESOURCE,[ResErr].w
    Done:
    bra.w EndCall
.endproc

;; Counts the types of the current file's resources: the Count1Types trap.
;; Out: (a7) = how many there are, a word that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc Count1Types
    st [OneFileOnly].w
.endproc

;; Counts the types of the open files' resources: the CountTypes trap.
;; Out: (a7) = how many there are, a word that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc CountTypes
    bsr.w BeginCall::AsSet
    bsr CollectTypes
    unlk a6
    move.w d7,[ResourceCall::PARAMETERS,a6]
    bra.w EndCall::DropNothing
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
    dbeq d0,Compare
    beq Known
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

;; Gets one of the types of the current file's resources: the Get1IxType trap.
;; In: 4(a7) = the index, from 1, a word, 6(a7) = where to put the type, or a long 0 if there is none
;; Out: a7 = without the parameters
;; Keeps: d1-d7, a1-a6
.proc Get1IxType
    st [OneFileOnly].w
.endproc

;; Gets one of the types of the open files' resources: the GetIndType trap.
;; In: 4(a7) = the index, from 1, a word, 6(a7) = where to put the type, or a long 0 if there is none
;; Out: a7 = without the parameters
;; Keeps: d1-d7, a1-a6
.proc GetIndType
    bsr.w BeginCall::AsSet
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
    bra.w EndCall
.endproc

;; Finds a number that none of the current file's resources of a type has: the Unique1ID trap.
;; In: 4(a7) = the type
;; Out: a7 = without the parameter, (a7) = the number, 0 to 32767, a word that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc Unique1ID
    st [OneFileOnly].w
.endproc

;; Finds a number that none of the open files' resources of a type has: the UniqueID trap.
;; In: 4(a7) = the type
;; Out: a7 = without the parameter, (a7) = the number, 0 to 32767, a word that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc UniqueID
    bsr.w BeginCall::AsSet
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
    bra.w EndCall::DropLong
.endproc

;; Gets the current file's resource of a type and number: the Get1Resource trap.
;; In: 4(a7) = the number, a word, 6(a7) = the type
;; Out: a7 = without the parameters, (a7) = the resource's handle, or 0, a long that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc Get1Resource
    st [OneFileOnly].w
.endproc

;; Gets a resource by its type and number: the GetResource trap. The search starts with the current file and goes on
;; with those opened before it. If there is none, <ResErr> stays 0.
;; In: 4(a7) = the number, a word, 6(a7) = the type
;; Out: a7 = without the parameters, (a7) = the resource's handle, or 0, a long that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc GetResourceRoutine
    bsr.w BeginCall::AsSet
    bsr.w CurrentMap
    bpl MapKnown
    bsr.w FirstMap
    MapKnown:
    move.w [a0]+,d2
    move.l [a0]+,d3
    clr.l [a0]
    NextFile:
    bsr.w FindType
    bmi AfterFile
    bsr.w GetEntries
    bsr.w FindNumber
    beq Found
    AfterFile:
    bsr.w NextMap
    beq NextFile
    bra Done
    Found:
    bsr.w SavePlace
    bsr.w LoadData
    move.l a0,[ResourceCall::AFTER_SIX,a6]
    move.l a0,[LastResource + FoundResource::HANDLE].w
    Done:
    bra.w EndCall
.endproc

;; Gets the current file's resource of a type and name: the Get1NamedResource trap.
;; In: 4(a7) = the name's address, 8(a7) = the type
;; Out: a7 = without the parameters, (a7) = the resource's handle, or 0, a long that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc Get1NamedResource
    st [OneFileOnly].w
.endproc

;; Gets a resource by its type and name: the GetNamedResource trap. The search goes from the current file on, and
;; capitals count as small letters.
;; In: 4(a7) = the name's address, 8(a7) = the type
;; Out: a7 = without the parameters, (a7) = the resource's handle, or 0, a long that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc GetNamedResourceRoutine
    bsr.w BeginCall::AsSet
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
    move.w #ERROR_NO_RESOURCE,[ResErr].w
    bra Done
    Found:
    bsr.w SavePlace
    bsr.w LoadData
    move.l a0,[NamedCall::RESULT,a6]
    move.l a0,[LastResource + FoundResource::HANDLE].w
    Done:
    moveq #4 + 4,d0
    bra.w EndCall::DropBytes
.endproc

;; Gets the first map to search: the last one opened, or with <OneFileOnly> the current file's.
;; Out: a4 = the map's handle, a3 = its address, a2 = its address, d6 = the file's number, a word
.proc FirstMap
    tst.b [OneFileOnly].w
    bne CurrentMap
    movea.l [TopMapHndl].w,a4
    movea.l [a4],a3
    move.w [ResourceMap::REFERENCE,a3],d6
    movea.l a3,a2
    rts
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
    movea.l a3,a2
    rts
.endproc

;; Gets the next map to search: with <OneFileOnly>, there is none.
;; In: a4 = the last one's handle
;; Out: d0 = 0, a4 = the map's handle, a3 = its address, d6 = the file's number, a word, or d0 = -1 and a4 = 0 if there
;;   is none, and the flags for D0
.proc NextMap
    tst.b [OneFileOnly].w
    beq AllFiles
    suba.l a4,a4
    bra Check
    AllFiles:
    movea.l [a4],a3
    movea.l [ResourceMap::NEXT,a3],a4
    Check:
    move.l a4,d0
    beq GiveFailure
    movea.l [a4],a3
    move.w [ResourceMap::REFERENCE,a3],d6
    bra GiveFound::GiveSuccess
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

;; Finds all of a map's entries, which follow each other.
;; In: a4 = the map's handle
;; Out: a2 = the first <ResourceEntry>, d4 = how many there are less 1, a word, negative = set if there are none
.proc CountEntries
    bsr FirstEntry
    bmi Done
    addq.w #2 + ResourceType::LAST,a3
    add.w d5,d4
    bra CheckLast
    NextType:
    addq.w #RESOURCE_TYPE_BYTES,a3
    add.w [a3],d4
    CheckLast:
    dbf d5,NextType
    Done:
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
.proc FindNumber
    moveq #RESOURCE_ENTRY_BYTES,d0
    Next:
    cmp.w [a2],d2
    adda.w d0,a2
    dbeq d4,Next
    beq GiveFound
    bra GiveFailure
.endproc

;; Finds a type in a map.
;; In: d3 = the type, a4 = the map's handle
;; Out: a3 = the list of types, d0 = 0, a2 = the <ResourceType>, d5 = how many follow it, or d0 = -1 for none, and the
;;   flags for D0
.proc FindType
    bsr GetTypes
    bmi GiveFailure
    moveq #RESOURCE_TYPE_BYTES,d0
    Next:
    cmp.l [a2],d3
    adda.w d0,a2
    dbeq d5,Next
    beq GiveFound
    bra GiveFailure
.endproc

;; Finds a type's entries.
;; In: a3 = the list of types, a2 = the <ResourceType>
;; Out: a2 = its first <ResourceEntry>, d4 = how many there are less 1, a word
;; Keeps: d0-d3, d5-d7, a0-a1, a3-a7
.proc GetEntries
    move.w [ResourceType::LAST,a2],d4
    move.l d0,-[a7]
    moveq #0,d0
    move.w [ResourceType::ENTRIES,a2],d0
    movea.l d0,a2
    move.l [a7]+,d0
    adda.l a3,a2
    rts
.endproc

;; Ends a search that found something, by going back to it.
;; In: a2 = what follows it, d0 = its bytes, a word
.proc GiveFound
    suba.w d0,a2

    ;; Gives 0.
    ;; Out: d0 = 0
    GiveSuccess:
    moveq #0,d0
    rts
.endproc

;; Gives -1.
;; Out: d0 = -1
.proc GiveFailure
    moveq #-1,d0
    rts
.endproc

;; Begins a call: makes its frame, and puts the ROM's map in the list if <RomMapInsert> is set. This entry is for a call
;; that doesn't use the ROM's map.
;; In: 4(a7) = the call's return address, over its parameters
;; Out: a6 = <ResourceCall>'s frame, a0 = the address of the last parameter, a4 = 0, (a7) = registers that <EndCall>
;;   restores
;; Keeps: d0
.proc BeginCall
    clr.w [RomMapInsert].w

    ;; Begins one that does, in all the files.
    WithRom:
    clr.b [OneFileOnly].w

    ;; Begins one that does, in the files that <OneFileOnly> says.
    AsSet:
    clr.w [ResErr].w
    movea.l [a7]+,a0
    link a6,#ResourceCall::LOCALS
    clr.w [ResourceCall::BLOCK + IoParam::VOLUME,a6]
    clr.w [ResourceCall::BLOCK + IoParam::FILE_VERSION,a6]
    move.b [ResourcePermission].w,[ResourceCall::BLOCK + IoParam::PERMISSION,a6]
    movem.l d1-d7/a1-a4,-[a7]
    suba.l a4,a4
    move.l a0,-[a7]
    lea [ResourceCall::PARAMETERS,a6],a0
    tst.b [RomMapInsert].w
    beq Done
    moveq #0,d1
    bsr SwitchRomMap
    Done:
    rts
.endproc

;; Puts the ROM's map in the list before the System's or takes it out again, and exchanges <ResLoad> with <TmpResLoad>.
;; If the System file was the current one, the ROM's map becomes that.
;; In: d1 = 0 to put it in
;; Keeps: d0-d7, a0-a7
.proc SwitchRomMap
    movem.l d0/a0-a2,-[a7]
    movea.l [SysMapHndl].w,a1
    movea.l [RomMapHandle].w,a2
    cmpa.l a1,a2
    beq Done

    ; A1 is the map to replace in the list, and A2 the one to put there.
    move.w [CurMap].w,d0
    tst.l d1
    beq PutIn
    exg a1,a2
    cmpi.w #ROM_FILE,d0
    bne FindBefore
    move.w [SysMap].w,[CurMap].w
    bra FindBefore
    PutIn:
    cmp.w [SysMap].w,d0
    bne FindBefore
    move.w #ROM_FILE,[CurMap].w
    FindBefore:
    movea.l [TopMapHndl].w,a0
    NextMapBefore:
    movea.l [a0],a0
    move.l [ResourceMap::NEXT,a0],d0
    beq NotAfterAnother
    cmp.l a1,d0
    beq Replace
    movea.l d0,a0
    bra NextMapBefore
    Replace:
    move.l a2,[ResourceMap::NEXT,a0]
    bra Replaced
    NotAfterAnother:
    cmpa.l [TopMapHndl].w,a1
    bne Replaced
    move.l a2,[TopMapHndl].w
    Replaced:
    movea.l [RomMapHandle].w,a0
    movea.l [a0],a0
    move.l [SysMapHndl].w,[ResourceMap::NEXT,a0]
    move.b [ResLoad].w,d0
    move.b [TmpResLoad].w,[ResLoad].w
    move.b d0,[TmpResLoad].w
    Done:
    movem.l [a7]+,d0/a0-a2
    rts
.endproc

;; Ends a call that <BeginCall> began: takes its parameters off the stack, and returns to its caller, or if there was an
;; error to the program's routine for them. This entry is for 6 bytes of parameters.
;; In: a6 = <ResourceCall>'s frame, ResErr = the error or 0
;; Out: d0 = <ResErr>, a word, a0 = 0, d1-d7 = as before the call, a1-a4 = as before the call
.proc EndCall
    moveq #6,d0
    bra DropBytes

    ;; Ends a call that has 4 bytes.
    DropLong:
    moveq #4,d0
    bra DropBytes

    ;; Ends one that has 2.
    DropWord:
    moveq #2,d0
    bra DropBytes

    ;; Ends one that has none.
    DropNothing:
    moveq #0,d0

    ;; Ends one that has any number.
    ;; In: d0 = how many bytes, a long
    DropBytes:
    tst.b [RomMapInsert].w
    beq MapsRestored
    moveq #-1,d1
    bsr.w SwitchRomMap
    MapsRestored:
    clr.b [OneFileOnly].w
    clr.w [RomMapInsert].w
    clr.b [ResourcePermission].w
    movem.l [a7]+,d1-d7/a1-a4
    unlk a6
    movea.l [a7]+,a0
    adda.l d0,a7
    move.l a0,-[a7]
    suba.l a0,a0
    move.w [ResErr].w,d0
    beq Done

    ; RTS goes to the routine, whose own goes back to the caller.
    move.l [ResErrProc].w,-[a7]
    bne Done
    addq.w #4,a7
    Done:
    rts
.endproc

;; Finds the entry of a resource's handle.
;; In: a1 = the handle, or 0
;; Out: d0 = 0, a2 = the <ResourceEntry>, a3 = the list of types, a4 = the map's handle, d3 = the type, d4 = how many
;;   entries of the type follow it, d5 = how many types follow, d6 = the file's number, or d0 = -1 if there is none, and
;;   the flags for D0
;; Keeps: d1-d2, d7, a0-a1
.proc FindHandleEntry
    move.l a1,d0
    beq.w GiveFailure
    cmpa.l [LastResource + FoundResource::HANDLE].w,a1
    beq RecallPlace
    Search:
    bsr.w FirstMap
    move.l a0,-[a7]
    NextFile:
    bsr.w FirstEntry
    bmi AfterFile
    movea.l a3,a0
    addq.w #RESOURCE_TYPE_BYTES,a0

    ; A0 is the type after this one: past the count, and past the word that is left of each.
    NextType:
    addq.w #2,a0
    NextEntry:
    addq.w #ResourceEntry::HANDLE,a2
    cmpa.l [a2]+,a1
    dbeq d4,NextEntry
    beq Found
    move.l [a0]+,d3
    move.w [a0]+,d4
    dbf d5,NextType
    AfterFile:
    bsr.w NextMap
    beq NextFile
    movea.l [a7]+,a0
    bra.w GiveFailure
    Found:
    suba.w #RESOURCE_ENTRY_BYTES,a2
    bsr SavePlace
    movea.l [a7]+,a0
    bra.w GiveFound::GiveSuccess
.endproc

;; Goes back to the last resource found, if its handle is still what it was, and otherwise looks for it. Gives back the
;; same as <FindHandleEntry>, with the handle in A1.
.proc RecallPlace
    movem.l [LastResource + FoundResource::TYPE].w,d3/a1-a4
    movem.w [LastResource + FoundResource::ENTRIES_LEFT].w,d4-d6
    adda.l [a4],a2
    adda.l [a4],a3
    cmpa.l [ResourceEntry::HANDLE,a2],a1
    beq.w GiveFound::GiveSuccess
    clr.l [LastResource + FoundResource::HANDLE].w
    bra FindHandleEntry::Search
.endproc

;; Keeps where a resource was found. This entry does so for one that wasn't got by its index.
;; In: as <FindHandleEntry> gives them, a1 = the handle, or for now anything
;; Keeps: d1-d7, a0-a7
.proc SavePlace
    move.w [MinusOne].w,[LastIndex].w

    ;; Leaves <LastIndex>.
    WithIndex:
    move.l [a4],d0
    suba.l d0,a2
    suba.l d0,a3
    movem.l d3/a1-a4,[LastResource].w
    movem.w d4-d6,[LastResource + FoundResource::ENTRIES_LEFT].w
    adda.l d0,a2
    adda.l d0,a3
    rts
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
    bra.w GiveFound::GiveSuccess
    NoName:
    lea [EmptyResourceFile,pc],a0
    bra.w GiveFailure
.endproc

;; Goes to a map's next entry.
;; In: a2 = the last one, a3 = the list of types, d4 = how many of the type follow it, d5 = how many types follow, words
;; Out: a2 = the <ResourceEntry>, d0 = 0, or 1 if it is of the next type, with d3 = that type, or -1 if there is none,
;;   d4 and d5 = as before for this one, and the flags for D0
;; Keeps: d1-d2, d6-d7, a0-a1, a3-a7
.proc NextEntry
    adda.w #RESOURCE_ENTRY_BYTES,a2
    subq.w #1,d4
    bpl.w GiveFound::GiveSuccess
    subq.w #1,d5
    bmi.w GiveFailure

    ; The place of the type in the list: 8 bytes for each, after the count.
    move.w [a3],d0
    sub.w d5,d0
    asl.w #3,d0
    move.l [2 + ResourceType::TYPE,a3,d0.w],d3
    move.w [2 + ResourceType::LAST,a3,d0.w],d4
    moveq #1,d0
    rts
.endproc

;; Makes the handle of a resource in the ROM.
;; In: a2 = its <ResourceEntry>, d1 = its attributes, a byte, ResLoad = whether to put the data's address in the handle
;; Out: a0 = the handle, d0-d1 = changed
;; Keeps: d2-d7, a1-a7
.proc TakeFromRom
    move.l a1,-[a7]
    move.l [ResourceEntry::PLACE,a2],d0
    and.l [Lo3Bytes].w,d0
    add.l [ROMBase].w,d0
    movea.l d0,a1
    movea.l [RomMapHandle].w,a0
    Trap HandleZone

    ; A long before the data says where the master pointer is in the zone.
    .if SE_ROM
    move.l [-4,a1],d0
    and.l [Lo3Bytes].w,d0
    adda.l d0,a0
    .else
    adda.l [-4,a1],a0
    .endif
    move.l a0,[ResourceEntry::HANDLE,a2]
    tst.b [ResLoad].w
    beq Done
    move.l a1,[a0]
    bsr.w SetHandleFlags
    Done:
    movea.l [a7]+,a1
    rts
.endproc

;; Gets a resource's handle, and with <ResLoad> its data, from the file if it isn't in memory.
;; In: a2 = its <ResourceEntry>, a3 = the list of types, a4 = the map's handle, a6 = <ResourceCall>'s frame, d6 = the
;;   file's number
;; Out: a0 = the handle, or 0 for an error, which <ResErr> has, a2 = the <ResourceEntry> and a3 = the list of types,
;;   both elsewhere if the map moved
;; Keeps: d3-d7, a1, a4-a6
.proc LoadData
    movea.l [LoadDataVector].w,a0
    jmp [a0]

    ;; What <LoadDataVector> holds.
    Standard:
    move.b [ResourceEntry::ATTRIBUTES,a2],d1
    cmpa.l [RomMapHandle].w,a4
    beq TakeFromRom
    move.l [TheZone].w,-[a7]
    btst #ENTRY_IN_SYSTEM_BIT,d1
    beq ZoneKnown
    move.l [SysZone].w,[TheZone].w
    ZoneKnown:
    movea.l [ResourceEntry::HANDLE,a2],a0
    suba.l [a4],a3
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
    ;; Out: d0 = the length, d2 = the length, a2 = its place in the map
    MeasureIt:
    bsr ReadLength
    move.l d0,d2
    suba.l [a4],a2
    btst #ENTRY_LOCKED_BIT,d1
    beq RoomMade
    Trap ResrvMem
    RoomMade:
    move.l d2,d0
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
    Trap NewEmptyHandle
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
;; Out: d1 = changed, d0 = changed in the Macintosh SE
;; Keeps: d2-d7, a0-a7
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
    .if SE_ROM
    Trap HGetState
    andi.b #(1 << RESOURCE_BLOCK_BIT) - 1,d0
    or.b d1,d0
    Trap HSetState
    .else
    andi.b #(1 << RESOURCE_BLOCK_BIT) - 1,[a0]
    or.b d1,[a0]
    .endif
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

;; Reads a resource's data into its block. Takes the same as <ReadLength>, and the length in D2.
;; Keeps: d0-d7, a0-a7
.proc ReadData
    movem.l d0-d2/a0-a1,-[a7]
    move.l d2,d0
    bsr GetFilePlace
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

;; Writes a resource's length and data to its place in the file. If its block was purged, that is a length of 0. Takes
;; the same as <ReadLength>.
;; Keeps: d0-d7, a0-a7
.proc WriteData
    movem.l d0-d2/a0-a1,-[a7]
    bsr GetFilePlace
    movea.l a1,a0
    Trap GetHandleSize
    tst.l d0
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
;; In: d6 = the file's number, d1 = the buffer's address, d0 = how many bytes, d2 = the place in the file, a2 = an
;;   address in the map, a3 = an address in the map, a4 = the map's handle, a6 = <ResourceCall>'s frame
;; Out: a2 = the address after the map moved, a3 = the address after the map moved, ResErr = the error or 0, and the
;;   flags for it
;; Keeps: d0-d7, a0-a1, a4-a7
.proc ReadResourceFile
    bsr SaveForFile
    bsr SetFileBlock
    Trap Read
    bra WriteResourceFile::SetError
.endproc

;; Writes to a resource file. This entry writes at its start. Takes the same as <ReadResourceFile>, but the place is 0.
;; Gives back the same as <ReadResourceFile>.
;; Keeps: d0-d1, d3-d7, a0-a1, a4-a7
.proc WriteResourceFile
    moveq #0,d2

    ;; Writes at the place in D2.
    AtPlace:
    bsr SaveForFile
    bsr SetFileBlock
    Trap Write
    SetError:
    move.w d0,[ResErr].w

    ;; Ends what <SaveForFile> began, with the flags as they are.
    Restore:
    adda.l [a4],a3
    adda.l [a4],a2
    movem.l [a7]+,d0-d1/a0-a1
    rts
.endproc

;; Saves D0, D1, A0 and A1 on the stack, for <WriteResourceFile::Restore>, and makes A2 and A3 offsets in the map, which
;; may move.
.proc SaveForFile
    movem.l d0-d1/a0,-[a7]

    ; The return address, whose place on the stack A1 takes.
    movea.l [3 * 4,a7],a0
    move.l a1,[3 * 4,a7]
    suba.l [a4],a3
    suba.l [a4],a2
    jmp [a0]
.endproc

;; Sets a resource file's end behind its data and map, unless it isn't written to. Gives back the same as
;; <ReadResourceFile>, but <ResErr> stays if the file isn't written to.
;; In: a4 = the map's handle, d6 = the file's number, a2 = an address in the map, a3 = an address in the map, a6 =
;;   <ResourceCall>'s frame
;; Keeps: d0-d7, a0-a1, a4-a7
.proc SetResourceFileEnd
    bsr SaveForFile
    bsr.w IsReadOnly
    bne WriteResourceFile::Restore
    bsr SetFileBlock
    bsr GetResourceFileEnd
    move.l d0,[IoParam::MISCELLANEOUS,a0]
    Trap SetEOF
    bra WriteResourceFile::SetError
.endproc

;; Finds where a resource file ends: behind its data or its map, whichever is last.
;; In: a4 = the map's handle
;; Out: d0 = the place
;; Keeps: d1-d7, a0-a7
.proc GetResourceFileEnd
    movem.l d1/a1,-[a7]
    movea.l [a4],a1
    move.l [a1]+,d0
    move.l [a1]+,d1
    add.l [a1]+,d0
    add.l [a1]+,d1
    cmp.l d1,d0
    bpl Done
    move.l d1,d0
    Done:
    movem.l [a7]+,d1/a1
    rts
.endproc

;; Finds how many bytes of a file a resource needs, with its length.
;; In: a2 = its <ResourceEntry>
;; Out: d0 = how many, d1 = how many, a0 = its handle
.proc GetNeededBytes
    movea.l [ResourceEntry::HANDLE,a2],a0
    Trap GetHandleSize
    addq.l #4,d0
    move.l d0,d1
    rts
.endproc

;; Finds how many bytes of the file a resource has: those up to the next one's place, the map or the end, with its
;; length.
;; In: a2 = its <ResourceEntry>, a4 = the map's handle
;; Out: d0 = how many
;; Keeps: d1-d7, a0-a7
.proc GetPlaceBytes
    movem.l d1/d7/a0-a2,-[a7]
    move.l [ResourceEntry::PLACE,a2],d7
    and.l [Lo3Bytes].w,d7
    movea.l [a4],a0
    move.l [ResourceMap::MAP,a0],d0

    ; A1 is where the map is from the start of the data.
    sub.l [a0],d0
    movea.l d0,a1
    bmi NotBeforeMap
    cmpa.l d7,a1
    bmi NotBeforeMap
    bsr.w FindInFileOrder::Next
    bmi MapIsNext
    cmpa.l d0,a1
    bpl BeforeAnother
    MapIsNext:
    move.l a1,d0
    bra LastOne
    NotBeforeMap:
    bsr.w FindInFileOrder::Next
    bpl BeforeAnother
    bsr GetResourceFileEnd
    sub.l [a0],d0
    LastOne:
    sub.l d7,d0
    moveq #-1,d7
    bra Done
    BeforeAnother:
    sub.l d7,d0
    Done:
    movem.l [a7]+,d1/d7/a0-a2
    rts
.endproc

;; Gives a changed resource another place in the file, behind all others, if it no longer fits where it is.
;; In: a2 = its <ResourceEntry>, a4 = the map's handle, d6 = the file's number, a6 = <ResourceCall>'s frame
.proc GivePlace
    bsr GetNeededBytes
    bsr GetPlaceBytes
    cmp.l d0,d1
    ble.w SetResourceFileEnd

    ;; Gives it that whether it fits or not.
    AtEnd:
    bsr GetNeededBytes
    bsr GetResourceFileEnd
    movea.l [a4],a0
    sub.l [a0],d0

    ; The attributes, which share the place's highest byte.
    move.b [ResourceEntry::ATTRIBUTES,a2],-[a7]
    move.l d0,[ResourceEntry::PLACE,a2]
    move.b [a7]+,[ResourceEntry::ATTRIBUTES,a2]
    add.l d1,d0
    move.l d0,[ResourceMap::DATA_LENGTH,a0]
    ori.b #COMPACT_AND_WRITE,[ResourceMap::ATTRIBUTES,a0]
    bra.w SetResourceFileEnd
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
;; the resource's data. The file stays that much longer until <SetResourceFileEnd>. Gives back the same as
;; <ReadResourceFile>.
;; In: a1 = the resource's handle, or 0 for no data, a4 = the map's handle, d6 = the file's number, a2 = an address in
;;   the map, a3 = an address in the map, a6 = <ResourceCall>'s frame
;; Keeps: d0-d7, a0-a1, a4-a7
.proc CheckRoom
    bsr.w SaveForFile
    move.l d2,-[a7]
    moveq #SPARE_BYTES >> 2,d1
    asl.w #2,d1
    movea.l a4,a0
    Trap GetHandleSize
    move.l d0,d2
    add.l d1,d0
    Trap SetHandleSize
    exg d0,d2
    Trap SetHandleSize
    move.w d2,d0
    bmi Done
    bsr IsReadOnly
    bne Done
    move.l a1,d0
    beq BytesKnown
    movea.l a1,a0
    Trap GetHandleSize
    move.l d0,d2
    bmi Done
    add.l d0,d1
    BytesKnown:
    bsr.w SetFileBlock
    lea [IoParam::MISCELLANEOUS,a0],a1
    Trap GetEOF
    move.l [a1],d2
    add.l d1,[a1]
    Trap SetEOF
    Done:
    move.l [a7]+,d2
    bra.w WriteResourceFile::SetError
.endproc

;; Checks a map that was read: the file isn't longer than 16 MB, and the names follow the entries, or there are none. In
;; the Macintosh SE the types have to be at an even address too.
;; In: a4 = the map's handle
;; Out: negative = set if it isn't right, with <ERROR_BAD_MAP> in <ResErr>
;; Keeps: d0-d7, a0-a7
.proc CheckMap
    movem.l d0-d1/a0-a1,-[a7]
    movea.l [a4],a0
    bsr.w GetResourceFileEnd
    cmp.l [Lo3Bytes].w,d0
    bge Bad
    .if SE_ROM
    btst #0,[ResourceMap::TYPES + 1,a0]
    bne Bad
    .endif
    movea.l a0,a1
    adda.w [ResourceMap::TYPES,a0],a1

    ; A1 becomes the end of the entries, which follow the types.
    move.w [a1]+,d0
    bmi EntriesEnd
    moveq #0,d1
    NextType:
    add.w [ResourceType::LAST,a1],d1
    addq.w #1,d1
    addq.w #RESOURCE_TYPE_BYTES,a1
    dbf d0,NextType
    mulu #RESOURCE_ENTRY_BYTES,d1
    adda.l d1,a1
    EntriesEnd:
    move.w [ResourceMap::NAMES,a0],d1
    bgt HasNames
    suba.l a0,a1
    move.l a1,d1
    and.l [Lo3Bytes].w,d1
    cmp.l [ResourceMap::MAP_LENGTH,a0],d1
    bgt Bad
    bra Good
    HasNames:
    adda.w d1,a0
    cmpa.l a1,a0
    bmi Bad
    Good:
    moveq #0,d0
    bra Done
    Bad:
    move.w #ERROR_BAD_MAP,[ResErr].w
    Done:
    movem.l [a7]+,d0-d1/a0-a1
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
    bsr.w BeginCall::WithRom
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
    bra.w EndCall::DropNothing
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
    bsr.w BeginForHandle
    btst #ENTRY_CHANGED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne Done
    movea.l a1,a0
    Trap DisposHandle
    ForgetHandle:
    cmpi.l #FONT_RESOURCE,d3
    bne NotFont
    move.l [MinusOne].w,[LastExtraSpace].w
    NotFont:
    clr.l [ResourceEntry::HANDLE,a2]
    clr.l [LastResource + FoundResource::HANDLE].w
    Done:
    bra.w EndCall::DropLong
.endproc

;; Makes a resource's block an ordinary one, which the Resource Manager no longer knows, unless it was changed: the
;; DetachResource trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc DetachResourceRoutine
    bsr BeginForHandle
    btst #ENTRY_CHANGED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne Changed
    .if SE_ROM
    movea.l a1,a0
    Trap HClrRBit
    .else
    bclr #RESOURCE_BLOCK_BIT,[a1]
    .endif
    bra ReleaseResourceRoutine::ForgetHandle
    Changed:
    move.w #ERROR_ATTRIBUTES,[ResErr].w
    bra ReleaseResourceRoutine::Done
.endproc

;; Marks a resource as changed, so that it is written to the file later: the ChangedResource trap. It gets another place
;; in the file now if it needs one.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc ChangedResource
    bsr BeginForHandle

    ; It can't be purged meanwhile.
    .if SE_ROM
    movea.l a1,a0
    Trap HGetState
    move.b d0,d7
    Trap HNoPurge
    .else
    move.b [a1],d7
    bclr #PURGEABLE_BIT,[a1]
    .endif
    btst #ENTRY_PROTECTED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne Protected
    bsr.w CheckRoom
    bmi Done
    bset #ENTRY_CHANGED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bsr.w GivePlace
    movea.l [a4],a0
    bset #MAP_CHANGED_BIT,[ResourceMap::ATTRIBUTES,a0]
    bra Done
    Protected:
    move.w #ERROR_ATTRIBUTES,[ResErr].w
    Done:
    .if SE_ROM
    movea.l a1,a0
    move.b d7,d0
    Trap HSetState
    .else
    move.b d7,[a1]
    .endif
    bra.w EndCall::DropLong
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
    bra.w EndCall::DropLong
.endproc

;; Begins a call that gives a long about a resource, which is -1 if there is no such resource. It goes on into
;; <BeginForHandle>.
.proc BeginForLong
    move.l [MinusOne].w,[4 + 4 + 4,a7]
.endproc

;; Begins a call whose only parameter is a resource's handle. If there is no such resource, it ends the call with
;; <ERROR_NO_RESOURCE> and drops that long.
;; Out: a6 = <ResourceCall>'s frame, a1 = the handle, and the rest as for <FindHandleEntry>
.proc BeginForHandle
    move.l [a7]+,d0
    bsr.w BeginCall::WithRom
    move.l d0,-[a7]
    move.l a0,d0
    beq NotFound
    movea.l [a0],a1
    bsr.w FindOrFail
    beq Done
    NotFound:
    addq.w #4,a7
    bra.w EndCall::DropLong
    Done:
    rts
.endproc

;; Finds which file a resource is from: the HomeResFile trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter, (a7) = the file's number, 0 for the System file, <ROM_FILE> for the ROM, or -1 for
;;   an error, a word that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc HomeResFile
    move.w #-1,[4 + 4,a7]
    bsr BeginForHandle
    cmp.w [SysMap].w,d6
    bne NumberKnown
    moveq #0,d6
    NumberKnown:
    move.w d6,[ResourceCall::AFTER_LONG,a6]
    bra.w EndCall::DropLong
.endproc

;; Writes a changed resource before its block is purged: what <SetResPurge> gives a zone as <Zone::PURGE_WARNING>.
;; In: 4(a7) = the block's handle
;; Out: a7 = without the parameter
WriteBeforePurge:
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    .if SE_ROM
    Trap HGetState
    btst #5,d0
    .else
    btst #RESOURCE_BLOCK_BIT,[a0]
    .endif
    beq ReturnFromWarning
    move.l a0,-[a7]
    Trap WriteResource

ReturnFromWarning:
    jmp [a1]

;; Chooses whether changed resources are written before they are purged: the SetResPurge trap. It is for the zone in
;; use.
;; In: 4(a7) = whether, a Boolean in the high byte of a word
;; Out: a7 = without the parameter
.proc SetResPurge
    movea.l [TheZone].w,a0
    move.l [a7]+,d0
    tst.b [a7]+
    pea [WriteBeforePurge,pc]
    bne SetWarning
    clr.l [a7]
    SetWarning:
    move.l [a7]+,[Zone::PURGE_WARNING,a0]
    move.l d0,-[a7]

    ;; Ends a call by clearing what was set for this one only.
    ClearChoices:
    clr.b [OneFileOnly].w
    clr.w [RomMapInsert].w
    rts
.endproc

;; Chooses whether getting a resource loads its data: the SetResLoad trap.
;; In: 4(a7) = whether, a Boolean in the high byte of a word
;; Out: a7 = without the parameter
.proc SetResLoadRoutine
    movea.l [a7]+,a0
    move.b [a7]+,[ResLoad].w
    move.l a0,-[a7]
    bra SetResPurge::ClearChoices
.endproc

;; Gets the current file's number: the CurResFile trap.
;; Out: (a7) = the number, a word that the caller has made room for
;; Keeps: d0-d7, a0-a6
.proc CurResFile
    move.w [CurMap].w,[4,a7]
    bra SetResPurge::ClearChoices
.endproc

;; Gets the last call's error: the ResError trap.
;; Out: (a7) = the error, or 0, a word that the caller has made room for
;; Keeps: d0-d7, a0-a6
.proc ResError
    move.w [ResErr].w,[4,a7]
    bra SetResPurge::ClearChoices
.endproc

;; Gives <ERROR_REFERENCE_NOT_ADDED>: trap $A9AC, which this ROM no longer does anything for.
;; Out: a7 = without the parameters, 10 bytes
.proc AddReference
    movea.l [a7]+,a0
    adda.w #4 + 2 + 4,a7
    move.l a0,-[a7]
    move.w #ERROR_REFERENCE_NOT_ADDED,[ResErr].w
    bra SetResPurge::ClearChoices
.endproc

;; Gives <ERROR_REFERENCE_NOT_REMOVED>: trap $A9AE, which this ROM no longer does anything for.
;; Out: a7 = without the parameter, a long
.proc RemoveReference
    move.l [a7]+,[a7]
    move.w #ERROR_REFERENCE_NOT_REMOVED,[ResErr].w
    bra SetResPurge::ClearChoices
.endproc

;; Gets a resource's attributes: the GetResAttrs trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter, (a7) = the attributes (<ResourceEntry::ATTRIBUTES>), in the low byte of a word that
;;   the caller has made room for, and that stays as it is after an error
;; Keeps: d1-d7, a1-a6
.proc GetResAttrsRoutine
    bsr.w BeginCall::WithRom
    movea.l [a0],a1
    bsr FindOrFail
    bmi Done
    move.b [ResourceEntry::ATTRIBUTES,a2],[ResourceCall::AFTER_LONG + 1,a6]
    Done:
    bra.w EndCall::DropLong
.endproc

;; Sets a resource's attributes, but not for one in the ROM: the SetResAttrs trap. The map is written later.
;; In: 4(a7) = the attributes (<ResourceEntry::ATTRIBUTES>), the low byte of a word, 6(a7) = the resource's handle
;; Out: a7 = without the parameters
;; Keeps: d1-d7, a1-a6
.proc SetResAttrs
    bsr.w BeginCall::WithRom
    movea.l [ResourceCall::AFTER_WORD,a6],a1
    bsr FindOrFail
    bmi Done
    cmpa.l [RomMapHandle].w,a4
    beq Done
    move.b [ResourceCall::PARAMETERS + 1,a6],[ResourceEntry::ATTRIBUTES,a2]
    movea.l [a4],a0
    bset #MAP_CHANGED_BIT,[ResourceMap::ATTRIBUTES,a0]
    Done:
    bra.w EndCall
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
    bsr.w BeginCall::WithRom
    movea.l [GetInfoCall::HANDLE,a6],a1
    bsr FindOrFail
    beq EntryKnown
    lea [MinusOne].w,a2
    moveq #0,d3
    EntryKnown:
    lea [GetInfoCall::NUMBER,a6],a0
    movea.l [a0],a1
    move.l a1,d0
    beq NumberGiven
    move.w [a2],[a1]
    NumberGiven:
    movea.l -[a0],a1
    move.l a1,d0
    beq TypeGiven
    move.l d3,[a1]
    TypeGiven:
    movea.l -[a0],a1
    move.l a1,d0
    beq NameGiven
    clr.b [a1]
    bsr.w GetName
    bmi NameGiven
    bsr CopyResourceName
    NameGiven:
    moveq #4 * 4,d0
    bra.w EndCall::DropBytes
.endproc

;; Copies a string.
;; In: a0 = its address, a1 = where to
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc CopyResourceName
    moveq #0,d0
    move.b [a0],d0
    addq.w #1,d0
    Trap BlockMove
    rts
.endproc

;; Changes a resource's number and name: the SetResInfo trap. The map is written later.
;; In: 4(a7) = the address of the new name, or 0 to keep the name, 8(a7) = the new number, a word, 10(a7) = the
;;   resource's handle
;; Out: a7 = without the parameters
;; Keeps: d1-d7, a1-a6
.proc SetResInfo
    bsr.w BeginCall::WithRom
    movea.l [SetInfoCall::HANDLE,a6],a1
    bsr FindOrFail
    bmi Done
    btst #ENTRY_PROTECTED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne Protected
    move.l [SetInfoCall::NAME,a6],d0
    beq NameSet
    suba.l a1,a1
    bsr.w CheckRoom
    bmi Done
    movea.l d0,a0
    bsr.w RemoveName
    bsr.w AddName
    bsr.w SetResourceFileEnd
    NameSet:
    movea.l [a4],a0
    bset #MAP_CHANGED_BIT,[ResourceMap::ATTRIBUTES,a0]
    move.w [SetInfoCall::NUMBER,a6],[a2]
    bra Done
    Protected:
    move.w #ERROR_ATTRIBUTES,[ResErr].w
    Done:
    moveq #4 + 2 + 4,d0
    bra.w EndCall::DropBytes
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
    move.w #-1,[a2]+
    move.l #NEW_ENTRY,[a2]+
    movea.l [AddCall::HANDLE,a6],a0
    .if SE_ROM
    Trap HSetRBit
    .else
    bset #RESOURCE_BLOCK_BIT,[a0]
    .endif
    move.l a0,[a2]
    subq.l #ResourceEntry::HANDLE,a2
    movea.l [AddCall::NAME,a6],a0
    bsr.w AddName
    bsr.w GivePlace::AtEnd
    Done:
    moveq #4 + 2 + 4 + 4,d0
    bra.w EndCall::DropBytes
.endproc

;; Makes room in a map for a resource of a type, behind those of the type, or with a new type at the lists' end.
;; In: a4 = the map's handle, a3 = the map's address, d3 = the type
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

    ; The entries after the type's last go up by 12.
    move.l a2,-[a7]
    addq.w #1,[ResourceType::LAST,a2]
    moveq #RESOURCE_ENTRY_BYTES,d0
    mulu [ResourceType::LAST,a2],d0
    movea.w [ResourceType::ENTRIES,a2],a2
    adda.l a3,a2
    adda.w d0,a2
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

;; Takes a resource out of the current file, but leaves its block: the RmveResource trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter
;; Keeps: d1-d7, a1-a6
.proc RmveResource
    bsr.w BeginCall::WithRom
    move.w #ERROR_NOT_REMOVED,[ResErr].w
    movea.l [a0],a1
    bsr.w FindHandleEntry
    bmi Done
    btst #ENTRY_PROTECTED_BIT,[ResourceEntry::ATTRIBUTES,a2]
    bne Done
    cmp.w [CurMap].w,d6
    bne Done
    .if SE_ROM
    movea.l a1,a0
    Trap HClrRBit
    .else
    bclr #RESOURCE_BLOCK_BIT,[a1]
    .endif
    moveq #COMPACT_AND_WRITE,d0
    clr.l [LastResource + FoundResource::HANDLE].w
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
    bsr AddEntry::MoveTypes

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
    bsr ChangeListsEnd
    cmpi.w #ROM_FILE,d6
    beq Removed
    bsr.w SetResourceFileEnd
    Removed:
    clr.w [ResErr].w
    Done:
    clr.l [LastResource + FoundResource::HANDLE].w
    bra.w EndCall::DropLong
.endproc

;; Gives a resource a name, which goes at the map's end.
;; In: a0 = the name's address, a2 = the <ResourceEntry>, which has none, a4 = the map's handle
;; Keeps: d0-d7, a0-a1, a4-a7
.proc AddName
    clr.l [LastResource + FoundResource::HANDLE].w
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
    bsr ChangeMapLength
    moveq #0,d0
    movea.l [a4],a1
    move.w [ResourceMap::NAMES,a1],d0
    sub.l d0,d2
    adda.l d1,a1
    bsr.w CopyResourceName
    SetName:
    move.w d2,[ResourceEntry::NAME,a2]
    movem.l [a7]+,d0-d2/a0-a1
    rts
.endproc

;; Makes room in a map before the names, or takes it away there.
;; In: d0 = how many bytes, less than 0 to take them away, a4 = the map's handle
;; Out: a2 = the address after the map moved, a3 = the address after the map moved
;; Keeps: d0-d7, a0-a1, a4-a7
.proc ChangeListsEnd
    movem.l d0-d1/d7/a0-a1,-[a7]
    movea.l [a4],a0
    move.l [ResourceMap::MAP_LENGTH,a0],d1
    tst.l d0
    bmi MapLongEnough
    bsr ChangeMapLength
    movea.l [a4],a0
    MapLongEnough:
    movea.l a0,a1
    moveq #0,d7
    move.w [ResourceMap::NAMES,a0],d7
    adda.l d7,a0
    add.w d0,[ResourceMap::NAMES,a1]
    adda.l d1,a1
    bsr ShiftBytes
    tst.l d0
    bpl Done
    bsr ChangeMapLength
    Done:
    movem.l [a7]+,d0-d1/d7/a0-a1
    rts
.endproc

;; Makes a map longer or shorter.
;; In: d0 = by how many bytes, a4 = the map's handle, a2 = an address in the map, a3 = an address in the map
;; Out: a2 = the address after the map moved, a3 = the address after the map moved
;; Keeps: d0-d7, a0-a1, a4-a7
.proc ChangeMapLength
    bsr.w SaveForFile
    movea.l [a4],a0
    add.l [ResourceMap::MAP_LENGTH,a0],d0
    move.l d0,[ResourceMap::MAP_LENGTH,a0]
    movea.l a4,a0
    Trap SetHandleSize
    bra.w WriteResourceFile::Restore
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
;; In: a2 = the <ResourceEntry>, a4 = the map's handle
;; Keeps: d0-d7, a0-a1, a4-a7
.proc RemoveName
    movem.l d0-d2/a0-a1,-[a7]
    move.w [ResourceEntry::NAME,a2],d2
    bmi SetNone
    movea.l [a4],a0
    movea.l a0,a1
    moveq #0,d0
    move.w [ResourceMap::NAMES,a0],d0
    adda.l d0,a0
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

    ; The names behind it are now nearer.
    movem.l d3-d5/a2-a3,-[a7]
    bsr.w CountEntries
    NextEntryName:
    cmp.w [ResourceEntry::NAME,a2],d2
    bge NotBehind
    add.w d1,[ResourceEntry::NAME,a2]
    NotBehind:
    adda.w #RESOURCE_ENTRY_BYTES,a2
    dbf d4,NextEntryName
    movem.l [a7]+,d3-d5/a2-a3
    SetNone:
    movem.l [a7]+,d0-d2/a0-a1
    move.w [MinusOne].w,[ResourceEntry::NAME,a2]
    rts
.endproc

;; Finds how long a resource's data is: the SizeRsrc trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter, (a7) = the length, or -1 for an error, a long that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc SizeRsrc
    bsr.w BeginForLong
    tst.l [a1]
    beq InFile
    movea.l a1,a0
    Trap GetHandleSize
    bra GiveLong

    ; <ReadLength> would take it as no longer changed.
    InFile:
    move.b [ResourceEntry::ATTRIBUTES,a2],-[a7]
    bsr.w ReadLength
    move.b [a7]+,[ResourceEntry::ATTRIBUTES,a2]
    GiveLong:
    move.l d0,[ResourceCall::AFTER_LONG,a6]
    bra.w EndCall::DropLong
.endproc

;; Finds how long a resource's data is without reading the disk: the MaxSizeRsrc trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter, (a7) = its block's length, or if it isn't in memory, how many bytes of the file it
;;   has, which can be more than its length, or -1 for an error, a long that the caller has made room for
;; Keeps: d1-d7, a1-a6
.proc MaxSizeRsrc
    bsr.w BeginForLong
    tst.l [a1]
    bne InMemory
    bsr.w GetPlaceBytes
    bra Give
    InMemory:
    movea.l a1,a0
    Trap GetHandleSize
    Give:
    bra SizeRsrc::GiveLong
.endproc

;; Finds where a resource's entry is in its file's map: the RsrcMapEntry trap.
;; In: 4(a7) = the resource's handle
;; Out: a7 = without the parameter, (a7) = the offset of the <ResourceEntry>, or -1 for an error, a long that the caller
;;   has made room for
;; Keeps: d1-d7, a1-a6
.proc RsrcMapEntry
    bsr.w BeginForLong
    move.l a2,d0
    sub.l [a4],d0
    and.l [Lo3Bytes].w,d0
    bra SizeRsrc::GiveLong
.endproc
