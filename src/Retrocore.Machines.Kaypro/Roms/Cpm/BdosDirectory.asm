; retrocore: style=strict
;; CP/M 2.2's BDOS: the directory, the allocation bits, and searching for, renaming and deleting files
;;
;; The directory is the disk's first blocks: a list of 32-byte entries, four to a record, laid out as the first 32 bytes
;; of a <FileControlBlock>. Nothing on the disk says which blocks are free. The BDOS works that out from the entries'
;; disk maps when it logs a drive in, and keeps it in the drive's allocation bits.
;;
;; The current entry is <EntryNumber>, whose record is in <DirectoryBuffer>, with the entry at <EntryOffset>.

;; Writes the directory record in the buffer back to the disk, and keeps its new checksum.
;; Also: wrdir (DRICPM22)
.proc WriteDirectoryRecord
    call StoreChecksum
    call UseDirectoryBuffer
    ld c,WRITE_DIRECTORY
    call WriteRecord
    jp UseRecordAddress
.endproc

;; Reads a directory record into the buffer.
;; Also: rddir (DRICPM22)
.proc ReadDirectoryRecord
    call UseDirectoryBuffer
    call ReadRecord
    ; Falls into UseRecordAddress.
.endproc

;; Has the BIOS move the next record to or from the program's address.
;; Also: setdata (DRICPM22)
.proc UseRecordAddress
    ld hl,RecordAddress
    jp SetBiosAddress
.endproc

;; Has the BIOS move the next record to or from the directory buffer.
;; Also: setdir (DRICPM22)
.proc UseDirectoryBuffer
    ld hl,DirectoryBuffer
    ; Falls into SetBiosAddress.
.endproc

;; Gives the BIOS the address for the next record.
;; In: HL = the address of the word that holds it
;; Also: setdma (DRICPM22)
.proc SetBiosAddress
    ld c,[hl]
    inc hl
    ld b,[hl]
    jp BiosSetDma
.endproc

;; Copies the directory record in the buffer to the program's address, for the functions that search.
;; Also: dirtouser (DRICPM22)
.proc CopyDirectoryToUser
    ld hl,[DirectoryBuffer]
    ex de,hl
    ld hl,[RecordAddress]
    ld c,RECORD_SIZE
    jp CopyBytes
.endproc

;; Tells whether a search has come to the directory's end.
;; Out: zero = set when there is no current entry
;; Keeps: BC, DE
;; Also: endofdir (DRICPM22)
.proc IsNoEntry
    ld hl,EntryNumber
    ld a,[hl]
    inc hl
    cp [hl]
    ret nz
    inc a                           ; both bytes are the same, so $FF makes NO_ENTRY
    ret
.endproc

;; Leaves no current entry. The next is then the directory's first.
;; Keeps: A, BC, DE
;; Also: setenddir (DRICPM22)
.proc SetNoEntry
    ld hl,NO_ENTRY
    ld [EntryNumber],hl
    ret
.endproc

;; Goes to the next directory entry, reading its record when it is the record's first.
;; In: C = 0 to compare the record's checksum, <SET> to keep it
;; Out: EntryNumber = the entry, or <NO_ENTRY> after the last, EntryOffset = its offset in the buffer
;; Also: readdir (DRICPM22)
.proc NextEntry
    ld hl,[LastEntry]
    ex de,hl
    ld hl,[EntryNumber]
    inc hl
    ld [EntryNumber],hl
    call SubtractFromDe
    jp nc,InDirectory
    jp SetNoEntry

    ;; Also: readdir0 (DRICPM22)
    InDirectory:
    ld a,[EntryNumber]
    and ENTRY_MASK
    ld b,ENTRY_SIZE_SHIFT

    ;; Also: readdir1 (DRICPM22)
    ShiftOffset:
    add a,a
    dec b
    jp nz,ShiftOffset
    ld [EntryOffset],a
    or a
    ret nz
    push bc
    call SeekDirectory
    call ReadDirectoryRecord
    pop bc
    jp CheckChecksum
.endproc

