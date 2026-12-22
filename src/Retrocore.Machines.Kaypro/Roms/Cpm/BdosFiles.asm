; retrocore: style=strict
;; CP/M 2.2's BDOS: opening, making and closing files, and reading and writing their records
;;
;; An open file is its FCB: the BDOS keeps nothing about it anywhere else. Opening copies the directory entry of one
;; extent into the FCB; reading and writing use the FCB's disk map, and move to the next extent when the record passes
;; the end of this one (<OpenNextExtent>). A write changes only the FCB, so the directory learns of new blocks when the
;; file is closed or moves to another extent.

;; Opens the extent the FCB names.
;; Out: ReturnValue = the entry's place in its record, 0 to 3, or <NOT_FOUND>, in the low byte
;; Also: open (DRICPM22)
.proc OpenFile
    ld c,ENTRY_KEY_SIZE
    call SearchFirst
    call IsNoEntry
    ret z
    ; Falls into OpenEntry.
.endproc

;; Copies the current directory entry to the FCB, except for the extent, and works out the extent's record count.
;;
;; An entry may hold several extents, and its extent and record count are the last one's. An FCB for an earlier extent
;; has a full one, and an FCB for a later one an empty one.
;; Also: opencopy (DRICPM22)
.proc OpenEntry
    call GetExtentAddress
    ld a,[hl]
    push af
    push hl
    call GetEntryAddress
    ex de,hl
    ld hl,[Parameter]
    ld c,ENTRY_SIZE
    push de
    call CopyBytes
    call MarkUnchanged

    ; Put the FCB's own extent back, and compare it with the entry's, C. B is the entry's record count.
    pop de
    ld hl,FileControlBlock::EXTENT
    add hl,de
    ld c,[hl]
    ld hl,FileControlBlock::RECORD_COUNT
    add hl,de
    ld b,[hl]
    pop hl
    pop af
    ld [hl],a
    ld a,c
    cp [hl]
    ld a,b
    jp z,SetCount
    ld a,0
    jp c,SetCount
    ld a,LAST_RECORD + 1

    ;; Also: openrcnt (DRICPM22)
    SetCount:
    ld hl,[Parameter]
    ld de,FileControlBlock::RECORD_COUNT
    add hl,de
    ld [hl],a
    ret
.endproc

;; Copies a word to another that is 0. DE and HL come back as they were.
;; In: HL = the word that may be 0, DE = the other
;; Keeps: BC
;; Also: mergezero (DRICPM22)
.proc FillZeroWord
    ld a,[hl]
    inc hl
    or [hl]
    dec hl
    ret nz
    ld a,[de]
    ld [hl],a
    inc de
    inc hl
    ld a,[de]
    ld [hl],a
    dec de
    dec hl
    ret
.endproc

;; Closes the file: writes the FCB's disk map and record count to its directory entry, unless nothing was written or the
;; drive is read-only.
;;
;; The two maps are merged, as the entry may have gained blocks through another FCB; a block that differs is an error.
;; Out: ReturnValue = the entry's place in its record, 0 to 3, 0 when there was nothing to write, or <NOT_FOUND>, in the
;;      low byte
;; Also: close (DRICPM22)
.proc CloseFile
    xor a
    ld [ReturnValue],a
    ld [EntryNumber],a
    ld [EntryNumber + 1],a
    call IsReadOnly
    ret nz
    call GetModule
    and UNCHANGED_FLAG
    ret nz
    ld c,ENTRY_KEY_SIZE
    call SearchFirst
    call IsNoEntry
    ret z

    ; HL = the FCB's map, DE = the entry's, C = its bytes.
    ld bc,FileControlBlock::DISK_MAP
    call GetEntryAddress
    add hl,bc
    ex de,hl
    ld hl,[Parameter]
    add hl,bc
    ld c,ENTRY_SIZE - FileControlBlock::DISK_MAP

    ;; Also: merge0 (DRICPM22)
    MergeNext:
    ld a,[ByteBlocks]
    or a
    jp z,MergeWord

    ; A block one map has and the other hasn't goes in both.
    ld a,[hl]
    or a
    ld a,[de]
    jp nz,FcbHasBlock
    ld [hl],a

    ;; Also: fcbnzero (DRICPM22)
    FcbHasBlock:
    or a
    jp nz,EntryHasBlock
    ld a,[hl]
    ld [de],a

    ;; Also: buffnzero (DRICPM22)
    EntryHasBlock:
    cp [hl]
    jp nz,Differs
    jp Merged

    ;; Also: merged (DRICPM22)
    MergeWord:
    call FillZeroWord
    ex de,hl
    call FillZeroWord
    ex de,hl
    ld a,[de]
    cp [hl]
    jp nz,Differs
    inc de
    inc hl
    ld a,[de]
    cp [hl]
    jp nz,Differs
    dec c

    ;; Also: dmset (DRICPM22)
    Merged:
    inc de
    inc hl
    dec c
    jp nz,MergeNext

    ; Unless the entry has a later extent, it takes the FCB's extent and record count.
    ld bc,-(ENTRY_SIZE - FileControlBlock::EXTENT) & $FFFF
    add hl,bc
    ex de,hl
    add hl,bc
    ld a,[de]
    cp [hl]
    jp c,Write
    ld [hl],a
    ld bc,FileControlBlock::RECORD_COUNT - FileControlBlock::EXTENT
    add hl,bc
    ex de,hl
    add hl,bc
    ld a,[hl]
    ld [de],a

    ;; Also: endmerge (DRICPM22)
    Write:
    ld a,SET
    ld [EntryWritten],a
    jp WriteEntry

    ;; The search left the entry's place, 0 to 3. This makes it <NOT_FOUND> only for the first.
    ;; Also: mergerr (DRICPM22)
    Differs:
    ld hl,ReturnValue
    dec [hl]
    ret
