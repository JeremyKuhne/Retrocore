; retrocore: style=strict
;; SoftCard CP/M 2.20 and 2.20B: the BIOS's disk routines ($AD4B-$AEA7)
;;
;; CP/M reads and writes 128-byte records, and the Apple's disks have 256-byte sectors. These routines keep the last
;; sector in the 6502's buffer at $0800 (the Z80's $F800) and move records in and out of it, going to the disk only when
;; another sector is wanted. The method is Digital Research's, published with CP/M 2.2 as DEBLOCK.ASM (DRICPM22), whose
;; names for the variables and routines are in the historical names here:
;;
;; - A record written goes to the disk at once when it is the directory's (<Bios::WRITE_DIRECTORY>); others wait in the
;;   buffer until it is needed for another sector.
;; - When the BDOS writes the first record of a new block (<Bios::WRITE_UNALLOCATED>), the block's other records hold
;;   nothing of value, so while the writes stay within it and in order, the sector needn't be read first.
;;
;; The BIOS's own interleave is here too, <Bios::SectorTable>, as well as the calls to the 6502.

; Bios: the disks.
.scope Bios continued

;; WRITE's type in C: a normal write. The record belongs to a block already in use.
;; Also: wrall (DRICPM22)
WRITE_NORMAL = 0

;; WRITE's type in C: a directory write, to go to the disk at once.
;; Also: wrdir (DRICPM22)
WRITE_DIRECTORY = 1

;; WRITE's type in C: the first record of a block not used before.
;; Also: wrual (DRICPM22)
WRITE_UNALLOCATED = 2

;; Moves to track 0. A buffer with nothing to write is forgotten, so that a changed disk is read again.
;; Also: HOME (CPM22OSM), home (DRICPM22)
.proc Home
    ld a,[HostDirty]
    or a
    jr nz,StillDirty
    ld [HostActive],a

    ;; Track 0.
    StillDirty:
    ld c,0
    ; Falls into SetTrack.
.endproc

;; Sets the track for the next read or write.
;; In: C = the track
;; Also: SETTRK (CPM22OSM), settrk (DRICPM22)
.proc SetTrack
    ld a,c
    ld [Track],a
    ret
.endproc

; Three small routines the card drivers and SelectDisk share: each adds a number times 16 to an address.

;; Gives the address of a card's switches, $C080 plus the slot times 16 to the 6502.
;; In: E = the slot
;; Out: HL = the switches' address, as the Z80 sees it, A = the slot times 16
;; Keeps: BC, DE
.proc CardSwitches
    ld hl,$E080
    jr AddSlot
.endproc

;; Gives the address of a communications card's ACIA: its status and command register, with the data register after.
;; In: E = the slot
;; Out: HL = the address, as the Z80 sees it, A = the slot times 16
;; Keeps: BC, DE
.proc AciaAddress
    ld hl,$E08E
    ; Falls into AddSlot.
.endproc

;; Adds E times 16 to HL, within its page.
;; In: E = the number, HL = the address
;; Out: HL = the sum, A = the number times 16
;; Keeps: BC, DE
;; Entry: AddA = adds A times 16
.proc AddSlot
    ld a,e

    ;; Adds A times 16.
    AddA:
    add a,a
    add a,a
    add a,a
    add a,a
    push af
    add a,l
    ld l,a
    pop af
    ret
.endproc

;; Selects a drive for the next read or write.
;;
;; For a drive that isn't there it also puts the CCP back on the drive before, so that the CCP doesn't try the wrong one
;; again.
;; In: C = the drive, 0 for A:
;; Out: HL = the drive's disk parameter header, or 0 when there is no such drive
;; Also: SELDSK (CPM22OSM), seldsk (DRICPM22)
.proc SelectDisk
    ld de,PreviousDrive
    ld hl,CurrentDisk
    ld a,[DiskCount]
    dec a
    cp c
    jr c,NoDrive
    ld a,[hl]
    ld [de],a
    inc de                          ; SelectedDrive
    ld a,c
    ld [de],a
    ld hl,DiskHeaders
    jr AddSlot::AddA

    ;; There is no such drive.
    NoDrive:
    ld a,[de]
    ld [hl],a
    ld l,0                          ; H is 0 already
    ret
.endproc