;; Gets a block's allocation bit.
;; In: BC = the block
;; Out: A = the byte that holds the bit, turned so that the bit is bit 0, HL = the byte's address, D = how far to turn
;;      it back, for <StoreAllocationByte>
;; Also: getallocbit (DRICPM22)
.proc GetAllocationBit
    ; Turning left one more than the block's low three bits brings bit 7 to bit 0 for the first block of a byte.
    ld a,c
    and 7
    inc a
    ld e,a
    ld d,a

    ; The byte is the block over 8.
    ld a,c
    rrca
    rrca
    rrca
    and $1F
    ld c,a
    ld a,b
    add a,a
    add a,a
    add a,a
    add a,a
    add a,a
    or c
    ld c,a
    ld a,b
    rrca
    rrca
    rrca
    and $1F
    ld b,a
    ld hl,[AllocationVector]
    add hl,bc
    ld a,[hl]

    ;; Also: rotl (DRICPM22)
    Turn:
    rlca
    dec e
    jp nz,Turn
    ret
.endproc

;; Sets a block's allocation bit to 0 or 1.
;; In: BC = the block, E = the bit
;; Also: setallocbit (DRICPM22)
.proc SetAllocationBit
    push de
    call GetAllocationBit
    and $FE
    pop bc
    or c
    ; Falls into StoreAllocationByte.
.endproc

;; Turns an allocation byte back and stores it.
;; In: A = the byte, HL = its address, D = how far to turn it, as <GetAllocationBit> left them
;; Also: rotr (DRICPM22)
.proc StoreAllocationByte
    rrca
    dec d
    jp nz,StoreAllocationByte
    ld [hl],a
    ret
.endproc

;; Marks every block of the current directory entry as used or free.
;; In: C = 1 for used, 0 for free
;; Also: scandm (DRICPM22)
.proc MarkEntryBlocks
    call GetEntryAddress
    ld de,FileControlBlock::DISK_MAP
    add hl,de
    push bc
    ld c,ENTRY_SIZE - FileControlBlock::DISK_MAP + 1

    ;; C counts the map's bytes, and the bit waits on the stack.
    ;; Also: scandm0 (DRICPM22)
    NextBlock:
    pop de
    dec c
    ret z
    push de
    ld a,[ByteBlocks]
    or a
    jp z,Word
    push bc
    push hl
    ld c,[hl]
    ld b,0
    jp Mark

    ;; Also: scandm1 (DRICPM22)
    Word:
    dec c
    push bc
    ld c,[hl]
    inc hl
    ld b,[hl]
    push hl

    ;; Mark block BC, unless it is 0 or past the disk's last.
    ;; Also: scandm2 (DRICPM22)
    Mark:
    ld a,c
    or b
    jp z,Marked
    ld hl,[LastBlock]
    ld a,l
    sub c
    ld a,h
    sbc a,b
    call nc,SetAllocationBit

    ;; Also: scanm3 (DRICPM22)
    Marked:
    pop hl
    inc hl
    pop bc
    jp NextBlock
.endproc

;; Logs the current drive in: works out from its directory which blocks are in use, where the entries in use end, and
;; the records' checksums.
;; Out: ReturnValue = $FF in its low byte when the user has a file whose name starts with a dollar sign, which tells the
;;      CCP to look for SUBMIT's
;; Also: initialize (DRICPM22)
.proc LogInDrive
    ; Clear the allocation bits.
    ld hl,[LastBlock]
    ld c,3
    call ShiftRight
    inc hl
    ld b,h
    ld c,l
    ld hl,[AllocationVector]

    ;; Also: initial0 (DRICPM22)
    ClearNext:
    ld [hl],0
    inc hl
    dec bc
    ld a,b
    or c
    jp nz,ClearNext

    ; The directory's own blocks are in use.
    ld hl,[DirectoryBlocks]
    ex de,hl
    ld hl,[AllocationVector]
    ld [hl],e
    inc hl
    ld [hl],d
    call MoveToTrackZero

    ; Start with a small directory, which grows as entries are found.
    ld hl,[DirectoryEndPointer]
    ld [hl],ENTRIES_PER_RECORD - 1
    inc hl
    ld [hl],0
    call SetNoEntry

    ;; Go through the whole directory.
    ;; Also: initial2 (DRICPM22)
    CheckNext:
    ld c,SET
    call NextEntry
    call IsNoEntry
    ret z
    call GetEntryAddress
    ld a,EMPTY_ENTRY
    cp [hl]
    jp z,CheckNext

    ; Look for the user's file with a dollar sign.
    ld a,[UserNumber]
    cp [hl]
    jp nz,MarkUsed
    inc hl
    ld a,[hl]
    sub '$'
    jp nz,MarkUsed
    dec a
    ld [ReturnValue],a

    ;; Also: pdollar (DRICPM22)
    MarkUsed:
    ld c,1
    call MarkEntryBlocks
    call ExtendDirectory
    jp CheckNext
