; retrocore: style=strict
;; CP/M 2.2's BDOS: the drive, a file's blocks and the drive's state
;;
;; A read or write goes from the FCB to the disk in these steps:
;;
;; - <LoadFcb> takes the record, the record count and the extent from the FCB.
;; - <FindBlock> looks the record's block up in the FCB's disk map.
;; - <FindRecord> turns the block into a record number, counted from the directory's start.
;; - <SeekRecord> turns that into a track and a sector, which it gives the BIOS.
;; - <ReadRecord> or <WriteRecord> moves the 128 bytes.

;; The BIOS's write, C: a record in a block that is in use already.
WRITE_NORMAL = 0

;; The BIOS's write, C: a directory record, which has to go to the disk at once.
WRITE_DIRECTORY = 1

;; The BIOS's write, C: the first record written to a block that was free, whose other records hold nothing of value.
WRITE_NEW_BLOCK = 2

;; How many directory entries a record holds.
;; Also: dirrec (DRICPM22)
ENTRIES_PER_RECORD = RECORD_SIZE / ENTRY_SIZE

;; The power of two that is <ENTRIES_PER_RECORD>.
;; Also: dskshf (DRICPM22)
ENTRY_SHIFT = 2

;; What gives an entry's place in its record.
;; Also: dskmsk (DRICPM22)
ENTRY_MASK = ENTRIES_PER_RECORD - 1

;; The power of two that is <ENTRY_SIZE>.
;; Also: fcbshf (DRICPM22)
ENTRY_SIZE_SHIFT = 5

;; The last record of an extent.
;; Also: lstrec (DRICPM22)
LAST_RECORD = 127

;; The highest extent number. The next extent is in the next module.
;; Also: maxext (DRICPM22)
EXTENT_LIMIT = 31

;; The highest module number.
;; Also: maxmod (DRICPM22)
MODULE_LIMIT = 15

;; The bit of an FCB's module that is set while the directory entry needs no update.
;; Also: fwfmsk (DRICPM22)
UNCHANGED_FLAG = $80

;; How much of an entry says which one it is: the user number, the name, the type, the extent and the module. The
;; reserved byte between the last two is never compared.
;; Also: namlen (DRICPM22)
ENTRY_KEY_SIZE = FileControlBlock::MODULE + 1

;; <EntryNumber> when there is no entry.
;; Also: enddir (DRICPM22)
NO_ENTRY = $FFFF

;; <AccessMode>: the record that the FCB's random record names.
ACCESS_RANDOM = 0

;; <AccessMode>: the next record.
ACCESS_SEQUENTIAL = 1

;; <AccessMode>: a random record, whose block is filled with zeros first if it is new.
ACCESS_ZERO_FILL = 2

;; Reports a drive that isn't there, through <SelectVector>.
;; Also: selerror (DRICPM22)
.proc ReportSelectError
    ld hl,SelectVector
    ; Falls into ReportError.
.endproc

;; Goes to an error's routine.
;; In: HL = its vector's address
;; Also: goerr (DRICPM22)
.proc ReportError
    ld e,[hl]
    inc hl
    ld d,[hl]
    ex de,hl
    jp [hl]
.endproc

;; Copies bytes.
;; In: DE = the source, HL = the destination, C = how many, which may be 0
;; Out: DE = just past the source, HL = just past the destination, C = 0
;; Keeps: B
;; Also: move (DRICPM22)
.proc CopyBytes
    inc c

    ;; Also: move0 (DRICPM22)
    NextByte:
    dec c
    ret z
    ld a,[de]
    ld [hl],a
    inc de
    inc hl
    jp NextByte
.endproc

;; Has the BIOS select <SelectedDrive>, and copies its addresses and parameters.
;; In: E = 0 in bit 0 the first time the drive is selected, so that the BIOS can work out what disk it has
;; Out: A = 0 when there is no such drive, else nonzero, zero = set when A is 0
;; Also: selectdisk (DRICPM22)
.proc SelectBiosDrive
    ld a,[SelectedDrive]
    ld c,a
    call BiosSelectDisk
    ld a,h
    or l
    ret z

    ; The header: the translation table's address, three scratch words, whose addresses are kept, and four addresses.
    ld e,[hl]
    inc hl
    ld d,[hl]
    inc hl
    ld [DirectoryEndPointer],hl
    inc hl
    inc hl
    ld [TrackPointer],hl
    inc hl
    inc hl
    ld [TrackRecordPointer],hl
    inc hl
    inc hl
    ex de,hl
    ld [TranslateTable],hl
    ld hl,DirectoryBuffer
    ld c,HEADER_ADDRESSES_SIZE
    call CopyBytes

    ; The parameter block.
    ld hl,[ParameterBlock]
    ex de,hl
    ld hl,RecordsPerTrack
    ld c,PARAMETER_BLOCK_SIZE
    call CopyBytes

    ; Up to 256 blocks, a block's number is a byte.
    ld hl,[LastBlock]
    ld a,h
    ld hl,ByteBlocks
    ld [hl],SET
    or a
    jp z,Selected
    ld [hl],0

    ;; Also: retselect (DRICPM22)
    Selected:
    ld a,SET
    or a
    ret