.endproc

;; Makes a directory entry for the FCB, and opens it.
;; Out: ReturnValue = the entry's place in its record, 0 to 3, or <NOT_FOUND> when the directory is full, in the low
;;      byte
;; Also: make (DRICPM22)
.proc MakeEntry
    call CheckDriveWritable

    ; Find a free entry.
    ld hl,[Parameter]
    push hl
    ld hl,EmptyFcb
    ld [Parameter],hl
    ld c,1
    call SearchFirst
    call IsNoEntry
    pop hl
    ld [Parameter],hl
    ret z

    ; Clear the FCB's record count and disk map.
    ex de,hl
    ld hl,FileControlBlock::RECORD_COUNT
    add hl,de
    ld c,ENTRY_SIZE - FileControlBlock::RECORD_COUNT
    xor a

    ;; Also: make0 (DRICPM22)
    ClearNext:
    ld [hl],a
    inc hl
    dec c
    jp nz,ClearNext
    ld hl,FileControlBlock::RESERVED
    add hl,de
    ld [hl],a
    call ExtendDirectory
    call WriteEntryFromFcb
    jp MarkUnchanged
.endproc

;; Moves a file to its next extent: closes this one, and opens the next, or makes it when the file is being written.
;; Out: ReturnValue = 0 when it is open, else nonzero, in the low byte
;; Also: openreel (DRICPM22)
.proc OpenNextExtent
    xor a
    ld [EntryWritten],a
    call CloseFile
    call IsNoEntry
    ret z

    ; Go to the next extent number, which may be in the next module.
    ld hl,[Parameter]
    ld bc,FileControlBlock::EXTENT
    add hl,bc
    ld a,[hl]
    inc a
    and EXTENT_LIMIT
    ld [hl],a
    jp z,NextModule

    ; When this entry holds the extent too, and has just been written, there is no need to look for it.
    ld b,a
    ld a,[ExtentMask]
    and b
    ld hl,EntryWritten
    and [hl]
    jp z,FindExtent
    jp Open

    ;; Also: openmod (DRICPM22)
    NextModule:
    ld bc,FileControlBlock::MODULE - FileControlBlock::EXTENT
    add hl,bc
    inc [hl]
    ld a,[hl]
    and MODULE_LIMIT
    jp z,Fail

    ;; Also: openreel0 (DRICPM22)
    FindExtent:
    ld c,ENTRY_KEY_SIZE
    call SearchFirst
    call IsNoEntry
    jp nz,Open

    ; There is no such extent. That is the end for a read.
    ld a,[Reading]
    inc a
    jp z,Fail
    call MakeEntry
    call IsNoEntry
    jp z,Fail
    jp Opened

    ;; Also: openreel1 (DRICPM22)
    Open:
    call OpenEntry

    ;; Also: openreel2 (DRICPM22)
    Opened:
    call LoadFcb
    xor a
    jp ReturnA

    ;; Also: openrerr (DRICPM22)
    Fail:
    call ReturnOne
    jp MarkUnchanged                ; the FCB names an extent that isn't there, so nothing may close it
