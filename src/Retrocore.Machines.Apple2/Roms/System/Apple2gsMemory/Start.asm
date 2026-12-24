; retrocore: style=strict
;; The Memory Manager's start and end, and what it keeps after a reset ($01EE-$0506).

;; MMBootInit: makes the lists new when the machine came on, or when they are not good any more. Otherwise only the
;; system's blocks stay.
;; Out: A = 0, carry = clear
.proc BootMemoryManager
    ; Bit 15 is set when the lists were there before.
    lda MemoryReady
    bpl ComeOn
    jsl EnterVector
.if ROM_VERSION = 3
    jsr ForgetPlaces

    ; No routine frees memory any more.
    stz a:RoomRoutines
    stz a:RoomRoutines + 2
.endif

    ; Only the system's blocks stay, when the lists are good.
    jsl KeepSystemBlocksVector
    bcs MakeLists
    jml LeaveVector

    ;; The machine came on: the vectors are not there yet.
    ComeOn:
    jsl FIRMWARE_BANK + EnterCall

    ;; The lists are made new.
    MakeLists:
    ; Clears <MemoryReady>, the lists and <StaticHandles>.
    lda #0
    ldx #StaticHandlesEnd - MemoryReady - 2

    ;; The next word, from the last.
    ClearNext:
    sta a:MemoryReady,x
    dex
    dex
    bpl ClearNext

    ; Links the handles to each other: the first in <UsedList>, the last with none after it.
    lda #(StaticHandles + (STATIC_HANDLES - 1) * HANDLE_BYTES) & $FFFF
    tax

    ;; The next handle of <StaticHandles>, from the last: links it and the one before it.
    LinkNext:
    sta MEMORY_BANK - HANDLE_BYTES + HandleNext,x
    lda #.bankbyte(MEMORY_BANK)
    sta MEMORY_BANK - HANDLE_BYTES + HandleNext + 2,x
    txa
    sec
    sbc #HANDLE_BYTES
    tax
    sta a:HANDLE_BYTES + HandlePrevious,x
    lda #.bankbyte(MEMORY_BANK)
    sta a:HANDLE_BYTES + HandlePrevious + 2,x
    txa
    cmp #StaticHandles & $FFFF
    bne LinkNext

    ; The last marker has none after it, and the first free handle none before it.
    lda #0
    sta a:StaticHandles + 5 * HANDLE_BYTES + HandleNext
    sta a:StaticHandles + 5 * HANDLE_BYTES + HandleNext + 2
    sta a:StaticHandles + 6 * HANDLE_BYTES + HandlePrevious
    sta a:StaticHandles + 6 * HANDLE_BYTES + HandlePrevious + 2
    ldx #FIRST_LISTS * 4 - 2

    ;; The next word of the lists, from the last.
    NextList:
    lda FIRMWARE_BANK + FirstLists,x
    sta a:UsedList,x
    dex
    dex
    bpl NextList

    ; The markers: blocks that nobody owns, with what is not RAM or not free.
    ldx #0
    txy

    ;; The next marker.
    NextRegion:
    lda FIRMWARE_BANK + Markers,x
    sta a:StaticHandles,y
    lda FIRMWARE_BANK + Markers + 2,x
    sta a:StaticHandles + 2,y
    lda FIRMWARE_BANK + Markers + 4,x
    sta a:StaticHandles + HandleSize,y
    lda FIRMWARE_BANK + Markers + 6,x
    sta a:StaticHandles + HandleSize + 2,y

    ; They are locked and fixed.
    lda #ATTRIBUTE_LOCKED | ATTRIBUTE_FIXED
    sta a:StaticHandles + HandleAttributes,y
    txa
    clc
    adc #8
    tax
    tya
    adc #HANDLE_BYTES
    tay
    cmp #6 * HANDLE_BYTES
    bcc NextRegion

    ; The marker of the banks without RAM.
    jsr FindTopBank
    sta a:StaticHandles + 3 * HANDLE_BYTES + 2
    txa
    sta a:StaticHandles + 3 * HANDLE_BYTES + HandleSize + 2
    ldx #15 * 4 - 2

    ;; The next word of the vectors, from the last.
    NextVector:
    lda FIRMWARE_BANK + MemoryVectors0,x
    sta a:MemoryVectors,x
    dex
    dex
    bpl NextVector
    lda #$FFFF
    sta a:MemoryReady
    jml LeaveVector
