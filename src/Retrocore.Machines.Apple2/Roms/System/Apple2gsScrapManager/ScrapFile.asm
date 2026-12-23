; retrocore: style=strict
;; What the Scrap Manager's calls share: the work area, the entries, and the scrap's file.

;; Begins a call: makes the direct page on the stack, over the work area's handle that the caller pushed, locks the
;; work area, and makes the system busy.
.proc BeginCall
    ;; The pointer to the table of entries.
    TablePointer = $01

    ;; The place of an entry in the table, or the size of the table.
    Place = $05

    ;; The pointer to an entry.
    Entry = $09

    ;; The handle of an entry's data.
    DataHandle = $0D

    ;; The pointer to them.
    Data = $11

    ;; The work area's handle.
    AreaHandle = $19

    ;; The pointer to the work area.
    Area = $1D

    ply
    phd
    tsc
    sec
    sbc #32
    tcs
    tcd
    phb
    phk
    plb
    lda 36,s
    sta AreaHandle
    lda 38,s
    sta AreaHandle + 2
    phy
    ldy #HANDLE_ATTRIBUTES
    lda [AreaHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [AreaHandle],y
    dey
    dey
    lda [AreaHandle],y
    tax
    lda [AreaHandle]
    sta Area
    stx Area + 2
    jsl IncrementBusyVector
    rts
.endproc

;; Unlocks the work area, and takes away what <BeginCall> pushed but for the direct page.
;; Keeps: X
.proc FinishCall
    ldy #HANDLE_ATTRIBUTES
    lda [BeginCall::AreaHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [BeginCall::AreaHandle],y
    ply
    plb
    tsc
    clc
    adc #32
    tcs
    lda 1,s
    sta 5,s
    pla
    pla
    phy
    rts
.endproc

;; Locks the table of entries, and loads the pointer to it.
.proc LockTable
    ldy #SCRAP_TABLE
    lda [BeginCall::Area],y
    sta BeginCall::TablePointer
    iny
    iny
    lda [BeginCall::Area],y
    sta BeginCall::TablePointer + 2
    ldy #HANDLE_ATTRIBUTES
    lda [BeginCall::TablePointer],y
    ora #ATTRIBUTE_LOCKED
    sta [BeginCall::TablePointer],y
    dey
    dey
    lda [BeginCall::TablePointer],y
    tax
    lda [BeginCall::TablePointer]
    sta BeginCall::TablePointer
    stx BeginCall::TablePointer + 2
    rts
.endproc

;; Unlocks the table of entries.
.proc UnlockTable
    ldy #SCRAP_TABLE
    lda [BeginCall::Area],y
    sta BeginCall::TablePointer
    iny
    iny
    lda [BeginCall::Area],y
    sta BeginCall::TablePointer + 2
    ldy #HANDLE_ATTRIBUTES
    lda [BeginCall::TablePointer],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [BeginCall::TablePointer],y
    rts
.endproc

;; Locks an entry's data, and loads the pointer to them.
.proc LockData
    ldy #HANDLE_ATTRIBUTES
    lda [BeginCall::DataHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [BeginCall::DataHandle],y
    dey
    dey
    lda [BeginCall::DataHandle],y
    sta BeginCall::Data + 2
    lda [BeginCall::DataHandle]
    sta BeginCall::Data
    rts
.endproc

;; Unlocks an entry's data.
.proc UnlockData
    ldy #HANDLE_ATTRIBUTES
    lda [BeginCall::DataHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [BeginCall::DataHandle],y
    rts
.endproc

;; Finds the entry of a type in the table, and stores its place.
;; In: A = the type
;; Out: carry = set when there is none
.proc FindEntry
    pha
    ldy #ENTRIES_OFFSET
    ldx #1

    ;; Is there one more entry?
    Next:
    txa
    cmp [BeginCall::TablePointer]
    beq Compare
    bcs None

    ;; Is it of this type?
    Compare:
    lda [BeginCall::TablePointer],y
    cmp 1,s
    beq Found
    tya
    clc
    adc #ENTRY_BYTES
    tay
    inx
    bra Next

    ;; It is.
    Found:
    pla
    sty BeginCall::Place
    stz BeginCall::Place + 2
    clc
    rts

    ;; There are no more, and the carry is set.
    None:
    pla
    rts
.endproc

;; Disposes of the data of all entries, and makes the table empty.
;; Out: carry = set for an error in A
.proc EmptyTable
    jsr LockTable
    ldy #ENTRIES_OFFSET + ENTRY_DATA
    ldx #0

    ;; Disposes of the next entry's data.
    Next:
    txa
    cmp [BeginCall::TablePointer]
    bcs Shrink
    phx
    phy
    pea 0
    pea 0
    lda [BeginCall::TablePointer],y
    sta 1,s
    iny
    iny
    lda [BeginCall::TablePointer],y
    sta 3,s
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bcs Failed
    ply
    plx
    tya
    clc
    adc #ENTRY_BYTES
    tay
    inx
    bra Next

    ;; The table has room for the number of entries alone.
    Shrink:
    jsr UnlockTable
    pea 0
    pea ENTRIES_OFFSET
    ldy #SCRAP_TABLE + 2
    lda [BeginCall::Area],y
    pha
    dey
    dey
    lda [BeginCall::Area],y
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Exit
    jsr LockTable
    lda #0
    sta [BeginCall::TablePointer]
    jsr UnlockTable
    clc
    rts

    ;; Ends with an error, and the table stays locked.
    Failed:
    ply
    plx

    ;; Returns.
    Exit:
    rts
.endproc

;; Deletes the scrap's file.
.proc DeleteScrapFile
    ldy #SCRAP_PATH
    lda [BeginCall::Area],y
    ldy #SCRAP_DESTROY_PATH
    sta [BeginCall::Area],y
    ldy #SCRAP_PATH + 2
    lda [BeginCall::Area],y
    ldy #SCRAP_DESTROY_PATH + 2
    sta [BeginCall::Area],y
    lda BeginCall::Area
    clc
    adc #SCRAP_DESTROY_PATH
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_DESTROY
    jsl SystemStackEntry
    rts
.endproc

;; Reads the scrap from its file: the table, then the data of each entry. The file is then deleted.
;; Out: carry = set for an error in A
.proc ReadScrap
    ldy #SCRAP_PATH
    lda [BeginCall::Area],y
    ldy #SCRAP_FILE_POINTER
    sta [BeginCall::Area],y
    ldy #SCRAP_PATH + 2
    lda [BeginCall::Area],y
    ldy #SCRAP_FILE_POINTER + 2
    sta [BeginCall::Area],y
    lda BeginCall::Area
    clc
    adc #SCRAP_FILE_NUMBER
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_OPEN
    jsl SystemStackEntry
    bcc ReadCount
    jmp Failed

    ;; Reads the number of entries.
    ReadCount:
    lda BeginCall::Area
    clc
    adc #SCRAP_ENTRIES_READ
    ldy #SCRAP_FILE_POINTER
    sta [BeginCall::Area],y
    lda BeginCall::Area + 2
    adc #0
    iny
    iny
    sta [BeginCall::Area],y
    lda #2
    ldy #SCRAP_FILE_COUNT
    sta [BeginCall::Area],y
    iny
    iny
    lda #0
    sta [BeginCall::Area],y
    lda BeginCall::Area
    clc
    adc #SCRAP_FILE_NUMBER
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_READ
    jsl SystemStackEntry
    bcc ReadTable
    jmp Failed

    ;; The bytes of the entries, and those of the table.
    ReadTable:
    pea 0
    pea 0
    ldy #SCRAP_ENTRIES_READ
    lda [BeginCall::Area],y
    pha
    pea ENTRY_BYTES
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    lda 1,s
    ldy #SCRAP_FILE_COUNT
    sta [BeginCall::Area],y
    clc
    adc #ENTRIES_OFFSET
    sta 1,s
    lda 3,s
    iny
    iny
    sta [BeginCall::Area],y
    bcc MakeTable
    inc a
    sta 3,s

    ;; Makes the table, and reads the entries.
    MakeTable:
    ldy #SCRAP_TABLE + 2
    lda [BeginCall::Area],y
    pha
    dey
    dey
    lda [BeginCall::Area],y
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc Locked
    jmp Failed

    ;; The entries go after their number.
    Locked:
    jsr LockTable
    ldy #SCRAP_ENTRIES_READ
    lda [BeginCall::Area],y
    sta [BeginCall::TablePointer]
    lda BeginCall::TablePointer
    clc
    adc #ENTRIES_OFFSET
    ldy #SCRAP_FILE_POINTER
    sta [BeginCall::Area],y
    lda BeginCall::TablePointer + 2
    bcc StorePointer
    inc a

    ;; The pointer is complete.
    StorePointer:
    iny
    iny
    sta [BeginCall::Area],y
    lda BeginCall::Area
    clc
    adc #SCRAP_FILE_NUMBER
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_READ
    jsl SystemStackEntry
    bcs Failed
    lda BeginCall::TablePointer
    clc
    adc #ENTRIES_OFFSET
    sta BeginCall::Entry
    lda BeginCall::TablePointer + 2
    bcc FirstEntry
    inc a

    ;; Reads the data of each entry.
    FirstEntry:
    sta BeginCall::Entry + 2
    lda #0

    ;; The next entry.
    NextEntry:
    cmp [BeginCall::TablePointer]
    bcs Finished
    pha
    jsr ReadEntry
    bcs DropCount
    lda BeginCall::Entry
    clc
    adc #ENTRY_BYTES
    sta BeginCall::Entry
    lda BeginCall::Entry + 2
    bcc StoreEntry
    inc a

    ;; The pointer to it is complete.
    StoreEntry:
    sta BeginCall::Entry + 2
    pla
    inc a
    bra NextEntry

    ;; Closes the file, and deletes it, as the scrap is in memory now.
    Finished:
    lda BeginCall::Area
    clc
    adc #SCRAP_FILE_NUMBER
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_CLOSE
    jsl SystemStackEntry
    lda #1
    ldy #SCRAP_IN_MEMORY
    sta [BeginCall::Area],y
    jsr UnlockTable
    jsr DeleteScrapFile
    lda #0
    clc
    rts

    ;; An entry's data can't be read.
    DropCount:
    plx

    ;; Closes the file, and returns with the error.
    Failed:
    pha
    lda BeginCall::Area
    clc
    adc #SCRAP_FILE_NUMBER
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_CLOSE
    jsl SystemStackEntry
    jsr UnlockTable
    pla
    sec
    rts
.endproc

;; Reads the data of an entry into a new block, 65,535 bytes at a time.
;; Out: carry = set for an error in A
.proc ReadEntry
    pea 0
    pea 0
    ldy #ENTRY_SIZE + 2
    lda [BeginCall::Entry],y
    pha
    ldy #SCRAP_READ_LEFT + 2
    sta [BeginCall::Area],y
    ldy #ENTRY_SIZE
    lda [BeginCall::Entry],y
    pha
    ldy #SCRAP_READ_LEFT
    sta [BeginCall::Area],y
    pea SCRAP_OWNER
    pea ATTRIBUTE_NO_SPECIAL
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc StoreHandle
    plx
    plx
    rts

    ;; The block's handle.
    StoreHandle:
    pla
    sta BeginCall::DataHandle
    ldy #ENTRY_DATA
    sta [BeginCall::Entry],y
    pla
    sta BeginCall::DataHandle + 2
    iny
    iny
    sta [BeginCall::Entry],y
    jsr LockData
    lda BeginCall::Data
    ldy #SCRAP_FILE_POINTER
    sta [BeginCall::Area],y
    lda BeginCall::Data + 2
    iny
    iny
    sta [BeginCall::Area],y

    ;; How many bytes are left? The pointer isn't moved up between the parts, a bug of Apple's, so data of more than
    ;; 65,535 bytes are read over each other.
    ReadPart:
    ldy #SCRAP_READ_LEFT + 2
    lda [BeginCall::Area],y
    bne WholePart
    ldy #SCRAP_READ_LEFT
    lda [BeginCall::Area],y
    bra Read

    ;; Many: reads as many as there can be.
    WholePart:
    lda #$FFFF

    ;; Reads them.
    Read:
    ldy #SCRAP_FILE_COUNT
    sta [BeginCall::Area],y
    lda BeginCall::Area
    clc
    adc #SCRAP_FILE_NUMBER
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_READ
    jsl SystemStackEntry
    bcs Exit
    ldy #SCRAP_READ_LEFT
    lda [BeginCall::Area],y
    sec
    ldy #SCRAP_FILE_COUNT
    sbc [BeginCall::Area],y
    ldy #SCRAP_READ_LEFT
    sta [BeginCall::Area],y
    iny
    iny
    lda [BeginCall::Area],y
    sbc #0
    sta [BeginCall::Area],y
    dey
    dey
    ora [BeginCall::Area],y
    bne ReadPart
    clc
    lda #0

    ;; Unlocks the block, and returns with the error and the carry.
    Exit:
    php
    pha
    jsr UnlockData
    pla
    plp
    rts
.endproc

;; Writes the scrap to a new file: the table, then the data of each entry. The entries are then freed.
;; Out: carry = set for an error in A
.proc WriteScrap
    jsr DeleteScrapFile
    ldy #SCRAP_PATH
    lda [BeginCall::Area],y
    ldy #SCRAP_CREATE_PATH
    sta [BeginCall::Area],y
    ldy #SCRAP_PATH + 2
    lda [BeginCall::Area],y
    ldy #SCRAP_CREATE_PATH + 2
    sta [BeginCall::Area],y
    lda #FILE_ACCESS_ALL
    ldy #SCRAP_CREATE_ACCESS
    sta [BeginCall::Area],y
    lda #0
    ldy #SCRAP_CREATE_FILE_TYPE
    sta [BeginCall::Area],y
    lda #0
    ldy #SCRAP_CREATE_AUXILIARY
    sta [BeginCall::Area],y
    iny
    iny
    sta [BeginCall::Area],y
    lda #1
    ldy #SCRAP_CREATE_STORAGE
    sta [BeginCall::Area],y
    lda #0
    ldy #SCRAP_CREATE_DATE
    sta [BeginCall::Area],y
    ldy #SCRAP_CREATE_TIME
    sta [BeginCall::Area],y
    lda BeginCall::Area
    clc
    adc #SCRAP_CREATE_PATH
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_CREATE
    jsl SystemStackEntry
    bcc Open
    jmp Failed

    ;; Opens the file.
    Open:
    ldy #SCRAP_PATH
    lda [BeginCall::Area],y
    ldy #SCRAP_FILE_POINTER
    sta [BeginCall::Area],y
    ldy #SCRAP_PATH + 2
    lda [BeginCall::Area],y
    ldy #SCRAP_FILE_POINTER + 2
    sta [BeginCall::Area],y
    lda BeginCall::Area
    clc
    adc #SCRAP_FILE_NUMBER
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_OPEN
    jsl SystemStackEntry
    bcc WriteTable
    jmp Failed

    ;; Writes the table.
    WriteTable:
    jsr LockTable
    lda BeginCall::TablePointer
    ldy #SCRAP_FILE_POINTER
    sta [BeginCall::Area],y
    iny
    iny
    lda BeginCall::TablePointer + 2
    sta [BeginCall::Area],y
    pea 0
    pea 0
    ldy #SCRAP_TABLE + 2
    lda [BeginCall::Area],y
    pha
    dey
    dey
    lda [BeginCall::Area],y
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    bcs Failed
    pla
    ldy #SCRAP_FILE_COUNT
    sta [BeginCall::Area],y
    pla
    iny
    iny
    sta [BeginCall::Area],y
    lda BeginCall::Area
    clc
    adc #SCRAP_FILE_NUMBER
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_WRITE
    jsl SystemStackEntry
    bcs Failed
    lda BeginCall::TablePointer
    clc
    adc #ENTRIES_OFFSET
    sta BeginCall::Entry
    lda BeginCall::TablePointer + 2
    bcc FirstEntry
    inc a

    ;; Writes the data of each entry.
    FirstEntry:
    sta BeginCall::Entry + 2
    lda #0

    ;; The next entry.
    NextEntry:
    cmp [BeginCall::TablePointer]
    bcs Finished
    pha
    jsr WriteEntry
    bcs DropCount
    lda BeginCall::Entry
    clc
    adc #ENTRY_BYTES
    sta BeginCall::Entry
    lda BeginCall::Entry + 2
    bcc StoreEntry
    inc a

    ;; The pointer to it is complete.
    StoreEntry:
    sta BeginCall::Entry + 2
    pla
    inc a
    bra NextEntry

    ;; Closes the file, and frees the entries.
    Finished:
    lda BeginCall::Area
    clc
    adc #SCRAP_FILE_NUMBER
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_CLOSE
    jsl SystemStackEntry
    ldy #SCRAP_IN_MEMORY
    lda #0
    sta [BeginCall::Area],y
    jsr UnlockTable
    jsr EmptyTable
    lda #0
    clc
    rts

    ;; An entry's data can't be written.
    DropCount:
    plx

    ;; Returns with the error. The file stays open: a bug of Apple's. An error of <TOOL_GET_HANDLE_SIZE> leaves its
    ;; result over the return address.
    Failed:
    pha
    jsr UnlockTable
    pla
    sec
    rts
.endproc

;; Writes the data of an entry. With more than 65,535 bytes it doesn't end before an error, a bug of Apple's: the
;; count for a part goes to the high word of the bytes that are left, so there are always more, and each part starts
;; at the data's start.
;; Out: carry = set for an error in A
.proc WriteEntry
    ldy #ENTRY_DATA
    lda [BeginCall::Entry],y
    sta BeginCall::DataHandle
    iny
    iny
    lda [BeginCall::Entry],y
    sta BeginCall::DataHandle + 2
    jsr LockData
    lda BeginCall::Data
    ldy #SCRAP_FILE_POINTER
    sta [BeginCall::Area],y
    lda BeginCall::Data + 2
    iny
    iny
    sta [BeginCall::Area],y
    ldy #ENTRY_SIZE
    lda [BeginCall::Entry],y
    ldy #SCRAP_WRITE_LEFT
    sta [BeginCall::Area],y
    ldy #ENTRY_SIZE + 2
    lda [BeginCall::Entry],y
    ldy #SCRAP_WRITE_LEFT + 2
    sta [BeginCall::Area],y

    ;; How many bytes are left?
    WritePart:
    ldy #SCRAP_WRITE_LEFT + 2
    lda [BeginCall::Area],y
    bne WholePart
    dey
    dey
    lda [BeginCall::Area],y
    ldy #SCRAP_FILE_COUNT
    sta [BeginCall::Area],y
    bra Write

    ;; Many: this should be the count for the part.
    WholePart:
    lda #$FFFF

    ;; Writes the part. The place in the data stays the same, as in <ReadEntry>.
    Write:
    sta [BeginCall::Area],y
    lda BeginCall::Area
    clc
    adc #SCRAP_FILE_NUMBER
    tax
    lda BeginCall::Area + 2
    adc #0
    pha
    phx
    pea SYSTEM_WRITE
    jsl SystemStackEntry
    bcs Exit
    ldy #SCRAP_WRITE_LEFT
    lda [BeginCall::Area],y
    sec
    ldy #SCRAP_FILE_COUNT
    sbc [BeginCall::Area],y
    ldy #SCRAP_WRITE_LEFT
    sta [BeginCall::Area],y
    iny
    iny
    lda [BeginCall::Area],y
    sbc #0
    sta [BeginCall::Area],y
    dey
    dey
    ora [BeginCall::Area],y
    bne WritePart
    clc
    lda #0

    ;; Unlocks the data, and returns with the error and the carry.
    Exit:
    php
    pha
    jsr UnlockData
    pla
    plp
    rts
.endproc