.endproc

;; Reads the file's next record to the program's address.
;; Out: ReturnValue = 0 if it was, or 1 at the file's end, in the low byte
;; Also: seqdiskread (DRICPM22)
.proc ReadNextRecord
    ld a,ACCESS_SEQUENTIAL
    ld [AccessMode],a
    ; Falls into ReadFileRecord.
.endproc

;; Reads the FCB's current record to the program's address.
;; Out: ReturnValue = 0 if it was, or 1 for a record that isn't there, in the low byte
;; Also: diskread (DRICPM22)
.proc ReadFileRecord
    ld a,SET
    ld [Reading],a
    call LoadFcb
    ld a,[CurrentRecord]
    ld hl,RecordCount
    cp [hl]
    jp c,InExtent

    ; Past the last record: only a full extent has another after it.
    cp LAST_RECORD + 1
    jp nz,NoRecord
    call OpenNextExtent
    xor a
    ld [CurrentRecord],a
    ld a,[ReturnValue]
    or a
    jp nz,NoRecord

    ;; Also: recordok (DRICPM22)
    InExtent:
    call FindBlock
    call HasBlock
    jp z,NoRecord
    call FindRecord
    call SeekRecord
    call ReadRecord
    jp StoreFcb

    ;; Also: diskeof (DRICPM22)
    NoRecord:
    jp ReturnOne
.endproc

;; Writes the file's next record from the program's address.
;; Out: ReturnValue = 0 if it was, 1 when the extent is full and there was no room for another, or 2 when the disk is
;;      full, in the low byte
;; Also: seqdiskwrite (DRICPM22)
.proc WriteNextRecord
    ld a,ACCESS_SEQUENTIAL
    ld [AccessMode],a
    ; Falls into WriteFileRecord.
.endproc