.endproc

;; Moves the drive to track 0, where its first record is record 0.
;; Also: home (DRICPM22)
.proc MoveToTrackZero
    call BiosHome
    xor a
    ld hl,[TrackPointer]
    ld [hl],a
    inc hl
    ld [hl],a
    ld hl,[TrackRecordPointer]
    ld [hl],a
    inc hl
    ld [hl],a
    ret
.endproc

;; Has the BIOS read the record it was set to. An error is reported.
;; Also: rdbuff (DRICPM22)
.proc ReadRecord
    call BiosRead
    jp CheckTransfer
.endproc

;; Has the BIOS write the record it was set to. An error is reported.
;; In: C = <WRITE_NORMAL>, <WRITE_DIRECTORY> or <WRITE_NEW_BLOCK>
;; Also: wrbuff (DRICPM22)
.proc WriteRecord
    call BiosWrite
    ; Falls into CheckTransfer.
.endproc

;; Reports an error in a read or write, through <BadSectorVector>.
;; In: A = what the BIOS returned, 0 when it worked
;; Also: diocomp (DRICPM22)
.proc CheckTransfer
    or a
    ret z
    ld hl,BadSectorVector
    jp ReportError
.endproc

;; Seeks the directory record that holds the current entry.
;; In: EntryNumber = the entry
;; Out: DirectoryRecord = its record
;; Also: seekdir (DRICPM22)
.proc SeekDirectory
    ld hl,[EntryNumber]
    ld c,ENTRY_SHIFT
    call ShiftRight
    ld [DiskRecord],hl
    ld [DirectoryRecord],hl
    ; Falls into SeekRecord.
.endproc

;; Works out a record's track and sector, and gives them to the BIOS.
;;
;; Rather than divide, it starts at the track the drive is on (<TrackPointer>, and its first record at
;; <TrackRecordPointer>), and steps a track at a time, down and then up, to the one with the record. On the way BC is
;; the record, DE the track's first record and HL the track.
;; In: DiskRecord = the record, counted from the directory's start
;; Also: seek (DRICPM22)
.proc SeekRecord
    ld hl,DiskRecord
    ld c,[hl]
    inc hl
    ld b,[hl]
    ld hl,[TrackRecordPointer]
    ld e,[hl]
    inc hl
    ld d,[hl]
    ld hl,[TrackPointer]
    ld a,[hl]
    inc hl
    ld h,[hl]
    ld l,a

    ;; Step down while the record is before the track.
    ;; Also: seek0 (DRICPM22)
    StepDown:
    ld a,c
    sub e
    ld a,b
    sbc a,d
    jp nc,StepUp
    push hl
    ld hl,[RecordsPerTrack]
    ld a,e
    sub l
    ld e,a
    ld a,d
    sbc a,h
    ld d,a
    pop hl
    dec hl
    jp StepDown

    ;; Step up while it is on the next track or later.
    ;; Also: seek1 (DRICPM22)
    StepUp:
    push hl
    ld hl,[RecordsPerTrack]
    add hl,de
    jp c,Found                      ; the next track starts past 65,535
    ld a,c
    sub l
    ld a,b
    sbc a,h
    jp c,Found
    ex de,hl
    pop hl
    inc hl
    jp StepUp

    ;; Also: seek2 (DRICPM22)
    Found:
    pop hl
    push bc
    push de
    push hl

    ; The BIOS's track is past the reserved ones.
    ex de,hl
    ld hl,[ReservedTracks]
    add hl,de
    ld b,h
    ld c,l
    call BiosSetTrack

    ; Keep the track and its first record in the drive's header.
    pop de
    ld hl,[TrackPointer]
    ld [hl],e
    inc hl
    ld [hl],d
    pop de
    ld hl,[TrackRecordPointer]
    ld [hl],e
    inc hl
    ld [hl],d

    ; The record on the track, translated to a sector.
    pop bc
    ld a,c
    sub e
    ld c,a
    ld a,b
    sbc a,d
    ld b,a
    ld hl,[TranslateTable]
    ex de,hl
    call BiosTranslateSector
    ld c,l
    ld b,h
    jp BiosSetSector