;; Sets the record on the track for the next read or write.
;; In: C = the record, 0 to 31
;; Also: SETSEC (CPM22OSM), setsec (DRICPM22)
.proc SetSector
    ld a,c
    ld [Record],a
    ret
.endproc

;; Sets the address the next record goes to or comes from.
;; In: BC = the address
;; Also: SETDMA (CPM22OSM), setdma (DRICPM22)
.proc SetDma
    ld [DmaAddress],bc
    ret
.endproc

;; Reads the record chosen into the DMA buffer.
;; Out: A = 0, or the error
;; Also: READ (CPM22OSM), read (DRICPM22)
.proc ReadRecord
    xor a
    ld [UnallocatedCount],a
    ld a,WRITE_UNALLOCATED          ; any even number but 0: a read, and not of the directory
    ld hl,ReadOperation
    ld [hl],a
    inc hl                          ; WriteType
    ld [hl],a
    inc hl                          ; MustRead
    ld [hl],a
    jr TransferRecord
.endproc

;; Writes the record chosen from the DMA buffer.
;; In: C = <WRITE_NORMAL>, <WRITE_DIRECTORY> or <WRITE_UNALLOCATED>
;; Out: A = 0, or the error
;; Also: WRITE (CPM22OSM), write (DRICPM22)
.proc WriteRecord
    ld h,c
    ld l,0
    ld [ReadOperation],hl           ; and WriteType
    ld a,c
    cp WRITE_UNALLOCATED
    jr nz,CheckUnallocated

    ; A new block: its eight records, from this one on, needn't be read.
    ld l,BLOCK_RECORDS
    ld a,[SelectedDrive]
    ld h,a
    ld [UnallocatedCount],hl        ; and UnallocatedDrive
    ld hl,[Track]
    ld [UnallocatedTrack],hl        ; and UnallocatedRecord

    ;; Is this the next record of a new block?
    ;; Also: chkuna (DRICPM22)
    CheckUnallocated:
    ld hl,UnallocatedCount
    ld a,[hl]
    or a
    jr z,Allocated
    dec [hl]
    ld a,[SelectedDrive]
    inc hl                          ; UnallocatedDrive
    cp [hl]
    jr nz,Allocated
    ld a,[Track]
    ld hl,[UnallocatedTrack]        ; H = the record
    cp l
    jr nz,Allocated
    ld a,[Record]
    cp h
    jr nz,Allocated

    ; It is. Moves on to the record after, on the next track after the last.
    inc h
    ld a,h
    sub TRACK_RECORDS
    jr c,SameTrack
    ld h,a
    inc l

    ;; Notes the next record, and that the sector needn't be read.
    ;; Also: noovf (DRICPM22)
    SameTrack:
    ld [UnallocatedTrack],hl
    xor a
    ld [MustRead],a
    jr TransferRecord

    ;; It isn't: the sector must be read first, and the block is done with.
    ;; Also: alloc (DRICPM22)
    Allocated:
    ld hl,1
    ld [MustRead],hl                ; and UnallocatedCount = 0
    ; Falls into TransferRecord.
.endproc