;; Writes the FCB's current record from the program's address, taking a block for it when it is the first in one.
;; Out: ReturnValue = 0 if it was, 1 when the extent is full, or 2 when the disk is, in the low byte
;; Also: diskwrite (DRICPM22)
.proc WriteFileRecord
    ;; What the function returns when there is no free block.
    DISK_FULL = 2

    ld a,0
    ld [Reading],a
    call CheckDriveWritable
    ld hl,[Parameter]
    call CheckFileWritable
    call LoadFcb
    ld a,[CurrentRecord]
    cp LAST_RECORD + 1
    jp nc,ReturnOne

    ;; Also: diskwr0 (DRICPM22)
    FindPlace:
    call FindBlock
    call HasBlock
    ld c,WRITE_NORMAL
    jp nz,Write

    ; Take a block, near the one before it in the map if there is one.
    call GetMapIndex
    ld [MapIndex],a
    ld bc,0
    or a
    jp z,TakeBlock
    ld c,a
    dec bc
    call GetMapEntry
    ld b,h
    ld c,l

    ;; Also: nopblock (DRICPM22)
    TakeBlock:
    call TakeFreeBlock
    ld a,l
    or h
    jp nz,GotBlock
    ld a,DISK_FULL
    jp ReturnA

    ;; Put it in the map.
    ;; Also: blockok (DRICPM22)
    GotBlock:
    ld [DiskRecord],hl
    ex de,hl
    ld hl,[Parameter]
    ld bc,FileControlBlock::DISK_MAP
    add hl,bc
    ld a,[ByteBlocks]
    or a
    ld a,[MapIndex]
    jp z,StoreWord
    call AddToHl
    ld [hl],e
    jp NewBlock

    ;; Also: allocwd (DRICPM22)
    StoreWord:
    ld c,a
    ld b,0
    add hl,bc
    add hl,bc
    ld [hl],e
    inc hl
    ld [hl],d

    ;; Also: diskwru (DRICPM22)
    NewBlock:
    ld c,WRITE_NEW_BLOCK

    ;; Write the record. C says how to the BIOS.
    ;; Also: diskwr1 (DRICPM22)
    Write:
    ld a,[ReturnValue]
    or a
    ret nz
    push bc
    call FindRecord

    ; Function 40 fills a new block with zeros first.
    ld a,[AccessMode]
    dec a
    dec a
    jp nz,WriteIt
    pop bc
    push bc
    ld a,c
    dec a
    dec a
    jp nz,WriteIt

    ; Clear the directory buffer, whose record is the entry's no more, and write it to each of the block's records.
    push hl
    ld hl,[DirectoryBuffer]
    ld d,a

    ;; Also: fill0 (DRICPM22)
    ClearNext:
    ld [hl],a
    inc hl
    inc d
    jp p,ClearNext
    call UseDirectoryBuffer
    ld hl,[BlockRecord]
    ld c,WRITE_NEW_BLOCK

    ;; Also: fill1 (DRICPM22)
    FillNext:
    ld [DiskRecord],hl
    push bc
    call SeekRecord
    pop bc
    call WriteRecord
    ld hl,[DiskRecord]
    ld c,WRITE_NORMAL
    ld a,[BlockMask]
    ld b,a
    and l
    cp b
    inc hl
    jp nz,FillNext
    pop hl
    ld [DiskRecord],hl
    call UseRecordAddress

    ;; Also: diskwr11 (DRICPM22)
    WriteIt:
    call SeekRecord
    pop bc
    push bc
    call WriteRecord
    pop bc

    ; A record past the extent's last makes it longer.
    ld a,[CurrentRecord]
    ld hl,RecordCount
    cp [hl]
    jp c,CheckUpdate
    ld [hl],a
    inc [hl]
    ld c,WRITE_NEW_BLOCK            ; the entry needs an update, as for a new block

    ;; Mark the FCB as changed, so that closing it writes its entry.
    ;;
    ;; Digital Research's source does this only for a new block or a longer extent: it has `dec c`, `dec c` and
    ;; `jp nz,Unchanged` here. On the Kaypro's disk those five bytes are two NOPs and an instruction that loads HL with
    ;; the CCP's address, which nothing uses, so every write marks the FCB. The three bytes of the jump, whose address
    ;; the system's relocator had to adjust, were probably patched to `ld hl,0` and relocated as the jump would be.
    ;; Also: diskwr2 (DRICPM22)
    CheckUpdate:
    nop
    nop
    ld hl,CCP_BASE
    push af
    call GetModule
    and ~UNCHANGED_FLAG & $FF
    ld [hl],a
    pop af

    ;; After an extent's last record, a sequential write opens the next one, ready for the next record.
    ;; Also: noupdate (DRICPM22)
    Unchanged:
    cp LAST_RECORD
    jp nz,Finish
    ld a,[AccessMode]
    cp ACCESS_SEQUENTIAL
    jp nz,Finish
    call StoreFcb
    call OpenNextExtent
    ld hl,ReturnValue
    ld a,[hl]
    or a
    jp nz,NoSpace
    dec a
    ld [CurrentRecord],a            ; $FF, which StoreFcb makes 0

    ;; Without another extent this write still worked. The next one fails, as the record stays past the last.
    ;; Also: nospace (DRICPM22)
    NoSpace:
    ld [hl],0

    ;; Also: diskwr3 (DRICPM22)
    Finish:
    jp StoreFcb
.endproc

;; Opens the extent of the FCB's random record, and makes that record the current one.
;; In: C = <SET> for a read, 0 for a write
;; Out: zero = set when it is open, ReturnValue = 0, or the reason when it isn't, in the low byte: 3 when the extent
;;      before couldn't be closed, 4 for a read of an extent that isn't there, 5 when the directory is full, and 6 for
;;      a record past the largest file
;; Also: rseek (DRICPM22)
.proc SeekRandomRecord
    xor a
    ld [AccessMode],a               ; ACCESS_RANDOM
    ; Falls into SeekRandom.
.endproc