.endproc

;; Works out which entry of the FCB's disk map the current record's block is.
;;
;; That is the record over the records in a block, plus the entry's extent number times the blocks in an extent.
;; In: CurrentRecord = the record, ExtentInEntry = the extent
;; Out: A = the entry, 0 to 15
;; Also: dmposition (DRICPM22)
.proc GetMapIndex
    ld hl,BlockShift
    ld c,[hl]
    ld a,[CurrentRecord]

    ;; Also: dmpos0 (DRICPM22)
    ShiftRecord:
    or a
    rra
    dec c
    jp nz,ShiftRecord
    ld b,a

    ; An extent has 2 to the power 7 - BlockShift blocks. The count starts one higher, as the loop tests it first.
    ld a,8
    sub [hl]
    ld c,a
    ld a,[ExtentInEntry]

    ;; Also: dmpos1 (DRICPM22)
    ShiftExtent:
    dec c
    jp z,Add
    or a
    rla
    jp ShiftExtent

    ;; Also: dmpos2 (DRICPM22)
    Add:
    add a,b
    ret
.endproc

;; Gets a block number from the FCB's disk map.
;; In: BC = the map's entry
;; Out: HL = the block, 0 for none
;; Also: getdm (DRICPM22)
.proc GetMapEntry
    ld hl,[Parameter]
    ld de,FileControlBlock::DISK_MAP
    add hl,de
    add hl,bc
    ld a,[ByteBlocks]
    or a
    jp z,Word
    ld l,[hl]
    ld h,0
    ret

    ;; Also: getdmd (DRICPM22)
    Word:
    add hl,bc
    ld e,[hl]
    inc hl
    ld d,[hl]
    ex de,hl
    ret
.endproc

;; Finds the current record's block.
;; Out: HL = the block, DiskRecord = the same; 0 for none
;; Also: index (DRICPM22)
.proc FindBlock
    call GetMapIndex
    ld c,a
    ld b,0
    call GetMapEntry
    ld [DiskRecord],hl
    ret
.endproc

;; Tells whether <FindBlock> found a block.
;; Out: zero = set when there is none
;; Keeps: BC, DE
;; Also: allocated (DRICPM22)
.proc HasBlock
    ld hl,[DiskRecord]
    ld a,l
    or h
    ret
.endproc

;; Turns the current record's block into the record's number on the disk.
;; In: DiskRecord = the block
;; Out: DiskRecord = the record, HL = the same, BlockRecord = the block's first record
;; Keeps: B, DE
;; Also: atran (DRICPM22)
.proc FindRecord
    ld a,[BlockShift]
    ld hl,[DiskRecord]

    ;; Also: atran0 (DRICPM22)
    ShiftBlock:
    add hl,hl
    dec a
    jp nz,ShiftBlock
    ld [BlockRecord],hl
    ld a,[BlockMask]
    ld c,a
    ld a,[CurrentRecord]
    and c
    or l
    ld l,a
    ld [DiskRecord],hl
    ret
.endproc

;; Gets the address of the FCB's extent.
;; Out: HL = the address
;; Keeps: A, BC
;; Also: getexta (DRICPM22)
.proc GetExtentAddress
    ld hl,[Parameter]
    ld de,FileControlBlock::EXTENT
    add hl,de
    ret
.endproc

;; Gets the addresses of the FCB's record count and current record.
;; Out: DE = the record count's, HL = the current record's
;; Keeps: A, BC
;; Also: getfcba (DRICPM22)
.proc GetCountAddresses
    ld hl,[Parameter]
    ld de,FileControlBlock::RECORD_COUNT
    add hl,de
    ex de,hl
    ld hl,FileControlBlock::CURRENT_RECORD - FileControlBlock::RECORD_COUNT
    add hl,de
    ret
.endproc