.endproc

;; The addresses and the sizes of the markers' blocks: the memory that a program cannot have. The last one's
;; size is what a 32-bit address has from there, not a 24-bit one.
Markers:
    .dword $000000, $0800
    .dword $00C000, $4800
    .dword $01C000, $4000
    .dword $020000, $DE2000
    .dword $E0C000, $6000
    .dword LAST_MARKER_START, -LAST_MARKER_START

;; What <UsedList>, <PurgeList>, <FreeList> and the markers' addresses get at the start.
FirstLists:
    .dword StaticHandles, 0, StaticHandles + 6 * HANDLE_BYTES
.if ROM_VERSION = 0
    .dword StaticHandles + HANDLE_BYTES, StaticHandles + 3 * HANDLE_BYTES, StaticHandles + 5 * HANDLE_BYTES
.else
    .dword StaticHandles + HANDLE_BYTES, StaticHandles + 2 * HANDLE_BYTES, StaticHandles + 3 * HANDLE_BYTES
    .dword StaticHandles + 4 * HANDLE_BYTES, StaticHandles + 5 * HANDLE_BYTES
.endif

;; Looks for the last bank of RAM below bank $80: writes a different word to the start of each bank from $7F down to 2,
;; and looks from the top for the first that has it.
;; Out: A = the bank after it, X = the banks from there to bank $E0, TopBank = the bank after it
;; Uses: BlockAddress
.proc FindTopBank
    lda #0
    sta BlockAddress
    lda #$7F
    sta BlockAddress + 2
    eor #$FFFF

    ;; The next bank down: its number's complement.
    MarkNext:
    sta [BlockAddress]

    ; Bank 1 gets no word.
    dec BlockAddress + 2
    inc a
    cmp #$FFFF - 1
    bne MarkNext
    lda #$7F
    sta BlockAddress + 2
    eor #$FFFF
    ldx #$E0 - $80

    ;; The next bank down.
    CheckNext:
    cmp [BlockAddress]
    beq Found
    inx
    dec BlockAddress + 2
    inc a
    cmp #$FFFF - 1
    bne CheckNext

    ;; This one has RAM, or it is bank 1.
    Found:
    lda BlockAddress + 2
    inc a
    sta a:TopBank
    rts
.endproc

;; Keeps the blocks of the system after a reset, and frees the others: an owner with 0 in its high byte is the system's,
;; but for <OWNER_NONE>.
;; Out: carry = set when a list is not good, and nothing is done
.proc KeepSystemBlocks
    jsr CheckLists
    bne Broken

    ; The handles in the tables go first.
    jsr MarkHandles
    ldx #PurgeList - UsedList
    jsr DropHandles
    ldx #FreeList - UsedList
    jsr DropHandles

    ; Then the blocks.
    jsr StartUpward

    ;; The next block of the used list.
    NextBlock:
    jsr GoUp
    beq Done
    ldy #HandleOwner
    lda [LowerHandle],y
    bit #OWNER_NUMBER_HIGH
    bne DropBlock
    cmp #OWNER_NONE
    bne NextBlock

    ; A table that <MarkHandles> keeps has the owner <OWNER_NONE>.
    dey
    dey
    lda [LowerHandle],y
    bit #ATTRIBUTE_TABLE
    bne NextBlock

    ;; Takes this one from the list. Its handle goes to the free list when it is one of <StaticHandles>, or after ROM 00
    ;; when <MarkHandles> marked it. The others go with their tables.
    DropBlock:
    lda LowerHandle
    sta WorkHandle
    lda LowerHandle + 2
    sta WorkHandle + 2
    lda UpperHandle + 2
    pha
    lda UpperHandle
    pha
    jsr UnlinkHandle