;; Does the work of <SeekRandomRecord>, for any <AccessMode>.
;;
;; The random record's low 7 bits are the record in the extent, the next 5 the extent, and the next 4 the module.
;; In: C = <SET> for a read, 0 for a write
;; Out: zero = set when it is open, ReturnValue = the reason when it isn't
;; Also: rseek1 (DRICPM22)
.proc SeekRandom
    ;; An extent couldn't be closed.
    CANNOT_CLOSE = 3

    ;; There is no such extent to read.
    NO_EXTENT = 4

    ;; The directory has no room for another extent.
    DIRECTORY_FULL = 5

    ;; The record is past the largest file, 65,536 records.
    RECORD_TOO_HIGH = 6

    ;; A module that matches no file's, for an FCB that isn't good for anything until its next seek.
    BAD_MODULE = $C0

    push bc

    ; C = the extent, B = the module, A = the record in the extent.
    ld hl,[Parameter]
    ex de,hl
    ld hl,FileControlBlock::RANDOM_RECORD
    add hl,de
    ld a,[hl]
    and LAST_RECORD
    push af
    ld a,[hl]
    rla
    inc hl
    ld a,[hl]
    rla
    and EXTENT_LIMIT
    ld c,a
    ld a,[hl]
    rra
    rra
    rra
    rra
    and MODULE_LIMIT
    ld b,a
    pop af
    inc hl
    ld l,[hl]
    inc l
    dec l
    ld l,RECORD_TOO_HIGH
    jp nz,Fail
    ld hl,FileControlBlock::CURRENT_RECORD
    add hl,de
    ld [hl],a

    ; Is it the extent the FCB has?
    ld hl,FileControlBlock::EXTENT
    add hl,de
    ld a,c
    sub [hl]
    jp nz,ChangeExtent
    ld hl,FileControlBlock::MODULE
    add hl,de
    ld a,b
    sub [hl]
    and ~UNCHANGED_FLAG & $FF
    jp z,Opened

    ;; Close it, and open the other.
    ;; Also: ranclose (DRICPM22)
    ChangeExtent:
    push bc
    push de
    call CloseFile
    pop de
    pop bc
    ld l,CANNOT_CLOSE
    ld a,[ReturnValue]
    inc a
    jp z,Bad
    ld hl,FileControlBlock::EXTENT
    add hl,de
    ld [hl],c
    ld hl,FileControlBlock::MODULE
    add hl,de
    ld [hl],b
    call OpenFile
    ld a,[ReturnValue]
    inc a
    jp nz,Opened

    ; It isn't there. A write makes it.
    pop bc
    push bc
    ld l,NO_EXTENT
    inc c
    jp z,Bad
    call MakeEntry
    ld l,DIRECTORY_FULL
    ld a,[ReturnValue]
    inc a
    jp z,Bad

    ;; Also: seekok (DRICPM22)
    Opened:
    pop bc
    xor a
    jp ReturnA

    ;; The FCB's disk map isn't the extent's any more.
    ;; Also: badseek (DRICPM22)
    Bad:
    push hl
    call GetModule
    ld [hl],BAD_MODULE
    pop hl

    ;; Also: seekerr (DRICPM22)
    Fail:
    pop bc
    ld a,l
    ld [ReturnValue],a
    jp MarkUnchanged
.endproc

;; Reads the FCB's random record.
;; Out: ReturnValue = 0, 1 for a record never written, or what <SeekRandomRecord> gives, in the low byte
;; Also: randiskread (DRICPM22)
.proc ReadRandomRecord
    ld c,SET
    call SeekRandomRecord
    call z,ReadFileRecord
    ret
.endproc

;; Writes the FCB's random record.
;; Out: ReturnValue = 0, 2 when the disk is full, or what <SeekRandomRecord> gives, in the low byte
;; Also: randiskwrite (DRICPM22)
.proc WriteRandomRecord
    ld c,0
    call SeekRandomRecord
    call z,WriteFileRecord
    ret
.endproc

;; Works out a random record from an FCB's or an entry's module, extent and record.
;; In: HL = the FCB or entry, DE = where the record or record count is in it
;; Out: A = 1 for record 65,536, which is a full file's end, else 0, BC = the record, DE = the FCB or entry
;; Also: computerr (DRICPM22)
.proc ComputeRandomRecord
    ex de,hl
    add hl,de
    ld c,[hl]
    ld b,0

    ; Add the extent, times 128.
    ld hl,FileControlBlock::EXTENT
    add hl,de
    ld a,[hl]
    rrca
    and $80
    add a,c
    ld c,a
    ld a,0
    adc a,b
    ld b,a
    ld a,[hl]
    rrca
    and $0F
    add a,b
    ld b,a

    ; Add the module, times 4096. Either addition may carry.
    ld hl,FileControlBlock::MODULE
    add hl,de
    ld a,[hl]
    add a,a
    add a,a
    add a,a
    add a,a
    push af
    add a,b
    ld b,a
    push af
    pop hl
    ld a,l
    pop hl
    or l
    and 1                           ; the carry flag's bit in F
    ret
.endproc