;; Takes the current record, the record count and the extent from the FCB.
;; Out: CurrentRecord = the record, RecordCount = the count, ExtentInEntry = the extent, within its directory entry
;; Keeps: BC
;; Also: getfcb (DRICPM22)
.proc LoadFcb
    call GetCountAddresses
    ld a,[hl]
    ld [CurrentRecord],a
    ex de,hl
    ld a,[hl]
    ld [RecordCount],a
    call GetExtentAddress
    ld a,[ExtentMask]
    and [hl]
    ld [ExtentInEntry],a
    ret
.endproc

;; Puts the record count back in the FCB, and the current record, one on after a sequential read or write.
;; Also: setfcb (DRICPM22)
.proc StoreFcb
    call GetCountAddresses
    ld a,[AccessMode]
    cp ACCESS_ZERO_FILL
    jp nz,Store
    xor a

    ;; <ACCESS_SEQUENTIAL> and <ACCESS_RANDOM> are 1 and 0, what to add.
    ;; Also: setfcb1 (DRICPM22)
    Store:
    ld c,a
    ld a,[CurrentRecord]
    add a,c
    ld [hl],a
    ex de,hl
    ld a,[RecordCount]
    ld [hl],a
    ret
.endproc

;; Shifts HL right.
;; In: HL = the number, C = how many bits, which may be 0
;; Out: HL = the number shifted, C = 0
;; Keeps: B, DE
;; Also: hlrotr (DRICPM22)
.proc ShiftRight
    inc c

    ;; Also: hlrotr0 (DRICPM22)
    NextBit:
    dec c
    ret z
    ld a,h
    or a
    rra
    ld h,a
    ld a,l
    rra
    ld l,a
    jp NextBit
.endproc

;; Adds up the directory record in the buffer.
;; Out: A = the sum's low byte
;; Keeps: B, DE
;; Also: computecs (DRICPM22)
.proc ComputeChecksum
    ld c,RECORD_SIZE
    ld hl,[DirectoryBuffer]
    xor a

    ;; Also: computecs0 (DRICPM22)
    NextByte:
    add a,[hl]
    inc hl
    dec c
    jp nz,NextByte
    ret
.endproc

;; Shifts HL left.
;; In: HL = the number, C = how many bits, which may be 0
;; Out: HL = the number shifted, C = 0
;; Keeps: A, B, DE
;; Also: hlrotl (DRICPM22)
.proc ShiftLeft
    inc c

    ;; Also: hlrotl0 (DRICPM22)
    NextBit:
    dec c
    ret z
    add hl,hl
    jp NextBit
.endproc

;; Sets the current drive's bit in a word that has one for each.
;; In: BC = the word
;; Out: HL = the word with the bit set
;; Keeps: BC, DE
;; Also: setcdisk (DRICPM22)
.proc SetDriveBit
    push bc
    ld a,[SelectedDrive]
    ld c,a
    ld hl,1
    call ShiftLeft
    pop bc
    ld a,c
    or l
    ld l,a
    ld a,b
    or h
    ld h,a
    ret
.endproc

;; Tells whether the current drive is read-only.
;; Out: A = 1 when it is, else 0, zero = set when it can be written to
;; Keeps: B, DE
;; Also: nowrite (DRICPM22)
.proc IsReadOnly
    ld hl,[ReadOnlyDrives]
    ld a,[SelectedDrive]
    ld c,a
    call ShiftRight
    ld a,l
    and 1
    ret
.endproc

;; Function 28, <BdosFunction::WRITE_PROTECT_DISK>, and what a changed disk gets: makes the current drive read-only
;; until function 13, or 37 for this drive, resets it, as a warm boot does.
;; Also: setro (DRICPM22), func28 (DRICPM22)
.proc ProtectDrive
    ld hl,ReadOnlyDrives
    ld c,[hl]
    inc hl
    ld b,[hl]
    call SetDriveBit
    ld [ReadOnlyDrives],hl

    ; Searches then go through the whole directory, as where the new disk's ends isn't known.
    ld hl,[LastEntry]
    inc hl
    ex de,hl
    ld hl,[DirectoryEndPointer]
    ld [hl],e
    inc hl
    ld [hl],d
    ret
.endproc

;; Checks that the current directory entry isn't a read-only file's.
;; Also: checkrodir (DRICPM22)
.proc CheckEntryWritable
    call GetEntryAddress
    ; Falls into CheckFileWritable.
.endproc