.if ROM_VERSION = 0
    ; This looks at the wrong half of the owner: a handle that <MarkHandles> marked does not go to the free list, and
    ; one whose owner has the program number 0 does.
    ldy #HandleOwner
    lda [WorkHandle],y
    and #OWNER_NUMBER
.else
    ; A handle that <MarkHandles> marked is in a table that stays.
    ldy #HandleOwner
    lda [WorkHandle],y
    and #OWNER_NUMBER_HIGH
.endif
    beq FreeHandle
    lda WorkHandle + 2
    cmp #.bankbyte(MEMORY_BANK)
    bne GoOn
    lda WorkHandle
    cmp #StaticHandlesEnd & $FFFF
    bcs GoOn

    ;; The handle can be used again.
    FreeHandle:
    jsr AddToFreeList

    ;; Goes on from the block after it.
    GoOn:
    pla
    sta UpperHandle
    pla
    sta UpperHandle + 2
    bra NextBlock

    ;; That was the last.
    Done:
    clc
    rtl

    ;; The lists are not good.
    Broken:
    sec
    rtl
.endproc

;; Looks whether the three lists are good: that each handle is the next one's previous, and that the last block of the
;; used list starts where <LastMarker>'s does.
;; Out: zero = set when they are
;; Entry:
;;   CheckList = looks at the list of X, an offset from <UsedList>
.proc CheckLists
    ldx #0
    jsr CheckList
    bne Return

    ; The last block starts at the end of what a program can have.
    lda GapEnd
    cmp #LAST_MARKER_START & $FFFF
    bne Return
    lda GapEnd + 2
    cmp #.bankbyte(LAST_MARKER_START)
    bne Return
    ldx #PurgeList - UsedList
    jsr CheckList
    bne Return
    ldx #FreeList - UsedList

    ;; Looks at the list of X.
    CheckList:
    jsr StartUpward::From
    beq Return

    ;; The next handle of the list.
    NextHandle:
    jsr GoUp
    beq Return

    ; The next one's previous one must be this one.
    ldy #HandlePrevious
    lda [UpperHandle],y
    cmp LowerHandle
    bne Return
    iny
    iny
    lda [UpperHandle],y
    cmp LowerHandle + 2
    beq NextHandle

    ;; The end, with Z.
    Return:
    rts
.endproc

;; Marks the handles that go after a reset in the tables of handles: those that the system does not own get the owner
;; <OWNER_NONE>. A table without any of the system's goes: its own handle gets an owner that is not the system's. In ROM
;; 00 its second handle gets it, and its own keeps its owner, so a table that was made for a block of the system's
;; stays. A handle that got <OWNER_NONE> at an earlier reset counts as the system's here, so its table stays.
;; Uses: WorkHandle
.proc MarkHandles
    ; From the first marker.
    lda UsedList
    sta WorkHandle
    lda UsedList + 2
    sta WorkHandle + 2

    ;; The next block of the used list, after the first.
    NextBlock:
    ldy #HandleNext
    lda [WorkHandle],y
    tax
    iny
    iny
    lda [WorkHandle],y
    sta WorkHandle + 2
    stx WorkHandle
    ora WorkHandle + 2
    beq Return

    ; Only tables of handles count. A table's own handle is its first.
    ldy #HandleAttributes
    lda [WorkHandle],y
    bit #ATTRIBUTE_TABLE
    beq NextBlock

    ; From the last handle's owner.
    ldy #HandleSize
    lda [WorkHandle],y
    sec
    sbc #HANDLE_BYTES - HandleOwner
    tax

    ;; The next handle of a table, from the last.
    NextHandle:
    tay
    lda [WorkHandle],y
    and #OWNER_NUMBER_HIGH
    beq KeepTable
    tya
    sec
    sbc #HANDLE_BYTES
    cmp #HANDLE_BYTES
    bcs NextHandle