;; Moves the record chosen between the DMA buffer and the sector's, reading and writing sectors as needed.
;; In: ReadOperation = 0 to write, WriteType = the write's type, MustRead = 0 when the sector needn't be read
;; Out: A = 0, or the error
;; Also: rwoper (DRICPM22)
.proc TransferRecord

    ;; The low bit of a drive's number: which of the controller's two.
    DRIVE_BIT = 1

    ;; The other bits of a drive's number: the controller, times 2.
    CONTROLLER_BITS = $0E

    ;; Slot 6 times 16, the first controller's.
    FIRST_SLOT = $60

    call GetRecord                  ; carry clear
    ld e,a
    rra                             ; two records to a sector
    ld hl,SectorTable
    add a,l
    ld l,a
    ld c,[hl]                       ; the driver's sector
    ld hl,HostActive
    ld a,[hl]
    ld [hl],1
    or a
    jr z,FillBuffer                 ; nothing in the buffer

    ; Is the sector the one in the buffer?
    ld hl,[SelectedDrive]           ; H = the buffer's drive
    ld a,l
    cp h
    jr nz,AnotherSector
    ld hl,[Request + DiskRequest::TRACK]    ; H = the sector
    ld a,[Track]
    cp l
    jr nz,AnotherSector
    ld a,c
    cp h
    jr z,Move

    ;; Another sector: writes the buffer's first if it must.
    ;; Also: nomatch (DRICPM22)
    AnotherSector:
    ld a,[HostDirty]
    or a
    call nz,WriteHost

    ;; Reads the sector wanted, unless it needn't be.
    ;; Also: filhst (DRICPM22)
    FillBuffer:
    ld a,[SelectedDrive]
    ld [HostDrive],a
    ld b,a
    and DRIVE_BIT
    inc a
    ld [Request + DiskRequest::DRIVE],a
    ld a,b
    and CONTROLLER_BITS
    add a,a
    add a,a
    add a,a                         ; the controller times 16
    cpl
    add a,FIRST_SLOT + 1            ; slot 6 for A: and B:, 5 for C: and D:, 4 for E: and F:
    ld [Request + DiskRequest::SLOT_TIMES_16],a
    ld a,[Track]
    ld l,a
    ld h,c
    ld [Request + DiskRequest::TRACK],hl    ; and SECTOR
    ld a,[MustRead]
    or a
    call nz,ReadHost
    xor a
    ld [HostDirty],a

    ;; The sector is in the buffer: moves the record, the first or the second half by the record's bit 0.
    ;; Also: match (DRICPM22)
    Move:
    ld a,e
    ld hl,SectorBufferPage
    rra
    rr l                            ; the bit into L's bit 7: $00 or $80
    ld de,[DmaAddress]
    ld bc,RECORD_SIZE
    ld a,[ReadOperation]
    or a
    jr nz,Copy
    inc a
    ld [HostDirty],a
    ex de,hl

    ;; Copies the record.
    ;; Also: rwmove (DRICPM22)
    Copy:
    ldir

    ; A directory write goes to the disk now.
    ld a,[WriteType]
    rra
    ld a,0
    ret nc
    call WriteHost
    ret
.endproc

;; Writes the buffer's sector.
;; Out: A = 0; on an error, as for <ReadHost>
;; Also: writehst (DRICPM22)
.proc WriteHost
    xor a
    ld [HostDirty],a
    ld a,DISK_WRITE
    .byte LD_HL_WORD                ; skips ReadHost's LD A
    ; Falls into ReadHost.
.endproc

;; Reads the sector in <Request> into the buffer.
;;
;; On an error it doesn't return to its caller but to <TransferRecord>'s, with the error in A, so the BDOS reports a bad
;; sector. A write-protected disk is the exception: it goes to the BDOS's own message for a read-only disk.
;; Out: A = 0
;; Also: readhst (DRICPM22)
.proc ReadHost
    ld a,DISK_READ
    ld [Request + DiskRequest::COMMAND],a
    ld hl,TRANSFER_SECTOR_6502
    call Call6502
    ld a,[Request + DiskRequest::RETURN_CODE]
    or a
    ret z
    pop de                          ; the caller
    cp DISK_WRITE_PROTECTED
    ret nz
    ld hl,[BdosReadOnlyError]
    jp [hl]
.endproc

;; The disk driver's sector for each pair of records: the BIOS's interleave, which skips far enough for the Z80 to take
;; a sector before the next one it wants comes by.
SectorTable:
    .byte $0, $9, $3, $C, $6, $F, $1, $A
    .byte $4, $D, $7, $8, $2, $B, $5, $E

; The console's variables, which must keep their values from the start, as the cold boot prints before anything else
; could set them.

;; Which console output vector <OutputCharacter> uses: 0 for #2, anything else for #1.
OutputDevice:
    .byte 0

;; The coordinates of a cursor address still to come. It follows <OutputDevice>.
CoordinatesLeft:
    .byte 0

;; $80 when the last character was the software table's lead-in, 0 when not.
LeadInPending:
    .byte 0

;; Where <WriteScreen>'s cursor is, at the Z80's address (2 bytes). At first it is <CharacterUnderCursor> itself, so
;; that the first character to go back goes nowhere.
CursorAddress:
    .word CharacterUnderCursor

;; The character under <WriteScreen>'s cursor.
CharacterUnderCursor:
    .byte 0

.endscope