.endproc

;; Has the function return whether any file matched, once it has worked on them all.
;; Also: copydirloc (DRICPM22)
.proc ReturnAnyFound
    ld a,[AnyFound]
    jp ReturnA
.endproc

;; Compares two extents, to tell whether the same directory entry holds both.
;; In: A = one extent, C = the other
;; Out: zero = set when one entry holds both
;; Keeps: BC, DE, HL
;; Also: compext (DRICPM22)
.proc CompareExtents
    push bc
    push af
    ld a,[ExtentMask]
    cpl
    ld b,a
    ld a,c
    and b
    ld c,a
    pop af
    and b
    sub c
    and EXTENT_LIMIT
    pop bc
    ret
.endproc

;; Finds the first directory entry that matches the FCB, and goes on as <SearchNext> does.
;; In: C = how many of the entry's bytes to compare, Parameter = the FCB
;; Out: AnyFound = 0 when an entry matched, else <NOT_FOUND>, with the rest as <SearchNext> gives it
;; Also: search (DRICPM22)
.proc SearchFirst
    ld a,NOT_FOUND
    ld [AnyFound],a
    ld hl,MatchLength
    ld [hl],c
    ld hl,[Parameter]
    ld [MatchFcb],hl
    call SetNoEntry
    call MoveToTrackZero
    ; Falls into SearchNext.
.endproc

;; Finds the next directory entry that matches <MatchFcb>.
;;
;; A question mark in the FCB matches anything. The high bits of the characters, the attributes, aren't compared, nor is
;; the reserved byte, and the extent only has to be one that the entry holds.
;; Out: EntryNumber = the entry, or <NO_ENTRY>, ReturnValue = its place in the record, 0 to 3, or <NOT_FOUND>, in the
;;      low byte
;; Also: searchn (DRICPM22)
.proc SearchNext
    ld c,0
    call NextEntry
    call IsNoEntry
    jp z,NoMore

    ; Stop at the end of the entries in use, unless the search is for a free one.
    ld hl,[MatchFcb]
    ex de,hl
    ld a,[de]
    cp EMPTY_ENTRY
    jp z,Compare
    push de
    call CompareWithEnd
    pop de
    jp nc,NoMore

    ;; Compare C bytes. B counts them.
    ;; Also: searchnext (DRICPM22)
    Compare:
    call GetEntryAddress
    ld a,[MatchLength]
    ld c,a
    ld b,0

    ;; Also: searchloop (DRICPM22)
    NextByte:
    ld a,c
    or a
    jp z,Found
    ld a,[de]
    cp '?'
    jp z,Same
    ld a,b
    cp FileControlBlock::RESERVED
    jp z,Same
    cp FileControlBlock::EXTENT
    ld a,[de]
    jp z,Extent
    sub [hl]
    and $7F
    jp nz,SearchNext
    jp Same

    ;; Also: searchext (DRICPM22)
    Extent:
    push bc
    ld c,[hl]
    call CompareExtents
    pop bc
    jp nz,SearchNext

    ;; Also: searchok (DRICPM22)
    Same:
    inc de
    inc hl
    inc b
    dec c
    jp NextByte

    ;; Also: endsearch (DRICPM22)
    Found:
    ld a,[EntryNumber]
    and ENTRY_MASK
    ld [ReturnValue],a
    ld hl,AnyFound
    ld a,[hl]
    rla
    ret nc
    xor a
    ld [hl],a
    ret

    ;; Also: searchfin (DRICPM22)
    NoMore:
    call SetNoEntry
    ld a,NOT_FOUND
    jp ReturnA
.endproc