.if ROM_VERSION = 0
    ; None is the system's. The table should go, but Y is still at the second handle's owner, not at the table's own.
.else
    tay

    ; None is the system's: the table goes.
.endif
    lda #$FFFF
    sta [WorkHandle],y
    bra NextBlock

    ;; The end of the list.
    Return:
    rts

    ;; The table has a handle of the system's, or one with <OWNER_NONE>, and stays.
    KeepTable:
    txa

    ;; The next handle of a table that stays, from the last.
    NextOfKept:
    tay
    lda [WorkHandle],y
    and #OWNER_NUMBER_HIGH
    beq GoDownKept

    ; The owner is not the system's.
    lda #OWNER_NONE
    sta [WorkHandle],y

    ;; The one before it.
    GoDownKept:
    tya
    sec
    sbc #HANDLE_BYTES
    bpl NextOfKept
    bra NextBlock
.endproc

;; Takes the handles that the system does not own from a list. Those that <MarkHandles> marked and those of
;; <StaticHandles> go to the free list; the others go with their tables. In ROM 00 those that <MarkHandles> marked stay
;; in the list, and the others are only taken from it, so nobody has them any more.
;; In: X = the list, an offset from <UsedList>
.proc DropHandles
    lda UsedList + 2,x
    pha
    lda UsedList,x
    pha

    ;; The next handle, whose address is on the stack.
    NextHandle:
    pla
    sta WorkHandle
    pla
    sta WorkHandle + 2
    ora WorkHandle
    beq Return
    ldy #HandleNext + 2
    lda [WorkHandle],y
    pha
    dey
    dey
    lda [WorkHandle],y
    pha

    ; The handle stays when its owner is the system's, 0, or in ROM 00 <OWNER_NONE>.
    ldy #HandleOwner
    lda [WorkHandle],y
.if ROM_VERSION = 0
    and #OWNER_NUMBER_HIGH
    beq NextHandle
    jsr UnlinkHandle
.else
    cmp #OWNER_NONE
    bcc NextHandle
    php
    jsr UnlinkHandle
    plp
    beq FreeHandle
    lda WorkHandle + 1
    cmp #StaticHandles >> 8
    bcc NextHandle
    cmp #StaticHandlesEnd >> 8
    bcs NextHandle

    ;; The handle can be used again.
    FreeHandle:
    jsr AddToFreeList
.endif
    bra NextHandle

    ;; The end of the list.
    Return:
    rts
.endproc

;; What the first vector of <MemoryVectors> goes to: nothing.
.proc IgnoreVector1
    rtl
.endproc

.if ROM_VERSION = 3
;; What the second one goes to: <ForgetPlaces>, for others than the Memory Manager.
.proc ForgetPlacesFar
    jsr ForgetPlaces
    rtl
.endproc
.else
;; What the second one goes to: nothing.
.proc IgnoreVector2
    rtl
.endproc
.endif

.if ROM_VERSION = 3
;; MMStartUp: puts the owner of the block that the caller's code is in in the caller's result.
;; Out: A = 0 or the error, carry = set for an error
.proc StartMemoryManager
    jsl EnterVector
    jsr FindCallersOwner
    bcc BadOwner
    sta CallArguments

    ;; The end.
    Return:
    jml LeaveVector

    ;; The caller is not in a block of a program. The result stays as it was.
    BadOwner:
    lda #MEMORY_ERROR_OWNER
    sta CallError
    bra Return
.endproc