;; Works out a file's size: sets the FCB's random record to the one after the highest in any of the file's entries.
;; Also: getfilesize (DRICPM22)
.proc ComputeFileSize
    ld c,FileControlBlock::EXTENT
    call SearchFirst

    ; Start at 0. D is 0, the high byte of the offset.
    ld hl,[Parameter]
    ld de,FileControlBlock::RANDOM_RECORD
    add hl,de
    push hl
    ld [hl],d
    inc hl
    ld [hl],d
    inc hl
    ld [hl],d

    ;; Also: getsize (DRICPM22)
    CheckEntry:
    call IsNoEntry
    jp z,Finish
    call GetEntryAddress
    ld de,FileControlBlock::RECORD_COUNT
    call ComputeRandomRecord
    pop hl
    push hl
    ld e,a
    ld a,c
    sub [hl]
    inc hl
    ld a,b
    sbc a,[hl]
    inc hl
    ld a,e
    sbc a,[hl]
    jp c,Next
    ld [hl],e
    dec hl
    ld [hl],b
    dec hl
    ld [hl],c

    ;; Also: getnextsize (DRICPM22)
    Next:
    call SearchNext
    jp CheckEntry

    ;; Also: setsize (DRICPM22)
    Finish:
    pop hl
    ret
.endproc

;; Function 36, <BdosFunction::SET_RANDOM_RECORD>: sets the FCB's random record to the one its next sequential read or
;; write is of.
;; Also: setrandom (DRICPM22), func36 (DRICPM22)
.proc SetRandomRecord
    ld hl,[Parameter]
    ld de,FileControlBlock::CURRENT_RECORD
    call ComputeRandomRecord
    ld hl,FileControlBlock::RANDOM_RECORD
    add hl,de
    ld [hl],c
    inc hl
    ld [hl],b
    inc hl
    ld [hl],a
    ret
.endproc

;; Selects <SelectedDrive>, and logs it in if it isn't.
;; Also: select (DRICPM22)
.proc SelectAndLogIn
    ld hl,[LoggedInDrives]
    ld a,[SelectedDrive]
    ld c,a
    call ShiftRight
    push hl
    ex de,hl                        ; bit 0 of E tells the BIOS whether it is logged in
    call SelectBiosDrive
    pop hl
    call z,ReportSelectError
    ld a,l
    rra
    ret c
    ld hl,[LoggedInDrives]
    ld c,l
    ld b,h
    call SetDriveBit
    ld [LoggedInDrives],hl
    jp LogInDrive
.endproc

;; Function 14, <BdosFunction::SELECT_DISK>: makes a drive the current one, if it isn't.
;; In: ParameterLow = the drive, 0 for A:
;; Out: ReturnValue = $FF in its low byte when this logs the drive in and the user has a file on it whose name starts
;;      with a dollar sign (<LogInDrive>)
;; Also: curselect (DRICPM22), func14 (DRICPM22)
.proc SelectDiskFunction
    ld a,[ParameterLow]
    ld hl,SelectedDrive
    cp [hl]
    ret z
    ld [hl],a
    jp SelectAndLogIn
.endproc

;; Selects the drive the FCB names, for the functions that work on files, and puts the user number in the FCB's place
;; for it, as the directory's entries have it. <EndCall> puts both back.
;;
;; If this logs a drive in and the user has a file on it whose name starts with a dollar sign, <ReturnValue> is $FF from
;; here on. The functions that open, search or seek set it again, but a sequential read within an extent then returns
;; $FF though it read the record, and such a write returns it without writing.
;; Also: reselect (DRICPM22)
.proc SelectFcbDrive
    ;; The bits of an FCB's drive byte that are the drive.
    DRIVE_MASK = $1F

    ;; One more than the highest drive an FCB can name. Of an FCB's 0, for the current drive, less one makes $FF.
    DRIVE_LIMIT = 30

    ld a,SET
    ld [DriveReselected],a
    ld hl,[Parameter]
    ld a,[hl]
    and DRIVE_MASK
    dec a
    ld [ParameterLow],a
    cp DRIVE_LIMIT
    jp nc,SetUser
    ld a,[SelectedDrive]
    ld [DriveBefore],a
    ld a,[hl]
    ld [FcbDrive],a
    and ~DRIVE_MASK & $FF
    ld [hl],a
    call SelectDiskFunction

    ;; Also: noselect (DRICPM22)
    SetUser:
    ld a,[UserNumber]
    ld hl,[Parameter]
    or [hl]
    ld [hl],a
    ret
.endproc