;; Deletes every file that matches the FCB, by writing <EMPTY_ENTRY> over the user number of each entry, and frees its
;; blocks.
;; Also: delete (DRICPM22)
.proc DeleteFiles
    call CheckDriveWritable
    ld c,FileControlBlock::EXTENT
    call SearchFirst

    ;; Also: delete0 (DRICPM22)
    DeleteNext:
    call IsNoEntry
    ret z
    call CheckEntryWritable
    call GetEntryAddress
    ld [hl],EMPTY_ENTRY
    ld c,0
    call MarkEntryBlocks
    call WriteDirectoryRecord
    call SearchNext
    jp DeleteNext
.endproc

;; Takes the free block nearest another, looking below it and above it by turns.
;; In: BC = the block to start from: the one before it in the file's map, or 0
;; Out: HL = the block, now marked as used, or 0 when the disk is full
;; Also: getblock (DRICPM22)
.proc TakeFreeBlock
    ld d,b
    ld e,c

    ;; BC goes down, and DE up.
    ;; Also: lefttst (DRICPM22)
    TryBelow:
    ld a,c
    or b
    jp z,TryAbove
    dec bc
    push de
    push bc
    call GetAllocationBit
    rra
    jp nc,Take
    pop bc
    pop de

    ;; Also: righttst (DRICPM22)
    TryAbove:
    ld hl,[LastBlock]
    ld a,e
    sub l
    ld a,d
    sbc a,h
    jp nc,AtEnd
    inc de
    push bc
    push de
    ld b,d
    ld c,e
    call GetAllocationBit
    rra
    jp nc,Take
    pop de
    pop bc
    jp TryBelow

    ;; Turn the byte back from the test, with the bit set.
    ;; Also: retblock (DRICPM22)
    Take:
    rla
    inc a
    call StoreAllocationByte
    pop hl                          ; the block
    pop de
    ret

    ;; There are no more above. Go on below, if there are any there.
    ;; Also: retblock0 (DRICPM22)
    AtEnd:
    ld a,c
    or b
    jp nz,TryBelow
    ld hl,0
    ret
.endproc

;; Copies the FCB to the current directory entry, and writes it.
;; Also: copyfcb (DRICPM22)
.proc WriteEntryFromFcb
    ld c,0
    ld e,ENTRY_SIZE
    ; Falls into CopyToEntry.
.endproc

;; Copies part of the FCB to the start of the current directory entry, and writes it.
;; In: C = where in the FCB to start, E = how many bytes
;; Also: copydir (DRICPM22)
.proc CopyToEntry
    push de
    ld b,0
    ld hl,[Parameter]
    add hl,bc
    ex de,hl
    call GetEntryAddress
    pop bc
    call CopyBytes
    ; Falls into WriteEntry.
.endproc

;; Writes the current directory entry's record.
;; Also: seekcopy (DRICPM22)
.proc WriteEntry
    call SeekDirectory
    jp WriteDirectoryRecord
.endproc

;; Renames the file in the first half of the FCB to the name in the second half, in all its entries. Nothing checks that
;; the new name is free.
;; Also: rename (DRICPM22)
.proc RenameFiles
    call CheckDriveWritable
    ld c,FileControlBlock::EXTENT
    call SearchFirst

    ; The user number goes with the new name.
    ld hl,[Parameter]
    ld a,[hl]
    ld de,FileControlBlock::DISK_MAP
    add hl,de
    ld [hl],a

    ;; Also: rename0 (DRICPM22)
    RenameNext:
    call IsNoEntry
    ret z
    call CheckEntryWritable
    ld c,FileControlBlock::DISK_MAP
    ld e,FileControlBlock::EXTENT
    call CopyToEntry
    call SearchNext
    jp RenameNext
.endproc

;; Copies the FCB's name, with the attributes in its high bits, to all the file's entries.
;; Also: indicators (DRICPM22)
.proc SetAttributes
    ld c,FileControlBlock::EXTENT
    call SearchFirst

    ;; Also: indic0 (DRICPM22)
    SetNext:
    call IsNoEntry
    ret z
    ld c,0
    ld e,FileControlBlock::EXTENT
    call CopyToEntry
    call SearchNext
    jp SetNext
.endproc