;; Checks that a file isn't read-only, and reports it through <ReadOnlyFileVector> if it is.
;; In: HL = the file's FCB or directory entry
;; Keeps: BC
;; Also: checkrofile (DRICPM22)
.proc CheckFileWritable
    ld de,READ_ONLY_ATTRIBUTE
    add hl,de
    ld a,[hl]
    rla
    ret nc
    ld hl,ReadOnlyFileVector
    jp ReportError
.endproc

;; Checks that the current drive isn't read-only, and reports it through <ReadOnlyDriveVector> if it is.
;; Also: checkwrite (DRICPM22)
.proc CheckDriveWritable
    call IsReadOnly
    ret z
    ld hl,ReadOnlyDriveVector
    jp ReportError
.endproc

;; Gets the current directory entry's address in the buffer.
;; Out: HL = the address
;; Keeps: BC, DE
;; Also: getdptra (DRICPM22)
.proc GetEntryAddress
    ld hl,[DirectoryBuffer]
    ld a,[EntryOffset]
    ; Falls into AddToHl.
.endproc

;; Adds A to HL.
;; In: A = the number, HL = the address
;; Out: HL = the sum
;; Keeps: BC, DE
;; Also: addh (DRICPM22)
.proc AddToHl
    add a,l
    ld l,a
    ret nc
    inc h
    ret
.endproc

;; Gets the FCB's module, with its <UNCHANGED_FLAG>.
;; Out: A = the module, HL = its address
;; Keeps: BC
;; Also: getmodnum (DRICPM22)
.proc GetModule
    ld hl,[Parameter]
    ld de,FileControlBlock::MODULE
    add hl,de
    ld a,[hl]
    ret
.endproc

;; Clears the FCB's module, for a file being opened or made.
;; Keeps: BC
;; Also: clrmodnum (DRICPM22)
.proc ClearModule
    call GetModule
    ld [hl],0
    ret
.endproc

;; Marks the FCB as needing no directory update, so that closing it writes nothing.
;; Out: A = nonzero, zero = clear
;; Keeps: BC
;; Also: setfwf (DRICPM22)
.proc MarkUnchanged
    call GetModule
    or UNCHANGED_FLAG
    ld [hl],a
    ret
.endproc

;; Compares the current directory entry with the end of the entries in use.
;; Out: carry = set when the entry is before the end, HL = the address of the end's high byte, DE = the entry
;; Keeps: BC
;; Also: compcdr (DRICPM22)
.proc CompareWithEnd
    ld hl,[EntryNumber]
    ex de,hl
    ld hl,[DirectoryEndPointer]
    ld a,e
    sub [hl]
    inc hl
    ld a,d
    sbc a,[hl]
    ret
.endproc

;; Moves the end of the entries in use past the current entry, if it isn't yet.
;; Keeps: BC
;; Also: setcdr (DRICPM22)
.proc ExtendDirectory
    call CompareWithEnd
    ret c
    inc de
    ld [hl],d
    dec hl
    ld [hl],e
    ret
.endproc

;; Subtracts HL from DE.
;; Out: HL = DE - HL, carry = set when HL is the greater
;; Keeps: BC, DE
;; Also: subdh (DRICPM22)
.proc SubtractFromDe
    ld a,e
    sub l
    ld l,a
    ld a,d
    sbc a,h
    ld h,a
    ret
.endproc

;; Keeps the checksum of the directory record in the buffer, which is about to be written.
;; Also: newchecksum (DRICPM22)
.proc StoreChecksum
    ld c,SET
    ; Falls into CheckChecksum.
.endproc

;; Compares the checksum of the directory record in the buffer with the one kept, or keeps it. When they differ, the
;; disk was changed: the drive is made read-only, unless the record is past the entries in use.
;; In: C = <SET> to keep it, 0 to compare, DirectoryRecord = the record
;; Also: checksum (DRICPM22)
.proc CheckChecksum
    ; Only the first records are checked, none for a disk that can't be changed.
    ld hl,[DirectoryRecord]
    ex de,hl
    ld hl,[CheckedRecords]
    call SubtractFromDe
    ret nc

    ; Find the record's checksum.
    push bc
    call ComputeChecksum
    ld hl,[ChecksumVector]
    ex de,hl
    ld hl,[DirectoryRecord]
    add hl,de
    pop bc
    inc c
    jp z,Keep
    cp [hl]
    ret z
    call CompareWithEnd
    ret nc
    call ProtectDrive
    ret

    ;; Also: initialcs (DRICPM22)
    Keep:
    ld [hl],a
    ret
.endproc