;; Gets the owner of the block that has the code of the program that called the function.
;; Out: carry = set when there is one, with A = the owner
;; Out: carry = clear when the code is not in a block, or when the owner's type is 0, with A = 0
;; Uses: BlockAddress, LowerHandle, UpperHandle, GapStart, GapEnd
.proc FindCallersOwner
    ; The byte that the last return address gives.
    lda ReturnAddresses + 3
    clc
    adc #1
    sta BlockAddress
    lda ReturnAddresses + 5
    adc #0
    and #$00FF
    sta BlockAddress + 2
    jsr StartUpward

    ;; The next gap.
    NextGap:
    jsr GoUp
    beq Found
    lda BlockAddress
    cmp GapStart
    lda BlockAddress + 2
    sbc GapStart + 2
    bcc Found
    lda BlockAddress
    cmp GapEnd
    lda BlockAddress + 2
    sbc GapEnd + 2
    bcs NextGap

    ;; The address is not in a block, or the owner is the system.
    NoOwner:
    lda #0
    clc
    rts

    ;; The address is in the block below the gap.
    Found:
    ldy #HandleOwner
    lda [LowerHandle],y
    bit #OWNER_TYPE
    beq NoOwner
    sec
    rts
.endproc

;; MMShutDown: puts <AskRoomRoutines> back in <NoRoomVector>. The routines stay in the queue.
;; Out: A = 0, carry = clear
.proc StopMemoryManager
    jsl EnterVector
    lda #AskRoomRoutines
    sta a:NoRoomVector + 1
    lda #(FIRMWARE_BANK + AskRoomRoutines) >> 8
    sta a:NoRoomVector + 2
    jml LeaveVector
.endproc
.else
;; MMStartUp: puts the owner of the block that the caller's code is in in the caller's result.
;; Out: A = 0 or the error, carry = set for an error
.proc StartMemoryManager
    jsl EnterVector

    ; The byte that the last return address gives.
    lda ReturnAddresses + 3
    clc
    adc #1
    sta BlockAddress
    lda ReturnAddresses + 5
    adc #0
    and #$00FF
    sta BlockAddress + 2
    jsr StartUpward

    ;; The next gap.
    NextGap:
    jsr GoUp
    beq Found
    lda BlockAddress
    cmp GapStart
    lda BlockAddress + 2
    sbc GapStart + 2
    bcc Found
    lda BlockAddress
    cmp GapEnd
    lda BlockAddress + 2
    sbc GapEnd + 2
    bcs NextGap

    ; The address is not in a block.
    lda #0
    bra GiveOwner

    ;; The address is in the block below the gap.
    Found:
    ldy #HandleOwner
    lda [LowerHandle],y

    ;; The owner goes to the caller.
    GiveOwner:
    sta CallArguments
    bit #OWNER_TYPE
    bne Return
    lda #MEMORY_ERROR_OWNER
    sta CallError

    ;; The end.
    Return:
    jml LeaveVector
.endproc

.if ROM_VERSION != 0
;; MMShutDown: takes away the routine for the time when there is no room, in <NoRoomVector>.
;; Out: A = 0, carry = clear
.proc StopMemoryManager
    jsl EnterVector
    lda FIRMWARE_BANK + MemoryVectors0 + NoRoomVector - MemoryVectors
    sta a:NoRoomVector
    lda FIRMWARE_BANK + MemoryVectors0 + NoRoomVector - MemoryVectors + 2
    sta a:NoRoomVector + 2
    jml LeaveVector
.endproc
.endif
.endif

;; MMVersion: puts the version in the caller's result.
;; Out: A = 0, carry = clear
.proc GetMemoryVersion
    lda #MEMORY_VERSION
    sta 7,s
    jmp ReturnGood
.endproc

;; MMReset: gives an error when <CheckLists> finds one.
;; Out: A = 0 or the error, carry = set for an error
.proc ResetMemoryManager
    jsl EnterVector
.if ROM_VERSION = 3
    jsr ForgetPlaces
    stz a:RoomRoutines
    stz a:RoomRoutines + 2
.endif
    jsr CheckLists
    beq Return
    lda #MEMORY_ERROR_NO_ROOM
    sta CallError

    ;; The end.
    Return:
    jml LeaveVector
.endproc

;; MMStatus: puts $FFFF for true in the caller's result: the Memory Manager is always there.
;; Out: A = 0, carry = clear
.proc GetMemoryStatus
    lda #$FFFF
    sta 7,s
    jmp ReturnGood
.endproc
